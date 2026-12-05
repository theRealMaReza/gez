/// Owner, 5 Dec 2026 (v0.5): suggested trade, and trade the game manages
/// for a player. A ranked list of good routes to open by hand, and a
/// slider: the share of the country's trade capacity the game keeps filled,
/// month by month, swapping losing routes for better ones. A Profit /
/// Shortages switch chooses what it aims for; setting the share to 0 stops
/// it and hands its routes back to the player.
///
/// Computer countries never use this (their share stays 0), so games
/// without players are unchanged.

/// What suggested and managed routes aim for.
public enum TradeAutoMode: Int, Codable, Sendable, CaseIterable {
    /// Most profit after the merchant's cut, transport and tolls.
    case profit = 0
    /// Bring goods your own markets lack (cheaper prices, people better
    /// supplied), as long as the trip does not lose money.
    case shortages = 1

    public var displayName: String {
        switch self {
        case .profit: return "Profit"
        case .shortages: return "Shortages"
        }
    }
}

/// Per-country settings for game-managed trade (saved).
public struct TradeAutomationState: Sendable, Codable, Equatable {
    /// Percent (0–100) of trade capacity the game manages; 0 = off.
    public var percent: [Int] = []
    public var mode: [TradeAutoMode] = []

    public init() {}

    public mutating func resize(countries n: Int) {
        if percent.count < n { percent += Array(repeating: 0, count: n - percent.count) }
        if mode.count < n { mode += Array(repeating: .profit, count: n - mode.count) }
    }

    public func percent(_ c: CountryID) -> Int { c.index < percent.count ? percent[c.index] : 0 }
    public func mode(_ c: CountryID) -> TradeAutoMode { c.index < mode.count ? mode[c.index] : .profit }
}

/// One route the advisor recommends.
public struct TradeSuggestion: Sendable, Equatable {
    public var good: GoodID
    public var from: MarketID
    public var to: MarketID
    /// Units a year.
    public var volume: Double
    /// Expected ducats a year at today's prices.
    public var profit: Double
    /// Trade capacity the route would use.
    public var capacity: Double
    public var path: [MarketID]
    /// Shortages mode: units a year the destination lacks (0 otherwise).
    public var shortage: Double
    /// Ranking value (higher is better).
    public var score: Double
}

public enum TradeAdvisor {
    /// New managed routes opened per country per month, at most.
    public static let maxNewManagedPerMonth = 3
    /// A managed route that loses money this many months running is dropped.
    public static let managedLosingMonths = 2

    /// Markets a country trades from: its capital's market, then the markets
    /// whose market town it owns (by index), at most six.
    public static func homeMarkets(_ w: World, _ c: CountryID) -> [MarketID] {
        var out: [MarketID] = []
        if let cap = w.countries.capital[c.index], let m = w.market(of: cap), w.canTrade(c, in: m) { out.append(m) }
        for m in w.economy.markets.ids where w.marketOwner(m) == c && !out.contains(m) && w.canTrade(c, in: m) {
            out.append(m)
            if out.count >= 6 { break }
        }
        return out
    }

    /// The best routes `c` could open now, best first, skipping routes it
    /// already runs and roads that are full. `maxCapacity` caps each route's
    /// capacity use (default: the country's free capacity).
    public static func suggestions(_ w: World, for c: CountryID, mode: TradeAutoMode,
                                   maxCapacity: Double? = nil, limit: Int = 8) -> [TradeSuggestion] {
        let eco = w.economy
        let G = eco.goods.count
        let mc = eco.markets.count
        let free = maxCapacity ?? (w.tradeCapacity(c) - w.tradeCapacityUsed(c))
        guard free >= 1, limit > 0 else { return [] }

        var running = Set<Int>()
        func key(_ g: GoodID, _ a: MarketID, _ b: MarketID) -> Int { (g.index * mc + a.index) * mc + b.index }
        for r in eco.routes where r.owner == c { running.insert(key(r.good, r.from, r.to)) }

        // Room left on each road (same test the computer uses).
        let linkCap = TradeSystem.linkCapacities(w)
        var load = Array(repeating: 0.0, count: eco.marketLinks.count)
        func links(_ path: [MarketID]) -> [Int] {
            guard path.count > 1 else { return [] }
            return (1..<path.count).map { eco.linkLookup[path[$0 - 1].index * mc + path[$0].index] }.filter { $0 >= 0 }
        }
        for r in eco.routes where !r.paused {
            for l in links(r.path) { load[l] += r.volume * eco.goods.basePrice[r.good.index] }
        }
        func hasRoom(_ path: [MarketID], _ value: Double) -> Bool {
            links(path).allSatisfy { load[$0] + value <= linkCap[$0] }
        }

        let maxSteps = min(w.tradeRangeSteps(c), 10)
        let price = eco.markets.price, supply = eco.markets.supply, demand = eco.markets.demand
        // Best suggestion per (good, destination), so one shortage is not listed ten times.
        var best: [Int: TradeSuggestion] = [:]
        func consider(_ s: TradeSuggestion) {
            let k = s.good.index * mc + s.to.index
            if let old = best[k], old.score >= s.score { return }
            best[k] = s
        }
        func fitVolume(_ wanted: Double, good g: GoodID, steps: Int) -> Double? {
            for v in TradeSystem.volumes.reversed() where v <= max(wanted, TradeSystem.volumes[0]) {
                if TradeModel.capacityUse(volume: v, basePrice: eco.goods.basePrice[g.index], steps: steps) <= free { return v }
            }
            return nil
        }

        for home in homeMarkets(w, c) {
            let tree = w.tradeTree(for: c, from: home)
            func pathTo(_ src: MarketID) -> [MarketID]? {
                guard src != home, tree[src.index] >= 0, w.canTrade(c, in: src) else { return nil }
                var p = [src.index]
                while p.last! != home.index && p.count <= maxSteps + 1 { p.append(tree[p.last!]) }
                return p.last! == home.index ? p.map(MarketID.init) : nil
            }
            var paths: [(MarketID, [MarketID])] = []
            for m in eco.markets.ids { if let p = pathTo(m), p.count - 1 <= maxSteps { paths.append((m, p)) } }

            for g in eco.goods.ids {
                let h = home.index * G + g.index
                let shortYearly = max(0, demand[h] - supply[h]) * 12
                if mode == .shortages && demand[h] <= supply[h] * 1.05 { continue }
                // Imports into the home market.
                for (src, p) in paths {
                    let s = src.index * G + g.index
                    guard price[s] < price[h] else { continue }
                    if mode == .shortages && supply[s] <= demand[s] * 1.05 { continue }
                    let wanted = mode == .shortages ? min(100, max(10, shortYearly * 0.5)) : 25
                    guard let v = fitVolume(wanted, good: g, steps: p.count - 1),
                          !running.contains(key(g, src, home)),
                          let est = w.routeEstimate(owner: c, good: g, from: src, to: home, volume: v, knownPath: p),
                          est.capacity <= free, hasRoom(p, v * eco.goods.basePrice[g.index]) else { continue }
                    if mode == .profit && est.profit <= 0 { continue }
                    if mode == .shortages && est.profit < 0 { continue }
                    let score = mode == .profit
                        ? est.profit / max(est.capacity, 1)
                        : min(v, shortYearly) * price[h] + est.profit * 0.1
                    consider(TradeSuggestion(good: g, from: src, to: home, volume: v, profit: est.profit,
                                             capacity: est.capacity, path: p,
                                             shortage: mode == .shortages ? shortYearly : 0, score: score))
                }
                // Exports from the home market (profit only).
                guard mode == .profit else { continue }
                for (dst, back) in paths {
                    let d = dst.index * G + g.index
                    guard price[h] < price[d] else { continue }
                    let p = Array(back.reversed())
                    guard let v = fitVolume(25, good: g, steps: p.count - 1),
                          !running.contains(key(g, home, dst)),
                          let est = w.routeEstimate(owner: c, good: g, from: home, to: dst, volume: v, knownPath: p),
                          est.capacity <= free, est.profit > 0,
                          hasRoom(p, v * eco.goods.basePrice[g.index]) else { continue }
                    consider(TradeSuggestion(good: g, from: home, to: dst, volume: v, profit: est.profit,
                                             capacity: est.capacity, path: p, shortage: 0,
                                             score: est.profit / max(est.capacity, 1)))
                }
            }
        }
        let sorted = best.values.sorted {
            if $0.score != $1.score { return $0.score > $1.score }
            if $0.good != $1.good { return $0.good.index < $1.good.index }
            if $0.from != $1.from { return $0.from.index < $1.from.index }
            return $0.to.index < $1.to.index
        }
        return Array(sorted.prefix(limit))
    }

    /// Capacity used by the routes the game manages for `c`.
    public static func managedCapacityUsed(_ w: World, _ c: CountryID) -> Double {
        w.economy.routes.filter { $0.owner == c && $0.managed }.reduce(0) {
            $0 + TradeModel.capacityUse(volume: $1.volume, basePrice: w.economy.goods.basePrice[$1.good.index],
                                        steps: max(1, $1.path.count - 1))
        }
    }

    /// Sets how much of `c`'s capacity the game manages and what it aims
    /// for. 0 stops it: its routes stay open and become the player's own.
    public static func setAutomation(_ w: inout World, _ c: CountryID, percent: Int, mode: TradeAutoMode) {
        w.tradeAuto.resize(countries: w.countries.count)
        let pct = max(0, min(100, percent))
        w.tradeAuto.percent[c.index] = pct
        w.tradeAuto.mode[c.index] = mode
        if pct == 0 {
            for k in w.economy.routes.indices where w.economy.routes[k].owner == c {
                w.economy.routes[k].managed = false
            }
        }
    }

    /// Monthly: for every country with a managed share, drop managed routes
    /// that stopped paying, trim them if the share was lowered, and open the
    /// best suggestions until the share is filled.
    public static func runMonthly(_ w: inout World) {
        let n = min(w.tradeAuto.percent.count, w.countries.count)
        for i in 0..<n where w.tradeAuto.percent[i] > 0 {
            let c = CountryID(i)
            let mode = w.tradeAuto.mode(c)
            w.economy.routes.removeAll {
                $0.owner == c && $0.managed && ($0.paused || $0.monthsLosing >= managedLosingMonths)
            }
            let cap = w.tradeCapacity(c)
            let budget = cap * Double(w.tradeAuto.percent[i]) / 100.0
            var used = managedCapacityUsed(w, c)
            // Share lowered: drop the least profitable managed routes.
            while used > budget + 0.001 {
                guard let worst = w.economy.routes.indices
                    .filter({ w.economy.routes[$0].owner == c && w.economy.routes[$0].managed })
                    .min(by: { w.economy.routes[$0].profit < w.economy.routes[$1].profit }) else { break }
                w.economy.routes.remove(at: worst)
                used = managedCapacityUsed(w, c)
            }
            for _ in 0..<maxNewManagedPerMonth {
                let room = min(budget - used, w.tradeCapacity(c) - w.tradeCapacityUsed(c))
                guard room >= 1,
                      let s = suggestions(w, for: c, mode: mode, maxCapacity: room, limit: 1).first else { break }
                guard TradeSystem.create(&w, owner: c, good: s.good, from: s.from, to: s.to, volume: s.volume) == nil else { break }
                w.economy.routes[w.economy.routes.count - 1].managed = true
                used = managedCapacityUsed(w, c)
            }
        }
    }
}
