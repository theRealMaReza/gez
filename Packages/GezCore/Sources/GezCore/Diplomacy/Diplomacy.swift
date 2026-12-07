import Foundation

/// Supported diplomatic treaty types between countries (Phase 7, owner's choice).
public enum TreatyType: String, Codable, Sendable, CaseIterable {
    case alliance
    case guarantee
    case nonAggression = "non_aggression"
    case militaryAccess = "military_access"
    case truce
}

/// A formal diplomatic treaty between two sovereign countries.
public struct Treaty: Sendable, Equatable, Codable {
    public var first: CountryID
    public var second: CountryID
    public var type: TreatyType
    public var expiry: GameDate?
    public var note: String

    public init(first: CountryID, second: CountryID, type: TreatyType, expiry: GameDate? = nil, note: String = "") {
        self.first = first
        self.second = second
        self.type = type
        self.expiry = expiry
        self.note = note
    }

    /// True if the treaty involves both countries (order-independent for mutual treaties).
    public func involves(_ a: CountryID, _ b: CountryID) -> Bool {
        (first == a && second == b) || (first == b && second == a)
    }
}

/// Casus belli types recognized in the international order (Phase 7, owner's choice).
public enum CasusBelli: String, Codable, Sendable, CaseIterable {
    case reconquest
    case claim
    case holyWar
    case subjugation
    case tribute
    case succession
    case coalition
    case espionage
    case noCB
}

/// War goal specifying what must be held or achieved to earn ticking war score.
public enum WarGoal: Sendable, Equatable, Codable {
    case conquerProvince(ProvinceID)
    case superiority
    case defendCapital(ProvinceID)
}

/// An active war between two hostile coalitions.
public struct War: Sendable, Identifiable, Equatable, Codable {
    public var id: String
    public var name: String
    public var startDate: GameDate
    public var casusBelli: CasusBelli
    public var warGoal: WarGoal
    /// Primary attacker is index 0.
    public var attackers: [CountryID]
    /// Primary defender is index 0.
    public var defenders: [CountryID]
    /// War score from attacker's point of view (-1.0 ... +1.0, representing -100% to +100%).
    public var warScore: Double
    /// War score earned specifically from field battles (-0.40 ... +0.40).
    public var battleWarScore: Double
    /// Ticking war score from holding the war goal (-0.25 ... +0.25).
    public var tickingWarScore: Double
    /// War score from naval blockades (-0.15 ... +0.15).
    public var blockadeWarScore: Double = 0.0
    public var note: String

    public init(
        id: String,
        name: String,
        startDate: GameDate,
        casusBelli: CasusBelli,
        warGoal: WarGoal,
        attackers: [CountryID],
        defenders: [CountryID],
        warScore: Double = 0.0,
        battleWarScore: Double = 0.0,
        tickingWarScore: Double = 0.0,
        blockadeWarScore: Double = 0.0,
        note: String = ""
    ) {
        self.id = id
        self.name = name
        self.startDate = startDate
        self.casusBelli = casusBelli
        self.warGoal = warGoal
        self.attackers = attackers
        self.defenders = defenders
        self.warScore = warScore
        self.battleWarScore = battleWarScore
        self.tickingWarScore = tickingWarScore
        self.blockadeWarScore = blockadeWarScore
        self.note = note
    }

    public var primaryAttacker: CountryID { attackers[0] }
    public var primaryDefender: CountryID { defenders[0] }

    public func isAttacker(_ country: CountryID) -> Bool { attackers.contains(country) }
    public func isDefender(_ country: CountryID) -> Bool { defenders.contains(country) }
    public func isParticipant(_ country: CountryID) -> Bool { isAttacker(country) || isDefender(country) }

    /// Phase 22 (EU4 rule): whom `country` may make peace with. A war leader may
    /// pick any enemy (`requested`, or the enemy leader when -1 or not an enemy);
    /// anyone else may only deal with the enemy war leader.
    public func peaceTarget(for country: CountryID, requested: Int) -> CountryID? {
        guard isParticipant(country) else { return nil }
        let enemyLeader = isAttacker(country) ? primaryDefender : primaryAttacker
        let leads = country == primaryAttacker || country == primaryDefender
        guard requested >= 0 else { return enemyLeader }
        let want = CountryID(requested)
        guard areEnemies(country, want) else { return nil }
        if want == enemyLeader { return want }
        return leads ? want : nil
    }

    public func areEnemies(_ a: CountryID, _ b: CountryID) -> Bool {
        (isAttacker(a) && isDefender(b)) || (isDefender(a) && isAttacker(b))
    }

    public mutating func addAttacker(_ country: CountryID) {
        if !attackers.contains(country) {
            attackers.append(country)
        }
    }

    public mutating func addDefender(_ country: CountryID) {
        if !defenders.contains(country) {
            defenders.append(country)
        }
    }
}

/// Active war reparations agreement: payer pays 10% of monthly income to receiver until `until`.
public struct WarReparation: Sendable, Equatable, Codable {
    public var payer: CountryID
    public var receiver: CountryID
    public var until: GameDate

    public init(payer: CountryID, receiver: CountryID, until: GameDate) {
        self.payer = payer
        self.receiver = receiver
        self.until = until
    }
}

/// Complete diplomatic relations state stored on `World`.
///
/// Matrix values (opinion, trust, aggressive expansion) are stored as flat 1D arrays
/// indexed by `observer.index * countryCount + target.index` for cache-friendly access.
public struct Diplomacy: Sendable, Codable {
    public var countryCount: Int = 0

    /// Bilateral opinion (-100 ... +100). Indexed by observer * countryCount + target.
    public var opinions: [Int16] = []

    /// Bilateral trust (0 ... 100, default 50). Indexed by observer * countryCount + target.
    public var trusts: [Int8] = []

    /// Aggressive expansion generated by target in observer's eyes (0.0 ... 1000.0).
    public var aggressiveExpansion: [Float] = []

    /// Active treaties across all nations.
    public var treaties: [Treaty] = []

    /// Active wars currently being waged.
    public var wars: [War] = []

    /// Active war reparations (10% monthly income transfers for 10 years).
    public var warReparations: [WarReparation] = []

    /// Active coalitions against aggressive expanders: target -> coalition member countries.
    public var coalitions: [CountryID: Set<CountryID>] = [:]
    /// Pending peace offers sent to human-controlled countries awaiting acceptance/rejection.
    public var pendingPeaceOffers: [PeaceOffer] = []
    /// Pending calls to arms sent to human-controlled countries awaiting acceptance/rejection (Phase 25).
    public var pendingCallsToArms: [PendingCallToArms] = []

    /// Active diplomat missions across all countries (Phase 20.9).
    public var diplomatMissions: [DiplomatMission] = []
    /// Next deterministic ID for newly dispatched diplomat missions.
    public var nextDiplomatMissionID: Int = 1

    public init() {}

    public mutating func resize(countries n: Int) {
        self.countryCount = n
        let size = n * n
        self.opinions = Array(repeating: 0, count: size)
        self.trusts = Array(repeating: 50, count: size)
        self.aggressiveExpansion = Array(repeating: 0.0, count: size)
    }

    /// Grows the N×N diplomatic matrices to `newCount` countries while preserving
    /// every existing country pair's opinion, trust, and aggressive expansion.
    public mutating func grow(toCountries newCount: Int) {
        guard newCount > countryCount else { return }
        let oldN = countryCount
        var newOpinions = Array(repeating: Int16(0), count: newCount * newCount)
        var newTrusts = Array(repeating: Int8(50), count: newCount * newCount)
        var newAE = Array(repeating: Float(0.0), count: newCount * newCount)
        for row in 0..<oldN {
            let oldBase = row * oldN
            let newBase = row * newCount
            for col in 0..<oldN {
                newOpinions[newBase + col] = opinions[oldBase + col]
                newTrusts[newBase + col] = trusts[oldBase + col]
                newAE[newBase + col] = aggressiveExpansion[oldBase + col]
            }
        }
        self.countryCount = newCount
        self.opinions = newOpinions
        self.trusts = newTrusts
        self.aggressiveExpansion = newAE
    }

    private func index(observer: CountryID, target: CountryID) -> Int {
        precondition(observer.index < countryCount && target.index < countryCount, "CountryID out of bounds")
        return observer.index * countryCount + target.index
    }

    // MARK: - Opinion (-100 ... +100)

    public func opinion(of target: CountryID, by observer: CountryID) -> Int {
        guard countryCount > 0, observer.index < countryCount, target.index < countryCount else { return 0 }
        if observer == target { return 100 }
        return Int(opinions[index(observer: observer, target: target)])
    }

    public mutating func setOpinion(of target: CountryID, by observer: CountryID, value: Int) {
        guard countryCount > 0, observer.index < countryCount, target.index < countryCount else { return }
        guard observer != target else { return }
        let clamped = Int16(max(-100, min(100, value)))
        opinions[index(observer: observer, target: target)] = clamped
    }

    public mutating func modifyOpinion(of target: CountryID, by observer: CountryID, delta: Int) {
        let current = opinion(of: target, by: observer)
        setOpinion(of: target, by: observer, value: current + delta)
    }

    // MARK: - Trust (0 ... 100, default 50)

    public func trust(of target: CountryID, by observer: CountryID) -> Int {
        guard countryCount > 0, observer.index < countryCount, target.index < countryCount else { return 50 }
        if observer == target { return 100 }
        return Int(trusts[index(observer: observer, target: target)])
    }

    public mutating func setTrust(of target: CountryID, by observer: CountryID, value: Int) {
        guard countryCount > 0, observer.index < countryCount, target.index < countryCount else { return }
        guard observer != target else { return }
        let clamped = Int8(max(0, min(100, value)))
        trusts[index(observer: observer, target: target)] = clamped
    }

    public mutating func modifyTrust(of target: CountryID, by observer: CountryID, delta: Int) {
        let current = trust(of: target, by: observer)
        setTrust(of: target, by: observer, value: current + delta)
    }

    // MARK: - Aggressive Expansion

    public func aggressiveExpansion(of target: CountryID, by observer: CountryID) -> Double {
        guard countryCount > 0, observer.index < countryCount, target.index < countryCount else { return 0 }
        if observer == target { return 0 }
        return Double(aggressiveExpansion[index(observer: observer, target: target)])
    }

    public mutating func addAggressiveExpansion(target: CountryID, observer: CountryID, amount: Double) {
        guard countryCount > 0, observer.index < countryCount, target.index < countryCount else { return }
        guard observer != target else { return }
        let idx = index(observer: observer, target: target)
        let newAE = max(0.0, Float(aggressiveExpansion[idx]) + Float(amount))
        aggressiveExpansion[idx] = newAE
    }

    public mutating func decayAggressiveExpansion(amount: Double) {
        guard countryCount > 0 else { return }
        let amt = Float(amount)
        for i in 0..<aggressiveExpansion.count {
            if aggressiveExpansion[i] > 0 {
                aggressiveExpansion[i] = max(0.0, aggressiveExpansion[i] - amt)
            }
        }
    }

    // MARK: - Baseline Opinion Factors & Relation Slots

    /// Shared baseline opinion components (religion, government, overlord/subject)
    /// used by `DiplomacyLoader` and UI relation breakdowns.
    public static func baselineOpinionFactors(
        of target: CountryID,
        by observer: CountryID,
        in world: World
    ) -> [(label: String, value: Int)] {
        guard observer != target,
              observer.index < world.countries.count,
              target.index < world.countries.count else {
            return []
        }
        var out: [(label: String, value: Int)] = []
        let relObs = world.countries.religion[observer.index]
        let relTgt = world.countries.religion[target.index]
        if relObs == relTgt {
            out.append(("Same state religion (\(relTgt.displayName))", 10))
        } else if relObs.family == relTgt.family {
            out.append(("Same religious family (\(relTgt.displayName))", -10))
        } else {
            out.append(("Different religious family (\(relTgt.displayName))", -25))
        }

        let govObs = world.countries.government[observer.index]
        let govTgt = world.countries.government[target.index]
        if govObs == govTgt {
            out.append(("Same government (\(govTgt.displayName))", 10))
        } else {
            out.append(("Different government (\(govTgt.displayName))", -5))
        }

        if world.countries.overlord[observer.index] == target {
            let bonus = world.countries.subjectType[observer.index] == .vassal ? 30 : 15
            out.append(("Overlord", bonus))
        } else if world.countries.overlord[target.index] == observer {
            let bonus = world.countries.subjectType[target.index] == .vassal ? 30 : 15
            out.append(("Subject realm", bonus))
        }

        if let langBonus = LanguageSystem.courtLanguageOpinionBonus(world, observer: observer, target: target) {
            out.append(langBonus)
        }
        return out
    }

    public struct RelationSlotsComponents: Sendable, Equatable {
        public let base: Int
        public let rulerDiplomacy: Int
        public let chancellorDiplomacy: Int
        public let diplomaticTech: Int
        public let total: Int
    }

    public func relationSlotsComponents(for country: CountryID, world: World) -> RelationSlotsComponents {
        let base = 4
        var rulerBonus = 0
        if let rulerID = world.countries.ruler[country.index] {
            let dipSkill = world.people.characters.skills[rulerID.index][Skill.diplomacy.rawValue]
            rulerBonus = dipSkill / 5
        }
        var chanBonus = 0
        if let chancellorID = world.countries.council[country.index][CouncilSeat.chancellor.rawValue] {
            let chanSkill = world.people.characters.skills[chancellorID.index][Skill.diplomacy.rawValue]
            chanBonus = chanSkill / 10
        }
        let techBonus = world.techEffects(country, track: .diplomatic).relations
        return RelationSlotsComponents(
            base: base,
            rulerDiplomacy: rulerBonus,
            chancellorDiplomacy: chanBonus,
            diplomaticTech: techBonus,
            total: base + rulerBonus + chanBonus + techBonus
        )
    }

    /// Diplomatic relation slots available to a country: base 4 + ruler Diplomacy skill / 5 + Chancellor / 10 + Diplomatic Tech.
    public func relationSlots(for country: CountryID, world: World) -> Int {
        relationSlotsComponents(for: country, world: world).total
    }

    /// Number of diplomatic relation slots currently used:
    /// Alliances, guarantees (by guarantor), non-aggression pacts, royal marriages, and vassals (by overlord).
    public func usedRelationSlots(for country: CountryID, world: World) -> Int {
        var used = 0

        for t in treaties {
            switch t.type {
            case .alliance, .nonAggression:
                if t.first == country || t.second == country { used += 1 }
            case .guarantee:
                if t.first == country { used += 1 }
            case .militaryAccess, .truce:
                break // Access and truces do not take up diplomatic slots
            }
        }

        // Royal marriages with other ruling families take slots
        // Check marriages of ruling family
        if let rulerID = world.countries.ruler[country.index] {
            for spouseID in world.people.characters.spouses[rulerID.index] {
                // If spouse is from a different court
                if let spouseCourt = world.people.characters.court[spouseID.index], spouseCourt != country {
                    used += 1
                }
            }
        }

        // Vassals take a slot from the overlord
        let vassals = world.countries.subjects(of: country)
        used += vassals.count

        return used
    }

    // MARK: - Treaties

    public func hasTreaty(_ type: TreatyType, between a: CountryID, and b: CountryID) -> Bool {
        treaties.contains { t in
            guard t.type == type else { return false }
            switch type {
            case .alliance, .nonAggression, .truce:
                return t.involves(a, b)
            case .guarantee:
                return t.first == a && t.second == b
            case .militaryAccess:
                return t.first == a && t.second == b
            }
        }
    }

    public func treaty(_ type: TreatyType, between a: CountryID, and b: CountryID) -> Treaty? {
        treaties.first { t in
            guard t.type == type else { return false }
            switch type {
            case .alliance, .nonAggression, .truce:
                return t.involves(a, b)
            case .guarantee, .militaryAccess:
                return t.first == a && t.second == b
            }
        }
    }

    public mutating func addTreaty(_ treaty: Treaty) {
        if !hasTreaty(treaty.type, between: treaty.first, and: treaty.second) {
            treaties.append(treaty)
        }
    }

    public mutating func removeTreaty(_ type: TreatyType, between a: CountryID, and b: CountryID) {
        treaties.removeAll { t in
            guard t.type == type else { return false }
            switch type {
            case .alliance, .nonAggression, .truce:
                return t.involves(a, b)
            case .guarantee, .militaryAccess:
                return t.first == a && t.second == b
            }
        }
    }

    public func areAllies(_ a: CountryID, _ b: CountryID) -> Bool {
        hasTreaty(.alliance, between: a, and: b)
    }

    public func hasTruce(_ a: CountryID, _ b: CountryID) -> Bool {
        hasTreaty(.truce, between: a, and: b)
    }

    public func hasMilitaryAccess(country: CountryID, through territoryOwner: CountryID) -> Bool {
        if country == territoryOwner { return true }
        if areAllies(country, territoryOwner) { return true }
        if hasTreaty(.militaryAccess, between: territoryOwner, and: country) { return true }
        return false
    }

    // MARK: - Wars

    public func isAtWar(_ a: CountryID, _ b: CountryID) -> Bool {
        wars.contains { $0.areEnemies(a, b) }
    }

    public func activeWar(between a: CountryID, and b: CountryID) -> War? {
        wars.first { $0.areEnemies(a, b) }
    }

    public func activeWars(for country: CountryID) -> [War] {
        wars.filter { $0.isParticipant(country) }
    }

    public mutating func addWar(_ war: War) {
        if !wars.contains(where: { $0.id == war.id }) {
            wars.append(war)
        }
    }

    public mutating func updateWar(_ war: War) {
        if let idx = wars.firstIndex(where: { $0.id == war.id }) {
            wars[idx] = war
        }
    }

    public mutating func endWar(id: String) {
        wars.removeAll { $0.id == id }
    }

    // MARK: - Diplomats (Phase 20.9)

    /// Breakdown of a country's total diplomat count: base 2, +1 when chancellor diplomacy is high.
    public func diplomatCapacityComponents(for country: CountryID, in world: World) -> DiplomatCapacityComponents {
        let base = DiplomatRules.baseDiplomats
        var chancellorBonus = 0
        if country.index >= 0 && country.index < world.countries.count,
           let chanID = world.countries.council[country.index][CouncilSeat.chancellor.rawValue],
           chanID.index < world.people.characters.count {
            let dip = world.people.characters.skills[chanID.index][Skill.diplomacy.rawValue]
            if dip >= DiplomatRules.chancellorBonusSkillThreshold {
                chancellorBonus = 1
            }
        }
        let missionBonus = world.missions.extraDiplomats(for: country)
        let gpBonus = GreatPowerRules.diplomatBonus(forRank: world.greatPowers.effectiveRank(country))
        let ageBonus = world.ages.extraDiplomats(for: country)
        return DiplomatCapacityComponents(
            base: base,
            chancellorBonus: chancellorBonus,
            missionBonus: missionBonus,
            greatPowerBonus: gpBonus,
            ageBonus: ageBonus,
            total: base + chancellorBonus + missionBonus + gpBonus + ageBonus
        )
    }

    /// Total number of diplomats a country has (2 base, +1 with a skilled chancellor).
    public func diplomatCapacity(for country: CountryID, in world: World) -> Int {
        diplomatCapacityComponents(for: country, in: world).total
    }

    /// All active diplomat missions belonging to `country`.
    public func activeMissions(for country: CountryID) -> [DiplomatMission] {
        diplomatMissions.filter { $0.sender == country }
    }

    /// Number of diplomats currently busy (travelling out, working, or returning).
    public func busyDiplomats(for country: CountryID) -> Int {
        var count = 0
        for m in diplomatMissions where m.sender == country {
            count += 1
        }
        return count
    }

    /// Number of idle diplomats currently free for a new assignment.
    public func availableDiplomats(for country: CountryID, in world: World) -> Int {
        max(0, diplomatCapacity(for: country, in: world) - busyDiplomats(for: country))
    }

    /// Active claim-fabrication mission by `country` on `province`, if any.
    public func fabricateClaimMission(by country: CountryID, on province: ProvinceID) -> DiplomatMission? {
        diplomatMissions.first { m in
            guard m.sender == country else { return false }
            if case .fabricateClaim(let p, _) = m.task {
                return p == province
            }
            return false
        }
    }

    /// True if `country` already has a diplomat fabricating a claim on `province` (travelling or working).
    public func isFabricatingClaim(by country: CountryID, on province: ProvinceID) -> Bool {
        diplomatMissions.contains { m in
            guard m.sender == country && m.phase != .returning else { return false }
            if case .fabricateClaim(let p, _) = m.task {
                return p == province
            }
            return false
        }
    }

    /// Active improve-relations mission by `country` with `target`, if any.
    public func improveRelationsMission(by country: CountryID, with target: CountryID) -> DiplomatMission? {
        diplomatMissions.first { m in
            guard m.sender == country else { return false }
            if case .improveRelations(let t) = m.task {
                return t == target
            }
            return false
        }
    }

    /// True if `country` already has a diplomat improving relations with `target` (travelling or working).
    public func isImprovingRelations(by country: CountryID, with target: CountryID) -> Bool {
        diplomatMissions.contains { m in
            guard m.sender == country && m.phase != .returning else { return false }
            if case .improveRelations(let t) = m.task {
                return t == target
            }
            return false
        }
    }
}
