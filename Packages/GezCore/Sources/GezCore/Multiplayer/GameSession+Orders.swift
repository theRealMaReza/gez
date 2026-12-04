/// Phase 19: how the screens hand player actions to the game.
extension GameSession {
    /// What one computer's screens are looking at. Running another player's
    /// order must not move this player's selection or change their country.
    struct LocalViewState {
        var player: CountryID?
        var selectedArmy: ArmyID?
        var moveModeForArmy: ArmyID?
        var selectedFleet: FleetID?
        var moveModeForFleet: FleetID?
        var viewedCharacter: CharacterID?
        var selectedDiplomacyCountry: CountryID?
    }

    func localViewState() -> LocalViewState {
        LocalViewState(player: playerCountry, selectedArmy: selectedArmy, moveModeForArmy: moveModeForArmy,
                       selectedFleet: selectedFleet, moveModeForFleet: moveModeForFleet,
                       viewedCharacter: viewedCharacter, selectedDiplomacyCountry: selectedDiplomacyCountry)
    }

    func restoreLocalView(_ v: LocalViewState, keepSelection: Bool) {
        playerCountry = v.player
        guard !keepSelection else { return }
        selectedArmy = v.selectedArmy
        moveModeForArmy = v.moveModeForArmy
        selectedFleet = v.selectedFleet
        moveModeForFleet = v.moveModeForFleet
        viewedCharacter = v.viewedCharacter
        selectedDiplomacyCountry = v.selectedDiplomacyCountry
    }

    /// The one door for player actions. Single player: runs now and returns
    /// the result. Multiplayer: sends the order to every computer and returns
    /// `.queued`; it runs on all of them on the same step.
    @discardableResult
    public func perform(_ order: PlayerOrder) -> OrderResult {
        if let mp = multiplayer {
            return mp.submit(order)
        }
        guard let player = playerCountry else { return .refused("No active country.") }
        return OrderExecutor.execute(order, by: player, in: self)
    }

    /// Leaves the multiplayer game: this computer carries on alone with the
    /// same world (the other players' countries go back to the AI).
    public func endMultiplayer() {
        guard multiplayer != nil else { return }
        multiplayer = nil
        if let me = playerCountry { simulation.world.humanCountries = [me] }
        simulation.interceptHumanBattles = interactiveBattlesEnabled
        speed = .paused
        bumpRevision()
    }

    /// True while a multiplayer game is running: some single-player tools
    /// (switching country, loading saves, cheats) are off.
    public var isMultiplayer: Bool { multiplayer != nil }

    // MARK: Actions the Godot bridge used to do on the world directly

    public func enactNextHREReform() -> Bool {
        guard let player = playerCountry else { return false }
        let ok = HRESystem.enactNextReform(&simulation.world, by: player, date: date)
        if ok { bumpRevision() }
        return ok
    }

    /// nil when proclaimed, otherwise the refusal.
    public func proclaimFormable(_ id: String) -> String? {
        guard let player = playerCountry else { return "No active country." }
        if let r = FormableSystem.form(&simulation.world, player, id, date: date) { return r.rawValue }
        bumpRevision()
        rebuildLabels()
        return nil
    }

    public func completeMission(_ key: String) -> Bool {
        guard let player = playerCountry else { return false }
        let ok = MissionSystem.completeMission(&simulation.world, key: key, for: player, date: date)
        if ok { bumpRevision() }
        return ok
    }
}
