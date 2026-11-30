import Testing
import Foundation
@testable import GezCore

@Suite("Mamluk Regional Flavour")
struct MamlukFlavourTests {
    @Test("Awlad al-Nas estate, Mamluk privileges, reforms and mamluk_citadel load cleanly")
    func dataLoads() throws {
        let world = Scenario1453.makeWorld()
        let mam = try #require(world.countries.id(forTag: "MAM"))
        let tur = try #require(world.countries.id(forTag: "TUR"))

        let awlad = try #require(world.government.rules.estate(forKey: "awlad_al_nas"))
        #expect(world.government.has(mam, estate: awlad))
        #expect(!world.government.has(tur, estate: awlad))

        let privKeys = Set(world.government.rules.privileges.map(\.key))
        #expect(privKeys.contains("iqta_rotation"))
        #expect(privKeys.contains("royal_julban"))
        #expect(privKeys.contains("halqa_stipends"))
        #expect(privKeys.contains("waqf_endowments"))

        let monarchyReforms = Set((world.government.rules.reforms[.monarchy] ?? []).flatMap(\.options).map(\.key))
        #expect(monarchyReforms.contains("iqta_diwan"))
        #expect(monarchyReforms.contains("burji_sultanate"))

        #expect(RulingEngine.isActive(world, "mamluk_citadel"))
        #expect(RulingEngine.leader(world, "mamluk_citadel") == mam)
        #expect(RulingEngine.value(world, "mamluk_citadel", "iqta_order") == 60)
        #expect(RulingEngine.value(world, "mamluk_citadel", "faction_cohesion") == 50)

        let eventIds = Set(world.eventRules.events.map(\.id))
        #expect(eventIds.contains("mam_inal_accession_1453"))
        #expect(eventIds.contains("mam_iqta_rotation_crisis"))
        #expect(eventIds.contains("mam_julban_riots_cairo"))
        #expect(eventIds.contains("mam_qaitbay_citadel_works"))
        #expect(eventIds.contains("mam_gunpowder_furusiyya_debate"))
    }

    @Test("Mamluk events update mamluk_citadel and survive save/load")
    func eventEffectsAndSaveRoundTrip() throws {
        let sim = Simulation(world: Scenario1453.makeWorld(), startDate: Scenario1453.startDate, seed: 20808)
        let mam = try #require(sim.world.countries.id(forTag: "MAM"))
        let date = GameDate(year: 1454, month: 3, day: 1)

        let ev = try #require(sim.world.eventRules.events.first { $0.id == "mam_inal_accession_1453" })
        #expect(EventSystem.evaluate(ev.trigger, in: sim.world, for: mam, date: date))
        EventSystem.apply(ev.options[0].effects, to: &sim.world, country: mam, date: date)

        #expect(RulingEngine.hasFlag(sim.world, "mamluk_citadel", "inali_compact"))
        #expect(RulingEngine.value(sim.world, "mamluk_citadel", "faction_cohesion") == 65)

        let snap = SaveSnapshot(capturing: sim)
        let data = try JSONEncoder().encode(snap)
        let decoded = try JSONDecoder().decode(SaveSnapshot.self, from: data)
        let restored = try decoded.restore()

        #expect(RulingEngine.hasFlag(restored.world, "mamluk_citadel", "inali_compact"))
        #expect(RulingEngine.value(restored.world, "mamluk_citadel", "faction_cohesion") == 65)
        #expect(restored.world.rulings == sim.world.rulings)
    }
}
