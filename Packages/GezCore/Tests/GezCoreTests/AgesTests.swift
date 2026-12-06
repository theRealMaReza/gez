import XCTest
@testable import GezCore

final class AgesTests: XCTestCase {

    private func country(_ tag: String, in world: World) throws -> CountryID {
        let idx = try XCTUnwrap(world.countries.tag.firstIndex(of: tag), "Missing tag \(tag)")
        return CountryID(idx)
    }

    // MARK: - Transitions & Historical Triggers

    func testStartsInDiscoveryAndTransitionsOnReformationAndDates() throws {
        var world = try Scenario1453.loadBundled()
        XCTAssertEqual(world.ages.currentAge, .discovery)
        XCTAssertEqual(world.ages.ageStartDate, Scenario1453.startDate)

        var rng = GameRandom(seed: 2502)

        // Before Reformation starts (1505), still Age of Discovery.
        world.faith.reformationStarted = false
        AgesSystem.runMonthly(&world, date: GameDate(year: 1505, month: 6, day: 1), random: &rng)
        XCTAssertEqual(world.ages.currentAge, .discovery)

        // Give Ottoman Empire splendor and unlock a Discovery bonus before transitioning.
        let tur = try country("TUR", in: world)
        world.ages.splendor[tur.index] = 500.0
        XCTAssertTrue(AgesSystem.unlockBonus(3, for: tur, in: &world).isValid)
        XCTAssertTrue(world.ages.hasBonus(3, for: tur))

        // When the game's existing Reformation triggers, Age of Reformation begins and resets splendor/bonuses.
        world.faith.reformationStarted = true
        AgesSystem.runMonthly(&world, date: GameDate(year: 1517, month: 11, day: 1), random: &rng)
        XCTAssertEqual(world.ages.currentAge, .reformation)
        XCTAssertEqual(world.ages.ageStartDate, GameDate(year: 1517, month: 11, day: 1))
        XCTAssertFalse(world.ages.hasBonus(3, for: tur))
        XCTAssertLessThan(world.ages.splendor[tur.index], 50.0)

        // 1610 -> Age of Absolutism.
        AgesSystem.runMonthly(&world, date: GameDate(year: 1610, month: 1, day: 1), random: &rng)
        XCTAssertEqual(world.ages.currentAge, .absolutism)

        // 1710 -> Age of Revolutions.
        AgesSystem.runMonthly(&world, date: GameDate(year: 1710, month: 1, day: 1), random: &rng)
        XCTAssertEqual(world.ages.currentAge, .revolutions)
    }

    // MARK: - Per-Age Rule Changes

    func testEachAgeAppliesItsHistoricalRuleChanges() throws {
        var world = try Scenario1453.loadBundled()
        let tur = try country("TUR", in: world)
        let hun = try country("HUN", in: world)
        let hunProv = try XCTUnwrap(world.provinces(ownedBy: hun).first)

        // Age of Discovery: -20% claim fabrication work time & +10% trade profit.
        XCTAssertEqual(world.ages.currentAge, .discovery)
        XCTAssertEqual(world.ages.claimFabricateMultiplier(), 0.80, accuracy: 0.001)
        XCTAssertEqual(world.ages.tradeProfitModifier(for: tur), 0.10, accuracy: 0.001)
        let discoveryFab = DiplomatRules.fabricateWorkDays(from: tur, on: hunProv, in: world)

        // Age of Reformation: +25% missionary strength, -15% holy war peace cost & AE, normal claim time.
        AgesSystem.transition(to: .reformation, date: GameDate(year: 1518, month: 1, day: 1), in: &world)
        let refFab = DiplomatRules.fabricateWorkDays(from: tur, on: hunProv, in: world)
        XCTAssertGreaterThan(refFab, discoveryFab)
        XCTAssertEqual(world.ages.missionaryStrengthMultiplier(for: tur), 1.25, accuracy: 0.001)
        XCTAssertEqual(world.ages.holyWarPeaceCostMultiplier(), 0.85, accuracy: 0.001)
        XCTAssertEqual(world.ages.holyWarAEMultiplier(), 0.85, accuracy: 0.001)

        // Age of Absolutism: -15% stability cost, -10% province peace cost, +15% AE decay.
        let refStabCost = GovernmentSystem.stabilityCost(world, tur)
        AgesSystem.transition(to: .absolutism, date: GameDate(year: 1610, month: 1, day: 1), in: &world)
        let absStabCost = GovernmentSystem.stabilityCost(world, tur)
        XCTAssertLessThan(absStabCost, refStabCost)
        XCTAssertEqual(world.ages.aeDecayMultiplier(), 1.15, accuracy: 0.001)
        XCTAssertEqual(world.ages.provincePeaceCostMultiplier(for: tur, against: hun, in: world), 0.90, accuracy: 0.001)

        // Age of Revolutions: +1.5 non-accepted culture unrest, +10% tech research, +15% army morale.
        AgesSystem.transition(to: .revolutions, date: GameDate(year: 1710, month: 1, day: 1), in: &world)
        XCTAssertEqual(world.ages.nonAcceptedCultureUnrestDelta(), 1.5, accuracy: 0.001)
        XCTAssertEqual(world.ages.techResearchMultiplier(for: tur), 1.10, accuracy: 0.001)
        XCTAssertEqual(world.ages.armyMoraleMultiplier(for: tur), 1.15, accuracy: 0.001)
    }

    // MARK: - Goals, Splendor, Bonuses & PlayerOrder

    func testGoalsEarnSplendorAndPlayerOrderUnlocksBonus() throws {
        let session = try GameSession(tag: "TUR", seed: 2503)
        let tur = try XCTUnwrap(session.playerCountry)

        // Goals are evaluated at start; Ottomans meet several Discovery goals (large realm, income, etc.).
        let met = session.world.ages.metGoalCount(for: tur)
        XCTAssertGreaterThan(met, 0)
        XCTAssertEqual(
            session.world.ages.monthlySplendorGain(for: tur),
            AgeRules.baseMonthlySplendor + Double(met) * AgeRules.splendorPerMetGoal,
            accuracy: 0.001
        )

        // Cannot unlock without 400 splendor.
        session.simulation.world.ages.splendor[tur.index] = 100.0
        XCTAssertFalse(session.perform(.unlockAgeBonus(index: 3)).ok)

        // With 450 splendor, unlock Discovery bonus #3 ("Diplomatic Reach", +1 diplomat).
        let baseDip = session.world.diplomacy.diplomatCapacity(for: tur, in: session.world)
        session.simulation.world.ages.splendor[tur.index] = 450.0
        let res = session.perform(.unlockAgeBonus(index: 3))
        XCTAssertTrue(res.ok, res.reason)
        XCTAssertTrue(session.world.ages.hasBonus(3, for: tur))
        XCTAssertEqual(session.world.ages.splendor[tur.index], 50.0, accuracy: 0.01)
        XCTAssertEqual(session.world.diplomacy.diplomatCapacity(for: tur, in: session.world), baseDip + 1)

        // Cannot unlock the same bonus twice.
        session.simulation.world.ages.splendor[tur.index] = 500.0
        XCTAssertFalse(session.perform(.unlockAgeBonus(index: 3)).ok)
    }

    // MARK: - Save/Load & Determinism

    func testSaveLoadAndDeterminismForAges() throws {
        let simA = Simulation(world: try Scenario1453.loadBundled(), startDate: Scenario1453.startDate, seed: 2504)
        let simB = Simulation(world: try Scenario1453.loadBundled(), startDate: Scenario1453.startDate, seed: 2504)

        simA.advance(days: 95)
        simB.advance(days: 95)
        XCTAssertEqual(WorldChecksum(simA), WorldChecksum(simB))
        XCTAssertEqual(simA.world.ages, simB.world.ages)

        let snap = SaveSnapshot(capturing: simA)
        XCTAssertEqual(snap.formatVersion, SaveSnapshot.currentFormatVersion)
        let data = try JSONEncoder().encode(snap)
        let decoded = try JSONDecoder().decode(SaveSnapshot.self, from: data)
        let restored = try decoded.restore()

        XCTAssertEqual(restored.world.ages, simA.world.ages)
        XCTAssertEqual(WorldChecksum(restored), WorldChecksum(simA))

        // Older format version is refused.
        var oldSnap = decoded
        oldSnap.formatVersion = SaveSnapshot.currentFormatVersion - 1
        XCTAssertThrowsError(try oldSnap.restore())
    }
}
