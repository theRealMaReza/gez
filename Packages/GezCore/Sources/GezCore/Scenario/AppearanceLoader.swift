import Foundation

/// Loads `Resources/appearances1453.json` (built by `tools/characters/appearancegen.py`
/// from `data/characters/appearance_1453.txt`) and initializes `world.people.genes`
/// for every 1453 character:
///   1. Sets documented historical characters' genes to match the sources.
///   2. Generates unrecorded parents and grandparents so they agree with their
///      documented children.
///   3. Fills remaining gaps from documented/resolved relatives first, then
///      regional & cultural distributions with genuine intra-culture variety.
enum AppearanceLoader {
    struct AppearanceFile: Decodable {
        struct Entry: Decodable {
            let id: String
            let genes: [String: Int]
            let overlays: [String]
            let confidence: [String: String]
            let sources: String
            let note: String
        }
        let entries: [Entry]
    }

    static func loadBundledAndInitialize(into world: inout World) throws {
        var entriesByID: [String: AppearanceFile.Entry] = [:]
        if let url = GezResources.url(forResource: "appearances1453", withExtension: "json") {
            let data = try Data(contentsOf: url)
            let file = try JSONDecoder().decode(AppearanceFile.self, from: data)
            for e in file.entries {
                entriesByID[e.id] = e
            }
        }
        initializeGenes(into: &world, appearances: entriesByID)
    }

    static func initializeGenes(
        into world: inout World,
        appearances: [String: AppearanceFile.Entry]
    ) {
        let ch = world.people.characters
        let n = ch.count
        var genes = CharacterGeneTable()
        genes.resizeNeutral(n)

        var rng = GameRandom(seed: 0x1453_6765_6E65_7301)
        var resolved = [Bool](repeating: false, count: n)

        func cultureFamily(_ idx: Int) -> String {
            let cid = ch.culture[idx].index
            return cid < world.cultures.family.count ? world.cultures.family[cid] : "french"
        }

        // Pass 1: Documented historical characters
        for i in 0..<n {
            let key = ch.key[i]
            guard let entry = appearances[key] else { continue }
            var (m, p) = CharacterGeneTable.generateRegional(cultureFamily: cultureFamily(i), random: &rng)
            for (gKey, rawVal) in entry.genes {
                guard let gIdx = Int(gKey), gIdx >= 0, gIdx < GeneIndex.count else { continue }
                let target = UInt8(clamping: rawVal)
                let jitterM = Int(rng.next() % 7) - 3
                let jitterP = Int(rng.next() % 7) - 3
                m[gIdx] = UInt8(clamping: Int(target) + jitterM)
                p[gIdx] = UInt8(clamping: Int(target) + jitterP)
            }
            genes.setAlleles(for: i, maternal: m, paternal: p)
            if entry.overlays.contains("eye_patch") {
                genes.hasEyePatch[i] = true
            }
            if entry.overlays.contains("scar") {
                genes.scarLevel[i] = 2
            }
            resolved[i] = true
        }

        // Pass 2: Generate unrecorded parents & grandparents to agree with their documented children
        for _ in 0..<4 {
            var changed = false
            for i in 0..<n where !resolved[i] && !ch.children[i].isEmpty {
                var childAlleles: [UInt8]? = nil
                for childID in ch.children[i] {
                    let ci = childID.index
                    guard ci < n, resolved[ci] else { continue }
                    if ch.father[ci] == CharacterID(i) {
                        childAlleles = genes.paternalSlice(ci)
                        break
                    } else if ch.mother[ci] == CharacterID(i) {
                        childAlleles = genes.maternalSlice(ci)
                        break
                    }
                }
                if let alleles = childAlleles {
                    let (m, p) = CharacterGeneTable.generateCompatibleParent(
                        childAlleles: alleles,
                        cultureFamily: cultureFamily(i),
                        random: &rng
                    )
                    genes.setAlleles(for: i, maternal: m, paternal: p)
                    resolved[i] = true
                    changed = true
                }
            }
            if !changed { break }
        }

        // Pass 3: Fill remaining relatives (children of resolved parents)
        for _ in 0..<4 {
            var changed = false
            for i in 0..<n where !resolved[i] {
                let f = ch.father[i]
                let m = ch.mother[i]
                guard f != nil || m != nil else { continue }
                let fRes = f.map { resolved[$0.index] } ?? false
                let mRes = m.map { resolved[$0.index] } ?? false

                if fRes && mRes, let fi = f?.index, let mi = m?.index {
                    let (cm, cp) = CharacterGeneTable.inherit(
                        motherMaternal: genes.maternalSlice(mi), motherPaternal: genes.paternalSlice(mi),
                        fatherMaternal: genes.maternalSlice(fi), fatherPaternal: genes.paternalSlice(fi),
                        random: &rng
                    )
                    genes.setAlleles(for: i, maternal: cm, paternal: cp)
                    resolved[i] = true
                    changed = true
                } else if fRes, let fi = f?.index {
                    let reg = CharacterGeneTable.generateRegional(cultureFamily: cultureFamily(i), random: &rng)
                    let (cm, cp) = CharacterGeneTable.inherit(
                        motherMaternal: reg.maternal, motherPaternal: reg.paternal,
                        fatherMaternal: genes.maternalSlice(fi), fatherPaternal: genes.paternalSlice(fi),
                        random: &rng
                    )
                    genes.setAlleles(for: i, maternal: cm, paternal: cp)
                    resolved[i] = true
                    changed = true
                } else if mRes, let mi = m?.index {
                    let reg = CharacterGeneTable.generateRegional(cultureFamily: cultureFamily(i), random: &rng)
                    let (cm, cp) = CharacterGeneTable.inherit(
                        motherMaternal: genes.maternalSlice(mi), motherPaternal: genes.paternalSlice(mi),
                        fatherMaternal: reg.maternal, fatherPaternal: reg.paternal,
                        random: &rng
                    )
                    genes.setAlleles(for: i, maternal: cm, paternal: cp)
                    resolved[i] = true
                    changed = true
                }
            }
            if !changed { break }
        }

        // Pass 4: Remaining unrelated characters get varied regional genes
        for i in 0..<n where !resolved[i] {
            let (m, p) = CharacterGeneTable.generateRegional(cultureFamily: cultureFamily(i), random: &rng)
            genes.setAlleles(for: i, maternal: m, paternal: p)
            resolved[i] = true
        }

        world.people.genes = genes
        world.people.genesRngState = rng.rawState
    }
}
