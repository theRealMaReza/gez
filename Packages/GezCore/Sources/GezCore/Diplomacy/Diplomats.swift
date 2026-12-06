import Foundation

/// Task assigned to an active diplomat (Phase 20.9, EU4 style).
public enum DiplomatTask: Sendable, Equatable, Codable {
    case fabricateClaim(province: ProvinceID, targetCountry: CountryID)
    case improveRelations(targetCountry: CountryID)

    /// The foreign country targeted by this task.
    public var targetCountry: CountryID {
        switch self {
        case .fabricateClaim(_, let targetCountry):
            return targetCountry
        case .improveRelations(let targetCountry):
            return targetCountry
        }
    }

    /// Target province if this task targets a specific province.
    public var targetProvince: ProvinceID? {
        switch self {
        case .fabricateClaim(let province, _):
            return province
        case .improveRelations:
            return nil
        }
    }
}

/// Lifecycle phase of a diplomat mission.
public enum DiplomatPhase: String, Sendable, Equatable, Codable {
    /// En route to the target court or province.
    case travelingOut = "traveling_out"
    /// Stationed at the target, performing the assigned task.
    case working
    /// Travelling back home (after finishing, being caught, or being recalled).
    case returning
}

/// An active diplomat dispatched by a country on a diplomatic mission.
public struct DiplomatMission: Sendable, Identifiable, Equatable, Codable {
    public var id: Int
    public var sender: CountryID
    public var task: DiplomatTask
    public var phase: DiplomatPhase
    public var startDate: GameDate
    /// Date the diplomat arrives at the target (when `.travelingOut`) or back home (when `.returning`).
    public var arrivalDate: GameDate
    /// One-way travel duration in days (based on geographic distance).
    public var travelDays: Int
    /// Days of active work completed (used by `.fabricateClaim`).
    public var workDaysElapsed: Int
    /// Total work days required to finish (used by `.fabricateClaim`).
    public var workDaysRequired: Int
    /// Cumulative opinion added so far (used by `.improveRelations`).
    public var improvedAmount: Int

    public init(
        id: Int,
        sender: CountryID,
        task: DiplomatTask,
        phase: DiplomatPhase,
        startDate: GameDate,
        arrivalDate: GameDate,
        travelDays: Int,
        workDaysElapsed: Int = 0,
        workDaysRequired: Int = 0,
        improvedAmount: Int = 0
    ) {
        self.id = id
        self.sender = sender
        self.task = task
        self.phase = phase
        self.startDate = startDate
        self.arrivalDate = arrivalDate
        self.travelDays = travelDays
        self.workDaysElapsed = workDaysElapsed
        self.workDaysRequired = workDaysRequired
        self.improvedAmount = improvedAmount
    }

    /// Completion progress in 0.0...1.0 for `.fabricateClaim`.
    public var progress: Double {
        guard workDaysRequired > 0 else { return 0.0 }
        return min(1.0, max(0.0, Double(workDaysElapsed) / Double(workDaysRequired)))
    }
}

/// Components explaining a country's diplomat cap (for UI breakdowns).
public struct DiplomatCapacityComponents: Sendable, Equatable {
    public let base: Int
    public let chancellorBonus: Int
    public let missionBonus: Int
    public let greatPowerBonus: Int
    public let ageBonus: Int
    public let total: Int

    public init(base: Int, chancellorBonus: Int, missionBonus: Int = 0, greatPowerBonus: Int = 0, ageBonus: Int = 0, total: Int) {
        self.base = base
        self.chancellorBonus = chancellorBonus
        self.missionBonus = missionBonus
        self.greatPowerBonus = greatPowerBonus
        self.ageBonus = ageBonus
        self.total = total
    }
}

/// Validation result for starting a `Fabricate Claim` mission.
public enum FabricateClaimValidation: Sendable, Equatable {
    case valid(travelDays: Int, workDays: Int)
    case invalid(reason: String)

    public var isValid: Bool {
        if case .valid = self { return true }
        return false
    }
}

/// Validation result for starting an `Improve Relations` mission.
public enum ImproveRelationsValidation: Sendable, Equatable {
    case valid(travelDays: Int)
    case invalid(reason: String)

    public var isValid: Bool {
        if case .valid = self { return true }
        return false
    }
}

/// Rules, calculations, and actions for diplomats and fabricated claims (Phase 20.9).
public enum DiplomatRules {
    /// Every country starts with 2 diplomats.
    public static let baseDiplomats = 2
    /// Chancellor diplomacy skill required for the +1 diplomat bonus.
    public static let chancellorBonusSkillThreshold = 12
    /// One-way travel bounds in days (a few days to a few weeks).
    public static let minTravelDays = 4
    public static let maxTravelDays = 45
    /// Base claim fabrication work time (12 months).
    public static let baseFabricateDays = 365
    /// Duration of a fabricated claim in years.
    public static let fabricatedClaimDurationYears = 25
    /// Monthly discovery chance bounds (1% to 2%).
    public static let baseMonthlyDiscoveryChance = 0.015
    public static let minMonthlyDiscoveryChance = 0.01
    public static let maxMonthlyDiscoveryChance = 0.02
    /// Penalties when a fabricating diplomat is caught.
    public static let caughtOpinionPenalty = -20
    public static let caughtPrestigePenalty = 5.0
    /// Monthly opinion gain while improving relations.
    public static let baseImproveRelationsPerMonth = 2
    public static let maxImproveRelationsPerMission = 100

    /// Deterministic equirectangular distance in degrees between two map points.
    public static func distanceDegrees(from a: GeoPoint, to b: GeoPoint) -> Double {
        let dLat = b.latitude - a.latitude
        let midLatRad = ((a.latitude + b.latitude) * 0.5) * (DetMath.pi / 180.0)
        let cosLat = max(0.15, abs(DetMath.cos(midLatRad)))
        let dLon = (b.longitude - a.longitude) * cosLat
        return (dLat * dLat + dLon * dLon).squareRoot()
    }

    /// Reference point for a country (its capital, or first owned province).
    public static func countryLocation(_ country: CountryID, in world: World) -> GeoPoint? {
        guard country.index >= 0 && country.index < world.countries.count else { return nil }
        if let cap = world.countries.capital[country.index], cap.index < world.provinces.count {
            return world.provinces.location[cap.index]
        }
        if let first = world.provinces.ids.first(where: { world.provinces.owner[$0.index] == country }) {
            return world.provinces.location[first.index]
        }
        return nil
    }

    /// Travel time in days from `sender` to `targetPoint`.
    public static func travelDays(from sender: CountryID, to targetPoint: GeoPoint, in world: World) -> Int {
        guard let origin = countryLocation(sender, in: world) else { return minTravelDays }
        let dist = distanceDegrees(from: origin, to: targetPoint)
        let raw = Int((4.0 + dist * 1.2).rounded())
        return max(minTravelDays, min(maxTravelDays, raw))
    }

    /// Travel time in days from `sender` to `province`.
    public static func travelDays(from sender: CountryID, to province: ProvinceID, in world: World) -> Int {
        guard province.index >= 0 && province.index < world.provinces.count else { return minTravelDays }
        return travelDays(from: sender, to: world.provinces.location[province.index], in: world)
    }

    /// Travel time in days from `sender` to `targetCountry`.
    public static func travelDays(from sender: CountryID, toCountry targetCountry: CountryID, in world: World) -> Int {
        guard let targetPoint = countryLocation(targetCountry, in: world) else { return minTravelDays }
        return travelDays(from: sender, to: targetPoint, in: world)
    }

    /// Required work days to fabricate a claim on `province` from `sender`.
    /// Base 365 days (12 months), longer for rich (high development) or distant provinces.
    public static func fabricateWorkDays(from sender: CountryID, on province: ProvinceID, in world: World) -> Int {
        guard province.index >= 0 && province.index < world.provinces.count else { return baseFabricateDays }
        let dev = world.provinces.development[province.index]
        let richExtra = max(0, dev - 3) * 15
        let distExtra: Int
        if let origin = countryLocation(sender, in: world) {
            let dist = distanceDegrees(from: origin, to: world.provinces.location[province.index])
            distExtra = min(120, max(0, Int(((dist - 5.0) * 3.0).rounded())))
        } else {
            distExtra = 0
        }
        let spyMult: Double
        if let owner = world.provinces.owner[province.index] {
            spyMult = SpySystem.claimSpeedMultiplier(in: world, from: sender, on: owner)
        } else {
            spyMult = 1.0
        }
        let raw = Double(baseFabricateDays + richExtra + distExtra) * world.ages.claimFabricateMultiplier() * spyMult
        return max(30, Int(raw.rounded()))
    }

    /// Monthly probability (0.01 ... 0.02) of a fabricating diplomat being caught.
    public static func monthlyDiscoveryChance(
        sender: CountryID,
        target: CountryID,
        in world: World
    ) -> Double {
        var chanDip = 10
        if sender.index < world.countries.count,
           let chanID = world.countries.council[sender.index][CouncilSeat.chancellor.rawValue],
           chanID.index < world.people.characters.count {
            chanDip = world.people.characters.skills[chanID.index][Skill.diplomacy.rawValue]
        }
        var targetIntrigue = 10
        if target.index < world.countries.count,
           let rulerID = world.countries.ruler[target.index],
           rulerID.index < world.people.characters.count {
            targetIntrigue = world.people.characters.skills[rulerID.index][Skill.intrigue.rawValue]
        }
        let adjusted = baseMonthlyDiscoveryChance
            - Double(chanDip - 10) * 0.0005
            + Double(targetIntrigue - 10) * 0.0005
        return max(minMonthlyDiscoveryChance, min(maxMonthlyDiscoveryChance, adjusted))
    }

    /// Monthly opinion gain while a diplomat is improving relations.
    public static func monthlyImproveRelationsGain(for sender: CountryID, in world: World) -> Int {
        var bonus = 0
        if sender.index < world.countries.count {
            if let rulerID = world.countries.ruler[sender.index],
               rulerID.index < world.people.characters.count,
               world.people.characters.skills[rulerID.index][Skill.diplomacy.rawValue] >= 12 {
                bonus = 1
            } else if let chanID = world.countries.council[sender.index][CouncilSeat.chancellor.rawValue],
                      chanID.index < world.people.characters.count,
                      world.people.characters.skills[chanID.index][Skill.diplomacy.rawValue] >= 12 {
                bonus = 1
            }
        }
        return baseImproveRelationsPerMonth + bonus
    }

    /// True if `province` borders `sender` or any of `sender`'s subjects,
    /// OR is a coastal province in or adjacent to a sea zone bordering `sender`'s (or subjects') coast.
    public static func isReachableForClaim(
        by sender: CountryID,
        province: ProvinceID,
        in world: World
    ) -> Bool {
        guard province.index >= 0 && province.index < world.provinces.count else { return false }

        // Helper: owned by sender or one of sender's subjects.
        func isSenderOrSubject(_ owner: CountryID?) -> Bool {
            guard let o = owner else { return false }
            if o == sender { return true }
            return o.index < world.countries.count && world.countries.overlord[o.index] == sender
        }

        // 1. Direct land or strait neighbor owned by sender or sender's subject.
        for n in world.provinces.neighbors[province.index] {
            if isSenderOrSubject(world.provinces.owner[n.index]) {
                return true
            }
        }

        // 2. Coastal province reachable by sea: in or next to a sea zone bordering sender's (or subjects') coast.
        guard world.hasSeaAccess(province),
              province.index < world.provinceSeas.count,
              !world.provinceSeas[province.index].isEmpty else {
            return false
        }

        var targetSeas = Set<SeaZoneID>()
        for sz in world.provinceSeas[province.index] {
            targetSeas.insert(sz)
            if sz.index < world.seaZones.neighbors.count {
                for adj in world.seaZones.neighbors[sz.index] {
                    targetSeas.insert(adj)
                }
            }
        }

        for sz in targetSeas {
            guard sz.index < world.seaZones.coast.count else { continue }
            for coastalProv in world.seaZones.coast[sz.index] {
                if isSenderOrSubject(world.provinces.owner[coastalProv.index]) {
                    return true
                }
            }
        }

        return false
    }

    /// Validates whether `sender` can dispatch a diplomat to fabricate a claim on `province`.
    public static func validateFabricateClaim(
        by sender: CountryID,
        on province: ProvinceID,
        in world: World
    ) -> FabricateClaimValidation {
        guard sender.index >= 0 && sender.index < world.countries.count else {
            return .invalid(reason: "Invalid country.")
        }
        guard province.index >= 0 && province.index < world.provinces.count else {
            return .invalid(reason: "Invalid province.")
        }
        guard let owner = world.provinces.owner[province.index] else {
            return .invalid(reason: "Province has no owner.")
        }
        if owner == sender {
            return .invalid(reason: "Cannot fabricate a claim on your own province.")
        }
        if world.countries.overlord[owner.index] == sender {
            return .invalid(reason: "Cannot fabricate a claim on a subject's province.")
        }
        if world.countries.overlord[sender.index] == owner {
            return .invalid(reason: "Cannot fabricate a claim on your overlord's province.")
        }
        if world.diplomacy.areAllies(sender, owner) {
            return .invalid(reason: "Cannot fabricate a claim on an ally's province.")
        }
        if world.diplomacy.isAtWar(sender, owner) {
            return .invalid(reason: "Cannot fabricate a claim while at war with \(world.countries.name[owner.index]).")
        }
        if world.provinces.cores[province.index].contains(sender) {
            return .invalid(reason: "You already have a core on this province.")
        }
        if world.provinces.claims[province.index].contains(sender) {
            return .invalid(reason: "You already have a claim on this province.")
        }
        if world.diplomacy.isFabricatingClaim(by: sender, on: province) {
            return .invalid(reason: "A diplomat is already fabricating a claim here.")
        }
        if !isReachableForClaim(by: sender, province: province, in: world) {
            return .invalid(reason: "Province must border you or your subjects, or be within sea reach.")
        }
        if world.diplomacy.availableDiplomats(for: sender, in: world) <= 0 {
            return .invalid(reason: "No free diplomats available.")
        }
        let travel = travelDays(from: sender, to: province, in: world)
        let work = fabricateWorkDays(from: sender, on: province, in: world)
        return .valid(travelDays: travel, workDays: work)
    }

    /// Validates whether `sender` can dispatch a diplomat to improve relations with `target`.
    public static func validateImproveRelations(
        by sender: CountryID,
        with target: CountryID,
        in world: World
    ) -> ImproveRelationsValidation {
        guard sender.index >= 0 && sender.index < world.countries.count,
              target.index >= 0 && target.index < world.countries.count else {
            return .invalid(reason: "Invalid country.")
        }
        if sender == target {
            return .invalid(reason: "Cannot improve relations with yourself.")
        }
        if world.diplomacy.isAtWar(sender, target) {
            return .invalid(reason: "Cannot improve relations while at war.")
        }
        if world.diplomacy.opinion(of: sender, by: target) >= 100 {
            return .invalid(reason: "Relations are already at maximum (+100).")
        }
        if world.diplomacy.isImprovingRelations(by: sender, with: target) {
            return .invalid(reason: "A diplomat is already improving relations there.")
        }
        if world.diplomacy.availableDiplomats(for: sender, in: world) <= 0 {
            return .invalid(reason: "No free diplomats available.")
        }
        let travel = travelDays(from: sender, toCountry: target, in: world)
        return .valid(travelDays: travel)
    }
}
