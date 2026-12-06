/// Fog of war (owner, 5 Dec 2026, v0.5). What a human player can see:
/// their own provinces and those next to them, what their allies, subjects
/// and overlord see the same way, and the land and sea around their own
/// (and those friends') armies and fleets. Everything else is in fog:
/// armies and fleets there are hidden and province details unknown.
///
/// Display only: the simulation and the computer players never use it, so
/// it cannot change a game's outcome or break multiplayer lockstep.
public enum FogOfWar {

    public struct Visibility: Sendable, Equatable {
        /// One per province: true where the viewer can see.
        public var provinces: [Bool]
        /// One per sea zone: true where the viewer can see.
        public var seas: [Bool]

        public func canSee(_ p: ProvinceID) -> Bool {
            p.index >= 0 && p.index < provinces.count && provinces[p.index]
        }
        public func canSee(sea z: SeaZoneID) -> Bool {
            z.index >= 0 && z.index < seas.count && seas[z.index]
        }
    }

    /// The countries whose sight the viewer shares: itself, its allies, its
    /// subjects and its overlord.
    public static func sharers(of viewer: CountryID, in w: World) -> Set<CountryID> {
        var out: Set<CountryID> = [viewer]
        for c in w.countries.ids where c != viewer && w.diplomacy.areAllies(viewer, c) {
            out.insert(c)
        }
        for s in w.countries.subjects(of: viewer) { out.insert(s) }
        if viewer.index < w.countries.overlord.count, let o = w.countries.overlord[viewer.index] {
            out.insert(o)
        }
        return out
    }

    /// Everything `viewer` can see now. With fog turned off, everything.
    public static func visibility(for viewer: CountryID, in w: World) -> Visibility {
        let pCount = w.provinces.count
        let sCount = w.seaZones.count
        guard w.fogOfWar else {
            return Visibility(provinces: Array(repeating: true, count: pCount), seas: Array(repeating: true, count: sCount))
        }
        var prov = Array(repeating: false, count: pCount)
        var sea = Array(repeating: false, count: sCount)
        let friends = sharers(of: viewer, in: w)
        // Phase 24: foreign countries infiltrated with >= 50 spy network reveal their land and forces to viewer only.
        let spied = SpySystem.infiltratedTargets(for: viewer, in: w)

        // Seas touching each province (a small reverse index of the coasts).
        var seasOf = Array(repeating: [Int](), count: pCount)
        for z in 0..<sCount {
            for p in w.seaZones.coast[z] where p.index < pCount { seasOf[p.index].append(z) }
        }

        func seeAround(_ p: Int) {
            guard p >= 0 && p < pCount else { return }
            prov[p] = true
            for n in w.provinces.neighbors[p] where n.index < pCount { prov[n.index] = true }
            for z in seasOf[p] { sea[z] = true }
        }
        func seeSea(_ z: Int) {
            guard z >= 0 && z < sCount else { return }
            sea[z] = true
            for n in w.seaZones.neighbors[z] where n.index < sCount { sea[n.index] = true }
            for p in w.seaZones.coast[z] where p.index < pCount { prov[p.index] = true }
        }

        // Own and friends' land, and everything next to it; spied-on countries' own provinces.
        for p in 0..<pCount {
            if let o = w.provinces.owner[p] {
                if friends.contains(o) {
                    seeAround(p)
                } else if spied.contains(o) {
                    prov[p] = true
                }
            }
        }
        // Around own and friends' armies; also spot armies belonging to spied-on countries.
        let armies = w.military.armies
        for a in 0..<armies.owner.count where a < armies.alive.count && armies.alive[a] {
            let owner = armies.owner[a]
            if friends.contains(owner) {
                seeAround(armies.province[a].index)
            } else if spied.contains(owner) {
                let pi = armies.province[a].index
                if pi >= 0 && pi < pCount { prov[pi] = true }
            }
        }
        // Around own and friends' fleets; also spot fleets belonging to spied-on countries.
        let fleets = w.navy.fleets
        for f in 0..<fleets.owner.count where f < fleets.alive.count && fleets.alive[f] {
            let owner = fleets.owner[f]
            if friends.contains(owner) {
                switch fleets.location[f] {
                case .port(let p): seeAround(p.index)
                case .sea(let z): seeSea(z.index)
                }
            } else if spied.contains(owner) {
                switch fleets.location[f] {
                case .port(let p): if p.index >= 0 && p.index < pCount { prov[p.index] = true }
                case .sea(let z): if z.index >= 0 && z.index < sCount { sea[z.index] = true }
                }
            }
        }
        return Visibility(provinces: prov, seas: sea)
    }
}
