import Foundation
import Testing
@testable import GezCore

@Suite("Phase 24: Spy Network Engine")
struct SpyTests {

    private func makeTestWorld() -> (World, CountryID, CountryID, CountryID) {
        let world = Scenario1453.makeWorld()
        let tur = world.countries.id(forTag: "TUR")!
        let ven = world.countries.id(forTag: "VEN")!
        let fra = world.countries.id(forTag: "FRA")!
        return (world, tur, ven, fra)
    }

    private func setSpymasterIntrigue(_ world: inout World, country: CountryID, intrigue: Int) {
        if let spy = world.countries.council[country.index][CouncilSeat.spymaster.rawValue],
           world.people.characters.isAlive(spy) {
            world.people.characters.skills[spy.index][Skill.intrigue.rawValue] = intrigue
        } else if let ch = world.people.characters.ids.first(where: {
            world.people.characters.isAlive($0) && world.people.characters.court[$0.index] == country
        }) {
            world.people.characters.skills[ch.index][Skill.intrigue.rawValue] = intrigue
            world.countries.council[country.index][CouncilSeat.spymaster.rawValue] = ch
        }
    }

    @Test("Spy network growth scales with Spymaster Intrigue and digging synergy")
    func networkGrowthAndSpymasterSkill() {
        var (world, tur, ven, _) = makeTestWorld()
        let date = GameDate(year: 1453, month: 6, day: 1)

        setSpymasterIntrigue(&world, country: tur, intrigue: 8)
        setSpymasterIntrigue(&world, country: ven, intrigue: 8)
        let baseGrowth = SpySystem.monthlyGrowth(in: world, from: tur, in: ven)
        #expect(abs(baseGrowth - SpyModel.baseMonthlyGrowth) < 0.001)

        setSpymasterIntrigue(&world, country: tur, intrigue: 16)
        let highGrowth = SpySystem.monthlyGrowth(in: world, from: tur, in: ven)
        #expect(highGrowth > baseGrowth)

        setSpymasterIntrigue(&world, country: ven, intrigue: 16)
        let defendedGrowth = SpySystem.monthlyGrowth(in: world, from: tur, in: ven)
        #expect(defendedGrowth < highGrowth)

        // Digging in the same country adds +25% growth speed.
        PlotSystem.setSpymasterDigTarget(&world, country: tur, target: ven)
        let digGrowth = SpySystem.monthlyGrowth(in: world, from: tur, in: ven)
        #expect(abs(digGrowth - min(SpyModel.maxMonthlyGrowth, defendedGrowth * SpyModel.diggingSameCountryBonus)) < 0.001)

        let res = SpySystem.startNetwork(&world, from: tur, in: ven, date: date)
        #expect(res.ok)
        var rng = GameRandom(seed: 42)
        SpySystem.runMonthly(&world, date: date, random: &rng)
        #expect(abs(SpySystem.networkStrength(in: world, from: tur, in: ven) - digGrowth) < 0.001)
    }

    @Test("Network cap is 2 base, 3 with Spymaster Intrigue 14+, and stopped networks decay")
    func networkCapAndDecay() {
        var (world, tur, ven, fra) = makeTestWorld()
        let hun = world.countries.id(forTag: "HUN")!
        let pol = world.countries.id(forTag: "POL")!
        let date = GameDate(year: 1453, month: 6, day: 1)

        setSpymasterIntrigue(&world, country: tur, intrigue: 10)
        #expect(SpySystem.networkCap(in: world, for: tur) == 2)
        #expect(SpySystem.startNetwork(&world, from: tur, in: ven, date: date).ok)
        #expect(SpySystem.startNetwork(&world, from: tur, in: fra, date: date).ok)
        #expect(!SpySystem.startNetwork(&world, from: tur, in: hun, date: date).ok)

        // Raise Intrigue to 14 -> cap becomes 3.
        setSpymasterIntrigue(&world, country: tur, intrigue: 14)
        #expect(SpySystem.networkCap(in: world, for: tur) == 3)
        #expect(SpySystem.startNetwork(&world, from: tur, in: hun, date: date).ok)
        #expect(!SpySystem.startNetwork(&world, from: tur, in: pol, date: date).ok)

        // Stop network in VEN and verify monthly decay (-2/month).
        if let idx = world.spies.networks.index(from: tur, in: ven) {
            world.spies.networks.strength[idx] = 10.0
        }
        #expect(SpySystem.stopNetwork(&world, from: tur, in: ven))
        var rng = GameRandom(seed: 100)
        SpySystem.runMonthly(&world, date: date, random: &rng)
        #expect(abs(SpySystem.networkStrength(in: world, from: tur, in: ven) - 8.0) < 0.001)
    }

    @Test("Fog of war reveals infiltrated country only to the spying player")
    func fogOfWarPerPlayer() {
        var (world, tur, _, fra) = makeTestWorld()
        let mng = world.countries.id(forTag: "MNG")!
        world.fogOfWar = true
        let mngCap = world.countries.capital[mng.index]!

        // Neither TUR nor FRA can see Ming's capital initially.
        #expect(!FogOfWar.visibility(for: tur, in: world).canSee(mngCap))
        #expect(!FogOfWar.visibility(for: fra, in: world).canSee(mngCap))

        // Below threshold (49.9): still hidden.
        let date = GameDate(year: 1453, month: 6, day: 1)
        world.spies.networks.add(owner: tur, target: mng, strength: 49.9, building: true, startedDate: date)
        #expect(!FogOfWar.visibility(for: tur, in: world).canSee(mngCap))

        // At threshold (50.0): visible to TUR, still hidden from FRA.
        world.spies.networks.strength[0] = 50.0
        #expect(FogOfWar.visibility(for: tur, in: world).canSee(mngCap))
        #expect(!FogOfWar.visibility(for: fra, in: world).canSee(mngCap))
    }

    @Test("Spy network speeds up fabricated claims and strengthens foreign plots")
    func passiveClaimAndPlotBonuses() {
        var (world, tur, ven, _) = makeTestWorld()
        let date = GameDate(year: 1453, month: 6, day: 1)
        let venProv = world.provinces(ownedBy: ven).first!

        let baseClaimDays = DiplomatRules.fabricateWorkDays(from: tur, on: venProv, in: world)

        // Start a foreign murder plot from TUR ruler against VEN ruler.
        let turRuler = world.countries.ruler[tur.index]!
        let venRuler = world.countries.ruler[ven.index]!
        let started = PlotSystem.startPlot(
            &world, kind: .murder, plotter: turRuler, plotterCountry: tur,
            target: venRuler, targetCountry: ven, date: date
        )
        let plotIdx = world.intrigue.plots.index(ofPlotID: started.plotID!)!
        let baseProgress = PlotSystem.monthlyProgress(world, plotIndex: plotIdx)
        let baseSuccess = PlotSystem.successChance(world, plotIndex: plotIdx)

        // Add a 100-strength spy network in VEN.
        world.spies.networks.add(owner: tur, target: ven, strength: 100.0, building: true, startedDate: date)

        let spyClaimDays = DiplomatRules.fabricateWorkDays(from: tur, on: venProv, in: world)
        #expect(spyClaimDays < baseClaimDays)
        #expect(abs(Double(spyClaimDays) - Double(baseClaimDays) * 0.75) <= 2.0)

        let spyProgress = PlotSystem.monthlyProgress(world, plotIndex: plotIdx)
        let spySuccess = PlotSystem.successChance(world, plotIndex: plotIdx)
        #expect(spyProgress > baseProgress)
        #expect(spySuccess > baseSuccess || baseSuccess >= PlotModel.maxSuccessChance)
    }

    @Test("Being caught cuts network, freezes building, drops opinion & trust, and 2 catches grant Espionage CB")
    func caughtEffectsAndEspionageCB() {
        var (world, tur, ven, _) = makeTestWorld()
        let date1 = GameDate(year: 1454, month: 1, day: 1)
        let date2 = GameDate(year: 1455, month: 1, day: 1)

        // Discovery chance is higher when target Spymaster is strong and guarding at home.
        setSpymasterIntrigue(&world, country: tur, intrigue: 8)
        setSpymasterIntrigue(&world, country: ven, intrigue: 14)
        PlotSystem.setSpymasterDigTarget(&world, country: ven, target: nil)
        let guardRisk = SpySystem.monthlyDiscoveryChance(in: world, from: tur, in: ven, strength: 80.0)
        PlotSystem.setSpymasterDigTarget(&world, country: ven, target: tur)
        let digRisk = SpySystem.monthlyDiscoveryChance(in: world, from: tur, in: ven, strength: 80.0)
        #expect(guardRisk > digRisk)

        world.spies.networks.add(owner: tur, target: ven, strength: 60.0, building: true, startedDate: date1)
        world.diplomacy.setOpinion(of: tur, by: ven, value: 10)
        world.diplomacy.setTrust(of: tur, by: ven, value: 50)

        // 1st catch: -25 network, 6-month freeze, -25 opinion, -10 trust, no CB yet.
        SpySystem.recordCaught(&world, offender: tur, victim: ven, date: date1)
        #expect(abs(SpySystem.networkStrength(in: world, from: tur, in: ven) - 35.0) < 0.001)
        #expect(!SpySystem.isBuildingNetwork(in: world, from: tur, in: ven))
        #expect(world.diplomacy.opinion(of: tur, by: ven) == -15)
        #expect(world.diplomacy.trust(of: tur, by: ven) == 40)
        #expect(!SpySystem.hasEspionageCB(in: world, attacker: ven, against: tur, on: date1))

        // Cannot resume while frozen.
        let blocked = SpySystem.startNetwork(&world, from: tur, in: ven, date: date1.adding(days: 30))
        #expect(!blocked.ok)

        // Can resume after 6 months.
        let resumed = SpySystem.startNetwork(&world, from: tur, in: ven, date: date2)
        #expect(resumed.ok)

        // 2nd catch within 10 years -> grants 5-year Espionage CB to VEN against TUR.
        SpySystem.recordCaught(&world, offender: tur, victim: ven, date: date2)
        #expect(SpySystem.hasEspionageCB(in: world, attacker: ven, against: tur, on: date2))
        let cbs = world.diplomacy.availableCasusBelli(attacker: ven, defender: tur, in: world)
        #expect(cbs.contains(where: { $0.type == .espionage && $0.warGoal == .superiority }))

        // CB expires after 5 years on monthly tick.
        var rng = GameRandom(seed: 7)
        let afterExpiry = GameDate(year: 1460, month: 2, day: 1)
        SpySystem.runMonthly(&world, date: afterExpiry, random: &rng)
        #expect(!SpySystem.hasEspionageCB(in: world, attacker: ven, against: tur, on: afterExpiry))
    }

    @Test("PlayerOrder, Save/Load round-trip, separate RNG stream, and deterministic lockstep stay identical")
    func ordersSaveAndDeterminism() throws {
        let session1 = try GameSession(tag: "TUR", seed: 2026)
        let session2 = try GameSession(tag: "TUR", seed: 2026)
        let tur = try #require(session1.world.countries.id(forTag: "TUR"))
        let ven = try #require(session1.world.countries.id(forTag: "VEN"))

        let r1 = session1.perform(.startSpyNetwork(targetCountry: ven.index))
        let r2 = session2.perform(.startSpyNetwork(targetCountry: ven.index))
        #expect(r1.ok && r2.ok)

        // Separate RNG stream: SpySystem.runMonthly does not perturb main RNG state.
        var testWorld = session1.simulation.world
        var mainRng = GameRandom(seed: 12345)
        let beforeState = mainRng.rawState
        SpySystem.runMonthly(&testWorld, date: session1.date, random: &mainRng)
        #expect(mainRng.rawState == beforeState)

        // Advance 12 months in both games; checksums must match bit-for-bit.
        session1.simulation.advance(days: 365)
        session2.simulation.advance(days: 365)
        #expect(WorldChecksum(session1.simulation) == WorldChecksum(session2.simulation))
        #expect(SpySystem.networkStrength(in: session1.simulation.world, from: tur, in: ven) > 0)

        // Save and reload round-trip preserves espionage state exactly.
        let snap = SaveSnapshot(capturing: session1.simulation)
        #expect(snap.formatVersion == SaveSnapshot.currentFormatVersion)
        let data = try JSONEncoder().encode(snap)
        let decoded = try JSONDecoder().decode(SaveSnapshot.self, from: data)
        let restored = try decoded.restore()
        #expect(restored.world.spies == session1.simulation.world.spies)
        #expect(WorldChecksum(restored) == WorldChecksum(session1.simulation))

        // Older save format version is refused (no backwards compatibility).
        var oldSnap = decoded
        oldSnap.formatVersion = SaveSnapshot.currentFormatVersion - 1
        #expect(throws: SaveGameError.unsupportedFormatVersion(SaveSnapshot.currentFormatVersion - 1)) {
            _ = try oldSnap.restore()
        }

        // Stop order works cleanly.
        let stopRes = session1.perform(.stopSpyNetwork(targetCountry: ven.index))
        #expect(stopRes.ok)
        #expect(!SpySystem.isBuildingNetwork(in: session1.simulation.world, from: tur, in: ven))
    }

    @Test("Sabotage Reputation drops prestige, neighbour opinion, and enforces 3-year cooldown")
    func sabotageReputationAction() {
        var (world, tur, ven, _) = makeTestWorld()
        let date = GameDate(year: 1454, month: 6, day: 1)
        world.spies.networks.add(owner: tur, target: ven, strength: 80.0, building: true, startedDate: date)
        world.countries.prestige[ven.index] = 30.0
        let nb = world.countries.ids.first(where: { $0 != ven && world.areNeighbors(ven, $0) })!
        world.diplomacy.setOpinion(of: ven, by: nb, value: 20)

        var rng = GameRandom(seed: 501)
        let out = SpySystem.performAction(.sabotageReputation, in: &world, from: tur, in: ven, date: date, random: &rng)
        #expect(out.ok)
        #expect(abs(world.countries.prestige[ven.index] - 15.0) < 0.001)
        #expect(world.diplomacy.opinion(of: ven, by: nb) == 0)

        // Cannot repeat while on 3-year cooldown.
        world.spies.networks.strength[0] = 80.0
        let again = SpySystem.canPerformAction(.sabotageReputation, in: world, from: tur, in: ven, date: date.adding(days: 60))
        #expect(!again.ok)
    }

    @Test("Back Rebels boosts brewing faction or foments province unrest for 2 years")
    func backRebelsAction() {
        var (world, tur, ven, _) = makeTestWorld()
        let date = GameDate(year: 1454, month: 6, day: 1)
        world.spies.networks.add(owner: tur, target: ven, strength: 90.0, building: true, startedDate: date)
        world.countries.treasury[tur.index] = 200.0

        // Case A: brewing rebel faction exists -> +30% progress.
        var faction = RebelFaction(id: 999, country: ven, kind: .peasants)
        faction.progress = 25.0
        world.unrest.factions.append(faction)

        var rng = GameRandom(seed: 502)
        let outA = SpySystem.performAction(.backRebels, in: &world, from: tur, in: ven, date: date, random: &rng)
        #expect(outA.ok)
        #expect(world.countries.treasury[tur.index] == 160.0)
        let updated = world.unrest.factions.first(where: { $0.id == 999 })!
        #expect(abs(updated.progress - 55.0) < 0.001)

        // Case B: no brewing faction -> +10 spy unrest in up to 3 provinces, surfaced in UnrestSystem.causes.
        world.unrest.factions.removeAll { $0.country == ven }
        world.spies.networks.strength[0] = 90.0
        let outB = SpySystem.performAction(.backRebels, in: &world, from: tur, in: ven, date: date, random: &rng)
        #expect(outB.ok)
        #expect(world.spies.unrestEffects.count > 0)
        let affectedProv = world.spies.unrestEffects.province[0]
        #expect(SpySystem.spyUnrestPoints(in: world, province: affectedProv) >= SpyModel.backRebelsUnrestBoost)
        let causes = UnrestSystem.causes(world, in: affectedProv, date: date)
        #expect(causes.contains(where: { $0.cause == .espionage && $0.points >= SpyModel.backRebelsUnrestBoost }))
    }

    @Test("Sabotage Building cancels active construction or downgrades a built level")
    func sabotageBuildingAction() {
        var (world, tur, ven, _) = makeTestWorld()
        let date = GameDate(year: 1454, month: 6, day: 1)
        let venProv = world.provinces(ownedBy: ven).first!
        world.spies.networks.add(owner: tur, target: ven, strength: 100.0, building: true, startedDate: date)
        world.countries.treasury[tur.index] = 200.0

        // Clear any 1453 starting buildings in venProv, then place a level-2 building.
        let T = world.economy.buildings.typeCount
        for t in 0..<T {
            world.economy.buildings.setLevel(venProv, BuildingTypeID(t), 0)
        }
        let bType = BuildingTypeID(0)
        world.economy.buildings.setLevel(venProv, bType, 2)
        // Also add an active construction first to verify construction is cancelled first.
        world.economy.buildings.constructions.append(
            Construction(province: venProv, type: bType, level: 3, monthsLeft: 6, totalMonths: 12)
        )

        var rng = GameRandom(seed: 503)
        let out1 = SpySystem.performAction(.sabotageBuilding, in: &world, from: tur, in: ven, province: venProv, date: date, random: &rng)
        #expect(out1.ok)
        #expect(!world.economy.buildings.constructions.contains(where: { $0.province == venProv }))
        #expect(world.economy.buildings.level(venProv, bType) == 2)

        // Second sabotage downgrades the built building from 2 -> 1.
        world.spies.networks.strength[0] = 100.0
        let out2 = SpySystem.performAction(.sabotageBuilding, in: &world, from: tur, in: ven, province: venProv, date: date, random: &rng)
        #expect(out2.ok)
        #expect(world.economy.buildings.level(venProv, bType) == 1)
    }

    @Test("Sabotage Building on a fort clamps fortGarrison to maxGarrison")
    func sabotageFortClampsGarrison() {
        var (world, tur, ven, _) = makeTestWorld()
        let date = GameDate(year: 1454, month: 6, day: 1)
        let venProv = world.provinces(ownedBy: ven).first!
        world.spies.networks.add(owner: tur, target: ven, strength: 100.0, building: true, startedDate: date)
        world.countries.treasury[tur.index] = 200.0

        let T = world.economy.buildings.typeCount
        for t in 0..<T {
            world.economy.buildings.setLevel(venProv, BuildingTypeID(t), 0)
        }
        world.economy.buildings.constructions.removeAll { $0.province == venProv }

        guard let fortIdx = world.economy.buildingTypes.firstIndex(where: {
            if case .fort = $0.effect { return true }
            return false
        }) else {
            Issue.record("No fort building type found")
            return
        }
        let fortType = BuildingTypeID(fortIdx)
        world.economy.buildings.setLevel(venProv, fortType, 2)
        world.provinces.fortLevel[venProv.index] = 2
        world.provinces.fortGarrison[venProv.index] = 2000

        var rng = GameRandom(seed: 505)
        let out = SpySystem.performAction(.sabotageBuilding, in: &world, from: tur, in: ven, province: venProv, date: date, random: &rng)
        #expect(out.ok)
        #expect(world.provinces.fortLevel[venProv.index] == 1)
        #expect(world.provinces.fortGarrison[venProv.index] <= world.provinces.maxGarrison(of: venProv))
        #expect(world.provinces.fortGarrison[venProv.index] == 1000)
    }

    @Test("Steal Technology grants +25% research progress when target is ahead and enforces 5-year cooldown")
    func stealTechnologyActionAndOrder() throws {
        let session = try GameSession(tag: "TUR", seed: 504)
        let tur = try #require(session.world.countries.id(forTag: "TUR"))
        let ven = try #require(session.world.countries.id(forTag: "VEN"))
        let date = session.date

        session.simulation.world.tech.setLevel(tur, .diplomatic, 3)
        session.simulation.world.tech.setLevel(ven, .diplomatic, 5)
        let beforeProg = session.simulation.world.tech.progress(tur, .diplomatic)
        session.simulation.world.spies.networks.add(owner: tur, target: ven, strength: 80.0, building: true, startedDate: date)

        let res = session.perform(.performSpyAction(
            action: SpyActionKind.stealTechnology.rawValue,
            targetCountry: ven.index,
            province: -1,
            techTrack: TechTrack.diplomatic.rawValue
        ))
        #expect(res.ok)
        let afterProg = session.simulation.world.tech.progress(tur, .diplomatic)
        #expect(afterProg >= beforeProg + 100.0)

        // On 5-year cooldown: second attempt is refused.
        session.simulation.world.spies.networks.strength[0] = 80.0
        let res2 = session.perform(.performSpyAction(
            action: SpyActionKind.stealTechnology.rawValue,
            targetCountry: ven.index,
            province: -1,
            techTrack: TechTrack.diplomatic.rawValue
        ))
        #expect(!res2.ok)

        // Save/load round-trip preserves cooldowns & incidents cleanly.
        let snap = SaveSnapshot(capturing: session.simulation)
        let data = try JSONEncoder().encode(snap)
        let decoded = try JSONDecoder().decode(SaveSnapshot.self, from: data)
        let restored = try decoded.restore()
        #expect(restored.world.spies == session.simulation.world.spies)
    }

    @Test("Computer spies build networks in rivals, never spy on allies, and trigger player alerts")
    func computerSpiesAndPlayerAlerts() throws {
        // 1. Over 3 years, AI countries build networks and remain deterministic.
        let simA = Simulation(world: Scenario1453.makeWorld(), startDate: Scenario1453.startDate, seed: 888)
        let simB = Simulation(world: Scenario1453.makeWorld(), startDate: Scenario1453.startDate, seed: 888)
        simA.advance(days: 365 * 3)
        simB.advance(days: 365 * 3)
        #expect(WorldChecksum(simA) == WorldChecksum(simB))
        #expect(simA.world.spies.networks.count > 0)

        // Verify no active AI network targets an ally or subject.
        let n = simA.world.spies.networks
        for i in 0..<n.count where n.building[i] {
            let o = n.owner[i]
            let t = n.target[i]
            #expect(!simA.world.diplomacy.areAllies(o, t))
            #expect(simA.world.countries.overlord[t.index] != o)
            #expect(simA.world.countries.overlord[o.index] != t)
        }

        // 2. Player alerts fire for suspected foreign networks and caught/sabotage incidents.
        let session = try GameSession(tag: "TUR", seed: 1453)
        let tur = try #require(session.world.countries.id(forTag: "TUR"))
        let ven = try #require(session.world.countries.id(forTag: "VEN"))
        let idx = session.simulation.world.spies.networks.add(
            owner: ven, target: tur, strength: 45.0, building: true, startedDate: session.date
        )
        session.simulation.world.spies.networks.suspectedByTarget[idx] = true
        #expect(session.activeAlerts().contains(where: { $0.kind == .spySuspected }))

        SpySystem.recordCaught(&session.simulation.world, offender: ven, victim: tur, date: session.date, networkIndex: idx)
        #expect(session.activeAlerts().contains(where: { $0.kind == .spyCaught }))
    }
}
