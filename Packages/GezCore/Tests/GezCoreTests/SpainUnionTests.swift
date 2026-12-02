import Testing
@testable import GezCore

@Suite("Spain 1479 Union (Phase 20.5)")
struct SpainUnionTests {

    @Test("1479 union event requires marriage AND both Ferdinand and Isabella on their thrones")
    func unionTriggerConditions() throws {
        var world = Scenario1453.makeWorld()
        let cas = try #require(world.countries.id(forTag: "CAS"))
        let ara = try #require(world.countries.id(forTag: "ARA"))
        let isabella = try #require(world.people.characters.id(forKey: "isabella_c"))
        let ferdinand = try #require(world.people.characters.id(forKey: "ferdinand_a"))
        let unionEvent = try #require(world.eventRules.event(forID: "hist_spain_union_1479"))
        let date1479 = GameDate(year: 1479, month: 2, day: 1)

        // Initially: neither married nor ruling -> does not qualify.
        #expect(!EventSystem.evaluate(unionEvent.trigger, in: world, for: cas, date: date1479))

        // Married via 1469 event, but not yet ruling -> still false.
        EventSystem.apply([
            EventEffect(kind: "marry_characters", str: "isabella_c", str2: "ferdinand_a"),
            EventEffect(kind: "set_global_flag", str: "iberian_wedding")
        ], to: &world, country: cas, date: GameDate(year: 1469, month: 10, day: 19))
        #expect(world.people.characters.spouses[isabella.index].contains(ferdinand))
        #expect(!EventSystem.evaluate(unionEvent.trigger, in: world, for: cas, date: date1479))

        // Only Isabella rules Castile -> still false (Ferdinand not yet King of Aragon).
        EventSystem.apply([EventEffect(kind: "set_ruler", str: "isabella_c")], to: &world, country: cas, date: GameDate(year: 1474, month: 12, day: 12))
        #expect(world.countries.ruler[cas.index] == isabella)
        #expect(!EventSystem.evaluate(unionEvent.trigger, in: world, for: cas, date: date1479))

        // Both Isabella and Ferdinand rule their crowns -> trigger succeeds!
        EventSystem.apply([EventEffect(kind: "set_ruler", str: "ferdinand_a")], to: &world, country: ara, date: GameDate(year: 1479, month: 1, day: 20))
        #expect(world.countries.ruler[ara.index] == ferdinand)
        #expect(EventSystem.evaluate(unionEvent.trigger, in: world, for: cas, date: date1479))

        // If they had NOT married (clear spouses), trigger fails even if both rule.
        world.people.characters.spouses[isabella.index].removeAll()
        world.people.characters.spouses[ferdinand.index].removeAll()
        #expect(!EventSystem.evaluate(unionEvent.trigger, in: world, for: cas, date: date1479))
    }

    @Test("1479 union can succeed into a personal union or fail if declined")
    func unionSucceedsAndCanFail() throws {
        // Path A: Option 1 creates a personal union over Aragon.
        var world = Scenario1453.makeWorld()
        let cas = try #require(world.countries.id(forTag: "CAS"))
        let ara = try #require(world.countries.id(forTag: "ARA"))
        let unionEvent = try #require(world.eventRules.event(forID: "hist_spain_union_1479"))
        let date1479 = GameDate(year: 1479, month: 2, day: 1)

        #expect(unionEvent.options.count == 2)
        EventSystem.apply(unionEvent.options[0].effects, to: &world, country: cas, date: date1479)
        #expect(world.countries.overlord[ara.index] == cas)
        #expect(world.countries.subjectType[ara.index] == .personalUnion)
        #expect(world.events.globalFlags.contains("spain_crowns_united"))

        // Path B: Option 2 keeps the two crowns separate.
        var worldDeclined = Scenario1453.makeWorld()
        EventSystem.apply(unionEvent.options[1].effects, to: &worldDeclined, country: cas, date: date1479)
        #expect(worldDeclined.countries.overlord[ara.index] == nil)
        #expect(!worldDeclined.events.globalFlags.contains("spain_crowns_united"))
    }

    @Test("Forming Spain from a personal union absorbs Aragon into one kingdom")
    func formSpainAbsorbsPersonalUnion() throws {
        var world = Scenario1453.makeWorld()
        let cas = try #require(world.countries.id(forTag: "CAS"))
        let ara = try #require(world.countries.id(forTag: "ARA"))
        let date = GameDate(year: 1485, month: 1, day: 1)

        // Before the union, Castile cannot form Spain.
        #expect(FormableSystem.refusal(world, cas, "SPA", date: date) == .requirementsNotMet)

        // Establish personal union over Aragon.
        EventSystem.apply([EventEffect(kind: "make_personal_union", str: "ARA")], to: &world, country: cas, date: date)
        #expect(world.countries.overlord[ara.index] == cas)
        #expect(world.countries.subjectType[ara.index] == .personalUnion)

        // If Aragon is hostile (opinion < 50), union is not ready to form Spain.
        world.diplomacy.setOpinion(of: cas, by: ara, value: 10)
        #expect(FormableSystem.refusal(world, cas, "SPA", date: date) == .requirementsNotMet)

        // With goodwill (>= 50) and peace, Castile can proclaim Spain and absorb Aragon.
        world.diplomacy.setOpinion(of: cas, by: ara, value: 80)
        let araProvsBefore = world.provinces(ownedBy: ara).count
        let casProvsBefore = world.provinces(ownedBy: cas).count
        #expect(araProvsBefore > 0)
        #expect(FormableSystem.refusal(world, cas, "SPA", date: date) == nil)
        #expect(FormableSystem.form(&world, cas, "SPA", date: date) == nil)

        #expect(world.countries.name[cas.index] == "Spain")
        #expect(world.countries.shield[cas.index] == "SPA")
        #expect(world.provinces(ownedBy: ara).isEmpty)
        #expect(world.provinces(ownedBy: cas).count == casProvsBefore + araProvsBefore)
        let zaragoza = try #require(world.provinces.id(named: "Zaragoza"))
        #expect(world.provinces.owner[zaragoza.index] == cas)
        #expect(world.provinces.cores[zaragoza.index].contains(cas))
    }
}
