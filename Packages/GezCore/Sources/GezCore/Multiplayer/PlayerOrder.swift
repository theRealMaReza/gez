/// Phase 19: every change a player makes to the game is an order.
///
/// In a single-player game an order runs at once. In a multiplayer game it
/// travels to every computer and runs on the same step of the same game day
/// everywhere (lockstep), so all copies of the world stay identical. Orders
/// carry plain numbers (indices, not object references) and never depend on
/// what a player has selected on screen, so any computer can run them.
public enum PlayerOrder: Codable, Equatable, Sendable {
    // Provinces, buildings, levies
    case build(building: Int, province: Int)
    case raiseLevies(province: Int)
    case raiseAllLevies
    case disbandAllLevies
    case grantProvince(province: Int, character: Int)
    case revokeProvince(province: Int)

    // Armies
    case moveArmy(army: Int, province: Int)
    case splitArmy(army: Int)
    case mergeArmies(army: Int)
    case disbandArmy(army: Int)
    /// character -1 removes the commander.
    case assignCommander(army: Int, character: Int)
    case recruitProfessional(unit: Int, province: Int)
    case hireMercenary(unit: Int, province: Int)
    case assaultFort(province: Int)

    // Navies
    case buildShip(ship: Int, province: Int)
    /// character -1 removes the admiral.
    case assignAdmiral(fleet: Int, character: Int)
    case mergeFleets(fleet: Int)
    case splitFleet(fleet: Int)
    case moveFleet(fleet: Int, sea: Int)
    case dockFleet(fleet: Int, port: Int)
    case blockadeFleet(fleet: Int, sea: Int)
    case transportAndLand(fleet: Int, province: Int)
    case embarkArmy(army: Int, fleet: Int)
    /// province -1 lands at the fleet's own port.
    case disembarkArmy(army: Int, province: Int)

    // Treasury and trade
    case setTax(taxClass: Int, level: Double)
    case borrow(bank: Int, amount: Double)
    /// The loan's bank and principal guard against the list changing
    /// between issuing and running the order.
    case repayLoan(loan: Int, bank: Int, principal: Double)
    case debaseOnce
    case setDebasing(on: Bool)
    case createTradeRoute(good: Int, from: Int, to: Int, volume: Double)
    case cancelTradeRoute(route: Int, good: Int, from: Int, to: Int)
    /// Share (0–100) of trade capacity the game manages; mode 0 profit, 1 shortages.
    case setTradeAutomation(percent: Int, mode: Int)
    case setTollPolicy(key: String)
    case toggleEmbargo(country: Int)

    // Court and government
    /// character -1 leaves the seat empty.
    case appointCouncil(seat: Int, character: Int)
    case appointNewcomer(seat: Int)
    case proposeMarriage(family: Int, candidate: Int)
    case raiseStability
    case changeLaw(area: Int, option: Int)
    case changeCourtLanguage(language: Int)
    case grantPrivilege(privilege: Int)
    case revokePrivilege(privilege: Int)
    case adoptReform(option: Int)

    // Faith, culture, technology
    case sendMissionary(province: Int)
    case recallMissionary(province: Int)
    case resolveHussiteQuestion(choice: String)
    case adoptReformationReligion(religion: String)
    case acceptCulture(culture: Int)
    case revokeCulture(culture: Int)
    case setTechFocus(focus: String)
    case embraceInstitution(index: Int)

    // Plague and rebels
    case setQuarantine(province: Int, on: Bool)
    case setCordon(province: Int, on: Bool)
    case concedeToRebels(faction: Int)
    case sendTroopsAgainstRebels(faction: Int)
    case lowerPeasantTaxes

    // Events, rulings, missions
    case chooseEventOption(instance: Int, option: Int)
    case enactHREReform
    case proclaimFormable(id: String)
    case completeMission(key: String)

    // Diplomacy and war
    case toggleAlliance(country: Int)
    case toggleGuarantee(country: Int)
    case toggleNonAggression(country: Int)
    case toggleMilitaryAccess(country: Int)
    case improveRelations(country: Int)
    case fabricateClaim(province: Int)
    case recallDiplomat(mission: Int)
    /// callAllies: the player's allies to call to arms at once (country indices).
    case declareWar(target: Int, casusBelli: Int, breakTruce: Bool, callAllies: [Int])
    case callAllyToWar(ally: Int, war: String)
    case answerCallToArms(war: String, accept: Bool)
    case interveneInWar(war: String, side: Int)
    case unlockAgeBonus(index: Int)
    /// target: the enemy to make peace with (-1: the enemy war leader). Phase 22:
    /// a war leader may pick any enemy (separate peace); humiliate and
    /// changeReligion are the new demands.
    case proposePeace(war: String, target: Int, provinces: [Int], indemnity: Double, reparations: Bool,
                      subjectMode: Int, release: [Int], annul: [Int], humiliate: Bool, changeReligion: Bool)
    case respondToPeace(war: String, accept: Bool)

    // Plots and intrigue (Phase 23)
    case startPlot(kind: String, target: Int, targetCountry: Int)
    case abandonPlot(plotID: Int)
    case invitePlotHelper(plotID: Int, helper: Int, bribe: Bool, useHook: Bool)
    /// targetCountry -1 puts the Spymaster on home defense.
    case setSpymasterDig(targetCountry: Int)
    /// plotID -1 when unused (demand_gold, abandon_plot).
    case useHook(hookID: Int, use: String, plotID: Int)
    case resolvePlotDiscovery(discoveryID: Int, punishment: String)

    // Spies and espionage (Phase 24)
    case startSpyNetwork(targetCountry: Int)
    case stopSpyNetwork(targetCountry: Int)
    /// province: -1 to auto-pick; techTrack: -1 to auto-pick (0=ADM, 1=DIP, 2=MIL).
    case performSpyAction(action: String, targetCountry: Int, province: Int, techTrack: Int)

    // Battles fought by hand (Phase 19 part 7)
    /// Auto-resolve the player's pending field battle.
    case autoResolveBattle(battle: String)
    /// Fight the pending field battle by hand.
    case leadBattle(battle: String)
    /// One step of a hand-fought battle, at battle tick `tick`.
    case battleAction(battle: String, tick: Int, action: BattleAction)
    /// The hand-fought battle ended at battle tick `tick`; write it back.
    case finishBattle(battle: String, tick: Int)
    /// The host's time limit ran out: the player's side retreats.
    case battleTimeout(battle: String)

    /// A short name for logs and the desync report.
    public var name: String {
        let text = String(describing: self)
        return String(text.prefix { $0 != "(" })
    }
}

/// What a player did inside a hand-fought battle, recorded so every other
/// computer can replay the battle exactly (the battle is deterministic).
public enum BattleAction: Codable, Equatable, Sendable {
    case deploy(unit: Int, x: Double, y: Double, facing: Double)
    case start
    case move(units: [Int], x: Double, y: Double)
    case path(units: [Int], points: [TacticalPoint])
    case frontline(units: [Int], start: TacticalPoint, end: TacticalPoint)
    case attack(units: [Int], target: Int)
    case formation(units: [Int], key: String)
    case stance(units: [Int], key: String)
    case retreat(units: [Int])
    case siegeEquipment(units: [Int], key: String)
    case attackStructure(units: [Int], structure: Int)
    /// Only advances the battle clock to `tick` (keeps watchers in step).
    case wait
}

/// What running an order did, for the screens.
public struct OrderResult: Sendable, Equatable {
    public var ok: Bool
    public var reason: String
    /// A new army or fleet index, a war ID's number, or -1.
    public var value: Int
    /// Ducats gained (debasing), peace cost, or 0.
    public var amount: Double
    /// Text form of an assault result or war ID.
    public var text: String
    /// True when the order was sent to the other players and will run on a
    /// later step (multiplayer); `ok` is then only the local guess.
    public var pending: Bool

    public init(ok: Bool, reason: String = "", value: Int = -1, amount: Double = 0, text: String = "", pending: Bool = false) {
        self.ok = ok
        self.reason = reason
        self.value = value
        self.amount = amount
        self.text = text
        self.pending = pending
    }

    public static let done = OrderResult(ok: true)
    public static func refused(_ reason: String) -> OrderResult { OrderResult(ok: false, reason: reason) }
    public static let queued = OrderResult(ok: true, pending: true)
}
