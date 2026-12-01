import Testing
import Foundation
@testable import GezCore

@Suite("Ethiopian Regional Flavour")
struct EthiopianFlavourTests {
    @Test("Chewa estate, privileges, reforms and solomonic_court load cleanly")
    func dataLoads() throws {
        let world = Scenario1453.makeWorld()
        let eth = try #require(world.countries.id(forTag: "ETH"))
        let ada = try #require(world.countries.id(forTag: "ADA"))

        let chewa = try #require(world.government.rules.estate(forKey: "chewa"))
        #expect(world.government.has(eth, estate: chewa))
        #expect(!world.government.has(ada, estate: chewa))

        let privKeys = Set(world.government.rules.privileges.map(\.key))
        #expect(privKeys.contains("gult_estates"))
        #expect(privKeys.contains("frontier_chewa_colonies"))
        #expect(privKeys.contains("ketema_royal_camp"))
        #expect(privKeys.contains("monastic_gult"))

        let monReforms = Set((world.government.rules.reforms[.monarchy] ?? []).flatMap(\.options).map(\.key))
        #expect(monReforms.contains("ketema_court"))
        #expect(monReforms.contains("chewa_garrisons"))

        #expect(RulingEngine.isActive(world, "solomonic_court"))
        #expect(RulingEngine.leader(world, "solomonic_court") == eth)
        #expect(RulingEngine.value(world, "solomonic_court", "chewa_readiness") == 60)
        #expect(RulingEngine.value(world, "solomonic_court", "gult_balance") == 55)
    }

    @Test("Ethiopian events update solomonic_court and survive save/load")
    func eventEffectsAndSaveRoundTrip() throws {
        let sim = Simulation(world: Scenario1453.makeWorld(), startDate: Scenario1453.startDate, seed: 20814)
        let eth = try #require(sim.world.countries.id(forTag: "ETH"))
        let date = GameDate(year: 1456, month: 3, day: 1)

        let ev = try #require(sim.world.eventRules.events.first { $0.id == "eth_chewa_frontier_settlement" })
        #expect(EventSystem.evaluate(ev.trigger, in: sim.world, for: eth, date: date))
        EventSystem.apply(ev.options[0].effects, to: &sim.world, country: eth, date: date)

        #expect(RulingEngine.hasFlag(sim.world, "solomonic_court", "chewa_marches_settled"))
        #expect(RulingEngine.value(sim.world, "solomonic_court", "chewa_readiness") == 75)

        let snap = SaveSnapshot(capturing: sim)
        let data = try JSONEncoder().encode(snap)
        let decoded = try JSONDecoder().decode(SaveSnapshot.self, from: data)
        let restored = try decoded.restore()

        #expect(restored.world.rulings == sim.world.rulings)
    }
}
