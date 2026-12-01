import Testing
import Foundation
@testable import GezCore

@Suite("West African Regional Flavour")
struct WestAfricaFlavourTests {
    @Test("Wangara gold guilds estate, privileges, reforms and west_african_gold load cleanly")
    func dataLoads() throws {
        let world = Scenario1453.makeWorld()
        let mal = try #require(world.countries.id(forTag: "MAL"))
        let son = try #require(world.countries.id(forTag: "SON"))
        let ben = try #require(world.countries.id(forTag: "BEN"))
        let fra = try #require(world.countries.id(forTag: "FRA"))

        let guilds = try #require(world.government.rules.estate(forKey: "gold_guilds"))
        #expect(world.government.has(mal, estate: guilds))
        #expect(world.government.has(son, estate: guilds))
        #expect(world.government.has(ben, estate: guilds))
        #expect(!world.government.has(fra, estate: guilds))

        let privKeys = Set(world.government.rules.privileges.map(\.key))
        #expect(privKeys.contains("wangara_caravans"))
        #expect(privKeys.contains("nyamakala_crafts"))
        #expect(privKeys.contains("benin_palace_guilds"))
        #expect(privKeys.contains("sankore_patronage"))

        let monReforms = Set((world.government.rules.reforms[.monarchy] ?? []).flatMap(\.options).map(\.key))
        #expect(monReforms.contains("trans_saharan_monopoly"))
        #expect(monReforms.contains("palace_guild_council"))

        #expect(RulingEngine.isActive(world, "west_african_gold"))
        #expect(RulingEngine.leader(world, "west_african_gold") == mal)
        #expect(RulingEngine.hasRole(world, "west_african_gold", ben, "goldfield_patron"))
        #expect(RulingEngine.hasRole(world, "west_african_gold", son, "caravan_entrepot"))
        #expect(RulingEngine.value(world, "west_african_gold", "caravan_flow") == 60)
    }

    @Test("West African events update west_african_gold and survive save/load")
    func eventEffectsAndSaveRoundTrip() throws {
        let sim = Simulation(world: Scenario1453.makeWorld(), startDate: Scenario1453.startDate, seed: 20815)
        let mal = try #require(sim.world.countries.id(forTag: "MAL"))
        let date = GameDate(year: 1455, month: 6, day: 1)

        let ev = try #require(sim.world.eventRules.events.first { $0.id == "waf_wangara_gold_weights" })
        #expect(EventSystem.evaluate(ev.trigger, in: sim.world, for: mal, date: date))
        EventSystem.apply(ev.options[0].effects, to: &sim.world, country: mal, date: date)

        #expect(RulingEngine.hasFlag(sim.world, "west_african_gold", "wangara_weights_standardised"))
        #expect(RulingEngine.value(sim.world, "west_african_gold", "caravan_flow") == 75)
        #expect(RulingEngine.countryValue(sim.world, "west_african_gold", "guild_standing", mal) == 20)

        let snap = SaveSnapshot(capturing: sim)
        let data = try JSONEncoder().encode(snap)
        let decoded = try JSONDecoder().decode(SaveSnapshot.self, from: data)
        let restored = try decoded.restore()

        #expect(restored.world.rulings == sim.world.rulings)
    }
}
