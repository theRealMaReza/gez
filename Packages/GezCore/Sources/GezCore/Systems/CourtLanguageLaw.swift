import Foundation

/// Errors when attempting to change a country's court language by law.
public enum CourtLanguageError: Equatable, Sendable {
    case alreadyCurrent
    case notAllowed
    case inTransition(monthsLeft: Int)
    case onCooldown(untilYear: Int)

    public var reason: String {
        switch self {
        case .alreadyCurrent:
            return "This is already your court language."
        case .notAllowed:
            return "This language is not eligible as your court language."
        case .inTransition(let months):
            return "Court language is already changing (\(months) months left)."
        case .onCooldown(let year):
            return "Court language cannot be changed again until \(year)."
        }
    }
}

public extension LanguageModel {
    /// Months of transition when changing court language by law (no court-language bonuses during transition).
    static let courtLanguageTransitionMonths = 24
    /// Minimum years between court language law changes.
    static let courtLanguageCooldownYears = 20
    /// One-time Nobles estate loyalty penalty when changing court language by law.
    static let courtLanguageNoblesLoyaltyHit = 10.0
    /// Minimum share of realm pops speaking a language for it to be an allowed spoken court language.
    static let courtLanguageMinPopShare = 0.15
    /// Minimum share of Iranian-language pops allowing Classical Persian regardless of religion.
    static let classicalPersianIranianPopShare = 0.10
    /// Minimum score improvement required before AI changes its court language.
    static let aiSwitchMargin = 25.0
}

public extension LanguageSystem {

    // MARK: - 1453 Starting Court Languages (docs/LANGUAGES.md §4)

    /// Historical 1453 court language key for countries that do not use their primary language
    /// (plus explicit historical confirmations). Returns `nil` when a country uses its primary language.
    static let startingCourtLanguageOverrides: [String: String] = [
        // Latin: Papal States, Poland, Hungary, and Catholic prince-bishoprics & abbeys of the HRE
        "PAP": "latin",
        "POL": "latin",
        "HUN": "latin",
        "UTR": "latin",
        "LIE": "latin",
        "CLN": "latin",
        "MUN": "latin",
        "BRE": "latin",
        "MAI": "latin",
        "TRI": "latin",
        "MAG": "latin",
        "WBZ": "latin",
        "BAM": "latin",
        "SAL": "latin",
        "SGA": "latin",
        "VAL": "latin",
        "OSN": "latin",
        "PAD": "latin",
        "FLD": "latin",
        "KNZ": "latin",
        "HLD": "latin",

        // Classical Persian: Timurids, Aq Qoyunlu, Qara Qoyunlu, Delhi, Bahmani, Bengal, Gujarat, Malwa, Jaunpur & Indian sultanates
        "TIM": "classical_persian",
        "HRT": "classical_persian",
        "AKK": "classical_persian",
        "QAR": "classical_persian",
        "DEL": "classical_persian",
        "BAH": "classical_persian",
        "BNG": "classical_persian",
        "GUJ": "classical_persian",
        "MLW": "classical_persian",
        "JNP": "classical_persian",
        "MUL": "classical_persian",
        "SND": "classical_persian",
        "KSH": "classical_persian",
        "KHA": "classical_persian",
        "NGR": "classical_persian",
        "JLR": "classical_persian",
        "BDK": "classical_persian",
        "HOR": "classical_persian",
        "LAR": "classical_persian",
        "SIS": "classical_persian",
        "SHI": "classical_persian",
        "SKD": "classical_persian",

        // Classical Arabic: Mamluks, Granada, Morocco, Tlemcen, Hafsid Tunis, Mali, Songhai, Kilwa & Swahili, Yemen & Arab states
        "MAM": "classical_arabic",
        "GRA": "classical_arabic",
        "MOR": "classical_arabic",
        "TLE": "classical_arabic",
        "TUN": "classical_arabic",
        "MAL": "classical_arabic",
        "SON": "classical_arabic",
        "KIL": "classical_arabic",
        "MBA": "classical_arabic",
        "MLD": "classical_arabic",
        "PTE": "classical_arabic",
        "TAH": "classical_arabic",
        "RAS": "classical_arabic",
        "ZAY": "classical_arabic",
        "KTH": "classical_arabic",
        "HEJ": "classical_arabic",
        "JAB": "classical_arabic",
        "OMN": "classical_arabic",
        "MSH": "classical_arabic",
        "NJD": "classical_arabic",
        "SHM": "classical_arabic",
        "BDU": "classical_arabic",
        "CYR": "classical_arabic",
        "FEZ": "classical_arabic",
        "TRG": "classical_arabic",
        "KAO": "classical_arabic",
        "KTS": "classical_arabic",
        "KBO": "classical_arabic",
        "BUL": "classical_arabic",
        "DFR": "classical_arabic",
        "MGD": "classical_arabic",
        "AJU": "classical_arabic",
        "WAR": "classical_arabic",
        "ADA": "classical_arabic",

        // Spoken court languages that differ from capital/primary or are explicitly listed
        "TUR": "turkish",
        "CRI": "kipchak",
        "NOG": "kipchak",
        "GRH": "kipchak",
        "LIT": "ruthenian",
        "BOH": "czech",
        "ARA": "catalan",
        "NAV": "aragonese",
        "TRE": "greek",
        "MOE": "greek",
        "VEN": "venetian",
        "MAJ": "javanese",
        "MLC": "malay",
        "NYU": "mongolian",
        "OIR": "oirat",

        // Classical Chinese: Ming, Joseon, Dai Viet, Ashikaga (kanbun)
        "MNG": "classical_chinese",
        "JOS": "classical_chinese",
        "DAI": "classical_chinese",
        "ASH": "classical_chinese",

        // Classical Tibetan: Tibetan states
        "PHA": "classical_tibetan",
        "RIN": "classical_tibetan",
        "GUG": "classical_tibetan",
        "GNT": "classical_tibetan",
        "DRG": "classical_tibetan",
        "AMD": "classical_tibetan",
        "BHU": "classical_tibetan",

        // Sanskrit: Vijayanagara
        "VIJ": "sanskrit",

        // Ge'ez: Ethiopia
        "ETH": "geez",
    ]

    /// Applies the 1453 starting court language table (section 4 of `docs/LANGUAGES.md`).
    /// Countries not listed receive their primary language. Used both at scenario load
    /// and when migrating legacy saves.
    static func applyStartingCourtLanguages(_ world: inout World) {
        guard world.languages.count > 0 else { return }
        for c in 0..<world.countries.count {
            let tag = world.countries.tag[c]
            if let key = startingCourtLanguageOverrides[tag],
               let langID = world.languages.id(forKey: key) {
                world.countries.courtLanguage[c] = langID
            } else {
                world.countries.courtLanguage[c] = primaryLanguage(world, CountryID(c))
            }
            world.countries.courtLanguageTransitionMonths[c] = 0
            world.countries.courtLanguageChangedOn[c] = nil
        }
    }

    // MARK: - Eligibility

    /// Spoken-language pop shares across all provinces owned by `country` (language index -> fraction 0...1).
    static func languagePopShares(_ world: World, _ country: CountryID) -> [Int: Double] {
        var byLang: [Int: Double] = [:]
        var total = 0.0
        for p in 0..<world.provinces.count where world.provinces.owner[p] == country {
            for i in world.pops.range(for: ProvinceID(p)) {
                let sz = world.pops.size[i]
                guard sz > 0 else { continue }
                let lid = cultureLanguage(world, world.pops.culture[i]).index
                byLang[lid, default: 0] += sz
                total += sz
            }
        }
        guard total > 0 else { return [:] }
        for (k, v) in byLang { byLang[k] = v / total }
        return byLang
    }

    /// Whether a prestige language is allowed for `country` per `docs/LANGUAGES.md` §3.
    static func isPrestigeLanguageAllowed(
        _ world: World,
        country: CountryID,
        languageKey: String,
        popShares: [Int: Double]? = nil
    ) -> Bool {
        let c = country.index
        guard c >= 0, c < world.countries.count else { return false }
        let religion = world.countries.religion[c]
        let primaryLang = primaryLanguage(world, country)
        let primaryFam = primaryLang.index < world.languages.count ? world.languages.family[primaryLang.index] : ""

        switch languageKey {
        case "latin":
            return religion == .catholic || religion == .hussite
        case "classical_arabic":
            return religion.family == .muslim
        case "classical_persian":
            if religion.family == .muslim || religion == .zoroastrian { return true }
            let shares = popShares ?? languagePopShares(world, country)
            var iranianShare = 0.0
            for (lid, share) in shares where lid < world.languages.count {
                if world.languages.family[lid] == "iranian" { iranianShare += share }
            }
            return iranianShare >= LanguageModel.classicalPersianIranianPopShare
        case "church_slavonic":
            return religion == .orthodox && primaryFam == "slavic"
        case "koine_greek":
            return religion == .orthodox
        case "classical_chinese":
            return religion == .confucian || religion == .mahayana || religion == .daoist || religion == .shinto
        case "sanskrit":
            return religion == .hindu || religion == .jain
        case "pali":
            return religion == .theravada
        case "classical_tibetan":
            return religion == .tibetan || primaryFam == "mongolic"
        case "geez":
            return religion == .ethiopian
        case "syriac":
            return religion == .syriac || religion == .nestorian
        case "coptic":
            return religion == .coptic
        case "hebrew":
            return false
        default:
            return false
        }
    }

    /// Whether `language` is an eligible court language choice for `country`.
    static func isCourtLanguageAllowed(
        _ world: World,
        country: CountryID,
        language: LanguageID,
        popShares: [Int: Double]? = nil
    ) -> Bool {
        guard language.index >= 0, language.index < world.languages.count else { return false }
        if language == primaryLanguage(world, country) { return true }
        if world.languages.isPrestige(language) {
            return isPrestigeLanguageAllowed(
                world,
                country: country,
                languageKey: world.languages.key[language.index],
                popShares: popShares
            )
        }
        let shares = popShares ?? languagePopShares(world, country)
        return (shares[language.index] ?? 0) >= LanguageModel.courtLanguageMinPopShare
    }

    /// All court languages currently eligible for `country`, ordered: primary first,
    /// then eligible spoken languages by pop share descending, then eligible prestige languages.
    static func allowedCourtLanguages(_ world: World, _ country: CountryID) -> [LanguageID] {
        guard world.languages.count > 0, country.index < world.countries.count else { return [] }
        let shares = languagePopShares(world, country)
        let primary = primaryLanguage(world, country)
        var result: [LanguageID] = [primary]

        let spokenExtras = shares
            .filter { $0.key != primary.index && $0.value >= LanguageModel.courtLanguageMinPopShare }
            .sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
            .map { LanguageID($0.key) }
        result.append(contentsOf: spokenExtras)

        for i in 0..<world.languages.count where world.languages.kind[i] == .prestige {
            if isPrestigeLanguageAllowed(world, country: country, languageKey: world.languages.key[i], popShares: shares) {
                result.append(LanguageID(i))
            }
        }
        return result
    }

    // MARK: - Law Change Action

    /// Checks whether `country` can change its court language to `language` on `date`.
    static func changeCourtLanguageRefusal(
        _ world: World,
        country: CountryID,
        to language: LanguageID,
        date: GameDate
    ) -> CourtLanguageError? {
        let c = country.index
        guard c >= 0, c < world.countries.count, language.index >= 0, language.index < world.languages.count else {
            return .notAllowed
        }
        if courtLanguage(world, country) == language { return .alreadyCurrent }
        let trans = world.countries.courtLanguageTransitionMonths[c]
        if trans > 0 { return .inTransition(monthsLeft: trans) }
        if let last = world.countries.courtLanguageChangedOn[c] {
            let unlock = GameDate(year: last.year + LanguageModel.courtLanguageCooldownYears, month: last.month, day: last.day)
            if date < unlock {
                return .onCooldown(untilYear: unlock.year)
            }
        }
        if !isCourtLanguageAllowed(world, country: country, language: language) {
            return .notAllowed
        }
        return nil
    }

    /// Changes `country`'s court language by law: 24-month transition, −10 Nobles loyalty once,
    /// and a 20-year cooldown.
    @discardableResult
    static func changeCourtLanguage(
        _ world: inout World,
        country: CountryID,
        to language: LanguageID,
        date: GameDate
    ) -> CourtLanguageError? {
        if let err = changeCourtLanguageRefusal(world, country: country, to: language, date: date) {
            return err
        }
        let c = country.index
        world.countries.courtLanguage[c] = language
        world.countries.courtLanguageTransitionMonths[c] = LanguageModel.courtLanguageTransitionMonths
        world.countries.courtLanguageChangedOn[c] = date

        if c < world.government.count,
           let noblesIdx = world.government.rules.estates.firstIndex(where: { $0.key == "nobles" }),
           noblesIdx < world.government.loyalty[c].count {
            world.government.loyalty[c][noblesIdx] = max(0, world.government.loyalty[c][noblesIdx] - LanguageModel.courtLanguageNoblesLoyaltyHit)
        }

        let langName = world.languages.name[language.index]
        world.people.record(date, country, "Court language decree issued: adopting \(langName) (24-month transition).")
        if c < world.government.count {
            GovernmentSystem.refreshEffects(&world, country)
        }
        return nil
    }

    /// Free court language switch for events: immediate, no transition, no loyalty penalty, no cooldown.
    static func setCourtLanguageForFree(
        _ world: inout World,
        country: CountryID,
        to language: LanguageID,
        date: GameDate
    ) {
        let c = country.index
        guard c >= 0, c < world.countries.count, language.index >= 0, language.index < world.languages.count else { return }
        world.countries.courtLanguage[c] = language
        world.countries.courtLanguageTransitionMonths[c] = 0
        let langName = world.languages.name[language.index]
        world.people.record(date, country, "The court now conducts its affairs in \(langName).")
        if c < world.government.count {
            GovernmentSystem.refreshEffects(&world, country)
        }
    }

    // MARK: - Monthly Tick & AI

    /// Advances court language transitions by one month.
    static func runMonthly(_ world: inout World, date: GameDate) {
        let C = world.countries.count
        guard C > 0, world.languages.count > 0 else { return }
        for c in 0..<C where world.countries.courtLanguageTransitionMonths[c] > 0 {
            world.countries.courtLanguageTransitionMonths[c] -= 1
            if world.countries.courtLanguageTransitionMonths[c] == 0 {
                let lang = world.countries.courtLanguage[c]
                if lang.index < world.languages.count {
                    let name = world.languages.name[lang.index]
                    world.people.record(date, CountryID(c), "\(name) is now established as the court language.")
                }
            }
        }
    }

    /// Deterministic AI court language evaluation: keeps the historical court language unless
    /// another allowed choice clearly pays (never random; `docs/LANGUAGES.md` §3).
    static func evaluateAICourtLanguage(_ world: inout World, _ country: CountryID, date: GameDate) {
        let c = country.index
        guard c >= 0, c < world.countries.count,
              world.languages.count > 0,
              world.countries.courtLanguageTransitionMonths[c] == 0 else { return }
        if let last = world.countries.courtLanguageChangedOn[c] {
            let unlock = GameDate(year: last.year + LanguageModel.courtLanguageCooldownYears, month: last.month, day: last.day)
            if date < unlock { return }
        }
        // Don't anger already disloyal nobles or destabilise an unstable realm.
        if c < world.government.count {
            if world.government.stability[c] < 0 { return }
            if let noblesIdx = world.government.rules.estates.firstIndex(where: { $0.key == "nobles" }),
               noblesIdx < world.government.loyalty[c].count,
               world.government.loyalty[c][noblesIdx] < 40.0 {
                return
            }
        }

        let shares = languagePopShares(world, country)
        guard !shares.isEmpty else { return }
        let primary = primaryLanguage(world, country)
        let current = courtLanguage(world, country)
        let options = allowedCourtLanguages(world, country)
        guard options.count > 1 else { return }

        // Gather relevant diplomatic partners (allies and direct neighbours).
        var peers: [CountryID] = []
        for other in world.countries.ids where other != country {
            if world.diplomacy.areAllies(country, other) || world.areNeighbors(country, other) {
                peers.append(other)
            }
        }

        func score(_ lang: LanguageID) -> Double {
            var s = 0.0
            let isPrestige = world.languages.isPrestige(lang)
            if isPrestige {
                // Prestige +0.05/mo and clergy loyalty +5.
                s += 12.0
            } else if lang != primary {
                // Spoken non-primary court language adds rule-over-speakers bonuses to its speakers.
                s += (shares[lang.index] ?? 0.0) * 100.0
            }
            var dipBonus = 0.0
            for peer in peers where isCourtLanguageActive(world, peer) {
                let peerLang = courtLanguage(world, peer)
                if peerLang == lang {
                    dipBonus += isPrestige ? 3.0 : 2.0
                } else if peerLang.index < world.languages.count && lang.index < world.languages.count
                    && world.languages.family[peerLang.index] == world.languages.family[lang.index] {
                    dipBonus += 1.0
                }
            }
            s += min(15.0, dipBonus)
            return s
        }

        let currentScore = score(current)
        var bestLang = current
        var bestScore = currentScore
        for opt in options where opt != current {
            let sc = score(opt)
            if sc > bestScore {
                bestScore = sc
                bestLang = opt
            }
        }

        if bestLang != current && (bestScore - currentScore) >= LanguageModel.aiSwitchMargin {
            changeCourtLanguage(&world, country: country, to: bestLang, date: date)
        }
    }
}
