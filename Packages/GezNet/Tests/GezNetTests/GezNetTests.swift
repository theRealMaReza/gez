import XCTest
import Foundation
import GezCore
@testable import GezNet

final class GezNetTests: XCTestCase {
    func testFramerSplitsAndJoinsLargeMessages() {
        var a = Framer(maxPacket: 1170)
        var b = Framer(maxPacket: 1170)
        var rng = GameRandom(seed: 4)
        let big = Data((0..<50_000).map { _ in UInt8(truncatingIfNeeded: rng.next()) })
        let small = Data("hello".utf8)
        let packets = a.split(big) + a.split(small)
        XCTAssertTrue(packets.allSatisfy { $0.count <= 1170 })
        var got: [Data] = []
        for p in packets { if let m = b.join(p, from: "x") { got.append(m) } }
        XCTAssertEqual(got, [big, small])
    }

    func testFramerKeepsPeersApart() {
        var a = Framer(maxPacket: 100)
        var b = Framer(maxPacket: 100)
        var r = Framer(maxPacket: 100)
        let m1 = Data(repeating: 1, count: 300), m2 = Data(repeating: 2, count: 250)
        let p1 = a.split(m1), p2 = b.split(m2)
        var got: [String: Data] = [:]
        for i in 0..<max(p1.count, p2.count) {
            if i < p1.count, let m = r.join(p1[i], from: "one") { got["one"] = m }
            if i < p2.count, let m = r.join(p2[i], from: "two") { got["two"] = m }
        }
        XCTAssertEqual(got["one"], m1)
        XCTAssertEqual(got["two"], m2)
    }

    func testJoinCodes() {
        var rng = GameRandom(seed: 9)
        for _ in 0..<200 {
            let c = JoinCode.make(using: &rng)
            XCTAssertEqual(c.count, 7)
            XCTAssertEqual(JoinCode.normalize(c), c)
            XCTAssertFalse(c.contains("0") || c.contains("O") || c.contains("1") || c.contains("I") || c.contains("L"))
        }
        XCTAssertEqual(JoinCode.normalize(" kz7 qm4 "), "KZ7-QM4")
        XCTAssertEqual(JoinCode.normalize("kz7-qm4"), "KZ7-QM4")
        XCTAssertNil(JoinCode.normalize("KZ0-QM4"))
        XCTAssertNil(JoinCode.normalize("KZ7-QM"))
    }

    func testConfigNeedsEveryID() {
        XCTAssertFalse(EOSConfig(productId: "a", sandboxId: "", deploymentId: "c", clientId: "d", clientSecret: "e").isComplete)
        XCTAssertTrue(EOSConfig(productId: "a", sandboxId: "b", deploymentId: "c", clientId: "d", clientSecret: "e").isComplete)
    }

    /// Two NetGames over ExternalTransports wired back to back (as Godot's
    /// local Wi-Fi code does): lobby, start and a few days of lockstep.
    func testNetGamesPlayOverAnExternalTransport() throws {
        let hostT = ExternalTransport(localAddress: "h")
        let peerT = ExternalTransport(localAddress: "p", hostAddress: "h")
        let host = MultiplayerSession(hostName: "Ana", setup: GameSetup(battleMode: .autoResolve))
        let peer = MultiplayerSession(joiningAs: "Bo")
        let factory: (GameSetup, String) throws -> GameSession = { s, tag in
            let g = try GameSession(tag: tag, seed: s.seed)
            g.autosaveFrequency = .never
            return g
        }
        host.sessionFactory = factory
        peer.sessionFactory = factory
        let a = NetGame(session: host, transport: hostT)
        let b = NetGame(session: peer, transport: peerT)
        peerT.push(.joined(host: "h"))
        func wire() {
            a.pump(); b.pump()
            for (to, d) in hostT.takeOutgoing() where to == "p" { peerT.push(.message(from: "h", d)) }
            for (to, d) in peerT.takeOutgoing() where to == "h" { hostT.push(.message(from: "p", d)) }
        }
        for _ in 0..<5 { wire() }
        host.pickCountry("TUR")
        peer.pickCountry("VEN")
        for _ in 0..<5 { wire() }
        try host.startGame()
        for _ in 0..<5 { wire() }
        XCTAssertEqual(peer.phase, .playing)
        for _ in 0..<40 {
            host.frame(days: 1)
            wire()
            peer.frame(days: 0)
            wire()
        }
        for _ in 0..<5 {   // let the guest run the last steps
            wire()
            peer.frame(days: 0)
        }
        XCTAssertEqual(host.session!.simulation.ticksRun, peer.session!.simulation.ticksRun)
        XCTAssertGreaterThan(host.session!.simulation.ticksRun, 30)
        XCTAssertNil(WorldChecksum.describeFirstDifference(host.session!.simulation, peer.session!.simulation))
    }

    func testEpicSaysPlainlyWhenItIsNotInThisBuild() {
        if EOSTransport.isCompiled { return }
        let err = EOSTransport.start(config: EOSConfig(productId: "a", sandboxId: "b", deploymentId: "c", clientId: "d", clientSecret: "e"),
                                     libraryPath: "/nowhere", cacheDirectory: NSTemporaryDirectory(), productVersion: "t")
        XCTAssertEqual(err, "Online play (Epic) is not in this build.")
    }
}
