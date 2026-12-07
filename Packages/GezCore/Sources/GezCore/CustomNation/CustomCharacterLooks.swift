import Foundation

// Phase 27 part 3: Ruler & heir looks — Phase 29 diploid gene sliders,
// deterministic "Roll again" via `GameRandom`, and live 3D portrait preview
// payload matching `Portrait3D.gd`.

public enum CustomLooksGroup: String, CaseIterable, Sendable, Codable {
    case face
    case colouring
    case body

    public var displayName: String {
        switch self {
        case .face: return "Face"
        case .colouring: return "Colouring & Hair"
        case .body: return "Body"
        }
    }
}

/// Designer sliders mapped directly onto Phase 29 `GeneIndex` loci.
public enum CustomLooksSlider: String, CaseIterable, Sendable, Codable {
    // Face
    case faceWidth
    case faceLength
    case jawWidth
    case noseLength
    case noseBridge
    case eyeSize
    case eyeTilt
    case lipFullness
    // Colouring & hair
    case skinMelanin
    case skinWarmth
    case hairColor
    case eyeColor
    case beardThickness
    // Body
    case height
    case buildMuscle
    case weightPropensity
    case shoulderFrame

    public var group: CustomLooksGroup {
        switch self {
        case .faceWidth, .faceLength, .jawWidth, .noseLength, .noseBridge, .eyeSize, .eyeTilt, .lipFullness:
            return .face
        case .skinMelanin, .skinWarmth, .hairColor, .eyeColor, .beardThickness:
            return .colouring
        case .height, .buildMuscle, .weightPropensity, .shoulderFrame:
            return .body
        }
    }

    public var geneIndex: GeneIndex {
        switch self {
        case .faceWidth: return .faceWidth
        case .faceLength: return .faceLength
        case .jawWidth: return .jawWidth
        case .noseLength: return .noseLength
        case .noseBridge: return .noseBridge
        case .eyeSize: return .eyeSize
        case .eyeTilt: return .eyeTilt
        case .lipFullness: return .lipFullness
        case .skinMelanin: return .skinMelanin
        case .skinWarmth: return .skinWarmth
        case .hairColor: return .hairColor
        case .eyeColor: return .eyeColor
        case .beardThickness: return .beardThickness
        case .height: return .height
        case .buildMuscle: return .buildMuscle
        case .weightPropensity: return .weightPropensity
        case .shoulderFrame: return .shoulderFrame
        }
    }

    public var displayName: String {
        switch self {
        case .faceWidth: return "Face Width"
        case .faceLength: return "Face Length"
        case .jawWidth: return "Jaw Width"
        case .noseLength: return "Nose Length"
        case .noseBridge: return "Nose Bridge"
        case .eyeSize: return "Eye Size"
        case .eyeTilt: return "Eye Tilt"
        case .lipFullness: return "Lip Fullness"
        case .skinMelanin: return "Skin Tone"
        case .skinWarmth: return "Skin Warmth"
        case .hairColor: return "Hair Colour"
        case .eyeColor: return "Eye Colour"
        case .beardThickness: return "Beard"
        case .height: return "Height"
        case .buildMuscle: return "Build"
        case .weightPropensity: return "Weight"
        case .shoulderFrame: return "Shoulders"
        }
    }
}

public struct CustomGeneRollResult: Equatable, Sendable {
    public var maternal: [UInt8]
    public var paternal: [UInt8]
    public var expressed: [UInt8]
    public var nextSeed: UInt64
    public var sliders: [String: Int]
}

public enum CustomCharacterLooks {

    /// Deterministic "Roll again" through `GameRandom`, seeded from the culture's regional profile.
    public static func roll(cultureFamily: String, seed: UInt64) -> CustomGeneRollResult {
        var rng = GameRandom(seed: seed == 0 ? 1453 : seed)
        let pair = CharacterGeneTable.generateRegional(cultureFamily: cultureFamily, random: &rng)
        let nextSeed = rng.next()
        let expressed = expressVector(maternal: pair.maternal, paternal: pair.paternal)
        return CustomGeneRollResult(
            maternal: pair.maternal,
            paternal: pair.paternal,
            expressed: expressed,
            nextSeed: nextSeed == 0 ? 1 : nextSeed,
            sliders: sliderValues(from: expressed)
        )
    }

    /// Expresses a 36-byte phenotype vector from maternal & paternal alleles using Phase 29 dominance rules.
    public static func expressVector(maternal: [UInt8], paternal: [UInt8]) -> [UInt8] {
        var out = [UInt8](repeating: 128, count: GeneIndex.count)
        guard maternal.count == GeneIndex.count, paternal.count == GeneIndex.count else { return out }
        for gene in GeneIndex.allCases {
            out[gene.rawValue] = CharacterGeneTable.express(
                maternal: maternal[gene.rawValue],
                paternal: paternal[gene.rawValue],
                gene: gene
            )
        }
        return out
    }

    /// Reads the 17 designer slider values (0...255) from a 36-gene expressed vector.
    public static func sliderValues(from expressed: [UInt8]) -> [String: Int] {
        var dict: [String: Int] = [:]
        guard expressed.count == GeneIndex.count else { return dict }
        for slider in CustomLooksSlider.allCases {
            dict[slider.rawValue] = Int(expressed[slider.geneIndex.rawValue])
        }
        return dict
    }

    /// Applies designer slider overrides (0...255) onto maternal & paternal allele arrays,
    /// keeping both alleles aligned on edited loci so the live 3D portrait reflects every slider immediately.
    public static func applyingSliders(
        _ overrides: [String: Int],
        toMaternal maternal: [UInt8],
        paternal: [UInt8]
    ) -> (maternal: [UInt8], paternal: [UInt8], expressed: [UInt8]) {
        var m = maternal.count == GeneIndex.count ? maternal : [UInt8](repeating: 128, count: GeneIndex.count)
        var p = paternal.count == GeneIndex.count ? paternal : [UInt8](repeating: 128, count: GeneIndex.count)
        for (key, rawVal) in overrides {
            guard let slider = CustomLooksSlider(rawValue: key) else { continue }
            let clamped = UInt8(max(0, min(255, rawVal)))
            let idx = slider.geneIndex.rawValue
            m[idx] = clamped
            p[idx] = clamped
        }
        return (m, p, expressVector(maternal: m, paternal: p))
    }

    /// Builds a dictionary compatible with `Portrait3D.gd` so the Custom Nation Designer
    /// renders the ruler or heir live in full-body 3D as genes, age, sex, or rank change.
    public static func portraitPreviewPayload(
        character: CustomCharacterDesign,
        cultureKey: String,
        religion: Religion,
        rank: GovernmentRank,
        isHeir: Bool,
        in world: World
    ) -> [String: Any] {
        let cultureID = world.cultures.id(forKey: cultureKey) ?? CultureID(0)
        let cultureFamily = cultureID.index < world.cultures.count ? world.cultures.family[cultureID.index] : "western"
        let pair = character.resolvedGenes(cultureFamily: cultureFamily)
        let expressed = expressVector(maternal: pair.maternal, paternal: pair.paternal)
        let effectiveWeight = Int(expressed[GeneIndex.weightPropensity.rawValue])
        let age = isHeir ? max(0, min(40, character.age)) : max(16, min(70, character.age))
        let portraitRank: String
        if isHeir {
            portraitRank = age < 16 ? "child" : "courtier"
        } else {
            switch rank {
            case .empire: portraitRank = "emperor"
            case .kingdom: portraitRank = "king"
            case .duchy: portraitRank = "duke"
            }
        }
        return [
            "key": "custom_preview_\(isHeir ? "heir" : "ruler")_\(character.geneSeed)",
            "characterIndex": isHeir ? -2 : -1,
            "age": age,
            "female": character.isFemale,
            "cultureFamily": cultureFamily,
            "religionFamily": religion.family.rawValue,
            "courtTag": "C01",
            "portraitRank": portraitRank,
            "effectiveWeight": effectiveWeight,
            "scarLevel": 0,
            "hasEyePatch": false,
            "isMourning": false,
            "isIll": false,
            "isPrisoner": false,
            "isExile": false,
            "genes": expressed.map { Int($0) },
            "sliders": sliderValues(from: expressed),
            "maternalGenes": pair.maternal.map { Int($0) },
            "paternalGenes": pair.paternal.map { Int($0) }
        ]
    }
}
