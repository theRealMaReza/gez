import Foundation
import CGezEOS

/// Phase 19: the product IDs Epic gave the "Gez" product. They are not in
/// the public code: CI writes them (from GitHub secrets) into `eos.json`
/// next to the game, or they come from environment variables
/// (GEZ_EOS_PRODUCT_ID, GEZ_EOS_SANDBOX_ID, GEZ_EOS_DEPLOYMENT_ID,
/// GEZ_EOS_CLIENT_ID, GEZ_EOS_CLIENT_SECRET) for tests.
public struct EOSConfig: Codable, Equatable {
    public var productId: String
    public var sandboxId: String
    public var deploymentId: String
    public var clientId: String
    public var clientSecret: String

    public init(productId: String, sandboxId: String, deploymentId: String, clientId: String, clientSecret: String) {
        self.productId = productId
        self.sandboxId = sandboxId
        self.deploymentId = deploymentId
        self.clientId = clientId
        self.clientSecret = clientSecret
    }

    public var isComplete: Bool {
        ![productId, sandboxId, deploymentId, clientId, clientSecret].contains(where: \.isEmpty)
    }

    /// Environment first, then the first `eos.json` found in `folders`.
    public static func load(searching folders: [String]) -> EOSConfig? {
        let env = ProcessInfo.processInfo.environment
        let fromEnv = EOSConfig(productId: env["GEZ_EOS_PRODUCT_ID"] ?? "", sandboxId: env["GEZ_EOS_SANDBOX_ID"] ?? "",
                                deploymentId: env["GEZ_EOS_DEPLOYMENT_ID"] ?? "", clientId: env["GEZ_EOS_CLIENT_ID"] ?? "",
                                clientSecret: env["GEZ_EOS_CLIENT_SECRET"] ?? "")
        if fromEnv.isComplete { return fromEnv }
        for folder in folders {
            let url = URL(fileURLWithPath: folder).appendingPathComponent("eos.json")
            if let data = try? Data(contentsOf: url),
               let cfg = try? JSONDecoder().decode(EOSConfig.self, from: data), cfg.isComplete {
                return cfg
            }
        }
        return nil
    }

    /// The name of Epic's library on this system.
    public static var libraryName: String {
        #if os(Windows)
        return "EOSSDK-Win64-Shipping.dll"
        #elseif os(macOS)
        return "libEOSSDK-Mac-Shipping.dylib"
        #else
        return "libEOSSDK-Linux-Shipping.so"
        #endif
    }
}

/// How a computer signs in to Epic.
public enum EOSLogin: Equatable {
    /// Anonymous, with this computer's device ID (players never need an Epic account).
    case device(displayName: String)
    /// Testing only: an Epic account held by the Developer Authentication Tool
    /// (gives a second copy on the same Mac its own identity).
    case devAuth(hostPort: String, credential: String)
}

/// Phase 19: Epic Online Services peer-to-peer. Signs in, opens or finds
/// the lobby by join code, then sends packets straight to the other
/// computers (Epic punches through home routers and falls back to its
/// relays). The host talks to every player; players talk to the host.
public final class EOSTransport: Transport {
    public private(set) var localAddress: String = ""
    public private(set) var hostAddress: String = ""
    public let code: String
    public let isHost: Bool
    /// Lobby search bucket: only the same game version finds the lobby.
    public let bucket: String
    private var framer = Framer(maxPacket: Int(gez_eos_max_packet()))
    private var events: [TransportEvent] = []
    private var stage = 0   // 0 signing in, 1 lobby pending, 2 ready
    private var lobbyAttempts = 0
    private var retryAt: Date?
    public var verboseLog = false
    /// A joining player keeps looking for the lobby this many times, 4 s
    /// apart (the host may still be starting).
    public var maxLobbyAttempts = 30
    public private(set) var sdkLog: [String] = []

    /// Epic's own warnings since the last call (with `verboseLog` on).
    public func takeSDKLog() -> [String] {
        defer { sdkLog.removeAll() }
        return sdkLog
    }

    /// Whether this build can use Epic at all.
    public static var isCompiled: Bool { gez_eos_compiled() != 0 }

    /// Starts Epic once per program run. Returns nil and the reason on failure.
    public static func start(config: EOSConfig, libraryPath: String, cacheDirectory: String,
                             productVersion: String) -> String? {
        guard isCompiled else { return "Online play (Epic) is not in this build." }
        let ok = gez_eos_init(libraryPath, "Gez", productVersion, config.productId, config.sandboxId,
                              config.deploymentId, config.clientId, config.clientSecret, cacheDirectory)
        return ok != 0 ? nil : String(cString: gez_eos_last_error())
    }

    /// Epic's full log instead of warnings only; call before `start`.
    public static func setVerbose(_ on: Bool) { gez_eos_set_verbose(on ? 1 : 0) }

    public static var isRunning: Bool { gez_eos_available() != 0 }

    /// Stops Epic cleanly before the program quits.
    public static func shutdown() { gez_eos_shutdown() }

    /// `code` is the join code (the host makes one with `JoinCode.make()`).
    public init(host: Bool, code: String, login: EOSLogin, bucket: String) {
        isHost = host
        self.code = code
        self.bucket = bucket
        switch login {
        case .device(let name):
            #if os(Windows)
            let model = "Windows PC"
            #elseif os(macOS)
            let model = "Mac"
            #else
            let model = "Linux PC"
            #endif
            gez_eos_login_device(name, model)
        case .devAuth(let hostPort, let credential):
            gez_eos_login_devauth(hostPort, credential)
        }
    }

    public func send(to peer: String, _ data: Data) {
        for packet in framer.split(data) {
            let sent = packet.withUnsafeBytes { raw in
                gez_eos_send(peer, raw.baseAddress, UInt32(packet.count))
            }
            if sent == 0 {
                events.append(.failed(String(cString: gez_eos_last_error())))
                return
            }
        }
    }

    public func poll() -> [TransportEvent] {
        gez_eos_tick()
        var e = gez_eos_event()
        while gez_eos_next_event(&e) != 0 {
            let text = withUnsafeBytes(of: e.text) { raw in
                String(decoding: raw.prefix { $0 != 0 }, as: UTF8.self)
            }
            switch e.kind {
            case GEZ_EOS_EVENT_LOGGED_IN:
                localAddress = text
                events.append(.ready(text))
                openLobby()
            case GEZ_EOS_EVENT_LOGIN_FAILED:
                events.append(.failed(text))
            case GEZ_EOS_EVENT_LOBBY_READY:
                hostAddress = text
                stage = 2
                events.append(.joined(host: text))
            case GEZ_EOS_EVENT_LOBBY_FAILED:
                // Joining may race the host opening the lobby: try again a few times.
                if !isHost && lobbyAttempts < maxLobbyAttempts {
                    retryAt = Date().addingTimeInterval(4)
                    if lobbyAttempts == 1 { events.append(.failed("\(text) Still looking…")) }
                } else {
                    events.append(.failed(text))
                }
            case GEZ_EOS_EVENT_PEER_CLOSED:
                events.append(.peerLost(text))
            default:
                if verboseLog {
                    sdkLog.append(text)
                    if sdkLog.count > 200 { sdkLog.removeFirst(sdkLog.count - 200) }
                }
            }
        }
        if let at = retryAt, Date() >= at {
            retryAt = nil
            openLobby()
        }
        if stage == 2 {
            var buffer = [UInt8](repeating: 0, count: Int(gez_eos_max_packet()))
            var peer = [CChar](repeating: 0, count: 64)
            while true {
                let n = buffer.withUnsafeMutableBytes { b in
                    gez_eos_receive(&peer, UInt32(peer.count), b.baseAddress, UInt32(b.count))
                }
                guard n >= 0 else { break }
                let from = String(cString: peer)
                if let whole = framer.join(Data(buffer[0..<Int(n)]), from: from) {
                    events.append(.message(from: from, whole))
                }
            }
        }
        defer { events.removeAll() }
        return events
    }

    private func openLobby() {
        stage = 1
        lobbyAttempts += 1
        if isHost {
            gez_eos_create_lobby(bucket, code, 8)
        } else {
            gez_eos_join_lobby(bucket, code)
        }
    }

    /// Leave the lobby (the host closes it).
    public func close() {
        gez_eos_leave_lobby()
        stage = 0
    }
}
