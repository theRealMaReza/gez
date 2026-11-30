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
}
