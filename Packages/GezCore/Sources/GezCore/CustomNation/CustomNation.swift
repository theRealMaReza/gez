import Foundation

// Phase 27: Custom nations — pure-Swift data models, point budget calculator,
// validation, and reusable player-folder design storage.

/// Point budget preset selectable in Custom Nation Designer settings.
/// Only nations within the standard 200-point cap (and not Infinite/sandbox)
/// are marked achievement-eligible for Phase 28.
public enum CustomBudgetPreset: String, CaseIterable, Sendable, Codable {
    case standard  // 200 pts (achievement-eligible cap)
    case generous  // 400 pts
    case grand     // 600 pts
    case imperial  // 800 pts
    case infinite  // Sandbox: unlimited points & unlimited provinces

    public var displayName: String {
        switch self {
        case .standard: return "Standard (200 pts)"
        case .generous: return "Generous (400 pts)"
        case .grand: return "Grand (600 pts)"
        case .imperial: return "Imperial (800 pts)"
        case .infinite: return "Infinite (Sandbox)"
        }
    }

    public var maxPoints: Int? {
        switch self {
        case .standard: return 200
        case .generous: return 400
        case .grand: return 600
        case .imperial: return 800
        case .infinite: return nil
        }
    }

    /// Maximum provinces allowed under this preset (25 in budgeted modes, unlimited in sandbox).
    public var maxProvinces: Int? {
        self == .infinite ? nil : CustomNationBudget.standardProvinceLimit
    }

    public var isSandbox: Bool {
        self == .infinite
    }
}

/// Shield or banner silhouette (mirrors `tools/heraldry/design_arms.py`).
public enum CustomFlagShape: String, CaseIterable, Sendable, Codable {
    case shield
    case banner
    case swallow
    case pennant
    case square

    public var displayName: String {
        switch self {
        case .shield: return "Heater Shield"
        case .banner: return "Banner"
        case .swallow: return "Swallowtail"
        case .pennant: return "Pennant"
        case .square: return "Square Crest"
        }
    }
}

/// Field division / background pattern for a custom flag or shield.
public enum CustomFlagPattern: String, CaseIterable, Sendable, Codable {
    case solid
    case verticalSplit
    case horizontalSplit
    case quarters
    case diagonal
    case diagonalReverse
    case chevron
    case cross
    case saltire
    case border
    case horizontalStripes
    case verticalStripes

    public var displayName: String {
        switch self {
        case .solid: return "Solid"
        case .verticalSplit: return "Vertical Split"
        case .horizontalSplit: return "Horizontal Split"
        case .quarters: return "Quartered"
        case .diagonal: return "Diagonal Bend"
        case .diagonalReverse: return "Reverse Bend"
        case .chevron: return "Chevron"
        case .cross: return "Cross Field"
        case .saltire: return "Saltire"
        case .border: return "Bordered"
        case .horizontalStripes: return "Horizontal Stripes"
        case .verticalStripes: return "Vertical Stripes"
        }
    }
}

/// Heraldic emblem (charge) placed on top of the flag/shield pattern.
public enum CustomFlagCharge: String, CaseIterable, Sendable, Codable {
    case none
    case crescent
    case star
    case crescentStar
    case sun
    case crossPlain
    case crossPatriarchal
    case crossMaltese
    case eagle
    case lion
    case crown
    case sword
    case zulfiqar
    case lotus
    case wheel
    case parasol
    case tamga
    case mon

    public var displayName: String {
        switch self {
        case .none: return "None"
        case .crescent: return "Crescent"
        case .star: return "Star"
        case .crescentStar: return "Crescent & Star"
        case .sun: return "Radiant Sun"
        case .crossPlain: return "Plain Cross"
        case .crossPatriarchal: return "Patriarchal Cross"
        case .crossMaltese: return "Maltese Cross"
        case .eagle: return "Eagle"
        case .lion: return "Lion"
        case .crown: return "Crown"
        case .sword: return "Sword"
        case .zulfiqar: return "Zulfiqar"
        case .lotus: return "Lotus"
        case .wheel: return "Dharma Wheel"
        case .parasol: return "Royal Parasol"
        case .tamga: return "Steppe Tamga"
        case .mon: return "Round Mon"
        }
    }
}

/// Pure-data heraldic flag/shield specification that travels in `GameSetup` and saves.
public struct CustomFlagDesign: Equatable, Sendable, Codable {
    public var shape: CustomFlagShape
    public var pattern: CustomFlagPattern
    public var charge: CustomFlagCharge
    public var primaryColor: RGB
    public var secondaryColor: RGB
    public var chargeColor: RGB

    public init(
        shape: CustomFlagShape = .shield,
        pattern: CustomFlagPattern = .verticalSplit,
        charge: CustomFlagCharge = .star,
        primaryColor: RGB = RGB(140, 32, 36),
        secondaryColor: RGB = RGB(28, 52, 92),
        chargeColor: RGB = RGB(217, 169, 59)
    ) {
        self.shape = shape
        self.pattern = pattern
        self.charge = charge
        self.primaryColor = primaryColor
        self.secondaryColor = secondaryColor
        self.chargeColor = chargeColor
    }
}

/// Ruler or heir specification inside a custom nation design.
public struct CustomCharacterDesign: Equatable, Sendable, Codable {
    public var name: String
    public var dynasty: String
    public var isFemale: Bool
    public var age: Int
    /// Skills in `Skill.allCases` order: diplomacy, martial, stewardship, intrigue, learning (1...20).
    public var diplomacy: Int
    public var martial: Int
    public var stewardship: Int
    public var intrigue: Int
    public var learning: Int
    /// Trait keys from `world.people.traits` (up to 3).
    public var traitKeys: [String]
    /// Phase 29 diploid genes (36 maternal + 36 paternal bytes). When empty,
    /// generated deterministically from the nation's culture family using `geneSeed`.
    public var maternalGenes: [UInt8]
    public var paternalGenes: [UInt8]
    /// Deterministic seed used for culture-matched gene generation and "roll again".
    public var geneSeed: UInt64

    public init(
        name: String = "Alexios",
        dynasty: String = "Komnenos",
        isFemale: Bool = false,
        age: Int = 28,
        diplomacy: Int = 5,
        martial: Int = 5,
        stewardship: Int = 5,
        intrigue: Int = 5,
        learning: Int = 5,
        traitKeys: [String] = [],
        maternalGenes: [UInt8] = [],
        paternalGenes: [UInt8] = [],
        geneSeed: UInt64 = 1453
    ) {
        self.name = name
        self.dynasty = dynasty
        self.isFemale = isFemale
        self.age = age
        self.diplomacy = diplomacy
        self.martial = martial
        self.stewardship = stewardship
        self.intrigue = intrigue
        self.learning = learning
        self.traitKeys = traitKeys
        self.maternalGenes = maternalGenes
        self.paternalGenes = paternalGenes
        self.geneSeed = geneSeed
    }

    public var skillArray: [Int] {
        [
            Self.clampSkill(diplomacy),
            Self.clampSkill(martial),
            Self.clampSkill(stewardship),
            Self.clampSkill(intrigue),
            Self.clampSkill(learning),
        ]
    }

    public var hasExplicitGenes: Bool {
        maternalGenes.count == GeneIndex.count && paternalGenes.count == GeneIndex.count
    }

    public static func clampSkill(_ v: Int) -> Int {
        max(1, min(20, v))
    }

    /// Deterministically resolves the 36 maternal and 36 paternal alleles for this character.
    public func resolvedGenes(cultureFamily: String) -> (maternal: [UInt8], paternal: [UInt8]) {
        if hasExplicitGenes {
            return (maternalGenes, paternalGenes)
        }
        var rng = GameRandom(seed: geneSeed == 0 ? 1453 : geneSeed)
        return CharacterGeneTable.generateRegional(cultureFamily: cultureFamily, random: &rng)
    }

    /// Produces a fresh deterministic gene pair for the "Roll again" button via `GameRandom`.
    public mutating func rollGenes(cultureFamily: String, random: inout GameRandom) {
        let nextSeed = random.next()
        self.geneSeed = nextSeed == 0 ? 1 : nextSeed
        let pair = CharacterGeneTable.generateRegional(cultureFamily: cultureFamily, random: &random)
        self.maternalGenes = pair.maternal
        self.paternalGenes = pair.paternal
    }
}

/// Complete, self-contained specification of a custom nation.
/// Travels inside `GameSetup` (multiplayer lobby), saves (v11), and `.geznation` files.
public struct CustomNationDesign: Equatable, Sendable, Codable {
    public var tag: String
    public var name: String
    public var adjective: String
    public var mapColor: RGB
    public var flag: CustomFlagDesign
    public var religion: Religion
    public var cultureKey: String
    /// Empty string uses the primary culture's spoken language.
    public var courtLanguageKey: String
    public var government: GovernmentType
    public var rank: GovernmentRank
    public var ruler: CustomCharacterDesign
    /// Ignored for republics and theocracies.
    public var heir: CustomCharacterDesign?
    /// Starting technology levels (0 = use regional average).
    public var adminTech: Int
    public var dipTech: Int
    public var milTech: Int
    /// Mission tree ID from `data/missions/90_regional_trees.txt`, or empty for automatic regional match.
    public var missionTreeID: String
    /// Indices into `world.provinces` claimed by this custom nation.
    public var provinceIndices: [Int]
    /// Capital province index (must be contained in `provinceIndices`).
    public var capitalProvinceIndex: Int
    /// Selected budget preset (200 / 400 / 600 / 800 / Infinite).
    public var budgetPreset: CustomBudgetPreset

    public init(
        tag: String = "C01",
        name: String = "New Realm",
        adjective: String = "New",
        mapColor: RGB = RGB(165, 52, 58),
        flag: CustomFlagDesign = CustomFlagDesign(),
        religion: Religion = .catholic,
        cultureKey: String = "greek",
        courtLanguageKey: String = "",
        government: GovernmentType = .monarchy,
        rank: GovernmentRank = .duchy,
        ruler: CustomCharacterDesign = CustomCharacterDesign(),
        heir: CustomCharacterDesign? = CustomCharacterDesign(name: "Ioannes", dynasty: "Komnenos", age: 12),
        adminTech: Int = 0,
        dipTech: Int = 0,
        milTech: Int = 0,
        missionTreeID: String = "",
        provinceIndices: [Int] = [],
        capitalProvinceIndex: Int = -1,
        budgetPreset: CustomBudgetPreset = .standard
    ) {
        self.tag = tag
        self.name = name
        self.adjective = adjective
        self.mapColor = mapColor
        self.flag = flag
        self.religion = religion
        self.cultureKey = cultureKey
        self.courtLanguageKey = courtLanguageKey
        self.government = government
        self.rank = rank
        self.ruler = ruler
        self.heir = heir
        self.adminTech = adminTech
        self.dipTech = dipTech
        self.milTech = milTech
        self.missionTreeID = missionTreeID
        self.provinceIndices = provinceIndices
        self.capitalProvinceIndex = capitalProvinceIndex
        self.budgetPreset = budgetPreset
    }

    /// True if this government type uses a hereditary heir.
    public var usesHeir: Bool {
        government != .republic && government != .theocracy
    }
}

/// Itemised point budget breakdown for a custom nation design.
public struct CustomNationBudgetBreakdown: Equatable, Sendable {
    public var provincesCost: Int
    public var rankCost: Int
    public var rulerSkillsCost: Int
    public var heirSkillsCost: Int
    public var traitsCost: Int
    public var techCost: Int
    public var regionalBaselineTech: (admin: Int, dip: Int, mil: Int)
    public var totalPoints: Int
    public var budgetLimit: Int?
    public var provinceCount: Int
    public var provinceLimit: Int?

    public var isWithinSelectedBudget: Bool {
        if let limit = budgetLimit, totalPoints > limit { return false }
        if let pLimit = provinceLimit, provinceCount > pLimit { return false }
        return true
    }

    /// Phase 28 achievements require staying within the standard 200-point cap
    /// and standard 25-province cap (and not using the Infinite sandbox switch).
    public var isAchievementEligible: Bool {
        budgetLimit != nil
            && totalPoints <= CustomNationBudget.achievementPointCap
            && provinceCount <= CustomNationBudget.standardProvinceLimit
    }

    public static func == (lhs: CustomNationBudgetBreakdown, rhs: CustomNationBudgetBreakdown) -> Bool {
        lhs.provincesCost == rhs.provincesCost
            && lhs.rankCost == rhs.rankCost
            && lhs.rulerSkillsCost == rhs.rulerSkillsCost
            && lhs.heirSkillsCost == rhs.heirSkillsCost
            && lhs.traitsCost == rhs.traitsCost
            && lhs.techCost == rhs.techCost
            && lhs.regionalBaselineTech.admin == rhs.regionalBaselineTech.admin
            && lhs.regionalBaselineTech.dip == rhs.regionalBaselineTech.dip
            && lhs.regionalBaselineTech.mil == rhs.regionalBaselineTech.mil
            && lhs.totalPoints == rhs.totalPoints
            && lhs.budgetLimit == rhs.budgetLimit
            && lhs.provinceCount == rhs.provinceCount
            && lhs.provinceLimit == rhs.provinceLimit
    }
}

/// Pure deterministic point-cost formulas for Phase 27 custom nations.
public enum CustomNationBudget {
    public static let achievementPointCap = 200
    public static let standardProvinceLimit = 25
    public static let skillBaseline = 5
    public static let pointsPerSkillAboveBaseline = 4
    public static let pointsPerTechAboveBaseline = 20

    public static func rankCost(_ rank: GovernmentRank) -> Int {
        switch rank {
        case .duchy: return 0
        case .kingdom: return 25
        case .empire: return 60
        }
    }

    public static func provinceCost(development: Int) -> Int {
        2 + max(1, development)
    }

    public static func characterSkillsCost(_ ch: CustomCharacterDesign) -> Int {
        ch.skillArray.reduce(0) { acc, skill in
            acc + max(0, skill - skillBaseline) * pointsPerSkillAboveBaseline
        }
    }

    public static func traitCost(key: String, in traits: TraitTable) -> Int {
        guard let tid = traits.id(forKey: key) else { return 5 }
        let sum = traits.skills[tid.index].reduce(0, +)
        if sum <= 0 { return 0 }
        return max(5, min(15, 5 + sum * 2))
    }

    public static func characterTraitsCost(_ ch: CustomCharacterDesign, in traits: TraitTable) -> Int {
        ch.traitKeys.prefix(3).reduce(0) { acc, key in
            acc + traitCost(key: key, in: traits)
        }
    }

    /// Computes the regional starting technology baseline from the capital province's
    /// 1453 owner (or neighbouring owners, defaulting to 3/3/3).
    public static func regionalBaselineTech(for design: CustomNationDesign, in world: World) -> (admin: Int, dip: Int, mil: Int) {
        let capIdx = design.capitalProvinceIndex
        if capIdx >= 0, capIdx < world.provinces.count {
            if let owner = world.provinces.owner[capIdx] {
                return (
                    world.tech.level(owner, .administrative),
                    world.tech.level(owner, .diplomatic),
                    world.tech.level(owner, .military)
                )
            }
            for n in world.provinces.neighbors[capIdx] {
                if let owner = world.provinces.owner[n.index] {
                    return (
                        world.tech.level(owner, .administrative),
                        world.tech.level(owner, .diplomatic),
                        world.tech.level(owner, .military)
                    )
                }
            }
        }
        return (3, 3, 3)
    }

    public static func calculate(_ design: CustomNationDesign, in world: World) -> CustomNationBudgetBreakdown {
        let uniqueProvinces = Set(design.provinceIndices.filter { $0 >= 0 && $0 < world.provinces.count })
        let provCost = uniqueProvinces.reduce(0) { acc, idx in
            acc + provinceCost(development: world.provinces.development[idx])
        }
        let rCost = rankCost(design.rank)
        let rulerSkillCost = characterSkillsCost(design.ruler)
        var heirSkillCost = 0
        var tCost = characterTraitsCost(design.ruler, in: world.people.traits)
        if design.usesHeir, let heir = design.heir {
            heirSkillCost = characterSkillsCost(heir)
            tCost += characterTraitsCost(heir, in: world.people.traits)
        }

        let baseline = regionalBaselineTech(for: design, in: world)
        let adm = design.adminTech > 0 ? design.adminTech : baseline.admin
        let dip = design.dipTech > 0 ? design.dipTech : baseline.dip
        let mil = design.milTech > 0 ? design.milTech : baseline.mil
        let techAbove = max(0, adm - baseline.admin) + max(0, dip - baseline.dip) + max(0, mil - baseline.mil)
        let techCost = techAbove * pointsPerTechAboveBaseline

        let total = provCost + rCost + rulerSkillCost + heirSkillCost + tCost + techCost
        return CustomNationBudgetBreakdown(
            provincesCost: provCost,
            rankCost: rCost,
            rulerSkillsCost: rulerSkillCost,
            heirSkillsCost: heirSkillCost,
            traitsCost: tCost,
            techCost: techCost,
            regionalBaselineTech: baseline,
            totalPoints: total,
            budgetLimit: design.budgetPreset.maxPoints,
            provinceCount: uniqueProvinces.count,
            provinceLimit: design.budgetPreset.maxProvinces
        )
    }
}

public enum CustomNationValidationError: Error, Equatable, Sendable, CustomStringConvertible {
    case emptyName
    case invalidTag(String)
    case tagAlreadyExists(String)
    case noProvincesSelected
    case invalidProvince(Int)
    case capitalNotInProvinces
    case tooManyProvinces(count: Int, limit: Int)
    case overBudget(points: Int, limit: Int)
    case unknownCulture(String)
    case unknownLanguage(String)
    case unknownMissionTree(String)
    case emptyRulerName
    case provinceConflict(province: Int, withTag: String)

    public var description: String {
        switch self {
        case .emptyName: return "Nation name cannot be empty."
        case .invalidTag(let t): return "Invalid custom nation tag '\(t)' (must be 3 uppercase letters/digits)."
        case .tagAlreadyExists(let t): return "Tag '\(t)' is already in use."
        case .noProvincesSelected: return "Pick at least one province on the map."
        case .invalidProvince(let idx): return "Province index \(idx) does not exist."
        case .capitalNotInProvinces: return "Capital must be one of the nation's selected provinces."
        case .tooManyProvinces(let count, let limit): return "Selected \(count) provinces, exceeding the \(limit)-province limit."
        case .overBudget(let points, let limit): return "Design costs \(points) points, exceeding the \(limit)-point budget."
        case .unknownCulture(let k): return "Unknown culture '\(k)'."
        case .unknownLanguage(let k): return "Unknown court language '\(k)'."
        case .unknownMissionTree(let k): return "Unknown mission tree '\(k)'."
        case .emptyRulerName: return "Ruler name cannot be empty."
        case .provinceConflict(let p, let tag): return "Province \(p) is already claimed by custom nation \(tag)."
        }
    }
}

public enum CustomNationValidator {
    public static func isValidTag(_ tag: String) -> Bool {
        guard tag.count == 3 else { return false }
        return tag.unicodeScalars.allSatisfy { s in
            (s >= "A" && s <= "Z") || (s >= "0" && s <= "9")
        }
    }

    /// Generates the next free custom tag (`C01`, `C02`, ..., `C99`) not in `world` or `usedTags`.
    public static func nextAvailableTag(in world: World, usedTags: Set<String> = []) -> String {
        for i in 1...99 {
            let candidate = String(format: "C%02d", i)
            if world.countries.id(forTag: candidate) == nil && !usedTags.contains(candidate) {
                return candidate
            }
        }
        return "C99"
    }

    /// Returns every validation error for `design` (empty array means valid).
    public static func validate(
        _ design: CustomNationDesign,
        in world: World,
        existingDesigns: [CustomNationDesign] = []
    ) -> [CustomNationValidationError] {
        var errors: [CustomNationValidationError] = []
        if design.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            errors.append(.emptyName)
        }
        if !design.tag.isEmpty {
            if !isValidTag(design.tag) {
                errors.append(.invalidTag(design.tag))
            } else if world.countries.id(forTag: design.tag) != nil
                || existingDesigns.contains(where: { $0.tag == design.tag })
            {
                errors.append(.tagAlreadyExists(design.tag))
            }
        }
        if design.provinceIndices.isEmpty {
            errors.append(.noProvincesSelected)
        } else {
            for p in design.provinceIndices {
                if p < 0 || p >= world.provinces.count {
                    errors.append(.invalidProvince(p))
                }
            }
            if !design.provinceIndices.contains(design.capitalProvinceIndex) {
                errors.append(.capitalNotInProvinces)
            }
        }
        if world.cultures.id(forKey: design.cultureKey) == nil {
            errors.append(.unknownCulture(design.cultureKey))
        }
        if !design.courtLanguageKey.isEmpty && world.languages.id(forKey: design.courtLanguageKey) == nil {
            errors.append(.unknownLanguage(design.courtLanguageKey))
        }
        if !design.missionTreeID.isEmpty && world.missionRules.tree(id: design.missionTreeID) == nil {
            errors.append(.unknownMissionTree(design.missionTreeID))
        }
        if design.ruler.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            errors.append(.emptyRulerName)
        }

        let breakdown = CustomNationBudget.calculate(design, in: world)
        if let pLimit = breakdown.provinceLimit, breakdown.provinceCount > pLimit {
            errors.append(.tooManyProvinces(count: breakdown.provinceCount, limit: pLimit))
        }
        if let limit = breakdown.budgetLimit, breakdown.totalPoints > limit {
            errors.append(.overBudget(points: breakdown.totalPoints, limit: limit))
        }

        let myProvs = Set(design.provinceIndices)
        for other in existingDesigns {
            let otherProvs = Set(other.provinceIndices)
            if let overlap = myProvs.intersection(otherProvs).sorted().first {
                errors.append(.provinceConflict(province: overlap, withTag: other.tag))
            }
        }
        return errors
    }
}

/// Shareable file envelope for reusable custom nation designs (stored in the
/// player's own designs folder, never inside game saves).
public struct SavedCustomNationFile: Equatable, Sendable, Codable {
    public static let currentFormatVersion = 1
    public var formatVersion: Int
    public var design: CustomNationDesign

    public init(design: CustomNationDesign) {
        self.formatVersion = Self.currentFormatVersion
        self.design = design
    }
}

public enum CustomNationStore {
    public static let fileExtension = "geznation"

    public static func encode(_ design: CustomNationDesign) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(SavedCustomNationFile(design: design))
    }

    public static func decode(_ data: Data) throws -> CustomNationDesign {
        let file = try JSONDecoder().decode(SavedCustomNationFile.self, from: data)
        return file.design
    }

    public static func sanitizedFilename(for name: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_ "))
        let cleaned = name.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" }
        let trimmed = String(cleaned).trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: " ", with: "_")
        return trimmed.isEmpty ? "custom_nation" : String(trimmed.prefix(48))
    }

    @discardableResult
    public static func save(_ design: CustomNationDesign, in directory: URL) throws -> URL {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let filename = sanitizedFilename(for: design.name) + "." + fileExtension
        let url = directory.appendingPathComponent(filename)
        let data = try encode(design)
        try data.write(to: url, options: .atomic)
        return url
    }

    public static func load(from url: URL) throws -> CustomNationDesign {
        try decode(Data(contentsOf: url))
    }

    public static func list(in directory: URL) -> [(url: URL, design: CustomNationDesign)] {
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }
        return urls
            .filter { $0.pathExtension.lowercased() == fileExtension }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
            .compactMap { url in
                guard let design = try? load(from: url) else { return nil }
                return (url, design)
            }
    }

    public static func delete(at url: URL) throws {
        try FileManager.default.removeItem(at: url)
    }
}
