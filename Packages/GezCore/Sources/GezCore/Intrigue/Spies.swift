import Foundation

/// Phase 24: Spy networks, espionage actions, discovery strikes, and Espionage Casus Belli.
/// All bulk state is stored as struct-of-arrays inside a copy-on-write heap container
/// (8 bytes inline on `World`) for fast iteration, compact saves, and small stack frames.

/// Active covert actions unlocked by a spy network (Phase 24).
public enum SpyActionKind: String, CaseIterable, Sendable, Codable {
    case sabotageReputation = "sabotage_reputation"
    case backRebels = "back_rebels"
    case sabotageBuilding = "sabotage_building"
    case stealTechnology = "steal_technology"

    public var displayName: String {
        switch self {
        case .sabotageReputation: return "Sabotage Reputation"
        case .backRebels:         return "Back Rebels"
        case .sabotageBuilding:   return "Sabotage Building"
        case .stealTechnology:    return "Steal Technology"
        }
    }

    public var networkCost: Double {
        switch self {
        case .sabotageReputation: return SpyModel.sabotageReputationCost
        case .backRebels:         return SpyModel.backRebelsCost
        case .sabotageBuilding:   return SpyModel.sabotageBuildingCost
        case .stealTechnology:    return SpyModel.stealTechnologyCost
        }
    }

    public var goldCost: Double {
        switch self {
        case .sabotageReputation: return 0.0
        case .backRebels:         return SpyModel.backRebelsGoldCost
        case .sabotageBuilding:   return SpyModel.sabotageBuildingGoldCost
        case .stealTechnology:    return 0.0
        }
    }

    public var baseDiscoveryChance: Double {
        switch self {
        case .sabotageReputation: return 0.15
        case .backRebels:         return 0.20
        case .sabotageBuilding:   return 0.22
        case .stealTechnology:    return 0.25
        }
    }
}

/// Outcome of executing an active spy action.
public struct SpyActionOutcome: Sendable, Equatable {
    public let ok: Bool
    public let caught: Bool
    public let message: String

    public init(ok: Bool, caught: Bool = false, message: String) {
        self.ok = ok
        self.caught = caught
        self.message = message
    }
}

/// Tuning constants for Phase 24 spies (owner's picks, 6 Dec 2026).
public enum SpyModel {
    /// Network strength bounds (EU4-style 0–100).
    public static let minStrength: Double = 0.0
    public static let maxStrength: Double = 100.0

    /// Monthly growth rate while actively building.
    public static let baseMonthlyGrowth: Double = 2.5
    public static let spymasterIntrigueBaseline: Int = 8
    public static let spymasterIntrigueStep: Double = 0.20
    public static let targetSpymasterStep: Double = 0.15
    public static let minMonthlyGrowth: Double = 0.5
    public static let maxMonthlyGrowth: Double = 6.0
    /// +25% growth speed when the Spymaster is also digging for secrets in the same country.
    public static let diggingSameCountryBonus: Double = 1.25

    /// Monthly decay when a network is no longer actively being built.
    public static let monthlyDecay: Double = 2.0

    /// Active spy network slot cap (2 base, +1 if Spymaster Intrigue >= 14).
    public static let baseNetworkCap: Int = 2
    public static let highIntrigueThreshold: Int = 14
    public static let highIntrigueBonusCap: Int = 1

    /// Passive perks from an existing spy network.
    public static let fogOfWarThreshold: Double = 50.0
    public static let maxClaimSpeedBonus: Double = 0.25
    public static let maxPlotProgressBonus: Double = 0.15
    public static let maxPlotSuccessBonus: Double = 0.10

    /// Monthly discovery risk while building (starts once strength >= 25).
    public static let discoveryMinStrength: Double = 25.0
    public static let baseMonthlyDiscoveryAtMin: Double = 0.015
    public static let baseMonthlyDiscoveryAtMax: Double = 0.035
    public static let discoveryIntrigueStep: Double = 0.0015
    public static let minMonthlyDiscovery: Double = 0.003
    public static let maxMonthlyDiscovery: Double = 0.12
    /// Suspicion alert rolls at 2.5x discovery chance once strength >= 30.
    public static let suspicionMinStrength: Double = 30.0
    public static let suspicionMultiplier: Double = 2.5

    /// Penalties when a spy network is caught.
    public static let caughtNetworkLoss: Double = 25.0
    public static let caughtFreezeDays: Int = 180
    public static let caughtOpinionPenalty: Int = -25
    public static let caughtTrustPenalty: Int = -10

    /// Repeated spying Casus Belli: 2 catches within 10 years grants a 5-year Espionage CB.
    public static let strikesForCB: Int = 2
    public static let strikeWindowYears: Int = 10
    public static let cbDurationYears: Int = 5
    /// 50% less Aggressive Expansion in an Espionage punitive war.
    public static let cbAEMultiplier: Double = 0.50

    /// Active spy action costs and effects (owner's pick: balanced EU4 mix).
    public static let sabotageReputationCost: Double = 35.0
    public static let sabotageReputationPrestigeLoss: Double = 15.0
    public static let sabotageReputationNeighbourOpinion: Int = -20
    public static let sabotageReputationCooldownYears: Int = 3

    public static let backRebelsCost: Double = 45.0
    public static let backRebelsGoldCost: Double = 40.0
    public static let backRebelsProgressGain: Double = 30.0
    public static let backRebelsUnrestBoost: Double = 10.0
    public static let backRebelsUnrestYears: Int = 2
    public static let backRebelsMaxProvinces: Int = 3

    public static let sabotageBuildingCost: Double = 55.0
    public static let sabotageBuildingGoldCost: Double = 30.0

    public static let stealTechnologyCost: Double = 60.0
    public static let stealTechProgressShare: Double = 0.25
    public static let stealTechCooldownYears: Int = 5

    /// Action discovery chance tuning (15%–25% base, shifted by Spymasters).
    public static let actionDiscoveryIntrigueStep: Double = 0.01
    public static let minActionDiscovery: Double = 0.05
    public static let maxActionDiscovery: Double = 0.55
    public static let maxStoredIncidents: Int = 40
}

/// Struct-of-arrays table of active and decaying spy networks.
public struct SpyNetworkTable: Sendable, Equatable, Codable {
    public var owner: [CountryID] = []
    public var target: [CountryID] = []
    /// Network strength in 0...100.
    public var strength: [Double] = []
    /// True while consuming an active network slot and growing; false while decaying.
    public var building: [Bool] = []
    /// If non-nil and > current date, owner cannot resume building here until this date.
    public var frozenUntil: [GameDate?] = []
    /// True once target's Spymaster has picked up whispers of this network.
    public var suspectedByTarget: [Bool] = []
    public var startedDate: [GameDate] = []
    public var lastCaughtDate: [GameDate?] = []

    public init() {}

    public var count: Int { owner.count }

    @discardableResult
    public mutating func add(
        owner: CountryID,
        target: CountryID,
        strength: Double = 0.0,
        building: Bool = true,
        frozenUntil: GameDate? = nil,
        startedDate: GameDate
    ) -> Int {
        let idx = count
        self.owner.append(owner)
        self.target.append(target)
        self.strength.append(strength)
        self.building.append(building)
        self.frozenUntil.append(frozenUntil)
        self.suspectedByTarget.append(false)
        self.startedDate.append(startedDate)
        self.lastCaughtDate.append(nil)
        return idx
    }

    public func index(from owner: CountryID, in target: CountryID) -> Int? {
        for i in 0..<count where self.owner[i] == owner && self.target[i] == target {
            return i
        }
        return nil
    }

    public mutating func remove(at index: Int) {
        guard index >= 0 && index < count else { return }
        owner.remove(at: index)
        target.remove(at: index)
        strength.remove(at: index)
        building.remove(at: index)
        frozenUntil.remove(at: index)
        suspectedByTarget.remove(at: index)
        startedDate.remove(at: index)
        lastCaughtDate.remove(at: index)
    }
}

/// Struct-of-arrays table of caught spy incidents used to grant Espionage CBs.
public struct SpyStrikeTable: Sendable, Equatable, Codable {
    public var offender: [CountryID] = []
    public var victim: [CountryID] = []
    public var date: [GameDate] = []

    public init() {}

    public var count: Int { offender.count }

    public mutating func add(offender: CountryID, victim: CountryID, date: GameDate) {
        self.offender.append(offender)
        self.victim.append(victim)
        self.date.append(date)
    }

    public mutating func remove(at index: Int) {
        guard index >= 0 && index < count else { return }
        offender.remove(at: index)
        victim.remove(at: index)
        date.remove(at: index)
    }
}

/// Struct-of-arrays table of active Espionage Casus Belli grants.
public struct EspionageCBTable: Sendable, Equatable, Codable {
    /// The victim of spying (who holds the CB to declare war).
    public var victim: [CountryID] = []
    /// The spier (against whom the CB can be used).
    public var offender: [CountryID] = []
    public var expiry: [GameDate] = []

    public init() {}

    public var count: Int { victim.count }

    public mutating func grant(victim: CountryID, against offender: CountryID, until expiry: GameDate) {
        for i in 0..<count where self.victim[i] == victim && self.offender[i] == offender {
            if expiry > self.expiry[i] {
                self.expiry[i] = expiry
            }
            return
        }
        self.victim.append(victim)
        self.offender.append(offender)
        self.expiry.append(expiry)
    }

    public mutating func remove(at index: Int) {
        guard index >= 0 && index < count else { return }
        victim.remove(at: index)
        offender.remove(at: index)
        expiry.remove(at: index)
    }
}

/// Struct-of-arrays table of per-(owner, target, action) cooldowns.
public struct SpyCooldownTable: Sendable, Equatable, Codable {
    public var owner: [CountryID] = []
    public var target: [CountryID] = []
    public var action: [SpyActionKind] = []
    public var expiry: [GameDate] = []

    public init() {}

    public var count: Int { owner.count }

    public mutating func set(owner: CountryID, target: CountryID, action: SpyActionKind, until expiry: GameDate) {
        for i in 0..<count where self.owner[i] == owner && self.target[i] == target && self.action[i] == action {
            if expiry > self.expiry[i] { self.expiry[i] = expiry }
            return
        }
        self.owner.append(owner)
        self.target.append(target)
        self.action.append(action)
        self.expiry.append(expiry)
    }

    public func expiry(owner: CountryID, target: CountryID, action: SpyActionKind) -> GameDate? {
        for i in 0..<count where self.owner[i] == owner && self.target[i] == target && self.action[i] == action {
            return expiry[i]
        }
        return nil
    }

    public mutating func remove(at index: Int) {
        guard index >= 0 && index < count else { return }
        owner.remove(at: index)
        target.remove(at: index)
        action.remove(at: index)
        expiry.remove(at: index)
    }
}

/// Struct-of-arrays table of temporary spy-fomented unrest in provinces.
public struct SpyUnrestTable: Sendable, Equatable, Codable {
    public var province: [ProvinceID] = []
    public var points: [Double] = []
    public var expiry: [GameDate] = []

    public init() {}

    public var count: Int { province.count }

    public mutating func add(province: ProvinceID, points: Double, until expiry: GameDate) {
        for i in 0..<count where self.province[i] == province {
            self.points[i] = min(20.0, self.points[i] + points)
            if expiry > self.expiry[i] { self.expiry[i] = expiry }
            return
        }
        self.province.append(province)
        self.points.append(points)
        self.expiry.append(expiry)
    }

    public mutating func remove(at index: Int) {
        guard index >= 0 && index < count else { return }
        province.remove(at: index)
        points.remove(at: index)
        expiry.remove(at: index)
    }
}

/// Struct-of-arrays table of recent espionage incidents (for alerts and Spies screen).
public struct SpyIncidentTable: Sendable, Equatable, Codable {
    public var victim: [CountryID] = []
    /// Known offender if caught; nil if sabotage went uncaught.
    public var offender: [CountryID?] = []
    /// Action rawValue or "caught_building".
    public var kind: [String] = []
    public var date: [GameDate] = []
    public var summary: [String] = []

    public init() {}

    public var count: Int { victim.count }

    public mutating func append(
        victim: CountryID,
        offender: CountryID?,
        kind: String,
        date: GameDate,
        summary: String
    ) {
        self.victim.append(victim)
        self.offender.append(offender)
        self.kind.append(kind)
        self.date.append(date)
        self.summary.append(summary)
        if count > SpyModel.maxStoredIncidents {
            let drop = count - SpyModel.maxStoredIncidents
            self.victim.removeFirst(drop)
            self.offender.removeFirst(drop)
            self.kind.removeFirst(drop)
            self.date.removeFirst(drop)
            self.summary.removeFirst(drop)
        }
    }
}

/// Copy-on-write heap-backed espionage state stored on `World` (8 bytes inline).
public struct EspionageState: Sendable, Equatable, Codable {
    private final class Storage: @unchecked Sendable, Equatable, Codable {
        var networks = SpyNetworkTable()
        var strikes = SpyStrikeTable()
        var espionageCBs = EspionageCBTable()
        var cooldowns = SpyCooldownTable()
        var unrestEffects = SpyUnrestTable()
        var incidents = SpyIncidentTable()
        /// Dedicated deterministic RNG stream so spy rolls never perturb other systems.
        var rngState: UInt64 = 0
        var seeded: Bool = false
        var totalCaught: Int = 0
        var totalCBsGranted: Int = 0
        var totalActionsRun: Int = 0

        init() {}

        init(copying other: Storage) {
            self.networks = other.networks
            self.strikes = other.strikes
            self.espionageCBs = other.espionageCBs
            self.cooldowns = other.cooldowns
            self.unrestEffects = other.unrestEffects
            self.incidents = other.incidents
            self.rngState = other.rngState
            self.seeded = other.seeded
            self.totalCaught = other.totalCaught
            self.totalCBsGranted = other.totalCBsGranted
            self.totalActionsRun = other.totalActionsRun
        }

        static func == (lhs: Storage, rhs: Storage) -> Bool {
            if lhs === rhs { return true }
            return lhs.networks == rhs.networks
                && lhs.strikes == rhs.strikes
                && lhs.espionageCBs == rhs.espionageCBs
                && lhs.cooldowns == rhs.cooldowns
                && lhs.unrestEffects == rhs.unrestEffects
                && lhs.incidents == rhs.incidents
                && lhs.rngState == rhs.rngState
                && lhs.seeded == rhs.seeded
                && lhs.totalCaught == rhs.totalCaught
                && lhs.totalCBsGranted == rhs.totalCBsGranted
                && lhs.totalActionsRun == rhs.totalActionsRun
        }
    }

    private var storage = Storage()

    private mutating func ensureUnique() {
        if !isKnownUniquelyReferenced(&storage) {
            storage = Storage(copying: storage)
        }
    }

    public var networks: SpyNetworkTable {
        get { storage.networks }
        set { ensureUnique(); storage.networks = newValue }
    }

    public var strikes: SpyStrikeTable {
        get { storage.strikes }
        set { ensureUnique(); storage.strikes = newValue }
    }

    public var espionageCBs: EspionageCBTable {
        get { storage.espionageCBs }
        set { ensureUnique(); storage.espionageCBs = newValue }
    }

    public var cooldowns: SpyCooldownTable {
        get { storage.cooldowns }
        set { ensureUnique(); storage.cooldowns = newValue }
    }

    public var unrestEffects: SpyUnrestTable {
        get { storage.unrestEffects }
        set { ensureUnique(); storage.unrestEffects = newValue }
    }

    public var incidents: SpyIncidentTable {
        get { storage.incidents }
        set { ensureUnique(); storage.incidents = newValue }
    }

    public var rngState: UInt64 {
        get { storage.rngState }
        set { ensureUnique(); storage.rngState = newValue }
    }

    public var seeded: Bool {
        get { storage.seeded }
        set { ensureUnique(); storage.seeded = newValue }
    }

    public var totalCaught: Int {
        get { storage.totalCaught }
        set { ensureUnique(); storage.totalCaught = newValue }
    }

    public var totalCBsGranted: Int {
        get { storage.totalCBsGranted }
        set { ensureUnique(); storage.totalCBsGranted = newValue }
    }

    public var totalActionsRun: Int {
        get { storage.totalActionsRun }
        set { ensureUnique(); storage.totalActionsRun = newValue }
    }

    public init() {}
}

extension World {
    /// Espionage's dedicated RNG stream, split off `Simulation.random`
    /// without consuming numbers from the main or plot streams.
    public mutating func beginSpyRandom(_ random: GameRandom) -> GameRandom {
        if !spies.seeded {
            spies.rngState = random.rawState ^ 0x5B1E_1453_7D4F_A209
            spies.seeded = true
        }
        return GameRandom(seed: spies.rngState)
    }

    public mutating func endSpyRandom(_ rng: GameRandom) {
        spies.rngState = rng.rawState
    }
}
