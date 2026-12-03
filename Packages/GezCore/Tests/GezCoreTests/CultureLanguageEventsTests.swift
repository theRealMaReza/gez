import XCTest
@testable import GezCore

final class CultureLanguageEventsTests: XCTestCase {
    private func popCount(_ world: World, country: CountryID, culture: CultureID) -> Double {
        var total = 0.0
        for p in world.provinces(ownedBy: country) {
            for i in world.pops.range(for: p) where world.pops.culture[i] == culture {
                total += world.pops.size[i]
            }
        }
        return total
    }

    func testAndalusiMoriscosEvent() throws {
        var world = Scenario1453.makeWorld()
        let cas = try XCTUnwrap(world.countries.id(forTag: "CAS"))
        let gra = try XCTUnwrap(world.countries.id(forTag: "GRA"))
        let andalusi = try XCTUnwrap(world.cultures.id(forKey: "andalusi"))
        let castilian = try XCTUnwrap(world.cultures.id(forKey: "castilian"))
        let def = try XCTUnwrap(world.eventRules.events.first { $0.id == "lang_andalusi_moriscos" })
        let date = GameDate(year: 1495, month: 1, day: 1)

        // Does not fire while Granada exists.
        XCTAssertFalse(EventSystem.conditionsMet(def.triggers, world: world, country: cas, date: date))

        // Castile conquers all Granadan provinces.
        for p in world.provinces(ownedBy: gra) {
            world.transferProvince(p, to: cas, from: gra)
        }
        XCTAssertTrue(EventSystem.conditionsMet(def.triggers, world: world, country: cas, date: date))

        let beforeAndalusi = popCount(world, country: cas, culture: andalusi)
        let beforeCastilian = popCount(world, country: cas, culture: castilian)
        XCTAssertGreaterThan(beforeAndalusi, 1000)

        var rng = GameRandom(seed: 1)
        EventSystem.applyOption(def.options[0], event: def, world: &world, country: cas, contextProvince: nil, date: date, random: &rng)
        let afterAndalusi = popCount(world, country: cas, culture: andalusi)
        let afterCastilian = popCount(world, country: cas, culture: castilian)
        XCTAssertEqual(afterAndalusi, beforeAndalusi * 0.5, accuracy: beforeAndalusi * 0.01)
        XCTAssertEqual(afterCastilian - beforeCastilian, beforeAndalusi - afterAndalusi, accuracy: 10.0)
    }

    func testNovgorodianToRussianEvent() throws {
        var world = Scenario1453.makeWorld()
        let mos = try XCTUnwrap(world.countries.id(forTag: "MOS"))
        let nov = try XCTUnwrap(world.countries.id(forTag: "NOV"))
        let novg = try XCTUnwrap(world.cultures.id(forKey: "novgorodian"))
        let rus = try XCTUnwrap(world.cultures.id(forKey: "russian"))
        let def = try XCTUnwrap(world.eventRules.events.first { $0.id == "lang_novgorodian_integration" })
        let date = GameDate(year: 1495, month: 1, day: 1)

        XCTAssertFalse(EventSystem.conditionsMet(def.triggers, world: world, country: mos, date: date))
        for p in world.provinces(ownedBy: nov) {
            world.transferProvince(p, to: mos, from: nov)
        }
        XCTAssertTrue(EventSystem.conditionsMet(def.triggers, world: world, country: mos, date: date))

        let beforeNovg = popCount(world, country: mos, culture: novg)
        let beforeRus = popCount(world, country: mos, culture: rus)
        XCTAssertGreaterThan(beforeNovg, 1000)

        var rng = GameRandom(seed: 2)
        EventSystem.applyOption(def.options[0], event: def, world: &world, country: mos, contextProvince: nil, date: date, random: &rng)
        XCTAssertEqual(popCount(world, country: mos, culture: novg), 0.0, accuracy: 1.0)
        XCTAssertEqual(popCount(world, country: mos, culture: rus), beforeRus + beforeNovg, accuracy: 10.0)
    }

    func testUzbekSpeaksChagataiEvent() throws {
        var world = Scenario1453.makeWorld()
        let uzb = try XCTUnwrap(world.countries.id(forTag: "UZB"))
        let tim = try XCTUnwrap(world.countries.id(forTag: "TIM"))
        let samarkand = try XCTUnwrap(world.provinces.id(named: "Samarkand"))
        let uzbekCul = try XCTUnwrap(world.cultures.id(forKey: "uzbek"))
        let kipchak = try XCTUnwrap(world.languages.id(forKey: "kipchak"))
        let chagatai = try XCTUnwrap(world.languages.id(forKey: "chagatai"))
        let def = try XCTUnwrap(world.eventRules.events.first { $0.id == "lang_uzbek_chagatai" })
        let date = GameDate(year: 1505, month: 1, day: 1)

        XCTAssertEqual(LanguageSystem.cultureLanguage(world, uzbekCul), kipchak)
        XCTAssertFalse(EventSystem.conditionsMet(def.triggers, world: world, country: uzb, date: date))

        world.transferProvince(samarkand, to: uzb, from: tim)
        XCTAssertTrue(EventSystem.conditionsMet(def.triggers, world: world, country: uzb, date: date))

        var rng = GameRandom(seed: 3)
        EventSystem.applyOption(def.options[0], event: def, world: &world, country: uzb, contextProvince: nil, date: date, random: &rng)
        XCTAssertEqual(world.countries.primaryCulture[uzb.index], uzbekCul, "Culture stays Uzbek")
        XCTAssertEqual(LanguageSystem.cultureLanguage(world, uzbekCul), chagatai, "Uzbek language switches to Chagatai")
        XCTAssertEqual(LanguageSystem.courtLanguage(world, uzb), chagatai)
    }

    func testTurkmenToTurkishAndOttomanCourtEvents() throws {
        var world = Scenario1453.makeWorld()
        let tur = try XCTUnwrap(world.countries.id(forTag: "TUR"))
        let turkmen = try XCTUnwrap(world.cultures.id(forKey: "turkmen"))
        let turkish = try XCTUnwrap(world.cultures.id(forKey: "turkish"))
        let persian = try XCTUnwrap(world.languages.id(forKey: "classical_persian"))
        let turkmenEv = try XCTUnwrap(world.eventRules.events.first { $0.id == "lang_turkmen_anatolia" })
        let courtEv = try XCTUnwrap(world.eventRules.events.first { $0.id == "lang_ottoman_court" })
        let date = GameDate(year: 1525, month: 1, day: 1)

        // Ensure TUR owns a Turkmen province in Anatolia (e.g. from Dulkadir/Ramadanids/Karaman).
        if popCount(world, country: tur, culture: turkmen) == 0 {
            if let p = (0..<world.provinces.count).first(where: { pid in
                world.regionName(of: ProvinceID(pid)) == "Anatolia"
                    && world.pops.range(for: ProvinceID(pid)).contains { world.pops.culture[$0] == turkmen && world.pops.size[$0] > 0 }
            }) {
                world.transferProvince(ProvinceID(p), to: tur, from: world.provinces.owner[p])
            }
        }
        XCTAssertTrue(EventSystem.conditionsMet(turkmenEv.triggers, world: world, country: tur, date: date))
        let beforeTurkm = popCount(world, country: tur, culture: turkmen)
        XCTAssertGreaterThan(beforeTurkm, 0)

        var rng = GameRandom(seed: 4)
        EventSystem.applyOption(turkmenEv.options[0], event: turkmenEv, world: &world, country: tur, contextProvince: nil, date: date, random: &rng)
        // All Anatolian Turkmen pops under TUR converted to Turkish.
        for p in world.provinces(ownedBy: tur) where world.regionName(of: p) == "Anatolia" {
            for i in world.pops.range(for: p) {
                XCTAssertNotEqual(world.pops.culture[i], turkmen)
            }
        }

        // Ottoman court swap event (option 1 = Classical Persian for free).
        XCTAssertTrue(EventSystem.conditionsMet(courtEv.triggers, world: world, country: tur, date: date))
        EventSystem.applyOption(courtEv.options[1], event: courtEv, world: &world, country: tur, contextProvince: nil, date: date, random: &rng)
        XCTAssertEqual(LanguageSystem.courtLanguage(world, tur), persian)
        XCTAssertEqual(world.countries.courtLanguageTransitionMonths[tur.index], 0)

        // Country culture effect check.
        let eff = EventEffect(kind: "country_culture", str: "turkish")
        let opt = EventOption(label: "Test", effects: [eff])
        EventSystem.applyOption(opt, event: courtEv, world: &world, country: tur, contextProvince: nil, date: date, random: &rng)
        XCTAssertEqual(world.countries.primaryCulture[tur.index], turkish)
    }
}
