import Foundation

/// Phase 20.8: Mandate of Heaven and the East Asian Tributary Order.
///
/// Implements:
/// - Post-1449 Tumu Crisis aftermath (`tumu_aftermath` flag at 1453 start, cleared by
///   Great Wall reconstruction or restoring Mandate to 65+).
/// - Monthly Heaven's Mandate dynamics (stability, tributaries, Kanhe missions, high unrest,
///   loans/bankruptcy, Unguarded Northern Frontier, Tumu aftermath, foreign-held China provinces).
/// - Dynastic Cycle stages: 0 = Normal/Shaken (40–59), 1 = Dynastic Crisis (`mandate < 40`,
///   `mandate_crisis`), 2 = Celestial Zenith (`mandate >= 60` and `!tumu_aftermath`).
/// - Yearly tributary exchange (*Chaogong*) and Shogunate *Kanhe* tally-trade sync
///   (communicating with `"shogunate"` strictly through `RulingEngine` state).
/// - Beijing usurpation: an eligible East Asian or steppe neighbour that takes Beijing
///   claims the Mandate as the new Son of Heaven; unified Jurchens forming `QNG` take
///   the Mandate cleanly.
public enum MandateSystem: RulingSystem {
    public static let key = "mandate"
    private static let shogunateKey = "shogunate"

    // MARK: - Hooks

    public static func start(_ world: inout World, date: GameDate) {
        guard RulingEngine.isActive(world, key) else { return }

        // 1453 starts in the shaken aftermath of the 1449 Tumu Crisis.
        RulingEngine.setFlag(&world, key, "tumu_aftermath")

        // Seed starting tributary standing (0..100).
        let initialLoyalty: [(String, Double)] = [
            ("JOS", 70), ("RYU", 75), ("DAI", 50), ("KDL", 45),
            ("URI", 35), ("JZH", 35), ("HXI", 35), ("CHL", 60),
            ("MOG", 50), ("AYU", 55), ("CHA", 55), ("MLC", 60),
            ("LIJ", 60), ("BOZ", 60), ("SHX", 60), ("ASH", 55),
        ]
        for (tag, score) in initialLoyalty {
            if let cid = world.countries.id(forTag: tag),
               RulingEngine.isMember(world, key, cid) {
                RulingEngine.setCountryValue(&world, key, "tribute_loyalty", cid, score)
            }
        }

        if let emperor = RulingEngine.leader(world, key) {
            RulingEngine.refresh(&world, emperor)
        }
    }

    public static func runMonthly(_ world: inout World, date: GameDate, random: inout GameRandom) {
        guard let state = RulingEngine.state(world, key), state.active else { return }

        let members = state.members
        guard !members.isEmpty else {
            RulingEngine.dissolve(&world, key, date: date)
            return
        }

        // 1. Check whether an eligible rival has seized Beijing and claimed the Mandate.
        checkBeijingUsurpation(&world, date: date)

        // 2. Keep the Kanhe tally-trade partner synced with the active Japanese Shogunate leader.
        syncShogunateKanhePartner(&world, date: date)

        // 3. Single pass over provinces for frontier check, tributary land check, and troubled provinces.
        let scan = scanProvinces(in: world)

        // 4. Re-evaluate the Unguarded Northern Frontier flag.
        updateUnguardedFrontier(&world, scan: scan)

        // 5. Monthly Heaven's Mandate drift.
        let delta = monthlyMandateDelta(in: world, scan: scan)
        RulingEngine.addValue(&world, key, "mandate", delta)

        // 6. Stage sync and crisis / zenith transitions.
        syncStageAndTransitions(&world, date: date)
    }

    public static func runYearly(_ world: inout World, date: GameDate, random: inout GameRandom) {
        guard let state = RulingEngine.state(world, key),
              state.active,
              let emperor = state.leader else { return }

        let n = world.countries.count
        var hasLand = Array(repeating: false, count: n)
        for owner in world.provinces.owner {
            if let o = owner, o.index >= 0 && o.index < n {
                hasLand[o.index] = true
            }
        }

        // 1. Yearly tributary exchange (Chaogong).
        let tributeRate = RulingEngine.param(world, key, "tribute_gold_rate", default: 0.04)
        for trib in state.holders("tributary") where trib != emperor {
            guard trib.index >= 0 && trib.index < n && hasLand[trib.index] else { continue }

            let op = world.diplomacy.opinion(of: emperor, by: trib)
            if world.diplomacy.isAtWar(trib, emperor) || op <= -50 {
                // Refusal of tribute damages standing and shakes Heaven's Mandate.
                RulingEngine.addCountryValue(&world, key, "tribute_loyalty", trib, -10)
                RulingEngine.addValue(&world, key, "mandate", -2)
                if RulingEngine.countryValue(world, key, "tribute_loyalty", trib) <= 0 {
                    RulingEngine.removeRole(&world, key, trib, "tributary")
                    RulingEngine.leave(&world, key, trib)
                    if world.countries.overlord[trib.index] == emperor
                        && world.countries.subjectType[trib.index] == .tributary {
                        world.countries.overlord[trib.index] = nil
                        world.countries.subjectType[trib.index] = nil
                    }
                    RulingEngine.refresh(&world, trib)
                }
            } else {
                // Symbolic tribute gift (4% of yearly income, clamped 5..40 ducats) in exchange
                // for imperial prestige, legitimacy, and opinion.
                let yearlyIncome = max(0, world.countries.lastMonthlyIncome[trib.index] * 12.0)
                let gift = min(40.0, max(5.0, (yearlyIncome * tributeRate).rounded()))
                if world.countries.treasury[trib.index] >= gift {
                    world.countries.treasury[trib.index] -= gift
                    world.countries.treasury[emperor.index] += gift
                }
                world.diplomacy.modifyOpinion(of: emperor, by: trib, delta: 3)
                world.diplomacy.modifyOpinion(of: trib, by: emperor, delta: 2)
                RulingEngine.addCountryValue(&world, key, "tribute_loyalty", trib, 2)
            }
        }

        // 2. Yearly Kanhe tally-trade mission from the active Shogunate leader.
        if let partner = state.holders("kanhe_partner").first,
           partner != emperor,
           isKanheActive(in: world),
           !world.diplomacy.isAtWar(partner, emperor),
           world.diplomacy.opinion(of: emperor, by: partner) > -40 {
            let kanheGold = RulingEngine.param(world, key, "kanhe_gold", default: 25)
            world.countries.treasury[emperor.index] += kanheGold
            world.countries.treasury[partner.index] += kanheGold
            RulingEngine.addValue(&world, key, "mandate", 1.5)
            RulingEngine.addCountryValue(&world, key, "tribute_loyalty", partner, 3)
            world.diplomacy.modifyOpinion(of: emperor, by: partner, delta: 4)
            world.diplomacy.modifyOpinion(of: partner, by: emperor, delta: 4)
        }
    }

    public static func rulerChanged(
        _ world: inout World,
        country: CountryID,
        oldRuler: CharacterID?,
        newRuler: CharacterID,
        date: GameDate,
        random: inout GameRandom
    ) {
        guard let state = RulingEngine.state(world, key), state.active else { return }
        if state.leader == country {
            let current = RulingEngine.value(world, key, "mandate")
            let drop: Double = current < 60 ? -5.0 : -2.0
            RulingEngine.addValue(&world, key, "mandate", drop)
        }
    }

    public static func countryVanished(_ world: inout World, country: CountryID, date: GameDate) {
        guard let state = RulingEngine.state(world, key), state.active else { return }
        if state.hasRole(country, "tributary") {
            RulingEngine.addValue(&world, key, "mandate", -2)
        } else if state.hasRole(country, "tusi") {
            RulingEngine.addValue(&world, key, "mandate", -1)
        }
    }

    public static func countryFormed(_ world: inout World, country: CountryID, formable: FormableDef, date: GameDate) {
        guard formable.id == "QNG", RulingEngine.isActive(world, key) else { return }
        installNewEmperor(&world, usurper: country, resetMandate: 60, date: date)
    }

    public static func addEffects(_ world: World, country: CountryID, into fx: inout Effects) {
        guard let state = RulingEngine.state(world, key), state.active else { return }
        let isLeader = state.leader == country
        let flags = state.flags

        if isLeader {
            if flags.contains("tumu_aftermath") {
                fx[.armyQuality] -= 0.08
                fx[.crownPower] -= 0.08
            }
            if flags.contains("mandate_crisis") {
                fx[.armyQuality] -= 0.12
                fx[.tax] -= 0.10
                fx[.stabilityCost] += 0.15
                fx[.vassalOpinion] -= 10
            }
            if flags.contains("unguarded_frontier") {
                fx[.armyQuality] -= 0.08
                fx[.fortDefence] -= 0.05
            }
            if state.stage == 2 && !flags.contains("tumu_aftermath") && !flags.contains("mandate_crisis") {
                fx[.tax] += 0.08
                fx[.stabilityCost] -= 0.08
                fx[.learning] += 0.05
            }
        }

        // Pause Kanhe trade bonuses while Japan is in Sengoku chaos or Kanhe is suspended.
        if state.hasRole(country, "kanhe_partner") && !isKanheActive(in: world) {
            fx[.trade] -= 0.08
            fx[.learning] -= 0.03
        }
    }

    // MARK: - Queries & Diplomacy Hooks

    /// True if `country` holds the `tributary` role in an active Mandate of Heaven system.
    public static func isTributary(_ world: World, _ country: CountryID) -> Bool {
        RulingEngine.isActive(world, key) && RulingEngine.hasRole(world, key, country, "tributary")
    }

    /// Tributaries are autonomous kingdoms paying symbolic tribute and may wage wars
    /// against non-overlord neighbours (e.g., Dai Viet vs. Champa, Jurchen tribal wars).
    public static func canTributaryDeclareWar(
        attacker: CountryID,
        defender: CountryID,
        in world: World
    ) -> Bool {
        guard isTributary(world, attacker),
              world.countries.subjectType[attacker.index] == .tributary,
              let emperor = RulingEngine.leader(world, key),
              defender != emperor else {
            return false
        }
        return true
    }

    /// Returns the Son of Heaven when they should be called in to defend a loyal tributary
    /// attacked by a non-tributary outsider. Returns `nil` for tributary-vs-tributary wars,
    /// disloyal tributaries (`tribute_loyalty < 20`), or a collapsed Mandate (`mandate < 25`).
    public static func celestialDefender(
        in world: World,
        attacker: CountryID,
        defender: CountryID
    ) -> CountryID? {
        guard let state = RulingEngine.state(world, key),
              state.active,
              let emperor = state.leader,
              emperor != attacker,
              emperor != defender else { return nil }

        guard state.hasRole(defender, "tributary") else { return nil }
        // Tributaries and Tusi may settle local disputes without dragging the Emperor in.
        if state.hasRole(attacker, "tributary") || state.hasRole(attacker, "tusi") { return nil }
        guard RulingEngine.countryValue(world, key, "tribute_loyalty", defender) >= 20 else { return nil }
        guard RulingEngine.value(world, key, "mandate") >= 25 else { return nil }
        guard !world.diplomacy.isAtWar(emperor, defender),
              !world.diplomacy.isAtWar(emperor, attacker) else { return nil }
        return emperor
    }

    /// Returns a "Claim the Mandate of Heaven" CB on Beijing when an eligible neighbour
    /// challenges a shaken Son of Heaven (`mandate < 50`, `unguarded_frontier`, or `tumu_aftermath`).
    public static func claimMandateCasusBelli(
        attacker: CountryID,
        defender: CountryID,
        in world: World
    ) -> CasusBelliInstance? {
        guard let state = RulingEngine.state(world, key),
              state.active,
              state.leader == defender,
              attacker != defender,
              isEligibleClaimant(world, attacker) else { return nil }

        // Loyal tributaries and Tusi do not receive a Claim Mandate CB.
        if state.hasRole(attacker, "tusi") { return nil }
        if state.hasRole(attacker, "tributary")
            && RulingEngine.countryValue(world, key, "tribute_loyalty", attacker) >= 25 {
            return nil
        }

        let shaken = RulingEngine.value(world, key, "mandate") < 50
            || state.flags.contains("unguarded_frontier")
            || state.flags.contains("tumu_aftermath")
        guard shaken,
              let beijing = world.provinces.id(named: "Beijing"),
              world.provinces.owner[beijing.index] == defender else { return nil }

        return CasusBelliInstance(
            type: .claim,
            target: defender,
            warGoal: .conquerProvince(beijing),
            targetProvince: beijing,
            name: "Claim the Mandate of Heaven",
            description: "Challenge the shaken Son of Heaven and seize Beijing to claim the Mandate."
        )
    }

    /// Immediately checks for Beijing usurpation after a peace treaty transfers provinces.
    public static func handleBeijingCaptureInPeace(_ world: inout World, date: GameDate) {
        guard RulingEngine.isActive(world, key) else { return }
        checkBeijingUsurpation(&world, date: date)
    }

    /// Registers a newly forced tributary in the Mandate system when the Son of Heaven
    /// wins a `.makeTributary` peace demand.
    public static func handleTributaryPeace(
        _ world: inout World,
        winner: CountryID,
        loser: CountryID,
        date: GameDate
    ) {
        guard RulingEngine.isActive(world, key),
              RulingEngine.leader(world, key) == winner,
              winner != loser else { return }

        RulingEngine.join(&world, key, loser)
        RulingEngine.addRole(&world, key, loser, "tributary", date: date)
        RulingEngine.setCountryValue(&world, key, "tribute_loyalty", loser, 40)
        RulingEngine.addValue(&world, key, "mandate", 3)
        RulingEngine.refresh(&world, loser)
        RulingEngine.refresh(&world, winner)
    }

    /// True if the Shogunate Kanhe tally-trade mission is currently active
    /// (not suspended by Ningbo dispute and not disrupted by Sengoku warfare).
    public static func isKanheActive(in world: World) -> Bool {
        guard let state = RulingEngine.state(world, key), state.active else { return false }
        if state.flags.contains("kanhe_suspended") { return false }
        if RulingEngine.isActive(world, shogunateKey),
           RulingEngine.hasFlag(world, shogunateKey, "sengoku_active") {
            return false
        }
        return true
    }

    /// True if `country` is a northern nomadic or Jurchen realm eligible to trigger
    /// the Unguarded Northern Frontier penalty when large and non-tributary.
    public static func isNorthernFrontierThreat(_ world: World, _ country: CountryID) -> Bool {
        let gov = world.countries.government[country.index]
        if gov == .steppeHorde || gov == .tribal {
            let rel = world.countries.religion[country.index]
            return rel == .tengri || rel == .siberian || rel == .mahayana || rel == .sunni
        }
        return false
    }

    /// True if `country` is eligible to usurp the Mandate of Heaven upon taking Beijing
    /// (East Asian, Tibetan, Southeast Asian, or steppe/Jurchen realms).
    public static func isEligibleClaimant(_ world: World, _ country: CountryID) -> Bool {
        if RulingEngine.isMember(world, key, country) { return true }
        let gov = world.countries.government[country.index]
        if gov == .steppeHorde || gov == .tribal {
            return isNorthernFrontierThreat(world, country)
        }
        let rel = world.countries.religion[country.index]
        switch rel {
        case .confucian, .mahayana, .daoist, .shinto, .tengri, .siberian, .tibetan, .theravada, .highland:
            return true
        default:
            return false
        }
    }

    /// Finds any non-tributary, non-vassal northern steppe/Jurchen neighbour of the Son of Heaven
    /// holding at least `unguarded_min_provs` (default 15) provinces.
    public static func unguardedFrontierThreat(in world: World) -> CountryID? {
        unguardedFrontierThreat(in: world, scan: scanProvinces(in: world))
    }

    /// Computes the monthly change in `mandate` (0..100).
    public static func monthlyMandateDelta(in world: World) -> Double {
        monthlyMandateDelta(in: world, scan: scanProvinces(in: world))
    }

    // MARK: - Single-Pass Province Scan

    private struct ProvinceScan {
        var provCount: [Int]
        var bordersEmperor: [Bool]
        var troubledEmperorProvs: Int
    }

    private static func scanProvinces(in world: World) -> ProvinceScan {
        let n = world.countries.count
        var provCount = Array(repeating: 0, count: n)
        var bordersEmperor = Array(repeating: false, count: n)
        var troubled = 0

        let emperor = RulingEngine.leader(world, key)
        let unrestCount = world.unrest.unrest.count
        let famineCount = world.provinces.famine.count

        for p in 0..<world.provinces.count {
            guard let owner = world.provinces.owner[p] else { continue }
            provCount[owner.index] += 1
            if owner == emperor {
                let u = p < unrestCount ? world.unrest.unrest[p] : 0
                let f = p < famineCount ? world.provinces.famine[p] : 0
                if u >= 30 || f >= 0.3 {
                    troubled += 1
                }
                for nb in world.provinces.neighbors[p] {
                    if let nbOwner = world.provinces.owner[nb.index], nbOwner != owner {
                        bordersEmperor[nbOwner.index] = true
                    }
                }
            }
        }

        return ProvinceScan(
            provCount: provCount,
            bordersEmperor: bordersEmperor,
            troubledEmperorProvs: troubled
        )
    }

    private static func unguardedFrontierThreat(in world: World, scan: ProvinceScan) -> CountryID? {
        guard let state = RulingEngine.state(world, key),
              state.active,
              let emperor = state.leader else { return nil }

        let minProvs = Int(RulingEngine.param(world, key, "unguarded_min_provs", default: 15))
        let n = world.countries.count
        for idx in 0..<n {
            guard scan.bordersEmperor[idx], scan.provCount[idx] >= minProvs else { continue }
            let cid = CountryID(idx)
            guard cid != emperor else { continue }
            if state.hasRole(cid, "tributary") || state.hasRole(cid, "tusi") { continue }
            if world.countries.overlord[idx] == emperor { continue }
            if isNorthernFrontierThreat(world, cid) {
                return cid
            }
        }
        return nil
    }

    private static func monthlyMandateDelta(in world: World, scan: ProvinceScan) -> Double {
        guard let def = world.rulingRules.system(key),
              let state = RulingEngine.state(world, key),
              state.active,
              let emperor = state.leader else { return 0 }

        var delta = 0.0

        // 1. Stability of the Son of Heaven.
        let stab = world.government.stability[emperor.index]
        if stab > 0 {
            delta += Double(stab) * 0.08
        } else if stab < 0 {
            delta += Double(stab) * 0.15
        }

        // 2. Loyal active tributaries (+0.02 each, cap +0.30) + active Kanhe mission (+0.05).
        var loyalTribs = 0
        for t in state.holders("tributary") where t != emperor {
            if scan.provCount[t.index] > 0
                && !world.diplomacy.isAtWar(t, emperor)
                && world.diplomacy.opinion(of: emperor, by: t) > -50 {
                loyalTribs += 1
            }
        }
        delta += min(0.30, Double(loyalTribs) * 0.02)
        if !state.holders("kanhe_partner").isEmpty && isKanheActive(in: world) {
            delta += 0.05
        }

        // 3. High-unrest or famine-stricken provinces owned by the Emperor.
        if scan.troubledEmperorProvs > 0 {
            delta -= min(0.35, Double(scan.troubledEmperorProvs) * 0.02)
        }

        // 4. Loans and bankruptcy.
        if world.countries.bankruptMonthsLeft[emperor.index] > 0 {
            delta -= 0.20
        } else {
            var loanCount = 0
            for loan in world.finance.loans where loan.country == emperor {
                loanCount += 1
            }
            if loanCount > 0 {
                delta -= min(0.20, Double(loanCount) * 0.05)
            }
        }

        // 5. Unguarded Northern Frontier penalty.
        if state.flags.contains("unguarded_frontier") {
            delta -= 0.25
        }

        // 6. Post-1449 Tumu Crisis lingering drag until cleared.
        if state.flags.contains("tumu_aftermath") {
            delta -= 0.08
        }

        // 7. Foreign-held Celestial Empire core provinces (not owned by Emperor or a Tusi).
        var foreignCoreProvs = 0
        for p in def.provinces {
            guard p.index >= 0 && p.index < world.provinces.owner.count,
                  let owner = world.provinces.owner[p.index] else { continue }
            if owner != emperor && !state.hasRole(owner, "tusi") && world.countries.overlord[owner.index] != emperor {
                foreignCoreProvs += 1
            }
        }
        if foreignCoreProvs > 0 {
            delta -= min(0.45, Double(foreignCoreProvs) * 0.03)
        }

        return delta
    }

    // MARK: - Beijing Usurpation & Shogunate Sync

    /// Immediately checks for Beijing usurpation (also called from PeaceTreaty when Beijing changes hands).
    public static func checkBeijingUsurpation(_ world: inout World, date: GameDate) {
        guard let state = RulingEngine.state(world, key),
              state.active,
              let beijing = world.provinces.id(named: "Beijing"),
              let holder = world.provinces.owner[beijing.index],
              holder != state.leader else { return }

        guard isEligibleClaimant(world, holder) else { return }

        let resetVal = RulingEngine.param(world, key, "usurp_mandate", default: 50)
        installNewEmperor(&world, usurper: holder, resetMandate: resetVal, date: date)
    }

    private static func installNewEmperor(
        _ world: inout World,
        usurper: CountryID,
        resetMandate: Double,
        date: GameDate
    ) {
        guard let state = RulingEngine.state(world, key), state.active else { return }
        let oldLeader = state.leader

        // Usurper joins as independent Son of Heaven and drops any tributary/tusi role.
        RulingEngine.join(&world, key, usurper)
        RulingEngine.removeRole(&world, key, usurper, "tributary")
        RulingEngine.removeRole(&world, key, usurper, "tusi")
        world.countries.overlord[usurper.index] = nil
        world.countries.subjectType[usurper.index] = nil

        // Transfer willing tributaries of the old Emperor to the new Son of Heaven.
        for trib in RulingEngine.holders(world, key, "tributary") where trib != usurper {
            if world.countries.overlord[trib.index] == oldLeader
                && world.countries.subjectType[trib.index] == .tributary
                && !world.diplomacy.isAtWar(trib, usurper) {
                world.countries.overlord[trib.index] = usurper
                world.countries.subjectType[trib.index] = .tributary
            }
        }

        RulingEngine.setLeader(&world, key, usurper, date: date)
        RulingEngine.setValue(&world, key, "mandate", resetMandate)
        RulingEngine.setFlag(&world, key, "tumu_aftermath", false)
        RulingEngine.setFlag(&world, key, "mandate_crisis", false)
        RulingEngine.modify(&world, key) { $0.stage = resetMandate >= 60 ? 2 : 0 }

        RulingEngine.refresh(&world, usurper)
        if let old = oldLeader, old != usurper {
            RulingEngine.refresh(&world, old)
        }
    }

    /// Keeps `kanhe_partner` synced with the active leader of `"shogunate"` via `RulingEngine` state.
    private static func syncShogunateKanhePartner(_ world: inout World, date: GameDate) {
        guard RulingEngine.isActive(world, shogunateKey),
              let shogun = RulingEngine.leader(world, shogunateKey) else { return }

        let currentPartners = RulingEngine.holders(world, key, "kanhe_partner")
        if currentPartners == [shogun] { return }

        for old in currentPartners where old != shogun {
            RulingEngine.removeRole(&world, key, old, "kanhe_partner")
            if !RulingEngine.hasRole(world, key, old, "tributary")
                && !RulingEngine.hasRole(world, key, old, "tusi")
                && RulingEngine.leader(world, key) != old {
                RulingEngine.leave(&world, key, old)
            }
            RulingEngine.refresh(&world, old)
        }

        if RulingEngine.leader(world, key) != shogun {
            RulingEngine.join(&world, key, shogun)
            RulingEngine.addRole(&world, key, shogun, "kanhe_partner", date: date)
            if RulingEngine.countryValue(world, key, "tribute_loyalty", shogun) == 0 {
                RulingEngine.setCountryValue(&world, key, "tribute_loyalty", shogun, 50)
            }
            RulingEngine.refresh(&world, shogun)
        }
    }

    private static func updateUnguardedFrontier(_ world: inout World, scan: ProvinceScan) {
        guard let state = RulingEngine.state(world, key), state.active else { return }
        let hasThreat = unguardedFrontierThreat(in: world, scan: scan) != nil
        let hadFlag = state.flags.contains("unguarded_frontier")
        if hasThreat != hadFlag {
            RulingEngine.setFlag(&world, key, "unguarded_frontier", hasThreat)
            if let emperor = state.leader {
                RulingEngine.refresh(&world, emperor)
            }
        }
    }

    private static func syncStageAndTransitions(_ world: inout World, date: GameDate) {
        guard let state = RulingEngine.state(world, key), state.active else { return }

        let mandate = RulingEngine.value(world, key, "mandate")
        let crisisThreshold = RulingEngine.param(world, key, "crisis_threshold", default: 40)
        let highThreshold = RulingEngine.param(world, key, "high_threshold", default: 60)

        var changed = false

        // Restoring Mandate to 65+ naturally overcomes the 1449 Tumu Crisis aftermath.
        if state.flags.contains("tumu_aftermath") && mandate >= 65 {
            RulingEngine.setFlag(&world, key, "tumu_aftermath", false)
            changed = true
        }

        let inCrisis = mandate < crisisThreshold
        if inCrisis != state.flags.contains("mandate_crisis") {
            RulingEngine.setFlag(&world, key, "mandate_crisis", inCrisis)
            changed = true
        }

        let tumuStillActive = RulingEngine.hasFlag(world, key, "tumu_aftermath")
        let targetStage: Int
        if inCrisis {
            targetStage = 1
        } else if mandate >= highThreshold && !tumuStillActive {
            targetStage = 2
        } else {
            targetStage = 0
        }

        if state.stage != targetStage {
            RulingEngine.modify(&world, key) { $0.stage = targetStage }
            changed = true
        }

        if changed, let emperor = state.leader {
            RulingEngine.refresh(&world, emperor)
        }
    }
}
