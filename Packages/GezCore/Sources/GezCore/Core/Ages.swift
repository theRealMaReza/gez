import Foundation

/// The four historical Ages (Phase 25, EU4 style).
public enum AgeKind: Int, CaseIterable, Sendable, Equatable, Codable {
    case discovery = 0
    case reformation = 1
    case absolutism = 2
    case revolutions = 3

    public var key: String {
        switch self {
        case .discovery:   return "discovery"
        case .reformation: return "reformation"
        case .absolutism:  return "absolutism"
        case .revolutions: return "revolutions"
        }
    }

    public var displayName: String {
        switch self {
        case .discovery:   return "Age of Discovery"
        case .reformation: return "Age of Reformation"
        case .absolutism:  return "Age of Absolutism"
        case .revolutions: return "Age of Revolutions"
        }
    }

    public var next: AgeKind? {
        AgeKind(rawValue: rawValue + 1)
    }

    public var ruleSummary: String {
        switch self {
        case .discovery:
            return "Claim fabrication −20% work time; trade route profits +10%."
        case .reformation:
            return "Holy War peace cost −15%, Holy War AE −15%, missionary strength +25%."
        case .absolutism:
            return "Stability cost −15%, province peace cost −10%, aggressive expansion decay +15%."
        case .revolutions:
            return "Non-accepted culture unrest +1.5, tech research +10%, army morale +15%."
        }
    }

    public var periodSummary: String {
        switch self {
        case .discovery:   return "1453 – Reformation"
        case .reformation: return "Reformation – 1610"
        case .absolutism:  return "1610 – 1710"
        case .revolutions: return "1710 onward"
        }
    }
}

/// Static description of one Age goal.
public struct AgeGoalDef: Sendable, Equatable {
    public let index: Int
    public let key: String
    public let title: String
    public let description: String
}

/// Static description of one purchasable Age bonus.
public struct AgeBonusDef: Sendable, Equatable {
    public let index: Int
    public let key: String
    public let title: String
    public let effectSummary: String
}

/// Validation result for unlocking an Age bonus.
public enum AgeBonusValidation: Sendable, Equatable {
    case valid
    case invalid(reason: String)

    public var isValid: Bool {
        if case .valid = self { return true }
        return false
    }
}

/// Constants and catalog for the Phase 25 Ages system.
public enum AgeRules {
    public static let goalsPerAge = 6
    public static let bonusesPerAge = 6
    public static let baseMonthlySplendor = 1.0
    public static let splendorPerMetGoal = 2.0
    public static let bonusSplendorCost = 400.0
    public static let maxStoredSplendor = 2400.0

    /// Fallback year for Age of Reformation if the Reformation event somehow hasn't started yet.
    public static let reformationFallbackYear = 1530
    /// Start year of the Age of Absolutism.
    public static let absolutismStartYear = 1610
    /// Start year of the Age of Revolutions.
    public static let revolutionsStartYear = 1710

    public static func goals(for age: AgeKind) -> [AgeGoalDef] {
        switch age {
        case .discovery:
            return [
                AgeGoalDef(index: 0, key: "discovery_rich_capital", title: "Prosperous Capital",
                           description: "Hold a capital province with development 15 or higher."),
                AgeGoalDef(index: 1, key: "discovery_two_markets", title: "Merchant Reach",
                           description: "Own provinces in at least 2 different markets."),
                AgeGoalDef(index: 2, key: "discovery_renaissance", title: "Renaissance Learning",
                           description: "Embrace the Renaissance or reach total tech level 12."),
                AgeGoalDef(index: 3, key: "discovery_prestige", title: "Renowned Court",
                           description: "Hold at least 40 prestige."),
                AgeGoalDef(index: 4, key: "discovery_large_realm", title: "Expanding Realm",
                           description: "Control at least 20 provinces."),
                AgeGoalDef(index: 5, key: "discovery_high_income", title: "Full Treasury",
                           description: "Earn at least 25 ducats in monthly income."),
            ]
        case .reformation:
            return [
                AgeGoalDef(index: 0, key: "reformation_unity", title: "Religious Unity",
                           description: "At least 85% of your provinces follow your state religion."),
                AgeGoalDef(index: 1, key: "reformation_zeal", title: "Defender of the Faith",
                           description: "Hold a holy site or keep an active missionary working."),
                AgeGoalDef(index: 2, key: "reformation_power", title: "Pillar of the Age",
                           description: "Be a Great Power or control at least 30 provinces."),
                AgeGoalDef(index: 3, key: "reformation_army", title: "Host of Arms",
                           description: "Field at least 25,000 soldiers."),
                AgeGoalDef(index: 4, key: "reformation_tech", title: "Age of Print",
                           description: "Reach total technology level 24."),
                AgeGoalDef(index: 5, key: "reformation_stable", title: "Ordered Realm",
                           description: "Maintain stability of +2 or higher."),
            ]
        case .absolutism:
            return [
                AgeGoalDef(index: 0, key: "absolutism_centralised", title: "Centralised Crown",
                           description: "Adopt at least 3 government reforms or hold stability +2."),
                AgeGoalDef(index: 1, key: "absolutism_empire", title: "Grand Empire",
                           description: "Control at least 40 provinces."),
                AgeGoalDef(index: 2, key: "absolutism_wealth", title: "Royal Wealth",
                           description: "Earn at least 60 ducats in monthly income."),
                AgeGoalDef(index: 3, key: "absolutism_cultures", title: "Crown of Many Peoples",
                           description: "Maintain at least 2 accepted cultures."),
                AgeGoalDef(index: 4, key: "absolutism_army", title: "Standing Army",
                           description: "Field at least 40,000 soldiers."),
                AgeGoalDef(index: 5, key: "absolutism_great_power", title: "Great Power",
                           description: "Rank among the top 8 Great Powers."),
            ]
        case .revolutions:
            return [
                AgeGoalDef(index: 0, key: "revolutions_tech", title: "Enlightened State",
                           description: "Reach total technology level 45."),
                AgeGoalDef(index: 1, key: "revolutions_army", title: "Grand Army",
                           description: "Field at least 60,000 soldiers."),
                AgeGoalDef(index: 2, key: "revolutions_wealth", title: "Industrial Wealth",
                           description: "Earn at least 100 ducats in monthly income."),
                AgeGoalDef(index: 3, key: "revolutions_great_power", title: "Great Power",
                           description: "Rank among the top 8 Great Powers."),
                AgeGoalDef(index: 4, key: "revolutions_prestige", title: "Beacon of Glory",
                           description: "Hold at least 60 prestige."),
                AgeGoalDef(index: 5, key: "revolutions_hegemon", title: "Continental Hegemon",
                           description: "Control at least 60 provinces."),
            ]
        }
    }

    public static func bonuses(for age: AgeKind) -> [AgeBonusDef] {
        switch age {
        case .discovery:
            return [
                AgeBonusDef(index: 0, key: "war_chest", title: "War Chest", effectSummary: "−10% army maintenance"),
                AgeBonusDef(index: 1, key: "feudal_de_jure", title: "Feudal De Jure Law", effectSummary: "−1.0 province unrest"),
                AgeBonusDef(index: 2, key: "justified_wars", title: "Justified Wars", effectSummary: "−10% peace aggressive expansion"),
                AgeBonusDef(index: 3, key: "diplomatic_reach", title: "Diplomatic Reach", effectSummary: "+1 diplomat"),
                AgeBonusDef(index: 4, key: "urban_patronage", title: "Urban Patronage", effectSummary: "+10% tax income"),
                AgeBonusDef(index: 5, key: "chivalric_tradition", title: "Chivalric Tradition", effectSummary: "+0.25 monthly prestige"),
            ]
        case .reformation:
            return [
                AgeBonusDef(index: 0, key: "religious_zeal", title: "Religious Zeal", effectSummary: "−15% province peace cost vs other faiths"),
                AgeBonusDef(index: 1, key: "mercenary_discipline", title: "Mercenary Discipline", effectSummary: "+5% army morale"),
                AgeBonusDef(index: 2, key: "zealous_missionaries", title: "Zealous Missionaries", effectSummary: "+25% missionary strength"),
                AgeBonusDef(index: 3, key: "printing_houses", title: "Printing Houses", effectSummary: "+10% tech research speed"),
                AgeBonusDef(index: 4, key: "holy_tithes", title: "Holy Tithes", effectSummary: "+10% tax income"),
                AgeBonusDef(index: 5, key: "confessional_envoys", title: "Confessional Envoys", effectSummary: "+1 diplomat"),
            ]
        case .absolutism:
            return [
                AgeBonusDef(index: 0, key: "royal_authority", title: "Royal Authority", effectSummary: "−1.5 province unrest"),
                AgeBonusDef(index: 1, key: "divine_right", title: "Divine Right", effectSummary: "+0.35 monthly prestige"),
                AgeBonusDef(index: 2, key: "central_bureaucracy", title: "Central Bureaucracy", effectSummary: "−10% province peace cost"),
                AgeBonusDef(index: 3, key: "cabinet_diplomacy", title: "Cabinet Diplomacy", effectSummary: "−15% peace aggressive expansion"),
                AgeBonusDef(index: 4, key: "royal_arsenals", title: "Royal Arsenals", effectSummary: "+10% army morale"),
                AgeBonusDef(index: 5, key: "mercantile_charters", title: "Mercantile Charters", effectSummary: "+15% trade profit"),
            ]
        case .revolutions:
            return [
                AgeBonusDef(index: 0, key: "grand_battery", title: "Grand Battery", effectSummary: "+15% army morale"),
                AgeBonusDef(index: 1, key: "imperial_ambition", title: "Imperial Ambition", effectSummary: "−15% province peace cost"),
                AgeBonusDef(index: 2, key: "constitutional_order", title: "Constitutional Order", effectSummary: "−2.0 province unrest"),
                AgeBonusDef(index: 3, key: "enlightened_academies", title: "Enlightened Academies", effectSummary: "+15% tech research speed"),
                AgeBonusDef(index: 4, key: "free_commerce", title: "Free Commerce", effectSummary: "+15% trade profit"),
                AgeBonusDef(index: 5, key: "concert_of_nations", title: "Concert of Nations", effectSummary: "+1 diplomat"),
            ]
        }
    }
}

/// Struct-of-arrays Ages state stored on `World` and persisted in saves (COW storage, 8 bytes inline).
public struct AgesState: Sendable, Equatable, Codable {
    private final class Storage: @unchecked Sendable, Equatable, Codable {
        var currentAge: AgeKind = .discovery
        var ageStartDate: GameDate = GameDate(year: 1453, month: 5, day: 30)
        var splendor: [Double] = []
        var metGoalsMask: [UInt8] = []
        var unlockedBonusesMask: [UInt8] = []

        init() {}

        init(copying other: Storage) {
            self.currentAge = other.currentAge
            self.ageStartDate = other.ageStartDate
            self.splendor = other.splendor
            self.metGoalsMask = other.metGoalsMask
            self.unlockedBonusesMask = other.unlockedBonusesMask
        }

        static func == (lhs: Storage, rhs: Storage) -> Bool {
            if lhs === rhs { return true }
            return lhs.currentAge == rhs.currentAge
                && lhs.ageStartDate == rhs.ageStartDate
                && lhs.splendor == rhs.splendor
                && lhs.metGoalsMask == rhs.metGoalsMask
                && lhs.unlockedBonusesMask == rhs.unlockedBonusesMask
        }
    }

    private var storage = Storage()

    private mutating func ensureUnique() {
        if !isKnownUniquelyReferenced(&storage) {
            storage = Storage(copying: storage)
        }
    }

    public var currentAge: AgeKind {
        get { storage.currentAge }
        set { ensureUnique(); storage.currentAge = newValue }
    }

    public var ageStartDate: GameDate {
        get { storage.ageStartDate }
        set { ensureUnique(); storage.ageStartDate = newValue }
    }

    /// Per-country accumulated splendor in the current Age.
    public var splendor: [Double] {
        get { storage.splendor }
        set { ensureUnique(); storage.splendor = newValue }
    }

    /// Per-country bitmask of currently met goals (bits 0...5).
    public var metGoalsMask: [UInt8] {
        get { storage.metGoalsMask }
        set { ensureUnique(); storage.metGoalsMask = newValue }
    }

    /// Per-country bitmask of unlocked bonuses in the current Age (bits 0...5).
    public var unlockedBonusesMask: [UInt8] {
        get { storage.unlockedBonusesMask }
        set { ensureUnique(); storage.unlockedBonusesMask = newValue }
    }

    public init() {}

    public mutating func resize(countries count: Int) {
        ensureUnique()
        if storage.splendor.count < count { storage.splendor.append(contentsOf: repeatElement(0.0, count: count - storage.splendor.count)) }
        else if storage.splendor.count > count { storage.splendor.removeLast(storage.splendor.count - count) }

        if storage.metGoalsMask.count < count { storage.metGoalsMask.append(contentsOf: repeatElement(0, count: count - storage.metGoalsMask.count)) }
        else if storage.metGoalsMask.count > count { storage.metGoalsMask.removeLast(storage.metGoalsMask.count - count) }

        if storage.unlockedBonusesMask.count < count { storage.unlockedBonusesMask.append(contentsOf: repeatElement(0, count: count - storage.unlockedBonusesMask.count)) }
        else if storage.unlockedBonusesMask.count > count { storage.unlockedBonusesMask.removeLast(storage.unlockedBonusesMask.count - count) }
    }

    public func hasGoal(_ index: Int, for country: CountryID) -> Bool {
        let c = country.index
        guard c >= 0 && c < storage.metGoalsMask.count, index >= 0 && index < AgeRules.goalsPerAge else { return false }
        return (storage.metGoalsMask[c] & (1 << index)) != 0
    }

    public func hasBonus(_ index: Int, for country: CountryID) -> Bool {
        let c = country.index
        guard c >= 0 && c < storage.unlockedBonusesMask.count, index >= 0 && index < AgeRules.bonusesPerAge else { return false }
        return (storage.unlockedBonusesMask[c] & (1 << index)) != 0
    }

    public func metGoalCount(for country: CountryID) -> Int {
        let c = country.index
        guard c >= 0 && c < storage.metGoalsMask.count else { return 0 }
        return storage.metGoalsMask[c].nonzeroBitCount
    }

    public func monthlySplendorGain(for country: CountryID) -> Double {
        AgeRules.baseMonthlySplendor + Double(metGoalCount(for: country)) * AgeRules.splendorPerMetGoal
    }

    // MARK: - Active Modifiers (Age Rules + Unlocked Age Bonuses)

    /// Claim fabrication work-day multiplier (Discovery: −20%).
    public func claimFabricateMultiplier() -> Double {
        guard !storage.splendor.isEmpty else { return 1.0 }
        return storage.currentAge == .discovery ? 0.80 : 1.0
    }

    /// Additive trade route profit modifier (Discovery +10%; Absolutism/Revolutions bonus +15%).
    public func tradeProfitModifier(for country: CountryID) -> Double {
        guard !storage.splendor.isEmpty else { return 0.0 }
        var mod = storage.currentAge == .discovery ? 0.10 : 0.0
        if (storage.currentAge == .absolutism && hasBonus(5, for: country))
            || (storage.currentAge == .revolutions && hasBonus(4, for: country)) {
            mod += 0.15
        }
        return mod
    }

    /// Additive tax income modifier (Discovery #4 / Reformation #4: +10%).
    public func taxModifier(for country: CountryID) -> Double {
        if (storage.currentAge == .discovery && hasBonus(4, for: country))
            || (storage.currentAge == .reformation && hasBonus(4, for: country)) {
            return 0.10
        }
        return 0.0
    }

    /// Holy War peace war-score cost multiplier (Reformation: −15%).
    public func holyWarPeaceCostMultiplier() -> Double {
        storage.currentAge == .reformation ? 0.85 : 1.0
    }

    /// Holy War aggressive expansion multiplier (Reformation: −15%).
    public func holyWarAEMultiplier() -> Double {
        storage.currentAge == .reformation ? 0.85 : 1.0
    }

    /// Province peace war-score cost multiplier from Age rules and bonuses.
    public func provincePeaceCostMultiplier(for winner: CountryID, against loser: CountryID, in world: World) -> Double {
        var mult = 1.0
        if storage.currentAge == .absolutism {
            mult *= 0.90
            if hasBonus(2, for: winner) { mult *= 0.90 }
        } else if storage.currentAge == .reformation {
            if hasBonus(0, for: winner),
               winner.index < world.countries.count,
               loser.index < world.countries.count,
               world.countries.religion[winner.index] != world.countries.religion[loser.index] {
                mult *= 0.85
            }
        } else if storage.currentAge == .revolutions {
            if hasBonus(1, for: winner) { mult *= 0.85 }
        }
        return mult
    }

    /// Peace deal aggressive expansion multiplier from Age bonuses.
    public func peaceAEMultiplier(for country: CountryID) -> Double {
        if storage.currentAge == .discovery && hasBonus(2, for: country) { return 0.90 }
        if storage.currentAge == .absolutism && hasBonus(3, for: country) { return 0.85 }
        return 1.0
    }

    /// Missionary strength multiplier (Reformation: +25%, plus Reformation #2 bonus +25%).
    public func missionaryStrengthMultiplier(for country: CountryID) -> Double {
        var mult = storage.currentAge == .reformation ? 1.25 : 1.0
        if storage.currentAge == .reformation && hasBonus(2, for: country) {
            mult *= 1.25
        }
        return mult
    }

    /// Stability raising cost multiplier (Absolutism: −15%).
    public func stabilityCostMultiplier() -> Double {
        storage.currentAge == .absolutism ? 0.85 : 1.0
    }

    /// Aggressive expansion monthly decay multiplier (Absolutism: +15%).
    public func aeDecayMultiplier() -> Double {
        storage.currentAge == .absolutism ? 1.15 : 1.0
    }

    /// Extra unrest on provinces with non-accepted cultures (Revolutions: +1.5).
    public func nonAcceptedCultureUnrestDelta() -> Double {
        storage.currentAge == .revolutions ? 1.5 : 0.0
    }

    /// Global unrest reduction from Age bonuses.
    public func globalUnrestDelta(for country: CountryID) -> Double {
        if storage.currentAge == .discovery && hasBonus(1, for: country) { return -1.0 }
        if storage.currentAge == .absolutism && hasBonus(0, for: country) { return -1.5 }
        if storage.currentAge == .revolutions && hasBonus(2, for: country) { return -2.0 }
        return 0.0
    }

    /// Tech research speed multiplier (Revolutions +10%; Reformation #3 +10%; Revolutions #3 +15%).
    public func techResearchMultiplier(for country: CountryID) -> Double {
        var mult = storage.currentAge == .revolutions ? 1.10 : 1.0
        if storage.currentAge == .reformation && hasBonus(3, for: country) { mult *= 1.10 }
        if storage.currentAge == .revolutions && hasBonus(3, for: country) { mult *= 1.15 }
        return mult
    }

    /// Army morale multiplier (Revolutions +15%; Reformation #1 +5%; Absolutism #4 +10%; Revolutions #0 +15%).
    public func armyMoraleMultiplier(for country: CountryID) -> Double {
        var mult = storage.currentAge == .revolutions ? 1.15 : 1.0
        if storage.currentAge == .reformation && hasBonus(1, for: country) { mult *= 1.05 }
        if storage.currentAge == .absolutism && hasBonus(4, for: country) { mult *= 1.10 }
        if storage.currentAge == .revolutions && hasBonus(0, for: country) { mult *= 1.15 }
        return mult
    }

    /// Army maintenance multiplier (Discovery #0: −10%).
    public func armyMaintenanceMultiplier(for country: CountryID) -> Double {
        (storage.currentAge == .discovery && hasBonus(0, for: country)) ? 0.90 : 1.0
    }

    /// Extra diplomat from Age bonuses (Discovery #3, Reformation #5, Revolutions #5).
    public func extraDiplomats(for country: CountryID) -> Int {
        if (storage.currentAge == .discovery && hasBonus(3, for: country))
            || (storage.currentAge == .reformation && hasBonus(5, for: country))
            || (storage.currentAge == .revolutions && hasBonus(5, for: country)) {
            return 1
        }
        return 0
    }

    /// Monthly prestige gain from Age bonuses (Discovery #5: +0.25, Absolutism #1: +0.35).
    public func monthlyPrestigeBonus(for country: CountryID) -> Double {
        if storage.currentAge == .discovery && hasBonus(5, for: country) { return 0.25 }
        if storage.currentAge == .absolutism && hasBonus(1, for: country) { return 0.35 }
        return 0.0
    }
}
