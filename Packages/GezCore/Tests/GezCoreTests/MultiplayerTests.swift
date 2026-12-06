import XCTest
import Foundation
@testable import GezCore

/// Phase 19 parts 2–3: orders and lockstep, over an in-memory network.
final class MultiplayerTests: XCTestCase {
    /// A host (TUR) and one joining player (VEN), started and connected.
    struct Table {
        let net: LoopbackNetwork
        let host: MultiplayerSession
        let peer: MultiplayerSession
        var hostGame: GameSession { host.session! }
        var peerGame: GameSession { peer.session! }

        /// One frame on both computers: the host runs `days` days.
        func frame(days: Int = 1) {
            host.frame(days: days)
            net.pump()
            peer.frame(days: 0)
            net.pump()
        }

        /// Lets the peer run every step the host has sent.
        func catchUp() {
            for _ in 0..<10 {
                net.settle()
                peer.frame(days: 0)
            }
            net.settle()
        }
    }

    static func factory(_ setup: GameSetup, _ tag: String) throws -> GameSession {
        let g = try GameSession(tag: tag, seed: setup.seed,
                                aiSetting: AIBehaviourSetting(rawValue: setup.aiSetting) ?? .historical)
        g.autosaveFrequency = .never
        return g
    }

    static func makeTable(mode: BattleMode = .autoResolve, delay: Int = 0, seed: UInt64 = 1453,
                          hostTag: String = "TUR", peerTag: String = "VEN", timeLimit: Int = 60) throws -> Table {
        var setup = GameSetup(seed: seed, battleMode: mode)
        setup.battleTimeLimit = timeLimit
        let host = MultiplayerSession(hostName: "Ana", setup: setup)
        let peer = MultiplayerSession(joiningAs: "Bo")
        host.sessionFactory = factory
        peer.sessionFactory = factory
        let net = LoopbackNetwork(host: host, delay: delay)
        net.connect(peer, as: "bo")
        net.settle()
        XCTAssertEqual(peer.localSlot, 1)
        host.pickCountry(hostTag)
        peer.pickCountry(peerTag)
        net.settle()
        XCTAssertEqual(host.startBlocker, "")
        try host.startGame()
        net.settle()
        XCTAssertEqual(peer.phase, .playing)
        return Table(net: net, host: host, peer: peer)
    }

    func testSinglePlayerOrderRunsAtOnce() throws {
        let s = try GameSession(tag: "TUR", seed: 1453)
        let me = try XCTUnwrap(s.playerCountry)
        let r = s.perform(.setTax(taxClass: TaxClass.allCases[0].rawValue, level: 0.5))
        XCTAssertTrue(r.ok)
        XCTAssertFalse(r.pending)
        XCTAssertFalse(s.isMultiplayer)
        let refused = s.perform(.moveArmy(army: 999_999, province: 0))
        XCTAssertFalse(refused.ok)
        XCTAssertEqual(s.playerCountry, me)
    }

    func testMessagesSurviveTheWire() {
        let step = Step(index: 7, system: [.playerLeft(slot: 2)], orders: [
            IssuedOrder(slot: 1, order: .moveArmy(army: 3, province: 44)),
            IssuedOrder(slot: 0, order: .proposePeace(war: "w1", target: 4, provinces: [1, 2], indemnity: 12.5, reparations: true,
                                                      subjectMode: 1, release: [3], annul: [],
                                                      humiliate: true, changeReligion: false)),
            IssuedOrder(slot: 1, order: .battleAction(battle: "b", tick: 12,
                                                      action: .path(units: [1, 2], points: [TacticalPoint(x: 1, y: 2)]))),
        ], advance: true)
        let back = NetMessage.decode(NetMessage.step(step).encoded())
        XCTAssertEqual(back, .step(step))
        XCTAssertEqual(PlayerOrder.moveArmy(army: 1, province: 2).name, "moveArmy")
    }

    func testLobbyStartsTheSameGameOnBothComputers() throws {
        let t = try Self.makeTable()
        let tur = try XCTUnwrap(t.hostGame.world.countries.id(forTag: "TUR"))
        let ven = try XCTUnwrap(t.hostGame.world.countries.id(forTag: "VEN"))
        XCTAssertEqual(t.hostGame.playerCountry, tur)
        XCTAssertEqual(t.peerGame.playerCountry, ven)
        XCTAssertEqual(t.hostGame.world.humanCountries, [tur, ven])
        XCTAssertEqual(t.peerGame.world.humanCountries, [tur, ven])
        XCTAssertEqual(WorldChecksum(t.hostGame.simulation), WorldChecksum(t.peerGame.simulation))
    }

    func testAJoiningPlayerCannotTakeATakenCountry() throws {
        let host = MultiplayerSession(hostName: "Ana")
        let peer = MultiplayerSession(joiningAs: "Bo")
        let net = LoopbackNetwork(host: host)
        net.connect(peer, as: "bo")
        net.settle()
        host.pickCountry("TUR")
        peer.pickCountry("TUR")
        net.settle()
        XCTAssertEqual(host.setup.players[1].tag, "")
        XCTAssertFalse(host.startBlocker.isEmpty)
    }

    func testOrdersRunOnTheSameStepEverywhere() throws {
        let t = try Self.makeTable(delay: 2)
        let ven = try XCTUnwrap(t.peerGame.playerCountry)
        // The peer raises taxes; the host's own player raises levies.
        let queued = t.peerGame.perform(.setTax(taxClass: TaxClass.allCases[0].rawValue, level: 0.25))
        XCTAssertTrue(queued.pending)
        t.hostGame.perform(.raiseAllLevies)
        for _ in 0..<40 { t.frame() }
        t.catchUp()
        XCTAssertGreaterThan(t.hostGame.date.ordinal, Scenario1453.startDate.ordinal)
        XCTAssertEqual(t.hostGame.date, t.peerGame.date)
        XCTAssertEqual(t.hostGame.world.countries.taxLevel[ven.index][0], 0.25)
        XCTAssertEqual(t.peerGame.world.countries.taxLevel[ven.index][0], 0.25)
        XCTAssertEqual(WorldChecksum(t.hostGame.simulation), WorldChecksum(t.peerGame.simulation))
    }

    func testAnotherPlayersOrderLeavesMySelectionAlone() throws {
        let t = try Self.makeTable()
        let w = t.hostGame.world
        let tur = try XCTUnwrap(t.hostGame.playerCountry)
        let a = w.military.armies
        let mine = try XCTUnwrap((0..<a.count).first { a.alive[$0] && a.owner[$0] == tur })
        t.hostGame.selectedArmy = ArmyID(Int32(mine))
        t.peerGame.perform(.raiseAllLevies)   // selects new armies on the peer's own screen only
        for _ in 0..<5 { t.frame() }
        t.catchUp()
        XCTAssertEqual(t.hostGame.selectedArmy, ArmyID(Int32(mine)))
        XCTAssertEqual(t.hostGame.playerCountry, tur)
    }

    func testPeersCannotChangeSpeedButCanPause() throws {
        let t = try Self.makeTable()
        t.hostGame.speed = .three
        t.net.settle()
        XCTAssertEqual(t.peer.hostSpeed, GameSpeed.three.rawValue)
        t.peerGame.faster()
        t.net.settle()
        XCTAssertEqual(t.hostGame.speed, .three)
        t.peerGame.togglePause()
        t.net.settle()
        XCTAssertFalse(t.host.hostHold.isEmpty)
        let before = t.hostGame.date
        t.frame(days: 3)
        XCTAssertEqual(t.hostGame.date, before)
        t.peerGame.togglePause()
        t.net.settle()
        t.frame(days: 3)
        XCTAssertGreaterThan(t.hostGame.date.ordinal, before.ordinal)
    }

    func testALeavingPlayersCountryGoesToTheAI() throws {
        let t = try Self.makeTable()
        let ven = try XCTUnwrap(t.peerGame.playerCountry)
        t.host.peerLost("bo")
        t.frame()
        XCTAssertFalse(t.hostGame.world.humanCountries.contains(ven))
        XCTAssertFalse(t.host.setup.players[1].connected)
    }

    func testOrdersAreRefusedBeforeTheGameStarts() {
        let host = MultiplayerSession(hostName: "Ana")
        XCTAssertFalse(host.submit(.raiseAllLevies).ok)
        XCTAssertThrowsError(try host.startGame())
    }

    func testChecksumNamesTheFirstDifferingPart() throws {
        let s = try GameSession(tag: "TUR", seed: 1453)
        let a = WorldChecksum(s.simulation)
        s.simulation.world.countries.treasury[3] += 1
        let b = WorldChecksum(s.simulation)
        XCTAssertEqual(a.firstDifference(from: b), "treasuries")
        XCTAssertNil(a.firstDifference(from: a))
        XCTAssertEqual(a.parts.count, WorldChecksum.partNames.count)
    }
}
