import Foundation

/// Tuning constants for Phase 6 & Phase 20.9: real-people manpower, levies,
/// mercenaries, movement speed, province supply limits, attrition, and vassal revolts.
public enum ArmyModel {
    /// Legacy reference share (kept for compatibility; real-people fit shares below govern manpower).
    public static let baseManpowerPopShare = 0.012
    /// Legacy recovery timer constant (unused under real-people manpower; kept for breakdown transition).
    public static let manpowerRecoveryMonths = 120.0
    /// Share of peasant pops fit to serve in standing regiments.
    public static let peasantFitShare = 0.015
    /// Share of noble pops fit to serve as heavy cavalry / officers.
    public static let nobleFitShare = 0.12
    /// Share of burgher pops fit to serve as artillerymen and ship crews.
    public static let burgherFitShare = 0.025
    /// Target fraction of a professional cavalry regiment drawn from nobles (rest from peasants).
    public static let cavalryNobleShare = 0.25
    /// Fraction of battle casualties who are wounded (not dead) on the winning side,
    /// returning to their home province over 3 months.
    public static let woundedShareVictory = 1.0 / 3.0
    /// Fraction of battle casualties who are wounded on a defeated (retreating) side.
    /// Destroyed / stackwiped armies recover 0% wounded.
    public static let woundedShareDefeat = 0.15
    /// Multiplier turning monthly positive population growth rate into cohort recovery
    /// of past war dead (at 0.4%/yr growth, recovers ~8%/yr of capacity; 0% when stagnant).
    public static let cohortRecoveryScale = 20.0
    /// Share of a province's peasant pops that can be mustered as levies.
    public static let baseLevyPopShare = 0.03
    /// Extra levy share from tribal-culture pops.
    public static let tribalLevyBonusShare = 0.02
    /// Minimum men required in a province to muster a levy.
    public static let minLevyMen = 200
    /// Mercenary recruitment cost multiplier over a professional regiment's base cost.
    public static let mercenaryCostMultiplier = 1.75
    /// Mercenary monthly upkeep multiplier over a professional regiment's upkeep.
    public static let mercenaryUpkeepMultiplier = 1.60
    /// Levy monthly field-ration upkeep multiplier over base upkeep.
    public static let levyUpkeepMultiplier = 0.60
    /// Global upkeep scale so 1453 standing armies leave realms with a peacetime budget surplus.
    public static let upkeepScale = 0.55
    /// Months of income in the treasury above which the AI spends freely (Phase 20.5).
    public static let richTreasuryMonths = 24.0
    /// Normal foot march speed in km per day on open plains.
    public static let baseMarchKmPerDay = 30.0
    /// Extra travel time multiplier when crossing a major river border.
    public static let riverCrossingMultiplier = 1.35
    /// Travel time reduction per level of Paved Roads (`road`).
    public static let roadSpeedBonusPerLevel = 0.08
    /// Opinion threshold below which a great vassal may rise in open revolt.
    public static let revoltOpinionBelow = -60
    /// Monthly chance a deeply disloyal vassal raises banners in revolt.
    public static let monthlyRevoltChance = 0.05
}

/// Reasons why recruiting or raising troops in a province is refused.
public enum ArmyRefusal: Error, Equatable, Sendable {
    case notOwner
    case unitLocked
    case notEnoughManpower
    case cannotAfford
    case mercenaryCapReached
    case leviesAlreadyRaised
    case vassalRefusing
    case tooFewPeople

    public var reason: String {
        switch self {
        case .notOwner:            return "Not your province"
        case .unitLocked:          return "Unit type not available to your realm"
        case .notEnoughManpower:   return "Not enough national manpower"
        case .cannotAfford:        return "Not enough ducats"
        case .mercenaryCapReached: return "Mercenary limit reached"
        case .leviesAlreadyRaised: return "Province levies are already raised"
        case .vassalRefusing:      return "Disloyal vassal refuses to muster levies"
        case .tooFewPeople:        return "Too few people to muster a levy"
        }
    }
}

/// Phase 6 simulation system: manpower, recruitment, levies, mercenaries,
/// daily province-to-province movement, supply & attrition, great vassal
/// revolts, and military AI.
public enum ArmySystem {

    // MARK: - Settle & Manpower

    /// Ensures `world.military.provinceManpower` has one slot per province.
    public static func ensureProvinceManpower(_ world: inout World) {
        if world.military.provinceManpower.count != world.provinces.count {
            world.military.provinceManpower.resize(provinces: world.provinces.count)
        }
    }

    /// Recomputes `maxManpower` (total healthy fit men) and `manpower` (fit men
    /// left to call up = fit men minus those already serving) for every country.
    public static func settle(_ world: inout World, seedPool: Bool = false) {
        let C = world.countries.count
        if world.military.manpower.count != C {
            world.military.resize(countries: C)
        }
        ensureProvinceManpower(&world)
        let serving = servingMenByCountry(world)
        var ownedByCountry = [[ProvinceID]](repeating: [], count: C)
        for p in 0..<world.provinces.count {
            if let owner = world.provinces.owner[p] {
                ownedByCountry[owner.index].append(ProvinceID(p))
            }
        }
        for c in world.countries.ids {
            let comp = manpowerComponents(world, c, owned: ownedByCountry[c.index], serving: serving[c.index])
            world.military.maxManpower[c.index] = comp.maxManpower
            world.military.manpower[c.index] = comp.availableManpower
        }
    }

    /// Recomputes `maxManpower` and `manpower` for a single country.
    public static func refreshManpower(_ world: inout World, _ country: CountryID) {
        let c = country.index
        guard c >= 0 && c < world.countries.count else { return }
        if world.military.manpower.count != world.countries.count {
            world.military.resize(countries: world.countries.count)
        }
        ensureProvinceManpower(&world)
        let comp = manpowerComponents(world, country)
        world.military.maxManpower[c] = comp.maxManpower
        world.military.manpower[c] = comp.availableManpower
    }

    /// Marshal council bonus to fit men capacity (+1.5% per point above 5).
    public static func marshalBonus(_ world: World, _ country: CountryID) -> Double {
        guard let m = world.countries.council[country.index][CouncilSeat.marshal.rawValue],
              world.people.characters.isAlive(m) else { return 0 }
        let skill = world.people.characters.skill(m, .martial)
        return Double(skill - 5) * 0.015
    }

    public struct ServingBreakdown: Sendable, Equatable {
        public var peasants: Int = 0
        public var nobles: Int = 0
        public var burghers: Int = 0
        public var weightedPeasants: Double = 0
        public var weightedNobles: Double = 0
        public var weightedBurghers: Double = 0
        public var total: Int { peasants + nobles + burghers }
    }

    /// Counts living non-rebel, non-mercenary soldiers and naval ship crews
    /// currently serving for each country, along with their home-province
    /// culture-weighted totals so raising/disbanding conserves fit capacity exactly.
    public static func servingMenByCountry(_ world: World) -> [ServingBreakdown] {
        let C = world.countries.count
        var out = Array(repeating: ServingBreakdown(), count: C)
        let standing = CultureStanding(world)
        for i in 0..<world.military.armies.count where world.military.armies.alive[i] && !world.military.armies.isRebel[i] {
            let owner = world.military.armies.owner[i]
            let c = owner.index
            guard c >= 0 && c < C else { continue }
            for reg in world.military.armies.regiments[i] where reg.origin != .mercenary {
                let p = reg.peasantMen
                let n = reg.nobleMen
                let b = reg.burgherMen
                out[c].peasants += p
                out[c].nobles += n
                out[c].burghers += b
                let cf: Double
                if let hp = reg.homeProvince, hp.index >= 0, hp.index < world.provinces.count {
                    cf = CultureSystem.provinceManpowerFactor(world, province: hp, owner: owner, standing: standing)
                } else {
                    cf = 1.0
                }
                out[c].weightedPeasants += Double(p) * cf
                out[c].weightedNobles += Double(n) * cf
                out[c].weightedBurghers += Double(b) * cf
            }
        }
        for sIdx in 0..<world.navy.ships.count where world.navy.ships.alive[sIdx] {
            let fIdx = world.navy.ships.fleet[sIdx].index
            guard fIdx >= 0 && fIdx < world.navy.fleets.count && world.navy.fleets.alive[fIdx] else { continue }
            let owner = world.navy.fleets.owner[fIdx]
            let c = owner.index
            guard c >= 0 && c < C else { continue }
            let crew = world.navy.ships.crew[sIdx]
            out[c].burghers += crew
            let cf: Double
            if let hp = world.navy.ships.originProvince[sIdx], hp.index >= 0, hp.index < world.provinces.count {
                cf = CultureSystem.provinceManpowerFactor(world, province: hp, owner: owner, standing: standing)
            } else {
                cf = 1.0
            }
            out[c].weightedBurghers += Double(crew) * cf
        }
        for job in world.navy.constructions {
            let owner = job.country
            let c = owner.index
            guard c >= 0 && c < C else { continue }
            let crew = world.navy.shipType(job.shipType).maxCrew
            out[c].burghers += crew
            let cf = CultureSystem.provinceManpowerFactor(world, province: job.province, owner: owner, standing: standing)
            out[c].weightedBurghers += Double(crew) * cf
        }
        return out
    }

    public static func servingMen(_ world: World, for country: CountryID) -> ServingBreakdown {
        var b = ServingBreakdown()
        let standing = CultureStanding(world, only: country)
        for aid in world.military.armies(of: country) {
            for reg in world.military.armies.regiments[Int(aid.rawValue)] where reg.origin != .mercenary {
                let p = reg.peasantMen
                let n = reg.nobleMen
                let br = reg.burgherMen
                b.peasants += p
                b.nobles += n
                b.burghers += br
                let cf: Double
                if let hp = reg.homeProvince, hp.index >= 0, hp.index < world.provinces.count {
                    cf = CultureSystem.provinceManpowerFactor(world, province: hp, owner: country, standing: standing)
                } else {
                    cf = 1.0
                }
                b.weightedPeasants += Double(p) * cf
                b.weightedNobles += Double(n) * cf
                b.weightedBurghers += Double(br) * cf
            }
        }
        for sIdx in 0..<world.navy.ships.count where world.navy.ships.alive[sIdx] {
            let fIdx = world.navy.ships.fleet[sIdx].index
            guard fIdx >= 0 && fIdx < world.navy.fleets.count && world.navy.fleets.alive[fIdx],
                  world.navy.fleets.owner[fIdx] == country else { continue }
            let crew = world.navy.ships.crew[sIdx]
            b.burghers += crew
            let cf: Double
            if let hp = world.navy.ships.originProvince[sIdx], hp.index >= 0, hp.index < world.provinces.count {
                cf = CultureSystem.provinceManpowerFactor(world, province: hp, owner: country, standing: standing)
            } else {
                cf = 1.0
            }
            b.weightedBurghers += Double(crew) * cf
        }
        for job in world.navy.constructions where job.country == country {
            let crew = world.navy.shipType(job.shipType).maxCrew
            b.burghers += crew
            let cf = CultureSystem.provinceManpowerFactor(world, province: job.province, owner: country, standing: standing)
            b.weightedBurghers += Double(crew) * cf
        }
        return b
    }

    public struct ProvinceServiceStats: Sendable, Equatable {
        public var servingPeasants: Int = 0
        public var servingNobles: Int = 0
        public var servingBurghers: Int = 0
        public var woundedPeasants: Int = 0
        public var woundedNobles: Int = 0
        public var woundedBurghers: Int = 0
        public var servingTotal: Int { servingPeasants + servingNobles + servingBurghers }
        public var woundedTotal: Int { woundedPeasants + woundedNobles + woundedBurghers }
    }

    /// Returns how many men from `province` are currently serving (in armies or
    /// ships) and how many wounded are recovering at home.
    public static func provinceServiceStats(_ world: World, province: ProvinceID) -> ProvinceServiceStats {
        var s = ProvinceServiceStats()
        for i in 0..<world.military.armies.count where world.military.armies.alive[i] && !world.military.armies.isRebel[i] {
            for reg in world.military.armies.regiments[i] where reg.origin != .mercenary && reg.homeProvince == province {
                s.servingPeasants += reg.peasantMen
                s.servingNobles += reg.nobleMen
                s.servingBurghers += reg.burgherMen
            }
        }
        for sIdx in 0..<world.navy.ships.count where world.navy.ships.alive[sIdx] {
            if world.navy.ships.originProvince[sIdx] == province {
                s.servingBurghers += world.navy.ships.crew[sIdx]
            }
        }
        for job in world.navy.constructions where job.province == province {
            s.servingBurghers += world.navy.shipType(job.shipType).maxCrew
        }
        s.woundedPeasants = Int(world.military.provinceManpower.woundedPeasants(in: province).rounded())
        s.woundedNobles = Int(world.military.provinceManpower.woundedNobles(in: province).rounded())
        s.woundedBurghers = Int(world.military.provinceManpower.woundedBurghers(in: province).rounded())
        return s
    }

    public struct ManpowerComponents: Sendable, Equatable {
        public let popBase: Double
        public let barracksMen: Double
        public let rawBase: Double
        public let govMod: Double
        public let marshalMod: Double
        public let combinedFactor: Double
        public let clampedFactor: Double
        public let unroundedMax: Double
        public let maxManpower: Double
        public let excludedVassalProvinces: Int
        public let fitPeasants: Double
        public let fitNobles: Double
        public let fitBurghers: Double
        public let servingPeasants: Int
        public let servingNobles: Int
        public let servingBurghers: Int
        public let availablePeasants: Double
        public let availableNobles: Double
        public let availableBurghers: Double
        public let woundedTotal: Int
        public let warDeadTotal: Int
        public let availableManpower: Double
    }

    public static func manpowerComponents(
        _ world: World,
        _ country: CountryID,
        owned passedOwned: [ProvinceID]? = nil,
        serving passedServing: ServingBreakdown? = nil
    ) -> ManpowerComponents {
        let owned = passedOwned ?? world.provinces(ownedBy: country)
        let srv = passedServing ?? servingMen(world, for: country)
        guard !owned.isEmpty else {
            return ManpowerComponents(
                popBase: 0, barracksMen: 0, rawBase: 0, govMod: 0, marshalMod: 0,
                combinedFactor: 1, clampedFactor: 1, unroundedMax: 0, maxManpower: 0,
                excludedVassalProvinces: 0,
                fitPeasants: 0, fitNobles: 0, fitBurghers: 0,
                servingPeasants: srv.peasants, servingNobles: srv.nobles, servingBurghers: srv.burghers,
                availablePeasants: 0, availableNobles: 0, availableBurghers: 0,
                woundedTotal: 0, warDeadTotal: 0, availableManpower: 0
            )
        }
        var peasantWeighted = 0.0
        var nobleWeighted = 0.0
        var burgherWeighted = 0.0
        var barracksMen = 0.0
        var excluded = 0
        var warDeadP = 0.0
        var warDeadN = 0.0
        var warDeadB = 0.0
        var woundedP = 0.0
        var woundedN = 0.0
        var woundedB = 0.0
        let T = world.economy.buildings.typeCount
        let standing = CultureStanding(world, only: country)
        let pm = world.military.provinceManpower
        let hasPM = pm.count == world.provinces.count

        for pid in owned {
            // Provinces held by a tax-refusing vassal do not contribute to crown manpower.
            if let h = world.provinces.holder[pid.index], world.people.refusing.contains(h) {
                excluded += 1
                continue
            }
            let cFactor = CultureSystem.provinceManpowerFactor(world, province: pid, owner: country, standing: standing)
            let range = world.pops.range(for: pid)
            if range.isEmpty {
                peasantWeighted += world.provinces.population[pid.index] * cFactor
            } else {
                for i in range {
                    let sz = world.pops.size[i] * cFactor
                    switch world.pops.socialClass[i] {
                    case .peasants: peasantWeighted += sz
                    case .nobles:   nobleWeighted += sz
                    case .burghers: burgherWeighted += sz
                    case .clergy, .slaves: break
                    }
                }
            }
            for t in 0..<T {
                if case .manpower(let x) = world.economy.buildingTypes[t].effect {
                    let lvl = world.economy.buildings.level(pid, BuildingTypeID(t))
                    if lvl > 0 {
                        barracksMen += Double(lvl) * x * 1_000.0
                    }
                }
            }
            if hasPM {
                let p = pid.index
                warDeadP += pm.warDeadPeasants[p]
                warDeadN += pm.warDeadNobles[p]
                warDeadB += pm.warDeadBurghers[p]
                woundedP += pm.woundedPeasants(in: pid)
                woundedN += pm.woundedNobles(in: pid)
                woundedB += pm.woundedBurghers(in: pid)
            }
        }

        // Include culture-weighted serving and recovering wounded in the base population
        // so raising or disbanding soldiers conserves total fit capacity exactly.
        let basePeasants = (peasantWeighted + srv.weightedPeasants + woundedP) * ArmyModel.peasantFitShare
        let baseNobles = (nobleWeighted + srv.weightedNobles + woundedN) * ArmyModel.nobleFitShare
        let baseBurghers = (burgherWeighted + srv.weightedBurghers + woundedB) * ArmyModel.burgherFitShare

        let popBase = basePeasants + baseNobles + baseBurghers
        let rawBase = popBase + barracksMen
        let govMod = world.government.modifier(country, .manpower)
        let marshalMod = marshalBonus(world, country)
        let combined = 1.0 + govMod + marshalMod
        let clamped = max(0.25, combined)

        let capPeasants = (basePeasants + barracksMen) * clamped
        let capNobles = baseNobles * clamped
        let capBurghers = baseBurghers * clamped

        let fitPeasants = max(0.0, capPeasants - warDeadP - woundedP)
        let fitNobles = max(0.0, capNobles - warDeadN - woundedN)
        let fitBurghers = max(0.0, capBurghers - warDeadB - woundedB)

        let availPeasants = max(0.0, fitPeasants - Double(srv.peasants))
        let availNobles = max(0.0, fitNobles - Double(srv.nobles))
        let availBurghers = max(0.0, fitBurghers - Double(srv.burghers))

        let unrounded = fitPeasants + fitNobles + fitBurghers
        let total = max(0.0, unrounded.rounded())
        let available = max(0.0, (availPeasants + availNobles + availBurghers).rounded())
        let totalWounded = Int((woundedP + woundedN + woundedB).rounded())
        let totalWarDead = Int((warDeadP + warDeadN + warDeadB).rounded())

        return ManpowerComponents(
            popBase: popBase,
            barracksMen: barracksMen,
            rawBase: rawBase,
            govMod: govMod,
            marshalMod: marshalMod,
            combinedFactor: combined,
            clampedFactor: clamped,
            unroundedMax: unrounded,
            maxManpower: total,
            excludedVassalProvinces: excluded,
            fitPeasants: fitPeasants,
            fitNobles: fitNobles,
            fitBurghers: fitBurghers,
            servingPeasants: srv.peasants,
            servingNobles: srv.nobles,
            servingBurghers: srv.burghers,
            availablePeasants: availPeasants,
            availableNobles: availNobles,
            availableBurghers: availBurghers,
            woundedTotal: totalWounded,
            warDeadTotal: totalWarDead,
            availableManpower: available
        )
    }

    public static func calculateMaxManpower(_ world: World, _ country: CountryID) -> Double {
        calculateMaxManpower(world, country, owned: world.provinces(ownedBy: country))
    }

    static func calculateMaxManpower(_ world: World, _ country: CountryID, owned: [ProvinceID]) -> Double {
        manpowerComponents(world, country, owned: owned).maxManpower
    }

    /// Under real-people manpower, there is no fixed monthly recovery timer;
    /// manpower returns only as wounded heal or population grows back.
    public static func monthlyManpowerGain(_ world: World, _ country: CountryID) -> Double {
        0
    }

    /// Target social-class split for raising or reinforcing `men` soldiers of `category` and `origin`.
    public static func desiredClassSplit(
        category: UnitCategory,
        origin: RegimentOrigin,
        men: Int
    ) -> (peasants: Int, nobles: Int, burghers: Int) {
        guard men > 0 else { return (0, 0, 0) }
        switch origin {
        case .mercenary:
            return (0, 0, 0)
        case .levy:
            return (men, 0, 0)
        case .professional:
            switch category {
            case .infantry, .ranged:
                return (men, 0, 0)
            case .cavalry:
                let n = Int((Double(men) * ArmyModel.cavalryNobleShare).rounded())
                return (max(0, men - n), n, 0)
            case .artillery:
                return (0, 0, men)
            }
        }
    }

    /// Draws `wantPeasants`, `wantNobles`, and `wantBurghers` from `homeProvince`
    /// first, then from other owned unoccupied provinces of `country` (nearest first).
    /// If nobles or burghers are short across the realm, peasants fill the gap.
    public static func drawMenFromProvinces(
        _ world: inout World,
        country: CountryID,
        homeProvince: ProvinceID,
        wantPeasants: Int,
        wantNobles: Int,
        wantBurghers: Int,
        coastalOnly: Bool = false
    ) -> (peasants: Int, nobles: Int, burghers: Int) {
        var candidates: [ProvinceID] = []
        let homeEligible = homeProvince.index >= 0 && homeProvince.index < world.provinces.count
            && world.provinces.owner[homeProvince.index] == country
            && world.provinces.occupiedBy[homeProvince.index] == nil
            && !(world.provinces.holder[homeProvince.index].map { world.people.refusing.contains($0) } ?? false)
            && (!coastalOnly || world.hasSeaAccess(homeProvince))
        if homeEligible {
            candidates.append(homeProvince)
        }
        let hasHomeLoc = homeProvince.index >= 0 && homeProvince.index < world.provinces.count
        let homeLoc = hasHomeLoc ? world.provinces.location[homeProvince.index] : nil
        var others: [ProvinceID] = []
        for pid in world.provinces(ownedBy: country) where pid != homeProvince {
            let p = pid.index
            guard world.provinces.occupiedBy[p] == nil else { continue }
            if let h = world.provinces.holder[p], world.people.refusing.contains(h) { continue }
            if coastalOnly && !world.hasSeaAccess(pid) { continue }
            others.append(pid)
        }
        others.sort { a, b in
            if let hl = homeLoc {
                let da = MarketModel.km(world.provinces.location[a.index], hl)
                let db = MarketModel.km(world.provinces.location[b.index], hl)
                if abs(da - db) > 1e-6 { return da < db }
            }
            return a.index < b.index
        }
        candidates.append(contentsOf: others)

        var touched = Set<ProvinceID>()
        func drawClass(_ cls: SocialClass, requested: Int) -> Int {
            guard requested > 0 else { return 0 }
            var remaining = requested
            for pid in candidates where remaining > 0 {
                let range = world.pops.range(for: pid)
                if range.isEmpty {
                    // Fallback for synthetic test worlds with no pop rows.
                    if cls == .peasants {
                        let avail = max(0, Int((world.provinces.population[pid.index] * 0.5).rounded(.down)))
                        let take = min(remaining, avail)
                        if take > 0 {
                            world.provinces.population[pid.index] = max(1, world.provinces.population[pid.index] - Double(take))
                            remaining -= take
                        }
                    }
                    continue
                }
                var classTotal = 0.0
                for i in range where world.pops.socialClass[i] == cls {
                    classTotal += max(0, world.pops.size[i] - 1.0)
                }
                guard classTotal >= 1.0 else { continue }
                let maxTake = min(classTotal * 0.5, Double(remaining))
                let takeInt = Int(maxTake.rounded(.down))
                guard takeInt > 0 else { continue }
                let take = Double(takeInt)
                for i in range where world.pops.socialClass[i] == cls {
                    let spare = max(0, world.pops.size[i] - 1.0)
                    guard spare > 0 else { continue }
                    let share = spare / classTotal
                    world.pops.size[i] = max(1.0, world.pops.size[i] - take * share)
                }
                touched.insert(pid)
                remaining -= takeInt
            }
            return requested - remaining
        }

        let takenNobles = drawClass(.nobles, requested: wantNobles)
        let takenBurghers = drawClass(.burghers, requested: wantBurghers)
        let gap = max(0, wantNobles - takenNobles) + max(0, wantBurghers - takenBurghers)
        let takenPeasants = drawClass(.peasants, requested: wantPeasants + gap)

        for pid in touched.sorted(by: { $0.index < $1.index }) {
            recalculateProvincePopulation(&world, pid)
        }
        return (takenPeasants, takenNobles, takenBurghers)
    }

    /// Returns surviving or healed men back into `province`'s pops by social class.
    public static func returnMenToProvince(
        _ world: inout World,
        province: ProvinceID,
        peasants: Double = 0,
        nobles: Double = 0,
        burghers: Double = 0
    ) {
        let p = province.index
        guard p >= 0 && p < world.provinces.count else { return }
        guard peasants > 0 || nobles > 0 || burghers > 0 else { return }
        let range = world.pops.range(for: province)
        if range.isEmpty {
            world.provinces.population[p] += (peasants + nobles + burghers).rounded()
            return
        }
        func addBack(_ cls: SocialClass, amount: Double) {
            guard amount > 0 else { return }
            var total = 0.0
            for i in range where world.pops.socialClass[i] == cls {
                total += world.pops.size[i]
            }
            if total > 0 {
                for i in range where world.pops.socialClass[i] == cls {
                    world.pops.size[i] += amount * (world.pops.size[i] / total)
                }
            } else {
                var pTotal = 0.0
                for i in range where world.pops.socialClass[i] == .peasants {
                    pTotal += world.pops.size[i]
                }
                if pTotal > 0 {
                    for i in range where world.pops.socialClass[i] == .peasants {
                        world.pops.size[i] += amount * (world.pops.size[i] / pTotal)
                    }
                } else if let first = range.first {
                    world.pops.size[first] += amount
                }
            }
        }
        addBack(.peasants, amount: peasants)
        addBack(.nobles, amount: nobles)
        addBack(.burghers, amount: burghers)
        recalculateProvincePopulation(&world, province)
    }

    /// Splits combat or attrition losses into wounded (returning over 3 months)
    /// and dead (gone for good, reducing fit capacity until population grows back).
    public static func recordCasualties(
        _ world: inout World,
        province: ProvinceID,
        peasants: Int = 0,
        nobles: Int = 0,
        burghers: Int = 0,
        woundedRate: Double
    ) {
        guard peasants > 0 || nobles > 0 || burghers > 0 else { return }
        ensureProvinceManpower(&world)
        let wr = max(0.0, min(1.0, woundedRate))
        let wP = Double(peasants) * wr
        let wN = Double(nobles) * wr
        let wB = Double(burghers) * wr
        let dP = Double(peasants) - wP
        let dN = Double(nobles) - wN
        let dB = Double(burghers) - wB
        if wr > 0 {
            world.military.provinceManpower.addWounded(province: province, peasants: wP, nobles: wN, burghers: wB)
        }
        world.military.provinceManpower.addWarDead(province: province, peasants: dP, nobles: dN, burghers: dB)
    }

    /// Monthly wounded recovery: returns month-1 recovering soldiers/sailors to
    /// their home provinces' pops and shifts month 2 -> 1 and month 3 -> 2.
    public static func advanceWoundedRecovery(_ world: inout World) {
        ensureProvinceManpower(&world)
        let P = world.provinces.count
        for p in 0..<P {
            let rP = world.military.provinceManpower.woundedPeasants1[p]
            let rN = world.military.provinceManpower.woundedNobles1[p]
            let rB = world.military.provinceManpower.woundedBurghers1[p]
            world.military.provinceManpower.woundedPeasants1[p] = world.military.provinceManpower.woundedPeasants2[p]
            world.military.provinceManpower.woundedPeasants2[p] = world.military.provinceManpower.woundedPeasants3[p]
            world.military.provinceManpower.woundedPeasants3[p] = 0
            world.military.provinceManpower.woundedNobles1[p] = world.military.provinceManpower.woundedNobles2[p]
            world.military.provinceManpower.woundedNobles2[p] = world.military.provinceManpower.woundedNobles3[p]
            world.military.provinceManpower.woundedNobles3[p] = 0
            world.military.provinceManpower.woundedBurghers1[p] = world.military.provinceManpower.woundedBurghers2[p]
            world.military.provinceManpower.woundedBurghers2[p] = world.military.provinceManpower.woundedBurghers3[p]
            world.military.provinceManpower.woundedBurghers3[p] = 0
            if rP > 1e-6 || rN > 1e-6 || rB > 1e-6 {
                returnMenToProvince(&world, province: ProvinceID(p), peasants: rP, nobles: rN, burghers: rB)
            }
        }
    }

    // MARK: - Unit Unlocks & Recruitment Costs

    /// True if `country` satisfies the regional/estate unlock rules and Military tech level for `unitId`.
    public static func canRecruit(_ world: World, _ country: CountryID, _ unitId: UnitTypeID) -> Bool {
        let u = world.military.unit(unitId)
        guard world.tech.level(country, .military) >= u.minMilTech else { return false }
        return UnitUnlock.matches(u.requires, in: world, for: country)
    }

    /// Explains why `unitId` is locked for `country`, or `nil` if unlocked.
    public static func unitLockReason(_ world: World, _ country: CountryID, _ unitId: UnitTypeID) -> String? {
        let u = world.military.unit(unitId)
        if world.tech.level(country, .military) < u.minMilTech {
            return "Requires Military Tech \(u.minMilTech)"
        }
        if !UnitUnlock.matches(u.requires, in: world, for: country) {
            return ArmyRefusal.unitLocked.reason
        }
        return nil
    }

    /// All unit types unlocked for `country`.
    public static func availableUnits(_ world: World, for country: CountryID) -> [UnitType] {
        world.military.unitTypes.filter { canRecruit(world, country, $0.id) }
    }

    /// Ducat cost to recruit a professional regiment of `unitId` in `province`
    /// (base cost + local market price of required military goods, scaled by inflation).
    public static func recruitmentCost(_ world: World, _ country: CountryID, _ province: ProvinceID, _ unitId: UnitTypeID) -> Double {
        let u = world.military.unit(unitId)
        var total = u.cost
        if let m = world.market(of: province) {
            for (g, amount) in u.goods {
                total += amount * world.economy.markets.price(m, g)
            }
        }
        total *= (1.0 + world.countries.inflation[country.index])
        return total.rounded()
    }

    /// Ducat cost to hire a mercenary regiment of `unitId`.
    public static func mercenaryCost(_ world: World, _ country: CountryID, _ unitId: UnitTypeID) -> Double {
        let u = world.military.unit(unitId)
        return (u.cost * ArmyModel.mercenaryCostMultiplier * (1.0 + world.countries.inflation[country.index])).rounded()
    }

    /// Maximum mercenary men `country` can keep under contract at once.
    public static func mercenaryLimit(_ world: World, _ country: CountryID) -> Int {
        max(3_000, Int((world.military.maxManpower[country.index] * 0.5).rounded()))
    }

    // MARK: - Recruiting Professionals & Mercenaries

    /// Maximum men of `category` that `comp` can supply (nobles/burghers first, peasants filling any gap).
    public static func availableMenForCategory(_ category: UnitCategory, in comp: ManpowerComponents) -> Int {
        switch category {
        case .infantry, .ranged:
            return Int(comp.availablePeasants.rounded(.down))
        case .cavalry:
            return Int((comp.availableNobles + comp.availablePeasants).rounded(.down))
        case .artillery:
            return Int((comp.availableBurghers + comp.availablePeasants).rounded(.down))
        }
    }

    public static func recruitRefusal(
        _ world: World,
        _ country: CountryID,
        in province: ProvinceID,
        unit unitId: UnitTypeID,
        checkMoney: Bool = true
    ) -> ArmyRefusal? {
        if world.provinces.owner[province.index] != country { return .notOwner }
        if !canRecruit(world, country, unitId) { return .unitLocked }
        let u = world.military.unit(unitId)
        if world.military.manpower[country.index] < Double(u.maxMen) { return .notEnoughManpower }
        let comp = manpowerComponents(world, country)
        if availableMenForCategory(u.category, in: comp) < u.maxMen { return .notEnoughManpower }
        if checkMoney && world.countries.treasury[country.index] < recruitmentCost(world, country, province, unitId) {
            return .cannotAfford
        }
        return nil
    }

    /// Recruits a standing professional regiment in `province`, drawing men from
    /// `province`'s people first (then other owned provinces of `country`) by
    /// unit category, deducting ducats, and adding required military goods to
    /// the local market's `pendingDemand`.
    @discardableResult
    public static func recruitProfessional(
        _ world: inout World,
        _ country: CountryID,
        in province: ProvinceID,
        unit unitId: UnitTypeID,
        intoArmy targetArmy: ArmyID? = nil
    ) -> Result<ArmyID, ArmyRefusal> {
        if let ref = recruitRefusal(world, country, in: province, unit: unitId) {
            return .failure(ref)
        }
        let u = world.military.unit(unitId)
        let split = desiredClassSplit(category: u.category, origin: .professional, men: u.maxMen)
        let taken = drawMenFromProvinces(
            &world,
            country: country,
            homeProvince: province,
            wantPeasants: split.peasants,
            wantNobles: split.nobles,
            wantBurghers: split.burghers
        )
        let actualMen = taken.peasants + taken.nobles + taken.burghers
        guard actualMen > 0 else { return .failure(.notEnoughManpower) }

        let cost = recruitmentCost(world, country, province, unitId)
        world.countries.treasury[country.index] -= cost

        if let m = world.market(of: province) {
            for (g, amount) in u.goods {
                world.economy.markets.pendingDemand[world.economy.markets.slot(m, g)] += amount
            }
        }

        let moraleBonus = world.techEffects(country, track: .military).landMorale
        let reg = Regiment(
            type: unitId,
            origin: .professional,
            men: actualMen,
            morale: u.morale + moraleBonus,
            homeProvince: province,
            nobleMen: taken.nobles,
            burgherMen: taken.burghers
        )
        let armyId = attachRegiment(&world, country: country, province: province, regiment: reg, preferredArmy: targetArmy)
        refreshManpower(&world, country)
        return .success(armyId)
    }

    /// Hires a mercenary regiment in `province` for pure gold (no national
    /// manpower or local pop cost).
    @discardableResult
    public static func hireMercenary(
        _ world: inout World,
        _ country: CountryID,
        in province: ProvinceID,
        unit unitId: UnitTypeID,
        intoArmy targetArmy: ArmyID? = nil
    ) -> Result<ArmyID, ArmyRefusal> {
        if world.provinces.owner[province.index] != country { return .failure(.notOwner) }
        if !canRecruit(world, country, unitId) { return .failure(.unitLocked) }
        let u = world.military.unit(unitId)
        let currentMercs = world.military.totalMen(of: country, origin: .mercenary)
        if currentMercs + u.maxMen > mercenaryLimit(world, country) {
            return .failure(.mercenaryCapReached)
        }
        let cost = mercenaryCost(world, country, unitId)
        if world.countries.treasury[country.index] < cost {
            return .failure(.cannotAfford)
        }
        world.countries.treasury[country.index] -= cost
        let moraleBonus = world.techEffects(country, track: .military).landMorale
        let reg = Regiment(type: unitId, origin: .mercenary, men: u.maxMen, morale: u.morale + moraleBonus)
        let armyId = attachRegiment(&world, country: country, province: province, regiment: reg, preferredArmy: targetArmy)
        return .success(armyId)
    }

    private static func attachRegiment(
        _ world: inout World,
        country: CountryID,
        province: ProvinceID,
        regiment: Regiment,
        preferredArmy: ArmyID?
    ) -> ArmyID {
        if let aid = preferredArmy {
            let i = Int(aid.rawValue)
            if i >= 0 && i < world.military.armies.count && world.military.armies.alive[i]
                && world.military.armies.owner[i] == country
                && !world.military.armies.isRebel[i]
                && world.military.armies.province[i] == province {
                world.military.armies.regiments[i].append(regiment)
                return aid
            }
        }
        if let existing = world.military.armies(in: province).first(where: {
            let idx = Int($0.rawValue)
            return world.military.armies.owner[idx] == country && !world.military.armies.isRebel[idx]
        }) {
            world.military.armies.regiments[Int(existing.rawValue)].append(regiment)
            return existing
        }
        let pName = world.provinces.name[province.index]
        return world.military.armies.append(
            name: "Army of \(pName)",
            owner: country,
            province: province,
            commander: nil,
            regiments: [regiment]
        )
    }

    // MARK: - Levies (Tied to Province Pops)

    /// True if any raised `.levy` regiment on the map comes from `province`.
    public static func hasRaisedLevies(_ world: World, in province: ProvinceID) -> Bool {
        for i in 0..<world.military.armies.count where world.military.armies.alive[i] {
            if world.military.armies.regiments[i].contains(where: { $0.origin == .levy && $0.homeProvince == province }) {
                return true
            }
        }
        return false
    }

    /// Number of men `province` can muster as levies right now from its
    /// peasant, noble, and tribal pops.
    public static func availableLevyMen(_ world: World, in province: ProvinceID) -> Int {
        guard let owner = world.provinces.owner[province.index] else { return 0 }
        if hasRaisedLevies(world, in: province) { return 0 }
        if let holder = world.provinces.holder[province.index], world.people.refusing.contains(holder) {
            return 0
        }
        return rawLevyMen(world, in: province, for: owner)
    }

    private static func rawLevyMen(_ world: World, in province: ProvinceID, for country: CountryID) -> Int {
        let tribalSet = world.government.rules.tribalCultures
        var raw = 0.0
        for i in world.pops.range(for: province) {
            let cls = world.pops.socialClass[i]
            guard cls == .peasants else { continue }
            var rate = ArmyModel.baseLevyPopShare
            if tribalSet.contains(world.pops.culture[i]) {
                rate += ArmyModel.tribalLevyBonusShare
            }
            rate *= CultureSystem.manpowerMultiplier(world, country: country, culture: world.pops.culture[i])
            raw += world.pops.size[i] * rate
        }
        let factor = max(0.25, 1.0 + world.government.modifier(country, .levySize))
        var total = raw * factor
        if world.military.provinceManpower.count == world.provinces.count {
            let p = province.index
            let deadAndWounded = world.military.provinceManpower.warDeadPeasants[p]
                + world.military.provinceManpower.woundedPeasants(in: province)
            total = max(0, total - deadAndWounded)
        }
        return Int(total.rounded())
    }

    /// Raises levies from `province`, removing the mustered men from the
    /// province's `.peasants` pops so farm/mine output drops while they are away.
    @discardableResult
    public static func raiseLevies(
        _ world: inout World,
        _ country: CountryID,
        in province: ProvinceID,
        intoArmy targetArmy: ArmyID? = nil
    ) -> Result<ArmyID, ArmyRefusal> {
        if world.provinces.owner[province.index] != country { return .failure(.notOwner) }
        if hasRaisedLevies(world, in: province) { return .failure(.leviesAlreadyRaised) }
        if let holder = world.provinces.holder[province.index], world.people.refusing.contains(holder) {
            return .failure(.vassalRefusing)
        }
        let men = rawLevyMen(world, in: province, for: country)
        if men < ArmyModel.minLevyMen { return .failure(.tooFewPeople) }

        deductMenFromPops(&world, in: province, men: men)
        let regs = buildLevyRegiments(world, country: country, province: province, totalMen: men)
        var aid: ArmyID? = targetArmy
        for reg in regs {
            aid = attachRegiment(&world, country: country, province: province, regiment: reg, preferredArmy: aid)
        }
        refreshManpower(&world, country)
        return .success(aid!)
    }

    /// Raises levies across all eligible provinces of `country` and gathers
    /// them in their respective provinces (or capital if adjacent).
    @discardableResult
    public static func raiseAllLevies(_ world: inout World, _ country: CountryID) -> Int {
        var totalRaised = 0
        for pid in world.provinces(ownedBy: country) {
            let men = availableLevyMen(world, in: pid)
            guard men >= ArmyModel.minLevyMen else { continue }
            if case .success = raiseLevies(&world, country, in: pid) {
                totalRaised += men
            }
        }
        return totalRaised
    }

    /// Disbands all `.levy` regiments belonging to `country`, returning
    /// surviving soldiers to their home provinces' pops.
    public static func disbandLevies(_ world: inout World, of country: CountryID) {
        for aid in world.military.armies(of: country) {
            let i = Int(aid.rawValue)
            var kept: [Regiment] = []
            for reg in world.military.armies.regiments[i] {
                if reg.origin == .levy {
                    returnRegimentToPops(&world, regiment: reg)
                } else {
                    kept.append(reg)
                }
            }
            if kept.isEmpty {
                world.military.armies.remove(aid)
            } else {
                world.military.armies.regiments[i] = kept
            }
        }
        refreshManpower(&world, country)
    }

    /// Disbands an entire army: all surviving non-mercenary soldiers (both
    /// levies and professionals) return home to their home province's pops.
    public static func disband(_ world: inout World, army id: ArmyID) {
        let i = Int(id.rawValue)
        guard i >= 0 && i < world.military.armies.count && world.military.armies.alive[i] else { return }
        if let fid = world.military.armies.embarkedOnFleet[i],
           fid.index >= 0 && fid.index < world.navy.fleets.count {
            world.navy.fleets.embarkedArmies[fid.index].removeAll { $0 == id }
        }
        let owner = world.military.armies.owner[i]
        let fallbackHome = world.countries.capital[owner.index] ?? world.military.armies.province[i]
        for reg in world.military.armies.regiments[i] {
            switch reg.origin {
            case .levy, .professional:
                returnRegimentToPops(&world, regiment: reg, fallbackHome: fallbackHome)
            case .mercenary:
                break
            }
        }
        world.military.armies.remove(id)
        refreshManpower(&world, owner)
    }

    private static func deductMenFromPops(_ world: inout World, in province: ProvinceID, men: Int) {
        let range = world.pops.range(for: province)
        var eligibleTotal = 0.0
        for i in range where world.pops.socialClass[i] == .peasants {
            eligibleTotal += world.pops.size[i]
        }
        guard eligibleTotal > 0 else { return }
        let take = min(eligibleTotal * 0.5, Double(men))
        for i in range where world.pops.socialClass[i] == .peasants {
            let share = world.pops.size[i] / eligibleTotal
            world.pops.size[i] = max(1, world.pops.size[i] - take * share)
        }
        recalculateProvincePopulation(&world, province)
    }

    private static func returnRegimentToPops(_ world: inout World, regiment: Regiment, fallbackHome: ProvinceID? = nil) {
        guard regiment.men > 0, regiment.origin != .mercenary else { return }
        guard let home = regiment.homeProvince ?? fallbackHome else { return }
        returnMenToProvince(
            &world,
            province: home,
            peasants: Double(regiment.peasantMen),
            nobles: Double(regiment.nobleMen),
            burghers: Double(regiment.burgherMen)
        )
    }

    private static func recalculateProvincePopulation(_ world: inout World, _ province: ProvinceID) {
        var sum = 0.0
        for i in world.pops.range(for: province) {
            sum += world.pops.size[i]
        }
        world.provinces.population[province.index] = sum.rounded()
    }

    private static func buildLevyRegiments(
        _ world: World,
        country: CountryID,
        province: ProvinceID,
        totalMen: Int
    ) -> [Regiment] {
        let inf = world.military.unit("infantry")!
        let arc = world.military.unit("archers")!
        let cav = world.military.unit("cavalry")!
        let ha = world.military.unit("horse_archers")
        let isHorde = world.countries.government[country.index] == .steppeHorde
            || world.government.rules.tribalCultures.contains(world.provinces.majorityCulture[province.index])

        var remaining = totalMen
        var regs: [Regiment] = []
        while remaining > 0 {
            let chunk = min(1_000, remaining)
            remaining -= chunk
            let u: UnitType
            if isHorde, let ha, canRecruit(world, country, ha.id), regs.count % 2 == 0 {
                u = ha
            } else if regs.count % 4 == 1 && chunk >= 500 {
                u = arc
            } else if regs.count % 5 == 2 && chunk >= 600 {
                u = cav
            } else {
                u = inf
            }
            regs.append(Regiment(
                type: u.id,
                origin: .levy,
                men: chunk,
                morale: u.morale * 0.9,
                homeProvince: province
            ))
        }
        return regs
    }

    // MARK: - Commanders & Army Organization

    /// Characters in `country`'s court who can command an army (sorted by Martial skill descending).
    public static func commanderCandidates(_ world: World, _ country: CountryID, date: GameDate) -> [CharacterID] {
        let rebelLeaders: Set<CharacterID> = Set(
            world.military.rebelArmies(of: country).compactMap { world.military.armies.rebelLeader[Int($0.rawValue)] }
        )
        return commanderCandidates(world, country, date: date, courtPool: world.people.characters.ids, rebelLeaders: rebelLeaders)
    }

    static func commanderCandidates(
        _ world: World,
        _ country: CountryID,
        date: GameDate,
        courtPool: [CharacterID],
        rebelLeaders: Set<CharacterID>
    ) -> [CharacterID] {
        let ch = world.people.characters
        let ruler = world.countries.ruler[country.index]
        // A fleet's admiral cannot also lead an army (review fix, Phase 10).
        var admirals = Set<CharacterID>()
        for f in 0..<world.navy.fleets.count where world.navy.fleets.alive[f] {
            if let a = world.navy.fleets.admiral[f] { admirals.insert(a) }
        }
        return courtPool.filter { cid in
            guard ch.court[cid.index] == country, ch.isAlive(cid), !rebelLeaders.contains(cid),
                  !admirals.contains(cid) else { return false }
            guard ch.age(cid, on: date) >= CharacterSystem.adultAge else { return false }
            if ch.female[cid.index] && cid != ruler { return false }
            return true
        }.sorted { a, b in
            let ma = ch.skill(a, .martial), mb = ch.skill(b, .martial)
            return ma != mb ? ma > mb : a.index < b.index
        }
    }

    /// Assigns `commander` to `army` (unassigning them from any other army first).
    public static func assignCommander(_ world: inout World, army: ArmyID, commander: CharacterID?) {
        let i = Int(army.rawValue)
        guard i >= 0 && i < world.military.armies.count && world.military.armies.alive[i] else { return }
        if let cmd = commander {
            for j in 0..<world.military.armies.count where world.military.armies.alive[j] {
                if world.military.armies.commander[j] == cmd {
                    world.military.armies.commander[j] = nil
                }
            }
        }
        world.military.armies.commander[i] = commander
    }

    /// Merges all other friendly non-rebel armies standing in the same province into `army`.
    @discardableResult
    public static func mergeArmiesInProvince(_ world: inout World, into army: ArmyID) -> Int {
        let i = Int(army.rawValue)
        guard i >= 0 && i < world.military.armies.count && world.military.armies.alive[i],
              world.military.armies.embarkedOnFleet[i] == nil else { return 0 }
        let owner = world.military.armies.owner[i]
        let prov = world.military.armies.province[i]
        var mergedCount = 0
        for other in world.military.armies(in: prov) where other != army {
            let j = Int(other.rawValue)
            guard world.military.armies.owner[j] == owner,
                  world.military.armies.isRebel[j] == world.military.armies.isRebel[i] else { continue }
            world.military.armies.regiments[i].append(contentsOf: world.military.armies.regiments[j])
            if world.military.armies.commander[i] == nil {
                world.military.armies.commander[i] = world.military.armies.commander[j]
            }
            world.military.armies.remove(other)
            mergedCount += 1
        }
        return mergedCount
    }

    /// Splits half the regiments of `army` into a new army in the same province.
    public static func splitArmy(_ world: inout World, army: ArmyID) -> ArmyID? {
        let i = Int(army.rawValue)
        guard i >= 0 && i < world.military.armies.count && world.military.armies.alive[i] else { return nil }
        let regs = world.military.armies.regiments[i]
        guard regs.count >= 2 else { return nil }
        let mid = regs.count / 2
        let firstHalf = Array(regs[0..<mid])
        let secondHalf = Array(regs[mid..<regs.count])
        world.military.armies.regiments[i] = firstHalf
        let prov = world.military.armies.province[i]
        let owner = world.military.armies.owner[i]
        return world.military.armies.append(
            name: "Detachment of \(world.provinces.name[prov.index])",
            owner: owner,
            province: prov,
            commander: nil,
            regiments: secondHalf
        )
    }

    // MARK: - Movement & Pathfinding

    /// Pace of `army` (determined by its slowest regiment, e.g. 0.70 with bombards, 1.40 all-cavalry).
    public static func armySpeed(_ world: World, _ army: ArmyID) -> Double {
        let i = Int(army.rawValue)
        guard i >= 0 && i < world.military.armies.count && world.military.armies.alive[i] else { return 1.0 }
        let regs = world.military.armies.regiments[i]
        guard !regs.isEmpty else { return 1.0 }
        var slowest = Double.greatestFiniteMagnitude
        for r in regs {
            let s = world.military.unit(r.type).speed
            if s < slowest { slowest = s }
        }
        return max(0.4, slowest)
    }

    /// Days required for `army` (or a generic foot army if nil) to march between
    /// adjacent provinces `a` and `b`.
    public static func stepDays(_ world: World, from a: ProvinceID, to b: ProvinceID, army: ArmyID? = nil) -> Double {
        let roadType = world.economy.buildingType(key: "road")
        let speedMult = effectiveArmySpeed(world, army: army)
        return stepDaysFast(world, from: a, to: b, roadType: roadType, speedMult: speedMult)
    }

    private static func effectiveArmySpeed(_ world: World, army: ArmyID?) -> Double {
        var speedMult = 1.0
        if let aid = army {
            speedMult = armySpeed(world, aid)
            let i = Int(aid.rawValue)
            if i >= 0 && i < world.military.armies.count,
               let cmd = world.military.armies.commander[i],
               world.people.characters.isAlive(cmd) {
                let martial = world.people.characters.skill(cmd, .martial)
                speedMult *= (1.0 + Double(martial) * 0.015)
            }
        }
        return speedMult
    }

    private static func stepDaysFast(
        _ world: World,
        from a: ProvinceID,
        to b: ProvinceID,
        roadType: BuildingTypeID?,
        speedMult: Double
    ) -> Double {
        let locA = world.provinces.location[a.index]
        let locB = world.provinces.location[b.index]
        let distKm = max(25.0, min(350.0, MarketModel.km(locA, locB)))
        let terrainMult = MarketModel.terrainCost(world.provinces.terrain[b.index])
        let riverMult = world.isRiverBorder(a, b) ? ArmyModel.riverCrossingMultiplier : 1.0

        var roadLevel = 0.0
        if let roadType {
            let la = Double(world.economy.buildings.level(a, roadType))
            let lb = Double(world.economy.buildings.level(b, roadType))
            roadLevel = (la + lb) * 0.5
        }
        let roadMult = max(0.55, 1.0 - ArmyModel.roadSpeedBonusPerLevel * roadLevel)

        // Guards on the roads of a cordoned province slow every march.
        let cordonMult = (world.calamity.isCordoned(a.index) || world.calamity.isCordoned(b.index))
            ? PlagueModel.cordonMarchFactor : 1.0
        let rawDays = (distKm / ArmyModel.baseMarchKmPerDay) * terrainMult * riverMult * roadMult * cordonMult / speedMult
        return max(1.0, (rawDays * 10.0).rounded() / 10.0)
    }

    /// True if `country`'s army can cross from `a` to `b`. Straits are blocked by
    /// hostile fleets in the strait's sea zone unless `country`'s side controls both shores.
    public static func canCrossStrait(
        _ world: World,
        from a: ProvinceID,
        to b: ProvinceID,
        for country: CountryID
    ) -> Bool {
        let seas = world.straitSeaZones(between: a, and: b)
        if seas.isEmpty { return true }

        func sideControls(_ ctrl: CountryID?) -> Bool {
            guard let ctrl else { return false }
            if ctrl == country { return true }
            if world.countries.overlord[ctrl.index] == country || world.countries.overlord[country.index] == ctrl {
                return true
            }
            return world.diplomacy.hasTreaty(.alliance, between: country, and: ctrl) || world.diplomacy.wars.contains { war in
                (war.isAttacker(country) && war.isAttacker(ctrl)) ||
                (war.isDefender(country) && war.isDefender(ctrl))
            }
        }

        if sideControls(world.provinces.controller(of: a)) && sideControls(world.provinces.controller(of: b)) {
            return true
        }

        for sz in seas {
            for fid in world.navy.fleets(inSea: sz) where world.navy.shipCount(of: fid) > 0 {
                let fOwner = world.navy.fleets.owner[fid.index]
                if world.diplomacy.isAtWar(fOwner, country) {
                    return false
                }
            }
        }
        return true
    }

    /// Labels each province with the id of the land mass it belongs to
    /// (provinces connected through `neighbors`). Two provinces with different
    /// labels cannot be reached from each other by marching, so callers can
    /// skip the full-map `findPath` search that would fail anyway.
    public static func landComponents(_ world: World) -> [Int] {
        let P = world.provinces.count
        var label = Array(repeating: -1, count: P)
        var next = 0
        for start in 0..<P where label[start] == -1 {
            label[start] = next
            var stack = [start]
            while let u = stack.popLast() {
                for nb in world.provinces.neighbors[u] where label[nb.index] == -1 {
                    label[nb.index] = next
                    stack.append(nb.index)
                }
            }
            next += 1
        }
        return label
    }

    /// Finds the fastest path of adjacent provinces from `start` to `goal`.
    /// Returns the sequence of hops after `start` (ending with `goal`), or
    /// empty if `start == goal` or unreachable.
    public static func findPath(
        _ world: World,
        from start: ProvinceID,
        to goal: ProvinceID,
        army: ArmyID? = nil
    ) -> [ProvinceID] {
        guard start != goal else { return [] }
        return findPath(world, from: start, pools: [[goal]], army: army)
    }

    /// Orders `army` to march to the nearest reachable province in the highest-priority
    /// non-empty target pool using a single Dijkstra pass.
    @discardableResult
    public static func orderMoveToBestPool(
        _ world: inout World,
        army: ArmyID,
        pools: [[ProvinceID]]
    ) -> Bool {
        var unused = Set<ProvinceID>()
        return orderMoveToBestPool(&world, army: army, pools: pools, unreachableCache: &unused)
    }

    @discardableResult
    static func orderMoveToBestPool(
        _ world: inout World,
        army: ArmyID,
        pools: [[ProvinceID]],
        unreachableCache: inout Set<ProvinceID>
    ) -> Bool {
        let i = Int(army.rawValue)
        guard i >= 0 && i < world.military.armies.count && world.military.armies.alive[i] else { return false }
        let start = world.military.armies.province[i]
        for pool in pools where pool.contains(start) {
            world.military.armies.path[i].removeAll()
            world.military.armies.moveProgressDays[i] = 0
            world.military.armies.moveStepDays[i] = 0
            return true
        }
        if unreachableCache.contains(start) { return false }
        let path = findPath(world, from: start, pools: pools, army: army, unreachableOut: &unreachableCache)
        guard let firstHop = path.first else {
            unreachableCache.insert(start)
            return false
        }
        world.military.armies.path[i] = path
        world.military.armies.moveProgressDays[i] = 0
        world.military.armies.moveStepDays[i] = stepDays(world, from: start, to: firstHop, army: army)
        return true
    }

    private static func findPath(
        _ world: World,
        from start: ProvinceID,
        pools: [[ProvinceID]],
        army: ArmyID?
    ) -> [ProvinceID] {
        var unused = Set<ProvinceID>()
        return findPath(world, from: start, pools: pools, army: army, unreachableOut: &unused)
    }

    private static func findPath(
        _ world: World,
        from start: ProvinceID,
        pools: [[ProvinceID]],
        army: ArmyID?,
        unreachableOut: inout Set<ProvinceID>
    ) -> [ProvinceID] {
        let P = world.provinces.count
        var targetTier = Array(repeating: -1, count: P)
        var anyTarget = false
        for (tier, pool) in pools.enumerated() {
            for pid in pool {
                let idx = pid.index
                if idx != start.index && (targetTier[idx] == -1 || tier < targetTier[idx]) {
                    targetTier[idx] = tier
                    anyTarget = true
                }
            }
        }
        guard anyTarget else { return [] }
        let topNonEmptyTier = pools.firstIndex { !$0.isEmpty } ?? 0

        var dist = Array(repeating: Double.infinity, count: P)
        var prev = Array(repeating: -1, count: P)
        var visited = Array(repeating: false, count: P)
        dist[start.index] = 0

        var heap: [(Double, Int)] = [(0.0, start.index)]

        func push(_ item: (Double, Int)) {
            heap.append(item)
            var idx = heap.count - 1
            while idx > 0 {
                let parent = (idx - 1) / 2
                if heap[idx].0 < heap[parent].0 {
                    heap.swapAt(idx, parent)
                    idx = parent
                } else {
                    break
                }
            }
        }

        func pop() -> (Double, Int)? {
            guard !heap.isEmpty else { return nil }
            if heap.count == 1 { return heap.removeLast() }
            let top = heap[0]
            heap[0] = heap.removeLast()
            var idx = 0
            let n = heap.count
            while true {
                let l = 2 * idx + 1, r = 2 * idx + 2
                var smallest = idx
                if l < n && heap[l].0 < heap[smallest].0 { smallest = l }
                if r < n && heap[r].0 < heap[smallest].0 { smallest = r }
                if smallest != idx {
                    heap.swapAt(idx, smallest)
                    idx = smallest
                } else {
                    break
                }
            }
            return top
        }

        let armyOwner: CountryID? = army.flatMap { aid in
            let idx = Int(aid.rawValue)
            guard idx >= 0, idx < world.military.armies.count,
                  world.military.armies.alive[idx],
                  !world.military.armies.isRebel[idx],
                  !world.military.armies.isRetreating[idx] else { return nil }
            return world.military.armies.owner[idx]
        }

        let C = world.countries.count
        var isAtWarArr = Array(repeating: false, count: C)
        var isFriendOrAllyArr = Array(repeating: false, count: C)
        if let mover = armyOwner, mover.index < C {
            isFriendOrAllyArr[mover.index] = true
            for war in world.diplomacy.wars {
                if war.isAttacker(mover) {
                    for d in war.defenders where d.index < C { isAtWarArr[d.index] = true }
                } else if war.isDefender(mover) {
                    for a in war.attackers where a.index < C { isAtWarArr[a.index] = true }
                }
            }
            for treaty in world.diplomacy.treaties where treaty.type == .alliance {
                if treaty.first == mover && treaty.second.index < C {
                    isFriendOrAllyArr[treaty.second.index] = true
                } else if treaty.second == mover && treaty.first.index < C {
                    isFriendOrAllyArr[treaty.first.index] = true
                }
            }
        }

        let roadType = world.economy.buildingType(key: "road")
        // A strait can only be closed by a fleet at war with the mover; if no
        // such fleet is at sea anywhere, skip the per-edge strait check
        // (review speed-up; same answers as canCrossStrait).
        var straitsMayBeClosed = false
        if let mover = armyOwner {
            for f in 0..<world.navy.fleets.count where world.navy.fleets.alive[f] {
                if case .sea = world.navy.fleets.location[f],
                   world.diplomacy.isAtWar(world.navy.fleets.owner[f], mover) {
                    straitsMayBeClosed = true
                    break
                }
            }
        }
        let speedMult = effectiveArmySpeed(world, army: army)

        var bestForTier = Array(repeating: -1, count: pools.count)

        while let (d, u) = pop() {
            if visited[u] { continue }
            visited[u] = true
            let tier = targetTier[u]
            if tier >= 0 && bestForTier[tier] == -1 {
                bestForTier[tier] = u
                if tier == topNonEmptyTier { break }
            }
            let uPid = ProvinceID(u)
            var uAllowsAllNeighbors = (armyOwner == nil)
            var uHasEnemyFort = false
            var fortsInU: [Int] = []
            if !uAllowsAllNeighbors {
                if let uCtrl = world.provinces.controller(of: uPid), isFriendOrAllyArr[uCtrl.index] {
                    uAllowsAllNeighbors = true
                } else {
                    if world.provinces.fortLevel[u] > 0 && world.provinces.fortGarrison[u] > 0,
                       let ctrl = world.provinces.controller(of: uPid), isAtWarArr[ctrl.index] {
                        uHasEnemyFort = true
                        fortsInU.append(u)
                    }
                    for nb in world.provinces.neighbors[u] {
                        let ci = nb.index
                        if world.provinces.fortLevel[ci] > 0,
                           world.provinces.fortGarrison[ci] > 0,
                           let ctrl = world.provinces.controller(of: nb),
                           isAtWarArr[ctrl.index] {
                            fortsInU.append(ci)
                        }
                    }
                }
            }

            for nb in world.provinces.neighbors[u] {
                let v = nb.index
                if visited[v] { continue }
                if straitsMayBeClosed, let mover = armyOwner, !canCrossStrait(world, from: uPid, to: nb, for: mover) {
                    continue
                }
                if !uAllowsAllNeighbors && v != start.index {
                    let vFriend: Bool
                    if let vCtrl = world.provinces.controller(of: nb), isFriendOrAllyArr[vCtrl.index] {
                        vFriend = true
                    } else {
                        vFriend = false
                    }
                    if !vFriend && !fortsInU.isEmpty {
                        if uHasEnemyFort {
                            if !(fortsInU.contains(v) && v != u) { continue }
                        } else if !fortsInU.contains(v) {
                            continue
                        }
                    }
                }
                let nd = d + stepDaysFast(world, from: uPid, to: nb, roadType: roadType, speedMult: speedMult)
                if nd < dist[v] {
                    dist[v] = nd
                    prev[v] = u
                    push((nd, v))
                }
            }
        }

        guard let goalIdx = bestForTier.first(where: { $0 != -1 }), prev[goalIdx] != -1 else {
            if armyOwner != nil,
               let startCtrl = world.provinces.controller(of: start),
               isFriendOrAllyArr[startCtrl.index] {
                for u in 0..<P where visited[u] {
                    let uPid = ProvinceID(u)
                    if let uCtrl = world.provinces.controller(of: uPid), isFriendOrAllyArr[uCtrl.index] {
                        unreachableOut.insert(uPid)
                    }
                }
            }
            return []
        }
        var path: [ProvinceID] = []
        var cur = goalIdx
        while cur != start.index && cur != -1 {
            path.append(ProvinceID(cur))
            cur = prev[cur]
        }
        path.reverse()
        return path
    }

    /// Orders `army` to march to `destination` along the fastest province path.
    @discardableResult
    public static func orderMove(_ world: inout World, army: ArmyID, to destination: ProvinceID) -> Bool {
        let i = Int(army.rawValue)
        guard i >= 0 && i < world.military.armies.count && world.military.armies.alive[i],
              world.military.armies.embarkedOnFleet[i] == nil else { return false }
        let start = world.military.armies.province[i]
        if start == destination {
            world.military.armies.path[i].removeAll()
            world.military.armies.moveProgressDays[i] = 0
            world.military.armies.moveStepDays[i] = 0
            return true
        }
        let path = findPath(world, from: start, to: destination, army: army)
        guard let firstHop = path.first else { return false }
        world.military.armies.path[i] = path
        world.military.armies.moveProgressDays[i] = 0
        world.military.armies.moveStepDays[i] = stepDays(world, from: start, to: firstHop, army: army)
        return true
    }

    /// Advances all marching armies by one day and resolves clashes with rebel vassal hosts.
    public static func runDaily(_ world: inout World, date: GameDate, random: inout GameRandom) {
        var arrivedProvinces = Set<ProvinceID>()
        for i in 0..<world.military.armies.count where world.military.armies.alive[i] {
            if world.military.armies.embarkedOnFleet[i] != nil { continue }
            if world.military.armies.amphibiousPenaltyDays[i] > 0 {
                world.military.armies.amphibiousPenaltyDays[i] -= 1
            }
            let aid = ArmyID(Int32(i))
            if world.military.isInBattle(aid) { continue }
            guard let nextHop = world.military.armies.path[i].first else { continue }
            let cur = world.military.armies.province[i]
            if !world.military.armies.isRebel[i],
               !canCrossStrait(world, from: cur, to: nextHop, for: world.military.armies.owner[i]) {
                world.military.armies.path[i].removeAll()
                world.military.armies.moveStepDays[i] = 0
                world.military.armies.moveProgressDays[i] = 0
                continue
            }
            if world.military.armies.moveStepDays[i] <= 0 {
                world.military.armies.moveStepDays[i] = stepDays(world, from: cur, to: nextHop, army: aid)
            }
            let pace = world.military.armies.isRetreating[i] ? 1.5 : 1.0
            world.military.armies.moveProgressDays[i] += pace
            if world.military.armies.moveProgressDays[i] >= world.military.armies.moveStepDays[i] {
                let cur = world.military.armies.province[i]
                world.military.armies.previousProvince[i] = cur
                world.military.armies.province[i] = nextHop
                world.military.armies.path[i].removeFirst()
                world.military.armies.moveProgressDays[i] = 0

                // Check if hostile forces block further advance in `nextHop`.
                let owner = world.military.armies.owner[i]
                let hitHostile = !world.military.armies.isRetreating[i]
                    && !world.military.armies.isRebel[i]
                    && world.military.armies(in: nextHop).contains { other in
                        let j = Int(other.rawValue)
                        return !world.military.armies.isRebel[j]
                            && !world.military.armies.isRetreating[j]
                            && world.diplomacy.isAtWar(owner, world.military.armies.owner[j])
                    }
                if hitHostile {
                    world.military.armies.path[i].removeAll()
                    world.military.armies.moveStepDays[i] = 0
                } else if let following = world.military.armies.path[i].first {
                    world.military.armies.moveStepDays[i] = stepDays(world, from: nextHop, to: following, army: aid)
                } else {
                    world.military.armies.moveStepDays[i] = 0
                    if world.military.armies.isRetreating[i] {
                        world.military.armies.isRetreating[i] = false
                    }
                }
                arrivedProvinces.insert(nextHop)
            }
        }

        for pid in arrivedProvinces.sorted(by: { $0.index < $1.index }) {
            resolveRebelClash(&world, in: pid, date: date, random: &random)
        }
    }

    // MARK: - Supply Limit, Attrition, Reinforcement & Upkeep

    /// Maximum number of soldiers `province` can feed and quarter without
    /// monthly starvation and camp disease attrition.
    public struct SupplyLimitComponents: Sendable, Equatable {
        public let base: Double
        public let population: Double
        public let terrain: Double
        public let stapleFood: Double
        public let coastal: Double
        public let port: Double
        public let caravanserai: Double
        public let fort: Double
        public let roundingDelta: Double
        public let total: Int
    }

    public static func supplyLimitComponents(_ world: World, in province: ProvinceID) -> SupplyLimitComponents {
        let p = province.index
        let pop = world.provinces.population[p]
        let terrainKind = world.provinces.terrain[p]
        let base = 3_000.0
        let popPart = pop * 0.05
        let terrainPart = MarketModel.terrainFood(terrainKind) * 4_000.0
        var foodPart = 0.0
        for k in world.economy.producers.range(for: province) where world.economy.producers.isStaple[k] {
            foodPart += world.economy.producers.output[k] * 250.0
        }
        let coastalPart = world.provinces.isCoastal[p] ? 1_500.0 : 0.0
        var portPart = 0.0
        if let port = world.economy.buildingType(key: "port") {
            portPart = Double(world.economy.buildings.level(province, port)) * 1_500.0
        }
        var caravanPart = 0.0
        if let caravan = world.economy.buildingType(key: "caravanserai") {
            caravanPart = Double(world.economy.buildings.level(province, caravan)) * 1_500.0
        }
        let fortPart = Double(world.provinces.fortLevel[p]) * 1_000.0
        let raw = base + popPart + terrainPart + foodPart + coastalPart + portPart + caravanPart + fortPart
        let total = Int((raw / 100.0).rounded()) * 100
        return SupplyLimitComponents(
            base: base,
            population: popPart,
            terrain: terrainPart,
            stapleFood: foodPart,
            coastal: coastalPart,
            port: portPart,
            caravanserai: caravanPart,
            fort: fortPart,
            roundingDelta: Double(total) - raw,
            total: total
        )
    }

    public static func supplyLimit(_ world: World, in province: ProvinceID) -> Int {
        supplyLimitComponents(world, in: province).total
    }

    /// Total soldiers of all armies currently standing in `province`.
    public static func soldiersInProvince(_ world: World, _ province: ProvinceID) -> Int {
        var total = 0
        for aid in world.military.armies(in: province) {
            total += world.military.armies.totalMen(of: aid)
        }
        return total
    }

    /// Monthly upkeep in ducats for a single regiment.
    public static func regimentUpkeep(_ world: World, _ regiment: Regiment) -> Double {
        let u = world.military.unit(regiment.type)
        let strengthRatio = Double(regiment.men) / Double(max(1, u.maxMen))
        let mult: Double
        switch regiment.origin {
        case .professional: mult = 1.0
        case .mercenary:    mult = ArmyModel.mercenaryUpkeepMultiplier
        case .levy:         mult = ArmyModel.levyUpkeepMultiplier
        }
        return u.upkeep * strengthRatio * mult * ArmyModel.upkeepScale
    }

    /// Monthly upkeep in ducats for an entire army.
    public static func armyUpkeep(_ world: World, _ army: ArmyID) -> Double {
        let i = Int(army.rawValue)
        guard i >= 0 && i < world.military.armies.count && world.military.armies.alive[i] else { return 0 }
        if world.military.armies.isRebel[i] { return 0 }
        var sum = 0.0
        for r in world.military.armies.regiments[i] {
            sum += regimentUpkeep(world, r)
        }
        return sum
    }

    /// Monthly military tick:
    /// 0. Recover wounded soldiers back into their home provinces' pops
    /// 1. Recompute fit manpower and available manpower (fit men minus serving)
    /// 2. Check province supply limits: apply attrition (deaths are dead) or reinforce from home province first
    /// 3. Deduct army upkeep from treasury and add to `lastMonthlyExpenses`
    /// 4. Check great vassal open revolts and clashes
    public static func runMonthly(_ world: inout World, date: GameDate, random: inout GameRandom) {
        let C = world.countries.count
        if world.military.manpower.count != C {
            world.military.resize(countries: C)
        }
        ensureProvinceManpower(&world)

        // 0. Return recovering wounded soldiers to their home provinces' pops.
        advanceWoundedRecovery(&world)

        // 1. Recompute fit manpower & commander cleanup for dead characters.
        let serving = servingMenByCountry(world)
        var ownedByCountry = [[ProvinceID]](repeating: [], count: C)
        for p in 0..<world.provinces.count {
            if let owner = world.provinces.owner[p] {
                ownedByCountry[owner.index].append(ProvinceID(p))
            }
        }
        for c in world.countries.ids {
            let comp = manpowerComponents(world, c, owned: ownedByCountry[c.index], serving: serving[c.index])
            world.military.maxManpower[c.index] = comp.maxManpower
            world.military.manpower[c.index] = comp.availableManpower
            world.military.lastAttritionLosses[c.index] = 0
        }
        for i in 0..<world.military.armies.count where world.military.armies.alive[i] {
            if let cmd = world.military.armies.commander[i], !world.people.characters.isAlive(cmd) {
                world.military.armies.commander[i] = nil
            }
        }

        // 2. Supply limit, attrition & reinforcement per province.
        var armiesByProvince: [ProvinceID: [ArmyID]] = [:]
        for i in 0..<world.military.armies.count where world.military.armies.alive[i] && world.military.armies.embarkedOnFleet[i] == nil {
            armiesByProvince[world.military.armies.province[i], default: []].append(ArmyID(Int32(i)))
        }

        var manpowerDirtyCountries = Set<CountryID>()
        for (pid, aids) in armiesByProvince.sorted(by: { $0.key.index < $1.key.index }) {
            let limit = supplyLimit(world, in: pid)
            var totalMen = 0
            for aid in aids { totalMen += world.military.armies.totalMen(of: aid) }

            if totalMen > limit {
                // Over supply limit: starvation & camp disease attrition. Attrition deaths are dead (0% wounded).
                let overRatio = Double(totalMen - limit) / Double(max(1, limit))
                let terrain = world.provinces.terrain[pid.index]
                let diseaseExtra = (terrain == .desert || terrain == .marsh) ? 0.01 : 0.0
                let rate = min(0.15, 0.02 + overRatio * 0.05 + diseaseExtra)

                for aid in aids {
                    let i = Int(aid.rawValue)
                    let owner = world.military.armies.owner[i]
                    let fallbackHome = world.countries.capital[owner.index] ?? pid
                    var surviving: [Regiment] = []
                    for var reg in world.military.armies.regiments[i] {
                        let lost = max(1, Int((Double(reg.men) * rate).rounded()))
                        let actualLost = min(reg.men, lost)
                        let clsLoss = reg.takeLosses(actualLost)
                        if !world.military.armies.isRebel[i] {
                            world.military.lastAttritionLosses[owner.index] += actualLost
                            if reg.origin != .mercenary {
                                let home = reg.homeProvince ?? fallbackHome
                                recordCasualties(
                                    &world,
                                    province: home,
                                    peasants: clsLoss.peasants,
                                    nobles: clsLoss.nobles,
                                    burghers: clsLoss.burghers,
                                    woundedRate: 0.0
                                )
                                manpowerDirtyCountries.insert(owner)
                            }
                        }
                        if reg.men > 0 {
                            surviving.append(reg)
                        }
                    }
                    if surviving.isEmpty {
                        world.military.armies.remove(aid)
                    } else {
                        world.military.armies.regiments[i] = surviving
                    }
                }
            } else {
                // Within supply limit: reinforce depleted regiments in friendly territory & recover morale.
                let provOwner = world.provinces.owner[pid.index]
                let isOccupied = world.provinces.occupiedBy[pid.index] != nil
                for aid in aids {
                    let i = Int(aid.rawValue)
                    guard world.military.armies.alive[i] else { continue }
                    if world.military.isInBattle(aid) { continue }
                    let owner = world.military.armies.owner[i]
                    let isFriendly = (provOwner == owner && !isOccupied) && !world.military.armies.isRebel[i]
                    for rIdx in world.military.armies.regiments[i].indices {
                        var reg = world.military.armies.regiments[i][rIdx]
                        let u = world.military.unit(reg.type)
                        let maxMorale = (u.morale + world.techEffects(owner, track: .military).landMorale)
                            * world.ages.armyMoraleMultiplier(for: owner)
                        reg.morale = min(maxMorale, reg.morale + 0.5)
                        if isFriendly && reg.men < u.maxMen {
                            let needed = u.maxMen - reg.men
                            let step = max(10, u.maxMen / 10)
                            let want = min(needed, step)
                            switch reg.origin {
                            case .professional:
                                let comp = manpowerComponents(world, owner)
                                let avail = min(Int(world.military.manpower[owner.index]), availableMenForCategory(u.category, in: comp))
                                let capAdd = min(want, avail)
                                if capAdd > 0 {
                                    let split = desiredClassSplit(category: u.category, origin: .professional, men: capAdd)
                                    let home = reg.homeProvince ?? pid
                                    let taken = drawMenFromProvinces(
                                        &world,
                                        country: owner,
                                        homeProvince: home,
                                        wantPeasants: split.peasants,
                                        wantNobles: split.nobles,
                                        wantBurghers: split.burghers
                                    )
                                    let added = taken.peasants + taken.nobles + taken.burghers
                                    if added > 0 {
                                        reg.men += added
                                        reg.nobleMen += taken.nobles
                                        reg.burgherMen += taken.burghers
                                        world.military.manpower[owner.index] = max(0, world.military.manpower[owner.index] - Double(added))
                                        manpowerDirtyCountries.insert(owner)
                                    }
                                }
                            case .mercenary:
                                let cost = u.cost * 0.1
                                if world.countries.treasury[owner.index] >= cost {
                                    reg.men += want
                                    world.countries.treasury[owner.index] -= cost
                                }
                            case .levy:
                                break
                            }
                        }
                        world.military.armies.regiments[i][rIdx] = reg
                    }
                }
            }
        }

        for cid in manpowerDirtyCountries.sorted(by: { $0.index < $1.index }) {
            refreshManpower(&world, cid)
        }

        // 3. Monthly army upkeep.
        var upkeep = Array(repeating: 0.0, count: C)
        for i in 0..<world.military.armies.count where world.military.armies.alive[i] && !world.military.armies.isRebel[i] {
            let c = world.military.armies.owner[i].index
            upkeep[c] += armyUpkeep(world, ArmyID(Int32(i)))
        }
        for c in 0..<C {
            world.countries.treasury[c] -= upkeep[c]
            world.military.lastArmyUpkeep[c] = upkeep[c]
            world.countries.lastMonthlyExpenses[c] += upkeep[c]
        }

        // 4. Great vassal open revolts & clashes.
        checkVassalRevolts(&world, date: date, random: &random)
        var rebelProvs = Set<ProvinceID>()
        // Armies of rebel factions fight in `RebelSystem` (Phase 12), not here.
        for i in 0..<world.military.armies.count where world.military.armies.alive[i] && world.military.armies.isRebel[i]
            && !world.unrest.isFactionArmy(i) {
            rebelProvs.insert(world.military.armies.province[i])
        }
        for p in rebelProvs.sorted(by: { $0.index < $1.index }) {
            resolveRebelClash(&world, in: p, date: date, random: &random)
        }
    }

    // MARK: - Great Vassal Open Revolts & Combat Power

    /// Combat strength of `army` combining regiment attack, defence, morale,
    /// commander Martial skill, Marshal bonus, and realm `Modifier.armyQuality`.
    public static func combatPower(_ world: World, _ army: ArmyID) -> Double {
        let i = Int(army.rawValue)
        guard i >= 0 && i < world.military.armies.count && world.military.armies.alive[i] else { return 0 }
        var raw = 0.0
        for reg in world.military.armies.regiments[i] {
            let u = world.military.unit(reg.type)
            let menK = Double(reg.men) / 1_000.0
            raw += menK * (u.attack + u.defence) * max(0.5, reg.morale)
        }
        let owner = world.military.armies.owner[i]
        var quality = 1.0
        if !world.military.armies.isRebel[i] {
            quality += world.government.modifier(owner, .armyQuality)
            if let m = world.countries.council[owner.index][CouncilSeat.marshal.rawValue],
               world.people.characters.isAlive(m) {
                quality += Double(world.people.characters.skill(m, .martial) - 5) * 0.01
            }
        }
        if let cmd = world.military.armies.commander[i], world.people.characters.isAlive(cmd) {
            quality += Double(world.people.characters.skill(cmd, .martial)) * 0.025
        }
        return raw * max(0.4, quality)
    }

    /// True if `vassal` is currently leading a rebel army in open revolt.
    public static func isRevolting(_ world: World, _ vassal: CharacterID) -> Bool {
        for i in 0..<world.military.armies.count where world.military.armies.alive[i] && world.military.armies.isRebel[i] {
            if world.military.armies.rebelLeader[i] == vassal { return true }
        }
        return false
    }

    /// Raises `vassal`'s held provinces (or `provinces`) in open armed rebellion against `country`.
    @discardableResult
    public static func triggerVassalRevolt(
        _ world: inout World,
        vassal: CharacterID,
        against country: CountryID,
        in provinces: [ProvinceID]? = nil,
        date: GameDate
    ) -> ArmyID? {
        guard !isRevolting(world, vassal), world.people.characters.isAlive(vassal) else { return nil }
        let held = provinces ?? VassalSystem.holdings(world, of: vassal)
        guard let seat = held.first else { return nil }

        var regs: [Regiment] = []
        for pid in held {
            let men = max(600, rawLevyMen(world, in: pid, for: country))
            deductMenFromPops(&world, in: pid, men: men)
            regs.append(contentsOf: buildLevyRegiments(world, country: country, province: pid, totalMen: men))
        }
        // Add the vassal's personal household guard so every revolt is a real threat.
        let cav = world.military.unit("cavalry")!
        regs.append(Regiment(type: cav.id, origin: .professional, men: cav.maxMen, morale: cav.morale))

        let vName = world.people.characters.fullName(vassal)
        let aid = world.military.armies.append(
            name: "\(vName)'s Revolt",
            owner: country,
            province: seat,
            commander: vassal,
            regiments: regs,
            isRebel: true,
            rebelLeader: vassal
        )
        world.people.record(
            date,
            country,
            "\(vName) raises banners in open revolt at \(world.provinces.name[seat.index])!"
        )
        return aid
    }

    public static func checkVassalRevolts(_ world: inout World, date: GameDate, random: inout GameRandom) {
        var vassalCountsByCountry: [[CharacterID: Int]] = Array(repeating: [:], count: world.countries.count)
        for p in 0..<world.provinces.count {
            if let c = world.provinces.owner[p], let h = world.provinces.holder[p] {
                vassalCountsByCountry[c.index][h, default: 0] += 1
            }
        }
        var revolting = Set<CharacterID>()
        for i in 0..<world.military.armies.count where world.military.armies.alive[i] && world.military.armies.isRebel[i] {
            if let l = world.military.armies.rebelLeader[i] {
                revolting.insert(l)
            }
        }
        for c in world.countries.ids {
            let counts = vassalCountsByCountry[c.index]
            guard !counts.isEmpty else { continue }
            let countryVassals = counts.keys.sorted {
                counts[$0]! != counts[$1]! ? counts[$0]! > counts[$1]! : $0.index < $1.index
            }
            for v in countryVassals {
                guard !revolting.contains(v) else { continue }
                let op = VassalSystem.opinionOfLiege(world, v, c)
                if op < ArmyModel.revoltOpinionBelow && random.unit() < ArmyModel.monthlyRevoltChance {
                    triggerVassalRevolt(&world, vassal: v, against: c, date: date)
                    revolting.insert(v)
                }
            }
        }
    }

    /// Resolves a clash when a loyal crown army and a rebel vassal army of the
    /// same country meet in `province`.
    public static func resolveRebelClash(
        _ world: inout World,
        in province: ProvinceID,
        date: GameDate,
        random: inout GameRandom
    ) {
        let here = world.military.armies(in: province)
        guard here.count >= 2 else { return }

        let rebels = here.filter {
            world.military.armies.isRebel[Int($0.rawValue)] && !world.unrest.isFactionArmy(Int($0.rawValue))
        }
        let loyals = here.filter { !world.military.armies.isRebel[Int($0.rawValue)] }
        guard let rebelId = rebels.first else { return }
        let rIdx = Int(rebelId.rawValue)
        let country = world.military.armies.owner[rIdx]
        let crownHere = loyals.filter { world.military.armies.owner[Int($0.rawValue)] == country }
        guard !crownHere.isEmpty else { return }

        let rebelPower = rebels.reduce(0.0) { $0 + combatPower(world, $1) }
        let crownPower = crownHere.reduce(0.0) { $0 + combatPower(world, $1) }
        let roll = 0.9 + random.unit() * 0.2
        let pName = world.provinces.name[province.index]
        let leader = world.military.armies.rebelLeader[rIdx]
        let leaderName = leader.map { world.people.characters.fullName($0) } ?? "The rebel lord"

        if crownPower * roll >= rebelPower {
            // Crown crushes the rebellion.
            let lossRatio = min(0.35, 0.15 * (rebelPower / max(1.0, crownPower)))
            for cid in crownHere {
                applyCasualtyRatio(&world, army: cid, ratio: lossRatio, woundedRate: ArmyModel.woundedShareVictory)
            }
            for rid in rebels where world.military.armies.owner[Int(rid.rawValue)] == country {
                applyCasualtyRatio(&world, army: rid, ratio: 0.30, woundedRate: 0.0)
                disband(&world, army: rid)
            }
            if let v = leader {
                for held in VassalSystem.holdings(world, of: v) {
                    VassalSystem.revoke(&world, held, date: date, justified: true)
                }
                world.people.characters.favour[v.index] = -100
            }
            world.people.record(date, country, "\(leaderName)'s rebellion is crushed at \(pName); their lands are forfeited to the crown.")
        } else {
            // Rebels drive back the royal army.
            let lossRatio = min(0.35, 0.15 * (crownPower / max(1.0, rebelPower)))
            for rid in rebels where world.military.armies.owner[Int(rid.rawValue)] == country {
                applyCasualtyRatio(&world, army: rid, ratio: lossRatio, woundedRate: ArmyModel.woundedShareVictory)
            }
            let retreatTarget = world.countries.capital[country.index]
                ?? world.provinces.neighbors[province.index].first
                ?? province
            for cid in crownHere {
                applyCasualtyRatio(&world, army: cid, ratio: 0.25, woundedRate: ArmyModel.woundedShareDefeat)
                let cIdx = Int(cid.rawValue)
                if world.military.armies.alive[cIdx] && retreatTarget != province {
                    world.military.armies.province[cIdx] = retreatTarget
                    world.military.armies.path[cIdx].removeAll()
                }
            }
            world.people.record(date, country, "\(leaderName)'s rebels rout the royal army at \(pName).")
        }
        refreshManpower(&world, country)
    }

    static func applyCasualtyRatio(_ world: inout World, army: ArmyID, ratio: Double, woundedRate: Double = ArmyModel.woundedShareVictory) {
        let i = Int(army.rawValue)
        guard i >= 0 && i < world.military.armies.count && world.military.armies.alive[i] else { return }
        let owner = world.military.armies.owner[i]
        let fallbackHome = world.countries.capital[owner.index] ?? world.military.armies.province[i]
        var surviving: [Regiment] = []
        for var reg in world.military.armies.regiments[i] {
            let lost = Int((Double(reg.men) * ratio).rounded())
            let clsLoss = reg.takeLosses(lost)
            if reg.origin != .mercenary {
                let home = reg.homeProvince ?? fallbackHome
                recordCasualties(
                    &world,
                    province: home,
                    peasants: clsLoss.peasants,
                    nobles: clsLoss.nobles,
                    burghers: clsLoss.burghers,
                    woundedRate: woundedRate
                )
            }
            if reg.men > 0 {
                surviving.append(reg)
            }
        }
        if surviving.isEmpty {
            world.military.armies.remove(army)
        } else {
            world.military.armies.regiments[i] = surviving
        }
    }

    // MARK: - AI

    /// Monthly military AI for computer-controlled realms:
    /// 1. Assigns the best available commander to un-led armies
    /// 2. Marches crown armies (raising levies if needed) to crush vassal revolts
    /// 3. Disbands idle levies at peace and spreads over-stacked armies
    /// 4. Recruits affordable standing regiments when manpower and budget allow
    public static func runAI(_ world: inout World, month: Int, date: GameDate) {
        let C = world.countries.count
        let P = world.provinces.count
        var crownArmiesByCountry = [[ArmyID]](repeating: [], count: C)
        var rebelArmiesByCountry = [[ArmyID]](repeating: [], count: C)
        var levyMenByCountry = [Int](repeating: 0, count: C)
        var totalMenByCountry = [Int](repeating: 0, count: C)
        var soldiersInProv = [Int](repeating: 0, count: P)

        for idx in 0..<world.military.armies.count {
            guard world.military.armies.alive[idx] else { continue }
            let aid = ArmyID(Int32(idx))
            let men = world.military.armies.totalMen(of: aid)
            let prov = world.military.armies.province[idx]
            if prov.index < P {
                soldiersInProv[prov.index] += men
            }
            let owner = world.military.armies.owner[idx]
            guard owner.index < C else { continue }
            if world.military.armies.isRebel[idx] {
                rebelArmiesByCountry[owner.index].append(aid)
            } else {
                crownArmiesByCountry[owner.index].append(aid)
                totalMenByCountry[owner.index] += men
                for r in world.military.armies.regiments[idx] where r.origin == .levy {
                    levyMenByCountry[owner.index] += r.men
                }
            }
        }

        var aliveCharsByCourt = [[CharacterID]](repeating: [], count: C)
        let ch = world.people.characters
        for i in 0..<ch.count where ch.death[i] == nil {
            if let court = ch.court[i], court.index < C {
                aliveCharsByCourt[court.index].append(CharacterID(i))
            }
        }

        // Soldier counts per province go stale when an AI disbands levies or
        // recruits; recount before the next use so results match a live count.
        var soldiersDirty = false
        func recountSoldiers() {
            soldiersInProv = [Int](repeating: 0, count: P)
            for idx in 0..<world.military.armies.count where world.military.armies.alive[idx] {
                let prov = world.military.armies.province[idx]
                if prov.index < P {
                    soldiersInProv[prov.index] += world.military.armies.totalMen(of: ArmyID(Int32(idx)))
                }
            }
            soldiersDirty = false
        }

        var atWarCountries = Set<CountryID>()
        for w in world.diplomacy.wars {
            atWarCountries.formUnion(w.attackers)
            atWarCountries.formUnion(w.defenders)
        }

        for c in world.countries.ids where !world.humanCountries.contains(c) {
            var crownArmies = crownArmiesByCountry[c.index]
            let rebelArmies = rebelArmiesByCountry[c.index]

            // 1. Assign commanders to un-commanded armies.
            if crownArmies.contains(where: { world.military.armies.commander[Int($0.rawValue)] == nil }) {
                let rebelLeaders = Set(rebelArmies.compactMap { world.military.armies.rebelLeader[Int($0.rawValue)] })
                let candidates = commanderCandidates(
                    world,
                    c,
                    date: date,
                    courtPool: aliveCharsByCourt[c.index],
                    rebelLeaders: rebelLeaders
                )
                let used: Set<CharacterID> = Set(
                    crownArmies.compactMap { world.military.armies.commander[Int($0.rawValue)] }
                )
                var free = candidates.filter { !used.contains($0) }
                for aid in crownArmies where world.military.armies.commander[Int(aid.rawValue)] == nil {
                    guard let best = free.first else { break }
                    free.removeFirst()
                    assignCommander(&world, army: aid, commander: best)
                }
            }

            // 2. Crush active vassal revolts.
            if let firstRebel = rebelArmies.first {
                let rebelProv = world.military.armies.province[Int(firstRebel.rawValue)]
                let rebelMen = world.military.armies.totalMen(of: firstRebel)
                if totalMenByCountry[c.index] < Int(Double(rebelMen) * 1.3) {
                    raiseAllLevies(&world, c)
                    soldiersDirty = true
                }
                for aid in world.military.armies(of: c) {
                    let idx = Int(aid.rawValue)
                    if world.military.armies.path[idx].isEmpty && world.military.armies.province[idx] != rebelProv {
                        orderMove(&world, army: aid, to: rebelProv)
                    }
                }
                continue
            }

            // 3. At peace with no revolts: disband raised levies, merge co-located idle stacks, and spread if over supply.
            if !atWarCountries.contains(c) && levyMenByCountry[c.index] > 0 {
                disbandLevies(&world, of: c)
                crownArmies = crownArmies.filter { world.military.armies.alive[Int($0.rawValue)] }
                soldiersDirty = true
            }

            if !atWarCountries.contains(c) && crownArmies.count > 1 {
                var firstIdleInProv: [ProvinceID: ArmyID] = [:]
                for aid in crownArmies {
                    let idx = Int(aid.rawValue)
                    guard world.military.armies.alive[idx], world.military.armies.path[idx].isEmpty else { continue }
                    let p = world.military.armies.province[idx]
                    if let anchor = firstIdleInProv[p] {
                        _ = mergeArmiesInProvince(&world, into: anchor)
                    } else {
                        firstIdleInProv[p] = aid
                    }
                }
                crownArmies = crownArmies.filter { world.military.armies.alive[Int($0.rawValue)] }
            }

            if soldiersDirty { recountSoldiers() }
            for aid in crownArmies {
                let idx = Int(aid.rawValue)
                guard world.military.armies.alive[idx], world.military.armies.path[idx].isEmpty else { continue }
                let prov = world.military.armies.province[idx]
                if soldiersInProv[prov.index] > supplyLimit(world, in: prov) {
                    let myMen = world.military.armies.totalMen(of: aid)
                    if let nb = world.provinces.neighbors[prov.index].first(where: {
                        world.provinces.owner[$0.index] == c
                            && soldiersInProv[$0.index] + myMen <= supplyLimit(world, in: $0)
                    }) {
                        // A marching army still counts where it stands (as before).
                        orderMove(&world, army: aid, to: nb)
                    }
                }
            }

            // 3b. Historical defend_province garrisoning: keep an idle standing army stationed in key defensive province
            let isFree = AIGoalSystem.isFreeMode(for: c, in: world)
            let defendProvs = isFree ? [] : AIGoalSystem.activeDefendProvinces(for: c, date: date, in: world)
            if !atWarCountries.contains(c), let defProv = defendProvs.first(where: { world.provinces.owner[$0.index] == c }) {
                if soldiersDirty { recountSoldiers() }
                let alreadyDefending = crownArmies.contains {
                    let i = Int($0.rawValue)
                    return world.military.armies.alive[i] && world.military.armies.province[i] == defProv
                }
                if !alreadyDefending, let anchor = crownArmies.first(where: {
                    let i = Int($0.rawValue)
                    return world.military.armies.alive[i] && world.military.armies.path[i].isEmpty
                }) {
                    let myMen = world.military.armies.totalMen(of: anchor)
                    if soldiersInProv[defProv.index] + myMen <= supplyLimit(world, in: defProv) {
                        _ = orderMove(&world, army: anchor, to: defProv)
                    }
                }
            }

            // 4. Periodic recruitment of standing regiments & mercenary hiring (Phase 20.5).
            let buildFocus = isFree ? nil : AIGoalSystem.activeBuildFocus(for: c, date: date, in: world)
            let traits = AIGoalSystem.traitProfile(for: c, in: world)
            let income = max(1.0, world.countries.lastMonthlyIncome[c.index])
            let expenses = world.countries.lastMonthlyExpenses[c.index]
            let surplus = income - expenses
            let treasury = world.countries.treasury[c.index]
            let atWar = !world.diplomacy.activeWars(for: c).isEmpty
            let rich = treasury > max(200.0, income * 15.0)
            let superRich = treasury > max(600.0, income * ArmyModel.richTreasuryMonths)
            let wantFastRecruit = (buildFocus == .army) || !defendProvs.isEmpty || (isFree && traits.warMultiplier >= 1.15)
            let recruitTurn = rich || atWar || (wantFastRecruit ? ((c.index + month) % 3 == 0) : (c.index % 6 == month % 6))
            guard recruitTurn else { continue }
            let reserve = max(60.0, income * (buildFocus == .army ? 4.0 : 6.0))
            guard let cap = world.countries.capital[c.index],
                  world.provinces.owner[cap.index] == c else { continue }

            let standingRatio: Double
            if superRich {
                standingRatio = 1.0
            } else if rich || buildFocus == .army || !defendProvs.isEmpty {
                standingRatio = 0.85
            } else {
                standingRatio = 0.65
            }
            let targetStanding = Int((world.military.maxManpower[c.index] * standingRatio).rounded())
            let unlocked = availableUnits(world, for: c)

            // 4a. Recruit standing professional regiments (up to 3/month when rich).
            if (surplus > 1.0 || rich) && world.countries.treasury[c.index] > reserve && world.military.manpower[c.index] >= 2_000 {
                let maxRecruits = superRich ? 3 : (rich ? 2 : 1)
                for _ in 0..<maxRecruits {
                    guard world.military.totalMen(of: c) < targetStanding,
                          world.countries.treasury[c.index] > reserve,
                          world.military.manpower[c.index] >= 1_500 else { break }
                    var totalRegs = 0
                    var artRegs = 0
                    for aid in world.military.armies(of: c) {
                        for r in world.military.armies.regiments[Int(aid.rawValue)] {
                            totalRegs += 1
                            if world.military.unit(r.type).category == .artillery { artRegs += 1 }
                        }
                    }
                    let wantArtillery = totalRegs >= 4 && Double(artRegs) / Double(max(1, totalRegs)) < 0.14
                        && world.countries.treasury[c.index] > reserve + 60.0
                    let pool = unlocked.filter { wantArtillery ? $0.category == .artillery : $0.category != .artillery }
                    let affordable = (pool.isEmpty ? unlocked.filter { $0.category != .artillery } : pool)
                        .filter { recruitRefusal(world, c, in: cap, unit: $0.id) == nil }
                    guard let chosen = affordable.max(by: { ($0.attack + $0.defence) < ($1.attack + $1.defence) }) else { break }
                    if soldiersDirty { recountSoldiers() }
                    var recProv = cap
                    if soldiersInProv[cap.index] + chosen.maxMen > supplyLimit(world, in: cap) {
                        if let alt = world.provinces(ownedBy: c).first(where: {
                            soldiersInProv[$0.index] + chosen.maxMen <= supplyLimit(world, in: $0)
                        }) {
                            recProv = alt
                        } else {
                            break
                        }
                    }
                    let existingArmy = world.military.armies(of: c).first {
                        world.military.armies.alive[Int($0.rawValue)]
                            && world.military.armies.province[Int($0.rawValue)] == recProv
                    }
                    if case .success = recruitProfessional(&world, c, in: recProv, unit: chosen.id, intoArmy: existingArmy) {
                        soldiersDirty = true
                    } else {
                        break
                    }
                }
            }

            // 4b. Hire mercenaries during war (when manpower is low or under target) or when super-rich.
            let needMercs = (atWar && (world.military.totalMen(of: c) < targetStanding || world.military.manpower[c.index] < world.military.maxManpower[c.index] * 0.35))
                || (superRich && world.military.totalMen(of: c) < targetStanding + mercenaryLimit(world, c) / 2)
            if needMercs && world.countries.treasury[c.index] > max(120.0, reserve) {
                let mercHires = superRich ? 2 : 1
                let mercPool = unlocked.filter { $0.category != .artillery }
                if let mercUnit = mercPool.max(by: { ($0.attack + $0.defence) < ($1.attack + $1.defence) }) {
                    for _ in 0..<mercHires {
                        let mCost = mercenaryCost(world, c, mercUnit.id)
                        guard world.countries.treasury[c.index] - mCost > reserve * 0.5 else { break }
                        let existingCapArmy = world.military.armies(of: c).first {
                            world.military.armies.alive[Int($0.rawValue)]
                                && world.military.armies.province[Int($0.rawValue)] == cap
                        }
                        if case .success = hireMercenary(&world, c, in: cap, unit: mercUnit.id, intoArmy: existingCapArmy) {
                            soldiersDirty = true
                        } else {
                            break
                        }
                    }
                }
            } else if !atWar && surplus < -2.0 && world.countries.treasury[c.index] < max(150.0, income * 8.0) {
                // Trim mercenary contracts in peacetime if running a sustained deficit.
                for aid in world.military.armies(of: c) {
                    let a = Int(aid.rawValue)
                    guard world.military.armies.alive[a], !world.military.isInBattle(aid) else { continue }
                    let before = world.military.armies.regiments[a].count
                    world.military.armies.regiments[a].removeAll { $0.origin == .mercenary }
                    if world.military.armies.regiments[a].count != before {
                        if world.military.armies.regiments[a].isEmpty {
                            world.military.armies.alive[a] = false
                        }
                        soldiersDirty = true
                        break
                    }
                }
            }
        }
    }
}
