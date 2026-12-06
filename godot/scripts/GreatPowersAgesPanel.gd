extends PanelContainer

# Phase 25: Tabbed Great Powers & Ages window (owner's pick A).
# Tab 0: Top-8 Great Powers ranking table (score breakdown, perks, grace),
#        Pending Calls to Arms, Wars Open to Intervention, and Your Standing footer.
# Tab 1: Current Age banner, active rule shifts, Splendor meter, 6 Age Goals (left),
#        and 6 purchasable Age Bonuses (right).
# Uses the shared Phase 20 / v0.4 dark Theme; fits cleanly at 1280 x 800.

var main: Control = null
var _data: Dictionary = {}
var _signature: String = ""
var _active_tab: int = 0
var _poll_accum: float = 0.0

var _title_label: Label
var _tab_gp_btn: Button
var _tab_age_btn: Button
var _gp_page: VBoxContainer
var _age_page: VBoxContainer

# Great Powers tab nodes
var _gp_rows_box: VBoxContainer
var _calls_section: VBoxContainer
var _calls_box: VBoxContainer
var _intervene_box: VBoxContainer
var _standing_title: Label
var _standing_perks: Label
var _standing_duty: Label

# Ages tab nodes
var _age_banner_title: Label
var _age_rules_label: Label
var _splendor_label: Label
var _splendor_bar: ProgressBar
var _splendor_rate_label: Label
var _goals_box: VBoxContainer
var _bonuses_box: VBoxContainer


func setup(host: Control) -> void:
	main = host
	name = "GreatPowersAgesWindow"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	_layout_to_viewport()


func is_open() -> bool:
	return visible


func open_tab(tab_idx: int) -> void:
	_active_tab = clampi(tab_idx, 0, 1)
	_apply_tab_state()
	if not visible:
		visible = true
		_layout_to_viewport()
		move_to_front()
	_signature = ""
	refresh()


func toggle_window(default_tab: int = 0) -> void:
	if visible and _active_tab == default_tab:
		close_window()
	else:
		open_tab(default_tab)


func close_window() -> void:
	visible = false


func _process(delta: float) -> void:
	if not visible:
		return
	_poll_accum += delta
	if _poll_accum >= 0.45:
		_poll_accum = 0.0
		refresh()


func _layout_to_viewport() -> void:
	var vp := get_viewport_rect().size
	if vp.x <= 10.0 or vp.y <= 10.0:
		vp = Vector2(1280.0, 800.0)
	var top_safe := 96.0
	var bottom_safe := 16.0
	var w := minf(900.0, maxf(680.0, vp.x - 40.0))
	var h := minf(610.0, maxf(460.0, vp.y - top_safe - bottom_safe))
	custom_minimum_size = Vector2(w, h)
	size = Vector2(w, h)
	position = Vector2(floorf((vp.x - w) * 0.5), floorf(top_safe + maxf(0.0, (vp.y - top_safe - bottom_safe - h) * 0.35)))


func _build_ui() -> void:
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(root)

	# Header bar
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	root.add_child(hdr)

	var spacer_l := Control.new()
	spacer_l.custom_minimum_size = Vector2(30.0, 0.0)
	hdr.add_child(spacer_l)

	_title_label = Label.new()
	_title_label.text = "GREAT POWERS & AGES"
	_title_label.theme_type_variation = "WindowTitle"
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_child(_title_label)

	var close_btn := GezStyle.medallion_button("close", 30.0)
	close_btn.pressed.connect(close_window)
	hdr.add_child(close_btn)

	# Pressed-gold tab bar
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	root.add_child(tab_row)

	_tab_gp_btn = Button.new()
	_tab_gp_btn.text = "Great Powers"
	_tab_gp_btn.theme_type_variation = "Tab"
	_tab_gp_btn.toggle_mode = true
	_tab_gp_btn.custom_minimum_size = Vector2(180.0, 32.0)
	_tab_gp_btn.pressed.connect(func() -> void:
		_active_tab = 0
		_apply_tab_state()
	)
	tab_row.add_child(_tab_gp_btn)

	_tab_age_btn = Button.new()
	_tab_age_btn.text = "Age of Discovery"
	_tab_age_btn.theme_type_variation = "Tab"
	_tab_age_btn.toggle_mode = true
	_tab_age_btn.custom_minimum_size = Vector2(210.0, 32.0)
	_tab_age_btn.pressed.connect(func() -> void:
		_active_tab = 1
		_apply_tab_state()
	)
	tab_row.add_child(_tab_age_btn)

	var sep := HSeparator.new()
	root.add_child(sep)

	# Scrollable body hosting the active tab page
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)

	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	scroll.add_child(body)

	# ---- TAB 0: GREAT POWERS ----
	_gp_page = VBoxContainer.new()
	_gp_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gp_page.add_theme_constant_override("separation", 8)
	body.add_child(_gp_page)

	# Table header row
	var th := _make_gp_row_container()
	_add_cell(th, "#", 30.0, GezTheme.ACCENT, true)
	_add_cell(th, "REALM", 210.0, GezTheme.ACCENT, true)
	_add_cell(th, "SCORE", 64.0, GezTheme.ACCENT, true)
	_add_cell(th, "DEV+SUBJ", 78.0, GezTheme.ACCENT, true)
	_add_cell(th, "ARMY", 58.0, GezTheme.ACCENT, true)
	_add_cell(th, "INCOME", 66.0, GezTheme.ACCENT, true)
	_add_cell(th, "TECH", 54.0, GezTheme.ACCENT, true)
	_add_cell(th, "PERKS / STATUS", 190.0, GezTheme.ACCENT, true, true)
	_gp_page.add_child(th)

	_gp_rows_box = VBoxContainer.new()
	_gp_rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gp_rows_box.add_theme_constant_override("separation", 3)
	_gp_page.add_child(_gp_rows_box)

	# Pending calls to arms (shown only when player has pending calls)
	_calls_section = VBoxContainer.new()
	_calls_section.visible = false
	_calls_section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_calls_section.add_theme_constant_override("separation", 4)
	_gp_page.add_child(_calls_section)

	var calls_hdr := Label.new()
	calls_hdr.text = "PENDING CALLS TO ARMS"
	calls_hdr.add_theme_color_override("font_color", GezTheme.BAD)
	calls_hdr.add_theme_font_size_override("font_size", 13)
	_calls_section.add_child(calls_hdr)

	_calls_box = VBoxContainer.new()
	_calls_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_calls_box.add_theme_constant_override("separation", 4)
	_calls_section.add_child(_calls_box)

	# Wars open to intervention
	var iv_hdr := Label.new()
	iv_hdr.text = "WARS OPEN TO GREAT POWER INTERVENTION"
	iv_hdr.add_theme_color_override("font_color", GezTheme.ACCENT)
	iv_hdr.add_theme_font_size_override("font_size", 13)
	_gp_page.add_child(iv_hdr)

	_intervene_box = VBoxContainer.new()
	_intervene_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_intervene_box.add_theme_constant_override("separation", 4)
	_gp_page.add_child(_intervene_box)

	# Player Great Power standing footer
	var foot_card := PanelContainer.new()
	foot_card.add_theme_stylebox_override("panel", GezTheme.dark_box(GezTheme.PANEL_2, GezTheme.EDGE_DIM, 1, 10.0, 8.0, 4))
	_gp_page.add_child(foot_card)

	var foot_v := VBoxContainer.new()
	foot_v.add_theme_constant_override("separation", 3)
	foot_card.add_child(foot_v)

	_standing_title = Label.new()
	_standing_title.add_theme_color_override("font_color", GezTheme.ACCENT)
	_standing_title.add_theme_font_size_override("font_size", 14)
	foot_v.add_child(_standing_title)

	_standing_perks = Label.new()
	_standing_perks.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_standing_perks.add_theme_color_override("font_color", GezTheme.INK)
	_standing_perks.add_theme_font_size_override("font_size", 13)
	foot_v.add_child(_standing_perks)

	_standing_duty = Label.new()
	_standing_duty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_standing_duty.add_theme_color_override("font_color", GezTheme.BAD)
	_standing_duty.add_theme_font_size_override("font_size", 12)
	foot_v.add_child(_standing_duty)

	# ---- TAB 1: AGES ----
	_age_page = VBoxContainer.new()
	_age_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_age_page.add_theme_constant_override("separation", 8)
	body.add_child(_age_page)

	# Age rules banner
	var rules_card := PanelContainer.new()
	rules_card.add_theme_stylebox_override("panel", GezTheme.dark_box(GezTheme.PANEL_2, GezTheme.EDGE_DIM, 1, 10.0, 7.0, 4))
	_age_page.add_child(rules_card)

	var rules_v := VBoxContainer.new()
	rules_v.add_theme_constant_override("separation", 2)
	rules_card.add_child(rules_v)

	_age_banner_title = Label.new()
	_age_banner_title.add_theme_color_override("font_color", GezTheme.ACCENT)
	_age_banner_title.add_theme_font_size_override("font_size", 15)
	rules_v.add_child(_age_banner_title)

	_age_rules_label = Label.new()
	_age_rules_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_age_rules_label.add_theme_color_override("font_color", GezTheme.INK)
	_age_rules_label.add_theme_font_size_override("font_size", 13)
	rules_v.add_child(_age_rules_label)

	# Splendor bar row
	var sp_card := PanelContainer.new()
	sp_card.add_theme_stylebox_override("panel", GezTheme.dark_box(GezTheme.PANEL_2, GezTheme.EDGE_DIM, 1, 10.0, 6.0, 4))
	_age_page.add_child(sp_card)

	var sp_h := HBoxContainer.new()
	sp_h.add_theme_constant_override("separation", 10)
	sp_card.add_child(sp_h)

	_splendor_label = Label.new()
	_splendor_label.custom_minimum_size = Vector2(150.0, 0.0)
	_splendor_label.add_theme_color_override("font_color", GezTheme.GOLD_TEXT)
	_splendor_label.add_theme_font_size_override("font_size", 14)
	sp_h.add_child(_splendor_label)

	_splendor_bar = ProgressBar.new()
	_splendor_bar.min_value = 0.0
	_splendor_bar.max_value = 400.0
	_splendor_bar.show_percentage = false
	_splendor_bar.custom_minimum_size = Vector2(220.0, 16.0)
	_splendor_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_splendor_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sp_h.add_child(_splendor_bar)

	_splendor_rate_label = Label.new()
	_splendor_rate_label.add_theme_color_override("font_color", GezTheme.GOOD)
	_splendor_rate_label.add_theme_font_size_override("font_size", 13)
	sp_h.add_child(_splendor_rate_label)

	# Two-column layout: Goals left, Bonuses right
	var cols := HBoxContainer.new()
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 12)
	_age_page.add_child(cols)

	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 5)
	cols.add_child(left_col)

	var goals_hdr := Label.new()
	goals_hdr.text = "AGE GOALS (+2 SPLENDOR / MO EACH)"
	goals_hdr.add_theme_color_override("font_color", GezTheme.ACCENT)
	goals_hdr.add_theme_font_size_override("font_size", 13)
	left_col.add_child(goals_hdr)

	_goals_box = VBoxContainer.new()
	_goals_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_goals_box.add_theme_constant_override("separation", 5)
	left_col.add_child(_goals_box)

	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 5)
	cols.add_child(right_col)

	var bonuses_hdr := Label.new()
	bonuses_hdr.text = "AGE BONUSES (400 SPLENDOR EACH)"
	bonuses_hdr.add_theme_color_override("font_color", GezTheme.ACCENT)
	bonuses_hdr.add_theme_font_size_override("font_size", 13)
	right_col.add_child(bonuses_hdr)

	_bonuses_box = VBoxContainer.new()
	_bonuses_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bonuses_box.add_theme_constant_override("separation", 5)
	right_col.add_child(_bonuses_box)

	_apply_tab_state()


func _apply_tab_state() -> void:
	if _tab_gp_btn != null:
		_tab_gp_btn.set_pressed_no_signal(_active_tab == 0)
	if _tab_age_btn != null:
		_tab_age_btn.set_pressed_no_signal(_active_tab == 1)
	if _gp_page != null:
		_gp_page.visible = (_active_tab == 0)
	if _age_page != null:
		_age_page.visible = (_active_tab == 1)


func refresh() -> void:
	if main == null:
		return
	var d: Variant = main.call("_call_bridge", "getGreatPowersAndAgesData", [], {})
	if typeof(d) != TYPE_DICTIONARY or not bool(d.get("ready", false)):
		return
	var sig := str(d.get("signature", ""))
	if sig == _signature and not _data.is_empty():
		return
	_signature = sig
	_data = d
	_populate_gp_tab()
	_populate_age_tab()


func _populate_gp_tab() -> void:
	for child in _gp_rows_box.get_children():
		child.queue_free()

	var rows: Array = _data.get("greatPowers", [])
	for i in rows.size():
		var r: Dictionary = rows[i]
		var is_player := bool(r.get("isPlayer", false))
		var rank := int(r.get("rank", 0))
		var grace := int(r.get("graceMonthsLeft", 0))
		var bg := GezTheme.PRESSED if is_player else (GezTheme.PANEL_2 if i % 2 == 0 else Color(0.11, 0.095, 0.08, 0.96))
		var edge := GezTheme.EDGE if is_player else Color(0.24, 0.19, 0.12, 0.6)

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", GezTheme.dark_box(bg, edge, 1, 6.0, 4.0, 3))
		_gp_rows_box.add_child(card)

		var row := _make_gp_row_container()
		card.add_child(row)

		var rank_str := str(rank) if rank > 0 else "—"
		var name_str := str(r.get("name", ""))
		if is_player:
			name_str += " (You)"
		var dip := int(r.get("diplomatBonus", 0))
		var prest := float(r.get("monthlyPrestige", 0.0))
		var perk_str := "+%d Dip · +%.2f Prestige" % [dip, prest]
		if rank == 0 and grace > 0:
			perk_str = "Grace: %dm (%s)" % [grace, perk_str]

		var name_col := GezTheme.GOLD_TEXT if is_player else GezTheme.INK
		var num_col := GezTheme.INK if is_player else GezTheme.INK_SOFT
		_add_cell(row, rank_str, 30.0, GezTheme.GOLD_TEXT, true)
		_add_cell(row, name_str, 210.0, name_col, is_player)
		_add_cell(row, str(int(r.get("totalScore", 0))), 64.0, GezTheme.GOLD_TEXT, true)
		_add_cell(row, str(int(r.get("devScore", 0))), 78.0, num_col, false)
		_add_cell(row, str(int(r.get("armyScore", 0))), 58.0, num_col, false)
		_add_cell(row, str(int(r.get("incomeScore", 0))), 66.0, num_col, false)
		_add_cell(row, str(int(r.get("techScore", 0))), 54.0, num_col, false)
		_add_cell(row, perk_str, 190.0, GezTheme.BAD if (rank == 0 and grace > 0) else GezTheme.GOOD, false, true)

	# Pending Calls to Arms
	for child in _calls_box.get_children():
		child.queue_free()
	var calls: Array = _data.get("pendingCalls", [])
	_calls_section.visible = not calls.is_empty()
	for c in calls:
		var cd: Dictionary = c
		var war_id := str(cd.get("warID", ""))
		var caller := str(cd.get("callerName", "Ally"))
		var war_name := str(cd.get("warName", "War"))
		var days_left := int(cd.get("daysLeft", 0))
		var pen := int(cd.get("prestigePenalty", 0))

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", GezTheme.dark_box(GezTheme.PANEL_2, GezTheme.BAD, 1, 8.0, 6.0, 4))
		_calls_box.add_child(card)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		card.add_child(hb)

		var lbl := Label.new()
		lbl.text = "%s calls you to arms in %s (%d days left)" % [caller, war_name, days_left]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_color_override("font_color", GezTheme.INK)
		hb.add_child(lbl)

		var join_btn := Button.new()
		join_btn.text = "Join War"
		join_btn.pressed.connect(func() -> void: _on_answer_call(war_id, true))
		hb.add_child(join_btn)

		var dec_btn := Button.new()
		dec_btn.text = "Decline (−%d Prestige)" % pen if pen > 0 else "Decline"
		dec_btn.pressed.connect(func() -> void: _on_answer_call(war_id, false))
		hb.add_child(dec_btn)

	# Wars Open to Intervention
	for child in _intervene_box.get_children():
		child.queue_free()
	var ivs: Array = _data.get("interventions", [])
	if ivs.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No foreign wars are currently open to Great Power intervention."
		empty_lbl.add_theme_color_override("font_color", GezTheme.INK_SOFT)
		empty_lbl.add_theme_font_size_override("font_size", 13)
		_intervene_box.add_child(empty_lbl)
	else:
		for item in ivs:
			var iv: Dictionary = item
			var war_id := str(iv.get("warID", ""))
			var side := int(iv.get("side", 1))
			var card := PanelContainer.new()
			card.add_theme_stylebox_override("panel", GezTheme.dark_box(GezTheme.PANEL_2, GezTheme.EDGE_DIM, 1, 8.0, 6.0, 4))
			_intervene_box.add_child(card)

			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 8)
			card.add_child(hb)

			var info := VBoxContainer.new()
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hb.add_child(info)

			var w_lbl := Label.new()
			w_lbl.text = "%s  (Join %s: %s vs %s)" % [
				str(iv.get("warName", "War")),
				str(iv.get("sideName", "Defenders")),
				str(iv.get("allyLeaderName", "")),
				str(iv.get("enemyLeaderName", "")),
			]
			w_lbl.add_theme_color_override("font_color", GezTheme.INK)
			w_lbl.add_theme_font_size_override("font_size", 13)
			info.add_child(w_lbl)

			var r_lbl := Label.new()
			r_lbl.text = str(iv.get("reason", ""))
			r_lbl.add_theme_color_override("font_color", GezTheme.INK_SOFT)
			r_lbl.add_theme_font_size_override("font_size", 12)
			info.add_child(r_lbl)

			var btn := Button.new()
			btn.text = "Intervene"
			btn.custom_minimum_size = Vector2(108.0, 30.0)
			btn.pressed.connect(func() -> void: _on_intervene(war_id, side))
			hb.add_child(btn)

	# Standing footer
	var p_is_gp := bool(_data.get("playerIsGreatPower", false))
	var p_rank := int(_data.get("playerRank", 0))
	var p_eff := int(_data.get("playerEffectiveRank", 0))
	var p_grace := int(_data.get("playerGraceMonthsLeft", 0))
	var p_score := int(_data.get("playerScore", 0))
	var p_dip := int(_data.get("playerDiplomatBonus", 0))
	var p_prest := float(_data.get("playerMonthlyPrestige", 0.0))

	if p_is_gp:
		var tag_s := "#%d" % p_rank if p_rank > 0 else "Grace Period (%d months left)" % p_grace
		var disc := 15 if p_eff <= 3 else 10
		_standing_title.text = "Your Great Power Standing: %s  (Score %d)" % [tag_s, p_score]
		_standing_perks.text = "Perks: +%d diplomats, +%.2f prestige/month, +10 peace clout & %d%% cheaper peace vs non-Great Powers." % [p_dip, p_prest, disc]
		_standing_duty.text = "Duty: Declining a call to arms costs −25 prestige. Falling out of the top 8 gives a 5-year grace period."
	else:
		_standing_title.text = "Not a Great Power  (Score %d)" % p_score
		_standing_perks.text = "Reach the top 8 independent realms by development (+ half of subjects'), army, income, and technology to unlock Great Power perks and war intervention."
		_standing_duty.text = ""


func _populate_age_tab() -> void:
	var age: Dictionary = _data.get("age", {})
	var age_name := str(age.get("name", "Age of Discovery"))
	var period := str(age.get("period", ""))
	var sp := int(age.get("splendor", 0))
	var cost := int(age.get("bonusCost", 400))
	var rate := int(age.get("monthlySplendor", 1))
	var met := int(age.get("metGoalsCount", 0))

	_tab_age_btn.text = "%s (%d)" % [age_name, sp]
	_age_banner_title.text = "%s  ·  %s" % [age_name.to_upper(), period]
	_age_rules_label.text = "Active Age Rules: %s" % str(age.get("ruleSummary", ""))

	_splendor_label.text = "Splendor: %d / %d" % [sp, cost]
	_splendor_bar.max_value = float(maxi(1, cost))
	_splendor_bar.value = float(mini(sp, cost))
	_splendor_rate_label.text = "+%d / month (%d goals met)" % [rate, met]

	for child in _goals_box.get_children():
		child.queue_free()
	var goals: Array = age.get("goals", [])
	for g in goals:
		var gd: Dictionary = g
		var is_met := bool(gd.get("met", false))
		var bg := Color(0.11, 0.17, 0.12, 0.96) if is_met else GezTheme.PANEL_2
		var edge := GezTheme.GOOD if is_met else GezTheme.EDGE_DIM

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", GezTheme.dark_box(bg, edge, 1, 8.0, 5.0, 4))
		_goals_box.add_child(card)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 1)
		card.add_child(vb)

		var t := Label.new()
		t.text = ("%s %s" % ["✓" if is_met else "○", str(gd.get("title", ""))])
		t.add_theme_color_override("font_color", GezTheme.GOOD if is_met else GezTheme.INK)
		t.add_theme_font_size_override("font_size", 13)
		vb.add_child(t)

		var desc := Label.new()
		desc.text = str(gd.get("description", ""))
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_color_override("font_color", GezTheme.INK_SOFT)
		desc.add_theme_font_size_override("font_size", 12)
		vb.add_child(desc)

	for child in _bonuses_box.get_children():
		child.queue_free()
	var bonuses: Array = age.get("bonuses", [])
	for b in bonuses:
		var bd: Dictionary = b
		var idx := int(bd.get("index", 0))
		var unlocked := bool(bd.get("unlocked", false))
		var can_buy := bool(bd.get("canUnlock", false))
		var bg := Color(0.11, 0.17, 0.12, 0.96) if unlocked else GezTheme.PANEL_2
		var edge := GezTheme.GOOD if unlocked else (GezTheme.EDGE if can_buy else GezTheme.EDGE_DIM)

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", GezTheme.dark_box(bg, edge, 1, 8.0, 5.0, 4))
		_bonuses_box.add_child(card)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		card.add_child(hb)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 1)
		hb.add_child(vb)

		var t := Label.new()
		t.text = str(bd.get("title", ""))
		t.add_theme_color_override("font_color", GezTheme.GOOD if unlocked else GezTheme.GOLD_TEXT)
		t.add_theme_font_size_override("font_size", 13)
		vb.add_child(t)

		var eff := Label.new()
		eff.text = str(bd.get("effectSummary", ""))
		eff.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		eff.add_theme_color_override("font_color", GezTheme.INK_SOFT)
		eff.add_theme_font_size_override("font_size", 12)
		vb.add_child(eff)

		if unlocked:
			var active_lbl := Label.new()
			active_lbl.text = "ACTIVE"
			active_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			active_lbl.add_theme_color_override("font_color", GezTheme.GOOD)
			active_lbl.add_theme_font_size_override("font_size", 12)
			hb.add_child(active_lbl)
		else:
			var btn := Button.new()
			btn.text = "Unlock"
			btn.disabled = not can_buy
			btn.custom_minimum_size = Vector2(78.0, 28.0)
			btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			btn.pressed.connect(func() -> void: _on_unlock_bonus(idx))
			hb.add_child(btn)


func _on_intervene(war_id: String, side: int) -> void:
	if main == null:
		return
	var ok: bool = bool(main.call("_call_bridge", "interveneInWar", [war_id, side], false))
	if ok:
		_signature = ""
		refresh()
		main.call("_refresh_top_bar")


func _on_answer_call(war_id: String, accept: bool) -> void:
	if main == null:
		return
	var ok: bool = bool(main.call("_call_bridge", "answerCallToArms", [war_id, accept], false))
	if ok:
		_signature = ""
		refresh()
		main.call("_refresh_top_bar")


func _on_unlock_bonus(idx: int) -> void:
	if main == null:
		return
	var ok: bool = bool(main.call("_call_bridge", "unlockAgeBonus", [idx], false))
	if ok:
		_signature = ""
		refresh()
		main.call("_refresh_top_bar")


func _make_gp_row_container() -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 6)
	return hb


func _add_cell(parent: HBoxContainer, text: String, min_w: float, col: Color, is_bold: bool, expand: bool = false) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.custom_minimum_size = Vector2(min_w, 0.0)
	if expand:
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.clip_text = true
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_font_size_override("font_size", 13 if is_bold else 12)
	parent.add_child(lbl)
