import Testing
import Foundation
@testable import GezCore

@Suite("MissionAI")
struct MissionAITests {

    @Test("Historical AI extracts conquer, defend, and build targets from its country's mission tree")
    func historicalAIFollowsMissionTree() throws {
        var world = Scenario1453.makeWorld()
        let date = GameDate(year: 1455, month: 6, day: 1)
        world.ai.setting = .historical

        // Ottomans: open root missions target Serbia (Smederevo/Krusevac/Nis) and Karaman (Konya/Larende)
        let tur = try #require(world.countries.id(forTag: "TUR"))
        let targets = MissionSystem.aiTargets(for: tur, in: world, date: date)
        let smederevo = try #require(world.provinces.id(named: "Smederevo"))
        let konya = try #require(world.provinces.id(named: "Konya"))
        #expect(targets.conquerProvinces.contains(smederevo))
        #expect(targets.conquerProvinces.contains(konya))

        // AIGoalSystem.activeConquerProvinces surfaces mission-tree targets first
        let activeConquer = AIGoalSystem.activeConquerProvinces(for: tur, date: date, in: world)
        #expect(activeConquer.contains(smederevo))
        #expect(activeConquer.contains(konya))

        // A major power without a Phase 15 legacy goal list (e.g. Songhai) still gets mission targets!
        let son = try #require(world.countries.id(forTag: "SON"))
        world.ai.usingFreeFallback[son.index] = false
        let sonConquer = AIGoalSystem.activeConquerProvinces(for: son, date: date, in: world)
        let sonTargets = MissionSystem.aiTargets(for: son, in: world, date: date)
        #expect(sonTargets.activeMissionKey != nil)
        #expect(sonConquer.count == sonTargets.conquerProvinces.count)
    }

    @Test("Historical AI follows aiHistoricalBranch on forks; Free AI may pick any branch")
    func historicalVsFreeForkSelection() throws {
        let base = Scenario1453.makeWorld()
        let tur = try #require(base.countries.id(forTag: "TUR"))
        let date = GameDate(year: 1465, month: 7, day: 1)

        func preparedWorld(setting: AIBehaviourSetting) -> World {
            var w = base
            w.ai.setting = setting
            w.humanCountries.remove(tur)
            w.government.stability[tur.index] = 2
            w.countries.treasury[tur.index] = 5000
            w.countries.prestige[tur.index] = 50
            for pname in ["Konstantiniyye", "Edirne", "Bursa", "Thessaloniki", "Athens", "Trebizond", "Aleppo", "Damascus", "Antioch", "Hama"] {
                if let pid = w.provinces.id(named: pname) {
                    w.provinces.owner[pid.index] = tur
                }
            }
            _ = MissionSystem.completeMission(&w, key: "ott_the_city_is_ours", for: tur, date: date)
            _ = MissionSystem.completeMission(&w, key: "ott_rebuild_the_city", for: tur, date: date)
            _ = MissionSystem.completeMission(&w, key: "ott_a_title_for_the_sultan", for: tur, date: date)
            return w
        }

        // Historical AI always picks Kayser-i Rum across seeds
        for seed: UInt64 in [1, 42, 99, 1453] {
            var w = preparedWorld(setting: .historical)
            var rng = GameRandom(seed: seed)
            MissionSystem.runMonthly(&w, date: date, random: &rng)
            #expect(w.missions.chosenFork(group: "ott_imperial_title", for: tur) == "ott_kayser_i_rum")
        }

        // Free AI may pick either Kayser-i Rum or Servant of the Two Sanctuaries across seeds
        var freeChoices: Set<String> = []
        for seed: UInt64 in 1...40 {
            var w = preparedWorld(setting: .free)
            var rng = GameRandom(seed: seed)
            MissionSystem.runMonthly(&w, date: date, random: &rng)
            if let picked = w.missions.chosenFork(group: "ott_imperial_title", for: tur) {
                freeChoices.insert(picked)
            }
        }
        #expect(freeChoices.contains("ott_kayser_i_rum"))
        #expect(freeChoices.contains("ott_two_sanctuaries"))
    }
}
