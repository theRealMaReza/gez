import Testing
import Foundation
@testable import GezCore

@Suite("Italian Regional Flavour")
struct ItalianFlavourTests {
    @Test("Condottieri estate, privileges, reforms and italian_league load cleanly")
    func dataLoads() throws {
        let world = Scenario1453.makeWorld()
        let mlo = try #require(world.countries.id(forTag: "MLO"))
        let ven = try #require(world.countries.id(forTag: "VEN"))
        let fra = try #require(world.countries.id(forTag: "FRA"))

        let condottieri = try #require(world.government.rules.estate(forKey: "condottieri"))
        #expect(world.government.has(mlo, estate: condottieri))
        #expect(world.government.has(ven, estate: condottieri))
        #expect(!world.government.has(fra, estate: condottieri))

        let privKeys = Set(world.government.rules.privileges.map(\.key))
        #expect(privKeys.contains("standing_condotta"))
        #expect(privKeys.contains("captain_general_feud"))
        #expect(privKeys.contains("civic_militia_levy"))
        #expect(privKeys.contains("monte_bonds"))

        let repReforms = Set((world.government.rules.reforms[.republic] ?? []).flatMap(\.options).map(\.key))
        #expect(repReforms.contains("consiglio_dei_dieci"))
        #expect(repReforms.contains("condottieri_contracts"))
        let monReforms = Set((world.government.rules.reforms[.monarchy] ?? []).flatMap(\.options).map(\.key))
        #expect(monReforms.contains("renaissance_signoria"))

        #expect(RulingEngine.isActive(world, "italian_league"))
        #expect(RulingEngine.leader(world, "italian_league") == mlo)
        #expect(RulingEngine.hasRole(world, "italian_league", mlo, "signoria_court"))
        #expect(RulingEngine.hasRole(world, "italian_league", ven, "republic_commune"))
        #expect(RulingEngine.value(world, "italian_league", "league_balance") == 55)
    }

    @Test("Italian events update italian_league and survive save/load")
    func eventEffectsAndSaveRoundTrip() throws {
        let sim = Simulation(world: Scenario1453.makeWorld(), startDate: Scenario1453.startDate, seed: 20811)
        let mlo = try #require(sim.world.countries.id(forTag: "MLO"))
        let date = GameDate(year: 1455, month: 4, day: 1)

        let ev = try #require(sim.world.eventRules.events.first { $0.id == "ita_peace_of_lodi_1454" })
        #expect(EventSystem.evaluate(ev.trigger, in: sim.world, for: mlo, date: date))
        EventSystem.apply(ev.options[0].effects, to: &sim.world, country: mlo, date: date)

        #expect(RulingEngine.hasFlag(sim.world, "italian_league", "peace_of_lodi"))
        #expect(RulingEngine.value(sim.world, "italian_league", "league_balance") == 70)

        let snap = SaveSnapshot(capturing: sim)
        let data = try JSONEncoder().encode(snap)
        let decoded = try JSONDecoder().decode(SaveSnapshot.self, from: data)
        let restored = try decoded.restore()

        #expect(restored.world.rulings == sim.world.rulings)
    }
}
