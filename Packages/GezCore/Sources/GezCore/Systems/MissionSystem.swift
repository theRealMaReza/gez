import Foundation

/// Mission tree evaluation, completion, progress tracking, and AI monthly completion (Phase 21).
public enum MissionSystem {
    /// Maximum missions an AI country may auto-complete in a single monthly tick.
    public static let maxAIMissionsPerMonth = 4

    // MARK: - Queries

    /// Active mission tree for `country` (formable override -> tag tree -> regional tree).
    public static func activeTree(for country: CountryID, in world: World) -> MissionTreeDef? {
        world.missionRules.tree(for: country, in: world)
    }

    /// Number of missions in `country`'s current tree that are completed.
    public static func doneCount(for country: CountryID, in world: World) -> Int {
        guard let tree = activeTree(for: country, in: world) else { return 0 }
        return tree.missions.reduce(0) { $0 + (world.missions.isCompleted($1.key, for: country) ? 1 : 0) }
    }

    /// Number of missions in `country`'s current tree that are currently ready to complete.
    public static func readyCount(for country: CountryID, in world: World, date: GameDate) -> Int {
        guard let tree = activeTree(for: country, in: world) else { return 0 }
        let ctx = EventEvalContext(world)
        var count = 0
        for m in tree.missions {
            if quickState(of: m, in: tree, world: world, country: country, date: date, ctx: ctx) == .ready {
                count += 1
            }
        }
        return count
    }

    /// Human-readable chosen branch labels in `country`'s current tree (for the summary header).
    public static func activeBranchLabels(for country: CountryID, in world: World) -> [String] {
        guard let tree = activeTree(for: country, in: world) else { return [] }
        let ci = country.index
        guard ci >= 0, ci < world.missions.chosenForks.count else { return [] }
        let chosen = world.missions.chosenForks[ci]
        var labels: [String] = []
        var seen: Set<String> = []
        for m in tree.missions {
            guard let fg = m.forkGroup, !seen.contains(fg), let pickedKey = chosen[fg] else { continue }
            seen.insert(fg)
            if let picked = tree.mission(key: pickedKey) {
                labels.append(picked.effectiveForkLabel)
            }
        }
        return labels
    }

    /// Evaluates every mission in `country`'s active tree for UI display.
    public static func evaluateTree(for country: CountryID, in world: World, date: GameDate) -> [MissionEvaluation] {
        guard let tree = activeTree(for: country, in: world) else { return [] }
        let ctx = EventEvalContext(world)
        return tree.missions.map { evaluate($0, in: tree, world: world, country: country, date: date, ctx: ctx) }
    }

    /// Evaluates a single mission in `tree` for `country`.
    public static func evaluate(
        _ mission: MissionDef,
        in tree: MissionTreeDef,
        world: World,
        country: CountryID,
        date: GameDate
    ) -> MissionEvaluation {
        evaluate(mission, in: tree, world: world, country: country, date: date, ctx: nil)
    }

    static func evaluate(
        _ mission: MissionDef,
        in tree: MissionTreeDef,
        world: World,
        country: CountryID,
        date: GameDate,
        ctx passedCtx: EventEvalContext?
    ) -> MissionEvaluation {
        let ctx = passedCtx ?? EventEvalContext(world)

        // 1. Check completion.
        if let doneDate = world.missions.completionDate(of: mission.key, for: country) {
            let reqs = buildRequirements(for: mission, in: tree, world: world, country: country, date: date, ctx: ctx, forceMet: true)
            return MissionEvaluation(
                mission: mission,
                state: .done,
                requirements: reqs,
                rewardLines: rewardLines(for: mission, in: world, country: country),
                progress: 1.0,
                progressText: nil,
                doneDate: doneDate,
                closedByName: nil
            )
        }

        // 2. Check fork closure (direct or inherited from a closed ancestor).
        if let closedBy = closedByBranchName(of: mission, in: tree, world: world, country: country) {
            let reqs = buildRequirements(for: mission, in: tree, world: world, country: country, date: date, ctx: ctx, forceMet: false)
            return MissionEvaluation(
                mission: mission,
                state: .closed,
                requirements: reqs,
                rewardLines: rewardLines(for: mission, in: world, country: country),
                progress: 0.0,
                progressText: nil,
                doneDate: nil,
                closedByName: closedBy
            )
        }

        // 3. Evaluate prerequisites and conditions.
        let reqs = buildRequirements(for: mission, in: tree, world: world, country: country, date: date, ctx: ctx, forceMet: false)
        let prereqsMet = mission.requires.allSatisfy { world.missions.isCompleted($0, for: country) }
        let rewards = rewardLines(for: mission, in: world, country: country)

        if !prereqsMet {
            return MissionEvaluation(
                mission: mission,
                state: .locked,
                requirements: reqs,
                rewardLines: rewards,
                progress: 0.0,
                progressText: nil,
                doneDate: nil,
                closedByName: nil
            )
        }

        let allMet = reqs.allSatisfy(\.met)
        if allMet {
            return MissionEvaluation(
                mission: mission,
                state: .ready,
                requirements: reqs,
                rewardLines: rewards,
                progress: 1.0,
                progressText: nil,
                doneDate: nil,
                closedByName: nil
            )
        }

        // 4. Check for active timed work (e.g. diplomat fabricating claim or building construction).
        var bestProgress = 0.0
        var bestProgressText: String?
        for r in reqs where !r.met {
            if let p = r.progress, p > bestProgress {
                bestProgress = p
                bestProgressText = r.progressText
            }
        }
        let state: MissionState = bestProgress > 0.0 ? .inProgress : .open
        return MissionEvaluation(
            mission: mission,
            state: state,
            requirements: reqs,
            rewardLines: rewards,
            progress: bestProgress,
            progressText: bestProgressText,
            doneDate: nil,
            closedByName: nil
        )
    }

    // MARK: - Completion

    /// Completes `missionKey` for `country` if it is currently `.ready`.
    /// Records the completion date, locks any fork group for this country, applies effects, and logs to chronicle.
    @discardableResult
    public static func completeMission(
        _ world: inout World,
        key: String,
        for country: CountryID,
        date: GameDate,
        force: Bool = false
    ) -> Bool {
        guard country.index >= 0, country.index < world.countries.count,
              let tree = activeTree(for: country, in: world),
              let mission = tree.mission(key: key) else {
            return false
        }
        world.missions.resize(countries: world.countries.count)
        if force {
            if world.missions.completed[country.index][mission.key] != nil {
                return false
            }
        } else {
            let ctx = EventEvalContext(world)
            guard quickState(of: mission, in: tree, world: world, country: country, date: date, ctx: ctx) == .ready else {
                return false
            }
        }

        let ci = country.index
        world.missions.completed[ci][mission.key] = date
        if let fg = mission.forkGroup {
            world.missions.chosenForks[ci][fg] = mission.key
        }

        EventSystem.apply(mission.effects, to: &world, country: country, date: date)
        world.people.record(date, country, "Completed mission: \(mission.name).")
        return true
    }

    // MARK: - Monthly Tick (AI auto-completion)

    /// AI countries complete ready missions immediately on the monthly tick.
    /// Human countries never auto-complete (the player clicks "Complete mission").
    public static func runMonthly(_ world: inout World, date: GameDate, random: inout GameRandom) {
        guard !world.missionRules.trees.isEmpty else { return }
        let C = world.countries.count
        guard C > 0 else { return }
        world.missions.resize(countries: C)

        var rng = world.beginMissionRandom(random)
        defer { world.endMissionRandom(rng) }

        var ctx = EventEvalContext(world)

        for ci in 0..<C where ctx.ownedCount[ci] > 0 {
            let cid = CountryID(ci)
            if world.humanCountries.contains(cid) { continue }
            guard let tree = activeTree(for: cid, in: world) else { continue }

            var completedThisMonth = 0
            while completedThisMonth < maxAIMissionsPerMonth {
                var readyNormal: [MissionDef] = []
                var readyByFork: [String: [MissionDef]] = [:]

                for m in tree.missions {
                    guard quickState(of: m, in: tree, world: world, country: cid, date: date, ctx: ctx) == .ready else {
                        continue
                    }
                    if let fg = m.forkGroup {
                        readyByFork[fg, default: []].append(m)
                    } else {
                        readyNormal.append(m)
                    }
                }

                var picked: MissionDef?
                if let first = readyNormal.first {
                    picked = first
                } else if !readyByFork.isEmpty {
                    // Deterministic iteration order by fork group key.
                    for fg in readyByFork.keys.sorted() {
                        let candidates = readyByFork[fg]!
                        if world.ai.setting == .historical {
                            // Historical AI prefers the marked historical branch.
                            if let hist = candidates.first(where: { $0.aiHistoricalBranch }) {
                                picked = hist
                                break
                            }
                            // Wait if an unclosed historical sibling exists in this fork group.
                            let hasOpenHistoricalSibling = (tree.forkMembersByGroup[fg] ?? []).contains { siblingKey in
                                guard let sib = tree.mission(key: siblingKey) else { return false }
                                return sib.aiHistoricalBranch && !world.missions.isCompleted(siblingKey, for: cid)
                            }
                            if !hasOpenHistoricalSibling {
                                picked = candidates.first
                                break
                            }
                        } else {
                            // Free AI may pick any ready branch deterministically via GameRandom.
                            let idx = candidates.count == 1 ? 0 : min(candidates.count - 1, Int(rng.unit() * Double(candidates.count)))
                            picked = candidates[idx]
                            break
                        }
                    }
                }

                guard let toComplete = picked else { break }
                let ciIdx = cid.index
                world.missions.completed[ciIdx][toComplete.key] = date
                if let fg = toComplete.forkGroup {
                    world.missions.chosenForks[ciIdx][fg] = toComplete.key
                }
                EventSystem.apply(toComplete.effects, to: &world, country: cid, date: date)
                world.people.record(date, cid, "Completed mission: \(toComplete.name).")
                completedThisMonth += 1
                // Refresh context if effects could have changed ownership/wars.
                ctx = EventEvalContext(world)
            }
        }
    }

    // MARK: - Fast State Evaluation

    static func quickState(
        of mission: MissionDef,
        in tree: MissionTreeDef,
        world: World,
        country: CountryID,
        date: GameDate,
        ctx: EventEvalContext
    ) -> MissionState {
        if world.missions.isCompleted(mission.key, for: country) {
            return .done
        }
        if closedByBranchName(of: mission, in: tree, world: world, country: country) != nil {
            return .closed
        }
        for req in mission.requires where !world.missions.isCompleted(req, for: country) {
            return .locked
        }
        if let from = mission.dateFrom, date < from { return .open }
        if let to = mission.dateTo, date > to { return .open }
        if EventSystem.evaluate(mission.conditions, in: world, for: country, date: date, ctx: ctx) {
            return .ready
        }
        return .open
    }

    /// Returns the display name of the branch that closed `mission` (either directly via `forkGroup`
    /// or because a prerequisite ancestor was closed), or `nil` if not closed.
    public static func closedByBranchName(
        of mission: MissionDef,
        in tree: MissionTreeDef,
        world: World,
        country: CountryID
    ) -> String? {
        if let fg = mission.forkGroup,
           let pickedKey = world.missions.chosenFork(group: fg, for: country),
           pickedKey != mission.key {
            return tree.mission(key: pickedKey)?.effectiveForkLabel ?? pickedKey
        }
        var visited: Set<String> = [mission.key]
        var stack = mission.requires
        while let reqKey = stack.popLast() {
            guard !visited.contains(reqKey) else { continue }
            visited.insert(reqKey)
            guard let parent = tree.mission(key: reqKey) else { continue }
            if let fg = parent.forkGroup,
               let pickedKey = world.missions.chosenFork(group: fg, for: country),
               pickedKey != parent.key {
                return tree.mission(key: pickedKey)?.effectiveForkLabel ?? pickedKey
            }
            stack.append(contentsOf: parent.requires)
        }
        return nil
    }

    // MARK: - Requirement Formatting & Progress

    private static func buildRequirements(
        for mission: MissionDef,
        in tree: MissionTreeDef,
        world: World,
        country: CountryID,
        date: GameDate,
        ctx: EventEvalContext,
        forceMet: Bool
    ) -> [MissionRequirementStatus] {
        var list: [MissionRequirementStatus] = []

        // Prerequisites first (matching mock-up: "The City Is Ours is done").
        for reqKey in mission.requires {
            let reqName = tree.mission(key: reqKey)?.name ?? reqKey
            let met = forceMet || world.missions.isCompleted(reqKey, for: country)
            list.append(MissionRequirementStatus(text: "\(reqName) is done", met: met))
        }

        // Optional date window.
        if let from = mission.dateFrom {
            let met = forceMet || date >= from
            list.append(MissionRequirementStatus(text: "Date is at least \(from.description)", met: met))
        }
        if let to = mission.dateTo {
            let met = forceMet || date <= to
            list.append(MissionRequirementStatus(text: "Before \(to.description)", met: met))
        }

        // Conditions.
        for cond in mission.conditions {
            list.append(describeCondition(cond, in: world, for: country, date: date, ctx: ctx, forceMet: forceMet))
        }
        return list
    }

    public static func describeCondition(
        _ cond: EventCondition,
        in world: World,
        for country: CountryID,
        date: GameDate,
        forceMet: Bool = false
    ) -> MissionRequirementStatus {
        describeCondition(cond, in: world, for: country, date: date, ctx: nil, forceMet: forceMet)
    }

    static func describeCondition(
        _ cond: EventCondition,
        in world: World,
        for country: CountryID,
        date: GameDate,
        ctx: EventEvalContext?,
        forceMet: Bool
    ) -> MissionRequirementStatus {
        let met = forceMet || EventSystem.evaluate([cond], in: world, for: country, date: date, ctx: ctx)
        let c = country.index

        switch cond.kind {
        case "owns":
            let pname = (cond.int.flatMap { $0 >= 0 && $0 < world.provinces.count ? world.provinces.name[$0] : nil }) ?? "province"
            let (prog, ptxt) = claimWorkProgress(for: country, provinces: cond.int.map { [ProvinceID($0)] } ?? [], in: world)
            return MissionRequirementStatus(text: "Own \(pname)", met: met, progress: met ? nil : prog, progressText: met ? nil : ptxt)

        case "owns_all":
            let names = (cond.str ?? "").split(separator: "|").map(String.init)
            let required = cond.int ?? names.count
            var owned = 0
            var pids: [ProvinceID] = []
            for raw in names {
                if let pid = world.provinces.id(named: raw) {
                    pids.append(pid)
                    if world.provinces.owner[pid.index] == country { owned += 1 }
                }
            }
            let joined = joinNames(names)
            let text: String
            if names.count <= 1 {
                text = "Own \(joined)"
            } else if required < names.count {
                text = "Own \(required) of \(joined) (\(min(owned, required)) of \(required))"
            } else {
                text = "Own \(joined) (\(owned) of \(required))"
            }
            let (prog, ptxt) = claimWorkProgress(for: country, provinces: pids, in: world)
            return MissionRequirementStatus(text: text, met: met, progress: met ? nil : prog, progressText: met ? nil : ptxt)

        case "owns_any":
            let names = (cond.str ?? "").split(separator: "|").map(String.init)
            let text = "Own any of \(joinNames(names))"
            return MissionRequirementStatus(text: text, met: met)

        case "owns_region_count":
            let reg = cond.str ?? "region"
            let req = max(1, cond.int ?? 1)
            var owned = 0
            for p in 0..<world.provinces.count where world.provinces.owner[p] == country {
                if world.regionName(of: ProvinceID(p)) == reg { owned += 1 }
            }
            return MissionRequirementStatus(text: "Own at least \(req) provinces in \(reg) (\(min(owned, req)) of \(req))", met: met)

        case "owns_state":
            let st = cond.str ?? "state"
            var total = 0
            var owned = 0
            for p in 0..<world.provinces.count where world.stateName(of: ProvinceID(p)) == st {
                total += 1
                if world.provinces.owner[p] == country { owned += 1 }
            }
            let req = cond.int ?? total
            return MissionRequirementStatus(text: "Own \(st) (\(min(owned, req)) of \(req))", met: met)

        case "has_claim":
            let pid: ProvinceID?
            if let p = cond.int, p >= 0, p < world.provinces.count { pid = ProvinceID(p) }
            else if let name = cond.str { pid = world.provinces.id(named: name) }
            else { pid = nil }
            let pname = pid.map { world.provinces.name[$0.index] } ?? (cond.str ?? "province")
            let (prog, ptxt) = claimWorkProgress(for: country, provinces: pid.map { [$0] } ?? [], in: world)
            return MissionRequirementStatus(
                text: "Hold a claim on or own \(pname)",
                met: met,
                progress: met ? nil : prog,
                progressText: met ? nil : ptxt
            )

        case "has_claim_on_any":
            let names = (cond.str ?? "").split(separator: "|").map(String.init)
            let req = max(1, cond.int ?? 1)
            var count = 0
            var pids: [ProvinceID] = []
            for raw in names {
                if let pid = world.provinces.id(named: raw) {
                    pids.append(pid)
                    if world.provinces.owner[pid.index] == country || world.provinces.claims[pid.index].contains(country) {
                        count += 1
                    }
                }
            }
            let (prog, ptxt) = claimWorkProgress(for: country, provinces: pids, in: world)
            let text = req == 1
                ? "Hold a claim on \(joinNames(names))"
                : "Hold claims on \(joinNames(names)) (\(min(count, req)) of \(req))"
            return MissionRequirementStatus(text: text, met: met, progress: met ? nil : prog, progressText: met ? nil : ptxt)

        case "has_building":
            let key = cond.str ?? ""
            let req = max(1, cond.int ?? 1)
            let btid = world.economy.buildingType(key: key)
            let bname = btid.map { world.economy.buildingTypes[$0.index].name } ?? key.capitalized
            var count = 0
            if let btid {
                for p in 0..<world.provinces.count where world.provinces.owner[p] == country {
                    if world.economy.buildings.level(ProvinceID(p), btid) > 0 { count += 1 }
                }
            }
            let (prog, ptxt) = buildingWorkProgress(for: country, buildingType: btid, buildingName: bname, in: world)
            let text = req == 1 ? "Build a \(bname)" : "Have \(req) \(bname) buildings (\(min(count, req)) of \(req))"
            return MissionRequirementStatus(text: text, met: met, progress: met ? nil : prog, progressText: met ? nil : ptxt)

        case "stability_min":
            let req = cond.int ?? 0
            let sign = req > 0 ? "+" : ""
            return MissionRequirementStatus(text: "Stability at least \(sign)\(req)", met: met)

        case "treasury_min":
            let req = Int((cond.num ?? 0).rounded())
            let cur = Int(world.countries.treasury[c].rounded())
            return MissionRequirementStatus(text: "Treasury at least \(req) ducats (\(cur) of \(req))", met: met)

        case "prestige_min":
            let req = Int((cond.num ?? 0).rounded())
            let cur = Int(world.countries.prestige[c].rounded())
            return MissionRequirementStatus(text: "Prestige at least \(req) (\(cur) of \(req))", met: met)

        case "development_min":
            let req = cond.int ?? 0
            let cur = ctx?.totalDev[c] ?? world.totalDevelopment(of: country)
            return MissionRequirementStatus(text: "Total development at least \(req) (\(cur) of \(req))", met: met)

        case "provinces_min":
            let req = cond.int ?? 0
            let cur = ctx?.ownedCount[c] ?? world.provinces(ownedBy: country).count
            return MissionRequirementStatus(text: "Own at least \(req) provinces (\(cur) of \(req))", met: met)

        case "province_dev_min":
            let req = Int((cond.num ?? 1).rounded())
            if cond.str == "capital" {
                let cap = world.countries.capital[c]
                let cur = cap.map { world.provinces.development[$0.index] } ?? 0
                let cname = cap.map { world.provinces.name[$0.index] } ?? "Capital"
                return MissionRequirementStatus(text: "\(cname) development at least \(req) (\(cur) of \(req))", met: met)
            }
            let p = cond.int ?? -1
            let pname = (p >= 0 && p < world.provinces.count) ? world.provinces.name[p] : "Province"
            let cur = (p >= 0 && p < world.provinces.count) ? world.provinces.development[p] : 0
            return MissionRequirementStatus(text: "\(pname) development at least \(req) (\(cur) of \(req))", met: met)

        case "province_fort_min":
            let req = Int((cond.num ?? 1).rounded())
            if cond.str == "capital" {
                let cap = world.countries.capital[c]
                let cname = cap.map { world.provinces.name[$0.index] } ?? "Capital"
                return MissionRequirementStatus(text: "\(cname) fort level at least \(req)", met: met)
            }
            let p = cond.int ?? -1
            let pname = (p >= 0 && p < world.provinces.count) ? world.provinces.name[p] : "Province"
            return MissionRequirementStatus(text: "\(pname) fort level at least \(req)", met: met)

        case "army_size_min":
            let req = cond.int ?? 1000
            var cur = 0
            for a in 0..<world.military.armies.count
            where world.military.armies.alive[a] && !world.military.armies.isRebel[a] && world.military.armies.owner[a] == country {
                cur += world.military.armies.totalMen(of: ArmyID(Int32(a)))
            }
            return MissionRequirementStatus(text: "Army of at least \(formatThousands(req)) men (\(formatThousands(cur)) of \(formatThousands(req)))", met: met)

        case "navy_size_min":
            let req = cond.int ?? 1
            let cur = world.navy.totalShips(of: country)
            return MissionRequirementStatus(text: "Navy of at least \(req) ships (\(cur) of \(req))", met: met)

        case "ally_count_min":
            let req = cond.int ?? 1
            var cur = 0
            for other in world.countries.ids where other != country && world.diplomacy.areAllies(country, other) {
                cur += 1
            }
            return MissionRequirementStatus(text: "At least \(req) allies (\(cur) of \(req))", met: met)

        case "allied_with":
            let cname = cond.str.flatMap { world.countries.id(forTag: $0) }.map { world.countries.name[$0.index] } ?? (cond.str ?? "")
            return MissionRequirementStatus(text: "Allied with \(cname)", met: met)

        case "subject_count_min":
            let req = cond.int ?? 1
            var cur = 0
            for other in 0..<world.countries.count where world.countries.overlord[other] == country {
                if (ctx?.ownedCount[other] ?? 1) > 0 { cur += 1 }
            }
            return MissionRequirementStatus(text: "At least \(req) subjects (\(cur) of \(req))", met: met)

        case "monthly_income_min":
            let req = Int((cond.num ?? 0).rounded())
            let cur = Int(world.countries.lastMonthlyIncome[c].rounded())
            return MissionRequirementStatus(text: "Monthly income at least \(req) ducats (\(cur) of \(req))", met: met)

        case "manpower_min":
            let req = Int((cond.num ?? 0).rounded())
            let cur = c < world.military.manpower.count ? Int(world.military.manpower[c].rounded()) : 0
            return MissionRequirementStatus(text: "Manpower pool at least \(formatThousands(req)) (\(formatThousands(cur)) of \(formatThousands(req)))", met: met)

        case "adm_tech":
            return MissionRequirementStatus(text: "Administrative technology at least \(cond.int ?? 1)", met: met)
        case "dip_tech":
            return MissionRequirementStatus(text: "Diplomatic technology at least \(cond.int ?? 1)", met: met)
        case "mil_tech":
            return MissionRequirementStatus(text: "Military technology at least \(cond.int ?? 1)", met: met)

        case "institution_embraced":
            let iname = world.techRules.institutions.first(where: { $0.key == cond.str })?.name ?? (cond.str ?? "")
            return MissionRequirementStatus(text: "Embrace the \(iname) institution", met: met)

        case "religion":
            let rname = Religion(rawValue: cond.str ?? "")?.displayName ?? (cond.str ?? "")
            return MissionRequirementStatus(text: "State religion is \(rname)", met: met)

        case "accepted_cultures_min":
            let req = cond.int ?? 1
            let cur = world.countries.acceptedCultures[c].count
            return MissionRequirementStatus(text: "At least \(req) accepted cultures (\(cur) of \(req))", met: met)

        case "court_language":
            let lname = cond.str.flatMap { world.languages.id(forKey: $0) }.map { world.languages.name[$0.index] } ?? (cond.str ?? "")
            return MissionRequirementStatus(text: "Court language is \(lname)", met: met)

        case "formed_nation":
            let fname = cond.str.flatMap { world.rulingRules.formable($0)?.name } ?? (cond.str ?? "")
            return MissionRequirementStatus(text: "Proclaim \(fname)", met: met)

        case "at_war":
            let want = cond.bool ?? true
            return MissionRequirementStatus(text: want ? "At war" : "At peace", met: met)

        case "is_subject":
            let want = cond.bool ?? true
            return MissionRequirementStatus(text: want ? "Is a subject realm" : "Is independent", met: met)

        case "not_exists":
            let cname = cond.str.flatMap { world.countries.id(forTag: $0) }.map { world.countries.name[$0.index] } ?? (cond.str ?? "")
            return MissionRequirementStatus(text: "\(cname) does not exist", met: met)

        case "opinion_min":
            let cname = cond.str.flatMap { world.countries.id(forTag: $0) }.map { world.countries.name[$0.index] } ?? (cond.str ?? "")
            return MissionRequirementStatus(text: "\(cname) opinion at least \(cond.int ?? 0)", met: met)

        case "culture_group_provinces_min":
            let fam = (cond.str ?? "").capitalized
            let req = max(1, cond.int ?? 1)
            return MissionRequirementStatus(text: "Own at least \(req) \(fam) provinces", met: met)

        default:
            return MissionRequirementStatus(text: fallbackConditionText(cond), met: met)
        }
    }

    /// Plain-language reward lines (each displayed with "+ " in green on the mission page).
    public static func rewardLines(for mission: MissionDef, in world: World, country: CountryID) -> [String] {
        var out: [String] = []
        for eff in mission.effects {
            if let line = EventSystem.describeEffect(eff, in: world, country: country), !line.isEmpty {
                out.append(line)
            }
        }
        return out
    }

    // MARK: - AI Mission Following (Phase 21)

    /// Strategic targets extracted from a country's currently open missions.
    public struct MissionAITargets: Sendable, Equatable {
        public var conquerProvinces: [ProvinceID] = []
        public var claimProvinces: [ProvinceID] = []
        public var defendProvinces: [ProvinceID] = []
        public var allyTargets: [CountryID] = []
        public var buildingKeys: [String] = []
        public var buildFocus: AIGoalBuildFocus?
        public var activeMissionKey: String?
        public var activeMissionName: String?

        public init() {}
    }

    /// Extracts actionable strategic targets from `country`'s currently open missions.
    /// In `.historical` mode, non-historical fork branches (`aiHistoricalBranch == false`) are skipped;
    /// in `.free` mode, any open branch may be pursued.
    public static func aiTargets(for country: CountryID, in world: World, date: GameDate) -> MissionAITargets {
        var out = MissionAITargets()
        guard let tree = activeTree(for: country, in: world) else { return out }
        let isHistorical = world.ai.setting == .historical

        var seenConquer: Set<ProvinceID> = []
        var seenClaim: Set<ProvinceID> = []
        var seenDefend: Set<ProvinceID> = []
        var seenAlly: Set<CountryID> = []
        var seenBuilding: Set<String> = []
        var wantsArmy = false
        var wantsEconomy = false

        for m in tree.missions {
            // Respect Historical AI fork preference.
            if isHistorical, m.forkGroup != nil, !m.aiHistoricalBranch {
                continue
            }
            // Fast O(1) openness check (avoids allocating EventEvalContext per country).
            if world.missions.isCompleted(m.key, for: country) { continue }
            if closedByBranchName(of: m, in: tree, world: world, country: country) != nil { continue }
            var prereqsDone = true
            for req in m.requires where !world.missions.isCompleted(req, for: country) {
                prereqsDone = false
                break
            }
            guard prereqsDone else { continue }
            if let from = m.dateFrom, date < from { continue }
            if let to = m.dateTo, date > to { continue }

            if out.activeMissionKey == nil {
                out.activeMissionKey = m.key
                out.activeMissionName = m.name
            }

            for cond in m.conditions {
                switch cond.kind {
                case "owns":
                    if let p = cond.int, p >= 0, p < world.provinces.count {
                        let pid = ProvinceID(p)
                        if world.provinces.owner[p] == country {
                            if seenDefend.insert(pid).inserted { out.defendProvinces.append(pid) }
                        } else {
                            if seenConquer.insert(pid).inserted { out.conquerProvinces.append(pid) }
                            if seenClaim.insert(pid).inserted { out.claimProvinces.append(pid) }
                        }
                    }
                case "owns_all", "owns_any":
                    for raw in (cond.str ?? "").split(separator: "|") {
                        if let pid = world.provinces.id(named: String(raw)) {
                            if world.provinces.owner[pid.index] == country {
                                if seenDefend.insert(pid).inserted { out.defendProvinces.append(pid) }
                            } else {
                                if seenConquer.insert(pid).inserted { out.conquerProvinces.append(pid) }
                                if seenClaim.insert(pid).inserted { out.claimProvinces.append(pid) }
                            }
                        }
                    }
                case "has_claim":
                    let pid = cond.int.flatMap { $0 >= 0 && $0 < world.provinces.count ? ProvinceID($0) : nil }
                        ?? cond.str.flatMap { world.provinces.id(named: $0) }
                    if let pid, world.provinces.owner[pid.index] != country {
                        if seenClaim.insert(pid).inserted { out.claimProvinces.append(pid) }
                        if seenConquer.insert(pid).inserted { out.conquerProvinces.append(pid) }
                    }
                case "has_claim_on_any":
                    for raw in (cond.str ?? "").split(separator: "|") {
                        if let pid = world.provinces.id(named: String(raw)), world.provinces.owner[pid.index] != country {
                            if seenClaim.insert(pid).inserted { out.claimProvinces.append(pid) }
                            if seenConquer.insert(pid).inserted { out.conquerProvinces.append(pid) }
                        }
                    }
                case "owns_region_count":
                    if let reg = cond.str {
                        // Prefer neighbouring unowned provinces in that region.
                        var added = 0
                        for p in 0..<world.provinces.count where world.provinces.owner[p] == country {
                            for nb in world.provinces.neighbors[p]
                            where world.provinces.owner[nb.index] != country && world.provinces.owner[nb.index] != nil {
                                if world.regionName(of: nb) == reg {
                                    if seenConquer.insert(nb).inserted { out.conquerProvinces.append(nb) }
                                    if seenClaim.insert(nb).inserted { out.claimProvinces.append(nb) }
                                    added += 1
                                    if added >= 6 { break }
                                }
                            }
                            if added >= 6 { break }
                        }
                    }
                case "allied_with":
                    if let tag = cond.str, let other = world.countries.id(forTag: tag), other != country {
                        if seenAlly.insert(other).inserted { out.allyTargets.append(other) }
                    }
                case "has_building":
                    if let key = cond.str, seenBuilding.insert(key).inserted {
                        out.buildingKeys.append(key)
                    }
                    wantsEconomy = true
                case "army_size_min", "manpower_min":
                    wantsArmy = true
                case "treasury_min", "monthly_income_min", "province_dev_min":
                    wantsEconomy = true
                default:
                    break
                }
            }
        }

        if wantsArmy {
            out.buildFocus = .army
        } else if wantsEconomy {
            out.buildFocus = .economy
        }
        return out
    }

    // MARK: - Timed Progress Helpers

    private static func claimWorkProgress(
        for country: CountryID,
        provinces: [ProvinceID],
        in world: World
    ) -> (Double?, String?) {
        guard !provinces.isEmpty else { return (nil, nil) }
        let targetSet = Set(provinces)
        var bestProg: Double?
        var bestText: String?
        for m in world.diplomacy.diplomatMissions where m.sender == country {
            guard case .fabricateClaim(let pid, _) = m.task, targetSet.contains(pid) else { continue }
            let prog = max(0.05, m.progress)
            if bestProg == nil || prog > bestProg! {
                bestProg = prog
                let pname = world.provinces.name[pid.index]
                let elapsedMonths = max(0, Int((Double(m.workDaysElapsed) / 30.4).rounded()))
                let totalMonths = max(1, Int((Double(m.workDaysRequired) / 30.4).rounded()))
                if m.phase == .travelingOut {
                    bestText = "Diplomat travelling to \(pname)"
                } else {
                    bestText = "Diplomat at work in \(pname): \(elapsedMonths) of \(totalMonths) months"
                }
            }
        }
        return (bestProg, bestText)
    }

    private static func buildingWorkProgress(
        for country: CountryID,
        buildingType: BuildingTypeID?,
        buildingName: String,
        in world: World
    ) -> (Double?, String?) {
        guard let btid = buildingType else { return (nil, nil) }
        var bestProg: Double?
        var bestText: String?
        for con in world.economy.buildings.constructions
        where con.type == btid && world.provinces.owner[con.province.index] == country {
            let prog = max(0.05, con.progress)
            if bestProg == nil || prog > bestProg! {
                bestProg = prog
                let pname = world.provinces.name[con.province.index]
                let done = max(0, con.totalMonths - con.monthsLeft)
                bestText = "Building \(buildingName) in \(pname): \(done) of \(con.totalMonths) months"
            }
        }
        return (bestProg, bestText)
    }

    private static func joinNames(_ names: [String]) -> String {
        switch names.count {
        case 0: return ""
        case 1: return names[0]
        case 2: return "\(names[0]) and \(names[1])"
        default: return "\(names.dropLast().joined(separator: ", ")) and \(names.last!)"
        }
    }

    private static func formatThousands(_ n: Int) -> String {
        if n >= 1000 {
            let k = Double(n) / 1000.0
            if n % 1000 == 0 { return "\(n / 1000)k" }
            return String(format: "%.1fk", k)
        }
        return "\(n)"
    }

    private static func fallbackConditionText(_ cond: EventCondition) -> String {
        let label = cond.kind.replacingOccurrences(of: "_", with: " ").capitalized
        if let s = cond.str, let i = cond.int { return "\(label): \(s) (\(i))" }
        if let s = cond.str { return "\(label): \(s)" }
        if let i = cond.int { return "\(label): \(i)" }
        if let n = cond.num { return "\(label): \(Int(n.rounded()))" }
        return label
    }
}
