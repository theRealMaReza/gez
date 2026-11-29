import Foundation

/// Phase 20.8: Steppe Kurultai and Chinggisid Legitimacy ruling system.
///
/// Covers the Pan-Steppe Chinggisid world (11 Mongol and post-Mongol hordes:
/// `OIR`, `NYU`, `URI`, `MGH`, `KDL`, `GRH`, `CRI`, `KAZ`, `UZB`, `NOG`, `SIB`):
/// - **Chinggisid Bloodline (*Altan Urugh* vs. *Taishi / Bey*):** Each member's
///   bloodline role tracks whether its current ruler belongs to the Golden Lineage
///   of Genghis Khan (`altan_urugh`) or is a non-Chinggisid steppe power (`taishi`).
///   Non-Chinggisid rulers gain stability and authority when ruling through a
///   Chinggisid `puppet_khan` vassal, but suffer severe Chinggisid backlash
///   (`usurped_khaganate`) if they claim the Great Khaganate directly (modelling
///   Esen Taishi's 1453–1455 downfall).
/// - **Per-Horde Kurultai Legitimacy (`kurultai_legitimacy` 0..100):** Tracks each
///   horde's tribal cohesion, drifting monthly with ruler Martial, prestige, warfare,
///   stability, and bloodline standing.
/// - **Succession Kurultais (`rulerChanged`):** Whenever any member's ruler dies,
///   a Kurultai assembly tests the new ruler's martial prowess, prestige, and
///   bloodline, resulting in Acclamation, Contested succession, or a Succession
///   Crisis (triggering `kurultai_succession_crisis`). When the Great Khagan dies
///   under low authority or usurpation, a Great Kurultai election (`RulingEngine.elect`)
///   can transfer the Khaganate title to a rival horde.
/// - **Karakorum Seat Transfer:** Conquering Karakorum as an independent member
///   (when the current Khagan is not your vassal) transfers the Great Khaganate.
public enum KurultaiSystem: RulingSystem {
    public static let key = "kurultai"

    /// Outcome of a succession Kurultai assembly.
    public enum KurultaiOutcome: String, Sendable, Equatable {
        case acclaimed
        case contested
        case crisis
    }

    /// Substrings identifying Chinggisid (*Altan Urugh*) dynasties.
    private static let chinggisidDynasties: [String] = [
        "borjigin", "chinggisid", "chagatayid", "giray", "shaybanid",
        "jochid", "toluid", "ogedeid", "tuqay", "astrakhanid", "genghis"
    ]

    // MARK: - Hooks

    public static func start(_ world: inout World, date: GameDate) {
        guard RulingEngine.isActive(world, key) else { return }

        let initialLegitimacy: [(String, Double)] = [
            ("UZB", 75), ("CRI", 75),
            ("GRH", 65), ("KAZ", 65), ("MGH", 65),
            ("KDL", 60), ("OIR", 60),
            ("NOG", 55), ("URI", 55),
            ("SIB", 50), ("NYU", 45),
        ]
        for (tag, value) in initialLegitimacy {
            if let cid = world.countries.id(forTag: tag),
               RulingEngine.isMember(world, key, cid) {
                RulingEngine.setCountryValue(&world, key, "kurultai_legitimacy", cid, value)
            }
        }

        let members = RulingEngine.members(world, key)
        syncAllRoles(&world, members: members)
        for m in members {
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

        // 1. Ensure a living leader exists among members.
        if state.leader == nil {
            if let nextLeader = pickFallbackLeader(in: world, members: members) {
                RulingEngine.setLeader(&world, key, nextLeader, date: date)
            } else {
                RulingEngine.dissolve(&world, key, date: date)
                return
            }
        }

        // 2. Sync Chinggisid bloodline roles and puppet_khan roles.
        syncAllRoles(&world, members: members)

        // 3. Check Karakorum conquest seat transfer.
        checkKarakorumTransfer(&world, date: date)

        guard let leader = RulingEngine.leader(world, key) else { return }

        // Clear usurped_khaganate automatically if an Altan Urugh ruler now holds the title.
        if RulingEngine.hasRole(world, key, leader, "altan_urugh")
            && RulingEngine.hasFlag(world, key, "usurped_khaganate") {
            RulingEngine.setFlag(&world, key, "usurped_khaganate", false)
            RulingEngine.refresh(&world, leader)
        }

        // 4. Monthly Khaganate Authority drift.
        let authDelta = monthlyKhaganateAuthorityDelta(in: world)
        RulingEngine.addValue(&world, key, "khaganate_authority", authDelta)

        // 5. Monthly per-horde Kurultai Legitimacy drift (refreshing on tier transitions).
        let highThreshold = RulingEngine.param(world, key, "high_legitimacy", default: 70)
        let lowThreshold = RulingEngine.param(world, key, "low_legitimacy", default: 35)
        for m in members {
            let before = RulingEngine.countryValue(world, key, "kurultai_legitimacy", m)
            let delta = monthlyLegitimacyDelta(in: world, country: m)
            RulingEngine.addCountryValue(&world, key, "kurultai_legitimacy", m, delta)
            let after = RulingEngine.countryValue(world, key, "kurultai_legitimacy", m)

            let beforeTier = legitimacyTier(before, low: lowThreshold, high: highThreshold)
            let afterTier = legitimacyTier(after, low: lowThreshold, high: highThreshold)
            if beforeTier != afterTier {
                RulingEngine.refresh(&world, m)
            }
        }

        // 6. Sync system stage.
        syncStage(&world, leader: leader)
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
              state.isMember(country) else { return }

        // 1. Update bloodline role for the incoming ruler.
        syncBloodlineRole(&world, country: country, rulerOverride: newRuler)

        // 2. Hold the horde's own succession Kurultai.
        _ = holdSuccessionKurultai(
            &world,
            country: country,
            newRuler: newRuler,
            date: date,
            random: &random
        )

        // 3. If the Great Khagan died while usurped or under weak authority, hold a Great Kurultai.
        let electionThreshold = RulingEngine.param(world, key, "khagan_election_threshold", default: 30)
        let auth = RulingEngine.value(world, key, "khaganate_authority")
        if RulingEngine.leader(world, key) == country
            && (RulingEngine.hasFlag(world, key, "usurped_khaganate") || auth < electionThreshold) {
            _ = holdKhaganElection(&world, date: date, random: &random)
        }
    }

    public static func countryVanished(_ world: inout World, country: CountryID, date: GameDate) {
        guard let state = RulingEngine.state(world, key), state.active else { return }
        if state.leader == country {
            RulingEngine.addValue(&world, key, "khaganate_authority", -15)
        } else if state.hasRole(country, "altan_urugh") {
            RulingEngine.addValue(&world, key, "khaganate_authority", -5)
        }
    }

    public static func countryFormed(_ world: inout World, country: CountryID, formable: FormableDef, date: GameDate) {
        guard RulingEngine.isActive(world, key) else { return }

        if formable.id == "YUA" {
            RulingEngine.join(&world, key, country)
            RulingEngine.setLeader(&world, key, country, date: date)
            RulingEngine.setFlag(&world, key, "great_yuan_restored")
            RulingEngine.setFlag(&world, key, "usurped_khaganate", false)
            RulingEngine.modify(&world, key) { s in
                if s.stage < 2 { s.stage = 2 }
            }
            for m in RulingEngine.members(world, key) {
                RulingEngine.refresh(&world, m)
            }
        } else if formable.id == "GLH" {
            RulingEngine.join(&world, key, country)
            RulingEngine.setFlag(&world, key, "golden_horde_restored")
            RulingEngine.refresh(&world, country)
        }
    }

    public static func addEffects(_ world: World, country: CountryID, into fx: inout Effects) {
        guard let state = RulingEngine.state(world, key),
              state.active,
              state.isMember(country) else { return }

        let highThreshold = RulingEngine.param(world, key, "high_legitimacy", default: 70)
        let lowThreshold = RulingEngine.param(world, key, "low_legitimacy", default: 35)
        let legitimacy = RulingEngine.countryValue(world, key, "kurultai_legitimacy", country)

        if legitimacy >= highThreshold {
            fx[.armyQuality] += 0.06
            fx[.levySize] += 0.10
            fx[.moodNobles] += 0.08
        } else if legitimacy < lowThreshold {
            fx[.armyQuality] -= 0.08
            fx[.stabilityCost] += 0.15
            fx[.moodNobles] -= 0.12
        }

        // Non-Chinggisid usurpation backlash on the Khaganate leader.
        if state.leader == country && state.flags.contains("usurped_khaganate") {
            fx[.crownPower] -= 0.15
            fx[.stabilityCost] += 0.20
            fx[.moodNobles] -= 0.15
            fx[.vassalOpinion] -= 15
        } else if state.hasRole(country, "taishi") && hasPuppetKhanVassal(world, country: country) {
            // Safe regency behind a Chinggisid puppet Khan.
            fx[.crownPower] += 0.06
            fx[.stabilityCost] -= 0.06
        }

        if state.leader == country {
            if state.flags.contains("dayan_reforms") {
                fx[.armyQuality] += 0.05
                fx[.crownPower] += 0.08
            }
            if state.flags.contains("great_yuan_restored") {
                fx[.armyQuality] += 0.08
                fx[.levySize] += 0.10
                fx[.acceptedCultures] += 1.0
            }
        }

        if state.flags.contains("yassa_upheld") {
            fx[.armyQuality] += 0.03
            fx[.moodNobles] += 0.05
        }

        if state.flags.contains("golden_horde_restored")
            && country.index < world.rulings.formedAs.count
            && world.rulings.formedAs[country.index] == "GLH" {
            fx[.armyQuality] += 0.05
            fx[.tax] += 0.06
        }
    }

    // MARK: - Queries & Public Helpers

    /// True if `ruler` belongs to a Chinggisid (*Altan Urugh*) dynasty.
    public static func isChinggisid(_ world: World, ruler: CharacterID?) -> Bool {
        guard let ruler,
              ruler.index >= 0 && ruler.index < world.people.characters.dynasty.count,
              let dyn = world.people.characters.dynasty[ruler.index] else { return false }
        let lower = dyn.lowercased()
        return chinggisidDynasties.contains { lower.contains($0) }
    }

    /// True if `country` is a `taishi` member currently ruling over a Chinggisid `puppet_khan` vassal.
    public static func hasPuppetKhanVassal(_ world: World, country: CountryID) -> Bool {
        guard let state = RulingEngine.state(world, key), state.active else { return false }
        for m in state.members where m != country {
            if world.countries.overlord[m.index] == country
                && state.hasRole(m, "altan_urugh") {
                return true
            }
        }
        return false
    }

    /// Computes the monthly drift of `khaganate_authority` (0..100).
    public static func monthlyKhaganateAuthorityDelta(in world: World) -> Double {
        guard let state = RulingEngine.state(world, key),
              state.active,
              let leader = state.leader else { return 0 }

        var delta = 0.0
        let ownsKarakorum = karakorumOwner(in: world) == leader

        if state.flags.contains("usurped_khaganate") {
            delta -= 0.25
        } else if state.hasRole(leader, "altan_urugh") && ownsKarakorum && !state.hasRole(leader, "puppet_khan") {
            delta += 0.18
        } else if state.hasRole(leader, "puppet_khan") {
            delta -= 0.10
        }

        if leader.index < world.government.stability.count {
            let stab = world.government.stability[leader.index]
            if stab >= 1 {
                delta += 0.06
            } else if stab < 0 {
                delta -= 0.12
            }
        }

        if let ruler = world.countries.ruler[leader.index],
           ruler.index >= 0 && ruler.index < world.people.characters.skills.count {
            let martial = world.people.characters.skill(ruler, .martial)
            if martial >= 12 {
                delta += 0.08
            } else if martial <= 6 {
                delta -= 0.08
            }
        }

        if state.flags.contains("dayan_reforms") { delta += 0.08 }
        if state.flags.contains("great_yuan_restored") { delta += 0.12 }

        return delta
    }

    /// Computes the monthly drift of a member's `kurultai_legitimacy` (0..100).
    public static func monthlyLegitimacyDelta(in world: World, country: CountryID) -> Double {
        guard let state = RulingEngine.state(world, key),
              state.active,
              state.isMember(country) else { return 0 }

        var delta = 0.0

        // Ruler martial prowess is the bedrock of steppe authority.
        if let ruler = world.countries.ruler[country.index],
           ruler.index >= 0 && ruler.index < world.people.characters.skills.count {
            let martial = world.people.characters.skill(ruler, .martial)
            if martial >= 12 {
                delta += 0.20
            } else if martial <= 6 {
                delta -= 0.15
            }
        }

        // Prestige from victories and raids.
        let prestige = world.countries.prestige[country.index]
        if prestige >= 30 {
            delta += 0.10
        } else if prestige < 0 {
            delta -= 0.15
        }

        // Active campaigning keeps tribes unified; prolonged idleness erodes cohesion.
        let atWar = world.diplomacy.wars.contains {
            $0.attackers.contains(country) || $0.defenders.contains(country)
        }
        delta += atWar ? 0.12 : -0.05

        // Realm stability.
        if country.index < world.government.stability.count {
            let stab = world.government.stability[country.index]
            if stab >= 1 {
                delta += 0.08
            } else if stab < 0 {
                delta -= 0.15
            }
        }

        // Bloodline and usurpation rules.
        if state.leader == country && state.flags.contains("usurped_khaganate") {
            delta -= 0.45
        } else if state.hasRole(country, "altan_urugh") {
            delta += 0.06
        } else if state.hasRole(country, "taishi") && hasPuppetKhanVassal(world, country: country) {
            delta += 0.05
        }

        return delta
    }

    /// Evaluates and applies a succession Kurultai for `country` upon `newRuler` taking power.
    @discardableResult
    public static func holdSuccessionKurultai(
        _ world: inout World,
        country: CountryID,
        newRuler: CharacterID,
        date: GameDate,
        random: inout GameRandom
    ) -> KurultaiOutcome {
        let legitimacy = RulingEngine.countryValue(world, key, "kurultai_legitimacy", country)
        var martial = 8.0
        var diplomacy = 8.0
        if newRuler.index >= 0 && newRuler.index < world.people.characters.skills.count {
            martial = Double(world.people.characters.skill(newRuler, .martial))
            diplomacy = Double(world.people.characters.skill(newRuler, .diplomacy))
        }
        let prestige = world.countries.prestige[country.index]

        let bloodlineBonus: Double
        if RulingEngine.hasRole(world, key, country, "altan_urugh") {
            bloodlineBonus = 20.0
        } else if hasPuppetKhanVassal(world, country: country) {
            bloodlineBonus = 0.0
        } else {
            bloodlineBonus = -15.0
        }

        let roll = random.unit() * 10.0 - 5.0
        let score = legitimacy * 0.4 + martial * 3.0 + diplomacy * 1.0 + prestige * 0.3 + bloodlineBonus + roll

        let acclaimThreshold = RulingEngine.param(world, key, "acclamation_threshold", default: 55)
        let crisisThreshold = RulingEngine.param(world, key, "crisis_threshold", default: 35)

        let outcome: KurultaiOutcome
        if score >= acclaimThreshold {
            outcome = .acclaimed
            RulingEngine.addCountryValue(&world, key, "kurultai_legitimacy", country, 10)
            world.countries.prestige[country.index] = min(100, world.countries.prestige[country.index] + 5)
        } else if score >= crisisThreshold {
            outcome = .contested
            RulingEngine.addCountryValue(&world, key, "kurultai_legitimacy", country, -10)
            addCapitalUnrest(&world, country: country, amount: 8)
        } else {
            outcome = .crisis
            RulingEngine.addCountryValue(&world, key, "kurultai_legitimacy", country, -20)
            GovernmentSystem.changeStability(&world, country, by: -1)
            addCapitalUnrest(&world, country: country, amount: 18)
            _ = EventSystem.trigger(
                &world,
                eventID: "kurultai_succession_crisis",
                for: country,
                date: date
            )
        }

        RulingEngine.refresh(&world, country)
        return outcome
    }

    /// Holds a Great Kurultai election among independent steppe hordes to pick the Great Khagan.
    @discardableResult
    public static func holdKhaganElection(
        _ world: inout World,
        date: GameDate,
        random: inout GameRandom
    ) -> RulingElection? {
        guard let state = RulingEngine.state(world, key), state.active else { return nil }

        let candidates = state.members.filter { world.countries.overlord[$0.index] == nil }
        guard !candidates.isEmpty else { return nil }

        let voters = state.members
        let kOwner = karakorumOwner(in: world)

        let election = RulingEngine.elect(voters: voters, candidates: candidates, random: &random) { voter, candidate in
            var score = RulingEngine.countryValue(world, key, "kurultai_legitimacy", candidate) * 0.6
            score += world.countries.prestige[candidate.index] * 0.35
            if state.hasRole(candidate, "altan_urugh") {
                score += 40.0
            } else {
                score -= 20.0
            }
            if candidate == kOwner {
                score += 20.0
            }
            if voter != candidate {
                score += Double(world.diplomacy.opinion(of: candidate, by: voter)) * 0.25
            } else {
                score += 15.0
            }
            return score
        }

        guard let election else { return nil }
        let winner = election.winner
        let previousLeader = state.leader

        if winner != previousLeader {
            RulingEngine.setLeader(&world, key, winner, date: date)
        }

        let winnerIsChinggisid = RulingEngine.hasRole(world, key, winner, "altan_urugh")
        RulingEngine.setFlag(&world, key, "usurped_khaganate", !winnerIsChinggisid)
        if winnerIsChinggisid {
            RulingEngine.addValue(&world, key, "khaganate_authority", 10)
            RulingEngine.addCountryValue(&world, key, "kurultai_legitimacy", winner, 10)
        } else {
            RulingEngine.addValue(&world, key, "khaganate_authority", -10)
            RulingEngine.addCountryValue(&world, key, "kurultai_legitimacy", winner, -10)
        }

        RulingEngine.refresh(&world, winner)
        if let previousLeader, previousLeader != winner {
            RulingEngine.refresh(&world, previousLeader)
        }
        return election
    }

    // MARK: - Internal Helpers

    private static func syncAllRoles(_ world: inout World, members: [CountryID]) {
        for m in members {
            syncBloodlineRole(&world, country: m, rulerOverride: nil)
        }
        for m in members {
            let isAltan = RulingEngine.hasRole(world, key, m, "altan_urugh")
            let overlord = world.countries.overlord[m.index]
            let shouldBePuppet = isAltan
                && overlord != nil
                && RulingEngine.hasRole(world, key, overlord!, "taishi")
            let isPuppet = RulingEngine.hasRole(world, key, m, "puppet_khan")
            if shouldBePuppet && !isPuppet {
                RulingEngine.addRole(&world, key, m, "puppet_khan")
            } else if !shouldBePuppet && isPuppet {
                RulingEngine.removeRole(&world, key, m, "puppet_khan")
            }
        }
    }

    private static func syncBloodlineRole(
        _ world: inout World,
        country: CountryID,
        rulerOverride: CharacterID?
    ) {
        let ruler = rulerOverride ?? world.countries.ruler[country.index]
        guard ruler != nil else { return }
        let chinggisid = isChinggisid(world, ruler: ruler)
        let hasAltan = RulingEngine.hasRole(world, key, country, "altan_urugh")
        let hasTaishi = RulingEngine.hasRole(world, key, country, "taishi")

        if chinggisid {
            if !hasAltan { RulingEngine.addRole(&world, key, country, "altan_urugh") }
            if hasTaishi { RulingEngine.removeRole(&world, key, country, "taishi") }
        } else {
            if hasAltan { RulingEngine.removeRole(&world, key, country, "altan_urugh") }
            if !hasTaishi { RulingEngine.addRole(&world, key, country, "taishi") }
        }
    }

    private static func checkKarakorumTransfer(_ world: inout World, date: GameDate) {
        guard let state = RulingEngine.state(world, key),
              state.active,
              let leader = state.leader,
              let kOwner = karakorumOwner(in: world),
              kOwner != leader,
              state.isMember(kOwner) else { return }

        // Only independent hordes can seize the Khaganate by holding Karakorum.
        guard world.countries.overlord[kOwner.index] == nil else { return }

        // If the current Khagan is kOwner's own vassal (e.g. OIR ruling through puppet NYU),
        // kOwner is deliberately governing through a puppet Khan—do not auto-usurp.
        guard world.countries.overlord[leader.index] != kOwner else { return }

        RulingEngine.setLeader(&world, key, kOwner, date: date)
        let isAltan = RulingEngine.hasRole(world, key, kOwner, "altan_urugh")
        if isAltan {
            RulingEngine.setFlag(&world, key, "usurped_khaganate", false)
            RulingEngine.addValue(&world, key, "khaganate_authority", 10)
            RulingEngine.addCountryValue(&world, key, "kurultai_legitimacy", kOwner, 10)
        } else {
            RulingEngine.setFlag(&world, key, "usurped_khaganate", true)
            RulingEngine.addValue(&world, key, "khaganate_authority", -10)
            RulingEngine.addCountryValue(&world, key, "kurultai_legitimacy", kOwner, -15)
        }

        RulingEngine.refresh(&world, kOwner)
        RulingEngine.refresh(&world, leader)
    }

    private static func syncStage(_ world: inout World, leader: CountryID) {
        guard let state = RulingEngine.state(world, key), state.active else { return }
        let auth = RulingEngine.value(world, key, "khaganate_authority")
        let targetStage: Int
        if state.flags.contains("usurped_khaganate") {
            targetStage = 1
        } else if state.flags.contains("great_yuan_restored")
                    || state.flags.contains("dayan_reforms")
                    || auth >= 70 {
            targetStage = 2
        } else {
            targetStage = 0
        }
        if state.stage != targetStage {
            RulingEngine.modify(&world, key) { $0.stage = targetStage }
            RulingEngine.refresh(&world, leader)
        }
    }

    private static func karakorumOwner(in world: World) -> CountryID? {
        guard let pid = world.provinces.id(named: "Karakorum") else { return nil }
        return world.provinces.owner[pid.index]
    }

    private static func pickFallbackLeader(in world: World, members: [CountryID]) -> CountryID? {
        var counts = Array(repeating: 0, count: world.countries.count)
        for owner in world.provinces.owner {
            if let o = owner, o.index >= 0 && o.index < counts.count {
                counts[o.index] += 1
            }
        }
        return members.max { a, b in
            let aAltan = RulingEngine.hasRole(world, key, a, "altan_urugh") ? 1 : 0
            let bAltan = RulingEngine.hasRole(world, key, b, "altan_urugh") ? 1 : 0
            if aAltan != bAltan { return aAltan < bAltan }
            if counts[a.index] != counts[b.index] { return counts[a.index] < counts[b.index] }
            return a.index > b.index
        }
    }

    private static func legitimacyTier(_ value: Double, low: Double, high: Double) -> Int {
        if value >= high { return 2 }
        if value < low { return 0 }
        return 1
    }

    private static func addCapitalUnrest(_ world: inout World, country: CountryID, amount: Double) {
        if let cap = world.countries.capital[country.index],
           cap.index >= 0 && cap.index < world.unrest.unrest.count {
            world.unrest.unrest[cap.index] = min(100, world.unrest.unrest[cap.index] + amount)
        }
    }
}
