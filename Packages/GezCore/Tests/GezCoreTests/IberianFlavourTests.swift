import Testing
import Foundation
@testable import GezCore

@Suite("Iberian Regional Flavour")
struct IberianFlavourTests {
    @Test("Mesta, Hermandades, privileges, reforms and iberian_cortes load cleanly")
    func dataLoads() throws {
        let world = Scenario1453.makeWorld()
        let cas = try #require(world.countries.id(forTag: "CAS"))
        let ara = try #require(world.countries.id(forTag: "ARA"))
        let fra = try #require(world.countries.id(forTag: "FRA"))

        let mesta = try #require(world.government.rules.estate(forKey: "mesta"))
        let hermandades = try #require(world.government.rules.estate(forKey: "hermandades"))
        #expect(world.government.has(cas, estate: mesta))
        #expect(!world.government.has(ara, estate: mesta))
        #expect(world.government.has(cas, estate: hermandades))
        #expect(world.government.has(ara, estate: hermandades))
        #expect(!world.government.has(fra, estate: hermandades))

        let privKeys = Set(world.government.rules.privileges.map(\.key))
        #expect(privKeys.contains("canadas_reales"))
        #expect(privKeys.contains("merino_wool_staple"))
        #expect(privKeys.contains("santa_hermandad"))
        #expect(privKeys.contains("municipal_fueros"))
        #expect(privKeys.contains("cortes_pactism"))

        let monReforms = Set((world.government.rules.reforms[.monarchy] ?? []).flatMap(\.options).map(\.key))
        #expect(monReforms.contains("cortes_generales"))
        #expect(monReforms.contains("casa_da_india"))

        #expect(RulingEngine.isActive(world, "iberian_cortes"))
        #expect(RulingEngine.leader(world, "iberian_cortes") == cas)
        #expect(RulingEngine.hasRole(world, "iberian_cortes", cas, "mesta_crown"))
        #expect(RulingEngine.hasRole(world, "iberian_cortes", ara, "pactist_cortes"))
        #expect(RulingEngine.value(world, "iberian_cortes", "hermandad_order") == 55)
        #expect(RulingEngine.value(world, "iberian_cortes", "mesta_prosperity") == 60)
    }

    @Test("Iberian events update iberian_cortes and survive save/load")
    func eventEffectsAndSaveRoundTrip() throws {
        let sim = Simulation(world: Scenario1453.makeWorld(), startDate: Scenario1453.startDate, seed: 20813)
        let cas = try #require(sim.world.countries.id(forTag: "CAS"))
        let date = GameDate(year: 1476, month: 4, day: 1)

        let ev = try #require(sim.world.eventRules.events.first { $0.id == "ibe_santa_hermandad_1476" })
        #expect(EventSystem.evaluate(ev.trigger, in: sim.world, for: cas, date: date))
        EventSystem.apply(ev.options[0].effects, to: &sim.world, country: cas, date: date)

        #expect(RulingEngine.hasFlag(sim.world, "iberian_cortes", "santa_hermandad_chartered"))
        #expect(RulingEngine.value(sim.world, "iberian_cortes", "hermandad_order") == 73)

        let snap = SaveSnapshot(capturing: sim)
        let data = try JSONEncoder().encode(snap)
        let decoded = try JSONDecoder().decode(SaveSnapshot.self, from: data)
        let restored = try decoded.restore()

        #expect(restored.world.rulings == sim.world.rulings)
    }
}
