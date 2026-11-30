extends Control

const RulingMeterBarScript := preload("res://scripts/RulingMeterBar.gd")

# Steppe Kurultai — "The Kurultai" window (Phase 20.8, mock-up A).
# Plain Godot controls styled by the shared Phase 20 Theme:
# 1. Khagan card (shield with gold rim if Chinggisid, "Great Khagan <name>", realm, dynasty,
#    "puppet Khan" when applicable, and "Real power: ..." / "Usurper: ..." line)
# 2. Khaganate Authority meter (dark red fill, red tick at 30)
# 3. The hordes (N): shield (gold rim = Golden Lineage), name, bordered "Altan Urugh" / "Taishi" tag,
#    legitimacy bar and number, sorted by legitimacy; 6 shown + "... N more" expander
# 4. If a Great Kurultai met now: vote forecast line (no dice)
# 5. Warning strip ("Warning" card variation)

var main_view: Control = null
var kurultai_panel: PanelContainer = null

var khagan_rim: PanelContainer
var khagan_shield: TextureRect
var khagan_ruler_lbl: Label
var khagan_realm_lbl: Label
var khagan_power_lbl: Label

var auth_val_lbl: Label
var auth_bar: ProgressBar

var hordes_heading_lbl: Label
var hordes_more_btn: Button
var hordes_list_box: VBoxContainer

var forecast_lbl: Label
var warning_lbl: Label

var _last_sig: String = ""
var _hordes_expanded: bool = false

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
	kurultai_panel = PanelContainer.new()
	kurultai_panel.name = "KurultaiPanel"
	kurultai_panel.visible = false
	kurultai_panel.custom_minimum_size = Vector2(660.0, 620.0)
	add_child(kurultai_panel)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	kurultai_panel.add_child(outer)

	# Header
	var header := HBoxContainer.new()
	outer.add_child(header)

	var title_lbl := GezStyle.title("The Kurultai")
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_lbl)

	var close_btn := GezStyle.close_button(close_window)
	close_btn.tooltip_text = "Close The Kurultai"
	header.add_child(close_btn)

	# 1. Khagan card
	var khagan_card := PanelContainer.new()
	khagan_card.theme_type_variation = "Card"
	outer.add_child(khagan_card)

	var khagan_row := HBoxContainer.new()
	khagan_row.add_theme_constant_override("separation", 12)
	khagan_card.add_child(khagan_row)

	khagan_rim = PanelContainer.new()
	khagan_rim.theme_type_variation = "Card"
	khagan_row.add_child(khagan_rim)

	khagan_shield = TextureRect.new()
	khagan_shield.custom_minimum_size = Vector2(48.0, 56.0)
	khagan_shield.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	khagan_shield.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	khagan_rim.add_child(khagan_shield)

	var khagan_info := VBoxContainer.new()
	khagan_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	khagan_row.add_child(khagan_info)

	khagan_ruler_lbl = GezStyle.as_heading(Label.new())
	khagan_ruler_lbl.text = "Great Khagan"
	khagan_info.add_child(khagan_ruler_lbl)

	khagan_realm_lbl = Label.new()
	khagan_realm_lbl.text = ""
	khagan_info.add_child(khagan_realm_lbl)

	khagan_power_lbl = Label.new()
	khagan_power_lbl.modulate = Color(1.0, 1.0, 1.0, 0.78)
	khagan_power_lbl.text = ""
	khagan_power_lbl.visible = false
	khagan_info.add_child(khagan_power_lbl)

	# 2. Khaganate Authority meter
	var auth_card := PanelContainer.new()
	auth_card.theme_type_variation = "Card"
	outer.add_child(auth_card)

	var auth_box := VBoxContainer.new()
	auth_box.add_theme_constant_override("separation", 4)
	auth_card.add_child(auth_box)

	var auth_head := HBoxContainer.new()
	auth_box.add_child(auth_head)

	var auth_title := GezStyle.as_heading(Label.new())
	auth_title.text = "Khaganate Authority"
	auth_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	auth_head.add_child(auth_title)

	auth_val_lbl = Label.new()
	auth_val_lbl.text = "0 / 100"
	auth_head.add_child(auth_val_lbl)

	auth_bar = RulingMeterBarScript.new()
	auth_bar.call("set_fill_color", RulingMeterBarScript.FILL_DARK_RED)
	auth_bar.call("set_ticks", [
		{"value": 30.0, "color": RulingMeterBarScript.TICK_RED},
	])
	auth_box.add_child(auth_bar)

	var auth_cap := Label.new()
	auth_cap.text = "Below 30, the Khagan's death calls a Great Kurultai that may move the title."
	auth_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	auth_box.add_child(auth_cap)

	# 3. The hordes (N)
	var hordes_card := PanelContainer.new()
	hordes_card.theme_type_variation = "Card"
	hordes_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(hordes_card)

	var hordes_box := VBoxContainer.new()
	hordes_box.add_theme_constant_override("separation", 6)
	hordes_card.add_child(hordes_box)

	var hordes_head := HBoxContainer.new()
	hordes_head.add_theme_constant_override("separation", 8)
	hordes_box.add_child(hordes_head)

	hordes_heading_lbl = GezStyle.as_heading(Label.new())
	hordes_heading_lbl.text = "The Hordes"
	hordes_heading_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hordes_head.add_child(hordes_heading_lbl)

	var rim_note := Label.new()
	rim_note.text = "gold rim = Golden Lineage"
	rim_note.modulate = Color(1.0, 1.0, 1.0, 0.72)
	hordes_head.add_child(rim_note)

	hordes_more_btn = Button.new()
	hordes_more_btn.visible = false
	hordes_more_btn.pressed.connect(_on_toggle_hordes_expand)
	hordes_head.add_child(hordes_more_btn)

	var hordes_scroll := ScrollContainer.new()
	hordes_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hordes_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hordes_scroll.custom_minimum_size = Vector2(600.0, 190.0)
	hordes_box.add_child(hordes_scroll)

	hordes_list_box = VBoxContainer.new()
	hordes_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hordes_list_box.add_theme_constant_override("separation", 4)
	hordes_scroll.add_child(hordes_list_box)

	# 4. If a Great Kurultai met now
	var fc_card := PanelContainer.new()
	fc_card.theme_type_variation = "Card"
	outer.add_child(fc_card)

	var fc_box := VBoxContainer.new()
	fc_box.add_theme_constant_override("separation", 2)
	fc_card.add_child(fc_box)

	var fc_title := GezStyle.as_heading(Label.new())
	fc_title.text = "If a Great Kurultai Met Now"
	fc_box.add_child(fc_title)

	forecast_lbl = Label.new()
	forecast_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	forecast_lbl.text = ""
	fc_box.add_child(forecast_lbl)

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
	return kurultai_panel != null and kurultai_panel.visible

func open_window() -> void:
	if kurultai_panel == null:
		return
	kurultai_panel.visible = true
	_position_panel()
	_last_sig = ""
	refresh()

func close_window() -> void:
	if kurultai_panel != null:
		kurultai_panel.visible = false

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
	var data: Variant = _call_bridge("getKurultaiData", [], {})
	if data is Dictionary and main_view != null:
		var show_btn := bool((data as Dictionary).get("playerIsMember", false))
		main_view.call("set_side_visible", "kurultai", show_btn)
		if not show_btn and is_open():
			close_window()

func _position_panel() -> void:
	if kurultai_panel == null:
		return
	kurultai_panel.position = Vector2(8.0, 62.0)

func _on_toggle_hordes_expand() -> void:
	_hordes_expanded = not _hordes_expanded
	_last_sig = ""
	refresh()

func refresh() -> void:
	if not is_open():
		return
	var data: Variant = _call_bridge("getKurultaiData", [], {})
	if not (data is Dictionary):
		return
	var d: Dictionary = data
	if main_view != null:
		main_view.call("set_side_visible", "kurultai", bool(d.get("playerIsMember", false)))

	var sig := str(d) + "|exp=" + str(_hordes_expanded)
	if sig == _last_sig:
		return
	_last_sig = sig

	if not bool(d.get("active", false)):
		khagan_ruler_lbl.text = "Kurultai Dissolved"
		khagan_realm_lbl.text = "The Great Kurultai no longer gathers."
		khagan_power_lbl.visible = false
		auth_bar.value = 0.0
		auth_val_lbl.text = "—"
		_clear_children(hordes_list_box)
		hordes_more_btn.visible = false
		forecast_lbl.text = "—"
		warning_lbl.text = "The Steppe Kurultai is no longer active."
		return

	# 1. Khagan card
	var k_tag := str(d.get("khaganTag", ""))
	var k_name := str(d.get("khaganName", "Vacant"))
	var k_ruler := str(d.get("khaganRuler", "Interregnum"))
	var k_dyn := str(d.get("khaganDynasty", ""))
	var k_chinggisid := bool(d.get("khaganIsChinggisid", false))
	var k_puppet := bool(d.get("khaganIsPuppet", false))
	var real_power := str(d.get("realPowerLine", ""))

	khagan_rim.theme_type_variation = "Card" if k_chinggisid else "Bare"
	khagan_ruler_lbl.text = "Great Khagan %s" % k_ruler
	var parts: Array[String] = ["%s (%s)" % [k_name, k_tag]]
	if not k_dyn.is_empty():
		parts.append(k_dyn)
	if k_puppet:
		parts.append("puppet Khan")
	khagan_realm_lbl.text = " · ".join(parts)
	khagan_power_lbl.text = real_power
	khagan_power_lbl.visible = not real_power.is_empty()

	if main_view != null and not k_tag.is_empty():
		khagan_shield.texture = main_view.call(
			"_get_country_arms_texture",
			k_tag,
			int(d.get("khaganR", 180)),
			int(d.get("khaganG", 140)),
			int(d.get("khaganB", 80))
		)

	# 2. Khaganate Authority
	var auth := float(d.get("authority", 0.0))
	var monthly := float(d.get("monthlyAuthority", 0.0))
	auth_bar.value = clampf(auth, 0.0, 100.0)
	auth_val_lbl.text = "%.0f / 100 (%+.2f / mo)" % [auth, monthly]

	# 3. The hordes (N)
	var hordes: Array = d.get("hordes", [])
	var h_count := int(d.get("hordeCount", hordes.size()))
	hordes_heading_lbl.text = "The Hordes (%d)" % h_count

	_clear_children(hordes_list_box)
	var max_collapsed := 5
	var show_count := hordes.size() if _hordes_expanded else mini(hordes.size(), max_collapsed)
	if hordes.size() > max_collapsed:
		hordes_more_btn.visible = true
		hordes_more_btn.text = "Show fewer" if _hordes_expanded else ("… %d more" % (hordes.size() - max_collapsed))
	else:
		hordes_more_btn.visible = false

	for i in range(show_count):
		var h_v: Variant = hordes[i]
		if not (h_v is Dictionary):
			continue
		var hd: Dictionary = h_v
		var htag := str(hd.get("tag", ""))
		var hname := str(hd.get("name", htag))
		var is_altan := bool(hd.get("isChinggisid", false))
		var btag := str(hd.get("bloodlineTag", "Taishi"))
		var leg := float(hd.get("legitimacy", 0.0))

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)

		var rim := PanelContainer.new()
		rim.theme_type_variation = "Card" if is_altan else "Bare"
		var sh := TextureRect.new()
		sh.custom_minimum_size = Vector2(22.0, 26.0)
		sh.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sh.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if main_view != null and not htag.is_empty():
			sh.texture = main_view.call(
				"_get_country_arms_texture",
				htag,
				int(hd.get("r", 180)),
				int(hd.get("g", 140)),
				int(hd.get("b", 80))
			)
		rim.add_child(sh)
		row.add_child(rim)

		var nl := Label.new()
		nl.text = "%s (%s)" % [hname, htag]
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(nl)

		var tag_card := PanelContainer.new()
		tag_card.theme_type_variation = "Card"
		if is_altan:
			tag_card.modulate = Color(1.0, 0.95, 0.78, 1.0)
		var tag_lbl := Label.new()
		tag_lbl.text = btag
		tag_card.add_child(tag_lbl)
		row.add_child(tag_card)

		var bar: ProgressBar = RulingMeterBarScript.new()
		bar.custom_minimum_size = Vector2(110.0, 12.0)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.value = clampf(leg, 0.0, 100.0)
		bar.call("set_fill_color", RulingMeterBarScript.FILL_DARK_RED if leg < 35.0 else RulingMeterBarScript.FILL_DARK_GOLD)
		row.add_child(bar)

		var leg_lbl := Label.new()
		leg_lbl.text = "%.0f" % leg
		leg_lbl.custom_minimum_size = Vector2(30.0, 0.0)
		leg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(leg_lbl)

		hordes_list_box.add_child(row)

	# 4. Vote forecast
	forecast_lbl.text = str(d.get("forecastLine", ""))

	# 5. Warning strip
	warning_lbl.text = str(d.get("warningText", ""))
