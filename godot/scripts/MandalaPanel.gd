extends Control

const RulingMeterBarScript := preload("res://scripts/RulingMeterBar.gd")

# Southeast Asian Mandala — "The Mandala" window (Phase 20.8, mock-up A with B's rings).
# Plain Godot controls styled by the shared Phase 20 Theme:
# 1. Leading court card (foremost centre, or player's own centre with rank)
# 2. Mandala Splendour meter (dark gold fill, no ticks)
# 3. Rings picture (~520 x 210) drawn with _draw(): centres by capital map position,
#    aura glow disc (pale gold; pale red < 40), gold coin with tag, dashed ring of
#    outer-ring subjects (red outline if may defect). Clicking a centre selects it on the map.
# 4. The centres list (shield, name, aura bar & number, "ring: tags", < 40 in red)
# 5. Your outer ring / Your centre (Bunga Mas gold, prestige, mood)
# 6. Warning strip ("Warning" card variation)

class MandalaRingsView extends Control:
	signal centre_clicked(prov_idx: int, lat: float, lon: float)

	var centres: Array = []
	var _hit_circles: Array = []  # [{center: Vector2, radius: float, prov_idx: int, lat: float, lon: float}]

	func _init() -> void:
		custom_minimum_size = Vector2(520.0, 168.0)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func set_centres(list: Array) -> void:
		centres = list
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				for h in _hit_circles:
					if mb.position.distance_to(h["center"]) <= float(h["radius"]):
						centre_clicked.emit(int(h["prov_idx"]), float(h["lat"]), float(h["lon"]))
						accept_event()
						return

	func _draw() -> void:
		_hit_circles.clear()
		if centres.is_empty() or size.x < 40.0 or size.y < 40.0:
			return

		var font := get_theme_default_font()
		var font_size := 11
		var sub_font_size := 9

		# Compute geographic bounds across all centres with padding.
		var min_lon := 999.0
		var max_lon := -999.0
		var min_lat := 999.0
		var max_lat := -999.0
		for c_v in centres:
			if not (c_v is Dictionary):
				continue
			var cd: Dictionary = c_v
			var lon := float(cd.get("lon", 102.0))
			var lat := float(cd.get("lat", 10.0))
			min_lon = minf(min_lon, lon)
			max_lon = maxf(max_lon, lon)
			min_lat = minf(min_lat, lat)
			max_lat = maxf(max_lat, lat)

		var lon_span := maxf(4.0, max_lon - min_lon)
		var lat_span := maxf(4.0, max_lat - min_lat)
		var pad_x := 64.0
		var pad_y := 46.0
		var usable_w := maxf(40.0, size.x - pad_x * 2.0)
		var usable_h := maxf(40.0, size.y - pad_y * 2.0)

		# Places on the map first, then centres pushed apart where their
		# rings would overlap (Ayutthaya and Malacca are close in this box).
		var spots: Array[Vector2] = []
		var reach: Array[float] = []
		for c_v in centres:
			var cd0: Dictionary = c_v if c_v is Dictionary else {}
			var nx0 := (float(cd0.get("lon", 102.0)) - min_lon) / lon_span if centres.size() > 1 else 0.5
			var ny0 := (max_lat - float(cd0.get("lat", 10.0))) / lat_span if centres.size() > 1 else 0.5
			spots.append(Vector2(pad_x + nx0 * usable_w, pad_y + ny0 * usable_h))
			var g0 := lerpf(24.0, 44.0, clampf(float(cd0.get("aura", 50.0)) / 100.0, 0.0, 1.0))
			var has_ring: bool = not (cd0.get("subjects", []) as Array).is_empty()
			reach.append(g0 + (17.0 if has_ring else 0.0))
		for _pass in range(40):
			var moved := false
			for a in range(spots.size()):
				for b in range(a + 1, spots.size()):
					var d := spots[b] - spots[a]
					var need := reach[a] + reach[b] + 4.0
					var dist := d.length()
					if dist >= need:
						continue
					var dir := d / dist if dist > 0.01 else Vector2(1.0, 0.0)
					var push := (need - dist) * 0.5
					spots[a] -= dir * push
					spots[b] += dir * push
					moved = true
			for i in range(spots.size()):
				spots[i] = Vector2(clampf(spots[i].x, reach[i], size.x - reach[i]),
					clampf(spots[i].y, minf(reach[i], size.y * 0.5), maxf(size.y - reach[i] - 18.0, size.y * 0.5)))
			if not moved:
				break

		var c_i := -1
		for c_v in centres:
			c_i += 1
			if not (c_v is Dictionary):
				continue
			var cd: Dictionary = c_v
			var tag := str(cd.get("tag", ""))
			var aura := float(cd.get("aura", 50.0))
			var lon := float(cd.get("lon", 102.0))
			var lat := float(cd.get("lat", 10.0))
			var prov_idx := int(cd.get("capitalProvIndex", -1))
			var subjects: Array = cd.get("subjects", [])

			var pos: Vector2 = spots[c_i]

			var weak := aura < 40.0
			var glow_r := lerpf(24.0, 44.0, clampf(aura / 100.0, 0.0, 1.0))
			var glow_col := Color(0.76, 0.22, 0.18, 0.24) if weak else Color(0.84, 0.66, 0.22, 0.24)
			var inner_col := Color(0.76, 0.22, 0.18, 0.16) if weak else Color(0.88, 0.72, 0.28, 0.18)

			# Soft aura glow discs
			draw_circle(pos, glow_r, glow_col)
			draw_circle(pos, glow_r * 0.68, inner_col)

			# Dashed ring + outer-ring subject discs
			if not subjects.is_empty():
				var ring_r := glow_r + 6.0
				var dash_col := Color(0.62, 0.14, 0.10, 0.70) if weak else Color(0.54, 0.38, 0.14, 0.65)
				var segs := 24
				for s_i in range(segs):
					if s_i % 2 == 1:
						continue
					var a0 := TAU * float(s_i) / float(segs)
					var a1 := TAU * float(s_i + 1) / float(segs)
					var p0 := pos + Vector2(cos(a0), sin(a0)) * ring_r
					var p1 := pos + Vector2(cos(a1), sin(a1)) * ring_r
					draw_line(p0, p1, dash_col, 1.4, true)

				for j in range(subjects.size()):
					var s_v: Variant = subjects[j]
					if not (s_v is Dictionary):
						continue
					var sd: Dictionary = s_v
					var stag := str(sd.get("tag", ""))
					var may_defect := bool(sd.get("mayDefect", false))
					var ang := -PI * 0.5 + TAU * float(j) / float(subjects.size())
					var spos := pos + Vector2(cos(ang), sin(ang)) * ring_r
					var sub_r := 11.0
					draw_circle(spos, sub_r, Color(0.95, 0.90, 0.78, 0.96))
					var rim_col := Color(0.68, 0.12, 0.08, 0.95) if may_defect else Color(0.55, 0.40, 0.18, 0.85)
					draw_arc(spos, sub_r, 0.0, TAU, 24, rim_col, 1.6, true)
					if font != null and not stag.is_empty():
						var tw := font.get_string_size(stag, HORIZONTAL_ALIGNMENT_CENTER, -1, sub_font_size).x
						draw_string(font, spos + Vector2(-tw * 0.5, 3.5), stag, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_font_size, GezTheme.INK)

			# Gold coin in the middle
			var coin_r := 15.0
			draw_circle(pos, coin_r, Color(0.84, 0.65, 0.24, 0.98))
			draw_arc(pos, coin_r, 0.0, TAU, 32, Color(0.42, 0.26, 0.08, 0.95), 1.8, true)
			if font != null and not tag.is_empty():
				var tw := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size).x
				draw_string(font, pos + Vector2(-tw * 0.5, 4.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, GezTheme.ON_GOLD)

			_hit_circles.append({
				"center": pos,
				"radius": coin_r + 6.0,
				"prov_idx": prov_idx,
				"lat": lat,
				"lon": lon,
			})

var main_view: Control = null
var mandala_panel: PanelContainer = null

var court_shield: TextureRect
var court_ruler_lbl: Label
var court_realm_lbl: Label
var court_aura_lbl: Label

var splendour_val_lbl: Label
var splendour_bar: ProgressBar

var rings_view: MandalaRingsView
var centres_list_box: VBoxContainer

var bunga_heading_lbl: Label
var bunga_summary_lbl: Label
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
	mandala_panel = PanelContainer.new()
	mandala_panel.name = "MandalaPanel"
	mandala_panel.visible = false
	mandala_panel.custom_minimum_size = Vector2(660.0, 790.0)
	add_child(mandala_panel)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)
	mandala_panel.add_child(outer)

	# Header
	var header := HBoxContainer.new()
	outer.add_child(header)

	var title_lbl := GezStyle.title("The Mandala")
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_lbl)

	var close_btn := GezStyle.close_button(close_window)
	close_btn.tooltip_text = "Close The Mandala"
	header.add_child(close_btn)

	# Scrollable body so rings picture + centres + Bunga Mas fit comfortably inside 660x580
	var body_scroll := ScrollContainer.new()
	body_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_child(body_scroll)

	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 6)
	body_scroll.add_child(body)

	# 1. Leading court card
	var court_card := PanelContainer.new()
	court_card.theme_type_variation = "Card"
	body.add_child(court_card)

	var court_row := HBoxContainer.new()
	court_row.add_theme_constant_override("separation", 12)
	court_card.add_child(court_row)

	court_shield = TextureRect.new()
	court_shield.custom_minimum_size = Vector2(46.0, 54.0)
	court_shield.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	court_shield.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	court_row.add_child(court_shield)

	var court_info := VBoxContainer.new()
	court_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	court_row.add_child(court_info)

	court_ruler_lbl = GezStyle.as_heading(Label.new())
	court_ruler_lbl.text = "Chakravartin"
	court_info.add_child(court_ruler_lbl)

	court_realm_lbl = Label.new()
	court_realm_lbl.text = ""
	court_info.add_child(court_realm_lbl)

	court_aura_lbl = Label.new()
	court_aura_lbl.modulate = Color(1.0, 1.0, 1.0, 0.75)
	court_aura_lbl.text = ""
	court_info.add_child(court_aura_lbl)

	# 2. Mandala Splendour meter
	var spl_card := PanelContainer.new()
	spl_card.theme_type_variation = "Card"
	body.add_child(spl_card)

	var spl_box := VBoxContainer.new()
	spl_box.add_theme_constant_override("separation", 3)
	spl_card.add_child(spl_box)

	var spl_head := HBoxContainer.new()
	spl_box.add_child(spl_head)

	var spl_title := GezStyle.as_heading(Label.new())
	spl_title.text = "Mandala Splendour"
	spl_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spl_head.add_child(spl_title)

	splendour_val_lbl = Label.new()
	splendour_val_lbl.text = "0 / 100"
	spl_head.add_child(splendour_val_lbl)

	splendour_bar = RulingMeterBarScript.new()
	splendour_bar.call("set_fill_color", RulingMeterBarScript.FILL_DARK_GOLD)
	spl_box.add_child(splendour_bar)

	var spl_cap := Label.new()
	spl_cap.text = "average aura of the centres"
	spl_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	spl_box.add_child(spl_cap)

	# 3. Rings picture card
	var rings_card := PanelContainer.new()
	rings_card.theme_type_variation = "Card"
	body.add_child(rings_card)

	var rings_box := VBoxContainer.new()
	rings_box.add_theme_constant_override("separation", 3)
	rings_card.add_child(rings_box)

	rings_view = MandalaRingsView.new()
	rings_view.centre_clicked.connect(_on_centre_clicked)
	rings_box.add_child(rings_view)

	var rings_cap := Label.new()
	rings_cap.text = "Glow size = aura · dashed ring = outer-ring subjects · red = falling below 40"
	rings_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rings_cap.modulate = Color(1.0, 1.0, 1.0, 0.75)
	rings_box.add_child(rings_cap)

	# 4. The centres list
	var cen_card := PanelContainer.new()
	cen_card.theme_type_variation = "Card"
	body.add_child(cen_card)

	var cen_box := VBoxContainer.new()
	cen_box.add_theme_constant_override("separation", 4)
	cen_card.add_child(cen_box)

	var cen_title := GezStyle.as_heading(Label.new())
	cen_title.text = "The Centres"
	cen_box.add_child(cen_title)

	centres_list_box = VBoxContainer.new()
	centres_list_box.add_theme_constant_override("separation", 4)
	cen_box.add_child(centres_list_box)

	# 5. Your outer ring / Your centre (Bunga Mas)
	var bunga_card := PanelContainer.new()
	bunga_card.theme_type_variation = "Card"
	body.add_child(bunga_card)

	var bunga_box := VBoxContainer.new()
	bunga_box.add_theme_constant_override("separation", 2)
	bunga_card.add_child(bunga_box)

	bunga_heading_lbl = GezStyle.as_heading(Label.new())
	bunga_heading_lbl.text = "Bunga Mas"
	bunga_box.add_child(bunga_heading_lbl)

	bunga_summary_lbl = Label.new()
	bunga_summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bunga_summary_lbl.text = ""
	bunga_box.add_child(bunga_summary_lbl)

	# 6. Warning strip (always pinned at bottom)
	var warn_card := PanelContainer.new()
	warn_card.theme_type_variation = "Warning"
	outer.add_child(warn_card)

	warning_lbl = Label.new()
	warning_lbl.theme_type_variation = "WarningLabel"
	warning_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warning_lbl.text = ""
	warn_card.add_child(warning_lbl)

func is_open() -> bool:
	return mandala_panel != null and mandala_panel.visible

func open_window() -> void:
	if mandala_panel == null:
		return
	mandala_panel.visible = true
	_position_panel()
	_last_sig = ""
	refresh()

func close_window() -> void:
	if mandala_panel != null:
		mandala_panel.visible = false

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
	var data: Variant = _call_bridge("getMandalaData", [], {})
	if data is Dictionary and main_view != null:
		var show_btn := bool((data as Dictionary).get("playerIsMember", false))
		main_view.call("set_side_visible", "mandala", show_btn)
		if not show_btn and is_open():
			close_window()

func _position_panel() -> void:
	if mandala_panel == null:
		return
	mandala_panel.position = Vector2(8.0, 62.0)

func _on_centre_clicked(prov_idx: int, lat: float, lon: float) -> void:
	if main_view == null:
		return
	var pt: Variant = _call_bridge("getFocusPoint", [lat, lon], null)
	if pt is Vector2:
		main_view.call("focus_map_point", pt, 2.6 / MapScale.k)
	if prov_idx >= 0:
		main_view.call("_select_province_by_index", prov_idx)

func refresh() -> void:
	if not is_open():
		return
	var data: Variant = _call_bridge("getMandalaData", [], {})
	if not (data is Dictionary):
		return
	var d: Dictionary = data
	if main_view != null:
		main_view.call("set_side_visible", "mandala", bool(d.get("playerIsMember", false)))

	var sig := str(d)
	if sig == _last_sig:
		return
	_last_sig = sig

	if not bool(d.get("active", false)):
		court_ruler_lbl.text = "Mandala Dissolved"
		court_realm_lbl.text = "The Mandala tribute rings no longer hold."
		court_aura_lbl.text = ""
		splendour_bar.value = 0.0
		splendour_val_lbl.text = "—"
		rings_view.set_centres([])
		_clear_children(centres_list_box)
		bunga_summary_lbl.text = ""
		warning_lbl.text = "The Mandala system is no longer active."
		return

	# 1. Leading court card
	var c_tag := str(d.get("courtTag", ""))
	var c_name := str(d.get("courtName", ""))
	var c_ruler := str(d.get("courtRuler", ""))
	var is_foremost := bool(d.get("courtIsForemost", false))
	var rank_line := str(d.get("courtRankLine", ""))
	var c_aura := float(d.get("courtAura", 0.0))
	var c_rings := int(d.get("courtRingCount", 0))
	court_ruler_lbl.text = ("King %s · Chakravartin" % c_ruler) if is_foremost else ("King %s" % c_ruler)
	court_realm_lbl.text = "%s (%s) — %s" % [c_name, c_tag, rank_line]
	var court_word := "court" if c_rings == 1 else "courts"
	court_aura_lbl.text = "Aura %.0f · %d %s in the outer ring" % [c_aura, c_rings, court_word]
	if main_view != null and not c_tag.is_empty():
		court_shield.texture = main_view.call(
			"_get_country_arms_texture",
			c_tag,
			int(d.get("courtR", 180)),
			int(d.get("courtG", 140)),
			int(d.get("courtB", 80))
		)

	# 2. Mandala Splendour
	var spl := float(d.get("splendour", 0.0))
	splendour_bar.value = clampf(spl, 0.0, 100.0)
	splendour_val_lbl.text = "%.0f / 100" % spl

	# 3. Rings picture
	var centres: Array = d.get("centers", [])
	rings_view.set_centres(centres)

	# 4. The centres list
	_clear_children(centres_list_box)
	for c_v in centres:
		if not (c_v is Dictionary):
			continue
		var cd: Dictionary = c_v
		var ctag := str(cd.get("tag", ""))
		var cname := str(cd.get("name", ctag))
		var aura := float(cd.get("aura", 0.0))
		var ring_tags := str(cd.get("ringTags", "—"))

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		if aura < 40.0:
			row.modulate = Color(0.88, 0.36, 0.30, 1.0)

		var sh := TextureRect.new()
		sh.custom_minimum_size = Vector2(22.0, 26.0)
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
		nl.text = "%s (%s)" % [cname, ctag]
		nl.custom_minimum_size = Vector2(150.0, 0.0)
		nl.clip_text = true
		nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(nl)

		var bar: ProgressBar = RulingMeterBarScript.new()
		bar.custom_minimum_size = Vector2(110.0, 12.0)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.value = clampf(aura, 0.0, 100.0)
		bar.call("set_fill_color", RulingMeterBarScript.FILL_DARK_RED if aura < 40.0 else RulingMeterBarScript.FILL_DARK_GOLD)
		row.add_child(bar)

		var al := Label.new()
		al.text = "%.0f" % aura
		al.custom_minimum_size = Vector2(28.0, 0.0)
		al.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(al)

		var rl := Label.new()
		rl.text = "ring: %s" % ring_tags
		rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rl.clip_text = true
		rl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(rl)

		centres_list_box.add_child(row)

	# 5. Bunga Mas
	bunga_heading_lbl.text = str(d.get("bungaHeading", "Bunga Mas"))
	var summary := str(d.get("bungaSummary", ""))
	var bunga_rows: Array = d.get("bungaRows", [])
	if not bunga_rows.is_empty():
		var parts: Array[String] = []
		for b_v in bunga_rows:
			if b_v is Dictionary:
				var bd: Dictionary = b_v
				parts.append("%s (%s): %d ducats, %s" % [str(bd.get("name", "")), str(bd.get("tag", "")), int(bd.get("gold", 0)), str(bd.get("mood", "content"))])
		summary += "\n" + "  ·  ".join(parts)
	bunga_summary_lbl.text = summary

	# 6. Warning strip
	warning_lbl.text = str(d.get("warningText", ""))
