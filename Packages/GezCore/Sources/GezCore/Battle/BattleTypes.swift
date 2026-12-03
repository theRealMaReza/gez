import Foundation

/// A point in tactical battlefield coordinates (meters / world units).
public struct TacticalPoint: Sendable, Equatable, Codable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }

    public func distanceSquared(to other: TacticalPoint) -> Double {
        let dx = x - other.x
        let dy = y - other.y
        return dx * dx + dy * dy
    }

    public func distance(to other: TacticalPoint) -> Double {
        sqrt(distanceSquared(to: other))
    }
}

/// Axis-aligned rectangle in tactical battlefield coordinates.
public struct TacticalRect: Sendable, Equatable, Codable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public var minX: Double { x }
    public var maxX: Double { x + width }
    public var minY: Double { y }
    public var maxY: Double { y + height }
    public var centerX: Double { x + width * 0.5 }
    public var centerY: Double { y + height * 0.5 }

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    public func contains(_ px: Double, _ py: Double) -> Bool {
        px >= minX && px <= maxX && py >= minY && py <= maxY
    }

    public func clamped(_ px: Double, _ py: Double, margin: Double = 0.0) -> TacticalPoint {
        let loX = min(maxX, minX + margin)
        let hiX = max(minX, maxX - margin)
        let loY = min(maxY, minY + margin)
        let hiY = max(minY, maxY - margin)
        return TacticalPoint(
            x: max(loX, min(hiX, px)),
            y: max(loY, min(hiY, py))
        )
    }
}

/// Which side of a tactical engagement a participant belongs to.
public enum BattleSide: Int, CaseIterable, Sendable, Codable {
    case attacker = 0
    case defender = 1

    public var opposite: BattleSide {
        self == .attacker ? .defender : .attacker
    }
}

/// Field engagement vs siege storm assault.
public enum BattleKind: Sendable, Equatable, Codable {
    case field
    case assault(fortLevel: Int, existingBreach: Bool)

    public var isAssault: Bool {
        if case .assault = self { return true }
        return false
    }
}

/// Lifecycle phase of an interactive tactical battle.
public enum BattleControlPhase: String, CaseIterable, Sendable, Codable {
    case deployment
    case active
    case ended
}

/// Real-time speed multiplier for the tactical battle simulation.
public enum BattleSpeed: Int, CaseIterable, Sendable, Codable {
    case paused = 0
    case half = 1
    case normal = 2
    case fast = 3

    public var multiplier: Double {
        switch self {
        case .paused: return 0.0
        case .half: return 0.5
        case .normal: return 1.0
        case .fast: return 2.0
        }
    }

    public var label: String {
        switch self {
        case .paused: return "Pause"
        case .half: return "0.5x"
        case .normal: return "1x"
        case .fast: return "2x"
        }
    }
}

/// Tactical unit formations matching historic 15th-century doctrines.
public enum BattleFormation: String, CaseIterable, Sendable, Codable {
    case line
    case column
    case wedge
    case square
    case wagonLaager
    case skirmish

    public var displayName: String {
        switch self {
        case .line: return "Line"
        case .column: return "Column"
        case .wedge: return "Wedge"
        case .square: return "Square"
        case .wagonLaager: return "Wagon-Laager"
        case .skirmish: return "Skirmish"
        }
    }
}

/// Unit behavioral stances.
public enum BattleStance: String, CaseIterable, Sendable, Codable {
    case hold
    case advance
    case charge
    case volley
    case holdFire
    case retreat

    public var displayName: String {
        switch self {
        case .hold: return "Hold"
        case .advance: return "Advance"
        case .charge: return "Charge"
        case .volley: return "Volley"
        case .holdFire: return "Hold Fire"
        case .retreat: return "Retreat"
        }
    }
}

/// Explicit UI order tools for touch/Apple Pencil/mouse compatibility.
public enum BattleOrderTool: String, CaseIterable, Sendable, Codable {
    case select
    case move
    case attack
    case drawPath
    case dragFrontline
}

/// Siege equipment assigned to an attacking infantry regiment during fort assaults.
public enum SiegeEquipmentKind: String, CaseIterable, Sendable, Codable {
    case none
    case ladders
    case ram
}

/// Fortified structures generated for siege assaults (Part C).
public enum FortStructureKind: String, CaseIterable, Sendable, Codable {
    case wall
    case tower
    case gate
    case keep
}

/// Structural piece of a fort on a tactical assault battlefield.
public struct FortStructure: Sendable, Equatable, Codable {
    public var id: Int
    public var kind: FortStructureKind
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double
    public var hp: Double
    public var maxHp: Double
    public var breached: Bool
    public var elevation: Double

    public var rect: TacticalRect {
        TacticalRect(x: x - width * 0.5, y: y - height * 0.5, width: width, height: height)
    }

    public init(
        id: Int,
        kind: FortStructureKind,
        x: Double,
        y: Double,
        width: Double,
        height: Double,
        hp: Double,
        maxHp: Double,
        breached: Bool = false,
        elevation: Double = 10.0
    ) {
        self.id = id
        self.kind = kind
        self.x = x
        self.y = y
        self.width = width
        self.height = height
        self.hp = hp
        self.maxHp = maxHp
        self.breached = breached
        self.elevation = elevation
    }
}

/// Post-battle or mid-battle commander fate.
public enum CommanderFate: String, Sendable, Codable {
    case active
    case wounded
    case killed
    case captured
}

/// Summary of an army commander participating in a tactical battle.
public struct BattleCommanderInfo: Sendable, Equatable, Codable {
    public var characterID: CharacterID?
    public var name: String
    public var martial: Int
    public var country: CountryID
    public var armyID: ArmyID?
    public var fate: CommanderFate

    public init(
        characterID: CharacterID?,
        name: String,
        martial: Int,
        country: CountryID,
        armyID: ArmyID?,
        fate: CommanderFate = .active
    ) {
        self.characterID = characterID
        self.name = name
        self.martial = martial
        self.country = country
        self.armyID = armyID
        self.fate = fate
    }
}

/// Distinguishes field battle encounters vs player-requested fort storm assaults.
public enum PendingBattleKind: Sendable, Equatable, Codable {
    case field(battleID: String)
    case assault(province: ProvinceID)
}

/// Choice prompt presented when the player can either Lead Battle in Person or Auto-Resolve.
public struct PendingBattlePrompt: Sendable, Equatable {
    public let id: String
    public let kind: PendingBattleKind
    public let province: ProvinceID
    public let provinceName: String
    public let terrain: Terrain
    public let isRiverCrossing: Bool
    public let attackerCountry: CountryID
    public let defenderCountry: CountryID
    public let attackerName: String
    public let defenderName: String
    public let attackerTag: String
    public let defenderTag: String
    public let attackerMen: Int
    public let defenderMen: Int
    public let attackerCommanderName: String
    public let attackerCommanderMartial: Int
    public let defenderCommanderName: String
    public let defenderCommanderMartial: Int
    public let playerSide: BattleSide
    public let fortLevel: Int
    public let breached: Bool
    public let attackerAmbushed: Bool
    public let frontlineWidth: Int
    public let attackerFrontRegiments: Int
    public let defenderFrontRegiments: Int
    public let flankingPreview: String
    public let oddsSummary: String

    public init(
        id: String,
        kind: PendingBattleKind,
        province: ProvinceID,
        provinceName: String,
        terrain: Terrain,
        isRiverCrossing: Bool,
        attackerCountry: CountryID,
        defenderCountry: CountryID,
        attackerName: String,
        defenderName: String,
        attackerTag: String,
        defenderTag: String,
        attackerMen: Int,
        defenderMen: Int,
        attackerCommanderName: String,
        attackerCommanderMartial: Int,
        defenderCommanderName: String,
        defenderCommanderMartial: Int,
        playerSide: BattleSide,
        fortLevel: Int,
        breached: Bool,
        attackerAmbushed: Bool,
        frontlineWidth: Int = 12,
        attackerFrontRegiments: Int = 0,
        defenderFrontRegiments: Int = 0,
        flankingPreview: String = "",
        oddsSummary: String = ""
    ) {
        self.id = id
        self.kind = kind
        self.province = province
        self.provinceName = provinceName
        self.terrain = terrain
        self.isRiverCrossing = isRiverCrossing
        self.attackerCountry = attackerCountry
        self.defenderCountry = defenderCountry
        self.attackerName = attackerName
        self.defenderName = defenderName
        self.attackerTag = attackerTag
        self.defenderTag = defenderTag
        self.attackerMen = attackerMen
        self.defenderMen = defenderMen
        self.attackerCommanderName = attackerCommanderName
        self.attackerCommanderMartial = attackerCommanderMartial
        self.defenderCommanderName = defenderCommanderName
        self.defenderCommanderMartial = defenderCommanderMartial
        self.playerSide = playerSide
        self.fortLevel = fortLevel
        self.breached = breached
        self.attackerAmbushed = attackerAmbushed
        self.frontlineWidth = frontlineWidth
        self.attackerFrontRegiments = attackerFrontRegiments
        self.defenderFrontRegiments = defenderFrontRegiments
        self.flankingPreview = flankingPreview
        self.oddsSummary = oddsSummary
    }

    public var isAssault: Bool {
        if case .assault = kind { return true }
        return false
    }
}

/// Summary of a finished tactical battle or siege assault written back to the campaign World.
public struct TacticalBattleResult: Sendable, Equatable, Codable {
    public let province: ProvinceID
    public let provinceName: String
    public let isAssault: Bool
    public let winner: BattleSide
    public let winnerCountry: CountryID
    public let winnerName: String
    public let attackerCountry: CountryID
    public let defenderCountry: CountryID
    public let attackerName: String
    public let defenderName: String
    public let attackerInitialMen: Int
    public let attackerSurvivors: Int
    public let attackerLosses: Int
    public let defenderInitialMen: Int
    public let defenderSurvivors: Int
    public let defenderLosses: Int
    public let wasStackwipe: Bool
    public let fortCaptured: Bool
    public let newBreachCreated: Bool
    public let remainingGarrison: Int
    public let warScoreDelta: Double
    public let elapsedSeconds: Double
    public let attackerCommanderName: String
    public let attackerCommanderFate: CommanderFate
    public let defenderCommanderName: String
    public let defenderCommanderFate: CommanderFate
    public let destroyedNoRetreat: Bool
    public let surrenderedUnitsLost: Int

    public init(
        province: ProvinceID,
        provinceName: String,
        isAssault: Bool,
        winner: BattleSide,
        winnerCountry: CountryID,
        winnerName: String,
        attackerCountry: CountryID,
        defenderCountry: CountryID,
        attackerName: String,
        defenderName: String,
        attackerInitialMen: Int,
        attackerSurvivors: Int,
        attackerLosses: Int,
        defenderInitialMen: Int,
        defenderSurvivors: Int,
        defenderLosses: Int,
        wasStackwipe: Bool,
        fortCaptured: Bool,
        newBreachCreated: Bool,
        remainingGarrison: Int,
        warScoreDelta: Double,
        elapsedSeconds: Double,
        attackerCommanderName: String,
        attackerCommanderFate: CommanderFate,
        defenderCommanderName: String,
        defenderCommanderFate: CommanderFate,
        destroyedNoRetreat: Bool = false,
        surrenderedUnitsLost: Int = 0
    ) {
        self.province = province
        self.provinceName = provinceName
        self.isAssault = isAssault
        self.winner = winner
        self.winnerCountry = winnerCountry
        self.winnerName = winnerName
        self.attackerCountry = attackerCountry
        self.defenderCountry = defenderCountry
        self.attackerName = attackerName
        self.defenderName = defenderName
        self.attackerInitialMen = attackerInitialMen
        self.attackerSurvivors = attackerSurvivors
        self.attackerLosses = attackerLosses
        self.defenderInitialMen = defenderInitialMen
        self.defenderSurvivors = defenderSurvivors
        self.defenderLosses = defenderLosses
        self.wasStackwipe = wasStackwipe
        self.fortCaptured = fortCaptured
        self.newBreachCreated = newBreachCreated
        self.remainingGarrison = remainingGarrison
        self.warScoreDelta = warScoreDelta
        self.elapsedSeconds = elapsedSeconds
        self.attackerCommanderName = attackerCommanderName
        self.attackerCommanderFate = attackerCommanderFate
        self.defenderCommanderName = defenderCommanderName
        self.defenderCommanderFate = defenderCommanderFate
        self.destroyedNoRetreat = destroyedNoRetreat
        self.surrenderedUnitsLost = surrenderedUnitsLost
    }
}
