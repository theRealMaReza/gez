import Foundation

/// Lifecycle state of a mission for a given country (Phase 21).
public enum MissionState: String, CaseIterable, Sendable, Codable {
    /// One or more prerequisite missions are not yet completed.
    case locked
    /// Prerequisites are met, but at least one requirement is unmet and no timed work is underway.
    case open
    /// Prerequisites are met, at least one requirement is unmet, and timed work (e.g. claim fabrication or building) is running.
    case inProgress = "in_progress"
    /// All prerequisites and requirements are met; ready to complete.
    case ready
    /// Completed by this country.
    case done
    /// Closed because this country took another branch of a fork (or an ancestor was closed).
    case closed
}

/// Filter determining which countries receive a regional mission tree.
public struct MissionRegionalFilter: Sendable, Equatable, Codable {
    public let regions: [String]
    public let cultureFamilies: [String]
    public let religions: [String]
    public let religionFamilies: [String]
    public let governments: [String]
    public let priority: Int
    public let fallback: Bool

    public init(
        regions: [String] = [],
        cultureFamilies: [String] = [],
        religions: [String] = [],
        religionFamilies: [String] = [],
        governments: [String] = [],
        priority: Int = 0,
        fallback: Bool = false
    ) {
        self.regions = regions
        self.cultureFamilies = cultureFamilies
        self.religions = religions
        self.religionFamilies = religionFamilies
        self.governments = governments
        self.priority = priority
        self.fallback = fallback
    }

    public func matches(
        region: String,
        cultureFamily: String,
        religion: String,
        religionFamily: String,
        government: String
    ) -> Bool {
        if fallback { return true }
        if !regions.isEmpty && !regions.contains(region) { return false }
        if !cultureFamilies.isEmpty && !cultureFamilies.contains(cultureFamily) { return false }
        if !religions.isEmpty && !religions.contains(religion) { return false }
        if !religionFamilies.isEmpty && !religionFamilies.contains(religionFamily) { return false }
        if !governments.isEmpty && !governments.contains(government) { return false }
        return !regions.isEmpty || !cultureFamilies.isEmpty || !religions.isEmpty || !religionFamilies.isEmpty || !governments.isEmpty
    }
}

/// A single mission node inside a mission tree.
public struct MissionDef: Sendable, Equatable {
    public let key: String
    public let name: String
    public let description: String
    /// Column index (0...4) in the 5-column tree grid.
    public let column: Int
    /// Row index (0...) in the tree grid.
    public let row: Int
    /// Picture key (`missions/<key>` by default, or `events/<name>`, or `""` for placeholder).
    public let picture: String
    /// Prerequisite mission keys in the same tree.
    public let requires: [String]
    /// Exclusive fork group identifier (nil for non-fork missions).
    public let forkGroup: String?
    /// Human-readable branch label for fork missions (defaults to `name`).
    public let forkLabel: String?
    /// True if the Historical AI prefers this branch when choosing a fork.
    public let aiHistoricalBranch: Bool
    /// Optional date window (generally nil; used case-by-case).
    public let dateFrom: GameDate?
    public let dateTo: GameDate?
    /// Reusable Phase 14 condition list.
    public let conditions: [EventCondition]
    /// Reusable Phase 14 effect list.
    public let effects: [EventEffect]

    public init(
        key: String,
        name: String,
        description: String,
        column: Int,
        row: Int,
        picture: String = "",
        requires: [String] = [],
        forkGroup: String? = nil,
        forkLabel: String? = nil,
        aiHistoricalBranch: Bool = true,
        dateFrom: GameDate? = nil,
        dateTo: GameDate? = nil,
        conditions: [EventCondition] = [],
        effects: [EventEffect] = []
    ) {
        self.key = key
        self.name = name
        self.description = description
        self.column = column
        self.row = row
        self.picture = picture
        self.requires = requires
        self.forkGroup = forkGroup
        self.forkLabel = forkLabel
        self.aiHistoricalBranch = aiHistoricalBranch
        self.dateFrom = dateFrom
        self.dateTo = dateTo
        self.conditions = conditions
        self.effects = effects
    }

    public var effectiveForkLabel: String {
        if let lbl = forkLabel, !lbl.isEmpty { return lbl }
        return name
    }
}

/// Complete mission tree definition (5 columns, 60–80 missions for major powers, or regional tree).
public struct MissionTreeDef: Sendable, Equatable {
    public let id: String
    public let name: String
    public let columns: [String]
    public let tags: [String]
    public let formableKey: String?
    public let regionalFilter: MissionRegionalFilter?
    public let missions: [MissionDef]

    // Pre-computed indexes for O(1) queries
    public let missionIndexByKey: [String: Int]
    public let unlocksByKey: [String: [String]]
    public let forkMembersByGroup: [String: [String]]

    public init(
        id: String,
        name: String,
        columns: [String],
        tags: [String] = [],
        formableKey: String? = nil,
        regionalFilter: MissionRegionalFilter? = nil,
        missions: [MissionDef]
    ) {
        self.id = id
        self.name = name
        self.columns = columns
        self.tags = tags
        self.formableKey = formableKey
        self.regionalFilter = regionalFilter
        self.missions = missions

        var idxByKey: [String: Int] = [:]
        var unlocks: [String: [String]] = [:]
        var forks: [String: [String]] = [:]
        for (i, m) in missions.enumerated() {
            idxByKey[m.key] = i
            if let fg = m.forkGroup {
                forks[fg, default: []].append(m.key)
            }
        }
        for m in missions {
            for req in m.requires {
                unlocks[req, default: []].append(m.key)
            }
        }
        self.missionIndexByKey = idxByKey
        self.unlocksByKey = unlocks
        self.forkMembersByGroup = forks
    }

    public func mission(key: String) -> MissionDef? {
        guard let idx = missionIndexByKey[key] else { return nil }
        return missions[idx]
    }
}

/// Immutable collection of all mission trees loaded from `missions1453.json` (not saved).
/// Backed by a reference-counted immutable storage box so copying `World` stays O(1)
/// and keeps stack frames small in debug builds.
public struct MissionRules: Sendable {
    private final class Storage: @unchecked Sendable {
        let trees: [MissionTreeDef]
        let treeIndexByID: [String: Int]
        let treeIndexByTag: [String: Int]
        let treeIndexByFormable: [String: Int]
        let regionalTreeIndices: [Int]

        init(trees: [MissionTreeDef]) {
            self.trees = trees
            var byID: [String: Int] = [:]
            var byTag: [String: Int] = [:]
            var byFormable: [String: Int] = [:]
            var reg: [Int] = []
            for (i, t) in trees.enumerated() {
                byID[t.id] = i
                for tag in t.tags {
                    byTag[tag] = i
                }
                if let fk = t.formableKey, !fk.isEmpty {
                    byFormable[fk] = i
                }
                if t.regionalFilter != nil {
                    reg.append(i)
                }
            }
            reg.sort { a, b in
                let fa = trees[a].regionalFilter!
                let fb = trees[b].regionalFilter!
                if fa.fallback != fb.fallback { return !fa.fallback }
                if fa.priority != fb.priority { return fa.priority > fb.priority }
                return a < b
            }
            self.treeIndexByID = byID
            self.treeIndexByTag = byTag
            self.treeIndexByFormable = byFormable
            self.regionalTreeIndices = reg
        }
    }

    private var storage = Storage(trees: [])

    public var trees: [MissionTreeDef] { storage.trees }
    public var treeIndexByID: [String: Int] { storage.treeIndexByID }
    public var treeIndexByTag: [String: Int] { storage.treeIndexByTag }
    public var treeIndexByFormable: [String: Int] { storage.treeIndexByFormable }
    /// Regional tree indices sorted by descending priority, with fallback last.
    public var regionalTreeIndices: [Int] { storage.regionalTreeIndices }

    public init() {}

    public mutating func setTrees(_ newTrees: [MissionTreeDef]) {
        self.storage = Storage(trees: newTrees)
    }

    public func tree(id: String) -> MissionTreeDef? {
        guard let idx = treeIndexByID[id] else { return nil }
        return trees[idx]
    }

    /// Resolves the active mission tree for `country` (formable tree -> starting tag tree -> regional tree).
    public func tree(for country: CountryID, in world: World) -> MissionTreeDef? {
        let ci = country.index
        guard ci >= 0, ci < world.countries.count else { return nil }

        // 1. Formable override (set by FormableSystem.form into world.rulings.missionTree).
        if ci < world.rulings.missionTree.count, let formedTreeKey = world.rulings.missionTree[ci] {
            if let idx = treeIndexByFormable[formedTreeKey] ?? treeIndexByID[formedTreeKey] {
                return trees[idx]
            }
        }

        // 2. Starting country tag match.
        let tag = world.countries.tag[ci]
        if let idx = treeIndexByTag[tag] {
            return trees[idx]
        }

        // 3. Regional tree match by capital region, primary culture family, religion, government.
        let region: String
        if let cap = world.countries.capital[ci], cap.index < world.provinces.count {
            region = world.regionName(of: cap)
        } else if let first = world.provinces.ids.first(where: { world.provinces.owner[$0.index] == country }) {
            region = world.regionName(of: first)
        } else {
            region = ""
        }
        let cid = world.countries.primaryCulture[ci]
        let cultureFamily = cid.index < world.cultures.count ? world.cultures.family[cid.index] : ""
        let rel = world.countries.religion[ci]
        let religion = rel.rawValue
        let religionFamily = rel.family.rawValue
        let government = world.countries.government[ci].rawValue

        for idx in regionalTreeIndices {
            if let filter = trees[idx].regionalFilter,
               filter.matches(
                   region: region,
                   cultureFamily: cultureFamily,
                   religion: religion,
                   religionFamily: religionFamily,
                   government: government
               ) {
                return trees[idx]
            }
        }
        return nil
    }
}

/// Requirement evaluation breakdown for UI and tooltips.
public struct MissionRequirementStatus: Sendable, Equatable {
    public let text: String
    public let met: Bool
    /// Optional 0.0...1.0 timed progress (e.g. diplomat fabricating a claim or building under construction).
    public let progress: Double?
    /// Optional red italic progress detail (e.g. "Diplomat at work in Durrës: 7 of 12 months").
    public let progressText: String?

    public init(text: String, met: Bool, progress: Double? = nil, progressText: String? = nil) {
        self.text = text
        self.met = met
        self.progress = progress
        self.progressText = progressText
    }
}

/// Full evaluated snapshot of a single mission for a country.
public struct MissionEvaluation: Sendable, Equatable {
    public let mission: MissionDef
    public let state: MissionState
    public let requirements: [MissionRequirementStatus]
    public let rewardLines: [String]
    public let progress: Double
    public let progressText: String?
    public let doneDate: GameDate?
    public let closedByName: String?

    public var unmetCount: Int {
        requirements.filter { !$0.met }.count
    }
}

/// Mutable per-country mission progress (stored on `World.missions`, persisted in saves).
public struct MissionsState: Sendable, Equatable, Codable {
    public var countryCount: Int = 0
    /// Completed mission keys -> completion date, indexed by `CountryID.index`.
    public var completed: [[String: GameDate]] = []
    /// Fork group -> chosen mission key, indexed by `CountryID.index` (per-country, not per-name).
    public var chosenForks: [[String: String]] = []
    /// Permanent extra diplomats granted by completed missions, indexed by `CountryID.index`.
    public var bonusDiplomats: [Int] = []
    /// Dedicated deterministic RNG stream for AI mission fork selection.
    public var rngState: UInt64 = 0
    public var seeded: Bool = false

    public init() {}

    public mutating func resize(countries n: Int) {
        let count = max(0, n)
        if completed.count < count {
            completed.append(contentsOf: repeatElement([:], count: count - completed.count))
        } else if completed.count > count {
            completed.removeLast(completed.count - count)
        }
        if chosenForks.count < count {
            chosenForks.append(contentsOf: repeatElement([:], count: count - chosenForks.count))
        } else if chosenForks.count > count {
            chosenForks.removeLast(chosenForks.count - count)
        }
        if bonusDiplomats.count < count {
            bonusDiplomats.append(contentsOf: repeatElement(0, count: count - bonusDiplomats.count))
        } else if bonusDiplomats.count > count {
            bonusDiplomats.removeLast(bonusDiplomats.count - count)
        }
        countryCount = count
    }

    public func isCompleted(_ key: String, for country: CountryID) -> Bool {
        let ci = country.index
        guard ci >= 0, ci < completed.count else { return false }
        return completed[ci][key] != nil
    }

    public func completionDate(of key: String, for country: CountryID) -> GameDate? {
        let ci = country.index
        guard ci >= 0, ci < completed.count else { return nil }
        return completed[ci][key]
    }

    public func chosenFork(group: String, for country: CountryID) -> String? {
        let ci = country.index
        guard ci >= 0, ci < chosenForks.count else { return nil }
        return chosenForks[ci][group]
    }

    public func extraDiplomats(for country: CountryID) -> Int {
        let ci = country.index
        guard ci >= 0, ci < bonusDiplomats.count else { return 0 }
        return bonusDiplomats[ci]
    }
}

extension World {
    mutating func beginMissionRandom(_ random: GameRandom) -> GameRandom {
        if !missions.seeded {
            missions.rngState = random.rawState ^ 0x21A5_1453_C6A4_A793
            missions.seeded = true
        }
        return GameRandom(seed: missions.rngState)
    }

    mutating func endMissionRandom(_ rng: GameRandom) {
        missions.rngState = rng.rawState
    }
}
