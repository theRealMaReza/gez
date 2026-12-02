import Testing
import Foundation
@testable import GezCore

@Suite("Plausible Alt-History Formables (Tier 2)")
struct AltHistoryFormablesTests {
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

    @Test("All Tier 2 plausible alt-history formables load with AI enabled and unique shields")
    func tier2Loaded() throws {
        let world = Scenario1453.makeWorld()
        let ids = [
            "ANG", "LOT", "WLS_F", "RUT", "BYZ", "LAT", "ILY", "ARM_F",
            "RUM", "TIM_R", "AYY", "ADU", "MGB", "DEC", "RJP_F", "NUB", "AXM",
        ]
        for id in ids {
            let f = try #require(world.rulingRules.formable(id), "Missing formable \(id)")
            #expect(f.ai, "\(id) should be AI-formable")
            #expect(f.shield == id)
        }
    }

    @Test("Morea can restore Byzantium while Venice cannot; Burgundy can form Lotharingia")
    func byzantiumAndLotharingia() throws {
        var world = Scenario1453.makeWorld()
        let moe = try #require(world.countries.id(forTag: "MOE"))
        let ven = try #require(world.countries.id(forTag: "VEN"))
        let bur = try #require(world.countries.id(forTag: "BUR"))

        #expect(FormableSystem.refusal(world, ven, "BYZ", date: date) == .notEligible)
        #expect(FormableSystem.refusal(world, moe, "BYZ", date: date) == .requirementsNotMet)

        try Self.give(["Konstantiniyye", "Edirne", "Thessaloniki", "Mystras"], to: moe, in: &world)
        #expect(FormableSystem.form(&world, moe, "BYZ", date: date) == nil)
        #expect(world.countries.name[moe.index] == "Byzantine Empire")
        #expect(world.countries.shield[moe.index] == "BYZ")

        try Self.give(["Dijon", "Brussels", "Antwerp", "Nancy", "Metz", "Besancon"], to: bur, in: &world)
        FormableSystem.runMonthly(&world, date: date, land: Array(repeating: true, count: world.countries.count))
        #expect(world.countries.name[bur.index] == "Lotharingia")
        #expect(world.rulings.formedAs[bur.index] == "LOT")
    }
}
