import Foundation
import GezCore
import GezNet

// Phase 19: a headless multiplayer player for testing without people.
// One copy hosts, another joins by the same join code (through Epic), both
// let a bot play for a number of days, and both write their monthly world
// checksums. The CI job "Multiplayer through Epic (Mac + Windows)" runs a
// Mac host and a Windows guest and compares the two files.
//
//   gez-mp-runner --host --code KZ7-QM4 --name Mac --tag TUR --days 730 --out mac.txt
//   gez-mp-runner --join --code KZ7-QM4 --name Win --tag VEN --days 730 --out win.txt
//
// Options: --lib <path to Epic's library> (default: next to this program),
// --devauth <host:port> <credential> (sign in with the Developer
// Authentication Tool instead of the device ID), --seed <n>,
// --timeout <seconds> (default 3600), --mode pause|autoResolve|watch.
// Epic's product IDs come from GEZ_EOS_* environment variables or eos.json.

func arg(_ name: String) -> String? {
    let a = CommandLine.arguments
    guard let i = a.firstIndex(of: name), i + 1 < a.count else { return nil }
    return a[i + 1]
}

func say(_ s: String) {
    print("[gez-mp] \(s)")
    fflush(stdout)
}

func finish(_ code: Int32, _ why: String) -> Never {
    say(why)
    EOSTransport.shutdown()
    exit(code)
}

let isHost = CommandLine.arguments.contains("--host")
guard isHost || CommandLine.arguments.contains("--join") else { finish(2, "Say --host or --join.") }
guard let code = arg("--code").flatMap(JoinCode.normalize) else { finish(2, "Give --code like KZ7-QM4.") }
let name = arg("--name") ?? (isHost ? "Host" : "Guest")
let tag = arg("--tag") ?? (isHost ? "TUR" : "VEN")
let days = Int(arg("--days") ?? "730") ?? 730
let timeout = Double(arg("--timeout") ?? "3600") ?? 3600
let outPath = arg("--out")
let seed = UInt64(arg("--seed") ?? "1453") ?? 1453
let mode = BattleMode(rawValue: arg("--mode") ?? "pause") ?? .pause

/// Waits a moment while letting the system deliver network replies: on a
/// Mac, Epic answers through the main run loop, which a plain sleep never
/// turns, so sign-in would wait for ever.
func waitBriefly(_ seconds: Double) {
    #if os(macOS)
    RunLoop.current.run(until: Date(timeIntervalSinceNow: seconds))
    #else
    Thread.sleep(forTimeInterval: seconds)
    #endif
}

let exeDir = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().path
let libPath = arg("--lib") ?? URL(fileURLWithPath: exeDir).appendingPathComponent(EOSConfig.libraryName).path
guard let config = EOSConfig.load(searching: [exeDir, FileManager.default.currentDirectoryPath]) else {
    finish(3, "No Epic product IDs (set GEZ_EOS_* or put eos.json next to the program).")
}
let cache = NSTemporaryDirectory() + "gez-eos-\(name)"
try? FileManager.default.createDirectory(atPath: cache, withIntermediateDirectories: true)
EOSTransport.setVerbose(CommandLine.arguments.contains("--verbose"))
if let err = EOSTransport.start(config: config, libraryPath: libPath, cacheDirectory: cache,
                                productVersion: GameVersion.current) {
    finish(4, "Epic did not start: \(err)")
}

let login: EOSLogin
if let i = CommandLine.arguments.firstIndex(of: "--devauth"), i + 2 < CommandLine.arguments.count {
    login = .devAuth(hostPort: CommandLine.arguments[i + 1], credential: CommandLine.arguments[i + 2])
} else {
    login = .device(displayName: name)
}
let transport = EOSTransport(host: isHost, code: code, login: login, bucket: "gez-\(GameVersion.current)")
transport.verboseLog = CommandLine.arguments.contains("--verbose")
transport.maxLobbyAttempts = Int(timeout / 4)

let session: MultiplayerSession
if isHost {
    session = MultiplayerSession(hostName: name, setup: GameSetup(seed: seed, battleMode: mode))
} else {
    session = MultiplayerSession(joiningAs: name)
}
session.sessionFactory = { setup, myTag in
    let g = try GameSession(tag: myTag, seed: setup.seed,
                            aiSetting: AIBehaviourSetting(rawValue: setup.aiSetting) ?? .historical)
    g.autosaveFrequency = .never
    return g
}
let net = NetGame(session: session, transport: transport)

var lines: [String] = []
session.onChecksum = { step, sum in
    guard let g = session.session else { return }
    let d = g.date
    lines.append("LOCKSTEP \(step) \(d.year)-\(d.month)-\(d.day) \(String(sum.combined, radix: 16)) "
                 + sum.parts.map { String($0, radix: 16) }.joined(separator: " "))
}

say("\(isHost ? "Hosting" : "Joining") \(code) as \(name) (\(tag)), \(days) days, battles: \(mode.rawValue).")
let started = Date()
var picked = false
var bot = BotPlayer(seed: isHost ? 11 : 22)
var lastReport = Date()
var logShown = 0

while true {
    if Date().timeIntervalSince(started) > timeout { finish(5, "Timed out after \(Int(timeout)) s.") }
    net.pump()
    while logShown < net.log.count { say(net.log[logShown]); logShown += 1 }
    for line in transport.takeSDKLog() { say("EOS: \(line)") }
    if case .ended(let why) = session.phase {
        finish(isHost ? 6 : (session.session.map { $0.simulation.ticksRun >= days } == true ? 0 : 6), "Ended: \(why)")
    }
    if let d = session.desync { finish(7, "DESYNC: \(d.text)") }

    switch session.phase {
    case .lobby:
        if isHost {
            if !picked { session.pickCountry(tag); picked = true }
            if session.setup.players.count >= 2 && session.startBlocker.isEmpty {
                do { try session.startGame(); say("Started with \(session.setup.players.map(\.name)).") }
                catch { finish(8, "Could not start: \(error)") }
            }
        } else if session.localSlot >= 0 && !picked {
            session.pickCountry(tag)
            picked = true
        }
    case .playing:
        guard let g = session.session else { break }
        let done = g.simulation.ticksRun >= days
        if !done {
            bot.act(in: g)
            if isHost && g.speed == .paused { g.speed = .five }
            session.frame(days: isHost ? min(2, days - g.simulation.ticksRun) : 0)
        } else if isHost {
            // Keep serving until the guest has caught up and said goodbye.
            g.speed = .paused
            session.frame(days: 0)
            if !session.setup.players.dropFirst().contains(where: \.connected) {
                break
            }
        } else {
            net.pump()
            session.leave()
            net.pump()
            break
        }
        if Date().timeIntervalSince(lastReport) > 30 {
            lastReport = Date()
            say("\(g.date): day \(g.simulation.ticksRun)/\(days), step \(session.nextStep)\(session.waitingFor.isEmpty ? "" : ", " + session.waitingFor)")
        }
    case .ended:
        break
    }
    if let g = session.session, g.simulation.ticksRun >= days,
       isHost ? !session.setup.players.dropFirst().contains(where: \.connected) : true {
        break
    }
    if case .lobby = session.phase, Date().timeIntervalSince(lastReport) > 30 {
        lastReport = Date()
        say("Still in the lobby after \(Int(Date().timeIntervalSince(started))) s (signed in: \(transport.localAddress.isEmpty ? "no" : "yes")).")
    }
    waitBriefly(0.005)
}

for _ in 0..<200 { net.pump(); waitBriefly(0.01) }
let text = lines.joined(separator: "\n") + "\n"
if let outPath { try? text.write(toFile: outPath, atomically: true, encoding: .utf8) }
say("Done: \(lines.count) monthly checksums, \(bot.ordersSent) bot orders, \(Int(Date().timeIntervalSince(started))) s.")
EOSTransport.shutdown()
exit(0)
