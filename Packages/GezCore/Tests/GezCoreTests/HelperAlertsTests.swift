import Foundation
import XCTest
@testable import GezCore

/// The alerts the owner picked after the v0.3 play-test (5 Dec 2026): idle
/// helpers, things you can do now, and warnings.
final class HelperAlertsTests: XCTestCase {
    private func kinds(_ s: GameSession) -> Set<GameAlertInfo.Kind> {
        Set(s.activeAlerts().map(\.kind))
    }

    func testPeacefulStartShowsFreeDiplomatButNoWarAlerts() throws {
        let s = try GameSession(tag: "TUR", seed: 1453)
        let tur = try XCTUnwrap(s.playerCountry)
        // The Ottomans start 1453 at war; make them peaceful for this test.
        s.simulation.world.diplomacy.wars.removeAll { $0.attackers.contains(tur) || $0.defenders.contains(tur) }
        let k = kinds(s)
        XCTAssertTrue(k.contains(.diplomatFree), "two diplomats, none sent yet")
        XCTAssertFalse(k.contains(.idleArmy), "armies standing still in peace are not idle")
        XCTAssertFalse(k.contains(.idleFleet))
        XCTAssertFalse(k.contains(.warDeclared))
    }

    func testLowManpower() throws {
        let s = try GameSession(tag: "TUR", seed: 1453)
        let tur = try XCTUnwrap(s.playerCountry)
        s.simulation.world.military.maxManpower[tur.index] = 40_000
        s.simulation.world.military.manpower[tur.index] = 30_000
        XCTAssertFalse(kinds(s).contains(.lowManpower))
        s.simulation.world.military.manpower[tur.index] = 4_000
        let alert = try XCTUnwrap(s.activeAlerts().first { $0.kind == .lowManpower })
        XCTAssertEqual(alert.label, "Low Manpower (10%)")
    }

    func testCanBuildFollowsMoneyAndBuildingWork() throws {
        let s = try GameSession(tag: "TUR", seed: 1453)
        let tur = try XCTUnwrap(s.playerCountry)
        s.simulation.world.economy.buildings.constructions.removeAll()
        s.simulation.world.countries.treasury[tur.index] = 100_000
        let alert = try XCTUnwrap(s.activeAlerts().first { $0.kind == .canBuild })
        let p = try XCTUnwrap(alert.province)
        XCTAssertEqual(s.world.provinces.owner[p.index], tur, "points at one of our provinces")
        // The cache notices the money going.
        s.simulation.world.countries.treasury[tur.index] = 0
        XCTAssertFalse(kinds(s).contains(.canBuild))
    }

    func testStarvingArmy() throws {
        let s = try GameSession(tag: "TUR", seed: 1453)
        let tur = try XCTUnwrap(s.playerCountry)
        let armies = s.world.military.armies(of: tur)
        XCTAssertGreaterThanOrEqual(armies.count, 1)
        let first = Int(armies[0].rawValue)
        let here = s.world.military.armies.province[first]
        // Every army in one province, then make that province feed almost no one.
        for a in armies { s.simulation.world.military.armies.province[Int(a.rawValue)] = here }
        let men = armies.reduce(0) { $0 + s.world.military.armies.totalMen(of: $1) }
        if ArmySystem.supplyLimit(s.world, in: here) >= men {
            s.simulation.world.provinces.development[here.index] = 1
            s.simulation.world.provinces.population[here.index] = 100
        }
        try XCTSkipIf(ArmySystem.supplyLimit(s.world, in: here) >= men, "this province still feeds every army")
        let alert = try XCTUnwrap(s.activeAlerts().first { $0.kind == .armyStarving })
        XCTAssertEqual(alert.province, here)
    }

    func testClaimRunningOut() throws {
        let s = try GameSession(tag: "TUR", seed: 1453)
        let tur = try XCTUnwrap(s.playerCountry)
        let foreign = try XCTUnwrap((0..<s.world.provinces.count).first {
            s.world.provinces.owner[$0] != nil && s.world.provinces.owner[$0] != tur
        })
        let soon = s.date.adding(days: 100)
        s.simulation.world.provinces.addFabricatedClaim(by: tur, on: ProvinceID(foreign), expires: soon)
        let alert = try XCTUnwrap(s.activeAlerts().first { $0.kind == .claimExpiring })
        XCTAssertEqual(alert.province, ProvinceID(foreign))
    }

    func testWarBringsIdleArmiesAndDeclaredWarAlerts() throws {
        let s = try GameSession(tag: "TUR", seed: 1453)
        let tur = try XCTUnwrap(s.playerCountry)
        s.simulation.world.diplomacy.wars.removeAll { $0.attackers.contains(tur) || $0.defenders.contains(tur) }
        let candar = try XCTUnwrap(s.world.countries.id(forTag: "CND"))
        s.improveRelations(with: candar)
        let cb = try XCTUnwrap(s.world.diplomacy.availableCasusBelli(attacker: tur, defender: candar, in: s.world).first)
        let war = try s.declareWar(on: candar, cb: cb).get()
        XCTAssertTrue(kinds(s).contains(.idleArmy), "at war, armies standing still are idle")
        XCTAssertFalse(kinds(s).contains(.warDeclared), "we declared this war ourselves")
        // The same war the other way round: declared on us, today.
        let i = try XCTUnwrap(s.world.diplomacy.wars.firstIndex { $0.id == war.id })
        let w = s.world.diplomacy.wars[i]
        s.simulation.world.diplomacy.wars[i].attackers = w.defenders
        s.simulation.world.diplomacy.wars[i].defenders = w.attackers
        let alert = try XCTUnwrap(s.activeAlerts().first { $0.kind == .warDeclared })
        XCTAssertEqual(alert.warID, war.id)
    }
}
