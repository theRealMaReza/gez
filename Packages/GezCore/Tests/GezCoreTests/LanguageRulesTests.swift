import XCTest
@testable import GezCore

final class LanguageRulesTests: XCTestCase {
    func testSatisfactionAssimilationTaxManpowerAndSeparatistRules() throws {
        var world = Scenario1453.makeWorld()
        let tur = try XCTUnwrap(world.countries.id(forTag: "TUR"))
        let turkish = try XCTUnwrap(world.cultures.id(forKey: "turkish"))
        let azeri = try XCTUnwrap(world.cultures.id(forKey: "azeri"))
        let uzbek = try XCTUnwrap(world.cultures.id(forKey: "uzbek"))     // central_asian_turkic, speaks kipchak (same turkic language family)
        let greek = try XCTUnwrap(world.cultures.id(forKey: "greek"))     // hellenic, unrelated language
        let arabicLang = try XCTUnwrap(world.languages.id(forKey: "arabic"))
        let egyptian = try XCTUnwrap(world.cultures.id(forKey: "egyptian")) // arab group, speaks arabic

        // Primary language is Turkish (spoken by turkish, azeri, turkmen).
        XCTAssertEqual(LanguageSystem.primaryLanguage(world, tur), world.cultures.language[turkish.index])
        XCTAssertTrue(LanguageSystem.isYourLanguage(world, country: tur, language: LanguageSystem.cultureLanguage(world, azeri)))
        XCTAssertEqual(LanguageSystem.satisfactionOffset(world, country: tur, culture: azeri), 0.02, accuracy: 1e-9)
        XCTAssertEqual(LanguageSystem.assimilationMultiplier(world, country: tur, culture: azeri), 1.5, accuracy: 1e-9)
        XCTAssertEqual(LanguageSystem.separatistStrengthMultiplier(world, country: tur, culture: azeri), 0.75, accuracy: 1e-9)

        // Same language family (uzbek speaks kipchak, both turkic family), different culture group:
        XCTAssertEqual(LanguageSystem.relation(world, country: tur, language: LanguageSystem.cultureLanguage(world, uzbek)), .sameFamily)
        XCTAssertEqual(LanguageSystem.satisfactionOffset(world, country: tur, culture: uzbek), 0.0, accuracy: 1e-9)
        XCTAssertEqual(LanguageSystem.assimilationMultiplier(world, country: tur, culture: uzbek), 1.0, accuracy: 1e-9)
        XCTAssertEqual(LanguageSystem.separatistStrengthMultiplier(world, country: tur, culture: uzbek), 1.0, accuracy: 1e-9)

        // Unrelated language (greek):
        XCTAssertEqual(LanguageSystem.relation(world, country: tur, language: LanguageSystem.cultureLanguage(world, greek)), .unrelated)
        XCTAssertEqual(LanguageSystem.satisfactionOffset(world, country: tur, culture: greek), -0.02, accuracy: 1e-9)
        XCTAssertEqual(LanguageSystem.assimilationMultiplier(world, country: tur, culture: greek), 0.6, accuracy: 1e-9)
        XCTAssertEqual(LanguageSystem.separatistStrengthMultiplier(world, country: tur, culture: greek), 1.0, accuracy: 1e-9)

        // Foreign culture (egyptian) before adopting spoken Arabic court language:
        XCTAssertEqual(CultureSystem.taxMultiplier(world, country: tur, culture: egyptian), CultureModel.taxForeign, accuracy: 1e-9)
        XCTAssertEqual(CultureSystem.manpowerMultiplier(world, country: tur, culture: egyptian), CultureModel.manpowerForeign, accuracy: 1e-9)

        // Adopt spoken Arabic as active court language -> egyptian pops now speak one of TUR's languages!
        world.countries.courtLanguage[tur.index] = arabicLang
        world.countries.courtLanguageTransitionMonths[tur.index] = 0
        XCTAssertTrue(LanguageSystem.isYourLanguage(world, country: tur, language: arabicLang))
        XCTAssertEqual(CultureSystem.taxMultiplier(world, country: tur, culture: egyptian), CultureModel.taxSameFamily, accuracy: 1e-9)
        XCTAssertEqual(CultureSystem.manpowerMultiplier(world, country: tur, culture: egyptian), CultureModel.manpowerSameFamily, accuracy: 1e-9)
        XCTAssertEqual(LanguageSystem.satisfactionOffset(world, country: tur, culture: egyptian), 0.02, accuracy: 1e-9)
        XCTAssertEqual(LanguageSystem.separatistStrengthMultiplier(world, country: tur, culture: egyptian), 0.75, accuracy: 1e-9)

        // CultureStanding cache agrees with direct queries:
        let standing = CultureStanding(world, only: tur)
        XCTAssertEqual(standing.tax(world, tur, egyptian), CultureModel.taxSameFamily, accuracy: 1e-9)
        XCTAssertEqual(standing.manpower(world, tur, egyptian), CultureModel.manpowerSameFamily, accuracy: 1e-9)
        XCTAssertEqual(standing.languageMood(world, tur, egyptian), 0.02, accuracy: 1e-9)
        XCTAssertEqual(standing.languageMood(world, tur, uzbek), 0.0, accuracy: 1e-9)
        XCTAssertEqual(standing.languageMood(world, tur, greek), -0.02, accuracy: 1e-9)
    }

    func testCourtLanguageOpinionMarriageAndPrestigeBonuses() throws {
        var world = Scenario1453.makeWorld()
        let pol = try XCTUnwrap(world.countries.id(forTag: "POL"))
        let hun = try XCTUnwrap(world.countries.id(forTag: "HUN"))
        let fra = try XCTUnwrap(world.countries.id(forTag: "FRA"))
        let latin = try XCTUnwrap(world.languages.id(forKey: "latin"))
        let french = try XCTUnwrap(world.languages.id(forKey: "french"))
        let turkish = try XCTUnwrap(world.languages.id(forKey: "turkish"))

        // Two Latin courts (prestige language): +10 opinion, +10 marriage acceptance.
        world.countries.courtLanguage[pol.index] = latin
        world.countries.courtLanguage[hun.index] = latin
        world.countries.courtLanguage[fra.index] = french
        world.countries.courtLanguageTransitionMonths[pol.index] = 0
        world.countries.courtLanguageTransitionMonths[hun.index] = 0
        world.countries.courtLanguageTransitionMonths[fra.index] = 0

        let sameBonus = try XCTUnwrap(LanguageSystem.courtLanguageOpinionBonus(world, observer: pol, target: hun))
        XCTAssertEqual(sameBonus.value, 10)
        XCTAssertEqual(LanguageSystem.courtLanguageMarriageBonus(world, pol, hun), 10)

        // Latin (romance) and French (romance): same language family -> +5 opinion, 0 marriage bonus.
        let famBonus = try XCTUnwrap(LanguageSystem.courtLanguageOpinionBonus(world, observer: pol, target: fra))
        XCTAssertEqual(famBonus.value, 5)
        XCTAssertEqual(LanguageSystem.courtLanguageMarriageBonus(world, pol, fra), 0)

        // Unrelated court languages: nil opinion bonus.
        world.countries.courtLanguage[fra.index] = turkish
        XCTAssertNil(LanguageSystem.courtLanguageOpinionBonus(world, observer: pol, target: fra))

        // Prestige court language gives prestige and clergy loyalty, NOT rule over speakers:
        XCTAssertTrue(LanguageSystem.hasPrestigeCourtLanguage(world, pol))
        let clergyID = try XCTUnwrap(world.government.rules.estates.firstIndex(where: { $0.key == "clergy" }).map(EstateID.init))
        let loyaltyWithPrestige = GovernmentSystem.loyaltyTarget(world, pol, clergyID)
        // Put POL in transition: all court-language bonuses pause.
        world.countries.courtLanguageTransitionMonths[pol.index] = 12
        XCTAssertFalse(LanguageSystem.hasPrestigeCourtLanguage(world, pol))
        XCTAssertNil(LanguageSystem.courtLanguageOpinionBonus(world, observer: pol, target: hun))
        XCTAssertEqual(LanguageSystem.courtLanguageMarriageBonus(world, pol, hun), 0)
        let loyaltyInTransition = GovernmentSystem.loyaltyTarget(world, pol, clergyID)
        XCTAssertEqual(loyaltyWithPrestige - loyaltyInTransition, LanguageModel.prestigeCourtClergyLoyalty, accuracy: 0.01)
    }
}
