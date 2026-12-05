import XCTest
import Foundation
@testable import GezCore

/// Phase 19 part 8: saving a multiplayer game and continuing it.
final class MultiplayerSaveTests: XCTestCase {
    func testSaveRemembersThePlayersAndTheHostsRules() throws {
        let t = try MultiplayerTests.makeTable(mode: .watch)
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("gez-mp-\(UUID().uuidString)")
        t.hostGame.savesDirectory = dir
        for _ in 0..<20 { t.frame(days: 2) }
        let url = try XCTUnwrap(t.hostGame.saveGame(named: "Two of us"))
        let data = try Data(contentsOf: url)
        let meta = try XCTUnwrap(SaveStorage.listSaves(in: dir).first?.metadata)
        let info = try XCTUnwrap(meta.multiplayer)
        XCTAssertEqual(info.players.map(\.tag), ["TUR", "VEN"])
        XCTAssertEqual(info.players.map(\.name), ["Ana", "Bo"])
        XCTAssertEqual(info.battleMode, .watch)
        XCTAssertEqual(info.nextStep, t.host.nextStep)
        XCTAssertFalse(data.isEmpty)
    }

    /// Save part-way, start a new table from the save: both computers load
    /// the same world and keep in step as if nothing happened.
    func testContinuingASavedGameKeepsEveryoneInStep() throws {
        let first = try MultiplayerTests.makeTable(mode: .pause, delay: 2, seed: 9)
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("gez-mp-\(UUID().uuidString)")
        first.hostGame.savesDirectory = dir
        LockstepLongTests.play(first, days: 90)
        let url = try XCTUnwrap(first.hostGame.saveGame(named: "Spring 1453"))
        let saved = WorldChecksum(first.hostGame.simulation)
        let savedDate = first.hostGame.date

        // A new evening: the host continues the save; the friend rejoins.
        let host = MultiplayerSession(hostName: "Ana")
        let peer = MultiplayerSession(joiningAs: "Bo")
        host.sessionFactory = MultiplayerTests.factory
        peer.sessionFactory = MultiplayerTests.factory
        let net = LoopbackNetwork(host: host, delay: 2)
        net.connect(peer, as: "bo")
        net.settle()
        try host.continueSave(try Data(contentsOf: url))
        XCTAssertEqual(host.setup.players[0].tag, "TUR", "the host keeps the saved country")
        XCTAssertEqual(host.savedSeats.map(\.tag), ["TUR", "VEN"])
        XCTAssertEqual(host.setup.battleMode, .pause)
        peer.pickCountry("VEN")
        net.settle()
        try host.startGame()
        net.settle()
        let t = MultiplayerTests.Table(net: net, host: host, peer: peer)
        XCTAssertEqual(t.hostGame.date, savedDate)
        XCTAssertEqual(t.peerGame.date, savedDate)
        let loaded = WorldChecksum(t.hostGame.simulation)
        for name in ["random numbers", "province owners", "treasuries", "armies", "wars"] {
            let i = try XCTUnwrap(WorldChecksum.partNames.firstIndex(of: name))
            XCTAssertEqual(loaded.parts[i], saved.parts[i], "\(name) as saved")
        }
        XCTAssertEqual(WorldChecksum(t.hostGame.simulation), WorldChecksum(t.peerGame.simulation))
        XCTAssertEqual(host.nextStep, first.host.nextStep)
        LockstepLongTests.play(t, days: 60)
        XCTAssertNil(WorldChecksum.describeFirstDifference(t.hostGame.simulation, t.peerGame.simulation))
    }

    func testAnOldVersionsSaveIsRefusedPlainly() throws {
        let s = try GameSession(tag: "TUR", seed: 1)
        var data = try SaveStorage.encodeArchive(s.simulation, name: "old", playerTag: "TUR")
        let text = String(decoding: data, as: UTF8.self).replacingOccurrences(of: "\"\(GameVersion.current)\"", with: "\"0.1\"")
        data = Data(text.utf8)
        let host = MultiplayerSession(hostName: "Ana")
        XCTAssertThrowsError(try host.continueSave(data)) { error in
            XCTAssertTrue("\(error)".contains("0.1"), "\(error)")
        }
    }

    func testNoSavingDuringAHandFoughtBattle() throws {
        let t = try MultiplayerBattleTests.makeClash(.pause)
        t.hostGame.savesDirectory = FileManager.default.temporaryDirectory.appendingPathComponent("gez-mp-\(UUID().uuidString)")
        MultiplayerBattleTests.run(t) { t.peerGame.pendingBattlePrompt != nil }
        XCTAssertTrue(t.peerGame.chooseLeadPendingBattleInPerson())
        MultiplayerBattleTests.run(t) { t.hostGame.multiplayerBattle != nil }
        XCTAssertNil(t.hostGame.saveGame(named: "mid-battle"))
        XCTAssertEqual(t.hostGame.lastSaveStatus, "Can't save during a hand-fought battle.")
    }
}
