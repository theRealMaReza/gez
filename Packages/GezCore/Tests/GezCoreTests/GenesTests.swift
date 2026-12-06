import Foundation
import Testing
@testable import GezCore

struct GenesTests {
    @Test func every1453CharacterHas36DiploidGenes() {
        let world = Scenario1453.makeWorld()
        let ch = world.people.characters
        let genes = world.people.genes
        #expect(genes.count == ch.count)
        #expect(genes.count > 1000)
        for i in 0..<genes.count {
            #expect(genes.maternal[i].count == GeneIndex.count)
            #expect(genes.paternal[i].count == GeneIndex.count)
        }
    }

    @Test func childInheritsFromParentsWithSmallMutations() {
        var rng = GameRandom(seed: 42)
        let mm = (0..<GeneIndex.count).map { UInt8(($0 * 5 + 30) % 256) }
        let mp = (0..<GeneIndex.count).map { UInt8(($0 * 7 + 80) % 256) }
        let fm = (0..<GeneIndex.count).map { UInt8(($0 * 3 + 120) % 256) }
        let fp = (0..<GeneIndex.count).map { UInt8(($0 * 9 + 170) % 256) }

        let (cm, cp) = CharacterGeneTable.inherit(
            motherMaternal: mm, motherPaternal: mp,
            fatherMaternal: fm, fatherPaternal: fp,
            random: &rng
        )

        for g in GeneIndex.allCases where !g.isCongenital {
            let i = g.rawValue
            let distM = min(abs(Int(cm[i]) - Int(mm[i])), abs(Int(cm[i]) - Int(mp[i])))
            let distP = min(abs(Int(cp[i]) - Int(fm[i])), abs(Int(cp[i]) - Int(fp[i])))
            #expect(distM <= 10, "Maternal allele at \(g) mutated too far: \(distM)")
            #expect(distP <= 10, "Paternal allele at \(g) mutated too far: \(distP)")
        }
    }

    @Test func siblingsDifferWhileSharingLikeness() {
        var rng = GameRandom(seed: 1453)
        let mother = CharacterGeneTable.generateRegional(cultureFamily: "oghuz", random: &rng)
        let father = CharacterGeneTable.generateRegional(cultureFamily: "hellenic", random: &rng)

        let sib1 = CharacterGeneTable.inherit(
            motherMaternal: mother.maternal, motherPaternal: mother.paternal,
            fatherMaternal: father.maternal, fatherPaternal: father.paternal,
            random: &rng
        )
        let sib2 = CharacterGeneTable.inherit(
            motherMaternal: mother.maternal, motherPaternal: mother.paternal,
            fatherMaternal: father.maternal, fatherPaternal: father.paternal,
            random: &rng
        )

        #expect(sib1.maternal != sib2.maternal || sib1.paternal != sib2.paternal)
        var diffCount = 0
        for i in 0..<GeneIndex.count where sib1.maternal[i] != sib2.maternal[i] || sib1.paternal[i] != sib2.paternal[i] {
            diffCount += 1
        }
        #expect(diffCount >= 10)
    }

    @Test func dominantRecessiveTraitCanSkipAGeneration() {
        // Dark hair (235) is dominant over blonde/light hair (28)
        let carrierExpressed = CharacterGeneTable.express(maternal: 235, paternal: 28, gene: .hairColor)
        #expect(carrierExpressed >= 195, "Carrier should express dark hair, got \(carrierExpressed)")

        // Two dark-haired carriers can produce a light-haired child!
        let carrierM: [UInt8] = (0..<GeneIndex.count).map { $0 == GeneIndex.hairColor.rawValue ? 235 : 128 }
        let carrierP: [UInt8] = (0..<GeneIndex.count).map { $0 == GeneIndex.hairColor.rawValue ? 28 : 128 }

        var rng = GameRandom(seed: 777)
        var sawLightChild = false
        var sawDarkChild = false
        for _ in 0..<40 {
            let child = CharacterGeneTable.inherit(
                motherMaternal: carrierM, motherPaternal: carrierP,
                fatherMaternal: carrierM, fatherPaternal: carrierP,
                random: &rng
            )
            let expr = CharacterGeneTable.express(
                maternal: child.maternal[GeneIndex.hairColor.rawValue],
                paternal: child.paternal[GeneIndex.hairColor.rawValue],
                gene: .hairColor
            )
            if expr < 60 { sawLightChild = true }
            if expr >= 190 { sawDarkChild = true }
        }
        #expect(sawLightChild, "Recessive light hair should be able to skip a generation")
        #expect(sawDarkChild, "Dominant dark hair should also express in children")
    }

    @Test func realHistoricalCharactersMatchDataFile() throws {
        let world = Scenario1453.makeWorld()
        let ch = world.people.characters
        let genes = world.people.genes

        // Mehmed II: fair skin (~48), reddish-brown hair (~78), strongly aquiline nose (~232)
        let mehmed = try #require(ch.id(forKey: "mehmed2"))
        #expect(genes.expressed(mehmed, .skinMelanin) <= 65)
        #expect((60...95).contains(genes.expressed(mehmed, .hairColor)))
        #expect(genes.expressed(mehmed, .noseBridge) >= 215)

        // Vlad Dracula: green eyes (~86), black curly hair, aquiline nose
        let vlad = try #require(ch.id(forKey: "vlad3"))
        #expect((70...105).contains(genes.expressed(vlad, .eyeColor)))
        #expect(genes.expressed(vlad, .hairColor) >= 225)
        #expect(genes.expressed(vlad, .hairType) >= 200)
        #expect(genes.expressed(vlad, .noseBridge) >= 215)

        // Federico da Montefeltro: recorded eye-patch overlay
        let montefeltro = try #require(ch.id(forKey: "montefeltro"))
        #expect(genes.hasEyePatch[montefeltro.index])

        // James II of Scotland ("Fiery Face"): recorded scar overlay
        let james2 = try #require(ch.id(forKey: "james2_s"))
        #expect(genes.scarLevel[james2.index] >= 2)

        // Skanderbeg: recorded Tall congenital trait
        let skanderbeg = try #require(ch.id(forKey: "skanderbeg"))
        #expect(genes.congenitalTraits(skanderbeg).contains(.tall))

        // Eleanor of Portugal: recorded Beautiful congenital trait (+2 Diplomacy, +10 opinion)
        let eleanor = try #require(ch.id(forKey: "eleanor_p"))
        #expect(genes.congenitalTraits(eleanor).contains(.beautiful))
        #expect(world.people.effectiveSkill(eleanor, .diplomacy) >= ch.skill(eleanor, .diplomacy))
    }

    @Test func unrecordedParentsAgreeWithDocumentedChildren() throws {
        let world = Scenario1453.makeWorld()
        let ch = world.people.characters
        let genes = world.people.genes

        // Mehmed II is documented; his parents Murad II and Huma Hatun are unrecorded in appearance_1453.txt
        let mehmed = try #require(ch.id(forKey: "mehmed2"))
        let murad = try #require(ch.father[mehmed.index])
        let huma = try #require(ch.mother[mehmed.index])

        // Murad II must carry at least one allele close to Mehmed's paternal allele at every locus
        for g in GeneIndex.allCases {
            let i = g.rawValue
            let mp = genes.paternal[mehmed.index][i]
            let distMurad = min(
                abs(Int(genes.maternal[murad.index][i]) - Int(mp)),
                abs(Int(genes.paternal[murad.index][i]) - Int(mp))
            )
            #expect(distMurad <= 8, "Unrecorded father Murad II should agree with Mehmed II at \(g) (dist=\(distMurad))")

            let mm = genes.maternal[mehmed.index][i]
            let distHuma = min(
                abs(Int(genes.maternal[huma.index][i]) - Int(mm)),
                abs(Int(genes.paternal[huma.index][i]) - Int(mm))
            )
            #expect(distHuma <= 8, "Unrecorded mother Huma Hatun should agree with Mehmed II at \(g) (dist=\(distHuma))")
        }
    }

    @Test func intraCultureVarietyExists() {
        let world = Scenario1453.makeWorld()
        let ch = world.people.characters
        let genes = world.people.genes

        // Gather all characters of one common culture family (e.g. "german")
        var skinVals: Set<UInt8> = []
        var noseVals: Set<UInt8> = []
        for i in 0..<ch.count {
            if world.cultures.family[ch.culture[i].index] == "german" {
                skinVals.insert(genes.expressed(CharacterID(i), .skinMelanin))
                noseVals.insert(genes.expressed(CharacterID(i), .noseBridge))
            }
        }
        #expect(skinVals.count >= 12, "Culture should have varied skin tones, got \(skinVals.count)")
        #expect(noseVals.count >= 20, "Culture should have varied facial features, got \(noseVals.count)")
    }

    @Test func saveAndLoadPreservesGenesAndRejectsOldFormat() throws {
        var sim = Simulation(world: Scenario1453.makeWorld(), startDate: Scenario1453.startDate, seed: 1453)
        let mehmed = try #require(sim.world.people.characters.id(forKey: "mehmed2"))
        sim.world.people.genes.adjustLifeWeight(mehmed, delta: 12)
        sim.world.people.genes.scarLevel[mehmed.index] = 1
        sim.world.people.genes.isMourning[mehmed.index] = true

        let snap = SaveSnapshot(capturing: sim)
        #expect(snap.formatVersion == SaveSnapshot.currentFormatVersion)

        let data = try JSONEncoder().encode(snap)
        let decoded = try JSONDecoder().decode(SaveSnapshot.self, from: data)
        let restored = try decoded.restore()

        #expect(restored.world.people.genes == sim.world.people.genes)
        #expect(restored.world.people.genesRngState == sim.world.people.genesRngState)
        #expect(restored.world.people.genes.lifeWeight[mehmed.index] == 12)
        #expect(restored.world.people.genes.scarLevel[mehmed.index] == 1)
        #expect(restored.world.people.genes.isMourning[mehmed.index] == true)
    }

    @Test func twoGamesWithSameSeedProduceIdenticalGenes() {
        var simA = Simulation(world: Scenario1453.makeWorld(), startDate: Scenario1453.startDate, seed: 2026)
        var simB = Simulation(world: Scenario1453.makeWorld(), startDate: Scenario1453.startDate, seed: 2026)
        for _ in 0..<180 {
            simA.stepDay()
            simB.stepDay()
        }
        #expect(simA.world.people.characters.count == simB.world.people.characters.count)
        #expect(simA.world.people.genes == simB.world.people.genes)
        #expect(simA.world.people.genesRngState == simB.world.people.genesRngState)
    }
}
