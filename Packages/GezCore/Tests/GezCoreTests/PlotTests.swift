import Foundation
import Testing
@testable import GezCore

@Suite("Phase 23: Plots and Intrigue")
struct PlotTests {

    private func makeTestWorld() -> (World, CountryID, CountryID, GameDate) {
        let world = Scenario1453.makeWorld()
        let tur = world.countries.id(forTag: "TUR")!
        let hun = world.countries.id(forTag: "HUN")!
        let date = GameDate(year: 1453, month: 6, day: 1)
        return (world, tur, hun, date)
    }

    @Test("Murder plot grows monthly, helpers boost speed and lower secrecy, and kills target")
    func testMurderPlotAndHelpers() throws {
        var (world, tur, hun, date) = makeTestWorld()
        let plotter = try #require(world.countries.ruler[tur.index])
        let target = try #require(world.countries.ruler[hun.index])
        world.people.characters.skills[plotter.index][Skill.intrigue.rawValue] = 15

        let started = PlotSystem.startPlot(
            &world,
            kind: .murder,
            plotter: plotter,
            plotterCountry: tur,
            target: target,
            targetCountry: hun,
            date: date
        )
        let plotID = try #require(started.plotID)
        let idx = try #require(world.intrigue.plots.index(ofPlotID: plotID))

        let baseSpeed = PlotSystem.monthlyProgress(world, plotIndex: idx)
        let baseSecrecy = world.intrigue.plots.secrecy[idx]
        #expect(baseSpeed >= PlotModel.minMonthlyProgress)
        #expect(PlotSystem.successChance(world, plotIndex: idx) <= PlotModel.maxSuccessChance)

        // Recruit a helper with a bribe.
        let helper = try #require(world.people.characters.ids.first {
            world.people.characters.isAlive($0) && $0 != plotter && $0 != target
                && world.people.characters.court[$0.index] == tur
        })
        world.countries.treasury[tur.index] = 500
        // Ensure helper accepts with bribe by giving deceitful trait if needed.
        if let deceitful = world.people.traits.id(forKey: "deceitful"),
           !world.people.characters.traits[helper.index].contains(deceitful) {
            world.people.characters.traits[helper.index].append(deceitful)
        }
        let err = PlotSystem.inviteHelper(&world, plotID: plotID, helper: helper, by: tur, bribe: true, useHook: false, date: date)
        #expect(err == nil)
        #expect(world.intrigue.plots.helpers[idx].contains(helper))
        #expect(PlotSystem.monthlyProgress(world, plotIndex: idx) > baseSpeed)
        #expect(world.intrigue.plots.secrecy[idx] < baseSecrecy)

        // Advance until resolved with a seed that succeeds.
        world.intrigue.plots.progress[idx] = 100.0
        world.people.characters.skills[plotter.index][Skill.intrigue.rawValue] = 20
        var succeeded = false
        for seed in UInt64(1)...UInt64(50) {
            var copy = world
            var rng = GameRandom(seed: seed)
            PlotSystem.resolvePlot(&copy, plotIndex: idx, date: date, random: &rng)
            if !copy.people.characters.isAlive(target) {
                succeeded = true
                #expect(copy.intrigue.totalRulersMurdered == 1)
                #expect(copy.intrigue.secrets.kind.contains(.murderer))
                break
            }
        }
        #expect(succeeded)
    }

    @Test("Claim a throne grants succession CB and capital claim")
    func testClaimThronePlot() throws {
        var (world, tur, hun, date) = makeTestWorld()
        let plotter = try #require(world.countries.ruler[tur.index])
        let target = try #require(world.countries.ruler[hun.index])
        world.people.characters.skills[plotter.index][Skill.intrigue.rawValue] = 18

        let started = PlotSystem.startPlot(
            &world,
            kind: .claimThrone,
            plotter: plotter,
            plotterCountry: tur,
            target: target,
            targetCountry: hun,
            date: date
        )
        let idx = try #require(started.plotID.flatMap { world.intrigue.plots.index(ofPlotID: $0) })

        var claimed = false
        for seed in UInt64(1)...UInt64(50) {
            var copy = world
            var rng = GameRandom(seed: seed)
            PlotSystem.resolvePlot(&copy, plotIndex: idx, date: date, random: &rng)
            if copy.events.grantedCBs.contains(where: { $0.country == tur && $0.target == hun && $0.casusBelli == .succession }) {
                claimed = true
                if let cap = copy.countries.capital[hun.index] {
                    #expect(copy.provinces.claims[cap.index].contains(tur))
                }
                break
            }
        }
        #expect(claimed)
    }

    @Test("Noble coup deposes ruler, imprisons them, and installs plotter")
    func testNobleCoupPlot() throws {
        var (world, tur, _, date) = makeTestWorld()
        let ruler = try #require(world.countries.ruler[tur.index])
        let noble = try #require(world.people.characters.ids.first {
            world.people.characters.isAlive($0) && $0 != ruler && world.people.characters.court[$0.index] == tur
        })
        world.people.characters.skills[noble.index][Skill.intrigue.rawValue] = 18
        world.government.stability[tur.index] = 0

        let started = PlotSystem.startPlot(
            &world,
            kind: .nobleCoup,
            plotter: noble,
            plotterCountry: tur,
            target: ruler,
            targetCountry: tur,
            date: date
        )
        let idx = try #require(started.plotID.flatMap { world.intrigue.plots.index(ofPlotID: $0) })

        var couped = false
        for seed in UInt64(1)...UInt64(50) {
            var copy = world
            var rng = GameRandom(seed: seed)
            PlotSystem.resolvePlot(&copy, plotIndex: idx, date: date, random: &rng)
            if copy.countries.ruler[tur.index] == noble {
                couped = true
                #expect(copy.intrigue.prisoners.isImprisoned(ruler))
                #expect(copy.intrigue.totalCoupsSucceeded == 1)
                break
            }
        }
        #expect(couped)
    }

    @Test("Sway and Seduce boost opinion; Seduce creates adulterer secrets")
    func testSwayAndSeducePlots() throws {
        var (world, tur, hun, date) = makeTestWorld()
        let plotter = try #require(world.countries.ruler[tur.index])
        let target = try #require(world.countries.ruler[hun.index])
        world.people.characters.skills[plotter.index][Skill.intrigue.rawValue] = 16
        world.people.characters.skills[plotter.index][Skill.diplomacy.rawValue] = 16
        world.diplomacy.setOpinion(of: tur, by: hun, value: 0)

        let swayStart = PlotSystem.startPlot(&world, kind: .sway, plotter: plotter, plotterCountry: tur, target: target, targetCountry: hun, date: date)
        let swayIdx = try #require(swayStart.plotID.flatMap { world.intrigue.plots.index(ofPlotID: $0) })
        var swayed = false
        for seed in UInt64(1)...UInt64(50) {
            var copy = world
            var rng = GameRandom(seed: seed)
            PlotSystem.resolvePlot(&copy, plotIndex: swayIdx, date: date, random: &rng)
            if copy.diplomacy.opinion(of: tur, by: hun) >= PlotModel.swayOpinionGain {
                swayed = true
                break
            }
        }
        #expect(swayed)

        let seduceStart = PlotSystem.startPlot(&world, kind: .seduce, plotter: plotter, plotterCountry: tur, target: target, targetCountry: hun, date: date)
        let seduceIdx = try #require(seduceStart.plotID.flatMap { world.intrigue.plots.index(ofPlotID: $0) })
        var seduced = false
        for seed in UInt64(1)...UInt64(50) {
            var copy = world
            var rng = GameRandom(seed: seed)
            PlotSystem.resolvePlot(&copy, plotIndex: seduceIdx, date: date, random: &rng)
            if copy.intrigue.secrets.kind.contains(.adulterer) {
                seduced = true
                break
            }
        }
        #expect(seduced)
    }

    @Test("Blackmail requires a known secret, grants a Hook, and Hook can demand gold or stop a plot")
    func testBlackmailAndHooks() throws {
        var (world, tur, hun, date) = makeTestWorld()
        let plotter = try #require(world.countries.ruler[tur.index])
        let target = try #require(world.countries.ruler[hun.index])

        // Without a secret, blackmail is refused.
        let denied = PlotSystem.startPlot(&world, kind: .blackmail, plotter: plotter, plotterCountry: tur, target: target, targetCountry: hun, date: date)
        #expect(denied.plotID == nil)

        // Add a known secret and start blackmail.
        PlotSystem.addSecret(&world, owner: target, kind: .embezzler, knownBy: [tur], date: date)
        world.people.characters.skills[plotter.index][Skill.intrigue.rawValue] = 18
        let started = PlotSystem.startPlot(&world, kind: .blackmail, plotter: plotter, plotterCountry: tur, target: target, targetCountry: hun, date: date)
        let idx = try #require(started.plotID.flatMap { world.intrigue.plots.index(ofPlotID: $0) })

        var hookedWorld: World?
        for seed in UInt64(1)...UInt64(50) {
            var copy = world
            var rng = GameRandom(seed: seed)
            PlotSystem.resolvePlot(&copy, plotIndex: idx, date: date, random: &rng)
            if PlotSystem.activeHook(copy, holderCountry: tur, on: target, date: date) != nil {
                hookedWorld = copy
                break
            }
        }
        var w = try #require(hookedWorld)
        let hookID = try #require(PlotSystem.activeHook(w, holderCountry: tur, on: target, date: date))

        // Use hook to demand gold.
        var goldCopy = w
        goldCopy.countries.treasury[hun.index] = 200
        let beforeTur = goldCopy.countries.treasury[tur.index]
        #expect(PlotSystem.useHook(&goldCopy, hookID: hookID, use: .demandGold, by: tur, date: date) == nil)
        #expect(goldCopy.countries.treasury[tur.index] > beforeTur)

        // Use hook to force target to abandon their plot against TUR.
        let enemyPlot = PlotSystem.startPlot(&w, kind: .murder, plotter: target, plotterCountry: hun, target: plotter, targetCountry: tur, date: date)
        let enemyPID = try #require(enemyPlot.plotID)
        let enemyIdx = try #require(w.intrigue.plots.index(ofPlotID: enemyPID))
        #expect(w.intrigue.plots.active[enemyIdx])
        #expect(PlotSystem.useHook(&w, hookID: hookID, use: .abandonPlot, by: tur, date: date) == nil)
        #expect(!w.intrigue.plots.active[enemyIdx])
    }

    @Test("Found out punishments (Imprison, Execute, Exile, Forgive) apply expected effects and opinions")
    func testFoundOutPunishments() throws {
        var (world, tur, hun, date) = makeTestWorld()
        world.humanCountries = [tur]
        let victim = try #require(world.countries.ruler[tur.index])
        let plotter = try #require(world.countries.ruler[hun.index])
        world.diplomacy.setOpinion(of: tur, by: hun, value: 0)

        let started = PlotSystem.startPlot(&world, kind: .murder, plotter: plotter, plotterCountry: hun, target: victim, targetCountry: tur, date: date)
        let idx = try #require(started.plotID.flatMap { world.intrigue.plots.index(ofPlotID: $0) })
        var rng = GameRandom(seed: 42)
        PlotSystem.triggerDiscovery(&world, plotIndex: idx, date: date, random: &rng)
        let disc = try #require(world.intrigue.pendingDiscoveries.first)

        // 1. Imprison
        var wImprison = world
        #expect(PlotSystem.resolveDiscovery(&wImprison, discoveryID: disc.id, punishment: .imprison, by: tur, date: date, random: &rng) == nil)
        #expect(wImprison.intrigue.prisoners.isImprisoned(plotter))
        #expect(PlotSystem.startPlot(&wImprison, kind: .murder, plotter: plotter, plotterCountry: hun, target: victim, targetCountry: tur, date: date).plotID == nil)

        // 2. Execute
        var wExecute = world
        let prestigeBefore = wExecute.countries.prestige[tur.index]
        #expect(PlotSystem.resolveDiscovery(&wExecute, discoveryID: disc.id, punishment: .execute, by: tur, date: date, random: &rng) == nil)
        #expect(!wExecute.people.characters.isAlive(plotter))
        #expect(wExecute.countries.prestige[tur.index] >= prestigeBefore)
        #expect(wExecute.diplomacy.opinion(of: tur, by: hun) <= PlotModel.executeDynastyOpinion)

        // 3. Exile
        var wExile = world
        wExile.people.characters.gold[plotter.index] = 100
        let treasuryBefore = wExile.countries.treasury[tur.index]
        #expect(PlotSystem.resolveDiscovery(&wExile, discoveryID: disc.id, punishment: .exile, by: tur, date: date, random: &rng) == nil)
        #expect(wExile.intrigue.exiles.isExiled(plotter, from: tur))
        #expect(wExile.countries.treasury[tur.index] == treasuryBefore + 100)
        #expect(wExile.diplomacy.opinion(of: tur, by: hun) == PlotModel.exileFamilyOpinion)

        // 4. Forgive
        var wForgive = world
        #expect(PlotSystem.resolveDiscovery(&wForgive, discoveryID: disc.id, punishment: .forgive, by: tur, date: date, random: &rng) == nil)
        #expect(wForgive.diplomacy.opinion(of: tur, by: hun) == PlotModel.forgiveOpinionGain)
    }

    @Test("Multiplayer PlayerOrder round-trip works for plot actions")
    func testPlayerOrderPlotActions() throws {
        let session = try GameSession(tag: "TUR", seed: 1453)
        let tur = try #require(session.world.countries.id(forTag: "TUR"))
        let hun = try #require(session.world.countries.id(forTag: "HUN"))
        let target = try #require(session.world.countries.ruler[hun.index])

        let startRes = session.perform(.startPlot(kind: PlotKind.murder.rawValue, target: target.index, targetCountry: hun.index))
        #expect(startRes.ok)
        let plotID = startRes.value
        #expect(plotID > 0)

        let digRes = session.perform(.setSpymasterDig(targetCountry: hun.index))
        #expect(digRes.ok)
        #expect(session.world.intrigue.spymasterDigTarget[tur.index] == hun)

        let stopRes = session.perform(.abandonPlot(plotID: plotID))
        #expect(stopRes.ok)
        let idx = try #require(session.world.intrigue.plots.index(ofPlotID: plotID))
        #expect(!session.world.intrigue.plots.active[idx])
    }

    @Test("Save format v7 preserves plots, secrets, prisoners, exiles, and refuses v6")
    func testSaveLoadIntrigueAndVersion() throws {
        var (world, tur, hun, date) = makeTestWorld()
        let plotter = try #require(world.countries.ruler[tur.index])
        let target = try #require(world.countries.ruler[hun.index])

        _ = PlotSystem.startPlot(&world, kind: .murder, plotter: plotter, plotterCountry: tur, target: target, targetCountry: hun, date: date)
        PlotSystem.addSecret(&world, owner: target, kind: .heretic, knownBy: [tur], date: date)
        world.intrigue.prisoners.imprison(target, by: tur, date: date, reason: "Test")
        world.intrigue.exiles.add(character: plotter, fromCountry: hun, hostCountry: tur, date: date, reason: "Test")
        PlotSystem.setSpymasterDigTarget(&world, country: tur, target: hun)

        let sim = Simulation(world: world, startDate: date, seed: 1453)
        let snap = SaveSnapshot(capturing: sim)
        #expect(snap.formatVersion == SaveSnapshot.currentFormatVersion)
        #expect(snap.formatVersion >= 7)

        let data = try JSONEncoder().encode(snap)
        let decoded = try JSONDecoder().decode(SaveSnapshot.self, from: data)
        let restored = try decoded.restore()

        #expect(restored.world.intrigue == sim.world.intrigue)

        // Format v6 is refused (no backwards compatibility).
        var oldSnap = decoded
        oldSnap.formatVersion = 6
        #expect(throws: SaveGameError.unsupportedFormatVersion(6)) {
            _ = try oldSnap.restore()
        }
    }

    @Test("Plots use their own RNG stream and two games stay identical")
    func testSeparateRNGStreamAndDeterminism() throws {
        var (world, tur, hun, date) = makeTestWorld()
        let plotter = try #require(world.countries.ruler[tur.index])
        let target = try #require(world.countries.ruler[hun.index])
        _ = PlotSystem.startPlot(&world, kind: .murder, plotter: plotter, plotterCountry: tur, target: target, targetCountry: hun, date: date)

        var mainRng = GameRandom(seed: 98765)
        let beforeState = mainRng.rawState
        PlotSystem.runMonthly(&world, date: date, random: &mainRng)
        #expect(mainRng.rawState == beforeState)

        // Two simulations with the same seed stay identical after 180 days.
        let simA = Simulation(world: Scenario1453.makeWorld(), startDate: Scenario1453.startDate, seed: 2026)
        let simB = Simulation(world: Scenario1453.makeWorld(), startDate: Scenario1453.startDate, seed: 2026)
        simA.advance(days: 180)
        simB.advance(days: 180)
        #expect(WorldChecksum(simA) == WorldChecksum(simB))
    }

    @Test("Computer plotting AI starts plots across realms and alerts fire for suspected/discovered plots")
    func testComputerPlottingAndPlayerAlerts() throws {
        // 1. Over 3 years, AI countries start plots deterministically.
        let sim = Simulation(world: Scenario1453.makeWorld(), startDate: Scenario1453.startDate, seed: 777)
        sim.advance(days: 365 * 3)
        #expect(sim.world.intrigue.totalPlotsStarted > 0)

        // 2. Player alerts surface suspected and discovered plots.
        let session = try GameSession(tag: "TUR", seed: 1453)
        let tur = try #require(session.world.countries.id(forTag: "TUR"))
        let hun = try #require(session.world.countries.id(forTag: "HUN"))
        let turRuler = try #require(session.world.countries.ruler[tur.index])
        let hunRuler = try #require(session.world.countries.ruler[hun.index])

        let started = PlotSystem.startPlot(
            &session.simulation.world,
            kind: .murder,
            plotter: hunRuler,
            plotterCountry: hun,
            target: turRuler,
            targetCountry: tur,
            date: session.date
        )
        let idx = try #require(started.plotID.flatMap { session.world.intrigue.plots.index(ofPlotID: $0) })
        session.simulation.world.intrigue.plots.suspectedByTarget[idx] = true
        let alertsSuspected = session.activeAlerts()
        #expect(alertsSuspected.contains(where: { $0.kind == .plotSuspected }))

        var rng = GameRandom(seed: 12)
        PlotSystem.triggerDiscovery(&session.simulation.world, plotIndex: idx, date: session.date, random: &rng)
        let alertsDiscovered = session.activeAlerts()
        #expect(alertsDiscovered.contains(where: { $0.kind == .plotDiscovered }))
    }
}
