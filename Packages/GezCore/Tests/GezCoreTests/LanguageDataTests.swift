import XCTest
@testable import GezCore

final class LanguageDataTests: XCTestCase {
    func testAllCulturesHaveValidGroupAndSpokenLanguage() {
        let world = Scenario1453.makeWorld()
        XCTAssertEqual(world.cultures.count, 277)
        XCTAssertEqual(world.cultures.families.count, 58)
        XCTAssertEqual(world.languages.count, 230)

        let spokenCount = (0..<world.languages.count).filter { world.languages.kind[$0] == .spoken }.count
        let prestigeCount = (0..<world.languages.count).filter { world.languages.kind[$0] == .prestige }.count
        XCTAssertEqual(spokenCount, 217)
        XCTAssertEqual(prestigeCount, 13)
        XCTAssertEqual(world.languages.families.count, 36)

        for i in 0..<world.cultures.count {
            let group = world.cultures.family[i]
            XCTAssertFalse(group.isEmpty, "culture \(world.cultures.key[i]) missing group")
            let lang = world.cultures.language[i]
            XCTAssertTrue(lang.index >= 0 && lang.index < world.languages.count,
                          "culture \(world.cultures.key[i]) has invalid language index")
            XCTAssertEqual(world.languages.kind[lang.index], .spoken,
                           "culture \(world.cultures.key[i]) should speak a spoken language")
        }
    }

    func testReclassifiedCultureGroups() throws {
        let world = Scenario1453.makeWorld()
        func groupOf(_ key: String) throws -> String {
            let cid = try XCTUnwrap(world.cultures.id(forKey: key), "missing culture \(key)")
            return world.cultures.family[cid.index]
        }

        for k in ["algerian", "moroccan", "tunisian", "libyan", "maltese", "andalusi"] {
            XCTAssertEqual(try groupOf(k), "maghrebi", k)
        }
        for k in ["turkish", "turkmen", "azeri"] {
            XCTAssertEqual(try groupOf(k), "oghuz", k)
        }
        for k in ["crimean_tatar", "volga_tatar", "nogai", "bashkir", "kumyk", "chuvash"] {
            XCTAssertEqual(try groupOf(k), "kipchak", k)
        }
        for k in ["uzbek", "chagatai", "moghul", "kyrgyz", "uyghur"] {
            XCTAssertEqual(try groupOf(k), "central_asian_turkic", k)
        }
        for k in ["siberian_tatar", "yakut"] {
            XCTAssertEqual(try groupOf(k), "siberian_turkic", k)
        }
        for k in ["russian", "novgorodian", "ruthenian", "belarusian"] {
            XCTAssertEqual(try groupOf(k), "east_slavic", k)
        }
        XCTAssertFalse(world.cultures.families.contains("turkic"), "old turkic family should be replaced")
    }

    func testCultureLanguageMappings() throws {
        let world = Scenario1453.makeWorld()
        func langOf(_ cultureKey: String) throws -> String {
            let cid = try XCTUnwrap(world.cultures.id(forKey: cultureKey))
            return world.languages.key[world.cultures.language[cid.index].index]
        }

        XCTAssertEqual(try langOf("castilian"), "castilian")
        XCTAssertEqual(try langOf("andalusian"), "castilian")
        XCTAssertEqual(try langOf("andalusi"), "maghrebi_arabic")
        XCTAssertEqual(try langOf("maltese"), "maltese")
        XCTAssertEqual(try langOf("turkish"), "turkish")
        XCTAssertEqual(try langOf("turkmen"), "turkish")
        XCTAssertEqual(try langOf("azeri"), "turkish")
        XCTAssertEqual(try langOf("uzbek"), "kipchak")
        XCTAssertEqual(try langOf("chagatai"), "chagatai")
    }
}
