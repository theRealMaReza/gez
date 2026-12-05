import XCTest
import Foundation
@testable import GezCore

/// Why trade profits shrink (owner, 5 Dec 2026: "over time your profits
/// dwindle down to basically +0.5 a month"). Plays GEZ_TRADE_YEARS years
/// with Venice run like a player: its three best routes opened at the start
/// and never touched, while the computer runs everyone else. Prints TRADE
/// lines a year: Venice's routes, the price gaps they live on, how crowded
/// their links are, and world totals. Runs only when GEZ_TRADE=1 (the
/// "trade" CI job, by hand).
final class TradeReportTests: XCTestCase {
    func testTradeOverTime() throws {
        let env = ProcessInfo.processInfo.environment
        try XCTSkipUnless(env["GEZ_TRADE"] == "1", "trade report: runs in the trade job only")
        let years = Int(env["GEZ_TRADE_YEARS"] ?? "30") ?? 30
        var world = Scenario1453.makeWorld()
        let tag = env["GEZ_TRADE_TAG"] ?? "VEN"
        let me = try XCTUnwrap(world.countries.id(forTag: tag))
        world.humanCountries = [me]
        let home = try XCTUnwrap(world.countries.capital[me.index].flatMap { world.market(of: $0) })
        let eco = world.economy
        let G = eco.goods.count

        // The player's first move: the three best routes into the home market.
        var picks: [(Double, GoodID, MarketID)] = []
        for g in eco.goods.ids {
            for src in eco.markets.ids where src != home {
                if let est = world.routeEstimate(owner: me, good: g, from: src, to: home, volume: 25),
                   est.profit > 0, est.path.count - 1 <= world.tradeRangeSteps(me) {
                    picks.append((est.profit, g, src))
                }
            }
        }
        picks.sort { $0.0 > $1.0 }
        var opened = 0
        for p in picks where opened < 3 {
            if TradeSystem.create(&world, owner: me, good: p.1, from: p.2, to: home, volume: 25) == nil {
                print("TRADE open \(eco.goods.name[p.1.index]) \(eco.markets.name[p.2.index]) -> \(eco.markets.name[home.index]) estimated \(String(format: "%.1f", p.0)) a year")
                opened += 1
            }
        }

        let sim = Simulation(world: world, startDate: Scenario1453.startDate, seed: 7)
        func report() {
            let w = sim.world
            let mk = w.economy.markets
            let routes = w.economy.routes
            // Crowding: share of each route's volume that fits through its busiest link.
            let cap = TradeSystem.linkCapacities(w)
            var load = Array(repeating: 0.0, count: w.economy.marketLinks.count)
            let mc = mk.count
            func links(_ r: TradeRoute) -> [Int] {
                guard r.path.count > 1 else { return [] }
                return (1..<r.path.count).map { w.economy.linkLookup[r.path[$0 - 1].index * mc + r.path[$0].index] }.filter { $0 >= 0 }
            }
            for r in routes { for l in links(r) { load[l] += r.volume * w.economy.goods.basePrice[r.good.index] } }
            func fits(_ r: TradeRoute) -> Double {
                links(r).reduce(1.0) { load[$1] > cap[$1] ? min($0, cap[$1] / load[$1]) : $0 }
            }
            let crowded = load.indices.filter { load[$0] > cap[$0] }.count
            let mine = routes.filter { $0.owner == me }
            print("TRADE year=\(sim.date.year) worldRoutes=\(routes.count) crowdedLinks=\(crowded)/\(load.count) "
                + "income \(tag)=\(String(format: "%.2f", w.countries.lastTrade[me.index]))/mo tolls=\(String(format: "%.2f", w.countries.lastTolls[me.index]))/mo "
                + ["TUR", "CAS", "GEN", "ENG"].compactMap { t in w.countries.id(forTag: t).map { "\(t)=\(String(format: "%.2f", w.countries.lastTrade[$0.index]))" } }.joined(separator: " "))
            for r in mine {
                let buy = mk.price[r.from.index * G + r.good.index], sell = mk.price[r.to.index * G + r.good.index]
                let competitors = routes.filter { $0.good == r.good && $0.to == r.to && $0.owner != me }.count
                print("TRADE   \(w.economy.goods.name[r.good.index]) \(mk.name[r.from.index])->\(mk.name[r.to.index]): "
                    + "buy \(String(format: "%.2f", buy)) sell \(String(format: "%.2f", sell)) gap \(String(format: "%.0f", (sell / max(buy, 0.001) - 1) * 100))% "
                    + "moved \(String(format: "%.2f", r.moved))/mo fits \(String(format: "%.0f", fits(r) * 100))% "
                    + "profit \(String(format: "%.2f", r.profit))/mo rivals on same good+market=\(competitors)")
            }
            // How far apart prices are across markets, on average over goods.
            var spread = 0.0
            for g in 0..<G {
                var lo = Double.infinity, hi = 0.0
                for m in 0..<mc { let p = mk.price[m * G + g]; lo = min(lo, p); hi = max(hi, p) }
                spread += lo > 0 ? hi / lo : 0
            }
            print("TRADE   average highest/lowest price across markets: \(String(format: "%.2f", spread / Double(G)))")
        }
        report()
        for _ in 0..<years {
            sim.advance(days: 365)
            report()
        }
    }
}
