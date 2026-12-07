/// Phase 19: a short fingerprint of the world, in named parts, so two
/// computers can check they still agree. Each part is an FNV-1a hash of the
/// exact bits of one group of numbers, in a fixed order (sets are sorted),
/// so it is the same on Mac, Windows and Linux. When two fingerprints
/// differ, the first differing part names what went wrong.
public struct WorldChecksum: Equatable, Sendable, Codable {
    /// Names of the parts, in order.
    public static let partNames = [
        "random numbers", "date", "province owners", "occupations", "population",
        "garrisons", "province holders", "religion", "treasuries", "manpower",
        "stability", "rulers and heirs", "armies", "regiments", "army routes",
        "fleets", "ships", "wars", "treaties", "opinions", "characters",
        "market prices", "buildings", "pops", "events", "human countries", "intrigue", "spies", "great powers", "ages", "custom nations",
    ]

    public var parts: [UInt64]

    public init(parts: [UInt64]) { self.parts = parts }

    /// One number for the whole world.
    public var combined: UInt64 {
        var h = FNV()
        for p in parts { h.add(p) }
        return h.value
    }

    /// The first part that differs, or nil when they agree.
    public func firstDifference(from other: WorldChecksum) -> String? {
        for i in 0..<min(parts.count, other.parts.count) where parts[i] != other.parts[i] {
            return i < Self.partNames.count ? Self.partNames[i] : "part \(i)"
        }
        return parts.count == other.parts.count ? nil : "part count"
    }

    // swiftlint:disable:next function_body_length
    public init(_ sim: Simulation) {
        let w = sim.world
        var out: [UInt64] = []
        func part(_ body: (inout FNV) -> Void) {
            var h = FNV()
            body(&h)
            out.append(h.value)
        }
        func id(_ c: CountryID?) -> UInt64 { c.map { UInt64($0.index) + 1 } ?? 0 }
        func ch(_ c: CharacterID?) -> UInt64 { c.map { UInt64($0.index) + 1 } ?? 0 }

        part { $0.add(sim.random.rawState); $0.add(UInt64(sim.ticksRun)) }
        part { $0.add(UInt64(sim.date.ordinal)) }
        part { h in for o in w.provinces.owner { h.add(id(o)) } }
        part { h in for o in w.provinces.occupiedBy { h.add(id(o)) } }
        part { h in for v in w.provinces.population { h.add(v) } }
        part { h in for v in w.provinces.fortGarrison { h.add(v) } }
        part { h in for v in w.provinces.holder { h.add(ch(v)) } }
        part { h in for r in w.provinces.religion { h.add(r.rawValue) } }
        part { h in for v in w.countries.treasury { h.add(v) } }
        part { h in for v in w.military.manpower { h.add(v) } }
        part { h in for v in w.government.stability { h.add(v) } }
        part { h in
            for v in w.countries.ruler { h.add(ch(v)) }
            for v in w.countries.heir { h.add(ch(v)) }
        }
        let a = w.military.armies
        part { h in
            for i in 0..<a.count {
                h.add(a.alive[i] ? 1 : 0)
                h.add(UInt64(a.owner[i].index))
                h.add(UInt64(a.province[i].index))
            }
        }
        part { h in
            for regs in a.regiments {
                h.add(regs.count)
                for r in regs { h.add(r.men); h.add(r.morale) }
            }
        }
        part { h in
            for path in a.path {
                h.add(path.count)
                for p in path { h.add(p.index) }
            }
        }
        let f = w.navy.fleets
        part { h in
            for i in 0..<f.count {
                h.add(f.alive[i] ? 1 : 0)
                h.add(UInt64(f.owner[i].index))
                switch f.location[i] {
                case .port(let p): h.add(1); h.add(p.index)
                case .sea(let s): h.add(2); h.add(s.index)
                }
            }
        }
        let s = w.navy.ships
        part { h in
            for i in 0..<s.count {
                h.add(s.alive[i] ? 1 : 0)
                h.add(s.hull[i])
                h.add(s.crew[i])
            }
        }
        part { h in
            for war in w.diplomacy.wars {
                h.add(war.id)
                h.add(war.warScore)
                for c in war.attackers { h.add(c.index) }
                h.add(0xFFFF)
                for c in war.defenders { h.add(c.index) }
            }
        }
        part { h in
            for t in w.diplomacy.treaties {
                h.add("\(t.type)")
                h.add(t.first.index)
                h.add(t.second.index)
            }
        }
        part { h in for o in w.diplomacy.opinions { h.add(Int(o)) } }
        part { h in
            let c = w.people.characters
            h.add(c.count)
            for d in c.death { h.add(d.map { UInt64($0.ordinal) + 1 } ?? 0) }
            for sp in c.spouses { h.add(sp.count); for x in sp { h.add(x.index) } }
        }
        part { h in for v in w.economy.markets.price { h.add(v) } }
        part { h in for v in w.economy.buildings.level { h.add(v) } }
        part { h in for v in w.pops.size { h.add(v) } }
        part { h in h.add(w.events.firedTotal) }
        part { h in for c in w.humanCountries.map(\.index).sorted() { h.add(c) } }
        part { h in
            h.add(w.intrigue.rngState)
            h.add(w.intrigue.plots.count)
            for i in 0..<w.intrigue.plots.count {
                h.add(w.intrigue.plots.active[i] ? 1 : 0)
                h.add(w.intrigue.plots.progress[i])
                h.add(w.intrigue.plots.secrecy[i])
            }
            h.add(w.intrigue.secrets.count)
            h.add(w.intrigue.hooks.count)
            h.add(w.intrigue.prisoners.count)
            h.add(w.intrigue.exiles.count)
            h.add(w.intrigue.pendingDiscoveries.count)
        }
        part { h in
            h.add(w.spies.rngState)
            let n = w.spies.networks
            h.add(n.count)
            for i in 0..<n.count {
                h.add(n.owner[i].index)
                h.add(n.target[i].index)
                h.add(n.strength[i])
                h.add(n.building[i] ? 1 : 0)
                h.add(n.suspectedByTarget[i] ? 1 : 0)
            }
            h.add(w.spies.strikes.count)
            h.add(w.spies.espionageCBs.count)
            for i in 0..<w.spies.espionageCBs.count {
                h.add(w.spies.espionageCBs.victim[i].index)
                h.add(w.spies.espionageCBs.offender[i].index)
                h.add(w.spies.espionageCBs.expiry[i].ordinal)
            }
            h.add(w.spies.cooldowns.count)
            h.add(w.spies.unrestEffects.count)
            for i in 0..<w.spies.unrestEffects.count {
                h.add(w.spies.unrestEffects.province[i].index)
                h.add(w.spies.unrestEffects.points[i])
            }
            h.add(w.spies.totalActionsRun)
        }
        part { h in
            for r in w.greatPowers.rank { h.add(r) }
            for g in w.greatPowers.graceMonthsLeft { h.add(g) }
            for s in w.greatPowers.scores { h.add(s) }
        }
        part { h in
            h.add(w.ages.currentAge.rawValue)
            h.add(w.ages.ageStartDate.ordinal)
            for sp in w.ages.splendor { h.add(sp) }
            for m in w.ages.metGoalsMask { h.add(Int(m)) }
            for b in w.ages.unlockedBonusesMask { h.add(Int(b)) }
        }
        part { h in
            h.add(w.customNationWithinBudget ? 1 : 0)
            h.add(w.customNations.count)
            for cn in w.customNations {
                h.add(cn.tag)
                h.add(cn.name)
                h.add(cn.flag.shape.rawValue)
                h.add(cn.flag.pattern.rawValue)
                h.add(cn.flag.charge.rawValue)
            }
        }
        parts = out
    }
}

/// FNV-1a, 64-bit, over exact bit patterns.
struct FNV {
    private(set) var value: UInt64 = 0xcbf2_9ce4_8422_2325

    mutating func add(_ v: UInt64) {
        var x = v
        for _ in 0..<8 {
            value ^= x & 0xFF
            value = value &* 0x0000_0100_0000_01b3
            x >>= 8
        }
    }

    mutating func add(_ v: Int) { add(UInt64(bitPattern: Int64(v))) }
    mutating func add(_ v: Double) { add(v.bitPattern) }

    mutating func add(_ s: String) {
        for b in s.utf8 {
            value ^= UInt64(b)
            value = value &* 0x0000_0100_0000_01b3
        }
        add(UInt64(s.utf8.count))
    }
}

extension WorldChecksum {
    /// For tests and the desync tools, where both worlds are at hand: the
    /// first difference down to the item, e.g. "treasuries: Venice (VEN)
    /// 1203.5 vs 1203.6". nil when the checksums agree.
    public static func describeFirstDifference(_ a: Simulation, _ b: Simulation) -> String? {
        let sa = WorldChecksum(a), sb = WorldChecksum(b)
        guard let part = sa.firstDifference(from: sb) else { return nil }
        let wa = a.world, wb = b.world
        func country(_ i: Int) -> String {
            i < wa.countries.count ? "\(wa.countries.name[i]) (\(wa.countries.tag[i]))" : "country \(i)"
        }
        func province(_ i: Int) -> String {
            i < wa.provinces.count ? "\(wa.provinces.name[i]) (#\(i))" : "province \(i)"
        }
        func first<T: Equatable>(_ x: [T], _ y: [T], _ label: (Int) -> String) -> String? {
            if x.count != y.count { return "\(part): \(x.count) vs \(y.count) entries" }
            guard let i = x.indices.first(where: { x[$0] != y[$0] }) else { return nil }
            return "\(part): \(label(i)) \(x[i]) vs \(y[i])"
        }
        let detail: String?
        switch part {
        case "random numbers": detail = "\(part): \(a.random.rawState) vs \(b.random.rawState) after \(a.ticksRun)/\(b.ticksRun) days"
        case "date": detail = "\(part): \(a.date) vs \(b.date)"
        case "province owners": detail = first(wa.provinces.owner.map { $0?.index ?? -1 }, wb.provinces.owner.map { $0?.index ?? -1 }, province)
        case "occupations": detail = first(wa.provinces.occupiedBy.map { $0?.index ?? -1 }, wb.provinces.occupiedBy.map { $0?.index ?? -1 }, province)
        case "population": detail = first(wa.provinces.population, wb.provinces.population, province)
        case "garrisons": detail = first(wa.provinces.fortGarrison, wb.provinces.fortGarrison, province)
        case "treasuries": detail = first(wa.countries.treasury, wb.countries.treasury, country)
        case "manpower": detail = first(wa.military.manpower, wb.military.manpower, country)
        case "stability": detail = first(wa.government.stability, wb.government.stability, country)
        case "armies":
            detail = first(wa.military.armies.province.map(\.index), wb.military.armies.province.map(\.index)) { "army \($0) in province" }
                ?? first(wa.military.armies.alive, wb.military.armies.alive) { "army \($0) alive" }
        case "regiments": detail = first(wa.military.armies.regiments, wb.military.armies.regiments) { "army \($0)" }
        case "army routes": detail = first(wa.military.armies.path, wb.military.armies.path) { "army \($0) route" }
        case "market prices": detail = first(wa.economy.markets.price, wb.economy.markets.price) { "price slot \($0)" }
        case "pops": detail = first(wa.pops.size, wb.pops.size) { "pop row \($0)" }
        default: detail = nil
        }
        return detail ?? part
    }
}
