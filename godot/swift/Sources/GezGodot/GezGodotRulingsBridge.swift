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
        case "owns_or_personal_union":
            if let idx = cond.int, idx >= 0 && idx < w.provinces.count {
                return "Owns or unites \(w.provinces.name[idx])"
            }
            if let name = cond.str, !name.isEmpty {
                return "Owns or unites \(name)"
            }
            return "Owns or unites required province"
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
                if cond.kind == "owns" || cond.kind == "owns_or_personal_union" {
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

    // MARK: - Polish-Lithuanian Sejm ("The Sejm")

    /// Data snapshot for the Sejm "The Sejm" window (mock-up A with mock-up B's 100-seat chamber).
    public func sejmData() -> [String: Any] {
        guard let session else { return ["active": false, "playerIsMember": false] }
        let w = session.world
        let date = session.date
        guard let state = RulingEngine.state(w, SejmSystem.key) else {
            return ["active": false, "playerIsMember": false]
        }

        let player = session.playerCountry
        let playerIsMember = state.active && (player.map { state.isMember($0) } ?? false)
        let playerIsLeader = state.active && player != nil && state.leader == player

        let goldenLiberty = RulingEngine.value(w, SejmSystem.key, "golden_liberty")
        let libertyDelta = SejmSystem.monthlyGoldenLibertyDelta(in: w)
        let cohesion = RulingEngine.value(w, SejmSystem.key, "crown_cohesion")
        let cohesionDelta = SejmSystem.monthlyCohesionDelta(in: w)
        let freeElection = SejmSystem.isFreeElectionActive(in: w)
        let vetoRisk = SejmSystem.isLiberumVetoAtRisk(in: w)
        let reformed = state.flags.contains("sejm_reformed")

        let stageText: String
        if reformed {
            stageText = "Reformed Sejm · constitutional monarchy"
        } else if vetoRisk {
            stageText = "Liberum Veto risk"
        } else if freeElection {
            stageText = "Free Election · Wolna Elekcja"
        } else {
            stageText = "Jagiellonian Sejm · heirs strongly favoured"
        }

        var out: [String: Any] = [
            "active": state.active,
            "playerIsMember": playerIsMember,
            "playerIsLeader": playerIsLeader,
            "goldenLiberty": goldenLiberty,
            "monthlyGoldenLiberty": libertyDelta,
            "crownCohesion": cohesion,
            "monthlyCrownCohesion": cohesionDelta,
            "freeElection": freeElection,
            "liberumVetoRisk": vetoRisk,
            "sejmReformed": reformed,
            "stageText": stageText,
        ]

        let n = w.countries.count

        // King card.
        var unionLine = ""
        if let king = state.leader, king.index >= 0 && king.index < n {
            let col = w.countries.color[king.index]
            let rulerID = w.countries.ruler[king.index]
            let rulerName: String
            if let rid = rulerID, rid.index >= 0 && rid.index < w.people.characters.name.count {
                rulerName = w.people.characters.name[rid.index]
            } else {
                rulerName = "Interregnum"
            }
            if let gd = state.holders("grand_duchy").first,
               gd != king,
               gd.index >= 0 && gd.index < n,
               rulerID != nil && w.countries.ruler[gd.index] == rulerID {
                unionLine = "also Grand Duke of \(w.countries.name[gd.index])"
            }
            let sinceYear = state.leaderSince?.year ?? Scenario1453.startDate.year
            out["kingTag"] = w.countries.tag[king.index]
            out["kingName"] = w.countries.name[king.index]
            out["kingRuler"] = rulerName
            out["kingYears"] = max(1, date.year - sinceYear)
            out["kingUnionLine"] = unionLine
            out["kingR"] = Int(col.r)
            out["kingG"] = Int(col.g)
            out["kingB"] = Int(col.b)
        } else {
            out["kingTag"] = ""
            out["kingName"] = "Vacant"
            out["kingRuler"] = "Interregnum"
            out["kingYears"] = 0
            out["kingUnionLine"] = ""
            out["kingR"] = 180
            out["kingG"] = 140
            out["kingB"] = 80
        }

        // Crown lands row: leader ("Crown"), grand_duchy ("Grand Duchy"), crown_vassal ("Fief").
        var lands: [[String: Any]] = []
        var seen = Set<CountryID>()
        if let king = state.leader, king.index >= 0 && king.index < n {
            let col = w.countries.color[king.index]
            lands.append([
                "tag": w.countries.tag[king.index],
                "name": w.countries.name[king.index],
                "role": "Crown",
                "r": Int(col.r), "g": Int(col.g), "b": Int(col.b),
            ])
            seen.insert(king)
        }
        for gd in state.holders("grand_duchy") where !seen.contains(gd) && gd.index >= 0 && gd.index < n {
            let col = w.countries.color[gd.index]
            lands.append([
                "tag": w.countries.tag[gd.index],
                "name": w.countries.name[gd.index],
                "role": "Grand Duchy",
                "r": Int(col.r), "g": Int(col.g), "b": Int(col.b),
            ])
            seen.insert(gd)
        }
        for fv in state.holders("crown_vassal") where !seen.contains(fv) && fv.index >= 0 && fv.index < n {
            let col = w.countries.color[fv.index]
            lands.append([
                "tag": w.countries.tag[fv.index],
                "name": w.countries.name[fv.index],
                "role": "Fief",
                "r": Int(col.r), "g": Int(col.g), "b": Int(col.b),
            ])
            seen.insert(fv)
        }
        out["crownLands"] = lands

        // Next royal election candidates (up to 5, domestic heir first, then foreign patrons by support).
        let fetchedCands = SejmSystem.electionCandidates(in: w)
        var rawCands: [CountryID] = []
        if let king = state.leader, fetchedCands.contains(king) {
            rawCands.append(king)
        }
        let foreignSorted = fetchedCands
            .filter { $0 != state.leader }
            .sorted { a, b in
                let sa = RulingEngine.countryValue(w, SejmSystem.key, "foreign_support", a)
                let sb = RulingEngine.countryValue(w, SejmSystem.key, "foreign_support", b)
                if abs(sa - sb) > 0.001 { return sa > sb }
                return w.countries.name[a.index] < w.countries.name[b.index]
            }
        rawCands.append(contentsOf: foreignSorted.prefix(max(0, 5 - rawCands.count)))
        var supports: [Double] = []
        for cid in rawCands {
            let sup = max(1.0, RulingEngine.countryValue(w, SejmSystem.key, "foreign_support", cid))
            supports.append(sup)
        }
        let totalSup = max(1.0, supports.reduce(0, +))
        // Largest-remainder rounding to exactly 100 seats.
        var exactShares = supports.map { ($0 / totalSup) * 100.0 }
        var seatCounts = exactShares.map { Int(floor($0)) }
        let remainder = 100 - seatCounts.reduce(0, +)
        if !rawCands.isEmpty && remainder > 0 {
            let order = exactShares.indices.sorted { (exactShares[$0] - Double(seatCounts[$0])) > (exactShares[$1] - Double(seatCounts[$1])) }
            for idx in order.prefix(remainder) {
                seatCounts[idx] += 1
            }
        } else if rawCands.isEmpty {
            exactShares = []
        }

        var candDicts: [[String: Any]] = []
        var foreignPatrons: [String] = []
        for (i, cid) in rawCands.enumerated() {
            let col = w.countries.color[cid.index]
            let isDomestic = (cid == state.leader)
            let cTag = w.countries.tag[cid.index]
            let cName = w.countries.name[cid.index]
            var label = cName
            if isDomestic {
                if let hid = w.countries.heir[cid.index], hid.index >= 0 && hid.index < w.people.characters.name.count {
                    label = "\(w.people.characters.name[hid.index]) (heir)"
                } else {
                    label = "\(cName) (heir)"
                }
            } else {
                if let rid = w.countries.ruler[cid.index],
                   rid.index >= 0 && rid.index < w.people.characters.dynasty.count,
                   let dName = w.people.characters.dynasty[rid.index],
                   !dName.isEmpty {
                    label = "\(dName) (\(cTag))"
                }
                foreignPatrons.append("\(cName) (\(cTag))")
            }
            candDicts.append([
                "tag": cTag,
                "name": label,
                "patronName": cName,
                "isHeir": isDomestic,
                "support": supports[i],
                "seats": i < seatCounts.count ? seatCounts[i] : 0,
                "r": Int(col.r), "g": Int(col.g), "b": Int(col.b),
            ])
        }
        out["candidates"] = candDicts
        if freeElection {
            out["electionNote"] = foreignPatrons.isEmpty
                ? "Free Election active · no foreign patrons yet."
                : "Foreign patrons: " + foreignPatrons.joined(separator: ", ")
        } else {
            out["electionNote"] = "Foreign candidates open with the Free Election."
        }

        // Warning strip.
        if reformed {
            out["warningText"] = "Sejm reformed: the veto is gone."
        } else if vetoRisk {
            out["warningText"] = "Liberum Veto risk: each year the Sejm may break up."
        } else {
            out["warningText"] = "Liberum Veto risk: none yet. At 75 Golden Liberty one deputy can break up the Sejm."
        }

        return out
    }

    // MARK: - Steppe Kurultai ("The Kurultai")

    /// Data snapshot for the Steppe Kurultai "The Kurultai" window (mock-up A).
    public func kurultaiData() -> [String: Any] {
        guard let session else { return ["active": false, "playerIsMember": false] }
        let w = session.world
        guard let state = RulingEngine.state(w, KurultaiSystem.key) else {
            return ["active": false, "playerIsMember": false]
        }

        let player = session.playerCountry
        let playerIsMember = state.active && (player.map { state.isMember($0) } ?? false)
        let playerIsLeader = state.active && player != nil && state.leader == player

        let auth = RulingEngine.value(w, KurultaiSystem.key, "khaganate_authority")
        let monthly = KurultaiSystem.monthlyKhaganateAuthorityDelta(in: w)
        let usurped = state.flags.contains("usurped_khaganate")

        var out: [String: Any] = [
            "active": state.active,
            "playerIsMember": playerIsMember,
            "playerIsLeader": playerIsLeader,
            "authority": auth,
            "monthlyAuthority": monthly,
            "usurped": usurped,
        ]

        let n = w.countries.count
        var provCount = Array(repeating: 0, count: n)
        for o in w.provinces.owner {
            if let o, o.index >= 0 && o.index < n { provCount[o.index] += 1 }
        }

        // Khagan card.
        var isPuppet = false
        var realPowerLine = ""
        if let khagan = state.leader, khagan.index >= 0 && khagan.index < n {
            let col = w.countries.color[khagan.index]
            let rid = w.countries.ruler[khagan.index]
            let rulerName: String
            let dynastyName: String
            if let rid, rid.index >= 0 && rid.index < w.people.characters.name.count {
                rulerName = w.people.characters.name[rid.index]
                dynastyName = (rid.index < w.people.characters.dynasty.count ? w.people.characters.dynasty[rid.index] : nil) ?? ""
            } else {
                rulerName = "Interregnum"
                dynastyName = ""
            }
            let isChinggisid = state.hasRole(khagan, "altan_urugh")
            isPuppet = state.hasRole(khagan, "puppet_khan")

            if usurped {
                realPowerLine = "Usurper: not of the Golden Lineage"
            } else if isPuppet, let overlord = w.countries.overlord[khagan.index], overlord.index >= 0 && overlord.index < n {
                let ovName = w.countries.name[overlord.index]
                let ovTag = w.countries.tag[overlord.index]
                let ovRuler: String
                if let orid = w.countries.ruler[overlord.index], orid.index >= 0 && orid.index < w.people.characters.name.count {
                    ovRuler = w.people.characters.name[orid.index]
                } else {
                    ovRuler = "Taishi"
                }
                realPowerLine = "Real power: \(ovRuler) of the \(ovName) (\(ovTag))"
            }

            out["khaganTag"] = w.countries.tag[khagan.index]
            out["khaganName"] = w.countries.name[khagan.index]
            out["khaganRuler"] = rulerName
            out["khaganDynasty"] = dynastyName
            out["khaganIsChinggisid"] = isChinggisid
            out["khaganIsPuppet"] = isPuppet
            out["realPowerLine"] = realPowerLine
            out["khaganR"] = Int(col.r)
            out["khaganG"] = Int(col.g)
            out["khaganB"] = Int(col.b)
        } else {
            out["khaganTag"] = ""
            out["khaganName"] = "Vacant"
            out["khaganRuler"] = "Interregnum"
            out["khaganDynasty"] = ""
            out["khaganIsChinggisid"] = false
            out["khaganIsPuppet"] = false
            out["realPowerLine"] = ""
            out["khaganR"] = 180
            out["khaganG"] = 140
            out["khaganB"] = 80
        }

        // The hordes (sorted by kurultai_legitimacy descending).
        let livingMembers = state.members.filter { $0.index >= 0 && $0.index < n && provCount[$0.index] > 0 }
        var hordes: [[String: Any]] = []
        for m in livingMembers {
            let col = w.countries.color[m.index]
            let leg = RulingEngine.countryValue(w, KurultaiSystem.key, "kurultai_legitimacy", m)
            let isAltan = state.hasRole(m, "altan_urugh")
            hordes.append([
                "tag": w.countries.tag[m.index],
                "name": w.countries.name[m.index],
                "isChinggisid": isAltan,
                "bloodlineTag": isAltan ? "Altan Urugh" : "Taishi",
                "legitimacy": leg,
                "provinces": provCount[m.index],
                "r": Int(col.r), "g": Int(col.g), "b": Int(col.b),
            ])
        }
        hordes.sort { a, b in
            let la = (a["legitimacy"] as? Double) ?? 0
            let lb = (b["legitimacy"] as? Double) ?? 0
            if abs(la - lb) > 0.001 { return la > lb }
            return ((a["name"] as? String) ?? "") < ((b["name"] as? String) ?? "")
        }
        out["hordeCount"] = hordes.count
        out["hordes"] = hordes

        // Great Kurultai vote forecast (exact scoring from KurultaiSystem.holdKhaganElection, no dice).
        let candidates = livingMembers.filter { w.countries.overlord[$0.index] == nil }
        let karakorumOwner: CountryID? = w.provinces.id(named: "Karakorum").flatMap { w.provinces.owner[$0.index] }
        var voteCounts: [CountryID: Int] = [:]
        var scoreTotals: [CountryID: Double] = [:]
        for c in candidates {
            voteCounts[c] = 0
            scoreTotals[c] = 0
        }
        if !candidates.isEmpty {
            for voter in livingMembers {
                var bestCand = candidates[0]
                var bestScore = -Double.greatestFiniteMagnitude
                for cand in candidates {
                    var score = RulingEngine.countryValue(w, KurultaiSystem.key, "kurultai_legitimacy", cand) * 0.6
                    score += w.countries.prestige[cand.index] * 0.35
                    if state.hasRole(cand, "altan_urugh") {
                        score += 40.0
                    } else {
                        score -= 20.0
                    }
                    if cand == karakorumOwner {
                        score += 20.0
                    }
                    if voter != cand {
                        score += Double(w.diplomacy.opinion(of: cand, by: voter)) * 0.25
                    } else {
                        score += 15.0
                    }
                    scoreTotals[cand, default: 0] += score
                    if score > bestScore {
                        bestScore = score
                        bestCand = cand
                    }
                }
                voteCounts[bestCand, default: 0] += 1
            }
        }
        let sortedForecast = candidates
            .filter { (voteCounts[$0] ?? 0) > 0 }
            .sorted { a, b in
                let va = voteCounts[a] ?? 0
                let vb = voteCounts[b] ?? 0
                if va != vb { return va > vb }
                return (scoreTotals[a] ?? 0) > (scoreTotals[b] ?? 0)
            }
        var forecastParts: [String] = []
        for c in sortedForecast {
            let v = voteCounts[c] ?? 0
            forecastParts.append("\(w.countries.name[c.index]) (\(w.countries.tag[c.index])): \(v) \(v == 1 ? "vote" : "votes")")
        }
        out["forecastLine"] = forecastParts.isEmpty
            ? "No independent hordes available to stand."
            : forecastParts.joined(separator: "  ·  ")

        // Warning strip.
        var crisisHordeName: String? = nil
        for m in livingMembers {
            if RulingEngine.countryValue(w, KurultaiSystem.key, "kurultai_legitimacy", m) < 35 {
                crisisHordeName = w.countries.name[m.index]
                break
            }
        }
        if usurped {
            out["warningText"] = "Usurped Khaganate: legitimacy drains every month."
        } else if isPuppet {
            out["warningText"] = "Usurpation watch: a Taishi rules through a puppet Khan. Claiming the title directly provokes Chinggisid backlash."
        } else if let crisisHordeName {
            out["warningText"] = "Succession crisis in \(crisisHordeName): tribal cohesion is shaken after a contested Kurultai."
        } else {
            out["warningText"] = "The hordes accept the Khagan."
        }

        return out
    }

    // MARK: - Southeast Asian Mandala ("The Mandala")

    /// Data snapshot for the Mandala "The Mandala" window (mock-up A with mock-up B's rings picture).
    public func mandalaData() -> [String: Any] {
        guard let session else { return ["active": false, "playerIsMember": false] }
        let w = session.world
        guard let state = RulingEngine.state(w, MandalaSystem.key) else {
            return ["active": false, "playerIsMember": false]
        }

        let player = session.playerCountry
        let playerIsMember = state.active && (player.map { state.isMember($0) } ?? false)
        let playerIsCenter = state.active && (player.map { state.hasRole($0, "mandala_center") } ?? false)
        let playerIsLeader = state.active && player != nil && state.leader == player

        let splendour = RulingEngine.value(w, MandalaSystem.key, "mandala_splendour")

        var out: [String: Any] = [
            "active": state.active,
            "playerIsMember": playerIsMember,
            "playerIsCenter": playerIsCenter,
            "playerIsLeader": playerIsLeader,
            "splendour": splendour,
        ]

        let n = w.countries.count
        var provCount = Array(repeating: 0, count: n)
        for o in w.provinces.owner {
            if let o, o.index >= 0 && o.index < n { provCount[o.index] += 1 }
        }

        // Collect active Mandala centers sorted by aura descending.
        let centerIDs = state.holders("mandala_center")
            .filter { $0.index >= 0 && $0.index < n && provCount[$0.index] > 0 }
            .sorted { a, b in
                let aa = RulingEngine.countryValue(w, MandalaSystem.key, "mandala_aura", a)
                let ab = RulingEngine.countryValue(w, MandalaSystem.key, "mandala_aura", b)
                if abs(aa - ab) > 0.001 { return aa > ab }
                return w.countries.name[a.index] < w.countries.name[b.index]
            }

        // Helper to gather outer-ring subjects for a given center.
        func outerRingSubjects(of center: CountryID) -> [CountryID] {
            state.members.filter { m in
                m != center &&
                m.index >= 0 && m.index < n &&
                provCount[m.index] > 0 &&
                w.countries.overlord[m.index] == center &&
                (w.countries.subjectType[m.index] == .tributary || w.countries.subjectType[m.index] == .vassal)
            }.sorted { w.countries.name[$0.index] < w.countries.name[$1.index] }
        }

        // Leading court card: player's own court if player is a center (with rank), else foremost leader.
        let cardTarget: CountryID?
        let cardRank: Int
        if let p = player, playerIsCenter, let idx = centerIDs.firstIndex(of: p) {
            cardTarget = p
            cardRank = idx + 1
        } else if let lead = state.leader, lead.index >= 0 && lead.index < n {
            cardTarget = lead
            cardRank = (centerIDs.firstIndex(of: lead) ?? 0) + 1
        } else {
            cardTarget = centerIDs.first
            cardRank = 1
        }

        if let ct = cardTarget, ct.index >= 0 && ct.index < n {
            let col = w.countries.color[ct.index]
            let rulerName: String
            if let rid = w.countries.ruler[ct.index], rid.index >= 0 && rid.index < w.people.characters.name.count {
                rulerName = w.people.characters.name[rid.index]
            } else {
                rulerName = "Regency Council"
            }
            let aura = RulingEngine.countryValue(w, MandalaSystem.key, "mandala_aura", ct)
            let ringCount = outerRingSubjects(of: ct).count
            let rankLine: String
            if cardRank == 1 {
                rankLine = "foremost of \(centerIDs.count) Mandala centres"
            } else {
                rankLine = "rank #\(cardRank) of \(centerIDs.count) Mandala centres"
            }
            out["courtTag"] = w.countries.tag[ct.index]
            out["courtName"] = w.countries.name[ct.index]
            out["courtRuler"] = rulerName
            out["courtIsForemost"] = (cardRank == 1)
            out["courtRankLine"] = rankLine
            out["courtAura"] = aura
            out["courtRingCount"] = ringCount
            out["courtR"] = Int(col.r)
            out["courtG"] = Int(col.g)
            out["courtB"] = Int(col.b)
        } else {
            out["courtTag"] = ""
            out["courtName"] = "None"
            out["courtRuler"] = "Interregnum"
            out["courtIsForemost"] = false
            out["courtRankLine"] = "No active Mandala centres"
            out["courtAura"] = 0.0
            out["courtRingCount"] = 0
            out["courtR"] = 180
            out["courtG"] = 140
            out["courtB"] = 80
        }

        // Centers list + rings picture data.
        var centersOut: [[String: Any]] = []
        var firstWeakCenter: (name: String, subjects: [String])? = nil

        for cid in centerIDs {
            let col = w.countries.color[cid.index]
            let aura = RulingEngine.countryValue(w, MandalaSystem.key, "mandala_aura", cid)
            let subjects = outerRingSubjects(of: cid)
            let capIdx = w.countries.capital[cid.index]?.index ?? -1
            let lat: Double = (capIdx >= 0 && capIdx < w.provinces.location.count) ? w.provinces.location[capIdx].latitude : 10.0
            let lon: Double = (capIdx >= 0 && capIdx < w.provinces.location.count) ? w.provinces.location[capIdx].longitude : 102.0

            var subjDicts: [[String: Any]] = []
            var subjTags: [String] = []
            var subjNames: [String] = []
            for s in subjects {
                let op = w.diplomacy.opinion(of: cid, by: s)
                let mayDefect = (aura < 40.0 && (op < 25 || aura < 25.0))
                let sTag = w.countries.tag[s.index]
                let sName = w.countries.name[s.index]
                subjTags.append(sTag)
                subjNames.append(sName)
                subjDicts.append([
                    "tag": sTag,
                    "name": sName,
                    "mayDefect": mayDefect,
                    "mood": (op >= 25 && aura >= 40.0) ? "content" : "restless",
                ])
            }

            if aura < 40.0 && firstWeakCenter == nil {
                firstWeakCenter = (w.countries.name[cid.index], subjNames)
            }

            centersOut.append([
                "tag": w.countries.tag[cid.index],
                "name": w.countries.name[cid.index],
                "aura": aura,
                "capitalProvIndex": capIdx,
                "lat": lat,
                "lon": lon,
                "ringTags": subjTags.isEmpty ? "—" : subjTags.joined(separator: ", "),
                "subjects": subjDicts,
                "r": Int(col.r), "g": Int(col.g), "b": Int(col.b),
            ])
        }
        out["centers"] = centersOut

        // Your outer ring (if center) or Your centre (if subject) — Bunga Mas summary.
        var bungaHeading = "Bunga Mas"
        var bungaSummary = "Not currently receiving or sending Bunga Mas."
        var bungaRows: [[String: Any]] = []

        if let p = player, playerIsCenter {
            bungaHeading = "Your Outer Ring (Bunga Mas)"
            let subjects = outerRingSubjects(of: p)
            let pAura = RulingEngine.countryValue(w, MandalaSystem.key, "mandala_aura", p)
            var totalGold = 0.0
            for s in subjects {
                let provs = Double(max(1, provCount[s.index]))
                let rawGift = (4.0 + 1.5 * provs) * (0.6 + 0.008 * pAura)
                let gift = min(rawGift, max(0.0, w.countries.treasury[s.index] * 0.10))
                totalGold += gift
                let op = w.diplomacy.opinion(of: p, by: s)
                let mood = (op >= 25 && pAura >= 40.0) ? "content" : "restless"
                bungaRows.append([
                    "tag": w.countries.tag[s.index],
                    "name": w.countries.name[s.index],
                    "gold": Int(gift.rounded()),
                    "mood": mood,
                ])
            }
            if subjects.isEmpty {
                bungaSummary = "No outer-ring courts yet."
            } else {
                bungaSummary = "Received ~\(Int(totalGold.rounded())) ducats and +\(subjects.count) prestige last year from \(subjects.count) \(subjects.count == 1 ? "court" : "courts")."
            }
        } else if let p = player,
                  let ov = w.countries.overlord[p.index],
                  ov.index >= 0 && ov.index < n,
                  state.hasRole(ov, "mandala_center") {
            bungaHeading = "Your Centre (Bunga Mas)"
            let ovAura = RulingEngine.countryValue(w, MandalaSystem.key, "mandala_aura", ov)
            let provs = Double(max(1, provCount[p.index]))
            let rawGift = (4.0 + 1.5 * provs) * (0.6 + 0.008 * ovAura)
            let gift = min(rawGift, max(0.0, w.countries.treasury[p.index] * 0.10))
            let op = w.diplomacy.opinion(of: ov, by: p)
            let mood = (op >= 25 && ovAura >= 40.0) ? "content" : "restless"
            bungaSummary = "Sends Bunga Mas (~\(Int(gift.rounded())) ducats & +1 prestige/yr) to \(w.countries.name[ov.index]) (\(w.countries.tag[ov.index])) · mood: \(mood)."
        }

        out["bungaHeading"] = bungaHeading
        out["bungaSummary"] = bungaSummary
        out["bungaRows"] = bungaRows

        // Warning strip.
        if let weak = firstWeakCenter {
            if weak.subjects.isEmpty {
                out["warningText"] = "\(weak.name)'s aura is below 40: its Mandala influence is fading."
            } else {
                let subjText = weak.subjects.joined(separator: " and ")
                out["warningText"] = "\(weak.name)'s aura is below 40: \(subjText) may defect to a stronger centre."
            }
        } else {
            out["warningText"] = "The rings hold: every Mandala centre stands at 40 aura or higher."
        }

        return out
    }
}
