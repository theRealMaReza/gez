import XCTest
@testable import GezCore

final class EncirclementBattleLineTests: XCTestCase {

    // MARK: - 1. Battle Mode: Directional Casualties (Side +25%, Rear +50%)

    func testBattleModeSideAndRearHitsKillMoreMen() throws {
        let world = Scenario1453.makeWorld()
        let tur = try XCTUnwrap(world.countries.id(forTag: "TUR"))
        let hun = try XCTUnwrap(world.countries.id(forTag: "HUN"))
        let prov = try XCTUnwrap(world.provinces(ownedBy: hun).first)
        let inf = try XCTUnwrap(world.military.unit("infantry"))

        // Helper to build a minimal 1v1 BattleEngine with attacker placed relative to defender facing West (pi).
        func makeEngine(attackerX: Double, attackerY: Double, seed: UInt64 = 42) -> BattleEngine {
            var w = world
            let attArmy = w.military.armies.append(
                name: "Att",
                owner: tur,
                province: prov,
                regiments: [Regiment(type: inf.id, origin: .professional, men: 1000, morale: 3.0, homeProvince: prov)]
            )
            let defArmy = w.military.armies.append(
                name: "Def",
                owner: hun,
                province: prov,
                regiments: [Regiment(type: inf.id, origin: .professional, men: 1000, morale: 3.0, homeProvince: prov)]
            )
            let battle = Battle(
                id: "dir_test",
                province: prov,
                startDate: GameDate(year: 1453, month: 6, day: 1),
                attackers: [attArmy],
                defenders: [defArmy],
                attackerCountry: tur,
                defenderCountry: hun,
                attackerInitialMen: 1000,
                defenderInitialMen: 1000
            )
            var eng = BattleEngine(world: w, battle: battle, playerSide: nil, seed: seed)
            // Unit 0 = attacker, Unit 1 = defender facing West (pi, i.e. -X).
            eng.units.posX[1] = 500.0
            eng.units.posY[1] = 400.0
            eng.units.facing[1] = Double.pi
            eng.units.formation[1] = .line
            eng.units.stance[1] = .hold

            eng.units.posX[0] = attackerX
            eng.units.posY[0] = attackerY
            eng.units.facing[0] = DetMath.atan2(400.0 - attackerY, 500.0 - attackerX)
            eng.units.formation[0] = .line
            eng.units.stance[0] = .hold
            _ = eng.startBattle()
            return eng
        }

        // Multiplier check: defender at (500, 400) facing West (-X).
        let baseEng = makeEngine(attackerX: 480.0, attackerY: 400.0)
        let lineMods = BattleCombat.modifiers(for: .line, isWarWagon: false)
        let squareMods = BattleCombat.modifiers(for: .square, isWarWagon: false)

        let frontMult = BattleCombat.directionalCasualtyMultiplier(attackerX: 480.0, attackerY: 400.0, target: 1, engine: baseEng, defMods: lineMods)
        let sideMult = BattleCombat.directionalCasualtyMultiplier(attackerX: 500.0, attackerY: 420.0, target: 1, engine: baseEng, defMods: lineMods)
        let rearMult = BattleCombat.directionalCasualtyMultiplier(attackerX: 520.0, attackerY: 400.0, target: 1, engine: baseEng, defMods: lineMods)
        let rearSquareMult = BattleCombat.directionalCasualtyMultiplier(attackerX: 520.0, attackerY: 400.0, target: 1, engine: baseEng, defMods: squareMods)

        XCTAssertEqual(frontMult, 1.0, accuracy: 0.001)
        XCTAssertEqual(sideMult, 1.25, accuracy: 0.001, "Side hit should deal +25% casualties")
        XCTAssertEqual(rearMult, 1.50, accuracy: 0.001, "Rear hit should deal +50% casualties")
        XCTAssertLessThan(rearSquareMult, rearMult, "Square formation should resist rear flanking casualties")

        // Live melee ticks: pin defender (unit 2) from the front with unit 0, and strike with unit 1 from front vs side vs rear.
        func runPinnedMelee(flankerX: Double, flankerY: Double, seed: UInt64) -> Int {
            var w = world
            let attArmy = w.military.armies.append(
                name: "Att",
                owner: tur,
                province: prov,
                regiments: [
                    Regiment(type: inf.id, origin: .professional, men: 1000, morale: 3.0, homeProvince: prov),
                    Regiment(type: inf.id, origin: .professional, men: 1000, morale: 3.0, homeProvince: prov),
                ]
            )
            let defArmy = w.military.armies.append(
                name: "Def",
                owner: hun,
                province: prov,
                regiments: [Regiment(type: inf.id, origin: .professional, men: 1000, morale: 3.0, homeProvince: prov)]
            )
            let battle = Battle(
                id: "dir_melee",
                province: prov,
                startDate: GameDate(year: 1453, month: 6, day: 1),
                attackers: [attArmy],
                defenders: [defArmy],
                attackerCountry: tur,
                defenderCountry: hun,
                attackerInitialMen: 2000,
                defenderInitialMen: 1000
            )
            var eng = BattleEngine(world: w, battle: battle, playerSide: .defender, seed: seed)
            // Unit 2 = defender at (500, 400) facing West (pi, i.e. -X).
            eng.units.posX[2] = 500.0; eng.units.posY[2] = 400.0; eng.units.facing[2] = Double.pi
            eng.units.formation[2] = .line; eng.units.stance[2] = .hold
            // Unit 0 = frontal pinner at (480, 400), right in front of defender.
            eng.units.posX[0] = 480.0; eng.units.posY[0] = 400.0; eng.units.facing[0] = 0.0
            eng.units.formation[0] = .line; eng.units.stance[0] = .hold
            // Unit 1 = flanker placed in front, side, or rear within melee contact distance (< 34).
            eng.units.posX[1] = flankerX; eng.units.posY[1] = flankerY
            eng.units.facing[1] = DetMath.atan2(400.0 - flankerY, 500.0 - flankerX)
            eng.units.formation[1] = .line; eng.units.stance[1] = .hold
            _ = eng.startBattle()
            for _ in 0..<25 {
                eng.units.facing[2] = Double.pi
                eng.units.posX[0] = 480.0; eng.units.posY[0] = 400.0
                eng.units.posX[1] = flankerX; eng.units.posY[1] = flankerY
                eng.units.posX[2] = 500.0; eng.units.posY[2] = 400.0
                eng.stepTicks(1)
            }
            return 1000 - eng.units.men[2]
        }

        let frontLoss = runPinnedMelee(flankerX: 478.0, flankerY: 400.0, seed: 77)
        let sideLoss = runPinnedMelee(flankerX: 500.0, flankerY: 422.0, seed: 77)
        let rearLoss = runPinnedMelee(flankerX: 522.0, flankerY: 400.0, seed: 77)

        XCTAssertGreaterThan(frontLoss, 0)
        XCTAssertGreaterThan(sideLoss, frontLoss, "Side melee hits should kill more men than frontal hits")
        XCTAssertGreaterThan(rearLoss, sideLoss, "Rear melee hits should kill more men than side hits")
    }

    // MARK: - 2. Battle Mode: Surrounded Unit Surrenders / Lost (0% Wounded)

    func testBattleModeSurroundedUnitSurrendersWithZeroWounded() throws {
        var world = Scenario1453.makeWorld()
        let tur = try XCTUnwrap(world.countries.id(forTag: "TUR"))
        let hun = try XCTUnwrap(world.countries.id(forTag: "HUN"))
        let prov = try XCTUnwrap(world.provinces(ownedBy: hun).first)
        let hunCap = try XCTUnwrap(world.countries.capital[hun.index])
        let inf = try XCTUnwrap(world.military.unit("infantry"))

        world.military.armies = ArmyTable()
        let attArmy = world.military.armies.append(
            name: "Encirclers",
            owner: tur,
            province: prov,
            regiments: [
                Regiment(type: inf.id, origin: .professional, men: 1000, morale: 3.0, homeProvince: prov),
                Regiment(type: inf.id, origin: .professional, men: 1000, morale: 3.0, homeProvince: prov),
                Regiment(type: inf.id, origin: .professional, men: 1000, morale: 3.0, homeProvince: prov),
            ]
        )
        let defArmy = world.military.armies.append(
            name: "Trapped",
            owner: hun,
            province: prov,
            regiments: [
                Regiment(type: inf.id, origin: .professional, men: 800, morale: 0.14, homeProvince: hunCap),
            ]
        )

        let battle = Battle(
            id: "surround_test",
            province: prov,
            startDate: GameDate(year: 1453, month: 6, day: 1),
            attackers: [attArmy],
            defenders: [defArmy],
            attackerCountry: tur,
            defenderCountry: hun,
            attackerInitialMen: 3000,
            defenderInitialMen: 800
        )
        var engine = BattleEngine(world: world, battle: battle, playerSide: nil, seed: 99)
        // Defender unit index is 3; place it at (500, 400) facing West (pi).
        let defIdx = 3
        engine.units.posX[defIdx] = 500.0
        engine.units.posY[defIdx] = 400.0
        engine.units.facing[defIdx] = Double.pi
        engine.units.morale[defIdx] = 0.12

        // Place 3 attacker units on front (-X), left (+Y), and rear (+X) within encirclement radius.
        engine.units.posX[0] = 450.0; engine.units.posY[0] = 400.0
        engine.units.posX[1] = 500.0; engine.units.posY[1] = 450.0
        engine.units.posX[2] = 550.0; engine.units.posY[2] = 400.0
        _ = engine.startBattle()

        XCTAssertTrue(BattleCombat.isUnitSurrounded(unit: defIdx, engine: engine))

        engine.stepTicks(1)

        XCTAssertTrue(engine.units.surrendered[defIdx], "Surrounded breaking unit must surrender / be cut down")
        XCTAssertEqual(engine.units.men[defIdx], 0, "Surrounded unit loses all remaining men")

        // Write back to world and verify 0% wounded return to hunCap.
        let woundedBefore = world.military.provinceManpower.woundedTotal(in: hunCap)
        let sim = Simulation(world: world, startDate: GameDate(year: 1453, month: 6, day: 1), seed: 99)
        let res = BattleWriteBack.apply(
            engine: engine,
            to: &world,
            simulation: sim,
            date: GameDate(year: 1453, month: 6, day: 2)
        )
        let woundedAfter = world.military.provinceManpower.woundedTotal(in: hunCap)

        XCTAssertEqual(res.surrenderedUnitsLost, 1)
        XCTAssertEqual(woundedAfter, woundedBefore, "Surrounded unit's lost men must not return wounded")
        XCTAssertGreaterThan(world.military.provinceManpower.warDeadPeasants[hunCap.index], 0)
    }

    // MARK: - 3. Frontline Width Scales with Terrain and Military Tech

    func testFrontlineWidthScalesWithTerrainAndMilitaryTech() {
        let plainsT3 = BattleModel.frontlineWidth(terrain: .plains, militaryTechLevel: 3)
        let forestT3 = BattleModel.frontlineWidth(terrain: .forest, militaryTechLevel: 3)
        let hillsT3 = BattleModel.frontlineWidth(terrain: .hills, militaryTechLevel: 3)
        let mountainsT3 = BattleModel.frontlineWidth(terrain: .mountains, militaryTechLevel: 3)

        XCTAssertGreaterThan(plainsT3, forestT3)
        XCTAssertGreaterThanOrEqual(forestT3, hillsT3)
        XCTAssertGreaterThan(hillsT3, mountainsT3)
        XCTAssertGreaterThanOrEqual(mountainsT3, 4)

        let plainsT1 = BattleModel.frontlineWidth(terrain: .plains, militaryTechLevel: 1)
        let plainsT11 = BattleModel.frontlineWidth(terrain: .plains, militaryTechLevel: 11)
        let plainsT20 = BattleModel.frontlineWidth(terrain: .plains, militaryTechLevel: 20)

        XCTAssertGreaterThan(plainsT11, plainsT1, "Mid-game military tech should widen the battle line")
        XCTAssertGreaterThan(plainsT20, plainsT11, "Late-game military tech should widen the battle line further")
    }

    // MARK: - 4. Battle Line Deployment (Centre, Wings, Back Row, Reserves)

    func testBattleLineDeploymentCentreWingsBackRowAndReserves() throws {
        var world = Scenario1453.makeWorld()
        let tur = try XCTUnwrap(world.countries.id(forTag: "TUR"))
        let prov = try XCTUnwrap(world.countries.capital[tur.index])
        let inf = try XCTUnwrap(world.military.unit("infantry"))
        let cav = try XCTUnwrap(world.military.unit("cavalry"))
        let art = try XCTUnwrap(world.military.unit("artillery"))

        world.military.armies = ArmyTable()
        var regs: [Regiment] = []
        // 8 infantry, 4 cavalry, 3 artillery (total 15 regiments) in a width-8 battle line.
        for _ in 0..<8 {
            regs.append(Regiment(type: inf.id, origin: .professional, men: 1000, morale: 3.0, homeProvince: prov))
        }
        for _ in 0..<4 {
            regs.append(Regiment(type: cav.id, origin: .professional, men: 1000, morale: 3.0, homeProvince: prov, nobleMen: 250))
        }
        for _ in 0..<3 {
            regs.append(Regiment(type: art.id, origin: .professional, men: 500, morale: 3.0, homeProvince: prov, burgherMen: 500))
        }
        let aid = world.military.armies.append(name: "Imperial Host", owner: tur, province: prov, regiments: regs)

        let line = BattleSystem.deployBattleLine(world: world, armies: [aid], frontlineWidth: 8)
        XCTAssertEqual(line.frontRow.count, 8, "Front row should fill up to frontlineWidth")
        XCTAssertEqual(line.backRow.count, 3, "Artillery should deploy in the back row")
        XCTAssertTrue(line.backRow.allSatisfy { $0.category == .artillery })
        XCTAssertFalse(line.frontRow.contains { $0.category == .artillery }, "Screened artillery should stay out of the front row")
        XCTAssertEqual(line.frontRow.first?.category, .cavalry, "Cavalry should deploy on the left wing")
        XCTAssertEqual(line.frontRow.last?.category, .cavalry, "Cavalry should deploy on the right wing")
        XCTAssertEqual(line.frontRow[line.frontRow.count / 2].category, .infantry, "Infantry should hold the centre")
        XCTAssertEqual(line.reserves.count, 4, "Excess front-line regiments should wait in reserve")

        // When a front-row infantry regiment breaks (morale <= 0.05), a reserve steps in on the next deployment.
        let brokenRegIdx = line.frontRow[line.frontRow.count / 2].regimentIndex
        world.military.armies.regiments[Int(aid.rawValue)][brokenRegIdx].morale = 0.02
        let nextLine = BattleSystem.deployBattleLine(world: world, armies: [aid], frontlineWidth: 8)
        XCTAssertEqual(nextLine.frontRow.count, 8, "A reserve regiment should step into the broken front slot")
        XCTAssertEqual(nextLine.reserves.count, 3, "Reserves count should shrink by 1 as reserve steps forward")
        XCTAssertFalse(nextLine.frontRow.contains { $0.regimentIndex == brokenRegIdx })
    }

    // MARK: - 5. Wider Army Wraps Flanks and Wins More Often at Equal Strength

    func testWiderArmyWrapsFlanksAndWinsMoreOftenAtEqualStrength() throws {
        let baseWorld = Scenario1453.makeWorld()
        let tur = try XCTUnwrap(baseWorld.countries.id(forTag: "TUR"))
        let hun = try XCTUnwrap(baseWorld.countries.id(forTag: "HUN"))
        let inf = try XCTUnwrap(baseWorld.military.unit("infantry"))
        let cav = try XCTUnwrap(baseWorld.military.unit("cavalry"))

        // Pick a plains province so frontline width is wide enough for 6 vs 3.
        let plainsProv = try XCTUnwrap(
            (0..<baseWorld.provinces.count).first {
                baseWorld.provinces.terrain[$0] == .plains && baseWorld.provinces.owner[$0] != nil
            }.map { ProvinceID($0) }
        )

        var widerWins = 0
        var flankedReports = 0
        let trials = 20

        for seed in UInt64(1)...UInt64(trials) {
            var w = baseWorld
            // Equalise tech, army quality, and war state so only battle line width & flanking differ.
            w.military.armies = ArmyTable()
            w.military.battles.removeAll()
            w.military.recentBattles.removeAll()
            w.tech.setLevel(tur, .military, 3)
            w.tech.setLevel(hun, .military, 3)
            w.government.reforms[tur.index].removeAll()
            w.government.reforms[hun.index].removeAll()
            w.provinces.owner[plainsProv.index] = hun
            w.provinces.occupiedBy[plainsProv.index] = nil

            if !w.diplomacy.isAtWar(tur, hun) {
                _ = w.declareWar(
                    attacker: tur,
                    defender: hun,
                    casusBelli: .claim,
                    warGoal: .conquerProvince(plainsProv),
                    breakTruce: true,
                    date: GameDate(year: 1453, month: 6, day: 1)
                )
            }

            // Equal total men: 3,000 vs 3,000.
            // Attacker: 4 infantry (500 men each) + 2 cavalry on the wings (500 men each) = 6 regiments, 3,000 men.
            // Defender: 3 infantry (1,000 men each) = 3 regiments, 3,000 men.
            let attRegs = [
                Regiment(type: inf.id, origin: .professional, men: 500, morale: 3.0, homeProvince: plainsProv),
                Regiment(type: inf.id, origin: .professional, men: 500, morale: 3.0, homeProvince: plainsProv),
                Regiment(type: inf.id, origin: .professional, men: 500, morale: 3.0, homeProvince: plainsProv),
                Regiment(type: inf.id, origin: .professional, men: 500, morale: 3.0, homeProvince: plainsProv),
                Regiment(type: cav.id, origin: .professional, men: 500, morale: 3.0, homeProvince: plainsProv, nobleMen: 125),
                Regiment(type: cav.id, origin: .professional, men: 500, morale: 3.0, homeProvince: plainsProv, nobleMen: 125),
            ]
            let defRegs = [
                Regiment(type: inf.id, origin: .professional, men: 1000, morale: 3.0, homeProvince: plainsProv),
                Regiment(type: inf.id, origin: .professional, men: 1000, morale: 3.0, homeProvince: plainsProv),
                Regiment(type: inf.id, origin: .professional, men: 1000, morale: 3.0, homeProvince: plainsProv),
            ]
            _ = w.military.armies.append(name: "Wide Wing Army", owner: tur, province: plainsProv, regiments: attRegs)
            _ = w.military.armies.append(name: "Narrow Column", owner: hun, province: plainsProv, regiments: defRegs)

            var rng = GameRandom(seed: seed * 1009 + 7)
            var date = GameDate(year: 1453, month: 6, day: 1)
            for _ in 0..<60 {
                BattleSystem.runDaily(&w, date: date, random: &rng)
                date.advanceOneDay()
                if !w.military.recentBattles.isEmpty { break }
            }
            if let rep = w.military.recentBattles.last {
                if rep.winner == tur { widerWins += 1 }
                if rep.flankingSide == "attacker" || rep.flankingSide == "both" {
                    flankedReports += 1
                }
            }
        }

        XCTAssertEqual(flankedReports, trials, "Wider army should register flanking in every trial")
        XCTAssertGreaterThan(widerWins, trials / 2, "Wider army wrapping the flanks should win more often at equal strength (won \(widerWins)/\(trials))")
    }

    // MARK: - 6. No Retreat Destroys Beaten Army (Surrounded or All Nearby Land Occupied)

    func testNoRetreatDestroysBeatenArmyWithZeroWounded() throws {
        var world = Scenario1453.makeWorld()
        let tur = try XCTUnwrap(world.countries.id(forTag: "TUR"))
        let hun = try XCTUnwrap(world.countries.id(forTag: "HUN"))
        let inf = try XCTUnwrap(world.military.unit("infantry"))

        // Pick a Hungarian province that has at least 2 land neighbors.
        let battleProv = try XCTUnwrap(
            world.provinces(ownedBy: hun).first { world.provinces.neighbors[$0.index].count >= 2 }
        )

        world.military.armies = ArmyTable()
        world.military.battles.removeAll()
        world.military.recentBattles.removeAll()
        if !world.diplomacy.isAtWar(tur, hun) {
            _ = world.declareWar(
                attacker: tur,
                defender: hun,
                casusBelli: .claim,
                warGoal: .conquerProvince(battleProv),
                breakTruce: true,
                date: GameDate(year: 1453, month: 6, day: 1)
            )
        }

        // First verify: with unoccupied friendly neighbors, findRetreatProvince succeeds.
        let safeRetreat = BattleSystem.findRetreatProvince(world: world, for: hun, from: battleProv)
        XCTAssertNotNil(safeRetreat, "Army with safe friendly neighbors should have a retreat province")

        // Case A: Surround battleProv with Ottoman armies in EVERY neighboring province.
        for nb in world.provinces.neighbors[battleProv.index] {
            _ = world.military.armies.append(
                name: "Cordon",
                owner: tur,
                province: nb,
                regiments: [Regiment(type: inf.id, origin: .professional, men: 500, morale: 3.0, homeProvince: nb)]
            )
        }
        XCTAssertNil(
            BattleSystem.findRetreatProvince(world: world, for: hun, from: battleProv),
            "Army surrounded by enemy armies on every side should have no retreat province"
        )

        // Fight a battle in battleProv where Hungary loses (overmatched 4:1, NOT 8:1 overrun) and verify army is lost with 0% wounded.
        let turCap = try XCTUnwrap(world.countries.capital[tur.index])
        let woundedBefore = world.military.provinceManpower.woundedTotal(in: battleProv)
        let warDeadBefore = world.military.provinceManpower.warDeadPeasants[battleProv.index]
        _ = world.military.armies.append(
            name: "Ottoman Main",
            owner: tur,
            province: battleProv,
            regiments: (0..<4).map { _ in Regiment(type: inf.id, origin: .professional, men: 1000, morale: 3.0, homeProvince: turCap) }
        )
        let trappedHunArmy = world.military.armies.append(
            name: "Trapped Garrison",
            owner: hun,
            province: battleProv,
            regiments: [Regiment(type: inf.id, origin: .professional, men: 1000, morale: 1.5, homeProvince: battleProv)]
        )

        var rng = GameRandom(seed: 12345)
        var date = GameDate(year: 1453, month: 6, day: 1)
        for _ in 0..<40 {
            BattleSystem.runDaily(&world, date: date, random: &rng)
            date.advanceOneDay()
            if !world.military.recentBattles.isEmpty { break }
        }

        let report = try XCTUnwrap(world.military.recentBattles.last)
        XCTAssertEqual(report.winner, tur)
        XCTAssertTrue(report.wasStackwipe, "Beaten army with no retreat must be stackwiped")
        XCTAssertTrue(report.destroyedNoRetreat, "Report must flag destroyedNoRetreat")
        XCTAssertFalse(world.military.armies.alive[Int(trappedHunArmy.rawValue)], "Trapped losing army must be removed")
        XCTAssertEqual(
            world.military.provinceManpower.woundedTotal(in: battleProv),
            woundedBefore,
            "Army lost with no retreat must have 0% wounded returning home"
        )
        XCTAssertGreaterThan(
            world.military.provinceManpower.warDeadPeasants[battleProv.index],
            warDeadBefore,
            "Army lost with no retreat must count its men as dead/captured"
        )

        // Case B: Remove cordon armies, instead occupy all Hungarian and allied/subject provinces -> also no retreat!
        world.military.armies = ArmyTable()
        for pIdx in 0..<world.provinces.count {
            if let owner = world.provinces.owner[pIdx],
               owner == hun || world.diplomacy.areAllies(hun, owner) || world.countries.overlord[owner.index] == hun || world.countries.overlord[hun.index] == owner {
                world.provinces.occupiedBy[pIdx] = tur
            }
        }
        XCTAssertNil(
            BattleSystem.findRetreatProvince(world: world, for: hun, from: battleProv),
            "Army whose nearby land is all occupied should have no retreat province"
        )
    }

    // MARK: - 7. Save Format v4 Round-Trip & Reject Older Versions

    func testSaveFormatV4RoundTripAndRejectsOlderVersion() throws {
        var world = Scenario1453.makeWorld()
        let tur = try XCTUnwrap(world.countries.id(forTag: "TUR"))
        let hun = try XCTUnwrap(world.countries.id(forTag: "HUN"))
        let prov = try XCTUnwrap(world.countries.capital[hun.index])

        let activeBattle = Battle(
            id: "save_test_battle",
            province: prov,
            startDate: GameDate(year: 1453, month: 7, day: 1),
            attackers: [],
            defenders: [],
            attackerCountry: tur,
            defenderCountry: hun,
            attackerInitialMen: 4000,
            defenderInitialMen: 2000,
            frontlineWidth: 13,
            attackerFlanked: true,
            defenderFlanked: false
        )
        let report = BattleReport(
            id: "save_test_report",
            province: prov,
            startDate: GameDate(year: 1453, month: 6, day: 1),
            endDate: GameDate(year: 1453, month: 6, day: 5),
            attackerCountry: tur,
            defenderCountry: hun,
            winner: tur,
            attackerInitialMen: 4000,
            defenderInitialMen: 2000,
            attackerLosses: 350,
            defenderLosses: 2000,
            daysFought: 5,
            wasStackwipe: true,
            frontlineWidth: 13,
            flankingSide: "attacker",
            destroyedNoRetreat: true
        )
        world.military.battles.append(activeBattle)
        world.military.recentBattles.append(report)

        let sim = Simulation(world: world, startDate: GameDate(year: 1453, month: 7, day: 1), seed: 555)
        let data = try SaveStorage.encodeArchive(sim, name: "EncirclementSave", playerTag: "TUR")
        let (loaded, meta) = try SaveStorage.decodeArchive(from: data)

        XCTAssertEqual(meta.formatVersion, SaveSnapshot.currentFormatVersion)
        XCTAssertGreaterThanOrEqual(SaveSnapshot.currentFormatVersion, 4)

        let loadedBattle = try XCTUnwrap(loaded.world.military.battles.first(where: { $0.id == "save_test_battle" }))
        XCTAssertEqual(loadedBattle.frontlineWidth, 13)
        XCTAssertTrue(loadedBattle.attackerFlanked)
        XCTAssertFalse(loadedBattle.defenderFlanked)

        let loadedReport = try XCTUnwrap(loaded.world.military.recentBattles.first(where: { $0.id == "save_test_report" }))
        XCTAssertEqual(loadedReport.frontlineWidth, 13)
        XCTAssertEqual(loadedReport.flankingSide, "attacker")
        XCTAssertTrue(loadedReport.destroyedNoRetreat)

        // Older v3 save must be refused.
        var oldArchive = try JSONDecoder().decode(SaveArchive.self, from: data)
        oldArchive.metadata.formatVersion = 3
        oldArchive.snapshot.formatVersion = 3
        let oldData = try JSONEncoder().encode(oldArchive)
        XCTAssertThrowsError(try SaveStorage.decodeArchive(from: oldData)) { err in
            XCTAssertEqual(err as? SaveGameError, .unsupportedFormatVersion(3))
        }
    }
}
