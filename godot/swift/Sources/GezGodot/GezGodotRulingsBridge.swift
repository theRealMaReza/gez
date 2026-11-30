import Foundation
import GezCore

// Phase 20.8: ruling systems and formables bridge for Godot screens.

extension GezGodotController {

    /// Picture key for a country's shield: its tag, or the formable's shield
    /// once it has formed one. Unknown tags come back unchanged.
    public func countryShieldKey(tag: String) -> String {
        guard let w = session?.world, let c = w.countries.id(forTag: tag) else { return tag }
        return w.countries.shield[c.index]
    }

    /// Data snapshot for the Holy Roman Empire "Imperial Diet" window (mock-up A).
    public func imperialDietData() -> [String: Any] {
        guard let session else { return ["active": false] }
        let w = session.world
        let date = session.date
        guard let state = RulingEngine.state(w, HRESystem.key) else {
            return ["active": false]
        }

        let player = session.playerCountry
        let playerIsMember = player.map { state.isMember($0) } ?? false
        let playerIsLeader = player != nil && state.leader == player
        let playerFavour = player.map { RulingEngine.countryValue(w, HRESystem.key, "favour", $0) } ?? 0.0
        var out: [String: Any] = [
            "active": state.active,
            "authority": RulingEngine.value(w, HRESystem.key, "authority"),
            "monthlyAuthority": HRESystem.monthlyAuthorityDelta(in: w),
            "memberCount": state.members.count,
            "freeCityCount": state.holders("free_city").count,
            "playerIsMember": playerIsMember,
            "playerIsLeader": playerIsLeader,
            "playerFavour": playerFavour,
            "stage": state.stage,
            "leaguesActive": state.flags.contains("leagues_active"),
            "catholicLeagueCount": state.holders(HRESystem.catholicLeagueRole).count,
            "protestantLeagueCount": state.holders(HRESystem.protestantLeagueRole).count,
        ]

        // Emperor details.
        if let emp = state.leader, emp.index >= 0 && emp.index < w.countries.count {
            let tag = w.countries.tag[emp.index]
            let realm = w.countries.name[emp.index]
            let col = w.countries.color[emp.index]
            let rulerName: String
            if let rid = w.countries.ruler[emp.index], rid.index >= 0 && rid.index < w.people.characters.name.count {
                rulerName = w.people.characters.name[rid.index]
            } else {
                rulerName = "Regency Council"
            }
            let sinceYear = state.leaderSince?.year ?? Scenario1453.startDate.year
            let years = max(1, date.year - sinceYear + (date.year == sinceYear ? 0 : 0))
            out["emperorTag"] = tag
            out["emperorName"] = realm
            out["emperorRuler"] = rulerName
            out["emperorYears"] = years
            out["emperorR"] = Int(col.r)
            out["emperorG"] = Int(col.g)
            out["emperorB"] = Int(col.b)
        } else {
            out["emperorTag"] = ""
            out["emperorName"] = "Vacant"
            out["emperorRuler"] = "Interregnum"
            out["emperorYears"] = 0
            out["emperorR"] = 180
            out["emperorG"] = 140
            out["emperorB"] = 80
        }

        // Religious status line.
        let religiousStatus: String
        if state.flags.contains("catholic_official") {
            religiousStatus = "Catholic Imperial Faith"
        } else if state.flags.contains("protestant_official") {
            religiousStatus = "Protestant Imperial Faith"
        } else if state.flags.contains("religious_peace") {
            religiousStatus = "Peace of Augsburg (Cuius Regio, Eius Religio)"
        } else if state.flags.contains("leagues_active") {
            let cCount = state.holders(HRESystem.catholicLeagueRole).count
            let pCount = state.holders(HRESystem.protestantLeagueRole).count
            religiousStatus = "Religious Leagues Active (Catholic: \(cCount), Protestant: \(pCount))"
        } else {
            religiousStatus = ""
        }
        out["religiousStatus"] = religiousStatus

        // The 7 electors and each elector's current lean.
        let leans = HRESystem.electorLeans(in: w)
        let electors: [[String: Any]] = leans.map { pair in
            let e = pair.elector
            let eTag = w.countries.tag[e.index]
            let eName = w.countries.name[e.index]
            let eCol = w.countries.color[e.index]
            let leanTag = pair.lean.map { w.countries.tag[$0.index] } ?? "—"
            let leanName = pair.lean.map { w.countries.name[$0.index] } ?? "Undecided"
            return [
                "tag": eTag,
                "name": eName,
                "leanTag": leanTag,
                "leanName": leanName,
                "r": Int(eCol.r),
                "g": Int(eCol.g),
                "b": Int(eCol.b),
            ]
        }
        out["electors"] = electors

        // Reichstag reform ladder.
        let next = HRESystem.nextReform(in: w)
        let canEnact = player.map { HRESystem.canEnactNextReform(in: w, by: $0) } ?? false
        let reforms: [[String: Any]] = HRESystem.reforms.map { r in
            let passed = state.flags.contains(r.flag)
            let isNext = (next?.flag == r.flag)
            return [
                "stage": r.stage,
                "flag": r.flag,
                "name": r.name,
                "summary": r.summary,
                "cost": r.cost,
                "passed": passed,
                "isNext": isNext,
                "canEnact": isNext && canEnact,
            ]
        }
        out["reforms"] = reforms

        return out
    }

    /// Enacts the next Reichstag reform if the player is Emperor and has enough Imperial Authority.
    public func enactNextHREReform() -> Bool {
        guard let session, let player = session.playerCountry else { return false }
        return HRESystem.enactNextReform(&session.simulation.world, by: player, date: session.date)
    }

    // MARK: - Formables ("Crowns to claim")

    private func rulingSystemDisplayName(_ key: String, in w: World) -> String {
        if let def = w.rulingRules.system(key) { return def.name }
        switch key {
        case "hre": return "Holy Roman Empire"
        case "shogunate": return "Shogunate"
        case "mandate": return "Mandate of Heaven"
        case "sejm": return "The Sejm"
        case "kurultai": return "The Kurultai"
        case "mandala": return "Mandala"
        default: return key.replacingOccurrences(of: "_", with: " ").capitalized
        }
    }

    private func formatConditionLabel(_ cond: EventCondition, in w: World) -> String {
        switch cond.kind {
        case "owns":
            if let idx = cond.int, idx >= 0 && idx < w.provinces.count {
                return "Owns \(w.provinces.name[idx])"
            }
            if let name = cond.str, !name.isEmpty {
                return "Owns \(name)"
            }
            return "Owns required province"
        case "ruling_active":
            return "\(rulingSystemDisplayName(cond.str ?? "", in: w)) is active"
        case "ruling_member":
            return "Member of \(rulingSystemDisplayName(cond.str ?? "", in: w))"
        case "ruling_leader":
            return "Leader of \(rulingSystemDisplayName(cond.str ?? "", in: w))"
        case "ruling_role":
            let parts = (cond.str ?? "").split(separator: ":", maxSplits: 1).map(String.init)
            if parts.count == 2 {
                let role = parts[1].replacingOccurrences(of: "_", with: " ").capitalized
                return "Holds \(role) in \(rulingSystemDisplayName(parts[0], in: w))"
            }
            return "Holds required office"
        case "ruling_flag":
            let parts = (cond.str ?? "").split(separator: ":", maxSplits: 1).map(String.init)
            let flagKey = parts.count == 2 ? parts[1] : (cond.str ?? "")
            switch flagKey {
            case "tenka_toitsu": return "Tenka Tōitsu proclaimed"
            case "free_election": return "Free Election active"
            case "sejm_reformed": return "Sejm reformed"
            default: return flagKey.replacingOccurrences(of: "_", with: " ").capitalized
            }
        case "not_formed":
            let fid = cond.str ?? ""
            let fname = w.rulingRules.formable(fid)?.name ?? fid
            return "\(fname) not yet formed"
        case "formed", "is_formed":
            let fid = cond.str ?? ""
            let fname = w.rulingRules.formable(fid)?.name ?? fid
            return "\(fname) formed"
        default:
            let base = cond.kind.replacingOccurrences(of: "_", with: " ").capitalized
            if let s = cond.str, !s.isEmpty { return "\(base): \(s)" }
            if let n = cond.int { return "\(base): \(n)" }
            return base
        }
    }

    /// Data snapshot for the "Crowns to claim" formables window (mock-up A).
    public func formablesData() -> [String: Any] {
        guard let session, let player = session.playerCountry else {
            return ["openCount": 0, "canProclaimAny": false, "formables": [[String: Any]]()]
        }
        let w = session.world
        let date = session.date
        let openDefs = FormableSystem.open(w, player, date: date)
        let formedName = FormableSystem.formed(w, player)?.name ?? ""

        var canProclaimAny = false
        var entries: [[String: Any]] = []
        entries.reserveCapacity(openDefs.count)

        for def in openDefs {
            let reqs = FormableSystem.requirements(w, player, def.id, date: date)
            let canForm = FormableSystem.refusal(w, player, def.id, date: date) == nil
            if canForm { canProclaimAny = true }

            var provTotal = 0
            var provHeld = 0
            var metCount = 0
            var reqDicts: [[String: Any]] = []
            reqDicts.reserveCapacity(reqs.count)

            for (cond, met) in reqs {
                if met { metCount += 1 }
                if cond.kind == "owns" {
                    provTotal += 1
                    if met { provHeld += 1 }
                }
                reqDicts.append([
                    "label": formatConditionLabel(cond, in: w),
                    "met": met,
                ])
            }

            let isFarOff = (provTotal >= 2 && provHeld == 0 && !canForm)
            let summary: String
            if canForm {
                summary = provTotal > 0
                    ? "\(provHeld) of \(provTotal) provinces held · ready to proclaim"
                    : "All requirements met · ready to proclaim"
            } else if provTotal > 0 {
                summary = "\(provHeld) of \(provTotal) provinces held"
            } else {
                summary = "\(metCount) of \(reqs.count) requirements met"
            }

            let effSummary = EventSystem.effectSummary(for: def.effects, in: w, country: player)
            entries.append([
                "id": def.id,
                "name": def.name,
                "shield": def.shield,
                "r": Int(def.color.r),
                "g": Int(def.color.g),
                "b": Int(def.color.b),
                "canForm": canForm,
                "provincesHeld": provHeld,
                "provincesTotal": provTotal,
                "metCount": metCount,
                "totalCount": reqs.count,
                "isFarOff": isFarOff,
                "summary": summary,
                "effectSummary": effSummary,
                "requirements": reqDicts,
            ])
        }

        entries.sort { a, b in
            let ca = (a["canForm"] as? Bool) ?? false
            let cb = (b["canForm"] as? Bool) ?? false
            if ca != cb { return ca }
            let fa = (a["isFarOff"] as? Bool) ?? false
            let fb = (b["isFarOff"] as? Bool) ?? false
            if fa != fb { return !fa }
            let ma = Double((a["metCount"] as? Int) ?? 0) / Double(max(1, (a["totalCount"] as? Int) ?? 1))
            let mb = Double((b["metCount"] as? Int) ?? 0) / Double(max(1, (b["totalCount"] as? Int) ?? 1))
            if abs(ma - mb) > 0.0001 { return ma > mb }
            return ((a["name"] as? String) ?? "") < ((b["name"] as? String) ?? "")
        }

        return [
            "playerTag": w.countries.tag[player.index],
            "playerName": w.countries.name[player.index],
            "formedName": formedName,
            "openCount": entries.count,
            "canProclaimAny": canProclaimAny,
            "formables": entries,
        ]
    }

    /// Proclaims the given formable nation for the player if all requirements are met.
    public func proclaimFormable(id: String) -> Bool {
        guard let session, let player = session.playerCountry else { return false }
        let refusal = FormableSystem.form(&session.simulation.world, player, id, date: session.date)
        return refusal == nil
    }

    // MARK: - Japanese Shogunate ("The Bakufu")

    /// Data snapshot for the Japanese Shogunate "The Bakufu" window (mock-up A).
    public func shogunateData() -> [String: Any] {
        guard let session else { return ["active": false, "playerIsMember": false] }
        let w = session.world
        let date = session.date
        guard let state = RulingEngine.state(w, ShogunateSystem.key) else {
            return ["active": false, "playerIsMember": false]
        }

        let player = session.playerCountry
        let playerIsMember = state.active && (player.map { state.isMember($0) } ?? false)
        let playerIsLeader = state.active && player != nil && state.leader == player

        let auth = RulingEngine.value(w, ShogunateSystem.key, "bakufu_authority")
        let monthly = ShogunateSystem.monthlyAuthorityDelta(in: w)
        let sengoku = state.flags.contains("sengoku_active")
        let tenka = state.flags.contains("tenka_toitsu")

        var out: [String: Any] = [
            "active": state.active,
            "playerIsMember": playerIsMember,
            "playerIsLeader": playerIsLeader,
            "authority": auth,
            "monthlyAuthority": monthly,
            "sengokuActive": sengoku,
            "tenkaToitsu": tenka,
        ]

        // Province counts per country.
        var provCount = Array(repeating: 0, count: w.countries.count)
        for o in w.provinces.owner {
            if let o, o.index >= 0 && o.index < provCount.count {
                provCount[o.index] += 1
            }
        }

        // Shogun card.
        if let shogun = state.leader, shogun.index >= 0 && shogun.index < w.countries.count {
            let tag = w.countries.tag[shogun.index]
            let realm = w.countries.name[shogun.index]
            let col = w.countries.color[shogun.index]
            let rulerName: String
            if let rid = w.countries.ruler[shogun.index], rid.index >= 0 && rid.index < w.people.characters.name.count {
                rulerName = w.people.characters.name[rid.index]
            } else {
                rulerName = "Regency Council"
            }
            let sinceYear = state.leaderSince?.year ?? Scenario1453.startDate.year
            let years = max(1, date.year - sinceYear)
            out["shogunTag"] = tag
            out["shogunName"] = realm
            out["shogunRuler"] = rulerName
            out["shogunYears"] = years
            out["shogunR"] = Int(col.r)
            out["shogunG"] = Int(col.g)
            out["shogunB"] = Int(col.b)
        } else {
            out["shogunTag"] = ""
            out["shogunName"] = "Vacant"
            out["shogunRuler"] = "Interregnum"
            out["shogunYears"] = 0
            out["shogunR"] = 180
            out["shogunG"] = 140
            out["shogunB"] = 80
        }

        // Kanrei rotation row (sankanrei houses in rotation order, or strongest loyal shugo fallback).
        let currentKanrei = ShogunateSystem.kanrei(in: w)
        let sankanreiLiving = state.holders("sankanrei").filter { $0 != state.leader && provCount[$0.index] > 0 }
        var rotationList: [CountryID] = []
        if !sankanreiLiving.isEmpty {
            if let cur = currentKanrei, let idx = sankanreiLiving.firstIndex(of: cur) {
                for offset in 0..<sankanreiLiving.count {
                    rotationList.append(sankanreiLiving[(idx + offset) % sankanreiLiving.count])
                }
            } else {
                rotationList = sankanreiLiving
            }
        } else if let cur = currentKanrei, provCount[cur.index] > 0 {
            rotationList = [cur]
        } else {
            let strongest = state.holders("shugo")
                .filter { $0 != state.leader && provCount[$0.index] > 0 }
                .max { RulingEngine.countryValue(w, ShogunateSystem.key, "loyalty", $0) < RulingEngine.countryValue(w, ShogunateSystem.key, "loyalty", $1) }
            if let strongest {
                rotationList = [strongest]
            }
        }

        let roleLabels = ["Kanrei now", "next", "then"]
        var kanreiEntries: [[String: Any]] = []
        for (i, cid) in rotationList.prefix(3).enumerated() {
            let col = w.countries.color[cid.index]
            let isCur = (cid == currentKanrei) || (currentKanrei == nil && i == 0)
            let label: String
            if isCur {
                label = "Kanrei now"
            } else {
                label = i < roleLabels.count ? roleLabels[i] : "then"
            }
            kanreiEntries.append([
                "tag": w.countries.tag[cid.index],
                "name": w.countries.name[cid.index],
                "r": Int(col.r),
                "g": Int(col.g),
                "b": Int(col.b),
                "isCurrent": isCur,
                "status": label,
            ])
        }
        out["kanreiRotation"] = kanreiEntries

        // Kamakura Kubo (Kanto viceroy).
        if let kubo = state.holders("kanto_kubo").first(where: { provCount[$0.index] > 0 }) {
            let col = w.countries.color[kubo.index]
            let stance: String
            if let shogun = state.leader {
                let op = w.diplomacy.opinion(of: shogun, by: kubo)
                if w.diplomacy.isAtWar(kubo, shogun) || op <= -30 {
                    stance = "hostile"
                } else if op >= 20 {
                    stance = "loyal"
                } else {
                    stance = "wavering"
                }
            } else {
                stance = "wavering"
            }
            out["kantoKubo"] = [
                "present": true,
                "tag": w.countries.tag[kubo.index],
                "name": w.countries.name[kubo.index],
                "r": Int(col.r),
                "g": Int(col.g),
                "b": Int(col.b),
                "stance": stance,
            ]
        } else {
            out["kantoKubo"] = ["present": false]
        }

        // Shugo loyalty list, sorted highest loyalty first.
        var shugoList: [[String: Any]] = []
        for s in state.holders("shugo") where s != state.leader && provCount[s.index] > 0 {
            let loy = RulingEngine.countryValue(w, ShogunateSystem.key, "loyalty", s)
            let col = w.countries.color[s.index]
            shugoList.append([
                "tag": w.countries.tag[s.index],
                "name": w.countries.name[s.index],
                "loyalty": loy,
                "provinces": provCount[s.index],
                "r": Int(col.r),
                "g": Int(col.g),
                "b": Int(col.b),
            ])
        }
        shugoList.sort { a, b in
            let la = (a["loyalty"] as? Double) ?? 0
            let lb = (b["loyalty"] as? Double) ?? 0
            if abs(la - lb) > 0.001 { return la > lb }
            return ((a["name"] as? String) ?? "") < ((b["name"] as? String) ?? "")
        }
        out["shugo"] = shugoList

        // Warning strip text.
        if tenka {
            out["warningText"] = "Tenka Tōitsu: the realm is at peace."
        } else if sengoku {
            out["warningText"] = "Sengoku: shugo wars and the March on Kyoto are open."
        } else {
            out["warningText"] = "Sengoku: not yet. Below 25 authority (or the Ōnin War) shugo may fight each other and march on Kyoto."
        }

        return out
    }

    // MARK: - Mandate of Heaven ("The Tributary Court")

    /// Data snapshot for the Mandate of Heaven "The Tributary Court" window (mock-up A).
    public func mandateData() -> [String: Any] {
        guard let session else { return ["active": false, "playerIsMember": false] }
        let w = session.world
        let date = session.date
        guard let state = RulingEngine.state(w, MandateSystem.key) else {
            return ["active": false, "playerIsMember": false]
        }

        let player = session.playerCountry
        let playerIsMember = state.active && (player.map { state.isMember($0) } ?? false)
        let playerIsLeader = state.active && player != nil && state.leader == player

        let mandateVal = RulingEngine.value(w, MandateSystem.key, "mandate")
        let monthly = MandateSystem.monthlyMandateDelta(in: w)
        let tumu = state.flags.contains("tumu_aftermath")
        let crisis = state.flags.contains("mandate_crisis")
        let unguarded = state.flags.contains("unguarded_frontier")
        let zenith = state.stage == 2 && !tumu && !crisis
        let hasKanhePartner = !state.holders("kanhe_partner").isEmpty
        let kanheActive = hasKanhePartner && MandateSystem.isKanheActive(in: w)

        var out: [String: Any] = [
            "active": state.active,
            "playerIsMember": playerIsMember,
            "playerIsLeader": playerIsLeader,
            "mandate": mandateVal,
            "monthlyMandate": monthly,
            "tumuAftermath": tumu,
            "mandateCrisis": crisis,
            "unguardedFrontier": unguarded,
            "celestialZenith": zenith,
            "hasKanhePartner": hasKanhePartner,
            "kanheActive": kanheActive,
        ]

        // Province counts and emperor-bordering check.
        let n = w.countries.count
        var provCount = Array(repeating: 0, count: n)
        var bordersEmperor = Array(repeating: false, count: n)
        for p in 0..<w.provinces.count {
            guard let owner = w.provinces.owner[p], owner.index >= 0 && owner.index < n else { continue }
            provCount[owner.index] += 1
            if owner == state.leader {
                for nb in w.provinces.neighbors[p] {
                    if let nbOwner = w.provinces.owner[nb.index], nbOwner != owner, nbOwner.index >= 0 && nbOwner.index < n {
                        bordersEmperor[nbOwner.index] = true
                    }
                }
            }
        }

        // Son of Heaven card.
        if let emp = state.leader, emp.index >= 0 && emp.index < n {
            let col = w.countries.color[emp.index]
            let rulerName: String
            if let rid = w.countries.ruler[emp.index], rid.index >= 0 && rid.index < w.people.characters.name.count {
                rulerName = w.people.characters.name[rid.index]
            } else {
                rulerName = "Regency Council"
            }
            let sinceYear = state.leaderSince?.year ?? Scenario1453.startDate.year
            out["emperorTag"] = w.countries.tag[emp.index]
            out["emperorName"] = w.countries.name[emp.index]
            out["emperorRuler"] = rulerName
            out["emperorYears"] = max(1, date.year - sinceYear)
            out["emperorR"] = Int(col.r)
            out["emperorG"] = Int(col.g)
            out["emperorB"] = Int(col.b)
        } else {
            out["emperorTag"] = ""
            out["emperorName"] = "Vacant"
            out["emperorRuler"] = "Interregnum"
            out["emperorYears"] = 0
            out["emperorR"] = 180
            out["emperorG"] = 140
            out["emperorB"] = 80
        }

        // Active status chips.
        var chips: [[String: Any]] = []
        if tumu { chips.append(["label": "Tumu aftermath", "good": false]) }
        if crisis { chips.append(["label": "Dynastic crisis", "good": false]) }
        if unguarded { chips.append(["label": "Unguarded frontier", "good": false]) }
        if hasKanhePartner {
            chips.append(["label": kanheActive ? "Kanhe trade active" : "Kanhe suspended", "good": kanheActive])
        }
        if zenith { chips.append(["label": "Celestial Zenith", "good": true]) }
        out["chips"] = chips

        // Tributaries and Tusi (excluding Kanhe partner).
        let tributeRate = RulingEngine.param(w, MandateSystem.key, "tribute_gold_rate", default: 0.04)
        var rows: [[String: Any]] = []
        var tribCount = 0
        var tusiCount = 0
        var totalTribute = 0

        for cid in state.holders("tributary") where cid != state.leader && provCount[cid.index] > 0 {
            tribCount += 1
            let loy = RulingEngine.countryValue(w, MandateSystem.key, "tribute_loyalty", cid)
            let col = w.countries.color[cid.index]
            var refused = false
            var gift = 0
            if let emp = state.leader {
                let op = w.diplomacy.opinion(of: emp, by: cid)
                if w.diplomacy.isAtWar(cid, emp) || op <= -50 {
                    refused = true
                } else {
                    let yearlyIncome = max(0, w.countries.lastMonthlyIncome[cid.index] * 12.0)
                    gift = Int(min(40.0, max(5.0, (yearlyIncome * tributeRate).rounded())))
                    totalTribute += gift
                }
            }
            rows.append([
                "tag": w.countries.tag[cid.index],
                "name": w.countries.name[cid.index],
                "role": "tributary",
                "loyalty": loy,
                "tribute": gift,
                "refused": refused,
                "r": Int(col.r),
                "g": Int(col.g),
                "b": Int(col.b),
            ])
        }

        for cid in state.holders("tusi") where cid != state.leader && provCount[cid.index] > 0 {
            tusiCount += 1
            let loy = RulingEngine.countryValue(w, MandateSystem.key, "tribute_loyalty", cid)
            let col = w.countries.color[cid.index]
            rows.append([
                "tag": w.countries.tag[cid.index],
                "name": w.countries.name[cid.index],
                "role": "tusi",
                "loyalty": loy,
                "tribute": 0,
                "refused": false,
                "r": Int(col.r),
                "g": Int(col.g),
                "b": Int(col.b),
            ])
        }

        rows.sort { a, b in
            let la = (a["loyalty"] as? Double) ?? 0
            let lb = (b["loyalty"] as? Double) ?? 0
            if abs(la - lb) > 0.001 { return la > lb }
            return ((a["name"] as? String) ?? "") < ((b["name"] as? String) ?? "")
        }

        out["tributaryCount"] = tribCount
        out["tusiCount"] = tusiCount
        out["totalTribute"] = totalTribute
        out["tributaries"] = rows

        // Strongest non-tributary steppe/Jurchen neighbour on the northern frontier.
        var bestThreat: CountryID? = nil
        var bestProvs = 0
        for idx in 0..<n where bordersEmperor[idx] && provCount[idx] > 0 {
            let cid = CountryID(idx)
            guard cid != state.leader else { continue }
            if state.hasRole(cid, "tributary") || state.hasRole(cid, "tusi") { continue }
            if let emp = state.leader, w.countries.overlord[idx] == emp { continue }
            guard MandateSystem.isNorthernFrontierThreat(w, cid) else { continue }
            if provCount[idx] > bestProvs {
                bestProvs = provCount[idx]
                bestThreat = cid
            }
        }

        if let threat = bestThreat {
            let col = w.countries.color[threat.index]
            out["frontierThreat"] = [
                "present": true,
                "tag": w.countries.tag[threat.index],
                "name": w.countries.name[threat.index],
                "provinces": bestProvs,
                "r": Int(col.r),
                "g": Int(col.g),
                "b": Int(col.b),
            ]
        } else {
            out["frontierThreat"] = ["present": false]
        }

        let greatWallRebuilt = w.events.firedGlobal.contains("mandate_great_wall_reconstruction") && !tumu
        out["greatWallRebuilt"] = greatWallRebuilt

        // Warning strip: worst active problem or Mandate secure with distance to 40.
        if crisis {
            out["warningText"] = "Dynastic crisis: Mandate below 40 (−12% army quality, −10% tax, +15% stability cost)."
        } else if unguarded {
            out["warningText"] = "Unguarded frontier: a strong non-tributary northern neighbour drains Mandate (−8% army quality)."
        } else if tumu {
            out["warningText"] = "Tumu aftermath: imperial confidence is shaken (−8% army quality, −8% crown power) until the Great Wall is rebuilt or Mandate reaches 65."
        } else {
            let margin = Int(max(0, (mandateVal - 40.0).rounded()))
            out["warningText"] = "Mandate secure: \(margin) above the dynastic crisis line (40)."
        }

        return out
    }
}
