import Foundation

/// Side of a war for Great Power intervention.
public enum WarSide: Int, CaseIterable, Sendable, Equatable, Codable {
    case attacker = 0
    case defender = 1

    public var displayName: String {
        switch self {
        case .attacker: return "Attackers"
        case .defender: return "Defenders"
        }
    }
}

/// Constants and pure formulas for the Phase 25 Great Powers system (EU5 + EU4 mix).
public enum GreatPowerRules {
    /// Number of Great Power seats.
    public static let maxGreatPowers = 8
    /// Grace period in months (5 years) after falling out of the top 8.
    public static let gracePeriodMonths = 60
    /// Prestige lost by a Great Power that declines (or lets expire) a call to arms.
    public static let dishonorCallPrestigePenalty = 25.0
    /// Days a human player has to answer a pending call to arms before it counts as declined.
    public static let callToArmsTimeoutDays = 60
    /// Minimum war score (25%) for a Great Power to intervene against a Great Power bullying a smaller realm.
    public static let bullyInterventionMinWarScore = 0.25
    /// Weight of subject development counted toward an overlord's Great Power score.
    public static let subjectDevelopmentWeight = 0.5
    /// Score points per 1,000 soldiers in standing/raised armies.
    public static let armyScorePerThousand = 1.5
    /// Score points per ducat of monthly income.
    public static let incomeScoreMultiplier = 2.0
    /// Score points per total technology level (ADM + DIP + MIL).
    public static let techScorePerLevel = 8.0
    /// Opinion boost from the rescued war leader when a Great Power intervenes.
    public static let interventionOpinionBoost = 25
    /// Maximum total Great Powers in a war before AI stops considering further interventions.
    public static let aiMaxGreatPowersInWar = 3
    /// Monthly probability for an eligible AI Great Power to intervene when hostile to the enemy leader.
    public static let aiMonthlyInterventionChance = 0.12

    /// Extra diplomats perk: #1–#4 get +2, #5–#8 get +1.
    public static func diplomatBonus(forRank rank: Int?) -> Int {
        guard let r = rank, r >= 1 && r <= maxGreatPowers else { return 0 }
        return r <= 4 ? 2 : 1
    }

    /// Monthly prestige perk: scales from +0.50/mo at #1 down to +0.15/mo at #8.
    public static func monthlyPrestige(forRank rank: Int?) -> Double {
        guard let r = rank, r >= 1 && r <= maxGreatPowers else { return 0.0 }
        return 0.50 - Double(r - 1) * 0.05
    }

    /// Stronger say in peace (accept meter): +10 vs non-Great Powers, +5 vs lower-ranked Great Powers.
    public static func peaceAcceptBonus(winnerRank: Int?, loserRank: Int?) -> Int {
        guard let wr = winnerRank, wr >= 1 && wr <= maxGreatPowers else { return 0 }
        guard let lr = loserRank, lr >= 1 && lr <= maxGreatPowers else { return 10 }
        return wr < lr ? 5 : 0
    }

    /// Stronger say in peace (war score cost): 15% cheaper for #1–#3 and 10% cheaper for #4–#8 vs non-Great Powers.
    public static func peaceCostMultiplier(winnerRank: Int?, loserRank: Int?) -> Double {
        guard let wr = winnerRank, wr >= 1 && wr <= maxGreatPowers else { return 1.0 }
        guard loserRank == nil else { return 1.0 }
        return wr <= 3 ? 0.85 : 0.90
    }
}

/// Breakdown of one country's Great Power standing for UI and queries.
public struct GreatPowerEntry: Sendable, Equatable {
    public var country: CountryID
    public var rank: Int            // 1...8 for current top 8, 0 if only in grace period
    public var effectiveRank: Int   // 1...8 (8 during grace period)
    public var totalScore: Double
    public var devScore: Double
    public var armyScore: Double
    public var incomeScore: Double
    public var techScore: Double
    public var graceMonthsLeft: Int
    public var diplomatBonus: Int
    public var monthlyPrestige: Double

    public var isInGracePeriod: Bool { rank == 0 && graceMonthsLeft > 0 }
}

/// Validation result for Great Power war intervention.
public enum InterventionValidation: Sendable, Equatable {
    case valid(reason: String)
    case invalid(reason: String)

    public var isValid: Bool {
        if case .valid = self { return true }
        return false
    }
}

/// A war in which a Great Power can currently intervene.
public struct AvailableIntervention: Sendable, Equatable {
    public var warID: String
    public var warName: String
    public var side: WarSide
    public var allyLeader: CountryID
    public var enemyLeader: CountryID
    public var reason: String
}

/// Struct-of-arrays Great Power state stored on `World` and persisted in saves.
/// Uses copy-on-write heap storage so `World` and `SaveSnapshot` stay compact on small worker stacks.
public struct GreatPowersState: Sendable, Equatable, Codable {
    private final class Storage: @unchecked Sendable, Equatable, Codable {
        var scores: [Double] = []
        var devScores: [Double] = []
        var armyScores: [Double] = []
        var incomeScores: [Double] = []
        var techScores: [Double] = []
        var rank: [Int] = []
        var graceMonthsLeft: [Int] = []
        var topEight: [CountryID] = []
        var scoreBonus: [Double] = []

        init() {}

        init(copying other: Storage) {
            self.scores = other.scores
            self.devScores = other.devScores
            self.armyScores = other.armyScores
            self.incomeScores = other.incomeScores
            self.techScores = other.techScores
            self.rank = other.rank
            self.graceMonthsLeft = other.graceMonthsLeft
            self.topEight = other.topEight
            self.scoreBonus = other.scoreBonus
        }

        static func == (lhs: Storage, rhs: Storage) -> Bool {
            if lhs === rhs { return true }
            return lhs.scores == rhs.scores
                && lhs.devScores == rhs.devScores
                && lhs.armyScores == rhs.armyScores
                && lhs.incomeScores == rhs.incomeScores
                && lhs.techScores == rhs.techScores
                && lhs.rank == rhs.rank
                && lhs.graceMonthsLeft == rhs.graceMonthsLeft
                && lhs.topEight == rhs.topEight
                && lhs.scoreBonus == rhs.scoreBonus
        }
    }

    private var storage = Storage()

    private mutating func ensureUnique() {
        if !isKnownUniquelyReferenced(&storage) {
            storage = Storage(copying: storage)
        }
    }

    /// Per-country total Great Power score.
    public var scores: [Double] {
        get { storage.scores }
        set { ensureUnique(); storage.scores = newValue }
    }
    /// Per-country development component (own dev + 50% of subjects' dev).
    public var devScores: [Double] {
        get { storage.devScores }
        set { ensureUnique(); storage.devScores = newValue }
    }
    /// Per-country army component.
    public var armyScores: [Double] {
        get { storage.armyScores }
        set { ensureUnique(); storage.armyScores = newValue }
    }
    /// Per-country monthly income component.
    public var incomeScores: [Double] {
        get { storage.incomeScores }
        set { ensureUnique(); storage.incomeScores = newValue }
    }
    /// Per-country technology component.
    public var techScores: [Double] {
        get { storage.techScores }
        set { ensureUnique(); storage.techScores = newValue }
    }
    /// Per-country current top-8 rank (1...8), or 0 if outside the top 8.
    public var rank: [Int] {
        get { storage.rank }
        set { ensureUnique(); storage.rank = newValue }
    }
    /// Per-country remaining grace period months (1...60) after dropping out of the top 8.
    public var graceMonthsLeft: [Int] {
        get { storage.graceMonthsLeft }
        set { ensureUnique(); storage.graceMonthsLeft = newValue }
    }
    /// Ordered list of the current top 8 Great Powers (highest score first).
    public var topEight: [CountryID] {
        get { storage.topEight }
        set { ensureUnique(); storage.topEight = newValue }
    }
    /// Per-country flat score offset (0 by default; set via Phase 26 console).
    public var scoreBonus: [Double] {
        get { storage.scoreBonus }
        set { ensureUnique(); storage.scoreBonus = newValue }
    }

    public init() {}

    /// Ensures all per-country arrays have length `countries`.
    public mutating func resize(countries count: Int) {
        ensureUnique()
        if storage.scores.count < count { storage.scores.append(contentsOf: repeatElement(0.0, count: count - storage.scores.count)) }
        else if storage.scores.count > count { storage.scores.removeLast(storage.scores.count - count) }

        if storage.devScores.count < count { storage.devScores.append(contentsOf: repeatElement(0.0, count: count - storage.devScores.count)) }
        else if storage.devScores.count > count { storage.devScores.removeLast(storage.devScores.count - count) }

        if storage.armyScores.count < count { storage.armyScores.append(contentsOf: repeatElement(0.0, count: count - storage.armyScores.count)) }
        else if storage.armyScores.count > count { storage.armyScores.removeLast(storage.armyScores.count - count) }

        if storage.incomeScores.count < count { storage.incomeScores.append(contentsOf: repeatElement(0.0, count: count - storage.incomeScores.count)) }
        else if storage.incomeScores.count > count { storage.incomeScores.removeLast(storage.incomeScores.count - count) }

        if storage.techScores.count < count { storage.techScores.append(contentsOf: repeatElement(0.0, count: count - storage.techScores.count)) }
        else if storage.techScores.count > count { storage.techScores.removeLast(storage.techScores.count - count) }

        if storage.rank.count < count { storage.rank.append(contentsOf: repeatElement(0, count: count - storage.rank.count)) }
        else if storage.rank.count > count { storage.rank.removeLast(storage.rank.count - count) }

        if storage.graceMonthsLeft.count < count { storage.graceMonthsLeft.append(contentsOf: repeatElement(0, count: count - storage.graceMonthsLeft.count)) }
        else if storage.graceMonthsLeft.count > count { storage.graceMonthsLeft.removeLast(storage.graceMonthsLeft.count - count) }

        if storage.scoreBonus.count < count { storage.scoreBonus.append(contentsOf: repeatElement(0.0, count: count - storage.scoreBonus.count)) }
        else if storage.scoreBonus.count > count { storage.scoreBonus.removeLast(storage.scoreBonus.count - count) }
    }

    /// True if `country` currently holds Great Power status (either in the top 8 or in its 5-year grace period).
    public func isGreatPower(_ country: CountryID) -> Bool {
        let idx = country.index
        guard idx >= 0 && idx < rank.count else { return false }
        return rank[idx] > 0 || graceMonthsLeft[idx] > 0
    }

    /// Effective Great Power rank (1...8), or `nil` if not a Great Power.
    /// Countries in their 5-year grace period keep rank 8 perks until they return or grace expires.
    public func effectiveRank(_ country: CountryID) -> Int? {
        let idx = country.index
        guard idx >= 0 && idx < rank.count else { return nil }
        if rank[idx] > 0 { return rank[idx] }
        if graceMonthsLeft[idx] > 0 { return GreatPowerRules.maxGreatPowers }
        return nil
    }

    /// Current score for `country`.
    public func score(of country: CountryID) -> Double {
        let idx = country.index
        guard idx >= 0 && idx < scores.count else { return 0.0 }
        return scores[idx]
    }

    /// Returns the ordered list of Great Powers (top 8 first, followed by any realms still in grace period).
    public func entries() -> [GreatPowerEntry] {
        var result: [GreatPowerEntry] = []
        result.reserveCapacity(topEight.count + 2)
        for c in topEight {
            let i = c.index
            guard i >= 0 && i < rank.count else { continue }
            let r = rank[i]
            let eff = r > 0 ? r : GreatPowerRules.maxGreatPowers
            result.append(GreatPowerEntry(
                country: c,
                rank: r,
                effectiveRank: eff,
                totalScore: scores[i],
                devScore: devScores[i],
                armyScore: armyScores[i],
                incomeScore: incomeScores[i],
                techScore: techScores[i],
                graceMonthsLeft: graceMonthsLeft[i],
                diplomatBonus: GreatPowerRules.diplomatBonus(forRank: eff),
                monthlyPrestige: GreatPowerRules.monthlyPrestige(forRank: eff)
            ))
        }
        // Any realms outside the top 8 still in their 5-year grace period
        var graceIndices: [Int] = []
        for i in 0..<rank.count where rank[i] == 0 && graceMonthsLeft[i] > 0 {
            graceIndices.append(i)
        }
        graceIndices.sort {
            if scores[$0] != scores[$1] { return scores[$0] > scores[$1] }
            return $0 < $1
        }
        for i in graceIndices {
            let eff = GreatPowerRules.maxGreatPowers
            result.append(GreatPowerEntry(
                country: CountryID(i),
                rank: 0,
                effectiveRank: eff,
                totalScore: scores[i],
                devScore: devScores[i],
                armyScore: armyScores[i],
                incomeScore: incomeScores[i],
                techScore: techScores[i],
                graceMonthsLeft: graceMonthsLeft[i],
                diplomatBonus: GreatPowerRules.diplomatBonus(forRank: eff),
                monthlyPrestige: GreatPowerRules.monthlyPrestige(forRank: eff)
            ))
        }
        return result
    }
}

/// A call to arms waiting for a human player to accept or decline.
public struct PendingCallToArms: Sendable, Equatable, Codable {
    public var warID: String
    public var caller: CountryID
    public var ally: CountryID
    public var isDefensive: Bool
    public var sentDate: GameDate
    public var expiresDate: GameDate

    public init(
        warID: String,
        caller: CountryID,
        ally: CountryID,
        isDefensive: Bool,
        sentDate: GameDate,
        expiresDate: GameDate
    ) {
        self.warID = warID
        self.caller = caller
        self.ally = ally
        self.isDefensive = isDefensive
        self.sentDate = sentDate
        self.expiresDate = expiresDate
    }
}
