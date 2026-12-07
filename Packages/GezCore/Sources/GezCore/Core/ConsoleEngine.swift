import Foundation

// MARK: - Console Types

/// High-level grouping for `help` output.
public enum ConsoleCommandCategory: String, CaseIterable, Sendable {
    case resources = "Resources"
    case mapAndCountries = "Map & Countries"
    case charactersAndEvents = "Characters & Events"
    case intrigueAndPowers = "Intrigue, Great Powers & Ages"
    case viewAndDebug = "View & Debug"
}

/// Argument type used by auto-complete.
public enum ConsoleArgKind: Sendable {
    case command
    case country
    case province
    case character
    case characterOrCountry
    case eventID
    case missionKey
    case plotKind
    case age
    case techTrack
    case speed
    case number
    case freeText
}

/// Metadata for one console command.
public struct ConsoleCommandSpec: Sendable {
    public let name: String
    public let aliases: [String]
    public let category: ConsoleCommandCategory
    public let usage: String
    public let summary: String
    public let isCheat: Bool
    public let argKinds: [ConsoleArgKind]

    public init(
        name: String,
        aliases: [String] = [],
        category: ConsoleCommandCategory,
        usage: String,
        summary: String,
        isCheat: Bool,
        argKinds: [ConsoleArgKind] = []
    ) {
        self.name = name
        self.aliases = aliases
        self.category = category
        self.usage = usage
        self.summary = summary
        self.isCheat = isCheat
        self.argKinds = argKinds
    }
}

/// Result returned by `GameSession.executeConsoleCommand(_:)`.
public struct ConsoleCommandResult: Sendable, Equatable {
    public let command: String
    public let succeeded: Bool
    public let output: String
    public let isCheat: Bool
    public let newlyMarkedCheated: Bool

    public init(
        command: String,
        succeeded: Bool,
        output: String,
        isCheat: Bool = false,
        newlyMarkedCheated: Bool = false
    ) {
        self.command = command
        self.succeeded = succeeded
        self.output = output
        self.isCheat = isCheat
        self.newlyMarkedCheated = newlyMarkedCheated
    }
}

/// One auto-complete suggestion for the console input bar.
public struct ConsoleSuggestion: Sendable, Equatable {
    /// Full replacement text to place in the input field.
    public let insertion: String
    /// Short label shown in the popup list.
    public let display: String
    /// Secondary detail (e.g. country name, command summary).
    public let detail: String

    public init(insertion: String, display: String, detail: String) {
        self.insertion = insertion
        self.display = display
        self.detail = detail
    }
}

// MARK: - Command Registry & Tokenizer

public enum ConsoleEngine {

    /// Canonical list of all Phase 26 console commands.
    public static let commands: [ConsoleCommandSpec] = [
        // Resources
        ConsoleCommandSpec(
            name: "cash",
            aliases: ["money"],
            category: .resources,
            usage: "cash <amount> [tag]",
            summary: "Add or remove ducats from a country's treasury (default: your country).",
            isCheat: true,
            argKinds: [.number, .country]
        ),
        ConsoleCommandSpec(
            name: "manpower",
            category: .resources,
            usage: "manpower <amount> [tag]",
            summary: "Add or remove fit men (updates province population and refreshes manpower).",
            isCheat: true,
            argKinds: [.number, .country]
        ),
        ConsoleCommandSpec(
            name: "prestige",
            category: .resources,
            usage: "prestige <amount> [tag]",
            summary: "Add or remove prestige (-100 to 100).",
            isCheat: true,
            argKinds: [.number, .country]
        ),
        ConsoleCommandSpec(
            name: "stability",
            category: .resources,
            usage: "stability <amount> [tag]",
            summary: "Add or remove stability (-3 to +3).",
            isCheat: true,
            argKinds: [.number, .country]
        ),
        ConsoleCommandSpec(
            name: "legitimacy",
            category: .resources,
            usage: "legitimacy <amount> [tag]",
            summary: "Adjust crown power / legitimacy by percentage points (0 to 100).",
            isCheat: true,
            argKinds: [.number, .country]
        ),
        ConsoleCommandSpec(
            name: "tech",
            category: .resources,
            usage: "tech <levels> [adm|dip|mil|all] [tag]",
            summary: "Raise or lower technology levels on one track or all tracks (0 to 20).",
            isCheat: true,
            argKinds: [.number, .techTrack, .country]
        ),

        // Map & Countries
        ConsoleCommandSpec(
            name: "give_province",
            aliases: ["own"],
            category: .mapAndCountries,
            usage: "give_province <province> [tag]",
            summary: "Transfer a province (ID, key, or name) to a country (default: your country).",
            isCheat: true,
            argKinds: [.province, .country]
        ),
        ConsoleCommandSpec(
            name: "take_province",
            category: .mapAndCountries,
            usage: "take_province <province> [tag]",
            summary: "Take a province from its current owner for your country (or [tag]).",
            isCheat: true,
            argKinds: [.province, .country]
        ),
        ConsoleCommandSpec(
            name: "annex",
            category: .mapAndCountries,
            usage: "annex <target_tag> [receiver_tag]",
            summary: "Annex all provinces of <target_tag> into [receiver_tag] (default: your country).",
            isCheat: true,
            argKinds: [.country, .country]
        ),
        ConsoleCommandSpec(
            name: "release",
            category: .mapAndCountries,
            usage: "release <tag>",
            summary: "Release a country as independent from its cores (or free a subject).",
            isCheat: true,
            argKinds: [.country]
        ),
        ConsoleCommandSpec(
            name: "tag",
            aliases: ["play"],
            category: .mapAndCountries,
            usage: "tag <country_tag>",
            summary: "Switch to play as any living country.",
            isCheat: true,
            argKinds: [.country]
        ),

        // Characters & Events
        ConsoleCommandSpec(
            name: "kill_ruler",
            aliases: ["kill"],
            category: .charactersAndEvents,
            usage: "kill_ruler [tag_or_character]",
            summary: "Kill a country's ruler (triggering succession) or a named character.",
            isCheat: true,
            argKinds: [.characterOrCountry]
        ),
        ConsoleCommandSpec(
            name: "make_ruler",
            aliases: ["ruler"],
            category: .charactersAndEvents,
            usage: "make_ruler [tag] [dip mar stew int lrn]",
            summary: "Create and install a new ruler for a country (random or chosen 0-20 skills).",
            isCheat: true,
            argKinds: [.country, .number, .number, .number, .number, .number]
        ),
        ConsoleCommandSpec(
            name: "event",
            category: .charactersAndEvents,
            usage: "event <event_id> [tag]",
            summary: "Force-fire any event by ID for a country (default: your country).",
            isCheat: true,
            argKinds: [.eventID, .country]
        ),
        ConsoleCommandSpec(
            name: "mission",
            aliases: ["finish_mission"],
            category: .charactersAndEvents,
            usage: "mission <mission_key> [tag]",
            summary: "Force-complete a mission in a country's active tree and grant its rewards.",
            isCheat: true,
            argKinds: [.missionKey, .country]
        ),
        ConsoleCommandSpec(
            name: "war",
            category: .charactersAndEvents,
            usage: "war <defender_tag>  or  war <attacker_tag> <defender_tag>",
            summary: "Start a war immediately between two countries.",
            isCheat: true,
            argKinds: [.country, .country]
        ),
        ConsoleCommandSpec(
            name: "peace",
            aliases: ["end_war"],
            category: .charactersAndEvents,
            usage: "peace [tag1] [tag2]",
            summary: "End all wars of [tag1] (default: your country), or the war between [tag1] and [tag2].",
            isCheat: true,
            argKinds: [.country, .country]
        ),

        // Intrigue, Great Powers & Ages
        ConsoleCommandSpec(
            name: "plot_start",
            category: .intrigueAndPowers,
            usage: "plot_start <kind> <target_character_or_tag> [plotter_tag]",
            summary: "Start a plot (murder, claim_throne, noble_coup, sway, seduce, blackmail).",
            isCheat: true,
            argKinds: [.plotKind, .characterOrCountry, .country]
        ),
        ConsoleCommandSpec(
            name: "plot_end",
            category: .intrigueAndPowers,
            usage: "plot_end [plot_id|all] [tag]",
            summary: "End a plot by ID or abandon all active plots for a country.",
            isCheat: true,
            argKinds: [.freeText, .country]
        ),
        ConsoleCommandSpec(
            name: "reveal_secrets",
            category: .intrigueAndPowers,
            usage: "reveal_secrets [tag]",
            summary: "Reveal all secrets of a country's court (or the whole world) to you.",
            isCheat: true,
            argKinds: [.country]
        ),
        ConsoleCommandSpec(
            name: "gp_score",
            category: .intrigueAndPowers,
            usage: "gp_score <amount> [tag]",
            summary: "Add or remove Great Power score bonus and refresh rankings.",
            isCheat: true,
            argKinds: [.number, .country]
        ),
        ConsoleCommandSpec(
            name: "age",
            category: .intrigueAndPowers,
            usage: "age <discovery|reformation|absolutism|revolutions>",
            summary: "Switch the world immediately to another historical Age.",
            isCheat: true,
            argKinds: [.age]
        ),
        ConsoleCommandSpec(
            name: "splendor",
            category: .intrigueAndPowers,
            usage: "splendor <amount> [tag]",
            summary: "Add or remove Age splendor for a country (default: your country).",
            isCheat: true,
            argKinds: [.number, .country]
        ),

        // View & Debug
        ConsoleCommandSpec(
            name: "fow",
            aliases: ["fog", "ti"],
            category: .viewAndDebug,
            usage: "fow [on|off]",
            summary: "Toggle or set Fog of War (marks game as cheated).",
            isCheat: true,
            argKinds: [.freeText]
        ),
        ConsoleCommandSpec(
            name: "ai_plans",
            category: .viewAndDebug,
            usage: "ai_plans [tag]",
            summary: "Show a country's AI goal, ruler traits, and strategic targets (marks game as cheated).",
            isCheat: true,
            argKinds: [.country]
        ),
        ConsoleCommandSpec(
            name: "speed",
            category: .viewAndDebug,
            usage: "speed <0..5|pause>",
            summary: "Set game speed (0/pause through 5). Viewing only — does not mark cheated.",
            isCheat: false,
            argKinds: [.speed]
        ),
        ConsoleCommandSpec(
            name: "stats",
            category: .viewAndDebug,
            usage: "stats [tag|world]",
            summary: "Show country or world statistics. Viewing only — does not mark cheated.",
            isCheat: false,
            argKinds: [.country]
        ),
        ConsoleCommandSpec(
            name: "help",
            category: .viewAndDebug,
            usage: "help [command]",
            summary: "List all commands or show details for one command. Does not mark cheated.",
            isCheat: false,
            argKinds: [.command]
        )
    ]

    /// Lookup table from canonical name or alias (lowercased) to spec.
    public static let specByName: [String: ConsoleCommandSpec] = {
        var map: [String: ConsoleCommandSpec] = [:]
        for spec in commands {
            map[spec.name.lowercased()] = spec
            for alias in spec.aliases {
                map[alias.lowercased()] = spec
            }
        }
        return map
    }()

    /// Splits a console command line into tokens, respecting `"double quoted"` phrases.
    public static func tokenize(_ input: String) -> [String] {
        var tokens: [String] = []
        var current = ""
        var inQuotes = false
        for ch in input {
            if ch == "\"" {
                inQuotes.toggle()
            } else if ch.isWhitespace && !inQuotes {
                if !current.isEmpty {
                    tokens.append(current)
                    current.removeAll(keepingCapacity: true)
                }
            } else {
                current.append(ch)
            }
        }
        if !current.isEmpty {
            tokens.append(current)
        }
        return tokens
    }

    /// Quotes a token if it contains whitespace.
    public static func quoteIfNeeded(_ text: String) -> String {
        text.contains(where: { $0.isWhitespace }) ? "\"\(text)\"" : text
    }
}

// MARK: - GameSession Console Execution & Auto-complete

extension GameSession {

    /// Executes a console command string through `GameSession`.
    /// Refuses all commands in multiplayer and Ironman mode.
    @discardableResult
    public func executeConsoleCommand(_ rawInput: String) -> ConsoleCommandResult {
        let trimmed = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return ConsoleCommandResult(command: "", succeeded: false, output: "Enter a command, or type 'help' for a list.")
        }

        if let reason = consoleBlockReason {
            return ConsoleCommandResult(command: trimmed, succeeded: false, output: reason)
        }

        recordConsoleHistory(trimmed)

        let tokens = ConsoleEngine.tokenize(trimmed)
        guard let head = tokens.first else {
            return ConsoleCommandResult(command: trimmed, succeeded: false, output: "Enter a command, or type 'help' for a list.")
        }
        let cmdName = head.lowercased()
        let args = Array(tokens.dropFirst())

        guard let spec = ConsoleEngine.specByName[cmdName] else {
            return ConsoleCommandResult(
                command: trimmed,
                succeeded: false,
                output: "Unknown command '\(head)'. Type 'help' to list commands."
            )
        }

        let (ok, message) = dispatchConsoleCommand(spec: spec, args: args)
        var newlyCheated = false
        var finalOutput = message

        if ok && spec.isCheat {
            if !simulation.world.cheated {
                simulation.world.cheated = true
                newlyCheated = true
                finalOutput += "\nAchievements disabled for this game."
            }
            slowAlertCache = nil
            bumpRevision()
        } else if ok {
            bumpRevision()
        }

        return ConsoleCommandResult(
            command: trimmed,
            succeeded: ok,
            output: finalOutput,
            isCheat: spec.isCheat,
            newlyMarkedCheated: newlyCheated
        )
    }

    private func recordConsoleHistory(_ command: String) {
        if consoleHistory.last != command {
            consoleHistory.append(command)
            if consoleHistory.count > 100 {
                consoleHistory.removeFirst(consoleHistory.count - 100)
            }
        }
    }

    // MARK: - Command Dispatch

    private func dispatchConsoleCommand(spec: ConsoleCommandSpec, args: [String]) -> (Bool, String) {
        switch spec.name {
        case "help":           return cmdHelp(args)
        case "stats":          return cmdStats(args)
        case "speed":          return cmdSpeed(args)
        case "fow":            return cmdFogOfWar(args)
        case "ai_plans":       return cmdAIPlans(args)
        case "cash":           return cmdCash(args)
        case "manpower":       return cmdManpower(args)
        case "prestige":       return cmdPrestige(args)
        case "stability":      return cmdStability(args)
        case "legitimacy":     return cmdLegitimacy(args)
        case "tech":           return cmdTech(args)
        case "give_province":  return cmdGiveProvince(args)
        case "take_province":  return cmdTakeProvince(args)
        case "annex":          return cmdAnnex(args)
        case "release":        return cmdRelease(args)
        case "tag":            return cmdTag(args)
        case "kill_ruler":     return cmdKillRuler(args)
        case "make_ruler":     return cmdMakeRuler(args)
        case "event":          return cmdEvent(args)
        case "mission":        return cmdMission(args)
        case "war":            return cmdWar(args)
        case "peace":          return cmdPeace(args)
        case "plot_start":     return cmdPlotStart(args)
        case "plot_end":       return cmdPlotEnd(args)
        case "reveal_secrets": return cmdRevealSecrets(args)
        case "gp_score":       return cmdGPScore(args)
        case "age":            return cmdAge(args)
        case "splendor":       return cmdSplendor(args)
        default:
            return (false, "Command '\(spec.name)' is not implemented.")
        }
    }

    // MARK: - Resolvers

    private func defaultCountry() -> CountryID? {
        playerCountry
    }

    private func resolveCountry(_ token: String) -> CountryID? {
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let upper = trimmed.uppercased()
        if let byTag = simulation.world.countries.id(forTag: upper) {
            return byTag
        }
        let lower = trimmed.lowercased()
        let names = simulation.world.countries.name
        if let exact = (0..<names.count).first(where: { names[$0].lowercased() == lower }) {
            return CountryID(exact)
        }
        return nil
    }

    private func resolveOptionalCountry(_ token: String?) -> Result<CountryID, ConsoleParseError> {
        if let token {
            guard let cid = resolveCountry(token) else {
                return .failure(ConsoleParseError("Unknown country '\(token)'. Use a 3-letter tag (e.g. TUR) or exact country name."))
            }
            return .success(cid)
        }
        guard let player = defaultCountry() else {
            return .failure(ConsoleParseError("No active player country. Specify a country tag."))
        }
        return .success(player)
    }

    private func resolveProvince(_ token: String) -> ProvinceID? {
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let pCount = simulation.world.provinces.count
        if let idx = Int(trimmed), idx >= 0, idx < pCount {
            return ProvinceID(idx)
        }
        let lower = trimmed.lowercased()
        if let byName = (0..<pCount).first(where: { simulation.world.provinces.name[$0].lowercased() == lower }) {
            return ProvinceID(byName)
        }
        return nil
    }

    private func resolveCharacter(_ token: String) -> CharacterID? {
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let chars = simulation.world.people.characters
        if let idx = Int(trimmed), idx >= 0, idx < chars.count {
            return CharacterID(idx)
        }
        let lower = trimmed.lowercased()
        if let byKey = (0..<chars.count).first(where: { chars.key[$0].lowercased() == lower && chars.death[$0] == nil }) {
            return CharacterID(byKey)
        }
        if let byName = (0..<chars.count).first(where: { chars.name[$0].lowercased() == lower && chars.death[$0] == nil }) {
            return CharacterID(byName)
        }
        if let anyByName = (0..<chars.count).first(where: { chars.name[$0].lowercased() == lower }) {
            return CharacterID(anyByName)
        }
        return nil
    }

    private func countryLabel(_ cid: CountryID) -> String {
        "\(simulation.world.countries.name[cid.index]) (\(simulation.world.countries.tag[cid.index]))"
    }

    private struct ConsoleParseError: Error {
        let message: String
        init(_ message: String) { self.message = message }
    }

    // MARK: - View & Debug Commands

    private func cmdHelp(_ args: [String]) -> (Bool, String) {
        if let query = args.first {
            guard let spec = ConsoleEngine.specByName[query.lowercased()] else {
                return (false, "No help entry for '\(query)'. Type 'help' to list all commands.")
            }
            var lines: [String] = []
            lines.append("\(spec.name) — \(spec.summary)")
            lines.append("Usage: \(spec.usage)")
            if !spec.aliases.isEmpty {
                lines.append("Aliases: \(spec.aliases.joined(separator: ", "))")
            }
            lines.append(spec.isCheat ? "Cheat: yes (disables achievements)." : "Cheat: no (viewing/speed only).")
            return (true, lines.joined(separator: "\n"))
        }

        var lines: [String] = ["Available console commands (type 'help <command>' for details):"]
        for cat in ConsoleCommandCategory.allCases {
            let group = ConsoleEngine.commands.filter { $0.category == cat }
            guard !group.isEmpty else { continue }
            lines.append("[\(cat.rawValue)]")
            for spec in group {
                let tag = spec.isCheat ? "" : " [view]"
                lines.append("  \(spec.usage)\(tag) — \(spec.summary)")
            }
        }
        return (true, lines.joined(separator: "\n"))
    }

    private func cmdSpeed(_ args: [String]) -> (Bool, String) {
        guard let raw = args.first?.lowercased() else {
            return (false, "Usage: speed <0..5|pause>")
        }
        let target: GameSpeed
        if raw == "pause" || raw == "paused" || raw == "0" {
            target = .paused
        } else if let n = Int(raw), let s = GameSpeed(rawValue: n) {
            target = s
        } else {
            return (false, "Invalid speed '\(raw)'. Use 0 (or pause) through 5.")
        }
        speed = target
        return (true, target == .paused ? "Game paused." : "Game speed set to \(target.rawValue).")
    }

    private func cmdStats(_ args: [String]) -> (Bool, String) {
        if let first = args.first, first.lowercased() == "world" {
            let w = simulation.world
            var aliveCountries = 0
            for c in w.countries.ids where !w.provinces(ownedBy: c).isEmpty {
                aliveCountries += 1
            }
            let totalPop = w.provinces.population.reduce(0, +)
            let activeArmies = (0..<w.military.armies.count).filter { w.military.armies.alive[$0] }.count
            let activePlots = (0..<w.intrigue.plots.count).filter { w.intrigue.plots.active[$0] }.count
            let lines = [
                "World stats (\(date.description)):",
                "  Age: \(w.ages.currentAge.displayName) | Fog of War: \(w.fogOfWar ? "on" : "off") | Cheated: \(w.cheated ? "yes" : "no")",
                "  Living countries: \(aliveCountries) / \(w.countries.count) | Provinces: \(w.provinces.count)",
                "  Population: \(Int(totalPop)) | Active armies: \(activeArmies) | Active wars: \(w.diplomacy.wars.count)",
                "  Active plots: \(activePlots) | Secrets: \(w.intrigue.secrets.count)"
            ]
            return (true, lines.joined(separator: "\n"))
        }

        let cid: CountryID
        switch resolveOptionalCountry(args.first) {
        case .success(let c): cid = c
        case .failure(let err): return (false, err.message)
        }

        let w = simulation.world
        let ci = cid.index
        let provs = w.provinces(ownedBy: cid)
        let totalDev = provs.reduce(0) { $0 + w.provinces.development[$1.index] }
        var soldiers = 0
        let armies = w.military.armies
        for i in 0..<armies.count where armies.alive[i] && armies.owner[i] == cid && !armies.isRebel[i] {
            for reg in armies.regiments[i] {
                soldiers += reg.men
            }
        }
        let adm = w.tech.level(cid, .administrative)
        let dip = w.tech.level(cid, .diplomatic)
        let mil = w.tech.level(cid, .military)
        let gpRank = w.greatPowers.rank.indices.contains(ci) ? w.greatPowers.rank[ci] : 0
        let gpScore = w.greatPowers.score(of: cid)
        let splendor = w.ages.splendor.indices.contains(ci) ? w.ages.splendor[ci] : 0
        let crownPct = Int((w.government.crownPower[ci] * 100.0).rounded())
        let rulerName = w.countries.ruler[ci].map { w.people.characters.name[$0.index] } ?? "Regency"
        let wars = w.diplomacy.activeWars(for: cid).count
        let plots = PlotSystem.activePlots(in: w, forPlotterCountry: cid).count

        let lines = [
            "Stats for \(countryLabel(cid)) (\(date.description)):",
            "  Ruler: \(rulerName) | Provinces: \(provs.count) | Development: \(totalDev)",
            "  Treasury: \(String(format: "%.1f", w.countries.treasury[ci])) (net \(String(format: "%+.1f", w.countries.lastMonthlyIncome[ci] - w.countries.lastMonthlyExpenses[ci]))/mo)",
            "  Manpower: \(Int(w.military.manpower[ci])) | Soldiers: \(soldiers) | Active wars: \(wars)",
            "  Prestige: \(String(format: "%.1f", w.countries.prestige[ci])) | Stability: \(w.government.stability[ci]) | Crown power: \(crownPct)%",
            "  Tech: ADM \(adm) / DIP \(dip) / MIL \(mil) | Splendor: \(Int(splendor)) (\(w.ages.currentAge.displayName))",
            "  Great Power: \(gpRank > 0 ? "#\(gpRank)" : "Unranked") (score \(String(format: "%.1f", gpScore))) | Active plots: \(plots)"
        ]
        return (true, lines.joined(separator: "\n"))
    }

    private func cmdFogOfWar(_ args: [String]) -> (Bool, String) {
        if let arg = args.first?.lowercased() {
            if arg == "on" || arg == "true" || arg == "1" {
                simulation.world.fogOfWar = true
            } else if arg == "off" || arg == "false" || arg == "0" {
                simulation.world.fogOfWar = false
            } else {
                return (false, "Usage: fow [on|off]")
            }
        } else {
            simulation.world.fogOfWar.toggle()
        }
        let state = simulation.world.fogOfWar ? "enabled" : "disabled (entire map revealed)"
        return (true, "Fog of War \(state).")
    }

    private func cmdAIPlans(_ args: [String]) -> (Bool, String) {
        let cid: CountryID
        switch resolveOptionalCountry(args.first) {
        case .success(let c): cid = c
        case .failure(let err): return (false, err.message)
        }

        let w = simulation.world
        let summary = aiGoalSummary(for: cid)
        let traits = AIGoalSystem.traitProfile(for: cid, in: w)
        let conquer = AIGoalSystem.activeConquerProvinces(for: cid, date: date, in: w)
            .prefix(5).map { w.provinces.name[$0.index] }
        let allies = AIGoalSystem.activeAllyTargets(for: cid, date: date, in: w)
            .prefix(5).map { w.countries.tag[$0.index] }
        let vassals = AIGoalSystem.activeVassalizeTargets(for: cid, date: date, in: w)
            .prefix(5).map { w.countries.tag[$0.index] }
        let buildFocus = AIGoalSystem.activeBuildFocus(for: cid, date: date, in: w)?.rawValue ?? "none"
        let mode = AIGoalSystem.isFreeMode(for: cid, in: w) ? "Free" : "Historical"

        var lines = [
            "AI plans for \(countryLabel(cid)) (\(mode) AI):",
            "  Goal: \(summary)",
            "  Ruler tendency: war x\(String(format: "%.2f", traits.warMultiplier)), diplomacy x\(String(format: "%.2f", traits.diplomacyWeight)), economy x\(String(format: "%.2f", traits.economyWeight))",
            "  Build focus: \(buildFocus)"
        ]
        if !conquer.isEmpty { lines.append("  Conquer targets: \(conquer.joined(separator: ", "))") }
        if !allies.isEmpty { lines.append("  Ally targets: \(allies.joined(separator: ", "))") }
        if !vassals.isEmpty { lines.append("  Vassalize targets: \(vassals.joined(separator: ", "))") }
        return (true, lines.joined(separator: "\n"))
    }

    // MARK: - Resource Commands

    private func cmdCash(_ args: [String]) -> (Bool, String) {
        guard let rawAmount = args.first, let amount = Double(rawAmount), amount.isFinite else {
            return (false, "Usage: cash <amount> [tag]")
        }
        let cid: CountryID
        switch resolveOptionalCountry(args.count > 1 ? args[1] : nil) {
        case .success(let c): cid = c
        case .failure(let err): return (false, err.message)
        }
        simulation.world.countries.treasury[cid.index] += amount
        let now = simulation.world.countries.treasury[cid.index]
        return (true, "Added \(String(format: "%+.1f", amount)) ducats to \(countryLabel(cid)) (treasury: \(String(format: "%.1f", now))).")
    }

    private func cmdManpower(_ args: [String]) -> (Bool, String) {
        guard let rawAmount = args.first, let amount = Double(rawAmount), amount.isFinite else {
            return (false, "Usage: manpower <amount> [tag]")
        }
        let cid: CountryID
        switch resolveOptionalCountry(args.count > 1 ? args[1] : nil) {
        case .success(let c): cid = c
        case .failure(let err): return (false, err.message)
        }
        let provs = simulation.world.provinces(ownedBy: cid)
        guard !provs.isEmpty else {
            return (false, "\(countryLabel(cid)) owns no provinces to draw manpower from.")
        }
        // Under Phase 20.9 real-people manpower, fit men are ~20% of peasant/noble/burgher population.
        // Scale population change in the capital (or first owned province) so `refreshManpower` reflects the requested men.
        let targetProv = simulation.world.countries.capital[cid.index] ?? provs[0]
        let popDelta = amount * 5.0
        let popRange = simulation.world.pops.range(for: targetProv)
        var adjusted = false
        for row in popRange where simulation.world.pops.socialClass[row] == .peasants {
            let next = max(100.0, simulation.world.pops.size[row] + popDelta)
            simulation.world.pops.size[row] = next
            adjusted = true
            break
        }
        if !adjusted, let firstRow = popRange.first {
            simulation.world.pops.size[firstRow] = max(100.0, simulation.world.pops.size[firstRow] + popDelta)
        }
        // Sync province cached population and recompute country manpower.
        let provPop = popRange.reduce(0.0) { $0 + simulation.world.pops.size[$1] }
        simulation.world.provinces.population[targetProv.index] = provPop
        ArmySystem.refreshManpower(&simulation.world, cid)
        let now = Int(simulation.world.military.manpower[cid.index])
        return (true, "Adjusted manpower for \(countryLabel(cid)) (available manpower: \(now)).")
    }

    private func cmdPrestige(_ args: [String]) -> (Bool, String) {
        guard let rawAmount = args.first, let amount = Double(rawAmount), amount.isFinite else {
            return (false, "Usage: prestige <amount> [tag]")
        }
        let cid: CountryID
        switch resolveOptionalCountry(args.count > 1 ? args[1] : nil) {
        case .success(let c): cid = c
        case .failure(let err): return (false, err.message)
        }
        let clamped = max(-100.0, min(100.0, simulation.world.countries.prestige[cid.index] + amount))
        simulation.world.countries.prestige[cid.index] = clamped
        return (true, "Prestige for \(countryLabel(cid)) is now \(String(format: "%.1f", clamped)).")
    }

    private func cmdStability(_ args: [String]) -> (Bool, String) {
        guard let rawAmount = args.first, let amount = Int(rawAmount) else {
            return (false, "Usage: stability <amount> [tag]")
        }
        let cid: CountryID
        switch resolveOptionalCountry(args.count > 1 ? args[1] : nil) {
        case .success(let c): cid = c
        case .failure(let err): return (false, err.message)
        }
        let next = max(-3, min(3, simulation.world.government.stability[cid.index] + amount))
        simulation.world.government.stability[cid.index] = next
        return (true, "Stability for \(countryLabel(cid)) is now \(next).")
    }

    private func cmdLegitimacy(_ args: [String]) -> (Bool, String) {
        guard let rawAmount = args.first, let amount = Double(rawAmount), amount.isFinite else {
            return (false, "Usage: legitimacy <amount> [tag]")
        }
        let cid: CountryID
        switch resolveOptionalCountry(args.count > 1 ? args[1] : nil) {
        case .success(let c): cid = c
        case .failure(let err): return (false, err.message)
        }
        let next = max(0.0, min(1.0, simulation.world.government.crownPower[cid.index] + (amount / 100.0)))
        simulation.world.government.crownPower[cid.index] = next
        let pct = Int((next * 100.0).rounded())
        return (true, "Legitimacy (crown power) for \(countryLabel(cid)) is now \(pct)%.")
    }

    private func cmdTech(_ args: [String]) -> (Bool, String) {
        guard let rawLevels = args.first, let delta = Int(rawLevels) else {
            return (false, "Usage: tech <levels> [adm|dip|mil|all] [tag]")
        }
        var tracks: [TechTrack] = TechTrack.allCases
        var countryToken: String? = nil

        if args.count >= 2 {
            let second = args[1].lowercased()
            switch second {
            case "adm", "admin", "administrative":
                tracks = [.administrative]
                countryToken = args.count >= 3 ? args[2] : nil
            case "dip", "diplo", "diplomatic":
                tracks = [.diplomatic]
                countryToken = args.count >= 3 ? args[2] : nil
            case "mil", "military":
                tracks = [.military]
                countryToken = args.count >= 3 ? args[2] : nil
            case "all":
                tracks = TechTrack.allCases
                countryToken = args.count >= 3 ? args[2] : nil
            default:
                // Allow shorthand `tech 2 TUR`
                if resolveCountry(args[1]) != nil {
                    countryToken = args[1]
                } else {
                    return (false, "Unknown tech track '\(args[1])'. Use adm, dip, mil, or all.")
                }
            }
        }

        let cid: CountryID
        switch resolveOptionalCountry(countryToken) {
        case .success(let c): cid = c
        case .failure(let err): return (false, err.message)
        }

        for track in tracks {
            let cur = simulation.world.tech.level(cid, track)
            simulation.world.tech.setLevel(cid, track, cur + delta)
        }
        let adm = simulation.world.tech.level(cid, .administrative)
        let dip = simulation.world.tech.level(cid, .diplomatic)
        let mil = simulation.world.tech.level(cid, .military)
        return (true, "Tech for \(countryLabel(cid)) is now ADM \(adm) / DIP \(dip) / MIL \(mil).")
    }

    // MARK: - Map & Country Commands

    private func cmdGiveProvince(_ args: [String]) -> (Bool, String) {
        guard let provToken = args.first else {
            return (false, "Usage: give_province <province> [tag]")
        }
        guard let pid = resolveProvince(provToken) else {
            return (false, "Unknown province '\(provToken)'. Use a province ID, key, or name.")
        }
        let recipient: CountryID
        switch resolveOptionalCountry(args.count > 1 ? args[1] : nil) {
        case .success(let c): recipient = c
        case .failure(let err): return (false, err.message)
        }
        return transferProvinceViaConsole(pid, to: recipient)
    }

    private func cmdTakeProvince(_ args: [String]) -> (Bool, String) {
        guard let provToken = args.first else {
            return (false, "Usage: take_province <province> [tag]")
        }
        guard let pid = resolveProvince(provToken) else {
            return (false, "Unknown province '\(provToken)'. Use a province ID, key, or name.")
        }
        let recipient: CountryID
        switch resolveOptionalCountry(args.count > 1 ? args[1] : nil) {
        case .success(let c): recipient = c
        case .failure(let err): return (false, err.message)
        }
        return transferProvinceViaConsole(pid, to: recipient)
    }

    private func transferProvinceViaConsole(_ pid: ProvinceID, to recipient: CountryID) -> (Bool, String) {
        let prevOwner = simulation.world.provinces.owner[pid.index]
        if prevOwner == recipient {
            return (true, "\(simulation.world.provinces.name[pid.index]) is already owned by \(countryLabel(recipient)).")
        }
        if let prevOwner {
            simulation.world.transferProvince(pid, to: recipient, from: prevOwner)
            if simulation.world.provinces(ownedBy: prevOwner).isEmpty {
                simulation.world.cleanupAnnexedCountry(prevOwner)
            }
            ArmySystem.refreshManpower(&simulation.world, prevOwner)
        } else {
            simulation.world.provinces.owner[pid.index] = recipient
            simulation.world.provinces.occupiedBy[pid.index] = nil
            simulation.world.provinces.occupationTarget[pid.index] = nil
            simulation.world.provinces.occupationProgressDays[pid.index] = 0
            simulation.world.provinces.holder[pid.index] = nil
        }
        if simulation.world.countries.capital[recipient.index] == nil {
            simulation.world.countries.capital[recipient.index] = pid
        }
        ArmySystem.refreshManpower(&simulation.world, recipient)
        GreatPowersSystem.refreshRankings(&simulation.world, advanceGrace: false)
        rebuildLabels()
        rebuildTownIcons()
        return (true, "Transferred \(simulation.world.provinces.name[pid.index]) to \(countryLabel(recipient)).")
    }

    private func cmdAnnex(_ args: [String]) -> (Bool, String) {
        guard let targetToken = args.first else {
            return (false, "Usage: annex <target_tag> [receiver_tag]")
        }
        guard let target = resolveCountry(targetToken) else {
            return (false, "Unknown country '\(targetToken)'.")
        }
        let receiver: CountryID
        switch resolveOptionalCountry(args.count > 1 ? args[1] : nil) {
        case .success(let c): receiver = c
        case .failure(let err): return (false, err.message)
        }
        guard target != receiver else {
            return (false, "A country cannot annex itself.")
        }
        let targetProvs = simulation.world.provinces(ownedBy: target)
        guard !targetProvs.isEmpty else {
            return (false, "\(countryLabel(target)) owns no provinces to annex.")
        }
        for pid in targetProvs {
            simulation.world.transferProvince(pid, to: receiver, from: target)
        }
        simulation.world.cleanupAnnexedCountry(target)
        // Clean up any wars where target was the sole leader.
        let targetWars = simulation.world.diplomacy.activeWars(for: target)
        for war in targetWars {
            if war.attackers.first == target || war.defenders.first == target {
                clearOccupations(for: war)
                simulation.world.diplomacy.endWar(id: war.id)
            }
        }
        ArmySystem.refreshManpower(&simulation.world, receiver)
        ArmySystem.refreshManpower(&simulation.world, target)
        GreatPowersSystem.refreshRankings(&simulation.world, advanceGrace: false)
        rebuildLabels()
        rebuildTownIcons()
        return (true, "\(countryLabel(receiver)) annexed \(countryLabel(target)) (\(targetProvs.count) provinces).")
    }

    private func cmdRelease(_ args: [String]) -> (Bool, String) {
        guard let tagToken = args.first else {
            return (false, "Usage: release <tag>")
        }
        guard let target = resolveCountry(tagToken) else {
            return (false, "Unknown country '\(tagToken)'.")
        }

        // If target is already landed and a subject, free it.
        let owned = simulation.world.provinces(ownedBy: target)
        if !owned.isEmpty {
            if simulation.world.countries.overlord[target.index] != nil {
                simulation.world.countries.overlord[target.index] = nil
                simulation.world.countries.subjectType[target.index] = nil
                GreatPowersSystem.refreshRankings(&simulation.world, advanceGrace: false)
                return (true, "Released \(countryLabel(target)) as an independent realm.")
            }
            return (false, "\(countryLabel(target)) already exists and is independent.")
        }

        // Otherwise, gather all non-wasteland provinces where target holds a core.
        var coreProvs: [ProvinceID] = []
        for p in 0..<simulation.world.provinces.count {
            if simulation.world.provinces.cores[p].contains(target) {
                coreProvs.append(ProvinceID(p))
            }
        }
        guard !coreProvs.isEmpty else {
            return (false, "\(countryLabel(target)) has no core provinces on the map to release.")
        }

        var prevOwners: Set<CountryID> = []
        for pid in coreProvs {
            if let prev = simulation.world.provinces.owner[pid.index], prev != target {
                prevOwners.insert(prev)
                simulation.world.transferProvince(pid, to: target, from: prev)
            } else {
                simulation.world.provinces.owner[pid.index] = target
            }
        }
        for prev in prevOwners {
            if simulation.world.provinces(ownedBy: prev).isEmpty {
                simulation.world.cleanupAnnexedCountry(prev)
            }
            ArmySystem.refreshManpower(&simulation.world, prev)
        }

        simulation.world.countries.overlord[target.index] = nil
        simulation.world.countries.subjectType[target.index] = nil
        simulation.world.countries.capital[target.index] = coreProvs.max(by: {
            simulation.world.provinces.development[$0.index] < simulation.world.provinces.development[$1.index]
        })
        if simulation.world.countries.ruler[target.index] == nil
            || !simulation.world.people.characters.isAlive(simulation.world.countries.ruler[target.index]!) {
            let newRuler = CharacterSystem.invent(
                &simulation.world,
                court: target,
                date: date,
                random: &simulation.random,
                dynasty: nil
            )
            simulation.world.countries.ruler[target.index] = newRuler
        }
        ArmySystem.refreshManpower(&simulation.world, target)
        GreatPowersSystem.refreshRankings(&simulation.world, advanceGrace: false)
        rebuildLabels()
        rebuildTownIcons()
        return (true, "Released \(countryLabel(target)) with \(coreProvs.count) core province(s).")
    }

    private func cmdTag(_ args: [String]) -> (Bool, String) {
        guard let token = args.first else {
            return (false, "Usage: tag <country_tag>")
        }
        guard let target = resolveCountry(token) else {
            return (false, "Unknown country '\(token)'.")
        }
        guard !simulation.world.provinces(ownedBy: target).isEmpty else {
            return (false, "Cannot play as \(countryLabel(target)): it owns no provinces.")
        }
        switchPlayer(to: target)
        return (true, "Now playing as \(countryLabel(target)).")
    }

    // MARK: - Character, Event, Mission & War Commands

    private func cmdKillRuler(_ args: [String]) -> (Bool, String) {
        if let token = args.first {
            if let cid = resolveCountry(token) {
                guard let ruler = simulation.world.countries.ruler[cid.index],
                      simulation.world.people.characters.isAlive(ruler) else {
                    return (false, "\(countryLabel(cid)) has no living ruler.")
                }
                let name = simulation.world.people.characters.name[ruler.index]
                CharacterSystem.kill(&simulation.world, ruler, date: date, random: &simulation.random)
                return (true, "Killed ruler \(name) of \(countryLabel(cid)).")
            }
            if let ch = resolveCharacter(token) {
                guard simulation.world.people.characters.isAlive(ch) else {
                    return (false, "\(simulation.world.people.characters.name[ch.index]) is already dead.")
                }
                let name = simulation.world.people.characters.name[ch.index]
                CharacterSystem.kill(&simulation.world, ch, date: date, random: &simulation.random)
                return (true, "Killed character \(name).")
            }
            return (false, "Unknown country or character '\(token)'.")
        }

        guard let player = defaultCountry() else {
            return (false, "No active player country. Specify a tag or character.")
        }
        guard let ruler = simulation.world.countries.ruler[player.index],
              simulation.world.people.characters.isAlive(ruler) else {
            return (false, "\(countryLabel(player)) has no living ruler.")
        }
        let name = simulation.world.people.characters.name[ruler.index]
        CharacterSystem.kill(&simulation.world, ruler, date: date, random: &simulation.random)
        return (true, "Killed ruler \(name) of \(countryLabel(player)).")
    }

    private func cmdMakeRuler(_ args: [String]) -> (Bool, String) {
        // Supports:
        //   make_ruler
        //   make_ruler <tag>
        //   make_ruler <dip> <mar> <stew> <int> <lrn> [tag]
        //   make_ruler <tag> <dip> <mar> <stew> <int> <lrn>
        var cid: CountryID?
        var customSkills: [Int]?

        if args.isEmpty {
            cid = defaultCountry()
        } else if args.count == 1 {
            guard let resolved = resolveCountry(args[0]) else {
                return (false, "Unknown country '\(args[0])'. Usage: make_ruler [tag] [dip mar stew int lrn]")
            }
            cid = resolved
        } else if args.count == 5, args.allSatisfy({ Int($0) != nil }) {
            customSkills = args.compactMap { Int($0) }.map { max(0, min(20, $0)) }
            cid = defaultCountry()
        } else if args.count == 6 {
            if let resolved = resolveCountry(args[0]), args[1...5].allSatisfy({ Int($0) != nil }) {
                cid = resolved
                customSkills = args[1...5].compactMap { Int($0) }.map { max(0, min(20, $0)) }
            } else if let resolved = resolveCountry(args[5]), args[0...4].allSatisfy({ Int($0) != nil }) {
                cid = resolved
                customSkills = args[0...4].compactMap { Int($0) }.map { max(0, min(20, $0)) }
            } else {
                return (false, "Usage: make_ruler [tag] [dip mar stew int lrn]")
            }
        } else {
            return (false, "Usage: make_ruler [tag] [dip mar stew int lrn]")
        }

        guard let target = cid else {
            return (false, "No active player country. Specify a tag.")
        }
        let dynasty = simulation.world.countries.ruler[target.index].flatMap {
            simulation.world.people.characters.dynasty[$0.index]
        }
        let newRuler = CharacterSystem.invent(
            &simulation.world,
            court: target,
            date: date,
            random: &simulation.random,
            dynasty: dynasty
        )
        if let customSkills {
            simulation.world.people.characters.skills[newRuler.index] = customSkills
        }
        simulation.world.countries.ruler[target.index] = newRuler
        let name = simulation.world.people.characters.name[newRuler.index]
        let sk = simulation.world.people.characters.skills[newRuler.index]
        return (true, "Installed new ruler \(name) for \(countryLabel(target)) (DIP \(sk[0]) / MAR \(sk[1]) / STEW \(sk[2]) / INT \(sk[3]) / LRN \(sk[4])).")
    }

    private func cmdEvent(_ args: [String]) -> (Bool, String) {
        guard let eventID = args.first else {
            return (false, "Usage: event <event_id> [tag]")
        }
        let cid: CountryID
        switch resolveOptionalCountry(args.count > 1 ? args[1] : nil) {
        case .success(let c): cid = c
        case .failure(let err): return (false, err.message)
        }
        guard simulation.world.eventRules.event(id: eventID) != nil else {
            return (false, "Unknown event ID '\(eventID)'.")
        }
        let fired = EventSystem.trigger(&simulation.world, eventID: eventID, for: cid, date: date, force: true)
        guard fired else {
            return (false, "Could not fire event '\(eventID)' for \(countryLabel(cid)).")
        }
        return (true, "Fired event '\(eventID)' for \(countryLabel(cid)).")
    }

    private func cmdMission(_ args: [String]) -> (Bool, String) {
        guard let key = args.first else {
            return (false, "Usage: mission <mission_key> [tag]")
        }
        let cid: CountryID
        switch resolveOptionalCountry(args.count > 1 ? args[1] : nil) {
        case .success(let c): cid = c
        case .failure(let err): return (false, err.message)
        }
        guard let tree = MissionSystem.activeTree(for: cid, in: simulation.world) else {
            return (false, "\(countryLabel(cid)) has no active mission tree.")
        }
        guard let mission = tree.mission(key: key) else {
            return (false, "Unknown mission '\(key)' in \(countryLabel(cid))'s mission tree (\(tree.id)).")
        }
        let completed = MissionSystem.completeMission(&simulation.world, key: key, for: cid, date: date, force: true)
        guard completed else {
            return (false, "Mission '\(mission.name)' (\(key)) is already completed for \(countryLabel(cid)).")
        }
        return (true, "Completed mission '\(mission.name)' (\(key)) for \(countryLabel(cid)).")
    }

    private func cmdWar(_ args: [String]) -> (Bool, String) {
        let attacker: CountryID
        let defender: CountryID
        if args.count == 1 {
            guard let player = defaultCountry() else {
                return (false, "Usage: war <attacker_tag> <defender_tag>")
            }
            guard let def = resolveCountry(args[0]) else {
                return (false, "Unknown country '\(args[0])'.")
            }
            attacker = player
            defender = def
        } else if args.count >= 2 {
            guard let att = resolveCountry(args[0]) else {
                return (false, "Unknown country '\(args[0])'.")
            }
            guard let def = resolveCountry(args[1]) else {
                return (false, "Unknown country '\(args[1])'.")
            }
            attacker = att
            defender = def
        } else {
            return (false, "Usage: war <defender_tag>  or  war <attacker_tag> <defender_tag>")
        }

        guard attacker != defender else {
            return (false, "A country cannot declare war on itself.")
        }
        guard !simulation.world.diplomacy.isAtWar(attacker, defender) else {
            return (false, "\(countryLabel(attacker)) and \(countryLabel(defender)) are already at war.")
        }
        guard !simulation.world.provinces(ownedBy: attacker).isEmpty,
              !simulation.world.provinces(ownedBy: defender).isEmpty else {
            return (false, "Both countries must own at least one province to go to war.")
        }

        // Remove any truce first so console war starts cleanly without penalty.
        simulation.world.diplomacy.removeTreaty(.truce, between: attacker, and: defender)
        let defCap = simulation.world.countries.capital[defender.index]
            ?? simulation.world.provinces(ownedBy: defender).first
        let goal: WarGoal = defCap.map { WarGoal.conquerProvince($0) } ?? .superiority
        let result = simulation.world.declareWar(
            attacker: attacker,
            defender: defender,
            casusBelli: .claim,
            warGoal: goal,
            breakTruce: true,
            date: date
        )
        switch result {
        case .success(let war):
            return (true, "Started war '\(war.name)' between \(countryLabel(attacker)) and \(countryLabel(defender)).")
        case .failure(let err):
            return (false, "Could not start war: \(err)")
        }
    }

    private func cmdPeace(_ args: [String]) -> (Bool, String) {
        let first: CountryID
        switch resolveOptionalCountry(args.first) {
        case .success(let c): first = c
        case .failure(let err): return (false, err.message)
        }

        if args.count >= 2 {
            guard let second = resolveCountry(args[1]) else {
                return (false, "Unknown country '\(args[1])'.")
            }
            guard let war = simulation.world.diplomacy.activeWar(between: first, and: second) else {
                return (false, "\(countryLabel(first)) and \(countryLabel(second)) are not at war.")
            }
            clearOccupations(for: war)
            simulation.world.diplomacy.endWar(id: war.id)
            return (true, "Ended war '\(war.name)' with white peace.")
        }

        let wars = simulation.world.diplomacy.activeWars(for: first)
        guard !wars.isEmpty else {
            return (false, "\(countryLabel(first)) is not in any active war.")
        }
        for war in wars {
            clearOccupations(for: war)
            simulation.world.diplomacy.endWar(id: war.id)
        }
        return (true, "Ended \(wars.count) war(s) for \(countryLabel(first)) with white peace.")
    }

    private func clearOccupations(for war: War) {
        let participants = Set(war.attackers).union(war.defenders)
        for p in 0..<simulation.world.provinces.count {
            if let occ = simulation.world.provinces.occupiedBy[p],
               let own = simulation.world.provinces.owner[p],
               participants.contains(occ), participants.contains(own) {
                simulation.world.provinces.occupiedBy[p] = nil
                simulation.world.provinces.occupationTarget[p] = nil
                simulation.world.provinces.occupationProgressDays[p] = 0
            }
        }
    }

    // MARK: - Intrigue, Great Powers & Ages Commands

    private func cmdPlotStart(_ args: [String]) -> (Bool, String) {
        guard args.count >= 2 else {
            return (false, "Usage: plot_start <murder|claim_throne|noble_coup|sway|seduce|blackmail> <target_char_or_tag> [plotter_tag]")
        }
        guard let kind = PlotKind(rawValue: args[0].lowercased()) else {
            let valid = PlotKind.allCases.map(\.rawValue).joined(separator: ", ")
            return (false, "Unknown plot kind '\(args[0])'. Valid kinds: \(valid).")
        }

        let plotterCountry: CountryID
        switch resolveOptionalCountry(args.count >= 3 ? args[2] : nil) {
        case .success(let c): plotterCountry = c
        case .failure(let err): return (false, err.message)
        }
        guard let plotter = simulation.world.countries.ruler[plotterCountry.index],
              simulation.world.people.characters.isAlive(plotter) else {
            return (false, "\(countryLabel(plotterCountry)) has no living ruler to lead the plot.")
        }

        // Resolve target as country's ruler first, or as character.
        let targetChar: CharacterID
        let targetCountry: CountryID
        if let tc = resolveCountry(args[1]) {
            guard let ruler = simulation.world.countries.ruler[tc.index],
                  simulation.world.people.characters.isAlive(ruler) else {
                return (false, "\(countryLabel(tc)) has no living ruler to target.")
            }
            targetChar = ruler
            targetCountry = tc
        } else if let ch = resolveCharacter(args[1]) {
            guard simulation.world.people.characters.isAlive(ch) else {
                return (false, "\(simulation.world.people.characters.name[ch.index]) is no longer alive.")
            }
            guard let court = simulation.world.people.characters.court[ch.index] else {
                return (false, "\(simulation.world.people.characters.name[ch.index]) does not belong to any court.")
            }
            targetChar = ch
            targetCountry = court
        } else {
            return (false, "Unknown target '\(args[1])'. Specify a country tag or character name.")
        }

        let res = PlotSystem.startPlot(
            &simulation.world,
            kind: kind,
            plotter: plotter,
            plotterCountry: plotterCountry,
            target: targetChar,
            targetCountry: targetCountry,
            date: date
        )
        if let plotID = res.plotID {
            let tName = simulation.world.people.characters.name[targetChar.index]
            return (true, "Started \(kind.displayName) plot (#\(plotID)) by \(countryLabel(plotterCountry)) against \(tName).")
        } else {
            return (false, "Could not start plot: \(res.reason ?? "unknown reason").")
        }
    }

    private func cmdPlotEnd(_ args: [String]) -> (Bool, String) {
        let cid: CountryID
        switch resolveOptionalCountry(args.count >= 2 ? args[1] : nil) {
        case .success(let c): cid = c
        case .failure(let err): return (false, err.message)
        }

        if let first = args.first, first.lowercased() != "all" {
            guard let plotID = Int(first) else {
                return (false, "Usage: plot_end [plot_id|all] [tag]")
            }
            let ok = PlotSystem.abandonPlot(&simulation.world, plotID: plotID, by: cid)
            guard ok else {
                return (false, "No active plot #\(plotID) found for \(countryLabel(cid)).")
            }
            return (true, "Ended plot #\(plotID) for \(countryLabel(cid)).")
        }

        let active = PlotSystem.activePlots(in: simulation.world, forPlotterCountry: cid)
        guard !active.isEmpty else {
            return (false, "\(countryLabel(cid)) has no active plots.")
        }
        let ids = active.map { simulation.world.intrigue.plots.id[$0] }
        for pid in ids {
            _ = PlotSystem.abandonPlot(&simulation.world, plotID: pid, by: cid)
        }
        return (true, "Ended \(ids.count) active plot(s) for \(countryLabel(cid)).")
    }

    private func cmdRevealSecrets(_ args: [String]) -> (Bool, String) {
        guard let viewer = defaultCountry() else {
            return (false, "No active player country to reveal secrets to.")
        }
        var filterCountry: CountryID? = nil
        if let token = args.first {
            guard let resolved = resolveCountry(token) else {
                return (false, "Unknown country '\(token)'.")
            }
            filterCountry = resolved
        }

        var revealed = 0
        let total = simulation.world.intrigue.secrets.count
        for i in 0..<total {
            let owner = simulation.world.intrigue.secrets.owner[i]
            if let filterCountry, simulation.world.people.characters.court[owner.index] != filterCountry {
                continue
            }
            if !simulation.world.intrigue.secrets.knownBy[i].contains(viewer) {
                simulation.world.intrigue.secrets.knownBy[i].insert(viewer)
                revealed += 1
            }
        }
        let scope = filterCountry.map { "at \(countryLabel($0))" } ?? "across the world"
        return (true, "Revealed \(revealed) new secret(s) \(scope) to \(countryLabel(viewer)).")
    }

    private func cmdGPScore(_ args: [String]) -> (Bool, String) {
        guard let rawAmount = args.first, let amount = Double(rawAmount), amount.isFinite else {
            return (false, "Usage: gp_score <amount> [tag]")
        }
        let cid: CountryID
        switch resolveOptionalCountry(args.count > 1 ? args[1] : nil) {
        case .success(let c): cid = c
        case .failure(let err): return (false, err.message)
        }
        simulation.world.greatPowers.resize(countries: simulation.world.countries.count)
        simulation.world.greatPowers.scoreBonus[cid.index] += amount
        GreatPowersSystem.refreshRankings(&simulation.world, advanceGrace: false)
        let newScore = simulation.world.greatPowers.score(of: cid)
        let rank = simulation.world.greatPowers.rank[cid.index]
        let rankStr = rank > 0 ? "#\(rank)" : "Unranked"
        return (true, "Great Power score for \(countryLabel(cid)) is now \(String(format: "%.1f", newScore)) (\(rankStr)).")
    }

    private func cmdAge(_ args: [String]) -> (Bool, String) {
        guard let raw = args.first?.lowercased() else {
            return (false, "Usage: age <discovery|reformation|absolutism|revolutions>")
        }
        guard let targetAge = AgeKind.allCases.first(where: { $0.key == raw }) else {
            return (false, "Unknown age '\(raw)'. Use discovery, reformation, absolutism, or revolutions.")
        }
        AgesSystem.transition(to: targetAge, date: date, in: &simulation.world)
        return (true, "Current Age changed to \(targetAge.displayName).")
    }

    private func cmdSplendor(_ args: [String]) -> (Bool, String) {
        guard let rawAmount = args.first, let amount = Double(rawAmount), amount.isFinite else {
            return (false, "Usage: splendor <amount> [tag]")
        }
        let cid: CountryID
        switch resolveOptionalCountry(args.count > 1 ? args[1] : nil) {
        case .success(let c): cid = c
        case .failure(let err): return (false, err.message)
        }
        simulation.world.ages.resize(countries: simulation.world.countries.count)
        let next = max(0.0, simulation.world.ages.splendor[cid.index] + amount)
        simulation.world.ages.splendor[cid.index] = next
        return (true, "Splendor for \(countryLabel(cid)) is now \(Int(next)).")
    }

    // MARK: - Auto-complete

    /// Returns up to `limit` context-aware auto-complete suggestions for the current input string.
    public func consoleAutocomplete(for rawInput: String, limit: Int = 15) -> [ConsoleSuggestion] {
        guard isConsoleAllowed, limit > 0 else { return [] }
        let trailingSpace = rawInput.last?.isWhitespace == true
        let trimmedLeading = rawInput.drop(while: { $0.isWhitespace })
        let tokens = ConsoleEngine.tokenize(String(trimmedLeading))

        // Case 1: Completing command name (empty input or first token with no trailing space).
        if tokens.isEmpty || (tokens.count == 1 && !trailingSpace) {
            let prefix = tokens.first?.lowercased() ?? ""
            var matches: [ConsoleSuggestion] = []
            for spec in ConsoleEngine.commands {
                if prefix.isEmpty || spec.name.hasPrefix(prefix) {
                    matches.append(ConsoleSuggestion(
                        insertion: spec.name + " ",
                        display: spec.name,
                        detail: spec.usage
                    ))
                } else if let alias = spec.aliases.first(where: { $0.hasPrefix(prefix) }) {
                    matches.append(ConsoleSuggestion(
                        insertion: alias + " ",
                        display: alias,
                        detail: "alias for \(spec.name) — \(spec.usage)"
                    ))
                }
            }
            return Array(matches.prefix(limit))
        }

        // Case 2: Completing an argument of a known command.
        guard let cmdToken = tokens.first, let spec = ConsoleEngine.specByName[cmdToken.lowercased()] else {
            return []
        }

        let argIndex = trailingSpace ? (tokens.count - 1) : (tokens.count - 2)
        let partial = trailingSpace ? "" : (tokens.last ?? "")
        let partialLower = partial.lowercased()
        let prefixTokens = trailingSpace ? tokens : Array(tokens.dropLast())
        let basePrefix = prefixTokens.map(ConsoleEngine.quoteIfNeeded).joined(separator: " ") + " "

        guard argIndex >= 0, argIndex < spec.argKinds.count else { return [] }
        let kind = spec.argKinds[argIndex]

        switch kind {
        case .command:
            return Array(ConsoleEngine.commands
                .filter { partialLower.isEmpty || $0.name.hasPrefix(partialLower) }
                .prefix(limit)
                .map { ConsoleSuggestion(insertion: basePrefix + $0.name, display: $0.name, detail: $0.summary) })

        case .country:
            return suggestCountries(partialLower: partialLower, basePrefix: basePrefix, limit: limit)

        case .province:
            return suggestProvinces(partialLower: partialLower, basePrefix: basePrefix, limit: limit)

        case .character:
            return suggestCharacters(partialLower: partialLower, basePrefix: basePrefix, limit: limit)

        case .characterOrCountry:
            let half = max(1, limit / 2)
            let countries = suggestCountries(partialLower: partialLower, basePrefix: basePrefix, limit: half)
            let chars = suggestCharacters(partialLower: partialLower, basePrefix: basePrefix, limit: limit - countries.count)
            return Array((countries + chars).prefix(limit))

        case .eventID:
            let events = simulation.world.eventRules.events
            return Array(events
                .filter { partialLower.isEmpty || $0.id.lowercased().contains(partialLower) || $0.title.lowercased().contains(partialLower) }
                .prefix(limit)
                .map { ConsoleSuggestion(insertion: basePrefix + $0.id, display: $0.id, detail: $0.title) })

        case .missionKey:
            guard let player = defaultCountry(),
                  let tree = MissionSystem.activeTree(for: player, in: simulation.world) else { return [] }
            return Array(tree.missions
                .filter { partialLower.isEmpty || $0.key.lowercased().contains(partialLower) || $0.name.lowercased().contains(partialLower) }
                .prefix(limit)
                .map { ConsoleSuggestion(insertion: basePrefix + $0.key, display: $0.key, detail: $0.name) })

        case .plotKind:
            return Array(PlotKind.allCases
                .filter { partialLower.isEmpty || $0.rawValue.hasPrefix(partialLower) }
                .prefix(limit)
                .map { ConsoleSuggestion(insertion: basePrefix + $0.rawValue + " ", display: $0.rawValue, detail: $0.displayName) })

        case .age:
            return Array(AgeKind.allCases
                .filter { partialLower.isEmpty || $0.key.hasPrefix(partialLower) }
                .prefix(limit)
                .map { ConsoleSuggestion(insertion: basePrefix + $0.key, display: $0.key, detail: $0.displayName) })

        case .techTrack:
            let opts = [("adm", "Administrative"), ("dip", "Diplomatic"), ("mil", "Military"), ("all", "All tracks")]
            return Array(opts
                .filter { partialLower.isEmpty || $0.0.hasPrefix(partialLower) }
                .prefix(limit)
                .map { ConsoleSuggestion(insertion: basePrefix + $0.0 + " ", display: $0.0, detail: $0.1) })

        case .speed:
            let opts = [("pause", "Pause"), ("1", "Speed 1"), ("2", "Speed 2"), ("3", "Speed 3"), ("4", "Speed 4"), ("5", "Speed 5")]
            return Array(opts
                .filter { partialLower.isEmpty || $0.0.hasPrefix(partialLower) }
                .prefix(limit)
                .map { ConsoleSuggestion(insertion: basePrefix + $0.0, display: $0.0, detail: $0.1) })

        case .number, .freeText:
            return []
        }
    }

    private func suggestCountries(partialLower: String, basePrefix: String, limit: Int) -> [ConsoleSuggestion] {
        let w = simulation.world
        var out: [ConsoleSuggestion] = []
        for c in w.countries.ids {
            let tag = w.countries.tag[c.index]
            let name = w.countries.name[c.index]
            if partialLower.isEmpty || tag.lowercased().hasPrefix(partialLower) || name.lowercased().contains(partialLower) {
                out.append(ConsoleSuggestion(
                    insertion: basePrefix + tag,
                    display: tag,
                    detail: name
                ))
                if out.count >= limit { break }
            }
        }
        return out
    }

    private func suggestProvinces(partialLower: String, basePrefix: String, limit: Int) -> [ConsoleSuggestion] {
        let w = simulation.world
        var out: [ConsoleSuggestion] = []
        for p in 0..<w.provinces.count {
            let name = w.provinces.name[p]
            if partialLower.isEmpty || name.lowercased().contains(partialLower) || String(p) == partialLower {
                let ownerTag = w.provinces.owner[p].map { w.countries.tag[$0.index] } ?? "Unowned"
                out.append(ConsoleSuggestion(
                    insertion: basePrefix + ConsoleEngine.quoteIfNeeded(name),
                    display: name,
                    detail: "#\(p) (\(ownerTag))"
                ))
                if out.count >= limit { break }
            }
        }
        return out
    }

    private func suggestCharacters(partialLower: String, basePrefix: String, limit: Int) -> [ConsoleSuggestion] {
        let w = simulation.world
        let chars = w.people.characters
        var out: [ConsoleSuggestion] = []
        var seen: Set<Int> = []
        // Rulers first for relevance.
        for c in w.countries.ids {
            if let r = w.countries.ruler[c.index], chars.isAlive(r) {
                let name = chars.name[r.index]
                if partialLower.isEmpty || name.lowercased().contains(partialLower) {
                    seen.insert(r.index)
                    out.append(ConsoleSuggestion(
                        insertion: basePrefix + ConsoleEngine.quoteIfNeeded(name),
                        display: name,
                        detail: "Ruler of \(w.countries.tag[c.index])"
                    ))
                    if out.count >= limit { return out }
                }
            }
        }
        for i in 0..<chars.count where chars.death[i] == nil && !seen.contains(i) {
            let name = chars.name[i]
            if partialLower.isEmpty || name.lowercased().contains(partialLower) {
                let tag = chars.court[i].map { w.countries.tag[$0.index] } ?? "Wanderer"
                out.append(ConsoleSuggestion(
                    insertion: basePrefix + ConsoleEngine.quoteIfNeeded(name),
                    display: name,
                    detail: "Court of \(tag)"
                ))
                if out.count >= limit { break }
            }
        }
        return out
    }
}
