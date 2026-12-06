import Foundation

/// Phase 23: Computer plotting AI.
/// Computer rulers, great vassals, heirs, and rivals start plots, recruit helpers,
/// assign Spymasters to dig for secrets, and spend blackmail hooks.
/// Human players are targeted by the exact same rules as AI realms (owner's pick).
public enum PlotAISystem {

    public static func runMonthly(_ world: inout World, date: GameDate, random: inout GameRandom) {
        let countryCount = world.countries.count
        guard countryCount > 0 else { return }

        // Evaluate 1/3 of countries each month (every country evaluated 4x/year) to keep ticks fast.
        let slice = (date.month - 1) % 3

        // Build neighbor lookup once per month for countries in this slice.
        var neighbors: [[CountryID]] = Array(repeating: [], count: countryCount)
        var ownedCount = [Int](repeating: 0, count: countryCount)
        for p in 0..<world.provinces.count {
            guard let owner = world.provinces.owner[p], owner.index < countryCount else { continue }
            ownedCount[owner.index] += 1
            if owner.index % 3 != slice { continue }
            for n in world.provinces.neighbors[p] {
                if let other = world.provinces.owner[n.index], other != owner,
                   !neighbors[owner.index].contains(other) {
                    neighbors[owner.index].append(other)
                }
            }
        }

        for cIdx in 0..<countryCount where cIdx % 3 == slice && ownedCount[cIdx] > 0 {
            let country = CountryID(cIdx)
            let isHuman = world.humanCountries.contains(country)

            // 1. Computer rulers: start plots, recruit helpers, assign spymaster, spend hooks.
            if !isHuman {
                runRulerAI(&world, country: country, neighbors: neighbors[cIdx], date: date, random: &random)
            }

            // 2. Ambitious heirs and disgruntled great vassals plot in BOTH AI and human realms.
            runCourtIntrigueAI(&world, country: country, date: date, random: &random)
        }

        // 3. Recruit helpers for active AI-led hostile plots (once per quarter).
        if date.month % 3 == 1 {
            recruitHelpersForAIPlots(&world, date: date, random: &random)
        }
    }

    private static func runRulerAI(
        _ world: inout World,
        country: CountryID,
        neighbors: [CountryID],
        date: GameDate,
        random: inout GameRandom
    ) {
        let ch = world.people.characters
        guard let ruler = world.countries.ruler[country.index],
              ch.isAlive(ruler),
              ch.age(ruler, on: date) >= CharacterSystem.adultAge,
              !world.intrigue.prisoners.isImprisoned(ruler) else { return }

        // Spend any active hooks first.
        spendAIHooks(&world, country: country, date: date)

        // Manage Spymaster digging vs home defense.
        updateAISpymaster(&world, country: country, neighbors: neighbors, random: &random)

        // Don't stack multiple ruler plots.
        guard PlotSystem.activePlots(in: world, by: ruler).isEmpty else { return }

        // Base quarterly chance (~10%/year), shaped by personality traits.
        var chance = 0.025
        if hasTrait(world, ruler, "schemer") { chance += 0.04 }
        if hasTrait(world, ruler, "deceitful") { chance += 0.025 }
        if hasTrait(world, ruler, "ambitious") { chance += 0.02 }
        if hasTrait(world, ruler, "cruel") { chance += 0.01 }
        if hasTrait(world, ruler, "content") || hasTrait(world, ruler, "honest") || hasTrait(world, ruler, "kind") {
            chance *= 0.35
        }
        guard random.unit() < chance else { return }

        let validNeighbors = neighbors.filter { n in
            guard let nr = world.countries.ruler[n.index] else { return false }
            return ch.isAlive(nr) && !world.intrigue.prisoners.isImprisoned(nr)
        }
        guard !validNeighbors.isEmpty else { return }

        // Priority 1: Blackmail a neighbour ruler if we know a secret on them and lack a hook.
        for n in validNeighbors {
            guard let nr = world.countries.ruler[n.index] else { continue }
            if !PlotSystem.knownSecrets(world, of: nr, knownBy: country).isEmpty,
               PlotSystem.activeHook(world, holderCountry: country, on: nr, date: date) == nil {
                _ = PlotSystem.startPlot(&world, kind: .blackmail, plotter: ruler, plotterCountry: country, target: nr, targetCountry: n, date: date)
                return
            }
        }

        // Priority 2: Pick a target and plot kind based on opinion and traits.
        let hostileTargets = validNeighbors.filter { world.diplomacy.opinion(of: $0, by: country) < -35 }
        let neutralTargets = validNeighbors.filter {
            let op = world.diplomacy.opinion(of: $0, by: country)
            return op >= -35 && op <= 50
        }

        let roll = random.unit()
        if !hostileTargets.isEmpty && roll < 0.55 {
            let targetCountry = hostileTargets[Int(random.next() % UInt64(hostileTargets.count))]
            guard let targetRuler = world.countries.ruler[targetCountry.index] else { return }
            let op = world.diplomacy.opinion(of: targetCountry, by: country)
            let canMurder = op < -55 && !hasTrait(world, ruler, "kind") && !hasTrait(world, ruler, "honest")
            if canMurder && random.unit() < 0.35 {
                _ = PlotSystem.startPlot(&world, kind: .murder, plotter: ruler, plotterCountry: country, target: targetRuler, targetCountry: targetCountry, date: date)
            } else {
                // Claim a throne if we don't already hold a succession CB.
                let hasCB = world.events.grantedCBs.contains {
                    $0.country == country && $0.target == targetCountry && $0.casusBelli == .succession && $0.expiry > date
                }
                if !hasCB {
                    _ = PlotSystem.startPlot(&world, kind: .claimThrone, plotter: ruler, plotterCountry: country, target: targetRuler, targetCountry: targetCountry, date: date)
                }
            }
        } else if !neutralTargets.isEmpty {
            let targetCountry = neutralTargets[Int(random.next() % UInt64(neutralTargets.count))]
            guard let targetRuler = world.countries.ruler[targetCountry.index] else { return }
            let kind: PlotKind = (random.unit() < 0.25 && ch.female[ruler.index] != ch.female[targetRuler.index]) ? .seduce : .sway
            _ = PlotSystem.startPlot(&world, kind: kind, plotter: ruler, plotterCountry: country, target: targetRuler, targetCountry: targetCountry, date: date)
        }
    }

    private static func runCourtIntrigueAI(
        _ world: inout World,
        country: CountryID,
        date: GameDate,
        random: inout GameRandom
    ) {
        let ch = world.people.characters
        guard let ruler = world.countries.ruler[country.index], ch.isAlive(ruler) else { return }
        let lowStab = country.index < world.government.count && world.government.stability[country.index] <= 0

        // Ambitious/deceitful adult heir who dislikes the ruler may plot a coup or murder.
        if let heir = world.countries.heir[country.index],
           heir != ruler,
           ch.isAlive(heir),
           ch.age(heir, on: date) >= CharacterSystem.adultAge,
           !world.intrigue.prisoners.isImprisoned(heir),
           ch.skill(heir, .intrigue) >= 8,
           PlotSystem.activePlots(in: world, by: heir).isEmpty {
            let ambitiousOrDark = hasTrait(world, heir, "ambitious") || hasTrait(world, heir, "deceitful") || hasTrait(world, heir, "cruel") || hasTrait(world, heir, "schemer")
            let op = CharacterSystem.opinion(world, heir, of: ruler)
            if ambitiousOrDark && op < -20 && random.unit() < 0.02 {
                let kind: PlotKind = lowStab ? .nobleCoup : .murder
                _ = PlotSystem.startPlot(&world, kind: kind, plotter: heir, plotterCountry: country, target: ruler, targetCountry: country, date: date)
            }
        }

        // Disgruntled ambitious great vassals in unstable realms may plot a noble coup.
        if lowStab {
            for v in VassalSystem.vassals(world, of: country) where ch.isAlive(v) && !world.intrigue.prisoners.isImprisoned(v) {
                guard PlotSystem.activePlots(in: world, by: v).isEmpty else { continue }
                let op = VassalSystem.opinionOfLiege(world, v, country)
                if op < -60 && (hasTrait(world, v, "ambitious") || hasTrait(world, v, "schemer")) && random.unit() < 0.03 {
                    _ = PlotSystem.startPlot(&world, kind: .nobleCoup, plotter: v, plotterCountry: country, target: ruler, targetCountry: country, date: date)
                    break
                }
            }
        }
    }

    private static func updateAISpymaster(
        _ world: inout World,
        country: CountryID,
        neighbors: [CountryID],
        random: inout GameRandom
    ) {
        // Pull Spymaster home immediately if a plot is suspected against us.
        if !PlotSystem.suspectedPlots(in: world, against: country).isEmpty {
            PlotSystem.setSpymasterDigTarget(&world, country: country, target: nil)
            return
        }
        guard PlotSystem.spymasterIntrigue(world, for: country) >= 8 else {
            PlotSystem.setSpymasterDigTarget(&world, country: country, target: nil)
            return
        }
        // Only adjust occasionally.
        guard random.unit() < 0.15 else { return }
        let rivals = neighbors.filter { world.diplomacy.opinion(of: $0, by: country) < -40 }
        if let target = rivals.first {
            PlotSystem.setSpymasterDigTarget(&world, country: country, target: target)
        } else {
            PlotSystem.setSpymasterDigTarget(&world, country: country, target: nil)
        }
    }

    private static func spendAIHooks(_ world: inout World, country: CountryID, date: GameDate) {
        let h = world.intrigue.hooks
        for i in 0..<h.count where !h.used[i] && h.holderCountry[i] == country && h.expiry[i] > date {
            let target = h.target[i]
            let hid = h.id[i]
            if PlotSystem.isPlottingAgainst(world, character: target, country: country) {
                _ = PlotSystem.useHook(&world, hookID: hid, use: .abandonPlot, by: country, date: date)
            } else {
                _ = PlotSystem.useHook(&world, hookID: hid, use: .demandGold, by: country, date: date)
            }
        }
    }

    private static func recruitHelpersForAIPlots(_ world: inout World, date: GameDate, random: inout GameRandom) {
        let count = world.intrigue.plots.count
        let ch = world.people.characters
        for i in 0..<count {
            guard world.intrigue.plots.active[i],
                  world.intrigue.plots.kind[i].allowsHelpers,
                  world.intrigue.plots.helpers[i].count < 2,
                  world.intrigue.plots.progress[i] < 60.0 else { continue }

            let plotterCountry = world.intrigue.plots.plotterCountry[i]
            // Don't hijack human-led plots.
            let plotter = world.intrigue.plots.plotter[i]
            if world.humanCountries.contains(plotterCountry), world.countries.ruler[plotterCountry.index] == plotter {
                continue
            }

            let targetCountry = world.intrigue.plots.targetCountry[i]
            let target = world.intrigue.plots.target[i]
            let plotID = world.intrigue.plots.id[i]

            // Check vassals of targetCountry first (natural conspirators).
            let candidates = VassalSystem.vassals(world, of: targetCountry)
            for cand in candidates where cand != plotter && cand != target && ch.isAlive(cand)
                && !world.intrigue.prisoners.isImprisoned(cand)
                && !world.intrigue.plots.helpers[i].contains(cand) {
                if PlotSystem.helperAcceptance(world, plotIndex: i, candidate: cand, bribe: false, useHook: false, date: date) > 0 {
                    _ = PlotSystem.inviteHelper(&world, plotID: plotID, helper: cand, by: plotterCountry, bribe: false, useHook: false, date: date)
                    break
                } else if world.countries.treasury[plotterCountry.index] >= 125.0,
                          PlotSystem.helperAcceptance(world, plotIndex: i, candidate: cand, bribe: true, useHook: false, date: date) > 0,
                          random.unit() < 0.25 {
                    _ = PlotSystem.inviteHelper(&world, plotID: plotID, helper: cand, by: plotterCountry, bribe: true, useHook: false, date: date)
                    break
                }
            }
        }
    }

    private static func hasTrait(_ world: World, _ c: CharacterID, _ key: String) -> Bool {
        guard let tid = world.people.traits.id(forKey: key) else { return false }
        return world.people.characters.traits[c.index].contains(tid)
    }
}
