import XCTest
@testable import GezCore

/// Owner, 5 Dec 2026: the declare-war window shows who will fight on each
/// side, and the player can call allies as they declare.
final class WarPreviewTests: XCTestCase {

    /// Automatic joiners in the preview are exactly the countries the real
    /// declaration puts on each side (same shared rules), for several wars.
    func testAutomaticJoinersMatchRealDeclaration() {
        let base = Scenario1453.makeWorld()
        let pairs: [(String, String)] = [("TUR", "SER"), ("FRA", "ENG"), ("CAS", "GRA"), ("POL", "TEU"), ("HUN", "TUR")]
        let date = GameDate(year: 1453, month: 6, day: 1)
        var checked = 0
        for (a, d) in pairs {
            guard let att = base.countries.id(forTag: a), let def = base.countries.id(forTag: d) else { continue }
            let preview = base.previewWar(attacker: att, defender: def, casusBelli: .noCB)
            var w = base
            guard case .success(let war) = w.declareWar(attacker: att, defender: def, casusBelli: .noCB,
                                                         warGoal: .superiority, breakTruce: true, date: date) else { continue }
            let autoAtt = Set(preview.filter { $0.kind == .automatic && $0.side == .attacker }.map(\.country))
            let autoDef = Set(preview.filter { $0.kind == .automatic && $0.side == .defender }.map(\.country))
            XCTAssertEqual(autoAtt, Set(war.attackers).subtracting([att]), "\(a) vs \(d) attackers")
            XCTAssertEqual(autoDef, Set(war.defenders).subtracting([def]), "\(a) vs \(d) defenders")
            XCTAssertTrue(preview.filter { $0.kind == .automatic }.allSatisfy { $0.willJoin && !$0.reason.isEmpty })
            checked += 1
        }
        XCTAssertGreaterThanOrEqual(checked, 3)
    }

    /// The preview reading the world changes nothing.
    func testPreviewDoesNotChangeTheWorld() {
        let world = Scenario1453.makeWorld()
        guard let tur = world.countries.id(forTag: "TUR"), let ser = world.countries.id(forTag: "SER") else {
            return XCTFail("Missing countries")
        }
        let before = world.diplomacy.wars.count
        _ = world.previewWar(attacker: tur, defender: ser, casusBelli: .noCB)
        XCTAssertEqual(world.diplomacy.wars.count, before)
    }

    /// Both sides' allies are listed with a will-join verdict that matches
    /// what a call to arms really does.
    func testAlliesListedWithMatchingVerdicts() {
        var world = Scenario1453.makeWorld()
        guard let cas = world.countries.id(forTag: "CAS"),
              let nav = world.countries.id(forTag: "NAV"),
              let ara = world.countries.id(forTag: "ARA"),
              let por = world.countries.id(forTag: "POR") else {
            return XCTFail("Missing countries")
        }
        // NAV's loyal ally ARA; CAS's ally POR.
        world.diplomacy.addTreaty(Treaty(first: nav, second: ara, type: .alliance))
        world.diplomacy.setTrust(of: nav, by: ara, value: 75)
        world.diplomacy.setOpinion(of: nav, by: ara, value: 80)
        world.diplomacy.setOpinion(of: cas, by: ara, value: -30)
        world.diplomacy.addTreaty(Treaty(first: cas, second: por, type: .alliance))

        let preview = world.previewWar(attacker: cas, defender: nav, casusBelli: .noCB)
        guard let araRow = preview.first(where: { $0.country == ara }),
              let porRow = preview.first(where: { $0.country == por }) else {
            return XCTFail("Allies missing from the preview")
        }
        XCTAssertEqual(araRow.side, .defender)
        XCTAssertEqual(araRow.kind, .defenderAlly)
        XCTAssertTrue(araRow.willJoin)
        XCTAssertFalse(araRow.factors.isEmpty)
        XCTAssertEqual(porRow.side, .attacker)
        XCTAssertEqual(porRow.kind, .attackerAlly)

        // The verdict for POR matches a real call to arms after declaring.
        var w = world
        guard case .success(let war) = w.declareWar(attacker: cas, defender: nav, casusBelli: .noCB,
                                                     warGoal: .superiority, breakTruce: true,
                                                     date: GameDate(year: 1453, month: 6, day: 1)) else {
            return XCTFail("War declaration failed")
        }
        let cta = w.callToArms(caller: cas, ally: por, warID: war.id)
        XCTAssertEqual(cta == .accepted, porRow.willJoin)
    }

    /// A country allied to both sides answers the defender first, so the
    /// attacker's preview marks it as not joining.
    func testAllyOfBothSidesShownAsNotJoiningAttacker() {
        var world = Scenario1453.makeWorld()
        guard let cas = world.countries.id(forTag: "CAS"),
              let nav = world.countries.id(forTag: "NAV"),
              let ara = world.countries.id(forTag: "ARA") else {
            return XCTFail("Missing countries")
        }
        world.diplomacy.addTreaty(Treaty(first: nav, second: ara, type: .alliance))
        world.diplomacy.addTreaty(Treaty(first: cas, second: ara, type: .alliance))
        world.diplomacy.setTrust(of: nav, by: ara, value: 90)
        world.diplomacy.setOpinion(of: nav, by: ara, value: 100)
        world.diplomacy.setOpinion(of: cas, by: ara, value: -100)
        let preview = world.previewWar(attacker: cas, defender: nav, casusBelli: .noCB)
        let attRow = preview.first(where: { $0.country == ara && $0.side == .attacker })
        let defRow = preview.first(where: { $0.country == ara && $0.side == .defender })
        XCTAssertEqual(defRow?.willJoin, true)
        XCTAssertEqual(attRow?.willJoin, false)
    }

    /// Declaring through the session with allies ticked calls them at once.
    func testSessionDeclareCallsTickedAllies() throws {
        let s = try GameSession(tag: "CAS", seed: 1453)
        guard let nav = s.world.countries.id(forTag: "NAV"),
              let por = s.world.countries.id(forTag: "POR"),
              let cas = s.playerCountry else {
            return XCTFail("Missing countries")
        }
        s.simulation.world.diplomacy.addTreaty(Treaty(first: cas, second: por, type: .alliance))
        s.simulation.world.diplomacy.setTrust(of: cas, by: por, value: 100)
        s.simulation.world.diplomacy.setOpinion(of: cas, by: por, value: 200)
        s.simulation.world.diplomacy.setOpinion(of: nav, by: por, value: -200)
        let willJoin = s.world.previewWar(attacker: cas, defender: nav, casusBelli: .noCB)
            .first(where: { $0.country == por })?.willJoin ?? false
        let cbs = s.world.diplomacy.availableCasusBelli(attacker: cas, defender: nav, in: s.world)
        guard let cb = cbs.first else { return XCTFail("No casus belli") }
        let war = try s.declareWar(on: nav, cb: cb, breakTruce: true, callAllies: [por]).get()
        let latest = s.world.diplomacy.wars.first(where: { $0.id == war.id })
        XCTAssertEqual(latest?.isAttacker(por) ?? false, willJoin)
        if !willJoin {
            XCTAssertFalse(s.world.diplomacy.areAllies(cas, por), "A refusal breaks the alliance")
        }
    }
}
