import Foundation

/// Combat phase of an active field battle, alternating every 3 days.
public enum BattlePhase: String, Sendable, Codable, CaseIterable {
    case fire
    case shock

    public var displayName: String {
        switch self {
        case .fire:  return "Fire"
        case .shock: return "Shock"
        }
    }
}

/// Accumulated casualties of one home province by social class during an active battle.
public struct ProvinceClassLoss: Sendable, Equatable, Codable {
    public var province: ProvinceID
    public var peasants: Int
    public var nobles: Int
    public var burghers: Int

    public init(province: ProvinceID, peasants: Int = 0, nobles: Int = 0, burghers: Int = 0) {
        self.province = province
        self.peasants = peasants
        self.nobles = nobles
        self.burghers = burghers
    }
}

/// An ongoing multi-day field battle taking place in a province.
public struct Battle: Sendable, Identifiable, Equatable, Codable {
    public var id: String
    public var province: ProvinceID
    public var startDate: GameDate
    public var dayCount: Int
    /// Armies fighting on the attacking (invading) side.
    public var attackers: [ArmyID]
    /// Armies fighting on the defending side.
    public var defenders: [ArmyID]
    /// Primary commanding country for each side.
    public var attackerCountry: CountryID
    public var defenderCountry: CountryID
    public var currentPhase: BattlePhase
    public var phaseDay: Int
    /// True if attacking forces crossed a major river into this province.
    public var isRiverCrossing: Bool
    /// True if attacking forces disembarked from ships into hostile battle (`-2` roll penalty).
    public var isAmphibiousLanding: Bool
    public var attackerInitialMen: Int
    public var defenderInitialMen: Int
    public var attackerLosses: Int
    public var defenderLosses: Int
    /// Current 0...9 commander dice rolls for the active 3-day phase.
    public var attackerDiceRoll: Int
    public var defenderDiceRoll: Int
    /// Per-province class casualties accumulated by attacking non-mercenary regiments.
    public var attackerCasualties: [ProvinceClassLoss]
    /// Per-province class casualties accumulated by defending non-mercenary regiments.
    public var defenderCasualties: [ProvinceClassLoss]
    /// Maximum regiments each side can field in its front row (set by terrain & military tech).
    public var frontlineWidth: Int
    /// True if the attacking side's front line wrapped around the defender's flanks at any point.
    public var attackerFlanked: Bool
    /// True if the defending side's front line wrapped around the attacker's flanks at any point.
    public var defenderFlanked: Bool

    public init(
        id: String,
        province: ProvinceID,
        startDate: GameDate,
        dayCount: Int = 0,
        attackers: [ArmyID],
        defenders: [ArmyID],
        attackerCountry: CountryID,
        defenderCountry: CountryID,
        currentPhase: BattlePhase = .fire,
        phaseDay: Int = 1,
        isRiverCrossing: Bool = false,
        isAmphibiousLanding: Bool = false,
        attackerInitialMen: Int,
        defenderInitialMen: Int,
        attackerLosses: Int = 0,
        defenderLosses: Int = 0,
        attackerDiceRoll: Int = 5,
        defenderDiceRoll: Int = 5,
        attackerCasualties: [ProvinceClassLoss] = [],
        defenderCasualties: [ProvinceClassLoss] = [],
        frontlineWidth: Int = 12,
        attackerFlanked: Bool = false,
        defenderFlanked: Bool = false
    ) {
        self.id = id
        self.province = province
        self.startDate = startDate
        self.dayCount = dayCount
        self.attackers = attackers
        self.defenders = defenders
        self.attackerCountry = attackerCountry
        self.defenderCountry = defenderCountry
        self.currentPhase = currentPhase
        self.phaseDay = phaseDay
        self.isRiverCrossing = isRiverCrossing
        self.isAmphibiousLanding = isAmphibiousLanding
        self.attackerInitialMen = attackerInitialMen
        self.defenderInitialMen = defenderInitialMen
        self.attackerLosses = attackerLosses
        self.defenderLosses = defenderLosses
        self.attackerDiceRoll = attackerDiceRoll
        self.defenderDiceRoll = defenderDiceRoll
        self.attackerCasualties = attackerCasualties
        self.defenderCasualties = defenderCasualties
        self.frontlineWidth = frontlineWidth
        self.attackerFlanked = attackerFlanked
        self.defenderFlanked = defenderFlanked
    }

    public mutating func recordCasualty(
        attacker: Bool,
        province: ProvinceID,
        peasants: Int,
        nobles: Int,
        burghers: Int
    ) {
        guard peasants > 0 || nobles > 0 || burghers > 0 else { return }
        if attacker {
            if let idx = attackerCasualties.firstIndex(where: { $0.province == province }) {
                attackerCasualties[idx].peasants += peasants
                attackerCasualties[idx].nobles += nobles
                attackerCasualties[idx].burghers += burghers
            } else {
                attackerCasualties.append(ProvinceClassLoss(province: province, peasants: peasants, nobles: nobles, burghers: burghers))
            }
        } else {
            if let idx = defenderCasualties.firstIndex(where: { $0.province == province }) {
                defenderCasualties[idx].peasants += peasants
                defenderCasualties[idx].nobles += nobles
                defenderCasualties[idx].burghers += burghers
            } else {
                defenderCasualties.append(ProvinceClassLoss(province: province, peasants: peasants, nobles: nobles, burghers: burghers))
            }
        }
    }
}

/// Archived summary of a completed field battle.
public struct BattleReport: Sendable, Identifiable, Equatable, Codable {
    public var id: String
    public var province: ProvinceID
    public var startDate: GameDate
    public var endDate: GameDate
    public var attackerCountry: CountryID
    public var defenderCountry: CountryID
    public var winner: CountryID
    public var attackerInitialMen: Int
    public var defenderInitialMen: Int
    public var attackerLosses: Int
    public var defenderLosses: Int
    public var daysFought: Int
    public var wasStackwipe: Bool
    /// Frontline width (regiments per row) used in this battle.
    public var frontlineWidth: Int
    /// Which side wrapped around the enemy flanks: `"attacker"`, `"defender"`, `"both"`, or `"none"`.
    public var flankingSide: String
    /// True when the beaten army had no safe province to retreat to and was lost.
    public var destroyedNoRetreat: Bool

    public init(
        id: String,
        province: ProvinceID,
        startDate: GameDate,
        endDate: GameDate,
        attackerCountry: CountryID,
        defenderCountry: CountryID,
        winner: CountryID,
        attackerInitialMen: Int,
        defenderInitialMen: Int,
        attackerLosses: Int,
        defenderLosses: Int,
        daysFought: Int,
        wasStackwipe: Bool,
        frontlineWidth: Int = 12,
        flankingSide: String = "none",
        destroyedNoRetreat: Bool = false
    ) {
        self.id = id
        self.province = province
        self.startDate = startDate
        self.endDate = endDate
        self.attackerCountry = attackerCountry
        self.defenderCountry = defenderCountry
        self.winner = winner
        self.attackerInitialMen = attackerInitialMen
        self.defenderInitialMen = defenderInitialMen
        self.attackerLosses = attackerLosses
        self.defenderLosses = defenderLosses
        self.daysFought = daysFought
        self.wasStackwipe = wasStackwipe
        self.frontlineWidth = frontlineWidth
        self.flankingSide = flankingSide
        self.destroyedNoRetreat = destroyedNoRetreat
    }
}
