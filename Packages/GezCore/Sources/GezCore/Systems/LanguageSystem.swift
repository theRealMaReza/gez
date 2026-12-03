import Foundation

/// Constants for language rules (`docs/LANGUAGES.md` §3).
public enum LanguageModel {
    /// Pop satisfaction target offset (0...1 scale) by language relation.
    public static let yourLanguageSatisfaction = 0.02
    public static let sameFamilySatisfaction = 0.0
    public static let unrelatedSatisfaction = -0.02

    /// Assimilation speed multipliers by language relation.
    public static let yourLanguageAssimilation = 1.5
    public static let sameFamilyAssimilation = 1.0
    public static let unrelatedAssimilation = 0.6

    /// Cultural Separatists strength multiplier when they speak one of the ruler's languages.
    public static let yourLanguageSeparatistStrength = 0.75

    /// Diplomatic opinion bonuses for shared or related active court languages.
    public static let sameCourtLanguageOpinion = 10
    public static let sameCourtLanguageFamilyOpinion = 5

    /// Royal marriage acceptance bonus for shared active court language.
    public static let sameCourtLanguageMarriageAcceptance = 10

    /// Monthly prestige gained from an active prestige court language
    /// (scaled to Gez's prestige units, matching `FaithModel.holySiteMonthlyPrestige = 0.05`
    /// with `prestigeMonthlyDecay = 0.005`, equilibrium +10 prestige).
    public static let prestigeCourtMonthlyPrestige = 0.05

    /// Clergy estate target loyalty bonus from an active prestige court language.
    public static let prestigeCourtClergyLoyalty = 5.0
}

/// Relationship between a pop's spoken language and a ruling country's languages.
public enum LanguageRelation: UInt8, Equatable, Sendable {
    /// Speaks the country's primary language or its active spoken court language.
    case yourLanguage = 0
    /// Speaks another language in the same language family as one of your languages.
    case sameFamily = 1
    /// Speaks a language from an unrelated language family.
    case unrelated = 2
}

/// Core language queries and rules (`docs/LANGUAGES.md` §3).
public enum LanguageSystem {

    /// The language spoken by a culture.
    @inline(__always)
    public static func cultureLanguage(_ world: World, _ culture: CultureID) -> LanguageID {
        guard culture.index >= 0, culture.index < world.cultures.language.count else { return LanguageID(0) }
        return world.cultures.language[culture.index]
    }

    /// The language spoken by a pop row (its culture's language).
    @inline(__always)
    public static func popLanguage(_ world: World, pop: Int) -> LanguageID {
        guard pop >= 0, pop < world.pops.culture.count else { return LanguageID(0) }
        return cultureLanguage(world, world.pops.culture[pop])
    }

    /// A country's primary language (the language of its primary culture).
    @inline(__always)
    public static func primaryLanguage(_ world: World, _ country: CountryID) -> LanguageID {
        guard country.index >= 0, country.index < world.countries.primaryCulture.count else { return LanguageID(0) }
        return cultureLanguage(world, world.countries.primaryCulture[country.index])
    }

    /// A country's current court language.
    @inline(__always)
    public static func courtLanguage(_ world: World, _ country: CountryID) -> LanguageID {
        guard country.index >= 0, country.index < world.countries.courtLanguage.count else {
            return primaryLanguage(world, country)
        }
        return world.countries.courtLanguage[country.index]
    }

    /// Whether the country's court language is settled (not in its 24-month transition).
    @inline(__always)
    public static func isCourtLanguageActive(_ world: World, _ country: CountryID) -> Bool {
        guard country.index >= 0, country.index < world.countries.courtLanguageTransitionMonths.count else { return true }
        return world.countries.courtLanguageTransitionMonths[country.index] == 0
    }

    /// Whether the country currently enjoys the bonuses of a prestige court language.
    @inline(__always)
    public static func hasPrestigeCourtLanguage(_ world: World, _ country: CountryID) -> Bool {
        guard world.languages.count > 0, isCourtLanguageActive(world, country) else { return false }
        return world.languages.isPrestige(courtLanguage(world, country))
    }

    /// Whether `language` is one of `country`'s own languages:
    /// its primary language, or its court language when active and spoken.
    @inline(__always)
    public static func isYourLanguage(_ world: World, country: CountryID, language: LanguageID) -> Bool {
        guard world.languages.count > 0 else { return false }
        if language == primaryLanguage(world, country) { return true }
        if isCourtLanguageActive(world, country) {
            let court = courtLanguage(world, country)
            if world.languages.isSpoken(court) && language == court { return true }
        }
        return false
    }

    /// Relationship between `language` and `country`'s languages.
    @inline(__always)
    public static func relation(_ world: World, country: CountryID, language: LanguageID) -> LanguageRelation {
        guard world.languages.count > 0,
              language.index >= 0, language.index < world.languages.count else {
            return .sameFamily
        }
        if isYourLanguage(world, country: country, language: language) {
            return .yourLanguage
        }
        let targetFam = world.languages.family[language.index]
        let primary = primaryLanguage(world, country)
        if primary.index < world.languages.count && world.languages.family[primary.index] == targetFam {
            return .sameFamily
        }
        if isCourtLanguageActive(world, country) {
            let court = courtLanguage(world, country)
            if world.languages.isSpoken(court),
               court.index < world.languages.count,
               world.languages.family[court.index] == targetFam {
                return .sameFamily
            }
        }
        return .unrelated
    }

    /// Pop satisfaction target offset (+0.02 / 0 / −0.02) for a pop of `culture` ruled by `country`.
    @inline(__always)
    public static func satisfactionOffset(_ world: World, country: CountryID, culture: CultureID) -> Double {
        guard world.languages.count > 0 else { return 0 }
        switch relation(world, country: country, language: cultureLanguage(world, culture)) {
        case .yourLanguage: return LanguageModel.yourLanguageSatisfaction
        case .sameFamily:   return LanguageModel.sameFamilySatisfaction
        case .unrelated:    return LanguageModel.unrelatedSatisfaction
        }
    }

    /// Cultural assimilation speed multiplier (×1.5 / ×1.0 / ×0.6).
    @inline(__always)
    public static func assimilationMultiplier(_ world: World, country: CountryID, culture: CultureID) -> Double {
        guard world.languages.count > 0 else { return 1.0 }
        switch relation(world, country: country, language: cultureLanguage(world, culture)) {
        case .yourLanguage: return LanguageModel.yourLanguageAssimilation
        case .sameFamily:   return LanguageModel.sameFamilyAssimilation
        case .unrelated:    return LanguageModel.unrelatedAssimilation
        }
    }

    /// Cultural Separatists strength multiplier (×0.75 if they speak one of your languages, else ×1.0).
    @inline(__always)
    public static func separatistStrengthMultiplier(_ world: World, country: CountryID, culture: CultureID) -> Double {
        guard world.languages.count > 0 else { return 1.0 }
        return isYourLanguage(world, country: country, language: cultureLanguage(world, culture))
            ? LanguageModel.yourLanguageSeparatistStrength
            : 1.0
    }

    /// Diplomatic opinion bonus between two courts based on their active court languages.
    public static func courtLanguageOpinionBonus(
        _ world: World,
        observer: CountryID,
        target: CountryID
    ) -> (label: String, value: Int)? {
        guard world.languages.count > 0,
              observer != target,
              isCourtLanguageActive(world, observer),
              isCourtLanguageActive(world, target) else {
            return nil
        }
        let langA = courtLanguage(world, observer)
        let langB = courtLanguage(world, target)
        guard langA.index < world.languages.count, langB.index < world.languages.count else { return nil }
        if langA == langB {
            return ("Same court language (\(world.languages.name[langA.index]))", LanguageModel.sameCourtLanguageOpinion)
        }
        if world.languages.family[langA.index] == world.languages.family[langB.index] {
            return ("Related court language (\(world.languages.name[langB.index]))", LanguageModel.sameCourtLanguageFamilyOpinion)
        }
        return nil
    }

    /// Royal marriage acceptance bonus (+10 for the same active court language, 0 otherwise).
    @inline(__always)
    public static func courtLanguageMarriageBonus(_ world: World, _ a: CountryID, _ b: CountryID) -> Int {
        guard world.languages.count > 0,
              a != b,
              isCourtLanguageActive(world, a),
              isCourtLanguageActive(world, b) else {
            return 0
        }
        let langA = courtLanguage(world, a)
        let langB = courtLanguage(world, b)
        guard langA.index < world.languages.count, langB.index < world.languages.count else { return 0 }
        return langA == langB ? LanguageModel.sameCourtLanguageMarriageAcceptance : 0
    }
}
