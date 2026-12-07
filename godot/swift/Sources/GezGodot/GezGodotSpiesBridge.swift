import Foundation
import GezCore

// Phase 24 (part 4): Spies tab bridge inside the tabbed Intrigue window (owner's pick B).
// All player actions route through PlayerOrders — no simulation rules here.

extension GezGodotController {

    /// Full snapshot for the Spies tab of the Intrigue window.
    public func spiesData() -> [String: Any] {
        guard let session, let player = session.playerCountry else {
            return ["ready": false, "signature": "none"]
        }
        let w = session.world
        let date = session.date
        let ch = w.people.characters
        let pIdx = player.index

        let activeCount = SpySystem.activeNetworkCount(in: w, for: player)
        let cap = SpySystem.networkCap(in: w, for: player)
        let spyChar = w.countries.council[pIdx][CouncilSeat.spymaster.rawValue]
        let spyAlive = spyChar.map { ch.isAlive($0) && !w.intrigue.prisoners.isImprisoned($0) } ?? false
        let spyName = spyAlive ? ch.fullName(spyChar!) : "No Spymaster"
        let spyIntrigue = PlotSystem.spymasterIntrigue(w, for: player)
        let digTarget: CountryID? = pIdx < w.intrigue.spymasterDigTarget.count ? w.intrigue.spymasterDigTarget[pIdx] : nil
        let digTargetIdx = digTarget?.index ?? -1
        let digTargetName = digTarget.map { w.countries.name[$0.index] } ?? ""
        let isGuarding = digTarget == nil

        var sigParts: [String] = ["sp:\(pIdx):\(date.ordinal):\(activeCount)/\(cap):\(digTargetIdx):\(spyIntrigue)"]

        let spymasterDict: [String: Any] = [
            "hasSpymaster": spyAlive,
            "name": spyName,
            "intrigue": spyIntrigue,
            "digTargetIndex": digTargetIdx,
            "digTargetName": digTargetName,
            "isGuarding": isGuarding,
            "jobLabel": isGuarding ? "Guarding the court" : "Digging at \(digTargetName)",
        ]

        // 1. Player's active & decaying spy networks.
        let n = w.spies.networks
        var netIndices: [Int] = []
        for i in 0..<n.count where n.owner[i] == player {
            netIndices.append(i)
        }
        netIndices.sort { a, b in
            if n.building[a] != n.building[b] { return n.building[a] }
            if n.strength[a] != n.strength[b] { return n.strength[a] > n.strength[b] }
            return n.target[a].index < n.target[b].index
        }

        var networksArr: [[String: Any]] = []
        for idx in netIndices {
            let target = n.target[idx]
            let tIdx = target.index
            guard tIdx >= 0 && tIdx < w.countries.count else { continue }
            let strength = n.strength[idx]
            let building = n.building[idx]
            let frozenDate = SpySystem.frozenUntil(in: w, from: player, in: target, on: date)
            let growth = building ? SpySystem.monthlyGrowth(in: w, from: player, in: target) : -SpyModel.monthlyDecay
            let digBonus = (digTarget == target)
            let discRisk = building ? SpySystem.monthlyDiscoveryChance(in: w, from: player, in: target, strength: strength) : 0.0
            let fogActive = strength >= SpyModel.fogOfWarThreshold
            let claimBonusPct = Int(((1.0 - SpySystem.claimSpeedMultiplier(in: w, from: player, on: target)) * 100.0).rounded())
            let plotProgPct = Int(((SpySystem.plotProgressMultiplier(in: w, from: player, in: target) - 1.0) * 100.0).rounded())
            let plotSuccPct = Int((SpySystem.plotSuccessBonus(in: w, from: player, in: target) * 100.0).rounded())
            let strikes = SpySystem.recentStrikeCount(in: w, offender: player, victim: target, on: date)
            let opinion = w.diplomacy.opinion(of: player, by: target)

            var actionsArr: [[String: Any]] = []
            for action in SpyActionKind.allCases {
                let check = SpySystem.canPerformAction(action, in: w, from: player, in: target, date: date)
                let riskPct = Int((SpySystem.actionDiscoveryChance(in: w, from: player, in: target, action: action) * 100.0).rounded())
                let desc: String
                switch action {
                case .sabotageReputation:
                    desc = "−15 prestige, −20 neighbour opinion (3y cooldown)"
                case .backRebels:
                    desc = "+30% strongest brewing rebels (or +10 unrest for 2y)"
                case .sabotageBuilding:
                    if let p = SpySystem.sabotagableProvince(in: w, target: target) {
                        desc = "Cancel construction or downgrade building in \(w.provinces.name[p.index])"
                    } else {
                        desc = "Cancel construction or downgrade highest building"
                    }
                case .stealTechnology:
                    if let track = SpySystem.stealableTechTrack(in: w, from: player, in: target) {
                        let tLvl = w.tech.level(target, track)
                        let oLvl = w.tech.level(player, track)
                        desc = "Ahead in \(track.shortName) (\(tLvl) vs \(oLvl)) · +25% level research (5y cd)"
                    } else {
                        desc = "Target is not ahead of you on any tech track (5y cd)"
                    }
                }
                actionsArr.append([
                    "key": action.rawValue,
                    "name": action.displayName,
                    "description": desc,
                    "networkCost": Int(action.networkCost),
                    "goldCost": Int(action.goldCost),
                    "riskPercent": riskPct,
                    "canRun": check.ok,
                    "reason": check.reason ?? "",
                ])
            }

            sigParts.append("n:\(tIdx):\(Int(strength.rounded())):\(building ? 1 : 0):\(strikes)")
            networksArr.append([
                "countryIndex": tIdx,
                "tag": w.countries.tag[tIdx],
                "name": w.countries.name[tIdx],
                "strength": Int(strength.rounded()),
                "strengthExact": strength,
                "building": building,
                "frozen": frozenDate != nil,
                "frozenUntil": frozenDate.map { "\($0)" } ?? "",
                "monthlyGrowth": growth,
                "diggingBonus": digBonus,
                "discoveryPercent": discRisk * 100.0,
                "fogActive": fogActive,
                "claimBonusPct": claimBonusPct,
                "plotProgressPct": plotProgPct,
                "plotSuccessPct": plotSuccPct,
                "strikes": strikes,
                "opinion": opinion,
                "actions": actionsArr,
            ])
        }

        // 2. Candidate targets for building a new network (war enemies & neighbours first).
        let candidates = w.countries.ids.filter { c in
            c != player
                && !w.provinces(ownedBy: c).isEmpty
                && !SpySystem.isBuildingNetwork(in: w, from: player, in: c)
                && SpySystem.frozenUntil(in: w, from: player, in: c, on: date) == nil
        }.sorted { a, b in
            let wa = w.diplomacy.isAtWar(player, a)
            let wb = w.diplomacy.isAtWar(player, b)
            if wa != wb { return wa }
            let na = w.areNeighbors(player, a)
            let nb = w.areNeighbors(player, b)
            if na != nb { return na }
            return w.countries.name[a.index] < w.countries.name[b.index]
        }

        var candArr: [[String: Any]] = []
        for c in candidates.prefix(60) {
            let techAhead = SpySystem.stealableTechTrack(in: w, from: player, in: c) != nil
            candArr.append([
                "countryIndex": c.index,
                "tag": w.countries.tag[c.index],
                "name": w.countries.name[c.index],
                "isNeighbor": w.areNeighbors(player, c),
                "atWar": w.diplomacy.isAtWar(player, c),
                "opinion": w.diplomacy.opinion(of: c, by: player),
                "techAhead": techAhead,
            ])
        }

        // 3. Suspected foreign networks in player's realm.
        var suspectedArr: [[String: Any]] = []
        for idx in SpySystem.suspectedForeignNetworks(in: w, in: player) {
            let o = w.spies.networks.owner[idx]
            guard o.index >= 0 && o.index < w.countries.count else { continue }
            suspectedArr.append([
                "countryIndex": o.index,
                "tag": w.countries.tag[o.index],
                "name": w.countries.name[o.index],
            ])
            sigParts.append("susp:\(o.index)")
        }

        // 4. Recent espionage incidents targeting the player.
        var incidentsArr: [[String: Any]] = []
        let inc = w.spies.incidents
        for i in stride(from: inc.count - 1, through: 0, by: -1) where inc.victim[i] == player {
            let offName = inc.offender[i].map { w.countries.name[$0.index] } ?? "Unknown"
            incidentsArr.append([
                "date": "\(inc.date[i])",
                "kind": inc.kind[i],
                "offenderName": offName,
                "summary": inc.summary[i],
            ])
            if incidentsArr.count >= 8 { break }
        }
        sigParts.append("inc:\(incidentsArr.count)")

        // 5. Active Espionage Casus Belli held by the player.
        var cbsArr: [[String: Any]] = []
        let cbs = w.spies.espionageCBs
        for i in 0..<cbs.count where cbs.victim[i] == player && cbs.expiry[i] > date {
            let off = cbs.offender[i]
            guard off.index >= 0 && off.index < w.countries.count else { continue }
            cbsArr.append([
                "countryIndex": off.index,
                "tag": w.countries.tag[off.index],
                "name": w.countries.name[off.index],
                "expiry": "\(cbs.expiry[i])",
            ])
            sigParts.append("cb:\(off.index)")
        }

        return [
            "ready": true,
            "signature": sigParts.joined(separator: "|"),
            "activeCount": activeCount,
            "networkCap": cap,
            "spymaster": spymasterDict,
            "networks": networksArr,
            "candidates": candArr,
            "suspectedForeign": suspectedArr,
            "incidents": incidentsArr,
            "espionageCBs": cbsArr,
        ]
    }

    public func startSpyNetwork(targetCountry: Int) -> [String: Any] {
        let res = act(.startSpyNetwork(targetCountry: targetCountry))
        return ["ok": res.ok, "error": res.error ?? ""]
    }

    public func stopSpyNetwork(targetCountry: Int) -> Bool {
        act(.stopSpyNetwork(targetCountry: targetCountry)).ok
    }

    public func performSpyAction(action: String, targetCountry: Int, province: Int, techTrack: Int) -> [String: Any] {
        let res = act(.performSpyAction(action: action, targetCountry: targetCountry, province: province, techTrack: techTrack))
        return [
            "ok": res.ok,
            "caught": res.value == 1,
            "error": res.error ?? "",
        ]
    }

    /// Deterministic showcase state for CI screenshots (`godot_spies.png`, `godot_1280_spies.png`).
    public func setupSpiesShowcaseForSnapshots() {
        guard let session, let player = session.playerCountry else { return }
        let date = session.date
        guard let ven = session.world.countries.id(forTag: "VEN"),
              let hun = session.world.countries.id(forTag: "HUN"),
              let mam = session.world.countries.id(forTag: "MAM") else { return }

        // Ensure clean showcase networks: Venice at 72 (Fog cleared, all 4 actions ready), Hungary at 38.
        session.simulation.world.spies.networks = SpyNetworkTable()
        session.simulation.world.spies.networks.add(owner: player, target: ven, strength: 72.0, building: true, startedDate: date)
        session.simulation.world.spies.networks.add(owner: player, target: hun, strength: 38.0, building: true, startedDate: date)
        // Put Venice ahead in Diplomatic tech so Steal Technology is actionable.
        let pDip = session.simulation.world.tech.level(player, .diplomatic)
        session.simulation.world.tech.setLevel(ven, .diplomatic, pDip + 1)
        // Spymaster digging at Venice for the +25% synergy indicator.
        PlotSystem.setSpymasterDigTarget(&session.simulation.world, country: player, target: ven)
        // Suspected Mamluk spy network in player's realm.
        let mIdx = session.simulation.world.spies.networks.add(owner: mam, target: player, strength: 44.0, building: true, startedDate: date)
        session.simulation.world.spies.networks.suspectedByTarget[mIdx] = true
        // One recent caught incident.
        session.simulation.world.spies.incidents.append(
            victim: player,
            offender: hun,
            kind: "caught_building",
            date: date,
            summary: "Caught Hungary spies building a network (1/2 strikes toward Espionage CB)."
        )
        session.bumpRevision()
    }
}
