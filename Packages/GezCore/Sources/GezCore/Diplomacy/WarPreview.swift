/// Owner, 5 Dec 2026 (v0.5): before you declare war, show everyone likely
/// to fight on each side, with the reason, and let the player tick which
/// of their own allies to call (a check or an x tells who will answer).

/// One country that may join a war about to be declared.
public struct WarJoinPreview: Sendable, Equatable {
    public enum Side: String, Sendable { case attacker, defender }
    public enum Kind: String, Sendable {
        /// Joins the moment war is declared (subject, coalition, Emperor...).
        case automatic
        /// An ally the defender calls at once (answers by the usual rules).
        case defenderAlly
        /// One of the attacker's allies; joins only if the attacker calls it.
        case attackerAlly
    }

    public var country: CountryID
    public var side: Side
    public var kind: Kind
    /// For automatic joiners always true; for allies, whether they would
    /// answer a call to arms today.
    public var willJoin: Bool
    /// Short reason ("Subject of Hungary", "Ally", "Allied to both sides").
    public var reason: String
    /// The call-to-arms factors (allies only), e.g. "Trust in Caller (+12)".
    public var factors: [String]
    public var score: Int
}

extension World {
    /// Everyone likely to fight if `attacker` declares war on `defender` with
    /// `casusBelli`: automatic joiners on both sides, the defender's allies
    /// (whom it calls at once) and the attacker's allies (whom the attacker
    /// may call). Attacker's side first, then the defender's; by country
    /// index within each group. Reads the world only.
    public func previewWar(attacker: CountryID, defender: CountryID, casusBelli: CasusBelli) -> [WarJoinPreview] {
        let sides = warBelligerents(attacker: attacker, defender: defender, casusBelli: casusBelli)
        var out: [WarJoinPreview] = []
        let inWar = Set(sides.attackers + sides.defenders)

        // The defender's allies answer its call first (GameSession.declareWar).
        var defenderAllies: [WarJoinPreview] = []
        var joinsDefender = Set<CountryID>()
        for other in countries.ids where other != attacker && other != defender && !inWar.contains(other) {
            guard diplomacy.areAllies(defender, other) else { continue }
            let ev = diplomacy.evaluateCallToArms(ally: other, caller: defender, enemy: attacker, isDefensive: true, in: self)
            if ev.willAccept { joinsDefender.insert(other) }
            defenderAllies.append(WarJoinPreview(
                country: other, side: .defender, kind: .defenderAlly, willJoin: ev.willAccept,
                reason: "Ally of \(countries.name[defender.index])", factors: ev.reasons, score: ev.score
            ))
        }

        for c in sides.attackers where c != attacker {
            out.append(WarJoinPreview(country: c, side: .attacker, kind: .automatic, willJoin: true,
                                      reason: sides.why[c] ?? "Joins automatically", factors: [], score: 0))
        }
        for other in countries.ids where other != attacker && other != defender && !inWar.contains(other) {
            guard diplomacy.areAllies(attacker, other) else { continue }
            if joinsDefender.contains(other) {
                out.append(WarJoinPreview(
                    country: other, side: .attacker, kind: .attackerAlly, willJoin: false,
                    reason: "Allied to both sides: will answer \(countries.name[defender.index]) first",
                    factors: [], score: 0
                ))
                continue
            }
            let ev = diplomacy.evaluateCallToArms(ally: other, caller: attacker, enemy: defender, isDefensive: false, in: self)
            out.append(WarJoinPreview(
                country: other, side: .attacker, kind: .attackerAlly, willJoin: ev.willAccept,
                reason: "Your ally", factors: ev.reasons, score: ev.score
            ))
        }
        for c in sides.defenders where c != defender {
            out.append(WarJoinPreview(country: c, side: .defender, kind: .automatic, willJoin: true,
                                      reason: sides.why[c] ?? "Joins automatically", factors: [], score: 0))
        }
        out.append(contentsOf: defenderAllies)
        return out
    }
}
