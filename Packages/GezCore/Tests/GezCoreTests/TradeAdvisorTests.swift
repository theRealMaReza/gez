import XCTest
@testable import GezCore

/// Owner, 5 Dec 2026: suggested trade, a slider for how much of your trade
/// capacity the game runs, a Profit / Shortages switch, and a Stop button.
final class TradeAdvisorTests: XCTestCase {

    func testProfitSuggestionsAreProfitableNewAndRanked() throws {
        var w = Scenario1453.makeWorld()
        let ven = try XCTUnwrap(w.countries.id(forTag: "VEN"))
        // Venice starts with all its capacity in use: keep one route (so the
        // "already running" check is tested) and free the rest.
        let keep = try XCTUnwrap(w.economy.routes.firstIndex { $0.owner == ven })
        let kept = w.economy.routes[keep]
        w.economy.routes.removeAll { $0.owner == ven && $0 != kept }
        let free = w.tradeCapacity(ven) - w.tradeCapacityUsed(ven)
        let sugs = TradeAdvisor.suggestions(w, for: ven, mode: .profit, limit: 8)
        XCTAssertFalse(sugs.isEmpty, "Venice should have something worth trading")
        XCTAssertLessThanOrEqual(sugs.count, 8)
        let running = Set(w.economy.routes.filter { $0.owner == ven }.map { "\($0.good.index)-\($0.from.index)-\($0.to.index)" })
        for (k, s) in sugs.enumerated() {
            XCTAssertGreaterThan(s.profit, 0)
            XCTAssertLessThanOrEqual(s.capacity, free + 1e-9)
            XCTAssertFalse(running.contains("\(s.good.index)-\(s.from.index)-\(s.to.index)"))
            XCTAssertGreaterThanOrEqual(s.path.count, 2)
            XCTAssertEqual(s.path.first, s.from)
            XCTAssertEqual(s.path.last, s.to)
            if k > 0 { XCTAssertGreaterThanOrEqual(sugs[k - 1].score, s.score) }
        }
    }

    func testShortageSuggestionsFeedOwnMarketsWithoutLoss() throws {
        var w = Scenario1453.makeWorld()
        let ven = try XCTUnwrap(w.countries.id(forTag: "VEN"))
        w.economy.routes.removeAll { $0.owner == ven }
        let homes = Set(TradeAdvisor.homeMarkets(w, ven))
        for s in TradeAdvisor.suggestions(w, for: ven, mode: .shortages, limit: 8) {
            XCTAssertTrue(homes.contains(s.to))
            XCTAssertGreaterThanOrEqual(s.profit, 0)
            XCTAssertGreaterThan(s.shortage, 0)
        }
    }

    func testManagedShareStaysWithinBudgetAndStopHandsRoutesBack() throws {
        let sim = Simulation(world: Scenario1453.makeWorld(), startDate: Scenario1453.startDate, seed: 1453)
        let ven = try XCTUnwrap(sim.world.countries.id(forTag: "VEN"))
        sim.world.humanCountries = [ven]
        // Free some room: drop Venice's starting routes.
        sim.world.economy.routes.removeAll { $0.owner == ven }
        TradeAdvisor.setAutomation(&sim.world, ven, percent: 50, mode: .profit)
        XCTAssertEqual(sim.world.tradeAuto.percent(ven), 50)
        for _ in 0..<4 {
            TradeAdvisor.runMonthly(&sim.world)
            let budget = sim.world.tradeCapacity(ven) * 0.5
            XCTAssertLessThanOrEqual(TradeAdvisor.managedCapacityUsed(sim.world, ven), budget + 1e-6)
        }
        let managed = sim.world.economy.routes.filter { $0.owner == ven && $0.managed }
        XCTAssertFalse(managed.isEmpty, "The game opened routes for Venice")

        // Lowering the share trims the managed routes.
        TradeAdvisor.setAutomation(&sim.world, ven, percent: 10, mode: .profit)
        TradeAdvisor.runMonthly(&sim.world)
        XCTAssertLessThanOrEqual(TradeAdvisor.managedCapacityUsed(sim.world, ven), sim.world.tradeCapacity(ven) * 0.1 + 1e-6)

        // Stop: routes stay open, become the player's own.
        let before = sim.world.economy.routes.filter { $0.owner == ven }.count
        TradeAdvisor.setAutomation(&sim.world, ven, percent: 0, mode: .profit)
        XCTAssertEqual(sim.world.economy.routes.filter { $0.owner == ven }.count, before)
        XCTAssertFalse(sim.world.economy.routes.contains { $0.owner == ven && $0.managed })
        let afterStop = sim.world.economy.routes
        TradeAdvisor.runMonthly(&sim.world)
        XCTAssertEqual(sim.world.economy.routes, afterStop, "Nothing happens once stopped")
    }

    /// With all capacity in use there is nothing to suggest (the window says so).
    func testNoSuggestionsWithoutFreeCapacity() throws {
        let w = Scenario1453.makeWorld()
        let ven = try XCTUnwrap(w.countries.id(forTag: "VEN"))
        if w.tradeCapacity(ven) - w.tradeCapacityUsed(ven) < 1 {
            XCTAssertTrue(TradeAdvisor.suggestions(w, for: ven, mode: .profit).isEmpty)
        }
    }

    func testComputerCountriesUnaffected() {
        var w = Scenario1453.makeWorld()
        let before = w.economy.routes
        TradeAdvisor.runMonthly(&w)
        XCTAssertEqual(w.economy.routes, before)
        XCTAssertFalse(w.economy.routes.contains { $0.managed })
    }

    func testSettingsAndManagedRoutesSaved() throws {
        let sim = Simulation(world: Scenario1453.makeWorld(), startDate: Scenario1453.startDate, seed: 1453)
        let ven = try XCTUnwrap(sim.world.countries.id(forTag: "VEN"))
        sim.world.humanCountries = [ven]
        TradeAdvisor.setAutomation(&sim.world, ven, percent: 30, mode: .shortages)
        if let k = sim.world.economy.routes.firstIndex(where: { $0.owner == ven }) {
            sim.world.economy.routes[k].managed = true
        }
        let data = try JSONEncoder().encode(SaveSnapshot(capturing: sim))
        let restored = try JSONDecoder().decode(SaveSnapshot.self, from: data).restore()
        XCTAssertEqual(restored.world.tradeAuto.percent(ven), 30)
        XCTAssertEqual(restored.world.tradeAuto.mode(ven), .shortages)
        XCTAssertEqual(restored.world.economy.routes.map(\.managed), sim.world.economy.routes.map(\.managed))
    }

    func testOrderSetsAutomation() throws {
        let s = try GameSession(tag: "VEN", seed: 1453)
        let ven = try XCTUnwrap(s.playerCountry)
        XCTAssertTrue(s.perform(.setTradeAutomation(percent: 40, mode: 1)).ok)
        XCTAssertEqual(s.world.tradeAuto.percent(ven), 40)
        XCTAssertEqual(s.world.tradeAuto.mode(ven), .shortages)
        XCTAssertFalse(s.perform(.setTradeAutomation(percent: 140, mode: 0)).ok)
    }
}
