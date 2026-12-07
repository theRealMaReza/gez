import Foundation
import XCTest
@testable import GezCore

final class CustomNationTests: XCTestCase {

    /// Helper: builds a valid, within-budget custom nation taking 3 provinces from a given tag.
    private func makeDesign(
        in world: World,
        fromTag sourceTag: String,
        provinceCount: Int = 3,
        tag: String = "C01",
        name: String = "Morea Nova",
        adjective: String = "Morean",
        religion: Religion = .orthodox,
        cultureKey: String = "greek",
        government: GovernmentType = .monarchy,
        rank: GovernmentRank = .duchy,
        preset: CustomBudgetPreset = .standard,
        missionTreeID: String = ""
    ) throws -> CustomNationDesign {
        let src = try XCTUnwrap(world.countries.id(forTag: sourceTag), "Missing tag \(sourceTag)")
        let owned = world.provinces(ownedBy: src)
        XCTAssertGreaterThanOrEqual(owned.count, provinceCount)
        let picked = Array(owned.prefix(provinceCount)).map(\.index)
        let cap = picked[0]
        return CustomNationDesign(
            tag: tag,
            name: name,
            adjective: adjective,
            mapColor: RGB(180, 48, 72),
            flag: CustomFlagDesign(
                shape: .shield,
                pattern: .quarters,
                charge: .eagle,
                primaryColor: RGB(155, 28, 42),
                secondaryColor: RGB(32, 48, 92),
                chargeColor: RGB(217, 169, 59)
            ),
            religion: religion,
            cultureKey: cultureKey,
            courtLanguageKey: "",
            government: government,
            rank: rank,
            ruler: CustomCharacterDesign(
                name: "Konstantinos",
                dynasty: "Palaiologos",
                isFemale: false,
                age: 30,
                diplomacy: 7,
                martial: 8,
                stewardship: 6,
                intrigue: 5,
                learning: 6,
                traitKeys: [],
                geneSeed: 777
            ),
            heir: CustomCharacterDesign(
                name: "Demetrios",
                dynasty: "Palaiologos",
                isFemale: false,
                age: 10,
                diplomacy: 6,
                martial: 6,
                stewardship: 5,
                intrigue: 5,
                learning: 5,
                traitKeys: [],
                geneSeed: 888
            ),
            adminTech: 0,
            dipTech: 0,
            milTech: 0,
            missionTreeID: missionTreeID,
            provinceIndices: picked,
            capitalProvinceIndex: cap,
            budgetPreset: preset
        )
    }

    // MARK: - 1. Valid country build

    func testCustomNationBuildsValidCountry() throws {
        var world = Scenario1453.makeWorld()
        let baseCount = world.countries.count
        let regionalTree = try XCTUnwrap(
            world.missionRules.trees.first(where: { $0.regionalFilter != nil })?.id
        )
        let design = try makeDesign(
            in: world,
            fromTag: "TUR",
            provinceCount: 3,
            rank: .kingdom,
            missionTreeID: regionalTree
        )

        let created = try CustomNationBuilder.apply([design], to: &world)
        XCTAssertEqual(created.count, 1)
        let cid = created[0]

        XCTAssertEqual(world.countries.count, baseCount + 1)
        XCTAssertEqual(world.countries.tag[cid.index], "C01")
        XCTAssertEqual(world.countries.name[cid.index], "Morea Nova")
        XCTAssertEqual(world.countries.adjective[cid.index], "Morean")
        XCTAssertEqual(CultureSystem.governmentRank(world, cid), .kingdom)
        XCTAssertEqual(world.rulings.missionTree[cid.index], regionalTree)

        // Provinces moved, cores transferred, displaced owner lost cores.
        let tur = try XCTUnwrap(world.countries.id(forTag: "TUR"))
        for pIdx in design.provinceIndices {
            XCTAssertEqual(world.provinces.owner[pIdx], cid)
            XCTAssertTrue(world.provinces.cores[pIdx].contains(cid))
            XCTAssertFalse(world.provinces.cores[pIdx].contains(tur))
        }

        // Capital pops converted to custom culture & religion.
        let cap = ProvinceID(design.capitalProvinceIndex)
        XCTAssertEqual(world.countries.capital[cid.index], cap)
        XCTAssertEqual(world.provinces.religion[cap.index], .orthodox)
        XCTAssertEqual(world.cultures.key[world.provinces.majorityCulture[cap.index].index], "greek")

        // Ruler, heir, genes, and council exist.
        let rulerID = try XCTUnwrap(world.countries.ruler[cid.index])
        let heirID = try XCTUnwrap(world.countries.heir[cid.index])
        XCTAssertEqual(world.people.characters.name[rulerID.index], "Konstantinos")
        XCTAssertEqual(world.people.characters.name[heirID.index], "Demetrios")
        XCTAssertEqual(world.people.genes.count, world.people.characters.count)
        XCTAssertEqual(world.people.genes.expressedVector(rulerID).count, GeneIndex.count)
        XCTAssertEqual(world.people.genes.expressedVector(heirID).count, GeneIndex.count)
        XCTAssertEqual(world.countries.council[cid.index].compactMap { $0 }.count, CouncilSeat.allCases.count)

        // Starting army & treasury.
        XCTAssertGreaterThanOrEqual(world.countries.treasury[cid.index], 50.0)
        XCTAssertGreaterThanOrEqual(world.totalSoldiers(of: cid), 3000)
        XCTAssertTrue(world.customNationWithinBudget)
    }

    func testRepublicSkipsHeir() throws {
        var world = Scenario1453.makeWorld()
        let design = try makeDesign(in: world, fromTag: "VEN", provinceCount: 2, government: .republic)
        let cid = try CustomNationBuilder.apply([design], to: &world)[0]
        XCTAssertNotNil(world.countries.ruler[cid.index])
        XCTAssertNil(world.countries.heir[cid.index])
    }

    // MARK: - 2. Point budget, presets, province cap & sandbox switch

    func testBudgetCalculationAndSandboxSwitch() throws {
        let world = Scenario1453.makeWorld()
        var design = try makeDesign(in: world, fromTag: "FRA", provinceCount: 3, rank: .empire)
        design.ruler.diplomacy = 10 // +5 * 4 = 20
        design.ruler.martial = 10   // +5 * 4 = 20
        design.ruler.stewardship = 5
        design.ruler.intrigue = 5
        design.ruler.learning = 5
        design.heir?.diplomacy = 5
        design.heir?.martial = 5
        design.heir?.stewardship = 5
        design.heir?.intrigue = 5
        design.heir?.learning = 5

        let breakdown = CustomNationBudget.calculate(design, in: world)
        XCTAssertEqual(breakdown.rankCost, 60)
        XCTAssertEqual(breakdown.rulerSkillsCost, 40)
        XCTAssertEqual(breakdown.heirSkillsCost, 0)
        XCTAssertEqual(breakdown.techCost, 0)
        XCTAssertTrue(breakdown.isWithinSelectedBudget)
        XCTAssertTrue(breakdown.isAchievementEligible)

        // Pushing tech +5 levels above regional baseline adds 100 pts -> exceeds 200-pt standard cap.
        design.adminTech = breakdown.regionalBaselineTech.admin + 5
        let over = CustomNationBudget.calculate(design, in: world)
        XCTAssertEqual(over.techCost, 100)
        XCTAssertFalse(over.isWithinSelectedBudget)
        XCTAssertFalse(over.isAchievementEligible)
        XCTAssertTrue(CustomNationValidator.validate(design, in: world).contains(where: {
            if case .overBudget = $0 { return true }
            return false
        }))

        // Switching to Generous (400 pts) allows building, but marks not achievement-eligible.
        design.budgetPreset = .generous
        let generous = CustomNationBudget.calculate(design, in: world)
        XCTAssertTrue(generous.isWithinSelectedBudget)
        XCTAssertFalse(generous.isAchievementEligible)

        // Infinite (sandbox) removes both point cap and 25-province cap, and marks not achievement-eligible.
        var bigWorld = Scenario1453.makeWorld()
        let manyProvs = (0..<30).filter { bigWorld.provinces.owner[$0] != nil }
        var sandboxDesign = design
        sandboxDesign.provinceIndices = manyProvs
        sandboxDesign.capitalProvinceIndex = manyProvs[0]
        sandboxDesign.budgetPreset = .standard
        XCTAssertTrue(CustomNationValidator.validate(sandboxDesign, in: bigWorld).contains(where: {
            if case .tooManyProvinces = $0 { return true }
            return false
        }))
        sandboxDesign.budgetPreset = .infinite
        XCTAssertTrue(CustomNationValidator.validate(sandboxDesign, in: bigWorld).isEmpty)
        try CustomNationBuilder.apply([sandboxDesign], to: &bigWorld)
        XCTAssertFalse(bigWorld.customNationWithinBudget)
    }

    // MARK: - 3. Taking land from ruling-system members & wiping out a country

    func testTakingLandFromRulingSystemsAndWipingOutOwner() throws {
        var world = Scenario1453.makeWorld()

        // Pick an HRE minor (take ALL of its provinces so it is left with nothing!).
        let hreSystem = try XCTUnwrap(world.rulings.system("hre"))
        let hreMembers = hreSystem.members
        let smallHREMember = try XCTUnwrap(hreMembers.first { cid in
            cid != hreSystem.leader && !world.provinces(ownedBy: cid).isEmpty && world.provinces(ownedBy: cid).count <= 2
        })
        let smallTag = world.countries.tag[smallHREMember.index]
        let smallProvs = world.provinces(ownedBy: smallHREMember).map(\.index)

        var hreCustom = try makeDesign(
            in: world,
            fromTag: smallTag,
            provinceCount: smallProvs.count,
            tag: "C01",
            name: "Free Swabia",
            adjective: "Swabian",
            religion: .catholic,
            cultureKey: "swabian"
        )
        hreCustom.provinceIndices = smallProvs
        hreCustom.capitalProvinceIndex = smallProvs[0]

        // Also take land from a Shogunate shugo.
        let shogSystem = try XCTUnwrap(world.rulings.system("shogunate"))
        let shugo = try XCTUnwrap(shogSystem.members.first { cid in
            cid != shogSystem.leader && world.provinces(ownedBy: cid).count >= 2
        })
        let shugoCustom = try makeDesign(
            in: world,
            fromTag: world.countries.tag[shugo.index],
            provinceCount: 1,
            tag: "C02",
            name: "New Clan",
            adjective: "New",
            religion: .shinto,
            cultureKey: "japanese"
        )

        let ids = try CustomNationBuilder.apply([hreCustom, shugoCustom], to: &world)
        let hreCID = ids[0]
        let shogCID = ids[1]

        // Wiped-out HRE minor has no provinces, no capital, no armies, and left the HRE cleanly.
        XCTAssertTrue(world.provinces(ownedBy: smallHREMember).isEmpty)
        XCTAssertNil(world.countries.capital[smallHREMember.index])
        XCTAssertTrue(world.military.armies(of: smallHREMember).isEmpty)
        XCTAssertFalse(world.rulings.system("hre")?.isMember(smallHREMember) ?? true)

        // Both custom nations joined their respective ruling systems as ordinary members.
        XCTAssertTrue(world.rulings.system("hre")?.isMember(hreCID) ?? false)
        XCTAssertTrue(world.rulings.system("shogunate")?.isMember(shogCID) ?? false)

        // Simulation runs 30 days without any inconsistency or crash.
        let sim = Simulation(world: world, startDate: Scenario1453.startDate, seed: 1453)
        sim.advance(days: 30)
        XCTAssertEqual(sim.ticksRun, 30)
    }

    // MARK: - 4. Save & load (v12) and shareable design files

    func testSaveLoadRoundTripAndWithinBudgetMark() throws {
        var world = Scenario1453.makeWorld()
        var design = try makeDesign(in: world, fromTag: "CAS", provinceCount: 3, rank: .kingdom)
        design.budgetPreset = .standard
        let cid = try CustomNationBuilder.apply([design], to: &world)[0]

        let sim = Simulation(world: world, startDate: Scenario1453.startDate, seed: 2026)
        sim.advance(days: 15)
        let beforeChecksum = WorldChecksum(sim)

        let data = try SaveStorage.encodeArchive(sim, name: "custom_test", playerTag: "C01")
        let (restored, metadata) = try SaveStorage.decodeArchive(from: data)

        XCTAssertEqual(metadata.formatVersion, SaveSnapshot.currentFormatVersion)
        XCTAssertEqual(metadata.playerTag, "C01")
        XCTAssertTrue(metadata.customNationWithinBudget)
        XCTAssertEqual(restored.world.countries.count, sim.world.countries.count)
        XCTAssertEqual(restored.world.countries.tag[cid.index], "C01")
        XCTAssertEqual(restored.world.countries.adjective[cid.index], "Morean")
        XCTAssertEqual(restored.world.countries.rankOverride[cid.index], .kingdom)
        XCTAssertEqual(restored.world.customNations, [design])
        XCTAssertTrue(restored.world.customNationWithinBudget)
        XCTAssertEqual(WorldChecksum(restored), beforeChecksum)
    }

    func testReusableDesignFileStoreRoundTrip() throws {
        let world = Scenario1453.makeWorld()
        let design = try makeDesign(in: world, fromTag: "TUR", provinceCount: 2)
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("gez_custom_designs_\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let url = try CustomNationStore.save(design, in: tempDir)
        let listed = CustomNationStore.list(in: tempDir)
        XCTAssertEqual(listed.count, 1)
        XCTAssertEqual(listed[0].design, design)

        let loaded = try CustomNationStore.load(from: url)
        XCTAssertEqual(loaded, design)

        try CustomNationStore.delete(at: url)
        XCTAssertTrue(CustomNationStore.list(in: tempDir).isEmpty)
    }

    // MARK: - 5. Determinism & multiplayer lobby sync

    func testTwoGamesFromSameDesignAreIdentical() throws {
        let base = Scenario1453.makeWorld()
        let design = try makeDesign(in: base, fromTag: "TUR", provinceCount: 3)

        var w1 = Scenario1453.makeWorld()
        try CustomNationBuilder.apply([design], to: &w1)
        let s1 = Simulation(world: w1, startDate: Scenario1453.startDate, seed: 9999)

        var w2 = Scenario1453.makeWorld()
        try CustomNationBuilder.apply([design], to: &w2)
        let s2 = Simulation(world: w2, startDate: Scenario1453.startDate, seed: 9999)

        s1.advance(days: 35)
        s2.advance(days: 35)
        XCTAssertNil(WorldChecksum.describeFirstDifference(s1, s2))
        XCTAssertEqual(WorldChecksum(s1), WorldChecksum(s2))
    }

    func testMultiplayerLobbyWithCustomNationStartsInSync() throws {
        let base = Scenario1453.makeWorld()
        let design = try makeDesign(in: base, fromTag: "TUR", provinceCount: 3, tag: "C01")

        let host = MultiplayerSession(hostName: "Host", setup: GameSetup(seed: 4242, battleMode: .autoResolve))
        let peer = MultiplayerSession(joiningAs: "Guest")
        let net = LoopbackNetwork(host: host)
        net.connect(peer, as: "p1")
        net.settle()

        host.setCustomNations([design])
        host.setCountry(slot: 0, tag: "C01")
        peer.pickCountry("FRA")
        net.settle()

        XCTAssertEqual(peer.setup.customNations, [design])

        let hostSession = try host.startGame()
        net.settle()
        let peerSession = try XCTUnwrap(peer.session)

        XCTAssertEqual(hostSession.playerTag, "C01")
        XCTAssertEqual(peerSession.playerTag, "FRA")
        XCTAssertEqual(hostSession.world.countries.count, peerSession.world.countries.count)
        XCTAssertEqual(WorldChecksum(hostSession.simulation), WorldChecksum(peerSession.simulation))

        // Advance 35 days across a month boundary and verify lockstep stays in sync.
        hostSession.speed = .one
        for _ in 0..<35 {
            _ = host.frame(days: 1)
            net.settle()
            _ = peer.frame(days: 1)
            net.settle()
        }
        XCTAssertNil(host.desync)
        XCTAssertNil(peer.desync)
        XCTAssertNil(WorldChecksum.describeFirstDifference(hostSession.simulation, peerSession.simulation))
    }

    // MARK: - 6. Catalog, flag options & JSON round-trip (Part 2)

    func testCatalogCompletenessAndJSONRoundTrip() throws {
        let world = Scenario1453.makeWorld()
        let catalog = CustomNationCatalog.build(from: world)

        XCTAssertEqual(catalog.religions.count, Religion.allCases.count)
        XCTAssertEqual(catalog.cultures.count, world.cultures.count)
        XCTAssertFalse(catalog.cultureFamilies.isEmpty)
        XCTAssertEqual(catalog.languages.count, world.languages.count)
        XCTAssertEqual(catalog.governments.count, GovernmentType.allCases.count)
        XCTAssertEqual(catalog.ranks.count, GovernmentRank.allCases.count)
        XCTAssertEqual(catalog.flagShapes.count, CustomFlagShape.allCases.count)
        XCTAssertEqual(catalog.flagPatterns.count, CustomFlagPattern.allCases.count)
        XCTAssertEqual(catalog.flagCharges.count, CustomFlagCharge.allCases.count)
        XCTAssertEqual(catalog.budgetPresets.count, CustomBudgetPreset.allCases.count)
        XCTAssertGreaterThanOrEqual(catalog.missionTrees.count, 15)
        XCTAssertGreaterThanOrEqual(catalog.palette.count, 12)

        let design = try makeDesign(in: world, fromTag: "TUR", provinceCount: 2)
        let json = try design.toJSONString()
        let decoded = try CustomNationDesign.fromJSONString(json)
        XCTAssertEqual(decoded, design)
        XCTAssertTrue(design.flag.toJSONString().contains("eagle"))
    }

    // MARK: - 7. Ruler & heir looks: gene rolling, sliders & 3D portrait preview (Part 3)

    func testDeterministicGeneRollingAndSliders() throws {
        let world = Scenario1453.makeWorld()

        // Same culture family + same seed produces identical 36-gene diploid vectors.
        let rollA1 = CustomCharacterLooks.roll(cultureFamily: "greek", seed: 1453)
        let rollA2 = CustomCharacterLooks.roll(cultureFamily: "greek", seed: 1453)
        let rollB = CustomCharacterLooks.roll(cultureFamily: "greek", seed: rollA1.nextSeed)
        XCTAssertEqual(rollA1, rollA2)
        XCTAssertNotEqual(rollA1.expressed, rollB.expressed)
        XCTAssertEqual(rollA1.maternal.count, GeneIndex.count)
        XCTAssertEqual(rollA1.paternal.count, GeneIndex.count)
        XCTAssertEqual(rollA1.expressed.count, GeneIndex.count)
        XCTAssertEqual(rollA1.sliders.count, CustomLooksSlider.allCases.count)

        // Applying Face / Colouring / Body sliders updates expressed genes cleanly.
        let updated = CustomCharacterLooks.applyingSliders(
            [
                CustomLooksSlider.noseBridge.rawValue: 220,
                CustomLooksSlider.skinMelanin.rawValue: 90,
                CustomLooksSlider.height.rawValue: 205
            ],
            toMaternal: rollA1.maternal,
            paternal: rollA1.paternal
        )
        XCTAssertEqual(updated.expressed[GeneIndex.noseBridge.rawValue], 220)
        XCTAssertEqual(updated.expressed[GeneIndex.skinMelanin.rawValue], 90)
        XCTAssertEqual(updated.expressed[GeneIndex.height.rawValue], 205)

        // Portrait preview payload matches Portrait3D.gd requirements.
        let ruler = CustomCharacterDesign(
            name: "Ioannes",
            dynasty: "Angelos",
            age: 34,
            maternalGenes: updated.maternal,
            paternalGenes: updated.paternal,
            geneSeed: 555
        )
        let payload = CustomCharacterLooks.portraitPreviewPayload(
            character: ruler,
            cultureKey: "greek",
            religion: .orthodox,
            rank: .empire,
            isHeir: false,
            in: world
        )
        XCTAssertEqual((payload["genes"] as? [Int])?.count, GeneIndex.count)
        XCTAssertEqual(payload["portraitRank"] as? String, "emperor")
        XCTAssertEqual(payload["religionFamily"] as? String, Religion.orthodox.family.rawValue)
    }
}
