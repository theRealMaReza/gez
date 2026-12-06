import XCTest
@testable import GezCore

/// Phase 22 part 2: the computer offers peace to players (stalled wars,
/// losing wars, players fighting as allies) and makes separate peace with
/// beaten enemy allies.
final class PeaceOffersAITests: XCTestCase {

    private func lombardy(_ world: inout World) -> (war: War, ven: CountryID, mlo: CountryID)? {
        guard let ven = world.countries.id(forTag: "VEN"),
              let mlo = world.countries.id(forTag: "MLO"),
              let war = world.diplomacy.activeWar(between: ven, and: mlo) else { return nil }
        return (war, ven, mlo)
    }

    private func setScore(_ world: inout World, _ warID: String, for country: CountryID, _ value: Double) {
        guard let i = world.diplomacy.wars.firstIndex(where: { $0.id == warID }) else { return }
        world.diplomacy.wars[i].warScore = world.diplomacy.wars[i].isAttacker(country) ? value : -value
    }

    /// Months since the 1453 start (30 May) are counted by month: Nov 1453 is month 6.
    private let sixMonthsIn = GameDate(year: 1453, month: 11, day: 1)
    private let sevenMonthsIn = GameDate(year: 1453, month: 12, day: 1)
    private let twoYearsIn = GameDate(year: 1455, month: 5, day: 1)

    func testLosingComputerOffersThePlayerTwoThirdsOfTheWarScore() throws {
        let g = try GameSession(tag: "VEN", seed: 1453)
        g.autosaveFrequency = .never
        let s = try XCTUnwrap(lombardy(&g.simulation.world))
        XCTAssertTrue(g.world.humanCountries.contains(s.ven))
        g.simulation.world.countries.treasury[s.mlo.index] = 1000
        setScore(&g.simulation.world, s.war.id, for: s.ven, 0.30)
        if let p = g.world.provinces(ownedBy: s.mlo).first {
            g.simulation.world.provinces.occupiedBy[p.index] = s.ven
        }
        g.simulation.world.diplomacy.pendingPeaceOffers.removeAll()

        // Not an offer month: nothing.
        var random = GameRandom(seed: 7)
        DiplomacyAISystem.runMonthly(&g.simulation.world, date: sevenMonthsIn, random: &random)
        XCTAssertTrue(g.world.diplomacy.pendingPeaceOffers(for: s.ven).isEmpty, "At most one offer every 6 months")

        DiplomacyAISystem.runMonthly(&g.simulation.world, date: sixMonthsIn, random: &random)
        let offer = try XCTUnwrap(g.world.diplomacy.pendingPeaceOffers(for: s.ven).first)
        XCTAssertEqual(offer.winner, s.ven, "The computer offers terms to the player")
        XCTAssertEqual(offer.loser, s.mlo)
        XCTAssertFalse(offer.demands.isEmpty)
        let war = try XCTUnwrap(g.world.diplomacy.wars.first { $0.id == s.war.id })
        XCTAssertLessThanOrEqual(g.world.diplomacy.totalPeaceCost(for: offer, war: war, in: g.world), 20,
                                 "About two thirds of 30% war score")

        // The player accepts through an order (multiplayer-safe).
        let veniceGold = g.world.countries.treasury[s.ven.index]
        let r = g.perform(.respondToPeace(war: s.war.id, accept: true))
        XCTAssertTrue(r.ok)
        XCTAssertNil(g.world.diplomacy.activeWar(between: s.ven, and: s.mlo))
        XCTAssertTrue(g.world.diplomacy.pendingPeaceOffers(for: s.ven).isEmpty)
        if offer.demands.contains(where: { if case .ducatIndemnity = $0 { return true } else { return false } }) {
            XCTAssertGreaterThan(g.world.countries.treasury[s.ven.index], veniceGold)
        }
    }

    func testStalledWarGetsStatusQuoWhenItHelpsTheComputer() throws {
        var world = Scenario1453.makeWorld()
        let s = try XCTUnwrap(lombardy(&world))
        world.humanCountries.insert(s.ven)
        setScore(&world, s.war.id, for: s.ven, 0.05)
        // Milan holds a Venetian province it has a claim on.
        let venProv = try XCTUnwrap(world.provinces(ownedBy: s.ven).first)
        world.provinces.claims[venProv.index].insert(s.mlo)
        world.provinces.occupiedBy[venProv.index] = s.mlo

        var random = GameRandom(seed: 7)
        DiplomacyAISystem.runMonthly(&world, date: twoYearsIn, random: &random)
        let offer = try XCTUnwrap(world.diplomacy.pendingPeaceOffers(for: s.ven).first)
        XCTAssertEqual(offer.demands, [.statusQuo])
        XCTAssertEqual(offer.winner, s.mlo)
        XCTAssertNotNil(world.diplomacy.activeWar(between: s.ven, and: s.mlo), "The player decides")

        // Without that gain, white peace.
        world.provinces.occupiedBy[venProv.index] = nil
        world.diplomacy.pendingPeaceOffers.removeAll()
        DiplomacyAISystem.runMonthly(&world, date: GameDate(year: 1455, month: 11, day: 1), random: &random)
        let white = try XCTUnwrap(world.diplomacy.pendingPeaceOffers(for: s.ven).first)
        XCTAssertTrue(white.demands.isEmpty)
    }

    func testPlayerFightingAsAnAllyIsOfferedAWayOut() throws {
        var world = Scenario1453.makeWorld()
        guard let cas = world.countries.id(forTag: "CAS"),
              let nav = world.countries.id(forTag: "NAV"),
              let por = world.countries.id(forTag: "POR") else { return XCTFail("Missing countries") }
        world.diplomacy.removeTreaty(.truce, between: cas, and: por)
        world.diplomacy.removeTreaty(.truce, between: cas, and: nav)
        world.diplomacy.addTreaty(Treaty(first: nav, second: por, type: .alliance))
        guard case .success(let war) = world.declareWar(attacker: cas, defender: nav, casusBelli: .noCB,
                                                        warGoal: .superiority, date: GameDate(year: 1453, month: 6, day: 1))
        else { return XCTFail("War not declared") }
        _ = world.callToArms(caller: nav, ally: por, warID: war.id)
        world.humanCountries.insert(por)
        setScore(&world, war.id, for: cas, 0.0)

        var random = GameRandom(seed: 7)
        DiplomacyAISystem.runMonthly(&world, date: GameDate(year: 1455, month: 6, day: 1), random: &random)
        let offer = try XCTUnwrap(world.diplomacy.pendingPeaceOffers(for: por).first)
        XCTAssertEqual(offer.winner, cas)
        XCTAssertTrue(offer.demands.isEmpty)

        _ = world.executePeaceTreaty(offer, date: GameDate(year: 1455, month: 6, day: 2), forceAccept: true)
        XCTAssertNil(world.diplomacy.activeWar(between: cas, and: por))
        XCTAssertNotNil(world.diplomacy.activeWar(between: cas, and: nav), "Only Portugal leaves")
    }

    func testComputerLeaderMakesSeparatePeaceWithABeatenAlly() throws {
        var world = Scenario1453.makeWorld()
        guard let cas = world.countries.id(forTag: "CAS"),
              let nav = world.countries.id(forTag: "NAV"),
              let por = world.countries.id(forTag: "POR") else { return XCTFail("Missing countries") }
        world.diplomacy.removeTreaty(.truce, between: cas, and: por)
        world.diplomacy.removeTreaty(.truce, between: cas, and: nav)
        world.diplomacy.addTreaty(Treaty(first: nav, second: por, type: .alliance))
        guard case .success(let war) = world.declareWar(attacker: cas, defender: nav, casusBelli: .noCB,
                                                        warGoal: .superiority, date: GameDate(year: 1453, month: 6, day: 1))
        else { return XCTFail("War not declared") }
        _ = world.callToArms(caller: nav, ally: por, warID: war.id)
        setScore(&world, war.id, for: cas, 0.0)
        let porProvs = world.provinces(ownedBy: por)
        for pid in porProvs { world.provinces.occupiedBy[pid.index] = cas }

        var random = GameRandom(seed: 7)
        DiplomacyAISystem.runMonthly(&world, date: GameDate(year: 1453, month: 9, day: 1), random: &random)
        XCTAssertNil(world.diplomacy.activeWar(between: cas, and: por), "Beaten Portugal makes a separate peace")
        XCTAssertNotNil(world.diplomacy.activeWar(between: cas, and: nav), "The war with Navarre goes on")
        XCTAssertFalse(world.provinces(ownedBy: por).isEmpty, "Portugal keeps at least one province")
    }

    func testOffersAreDeterministic() throws {
        func run() -> [PeaceOffer] {
            var world = Scenario1453.makeWorld()
            guard let s = lombardy(&world) else { return [] }
            world.humanCountries.insert(s.ven)
            setScore(&world, s.war.id, for: s.ven, 0.4)
            var random = GameRandom(seed: 99)
            DiplomacyAISystem.runMonthly(&world, date: sixMonthsIn, random: &random)
            return world.diplomacy.pendingPeaceOffers
        }
        XCTAssertEqual(run(), run())
    }
}
