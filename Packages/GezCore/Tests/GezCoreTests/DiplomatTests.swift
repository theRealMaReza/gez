import Testing
import Foundation
@testable import GezCore

@Suite("Diplomats and Fabricated Claims (Phase 20.9)")
struct DiplomatTests {

    /// Builds a small deterministic world with 4 countries:
    /// - A (index 0): owns p0 (coastal, sea0, loc 40,20)
    /// - B (index 1): owns p1 (land neighbor of p0, dev 3, loc 41,21) and p2 (rich inland, dev 8, loc 42,22, neighbors p1 only)
    /// - C (index 2): owns p3 (coastal on sea1 adjacent to sea0, loc 45,30) and p4 (inland, loc 55,40, no border)
    /// - S (index 3): vassal of A, owns p5 (borders p2, loc 42,21)
    private func makeTestWorld() -> (World, CountryID, CountryID, CountryID, CountryID, [ProvinceID]) {
        var w = World()
        let region = w.regions.count
        w.regions.append("Test Region")
        let st = w.states.add(name: "Test State", region: RegionID(region))

        let a = w.countries.add(tag: "AAA", name: "Alpha", color: RGB(200, 50, 50), government: .monarchy, religion: .catholic, treasury: 100)
        let b = w.countries.add(tag: "BBB", name: "Beta", color: RGB(50, 50, 200), government: .monarchy, religion: .catholic, treasury: 100)
        let c = w.countries.add(tag: "CCC", name: "Gamma", color: RGB(50, 200, 50), government: .monarchy, religion: .catholic, treasury: 100)
        let s = w.countries.add(tag: "SSS", name: "Subjectia", color: RGB(180, 120, 50), government: .monarchy, religion: .catholic, treasury: 100)
        w.countries.overlord[s.index] = a
        w.countries.subjectType[s.index] = .vassal

        let p0 = w.addProvince(name: "AlphaCap", location: GeoPoint(latitude: 40, longitude: 20), state: st, terrain: .plains, isCoastal: true, owner: a, development: 4, population: 50_000, baseTax: 4, production: 4, religion: .catholic, fortLevel: 1)
        let p1 = w.addProvince(name: "BetaBorder", location: GeoPoint(latitude: 41, longitude: 21), state: st, terrain: .plains, isCoastal: false, owner: b, development: 3, population: 40_000, baseTax: 3, production: 3, religion: .catholic, fortLevel: 0)
        let p2 = w.addProvince(name: "BetaRich", location: GeoPoint(latitude: 42, longitude: 22), state: st, terrain: .plains, isCoastal: false, owner: b, development: 8, population: 120_000, baseTax: 8, production: 8, religion: .catholic, fortLevel: 1)
        let p3 = w.addProvince(name: "GammaPort", location: GeoPoint(latitude: 45, longitude: 30), state: st, terrain: .plains, isCoastal: true, owner: c, development: 4, population: 50_000, baseTax: 4, production: 4, religion: .catholic, fortLevel: 0)
        let p4 = w.addProvince(name: "GammaFar", location: GeoPoint(latitude: 55, longitude: 40), state: st, terrain: .plains, isCoastal: false, owner: c, development: 3, population: 30_000, baseTax: 3, production: 3, religion: .catholic, fortLevel: 0)
        let p5 = w.addProvince(name: "SubjectBorder", location: GeoPoint(latitude: 42, longitude: 21), state: st, terrain: .plains, isCoastal: false, owner: s, development: 2, population: 20_000, baseTax: 2, production: 2, religion: .catholic, fortLevel: 0)

        w.countries.capital[a.index] = p0
        w.countries.capital[b.index] = p1
        w.countries.capital[c.index] = p3
        w.countries.capital[s.index] = p5

        w.provinces.connect(p0, p1)
        w.provinces.connect(p1, p2)
        w.provinces.connect(p5, p2)

        // Two adjacent sea zones: sea0 touches p0, sea1 touches p3
        let sea0 = w.seaZones.add(name: "SeaZero")
        let sea1 = w.seaZones.add(name: "SeaOne")
        w.seaZones.neighbors[sea0.index].append(sea1)
        w.seaZones.neighbors[sea1.index].append(sea0)
        w.seaZones.coast[sea0.index].append(p0)
        w.seaZones.coast[sea1.index].append(p3)
        w.provinceSeas = Array(repeating: [], count: w.provinces.count)
        w.provinceSeas[p0.index] = [sea0]
        w.provinceSeas[p3.index] = [sea1]

        w.diplomacy.resize(countries: w.countries.count)
        return (w, a, b, c, s, [p0, p1, p2, p3, p4, p5])
    }

    @Test("Diplomat capacity: base 2, +1 with high-diplomacy chancellor")
    func testDiplomatCapacity() {
        var (w, a, _, _, _, _) = makeTestWorld()
        #expect(w.diplomacy.diplomatCapacity(for: a, in: w) == 2)
        #expect(w.diplomacy.availableDiplomats(for: a, in: w) == 2)

        let lowChan = w.people.characters.add(
            key: "low_dip",
            name: "Low Dip",
            dynasty: nil,
            female: false,
            birth: GameDate(year: 1420, month: 1, day: 1),
            culture: CultureID(0),
            religion: .catholic,
            traits: [],
            skills: [8, 5, 5, 5, 5],
            court: a,
            invented: true
        )
        w.countries.council[a.index][CouncilSeat.chancellor.rawValue] = lowChan
        #expect(w.diplomacy.diplomatCapacity(for: a, in: w) == 2)

        let highChan = w.people.characters.add(
            key: "high_dip",
            name: "High Dip",
            dynasty: nil,
            female: false,
            birth: GameDate(year: 1420, month: 1, day: 1),
            culture: CultureID(0),
            religion: .catholic,
            traits: [],
            skills: [14, 5, 5, 5, 5],
            court: a,
            invented: true
        )
        w.countries.council[a.index][CouncilSeat.chancellor.rawValue] = highChan
        #expect(w.diplomacy.diplomatCapacity(for: a, in: w) == 3)
        #expect(w.diplomacy.availableDiplomats(for: a, in: w) == 3)
    }

    @Test("Travel time and fabricate work time scale with distance and development")
    func testTravelAndWorkTimes() {
        let (w, a, _, _, _, provs) = makeTestWorld()
        let p1 = provs[1] // near, dev 3
        let p2 = provs[2] // near, dev 8
        let p3 = provs[3] // distant coastal, dev 4

        let tNear = DiplomatRules.travelDays(from: a, to: p1, in: w)
        let tFar = DiplomatRules.travelDays(from: a, to: p3, in: w)
        #expect(tNear >= DiplomatRules.minTravelDays)
        #expect(tFar > tNear)
        #expect(tFar <= DiplomatRules.maxTravelDays)

        let wNormal = DiplomatRules.fabricateWorkDays(from: a, on: p1, in: w)
        let wRich = DiplomatRules.fabricateWorkDays(from: a, on: p2, in: w)
        let wDistant = DiplomatRules.fabricateWorkDays(from: a, on: p3, in: w)
        #expect(wNormal == 365)
        #expect(wRich > wNormal)
        #expect(wDistant > wNormal)
    }

    @Test("Reachability and restriction rules: border, subject border, sea reach, no own/subject/ally")
    func testEligibilityRules() {
        var (w, a, b, _, _, provs) = makeTestWorld()
        let (p0, p1, p2, p3, p4, p5) = (provs[0], provs[1], provs[2], provs[3], provs[4], provs[5])

        // Own province: invalid
        #expect(!DiplomatRules.validateFabricateClaim(by: a, on: p0, in: w).isValid)
        // Subject's province: invalid
        #expect(!DiplomatRules.validateFabricateClaim(by: a, on: p5, in: w).isValid)
        // Direct border province: valid
        #expect(DiplomatRules.validateFabricateClaim(by: a, on: p1, in: w).isValid)
        // Province bordering sender's subject: valid
        #expect(DiplomatRules.validateFabricateClaim(by: a, on: p2, in: w).isValid)
        // Coastal province in adjacent sea zone: valid
        #expect(DiplomatRules.validateFabricateClaim(by: a, on: p3, in: w).isValid)
        // Unreachable inland province: invalid
        #expect(!DiplomatRules.validateFabricateClaim(by: a, on: p4, in: w).isValid)

        // Ally's province: invalid
        w.diplomacy.addTreaty(Treaty(first: a, second: b, type: .alliance))
        #expect(!DiplomatRules.validateFabricateClaim(by: a, on: p1, in: w).isValid)
        #expect(!DiplomatRules.validateFabricateClaim(by: a, on: p2, in: w).isValid)
    }

    @Test("Fabricate claim full lifecycle grants Claim CB and expires after 25 years; permanent claims stay")
    func testFabricateClaimAndExpiry() {
        var (w, a, b, _, _, provs) = makeTestWorld()
        let p1 = provs[1]
        let p2 = provs[2]
        let start = GameDate(year: 1453, month: 6, day: 1)

        // Add a permanent claim on p2 to verify it never expires.
        w.provinces.claims[p2.index].insert(a)
        #expect(w.provinces.isPermanentClaim(a, on: p2))

        // Initially no Claim CB on p1 (only p2).
        let initialCBs = w.diplomacy.availableCasusBelli(attacker: a, defender: b, in: w)
        #expect(!initialCBs.contains { $0.type == .claim && $0.targetProvince == p1 })

        guard let mission = DiplomacySystem.sendDiplomatFabricateClaim(&w, from: a, on: p1, date: start) else {
            Issue.record("Expected fabricate claim mission to start")
            return
        }
        #expect(w.diplomacy.availableDiplomats(for: a, in: w) == 1)
        #expect(mission.phase == .travelingOut)

        // Advance day-by-day (daily only, no discovery rolls) through travel + work + return.
        var cur = start
        for _ in 0..<mission.travelDays {
            cur.advanceOneDay()
            DiplomacySystem.runDaily(&w, date: cur)
        }
        #expect(w.diplomacy.fabricateClaimMission(by: a, on: p1)?.phase == .working)

        for _ in 0..<mission.workDaysRequired {
            cur.advanceOneDay()
            DiplomacySystem.runDaily(&w, date: cur)
        }
        // Claim is now granted and diplomat is returning.
        #expect(w.provinces.hasClaim(a, on: p1))
        #expect(!w.provinces.isPermanentClaim(a, on: p1))
        #expect(w.provinces.claimYearsRemaining(for: a, on: p1, on: cur) == 25)
        #expect(w.diplomacy.fabricateClaimMission(by: a, on: p1)?.phase == .returning)

        // Claim CB on p1 is now available.
        let afterCBs = w.diplomacy.availableCasusBelli(attacker: a, defender: b, in: w)
        #expect(afterCBs.contains { $0.type == .claim && $0.targetProvince == p1 })

        // Finish return travel -> diplomat free again.
        for _ in 0..<mission.travelDays {
            cur.advanceOneDay()
            DiplomacySystem.runDaily(&w, date: cur)
        }
        #expect(w.diplomacy.availableDiplomats(for: a, in: w) == 2)

        // Just before 25 years: claim still active (1 year left).
        let almostExpired = cur.adding(days: 25 * 365 - mission.travelDays - 1)
        DiplomacySystem.expireFabricatedClaims(&w, date: almostExpired)
        #expect(w.provinces.hasClaim(a, on: p1))
        #expect(w.provinces.claimYearsRemaining(for: a, on: p1, on: almostExpired) == 1)

        // At 25 years: fabricated claim expires, permanent claim remains.
        let expiredDate = almostExpired.adding(days: 1)
        DiplomacySystem.expireFabricatedClaims(&w, date: expiredDate)
        #expect(!w.provinces.hasClaim(a, on: p1))
        #expect(w.provinces.hasClaim(a, on: p2))
        #expect(w.provinces.isPermanentClaim(a, on: p2))
    }

    @Test("Being caught fabricating claim drops opinion, loses prestige, returns diplomat, no claim")
    func testCaughtFabricatingClaim() {
        let start = GameDate(year: 1453, month: 6, day: 1)
        var caughtObserved = false

        // Try deterministic seeds until a monthly discovery triggers (1.5%/month -> fast across seeds).
        for seed: UInt64 in 1...400 {
            var (w, a, b, _, _, provs) = makeTestWorld()
            let p1 = provs[1]
            w.countries.prestige[a.index] = 10.0
            let initialOpinion = w.diplomacy.opinion(of: a, by: b)

            guard let m = DiplomacySystem.sendDiplomatFabricateClaim(&w, from: a, on: p1, date: start) else {
                Issue.record("Failed to start mission")
                return
            }
            // Move mission to working phase.
            var cur = start.adding(days: m.travelDays)
            DiplomacySystem.updateDiplomatsDaily(&w, date: cur)
            #expect(w.diplomacy.fabricateClaimMission(by: a, on: p1)?.phase == .working)

            var rng = GameRandom(seed: seed)
            cur = GameDate(year: 1453, month: 7, day: 1)
            DiplomacySystem.updateDiplomatsMonthly(&w, date: cur, random: &rng)

            if w.diplomacy.fabricateClaimMission(by: a, on: p1)?.phase == .returning {
                caughtObserved = true
                #expect(!w.provinces.hasClaim(a, on: p1))
                #expect(w.diplomacy.opinion(of: a, by: b) == initialOpinion + DiplomatRules.caughtOpinionPenalty)
                #expect(w.countries.prestige[a.index] == 10.0 - DiplomatRules.caughtPrestigePenalty)
                break
            }
        }
        #expect(caughtObserved, "Expected at least one deterministic seed to trigger discovery")
    }

    @Test("Improve relations ties up a diplomat, raises opinion monthly, and can be recalled")
    func testImproveRelationsAndRecall() {
        var (w, a, b, _, _, _) = makeTestWorld()
        let start = GameDate(year: 1453, month: 6, day: 1)
        w.diplomacy.setOpinion(of: a, by: b, value: 0)

        guard let m = DiplomacySystem.sendDiplomatImproveRelations(&w, from: a, with: b, date: start) else {
            Issue.record("Expected improve relations mission to start")
            return
        }
        #expect(w.diplomacy.availableDiplomats(for: a, in: w) == 1)

        // Travel to target.
        var cur = start
        for _ in 0..<m.travelDays {
            cur.advanceOneDay()
            DiplomacySystem.runDaily(&w, date: cur)
        }
        #expect(w.diplomacy.improveRelationsMission(by: a, with: b)?.phase == .working)

        // Run 3 monthly ticks -> opinion rises each month.
        var rng = GameRandom(seed: 42)
        for month in 7...9 {
            DiplomacySystem.updateDiplomatsMonthly(&w, date: GameDate(year: 1453, month: month, day: 1), random: &rng)
        }
        #expect(w.diplomacy.opinion(of: a, by: b) >= 6)

        // Recall diplomat -> returns home and frees slot.
        let recallDate = GameDate(year: 1453, month: 9, day: 2)
        #expect(DiplomacySystem.recallDiplomat(&w, sender: a, missionID: m.id, date: recallDate))
        #expect(w.diplomacy.improveRelationsMission(by: a, with: b)?.phase == .returning)

        var rCur = recallDate
        for _ in 0..<m.travelDays {
            rCur.advanceOneDay()
            DiplomacySystem.runDaily(&w, date: rCur)
        }
        #expect(w.diplomacy.availableDiplomats(for: a, in: w) == 2)
    }

    @Test("Deterministic with GameRandom: identical seeds produce identical outcomes")
    func testDeterminism() {
        func runOnce() -> (Int, Double, Bool, [DiplomatMission]) {
            var (w, a, b, _, _, provs) = makeTestWorld()
            let p1 = provs[1]
            let start = GameDate(year: 1453, month: 6, day: 1)
            _ = DiplomacySystem.sendDiplomatFabricateClaim(&w, from: a, on: p1, date: start)
            var rng = GameRandom(seed: 777)
            var cur = start
            for _ in 0..<420 {
                cur.advanceOneDay()
                DiplomacySystem.runDaily(&w, date: cur)
                if cur.isFirstOfMonth {
                    DiplomacySystem.runMonthly(&w, date: cur, random: &rng)
                }
            }
            return (
                w.diplomacy.opinion(of: a, by: b),
                w.countries.prestige[a.index],
                w.provinces.hasClaim(a, on: p1),
                w.diplomacy.diplomatMissions
            )
        }

        let r1 = runOnce()
        let r2 = runOnce()
        #expect(r1.0 == r2.0)
        #expect(r1.1 == r2.1)
        #expect(r1.2 == r2.2)
        #expect(r1.3 == r2.3)
    }

    @Test("Historical AI fabricates claims towards its historical conquer goals without spamming")
    func testHistoricalAIFabricatesGoalClaim() {
        var (w, a, b, _, _, provs) = makeTestWorld()
        let p1 = provs[1]
        let date = GameDate(year: 1453, month: 6, day: 1)

        w.ai.setting = .historical
        w.ai.resize(countries: w.countries.count)
        w.ai.usingFreeFallback[a.index] = false

        let goal = AIGoalDef(
            id: "alpha_take_beta",
            country: a,
            type: .conquerProvince,
            target: "BetaBorder",
            targetProvince: p1,
            earliestDate: GameDate(year: 1453, month: 1, day: 1),
            giveUpDate: GameDate(year: 1470, month: 1, day: 1),
            priority: 10
        )
        w.aiRules.setGoals([goal], countryCount: w.countries.count)

        let owned = w.countries.ids.map { w.provinces(ownedBy: $0) }
        let dev = w.countries.ids.map { w.totalDevelopment(of: $0) }
        let soldiers = Array(repeating: 4000, count: w.countries.count)

        DiplomacyAISystem.manageDiplomatsAI(
            &w,
            country: a,
            ownedProvinces: owned,
            landNeighbors: [b],
            devByCountry: dev,
            soldiersByCountry: soldiers,
            fabricatedClaimCount: 0,
            date: date
        )

        #expect(w.diplomacy.isFabricatingClaim(by: a, on: p1))
        let goalFabCount = w.diplomacy.activeMissions(for: a).filter {
            if case .fabricateClaim = $0.task { return true }
            return false
        }.count
        #expect(goalFabCount == 1)

        // With no active conquer goal, Historical AI does not randomly spam claims.
        var (w2, a2, b2, _, _, _) = makeTestWorld()
        w2.ai.setting = .historical
        w2.ai.resize(countries: w2.countries.count)
        w2.ai.usingFreeFallback[a2.index] = false
        w2.aiRules.setGoals([], countryCount: w2.countries.count)
        let owned2 = w2.countries.ids.map { w2.provinces(ownedBy: $0) }
        let dev2 = w2.countries.ids.map { w2.totalDevelopment(of: $0) }
        DiplomacyAISystem.manageDiplomatsAI(
            &w2,
            country: a2,
            ownedProvinces: owned2,
            landNeighbors: [b2],
            devByCountry: dev2,
            soldiersByCountry: soldiers,
            fabricatedClaimCount: 0,
            date: date
        )
        let fabCount = w2.diplomacy.activeMissions(for: a2).filter {
            if case .fabricateClaim = $0.task { return true }
            return false
        }.count
        #expect(fabCount == 0)
    }

    @Test("Free AI fabricates claims on eligible neighbors, respects cap, and improves relations with allies")
    func testFreeAIDiplomatsAndCap() {
        var (w, a, b, c, s, provs) = makeTestWorld()
        let p1 = provs[1]
        let date = GameDate(year: 1453, month: 6, day: 1)

        w.ai.setting = .free
        w.ai.resize(countries: w.countries.count)
        w.diplomacy.setOpinion(of: a, by: s, value: 80) // Subject is already loyal
        w.diplomacy.addTreaty(Treaty(first: a, second: c, type: .alliance))
        w.diplomacy.setOpinion(of: a, by: c, value: 20)

        let owned = w.countries.ids.map { w.provinces(ownedBy: $0) }
        let dev = [15, 8, 8, 2]
        let soldiers = [6000, 4000, 4000, 1000]

        DiplomacyAISystem.manageDiplomatsAI(
            &w,
            country: a,
            ownedProvinces: owned,
            landNeighbors: [b],
            devByCountry: dev,
            soldiersByCountry: soldiers,
            fabricatedClaimCount: 0,
            date: date
        )

        // Should fabricate on p1 (Beta's border) and improve relations with ally Gamma.
        #expect(w.diplomacy.isFabricatingClaim(by: a, on: p1))
        #expect(w.diplomacy.isImprovingRelations(by: a, with: c))

        // Anti-spam cap: if already holding 3 fabricated claims, Free AI does not start another.
        var (wCap, aCap, bCap, _, _, _) = makeTestWorld()
        wCap.ai.setting = .free
        wCap.ai.resize(countries: wCap.countries.count)
        let ownedCap = wCap.countries.ids.map { wCap.provinces(ownedBy: $0) }
        DiplomacyAISystem.manageDiplomatsAI(
            &wCap,
            country: aCap,
            ownedProvinces: ownedCap,
            landNeighbors: [bCap],
            devByCountry: dev,
            soldiersByCountry: soldiers,
            fabricatedClaimCount: 3,
            date: date
        )
        let capFabCount = wCap.diplomacy.activeMissions(for: aCap).filter {
            if case .fabricateClaim = $0.task { return true }
            return false
        }.count
        #expect(capFabCount == 0)
    }

    @Test("Save/load round-trip preserves active diplomats, fabricated claim expiries, and permanent claims; refuses older save version")
    func testSaveLoadRoundTrip() throws {
        let sim = Simulation(world: Scenario1453.makeWorld(), startDate: Scenario1453.startDate, seed: 1453)
        let tur = try #require(sim.world.countries.id(forTag: "TUR"))

        // Find a valid foreign province bordering TUR to fabricate on, and another country to improve relations with.
        let fabProv = try #require(sim.world.provinces.ids.first {
            DiplomatRules.validateFabricateClaim(by: tur, on: $0, in: sim.world).isValid
        })
        let targetCountry = try #require(sim.world.countries.ids.first {
            $0 != tur && DiplomatRules.validateImproveRelations(by: tur, with: $0, in: sim.world).isValid
        })

        #expect(DiplomacySystem.sendDiplomatFabricateClaim(&sim.world, from: tur, on: fabProv, date: sim.date) != nil)
        #expect(DiplomacySystem.sendDiplomatImproveRelations(&sim.world, from: tur, with: targetCountry, date: sim.date) != nil)
        sim.advance(days: 15)

        // Also add a fabricated claim directly on another province and check a 1453 permanent claim.
        let tempClaimProv = try #require(sim.world.provinces.ids.first {
            $0 != fabProv
                && sim.world.provinces.owner[$0.index] != tur
                && !sim.world.provinces.hasClaim(tur, on: $0)
        })
        let expectedExpiry = sim.date.adding(days: 25 * 365)
        sim.world.provinces.addFabricatedClaim(by: tur, on: tempClaimProv, expires: expectedExpiry)

        let permClaimProv = sim.world.provinces.ids.first {
            sim.world.provinces.isPermanentClaim(tur, on: $0)
        }

        let savedMissions = sim.world.diplomacy.diplomatMissions
        let savedNextID = sim.world.diplomacy.nextDiplomatMissionID
        #expect(!savedMissions.isEmpty)

        // Encode and decode via SaveStorage
        let data = try SaveStorage.encodeArchive(sim, name: "DiplomatsTest", playerTag: "TUR")
        let (restored, _) = try SaveStorage.decodeArchive(from: data)

        #expect(restored.world.diplomacy.diplomatMissions == savedMissions)
        #expect(restored.world.diplomacy.nextDiplomatMissionID == savedNextID)
        #expect(restored.world.provinces.hasClaim(tur, on: tempClaimProv))
        #expect(restored.world.provinces.claimExpiryDate(for: tur, on: tempClaimProv) == expectedExpiry)
        if let perm = permClaimProv {
            #expect(restored.world.provinces.isPermanentClaim(tur, on: perm))
        }

        // Older format version (v1) must be refused
        var oldSnap = SaveSnapshot(capturing: sim)
        oldSnap.formatVersion = 1
        let oldArchive = SaveArchive(
            metadata: SaveMetadata(
                formatVersion: 1,
                name: "OldSave",
                gameDate: sim.date,
                playerTag: "TUR",
                playerName: "Ottoman Empire"
            ),
            snapshot: oldSnap
        )
        let oldData = try JSONEncoder().encode(oldArchive)
        do {
            _ = try SaveStorage.decodeArchive(from: oldData)
            Issue.record("Expected unsupportedFormatVersion(1)")
        } catch let error as SaveGameError {
            #expect(error == .unsupportedFormatVersion(1))
        }
    }
}
