import Foundation

/// Phase 19: battles a player could fight by hand, in a multiplayer game.
/// (Hand-fought battles, watching and the time limit come in part 7.)
extension GameSession {
    /// Why the host's clock must wait for a battle, or nil.
    func multiplayerBattleHold() -> String? {
        guard let bid = simulation.pendingHumanBattleID ?? simulation.activeTacticalBattleID,
              let b = world.military.battles.first(where: { $0.id == bid }) else { return nil }
        let who = world.humanCountries.contains(b.attackerCountry) ? b.attackerCountry : b.defenderCountry
        return "Waiting for \(world.countries.name[who.index]) at \(world.provinces.name[b.province.index])"
    }

    /// Runs a battle order on every computer.
    func executeBattleOrder(_ order: PlayerOrder, by p: CountryID) -> OrderResult {
        switch order {
        case let .autoResolveBattle(bid):
            guard simulation.pendingHumanBattleID == bid,
                  let b = world.military.battles.first(where: { $0.id == bid }),
                  b.attackerCountry == p || b.defenderCountry == p else { return .refused("No such battle waiting.") }
            simulation.autoResolveBattleIDs.insert(bid)
            simulation.pendingHumanBattleID = nil
            clearPendingBattlePrompt(bid)
            return .done
        default:
            return .refused("Battles fought by hand are not in multiplayer yet.")
        }
    }

    /// Continue a multiplayer save (part 8).
    func loadMultiplayerSave(_ data: Data, playerTag: String) throws {
        throw MultiplayerError.badSave("Multiplayer saves are not supported yet.")
    }
}
