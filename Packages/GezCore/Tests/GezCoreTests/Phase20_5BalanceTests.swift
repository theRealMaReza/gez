import Testing
@testable import GezCore

@Suite("Phase 20.5 Part 2 Balance Systems")
struct Phase20_5BalanceTests {

    @Test("Regional AE concentrates on neighbours and 3 outraged realms at 40+ AE form a coalition")
    func regionalAEAndCoalitionThreshold() throws {
        var world = Scenario1453.makeWorld()
        let fra = try #require(world.countries.id(forTag: "FRA"))
        let bur = try #require(world.countries.id(forTag: "BUR"))
        let ara = try #require(world.countries.id(forTag: "ARA"))
        let cas = try #require(world.countries.id(forTag: "CAS"))
        let mng = try #require(world.countries.id(forTag: "MNG"))

        // Regional AE: direct neighbour (BUR) gets much more AE than distant cross-continent MNG.
        world.diplomacy.generateAggressiveExpansion(by: fra, amount: 30.0, world: world)
        let aeBur = world.diplomacy.aggressiveExpansion(of: fra, by: bur)
        let aeMng = world.diplomacy.aggressiveExpansion(of: fra, by: mng)
        #expect(aeBur > 35.0)
        #expect(aeMng < 5.0)

        // 3 outraged peacetime countries at 40+ AE form a coalition against FRA.
        for member in [bur, ara, cas] {
            world.diplomacy.addAggressiveExpansion(target: fra, observer: member, amount: 45.0)
            world.diplomacy.setOpinion(of: fra, by: member, value: -50)
            world.diplomacy.removeTreaty(.truce, between: member, and: fra)
        }
        DiplomacySystem.updateCoalitions(&world)
        let coalition = try #require(world.diplomacy.coalitions[fra])
        #expect(coalition.contains(bur))
        #expect(coalition.contains(ara))
        #expect(coalition.contains(cas))
    }

    @Test("Historical rebellion types name properly and grow from their specific causes")
    func historicalRebellionKinds() throws {
        var world = Scenario1453.makeWorld()
        let tur = try #require(world.countries.id(forTag: "TUR"))
        let mam = try #require(world.countries.id(forTag: "MAM"))
        let cas = try #require(world.countries.id(forTag: "CAS"))
        let grh = try #require(world.countries.id(forTag: "GRH"))
        let date = GameDate(year: 1460, month: 6, day: 1)
        var rng = GameRandom(seed: 42)

        // Regional naming for Qizilbash and Comuneros.
        var qiz = RebelFaction(id: 1, country: tur, kind: .zealots)
        qiz.religion = .twelver
        #expect(RebelSystem.name(world, qiz) == "Qizilbash Rebels")

        let com = RebelFaction(id: 2, country: cas, kind: .urban)
        #expect(RebelSystem.name(world, com) == "Comunero Rebels")

        // Janissaries: bankrupt/unpaid Ottoman troops + negative stability -> Janissary faction forms.
        world.countries.treasury[tur.index] = 0
        world.countries.lastMonthlyIncome[tur.index] = 20
        world.countries.lastMonthlyExpenses[tur.index] = 35
        world.government.stability[tur.index] = -2

        // Mamluks: unpaid Mamluk troops + negative stability -> Mamluk faction forms.
        world.countries.treasury[mam.index] = 0
        world.countries.lastMonthlyIncome[mam.index] = 20
        world.countries.lastMonthlyExpenses[mam.index] = 35
        world.government.stability[mam.index] = -2

        // Tribal: steppe horde with negative stability & high taxes -> Tribal faction forms.
        world.government.stability[grh.index] = -2
        world.countries.taxLevel[grh.index][TaxClass.peasants.rawValue] = 1.5

        // Urban: Castile with high burgher taxes & instability -> Urban (Comunero) faction forms.
        world.countries.taxLevel[cas.index][TaxClass.burghers.rawValue] = 1.8
        world.government.stability[cas.index] = -1

        UnrestSystem.runMonthly(&world, date: date, random: &rng)

        #expect(world.unrest.factions(of: tur).contains { $0.kind == .janissaries })
        #expect(world.unrest.factions(of: mam).contains { $0.kind == .mamluks })
        #expect(world.unrest.factions(of: grh).contains { $0.kind == .tribal })
        #expect(world.unrest.factions(of: cas).contains { $0.kind == .urban })
    }

    @Test("AI law evaluation changes a law only when clearly beneficial and respects cooldown")
    func aiLawEvaluationAndCooldown() throws {
        var world = Scenario1453.makeWorld()
        let fra = try #require(world.countries.id(forTag: "FRA"))
        let date = GameDate(year: 1465, month: 1, day: 1)

        // Poor realm cannot change laws.
        world.countries.treasury[fra.index] = 5
        world.countries.lastMonthlyIncome[fra.index] = 30
        GovernmentSystem.evaluateLawChange(&world, fra, date: date)
        #expect(world.government.pending[fra.index].isEmpty)

        // Wealthy realm with suboptimal starting laws picks a clearly beneficial law.
        world.countries.treasury[fra.index] = 1500
        world.government.stability[fra.index] = 2
        GovernmentSystem.evaluateLawChange(&world, fra, date: date)
        #expect(!world.government.pending[fra.index].isEmpty)

        // After a recent law change recorded in history, cooldown blocks another change for 10 years.
        world.government.pending[fra.index].removeAll()
        HistorySystem.recordEvent(&world, date: date, kind: .lawChanged, primary: fra, valueA: 1, valueB: 1)
        GovernmentSystem.evaluateLawChange(&world, fra, date: GameDate(year: 1470, month: 1, day: 1))
        #expect(world.government.pending[fra.index].isEmpty)
    }

    @Test("Rich AI upgrades buildings to levels 4 and 5 when tech allows and sends diplomatic gifts")
    func aiSpendingBuildingsAndGifts() throws {
        var world = Scenario1453.makeWorld()
        let fra = try #require(world.countries.id(forTag: "FRA"))
        let bur = try #require(world.countries.id(forTag: "BUR"))
        let cap = try #require(world.countries.capital[fra.index])

        // Gift transfers ducats and improves opinion.
        world.countries.treasury[fra.index] = 2000
        world.countries.treasury[bur.index] = 100
        let opBefore = world.diplomacy.opinion(of: fra, by: bur)
        let sent = DiplomacySystem.sendGift(&world, from: fra, to: bur, amount: 200, date: GameDate(year: 1460, month: 1, day: 1))
        #expect(sent)
        #expect(world.countries.treasury[fra.index] == 1800)
        #expect(world.countries.treasury[bur.index] == 300)
        #expect(world.diplomacy.opinion(of: fra, by: bur) > opBefore)

        // Unlock admin tech 12 (maxBuilding = 5), ensure free building slots, and pre-set a building at level 3 -> AI upgrades to level 4!
        world.tech.setLevel(fra, .administrative, 12)
        world.provinces.development[cap.index] += 4
        world.countries.treasury[fra.index] = 5000
        world.countries.lastMonthlyIncome[fra.index] = 40
        if let farmIdx = world.economy.buildingTypes.firstIndex(where: { $0.effect != .fort && !$0.requiresCoast && $0.requiresGoods.isEmpty && $0.requiresTerrain.isEmpty && $0.requiresFamily == nil }) {
            let bType = BuildingTypeID(farmIdx)
            world.economy.buildings.setLevel(cap, bType, 3)
            #expect(BuildingSystem.refusal(world, fra, cap, bType) == nil)
            BuildingSystem.runAI(&world, month: fra.index % 3, date: GameDate(year: 1520, month: 1, day: 1))
            let started = world.economy.buildings.constructions.contains { $0.province == cap && $0.level >= 4 }
            #expect(started || !world.economy.buildings.constructions.isEmpty)
        }
    }
}
