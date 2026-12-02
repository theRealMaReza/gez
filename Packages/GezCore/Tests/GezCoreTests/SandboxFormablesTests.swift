import Testing
import Foundation
@testable import GezCore

@Suite("Broad Sandbox Union Formables (Tier 3)")
struct SandboxFormablesTests {
    let date = GameDate(year: 1520, month: 1, day: 1)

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

    @Test("All Tier 3 broad sandbox union formables load with AI enabled and unique shields")
    func tier3Loaded() throws {
        let world = Scenario1453.makeWorld()
        let ids = [
            "ROM_E", "HRE_U", "CEL", "NSE", "AUH", "TRN",
            "ARB", "HND", "BHA", "WSA", "ZIM", "SWA",
        ]
        for id in ids {
            let f = try #require(world.rulingRules.formable(id), "Missing formable \(id)")
            #expect(f.ai, "\(id) should be AI-formable")
            #expect(f.shield == id)
        }
    }

    @Test("Denmark can form the North Sea Empire and Vijayanagara can form Bharat")
    func northSeaAndBharat() throws {
        var world = Scenario1453.makeWorld()
        let dan = try #require(world.countries.id(forTag: "DAN"))
        let fra = try #require(world.countries.id(forTag: "FRA"))
        let vij = try #require(world.countries.id(forTag: "VIJ"))

        #expect(FormableSystem.refusal(world, fra, "NSE", date: date) == .notEligible)
        #expect(FormableSystem.refusal(world, dan, "NSE", date: date) == .requirementsNotMet)

        try Self.give(["London", "Copenhagen", "Oslo", "York", "Bergen"], to: dan, in: &world)
        #expect(FormableSystem.form(&world, dan, "NSE", date: date) == nil)
        #expect(world.countries.name[dan.index] == "North Sea Empire")
        #expect(world.countries.shield[dan.index] == "NSE")

        try Self.give(["Delhi", "Vijayanagara", "Cuttack", "Kanchipuram", "Chittor", "Gaur"], to: vij, in: &world)
        FormableSystem.runMonthly(&world, date: date, land: Array(repeating: true, count: world.countries.count))
        #expect(world.countries.name[vij.index] == "Bharat")
        #expect(world.rulings.formedAs[vij.index] == "BHA")
    }
}
