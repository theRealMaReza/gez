import Testing
import Foundation
@testable import GezCore

@Suite("MissionEngine")
struct MissionTests {

    private func sampleOttomanTree() -> MissionTreeDef {
        MissionTreeDef(
            id: "ottomans_test",
            name: "Ottoman Empire",
            columns: ["Rumelia", "The City", "The Army", "The Black Sea", "The East"],
            tags: ["TUR"],
            missions: [
                MissionDef(
                    key: "ott_the_city_is_ours",
                    name: "The City Is Ours",
                    description: "Consolidate Constantinople as the imperial seat.",
                    column: 1,
                    row: 0,
                    picture: "ott_the_city_is_ours",
                    conditions: [
                        EventCondition(kind: "owns_all", str: "Konstantiniyye"),
                        EventCondition(kind: "stability_min", int: 0),
                    ],
                    effects: [
                        EventEffect(kind: "prestige", num: 15),
                        EventEffect(kind: "add_permanent_claim_list", str: "Athens|Kruje|Trebizond"),
                    ]
                ),
                MissionDef(
                    key: "ott_claims_on_albania",
                    name: "Claims on Albania",
                    description: "Prepare legal claims across the Adriatic frontier.",
                    column: 0,
                    row: 1,
                    picture: "ott_claims_on_albania",
                    requires: ["ott_the_city_is_ours"],
                    conditions: [
                        EventCondition(kind: "has_claim_on_any", str: "Kruje|Dibra", int: 1),
                    ],
                    effects: [
                        EventEffect(kind: "add_permanent_claim_list", str: "Kruje|Dibra"),
                    ]
                ),
                MissionDef(
                    key: "ott_kayser_i_rum",
                    name: "Kayser-i Rum",
                    description: "Proclaim the Roman imperial inheritance.",
                    column: 1,
                    row: 2,
                    picture: "ott_kayser_i_rum",
                    requires: ["ott_the_city_is_ours"],
                    forkGroup: "ott_imperial_title",
                    forkLabel: "Kayser-i Rum",
                    aiHistoricalBranch: true,
                    conditions: [
                        EventCondition(kind: "stability_min", int: 0),
                    ],
                    effects: [
                        EventEffect(kind: "add_diplomat", int: 1),
                        EventEffect(kind: "add_permanent_modifier", str: "kayser_i_rum", str2: "Kayser-i Rum", mods: ["tax": 0.10, "mood_other_faith": 0.10]),
                    ]
                ),
                MissionDef(
                    key: "ott_two_sanctuaries",
                    name: "Servant of the Two Sanctuaries",
                    description: "Champion the Islamic heartlands and holy cities.",
                    column: 2,
                    row: 2,
                    picture: "ott_two_sanctuaries",
                    requires: ["ott_the_city_is_ours"],
                    forkGroup: "ott_imperial_title",
                    forkLabel: "Servant of the Two Sanctuaries",
                    aiHistoricalBranch: false,
                    conditions: [
                        EventCondition(kind: "stability_min", int: 0),
                    ],
                    effects: [
                        EventEffect(kind: "prestige", num: 25),
                    ]
                ),
                MissionDef(
                    key: "ott_march_on_cairo",
                    name: "March on Cairo",
                    description: "Follow up the Two Sanctuaries branch into Egypt.",
                    column: 2,
                    row: 3,
                    requires: ["ott_two_sanctuaries"],
                    conditions: [
                        EventCondition(kind: "stability_min", int: 0),
                    ],
                    effects: [
                        EventEffect(kind: "prestige", num: 20),
                    ]
                ),
            ]
        )
    }

    @Test("Tree resolution respects formable override, tag match, regional priority, and fallback")
    func treeResolution() throws {
        var world = Scenario1453.makeWorld()
        let tur = try #require(world.countries.id(forTag: "TUR"))
        let ven = try #require(world.countries.id(forTag: "VEN"))
        let akk = try #require(world.countries.id(forTag: "AKK"))
        let eng = try #require(world.countries.id(forTag: "ENG"))

        let ottTree = sampleOttomanTree()
        let persiaTree = MissionTreeDef(
            id: "persia_test",
            name: "Iran",
            columns: ["A", "B", "C", "D", "E"],
            formableKey: "persia",
            missions: []
        )
        let italianReg = MissionTreeDef(
            id: "reg_italian",
            name: "Italian States",
            columns: ["A", "B", "C", "D", "E"],
            regionalFilter: MissionRegionalFilter(regions: ["Italy"], priority: 50),
            missions: []
        )
        let fallbackReg = MissionTreeDef(
            id: "reg_generic",
            name: "Generic Realm",
            columns: ["A", "B", "C", "D", "E"],
            regionalFilter: MissionRegionalFilter(priority: 0, fallback: true),
            missions: []
        )
        world.missionRules.setTrees([ottTree, persiaTree, italianReg, fallbackReg])

        #expect(MissionSystem.activeTree(for: tur, in: world)?.id == "ottomans_test")
        #expect(MissionSystem.activeTree(for: ven, in: world)?.id == "reg_italian")
        #expect(MissionSystem.activeTree(for: eng, in: world)?.id == "reg_generic")

        // Forming Persia switches AKK's active tree to persia_test.
        world.rulings.resize(countries: world.countries.count)
        world.rulings.missionTree[akk.index] = "persia"
        #expect(MissionSystem.activeTree(for: akk, in: world)?.id == "persia_test")
    }

    @Test("Mission states, completion, fork closure, downstream closure, permanent claims, modifiers, and +1 diplomat")
    func statesCompletionAndForks() throws {
        var world = Scenario1453.makeWorld()
        let tur = try #require(world.countries.id(forTag: "TUR"))
        let date = GameDate(year: 1455, month: 6, day: 1)
        world.missionRules.setTrees([sampleOttomanTree()])
        world.humanCountries.insert(tur)

        // Initially: ott_the_city_is_ours is ready, downstream are locked.
        let initial = MissionSystem.evaluateTree(for: tur, in: world, date: date)
        let cityEval = try #require(initial.first { $0.mission.key == "ott_the_city_is_ours" })
        #expect(cityEval.state == .ready)
        #expect(MissionSystem.readyCount(for: tur, in: world, date: date) == 1)
        #expect(initial.first { $0.mission.key == "ott_kayser_i_rum" }?.state == .locked)

        // Human player does NOT auto-complete on monthly tick.
        var rng = GameRandom(seed: 42)
        MissionSystem.runMonthly(&world, date: date, random: &rng)
        #expect(!world.missions.isCompleted("ott_the_city_is_ours", for: tur))

        // Complete ott_the_city_is_ours manually.
        let ok = MissionSystem.completeMission(&world, key: "ott_the_city_is_ours", for: tur, date: date)
        #expect(ok)
        #expect(world.missions.completionDate(of: "ott_the_city_is_ours", for: tur) == date)

        // Permanent claims were granted without expiry.
        let athens = try #require(world.provinces.id(named: "Athens"))
        #expect(world.provinces.claims[athens.index].contains(tur))
        #expect(world.provinces.claimExpiry[athens.index][tur] == nil)

        // Both fork missions are now ready.
        let afterCity = MissionSystem.evaluateTree(for: tur, in: world, date: date)
        #expect(afterCity.first { $0.mission.key == "ott_kayser_i_rum" }?.state == .ready)
        #expect(afterCity.first { $0.mission.key == "ott_two_sanctuaries" }?.state == .ready)

        // Complete Kayser-i Rum: grants +1 diplomat, permanent modifier, closes Two Sanctuaries AND March on Cairo.
        let baseDip = world.diplomacy.diplomatCapacity(for: tur, in: world)
        #expect(MissionSystem.completeMission(&world, key: "ott_kayser_i_rum", for: tur, date: date))
        #expect(world.diplomacy.diplomatCapacity(for: tur, in: world) == baseDip + 1)
        #expect(world.events.activeModifiers.contains { $0.country == tur && $0.key == "kayser_i_rum" && $0.expiry.year == 9999 })

        // Verify permanent modifier survives a future EventSystem monthly prune.
        let farFuture = GameDate(year: 1700, month: 1, day: 1)
        EventSystem.runMonthly(&world, date: farFuture, random: &rng)
        #expect(world.events.activeModifiers.contains { $0.country == tur && $0.key == "kayser_i_rum" })

        let afterFork = MissionSystem.evaluateTree(for: tur, in: world, date: date)
        let sanct = try #require(afterFork.first { $0.mission.key == "ott_two_sanctuaries" })
        let cairo = try #require(afterFork.first { $0.mission.key == "ott_march_on_cairo" })
        #expect(sanct.state == .closed)
        #expect(sanct.closedByName == "Kayser-i Rum")
        #expect(cairo.state == .closed)
        #expect(cairo.closedByName == "Kayser-i Rum")
        #expect(!MissionSystem.completeMission(&world, key: "ott_two_sanctuaries", for: tur, date: date))
        #expect(MissionSystem.activeBranchLabels(for: tur, in: world) == ["Kayser-i Rum"])
    }

    @Test("Fork lock is per country, not per formable name; forming carries over shared completed missions")
    func forkPerCountryAndFormableCarryover() throws {
        var world = Scenario1453.makeWorld()
        let akk = try #require(world.countries.id(forTag: "AKK"))
        let qar = try #require(world.countries.id(forTag: "QAR"))
        let date = GameDate(year: 1470, month: 1, day: 1)

        let akkTree = MissionTreeDef(
            id: "akk_test",
            name: "Aq Qoyunlu",
            columns: ["A", "B", "C", "D", "E"],
            tags: ["AKK"],
            missions: [
                MissionDef(key: "shared_tabriz", name: "Court at Tabriz", description: "Rule from Tabriz.", column: 0, row: 0),
            ]
        )
        let persiaTree = MissionTreeDef(
            id: "persia_test",
            name: "Iran",
            columns: ["A", "B", "C", "D", "E"],
            formableKey: "persia",
            missions: [
                MissionDef(key: "shared_tabriz", name: "Court at Tabriz", description: "Rule from Tabriz.", column: 0, row: 0),
                MissionDef(key: "per_sunni", name: "Sunni Path", description: "Sunni Iran.", column: 1, row: 0, forkGroup: "per_faith", forkLabel: "Sunni"),
                MissionDef(key: "per_shia", name: "Shia Path", description: "Shia Iran.", column: 2, row: 0, forkGroup: "per_faith", forkLabel: "Shia"),
            ]
        )
        world.missionRules.setTrees([akkTree, persiaTree])
        world.rulings.resize(countries: world.countries.count)

        // AKK finishes shared_tabriz before forming Persia.
        #expect(MissionSystem.completeMission(&world, key: "shared_tabriz", for: akk, date: date))

        // AKK switches to Persia tree: shared_tabriz is already done!
        world.rulings.missionTree[akk.index] = "persia"
        #expect(MissionSystem.doneCount(for: akk, in: world) == 1)

        // AKK takes Sunni path.
        #expect(MissionSystem.completeMission(&world, key: "per_sunni", for: akk, date: date))
        #expect(!MissionSystem.completeMission(&world, key: "per_shia", for: akk, date: date))

        // QAR also gets the Persia tree and CAN still take the Shia path!
        world.rulings.missionTree[qar.index] = "persia"
        #expect(MissionSystem.completeMission(&world, key: "per_shia", for: qar, date: date))
        #expect(world.missions.isCompleted("per_shia", for: qar))
    }

    @Test("Diplomat fabricating a claim marks a claim mission in_progress with progress bar and text")
    func inProgressFromDiplomatFabrication() throws {
        var world = Scenario1453.makeWorld()
        let tur = try #require(world.countries.id(forTag: "TUR"))
        let kruje = try #require(world.provinces.id(named: "Kruje"))
        let target = try #require(world.provinces.owner[kruje.index])
        let date = GameDate(year: 1455, month: 6, day: 1)

        world.missionRules.setTrees([sampleOttomanTree()])
        #expect(MissionSystem.completeMission(&world, key: "ott_the_city_is_ours", for: tur, date: date))
        // Clear any claim on Kruje/Dibra so the mission starts open before diplomat work.
        world.provinces.claims[kruje.index].remove(tur)

        // Before sending a diplomat, ott_claims_on_albania is .open.
        let before = try #require(MissionSystem.evaluateTree(for: tur, in: world, date: date).first { $0.mission.key == "ott_claims_on_albania" })
        #expect(before.state == .open)
        #expect(before.progress == 0.0)

        // Add an active diplomat fabricating a claim on Kruje (7 of 12 months done).
        world.diplomacy.diplomatMissions.append(DiplomatMission(
            id: 99,
            sender: tur,
            task: .fabricateClaim(province: kruje, targetCountry: target),
            phase: .working,
            startDate: GameDate(year: 1454, month: 11, day: 1),
            arrivalDate: GameDate(year: 1454, month: 11, day: 10),
            travelDays: 9,
            workDaysElapsed: 213,
            workDaysRequired: 365
        ))

        let during = try #require(MissionSystem.evaluateTree(for: tur, in: world, date: date).first { $0.mission.key == "ott_claims_on_albania" })
        #expect(during.state == .inProgress)
        #expect(during.progress > 0.5 && during.progress < 0.7)
        #expect(during.progressText?.contains("Kruje") == true)
    }

    @Test("AI auto-completes ready missions on monthly tick; Historical AI picks historical branch")
    func aiAutoCompletion() throws {
        var world = Scenario1453.makeWorld()
        let tur = try #require(world.countries.id(forTag: "TUR"))
        let date = GameDate(year: 1455, month: 7, day: 1)
        world.missionRules.setTrees([sampleOttomanTree()])
        world.humanCountries.remove(tur)
        world.ai.setting = .historical

        var rng = GameRandom(seed: 1453)
        MissionSystem.runMonthly(&world, date: date, random: &rng)

        #expect(world.missions.isCompleted("ott_the_city_is_ours", for: tur))
        #expect(world.missions.isCompleted("ott_kayser_i_rum", for: tur))
        #expect(!world.missions.isCompleted("ott_two_sanctuaries", for: tur))
    }

    @Test("Extended reusable conditions and effects evaluate accurately")
    func extendedConditionsAndEffects() throws {
        var world = Scenario1453.makeWorld()
        let tur = try #require(world.countries.id(forTag: "TUR"))
        let date = GameDate(year: 1455, month: 6, day: 1)

        // owns_all with partial count
        let cond = EventCondition(kind: "owns_all", str: "Konstantiniyye|Edirne|Athens|Trebizond", int: 2)
        #expect(EventSystem.evaluate([cond], in: world, for: tur, date: date))
        let desc = MissionSystem.describeCondition(cond, in: world, for: tur, date: date)
        #expect(desc.met)
        #expect(desc.text == "Own 2 of Konstantiniyye, Edirne, Athens and Trebizond (2 of 2)")

        // owns_all with full count
        let fullCond = EventCondition(kind: "owns_all", str: "Konstantiniyye|Edirne")
        let fullDesc = MissionSystem.describeCondition(fullCond, in: world, for: tur, date: date)
        #expect(fullDesc.met)
        #expect(fullDesc.text == "Own Konstantiniyye and Edirne (2 of 2)")

        // army_size_min and navy_size_min
        #expect(EventSystem.evaluate([EventCondition(kind: "army_size_min", int: 1000)], in: world, for: tur, date: date))
        #expect(EventSystem.evaluate([EventCondition(kind: "navy_size_min", int: 5)], in: world, for: tur, date: date))

        // owns_region_count
        #expect(EventSystem.evaluate([EventCondition(kind: "owns_region_count", str: "Anatolia", int: 3)], in: world, for: tur, date: date))

        // add_permanent_claim_region
        EventSystem.apply([EventEffect(kind: "add_permanent_claim_region", str: "Balkans")], to: &world, country: tur, date: date)
        let athens = try #require(world.provinces.id(named: "Athens"))
        #expect(world.provinces.claims[athens.index].contains(tur))
        #expect(world.provinces.claimExpiry[athens.index][tur] == nil)
    }
}
