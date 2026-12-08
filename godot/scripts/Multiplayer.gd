extends Control

# Phase 19 part 9: the multiplayer screens, as the owner picked them from
# mock-ups (4 Dec 2026, docs/mockups/multiplayer_*.jpg):
#   - "Play with Friends": a main-menu button opens one window with Host
#     online, Join by code and On this network side by side (pick A);
#   - the lobby on the map, like the nation picker: everyone clicks their
#     country on the map; players, rules and Start on the left, chat on the
#     right (pick B);
#   - in game, a Players window under the outliner: who is connected, what
#     everyone is waiting for, a desync notice, and chat (pick B).
# The Swift side (GezGodotMultiplayerBridge.swift) runs the lobby and the
# lockstep; LocalNet.gd carries local Wi-Fi games.

const LocalNetScript := preload("res://scripts/LocalNet.gd")
const TIME_LIMITS := [60, 180, 300, 600, 900]

var main: Control
var local_net: RefCounted
var player_name := ""
var _countries: Dictionary = {}   # tag -> {name, color, focus}
var _refresh_t := 0.0
var _chat_lines: Array = []
var _last_lobby_sig := ""
var _last_status_sig := ""
var _in_game := false

# Play with Friends
var friends_window: PanelContainer
var name_field: LineEdit
var code_field: LineEdit
var nearby_box: VBoxContainer
var friends_status: Label

# Lobby (on the map)
var lobby_panel: PanelContainer
var code_label: Label
var code_note: Label
var players_box: VBoxContainer
var search_field: LineEdit
var search_results: HFlowContainer
var mode_checks: Array = []
var limit_option: OptionButton
var ai_option: OptionButton
var game_option: OptionButton
var start_btn: Button
var lobby_status: Label
var _ai_keys: Array = []
var _game_indices: Array = []

# Chat (lobby) and Players (in game)
var chat_window: PanelContainer
var chat_box: VBoxContainer
var chat_field: LineEdit
var players_window: PanelContainer
var lobby_tab: Button            # shown while the lobby is tucked away
var leave_window: PanelContainer # "Leave the game?"
var _seen_chat := ""             # chat already seen in the Players window
var pw_players: VBoxContainer
var pw_waiting: Label
var pw_desync: Label
var pw_chat: VBoxContainer
var pw_field: LineEdit

func setup(host: Control) -> void:
	main = host
	name = "Multiplayer"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	player_name = OS.get_environment("USER")
	if player_name.is_empty():
		player_name = OS.get_environment("USERNAME")
	if player_name.is_empty():
		player_name = "Player"
	local_net = LocalNetScript.new(main.bridge, "")
	_build_friends_window()
	_build_lobby()
	_build_chat_window()
	_build_players_window()
	_build_leave_window()
	lobby_tab = _button(self, "Lobby", _show_lobby, 0, 17)
	lobby_tab.visible = false
	lobby_tab.tooltip_text = "Open the game lobby again."

func _bridge(method: String, args: Array = [], fallback: Variant = null) -> Variant:
	return main.call("_call_bridge", method, args, fallback)

# ---------- small builders ----------

func _window(title: String, width: float, closable := true, on_close := Callable()) -> Array:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(width, 0)
	p.visible = false
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(p)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	p.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var t := GezStyle.title(title)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	if closable:
		head.add_child(GezStyle.close_button(on_close if on_close.is_valid() else func() -> void: p.visible = false))
	return [p, col]

func _card(parent: Control) -> VBoxContainer:
	var c := PanelContainer.new()
	c.theme_type_variation = "Card"
	parent.add_child(c)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	c.add_child(v)
	return v

func _label(parent: Control, text: String, size := 17, color := GezTheme.INK, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", GezStyle.fs(size))
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l

func _heading(parent: Control, text: String, size := 19) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = "Heading"
	l.add_theme_font_size_override("font_size", GezStyle.fs(size))
	parent.add_child(l)
	return l

func _button(parent: Control, text: String, on_press: Callable, width := 0.0, size := 18) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", GezStyle.fs(size))
	if width > 0.0:
		b.custom_minimum_size = Vector2(width, 40)
	b.pressed.connect(func() -> void:
		main.call("play_ui_sfx")
		on_press.call())
	parent.add_child(b)
	return b

func _row(parent: Control, sep := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	parent.add_child(h)
	return h

func _swatch(parent: Control, color: Color, size := Vector2(24, 28)) -> void:
	var c := ColorRect.new()
	c.color = color
	c.custom_minimum_size = size
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(c)

func _clear(node: Node) -> void:
	for c in node.get_children():
		c.queue_free()

# ---------- Play with Friends (main menu, pick A) ----------

func _build_friends_window() -> void:
	var w := _window("Play with Friends", 820)
	friends_window = w[0]
	var col: VBoxContainer = w[1]
	_label(col, "Your name for the others:", 17, GezTheme.INK_SOFT)
	name_field = LineEdit.new()
	name_field.text = player_name
	name_field.max_length = 24
	name_field.add_theme_font_size_override("font_size", GezStyle.fs(18))
	name_field.text_changed.connect(func(t: String) -> void: player_name = t)
	col.add_child(name_field)
	var cards := _row(col, 12)
	var a := _card(cards)
	a.custom_minimum_size = Vector2(250, 300)
	_heading(a, "Host online")
	_label(a, "Open a game on the internet. Friends anywhere join with the short code you get.", 16, GezTheme.INK, true)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	a.add_child(gap)
	_button(a, "Host a Game", _host_online, 220)
	_label(a, "Through Epic Online Services: no account needed.", 14, GezTheme.INK_SOFT, true)
	var b := _card(cards)
	b.custom_minimum_size = Vector2(250, 300)
	_heading(b, "Join by code")
	_label(b, "Type the code your friend reads out, like KZ7-QM4.", 16, GezTheme.INK, true)
	code_field = LineEdit.new()
	code_field.placeholder_text = "KZ7-QM4"
	code_field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	code_field.max_length = 9
	code_field.add_theme_font_size_override("font_size", GezStyle.fs(26))
	code_field.text_submitted.connect(func(_t: String) -> void: _join_by_code())
	b.add_child(code_field)
	_button(b, "Join", _join_by_code, 220)
	var c := _card(cards)
	c.custom_minimum_size = Vector2(250, 300)
	_heading(c, "On this network")
	_label(c, "Computers on the same Wi-Fi, no internet needed.", 16, GezTheme.INK, true)
	nearby_box = VBoxContainer.new()
	nearby_box.add_theme_constant_override("separation", 4)
	c.add_child(nearby_box)
	var gap2 := Control.new()
	gap2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.add_child(gap2)
	_button(c, "Host on This Network", _host_local, 220)
	friends_status = _label(col, "", 16, GezTheme.BAD, true)

func open_play_with_friends() -> void:
	friends_window.visible = true
	friends_window.position = Vector2(clampf(size.x - 860.0, 520.0, 560.0), 110.0)
	friends_status.text = ""
	var why := str(_bridge("mpOnlineAvailability", [], ""))
	if not why.is_empty():
		friends_status.text = why
	local_net.call("listen")
	_refresh_nearby()

func _name() -> String:
	var n := name_field.text.strip_edges()
	return n if not n.is_empty() else "Player"

func _host_online() -> void:
	var code := str(_bridge("mpHostOnline", [_name()], ""))
	if code.is_empty():
		_show_friends_notices()
		return
	_enter_lobby()

func _join_by_code() -> void:
	var typed := code_field.text.strip_edges()
	if typed.is_empty():
		return
	# A game on this network with that code? Join it directly.
	if local_net.call("join_code", typed) == "":
		_bridge("mpJoinLocal", [_name()])
		_enter_lobby()
		return
	if bool(_bridge("mpJoinOnline", [_name(), typed], false)):
		_enter_lobby()
	else:
		_show_friends_notices()
		if friends_status.text.is_empty():
			friends_status.text = "That isn't a join code: six letters and numbers, like KZ7-QM4."

func _host_local() -> void:
	var code := str(_bridge("mpHostLocal", [_name()], ""))
	var err: String = local_net.call("start_host", code, _name())
	if not err.is_empty():
		friends_status.text = err
		_bridge("mpLeave")
		return
	_enter_lobby()

func _join_nearby(address: String, port: int) -> void:
	_bridge("mpJoinLocal", [_name()])
	var err: String = local_net.call("join", address, port)
	if not err.is_empty():
		friends_status.text = err
		return
	_enter_lobby()

func _show_friends_notices() -> void:
	var lobby: Dictionary = _bridge("mpLobby", [], {})
	var notices: Array = lobby.get("notices", [])
	if not notices.is_empty():
		friends_status.text = str(notices[-1])

func _refresh_nearby() -> void:
	_clear(nearby_box)
	var games: Array = local_net.call("game_list")
	if games.is_empty():
		_label(nearby_box, "No games heard yet.", 15, GezTheme.INK_SOFT)
		return
	for g in games:
		var r := _row(nearby_box)
		var l := _label(r, "%s (%s)" % [g["name"], g["code"]], 15)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var addr: String = g["address"]
		var port: int = g["port"]
		_button(r, "Join", func() -> void: _join_nearby(addr, port), 0, 15)

# ---------- Lobby on the map (pick B) ----------

func _build_lobby() -> void:
	var w := _window("Game Lobby", 500, true, _tuck_lobby)
	lobby_panel = w[0]
	var col: VBoxContainer = w[1]
	var r := _row(col, 10)
	code_note = _label(r, "Join code", 17, GezTheme.INK_SOFT)
	code_label = _label(r, "", 30, GezTheme.ACCENT)
	code_label.add_theme_font_override("font", GezTheme.caps_font())
	_button(r, "Copy", func() -> void: DisplayServer.clipboard_set(code_label.text), 0, 15)
	var pc := _card(col)
	players_box = pc
	var pick_row := _row(col, 8)
	var pick_lbl := _label(pick_row, "Click your country on the map, or search:", 16, GezTheme.INK_SOFT)
	pick_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var custom_lobby_btn := _button(pick_row, "✦ Custom nation…", _open_lobby_custom_designer, 0, 15)
	custom_lobby_btn.tooltip_text = "Design or load a custom nation for this multiplayer game."
	search_field = LineEdit.new()
	search_field.placeholder_text = "Search all countries by name or tag…"
	search_field.add_theme_font_size_override("font_size", GezStyle.fs(17))
	search_field.text_changed.connect(_on_search)
	col.add_child(search_field)
	search_results = HFlowContainer.new()
	col.add_child(search_results)
	var rules := _card(col)
	_heading(rules, "Rules (the host decides)")
	_label(rules, "When a player fights a battle by hand:", 16, GezTheme.INK_SOFT)
	var group := ButtonGroup.new()
	for spec in [["pause", "Everyone pauses, up to a time limit"], ["autoResolve", "Auto-resolve only"], ["watch", "Everyone pauses and watches"]]:
		var cb := CheckBox.new()
		cb.text = spec[1]
		cb.button_group = group
		cb.add_theme_font_size_override("font_size", GezStyle.fs(16))
		var key: String = spec[0]
		cb.pressed.connect(func() -> void: _set_mode(key))
		cb.set_meta("key", key)
		rules.add_child(cb)
		mode_checks.append(cb)
	var lr := _row(rules)
	_label(lr, "Time limit", 16).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	limit_option = OptionButton.new()
	for secs in TIME_LIMITS:
		limit_option.add_item("%d minute%s" % [secs / 60, "" if secs == 60 else "s"])
	limit_option.item_selected.connect(func(i: int) -> void: _set_mode(_current_mode()))
	lr.add_child(limit_option)
	var ar := _row(rules)
	_label(ar, "AI behaviour", 16).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ai_option = OptionButton.new()
	ai_option.item_selected.connect(func(i: int) -> void:
		if i < _ai_keys.size():
			_bridge("mpLobbyCommand", ["ai", _ai_keys[i], 0]))
	ar.add_child(ai_option)
	var gr := _row(rules)
	_label(gr, "Game", 16).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	game_option = OptionButton.new()
	game_option.item_selected.connect(_on_game_choice)
	gr.add_child(game_option)
	lobby_status = _label(col, "", 16, GezTheme.INK_SOFT, true)
	var bottom := _row(col, 10)
	_button(bottom, "Leave", _ask_leave, 120, 17)
	var s := Control.new()
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(s)
	start_btn = _button(bottom, "Start Game", func() -> void: _bridge("mpLobbyCommand", ["start", "", 0]), 180, 19)

func _build_chat_window() -> void:
	var w := _window("Chat", 320, false)
	chat_window = w[0]
	var col: VBoxContainer = w[1]
	chat_box = VBoxContainer.new()
	col.add_child(chat_box)
	chat_field = LineEdit.new()
	chat_field.placeholder_text = "Say something…"
	chat_field.add_theme_font_size_override("font_size", GezStyle.fs(16))
	chat_field.text_submitted.connect(func(t: String) -> void:
		_bridge("mpLobbyCommand", ["chat", t, 0])
		chat_field.text = "")
	col.add_child(chat_field)

func _enter_lobby() -> void:
	friends_window.visible = false
	if main.title_screens != null:
		main.title_screens.call("hide_screens")
	if main.nation_picker_panel != null:
		main.nation_picker_panel.visible = false
	_load_countries()
	_ai_keys.clear()
	ai_option.clear()
	for o in _bridge("getAISettingOptions", [], []):
		ai_option.add_item(str(o.get("title", "")))
		_ai_keys.append(str(o.get("key", "")))
	lobby_panel.visible = true
	lobby_panel.position = Vector2(12, 100)
	lobby_tab.visible = false
	chat_window.visible = true
	_place_chat_window.call_deferred()
	_last_lobby_sig = ""
	_refresh_lobby()

func lobby_open() -> bool:
	return lobby_panel != null and lobby_panel.visible

## Main.gd: a country was clicked on the map while the lobby is open.
func _open_lobby_custom_designer() -> void:
	if main == null:
		return
	var ui = main.get("custom_nation_ui")
	if ui == null:
		return
	ui.call("open_designer", {}, true, func(design_json: String) -> void:
		_bridge("mpLobbyCommand", ["custom_nation", design_json, 0])
		_last_lobby_sig = ""
		_refresh_lobby()
	)


func pick_country(tag: String) -> void:
	if tag.is_empty():
		return
	_bridge("mpLobbyCommand", ["pick", tag, 0])

func _load_countries() -> void:
	_countries.clear()
	for c in _bridge("getAllCountries", [], []):
		_countries[str(c.get("tag", ""))] = {
			"name": str(c.get("name", "")),
			"color": Color8(int(c.get("colorR", 150)), int(c.get("colorG", 130)), int(c.get("colorB", 100))),
			"focus": Vector2(float(c.get("focusX", 0.0)), float(c.get("focusY", 0.0))),
		}

func _on_search(text: String) -> void:
	_clear(search_results)
	var q := text.strip_edges().to_lower()
	if q.length() < 2:
		return
	var shown := 0
	for tag in _countries.keys():
		var n: String = _countries[tag]["name"]
		if n.to_lower().contains(q) or String(tag).to_lower() == q:
			var t: String = tag
			_button(search_results, n, func() -> void:
				pick_country(t)
				search_field.text = ""
				_clear(search_results), 0, 15)
			shown += 1
			if shown >= 6:
				break

func _current_mode() -> String:
	for cb in mode_checks:
		if cb.button_pressed:
			return cb.get_meta("key")
	return "pause"

func _set_mode(key: String) -> void:
	var secs: int = TIME_LIMITS[clampi(limit_option.selected, 0, TIME_LIMITS.size() - 1)]
	_bridge("mpLobbyCommand", ["battle_mode", key, secs])

func _on_game_choice(i: int) -> void:
	if i <= 0 or i - 1 >= _game_indices.size():
		return
	_bridge("mpLobbyCommand", ["continue", "", _game_indices[i - 1]])

## The lobby's X tucks it away (to look at the map); a small "Lobby"
## button brings it back. Only Leave leaves, and it asks first.
func _tuck_lobby() -> void:
	lobby_panel.visible = false
	lobby_tab.text = "Lobby  " + code_label.text if not code_label.text.is_empty() else "Lobby"
	lobby_tab.position = Vector2(12, 100)
	lobby_tab.visible = true

func _show_lobby() -> void:
	lobby_tab.visible = false
	lobby_panel.visible = true
	lobby_panel.move_to_front()
	_place_chat_window.call_deferred()

## The lobby chat sits beside the lobby, at the bottom, so it never covers
## the join code.
func _place_chat_window() -> void:
	if chat_window == null or not chat_window.visible:
		return
	var x := lobby_panel.position.x + lobby_panel.size.x + 12.0
	if x + chat_window.size.x > size.x - 8.0:
		x = size.x - chat_window.size.x - 8.0
	chat_window.position = Vector2(x, size.y - chat_window.size.y - 16.0)

func _build_leave_window() -> void:
	var w := _window("Leave the game?", 380, false)
	leave_window = w[0]
	var col: VBoxContainer = w[1]
	_label(col, "You will go back to the main menu.", 16)
	_label(col, "The others carry on; the computer runs", 16)
	_label(col, "your country until you rejoin.", 16)
	var r := _row(col, 12)
	_button(r, "Stay", func() -> void: leave_window.visible = false, 150, 17)
	_button(r, "Leave", func() -> void:
		leave_window.visible = false
		_leave(), 150, 17)

## Chat is kept to its last 50 lines, so a count alone stops changing;
## the count plus the newest line changes whenever someone writes.
func _chat_sig(d: Dictionary) -> String:
	var msgs: Array = d.get("messages", [])
	return "" if msgs.is_empty() else str(msgs.size()) + "|" + str(msgs.back())

func _ask_leave() -> void:
	leave_window.visible = true
	leave_window.move_to_front()
	_center_leave_window.call_deferred()

func _center_leave_window() -> void:
	leave_window.reset_size()
	leave_window.position = ((size - leave_window.size) * 0.5).floor()

func _leave() -> void:
	_bridge("mpLeave")
	local_net.call("stop")
	lobby_panel.visible = false
	lobby_tab.visible = false
	leave_window.visible = false
	chat_window.visible = false
	players_window.visible = false
	_in_game = false
	_seen_chat = ""
	_chat_lines.clear()
	main.call("set_side_visible", "globe", false)
	if main.title_screens != null:
		main.title_screens.call("show_menu")

func _refresh_lobby() -> void:
	var d: Dictionary = _bridge("mpLobby", [], {})
	if not bool(d.get("active", false)):
		return
	_take_messages(d)
	var phase := str(d.get("phase", "lobby"))
	if phase.begins_with("ended"):
		lobby_status.text = phase.substr(7)
		start_btn.disabled = true
		return
	var sig := JSON.stringify([d.get("players", []), d.get("battleMode", ""), d.get("timeLimit", 0), d.get("aiSetting", ""), d.get("startBlocker", ""), d.get("status", ""), d.get("continuing", false), d.get("savedSeats", [])])
	if sig == _last_lobby_sig:
		return
	_last_lobby_sig = sig
	var is_host := str(d.get("role", "")) == "host"
	var kind := str(d.get("kind", ""))
	code_label.text = str(d.get("code", ""))
	code_note.text = "Join code" if kind == "online" else "Network code"
	_clear(players_box)
	var players: Array = d.get("players", [])
	_heading(players_box, "Players (%d of 8)" % players.size())
	for p in players:
		var r := _row(players_box, 8)
		_swatch(r, GezTheme.GOOD if bool(p.get("connected", true)) else GezTheme.BAD, Vector2(12, 12))
		var tag := str(p.get("tag", ""))
		var is_custom := bool(p.get("isCustom", false))
		if is_custom:
			var c_flag_tex := CustomFlagRenderer.render_from_json(str(p.get("customFlagJson", "")))
			if c_flag_tex != null:
				var tr := TextureRect.new()
				tr.texture = c_flag_tex
				tr.custom_minimum_size = Vector2(24, 18)
				tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				r.add_child(tr)
			else:
				_swatch(r, Color(0.55, 0.50, 0.40))
		else:
			_swatch(r, _countries[tag]["color"] if _countries.has(tag) else Color(0.55, 0.50, 0.40))
		var nm := _label(r, str(p.get("name", "")) + ("  (host)" if bool(p.get("isHost", false)) else ""), 17)
		nm.custom_minimum_size = Vector2(150, 0)
		var cname: String
		if is_custom:
			var pts := int(p.get("customPoints", 0))
			var star := " ★" if bool(p.get("customWithinBudget", false)) else ""
			cname = "%s (custom · %d pts%s)" % [str(p.get("country", tag)), pts, star]
		else:
			cname = _countries[tag]["name"] if _countries.has(tag) else "— picking —"
		_label(r, cname, 17, GezTheme.ACCENT if (is_custom or _countries.has(tag)) else GezTheme.INK_SOFT)
	var seats: Array = d.get("savedSeats", [])
	if not seats.is_empty():
		var names: PackedStringArray = []
		for seat in seats:
			names.append("%s: %s" % [seat.get("name", ""), _countries.get(str(seat.get("tag", "")), {}).get("name", seat.get("tag", ""))])
		_label(players_box, "Saved seats: " + ", ".join(names), 14, GezTheme.INK_SOFT, true)
	var mode := str(d.get("battleMode", "pause"))
	for cb in mode_checks:
		cb.set_pressed_no_signal(cb.get_meta("key") == mode)
		cb.disabled = not is_host
	var secs := int(d.get("timeLimit", 300))
	var li := TIME_LIMITS.find(secs)
	limit_option.select(li if li >= 0 else 2)
	limit_option.disabled = not is_host or mode == "autoResolve"
	var ai_i := _ai_keys.find(str(d.get("aiSetting", "")))
	if ai_i >= 0:
		ai_option.select(ai_i)
	ai_option.disabled = not is_host
	game_option.clear()
	game_option.add_item("New game, 30 May 1453")
	_game_indices.clear()
	if is_host:
		for s in d.get("saves", []):
			if bool(s.get("loadable", false)):
				game_option.add_item("%s (%s)%s" % [s.get("name", ""), s.get("date", ""), " · multiplayer" if bool(s.get("multiplayer", false)) else ""])
				_game_indices.append(int(s.get("index", 0)))
	game_option.disabled = not is_host
	if bool(d.get("continuing", false)) and game_option.item_count > 1:
		game_option.select(game_option.selected if game_option.selected > 0 else 1)
	var blocker := str(d.get("startBlocker", ""))
	start_btn.visible = is_host
	start_btn.disabled = not blocker.is_empty()
	var status := str(d.get("status", ""))
	lobby_status.text = blocker if is_host else ("Waiting for the host to start." if status.is_empty() else status)

# ---------- chat lines ----------

func _take_messages(d: Dictionary) -> void:
	var msgs: Array = d.get("messages", [])
	for n in d.get("notices", []):
		_chat_lines.append("· " + str(n))
	_chat_lines = _chat_lines.slice(maxi(0, _chat_lines.size() - 30))
	var lines: Array = msgs.slice(maxi(0, msgs.size() - 8))
	for n in _chat_lines.slice(maxi(0, _chat_lines.size() - 3)):
		lines.append(n)
	var target := chat_box if not _in_game else pw_chat
	if target == null:
		return
	var sig := JSON.stringify(lines)
	if target.get_meta("sig", "") == sig:
		return
	target.set_meta("sig", sig)
	_clear(target)
	for l in lines:
		var lab := _label(target, str(l), 15, GezTheme.INK_SOFT if str(l).begins_with("· ") else GezTheme.INK, true)
		lab.custom_minimum_size = Vector2(280, 0)

# ---------- in game: the Players window (pick B) ----------

func _build_players_window() -> void:
	var w := _window("Players", 350)
	players_window = w[0]
	var col: VBoxContainer = w[1]
	pw_players = VBoxContainer.new()
	col.add_child(pw_players)
	var c := _card(col)
	pw_waiting = _label(c, "", 15, GezTheme.ACCENT, true)
	pw_desync = _label(col, "", 15, GezTheme.BAD, true)
	pw_chat = VBoxContainer.new()
	col.add_child(pw_chat)
	pw_field = LineEdit.new()
	pw_field.placeholder_text = "Say something…"
	pw_field.add_theme_font_size_override("font_size", GezStyle.fs(16))
	pw_field.text_submitted.connect(func(t: String) -> void:
		_bridge("mpLobbyCommand", ["chat", t, 0])
		pw_field.text = "")
	col.add_child(pw_field)

func toggle_players_window() -> void:
	players_window.visible = not players_window.visible
	if players_window.visible:
		_place_players_window()
		_last_status_sig = ""
		_refresh_game()

## Bottom-left of the map, clear of the outliner (which grows with your
## armies and used to cover this window's title and close button).
func _place_players_window() -> void:
	players_window.reset_size()
	players_window.position = Vector2(12.0, size.y - players_window.size.y - 16.0)
	players_window.move_to_front()

func _on_game_started() -> void:
	_in_game = true
	lobby_panel.visible = false
	lobby_tab.visible = false
	leave_window.visible = false
	chat_window.visible = false
	main.call("set_side_visible", "globe", true)
	main.call("_after_world_replaced")
	# Closed at the start: the globe medallion opens it and shows "!" when
	# someone writes, someone is waiting, or the games drift apart.
	players_window.visible = false
	_last_status_sig = ""

func _refresh_game() -> void:
	var d: Dictionary = _bridge("mpGameStatus", [], {})
	if not bool(d.get("active", false)):
		var lobby: Dictionary = _bridge("mpLobby", [], {})
		var phase := str(lobby.get("phase", ""))
		if phase.begins_with("ended"):
			pw_desync.text = phase.substr(7)
		return
	_take_messages(d)
	var waiting := str(d.get("waitingFor", ""))
	var desync := str(d.get("desync", ""))
	var count_bad := 0
	for p in d.get("players", []):
		if not bool(p.get("connected", true)):
			count_bad += 1
	_seen_chat = _chat_sig(d)
	main.call("set_side_badge", "globe", "" if waiting.is_empty() and desync.is_empty() else "!")
	var sig := JSON.stringify([d.get("players", []), waiting, desync])
	if sig == _last_status_sig:
		return
	_last_status_sig = sig
	_clear(pw_players)
	for p in d.get("players", []):
		var r := _row(pw_players, 6)
		_swatch(r, GezTheme.GOOD if bool(p.get("connected", true)) else GezTheme.BAD, Vector2(12, 12))
		var tag := str(p.get("tag", ""))
		_swatch(r, _countries[tag]["color"] if _countries.has(tag) else Color(0.55, 0.5, 0.4))
		var v := VBoxContainer.new()
		v.custom_minimum_size = Vector2(250, 0)
		r.add_child(v)
		_label(v, str(p.get("name", "")), 16)
		var cname: String = _countries[tag]["name"] if _countries.has(tag) else tag
		_label(v, cname + ("" if bool(p.get("connected", true)) else " · AI until they rejoin"), 14, GezTheme.INK_SOFT)
	pw_waiting.get_parent().get_parent().visible = not waiting.is_empty()
	pw_waiting.text = waiting
	pw_desync.visible = not desync.is_empty()
	pw_desync.text = desync + " Save, then continue the save together to carry on." if not desync.is_empty() else ""

# ---------- every frame ----------

func _process(delta: float) -> void:
	if main == null or main.bridge == null:
		return
	if local_net.get("bridge") == null:
		local_net.set("bridge", main.bridge)
	local_net.call("poll", delta)
	if bool(_bridge("mpPump", [], false)):
		_on_game_started()
	_refresh_t -= delta
	if _refresh_t > 0.0:
		return
	_refresh_t = 0.25
	if friends_window.visible:
		_refresh_nearby()
	if lobby_panel.visible:
		_refresh_lobby()
		_place_chat_window()
	if _in_game:
		if players_window.visible:
			_refresh_game()
			_place_players_window()
		else:
			var d: Dictionary = _bridge("mpGameStatus", [], {})
			var news := _chat_sig(d) != _seen_chat
			main.call("set_side_badge", "globe", "" if not news and str(d.get("waitingFor", "")).is_empty() and str(d.get("desync", "")).is_empty() else "!")
		_follow_watched_battle()

## Watch mode: another player's battle opens here too, and closes when it ends.
func _follow_watched_battle() -> void:
	var bv: Control = main.battle_view
	if bv == null:
		return
	var active := bool(_bridge("isTacticalBattleActive", [], false))
	if active and not bv.visible:
		bv.call("open_battle")
	elif not active and bv.visible and not bool(bv.get("result_panel").visible if bv.get("result_panel") != null else false):
		bv.call("close_battle")
		main.call("_on_tactical_battle_closed")
