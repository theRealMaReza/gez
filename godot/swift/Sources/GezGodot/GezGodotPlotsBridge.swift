import Foundation
import GezCore

// Phase 23 part 3: Plots & Intrigue screen (pick B) and Judgement event (pick Y) bridge for Godot UI.
// All player actions route through existing PlayerOrders — no new rules here.

extension GezGodotController {

    private func plotPortraitDict(for x: CharacterID, in w: World, date: GameDate) -> [String: Any] {
        let ch = w.people.characters
        guard x.index >= 0 && x.index < ch.count else {
            return ["key": "", "characterIndex": -1, "isAlive": false]
        }
        let cultureIdx = ch.culture[x.index].index
        let cultureFamily = cultureIdx >= 0 && cultureIdx < w.cultures.count ? w.cultures.family[cultureIdx] : ""
        let courtTag = ch.court[x.index].map { w.countries.tag[$0.index] } ?? ""
        let rulesSomewhere = w.countries.ids.contains { w.countries.ruler[$0.index] == x }
        let isHeirAnywhere = w.countries.ids.contains { w.countries.heir[$0.index] == x }
        let portraitRank = rulesSomewhere ? "ruler" : (isHeirAnywhere ? "heir" : (ch.court[x.index] != nil ? "court" : "common"))
        return [
            "characterIndex": x.index,
            "key": ch.key[x.index],
            "cultureFamily": cultureFamily,
            "religion": ch.religion[x.index].rawValue,
            "religionFamily": ch.religion[x.index].family.rawValue,
            "courtTag": courtTag,
            "portraitRank": portraitRank,
            "female": ch.female[x.index],
            "age": ch.age(x, on: date),
            "isAlive": ch.isAlive(x),
            "isRuler": rulesSomewhere,
        ]
    }

    private func characterRoleLabel(for x: CharacterID, in w: World) -> String {
        for c in w.countries.ids {
            if w.countries.ruler[c.index] == x { return "Ruler of \(w.countries.name[c.index])" }
        }
        for c in w.countries.ids {
            if w.countries.heir[c.index] == x { return "Heir of \(w.countries.name[c.index])" }
        }
        for c in w.countries.ids {
            for seat in CouncilSeat.allCases where w.countries.council[c.index][seat.rawValue] == x {
                return "\(seat.displayName) of \(w.countries.name[c.index])"
            }
        }
        let held = VassalSystem.holdings(w, of: x)
        if let first = held.first {
            return "Lord of \(w.provinces.name[first.index])"
        }
        if let court = w.people.characters.court[x.index] {
            return "Courtier of \(w.countries.name[court.index])"
        }
        return "Courtier"
    }

    /// Full snapshot for the Plots screen (pick B) and pending Judgement event (pick Y).
    public func plotsData() -> [String: Any] {
        guard let session, let player = session.playerCountry else {
            return ["ready": false, "signature": "none"]
        }
        let w = session.world
        let date = session.date
        let ch = w.people.characters
        let pIdx = player.index
        let playerRuler = w.countries.ruler[pIdx]

        var sigParts: [String] = ["p:\(pIdx):\(date.ordinal)"]

        // 1. Spymaster status & dig targets.
        let spyChar = w.countries.council[pIdx][CouncilSeat.spymaster.rawValue]
        let spyAlive = spyChar.map { ch.isAlive($0) && !w.intrigue.prisoners.isImprisoned($0) } ?? false
        let spyName = spyAlive ? ch.fullName(spyChar!) : "No Spymaster"
        let spyIntrigue = PlotSystem.spymasterIntrigue(w, for: player)
        let digTarget: CountryID? = pIdx < w.intrigue.spymasterDigTarget.count ? w.intrigue.spymasterDigTarget[pIdx] : nil
        let digTargetIdx = digTarget?.index ?? -1
        let digTargetName = digTarget.map { w.countries.name[$0.index] } ?? ""
        let isGuarding = digTarget == nil
        sigParts.append("spy:\(spyName):\(spyIntrigue):\(digTargetIdx)")

        let spymasterDict: [String: Any] = [
            "hasSpymaster": spyAlive,
            "name": spyName,
            "intrigue": spyIntrigue,
            "digTargetIndex": digTargetIdx,
            "digTargetName": digTargetName,
            "isGuarding": isGuarding,
            "jobLabel": isGuarding ? "Guarding the court" : "Digging at \(digTargetName)",
        ]

        // Eligible foreign courts for Spymaster digging (neighbors first, then living realms).
        var digTargets: [[String: Any]] = []
        let livingForeign = w.countries.ids.filter {
            $0 != player && w.countries.ruler[$0.index] != nil && !w.provinces(ownedBy: $0).isEmpty
        }.sorted { a, b in
            let na = w.areNeighbors(player, a)
            let nb = w.areNeighbors(player, b)
            if na != nb { return na }
            return w.countries.name[a.index] < w.countries.name[b.index]
        }
        for c in livingForeign.prefix(60) {
            digTargets.append([
                "countryIndex": c.index,
                "tag": w.countries.tag[c.index],
                "name": w.countries.name[c.index],
                "isNeighbor": w.areNeighbors(player, c),
            ])
        }

        // 2. Your active plots (led by the player's ruler).
        var yourPlots: [[String: Any]] = []
        if let ruler = playerRuler {
            let indices = PlotSystem.activePlots(in: w, by: ruler)
            let pt = w.intrigue.plots
            for idx in indices {
                let pid = pt.id[idx]
                let kind = pt.kind[idx]
                let target = pt.target[idx]
                let tc = pt.targetCountry[idx]
                let prog = Int(pt.progress[idx].rounded())
                let sec = Int(pt.secrecy[idx].rounded())
                let mProg = PlotSystem.monthlyProgress(w, plotIndex: idx)
                let succ = Int((PlotSystem.successChance(w, plotIndex: idx) * 100.0).rounded())
                let discPct = PlotSystem.monthlyDiscoveryChance(w, plotIndex: idx) * 100.0
                let helpers = pt.helpers[idx].filter { ch.isAlive($0) && !w.intrigue.prisoners.isImprisoned($0) }
                let helperRows: [[String: Any]] = helpers.map { h in
                    [
                        "characterIndex": h.index,
                        "name": ch.fullName(h),
                        "intrigue": ch.skill(h, .intrigue),
                        "portrait": plotPortraitDict(for: h, in: w, date: date),
                    ]
                }
                sigParts.append("yp:\(pid):\(prog):\(sec):\(helpers.count)")
                let monthsLeft = mProg > 0.1 ? Int(ceil(max(0.0, 100.0 - pt.progress[idx]) / mProg)) : 99
                let progTip = "+%.1f%% per month (~%d months left)\nBased on your Intrigue (%d) vs target defence (%d) and %d helper(s)."
                let discTip = kind.isHostile
                    ? String(format: "%.1f%% monthly chance of being discovered.\nDrops by %d per helper recruited.", discPct, Int(PlotModel.helperSecrecyCost))
                    : "Open diplomacy — cannot be punished as a crime."
                let succTip = "Chance the plot succeeds when Progress reaches 100%% (capped at %d%%).\nImproved by higher Intrigue and recruited helpers."
                yourPlots.append([
                    "id": pid,
                    "kind": kind.rawValue,
                    "kindName": kind.displayName,
                    "isHostile": kind.isHostile,
                    "allowsHelpers": kind.allowsHelpers,
                    "targetIndex": target.index,
                    "targetName": ch.fullName(target),
                    "targetCountryIndex": tc.index,
                    "targetCountryName": w.countries.name[tc.index],
                    "targetPortrait": plotPortraitDict(for: target, in: w, date: date),
                    "progress": prog,
                    "monthlyProgress": mProg,
                    "secrecy": sec,
                    "successChance": succ,
                    "monthlyDiscoveryChance": discPct,
                    "progressTip": String(format: progTip, mProg, monthsLeft, ch.skill(ruler, .intrigue), PlotSystem.targetDefense(w, target: target, targetCountry: tc), helpers.count),
                    "secrecyTip": discTip,
                    "successTip": String(format: succTip, Int(PlotModel.maxSuccessChance * 100.0)),
                    "helpers": helperRows,
                ])
            }
        }

        // 3. Suspected plots against you.
        var suspectedRows: [[String: Any]] = []
        let suspIndices = PlotSystem.suspectedPlots(in: w, against: player)
        for idx in suspIndices {
            let pt = w.intrigue.plots
            let pid = pt.id[idx]
            let kind = pt.kind[idx]
            let monthsAgo = max(1, (date.ordinal - pt.startDate[idx].ordinal) / 30)
            let ripeness = max(10, min(90, Int((pt.progress[idx] / 10.0).rounded()) * 10))
            let headline: String
            switch kind {
            case .murder: headline = "A plot against your life"
            case .nobleCoup: headline = "A noble coup is brewing"
            case .claimThrone: headline = "A plot to claim your throne"
            case .blackmail: headline = "Someone is gathering blackmail"
            default: headline = "A \(kind.displayName.lowercased()) plot at court"
            }
            sigParts.append("sp:\(pid):\(ripeness)")
            suspectedRows.append([
                "id": pid,
                "kind": kind.rawValue,
                "kindName": kind.displayName,
                "headline": headline,
                "monthsAgo": monthsAgo,
                "plotterKnown": false,
                "plotterName": "unknown: your spymaster is digging",
                "ripeness": ripeness,
                "isSpymasterGuarding": isGuarding,
            ])
        }

        // 4. Secrets you know (with active hook status).
        var secretRows: [[String: Any]] = []
        let secTable = w.intrigue.secrets
        for i in 0..<secTable.count where !secTable.exposed[i] && secTable.knownBy[i].contains(player) {
            let owner = secTable.owner[i]
            guard ch.isAlive(owner) else { continue }
            let hookID = PlotSystem.activeHook(w, holderCountry: player, on: owner, date: date) ?? -1
            let ownerCountry = ch.court[owner.index] ?? player
            let plottingUs = PlotSystem.isPlottingAgainst(w, character: owner, country: player)
            sigParts.append("sec:\(secTable.id[i]):\(hookID)")
            secretRows.append([
                "id": secTable.id[i],
                "ownerIndex": owner.index,
                "ownerName": ch.fullName(owner),
                "ownerCountryIndex": ownerCountry.index,
                "ownerPortrait": plotPortraitDict(for: owner, in: w, date: date),
                "kind": secTable.kind[i].rawValue,
                "kindName": secTable.kind[i].displayName,
                "hasActiveHook": hookID > 0,
                "hookID": hookID,
                "hookGoldAmount": Int(PlotModel.hookGoldDemand),
                "targetPlottingAgainstUs": plottingUs,
            ])
        }

        // 5. Prisoners & exiles.
        var prisonerExileRows: [[String: Any]] = []
        let pris = w.intrigue.prisoners
        for i in 0..<pris.count where pris.active[i] && pris.jailer[i] == player {
            let c = pris.character[i]
            guard ch.isAlive(c) else { continue }
            sigParts.append("pr:\(c.index)")
            prisonerExileRows.append([
                "isPrisoner": true,
                "characterIndex": c.index,
                "name": ch.fullName(c),
                "portrait": plotPortraitDict(for: c, in: w, date: date),
                "detail": "in your dungeon since \(pris.imprisonedDate[i].year)",
                "reason": pris.reason[i],
            ])
        }
        let ex = w.intrigue.exiles
        for i in 0..<ex.count where ex.fromCountry[i] == player {
            let c = ex.character[i]
            let hostName = ex.hostCountry[i].map { w.countries.name[$0.index] } ?? "abroad"
            sigParts.append("ex:\(c.index)")
            prisonerExileRows.append([
                "isPrisoner": false,
                "characterIndex": c.index,
                "name": ch.fullName(c),
                "portrait": plotPortraitDict(for: c, in: w, date: date),
                "detail": "exiled to \(hostName) since \(ex.exiledDate[i].year)",
                "reason": ex.reason[i],
            ])
        }

        // 6. Plot kinds & target list for "Start a plot...".
        let plotKinds: [[String: Any]] = [
            ["key": PlotKind.murder.rawValue, "name": PlotKind.murder.displayName, "requirement": "Any living character"],
            ["key": PlotKind.claimThrone.rawValue, "name": PlotKind.claimThrone.displayName, "requirement": "Foreign ruler (grants Succession CB)"],
            ["key": PlotKind.nobleCoup.rawValue, "name": PlotKind.nobleCoup.displayName, "requirement": "Any realm's ruler"],
            ["key": PlotKind.sway.rawValue, "name": PlotKind.sway.displayName, "requirement": "Improves opinion & favour"],
            ["key": PlotKind.seduce.rawValue, "name": PlotKind.seduce.displayName, "requirement": "Strong opinion boost (creates affair secret)"],
            ["key": PlotKind.blackmail.rawValue, "name": PlotKind.blackmail.displayName, "requirement": "Requires a known secret on target (grants Hook)"],
        ]

        var plotTargets: [[String: Any]] = []
        var seenTargets = Set<CharacterID>()
        func addTarget(_ x: CharacterID, country c: CountryID, isForeignRuler: Bool) {
            guard ch.isAlive(x), x != playerRuler, seenTargets.insert(x).inserted else { return }
            let hasSec = !PlotSystem.knownSecrets(w, of: x, knownBy: player).isEmpty
            plotTargets.append([
                "characterIndex": x.index,
                "name": ch.fullName(x),
                "countryIndex": c.index,
                "countryName": w.countries.name[c.index],
                "role": characterRoleLabel(for: x, in: w),
                "isForeignRuler": isForeignRuler,
                "hasKnownSecret": hasSec,
            ])
        }
        // Known secret owners first (so blackmail targets are easy to find).
        for i in 0..<secTable.count where !secTable.exposed[i] && secTable.knownBy[i].contains(player) {
            let x = secTable.owner[i]
            let c = ch.court[x.index] ?? player
            addTarget(x, country: c, isForeignRuler: c != player && w.countries.ruler[c.index] == x)
        }
        // Own vassals & council & heir.
        for v in VassalSystem.vassals(w, of: player) { addTarget(v, country: player, isForeignRuler: false) }
        for seat in CouncilSeat.allCases {
            if let m = w.countries.council[pIdx][seat.rawValue] { addTarget(m, country: player, isForeignRuler: false) }
        }
        if let h = w.countries.heir[pIdx] { addTarget(h, country: player, isForeignRuler: false) }
        // Foreign rulers (neighbors first).
        for c in livingForeign.prefix(60) {
            if let r = w.countries.ruler[c.index] { addTarget(r, country: c, isForeignRuler: true) }
        }

        // 7. Pending "Plot uncovered" Judgement event (pick Y).
        let pendingDict = pendingPlotDiscoveryData()
        if boolVal(pendingDict["hasPending"]) {
            sigParts.append("disc:\(pendingDict["id"] ?? -1)")
        }

        return [
            "ready": true,
            "playerCountryIndex": pIdx,
            "playerRulerIndex": playerRuler?.index ?? -1,
            "playerTreasury": Int(w.countries.treasury[pIdx]),
            "maxPlots": PlotModel.maxPlotsPerPlotter,
            "bribeCost": Int(PlotModel.bribeGoldCost),
            "spymaster": spymasterDict,
            "digTargets": digTargets,
            "yourPlots": yourPlots,
            "suspectedAgainstYou": suspectedRows,
            "knownSecrets": secretRows,
            "prisonersAndExiles": prisonerExileRows,
            "plotKinds": plotKinds,
            "plotTargets": plotTargets,
            "pendingDiscovery": pendingDict,
            "isMultiplayer": session.isMultiplayer,
            "signature": sigParts.joined(separator: "|"),
        ]
    }

    private func boolVal(_ v: Any?) -> Bool {
        (v as? Bool) ?? false
    }

    /// Pending "Plot uncovered" discovery awaiting the player's judgement (pick Y).
    public func pendingPlotDiscoveryData() -> [String: Any] {
        guard let session, let player = session.playerCountry else {
            return ["hasPending": false]
        }
        let w = session.world
        guard let disc = w.intrigue.pendingDiscoveries.first(where: { $0.victimCountry == player }) else {
            return ["hasPending": false]
        }
        let ch = w.people.characters
        let date = session.date
        let spyName = w.countries.council[player.index][CouncilSeat.spymaster.rawValue].map { ch.fullName($0) } ?? "Your Spymaster"
        let plotterName = ch.fullName(disc.plotter)
        let victimName = ch.fullName(disc.victim)
        let plotterRole = characterRoleLabel(for: disc.plotter, in: w)
        let plotProgress: Int
        if let pIdx = w.intrigue.plots.index(ofPlotID: disc.plotID) {
            plotProgress = Int(w.intrigue.plots.progress[pIdx].rounded())
        } else {
            plotProgress = 50
        }
        let headline: String
        switch disc.plotKind {
        case .murder: headline = "A plot against your life is uncovered"
        case .nobleCoup: headline = "A noble coup against your throne is uncovered"
        case .claimThrone: headline = "A forged claim to your throne is uncovered"
        case .blackmail: headline = "A blackmail scheme against your court is uncovered"
        default: headline = "A \(disc.plotKind.displayName.lowercased()) plot is uncovered"
        }
        let story = "\(spyName)'s agents seized coded letters linking \(plotterName) to the \(disc.plotKind.displayName.lowercased()) plot against \(victimName)."

        let helperRows: [[String: Any]] = disc.helpers.map { h in
            [
                "characterIndex": h.index,
                "name": ch.fullName(h),
                "portrait": plotPortraitDict(for: h, in: w, date: date),
            ]
        }

        let sameRealm = disc.plotterCountry == disc.victimCountry
        let hasVassalLand = !VassalSystem.holdings(w, of: disc.plotter).filter { w.provinces.owner[$0.index] == player }.isEmpty

        // Effects derived directly from PlotModel.
        let imprisonRed: [String] = sameRealm ? [] : ["family / realm −10"]
        let imprisonNeutral: [String] = hasVassalLand ? ["revokes vassal land"] : ["locked in dungeon"]
        let executeGreen: [String] = ["+\(Int(PlotModel.executePrestigeGain)) prestige"]
        let executeRed: [String] = ["family \(PlotModel.executeDynastyOpinion) · just/kind \(PlotModel.executeKindJustFavour)"]
        let exileNeutral: [String] = ["loses titles, gold"]
        let exileRed: [String] = ["family \(PlotModel.exileFamilyOpinion)"]
        let forgiveGreen: [String] = ["+\(Int(PlotModel.forgivePrestigeGain)) prestige · opinion +\(PlotModel.forgiveOpinionGain)"]
        let forgiveNeutral: [String] = ["may plot again"]

        let punishments: [[String: Any]] = [
            [
                "key": PlotPunishment.imprison.rawValue,
                "label": PlotPunishment.imprison.displayName.uppercased(),
                "green": [String](),
                "neutral": imprisonNeutral,
                "red": imprisonRed,
            ],
            [
                "key": PlotPunishment.execute.rawValue,
                "label": PlotPunishment.execute.displayName.uppercased(),
                "green": executeGreen,
                "neutral": [String](),
                "red": executeRed,
            ],
            [
                "key": PlotPunishment.exile.rawValue,
                "label": PlotPunishment.exile.displayName.uppercased(),
                "green": [String](),
                "neutral": exileNeutral,
                "red": exileRed,
            ],
            [
                "key": PlotPunishment.forgive.rawValue,
                "label": PlotPunishment.forgive.displayName.uppercased(),
                "green": forgiveGreen,
                "neutral": forgiveNeutral,
                "red": [String](),
            ],
        ]

        return [
            "hasPending": true,
            "id": disc.id,
            "plotID": disc.plotID,
            "plotKind": disc.plotKind.rawValue,
            "plotKindName": disc.plotKind.displayName,
            "headline": headline,
            "storyLine": story,
            "progress": plotProgress,
            "victimName": victimName,
            "victimPortrait": plotPortraitDict(for: disc.victim, in: w, date: date),
            "plotterIndex": disc.plotter.index,
            "plotterName": plotterName,
            "plotterRole": plotterRole,
            "plotterPortrait": plotPortraitDict(for: disc.plotter, in: w, date: date),
            "helpers": helperRows,
            "punishments": punishments,
            "isMultiplayer": session.isMultiplayer,
        ]
    }

    /// Eligible helper candidates for `plotID`, with acceptance score/chance under `bribe` and `useHook`.
    public func plotHelperCandidates(plotID: Int, bribe: Bool, useHook: Bool) -> [String: Any] {
        guard let session, let player = session.playerCountry else {
            return ["ok": false, "candidates": []]
        }
        let w = session.world
        guard let idx = w.intrigue.plots.index(ofPlotID: plotID),
              w.intrigue.plots.active[idx],
              w.intrigue.plots.plotterCountry[idx] == player else {
            return ["ok": false, "candidates": []]
        }
        let ch = w.people.characters
        let date = session.date
        let plotter = w.intrigue.plots.plotter[idx]
        let target = w.intrigue.plots.target[idx]
        let targetCountry = w.intrigue.plots.targetCountry[idx]
        let existing = Set(w.intrigue.plots.helpers[idx])

        var pool: [CharacterID] = []
        var seen = Set<CharacterID>()
        func addCand(_ x: CharacterID) {
            guard x != plotter, x != target, !existing.contains(x),
                  ch.isAlive(x), !w.intrigue.prisoners.isImprisoned(x),
                  ch.age(x, on: date) >= CharacterSystem.adultAge,
                  seen.insert(x).inserted else { return }
            pool.append(x)
        }
        for v in VassalSystem.vassals(w, of: targetCountry) { addCand(v) }
        for seat in CouncilSeat.allCases {
            if let m = w.countries.council[targetCountry.index][seat.rawValue] { addCand(m) }
        }
        for x in ch.ids where ch.court[x.index] == targetCountry || ch.court[x.index] == player {
            addCand(x)
            if pool.count >= 40 { break }
        }

        let scored: [(CharacterID, Int, Bool)] = pool.map { c in
            let hasHook = PlotSystem.activeHook(w, holderCountry: player, on: c, date: date) != nil
            let s = PlotSystem.helperAcceptance(w, plotIndex: idx, candidate: c, bribe: bribe, useHook: useHook && hasHook, date: date)
            return (c, s, hasHook)
        }.sorted { a, b in
            if a.1 != b.1 { return a.1 > b.1 }
            return ch.skill(a.0, .intrigue) > ch.skill(b.0, .intrigue)
        }

        let rows: [[String: Any]] = scored.prefix(20).map { (c, score, hasHook) in
            [
                "characterIndex": c.index,
                "name": ch.fullName(c),
                "role": characterRoleLabel(for: c, in: w),
                "intrigue": ch.skill(c, .intrigue),
                "portrait": plotPortraitDict(for: c, in: w, date: date),
                "acceptance": score,
                "willAccept": score > 0,
                "hasHook": hasHook,
            ]
        }

        return [
            "ok": true,
            "plotID": plotID,
            "bribeCost": Int(PlotModel.bribeGoldCost),
            "canAffordBribe": w.countries.treasury[player.index] >= PlotModel.bribeGoldCost,
            "candidates": rows,
        ]
    }

    // MARK: - Actions (all routed through existing PlayerOrders)

    @discardableResult
    public func startPlot(kind: String, target: Int, targetCountry: Int) -> [String: Any] {
        let res = act(.startPlot(kind: kind, target: target, targetCountry: targetCountry))
        return ["ok": res.ok, "reason": res.reason, "plotID": res.value]
    }

    @discardableResult
    public func abandonPlot(plotID: Int) -> Bool {
        act(.abandonPlot(plotID: plotID)).ok
    }

    @discardableResult
    public func invitePlotHelper(plotID: Int, helper: Int, bribe: Bool, useHook: Bool) -> [String: Any] {
        let res = act(.invitePlotHelper(plotID: plotID, helper: helper, bribe: bribe, useHook: useHook))
        return ["ok": res.ok, "reason": res.reason]
    }

    @discardableResult
    public func setSpymasterDig(targetCountry: Int) -> Bool {
        act(.setSpymasterDig(targetCountry: targetCountry)).ok
    }

    @discardableResult
    public func usePlotHook(hookID: Int, use: String, plotID: Int) -> [String: Any] {
        let res = act(.useHook(hookID: hookID, use: use, plotID: plotID))
        return ["ok": res.ok, "reason": res.reason]
    }

    @discardableResult
    public func resolvePlotDiscovery(discoveryID: Int, punishment: String) -> [String: Any] {
        let res = act(.resolvePlotDiscovery(discoveryID: discoveryID, punishment: punishment))
        return ["ok": res.ok, "reason": res.reason]
    }

    // MARK: - CI Snapshot Showcase Helper (capture_snapshots.gd only)

    /// Populates realistic plots on both sides, secrets, a prisoner, and optionally a pending
    /// judgement event so CI screenshots match mock-ups B and Y deterministically.
    public func setupPlotsShowcaseForSnapshots(withJudgement: Bool) {
        guard let session, let player = session.playerCountry else { return }
        var w = session.simulation.world
        let date = session.date
        guard let playerRuler = w.countries.ruler[player.index] else { return }

        let hun = w.countries.id(forTag: "HUN") ?? w.countries.ids.first(where: { $0 != player && w.countries.ruler[$0.index] != nil })!
        let pap = w.countries.id(forTag: "PAP") ?? w.countries.ids.last(where: { $0 != player && $0 != hun && w.countries.ruler[$0.index] != nil })!

        // Clear any prior showcase state cleanly.
        w.intrigue = IntrigueState()
        w.intrigue.resize(countries: w.countries.count)

        // 1. Two active plots by the player: Murder on HUN's ruler (62% progress, helpers) + Sway on PAP's ruler (24%).
        if let hunRuler = w.countries.ruler[hun.index] {
            let res = PlotSystem.startPlot(&w, kind: .murder, plotter: playerRuler, plotterCountry: player, target: hunRuler, targetCountry: hun, date: date)
            if let pid = res.plotID, let idx = w.intrigue.plots.index(ofPlotID: pid) {
                w.intrigue.plots.progress[idx] = 62.0
                w.intrigue.plots.secrecy[idx] = 64.0
                let helpers = w.people.characters.ids.filter {
                    w.people.characters.isAlive($0) && $0 != playerRuler && $0 != hunRuler && w.people.characters.court[$0.index] == player
                }.prefix(3)
                w.intrigue.plots.helpers[idx] = Array(helpers)
            }
        }
        if let papRuler = w.countries.ruler[pap.index] {
            let res = PlotSystem.startPlot(&w, kind: .sway, plotter: playerRuler, plotterCountry: player, target: papRuler, targetCountry: pap, date: date)
            if let pid = res.plotID, let idx = w.intrigue.plots.index(ofPlotID: pid) {
                w.intrigue.plots.progress[idx] = 24.0
                w.intrigue.plots.secrecy[idx] = 85.0
            }
        }

        // 2. One suspected hostile plot against the player (40% ripeness).
        let courtChars = w.people.characters.ids.filter {
            w.people.characters.isAlive($0) && $0 != playerRuler && w.people.characters.court[$0.index] == player
        }
        let plotter = courtChars.first ?? w.countries.ruler[hun.index]!
        let againstStart = GameDate(year: date.year, month: max(1, date.month - 2), day: 1)
        let againstRes = PlotSystem.startPlot(&w, kind: .murder, plotter: plotter, plotterCountry: player, target: playerRuler, targetCountry: player, date: againstStart)
        if let pid = againstRes.plotID, let idx = w.intrigue.plots.index(ofPlotID: pid) {
            w.intrigue.plots.progress[idx] = 40.0
            w.intrigue.plots.suspectedByTarget[idx] = true
        }

        // 3. Two known secrets + an active hook + one prisoner.
        let sec1ID = PlotSystem.addSecret(&w, owner: plotter, kind: .conspirator, knownBy: [player], date: date)
        let hookID = w.intrigue.nextHookID
        w.intrigue.nextHookID += 1
        w.intrigue.hooks.add(
            id: hookID,
            holder: playerRuler,
            holderCountry: player,
            target: plotter,
            secretID: sec1ID,
            expiry: GameDate(year: date.year + 10, month: date.month, day: date.day)
        )
        if let secondChar = courtChars.dropFirst().first {
            PlotSystem.addSecret(&w, owner: secondChar, kind: .embezzler, knownBy: [player], date: date)
        }
        if let thirdChar = courtChars.dropFirst(2).first {
            w.intrigue.prisoners.imprison(thirdChar, by: player, date: GameDate(year: 1452, month: 4, day: 1), reason: "Plotted treason")
        }

        // 4. Optional pending Judgement discovery (pick Y).
        if withJudgement {
            let helpers = Array(courtChars.dropFirst().prefix(2))
            let discID = w.intrigue.nextDiscoveryID
            w.intrigue.nextDiscoveryID += 1
            let plotID = againstRes.plotID ?? 1
            if let idx = w.intrigue.plots.index(ofPlotID: plotID) {
                w.intrigue.plots.progress[idx] = 71.0
            }
            w.intrigue.pendingDiscoveries.append(
                PendingPlotDiscovery(
                    id: discID,
                    plotID: plotID,
                    plotKind: .murder,
                    plotter: plotter,
                    plotterCountry: player,
                    victim: playerRuler,
                    victimCountry: player,
                    helpers: helpers,
                    discoveredDate: date
                )
            )
        }

        session.simulation.world = w
    }
}
