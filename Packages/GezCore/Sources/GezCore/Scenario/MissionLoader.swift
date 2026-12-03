import Foundation

/// Loads compiled mission trees from `Resources/missions1453.json` into `world.missionRules` (Phase 21).
public enum MissionLoader {
    public static func loadBundled(into world: inout World) throws {
        world.missions.resize(countries: world.countries.count)
        guard let url = GezResources.url(forResource: "missions1453", withExtension: "json") else {
            world.missionRules = MissionRules()
            return
        }
        let data = try Data(contentsOf: url)
        try load(from: data, into: &world)
    }

    public static func load(from data: Data, into world: inout World) throws {
        let file = try JSONDecoder().decode(MissionsFile.self, from: data)
        var trees: [MissionTreeDef] = []
        trees.reserveCapacity(file.trees.count)
        for t in file.trees {
            let filter: MissionRegionalFilter? = t.regionalFilter.map {
                MissionRegionalFilter(
                    regions: $0.regions ?? [],
                    cultureFamilies: $0.cultureFamilies ?? [],
                    religions: $0.religions ?? [],
                    religionFamilies: $0.religionFamilies ?? [],
                    governments: $0.governments ?? [],
                    priority: $0.priority ?? 0,
                    fallback: $0.fallback ?? false
                )
            }
            let missions: [MissionDef] = t.missions.map { m in
                MissionDef(
                    key: m.key,
                    name: m.name,
                    description: m.description,
                    column: m.column,
                    row: m.row,
                    picture: m.picture ?? "",
                    requires: m.requires ?? [],
                    forkGroup: m.forkGroup,
                    forkLabel: m.forkLabel,
                    aiHistoricalBranch: m.aiHistoricalBranch ?? true,
                    dateFrom: m.dateFrom.flatMap(parseDate),
                    dateTo: m.dateTo.flatMap(parseDate),
                    conditions: m.conditions ?? [],
                    effects: m.effects ?? []
                )
            }
            trees.append(MissionTreeDef(
                id: t.id,
                name: t.name,
                columns: t.columns,
                tags: t.tags ?? [],
                formableKey: t.formableKey,
                regionalFilter: filter,
                missions: missions
            ))
        }
        world.missionRules.setTrees(trees)
        world.missions.resize(countries: world.countries.count)
    }

    private static func parseDate(_ raw: String) -> GameDate? {
        let parts = raw.split(separator: "-")
        guard parts.count == 3,
              let y = Int(parts[0]),
              let m = Int(parts[1]),
              let d = Int(parts[2]) else {
            return nil
        }
        return GameDate(year: y, month: m, day: d)
    }

    // MARK: - JSON Schema

    private struct MissionsFile: Decodable {
        let trees: [TreeEntry]
    }

    private struct RegionalFilterEntry: Decodable {
        let regions: [String]?
        let cultureFamilies: [String]?
        let religions: [String]?
        let religionFamilies: [String]?
        let governments: [String]?
        let priority: Int?
        let fallback: Bool?
    }

    private struct TreeEntry: Decodable {
        let id: String
        let name: String
        let columns: [String]
        let tags: [String]?
        let formableKey: String?
        let regionalFilter: RegionalFilterEntry?
        let missions: [MissionEntry]
    }

    private struct MissionEntry: Decodable {
        let key: String
        let name: String
        let description: String
        let column: Int
        let row: Int
        let picture: String?
        let requires: [String]?
        let forkGroup: String?
        let forkLabel: String?
        let aiHistoricalBranch: Bool?
        let dateFrom: String?
        let dateTo: String?
        let conditions: [EventCondition]?
        let effects: [EventEffect]?
    }
}
