import XCTest
import Foundation
@testable import GezCore

/// Phase 19 part 3: two computers fed the same orders stay identical for
/// years, and when they don't, the check says exactly where.
final class LockstepLongTests: XCTestCase {
    typealias Table = MultiplayerTests.Table

    /// Plays `days` days with a bot at each seat. Returns every monthly
    /// checksum each computer computed, by step.
    @discardableResult
    static func play(_ t: Table, days: Int, daysPerFrame: Int = 3,
                     file: StaticString = #filePath, line: UInt = #line) -> (host: [Int: WorldChecksum], peer: [Int: WorldChecksum]) {
        var hostSums: [Int: WorldChecksum] = [:]
        var peerSums: [Int: WorldChecksum] = [:]
        t.host.onChecksum = { hostSums[$0] = $1 }
        t.peer.onChecksum = { peerSums[$0] = $1 }
        var hostBot = BotPlayer(seed: 11)
        var peerBot = BotPlayer(seed: 22)
        let start = t.hostGame.simulation.ticksRun
        var frames = 0
        while t.hostGame.simulation.ticksRun - start < days && frames < days * 4 {
            hostBot.act(in: t.hostGame)
            peerBot.act(in: t.peerGame)
            t.frame(days: daysPerFrame)
            frames += 1
            if t.host.desync != nil { break }
        }
        t.catchUp()
        XCTAssertNil(t.host.desync?.text, file: file, line: line)
        XCTAssertGreaterThan(hostBot.ordersSent + peerBot.ordersSent, days / 30, "the bots should be busy", file: file, line: line)
        return (hostSums, peerSums)
    }

    static func assertIdentical(_ t: Table, _ sums: (host: [Int: WorldChecksum], peer: [Int: WorldChecksum]),
                                file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(t.hostGame.date, t.peerGame.date, file: file, line: line)
        XCTAssertFalse(sums.host.isEmpty, file: file, line: line)
        for (step, mine) in sums.host.sorted(by: { $0.key < $1.key }) {
            guard let theirs = sums.peer[step] else { continue }
            if let part = mine.firstDifference(from: theirs) {
                XCTFail("step \(step): computers differ in \(part)", file: file, line: line)
                return
            }
        }
        XCTAssertNil(WorldChecksum.describeFirstDifference(t.hostGame.simulation, t.peerGame.simulation),
                     file: file, line: line)
    }

    func testTwoComputersStayIdenticalForAYear() throws {
        let t = try MultiplayerTests.makeTable(mode: .pause, delay: 3)
        let sums = Self.play(t, days: 366)
        Self.assertIdentical(t, sums)
        XCTAssertGreaterThanOrEqual(sums.peer.count, 11)
    }

    func testTwoComputersStayIdenticalForTenYears() throws {
        try skipUnlessLongTests()
        let t = try MultiplayerTests.makeTable(mode: .pause, delay: 5, seed: 77)
        let sums = Self.play(t, days: 3652, daysPerFrame: 5)
        Self.assertIdentical(t, sums)
        XCTAssertGreaterThanOrEqual(sums.peer.count, 119)
    }

    /// A third game, started alone and fed only the recorded steps, ends
    /// exactly where the live game did: the orders are the whole story.
    func testReplayingTheRecordedOrdersGivesTheSameWorld() throws {
        let t = try MultiplayerTests.makeTable(mode: .autoResolve, delay: 2, seed: 5)
        t.host.recordSteps = true
        Self.play(t, days: 200)
        let replay = try MultiplayerTests.factory(t.host.setup, "TUR")
        var humans = Set<CountryID>()
        for p in t.host.setup.players { if let c = replay.world.countries.id(forTag: p.tag) { humans.insert(c) } }
        replay.simulation.world.humanCountries = humans
        replay.simulation.interceptHumanBattles = false
        for step in t.host.stepLog {
            MultiplayerSession.apply(step, players: t.host.setup.players, to: replay)
        }
        XCTAssertFalse(t.host.stepLog.filter { !$0.orders.isEmpty }.isEmpty)
        XCTAssertNil(WorldChecksum.describeFirstDifference(t.hostGame.simulation, replay.simulation))
    }

    /// One computer's world is nudged behind the lockstep's back: at the
    /// next month the host stops the game and names what differs and whose.
    func testADesyncIsCaughtAndNamed() throws {
        let t = try MultiplayerTests.makeTable(mode: .autoResolve)
        let ven = try XCTUnwrap(t.peerGame.playerCountry)
        t.peerGame.simulation.world.countries.treasury[ven.index] += 0.5
        for _ in 0..<40 where t.host.desync == nil { t.frame(days: 2) }
        t.net.settle()
        let report = try XCTUnwrap(t.host.desync)
        XCTAssertEqual(report.part, "treasuries")
        XCTAssertEqual(report.player, "Bo")
        XCTAssertEqual(t.peer.desync, report)
        XCTAssertTrue(report.text.contains("treasuries"))
        // Nothing runs after a desync.
        let date = t.hostGame.date
        t.frame(days: 5)
        XCTAssertEqual(t.hostGame.date, date)
        XCTAssertFalse(t.hostGame.perform(.raiseAllLevies).ok)
        let detail = try XCTUnwrap(WorldChecksum.describeFirstDifference(t.hostGame.simulation, t.peerGame.simulation))
        XCTAssertTrue(detail.hasPrefix("treasuries: ") && detail.contains("(VEN)"), detail)
    }

    func testDescribeFirstDifferenceNamesTheProvince() throws {
        let a = Simulation(world: Scenario1453.makeWorld(), startDate: Scenario1453.startDate, seed: 3)
        let b = Simulation(world: Scenario1453.makeWorld(), startDate: Scenario1453.startDate, seed: 3)
        XCTAssertNil(WorldChecksum.describeFirstDifference(a, b))
        b.world.provinces.fortGarrison[12] += 1
        let text = try XCTUnwrap(WorldChecksum.describeFirstDifference(a, b))
        XCTAssertTrue(text.hasPrefix("garrisons: "), text)
        XCTAssertTrue(text.contains("#12"), text)
    }

    /// For the "Lockstep across platforms" CI job: plays a fixed bot game
    /// and prints the monthly checksums; the job compares the Mac, Windows
    /// and Linux printouts (and two Linux runs, whose dictionaries hash in
    /// different orders) line by line.
    func testPrintLockstepFingerprints() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["GEZ_LOCKSTEP_PRINT"] == "1",
                          "runs in the Lockstep across platforms job only")
        let days = Int(ProcessInfo.processInfo.environment["GEZ_LOCKSTEP_DAYS"] ?? "1826") ?? 1826
        let t = try MultiplayerTests.makeTable(mode: .pause, delay: 3, seed: 1453)
        var lines: [String] = []
        t.host.onChecksum = { step, sum in
            let d = t.hostGame.date
            lines.append("LOCKSTEP \(step) \(d.year)-\(d.month)-\(d.day) \(String(sum.combined, radix: 16)) "
                         + sum.parts.map { String($0, radix: 16) }.joined(separator: " "))
        }
        var hostBot = BotPlayer(seed: 11)
        var peerBot = BotPlayer(seed: 22)
        while t.hostGame.simulation.ticksRun < days && t.host.desync == nil {
            hostBot.act(in: t.hostGame)
            peerBot.act(in: t.peerGame)
            t.frame(days: 3)
        }
        t.catchUp()
        XCTAssertNil(t.host.desync?.text)
        let out = lines.joined(separator: "\n") + "\n"
        if let path = ProcessInfo.processInfo.environment["GEZ_LOCKSTEP_OUT"] {
            try out.write(toFile: path, atomically: true, encoding: .utf8)
        }
        print(out)
    }
}
