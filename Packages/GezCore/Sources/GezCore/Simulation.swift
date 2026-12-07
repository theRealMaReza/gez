/// Owns the world state and advances it one day at a time.
///
/// The tick order is fixed and documented here so results are deterministic:
/// 1. advance the date
/// 2. daily systems (movement, sieges, battles: later milestones)
/// 3. monthly systems on the 1st of each month
/// 4. yearly systems on 1 January
public final class Simulation {
    public private(set) var date: GameDate
    public var world: World
    public internal(set) var random: GameRandom
    public private(set) var ticksRun: Int = 0
    /// When enabled by an interactive front-end, newly started battles involving a human
    /// country pause before resolving day 1 so the player can choose Lead in Person vs Auto-Resolve.
    public var interceptHumanBattles: Bool = false
    public var pendingHumanBattleID: String?
    public var activeTacticalBattleID: String?
    public var autoResolveBattleIDs: Set<String> = []

    public init(world: World, startDate: GameDate, seed: UInt64 = 1453) {
        self.world = world
        self.date = startDate
        self.random = GameRandom(seed: seed)
    }

    /// Restores a previously saved simulation with its exact RNG stream and tick counter.
    public init(restoringWorld world: World, date: GameDate, random: GameRandom, ticksRun: Int) {
        self.world = world
        self.date = date
        self.random = random
        self.ticksRun = ticksRun
    }

    public func advance(days: Int) {
        for _ in 0..<max(0, days) {
            tick()
        }
    }

    /// Launches a storm assault on a breached fort using the simulation's RNG stream.
    @discardableResult
    public func assaultFort(in province: ProvinceID, attacker: CountryID) -> AssaultResult {
        SiegeSystem.assaultFort(&world, province: province, attacker: attacker, date: date, random: &random)
    }

    public func tick() {
        HistorySystem.ensureInitialized(&world, date: date)
        date.advanceOneDay()
        ticksRun += 1

        // Daily systems go here.
        ArmySystem.runDaily(&world, date: date, random: &random)
        NavySystem.runDaily(&world, date: date, random: &random)
        NavyBattleSystem.runDaily(&world, date: date, random: &random)
        if interceptHumanBattles {
            BattleSystem.detectAndReinforceBattles(&world, date: date, random: &random)
            // Every new battle of the player's waits (day 0) until the player
            // has chosen for it; they are asked one at a time, so two battles
            // starting on the same day both get the question.
            var skipIDs = Set<String>()
            if !world.humanCountries.isEmpty {
                for b in world.military.battles where b.dayCount == 0 && !autoResolveBattleIDs.contains(b.id) {
                    if world.humanCountries.contains(b.attackerCountry) || world.humanCountries.contains(b.defenderCountry) {
                        skipIDs.insert(b.id)
                        if pendingHumanBattleID == nil && activeTacticalBattleID == nil {
                            pendingHumanBattleID = b.id
                        }
                    }
                }
            }
            if let pid = pendingHumanBattleID { skipIDs.insert(pid) }
            if let aid = activeTacticalBattleID { skipIDs.insert(aid) }
            BattleSystem.advanceActiveBattles(&world, date: date, random: &random, skipBattleIDs: skipIDs)
            BattleSystem.advanceUnfortifiedOccupation(&world)
        } else {
            BattleSystem.runDaily(&world, date: date, random: &random)
        }
        SiegeSystem.runDaily(&world, date: date, random: &random)
        DiplomacySystem.runDaily(&world, date: date)
        if date.day % 7 == 1 {
            DiplomacyAISystem.runWeeklyMilitary(&world, date: date)
        }

        if date.isFirstOfMonth {
            TradeSystem.refreshPaths(&world)
            EconomySystem.runMonthly(&world)
            BuildingSystem.runMonthly(&world)
            ArmySystem.runMonthly(&world, date: date, random: &random)
            NavySystem.runMonthly(&world)
            SiegeSystem.runMonthly(&world)
            FinanceSystem.runMonthly(&world)
            FinanceSystem.runAI(&world)
            TradeSystem.runAI(&world, month: date.month)
            TradeAdvisor.runMonthly(&world)
            BuildingSystem.runAI(&world, month: date.month, date: date)
            ArmySystem.runAI(&world, month: date.month, date: date)
            NavySystem.runAI(&world)
            PopulationSystem.runMonthly(&world, date: date)
            PlagueSystem.runMonthly(&world, date: date, random: &random)
            FamineSystem.runMonthly(&world, date: date, random: &random)
            QuakeSystem.runMonthly(&world, date: date, random: &random)
            GreatPowersSystem.runMonthly(&world, date: date, random: &random)
            FaithSystem.runMonthly(&world, date: date, random: &random)
            MovementSystem.runMonthly(&world, date: date, random: &random)
            AgesSystem.runMonthly(&world, date: date, random: &random)
            CultureSystem.runMonthly(&world, date: date, random: &random)
            CharacterSystem.runMonthly(&world, date: date, random: &random)
            VassalSystem.runMonthly(&world, date: date, random: &random)
            PlotSystem.runMonthly(&world, date: date, random: &random)
            SpySystem.runMonthly(&world, date: date, random: &random)
            SpyAISystem.runMonthly(&world, date: date, random: &random)
            RulingEngine.runMonthly(&world, date: date, random: &random)
            GovernmentSystem.runMonthly(&world, date: date, random: &random)
            TechSystem.runMonthly(&world, date: date, random: &random)
            UnrestSystem.runMonthly(&world, date: date, random: &random)
            DiplomacySystem.runMonthly(&world, date: date, random: &random)
            DiplomacyAISystem.runMonthly(&world, date: date, random: &random)
            EventSystem.runMonthly(&world, date: date, random: &random)
            MissionSystem.runMonthly(&world, date: date, random: &random)
        }

        if date.isFirstOfYear {
            CharacterSystem.runYearly(&world, date: date, random: &random)
            VassalSystem.runYearly(&world, date: date, random: &random)
            RulingEngine.runYearly(&world, date: date, random: &random)
            HistorySystem.recordYearlySnapshot(&world, date: date)
        }
    }
}
