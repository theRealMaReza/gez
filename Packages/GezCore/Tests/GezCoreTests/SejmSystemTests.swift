import Testing
import Foundation
@testable import GezCore

@Suite("Sejm and Royal Elections System")
struct SejmSystemTests {
    @Test("1453 Sejm data loads Poland leader, Lithuania grand duchy, crown vassals, values and PLC formable")
    func bundled1453Data() throws {
        let world = Scenario1453.makeWorld()
        let def = try #require(world.rulingRules.system("sejm"))
        #expect(def.name == "Sejm of the Crown")
        #expect(def.provinces.count == 45)
        #expect(def.param("veto_threshold") == 75)
        #expect(def.param("reform_threshold") == 30)
        #expect(def.param("free_election_year") == 1572)

        let pol = try #require(world.countries.id(forTag: "POL"))
        let lit = try #require(world.countries.id(forTag: "LIT"))
        let maz = try #require(world.countries.id(forTag: "MAZ"))
        let mol = try #require(world.countries.id(forTag: "MOL"))
        let hab = try #require(world.countries.id(forTag: "HAB"))
        let fra = try #require(world.countries.id(forTag: "FRA"))

        #expect(RulingEngine.isActive(world, "sejm"))
        #expect(RulingEngine.leader(world, "sejm") == pol)
        #expect(RulingEngine.members(world, "sejm").count == 4)
        #expect(RulingEngine.holders(world, "sejm", "grand_duchy") == [lit])
        #expect(Set(RulingEngine.holders(world, "sejm", "crown_vassal")) == Set([maz, mol]))
        #expect(!RulingEngine.isMember(world, "sejm", hab))

        // Starting values and Stage 0 (Jagiellonian Sejm).
        #expect(RulingEngine.value(world, "sejm", "golden_liberty") == 35)
        #expect(RulingEngine.value(world, "sejm", "crown_cohesion") == 65)
        #expect(!SejmSystem.isFreeElectionActive(in: world))
        #expect(!SejmSystem.isLiberumVetoAtRisk(in: world))
        #expect(RulingEngine.state(world, "sejm")?.stage == 0)

        // Seeded election support.
        #expect(RulingEngine.countryValue(world, "sejm", "foreign_support", pol) == 60)
        #expect(RulingEngine.countryValue(world, "sejm", "foreign_support", hab) == 20)
        #expect(RulingEngine.countryValue(world, "sejm", "foreign_support", fra) == 15)

        // Role effects: leader gets base multi-faith mood + scaled Golden Liberty trade-off.
        var polFx = Effects(estates: 0)
        RulingEngine.addEffects(world, pol, into: &polFx)
        #expect(abs(polFx[.moodOtherFaith] - 0.10) < 1e-9)
        #expect(abs(polFx[.levySize] - 0.07) < 1e-9)       // 0.20 * 0.35
        #expect(abs(polFx[.armyQuality] - 0.028) < 1e-9)   // 0.08 * 0.35
        #expect(abs(polFx[.moodNobles] - 0.07) < 1e-9)     // 0.20 * 0.35
        #expect(abs(polFx[.crownPower] - (-0.063)) < 1e-9) // -0.18 * 0.35
        #expect(abs(polFx[.tax] - (-0.042)) < 1e-9)        // -0.12 * 0.35

        var litFx = Effects(estates: 0)
        RulingEngine.addEffects(world, lit, into: &litFx)
        #expect(abs(litFx[.levySize] - 0.08) < 1e-9)
        #expect(abs(litFx[.moodOtherFaith] - 0.10) < 1e-9)
        #expect(abs(litFx[.fortDefence] - 0.05) < 1e-9)

        // PLC formable is loaded.
        let plc = try #require(world.rulingRules.formable("PLC"))
        #expect(plc.name == "Polish-Lithuanian Commonwealth")
        #expect(plc.ai)
        #expect(plc.unique)
    }

    @Test("Stage 0 Jagiellonian election favours Jagiellon heirs and keeps Lithuania personal union intact")
    func jagiellonianElectionAndUnionContinuity() throws {
        var world = Scenario1453.makeWorld()
        let pol = try #require(world.countries.id(forTag: "POL"))
        let lit = try #require(world.countries.id(forTag: "LIT"))
        let date = GameDate(year: 1465, month: 6, day: 1)
        var rng = GameRandom(seed: 42)

        let oldRuler = try #require(world.countries.ruler[pol.index])
        #expect(world.countries.ruler[lit.index] == oldRuler)

        // Give Poland a living Jagiellon heir (e.g., Wladyslaw / John Albert).
        let jagHeir = CharacterSystem.invent(&world, court: pol, date: date, random: &rng, dynasty: "Jagiellon")
        world.countries.heir[pol.index] = jagHeir

        let beforeLiberty = RulingEngine.value(world, "sejm", "golden_liberty")
        let election = try #require(SejmSystem.holdRoyalElection(
            &world,
            leader: pol,
            oldRuler: oldRuler,
            newRuler: jagHeir,
            date: date,
            random: &rng
        ))

        // Domestic Jagiellon candidate wins, stays Stage 0, adds +3 Pacta Conventa, syncs LIT ruler.
        #expect(election.winner == pol)
        #expect(!SejmSystem.isFreeElectionActive(in: world))
        #expect(RulingEngine.state(world, "sejm")?.stage == 0)
        #expect(RulingEngine.value(world, "sejm", "golden_liberty") == beforeLiberty + 3)
        #expect(world.countries.ruler[lit.index] == jagHeir)
    }

    @Test("Ending the Jagiellon line opens Free Elections and allows a foreign royal house to win")
    func freeElectionAndForeignCandidateWin() throws {
        var world = Scenario1453.makeWorld()
        let pol = try #require(world.countries.id(forTag: "POL"))
        let fra = try #require(world.countries.id(forTag: "FRA"))
        let date = GameDate(year: 1573, month: 5, day: 11)
        var rng = GameRandom(seed: 101)

        // Ensure France has a Valois ruler and strong szlachta backing.
        let fraRuler = try #require(world.countries.ruler[fra.index])
        world.people.characters.dynasty[fraRuler.index] = "Valois"
        RulingEngine.setCountryValue(&world, "sejm", "foreign_support", pol, 15)
        SejmSystem.promoteForeignCandidate(&world, patron: fra, amount: 75)
        world.diplomacy.modifyOpinion(of: fra, by: pol, delta: 30)

        let oldRuler = world.countries.ruler[pol.index]
        let nonJagiellon = CharacterSystem.invent(&world, court: pol, date: date, random: &rng, dynasty: "Piast")
        world.countries.ruler[pol.index] = nonJagiellon

        let opBefore = world.diplomacy.opinion(of: fra, by: pol)
        let libertyBefore = RulingEngine.value(world, "sejm", "golden_liberty")

        let election = try #require(SejmSystem.holdRoyalElection(
            &world,
            leader: pol,
            oldRuler: oldRuler,
            newRuler: nonJagiellon,
            date: date,
            random: &rng
        ))

        // Free election activated (+10) + foreign winner Pacta Conventa (+8), Valois dynasty installed.
        #expect(SejmSystem.isFreeElectionActive(in: world))
        #expect(election.winner == fra)
        #expect(RulingEngine.hasFlag(world, "sejm", "foreign_king_elected"))
        #expect(world.people.characters.dynasty[nonJagiellon.index] == "Valois")
        #expect(world.diplomacy.opinion(of: fra, by: pol) == min(100, opBefore + 35))
        #expect(RulingEngine.value(world, "sejm", "golden_liberty") == libertyBefore + 18)
    }

    @Test("Golden Liberty trade-off, Liberum Veto risk at 75+ and Constitutional Reform recovery")
    func goldenLibertyAndLiberumVeto() throws {
        var world = Scenario1453.makeWorld()
        let pol = try #require(world.countries.id(forTag: "POL"))
        var rng = GameRandom(seed: 7)
        let date = GameDate(year: 1580, month: 1, day: 1)

        // Push Golden Liberty above 75 in Free Election stage.
        RulingEngine.setFlag(&world, "sejm", "free_election")
        RulingEngine.setFlag(&world, "sejm", "nihil_novi")
        RulingEngine.setValue(&world, "sejm", "golden_liberty", 80)

        SejmSystem.runMonthly(&world, date: date, random: &rng)
        #expect(SejmSystem.isLiberumVetoAtRisk(in: world))
        #expect(RulingEngine.state(world, "sejm")?.stage == 2)

        // Verify Liberum Veto & Nihil Novi modifiers apply.
        var vetoFx = Effects(estates: 0)
        RulingEngine.addEffects(world, pol, into: &vetoFx)
        #expect(vetoFx[.crownPower] < -0.20)
        #expect(vetoFx[.reformProgress] <= -0.15)
        #expect(vetoFx[.stabilityCost] >= 0.25)
        #expect(vetoFx[.levySize] >= 0.15)

        // Constitutional Reform clears Liberum Veto risk and restores crown power.
        RulingEngine.setFlag(&world, "sejm", "sejm_reformed")
        RulingEngine.setValue(&world, "sejm", "golden_liberty", 25)
        SejmSystem.runMonthly(&world, date: date, random: &rng)
        #expect(!SejmSystem.isLiberumVetoAtRisk(in: world))
        #expect(RulingEngine.state(world, "sejm")?.stage == 1)

        var reformedFx = Effects(estates: 0)
        RulingEngine.addEffects(world, pol, into: &reformedFx)
        #expect(reformedFx[.crownPower] > 0)
        #expect(reformedFx[.reformProgress] >= 0.10)
    }

    @Test("Monthly drift respects 0..100 bounds and reacts to Nihil Novi, reform and Polish-Lithuanian war")
    func monthlyDriftAndBounds() throws {
        var world = Scenario1453.makeWorld()
        let pol = try #require(world.countries.id(forTag: "POL"))
        let lit = try #require(world.countries.id(forTag: "LIT"))

        let baseDelta = SejmSystem.monthlyGoldenLibertyDelta(in: world)
        RulingEngine.setFlag(&world, "sejm", "nihil_novi")
        RulingEngine.setFlag(&world, "sejm", "free_election")
        let highDelta = SejmSystem.monthlyGoldenLibertyDelta(in: world)
        #expect(highDelta > baseDelta)

        RulingEngine.setFlag(&world, "sejm", "sejm_reformed")
        world.government.stability[pol.index] = 3
        let reformDelta = SejmSystem.monthlyGoldenLibertyDelta(in: world)
        #expect(reformDelta < highDelta)

        // Poland-Lithuania harmony vs war affects Crown Cohesion drift.
        let allyCohesion = SejmSystem.monthlyCohesionDelta(in: world)
        let krakow = try #require(world.provinces.id(named: "Krakow"))
        world.diplomacy.wars.append(War(
            id: "test_pol_lit",
            name: "Test War",
            startDate: GameDate(year: 1460, month: 1, day: 1),
            casusBelli: .claim,
            warGoal: .conquerProvince(krakow),
            attackers: [pol],
            defenders: [lit]
        ))
        let warCohesion = SejmSystem.monthlyCohesionDelta(in: world)
        #expect(warCohesion < allyCohesion - 1.0)

        // Values stay clamped in 0..100 after many months.
        var rng = GameRandom(seed: 55)
        for m in 1...60 {
            let d = GameDate(year: 1460 + (m - 1) / 12, month: ((m - 1) % 12) + 1, day: 1)
            SejmSystem.runMonthly(&world, date: d, random: &rng)
        }
        let lib = RulingEngine.value(world, "sejm", "golden_liberty")
        let coh = RulingEngine.value(world, "sejm", "crown_cohesion")
        #expect(lib >= 0 && lib <= 100)
        #expect(coh >= 0 && coh <= 100)
    }

    @Test("PLC formable refuses unmet requirements and ineligible tags, forms cleanly, and AI can form it")
    func plcFormable() throws {
        var world = Scenario1453.makeWorld()
        let pol = try #require(world.countries.id(forTag: "POL"))
        let fra = try #require(world.countries.id(forTag: "FRA"))
        let date = GameDate(year: 1569, month: 7, day: 1)

        // Refusal: France is not eligible; Poland doesn't own Vilnius/Warsaw in 1453.
        #expect(FormableSystem.form(&world, fra, "PLC", date: date) == .notEligible)
        #expect(FormableSystem.form(&world, pol, "PLC", date: date) == .requirementsNotMet)

        // Hand Poland Warsaw and Vilnius so all requirements pass.
        let warsaw = try #require(world.provinces.id(named: "Warsaw"))
        let vilnius = try #require(world.provinces.id(named: "Vilnius"))
        world.provinces.owner[warsaw.index] = pol
        world.provinces.owner[vilnius.index] = pol

        let refusal = FormableSystem.form(&world, pol, "PLC", date: date)
        #expect(refusal == nil)
        #expect(world.countries.name[pol.index] == "Polish-Lithuanian Commonwealth")
        #expect(world.rulings.formedAs[pol.index] == "PLC")
        #expect(RulingEngine.hasFlag(world, "sejm", "commonwealth_formed"))
        #expect(RulingEngine.hasFlag(world, "sejm", "union_of_lublin"))
        #expect(RulingEngine.hasFlag(world, "sejm", "free_election"))

        // Commonwealth bonuses apply.
        var plcFx = Effects(estates: 0)
        RulingEngine.addEffects(world, pol, into: &plcFx)
        #expect(plcFx[.acceptedCultures] >= 1.0)
        #expect(plcFx[.moodOtherFaith] >= 0.20)

        // AI forming check in a fresh hand-made world.
        var aiWorld = Scenario1453.makeWorld()
        let aiPol = try #require(aiWorld.countries.id(forTag: "POL"))
        aiWorld.provinces.owner[warsaw.index] = aiPol
        aiWorld.provinces.owner[vilnius.index] = aiPol
        var land = Array(repeating: false, count: aiWorld.countries.count)
        for o in aiWorld.provinces.owner {
            if let c = o { land[c.index] = true }
        }
        FormableSystem.runMonthly(&aiWorld, date: date, land: land)
        #expect(aiWorld.rulings.formedAs[aiPol.index] == "PLC")
    }

    @Test("Sejm historical events are compiled and apply ruling effects cleanly")
    func sejmEventsCompiled() throws {
        var world = Scenario1453.makeWorld()
        let pol = try #require(world.countries.id(forTag: "POL"))

        let expectedIDs = [
            "sejm_nieszawa_1454",
            "sejm_nihil_novi_1505",
            "sejm_mazovia_incorporation_1526",
            "sejm_union_of_lublin_1569",
            "sejm_warsaw_confederation_1573",
            "sejm_liberum_veto_deadlock",
            "sejm_constitutional_reform",
        ]
        for id in expectedIDs {
            #expect(world.eventRules.events.contains(where: { $0.id == id }), "Missing event \(id)")
        }

        // Trigger the Liberum Veto deadlock event for a human Poland and resolve Option B (defy the veto).
        let date = GameDate(year: 1585, month: 1, day: 1)
        world.humanCountries.insert(pol)
        RulingEngine.setValue(&world, "sejm", "golden_liberty", 80)
        let fired = EventSystem.trigger(&world, eventID: "sejm_liberum_veto_deadlock", for: pol, date: date)
        #expect(fired)
        let pending = try #require(world.events.pending.first { $0.eventID == "sejm_liberum_veto_deadlock" })
        let resolved = EventSystem.resolvePendingEvent(&world, instanceID: pending.instanceID, optionIndex: 1, date: date)
        #expect(resolved)
        #expect(RulingEngine.value(world, "sejm", "golden_liberty") == 68)
    }

    @Test("Sejm system is deterministic over 24 months and survives save/load round-trip")
    func determinismAndSaveRoundTrip() throws {
        // 1. Two independent worlds running 24 monthly + 2 yearly ruling ticks produce identical state.
        var worldA = Scenario1453.makeWorld()
        var worldB = Scenario1453.makeWorld()
        var rngA = GameRandom(seed: 20804)
        var rngB = GameRandom(seed: 20804)
        for monthOffset in 0..<24 {
            let year = 1453 + (5 + monthOffset) / 12
            let month = (5 + monthOffset) % 12 + 1
            let date = GameDate(year: year, month: month, day: 1)
            RulingEngine.runMonthly(&worldA, date: date, random: &rngA)
            RulingEngine.runMonthly(&worldB, date: date, random: &rngB)
            if month == 1 {
                RulingEngine.runYearly(&worldA, date: date, random: &rngA)
                RulingEngine.runYearly(&worldB, date: date, random: &rngB)
            }
        }
        #expect(worldA.rulings == worldB.rulings)

        // 2. Full Simulation save/load round-trip + 60-day divergence check.
        let simA = Simulation(world: Scenario1453.makeWorld(), startDate: Scenario1453.startDate, seed: 20804)
        let pol = try #require(simA.world.countries.id(forTag: "POL"))
        let fra = try #require(simA.world.countries.id(forTag: "FRA"))

        simA.advance(days: 60)
        RulingEngine.setValue(&simA.world, "sejm", "golden_liberty", 78)
        RulingEngine.setValue(&simA.world, "sejm", "crown_cohesion", 52)
        RulingEngine.setFlag(&simA.world, "sejm", "free_election")
        RulingEngine.setFlag(&simA.world, "sejm", "liberum_veto_risk")
        RulingEngine.modify(&simA.world, "sejm") { $0.stage = 2 }
        SejmSystem.promoteForeignCandidate(&simA.world, patron: fra, amount: 40)
        RulingEngine.refresh(&simA.world, pol)

        let snap = SaveSnapshot(capturing: simA)
        let data = try JSONEncoder().encode(snap)
        let decoded = try JSONDecoder().decode(SaveSnapshot.self, from: data)
        let restored = try decoded.restore()
        #expect(restored.world.rulings == simA.world.rulings)

        simA.advance(days: 60)
        restored.advance(days: 60)
        #expect(restored.world.rulings == simA.world.rulings)
    }
}
