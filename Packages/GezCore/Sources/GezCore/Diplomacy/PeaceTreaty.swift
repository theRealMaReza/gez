import Foundation

/// A single demand included in a peace treaty offer.
public enum PeaceDemand: Sendable, Equatable, Hashable, Codable {
    /// Transfer province ownership from the losing side to `to`.
    case cedeProvince(province: ProvinceID, to: CountryID)
    /// Return a lawful core province from the losing side to `to`.
    case returnCore(province: ProvinceID, to: CountryID)
    /// One-time ducat indemnity transferred from loser to winner.
    case ducatIndemnity(amount: Double)
    /// War reparations: loser pays 10% of monthly income to winner for 10 years.
    case warReparations
    /// Force loser to become a vassal of winner.
    case makeVassal
    /// Force loser to become a tributary of winner.
    case makeTributary
    /// Force loser to break existing diplomatic treaties with a third country.
    case annulTreaty(with: CountryID)
    /// Release a country holding cores inside the loser's territory as a sovereign state.
    case releaseNation(country: CountryID)
    /// Phase 22: the loser adopts the winner's state religion (holy wars only, owner's pick).
    case changeReligion
    /// Phase 22: humiliate the loser: prestige moves from loser to winner, the loser
    /// loses stability and resents the winner (owner's pick "prestige swap").
    case humiliate
    /// Phase 22: status quo: each of the two signatories keeps the other's provinces it
    /// occupies, but only where it holds a core or claim; all other land goes back.
    case statusQuo
}

/// Phase 22 numbers for the new peace terms (owner's picks, 5 Dec 2026).
public enum PeaceModel {
    /// War score cost of humiliating the loser.
    public static let humiliateCost = 15
    /// Prestige taken from the loser and given to the winner.
    public static let humiliatePrestige = 25.0
    /// Stability lost by the humiliated loser.
    public static let humiliateStability = -1
    /// Opinion change of the loser towards the winner.
    public static let humiliateOpinion = -50
    /// Religion change: war score per point of the loser's development, and its bounds.
    public static let religionCostPerDev = 1.5
    public static let religionMinCost = 15
    public static let religionMaxCost = 75
    /// Accept-meter reason: the loser fights for its faith when asked to change it.
    public static let faithRefusal = -15
}

/// How a peace deal ends or changes the war (Phase 22, EU4 rule, owner's pick).
public enum PeaceScope: Sendable, Equatable {
    /// Both war leaders sign: the whole war ends.
    case wholeWar
    /// One signatory is not a war leader: that country alone leaves the war.
    case separate(leaver: CountryID)
}

/// Proposed or enacted peace deal ending (or exiting) a war.
public struct PeaceOffer: Sendable, Equatable, Codable {
    public var warID: String
    public var winner: CountryID
    public var loser: CountryID
    public var demands: [PeaceDemand]

    public init(warID: String, winner: CountryID, loser: CountryID, demands: [PeaceDemand]) {
        self.warID = warID
        self.winner = winner
        self.loser = loser
        self.demands = demands
    }
}

extension PeaceOffer {
    /// True if `country` signs this offer (either side).
    public func involves(_ country: CountryID) -> Bool { winner == country || loser == country }
}

extension Diplomacy {
    /// Phase 22: peace offers waiting for `player`'s answer, whether they demand
    /// from the player or offer the player terms.
    public func pendingPeaceOffers(for player: CountryID) -> [PeaceOffer] {
        pendingPeaceOffers.filter { $0.involves(player) }
    }
}

/// Evaluation of whether the AI/target will accept a peace offer.
public struct PeaceEvaluation: Sendable, Equatable {
    public var willAccept: Bool
    public var score: Int
    public var totalCost: Int
    public var factors: [(name: String, score: Int)]

    public init(willAccept: Bool, score: Int, totalCost: Int, factors: [(name: String, score: Int)]) {
        self.willAccept = willAccept
        self.score = score
        self.totalCost = totalCost
        self.factors = factors
    }

    public static func == (lhs: PeaceEvaluation, rhs: PeaceEvaluation) -> Bool {
        guard lhs.willAccept == rhs.willAccept,
              lhs.score == rhs.score,
              lhs.totalCost == rhs.totalCost,
              lhs.factors.count == rhs.factors.count else {
            return false
        }
        for (a, b) in zip(lhs.factors, rhs.factors) {
            if a.name != b.name || a.score != b.score { return false }
        }
        return true
    }
}

/// Phase 22 accept meter: the evaluation plus what it would take to get a yes.
public struct PeaceAdvice: Sendable, Equatable {
    public var evaluation: PeaceEvaluation
    /// Points missing for a yes (0 when they already accept).
    public var shortBy: Int
    /// Demands to drop to get a yes (one if a single one is enough, cheapest first).
    public var dropDemands: [PeaceDemand]
    /// True when they would refuse even with every demand dropped (white peace).
    public var refusesAnyTerms: Bool
}

/// Failure reasons when proposing or executing a peace treaty.
public enum PeaceTreatyError: Error, Sendable, Equatable {
    case warNotFound
    case notBelligerents
    case exceedsMaxCost(cost: Int)
    case invalidDemand(String)
    case rejected(evaluation: PeaceEvaluation)
    /// Phase 22: two countries that both follow someone else's lead cannot make peace,
    /// and an ally leaving a war can only ask for white peace (EU4 rule, owner's pick).
    case notWarLeader
}

// MARK: - War Score, Cost, Truce & AE Helpers

extension Diplomacy {

    /// War score percentage cost (0...100) for a single `PeaceDemand`.
    public func peaceDemandCost(
        _ demand: PeaceDemand,
        loser: CountryID,
        war: War,
        in world: World
    ) -> Int {
        let winnerForCost: CountryID? = war.isAttacker(loser) ? war.defenders.first : war.attackers.first
        let gpCostMult = GreatPowerRules.peaceCostMultiplier(
            winnerRank: winnerForCost.flatMap { world.greatPowers.effectiveRank($0) },
            loserRank: world.greatPowers.effectiveRank(loser)
        )
        switch demand {
        case .cedeProvince(let pid, let recipient):
            let dev = max(1, world.provinces.development[pid.index])
            var cost = Double(min(45, max(4, dev * 3)))
            if world.provinces.claims[pid.index].contains(recipient) {
                cost *= 0.90
            }
            if war.casusBelli == .reconquest && world.provinces.cores[pid.index].contains(recipient) {
                cost *= 0.75
            }
            // Unoccupied provinces cost +50% war score
            let isOccupied = world.provinces.occupiedBy[pid.index].map { war.areEnemies($0, loser) } ?? false
            if !isOccupied {
                cost *= 1.50
            }
            cost *= max(0.5, 1.0 - world.techEffects(recipient, track: .administrative).adminEff)
            let recipientMult = GreatPowerRules.peaceCostMultiplier(
                winnerRank: world.greatPowers.effectiveRank(recipient),
                loserRank: world.greatPowers.effectiveRank(loser)
            )
            cost *= recipientMult
            cost *= world.ages.provincePeaceCostMultiplier(for: recipient, against: loser, in: world)
            if war.casusBelli == .holyWar {
                cost *= world.ages.holyWarPeaceCostMultiplier()
            }
            return min(100, max(3, Int(cost.rounded())))

        case .returnCore(let pid, let recipient):
            let dev = max(1, world.provinces.development[pid.index])
            var cost = Double(min(40, max(3, Int((Double(dev) * 2.2).rounded()))))
            if war.casusBelli == .reconquest {
                cost *= 0.75
            }
            cost *= max(0.5, 1.0 - world.techEffects(recipient, track: .administrative).adminEff)
            let recipientMult = GreatPowerRules.peaceCostMultiplier(
                winnerRank: world.greatPowers.effectiveRank(recipient),
                loserRank: world.greatPowers.effectiveRank(loser)
            )
            cost *= recipientMult
            cost *= world.ages.provincePeaceCostMultiplier(for: recipient, against: loser, in: world)
            if war.casusBelli == .holyWar {
                cost *= world.ages.holyWarPeaceCostMultiplier()
            }
            return min(100, max(3, Int(cost.rounded())))

        case .ducatIndemnity(let amount):
            // 5% per 50 ducats, minimum 5%, max 25%
            return min(25, max(5, Int((amount / 10.0).rounded())))

        case .warReparations:
            return 10

        case .makeVassal:
            let dev = max(1, world.totalDevelopment(of: loser))
            var cost = Double(dev) * 2.5
            if war.casusBelli == .subjugation {
                cost *= 0.5
            }
            if let winner = winnerForCost {
                cost *= max(0.5, 1.0 - world.techEffects(winner, track: .administrative).adminEff)
            }
            cost *= gpCostMult
            return max(15, Int(cost.rounded()))

        case .makeTributary:
            let dev = max(1, world.totalDevelopment(of: loser))
            var cost = Double(dev) * 1.2
            if war.casusBelli == .tribute {
                cost *= 0.65
            }
            if let winner = winnerForCost {
                cost *= max(0.5, 1.0 - world.techEffects(winner, track: .administrative).adminEff)
            }
            cost *= gpCostMult
            return min(85, max(12, Int(cost.rounded())))

        case .annulTreaty:
            return 10

        case .releaseNation(let country):
            var sum = 0
            for p in world.provinces(ownedBy: loser) where world.provinces.cores[p.index].contains(country) {
                let dev = max(1, world.provinces.development[p.index])
                sum += max(3, Int((Double(dev) * 2.0).rounded()))
            }
            let adjusted = Int((Double(sum) * gpCostMult).rounded())
            return min(100, max(5, adjusted))

        case .changeReligion:
            let dev = Double(max(1, world.totalDevelopment(of: loser)))
            let cost = Int((dev * PeaceModel.religionCostPerDev * gpCostMult).rounded())
            return min(PeaceModel.religionMaxCost, max(PeaceModel.religionMinCost, cost))

        case .humiliate:
            return PeaceModel.humiliateCost

        case .statusQuo:
            guard let winner = winnerForCost else { return 0 }
            return statusQuoCost(winner: winner, loser: loser, war: war, in: world)
        }
    }

    /// Provinces that change hands under a status quo peace between `a` and `b`
    /// (owner's pick: each keeps the other's occupied provinces where it holds a core or claim).
    public func statusQuoTransfers(
        between a: CountryID,
        and b: CountryID,
        war: War,
        in world: World
    ) -> [(province: ProvinceID, to: CountryID)] {
        var out: [(province: ProvinceID, to: CountryID)] = []
        for (owner, taker) in [(a, b), (b, a)] {
            for pid in world.provinces(ownedBy: owner) {
                guard let occ = world.provinces.occupiedBy[pid.index], war.areEnemies(occ, owner) else { continue }
                if world.provinces.cores[pid.index].contains(taker) || world.provinces.claims[pid.index].contains(taker) {
                    out.append((pid, taker))
                }
            }
        }
        return out.sorted { $0.province.index < $1.province.index }
    }

    /// War score worth of a status quo for `winner`: what it gains minus what it gives up (never below 0).
    public func statusQuoCost(winner: CountryID, loser: CountryID, war: War, in world: World) -> Int {
        var net = 0
        for t in statusQuoTransfers(between: winner, and: loser, war: war, in: world) {
            let from = t.to == winner ? loser : winner
            let c = peaceDemandCost(.cedeProvince(province: t.province, to: t.to), loser: from, war: war, in: world)
            net += t.to == winner ? c : -c
        }
        return min(100, max(0, net))
    }

    /// Phase 22 (EU4 rule, owner's pick): a deal between the two war leaders ends the war;
    /// a deal between a war leader and an enemy who is not a leader takes that one country
    /// out of the war. Two non-leaders cannot make peace with each other.
    public func peaceScope(winner: CountryID, loser: CountryID, war: War) -> PeaceScope? {
        let leaders = [war.primaryAttacker, war.primaryDefender]
        let winnerLeads = leaders.contains(winner)
        let loserLeads = leaders.contains(loser)
        switch (winnerLeads, loserLeads) {
        case (true, true): return .wholeWar
        case (true, false): return .separate(leaver: loser)
        case (false, true): return .separate(leaver: winner)
        case (false, false): return nil
        }
    }

    /// Why a demand cannot be part of this deal, or nil if it can.
    public func peaceDemandProblem(_ demand: PeaceDemand, offer: PeaceOffer, war: War, in world: World) -> String? {
        switch demand {
        case .cedeProvince(let pid, _), .returnCore(let pid, _):
            if world.provinces.owner[pid.index] != offer.loser {
                return "\(world.countries.name[offer.loser.index]) does not own \(world.provinces.name[pid.index])."
            }
        case .changeReligion:
            if war.casusBelli != .holyWar { return "A change of religion can only be demanded in a holy war." }
            if world.countries.religion[offer.loser.index] == world.countries.religion[offer.winner.index] {
                return "They already share your faith."
            }
        case .makeVassal, .makeTributary:
            if world.countries.overlord[offer.loser.index] != nil { return "They are already someone's subject." }
        default:
            break
        }
        return nil
    }

    /// Total war score percentage cost across all demands in an offer.
    public func totalPeaceCost(for offer: PeaceOffer, war: War, in world: World) -> Int {
        offer.demands.reduce(0) { $0 + peaceDemandCost($1, loser: offer.loser, war: war, in: world) }
    }

    /// Truce length in years (5 to 15) scaled linearly with total peace score cost (0...100).
    public func truceDurationYears(forPeaceCost cost: Int) -> Int {
        let clamped = max(0, min(100, cost))
        return 5 + (clamped / 10)
    }

    /// Computes aggressive expansion generated by `winner` enforcing `offer`.
    public func aggressiveExpansionForPeace(
        _ offer: PeaceOffer,
        war: War,
        in world: World
    ) -> Double {
        var totalAE = 0.0
        for demand in offer.demands {
            switch demand {
            case .cedeProvince(let pid, let recipient):
                if war.casusBelli == .reconquest && world.provinces.cores[pid.index].contains(recipient) {
                    continue // Zero AE for returning cores in reconquest
                }
                let cost = Double(peaceDemandCost(demand, loser: offer.loser, war: war, in: world))
                var mod = 0.75
                if war.casusBelli == .claim && world.provinces.claims[pid.index].contains(recipient) {
                    mod = 0.65
                } else if war.casusBelli == .holyWar {
                    mod = 0.60
                } else if war.casusBelli == .coalition {
                    mod = 0.35
                }
                totalAE += cost * mod

            case .makeVassal:
                let cost = Double(peaceDemandCost(demand, loser: offer.loser, war: war, in: world))
                let mod = (war.casusBelli == .subjugation) ? 0.35 : 0.60
                totalAE += cost * mod

            case .returnCore, .releaseNation, .ducatIndemnity, .warReparations, .annulTreaty, .makeTributary,
                 .changeReligion, .humiliate, .statusQuo:
                break
            }
        }
        let aeAdminMult = max(0.5, 1.0 - world.techEffects(offer.winner, track: .administrative).adminEff)
        let ageAEMult = world.ages.peaceAEMultiplier(for: offer.winner)
            * (war.casusBelli == .holyWar ? world.ages.holyWarAEMultiplier() : 1.0)
            * (war.casusBelli == .espionage ? SpyModel.cbAEMultiplier : 1.0)
        return totalAE * aeAdminMult * ageAEMult
    }

    /// Evaluates whether the losing country accepts a proposed peace offer.
    public func evaluatePeaceOffer(
        _ offer: PeaceOffer,
        date: GameDate,
        in world: World
    ) -> PeaceEvaluation {
        guard let war = wars.first(where: { $0.id == offer.warID }) else {
            return PeaceEvaluation(willAccept: false, score: -100, totalCost: 0, factors: [("War Not Found", -100)])
        }
        guard let scope = peaceScope(winner: offer.winner, loser: offer.loser, war: war) else {
            return PeaceEvaluation(willAccept: false, score: -100, totalCost: 0, factors: [("Not a War Leader", -100)])
        }

        let totalCost = totalPeaceCost(for: offer, war: war, in: world)
        if totalCost > 100 {
            return PeaceEvaluation(willAccept: false, score: -999, totalCost: totalCost, factors: [("Exceeds 100% Max Cost", -999)])
        }

        var factors: [(name: String, score: Int)] = []

        // Winner's war score from their side (-100 ... +100)
        let winnerIsAttacker = war.isAttacker(offer.winner)
        let rawWS = winnerIsAttacker ? war.warScore : -war.warScore
        let winnerWSPercent = Int((rawWS * 100.0).rounded())

        // Base comparison: warscore vs demand cost
        factors.append(("War Score vs Treaty Cost", winnerWSPercent - totalCost))

        // Full occupation check on loser
        let loserProvs = world.provinces(ownedBy: offer.loser)
        let fullyOccupied = !loserProvs.isEmpty && loserProvs.allSatisfy { pid in
            if let occ = world.provinces.occupiedBy[pid.index] {
                return war.areEnemies(occ, offer.loser)
            }
            return false
        }
        if fullyOccupied {
            factors.append(("Total Occupation", 1000))
        } else {
            // Capital occupied bonus
            if let cap = world.countries.capital[offer.loser.index],
               let occ = world.provinces.occupiedBy[cap.index],
               war.areEnemies(occ, offer.loser) {
                factors.append(("Capital Occupied", 10))
            }

            // Remaining army check
            let loserMen = world.totalSoldiers(of: offer.loser)
            let winnerMen = world.totalSoldiers(of: offer.winner)
            if loserMen == 0 {
                factors.append(("No Standing Army", 20))
            } else if winnerMen >= loserMen * 2 {
                factors.append(("Military Superiority", 10))
            }

            // War duration modifier
            let monthsFought = max(0, (date.year - war.startDate.year) * 12 + (date.month - war.startDate.month))
            if monthsFought < 6 {
                factors.append(("Early War Enthusiasm", -15))
            } else if monthsFought >= 36 {
                factors.append(("War Exhaustion", 12))
            }

            // White peace (or status quo) bonus after stalemate
            let onlyStatusQuo = offer.demands.allSatisfy { $0 == .statusQuo }
            if onlyStatusQuo && abs(winnerWSPercent) < 15 && monthsFought >= 6 {
                factors.append((offer.demands.isEmpty ? "White Peace Willingness" : "Status Quo Willingness", 20))
            }

            // Phase 22: their allies. A loser whose side still has more soldiers
            // than the winner's side expects its friends to turn the war.
            let loserSide = war.isAttacker(offer.loser) ? war.attackers : war.defenders
            let winnerSide = war.isAttacker(offer.winner) ? war.attackers : war.defenders
            let alliedMen = loserSide.filter { $0 != offer.loser }.reduce(0) { $0 + world.totalSoldiers(of: $1) }
            let loserSideMen = loserMen + alliedMen
            let winnerSideMen = winnerSide.reduce(0) { $0 + world.totalSoldiers(of: $1) }
            if alliedMen > 0 && loserSideMen > winnerSideMen {
                factors.append(("Allies Still Fighting", -10))
            } else if alliedMen > 0 && winnerSideMen >= loserSideMen * 2 {
                factors.append(("Allies Losing Too", 5))
            }

            // Phase 22: their fears. A much larger enemy is not worth defying.
            let winnerDev = world.totalDevelopment(of: offer.winner)
            let loserDev = max(1, world.totalDevelopment(of: offer.loser))
            if winnerDev >= loserDev * 6 {
                factors.append(("Fear of Your Might", 10))
            } else if winnerDev >= loserDev * 3 {
                factors.append(("Fear of Your Might", 5))
            }

            // Phase 25: Great Power stronger say in peace.
            let gpClout = GreatPowerRules.peaceAcceptBonus(
                winnerRank: world.greatPowers.effectiveRank(offer.winner),
                loserRank: world.greatPowers.effectiveRank(offer.loser)
            )
            if gpClout > 0 {
                factors.append(("Great Power Clout", gpClout))
            }

            // Phase 22: separate peace. Leaving a war you are not leading costs
            // little; a war leader is glad to see one enemy go.
            if case .separate(let leaver) = scope {
                if leaver == offer.loser {
                    factors.append(("Leaving Someone Else's War", 5))
                } else {
                    factors.append(("One Enemy Fewer", 10))
                }
            }
        }

        // Phase 22: a people does not give up its faith lightly.
        if offer.demands.contains(.changeReligion) {
            factors.append(("Faith at Stake", PeaceModel.faithRefusal))
        }

        let totalScore = factors.reduce(0) { $0 + $1.score }
        return PeaceEvaluation(
            willAccept: totalScore >= 0,
            score: totalScore,
            totalCost: totalCost,
            factors: factors
        )
    }

    /// Phase 22 accept meter: how far an offer is from a yes, and the cheapest
    /// way to get there by dropping demands.
    public func peaceAdvice(
        _ offer: PeaceOffer,
        date: GameDate,
        in world: World
    ) -> PeaceAdvice {
        let eval = evaluatePeaceOffer(offer, date: date, in: world)
        if eval.willAccept {
            return PeaceAdvice(evaluation: eval, shortBy: 0, dropDemands: [], refusesAnyTerms: false)
        }
        func accepts(_ keep: [PeaceDemand]) -> Bool {
            let o = PeaceOffer(warID: offer.warID, winner: offer.winner, loser: offer.loser, demands: keep)
            return evaluatePeaceOffer(o, date: date, in: world).willAccept
        }
        let shortBy = eval.score == -999 ? max(1, eval.totalCost - 100) : -eval.score
        guard let war = wars.first(where: { $0.id == offer.warID }) else {
            return PeaceAdvice(evaluation: eval, shortBy: shortBy, dropDemands: [], refusesAnyTerms: true)
        }
        let costs = offer.demands.map { peaceDemandCost($0, loser: offer.loser, war: war, in: world) }
        // One demand to drop: the cheapest that is enough on its own.
        var best: Int?
        for i in offer.demands.indices {
            var keep = offer.demands
            keep.remove(at: i)
            if accepts(keep), best.map({ costs[i] < costs[$0] }) ?? true {
                best = i
            }
        }
        if let i = best {
            return PeaceAdvice(evaluation: eval, shortBy: shortBy, dropDemands: [offer.demands[i]], refusesAnyTerms: false)
        }
        // Otherwise drop the dearest demands first until they say yes.
        var keep = offer.demands
        var dropped: [PeaceDemand] = []
        let order = offer.demands.indices.sorted { costs[$0] != costs[$1] ? costs[$0] > costs[$1] : $0 < $1 }
        for i in order {
            keep.removeAll { $0 == offer.demands[i] }
            dropped.append(offer.demands[i])
            if accepts(keep) {
                return PeaceAdvice(evaluation: eval, shortBy: shortBy, dropDemands: dropped, refusesAnyTerms: false)
            }
        }
        return PeaceAdvice(evaluation: eval, shortBy: shortBy, dropDemands: [], refusesAnyTerms: true)
    }

    /// True if `country` is currently part of a coalition against `target`.
    public func isInCoalition(_ country: CountryID, against target: CountryID) -> Bool {
        coalitions[target]?.contains(country) ?? false
    }

    /// Coalition member countries against `target`, sorted by ID.
    public func coalitionMembers(against target: CountryID) -> [CountryID] {
        (coalitions[target] ?? []).sorted { $0.index < $1.index }
    }
}

// MARK: - Executing Peace Treaties on World

extension World {

    /// Executes a peace offer if accepted (or `forceAccept: true`), applying territorial transfers,
    /// core returns, indemnities, reparations, subjugations, treaty annulments, nation releases,
    /// scaled truces (5–15 yrs), and Aggressive Expansion / Coalition updates.
    ///
    /// Returns the truce length in years on success.
    @discardableResult
    public mutating func executePeaceTreaty(
        _ offer: PeaceOffer,
        date: GameDate,
        forceAccept: Bool = false
    ) -> Result<Int, PeaceTreatyError> {
        guard var war = diplomacy.wars.first(where: { $0.id == offer.warID }) else {
            return .failure(.warNotFound)
        }
        guard war.isParticipant(offer.winner),
              war.isParticipant(offer.loser),
              war.areEnemies(offer.winner, offer.loser) else {
            return .failure(.notBelligerents)
        }

        guard let scope = diplomacy.peaceScope(winner: offer.winner, loser: offer.loser, war: war) else {
            return .failure(.notWarLeader)
        }
        // EU4 rule: an ally leaving a war can only ask the enemy leader for white peace.
        if case .separate(let leaver) = scope, leaver == offer.winner,
           offer.demands.contains(where: { $0 != .statusQuo }) {
            return .failure(.notWarLeader)
        }

        let totalCost = diplomacy.totalPeaceCost(for: offer, war: war, in: self)
        if totalCost > 100 {
            return .failure(.exceedsMaxCost(cost: totalCost))
        }

        if !forceAccept {
            let evaluation = diplomacy.evaluatePeaceOffer(offer, date: date, in: self)
            if !evaluation.willAccept {
                return .failure(.rejected(evaluation: evaluation))
            }
        }

        // Validate demand targets before mutating state
        for demand in offer.demands {
            if let problem = diplomacy.peaceDemandProblem(demand, offer: offer, war: war, in: self) {
                return .failure(.invalidDemand(problem))
            }
        }

        let truceYears = diplomacy.truceDurationYears(forPeaceCost: totalCost)
        let loserProvsBefore = provinces(ownedBy: offer.loser).count
        let loserCapitalRegion = countries.capital[offer.loser.index].map { regionName(of: $0) }
        var aeGenerated = diplomacy.aggressiveExpansionForPeace(offer, war: war, in: self)

        // 1. Apply each peace demand
        for demand in offer.demands {
            switch demand {
            case .cedeProvince(let pid, let recipient):
                transferProvince(pid, to: recipient, from: offer.loser)
                provinces.removeClaim(by: recipient, on: pid)

            case .returnCore(let pid, let recipient):
                transferProvince(pid, to: recipient, from: offer.loser)
                provinces.cores[pid.index].insert(recipient)
                provinces.removeClaim(by: recipient, on: pid)

            case .ducatIndemnity(let amount):
                let transfer = max(0.0, amount)
                countries.treasury[offer.loser.index] -= transfer
                countries.treasury[offer.winner.index] += transfer

            case .warReparations:
                let expiry = GameDate(year: date.year + 10, month: date.month, day: date.day)
                diplomacy.warReparations.removeAll { $0.payer == offer.loser && $0.receiver == offer.winner }
                diplomacy.warReparations.append(WarReparation(payer: offer.loser, receiver: offer.winner, until: expiry))

            case .makeVassal:
                countries.overlord[offer.loser.index] = offer.winner
                countries.subjectType[offer.loser.index] = .vassal
                diplomacy.setOpinion(of: offer.winner, by: offer.loser, value: max(-25, diplomacy.opinion(of: offer.winner, by: offer.loser)))

            case .makeTributary:
                countries.overlord[offer.loser.index] = offer.winner
                countries.subjectType[offer.loser.index] = .tributary
                MandateSystem.handleTributaryPeace(&self, winner: offer.winner, loser: offer.loser, date: date)

            case .annulTreaty(let other):
                diplomacy.removeTreaty(.alliance, between: offer.loser, and: other)
                diplomacy.removeTreaty(.guarantee, between: offer.loser, and: other)
                diplomacy.removeTreaty(.guarantee, between: other, and: offer.loser)
                diplomacy.removeTreaty(.nonAggression, between: offer.loser, and: other)
                diplomacy.removeTreaty(.militaryAccess, between: offer.loser, and: other)
                diplomacy.removeTreaty(.militaryAccess, between: other, and: offer.loser)
                diplomacy.modifyOpinion(of: other, by: offer.loser, delta: -25)

            case .releaseNation(let country):
                let targetProvs = provinces(ownedBy: offer.loser).filter { provinces.cores[$0.index].contains(country) }
                for pid in targetProvs {
                    transferProvince(pid, to: country, from: offer.loser)
                }
                countries.overlord[country.index] = nil
                countries.subjectType[country.index] = nil
                if countries.capital[country.index] == nil {
                    countries.capital[country.index] = targetProvs.max(by: { provinces.development[$0.index] < provinces.development[$1.index] })
                }
                diplomacy.setOpinion(of: offer.winner, by: country, value: 100)
                diplomacy.setTrust(of: offer.winner, by: country, value: 70)

            case .changeReligion:
                countries.religion[offer.loser.index] = countries.religion[offer.winner.index]
                if offer.loser.index < government.count {
                    GovernmentSystem.refreshEffects(&self, offer.loser)
                }

            case .humiliate:
                let l = offer.loser.index, w = offer.winner.index
                countries.prestige[l] = max(-100, countries.prestige[l] - PeaceModel.humiliatePrestige)
                countries.prestige[w] = min(100, countries.prestige[w] + PeaceModel.humiliatePrestige)
                if l < government.count {
                    GovernmentSystem.changeStability(&self, offer.loser, by: PeaceModel.humiliateStability)
                }
                diplomacy.modifyOpinion(of: offer.winner, by: offer.loser, delta: PeaceModel.humiliateOpinion)

            case .statusQuo:
                for t in diplomacy.statusQuoTransfers(between: offer.winner, and: offer.loser, war: war, in: self) {
                    let from = t.to == offer.winner ? offer.loser : offer.winner
                    guard provinces.owner[t.province.index] == from else { continue }
                    transferProvince(t.province, to: t.to, from: from)
                    provinces.removeClaim(by: t.to, on: t.province)
                }
            }
        }

        // Check if loser was fully annexed (0 provinces left)
        let loserWasHREMember = RulingEngine.isActive(self, HRESystem.key)
            && RulingEngine.isMember(self, HRESystem.key, offer.loser)
        let loserWasFreeCity = loserWasHREMember
            && RulingEngine.hasRole(self, HRESystem.key, offer.loser, "free_city")
        let loserFullyAnnexed = provinces(ownedBy: offer.loser).isEmpty
        if loserFullyAnnexed {
            cleanupAnnexedCountry(offer.loser)
        }

        // Japanese Shogunate: if Kyoto changed hands in this peace treaty, transfer the Shogunate immediately.
        ShogunateSystem.handleKyotoCaptureInPeace(&self, date: date)

        // Mandate of Heaven: if Beijing changed hands in this peace treaty, transfer the Mandate immediately.
        MandateSystem.handleBeijingCaptureInPeace(&self, date: date)

        // HRE Imperial shield: taking HRE territory carries +50% Aggressive Expansion,
        // and annexing an Imperial estate angers all fellow members.
        if loserWasHREMember && aeGenerated > 0 {
            aeGenerated *= 1.5
        }
        if loserWasHREMember && loserFullyAnnexed {
            let opinionDrop = loserWasFreeCity ? -40 : -25
            for m in RulingEngine.members(self, HRESystem.key) where m != offer.winner && m != offer.loser {
                diplomacy.modifyOpinion(of: offer.winner, by: m, delta: opinionDrop)
            }
            if RulingEngine.isMember(self, HRESystem.key, offer.winner) {
                RulingEngine.addCountryValue(&self, HRESystem.key, "favour", offer.winner, -20)
            }
        } else if !loserWasHREMember && loserProvsBefore <= 4 && aeGenerated > 0 {
            // Phase 20.5: lighter non-HRE small-state protection — swallowing small
            // neighbours raises extra AE and angers nearby realms into coalitions.
            aeGenerated *= 1.35
            if loserFullyAnnexed {
                aeGenerated += 18.0
                let winnerRegion = countries.capital[offer.winner.index].map { regionName(of: $0) }
                for other in countries.ids where other != offer.winner && other != offer.loser {
                    guard countries.capital[other.index] != nil else { continue }
                    let otherRegion = countries.capital[other.index].map { regionName(of: $0) }
                    if areNeighbors(offer.winner, other)
                        || (winnerRegion != nil && otherRegion == winnerRegion)
                        || (loserCapitalRegion != nil && otherRegion == loserCapitalRegion) {
                        diplomacy.modifyOpinion(of: offer.winner, by: other, delta: -20)
                    }
                }
            }
        }

        // 2. Apply Aggressive Expansion and update coalitions immediately
        if aeGenerated > 0 {
            diplomacy.generateAggressiveExpansion(by: offer.winner, amount: aeGenerated, world: self)
            DiplomacySystem.updateCoalitions(&self)
        }

        // 3. Truce & War cleanup
        let truceExpiry = GameDate(year: date.year + truceYears, month: date.month, day: date.day)
        if case .wholeWar = scope {
            // Establish truces across all belligerents
            for a in war.attackers {
                for d in war.defenders where a != d {
                    diplomacy.removeTreaty(.truce, between: a, and: d)
                    diplomacy.addTreaty(Treaty(first: a, second: d, type: .truce, expiry: truceExpiry, note: "Peace of \(war.name)"))
                }
            }
            // Clear occupations belonging to this war
            for p in 0..<provinces.count {
                if let occ = provinces.occupiedBy[p], let owner = provinces.owner[p] {
                    if war.areEnemies(occ, owner) {
                        provinces.occupiedBy[p] = nil
                        provinces.occupationTarget[p] = nil
                        provinces.occupationProgressDays[p] = 0
                    }
                }
            }
            diplomacy.endWar(id: war.id)
            HistorySystem.recordEvent(
                &self,
                date: date,
                kind: .warEnded,
                primary: war.primaryAttacker,
                secondary: war.primaryDefender
            )
        } else if case .separate(let leaver) = scope {
            // Separate peace (Phase 22, EU4 rule): the signatory who is not a war
            // leader leaves the war, with a scaled truce against the other side.
            let opposingSide = war.isAttacker(leaver) ? war.defenders : war.attackers
            for opp in opposingSide where opp != leaver {
                diplomacy.removeTreaty(.truce, between: opp, and: leaver)
                diplomacy.addTreaty(Treaty(first: opp, second: leaver, type: .truce, expiry: truceExpiry, note: "Separate peace in \(war.name)"))
            }
            // Clear occupations by the leaver, and of the leaver's land
            for p in 0..<provinces.count {
                if provinces.occupiedBy[p] == leaver || (provinces.owner[p] == leaver && provinces.occupiedBy[p] != nil) {
                    provinces.occupiedBy[p] = nil
                    provinces.occupationTarget[p] = nil
                    provinces.occupationProgressDays[p] = 0
                }
            }
            war.attackers.removeAll { $0 == leaver }
            war.defenders.removeAll { $0 == leaver }
            if war.attackers.isEmpty || war.defenders.isEmpty {
                diplomacy.endWar(id: war.id)
                HistorySystem.recordEvent(
                    &self,
                    date: date,
                    kind: .warEnded,
                    primary: offer.winner,
                    secondary: offer.loser
                )
            } else {
                diplomacy.updateWar(war)
            }
        }

        // Refresh coalition membership (truces remove coalition members)
        DiplomacySystem.updateCoalitions(&self)

        // Record in court chronicles
        let winName = countries.name[offer.winner.index]
        let loseName = countries.name[offer.loser.index]
        let summary = "Peace signed ending hostilities between \(winName) and \(loseName) (\(totalCost)% terms; \(truceYears)-year truce)."
        people.record(date, offer.winner, summary)
        people.record(date, offer.loser, summary)
        HistorySystem.recordEvent(
            &self,
            date: date,
            kind: .peaceTreaty,
            primary: offer.winner,
            secondary: offer.loser,
            valueA: totalCost,
            valueB: truceYears
        )

        return .success(truceYears)
    }

    mutating func transferProvince(_ pid: ProvinceID, to recipient: CountryID, from previousOwner: CountryID) {
        provinces.owner[pid.index] = recipient
        provinces.occupiedBy[pid.index] = nil
        provinces.occupationTarget[pid.index] = nil
        provinces.occupationProgressDays[pid.index] = 0
        provinces.holder[pid.index] = nil

        if countries.capital[previousOwner.index] == pid {
            let remaining = provinces(ownedBy: previousOwner)
            countries.capital[previousOwner.index] = remaining.max(by: {
                provinces.development[$0.index] < provinces.development[$1.index]
            })
        }
    }

    mutating func cleanupAnnexedCountry(_ country: CountryID) {
        countries.capital[country.index] = nil
        countries.overlord[country.index] = nil
        countries.subjectType[country.index] = nil
        for aid in military.armies(of: country, includeRebels: true) {
            military.armies.remove(aid)
        }
        diplomacy.treaties.removeAll { $0.first == country || $0.second == country }
        diplomacy.warReparations.removeAll { $0.payer == country || $0.receiver == country }
        diplomacy.coalitions.removeValue(forKey: country)
        for key in diplomacy.coalitions.keys {
            diplomacy.coalitions[key]?.remove(country)
        }
        // A realm with no land has no rebels (Phase 12): clear its factions
        // now, not at the next monthly tick, since peace can come any day.
        unrest.factions.removeAll { $0.country == country }
    }
}
