import Foundation

/// Tuning constants for multi-day field battles and short unfortified province occupation.
public enum BattleModel {
    /// Days per combat phase before alternating between Fire and Shock.
    public static let phaseDurationDays = 3
    /// Cavalry flanking damage bonus when wrapping around an enemy flank on the wings.
    public static let cavalryFlankingBonus = 0.35
    /// Casualty bonus when an extra wing unit wraps around onto the enemy's end unit (+25%, matching battle mode side hits).
    public static let autoResolveFlankBonus = 0.25
    /// Extra morale damage multiplier suffered by an end unit being flanked.
    public static let flankedMoraleMultiplier = 1.25
    /// Attack effectiveness of artillery firing over the front row from the back row (EU4 rule: 50%).
    public static let artilleryBackRowAttackScale = 0.50
    /// Extra incoming damage multiplier when unscreened artillery is forced to fight in the front row.
    public static let frontRowArtilleryVulnerability = 1.75
    /// Passive daily morale trickle on reserve regiments waiting behind an active front line.
    public static let reserveMoraleTrickle = 0.02
    /// Attacker dice penalty when crossing a major river border into battle.
    public static let riverCrossingPenalty = -1
    /// Attacker dice penalty when landing from ships into a hostile coastal province battle.
    public static let amphibiousLandingPenalty = -2
    /// Days required for an invading army to occupy an unfortified enemy province (fortLevel == 0).
    public static let unfortifiedTakeoverDays = 10
    /// Days required for a friendly army to liberate an unfortified occupied province.
    public static let liberationDays = 5
    /// Minimum daily casualty factor per unit of effective attack power.
    public static let baseCasualtyScale = 6.5

    /// Flanking reach (in front-row slots beyond the enemy's line) by unit category.
    public static func flankingRange(category: UnitCategory) -> Int {
        switch category {
        case .cavalry:
            return 2
        case .infantry, .ranged, .artillery:
            return 1
        }
    }

    /// Maximum regiments per row (frontline width), set by province terrain and military tech level (1...20).
    public static func frontlineWidth(terrain: Terrain, militaryTechLevel: Int) -> Int {
        let techBonus = max(0, militaryTechLevel - 1) / 2
        let base = 12 + techBonus // Tech 1: 12, Tech 3 (1453): 13, Tech 11 (1550): 17, Tech 20: 21
        let terrainMult: Double
        switch terrain {
        case .plains, .farmland, .steppe, .desert:
            terrainMult = 1.00
        case .forest:
            terrainMult = 0.80
        case .hills, .marsh:
            terrainMult = 0.75
        case .mountains:
            terrainMult = 0.50
        }
        return max(4, Int((Double(base) * terrainMult).rounded()))
    }

    /// Fire phase effectiveness multiplier per unit category and key.
    public static func fireMultiplier(unitKey: String, category: UnitCategory) -> Double {
        switch category {
        case .artillery:
            return 1.60
        case .ranged:
            return 1.35
        case .cavalry:
            return unitKey == "horse_archers" ? 1.15 : 0.25
        case .infantry:
            return unitKey == "janissaries" ? 0.85 : 0.45
        }
    }

    /// Shock phase effectiveness multiplier per unit category and key.
    public static func shockMultiplier(unitKey: String, category: UnitCategory) -> Double {
        switch category {
        case .cavalry:
            return 1.50
        case .infantry:
            return 1.35
        case .ranged:
            return unitKey == "war_wagons" ? 0.70 : 0.45
        case .artillery:
            return 0.25
        }
    }

    /// Attacker dice roll penalty from defending province terrain.
    public static func terrainAttackerPenalty(_ terrain: Terrain) -> Int {
        switch terrain {
        case .mountains:
            return -2
        case .hills, .forest, .marsh:
            return -1
        case .farmland, .plains, .desert, .steppe:
            return 0
        }
    }
}

/// Phase 7 Step 3: Auto-resolved multi-day field battles (Fire & Shock phases)
/// and short takeover occupation of unfortified provinces.
public enum BattleSystem {

    /// Runs daily battle initiation, combat resolution, shattered retreats,
    /// and unfortified province takeover progress.
    public static func runDaily(_ world: inout World, date: GameDate, random: inout GameRandom) {
        detectAndReinforceBattles(&world, date: date, random: &random)
        advanceActiveBattles(&world, date: date, random: &random)
        advanceUnfortifiedOccupation(&world)
    }

    // MARK: - 1. Battle Initiation & Reinforcement

    static func detectAndReinforceBattles(
        _ world: inout World,
        date: GameDate,
        random: inout GameRandom
    ) {
        var armiesByProvince: [ProvinceID: [ArmyID]] = [:]
        for i in 0..<world.military.armies.count {
            guard world.military.armies.alive[i],
                  world.military.armies.embarkedOnFleet[i] == nil,
                  !world.military.armies.isRebel[i],
                  !world.military.armies.isRetreating[i],
                  world.military.armies.totalMen(of: ArmyID(Int32(i))) > 0 else { continue }
            let pid = world.military.armies.province[i]
            armiesByProvince[pid, default: []].append(ArmyID(Int32(i)))
        }

        for pid in armiesByProvince.keys.sorted(by: { $0.index < $1.index }) {
            let here = armiesByProvince[pid]!.sorted { $0.rawValue < $1.rawValue }
            guard here.count >= 2 else { continue }

            if let bIdx = world.military.battles.firstIndex(where: { $0.province == pid }) {
                reinforceExistingBattle(&world, battleIndex: bIdx, armiesHere: here)
            } else {
                tryStartBattle(&world, in: pid, armiesHere: here, date: date, random: &random)
            }
        }
    }

    private static func reinforceExistingBattle(
        _ world: inout World,
        battleIndex: Int,
        armiesHere: [ArmyID]
    ) {
        var battle = world.military.battles[battleIndex]
        for aid in armiesHere {
            guard !battle.attackers.contains(aid), !battle.defenders.contains(aid) else { continue }
            let idx = Int(aid.rawValue)
            let owner = world.military.armies.owner[idx]

            let joinsAttackers = owner == battle.attackerCountry
                || world.diplomacy.isAtWar(owner, battle.defenderCountry)
                || world.diplomacy.areAllies(owner, battle.attackerCountry)
            let joinsDefenders = owner == battle.defenderCountry
                || world.diplomacy.isAtWar(owner, battle.attackerCountry)
                || world.diplomacy.areAllies(owner, battle.defenderCountry)

            if joinsAttackers && !joinsDefenders {
                battle.attackers.append(aid)
                battle.attackerInitialMen += world.military.armies.totalMen(of: aid)
                world.military.armies.path[idx].removeAll()
                world.military.armies.moveStepDays[idx] = 0
            } else if joinsDefenders && !joinsAttackers {
                battle.defenders.append(aid)
                battle.defenderInitialMen += world.military.armies.totalMen(of: aid)
                world.military.armies.path[idx].removeAll()
                world.military.armies.moveStepDays[idx] = 0
            }
        }
        world.military.battles[battleIndex] = battle
    }

    private static func tryStartBattle(
        _ world: inout World,
        in province: ProvinceID,
        armiesHere: [ArmyID],
        date: GameDate,
        random: inout GameRandom
    ) {
        // Find any pair at war.
        var foundPair: (ArmyID, ArmyID)?
        outer: for aIdx in 0..<armiesHere.count {
            let a = armiesHere[aIdx]
            let ownerA = world.military.armies.owner[Int(a.rawValue)]
            for bIdx in (aIdx + 1)..<armiesHere.count {
                let b = armiesHere[bIdx]
                let ownerB = world.military.armies.owner[Int(b.rawValue)]
                if world.diplomacy.isAtWar(ownerA, ownerB) {
                    foundPair = (a, b)
                    break outer
                }
            }
        }
        guard let (first, second) = foundPair else { return }

        let controller = world.provinces.controller(of: province)
        let owner1 = world.military.armies.owner[Int(first.rawValue)]
        let owner2 = world.military.armies.owner[Int(second.rawValue)]

        // Determine defender side: prioritize province controller or stationary troops.
        let defenderCountry: CountryID
        let attackerCountry: CountryID
        if let ctrl = controller, owner1 == ctrl || world.diplomacy.areAllies(owner1, ctrl) {
            defenderCountry = owner1
            attackerCountry = owner2
        } else if let ctrl = controller, owner2 == ctrl || world.diplomacy.areAllies(owner2, ctrl) {
            defenderCountry = owner2
            attackerCountry = owner1
        } else if world.military.armies.previousProvince[Int(first.rawValue)] == nil
                    && world.military.armies.previousProvince[Int(second.rawValue)] != nil {
            defenderCountry = owner1
            attackerCountry = owner2
        } else if world.military.armies.previousProvince[Int(second.rawValue)] == nil
                    && world.military.armies.previousProvince[Int(first.rawValue)] != nil {
            defenderCountry = owner2
            attackerCountry = owner1
        } else {
            defenderCountry = owner1
            attackerCountry = owner2
        }

        var attackers: [ArmyID] = []
        var defenders: [ArmyID] = []
        for aid in armiesHere {
            let i = Int(aid.rawValue)
            let owner = world.military.armies.owner[i]
            if owner == defenderCountry || (!world.diplomacy.isAtWar(owner, defenderCountry) && world.diplomacy.isAtWar(owner, attackerCountry)) {
                defenders.append(aid)
                world.military.armies.path[i].removeAll()
                world.military.armies.moveStepDays[i] = 0
            } else if owner == attackerCountry || world.diplomacy.isAtWar(owner, defenderCountry) {
                attackers.append(aid)
                world.military.armies.path[i].removeAll()
                world.military.armies.moveStepDays[i] = 0
            }
        }
        guard !attackers.isEmpty, !defenders.isEmpty else { return }

        let isRiver = attackers.contains { aid in
            guard let prev = world.military.armies.previousProvince[Int(aid.rawValue)] else { return false }
            return world.isRiverBorder(prev, province)
        }
        let isAmphibious = attackers.contains { aid in
            world.military.armies.amphibiousPenaltyDays[Int(aid.rawValue)] > 0
        }

        let attMen = attackers.reduce(0) { $0 + world.military.armies.totalMen(of: $1) }
        let defMen = defenders.reduce(0) { $0 + world.military.armies.totalMen(of: $1) }

        let attRoll = Int.random(in: 0...9, using: &random)
        let defRoll = Int.random(in: 0...9, using: &random)

        let attMilTech = world.tech.level(attackerCountry, .military)
        let defMilTech = world.tech.level(defenderCountry, .military)
        let width = BattleModel.frontlineWidth(
            terrain: world.provinces.terrain[province.index],
            militaryTechLevel: max(attMilTech, defMilTech)
        )

        let id = "battle_\(province.index)_\(date.year)_\(date.month)_\(date.day)_\(world.military.battles.count)"
        let battle = Battle(
            id: id,
            province: province,
            startDate: date,
            dayCount: 0,
            attackers: attackers,
            defenders: defenders,
            attackerCountry: attackerCountry,
            defenderCountry: defenderCountry,
            currentPhase: .fire,
            phaseDay: 1,
            isRiverCrossing: isRiver,
            isAmphibiousLanding: isAmphibious,
            attackerInitialMen: attMen,
            defenderInitialMen: defMen,
            attackerLosses: 0,
            defenderLosses: 0,
            attackerDiceRoll: attRoll,
            defenderDiceRoll: defRoll,
            frontlineWidth: width
        )
        world.military.battles.append(battle)
    }

    // MARK: - 2. EU4-Style Battle Line & Multi-Day Fire / Shock Resolution

    /// Identifies a single fighting regiment inside an army on one side of a battle.
    public struct RegimentSlot: Sendable, Equatable {
        public let armyID: ArmyID
        public let armyIndex: Int
        public let regimentIndex: Int
        public let category: UnitCategory
        public let unitKey: String
        public let attack: Double
        public let defence: Double
        public let men: Int
        public let maxMen: Int
        public let morale: Double
    }

    /// Snapshot of one side's deployed front row, back row (artillery), and waiting reserves.
    public struct BattleLineDeployment: Sendable, Equatable {
        public let frontRow: [RegimentSlot]
        public let backRow: [RegimentSlot]
        public let reserves: [RegimentSlot]
    }

    /// Plain-language tactical preview for the Battle Prompt screen.
    public struct BattleOddsPreview: Sendable, Equatable {
        public let frontlineWidth: Int
        public let attackerFrontRegiments: Int
        public let defenderFrontRegiments: Int
        public let flankingPreview: String
        public let oddsSummary: String
    }

    /// Deploys a side's active regiments into an EU4-style battle line:
    /// infantry & ranged in the centre, cavalry on the wings, artillery in the back row
    /// (artillery only enters the front row if no infantry/ranged/cavalry remain to fill it).
    public static func deployBattleLine(
        world: World,
        armies: [ArmyID],
        frontlineWidth: Int
    ) -> BattleLineDeployment {
        let width = max(1, frontlineWidth)
        var centrePool: [RegimentSlot] = []
        var wingPool: [RegimentSlot] = []
        var artilleryPool: [RegimentSlot] = []

        for aid in armies {
            let aIdx = Int(aid.rawValue)
            guard aIdx >= 0 && aIdx < world.military.armies.count && world.military.armies.alive[aIdx] else { continue }
            let regs = world.military.armies.regiments[aIdx]
            for rIdx in 0..<regs.count {
                let reg = regs[rIdx]
                guard reg.men > 0 && reg.morale > 0.05 else { continue }
                let unit = world.military.unit(reg.type)
                let slot = RegimentSlot(
                    armyID: aid,
                    armyIndex: aIdx,
                    regimentIndex: rIdx,
                    category: unit.category,
                    unitKey: unit.key,
                    attack: unit.attack,
                    defence: unit.defence,
                    men: reg.men,
                    maxMen: max(1, unit.maxMen),
                    morale: reg.morale
                )
                switch unit.category {
                case .infantry, .ranged:
                    centrePool.append(slot)
                case .cavalry:
                    wingPool.append(slot)
                case .artillery:
                    artilleryPool.append(slot)
                }
            }
        }

        // Freshest, strongest regiments deploy first (deterministic tie-break by army/regiment index).
        let byStrength: (RegimentSlot, RegimentSlot) -> Bool = { a, b in
            if a.men != b.men { return a.men > b.men }
            if a.morale != b.morale { return a.morale > b.morale }
            if a.armyIndex != b.armyIndex { return a.armyIndex < b.armyIndex }
            return a.regimentIndex < b.regimentIndex
        }
        centrePool.sort(by: byStrength)
        wingPool.sort(by: byStrength)
        artilleryPool.sort(by: byStrength)

        // Reserve up to 4 wing slots for cavalry (2 left, 2 right) when available,
        // fill centre with infantry/ranged, then any spare slots with extra cavalry,
        // and only use artillery in front if no other combat regiments remain.
        let desiredWings = min(wingPool.count, min(width, max(2, min(4, width / 3))))
        let centreQuota = min(centrePool.count, max(0, width - desiredWings))
        let extraWings = min(wingPool.count - desiredWings, max(0, width - desiredWings - centreQuota))
        let totalWings = desiredWings + extraWings

        let chosenCentre = Array(centrePool.prefix(centreQuota))
        let chosenWings = Array(wingPool.prefix(totalWings))
        var frontRemaining = width - chosenCentre.count - chosenWings.count

        var frontArtillery: [RegimentSlot] = []
        if frontRemaining > 0 && !artilleryPool.isEmpty {
            let take = min(frontRemaining, artilleryPool.count)
            frontArtillery = Array(artilleryPool.prefix(take))
            frontRemaining -= take
        }

        // Symmetrical front row: [left wings..., centre..., front artillery..., right wings...]
        var leftWings: [RegimentSlot] = []
        var rightWings: [RegimentSlot] = []
        for (idx, w) in chosenWings.enumerated() {
            if idx % 2 == 0 {
                leftWings.append(w)
            } else {
                rightWings.append(w)
            }
        }
        let frontRow = leftWings.reversed() + chosenCentre + frontArtillery + rightWings

        // Remaining artillery deploys in the back row behind the front (up to frontlineWidth).
        let remArt = Array(artilleryPool.dropFirst(frontArtillery.count))
        let backRow = Array(remArt.prefix(width))

        // Everyone else waits in reserve to step in as front units fall or break.
        var reserves: [RegimentSlot] = []
        if centreQuota < centrePool.count {
            reserves.append(contentsOf: centrePool.dropFirst(centreQuota))
        }
        if totalWings < wingPool.count {
            reserves.append(contentsOf: wingPool.dropFirst(totalWings))
        }
        if backRow.count < remArt.count {
            reserves.append(contentsOf: remArt.dropFirst(backRow.count))
        }

        return BattleLineDeployment(frontRow: frontRow, backRow: backRow, reserves: reserves)
    }

    /// Computes plain-language frontline width, flanking, and odds preview for a pending field battle.
    public static func previewBattleOdds(world: World, battle: Battle) -> BattleOddsPreview {
        let terrain = world.provinces.terrain[battle.province.index]
        let attTech = world.tech.level(battle.attackerCountry, .military)
        let defTech = world.tech.level(battle.defenderCountry, .military)
        let width = BattleModel.frontlineWidth(terrain: terrain, militaryTechLevel: max(attTech, defTech))

        let attLine = deployBattleLine(world: world, armies: battle.attackers, frontlineWidth: width)
        let defLine = deployBattleLine(world: world, armies: battle.defenders, frontlineWidth: width)
        let attFront = attLine.frontRow.count
        let defFront = defLine.frontRow.count

        let flankingPreview: String
        if attFront > defFront {
            let extra = attFront - defFront
            flankingPreview = "Attacker flanks (+\(extra) \(extra == 1 ? "wing" : "wings"))"
        } else if defFront > attFront {
            let extra = defFront - attFront
            flankingPreview = "Defender flanks (+\(extra) \(extra == 1 ? "wing" : "wings"))"
        } else {
            flankingPreview = "Even battle line"
        }

        let attMen = battle.attackers.reduce(0) { $0 + world.military.armies.totalMen(of: $1) }
        let defMen = battle.defenders.reduce(0) { $0 + world.military.armies.totalMen(of: $1) }
        let attDisc = sideDiscipline(world: world, country: battle.attackerCountry)
        let defDisc = sideDiscipline(world: world, country: battle.defenderCountry)
        let terrainPen = BattleModel.terrainAttackerPenalty(terrain)
            + (battle.isRiverCrossing ? BattleModel.riverCrossingPenalty : 0)
            + (battle.isAmphibiousLanding ? BattleModel.amphibiousLandingPenalty : 0)
        let terrainMult = max(0.65, 1.0 + Double(terrainPen) * 0.08)

        let attScore = Double(max(1, attMen)) * attDisc * terrainMult * (attFront > defFront ? 1.15 : 1.0)
        let defScore = Double(max(1, defMen)) * defDisc * (defFront > attFront ? 1.15 : 1.0)
        let ratio = attScore / max(1.0, defScore)
        let oddsSummary: String
        if ratio >= 1.45 {
            oddsSummary = "Attacker strongly favoured"
        } else if ratio >= 1.12 {
            oddsSummary = "Attacker favoured"
        } else if ratio <= 0.69 {
            oddsSummary = "Defender strongly favoured"
        } else if ratio <= 0.89 {
            oddsSummary = "Defender favoured"
        } else {
            oddsSummary = "Even odds"
        }

        return BattleOddsPreview(
            frontlineWidth: width,
            attackerFrontRegiments: attFront,
            defenderFrontRegiments: defFront,
            flankingPreview: flankingPreview,
            oddsSummary: oddsSummary
        )
    }

    private static func sideDiscipline(world: World, country: CountryID) -> Double {
        let tactics = max(0.50, world.techEffects(country, track: .military).tactics)
        let tacticsMult = tactics / 0.50
        return max(0.5, 1.0 + world.government.modifier(country, .armyQuality) + ArmySystem.marshalBonus(world, country) * 0.5) * tacticsMult
    }

    private static func bestCommanderMartial(world: World, armies: [ArmyID]) -> Int {
        var maxMartial = 0
        for aid in armies {
            let i = Int(aid.rawValue)
            guard i >= 0 && i < world.military.armies.count && world.military.armies.alive[i] else { continue }
            if let cmd = world.military.armies.commander[i], world.people.characters.isAlive(cmd) {
                let m = world.people.characters.skill(cmd, .martial)
                if m > maxMartial { maxMartial = m }
            }
        }
        return maxMartial
    }

    private static func phaseMultiplier(for slot: RegimentSlot, phase: BattlePhase, isFlankingWing: Bool) -> Double {
        var mult: Double
        switch phase {
        case .fire:
            mult = BattleModel.fireMultiplier(unitKey: slot.unitKey, category: slot.category)
        case .shock:
            mult = BattleModel.shockMultiplier(unitKey: slot.unitKey, category: slot.category)
        }
        if slot.category == .cavalry && isFlankingWing {
            mult += BattleModel.cavalryFlankingBonus
        }
        return mult
    }

    private struct LineDamageResult {
        var defenderSlotLosses: [Double]
        var defenderFlankedCount: [Int]
        var totalPowerDealt: Double
        var didFlank: Bool
    }

    /// Computes damage dealt by `striker` (front row + back-row artillery) onto `target`'s front row.
    private static func computeLineDamage(
        striker: BattleLineDeployment,
        target: BattleLineDeployment,
        phase: BattlePhase,
        strikerRollMult: Double,
        strikerDiscipline: Double,
        targetDiscipline: Double
    ) -> LineDamageResult {
        let sCount = striker.frontRow.count
        let tCount = target.frontRow.count
        var losses = [Double](repeating: 0.0, count: tCount)
        var flankedCounts = [Int](repeating: 0, count: tCount)
        var totalPower = 0.0
        var didFlank = false

        guard tCount > 0 else {
            return LineDamageResult(defenderSlotLosses: losses, defenderFlankedCount: flankedCounts, totalPowerDealt: 0.0, didFlank: false)
        }

        // Centre-align striker and target front rows.
        // If sCount >= tCount, target occupies striker indices [pad ..< pad + tCount].
        // If sCount < tCount, striker occupies target indices [pad ..< pad + sCount].
        if sCount >= tCount {
            let pad = (sCount - tCount) / 2
            for sIdx in 0..<sCount {
                let unit = striker.frontRow[sIdx]
                let menRatio = Double(unit.men) / Double(unit.maxMen)

                let tIdx: Int
                let isFlanking: Bool
                if sIdx < pad {
                    let dist = pad - sIdx
                    guard dist <= BattleModel.flankingRange(category: unit.category) else { continue }
                    tIdx = 0
                    isFlanking = true
                } else if sIdx >= pad + tCount {
                    let dist = sIdx - (pad + tCount - 1)
                    guard dist <= BattleModel.flankingRange(category: unit.category) else { continue }
                    tIdx = tCount - 1
                    isFlanking = true
                } else {
                    tIdx = sIdx - pad
                    isFlanking = false
                }

                let pMult = phaseMultiplier(for: unit, phase: phase, isFlankingWing: isFlanking)
                let flankCasMult = isFlanking ? (1.0 + BattleModel.autoResolveFlankBonus) : 1.0
                let power = menRatio * unit.attack * pMult * strikerRollMult * strikerDiscipline * flankCasMult
                totalPower += power

                let defUnit = target.frontRow[tIdx]
                let mitigation = 10.0 / (5.0 + defUnit.defence)
                let artVuln = defUnit.category == .artillery ? BattleModel.frontRowArtilleryVulnerability : 1.0
                losses[tIdx] += power * mitigation * BattleModel.baseCasualtyScale * artVuln / targetDiscipline
                if isFlanking {
                    flankedCounts[tIdx] += 1
                    didFlank = true
                }
            }
        } else {
            let pad = (tCount - sCount) / 2
            for sIdx in 0..<sCount {
                let unit = striker.frontRow[sIdx]
                let tIdx = pad + sIdx
                let menRatio = Double(unit.men) / Double(unit.maxMen)
                let pMult = phaseMultiplier(for: unit, phase: phase, isFlankingWing: false)
                let power = menRatio * unit.attack * pMult * strikerRollMult * strikerDiscipline
                totalPower += power

                let defUnit = target.frontRow[tIdx]
                let mitigation = 10.0 / (5.0 + defUnit.defence)
                let artVuln = defUnit.category == .artillery ? BattleModel.frontRowArtilleryVulnerability : 1.0
                losses[tIdx] += power * mitigation * BattleModel.baseCasualtyScale * artVuln / targetDiscipline
            }
        }

        // Back-row artillery fires over the front row at 50% attack power onto opposing front units.
        let bCount = striker.backRow.count
        if bCount > 0 {
            let bOffset = (tCount - bCount) / 2
            for bIdx in 0..<bCount {
                let art = striker.backRow[bIdx]
                let rawT = bIdx + bOffset
                let tIdx = max(0, min(tCount - 1, rawT))
                let menRatio = Double(art.men) / Double(art.maxMen)
                let pMult = phaseMultiplier(for: art, phase: phase, isFlankingWing: false)
                let power = menRatio * art.attack * pMult * BattleModel.artilleryBackRowAttackScale * strikerRollMult * strikerDiscipline
                totalPower += power

                let defUnit = target.frontRow[tIdx]
                let mitigation = 10.0 / (5.0 + defUnit.defence)
                let artVuln = defUnit.category == .artillery ? BattleModel.frontRowArtilleryVulnerability : 1.0
                losses[tIdx] += power * mitigation * BattleModel.baseCasualtyScale * artVuln / targetDiscipline
            }
        }

        return LineDamageResult(
            defenderSlotLosses: losses,
            defenderFlankedCount: flankedCounts,
            totalPowerDealt: totalPower,
            didFlank: didFlank
        )
    }

    static func advanceActiveBattles(
        _ world: inout World,
        date: GameDate,
        random: inout GameRandom,
        skipBattleIDs: Set<String> = []
    ) {
        var remainingBattles: [Battle] = []

        for var battle in world.military.battles {
            if skipBattleIDs.contains(battle.id) {
                remainingBattles.append(battle)
                continue
            }
            battle.dayCount += 1
            if battle.dayCount > 1 {
                battle.phaseDay += 1
                if battle.phaseDay > BattleModel.phaseDurationDays {
                    battle.phaseDay = 1
                    battle.currentPhase = (battle.currentPhase == .fire) ? .shock : .fire
                    battle.attackerDiceRoll = Int.random(in: 0...9, using: &random)
                    battle.defenderDiceRoll = Int.random(in: 0...9, using: &random)
                }
            }

            let terrain = world.provinces.terrain[battle.province.index]
            let attMilTech = world.tech.level(battle.attackerCountry, .military)
            let defMilTech = world.tech.level(battle.defenderCountry, .military)
            let width = BattleModel.frontlineWidth(terrain: terrain, militaryTechLevel: max(attMilTech, defMilTech))
            battle.frontlineWidth = width

            let attLine = deployBattleLine(world: world, armies: battle.attackers, frontlineWidth: width)
            let defLine = deployBattleLine(world: world, armies: battle.defenders, frontlineWidth: width)

            let attDiscipline = sideDiscipline(world: world, country: battle.attackerCountry)
            let defDiscipline = sideDiscipline(world: world, country: battle.defenderCountry)
            let attMartial = bestCommanderMartial(world: world, armies: battle.attackers)
            let defMartial = bestCommanderMartial(world: world, armies: battle.defenders)

            let terrainPen = BattleModel.terrainAttackerPenalty(terrain)
            let riverPen = battle.isRiverCrossing ? BattleModel.riverCrossingPenalty : 0
            let amphibiousPen = battle.isAmphibiousLanding ? BattleModel.amphibiousLandingPenalty : 0

            let attEffRoll = Double(battle.attackerDiceRoll + (attMartial / 3) + terrainPen + riverPen + amphibiousPen)
            let defEffRoll = Double(battle.defenderDiceRoll + (defMartial / 3))

            let attRollMult = max(0.45, 1.0 + (attEffRoll - 4.5) * 0.08)
            let defRollMult = max(0.45, 1.0 + (defEffRoll - 4.5) * 0.08)

            let attOut = computeLineDamage(
                striker: attLine,
                target: defLine,
                phase: battle.currentPhase,
                strikerRollMult: attRollMult,
                strikerDiscipline: attDiscipline,
                targetDiscipline: defDiscipline
            )
            let defOut = computeLineDamage(
                striker: defLine,
                target: attLine,
                phase: battle.currentPhase,
                strikerRollMult: defRollMult,
                strikerDiscipline: defDiscipline,
                targetDiscipline: attDiscipline
            )

            if attOut.didFlank { battle.attackerFlanked = true }
            if defOut.didFlank { battle.defenderFlanked = true }

            let actualDefLosses = applyLineDamage(
                &world,
                battle: &battle,
                isAttackerSide: false,
                deployment: defLine,
                slotLosses: attOut.defenderSlotLosses,
                flankedCounts: attOut.defenderFlankedCount,
                enemyPower: attOut.totalPowerDealt,
                ownPower: defOut.totalPowerDealt
            )
            let actualAttLosses = applyLineDamage(
                &world,
                battle: &battle,
                isAttackerSide: true,
                deployment: attLine,
                slotLosses: defOut.defenderSlotLosses,
                flankedCounts: defOut.defenderFlankedCount,
                enemyPower: defOut.totalPowerDealt,
                ownPower: attOut.totalPowerDealt
            )

            battle.defenderLosses += actualDefLosses
            battle.attackerLosses += actualAttLosses

            let attAfter = activeCombatMenAndMaxMorale(world: world, armies: battle.attackers)
            let defAfter = activeCombatMenAndMaxMorale(world: world, armies: battle.defenders)

            let attBroken = attAfter.men == 0 || attAfter.maxMorale <= 0.1
            let defBroken = defAfter.men == 0 || defAfter.maxMorale <= 0.1

            if !attBroken && !defBroken {
                remainingBattles.append(battle)
            } else {
                // Defender holds tie if both break on the same day.
                let attackerWon = defBroken && !attBroken
                concludeBattle(&world, battle: battle, attackerWon: attackerWon, date: date)
            }
        }

        world.military.battles = remainingBattles
    }

    private static func computeMoraleDamage(
        losses: Int,
        totalMen: Int,
        enemyPower: Double,
        ownPower: Double
    ) -> Double {
        let lossRatio = Double(losses) / Double(max(1, totalMen))
        let powerRatio = enemyPower / max(1.0, ownPower)
        let dmg = 0.14 + lossRatio * 4.0 + powerRatio * 0.10
        return max(0.08, min(0.85, dmg))
    }

    private static func applyLineDamage(
        _ world: inout World,
        battle: inout Battle,
        isAttackerSide: Bool,
        deployment: BattleLineDeployment,
        slotLosses: [Double],
        flankedCounts: [Int],
        enemyPower: Double,
        ownPower: Double
    ) -> Int {
        var appliedLosses = 0
        var touchedArmies: Set<Int> = []

        // Apply casualties and combat morale damage to front-row regiments.
        for sIdx in 0..<deployment.frontRow.count {
            let slot = deployment.frontRow[sIdx]
            let aIdx = slot.armyIndex
            let rIdx = slot.regimentIndex
            guard aIdx >= 0 && aIdx < world.military.armies.count && world.military.armies.alive[aIdx] else { continue }
            guard rIdx >= 0 && rIdx < world.military.armies.regiments[aIdx].count else { continue }

            let owner = world.military.armies.owner[aIdx]
            let fallbackHome = world.countries.capital[owner.index] ?? battle.province
            var reg = world.military.armies.regiments[aIdx][rIdx]
            guard reg.men > 0 else { continue }

            let rawLoss = sIdx < slotLosses.count ? Int(slotLosses[sIdx].rounded()) : 0
            let loss = min(reg.men, max(0, rawLoss))
            let beforeMen = reg.men
            if loss > 0 {
                let clsLoss = reg.takeLosses(loss)
                appliedLosses += loss
                if reg.origin != .mercenary {
                    let home = reg.homeProvince ?? fallbackHome
                    battle.recordCasualty(
                        attacker: isAttackerSide,
                        province: home,
                        peasants: clsLoss.peasants,
                        nobles: clsLoss.nobles,
                        burghers: clsLoss.burghers
                    )
                }
            }

            let baseMorale = computeMoraleDamage(
                losses: loss,
                totalMen: beforeMen,
                enemyPower: enemyPower,
                ownPower: ownPower
            )
            let isFlanked = (sIdx < flankedCounts.count && flankedCounts[sIdx] > 0)
            let moraleDmg = min(0.95, baseMorale * (isFlanked ? BattleModel.flankedMoraleMultiplier : 1.0))
            reg.morale = max(0.0, reg.morale - moraleDmg)
            world.military.armies.regiments[aIdx][rIdx] = reg
            touchedArmies.insert(aIdx)
        }

        // Reserves take a gentle passive morale trickle while waiting behind an engaged front line.
        if !deployment.frontRow.isEmpty {
            for slot in deployment.reserves {
                let aIdx = slot.armyIndex
                let rIdx = slot.regimentIndex
                guard aIdx >= 0 && aIdx < world.military.armies.count && world.military.armies.alive[aIdx] else { continue }
                guard rIdx >= 0 && rIdx < world.military.armies.regiments[aIdx].count else { continue }
                world.military.armies.regiments[aIdx][rIdx].morale = max(
                    0.0,
                    world.military.armies.regiments[aIdx][rIdx].morale - BattleModel.reserveMoraleTrickle
                )
            }
        }

        // Prune dead regiments and empty armies deterministically.
        for aIdx in touchedArmies.sorted() {
            guard world.military.armies.alive[aIdx] else { continue }
            let surviving = world.military.armies.regiments[aIdx].filter { $0.men > 0 }
            if surviving.isEmpty {
                world.military.armies.remove(ArmyID(Int32(aIdx)))
            } else {
                world.military.armies.regiments[aIdx] = surviving
            }
        }
        return appliedLosses
    }

    private static func activeCombatMenAndMaxMorale(world: World, armies: [ArmyID]) -> (men: Int, maxMorale: Double) {
        var men = 0
        var maxM = 0.0
        for aid in armies {
            let i = Int(aid.rawValue)
            guard i >= 0 && i < world.military.armies.count && world.military.armies.alive[i] else { continue }
            for reg in world.military.armies.regiments[i] where reg.men > 0 {
                men += reg.men
                if reg.morale > maxM { maxM = reg.morale }
            }
        }
        return (men, maxM)
    }

    // MARK: - Battle Conclusion & Shattered Retreat

    private static func concludeBattle(
        _ world: inout World,
        battle: Battle,
        attackerWon: Bool,
        date: GameDate
    ) {
        let winnerCountry = attackerWon ? battle.attackerCountry : battle.defenderCountry
        let winningArmies = attackerWon ? battle.attackers : battle.defenders
        let losingArmies = attackerWon ? battle.defenders : battle.attackers

        let winMen = winningArmies.reduce(0) { $0 + world.military.armies.totalMen(of: $1) }
        let loseMen = losingArmies.reduce(0) { $0 + world.military.armies.totalMen(of: $1) }

        // Stackwipe if eliminated or overrun in <= 3 days at 8:1 disadvantage
        let isOverrun = loseMen > 0 && battle.dayCount <= 3 && winMen >= loseMen * 8
        var wasStackwipe = (loseMen == 0) || isOverrun

        // Check retreat paths for every surviving losing army before settling casualties.
        // An army with no safe province to fall back to (surrounded, or all nearby land occupied) is lost.
        var retreatTargets: [ArmyID: ProvinceID?] = [:]
        var trappedArmies = 0
        var retreatingArmies = 0
        if !wasStackwipe {
            for aid in losingArmies {
                let i = Int(aid.rawValue)
                guard i >= 0 && i < world.military.armies.count && world.military.armies.alive[i] else { continue }
                let owner = world.military.armies.owner[i]
                let target = findRetreatProvince(world: world, for: owner, from: battle.province)
                retreatTargets[aid] = target
                if target == nil {
                    trappedArmies += 1
                } else {
                    retreatingArmies += 1
                }
            }
        }
        let destroyedNoRetreat = !wasStackwipe && trappedArmies > 0
        if destroyedNoRetreat && retreatingArmies == 0 {
            wasStackwipe = true
        }

        // Settle real-people battle casualties into wounded (returning over 3 months) and dead.
        // Winning side: ~1/3 wounded. Defeated retreating side: 15% wounded. Stackwiped/no-retreat: 0% wounded.
        let winCasualties = attackerWon ? battle.attackerCasualties : battle.defenderCasualties
        let loseCasualties = attackerWon ? battle.defenderCasualties : battle.attackerCasualties
        for entry in winCasualties {
            ArmySystem.recordCasualties(
                &world,
                province: entry.province,
                peasants: entry.peasants,
                nobles: entry.nobles,
                burghers: entry.burghers,
                woundedRate: ArmyModel.woundedShareVictory
            )
        }
        let loseWoundedRate = wasStackwipe ? 0.0 : ArmyModel.woundedShareDefeat
        for entry in loseCasualties {
            ArmySystem.recordCasualties(
                &world,
                province: entry.province,
                peasants: entry.peasants,
                nobles: entry.nobles,
                burghers: entry.burghers,
                woundedRate: loseWoundedRate
            )
        }

        var extraLostMen = 0
        if wasStackwipe {
            for aid in losingArmies {
                let i = Int(aid.rawValue)
                if i >= 0 && i < world.military.armies.count && world.military.armies.alive[i] {
                    let owner = world.military.armies.owner[i]
                    let fallbackHome = world.countries.capital[owner.index] ?? battle.province
                    for reg in world.military.armies.regiments[i] where reg.men > 0 {
                        extraLostMen += reg.men
                        if reg.origin != .mercenary {
                            let home = reg.homeProvince ?? fallbackHome
                            ArmySystem.recordCasualties(
                                &world,
                                province: home,
                                peasants: reg.peasantMen,
                                nobles: reg.nobleMen,
                                burghers: reg.burgherMen,
                                woundedRate: 0.0
                            )
                        }
                    }
                }
                world.military.armies.remove(aid)
            }
        } else {
            // Shattered retreat to safe friendly province; any trapped army with no retreat is lost.
            for aid in losingArmies {
                let i = Int(aid.rawValue)
                guard i >= 0 && i < world.military.armies.count && world.military.armies.alive[i] else { continue }
                let owner = world.military.armies.owner[i]
                if let retreatProv = retreatTargets[aid] ?? findRetreatProvince(world: world, for: owner, from: battle.province) {
                    // Minimum floor morale for retreat survival
                    for rIdx in world.military.armies.regiments[i].indices {
                        world.military.armies.regiments[i][rIdx].morale = max(0.5, world.military.armies.regiments[i][rIdx].morale)
                    }
                    world.military.armies.isRetreating[i] = true
                    ArmySystem.orderMove(&world, army: aid, to: retreatProv)
                } else {
                    let fallbackHome = world.countries.capital[owner.index] ?? battle.province
                    for reg in world.military.armies.regiments[i] where reg.men > 0 {
                        extraLostMen += reg.men
                        if reg.origin != .mercenary {
                            let home = reg.homeProvince ?? fallbackHome
                            ArmySystem.recordCasualties(
                                &world,
                                province: home,
                                peasants: reg.peasantMen,
                                nobles: reg.nobleMen,
                                burghers: reg.burgherMen,
                                woundedRate: 0.0
                            )
                        }
                    }
                    world.military.armies.remove(aid)
                }
            }
        }

        let finalAttackerLosses = battle.attackerLosses + (attackerWon ? 0 : extraLostMen)
        let finalDefenderLosses = battle.defenderLosses + (attackerWon ? extraLostMen : 0)

        var involvedCountries = Set<CountryID>([battle.attackerCountry, battle.defenderCountry])
        for aid in battle.attackers + battle.defenders {
            let i = Int(aid.rawValue)
            if i >= 0 && i < world.military.armies.count {
                involvedCountries.insert(world.military.armies.owner[i])
            }
        }
        for cid in involvedCountries.sorted(by: { $0.index < $1.index }) {
            ArmySystem.refreshManpower(&world, cid)
        }

        // Update War battle warScore (clamped -0.40 ... +0.40)
        _ = applyBattleWarScore(
            &world,
            attacker: battle.attackerCountry,
            defender: battle.defenderCountry,
            winner: winnerCountry,
            totalCasualties: finalAttackerLosses + finalDefenderLosses
        )

        let flankingSide: String
        if battle.attackerFlanked && battle.defenderFlanked {
            flankingSide = "both"
        } else if battle.attackerFlanked {
            flankingSide = "attacker"
        } else if battle.defenderFlanked {
            flankingSide = "defender"
        } else {
            flankingSide = "none"
        }

        // Archive BattleReport
        let report = BattleReport(
            id: battle.id,
            province: battle.province,
            startDate: battle.startDate,
            endDate: date,
            attackerCountry: battle.attackerCountry,
            defenderCountry: battle.defenderCountry,
            winner: winnerCountry,
            attackerInitialMen: battle.attackerInitialMen,
            defenderInitialMen: battle.defenderInitialMen,
            attackerLosses: finalAttackerLosses,
            defenderLosses: finalDefenderLosses,
            daysFought: battle.dayCount,
            wasStackwipe: wasStackwipe,
            frontlineWidth: battle.frontlineWidth,
            flankingSide: flankingSide,
            destroyedNoRetreat: destroyedNoRetreat
        )
        world.military.recentBattles.append(report)
        if world.military.recentBattles.count > 50 {
            world.military.recentBattles.removeFirst(world.military.recentBattles.count - 50)
        }

        // Record in court chronicles
        let pName = world.provinces.name[battle.province.index]
        let winName = world.countries.name[winnerCountry.index]
        let loseCountry = attackerWon ? battle.defenderCountry : battle.attackerCountry
        let trapSuffix = destroyedNoRetreat ? " Surrounded: army lost." : ""
        let summary = "\(winName) wins the Battle of \(pName) (\(battle.dayCount) days; \(finalAttackerLosses) attacker / \(finalDefenderLosses) defender casualties).\(trapSuffix)"
        world.people.record(date, winnerCountry, summary)
        world.people.record(date, loseCountry, summary)

        if battle.attackerInitialMen + battle.defenderInitialMen >= 2000 || finalAttackerLosses + finalDefenderLosses >= 500 {
            HistorySystem.recordEvent(
                &world,
                date: date,
                kind: .majorBattle,
                primary: winnerCountry,
                secondary: loseCountry,
                province: battle.province,
                valueA: finalAttackerLosses + finalDefenderLosses,
                valueB: battle.dayCount
            )
        }
    }

    @discardableResult
    public static func applyBattleWarScore(
        _ world: inout World,
        attacker: CountryID,
        defender: CountryID,
        winner winnerCountry: CountryID,
        totalCasualties: Int
    ) -> Double {
        guard var war = world.diplomacy.activeWar(between: attacker, and: defender) else {
            return 0.0
        }
        let delta = min(0.15, (Double(max(0, totalCasualties)) / 25_000.0) * 0.12 + 0.025)
        let sign = war.isAttacker(winnerCountry) ? 1.0 : -1.0
        war.battleWarScore = max(-0.40, min(0.40, war.battleWarScore + sign * delta))
        war.warScore = max(-1.0, min(1.0, war.battleWarScore))
        world.diplomacy.updateWar(war)
        return delta
    }

    /// Finds a safe province (up to 4 hops away, without passing through enemy armies)
    /// controlled by `country` or its allies/subjects/overlord.
    /// Returns `nil` when surrounded or when all nearby friendly land is occupied.
    public static func findRetreatProvince(
        world: World,
        for country: CountryID,
        from start: ProvinceID
    ) -> ProvinceID? {
        func hasEnemyArmy(in pid: ProvinceID) -> Bool {
            world.military.armies(in: pid).contains { aid in
                let idx = Int(aid.rawValue)
                return world.military.armies.alive[idx]
                    && !world.military.armies.isRebel[idx]
                    && !world.military.armies.isRetreating[idx]
                    && world.military.armies.embarkedOnFleet[idx] == nil
                    && world.diplomacy.isAtWar(country, world.military.armies.owner[idx])
            }
        }

        func isFriendlyController(_ c: CountryID) -> Bool {
            if c == country { return true }
            if world.diplomacy.areAllies(country, c) { return true }
            if world.countries.overlord[country.index] == c || world.countries.overlord[c.index] == country { return true }
            return false
        }

        func isSafeDestination(_ pid: ProvinceID) -> Bool {
            guard !hasEnemyArmy(in: pid) else { return false }
            guard let ctrl = world.provinces.controller(of: pid) else { return false }
            return isFriendlyController(ctrl)
        }

        // BFS up to 4 hops, never crossing a province held by an enemy army.
        var visited: Set<ProvinceID> = [start]
        var queue: [(ProvinceID, Int)] = [(start, 0)]
        var candidates: [(ProvinceID, Int)] = []

        var head = 0
        while head < queue.count && head < 80 {
            let (cur, dist) = queue[head]
            head += 1
            if dist >= 1 && dist <= 4 {
                if isSafeDestination(cur) {
                    candidates.append((cur, dist))
                }
            }
            if dist < 4 {
                for nb in world.provinces.neighbors[cur.index].sorted(by: { $0.index < $1.index }) {
                    guard !hasEnemyArmy(in: nb) else { continue }
                    if visited.insert(nb).inserted {
                        queue.append((nb, dist + 1))
                    }
                }
            }
        }

        // Prefer 2+ hops away, else closest safe province.
        if let farSafe = candidates.filter({ $0.1 >= 2 }).sorted(by: { $0.1 > $1.1 || ($0.1 == $1.1 && $0.0.index < $1.0.index) }).first {
            return farSafe.0
        }
        if let nearSafe = candidates.sorted(by: { $0.0.index < $1.0.index }).first {
            return nearSafe.0
        }
        return nil
    }

    // MARK: - 3. Unfortified Province Takeover Occupation

    static func advanceUnfortifiedOccupation(_ world: inout World) {
        let activeBattleProvs = Set(world.military.battles.map(\.province))
        let armyIndex = world.military.armyIndexByProvince(provinceCount: world.provinces.count)

        for p in 0..<world.provinces.count where !armyIndex[p].isEmpty || world.provinces.occupationProgressDays[p] > 0 || world.provinces.occupationTarget[p] != nil {
            let pid = ProvinceID(p)
            if activeBattleProvs.contains(pid) { continue }

            // Collect non-rebel, non-retreating armies standing in `pid`
            let armiesHere = armyIndex[p].filter { aid in
                let i = Int(aid.rawValue)
                return world.military.armies.alive[i] && world.military.armies.province[i] == pid
                    && !world.military.armies.isRebel[i] && !world.military.armies.isRetreating[i]
            }.sorted { $0.rawValue < $1.rawValue }

            if armiesHere.isEmpty || (world.provinces.fortLevel[p] > 0 && world.provinces.fortGarrison[p] > 0) {
                world.provinces.occupationProgressDays[p] = 0
                world.provinces.occupationTarget[p] = nil
                continue
            }

            guard let controller = world.provinces.controller(of: pid) else {
                world.provinces.occupationProgressDays[p] = 0
                world.provinces.occupationTarget[p] = nil
                continue
            }

            // If any defending/friendly army stands here, hostile takeover cannot progress.
            let defenderPresent = armiesHere.contains { aid in
                let owner = world.military.armies.owner[Int(aid.rawValue)]
                return owner == controller || world.diplomacy.areAllies(owner, controller) || !world.diplomacy.isAtWar(owner, controller)
            }
            if defenderPresent {
                world.provinces.occupationProgressDays[p] = 0
                world.provinces.occupationTarget[p] = nil
                continue
            }

            // Pick the occupier (owner of first hostile army here).
            let occupier = world.military.armies.owner[Int(armiesHere[0].rawValue)]
            let isLiberation = (world.provinces.occupiedBy[p] != nil)
                && (world.provinces.owner[p] == occupier
                    || (world.provinces.owner[p].map { world.diplomacy.areAllies($0, occupier) } ?? false))

            let requiredDays = isLiberation ? BattleModel.liberationDays : BattleModel.unfortifiedTakeoverDays

            if world.provinces.occupationTarget[p] != occupier {
                world.provinces.occupationTarget[p] = occupier
                world.provinces.occupationProgressDays[p] = 0
            }

            world.provinces.occupationProgressDays[p] += 1
            if world.provinces.occupationProgressDays[p] >= requiredDays {
                if isLiberation {
                    world.provinces.occupiedBy[p] = nil
                } else {
                    world.provinces.occupiedBy[p] = occupier
                }
                world.provinces.occupationTarget[p] = nil
                world.provinces.occupationProgressDays[p] = 0
            }
        }
    }
}
