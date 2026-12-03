import XCTest
@testable import GezCore

final class RealPeopleSoldiersTests: XCTestCase {

    private func classPop(_ world: World, in province: ProvinceID, _ cls: SocialClass) -> Double {
        var sum = 0.0
        for i in world.pops.range(for: province) where world.pops.socialClass[i] == cls {
            sum += world.pops.size[i]
        }
        return sum
    }

    func testRecruitingTakesRightClassesAndRemembersHomeProvince() throws {
        var world = Scenario1453.makeWorld()
        let tur = try XCTUnwrap(world.countries.id(forTag: "TUR"))
        let cap = try XCTUnwrap(world.countries.capital[tur.index])
        world.countries.treasury[tur.index] = 10_000

        let inf = try XCTUnwrap(world.military.unit("infantry"))
        let cav = try XCTUnwrap(world.military.unit("cavalry"))
        let art = try XCTUnwrap(world.military.unit("artillery"))

        // 1. Infantry takes from peasants and remembers homeProvince.
        let peasBeforeInf = classPop(world, in: cap, .peasants)
        let nobBeforeInf = classPop(world, in: cap, .nobles)
        let burBeforeInf = classPop(world, in: cap, .burghers)
        let mpBefore = world.military.manpower[tur.index]

        let infArmy = try ArmySystem.recruitProfessional(&world, tur, in: cap, unit: inf.id).get()
        let infReg = try XCTUnwrap(world.military.armies.regiments[Int(infArmy.rawValue)].last)
        XCTAssertEqual(infReg.homeProvince, cap)
        XCTAssertEqual(infReg.men, inf.maxMen)
        XCTAssertEqual(infReg.nobleMen, 0)
        XCTAssertEqual(infReg.burgherMen, 0)
        XCTAssertEqual(infReg.peasantMen, inf.maxMen)
        XCTAssertLessThan(classPop(world, in: cap, .peasants), peasBeforeInf)
        XCTAssertEqual(classPop(world, in: cap, .nobles), nobBeforeInf, accuracy: 0.5)
        XCTAssertEqual(classPop(world, in: cap, .burghers), burBeforeInf, accuracy: 0.5)
        XCTAssertLessThan(world.military.manpower[tur.index], mpBefore)

        // 2. Cavalry takes partly from nobles (~25%) and the rest from peasants.
        let nobBeforeCav = classPop(world, in: cap, .nobles)
        let peasBeforeCav = classPop(world, in: cap, .peasants)
        let cavArmy = try ArmySystem.recruitProfessional(&world, tur, in: cap, unit: cav.id).get()
        let cavReg = try XCTUnwrap(world.military.armies.regiments[Int(cavArmy.rawValue)].last)
        XCTAssertEqual(cavReg.homeProvince, cap)
        XCTAssertGreaterThan(cavReg.nobleMen, 0)
        XCTAssertGreaterThan(cavReg.peasantMen, 0)
        XCTAssertEqual(cavReg.burgherMen, 0)
        XCTAssertEqual(cavReg.nobleMen + cavReg.peasantMen, cavReg.men)
        XCTAssertLessThan(classPop(world, in: cap, .nobles), nobBeforeCav)
        XCTAssertLessThan(classPop(world, in: cap, .peasants), peasBeforeCav)

        // 3. Artillery takes from burghers.
        let burBeforeArt = classPop(world, in: cap, .burghers)
        let artArmy = try ArmySystem.recruitProfessional(&world, tur, in: cap, unit: art.id).get()
        let artReg = try XCTUnwrap(world.military.armies.regiments[Int(artArmy.rawValue)].last)
        XCTAssertEqual(artReg.homeProvince, cap)
        XCTAssertEqual(artReg.burgherMen, art.maxMen)
        XCTAssertEqual(artReg.nobleMen, 0)
        XCTAssertLessThan(classPop(world, in: cap, .burghers), burBeforeArt)

        // 4. Disbanding returns all professional soldiers back to their home province pops.
        let peasBeforeDisband = classPop(world, in: cap, .peasants)
        let nobBeforeDisband = classPop(world, in: cap, .nobles)
        let burBeforeDisband = classPop(world, in: cap, .burghers)
        let mpBeforeDisband = world.military.manpower[tur.index]
        ArmySystem.disband(&world, army: infArmy)
        XCTAssertGreaterThan(classPop(world, in: cap, .peasants), peasBeforeDisband)
        XCTAssertGreaterThan(classPop(world, in: cap, .nobles), nobBeforeDisband)
        XCTAssertGreaterThan(classPop(world, in: cap, .burghers), burBeforeDisband)
        XCTAssertGreaterThan(world.military.manpower[tur.index], mpBeforeDisband)
    }

    func testReinforcingDrawsFromHomeProvinceFirstThenOtherProvinces() throws {
        var world = Scenario1453.makeWorld()
        let fra = try XCTUnwrap(world.countries.id(forTag: "FRA"))
        let owned = world.provinces(ownedBy: fra)
        XCTAssertGreaterThanOrEqual(owned.count, 3)
        let home = owned[0]
        let station = owned[1]
        world.countries.treasury[fra.index] = 10_000
        // Clear existing armies so supply limit doesn't cause attrition.
        for aid in world.military.armies(of: fra) {
            world.military.armies.remove(aid)
        }
        ArmySystem.settle(&world)

        let inf = try XCTUnwrap(world.military.unit("infantry"))
        let armyId = try ArmySystem.recruitProfessional(&world, fra, in: home, unit: inf.id).get()
        let aIdx = Int(armyId.rawValue)
        // Move army to another friendly province and wound/deplete it to 500 men.
        world.military.armies.province[aIdx] = station
        _ = world.military.armies.regiments[aIdx][0].takeLosses(500)
        XCTAssertEqual(world.military.armies.regiments[aIdx][0].men, 500)

        let homePeasBefore = classPop(world, in: home, .peasants)
        let stationPeasBefore = classPop(world, in: station, .peasants)
        var rng = GameRandom(seed: 101)
        ArmySystem.runMonthly(&world, date: GameDate(year: 1453, month: 6, day: 1), random: &rng)

        // Regiment reinforced from home province first, leaving station untouched.
        XCTAssertGreaterThan(world.military.armies.regiments[aIdx][0].men, 500)
        XCTAssertLessThan(classPop(world, in: home, .peasants), homePeasBefore)
        XCTAssertEqual(classPop(world, in: station, .peasants), stationPeasBefore, accuracy: 0.5)

        // Now occupy `home` so reinforcement must fall back to other owned provinces.
        let eng = try XCTUnwrap(world.countries.id(forTag: "ENG"))
        world.provinces.occupiedBy[home.index] = eng
        let homePeasWhileOccupied = classPop(world, in: home, .peasants)
        let totalOtherPeasBefore = owned.dropFirst().reduce(0.0) { $0 + classPop(world, in: $1, .peasants) }
        let menBeforeFallback = world.military.armies.regiments[aIdx][0].men

        ArmySystem.runMonthly(&world, date: GameDate(year: 1453, month: 7, day: 1), random: &rng)

        XCTAssertGreaterThan(world.military.armies.regiments[aIdx][0].men, menBeforeFallback)
        XCTAssertEqual(classPop(world, in: home, .peasants), homePeasWhileOccupied, accuracy: 0.5)
        let totalOtherPeasAfter = owned.dropFirst().reduce(0.0) { $0 + classPop(world, in: $1, .peasants) }
        XCTAssertLessThan(totalOtherPeasAfter, totalOtherPeasBefore)
    }

    func testWoundedReturnOverThreeMonthsAndDeadDoNot() throws {
        var world = Scenario1453.makeWorld()
        let tur = try XCTUnwrap(world.countries.id(forTag: "TUR"))
        let cap = try XCTUnwrap(world.countries.capital[tur.index])

        let peasStart = classPop(world, in: cap, .peasants)
        let nobStart = classPop(world, in: cap, .nobles)

        // Record 900 peasant + 300 noble battle casualties on a winning side (1/3 wounded = 300p + 100n; 2/3 dead = 600p + 200n).
        ArmySystem.recordCasualties(
            &world,
            province: cap,
            peasants: 900,
            nobles: 300,
            burghers: 0,
            woundedRate: ArmyModel.woundedShareVictory
        )

        XCTAssertEqual(world.military.provinceManpower.woundedTotal(in: cap), 400)
        XCTAssertEqual(world.military.provinceManpower.warDeadPeasants[cap.index], 600, accuracy: 1.0)
        XCTAssertEqual(world.military.provinceManpower.warDeadNobles[cap.index], 200, accuracy: 1.0)

        // Advance 3 months of wounded recovery: wounded return evenly (1/3 each month).
        ArmySystem.advanceWoundedRecovery(&world)
        XCTAssertEqual(classPop(world, in: cap, .peasants), peasStart + 100, accuracy: 1.5)
        XCTAssertEqual(classPop(world, in: cap, .nobles), nobStart + 33.3, accuracy: 1.5)

        ArmySystem.advanceWoundedRecovery(&world)
        ArmySystem.advanceWoundedRecovery(&world)
        XCTAssertEqual(world.military.provinceManpower.woundedTotal(in: cap), 0)
        XCTAssertEqual(classPop(world, in: cap, .peasants), peasStart + 300, accuracy: 2.0)
        XCTAssertEqual(classPop(world, in: cap, .nobles), nobStart + 100, accuracy: 2.0)

        // Dead do not return on month 4.
        ArmySystem.advanceWoundedRecovery(&world)
        XCTAssertEqual(classPop(world, in: cap, .peasants), peasStart + 300, accuracy: 2.0)
        XCTAssertEqual(world.military.provinceManpower.warDeadPeasants[cap.index], 600, accuracy: 1.0)

        // Defeat wounded rate is strictly smaller than victory; destroyed/attrition is 0%.
        XCTAssertLessThan(ArmyModel.woundedShareDefeat, ArmyModel.woundedShareVictory)
        let capWoundedBeforeAttr = world.military.provinceManpower.woundedTotal(in: cap)
        ArmySystem.recordCasualties(&world, province: cap, peasants: 500, woundedRate: 0.0)
        XCTAssertEqual(world.military.provinceManpower.woundedTotal(in: cap), capWoundedBeforeAttr)
        XCTAssertEqual(world.military.provinceManpower.warDeadPeasants[cap.index], 1100, accuracy: 1.0)
    }

    func testSmallCountryRunsOutOfMenAfterLosingArmies() throws {
        var world = Scenario1453.makeWorld()
        let ser = try XCTUnwrap(world.countries.id(forTag: "SER"))
        let cap = try XCTUnwrap(world.countries.capital[ser.index])
        world.countries.treasury[ser.index] = 50_000
        let inf = try XCTUnwrap(world.military.unit("infantry"))

        // Clear starting army so we can cleanly test raising and losing waves.
        for aid in world.military.armies(of: ser) {
            world.military.armies.remove(aid)
        }
        ArmySystem.settle(&world)
        let initialMP = world.military.manpower[ser.index]
        XCTAssertGreaterThan(initialMP, 2_000)

        // Repeatedly raise infantry and wipe them out (stackwipe: 0% wounded).
        var wavesRaised = 0
        while wavesRaised < 20 {
            guard case .success(let aid) = ArmySystem.recruitProfessional(&world, ser, in: cap, unit: inf.id) else {
                break
            }
            wavesRaised += 1
            let aIdx = Int(aid.rawValue)
            for reg in world.military.armies.regiments[aIdx] {
                ArmySystem.recordCasualties(
                    &world,
                    province: reg.homeProvince ?? cap,
                    peasants: reg.peasantMen,
                    nobles: reg.nobleMen,
                    burghers: reg.burgherMen,
                    woundedRate: 0.0
                )
            }
            world.military.armies.remove(aid)
            ArmySystem.refreshManpower(&world, ser)
        }

        // Serbia runs out of fit peasants well before 20 waves and is refused further infantry recruitment.
        XCTAssertGreaterThan(wavesRaised, 0)
        XCTAssertLessThan(wavesRaised, 12)
        XCTAssertLessThan(ArmySystem.manpowerComponents(world, ser).availablePeasants, Double(inf.maxMen))
        XCTAssertEqual(ArmySystem.recruitRefusal(world, ser, in: cap, unit: inf.id), .notEnoughManpower)

        // A monthly military tick does NOT refill manpower on a 10-year timer.
        let mpExhausted = world.military.manpower[ser.index]
        var rng = GameRandom(seed: 42)
        ArmySystem.runMonthly(&world, date: GameDate(year: 1453, month: 7, day: 1), random: &rng)
        XCTAssertEqual(world.military.manpower[ser.index], mpExhausted, accuracy: 1.0)

        // Albania starts with 3,000 men serving out of ~61k pop, leaving 0 fit peasants and unable to recruit infantry.
        let alb = try XCTUnwrap(world.countries.id(forTag: "ALB"))
        let albCap = try XCTUnwrap(world.countries.capital[alb.index])
        XCTAssertEqual(ArmySystem.manpowerComponents(world, alb).availablePeasants, 0, accuracy: 1.0)
        XCTAssertEqual(ArmySystem.recruitRefusal(world, alb, in: albCap, unit: inf.id, checkMoney: false), .notEnoughManpower)
    }

    func testPopulationAndTaxFallWithHeavyLosses() throws {
        var world = Scenario1453.makeWorld()
        let ser = try XCTUnwrap(world.countries.id(forTag: "SER"))
        let owned = world.provinces(ownedBy: ser)
        let cap = try XCTUnwrap(world.countries.capital[ser.index])
        world.countries.treasury[ser.index] = 50_000

        // Run one economy tick to establish baseline monthly income & population.
        EconomySystem.runMonthly(&world)
        let popBefore = owned.reduce(0.0) { $0 + world.provinces.population[$1.index] }
        let incomeBefore = world.countries.lastMonthlyIncome[ser.index]

        // Raise multiple regiments and levies and lose them in battle (heavy casualties).
        _ = ArmySystem.raiseAllLevies(&world, ser)
        let inf = try XCTUnwrap(world.military.unit("infantry"))
        for _ in 0..<4 {
            if case .success(let aid) = ArmySystem.recruitProfessional(&world, ser, in: cap, unit: inf.id) {
                let aIdx = Int(aid.rawValue)
                for reg in world.military.armies.regiments[aIdx] {
                    ArmySystem.recordCasualties(
                        &world,
                        province: reg.homeProvince ?? cap,
                        peasants: reg.peasantMen,
                        nobles: reg.nobleMen,
                        burghers: reg.burgherMen,
                        woundedRate: 0.0
                    )
                }
                world.military.armies.remove(aid)
            }
        }
        for aid in world.military.armies(of: ser) {
            world.military.armies.remove(aid)
        }
        ArmySystem.settle(&world)

        // Re-run economy tick: fewer people remain to work and pay tax.
        EconomySystem.runMonthly(&world)
        let popAfter = owned.reduce(0.0) { $0 + world.provinces.population[$1.index] }
        let incomeAfter = world.countries.lastMonthlyIncome[ser.index]

        XCTAssertLessThan(popAfter, popBefore - 2_000)
        XCTAssertLessThan(incomeAfter, incomeBefore)
    }

    func testShipCrewsDrawnFromCoastalBurghersAndReturnedOnCancel() throws {
        var world = Scenario1453.makeWorld()
        let ven = try XCTUnwrap(world.countries.id(forTag: "VEN"))
        let port = try XCTUnwrap(world.provinces(ownedBy: ven).first { world.hasSeaAccess($0) && world.dockCapacity(in: $0) > 0 })
        let galleyId = try XCTUnwrap(world.navy.shipByKey["galley"])
        world.countries.treasury[ven.index] = 10_000

        let burghersBefore = classPop(world, in: port, .burghers)
        let res = NavySystem.startShipConstruction(&world, ven, in: port, type: galleyId)
        if case .failure(let err) = res {
            XCTFail("Expected Venice to build galley, got \(err)")
            return
        }
        let burghersAfterBuild = classPop(world, in: port, .burghers)
        XCTAssertLessThan(burghersAfterBuild, burghersBefore)

        // Cancelling ship construction returns the burgher crew to the port's pops.
        let idx = world.navy.constructions.count - 1
        XCTAssertTrue(NavySystem.cancelShipConstruction(&world, at: idx))
        let burghersAfterCancel = classPop(world, in: port, .burghers)
        XCTAssertGreaterThan(burghersAfterCancel, burghersAfterBuild)
    }

    func testStarting1453ManpowerFitsMajorRealms() throws {
        let world = Scenario1453.makeWorld()
        for tag in ["TUR", "FRA", "ENG", "MNG", "VEN"] {
            let cid = try XCTUnwrap(world.countries.id(forTag: tag))
            XCTAssertGreaterThan(world.military.maxManpower[cid.index], 10_000, "\(tag) maxManpower")
            XCTAssertGreaterThan(world.military.manpower[cid.index], 5_000, "\(tag) starting available manpower")
        }
    }

    func testSaveLoadRoundTripPreservesRealPeopleManpowerAndWounded() throws {
        let world = Scenario1453.makeWorld()
        let sim = Simulation(world: world, startDate: Scenario1453.startDate, seed: 2092)
        let tur = try XCTUnwrap(sim.world.countries.id(forTag: "TUR"))
        let cap = try XCTUnwrap(sim.world.countries.capital[tur.index])
        sim.world.countries.treasury[tur.index] = 10_000

        let cav = try XCTUnwrap(sim.world.military.unit("cavalry"))
        let aid = try ArmySystem.recruitProfessional(&sim.world, tur, in: cap, unit: cav.id).get()
        ArmySystem.recordCasualties(
            &sim.world,
            province: cap,
            peasants: 600,
            nobles: 150,
            burghers: 90,
            woundedRate: ArmyModel.woundedShareVictory
        )
        ArmySystem.refreshManpower(&sim.world, tur)

        let data = try SaveStorage.encodeArchive(sim, name: "SoldiersRoundTrip", playerTag: "TUR")
        let (loaded, meta) = try SaveStorage.decodeArchive(from: data)
        XCTAssertEqual(meta.formatVersion, SaveSnapshot.currentFormatVersion)
        XCTAssertEqual(loaded.world.military.provinceManpower, sim.world.military.provinceManpower)
        XCTAssertEqual(loaded.world.military.manpower[tur.index], sim.world.military.manpower[tur.index], accuracy: 0.1)

        let origReg: Regiment = try XCTUnwrap(sim.world.military.armies.regiments[Int(aid.rawValue)].last)
        let loadedReg: Regiment = try XCTUnwrap(loaded.world.military.armies.regiments[Int(aid.rawValue)].last)
        XCTAssertEqual(loadedReg, origReg)
    }
}
