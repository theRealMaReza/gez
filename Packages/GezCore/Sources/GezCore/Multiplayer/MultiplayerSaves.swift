import Foundation

/// Phase 19 part 8: what a save remembers about a multiplayer game, so the
/// host can continue it with the same friends (or new ones).
public struct MultiplayerSaveInfo: Codable, Equatable, Sendable {
    /// Who played which country when it was saved.
    public var players: [PlayerSlot]
    public var battleMode: BattleMode
    public var battleTimeLimit: Int
    public var aiSetting: String
    /// The lockstep step the game continues from.
    public var nextStep: Int

    public init(players: [PlayerSlot], battleMode: BattleMode, battleTimeLimit: Int, aiSetting: String, nextStep: Int) {
        self.players = players
        self.battleMode = battleMode
        self.battleTimeLimit = battleTimeLimit
        self.aiSetting = aiSetting
        self.nextStep = nextStep
    }
}

extension GameSession {
    /// Set while a multiplayer game runs; written into every save then.
    var multiplayerSaveInfo: MultiplayerSaveInfo? {
        guard let mp = multiplayer else { return nil }
        return MultiplayerSaveInfo(players: mp.setup.players.map { PlayerSlot(name: $0.name, tag: $0.tag, peer: "") },
                                   battleMode: mp.setup.battleMode, battleTimeLimit: mp.setup.battleTimeLimit,
                                   aiSetting: mp.setup.aiSetting, nextStep: mp.nextStep)
    }

    /// Every computer loads the save the host sent, byte for byte, so the
    /// game continues identically everywhere. Saves from another version of
    /// Gez are refused (as in single player).
    func loadMultiplayerSave(_ data: Data, playerTag: String) throws {
        let loaded = try SaveStorage.decodeArchive(from: data)
        installLoaded(loaded.simulation, playerTag: playerTag)
    }
}

extension MultiplayerSession {
    /// Host: continue a saved game. Its rules come back, and each saved
    /// player's country is offered to whoever takes that seat (the host
    /// keeps the country they played, or the save's own player).
    public func continueSave(_ data: Data) throws {
        guard role == .host, phase == .lobby else { throw MultiplayerError.notInLobby }
        struct Header: Decodable { var metadata: SaveMetadata }
        guard let meta = try? JSONDecoder().decode(Header.self, from: data).metadata else {
            throw MultiplayerError.badSave("That save could not be read.")
        }
        guard meta.isLoadable else {
            throw MultiplayerError.badSave("That save is from Gez \(meta.gameVersion.isEmpty ? "0.2" : meta.gameVersion).")
        }
        if let info = meta.multiplayer {
            setBattleMode(info.battleMode, timeLimit: info.battleTimeLimit)
            setAISetting(info.aiSetting)
            setSave(data, firstStep: info.nextStep)
            savedSeats = info.players
            pickCountry(info.players.first?.tag ?? meta.playerTag ?? "")
        } else {
            setSave(data, firstStep: 0)
            savedSeats = meta.playerTag.map { [PlayerSlot(name: meta.playerName ?? "", tag: $0, peer: "")] } ?? []
            pickCountry(meta.playerTag ?? "")
        }
    }
}
