import Testing
import Foundation
@testable import GezCore

@Suite("Persianate Regional Flavour")
struct PersianateFlavourTests {
    @Test("Tajik bureaucracy, Sufi orders, privileges, reforms and persianate_diwan load cleanly")
    func dataLoads() throws {
        let world = Scenario1453.makeWorld()
        let qar = try #require(world.countries.id(forTag: "QAR"))
        let hrt = try #require(world.countries.id(forTag: "HRT"))
        let fra = try #require(world.countries.id(forTag: "FRA"))

        let tajik = try #require(world.government.rules.estate(forKey: "tajik_diwan"))
        let sufi = try #require(world.government.rules.estate(forKey: "sufi_orders"))
        #expect(world.government.has(qar, estate: tajik))
        #expect(world.government.has(hrt, estate: sufi))
        #expect(!world.government.has(fra, estate: tajik))

        let privKeys = Set(world.government.rules.privileges.map(\.key))
        #expect(privKeys.contains("diwan_chancery"))
        #expect(privKeys.contains("soyurghal_grants"))
        #expect(privKeys.contains("khanqah_endowments"))
        #expect(privKeys.contains("murid_militia"))

        let monarchyReforms = Set((world.government.rules.reforms[.monarchy] ?? []).flatMap(\.options).map(\.key))
        #expect(monarchyReforms.contains("persian_diwan"))
        #expect(monarchyReforms.contains("soyurghal_tenures"))

        #expect(RulingEngine.isActive(world, "persianate_diwan"))
        #expect(RulingEngine.leader(world, "persianate_diwan") == qar)
        #expect(RulingEngine.hasRole(world, "persianate_diwan", hrt, "naqshbandi_patron"))
        #expect(RulingEngine.hasRole(world, "persianate_diwan", qar, "safaviyya_patron"))
        #expect(RulingEngine.value(world, "persianate_diwan", "pen_and_sword") == 50)
    }

    @Test("Persianate events update persianate_diwan and survive save/load")
    func eventEffectsAndSaveRoundTrip() throws {
        let sim = Simulation(world: Scenario1453.makeWorld(), startDate: Scenario1453.startDate, seed: 20809)
        let hrt = try #require(sim.world.countries.id(forTag: "HRT"))
        let date = GameDate(year: 1456, month: 4, day: 1)

        let ev = try #require(sim.world.eventRules.events.first { $0.id == "per_naqshbandi_herat_samarkand" })
        #expect(EventSystem.evaluate(ev.trigger, in: sim.world, for: hrt, date: date))
        EventSystem.apply(ev.options[0].effects, to: &sim.world, country: hrt, date: date)

        #expect(RulingEngine.hasFlag(sim.world, "persianate_diwan", "naqshbandi_charter"))
        #expect(RulingEngine.countryValue(sim.world, "persianate_diwan", "sufi_patronage", hrt) == 20)

        let snap = SaveSnapshot(capturing: sim)
        let data = try JSONEncoder().encode(snap)
        let decoded = try JSONDecoder().decode(SaveSnapshot.self, from: data)
        let restored = try decoded.restore()

        #expect(restored.world.rulings == sim.world.rulings)
    }
}
