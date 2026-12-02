/// Ordering, building and paying for buildings; and a simple AI that builds
/// for computer-run countries.
public enum BuildingSystem {
    /// Yearly upkeep per level paid by the state, as a share of the level-1
    /// cost. Workshops, farms and mines are run by their owners (no upkeep);
    /// the first fort level is a local lord's castle (free).
    public static func upkeepShare(_ category: BuildingCategory) -> Double {
        switch category {
        case .production: return 0
        case .trade, .religion: return 0.02
        case .military: return 0.01
        }
    }

    /// Ducats a year the owner pays for this many levels of a building.
    public static func yearlyUpkeep(_ type: BuildingType, levels: Int) -> Double {
        let paid = type.effect == .fort ? max(0, levels - 1) : levels
        return Double(paid) * type.cost * upkeepShare(type.category)
    }

    public enum Refusal: Equatable, Hashable, Sendable {
        case notOwner, maxLevel, noSlots, alreadyBuilding, needsCoast, wrongGood, wrongTerrain, wrongReligion, cannotAfford
        case techLocked(track: TechTrack, required: Int)

        public var reason: String {
            switch self {
            case .notOwner: return "Not your province"
            case .maxLevel: return "Already at level 5"
            case .noSlots: return "No free building slots"
            case .alreadyBuilding: return "Already being built"
            case .needsCoast: return "Needs a coast"
            case .wrongGood: return "Needs a matching trade good"
            case .wrongTerrain: return "Wrong terrain"
            case .wrongReligion: return "Wrong religion"
            case .cannotAfford: return "Not enough ducats"
            case .techLocked(let track, let req): return "Requires \(track.displayName) Tech \(req)"
            }
        }
    }

    /// Building slots: 4 + 2 × development, +2 on the coast, +2 in a market town.
    public static func slots(_ world: World, _ p: ProvinceID) -> Int {
        let isMarketTown = world.economy.markets.centre.contains(p)
        return 4 + 2 * world.provinces.development[p.index]
            + (world.provinces.isCoastal[p.index] ? 2 : 0) + (isMarketTown ? 2 : 0)
    }

    /// The level the next construction would reach.
    public static func nextLevel(_ world: World, _ p: ProvinceID, _ t: BuildingTypeID) -> Int {
        world.economy.buildings.level(p, t) + 1
    }

    /// Ducats plus the current market price of the materials.
    public static func cost(_ world: World, _ p: ProvinceID, _ t: BuildingTypeID) -> Double {
        let type = world.economy.buildingTypes[t.index]
        var total = type.ducats(forLevel: nextLevel(world, p, t))
        if let m = world.market(of: p) {
            for (g, amount) in type.materials {
                total += amount * world.economy.markets.price(m, g)
            }
        }
        if let owner = world.provinces.owner[p.index] {
            total *= (1 + world.countries.inflation[owner.index]) * max(0.5, 1 + world.government.modifier(owner, .buildCost))
        }
        return total
    }

    /// Why the country can't build this here, or nil if it can. Pass
    /// `checkMoney: false` to ask only about the province.
    public static func refusal(_ world: World, _ country: CountryID, _ p: ProvinceID, _ t: BuildingTypeID,
                               checkMoney: Bool = true) -> Refusal? {
        let eco = world.economy
        let type = eco.buildingTypes[t.index]
        if world.provinces.owner[p.index] != country { return .notOwner }
        if eco.buildings.construction(p, t) != nil { return .alreadyBuilding }
        if eco.buildings.level(p, t) >= BuildingType.maxLevel { return .maxLevel }
        let next = nextLevel(world, p, t)
        if type.effect == .fort {
            let maxFort = world.techEffects(country, track: .military).maxFort
            if next > maxFort {
                let req = world.techRules.tracks[safe: TechTrack.military.rawValue]?
                    .first(where: { $0.effects.maxFort >= next })?.level ?? (next * 4 - 4)
                return .techLocked(track: .military, required: req)
            }
        } else {
            let maxBldg = world.techEffects(country, track: .administrative).maxBuilding
            if next > maxBldg {
                let req = world.techRules.tracks[safe: TechTrack.administrative.rawValue]?
                    .first(where: { $0.effects.maxBuilding >= next })?.level ?? (next == 4 ? 6 : 12)
                return .techLocked(track: .administrative, required: req)
            }
        }
        if type.requiresCoast && !world.provinces.isCoastal[p.index] { return .needsCoast }
        if !type.requiresGoods.isEmpty && !type.requiresGoods.contains(world.tradeGood(of: p)) { return .wrongGood }
        if !type.requiresTerrain.isEmpty && !type.requiresTerrain.contains(world.provinces.terrain[p.index]) { return .wrongTerrain }
        if let family = type.requiresFamily, world.provinces.religion[p.index].family != family { return .wrongReligion }
        if eco.buildings.slotsUsed(p) >= slots(world, p) { return .noSlots }
        if checkMoney && world.countries.treasury[country.index] < cost(world, p, t) { return .cannotAfford }
        return nil
    }

    /// Pays and starts building. Materials are bought from the province's
    /// market (they raise next month's demand there).
    @discardableResult
    public static func start(_ world: inout World, _ country: CountryID, _ p: ProvinceID, _ t: BuildingTypeID) -> Refusal? {
        if let r = refusal(world, country, p, t) { return r }
        let type = world.economy.buildingTypes[t.index]
        let level = nextLevel(world, p, t)
        world.countries.treasury[country.index] -= cost(world, p, t)
        if let m = world.market(of: p) {
            for (g, amount) in type.materials {
                world.economy.markets.pendingDemand[world.economy.markets.slot(m, g)] += amount
            }
        }
        let months = type.months(forLevel: level)
        world.economy.buildings.constructions.append(
            Construction(province: p, type: t, level: level, monthsLeft: months, totalMonths: months))
        return nil
    }

    /// Monthly: progress constructions, pay upkeep.
    public static func runMonthly(_ world: inout World) {
        var finished: [Construction] = []
        var still: [Construction] = []
        for var c in world.economy.buildings.constructions {
            // A province that changed hands stops the work.
            c.monthsLeft -= 1
            if c.monthsLeft <= 0 { finished.append(c) } else { still.append(c) }
        }
        world.economy.buildings.constructions = still
        for c in finished {
            world.economy.buildings.setLevel(c.province, c.type, c.level)
            if world.economy.buildingTypes[c.type.index].effect == .fort {
                world.provinces.fortLevel[c.province.index] = c.level
            }
        }

        let eco = world.economy
        let T = eco.buildings.typeCount
        var upkeep = Array(repeating: 0.0, count: world.countries.count)
        for p in 0..<world.provinces.count {
            guard let owner = world.provinces.owner[p] else { continue }
            for t in 0..<T {
                let l = eco.buildings.level[p * T + t]
                if l > 0 {
                    upkeep[owner.index] += yearlyUpkeep(eco.buildingTypes[t], levels: l) / 12
                }
            }
        }
        for c in 0..<world.countries.count {
            world.countries.treasury[c] -= upkeep[c]
            world.countries.lastUpkeep[c] = upkeep[c]
            world.countries.lastMonthlyExpenses[c] = upkeep[c]
        }
    }

    // MARK: - AI

    /// Each quarter a third of the computer-run countries consider building
    /// or upgrading buildings (including levels 4 and 5 when tech unlocks them).
    public static func runAI(_ world: inout World, month: Int, date: GameDate = Scenario1453.startDate) {
        let baseReserveMonths = 4.0
        for c in world.countries.ids where c.index % 3 == month % 3 && !world.humanCountries.contains(c) {
            let isFree = AIGoalSystem.isFreeMode(for: c, in: world)
            let buildFocus = isFree ? nil : AIGoalSystem.activeBuildFocus(for: c, date: date, in: world)
            let defendProvs = isFree ? [] : Set(AIGoalSystem.activeDefendProvinces(for: c, date: date, in: world))
            let traits = AIGoalSystem.traitProfile(for: c, in: world)

            var reserveMonths = baseReserveMonths
            if buildFocus == .economy {
                reserveMonths = 3.0
            } else if isFree {
                reserveMonths = max(2.5, baseReserveMonths / traits.economyWeight)
            }
            let income = max(1.0, world.countries.lastMonthlyIncome[c.index])
            let reserve = max(25.0, income * reserveMonths)
            let treasury = world.countries.treasury[c.index]
            guard treasury > reserve else { continue }

            let allOwned = world.provinces(ownedBy: c)
            guard !allOwned.isEmpty else { continue }

            let rich = treasury > max(200.0, income * 15.0)
            let superRich = treasury > max(600.0, income * ArmyModel.richTreasuryMonths)
            let builds: Int
            if superRich {
                builds = min(8, max(4, allOwned.count / 8))
            } else if rich {
                builds = min(4, max(2, allOwned.count / 12))
            } else {
                builds = 1
            }
            let payback = superRich ? 85.0 : (rich ? 38.0 : 18.0)
            let maxInspect = superRich ? 40 : (rich ? 24 : (buildFocus == .economy ? 14 : 10))
            let sortedOwned = allOwned.sorted {
                let a = world.provinces.production[$0.index] + Double(world.provinces.development[$0.index]) * 2.0
                let b = world.provinces.production[$1.index] + Double(world.provinces.development[$1.index]) * 2.0
                return a != b ? a > b : $0.index < $1.index
            }
            // Rotate inspection window across large empires so provinces beyond the top few get developed too.
            let offset = sortedOwned.count > maxInspect ? ((date.year * 4 + month / 3) * (maxInspect / 2)) % sortedOwned.count : 0
            var inspected: [ProvinceID] = []
            inspected.reserveCapacity(min(maxInspect, sortedOwned.count))
            for k in 0..<min(maxInspect, sortedOwned.count) {
                inspected.append(sortedOwned[(offset + k) % sortedOwned.count])
            }

            for _ in 0..<builds {
                guard world.countries.treasury[c.index] > reserve else { break }
                var best: (score: Double, p: ProvinceID, t: BuildingTypeID)?
                for p in inspected {
                    for t in world.economy.buildingTypes.indices.map(BuildingTypeID.init) {
                        guard refusal(world, c, p, t) == nil else { continue }
                        let cost = cost(world, p, t)
                        guard world.countries.treasury[c.index] - cost > reserve else { continue }
                        var gain = yearlyGain(world, p, t)
                        let next = nextLevel(world, p, t)
                        let eff = world.economy.buildingTypes[t.index].effect
                        if case .fort = eff, defendProvs.contains(p) {
                            gain *= 2.5
                        } else if buildFocus == .economy {
                            switch eff {
                            case .staple, .trade, .fish, .workshop, .crafts, .tax, .routes:
                                gain *= 1.35
                            default:
                                break
                            }
                        } else if isFree && traits.economyWeight > 1.1 {
                            switch eff {
                            case .staple, .trade, .fish, .workshop, .crafts, .tax, .routes:
                                gain *= traits.economyWeight
                            default:
                                break
                            }
                        }
                        // Phase 20.5: Encourage upgrading to levels 4 and 5 once tech unlocks them,
                        // and value military/learning infrastructure when rich.
                        if next >= 4 && rich {
                            gain *= superRich ? 2.2 : 1.5
                        }
                        if rich {
                            switch eff {
                            case .learning, .manpower, .fort, .mood, .routes:
                                gain *= 1.4
                            default:
                                break
                            }
                        }
                        let score = gain / max(1.0, cost)
                        if score > 1.0 / payback, best == nil || score > best!.score {
                            best = (score, p, t)
                        }
                    }
                }
                if let b = best {
                    start(&world, c, b.p, b.t)
                } else {
                    break
                }
            }
        }
    }

    /// Rough ducats a year the owner gains from one more level (tax only,
    /// minus upkeep), plus small fixed values for buildings whose worth
    /// shows up later (forts, barracks, temples, colleges).
    public static func yearlyGain(_ world: World, _ p: ProvinceID, _ t: BuildingTypeID) -> Double {
        let eco = world.economy
        let type = eco.buildingTypes[t.index]
        let current = eco.buildings.level(p, t)
        let upkeep = yearlyUpkeep(type, levels: current + 1) - yearlyUpkeep(type, levels: current)
        let prov = world.provinces
        let range = eco.producers.range(for: p)
        func producerValue(_ match: (Int) -> Bool) -> Double {
            range.filter(match).reduce(0) { $0 + eco.producers.value[$1] * 12 }
        }
        let fish = eco.goods.id(forKey: "fish")
        var gain: Double
        switch type.effect {
        case .staple(let x):
            gain = producerValue { eco.producers.isStaple[$0] } * x * MarketModel.taxRaw
        case .trade(let x):
            gain = producerValue { !eco.producers.isStaple[$0] && eco.producers.good[$0] != fish } * x * MarketModel.taxRaw
        case .fish(let x):
            gain = producerValue { eco.producers.good[$0] == fish } * x * MarketModel.taxRaw
        case .workshop(let r):
            guard let m = world.market(of: p) else { return 0 }
            let recipe = eco.recipes[r]
            var unitCost = 0.0
            for input in recipe.inputs { unitCost += eco.markets.price(m, input.0) * input.1 }
            let margin = eco.markets.price(m, recipe.output) - unitCost
            // Only worth it while the market is short of the good.
            let i = eco.markets.slot(m, recipe.output)
            let shortage = eco.markets.demand[i] > eco.markets.supply[i] * 1.05 ? 1.0 : 0.2
            gain = Economy.jobsPerLevel * recipe.perThousand * max(0, margin) * MarketModel.taxCraft * shortage
        case .crafts(let x):
            gain = (0..<eco.buildings.typeCount).reduce(0) { $0 + eco.workshopValue[p.index * eco.buildings.typeCount + $1] * 12 }
                * x * MarketModel.taxCraft
        case .tax(let x):
            gain = prov.baseTax[p.index] * x
        case .learning:
            gain = type.cost / 10
        case .mood, .fort, .manpower, .ships, .routes:
            gain = type.cost / 25
        }
        return gain - upkeep
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
