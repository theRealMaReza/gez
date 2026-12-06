/// Phase 19: a stand-in human for testing multiplayer without people. It
/// sends ordinary orders (taxes, buildings, levies, army moves, diplomacy,
/// the odd war) through `GameSession.perform`, exactly as the screens do,
/// and answers its own battle questions. It uses its own random numbers,
/// never the game's, so it does not disturb the simulation.
public struct BotPlayer: Sendable {
    private var rng: GameRandom
    /// Act every this many days.
    public var interval: Int
    /// Allow declaring wars (makes battles, sieges and peace happen).
    public var warlike: Bool
    private var lastDay = -1
    private var answered = ""
    public private(set) var ordersSent = 0

    public init(seed: UInt64, interval: Int = 7, warlike: Bool = true) {
        rng = GameRandom(seed: seed ^ 0xB07_B07)
        self.interval = max(1, interval)
        self.warlike = warlike
    }

    /// Call once per frame or day; sends at most a couple of orders.
    public mutating func act(in s: GameSession) {
        guard let me = s.playerCountry else { return }
        // Battle questions come first: a waiting battle holds everyone.
        if let prompt = s.pendingBattlePrompt, case .field(let bid) = prompt.kind, bid != answered {
            answered = bid
            send(.autoResolveBattle(battle: bid), s)
        }
        let day = s.date.ordinal
        guard day != lastDay, day % interval == 0 else { return }
        lastDay = day
        let w = s.world
        let mine = (0..<w.provinces.count).filter { w.provinces.owner[$0] == me }
        guard !mine.isEmpty else { return }
        let a = w.military.armies
        let myArmies = (0..<a.count).filter { a.alive[$0] && a.owner[$0] == me && !a.isRebel[$0] }
        let roll = Int(rng.next() % 100)
        switch roll {
        case 0..<20:
            if let army = pick(myArmies) {
                let here = a.province[army].index
                let next = pick(w.provinces.neighbors[here].map(\.index)) ?? here
                send(.moveArmy(army: army, province: next), s)
            }
        case 20..<30:
            send(.setTax(taxClass: Int(rng.next() % 3), level: [0.5, 0.75, 1.0, 1.25][Int(rng.next() % 4)]), s)
        case 30..<45:
            if let p = pick(mine) {
                send(.build(building: Int(rng.next() % UInt64(max(1, w.economy.buildingTypes.count))), province: p), s)
            }
        case 45..<55:
            if let p = pick(mine) { send(.raiseLevies(province: p), s) }
        case 55..<62:
            if let p = pick(mine) {
                send(.recruitProfessional(unit: Int(rng.next() % UInt64(max(1, w.military.unitTypes.count))), province: p), s)
            }
        case 62..<72:
            if let other = neighbour(of: mine, me: me, w) { send(.improveRelations(country: other), s) }
        case 72..<78:
            if let army = pick(myArmies) { send(.splitArmy(army: army), s) }
        case 78..<84:
            if let army = pick(myArmies) { send(.mergeArmies(army: army), s) }
        case 84..<88:
            send(.disbandAllLevies, s)
        case 88..<92:
            if let other = neighbour(of: mine, me: me, w) { send(.toggleMilitaryAccess(country: other), s) }
        case 92..<95:
            if warlike, let other = neighbour(of: mine, me: me, w),
               !w.diplomacy.availableCasusBelli(attacker: me, defender: CountryID(other), in: w).isEmpty {
                send(.declareWar(target: other, casusBelli: 0, breakTruce: false, callAllies: []), s)
            }
        default:
            for war in w.diplomacy.activeWars(for: me) where war.isParticipant(me) {
                send(.proposePeace(war: war.id, target: -1, provinces: [], indemnity: 0, reparations: false,
                                   subjectMode: 0, release: [], annul: [], humiliate: false, changeReligion: false), s)
                break
            }
        }
    }

    private mutating func send(_ order: PlayerOrder, _ s: GameSession) {
        s.perform(order)
        ordersSent += 1
    }

    private mutating func pick(_ list: [Int]) -> Int? {
        list.isEmpty ? nil : list[Int(rng.next() % UInt64(list.count))]
    }

    private mutating func neighbour(of mine: [Int], me: CountryID, _ w: World) -> Int? {
        guard let p = pick(mine) else { return nil }
        let owners = w.provinces.neighbors[p].compactMap { w.provinces.owner[$0.index] }.filter { $0 != me }
        return pick(owners.map(\.index))
    }
}
