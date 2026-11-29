import Testing
import Foundation
@testable import GezCore

@Suite("Mandate of Heaven System")
struct MandateSystemTests {
    @Test("1453 Mandate data loads Ming emperor, 12 tributaries, 3 Tusi, Shogunate Kanhe partner, Tumu aftermath and effects")
    func bundled1453Data() throws {
        let world = Scenario1453.makeWorld()
        let def = try #require(world.rulingRules.system("mandate"))
        #expect(def.name == "Mandate of Heaven")
        #expect(def.provinces.count == 141)
        #expect(def.param("crisis_threshold") == 40)
        #expect(def.param("high_threshold") == 60)
        #expect(def.param("unguarded_min_provs") == 15)
        #expect(def.param("usurp_mandate") == 50)
        #expect(def.param("kanhe_gold") == 25)

        let mng = try #require(world.countries.id(forTag: "MNG"))
        let jos = try #require(world.countries.id(forTag: "JOS"))
        let ryu = try #require(world.countries.id(forTag: "RYU"))
        let dai = try #require(world.countries.id(forTag: "DAI"))
        let jzh = try #require(world.countries.id(forTag: "JZH"))
        let hxi = try #require(world.countries.id(forTag: "HXI"))
        let lij = try #require(world.countries.id(forTag: "LIJ"))
        let boz = try #require(world.countries.id(forTag: "BOZ"))
        let shx = try #require(world.countries.id(forTag: "SHX"))
        let ash = try #require(world.countries.id(forTag: "ASH"))
        let oir = try #require(world.countries.id(forTag: "OIR"))
        let wjr = try #require(world.countries.id(forTag: "WJR"))

        #expect(RulingEngine.leader(world, "mandate") == mng)
        // 1 leader + 12 tributaries + 3 tusi + 1 kanhe_partner = 17 members
        #expect(RulingEngine.members(world, "mandate").count == 17)
        #expect(RulingEngine.holders(world, "mandate", "tributary").count == 12)
        #expect(Set(RulingEngine.holders(world, "mandate", "tusi")) == Set([lij, boz, shx]))
        #expect(RulingEngine.holders(world, "mandate", "kanhe_partner") == [ash])

        #expect(RulingEngine.hasRole(world, "mandate", jos, "tributary"))
        #expect(RulingEngine.hasRole(world, "mandate", ryu, "tributary"))
        #expect(RulingEngine.hasRole(world, "mandate", dai, "tributary"))
        #expect(RulingEngine.hasRole(world, "mandate", jzh, "tributary"))
        #expect(RulingEngine.hasRole(world, "mandate", hxi, "tributary"))
        #expect(!RulingEngine.isMember(world, "mandate", oir))
        #expect(!RulingEngine.isMember(world, "mandate", wjr))

        // Mandate starts shaken at 45 with tumu_aftermath active and initial loyalty seeded.
        #expect(RulingEngine.value(world, "mandate", "mandate") == 45)
        #expect(RulingEngine.hasFlag(world, "mandate", "tumu_aftermath"))
        #expect(RulingEngine.countryValue(world, "mandate", "tribute_loyalty", jos) == 70)
        #expect(RulingEngine.countryValue(world, "mandate", "tribute_loyalty", ryu) == 75)
        #expect(RulingEngine.countryValue(world, "mandate", "tribute_loyalty", ash) == 55)

        // Per-country tribute_loyalty respects 0..100 limits.
        var w = world
        RulingEngine.setCountryValue(&w, "mandate", "tribute_loyalty", jos, 130)
        #expect(RulingEngine.countryValue(w, "mandate", "tribute_loyalty", jos) == 100)
        RulingEngine.setCountryValue(&w, "mandate", "tribute_loyalty", jos, -20)
        #expect(RulingEngine.countryValue(w, "mandate", "tribute_loyalty", jos) == 0)

        // Role effects apply to tributary, tusi, kanhe_partner, and leader (base + scaled + tumu_aftermath).
        var josFx = Effects(estates: 0)
        RulingEngine.addEffects(world, jos, into: &josFx)
        #expect(abs(josFx[.trade] - 0.06) < 1e-9)
        #expect(abs(josFx[.learning] - 0.04) < 1e-9)

        var lijFx = Effects(estates: 0)
        RulingEngine.addEffects(world, lij, into: &lijFx)
        #expect(abs(lijFx[.fortDefence] - 0.10) < 1e-9)
        #expect(abs(lijFx[.levySize] - 0.08) < 1e-9)

        var ashFx = Effects(estates: 0)
        RulingEngine.addEffects(world, ash, into: &ashFx)
        #expect(abs(ashFx[.trade] - 0.08) < 1e-9)
        #expect(abs(ashFx[.learning] - 0.03) < 1e-9)

        var mngFx = Effects(estates: 0)
        RulingEngine.addEffects(world, mng, into: &mngFx)
        // Base leader (manpower +0.08, tax +0.05) + 45/100 scaled (crownPower +0.054, vassalOpinion +9.0,
        // tax +0.045, stabilityCost -0.045) + tumu_aftermath (armyQuality -0.08, crownPower -0.08).
        #expect(abs(mngFx[.manpower] - 0.08) < 1e-9)
        #expect(abs(mngFx[.tax] - 0.095) < 1e-9)
        #expect(abs(mngFx[.crownPower] - (-0.026)) < 1e-9)
        #expect(abs(mngFx[.armyQuality] - (-0.08)) < 1e-9)
        #expect(abs(mngFx[.vassalOpinion] - 9.0) < 1e-9)
        #expect(abs(mngFx[.stabilityCost] - (-0.045)) < 1e-9)
    }

    @Test("Qing Dynasty (QNG) formable requires Jurchen eligibility and Beijing/Manchuria provinces")
    func qingFormable() throws {
        var world = Scenario1453.makeWorld()
        let date = Scenario1453.startDate
        let jzh = try #require(world.countries.id(forTag: "JZH"))
        let jos = try #require(world.countries.id(forTag: "JOS"))

        // Ineligible country cannot form Qing.
        #expect(FormableSystem.form(&world, jos, "QNG", date: date) == .notEligible)

        // Jianzhou cannot form Qing before conquering Beijing, Shenyang, and Ula.
        #expect(FormableSystem.form(&world, jzh, "QNG", date: date) == .requirementsNotMet)

        // Grant required provinces to Jianzhou.
        for name in ["Beijing", "Hetu Ala", "Shenyang", "Ula"] {
            let pid = try #require(world.provinces.id(named: name))
            world.provinces.owner[pid.index] = jzh
        }

        let result = FormableSystem.form(&world, jzh, "QNG", date: date)
        #expect(result == nil)
        #expect(world.countries.name[jzh.index] == "Qing Dynasty")
        #expect(world.countries.color[jzh.index] == RGB(215, 170, 45))
        #expect(world.countries.shield[jzh.index] == "QNG")
        #expect(world.countries.government[jzh.index] == .monarchy)
        #expect(world.rulings.missionTree[jzh.index] == "qing")
        #expect(world.rulings.formedAs[jzh.index] == "QNG")
        #expect(RulingEngine.leader(world, "mandate") == jzh)
        #expect(RulingEngine.value(world, "mandate", "mandate") == 60)
        #expect(!RulingEngine.hasFlag(world, "mandate", "tumu_aftermath"))
        #expect(RulingEngine.state(world, "mandate")?.stage == 2)
    }

    @Test("AI Jurchen realm automatically forms Qing once requirements are met")
    func qingFormableByAI() throws {
        var world = Scenario1453.makeWorld()
        var rng = GameRandom(seed: 1453)
        let date = GameDate(year: 1510, month: 1, day: 1)
        let jzh = try #require(world.countries.id(forTag: "JZH"))

        for name in ["Beijing", "Hetu Ala", "Shenyang", "Ula"] {
            let pid = try #require(world.provinces.id(named: name))
            world.provinces.owner[pid.index] = jzh
        }

        RulingEngine.runMonthly(&world, date: date, random: &rng)
        #expect(world.rulings.formedAs[jzh.index] == "QNG")
        #expect(world.countries.name[jzh.index] == "Qing Dynasty")
    }

    @Test("Mandate crisis, Celestial Zenith, and Unguarded Northern Frontier transitions")
    func mandateStagesAndUnguardedFrontier() throws {
        var world = Scenario1453.makeWorld()
        var rng = GameRandom(seed: 7)
        let date = GameDate(year: 1455, month: 2, day: 1)
        let mng = try #require(world.countries.id(forTag: "MNG"))
        let oir = try #require(world.countries.id(forTag: "OIR"))

        // Drop Mandate below 40 -> stage 1 + mandate_crisis penalties.
        RulingEngine.setValue(&world, "mandate", "mandate", 30)
        RulingEngine.runMonthly(&world, date: date, random: &rng)
        #expect(RulingEngine.hasFlag(world, "mandate", "mandate_crisis"))
        #expect(RulingEngine.state(world, "mandate")?.stage == 1)

        var crisisFx = Effects(estates: 0)
        RulingEngine.addEffects(world, mng, into: &crisisFx)
        // tumu (-0.08) + crisis (-0.12) = -0.20 (plus -0.08 if unguarded_frontier)
        #expect(crisisFx[.armyQuality] <= -0.20)

        // Ensure OIR borders MNG with >= 15 provinces -> unguarded_frontier triggers.
        let datong = try #require(world.provinces.id(named: "Datong"))
        let datongNeighbor = try #require(world.provinces.neighbors[datong.index].first)
        world.provinces.owner[datongNeighbor.index] = oir
        RulingEngine.runMonthly(&world, date: date, random: &rng)
        let oirProvs = world.provinces.owner.filter { $0 == oir }.count
        if oirProvs >= 15 {
            #expect(RulingEngine.hasFlag(world, "mandate", "unguarded_frontier"))
            // Making OIR a tributary clears the unguarded frontier penalty.
            RulingEngine.join(&world, "mandate", oir)
            RulingEngine.addRole(&world, "mandate", oir, "tributary", date: date)
            RulingEngine.runMonthly(&world, date: date, random: &rng)
            #expect(!RulingEngine.hasFlag(world, "mandate", "unguarded_frontier"))
        }

        // Restoring Mandate to 70 clears tumu_aftermath and reaches stage 2 (Celestial Zenith).
        RulingEngine.setValue(&world, "mandate", "mandate", 70)
        RulingEngine.runMonthly(&world, date: date, random: &rng)
        #expect(!RulingEngine.hasFlag(world, "mandate", "tumu_aftermath"))
        #expect(!RulingEngine.hasFlag(world, "mandate", "mandate_crisis"))
        #expect(RulingEngine.state(world, "mandate")?.stage == 2)
    }

    @Test("Yearly Chaogong tribute, Kanhe trade missions, Sengoku pause, and Shogunate leader sync")
    func tributeAndShogunateKanheSync() throws {
        var world = Scenario1453.makeWorld()
        var rng = GameRandom(seed: 42)
        let date = GameDate(year: 1455, month: 1, day: 1)
        let mng = try #require(world.countries.id(forTag: "MNG"))
        let jos = try #require(world.countries.id(forTag: "JOS"))
        let ash = try #require(world.countries.id(forTag: "ASH"))
        let hsk = try #require(world.countries.id(forTag: "HSK"))

        world.countries.treasury[jos.index] = 200
        world.countries.treasury[ash.index] = 100
        world.countries.treasury[mng.index] = 500
        let mngBefore = world.countries.treasury[mng.index]
        let ashBefore = world.countries.treasury[ash.index]
        let josLoyaltyBefore = RulingEngine.countryValue(world, "mandate", "tribute_loyalty", jos)

        // Peaceful yearly tick: JOS sends tribute, ASH runs Kanhe trade mission (+25 gold each).
        RulingEngine.runYearly(&world, date: date, random: &rng)
        #expect(world.countries.treasury[mng.index] > mngBefore)
        #expect(world.countries.treasury[ash.index] == ashBefore + 25)
        #expect(RulingEngine.countryValue(world, "mandate", "tribute_loyalty", jos) == josLoyaltyBefore + 2)

        // Sengoku active pauses Kanhe trade bonuses and missions.
        RulingEngine.setFlag(&world, "shogunate", "sengoku_active")
        #expect(!MandateSystem.isKanheActive(in: world))
        var ashPausedFx = Effects(estates: 0)
        RulingEngine.addEffects(world, ash, into: &ashPausedFx)
        #expect(abs(ashPausedFx[.trade]) < 1e-9)
        #expect(abs(ashPausedFx[.learning]) < 1e-9)

        // When HSK usurps the Shogunate, kanhe_partner syncs to HSK by the following monthly tick
        // (data order runs mandate before shogunate).
        let kyoto = try #require(world.provinces.id(named: "Kyoto"))
        world.provinces.owner[kyoto.index] = hsk
        RulingEngine.runMonthly(&world, date: date, random: &rng)
        RulingEngine.runMonthly(&world, date: GameDate(year: 1455, month: 2, day: 1), random: &rng)
        #expect(RulingEngine.leader(world, "shogunate") == hsk)
        #expect(RulingEngine.holders(world, "mandate", "kanhe_partner") == [hsk])
        #expect(!RulingEngine.hasRole(world, "mandate", ash, "kanhe_partner"))
    }

    @Test("Beijing usurpation installs a new Son of Heaven, transfers tributaries, and clears Tumu aftermath")
    func beijingUsurpationAndSuccession() throws {
        var world = Scenario1453.makeWorld()
        var rng = GameRandom(seed: 99)
        let date = GameDate(year: 1460, month: 3, day: 1)
        let mng = try #require(world.countries.id(forTag: "MNG"))
        let oir = try #require(world.countries.id(forTag: "OIR"))
        let jos = try #require(world.countries.id(forTag: "JOS"))

        // Emperor succession lowers Mandate.
        let beforeSuccession = RulingEngine.value(world, "mandate", "mandate")
        if let ruler = world.countries.ruler[mng.index] {
            MandateSystem.rulerChanged(&world, country: mng, oldRuler: ruler, newRuler: ruler, date: date, random: &rng)
            #expect(RulingEngine.value(world, "mandate", "mandate") == beforeSuccession - 5)
        }

        // Oirats seize Beijing -> claim the Mandate.
        let beijing = try #require(world.provinces.id(named: "Beijing"))
        world.provinces.owner[beijing.index] = oir
        RulingEngine.runMonthly(&world, date: date, random: &rng)

        #expect(RulingEngine.leader(world, "mandate") == oir)
        #expect(!RulingEngine.hasFlag(world, "mandate", "tumu_aftermath"))
        #expect(world.countries.overlord[jos.index] == oir)
        #expect(world.countries.subjectType[jos.index] == .tributary)
    }

    @Test("Mandate system is deterministic over 24 months and survives save/load round-trip")
    func determinismAndSaveRoundTrip() throws {
        // 1. Two independent worlds running 24 monthly + 2 yearly ruling ticks produce identical state.
        var worldA = Scenario1453.makeWorld()
        var worldB = Scenario1453.makeWorld()
        var rngA = GameRandom(seed: 20801)
        var rngB = GameRandom(seed: 20801)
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
        let mandate = RulingEngine.value(worldA, "mandate", "mandate")
        #expect(mandate >= 0 && mandate <= 100)

        // 2. Full Simulation save/load round-trip + 60-day divergence check.
        let simA = Simulation(world: Scenario1453.makeWorld(), startDate: Scenario1453.startDate, seed: 20801)
        simA.advance(days: 60)
        RulingEngine.setValue(&simA.world, "mandate", "mandate", 33)
        RulingEngine.setFlag(&simA.world, "mandate", "mandate_crisis")

        let snap = SaveSnapshot(capturing: simA)
        let data = try JSONEncoder().encode(snap)
        let decoded = try JSONDecoder().decode(SaveSnapshot.self, from: data)
        let restored = try decoded.restore()
        #expect(restored.world.rulings == simA.world.rulings)

        simA.advance(days: 60)
        restored.advance(days: 60)
        #expect(restored.world.rulings == simA.world.rulings)
    }

    @Test("Tributary defensive shield protects loyal tributaries from outsiders, while tributaries may fight each other")
    func tributaryDefensiveShieldAndWarFreedom() throws {
        var world = Scenario1453.makeWorld()
        let date = GameDate(year: 1455, month: 4, day: 1)
        let mng = try #require(world.countries.id(forTag: "MNG"))
        let jos = try #require(world.countries.id(forTag: "JOS"))
        let dai = try #require(world.countries.id(forTag: "DAI"))
        let cha = try #require(world.countries.id(forTag: "CHA"))
        let wjr = try #require(world.countries.id(forTag: "WJR"))

        // Tributary-vs-tributary war (Dai Viet vs Champa) is allowed and does NOT call in Ming.
        #expect(MandateSystem.canTributaryDeclareWar(attacker: dai, defender: cha, in: world))
        #expect(MandateSystem.celestialDefender(in: world, attacker: dai, defender: cha) == nil)
        if case .valid = world.diplomacy.canDeclareWar(attacker: dai, defender: cha, world: world) {
            // expected
        } else {
            Issue.record("Expected Dai Viet (tributary) to be allowed to declare war on Champa")
        }

        // Outsider (Wild Jurchens) attacking a loyal tributary (Joseon) triggers Ming's defensive shield.
        #expect(MandateSystem.celestialDefender(in: world, attacker: wjr, defender: jos) == mng)
        let warResult = world.declareWar(
            attacker: wjr,
            defender: jos,
            casusBelli: .noCB,
            warGoal: .superiority,
            date: date
        )
        switch warResult {
        case .success(let war):
            #expect(war.defenders.contains(mng))
            #expect(war.defenders.contains(jos))
        case .failure(let err):
            Issue.record("Unexpected war declaration failure: \(err)")
        }

        // Collapsed Mandate (< 25) disables Ming's tributary shield.
        var weakWorld = Scenario1453.makeWorld()
        RulingEngine.setValue(&weakWorld, "mandate", "mandate", 20)
        #expect(MandateSystem.celestialDefender(in: weakWorld, attacker: wjr, defender: jos) == nil)
    }

    @Test("Claim the Mandate CB, Beijing peace usurpation, and makeTributary peace registration")
    func claimMandateCBAndPeaceHooks() throws {
        var world = Scenario1453.makeWorld()
        let date = GameDate(year: 1456, month: 6, day: 1)
        let mng = try #require(world.countries.id(forTag: "MNG"))
        let oir = try #require(world.countries.id(forTag: "OIR"))
        let jos = try #require(world.countries.id(forTag: "JOS"))
        let beijing = try #require(world.provinces.id(named: "Beijing"))

        // Oirats (eligible outsider) receive Claim the Mandate CB while tumu_aftermath / low Mandate is active.
        let cb = try #require(MandateSystem.claimMandateCasusBelli(attacker: oir, defender: mng, in: world))
        #expect(cb.name == "Claim the Mandate of Heaven")
        #expect(cb.targetProvince == beijing)

        // Loyal tributary (Joseon, loyalty 70) does NOT receive Claim the Mandate CB.
        #expect(MandateSystem.claimMandateCasusBelli(attacker: jos, defender: mng, in: world) == nil)

        // Forcing Oirats to become a tributary via peace joins them to the Mandate system and grants +3 Mandate.
        let mandateBefore = RulingEngine.value(world, "mandate", "mandate")
        MandateSystem.handleTributaryPeace(&world, winner: mng, loser: oir, date: date)
        #expect(RulingEngine.hasRole(world, "mandate", oir, "tributary"))
        #expect(RulingEngine.countryValue(world, "mandate", "tribute_loyalty", oir) == 40)
        #expect(RulingEngine.value(world, "mandate", "mandate") == mandateBefore + 3)

        // Immediate Beijing capture in peace transfers the Mandate.
        world.provinces.owner[beijing.index] = oir
        MandateSystem.handleBeijingCaptureInPeace(&world, date: date)
        #expect(RulingEngine.leader(world, "mandate") == oir)
        #expect(RulingEngine.value(world, "mandate", "mandate") == 50)
    }

    @Test("Historical Mandate events load and apply Tumu, Great Wall, and Ningbo Kanhe effects")
    func mandateHistoricalEvents() throws {
        var world = Scenario1453.makeWorld()
        let mng = try #require(world.countries.id(forTag: "MNG"))

        let expectedIDs = [
            "mandate_tumu_aftermath_1453",
            "mandate_duomen_restoration_1457",
            "mandate_great_wall_reconstruction",
            "mandate_haijin_maritime_ban",
            "mandate_prince_of_ning",
            "mandate_southwest_tusi",
            "mandate_ningbo_incident",
            "mandate_yellow_river_flood",
        ]
        for id in expectedIDs {
            #expect(world.eventRules.events.contains(where: { $0.id == id }), "Missing event \(id)")
        }

        // Great Wall reconstruction option 0 clears tumu_aftermath and boosts Mandate.
        let greatWall = try #require(world.eventRules.events.first(where: { $0.id == "mandate_great_wall_reconstruction" }))
        #expect(RulingEngine.hasFlag(world, "mandate", "tumu_aftermath"))
        let mandateBefore = RulingEngine.value(world, "mandate", "mandate")
        EventSystem.apply(greatWall.options[0].effects, to: &world, country: mng, date: GameDate(year: 1465, month: 1, day: 1))
        #expect(!RulingEngine.hasFlag(world, "mandate", "tumu_aftermath"))
        #expect(RulingEngine.value(world, "mandate", "mandate") == mandateBefore + 12)

        // Ningbo incident option 0 suspends Shogunate Kanhe missions.
        let ningbo = try #require(world.eventRules.events.first(where: { $0.id == "mandate_ningbo_incident" }))
        #expect(MandateSystem.isKanheActive(in: world))
        EventSystem.apply(ningbo.options[0].effects, to: &world, country: mng, date: GameDate(year: 1495, month: 1, day: 1))
        #expect(RulingEngine.hasFlag(world, "mandate", "kanhe_suspended"))
        #expect(!MandateSystem.isKanheActive(in: world))
    }
}
