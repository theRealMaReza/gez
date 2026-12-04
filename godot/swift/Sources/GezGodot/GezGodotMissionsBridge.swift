import Foundation
import GezCore

// Phase 21: Mission trees bridge for Godot MissionsPanel.gd and top-bar medallion.

extension GezGodotController {

    /// Full mission tree snapshot for the current player country.
    public func missionTreeData() -> [String: Any] {
        guard let session, let player = session.playerCountry else {
            return ["hasTree": false, "readyCount": 0, "doneCount": 0, "totalCount": 0, "signature": "none"]
        }
        let w = session.world
        let date = session.date
        guard let tree = MissionSystem.activeTree(for: player, in: w) else {
            return ["hasTree": false, "readyCount": 0, "doneCount": 0, "totalCount": 0, "signature": "none"]
        }

        let evals = MissionSystem.evaluateTree(for: player, in: w, date: date)
        let countryName = w.countries.name[player.index]
        let branches = MissionSystem.activeBranchLabels(for: player, in: w)

        var doneCount = 0
        var readyCount = 0
        var sigParts: [String] = [tree.id, countryName, branches.joined(separator: ",")]
        var missionsOut: [[String: Any]] = []
        missionsOut.reserveCapacity(evals.count)

        for ev in evals {
            let m = ev.mission
            if ev.state == .done { doneCount += 1 }
            if ev.state == .ready { readyCount += 1 }
            let progPct = Int((ev.progress * 100.0).rounded())
            sigParts.append("\(m.key):\(ev.state.rawValue):\(progPct):\(ev.unmetCount)")

            let reqsOut: [[String: Any]] = ev.requirements.map { r in
                var d: [String: Any] = [
                    "text": r.text,
                    "met": r.met,
                ]
                if let p = r.progress { d["progress"] = p }
                if let pt = r.progressText { d["progressText"] = pt }
                return d
            }

            let forkPeers: [String]
            if let fg = m.forkGroup {
                forkPeers = (tree.forkMembersByGroup[fg] ?? [])
                    .filter { $0 != m.key }
                    .compactMap { tree.mission(key: $0)?.name }
            } else {
                forkPeers = []
            }

            let doneDateText: String
            if let dd = ev.doneDate {
                doneDateText = Self.formatMissionDate(dd)
            } else {
                doneDateText = ""
            }

            missionsOut.append([
                "key": m.key,
                "name": m.name,
                "description": m.description,
                "column": m.column,
                "row": m.row,
                "picture": m.picture,
                "state": ev.state.rawValue,
                "progress": ev.progress,
                "progressText": ev.progressText ?? "",
                "doneDate": doneDateText,
                "closedBy": ev.closedByName ?? "",
                "forkGroup": m.forkGroup ?? "",
                "forkLabel": m.effectiveForkLabel,
                "forkPeers": forkPeers,
                "requires": m.requires,
                "unlocks": tree.unlocksByKey[m.key] ?? [],
                "requirements": reqsOut,
                "rewards": ev.rewardLines,
                "unmetCount": ev.unmetCount,
            ])
        }

        return [
            "hasTree": true,
            "treeID": tree.id,
            "treeName": tree.name,
            "countryName": countryName,
            "doneCount": doneCount,
            "totalCount": evals.count,
            "readyCount": readyCount,
            "branches": branches,
            "columns": tree.columns,
            "signature": sigParts.joined(separator: "|"),
            "missions": missionsOut,
        ]
    }

    /// Completes a ready mission for the player country.
    @discardableResult
    public func completeMission(key: String) -> Bool {
        guard let session, let player = session.playerCountry else { return false }
        let ok = MissionSystem.completeMission(&session.simulation.world, key: key, for: player, date: session.date)
        return ok
    }

    private static let missionMonthNames = [
        "January", "February", "March", "April", "May", "June",
        "July", "August", "September", "October", "November", "December",
    ]

    private static func formatMissionDate(_ d: GameDate) -> String {
        let mIdx = max(0, min(11, d.month - 1))
        return "\(d.day) \(missionMonthNames[mIdx]) \(d.year)"
    }
}
