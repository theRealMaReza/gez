import Foundation

// Phase 27 part 2: Identity & heraldry catalog, curated historical colour palette,
// JSON helpers for bridge/file exchange, and player-folder storage path.

/// Named heraldic / map colour swatch for the Custom Nation Designer.
public struct CustomColorSwatch: Equatable, Sendable, Codable {
    public var key: String
    public var name: String
    public var rgb: RGB

    public init(key: String, name: String, rgb: RGB) {
        self.key = key
        self.name = name
        self.rgb = rgb
    }
}

/// Complete catalog of selectable options for the Custom Nation Designer,
/// derived directly from the live 1453 `World` so nothing is hard-coded out of sync.
public struct CustomNationCatalog: Sendable, Codable {
    public struct CultureEntry: Equatable, Sendable, Codable {
        public var key: String
        public var name: String
        public var family: String
        public var languageKey: String
    }

    public struct LanguageEntry: Equatable, Sendable, Codable {
        public var key: String
        public var name: String
        public var family: String
        public var kind: String
    }

    public struct TraitEntry: Equatable, Sendable, Codable {
        public var key: String
        public var name: String
        public var cost: Int
        public var skills: [Int]
    }

    public struct MissionTreeEntry: Equatable, Sendable, Codable {
        public var id: String
        public var name: String
        public var missionCount: Int
    }

    public struct EnumEntry: Equatable, Sendable, Codable {
        public var key: String
        public var name: String
    }

    public var religions: [EnumEntry]
    public var cultures: [CultureEntry]
    public var cultureFamilies: [String]
    public var languages: [LanguageEntry]
    public var governments: [EnumEntry]
    public var ranks: [EnumEntry]
    public var traits: [TraitEntry]
    public var missionTrees: [MissionTreeEntry]
    public var flagShapes: [EnumEntry]
    public var flagPatterns: [EnumEntry]
    public var flagCharges: [EnumEntry]
    public var budgetPresets: [EnumEntry]
    public var palette: [CustomColorSwatch]

    /// Curated historical tinctures, metals, and map colours matching Gez's heraldry.
    public static let defaultPalette: [CustomColorSwatch] = [
        CustomColorSwatch(key: "crimson", name: "Crimson", rgb: RGB(156, 30, 36)),
        CustomColorSwatch(key: "vermilion", name: "Vermilion", rgb: RGB(196, 62, 42)),
        CustomColorSwatch(key: "royal_blue", name: "Royal Blue", rgb: RGB(28, 56, 112)),
        CustomColorSwatch(key: "azure", name: "Azure", rgb: RGB(48, 108, 168)),
        CustomColorSwatch(key: "emerald", name: "Emerald", rgb: RGB(32, 108, 62)),
        CustomColorSwatch(key: "forest", name: "Forest Green", rgb: RGB(44, 82, 46)),
        CustomColorSwatch(key: "imperial_purple", name: "Imperial Purple", rgb: RGB(108, 34, 92)),
        CustomColorSwatch(key: "ochre_gold", name: "Heraldic Gold", rgb: RGB(217, 169, 59)),
        CustomColorSwatch(key: "amber", name: "Amber", rgb: RGB(204, 128, 36)),
        CustomColorSwatch(key: "silver", name: "Silver / Parchment", rgb: RGB(239, 232, 214)),
        CustomColorSwatch(key: "sable", name: "Sable / Ink", rgb: RGB(34, 28, 24)),
        CustomColorSwatch(key: "iron", name: "Iron Grey", rgb: RGB(96, 100, 108)),
        CustomColorSwatch(key: "teal", name: "Turquoise", rgb: RGB(36, 128, 132)),
        CustomColorSwatch(key: "burgundy", name: "Burgundy", rgb: RGB(112, 24, 44)),
        CustomColorSwatch(key: "sand", name: "Desert Ochre", rgb: RGB(196, 168, 114)),
        CustomColorSwatch(key: "rose", name: "Rose", rgb: RGB(182, 86, 106)),
    ]

    public static func build(from world: World) -> CustomNationCatalog {
        let religions = Religion.allCases.map {
            EnumEntry(key: $0.rawValue, name: $0.displayName)
        }
        var cultures: [CultureEntry] = []
        cultures.reserveCapacity(world.cultures.count)
        for i in 0..<world.cultures.count {
            let langID = world.cultures.language[i]
            let langKey = (langID.index >= 0 && langID.index < world.languages.count)
                ? world.languages.key[langID.index]
                : ""
            cultures.append(CultureEntry(
                key: world.cultures.key[i],
                name: world.cultures.name[i],
                family: world.cultures.family[i],
                languageKey: langKey
            ))
        }
        var languages: [LanguageEntry] = []
        languages.reserveCapacity(world.languages.count)
        for i in 0..<world.languages.count {
            languages.append(LanguageEntry(
                key: world.languages.key[i],
                name: world.languages.name[i],
                family: world.languages.family[i],
                kind: world.languages.kind[i].rawValue
            ))
        }
        let governments = GovernmentType.allCases.map {
            EnumEntry(key: $0.rawValue, name: $0.displayName)
        }
        let ranks = GovernmentRank.allCases.map {
            EnumEntry(key: $0.rawValue, name: $0.displayName)
        }
        var traits: [TraitEntry] = []
        traits.reserveCapacity(world.people.traits.count)
        for i in 0..<world.people.traits.count {
            let key = world.people.traits.key[i]
            traits.append(TraitEntry(
                key: key,
                name: world.people.traits.name[i],
                cost: CustomNationBudget.traitCost(key: key, in: world.people.traits),
                skills: world.people.traits.skills[i]
            ))
        }
        // Only regional trees from data/missions/90_regional_trees.txt (plus any fallback tree).
        let missionTrees: [MissionTreeEntry] = world.missionRules.trees
            .filter { $0.regionalFilter != nil }
            .map { MissionTreeEntry(id: $0.id, name: $0.name, missionCount: $0.missions.count) }

        return CustomNationCatalog(
            religions: religions,
            cultures: cultures,
            cultureFamilies: world.cultures.families,
            languages: languages,
            governments: governments,
            ranks: ranks,
            traits: traits,
            missionTrees: missionTrees,
            flagShapes: CustomFlagShape.allCases.map { EnumEntry(key: $0.rawValue, name: $0.displayName) },
            flagPatterns: CustomFlagPattern.allCases.map { EnumEntry(key: $0.rawValue, name: $0.displayName) },
            flagCharges: CustomFlagCharge.allCases.map { EnumEntry(key: $0.rawValue, name: $0.displayName) },
            budgetPresets: CustomBudgetPreset.allCases.map { EnumEntry(key: $0.rawValue, name: $0.displayName) },
            palette: defaultPalette
        )
    }
}

public extension CustomNationStore {
    /// Player's own reusable custom-nation designs folder (separate from game saves).
    static func defaultDirectory() throws -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = base.appendingPathComponent("Gez", isDirectory: true)
            .appendingPathComponent("CustomNations", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }
}

public extension CustomNationDesign {
    func toJSONString() throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(self)
        return String(data: data, encoding: .utf8) ?? "{}"
    }

    static func fromJSONString(_ json: String) throws -> CustomNationDesign {
        guard let data = json.data(using: .utf8) else {
            throw CustomNationValidationError.emptyName
        }
        return try JSONDecoder().decode(CustomNationDesign.self, from: data)
    }
}

public extension CustomFlagDesign {
    func toJSONString() -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(self),
              let str = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return str
    }
}
