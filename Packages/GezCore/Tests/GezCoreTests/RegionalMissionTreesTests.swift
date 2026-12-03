import Testing
import Foundation
@testable import GezCore

@Suite("RegionalMissionTrees")
struct RegionalMissionTreesTests {

    @Test("Every country in 1453 has a mission tree and key regional powers get their tailored regional tree")
    func everyCountryHasATree() throws {
        let world = Scenario1453.makeWorld()
        #expect(world.countries.count > 200)

        for c in world.countries.ids {
            let tree = MissionSystem.activeTree(for: c, in: world)
            #expect(tree != nil, "Country \(world.countries.tag[c.index]) (\(world.countries.name[c.index])) has no mission tree")
        }

        // Spot-check tailored regional assignments
        let expected: [(String, String)] = [
            ("FLO", "regional_italian"),
            ("MLO", "regional_italian"),
            ("BRA", "regional_german_hre"),
            ("SER", "regional_balkans"),
            ("BAH", "regional_indian_sultanate"),
            ("ORI", "regional_indian_kingdom"),
            ("MOR", "regional_maghreb"),
            ("ETH", "regional_east_south_africa"),
            ("POL", "regional_eastern_europe"),
            ("DAN", "regional_scandinavia_baltic"),
        ]
        for (tag, treeID) in expected {
            if let cid = world.countries.id(forTag: tag) {
                #expect(
                    MissionSystem.activeTree(for: cid, in: world)?.id == treeID,
                    "Expected \(tag) to get \(treeID), got \(MissionSystem.activeTree(for: cid, in: world)?.id ?? "nil")"
                )
            }
        }
    }

    @Test("Every mission across all 47 trees (major and regional) has valid structure and satisfiable conditions")
    func everyMissionAcrossAllTreesCompletable() throws {
        let world = Scenario1453.makeWorld()
        #expect(world.missionRules.trees.count >= 47)

        var regionCounts: [String: Int] = [:]
        for p in 0..<world.provinces.count {
            regionCounts[world.regionName(of: ProvinceID(p)), default: 0] += 1
        }

        var totalMissions = 0
        for tree in world.missionRules.trees {
            #expect(tree.columns.count == 5)
            #expect(!tree.missions.isEmpty)
            totalMissions += tree.missions.count

            var seenCells: Set<Int> = []
            for m in tree.missions {
                #expect(m.column >= 0 && m.column < 5)
                #expect(m.row >= 0)
                #expect(seenCells.insert(m.row * 10 + m.column).inserted)
                for req in m.requires {
                    #expect(tree.mission(key: req) != nil)
                }
                for c in m.conditions {
                    switch c.kind {
                    case "owns_region_count":
                        let reg = try #require(c.str)
                        let req = c.int ?? 1
                        #expect(req <= (regionCounts[reg] ?? 0), "Impossible region count in \(tree.id).\(m.key)")
                    case "has_building":
                        let bkey = try #require(c.str)
                        #expect(world.economy.buildingType(key: bkey) != nil)
                    default:
                        break
                    }
                }
            }
        }
        #expect(totalMissions >= 2300)
    }
}
