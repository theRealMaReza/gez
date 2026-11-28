import Testing
import Foundation
@testable import GezCore

@Suite("Mandate of Heaven System")
struct MandateSystemTests {
    @Test("1453 Mandate data loads Ming emperor, 12 tributaries, 3 Tusi, Shogunate Kanhe partner, 141 provinces and effects")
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

        // Mandate starts shaken at 45 after the 1449 Tumu Crisis.
        #expect(RulingEngine.value(world, "mandate", "mandate") == 45)

        // Per-country tribute_loyalty respects 0..100 limits.
        var w = world
        RulingEngine.setCountryValue(&w, "mandate", "tribute_loyalty", jos, 130)
        #expect(RulingEngine.countryValue(w, "mandate", "tribute_loyalty", jos) == 100)
        RulingEngine.setCountryValue(&w, "mandate", "tribute_loyalty", jos, -20)
        #expect(RulingEngine.countryValue(w, "mandate", "tribute_loyalty", jos) == 0)

        // Role effects apply to tributary, tusi, kanhe_partner, and leader (base + 45/100 scaled).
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
        // Base leader (manpower +0.08, tax +0.05) + 45/100 scaled (crownPower +0.054, vassalOpinion +9.0, tax +0.045, stabilityCost -0.045)
        #expect(abs(mngFx[.manpower] - 0.08) < 1e-9)
        #expect(abs(mngFx[.tax] - 0.095) < 1e-9)
        #expect(abs(mngFx[.crownPower] - 0.054) < 1e-9)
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
}
