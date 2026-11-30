import Testing
import Foundation
@testable import GezCore

@Suite("Russian Regional Flavour")
struct RussianFlavourTests {
    @Test("Pomeshchiki estate, privileges, reforms and rus_prikazy load cleanly")
    func dataLoads() throws {
        let world = Scenario1453.makeWorld()
        let mos = try #require(world.countries.id(forTag: "MOS"))
        let nov = try #require(world.countries.id(forTag: "NOV"))
        let fra = try #require(world.countries.id(forTag: "FRA"))

        let pomeshchiki = try #require(world.government.rules.estate(forKey: "pomeshchiki"))
        #expect(world.government.has(mos, estate: pomeshchiki))
        #expect(!world.government.has(nov, estate: pomeshchiki))
        #expect(!world.government.has(fra, estate: pomeshchiki))

        let privKeys = Set(world.government.rules.privileges.map(\.key))
        #expect(privKeys.contains("pomestie_grants"))
        #expect(privKeys.contains("streltsy_garrisons"))
        #expect(privKeys.contains("mestnichestvo_rolls"))
        #expect(privKeys.contains("veche_assembly"))

        let monReforms = Set((world.government.rules.reforms[.monarchy] ?? []).flatMap(\.options).map(\.key))
        #expect(monReforms.contains("prikazy_chancelleries"))
        #expect(monReforms.contains("pomestie_levy"))
        let repReforms = Set((world.government.rules.reforms[.republic] ?? []).flatMap(\.options).map(\.key))
        #expect(repReforms.contains("veche_republic"))

        #expect(RulingEngine.isActive(world, "rus_prikazy"))
        #expect(RulingEngine.leader(world, "rus_prikazy") == mos)
        #expect(RulingEngine.hasRole(world, "rus_prikazy", mos, "grand_principality"))
        #expect(RulingEngine.hasRole(world, "rus_prikazy", nov, "veche_commune"))
        #expect(RulingEngine.value(world, "rus_prikazy", "prikazy_reach") == 55)
        #expect(RulingEngine.value(world, "rus_prikazy", "pomestie_register") == 55)
    }

    @Test("Russian events update rus_prikazy and survive save/load")
    func eventEffectsAndSaveRoundTrip() throws {
        let sim = Simulation(world: Scenario1453.makeWorld(), startDate: Scenario1453.startDate, seed: 20812)
        let mos = try #require(sim.world.countries.id(forTag: "MOS"))
        let date = GameDate(year: 1485, month: 5, day: 1)

        let ev = try #require(sim.world.eventRules.events.first { $0.id == "rus_sudebnik_1497" })
        #expect(EventSystem.evaluate(ev.trigger, in: sim.world, for: mos, date: date))
        EventSystem.apply(ev.options[0].effects, to: &sim.world, country: mos, date: date)

        #expect(RulingEngine.hasFlag(sim.world, "rus_prikazy", "sudebnik_codified"))
        #expect(RulingEngine.value(sim.world, "rus_prikazy", "prikazy_reach") == 70)

        let snap = SaveSnapshot(capturing: sim)
        let data = try JSONEncoder().encode(snap)
        let decoded = try JSONDecoder().decode(SaveSnapshot.self, from: data)
        let restored = try decoded.restore()

        #expect(restored.world.rulings == sim.world.rulings)
    }
}
