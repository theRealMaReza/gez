import XCTest
@testable import GezCore

final class ConsoleTests: XCTestCase {

    // MARK: - Helpers

    private func makeSession(tag: String = "TUR", seed: UInt64 = 1453, ironman: Bool = false) throws -> GameSession {
        try GameSession(tag: tag, seed: seed, ironman: ironman)
    }

    // MARK: - Resource Commands

    func testResourceCommands() throws {
        let s = try makeSession(tag: "TUR")
        let tur = try XCTUnwrap(s.playerCountry)

        // cash & money alias
        let cashBefore = s.world.countries.treasury[tur.index]
        let r1 = s.executeConsoleCommand("cash 500")
        XCTAssertTrue(r1.succeeded, r1.output)
        XCTAssertEqual(s.world.countries.treasury[tur.index], cashBefore + 500, accuracy: 0.01)

        let r1b = s.executeConsoleCommand("money -200 TUR")
        XCTAssertTrue(r1b.succeeded, r1b.output)
        XCTAssertEqual(s.world.countries.treasury[tur.index], cashBefore + 300, accuracy: 0.01)
        XCTAssertFalse(s.executeConsoleCommand("cash notanumber").succeeded)

        // manpower
        let mpBefore = s.world.military.manpower[tur.index]
        let r2 = s.executeConsoleCommand("manpower 5000")
        XCTAssertTrue(r2.succeeded, r2.output)
        XCTAssertGreaterThan(s.world.military.manpower[tur.index], mpBefore)
        XCTAssertFalse(s.executeConsoleCommand("manpower abc").succeeded)

        // prestige
        let pBefore = s.world.countries.prestige[tur.index]
        let r3 = s.executeConsoleCommand("prestige 25")
        XCTAssertTrue(r3.succeeded, r3.output)
        XCTAssertEqual(s.world.countries.prestige[tur.index], min(100, pBefore + 25), accuracy: 0.01)
        XCTAssertFalse(s.executeConsoleCommand("prestige").succeeded)

        // stability
        let stabBefore = s.world.government.stability[tur.index]
        let r4 = s.executeConsoleCommand("stability 2")
        XCTAssertTrue(r4.succeeded, r4.output)
        XCTAssertEqual(s.world.government.stability[tur.index], min(3, stabBefore + 2))
        XCTAssertFalse(s.executeConsoleCommand("stability 1.5").succeeded)

        // legitimacy (crown power)
        let cpBefore = s.world.government.crownPower[tur.index]
        let r5 = s.executeConsoleCommand("legitimacy 15")
        XCTAssertTrue(r5.succeeded, r5.output)
        XCTAssertEqual(s.world.government.crownPower[tur.index], min(1.0, cpBefore + 0.15), accuracy: 0.001)
        XCTAssertFalse(s.executeConsoleCommand("legitimacy nope").succeeded)

        // tech (single track + all tracks)
        let admBefore = s.world.tech.level(tur, .administrative)
        let dipBefore = s.world.tech.level(tur, .diplomatic)
        let milBefore = s.world.tech.level(tur, .military)
        let r6 = s.executeConsoleCommand("tech 2 adm")
        XCTAssertTrue(r6.succeeded, r6.output)
        XCTAssertEqual(s.world.tech.level(tur, .administrative), min(TechRules.maxLevel, admBefore + 2))
        XCTAssertEqual(s.world.tech.level(tur, .diplomatic), dipBefore)

        let r6b = s.executeConsoleCommand("tech 1 all")
        XCTAssertTrue(r6b.succeeded, r6b.output)
        XCTAssertEqual(s.world.tech.level(tur, .diplomatic), min(TechRules.maxLevel, dipBefore + 1))
        XCTAssertEqual(s.world.tech.level(tur, .military), min(TechRules.maxLevel, milBefore + 1))
        XCTAssertFalse(s.executeConsoleCommand("tech 1 invalidtrack").succeeded)
    }

    // MARK: - Map & Country Commands

    func testMapAndCountryCommands() throws {
        let s = try makeSession(tag: "TUR")
        let tur = try XCTUnwrap(s.playerCountry)
        let byz = try XCTUnwrap(s.world.countries.id(forTag: "BYZ"))
        let ven = try XCTUnwrap(s.world.countries.id(forTag: "VEN"))

        // give_province / own & take_province
        let byzProvs = s.world.provinces(ownedBy: byz)
        XCTAssertFalse(byzProvs.isEmpty)
        let targetProv = byzProvs[0]

        let rGive = s.executeConsoleCommand("give_province \(targetProv.index) VEN")
        XCTAssertTrue(rGive.succeeded, rGive.output)
        XCTAssertEqual(s.world.provinces.owner[targetProv.index], ven)

        let rTake = s.executeConsoleCommand("take_province \(targetProv.index)")
        XCTAssertTrue(rTake.succeeded, rTake.output)
        XCTAssertEqual(s.world.provinces.owner[targetProv.index], tur)
        XCTAssertFalse(s.executeConsoleCommand("give_province nonexistent_province_xyz").succeeded)

        // annex
        let rAnnexSelf = s.executeConsoleCommand("annex TUR")
        XCTAssertFalse(rAnnexSelf.succeeded)

        // Pick a small country to annex and then release from its cores.
        let rAnnex = s.executeConsoleCommand("annex BYZ")
        if !s.world.provinces(ownedBy: byz).isEmpty {
            XCTAssertTrue(rAnnex.succeeded, rAnnex.output)
        }
        XCTAssertTrue(s.world.provinces(ownedBy: byz).isEmpty)

        // release (BYZ has cores on its former provinces)
        s.simulation.world.provinces.cores[targetProv.index].insert(byz)
        let rRelease = s.executeConsoleCommand("release BYZ")
        XCTAssertTrue(rRelease.succeeded, rRelease.output)
        XCTAssertFalse(s.world.provinces(ownedBy: byz).isEmpty)
        XCTAssertNotNil(s.world.countries.ruler[byz.index])
        XCTAssertFalse(s.executeConsoleCommand("release ZZZ").succeeded)

        // tag / play
        let rTag = s.executeConsoleCommand("tag VEN")
        XCTAssertTrue(rTag.succeeded, rTag.output)
        XCTAssertEqual(s.playerCountry, ven)
        XCTAssertEqual(s.world.humanCountries, [ven])

        let rPlay = s.executeConsoleCommand("play TUR")
        XCTAssertTrue(rPlay.succeeded, rPlay.output)
        XCTAssertEqual(s.playerCountry, tur)
        XCTAssertFalse(s.executeConsoleCommand("tag ZZZ").succeeded)
    }

    // MARK: - Character, Event, Mission & War Commands

    func testCharactersEventsMissionsAndWars() throws {
        let s = try makeSession(tag: "TUR")
        let tur = try XCTUnwrap(s.playerCountry)
        let ven = try XCTUnwrap(s.world.countries.id(forTag: "VEN"))

        // kill_ruler
        let origRuler = try XCTUnwrap(s.world.countries.ruler[tur.index])
        let rKill = s.executeConsoleCommand("kill_ruler TUR")
        XCTAssertTrue(rKill.succeeded, rKill.output)
        XCTAssertFalse(s.world.people.characters.isAlive(origRuler))
        XCTAssertFalse(s.executeConsoleCommand("kill_ruler nonexistent_person_xyz").succeeded)

        // make_ruler with custom stats
        let rMake = s.executeConsoleCommand("make_ruler TUR 18 17 16 15 14")
        XCTAssertTrue(rMake.succeeded, rMake.output)
        let newRuler = try XCTUnwrap(s.world.countries.ruler[tur.index])
        XCTAssertNotEqual(newRuler, origRuler)
        XCTAssertEqual(s.world.people.characters.skills[newRuler.index], [18, 17, 16, 15, 14])
        XCTAssertFalse(s.executeConsoleCommand("make_ruler badtag 1 2").succeeded)

        // event
        let firstEvent = try XCTUnwrap(s.world.eventRules.events.first)
        let firedBefore = s.world.events.firedTotal
        let rEvent = s.executeConsoleCommand("event \(firstEvent.id)")
        XCTAssertTrue(rEvent.succeeded, rEvent.output)
        XCTAssertEqual(s.world.events.firedTotal, firedBefore + 1)
        XCTAssertFalse(s.executeConsoleCommand("event nonexistent_event_999").succeeded)

        // mission
        let tree = try XCTUnwrap(MissionSystem.activeTree(for: tur, in: s.world))
        let firstMission = try XCTUnwrap(tree.missions.first)
        let rMission = s.executeConsoleCommand("mission \(firstMission.key)")
        XCTAssertTrue(rMission.succeeded, rMission.output)
        XCTAssertNotNil(s.world.missions.completed[tur.index][firstMission.key])
        // Repeating the same already-completed mission gives a clear error
        XCTAssertFalse(s.executeConsoleCommand("mission \(firstMission.key)").succeeded)
        XCTAssertFalse(s.executeConsoleCommand("mission bogus_mission_key").succeeded)

        // war & peace
        XCTAssertFalse(s.executeConsoleCommand("war TUR TUR").succeeded)
        let rWar = s.executeConsoleCommand("war TUR VEN")
        XCTAssertTrue(rWar.succeeded, rWar.output)
        XCTAssertTrue(s.world.diplomacy.isAtWar(tur, ven))

        let rPeace = s.executeConsoleCommand("peace TUR VEN")
        XCTAssertTrue(rPeace.succeeded, rPeace.output)
        XCTAssertFalse(s.world.diplomacy.isAtWar(tur, ven))
        XCTAssertFalse(s.executeConsoleCommand("peace TUR VEN").succeeded)
    }

    // MARK: - Intrigue, Great Powers & Ages Commands

    func testPlotsSecretsGreatPowersAndAges() throws {
        let s = try makeSession(tag: "TUR")
        let tur = try XCTUnwrap(s.playerCountry)
        let ven = try XCTUnwrap(s.world.countries.id(forTag: "VEN"))

        // plot_start & plot_end
        let rPlotStart = s.executeConsoleCommand("plot_start murder VEN")
        XCTAssertTrue(rPlotStart.succeeded, rPlotStart.output)
        XCTAssertEqual(PlotSystem.activePlots(in: s.world, forPlotterCountry: tur).count, 1)
        XCTAssertFalse(s.executeConsoleCommand("plot_start bogus_kind VEN").succeeded)

        let rPlotEnd = s.executeConsoleCommand("plot_end all")
        XCTAssertTrue(rPlotEnd.succeeded, rPlotEnd.output)
        XCTAssertEqual(PlotSystem.activePlots(in: s.world, forPlotterCountry: tur).count, 0)
        XCTAssertFalse(s.executeConsoleCommand("plot_end 999999").succeeded)

        // reveal_secrets
        let venRuler = try XCTUnwrap(s.world.countries.ruler[ven.index])
        PlotSystem.addSecret(&s.simulation.world, owner: venRuler, kind: .murderer, date: s.date)
        XCTAssertTrue(PlotSystem.knownSecrets(s.world, of: venRuler, knownBy: tur).isEmpty)
        let rRev = s.executeConsoleCommand("reveal_secrets VEN")
        XCTAssertTrue(rRev.succeeded, rRev.output)
        XCTAssertFalse(PlotSystem.knownSecrets(s.world, of: venRuler, knownBy: tur).isEmpty)
        XCTAssertFalse(s.executeConsoleCommand("reveal_secrets ZZZ").succeeded)

        // gp_score
        GreatPowersSystem.refreshRankings(&s.simulation.world, advanceGrace: false)
        let scoreBefore = s.world.greatPowers.score(of: tur)
        let rGP = s.executeConsoleCommand("gp_score 5000")
        XCTAssertTrue(rGP.succeeded, rGP.output)
        XCTAssertEqual(s.world.greatPowers.score(of: tur), scoreBefore + 5000, accuracy: 0.5)
        XCTAssertEqual(s.world.greatPowers.rank[tur.index], 1)
        XCTAssertFalse(s.executeConsoleCommand("gp_score nope").succeeded)

        // age
        let rAge = s.executeConsoleCommand("age absolutism")
        XCTAssertTrue(rAge.succeeded, rAge.output)
        XCTAssertEqual(s.world.ages.currentAge, .absolutism)
        XCTAssertFalse(s.executeConsoleCommand("age space_age").succeeded)

        // splendor
        let spBefore = s.world.ages.splendor[tur.index]
        let rSp = s.executeConsoleCommand("splendor 300")
        XCTAssertTrue(rSp.succeeded, rSp.output)
        XCTAssertEqual(s.world.ages.splendor[tur.index], spBefore + 300, accuracy: 0.01)
        XCTAssertFalse(s.executeConsoleCommand("splendor nope").succeeded)
    }

    // MARK: - View & Debug Commands + Cheated Mark

    func testCheatedMarkRulesAndSaveRoundTrip() throws {
        let s = try makeSession(tag: "TUR")
        XCTAssertFalse(s.isCheated)

        // Viewing commands do NOT mark game as cheated
        let rHelp = s.executeConsoleCommand("help")
        XCTAssertTrue(rHelp.succeeded)
        XCTAssertFalse(rHelp.isCheat)
        XCTAssertFalse(s.isCheated)

        let rHelpOne = s.executeConsoleCommand("help cash")
        XCTAssertTrue(rHelpOne.succeeded)
        XCTAssertTrue(rHelpOne.output.contains("cash"))
        XCTAssertFalse(s.isCheated)

        let rStats = s.executeConsoleCommand("stats")
        XCTAssertTrue(rStats.succeeded)
        XCTAssertTrue(rStats.output.contains("TUR"))
        XCTAssertFalse(s.isCheated)

        let rStatsWorld = s.executeConsoleCommand("stats world")
        XCTAssertTrue(rStatsWorld.succeeded)
        XCTAssertTrue(rStatsWorld.output.contains("World stats"))
        XCTAssertFalse(s.isCheated)

        let rSpeed = s.executeConsoleCommand("speed 4")
        XCTAssertTrue(rSpeed.succeeded)
        XCTAssertEqual(s.speed, .four)
        XCTAssertFalse(s.isCheated)
        XCTAssertFalse(s.executeConsoleCommand("speed 99").succeeded)
        XCTAssertFalse(s.isCheated)

        // Failed cheat command does NOT mark game as cheated
        let rBadCheat = s.executeConsoleCommand("cash not_a_number")
        XCTAssertFalse(rBadCheat.succeeded)
        XCTAssertFalse(s.isCheated)

        // Revealing fog DOES mark game as cheated (owner's pick)
        XCTAssertTrue(s.world.fogOfWar)
        let rFow = s.executeConsoleCommand("fow")
        XCTAssertTrue(rFow.succeeded)
        XCTAssertFalse(s.world.fogOfWar)
        XCTAssertTrue(rFow.isCheat)
        XCTAssertTrue(rFow.newlyMarkedCheated)
        XCTAssertTrue(rFow.output.contains("Achievements disabled for this game."))
        XCTAssertTrue(s.isCheated)

        // Second cheat does NOT repeat the one-time notice
        let rAI = s.executeConsoleCommand("ai_plans VEN")
        XCTAssertTrue(rAI.succeeded)
        XCTAssertTrue(rAI.isCheat)
        XCTAssertFalse(rAI.newlyMarkedCheated)
        XCTAssertFalse(rAI.output.contains("Achievements disabled for this game."))

        // Save and load preserves `cheated` and `formatVersion == currentFormatVersion`
        let data = try SaveStorage.encodeArchive(s.simulation, name: "CheatedTest", playerTag: "TUR")
        let decoded = try SaveStorage.decodeArchive(from: data)
        XCTAssertEqual(decoded.metadata.formatVersion, SaveSnapshot.currentFormatVersion)
        XCTAssertTrue(decoded.metadata.cheated)
        XCTAssertFalse(decoded.metadata.ironman)
        XCTAssertTrue(decoded.simulation.world.cheated)
        XCTAssertFalse(decoded.simulation.world.ironman)

        // Older save format version is refused (no fallback)
        var oldSnap = SaveSnapshot(capturing: s.simulation)
        oldSnap.formatVersion = SaveSnapshot.currentFormatVersion - 1
        XCTAssertThrowsError(try oldSnap.restore())
    }

    // MARK: - Ironman & Multiplayer Locks

    func testIronmanLock() throws {
        let s = try makeSession(tag: "TUR", ironman: true)
        let tur = try XCTUnwrap(s.playerCountry)
        XCTAssertTrue(s.isIronman)
        XCTAssertFalse(s.isConsoleAllowed)
        XCTAssertEqual(s.consoleBlockReason, "Console is disabled in Ironman mode.")

        let cashBefore = s.world.countries.treasury[tur.index]
        let r1 = s.executeConsoleCommand("cash 1000")
        XCTAssertFalse(r1.succeeded)
        XCTAssertEqual(r1.output, "Console is disabled in Ironman mode.")
        XCTAssertEqual(s.world.countries.treasury[tur.index], cashBefore)
        XCTAssertFalse(s.isCheated)

        let rHelp = s.executeConsoleCommand("help")
        XCTAssertFalse(rHelp.succeeded)
        XCTAssertTrue(s.consoleAutocomplete(for: "ca").isEmpty)

        // Ironman flag survives save/load
        let data = try SaveStorage.encodeArchive(s.simulation, name: "IronmanTest", playerTag: "TUR")
        let decoded = try SaveStorage.decodeArchive(from: data)
        XCTAssertTrue(decoded.metadata.ironman)
        XCTAssertTrue(decoded.simulation.world.ironman)
    }

    func testMultiplayerLock() throws {
        let s = try makeSession(tag: "TUR")
        let tur = try XCTUnwrap(s.playerCountry)
        s.multiplayer = MultiplayerSession(hostName: "Host")
        XCTAssertTrue(s.isMultiplayer)
        XCTAssertFalse(s.isConsoleAllowed)
        XCTAssertEqual(s.consoleBlockReason, "Console is disabled in multiplayer.")

        let cashBefore = s.world.countries.treasury[tur.index]
        let r = s.executeConsoleCommand("cash 1000")
        XCTAssertFalse(r.succeeded)
        XCTAssertEqual(r.output, "Console is disabled in multiplayer.")
        XCTAssertEqual(s.world.countries.treasury[tur.index], cashBefore)
        XCTAssertFalse(s.isCheated)
        XCTAssertTrue(s.consoleAutocomplete(for: "cash ").isEmpty)
    }

    // MARK: - Auto-complete & History

    func testAutocompleteAndHistory() throws {
        let s = try makeSession(tag: "TUR")

        // Command auto-complete
        let cmdSugs = s.consoleAutocomplete(for: "pl")
        XCTAssertTrue(cmdSugs.contains(where: { $0.display == "plot_start" }))
        XCTAssertTrue(cmdSugs.contains(where: { $0.display == "play" }))

        // Country tag auto-complete
        let countrySugs = s.consoleAutocomplete(for: "tag TU")
        XCTAssertTrue(countrySugs.contains(where: { $0.display == "TUR" }))

        // Province name auto-complete
        let provSugs = s.consoleAutocomplete(for: "own Edir")
        XCTAssertTrue(provSugs.contains(where: { $0.display.lowercased().contains("edir") }))

        // Character name auto-complete
        let charSugs = s.consoleAutocomplete(for: "kill Mehm")
        XCTAssertTrue(charSugs.contains(where: { $0.display.lowercased().contains("mehm") }))

        // Age auto-complete
        let ageSugs = s.consoleAutocomplete(for: "age ref")
        XCTAssertEqual(ageSugs.first?.display, "reformation")

        // History tracking (skips consecutive duplicates)
        _ = s.executeConsoleCommand("help")
        _ = s.executeConsoleCommand("help")
        _ = s.executeConsoleCommand("stats")
        XCTAssertEqual(s.consoleHistory, ["help", "stats"])
    }

    // MARK: - Determinism When Unused

    func testTwoGamesStayIdenticalWhenNoCommandUsed() throws {
        let s1 = try makeSession(tag: "TUR", seed: 2026)
        let s2 = try makeSession(tag: "TUR", seed: 2026)

        s1.advanceDays(60)
        s2.advanceDays(60)

        XCTAssertEqual(WorldChecksum.hash(s1.world, date: s1.date),
                       WorldChecksum.hash(s2.world, date: s2.date))
        XCTAssertFalse(s1.isCheated)
        XCTAssertFalse(s2.isCheated)
    }
}
