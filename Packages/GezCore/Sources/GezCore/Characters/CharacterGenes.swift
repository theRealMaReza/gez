/// CK3-style diploid genetics for every character in Gez (Phase 29).
///
/// Pure Swift, struct-of-arrays, deterministic via `GameRandom`.
/// Each character carries 36 diploid gene loci (one maternal allele and one
/// paternal allele, 0–255), plus life-driven weight drift and visual condition
/// flags (scars, eye-patch, mourning).
///
/// Dominance rules let traits like hair/eye colour, aquiline nose, epicanthic
/// fold, and rare congenital traits skip a generation while families keep a
/// clear likeness across generations.

public enum GeneIndex: Int, CaseIterable, Sendable {
    // 20 Face genes
    case faceWidth = 0
    case faceLength = 1
    case faceRoundSquare = 2
    case jawWidth = 3
    case chinLength = 4
    case chinProminence = 5
    case chinCleft = 6
    case cheekbonesHeight = 7
    case cheekFullness = 8
    case noseLength = 9
    case noseWidth = 10
    case noseBridge = 11
    case noseProminence = 12
    case eyeSize = 13
    case eyeTilt = 14
    case eyeEpicanthus = 15
    case browHeight = 16
    case foreheadHeight = 17
    case lipFullness = 18
    case earSize = 19

    // 6 Colouring, hair & beard genes
    case skinMelanin = 20
    case skinWarmth = 21
    case hairColor = 22
    case eyeColor = 23
    case hairType = 24
    case beardThickness = 25

    // 4 Body genes
    case height = 26
    case buildMuscle = 27
    case weightPropensity = 28
    case shoulderFrame = 29

    // 3 Cranial / ancestry proportion genes
    case cranialEurasian = 30
    case cranialEastAsian = 31
    case cranialAfrican = 32

    // 3 Rare congenital trait loci
    case congenitalBeauty = 33
    case congenitalStature = 34
    case congenitalConstitution = 35

    public static let count: Int = 36

    /// Whether the higher allele acts dominantly over a much lower recessive allele
    /// (allowing lighter/recessive traits to skip a generation).
    public var isHigherDominant: Bool {
        switch self {
        case .hairColor, .eyeColor, .noseBridge, .eyeEpicanthus, .chinCleft, .hairType:
            return true
        default:
            return false
        }
    }

    public var isCongenital: Bool {
        rawValue >= 33
    }
}

/// Rare inherited physical traits (owner's pick: gentle CK3-lite effects).
public enum CongenitalTrait: String, CaseIterable, Sendable, Codable {
    case beautiful  // +2 Diplomacy, +10 opinion
    case plain      // -1 Diplomacy
    case tall       // +1 Martial, +5% battle bravery
    case short      // -1 Martial
    case robust     // +1 Martial, lower illness risk
    case frail      // -1 Martial, higher illness risk

    public var displayName: String {
        switch self {
        case .beautiful: return "Beautiful"
        case .plain: return "Plain"
        case .tall: return "Tall"
        case .short: return "Short"
        case .robust: return "Robust"
        case .frail: return "Frail"
        }
    }

    public var diplomacyBonus: Int {
        switch self {
        case .beautiful: return 2
        case .plain: return -1
        default: return 0
        }
    }

    public var martialBonus: Int {
        switch self {
        case .tall, .robust: return 1
        case .short, .frail: return -1
        default: return 0
        }
    }

    public var opinionBonus: Int {
        self == .beautiful ? 10 : 0
    }

    public var battleBraveryMultiplier: Double {
        self == .tall ? 1.05 : 1.0
    }

    /// Multiplier on monthly illness / plague risk (< 1.0 = more resistant).
    public var illnessRiskMultiplier: Double {
        switch self {
        case .robust: return 0.78
        case .frail: return 1.28
        default: return 1.0
        }
    }
}

/// Struct-of-arrays table storing diploid genetics and dynamic appearance state
/// for every character (indexed identically to `CharacterTable`).
public struct CharacterGeneTable: Sendable, Codable, Equatable {
    /// 36 maternal alleles (0...255) per character.
    public var maternal: [[UInt8]] = []
    /// 36 paternal alleles (0...255) per character.
    public var paternal: [[UInt8]] = []
    /// Dynamic life-driven weight shift (-50...50; gluttony/feasting +, illness/famine -).
    public var lifeWeight: [Int8] = []
    /// Facial scar level (0 = none, 1 = light scar, 2 = deep battle scar).
    public var scarLevel: [UInt8] = []
    /// Eye-patch overlay (from battle/maiming).
    public var hasEyePatch: [Bool] = []
    /// Mourning attire overlay (recent close family bereavement).
    public var isMourning: [Bool] = []

    public init() {}

    public var count: Int { maternal.count }

    /// Append a character's diploid genes and default dynamic appearance state.
    public mutating func append(
        maternal m: [UInt8],
        paternal p: [UInt8],
        lifeWeight: Int8 = 0,
        scarLevel: UInt8 = 0,
        hasEyePatch: Bool = false,
        isMourning: Bool = false
    ) {
        precondition(m.count == GeneIndex.count && p.count == GeneIndex.count)
        self.maternal.append(m)
        self.paternal.append(p)
        self.lifeWeight.append(lifeWeight)
        self.scarLevel.append(scarLevel)
        self.hasEyePatch.append(hasEyePatch)
        self.isMourning.append(isMourning)
    }

    /// Append neutral default genes (used only as placeholder before regional/historical init).
    public mutating func appendNeutral() {
        let neutral = [UInt8](repeating: 128, count: GeneIndex.count)
        append(maternal: neutral, paternal: neutral)
    }

    /// Expressed phenotype value (0...255) for a single gene locus.
    public func expressed(_ c: CharacterID, _ gene: GeneIndex) -> UInt8 {
        let idx = c.index
        guard idx < maternal.count else { return 128 }
        return Self.express(maternal: maternal[idx][gene.rawValue], paternal: paternal[idx][gene.rawValue], gene: gene)
    }

    /// All 36 expressed gene values (0...255) for a character.
    public func expressedVector(_ c: CharacterID) -> [UInt8] {
        let idx = c.index
        guard idx < maternal.count else { return [UInt8](repeating: 128, count: GeneIndex.count) }
        let m = maternal[idx]
        let p = paternal[idx]
        var out = [UInt8](repeating: 128, count: GeneIndex.count)
        for g in GeneIndex.allCases {
            out[g.rawValue] = Self.express(maternal: m[g.rawValue], paternal: p[g.rawValue], gene: g)
        }
        return out
    }

    /// Dominance-aware expression of two alleles at a locus.
    public static func express(maternal m: UInt8, paternal p: UInt8, gene: GeneIndex) -> UInt8 {
        let hi = Int(max(m, p))
        let lo = Int(min(m, p))
        if gene.isHigherDominant && (hi - lo) > 36 {
            // Dominant allele strongly expressed while recessive allele remains hidden in genotype
            return UInt8(clamping: (hi * 85 + lo * 15) / 100)
        }
        return UInt8(clamping: (hi + lo) / 2)
    }

    /// Active rare congenital traits expressed by a character's genes.
    public func congenitalTraits(_ c: CharacterID) -> [CongenitalTrait] {
        let idx = c.index
        guard idx < maternal.count else { return [] }
        let m = maternal[idx]
        let p = paternal[idx]
        var out: [CongenitalTrait] = []

        func check(_ locus: GeneIndex, high: CongenitalTrait, low: CongenitalTrait) {
            let a = Int(m[locus.rawValue])
            let b = Int(p[locus.rawValue])
            let avg = (a + b) / 2
            let hi = max(a, b)
            let lo = min(a, b)
            if avg >= 218 || (hi >= 236 && lo >= 176) {
                out.append(high)
            } else if avg <= 37 || (lo <= 19 && hi <= 79) {
                out.append(low)
            }
        }

        check(.congenitalBeauty, high: .beautiful, low: .plain)
        check(.congenitalStature, high: .tall, low: .short)
        check(.congenitalConstitution, high: .robust, low: .frail)
        return out
    }

    /// Combined visual weight (0...255) = genetic propensity + life-driven weight drift.
    public func effectiveWeight(_ c: CharacterID) -> UInt8 {
        let base = Int(expressed(c, .weightPropensity))
        let drift = c.index < lifeWeight.count ? Int(lifeWeight[c.index]) * 2 : 0
        return UInt8(clamping: base + drift)
    }

    /// Apply a small monthly life-driven weight change (clamped to -50...50).
    public mutating func adjustLifeWeight(_ c: CharacterID, delta: Int) {
        let idx = c.index
        guard idx < lifeWeight.count else { return }
        let next = max(-50, min(50, Int(lifeWeight[idx]) + delta))
        lifeWeight[idx] = Int8(next)
    }

    // MARK: - Inheritance & Generation (deterministic via GameRandom)

    private static func nextBool(_ random: inout GameRandom) -> Bool {
        (random.next() & 1) == 0
    }

    private static func nextInt(_ random: inout GameRandom, in range: ClosedRange<Int>) -> Int {
        let span = UInt64(range.upperBound - range.lowerBound + 1)
        return range.lowerBound + Int(random.next() % span)
    }

    private static func nextUnit(_ random: inout GameRandom) -> Double {
        Double(random.next() >> 11) / Double(1 << 53)
    }

    /// Produce a child's diploid genes from mother and father using `GameRandom`.
    /// Each locus inherits one randomly chosen allele from mother and one from father,
    /// plus a small mutation (±4% = ±10/255).
    public static func inherit(
        motherMaternal mm: [UInt8], motherPaternal mp: [UInt8],
        fatherMaternal fm: [UInt8], fatherPaternal fp: [UInt8],
        random: inout GameRandom
    ) -> (maternal: [UInt8], paternal: [UInt8]) {
        var cm = [UInt8](repeating: 128, count: GeneIndex.count)
        var cp = [UInt8](repeating: 128, count: GeneIndex.count)

        for g in GeneIndex.allCases {
            let i = g.rawValue
            let fromMother = nextBool(&random) ? mm[i] : mp[i]
            let fromFather = nextBool(&random) ? fm[i] : fp[i]

            if g.isCongenital {
                // Small mutation ±6, plus ~2% spontaneous congenital shift
                var dm = nextInt(&random, in: -6...6)
                var dp = nextInt(&random, in: -6...6)
                if nextUnit(&random) < 0.015 {
                    dm += nextBool(&random) ? 65 : -65
                }
                if nextUnit(&random) < 0.015 {
                    dp += nextBool(&random) ? 65 : -65
                }
                cm[i] = UInt8(clamping: Int(fromMother) + dm)
                cp[i] = UInt8(clamping: Int(fromFather) + dp)
            } else {
                // Standard ±4% (±10/255) mutation so siblings differ while keeping family likeness
                let dm = nextInt(&random, in: -10...10)
                let dp = nextInt(&random, in: -10...10)
                cm[i] = UInt8(clamping: Int(fromMother) + dm)
                cp[i] = UInt8(clamping: Int(fromFather) + dp)
            }
        }
        return (cm, cp)
    }

    /// Generate an unrecorded parent whose genes genetically agree with their child's
    /// alleles (one allele at each locus matches the child's inherited copy within ±4,
    /// the other is drawn from the culture family's natural distribution).
    public static func generateCompatibleParent(
        childAlleles: [UInt8],
        cultureFamily: String,
        random: inout GameRandom
    ) -> (maternal: [UInt8], paternal: [UInt8]) {
        let regional = generateRegional(cultureFamily: cultureFamily, random: &random)
        var pm = [UInt8](repeating: 128, count: GeneIndex.count)
        var pp = [UInt8](repeating: 128, count: GeneIndex.count)
        for i in 0..<GeneIndex.count {
            let jitter = nextInt(&random, in: -4...4)
            let shared = UInt8(clamping: Int(childAlleles[i]) + jitter)
            if nextBool(&random) {
                pm[i] = shared
                pp[i] = regional.paternal[i]
            } else {
                pm[i] = regional.maternal[i]
                pp[i] = shared
            }
        }
        return (pm, pp)
    }

    /// Generate natural, varied diploid genes for a culture family via `GameRandom`.
    /// Wide intra-culture spread ensures genuine variety inside every people (no single face).
    public static func generateRegional(
        cultureFamily: String,
        random: inout GameRandom
    ) -> (maternal: [UInt8], paternal: [UInt8]) {
        let profile = RegionalGeneProfile.forCultureFamily(cultureFamily)
        var m = [UInt8](repeating: 128, count: GeneIndex.count)
        var p = [UInt8](repeating: 128, count: GeneIndex.count)

        for g in GeneIndex.allCases {
            let i = g.rawValue
            if g.isCongenital {
                // Most people sit near 128; ~3% carry a high or low congenital allele
                m[i] = sampleCongenitalAllele(random: &random)
                p[i] = sampleCongenitalAllele(random: &random)
            } else {
                let (mean, spread) = profile.meanAndSpread(for: g)
                m[i] = sampleClampedBell(mean: mean, spread: spread, random: &random)
                p[i] = sampleClampedBell(mean: mean, spread: spread, random: &random)
            }
        }
        return (m, p)
    }

    private static func sampleCongenitalAllele(random: inout GameRandom) -> UInt8 {
        let r = nextUnit(&random)
        if r < 0.025 { return UInt8(nextInt(&random, in: 222...250)) }
        if r < 0.045 { return UInt8(nextInt(&random, in: 5...33)) }
        return UInt8(nextInt(&random, in: 98...158))
    }

    /// Triangular/bell-like draw in [0, 255] using two uniform `GameRandom` draws.
    private static func sampleClampedBell(mean: Int, spread: Int, random: inout GameRandom) -> UInt8 {
        guard spread > 0 else { return UInt8(clamping: mean) }
        let u1 = nextInt(&random, in: -spread...spread)
        let u2 = nextInt(&random, in: -spread...spread)
        return UInt8(clamping: mean + (u1 + u2) / 2)
    }
}

/// Broad regional baseline distributions with wide intra-culture variance so every
/// culture has genuine individual variety (no stereotypes or single face per people).
public struct RegionalGeneProfile: Sendable {
    public let skinMean: Int
    public let skinSpread: Int
    public let warmthMean: Int
    public let hairColorMean: Int
    public let hairColorSpread: Int
    public let eyeColorMean: Int
    public let eyeColorSpread: Int
    public let hairTypeMean: Int
    public let beardMean: Int
    public let noseBridgeMean: Int
    public let noseWidthMean: Int
    public let epicanthusMean: Int
    public let cheekbonesMean: Int
    public let lipFullnessMean: Int
    public let cranialEurasian: Int
    public let cranialEastAsian: Int
    public let cranialAfrican: Int

    public func meanAndSpread(for gene: GeneIndex) -> (Int, Int) {
        switch gene {
        case .skinMelanin: return (skinMean, skinSpread)
        case .skinWarmth: return (warmthMean, 34)
        case .hairColor: return (hairColorMean, hairColorSpread)
        case .eyeColor: return (eyeColorMean, eyeColorSpread)
        case .hairType: return (hairTypeMean, 42)
        case .beardThickness: return (beardMean, 44)
        case .noseBridge: return (noseBridgeMean, 46)
        case .noseWidth: return (noseWidthMean, 38)
        case .eyeEpicanthus: return (epicanthusMean, 34)
        case .cheekbonesHeight: return (cheekbonesMean, 42)
        case .lipFullness: return (lipFullnessMean, 38)
        case .cranialEurasian: return (cranialEurasian, 26)
        case .cranialEastAsian: return (cranialEastAsian, 26)
        case .cranialAfrican: return (cranialAfrican, 26)
        case .height, .buildMuscle, .weightPropensity, .shoulderFrame:
            return (128, 42)
        default:
            // All other facial geometry genes vary freely around neutral across all peoples
            return (128, 48)
        }
    }

    public static func forCultureFamily(_ family: String) -> RegionalGeneProfile {
        switch family {
        case "nordic", "finnic", "baltic", "british", "gaelic", "dutch":
            return RegionalGeneProfile(
                skinMean: 34, skinSpread: 24, warmthMean: 95,
                hairColorMean: 96, hairColorSpread: 82,
                eyeColorMean: 72, eyeColorSpread: 78,
                hairTypeMean: 82, beardMean: 162,
                noseBridgeMean: 122, noseWidthMean: 112, epicanthusMean: 16,
                cheekbonesMean: 126, lipFullnessMean: 114,
                cranialEurasian: 215, cranialEastAsian: 18, cranialAfrican: 12
            )
        case "german", "french", "west_slavic", "east_slavic", "magyar":
            return RegionalGeneProfile(
                skinMean: 44, skinSpread: 26, warmthMean: 108,
                hairColorMean: 126, hairColorSpread: 78,
                eyeColorMean: 106, eyeColorSpread: 82,
                hairTypeMean: 90, beardMean: 168,
                noseBridgeMean: 132, noseWidthMean: 116, epicanthusMean: 22,
                cheekbonesMean: 132, lipFullnessMean: 118,
                cranialEurasian: 205, cranialEastAsian: 26, cranialAfrican: 14
            )
        case "iberian", "italian", "hellenic", "south_slavic", "albanian", "eastern_romance":
            return RegionalGeneProfile(
                skinMean: 66, skinSpread: 32, warmthMean: 138,
                hairColorMean: 182, hairColorSpread: 64,
                eyeColorMean: 162, eyeColorSpread: 74,
                hairTypeMean: 112, beardMean: 185,
                noseBridgeMean: 156, noseWidthMean: 118, epicanthusMean: 18,
                cheekbonesMean: 134, lipFullnessMean: 126,
                cranialEurasian: 200, cranialEastAsian: 18, cranialAfrican: 22
            )
        case "oghuz", "turkic", "kartvelian", "armenian", "caucasian":
            return RegionalGeneProfile(
                skinMean: 76, skinSpread: 36, warmthMean: 144,
                hairColorMean: 188, hairColorSpread: 62,
                eyeColorMean: 170, eyeColorSpread: 72,
                hairTypeMean: 108, beardMean: 188,
                noseBridgeMean: 162, noseWidthMean: 120, epicanthusMean: 42,
                cheekbonesMean: 146, lipFullnessMean: 126,
                cranialEurasian: 178, cranialEastAsian: 56, cranialAfrican: 20
            )
        case "iranian", "arab", "maghrebi", "berber", "jewish":
            return RegionalGeneProfile(
                skinMean: 98, skinSpread: 38, warmthMean: 158,
                hairColorMean: 212, hairColorSpread: 46,
                eyeColorMean: 196, eyeColorSpread: 54,
                hairTypeMean: 132, beardMean: 196,
                noseBridgeMean: 164, noseWidthMean: 126, epicanthusMean: 16,
                cheekbonesMean: 136, lipFullnessMean: 136,
                cranialEurasian: 176, cranialEastAsian: 16, cranialAfrican: 48
            )
        case "kipchak", "central_asian_turkic", "siberian_turkic", "mongolic", "volga_ural", "tungusic":
            return RegionalGeneProfile(
                skinMean: 82, skinSpread: 32, warmthMean: 152,
                hairColorMean: 228, hairColorSpread: 32,
                eyeColorMean: 214, eyeColorSpread: 42,
                hairTypeMean: 46, beardMean: 108,
                noseBridgeMean: 118, noseWidthMean: 136, epicanthusMean: 186,
                cheekbonesMean: 178, lipFullnessMean: 128,
                cranialEurasian: 72, cranialEastAsian: 185, cranialAfrican: 12
            )
        case "sinitic", "korean", "japanese", "tibeto_burman", "vietic", "tai", "austroasiatic", "austronesian", "himalayan":
            return RegionalGeneProfile(
                skinMean: 88, skinSpread: 36, warmthMean: 162,
                hairColorMean: 238, hairColorSpread: 22,
                eyeColorMean: 228, eyeColorSpread: 28,
                hairTypeMean: 34, beardMean: 92,
                noseBridgeMean: 104, noseWidthMean: 138, epicanthusMean: 205,
                cheekbonesMean: 172, lipFullnessMean: 132,
                cranialEurasian: 24, cranialEastAsian: 218, cranialAfrican: 14
            )
        case "indo_aryan", "dravidian", "sinhalese":
            return RegionalGeneProfile(
                skinMean: 152, skinSpread: 44, warmthMean: 168,
                hairColorMean: 234, hairColorSpread: 24,
                eyeColorMean: 222, eyeColorSpread: 32,
                hairTypeMean: 118, beardMean: 176,
                noseBridgeMean: 142, noseWidthMean: 138, epicanthusMean: 24,
                cheekbonesMean: 142, lipFullnessMean: 142,
                cranialEurasian: 145, cranialEastAsian: 38, cranialAfrican: 52
            )
        case "ethiopian", "cushitic":
            return RegionalGeneProfile(
                skinMean: 192, skinSpread: 34, warmthMean: 154,
                hairColorMean: 242, hairColorSpread: 16,
                eyeColorMean: 232, eyeColorSpread: 22,
                hairTypeMean: 210, beardMean: 142,
                noseBridgeMean: 144, noseWidthMean: 142, epicanthusMean: 14,
                cheekbonesMean: 152, lipFullnessMean: 164,
                cranialEurasian: 78, cranialEastAsian: 12, cranialAfrican: 176
            )
        case "nilo_saharan", "bantu", "west_african", "mande", "akan", "yoruba", "sahelian", "congolese", "khoisan":
            return RegionalGeneProfile(
                skinMean: 224, skinSpread: 28, warmthMean: 148,
                hairColorMean: 246, hairColorSpread: 12,
                eyeColorMean: 238, eyeColorSpread: 18,
                hairTypeMean: 235, beardMean: 134,
                noseBridgeMean: 98, noseWidthMean: 176, epicanthusMean: 16,
                cheekbonesMean: 158, lipFullnessMean: 184,
                cranialEurasian: 16, cranialEastAsian: 12, cranialAfrican: 228
            )
        default:
            return RegionalGeneProfile(
                skinMean: 96, skinSpread: 42, warmthMean: 135,
                hairColorMean: 172, hairColorSpread: 68,
                eyeColorMean: 164, eyeColorSpread: 68,
                hairTypeMean: 110, beardMean: 155,
                noseBridgeMean: 132, noseWidthMean: 128, epicanthusMean: 40,
                cheekbonesMean: 138, lipFullnessMean: 132,
                cranialEurasian: 140, cranialEastAsian: 60, cranialAfrican: 55
            )
        }
    }
}
