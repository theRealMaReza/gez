import XCTest
@testable import GezCore

final class CourtLanguageLawTests: XCTestCase {
    func testEveryStartingCourtLanguageIsAllowed() throws {
        let world = Scenario1453.makeWorld()
        let hebrew = try XCTUnwrap(world.languages.id(forKey: "hebrew"))

        for c in world.countries.ids {
            let court = LanguageSystem.courtLanguage(world, c)
            let tag = world.countries.tag[c.index]
            let key = world.languages.key[court.index]
            XCTAssertTrue(
                LanguageSystem.isCourtLanguageAllowed(world, country: c, language: court),
                "\(tag) starting court language '\(key)' must be allowed"
            )
            XCTAssertFalse(
                LanguageSystem.isCourtLanguageAllowed(world, country: c, language: hebrew),
                "Hebrew must never be an allowed court language (\(tag))"
            )
        }
    }

    func testStarting1453CourtLanguageTable() throws {
        let world = Scenario1453.makeWorld()
        func courtKey(_ tag: String) throws -> String {
            let cid = try XCTUnwrap(world.countries.id(forTag: tag), "missing tag \(tag)")
            return world.languages.key[LanguageSystem.courtLanguage(world, cid).index]
        }

        XCTAssertEqual(try courtKey("PAP"), "latin")
        XCTAssertEqual(try courtKey("POL"), "latin")
        XCTAssertEqual(try courtKey("HUN"), "latin")
        XCTAssertEqual(try courtKey("MAI"), "latin")
        XCTAssertEqual(try courtKey("TIM"), "classical_persian")
        XCTAssertEqual(try courtKey("AKK"), "classical_persian")
        XCTAssertEqual(try courtKey("QAR"), "classical_persian")
        XCTAssertEqual(try courtKey("DEL"), "classical_persian")
        XCTAssertEqual(try courtKey("BAH"), "classical_persian")
        XCTAssertEqual(try courtKey("MAM"), "classical_arabic")
        XCTAssertEqual(try courtKey("GRA"), "classical_arabic")
        XCTAssertEqual(try courtKey("MOR"), "classical_arabic")
        XCTAssertEqual(try courtKey("MAL"), "classical_arabic")
        XCTAssertEqual(try courtKey("KIL"), "classical_arabic")
        XCTAssertEqual(try courtKey("TUR"), "turkish")
        XCTAssertEqual(try courtKey("CRI"), "kipchak")
        XCTAssertEqual(try courtKey("GRH"), "kipchak")
        XCTAssertEqual(try courtKey("MOS"), "russian")
        XCTAssertEqual(try courtKey("NOV"), "russian")
        XCTAssertEqual(try courtKey("LIT"), "ruthenian")
        XCTAssertEqual(try courtKey("BOH"), "czech")
        XCTAssertEqual(try courtKey("ARA"), "catalan")
        XCTAssertEqual(try courtKey("NAV"), "aragonese")
        XCTAssertEqual(try courtKey("TRE"), "greek")
        XCTAssertEqual(try courtKey("MOE"), "greek")
        XCTAssertEqual(try courtKey("VEN"), "venetian")
        XCTAssertEqual(try courtKey("MNG"), "classical_chinese")
        XCTAssertEqual(try courtKey("JOS"), "classical_chinese")
        XCTAssertEqual(try courtKey("DAI"), "classical_chinese")
        XCTAssertEqual(try courtKey("ASH"), "classical_chinese")
        XCTAssertEqual(try courtKey("PHA"), "classical_tibetan")
        XCTAssertEqual(try courtKey("VIJ"), "sanskrit")
        XCTAssertEqual(try courtKey("ETH"), "geez")
        XCTAssertEqual(try courtKey("MAJ"), "javanese")
        XCTAssertEqual(try courtKey("MLC"), "malay")
        XCTAssertEqual(try courtKey("NYU"), "mongolian")
        XCTAssertEqual(try courtKey("OIR"), "oirat")
        XCTAssertEqual(try courtKey("FRA"), "french")
    }

    func testLawChangeTransitionNoblesLoyaltyAndCooldown() throws {
        var world = Scenario1453.makeWorld()
        let tur = try XCTUnwrap(world.countries.id(forTag: "TUR"))
        let persian = try XCTUnwrap(world.languages.id(forKey: "classical_persian"))
        let greek = try XCTUnwrap(world.languages.id(forKey: "greek"))
        let latin = try XCTUnwrap(world.languages.id(forKey: "latin"))
        let noblesIdx = try XCTUnwrap(world.government.rules.estates.firstIndex(where: { $0.key == "nobles" }))
        let start = GameDate(year: 1455, month: 1, day: 1)

        // Latin is not allowed for Muslim TUR.
        XCTAssertEqual(LanguageSystem.changeCourtLanguageRefusal(world, country: tur, to: latin, date: start), .notAllowed)

        let beforeNobles = world.government.loyalty[tur.index][noblesIdx]
        let err = LanguageSystem.changeCourtLanguage(&world, country: tur, to: persian, date: start)
        XCTAssertNil(err)
        XCTAssertEqual(LanguageSystem.courtLanguage(world, tur), persian)
        XCTAssertEqual(world.countries.courtLanguageTransitionMonths[tur.index], 24)
        XCTAssertFalse(LanguageSystem.isCourtLanguageActive(world, tur))
        XCTAssertEqual(world.government.loyalty[tur.index][noblesIdx], max(0, beforeNobles - 10.0), accuracy: 1e-6)

        // Cannot change during transition.
        XCTAssertEqual(
            LanguageSystem.changeCourtLanguageRefusal(world, country: tur, to: greek, date: GameDate(year: 1455, month: 6, day: 1)),
            .inTransition(monthsLeft: 24)
        )

        // Advance 24 monthly ticks.
        for m in 1...24 {
            LanguageSystem.runMonthly(&world, date: GameDate(year: 1455 + (m / 12), month: ((m - 1) % 12) + 1, day: 1))
        }
        XCTAssertEqual(world.countries.courtLanguageTransitionMonths[tur.index], 0)
        XCTAssertTrue(LanguageSystem.isCourtLanguageActive(world, tur))
        XCTAssertTrue(LanguageSystem.hasPrestigeCourtLanguage(world, tur))

        // Still on 20-year cooldown in 1470.
        XCTAssertEqual(
            LanguageSystem.changeCourtLanguageRefusal(world, country: tur, to: greek, date: GameDate(year: 1470, month: 1, day: 1)),
            .onCooldown(untilYear: 1475)
        )

        // Allowed again in 1475 (greek is >=15% of TUR pops in 1453).
        XCTAssertNil(
            LanguageSystem.changeCourtLanguageRefusal(world, country: tur, to: greek, date: GameDate(year: 1475, month: 1, day: 1))
        )
    }

    func testFreeCourtLanguageChangeHasNoPenaltyOrTransition() throws {
        var world = Scenario1453.makeWorld()
        let tur = try XCTUnwrap(world.countries.id(forTag: "TUR"))
        let persian = try XCTUnwrap(world.languages.id(forKey: "classical_persian"))
        let noblesIdx = try XCTUnwrap(world.government.rules.estates.firstIndex(where: { $0.key == "nobles" }))
        let beforeNobles = world.government.loyalty[tur.index][noblesIdx]

        LanguageSystem.setCourtLanguageForFree(&world, country: tur, to: persian, date: GameDate(year: 1525, month: 1, day: 1))
        XCTAssertEqual(LanguageSystem.courtLanguage(world, tur), persian)
        XCTAssertEqual(world.countries.courtLanguageTransitionMonths[tur.index], 0)
        XCTAssertNil(world.countries.courtLanguageChangedOn[tur.index])
        XCTAssertEqual(world.government.loyalty[tur.index][noblesIdx], beforeNobles, accuracy: 1e-9)
    }

    func testAIKeepsHistoricalCourtLanguageUnlessClearlyBeneficial() throws {
        var world = Scenario1453.makeWorld()
        let pol = try XCTUnwrap(world.countries.id(forTag: "POL"))
        let latin = try XCTUnwrap(world.languages.id(forKey: "latin"))
        LanguageSystem.evaluateAICourtLanguage(&world, pol, date: GameDate(year: 1460, month: 1, day: 1))
        XCTAssertEqual(LanguageSystem.courtLanguage(world, pol), latin, "Poland should keep Latin court language")
    }

    func testCourtAndCultureLanguagesSurviveSaveLoadRoundTrip() throws {
        let sim = Simulation(world: Scenario1453.makeWorld(), startDate: Scenario1453.startDate, seed: 1453)
        let tur = try XCTUnwrap(sim.world.countries.id(forTag: "TUR"))
        let persian = try XCTUnwrap(sim.world.languages.id(forKey: "classical_persian"))
        let uzbekCul = try XCTUnwrap(sim.world.cultures.id(forKey: "uzbek"))
        let chagatai = try XCTUnwrap(sim.world.languages.id(forKey: "chagatai"))
        let changeDate = GameDate(year: 1456, month: 3, day: 1)

        XCTAssertNil(LanguageSystem.changeCourtLanguage(&sim.world, country: tur, to: persian, date: changeDate))
        sim.world.cultures.setLanguage(uzbekCul, to: chagatai)

        let snap = SaveSnapshot(capturing: sim)
        let data = try JSONEncoder().encode(snap)
        let decoded = try JSONDecoder().decode(SaveSnapshot.self, from: data)
        let restored = try decoded.restore()

        XCTAssertEqual(LanguageSystem.courtLanguage(restored.world, tur), persian)
        XCTAssertEqual(restored.world.countries.courtLanguageTransitionMonths[tur.index], 24)
        XCTAssertEqual(restored.world.countries.courtLanguageChangedOn[tur.index], changeDate)
        XCTAssertEqual(LanguageSystem.cultureLanguage(restored.world, uzbekCul), chagatai)
    }
}
