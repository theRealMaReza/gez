import Foundation

// Phase 27: Deterministic builder that inserts one or more custom nations into
// a freshly loaded 1453 `World`, keeping every struct-of-arrays table, province
// owner, core, army, fleet, ruling system, mission tree, and character gene
// buffer completely consistent.

public enum CustomNationBuilder {

    /// Appends bare country slots (and resizes all country-indexed tables) for
    /// `designs` before `SaveSnapshot.restore` overwrites all state arrays.
    public static func appendEmptySlots(for designs: [CustomNationDesign], to world: inout World) {
        guard !designs.isEmpty else { return }
        for design in designs {
            let tag = design.tag.isEmpty
                ? CustomNationValidator.nextAvailableTag(in: world)
                : design.tag
            let cid = world.countries.add(
                tag: tag,
                name: design.name,
                color: design.mapColor,
                government: design.government,
                religion: design.religion,
                treasury: 50
            )
            world.countries.adjective[cid.index] = design.adjective.isEmpty ? design.name : design.adjective
            world.countries.rankOverride[cid.index] = design.rank
        }
        growCountryTables(in: &world)
    }

    /// Grows every country-indexed subsystem table to `world.countries.count`
    /// without clearing any existing 1453 country's state.
    public static func growCountryTables(in world: inout World) {
        let n = world.countries.count
        world.government.resize(countries: n)
        world.military.grow(toCountries: n)
        world.navy.grow(toCountries: n)
        world.diplomacy.grow(toCountries: n)
        while world.faith.holySiteCountHeld.count < n {
            world.faith.holySiteCountHeld.append(0)
        }
        world.unrest.resize(provinces: world.provinces.count, countries: n)
        world.tech.resize(
            countries: n,
            provinces: world.provinces.count,
            institutions: world.techRules.institutions.count
        )
        world.events.resize(countries: n)
        world.eventRules.rebuildIndexes(countryCount: n)
        world.tradeAuto.resize(countries: n)
        world.ai.resize(countries: n)
        world.rulings.resize(countries: n)
        world.missions.resize(countries: n)
        world.intrigue.resize(countries: n)
        world.greatPowers.resize(countries: n)
        world.ages.resize(countries: n)
    }

    /// Validates and applies `designs` onto `world` deterministically.
    /// Returns the created `CountryID`s in the same order as `designs`.
    @discardableResult
    public static func apply(
        _ designs: [CustomNationDesign],
        to world: inout World,
        date: GameDate = Scenario1453.startDate
    ) throws -> [CountryID] {
        guard !designs.isEmpty else {
            world.customNations = []
            world.customNationWithinBudget = true
            return []
        }

        // 1. Resolve tags and validate every design against the base world & peers.
        var normalized: [CustomNationDesign] = []
        var usedTags = Set<String>()
        var allWithinBudget = true

        for var design in designs {
            if design.tag.isEmpty {
                design.tag = CustomNationValidator.nextAvailableTag(in: world, usedTags: usedTags)
            }
            let errors = CustomNationValidator.validate(design, in: world, existingDesigns: normalized)
            if let first = errors.first {
                throw first
            }
            let breakdown = CustomNationBudget.calculate(design, in: world)
            if !breakdown.isAchievementEligible {
                allWithinBudget = false
            }
            usedTags.insert(design.tag)
            normalized.append(design)
        }

        // Snapshot capital previous owners & regional tech BEFORE mutating provinces.
        var capitalPrevOwners: [CountryID?] = []
        var baselineTechs: [(admin: Int, dip: Int, mil: Int)] = []
        for design in normalized {
            let capIdx = design.capitalProvinceIndex
            capitalPrevOwners.append(world.provinces.owner[capIdx])
            baselineTechs.append(CustomNationBudget.regionalBaselineTech(for: design, in: world))
        }

        // 2. Append countries and grow every country-indexed table.
        var createdIDs: [CountryID] = []
        for design in normalized {
            let cid = world.countries.add(
                tag: design.tag,
                name: design.name,
                color: design.mapColor,
                government: design.government,
                religion: design.religion,
                treasury: 50
            )
            world.countries.adjective[cid.index] = design.adjective.isEmpty ? design.name : design.adjective
            world.countries.rankOverride[cid.index] = design.rank
            createdIDs.append(cid)
        }
        growCountryTables(in: &world)

        // Ensure gene table is aligned with character table before adding custom characters.
        if world.people.genes.count < world.people.characters.count {
            world.people.genes.resizeNeutral(world.people.characters.count)
        }

        var displacedCountries = Set<CountryID>()
        var takenProvinces = Set<ProvinceID>()

        // 3. Configure identity, land, pops, tech, government, characters, and mission tree.
        for (idx, design) in normalized.enumerated() {
            let cid = createdIDs[idx]
            let ci = cid.index
            let capID = ProvinceID(design.capitalProvinceIndex)
            let cultureID = world.cultures.id(forKey: design.cultureKey) ?? CultureID(0)
            let cultureFamily = world.cultures.family[cultureID.index]
            let langID: LanguageID
            if !design.courtLanguageKey.isEmpty, let explicit = world.languages.id(forKey: design.courtLanguageKey) {
                langID = explicit
            } else {
                langID = world.cultures.language[cultureID.index]
            }

            world.countries.primaryCulture[ci] = cultureID
            world.countries.courtLanguage[ci] = langID
            world.countries.capital[ci] = capID
            world.countries.succession[ci] = defaultSuccession(for: design.government)

            // Transfer picked provinces cleanly.
            var totalDev = 0
            for pIdx in design.provinceIndices {
                let pid = ProvinceID(pIdx)
                if let oldOwner = world.provinces.owner[pIdx], oldOwner != cid {
                    displacedCountries.insert(oldOwner)
                    // Owner's pick: displaced owners lose cores on taken provinces (no Day-1 grudge).
                    world.provinces.cores[pIdx].remove(oldOwner)
                    world.provinces.removeClaim(by: oldOwner, on: pid)
                }
                world.provinces.owner[pIdx] = cid
                world.provinces.cores[pIdx].insert(cid)
                world.provinces.holder[pIdx] = nil
                world.provinces.occupiedBy[pIdx] = nil
                world.provinces.occupationTarget[pIdx] = nil
                world.provinces.occupationProgressDays[pIdx] = 0
                world.provinces.religiousUnrest[pIdx] = 0
                takenProvinces.insert(pid)
                totalDev += world.provinces.development[pIdx]
            }

            // Ensure capital has at least fort level 1.
            if world.provinces.fortLevel[capID.index] < 1 {
                world.provinces.fortLevel[capID.index] = 1
                world.provinces.fortGarrison[capID.index] = 1000
            }

            // Owner's pick: capital converts to custom nation's culture & religion;
            // other picked provinces keep their 1453 pops.
            convertProvincePops(capID, culture: cultureID, religion: design.religion, in: &world)

            // Starting treasury: max(50, 3 * totalDev).
            world.countries.treasury[ci] = max(50.0, (Double(totalDev) * 3.0).rounded())

            // Starting technology & institutions.
            let baseTech = baselineTechs[idx]
            let adm = max(1, min(20, design.adminTech > 0 ? design.adminTech : baseTech.admin))
            let dip = max(1, min(20, design.dipTech > 0 ? design.dipTech : baseTech.dip))
            let mil = max(1, min(20, design.milTech > 0 ? design.milTech : baseTech.mil))
            world.tech.setLevel(cid, .administrative, adm)
            world.tech.setLevel(cid, .diplomatic, dip)
            world.tech.setLevel(cid, .military, mil)
            // Embrace any institution already present in the capital (e.g. Feudalism).
            for inst in 0..<world.techRules.institutions.count {
                if world.tech.provincePresence(capID, institution: inst) >= 0.5 {
                    world.tech.setEmbraced(cid, institution: inst, true)
                }
            }

            // Default estates & government stability.
            configureDefaultGovernment(for: cid, design: design, in: &world)

            // Mission tree override (if chosen).
            if !design.missionTreeID.isEmpty {
                world.rulings.missionTree[ci] = design.missionTreeID
            }

            // Ruler, heir, and deterministic starting council.
            createCharacters(for: cid, design: design, cultureID: cultureID, cultureFamily: cultureFamily, date: date, in: &world)

            // Ruling-system membership (owner's pick: join as ordinary member if capital
            // belonged to an HRE, Shogunate, or Mandala member).
            if let prevOwner = capitalPrevOwners[idx] {
                joinRulingSystemsIfApplicable(cid: cid, previousCapitalOwner: prevOwner, in: &world)
            }
        }

        // Refresh province summaries after capital pop conversions.
        world.refreshProvinceSummaries()

        // 4. Clean up displaced owners (relocate capitals/armies/fleets, handle wiped-out tags).
        reconcileDisplacedCountries(
            displacedCountries.sorted { $0.index < $1.index },
            takenProvinces: takenProvinces,
            date: date,
            in: &world
        )

        // 5. Re-settle government, manpower, and sailors, then spawn scaled forces for each custom nation.
        GovernmentSystem.settle(&world)
        ArmySystem.settle(&world, seedPool: true)
        NavySystem.settle(&world, seedPool: true)

        for (idx, design) in normalized.enumerated() {
            let cid = createdIDs[idx]
            let capID = ProvinceID(design.capitalProvinceIndex)
            spawnStartingArmy(for: cid, at: capID, design: design, in: &world)
            spawnStartingFleetIfCoastal(for: cid, capital: capID, design: design, in: &world)
            RulingEngine.refresh(&world, cid)
            world.rulings.hadLand[cid.index] = true
        }

        // Re-settle once more so newly spawned regiments update army upkeep/in-service stats cleanly.
        ArmySystem.settle(&world, seedPool: false)
        NavySystem.settle(&world, seedPool: false)
        AIGoalSystem.updateGoals(&world, date: date)
        GreatPowersSystem.refreshRankings(&world, advanceGrace: false)
        AgesSystem.initialize(&world, date: date)

        world.customNations = normalized
        world.customNationWithinBudget = allWithinBudget
        return createdIDs
    }

    // MARK: - Helpers

    private static func defaultSuccession(for gov: GovernmentType) -> SuccessionLaw {
        switch gov {
        case .monarchy: return .primogeniture
        case .republic, .theocracy: return .elective
        case .steppeHorde, .tribal: return .seniority
        }
    }

    private static func convertProvincePops(
        _ province: ProvinceID,
        culture: CultureID,
        religion: Religion,
        in world: inout World
    ) {
        let range = world.pops.range(for: province)
        for row in range {
            world.pops.culture[row] = culture
            world.pops.religion[row] = religion
            world.pops.sect[row] = nil
        }
        world.provinces.religion[province.index] = religion
        world.provinces.majorityCulture[province.index] = culture
    }

    private static func configureDefaultGovernment(
        for cid: CountryID,
        design: CustomNationDesign,
        in world: inout World
    ) {
        let ci = cid.index
        let rules = world.government.rules
        world.government.stability[ci] = 0
        var chosenEstates: [EstateID] = []
        let wantKeys: [String]
        switch design.government {
        case .monarchy: wantKeys = ["nobility", "clergy", "burghers"]
        case .republic: wantKeys = ["burghers", "clergy", "nobility"]
        case .theocracy: wantKeys = ["clergy", "nobility", "burghers"]
        case .steppeHorde, .tribal: wantKeys = ["tribes", "clergy", "burghers"]
        }
        for key in wantKeys {
            if let idx = rules.estates.firstIndex(where: { $0.key == key }) {
                chosenEstates.append(EstateID(idx))
            }
        }
        if chosenEstates.isEmpty && !rules.estates.isEmpty {
            chosenEstates = (0..<min(3, rules.estates.count)).map(EstateID.init)
        }
        world.government.estates[ci] = chosenEstates
        if let a = rules.successionArea {
            let law = world.countries.succession[ci]
            world.government.laws[ci][a] = rules.lawAreas[a].options.firstIndex { $0.key == law.rawValue } ?? 0
        }
    }

    private static func createCharacters(
        for cid: CountryID,
        design: CustomNationDesign,
        cultureID: CultureID,
        cultureFamily: String,
        date: GameDate,
        in world: inout World
    ) {
        let ci = cid.index
        let rulerAge = max(16, min(70, design.ruler.age))
        let rulerBirth = GameDate(year: date.year - rulerAge, month: date.month, day: min(date.day, 28))
        let rulerTraits = design.ruler.traitKeys.prefix(3).compactMap { world.people.traits.id(forKey: $0) }
        let rulerDynasty: String? = design.ruler.dynasty.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? nil
            : design.ruler.dynasty
        let rulerID = world.people.characters.add(
            key: "custom_\(design.tag)_ruler",
            name: design.ruler.name,
            dynasty: rulerDynasty,
            female: design.ruler.isFemale,
            birth: rulerBirth,
            culture: cultureID,
            religion: design.religion,
            traits: rulerTraits,
            skills: design.ruler.skillArray,
            court: cid,
            invented: true
        )
        let rulerGenes = design.ruler.resolvedGenes(cultureFamily: cultureFamily)
        world.people.genes.append(maternal: rulerGenes.maternal, paternal: rulerGenes.paternal)
        world.countries.ruler[ci] = rulerID

        if design.usesHeir, let heirSpec = design.heir,
           !heirSpec.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        {
            let heirAge = max(0, min(40, heirSpec.age))
            let heirBirth = GameDate(year: date.year - heirAge, month: date.month, day: min(date.day, 28))
            let heirTraits = heirSpec.traitKeys.prefix(3).compactMap { world.people.traits.id(forKey: $0) }
            let heirDynasty: String? = heirSpec.dynasty.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? rulerDynasty
                : heirSpec.dynasty
            let heirID = world.people.characters.add(
                key: "custom_\(design.tag)_heir",
                name: heirSpec.name,
                dynasty: heirDynasty,
                female: heirSpec.isFemale,
                birth: heirBirth,
                culture: cultureID,
                religion: design.religion,
                traits: heirTraits,
                skills: heirSpec.skillArray,
                court: cid,
                invented: true
            )
            let heirGenes = heirSpec.resolvedGenes(cultureFamily: cultureFamily)
            world.people.genes.append(maternal: heirGenes.maternal, paternal: heirGenes.paternal)
            if design.ruler.isFemale {
                world.people.characters.mother[heirID.index] = rulerID
            } else {
                world.people.characters.father[heirID.index] = rulerID
            }
            world.people.characters.children[rulerID.index].append(heirID)
            world.countries.heir[ci] = heirID
        }

        // Seed 5 deterministic council advisors so the custom court is staffed on Day 1.
        var rng = GameRandom(seed: mixSeed(tag: design.tag, base: design.ruler.geneSeed))
        let seatNames = ["Chancellor", "Marshal", "Steward", "Spymaster", "Chaplain"]
        for seat in CouncilSeat.allCases {
            let age = 24 + Int(rng.next() % 26)
            let birth = GameDate(year: date.year - age, month: 1 + Int(rng.next() % 12), day: 15)
            var skills = [4, 4, 4, 4, 4]
            for s in 0..<5 {
                skills[s] = 4 + Int(rng.next() % 6)
            }
            skills[seat.skill.rawValue] = max(skills[seat.skill.rawValue], 7 + Int(rng.next() % 5))
            let advisorID = world.people.characters.add(
                key: "custom_\(design.tag)_council_\(seat.rawValue)",
                name: "\(design.adjective.isEmpty ? design.name : design.adjective) \(seatNames[seat.rawValue])",
                dynasty: nil,
                female: false,
                birth: birth,
                culture: cultureID,
                religion: design.religion,
                traits: [],
                skills: skills,
                court: cid,
                invented: true
            )
            let pair = CharacterGeneTable.generateRegional(cultureFamily: cultureFamily, random: &rng)
            world.people.genes.append(maternal: pair.maternal, paternal: pair.paternal)
            world.countries.council[ci][seat.rawValue] = advisorID
        }
    }

    private static func mixSeed(tag: String, base: UInt64) -> UInt64 {
        var h: UInt64 = base == 0 ? 0xcbf29ce484222325 : base
        for b in tag.utf8 {
            h ^= UInt64(b)
            h &*= 0x100000001b3
        }
        return h == 0 ? 1453 : h
    }

    private static func joinRulingSystemsIfApplicable(
        cid: CountryID,
        previousCapitalOwner: CountryID,
        in world: inout World
    ) {
        let memberRoles: [(key: String, role: String)] = [
            ("hre", "member"),
            ("shogunate", "shugo"),
            ("mandala", "outer_ring"),
        ]
        for (key, role) in memberRoles {
            guard let sIdx = world.rulings.systems.firstIndex(where: { $0.key == key }),
                  world.rulings.systems[sIdx].active,
                  world.rulings.systems[sIdx].isMember(previousCapitalOwner)
            else { continue }
            if !world.rulings.systems[sIdx].roles[cid.index].contains(role) {
                world.rulings.systems[sIdx].roles[cid.index].append(role)
            }
        }
    }

    private static func reconcileDisplacedCountries(
        _ displaced: [CountryID],
        takenProvinces: Set<ProvinceID>,
        date: GameDate,
        in world: inout World
    ) {
        for oldCountry in displaced {
            let remaining = world.provinces(ownedBy: oldCountry)
            if remaining.isEmpty {
                // Country wiped out completely by custom nation placement.
                world.countries.capital[oldCountry.index] = nil
                world.countries.overlord[oldCountry.index] = nil
                world.countries.subjectType[oldCountry.index] = nil
                // Free any subjects of the vanished country.
                for other in world.countries.ids where world.countries.overlord[other.index] == oldCountry {
                    world.countries.overlord[other.index] = nil
                    world.countries.subjectType[other.index] = nil
                }
                // Disband armies & fleets of the vanished country.
                for i in 0..<world.military.armies.count
                where world.military.armies.alive[i] && world.military.armies.owner[i] == oldCountry {
                    world.military.armies.alive[i] = false
                }
                for i in 0..<world.navy.fleets.count
                where world.navy.fleets.alive[i] && world.navy.fleets.owner[i] == oldCountry {
                    world.navy.fleets.alive[i] = false
                    for shipIdx in world.navy.fleets.shipIndices[i] where shipIdx < world.navy.ships.count {
                        world.navy.ships.alive[shipIdx] = false
                    }
                }
                // Clean up starting treaties and wars involving the vanished country.
                world.diplomacy.treaties.removeAll { $0.first == oldCountry || $0.second == oldCountry }
                for wIdx in world.diplomacy.wars.indices.reversed() {
                    world.diplomacy.wars[wIdx].attackers.removeAll { $0 == oldCountry }
                    world.diplomacy.wars[wIdx].defenders.removeAll { $0 == oldCountry }
                    if world.diplomacy.wars[wIdx].attackers.isEmpty || world.diplomacy.wars[wIdx].defenders.isEmpty {
                        world.diplomacy.wars.remove(at: wIdx)
                    }
                }
                world.rulings.hadLand[oldCountry.index] = false
                RulingEngine.countryVanished(&world, oldCountry, date: date)
            } else {
                // Move capital if taken (pick highest-development remaining province, deterministic tie-break).
                if let cap = world.countries.capital[oldCountry.index], takenProvinces.contains(cap) {
                    let bestCap = remaining.max { a, b in
                        let da = world.provinces.development[a.index]
                        let db = world.provinces.development[b.index]
                        return da == db ? a.index > b.index : da < db
                    }
                    world.countries.capital[oldCountry.index] = bestCap
                }
                let fallbackCap = world.countries.capital[oldCountry.index] ?? remaining[0]
                // Relocate any armies standing on taken provinces.
                for i in 0..<world.military.armies.count
                where world.military.armies.alive[i] && world.military.armies.owner[i] == oldCountry {
                    if takenProvinces.contains(world.military.armies.province[i]) {
                        world.military.armies.province[i] = fallbackCap
                        world.military.armies.path[i] = []
                    }
                }
                // Relocate any fleets docked at taken ports.
                let friendlyPorts = remaining.filter { world.hasSeaAccess($0) }
                for i in 0..<world.navy.fleets.count
                where world.navy.fleets.alive[i] && world.navy.fleets.owner[i] == oldCountry {
                    if case .port(let p) = world.navy.fleets.location[i], takenProvinces.contains(p) {
                        if let newPort = friendlyPorts.first {
                            world.navy.fleets.location[i] = .port(newPort)
                            world.navy.fleets.path[i] = []
                        } else {
                            world.navy.fleets.alive[i] = false
                            for shipIdx in world.navy.fleets.shipIndices[i] where shipIdx < world.navy.ships.count {
                                world.navy.ships.alive[shipIdx] = false
                            }
                        }
                    }
                }
            }
        }
    }

    private static func spawnStartingArmy(
        for cid: CountryID,
        at capital: ProvinceID,
        design: CustomNationDesign,
        in world: inout World
    ) {
        let totalDev = world.totalDevelopment(of: cid)
        let forceLimit = max(4, Int((Double(totalDev) * 0.45).rounded()))
        let targetRegs = max(3, min(30, Int((Double(forceLimit) * 0.6).rounded())))
        let cavCount = targetRegs >= 4 ? max(1, targetRegs / 4) : 0
        let infCount = max(1, targetRegs - cavCount)

        let infType = pickUnitType(category: .infantry, in: world, for: cid)
        let cavType = pickUnitType(category: .cavalry, in: world, for: cid)

        var regiments: [Regiment] = []
        if let inf = infType {
            for _ in 0..<infCount {
                regiments.append(Regiment(
                    type: inf.id,
                    origin: .professional,
                    men: inf.maxMen,
                    morale: inf.morale,
                    homeProvince: capital
                ))
            }
        }
        if let cav = cavType {
            for _ in 0..<cavCount {
                regiments.append(Regiment(
                    type: cav.id,
                    origin: .professional,
                    men: cav.maxMen,
                    morale: cav.morale,
                    homeProvince: capital,
                    nobleMen: cav.maxMen / 4
                ))
            }
        }
        guard !regiments.isEmpty else { return }
        let adj = design.adjective.isEmpty ? design.name : design.adjective
        world.military.armies.append(
            name: "\(adj) Army",
            owner: cid,
            province: capital,
            commander: world.countries.ruler[cid.index],
            regiments: regiments
        )
    }

    private static func pickUnitType(category: UnitCategory, in world: World, for cid: CountryID) -> UnitType? {
        let milTech = world.tech.level(cid, .military)
        let candidates = world.military.unitTypes.filter {
            $0.category == category
                && $0.minMilTech <= milTech
                && UnitUnlock.matches($0.requires, in: world, for: cid)
        }
        return candidates.max { a, b in
            (a.attack + a.defence) < (b.attack + b.defence)
        } ?? world.military.unitTypes.first { $0.category == category }
    }

    private static func spawnStartingFleetIfCoastal(
        for cid: CountryID,
        capital: ProvinceID,
        design: CustomNationDesign,
        in world: inout World
    ) {
        let owned = world.provinces(ownedBy: cid)
        let coastal = owned.filter { world.hasSeaAccess($0) }
        guard !coastal.isEmpty else { return }
        let port = coastal.contains(capital) ? capital : coastal[0]
        let isInlandSea = (world.provinceSeas[port.index].first.map { world.seaZones.isInland[$0.index] }) ?? false

        let transportType = world.navy.shipTypes.first { $0.shipClass == .transport }
        let warshipClass: ShipClass = isInlandSea ? .galley : .light
        let warshipType = world.navy.shipTypes.first { $0.shipClass == warshipClass }
            ?? world.navy.shipTypes.first { $0.shipClass != .transport }

        let warshipCount = max(1, min(4, coastal.count))
        let adj = design.adjective.isEmpty ? design.name : design.adjective
        let fleetID = world.navy.fleets.append(
            name: "\(adj) Fleet",
            owner: cid,
            location: .port(port)
        )
        if let wt = warshipType {
            for _ in 0..<warshipCount {
                let sIdx = world.navy.ships.add(
                    type: wt.id,
                    fleet: fleetID,
                    crew: wt.maxCrew,
                    originProvince: port
                )
                world.navy.fleets.shipIndices[fleetID.index].append(sIdx)
            }
        }
        if let tt = transportType {
            let sIdx = world.navy.ships.add(
                type: tt.id,
                fleet: fleetID,
                crew: tt.maxCrew,
                originProvince: port
            )
            world.navy.fleets.shipIndices[fleetID.index].append(sIdx)
        }
    }
}
