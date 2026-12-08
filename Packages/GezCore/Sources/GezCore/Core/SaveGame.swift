import Foundation

/// How often an automatic save overwrites `autosave.gezsave`.
public enum AutosaveFrequency: String, CaseIterable, Sendable, Codable {
    case monthly
    case everyThreeMonths = "every_three_months"
    case everySixMonths = "every_six_months"
    case yearly
    case never

    public var displayName: String {
        switch self {
        case .monthly: return "Monthly"
        case .everyThreeMonths: return "Every 3 months"
        case .everySixMonths: return "Every 6 months"
        case .yearly: return "Yearly"
        case .never: return "Never"
        }
    }

    /// True when the daily tick just landed on an autosave boundary.
    public func shouldAutosave(on date: GameDate) -> Bool {
        guard date.isFirstOfMonth else { return false }
        switch self {
        case .monthly:
            return true
        case .everyThreeMonths:
            return (date.month - 1) % 3 == 0
        case .everySixMonths:
            return date.month == 1 || date.month == 7
        case .yearly:
            return date.isFirstOfYear
        case .never:
            return false
        }
    }
}

/// The version of Gez that writes saves. Saves from any other version are
/// refused, never converted (owner, 2 Dec 2026: no backwards
/// compatibility). Raise it with every release ("Releasing a download" in
/// docs/HANDOFF.md); "0.2-kayser" was the first alpha.
public enum GameVersion {
    public static let current = "0.5"
}

public enum SaveGameError: Error, Equatable, Sendable, CustomStringConvertible {
    case unsupportedFormatVersion(Int)
    case otherGameVersion(String)
    case incompatibleWorldData(String)
    case corruptSaveData

    public var description: String {
        switch self {
        case .unsupportedFormatVersion(let version):
            return "Unsupported save format version \(version)."
        case .otherGameVersion(let version):
            let made = version.isEmpty ? "an older version of Gez" : "Gez \(version)"
            return "This save was made with \(made) and can't be loaded in Gez \(GameVersion.current). Start a new game."
        case .incompatibleWorldData(let detail):
            return "Save file does not match the current world data: \(detail)"
        case .corruptSaveData:
            return "Save file is corrupted or unreadable."
        }
    }
}

/// Summary information displayed in the Load Game menu.
public struct SaveMetadata: Equatable, Sendable, Codable {
    public var formatVersion: Int
    /// Version of Gez that wrote the save; "" for saves from before it was
    /// recorded (the Kayser alpha). Only read to refuse other versions.
    public var gameVersion: String
    public var name: String
    public var gameDate: GameDate
    public var playerTag: String?
    public var playerName: String?
    public var savedAt: Date
    public var isAutosave: Bool
    /// Phase 19: set for a multiplayer game (who played which country, the
    /// host's rules), so the host can continue it with the same friends.
    public var multiplayer: MultiplayerSaveInfo?
    /// Phase 26: true once a cheat command was used in this game.
    public var cheated: Bool
    /// Phase 28 (hooked in Phase 26): true for Ironman saves.
    public var ironman: Bool
    /// Phase 27/28: true when no custom nation exists or all custom nations stayed
    /// within the standard 200-point budget (read by Phase 28 achievements).
    public var customNationWithinBudget: Bool

    public init(
        formatVersion: Int = SaveSnapshot.currentFormatVersion,
        gameVersion: String = GameVersion.current,
        name: String,
        gameDate: GameDate,
        playerTag: String?,
        playerName: String?,
        savedAt: Date = Date(),
        isAutosave: Bool = false,
        multiplayer: MultiplayerSaveInfo? = nil,
        cheated: Bool = false,
        ironman: Bool = false,
        customNationWithinBudget: Bool = true
    ) {
        self.multiplayer = multiplayer
        self.cheated = cheated
        self.ironman = ironman
        self.customNationWithinBudget = customNationWithinBudget
        self.formatVersion = formatVersion
        self.gameVersion = gameVersion
        self.name = name
        self.gameDate = gameDate
        self.playerTag = playerTag
        self.playerName = playerName
        self.savedAt = savedAt
        self.isAutosave = isAutosave
    }

    private enum CodingKeys: String, CodingKey {
        case formatVersion, gameVersion, name, gameDate, playerTag, playerName, savedAt, isAutosave, multiplayer, cheated, ironman, customNationWithinBudget
    }

    // A save without a version still lists in the Load menu, so the player
    // is told why it can't load instead of seeing "corrupted".
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        formatVersion = try c.decode(Int.self, forKey: .formatVersion)
        gameVersion = try c.decodeIfPresent(String.self, forKey: .gameVersion) ?? ""
        name = try c.decode(String.self, forKey: .name)
        gameDate = try c.decode(GameDate.self, forKey: .gameDate)
        playerTag = try c.decodeIfPresent(String.self, forKey: .playerTag)
        playerName = try c.decodeIfPresent(String.self, forKey: .playerName)
        savedAt = try c.decode(Date.self, forKey: .savedAt)
        isAutosave = try c.decode(Bool.self, forKey: .isAutosave)
        multiplayer = try c.decodeIfPresent(MultiplayerSaveInfo.self, forKey: .multiplayer)
        cheated = try c.decodeIfPresent(Bool.self, forKey: .cheated) ?? false
        ironman = try c.decodeIfPresent(Bool.self, forKey: .ironman) ?? false
        customNationWithinBudget = try c.decodeIfPresent(Bool.self, forKey: .customNationWithinBudget) ?? true
    }

    /// False for saves from any other version of Gez.
    public var isLoadable: Bool { gameVersion == GameVersion.current }
}

public struct SaveEntry: Identifiable, Equatable, Sendable {
    public var id: String { url.path }
    public var url: URL
    public var metadata: SaveMetadata

    public init(url: URL, metadata: SaveMetadata) {
        self.url = url
        self.metadata = metadata
    }
}

/// Envelope written to `.gezsave` files on disk.
public struct SaveArchive: Sendable, Codable {
    public var metadata: SaveMetadata
    public var snapshot: SaveSnapshot

    public init(metadata: SaveMetadata, snapshot: SaveSnapshot) {
        self.metadata = metadata
        self.snapshot = snapshot
    }
}

/// Complete deterministic snapshot of every mutable field in a running simulation.
public struct SaveSnapshot: Sendable, Codable {
    public static let currentFormatVersion = 13

    public struct ProvincesSnapshot: Sendable, Codable {
        public var owner: [CountryID?]
        public var development: [Int]
        public var population: [Double]
        public var baseTax: [Double]
        public var production: [Double]
        public var religion: [Religion]
        public var majorityCulture: [CultureID]
        public var sufiOrders: [[SufiPresence]]
        public var fortLevel: [Int]
        public var fortGarrison: [Int]
        public var holder: [CharacterID?]
        public var cores: [Set<CountryID>]
        public var claims: [Set<CountryID>]
        public var claimExpiry: [[CountryID: GameDate]]
        public var occupiedBy: [CountryID?]
        public var occupationTarget: [CountryID?]
        public var occupationProgressDays: [Int]
        public var religiousUnrest: [Double]?
        public var conversionProgress: [Double]?
        public var assimilationProgress: [Double]?
        public var devastation: [Double]?
        public var famine: [Double]?
        public var lastNetMigration: [Double]?
    }

    public struct CountriesSnapshot: Sendable, Codable {
        public var color: [RGB]
        public var government: [GovernmentType]
        public var religion: [Religion]
        public var capital: [ProvinceID?]
        public var slavery: [Double]
        public var overlord: [CountryID?]
        public var subjectType: [SubjectType?]
        public var treasury: [Double]
        public var lastMonthlyIncome: [Double]
        public var lastMonthlyExpenses: [Double]
        public var learning: [Double]
        public var taxLevel: [[Double]]
        public var lastTax: [[Double]]
        public var lastUpkeep: [Double]
        public var lastInterest: [Double]
        public var inflation: [Double]
        public var debasing: [Bool]
        public var bankruptMonthsLeft: [Int]
        public var embargoes: [Set<CountryID>]
        public var tollPolicy: [TollPolicy]
        public var ruler: [CharacterID?]
        public var heir: [CharacterID?]
        public var council: [[CharacterID?]]
        public var succession: [SuccessionLaw]
        public var lastTrade: [Double]
        public var lastTolls: [Double]
        public var lastVassalTax: [Double]
        public var lastDebaseIncome: [Double]?
        public var lastWarRepsIn: [Double]?
        public var lastWarRepsOut: [Double]?
        public var lastSlotUpkeep: [Double]?
        public var prestige: [Double]?
        public var primaryCulture: [CultureID]?
        public var acceptedCultures: [Set<CultureID>]?
        public var courtLanguage: [String]
        public var courtLanguageTransitionMonths: [Int]
        public var courtLanguageChangedOn: [GameDate?]
        public var adjective: [String]
        public var rankOverride: [GovernmentRank?]
    }

    public struct PopsSnapshot: Sendable, Codable {
        public var province: [ProvinceID]
        public var culture: [CultureID]
        public var religion: [Religion]
        public var sect: [Sect?]
        public var socialClass: [SocialClass]
        public var size: [Double]
        public var satisfaction: [Double]
        public var cultureLanguages: [String]
    }

    public struct EconomySnapshot: Sendable, Codable {
        public var marketPrice: [Double]
        public var marketSupply: [Double]
        public var marketDemand: [Double]
        public var marketMet: [Double]
        public var marketImports: [Double]
        public var marketPendingDemand: [Double]
        public var provinceMarket: [MarketID]
        public var routes: [TradeRoute]
        public var producerShare: [Double]
        public var producerOutput: [Double]
        public var producerValue: [Double]
        public var buildingLevel: [Int]
        public var constructions: [Construction]
        public var workshopOutput: [Double]
        public var workshopValue: [Double]
    }

    public struct FinanceSnapshot: Sendable, Codable {
        public var bankCapital: [Double]
        public var loans: [Loan]
    }

    public struct PeopleSnapshot: Sendable, Codable {
        public var characters: CharacterTable
        public var genes: CharacterGeneTable
        public var genesRngState: UInt64
        public var chronicle: [ChronicleEntry]
        public var refusing: Set<CharacterID>
    }

    public struct GovernmentSnapshot: Sendable, Codable {
        public var stability: [Int]
        public var laws: [[Int]]
        public var pending: [[PendingLaw]]
        public var reforms: [[Int]]
        public var reformProgress: [Double]
        public var estates: [[EstateID]]
        public var loyalty: [[Double]]
        public var power: [[Double]]
        public var crownPower: [Double]
        public var contentment: [[Double]]
        public var privileges: [Set<Int>]
        public var grudge: [[Double]]
        public var effects: [Effects]
    }

    public struct MilitarySnapshot: Sendable, Codable {
        public var armies: ArmyTable
        public var manpower: [Double]
        public var maxManpower: [Double]
        public var lastArmyUpkeep: [Double]
        public var lastAttritionLosses: [Int]
        public var battles: [Battle]
        public var recentBattles: [BattleReport]
        public var sieges: [Siege]
        public var provinceManpower: ProvinceManpowerTable
    }

    public struct NavySnapshot: Sendable, Codable {
        public var ships: ShipTable
        public var fleets: FleetTable
        public var constructions: [ShipConstruction]
        public var sailors: [Double]
        public var maxSailors: [Double]
        public var lastNavyUpkeep: [Double]
        public var lastAttritionLosses: [Int]
        public var battles: [NavalBattle]
        public var recentBattles: [NavalBattleReport]
        public var blockadedProvinces: Set<ProvinceID>
    }

    public var formatVersion: Int
    public var date: GameDate
    public var ticksRun: Int
    public var randomState: UInt64
    public var humanCountries: Set<CountryID>
    public var provinces: ProvincesSnapshot
    public var countries: CountriesSnapshot
    public var pops: PopsSnapshot
    public var economy: EconomySnapshot
    public var finance: FinanceSnapshot
    public var people: PeopleSnapshot
    public var government: GovernmentSnapshot
    public var military: MilitarySnapshot
    public var navy: NavySnapshot?
    public var diplomacy: Diplomacy
    public var faith: FaithState?
    public var calamity: CalamityState?
    public var unrest: UnrestState?
    public var tech: TechState?
    public var events: EventsState?
    public var ai: AIState?
    public var history: HistoryState?
    /// Ruling systems and formed nations (Phase 20.8); nil in older saves.
    public var rulings: RulingState?
    /// Mission tree progress and chosen forks (Phase 21).
    public var missions: MissionsState
    /// Fog of war on or off (v0.5, format 6).
    public var fogOfWar: Bool
    /// Game-managed trade settings (v0.5, format 6).
    public var tradeAuto: TradeAutomationState
    /// Plots, secrets, hooks, prisoners, and exiles (Phase 23, format 7).
    public var intrigue: IntrigueState
    /// Spy networks, strikes, and Espionage CBs (Phase 24, format 10).
    public var spies: EspionageState
    /// Great Powers rankings, scores, and grace periods (Phase 25, format 8).
    public var greatPowers: GreatPowersState
    /// Historical Ages, goals, splendor, and unlocked bonuses (Phase 25, format 9).
    public var ages: AgesState
    /// True once any cheat console command has been used (Phase 26, format 11).
    public var cheated: Bool
    /// True when started in Ironman mode (Phase 28 hook, format 11).
    public var ironman: Bool
    /// Custom nations created at game start (Phase 27, format 12).
    public var customNations: [CustomNationDesign]
    /// True when no custom nation exists or all custom nations stayed within 200 pts (Phase 27/28, format 12).
    public var customNationWithinBudget: Bool

    public init(capturing simulation: Simulation) {
        let w = simulation.world
        self.formatVersion = Self.currentFormatVersion
        self.date = simulation.date
        self.ticksRun = simulation.ticksRun
        self.randomState = simulation.random.rawState
        self.humanCountries = w.humanCountries

        self.provinces = ProvincesSnapshot(
            owner: w.provinces.owner,
            development: w.provinces.development,
            population: w.provinces.population,
            baseTax: w.provinces.baseTax,
            production: w.provinces.production,
            religion: w.provinces.religion,
            majorityCulture: w.provinces.majorityCulture,
            sufiOrders: w.provinces.sufiOrders,
            fortLevel: w.provinces.fortLevel,
            fortGarrison: w.provinces.fortGarrison,
            holder: w.provinces.holder,
            cores: w.provinces.cores,
            claims: w.provinces.claims,
            claimExpiry: w.provinces.claimExpiry,
            occupiedBy: w.provinces.occupiedBy,
            occupationTarget: w.provinces.occupationTarget,
            occupationProgressDays: w.provinces.occupationProgressDays,
            religiousUnrest: w.provinces.religiousUnrest,
            conversionProgress: w.provinces.conversionProgress,
            assimilationProgress: w.provinces.assimilationProgress,
            devastation: w.provinces.devastation,
            famine: w.provinces.famine,
            lastNetMigration: w.provinces.lastNetMigration
        )

        self.countries = CountriesSnapshot(
            color: w.countries.color,
            government: w.countries.government,
            religion: w.countries.religion,
            capital: w.countries.capital,
            slavery: w.countries.slavery,
            overlord: w.countries.overlord,
            subjectType: w.countries.subjectType,
            treasury: w.countries.treasury,
            lastMonthlyIncome: w.countries.lastMonthlyIncome,
            lastMonthlyExpenses: w.countries.lastMonthlyExpenses,
            learning: w.countries.learning,
            taxLevel: w.countries.taxLevel,
            lastTax: w.countries.lastTax,
            lastUpkeep: w.countries.lastUpkeep,
            lastInterest: w.countries.lastInterest,
            inflation: w.countries.inflation,
            debasing: w.countries.debasing,
            bankruptMonthsLeft: w.countries.bankruptMonthsLeft,
            embargoes: w.countries.embargoes,
            tollPolicy: w.countries.tollPolicy,
            ruler: w.countries.ruler,
            heir: w.countries.heir,
            council: w.countries.council,
            succession: w.countries.succession,
            lastTrade: w.countries.lastTrade,
            lastTolls: w.countries.lastTolls,
            lastVassalTax: w.countries.lastVassalTax,
            lastDebaseIncome: w.countries.lastDebaseIncome,
            lastWarRepsIn: w.countries.lastWarRepsIn,
            lastWarRepsOut: w.countries.lastWarRepsOut,
            lastSlotUpkeep: w.countries.lastSlotUpkeep,
            prestige: w.countries.prestige,
            primaryCulture: w.countries.primaryCulture,
            acceptedCultures: w.countries.acceptedCultures,
            courtLanguage: w.countries.courtLanguage.map {
                $0.index >= 0 && $0.index < w.languages.count ? w.languages.key[$0.index] : ""
            },
            courtLanguageTransitionMonths: w.countries.courtLanguageTransitionMonths,
            courtLanguageChangedOn: w.countries.courtLanguageChangedOn,
            adjective: w.countries.adjective,
            rankOverride: w.countries.rankOverride
        )

        self.pops = PopsSnapshot(
            province: w.pops.province,
            culture: w.pops.culture,
            religion: w.pops.religion,
            sect: w.pops.sect,
            socialClass: w.pops.socialClass,
            size: w.pops.size,
            satisfaction: w.pops.satisfaction,
            cultureLanguages: w.cultures.language.map {
                $0.index >= 0 && $0.index < w.languages.count ? w.languages.key[$0.index] : ""
            }
        )

        self.economy = EconomySnapshot(
            marketPrice: w.economy.markets.price,
            marketSupply: w.economy.markets.supply,
            marketDemand: w.economy.markets.demand,
            marketMet: w.economy.markets.met,
            marketImports: w.economy.markets.imports,
            marketPendingDemand: w.economy.markets.pendingDemand,
            provinceMarket: w.economy.provinceMarket,
            routes: w.economy.routes,
            producerShare: w.economy.producers.share,
            producerOutput: w.economy.producers.output,
            producerValue: w.economy.producers.value,
            buildingLevel: w.economy.buildings.level,
            constructions: w.economy.buildings.constructions,
            workshopOutput: w.economy.workshopOutput,
            workshopValue: w.economy.workshopValue
        )

        self.finance = FinanceSnapshot(
            bankCapital: w.finance.banks.capital,
            loans: w.finance.loans
        )

        self.people = PeopleSnapshot(
            characters: w.people.characters,
            genes: w.people.genes,
            genesRngState: w.people.genesRngState,
            chronicle: w.people.chronicle,
            refusing: w.people.refusing
        )

        self.government = GovernmentSnapshot(
            stability: w.government.stability,
            laws: w.government.laws,
            pending: w.government.pending,
            reforms: w.government.reforms,
            reformProgress: w.government.reformProgress,
            estates: w.government.estates,
            loyalty: w.government.loyalty,
            power: w.government.power,
            crownPower: w.government.crownPower,
            contentment: w.government.contentment,
            privileges: w.government.privileges,
            grudge: w.government.grudge,
            effects: w.government.effects
        )

        self.military = MilitarySnapshot(
            armies: w.military.armies,
            manpower: w.military.manpower,
            maxManpower: w.military.maxManpower,
            lastArmyUpkeep: w.military.lastArmyUpkeep,
            lastAttritionLosses: w.military.lastAttritionLosses,
            battles: w.military.battles,
            recentBattles: w.military.recentBattles,
            sieges: w.military.sieges,
            provinceManpower: w.military.provinceManpower
        )

        self.navy = NavySnapshot(
            ships: w.navy.ships,
            fleets: w.navy.fleets,
            constructions: w.navy.constructions,
            sailors: w.navy.sailors,
            maxSailors: w.navy.maxSailors,
            lastNavyUpkeep: w.navy.lastNavyUpkeep,
            lastAttritionLosses: w.navy.lastAttritionLosses,
            battles: w.navy.battles,
            recentBattles: w.navy.recentBattles,
            blockadedProvinces: w.navy.blockadedProvinces
        )

        self.diplomacy = w.diplomacy
        self.faith = w.faith
        self.calamity = w.calamity
        self.unrest = w.unrest
        self.tech = w.tech
        self.events = w.events
        self.ai = w.ai
        self.history = w.history
        self.rulings = w.rulings
        self.missions = w.missions
        self.fogOfWar = w.fogOfWar
        self.tradeAuto = w.tradeAuto
        self.intrigue = w.intrigue
        self.spies = w.spies
        self.greatPowers = w.greatPowers
        self.ages = w.ages
        self.cheated = w.cheated
        self.ironman = w.ironman
        self.customNations = w.customNations
        self.customNationWithinBudget = w.customNationWithinBudget
    }

    /// Rebuilds an identical `Simulation` using a freshly created static base `World`.
    public func restore(onto baseWorldFactory: () throws -> World = { Scenario1453.makeWorld() }) throws -> Simulation {
        guard formatVersion == Self.currentFormatVersion else {
            throw SaveGameError.unsupportedFormatVersion(formatVersion)
        }
        var w = try baseWorldFactory()

        // Phase 27: recreate any custom-nation country slots before validating array counts.
        if !customNations.isEmpty {
            CustomNationBuilder.appendEmptySlots(for: customNations, to: &w)
        }

        guard provinces.owner.count == w.provinces.count else {
            throw SaveGameError.incompatibleWorldData("province count mismatch (\(provinces.owner.count) vs \(w.provinces.count))")
        }
        guard countries.treasury.count == w.countries.count else {
            throw SaveGameError.incompatibleWorldData("country count mismatch (\(countries.treasury.count) vs \(w.countries.count))")
        }
        guard pops.province.count == pops.size.count,
              pops.culture.count == pops.size.count,
              pops.religion.count == pops.size.count,
              pops.sect.count == pops.size.count,
              pops.socialClass.count == pops.size.count,
              pops.satisfaction.count == pops.size.count else {
            throw SaveGameError.incompatibleWorldData("pop row array length mismatch")
        }
        guard economy.producerOutput.count == w.economy.producers.count else {
            throw SaveGameError.incompatibleWorldData("producer row count mismatch")
        }
        guard economy.buildingLevel.count == w.economy.buildings.level.count else {
            throw SaveGameError.incompatibleWorldData("building slot count mismatch")
        }
        guard finance.bankCapital.count == w.finance.banks.count else {
            throw SaveGameError.incompatibleWorldData("bank count mismatch")
        }

        w.humanCountries = humanCountries

        w.provinces.owner = provinces.owner
        w.provinces.development = provinces.development
        w.provinces.population = provinces.population
        w.provinces.baseTax = provinces.baseTax
        w.provinces.production = provinces.production
        w.provinces.religion = provinces.religion
        w.provinces.majorityCulture = provinces.majorityCulture
        w.provinces.sufiOrders = provinces.sufiOrders
        w.provinces.fortLevel = provinces.fortLevel
        w.provinces.fortGarrison = provinces.fortGarrison
        w.provinces.holder = provinces.holder
        w.provinces.cores = provinces.cores
        w.provinces.claims = provinces.claims
        w.provinces.claimExpiry = provinces.claimExpiry
        w.provinces.occupiedBy = provinces.occupiedBy
        w.provinces.occupationTarget = provinces.occupationTarget
        w.provinces.occupationProgressDays = provinces.occupationProgressDays
        if let v = provinces.religiousUnrest, v.count == w.provinces.count { w.provinces.religiousUnrest = v }
        if let v = provinces.conversionProgress, v.count == w.provinces.count { w.provinces.conversionProgress = v }
        if let v = provinces.assimilationProgress, v.count == w.provinces.count { w.provinces.assimilationProgress = v }
        if let v = provinces.devastation, v.count == w.provinces.count { w.provinces.devastation = v }
        if let v = provinces.famine, v.count == w.provinces.count { w.provinces.famine = v }
        if let v = provinces.lastNetMigration, v.count == w.provinces.count { w.provinces.lastNetMigration = v }

        w.countries.color = countries.color
        w.countries.government = countries.government
        w.countries.religion = countries.religion
        w.countries.capital = countries.capital
        w.countries.slavery = countries.slavery
        w.countries.overlord = countries.overlord
        w.countries.subjectType = countries.subjectType
        w.countries.treasury = countries.treasury
        w.countries.lastMonthlyIncome = countries.lastMonthlyIncome
        w.countries.lastMonthlyExpenses = countries.lastMonthlyExpenses
        w.countries.learning = countries.learning
        w.countries.taxLevel = countries.taxLevel
        w.countries.lastTax = countries.lastTax
        w.countries.lastUpkeep = countries.lastUpkeep
        w.countries.lastInterest = countries.lastInterest
        w.countries.inflation = countries.inflation
        w.countries.debasing = countries.debasing
        w.countries.bankruptMonthsLeft = countries.bankruptMonthsLeft
        w.countries.embargoes = countries.embargoes
        w.countries.tollPolicy = countries.tollPolicy
        w.countries.ruler = countries.ruler
        w.countries.heir = countries.heir
        w.countries.council = countries.council
        w.countries.succession = countries.succession
        w.countries.lastTrade = countries.lastTrade
        w.countries.lastTolls = countries.lastTolls
        w.countries.lastVassalTax = countries.lastVassalTax
        if let v = countries.lastDebaseIncome, v.count == w.countries.count { w.countries.lastDebaseIncome = v }
        if let v = countries.lastWarRepsIn, v.count == w.countries.count { w.countries.lastWarRepsIn = v }
        if let v = countries.lastWarRepsOut, v.count == w.countries.count { w.countries.lastWarRepsOut = v }
        if let v = countries.lastSlotUpkeep, v.count == w.countries.count { w.countries.lastSlotUpkeep = v }
        if let v = countries.prestige, v.count == w.countries.count { w.countries.prestige = v }
        if let v = countries.primaryCulture, v.count == w.countries.count { w.countries.primaryCulture = v }
        if let v = countries.acceptedCultures, v.count == w.countries.count { w.countries.acceptedCultures = v }
        w.countries.courtLanguage = countries.courtLanguage.enumerated().map { idx, key in
            w.languages.id(forKey: key) ?? LanguageSystem.primaryLanguage(w, CountryID(idx))
        }
        w.countries.courtLanguageTransitionMonths = countries.courtLanguageTransitionMonths
        w.countries.courtLanguageChangedOn = countries.courtLanguageChangedOn
        w.countries.adjective = countries.adjective
        w.countries.rankOverride = countries.rankOverride

        w.pops.restore(
            provinceCount: w.provinces.count,
            province: pops.province,
            culture: pops.culture,
            religion: pops.religion,
            sect: pops.sect,
            socialClass: pops.socialClass,
            size: pops.size,
            satisfaction: pops.satisfaction
        )
        for (idx, key) in pops.cultureLanguages.enumerated() where idx < w.cultures.count {
            if let lid = w.languages.id(forKey: key) {
                w.cultures.setLanguage(CultureID(idx), to: lid)
            }
        }

        w.economy.markets.price = economy.marketPrice
        w.economy.markets.supply = economy.marketSupply
        w.economy.markets.demand = economy.marketDemand
        w.economy.markets.met = economy.marketMet
        w.economy.markets.imports = economy.marketImports
        w.economy.markets.pendingDemand = economy.marketPendingDemand
        w.economy.provinceMarket = economy.provinceMarket
        w.economy.routes = economy.routes
        w.economy.producers.share = economy.producerShare
        w.economy.producers.output = economy.producerOutput
        w.economy.producers.value = economy.producerValue
        w.economy.buildings.level = economy.buildingLevel
        w.economy.buildings.constructions = economy.constructions
        w.economy.workshopOutput = economy.workshopOutput
        w.economy.workshopValue = economy.workshopValue

        w.finance.banks.capital = finance.bankCapital
        w.finance.loans = finance.loans

        w.people.characters = people.characters
        w.people.genes = people.genes
        w.people.genesRngState = people.genesRngState
        w.people.chronicle = people.chronicle
        w.people.refusing = people.refusing

        w.government.stability = government.stability
        w.government.laws = government.laws
        w.government.pending = government.pending
        w.government.reforms = government.reforms
        w.government.reformProgress = government.reformProgress
        w.government.estates = government.estates
        w.government.loyalty = government.loyalty
        w.government.power = government.power
        w.government.crownPower = government.crownPower
        w.government.contentment = government.contentment
        w.government.privileges = government.privileges
        w.government.grudge = government.grudge
        w.government.effects = government.effects

        w.military.armies = military.armies
        w.military.manpower = military.manpower
        w.military.maxManpower = military.maxManpower
        w.military.lastArmyUpkeep = military.lastArmyUpkeep
        w.military.lastAttritionLosses = military.lastAttritionLosses
        w.military.battles = military.battles
        w.military.recentBattles = military.recentBattles
        w.military.sieges = military.sieges
        w.military.provinceManpower = military.provinceManpower

        if let navy {
            w.navy.ships = navy.ships
            w.navy.fleets = navy.fleets
            w.navy.constructions = navy.constructions
            w.navy.sailors = navy.sailors
            w.navy.maxSailors = navy.maxSailors
            w.navy.lastNavyUpkeep = navy.lastNavyUpkeep
            w.navy.lastAttritionLosses = navy.lastAttritionLosses
            w.navy.battles = navy.battles
            w.navy.recentBattles = navy.recentBattles
            w.navy.blockadedProvinces = navy.blockadedProvinces
        }

        w.diplomacy = diplomacy
        if let faith {
            w.faith = faith
        }
        if let calamity {
            w.calamity = calamity
            w.calamity.resize(provinces: w.provinces.count)
        }
        if let unrest {
            w.unrest = unrest
            w.unrest.resize(provinces: w.provinces.count, countries: w.countries.count)
        }
        if let tech {
            w.tech = tech
            w.tech.resize(
                countries: w.countries.count,
                provinces: w.provinces.count,
                institutions: w.techRules.institutions.count
            )
        }
        if let events {
            w.events = events
            w.events.resize(countries: w.countries.count)
        }
        w.fogOfWar = fogOfWar
        w.tradeAuto = tradeAuto
        w.tradeAuto.resize(countries: w.countries.count)
        if let ai {
            w.ai = ai
            w.ai.resize(countries: w.countries.count)
        } else {
            // Old saves default to Historical AI and recompute initial goal state.
            w.ai = AIState()
            w.ai.setting = .historical
            w.ai.resize(countries: w.countries.count)
            AIGoalSystem.updateGoals(&w, date: date)
        }

        if let history {
            w.history = history
        } else {
            // Old saves start recording from the loaded date onward.
            w.history = HistoryState()
            HistorySystem.ensureInitialized(&w, date: date)
        }

        // Old saves keep the fresh 1453 ruling state from the base world.
        if let rulings {
            RulingEngine.adopt(rulings, into: &w, date: date)
        }
        FormableSystem.reapplyIdentity(&w)
        w.missions = missions
        w.missions.resize(countries: w.countries.count)
        w.intrigue = intrigue
        w.intrigue.resize(countries: w.countries.count)
        w.spies = spies
        w.greatPowers = greatPowers
        w.greatPowers.resize(countries: w.countries.count)
        w.ages = ages
        w.ages.resize(countries: w.countries.count)
        w.cheated = cheated
        w.ironman = ironman
        w.customNations = customNations
        w.customNationWithinBudget = customNationWithinBudget

        return Simulation(
            restoringWorld: w,
            date: date,
            random: GameRandom(seed: randomState),
            ticksRun: ticksRun
        )
    }
}

/// Manages local save files (`*.gezsave`) and single-file autosaves via `FileManager`.
public enum SaveStorage {
    public static let fileExtension = "gezsave"
    public static let autosaveFileName = "autosave"

    public static func defaultDirectory() throws -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = base.appendingPathComponent("Gez", isDirectory: true)
            .appendingPathComponent("Saves", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    public static func sanitizedName(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let forbidden = CharacterSet(charactersIn: "/\\:?%*|\"<>")
        let parts = trimmed.components(separatedBy: forbidden).filter { !$0.isEmpty }
        let joined = parts.joined(separator: "_")
        return joined.isEmpty ? "save" : joined
    }

    public static func encodeArchive(
        _ simulation: Simulation,
        name: String,
        playerTag: String?,
        isAutosave: Bool = false,
        savedAt: Date = Date(),
        multiplayer: MultiplayerSaveInfo? = nil
    ) throws -> Data {
        let playerID = playerTag.flatMap { simulation.world.countries.id(forTag: $0) }
        let playerName = playerID.map { simulation.world.countries.name[$0.index] }
        let metadata = SaveMetadata(
            formatVersion: SaveSnapshot.currentFormatVersion,
            gameVersion: GameVersion.current,
            name: name,
            gameDate: simulation.date,
            playerTag: playerTag,
            playerName: playerName,
            savedAt: savedAt,
            isAutosave: isAutosave,
            multiplayer: multiplayer,
            cheated: simulation.world.cheated,
            ironman: simulation.world.ironman,
            customNationWithinBudget: simulation.world.customNationWithinBudget
        )
        let archive = SaveArchive(
            metadata: metadata,
            snapshot: SaveSnapshot(capturing: simulation)
        )
        let encoder = JSONEncoder()
        return try encoder.encode(archive)
    }

    public static func decodeArchive(
        from data: Data,
        baseWorldFactory: () throws -> World = { Scenario1453.makeWorld() }
    ) throws -> (simulation: Simulation, metadata: SaveMetadata) {
        // Check the version first: an older save's world may not even decode.
        struct Header: Decodable { var metadata: SaveMetadata }
        if let header = try? JSONDecoder().decode(Header.self, from: data),
           header.metadata.gameVersion != GameVersion.current {
            throw SaveGameError.otherGameVersion(header.metadata.gameVersion)
        }
        let archive: SaveArchive
        do {
            archive = try JSONDecoder().decode(SaveArchive.self, from: data)
        } catch {
            throw SaveGameError.corruptSaveData
        }
        guard archive.metadata.formatVersion == SaveSnapshot.currentFormatVersion else {
            throw SaveGameError.unsupportedFormatVersion(archive.metadata.formatVersion)
        }
        let sim = try archive.snapshot.restore(onto: baseWorldFactory)
        return (sim, archive.metadata)
    }

    @discardableResult
    public static func save(
        _ simulation: Simulation,
        name: String,
        playerTag: String?,
        isAutosave: Bool = false,
        in directory: URL? = nil,
        savedAt: Date = Date(),
        multiplayer: MultiplayerSaveInfo? = nil
    ) throws -> URL {
        let dir = try directory ?? defaultDirectory()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let safe = isAutosave ? autosaveFileName : sanitizedName(name)
        let url = dir.appendingPathComponent("\(safe).\(fileExtension)")
        let data = try encodeArchive(
            simulation,
            name: name,
            playerTag: playerTag,
            isAutosave: isAutosave,
            savedAt: savedAt,
            multiplayer: multiplayer
        )
        try data.write(to: url, options: .atomic)
        return url
    }

    @discardableResult
    public static func autosave(
        _ simulation: Simulation,
        playerTag: String?,
        in directory: URL? = nil,
        savedAt: Date = Date()
    ) throws -> URL {
        try save(
            simulation,
            name: "Autosave",
            playerTag: playerTag,
            isAutosave: true,
            in: directory,
            savedAt: savedAt
        )
    }

    public static func load(
        from url: URL,
        baseWorldFactory: () throws -> World = { Scenario1453.makeWorld() }
    ) throws -> (simulation: Simulation, metadata: SaveMetadata) {
        let data = try Data(contentsOf: url)
        return try decodeArchive(from: data, baseWorldFactory: baseWorldFactory)
    }

    public static func listSaves(in directory: URL? = nil) -> [SaveEntry] {
        guard let dir = try? (directory ?? defaultDirectory()),
              let files = try? FileManager.default.contentsOfDirectory(
                at: dir,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
              ) else {
            return []
        }
        var entries: [SaveEntry] = []
        let decoder = JSONDecoder()
        for url in files where url.pathExtension == fileExtension {
            guard let data = try? Data(contentsOf: url),
                  let archive = try? decoder.decode(SaveArchive.self, from: data) else {
                continue
            }
            entries.append(SaveEntry(url: url, metadata: archive.metadata))
        }
        return entries.sorted { lhs, rhs in
            if lhs.metadata.savedAt != rhs.metadata.savedAt {
                return lhs.metadata.savedAt > rhs.metadata.savedAt
            }
            return lhs.url.lastPathComponent < rhs.url.lastPathComponent
        }
    }

    public static func deleteSave(at url: URL) throws {
        try FileManager.default.removeItem(at: url)
    }
}
