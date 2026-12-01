import Testing
import Foundation
@testable import GezCore

@Suite("Historical Formables (Tier 1)")
struct HistoricalFormablesTests {
    let date = GameDate(year: 1500, month: 1, day: 1)

    static func give(_ provinces: [String], to country: CountryID, in world: inout World) throws {
        for name in provinces {
            let p = try #require(world.provinces.id(named: name), "Missing province \(name)")
            if let owner = world.provinces.owner[p.index], owner != country {
                world.transferProvince(p, to: country, from: owner)
            } else {
                world.provinces.owner[p.index] = country
            }
        }
    }

    @Test("All Tier 1 historical formables load with AI enabled and unique shields")
    func tier1Loaded() throws {
        let world = Scenario1453.makeWorld()
        let ids = [
            "SPA", "JPN", "QNG", "PLC", "YUA", "GLH", "BRM", "SIA", "NUS", "MLY", "VIE",
            "GBR", "NED", "GER", "PRU", "ITA", "TTS", "HEL", "SCA", "IRE",
            "KUR", "RUS", "ROM", "GEO_R", "PER", "MUG", "KZK", "TIB", "MAR_F",
        ]
        for id in ids {
            let f = try #require(world.rulingRules.formable(id), "Missing formable \(id)")
            #expect(f.ai, "\(id) should be AI-formable")
            #expect(f.shield == id)
        }
    }

    @Test("Papal States cannot form secular Italy, while Florence can")
    func italyExcludesPapacy() throws {
        var world = Scenario1453.makeWorld()
        let pap = try #require(world.countries.id(forTag: "PAP"))
        let flo = try #require(world.countries.id(forTag: "FLO"))

        #expect(FormableSystem.refusal(world, pap, "ITA", date: date) == .notEligible)
        #expect(FormableSystem.refusal(world, flo, "ITA", date: date) == .requirementsNotMet)

        try Self.give(["Milan", "Venice", "Florence", "Genoa", "Rome"], to: flo, in: &world)
        #expect(FormableSystem.form(&world, flo, "ITA", date: date) == nil)
        #expect(world.countries.name[flo.index] == "Italy")
        #expect(world.countries.shield[flo.index] == "ITA")
        #expect(world.countries.government[flo.index] == .monarchy)
    }

    @Test("Persia is open to both Sunni Aq Qoyunlu and Twelver Qara Qoyunlu, and AI forms Russia when eligible")
    func persiaAndRussia() throws {
        var world = Scenario1453.makeWorld()
        let akk = try #require(world.countries.id(forTag: "AKK"))
        let mos = try #require(world.countries.id(forTag: "MOS"))

        try Self.give(["Tabriz", "Isfahan", "Shiraz", "Qazvin"], to: akk, in: &world)
        #expect(FormableSystem.form(&world, akk, "PER", date: date) == nil)
        #expect(world.countries.name[akk.index] == "Persia")
        #expect(world.countries.shield[akk.index] == "PER")

        try Self.give(["Moscow", "Novgorod", "Vladimir", "Tver", "Ryazan", "Smolensk"], to: mos, in: &world)
        FormableSystem.runMonthly(&world, date: date, land: Array(repeating: true, count: world.countries.count))
        #expect(world.countries.name[mos.index] == "Russia")
        #expect(world.rulings.formedAs[mos.index] == "RUS")
    }
}
