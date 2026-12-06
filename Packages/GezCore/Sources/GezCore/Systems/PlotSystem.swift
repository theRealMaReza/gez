import Foundation

/// Phase 23: CK3-style plot engine, secrets, blackmail hooks, prisoners, exiles,
/// and "found out" punishments. All randomness flows through `World.beginPlotRandom`
/// so other simulation systems' RNG streams are untouched.
public enum PlotSystem {

    // MARK: - Queries

    /// Active plot indices led by `plotter`.
    public static func activePlots(in world: World, by plotter: CharacterID) -> [Int] {
        let p = world.intrigue.plots
        var out: [Int] = []
        for i in 0..<p.count where p.active[i] && p.plotter[i] == plotter {
            out.append(i)
        }
        return out
    }

    /// Active plot indices led by anyone belonging to `country` (its ruler or court).
    public static func activePlots(in world: World, forPlotterCountry country: CountryID) -> [Int] {
        let p = world.intrigue.plots
        var out: [Int] = []
        for i in 0..<p.count where p.active[i] && p.plotterCountry[i] == country {
            out.append(i)
        }
        return out
    }

    /// Active hostile plots targeting `country` that `country`'s Spymaster suspects.
    public static func suspectedPlots(in world: World, against country: CountryID) -> [Int] {
        let p = world.intrigue.plots
        var out: [Int] = []
        for i in 0..<p.count where p.active[i] && p.targetCountry[i] == country && p.suspectedByTarget[i] {
            out.append(i)
        }
        return out
    }

    /// True if `character` currently leads an active hostile plot against `country`.
    public static func isPlottingAgainst(_ world: World, character: CharacterID, country: CountryID) -> Bool {
        let p = world.intrigue.plots
        for i in 0..<p.count where p.active[i] && p.plotter[i] == character && p.targetCountry[i] == country && p.kind[i].isHostile {
            return true
        }
        return false
    }

    /// Effective Intrigue skill of `country`'s Spymaster (4 if seat is empty or imprisoned).
    public static func spymasterIntrigue(_ world: World, for country: CountryID) -> Int {
        guard country.index >= 0, country.index < world.countries.count,
              let spy = world.countries.council[country.index][CouncilSeat.spymaster.rawValue],
              world.people.characters.isAlive(spy),
              !world.intrigue.prisoners.isImprisoned(spy) else {
            return 4
        }
        return world.people.characters.skill(spy, .intrigue)
    }

    /// True if `country`'s Spymaster is defending at home (not digging abroad).
    public static func isSpymasterOnHomeDefense(_ world: World, for country: CountryID) -> Bool {
        guard country.index >= 0, country.index < world.intrigue.spymasterDigTarget.count else { return true }
        return world.intrigue.spymasterDigTarget[country.index] == nil
    }

    /// Defensive intrigue score of a target character (max of target's own Intrigue and their court's Spymaster).
    public static func targetDefense(_ world: World, target: CharacterID, targetCountry: CountryID) -> Int {
        let own = world.people.characters.skill(target, .intrigue)
        let spy = spymasterIntrigue(world, for: targetCountry)
        return max(own, spy)
    }

    /// Monthly progress (%) gained by plot at `index`.
    public static func monthlyProgress(_ world: World, plotIndex index: Int) -> Double {
        let p = world.intrigue.plots
        let ch = world.people.characters
        let plotterIntrigue = ch.skill(p.plotter[index], .intrigue)
        let defense = targetDefense(world, target: p.target[index], targetCountry: p.targetCountry[index])

        var gain = PlotModel.baseMonthlyProgress + Double(plotterIntrigue - defense) * PlotModel.intrigueProgressStep
        if hasTrait(world, p.plotter[index], "schemer") { gain += 1.2 }
        if hasTrait(world, p.plotter[index], "patient") { gain += 0.5 }
        if hasTrait(world, p.plotter[index], "lazy") { gain -= 0.8 }

        for h in p.helpers[index] where ch.isAlive(h) && !world.intrigue.prisoners.isImprisoned(h) {
            gain += PlotModel.helperBaseProgress + Double(ch.skill(h, .intrigue)) * PlotModel.helperIntrigueProgress
        }
        gain *= SpySystem.plotProgressMultiplier(in: world, from: p.plotterCountry[index], in: p.targetCountry[index])
        return max(PlotModel.minMonthlyProgress, min(PlotModel.maxMonthlyProgress, gain))
    }

    /// Success probability (0.10...0.85) when plot at `index` reaches 100% progress.
    public static func successChance(_ world: World, plotIndex index: Int) -> Double {
        let p = world.intrigue.plots
        let ch = world.people.characters
        let plotterIntrigue = ch.skill(p.plotter[index], .intrigue)
        let defense = targetDefense(world, target: p.target[index], targetCountry: p.targetCountry[index])

        var chance = PlotModel.baseSuccessChance + Double(plotterIntrigue - defense) * PlotModel.intrigueSuccessStep
        if p.kind[index] == .sway || p.kind[index] == .seduce {
            // Diplomacy also helps charm plots.
            chance += Double(ch.skill(p.plotter[index], .diplomacy) - 5) * 0.02
        }
        if hasTrait(world, p.plotter[index], "schemer") { chance += 0.08 }
        if hasTrait(world, p.plotter[index], "deceitful") { chance += 0.05 }
        if hasTrait(world, p.plotter[index], "honest") && p.kind[index].isHostile { chance -= 0.10 }

        let activeHelpers = p.helpers[index].filter { ch.isAlive($0) && !world.intrigue.prisoners.isImprisoned($0) }
        chance += min(PlotModel.maxHelperSuccessBonus, Double(activeHelpers.count) * PlotModel.helperSuccessBonus)
        chance += SpySystem.plotSuccessBonus(in: world, from: p.plotterCountry[index], in: p.targetCountry[index])

        return max(PlotModel.minSuccessChance, min(PlotModel.maxSuccessChance, chance))
    }

    /// Monthly chance that a hostile plot at `index` is fully discovered by the target's Spymaster.
    public static func monthlyDiscoveryChance(_ world: World, plotIndex index: Int) -> Double {
        let p = world.intrigue.plots
        guard p.kind[index].isHostile || p.kind[index] == .seduce else { return 0.0 }
        let secrecy = max(PlotModel.minSecrecy, min(PlotModel.maxSecrecy, p.secrecy[index]))
        var risk = (100.0 - secrecy) * PlotModel.discoveryScale
        if isSpymasterOnHomeDefense(world, for: p.targetCountry[index]) {
            risk *= PlotModel.homeDefenseBonus
        }
        let spy = spymasterIntrigue(world, for: p.targetCountry[index])
        risk *= max(0.5, 0.7 + Double(spy) * 0.05)
        return max(0.002, min(0.35, risk))
    }

    /// Active (unused, unexpired) secrets of `target` known by `knowerCountry`.
    public static func knownSecrets(_ world: World, of target: CharacterID, knownBy country: CountryID) -> [Int] {
        let s = world.intrigue.secrets
        var out: [Int] = []
        for i in 0..<s.count where s.owner[i] == target && !s.exposed[i] && s.knownBy[i].contains(country) {
            out.append(s.id[i])
        }
        return out
    }

    /// Active (unused, unexpired) hook ID held by `holderCountry` on `target`, if any.
    public static func activeHook(_ world: World, holderCountry: CountryID, on target: CharacterID, date: GameDate) -> Int? {
        let h = world.intrigue.hooks
        for i in 0..<h.count where !h.used[i] && h.holderCountry[i] == holderCountry && h.target[i] == target && h.expiry[i] > date {
            return h.id[i]
        }
        return nil
    }

    // MARK: - Starting & Stopping Plots

    /// Starts a new plot. Returns `(plotID, nil)` on success or `(nil, refusalReason)` on failure.
    @discardableResult
    public static func startPlot(
        _ world: inout World,
        kind: PlotKind,
        plotter: CharacterID,
        plotterCountry: CountryID,
        target: CharacterID,
        targetCountry: CountryID,
        date: GameDate
    ) -> (plotID: Int?, reason: String?) {
        let ch = world.people.characters
        guard plotter.index >= 0, plotter.index < ch.count, ch.isAlive(plotter) else {
            return (nil, "Plotter is not alive.")
        }
        guard target.index >= 0, target.index < ch.count, ch.isAlive(target) else {
            return (nil, "Target is not alive.")
        }
        guard plotter != target else {
            return (nil, "Cannot plot against oneself.")
        }
        guard !world.intrigue.prisoners.isImprisoned(plotter) else {
            return (nil, "Imprisoned characters cannot start plots.")
        }
        let existing = activePlots(in: world, by: plotter)
        if existing.count >= PlotModel.maxPlotsPerPlotter {
            return (nil, "Already leading \(PlotModel.maxPlotsPerPlotter) active plots.")
        }
        for idx in existing where world.intrigue.plots.target[idx] == target && world.intrigue.plots.kind[idx] == kind {
            return (nil, "Already running this plot against that target.")
        }

        // Kind-specific prerequisites.
        switch kind {
        case .claimThrone:
            guard plotterCountry != targetCountry else {
                return (nil, "Cannot claim your own throne.")
            }
            guard world.countries.ruler[targetCountry.index] == target else {
                return (nil, "Claim Throne must target a foreign ruler.")
            }
        case .nobleCoup:
            guard world.countries.ruler[targetCountry.index] == target else {
                return (nil, "A noble coup must target a realm's ruler.")
            }
        case .blackmail:
            guard !knownSecrets(world, of: target, knownBy: plotterCountry).isEmpty else {
                return (nil, "No known secret on this target to blackmail.")
            }
        case .murder, .sway, .seduce:
            break
        }

        let plotterIntrigue = ch.skill(plotter, .intrigue)
        let spy = spymasterIntrigue(world, for: targetCountry)
        var secrecy = PlotModel.baseSecrecy + Double(plotterIntrigue - spy) * 1.5
        if hasTrait(world, plotter, "schemer") { secrecy += 5.0 }
        if hasTrait(world, plotter, "deceitful") { secrecy += 5.0 }
        if hasTrait(world, plotter, "honest") && kind.isHostile { secrecy -= 10.0 }
        secrecy = max(PlotModel.minSecrecy, min(PlotModel.maxSecrecy, secrecy))

        let plotID = world.intrigue.nextPlotID
        world.intrigue.nextPlotID += 1
        world.intrigue.plots.add(
            id: plotID,
            kind: kind,
            plotter: plotter,
            plotterCountry: plotterCountry,
            target: target,
            targetCountry: targetCountry,
            secrecy: secrecy,
            startDate: date
        )
        world.intrigue.totalPlotsStarted += 1
        return (plotID, nil)
    }

    /// Abandons an active plot. Returns true if abandoned.
    @discardableResult
    public static func abandonPlot(_ world: inout World, plotID: Int, by country: CountryID) -> Bool {
        guard let idx = world.intrigue.plots.index(ofPlotID: plotID),
              world.intrigue.plots.active[idx],
              world.intrigue.plots.plotterCountry[idx] == country else {
            return false
        }
        world.intrigue.plots.active[idx] = false
        return true
    }

    // MARK: - Helpers (Agents)

    /// Acceptance score for inviting `candidate` into plot `plotIndex` (> 0 means they accept).
    public static func helperAcceptance(
        _ world: World,
        plotIndex: Int,
        candidate: CharacterID,
        bribe: Bool,
        useHook: Bool,
        date: GameDate
    ) -> Int {
        let p = world.intrigue.plots
        let plotter = p.plotter[plotIndex]
        let target = p.target[plotIndex]
        if useHook && activeHook(world, holderCountry: p.plotterCountry[plotIndex], on: candidate, date: date) != nil {
            return 100
        }
        var score = -20
        // Dislike of target helps; liking plotter helps.
        let opinionOfTarget = CharacterSystem.opinion(world, candidate, of: target)
        let opinionOfPlotter = CharacterSystem.opinion(world, candidate, of: plotter)
        score += (-opinionOfTarget) / 2
        score += opinionOfPlotter / 2
        if hasTrait(world, candidate, "deceitful") || hasTrait(world, candidate, "schemer") { score += 15 }
        if hasTrait(world, candidate, "ambitious") { score += 10 }
        if hasTrait(world, candidate, "honest") || hasTrait(world, candidate, "just") { score -= 25 }
        if hasTrait(world, candidate, "kind") && p.kind[plotIndex] == .murder { score -= 20 }
        if bribe {
            score += PlotModel.bribeAcceptanceBonus
            if hasTrait(world, candidate, "greedy") { score += 20 }
        }
        return score
    }

    /// Invites `helper` to join `plotID`. Returns nil on success, or a refusal reason.
    @discardableResult
    public static func inviteHelper(
        _ world: inout World,
        plotID: Int,
        helper: CharacterID,
        by country: CountryID,
        bribe: Bool,
        useHook: Bool,
        date: GameDate
    ) -> String? {
        guard let idx = world.intrigue.plots.index(ofPlotID: plotID),
              world.intrigue.plots.active[idx],
              world.intrigue.plots.plotterCountry[idx] == country else {
            return "Plot is not active."
        }
        let kind = world.intrigue.plots.kind[idx]
        guard kind.allowsHelpers else {
            return "\(kind.displayName) plots cannot recruit helpers."
        }
        let ch = world.people.characters
        guard helper.index >= 0, helper.index < ch.count, ch.isAlive(helper) else {
            return "Helper is not alive."
        }
        guard !world.intrigue.prisoners.isImprisoned(helper) else {
            return "Imprisoned characters cannot help a plot."
        }
        guard helper != world.intrigue.plots.plotter[idx], helper != world.intrigue.plots.target[idx] else {
            return "Cannot invite the plotter or target."
        }
        guard !world.intrigue.plots.helpers[idx].contains(helper) else {
            return "Already helping this plot."
        }
        guard world.intrigue.plots.helpers[idx].count < PlotModel.maxHelpersPerPlot else {
            return "Maximum helpers (\(PlotModel.maxHelpersPerPlot)) reached."
        }

        if bribe {
            guard world.countries.treasury[country.index] >= PlotModel.bribeGoldCost else {
                return "Not enough gold for a bribe (\(Int(PlotModel.bribeGoldCost)) ducats needed)."
            }
        }
        var consumedHookID: Int?
        if useHook {
            guard let hid = activeHook(world, holderCountry: country, on: helper, date: date) else {
                return "No active hook on this character."
            }
            consumedHookID = hid
        }

        let score = helperAcceptance(world, plotIndex: idx, candidate: helper, bribe: bribe, useHook: useHook, date: date)
        guard score > 0 else {
            return "\(ch.fullName(helper)) refused to join the plot."
        }

        if bribe {
            world.countries.treasury[country.index] -= PlotModel.bribeGoldCost
            world.people.characters.gold[helper.index] += PlotModel.bribeGoldCost
        }
        if let hid = consumedHookID, let hIdx = world.intrigue.hooks.index(ofHookID: hid) {
            world.intrigue.hooks.used[hIdx] = true
        }
        world.intrigue.plots.helpers[idx].append(helper)
        world.intrigue.plots.secrecy[idx] = max(
            PlotModel.minSecrecy,
            world.intrigue.plots.secrecy[idx] - PlotModel.helperSecrecyCost
        )
        return nil
    }

    // MARK: - Spymaster Digging & Hooks

    /// Assigns `country`'s Spymaster to dig for secrets at `target` (or `nil` for home defense).
    public static func setSpymasterDigTarget(_ world: inout World, country: CountryID, target: CountryID?) {
        world.intrigue.resize(countries: world.countries.count)
        guard country.index >= 0, country.index < world.countries.count else { return }
        if let t = target, t == country {
            world.intrigue.spymasterDigTarget[country.index] = nil
        } else {
            world.intrigue.spymasterDigTarget[country.index] = target
        }
    }

    /// Spends a blackmail hook. Returns nil on success, or a refusal reason.
    @discardableResult
    public static func useHook(
        _ world: inout World,
        hookID: Int,
        use: HookUse,
        by country: CountryID,
        plotID: Int? = nil,
        date: GameDate
    ) -> String? {
        guard let hIdx = world.intrigue.hooks.index(ofHookID: hookID),
              !world.intrigue.hooks.used[hIdx],
              world.intrigue.hooks.holderCountry[hIdx] == country else {
            return "Hook is no longer available."
        }
        guard world.intrigue.hooks.expiry[hIdx] > date else {
            world.intrigue.hooks.used[hIdx] = true
            return "Hook has expired."
        }
        let target = world.intrigue.hooks.target[hIdx]
        guard world.people.characters.isAlive(target) else {
            world.intrigue.hooks.used[hIdx] = true
            return "Target is no longer alive."
        }

        switch use {
        case .demandGold:
            var paid = 0.0
            let personal = min(PlotModel.hookGoldDemand, max(0.0, world.people.characters.gold[target.index]))
            if personal > 0 {
                world.people.characters.gold[target.index] -= personal
                paid += personal
            }
            let remaining = PlotModel.hookGoldDemand - paid
            if remaining > 0, let tc = world.people.characters.court[target.index],
               world.countries.ruler[tc.index] == target {
                let fromTreasury = min(remaining, max(0.0, world.countries.treasury[tc.index]))
                world.countries.treasury[tc.index] -= fromTreasury
                paid += fromTreasury
            }
            world.countries.treasury[country.index] += paid
            world.intrigue.hooks.used[hIdx] = true
            let name = world.people.characters.fullName(target)
            world.people.record(date, country, "Blackmailed \(name) for \(Int(paid.rounded())) ducats.")
            return nil

        case .abandonPlot:
            var stopped = 0
            for i in 0..<world.intrigue.plots.count where world.intrigue.plots.active[i]
                && world.intrigue.plots.plotter[i] == target
                && world.intrigue.plots.targetCountry[i] == country {
                world.intrigue.plots.active[i] = false
                stopped += 1
            }
            guard stopped > 0 else {
                return "Target has no active plot against your realm."
            }
            world.intrigue.hooks.used[hIdx] = true
            let name = world.people.characters.fullName(target)
            world.people.record(date, country, "Forced \(name) to abandon their plot using a blackmail hook.")
            return nil

        case .forceJoinPlot:
            guard let pid = plotID else { return "No plot specified." }
            return inviteHelper(&world, plotID: pid, helper: target, by: country, bribe: false, useHook: true, date: date)
        }
    }

    // MARK: - Found Out & Punishments

    /// Resolves a pending plot discovery with the victim's chosen punishment.
    /// Returns nil on success, or a refusal reason.
    @discardableResult
    public static func resolveDiscovery(
        _ world: inout World,
        discoveryID: Int,
        punishment: PlotPunishment,
        by country: CountryID,
        date: GameDate,
        random: inout GameRandom
    ) -> String? {
        guard let idx = world.intrigue.pendingDiscoveries.firstIndex(where: { $0.id == discoveryID }) else {
            return "Discovery event no longer exists."
        }
        let disc = world.intrigue.pendingDiscoveries[idx]
        guard disc.victimCountry == country else {
            return "Only the victim's realm may choose the punishment."
        }
        world.intrigue.pendingDiscoveries.remove(at: idx)
        var plotRng = world.beginPlotRandom(random)
        defer { world.endPlotRandom(plotRng) }
        applyPunishment(&world, discovery: disc, punishment: punishment, date: date, random: &plotRng)
        return nil
    }

    static func applyPunishment(
        _ world: inout World,
        discovery disc: PendingPlotDiscovery,
        punishment: PlotPunishment,
        date: GameDate,
        random: inout GameRandom
    ) {
        let ch = world.people.characters
        let plotter = disc.plotter
        let victimCountry = disc.victimCountry
        let plotterCountry = disc.plotterCountry
        let plotterName = ch.fullName(plotter)
        let victimName = ch.fullName(disc.victim)

        switch punishment {
        case .imprison:
            // Cleanly imprison plotter (no tyranny when caught plotting); revoke vassal land if same realm.
            if ch.isAlive(plotter) {
                world.intrigue.prisoners.imprison(plotter, by: victimCountry, date: date, reason: "Plotted \(disc.plotKind.displayName.lowercased()) against \(victimName)")
                removeFromCouncil(&world, character: plotter)
                for p in VassalSystem.holdings(world, of: plotter) where world.provinces.owner[p.index] == victimCountry {
                    VassalSystem.revoke(&world, p, date: date, justified: true)
                }
            }
            if plotterCountry != victimCountry {
                world.diplomacy.modifyOpinion(of: victimCountry, by: plotterCountry, delta: -10)
            }
            world.people.record(date, victimCountry, "\(plotterName) is imprisoned for plotting against \(victimName).")

        case .execute:
            // Immediate execution, grants deterrence/prestige, hurts dynasty & kind/just rulers' opinion.
            if ch.isAlive(plotter) {
                CharacterSystem.kill(&world, plotter, date: date, random: &random, suppressEvent: true)
            }
            world.countries.prestige[victimCountry.index] = min(100.0, world.countries.prestige[victimCountry.index] + PlotModel.executePrestigeGain)
            if plotterCountry != victimCountry {
                world.diplomacy.modifyOpinion(of: victimCountry, by: plotterCountry, delta: PlotModel.executeDynastyOpinion)
            }
            // Kind and Just vassals/rulers disapprove of executions.
            let plotterDynasty = world.people.characters.dynasty[plotter.index]
            for v in VassalSystem.vassals(world, of: victimCountry) where v != plotter {
                let sameDynasty = plotterDynasty != nil && world.people.characters.dynasty[v.index] == plotterDynasty
                if sameDynasty || hasTrait(world, v, "kind") || hasTrait(world, v, "just") {
                    world.people.characters.favour[v.index] = max(-100, world.people.characters.favour[v.index] + PlotModel.executeKindJustFavour)
                }
            }
            for other in world.countries.ids where other != victimCountry && other != plotterCountry {
                if let otherRuler = world.countries.ruler[other.index] {
                    let sameDynasty = plotterDynasty != nil && world.people.characters.dynasty[otherRuler.index] == plotterDynasty
                    if sameDynasty {
                        world.diplomacy.modifyOpinion(of: victimCountry, by: other, delta: PlotModel.executeDynastyOpinion)
                    } else if hasTrait(world, otherRuler, "kind") || hasTrait(world, otherRuler, "just") {
                        world.diplomacy.modifyOpinion(of: victimCountry, by: other, delta: PlotModel.executeKindJustFavour)
                    }
                }
            }
            world.people.record(date, victimCountry, "\(plotterName) is executed for plotting against \(victimName).")

        case .exile:
            // Strip titles & gold, banish to another court, mild −5 opinion with family/realm.
            if ch.isAlive(plotter) {
                removeFromCouncil(&world, character: plotter)
                for p in VassalSystem.holdings(world, of: plotter) where world.provinces.owner[p.index] == victimCountry {
                    VassalSystem.revoke(&world, p, date: date, justified: true)
                }
                let seized = max(0.0, world.people.characters.gold[plotter.index])
                if seized > 0 {
                    world.people.characters.gold[plotter.index] = 0
                    world.countries.treasury[victimCountry.index] += seized
                }
                let host = pickExileHost(world, excluding: victimCountry, random: &random)
                world.people.characters.court[plotter.index] = host
                world.intrigue.exiles.add(
                    character: plotter,
                    fromCountry: victimCountry,
                    hostCountry: host,
                    date: date,
                    reason: "Exiled for plotting against \(victimName)"
                )
            }
            if plotterCountry != victimCountry {
                world.diplomacy.modifyOpinion(of: victimCountry, by: plotterCountry, delta: PlotModel.exileFamilyOpinion)
            }
            let plotterDynasty = world.people.characters.dynasty[plotter.index]
            if let dyn = plotterDynasty {
                for other in world.countries.ids where other != victimCountry && other != plotterCountry {
                    if let otherRuler = world.countries.ruler[other.index],
                       world.people.characters.dynasty[otherRuler.index] == dyn {
                        world.diplomacy.modifyOpinion(of: victimCountry, by: other, delta: PlotModel.exileFamilyOpinion)
                    }
                }
            }
            world.people.record(date, victimCountry, "\(plotterName) is stripped of wealth and exiled for plotting against \(victimName).")

        case .forgive:
            // Frees them for +15 opinion with other rulers/vassals and +5 prestige, at risk they plot again.
            world.countries.prestige[victimCountry.index] = min(100.0, world.countries.prestige[victimCountry.index] + PlotModel.forgivePrestigeGain)
            for v in VassalSystem.vassals(world, of: victimCountry) {
                world.people.characters.favour[v.index] = min(100, world.people.characters.favour[v.index] + PlotModel.forgiveOpinionGain)
            }
            if plotterCountry != victimCountry {
                world.diplomacy.modifyOpinion(of: victimCountry, by: plotterCountry, delta: PlotModel.forgiveOpinionGain)
            }
            for other in world.countries.ids where other != victimCountry && other != plotterCountry {
                if world.areNeighbors(victimCountry, other) {
                    world.diplomacy.modifyOpinion(of: victimCountry, by: other, delta: PlotModel.forgiveOpinionGain / 2)
                }
            }
            world.people.record(date, victimCountry, "\(victimName) shows mercy and forgives \(plotterName)'s plot.")
        }
    }

    // MARK: - Monthly Simulation

    public static func runMonthly(_ world: inout World, date: GameDate, random: inout GameRandom) {
        world.intrigue.resize(countries: world.countries.count)
        var rng = world.beginPlotRandom(random)
        defer { world.endPlotRandom(rng) }

        cleanupPrisonersAndHooks(&world, date: date)
        runSpymasterDigging(&world, date: date, random: &rng)
        advanceActivePlots(&world, date: date, random: &rng)
        PlotAISystem.runMonthly(&world, date: date, random: &rng)
    }

    private static func cleanupPrisonersAndHooks(_ world: inout World, date: GameDate) {
        let ch = world.people.characters
        for i in 0..<world.intrigue.prisoners.count where world.intrigue.prisoners.active[i] {
            if !ch.isAlive(world.intrigue.prisoners.character[i]) {
                world.intrigue.prisoners.active[i] = false
            }
        }
        for i in 0..<world.intrigue.hooks.count where !world.intrigue.hooks.used[i] {
            if world.intrigue.hooks.expiry[i] <= date || !ch.isAlive(world.intrigue.hooks.target[i]) {
                world.intrigue.hooks.used[i] = true
            }
        }
    }

    private static func runSpymasterDigging(_ world: inout World, date: GameDate, random: inout GameRandom) {
        for cIdx in 0..<world.countries.count {
            let country = CountryID(cIdx)
            guard let targetCountry = world.intrigue.spymasterDigTarget[cIdx],
                  targetCountry != country,
                  world.countries.council[cIdx][CouncilSeat.spymaster.rawValue] != nil else { continue }
            let spySkill = spymasterIntrigue(world, for: country)
            let chance = PlotModel.digBaseChance + Double(spySkill) * PlotModel.digIntrigueStep
            guard random.unit() < chance else { continue }

            // 1. Try to uncover an existing secret held by someone at targetCountry.
            var candidates: [Int] = []
            let s = world.intrigue.secrets
            let ch = world.people.characters
            for i in 0..<s.count where !s.exposed[i] && !s.knownBy[i].contains(country) {
                let owner = s.owner[i]
                guard ch.isAlive(owner), ch.court[owner.index] == targetCountry else { continue }
                candidates.append(i)
            }
            if !candidates.isEmpty {
                let picked = candidates[Int(random.next() % UInt64(candidates.count))]
                world.intrigue.secrets.knownBy[picked].insert(country)
                let ownerName = ch.fullName(world.intrigue.secrets.owner[picked])
                let kindName = world.intrigue.secrets.kind[picked].displayName
                world.people.record(date, country, "Our Spymaster uncovered a secret: \(ownerName) (\(kindName)).")
                continue
            }

            // 2. Otherwise, dig up a latent secret on a prominent person at targetCountry.
            var courtTargets: [CharacterID] = []
            if let r = world.countries.ruler[targetCountry.index], ch.isAlive(r) { courtTargets.append(r) }
            if let h = world.countries.heir[targetCountry.index], ch.isAlive(h) { courtTargets.append(h) }
            for v in VassalSystem.vassals(world, of: targetCountry) where ch.isAlive(v) {
                courtTargets.append(v)
            }
            guard !courtTargets.isEmpty else { continue }
            let targetChar = courtTargets[Int(random.next() % UInt64(courtTargets.count))]
            let kind: SecretKind
            if ch.illegitimate[targetChar.index] {
                kind = .illegitimate
            } else if hasTrait(world, targetChar, "greedy") {
                kind = .embezzler
            } else if hasTrait(world, targetChar, "cynical") {
                kind = .heretic
            } else {
                let pool: [SecretKind] = [.adulterer, .embezzler, .heretic]
                kind = pool[Int(random.next() % UInt64(pool.count))]
            }
            // Avoid duplicating identical secret kind on same owner.
            let already = (0..<world.intrigue.secrets.count).contains {
                world.intrigue.secrets.owner[$0] == targetChar && world.intrigue.secrets.kind[$0] == kind
            }
            if !already {
                addSecret(&world, owner: targetChar, kind: kind, knownBy: [country], date: date)
                world.people.record(date, country, "Our Spymaster dug up a secret on \(ch.fullName(targetChar)): \(kind.displayName).")
            }
        }
    }

    private static func advanceActivePlots(_ world: inout World, date: GameDate, random: inout GameRandom) {
        let count = world.intrigue.plots.count
        for i in 0..<count {
            guard world.intrigue.plots.active[i] else { continue }
            let plotter = world.intrigue.plots.plotter[i]
            let target = world.intrigue.plots.target[i]
            let ch = world.people.characters

            // Abort if plotter or target died, or plotter was imprisoned.
            guard ch.isAlive(plotter), ch.isAlive(target), !world.intrigue.prisoners.isImprisoned(plotter) else {
                world.intrigue.plots.active[i] = false
                continue
            }

            // Secrecy drifts slightly based on plotter vs target spymaster.
            let targetCountry = world.intrigue.plots.targetCountry[i]
            let spy = spymasterIntrigue(world, for: targetCountry)
            let drift = Double(ch.skill(plotter, .intrigue) - spy) * 0.2
            world.intrigue.plots.secrecy[i] = max(
                PlotModel.minSecrecy,
                min(PlotModel.maxSecrecy, world.intrigue.plots.secrecy[i] + drift)
            )

            // Monthly discovery & suspicion check for hostile/secret plots.
            let kind = world.intrigue.plots.kind[i]
            if kind.isHostile {
                let discChance = monthlyDiscoveryChance(world, plotIndex: i)
                let roll = random.unit()
                if roll < discChance {
                    triggerDiscovery(&world, plotIndex: i, date: date, random: &random)
                    continue
                } else if !world.intrigue.plots.suspectedByTarget[i],
                          world.intrigue.plots.progress[i] >= PlotModel.suspicionMinProgress,
                          roll < discChance * PlotModel.suspicionMultiplier {
                    world.intrigue.plots.suspectedByTarget[i] = true
                    world.people.record(date, targetCountry, "Our Spymaster suspects a \(kind.displayName.lowercased()) plot at court!")
                }
            }

            // Advance progress.
            let gain = monthlyProgress(world, plotIndex: i)
            world.intrigue.plots.progress[i] = min(100.0, world.intrigue.plots.progress[i] + gain)

            if world.intrigue.plots.progress[i] >= 100.0 {
                resolvePlot(&world, plotIndex: i, date: date, random: &random)
            }
        }
    }

    /// Resolves a plot that has reached 100% progress.
    static func resolvePlot(_ world: inout World, plotIndex i: Int, date: GameDate, random: inout GameRandom) {
        world.intrigue.plots.active[i] = false
        let kind = world.intrigue.plots.kind[i]
        let plotter = world.intrigue.plots.plotter[i]
        let plotterCountry = world.intrigue.plots.plotterCountry[i]
        let target = world.intrigue.plots.target[i]
        let targetCountry = world.intrigue.plots.targetCountry[i]
        let secrecy = world.intrigue.plots.secrecy[i]

        let chance = successChance(world, plotIndex: i)
        let succeeded = random.unit() < chance
        let plotterName = world.people.characters.fullName(plotter)
        let targetName = world.people.characters.fullName(target)

        if succeeded {
            world.intrigue.totalPlotsSucceeded += 1
            switch kind {
            case .murder:
                let wasRuler = world.countries.ruler[targetCountry.index] == target
                if wasRuler {
                    world.intrigue.totalRulersMurdered += 1
                }
                // Check whether the plotter's identity leaks on execution.
                let leaked = random.unit() > (secrecy / 100.0)
                var known: Set<CountryID> = [plotterCountry]
                if leaked { known.insert(targetCountry) }
                addSecret(&world, owner: plotter, kind: .murderer, related: target, knownBy: known, date: date)

                let msg = leaked
                    ? "\(targetName) dies, poisoned in a plot by \(plotterName)."
                    : "\(targetName) dies suddenly under suspicious circumstances."
                world.people.record(date, targetCountry, msg)
                CharacterSystem.kill(&world, target, date: date, random: &random, suppressEvent: wasRuler)
                if wasRuler {
                    EventSystem.trigger(
                        &world,
                        eventID: "chronicle_vassal_plot_success",
                        for: targetCountry,
                        date: date,
                        tokens: ["victim": targetName, "plotter": leaked ? plotterName : "unknown assassins"]
                    )
                }

            case .claimThrone:
                let expiry = GameDate(year: date.year + 25, month: date.month, day: date.day)
                world.events.grantedCBs.append(
                    GrantedEventCB(country: plotterCountry, target: targetCountry, casusBelli: .succession, expiry: expiry)
                )
                if let cap = world.countries.capital[targetCountry.index] {
                    world.provinces.claims[cap.index].insert(plotterCountry)
                    world.provinces.claimExpiry[cap.index][plotterCountry] = expiry
                }
                world.diplomacy.modifyOpinion(of: plotterCountry, by: targetCountry, delta: -35)
                world.people.record(date, plotterCountry, "\(plotterName) fabricated a dynastic claim on the throne of \(world.countries.name[targetCountry.index]).")
                world.people.record(date, targetCountry, "\(plotterName) has proclaimed a forged claim to our throne!")

            case .nobleCoup:
                guard world.countries.ruler[targetCountry.index] == target else { break }
                // Overthrow succeeds cleanly if plotter has helpers or low stability; else triggers revolt.
                let helperCount = world.intrigue.plots.helpers[i].count
                let lowStab = targetCountry.index < world.government.count && world.government.stability[targetCountry.index] <= 0
                if helperCount >= 1 || lowStab || random.unit() < 0.5 {
                    world.intrigue.totalCoupsSucceeded += 1
                    world.intrigue.prisoners.imprison(target, by: targetCountry, date: date, reason: "Deposed in a noble coup by \(plotterName)")
                    removeFromCouncil(&world, character: plotter)
                    world.countries.ruler[targetCountry.index] = plotter
                    world.people.characters.court[plotter.index] = targetCountry
                    world.countries.heir[targetCountry.index] = CharacterSystem.heir(world, targetCountry, date: date)
                    if targetCountry.index < world.government.count {
                        GovernmentSystem.changeStability(&world, targetCountry, by: -1)
                    }
                    HistorySystem.recordSuccession(&world, country: targetCountry, oldRuler: target, newRuler: plotter, date: date)
                    world.people.record(date, targetCountry, "\(plotterName) overthrew \(targetName) in a palace coup!")
                } else {
                    let held = VassalSystem.holdings(world, of: plotter)
                    if !held.isEmpty {
                        ArmySystem.triggerVassalRevolt(&world, vassal: plotter, against: targetCountry, in: held, date: date)
                    } else if targetCountry.index < world.government.count {
                        GovernmentSystem.changeStability(&world, targetCountry, by: -1)
                    }
                    world.people.record(date, targetCountry, "\(plotterName)'s coup faltered and sparked noble unrest!")
                }

            case .sway:
                world.people.characters.favour[target.index] = min(100, world.people.characters.favour[target.index] + PlotModel.swayFavourGain)
                if plotterCountry != targetCountry, world.countries.ruler[targetCountry.index] == target {
                    world.diplomacy.modifyOpinion(of: plotterCountry, by: targetCountry, delta: PlotModel.swayOpinionGain)
                }
                world.people.record(date, plotterCountry, "\(plotterName) successfully swayed \(targetName).")

            case .seduce:
                world.people.characters.favour[target.index] = min(100, world.people.characters.favour[target.index] + PlotModel.seduceFavourGain)
                if plotterCountry != targetCountry, world.countries.ruler[targetCountry.index] == target {
                    world.diplomacy.modifyOpinion(of: plotterCountry, by: targetCountry, delta: PlotModel.seduceOpinionGain)
                }
                addSecret(&world, owner: plotter, kind: .adulterer, related: target, knownBy: [plotterCountry], date: date)
                addSecret(&world, owner: target, kind: .adulterer, related: plotter, knownBy: [plotterCountry], date: date)
                world.people.record(date, plotterCountry, "\(plotterName) began a secret affair with \(targetName).")

            case .blackmail:
                let secrets = knownSecrets(world, of: target, knownBy: plotterCountry)
                let secretID = secrets.first
                let hookID = world.intrigue.nextHookID
                world.intrigue.nextHookID += 1
                let expiry = GameDate(year: date.year + PlotModel.hookDurationYears, month: date.month, day: date.day)
                world.intrigue.hooks.add(
                    id: hookID,
                    holder: plotter,
                    holderCountry: plotterCountry,
                    target: target,
                    secretID: secretID,
                    expiry: expiry
                )
                world.people.characters.favour[target.index] = max(-100, world.people.characters.favour[target.index] - 15)
                world.people.record(date, plotterCountry, "\(plotterName) gained a blackmail hook on \(targetName).")
            }
        } else {
            // Plot failed at 100%.
            if kind.isHostile {
                // Roll against secrecy to see if caught red-handed.
                if random.unit() > (secrecy / 100.0) {
                    triggerDiscovery(&world, plotIndex: i, date: date, random: &random)
                } else {
                    world.people.record(date, plotterCountry, "\(plotterName)'s \(kind.displayName.lowercased()) plot against \(targetName) failed without being traced.")
                }
            } else {
                world.people.characters.favour[target.index] = max(-100, world.people.characters.favour[target.index] - 5)
                if plotterCountry != targetCountry, world.countries.ruler[targetCountry.index] == target {
                    world.diplomacy.modifyOpinion(of: plotterCountry, by: targetCountry, delta: -5)
                }
                world.people.record(date, plotterCountry, "\(plotterName)'s attempt to \(kind.displayName.lowercased()) \(targetName) fell flat.")
            }
        }
    }

    static func triggerDiscovery(_ world: inout World, plotIndex i: Int, date: GameDate, random: inout GameRandom) {
        world.intrigue.plots.active[i] = false
        world.intrigue.plots.discovered[i] = true
        world.intrigue.totalPlotsDiscovered += 1

        let plotter = world.intrigue.plots.plotter[i]
        let plotterCountry = world.intrigue.plots.plotterCountry[i]
        let target = world.intrigue.plots.target[i]
        let targetCountry = world.intrigue.plots.targetCountry[i]
        let kind = world.intrigue.plots.kind[i]
        let helpers = world.intrigue.plots.helpers[i]

        addSecret(&world, owner: plotter, kind: .conspirator, related: target, knownBy: [targetCountry], date: date)

        let discID = world.intrigue.nextDiscoveryID
        world.intrigue.nextDiscoveryID += 1
        let disc = PendingPlotDiscovery(
            id: discID,
            plotID: world.intrigue.plots.id[i],
            plotKind: kind,
            plotter: plotter,
            plotterCountry: plotterCountry,
            victim: target,
            victimCountry: targetCountry,
            helpers: helpers,
            discoveredDate: date
        )

        if world.humanCountries.contains(targetCountry) {
            world.intrigue.pendingDiscoveries.append(disc)
            let plotterName = world.people.characters.fullName(plotter)
            let targetName = world.people.characters.fullName(target)
            world.people.record(date, targetCountry, "Plot uncovered: \(plotterName) was plotting \(kind.displayName.lowercased()) against \(targetName)!")
        } else {
            // AI victim resolves immediately based on ruler traits.
            let choice = chooseAIPunishment(world, discovery: disc, random: &random)
            applyPunishment(&world, discovery: disc, punishment: choice, date: date, random: &random)
        }
    }

    static func chooseAIPunishment(_ world: World, discovery disc: PendingPlotDiscovery, random: inout GameRandom) -> PlotPunishment {
        let victimRuler = world.countries.ruler[disc.victimCountry.index]
        var wImprison = 45.0
        var wExecute = 20.0
        var wExile = 25.0
        var wForgive = 10.0
        if let r = victimRuler {
            if hasTrait(world, r, "cruel") || hasTrait(world, r, "wrathful") { wExecute += 35.0 }
            if hasTrait(world, r, "kind") || hasTrait(world, r, "tolerant") { wForgive += 25.0; wExecute -= 15.0 }
            if hasTrait(world, r, "just") { wImprison += 20.0 }
            if hasTrait(world, r, "greedy") { wExile += 20.0 }
        }
        if disc.plotKind == .murder || disc.plotKind == .nobleCoup {
            wExecute += 15.0
            wForgive -= 5.0
        }
        let total = max(1.0, wImprison + max(0, wExecute) + wExile + max(0, wForgive))
        var roll = random.unit() * total
        if roll < wImprison { return .imprison }
        roll -= wImprison
        if roll < max(0, wExecute) { return .execute }
        roll -= max(0, wExecute)
        if roll < wExile { return .exile }
        return .forgive
    }

    // MARK: - Internal Helpers

    @discardableResult
    public static func addSecret(
        _ world: inout World,
        owner: CharacterID,
        kind: SecretKind,
        related: CharacterID? = nil,
        knownBy: Set<CountryID> = [],
        date: GameDate
    ) -> Int {
        let sid = world.intrigue.nextSecretID
        world.intrigue.nextSecretID += 1
        world.intrigue.secrets.add(
            id: sid,
            owner: owner,
            kind: kind,
            relatedCharacter: related,
            knownBy: knownBy,
            createdDate: date
        )
        return sid
    }

    private static func hasTrait(_ world: World, _ c: CharacterID, _ key: String) -> Bool {
        guard let tid = world.people.traits.id(forKey: key) else { return false }
        return world.people.characters.traits[c.index].contains(tid)
    }

    private static func removeFromCouncil(_ world: inout World, character: CharacterID) {
        for c in 0..<world.countries.count {
            for s in CouncilSeat.allCases where world.countries.council[c][s.rawValue] == character {
                world.countries.council[c][s.rawValue] = nil
            }
        }
    }

    private static func pickExileHost(_ world: World, excluding: CountryID, random: inout GameRandom) -> CountryID? {
        let living = world.countries.ids.filter { $0 != excluding && world.countries.ruler[$0.index] != nil }
        guard !living.isEmpty else { return nil }
        return living[Int(random.next() % UInt64(living.count))]
    }
}
