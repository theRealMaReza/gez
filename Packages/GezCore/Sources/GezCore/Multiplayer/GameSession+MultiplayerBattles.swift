import Foundation

/// Phase 19 part 7: battles a player fights by hand in a multiplayer game.
///
/// The host picks one of three rules per game (`BattleMode`):
/// - pause: everyone waits while the player fights, up to a time limit;
/// - autoResolve: no hand-fought battles, all are resolved on the map;
/// - watch: everyone waits and watches the battle live.
///
/// The battle itself is deterministic, so no computer sends its result:
/// when the player chooses to lead, every computer builds the same battle;
/// each of the player's actions travels as an order stamped with the battle
/// tick; every computer replays it on its own copy; and at the end every
/// computer writes its copy back to the map on the same step.
struct MultiplayerBattle {
    var battleID: String
    var fighter: CountryID
    var engine: BattleEngine
}

extension GameSession {
    /// The player at this computer (even while another player's order runs).
    var localPlayer: CountryID? { localPlayerDuringOrder ?? playerCountry }

    /// True when this computer's player is the one fighting the battle.
    var isLocalFighter: Bool {
        guard let b = multiplayerBattle, let me = localPlayer else { return false }
        return b.fighter == me
    }

    /// Why the host's clock must wait for a battle, or nil.
    func multiplayerBattleHold() -> String? {
        guard let bid = simulation.activeTacticalBattleID ?? simulation.pendingHumanBattleID else { return nil }
        let place: String
        if let b = world.military.battles.first(where: { $0.id == bid }) {
            place = world.provinces.name[b.province.index]
        } else {
            place = "a battle"
        }
        if let mb = multiplayerBattle, mb.battleID == bid {
            return "\(world.countries.name[mb.fighter.index]) is fighting at \(place)"
        }
        if let b = world.military.battles.first(where: { $0.id == bid }) {
            let who = world.humanCountries.contains(b.attackerCountry) ? b.attackerCountry : b.defenderCountry
            return "Waiting for \(world.countries.name[who.index]) to choose at \(place)"
        }
        return "Waiting for a battle"
    }

    /// The battle the host's clock is waiting for (for its time limit).
    var multiplayerBattleWaiting: String? {
        simulation.activeTacticalBattleID ?? simulation.pendingHumanBattleID
    }

    /// The human taking part in a waiting battle (for the host's time-out order).
    func humanIn(battle bid: String) -> CountryID? {
        if let mb = multiplayerBattle, mb.battleID == bid { return mb.fighter }
        guard let b = world.military.battles.first(where: { $0.id == bid }) else { return nil }
        if world.humanCountries.contains(b.attackerCountry) { return b.attackerCountry }
        if world.humanCountries.contains(b.defenderCountry) { return b.defenderCountry }
        return nil
    }

    /// Runs a battle order on every computer.
    func executeBattleOrder(_ order: PlayerOrder, by p: CountryID) -> OrderResult {
        switch order {
        case let .autoResolveBattle(bid):
            guard simulation.pendingHumanBattleID == bid, isParticipant(p, bid) else {
                return .refused("No such battle waiting.")
            }
            resolveOnMap(bid)
            return .done

        case let .leadBattle(bid):
            guard multiplayer?.setup.battleMode != .autoResolve else { return .refused("The host allows no hand-fought battles.") }
            guard simulation.pendingHumanBattleID == bid, simulation.activeTacticalBattleID == nil,
                  let battle = world.military.battles.first(where: { $0.id == bid }),
                  isParticipant(p, bid) else { return .refused("No such battle waiting.") }
            let side: BattleSide = (p == battle.defenderCountry || world.diplomacy.areAllies(p, battle.defenderCountry))
                ? .defender : .attacker
            // The same seed recipe as single player: identical on every computer.
            let seed = UInt64(max(1, simulation.ticksRun))
                ^ UInt64(battle.province.index + 1) &* 0x517CC1B727220A95
                ^ BattlefieldGenerator.stableHash64(bid)
            let engine = BattleEngine(world: world, battle: battle, playerSide: side, seed: seed)
            simulation.pendingHumanBattleID = nil
            simulation.activeTacticalBattleID = bid
            multiplayerBattle = MultiplayerBattle(battleID: bid, fighter: p, engine: engine)
            clearPendingBattlePrompt(bid)
            lastSentBattleTick = 0
            if localPlayer == p || multiplayer?.setup.battleMode == .watch {
                // The fighter plays their own copy; in watch mode the others see theirs.
                tacticalBattle = engine
            }
            return .done

        case let .battleAction(bid, tick, action):
            guard var mb = multiplayerBattle, mb.battleID == bid, mb.fighter == p else { return .refused("No such battle.") }
            mb.engine.stepTicks(tick - mb.engine.tickCount)
            let ok = Self.applyBattleAction(action, to: &mb.engine)
            multiplayerBattle = mb
            if localPlayer != p && multiplayer?.setup.battleMode == .watch {
                tacticalBattle = mb.engine
            }
            return ok ? .done : .refused("The battle did not take that order.")

        case let .finishBattle(bid, tick):
            guard var mb = multiplayerBattle, mb.battleID == bid, mb.fighter == p else { return .refused("No such battle.") }
            mb.engine.stepTicks(tick - mb.engine.tickCount)
            multiplayerBattle = mb
            writeBack(&mb)
            return .done

        case let .battleTimeout(bid):
            if simulation.pendingHumanBattleID == bid {
                resolveOnMap(bid)
                return OrderResult(ok: true, text: "Time ran out: the battle was resolved on the map.")
            }
            guard var mb = multiplayerBattle, mb.battleID == bid else { return .refused("No such battle.") }
            // Time ran out mid-battle: the player's side falls back.
            if mb.engine.phase != .active { _ = Self.applyBattleAction(.start, to: &mb.engine) }
            if let side = mb.engine.playerSide {
                let mine = (0..<mb.engine.units.count).filter { mb.engine.units.side[$0] == side }
                _ = Self.applyBattleAction(.retreat(units: mine), to: &mb.engine)
            }
            writeBack(&mb)
            return OrderResult(ok: true, text: "Time ran out: the army withdrew.")

        default:
            return .refused("Not a battle order.")
        }
    }

    private func isParticipant(_ p: CountryID, _ bid: String) -> Bool {
        guard let b = world.military.battles.first(where: { $0.id == bid }) else { return false }
        return b.attackerCountry == p || b.defenderCountry == p
    }

    private func resolveOnMap(_ bid: String) {
        simulation.autoResolveBattleIDs.insert(bid)
        simulation.pendingHumanBattleID = nil
        clearPendingBattlePrompt(bid)
    }

    /// Finishes the battle (stepping on if it has not ended; same on every
    /// computer) and writes it back to the map.
    private func writeBack(_ mb: inout MultiplayerBattle) {
        var guardTicks = 0
        while mb.engine.phase == .active && guardTicks < 30_000 {
            mb.engine.stepTicks(10)
            guardTicks += 10
        }
        let result: TacticalBattleResult?
        if mb.engine.phase == .ended {
            result = BattleWriteBack.apply(engine: mb.engine, to: &simulation.world, simulation: simulation,
                                           date: simulation.date)
        } else {
            // Never started or never ended: leave it to the map's own battle.
            simulation.autoResolveBattleIDs.insert(mb.battleID)
            result = nil
        }
        simulation.activeTacticalBattleID = nil
        multiplayerBattle = nil
        if tacticalBattle != nil {
            tacticalBattle = nil
            setLastTacticalBattleResult(result)
        }
        bumpRevision()
    }

    /// Continue a multiplayer save (part 8).
    func loadMultiplayerSave(_ data: Data, playerTag: String) throws {
        throw MultiplayerError.badSave("Multiplayer saves are not supported yet.")
    }
}
