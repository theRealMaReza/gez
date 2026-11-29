import Foundation

/// Phase 20.8: Polish-Lithuanian Sejm and Royal Elections ruling system.
///
/// Implements a two-stage constitutional evolution from 1453:
/// - **Stage 0 (Jagiellonian Sejm, 1453+):** Active from game start with Poland (`POL`)
///   as leader, Lithuania (`LIT`) as `grand_duchy`, and crown fiefs (`MAZ`, `MOL`) as
///   `crown_vassal`. Royal elections strongly favour Jagiellon heirs while the dynasty
///   endures, and keep the Polish-Lithuanian personal union intact across successions.
/// - **Stage 1 (Free Election / *Wolna Elekcja*):** Activates if the Jagiellon dynasty
///   leaves the throne, upon the Union of Lublin / forming `PLC`, or by 1572. Opens
///   royal elections to foreign European Christian monarchies (Valois, Habsburg, Vasa,
///   Wettin, etc.) competing against domestic magnate candidates via `RulingEngine.elect`.
/// - **Stage 2 (*Liberum Veto* Deadlock):** When `golden_liberty >= 75` (unless
///   `sejm_reformed`), `liberum_veto_risk` slows reform and crown power and can trigger
///   yearly Sejm deadlock / *Rokosz* crises.
/// - **Trade-off Meter (`golden_liberty` 0..100):** High liberty boosts noble levies,
///   army quality, and noble mood while reducing crown power and tax and raising
///   stability cost.
public enum SejmSystem: RulingSystem {
    public static let key = "sejm"

    /// Historical European candidate powers that actively court the szlachta when alive
    /// and Christian monarchies. Other neighbouring Christian monarchies can also qualify.
    private static let historicalPatronTags: [String] = [
        "HAB", "FRA", "HUN", "BOH", "SWE", "SAX", "BRA", "DAN", "MOS", "CAS", "ARA", "ENG"
    ]

    // MARK: - Hooks

    public static func start(_ world: inout World, date: GameDate) {
        guard RulingEngine.isActive(world, key),
              let leader = RulingEngine.leader(world, key) else { return }

        // Seed domestic Jagiellonian support and initial European dynastic interest.
        RulingEngine.setCountryValue(&world, key, "foreign_support", leader, 60)
        let initialPatrons: [(String, Double)] = [
            ("HAB", 20), ("HUN", 20), ("FRA", 15), ("BOH", 15),
            ("SWE", 10), ("SAX", 10), ("BRA", 10), ("DAN", 8),
        ]
        for (tag, support) in initialPatrons {
            if let cid = world.countries.id(forTag: tag), cid != leader {
                RulingEngine.setCountryValue(&world, key, "foreign_support", cid, support)
            }
        }

        for m in RulingEngine.members(world, key) {
            RulingEngine.refresh(&world, m)
        }
    }

    public static func runMonthly(_ world: inout World, date: GameDate, random: inout GameRandom) {
        guard let state = RulingEngine.state(world, key), state.active else { return }

        let members = state.members
        guard !members.isEmpty else {
            RulingEngine.dissolve(&world, key, date: date)
            return
        }

        // 1. Ensure a living leader exists among members; otherwise hand leadership to
        //    the Grand Duchy or largest remaining member, or dissolve if none remain.
        if state.leader == nil {
            if let nextLeader = pickFallbackLeader(in: world, members: members) {
                RulingEngine.setLeader(&world, key, nextLeader, date: date)
            } else {
                RulingEngine.dissolve(&world, key, date: date)
                return
            }
        }

        guard let leader = RulingEngine.leader(world, key) else { return }

        // 2. Check transition from Jagiellonian Sejm (stage 0) to Free Election (stage 1).
        checkFreeElectionTransition(&world, leader: leader, date: date)

        // 3. Monthly Golden Liberty and Crown Cohesion drift.
        let libertyDelta = monthlyGoldenLibertyDelta(in: world)
        RulingEngine.addValue(&world, key, "golden_liberty", libertyDelta)

        let cohesionDelta = monthlyCohesionDelta(in: world)
        RulingEngine.addValue(&world, key, "crown_cohesion", cohesionDelta)

        // 4. Sync Liberum Veto risk flag and constitutional stage.
        syncStageAndFlags(&world, leader: leader)
    }

    public static func runYearly(_ world: inout World, date: GameDate, random: inout GameRandom) {
        guard let state = RulingEngine.state(world, key),
              state.active,
              let leader = state.leader else { return }

        // 1. Refresh domestic and foreign candidate support for the next Royal Election.
        updateElectionSupport(&world, leader: leader)

        // 2. If Liberum Veto risk is active, check for a Sejm deadlock / Rokosz crisis.
        let vetoThreshold = RulingEngine.param(world, key, "veto_threshold", default: 75)
        let liberty = RulingEngine.value(world, key, "golden_liberty")
        if isLiberumVetoAtRisk(in: world) && liberty >= vetoThreshold {
            let chance = min(0.35, max(0.05, (liberty - 70.0) / 100.0))
            if random.unit() < chance {
                let fired = EventSystem.trigger(
                    &world,
                    eventID: "sejm_liberum_veto_deadlock",
                    for: leader,
                    date: date
                )
                if !fired {
                    // Fallback if the event is already pending: mild cohesion erosion.
                    RulingEngine.addValue(&world, key, "crown_cohesion", -4)
                }
            }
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
        guard let state = RulingEngine.state(world, key),
              state.active,
              state.leader == country else { return }

        _ = holdRoyalElection(
            &world,
            leader: country,
            oldRuler: oldRuler,
            newRuler: newRuler,
            date: date,
            random: &random
        )
    }

    public static func countryVanished(_ world: inout World, country: CountryID, date: GameDate) {
        guard let state = RulingEngine.state(world, key), state.active else { return }
        if !state.flags.contains("commonwealth_formed") {
            if state.hasRole(country, "grand_duchy") || state.hasRole(country, "crown_vassal") {
                RulingEngine.addValue(&world, key, "crown_cohesion", -10)
            }
        }
    }

    public static func countryFormed(_ world: inout World, country: CountryID, formable: FormableDef, date: GameDate) {
        guard formable.id == "PLC", RulingEngine.isActive(world, key) else { return }
        RulingEngine.join(&world, key, country)
        RulingEngine.setLeader(&world, key, country, date: date)
        RulingEngine.setFlag(&world, key, "commonwealth_formed")
        RulingEngine.setFlag(&world, key, "union_of_lublin")
        RulingEngine.setFlag(&world, key, "free_election")
        RulingEngine.modify(&world, key) { s in
            if s.stage < 1 { s.stage = 1 }
        }
        for m in RulingEngine.members(world, key) {
            RulingEngine.refresh(&world, m)
        }
    }

    public static func addEffects(_ world: World, country: CountryID, into fx: inout Effects) {
        guard let state = RulingEngine.state(world, key), state.active else { return }

        if state.leader == country {
            if state.flags.contains("nihil_novi") {
                fx[.moodNobles] += 0.05
                fx[.crownPower] -= 0.05
            }
            if state.flags.contains("warsaw_confederation") {
                fx[.moodOtherFaith] += 0.12
            }
            if state.flags.contains("liberum_veto_risk") {
                fx[.crownPower] -= 0.10
                fx[.reformProgress] -= 0.15
                fx[.stabilityCost] += 0.15
            }
            if state.flags.contains("commonwealth_formed") {
                fx[.armyQuality] += 0.06
                fx[.moodOtherFaith] += 0.10
                fx[.acceptedCultures] += 1.0
            }
            if state.flags.contains("sejm_reformed") {
                fx[.crownPower] += 0.10
                fx[.tax] += 0.08
                fx[.reformProgress] += 0.10
            }
        } else if state.hasRole(country, "grand_duchy"),
                  state.flags.contains("union_of_lublin") {
            fx[.armyQuality] += 0.04
            fx[.vassalOpinion] += 10
        }
    }

    // MARK: - Queries & Public Helpers

    /// True once Free Elections (*Wolna Elekcja*) are active.
    public static func isFreeElectionActive(in world: World) -> Bool {
        RulingEngine.isActive(world, key) && RulingEngine.hasFlag(world, key, "free_election")
    }

    /// True when Golden Liberty is in the *Liberum Veto* deadlock zone (`>= 75`) and un-reformed.
    public static func isLiberumVetoAtRisk(in world: World) -> Bool {
        RulingEngine.isActive(world, key) && RulingEngine.hasFlag(world, key, "liberum_veto_risk")
    }

    /// Adjusts a patron country's Royal Election support among the szlachta (0..100).
    public static func promoteForeignCandidate(_ world: inout World, patron: CountryID, amount: Double) {
        guard RulingEngine.isActive(world, key) else { return }
        RulingEngine.addCountryValue(&world, key, "foreign_support", patron, amount)
    }

    /// Computes the monthly drift of `golden_liberty` (0..100).
    public static func monthlyGoldenLibertyDelta(in world: World) -> Double {
        guard let state = RulingEngine.state(world, key),
              state.active,
              let leader = state.leader else { return 0 }

        var delta = 0.0

        // Constitutional milestones.
        if state.flags.contains("nieszawa_privileges") { delta += 0.04 }
        if state.flags.contains("nihil_novi") { delta += 0.08 }
        if state.flags.contains("free_election") { delta += 0.06 }
        if state.flags.contains("sejm_reformed") { delta -= 0.15 }

        // Nobles estate power & loyalty pressure.
        if let noblesID = world.government.rules.estate(forKey: "nobles"),
           leader.index < world.government.power.count,
           noblesID.index < world.government.power[leader.index].count {
            let noblesPower = world.government.power[leader.index][noblesID.index]
            let noblesLoyalty = world.government.loyalty[leader.index][noblesID.index]
            if noblesPower > 0.45 { delta += 0.05 }
            if noblesLoyalty < 40 { delta += 0.06 }
        }

        // Ruler stewardship & realm stability counterbalance szlachta encroachment.
        if let ruler = world.countries.ruler[leader.index],
           ruler.index >= 0 && ruler.index < world.people.characters.skills.count {
            let stew = world.people.characters.skill(ruler, .stewardship)
            if stew >= 12 {
                delta -= 0.08
            } else if stew <= 6 {
                delta += 0.06
            }
        }

        if leader.index < world.government.stability.count {
            let stab = world.government.stability[leader.index]
            if stab >= 2 {
                delta -= 0.06
            } else if stab <= -1 {
                delta += 0.08
            }
        }

        // Foreign wars force the king to bargain with the szlachta for pospolite ruszenie levies.
        if world.diplomacy.wars.contains(where: { $0.attackers.contains(leader) || $0.defenders.contains(leader) }) {
            delta += 0.04
        }

        return delta
    }

    /// Computes the monthly drift of `crown_cohesion` (0..100).
    public static func monthlyCohesionDelta(in world: World) -> Double {
        guard let state = RulingEngine.state(world, key),
              state.active,
              let leader = state.leader else { return 0 }

        var delta = 0.0

        // Union cohesion with the Grand Duchy of Lithuania (or Commonwealth formed).
        if state.flags.contains("commonwealth_formed") {
            delta += 0.12
        } else if let gd = state.holders("grand_duchy").first, gd != leader {
            if world.diplomacy.isAtWar(leader, gd) {
                delta -= 1.5
            } else if world.countries.ruler[leader.index] == world.countries.ruler[gd.index]
                        || world.diplomacy.areAllies(leader, gd) {
                delta += 0.10
            } else {
                delta -= 0.05
            }
        }

        if leader.index < world.government.stability.count {
            let stab = world.government.stability[leader.index]
            if stab >= 1 {
                delta += 0.05
            } else if stab < 0 {
                delta -= 0.15
            }
        }

        let vetoThreshold = RulingEngine.param(world, key, "veto_threshold", default: 75)
        if RulingEngine.value(world, key, "golden_liberty") >= vetoThreshold {
            delta -= 0.10
        }

        return delta
    }

    /// Returns the deterministic sorted list of candidates for the next Royal Election:
    /// always includes the Sejm leader (domestic candidate) plus up to 5 top eligible
    /// foreign European Christian monarchies with positive `foreign_support`.
    public static func electionCandidates(in world: World) -> [CountryID] {
        guard let state = RulingEngine.state(world, key),
              state.active,
              let leader = state.leader else { return [] }

        var foreign: [(CountryID, Double)] = []
        let n = world.countries.count
        var hasLand = Array(repeating: false, count: n)
        for owner in world.provinces.owner {
            if let o = owner, o.index >= 0 && o.index < n {
                hasLand[o.index] = true
            }
        }

        for cid in world.countries.ids where cid != leader && hasLand[cid.index] {
            guard isEligibleForeignPatron(world, patron: cid, leader: leader) else { continue }
            let support = RulingEngine.countryValue(world, key, "foreign_support", cid)
            if support > 0 {
                foreign.append((cid, support))
            }
        }

        // Pick top 5 foreign patrons deterministically (by support desc, then CountryID asc),
        // then sort final candidate list by CountryID for deterministic ballot order.
        foreign.sort { a, b in
            if a.1 != b.1 { return a.1 > b.1 }
            return a.0.index < b.0.index
        }
        var candidates: [CountryID] = [leader]
        for entry in foreign.prefix(5) {
            candidates.append(entry.0)
        }
        candidates.sort { $0.index < $1.index }
        return candidates
    }

    /// Previews who would win a Royal Election right now without mutating `world`.
    public static func previewElection(
        in world: World,
        incomingRuler: CharacterID? = nil
    ) -> RulingElection? {
        guard let state = RulingEngine.state(world, key),
              state.active,
              let leader = state.leader else { return nil }

        let voters = state.members
        let candidates = electionCandidates(in: world)
        guard !voters.isEmpty, !candidates.isEmpty else { return nil }

        let freeElection = state.flags.contains("free_election")
        let incomingIsJagiellon = isJagiellon(world, ruler: incomingRuler ?? world.countries.ruler[leader.index])
        let liberty = RulingEngine.value(world, key, "golden_liberty")

        var previewRng = GameRandom(seed: 0)
        return RulingEngine.elect(voters: voters, candidates: candidates, random: &previewRng) { voter, candidate in
            scoreCandidate(
                world,
                voter: voter,
                candidate: candidate,
                leader: leader,
                freeElection: freeElection,
                incomingIsJagiellon: incomingIsJagiellon,
                goldenLiberty: liberty
            )
        }
    }

    /// Runs a Royal Election on succession of the Sejm leader, applying *Pacta Conventa*,
    /// foreign dynasty installation if a foreign patron wins, and preserving the personal
    /// union with Lithuania when appropriate.
    @discardableResult
    public static func holdRoyalElection(
        _ world: inout World,
        leader: CountryID,
        oldRuler: CharacterID?,
        newRuler: CharacterID,
        date: GameDate,
        random: inout GameRandom
    ) -> RulingElection? {
        guard let state = RulingEngine.state(world, key),
              state.active,
              state.leader == leader else { return nil }

        // If the Jagiellon dynasty just ended on the throne, activate Free Elections immediately.
        let newIsJagiellon = isJagiellon(world, ruler: newRuler)
        if !state.flags.contains("free_election") && !newIsJagiellon {
            activateFreeElection(&world, leader: leader)
        }

        guard let election = previewElection(in: world, incomingRuler: newRuler) else {
            return nil
        }

        let freeElection = RulingEngine.hasFlag(world, key, "free_election")
        let winner = election.winner

        // Pacta Conventa: every election forces the king to confirm szlachta liberties.
        if !freeElection {
            let pacta = RulingEngine.param(world, key, "pacta_jagiellon", default: 3)
            RulingEngine.addValue(&world, key, "golden_liberty", pacta)
        } else if winner == leader {
            let pacta = RulingEngine.param(world, key, "pacta_free", default: 6)
            RulingEngine.addValue(&world, key, "golden_liberty", pacta)
            RulingEngine.setFlag(&world, key, "foreign_king_elected", false)
            RulingEngine.addValue(&world, key, "crown_cohesion", 5)
            world.countries.prestige[leader.index] = min(100, world.countries.prestige[leader.index] + 5)
        } else {
            // Foreign royal candidate elected! Adopt the winning patron's dynasty, strengthen
            // ties with that foreign court, and grant extra Pacta Conventa concessions.
            let pacta = RulingEngine.param(world, key, "pacta_foreign", default: 8)
            RulingEngine.addValue(&world, key, "golden_liberty", pacta)
            RulingEngine.setFlag(&world, key, "foreign_king_elected")

            if let patronDynasty = rulerDynasty(world, country: winner),
               newRuler.index >= 0 && newRuler.index < world.people.characters.dynasty.count {
                world.people.characters.dynasty[newRuler.index] = patronDynasty
            }

            world.diplomacy.modifyOpinion(of: winner, by: leader, delta: 35)
            world.diplomacy.modifyOpinion(of: leader, by: winner, delta: 35)
            world.countries.prestige[winner.index] = min(100, world.countries.prestige[winner.index] + 10)
            // Cool down winning patron's support so the next election remains competitive.
            RulingEngine.addCountryValue(&world, key, "foreign_support", winner, -20)
        }

        // Keep the Polish-Lithuanian personal union intact if Lithuania shared the previous
        // monarch and relations remain amicable.
        if let oldRuler {
            for gd in RulingEngine.holders(world, key, "grand_duchy") where gd != leader {
                guard !world.diplomacy.isAtWar(leader, gd),
                      world.diplomacy.opinion(of: leader, by: gd) >= -20 else { continue }
                if world.countries.ruler[gd.index] == oldRuler
                    || world.countries.ruler[gd.index] == nil
                    || world.diplomacy.areAllies(leader, gd) {
                    world.countries.ruler[gd.index] = newRuler
                }
            }
        }

        syncStageAndFlags(&world, leader: leader)
        RulingEngine.refresh(&world, leader)
        return election
    }

    // MARK: - Internal Helpers

    private static func checkFreeElectionTransition(
        _ world: inout World,
        leader: CountryID,
        date: GameDate
    ) {
        guard !RulingEngine.hasFlag(world, key, "free_election") else { return }

        let freeYear = Int(RulingEngine.param(world, key, "free_election_year", default: 1572))
        let ruler = world.countries.ruler[leader.index]
        let jagiellonEnded = ruler != nil && !isJagiellon(world, ruler: ruler)
        let unionSealed = RulingEngine.hasFlag(world, key, "union_of_lublin")
            || RulingEngine.hasFlag(world, key, "commonwealth_formed")

        if date.year >= freeYear || unionSealed || jagiellonEnded {
            activateFreeElection(&world, leader: leader)
        }
    }

    private static func activateFreeElection(_ world: inout World, leader: CountryID) {
        RulingEngine.setFlag(&world, key, "free_election")
        RulingEngine.addValue(&world, key, "golden_liberty", 10)
        RulingEngine.modify(&world, key) { s in
            if s.stage < 1 { s.stage = 1 }
        }
        RulingEngine.refresh(&world, leader)
    }

    private static func syncStageAndFlags(_ world: inout World, leader: CountryID) {
        guard let state = RulingEngine.state(world, key), state.active else { return }

        let vetoThreshold = RulingEngine.param(world, key, "veto_threshold", default: 75)
        let liberty = RulingEngine.value(world, key, "golden_liberty")
        let reformed = state.flags.contains("sejm_reformed")
        let freeElection = state.flags.contains("free_election")
        let shouldHaveVetoRisk = liberty >= vetoThreshold && !reformed

        let hadVetoRisk = state.flags.contains("liberum_veto_risk")
        if shouldHaveVetoRisk != hadVetoRisk {
            RulingEngine.setFlag(&world, key, "liberum_veto_risk", shouldHaveVetoRisk)
        }

        let targetStage: Int
        if shouldHaveVetoRisk {
            targetStage = 2
        } else if freeElection {
            targetStage = 1
        } else {
            targetStage = 0
        }

        if state.stage != targetStage || shouldHaveVetoRisk != hadVetoRisk {
            RulingEngine.modify(&world, key) { $0.stage = targetStage }
            RulingEngine.refresh(&world, leader)
        }
    }

    private static func updateElectionSupport(_ world: inout World, leader: CountryID) {
        let freeElection = RulingEngine.hasFlag(world, key, "free_election")
        let liberty = RulingEngine.value(world, key, "golden_liberty")

        // Domestic candidate support drifts toward a baseline based on ruler diplomacy and liberty.
        var rulerDip = 8.0
        if let ruler = world.countries.ruler[leader.index],
           ruler.index >= 0 && ruler.index < world.people.characters.skills.count {
            rulerDip = Double(world.people.characters.skill(ruler, .diplomacy))
        }
        let domesticTarget = min(90.0, max(15.0,
            30.0 + rulerDip * 2.5 + (freeElection ? 0.0 : 25.0) - liberty * 0.25
        ))
        let currentDomestic = RulingEngine.countryValue(world, key, "foreign_support", leader)
        let domesticStep = (domesticTarget - currentDomestic) * 0.25
        RulingEngine.addCountryValue(&world, key, "foreign_support", leader, domesticStep)

        // Update eligible foreign Christian monarchies.
        let n = world.countries.count
        var hasLand = Array(repeating: false, count: n)
        for owner in world.provinces.owner {
            if let o = owner, o.index >= 0 && o.index < n {
                hasLand[o.index] = true
            }
        }

        let leaderRel = world.countries.religion[leader.index]
        for cid in world.countries.ids where cid != leader {
            let current = RulingEngine.countryValue(world, key, "foreign_support", cid)
            guard hasLand[cid.index], isEligibleForeignPatron(world, patron: cid, leader: leader) else {
                if current > 0 {
                    RulingEngine.setCountryValue(&world, key, "foreign_support", cid, 0)
                }
                continue
            }

            let op = Double(world.diplomacy.opinion(of: cid, by: leader))
            let prestige = world.countries.prestige[cid.index]
            let sameRel = world.countries.religion[cid.index] == leaderRel ? 10.0 : 0.0
            let historicalBonus = historicalPatronTags.contains(world.countries.tag[cid.index]) ? 8.0 : 0.0
            let allyBonus = world.diplomacy.areAllies(leader, cid) ? 12.0 : 0.0

            let target = min(85.0, max(0.0, 10.0 + op * 0.35 + prestige * 0.25 + sameRel + historicalBonus + allyBonus))
            let step = (target - current) * 0.20
            RulingEngine.addCountryValue(&world, key, "foreign_support", cid, step)
        }
    }

    private static func isEligibleForeignPatron(
        _ world: World,
        patron: CountryID,
        leader: CountryID
    ) -> Bool {
        guard patron != leader else { return false }
        guard world.countries.government[patron.index] == .monarchy else { return false }
        guard world.countries.religion[patron.index].family == .christian else { return false }
        guard world.countries.overlord[patron.index] == nil else { return false }
        guard !world.diplomacy.isAtWar(patron, leader) else { return false }
        guard !RulingEngine.isMember(world, key, patron) else { return false }
        return historicalPatronTags.contains(world.countries.tag[patron.index])
            || world.diplomacy.opinion(of: patron, by: leader) >= 15
            || world.diplomacy.areAllies(patron, leader)
    }

    private static func scoreCandidate(
        _ world: World,
        voter: CountryID,
        candidate: CountryID,
        leader: CountryID,
        freeElection: Bool,
        incomingIsJagiellon: Bool,
        goldenLiberty: Double
    ) -> Double {
        var score = RulingEngine.countryValue(world, key, "foreign_support", candidate)

        if candidate == leader {
            // Stage 0 (Jagiellonian Sejm): Jagiellon heirs strongly favoured.
            if !freeElection && incomingIsJagiellon {
                score += 60
            }
            // High Golden Liberty can also rally domestic magnates behind a Piast candidate.
            if freeElection && goldenLiberty >= 60 {
                score += 12
            }
            score += world.countries.prestige[leader.index] * 0.3
        } else {
            let op = Double(world.diplomacy.opinion(of: candidate, by: voter))
            score += op * 0.5
            score += world.countries.prestige[candidate.index] * 0.4
            if world.countries.religion[candidate.index] == world.countries.religion[voter.index] {
                score += 20
            }
            if world.diplomacy.areAllies(voter, candidate) {
                score += 15
            }
            // In Jagiellonian stage, foreign candidates face a steep uphill battle.
            if !freeElection {
                score -= 25
            }
        }

        return score
    }

    private static func pickFallbackLeader(in world: World, members: [CountryID]) -> CountryID? {
        // Prefer the Grand Duchy of Lithuania if it is still a member.
        if let gd = RulingEngine.holders(world, key, "grand_duchy").first {
            return gd
        }
        // Otherwise pick the member with the most provinces (ties by CountryID).
        var counts = Array(repeating: 0, count: world.countries.count)
        for owner in world.provinces.owner {
            if let o = owner, o.index >= 0 && o.index < counts.count {
                counts[o.index] += 1
            }
        }
        return members.max { a, b in
            if counts[a.index] != counts[b.index] {
                return counts[a.index] < counts[b.index]
            }
            return a.index > b.index
        }
    }

    private static func isJagiellon(_ world: World, ruler: CharacterID?) -> Bool {
        guard let ruler,
              ruler.index >= 0 && ruler.index < world.people.characters.dynasty.count,
              let dyn = world.people.characters.dynasty[ruler.index] else { return false }
        return dyn.lowercased().contains("jagiellon")
    }

    private static func rulerDynasty(_ world: World, country: CountryID) -> String? {
        guard let ruler = world.countries.ruler[country.index],
              ruler.index >= 0 && ruler.index < world.people.characters.dynasty.count else {
            return nil
        }
        return world.people.characters.dynasty[ruler.index]
    }
}
