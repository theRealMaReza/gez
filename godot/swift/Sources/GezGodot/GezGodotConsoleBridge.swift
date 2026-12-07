import Foundation
import GezCore

// Phase 26: Console and cheats bridge for Godot UI.

extension GezGodotController {

    /// Current console availability, cheated/ironman flags, and typed command history.
    public func consoleStatusData() -> [String: Any] {
        guard let session else {
            return [
                "allowed": false,
                "blockReason": "No active game session.",
                "cheated": false,
                "ironman": false,
                "history": [String]()
            ]
        }
        return [
            "allowed": session.isConsoleAllowed,
            "blockReason": session.consoleBlockReason ?? "",
            "cheated": session.isCheated,
            "ironman": session.isIronman,
            "history": session.consoleHistory
        ]
    }

    /// Runs a typed console command through `GameSession` and returns the formatted result.
    public func runConsoleCommand(_ rawInput: String) -> [String: Any] {
        guard let session else {
            return [
                "succeeded": false,
                "output": "No active game session.",
                "isCheat": false,
                "newlyMarkedCheated": false,
                "cheated": false,
                "history": [String]()
            ]
        }
        let result = session.executeConsoleCommand(rawInput)
        if result.succeeded {
            townIconsRevision &+= 1
        }
        return [
            "succeeded": result.succeeded,
            "output": result.output,
            "isCheat": result.isCheat,
            "newlyMarkedCheated": result.newlyMarkedCheated,
            "cheated": session.isCheated,
            "history": session.consoleHistory
        ]
    }

    /// Context-aware auto-complete suggestions for the current console input line.
    public func consoleAutocompleteData(for rawInput: String) -> [[String: Any]] {
        guard let session else { return [] }
        return session.consoleAutocomplete(for: rawInput, limit: 10).map { sug in
            [
                "insertion": sug.insertion,
                "display": sug.display,
                "detail": sug.detail
            ]
        }
    }
}
