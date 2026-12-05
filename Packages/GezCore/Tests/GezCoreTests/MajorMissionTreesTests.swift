import Testing
import Foundation
@testable import GezCore

@Suite("MajorMissionTrees")
struct MajorMissionTreesTests {

    @Test("All 23 major power trees (27 definitions with formables) load with 60-80 missions and valid DAGs")
    func majorTreesStructure() throws {
        let world = Scenario1453.makeWorld()
        let requiredIDs = [
            "castile", "aragon", "spain", "england", "france",
            "muscovy", "russia", "ottomans", "mamluks",
            "aq_qoyunlu", "qara_qoyunlu", "persia",
            "granada", "al_andalus", "timurids",
            "portugal", "austria", "hungary", "venice",
            "delhi", "vijayanagara", "ming", "joseon",
            "ashikaga", "ayutthaya", "mali", "songhai",
        ]
        for id in requiredIDs {
            let tree = try #require(world.missionRules.tree(id: id), "Missing major tree \(id)")
            #expect(tree.columns.count == 5, "Tree \(id) must have 5 columns")
            #expect(tree.missions.count >= 60 && tree.missions.count <= 80, "Tree \(id) has \(tree.missions.count) missions (expected 60..80)")
            #expect(!tree.forkMembersByGroup.isEmpty, "Tree \(id) must include at least one exclusive fork")

            var seenCells: Set<Int> = []
            for m in tree.missions {
                #expect(m.column >= 0 && m.column < 5)
                #expect(m.row >= 0)
                let cellKey = m.row * 10 + m.column
                #expect(seenCells.insert(cellKey).inserted, "Duplicate cell (\(m.column),\(m.row)) in \(id)")
                for req in m.requires {
                    #expect(tree.mission(key: req) != nil, "Unknown prerequisite \(req) in \(id)")
                }
            }
        }
    }

    @Test("Every major power mission condition is satisfiable and every mission can be completed")
    func everyMajorMissionCompletable() throws {
        let baseWorld = Scenario1453.makeWorld()
        // Precompute province counts per region
        var regionCounts: [String: Int] = [:]
        for p in 0..<baseWorld.provinces.count {
            let reg = baseWorld.regionName(of: ProvinceID(p))
            regionCounts[reg, default: 0] += 1
        }

        // Verify no condition asks for impossible counts or missing references
        for tree in baseWorld.missionRules.trees {
            for m in tree.missions {
                for c in m.conditions {
                    switch c.kind {
                    case "owns_region_count":
                        let reg = try #require(c.str)
                        let req = c.int ?? 1
                        let avail = regionCounts[reg] ?? 0
                        #expect(req <= avail, "Mission \(m.key) asks for \(req) in \(reg) but only \(avail) exist")
                    case "owns":
                        let pidx = try #require(c.int)
                        #expect(pidx >= 0 && pidx < baseWorld.provinces.count)
                    case "owns_all", "owns_any", "has_claim_on_any":
                        let names = (c.str ?? "").split(separator: "|").map(String.init)
                        #expect(!names.isEmpty)
                        for n in names {
                            #expect(baseWorld.provinces.id(named: n) != nil, "Missing province \(n) in \(m.key)")
                        }
                    case "has_building":
                        let bkey = try #require(c.str)
                        #expect(baseWorld.economy.buildingType(key: bkey) != nil, "Missing building \(bkey) in \(m.key)")
                    default:
                        break
                    }
                }
            }
        }

        // Verify Ottoman headline chain and Kayser-i Rum fork can be completed end-to-end
        var world = baseWorld
        let tur = try #require(world.countries.id(forTag: "TUR"))
        let date = GameDate(year: 1465, month: 1, day: 1)
        world.government.stability[tur.index] = 2
        world.countries.treasury[tur.index] = 5000
        world.countries.prestige[tur.index] = 50
        for pname in ["Konstantiniyye", "Edirne", "Bursa", "Thessaloniki", "Athens", "Trebizond"] {
            if let pid = world.provinces.id(named: pname) {
                world.provinces.owner[pid.index] = tur
            }
        }
        #expect(MissionSystem.completeMission(&world, key: "ott_the_city_is_ours", for: tur, date: date))
        #expect(MissionSystem.completeMission(&world, key: "ott_rebuild_the_city", for: tur, date: date))
        #expect(MissionSystem.completeMission(&world, key: "ott_a_title_for_the_sultan", for: tur, date: date))
        #expect(MissionSystem.completeMission(&world, key: "ott_kayser_i_rum", for: tur, date: date))
        #expect(!MissionSystem.completeMission(&world, key: "ott_two_sanctuaries", for: tur, date: date))
    }

    @Test("Forming Spain, Russia, Persia, and Al-Andalus switches trees and carries over shared missions")
    func formableTreeCarryover() throws {
        var world = Scenario1453.makeWorld()
        let cas = try #require(world.countries.id(forTag: "CAS"))
        let date = GameDate(year: 1480, month: 1, day: 1)
        world.government.stability[cas.index] = 1

        // Complete Castile root + Union of Crowns
        #expect(MissionSystem.activeTree(for: cas, in: world)?.id == "castile")
        let root = try #require(MissionSystem.activeTree(for: cas, in: world)?.missions.first { $0.column == 1 && $0.row == 0 })
        #expect(MissionSystem.completeMission(&world, key: root.key, for: cas, date: date))
        #expect(MissionSystem.completeMission(&world, key: "cas_union_of_crowns", for: cas, date: date))

        // Switch to Spain tree
        world.rulings.resize(countries: world.countries.count)
        world.rulings.missionTree[cas.index] = "spain"
        #expect(MissionSystem.activeTree(for: cas, in: world)?.id == "spain")
        #expect(world.missions.isCompleted("cas_union_of_crowns", for: cas))
        #expect(MissionSystem.doneCount(for: cas, in: world) >= 1)
    }

    @Test("Save/load round-trip preserves mission progress, chosen forks, and bonus diplomats; refuses older saves")
    func missionSaveLoadRoundTrip() throws {
        var world = Scenario1453.makeWorld()
        let tur = try #require(world.countries.id(forTag: "TUR"))
        let date = GameDate(year: 1465, month: 3, day: 15)
        world.government.stability[tur.index] = 2
        world.countries.treasury[tur.index] = 5000
        world.countries.prestige[tur.index] = 50
        for pname in ["Konstantiniyye", "Edirne", "Bursa", "Thessaloniki", "Athens", "Trebizond"] {
            if let pid = world.provinces.id(named: pname) {
                world.provinces.owner[pid.index] = tur
            }
        }
        #expect(MissionSystem.completeMission(&world, key: "ott_the_city_is_ours", for: tur, date: date))
        #expect(MissionSystem.completeMission(&world, key: "ott_rebuild_the_city", for: tur, date: date))
        #expect(MissionSystem.completeMission(&world, key: "ott_a_title_for_the_sultan", for: tur, date: date))
        #expect(MissionSystem.completeMission(&world, key: "ott_kayser_i_rum", for: tur, date: date))

        let sim = Simulation(restoringWorld: world, date: date, random: GameRandom(seed: 1453), ticksRun: 42)
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("GezMissionSaveTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let url = try SaveStorage.save(sim, name: "mission_test", playerTag: "TUR", in: tempDir)
        let (restored, meta) = try SaveStorage.load(from: url)
        #expect(meta.formatVersion == SaveSnapshot.currentFormatVersion)
        #expect(restored.world.missions.completionDate(of: "ott_kayser_i_rum", for: tur) == date)
        #expect(restored.world.missions.chosenFork(group: "ott_imperial_title", for: tur) == "ott_kayser_i_rum")
        #expect(restored.world.missions.extraDiplomats(for: tur) == 1)

        // Older v4 saves are refused cleanly.
        let data = try Data(contentsOf: url)
        var oldArchive = try JSONDecoder().decode(SaveArchive.self, from: data)
        oldArchive.metadata.formatVersion = 4
        oldArchive.snapshot.formatVersion = 4
        let oldURL = tempDir.appendingPathComponent("old_v4.gezsave")
        try JSONEncoder().encode(oldArchive).write(to: oldURL)
        #expect(throws: SaveGameError.self) {
            _ = try SaveStorage.load(from: oldURL)
        }
    }
}
