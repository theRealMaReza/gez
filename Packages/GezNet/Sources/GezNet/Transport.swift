import Foundation
import GezCore

/// Phase 19: something that moves bytes between the players' computers.
/// Epic's peer-to-peer (`EOSTransport`), local Wi-Fi (in Godot, through
/// `ExternalTransport`) and the in-memory test network all fit.
public protocol Transport: AnyObject {
    /// This computer's address on the transport.
    var localAddress: String { get }
    /// The host's address (peers only; "" until known).
    var hostAddress: String { get }
    /// Sends one whole message (any size: the transport splits it).
    func send(to peer: String, _ data: Data)
    /// Everything that happened since the last call.
    func poll() -> [TransportEvent]
}

public enum TransportEvent: Equatable {
    /// Signed in / listening; the string is this computer's address.
    case ready(String)
    /// The lobby is open (host) or joined (peer); the string is the host's address.
    case joined(host: String)
    case message(from: String, Data)
    case peerLost(String)
    case failed(String)
}

/// Joins a transport and a `MultiplayerSession`: once a frame, received
/// bytes go to the session and its outbox goes out.
public final class NetGame {
    public let session: MultiplayerSession
    public let transport: Transport
    /// Lines for the screens ("Signed in to Epic", errors...).
    public private(set) var log: [String] = []
    public private(set) var status: String = ""
    public private(set) var connected = false

    public init(session: MultiplayerSession, transport: Transport) {
        self.session = session
        self.transport = transport
    }

    /// Moves messages both ways. Call before and after the game's frame.
    public func pump() {
        for event in transport.poll() {
            switch event {
            case .ready(let me):
                status = "Signed in"
                note("Signed in as \(me.prefix(8))…")
            case .joined(let host):
                connected = true
                status = session.role == .host ? "Lobby open" : "Joined"
                note(session.role == .host ? "Lobby open." : "Found the host \(host.prefix(8))….")
            case .message(let from, let data):
                session.receive(from: from, data)
            case .peerLost(let peer):
                if session.role == .host { session.peerLost(peer) } else if peer == transport.hostAddress { session.hostLost() }
            case .failed(let why):
                status = why
                note(why)
            }
        }
        guard connected || session.role == .host else { return }
        for (to, data) in session.takeOutbox() {
            let target = to ?? transport.hostAddress
            guard !target.isEmpty else { continue }
            transport.send(to: target, data)
        }
    }

    private func note(_ line: String) {
        log.append(line)
        if log.count > 40 { log.removeFirst(log.count - 40) }
    }
}

/// A transport driven from outside (Godot's local Wi-Fi code): it hands out
/// what to send and is told what arrived.
public final class ExternalTransport: Transport {
    public let localAddress: String
    public var hostAddress: String
    private var events: [TransportEvent] = []
    private var outgoing: [(peer: String, data: Data)] = []

    public init(localAddress: String, hostAddress: String = "") {
        self.localAddress = localAddress
        self.hostAddress = hostAddress
    }

    public func send(to peer: String, _ data: Data) { outgoing.append((peer, data)) }
    public func poll() -> [TransportEvent] {
        defer { events.removeAll() }
        return events
    }

    /// From outside: things that happened.
    public func push(_ event: TransportEvent) { events.append(event) }
    /// From outside: what to send now.
    public func takeOutgoing() -> [(peer: String, data: Data)] {
        defer { outgoing.removeAll() }
        return outgoing
    }
}

/// Splits messages into packets of at most `maxPacket` bytes and puts them
/// back together (Epic's packets hold at most 1170 bytes; a saved game is
/// megabytes). Each packet: message number (4 bytes), piece number and piece
/// count (2 bytes each), then the piece. Packets arrive in order per peer.
public struct Framer {
    public let maxPacket: Int
    private var nextID: UInt32 = 1
    private var partial: [String: (id: UInt32, count: Int, pieces: [Data])] = [:]

    public init(maxPacket: Int) { self.maxPacket = max(16, maxPacket) }

    static let header = 8

    public mutating func split(_ data: Data) -> [Data] {
        let room = maxPacket - Self.header
        let count = max(1, (data.count + room - 1) / room)
        precondition(count <= Int(UInt16.max), "message too large")
        let id = nextID
        nextID &+= 1
        var out: [Data] = []
        for i in 0..<count {
            var p = Data(capacity: maxPacket)
            withUnsafeBytes(of: id.littleEndian) { p.append(contentsOf: $0) }
            withUnsafeBytes(of: UInt16(i).littleEndian) { p.append(contentsOf: $0) }
            withUnsafeBytes(of: UInt16(count).littleEndian) { p.append(contentsOf: $0) }
            let start = data.startIndex + i * room
            p.append(data[start..<min(data.endIndex, start + room)])
            out.append(p)
        }
        return out
    }

    /// Returns a whole message when its last piece arrives.
    public mutating func join(_ packet: Data, from peer: String) -> Data? {
        guard packet.count >= Self.header else { return nil }
        let b = [UInt8](packet.prefix(Self.header))
        let id = UInt32(b[0]) | UInt32(b[1]) << 8 | UInt32(b[2]) << 16 | UInt32(b[3]) << 24
        let index = Int(UInt16(b[4]) | UInt16(b[5]) << 8)
        let count = Int(UInt16(b[6]) | UInt16(b[7]) << 8)
        let body = packet.dropFirst(Self.header)
        if count == 1 { return Data(body) }
        var entry = partial[peer] ?? (id, count, [])
        if entry.id != id || index == 0 { entry = (id, count, []) }
        guard index == entry.pieces.count else { partial[peer] = nil; return nil }
        entry.pieces.append(Data(body))
        if entry.pieces.count == count {
            partial[peer] = nil
            return entry.pieces.reduce(into: Data()) { $0.append($1) }
        }
        partial[peer] = entry
        return nil
    }
}

/// Short codes friends type to join, like "KZ7-QM4": no 0/O or 1/I/L, so
/// they can be read out over the phone.
public enum JoinCode {
    static let alphabet = Array("ABCDEFGHJKMNPQRSTUVWXYZ23456789")

    public static func make<R: RandomNumberGenerator>(using rng: inout R) -> String {
        let chars = (0..<6).map { _ in alphabet[Int(rng.next() % UInt64(alphabet.count))] }
        return String(chars[0..<3]) + "-" + String(chars[3..<6])
    }

    public static func make() -> String {
        var rng = SystemRandomNumberGenerator()
        return make(using: &rng)
    }

    /// Tidies what a player typed ("kz7 qm4" -> "KZ7-QM4"); nil if it can't be a code.
    public static func normalize(_ typed: String) -> String? {
        let chars = typed.uppercased().filter { $0.isLetter || $0.isNumber }
        guard chars.count == 6, chars.allSatisfy({ alphabet.contains($0) }) else { return nil }
        let a = Array(chars)
        return String(a[0..<3]) + "-" + String(a[3..<6])
    }
}
