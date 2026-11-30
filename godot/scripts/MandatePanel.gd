extends Control

const RulingMeterBarScript := preload("res://scripts/RulingMeterBar.gd")

# Mandate of Heaven — "The Tributary Court" window (Phase 20.8, mock-up A).
# Plain Godot controls styled by the shared Phase 20 Theme:
# 1. Son of Heaven card (shield, "Son of Heaven · <ruler>", realm, years on the throne)
# 2. Mandate of Heaven meter (dark gold fill, red tick at 40, gold tick at 60) + status chips
# 3. Tributaries and tusi (heading with counts + total tribute, rows sorted by loyalty,
#    5 shown + "+ N more..." expander; rows under 25 loyalty or refused highlighted in red)
# 4. Northern frontier line (strongest non-tributary steppe/Jurchen neighbour + Great Wall status)
# 5. Warning strip ("Warning" card variation)

var main_view: Control = null
var mandate_panel: PanelContainer = null

var emp_shield: TextureRect
var emp_ruler_lbl: Label
var emp_realm_lbl: Label

var mandate_val_lbl: Label
var mandate_bar: ProgressBar
var chips_row: HFlowContainer

var trib_heading_lbl: Label
var trib_total_lbl: Label
var trib_more_btn: Button
var trib_list_box: VBoxContainer

var frontier_shield: TextureRect
var frontier_lbl: Label
var wall_lbl: Label

var warning_lbl: Label

var _last_sig: String = ""
var _trib_expanded: bool = false

func setup(host: Control) -> void:
	main_view = host
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_panel()

func _call_bridge(method_name: String, args: Array = [], fallback: Variant = null) -> Variant:
	if main_view == null:
		return fallback
	return main_view.call("_call_bridge", method_name, args, fallback)

func _clear_children(node: Node) -> void:
	if node == null:
		return
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()

func _build_panel() -> void:
	mandate_panel = PanelContainer.new()
	mandate_panel.name = "MandatePanel"
	mandate_panel.visible = false
	mandate_panel.custom_minimum_size = Vector2(660.0, 580.0)
	add_child(mandate_panel)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	mandate_panel.add_child(outer)

	# Header
	var header := HBoxContainer.new()
	outer.add_child(header)

	var title_lbl := GezStyle.title("The Tributary Court")
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_lbl)

	var close_btn := GezStyle.close_button(close_window)
	close_btn.tooltip_text = "Close The Tributary Court"
	header.add_child(close_btn)

	# 1. Son of Heaven card
	var emp_card := PanelContainer.new()
	emp_card.theme_type_variation = "Card"
	outer.add_child(emp_card)

	var emp_row := HBoxContainer.new()
	emp_row.add_theme_constant_override("separation", 12)
	emp_card.add_child(emp_row)

	emp_shield = TextureRect.new()
	emp_shield.custom_minimum_size = Vector2(52.0, 60.0)
	emp_shield.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emp_shield.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emp_row.add_child(emp_shield)

	var emp_info := VBoxContainer.new()
	emp_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	emp_row.add_child(emp_info)

	emp_ruler_lbl = GezStyle.as_heading(Label.new())
	emp_ruler_lbl.text = "Son of Heaven"
	emp_info.add_child(emp_ruler_lbl)

	emp_realm_lbl = Label.new()
	emp_realm_lbl.text = ""
	emp_info.add_child(emp_realm_lbl)

	# 2. Mandate of Heaven meter + chips
	var m_card := PanelContainer.new()
	m_card.theme_type_variation = "Card"
	outer.add_child(m_card)

	var m_box := VBoxContainer.new()
	m_box.add_theme_constant_override("separation", 5)
	m_card.add_child(m_box)

	var m_head := HBoxContainer.new()
	m_box.add_child(m_head)

	var m_title := GezStyle.as_heading(Label.new())
	m_title.text = "Mandate of Heaven"
	m_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_head.add_child(m_title)

	mandate_val_lbl = Label.new()
	mandate_val_lbl.text = "0 / 100"
	m_head.add_child(mandate_val_lbl)

	mandate_bar = RulingMeterBarScript.new()
	mandate_bar.call("set_fill_color", RulingMeterBarScript.FILL_DARK_GOLD)
	mandate_bar.call("set_ticks", [
		{"value": 40.0, "color": RulingMeterBarScript.TICK_RED},
		{"value": 60.0, "color": RulingMeterBarScript.TICK_GOLD},
	])
	m_box.add_child(mandate_bar)

	var m_cap := Label.new()
	m_cap.text = "Dynastic crisis below 40  ·  Celestial Zenith at 60"
	m_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m_box.add_child(m_cap)

	chips_row = HFlowContainer.new()
	chips_row.add_theme_constant_override("h_separation", 6)
	chips_row.add_theme_constant_override("v_separation", 4)
	m_box.add_child(chips_row)

	# 3. Tributaries and tusi
	var trib_card := PanelContainer.new()
	trib_card.theme_type_variation = "Card"
	trib_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(trib_card)

	var trib_box := VBoxContainer.new()
	trib_box.add_theme_constant_override("separation", 6)
	trib_card.add_child(trib_box)

	var trib_head := HBoxContainer.new()
	trib_head.add_theme_constant_override("separation", 8)
	trib_box.add_child(trib_head)

	trib_heading_lbl = GezStyle.as_heading(Label.new())
	trib_heading_lbl.text = "Tributaries and Tusi"
	trib_heading_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trib_head.add_child(trib_heading_lbl)

	trib_total_lbl = Label.new()
	trib_total_lbl.text = ""
	trib_head.add_child(trib_total_lbl)

	trib_more_btn = Button.new()
	trib_more_btn.visible = false
	trib_more_btn.pressed.connect(_on_toggle_trib_expand)
	trib_head.add_child(trib_more_btn)

	var trib_scroll := ScrollContainer.new()
	trib_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	trib_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trib_scroll.custom_minimum_size = Vector2(600.0, 150.0)
	trib_box.add_child(trib_scroll)

	trib_list_box = VBoxContainer.new()
	trib_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trib_list_box.add_theme_constant_override("separation", 4)
	trib_scroll.add_child(trib_list_box)

	# 4. Northern frontier line
	var front_card := PanelContainer.new()
	front_card.theme_type_variation = "Card"
	outer.add_child(front_card)

	var front_row := HBoxContainer.new()
	front_row.add_theme_constant_override("separation", 8)
	front_card.add_child(front_row)

	var front_head := GezStyle.as_heading(Label.new())
	front_head.text = "Northern Frontier:"
	front_row.add_child(front_head)

	frontier_shield = TextureRect.new()
	frontier_shield.custom_minimum_size = Vector2(24.0, 28.0)
	frontier_shield.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frontier_shield.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frontier_shield.visible = false
	front_row.add_child(frontier_shield)

	frontier_lbl = Label.new()
	frontier_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frontier_lbl.text = ""
	front_row.add_child(frontier_lbl)

	wall_lbl = Label.new()
	wall_lbl.text = ""
	front_row.add_child(wall_lbl)

	# 5. Warning strip
	var warn_card := PanelContainer.new()
	warn_card.theme_type_variation = "Warning"
	outer.add_child(warn_card)

	warning_lbl = Label.new()
	warning_lbl.theme_type_variation = "WarningLabel"
	warning_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warning_lbl.text = ""
	warn_card.add_child(warning_lbl)

func is_open() -> bool:
	return mandate_panel != null and mandate_panel.visible

func open_window() -> void:
	if mandate_panel == null:
		return
	mandate_panel.visible = true
	_position_panel()
	_last_sig = ""
	refresh()

func close_window() -> void:
	if mandate_panel != null:
		mandate_panel.visible = false

func toggle_window() -> void:
	if is_open():
		close_window()
	else:
		open_window()

func refresh_if_open() -> void:
	if is_open():
		refresh()
	else:
		sync_medallion()

func sync_medallion() -> void:
	var data: Variant = _call_bridge("getMandateData", [], {})
	if data is Dictionary and main_view != null:
		var show_btn := bool((data as Dictionary).get("playerIsMember", false))
		main_view.call("set_side_visible", "mandate", show_btn)
		if not show_btn and is_open():
			close_window()

func _position_panel() -> void:
	if mandate_panel == null:
		return
	mandate_panel.position = Vector2(8.0, 62.0)

func _on_toggle_trib_expand() -> void:
	_trib_expanded = not _trib_expanded
	_last_sig = ""
	refresh()

func refresh() -> void:
	if not is_open():
		return
	var data: Variant = _call_bridge("getMandateData", [], {})
	if not (data is Dictionary):
		return
	var d: Dictionary = data
	if main_view != null:
		main_view.call("set_side_visible", "mandate", bool(d.get("playerIsMember", false)))

	var sig := str(d) + "|exp=" + str(_trib_expanded)
	if sig == _last_sig:
		return
	_last_sig = sig

	if not bool(d.get("active", false)):
		emp_ruler_lbl.text = "Mandate of Heaven Lost"
		emp_realm_lbl.text = "The Tributary Court no longer sits."
		mandate_bar.value = 0.0
		mandate_val_lbl.text = "—"
		_clear_children(chips_row)
		_clear_children(trib_list_box)
		trib_more_btn.visible = false
		frontier_shield.visible = false
		frontier_lbl.text = "—"
		wall_lbl.text = ""
		warning_lbl.text = "The Mandate of Heaven is no longer active."
		return

	# 1. Son of Heaven card
	var e_tag := str(d.get("emperorTag", ""))
	var e_name := str(d.get("emperorName", "Vacant"))
	var e_ruler := str(d.get("emperorRuler", "Interregnum"))
	var e_years := int(d.get("emperorYears", 1))
	var yr_word := "year" if e_years == 1 else "years"
	emp_ruler_lbl.text = "Son of Heaven · %s" % e_ruler
	emp_realm_lbl.text = "%s (%s) — %d %s on the Dragon Throne" % [e_name, e_tag, e_years, yr_word]
	if main_view != null and not e_tag.is_empty():
		emp_shield.texture = main_view.call(
			"_get_country_arms_texture",
			e_tag,
			int(d.get("emperorR", 180)),
			int(d.get("emperorG", 140)),
			int(d.get("emperorB", 80))
		)

	# 2. Mandate bar + chips
	var m_val := float(d.get("mandate", 0.0))
	var m_mo := float(d.get("monthlyMandate", 0.0))
	mandate_bar.value = clampf(m_val, 0.0, 100.0)
	mandate_val_lbl.text = "%.0f / 100 (%+.2f / mo)" % [m_val, m_mo]

	_clear_children(chips_row)
	var chips: Array = d.get("chips", [])
	for c_v in chips:
		if not (c_v is Dictionary):
			continue
		var cd: Dictionary = c_v
		var chip := PanelContainer.new()
		chip.theme_type_variation = "Card"
		if bool(cd.get("good", false)):
			chip.modulate = Color(0.82, 0.96, 0.82, 1.0)
		else:
			chip.modulate = Color(0.98, 0.78, 0.76, 1.0)
		var cl := Label.new()
		cl.text = str(cd.get("label", ""))
		chip.add_child(cl)
		chips_row.add_child(chip)

	# 3. Tributaries and tusi
	var trib_n := int(d.get("tributaryCount", 0))
	var tusi_m := int(d.get("tusiCount", 0))
	var total_trib := int(d.get("totalTribute", 0))
	trib_heading_lbl.text = "Tributaries (%d) and tusi (%d)" % [trib_n, tusi_m]
	trib_total_lbl.text = "tribute last year: %d ducats" % total_trib

	_clear_children(trib_list_box)
	var rows: Array = d.get("tributaries", [])
	var max_collapsed := 5
	var show_count := rows.size() if _trib_expanded else mini(rows.size(), max_collapsed)
	if rows.size() > max_collapsed:
		trib_more_btn.visible = true
		trib_more_btn.text = "Show fewer" if _trib_expanded else ("… %d more" % (rows.size() - max_collapsed))
	else:
		trib_more_btn.visible = false

	for i in range(show_count):
		var r_v: Variant = rows[i]
		if not (r_v is Dictionary):
			continue
		var rd: Dictionary = r_v
		var rtag := str(rd.get("tag", ""))
		var rname := str(rd.get("name", rtag))
		var role := str(rd.get("role", "tributary"))
		var loy := float(rd.get("loyalty", 0.0))
		var refused := bool(rd.get("refused", false))
		var gift := int(rd.get("tribute", 0))

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		if loy < 25.0 or refused:
			row.modulate = Color(0.88, 0.36, 0.30, 1.0)

		var sh := TextureRect.new()
		sh.custom_minimum_size = Vector2(24.0, 28.0)
		sh.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sh.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if main_view != null and not rtag.is_empty():
			sh.texture = main_view.call(
				"_get_country_arms_texture",
				rtag,
				int(rd.get("r", 180)),
				int(rd.get("g", 140)),
				int(rd.get("b", 80))
			)
		row.add_child(sh)

		var nl := Label.new()
		nl.text = "%s (%s)" % [rname, rtag] if role == "tributary" else "%s (%s · tusi)" % [rname, rtag]
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(nl)

		var loy_lbl := Label.new()
		loy_lbl.text = "loyalty %.0f" % loy
		loy_lbl.custom_minimum_size = Vector2(96.0, 0.0)
		row.add_child(loy_lbl)

		var tr_lbl := Label.new()
		if role == "tusi":
			tr_lbl.text = "tusi vassal"
		elif refused:
			tr_lbl.text = "refused"
		else:
			tr_lbl.text = "%d ducats" % gift
		tr_lbl.custom_minimum_size = Vector2(96.0, 0.0)
		tr_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(tr_lbl)

		trib_list_box.add_child(row)

	# 4. Northern frontier
	var ft_v: Variant = d.get("frontierThreat", {})
	if ft_v is Dictionary and bool((ft_v as Dictionary).get("present", false)):
		var ft: Dictionary = ft_v
		var ftag := str(ft.get("tag", ""))
		var fname := str(ft.get("name", ftag))
		var fprovs := int(ft.get("provinces", 0))
		frontier_shield.visible = true
		if main_view != null and not ftag.is_empty():
			frontier_shield.texture = main_view.call(
				"_get_country_arms_texture",
				ftag,
				int(ft.get("r", 180)),
				int(ft.get("g", 140)),
				int(ft.get("b", 80))
			)
		frontier_lbl.text = "%s (%s) · %d provinces" % [fname, ftag, fprovs]
	else:
		frontier_shield.visible = false
		frontier_lbl.text = "No hostile steppe or Jurchen neighbour"

	var rebuilt := bool(d.get("greatWallRebuilt", false))
	wall_lbl.text = "Great Wall: rebuilt" if rebuilt else "Great Wall: not rebuilt"

	# 5. Warning strip
	warning_lbl.text = str(d.get("warningText", ""))
