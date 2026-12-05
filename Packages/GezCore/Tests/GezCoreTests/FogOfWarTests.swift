import XCTest
@testable import GezCore

/// Owner, 5 Dec 2026: fog of war. You see your land and the provinces next
/// to it, what allies, subjects and your overlord see, and around your own
/// armies and fleets; display only, saved with the game.
final class FogOfWarTests: XCTestCase {

    private func world() -> World { Scenario1453.makeWorld() }

    func testOwnLandAndNeighboursVisibleFarLandHidden() throws {
        let w = world()
        let tur = try XCTUnwrap(w.countries.id(forTag: "TUR"))
        let vis = FogOfWar.visibility(for: tur, in: w)
        XCTAssertEqual(vis.provinces.count, w.provinces.count)
        XCTAssertEqual(vis.seas.count, w.seaZones.count)
        for p in w.provinces(ownedBy: tur) {
            XCTAssertTrue(vis.canSee(p))
            for n in w.provinces.neighbors[p.index] { XCTAssertTrue(vis.canSee(n)) }
        }
        let lisbon = try XCTUnwrap(w.provinces.id(named: "Lisboa") ?? w.provinces.id(named: "Lisbon"))
        XCTAssertFalse(vis.canSee(lisbon), "Lisbon is far from the Ottomans")
        XCTAssertTrue(vis.provinces.contains(false))
    }

    func testAlliesShareSight() throws {
        var w = world()
        let tur = try XCTUnwrap(w.countries.id(forTag: "TUR"))
        let por = try XCTUnwrap(w.countries.id(forTag: "POR"))
        let lisbon = try XCTUnwrap(w.provinces.id(named: "Lisboa") ?? w.provinces.id(named: "Lisbon"))
        XCTAssertFalse(FogOfWar.visibility(for: tur, in: w).canSee(lisbon))
        w.diplomacy.addTreaty(Treaty(first: tur, second: por, type: .alliance))
        XCTAssertTrue(FogOfWar.sharers(of: tur, in: w).contains(por))
        XCTAssertTrue(FogOfWar.visibility(for: tur, in: w).canSee(lisbon))
    }

    func testArmyRevealsItsSurroundings() throws {
        var w = world()
        let tur = try XCTUnwrap(w.countries.id(forTag: "TUR"))
        let lisbon = try XCTUnwrap(w.provinces.id(named: "Lisboa") ?? w.provinces.id(named: "Lisbon"))
        let armies = w.military.armies
        let mine = try XCTUnwrap((0..<armies.owner.count).first { armies.alive[$0] && armies.owner[$0] == tur })
        w.military.armies.province[mine] = lisbon
        let vis = FogOfWar.visibility(for: tur, in: w)
        XCTAssertTrue(vis.canSee(lisbon))
        for n in w.provinces.neighbors[lisbon.index] { XCTAssertTrue(vis.canSee(n)) }
    }

    func testFogOffShowsEverything() throws {
        var w = world()
        let tur = try XCTUnwrap(w.countries.id(forTag: "TUR"))
        w.fogOfWar = false
        let vis = FogOfWar.visibility(for: tur, in: w)
        XCTAssertFalse(vis.provinces.contains(false))
        XCTAssertFalse(vis.seas.contains(false))
    }

    func testFogSettingSavedAndNewGameOption() throws {
        let sim = Simulation(world: Scenario1453.makeWorld(), startDate: Scenario1453.startDate, seed: 1453)
        XCTAssertTrue(sim.world.fogOfWar, "On by default")
        sim.world.fogOfWar = false
        let data = try JSONEncoder().encode(SaveSnapshot(capturing: sim))
        let restored = try JSONDecoder().decode(SaveSnapshot.self, from: data).restore()
        XCTAssertFalse(restored.world.fogOfWar)

        let s = try GameSession(tag: "TUR", seed: 1453, fogOfWar: false)
        XCTAssertFalse(s.world.fogOfWar)
        s.startNewGame(tag: "FRA", fogOfWar: true)
        XCTAssertTrue(s.world.fogOfWar)
    }

    /// Fog never changes the game: two runs, one with fog on and one off,
    /// end in the same state.
    func testFogDoesNotChangeTheSimulation() {
        var a = Scenario1453.makeWorld()
        var b = Scenario1453.makeWorld()
        a.fogOfWar = true
        b.fogOfWar = false
        let simA = Simulation(world: a, startDate: Scenario1453.startDate, seed: 7)
        let simB = Simulation(world: b, startDate: Scenario1453.startDate, seed: 7)
        for _ in 0..<60 { simA.tick(); simB.tick() }
        XCTAssertEqual(simA.world.countries.treasury, simB.world.countries.treasury)
        XCTAssertEqual(simA.world.military.armies.province, simB.world.military.armies.province)
    }
}
