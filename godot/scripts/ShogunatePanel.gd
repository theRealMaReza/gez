extends Control

const RulingMeterBarScript := preload("res://scripts/RulingMeterBar.gd")

# Japanese Shogunate — "The Bakufu" window (Phase 20.8, mock-up A).
# Plain Godot controls styled by the shared Phase 20 Theme:
# 1. Shogun card (shield, "Shogun <name>", realm & tag, years as Shogun)
# 2. Bakufu Authority meter (dark red fill, red tick at 25, gold tick at 60)
# 3. Kanrei rotation row (three sankanrei houses, gold outline on current Kanrei)
#    + thin divider + Kamakura Kubo (Kanto, loyal / wavering / hostile)
# 4. Shugo loyalty (three columns of house name, small loyalty bar, number;
#    sorted highest first; 6 highest + "+ N more..." expander)
# 5. Warning strip ("Warning" card variation)

var main_view: Control = null
var bakufu_panel: PanelContainer = null

var shogun_shield: TextureRect
var shogun_ruler_lbl: Label
var shogun_realm_lbl: Label

var auth_val_lbl: Label
var auth_bar: ProgressBar

var kanrei_row: HBoxContainer
var shugo_grid: GridContainer
var shugo_scroll: ScrollContainer
var shugo_more_btn: Button
var warning_lbl: Label

var _last_sig: String = ""
var _shugo_expanded: bool = false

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
	bakufu_panel = PanelContainer.new()
	bakufu_panel.name = "ShogunatePanel"
	bakufu_panel.visible = false
	bakufu_panel.custom_minimum_size = Vector2(660.0, 580.0)
	add_child(bakufu_panel)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	bakufu_panel.add_child(outer)

	# Header
	var header := HBoxContainer.new()
	outer.add_child(header)

	var title_lbl := GezStyle.title("The Bakufu")
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_lbl)

	var close_btn := GezStyle.close_button(close_window)
	close_btn.tooltip_text = "Close The Bakufu"
	header.add_child(close_btn)

	# 1. Shogun card
	var shogun_card := PanelContainer.new()
	shogun_card.theme_type_variation = "Card"
	outer.add_child(shogun_card)

	var shogun_row := HBoxContainer.new()
	shogun_row.add_theme_constant_override("separation", 12)
	shogun_card.add_child(shogun_row)

	shogun_shield = TextureRect.new()
	shogun_shield.custom_minimum_size = Vector2(52.0, 60.0)
	shogun_shield.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shogun_shield.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	shogun_row.add_child(shogun_shield)

	var shogun_info := VBoxContainer.new()
	shogun_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shogun_row.add_child(shogun_info)

	shogun_ruler_lbl = GezStyle.as_heading(Label.new())
	shogun_ruler_lbl.text = "Shogun"
	shogun_info.add_child(shogun_ruler_lbl)

	shogun_realm_lbl = Label.new()
	shogun_realm_lbl.text = ""
	shogun_info.add_child(shogun_realm_lbl)

	# 2. Bakufu Authority meter
	var auth_card := PanelContainer.new()
	auth_card.theme_type_variation = "Card"
	outer.add_child(auth_card)

	var auth_box := VBoxContainer.new()
	auth_box.add_theme_constant_override("separation", 4)
	auth_card.add_child(auth_box)

	var auth_head := HBoxContainer.new()
	auth_box.add_child(auth_head)

	var auth_title := GezStyle.as_heading(Label.new())
	auth_title.text = "Bakufu Authority"
	auth_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	auth_head.add_child(auth_title)

	auth_val_lbl = Label.new()
	auth_val_lbl.text = "0 / 100"
	auth_head.add_child(auth_val_lbl)

	auth_bar = RulingMeterBarScript.new()
	auth_bar.set_fill_color(RulingMeterBarScript.FILL_DARK_RED)
	auth_bar.set_ticks([
		{"value": 25.0, "color": RulingMeterBarScript.TICK_RED},
		{"value": 60.0, "color": RulingMeterBarScript.TICK_GOLD},
	])
	auth_box.add_child(auth_bar)

	var auth_cap := Label.new()
	auth_cap.text = "Sengoku below 25  ·  Tenka Tōitsu at 60"
	auth_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	auth_box.add_child(auth_cap)

	# 3. Kanrei rotation + Kamakura Kubo
	var kan_card := PanelContainer.new()
	kan_card.theme_type_variation = "Card"
	outer.add_child(kan_card)

	var kan_box := VBoxContainer.new()
	kan_box.add_theme_constant_override("separation", 6)
	kan_card.add_child(kan_box)

	var kan_title := GezStyle.as_heading(Label.new())
	kan_title.text = "Kanrei Rotation & Kamakura Kubō"
	kan_box.add_child(kan_title)

	kanrei_row = HBoxContainer.new()
	kanrei_row.alignment = BoxContainer.ALIGNMENT_CENTER
	kanrei_row.add_theme_constant_override("separation", 10)
	kan_box.add_child(kanrei_row)

	# 4. Shugo loyalty (3 columns)
	var shugo_card := PanelContainer.new()
	shugo_card.theme_type_variation = "Card"
	shugo_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(shugo_card)

	var shugo_box := VBoxContainer.new()
	shugo_box.add_theme_constant_override("separation", 6)
	shugo_card.add_child(shugo_box)

	var shugo_head := HBoxContainer.new()
	shugo_box.add_child(shugo_head)

	var shugo_title := GezStyle.as_heading(Label.new())
	shugo_title.text = "Shugo Loyalty"
	shugo_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shugo_head.add_child(shugo_title)

	shugo_more_btn = Button.new()
	shugo_more_btn.visible = false
	shugo_more_btn.pressed.connect(_on_toggle_shugo_expand)
	shugo_head.add_child(shugo_more_btn)

	shugo_scroll = ScrollContainer.new()
	shugo_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shugo_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shugo_scroll.custom_minimum_size = Vector2(600.0, 108.0)
	shugo_box.add_child(shugo_scroll)

	shugo_grid = GridContainer.new()
	shugo_grid.columns = 3
	shugo_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shugo_grid.add_theme_constant_override("h_separation", 14)
	shugo_grid.add_theme_constant_override("v_separation", 6)
	shugo_scroll.add_child(shugo_grid)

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
	return bakufu_panel != null and bakufu_panel.visible

func open_window() -> void:
	if bakufu_panel == null:
		return
	bakufu_panel.visible = true
	_position_panel()
	_last_sig = ""
	refresh()

func close_window() -> void:
	if bakufu_panel != null:
		bakufu_panel.visible = false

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
	var data: Variant = _call_bridge("getShogunateData", [], {})
	if data is Dictionary and main_view != null:
		var show_btn := bool((data as Dictionary).get("playerIsMember", false))
		main_view.call("set_side_visible", "shogunate", show_btn)
		if not show_btn and is_open():
			close_window()

func _position_panel() -> void:
	if bakufu_panel == null:
		return
	bakufu_panel.position = Vector2(8.0, 62.0)

func _on_toggle_shugo_expand() -> void:
	_shugo_expanded = not _shugo_expanded
	_last_sig = ""
	refresh()

func refresh() -> void:
	if not is_open():
		return
	var data: Variant = _call_bridge("getShogunateData", [], {})
	if not (data is Dictionary):
		return
	var d: Dictionary = data
	if main_view != null:
		main_view.call("set_side_visible", "shogunate", bool(d.get("playerIsMember", false)))

	var sig := str(d) + "|exp=" + str(_shugo_expanded)
	if sig == _last_sig:
		return
	_last_sig = sig

	if not bool(d.get("active", false)):
		shogun_ruler_lbl.text = "Shogunate Dissolved"
		shogun_realm_lbl.text = "The Bakufu no longer sits."
		auth_bar.value = 0.0
		auth_val_lbl.text = "—"
		_clear_children(kanrei_row)
		_clear_children(shugo_grid)
		shugo_more_btn.visible = false
		warning_lbl.text = "The Shogunate is no longer active."
		return

	# 1. Shogun card
	var s_tag := str(d.get("shogunTag", ""))
	var s_name := str(d.get("shogunName", "Vacant"))
	var s_ruler := str(d.get("shogunRuler", "Interregnum"))
	var s_years := int(d.get("shogunYears", 1))
	var yr_word := "year" if s_years == 1 else "years"
	shogun_ruler_lbl.text = "Shogun %s" % s_ruler
	shogun_realm_lbl.text = "%s (%s) — %d %s as Shogun" % [s_name, s_tag, s_years, yr_word]
	if main_view != null and not s_tag.is_empty():
		shogun_shield.texture = main_view.call(
			"_get_country_arms_texture",
			s_tag,
			int(d.get("shogunR", 180)),
			int(d.get("shogunG", 140)),
			int(d.get("shogunB", 80))
		)

	# 2. Bakufu Authority
	var auth := float(d.get("authority", 0.0))
	var monthly := float(d.get("monthlyAuthority", 0.0))
	auth_bar.value = clampf(auth, 0.0, 100.0)
	auth_val_lbl.text = "%.0f / 100 (%+.2f / mo)" % [auth, monthly]

	# 3. Kanrei rotation + Kamakura Kubo
	_clear_children(kanrei_row)
	var kanrei_list: Array = d.get("kanreiRotation", [])
	for k_v in kanrei_list:
		if not (k_v is Dictionary):
			continue
		var kd: Dictionary = k_v
		var is_cur := bool(kd.get("isCurrent", false))
		var slot: Control
		if is_cur:
			var frame := PanelContainer.new()
			frame.theme_type_variation = "Card"
			slot = frame
		else:
			slot = MarginContainer.new()

		var col := VBoxContainer.new()
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.custom_minimum_size = Vector2(108.0, 0.0)
		slot.add_child(col)

		var k_tag := str(kd.get("tag", ""))
		var k_name := str(kd.get("name", k_tag))
		var shield := TextureRect.new()
		shield.custom_minimum_size = Vector2(36.0, 42.0)
		shield.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shield.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		shield.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		if main_view != null and not k_tag.is_empty():
			shield.texture = main_view.call(
				"_get_country_arms_texture",
				k_tag,
				int(kd.get("r", 180)),
				int(kd.get("g", 140)),
				int(kd.get("b", 80))
			)
		col.add_child(shield)

		var n_lbl := Label.new()
		n_lbl.text = k_name
		n_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n_lbl.clip_text = true
		n_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		col.add_child(n_lbl)

		var st_lbl := Label.new()
		st_lbl.text = str(kd.get("status", ""))
		st_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(st_lbl)

		kanrei_row.add_child(slot)

	var kubo_v: Variant = d.get("kantoKubo", {})
	if kubo_v is Dictionary and bool((kubo_v as Dictionary).get("present", false)):
		var kubo: Dictionary = kubo_v
		var vsep := VSeparator.new()
		kanrei_row.add_child(vsep)

		var kcol := VBoxContainer.new()
		kcol.alignment = BoxContainer.ALIGNMENT_CENTER
		kcol.custom_minimum_size = Vector2(124.0, 0.0)

		var kb_tag := str(kubo.get("tag", ""))
		var kb_name := str(kubo.get("name", kb_tag))
		var kb_stance := str(kubo.get("stance", "wavering"))

		var kb_shield := TextureRect.new()
		kb_shield.custom_minimum_size = Vector2(36.0, 42.0)
		kb_shield.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		kb_shield.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		kb_shield.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		if main_view != null and not kb_tag.is_empty():
			kb_shield.texture = main_view.call(
				"_get_country_arms_texture",
				kb_tag,
				int(kubo.get("r", 180)),
				int(kubo.get("g", 140)),
				int(kubo.get("b", 80))
			)
		kcol.add_child(kb_shield)

		var kb_lbl := Label.new()
		kb_lbl.text = kb_name
		kb_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		kb_lbl.clip_text = true
		kb_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		kcol.add_child(kb_lbl)

		var kb_sub := Label.new()
		kb_sub.text = "Kantō · %s" % kb_stance
		kb_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		kcol.add_child(kb_sub)

		kanrei_row.add_child(kcol)

	# 4. Shugo loyalty (3 columns, top 6 then "+ N more...")
	_clear_children(shugo_grid)
	var shugo_all: Array = d.get("shugo", [])
	var max_collapsed := 6
	var show_count := shugo_all.size() if _shugo_expanded else mini(shugo_all.size(), max_collapsed)
	if shugo_all.size() > max_collapsed:
		shugo_more_btn.visible = true
		shugo_more_btn.text = "Show fewer" if _shugo_expanded else ("+ %d more…" % (shugo_all.size() - max_collapsed))
	else:
		shugo_more_btn.visible = false

	for i in range(show_count):
		var s_v: Variant = shugo_all[i]
		if not (s_v is Dictionary):
			continue
		var sd: Dictionary = s_v
		var stag := str(sd.get("tag", ""))
		var sname := str(sd.get("name", stag))
		var loy := float(sd.get("loyalty", 0.0))
		var provs := int(sd.get("provinces", 0))

		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", 2)
		cell.tooltip_text = "%s (%s) — %d provinces" % [sname, stag, provs]

		var top := HBoxContainer.new()
		cell.add_child(top)

		var hl := Label.new()
		hl.text = sname
		hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hl.clip_text = true
		hl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		top.add_child(hl)

		var nl := Label.new()
		nl.text = "%.0f" % loy
		top.add_child(nl)

		var bar: ProgressBar = RulingMeterBarScript.new()
		bar.custom_minimum_size = Vector2(0.0, 10.0)
		bar.value = clampf(loy, 0.0, 100.0)
		bar.call("set_fill_color", RulingMeterBarScript.FILL_DARK_RED if loy < 35.0 else RulingMeterBarScript.FILL_DARK_GOLD)
		cell.add_child(bar)

		shugo_grid.add_child(cell)

	# 5. Warning strip
	warning_lbl.text = str(d.get("warningText", ""))
