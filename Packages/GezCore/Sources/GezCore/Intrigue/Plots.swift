import Foundation

/// Phase 23: CK3-style plots, secrets, hooks, prisoners, and exiles.
/// All bulk state is stored as struct-of-arrays for fast iteration and compact saves.

/// The five plot categories (with sway & seduce distinguished).
public enum PlotKind: String, CaseIterable, Sendable, Codable {
    case murder
    case claimThrone = "claim_throne"
    case nobleCoup = "noble_coup"
    case sway
    case seduce
    case blackmail

    public var displayName: String {
        switch self {
        case .murder: return "Murder"
        case .claimThrone: return "Claim Throne"
        case .nobleCoup: return "Noble Coup"
        case .sway: return "Sway"
        case .seduce: return "Seduce"
        case .blackmail: return "Blackmail"
        }
    }

    /// True for plots that are illegal/hostile and can be discovered and punished.
    public var isHostile: Bool {
        switch self {
        case .murder, .claimThrone, .nobleCoup, .blackmail:
            return true
        case .sway, .seduce:
            return false
        }
    }

    /// True if helpers (agents) can be recruited to boost progress.
    public var allowsHelpers: Bool {
        switch self {
        case .murder, .claimThrone, .nobleCoup:
            return true
        case .sway, .seduce, .blackmail:
            return false
        }
    }
}

/// Victim's punishment choice when a hostile plot is uncovered (owner's pick: balanced CK3 trade-offs).
public enum PlotPunishment: String, CaseIterable, Sendable, Codable {
    case imprison
    case execute
    case exile
    case forgive

    public var displayName: String {
        switch self {
        case .imprison: return "Imprison"
        case .execute: return "Execute"
        case .exile: return "Exile"
        case .forgive: return "Forgive"
        }
    }
}

/// Secrets a character can hold (from actual deeds or uncovered by a Spymaster).
public enum SecretKind: String, CaseIterable, Sendable, Codable {
    case murderer
    case adulterer
    case conspirator
    case illegitimate
    case heretic
    case embezzler

    public var displayName: String {
        switch self {
        case .murderer: return "Secret Murderer"
        case .adulterer: return "Secret Affair"
        case .conspirator: return "Conspirator"
        case .illegitimate: return "Illegitimate Birth"
        case .heretic: return "Secret Heretic"
        case .embezzler: return "Embezzler"
        }
    }
}

/// Ways a holder can spend a blackmail Hook on a target.
public enum HookUse: String, CaseIterable, Sendable, Codable {
    case demandGold = "demand_gold"
    case abandonPlot = "abandon_plot"
    case forceJoinPlot = "force_join_plot"
}

/// Tuning constants for Phase 23 plots (owner's picks: measured CK3 pace,
/// real deeds + Spymaster digging, balanced punishments, standard Spymaster odds).
public enum PlotModel {
    /// Monthly progress base (%) — ~16–24 months typical.
    public static let baseMonthlyProgress: Double = 4.5
    public static let intrigueProgressStep: Double = 0.35
    public static let minMonthlyProgress: Double = 1.5
    public static let maxMonthlyProgress: Double = 16.0
    public static let helperBaseProgress: Double = 1.5
    public static let helperIntrigueProgress: Double = 0.22

    /// Starting secrecy (0–100) and per-helper secrecy cost.
    public static let baseSecrecy: Double = 85.0
    public static let helperSecrecyCost: Double = 7.0
    public static let minSecrecy: Double = 5.0
    public static let maxSecrecy: Double = 95.0

    /// Monthly discovery chance = (100 - secrecy) * discoveryScale (modified by Spymaster defense).
    public static let discoveryScale: Double = 0.0018
    /// Spymaster on home defense (not digging abroad) boosts detection by 20%.
    public static let homeDefenseBonus: Double = 1.20
    /// Suspicion warning triggers at this multiple of the discovery chance once progress >= 25%.
    public static let suspicionMultiplier: Double = 2.5
    public static let suspicionMinProgress: Double = 25.0

    /// Success odds at 100% progress (measured CK3 pace: capped at 85%).
    public static let baseSuccessChance: Double = 0.45
    public static let intrigueSuccessStep: Double = 0.025
    public static let helperSuccessBonus: Double = 0.08
    public static let maxHelperSuccessBonus: Double = 0.30
    public static let minSuccessChance: Double = 0.10
    public static let maxSuccessChance: Double = 0.85

    /// Bribe cost in ducats to sweeten a helper invitation.
    public static let bribeGoldCost: Double = 25.0
    public static let bribeAcceptanceBonus: Int = 30

    /// Maximum active plots a single character can lead at once.
    public static let maxPlotsPerPlotter: Int = 2
    /// Maximum helpers per plot.
    public static let maxHelpersPerPlot: Int = 5

    /// Spymaster digging monthly base chance + per-intrigue bonus.
    public static let digBaseChance: Double = 0.04
    public static let digIntrigueStep: Double = 0.006

    /// Hook duration in years and extortion amount.
    public static let hookDurationYears: Int = 10
    public static let hookGoldDemand: Double = 50.0

    /// Punishment effects (balanced CK3 trade-offs).
    public static let executePrestigeGain: Double = 5.0
    public static let executeDynastyOpinion: Int = -20
    public static let executeKindJustFavour: Int = -15
    public static let exileFamilyOpinion: Int = -5
    public static let forgivePrestigeGain: Double = 5.0
    public static let forgiveOpinionGain: Int = 15

    /// Sway / Seduce rewards.
    public static let swayFavourGain: Int = 20
    public static let swayOpinionGain: Int = 20
    public static let seduceFavourGain: Int = 35
    public static let seduceOpinionGain: Int = 25
}

/// Struct-of-arrays table of all active and recently ended plots.
public struct PlotTable: Sendable, Codable, Equatable {
    public var id: [Int] = []
    public var kind: [PlotKind] = []
    public var plotter: [CharacterID] = []
    public var plotterCountry: [CountryID] = []
    public var target: [CharacterID] = []
    public var targetCountry: [CountryID] = []
    public var helpers: [[CharacterID]] = []
    public var progress: [Double] = []
    public var secrecy: [Double] = []
    public var startDate: [GameDate] = []
    public var active: [Bool] = []
    /// True when the target's Spymaster has picked up whispers (warning alert).
    public var suspectedByTarget: [Bool] = []
    public var discovered: [Bool] = []

    public init() {}

    public var count: Int { id.count }

    @discardableResult
    public mutating func add(
        id: Int,
        kind: PlotKind,
        plotter: CharacterID,
        plotterCountry: CountryID,
        target: CharacterID,
        targetCountry: CountryID,
        secrecy: Double,
        startDate: GameDate
    ) -> Int {
        let idx = count
        self.id.append(id)
        self.kind.append(kind)
        self.plotter.append(plotter)
        self.plotterCountry.append(plotterCountry)
        self.target.append(target)
        self.targetCountry.append(targetCountry)
        self.helpers.append([])
        self.progress.append(0.0)
        self.secrecy.append(secrecy)
        self.startDate.append(startDate)
        self.active.append(true)
        self.suspectedByTarget.append(false)
        self.discovered.append(false)
        return idx
    }

    public func index(ofPlotID plotID: Int) -> Int? {
        id.firstIndex(of: plotID)
    }
}

/// Struct-of-arrays table of character secrets.
public struct SecretTable: Sendable, Codable, Equatable {
    public var id: [Int] = []
    public var owner: [CharacterID] = []
    public var kind: [SecretKind] = []
    public var relatedCharacter: [CharacterID?] = []
    public var knownBy: [Set<CountryID>] = []
    public var exposed: [Bool] = []
    public var createdDate: [GameDate] = []

    public init() {}

    public var count: Int { id.count }

    @discardableResult
    public mutating func add(
        id: Int,
        owner: CharacterID,
        kind: SecretKind,
        relatedCharacter: CharacterID? = nil,
        knownBy: Set<CountryID> = [],
        createdDate: GameDate
    ) -> Int {
        let idx = count
        self.id.append(id)
        self.owner.append(owner)
        self.kind.append(kind)
        self.relatedCharacter.append(relatedCharacter)
        self.knownBy.append(knownBy)
        self.exposed.append(false)
        self.createdDate.append(createdDate)
        return idx
    }

    public func index(ofSecretID secretID: Int) -> Int? {
        id.firstIndex(of: secretID)
    }
}

/// Struct-of-arrays table of blackmail hooks.
public struct HookTable: Sendable, Codable, Equatable {
    public var id: [Int] = []
    public var holder: [CharacterID] = []
    public var holderCountry: [CountryID] = []
    public var target: [CharacterID] = []
    public var secretID: [Int?] = []
    public var expiry: [GameDate] = []
    public var used: [Bool] = []

    public init() {}

    public var count: Int { id.count }

    @discardableResult
    public mutating func add(
        id: Int,
        holder: CharacterID,
        holderCountry: CountryID,
        target: CharacterID,
        secretID: Int?,
        expiry: GameDate
    ) -> Int {
        let idx = count
        self.id.append(id)
        self.holder.append(holder)
        self.holderCountry.append(holderCountry)
        self.target.append(target)
        self.secretID.append(secretID)
        self.expiry.append(expiry)
        self.used.append(false)
        return idx
    }

    public func index(ofHookID hookID: Int) -> Int? {
        id.firstIndex(of: hookID)
    }
}

/// Struct-of-arrays table of imprisoned characters.
public struct PrisonerTable: Sendable, Codable, Equatable {
    public var character: [CharacterID] = []
    public var jailer: [CountryID] = []
    public var imprisonedDate: [GameDate] = []
    public var reason: [String] = []
    public var active: [Bool] = []

    public init() {}

    public var count: Int { character.count }

    public mutating func imprison(_ ch: CharacterID, by jailer: CountryID, date: GameDate, reason: String) {
        for i in 0..<count where character[i] == ch && active[i] {
            self.jailer[i] = jailer
            self.imprisonedDate[i] = date
            self.reason[i] = reason
            return
        }
        character.append(ch)
        self.jailer.append(jailer)
        imprisonedDate.append(date)
        self.reason.append(reason)
        active.append(true)
    }

    public mutating func release(_ ch: CharacterID) {
        for i in 0..<count where character[i] == ch && active[i] {
            active[i] = false
        }
    }

    public func isImprisoned(_ ch: CharacterID) -> Bool {
        for i in 0..<count where character[i] == ch && active[i] {
            return true
        }
        return false
    }

    public func jailer(of ch: CharacterID) -> CountryID? {
        for i in 0..<count where character[i] == ch && active[i] {
            return jailer[i]
        }
        return nil
    }
}

/// Struct-of-arrays table of exiled characters.
public struct ExileTable: Sendable, Codable, Equatable {
    public var character: [CharacterID] = []
    public var fromCountry: [CountryID] = []
    public var hostCountry: [CountryID?] = []
    public var exiledDate: [GameDate] = []
    public var reason: [String] = []

    public init() {}

    public var count: Int { character.count }

    public mutating func add(
        character: CharacterID,
        fromCountry: CountryID,
        hostCountry: CountryID?,
        date: GameDate,
        reason: String
    ) {
        self.character.append(character)
        self.fromCountry.append(fromCountry)
        self.hostCountry.append(hostCountry)
        self.exiledDate.append(date)
        self.reason.append(reason)
    }

    public func isExiled(_ ch: CharacterID, from country: CountryID) -> Bool {
        for i in 0..<count where character[i] == ch && fromCountry[i] == country {
            return true
        }
        return false
    }

    public func isExiled(_ ch: CharacterID) -> Bool {
        character.contains(ch)
    }
}

/// A discovered hostile plot awaiting the victim's punishment choice.
public struct PendingPlotDiscovery: Sendable, Codable, Equatable, Identifiable {
    public var id: Int
    public var plotID: Int
    public var plotKind: PlotKind
    public var plotter: CharacterID
    public var plotterCountry: CountryID
    public var victim: CharacterID
    public var victimCountry: CountryID
    public var helpers: [CharacterID]
    public var discoveredDate: GameDate

    public init(
        id: Int,
        plotID: Int,
        plotKind: PlotKind,
        plotter: CharacterID,
        plotterCountry: CountryID,
        victim: CharacterID,
        victimCountry: CountryID,
        helpers: [CharacterID],
        discoveredDate: GameDate
    ) {
        self.id = id
        self.plotID = plotID
        self.plotKind = plotKind
        self.plotter = plotter
        self.plotterCountry = plotterCountry
        self.victim = victim
        self.victimCountry = victimCountry
        self.helpers = helpers
        self.discoveredDate = discoveredDate
    }
}

/// All intrigue state stored on `World` and saved in format v7+ (copy-on-write heap storage, 8 bytes inline).
public struct IntrigueState: Sendable, Codable, Equatable {
    private final class Storage: @unchecked Sendable, Codable, Equatable {
        var rngState: UInt64 = 0
        var seeded: Bool = false

        var nextPlotID: Int = 1
        var nextSecretID: Int = 1
        var nextHookID: Int = 1
        var nextDiscoveryID: Int = 1

        var plots = PlotTable()
        var secrets = SecretTable()
        var hooks = HookTable()
        var prisoners = PrisonerTable()
        var exiles = ExileTable()

        var pendingDiscoveries: [PendingPlotDiscovery] = []
        var spymasterDigTarget: [CountryID?] = []

        var totalPlotsStarted: Int = 0
        var totalPlotsSucceeded: Int = 0
        var totalPlotsDiscovered: Int = 0
        var totalRulersMurdered: Int = 0
        var totalCoupsSucceeded: Int = 0

        init() {}

        init(copying other: Storage) {
            self.rngState = other.rngState
            self.seeded = other.seeded
            self.nextPlotID = other.nextPlotID
            self.nextSecretID = other.nextSecretID
            self.nextHookID = other.nextHookID
            self.nextDiscoveryID = other.nextDiscoveryID
            self.plots = other.plots
            self.secrets = other.secrets
            self.hooks = other.hooks
            self.prisoners = other.prisoners
            self.exiles = other.exiles
            self.pendingDiscoveries = other.pendingDiscoveries
            self.spymasterDigTarget = other.spymasterDigTarget
            self.totalPlotsStarted = other.totalPlotsStarted
            self.totalPlotsSucceeded = other.totalPlotsSucceeded
            self.totalPlotsDiscovered = other.totalPlotsDiscovered
            self.totalRulersMurdered = other.totalRulersMurdered
            self.totalCoupsSucceeded = other.totalCoupsSucceeded
        }

        static func == (lhs: Storage, rhs: Storage) -> Bool {
            if lhs === rhs { return true }
            return lhs.rngState == rhs.rngState
                && lhs.seeded == rhs.seeded
                && lhs.nextPlotID == rhs.nextPlotID
                && lhs.nextSecretID == rhs.nextSecretID
                && lhs.nextHookID == rhs.nextHookID
                && lhs.nextDiscoveryID == rhs.nextDiscoveryID
                && lhs.plots == rhs.plots
                && lhs.secrets == rhs.secrets
                && lhs.hooks == rhs.hooks
                && lhs.prisoners == rhs.prisoners
                && lhs.exiles == rhs.exiles
                && lhs.pendingDiscoveries == rhs.pendingDiscoveries
                && lhs.spymasterDigTarget == rhs.spymasterDigTarget
                && lhs.totalPlotsStarted == rhs.totalPlotsStarted
                && lhs.totalPlotsSucceeded == rhs.totalPlotsSucceeded
                && lhs.totalPlotsDiscovered == rhs.totalPlotsDiscovered
                && lhs.totalRulersMurdered == rhs.totalRulersMurdered
                && lhs.totalCoupsSucceeded == rhs.totalCoupsSucceeded
        }
    }

    private var storage = Storage()

    private mutating func ensureUnique() {
        if !isKnownUniquelyReferenced(&storage) {
            storage = Storage(copying: storage)
        }
    }

    /// Separate RNG stream for plots so other systems' luck never shifts.
    public var rngState: UInt64 {
        get { storage.rngState }
        set { ensureUnique(); storage.rngState = newValue }
    }
    public var seeded: Bool {
        get { storage.seeded }
        set { ensureUnique(); storage.seeded = newValue }
    }

    public var nextPlotID: Int {
        get { storage.nextPlotID }
        set { ensureUnique(); storage.nextPlotID = newValue }
    }
    public var nextSecretID: Int {
        get { storage.nextSecretID }
        set { ensureUnique(); storage.nextSecretID = newValue }
    }
    public var nextHookID: Int {
        get { storage.nextHookID }
        set { ensureUnique(); storage.nextHookID = newValue }
    }
    public var nextDiscoveryID: Int {
        get { storage.nextDiscoveryID }
        set { ensureUnique(); storage.nextDiscoveryID = newValue }
    }

    public var plots: PlotTable {
        get { storage.plots }
        set { ensureUnique(); storage.plots = newValue }
    }
    public var secrets: SecretTable {
        get { storage.secrets }
        set { ensureUnique(); storage.secrets = newValue }
    }
    public var hooks: HookTable {
        get { storage.hooks }
        set { ensureUnique(); storage.hooks = newValue }
    }
    public var prisoners: PrisonerTable {
        get { storage.prisoners }
        set { ensureUnique(); storage.prisoners = newValue }
    }
    public var exiles: ExileTable {
        get { storage.exiles }
        set { ensureUnique(); storage.exiles = newValue }
    }

    /// Unresolved "found out" events waiting for a human victim's punishment choice.
    public var pendingDiscoveries: [PendingPlotDiscovery] {
        get { storage.pendingDiscoveries }
        set { ensureUnique(); storage.pendingDiscoveries = newValue }
    }

    /// Per-country Spymaster secret-digging target (nil = home defense).
    public var spymasterDigTarget: [CountryID?] {
        get { storage.spymasterDigTarget }
        set { ensureUnique(); storage.spymasterDigTarget = newValue }
    }

    /// Balance & chronicle telemetry.
    public var totalPlotsStarted: Int {
        get { storage.totalPlotsStarted }
        set { ensureUnique(); storage.totalPlotsStarted = newValue }
    }
    public var totalPlotsSucceeded: Int {
        get { storage.totalPlotsSucceeded }
        set { ensureUnique(); storage.totalPlotsSucceeded = newValue }
    }
    public var totalPlotsDiscovered: Int {
        get { storage.totalPlotsDiscovered }
        set { ensureUnique(); storage.totalPlotsDiscovered = newValue }
    }
    public var totalRulersMurdered: Int {
        get { storage.totalRulersMurdered }
        set { ensureUnique(); storage.totalRulersMurdered = newValue }
    }
    public var totalCoupsSucceeded: Int {
        get { storage.totalCoupsSucceeded }
        set { ensureUnique(); storage.totalCoupsSucceeded = newValue }
    }

    public init() {}

    public mutating func resize(countries: Int) {
        ensureUnique()
        if storage.spymasterDigTarget.count < countries {
            storage.spymasterDigTarget.append(contentsOf: repeatElement(nil, count: countries - storage.spymasterDigTarget.count))
        }
    }
}

extension World {
    /// Plots' own deterministic RNG stream: split off the game's stream the first time
    /// (reading its state uses up none of its numbers), then carried on month to month.
    mutating func beginPlotRandom(_ random: GameRandom) -> GameRandom {
        if !intrigue.seeded {
            intrigue.rngState = random.rawState ^ 0x7A3B_91C4_E5F2_8D17
            intrigue.seeded = true
        }
        return GameRandom(seed: intrigue.rngState)
    }

    mutating func endPlotRandom(_ rng: GameRandom) {
        intrigue.rngState = rng.rawState
    }
}
