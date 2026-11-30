import Testing
import Foundation
@testable import GezCore

@Suite("Ottoman Regional Flavour")
struct OttomanFlavourTests {
    @Test("Timariot estate, privileges, reforms and ottoman_divan load cleanly")
    func dataLoads() throws {
        let world = Scenario1453.makeWorld()
        let tur = try #require(world.countries.id(forTag: "TUR"))
        let fra = try #require(world.countries.id(forTag: "FRA"))

        let timariots = try #require(world.government.rules.estate(forKey: "timariots"))
        #expect(world.government.has(tur, estate: timariots))
        #expect(!world.government.has(fra, estate: timariots))

        let privKeys = Set(world.government.rules.privileges.map(\.key))
        #expect(privKeys.contains("devshirme_levy"))
        #expect(privKeys.contains("enderun_school"))
        #expect(privKeys.contains("timar_registers"))
        #expect(privKeys.contains("hereditary_zeamet"))
        #expect(privKeys.contains("akinci_raiders"))
        #expect(privKeys.contains("millet_patriarchate"))

        let monarchyReforms = Set((world.government.rules.reforms[.monarchy] ?? []).flatMap(\.options).map(\.key))
        #expect(monarchyReforms.contains("timar_administration"))
        #expect(monarchyReforms.contains("kapudan_pasha"))

        #expect(RulingEngine.isActive(world, "ottoman_divan"))
        #expect(RulingEngine.leader(world, "ottoman_divan") == tur)
        #expect(RulingEngine.value(world, "ottoman_divan", "timar_strength") == 60)
        #expect(RulingEngine.value(world, "ottoman_divan", "devshirme_reach") == 55)
        #expect(RulingEngine.value(world, "ottoman_divan", "millet_harmony") == 60)

        let eventIds = Set(world.eventRules.events.map(\.id))
        #expect(eventIds.contains("ott_gennadios_millet_1454"))
        #expect(eventIds.contains("ott_devshirme_expansion_1460"))
        #expect(eventIds.contains("ott_timar_tahrir_survey_1465"))
        #expect(eventIds.contains("ott_sephardic_millets_1492"))
        #expect(eventIds.contains("ott_janissary_timariot_rivalry"))
    }

    @Test("Ottoman flavour events shift ottoman_divan values and survive save/load")
    func eventEffectsAndSaveRoundTrip() throws {
        var world = Scenario1453.makeWorld()
        let tur = try #require(world.countries.id(forTag: "TUR"))
        let date = GameDate(year: 1455, month: 6, day: 1)

        let milletEvent = try #require(world.eventRules.events.first { $0.id == "ott_gennadios_millet_1454" })
        #expect(EventSystem.evaluate(milletEvent.trigger, in: world, for: tur, date: date))
        EventSystem.apply(milletEvent.options[0].effects, to: &world, country: tur, date: date)

        #expect(RulingEngine.hasFlag(world, "ottoman_divan", "rum_millet_chartered"))
        #expect(RulingEngine.value(world, "ottoman_divan", "millet_harmony") == 75)

        let snap = SaveSnapshot(capturing: world, date: date, seed: 42, rngState: 99)
        let data = try JSONEncoder().encode(snap)
        let decoded = try JSONDecoder().decode(SaveSnapshot.self, from: data)
        var restored = Scenario1453.makeWorld()
        decoded.restore(into: &restored)

        #expect(RulingEngine.hasFlag(restored, "ottoman_divan", "rum_millet_chartered"))
        #expect(RulingEngine.value(restored, "ottoman_divan", "millet_harmony") == 75)
    }
}
