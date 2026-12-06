extends Control

var main: Node = null
var wars_panel: PanelContainer
var peace_modal: PanelContainer
var show_all_wars: bool = false
var toggle_scope_btn: Button
var content_box: VBoxContainer
var feedback_label: Label
var peace_box: VBoxContainer

# Peace modal state
var active_peace_war_id: String = ""
var selected_provinces: Dictionary = {} # prov_idx -> true
# Phase 22: the enemy to make peace with (-1: their war leader) and the new demands.
var peace_target: int = -1
var demand_humiliate: bool = false
var demand_religion: bool = false
var indemnity_amount: float = 0.0
var include_reparations: bool = false
var subject_mode: int = 0 # 0=none, 1=vassal, 2=tributary
var selected_releases: Dictionary = {} # country_idx -> true
var selected_annuls: Dictionary = {} # country_idx -> true
var peace_feedback: String = ""
var _last_wars_sig: String = ""
var _last_peace_sig: String = ""

func setup(p_main: Node) -> void:
	main = p_main
	name = "WarsAndPeaceLayer"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_build_wars_panel()
	_build_peace_modal()

func _build_wars_panel() -> void:
	wars_panel = PanelContainer.new()
	wars_panel.name = "WarsOverviewWindow"
	wars_panel.visible = false
	wars_panel.custom_minimum_size = Vector2(490.0, 520.0)
	wars_panel.position = Vector2(12.0, 92.0)
	wars_panel.add_theme_stylebox_override("panel", main.call("_make_panel_style"))
	add_child(wars_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	wars_panel.add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)
	var title := main.call("_make_label", "Wars & Peace", Color(0.97, 0.90, 0.68), 18) as Label
	GezStyle.as_title(title)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	toggle_scope_btn = Button.new()
	toggle_scope_btn.text = "My Wars"
	toggle_scope_btn.pressed.connect(func() -> void:
		show_all_wars = not show_all_wars
		toggle_scope_btn.text = "All World Wars" if show_all_wars else "My Wars"
		refresh()
	)
	header.add_child(toggle_scope_btn)

	var close_btn := GezStyle.medallion_button("close", 30.0)
	close_btn.pressed.connect(close_window)
	header.add_child(close_btn)

	feedback_label = main.call("_make_label", "", Color(0.96, 0.78, 0.42), 12)
	feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback_label.visible = false
	vbox.add_child(feedback_label)

	vbox.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(466.0, 460.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	content_box = VBoxContainer.new()
	content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_box.add_theme_constant_override("separation", 8)
	scroll.add_child(content_box)

# Phase 22 (owner's pick A, 5 Dec 2026): a wide peace window over the Wars
# window, the accept meter on top, demands on the left, reasons on the right,
# Send always visible.
const PEACE_SIZE := Vector2(900.0, 744.0)
const SECTION_COL := Color(0.85, 0.72, 0.42)
const GOOD_COL := Color(0.56, 0.82, 0.48)
const BAD_COL := Color(0.90, 0.45, 0.37)
const TEXT_COL := Color(0.91, 0.86, 0.75)
const DIM_COL := Color(0.66, 0.60, 0.50)

## The accept meter: red (refuse) to green (accept), a tick at "yes" and a
## needle at the offer's score (±50 points fill the bar).
class PeaceMeter extends Control:
	var score: int = 0
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var cols := [Color(0.48, 0.14, 0.11), Color(0.64, 0.31, 0.16), Color(0.69, 0.54, 0.23), Color(0.31, 0.48, 0.20), Color(0.18, 0.42, 0.17)]
		var n := cols.size() - 1
		for i in range(n):
			var x0 := w * float(i) / n
			var x1 := w * float(i + 1) / n
			draw_polygon(PackedVector2Array([Vector2(x0, 4), Vector2(x1, 4), Vector2(x1, h - 4), Vector2(x0, h - 4)]),
				PackedColorArray([cols[i], cols[i + 1], cols[i + 1], cols[i]]))
		draw_rect(Rect2(0, 4, w, h - 8), Color(0.79, 0.65, 0.35), false, 1.5)
		draw_line(Vector2(w * 0.5, 0), Vector2(w * 0.5, h), Color(0.96, 0.89, 0.72), 2.0)
		var t := clampf((float(score) + 50.0) / 100.0, 0.0, 1.0)
		var x := w * t
		draw_colored_polygon(PackedVector2Array([Vector2(x - 9, -6), Vector2(x + 9, -6), Vector2(x, 8)]), Color.WHITE)

var peace_meter: PeaceMeter
var _wars_was_open := false

func _build_peace_modal() -> void:
	peace_modal = PanelContainer.new()
	peace_modal.name = "PeaceNegotiationModal"
	peace_modal.visible = false
	peace_modal.add_theme_stylebox_override("panel", main.call("_make_panel_style"))
	add_child(peace_modal)

	peace_box = VBoxContainer.new()
	peace_box.add_theme_constant_override("separation", 6)
	peace_modal.add_child(peace_box)

## Fits the window under the menu bar on small screens too (1280 x 800).
func _place_peace_modal() -> void:
	var vp := get_viewport_rect().size
	var sz := Vector2(minf(PEACE_SIZE.x, vp.x - 28.0), minf(PEACE_SIZE.y, vp.y - 110.0))
	peace_modal.custom_minimum_size = sz
	peace_modal.size = sz
	peace_modal.position = Vector2(12.0, 92.0)

func _close_peace() -> void:
	peace_modal.visible = false
	active_peace_war_id = ""
	_last_peace_sig = ""
	if _wars_was_open:
		wars_panel.visible = true
		refresh()

func is_open() -> bool:
	return wars_panel.visible or peace_modal.visible

func toggle_window() -> void:
	wars_panel.visible = not wars_panel.visible
	if wars_panel.visible:
		feedback_label.visible = false
		refresh()

func close_window() -> void:
	wars_panel.visible = false
	peace_modal.visible = false
	active_peace_war_id = ""

func open_wars_window() -> void:
	wars_panel.visible = true
	feedback_label.visible = false
	refresh()

func open_peace_for_war(war_id: String) -> void:
	if war_id.is_empty():
		open_wars_window()
		return
	active_peace_war_id = war_id
	peace_target = -1
	demand_humiliate = false
	demand_religion = false
	selected_provinces.clear()
	indemnity_amount = 0.0
	include_reparations = false
	subject_mode = 0
	selected_releases.clear()
	selected_annuls.clear()
	peace_feedback = ""
	_wars_was_open = wars_panel.visible
	wars_panel.visible = false
	_place_peace_modal()
	peace_modal.visible = true
	_refresh_peace_modal()

func refresh_if_open() -> void:
	if wars_panel.visible:
		refresh()
	if peace_modal.visible and not active_peace_war_id.is_empty():
		_refresh_peace_modal()

func refresh() -> void:
	if main == null or not wars_panel.visible:
		return
	var d_var: Variant = main.call("_call_bridge", "getWarsDetails", [show_all_wars], {})
	var d: Dictionary = d_var if d_var is Dictionary else {}
	if not bool(d.get("hasPlayer", false)):
		return

	var sig := "%s|%s" % [str(show_all_wars), var_to_str(d)]
	if sig == _last_wars_sig and content_box.get_child_count() > 0:
		return
	_last_wars_sig = sig

	main.call("_clear_children", content_box)

	# Pending Incoming Peace Offers
	var offers: Array = d.get("pendingOffers", [])
	if not offers.is_empty():
		content_box.add_child(main.call("_make_label", "Incoming Peace Offers (%d)" % offers.size(), Color(0.98, 0.45, 0.40), 14))
		for offer_v in offers:
			if offer_v is Dictionary:
				_add_pending_offer_card(offer_v)
		content_box.add_child(HSeparator.new())

	# Wars list
	var wars: Array = d.get("wars", [])
	if wars.is_empty():
		content_box.add_child(main.call("_make_label", "No active wars.", Color(0.80, 0.75, 0.66), 13))
	else:
		for war_v in wars:
			if war_v is Dictionary:
				_add_war_card(war_v)
				content_box.add_child(HSeparator.new())

func _add_pending_offer_card(offer: Dictionary) -> void:
	var card := PanelContainer.new()
	card.theme_type_variation = "Card"
	content_box.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	v.add_child(top)

	var arms := TextureRect.new()
	arms.custom_minimum_size = Vector2(24.0, 20.0)
	arms.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arms.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	arms.texture = main.call(
		"_get_country_arms_texture",
		str(offer.get("senderTag", "")),
		int(offer.get("senderColorR", 196)),
		int(offer.get("senderColorG", 182)),
		int(offer.get("senderColorB", 150))
	)
	top.add_child(arms)

	var head := "%s proposes peace:" % str(offer.get("senderName", ""))
	if bool(offer.get("youGain", false)) and not bool(offer.get("isWhitePeace", true)):
		head = "%s offers you:" % str(offer.get("senderName", ""))
	elif not bool(offer.get("isWhitePeace", true)):
		head = "%s demands:" % str(offer.get("senderName", ""))
	top.add_child(main.call("_make_label", head, Color(0.97, 0.90, 0.68), 14))
	if bool(offer.get("isSeparatePeace", false)):
		v.add_child(main.call("_make_label", "  Separate peace: only one country leaves the war.", Color(0.78, 0.74, 0.66), 12))

	if bool(offer.get("isWhitePeace", true)):
		v.add_child(main.call("_make_label", "  • White Peace", Color(0.88, 0.86, 0.80), 12))
	else:
		for lbl_v in offer.get("demandLabels", []):
			v.add_child(main.call("_make_label", "  • " + str(lbl_v), Color(0.92, 0.85, 0.74), 12))

	var war_id: String = str(offer.get("warID", ""))
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 8)
	v.add_child(btns)

	var accept_btn := Button.new()
	accept_btn.text = "Accept Peace"
	accept_btn.modulate = Color(0.75, 1.0, 0.75)
	accept_btn.pressed.connect(func() -> void:
		main.call("_call_bridge", "respondToPendingPeaceOffer", [war_id, true], false)
		main.call("_after_diplomacy_action", true)
	)
	btns.add_child(accept_btn)

	var decline_btn := Button.new()
	decline_btn.text = "Decline"
	decline_btn.modulate = Color(1.0, 0.75, 0.75)
	decline_btn.pressed.connect(func() -> void:
		main.call("_call_bridge", "respondToPendingPeaceOffer", [war_id, false], false)
		main.call("_after_diplomacy_action", false)
	)
	btns.add_child(decline_btn)

func _add_war_card(war: Dictionary) -> void:
	var card := VBoxContainer.new()
	card.add_theme_constant_override("separation", 4)
	content_box.add_child(card)

	var ws: int = int(war.get("warScorePct", 0))
	var battle_ws: int = int(war.get("battlePct", 0))
	var blk_ws: int = int(war.get("blockadePct", 0))
	var occ_ws: int = int(war.get("occupationPct", 0))
	var tick_ws: int = int(war.get("tickingPct", 0))

	var top := HBoxContainer.new()
	card.add_child(top)
	var wname := main.call("_make_label", str(war.get("name", "War")), Color(0.97, 0.90, 0.68), 15) as Label
	wname.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wname.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(wname)

	var ws_color := Color(0.45, 0.90, 0.45) if ws >= 0 else Color(0.95, 0.42, 0.38)
	var ws_lbl: Control = main.call("_make_label", "%+d%% WS" % ws, ws_color, 14)
	var ws_war_id: String = str(war.get("warID", ""))
	main.call("bind_breakdown", ws_lbl, func() -> Variant: return main.call("_call_bridge", "getWarScoreBreakdown", [ws_war_id], {}), "War Score Breakdown")
	top.add_child(ws_lbl)

	card.add_child(main.call("_make_label", "Since %s · Goal: %s" % [str(war.get("startDate", "")), str(war.get("warGoal", ""))], Color(0.78, 0.74, 0.66), 12))
	var bd_lbl: Control = main.call("_make_label", "Breakdown: Battles %+d%% · Blockades %+d%% · Occupation %+d%% · Ticking Goal %+d%%" % [battle_ws, blk_ws, occ_ws, tick_ws], Color(0.85, 0.82, 0.74), 12)
	main.call("bind_breakdown", bd_lbl, func() -> Variant: return main.call("_call_bridge", "getWarScoreBreakdown", [ws_war_id], {}), "War Score Breakdown")
	card.add_child(bd_lbl)

	var land_battles_var: Variant = war.get("recentLandBattles", [])
	var land_battles: Array = land_battles_var if land_battles_var is Array else []
	if not land_battles.is_empty():
		card.add_child(main.call("_make_label", "Land Battles (%d):" % land_battles.size(), Color(0.95, 0.84, 0.56), 12))
		for lb_v in land_battles:
			if lb_v is Dictionary:
				var lb: Dictionary = lb_v
				var att_tag: String = str(lb.get("attackerTag", ""))
				var def_tag: String = str(lb.get("defenderTag", ""))
				var win_tag: String = str(lb.get("winnerTag", "?"))
				var lose_tag: String = def_tag if win_tag == att_tag else att_tag
				var total_lost: int = int(lb.get("attackerLosses", 0)) + int(lb.get("defenderLosses", 0))
				var width: int = int(lb.get("frontlineWidth", 0))
				var flank_side: String = str(lb.get("flankingSide", "none"))
				var flank_txt := ""
				if flank_side == "attacker":
					flank_txt = " · %s flanked" % att_tag
				elif flank_side == "defender":
					flank_txt = " · %s flanked" % def_tag
				elif flank_side == "both":
					flank_txt = " · both flanks wrapped"
				var trap_txt := ""
				if bool(lb.get("destroyedNoRetreat", false)):
					trap_txt = " · Surrounded: army lost"
				elif bool(lb.get("wasStackwipe", false)):
					trap_txt = " · Army overrun"
				var width_txt := (" · Frontline %d" % width) if width > 0 else ""
				var lb_text: String = "%s (%s): %s beat %s · %dd · %d lost%s%s%s" % [
					str(lb.get("provinceName", "Province")),
					str(lb.get("date", "")),
					win_tag,
					lose_tag,
					int(lb.get("days", 1)),
					total_lost,
					width_txt,
					flank_txt,
					trap_txt
				]
				card.add_child(main.call("_make_label", "  • " + lb_text, Color(0.92, 0.88, 0.78), 11))

	var naval_battles_var: Variant = war.get("recentNavalBattles", [])
	var naval_battles: Array = naval_battles_var if naval_battles_var is Array else []
	if not naval_battles.is_empty():
		card.add_child(main.call("_make_label", "Naval Battles (%d):" % naval_battles.size(), Color(0.65, 0.88, 0.98), 12))
		for nb_v in naval_battles:
			if nb_v is Dictionary:
				var nb: Dictionary = nb_v
				var loser: String = str(nb.get("defenderTag", "")) if str(nb.get("winnerTag", "")) == str(nb.get("attackerTag", "")) else str(nb.get("attackerTag", ""))
				var sunk: int = int(nb.get("attackerShipsLost", 0)) + int(nb.get("defenderShipsLost", 0))
				var cap: int = int(nb.get("shipsCaptured", 0))
				var nb_text: String = "%s (%s): %s beat %s · %dd · %d sunk, %d cap" % [
					str(nb.get("seaZoneName", "Sea")),
					str(nb.get("date", "")),
					str(nb.get("winnerTag", "?")),
					loser,
					int(nb.get("days", 1)),
					sunk,
					cap
				]
				card.add_child(main.call("_make_label", "  • " + nb_text, Color(0.80, 0.90, 0.96), 11))

	_add_side_row(card, "Attackers", war.get("attackers", []))
	_add_side_row(card, "Defenders", war.get("defenders", []))

	# Occupied provinces
	var occupied: Array = war.get("occupiedProvinces", [])
	if not occupied.is_empty():
		var occ_row := HBoxContainer.new()
		occ_row.add_theme_constant_override("separation", 4)
		card.add_child(main.call("_make_label", "Occupied (%d):" % occupied.size(), Color(0.92, 0.78, 0.50), 12))
		var occ_wrap := HFlowContainer.new()
		occ_wrap.add_theme_constant_override("h_separation", 4)
		occ_wrap.add_theme_constant_override("v_separation", 4)
		card.add_child(occ_wrap)
		for occ_v in occupied:
			if not (occ_v is Dictionary):
				continue
			var o: Dictionary = occ_v
			var p_idx: int = int(o.get("provinceIndex", -1))
			var btn := Button.new()
			btn.text = "%s (%s→%s)" % [str(o.get("provinceName", "")), str(o.get("ownerTag", "")), str(o.get("occupierTag", ""))]
			btn.pressed.connect(func() -> void:
				main.call("_focus_and_select_province", p_idx)
			)
			occ_wrap.add_child(btn)

	if bool(war.get("playerIsParticipant", false)):
		var war_id: String = str(war.get("warID", ""))
		var enemy_idx: int = int(war.get("primaryEnemyIndex", -1))
		var enemy_tag: String = str(war.get("primaryEnemyTag", ""))

		var action_row := HBoxContainer.new()
		action_row.add_theme_constant_override("separation", 6)
		card.add_child(action_row)

		var neg_btn := Button.new()
		neg_btn.text = "Negotiate Peace"
		neg_btn.pressed.connect(func() -> void:
			open_peace_for_war(war_id)
		)
		action_row.add_child(neg_btn)

		if enemy_idx >= 0:
			var dip_btn := Button.new()
			dip_btn.text = "Inspect " + enemy_tag
			dip_btn.pressed.connect(func() -> void:
				main.call("_open_diplomacy_with", enemy_idx)
			)
			action_row.add_child(dip_btn)

		var allies: Array = war.get("uncalledAllies", [])
		for a_v in allies:
			if not (a_v is Dictionary):
				continue
			var a: Dictionary = a_v
			var ally_idx: int = int(a.get("countryIndex", -1))
			var ally_row := HBoxContainer.new()
			ally_row.add_theme_constant_override("separation", 6)
			card.add_child(ally_row)

			var a_arms := TextureRect.new()
			a_arms.custom_minimum_size = Vector2(20.0, 16.0)
			a_arms.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			a_arms.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			a_arms.texture = main.call("_get_country_arms_texture", str(a.get("tag", "")), int(a.get("colorR", 196)), int(a.get("colorG", 182)), int(a.get("colorB", 150)))
			ally_row.add_child(a_arms)

			var will_acc: bool = bool(a.get("willAccept", false))
			var a_lbl := main.call("_make_label", "%s (%s · %+d)" % [str(a.get("name", "")), "Accepts" if will_acc else "Declines", int(a.get("score", 0))], Color(0.86, 0.84, 0.78), 12) as Label
			a_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			a_lbl.tooltip_text = str(a.get("reasonsText", ""))
			ally_row.add_child(a_lbl)

			var call_btn := Button.new()
			call_btn.text = "Call to War"
			call_btn.pressed.connect(func() -> void:
				var c_var: Variant = main.call("_call_bridge", "callAllyToWar", [ally_idx, war_id], {})
				var c_res: Dictionary = c_var if c_var is Dictionary else {}
				feedback_label.text = str(c_res.get("message", ""))
				feedback_label.visible = not feedback_label.text.is_empty()
				main.call("_after_diplomacy_action", true)
			)
			ally_row.add_child(call_btn)

func _add_side_row(parent: VBoxContainer, title: String, members: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	row.add_child(main.call("_make_label", title + ":", Color(0.80, 0.75, 0.66), 12))

	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 6)
	row.add_child(flow)
	for m_v in members:
		if not (m_v is Dictionary):
			continue
		var m: Dictionary = m_v
		var chip := HBoxContainer.new()
		chip.add_theme_constant_override("separation", 3)
		flow.add_child(chip)
		var arms := TextureRect.new()
		arms.custom_minimum_size = Vector2(18.0, 14.0)
		arms.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		arms.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		arms.texture = main.call("_get_country_arms_texture", str(m.get("tag", "")), int(m.get("colorR", 196)), int(m.get("colorG", 182)), int(m.get("colorB", 150)))
		chip.add_child(arms)
		chip.add_child(main.call("_make_label", str(m.get("tag", "")), Color(0.92, 0.90, 0.84), 12))

func _csv_from_dict_keys(dict: Dictionary) -> String:
	var keys := dict.keys()
	keys.sort()
	var parts: PackedStringArray = PackedStringArray()
	for k in keys:
		parts.append(str(k))
	return ",".join(parts)

func _clear_peace_demands() -> void:
	selected_provinces.clear()
	indemnity_amount = 0.0
	include_reparations = false
	subject_mode = 0
	selected_releases.clear()
	selected_annuls.clear()
	demand_humiliate = false
	demand_religion = false

func _section(box: Container, text: String) -> void:
	var l := main.call("_make_label", text.to_upper(), SECTION_COL, 13) as Label
	box.add_child(l)

## One demand row: a tick box, its name, a dim note and its war-score cost.
func _demand_row(box: Container, text: String, note: String, cost_text: String, on: bool, enabled: bool, toggled: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	var chk := CheckBox.new()
	chk.text = text
	chk.button_pressed = on
	chk.disabled = not enabled
	chk.toggled.connect(toggled)
	row.add_child(chk)
	if not note.is_empty():
		row.add_child(main.call("_make_label", note, DIM_COL, 12))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)
	row.add_child(main.call("_make_label", cost_text, DIM_COL if not enabled else TEXT_COL, 14))

func _pair_row(box: Container, left: String, right: String, right_col: Color, bold := false) -> void:
	var row := HBoxContainer.new()
	box.add_child(row)
	var l := main.call("_make_label", left, TEXT_COL, 15 if bold else 14) as Label
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	row.add_child(main.call("_make_label", right, right_col, 15 if bold else 14))

func _refresh_peace_modal() -> void:
	if main == null or not peace_modal.visible or active_peace_war_id.is_empty():
		return
	var prov_csv := _csv_from_dict_keys(selected_provinces)
	var rel_csv := _csv_from_dict_keys(selected_releases)
	var ann_csv := _csv_from_dict_keys(selected_annuls)

	var d_var: Variant = main.call(
		"_call_bridge",
		"getPeaceNegotiationDetails",
		[active_peace_war_id, peace_target, prov_csv, indemnity_amount, include_reparations, subject_mode, rel_csv, ann_csv, demand_humiliate, demand_religion],
		{}
	)
	var d: Dictionary = d_var if d_var is Dictionary else {}
	if not bool(d.get("valid", false)):
		_close_peace()
		return

	var sig := "%s|%s" % [peace_feedback, var_to_str(d)]
	if sig == _last_peace_sig and peace_box.get_child_count() > 0:
		return
	_last_peace_sig = sig
	main.call("_clear_children", peace_box)

	# Header: title and close.
	var header := HBoxContainer.new()
	peace_box.add_child(header)
	var title := main.call("_make_label", "Peace with…", TEXT_COL, 18) as Label
	GezStyle.as_title(title)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_btn := GezStyle.medallion_button("close", 30.0)
	close_btn.pressed.connect(_close_peace)
	header.add_child(close_btn)

	# Enemy chips: whom to make peace with (separate peace with an ally).
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 8)
	peace_box.add_child(chips)
	for e_v in d.get("enemies", []):
		if not (e_v is Dictionary):
			continue
		var e: Dictionary = e_v
		var b := Button.new()
		var leader := bool(e.get("isLeader", false))
		b.text = "%s · %s" % [str(e.get("name", "")), "war leader" if leader else "ally (separate peace)"]
		b.icon = main.call("_get_country_arms_texture", str(e.get("tag", "")), int(e.get("colorR", 196)), int(e.get("colorG", 182)), int(e.get("colorB", 150)))
		b.expand_icon = false
		b.add_theme_constant_override("icon_max_width", 18)
		b.toggle_mode = true
		b.button_pressed = bool(e.get("selected", false))
		b.disabled = not bool(e.get("selectable", false))
		if b.disabled:
			b.tooltip_text = "Only a war leader can make a separate peace with an enemy's ally."
		var c_idx := int(e.get("countryIndex", -1))
		b.pressed.connect(func() -> void:
			if peace_target != c_idx:
				peace_target = c_idx
				_clear_peace_demands()
				peace_feedback = ""
			_refresh_peace_modal()
		)
		chips.add_child(b)
	var csp := Control.new()
	csp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chips.add_child(csp)
	var ws := int(d.get("warScorePct", 0))
	chips.add_child(main.call("_make_label", "%s · war score %+d%%" % [str(d.get("warName", "")), ws], DIM_COL, 13))
	peace_box.add_child(HSeparator.new())

	# The accept meter and its advice.
	var will_accept: bool = bool(d.get("willAccept", false))
	var exceeds: bool = bool(d.get("exceedsCost", false))
	var score: int = int(d.get("score", 0))
	var ends := HBoxContainer.new()
	peace_box.add_child(ends)
	for t in ["REFUSE", "WILL THEY ACCEPT?", "ACCEPT"]:
		var l := main.call("_make_label", t, DIM_COL, 12) as Label
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.horizontal_alignment = [HORIZONTAL_ALIGNMENT_LEFT, HORIZONTAL_ALIGNMENT_CENTER, HORIZONTAL_ALIGNMENT_RIGHT][["REFUSE", "WILL THEY ACCEPT?", "ACCEPT"].find(t)]
		ends.add_child(l)
	peace_meter = PeaceMeter.new()
	peace_meter.custom_minimum_size = Vector2(0.0, 26.0)
	peace_meter.score = -50 if exceeds else score
	peace_box.add_child(peace_meter)

	var advice := RichTextLabel.new()
	advice.bbcode_enabled = true
	advice.fit_content = true
	advice.scroll_active = false
	advice.add_theme_font_size_override("normal_font_size", GezStyle.fs(16))
	advice.add_theme_font_size_override("bold_font_size", GezStyle.fs(16))
	var drops: Array = d.get("dropSuggestions", [])
	var drop_text := ""
	if not drops.is_empty():
		var names := PackedStringArray()
		for x in drops:
			names.append("[color=#e9c77a]%s[/color]" % str(x))
		drop_text = " Drop %s and they will accept." % " and ".join(names)
	if will_accept:
		advice.text = "[color=#8fd27a][b]They will accept (%+d).[/b][/color]" % score
	elif exceeds:
		advice.text = "[color=#e6735f][b]These terms cost %d%%, over the 100%% limit.[/b][/color]%s" % [int(d.get("totalCost", 0)), drop_text]
	elif bool(d.get("refusesAnyTerms", false)):
		advice.text = "[color=#e6735f][b]They refuse even white peace: %d points short.[/b][/color] Win more of the war first." % int(d.get("shortBy", 0))
	else:
		advice.text = "[color=#e6735f][b]They refuse: %d points short.[/b][/color]%s" % [int(d.get("shortBy", 0)), drop_text]
	peace_box.add_child(advice)
	peace_box.add_child(HSeparator.new())

	# Two columns: demands (scrolls) and reasons.
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 22)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	peace_box.add_child(cols)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_stretch_ratio = 1.25
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_child(scroll)
	var form := VBoxContainer.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", 2)
	scroll.add_child(form)

	if bool(d.get("whitePeaceOnly", false)):
		var note := main.call("_make_label", "As an ally you can only ask the enemy war leader for white peace. You leave the war; your allies fight on.", TEXT_COL, 14) as Label
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		form.add_child(note)
	else:
		_build_demands(form, d)

	cols.add_child(VSeparator.new())
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 2)
	cols.add_child(right)
	_section(right, "Their reasons")
	for f_v in d.get("factors", []):
		if f_v is Dictionary:
			var f: Dictionary = f_v
			var fs := int(f.get("score", 0))
			_pair_row(right, str(f.get("name", "")), str(f.get("scoreText", "")), GOOD_COL if fs >= 0 else BAD_COL)
	right.add_child(HSeparator.new())
	_pair_row(right, "Total", "%+d" % score, GOOD_COL if will_accept else BAD_COL, true)
	_section(right, "The treaty")
	_pair_row(right, "Cost", "%d / 100%%" % int(d.get("totalCost", 0)), BAD_COL if exceeds else TEXT_COL)
	_pair_row(right, "Truce", "%d years" % int(d.get("truceYears", 5)), TEXT_COL)
	_pair_row(right, "Aggressive expansion", "+%d" % int(d.get("ae", 0)), TEXT_COL)
	if bool(d.get("isSeparatePeace", false)):
		var sep_note := main.call("_make_label", "Separate peace: %s leaves the war; the rest fight on." % str(d.get("leaverName", "")), DIM_COL, 13) as Label
		sep_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		right.add_child(sep_note)
	if not peace_feedback.is_empty():
		var pf := main.call("_make_label", peace_feedback, BAD_COL, 13) as Label
		pf.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		right.add_child(pf)

	# Buttons, always visible at the bottom.
	peace_box.add_child(HSeparator.new())
	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	peace_box.add_child(btn_row)
	var white_btn := Button.new()
	white_btn.text = "White peace"
	white_btn.tooltip_text = "Clear every demand."
	white_btn.pressed.connect(func() -> void:
		_clear_peace_demands()
		peace_feedback = ""
		_refresh_peace_modal()
	)
	btn_row.add_child(white_btn)
	var cancel_btn := Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.pressed.connect(_close_peace)
	btn_row.add_child(cancel_btn)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_row.add_child(spacer)
	if not will_accept:
		btn_row.add_child(main.call("_make_label", "Fix the terms to send them", DIM_COL, 13))
	var send_btn := Button.new()
	send_btn.text = "Send peace offer"
	send_btn.disabled = (not will_accept) or exceeds
	send_btn.pressed.connect(func() -> void:
		var res_var: Variant = main.call(
			"_call_bridge",
			"proposePeaceOffer",
			[active_peace_war_id, peace_target, prov_csv, indemnity_amount, include_reparations, subject_mode, rel_csv, ann_csv, demand_humiliate, demand_religion],
			{}
		)
		var res: Dictionary = res_var if res_var is Dictionary else {}
		if bool(res.get("ok", false)):
			peace_feedback = ""
			_close_peace()
			main.call("_after_diplomacy_action", true)
		else:
			peace_feedback = str(res.get("error", "Peace offer refused."))
			_refresh_peace_modal()
	)
	btn_row.add_child(send_btn)

## The left column: land, gold, subjects and treaties, honour and faith.
func _build_demands(form: VBoxContainer, d: Dictionary) -> void:
	_section(form, "Land")
	var provs: Array = d.get("cedeProvinces", [])
	if provs.is_empty():
		form.add_child(main.call("_make_label", "They have no provinces to give.", DIM_COL, 13))
	for p_v in provs:
		if not (p_v is Dictionary):
			continue
		var p: Dictionary = p_v
		var p_idx: int = int(p.get("provinceIndex", -1))
		var tags := PackedStringArray()
		tags.append("occupied" if bool(p.get("isOccupied", false)) else "not occupied: +50%")
		if bool(p.get("isCore", false)):
			tags.append("core")
		elif bool(p.get("isClaim", false)):
			tags.append("claim")
		_demand_row(form, str(p.get("name", "")), " · ".join(tags), "%d%%" % int(p.get("cost", 0)),
			selected_provinces.has(p_idx), true, func(on: bool) -> void:
				if on:
					selected_provinces[p_idx] = true
				else:
					selected_provinces.erase(p_idx)
				_refresh_peace_modal()
		)
	for r_v in d.get("releaseCandidates", []):
		if not (r_v is Dictionary):
			continue
		var r: Dictionary = r_v
		var rc_idx: int = int(r.get("countryIndex", -1))
		_demand_row(form, "Release %s" % str(r.get("name", "")), "%d provinces" % int(r.get("provinceCount", 0)),
			"%d%%" % int(r.get("cost", 0)), selected_releases.has(rc_idx), true, func(on: bool) -> void:
				if on:
					selected_releases[rc_idx] = true
				else:
					selected_releases.erase(rc_idx)
				_refresh_peace_modal()
		)

	_section(form, "Gold")
	_demand_row(form, "Reparations: 10% of income for 10 years", "", "%d%%" % int(d.get("reparationsCost", 10)),
		include_reparations, true, func(on: bool) -> void:
			include_reparations = on
			_refresh_peace_modal()
	)
	var gold_row := HBoxContainer.new()
	gold_row.add_theme_constant_override("separation", 6)
	form.add_child(gold_row)
	gold_row.add_child(main.call("_make_label", "Gold now", TEXT_COL, 14))
	for step_val in [0, 50, 100, 150, 200]:
		var gb := Button.new()
		gb.text = str(step_val)
		gb.toggle_mode = true
		gb.button_pressed = int(indemnity_amount) == step_val
		var amt: float = float(step_val)
		gb.pressed.connect(func() -> void:
			indemnity_amount = amt
			_refresh_peace_modal()
		)
		gold_row.add_child(gb)
	var gsp := Control.new()
	gsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gold_row.add_child(gsp)
	gold_row.add_child(main.call("_make_label", "%d%%" % int(d.get("indemnityCost", 0)), TEXT_COL, 14))

	_section(form, "Subjects and treaties")
	_demand_row(form, "Make vassal", "", "%d%%" % int(d.get("vassalCost", 0)), subject_mode == 1, true,
		func(on: bool) -> void:
			subject_mode = 1 if on else 0
			_refresh_peace_modal()
	)
	_demand_row(form, "Make tributary", "", "%d%%" % int(d.get("tributaryCost", 0)), subject_mode == 2, true,
		func(on: bool) -> void:
			subject_mode = 2 if on else 0
			_refresh_peace_modal()
	)
	for a_v in d.get("annulCandidates", []):
		if not (a_v is Dictionary):
			continue
		var a: Dictionary = a_v
		var ac_idx: int = int(a.get("countryIndex", -1))
		_demand_row(form, "Break treaties with %s" % str(a.get("name", "")), "", "%d%%" % int(a.get("cost", 10)),
			selected_annuls.has(ac_idx), true, func(on: bool) -> void:
				if on:
					selected_annuls[ac_idx] = true
				else:
					selected_annuls.erase(ac_idx)
				_refresh_peace_modal()
		)

	_section(form, "Honour and faith")
	_demand_row(form, "Humiliate", "prestige +25 for you", "%d%%" % int(d.get("humiliateCost", 15)), demand_humiliate, true,
		func(on: bool) -> void:
			demand_humiliate = on
			_refresh_peace_modal()
	)
	var can_faith := bool(d.get("canChangeReligion", false))
	_demand_row(form, "Adopt our faith", "now %s" % str(d.get("loserReligion", "")) if can_faith else "holy wars only",
		"%d%%" % int(d.get("religionCost", 0)) if can_faith else "—", demand_religion and can_faith, can_faith,
		func(on: bool) -> void:
			demand_religion = on
			_refresh_peace_modal()
	)
