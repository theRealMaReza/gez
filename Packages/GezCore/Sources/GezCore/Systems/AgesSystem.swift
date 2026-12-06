import Foundation

/// Monthly Age transitions, goal evaluation, splendor accrual, and bonus unlocking (Phase 25).
public enum AgesSystem {

    /// Initializes the Ages state at scenario start (Age of Discovery, 1453).
    public static func initialize(_ world: inout World, date: GameDate) {
        world.ages.resize(countries: world.countries.count)
        world.ages.currentAge = .discovery
        world.ages.ageStartDate = date
        evaluateGoals(&world)
    }

    /// Monthly tick: checks for Age transition, evaluates goals, awards splendor, and lets AI buy bonuses.
    public static func runMonthly(_ world: inout World, date: GameDate, random: inout GameRandom) {
        let C = world.countries.count
        guard C > 0 else { return }
        world.ages.resize(countries: C)

        // 1. Check for historical Age transition.
        if let nextAge = nextAgeIfTriggered(world, date: date) {
            transition(to: nextAge, date: date, in: &world)
        }

        // 2. Evaluate all 6 goals for every landed country.
        let provCount = evaluateGoals(&world)

        // 3. Award monthly splendor (+1 base, +2 per met goal) and let AI unlock bonuses.
        var splendor = world.ages.splendor
        let masks = world.ages.metGoalsMask
        for c in 0..<C where provCount[c] > 0 {
            let gain = AgeRules.baseMonthlySplendor + Double(masks[c].nonzeroBitCount) * AgeRules.splendorPerMetGoal
            splendor[c] = min(AgeRules.maxStoredSplendor, splendor[c] + gain)
        }
        world.ages.splendor = splendor

        runAIBonusSpending(&world, provCount: provCount, random: &random)
    }

    /// Returns the next Age if its historical trigger has been reached, or `nil`.
    public static func nextAgeIfTriggered(_ world: World, date: GameDate) -> AgeKind? {
        switch world.ages.currentAge {
        case .discovery:
            if world.faith.reformationStarted || date.year >= AgeRules.reformationFallbackYear {
                return .reformation
            }
            return nil
        case .reformation:
            return date.year >= AgeRules.absolutismStartYear ? .absolutism : nil
        case .absolutism:
            return date.year >= AgeRules.revolutionsStartYear ? .revolutions : nil
        case .revolutions:
            return nil
        }
    }

    /// Transitions the world into `newAge`, resetting splendor and Age bonuses (EU4 rule).
    public static func transition(to newAge: AgeKind, date: GameDate, in world: inout World) {
        let C = world.countries.count
        world.ages.resize(countries: C)
        world.ages.currentAge = newAge
        world.ages.ageStartDate = date
        world.ages.splendor = Array(repeating: 0.0, count: C)
        world.ages.metGoalsMask = Array(repeating: 0, count: C)
        world.ages.unlockedBonusesMask = Array(repeating: 0, count: C)
    }

    /// Validates whether `country` can unlock Age bonus `index` (0...5) in the current Age.
    public static func canUnlockBonus(_ index: Int, for country: CountryID, in world: World) -> AgeBonusValidation {
        let c = country.index
        guard c >= 0 && c < world.countries.count else {
            return .invalid(reason: "Invalid country.")
        }
        guard index >= 0 && index < AgeRules.bonusesPerAge else {
            return .invalid(reason: "Invalid age bonus.")
        }
        guard c < world.ages.splendor.count else {
            return .invalid(reason: "Ages state not initialized.")
        }
        if world.ages.hasBonus(index, for: country) {
            return .invalid(reason: "This age bonus is already unlocked.")
        }
        if world.ages.splendor[c] < AgeRules.bonusSplendorCost {
            return .invalid(reason: "Requires \(Int(AgeRules.bonusSplendorCost)) splendor.")
        }
        return .valid
    }

    /// Unlocks Age bonus `index` for `country`, spending 400 splendor.
    @discardableResult
    public static func unlockBonus(_ index: Int, for country: CountryID, in world: inout World) -> AgeBonusValidation {
        let check = canUnlockBonus(index, for: country, in: world)
        guard check.isValid else { return check }
        let c = country.index
        var sp = world.ages.splendor
        var masks = world.ages.unlockedBonusesMask
        sp[c] = max(0.0, sp[c] - AgeRules.bonusSplendorCost)
        masks[c] |= UInt8(1 << index)
        world.ages.splendor = sp
        world.ages.unlockedBonusesMask = masks
        return .valid
    }

    // MARK: - Goal Evaluation

    /// Recomputes `metGoalsMask` for every country and returns per-country province counts.
    @discardableResult
    public static func evaluateGoals(_ world: inout World) -> [Int] {
        let C = world.countries.count
        guard C > 0 else { return [] }
        world.ages.resize(countries: C)

        var provCount = [Int](repeating: 0, count: C)
        var stateRelProvs = [Int](repeating: 0, count: C)
        var marketSets = Array(repeating: Set<Int>(), count: C)
        let hasMarkets = world.economy.provinceMarket.count == world.provinces.count

        for p in 0..<world.provinces.count {
            guard let owner = world.provinces.owner[p], owner.index < C else { continue }
            let o = owner.index
            provCount[o] += 1
            if world.provinces.religion[p] == world.countries.religion[o] {
                stateRelProvs[o] += 1
            }
            if hasMarkets {
                marketSets[o].insert(world.economy.provinceMarket[p].index)
            }
        }

        // Aggregate soldiers per country.
        var soldiers = [Int](repeating: 0, count: C)
        let armies = world.military.armies
        for i in 0..<armies.count {
            guard armies.alive[i], !armies.isRebel[i] else { continue }
            let o = armies.owner[i].index
            guard o >= 0 && o < C else { continue }
            var men = 0
            for r in armies.regiments[i] { men += r.men }
            soldiers[o] += men
        }

        // Check active missionaries per country (for Reformation goal).
        var hasMissionary = [Bool](repeating: false, count: C)
        for m in world.faith.missionaries {
            if m.country.index >= 0 && m.country.index < C {
                hasMissionary[m.country.index] = true
            }
        }

        // Renaissance institution index (if loaded).
        let renIdx = world.techRules.institutions.firstIndex { $0.key == "renaissance" }

        var masks = [UInt8](repeating: 0, count: C)
        let age = world.ages.currentAge

        for c in 0..<C where provCount[c] > 0 {
            let cid = CountryID(c)
            let totalTech = world.tech.level(cid, .administrative)
                + world.tech.level(cid, .diplomatic)
                + world.tech.level(cid, .military)
            let income = world.countries.lastMonthlyIncome[c]
            let prestige = world.countries.prestige[c]
            let stability = c < world.government.stability.count ? world.government.stability[c] : 0
            let isGP = world.greatPowers.isGreatPower(cid)

            var mask: UInt8 = 0
            switch age {
            case .discovery:
                if let cap = world.countries.capital[c], cap.index < world.provinces.count,
                   world.provinces.development[cap.index] >= 15 { mask |= 1 << 0 }
                if marketSets[c].count >= 2 { mask |= 1 << 1 }
                let embracedRen = renIdx.map { world.tech.hasEmbraced(cid, institution: $0) } ?? false
                if embracedRen || totalTech >= 12 { mask |= 1 << 2 }
                if prestige >= 40.0 { mask |= 1 << 3 }
                if provCount[c] >= 20 { mask |= 1 << 4 }
                if income >= 25.0 { mask |= 1 << 5 }

            case .reformation:
                if Double(stateRelProvs[c]) / Double(provCount[c]) >= 0.85 { mask |= 1 << 0 }
                let sites = c < world.faith.holySiteCountHeld.count ? world.faith.holySiteCountHeld[c] : 0
                if sites >= 1 || hasMissionary[c] { mask |= 1 << 1 }
                if isGP || provCount[c] >= 30 { mask |= 1 << 2 }
                if soldiers[c] >= 25_000 { mask |= 1 << 3 }
                if totalTech >= 24 { mask |= 1 << 4 }
                if stability >= 2 { mask |= 1 << 5 }

            case .absolutism:
                let reforms = c < world.government.reforms.count ? world.government.reforms[c].count : 0
                if reforms >= 3 || stability >= 2 { mask |= 1 << 0 }
                if provCount[c] >= 40 { mask |= 1 << 1 }
                if income >= 60.0 { mask |= 1 << 2 }
                let accepted = c < world.countries.acceptedCultures.count ? world.countries.acceptedCultures[c].count : 0
                if accepted >= 2 { mask |= 1 << 3 }
                if soldiers[c] >= 40_000 { mask |= 1 << 4 }
                if isGP { mask |= 1 << 5 }

            case .revolutions:
                if totalTech >= 45 { mask |= 1 << 0 }
                if soldiers[c] >= 60_000 { mask |= 1 << 1 }
                if income >= 100.0 { mask |= 1 << 2 }
                if isGP { mask |= 1 << 3 }
                if prestige >= 60.0 { mask |= 1 << 4 }
                if provCount[c] >= 60 { mask |= 1 << 5 }
            }
            masks[c] = mask
        }

        world.ages.metGoalsMask = masks
        return provCount
    }

    private static func runAIBonusSpending(_ world: inout World, provCount: [Int], random: inout GameRandom) {
        let C = world.countries.count
        for c in 0..<C where provCount[c] > 0 {
            let cid = CountryID(c)
            guard !world.humanCountries.contains(cid) else { continue }
            guard world.ages.splendor[c] >= AgeRules.bonusSplendorCost else { continue }

            var available: [Int] = []
            for idx in 0..<AgeRules.bonusesPerAge {
                if !world.ages.hasBonus(idx, for: cid) {
                    available.append(idx)
                }
            }
            guard !available.isEmpty else { continue }
            let pick = available[Int.random(in: 0..<available.count, using: &random)]
            _ = unlockBonus(pick, for: cid, in: &world)
        }
    }
}
