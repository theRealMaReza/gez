import Testing
import Foundation
@testable import GezCore

@Suite("Vijayanagara Regional Flavour")
struct VijayanagaraFlavourTests {
    @Test("Nayakas, temple mathas, privileges, reforms and vijayanagara_nayakas load cleanly")
    func dataLoads() throws {
        let world = Scenario1453.makeWorld()
        let vij = try #require(world.countries.id(forTag: "VIJ"))
        let ori = try #require(world.countries.id(forTag: "ORI"))
        let fra = try #require(world.countries.id(forTag: "FRA"))

        let nayakas = try #require(world.government.rules.estate(forKey: "nayakas"))
        let mathas = try #require(world.government.rules.estate(forKey: "temple_mathas"))
        #expect(world.government.has(vij, estate: nayakas))
        #expect(!world.government.has(ori, estate: nayakas))
        #expect(world.government.has(vij, estate: mathas))
        #expect(world.government.has(ori, estate: mathas))
        #expect(!world.government.has(fra, estate: mathas))

        let privKeys = Set(world.government.rules.privileges.map(\.key))
        #expect(privKeys.contains("amaram_tenures"))
        #expect(privKeys.contains("palaiyakkarar_forts"))
        #expect(privKeys.contains("nayaka_tribute"))
        #expect(privKeys.contains("devadana_grants"))
        #expect(privKeys.contains("temple_irrigation"))

        let monarchyReforms = Set((world.government.rules.reforms[.monarchy] ?? []).flatMap(\.options).map(\.key))
        #expect(monarchyReforms.contains("amara_nayaka_system"))
        #expect(monarchyReforms.contains("rajya_governorships"))

        #expect(RulingEngine.isActive(world, "vijayanagara_nayakas"))
        #expect(RulingEngine.leader(world, "vijayanagara_nayakas") == vij)
        #expect(RulingEngine.value(world, "vijayanagara_nayakas", "nayaka_loyalty") == 60)
        #expect(RulingEngine.value(world, "vijayanagara_nayakas", "temple_patronage") == 60)
    }

    @Test("Vijayanagara events update vijayanagara_nayakas and survive save/load")
    func eventEffectsAndSaveRoundTrip() throws {
        let sim = Simulation(world: Scenario1453.makeWorld(), startDate: Scenario1453.startDate, seed: 20810)
        let vij = try #require(sim.world.countries.id(forTag: "VIJ"))
        let date = GameDate(year: 1455, month: 10, day: 1)

        let ev = try #require(sim.world.eventRules.events.first { $0.id == "vij_mahanavami_festival" })
        #expect(EventSystem.evaluate(ev.trigger, in: sim.world, for: vij, date: date))
        EventSystem.apply(ev.options[0].effects, to: &sim.world, country: vij, date: date)

        #expect(RulingEngine.hasFlag(sim.world, "vijayanagara_nayakas", "mahanavami_reviewed"))
        #expect(RulingEngine.value(sim.world, "vijayanagara_nayakas", "nayaka_loyalty") == 75)

        let snap = SaveSnapshot(capturing: sim)
        let data = try JSONEncoder().encode(snap)
        let decoded = try JSONDecoder().decode(SaveSnapshot.self, from: data)
        let restored = try decoded.restore()

        #expect(restored.world.rulings == sim.world.rulings)
    }
}
