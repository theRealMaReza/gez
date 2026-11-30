extends Control

const RulingMeterBarScript := preload("res://scripts/RulingMeterBar.gd")

# Polish-Lithuanian Sejm — "The Sejm" window (Phase 20.8, mock-up A with B's seats).
# Plain Godot controls styled by the shared Phase 20 Theme:
# 1. King card (shield, "King <name>", realm + union line, years, stage subtitle)
# 2. Golden Liberty meter (dark gold fill, red tick at 75) + Crown cohesion meter (green fill)
# 3. Crown lands row (members with shield and role: Crown / Grand Duchy / Fief)
# 4. Next royal election: left 100-seat half-circle drawn with _draw(), right candidate list
# 5. Warning strip ("Warning" card variation)

const SEAT_COLORS: Array[Color] = [
	Color(0.58, 0.12, 0.10),  # dark red
	Color(0.76, 0.54, 0.14),  # gold
	Color(0.24, 0.38, 0.54),  # slate blue
	Color(0.20, 0.48, 0.24),  # green
	Color(0.46, 0.24, 0.50),  # purple
]

class SejmChamberView extends Control:
	var seat_counts: Array[int] = []

	func _init() -> void:
		custom_minimum_size = Vector2(236.0, 128.0)

	func set_seat_counts(counts: Array[int]) -> void:
		seat_counts = counts
		queue_redraw()

	func _draw() -> void:
		# Five concentric semicircular rows totaling exactly 100 seats.
		var row_counts: Array[int] = [14, 17, 20, 23, 26]
		var cx := size.x * 0.5
		var cy := size.y - 10.0
		var max_r := minf(size.x * 0.46, size.y - 18.0)
		var min_r := max_r * 0.36
		var dot_r := clampf(max_r * 0.042, 3.0, 4.8)

		# Collect all 100 seat coordinates with their angle so we fill left-to-right in wedges.
		var seats: Array = []
		for r_idx in range(row_counts.size()):
			var count: int = row_counts[r_idx]
			var t := float(r_idx) / float(row_counts.size() - 1)
			var rad := lerpf(min_r, max_r, t)
			for j in range(count):
				var frac := float(j) / float(max(1, count - 1))
				var ang := PI * (1.0 - frac)  # PI (left) -> 0 (right)
				var pos := Vector2(cx + cos(ang) * rad, cy - sin(ang) * rad)
				seats.append([ang, r_idx, pos])

		seats.sort_custom(func(a, b) -> bool:
			if absf(float(a[0]) - float(b[0])) > 0.0001:
				return float(a[0]) > float(b[0])
			return int(a[1]) < int(b[1])
		)

		# Build flat colour array of length 100.
		var colors: Array[Color] = []
		for c_idx in range(seat_counts.size()):
			var col: Color = SEAT_COLORS[c_idx % SEAT_COLORS.size()]
			for _k in range(seat_counts[c_idx]):
				if colors.size() < 100:
					colors.append(col)
		while colors.size() < 100:
			colors.append(Color(0.55, 0.48, 0.38, 0.5))

		for i in range(mini(seats.size(), 100)):
			var pos: Vector2 = seats[i][2]
			draw_circle(pos, dot_r, colors[i])

class ColorDot extends Control:
	var dot_color: Color = Color(0.58, 0.12, 0.10)

	func _init(col: Color) -> void:
		dot_color = col
		custom_minimum_size = Vector2(12.0, 12.0)

	func _draw() -> void:
		draw_circle(size * 0.5, 5.0, dot_color)

var main_view: Control = null
var sejm_panel: PanelContainer = null

var king_shield: TextureRect
var king_ruler_lbl: Label
var king_realm_lbl: Label
var stage_lbl: Label

var liberty_val_lbl: Label
var liberty_bar: ProgressBar
var cohesion_val_lbl: Label
var cohesion_bar: ProgressBar

var lands_row: HBoxContainer
var chamber_view: SejmChamberView
var cand_list_box: VBoxContainer
var election_note_lbl: Label
var warning_lbl: Label

var _last_sig: String = ""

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
	sejm_panel = PanelContainer.new()
	sejm_panel.name = "SejmPanel"
	sejm_panel.visible = false
	sejm_panel.custom_minimum_size = Vector2(660.0, 580.0)
	add_child(sejm_panel)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 7)
	sejm_panel.add_child(outer)

	# Header
	var header := HBoxContainer.new()
	outer.add_child(header)

	var title_lbl := GezStyle.title("The Sejm")
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_lbl)

	var close_btn := GezStyle.close_button(close_window)
	close_btn.tooltip_text = "Close The Sejm"
	header.add_child(close_btn)

	# 1. King card
	var king_card := PanelContainer.new()
	king_card.theme_type_variation = "Card"
	outer.add_child(king_card)

	var king_row := HBoxContainer.new()
	king_row.add_theme_constant_override("separation", 12)
	king_card.add_child(king_row)

	king_shield = TextureRect.new()
	king_shield.custom_minimum_size = Vector2(50.0, 58.0)
	king_shield.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	king_shield.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	king_row.add_child(king_shield)

	var king_info := VBoxContainer.new()
	king_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	king_row.add_child(king_info)

	king_ruler_lbl = GezStyle.as_heading(Label.new())
	king_ruler_lbl.text = "King"
	king_info.add_child(king_ruler_lbl)

	king_realm_lbl = Label.new()
	king_realm_lbl.text = ""
	king_info.add_child(king_realm_lbl)

	stage_lbl = Label.new()
	stage_lbl.modulate = Color(1.0, 1.0, 1.0, 0.75)
	stage_lbl.text = ""
	king_info.add_child(stage_lbl)

	# 2. Golden Liberty + Crown Cohesion card
	var meters_card := PanelContainer.new()
	meters_card.theme_type_variation = "Card"
	outer.add_child(meters_card)

	var m_box := VBoxContainer.new()
	m_box.add_theme_constant_override("separation", 4)
	meters_card.add_child(m_box)

	var lib_head := HBoxContainer.new()
	m_box.add_child(lib_head)

	var lib_title := GezStyle.as_heading(Label.new())
	lib_title.text = "Golden Liberty"
	lib_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lib_head.add_child(lib_title)

	liberty_val_lbl = Label.new()
	liberty_val_lbl.text = "0 / 100"
	lib_head.add_child(liberty_val_lbl)

	liberty_bar = RulingMeterBarScript.new()
	liberty_bar.call("set_fill_color", RulingMeterBarScript.FILL_DARK_GOLD)
	liberty_bar.call("set_ticks", [
		{"value": 75.0, "color": RulingMeterBarScript.TICK_RED},
	])
	m_box.add_child(liberty_bar)

	var lib_cap := HBoxContainer.new()
	m_box.add_child(lib_cap)

	var lib_left := Label.new()
	lib_left.text = "More levies and noble mood · less crown power and tax"
	lib_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lib_cap.add_child(lib_left)

	var lib_right := Label.new()
	lib_right.text = "Liberum Veto at 75"
	lib_cap.add_child(lib_right)

	var coh_head := HBoxContainer.new()
	m_box.add_child(coh_head)

	var coh_title := GezStyle.as_heading(Label.new())
	coh_title.text = "Crown Cohesion"
	coh_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coh_head.add_child(coh_title)

	cohesion_val_lbl = Label.new()
	cohesion_val_lbl.text = "0 / 100"
	coh_head.add_child(cohesion_val_lbl)

	cohesion_bar = RulingMeterBarScript.new()
	cohesion_bar.call("set_fill_color", RulingMeterBarScript.FILL_GREEN)
	m_box.add_child(cohesion_bar)

	# 3. Crown lands row
	var lands_card := PanelContainer.new()
	lands_card.theme_type_variation = "Card"
	outer.add_child(lands_card)

	var lands_box := VBoxContainer.new()
	lands_box.add_theme_constant_override("separation", 4)
	lands_card.add_child(lands_box)

	var lands_title := GezStyle.as_heading(Label.new())
	lands_title.text = "Crown Lands"
	lands_box.add_child(lands_title)

	lands_row = HBoxContainer.new()
	lands_row.alignment = BoxContainer.ALIGNMENT_CENTER
	lands_row.add_theme_constant_override("separation", 18)
	lands_box.add_child(lands_row)

	# 4. Next royal election (100-seat half-circle + candidate list)
	var elec_card := PanelContainer.new()
	elec_card.theme_type_variation = "Card"
	elec_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(elec_card)

	var elec_box := VBoxContainer.new()
	elec_box.add_theme_constant_override("separation", 6)
	elec_card.add_child(elec_box)

	var elec_title := GezStyle.as_heading(Label.new())
	elec_title.text = "Next Royal Election (100 Seats)"
	elec_box.add_child(elec_title)

	var elec_split := HBoxContainer.new()
	elec_split.add_theme_constant_override("separation", 14)
	elec_box.add_child(elec_split)

	chamber_view = SejmChamberView.new()
	elec_split.add_child(chamber_view)

	cand_list_box = VBoxContainer.new()
	cand_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cand_list_box.add_theme_constant_override("separation", 4)
	elec_split.add_child(cand_list_box)

	election_note_lbl = Label.new()
	election_note_lbl.modulate = Color(1.0, 1.0, 1.0, 0.75)
	election_note_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	election_note_lbl.text = ""
	elec_box.add_child(election_note_lbl)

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
	return sejm_panel != null and sejm_panel.visible

func open_window() -> void:
	if sejm_panel == null:
		return
	sejm_panel.visible = true
	_position_panel()
	_last_sig = ""
	refresh()

func close_window() -> void:
	if sejm_panel != null:
		sejm_panel.visible = false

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
	var data: Variant = _call_bridge("getSejmData", [], {})
	if data is Dictionary and main_view != null:
		var show_btn := bool((data as Dictionary).get("playerIsMember", false))
		main_view.call("set_side_visible", "sejm", show_btn)
		if not show_btn and is_open():
			close_window()

func _position_panel() -> void:
	if sejm_panel == null:
		return
	sejm_panel.position = Vector2(8.0, 62.0)

func refresh() -> void:
	if not is_open():
		return
	var data: Variant = _call_bridge("getSejmData", [], {})
	if not (data is Dictionary):
		return
	var d: Dictionary = data
	if main_view != null:
		main_view.call("set_side_visible", "sejm", bool(d.get("playerIsMember", false)))

	var sig := str(d)
	if sig == _last_sig:
		return
	_last_sig = sig

	if not bool(d.get("active", false)):
		king_ruler_lbl.text = "Sejm Dissolved"
		king_realm_lbl.text = "The Sejm no longer sits."
		stage_lbl.text = ""
		liberty_bar.value = 0.0
		liberty_val_lbl.text = "—"
		cohesion_bar.value = 0.0
		cohesion_val_lbl.text = "—"
		_clear_children(lands_row)
		_clear_children(cand_list_box)
		chamber_view.set_seat_counts([])
		election_note_lbl.text = ""
		warning_lbl.text = "The Sejm is no longer active."
		return

	# 1. King card
	var k_tag := str(d.get("kingTag", ""))
	var k_name := str(d.get("kingName", "Vacant"))
	var k_ruler := str(d.get("kingRuler", "Interregnum"))
	var k_years := int(d.get("kingYears", 1))
	var union_line := str(d.get("kingUnionLine", ""))
	var yr_word := "year" if k_years == 1 else "years"
	king_ruler_lbl.text = "King %s" % k_ruler
	if union_line.is_empty():
		king_realm_lbl.text = "%s (%s) — %d %s" % [k_name, k_tag, k_years, yr_word]
	else:
		king_realm_lbl.text = "%s (%s), %s — %d %s" % [k_name, k_tag, union_line, k_years, yr_word]
	stage_lbl.text = str(d.get("stageText", ""))
	if main_view != null and not k_tag.is_empty():
		king_shield.texture = main_view.call(
			"_get_country_arms_texture",
			k_tag,
			int(d.get("kingR", 180)),
			int(d.get("kingG", 140)),
			int(d.get("kingB", 80))
		)

	# 2. Meters
	var lib := float(d.get("goldenLiberty", 0.0))
	var lib_mo := float(d.get("monthlyGoldenLiberty", 0.0))
	liberty_bar.value = clampf(lib, 0.0, 100.0)
	liberty_val_lbl.text = "%.0f / 100 (%+.2f / mo)" % [lib, lib_mo]

	var coh := float(d.get("crownCohesion", 0.0))
	var coh_mo := float(d.get("monthlyCrownCohesion", 0.0))
	cohesion_bar.value = clampf(coh, 0.0, 100.0)
	cohesion_val_lbl.text = "%.0f / 100 (%+.2f / mo)" % [coh, coh_mo]

	# 3. Crown lands
	_clear_children(lands_row)
	var lands: Array = d.get("crownLands", [])
	for l_v in lands:
		if not (l_v is Dictionary):
			continue
		var ld: Dictionary = l_v
		var ltag := str(ld.get("tag", ""))
		var lname := str(ld.get("name", ltag))
		var lrole := str(ld.get("role", ""))

		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 6)

		var sh := TextureRect.new()
		sh.custom_minimum_size = Vector2(26.0, 30.0)
		sh.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sh.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if main_view != null and not ltag.is_empty():
			sh.texture = main_view.call(
				"_get_country_arms_texture",
				ltag,
				int(ld.get("r", 180)),
				int(ld.get("g", 140)),
				int(ld.get("b", 80))
			)
		cell.add_child(sh)

		var txt := VBoxContainer.new()
		txt.add_theme_constant_override("separation", 0)
		var nl := Label.new()
		nl.text = lname
		txt.add_child(nl)
		var rl := Label.new()
		rl.text = lrole
		rl.modulate = Color(1.0, 1.0, 1.0, 0.75)
		txt.add_child(rl)
		cell.add_child(txt)

		lands_row.add_child(cell)

	# 4. Next royal election (chamber + candidates)
	_clear_children(cand_list_box)
	var cands: Array = d.get("candidates", [])
	var seat_counts: Array[int] = []
	for i in range(cands.size()):
		var c_v: Variant = cands[i]
		if not (c_v is Dictionary):
			continue
		var cd: Dictionary = c_v
		var col: Color = SEAT_COLORS[i % SEAT_COLORS.size()]
		var seats := int(cd.get("seats", 0))
		seat_counts.append(seats)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)

		var dot := ColorDot.new(col)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(dot)

		var ctag := str(cd.get("tag", ""))
		var sh := TextureRect.new()
		sh.custom_minimum_size = Vector2(20.0, 24.0)
		sh.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sh.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if main_view != null and not ctag.is_empty():
			sh.texture = main_view.call(
				"_get_country_arms_texture",
				ctag,
				int(cd.get("r", 180)),
				int(cd.get("g", 140)),
				int(cd.get("b", 80))
			)
		row.add_child(sh)

		var nl := Label.new()
		nl.text = str(cd.get("name", ctag))
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.clip_text = true
		nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(nl)

		var sl := Label.new()
		sl.text = "%.0f (%d)" % [float(cd.get("support", 0.0)), seats]
		row.add_child(sl)

		cand_list_box.add_child(row)

	chamber_view.set_seat_counts(seat_counts)
	election_note_lbl.text = str(d.get("electionNote", ""))

	# 5. Warning strip
	warning_lbl.text = str(d.get("warningText", ""))
