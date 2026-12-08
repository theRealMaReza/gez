import Foundation

/// Phase 24: Spy network growth, decay, passive perks (fog of war, claim speed, plot odds),
/// discovery rolls, caught penalties, and Espionage Casus Belli.
/// All randomness flows through `World.beginSpyRandom` so other systems' luck never shifts.
public enum SpySystem {

    // MARK: - Queries

    /// Maximum active spy networks `country` may build at once (2 base, +1 if Spymaster Intrigue >= 14).
    public static func networkCap(in world: World, for country: CountryID) -> Int {
        let intrigue = PlotSystem.spymasterIntrigue(world, for: country)
        return SpyModel.baseNetworkCap + (intrigue >= SpyModel.highIntrigueThreshold ? SpyModel.highIntrigueBonusCap : 0)
    }

    /// Number of networks `country` is currently actively building.
    public static func activeNetworkCount(in world: World, for country: CountryID) -> Int {
        let n = world.spies.networks
        var count = 0
        for i in 0..<n.count where n.owner[i] == country && n.building[i] {
            count += 1
        }
        return count
    }

    /// Current strength (0...100) of `owner`'s spy network in `target`.
    public static func networkStrength(in world: World, from owner: CountryID, in target: CountryID) -> Double {
        guard owner != target, let idx = world.spies.networks.index(from: owner, in: target) else {
            return 0.0
        }
        return world.spies.networks.strength[idx]
    }

    /// True if `owner` is actively building a spy network in `target`.
    public static func isBuildingNetwork(in world: World, from owner: CountryID, in target: CountryID) -> Bool {
        guard let idx = world.spies.networks.index(from: owner, in: target) else { return false }
        return world.spies.networks.building[idx]
    }

    /// Date until which `owner` is barred from building a network in `target` after being caught, if any.
    public static func frozenUntil(in world: World, from owner: CountryID, in target: CountryID, on date: GameDate) -> GameDate? {
        guard let idx = world.spies.networks.index(from: owner, in: target),
              let until = world.spies.networks.frozenUntil[idx],
              until > date else {
            return nil
        }
        return until
    }

    /// Monthly strength gain for `owner` building a spy network in `target`.
    public static func monthlyGrowth(in world: World, from owner: CountryID, in target: CountryID) -> Double {
        let ownSpy = PlotSystem.spymasterIntrigue(world, for: owner)
        let targetSpy = PlotSystem.spymasterIntrigue(world, for: target)
        var rate = SpyModel.baseMonthlyGrowth
            + Double(ownSpy - SpyModel.spymasterIntrigueBaseline) * SpyModel.spymasterIntrigueStep
            - Double(targetSpy - SpyModel.spymasterIntrigueBaseline) * SpyModel.targetSpymasterStep
        // Synergy with Phase 23: Spymaster digging for secrets in the same country gives +25% growth.
        if owner.index >= 0,
           owner.index < world.intrigue.spymasterDigTarget.count,
           world.intrigue.spymasterDigTarget[owner.index] == target {
            rate *= SpyModel.diggingSameCountryBonus
        }
        return max(SpyModel.minMonthlyGrowth, min(SpyModel.maxMonthlyGrowth, rate))
    }

    /// Monthly probability of `owner`'s active spy network in `target` being caught at `strength`.
    public static func monthlyDiscoveryChance(
        in world: World,
        from owner: CountryID,
        in target: CountryID,
        strength: Double
    ) -> Double {
        guard strength >= SpyModel.discoveryMinStrength else { return 0.0 }
        let t = max(0.0, min(1.0, (strength - SpyModel.discoveryMinStrength) / (SpyModel.maxStrength - SpyModel.discoveryMinStrength)))
        var chance = SpyModel.baseMonthlyDiscoveryAtMin
            + t * (SpyModel.baseMonthlyDiscoveryAtMax - SpyModel.baseMonthlyDiscoveryAtMin)

        let ownSpy = PlotSystem.spymasterIntrigue(world, for: owner)
        let targetSpy = PlotSystem.spymasterIntrigue(world, for: target)
        chance += Double(targetSpy - ownSpy) * SpyModel.discoveryIntrigueStep

        // Matching Phase 23: Spymaster guarding the court boosts counter-espionage by +20%.
        if PlotSystem.isSpymasterOnHomeDefense(world, for: target) {
            chance *= PlotModel.homeDefenseBonus
        }
        return max(SpyModel.minMonthlyDiscovery, min(SpyModel.maxMonthlyDiscovery, chance))
    }

    /// Foreign countries whose territory and forces `viewer` can see through fog of war (>= 50 network).
    public static func infiltratedTargets(for viewer: CountryID, in world: World) -> Set<CountryID> {
        let n = world.spies.networks
        var out = Set<CountryID>()
        for i in 0..<n.count where n.owner[i] == viewer && n.strength[i] >= SpyModel.fogOfWarThreshold {
            out.insert(n.target[i])
        }
        return out
    }

    /// Multiplier for claim fabrication work days (1.0 down to 0.75 at 100 network).
    public static func claimSpeedMultiplier(in world: World, from sender: CountryID, on target: CountryID) -> Double {
        let s = networkStrength(in: world, from: sender, in: target)
        guard s > 0 else { return 1.0 }
        return max(1.0 - SpyModel.maxClaimSpeedBonus, 1.0 - SpyModel.maxClaimSpeedBonus * (s / SpyModel.maxStrength))
    }

    /// Multiplier for foreign plot monthly progress (1.0 up to 1.15 at 100 network).
    public static func plotProgressMultiplier(in world: World, from plotterCountry: CountryID, in targetCountry: CountryID) -> Double {
        guard plotterCountry != targetCountry else { return 1.0 }
        let s = networkStrength(in: world, from: plotterCountry, in: targetCountry)
        guard s > 0 else { return 1.0 }
        return 1.0 + SpyModel.maxPlotProgressBonus * (s / SpyModel.maxStrength)
    }

    /// Additive bonus to foreign plot success chance (0.0 up to +0.10 at 100 network).
    public static func plotSuccessBonus(in world: World, from plotterCountry: CountryID, in targetCountry: CountryID) -> Double {
        guard plotterCountry != targetCountry else { return 0.0 }
        let s = networkStrength(in: world, from: plotterCountry, in: targetCountry)
        guard s > 0 else { return 0.0 }
        return SpyModel.maxPlotSuccessBonus * (s / SpyModel.maxStrength)
    }

    /// True if `attacker` currently holds an active Espionage Casus Belli against `defender`.
    public static func hasEspionageCB(
        in world: World,
        attacker: CountryID,
        against defender: CountryID,
        on date: GameDate? = nil
    ) -> Bool {
        let cbs = world.spies.espionageCBs
        for i in 0..<cbs.count where cbs.victim[i] == attacker && cbs.offender[i] == defender {
            if let d = date, cbs.expiry[i] <= d { continue }
            return true
        }
        return false
    }

    /// Expiry date of `attacker`'s Espionage CB against `defender`, if any.
    public static func espionageCBExpiry(in world: World, attacker: CountryID, against defender: CountryID) -> GameDate? {
        let cbs = world.spies.espionageCBs
        for i in 0..<cbs.count where cbs.victim[i] == attacker && cbs.offender[i] == defender {
            return cbs.expiry[i]
        }
        return nil
    }

    /// Number of caught spying strikes by `offender` in `victim` within the 10-year window.
    public static func recentStrikeCount(
        in world: World,
        offender: CountryID,
        victim: CountryID,
        on date: GameDate
    ) -> Int {
        let cutoff = GameDate(year: date.year - SpyModel.strikeWindowYears, month: date.month, day: date.day)
        let s = world.spies.strikes
        var count = 0
        for i in 0..<s.count where s.offender[i] == offender && s.victim[i] == victim && s.date[i] >= cutoff {
            count += 1
        }
        return count
    }

    /// Indices in `world.spies.networks` of foreign networks targeting `victim` that `victim`'s Spymaster suspects.
    public static func suspectedForeignNetworks(in world: World, in victim: CountryID) -> [Int] {
        let n = world.spies.networks
        var out: [Int] = []
        for i in 0..<n.count where n.target[i] == victim && n.suspectedByTarget[i] && n.strength[i] > 0 {
            out.append(i)
        }
        return out
    }

    /// Active spy-fomented unrest points on `province`.
    public static func spyUnrestPoints(in world: World, province: ProvinceID) -> Double {
        let u = world.spies.unrestEffects
        var sum = 0.0
        for i in 0..<u.count where u.province[i] == province {
            sum += u.points[i]
        }
        return sum
    }

    /// Immediate discovery chance when `owner` fires `action` in `target`.
    public static func actionDiscoveryChance(
        in world: World,
        from owner: CountryID,
        in target: CountryID,
        action: SpyActionKind
    ) -> Double {
        var chance = action.baseDiscoveryChance
        let ownSpy = PlotSystem.spymasterIntrigue(world, for: owner)
        let targetSpy = PlotSystem.spymasterIntrigue(world, for: target)
        chance += Double(targetSpy - ownSpy) * SpyModel.actionDiscoveryIntrigueStep
        if PlotSystem.isSpymasterOnHomeDefense(world, for: target) {
            chance *= PlotModel.homeDefenseBonus
        }
        return max(SpyModel.minActionDiscovery, min(SpyModel.maxActionDiscovery, chance))
    }

    /// Returns the best `TechTrack` where `target` is strictly ahead of `owner` (or nil if none).
    public static func stealableTechTrack(
        in world: World,
        from owner: CountryID,
        in target: CountryID,
        preferred: TechTrack? = nil
    ) -> TechTrack? {
        if let pref = preferred {
            if world.tech.level(target, pref) > world.tech.level(owner, pref) {
                return pref
            }
            return nil
        }
        var best: TechTrack? = nil
        var bestGap = 0
        for t in TechTrack.allCases {
            let gap = world.tech.level(target, t) - world.tech.level(owner, t)
            if gap > bestGap {
                bestGap = gap
                best = t
            }
        }
        return best
    }

    /// Picks a target province in `target` that has a building or active construction.
    public static func sabotagableProvince(
        in world: World,
        target: CountryID,
        preferred: ProvinceID? = nil
    ) -> ProvinceID? {
        func hasTargetableWork(_ p: ProvinceID) -> Bool {
            if world.economy.buildings.constructions.contains(where: { $0.province == p }) {
                return true
            }
            let T = world.economy.buildings.typeCount
            for t in 0..<T where world.economy.buildings.level[p.index * T + t] > 0 {
                return true
            }
            return false
        }
        if let pref = preferred {
            guard pref.index >= 0, pref.index < world.provinces.count,
                  world.provinces.owner[pref.index] == target,
                  hasTargetableWork(pref) else {
                return nil
            }
            return pref
        }
        let owned = world.provinces(ownedBy: target)
            .filter(hasTargetableWork)
            .sorted {
                let d0 = world.provinces.development[$0.index]
                let d1 = world.provinces.development[$1.index]
                return d0 != d1 ? d0 > d1 : $0.index < $1.index
            }
        return owned.first
    }

    /// Validates whether `owner` can perform `action` in `target`.
    public static func canPerformAction(
        _ action: SpyActionKind,
        in world: World,
        from owner: CountryID,
        in target: CountryID,
        province: ProvinceID? = nil,
        techTrack: TechTrack? = nil,
        date: GameDate
    ) -> (ok: Bool, reason: String?) {
        guard owner.index >= 0, owner.index < world.countries.count,
              target.index >= 0, target.index < world.countries.count,
              owner != target else {
            return (false, "Invalid target country.")
        }
        let strength = networkStrength(in: world, from: owner, in: target)
        if strength < action.networkCost {
            return (false, "Needs \(Int(action.networkCost)) spy network (currently \(Int(strength))).")
        }
        if action.goldCost > 0 && world.countries.treasury[owner.index] < action.goldCost {
            return (false, "Needs \(Int(action.goldCost)) ducats.")
        }
        if let cd = world.spies.cooldowns.expiry(owner: owner, target: target, action: action), cd > date {
            return (false, "On cooldown in \(world.countries.name[target.index]) until \(cd).")
        }
        switch action {
        case .sabotageReputation:
            break
        case .backRebels:
            if world.provinces(ownedBy: target).isEmpty {
                return (false, "Target holds no provinces.")
            }
        case .sabotageBuilding:
            if sabotagableProvince(in: world, target: target, preferred: province) == nil {
                return (false, "No buildings or construction to sabotage there.")
            }
        case .stealTechnology:
            if stealableTechTrack(in: world, from: owner, in: target, preferred: techTrack) == nil {
                return (false, "\(world.countries.name[target.index]) is not ahead of you in technology.")
            }
        }
        return (true, nil)
    }

    /// Executes an active spy action, spending network/gold, applying effects, and rolling immediate discovery.
    @discardableResult
    public static func performAction(
        _ action: SpyActionKind,
        in world: inout World,
        from owner: CountryID,
        in target: CountryID,
        province: ProvinceID? = nil,
        techTrack: TechTrack? = nil,
        date: GameDate,
        random: inout GameRandom
    ) -> SpyActionOutcome {
        let check = canPerformAction(action, in: world, from: owner, in: target, province: province, techTrack: techTrack, date: date)
        guard check.ok else {
            return SpyActionOutcome(ok: false, caught: false, message: check.reason ?? "Cannot perform spy action.")
        }
        guard let netIdx = world.spies.networks.index(from: owner, in: target) else {
            return SpyActionOutcome(ok: false, caught: false, message: "No spy network in target country.")
        }

        // Spend network & gold.
        world.spies.networks.strength[netIdx] = max(0.0, world.spies.networks.strength[netIdx] - action.networkCost)
        if action.goldCost > 0 {
            world.countries.treasury[owner.index] -= action.goldCost
        }
        world.spies.totalActionsRun += 1

        let targetName = world.countries.name[target.index]
        let summary: String

        switch action {
        case .sabotageReputation:
            world.countries.prestige[target.index] = max(-100.0, world.countries.prestige[target.index] - SpyModel.sabotageReputationPrestigeLoss)
            for other in world.countries.ids where other != target && world.areNeighbors(target, other) {
                world.diplomacy.modifyOpinion(of: target, by: other, delta: SpyModel.sabotageReputationNeighbourOpinion)
            }
            let cd = GameDate(year: date.year + SpyModel.sabotageReputationCooldownYears, month: date.month, day: date.day)
            world.spies.cooldowns.set(owner: owner, target: target, action: .sabotageReputation, until: cd)
            summary = "Sabotaged \(targetName)'s reputation (−\(Int(SpyModel.sabotageReputationPrestigeLoss)) prestige, −20 neighbour opinion)."

        case .backRebels:
            // Boost strongest unrisen brewing rebel faction; if none, foment +10 unrest for 2 years in up to 3 provinces.
            let brewingIdx = world.unrest.factions.indices
                .filter { world.unrest.factions[$0].country == target && !world.unrest.factions[$0].risen }
                .max {
                    let p0 = world.unrest.factions[$0].progress
                    let p1 = world.unrest.factions[$1].progress
                    return p0 != p1 ? p0 < p1 : world.unrest.factions[$0].id > world.unrest.factions[$1].id
                }
            if let fIdx = brewingIdx {
                world.unrest.factions[fIdx].progress = min(100.0, world.unrest.factions[fIdx].progress + SpyModel.backRebelsProgressGain)
                let fName = RebelSystem.name(world, world.unrest.factions[fIdx])
                summary = "Backed \(fName) in \(targetName) (+\(Int(SpyModel.backRebelsProgressGain))% progress)."
            } else {
                let targetProvs = world.provinces(ownedBy: target)
                    .sorted {
                        let u0 = world.unrest.unrest($0.index)
                        let u1 = world.unrest.unrest($1.index)
                        if u0 != u1 { return u0 > u1 }
                        let d0 = world.provinces.development[$0.index]
                        let d1 = world.provinces.development[$1.index]
                        return d0 != d1 ? d0 > d1 : $0.index < $1.index
                    }
                    .prefix(SpyModel.backRebelsMaxProvinces)
                let until = GameDate(year: date.year + SpyModel.backRebelsUnrestYears, month: date.month, day: date.day)
                for p in targetProvs {
                    world.spies.unrestEffects.add(province: p, points: SpyModel.backRebelsUnrestBoost, until: until)
                    if p.index < world.unrest.unrest.count {
                        world.unrest.unrest[p.index] = min(100.0, world.unrest.unrest[p.index] + SpyModel.backRebelsUnrestBoost)
                    }
                }
                summary = "Fomented unrest in \(targetName) (+\(Int(SpyModel.backRebelsUnrestBoost)) unrest for \(SpyModel.backRebelsUnrestYears) years)."
            }

        case .sabotageBuilding:
            let p = sabotagableProvince(in: world, target: target, preferred: province)!
            let pName = world.provinces.name[p.index]
            if let cIdx = world.economy.buildings.constructions.firstIndex(where: { $0.province == p }) {
                let bType = world.economy.buildings.constructions[cIdx].type
                let bName = bType.index < world.economy.buildingTypes.count ? world.economy.buildingTypes[bType.index].name : "building"
                world.economy.buildings.constructions.remove(at: cIdx)
                summary = "Sabotaged \(bName) construction in \(pName)."
            } else {
                let T = world.economy.buildings.typeCount
                var bestType = -1
                var bestLvl = 0
                for t in 0..<T {
                    let lvl = world.economy.buildings.level[p.index * T + t]
                    if lvl > bestLvl {
                        bestLvl = lvl
                        bestType = t
                    }
                }
                if bestType >= 0 {
                    world.economy.buildings.setLevel(p, BuildingTypeID(bestType), max(0, bestLvl - 1))
                    if bestType < world.economy.buildingTypes.count,
                       case .fort = world.economy.buildingTypes[bestType].effect {
                        world.provinces.fortLevel[p.index] = max(0, world.provinces.fortLevel[p.index] - 1)
                        world.provinces.fortGarrison[p.index] = min(
                            world.provinces.fortGarrison[p.index],
                            world.provinces.maxGarrison(of: p)
                        )
                    }
                    let bName = bestType < world.economy.buildingTypes.count ? world.economy.buildingTypes[bestType].name : "building"
                    summary = "Damaged \(bName) in \(pName) (level \(bestLvl) → \(bestLvl - 1))."
                } else {
                    summary = "Sabotaged infrastructure in \(pName)."
                }
            }

        case .stealTechnology:
            let track = stealableTechTrack(in: world, from: owner, in: target, preferred: techTrack)!
            let nextLvl = min(TechRules.maxLevel, world.tech.level(owner, track) + 1)
            let baseCost = world.techRules.levelDef(track, level: nextLvl)?.baseCost ?? world.techRules.params.baseCost
            let gain = baseCost * SpyModel.stealTechProgressShare
            let slot = world.tech.slot(owner, track)
            if slot < world.tech.progress.count {
                world.tech.progress[slot] += gain
            }
            let cd = GameDate(year: date.year + SpyModel.stealTechCooldownYears, month: date.month, day: date.day)
            world.spies.cooldowns.set(owner: owner, target: target, action: .stealTechnology, until: cd)
            summary = "Stole \(track.displayName) technology from \(targetName) (+\(Int(gain.rounded())) research points)."
        }

        // Immediate discovery roll on the dedicated spy RNG stream.
        var rng = world.beginSpyRandom(random)
        let discChance = actionDiscoveryChance(in: world, from: owner, in: target, action: action)
        let caught = Double.random(in: 0..<1, using: &rng) < discChance
        world.endSpyRandom(rng)

        if caught {
            recordCaught(&world, offender: owner, victim: target, date: date, networkIndex: netIdx, incidentKind: action.rawValue, incidentSummary: summary)
            return SpyActionOutcome(ok: true, caught: true, message: "\(summary) Agents were caught!")
        } else {
            world.spies.incidents.append(
                victim: target,
                offender: nil,
                kind: action.rawValue,
                date: date,
                summary: summary
            )
            return SpyActionOutcome(ok: true, caught: false, message: summary)
        }
    }

    // MARK: - Player & AI Actions

    /// Starts (or resumes) building a spy network from `owner` in `target`.
    @discardableResult
    public static func startNetwork(
        _ world: inout World,
        from owner: CountryID,
        in target: CountryID,
        date: GameDate
    ) -> (ok: Bool, reason: String?) {
        guard owner.index >= 0, owner.index < world.countries.count,
              target.index >= 0, target.index < world.countries.count else {
            return (false, "Invalid country.")
        }
        guard owner != target else {
            return (false, "Cannot build a spy network in your own realm.")
        }
        guard !world.provinces(ownedBy: owner).isEmpty else {
            return (false, "Landless countries cannot run spy networks.")
        }
        guard !world.provinces(ownedBy: target).isEmpty else {
            return (false, "Target country holds no provinces.")
        }
        if let idx = world.spies.networks.index(from: owner, in: target) {
            if world.spies.networks.building[idx] {
                return (false, "Already building a spy network in \(world.countries.name[target.index]).")
            }
            if let until = world.spies.networks.frozenUntil[idx], until > date {
                return (false, "Spies were recently caught here; cannot resume until \(until).")
            }
            let cap = networkCap(in: world, for: owner)
            if activeNetworkCount(in: world, for: owner) >= cap {
                return (false, "Already running the maximum of \(cap) active spy networks.")
            }
            world.spies.networks.building[idx] = true
            world.spies.networks.frozenUntil[idx] = nil
            return (true, nil)
        }

        let cap = networkCap(in: world, for: owner)
        if activeNetworkCount(in: world, for: owner) >= cap {
            return (false, "Already running the maximum of \(cap) active spy networks.")
        }

        world.spies.networks.add(
            owner: owner,
            target: target,
            strength: 0.0,
            building: true,
            frozenUntil: nil,
            startedDate: date
        )
        return (true, nil)
    }

    /// Stops actively building a spy network from `owner` in `target` (it will decay −2/month).
    @discardableResult
    public static func stopNetwork(
        _ world: inout World,
        from owner: CountryID,
        in target: CountryID
    ) -> Bool {
        guard let idx = world.spies.networks.index(from: owner, in: target),
              world.spies.networks.building[idx] else {
            return false
        }
        world.spies.networks.building[idx] = false
        return true
    }

    /// Applies the consequences of `offender`'s spies being caught in `victim`.
    public static func recordCaught(
        _ world: inout World,
        offender: CountryID,
        victim: CountryID,
        date: GameDate,
        networkIndex: Int? = nil,
        incidentKind: String = "caught_building",
        incidentSummary: String? = nil
    ) {
        let idx = networkIndex ?? world.spies.networks.index(from: offender, in: victim)
        if let i = idx, i < world.spies.networks.count {
            world.spies.networks.strength[i] = max(0.0, world.spies.networks.strength[i] - SpyModel.caughtNetworkLoss)
            world.spies.networks.building[i] = false
            world.spies.networks.frozenUntil[i] = date.adding(days: SpyModel.caughtFreezeDays)
            world.spies.networks.suspectedByTarget[i] = false
            world.spies.networks.lastCaughtDate[i] = date
        }

        world.diplomacy.modifyOpinion(of: offender, by: victim, delta: SpyModel.caughtOpinionPenalty)
        world.diplomacy.modifyTrust(of: offender, by: victim, delta: SpyModel.caughtTrustPenalty)

        world.spies.strikes.add(offender: offender, victim: victim, date: date)
        world.spies.totalCaught += 1

        let offenderName = world.countries.name[offender.index]
        world.spies.incidents.append(
            victim: victim,
            offender: offender,
            kind: incidentKind,
            date: date,
            summary: incidentSummary ?? "Caught \(offenderName) spies building a network."
        )

        let strikes = recentStrikeCount(in: world, offender: offender, victim: victim, on: date)
        if strikes >= SpyModel.strikesForCB {
            let expiry = GameDate(year: date.year + SpyModel.cbDurationYears, month: date.month, day: date.day)
            let hadCB = hasEspionageCB(in: world, attacker: victim, against: offender, on: date)
            world.spies.espionageCBs.grant(victim: victim, against: offender, until: expiry)
            if !hadCB {
                world.spies.totalCBsGranted += 1
            }
        }
    }

    // MARK: - Monthly Tick

    public static func runMonthly(_ world: inout World, date: GameDate, random: inout GameRandom) {
        var rng = world.beginSpyRandom(random)
        defer { world.endSpyRandom(rng) }

        // 1. Prune expired Espionage CBs.
        var cbIdx = world.spies.espionageCBs.count - 1
        while cbIdx >= 0 {
            if world.spies.espionageCBs.expiry[cbIdx] <= date {
                world.spies.espionageCBs.remove(at: cbIdx)
            }
            cbIdx -= 1
        }

        // 2. Prune strikes older than the 10-year window.
        let strikeCutoff = GameDate(year: date.year - SpyModel.strikeWindowYears, month: date.month, day: date.day)
        var sIdx = world.spies.strikes.count - 1
        while sIdx >= 0 {
            if world.spies.strikes.date[sIdx] < strikeCutoff {
                world.spies.strikes.remove(at: sIdx)
            }
            sIdx -= 1
        }

        // 2b. Prune expired action cooldowns and spy-fomented unrest effects.
        var cdIdx = world.spies.cooldowns.count - 1
        while cdIdx >= 0 {
            if world.spies.cooldowns.expiry[cdIdx] <= date {
                world.spies.cooldowns.remove(at: cdIdx)
            }
            cdIdx -= 1
        }
        var uIdx = world.spies.unrestEffects.count - 1
        while uIdx >= 0 {
            if world.spies.unrestEffects.expiry[uIdx] <= date {
                world.spies.unrestEffects.remove(at: uIdx)
            }
            uIdx -= 1
        }

        // Track which countries still hold at least one province.
        var landed = Array(repeating: false, count: world.countries.count)
        for p in 0..<world.provinces.count {
            if let o = world.provinces.owner[p], o.index < landed.count {
                landed[o.index] = true
            }
        }

        // 3. Enforce network cap if a country's Spymaster Intrigue dropped below 14.
        var activeByCountry = Array(repeating: 0, count: world.countries.count)
        for i in 0..<world.spies.networks.count where world.spies.networks.building[i] {
            let o = world.spies.networks.owner[i]
            guard o.index < activeByCountry.count else { continue }
            let cap = networkCap(in: world, for: o)
            if activeByCountry[o.index] >= cap {
                world.spies.networks.building[i] = false
            } else {
                activeByCountry[o.index] += 1
            }
        }

        // 4. Advance growth, discovery, suspicion, and decay.
        var removeIndices: [Int] = []
        let count = world.spies.networks.count
        for i in 0..<count {
            let owner = world.spies.networks.owner[i]
            let target = world.spies.networks.target[i]
            if owner.index >= landed.count || target.index >= landed.count || !landed[owner.index] || !landed[target.index] {
                removeIndices.append(i)
                continue
            }

            if world.spies.networks.building[i] {
                if let until = world.spies.networks.frozenUntil[i], until > date {
                    world.spies.networks.building[i] = false
                    continue
                }
                let gain = monthlyGrowth(in: world, from: owner, in: target)
                let newStrength = min(SpyModel.maxStrength, world.spies.networks.strength[i] + gain)
                world.spies.networks.strength[i] = newStrength

                if newStrength >= SpyModel.discoveryMinStrength {
                    let discChance = monthlyDiscoveryChance(in: world, from: owner, in: target, strength: newStrength)
                    if Double.random(in: 0..<1, using: &rng) < discChance {
                        recordCaught(&world, offender: owner, victim: target, date: date, networkIndex: i)
                        continue
                    }
                    if !world.spies.networks.suspectedByTarget[i] && newStrength >= SpyModel.suspicionMinStrength {
                        let suspChance = min(0.60, discChance * SpyModel.suspicionMultiplier)
                        if Double.random(in: 0..<1, using: &rng) < suspChance {
                            world.spies.networks.suspectedByTarget[i] = true
                        }
                    }
                }
            } else {
                let decayed = max(SpyModel.minStrength, world.spies.networks.strength[i] - SpyModel.monthlyDecay)
                world.spies.networks.strength[i] = decayed
                let frozen = world.spies.networks.frozenUntil[i].map { $0 > date } ?? false
                if decayed <= 0.0 && !frozen {
                    removeIndices.append(i)
                }
            }
        }

        // Remove dead/decayed entries in reverse index order.
        for idx in removeIndices.reversed() {
            world.spies.networks.remove(at: idx)
        }
    }
}
