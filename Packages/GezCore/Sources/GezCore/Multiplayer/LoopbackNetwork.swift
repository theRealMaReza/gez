import Foundation

/// Phase 19: an in-memory "network" for tests and the bot runner. It moves
/// each `MultiplayerSession`'s outbox to the right inboxes, in order, with
/// an optional delay (in pumps) to imitate a slow connection.
public final class LoopbackNetwork {
    public private(set) var host: MultiplayerSession
    public private(set) var peers: [String: MultiplayerSession] = [:]
    /// Each message waits this many `pump()` calls before arriving.
    public var delay: Int

    private var inFlight: [(due: Int, from: String, to: String, data: Data)] = []
    private var clock = 0

    public init(host: MultiplayerSession, delay: Int = 0) {
        self.host = host
        self.delay = delay
    }

    /// Connects a joining player under the address `name`.
    public func connect(_ peer: MultiplayerSession, as name: String) {
        peers[name] = peer
    }

    /// Delivers everything due; call between frames.
    public func pump() {
        clock += 1
        for (to, data) in host.takeOutbox() {
            let targets = to.map { [$0] } ?? Array(peers.keys).sorted()
            for t in targets { inFlight.append((clock + delay, "host", t, data)) }
        }
        for name in peers.keys.sorted() {
            guard let p = peers[name] else { continue }
            for (_, data) in p.takeOutbox() { inFlight.append((clock + delay, name, "host", data)) }
        }
        var later: [(due: Int, from: String, to: String, data: Data)] = []
        for m in inFlight {
            guard m.due <= clock else { later.append(m); continue }
            if m.to == "host" { host.receive(from: m.from, m.data) } else { peers[m.to]?.receive(from: "host", m.data) }
        }
        inFlight = later
    }

    /// Pumps until nothing is in flight (at most `limit` rounds).
    public func settle(limit: Int = 50) {
        for _ in 0..<limit {
            pump()
            if inFlight.isEmpty && host.outbox.isEmpty && peers.values.allSatisfy({ $0.outbox.isEmpty }) { return }
        }
    }
}
