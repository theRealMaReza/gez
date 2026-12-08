import Foundation
import GezCore
import GezNet

/// Phase 19: multiplayer for the Godot screens. Online games go through
/// Epic (`EOSTransport`); local Wi-Fi games through Godot's own networking
/// (`LocalNet.gd`), which hands bytes in and out here.
final class MultiplayerHub {
    var net: NetGame?
    var code: String = ""
    var kind: String = ""          // "online" or "local"
    var local: ExternalTransport?
    var notices: [String] = []
    var lastLogCount = 0

    var session: MultiplayerSession? { net?.session }
}

extension GezGodotController {
    // MARK: Epic set-up

    /// Folders where Epic's library and eos.json may be, in the exported
    /// game and when running from the editor.
    var eosSearchFolders: [String] {
        let exe = URL(fileURLWithPath: CommandLine.arguments.first ?? ".").deletingLastPathComponent()
        var folders = [exe.path,
                       exe.deletingLastPathComponent().appendingPathComponent("Frameworks").path,
                       exe.deletingLastPathComponent().appendingPathComponent("Resources").path]
        if let data = GezResources.dataDirectory { folders.append(data.path) }
        folders.append(FileManager.default.currentDirectoryPath + "/bin")
        return folders
    }

    /// nil when Epic is ready, otherwise why online play can't start.
    func startEpicIfNeeded() -> String? {
        if EOSTransport.isRunning { return nil }
        guard EOSTransport.isCompiled else { return "Online play (Epic) is not in this build. Local Wi-Fi play still works." }
        guard let cfg = EOSConfig.load(searching: eosSearchFolders) else {
            return "This build has no Epic product IDs. Local Wi-Fi play still works."
        }
        let fm = FileManager.default
        guard let lib = eosSearchFolders.map({ URL(fileURLWithPath: $0).appendingPathComponent(EOSConfig.libraryName).path })
            .first(where: { fm.fileExists(atPath: $0) }) else {
            return "Epic's library is missing from this build."
        }
        let cache = fm.temporaryDirectory.appendingPathComponent("gez-eos").path
        try? fm.createDirectory(atPath: cache, withIntermediateDirectories: true)
        return EOSTransport.start(config: cfg, libraryPath: lib, cacheDirectory: cache, productVersion: GameVersion.current)
    }

    var onlineAvailability: String {
        if EOSTransport.isRunning { return "" }
        guard EOSTransport.isCompiled else { return "Online play (Epic) is not in this build. Local Wi-Fi play still works." }
        if EOSConfig.load(searching: eosSearchFolders) == nil {
            return "This build has no Epic product IDs. Local Wi-Fi play still works."
        }
        return ""
    }

    private func makeSession(_ mp: MultiplayerSession) {
        mp.sessionFactory = { setup, tag in
            let g = try GameSession(tag: tag, seed: setup.seed,
                                    aiSetting: AIBehaviourSetting(rawValue: setup.aiSetting) ?? .historical)
            g.autosaveFrequency = .never
            g.interactiveBattlesEnabled = true
            return g
        }
    }

    // MARK: Hosting and joining

    /// Host online: signs in to Epic anonymously and opens a lobby. Returns
    /// the join code, or "" (see `multiplayerLobby()["status"]`).
    func hostOnline(name: String) -> String {
        leaveMultiplayer()
        if let why = startEpicIfNeeded() {
            hub.notices.append(why)
            return ""
        }
        let code = JoinCode.make()
        let mp = MultiplayerSession(hostName: playerName(name), setup: GameSetup(seed: UInt64.random(in: 1...999_999)))
        makeSession(mp)
        let t = EOSTransport(host: true, code: code, login: login(name), bucket: "gez-\(GameVersion.current)")
        hub.net = NetGame(session: mp, transport: t)
        hub.code = code
        hub.kind = "online"
        return code
    }

    /// Join online by code ("kz7 qm4" is fine). false if the code can't be one.
    func joinOnline(name: String, code typed: String) -> Bool {
        guard let code = JoinCode.normalize(typed) else { return false }
        leaveMultiplayer()
        if let why = startEpicIfNeeded() {
            hub.notices.append(why)
            return false
        }
        let mp = MultiplayerSession(joiningAs: playerName(name))
        makeSession(mp)
        let t = EOSTransport(host: false, code: code, login: login(name), bucket: "gez-\(GameVersion.current)")
        t.maxLobbyAttempts = 8
        hub.net = NetGame(session: mp, transport: t)
        hub.code = code
        hub.kind = "online"
        return true
    }

    /// Host on the local network: LocalNet.gd listens and announces `code`.
    func hostLocal(name: String) -> String {
        leaveMultiplayer()
        let code = JoinCode.make()
        let mp = MultiplayerSession(hostName: playerName(name), setup: GameSetup(seed: UInt64.random(in: 1...999_999)))
        makeSession(mp)
        let t = ExternalTransport(localAddress: "host")
        hub.local = t
        hub.net = NetGame(session: mp, transport: t)
        t.push(.joined(host: "host"))
        hub.code = code
        hub.kind = "local"
        return code
    }

    /// Join on the local network once LocalNet.gd has connected to the host.
    func joinLocal(name: String) -> Bool {
        leaveMultiplayer()
        let mp = MultiplayerSession(joiningAs: playerName(name))
        makeSession(mp)
        let t = ExternalTransport(localAddress: "me", hostAddress: "host")
        hub.local = t
        hub.net = NetGame(session: mp, transport: t)
        hub.kind = "local"
        return true
    }

    /// Testing on one Mac: the second copy signs in through Epic's
    /// Developer Authentication Tool when started with
    /// `--eos-devauth localhost:6547 <credential>`.
    private func login(_ name: String) -> EOSLogin {
        let a = CommandLine.arguments
        if let i = a.firstIndex(of: "--eos-devauth"), i + 2 < a.count {
            return .devAuth(hostPort: a[i + 1], credential: a[i + 2])
        }
        return .device(displayName: playerName(name))
    }

    private func playerName(_ typed: String) -> String {
        let t = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? "Player" : String(t.prefix(24))
    }

    func leaveMultiplayer() {
        guard let net = hub.net else { return }
        net.session.leave()
        net.pump()
        (net.transport as? EOSTransport)?.close()
        if net.session.session === session {
            // Back to a single-player game of the same world.
            session?.endMultiplayer()
        }
        hub.net = nil
        hub.local = nil
        hub.code = ""
        hub.kind = ""
    }

    // MARK: Every frame

    /// Moves network messages; adopts the game when it starts. Returns true
    /// the frame a multiplayer game began (the screens then reload).
    @discardableResult
    func pumpMultiplayer() -> Bool {
        guard let net = hub.net else { return false }
        net.pump()
        if net.log.count > hub.lastLogCount {
            hub.notices.append(contentsOf: net.log[hub.lastLogCount...])
            hub.lastLogCount = net.log.count
        }
        if let game = net.session.session, game !== session {
            adopt(game)
            return true
        }
        // Keep the lockstep moving even while the map isn't ticking (a battle
        // view is open): orders go out, arrived steps run. No days pass here.
        if net.session.phase == .playing {
            net.session.frame(days: 0)
            net.pump()
        }
        return false
    }

    private func adopt(_ game: GameSession) {
        replaceSession(game)
    }

    // MARK: Lobby

    func lobbyCommand(_ cmd: String, _ value: String, _ number: Int) -> Bool {
        guard let mp = hub.session else { return false }
        switch cmd {
        case "pick": mp.pickCountry(value.uppercased())
        case "battle_mode":
            guard let m = BattleMode(rawValue: value) else { return false }
            mp.setBattleMode(m, timeLimit: number > 0 ? number : nil)
        case "ai": mp.setAISetting(value)
        case "start":
            do { try mp.startGame() } catch {
                hub.notices.append("\(error)")
                return false
            }
            pumpMultiplayer()
        case "continue":
            // Part 8: the host continues a saved game (index into the Load list).
            guard let s = session, number >= 0, number < s.savedGames.count,
                  let data = try? Data(contentsOf: s.savedGames[number].url) else { return false }
            do { try mp.continueSave(data) } catch {
                hub.notices.append("\(error)")
                return false
            }
        case "chat": mp.sendChat(value)
        case "pause": mp.requestPause(number != 0)
        case "custom_nation":
            guard var design = try? CustomNationDesign.fromJSONString(value) else { return false }
            let baseWorld = Scenario1453.makeWorld()
            var existing = mp.setup.customNations.filter { $0.tag != design.tag }
            if design.tag.isEmpty || baseWorld.countries.id(forTag: design.tag) != nil {
                design.tag = CustomNationValidator.nextAvailableTag(in: baseWorld, usedTags: Set(existing.map(\.tag)))
            }
            let errs = CustomNationValidator.validate(design, in: baseWorld, existingDesigns: existing)
            guard errs.isEmpty else {
                hub.notices.append(errs[0].description)
                return false
            }
            existing.append(design)
            mp.setCustomNations(existing)
            mp.pickCountry(design.tag)
            let playerName = mp.localSlot >= 0 && mp.localSlot < mp.setup.players.count
                ? mp.setup.players[mp.localSlot].name : "Player"
            mp.sendChat("\(playerName) chose a custom nation: \(design.name)")
        default: return false
        }
        return true
    }

    func multiplayerLobby() -> [String: Any] {
        guard let mp = hub.session else {
            return ["active": false, "onlineAvailable": onlineAvailability.isEmpty, "onlineWhy": onlineAvailability,
                    "notices": takeNotices()]
        }
        let phase: String
        switch mp.phase {
        case .lobby: phase = "lobby"
        case .playing: phase = "playing"
        case .ended(let why): phase = "ended: \(why)"
        }
        let baseWorld = Scenario1453.makeWorld()
        let players: [[String: Any]] = mp.setup.players.enumerated().map { i, p in
            if let cn = mp.setup.customNations.first(where: { $0.tag == p.tag }) {
                let b = CustomNationBudget.calculate(cn, in: baseWorld)
                return [
                    "name": p.name, "tag": p.tag, "connected": p.connected, "isMe": i == mp.localSlot,
                    "isHost": i == 0,
                    "country": cn.name,
                    "isCustom": true,
                    "customFlagJson": cn.flag.toJSONString(),
                    "customPoints": b.totalPoints,
                    "customWithinBudget": b.isAchievementEligible
                ]
            }
            let id = session?.world.countries.id(forTag: p.tag)
            return ["name": p.name, "tag": p.tag, "connected": p.connected, "isMe": i == mp.localSlot,
                    "isHost": i == 0,
                    "country": id.map { session?.world.countries.name[$0.index] ?? p.tag } ?? "",
                    "isCustom": false]
        }
        return [
            "active": true,
            "kind": hub.kind,
            "role": mp.role == .host ? "host" : "peer",
            "code": hub.code,
            "phase": phase,
            "status": hub.net?.status ?? "",
            "players": players,
            "battleMode": mp.setup.battleMode.rawValue,
            "battleModes": BattleMode.allCases.map { ["key": $0.rawValue, "name": $0.displayName] },
            "timeLimit": mp.setup.battleTimeLimit,
            "aiSetting": mp.setup.aiSetting,
            "startBlocker": mp.startBlocker,
            "messages": mp.messages,
            "notices": takeNotices(),
            "onlineAvailable": onlineAvailability.isEmpty,
            "continuing": mp.role == .host ? mp.setup.save != nil : false,
            "savedSeats": mp.savedSeats.map { ["name": $0.name, "tag": $0.tag] },
            "saves": (session?.savedGames ?? []).enumerated().map { i, e in
                ["index": i, "name": e.metadata.name, "date": "\(e.metadata.gameDate)",
                 "multiplayer": e.metadata.multiplayer != nil, "loadable": e.metadata.isLoadable,
                 "players": (e.metadata.multiplayer?.players ?? []).map { "\($0.name) (\($0.tag))" }.joined(separator: ", ")]
            } as [[String: Any]],
        ]
    }

    /// For the in-game screen: who is connected, the clock, waiting, desync, chat.
    func multiplayerGameStatus() -> [String: Any] {
        guard let mp = hub.session, mp.phase == .playing else { return ["active": false] }
        let refusals = mp.takeOwnResults().filter { !$0.result.ok }.map { "\($0.order.name): \($0.result.reason)" }
        hub.notices.append(contentsOf: refusals)
        return [
            "active": true,
            "role": mp.role == .host ? "host" : "peer",
            "hostSpeed": mp.role == .host ? (session?.speed.rawValue ?? 0) : mp.hostSpeed,
            "waitingFor": mp.waitingFor,
            "desync": mp.desync?.text ?? "",
            "players": mp.setup.players.map { ["name": $0.name, "tag": $0.tag, "connected": $0.connected] },
            "messages": mp.messages,
            "notices": takeNotices(),
            "battleMode": mp.setup.battleMode.rawValue,
        ]
    }

    private func takeNotices() -> [String] {
        defer { hub.notices.removeAll() }
        return hub.notices
    }

    // MARK: Local Wi-Fi plumbing (LocalNet.gd)

    func localTakeOutgoing() -> [(peer: String, data: Data)] {
        hub.local?.takeOutgoing() ?? []
    }

    func localPush(kind: String, peer: String, data: Data) {
        guard let t = hub.local else { return }
        switch kind {
        case "message": t.push(.message(from: peer, data))
        case "lost": t.push(.peerLost(peer))
        case "joined": t.push(.joined(host: peer))
        case "failed": t.push(.failed(peer))
        default: break
        }
    }
}
