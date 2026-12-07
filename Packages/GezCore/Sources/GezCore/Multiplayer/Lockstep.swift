import Foundation

// Phase 19: lockstep multiplayer.
//
// One computer hosts. Players' orders go to the host, which numbers them
// into "steps": a step is a list of orders plus, usually, one game day.
// Every computer (the host too) runs the same steps in the same order, so
// with deterministic maths and `GameRandom` all copies of the world stay
// identical without ever sending the world itself. Once a month every
// computer sends the host a `WorldChecksum`; if one differs the host stops
// the game and names the first part that went wrong (a "desync").
//
// This file knows nothing about networks: a transport (Epic's relays,
// local Wi-Fi, or an in-memory pipe in tests) moves the bytes that
// `MultiplayerSession.outbox` produces and feeds received bytes to
// `receive(from:_:)`.

/// What the host does when a player meets a battle they could fight by hand.
public enum BattleMode: String, Codable, Sendable, CaseIterable {
    /// Everyone waits while the player fights, up to the host's time limit.
    case pause
    /// No hand-fought battles: every battle is resolved on the map.
    case autoResolve
    /// Everyone waits and watches the battle live.
    case watch

    public var displayName: String {
        switch self {
        case .pause: return "Pause with a time limit"
        case .autoResolve: return "Auto-resolve only"
        case .watch: return "Everyone watches"
        }
    }
}

/// One seat at the table.
public struct PlayerSlot: Codable, Equatable, Sendable {
    public var name: String
    /// Country tag, "" until picked.
    public var tag: String
    /// Transport address of this player (the host's own is "host").
    public var peer: String
    public var connected: Bool

    public init(name: String, tag: String = "", peer: String, connected: Bool = true) {
        self.name = name
        self.tag = tag
        self.peer = peer
        self.connected = connected
    }
}

/// Everything needed to start (or restart) the same game on every computer.
public struct GameSetup: Codable, Equatable, Sendable {
    public var seed: UInt64
    public var aiSetting: String
    public var battleMode: BattleMode
    /// Pause mode only: seconds a hand-fought battle may take before the
    /// player's side retreats.
    public var battleTimeLimit: Int
    public var players: [PlayerSlot]
    public var gameVersion: String
    /// A multiplayer save to continue (Phase 19 part 8); nil = new game.
    public var save: Data?
    /// The first step number of this game (0, or the saved game's next step).
    public var firstStep: Int
    /// Phase 27: custom nations included in this multiplayer game (every peer
    /// builds the exact same world from this list before Day 1).
    public var customNations: [CustomNationDesign]

    public init(seed: UInt64 = 1453, aiSetting: String = AIBehaviourSetting.historical.rawValue,
                battleMode: BattleMode = .pause, battleTimeLimit: Int = 300,
                players: [PlayerSlot] = [], save: Data? = nil, firstStep: Int = 0,
                customNations: [CustomNationDesign] = []) {
        self.seed = seed
        self.aiSetting = aiSetting
        self.battleMode = battleMode
        self.battleTimeLimit = battleTimeLimit
        self.players = players
        self.gameVersion = GameVersion.current
        self.save = save
        self.firstStep = firstStep
        self.customNations = customNations
    }
}

/// An order with the seat that gave it.
public struct IssuedOrder: Codable, Equatable, Sendable {
    public var slot: Int
    public var order: PlayerOrder
}

/// Things only the host decides, run on every computer like orders.
public enum SystemOrder: Codable, Equatable, Sendable {
    /// A player left; their country goes back to the AI.
    case playerLeft(slot: Int)
    /// The host's time limit for a battle ran out (part 7).
    case battleTimeout(battle: String)
}

/// One lockstep step: orders, then (if `advance`) one game day.
public struct Step: Codable, Equatable, Sendable {
    public var index: Int
    public var system: [SystemOrder]
    public var orders: [IssuedOrder]
    public var advance: Bool
}

/// A desync: two computers' worlds no longer match.
public struct DesyncReport: Codable, Equatable, Sendable {
    public var step: Int
    public var date: String
    /// The first part of the world that differs (e.g. "army routes").
    public var part: String
    /// The player whose computer disagreed with the host.
    public var player: String

    public var text: String {
        "Out of sync on \(date): \(player)'s game differs from the host's in \(part)."
    }
}

/// Everything sent between computers.
public enum NetMessage: Codable, Equatable, Sendable {
    case hello(name: String, version: String)
    case welcome(slot: Int, setup: GameSetup)
    case lobby(setup: GameSetup)
    case pickCountry(tag: String)
    case refused(reason: String)
    case start(setup: GameSetup)
    case order(PlayerOrder)
    case step(Step)
    case ack(step: Int)
    case checksum(step: Int, sum: WorldChecksum)
    case desync(DesyncReport)
    /// A player asks the host to pause (true) or carry on (false).
    case pauseRequest(Bool)
    /// The host's clock: speed (0 = paused) and why it is waiting, if it is.
    case status(speed: Int, waitingFor: String)
    case chat(slot: Int, text: String)
    case bye(reason: String)

    public func encoded() -> Data {
        (try? JSONEncoder().encode(self)) ?? Data()
    }

    public static func decode(_ data: Data) -> NetMessage? {
        try? JSONDecoder().decode(NetMessage.self, from: data)
    }
}

/// One player's copy of a multiplayer game: the lobby, then the lockstep.
public final class MultiplayerSession {
    public enum Role: Equatable, Sendable { case host, peer }
    public enum Phase: Equatable, Sendable { case lobby, playing, ended(String) }

    public let role: Role
    public private(set) var phase: Phase = .lobby
    public private(set) var setup: GameSetup
    /// This computer's seat (host = 0; -1 until a peer is welcomed).
    public private(set) var localSlot: Int
    public private(set) var session: GameSession?
    public private(set) var desync: DesyncReport?
    /// Chat lines and notices for the in-game screen, newest last.
    public private(set) var messages: [String] = []
    /// Results of this player's own orders once they ran (refusals shown as notices).
    public private(set) var ownResults: [(order: PlayerOrder, result: OrderResult)] = []
    /// What the host's clock is waiting for, "" when running freely.
    public private(set) var waitingFor: String = ""
    /// Host's speed as last announced (0 = paused).
    public private(set) var hostSpeed: Int = 0

    /// Bytes to send: `to` nil means "everyone" (host) or "the host" (peer).
    public private(set) var outbox: [(to: String?, data: Data)] = []

    /// Steps run so far (the next step's index).
    public private(set) var nextStep: Int = 0
    /// How many days the host may run ahead of the slowest player.
    public var maxLead = 30
    /// Called after every step that started a new month, with its checksum
    /// (tests use it; the host compares).
    public var onChecksum: ((Int, WorldChecksum) -> Void)?
    /// Makes the GameSession for a setup. Tests and the headless runner can
    /// swap in their own; nil uses `GameSession(tag:seed:aiSetting:)`.
    public var sessionFactory: ((GameSetup, String) throws -> GameSession)?

    /// Countries played when the save being continued was made (host's
    /// lobby shows them first). Empty for a new game.
    public internal(set) var savedSeats: [PlayerSlot] = []

    /// Keep every step run (tests, replays, multiplayer saves).
    public var recordSteps = false
    public private(set) var stepLog: [Step] = []

    // Host only
    private var pending: [IssuedOrder] = []
    private var pendingSystem: [SystemOrder] = []
    private var acked: [Int: Int] = [:]          // slot -> last step run
    private var ownSums: [Int: WorldChecksum] = [:]
    private var pauseRequests: Set<Int> = []
    private var battleClock: (id: String, start: Date, fight: Bool)?
    private var timedOut: Set<String> = []
    // Peer only
    private var inbox: [Step] = []

    // MARK: Creating

    /// Host a new lobby.
    public init(hostName: String, setup: GameSetup = GameSetup()) {
        role = .host
        var s = setup
        s.players = [PlayerSlot(name: hostName, peer: "host")]
        self.setup = s
        localSlot = 0
    }

    /// Join a host: sends `hello` once the transport connects.
    public init(joiningAs name: String) {
        role = .peer
        setup = GameSetup()
        localSlot = -1
        send(.hello(name: name, version: GameVersion.current))
    }

    public func takeOutbox() -> [(to: String?, data: Data)] {
        defer { outbox.removeAll() }
        return outbox
    }

    private func send(_ m: NetMessage, to peer: String? = nil) {
        outbox.append((peer, m.encoded()))
    }

    private func note(_ text: String) {
        messages.append(text)
        if messages.count > 50 { messages.removeFirst(messages.count - 50) }
    }

    // MARK: Lobby (host)

    public func setCountry(slot: Int, tag: String) {
        guard role == .host, phase == .lobby, slot >= 0 && slot < setup.players.count else { return }
        if !tag.isEmpty && setup.players.enumerated().contains(where: { $0.offset != slot && $0.element.tag == tag }) {
            return
        }
        setup.players[slot].tag = tag
        broadcastLobby()
    }

    public func setBattleMode(_ mode: BattleMode, timeLimit: Int? = nil) {
        guard role == .host, phase == .lobby else { return }
        setup.battleMode = mode
        if let t = timeLimit { setup.battleTimeLimit = max(30, t) }
        broadcastLobby()
    }

    public func setAISetting(_ key: String) {
        guard role == .host, phase == .lobby else { return }
        setup.aiSetting = key
        broadcastLobby()
    }

    /// Sets the custom nations for this lobby and broadcasts the updated setup (Phase 27).
    public func setCustomNations(_ designs: [CustomNationDesign]) {
        guard role == .host, phase == .lobby else { return }
        setup.customNations = designs
        broadcastLobby()
    }

    /// Continue a multiplayer save instead of a new game (part 8).
    public func setSave(_ data: Data?, firstStep: Int) {
        guard role == .host, phase == .lobby else { return }
        setup.save = data
        setup.firstStep = firstStep
        broadcastLobby()
    }

    private func broadcastLobby() {
        guard role == .host else { return }
        var light = setup
        light.save = nil   // the save itself travels once, with `start`
        for (i, p) in setup.players.enumerated() where i > 0 && p.connected {
            send(.lobby(setup: light), to: p.peer)
        }
    }

    /// Reasons the host can't start yet ("" = ready).
    public var startBlocker: String {
        if setup.players.count < 2 { return "Waiting for players to join." }
        if setup.players.contains(where: { $0.tag.isEmpty }) { return "Every player must pick a country." }
        return ""
    }

    /// Host: start the game on every computer.
    @discardableResult
    public func startGame() throws -> GameSession {
        guard role == .host, phase == .lobby else { throw MultiplayerError.notInLobby }
        guard startBlocker.isEmpty else { throw MultiplayerError.notReady(startBlocker) }
        for (i, p) in setup.players.enumerated() where i > 0 && p.connected {
            send(.start(setup: setup), to: p.peer)
        }
        return try begin(with: setup)
    }

    private func begin(with s: GameSetup) throws -> GameSession {
        setup = s
        guard localSlot >= 0 && localSlot < s.players.count else { throw MultiplayerError.notInLobby }
        let myTag = s.players[localSlot].tag
        let game: GameSession
        if let factory = sessionFactory {
            game = try factory(s, myTag)
        } else {
            game = try GameSession(
                tag: myTag,
                seed: s.seed,
                aiSetting: AIBehaviourSetting(rawValue: s.aiSetting) ?? .historical,
                customNations: s.save == nil ? s.customNations : []
            )
        }
        if let save = s.save {
            try game.loadMultiplayerSave(save, playerTag: myTag)
        }
        var humans = Set<CountryID>()
        for p in s.players {
            if let c = game.world.countries.id(forTag: p.tag) { humans.insert(c) }
        }
        game.simulation.world.humanCountries = humans
        game.playerCountry = game.world.countries.id(forTag: myTag)
        game.simulation.interceptHumanBattles = s.battleMode != .autoResolve
        game.speed = .paused
        game.multiplayer = self
        session = game
        nextStep = s.firstStep
        phase = .playing
        note("The game has begun.")
        return game
    }

    // MARK: Playing

    /// A local player's order: the host queues it for the next step, a peer
    /// sends it to the host.
    public func submit(_ order: PlayerOrder) -> OrderResult {
        guard phase == .playing else { return .refused("The game has not started.") }
        guard desync == nil else { return .refused("The game is out of sync.") }
        switch role {
        case .host: pending.append(IssuedOrder(slot: localSlot, order: order))
        case .peer: send(.order(order))
        }
        return .queued
    }

    /// Ask the host to pause or carry on (any player may pause).
    public func requestPause(_ on: Bool) {
        switch role {
        case .host:
            if on { pauseRequests.insert(0) } else { pauseRequests.remove(0) }
            announceStatus()
        case .peer:
            send(.pauseRequest(on))
        }
    }

    public func sendChat(_ text: String) {
        let t = String(text.prefix(200))
        guard !t.isEmpty else { return }
        switch role {
        case .host:
            let line = "\(setup.players[0].name): \(t)"
            note(line)
            for (i, p) in setup.players.enumerated() where i > 0 && p.connected {
                send(.chat(slot: 0, text: t), to: p.peer)
            }
        case .peer:
            send(.chat(slot: localSlot, text: t))
        }
    }

    /// Called once a frame. Host: turns real time into steps. Peer: runs the
    /// steps that arrived. Returns the number of game days that passed.
    @discardableResult
    public func frame(days hostDays: Int) -> Int {
        guard phase == .playing, desync == nil, session != nil else { return 0 }
        switch role {
        case .host: return hostFrame(days: hostDays)
        case .peer: return peerFrame()
        }
    }

    /// The host's own reasons to hold the clock ("" = none).
    public var hostHold: String {
        if !pauseRequests.isEmpty {
            let names = pauseRequests.sorted().compactMap { $0 < setup.players.count ? setup.players[$0].name : nil }
            return "Paused by \(names.joined(separator: ", "))"
        }
        if let s = session, let reason = s.multiplayerBattleHold() {
            if let clock = battleClock, setup.battleMode == .pause || s.multiplayerBattle == nil {
                let left = max(0, setup.battleTimeLimit - Int(Date().timeIntervalSince(clock.start)))
                return reason + " (\(left / 60):\(String(format: "%02d", left % 60)) left)"
            }
            return reason
        }
        let slowest = setup.players.indices.dropFirst()
            .filter { setup.players[$0].connected }
            .min { (acked[$0] ?? -1) < (acked[$1] ?? -1) }
        if let slot = slowest, nextStep - (acked[slot] ?? setup.firstStep - 1) > maxLead {
            return "Waiting for \(setup.players[slot].name)"
        }
        return ""
    }

    private func hostFrame(days: Int) -> Int {
        checkBattleClock()
        var ran = 0
        let hold = hostHold
        let runDays = hold.isEmpty ? days : 0
        if hold != waitingFor { waitingFor = hold; announceStatus() }
        // Orders and system orders still go out while paused (as a step with no day).
        if runDays == 0 && (!pending.isEmpty || !pendingSystem.isEmpty) {
            emit(advance: false)
        }
        for _ in 0..<runDays {
            emit(advance: true)
            ran += 1
            if !hostHold.isEmpty { break }
        }
        return ran
    }

    /// The host's time limit: for the choice (pause and watch modes) and for
    /// the fight itself (pause mode). When it runs out, a system order makes
    /// every computer resolve the battle the same way.
    private func checkBattleClock() {
        guard let s = session, setup.battleMode != .autoResolve, let bid = s.multiplayerBattleWaiting else {
            battleClock = nil
            return
        }
        let fighting = s.multiplayerBattle != nil
        // A new battle, or the choice became a fight: the clock starts again.
        if battleClock?.id != bid || battleClock?.fight != fighting {
            battleClock = (bid, Date(), fighting)
        }
        guard setup.battleMode == .pause || !fighting, let clock = battleClock else { return }
        let key = bid + (fighting ? "#fight" : "#choice")
        if Date().timeIntervalSince(clock.start) >= Double(setup.battleTimeLimit), !timedOut.contains(key) {
            timedOut.insert(key)
            pendingSystem.append(.battleTimeout(battle: bid))
        }
    }

    private func emit(advance: Bool) {
        let step = Step(index: nextStep, system: pendingSystem, orders: pending, advance: advance)
        pending.removeAll()
        pendingSystem.removeAll()
        for (i, p) in setup.players.enumerated() where i > 0 && p.connected {
            send(.step(step), to: p.peer)
        }
        run(step)
    }

    private func peerFrame() -> Int {
        var ran = 0
        var budget = 400   // catch up quickly, but keep the screen responsive
        while !inbox.isEmpty && budget > 0 {
            let step = inbox.removeFirst()
            guard step.index == nextStep else {
                fail("Lost step \(nextStep) (got \(step.index)).")
                return ran
            }
            run(step)
            if step.advance { ran += 1 }
            budget -= 1
            if desync != nil { break }
        }
        if ran > 0 || budget < 400 { send(.ack(step: nextStep - 1)) }
        return ran
    }

    /// Runs one step: system orders, players' orders (in the host's order),
    /// then one day. Identical on every computer.
    private func run(_ step: Step) {
        guard let s = session else { return }
        if recordSteps { stepLog.append(step) }
        for sys in step.system {
            if case .playerLeft(let slot) = sys, slot >= 0 && slot < setup.players.count {
                setup.players[slot].connected = false
                note("\(setup.players[slot].name) left; the AI rules \(setup.players[slot].tag) now.")
            }
        }
        let results = Self.apply(step, players: setup.players, to: s)
        for (slot, order, result) in results where slot == localSlot {
            ownResults.append((order, result))
            if ownResults.count > 50 { ownResults.removeFirst() }
        }
        nextStep = step.index + 1
        if step.advance && s.date.isFirstOfMonth {
            let sum = WorldChecksum(s.simulation)
            onChecksum?(step.index, sum)
            switch role {
            case .host:
                ownSums[step.index] = sum
                ownSums = ownSums.filter { $0.key > step.index - 2000 }
            case .peer:
                send(.checksum(step: step.index, sum: sum))
            }
        }
    }

    /// The heart of the lockstep, shared by live games and replays: runs one
    /// step on one computer's game. Returns each order's result.
    @discardableResult
    public static func apply(_ step: Step, players: [PlayerSlot],
                             to s: GameSession) -> [(slot: Int, order: PlayerOrder, result: OrderResult)] {
        for sys in step.system {
            switch sys {
            case .playerLeft(let slot):
                guard slot >= 0 && slot < players.count,
                      let c = s.world.countries.id(forTag: players[slot].tag) else { continue }
                s.simulation.world.humanCountries.remove(c)
            case .battleTimeout(let bid):
                if let who = s.humanIn(battle: bid) {
                    _ = s.executeBattleOrder(.battleTimeout(battle: bid), by: who)
                }
            }
        }
        var out: [(slot: Int, order: PlayerOrder, result: OrderResult)] = []
        for issued in step.orders {
            guard issued.slot >= 0 && issued.slot < players.count,
                  let country = s.world.countries.id(forTag: players[issued.slot].tag) else { continue }
            out.append((issued.slot, issued.order, OrderExecutor.execute(issued.order, by: country, in: s)))
        }
        if step.advance {
            s.lockstepTick()
        }
        s.bumpRevision()
        return out
    }

    /// Takes this player's own order results (for notices) and clears them.
    public func takeOwnResults() -> [(order: PlayerOrder, result: OrderResult)] {
        defer { ownResults.removeAll() }
        return ownResults
    }

    // MARK: Receiving

    public func receive(from peer: String, _ data: Data) {
        guard let m = NetMessage.decode(data) else { return }
        switch role {
        case .host: hostReceive(m, from: peer)
        case .peer: peerReceive(m)
        }
    }

    private func slot(of peer: String) -> Int? {
        setup.players.firstIndex { $0.peer == peer }
    }

    private func hostReceive(_ m: NetMessage, from peer: String) {
        switch m {
        case let .hello(name, version):
            guard version == GameVersion.current else {
                send(.refused(reason: "The host plays Gez \(GameVersion.current); you have \(version)."), to: peer)
                return
            }
            guard phase == .lobby else {
                send(.refused(reason: "This game has already started."), to: peer)
                return
            }
            guard setup.players.count < 8 else {
                send(.refused(reason: "The game is full."), to: peer)
                return
            }
            if let existing = slot(of: peer) {
                setup.players[existing].connected = true
                setup.players[existing].name = name
            } else {
                setup.players.append(PlayerSlot(name: String(name.prefix(24)), peer: peer))
            }
            var light = setup
            light.save = nil
            send(.welcome(slot: slot(of: peer) ?? 0, setup: light), to: peer)
            note("\(name) joined.")
            broadcastLobby()
        case let .pickCountry(tag):
            if let s = slot(of: peer) { setCountry(slot: s, tag: tag) }
        case let .order(order):
            guard phase == .playing, let s = slot(of: peer) else { return }
            pending.append(IssuedOrder(slot: s, order: order))
        case let .ack(step):
            if let s = slot(of: peer) { acked[s] = max(acked[s] ?? -1, step) }
        case let .checksum(step, sum):
            guard let s = slot(of: peer), let mine = ownSums[step] else { return }
            if let part = mine.firstDifference(from: sum) {
                let report = DesyncReport(step: step, date: session.map { "\($0.date)" } ?? "?",
                                          part: part, player: setup.players[s].name)
                desync = report
                note(report.text)
                for (i, p) in setup.players.enumerated() where i > 0 && p.connected {
                    send(.desync(report), to: p.peer)
                }
            }
        case let .pauseRequest(on):
            guard let s = slot(of: peer) else { return }
            if on { pauseRequests.insert(s) } else { pauseRequests.remove(s) }
            announceStatus()
        case let .chat(_, text):
            guard let s = slot(of: peer) else { return }
            let t = String(text.prefix(200))
            note("\(setup.players[s].name): \(t)")
            for (i, p) in setup.players.enumerated() where i > 0 && p.connected {
                send(.chat(slot: s, text: t), to: p.peer)
            }
        case .bye:
            peerLost(peer)
        default:
            break
        }
    }

    /// The transport lost a player.
    public func peerLost(_ peer: String) {
        guard role == .host, let s = slot(of: peer), s > 0, setup.players[s].connected else { return }
        if phase == .lobby {
            setup.players.remove(at: s)
            broadcastLobby()
            return
        }
        setup.players[s].connected = false
        pauseRequests.remove(s)
        pendingSystem.append(.playerLeft(slot: s))
    }

    /// Host only: announce the clock to everyone.
    public func announceStatus() {
        guard role == .host else { return }
        let speed = (session?.speed.rawValue ?? 0)
        let hold = hostHold
        hostSpeed = hold.isEmpty ? speed : 0
        waitingFor = hold
        for (i, p) in setup.players.enumerated() where i > 0 && p.connected {
            send(.status(speed: hostSpeed, waitingFor: hold), to: p.peer)
        }
    }

    private func peerReceive(_ m: NetMessage) {
        switch m {
        case let .welcome(slot, s):
            localSlot = slot
            setup = s
        case let .lobby(s):
            if phase == .lobby { setup = s }
        case let .refused(reason):
            phase = .ended(reason)
            note(reason)
        case let .start(s):
            do { _ = try begin(with: s) } catch { fail("Could not start: \(error)") }
        case let .step(step):
            inbox.append(step)
        case let .desync(report):
            desync = report
            note(report.text)
        case let .status(speed, waiting):
            hostSpeed = speed
            waitingFor = waiting
        case let .chat(slot, text):
            let name = slot >= 0 && slot < setup.players.count ? setup.players[slot].name : "?"
            note("\(name): \(text)")
        case let .bye(reason):
            phase = .ended(reason)
            note(reason)
        default:
            break
        }
    }

    /// The host left or the connection died.
    public func hostLost() {
        guard role == .peer else { return }
        phase = .ended("The host left the game.")
        note("The host left the game.")
    }

    public func pickCountry(_ tag: String) {
        switch role {
        case .host: setCountry(slot: 0, tag: tag)
        case .peer: send(.pickCountry(tag: tag))
        }
    }

    private func fail(_ reason: String) {
        phase = .ended(reason)
        note(reason)
    }

    /// Leave the game politely.
    public func leave() {
        switch role {
        case .host:
            for (i, p) in setup.players.enumerated() where i > 0 && p.connected {
                send(.bye(reason: "The host ended the game."), to: p.peer)
            }
        case .peer:
            send(.bye(reason: "left"))
        }
        session?.multiplayer = nil
        phase = .ended("You left the game.")
    }
}

public enum MultiplayerError: Error, Equatable, CustomStringConvertible {
    case notInLobby
    case notReady(String)
    case badSave(String)

    public var description: String {
        switch self {
        case .notInLobby: return "Not in a lobby."
        case .notReady(let r): return r
        case .badSave(let r): return r
        }
    }
}
