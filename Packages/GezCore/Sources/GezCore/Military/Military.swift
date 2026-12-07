// Pure-Swift data models for Phase 6: unit types, regiments, struct-of-arrays
// army table, and per-country military state (national manpower and upkeep).

public struct UnitTypeID: Hashable, Sendable, Codable {
    public var rawValue: UInt8
    public init(_ rawValue: UInt8) { self.rawValue = rawValue }
}

public struct ArmyID: Hashable, Sendable, Codable {
    public var rawValue: Int32
    public init(_ rawValue: Int32) { self.rawValue = rawValue }
}

public enum UnitCategory: String, Sendable, Codable, CaseIterable {
    case infantry
    case cavalry
    case ranged
    case artillery

    public var displayName: String {
        switch self {
        case .infantry:  return "Infantry"
        case .cavalry:   return "Cavalry"
        case .ranged:    return "Ranged"
        case .artillery: return "Artillery"
        }
    }
}

/// How a regiment was raised and how it is sustained.
public enum RegimentOrigin: String, Sendable, Codable, CaseIterable {
    /// Recruited from the national manpower pool using ducats and market goods;
    /// reinforces monthly in supplied friendly provinces.
    case professional
    /// Hired for gold alone without drawing on national manpower or local pops.
    case mercenary
    /// Mustered directly from a province's peasant, noble, or tribal pops;
    /// shrinks the local workforce while raised and returns survivors on disband.
    case levy

    public var displayName: String {
        switch self {
        case .professional: return "Professional"
        case .mercenary:    return "Mercenary"
        case .levy:         return "Levy"
        }
    }
}

/// A single unlock clause on a regional special unit. Multiple clauses on the
/// same `UnitType` are OR-ed: matching any clause allows recruitment.
public enum UnitUnlock: Sendable, Equatable {
    case estate([String])
    case government([GovernmentType])
    case culture([String])
    case region([String])
    case tags([String])

    /// Returns true if `country` satisfies any unlock clause in `clauses` (or `clauses` is empty).
    public static func matches(_ clauses: [UnitUnlock], in world: World, for country: CountryID) -> Bool {
        if clauses.isEmpty { return true }
        let tag = world.countries.tag[country.index]
        let gov = world.countries.government[country.index]
        let cap = world.countries.capital[country.index]
        let capRegion = cap.map { world.regionName(of: $0) }
        let capCulture = cap.map { world.cultures.key[world.provinces.majorityCulture[$0.index].index] }
        let rulerCulture = world.countries.ruler[country.index].map {
            world.cultures.key[world.people.characters.culture[$0.index].index]
        }
        let estateKeys: Set<String> = Set(
            world.government.estates[country.index].map { world.government.rules.estates[$0.index].key }
        )
        for clause in clauses {
            switch clause {
            case .estate(let keys):
                if keys.contains(where: { estateKeys.contains($0) }) { return true }
            case .government(let govs):
                if govs.contains(gov) { return true }
            case .culture(let cultures):
                if let rc = rulerCulture, cultures.contains(rc) { return true }
                if let cc = capCulture, cultures.contains(cc) { return true }
            case .region(let regions):
                if let cr = capRegion, regions.contains(cr) { return true }
            case .tags(let tags):
                if tags.contains(tag) { return true }
            }
        }
        return false
    }
}

/// Static definition of a regiment type loaded from `military1453.json`.
public struct UnitType: Sendable {
    public var id: UnitTypeID
    public var key: String
    public var name: String
    public var category: UnitCategory
    public var maxMen: Int
    /// Relative march pace (1.0 = normal foot pace ~30 km/day on open plains).
    public var speed: Double
    public var attack: Double
    public var defence: Double
    public var morale: Double
    public var siege: Double
    /// Recruitment cost in ducats for a professional regiment.
    public var cost: Double
    /// Monthly upkeep in ducats at full strength for a professional regiment.
    public var upkeep: Double
    /// Market goods demanded in the recruiting province when raising a
    /// professional regiment.
    public var goods: [(GoodID, Double)]
    /// Empty means every country can recruit this unit; non-empty means any
    /// matching rule unlocks it.
    public var requires: [UnitUnlock]
    /// Minimum Military tech level required to recruit new regiments (1...20).
    public var minMilTech: Int

    public init(
        id: UnitTypeID,
        key: String,
        name: String,
        category: UnitCategory,
        maxMen: Int,
        speed: Double,
        attack: Double,
        defence: Double,
        morale: Double,
        siege: Double,
        cost: Double,
        upkeep: Double,
        goods: [(GoodID, Double)],
        requires: [UnitUnlock],
        minMilTech: Int = 1
    ) {
        self.id = id
        self.key = key
        self.name = name
        self.category = category
        self.maxMen = maxMen
        self.speed = speed
        self.attack = attack
        self.defence = defence
        self.morale = morale
        self.siege = siege
        self.cost = cost
        self.upkeep = upkeep
        self.goods = goods
        self.requires = requires
        self.minMilTech = minMilTech
    }
}

/// One regiment inside an army.
public struct Regiment: Sendable, Equatable, Codable {
    public var type: UnitTypeID
    public var origin: RegimentOrigin
    public var men: Int
    public var morale: Double
    /// The province whose people supplied this regiment (professionals and levies;
    /// `nil` for foreign mercenaries). Survivors return here on disband and
    /// wounded recover here after battle.
    public var homeProvince: ProvinceID?
    /// How many of `men` were drawn from `.nobles` (e.g. cavalry knights/sipahis).
    public var nobleMen: Int
    /// How many of `men` were drawn from `.burghers` (e.g. artillery crews).
    public var burgherMen: Int

    /// How many of `men` were drawn from `.peasants` (zero for mercenaries).
    public var peasantMen: Int {
        origin == .mercenary ? 0 : max(0, men - nobleMen - burgherMen)
    }

    public init(
        type: UnitTypeID,
        origin: RegimentOrigin,
        men: Int,
        morale: Double,
        homeProvince: ProvinceID? = nil,
        nobleMen: Int = 0,
        burgherMen: Int = 0
    ) {
        self.type = type
        self.origin = origin
        self.men = men
        self.morale = morale
        self.homeProvince = homeProvince
        self.nobleMen = nobleMen
        self.burgherMen = burgherMen
    }

    /// Deducts `requestedLoss` men from this regiment proportionally across its
    /// social-class composition, returning the exact peasant, noble, and burgher
    /// casualties (all zero for mercenaries).
    public mutating func takeLosses(_ requestedLoss: Int) -> (peasants: Int, nobles: Int, burghers: Int) {
        let actual = min(men, max(0, requestedLoss))
        guard actual > 0 else { return (0, 0, 0) }
        if origin == .mercenary {
            men -= actual
            return (0, 0, 0)
        }
        let prevMen = men
        if actual >= prevMen {
            let pLoss = peasantMen
            let nLoss = nobleMen
            let bLoss = burgherMen
            men = 0
            nobleMen = 0
            burgherMen = 0
            return (pLoss, nLoss, bLoss)
        }
        let ratio = Double(actual) / Double(prevMen)
        var nLoss = min(nobleMen, Int((Double(nobleMen) * ratio).rounded()))
        var bLoss = min(burgherMen, Int((Double(burgherMen) * ratio).rounded()))
        if nLoss + bLoss > actual {
            let excess = nLoss + bLoss - actual
            if bLoss >= excess {
                bLoss -= excess
            } else {
                let rem = excess - bLoss
                bLoss = 0
                nLoss = max(0, nLoss - rem)
            }
        }
        let pLoss = max(0, actual - nLoss - bLoss)
        let actualPeasants = peasantMen
        if pLoss > actualPeasants {
            // Shift tiny rounding remainder onto remaining nobles/burghers.
            var extra = pLoss - actualPeasants
            let addN = min(extra, nobleMen - nLoss)
            nLoss += addN
            extra -= addN
            let addB = min(extra, burgherMen - bLoss)
            bLoss += addB
        }
        let finalPLoss = actual - nLoss - bLoss
        men -= actual
        nobleMen = max(0, nobleMen - nLoss)
        burgherMen = max(0, burgherMen - bLoss)
        return (finalPLoss, nLoss, bLoss)
    }
}

/// Per-province real-people manpower tracking (Struct-of-Arrays, indexed by `ProvinceID.index`).
///
/// Tracks:
/// - `warDead*`: fit-age men killed in battle or attrition whose generation has
///   not yet grown back through natural population growth.
/// - `wounded*1/2/3`: wounded soldiers and sailors returning home to their
///   province's pops over the next 1, 2, and 3 monthly ticks.
public struct ProvinceManpowerTable: Sendable, Codable, Equatable {
    public var warDeadPeasants: [Double] = []
    public var warDeadNobles: [Double] = []
    public var warDeadBurghers: [Double] = []

    public var woundedPeasants1: [Double] = []
    public var woundedPeasants2: [Double] = []
    public var woundedPeasants3: [Double] = []
    public var woundedNobles1: [Double] = []
    public var woundedNobles2: [Double] = []
    public var woundedNobles3: [Double] = []
    public var woundedBurghers1: [Double] = []
    public var woundedBurghers2: [Double] = []
    public var woundedBurghers3: [Double] = []

    public init() {}

    public var count: Int { warDeadPeasants.count }

    public mutating func resize(provinces n: Int) {
        guard n != warDeadPeasants.count else { return }
        func fit(_ arr: inout [Double]) {
            if arr.count < n {
                arr.append(contentsOf: repeatElement(0.0, count: n - arr.count))
            } else if arr.count > n {
                arr.removeLast(arr.count - n)
            }
        }
        fit(&warDeadPeasants)
        fit(&warDeadNobles)
        fit(&warDeadBurghers)
        fit(&woundedPeasants1)
        fit(&woundedPeasants2)
        fit(&woundedPeasants3)
        fit(&woundedNobles1)
        fit(&woundedNobles2)
        fit(&woundedNobles3)
        fit(&woundedBurghers1)
        fit(&woundedBurghers2)
        fit(&woundedBurghers3)
    }

    public mutating func addWarDead(province: ProvinceID, peasants: Double = 0, nobles: Double = 0, burghers: Double = 0) {
        let p = province.index
        guard p >= 0 && p < warDeadPeasants.count else { return }
        if peasants > 0 { warDeadPeasants[p] += peasants }
        if nobles > 0 { warDeadNobles[p] += nobles }
        if burghers > 0 { warDeadBurghers[p] += burghers }
    }

    /// Queues wounded men to recover and return to `province`'s pops evenly over 3 months.
    public mutating func addWounded(province: ProvinceID, peasants: Double = 0, nobles: Double = 0, burghers: Double = 0) {
        let p = province.index
        guard p >= 0 && p < woundedPeasants1.count else { return }
        if peasants > 0 {
            let third = peasants / 3.0
            woundedPeasants1[p] += third
            woundedPeasants2[p] += third
            woundedPeasants3[p] += third
        }
        if nobles > 0 {
            let third = nobles / 3.0
            woundedNobles1[p] += third
            woundedNobles2[p] += third
            woundedNobles3[p] += third
        }
        if burghers > 0 {
            let third = burghers / 3.0
            woundedBurghers1[p] += third
            woundedBurghers2[p] += third
            woundedBurghers3[p] += third
        }
    }

    public func woundedPeasants(in province: ProvinceID) -> Double {
        let p = province.index
        guard p >= 0 && p < woundedPeasants1.count else { return 0 }
        return woundedPeasants1[p] + woundedPeasants2[p] + woundedPeasants3[p]
    }

    public func woundedNobles(in province: ProvinceID) -> Double {
        let p = province.index
        guard p >= 0 && p < woundedNobles1.count else { return 0 }
        return woundedNobles1[p] + woundedNobles2[p] + woundedNobles3[p]
    }

    public func woundedBurghers(in province: ProvinceID) -> Double {
        let p = province.index
        guard p >= 0 && p < woundedBurghers1.count else { return 0 }
        return woundedBurghers1[p] + woundedBurghers2[p] + woundedBurghers3[p]
    }

    public func woundedTotal(in province: ProvinceID) -> Int {
        Int((woundedPeasants(in: province) + woundedNobles(in: province) + woundedBurghers(in: province)).rounded())
    }

    public func warDeadTotal(in province: ProvinceID) -> Double {
        let p = province.index
        guard p >= 0 && p < warDeadPeasants.count else { return 0 }
        return warDeadPeasants[p] + warDeadNobles[p] + warDeadBurghers[p]
    }
}

/// Struct-of-arrays table of all armies on the map.
/// Slots are recycled via `alive` when an army is disbanded or destroyed so
/// `ArmyID` indices stay stable while an army lives.
public struct ArmyTable: Sendable, Codable {
    public var name: [String] = []
    public var owner: [CountryID] = []
    public var province: [ProvinceID] = []
    public var commander: [CharacterID?] = []
    public var regiments: [[Regiment]] = []
    /// Remaining province hops on the army's march (`path.first` is the next
    /// adjacent province being entered).
    public var path: [[ProvinceID]] = []
    /// Days spent marching toward `path.first`.
    public var moveProgressDays: [Double] = []
    /// Total days required to enter `path.first`.
    public var moveStepDays: [Double] = []
    /// True when this army is a rebellious great vassal's levy host in open revolt.
    public var isRebel: [Bool] = []
    /// The revolting great vassal leading this rebel host, if any.
    public var rebelLeader: [CharacterID?] = []
    /// Previous province stepped from (used for river crossing battle penalties).
    public var previousProvince: [ProvinceID?] = []
    /// True while an army is executing a shattered retreat after a defeated battle.
    public var isRetreating: [Bool] = []
    /// Fleet currently transporting this army across water, if embarked.
    public var embarkedOnFleet: [FleetID?] = []
    /// Remaining days of amphibious landing combat penalty (`-2` roll) after disembarking onto hostile soil.
    public var amphibiousPenaltyDays: [Int] = []
    public var alive: [Bool] = []

    public init() {}

    public var count: Int { name.count }

    @discardableResult
    public mutating func append(
        name: String,
        owner: CountryID,
        province: ProvinceID,
        commander: CharacterID? = nil,
        regiments: [Regiment],
        isRebel: Bool = false,
        rebelLeader: CharacterID? = nil
    ) -> ArmyID {
        let id = ArmyID(Int32(self.name.count))
        self.name.append(name)
        self.owner.append(owner)
        self.province.append(province)
        self.commander.append(commander)
        self.regiments.append(regiments)
        self.path.append([])
        self.moveProgressDays.append(0)
        self.moveStepDays.append(0)
        self.isRebel.append(isRebel)
        self.rebelLeader.append(rebelLeader)
        self.previousProvince.append(nil)
        self.isRetreating.append(false)
        self.embarkedOnFleet.append(nil)
        self.amphibiousPenaltyDays.append(0)
        self.alive.append(true)
        return id
    }

    public mutating func remove(_ id: ArmyID) {
        let i = Int(id.rawValue)
        guard i >= 0 && i < alive.count else { return }
        alive[i] = false
        commander[i] = nil
        rebelLeader[i] = nil
        previousProvince[i] = nil
        isRetreating[i] = false
        embarkedOnFleet[i] = nil
        amphibiousPenaltyDays[i] = 0
        regiments[i].removeAll()
        path[i].removeAll()
        moveProgressDays[i] = 0
        moveStepDays[i] = 0
    }

    public func totalMen(of id: ArmyID) -> Int {
        let i = Int(id.rawValue)
        guard i >= 0 && i < alive.count && alive[i] else { return 0 }
        var sum = 0
        for r in regiments[i] { sum += r.men }
        return sum
    }

    public func destination(of id: ArmyID) -> ProvinceID? {
        let i = Int(id.rawValue)
        guard i >= 0 && i < alive.count && alive[i] else { return nil }
        return path[i].last
    }
}

/// Complete military state stored on `World`.
public struct Military: Sendable {
    public var unitTypes: [UnitType] = []
    public var unitByKey: [String: UnitTypeID] = [:]
    public var armies = ArmyTable()

    /// Current national manpower pool (in men), indexed by `CountryID`.
    public var manpower: [Double] = []
    /// Maximum national manpower pool (in men), indexed by `CountryID`.
    public var maxManpower: [Double] = []
    /// Last month's total army upkeep (ducats), indexed by `CountryID`.
    public var lastArmyUpkeep: [Double] = []
    /// Last month's total attrition deaths (men), indexed by `CountryID`.
    public var lastAttritionLosses: [Int] = []
    /// Ongoing multi-day field battles across the map.
    public var battles: [Battle] = []
    /// Archive of recent completed battles (up to 50).
    public var recentBattles: [BattleReport] = []
    /// Active sieges against fortified provinces.
    public var sieges: [Siege] = []
    /// Per-province real-people war dead and 3-month recovering wounded queues.
    public var provinceManpower = ProvinceManpowerTable()

    public init() {}

    public mutating func resize(countries n: Int) {
        manpower = Array(repeating: 0, count: n)
        maxManpower = Array(repeating: 0, count: n)
        lastArmyUpkeep = Array(repeating: 0, count: n)
        lastAttritionLosses = Array(repeating: 0, count: n)
    }

    /// Appends empty slots for new countries without clearing existing manpower.
    public mutating func grow(toCountries n: Int) {
        while manpower.count < n { manpower.append(0) }
        while maxManpower.count < n { maxManpower.append(0) }
        while lastArmyUpkeep.count < n { lastArmyUpkeep.append(0) }
        while lastAttritionLosses.count < n { lastAttritionLosses.append(0) }
    }

    public func unit(_ key: String) -> UnitType? {
        guard let id = unitByKey[key] else { return nil }
        return unitTypes[Int(id.rawValue)]
    }

    public func unit(_ id: UnitTypeID) -> UnitType {
        unitTypes[Int(id.rawValue)]
    }

    public func armies(of country: CountryID, includeRebels: Bool = false) -> [ArmyID] {
        var result: [ArmyID] = []
        for i in 0..<armies.count {
            guard armies.alive[i], armies.owner[i] == country else { continue }
            if !includeRebels && armies.isRebel[i] { continue }
            result.append(ArmyID(Int32(i)))
        }
        return result
    }

    public func rebelArmies(of country: CountryID) -> [ArmyID] {
        var result: [ArmyID] = []
        for i in 0..<armies.count {
            guard armies.alive[i], armies.owner[i] == country, armies.isRebel[i] else { continue }
            result.append(ArmyID(Int32(i)))
        }
        return result
    }

    /// Living armies grouped by province, built in one pass over the army
    /// table. Use this instead of calling `armies(in:)` for every province:
    /// the table keeps dead slots, so per-province scans grow with game length.
    public func armyIndexByProvince(provinceCount: Int) -> [[ArmyID]] {
        var index = Array(repeating: [ArmyID](), count: provinceCount)
        for i in 0..<armies.count where armies.alive[i] && armies.embarkedOnFleet[i] == nil {
            let p = armies.province[i].index
            if p >= 0 && p < provinceCount { index[p].append(ArmyID(Int32(i))) }
        }
        return index
    }

    public func armies(in province: ProvinceID) -> [ArmyID] {
        var result: [ArmyID] = []
        for i in 0..<armies.count {
            guard armies.alive[i], armies.embarkedOnFleet[i] == nil, armies.province[i] == province else { continue }
            result.append(ArmyID(Int32(i)))
        }
        return result
    }

    public func totalMen(of country: CountryID) -> Int {
        var sum = 0
        for id in armies(of: country) {
            sum += armies.totalMen(of: id)
        }
        return sum
    }

    public func totalMen(of country: CountryID, origin: RegimentOrigin) -> Int {
        var sum = 0
        for id in armies(of: country) {
            for r in armies.regiments[Int(id.rawValue)] where r.origin == origin {
                sum += r.men
            }
        }
        return sum
    }

    public func isInBattle(_ army: ArmyID) -> Bool {
        battles.contains { $0.attackers.contains(army) || $0.defenders.contains(army) }
    }

    public func battle(in province: ProvinceID) -> Battle? {
        battles.first { $0.province == province }
    }

    public func siege(in province: ProvinceID) -> Siege? {
        sieges.first { $0.province == province }
    }
}
