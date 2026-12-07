extends PanelContainer

var main: Node = null
var content_box: VBoxContainer
var slots_label: Label
var diplomats_label: Label
var diplomats_box: VBoxContainer
var coalition_label: Label
var search_edit: LineEdit
var country_picker: OptionButton
var target_box: VBoxContainer
var country_indices: Array[int] = []
var selected_target_index: int = -1
var selected_cb_index: int = 0
var confirm_break_truce: bool = false
# Owner, 5 Dec 2026: allies ticked to be called when you declare war, per target.
var called_allies: Dictionary = {}   # country index -> true
var _called_for_target: int = -1

## A small check (green) or x (red) drawn in code, next to each country in
## the war preview: will it join or not.
class JoinMark extends Control:
	var yes := true
	func _init(will_join: bool) -> void:
		yes = will_join
		custom_minimum_size = Vector2(16.0, 16.0)
		mouse_filter = Control.MOUSE_FILTER_PASS
	func _draw() -> void:
		var s := size
		if yes:
			draw_polyline(PackedVector2Array([Vector2(s.x * 0.15, s.y * 0.55), Vector2(s.x * 0.42, s.y * 0.80), Vector2(s.x * 0.88, s.y * 0.22)]), Color(0.45, 0.86, 0.42), 2.5, true)
		else:
			draw_line(Vector2(s.x * 0.2, s.y * 0.2), Vector2(s.x * 0.8, s.y * 0.8), Color(0.95, 0.38, 0.34), 2.5, true)
			draw_line(Vector2(s.x * 0.8, s.y * 0.2), Vector2(s.x * 0.2, s.y * 0.8), Color(0.95, 0.38, 0.34), 2.5, true)
var feedback_label: Label
var search_query: String = ""
var _last_countries_sig: String = ""
var _last_diplomats_sig: String = ""
var _last_target_sig: String = ""

func setup(p_main: Node) -> void:
	main = p_main
	name = "DiplomacyWindow"
	visible = false
	custom_minimum_size = Vector2(460.0, 560.0)
	position = Vector2(12.0, 92.0)
	add_theme_stylebox_override("panel", main.call("_make_panel_style"))

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 6)
	add_child(root_vbox)

	var header := HBoxContainer.new()
	root_vbox.add_child(header)
	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_box)

	title_box.add_child(GezStyle.as_title(main.call("_make_label", "Diplomacy", Color(0.97, 0.90, 0.68), 18)))
	var header_stats := HBoxContainer.new()
	header_stats.add_theme_constant_override("separation", 12)
	title_box.add_child(header_stats)
	diplomats_label = main.call("_make_label", "Diplomats 2/2", Color(0.95, 0.85, 0.56), 12)
	main.call("bind_tip", diplomats_label, "Diplomats", "Available diplomats out of your total (2 base, +1 with a skilled Chancellor). Diplomats travel to fabricate claims or improve relations.")
	header_stats.add_child(diplomats_label)
	slots_label = main.call("_make_label", "Relation Slots: 0 / 0", Color(0.84, 0.80, 0.72), 12)
	main.call("bind_breakdown", slots_label, func() -> Variant: return main.call("_call_bridge", "getRelationSlotsBreakdown", [], {}), "Diplomatic Relation Slots")
	header_stats.add_child(slots_label)

	var close_btn := GezStyle.medallion_button("close", 30.0)
	close_btn.tooltip_text = "Close Diplomacy window"
	close_btn.pressed.connect(close_window)
	header.add_child(close_btn)

	coalition_label = main.call("_make_label", "", Color(0.96, 0.56, 0.34), 12)
	coalition_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	coalition_label.visible = false
	root_vbox.add_child(coalition_label)

	var picker_row := HBoxContainer.new()
	picker_row.add_theme_constant_override("separation", 6)
	root_vbox.add_child(picker_row)

	search_edit = LineEdit.new()
	search_edit.placeholder_text = "Filter country name or tag..."
	search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search_edit.text_changed.connect(_on_search_changed)
	picker_row.add_child(search_edit)

	country_picker = OptionButton.new()
	country_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	country_picker.item_selected.connect(_on_country_selected)
	root_vbox.add_child(country_picker)

	root_vbox.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(436.0, 440.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_vbox.add_child(scroll)

	content_box = VBoxContainer.new()
	content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_box.add_theme_constant_override("separation", 6)
	scroll.add_child(content_box)

	diplomats_box = VBoxContainer.new()
	diplomats_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	diplomats_box.add_theme_constant_override("separation", 4)
	diplomats_box.visible = false
	content_box.add_child(diplomats_box)

	target_box = VBoxContainer.new()
	target_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	target_box.add_theme_constant_override("separation", 6)
	content_box.add_child(target_box)

func is_open() -> bool:
	return visible

func open_with_country(country_index: int = -1) -> void:
	if country_index >= 0:
		selected_target_index = country_index
		selected_cb_index = 0
		confirm_break_truce = false
		main.call("_call_bridge", "setSelectedDiplomacyCountry", [country_index], false)
	visible = true
	refresh()

func toggle_window() -> void:
	visible = not visible
	if visible:
		refresh()

func close_window() -> void:
	visible = false

func refresh_if_open() -> void:
	if visible:
		refresh()

func _on_search_changed(new_text: String) -> void:
	search_query = new_text
	refresh()

func _on_country_selected(item_idx: int) -> void:
	if item_idx >= 0 and item_idx < country_indices.size():
		selected_target_index = country_indices[item_idx]
		selected_cb_index = 0
		confirm_break_truce = false
		main.call("_call_bridge", "setSelectedDiplomacyCountry", [selected_target_index], false)
		refresh()

func refresh() -> void:
	if main == null or not visible:
		return
	var d_var: Variant = main.call("_call_bridge", "getDiplomacyDetails", [selected_target_index, search_query, confirm_break_truce], {})
	var d: Dictionary = d_var if d_var is Dictionary else {}
	if not bool(d.get("hasPlayer", false)):
		return

	var dip_free: int = int(d.get("diplomatsFree", 0))
	var dip_cap: int = int(d.get("diplomatsCap", 2))
	diplomats_label.text = "Diplomats %d/%d" % [dip_free, dip_cap]

	var used: int = int(d.get("usedRelationSlots", 0))
	var cap: int = int(d.get("relationSlotsCap", 0))
	var over: bool = bool(d.get("overSlotLimit", false))
	slots_label.text = "Relation Slots: %d / %d%s" % [used, cap, " (Over limit)" if over else ""]
	slots_label.add_theme_color_override("font_color", GezStyle.ink(Color(0.95, 0.42, 0.38) if over else Color(0.84, 0.80, 0.72)))

	var active_dips: Array = d.get("diplomats", [])
	var dip_sig := var_to_str(active_dips)
	if dip_sig != _last_diplomats_sig:
		_last_diplomats_sig = dip_sig
		main.call("_clear_children", diplomats_box)
		if active_dips.is_empty():
			diplomats_box.visible = false
		else:
			diplomats_box.visible = true
			diplomats_box.add_child(main.call("_make_label", "Active Diplomats", Color(0.95, 0.85, 0.56), 12))
			for dm_v in active_dips:
				if not (dm_v is Dictionary):
					continue
				var dm: Dictionary = dm_v
				var m_id: int = int(dm.get("id", -1))
				var row := HBoxContainer.new()
				row.add_theme_constant_override("separation", 6)
				var lbl: Label = main.call("_make_label", "  • " + str(dm.get("label", "")), Color(0.86, 0.84, 0.78), 12)
				lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				row.add_child(lbl)
				if bool(dm.get("canRecall", false)) and m_id > 0:
					var rec_btn := Button.new()
					rec_btn.text = "Recall"
					rec_btn.pressed.connect(func() -> void:
						main.call("_call_bridge", "recallDiplomat", [m_id], false)
						main.call("_after_diplomacy_action", false)
					)
					row.add_child(rec_btn)
				diplomats_box.add_child(row)
			diplomats_box.add_child(HSeparator.new())

	var coal_count: int = int(d.get("coalitionCount", 0))
	if coal_count > 0:
		coalition_label.visible = true
		coalition_label.text = "Coalition against us (%d): %s" % [coal_count, str(d.get("coalitionSummary", ""))]
	else:
		coalition_label.visible = false

	var countries: Array = d.get("countries", [])
	var resolved_idx: int = int(d.get("selectedTargetIndex", -1))
	selected_target_index = resolved_idx

	var c_sig := var_to_str(countries)
	if c_sig != _last_countries_sig or country_picker.item_count != countries.size():
		_last_countries_sig = c_sig
		country_picker.clear()
		country_indices.clear()
		for item_v in countries:
			if not (item_v is Dictionary):
				continue
			var item: Dictionary = item_v
			var c_idx: int = int(item.get("index", -1))
			country_indices.append(c_idx)
			var icon_tex: Texture2D = main.call(
				"_get_country_arms_icon",
				str(item.get("tag", "")),
				int(item.get("colorR", 196)),
				int(item.get("colorG", 182)),
				int(item.get("colorB", 150))
			)
			country_picker.add_icon_item(icon_tex, str(item.get("displayName", "")))

	var picker_select: int = country_indices.find(resolved_idx)
	if picker_select >= 0 and country_picker.selected != picker_select:
		country_picker.select(picker_select)

	var target_var: Variant = d.get("target", {})
	var target: Dictionary = target_var if target_var is Dictionary else {}
	var t_sig := "%d|%s|%s" % [selected_cb_index, str(confirm_break_truce), var_to_str(target)]
	if t_sig == _last_target_sig and target_box.get_child_count() > 0:
		return
	_last_target_sig = t_sig
	main.call("_clear_children", target_box)

	if not bool(target.get("hasTarget", false)):
		target_box.add_child(main.call("_make_label", "Select a country above or click a foreign province on the map.", Color(0.80, 0.75, 0.66), 13))
		return

	_build_target_section(target)

func _build_target_section(target: Dictionary) -> void:
	var t_idx: int = int(target.get("index", -1))
	var t_tag: String = str(target.get("tag", ""))
	var t_name: String = str(target.get("name", ""))
	var cr: int = int(target.get("colorR", 196))
	var cg: int = int(target.get("colorG", 182))
	var cb: int = int(target.get("colorB", 150))

	# Target identity header + arms + full-body 3D ruler portrait (Phase 29)
	var top_wrap := HBoxContainer.new()
	top_wrap.add_theme_constant_override("separation", 10)
	target_box.add_child(top_wrap)

	var rp_var: Variant = target.get("rulerPortrait", {})
	if rp_var is Dictionary and bool((rp_var as Dictionary).get("valid", false)):
		var rp: Dictionary = rp_var
		var pcol := VBoxContainer.new()
		pcol.add_theme_constant_override("separation", 3)
		pcol.add_child(Portrait.make_full_body(rp, Vector2(102.0, 190.0)))
		var rlbl: Label = main.call("_make_label", str(rp.get("fullName", "")), Color(0.92, 0.86, 0.72), 11)
		rlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rlbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rlbl.custom_minimum_size = Vector2(102.0, 0.0)
		pcol.add_child(rlbl)
		top_wrap.add_child(pcol)

	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 6)
	top_wrap.add_child(right_col)

	var id_row := HBoxContainer.new()
	id_row.add_theme_constant_override("separation", 8)
	right_col.add_child(id_row)

	var arms := TextureRect.new()
	arms.custom_minimum_size = Vector2(36.0, 28.0)
	arms.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arms.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	arms.texture = main.call("_get_country_arms_texture", t_tag, cr, cg, cb)
	id_row.add_child(arms)

	var id_col := VBoxContainer.new()
	id_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	id_row.add_child(id_col)
	id_col.add_child(GezStyle.as_heading(main.call("_make_label", "%s (%s)" % [t_name, t_tag], Color(0.97, 0.90, 0.68), 16)))
	var court_lang_txt: String = str(target.get("courtLanguageText", ""))
	var meta_txt: String = "%s · %s" % [str(target.get("government", "")), str(target.get("religion", ""))]
	if not court_lang_txt.is_empty():
		meta_txt += " · Court: %s" % court_lang_txt
	var meta_lbl: Label = main.call("_make_label", meta_txt, Color(0.80, 0.75, 0.66), 12)
	id_col.add_child(meta_lbl)
	if not court_lang_txt.is_empty():
		main.call("bind_tip", id_row, "%s (%s)" % [t_name, t_tag], "Government: %s\nReligion: %s\nCourt language: %s" % [str(target.get("government", "")), str(target.get("religion", "")), court_lang_txt])
	var ai_goal_txt: String = str(target.get("aiGoalText", ""))
	if not ai_goal_txt.is_empty():
		var goal_lbl: Label = main.call("_make_label", "AI Goal: %s" % ai_goal_txt, Color(0.70, 0.84, 0.94), 11)
		goal_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		main.call("bind_breakdown", goal_lbl, func() -> Variant: return main.call("_call_bridge", "getAIGoalBreakdown", [t_idx], {}), "AI Strategic Goal")
		id_col.add_child(goal_lbl)

	var at_war: bool = bool(target.get("atWar", false))
	var in_coalition: bool = bool(target.get("inCoalition", false))
	if at_war:
		id_row.add_child(main.call("_make_label", "[AT WAR]", Color(0.98, 0.38, 0.34), 12))
	elif in_coalition:
		id_row.add_child(main.call("_make_label", "[COALITION]", Color(0.98, 0.62, 0.25), 12))

	# Opinion / Trust / AE pills
	var stats_row := HBoxContainer.new()
	stats_row.add_theme_constant_override("separation", 10)
	right_col.add_child(stats_row)
	var opinion: int = int(target.get("opinion", 0))
	var trust: int = int(target.get("trust", 50))
	var ae: int = int(target.get("ae", 0))
	var op_box := _make_stat_box("Opinion", "%+d" % opinion, Color(0.45, 0.90, 0.45) if opinion >= 0 else Color(0.95, 0.42, 0.38))
	main.call("bind_breakdown", op_box, func() -> Variant: return main.call("_call_bridge", "getRelationsBreakdown", [t_idx], {}), "Diplomatic Relations")
	stats_row.add_child(op_box)
	var tr_box := _make_stat_box("Trust", "%d" % trust, Color(0.56, 0.80, 0.98))
	main.call("bind_tip", tr_box, "Diplomatic Trust", "Reliability in honoring alliances and agreements. Higher trust makes allies more likely to answer Calls to Arms.")
	stats_row.add_child(tr_box)
	var ae_box := _make_stat_box("Aggressive Exp.", "%d" % ae, Color(0.95, 0.42, 0.38) if ae >= 50 else Color(0.96, 0.70, 0.36))
	main.call("bind_tip", ae_box, "Aggressive Expansion", "Outrage over conquests. Above 50 AE and negative relations, neighbors may unite in a Coalition against you.")
	stats_row.add_child(ae_box)

	# Active Treaties
	var treaties: Array = target.get("treaties", [])
	if not treaties.is_empty():
		target_box.add_child(main.call("_make_label", "Active Treaties", Color(0.95, 0.85, 0.56), 13))
		for tr_v in treaties:
			if not (tr_v is Dictionary):
				continue
			var tr: Dictionary = tr_v
			var exp_str: String = str(tr.get("expiry", ""))
			var line: String = "  • %s%s" % [str(tr.get("label", "")), (" until " + exp_str) if not exp_str.is_empty() else ""]
			target_box.add_child(main.call("_make_label", line, Color(0.86, 0.84, 0.78), 12))

	target_box.add_child(HSeparator.new())
	target_box.add_child(main.call("_make_label", "Diplomatic Actions", Color(0.95, 0.85, 0.56), 13))

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	target_box.add_child(grid)

	var allied: bool = bool(target.get("isAllied", false))
	var guaranteed: bool = bool(target.get("isGuaranteed", false))
	var nap: bool = bool(target.get("hasNonAggression", false))
	var access: bool = bool(target.get("hasMilitaryAccess", false))
	var embargoed: bool = bool(target.get("isEmbargoed", false))
	var can_improve: bool = bool(target.get("canImproveRelations", true))
	var improve_reason: String = str(target.get("improveRelationsReason", ""))
	var is_improving: bool = bool(target.get("isImprovingRelations", false))
	var improving_mission_id: int = int(target.get("improvingRelationsMissionID", -1))

	_add_action_button(grid, "Break Alliance" if allied else "Form Alliance", at_war, func() -> void:
		main.call("_call_bridge", "toggleAlliance", [t_idx], false)
		main.call("_after_diplomacy_action", true)
	)
	if is_improving and improving_mission_id > 0:
		_add_action_button(grid, "Recall Diplomat (Relations)", false, func() -> void:
			main.call("_call_bridge", "recallDiplomat", [improving_mission_id], false)
			main.call("_after_diplomacy_action", false)
		)
	else:
		var imp_btn := Button.new()
		imp_btn.text = "Improve Relations"
		imp_btn.disabled = not can_improve
		imp_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if not can_improve and not improve_reason.is_empty():
			imp_btn.tooltip_text = improve_reason
		imp_btn.pressed.connect(func() -> void:
			main.call("_call_bridge", "improveRelations", [t_idx], false)
			main.call("_after_diplomacy_action", false)
		)
		grid.add_child(imp_btn)
	_add_action_button(grid, "Revoke Guarantee" if guaranteed else "Guarantee", at_war, func() -> void:
		main.call("_call_bridge", "toggleGuarantee", [t_idx], false)
		main.call("_after_diplomacy_action", true)
	)
	var ruler_idx: int = int(target.get("rulerIndex", -1))
	_add_action_button(grid, "Start a plot", ruler_idx < 0, func() -> void:
		main.call("_open_plots_for_character", ruler_idx, t_idx, "murder")
	)
	var spy_str: int = int(target.get("spyNetworkStrength", 0))
	var spy_bld: bool = bool(target.get("spyBuilding", false))
	var spy_label := "Spy Network (%d/100)" % spy_str if (spy_bld or spy_str > 0) else "Build Spy Network"
	_add_action_button(grid, spy_label, false, func() -> void:
		if not spy_bld and spy_str == 0:
			main.call("_call_bridge", "startSpyNetwork", [t_idx], {})
		main.call("_open_spies_window", t_idx)
	)
	_add_action_button(grid, "Break Non-Aggression" if nap else "Non-Aggression Pact", at_war, func() -> void:
		main.call("_call_bridge", "toggleNonAggression", [t_idx], false)
		main.call("_after_diplomacy_action", true)
	)
	_add_action_button(grid, "Revoke Mil. Access" if access else "Grant Mil. Access", at_war, func() -> void:
		main.call("_call_bridge", "toggleMilitaryAccess", [t_idx], false)
		main.call("_after_diplomacy_action", false)
	)
	_add_action_button(grid, "Lift Embargo" if embargoed else "Embargo", false, func() -> void:
		main.call("_call_bridge", "toggleEmbargo", [t_idx], false)
		main.call("_after_diplomacy_action", false)
	)

	var claimable: Array = target.get("claimableProvinces", [])
	if not at_war and not claimable.is_empty():
		var fab_menu := MenuButton.new()
		fab_menu.text = "Fabricate Claim..."
		fab_menu.flat = false
		fab_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var popup := fab_menu.get_popup()
		for cp_v in claimable:
			if not (cp_v is Dictionary):
				continue
			var cp: Dictionary = cp_v
			var p_idx: int = int(cp.get("index", -1))
			var p_name: String = str(cp.get("name", "Province"))
			var p_months: int = int(cp.get("months", 12))
			popup.add_item("%s (~%d mo)" % [p_name, p_months], p_idx)
		popup.id_pressed.connect(func(prov_id: int) -> void:
			main.call("_call_bridge", "fabricateClaim", [prov_id], false)
			main.call("_after_diplomacy_action", false)
		)
		target_box.add_child(fab_menu)

	target_box.add_child(HSeparator.new())

	if at_war:
		var war_id: String = str(target.get("warID", ""))
		var peace_btn := Button.new()
		peace_btn.text = "Negotiate Peace"
		peace_btn.pressed.connect(func() -> void:
			close_window()
			main.call("_open_wars_and_peace", war_id)
		)
		target_box.add_child(peace_btn)
	else:
		_build_war_declaration_section(target, t_idx)

	feedback_label = main.call("_make_label", "", Color(0.95, 0.42, 0.38), 12)
	feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback_label.visible = false
	target_box.add_child(feedback_label)

func _build_war_declaration_section(target: Dictionary, target_index: int) -> void:
	target_box.add_child(main.call("_make_label", "Casus Belli & War", Color(0.95, 0.85, 0.56), 13))
	var cbs: Array = target.get("casusBelli", [])
	if selected_cb_index >= cbs.size():
		selected_cb_index = 0

	if not cbs.is_empty():
		var cb_picker := OptionButton.new()
		for cb_v in cbs:
			if cb_v is Dictionary:
				cb_picker.add_item(str((cb_v as Dictionary).get("name", "Casus Belli")))
		cb_picker.select(selected_cb_index)
		cb_picker.item_selected.connect(func(idx: int) -> void:
			selected_cb_index = idx
			refresh()
		)
		target_box.add_child(cb_picker)

		var chosen_cb: Dictionary = cbs[selected_cb_index] if cbs[selected_cb_index] is Dictionary else {}
		var desc := main.call("_make_label", str(chosen_cb.get("description", "")), Color(0.84, 0.80, 0.72), 12) as Label
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		target_box.add_child(desc)

		var cost_line := main.call("_make_label", "Goal: %s · %s" % [str(chosen_cb.get("warGoalLabel", "")), str(chosen_cb.get("costNote", ""))], Color(0.96, 0.78, 0.42), 12) as Label
		cost_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		target_box.add_child(cost_line)

	var v_status: String = str(target.get("warValidationStatus", "invalid"))
	var v_msg: String = str(target.get("warValidationMessage", ""))
	if v_status == "invalid":
		var err_lbl := main.call("_make_label", v_msg, Color(0.95, 0.42, 0.38), 12) as Label
		err_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		target_box.add_child(err_lbl)
	elif v_status == "requiresTruceBreak":
		var cb_chk := CheckBox.new()
		cb_chk.text = v_msg
		cb_chk.button_pressed = confirm_break_truce
		cb_chk.toggled.connect(func(pressed: bool) -> void:
			confirm_break_truce = pressed
			refresh()
		)
		target_box.add_child(cb_chk)

	if v_status != "invalid" and not cbs.is_empty():
		_build_war_preview(target_index)

	var decl_btn := Button.new()
	decl_btn.text = "Declare War"
	decl_btn.disabled = (v_status != "valid") or cbs.is_empty()
	decl_btn.modulate = Color(1.0, 0.65, 0.60) if not decl_btn.disabled else Color(0.6, 0.6, 0.6)
	decl_btn.pressed.connect(func() -> void:
		var ally_ids: PackedStringArray = PackedStringArray()
		if _called_for_target == target_index:
			for k in called_allies.keys():
				if bool(called_allies[k]):
					ally_ids.append(str(k))
		var res_var: Variant = main.call("_call_bridge", "declareWar", [target_index, selected_cb_index, confirm_break_truce, ",".join(ally_ids)], {})
		var res: Dictionary = res_var if res_var is Dictionary else {}
		if bool(res.get("ok", false)):
			confirm_break_truce = false
			called_allies.clear()
			_called_for_target = -1
			var allies_msg: String = str(res.get("alliesMessage", ""))
			main.call("_after_diplomacy_action", true)
			if feedback_label != null:
				feedback_label.text = allies_msg
				feedback_label.visible = not allies_msg.is_empty()
		else:
			if feedback_label != null:
				feedback_label.text = str(res.get("error", "War declaration failed."))
				feedback_label.visible = true
	)
	target_box.add_child(decl_btn)

## Owner, 5 Dec 2026: who is likely to fight on each side, before you
## declare. Your allies have tick boxes (a check: likely to answer; an x:
## will refuse, and refusing breaks the alliance). Reasons on hover.
func _build_war_preview(target_index: int) -> void:
	var pv_v: Variant = main.call("_call_bridge", "getWarDeclarationPreview", [target_index, selected_cb_index], {})
	var pv: Dictionary = pv_v if pv_v is Dictionary else {}
	if not bool(pv.get("ok", false)):
		return
	if _called_for_target != target_index:
		called_allies.clear()
		_called_for_target = target_index
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	target_box.add_child(cols)
	var sides := [
		["Your side", str(pv.get("attackerName", "")), int(pv.get("attackerSoldiers", 0)), pv.get("attackers", [])],
		["Their side", str(pv.get("defenderName", "")), int(pv.get("defenderSoldiers", 0)), pv.get("defenders", [])],
	]
	for side in sides:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 3)
		cols.add_child(col)
		var head := main.call("_make_label", side[0], Color(0.95, 0.85, 0.56), 13) as Label
		head.theme_type_variation = "Heading"
		col.add_child(head)
		col.add_child(main.call("_make_label", "%s · %s men" % [side[1], _men(int(side[2]))], Color(0.90, 0.87, 0.80), 12))
		var rows_v: Variant = side[3]
		var rows: Array = rows_v if rows_v is Array else []
		if rows.is_empty():
			col.add_child(main.call("_make_label", "No one else", Color(0.70, 0.66, 0.58), 12))
		for r_v in rows:
			if r_v is Dictionary:
				col.add_child(_war_preview_row(r_v as Dictionary))

func _war_preview_row(r: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var kind: String = str(r.get("kind", ""))
	var will: bool = bool(r.get("willJoin", false))
	var c_idx: int = int(r.get("countryIndex", -1))
	if kind == "attackerAlly":
		var chk := CheckBox.new()
		chk.button_pressed = bool(called_allies.get(c_idx, false))
		chk.tooltip_text = "Call to arms when you declare. If they refuse, the alliance breaks."
		chk.toggled.connect(func(on: bool) -> void:
			called_allies[c_idx] = on
		)
		row.add_child(chk)
	row.add_child(JoinMark.new(will))
	var arms := TextureRect.new()
	arms.custom_minimum_size = Vector2(20.0, 16.0)
	arms.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arms.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	arms.texture = main.call("_get_country_arms_texture", str(r.get("tag", "")), int(r.get("colorR", 196)), int(r.get("colorG", 182)), int(r.get("colorB", 150)))
	row.add_child(arms)
	var lbl := main.call("_make_label", "%s · %s men" % [str(r.get("name", "")), _men(int(r.get("soldiers", 0)))], Color(0.92, 0.89, 0.82) if will else Color(0.70, 0.66, 0.60), 12) as Label
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.clip_text = true
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(lbl)
	var verdict := "Joins automatically" if kind == "automatic" else ("Likely to join" if will else "Won't join")
	var tip := "%s\n%s" % [str(r.get("reason", "")), verdict]
	var factors: String = str(r.get("reasonsText", ""))
	if not factors.is_empty():
		tip += "\n\n" + factors
	row.tooltip_text = tip
	lbl.tooltip_text = tip
	return row

func _men(n: int) -> String:
	if n >= 1000:
		return "%.1fk" % (float(n) / 1000.0)
	return str(n)

func _make_stat_box(title: String, val_text: String, val_color: Color) -> PanelContainer:
	var box := PanelContainer.new()
	box.theme_type_variation = "Card"
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	box.add_child(v)
	v.add_child(main.call("_make_label", title, Color(0.80, 0.75, 0.66), 11))
	v.add_child(main.call("_make_label", val_text, val_color, 14))
	return box

func _add_action_button(parent: Control, title: String, is_disabled: bool, on_press: Callable) -> void:
	var btn := Button.new()
	btn.text = title
	btn.disabled = is_disabled
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.pressed.connect(on_press)
	parent.add_child(btn)
