import XCTest
import Foundation
@testable import GezCore

/// Phase 19 part 7: battles fought by hand in a multiplayer game, under each
/// of the host's three rules. France (host) and England (joining player)
/// meet at Bordeaux in 1453, as in BattleEngineTests.
final class MultiplayerBattleTests: XCTestCase {
    typealias Table = MultiplayerTests.Table

    /// The same clash on both computers (before any step, so they agree).
    static func spawnClash(_ t: Table) throws {
        for g in [t.hostGame, t.peerGame] {
            let fra = try XCTUnwrap(g.world.countries.id(forTag: "FRA"))
            let eng = try XCTUnwrap(g.world.countries.id(forTag: "ENG"))
            let bordeaux = try XCTUnwrap(g.world.provinces.id(named: "Bordeaux"))
            for aid in g.world.military.armies(in: bordeaux) { g.simulation.world.military.armies.remove(aid) }
            let inf = try XCTUnwrap(g.world.military.unit("infantry"))
            g.simulation.world.military.armies.append(name: "Garrison Relief", owner: fra, province: bordeaux,
                regiments: [Regiment(type: inf.id, origin: .professional, men: 1_000, morale: 3.0)])
            g.simulation.world.military.armies.append(name: "Lancaster Guard", owner: eng, province: bordeaux,
                regiments: [Regiment(type: inf.id, origin: .professional, men: 1_000, morale: 3.0)])
        }
        XCTAssertEqual(WorldChecksum(t.hostGame.simulation), WorldChecksum(t.peerGame.simulation))
    }

    static func makeClash(_ mode: BattleMode, timeLimit: Int = 600) throws -> Table {
        let t = try MultiplayerTests.makeTable(mode: mode, delay: 1, hostTag: "FRA", peerTag: "ENG", timeLimit: timeLimit)
        try spawnClash(t)
        return t
    }

    /// Runs frames until `done` or `limit` frames.
    static func run(_ t: Table, frames limit: Int = 60, until done: () -> Bool) {
        for _ in 0..<limit {
            if done() { return }
            t.frame(days: 1)
        }
        t.catchUp()
    }

    func testPausedGameWaitsWhileTheJoiningPlayerFightsThenBothAgree() throws {
        let t = try Self.makeClash(.pause)
        Self.run(t) { t.peerGame.pendingBattlePrompt != nil }
        XCTAssertNotNil(t.peerGame.pendingBattlePrompt, "England is asked")
        XCTAssertTrue(t.host.hostHold.hasPrefix("Waiting for"), t.host.hostHold)
        let date = t.hostGame.date

        XCTAssertTrue(t.peerGame.chooseLeadPendingBattleInPerson())
        Self.run(t) { t.peerGame.tacticalBattle != nil }
        let peerBattle = try XCTUnwrap(t.peerGame.tacticalBattle)
        XCTAssertNil(t.hostGame.tacticalBattle, "pause mode: the others don't watch")
        XCTAssertNotNil(t.hostGame.multiplayerBattle, "but they keep a copy")
        XCTAssertTrue(t.host.hostHold.contains("is fighting"), t.host.hostHold)
        XCTAssertFalse(t.hostGame.startTacticalBattle(), "only the fighter commands")

        // England fights: starts, gives a few orders, lets it run to the end.
        XCTAssertTrue(t.peerGame.startTacticalBattle())
        t.peerGame.setTacticalBattleSpeed(3)
        let mine = (0..<peerBattle.units.count).filter { peerBattle.units.side[$0] == peerBattle.playerSide }
        var frames = 0
        while t.peerGame.tacticalBattle?.phase != .ended && frames < 6000 {
            if frames == 20 { _ = t.peerGame.orderBattleStance(unitIndices: mine, stance: BattleStance.allCases[0]) }
            if frames == 40 { _ = t.peerGame.orderBattleMove(unitIndices: mine, x: 500, y: 400) }
            t.peerGame.tickTacticalBattle(deltaSeconds: 0.25)
            if frames % 50 == 0 { t.frame(days: 1) }
            frames += 1
        }
        XCTAssertEqual(t.peerGame.tacticalBattle?.phase, .ended)
        XCTAssertEqual(t.hostGame.date, date, "the campaign waited")
        XCTAssertNotNil(t.peerGame.finishTacticalBattle())
        Self.run(t) { t.hostGame.simulation.activeTacticalBattleID == nil && t.peerGame.tacticalBattle == nil }
        XCTAssertNil(t.peerGame.simulation.activeTacticalBattleID)
        XCTAssertNotNil(t.peerGame.lastTacticalBattleResult)
        for _ in 0..<10 { t.frame(days: 1) }
        t.catchUp()
        XCTAssertGreaterThan(t.hostGame.date.ordinal, date.ordinal, "time moves again")
        XCTAssertNil(WorldChecksum.describeFirstDifference(t.hostGame.simulation, t.peerGame.simulation))
    }

    func testWatchModeShowsTheBattleToEveryone() throws {
        let t = try Self.makeClash(.watch)
        Self.run(t) { t.peerGame.pendingBattlePrompt != nil }
        XCTAssertTrue(t.peerGame.chooseLeadPendingBattleInPerson())
        Self.run(t) { t.hostGame.tacticalBattle != nil && t.peerGame.tacticalBattle != nil }
        XCTAssertNotNil(t.hostGame.tacticalBattle, "the host watches")
        XCTAssertEqual(t.hostGame.tickTacticalBattle(deltaSeconds: 1), 0, "a watcher's copy only follows")
        XCTAssertTrue(t.peerGame.startTacticalBattle())
        t.peerGame.setTacticalBattleSpeed(3)
        for _ in 0..<200 { t.peerGame.tickTacticalBattle(deltaSeconds: 0.25) }
        Self.run(t, frames: 10) { false }
        let fighterTick = try XCTUnwrap(t.peerGame.tacticalBattle?.tickCount)
        let watcherTick = try XCTUnwrap(t.hostGame.tacticalBattle?.tickCount)
        XCTAssertGreaterThan(watcherTick, 0, "the watcher's battle moved")
        XCTAssertLessThanOrEqual(fighterTick - watcherTick, 5, "and keeps up with the fighter")
        var guardFrames = 0
        while t.peerGame.tacticalBattle?.phase != .ended && guardFrames < 20_000 {
            t.peerGame.tickTacticalBattle(deltaSeconds: 0.25)
            guardFrames += 1
        }
        XCTAssertNotNil(t.peerGame.finishTacticalBattle())
        Self.run(t) { t.hostGame.tacticalBattle == nil && t.peerGame.tacticalBattle == nil }
        XCTAssertNil(t.hostGame.tacticalBattle)
        t.catchUp()
        XCTAssertNil(WorldChecksum.describeFirstDifference(t.hostGame.simulation, t.peerGame.simulation))
    }

    func testTimeLimitResolvesAnUnansweredBattleOnTheMap() throws {
        let t = try Self.makeClash(.pause, timeLimit: 0)
        let start = t.hostGame.date
        for _ in 0..<30 { t.frame(days: 1) }
        t.catchUp()
        XCTAssertGreaterThan(t.hostGame.date.ordinal, start.ordinal + 5, "nobody chose, yet time went on")
        XCTAssertNil(t.hostGame.simulation.pendingHumanBattleID.flatMap { id in
            t.hostGame.world.military.battles.first { $0.id == id && $0.dayCount == 0 }?.id
        })
        XCTAssertNil(WorldChecksum.describeFirstDifference(t.hostGame.simulation, t.peerGame.simulation))
    }

    func testTimeLimitMidFightMakesTheArmyWithdraw() throws {
        let t = try Self.makeClash(.pause, timeLimit: 600)
        Self.run(t) { t.peerGame.pendingBattlePrompt != nil }
        XCTAssertTrue(t.peerGame.chooseLeadPendingBattleInPerson())
        Self.run(t) { t.peerGame.tacticalBattle != nil }
        XCTAssertTrue(t.peerGame.startTacticalBattle())
        Self.run(t, frames: 5) { false }
        // The fighter dawdles; the host's limit runs out (simulated by a timeout order).
        let bid = try XCTUnwrap(t.hostGame.simulation.activeTacticalBattleID)
        let step = Step(index: t.host.nextStep, system: [.battleTimeout(battle: bid)], orders: [], advance: false)
        MultiplayerSession.apply(step, players: t.host.setup.players, to: t.hostGame)
        MultiplayerSession.apply(step, players: t.host.setup.players, to: t.peerGame)
        XCTAssertNil(t.hostGame.simulation.activeTacticalBattleID)
        XCTAssertNil(t.peerGame.tacticalBattle)
        XCTAssertNil(WorldChecksum.describeFirstDifference(t.hostGame.simulation, t.peerGame.simulation))
    }

    func testAutoResolveOnlyNeverAsks() throws {
        let t = try Self.makeClash(.autoResolve)
        for _ in 0..<10 { t.frame(days: 1) }
        t.catchUp()
        XCTAssertNil(t.peerGame.pendingBattlePrompt)
        XCTAssertNil(t.hostGame.pendingBattlePrompt)
        XCTAssertNil(t.hostGame.simulation.pendingHumanBattleID)
        XCTAssertTrue(t.host.hostHold.isEmpty)
        XCTAssertNil(WorldChecksum.describeFirstDifference(t.hostGame.simulation, t.peerGame.simulation))
    }
}
