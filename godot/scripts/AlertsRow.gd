extends HFlowContainer

# Phase 20 part 5: the alerts row. Glowing gold medallions just under the
# top bar (unhappy estate, siege, plague, peace offer, new technology...).
# The glow's colour tells how urgent it is; the name and advice show on
# hover, a click jumps to the matter (Main._on_alert_pressed).

const SEVERITY := {
	# red: act now
	"underSiege": "danger", "breach": "danger", "coalition": "danger", "bankrupt": "danger",
	"plague": "danger", "famine": "danger", "earthquake": "danger", "blockadedPort": "danger",
	# amber: needs attention
	"peaceOffer": "attention", "lowStability": "attention", "disloyalEstate": "attention",
	"refusingVassal": "attention", "highInflation": "attention", "rebels": "attention", "event": "attention",
	# owner's picks (5 Dec 2026): warnings…
	"warDeclared": "danger", "armyStarving": "danger",
	"lowManpower": "attention", "claimExpiring": "attention", "tradePaused": "attention",
	# Phase 23 & 24: Spymaster warnings
	"plotSuspected": "attention", "plotDiscovered": "danger",
	"spySuspected": "attention", "spyCaught": "danger",
	# …idle helpers…
	"idleArmy": "attention", "idleFleet": "attention", "diplomatFree": "good",
	# …and things you can do now
	"canBuild": "good", "missionReady": "good", "crownReady": "good",
	# blue: at sea
	"navalBattle": "sea",
	# green: good news
	"techLevel": "good", "institution": "good",
}
const GLOW := {
	"danger": Color(1.0, 0.25, 0.15),
	"attention": Color(1.0, 0.72, 0.20),
	"sea": Color(0.35, 0.70, 1.0),
	"good": Color(0.45, 0.95, 0.45),
}
const ADVICE := {
	"peaceOffer": "An enemy offers peace. Click to read the terms.",
	"breach": "The walls of a besieged fortress are breached: it may fall to an assault.",
	"underSiege": "One of your provinces is under siege. Click to go there.",
	"coalition": "Neighbours have formed a coalition against you.",
	"lowStability": "Stability is low: unrest grows and estates lose patience. Raise it in Government.",
	"disloyalEstate": "An estate is disloyal and may seize privileges. See Government.",
	"refusingVassal": "A vassal refuses your demands. See the Court.",
	"bankrupt": "The treasury is empty: armies desert and buildings decay.",
	"highInflation": "Inflation makes everything dearer. See the Budget.",
	"navalBattle": "Your fleet is in battle. Click to go there.",
	"blockadedPort": "An enemy fleet blockades one of your ports.",
	"plague": "Plague has broken out in your lands.",
	"famine": "Famine strikes: food is short.",
	"earthquake": "An earthquake has struck one of your provinces.",
	"rebels": "Rebels are gathering or have risen. See Unrest & Rebels.",
	"techLevel": "A new technology level can be reached. See Technology.",
	"institution": "A new institution is spreading. See Technology & Institutions.",
	"event": "Something has happened that needs your decision.",
	"warDeclared": "War has been declared on you. Click to see the war.",
	"armyStarving": "More men stand in this province than it can feed: they die of hunger and disease each month. Move or split them.",
	"lowManpower": "Few fit men are left to fill your regiments. Avoid costly battles until it grows back.",
	"claimExpiring": "A claim you fabricated runs out within a year. Use it in a war, or lose it.",
	"idleArmy": "You are at war and an army is standing still: not moving, besieging or fighting.",
	"idleFleet": "You are at war and a fleet is doing nothing.",
	"diplomatFree": "A diplomat has nothing to do. Send them to improve relations or fabricate a claim. Click to open Diplomacy.",
	"canBuild": "Nothing is being built and your treasury can pay for a building. Click to go to a good province for it.",
	"missionReady": "A mission is ready to complete. Click to open your missions.",
	"crownReady": "You meet the requirements to proclaim a new crown. Click to see it.",
	"tradePaused": "A trade route lost money three months running, so its merchants stopped. It starts again by itself when the trip pays. Click to see your routes.",
	"plotSuspected": "Your Spymaster has picked up whispers of a plot against your court. Click to open Intrigue and set your Spymaster to guard you.",
	"plotDiscovered": "A hostile plot against your court has been uncovered! Click to pass judgement on the plotter.",
	"spySuspected": "Your Spymaster suspects foreign spies are operating in your realm. Click to open Spies and set your Spymaster to guard the court.",
	"spyCaught": "Foreign spy activity or sabotage was uncovered in your realm! Click to inspect incidents and Espionage war causes.",
}
const SIZE := 40.0

var main_view: Control = null
var _glows: Array[TextureRect] = []
var _t := 0.0
var _place_t := 0.0

## Screen check before "Kayser" (owner's pick A, 2 Dec 2026): the row is
## centred over the open map, between any window open on the left and the
## outliner on the right, so it never sits on a window's frame.
func _place() -> void:
	if main_view == null:
		return   # e.g. the theme gallery places the row itself
	var vw := get_viewport_rect().size.x
	var left := 0.0
	var right := vw
	if main_view != null:
		var layer = main_view.get("windows_layer")
		if layer is Control:
			left = (layer as Control).get_global_rect().position.x
			var nodes: Array = []
			for holder in (layer as Control).get_children():
				nodes.append(holder)
				nodes.append_array(holder.get_children())
			for c in nodes:
				if not (c is PanelContainer) or not (c as Control).is_visible_in_tree():
					continue
				var r := (c as Control).get_global_rect()
				# windows reaching the top of the map, on the left half
				if r.position.y < 140.0 and r.get_center().x < vw * 0.6 and r.size.x < vw * 0.8:
					left = maxf(left, r.end.x)
		var outl = main_view.get("outliner")
		if outl is Control:
			var op = (outl as Control).get("panel")
			if op is Control and (op as Control).is_visible_in_tree():
				right = minf(right, (op as Control).get_global_rect().position.x)
	# as many medallions per row as the free space holds; the rest wrap
	# into further rows below (ten alerts beside a wide window)
	var n := maxi(1, get_child_count())
	var per := SIZE + 10.0 + 4.0
	var cols := clampi(int(floor((right - left + 4.0) / per)), 1, n)
	var w := cols * per - 4.0
	custom_minimum_size.x = w
	# height 0 asks for the rows' real height (a Control never shrinks by itself)
	size = Vector2(w, 0.0)
	var cx := (left + right) * 0.5
	cx = clampf(cx, left + w * 0.5, maxf(left + w * 0.5, vw - w * 0.5))
	position.x = roundf(cx - w * 0.5)

func setup(host: Control) -> void:
	main_view = host
	name = "AlertsRow"
	add_theme_constant_override("h_separation", 4)
	add_theme_constant_override("v_separation", 2)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

## Rebuild from the bridge's alerts: [{kind, label, tooltip, ...}].
func show_alerts(alerts: Array) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_glows.clear()
	for a_v in alerts:
		if not (a_v is Dictionary):
			continue
		var a: Dictionary = a_v
		var kind := str(a.get("kind", ""))
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(SIZE + 10.0, SIZE + 10.0)
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(holder)
		var glow := TextureRect.new()
		glow.texture = GezStyle.tex("res://assets/ui/glow.png")
		glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		# the halo is wider than the medallion (64 px around a 40 px medallion)
		glow.position = Vector2(-7.0, -7.0)
		glow.size = Vector2(SIZE + 24.0, SIZE + 24.0)
		glow.modulate = GLOW.get(SEVERITY.get(kind, "attention"), GLOW["attention"])
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(glow)
		_glows.append(glow)
		var key := "alert_" + kind
		if GezStyle.medallion(key) == null:
			key = "alert_event"
		var b := GezStyle.medallion_button(key, SIZE)
		b.position = Vector2(5.0, 5.0)
		holder.add_child(b)
		var tip := str(a.get("tooltip", ""))
		if tip.is_empty():
			tip = ADVICE.get(kind, "Click to inspect and respond.")
		if main_view != null:
			main_view.call("bind_tip", b, str(a.get("label", "Alert")), tip)
		var copy := a.duplicate()
		b.pressed.connect(func() -> void:
			if main_view != null:
				main_view.call("_on_alert_pressed", copy)
		)
	visible = not _glows.is_empty()
	set_process(visible)
	_place_t = 0.0

func _process(delta: float) -> void:
	# a slow, soft pulse; one sine for the whole row keeps it cheap
	_t += delta
	_place_t -= delta
	if _place_t <= 0.0:
		_place_t = 0.2
		_place()
	var k := 0.62 + 0.38 * (0.5 + 0.5 * sin(_t * 2.4))
	for g in _glows:
		g.self_modulate.a = k
