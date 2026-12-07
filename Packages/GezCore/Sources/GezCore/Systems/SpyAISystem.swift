import Foundation

/// Phase 24 (part 3): Computer espionage AI.
/// Computer realms build spy networks in rivals, war enemies, hostile neighbours,
/// and nearby tech leaders (never allies or subjects), using the exact same rules
/// and discovery odds against players and AI alike. All randomness flows through
/// `World.beginSpyRandom` so other systems' luck never shifts.
public enum SpyAISystem {

    /// Minimum treasury kept by AI before spending gold on Back Rebels / Sabotage Building.
    private static let minTreasuryForPaidAction: Double = 120.0

    public static func runMonthly(_ world: inout World, date: GameDate, random: inout GameRandom) {
        let C = world.countries.count
        guard C > 1 else { return }

        var rng = world.beginSpyRandom(random)
        defer { world.endSpyRandom(rng) }

        // Precompute landed countries and neighbour lists in a single province pass.
        var landed = Array(repeating: false, count: C)
        var neighbors = Array(repeating: Set<CountryID>(), count: C)
        for p in 0..<world.provinces.count {
            guard let o = world.provinces.owner[p], o.index < C else { continue }
            landed[o.index] = true
            for nb in world.provinces.neighbors[p] {
                if let no = world.provinces.owner[nb.index], no != o, no.index < C {
                    neighbors[o.index].insert(no)
                }
            }
        }

        // Precompute active war enemies per country.
        var warEnemies = Array(repeating: Set<CountryID>(), count: C)
        for war in world.diplomacy.wars {
            for a in war.attackers where a.index < C {
                for d in war.defenders where d.index < C {
                    warEnemies[a.index].insert(d)
                    warEnemies[d.index].insert(a)
                }
            }
        }

        // 1. Stop AI networks targeting new allies, subjects, or overlords.
        for i in 0..<world.spies.networks.count where world.spies.networks.building[i] {
            let o = world.spies.networks.owner[i]
            let t = world.spies.networks.target[i]
            if world.humanCountries.contains(o) { continue }
            if isFriendly(world, o, t) {
                world.spies.networks.building[i] = false
            }
        }

        // 2. Fire active actions sparingly for AI countries with strong networks.
        var actedThisMonth = Set<CountryID>()
        let netCount = world.spies.networks.count
        for i in 0..<netCount {
            guard i < world.spies.networks.count else { break }
            let o = world.spies.networks.owner[i]
            let t = world.spies.networks.target[i]
            guard o.index < C, t.index < C,
                  landed[o.index], landed[t.index],
                  !world.humanCountries.contains(o),
                  !actedThisMonth.contains(o),
                  !isFriendly(world, o, t) else { continue }

            let strength = world.spies.networks.strength[i]
            guard strength >= SpyModel.sabotageReputationCost else { continue }

            let atWar = warEnemies[o.index].contains(t)
            let opinion = world.diplomacy.opinion(of: t, by: o)
            let treasury = world.countries.treasury[o.index]

            // Priority 1: Steal Technology when target is ahead.
            if strength >= SpyModel.stealTechnologyCost,
               SpySystem.canPerformAction(.stealTechnology, in: world, from: o, in: t, date: date).ok,
               Double.random(in: 0..<1, using: &rng) < 0.30 {
                world.endSpyRandom(rng)
                var dummy = random
                _ = SpySystem.performAction(.stealTechnology, in: &world, from: o, in: t, date: date, random: &dummy)
                rng = world.beginSpyRandom(random)
                actedThisMonth.insert(o)
                continue
            }

            // Priority 2: Back Rebels during war or deep rivalry (opinion <= -50).
            if strength >= SpyModel.backRebelsCost,
               treasury >= minTreasuryForPaidAction,
               (atWar || opinion <= -50),
               SpySystem.canPerformAction(.backRebels, in: world, from: o, in: t, date: date).ok,
               Double.random(in: 0..<1, using: &rng) < (atWar ? 0.18 : 0.10) {
                world.endSpyRandom(rng)
                var dummy = random
                _ = SpySystem.performAction(.backRebels, in: &world, from: o, in: t, date: date, random: &dummy)
                rng = world.beginSpyRandom(random)
                actedThisMonth.insert(o)
                continue
            }

            // Priority 3: Sabotage Building during war or deep rivalry (opinion <= -60).
            if strength >= SpyModel.sabotageBuildingCost,
               treasury >= minTreasuryForPaidAction,
               (atWar || opinion <= -60),
               SpySystem.canPerformAction(.sabotageBuilding, in: world, from: o, in: t, date: date).ok,
               Double.random(in: 0..<1, using: &rng) < (atWar ? 0.14 : 0.08) {
                world.endSpyRandom(rng)
                var dummy = random
                _ = SpySystem.performAction(.sabotageBuilding, in: &world, from: o, in: t, date: date, random: &dummy)
                rng = world.beginSpyRandom(random)
                actedThisMonth.insert(o)
                continue
            }

            // Priority 4: Sabotage Reputation against rivals/enemies (opinion <= -40).
            if (atWar || opinion <= -40),
               SpySystem.canPerformAction(.sabotageReputation, in: world, from: o, in: t, date: date).ok,
               Double.random(in: 0..<1, using: &rng) < 0.10 {
                world.endSpyRandom(rng)
                var dummy = random
                _ = SpySystem.performAction(.sabotageReputation, in: &world, from: o, in: t, date: date, random: &dummy)
                rng = world.beginSpyRandom(random)
                actedThisMonth.insert(o)
                continue
            }
        }

        // 3. Start new networks (staggered every 3 months per country for fast ticks).
        for cIdx in 0..<C where landed[cIdx] && ((cIdx + date.month) % 3 == 0) {
            let country = CountryID(cIdx)
            if world.humanCountries.contains(country) { continue }

            let cap = SpySystem.networkCap(in: world, for: country)
            let active = SpySystem.activeNetworkCount(in: world, for: country)
            if active >= cap { continue }

            // Gather candidate targets: war enemies + neighbours.
            var candidates = neighbors[cIdx]
            for e in warEnemies[cIdx] { candidates.insert(e) }
            if candidates.isEmpty { continue }

            var bestTarget: CountryID? = nil
            var bestScore = 0

            for target in candidates.sorted(by: { $0.index < $1.index }) {
                guard landed[target.index],
                      !isFriendly(world, country, target),
                      !SpySystem.isBuildingNetwork(in: world, from: country, in: target),
                      SpySystem.frozenUntil(in: world, from: country, in: target, on: date) == nil else {
                    continue
                }

                var score = 0
                if warEnemies[cIdx].contains(target) {
                    score += 100
                }
                let op = world.diplomacy.opinion(of: target, by: country)
                if op <= -25 {
                    score += 45 + min(40, (-op) / 2)
                }
                // Tech leader bonus: encourages catching up on tech.
                var maxGap = 0
                for track in TechTrack.allCases {
                    let gap = world.tech.level(target, track) - world.tech.level(country, track)
                    if gap > maxGap { maxGap = gap }
                }
                if maxGap > 0 {
                    score += 35 * maxGap
                }
                if world.greatPowers.isGreatPower(target) {
                    score += 15
                }

                if score > bestScore {
                    bestScore = score
                    bestTarget = target
                }
            }

            // Require a real motive (war, hostility, or tech gap) so peaceful minors don't spy randomly.
            if let chosen = bestTarget, bestScore >= 35 {
                if Double.random(in: 0..<1, using: &rng) < 0.35 {
                    _ = SpySystem.startNetwork(&world, from: country, in: chosen, date: date)
                }
            }
        }
    }

    private static func isFriendly(_ world: World, _ a: CountryID, _ b: CountryID) -> Bool {
        if a == b { return true }
        if world.diplomacy.areAllies(a, b) { return true }
        if world.countries.overlord[a.index] == b || world.countries.overlord[b.index] == a { return true }
        return false
    }
}
