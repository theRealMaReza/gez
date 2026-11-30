import Foundation
import Testing
@testable import GezCore

@Suite("Mandala Tribute Rings System (Phase 20.8)")
struct MandalaSystemTests {

    @Test("1453 Mandala data loads with 30 members, 4 centers, 7 outer-ring subjects, and Dai Viet excluded")
    func dataLoadsCorrectly() throws {
        let world = Scenario1453.makeWorld()
        let def = try #require(world.rulingRules.system("mandala"))
        #expect(def.name == "Mandala Tribute Rings")
        #expect(def.provinces.count == 126)

        let ayu = try #require(world.countries.id(forTag: "AYU"))
        let ava = try #require(world.countries.id(forTag: "AVA"))
        let maj = try #require(world.countries.id(forTag: "MAJ"))
        let mlc = try #require(world.countries.id(forTag: "MLC"))
        let dai = try #require(world.countries.id(forTag: "DAI"))

        let hse = try #require(world.countries.id(forTag: "HSE"))
        let hsi = try #require(world.countries.id(forTag: "HSI"))
        let kal = try #require(world.countries.id(forTag: "KAL"))
        let pat = try #require(world.countries.id(forTag: "PAT"))
        let ked = try #require(world.countries.id(forTag: "KED"))
        let bal = try #require(world.countries.id(forTag: "BAL"))
        let plb = try #require(world.countries.id(forTag: "PLB"))

        #expect(RulingEngine.isActive(world, "mandala"))
        #expect(RulingEngine.leader(world, "mandala") == ayu)
        #expect(RulingEngine.members(world, "mandala").count == 30)
        #expect(!RulingEngine.isMember(world, "mandala", dai))

        #expect(Set(RulingEngine.holders(world, "mandala", "mandala_center")) == Set([ava, ayu, maj, mlc]))
        #expect(Set(RulingEngine.holders(world, "mandala", "outer_ring")) == Set([hse, hsi, kal, pat, ked, bal, plb]))
        #expect(RulingEngine.holders(world, "mandala", "maritime_entrepot").count == 9)

        #expect(RulingEngine.countryValue(world, "mandala", "mandala_aura", ayu) == 72)
        #expect(RulingEngine.countryValue(world, "mandala", "mandala_aura", mlc) == 68)
        #expect(RulingEngine.countryValue(world, "mandala", "mandala_aura", ava) == 62)
        #expect(RulingEngine.countryValue(world, "mandala", "mandala_aura", maj) == 52)
        #expect(RulingEngine.value(world, "mandala", "mandala_splendour") >= 50)
    }

    @Test("Rising independent realm gains mandala_center, weak center falls, and leader follows highest Aura")
    func centerRiseFallAndLeaderSync() throws {
        var world = Scenario1453.makeWorld()
        var rng = GameRandom(seed: 20806)
        let date = GameDate(year: 1455, month: 6, day: 1)

        let peg = try #require(world.countries.id(forTag: "PEG"))
        let mlc = try #require(world.countries.id(forTag: "MLC"))
        let maj = try #require(world.countries.id(forTag: "MAJ"))
        let bal = try #require(world.countries.id(forTag: "BAL"))
        let plb = try #require(world.countries.id(forTag: "PLB"))

        #expect(!RulingEngine.hasRole(world, "mandala", peg, "mandala_center"))

        // Lift Pegu's Aura above center_rise_aura (65) and above all other centers.
        RulingEngine.setCountryValue(&world, "mandala", "mandala_aura", peg, 88)
        // Strip Majapahit's subjects and collapse its Aura below center_fall_aura (25).
        world.countries.overlord[bal.index] = nil
        world.countries.subjectType[bal.index] = nil
        world.countries.overlord[plb.index] = nil
        world.countries.subjectType[plb.index] = nil
        RulingEngine.setCountryValue(&world, "mandala", "mandala_aura", maj, 18)

        MandalaSystem.runMonthly(&world, date: date, random: &rng)

        #expect(RulingEngine.hasRole(world, "mandala", peg, "mandala_center"))
        #expect(!RulingEngine.hasRole(world, "mandala", maj, "mandala_center"))
        #expect(!RulingEngine.hasRole(world, "mandala", bal, "outer_ring"))
        #expect(RulingEngine.leader(world, "mandala") == peg)

        // Malacca surpassing Pegu becomes foremost leader.
        RulingEngine.setCountryValue(&world, "mandala", "mandala_aura", mlc, 96)
        MandalaSystem.runMonthly(&world, date: GameDate(year: 1455, month: 7, day: 1), random: &rng)
        #expect(RulingEngine.leader(world, "mandala") == mlc)
    }

    @Test("Yearly Bunga Mas tribute transfers gold and prestige from outer_ring subjects to their Mandala Center")
    func yearlyBungaMasTribute() throws {
        var world = Scenario1453.makeWorld()
        var rng = GameRandom(seed: 20806)
        let ayu = try #require(world.countries.id(forTag: "AYU"))
        let pat = try #require(world.countries.id(forTag: "PAT"))

        world.countries.treasury[pat.index] = 200
        let ayuTreasuryBefore = world.countries.treasury[ayu.index]
        let patTreasuryBefore = world.countries.treasury[pat.index]
        let ayuPrestigeBefore = world.countries.prestige[ayu.index]

        MandalaSystem.runYearly(&world, date: GameDate(year: 1454, month: 1, day: 1), random: &rng)

        #expect(world.countries.treasury[pat.index] < patTreasuryBefore)
        #expect(world.countries.treasury[ayu.index] > ayuTreasuryBefore)
        #expect(world.countries.prestige[ayu.index] > ayuPrestigeBefore)
    }

    @Test("Unhappy outer tributary defects to stronger nearby rival Mandala Center when overlord Aura collapses")
    func fluidTributeRingDefection() throws {
        var world = Scenario1453.makeWorld()
        var rng = GameRandom(seed: 20806)
        let ayu = try #require(world.countries.id(forTag: "AYU"))
        let mlc = try #require(world.countries.id(forTag: "MLC"))
        let pat = try #require(world.countries.id(forTag: "PAT"))

        #expect(world.countries.overlord[pat.index] == ayu)
        #expect(world.countries.subjectType[pat.index] == .tributary)
        #expect(MandalaSystem.withinMandalaReach(world, pat, mlc))

        // Collapse Ayutthaya's Aura and opinion while Malacca shines brightly.
        RulingEngine.setCountryValue(&world, "mandala", "mandala_aura", ayu, 22)
        RulingEngine.setCountryValue(&world, "mandala", "mandala_aura", mlc, 82)
        world.diplomacy.setOpinion(of: ayu, by: pat, value: -10)
        world.diplomacy.setOpinion(of: mlc, by: pat, value: 30)

        MandalaSystem.runYearly(&world, date: GameDate(year: 1454, month: 1, day: 1), random: &rng)

        #expect(world.countries.overlord[pat.index] == mlc)
        #expect(world.countries.subjectType[pat.index] == .tributary)
        #expect(RulingEngine.hasRole(world, "mandala", pat, "outer_ring"))
    }

    @Test("Succession Oath Crisis dips Aura, fires crisis event for weak heir, and can loose unhappy tributaries")
    func successionOathCrisis() throws {
        var world = Scenario1453.makeWorld()
        var rng = GameRandom(seed: 20806)
        let date = GameDate(year: 1460, month: 3, day: 10)
        let ayu = try #require(world.countries.id(forTag: "AYU"))
        let mlc = try #require(world.countries.id(forTag: "MLC"))
        let ked = try #require(world.countries.id(forTag: "KED"))

        // Create a weak heir (dip=4, mil=4 -> score=8 < 14 -> .crisis).
        let weakHeir = CharacterSystem.invent(&world, court: ayu, date: date, random: &rng, dynasty: "Suphannaphum")
        world.people.characters.skills[weakHeir.index][Skill.diplomacy.rawValue] = 4
        world.people.characters.skills[weakHeir.index][Skill.martial.rawValue] = 4
        #expect(MandalaSystem.evaluateSuccessionOath(in: world, newRuler: weakHeir) == .crisis)

        // Set Ayutthaya's Aura to 45 so the -20 crisis dip (even if AI picks the +10 gift option)
        // stays strictly below oath_crisis_aura (40).
        RulingEngine.setCountryValue(&world, "mandala", "mandala_aura", ayu, 45)
        RulingEngine.setCountryValue(&world, "mandala", "mandala_aura", mlc, 80)
        world.diplomacy.setOpinion(of: ayu, by: ked, value: -5)
        world.diplomacy.setOpinion(of: mlc, by: ked, value: 25)

        let oldRuler = world.countries.ruler[ayu.index]
        world.countries.ruler[ayu.index] = weakHeir
        MandalaSystem.rulerChanged(
            &world,
            country: ayu,
            oldRuler: oldRuler,
            newRuler: weakHeir,
            date: date,
            random: &rng
        )

        // Aura dropped by 20 (then optionally modified by the auto-resolved crisis event choice).
        #expect(RulingEngine.countryValue(world, "mandala", "mandala_aura", ayu) <= 40)
        // Unhappy Kedah defected to stronger Malacca on the weak succession.
        #expect(world.countries.overlord[ked.index] == mlc)
    }

    @Test("Mandala Aura tiers and reform flags apply expected government effects")
    func mandalaEffects() throws {
        var world = Scenario1453.makeWorld()
        let ayu = try #require(world.countries.id(forTag: "AYU"))
        let mlc = try #require(world.countries.id(forTag: "MLC"))

        // High Aura (AYU starts at 72 >= 70).
        var fxHigh = Effects(estates: 0)
        MandalaSystem.addEffects(world, country: ayu, into: &fxHigh)
        #expect(fxHigh[.vassalOpinion] >= 10)
        #expect(fxHigh[.trade] > 0)
        #expect(fxHigh[.stabilityCost] < 0)

        // Sakdina flag adds crown power & tax for AYU.
        RulingEngine.setFlag(&world, "mandala", "sakdina_reforms")
        var fxSakdina = Effects(estates: 0)
        MandalaSystem.addEffects(world, country: ayu, into: &fxSakdina)
        #expect(fxSakdina[.crownPower] > fxHigh[.crownPower])
        #expect(fxSakdina[.tax] > fxHigh[.tax])

        // Low Aura applies penalties.
        RulingEngine.setCountryValue(&world, "mandala", "mandala_aura", mlc, 20)
        var fxLow = Effects(estates: 0)
        MandalaSystem.addEffects(world, country: mlc, into: &fxLow)
        #expect(fxLow[.vassalOpinion] < 0)
        #expect(fxLow[.crownPower] < 0)
    }

    @Test("Southeast Asian formables (BRM, SIA, NUS, MLY, VIE) enforce triggers and transform countries")
    func southeastAsianFormables() throws {
        var world = Scenario1453.makeWorld()
        let date = GameDate(year: 1500, month: 1, day: 1)

        let ava = try #require(world.countries.id(forTag: "AVA"))
        let ayu = try #require(world.countries.id(forTag: "AYU"))
        let dai = try #require(world.countries.id(forTag: "DAI"))
        let fra = try #require(world.countries.id(forTag: "FRA"))

        for fid in ["BRM", "SIA", "NUS", "MLY", "VIE"] {
            #expect(world.rulingRules.formable(fid) != nil, "Missing formable \(fid)")
        }

        // Refusal checks: notEligible and requirementsNotMet.
        #expect(FormableSystem.form(&world, fra, "BRM", date: date) == .notEligible)
        #expect(FormableSystem.form(&world, ava, "BRM", date: date) == .requirementsNotMet)

        // Give Ava the required provinces for Burma (BRM).
        for pname in ["Ava", "Pegu", "Toungoo", "Prome", "Martaban"] {
            let pid = try #require(world.provinces.id(named: pname))
            world.provinces.owner[pid.index] = ava
        }
        #expect(FormableSystem.form(&world, ava, "BRM", date: date) == nil)
        #expect(world.countries.name[ava.index] == "Burma")
        #expect(world.rulings.formedAs[ava.index] == "BRM")
        #expect(RulingEngine.hasFlag(world, "mandala", "toungoo_hegemony"))
        #expect(RulingEngine.hasRole(world, "mandala", ava, "mandala_center"))

        // Give Dai Viet the required provinces for Dai Nam (VIE) — works outside Mandala.
        for pname in ["Thang Long", "Thuan Hoa", "Vijaya", "Prey Nokor"] {
            let pid = try #require(world.provinces.id(named: pname))
            world.provinces.owner[pid.index] = dai
        }
        #expect(FormableSystem.form(&world, dai, "VIE", date: date) == nil)
        #expect(world.countries.name[dai.index] == "Dai Nam")
        #expect(world.rulings.formedAs[dai.index] == "VIE")

        // AI forming test for Siam (SIA).
        for pname in ["Ayutthaya", "Chiang Mai", "Phitsanulok", "Ligor"] {
            let pid = try #require(world.provinces.id(named: pname))
            world.provinces.owner[pid.index] = ayu
        }
        var rng = GameRandom(seed: 20806)
        RulingEngine.runMonthly(&world, date: date, random: &rng)
        #expect(world.rulings.formedAs[ayu.index] == "SIA")
        #expect(world.countries.name[ayu.index] == "Siam")
    }

    @Test("All 7 Mandala events load cleanly from events1453.json")
    func mandalaEventsLoad() {
        let world = Scenario1453.makeWorld()
        let expected = [
            "mandala_trailok_sakdina_1454",
            "mandala_malacca_undang_1456",
            "mandala_shin_sawbu_shwedagon_1455",
            "mandala_demak_rise_1475",
            "mandala_toungoo_ascendancy_1530",
            "mandala_bunga_mas_embassy",
            "mandala_water_of_allegiance_crisis",
        ]
        for id in expected {
            #expect(world.eventRules.event(id: id) != nil, "Missing event \(id)")
        }
    }

    @Test("Mandala values stay bounded, deterministic over 24 months, and survive save/load round-trip")
    func limitsDeterminismAndSaveRoundTrip() throws {
        var worldA = Scenario1453.makeWorld()
        var worldB = Scenario1453.makeWorld()
        var rngA = GameRandom(seed: 20806)
        var rngB = GameRandom(seed: 20806)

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

        let splendour = RulingEngine.value(worldA, "mandala", "mandala_splendour")
        #expect(splendour >= 0 && splendour <= 100)
        for m in RulingEngine.members(worldA, "mandala") {
            let aura = RulingEngine.countryValue(worldA, "mandala", "mandala_aura", m)
            #expect(aura >= 0 && aura <= 100)
        }

        // Full Simulation save/load round-trip + 60-day equality.
        let simA = Simulation(world: Scenario1453.makeWorld(), startDate: Scenario1453.startDate, seed: 20806)
        let mlc = try #require(simA.world.countries.id(forTag: "MLC"))
        simA.advance(days: 60)
        RulingEngine.setFlag(&simA.world, "mandala", "laksamana_ordinances")
        RulingEngine.setValue(&simA.world, "mandala", "mandala_splendour", 66)
        RulingEngine.setCountryValue(&simA.world, "mandala", "mandala_aura", mlc, 84)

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
