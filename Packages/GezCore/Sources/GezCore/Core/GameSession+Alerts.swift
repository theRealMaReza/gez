import Foundation

/// The alerts the owner picked after the v0.3 play-test (5 Dec 2026), like
/// EU4's: helpers with nothing to do, things the player can do now, and
/// warnings. Danger alerts (sieges, plague, rebels…) are in `activeAlerts`.
extension GameSession {

    /// Manpower below this share of the maximum is "low".
    static let lowManpowerShare = 0.25
    /// A fabricated claim with fewer days than this left is "running out".
    static let claimWarningDays = 365
    /// A war declared on the player stays an alert this many days.
    static let warDeclaredDays = 30

    func helperAndWarningAlerts(for player: CountryID) -> [GameAlertInfo] {
        let w = world
        var out: [GameAlertInfo] = []
        let atWar = w.diplomacy.wars.contains { $0.attackers.contains(player) || $0.defenders.contains(player) }

        // Warnings first: a war just declared on us.
        for war in w.diplomacy.wars where war.defenders.contains(player)
            && date.ordinal - war.startDate.ordinal <= Self.warDeclaredDays {
            let enemy = war.attackers.first.map { w.countries.name[$0.index] } ?? "An enemy"
            out.append(GameAlertInfo(id: "war-declared-\(war.id)", kind: .warDeclared,
                                     label: "\(enemy) declared war", warID: war.id))
        }

        // Phase 23: Spymaster warnings for uncovered or suspected plots against the player.
        let pendingDisc = w.intrigue.pendingDiscoveries.filter { $0.victimCountry == player }
        if !pendingDisc.isEmpty {
            out.append(GameAlertInfo(
                id: "plot-discovered",
                kind: .plotDiscovered,
                label: pendingDisc.count == 1 ? "Plot Uncovered!" : "\(pendingDisc.count) Plots Uncovered!"
            ))
        }
        let suspected = PlotSystem.suspectedPlots(in: w, against: player)
        if !suspected.isEmpty {
            out.append(GameAlertInfo(
                id: "plot-suspected",
                kind: .plotSuspected,
                label: suspected.count == 1 ? "Suspected Plot at Court" : "\(suspected.count) Suspected Plots"
            ))
        }

        // Phase 24: Foreign spies suspected or caught / sabotage incidents in the last 90 days.
        let recentSpyCutoff = date.adding(days: -90)
        var recentSpyIncidents = 0
        let inc = w.spies.incidents
        for idx in 0..<inc.count where inc.victim[idx] == player && inc.date[idx] >= recentSpyCutoff {
            recentSpyIncidents += 1
        }
        if recentSpyIncidents > 0 {
            out.append(GameAlertInfo(
                id: "spy-caught",
                kind: .spyCaught,
                label: recentSpyIncidents == 1 ? "Foreign Spy Activity!" : "\(recentSpyIncidents) Spy Incidents!"
            ))
        }
        let suspectedSpies = SpySystem.suspectedForeignNetworks(in: w, in: player)
        if !suspectedSpies.isEmpty {
            out.append(GameAlertInfo(
                id: "spy-suspected",
                kind: .spySuspected,
                label: suspectedSpies.count == 1 ? "Foreign Spies Suspected" : "\(suspectedSpies.count) Spy Networks Suspected"
            ))
        }

        // Armies in a province with more men than it can feed.
        var menHere: [Int: Int] = [:]
        for a in w.military.armies(of: player) {
            let i = Int(a.rawValue)
            guard w.military.armies.embarkedOnFleet[i] == nil else { continue }
            menHere[w.military.armies.province[i].index, default: 0] += w.military.armies.totalMen(of: a)
        }
        let starving = menHere.filter { $0.value > ArmySystem.supplyLimit(w, in: ProvinceID($0.key)) }
            .keys.sorted()
        if let first = starving.first {
            out.append(GameAlertInfo(
                id: "army-starving", kind: .armyStarving,
                label: starving.count == 1 ? "Starving: \(w.provinces.name[first])" : "\(starving.count) Armies Starving",
                province: ProvinceID(first)))
        }

        // Manpower running low.
        let i = player.index
        let maxMP: Double = i < w.military.maxManpower.count ? w.military.maxManpower[i] : 0
        let mp: Double = i < w.military.manpower.count ? w.military.manpower[i] : 0
        if maxMP > 0, mp < maxMP * Self.lowManpowerShare {
            out.append(GameAlertInfo(id: "low-manpower", kind: .lowManpower,
                                     label: "Low Manpower (\(Int((mp / maxMP * 100).rounded()))%)"))
        }

        // Trade routes that paused themselves after losing money.
        let paused = w.economy.routes.filter { $0.owner == player && $0.paused }.count
        if paused > 0 {
            out.append(GameAlertInfo(id: "trade-paused", kind: .tradePaused,
                                     label: paused == 1 ? "A Trade Route Is Paused" : "\(paused) Trade Routes Paused"))
        }

        // Idle helpers: a free diplomat; armies and fleets standing still in a war.
        let free = w.diplomacy.availableDiplomats(for: player, in: w)
        if free > 0 {
            out.append(GameAlertInfo(id: "diplomat-free", kind: .diplomatFree,
                                     label: free == 1 ? "A Diplomat Is Free" : "\(free) Diplomats Are Free"))
        }
        if atWar {
            let idle = idleArmies(of: player)
            if let first = idle.first {
                out.append(GameAlertInfo(
                    id: "idle-army", kind: .idleArmy,
                    label: idle.count == 1 ? "Idle Army: \(w.military.armies.name[Int(first.rawValue)])" : "\(idle.count) Idle Armies",
                    province: w.military.armies.province[Int(first.rawValue)]))
            }
            let fleets = w.navy.fleets
            let idleFleets = w.navy.fleets(of: player).filter { f in
                fleets.path[f.index].isEmpty && !w.navy.battles.contains { $0.attacker.fleets.contains(f) || $0.defender.fleets.contains(f) }
            }
            if !idleFleets.isEmpty {
                out.append(GameAlertInfo(id: "idle-fleet", kind: .idleFleet,
                                         label: idleFleets.count == 1 ? "Idle Fleet: \(fleets.name[idleFleets[0].index])" : "\(idleFleets.count) Idle Fleets"))
            }
        }

        out.append(contentsOf: slowAlerts(for: player))
        return out
    }

    /// Armies at war that are not moving, fighting, besieging, retreating or
    /// aboard ship.
    func idleArmies(of player: CountryID) -> [ArmyID] {
        let w = world
        let a = w.military.armies
        return w.military.armies(of: player).filter { id in
            let i = Int(id.rawValue)
            let prov = a.province[i]
            return a.path[i].isEmpty && !a.isRetreating[i] && a.embarkedOnFleet[i] == nil
                && !w.military.isInBattle(id)
                && !w.military.sieges.contains { $0.province == prov && $0.besieger == player }
        }
    }

    /// Can build, a mission or crown ready, a claim running out: these look
    /// at many provinces or rules, so they are cached.
    func slowAlerts(for player: CountryID) -> [GameAlertInfo] {
        let w = world
        let building = w.economy.buildings.constructions.filter { w.provinces.owner[$0.province.index] == player }.count
        let key = "\(date.ordinal)|\(player.index)|\(Int(w.countries.treasury[player.index]))|\(building)"
            + "|\(MissionSystem.doneCount(for: player, in: w))|\(w.rulings.formed.count)"
        if let c = slowAlertCache, c.key == key { return c.alerts }
        var out: [GameAlertInfo] = []

        if MissionSystem.readyCount(for: player, in: w, date: date) > 0 {
            out.append(GameAlertInfo(id: "mission-ready", kind: .missionReady, label: "Mission Ready"))
        }
        if let crown = w.rulingRules.formables.first(where: { FormableSystem.refusal(w, player, $0.id, date: date) == nil }) {
            out.append(GameAlertInfo(id: "crown-\(crown.id)", kind: .crownReady, label: "Crown Ready: \(crown.name)"))
        }
        // Can build: nothing under way and money for something. Points at the
        // most developed province with a building the treasury can pay for.
        if building == 0, let p = bestAffordableBuildingProvince(for: player) {
            out.append(GameAlertInfo(id: "can-build", kind: .canBuild,
                                     label: "You Can Build", province: p))
        }
        var expiring: [(Int, Int)] = []
        for p in 0..<w.provinces.count {
            guard let exp = w.provinces.claimExpiryDate(for: player, on: ProvinceID(p)) else { continue }
            let left = exp.ordinal - date.ordinal
            if left > 0 && left <= Self.claimWarningDays { expiring.append((p, left)) }
        }
        if let soonest = expiring.min(by: { $0.1 != $1.1 ? $0.1 < $1.1 : $0.0 < $1.0 }) {
            out.append(GameAlertInfo(
                id: "claim-expiring", kind: .claimExpiring,
                label: expiring.count == 1 ? "Claim Ending: \(w.provinces.name[soonest.0])" : "\(expiring.count) Claims Ending",
                province: ProvinceID(soonest.0)))
        }
        slowAlertCache = (key, out)
        return out
    }

    func bestAffordableBuildingProvince(for player: CountryID) -> ProvinceID? {
        let w = world
        var best: (Int, Int)? = nil
        for p in 0..<w.provinces.count where w.provinces.owner[p] == player {
            let dev = w.provinces.development[p]
            if let b = best, dev <= b.1 { continue }
            for t in 0..<w.economy.buildingTypes.count
            where BuildingSystem.refusal(w, player, ProvinceID(p), BuildingTypeID(t)) == nil {
                best = (p, dev)
                break
            }
        }
        return best.map { ProvinceID($0.0) }
    }
}
