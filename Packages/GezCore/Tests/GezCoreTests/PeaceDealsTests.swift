import XCTest
@testable import GezCore

/// Phase 22: new peace demands (humiliate, change religion, status quo), the
/// EU4 separate-peace rule and the accept meter's advice.
final class PeaceDealsTests: XCTestCase {

    private let date = GameDate(year: 1453, month: 7, day: 1)

    /// Castile attacks Navarre; Portugal joins Navarre as an ally.
    private func castileNavarrePortugal(_ world: inout World) -> (war: War, cas: CountryID, nav: CountryID, por: CountryID)? {
        guard let cas = world.countries.id(forTag: "CAS"),
              let nav = world.countries.id(forTag: "NAV"),
              let por = world.countries.id(forTag: "POR") else { return nil }
        world.diplomacy.removeTreaty(.truce, between: cas, and: por)
        world.diplomacy.removeTreaty(.truce, between: cas, and: nav)
        world.diplomacy.addTreaty(Treaty(first: nav, second: por, type: .alliance))
        guard case .success(let war) = world.declareWar(attacker: cas, defender: nav, casusBelli: .noCB,
                                                        warGoal: .superiority, date: GameDate(year: 1453, month: 6, day: 1))
        else { return nil }
        _ = world.callToArms(caller: nav, ally: por, warID: war.id)
        guard let live = world.diplomacy.wars.first(where: { $0.id == war.id }), live.isDefender(por) else { return nil }
        return (live, cas, nav, por)
    }

    private func setWarScore(_ world: inout World, _ warID: String, attacker: Double) {
        if let i = world.diplomacy.wars.firstIndex(where: { $0.id == warID }) {
            world.diplomacy.wars[i].warScore = attacker
        }
    }

    // MARK: Humiliate

    func testHumiliateSwapsPrestigeCostsStabilityAndOpinion() throws {
        var world = Scenario1453.makeWorld()
        let s = try XCTUnwrap(castileNavarrePortugal(&world))
        XCTAssertEqual(world.diplomacy.peaceDemandCost(.humiliate, loser: s.nav, war: s.war, in: world), PeaceModel.humiliateCost)

        world.countries.prestige[s.cas.index] = 10
        world.countries.prestige[s.nav.index] = 10
        world.government.stability[s.nav.index] = 1
        // A war already leaves Navarre at the lowest opinion; start from neutral.
        world.diplomacy.setOpinion(of: s.cas, by: s.nav, value: 0)
        let opinionBefore = world.diplomacy.opinion(of: s.cas, by: s.nav)

        let res = world.executePeaceTreaty(PeaceOffer(warID: s.war.id, winner: s.cas, loser: s.nav, demands: [.humiliate]),
                                           date: date, forceAccept: true)
        if case .failure(let e) = res { XCTFail("Humiliation failed: \(e)") }
        XCTAssertEqual(world.countries.prestige[s.cas.index], 35, accuracy: 0.001)
        XCTAssertEqual(world.countries.prestige[s.nav.index], -15, accuracy: 0.001)
        XCTAssertEqual(world.government.stability[s.nav.index], 0)
        XCTAssertLessThan(world.diplomacy.opinion(of: s.cas, by: s.nav), opinionBefore)
        XCTAssertNil(world.diplomacy.activeWar(between: s.cas, and: s.nav), "Leaders' peace ends the war")
    }

    // MARK: Change religion

    func testChangeReligionOnlyInHolyWarsAndConvertsTheLoser() throws {
        var world = Scenario1453.makeWorld()
        // Not a holy war: refused.
        let s = try XCTUnwrap(castileNavarrePortugal(&world))
        world.countries.religion[s.nav.index] = .sunni
        let bad = world.executePeaceTreaty(PeaceOffer(warID: s.war.id, winner: s.cas, loser: s.nav, demands: [.changeReligion]),
                                           date: date, forceAccept: true)
        guard case .failure(.invalidDemand) = bad else { return XCTFail("Expected refusal outside a holy war, got \(bad)") }

        // Holy war: Castile against Muslim Granada.
        let cas = s.cas
        let gra = try XCTUnwrap(world.countries.id(forTag: "GRA"))
        world.diplomacy.removeTreaty(.truce, between: cas, and: gra)
        guard case .success(let holy) = world.declareWar(attacker: cas, defender: gra, casusBelli: .holyWar,
                                                         warGoal: .superiority, date: date)
        else { return XCTFail("Holy war not declared") }
        XCTAssertNotEqual(world.countries.religion[gra.index], world.countries.religion[cas.index])
        let cost = world.diplomacy.peaceDemandCost(.changeReligion, loser: gra, war: holy, in: world)
        XCTAssertGreaterThanOrEqual(cost, PeaceModel.religionMinCost)
        XCTAssertLessThanOrEqual(cost, PeaceModel.religionMaxCost)

        // The meter names the faith as a reason to refuse.
        setWarScore(&world, holy.id, attacker: 0.9)
        let eval = world.diplomacy.evaluatePeaceOffer(PeaceOffer(warID: holy.id, winner: cas, loser: gra, demands: [.changeReligion]),
                                                      date: GameDate(year: 1454, month: 1, day: 1), in: world)
        XCTAssertTrue(eval.factors.contains { $0.name == "Faith at Stake" && $0.score == PeaceModel.faithRefusal })

        let ok = world.executePeaceTreaty(PeaceOffer(warID: holy.id, winner: cas, loser: gra, demands: [.changeReligion]),
                                          date: date, forceAccept: true)
        if case .failure(let e) = ok { XCTFail("Religion change failed: \(e)") }
        XCTAssertEqual(world.countries.religion[gra.index], world.countries.religion[cas.index])
    }

    // MARK: Status quo

    func testStatusQuoKeepsOnlyOccupiedCoresAndClaims() throws {
        var world = Scenario1453.makeWorld()
        let s = try XCTUnwrap(castileNavarrePortugal(&world))
        let navProvs = world.provinces(ownedBy: s.nav)
        let casProvs = world.provinces(ownedBy: s.cas)
        XCTAssertGreaterThanOrEqual(navProvs.count, 2)
        let claimed = navProvs[0], unclaimed = navProvs[1], casLost = casProvs[0]
        world.provinces.claims[claimed.index].insert(s.cas)
        world.provinces.claims[unclaimed.index].remove(s.cas)
        world.provinces.cores[unclaimed.index].remove(s.cas)
        world.provinces.cores[casLost.index].insert(s.nav)
        world.provinces.occupiedBy[claimed.index] = s.cas
        world.provinces.occupiedBy[unclaimed.index] = s.cas
        world.provinces.occupiedBy[casLost.index] = s.nav

        let transfers = world.diplomacy.statusQuoTransfers(between: s.cas, and: s.nav, war: s.war, in: world)
        XCTAssertEqual(transfers.count, 2)
        let gain = world.diplomacy.peaceDemandCost(.cedeProvince(province: claimed, to: s.cas), loser: s.nav, war: s.war, in: world)
        let loss = world.diplomacy.peaceDemandCost(.cedeProvince(province: casLost, to: s.nav), loser: s.cas, war: s.war, in: world)
        XCTAssertEqual(world.diplomacy.peaceDemandCost(.statusQuo, loser: s.nav, war: s.war, in: world), max(0, gain - loss))

        let res = world.executePeaceTreaty(PeaceOffer(warID: s.war.id, winner: s.cas, loser: s.nav, demands: [.statusQuo]),
                                           date: date, forceAccept: true)
        if case .failure(let e) = res { XCTFail("Status quo failed: \(e)") }
        XCTAssertEqual(world.provinces.owner[claimed.index], s.cas)
        XCTAssertEqual(world.provinces.owner[unclaimed.index], s.nav, "No claim: goes back")
        XCTAssertEqual(world.provinces.owner[casLost.index], s.nav, "Their core, occupied by them: they keep it")
        XCTAssertFalse(world.provinces.claims[claimed.index].contains(s.cas))
    }

    // MARK: Separate peace (EU4 rule)

    func testLeaderMakesSeparatePeaceWithAnEnemyAlly() throws {
        var world = Scenario1453.makeWorld()
        let s = try XCTUnwrap(castileNavarrePortugal(&world))
        XCTAssertEqual(s.war.peaceTarget(for: s.cas, requested: s.por.index), s.por, "A leader may pick any enemy")
        XCTAssertEqual(world.diplomacy.peaceScope(winner: s.cas, loser: s.por, war: s.war), .separate(leaver: s.por))

        let res = world.executePeaceTreaty(PeaceOffer(warID: s.war.id, winner: s.cas, loser: s.por, demands: [.humiliate]),
                                           date: date, forceAccept: true)
        if case .failure(let e) = res { XCTFail("Separate peace failed: \(e)") }
        XCTAssertNil(world.diplomacy.activeWar(between: s.cas, and: s.por))
        XCTAssertNotNil(world.diplomacy.activeWar(between: s.cas, and: s.nav), "The war with Navarre goes on")
        XCTAssertTrue(world.diplomacy.hasTruce(s.cas, s.por))
    }

    func testAnAllyCanOnlyLeaveWithWhitePeaceWithTheEnemyLeader() throws {
        var world = Scenario1453.makeWorld()
        let s = try XCTUnwrap(castileNavarrePortugal(&world))
        // Portugal (an ally) may only deal with Castile, the enemy leader.
        XCTAssertEqual(s.war.peaceTarget(for: s.por, requested: -1), s.cas)
        XCTAssertEqual(s.war.peaceTarget(for: s.por, requested: s.cas.index), s.cas)
        XCTAssertNil(s.war.peaceTarget(for: s.por, requested: s.nav.index), "Not an enemy")

        // Asking the enemy leader for anything is refused.
        let greedy = world.executePeaceTreaty(PeaceOffer(warID: s.war.id, winner: s.por, loser: s.cas, demands: [.ducatIndemnity(amount: 50)]),
                                              date: date, forceAccept: true)
        XCTAssertEqual(greedy.failureValue, .notWarLeader)

        // White peace: Portugal leaves, Navarre fights on (the old bug ended the whole war).
        let res = world.executePeaceTreaty(PeaceOffer(warID: s.war.id, winner: s.por, loser: s.cas, demands: []),
                                           date: date, forceAccept: true)
        if case .failure(let e) = res { XCTFail("Ally's white peace failed: \(e)") }
        XCTAssertNil(world.diplomacy.activeWar(between: s.cas, and: s.por))
        XCTAssertNotNil(world.diplomacy.activeWar(between: s.cas, and: s.nav))
    }

    func testTwoAlliesCannotMakePeaceWithEachOther() throws {
        var world = Scenario1453.makeWorld()
        let s = try XCTUnwrap(castileNavarrePortugal(&world))
        let ara = try XCTUnwrap(world.countries.id(forTag: "ARA"))
        guard let i = world.diplomacy.wars.firstIndex(where: { $0.id == s.war.id }) else { return XCTFail("No war") }
        world.diplomacy.wars[i].addAttacker(ara)
        let war = world.diplomacy.wars[i]
        XCTAssertNil(war.peaceTarget(for: ara, requested: s.por.index))
        XCTAssertNil(world.diplomacy.peaceScope(winner: ara, loser: s.por, war: war))
        let res = world.executePeaceTreaty(PeaceOffer(warID: war.id, winner: ara, loser: s.por, demands: []),
                                           date: date, forceAccept: true)
        XCTAssertEqual(res.failureValue, .notWarLeader)
    }

    func testPeaceOrderTargetsOneEnemyWithNewDemands() throws {
        let g = try GameSession(tag: "CAS", seed: 1453)
        g.autosaveFrequency = .never
        let s = try XCTUnwrap(castileNavarrePortugal(&g.simulation.world))
        // Portugal fully occupied: it accepts anything within 100%.
        for pid in g.world.provinces(ownedBy: s.por) {
            g.simulation.world.provinces.occupiedBy[pid.index] = s.cas
        }
        setWarScore(&g.simulation.world, s.war.id, attacker: 0.5)
        let prestigeBefore = g.world.countries.prestige[s.cas.index]
        let r = g.perform(.proposePeace(war: s.war.id, target: s.por.index, provinces: [], indemnity: 0, reparations: false,
                                        subjectMode: 0, release: [], annul: [], humiliate: true, changeReligion: false))
        XCTAssertTrue(r.ok, r.reason)
        XCTAssertNil(g.world.diplomacy.activeWar(between: s.cas, and: s.por))
        XCTAssertNotNil(g.world.diplomacy.activeWar(between: s.cas, and: s.nav))
        XCTAssertGreaterThan(g.world.countries.prestige[s.cas.index], prestigeBefore)

        // Changing religion outside a holy war is refused, not silently dropped.
        let refused = g.perform(.proposePeace(war: s.war.id, target: -1, provinces: [], indemnity: 0, reparations: false,
                                              subjectMode: 0, release: [], annul: [], humiliate: false, changeReligion: true))
        XCTAssertFalse(refused.ok)
    }

    // MARK: Accept meter

    func testAdviceSaysHowFarAndWhatToDrop() throws {
        var world = Scenario1453.makeWorld()
        let s = try XCTUnwrap(castileNavarrePortugal(&world))
        let later = GameDate(year: 1454, month: 1, day: 1)
        setWarScore(&world, s.war.id, attacker: 0.05)

        // Within reach: nothing to drop.
        let small = PeaceOffer(warID: s.war.id, winner: s.cas, loser: s.nav, demands: [])
        let ok = world.diplomacy.peaceAdvice(small, date: later, in: world)
        if ok.evaluation.willAccept {
            XCTAssertEqual(ok.shortBy, 0)
            XCTAssertTrue(ok.dropDemands.isEmpty)
        }

        // Far more than 5% war score buys (humiliate 15, vassal, reparations 10): they refuse,
        // and the advice names what to drop.
        let big = PeaceOffer(warID: s.war.id, winner: s.cas, loser: s.nav,
                             demands: [.humiliate, .makeVassal, .warReparations, .ducatIndemnity(amount: 250)])
        let advice = world.diplomacy.peaceAdvice(big, date: later, in: world)
        XCTAssertFalse(advice.evaluation.willAccept)
        XCTAssertGreaterThan(advice.shortBy, 0)
        XCTAssertEqual(advice.shortBy, -advice.evaluation.score)
        XCTAssertFalse(advice.dropDemands.isEmpty)
        let kept = big.demands.filter { !advice.dropDemands.contains($0) }
        let after = world.diplomacy.evaluatePeaceOffer(PeaceOffer(warID: s.war.id, winner: s.cas, loser: s.nav, demands: kept),
                                                       date: later, in: world)
        XCTAssertTrue(after.willAccept, "Following the advice gives a yes")

        // Losing badly: they refuse even white peace.
        setWarScore(&world, s.war.id, attacker: -0.6)
        let hopeless = world.diplomacy.peaceAdvice(big, date: later, in: world)
        XCTAssertTrue(hopeless.refusesAnyTerms)
    }

    func testMeterWeighsAlliesAndFear() throws {
        var world = Scenario1453.makeWorld()
        let s = try XCTUnwrap(castileNavarrePortugal(&world))
        let eval = world.diplomacy.evaluatePeaceOffer(PeaceOffer(warID: s.war.id, winner: s.cas, loser: s.nav, demands: []),
                                                      date: GameDate(year: 1454, month: 1, day: 1), in: world)
        // Castile dwarfs Navarre.
        XCTAssertTrue(eval.factors.contains { $0.name == "Fear of Your Might" && $0.score > 0 })
        // Separate peace with Portugal is easier for Portugal.
        let sep = world.diplomacy.evaluatePeaceOffer(PeaceOffer(warID: s.war.id, winner: s.cas, loser: s.por, demands: []),
                                                     date: GameDate(year: 1454, month: 1, day: 1), in: world)
        XCTAssertTrue(sep.factors.contains { $0.name == "Leaving Someone Else's War" })
    }

    func testNewDemandsSurviveSaving() throws {
        let offer = PeaceOffer(warID: "w", winner: CountryID(1), loser: CountryID(2),
                               demands: [.humiliate, .changeReligion, .statusQuo])
        let data = try JSONEncoder().encode(offer)
        XCTAssertEqual(try JSONDecoder().decode(PeaceOffer.self, from: data), offer)
    }
}

private extension Result {
    var failureValue: Failure? {
        if case .failure(let f) = self { return f }
        return nil
    }
}
