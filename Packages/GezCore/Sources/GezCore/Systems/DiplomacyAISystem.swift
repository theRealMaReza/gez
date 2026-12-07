import Foundation

/// AI diplomacy and wartime decision-making for non-human countries.
/// Handles war peace settlements, alliance/pact management, opportunistic CB
/// war declarations, call-to-arms mobilization, and weekly wartime army orders.
public enum DiplomacyAISystem {

    // MARK: - Monthly Diplomacy AI

    /// Runs monthly diplomatic decisions (peace treaties, alliances, war declarations)
    /// for AI-controlled countries.
    public static func runMonthly(
        _ world: inout World,
        date: GameDate,
        random: inout GameRandom
    ) {
        let n = world.countries.count
        guard n > 0 else { return }

        // Prune stale pending offers whose wars ended
        let activeWarIDs = Set(world.diplomacy.wars.map(\.id))
        world.diplomacy.pendingPeaceOffers.removeAll { !activeWarIDs.contains($0.warID) }

        // Precompute fast per-country lookups in O(provinces + armies)
        var ownedProvinces = Array(repeating: [ProvinceID](), count: n)
        for p in 0..<world.provinces.count {
            if let owner = world.provinces.owner[p], owner.index < n {
                ownedProvinces[owner.index].append(ProvinceID(p))
            }
        }

        var landNeighbors = Array(repeating: Set<CountryID>(), count: n)
        for p in 0..<world.provinces.count {
            guard let ownerA = world.provinces.owner[p], ownerA.index < n else { continue }
            for nb in world.provinces.neighbors[p] {
                if let ownerB = world.provinces.owner[nb.index], ownerB != ownerA, ownerB.index < n {
                    landNeighbors[ownerA.index].insert(ownerB)
                }
            }
        }

        var soldiersByCountry = Array(repeating: 0, count: n)
        for idx in 0..<world.military.armies.count {
            guard world.military.armies.alive[idx], !world.military.armies.isRebel[idx] else { continue }
            let c = world.military.armies.owner[idx]
            if c.index < n {
                soldiersByCountry[c.index] += world.military.armies.totalMen(of: ArmyID(Int32(idx)))
            }
        }

        // 1. Evaluate ongoing wars for AI peace treaties or stalemate white peace
        let ownersBeforePeace = world.provinces.owner
        resolveActiveWarsAI(&world, ownedProvinces: ownedProvinces, date: date)

        // Peace deals above may move provinces. War reasons must see today's
        // map (as `availableCasusBelli` did), so recount owners and borders if
        // anything changed. Alliances are read live, because the loop below
        // makes and breaks them.
        var cbOwned = ownedProvinces
        var cbNeighbors = landNeighbors
        if world.provinces.owner != ownersBeforePeace {
            cbOwned = Array(repeating: [ProvinceID](), count: n)
            for p in 0..<world.provinces.count {
                if let owner = world.provinces.owner[p], owner.index < n {
                    cbOwned[owner.index].append(ProvinceID(p))
                }
            }
            cbNeighbors = Array(repeating: Set<CountryID>(), count: n)
            for p in 0..<world.provinces.count {
                guard let ownerA = world.provinces.owner[p], ownerA.index < n else { continue }
                for nb in world.provinces.neighbors[p] {
                    if let ownerB = world.provinces.owner[nb.index], ownerB != ownerA, ownerB.index < n {
                        cbNeighbors[ownerA.index].insert(ownerB)
                    }
                }
            }
        }
        let devByCountry = cbOwned.map { provs in
            provs.reduce(0) { $0 + world.provinces.development[$1.index] }
        }

        // Refresh Historical / Free AI goals once per month using live map & strengths
        AIGoalSystem.updateGoals(
            &world,
            date: date,
            ownedProvinces: cbOwned,
            landNeighbors: cbNeighbors,
            soldiersByCountry: soldiersByCountry
        )

        // 2. Peacetime treaties (every country) & war declarations (staggered half per month for speed)
        let loanCounts = computeLoanCounts(world, countryCount: n)
        var fabricatedClaimCounts = Array(repeating: 0, count: n)
        let expiryCount = min(world.provinces.claims.count, world.provinces.claimExpiry.count)
        for p in 0..<expiryCount where !world.provinces.claimExpiry[p].isEmpty {
            for (claimer, _) in world.provinces.claimExpiry[p] where claimer.index < n {
                fabricatedClaimCounts[claimer.index] += 1
            }
        }
        let sengokuOpen = ShogunateSystem.internalWarsAllowed(in: world)
        for c in world.countries.ids {
            guard !world.humanCountries.contains(c),
                  !ownedProvinces[c.index].isEmpty else { continue }

            let isSubject = world.countries.overlord[c.index] != nil
            let isSengokuShugo = isSubject && sengokuOpen && ShogunateSystem.isShugo(world, c)
            let isMandateTributary = isSubject
                && world.countries.subjectType[c.index] == .tributary
                && MandateSystem.isTributary(world, c)
            guard !isSubject || isSengokuShugo || isMandateTributary else { continue }

            if !isSubject {
                manageAlliancesAndPacts(
                    &world,
                    country: c,
                    landNeighbors: landNeighbors[c.index],
                    allNeighbors: landNeighbors,
                    ownedProvinces: ownedProvinces,
                    date: date,
                    random: &random
                )
                if (c.index + date.month) % 3 == 0 {
                    evaluateGiftsAI(
                        &world,
                        country: c,
                        landNeighbors: cbNeighbors[c.index],
                        ownedProvinces: cbOwned,
                        date: date
                    )
                    manageDiplomatsAI(
                        &world,
                        country: c,
                        ownedProvinces: cbOwned,
                        landNeighbors: cbNeighbors[c.index],
                        devByCountry: devByCountry,
                        soldiersByCountry: soldiersByCountry,
                        fabricatedClaimCount: fabricatedClaimCounts[c.index],
                        date: date
                    )
                }
            }

            guard (c.index + date.month) % 2 == 0 else { continue }

            if isMandateTributary {
                // Keep Mandate tributary war decisions on the ruling RNG stream so they do not
                // perturb the main diplomatic RNG sequence of unrelated realms.
                var rulingRng = GameRandom(seed: world.rulings.rngState)
                considerWarDeclaration(
                    &world,
                    attacker: c,
                    landNeighbors: landNeighbors[c.index],
                    ownedProvinces: ownedProvinces,
                    cbOwned: cbOwned,
                    cbNeighbors: cbNeighbors[c.index],
                    devByCountry: devByCountry,
                    soldiersByCountry: soldiersByCountry,
                    loanCount: loanCounts[c.index],
                    date: date,
                    random: &rulingRng
                )
                world.rulings.rngState = rulingRng.rawState
                continue
            }

            considerWarDeclaration(
                &world,
                attacker: c,
                landNeighbors: landNeighbors[c.index],
                ownedProvinces: ownedProvinces,
                cbOwned: cbOwned,
                cbNeighbors: cbNeighbors[c.index],
                devByCountry: devByCountry,
                soldiersByCountry: soldiersByCountry,
                loanCount: loanCounts[c.index],
                date: date,
                random: &random
            )
        }
    }

    // MARK: - Weekly Wartime Military AI

    /// Issues wartime movement & consolidation orders for idle AI armies.
    /// Called weekly so AI stacks keep marching cleanly between battles/occupations.
    public static func runWeeklyMilitary(_ world: inout World, date: GameDate) {
        let warSnapshot = world.diplomacy.wars
        guard !warSnapshot.isEmpty else { return }

        // Land masses: targets on another land mass cannot be reached by
        // marching, and a failed route search explores the whole map.
        let landMass = ArmySystem.landComponents(world)

        // Track enemy armies by province for quick tactical interception
        var armiesByProvince: [Int: [ArmyID]] = [:]
        var activeWarringCountries: Set<CountryID> = []
        for w in warSnapshot {
            for a in w.attackers { activeWarringCountries.insert(a) }
            for d in w.defenders { activeWarringCountries.insert(d) }
        }

        for idx in 0..<world.military.armies.count {
            guard world.military.armies.alive[idx], !world.military.armies.isRebel[idx] else { continue }
            let aid = ArmyID(Int32(idx))
            let pIdx = world.military.armies.province[idx].index
            armiesByProvince[pIdx, default: []].append(aid)
        }

        // First consolidate idle co-located AI armies at war
        for c in activeWarringCountries.sorted(by: { $0.index < $1.index }) {
            guard !world.humanCountries.contains(c) else { continue }
            // Ensure levies are raised if at war and under-strength
            let cArmies = world.military.armies(of: c)
            let totalMen = cArmies.reduce(0) { $0 + world.military.armies.totalMen(of: $1) }
            if totalMen == 0 && date >= GameDate(year: 1453, month: 6, day: 1) {
                _ = ArmySystem.raiseAllLevies(&world, c)
            }

            // Merge idle non-retreating stacks in the same province
            var byProv: [Int: [ArmyID]] = [:]
            for aid in world.military.armies(of: c) {
                let i = Int(aid.rawValue)
                guard !world.military.armies.isRebel[i],
                      !world.military.armies.isRetreating[i],
                      !world.military.isInBattle(aid),
                      world.military.armies.path[i].isEmpty else { continue }
                byProv[world.military.armies.province[i].index, default: []].append(aid)
            }
            for prov in byProv.keys.sorted() {
                if let list = byProv[prov], list.count > 1 {
                    _ = ArmySystem.mergeArmiesInProvince(&world, into: list[0])
                }
            }
        }

        // Gather war goals & unoccupied enemy targets per warring country
        for c in activeWarringCountries.sorted(by: { $0.index < $1.index }) {
            guard !world.humanCountries.contains(c) else { continue }
            let wars = world.diplomacy.activeWars(for: c)
            guard !wars.isEmpty else { continue }

            var enemies: Set<CountryID> = []
            var priorityTargets: [ProvinceID] = []
            let defendGoals = Set(AIGoalSystem.activeDefendProvinces(for: c, date: date, in: world))
            for w in wars {
                let myEnemies = w.isAttacker(c) ? w.defenders : w.attackers
                for e in myEnemies { enemies.insert(e) }
                if case .conquerProvince(let goalProv) = w.warGoal {
                    if let gOwner = world.provinces.owner[goalProv.index],
                       myEnemies.contains(gOwner),
                       world.provinces.occupiedBy[goalProv.index] == nil {
                        priorityTargets.append(goalProv)
                    }
                }
            }
            guard !enemies.isEmpty else { continue }

            // Historical defend_province targets under threat or occupation get top relief priority
            for defProv in defendGoals.sorted(by: { $0.index < $1.index }) where world.provinces.owner[defProv.index] == c {
                let isOccupied = world.provinces.occupiedBy[defProv.index].map { enemies.contains($0) } ?? false
                let enemyNear = world.provinces.neighbors[defProv.index].contains { nb in
                    (armiesByProvince[nb.index] ?? []).contains { aid in
                        let ai = Int(aid.rawValue)
                        return world.military.armies.alive[ai] && enemies.contains(world.military.armies.owner[ai])
                    }
                }
                if isOccupied || enemyNear {
                    priorityTargets.insert(defProv, at: 0)
                }
            }

            let idleArmies = world.military.armies(of: c).filter { aid in
                let i = Int(aid.rawValue)
                return !world.military.armies.isRebel[i]
                    && !world.military.armies.isRetreating[i]
                    && !world.military.isInBattle(aid)
                    && world.military.armies.path[i].isEmpty
            }
            guard !idleArmies.isEmpty else { continue }

            // Collect unoccupied enemy provinces & occupied friendly provinces to liberate
            var enemyProvs: [ProvinceID] = []
            var liberateProvs: [ProvinceID] = []
            for p in 0..<world.provinces.count {
                let pid = ProvinceID(p)
                guard let owner = world.provinces.owner[p] else { continue }
                if enemies.contains(owner) {
                    if let occ = world.provinces.occupiedBy[p] {
                        if enemies.contains(occ) { enemyProvs.append(pid) }
                    } else {
                        enemyProvs.append(pid)
                    }
                } else if owner == c, let occ = world.provinces.occupiedBy[p], enemies.contains(occ) {
                    liberateProvs.append(pid)
                }
            }

            let armyTable = world.military.armies
            var unreachableStarts = Set<ProvinceID>()
            for aid in idleArmies {
                let i = Int(aid.rawValue)
                let curProv = armyTable.province[i]
                let myMen = armyTable.totalMen(of: aid)
                guard myMen > 0 else { continue }

                // Skip moving if we are already actively occupying enemy land or liberating our occupied land
                let curOcc = world.provinces.occupiedBy[curProv.index]
                if let pOwner = world.provinces.owner[curProv.index] {
                    if enemies.contains(pOwner) && (curOcc.map { enemies.contains($0) } ?? true) {
                        continue
                    }
                    if pOwner == c, let occ = curOcc, enemies.contains(occ) {
                        continue
                    }
                }

                // 1. Check adjacent provinces for favorable enemy army engagement or undefended enemy land
                let neighbors = world.provinces.neighbors[curProv.index].sorted(by: { $0.index < $1.index })
                var engaged = false
                for nb in neighbors {
                    let nbArmies: [ArmyID] = armiesByProvince[nb.index] ?? []
                    var enemyMenInNb = 0
                    for otherID in nbArmies {
                        let oi = Int(otherID.rawValue)
                        if armyTable.alive[oi] && enemies.contains(armyTable.owner[oi]) {
                            enemyMenInNb += armyTable.totalMen(of: otherID)
                        }
                    }
                    if enemyMenInNb > 0 && Double(myMen) >= Double(enemyMenInNb) * 1.15 {
                        if ArmySystem.orderMove(&world, army: aid, to: nb) {
                            engaged = true
                            break
                        }
                    }
                }
                if engaged { continue }

                // 2. Adjacent undefended enemy province or occupied home province
                let adjTarget = neighbors.first { nb in
                    let nbArmies: [ArmyID] = armiesByProvince[nb.index] ?? []
                    let hasEnemyHere = nbArmies.contains { otherID in
                        let oi = Int(otherID.rawValue)
                        return armyTable.alive[oi] && enemies.contains(armyTable.owner[oi])
                    }
                    guard !hasEnemyHere else { return false }
                    if let owner = world.provinces.owner[nb.index] {
                        if enemies.contains(owner) && world.provinces.occupiedBy[nb.index] == nil {
                            return true
                        }
                        if owner == c, let occ = world.provinces.occupiedBy[nb.index], enemies.contains(occ) {
                            return true
                        }
                    }
                    return false
                }
                if let adjTarget = adjTarget {
                    if ArmySystem.orderMove(&world, army: aid, to: adjTarget) {
                        continue
                    }
                }

                // 3. Nearest priority war goal -> nearest unoccupied enemy prov -> nearest liberate prov
                let myLand = landMass[curProv.index]
                let reachablePools: [[ProvinceID]] = [priorityTargets, enemyProvs, liberateProvs].map { pool in
                    pool.filter { landMass[$0.index] == myLand }
                }
                if !ArmySystem.orderMoveToBestPool(
                    &world,
                    army: aid,
                    pools: reachablePools,
                    unreachableCache: &unreachableStarts
                ) {
                    let overseas = (priorityTargets + enemyProvs + liberateProvs).filter { landMass[$0.index] != myLand }
                    _ = NavySystem.arrangeAITransport(
                        &world,
                        country: c,
                        army: aid,
                        overseasTargets: overseas,
                        armyLandMass: myLand,
                        landMass: landMass
                    )
                }
            }
        }
    }

    // MARK: - Peace Treaty AI

    /// Months after which an AI war is settled on current terms (Phase 20.5).
    public static let exhaustedWarMonths = 96

    /// Phase 22: the computer sends a new offer to a player at most once every
    /// this many months of a war (owner's pick).
    public static let offerToPlayerEveryMonths = 6
    /// Phase 22: a war with a player counts as stalled after this many months
    /// with the war score under `stalledWarScore` either way.
    public static let stalledWarMonths = 24
    public static let stalledWarScore = 15
    /// Phase 22: a computer losing to a player by at least this much war score
    /// offers terms on its own, worth this share of the player's war score.
    public static let concedeFromWarScore = 10
    public static let concedeShare = 2.0 / 3.0

    private static func resolveActiveWarsAI(
        _ world: inout World,
        ownedProvinces: [[ProvinceID]],
        date: GameDate
    ) {
        let wars = world.diplomacy.wars
        for war in wars {
            let wsPercent = Int((war.warScore * 100.0).rounded())
            let winner: CountryID = wsPercent >= 0 ? war.primaryAttacker : war.primaryDefender
            let loser: CountryID = wsPercent >= 0 ? war.primaryDefender : war.primaryAttacker
            let absWS = abs(wsPercent)

            let winnerHuman = world.humanCountries.contains(winner)
            let loserHuman = world.humanCountries.contains(loser)

            let effectiveStart = max(war.startDate, Scenario1453.startDate)
            let monthsFought = max(0, (date.year - effectiveStart.year) * 12 + (date.month - effectiveStart.month))
            let loserProvs = ownedProvinces[loser.index]
            let fullyOccupied = !loserProvs.isEmpty && loserProvs.allSatisfy { pid in
                world.provinces.occupiedBy[pid.index].map { war.areEnemies($0, loser) } ?? false
            }
            let offerMonth = monthsFought > 0 && monthsFought % offerToPlayerEveryMonths == 0
            let stalled = monthsFought >= stalledWarMonths && absWS < stalledWarScore && !fullyOccupied

            // Phase 22: players who are allies, not leaders, in a stalled war get
            // an offer to leave it with a white peace from the enemy leader.
            if offerMonth && stalled {
                offerExitToPlayerAllies(&world, war: war)
            }
            // Phase 22: computer leaders make a separate peace with enemy allies
            // that are fully occupied or have lost all their land.
            if !winnerHuman && !loserHuman {
                separatePeaceWithBeatenAllies(&world, warID: war.id, ownedProvinces: ownedProvinces, date: date)
                guard world.diplomacy.wars.contains(where: { $0.id == war.id }) else { continue }
            }

            if winnerHuman && loserHuman { continue }
            if winnerHuman {
                // Phase 22: the computer is behind. A stalled war gets white peace
                // or status quo; a clear loss gets terms worth two thirds of the
                // player's war score (owner's picks), every six months.
                guard offerMonth else { continue }
                if stalled {
                    queueStalledOffer(&world, war: war, computer: loser, player: winner)
                } else if absWS >= concedeFromWarScore {
                    let budget = Int((Double(fullyOccupied ? 100 : absWS) * concedeShare).rounded(.down))
                    let demands = concessions(world, war: war, giver: loser, taker: winner,
                                              givers: loserProvs, budget: budget)
                    queueForPlayer(&world, PeaceOffer(warID: war.id, winner: winner, loser: loser, demands: demands),
                                   player: winner)
                }
                continue
            }

            // A main side that no longer holds land cannot fight on: end the
            // war as it stands (Phase 20.5: such wars used to last forever).
            if !loserHuman && (loserProvs.isEmpty || ownedProvinces[winner.index].isEmpty) {
                let wp = PeaceOffer(warID: war.id, winner: winner, loser: loser, demands: [])
                _ = world.executePeaceTreaty(wp, date: date, forceAccept: true)
                continue
            }

            if loserHuman && stalled {
                // Phase 22: a stalled war with a player: white peace or status
                // quo, every six months, instead of demands.
                if offerMonth {
                    queueStalledOffer(&world, war: war, computer: winner, player: loser)
                }
                continue
            }

            let isStalemate = monthsFought >= 48 && absWS < 15 && !fullyOccupied
            // After two years any clear lead is enough to ask for terms; before,
            // wars stuck between 15% and 34% had no way to end (Phase 20.5).
            let wantsPeace = fullyOccupied || absWS >= 35 || isStalemate
                || (monthsFought >= 24 && absWS >= 10)
            // After eight years both sides are exhausted and settle on the
            // terms the war score allows.
            let exhausted = monthsFought >= DiplomacyAISystem.exhaustedWarMonths
            guard wantsPeace || exhausted else { continue }

            let demands: [PeaceDemand] = isStalemate ? [] : sizedDemands(
                world, war: war, winner: winner, loser: loser, loserProvs: loserProvs,
                budget: fullyOccupied ? 100 : absWS, fullyOccupied: fullyOccupied, date: date)

            let offer = PeaceOffer(warID: war.id, winner: winner, loser: loser, demands: demands)
            if loserHuman {
                // Queue for human player response (replace any prior offer for same war)
                queueForPlayer(&world, offer, player: loser)
            } else {
                let eval = world.diplomacy.evaluatePeaceOffer(offer, date: date, in: world)
                var ended = false
                if eval.willAccept {
                    if case .success = world.executePeaceTreaty(offer, date: date) { ended = true }
                } else if isStalemate || exhausted {
                    let whitePeace = PeaceOffer(warID: war.id, winner: winner, loser: loser, demands: [])
                    let wpEval = world.diplomacy.evaluatePeaceOffer(whitePeace, date: date, in: world)
                    if wpEval.willAccept {
                        if case .success = world.executePeaceTreaty(whitePeace, date: date) { ended = true }
                    }
                }
                if !ended && exhausted {
                    // Forced settlement: the demands were sized to the war
                    // score, so the loser gives what the war has won.
                    if case .success = world.executePeaceTreaty(offer, date: date, forceAccept: true) {
                    } else {
                        let whitePeace = PeaceOffer(warID: war.id, winner: winner, loser: loser, demands: [])
                        _ = world.executePeaceTreaty(whitePeace, date: date, forceAccept: true)
                    }
                }
            }
        }
    }

    /// The computer winner's demands, sized to `budget` war score: a subject if
    /// that is its aim, occupied land (goals, cores and claims first), then
    /// reparations and gold.
    static func sizedDemands(
        _ world: World,
        war: War,
        winner: CountryID,
        loser: CountryID,
        loserProvs: [ProvinceID],
        budget: Int,
        fullyOccupied: Bool,
        date: GameDate
    ) -> [PeaceDemand] {
        var demands: [PeaceDemand] = []
        var remainingWS = budget
        let winnerIsHistorical = !AIGoalSystem.isFreeMode(for: winner, in: world)
        let winnerGoalProvs = winnerIsHistorical
            ? Set(AIGoalSystem.activeConquerProvinces(for: winner, date: date, in: world))
            : []
        let winnerVassalGoal = winnerIsHistorical
            && AIGoalSystem.activeVassalizeTargets(for: winner, date: date, in: world).contains(loser)

        if (war.casusBelli == .subjugation || winnerVassalGoal)
            && world.countries.overlord[loser.index] == nil {
            let vasCost = world.diplomacy.peaceDemandCost(.makeVassal, loser: loser, war: war, in: world)
            if vasCost <= remainingWS {
                demands.append(.makeVassal)
                remainingWS -= vasCost
            }
        }

        // 1. Candidate provinces owned by loser that are occupied by winner's coalition (or all loser provs if total occupation)
        var candidateProvs: [ProvinceID] = []
        if case .conquerProvince(let goalProv) = war.warGoal,
           world.provinces.owner[goalProv.index] == loser {
            candidateProvs.append(goalProv)
        }
        let otherOccupied = loserProvs
            .filter { pid in
                !candidateProvs.contains(pid) &&
                (fullyOccupied || (world.provinces.occupiedBy[pid.index].map { war.areEnemies($0, loser) } ?? false))
            }
            .sorted { a, b in
                let aGoal = winnerGoalProvs.contains(a)
                let bGoal = winnerGoalProvs.contains(b)
                if aGoal != bGoal { return aGoal }
                let aClaim = world.provinces.cores[a.index].contains(winner) || world.provinces.claims[a.index].contains(winner)
                let bClaim = world.provinces.cores[b.index].contains(winner) || world.provinces.claims[b.index].contains(winner)
                if aClaim != bClaim { return aClaim }
                return world.provinces.development[a.index] < world.provinces.development[b.index]
            }
        candidateProvs.append(contentsOf: otherOccupied)

        var tentativeAE = 0.0
        for pid in candidateProvs {
            let demand = PeaceDemand.cedeProvince(province: pid, to: winner)
            let cost = world.diplomacy.peaceDemandCost(demand, loser: loser, war: war, in: world)
            let testOffer = PeaceOffer(warID: war.id, winner: winner, loser: loser, demands: [demand])
            let ae = world.diplomacy.aggressiveExpansionForPeace(testOffer, war: war, in: world)
            if cost <= remainingWS && (demands.isEmpty || tentativeAE + ae <= 48.0) {
                demands.append(demand)
                remainingWS -= cost
                tentativeAE += ae
            }
            if demands.count >= 4 { break }
        }

        // 2. War reparations if spare war score
        if remainingWS >= 10 {
            demands.append(.warReparations)
            remainingWS -= 10
        }
        // 3. Ducat indemnity if treasury available
        let availDucats = max(0.0, min(200.0, world.countries.treasury[loser.index] * 0.5))
        if remainingWS >= 5 && availDucats >= 25.0 {
            let rounded = (availDucats / 25.0).rounded(.down) * 25.0
            let indCost = world.diplomacy.peaceDemandCost(.ducatIndemnity(amount: rounded), loser: loser, war: war, in: world)
            if indCost <= remainingWS {
                demands.append(.ducatIndemnity(amount: rounded))
            }
        }
        return demands
    }

    /// Phase 22: what a beaten computer offers a player on its own: land the
    /// player's side occupies (the player's cores and claims first, then the
    /// smallest), then gold, worth at most `budget` war score.
    static func concessions(
        _ world: World,
        war: War,
        giver: CountryID,
        taker: CountryID,
        givers: [ProvinceID],
        budget: Int
    ) -> [PeaceDemand] {
        var demands: [PeaceDemand] = []
        var left = budget
        let occupied = givers
            .filter { world.provinces.occupiedBy[$0.index].map { war.areEnemies($0, giver) } ?? false }
            .sorted { a, b in
                let aMine = world.provinces.cores[a.index].contains(taker) || world.provinces.claims[a.index].contains(taker)
                let bMine = world.provinces.cores[b.index].contains(taker) || world.provinces.claims[b.index].contains(taker)
                if aMine != bMine { return aMine }
                let da = world.provinces.development[a.index], db = world.provinces.development[b.index]
                return da != db ? da < db : a.index < b.index
            }
        for pid in occupied {
            let d = PeaceDemand.cedeProvince(province: pid, to: taker)
            let c = world.diplomacy.peaceDemandCost(d, loser: giver, war: war, in: world)
            if c <= left {
                demands.append(d)
                left -= c
            }
            if demands.count >= 4 { break }
        }
        // Gold: 10 ducats per point of war score (5–25%), no more than half the treasury.
        let affordable = max(0.0, world.countries.treasury[giver.index] * 0.5)
        let ducats = (min(Double(min(left, 25)) * 10.0, affordable) / 25.0).rounded(.down) * 25.0
        if left >= 5 && ducats >= 50 {
            let d = PeaceDemand.ducatIndemnity(amount: ducats)
            if world.diplomacy.peaceDemandCost(d, loser: giver, war: war, in: world) <= left {
                demands.append(d)
            }
        }
        return demands
    }

    /// Phase 22: in a stalled war the computer offers a player status quo when
    /// that leaves the computer better off than white peace, otherwise white peace.
    private static func queueStalledOffer(_ world: inout World, war: War, computer: CountryID, player: CountryID) {
        let gain = world.diplomacy.statusQuoCost(winner: computer, loser: player, war: war, in: world)
        let offer = gain > 0
            ? PeaceOffer(warID: war.id, winner: computer, loser: player, demands: [.statusQuo])
            : PeaceOffer(warID: war.id, winner: computer, loser: player, demands: [])
        queueForPlayer(&world, offer, player: player)
    }

    /// Phase 22: a player fighting as someone's ally gets a white peace offer
    /// from the enemy war leader (a computer) to leave a stalled war.
    private static func offerExitToPlayerAllies(_ world: inout World, war: War) {
        for side in [war.attackers, war.defenders] {
            let enemyLeader = side.first.map { war.isAttacker($0) ? war.primaryDefender : war.primaryAttacker }
            guard let leader = enemyLeader, !world.humanCountries.contains(leader) else { continue }
            for ally in side.dropFirst() where world.humanCountries.contains(ally) {
                queueForPlayer(&world, PeaceOffer(warID: war.id, winner: leader, loser: ally, demands: []), player: ally)
            }
        }
    }

    /// Phase 22: a computer war leader takes enemy allies that are fully
    /// occupied out of the war with a separate peace (their cores and claims
    /// and gold, up to half the war's worth), and drops allies with no land.
    private static func separatePeaceWithBeatenAllies(
        _ world: inout World,
        warID: String,
        ownedProvinces: [[ProvinceID]],
        date: GameDate
    ) {
        guard let war = world.diplomacy.wars.first(where: { $0.id == warID }) else { return }
        for (leader, enemies) in [(war.primaryAttacker, war.defenders), (war.primaryDefender, war.attackers)] {
            guard !world.humanCountries.contains(leader) else { continue }
            for ally in enemies.dropFirst() where !world.humanCountries.contains(ally) {
                guard let live = world.diplomacy.wars.first(where: { $0.id == warID }), live.isParticipant(ally) else { continue }
                let provs = world.provinces(ownedBy: ally)
                if provs.isEmpty {
                    _ = world.executePeaceTreaty(PeaceOffer(warID: warID, winner: leader, loser: ally, demands: []),
                                                 date: date, forceAccept: true)
                    continue
                }
                let beaten = provs.allSatisfy { pid in
                    world.provinces.occupiedBy[pid.index].map { live.areEnemies($0, ally) } ?? false
                }
                guard beaten else { continue }
                var demands: [PeaceDemand] = []
                var left = 50
                for pid in provs where world.provinces.cores[pid.index].contains(leader)
                    || world.provinces.claims[pid.index].contains(leader) {
                    let d = PeaceDemand.cedeProvince(province: pid, to: leader)
                    let c = world.diplomacy.peaceDemandCost(d, loser: ally, war: live, in: world)
                    if c <= left && provs.count > demands.count + 1 {
                        demands.append(d)
                        left -= c
                    }
                }
                let ducats = (min(Double(min(left, 25)) * 10.0, world.countries.treasury[ally.index] * 0.5) / 25.0)
                    .rounded(.down) * 25.0
                if left >= 5 && ducats >= 50 { demands.append(.ducatIndemnity(amount: ducats)) }
                let offer = PeaceOffer(warID: warID, winner: leader, loser: ally, demands: demands)
                if case .failure = world.executePeaceTreaty(offer, date: date) {
                    _ = world.executePeaceTreaty(PeaceOffer(warID: warID, winner: leader, loser: ally, demands: []),
                                                 date: date, forceAccept: true)
                }
            }
        }
    }

    /// Replaces any earlier offer in this war to the same player.
    private static func queueForPlayer(_ world: inout World, _ offer: PeaceOffer, player: CountryID) {
        world.diplomacy.pendingPeaceOffers.removeAll { $0.warID == offer.warID && $0.involves(player) }
        world.diplomacy.pendingPeaceOffers.append(offer)
    }

    // MARK: - Peacetime Treaties & War Declaration AI

    private static func manageAlliancesAndPacts(
        _ world: inout World,
        country c: CountryID,
        landNeighbors: Set<CountryID>,
        allNeighbors: [Set<CountryID>],
        ownedProvinces: [[ProvinceID]],
        date: GameDate,
        random: inout GameRandom
    ) {
        let isFree = AIGoalSystem.isFreeMode(for: c, in: world)
        let histAllies = Set(AIGoalSystem.activeAllyTargets(for: c, date: date, in: world))
        let peaceTargets = AIGoalSystem.activePeaceTargets(for: c, date: date, in: world)
        let conquerOwners = Set(AIGoalSystem.activeConquerProvinces(for: c, date: date, in: world).compactMap {
            world.provinces.owner[$0.index]
        })
        let vassalTargets = Set(AIGoalSystem.activeVassalizeTargets(for: c, date: date, in: world))
        let traits = AIGoalSystem.traitProfile(for: c, in: world)

        // Break alliances with countries that deeply hate us (be slightly more patient with historical allies)
        let allies = world.diplomacy.treaties
            .filter { $0.type == .alliance && ($0.first == c || $0.second == c) }
            .map { $0.first == c ? $0.second : $0.first }
            .sorted { $0.index < $1.index }

        for ally in allies {
            let threshold = (!isFree && histAllies.contains(ally)) ? -70 : -45
            if world.diplomacy.opinion(of: ally, by: c) < threshold || world.diplomacy.opinion(of: c, by: ally) < threshold {
                world.diplomacy.removeTreaty(.alliance, between: c, and: ally)
            }
        }

        let used = world.diplomacy.usedRelationSlots(for: c, world: world)
        let maxSlots = world.diplomacy.relationSlots(for: c, world: world)
        guard used < maxSlots else { return }

        // Give the 30 May 1453 starting diplomatic map one month before goal-driven shifts.
        let useGoalTreaties = date >= GameDate(year: 1453, month: 7, day: 1)

        // Historical mode: pursue scripted ally_with targets first (even non-adjacent, e.g. PAP/NAP/POR/VEN)
        if useGoalTreaties && !isFree {
            var aiRng = world.beginAIRandom(random)
            defer { world.endAIRandom(aiRng) }
            for target in histAllies.sorted(by: { $0.index < $1.index }) {
                guard !world.humanCountries.contains(target),
                      !ownedProvinces[target.index].isEmpty,
                      world.countries.overlord[target.index] == nil,
                      !world.diplomacy.isAtWar(c, target),
                      !world.diplomacy.areAllies(c, target),
                      !world.diplomacy.hasTruce(c, target) else { continue }
                let opMutual = min(world.diplomacy.opinion(of: target, by: c), world.diplomacy.opinion(of: c, by: target))
                let sameFamily = world.countries.religion[c.index].family == world.countries.religion[target.index].family
                let minOp = sameFamily ? -15 : 5
                guard opMutual >= minOp else { continue }
                let targetUsed = world.diplomacy.usedRelationSlots(for: target, world: world)
                let targetMax = world.diplomacy.relationSlots(for: target, world: world)
                guard targetUsed < targetMax else { continue }
                let roll = Double.random(in: 0..<1, using: &aiRng)
                if roll < 0.55 {
                    world.diplomacy.addTreaty(Treaty(first: c, second: target, type: .alliance, note: "Historical Alliance \(date.year)"))
                    return
                }
            }
            for target in peaceTargets.sorted(by: { $0.index < $1.index }) {
                guard !world.humanCountries.contains(target),
                      !ownedProvinces[target.index].isEmpty,
                      world.countries.overlord[target.index] == nil,
                      !world.diplomacy.isAtWar(c, target),
                      !world.diplomacy.areAllies(c, target),
                      !world.diplomacy.hasTreaty(.nonAggression, between: c, and: target) else { continue }
                let targetUsed = world.diplomacy.usedRelationSlots(for: target, world: world)
                let targetMax = world.diplomacy.relationSlots(for: target, world: world)
                guard targetUsed < targetMax else { continue }
                let roll = Double.random(in: 0..<1, using: &aiRng)
                if roll < 0.35 {
                    world.diplomacy.addTreaty(Treaty(first: c, second: target, type: .nonAggression, note: "Historical Pact \(date.year)"))
                    return
                }
            }
        }

        // Look at neighbors with positive relations who have slots available
        var pool = landNeighbors
        if useGoalTreaties && isFree {
            // Free AI also checks 2-hop neighbors of hostile neighbors for balance-of-power alliances
            for nb in landNeighbors where world.diplomacy.opinion(of: nb, by: c) < -15 {
                for other in allNeighbors[nb.index] where other != c && other != nb && !ownedProvinces[other.index].isEmpty {
                    if world.diplomacy.opinion(of: nb, by: other) < -25 {
                        pool.insert(other)
                    }
                }
            }
        }

        let candidates = pool.sorted { $0.index < $1.index }.filter { other in
            guard !world.humanCountries.contains(other),
                  !ownedProvinces[other.index].isEmpty,
                  world.countries.overlord[other.index] == nil,
                  !world.diplomacy.isAtWar(c, other),
                  !world.diplomacy.areAllies(c, other),
                  !world.diplomacy.hasTruce(c, other) else { return false }
            if useGoalTreaties && !isFree && (conquerOwners.contains(other) || vassalTargets.contains(other)) {
                return false
            }
            let opMutual = min(world.diplomacy.opinion(of: other, by: c), world.diplomacy.opinion(of: c, by: other))
            return opMutual >= 15
        }

        guard let target = candidates.max(by: { a, b in
            world.diplomacy.opinion(of: a, by: c) < world.diplomacy.opinion(of: b, by: c)
        }) else { return }

        let targetUsed = world.diplomacy.usedRelationSlots(for: target, world: world)
        let targetMax = world.diplomacy.relationSlots(for: target, world: world)
        guard targetUsed < targetMax else { return }

        let sameFamily = world.countries.religion[c.index].family == world.countries.religion[target.index].family
        let roll = Double.random(in: 0..<1, using: &random)
        let allyChance = 0.35 * (useGoalTreaties && isFree ? traits.diplomacyWeight : 1.0)
        let pactChance = 0.25 * (useGoalTreaties && isFree ? traits.diplomacyWeight : 1.0)
        if sameFamily && roll < allyChance {
            world.diplomacy.addTreaty(Treaty(first: c, second: target, type: .alliance, note: "AI Alliance \(date.year)"))
        } else if !world.diplomacy.hasTreaty(.nonAggression, between: c, and: target) && roll < pactChance {
            world.diplomacy.addTreaty(Treaty(first: c, second: target, type: .nonAggression, note: "AI Pact \(date.year)"))
        }
    }

    private static func considerWarDeclaration(
        _ world: inout World,
        attacker: CountryID,
        landNeighbors: Set<CountryID>,
        ownedProvinces: [[ProvinceID]],
        cbOwned: [[ProvinceID]],
        cbNeighbors: Set<CountryID>,
        devByCountry: [Int],
        soldiersByCountry: [Int],
        loanCount: Int,
        date: GameDate,
        random: inout GameRandom
    ) {
        // Respect initial 1453 historical wars first (~5 months grace)
        guard date >= GameDate(year: 1453, month: 11, day: 1) else { return }
        guard world.diplomacy.activeWars(for: attacker).isEmpty,
              world.countries.bankruptMonthsLeft[attacker.index] == 0,
              loanCount < 2,
              world.government.stability[attacker.index] >= 0,
              (world.countries.treasury[attacker.index] >= 25.0 ||
               world.countries.lastMonthlyIncome[attacker.index] >= world.countries.lastMonthlyExpenses[attacker.index]),
              soldiersByCountry[attacker.index] >= 1000 else { return }

        // Do not expand recklessly while neighbors have high AE against us
        let maxAE = landNeighbors.reduce(0.0) { cur, nb in
            max(cur, world.diplomacy.aggressiveExpansion(of: attacker, by: nb))
        }
        if maxAE >= 35.0 { return }

        // Evaluate CB targets among adjacent neighbors (plus overseas historical targets), prioritizing goals & strongest CB
        struct WarCandidate {
            var target: CountryID
            var cb: CasusBelliInstance
            var enemyStrength: Int
            var score: Int
            var isGoalTarget: Bool
        }
        var candidates: [WarCandidate] = []
        let ourStrength = soldiersByCountry[attacker.index]

        let isFree = AIGoalSystem.isFreeMode(for: attacker, in: world)
        let traits = AIGoalSystem.traitProfile(for: attacker, in: world)
        let peaceTargets = AIGoalSystem.activePeaceTargets(for: attacker, date: date, in: world)
        let conquerProvs = isFree ? [] : AIGoalSystem.activeConquerProvinces(for: attacker, date: date, in: world)
        let vassalTargets = isFree ? [] : AIGoalSystem.activeVassalizeTargets(for: attacker, date: date, in: world)
        let hasDefendGoal = !isFree && !AIGoalSystem.activeDefendProvinces(for: attacker, date: date, in: world).isEmpty
        let hasBuildGoal = !isFree && AIGoalSystem.activeBuildFocus(for: attacker, date: date, in: world) != nil

        // In Historical mode, if an active conquer_province goal targets our own vassal/tributary
        // (e.g. Ottomans vs Serbia/Morea after 1454/1458), end that overlordship so the claim can be pressed.
        if !isFree {
            for pid in conquerProvs {
                if let owner = world.provinces.owner[pid.index],
                   world.countries.overlord[owner.index] == attacker,
                   world.countries.subjectType[owner.index] != .personalUnion,
                   !world.diplomacy.hasTruce(attacker, owner) {
                    world.countries.overlord[owner.index] = nil
                    world.countries.subjectType[owner.index] = nil
                    world.diplomacy.removeTreaty(.guarantee, between: attacker, and: owner)
                    world.diplomacy.modifyOpinion(of: attacker, by: owner, delta: -40)
                    world.diplomacy.modifyOpinion(of: owner, by: attacker, delta: -40)
                    break
                }
            }
        }

        // Map goal provinces to owners for fast lookup and include reachable coastal goal targets
        var goalProvinceByOwner: [CountryID: ProvinceID] = [:]
        var targetPool = landNeighbors
        let attackerHasSea = ownedProvinces[attacker.index].contains { world.hasSeaAccess($0) }
        let attackerHasTransports = !world.navy.fleets(of: attacker).isEmpty
        for pid in conquerProvs {
            if let owner = world.provinces.owner[pid.index], owner != attacker {
                if goalProvinceByOwner[owner] == nil {
                    goalProvinceByOwner[owner] = pid
                }
                if !targetPool.contains(owner) && attackerHasSea && attackerHasTransports
                    && ownedProvinces[owner.index].contains(where: { world.hasSeaAccess($0) }) {
                    targetPool.insert(owner)
                }
            }
        }
        for vt in vassalTargets where vt != attacker {
            if !targetPool.contains(vt) && attackerHasSea && attackerHasTransports
                && ownedProvinces[vt.index].contains(where: { world.hasSeaAccess($0) }) {
                targetPool.insert(vt)
            }
        }

        // Precompute market-centre owners once for Free AI trade wealth valuation
        var marketCentreOwners = Set<CountryID>()
        if isFree {
            for centre in world.economy.markets.centre {
                if let owner = world.provinces.owner[centre.index] {
                    marketCentreOwners.insert(owner)
                }
            }
        }

        for target in targetPool.sorted(by: { $0.index < $1.index }) {
            let defenderProvs = ownedProvinces[target.index]
            guard !defenderProvs.isEmpty,
                  world.countries.overlord[target.index] != attacker,
                  !peaceTargets.contains(target),
                  !world.diplomacy.hasTruce(attacker, target),
                  !world.diplomacy.areAllies(attacker, target),
                  !world.diplomacy.hasTreaty(.nonAggression, between: attacker, and: target),
                  !world.diplomacy.hasTreaty(.guarantee, between: attacker, and: target) else { continue }

            // Avoid starting a coalition war if defender belongs to a coalition against us
            if let coal = world.diplomacy.coalitions[attacker], coal.contains(target) {
                continue
            }

            let goalProv = goalProvinceByOwner[target]
            let isVassalGoal = vassalTargets.contains(target)
            let isGoalTarget = (goalProv != nil) || isVassalGoal

            // Phase 20.5: Deter opportunistic conquest of small states when a coalition
            // is already formed against the attacker or neighbors are alarmed by AE.
            if defenderProvs.count <= 3 && !isGoalTarget {
                if let coal = world.diplomacy.coalitions[attacker], !coal.isEmpty {
                    continue
                }
                var alarmedNeighbors = 0
                for nb in cbNeighbors where world.diplomacy.aggressiveExpansion(of: attacker, by: nb) >= 28.0 {
                    alarmedNeighbors += 1
                }
                if alarmedNeighbors >= 2 {
                    continue
                }
            }

            var chosenCB = bestCasusBelliAI(
                attacker: attacker,
                defender: target,
                defenderProvinces: cbOwned[target.index],
                bordering: cbNeighbors.contains(target),
                attackerDev: devByCountry[attacker.index],
                defenderDev: devByCountry[target.index],
                in: world
            )
            // Historical conquer_province or vassalize goals grant a valid goal-driven claim/subjugation CB
            if !isFree {
                if isVassalGoal && defenderProvs.count <= 8 && world.countries.overlord[target.index] == nil,
                   let cap = world.countries.capital[target.index] {
                    chosenCB = CasusBelliInstance(
                        type: .subjugation,
                        target: target,
                        warGoal: .conquerProvince(cap),
                        targetProvince: cap,
                        name: "Subjugation of \(world.countries.name[target.index])",
                        description: "Historical subjugation goal."
                    )
                } else if let gp = goalProv, chosenCB == nil || (chosenCB?.type != .reconquest && chosenCB?.type != .claim) {
                    chosenCB = CasusBelliInstance(
                        type: .claim,
                        target: target,
                        warGoal: .conquerProvince(gp),
                        targetProvince: gp,
                        name: "Conquest of \(world.provinces.name[gp.index])",
                        description: "Historical territorial goal."
                    )
                }
            }
            // Sengoku Jidai internal shugo struggle / March on Kyoto CB
            if chosenCB == nil && cbNeighbors.contains(target) {
                chosenCB = ShogunateSystem.sengokuCasusBelli(
                    attacker: attacker,
                    defender: target,
                    defenderProvinces: cbOwned[target.index],
                    in: world
                )
            }
            // Claim the Mandate of Heaven CB on Beijing
            if chosenCB == nil && cbNeighbors.contains(target) {
                chosenCB = MandateSystem.claimMandateCasusBelli(
                    attacker: attacker,
                    defender: target,
                    in: world
                )
            }
            guard let chosenCB else { continue }

            let check = world.diplomacy.canDeclareWar(
                attacker: attacker,
                defender: target,
                breakTruce: false,
                world: world
            )
            guard case .valid = check else { continue }

            var enemyStrength = soldiersByCountry[target.index]
            // Each ally or guarantor of the target counts once; read live.
            var counted = Set<CountryID>([attacker, target])
            for t in world.diplomacy.treaties {
                let helper: CountryID?
                switch t.type {
                case .alliance: helper = t.first == target ? t.second : (t.second == target ? t.first : nil)
                case .guarantee: helper = t.second == target ? t.first : nil
                default: helper = nil
                }
                if let h = helper, h.index < soldiersByCountry.count, counted.insert(h).inserted {
                    enemyStrength += soldiersByCountry[h.index]
                }
            }
            let isSengokuWar = ShogunateSystem.canDeclareSengokuWar(attacker: attacker, defender: target, in: world)
            if isSengokuWar {
                if RulingEngine.leader(world, ShogunateSystem.key) == target {
                    for s in ShogunateSystem.shogunDefenders(in: world, attacker: attacker, shogun: target)
                        where s.index < soldiersByCountry.count && counted.insert(s).inserted {
                        enemyStrength += soldiersByCountry[s.index]
                    }
                }
                // Shugo-vs-shugo Sengoku wars do not call in the Shogun.
            } else if let ov = world.countries.overlord[target.index],
                      world.countries.subjectType[target.index] != .tributary {
                enemyStrength += soldiersByCountry[ov.index]
            }
            // HRE Imperial shield: account for the Emperor (and Emperor's subjects/allies) when defending.
            if let emperor = HRESystem.imperialDefender(in: world, attacker: attacker, defender: target),
               emperor.index < soldiersByCountry.count,
               counted.insert(emperor).inserted {
                enemyStrength += soldiersByCountry[emperor.index]
                for s in world.countries.subjects(of: emperor) where s.index < soldiersByCountry.count && counted.insert(s).inserted {
                    enemyStrength += soldiersByCountry[s.index]
                }
            }
            // Mandate of Heaven tributary shield: account for the Son of Heaven when defending a tributary.
            if let sonOfHeaven = MandateSystem.celestialDefender(in: world, attacker: attacker, defender: target),
               sonOfHeaven.index < soldiersByCountry.count,
               counted.insert(sonOfHeaven).inserted {
                enemyStrength += soldiersByCountry[sonOfHeaven.index]
                for s in world.countries.subjects(of: sonOfHeaven)
                    where world.countries.subjectType[s.index] != .tributary
                        && s.index < soldiersByCountry.count
                        && counted.insert(s).inserted {
                    enemyStrength += soldiersByCountry[s.index]
                }
            }

            var ratioReq = (chosenCB.type == .subjugation || chosenCB.type == .tribute) ? 2.5 : 1.35
            if isGoalTarget && chosenCB.type == .subjugation {
                ratioReq = 1.65
            }
            if isFree {
                ratioReq = max(1.15, ratioReq + traits.ratioDelta)
            } else if !isGoalTarget && (hasDefendGoal || hasBuildGoal) {
                ratioReq += 0.25
            }
            // Internal HRE friction: princes hesitate to swallow small fellow estates without a historical goal.
            if !isGoalTarget,
               defenderProvs.count <= 2,
               RulingEngine.isActive(world, HRESystem.key),
               RulingEngine.isMember(world, HRESystem.key, attacker),
               RulingEngine.isMember(world, HRESystem.key, target) {
                ratioReq += 0.45
                if let emp = RulingEngine.leader(world, HRESystem.key),
                   world.diplomacy.aggressiveExpansion(of: attacker, by: emp) >= 20 {
                    continue
                }
            }
            guard Double(ourStrength) >= max(1000.0, Double(enemyStrength) * ratioReq) else { continue }

            let cbScore: Int = switch chosenCB.type {
            case .reconquest: 500
            case .claim: 400
            case .coalition: 350
            case .subjugation: 300
            case .espionage: 250
            case .holyWar: 200
            case .tribute: 100
            case .succession: 100
            case .noCB: 0
            }
            let ratioScore = min(80, max(0, (ourStrength - enemyStrength) / 250))
            var totalScore = cbScore + ratioScore
            if isGoalTarget {
                totalScore += 800
            } else if isFree {
                let wealthBonus = devByCountry[target.index] * 8 + (marketCentreOwners.contains(target) ? 120 : 0)
                let hostilityBonus = max(0, -world.diplomacy.opinion(of: target, by: attacker) / 2)
                totalScore += wealthBonus + hostilityBonus
            }
            candidates.append(WarCandidate(target: target, cb: chosenCB, enemyStrength: enemyStrength, score: totalScore, isGoalTarget: isGoalTarget))
        }

        guard let best = candidates.max(by: {
            if $0.score != $1.score { return $0.score < $1.score }
            return $0.target.index > $1.target.index
        }) else { return }

        var chance: Double = switch best.cb.type {
        case .reconquest, .claim, .coalition: 0.22
        case .espionage: 0.12
        case .holyWar: 0.08
        case .subjugation, .tribute, .succession: 0.04
        case .noCB: 0.0
        }
        if best.isGoalTarget {
            chance = max(chance, 0.45)
        } else if isFree {
            chance *= traits.warMultiplier
        } else if (hasDefendGoal || hasBuildGoal) && best.cb.type != .reconquest && best.cb.type != .claim {
            chance *= 0.55
        }
        guard Double.random(in: 0..<1, using: &random) < chance else { return }

        let target = best.target
        let chosenCB = best.cb
        let result = world.declareWar(
            attacker: attacker,
            defender: target,
            casusBelli: chosenCB.type,
            warGoal: chosenCB.warGoal,
            breakTruce: false,
            date: date
        )
        if case .success(let war) = result {
            for other in world.countries.ids where other != attacker && other != target {
                if world.diplomacy.areAllies(target, other) || world.diplomacy.hasTreaty(.guarantee, between: other, and: target) {
                    _ = world.callToArms(caller: target, ally: other, warID: war.id, date: date)
                } else if world.diplomacy.areAllies(attacker, other) && world.diplomacy.activeWars(for: other).isEmpty {
                    _ = world.callToArms(caller: attacker, ally: other, warID: war.id, date: date)
                }
            }
            if let latestWar = world.diplomacy.wars.first(where: { $0.id == war.id }) {
                for p in latestWar.attackers + latestWar.defenders {
                    if !world.humanCountries.contains(p) {
                        _ = ArmySystem.raiseAllLevies(&world, p)
                    }
                }
            }
        }
    }

    private static func bestCasusBelliAI(
        attacker: CountryID,
        defender: CountryID,
        defenderProvinces: [ProvinceID],
        bordering: Bool,
        attackerDev: Int,
        defenderDev: Int,
        in world: World
    ) -> CasusBelliInstance? {
        let defName = world.countries.name[defender.index]

        // 1. Reconquest (highest priority)
        for p in defenderProvinces where world.provinces.cores[p.index].contains(attacker) {
            let pName = world.provinces.name[p.index]
            return CasusBelliInstance(
                type: .reconquest,
                target: defender,
                warGoal: .conquerProvince(p),
                targetProvince: p,
                name: "Reconquest of \(pName)",
                description: "Reclaim ancestral core province with zero aggressive expansion."
            )
        }

        // 2. Coalition (second priority in bestCB)
        let inCoalition = world.diplomacy.coalitions[defender]?.contains(attacker) ?? false
        if inCoalition {
            return CasusBelliInstance(
                type: .coalition,
                target: defender,
                warGoal: .superiority,
                targetProvince: nil,
                name: "Coalition Punitive War against \(defName)",
                description: "Lead the international coalition to punish aggressive expansion."
            )
        }
        if world.diplomacy.aggressiveExpansion(of: defender, by: attacker) >= 40.0 {
            var outragedCount = 0
            for c in world.countries.ids where c != defender {
                if world.diplomacy.aggressiveExpansion(of: defender, by: c) >= 40.0
                    && world.diplomacy.opinion(of: defender, by: c) < 0 {
                    outragedCount += 1
                    if outragedCount >= 3 { break }
                }
            }
            if outragedCount >= 3 {
                return CasusBelliInstance(
                    type: .coalition,
                    target: defender,
                    warGoal: .superiority,
                    targetProvince: nil,
                    name: "Coalition Punitive War against \(defName)",
                    description: "Lead the international coalition to punish aggressive expansion."
                )
            }
        }

        // 3. Claim (third priority)
        for p in defenderProvinces
        where world.provinces.claims[p.index].contains(attacker) && !world.provinces.cores[p.index].contains(attacker) {
            let pName = world.provinces.name[p.index]
            return CasusBelliInstance(
                type: .claim,
                target: defender,
                warGoal: .conquerProvince(p),
                targetProvince: p,
                name: "Conquest of \(pName)",
                description: "Enforce territorial claim on \(pName)."
            )
        }

        // 4. Subjugation (fourth priority; only between bordering countries)
        if bordering,
           world.countries.overlord[defender.index] == nil,
           defenderProvinces.count <= 6,
           attackerDev >= Int(Double(defenderDev) * 2.5),
           let cap = world.countries.capital[defender.index] {
            return CasusBelliInstance(
                type: .subjugation,
                target: defender,
                warGoal: .conquerProvince(cap),
                targetProvince: cap,
                name: "Subjugation of \(defName)",
                description: "Force \(defName) to swear fealty as a vassal state."
            )
        }

        // 5. Holy War (fifth priority; only between bordering countries)
        let relA = world.countries.religion[attacker.index]
        let relB = world.countries.religion[defender.index]
        if bordering && relA.family != relB.family {
            return CasusBelliInstance(
                type: .holyWar,
                target: defender,
                warGoal: .superiority,
                targetProvince: nil,
                name: "Holy War against \(defName)",
                description: "Fight to defend and propagate the true faith."
            )
        }

        // 6. Tribute (sixth priority; only between bordering countries)
        if bordering && world.countries.overlord[defender.index] == nil {
            let govA = world.countries.government[attacker.index]
            if (govA == .steppeHorde || relA.family == .dharmic || relA.family == .pagan) && attackerDev > defenderDev {
                return CasusBelliInstance(
                    type: .tribute,
                    target: defender,
                    warGoal: .superiority,
                    targetProvince: nil,
                    name: "Demand Tribute from \(defName)",
                    description: "Force \(defName) to pay annual tribute."
                )
            }
        }

        // 7. Succession fallback
        if world.countries.government[defender.index] != .republic,
           world.countries.heir[defender.index] == nil,
           world.diplomacy.hasRoyalMarriage(between: attacker, and: defender, in: world),
           let cap = world.countries.capital[defender.index] {
            return CasusBelliInstance(
                type: .succession,
                target: defender,
                warGoal: .conquerProvince(cap),
                targetProvince: cap,
                name: "War of Succession for \(defName)",
                description: "Enforce claim to the vacant throne through royal dynastic ties."
            )
        }

        return nil
    }

    /// Phase 20.5: Rich AI realms spend surplus treasury on diplomatic gifts and bribes
    /// (soothing coalition/high-AE neighbors, keeping subjects loyal, courting HRE electors & allies).
    private static func evaluateGiftsAI(
        _ world: inout World,
        country c: CountryID,
        landNeighbors: Set<CountryID>,
        ownedProvinces: [[ProvinceID]],
        date: GameDate
    ) {
        let income = max(1.0, world.countries.lastMonthlyIncome[c.index])
        let treasury = world.countries.treasury[c.index]
        let reserve = max(300.0, income * 16.0)
        guard treasury > reserve else { return }

        let giftAmount = min(treasury - reserve, max(60.0, min(treasury * 0.12, income * 6.0)))
        guard giftAmount >= 50.0 else { return }

        var target: CountryID?
        // 1. Bribe coalition members or outraged neighbors to cool down coalitions.
        if let coal = world.diplomacy.coalitions[c], !coal.isEmpty {
            target = coal.sorted(by: { $0.index < $1.index }).first { m in
                !ownedProvinces[m.index].isEmpty
                    && !world.diplomacy.isAtWar(c, m)
                    && world.diplomacy.opinion(of: c, by: m) >= -90
                    && world.diplomacy.opinion(of: c, by: m) < 25
            }
        }
        if target == nil {
            target = landNeighbors.sorted(by: { $0.index < $1.index }).first { nb in
                !ownedProvinces[nb.index].isEmpty
                    && !world.diplomacy.isAtWar(c, nb)
                    && world.diplomacy.aggressiveExpansion(of: c, by: nb) >= 25.0
                    && world.diplomacy.opinion(of: c, by: nb) >= -80
                    && world.diplomacy.opinion(of: c, by: nb) < 20
            }
        }
        // 2. Soothe disloyal subjects or personal union partners.
        if target == nil {
            target = world.countries.subjects(of: c).first { s in
                !ownedProvinces[s.index].isEmpty
                    && world.diplomacy.opinion(of: c, by: s) < 60
            }
        }
        // 3. Court HRE electors if c is an HRE member.
        if target == nil, RulingEngine.isActive(world, HRESystem.key),
           RulingEngine.isMember(world, HRESystem.key, c) {
            target = RulingEngine.holders(world, HRESystem.key, "elector").first { e in
                e != c && !ownedProvinces[e.index].isEmpty
                    && !world.diplomacy.isAtWar(c, e)
                    && world.diplomacy.opinion(of: c, by: e) < 80
            }
        }
        // 4. Strengthen ties with allies.
        if target == nil {
            var allies: [CountryID] = []
            for t in world.diplomacy.treaties where t.type == .alliance {
                if t.first == c { allies.append(t.second) }
                else if t.second == c { allies.append(t.first) }
            }
            target = allies.sorted(by: { $0.index < $1.index }).first { ally in
                !ownedProvinces[ally.index].isEmpty
                    && !world.diplomacy.isAtWar(c, ally)
                    && world.diplomacy.opinion(of: c, by: ally) < 70
            }
        }

        if let recipient = target {
            DiplomacySystem.sendGift(&world, from: c, to: recipient, amount: giftAmount, date: date)
        }
    }

    /// Phase 20.9: AI diplomat management (Fabricate Claim & Improve Relations).
    /// Historical AI fabricates primarily towards its active `conquer_province` goals;
    /// Free AI fabricates on eligible weaker/comparable neighbors; both cap claims to avoid spam.
    public static func manageDiplomatsAI(
        _ world: inout World,
        country c: CountryID,
        ownedProvinces: [[ProvinceID]],
        landNeighbors: Set<CountryID>,
        devByCountry: [Int],
        soldiersByCountry: [Int],
        fabricatedClaimCount: Int,
        date: GameDate
    ) {
        let missions = world.diplomacy.activeMissions(for: c)
        let isFree = AIGoalSystem.isFreeMode(for: c, in: world)
        let allyGoals = isFree ? [] : AIGoalSystem.activeAllyTargets(for: c, date: date, in: world)

        // 1. Recall working improve-relations diplomats once target opinion is comfortably high.
        for m in missions where m.phase == .working {
            if case .improveRelations(let target) = m.task {
                let threshold = allyGoals.contains(target) ? 90 : 75
                if world.diplomacy.opinion(of: c, by: target) >= threshold {
                    DiplomacySystem.recallDiplomat(&world, sender: c, missionID: m.id, date: date)
                }
            }
        }

        guard world.diplomacy.availableDiplomats(for: c, in: world) > 0 else { return }

        let activeFabrications = missions.filter {
            if case .fabricateClaim = $0.task { return true }
            return false
        }.count
        let activeImproves = missions.filter {
            if case .improveRelations = $0.task { return true }
            return false
        }.count
        let atWar = !world.diplomacy.activeWars(for: c).isEmpty

        // 2. Fabricate Claim: at most 1 active fabrication and 3 total fabricated claims.
        if !atWar && activeFabrications == 0 && fabricatedClaimCount < 3 {
            let targetProvince: ProvinceID?
            if !isFree {
                targetProvince = pickHistoricalClaimTarget(world, country: c, date: date)
            } else {
                targetProvince = pickFreeClaimTarget(
                    world,
                    country: c,
                    ownedProvinces: ownedProvinces,
                    devByCountry: devByCountry,
                    soldiersByCountry: soldiersByCountry
                )
            }
            if let pid = targetProvince {
                _ = DiplomacySystem.sendDiplomatFabricateClaim(&world, from: c, on: pid, date: date)
            }
        }

        // 3. Improve Relations: keep at most 1 active improve-relations diplomat.
        guard world.diplomacy.availableDiplomats(for: c, in: world) > 0,
              activeImproves == 0 else { return }

        if let improveTarget = pickImproveRelationsTarget(
            world,
            country: c,
            ownedProvinces: ownedProvinces,
            landNeighbors: landNeighbors,
            devByCountry: devByCountry,
            allyGoals: allyGoals
        ) {
            _ = DiplomacySystem.sendDiplomatImproveRelations(&world, from: c, with: improveTarget, date: date)
        }
    }

    private static func pickHistoricalClaimTarget(
        _ world: World,
        country c: CountryID,
        date: GameDate
    ) -> ProvinceID? {
        let peaceTargets = AIGoalSystem.activePeaceTargets(for: c, date: date, in: world)
        let conquerTargets = AIGoalSystem.activeConquerProvinces(for: c, date: date, in: world)
        for pid in conquerTargets {
            guard pid.index >= 0 && pid.index < world.provinces.count,
                  let owner = world.provinces.owner[pid.index],
                  !peaceTargets.contains(owner) else { continue }
            if DiplomatRules.validateFabricateClaim(by: c, on: pid, in: world).isValid {
                return pid
            }
        }
        return nil
    }

    private static func pickFreeClaimTarget(
        _ world: World,
        country c: CountryID,
        ownedProvinces: [[ProvinceID]],
        devByCountry: [Int],
        soldiersByCountry: [Int]
    ) -> ProvinceID? {
        let myDev = max(1, devByCountry[c.index])
        let mySoldiers = soldiersByCountry[c.index]
        let traits = AIGoalSystem.traitProfile(for: c, in: world)

        // Countries on which we already hold a claim or core (avoid claim spam on one target).
        var alreadyClaimedOwners = Set<CountryID>()
        for p in 0..<world.provinces.count {
            guard let owner = world.provinces.owner[p], owner != c else { continue }
            if world.provinces.claims[p].contains(c) || world.provinces.cores[p].contains(c) {
                alreadyClaimedOwners.insert(owner)
            }
        }

        // Collect direct border candidate provinces deterministically.
        var candidates = Set<ProvinceID>()
        for ownP in ownedProvinces[c.index] {
            for nb in world.provinces.neighbors[ownP.index] {
                if let owner = world.provinces.owner[nb.index], owner != c {
                    candidates.insert(nb)
                }
            }
        }

        // If no land candidates, consider coastal provinces in the same sea zone.
        if candidates.isEmpty {
            for ownP in ownedProvinces[c.index] where ownP.index < world.provinceSeas.count {
                for sz in world.provinceSeas[ownP.index] where sz.index < world.seaZones.coast.count {
                    for coastal in world.seaZones.coast[sz.index] {
                        if let owner = world.provinces.owner[coastal.index], owner != c {
                            candidates.insert(coastal)
                        }
                    }
                }
            }
        }

        var bestProvince: ProvinceID?
        var bestScore = Int.min

        for pid in candidates.sorted(by: { $0.index < $1.index }) {
            guard let owner = world.provinces.owner[pid.index] else { continue }
            guard !alreadyClaimedOwners.contains(owner) else { continue }
            guard world.diplomacy.opinion(of: c, by: owner) < 40 else { continue }

            let ownerDev = max(1, devByCountry[owner.index])
            let ownerSoldiers = soldiersByCountry[owner.index]
            if ownerDev > max(12, Int(Double(myDev) * 1.5))
                && ownerSoldiers > max(3000, Int(Double(mySoldiers) * 1.5)) {
                continue
            }
            if traits.warMultiplier < 0.85 && ownerDev >= myDev {
                continue
            }
            guard DiplomatRules.validateFabricateClaim(by: c, on: pid, in: world).isValid else {
                continue
            }

            let score = world.provinces.development[pid.index] * 10 - ownerDev / 2
            if score > bestScore {
                bestScore = score
                bestProvince = pid
            }
        }

        return bestProvince
    }

    private static func pickImproveRelationsTarget(
        _ world: World,
        country c: CountryID,
        ownedProvinces: [[ProvinceID]],
        landNeighbors: Set<CountryID>,
        devByCountry: [Int],
        allyGoals: [CountryID]
    ) -> CountryID? {
        func eligible(_ t: CountryID, maxOpinion: Int, minOpinion: Int = -100) -> Bool {
            guard t != c, t.index < ownedProvinces.count, !ownedProvinces[t.index].isEmpty else { return false }
            let op = world.diplomacy.opinion(of: c, by: t)
            guard op >= minOpinion && op < maxOpinion else { return false }
            return DiplomatRules.validateImproveRelations(by: c, with: t, in: world).isValid
        }

        // 1. Historical ally_with goals.
        for t in allyGoals where eligible(t, maxOpinion: 80) {
            return t
        }
        // 2. Coalition members against us.
        if let coal = world.diplomacy.coalitions[c], !coal.isEmpty {
            for m in coal.sorted(by: { $0.index < $1.index }) where eligible(m, maxOpinion: 15, minOpinion: -85) {
                return m
            }
        }
        // 3. Disloyal subjects.
        for s in world.countries.subjects(of: c) where eligible(s, maxOpinion: 60) {
            return s
        }
        // 4. Existing allies with low opinion.
        var allies: [CountryID] = []
        for t in world.diplomacy.treaties where t.type == .alliance {
            if t.first == c { allies.append(t.second) }
            else if t.second == c { allies.append(t.first) }
        }
        for ally in allies.sorted(by: { $0.index < $1.index }) where eligible(ally, maxOpinion: 60) {
            return ally
        }
        // 5. Stronger land neighbors with negative opinion.
        let myDev = max(1, devByCountry[c.index])
        for nb in landNeighbors.sorted(by: { $0.index < $1.index }) {
            if devByCountry[nb.index] > myDev && eligible(nb, maxOpinion: 0, minOpinion: -75) {
                return nb
            }
        }
        return nil
    }

    private static func computeLoanCounts(_ world: World, countryCount: Int) -> [Int] {
        var counts = Array(repeating: 0, count: countryCount)
        for loan in world.finance.loans where loan.country.index < countryCount {
            counts[loan.country.index] += 1
        }
        return counts
    }
}
