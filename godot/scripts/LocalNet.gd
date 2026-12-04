extends RefCounted
class_name LocalNet

# Phase 19 part 6: multiplayer between nearby computers on the same Wi-Fi
# or cable, without Epic or the internet. Godot's own ENet carries the
# lockstep's messages; the Swift side (GezNet ExternalTransport) decides
# what they say. The host announces its game on the local network once a
# second ("GEZ|code|host name|port|version"), so others see it in a list or
# type its code.
#
# Use: host -> start_host(code, name); join -> listen(), then join(address,
# port) or join_code(code). Call poll() every frame. `bridge` is the
# GezGodotBridge (or anything with mpLocalTakeOutgoing / mpLocalPush).

const GAME_PORT := 47_850
const BEACON_PORT := 47_851
const BEACON_EVERY := 1.0
const FORGET_AFTER := 5.0

var bridge: Object
var version: String = ""
var peer: ENetMultiplayerPeer
var is_host := false
var code := ""
var host_name := ""
var port := GAME_PORT
var status := ""
## Games heard on the local network: code -> {code, name, address, port, version, seen}
var games: Dictionary = {}

var _beacon_out: PacketPeerUDP
var _beacon_in: PacketPeerUDP
var _beacon_clock := 0.0
var _clock := 0.0
var _joined := false

func _init(the_bridge: Object = null, game_version: String = "") -> void:
	bridge = the_bridge
	version = game_version

## Host: listen for players and announce the game. Returns "" or the reason.
func start_host(join_code: String, player_name: String, try_port: int = GAME_PORT) -> String:
	stop()
	is_host = true
	code = join_code
	host_name = player_name
	peer = ENetMultiplayerPeer.new()
	var err := ERR_CANT_CREATE
	for p in range(try_port, try_port + 10):   # another copy may hold the port
		err = peer.create_server(p, 7)
		if err == OK:
			port = p
			break
	if err != OK:
		peer = null
		status = "Could not open a game on this network (error %d)." % err
		return status
	peer.peer_disconnected.connect(_on_peer_left)
	_beacon_out = PacketPeerUDP.new()
	_beacon_out.set_broadcast_enabled(true)
	status = "Waiting for players on this network (code %s)." % code
	return ""

## Join: start hearing nearby games (fills `games`).
func listen() -> void:
	if _beacon_in != null:
		return
	_beacon_in = PacketPeerUDP.new()
	if _beacon_in.bind(BEACON_PORT, "*") != OK:
		# Another copy on this computer is already listening: type the address instead.
		_beacon_in = null
		status = "Can't hear games here; type the host's address."

## Join the nearby game with this code (as heard). Returns "" or the reason.
func join_code(typed: String) -> String:
	var key := typed.strip_edges().to_upper().replace(" ", "").replace("-", "")
	for g in games.values():
		if String(g["code"]).replace("-", "") == key:
			return join(g["address"], g["port"])
	return "No game with that code on this network yet."

## Join the game at this address. Returns "" or the reason.
func join(address: String, at_port: int = GAME_PORT) -> String:
	if peer != null:
		peer.close()
	is_host = false
	_joined = false
	peer = ENetMultiplayerPeer.new()
	var err := peer.create_client(address, at_port)
	if err != OK:
		peer = null
		status = "Could not reach %s (error %d)." % [address, err]
		return status
	status = "Connecting to %s…" % address
	return ""

func stop() -> void:
	if peer != null:
		peer.close()
	peer = null
	_beacon_out = null
	_beacon_in = null
	games.clear()
	_joined = false
	is_host = false

## Call every frame.
func poll(delta: float = 0.016) -> void:
	_clock += delta
	_poll_beacons(delta)
	if peer == null:
		return
	peer.poll()
	var state := peer.get_connection_status()
	if not is_host:
		if state == MultiplayerPeer.CONNECTION_CONNECTED and not _joined:
			_joined = true
			status = "Joined."
			_push("joined", "host", "")
		elif state == MultiplayerPeer.CONNECTION_DISCONNECTED:
			if _joined:
				_push("lost", "host", "")
			else:
				_push("failed", "Could not connect to the host.", "")
			peer = null
			_joined = false
			return
	# Arrived messages -> the game.
	while peer != null and peer.get_available_packet_count() > 0:
		var from_id := peer.get_packet_peer()
		var text := peer.get_packet().get_string_from_utf8()
		_push("message", "host" if not is_host else "lan:%d" % from_id, text)
	# The game's messages -> the network.
	if bridge == null or peer == null:
		return
	var out: Variant = bridge.call("mpLocalTakeOutgoing")
	if typeof(out) != TYPE_ARRAY:
		return
	for item in out:
		var to: String = item.get("peer", "")
		var data: String = item.get("data", "")
		var target := 1   # a guest always talks to the host (ENet id 1)
		if is_host:
			if not to.begins_with("lan:"):
				continue
			target = int(to.substr(4))
		peer.set_target_peer(target)
		peer.set_transfer_mode(MultiplayerPeer.TRANSFER_MODE_RELIABLE)
		peer.put_packet(data.to_utf8_buffer())

func _on_peer_left(id: int) -> void:
	_push("lost", "lan:%d" % id, "")

func _push(kind: String, who: String, data: String) -> void:
	if bridge != null:
		bridge.call("mpLocalPush", kind, who, data)

func _poll_beacons(delta: float) -> void:
	if _beacon_out != null and is_host:
		_beacon_clock -= delta
		if _beacon_clock <= 0.0:
			_beacon_clock = BEACON_EVERY
			var msg := ("GEZ|%s|%s|%d|%s" % [code, host_name.replace("|", " "), port, version]).to_utf8_buffer()
			for target in ["255.255.255.255", "127.0.0.1"]:
				_beacon_out.set_dest_address(target, BEACON_PORT)
				_beacon_out.put_packet(msg)
	if _beacon_in != null:
		while _beacon_in.get_available_packet_count() > 0:
			var pkt := _beacon_in.get_packet().get_string_from_utf8()
			var ip := _beacon_in.get_packet_ip()
			var parts := pkt.split("|")
			if parts.size() >= 5 and parts[0] == "GEZ":
				games[parts[1]] = {"code": parts[1], "name": parts[2], "address": ip,
						"port": int(parts[3]), "version": parts[4], "seen": _clock,
						"sameVersion": version == "" or parts[4] == version}
		for k in games.keys():
			if _clock - float(games[k]["seen"]) > FORGET_AFTER:
				games.erase(k)

## Nearby games, newest first, for the Join screen.
func game_list() -> Array:
	var list := games.values()
	list.sort_custom(func(a, b): return a["code"] < b["code"])
	return list
