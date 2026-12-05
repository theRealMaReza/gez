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
        "market prices", "buildings", "pops", "events", "human countries",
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
