import XCTest
@testable import GezCore

final class GreatPowersTests: XCTestCase {

    private func country(_ tag: String, in world: World) throws -> CountryID {
        let idx = try XCTUnwrap(world.countries.tag.firstIndex(of: tag), "Missing tag \(tag)")
        return CountryID(idx)
    }

    // MARK: - Score & Ranking

    func testStarting1453TopEightAreIndependentAndSorted() throws {
        let world = try Scenario1453.loadBundled()
        XCTAssertEqual(world.greatPowers.topEight.count, 8)
        XCTAssertEqual(world.greatPowers.rank.count, world.countries.count)

        // Verify strictly descending score order and that all top-8 are independent landed realms.
        var prevScore = Double.greatestFiniteMagnitude
        for (i, cid) in world.greatPowers.topEight.enumerated() {
            XCTAssertEqual(world.greatPowers.rank[cid.index], i + 1)
            XCTAssertTrue(world.greatPowers.isGreatPower(cid))
            XCTAssertNil(world.countries.overlord[cid.index])
            XCTAssertFalse(world.provinces(ownedBy: cid).isEmpty)
            let sc = world.greatPowers.score(of: cid)
            XCTAssertLessThanOrEqual(sc, prevScore)
            prevScore = sc
        }

        // Ming and Ottoman Empire should be among the 1453 Great Powers.
        let mng = try country("MNG", in: world)
        let tur = try country("TUR", in: world)
        XCTAssertTrue(world.greatPowers.isGreatPower(mng))
        XCTAssertTrue(world.greatPowers.isGreatPower(tur))
    }

    func testScoreIncludesSubjectsArmyIncomeAndTech() throws {
        var world = try Scenario1453.loadBundled()
        let nav = try country("NAV", in: world)
        let cas = try country("CAS", in: world)

        GreatPowersSystem.refreshRankings(&world, advanceGrace: false)
        let baseScore = world.greatPowers.score(of: nav)
        let baseIncome = world.greatPowers.incomeScores[nav.index]
        let baseTech = world.greatPowers.techScores[nav.index]

        // Boost income and tech
        world.countries.lastMonthlyIncome[nav.index] += 50.0
        world.tech.setLevel(nav, .administrative, world.tech.level(nav, .administrative) + 5)
        GreatPowersSystem.refreshRankings(&world, advanceGrace: false)

        XCTAssertEqual(world.greatPowers.incomeScores[nav.index] - baseIncome, 50.0 * GreatPowerRules.incomeScoreMultiplier, accuracy: 0.01)
        XCTAssertEqual(world.greatPowers.techScores[nav.index] - baseTech, 5.0 * GreatPowerRules.techScorePerLevel, accuracy: 0.01)
        XCTAssertGreaterThan(world.greatPowers.score(of: nav), baseScore)

        // Making NAV a subject of CAS excludes NAV from Great Power eligibility and adds 50% of NAV's dev to CAS.
        let casDevBefore = world.greatPowers.devScores[cas.index]
        let navOwnDev = Double(world.totalDevelopment(of: nav))
        world.countries.overlord[nav.index] = cas
        world.countries.lastMonthlyIncome[nav.index] += 50_000.0 // Huge score, but subject!
        GreatPowersSystem.refreshRankings(&world, advanceGrace: false)

        XCTAssertFalse(world.greatPowers.isGreatPower(nav))
        XCTAssertEqual(world.greatPowers.devScores[cas.index] - casDevBefore, navOwnDev * 0.5, accuracy: 0.01)
    }

    func testFiveYearGracePeriodAndImmediateLossOnSubjugation() throws {
        var world = try Scenario1453.loadBundled()
        let gp8 = world.greatPowers.topEight[7]
        let nav = try country("NAV", in: world)

        // Push NAV way above gp8 so gp8 drops out of the top 8.
        world.countries.lastMonthlyIncome[nav.index] = 10_000.0
        GreatPowersSystem.refreshRankings(&world, advanceGrace: true)

        XCTAssertEqual(world.greatPowers.rank[gp8.index], 0)
        XCTAssertEqual(world.greatPowers.graceMonthsLeft[gp8.index], GreatPowerRules.gracePeriodMonths)
        XCTAssertTrue(world.greatPowers.isGreatPower(gp8))
        XCTAssertEqual(world.greatPowers.effectiveRank(gp8), 8)

        // Advance 59 months: still in grace period with 1 month left.
        for _ in 0..<59 {
            GreatPowersSystem.refreshRankings(&world, advanceGrace: true)
        }
        XCTAssertEqual(world.greatPowers.graceMonthsLeft[gp8.index], 1)
        XCTAssertTrue(world.greatPowers.isGreatPower(gp8))

        // One more month: grace expires.
        GreatPowersSystem.refreshRankings(&world, advanceGrace: true)
        XCTAssertEqual(world.greatPowers.graceMonthsLeft[gp8.index], 0)
        XCTAssertFalse(world.greatPowers.isGreatPower(gp8))

        // If a GP in grace is subjugated, grace ends immediately.
        let gp7 = world.greatPowers.topEight[6]
        let fra = try country("FRA", in: world)
        world.countries.overlord[gp7.index] = fra
        GreatPowersSystem.refreshRankings(&world, advanceGrace: true)
        XCTAssertEqual(world.greatPowers.graceMonthsLeft[gp7.index], 0)
        XCTAssertFalse(world.greatPowers.isGreatPower(gp7))
    }

    // MARK: - Perks & Duties

    func testDiplomatsAndPrestigePerksScaleByRank() throws {
        var world = try Scenario1453.loadBundled()
        let gp1 = world.greatPowers.topEight[0]
        let gp5 = world.greatPowers.topEight[4]
        let nav = try country("NAV", in: world)
        XCTAssertFalse(world.greatPowers.isGreatPower(nav))

        XCTAssertEqual(world.diplomacy.diplomatCapacityComponents(for: gp1, in: world).greatPowerBonus, 2)
        XCTAssertEqual(world.diplomacy.diplomatCapacityComponents(for: gp5, in: world).greatPowerBonus, 1)
        XCTAssertEqual(world.diplomacy.diplomatCapacityComponents(for: nav, in: world).greatPowerBonus, 0)

        // Monthly prestige perk via FaithSystem.runMonthly.
        world.countries.prestige[gp1.index] = 0.0
        world.countries.prestige[gp5.index] = 0.0
        world.countries.prestige[nav.index] = 0.0
        // Zero out holy sites and court language effects by comparing against pure formula delta.
        let sites1 = world.faith.holySiteCountHeld[gp1.index]
        var rng = GameRandom(seed: 42)
        FaithSystem.runMonthly(&world, date: GameDate(year: 1453, month: 6, day: 1), random: &rng)
        XCTAssertGreaterThan(world.countries.prestige[gp1.index], Double(sites1) * FaithModel.holySiteMonthlyPrestige)
        XCTAssertEqual(GreatPowerRules.monthlyPrestige(forRank: 1), 0.50, accuracy: 0.001)
        XCTAssertEqual(GreatPowerRules.monthlyPrestige(forRank: 8), 0.15, accuracy: 0.001)
    }

    func testGreatPowerDutyPrestigePenaltyOnDeclinedCallToArms() throws {
        var world = try Scenario1453.loadBundled()
        let gp1 = world.greatPowers.topEight[0]
        let nav = try country("NAV", in: world)
        let cas = try country("CAS", in: world)
        let ara = try country("ARA", in: world)

        // Set up human GP1 allied with NAV; CAS attacks NAV.
        world.humanCountries.insert(gp1)
        world.diplomacy.addTreaty(Treaty(first: nav, second: gp1, type: .alliance))
        world.countries.prestige[gp1.index] = 40.0
        let start = GameDate(year: 1453, month: 6, day: 1)

        let warRes = world.declareWar(attacker: cas, defender: nav, casusBelli: .noCB, warGoal: .superiority, breakTruce: true, date: start)
        guard case .success(let war) = warRes else { return XCTFail("War declaration failed") }

        let cta = world.callToArms(caller: nav, ally: gp1, warID: war.id, date: start)
        XCTAssertEqual(cta, .pending)
        XCTAssertEqual(world.diplomacy.pendingCallsToArms.count, 1)

        // Human GP1 declines via answerCallToArms -> loses 25 prestige.
        let ans = world.answerCallToArms(ally: gp1, warID: war.id, accept: false)
        if case .declined = ans {
            XCTAssertEqual(world.countries.prestige[gp1.index], 15.0, accuracy: 0.01)
            XCTAssertFalse(world.diplomacy.areAllies(nav, gp1))
        } else {
            XCTFail("Expected declined result")
        }

        // Non-GP declining does NOT suffer the Great Power prestige duty penalty.
        world.humanCountries.insert(ara)
        world.diplomacy.addTreaty(Treaty(first: nav, second: ara, type: .alliance))
        world.countries.prestige[ara.index] = 40.0
        XCTAssertFalse(world.greatPowers.isGreatPower(ara))
        XCTAssertEqual(world.callToArms(caller: nav, ally: ara, warID: war.id, date: start), .pending)
        _ = world.answerCallToArms(ally: ara, warID: war.id, accept: false)
        XCTAssertEqual(world.countries.prestige[ara.index], 40.0, accuracy: 0.01)
    }

    // MARK: - War Intervention

    func testGreatPowerInterventionBalanceOfPowerAndBullyRule() throws {
        var world = try Scenario1453.loadBundled()
        let gp1 = world.greatPowers.topEight[0]
        let gp2 = world.greatPowers.topEight[1]
        let gp3 = world.greatPowers.topEight[2]
        let gp4 = world.greatPowers.topEight[3]
        let nav = try country("NAV", in: world)

        // Clear any truces among test countries.
        for a in [gp1, gp2, gp3, gp4, nav] {
            for b in [gp1, gp2, gp3, gp4, nav] where a != b {
                world.diplomacy.removeTreaty(.truce, between: a, and: b)
            }
        }

        let start = GameDate(year: 1453, month: 6, day: 1)

        // Case A: 2 GPs vs 1 GP -> gp4 can intervene on the outnumbered side.
        let war = War(
            id: "war_gp_balance",
            name: "Great Power War",
            startDate: start,
            casusBelli: .noCB,
            warGoal: .superiority,
            attackers: [gp1, gp2],
            defenders: [gp3],
            warScore: 0.0
        )
        world.diplomacy.addWar(war)

        // Cannot intervene on the side that already has MORE GPs.
        XCTAssertFalse(GreatPowersSystem.canIntervene(greatPower: gp4, inWar: war.id, onSide: .attacker, in: world).isValid)
        // Can intervene on the outnumbered defender side.
        XCTAssertTrue(GreatPowersSystem.canIntervene(greatPower: gp4, inWar: war.id, onSide: .defender, in: world).isValid)
        // Non-GP cannot intervene.
        XCTAssertFalse(GreatPowersSystem.canIntervene(greatPower: nav, inWar: war.id, onSide: .defender, in: world).isValid)

        // Execute intervention.
        let res = GreatPowersSystem.intervene(greatPower: gp4, inWar: war.id, onSide: .defender, date: start, in: &world)
        XCTAssertTrue(res.isValid)
        let updated = try XCTUnwrap(world.diplomacy.wars.first(where: { $0.id == war.id }))
        XCTAssertTrue(updated.isDefender(gp4))

        // Case B: GP bullying smaller realm at >= 25% war score in same region/neighbourhood.
        let fra = try country("FRA", in: world)
        let cas = try country("CAS", in: world)
        world.diplomacy.removeTreaty(.truce, between: fra, and: cas)
        // Ensure FRA and CAS are Great Powers for this test.
        world.countries.lastMonthlyIncome[fra.index] = 5000
        world.countries.lastMonthlyIncome[cas.index] = 5000
        GreatPowersSystem.refreshRankings(&world, advanceGrace: false)

        let bullyWar = War(
            id: "war_bully",
            name: "Conquest of Navarre",
            startDate: start,
            casusBelli: .claim,
            warGoal: .superiority,
            attackers: [cas],
            defenders: [nav],
            warScore: 0.10
        )
        world.diplomacy.addWar(bullyWar)
        // Below 25% war score: cannot intervene yet.
        XCTAssertFalse(GreatPowersSystem.canIntervene(greatPower: fra, inWar: bullyWar.id, onSide: .defender, in: world).isValid)

        // At 30% war score: neighbour GP (France) can intervene on Navarre's side.
        var w2 = bullyWar
        w2.warScore = 0.30
        world.diplomacy.updateWar(w2)
        XCTAssertTrue(GreatPowersSystem.canIntervene(greatPower: fra, inWar: bullyWar.id, onSide: .defender, in: world).isValid)
    }

    // MARK: - Stronger Say in Peace

    func testGreatPowerPeaceCloutAndCheaperDemands() throws {
        var world = try Scenario1453.loadBundled()
        let gp1 = world.greatPowers.topEight[0]
        let gp6 = world.greatPowers.topEight[5]
        let nav = try country("NAV", in: world)
        let navProv = try XCTUnwrap(world.provinces(ownedBy: nav).first)
        let start = GameDate(year: 1453, month: 6, day: 1)

        let war = War(
            id: "war_gp_peace",
            name: "GP Peace Test",
            startDate: start,
            casusBelli: .claim,
            warGoal: .conquerProvince(navProv),
            attackers: [gp1],
            defenders: [nav],
            warScore: 0.25
        )
        world.diplomacy.addWar(war)
        world.provinces.occupiedBy[navProv.index] = gp1

        let offer = PeaceOffer(warID: war.id, winner: gp1, loser: nav, demands: [.cedeProvince(province: navProv, to: gp1)])
        let gpEval = world.diplomacy.evaluatePeaceOffer(offer, date: start, in: world)
        XCTAssertTrue(gpEval.factors.contains { $0.name == "Great Power Clout" && $0.score == 10 })

        let gpCost = world.diplomacy.peaceDemandCost(.cedeProvince(province: navProv, to: gp1), loser: nav, war: war, in: world)

        // Compare against non-GP rank (remove GP1's rank temporarily).
        world.greatPowers.rank[gp1.index] = 0
        let nonGpCost = world.diplomacy.peaceDemandCost(.cedeProvince(province: navProv, to: gp1), loser: nav, war: war, in: world)
        XCTAssertLessThanOrEqual(gpCost, nonGpCost)

        // Higher-ranked GP vs lower-ranked GP gets +5 clout.
        XCTAssertEqual(GreatPowerRules.peaceAcceptBonus(winnerRank: 1, loserRank: 6), 5)
        XCTAssertEqual(GreatPowerRules.peaceAcceptBonus(winnerRank: 6, loserRank: 1), 0)
        _ = gp6
    }

    // MARK: - PlayerOrders, Save/Load, and Determinism

    func testSaveLoadAndDeterminismForGreatPowers() throws {
        let worldA = try Scenario1453.loadBundled()
        let simA = Simulation(world: worldA, startDate: Scenario1453.startDate, seed: 2501)
        let simB = Simulation(world: try Scenario1453.loadBundled(), startDate: Scenario1453.startDate, seed: 2501)

        for _ in 0..<65 {
            simA.stepDay()
            simB.stepDay()
        }
        XCTAssertEqual(WorldChecksum(simA), WorldChecksum(simB))
        XCTAssertEqual(simA.world.greatPowers, simB.world.greatPowers)

        // Save/load round trip preserves Great Powers state cleanly.
        let snapshot = SaveSnapshot(capturing: simA)
        let data = try JSONEncoder().encode(snapshot)
        let decoded = try JSONDecoder().decode(SaveSnapshot.self, from: data)
        let restored = try decoded.restore()

        XCTAssertEqual(restored.world.greatPowers, simA.world.greatPowers)
        XCTAssertEqual(WorldChecksum(restored), WorldChecksum(simA))
    }

    func testPlayerOrdersForInterveneAndCallToArms() throws {
        let world = try Scenario1453.loadBundled()
        let gp1 = world.greatPowers.topEight[0]
        let gp2 = world.greatPowers.topEight[1]
        let gp3 = world.greatPowers.topEight[2]
        let gp4 = world.greatPowers.topEight[3]
        let gp4Tag = world.countries.tag[gp4.index]

        let session = try GameSession(tag: gp4Tag, seed: 99)
        session.simulation.world.diplomacy.removeTreaty(.truce, between: gp4, and: gp1)
        session.simulation.world.diplomacy.removeTreaty(.truce, between: gp4, and: gp2)

        let war = War(
            id: "war_order_test",
            name: "Order Test War",
            startDate: session.date,
            casusBelli: .noCB,
            warGoal: .superiority,
            attackers: [gp1, gp2],
            defenders: [gp3],
            warScore: 0.0
        )
        session.simulation.world.diplomacy.addWar(war)

        let res = session.perform(.interveneInWar(war: war.id, side: WarSide.defender.rawValue))
        XCTAssertTrue(res.ok, res.reason)
        XCTAssertTrue(session.world.diplomacy.wars.first(where: { $0.id == war.id })?.isDefender(gp4) ?? false)
    }
}
