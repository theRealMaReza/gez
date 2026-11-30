import Foundation

/// Phase 20.8: Southeast Asian Mandala Tribute Rings ruling system.
///
/// Models the concentric, prestige-radiating *Mandala* political order across
/// Mainland and Maritime Southeast Asia (30 realms; Sinicized Confucian Dai Viet
/// is excluded):
/// - **Multiple Rival Mandala Centers (`mandala_center`):** Major courts (`AVA`,
///   `AYU`, `MAJ`, `MLC`, plus any rising independent member with >= 5 provinces
///   or >= 2 Mandala subjects and `mandala_aura >= 65`) radiate influence over
///   their outer rings. The foremost center by `mandala_aura` holds `leader`.
/// - **Per-Country Mandala Aura (`mandala_aura` 0..100):** Drifts monthly with
///   ruler prestige, stability, diplomatic/martial skill, capital development,
///   and outer-ring subject count.
/// - **Yearly *Bunga Mas* (Golden Flowers) Tribute (`runYearly`):** Outer-ring
///   subjects send yearly gold and prestige to their Mandala Center, while weak
///   centers risk having unhappy tributaries break free or peacefully defect to
///   a stronger nearby rival Mandala Center, and strong centers can peacefully
///   attract small independent neighbors into their outer ring.
/// - **Succession Oath Crises (`rulerChanged`):** Because Mandala allegiance was
///   personal to the monarch (*drinking the Water of Allegiance*), a Center
///   ruler's death causes an immediate Aura dip proportional to the heir's
///   diplomacy and martial skill; a weak succession triggers
///   `mandala_water_of_allegiance_crisis` and can immediately loose unhappy
///   outer tributaries.
public enum MandalaSystem: RulingSystem {
    public static let key = "mandala"

    /// Outcome of a Mandala Center's Water of Allegiance succession oath.
    public enum OathOutcome: String, Sendable, Equatable {
        case renewed
        case contested
        case crisis
    }

    /// Squared degree threshold for geographic reachability between capitals
    /// (12° ≈ 1,300 km in the tropics, pure arithmetic for cross-platform determinism).
    private static let reachabilityDegSq: Double = 144.0

    // MARK: - Hooks

    public static func start(_ world: inout World, date: GameDate) {
        guard RulingEngine.isActive(world, key) else { return }

        let initialAura: [(String, Double)] = [
            // 1453 Mandala Centers
            ("AYU", 72), ("MLC", 68), ("AVA", 62), ("MAJ", 52),
            // Major independent regional courts
            ("PEG", 55), ("LNA", 55), ("LXA", 50), ("BNI", 50),
            ("ARK", 48), ("PSA", 48), ("SUN", 45), ("MKS", 45),
            ("KHM", 42), ("TND", 42), ("CHA", 40), ("PGR", 40),
            ("ACE", 40), ("TER", 40), ("CEB", 38), ("MOG", 38),
            ("TID", 36), ("MGN", 35), ("SUL", 35),
            // 1453 outer tribute-ring subjects
            ("HSE", 35), ("HSI", 35), ("KAL", 35),
            ("PAT", 35), ("KED", 35), ("BAL", 35), ("PLB", 35),
        ]
        for (tag, value) in initialAura {
            if let cid = world.countries.id(forTag: tag),
               RulingEngine.isMember(world, key, cid) {
                RulingEngine.setCountryValue(&world, key, "mandala_aura", cid, value)
            }
        }

        let members = RulingEngine.members(world, key)
        syncAllRoles(&world, members: members, date: date)
        updateSplendour(&world, members: members)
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

        let highThreshold = RulingEngine.param(world, key, "high_aura", default: 70)
        let lowThreshold = RulingEngine.param(world, key, "low_aura", default: 30)

        // 1. Pre-count provinces and Mandala subjects once for O(P + M) monthly tick.
        let provCounts = provinceCounts(in: world)
        let subjCounts = mandalaSubjectCounts(in: world, members: members)

        // 2. Monthly Mandala Aura drift per member (refresh only on tier transition).
        for m in members {
            let before = RulingEngine.countryValue(world, key, "mandala_aura", m)
            let delta = monthlyAuraDelta(
                in: world,
                country: m,
                mandalaSubjects: subjCounts[m.index]
            )
            RulingEngine.addCountryValue(&world, key, "mandala_aura", m, delta)
            let after = RulingEngine.countryValue(world, key, "mandala_aura", m)

            if auraTier(before, low: lowThreshold, high: highThreshold)
                != auraTier(after, low: lowThreshold, high: highThreshold) {
                RulingEngine.refresh(&world, m)
            }
        }

        // 3. Sync mandala_center, outer_ring, and foremost leader.
        syncAllRoles(&world, members: members, date: date, provCounts: provCounts, subjCounts: subjCounts)

        // 4. Update regional Mandala Splendour.
        updateSplendour(&world, members: members)
    }

    public static func runYearly(_ world: inout World, date: GameDate, random: inout GameRandom) {
        guard let state = RulingEngine.state(world, key), state.active else { return }

        let members = state.members
        guard !members.isEmpty else { return }

        let provCounts = provinceCounts(in: world)
        let oathCrisisAura = RulingEngine.param(world, key, "oath_crisis_aura", default: 40)
        let lowAura = RulingEngine.param(world, key, "low_aura", default: 30)
        let highAura = RulingEngine.param(world, key, "high_aura", default: 70)
        let defectGap = RulingEngine.param(world, key, "defect_aura_gap", default: 20)
        let attractGap = RulingEngine.param(world, key, "attract_aura_gap", default: 25)

        // 1. Yearly Bunga Mas (Golden Flowers) tribute from outer_ring subjects to their Mandala Center.
        for m in members {
            guard let overlord = world.countries.overlord[m.index],
                  RulingEngine.hasRole(world, key, overlord, "mandala_center"),
                  let st = world.countries.subjectType[m.index],
                  (st == .tributary || st == .vassal),
                  !areAtWar(world, m, overlord) else { continue }

            let overlordAura = RulingEngine.countryValue(world, key, "mandala_aura", overlord)
            let provs = Double(max(1, provCounts[m.index]))
            let rawGift = (4.0 + 1.5 * provs) * (0.6 + 0.008 * overlordAura)
            let maxAffordable = max(0.0, world.countries.treasury[m.index] * 0.10)
            let gift = min(rawGift, maxAffordable)
            if gift >= 1.0 {
                world.countries.treasury[m.index] -= gift
                world.countries.treasury[overlord.index] += gift
            }
            world.countries.prestige[overlord.index] = min(100.0, world.countries.prestige[overlord.index] + 1.0)
            RulingEngine.addCountryValue(&world, key, "mandala_aura", overlord, 0.5)
            world.diplomacy.modifyOpinion(of: overlord, by: m, delta: 2)
        }

        // 2. Fluid tribute-ring shifts: unhappy outer tributaries under weak centers
        //    may defect to a stronger nearby rival Mandala Center or break free.
        let centers = RulingEngine.holders(world, key, "mandala_center")
        var anyShift = false

        for m in members {
            guard world.countries.subjectType[m.index] == .tributary,
                  let overlord = world.countries.overlord[m.index],
                  RulingEngine.isMember(world, key, overlord) else { continue }

            let overlordAura = RulingEngine.countryValue(world, key, "mandala_aura", overlord)
            let op = world.diplomacy.opinion(of: overlord, by: m)
            guard overlordAura < oathCrisisAura && (op < 25 || overlordAura < 25) else { continue }

            if let rival = bestRivalCenter(
                in: world,
                for: m,
                currentOverlord: overlord,
                currentOverlordAura: overlordAura,
                centers: centers,
                minAuraGap: defectGap
            ) {
                world.countries.overlord[m.index] = rival
                world.countries.subjectType[m.index] = .tributary
                world.diplomacy.modifyOpinion(of: rival, by: m, delta: 10)
                RulingEngine.addCountryValue(&world, key, "mandala_aura", overlord, -5.0)
                RulingEngine.addCountryValue(&world, key, "mandala_aura", rival, 3.0)
                anyShift = true
            } else if overlordAura < lowAura && op < 0 {
                world.countries.overlord[m.index] = nil
                world.countries.subjectType[m.index] = nil
                RulingEngine.addCountryValue(&world, key, "mandala_aura", overlord, -4.0)
                anyShift = true
            }
        }

        // 3. Peaceful attraction: high-aura Mandala Centers can draw small independent
        //    neighbors (<= 3 provinces) into their outer ring as tributaries.
        for m in members {
            guard world.countries.overlord[m.index] == nil,
                  !RulingEngine.hasRole(world, key, m, "mandala_center"),
                  provCounts[m.index] > 0 && provCounts[m.index] <= 3,
                  !isAtWar(world, m) else { continue }

            let minorAura = RulingEngine.countryValue(world, key, "mandala_aura", m)
            guard minorAura < 45 else { continue }

            if let suitor = bestAttractingCenter(
                in: world,
                for: m,
                minorAura: minorAura,
                centers: centers,
                highAura: highAura,
                minAuraGap: attractGap
            ) {
                if (random.next() % 100) < 20 {
                    world.countries.overlord[m.index] = suitor
                    world.countries.subjectType[m.index] = .tributary
                    world.diplomacy.modifyOpinion(of: suitor, by: m, delta: 10)
                    RulingEngine.addCountryValue(&world, key, "mandala_aura", suitor, 3.0)
                    anyShift = true
                }
            }
        }

        if anyShift {
            syncAllRoles(&world, members: members, date: date, provCounts: provCounts)
            updateSplendour(&world, members: members)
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
        guard RulingEngine.isActive(world, key),
              RulingEngine.isMember(world, key, country) else { return }

        if RulingEngine.hasRole(world, key, country, "mandala_center") {
            let outcome = evaluateSuccessionOath(in: world, newRuler: newRuler)
            switch outcome {
            case .renewed:
                RulingEngine.addCountryValue(&world, key, "mandala_aura", country, -6.0)
            case .contested:
                RulingEngine.addCountryValue(&world, key, "mandala_aura", country, -12.0)
            case .crisis:
                RulingEngine.addCountryValue(&world, key, "mandala_aura", country, -20.0)
                EventSystem.trigger(
                    &world,
                    eventID: "mandala_water_of_allegiance_crisis",
                    for: country,
                    date: date
                )
            }

            // Immediately test unhappy outer-ring tributaries if Aura fell below crisis threshold.
            let newAura = RulingEngine.countryValue(world, key, "mandala_aura", country)
            let oathCrisisAura = RulingEngine.param(world, key, "oath_crisis_aura", default: 40)
            let defectGap = RulingEngine.param(world, key, "defect_aura_gap", default: 20)

            if newAura < oathCrisisAura {
                let members = RulingEngine.members(world, key)
                let centers = RulingEngine.holders(world, key, "mandala_center")
                var shifted = false
                for m in members where m != country {
                    guard world.countries.overlord[m.index] == country,
                          world.countries.subjectType[m.index] == .tributary else { continue }
                    let op = world.diplomacy.opinion(of: country, by: m)
                    guard op < 15 else { continue }

                    if let rival = bestRivalCenter(
                        in: world,
                        for: m,
                        currentOverlord: country,
                        currentOverlordAura: newAura,
                        centers: centers,
                        minAuraGap: defectGap
                    ) {
                        world.countries.overlord[m.index] = rival
                        world.countries.subjectType[m.index] = .tributary
                        world.diplomacy.modifyOpinion(of: rival, by: m, delta: 10)
                        shifted = true
                    } else if outcome == .crisis && op < 0 {
                        world.countries.overlord[m.index] = nil
                        world.countries.subjectType[m.index] = nil
                        shifted = true
                    }
                }
                if shifted {
                    syncAllRoles(&world, members: members, date: date)
                }
            }

            RulingEngine.refresh(&world, country)
        } else {
            // Non-center Mandala realms experience a gentler personal-bond dip on succession.
            RulingEngine.addCountryValue(&world, key, "mandala_aura", country, -5.0)
            RulingEngine.refresh(&world, country)
        }
    }

    public static func countryVanished(_ world: inout World, country: CountryID, date: GameDate) {
        guard let state = RulingEngine.state(world, key), state.active else { return }

        if state.hasRole(country, "mandala_center") {
            RulingEngine.addValue(&world, key, "mandala_splendour", -6.0)
            for m in state.members where m != country {
                if world.countries.overlord[m.index] == country
                    && world.countries.subjectType[m.index] == .tributary {
                    world.countries.overlord[m.index] = nil
                    world.countries.subjectType[m.index] = nil
                    RulingEngine.removeRole(&world, key, m, "outer_ring")
                }
            }
        }
    }

    public static func countryFormed(
        _ world: inout World,
        country: CountryID,
        formable: FormableDef,
        date: GameDate
    ) {
        guard RulingEngine.isActive(world, key) else { return }

        switch formable.id {
        case "BRM", "SIA", "NUS", "MLY":
            RulingEngine.join(&world, key, country)
            RulingEngine.addRole(&world, key, country, "mandala_center")
            RulingEngine.addValue(&world, key, "mandala_splendour", 8.0)
            RulingEngine.modify(&world, key) { s in
                if s.stage < 2 { s.stage = 2 }
            }
            let members = RulingEngine.members(world, key)
            syncAllRoles(&world, members: members, date: date)
            for m in members {
                RulingEngine.refresh(&world, m)
            }
        default:
            break
        }
    }

    public static func addEffects(_ world: World, country: CountryID, into fx: inout Effects) {
        guard let state = RulingEngine.state(world, key),
              state.active,
              state.isMember(country) else { return }

        let highThreshold = RulingEngine.param(world, key, "high_aura", default: 70)
        let lowThreshold = RulingEngine.param(world, key, "low_aura", default: 30)
        let aura = RulingEngine.countryValue(world, key, "mandala_aura", country)

        if aura >= highThreshold {
            fx[.vassalOpinion] += 10
            fx[.trade] += 0.06
            fx[.stabilityCost] -= 0.08
        } else if aura < lowThreshold {
            fx[.vassalOpinion] -= 12
            fx[.crownPower] -= 0.08
            fx[.stabilityCost] += 0.10
        }

        let tag = world.countries.tag[country.index]
        let formed = country.index < world.rulings.formedAs.count ? world.rulings.formedAs[country.index] : nil

        if state.flags.contains("sakdina_reforms") && (tag == "AYU" || formed == "SIA") {
            fx[.crownPower] += 0.06
            fx[.tax] += 0.05
        }
        if state.flags.contains("laksamana_ordinances") && (tag == "MLC" || formed == "MLY") {
            fx[.trade] += 0.08
            fx[.tax] += 0.04
        }
        if state.flags.contains("toungoo_hegemony") && formed == "BRM" {
            fx[.levySize] += 0.10
            fx[.armyQuality] += 0.05
        }
        if state.flags.contains("nusantara_restored") && formed == "NUS" {
            fx[.trade] += 0.10
            fx[.acceptedCultures] += 1.0
        }
    }

    // MARK: - Queries & Public Helpers

    /// Evaluates a Mandala Center's Water of Allegiance oath on a new ruler's accession.
    public static func evaluateSuccessionOath(in world: World, newRuler: CharacterID) -> OathOutcome {
        guard newRuler.index >= 0 && newRuler.index < world.people.characters.skills.count else {
            return .contested
        }
        let dip = world.people.characters.skill(newRuler, .diplomacy)
        let mil = world.people.characters.skill(newRuler, .martial)
        let score = dip + mil
        if score >= 22 { return .renewed }
        if score >= 14 { return .contested }
        return .crisis
    }

    /// Computes the monthly drift of a member's `mandala_aura` (0..100).
    public static func monthlyAuraDelta(
        in world: World,
        country: CountryID,
        mandalaSubjects: Int? = nil
    ) -> Double {
        guard let state = RulingEngine.state(world, key),
              state.active,
              state.isMember(country) else { return 0 }

        var delta = 0.0

        // Prestige is the primary engine of Mandala radiance.
        let prestige = world.countries.prestige[country.index]
        if prestige >= 40 {
            delta += 0.20
        } else if prestige >= 15 {
            delta += 0.08
        } else if prestige < 0 {
            delta -= 0.18
        }

        // Stability reflects cosmic harmony (Dharma / Daulat) at court.
        if country.index < world.government.stability.count {
            let stab = world.government.stability[country.index]
            if stab >= 1 {
                delta += 0.08
            } else if stab < 0 {
                delta -= 0.15
            }
        }

        // Ruler diplomatic charisma and martial prowess.
        if let ruler = world.countries.ruler[country.index],
           ruler.index >= 0 && ruler.index < world.people.characters.skills.count {
            let avg = (world.people.characters.skill(ruler, .diplomacy)
                       + world.people.characters.skill(ruler, .martial)) / 2
            if avg >= 11 {
                delta += 0.10
            } else if avg <= 6 {
                delta -= 0.08
            }
        }

        // Capital splendour (development).
        if let cap = world.countries.capital[country.index], cap.index < world.provinces.development.count {
            let dev = world.provinces.development[cap.index]
            if dev >= 10 {
                delta += 0.10
            } else if dev >= 6 {
                delta += 0.04
            }
        }

        // Outer tribute ring amplifies a Center's radiance (capped at +0.24/mo).
        let subjects = mandalaSubjects ?? countMandalaSubjects(in: world, overlord: country, members: state.members)
        if subjects > 0 {
            delta += min(0.24, Double(subjects) * 0.06)
        }

        // Unstable warfare erodes court radiance.
        if isAtWar(world, country) && country.index < world.government.stability.count
            && world.government.stability[country.index] < 0 {
            delta -= 0.08
        }

        // Gentle reversion when no strong push is present so Aura does not pin forever.
        let current = RulingEngine.countryValue(world, key, "mandala_aura", country)
        if current > 85 && delta > 0 {
            delta *= 0.5
        } else if current < 15 && delta < 0 {
            delta *= 0.5
        }

        return delta
    }

    /// True if two countries' capitals are within Mandala geographic reachability
    /// (deterministic squared-degree check, ~1,300 km in Southeast Asia).
    public static func withinMandalaReach(_ world: World, _ a: CountryID, _ b: CountryID) -> Bool {
        guard let capA = world.countries.capital[a.index],
              let capB = world.countries.capital[b.index],
              capA.index < world.provinces.location.count,
              capB.index < world.provinces.location.count else { return false }
        let locA = world.provinces.location[capA.index]
        let locB = world.provinces.location[capB.index]
        let dLat = locA.latitude - locB.latitude
        let dLon = locA.longitude - locB.longitude
        return (dLat * dLat + dLon * dLon) <= reachabilityDegSq
    }

    // MARK: - Internal Helpers

    private static func syncAllRoles(
        _ world: inout World,
        members: [CountryID],
        date: GameDate,
        provCounts: [Int]? = nil,
        subjCounts: [Int]? = nil
    ) {
        let pCounts = provCounts ?? provinceCounts(in: world)
        let sCounts = subjCounts ?? mandalaSubjectCounts(in: world, members: members)
        let riseAura = RulingEngine.param(world, key, "center_rise_aura", default: 65)
        let fallAura = RulingEngine.param(world, key, "center_fall_aura", default: 25)

        // 1. Update mandala_center role.
        for m in members {
            let isSubordinate = isSubordinateForCenter(world, m)
            let aura = RulingEngine.countryValue(world, key, "mandala_aura", m)
            let isCenter = RulingEngine.hasRole(world, key, m, "mandala_center")

            if isCenter {
                if isSubordinate || (aura < fallAura && sCounts[m.index] == 0) {
                    RulingEngine.removeRole(&world, key, m, "mandala_center")
                }
            } else {
                if !isSubordinate && aura >= riseAura && (pCounts[m.index] >= 5 || sCounts[m.index] >= 2) {
                    RulingEngine.addRole(&world, key, m, "mandala_center")
                }
            }
        }

        // 2. Update outer_ring role based on current overlordship by an active mandala_center.
        for m in members {
            let overlord = world.countries.overlord[m.index]
            let isOuter = overlord != nil
                && RulingEngine.hasRole(world, key, overlord!, "mandala_center")
                && (world.countries.subjectType[m.index] == .tributary
                    || world.countries.subjectType[m.index] == .vassal)
            if isOuter {
                RulingEngine.addRole(&world, key, m, "outer_ring")
            } else {
                RulingEngine.removeRole(&world, key, m, "outer_ring")
            }
        }

        // 3. Point `leader` at the foremost mandala_center (highest Aura, tie-breaking deterministically).
        let centers = RulingEngine.holders(world, key, "mandala_center")
        let pool = centers.isEmpty ? members : centers
        if let best = pool.max(by: { a, b in
            let auraA = RulingEngine.countryValue(world, key, "mandala_aura", a)
            let auraB = RulingEngine.countryValue(world, key, "mandala_aura", b)
            if auraA != auraB { return auraA < auraB }
            if sCounts[a.index] != sCounts[b.index] { return sCounts[a.index] < sCounts[b.index] }
            if pCounts[a.index] != pCounts[b.index] { return pCounts[a.index] < pCounts[b.index] }
            return a.index > b.index
        }) {
            if RulingEngine.leader(world, key) != best {
                RulingEngine.setLeader(&world, key, best, date: date)
            }
        }
    }

    private static func updateSplendour(_ world: inout World, members: [CountryID]) {
        let centers = RulingEngine.holders(world, key, "mandala_center")
        let sample = centers.isEmpty ? members : centers
        guard !sample.isEmpty else { return }
        var sum = 0.0
        for c in sample {
            sum += RulingEngine.countryValue(world, key, "mandala_aura", c)
        }
        let target = sum / Double(sample.count)
        let current = RulingEngine.value(world, key, "mandala_splendour")
        let step = (target - current) * 0.25
        RulingEngine.addValue(&world, key, "mandala_splendour", step)
    }

    private static func bestRivalCenter(
        in world: World,
        for tributary: CountryID,
        currentOverlord: CountryID,
        currentOverlordAura: Double,
        centers: [CountryID],
        minAuraGap: Double
    ) -> CountryID? {
        var best: CountryID?
        var bestAura = currentOverlordAura + minAuraGap - 0.0001
        for c in centers where c != currentOverlord && c != tributary {
            guard withinMandalaReach(world, tributary, c),
                  !areAtWar(world, tributary, c),
                  world.diplomacy.opinion(of: c, by: tributary) >= -20 else { continue }
            let aura = RulingEngine.countryValue(world, key, "mandala_aura", c)
            if aura > bestAura {
                bestAura = aura
                best = c
            }
        }
        return best
    }

    private static func bestAttractingCenter(
        in world: World,
        for minor: CountryID,
        minorAura: Double,
        centers: [CountryID],
        highAura: Double,
        minAuraGap: Double
    ) -> CountryID? {
        var best: CountryID?
        var bestAura = max(highAura, minorAura + minAuraGap) - 0.0001
        for c in centers where c != minor {
            guard withinMandalaReach(world, minor, c),
                  !areAtWar(world, minor, c),
                  world.diplomacy.opinion(of: c, by: minor) >= 20 else { continue }
            let aura = RulingEngine.countryValue(world, key, "mandala_aura", c)
            if aura > bestAura {
                bestAura = aura
                best = c
            }
        }
        return best
    }

    private static func isSubordinateForCenter(_ world: World, _ c: CountryID) -> Bool {
        guard let ov = world.countries.overlord[c.index] else { return false }
        if world.countries.subjectType[c.index] == .tributary {
            // Paying external Chaogong tribute (e.g. Ayutthaya or Malacca to Ming)
            // does not disqualify a Southeast Asian court from being a Mandala Center.
            return RulingEngine.isMember(world, key, ov)
        }
        return true
    }

    private static func provinceCounts(in world: World) -> [Int] {
        var counts = Array(repeating: 0, count: world.countries.count)
        for owner in world.provinces.owner {
            if let o = owner, o.index >= 0 && o.index < counts.count {
                counts[o.index] += 1
            }
        }
        return counts
    }

    private static func mandalaSubjectCounts(in world: World, members: [CountryID]) -> [Int] {
        var counts = Array(repeating: 0, count: world.countries.count)
        for m in members {
            if let ov = world.countries.overlord[m.index],
               ov.index >= 0 && ov.index < counts.count,
               RulingEngine.isMember(world, key, ov) {
                counts[ov.index] += 1
            }
        }
        return counts
    }

    private static func countMandalaSubjects(
        in world: World,
        overlord: CountryID,
        members: [CountryID]
    ) -> Int {
        var n = 0
        for m in members where m != overlord {
            if world.countries.overlord[m.index] == overlord {
                n += 1
            }
        }
        return n
    }

    private static func isAtWar(_ world: World, _ c: CountryID) -> Bool {
        world.diplomacy.wars.contains { $0.attackers.contains(c) || $0.defenders.contains(c) }
    }

    private static func areAtWar(_ world: World, _ a: CountryID, _ b: CountryID) -> Bool {
        world.diplomacy.wars.contains {
            ($0.attackers.contains(a) && $0.defenders.contains(b))
                || ($0.attackers.contains(b) && $0.defenders.contains(a))
        }
    }

    private static func auraTier(_ value: Double, low: Double, high: Double) -> Int {
        if value >= high { return 2 }
        if value < low { return 0 }
        return 1
    }
}
