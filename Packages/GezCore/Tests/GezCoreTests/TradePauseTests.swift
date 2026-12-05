import Foundation
import XCTest
@testable import GezCore

/// Trade fixes after the owner's v0.3 play-test (5 Dec 2026): merchants keep
/// a share of what they sell, a player's losing route pauses itself and
/// resumes when it pays, and old saves still load.
final class TradePauseTests: XCTestCase {
    private func setup() throws -> (World, CountryID, Int, Int) {
        var world = Scenario1453.makeWorld()
        let ven = try XCTUnwrap(world.countries.id(forTag: "VEN"))
        world.humanCountries = [ven]
        let home = try XCTUnwrap(world.countries.capital[ven.index].flatMap { world.market(of: $0) })
        let src = try XCTUnwrap(world.economy.markets.ids.first { m in
            m != home && world.tradePath(for: ven, from: m, to: home) != nil
        })
        let good = GoodID(0)
        world.economy.routes.removeAll()
        XCTAssertNil(TradeSystem.create(&world, owner: ven, good: good, from: src, to: home, volume: 25,
                                        ignoreCapacity: true, ignoreRange: true))
        let G = world.economy.goods.count
        return (world, ven, src.index * G + good.index, home.index * G + good.index)
    }

    func testMerchantShareIsInTheEstimate() throws {
        var (world, ven, s, d) = try setup()
        let r = world.economy.routes[0]
        world.economy.markets.price[s] = 10
        world.economy.markets.price[d] = 10
        let est = try XCTUnwrap(world.routeEstimate(owner: ven, good: r.good, from: r.from, to: r.to,
                                                    volume: 25, knownPath: r.path))
        // Same price at both ends: the 10% share pays for a short trip.
        let steps = r.path.count - 1
        if steps <= 2 { XCTAssertGreaterThan(est.profit, 0) }
        XCTAssertEqual(est.profit, 25 * (10 * 1.10 - 10 * (1 + costShare(world, r, ven))), accuracy: 1e-6)
    }

    private func costShare(_ w: World, _ r: TradeRoute, _ owner: CountryID) -> Double {
        var c = 0.0
        for k in 1..<r.path.count {
            c += w.isSeaStep(r.path[k - 1], r.path[k]) ? TradeModel.seaTransport : TradeModel.landTransport
            if k < r.path.count - 1, let o = w.marketOwner(r.path[k]), o != owner { c += w.countries.tollPolicy[o.index].rate }
        }
        return c
    }

    func testLosingPlayerRoutePausesThenResumes() throws {
        var (world, _, s, d) = try setup()
        let n = world.economy.goods.count * world.economy.markets.count
        let sold = Array(repeating: 1.0, count: n)
        // Buy dear, sell cheap: three losing months pause the route.
        world.economy.markets.price[s] = 50
        world.economy.markets.price[d] = 1
        for _ in 0..<TradeModel.losingMonthsBeforePause {
            _ = TradeSystem.settle(&world, delivered: [2], sold: sold)
        }
        XCTAssertTrue(world.economy.routes[0].paused)
        // While paused it moves nothing and costs nothing.
        var avail = Array(repeating: 1.0, count: n), S = Array(repeating: 0.0, count: n), D = S
        avail[s] = 1
        let delivered = TradeSystem.move(world, avail: avail, S: &S, D: &D)
        XCTAssertEqual(delivered.first ?? 0, 0)
        let (profit, _) = TradeSystem.settle(&world, delivered: [0], sold: sold)
        XCTAssertEqual(profit.reduce(0, +), 0)
        XCTAssertTrue(world.economy.routes[0].paused, "still losing at these prices")
        // Prices turn, but nobody buys there: it stays paused.
        world.economy.markets.price[s] = 1
        world.economy.markets.price[d] = 50
        var noBuyers = sold
        noBuyers[d] = 0
        _ = TradeSystem.settle(&world, delivered: [0], sold: noBuyers)
        XCTAssertTrue(world.economy.routes[0].paused, "a good that does not sell is no reason to restart")
        // Prices turn and the goods sell: it resumes by itself.
        _ = TradeSystem.settle(&world, delivered: [0], sold: sold)
        XCTAssertFalse(world.economy.routes[0].paused)
    }

    func testComputerRoutesNeverPause() throws {
        var (world, _, s, d) = try setup()
        world.humanCountries = []
        let sold = Array(repeating: 1.0, count: world.economy.goods.count * world.economy.markets.count)
        world.economy.markets.price[s] = 50
        world.economy.markets.price[d] = 1
        for _ in 0..<TradeModel.losingMonthsBeforePause {
            _ = TradeSystem.settle(&world, delivered: [2], sold: sold)
        }
        XCTAssertFalse(world.economy.routes[0].paused, "the computer cancels losing routes instead")
    }

    func testOldSavedRouteLoadsUnpaused() throws {
        let (world, _, _, _) = try setup()
        let data = try JSONEncoder().encode(world.economy.routes[0])
        var dict = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertNotNil(dict["paused"])
        dict.removeValue(forKey: "paused")
        let old = try JSONSerialization.data(withJSONObject: dict)
        let r = try JSONDecoder().decode(TradeRoute.self, from: old)
        XCTAssertFalse(r.paused)
        XCTAssertEqual(r, world.economy.routes[0])
    }
}
