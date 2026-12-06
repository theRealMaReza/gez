import Foundation

/// Monthly calculation, grace-period tracking, and war intervention for Phase 25 Great Powers.
public enum GreatPowersSystem {

    /// Recomputes every country's Great Power score and updates the top-8 list.
    /// Pass `advanceGrace: false` during initial scenario setup so starting ranks are set cleanly without grace timers.
    public static func refreshRankings(_ world: inout World, advanceGrace: Bool = true) {
        let C = world.countries.count
        guard C > 0 else { return }
        world.greatPowers.resize(countries: C)

        // 1. Aggregate province count and own development per country.
        var provCount = [Int](repeating: 0, count: C)
        var ownDev = [Double](repeating: 0.0, count: C)
        for p in 0..<world.provinces.count {
            if let owner = world.provinces.owner[p], owner.index < C {
                provCount[owner.index] += 1
                ownDev[owner.index] += Double(max(1, world.provinces.development[p]))
            }
        }

        // 2. Add 50% of direct subjects' development to their overlord.
        var devWithSubjects = ownDev
        for c in 0..<C {
            if let overlord = world.countries.overlord[c], overlord.index < C {
                devWithSubjects[overlord.index] += ownDev[c] * GreatPowerRules.subjectDevelopmentWeight
            }
        }

        // 3. Aggregate living non-rebel soldiers per country.
        var soldiers = [Int](repeating: 0, count: C)
        let armies = world.military.armies
        for i in 0..<armies.count {
            guard armies.alive[i], !armies.isRebel[i] else { continue }
            let ownerIdx = armies.owner[i].index
            guard ownerIdx >= 0 && ownerIdx < C else { continue }
            var men = 0
            for reg in armies.regiments[i] { men += reg.men }
            soldiers[ownerIdx] += men
        }

        // 4. Compute component scores and collect eligible (independent, landed) candidates.
        var eligible: [Int] = []
        eligible.reserveCapacity(C)

        for c in 0..<C {
            let cid = CountryID(c)
            let isLanded = provCount[c] > 0
            let isIndependent = world.countries.overlord[c] == nil

            let dScore = isLanded ? devWithSubjects[c] : 0.0
            let aScore = isLanded ? (Double(soldiers[c]) / 1000.0) * GreatPowerRules.armyScorePerThousand : 0.0
            let iScore = isLanded ? max(0.0, world.countries.lastMonthlyIncome[c]) * GreatPowerRules.incomeScoreMultiplier : 0.0
            let totalTech = world.tech.level(cid, .administrative)
                + world.tech.level(cid, .diplomatic)
                + world.tech.level(cid, .military)
            let tScore = isLanded ? Double(totalTech) * GreatPowerRules.techScorePerLevel : 0.0
            let bonus = (isLanded && c < world.greatPowers.scoreBonus.count) ? world.greatPowers.scoreBonus[c] : 0.0
            let total = max(0.0, dScore + aScore + iScore + tScore + bonus)

            world.greatPowers.devScores[c] = dScore
            world.greatPowers.armyScores[c] = aScore
            world.greatPowers.incomeScores[c] = iScore
            world.greatPowers.techScores[c] = tScore
            world.greatPowers.scores[c] = total

            if isLanded && isIndependent {
                eligible.append(c)
            }
        }

        // Deterministic sort: higher total score, then higher dev score, then lower country index.
        eligible.sort { a, b in
            let sa = world.greatPowers.scores[a]
            let sb = world.greatPowers.scores[b]
            if sa != sb { return sa > sb }
            let da = world.greatPowers.devScores[a]
            let db = world.greatPowers.devScores[b]
            if da != db { return da > db }
            return a < b
        }

        let topCount = min(GreatPowerRules.maxGreatPowers, eligible.count)
        let newTop = Array(eligible.prefix(topCount))
        var newRank = [Int](repeating: 0, count: C)
        for (pos, idx) in newTop.enumerated() {
            newRank[idx] = pos + 1
        }

        // 5. Update grace periods when advancing monthly.
        if advanceGrace {
            for c in 0..<C {
                let wasTop = world.greatPowers.rank[c] > 0
                let isTop = newRank[c] > 0
                let canKeepGrace = provCount[c] > 0 && world.countries.overlord[c] == nil

                if isTop {
                    world.greatPowers.graceMonthsLeft[c] = 0
                } else if !canKeepGrace {
                    // Annexed or subjugated: immediately lose Great Power status.
                    world.greatPowers.graceMonthsLeft[c] = 0
                } else if wasTop {
                    // Just fell out of the top 8: start 5-year grace period.
                    world.greatPowers.graceMonthsLeft[c] = GreatPowerRules.gracePeriodMonths
                } else if world.greatPowers.graceMonthsLeft[c] > 0 {
                    world.greatPowers.graceMonthsLeft[c] -= 1
                }
            }
        } else {
            for c in 0..<C {
                world.greatPowers.graceMonthsLeft[c] = 0
            }
        }

        world.greatPowers.rank = newRank
        world.greatPowers.topEight = newTop.map { CountryID($0) }
    }

    /// Monthly tick: refreshes Great Power rankings/grace periods and runs AI intervention checks.
    public static func runMonthly(_ world: inout World, date: GameDate, random: inout GameRandom) {
        refreshRankings(&world, advanceGrace: true)
        runAIIntervention(&world, date: date, random: &random)
    }

    // MARK: - War Intervention

    /// Checks whether `greatPower` is allowed to intervene in `warID` on `side`.
    public static func canIntervene(
        greatPower: CountryID,
        inWar warID: String,
        onSide side: WarSide,
        in world: World
    ) -> InterventionValidation {
        guard greatPower.index >= 0 && greatPower.index < world.countries.count else {
            return .invalid(reason: "Invalid country.")
        }
        guard world.greatPowers.isGreatPower(greatPower) else {
            return .invalid(reason: "Only Great Powers can intervene in foreign wars.")
        }
        guard world.countries.overlord[greatPower.index] == nil else {
            return .invalid(reason: "Subjects cannot intervene in wars.")
        }
        guard !world.provinces(ownedBy: greatPower).isEmpty else {
            return .invalid(reason: "A landless realm cannot intervene.")
        }
        guard let war = world.diplomacy.wars.first(where: { $0.id == warID }) else {
            return .invalid(reason: "War not found.")
        }
        guard !war.isParticipant(greatPower) else {
            return .invalid(reason: "Already fighting in this war.")
        }

        let allySide = side == .attacker ? war.attackers : war.defenders
        let enemySide = side == .attacker ? war.defenders : war.attackers
        let allyLeader = side == .attacker ? war.primaryAttacker : war.primaryDefender
        let enemyLeader = side == .attacker ? war.primaryDefender : war.primaryAttacker

        // Cannot join a side if already at war with someone on that side.
        for ally in allySide {
            if world.diplomacy.isAtWar(greatPower, ally) {
                return .invalid(reason: "Already at war with \(world.countries.name[ally.index]).")
            }
        }
        // Cannot intervene against a country with an active truce.
        if world.diplomacy.hasTruce(greatPower, enemyLeader) {
            return .invalid(reason: "Cannot intervene while holding a truce with \(world.countries.name[enemyLeader.index]).")
        }

        let ourGPs = allySide.filter { world.greatPowers.isGreatPower($0) }.count
        let enemyGPs = enemySide.filter { world.greatPowers.isGreatPower($0) }.count

        // Rule A: Balance of power between Great Powers (enemy side has more GPs and our side has >= 1 GP).
        if enemyGPs > ourGPs && ourGPs >= 1 {
            return .valid(reason: "Restore the balance of power (\(enemyGPs) vs \(ourGPs) Great Powers)")
        }

        // Rule B: A Great Power is beating a smaller non-GP realm by 25%+ war score in the same region or neighbourhood.
        if enemyGPs >= 1 && ourGPs == 0 {
            let enemyWS = side == .attacker ? -war.warScore : war.warScore
            if enemyWS >= GreatPowerRules.bullyInterventionMinWarScore {
                let inReach = world.areNeighbors(greatPower, enemyLeader)
                    || world.areNeighbors(greatPower, allyLeader)
                    || sameRegion(greatPower, allyLeader, in: world)
                    || sameRegion(greatPower, enemyLeader, in: world)
                if inReach {
                    return .valid(reason: "Check a rival Great Power's expansion (\(Int((enemyWS * 100).rounded()))% war score)")
                } else {
                    return .invalid(reason: "Too far from this conflict to intervene.")
                }
            }
            return .invalid(reason: "The opposing Great Power is not yet winning decisively (needs 25%+ war score).")
        }

        return .invalid(reason: "The opposing side does not have more Great Powers.")
    }

    /// Executes a Great Power intervention in `warID` on `side`.
    @discardableResult
    public static func intervene(
        greatPower: CountryID,
        inWar warID: String,
        onSide side: WarSide,
        date: GameDate,
        in world: inout World
    ) -> InterventionValidation {
        let check = canIntervene(greatPower: greatPower, inWar: warID, onSide: side, in: world)
        guard check.isValid else { return check }
        guard var war = world.diplomacy.wars.first(where: { $0.id == warID }) else {
            return .invalid(reason: "War not found.")
        }

        let allyLeader = side == .attacker ? war.primaryAttacker : war.primaryDefender
        let enemySide = side == .attacker ? war.defenders : war.attackers

        // Add the Great Power and its non-tributary subjects to the chosen side.
        var joiners: [CountryID] = [greatPower]
        for s in world.countries.subjects(of: greatPower)
            where world.countries.subjectType[s.index] != .tributary && !war.isParticipant(s) {
            joiners.append(s)
        }

        for j in joiners {
            if side == .attacker {
                war.addAttacker(j)
            } else {
                war.addDefender(j)
            }
        }
        world.diplomacy.updateWar(war)

        // Break conflicting treaties with enemy war leader & set war hostility.
        let enemyLeader = side == .attacker ? war.primaryDefender : war.primaryAttacker
        world.diplomacy.removeTreaty(.alliance, between: greatPower, and: enemyLeader)
        world.diplomacy.removeTreaty(.guarantee, between: greatPower, and: enemyLeader)
        world.diplomacy.removeTreaty(.nonAggression, between: greatPower, and: enemyLeader)

        for j in joiners {
            for enemy in enemySide {
                world.diplomacy.setOpinion(of: enemy, by: j, value: -100)
                world.diplomacy.setOpinion(of: j, by: enemy, value: -100)
                world.diplomacy.setTrust(of: enemy, by: j, value: min(10, world.diplomacy.trust(of: enemy, by: j)))
                world.diplomacy.setTrust(of: j, by: enemy, value: min(10, world.diplomacy.trust(of: j, by: enemy)))
            }
        }

        // Gratitude from the rescued war leader.
        world.diplomacy.modifyOpinion(of: greatPower, by: allyLeader, delta: GreatPowerRules.interventionOpinionBoost)

        return check
    }

    /// Lists all wars in which `country` can currently intervene.
    public static func availableInterventions(for country: CountryID, in world: World) -> [AvailableIntervention] {
        guard world.greatPowers.isGreatPower(country) else { return [] }
        var out: [AvailableIntervention] = []
        for war in world.diplomacy.wars {
            for side in WarSide.allCases {
                if case .valid(let reason) = canIntervene(greatPower: country, inWar: war.id, onSide: side, in: world) {
                    let allyLeader = side == .attacker ? war.primaryAttacker : war.primaryDefender
                    let enemyLeader = side == .attacker ? war.primaryDefender : war.primaryAttacker
                    out.append(AvailableIntervention(
                        warID: war.id,
                        warName: war.name,
                        side: side,
                        allyLeader: allyLeader,
                        enemyLeader: enemyLeader,
                        reason: reason
                    ))
                }
            }
        }
        return out
    }

    /// Conservative AI intervention so Great Powers check runaway rivals without turning every war into a world war.
    private static func runAIIntervention(_ world: inout World, date: GameDate, random: inout GameRandom) {
        let candidates = world.greatPowers.topEight
        guard !candidates.isEmpty, !world.diplomacy.wars.isEmpty else { return }

        for gp in candidates {
            guard !world.humanCountries.contains(gp) else { continue }
            guard world.countries.bankruptMonthsLeft[gp.index] == 0 else { continue }
            // Never intervene if already busy in a war.
            guard world.diplomacy.activeWars(for: gp).isEmpty else { continue }
            // Need a meaningful standing army to project power.
            guard world.totalSoldiers(of: gp) >= 8_000 else { continue }

            let options = availableInterventions(for: gp, in: world)
            guard !options.isEmpty else { continue }

            for opt in options {
                guard let war = world.diplomacy.wars.first(where: { $0.id == opt.warID }) else { continue }
                let totalGPsInWar = (war.attackers + war.defenders).filter { world.greatPowers.isGreatPower($0) }.count
                guard totalGPsInWar < GreatPowerRules.aiMaxGreatPowersInWar else { continue }

                let opEnemy = world.diplomacy.opinion(of: opt.enemyLeader, by: gp)
                let aeEnemy = world.diplomacy.aggressiveExpansion(of: opt.enemyLeader, by: gp)
                let opAlly = world.diplomacy.opinion(of: opt.allyLeader, by: gp)

                // Intervene only against disliked / aggressive rivals, and not to save a hated enemy.
                guard (opEnemy <= -25 || aeEnemy >= 25.0) && opAlly >= -20 else { continue }

                if Double.random(in: 0..<1, using: &random) < GreatPowerRules.aiMonthlyInterventionChance {
                    _ = intervene(greatPower: gp, inWar: opt.warID, onSide: opt.side, date: date, in: &world)
                    break // At most one intervention per GP
                }
            }
        }
    }

    private static func sameRegion(_ a: CountryID, _ b: CountryID, in world: World) -> Bool {
        guard let capA = world.countries.capital[a.index],
              let capB = world.countries.capital[b.index] else { return false }
        return world.regionName(of: capA) == world.regionName(of: capB)
    }
}
