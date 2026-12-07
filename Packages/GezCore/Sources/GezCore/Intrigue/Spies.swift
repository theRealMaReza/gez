import Foundation

/// Phase 24: Spy networks, espionage actions, discovery strikes, and Espionage Casus Belli.
/// All bulk state is stored as struct-of-arrays inside a copy-on-write heap container
/// (8 bytes inline on `World`) for fast iteration, compact saves, and small stack frames.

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

/// Copy-on-write heap-backed espionage state stored on `World` (8 bytes inline).
public struct EspionageState: Sendable, Equatable, Codable {
    private final class Storage: @unchecked Sendable, Equatable, Codable {
        var networks = SpyNetworkTable()
        var strikes = SpyStrikeTable()
        var espionageCBs = EspionageCBTable()
        /// Dedicated deterministic RNG stream so spy rolls never perturb other systems.
        var rngState: UInt64 = 0
        var seeded: Bool = false
        var totalCaught: Int = 0
        var totalCBsGranted: Int = 0

        init() {}

        init(copying other: Storage) {
            self.networks = other.networks
            self.strikes = other.strikes
            self.espionageCBs = other.espionageCBs
            self.rngState = other.rngState
            self.seeded = other.seeded
            self.totalCaught = other.totalCaught
            self.totalCBsGranted = other.totalCBsGranted
        }

        static func == (lhs: Storage, rhs: Storage) -> Bool {
            if lhs === rhs { return true }
            return lhs.networks == rhs.networks
                && lhs.strikes == rhs.strikes
                && lhs.espionageCBs == rhs.espionageCBs
                && lhs.rngState == rhs.rngState
                && lhs.seeded == rhs.seeded
                && lhs.totalCaught == rhs.totalCaught
                && lhs.totalCBsGranted == rhs.totalCBsGranted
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
