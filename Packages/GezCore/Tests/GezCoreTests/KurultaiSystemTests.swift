import Testing
import Foundation
@testable import GezCore

@Suite("Steppe Kurultai and Chinggisid Legitimacy System")
struct KurultaiSystemTests {
    @Test("1453 Kurultai data loads 11 steppe hordes, roles, values, effects, and YUA/GLH formables")
    func bundled1453Data() throws {
        let world = Scenario1453.makeWorld()
        let def = try #require(world.rulingRules.system("kurultai"))
        #expect(def.name == "Steppe Kurultai")
        #expect(def.provinces.count == 102)
        #expect(def.param("acclamation_threshold") == 55)
        #expect(def.param("crisis_threshold") == 35)
        #expect(def.param("high_legitimacy") == 70)
        #expect(def.param("low_legitimacy") == 35)

        let nyu = try #require(world.countries.id(forTag: "NYU"))
        let oir = try #require(world.countries.id(forTag: "OIR"))
        let uzb = try #require(world.countries.id(forTag: "UZB"))
        let cri = try #require(world.countries.id(forTag: "CRI"))
        let grh = try #require(world.countries.id(forTag: "GRH"))
        let kaz = try #require(world.countries.id(forTag: "KAZ"))
        let mgh = try #require(world.countries.id(forTag: "MGH"))
        let kdl = try #require(world.countries.id(forTag: "KDL"))
        let uri = try #require(world.countries.id(forTag: "URI"))
        let nog = try #require(world.countries.id(forTag: "NOG"))
        let sib = try #require(world.countries.id(forTag: "SIB"))
        let akk = try #require(world.countries.id(forTag: "AKK"))
        let qar = try #require(world.countries.id(forTag: "QAR"))

        #expect(RulingEngine.isActive(world, "kurultai"))
        #expect(RulingEngine.leader(world, "kurultai") == nyu)
        #expect(RulingEngine.members(world, "kurultai").count == 11)

        // Bloodline and puppet roles.
        #expect(Set(RulingEngine.holders(world, "kurultai", "altan_urugh")) == Set([nyu, mgh, kdl, grh, cri, kaz, uzb]))
        #expect(Set(RulingEngine.holders(world, "kurultai", "taishi")) == Set([oir, uri, nog, sib]))
        #expect(RulingEngine.holders(world, "kurultai", "puppet_khan") == [nyu])

        // Oghuz Turkmen are excluded from the Chinggisid Kurultai.
        #expect(!RulingEngine.isMember(world, "kurultai", akk))
        #expect(!RulingEngine.isMember(world, "kurultai", qar))

        // Starting values and seeded legitimacy.
        #expect(RulingEngine.value(world, "kurultai", "khaganate_authority") == 35)
        #expect(RulingEngine.countryValue(world, "kurultai", "kurultai_legitimacy", uzb) == 75)
        #expect(RulingEngine.countryValue(world, "kurultai", "kurultai_legitimacy", oir) == 60)
        #expect(RulingEngine.countryValue(world, "kurultai", "kurultai_legitimacy", nyu) == 45)
        #expect(KurultaiSystem.hasPuppetKhanVassal(world, country: oir))

        // Role + dynamic effects: OIR gets taishi + puppet-khan regency bonus.
        var oirFx = Effects(estates: 0)
        RulingEngine.addEffects(world, oir, into: &oirFx)
        #expect(abs(oirFx[.armyQuality] - 0.05) < 1e-9)
        #expect(abs(oirFx[.levySize] - 0.08) < 1e-9)
        #expect(abs(oirFx[.crownPower] - 0.06) < 1e-9)
        #expect(abs(oirFx[.stabilityCost] - (-0.06)) < 1e-9)

        // UZB starts at 75 legitimacy (>= 70 high tier) + altan_urugh.
        var uzbFx = Effects(estates: 0)
        RulingEngine.addEffects(world, uzb, into: &uzbFx)
        #expect(abs(uzbFx[.vassalOpinion] - 8.0) < 1e-9)
        #expect(abs(uzbFx[.armyQuality] - 0.06) < 1e-9)
        #expect(abs(uzbFx[.levySize] - 0.10) < 1e-9)

        // Formables YUA and GLH loaded.
        let yua = try #require(world.rulingRules.formable("YUA"))
        #expect(yua.name == "Great Yuan")
        #expect(yua.ai && yua.unique)

        let glh = try #require(world.rulingRules.formable("GLH"))
        #expect(glh.name == "Golden Horde")
        #expect(glh.ai && glh.unique)
    }

    @Test("Puppet Khan arrangement prevents auto-usurpation; Shaybanid ruler shifts Sibir to Altan Urugh")
    func puppetRegencyAndBloodlineSync() throws {
        var world = Scenario1453.makeWorld()
        let nyu = try #require(world.countries.id(forTag: "NYU"))
        let oir = try #require(world.countries.id(forTag: "OIR"))
        let sib = try #require(world.countries.id(forTag: "SIB"))
        let date = GameDate(year: 1453, month: 6, day: 1)
        var rng = GameRandom(seed: 11)

        // OIR owns Karakorum and NYU is OIR's vassal -> runMonthly keeps NYU as puppet Khagan.
        KurultaiSystem.runMonthly(&world, date: date, random: &rng)
        #expect(RulingEngine.leader(world, "kurultai") == nyu)
        #expect(RulingEngine.hasRole(world, "kurultai", nyu, "puppet_khan"))
        #expect(!RulingEngine.hasFlag(world, "kurultai", "usurped_khaganate"))

        // Install a Shaybanid (Chinggisid) ruler in Sibir (like Ibak Khan).
        #expect(RulingEngine.hasRole(world, "kurultai", sib, "taishi"))
        let ibak = CharacterSystem.invent(&world, court: sib, date: date, random: &rng, dynasty: "Shaybanid")
        world.countries.ruler[sib.index] = ibak
        KurultaiSystem.runMonthly(&world, date: date, random: &rng)

        #expect(RulingEngine.hasRole(world, "kurultai", sib, "altan_urugh"))
        #expect(!RulingEngine.hasRole(world, "kurultai", sib, "taishi"))
        #expect(KurultaiSystem.isChinggisid(world, ruler: ibak))
        #expect(!KurultaiSystem.isChinggisid(world, ruler: world.countries.ruler[oir.index]))
    }

    @Test("Non-Chinggisid Khaganate usurpation inflicts backlash and severe legitimacy drain")
    func esenUsurpationBacklash() throws {
        var world = Scenario1453.makeWorld()
        let oir = try #require(world.countries.id(forTag: "OIR"))
        let date = GameDate(year: 1453, month: 10, day: 1)
        var rng = GameRandom(seed: 22)

        RulingEngine.setLeader(&world, "kurultai", oir, date: date)
        RulingEngine.setFlag(&world, "kurultai", "usurped_khaganate")
        KurultaiSystem.runMonthly(&world, date: date, random: &rng)

        #expect(RulingEngine.state(world, "kurultai")?.stage == 1)

        var fx = Effects(estates: 0)
        RulingEngine.addEffects(world, oir, into: &fx)
        #expect(fx[.crownPower] < -0.10)
        #expect(fx[.stabilityCost] > 0.15)
        #expect(fx[.moodNobles] < -0.10)

        let legDelta = KurultaiSystem.monthlyLegitimacyDelta(in: world, country: oir)
        let authDelta = KurultaiSystem.monthlyKhaganateAuthorityDelta(in: world)
        #expect(legDelta < 0)
        #expect(authDelta < 0)
    }

    @Test("Succession Kurultai acclaims strong Chinggisids and triggers crisis for weak non-Chinggisids")
    func successionKurultaiOutcomes() throws {
        var world = Scenario1453.makeWorld()
        let uzb = try #require(world.countries.id(forTag: "UZB"))
        let nog = try #require(world.countries.id(forTag: "NOG"))
        let date = GameDate(year: 1460, month: 5, day: 1)
        var rng = GameRandom(seed: 33)

        // 1. Strong Chinggisid heir in UZB -> Acclaimed.
        let strongKhan = CharacterSystem.invent(&world, court: uzb, date: date, random: &rng, dynasty: "Shaybanid")
        world.people.characters.skills[strongKhan.index][Skill.martial.rawValue] = 15
        world.people.characters.skills[strongKhan.index][Skill.diplomacy.rawValue] = 12
        world.countries.prestige[uzb.index] = 40
        RulingEngine.setCountryValue(&world, "kurultai", "kurultai_legitimacy", uzb, 70)

        let outcomeGood = KurultaiSystem.holdSuccessionKurultai(
            &world, country: uzb, newRuler: strongKhan, date: date, random: &rng
        )
        #expect(outcomeGood == .acclaimed)
        #expect(RulingEngine.countryValue(world, "kurultai", "kurultai_legitimacy", uzb) == 80)

        // 2. Weak non-Chinggisid ruler in NOG with low legitimacy -> Succession Crisis + event.
        let weakBey = CharacterSystem.invent(&world, court: nog, date: date, random: &rng, dynasty: "Manghit")
        world.people.characters.skills[weakBey.index][Skill.martial.rawValue] = 3
        world.people.characters.skills[weakBey.index][Skill.diplomacy.rawValue] = 3
        world.countries.prestige[nog.index] = -20
        RulingEngine.setCountryValue(&world, "kurultai", "kurultai_legitimacy", nog, 25)
        let stabBefore = world.government.stability[nog.index]

        let outcomeBad = KurultaiSystem.holdSuccessionKurultai(
            &world, country: nog, newRuler: weakBey, date: date, random: &rng
        )
        #expect(outcomeBad == .crisis)
        // Base crisis applies -20 legitimacy and -1 stability, then AI immediately resolves
        // the triggered `kurultai_succession_crisis` event (either +12 or -6 legitimacy / -1 stab).
        #expect(RulingEngine.countryValue(world, "kurultai", "kurultai_legitimacy", nog) <= 17)
        #expect(world.government.stability[nog.index] <= stabBefore - 1)
    }

    @Test("Death of usurping Khagan triggers Great Kurultai election favouring Chinggisids")
    func greatKurultaiElectionAfterUsurpation() throws {
        var world = Scenario1453.makeWorld()
        let oir = try #require(world.countries.id(forTag: "OIR"))
        let uzb = try #require(world.countries.id(forTag: "UZB"))
        let date = GameDate(year: 1455, month: 4, day: 1)
        var rng = GameRandom(seed: 44)

        RulingEngine.setLeader(&world, "kurultai", oir, date: date)
        RulingEngine.setFlag(&world, "kurultai", "usurped_khaganate")
        RulingEngine.setCountryValue(&world, "kurultai", "kurultai_legitimacy", oir, 20)
        RulingEngine.setCountryValue(&world, "kurultai", "kurultai_legitimacy", uzb, 90)
        world.countries.prestige[uzb.index] = 60

        let newOirRuler = CharacterSystem.invent(&world, court: oir, date: date, random: &rng, dynasty: "Choros")
        KurultaiSystem.rulerChanged(
            &world,
            country: oir,
            oldRuler: world.countries.ruler[oir.index],
            newRuler: newOirRuler,
            date: date,
            random: &rng
        )

        let newLeader = try #require(RulingEngine.leader(world, "kurultai"))
        #expect(newLeader != oir)
        #expect(RulingEngine.hasRole(world, "kurultai", newLeader, "altan_urugh"))
        #expect(!RulingEngine.hasFlag(world, "kurultai", "usurped_khaganate"))
    }

    @Test("Independent Chinggisid conquering Karakorum claims the Great Khaganate")
    func karakorumConquestTransfersKhaganate() throws {
        var world = Scenario1453.makeWorld()
        let mgh = try #require(world.countries.id(forTag: "MGH"))
        let karakorum = try #require(world.provinces.id(named: "Karakorum"))
        let date = GameDate(year: 1465, month: 8, day: 1)
        var rng = GameRandom(seed: 55)

        // MGH conquers Karakorum independently.
        world.provinces.owner[karakorum.index] = mgh
        RulingEngine.setFlag(&world, "kurultai", "usurped_khaganate")
        let authBefore = RulingEngine.value(world, "kurultai", "khaganate_authority")

        KurultaiSystem.runMonthly(&world, date: date, random: &rng)

        #expect(RulingEngine.leader(world, "kurultai") == mgh)
        #expect(!RulingEngine.hasFlag(world, "kurultai", "usurped_khaganate"))
        #expect(RulingEngine.value(world, "kurultai", "khaganate_authority") > authBefore)
    }

    @Test("Great Yuan (YUA) and Golden Horde (GLH) formables enforce eligibility and apply rewards")
    func steppeFormables() throws {
        var world = Scenario1453.makeWorld()
        let nyu = try #require(world.countries.id(forTag: "NYU"))
        let grh = try #require(world.countries.id(forTag: "GRH"))
        let fra = try #require(world.countries.id(forTag: "FRA"))
        let akk = try #require(world.countries.id(forTag: "AKK"))
        let date = GameDate(year: 1485, month: 7, day: 1)

        // Refusal checks.
        #expect(FormableSystem.form(&world, fra, "YUA", date: date) == .notEligible)
        #expect(FormableSystem.form(&world, akk, "GLH", date: date) == .notEligible)
        #expect(FormableSystem.form(&world, nyu, "YUA", date: date) == .requirementsNotMet)
        #expect(FormableSystem.form(&world, grh, "GLH", date: date) == .requirementsNotMet)

        // Grant Great Yuan provinces to NYU and form YUA.
        for name in ["Karakorum", "Beijing", "Shangdu"] {
            let pid = try #require(world.provinces.id(named: name))
            world.provinces.owner[pid.index] = nyu
        }
        #expect(FormableSystem.form(&world, nyu, "YUA", date: date) == nil)
        #expect(world.countries.name[nyu.index] == "Great Yuan")
        #expect(world.rulings.formedAs[nyu.index] == "YUA")
        #expect(RulingEngine.hasFlag(world, "kurultai", "great_yuan_restored"))
        #expect(RulingEngine.leader(world, "kurultai") == nyu)
        #expect(RulingEngine.state(world, "kurultai")?.stage == 2)

        // Grant Golden Horde provinces to GRH and form GLH.
        for name in ["Saray", "Astrakhan", "Kazan", "Qirq Yer", "Saraychik"] {
            let pid = try #require(world.provinces.id(named: name))
            world.provinces.owner[pid.index] = grh
        }
        #expect(FormableSystem.form(&world, grh, "GLH", date: date) == nil)
        #expect(world.countries.name[grh.index] == "Golden Horde")
        #expect(world.rulings.formedAs[grh.index] == "GLH")
        #expect(RulingEngine.hasFlag(world, "kurultai", "golden_horde_restored"))
    }

    @Test("All 7 Kurultai historical and systemic events load cleanly")
    func kurultaiEventsLoaded() {
        let world = Scenario1453.makeWorld()
        let expected = [
            "kurultai_esen_khagan_1453",
            "kurultai_alag_rebellion_1454",
            "kurultai_dayan_khan_1480",
            "kurultai_kazakh_secession_1465",
            "kurultai_yasa_vs_sharia",
            "kurultai_great_stand_ugra_1480",
            "kurultai_succession_crisis",
        ]
        for id in expected {
            #expect(world.eventRules.event(id: id) != nil, "Missing event \(id)")
        }
    }

    @Test("Kurultai values stay bounded, deterministic over 24 months, and survive save/load round-trip")
    func limitsDeterminismAndSaveRoundTrip() throws {
        // 1. Two independent worlds running 24 monthly + 2 yearly ruling ticks produce identical state.
        var worldA = Scenario1453.makeWorld()
        var worldB = Scenario1453.makeWorld()
        var rngA = GameRandom(seed: 20805)
        var rngB = GameRandom(seed: 20805)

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

        // Range limits.
        let auth = RulingEngine.value(worldA, "kurultai", "khaganate_authority")
        #expect(auth >= 0 && auth <= 100)
        for m in RulingEngine.members(worldA, "kurultai") {
            let leg = RulingEngine.countryValue(worldA, "kurultai", "kurultai_legitimacy", m)
            #expect(leg >= 0 && leg <= 100)
        }

        // 2. Full Simulation save/load round-trip + 60-day equality.
        let simA = Simulation(world: Scenario1453.makeWorld(), startDate: Scenario1453.startDate, seed: 20805)
        let oir = try #require(simA.world.countries.id(forTag: "OIR"))
        simA.advance(days: 60)
        RulingEngine.setLeader(&simA.world, "kurultai", oir, date: simA.date)
        RulingEngine.setFlag(&simA.world, "kurultai", "usurped_khaganate")
        RulingEngine.setValue(&simA.world, "kurultai", "khaganate_authority", 22)
        RulingEngine.setCountryValue(&simA.world, "kurultai", "kurultai_legitimacy", oir, 30)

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
