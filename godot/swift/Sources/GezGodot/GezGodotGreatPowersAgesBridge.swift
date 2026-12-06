import Foundation
import GezCore

// Phase 25: Great Powers, War Intervention, Calls to Arms & Ages bridge for Godot UI.

extension GezGodotController {

    /// Full snapshot for the tabbed Great Powers & Ages window and top-bar Age pill.
    public func greatPowersAndAgesData() -> [String: Any] {
        guard let session, let player = session.playerCountry else {
            return ["ready": false, "signature": "none"]
        }
        let w = session.world
        let gp = w.greatPowers
        let age = w.ages

        let pIdx = player.index
        let pRank = pIdx < gp.rank.count ? gp.rank[pIdx] : 0
        let pEff = gp.effectiveRank(player) ?? 0
        let pIsGP = gp.isGreatPower(player)
        let pGrace = pIdx < gp.graceMonthsLeft.count ? gp.graceMonthsLeft[pIdx] : 0
        let pScore = gp.score(of: player)

        var sigParts: [String] = [
            "p:\(pIdx):\(pRank):\(pGrace)",
            "age:\(age.currentAge.key):\(Int(age.splendor.indices.contains(pIdx) ? age.splendor[pIdx] : 0)):\(age.unlockedBonusesMask.indices.contains(pIdx) ? age.unlockedBonusesMask[pIdx] : 0):\(age.metGoalsMask.indices.contains(pIdx) ? age.metGoalsMask[pIdx] : 0)",
        ]

        // 1. Great Powers ranking table (top 8 + any realms in 5-year grace period).
        let entries = gp.entries()
        var gpRows: [[String: Any]] = []
        gpRows.reserveCapacity(entries.count)
        for e in entries {
            let ci = e.country.index
            guard ci >= 0 && ci < w.countries.count else { continue }
            sigParts.append("\(ci):\(e.rank):\(Int(e.totalScore.rounded())):\(e.graceMonthsLeft)")
            gpRows.append([
                "rank": e.rank,
                "effectiveRank": e.effectiveRank,
                "countryIndex": ci,
                "tag": w.countries.tag[ci],
                "name": w.countries.name[ci],
                "isPlayer": e.country == player,
                "totalScore": Int(e.totalScore.rounded()),
                "devScore": Int(e.devScore.rounded()),
                "armyScore": Int(e.armyScore.rounded()),
                "incomeScore": Int(e.incomeScore.rounded()),
                "techScore": Int(e.techScore.rounded()),
                "graceMonthsLeft": e.graceMonthsLeft,
                "diplomatBonus": e.diplomatBonus,
                "monthlyPrestige": e.monthlyPrestige,
            ])
        }

        // 2. Wars open to Great Power intervention.
        let interventions = GreatPowersSystem.availableInterventions(for: player, in: w)
        var intRows: [[String: Any]] = []
        intRows.reserveCapacity(interventions.count)
        for iv in interventions {
            sigParts.append("iv:\(iv.warID):\(iv.side.rawValue)")
            intRows.append([
                "warID": iv.warID,
                "warName": iv.warName,
                "side": iv.side.rawValue,
                "sideName": iv.side.displayName,
                "allyLeaderName": w.countries.name[iv.allyLeader.index],
                "enemyLeaderName": w.countries.name[iv.enemyLeader.index],
                "reason": iv.reason,
            ])
        }

        // 3. Pending Calls to Arms for the player.
        let calls = w.diplomacy.pendingCallsToArms.filter { $0.ally == player }
        var callRows: [[String: Any]] = []
        for c in calls {
            let warName = w.diplomacy.wars.first(where: { $0.id == c.warID })?.name ?? c.warID
            let daysLeft = max(0, c.expiresDate.ordinal - session.date.ordinal)
            sigParts.append("cta:\(c.warID):\(daysLeft)")
            callRows.append([
                "warID": c.warID,
                "warName": warName,
                "callerName": w.countries.name[c.caller.index],
                "isDefensive": c.isDefensive,
                "daysLeft": daysLeft,
                "prestigePenalty": pIsGP ? Int(GreatPowerRules.dishonorCallPrestigePenalty) : 0,
            ])
        }

        // 4. Current Age, splendor, 6 goals, and 6 bonuses.
        let curAge = age.currentAge
        let curSplendor = pIdx < age.splendor.count ? age.splendor[pIdx] : 0.0
        let monthlySplendor = age.monthlySplendorGain(for: player)
        let metCount = age.metGoalCount(for: player)

        let goalDefs = AgeRules.goals(for: curAge)
        let goalsOut: [[String: Any]] = goalDefs.map { g in
            [
                "index": g.index,
                "title": g.title,
                "description": g.description,
                "met": age.hasGoal(g.index, for: player),
            ]
        }

        let bonusDefs = AgeRules.bonuses(for: curAge)
        var canBuyAny = false
        let bonusesOut: [[String: Any]] = bonusDefs.map { b in
            let unlocked = age.hasBonus(b.index, for: player)
            let canUnlock = AgesSystem.canUnlockBonus(b.index, for: player, in: w).isValid
            if canUnlock { canBuyAny = true }
            return [
                "index": b.index,
                "title": b.title,
                "effectSummary": b.effectSummary,
                "unlocked": unlocked,
                "canUnlock": canUnlock,
            ]
        }

        let ageDict: [String: Any] = [
            "key": curAge.key,
            "name": curAge.displayName,
            "period": curAge.periodSummary,
            "ruleSummary": curAge.ruleSummary,
            "splendor": Int(curSplendor.rounded(.down)),
            "bonusCost": Int(AgeRules.bonusSplendorCost),
            "monthlySplendor": Int(monthlySplendor.rounded()),
            "metGoalsCount": metCount,
            "canBuyAnyBonus": canBuyAny,
            "goals": goalsOut,
            "bonuses": bonusesOut,
        ]

        return [
            "ready": true,
            "playerCountryIndex": pIdx,
            "playerName": w.countries.name[pIdx],
            "playerRank": pRank,
            "playerEffectiveRank": pEff,
            "playerIsGreatPower": pIsGP,
            "playerGraceMonthsLeft": pGrace,
            "playerScore": Int(pScore.rounded()),
            "playerDiplomatBonus": GreatPowerRules.diplomatBonus(forRank: gp.effectiveRank(player)),
            "playerMonthlyPrestige": GreatPowerRules.monthlyPrestige(forRank: gp.effectiveRank(player)),
            "greatPowers": gpRows,
            "interventions": intRows,
            "pendingCalls": callRows,
            "age": ageDict,
            "signature": sigParts.joined(separator: "|"),
        ]
    }

    /// Great Power intervention in a foreign war (routed through PlayerOrder).
    @discardableResult
    public func interveneInWar(warID: String, side: Int) -> Bool {
        act(.interveneInWar(war: warID, side: side)).ok
    }

    /// Answers a pending call to arms (routed through PlayerOrder).
    @discardableResult
    public func answerCallToArms(warID: String, accept: Bool) -> Bool {
        act(.answerCallToArms(war: warID, accept: accept)).ok
    }

    /// Unlocks an Age bonus using splendor (routed through PlayerOrder).
    @discardableResult
    public func unlockAgeBonus(index: Int) -> Bool {
        act(.unlockAgeBonus(index: index)).ok
    }
}
