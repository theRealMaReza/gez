extends RefCounted

# Phase 19 part 6: two LocalNet copies in one process talk over 127.0.0.1:
# the guest hears the host's announcement, joins by code, and messages go
# both ways; the host hears when the guest leaves.

var runner: Object

class FakeBridge:
	extends RefCounted
	var outgoing: Array = []
	var pushed: Array = []
	func mpLocalTakeOutgoing() -> Array:
		var o := outgoing
		outgoing = []
		return o
	func mpLocalPush(kind: String, peer: String, data: String) -> void:
		pushed.append([kind, peer, data])

func _pump(a, b, until: Callable, seconds: float = 4.0) -> bool:
	var t := 0.0
	while t < seconds:
		a.poll(0.02)
		b.poll(0.02)
		if until.call():
			return true
		OS.delay_msec(20)
		t += 0.02
	return false

func _find(br: FakeBridge, kind: String) -> Array:
	for p in br.pushed:
		if p[0] == kind:
			return p
	return []

func test_two_copies_talk_over_the_local_network() -> void:
	var LocalNetScript = load("res://scripts/LocalNet.gd")
	var hb := FakeBridge.new()
	var gb := FakeBridge.new()
	var host = LocalNetScript.new(hb, "t")
	var guest = LocalNetScript.new(gb, "t")
	runner.check(host.start_host("KZ7-QM4", "Ana", 47950) == "", "host opens a local game")
	guest.listen()
	var heard := _pump(host, guest, func(): return guest.games.has("KZ7-QM4"))
	runner.check(heard, "guest hears the host's announcement")
	if heard:
		runner.check(guest.join_code("kz7 qm4") == "", "guest joins by typed code")
	else:
		guest.join("127.0.0.1", host.port)
	runner.check(_pump(host, guest, func(): return not _find(gb, "joined").is_empty()), "guest connects")
	gb.outgoing = [{"peer": "host", "data": "aGVsbG8="}]
	runner.check(_pump(host, guest, func(): return not _find(hb, "message").is_empty()), "host gets the guest's message")
	var m := _find(hb, "message")
	runner.check(m.size() == 3 and String(m[1]).begins_with("lan:") and m[2] == "aGVsbG8=", "message intact, from lan:<id>")
	if m.size() == 3:
		hb.outgoing = [{"peer": m[1], "data": "d29ybGQ="}]
		runner.check(_pump(host, guest, func(): return not _find(gb, "message").is_empty()), "guest gets the host's reply")
		var r := _find(gb, "message")
		runner.check(r.size() == 3 and r[1] == "host" and r[2] == "d29ybGQ=", "reply intact, from host")
	guest.stop()
	runner.check(_pump(host, guest, func(): return not _find(hb, "lost").is_empty(), 6.0), "host hears the guest leave")
	host.stop()
