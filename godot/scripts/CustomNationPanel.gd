extends Control

# Phase 27 Part 4: Custom Nation Designer (owner's pick: Layout B — Map Sidebar).
# Fits 1280 x 800 in the dark Phase 20 Theme:
#   - 500 px left sidebar (Flag, Identity, Ruler, Land, Budget + footer)
#   - 240 px right Preview stand (live flag + live full-body 3D ruler & heir)
#   - Bottom Budget ribbon (meter, limit presets 200/400/600/800/∞, chips)
#   - Live clickable map on every tab (left-click toggle province, right-click capital)

var main_view: Control = null
var lobby_mode: bool = false
var _lobby_callback: Callable = Callable()

var _catalog: Dictionary = {}
var _design: Dictionary = {}
var _eval: Dictionary = {}
var _saved_designs: Array = []
var _prov_cache: Dictionary = {} # provinceIndex -> info dict
var _undo_stack: Array = []
var _flag_seed: int = 1453
var _gene_seed: int = 1453

var _active_tab: String = "flag" # flag | identity | ruler | land | budget
var _editing_heir: bool = false
var _looks_group: String = "colouring" # face | colouring | body

# Main layout containers
var _sidebar: PanelContainer
var _preview_stand: PanelContainer
var _budget_ribbon: PanelContainer
var _map_overlay: Control
var _hover_tip: PanelContainer
var _hover_tip_box: VBoxContainer
var _hover_prov: Dictionary = {}
var _hover_screen_pos: Vector2 = Vector2.ZERO

# Header & footer widgets
var _hdr_flag: TextureRect
var _hdr_title: Label
var _tab_buttons: Dictionary = {}
var _tab_pages: Dictionary = {}
var _start_btn: Button
var _load_menu_btn: MenuButton
var _status_toast: Label

# Preview stand widgets
var _preview_flag_wrap: VBoxContainer
var _preview_flag_rect: TextureRect
var _preview_portraits_row: HBoxContainer
var _preview_ruler_rect: TextureRect
var _preview_heir_rect: TextureRect
var _preview_ruler_lbl: Label
var _preview_heir_lbl: Label
var _preview_caption_lbl: Label

# Budget ribbon widgets
var _ribbon_total_lbl: Label
var _ribbon_ach_badge: PanelContainer
var _ribbon_preset_btns: Dictionary = {}
var _ribbon_bar: Control
var _ribbon_chips_lbl: Label
var _ribbon_prov_lbl: Label

# Tab-specific dynamic containers
var _flag_shape_grid: HBoxContainer
var _flag_pattern_grid: GridContainer
var _flag_charge_grid: GridContainer
var _flag_color_rows: Dictionary = {}
var _flag_shape_lbl: Label
var _flag_pattern_lbl: Label
var _flag_charge_lbl: Label

var _id_name_edit: LineEdit
var _id_adj_edit: LineEdit
var _id_tag_edit: LineEdit
var _id_color_row: HBoxContainer
var _id_religion_opt: OptionButton
var _id_lang_opt: OptionButton
var _id_culture_opt: OptionButton
var _id_group_opt: OptionButton
var _id_gov_btns: Dictionary = {}
var _id_rank_btns: Dictionary = {}
var _id_tech_lbls: Dictionary = {}
var _id_mission_opt: OptionButton

var _ruler_toggle_btn: Button
var _heir_toggle_btn: Button
var _char_name_edit: LineEdit
var _char_dynasty_edit: LineEdit
var _char_male_btn: Button
var _char_female_btn: Button
var _char_age_spin: SpinBox
var _char_skill_lbls: Dictionary = {}
var _char_skill_pts_lbl: Label
var _char_traits_row: HBoxContainer
var _char_traits_pts_lbl: Label
var _char_looks_btns: Dictionary = {}
var _char_sliders_box: VBoxContainer
var _char_genes_caption: Label
var _heir_summary_card: PanelContainer
var _heir_summary_lbl: Label

var _land_count_lbl: Label
var _land_pts_lbl: Label
var _land_bar: ProgressBar
var _land_list_box: VBoxContainer
var _land_taken_box: VBoxContainer
var _land_map_btns: Dictionary = {}

var _budget_total_lbl: Label
var _budget_bar: Control
var _budget_rows_box: VBoxContainer
var _budget_ach_badge: PanelContainer
var _budget_preset_btns: Dictionary = {}
var _budget_saved_box: VBoxContainer

var _find_popup: PanelContainer
var _find_input: LineEdit
var _find_results: VBoxContainer
var _trait_popup: PopupMenu
var _selected_saved_index: int = -1

var _syncing_ui: bool = false
var _charge_thumb_cache: Dictionary = {}

const SEG_COLORS := {
	"land": Color(0.18, 0.62, 0.64),
	"rank": Color(0.82, 0.63, 0.25),
	"ruler": Color(0.56, 0.34, 0.72),
	"heir": Color(0.76, 0.40, 0.56),
	"traits": Color(0.32, 0.52, 0.78),
	"tech": Color(0.38, 0.68, 0.38),
}


func setup(host: Control) -> void:
	main_view = host
	name = "CustomNationPanel"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

	_build_map_overlay()
	_build_sidebar()
	_build_preview_stand()
	_build_budget_ribbon()
	_build_hover_tooltip()
	_build_find_popup()
	_trait_popup = PopupMenu.new()
	_trait_popup.id_pressed.connect(_on_add_trait_selected)
	add_child(_trait_popup)


func open_designer(initial_design: Dictionary = {}, is_lobby: bool = false, lobby_cb: Callable = Callable()) -> void:
	lobby_mode = is_lobby
	_lobby_callback = lobby_cb
	_ensure_catalog()
	if initial_design.is_empty():
		_design = _make_default_design()
	else:
		_design = initial_design.duplicate(true)
	_undo_stack.clear()
	_active_tab = "flag"
	_editing_heir = false
	_hover_prov = {}
	_hover_tip.visible = false
	if _find_popup != null:
		_find_popup.visible = false
	_start_btn.text = "Confirm Nation" if lobby_mode else "Start Game"
	visible = true
	if main_view != null and main_view.has_method("set_outliner_hidden_for_designer"):
		main_view.call("set_outliner_hidden_for_designer", true)
	_refresh_saved_designs()
	_reevaluate_and_refresh_all()
	select_tab("flag")


func close_designer() -> void:
	visible = false
	_hover_tip.visible = false
	if _find_popup != null:
		_find_popup.visible = false
	if main_view != null and main_view.has_method("set_outliner_hidden_for_designer"):
		main_view.call("set_outliner_hidden_for_designer", false)


func is_designer_open() -> bool:
	return visible


func select_tab(tab_key: String) -> void:
	_active_tab = tab_key
	if _hover_tip != null:
		_hover_tip.visible = false
	for k in _tab_buttons.keys():
		var b: Button = _tab_buttons[k]
		var active: bool = (k == tab_key)
		b.button_pressed = active
		_style_tab_button(b, active)
	for k in _tab_pages.keys():
		var p: Control = _tab_pages[k]
		p.visible = (k == tab_key)
	_update_preview_stand_layout()
	_refresh_active_tab()


# Snapshot helper: loads the Kingdom of Arborea example (Sardinia + Corsica, capital Oristano)
func load_showcase_arborea() -> void:
	_ensure_catalog()
	var picked: Array = []
	var cap_idx: int = -1
	for pname in ["Oristano", "Cagliari", "Sassari", "Ajaccio"]:
		var hits: Array = _bridge("searchProvincesForCustomNation", [pname], [])
		for h in hits:
			if h is Dictionary and str(h.get("name", "")).to_lower() == pname.to_lower():
				var idx := int(h.get("provinceIndex", -1))
				if idx >= 0 and not picked.has(idx):
					picked.append(idx)
					if pname == "Oristano":
						cap_idx = idx
				break
	if picked.is_empty():
		var fallback: Array = _bridge("searchProvincesForCustomNation", ["Sardinia"], [])
		for h in fallback:
			if h is Dictionary:
				var idx := int(h.get("provinceIndex", -1))
				if idx >= 0 and picked.size() < 4:
					picked.append(idx)
	if cap_idx < 0 and not picked.is_empty():
		cap_idx = int(picked[0])

	var cult_key := _find_culture_key(["sardinian", "tuscan", "italian", "greek"])
	var lang_key := _find_language_key(["sardinian", "italian", "latin"])
	var m_id := _find_mission_tree_id(["italian", "mediterranean", "western"])
	var ruler_roll: Dictionary = _bridge("rollCustomCharacterGenes", [cult_key, 1453], {})
	var heir_roll: Dictionary = _bridge("rollCustomCharacterGenes", [cult_key, 1454], {})

	var d := _make_default_design()
	d["tag"] = "ARB"
	d["name"] = "Arborea"
	d["adjective"] = "Arborean"
	d["mapColor"] = {"r": 36, "g": 128, "b": 132}
	d["flag"] = {
		"shape": "shield",
		"pattern": "border",
		"charge": "lion",
		"primaryColor": {"r": 239, "g": 232, "b": 214},
		"secondaryColor": {"r": 32, "g": 108, "b": 62},
		"chargeColor": {"r": 156, "g": 30, "b": 36},
	}
	d["religion"] = "catholic"
	d["cultureKey"] = cult_key
	d["courtLanguageKey"] = lang_key
	d["government"] = "monarchy"
	d["rank"] = "kingdom"
	d["adminTech"] = 5
	d["dipTech"] = 4
	d["milTech"] = 4
	d["missionTreeID"] = m_id
	d["provinceIndices"] = picked
	d["capitalProvinceIndex"] = cap_idx
	d["budgetPreset"] = "standard"
	d["ruler"] = {
		"name": "Ugone",
		"dynasty": "de Bas-Serra",
		"isFemale": false,
		"age": 34,
		"diplomacy": 7,
		"martial": 6,
		"stewardship": 8,
		"intrigue": 5,
		"learning": 6,
		"traitKeys": _pick_existing_traits(["just", "pious"]),
		"maternalGenes": ruler_roll.get("maternalGenes", []),
		"paternalGenes": ruler_roll.get("paternalGenes", []),
		"geneSeed": 1453,
	}
	d["heir"] = {
		"name": "Mariano",
		"dynasty": "de Bas-Serra",
		"isFemale": false,
		"age": 12,
		"diplomacy": 6,
		"martial": 5,
		"stewardship": 5,
		"intrigue": 7,
		"learning": 5,
		"traitKeys": _pick_existing_traits(["strategist"]),
		"maternalGenes": heir_roll.get("maternalGenes", []),
		"paternalGenes": heir_roll.get("paternalGenes", []),
		"geneSeed": 1454,
	}
	open_designer(d, false)


func show_hover_tooltip_for_province_name(pname: String, screen_pos: Vector2) -> void:
	var hits: Array = _bridge("searchProvincesForCustomNation", [pname], [])
	if hits.is_empty():
		return
	var idx := int(hits[0].get("provinceIndex", -1))
	if idx < 0:
		return
	var info := _get_prov_info(idx)
	if bool(info.get("valid", false)):
		_hover_prov = info
		_hover_screen_pos = screen_pos
		_update_hover_tooltip()


func start_current_design() -> Dictionary:
	var json_str := JSON.stringify(_design)
	return _bridge("startNewGameWithCustomNation", [json_str, "historical", true, false], {"ok": false})


# MARK: - Map interaction hooks called by Main.gd

func handle_map_click(map_x: int, map_y: int, is_right_click: bool) -> bool:
	if not visible:
		return false
	var info: Dictionary = _bridge("getCustomNationProvinceAt", [map_x, map_y], {"valid": false})
	if not bool(info.get("valid", false)):
		return true
	var p_idx := int(info.get("provinceIndex", -1))
	if p_idx < 0:
		return true
	_prov_cache[p_idx] = info
	var provs: Array = _design.get("provinceIndices", []).duplicate()
	_undo_stack.append({"provs": provs.duplicate(), "cap": int(_design.get("capitalProvinceIndex", -1))})
	if _undo_stack.size() > 30:
		_undo_stack.pop_front()

	if is_right_click:
		if not provs.has(p_idx):
			provs.append(p_idx)
		_design["provinceIndices"] = provs
		_design["capitalProvinceIndex"] = p_idx
	else:
		if provs.has(p_idx):
			provs.erase(p_idx)
			if int(_design.get("capitalProvinceIndex", -1)) == p_idx:
				_design["capitalProvinceIndex"] = int(provs[0]) if not provs.is_empty() else -1
		else:
			provs.append(p_idx)
			if int(_design.get("capitalProvinceIndex", -1)) < 0:
				_design["capitalProvinceIndex"] = p_idx
		_design["provinceIndices"] = provs

	_reevaluate_and_refresh_all()
	return true


func handle_map_hover(map_x: int, map_y: int, screen_pos: Vector2) -> void:
	if not visible:
		_hover_tip.visible = false
		return
	# Don't show map tooltip while cursor is over sidebar, preview stand, or budget ribbon
	if _sidebar.get_global_rect().has_point(screen_pos) \
		or _preview_stand.get_global_rect().has_point(screen_pos) \
		or _budget_ribbon.get_global_rect().has_point(screen_pos):
		_hover_tip.visible = false
		return
	var info: Dictionary = _bridge("getCustomNationProvinceAt", [map_x, map_y], {"valid": false})
	if not bool(info.get("valid", false)):
		_hover_tip.visible = false
		return
	_hover_prov = info
	_hover_screen_pos = screen_pos
	_update_hover_tooltip()


func _process(_delta: float) -> void:
	if visible and _map_overlay != null:
		_map_overlay.queue_redraw()


# MARK: - Layout Construction

func _build_map_overlay() -> void:
	_map_overlay = Control.new()
	_map_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_overlay.draw.connect(_draw_map_overlay)
	add_child(_map_overlay)


func _draw_map_overlay() -> void:
	if not visible or main_view == null or not main_view.has_method("map_pixel_to_screen"):
		return
	var provs: Array = _design.get("provinceIndices", [])
	if provs.is_empty():
		return
	var cap_idx := int(_design.get("capitalProvinceIndex", -1))
	var mc := _rgb_to_color(_design.get("mapColor", {}), Color(0.22, 0.55, 0.56))
	var gold := Color(0.95, 0.78, 0.34, 0.96)
	var fill := Color(mc.r, mc.g, mc.b, 0.42)
	var border := Color(gold.r, gold.g, gold.b, 0.90)

	for raw_p in provs:
		var p_idx := int(raw_p)
		var info := _get_prov_info(p_idx)
		if not bool(info.get("valid", false)):
			continue
		var lx := float(info.get("labelX", 0.0))
		var ly := float(info.get("labelY", 0.0))
		var sp: Vector2 = main_view.call("map_pixel_to_screen", Vector2(lx, ly))
		if sp.x < 505.0 or sp.x > size.x - 10.0 or sp.y < 70.0 or sp.y > size.y - 82.0:
			continue
		var rad := 16.0 if p_idx == cap_idx else 11.0
		_map_overlay.draw_circle(sp, rad, fill)
		_map_overlay.draw_arc(sp, rad, 0.0, TAU, 24, border, 2.2, true)
		if p_idx == cap_idx:
			_draw_star(_map_overlay, sp, 10.0, 4.5, gold)


func _draw_star(canvas: Control, center: Vector2, r_out: float, r_in: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(10):
		var a := -PI * 0.5 + float(i) * PI / 5.0
		var r := r_out if (i % 2 == 0) else r_in
		pts.append(center + Vector2(cos(a) * r, sin(a) * r))
	canvas.draw_colored_polygon(pts, col)


func _build_sidebar() -> void:
	_sidebar = PanelContainer.new()
	_sidebar.anchor_left = 0.0
	_sidebar.anchor_right = 0.0
	_sidebar.anchor_top = 0.0
	_sidebar.anchor_bottom = 1.0
	_sidebar.offset_left = 12.0
	_sidebar.offset_right = 512.0
	_sidebar.offset_top = 84.0
	_sidebar.offset_bottom = -12.0
	_sidebar.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_sidebar)

	var root_col := VBoxContainer.new()
	root_col.add_theme_constant_override("separation", 6)
	_sidebar.add_child(root_col)

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	root_col.add_child(hdr)

	_hdr_flag = TextureRect.new()
	_hdr_flag.custom_minimum_size = Vector2(38.0, 30.0)
	_hdr_flag.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hdr_flag.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hdr.add_child(_hdr_flag)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 1)
	hdr.add_child(title_col)

	_hdr_title = Label.new()
	_hdr_title.text = "KINGDOM OF ARBOREA"
	_hdr_title.add_theme_font_override("font", GezTheme.caps_font())
	_hdr_title.add_theme_font_size_override("font_size", 17)
	_hdr_title.add_theme_color_override("font_color", GezTheme.ACCENT)
	title_col.add_child(_hdr_title)

	var sub := Label.new()
	sub.text = "Custom nation · click the map any time to add land"
	sub.add_theme_font_size_override("font_size", 11)
	sub.add_theme_color_override("font_color", GezTheme.INK_SOFT)
	title_col.add_child(sub)

	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(28.0, 28.0)
	close_btn.pressed.connect(close_designer)
	hdr.add_child(close_btn)

	# 5 Tabs
	var tabs_row := HBoxContainer.new()
	tabs_row.add_theme_constant_override("separation", 4)
	root_col.add_child(tabs_row)
	for spec in [
		["flag", "⚑\nFlag"],
		["identity", "❖\nIdentity"],
		["ruler", "♛\nRuler"],
		["land", "◆\nLand"],
		["budget", "⚖\nBudget"],
	]:
		var key: String = spec[0]
		var btn := Button.new()
		btn.text = spec[1]
		btn.toggle_mode = true
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 40.0)
		btn.add_theme_font_size_override("font_size", 12)
		btn.pressed.connect(func() -> void: select_tab(key))
		tabs_row.add_child(btn)
		_tab_buttons[key] = btn

	# Scrollable tab body
	var body_scroll := ScrollContainer.new()
	body_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_col.add_child(body_scroll)

	var body_wrap := VBoxContainer.new()
	body_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_scroll.add_child(body_wrap)

	_tab_pages["flag"] = _build_flag_tab()
	_tab_pages["identity"] = _build_identity_tab()
	_tab_pages["ruler"] = _build_ruler_tab()
	_tab_pages["land"] = _build_land_tab()
	_tab_pages["budget"] = _build_budget_tab()
	for p in _tab_pages.values():
		body_wrap.add_child(p)

	# Status toast line (brief feedback on Save / Share / errors)
	_status_toast = Label.new()
	_status_toast.text = ""
	_status_toast.add_theme_font_size_override("font_size", 11)
	_status_toast.add_theme_color_override("font_color", Color(0.88, 0.78, 0.45))
	_status_toast.visible = false
	root_col.add_child(_status_toast)

	# Footer
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	root_col.add_child(foot)

	var save_btn := Button.new()
	save_btn.text = "Save"
	save_btn.custom_minimum_size = Vector2(58.0, 32.0)
	save_btn.pressed.connect(_on_save_design)
	foot.add_child(save_btn)

	_load_menu_btn = MenuButton.new()
	_load_menu_btn.text = "Load ▾"
	_load_menu_btn.custom_minimum_size = Vector2(68.0, 32.0)
	_load_menu_btn.get_popup().id_pressed.connect(_on_load_menu_selected)
	foot.add_child(_load_menu_btn)

	var share_btn := Button.new()
	share_btn.text = "Share…"
	share_btn.custom_minimum_size = Vector2(68.0, 32.0)
	share_btn.pressed.connect(_on_share_design)
	foot.add_child(share_btn)

	_start_btn = Button.new()
	_start_btn.text = "Start Game"
	_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_btn.custom_minimum_size = Vector2(0.0, 32.0)
	_start_btn.add_theme_font_size_override("font_size", 14)
	_style_gold_button(_start_btn)
	_start_btn.pressed.connect(_on_start_pressed)
	foot.add_child(_start_btn)


func _build_flag_tab() -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)

	var sh_hdr := _section_row(col, "SHAPE", "Heater Shield")
	_flag_shape_lbl = sh_hdr
	_flag_shape_grid = HBoxContainer.new()
	_flag_shape_grid.add_theme_constant_override("separation", 4)
	col.add_child(_flag_shape_grid)

	var pat_hdr := _section_row(col, "PATTERN · 12", "Bordered")
	_flag_pattern_lbl = pat_hdr
	_flag_pattern_grid = GridContainer.new()
	_flag_pattern_grid.columns = 6
	_flag_pattern_grid.add_theme_constant_override("h_separation", 4)
	_flag_pattern_grid.add_theme_constant_override("v_separation", 4)
	col.add_child(_flag_pattern_grid)

	var ch_hdr := _section_row(col, "EMBLEM · 18", "Lion")
	_flag_charge_lbl = ch_hdr
	_flag_charge_grid = GridContainer.new()
	_flag_charge_grid.columns = 9
	_flag_charge_grid.add_theme_constant_override("h_separation", 3)
	_flag_charge_grid.add_theme_constant_override("v_separation", 3)
	col.add_child(_flag_charge_grid)

	_section_row(col, "COLOURS", "16 heraldic tinctures")
	for pair in [["primaryColor", "Field"], ["secondaryColor", "Pattern"], ["chargeColor", "Emblem"]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 3)
		var lbl := Label.new()
		lbl.text = pair[1]
		lbl.custom_minimum_size = Vector2(56.0, 0.0)
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", GezTheme.INK_SOFT)
		row.add_child(lbl)
		var sw_row := HBoxContainer.new()
		sw_row.add_theme_constant_override("separation", 2)
		row.add_child(sw_row)
		_flag_color_rows[pair[0]] = sw_row
		col.add_child(row)

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 6)
	var rand_btn := Button.new()
	rand_btn.text = "⟳ Random flag"
	rand_btn.pressed.connect(_on_random_flag)
	act_row.add_child(rand_btn)

	var swap_btn := Button.new()
	swap_btn.text = "Swap colours"
	swap_btn.pressed.connect(_on_swap_flag_colors)
	act_row.add_child(swap_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act_row.add_child(spacer)

	var free_lbl := Label.new()
	free_lbl.text = "Flags cost no points"
	free_lbl.add_theme_font_size_override("font_size", 11)
	free_lbl.add_theme_color_override("font_color", GezTheme.INK_SOFT)
	act_row.add_child(free_lbl)
	col.add_child(act_row)

	return col


func _build_identity_tab() -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)

	# Name / Adjective / Tag
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 6)
	col.add_child(top_row)

	var name_col := _labeled_col(top_row, "Name", 1.0)
	_id_name_edit = LineEdit.new()
	_id_name_edit.text_changed.connect(func(t: String) -> void:
		if _syncing_ui: return
		_design["name"] = t
		_reevaluate_and_refresh_all()
	)
	name_col.add_child(_id_name_edit)

	var adj_col := _labeled_col(top_row, "Adjective", 0.9)
	_id_adj_edit = LineEdit.new()
	_id_adj_edit.text_changed.connect(func(t: String) -> void:
		if _syncing_ui: return
		_design["adjective"] = t
		_reevaluate_and_refresh_all()
	)
	adj_col.add_child(_id_adj_edit)

	var tag_col := _labeled_col(top_row, "Tag", 0.0)
	tag_col.custom_minimum_size = Vector2(68.0, 0.0)
	_id_tag_edit = LineEdit.new()
	_id_tag_edit.max_length = 3
	_id_tag_edit.text_changed.connect(func(t: String) -> void:
		if _syncing_ui: return
		_design["tag"] = t.to_upper()
		_reevaluate_and_refresh_all()
	)
	tag_col.add_child(_id_tag_edit)

	# Map colour
	var mc_lbl := Label.new()
	mc_lbl.text = "Map colour"
	mc_lbl.add_theme_font_size_override("font_size", 11)
	mc_lbl.add_theme_color_override("font_color", GezTheme.INK_SOFT)
	col.add_child(mc_lbl)
	_id_color_row = HBoxContainer.new()
	_id_color_row.add_theme_constant_override("separation", 3)
	col.add_child(_id_color_row)

	# Religion / Court language
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 6)
	col.add_child(r1)
	var rel_col := _labeled_col(r1, "Religion", 1.0)
	_id_religion_opt = OptionButton.new()
	_id_religion_opt.item_selected.connect(_on_religion_selected)
	rel_col.add_child(_id_religion_opt)

	var lang_col := _labeled_col(r1, "Court language", 1.0)
	_id_lang_opt = OptionButton.new()
	_id_lang_opt.item_selected.connect(_on_language_selected)
	lang_col.add_child(_id_lang_opt)

	# Culture / Culture group
	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 6)
	col.add_child(r2)
	var cult_col := _labeled_col(r2, "Culture", 1.0)
	_id_culture_opt = OptionButton.new()
	_id_culture_opt.item_selected.connect(_on_culture_selected)
	cult_col.add_child(_id_culture_opt)

	var grp_col := _labeled_col(r2, "Culture group", 1.0)
	_id_group_opt = OptionButton.new()
	_id_group_opt.item_selected.connect(_on_group_selected)
	grp_col.add_child(_id_group_opt)

	# Government (5 buttons)
	_section_row(col, "Government", "")
	var gov_row := HBoxContainer.new()
	gov_row.add_theme_constant_override("separation", 4)
	col.add_child(gov_row)
	for spec in [
		["monarchy", "Monarchy"],
		["republic", "Republic"],
		["theocracy", "Theocracy"],
		["steppeHorde", "Steppe horde"],
		["tribal", "Tribal"],
	]:
		var gk: String = spec[0]
		var gb := Button.new()
		gb.text = spec[1]
		gb.toggle_mode = true
		gb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gb.add_theme_font_size_override("font_size", 11)
		gb.pressed.connect(func() -> void:
			_design["government"] = gk
			if gk == "republic" or gk == "theocracy":
				_editing_heir = false
			_reevaluate_and_refresh_all()
		)
		gov_row.add_child(gb)
		_id_gov_btns[gk] = gb

	# Rank (3 buttons)
	_section_row(col, "Rank", "")
	var rank_row := HBoxContainer.new()
	rank_row.add_theme_constant_override("separation", 6)
	col.add_child(rank_row)
	for spec in [["duchy", "Duchy · 0 pts"], ["kingdom", "Kingdom · 25 pts"], ["empire", "Empire · 60 pts"]]:
		var rk: String = spec[0]
		var rb := Button.new()
		rb.text = spec[1]
		rb.toggle_mode = true
		rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rb.add_theme_font_size_override("font_size", 12)
		rb.pressed.connect(func() -> void:
			_design["rank"] = rk
			_reevaluate_and_refresh_all()
		)
		rank_row.add_child(rb)
		_id_rank_btns[rk] = rb

	# Starting technology
	_section_row(col, "Starting technology", "base from capital · 20 pts / level")
	var tech_row := HBoxContainer.new()
	tech_row.add_theme_constant_override("separation", 6)
	col.add_child(tech_row)
	for spec in [["adminTech", "ADMIN"], ["dipTech", "DIPLOMATIC"], ["milTech", "MILITARY"]]:
		var tk: String = spec[0]
		var card := PanelContainer.new()
		card.theme_type_variation = "Card"
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 3)
		card.add_child(cv)
		var tl := Label.new()
		tl.text = spec[1]
		tl.add_theme_font_size_override("font_size", 10)
		tl.add_theme_color_override("font_color", GezTheme.INK_SOFT)
		cv.add_child(tl)
		var sr := HBoxContainer.new()
		sr.add_theme_constant_override("separation", 4)
		var mb := Button.new()
		mb.text = "−"
		mb.custom_minimum_size = Vector2(24.0, 24.0)
		mb.pressed.connect(func() -> void: _step_tech(tk, -1))
		sr.add_child(mb)
		var vl := Label.new()
		vl.text = "3 (+0)"
		vl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vl.add_theme_font_size_override("font_size", 12)
		sr.add_child(vl)
		var pb := Button.new()
		pb.text = "+"
		pb.custom_minimum_size = Vector2(24.0, 24.0)
		pb.pressed.connect(func() -> void: _step_tech(tk, 1))
		sr.add_child(pb)
		cv.add_child(sr)
		tech_row.add_child(card)
		_id_tech_lbls[tk] = vl

	# Mission tree style
	_section_row(col, "Mission tree style", "")
	var m_row := HBoxContainer.new()
	m_row.add_theme_constant_override("separation", 6)
	_id_mission_opt = OptionButton.new()
	_id_mission_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_id_mission_opt.item_selected.connect(_on_mission_selected)
	m_row.add_child(_id_mission_opt)
	var prev_btn := Button.new()
	prev_btn.text = "Preview…"
	prev_btn.pressed.connect(func() -> void:
		_show_toast("Mission tree: %s" % _id_mission_opt.get_item_text(_id_mission_opt.selected))
	)
	m_row.add_child(prev_btn)
	col.add_child(m_row)

	return col


func _build_ruler_tab() -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)

	# Ruler / Heir toggle + Roll again
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	col.add_child(top)
	_ruler_toggle_btn = Button.new()
	_ruler_toggle_btn.text = "Ruler"
	_ruler_toggle_btn.toggle_mode = true
	_ruler_toggle_btn.custom_minimum_size = Vector2(74.0, 28.0)
	_ruler_toggle_btn.pressed.connect(func() -> void:
		_editing_heir = false
		_refresh_ruler_tab()
	)
	top.add_child(_ruler_toggle_btn)

	_heir_toggle_btn = Button.new()
	_heir_toggle_btn.text = "Heir"
	_heir_toggle_btn.toggle_mode = true
	_heir_toggle_btn.custom_minimum_size = Vector2(74.0, 28.0)
	_heir_toggle_btn.pressed.connect(func() -> void:
		_editing_heir = true
		_refresh_ruler_tab()
	)
	top.add_child(_heir_toggle_btn)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)

	var roll_btn := Button.new()
	roll_btn.text = "⟳ Roll again"
	roll_btn.pressed.connect(_on_roll_character_genes)
	top.add_child(roll_btn)

	# Name & Dynasty
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 6)
	col.add_child(r1)
	var nc := _labeled_col(r1, "Name", 1.0)
	_char_name_edit = LineEdit.new()
	_char_name_edit.text_changed.connect(func(t: String) -> void:
		if _syncing_ui: return
		_active_char()["name"] = t
		_reevaluate_and_refresh_all()
	)
	nc.add_child(_char_name_edit)

	var dc := _labeled_col(r1, "Dynasty", 1.0)
	_char_dynasty_edit = LineEdit.new()
	_char_dynasty_edit.text_changed.connect(func(t: String) -> void:
		if _syncing_ui: return
		_active_char()["dynasty"] = t
		_reevaluate_and_refresh_all()
	)
	dc.add_child(_char_dynasty_edit)

	# Sex & Age
	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 6)
	col.add_child(r2)
	var sl := Label.new()
	sl.text = "Sex"
	sl.add_theme_font_size_override("font_size", 11)
	sl.add_theme_color_override("font_color", GezTheme.INK_SOFT)
	r2.add_child(sl)
	_char_male_btn = Button.new()
	_char_male_btn.text = "Male"
	_char_male_btn.toggle_mode = true
	_char_male_btn.pressed.connect(func() -> void:
		_active_char()["isFemale"] = false
		_reevaluate_and_refresh_all()
	)
	r2.add_child(_char_male_btn)
	_char_female_btn = Button.new()
	_char_female_btn.text = "Female"
	_char_female_btn.toggle_mode = true
	_char_female_btn.pressed.connect(func() -> void:
		_active_char()["isFemale"] = true
		_reevaluate_and_refresh_all()
	)
	r2.add_child(_char_female_btn)

	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r2.add_child(sp2)

	var al := Label.new()
	al.text = "Age"
	al.add_theme_font_size_override("font_size", 11)
	al.add_theme_color_override("font_color", GezTheme.INK_SOFT)
	r2.add_child(al)
	_char_age_spin = SpinBox.new()
	_char_age_spin.min_value = 0
	_char_age_spin.max_value = 70
	_char_age_spin.value_changed.connect(func(v: float) -> void:
		if _syncing_ui: return
		_active_char()["age"] = int(v)
		_refresh_preview_stand()
	)
	r2.add_child(_char_age_spin)

	# Skills
	_char_skill_pts_lbl = _section_row(col, "SKILLS", "+4 pts per point above 5")
	var sk_row := HBoxContainer.new()
	sk_row.add_theme_constant_override("separation", 4)
	col.add_child(sk_row)
	for spec in [
		["diplomacy", "Dip"],
		["martial", "Mar"],
		["stewardship", "Ste"],
		["intrigue", "Int"],
		["learning", "Lea"],
	]:
		var sk: String = spec[0]
		var box := VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_constant_override("separation", 2)
		var sr := HBoxContainer.new()
		sr.add_theme_constant_override("separation", 2)
		var mb := Button.new()
		mb.text = "−"
		mb.custom_minimum_size = Vector2(22.0, 22.0)
		mb.pressed.connect(func() -> void: _step_skill(sk, -1))
		sr.add_child(mb)
		var vl := Label.new()
		vl.text = "5"
		vl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vl.add_theme_font_size_override("font_size", 13)
		sr.add_child(vl)
		var pb := Button.new()
		pb.text = "+"
		pb.custom_minimum_size = Vector2(22.0, 22.0)
		pb.pressed.connect(func() -> void: _step_skill(sk, 1))
		sr.add_child(pb)
		box.add_child(sr)
		var cap := Label.new()
		cap.text = spec[1]
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cap.add_theme_font_size_override("font_size", 10)
		cap.add_theme_color_override("font_color", GezTheme.INK_SOFT)
		box.add_child(cap)
		sk_row.add_child(box)
		_char_skill_lbls[sk] = vl

	# Traits (up to 3)
	_char_traits_pts_lbl = _section_row(col, "TRAITS · UP TO 3", "0 pts")
	_char_traits_row = HBoxContainer.new()
	_char_traits_row.add_theme_constant_override("separation", 5)
	col.add_child(_char_traits_row)

	# Looks (Face / Colouring & Hair / Body)
	var looks_hdr := HBoxContainer.new()
	looks_hdr.add_theme_constant_override("separation", 4)
	var ll := Label.new()
	ll.text = "LOOKS"
	ll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ll.add_theme_font_size_override("font_size", 11)
	ll.add_theme_color_override("font_color", GezTheme.ACCENT)
	looks_hdr.add_child(ll)
	for spec in [["face", "Face"], ["colouring", "Colouring & Hair"], ["body", "Body"]]:
		var gk: String = spec[0]
		var b := Button.new()
		b.text = spec[1]
		b.toggle_mode = true
		b.add_theme_font_size_override("font_size", 11)
		b.pressed.connect(func() -> void:
			_looks_group = gk
			_refresh_looks_sliders()
		)
		looks_hdr.add_child(b)
		_char_looks_btns[gk] = b
	col.add_child(looks_hdr)

	_char_sliders_box = VBoxContainer.new()
	_char_sliders_box.add_theme_constant_override("separation", 4)
	col.add_child(_char_sliders_box)

	_char_genes_caption = Label.new()
	_char_genes_caption.text = "From culture genes"
	_char_genes_caption.add_theme_font_size_override("font_size", 11)
	_char_genes_caption.add_theme_color_override("font_color", GezTheme.INK_SOFT)
	col.add_child(_char_genes_caption)

	# Heir summary line (hidden for Republic & Theocracy)
	_heir_summary_card = PanelContainer.new()
	_heir_summary_card.theme_type_variation = "Card"
	_heir_summary_lbl = Label.new()
	_heir_summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_heir_summary_lbl.add_theme_font_size_override("font_size", 11)
	_heir_summary_lbl.add_theme_color_override("font_color", GezTheme.INK_SOFT)
	_heir_summary_card.add_child(_heir_summary_lbl)
	col.add_child(_heir_summary_card)

	return col


func _build_land_tab() -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)

	var howto := Label.new()
	howto.text = "Click provinces on the map to add or remove them. Right-click marks the capital. Each costs 2 + its development. The land leaves its owner when the game starts."
	howto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	howto.add_theme_font_size_override("font_size", 11)
	howto.add_theme_color_override("font_color", GezTheme.INK_SOFT)
	col.add_child(howto)

	var hdr := HBoxContainer.new()
	_land_count_lbl = Label.new()
	_land_count_lbl.text = "0 / 25 provinces"
	_land_count_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_land_count_lbl.add_theme_font_size_override("font_size", 14)
	hdr.add_child(_land_count_lbl)
	_land_pts_lbl = Label.new()
	_land_pts_lbl.text = "0 pts"
	_land_pts_lbl.add_theme_font_size_override("font_size", 13)
	_land_pts_lbl.add_theme_color_override("font_color", GezTheme.ACCENT)
	hdr.add_child(_land_pts_lbl)
	col.add_child(hdr)

	_land_bar = ProgressBar.new()
	_land_bar.max_value = 25
	_land_bar.show_percentage = false
	_land_bar.custom_minimum_size = Vector2(0.0, 8.0)
	col.add_child(_land_bar)

	var list_scroll := ScrollContainer.new()
	list_scroll.custom_minimum_size = Vector2(0.0, 175.0)
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_land_list_box = VBoxContainer.new()
	_land_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_land_list_box.add_theme_constant_override("separation", 3)
	list_scroll.add_child(_land_list_box)
	col.add_child(list_scroll)

	_section_row(col, "TAKEN FROM", "")
	_land_taken_box = VBoxContainer.new()
	_land_taken_box.add_theme_constant_override("separation", 2)
	col.add_child(_land_taken_box)

	_section_row(col, "MAP SHOWS", "")
	var mm_row := HBoxContainer.new()
	mm_row.add_theme_constant_override("separation", 4)
	for spec in [["political", "Political"], ["development", "Development"], ["culture", "Culture"], ["religion", "Religion"]]:
		var mk: String = spec[0]
		var mb := Button.new()
		mb.text = spec[1]
		mb.toggle_mode = true
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb.add_theme_font_size_override("font_size", 11)
		mb.pressed.connect(func() -> void: _set_map_mode(mk))
		mm_row.add_child(mb)
		_land_map_btns[mk] = mb
	col.add_child(mm_row)

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 6)
	var undo_btn := Button.new()
	undo_btn.text = "Undo"
	undo_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	undo_btn.pressed.connect(_on_undo_land)
	act_row.add_child(undo_btn)

	var clear_btn := Button.new()
	clear_btn.text = "Clear all"
	clear_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear_btn.pressed.connect(_on_clear_land)
	act_row.add_child(clear_btn)

	var find_btn := Button.new()
	find_btn.text = "Find province…"
	find_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	find_btn.pressed.connect(_open_find_popup)
	act_row.add_child(find_btn)
	col.add_child(act_row)

	return col


func _build_budget_tab() -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)

	var hdr := HBoxContainer.new()
	var pl := Label.new()
	pl.text = "POINTS"
	pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pl.add_theme_font_size_override("font_size", 12)
	pl.add_theme_color_override("font_color", GezTheme.ACCENT)
	hdr.add_child(pl)
	_budget_total_lbl = Label.new()
	_budget_total_lbl.text = "0 / 200"
	_budget_total_lbl.add_theme_font_size_override("font_size", 16)
	hdr.add_child(_budget_total_lbl)
	col.add_child(hdr)

	_budget_bar = Control.new()
	_budget_bar.custom_minimum_size = Vector2(0.0, 10.0)
	_budget_bar.draw.connect(func() -> void: _draw_segmented_bar(_budget_bar))
	col.add_child(_budget_bar)

	_budget_rows_box = VBoxContainer.new()
	_budget_rows_box.add_theme_constant_override("separation", 3)
	col.add_child(_budget_rows_box)

	var ach_row := HBoxContainer.new()
	ach_row.add_theme_constant_override("separation", 8)
	_budget_ach_badge = _make_ach_badge()
	ach_row.add_child(_budget_ach_badge)
	var ach_note := Label.new()
	ach_note.text = "only at 200 points or less"
	ach_note.add_theme_font_size_override("font_size", 11)
	ach_note.add_theme_color_override("font_color", GezTheme.INK_SOFT)
	ach_row.add_child(ach_note)
	col.add_child(ach_row)

	_section_row(col, "Point limit", "")
	var p_row := HBoxContainer.new()
	p_row.add_theme_constant_override("separation", 4)
	for spec in [
		["standard", "200\nStandard"],
		["generous", "400\nGenerous"],
		["grand", "600\nGrand"],
		["imperial", "800\nImperial"],
		["infinite", "∞\nSandbox"],
	]:
		var pk: String = spec[0]
		var pb := Button.new()
		pb.text = spec[1]
		pb.toggle_mode = true
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.custom_minimum_size = Vector2(0.0, 38.0)
		pb.add_theme_font_size_override("font_size", 11)
		pb.pressed.connect(func() -> void: _set_budget_preset(pk))
		p_row.add_child(pb)
		_budget_preset_btns[pk] = pb
	col.add_child(p_row)

	var sb_note := Label.new()
	sb_note.text = "Sandbox removes the point and 25-province limits."
	sb_note.add_theme_font_size_override("font_size", 11)
	sb_note.add_theme_color_override("font_color", GezTheme.INK_SOFT)
	col.add_child(sb_note)

	_section_row(col, "SAVED DESIGNS", "kept in your own files")
	var saved_scroll := ScrollContainer.new()
	saved_scroll.custom_minimum_size = Vector2(0.0, 110.0)
	saved_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_budget_saved_box = VBoxContainer.new()
	_budget_saved_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_budget_saved_box.add_theme_constant_override("separation", 3)
	saved_scroll.add_child(_budget_saved_box)
	col.add_child(saved_scroll)

	var s_acts := HBoxContainer.new()
	s_acts.add_theme_constant_override("separation", 5)
	for spec in [
		["Load", _on_load_selected_saved],
		["Delete", _on_delete_selected_saved],
		["Share .geznation", _on_share_design],
		["Import…", _on_import_design],
	]:
		var b := Button.new()
		b.text = spec[0]
		b.add_theme_font_size_override("font_size", 11)
		b.pressed.connect(spec[1])
		s_acts.add_child(b)
	col.add_child(s_acts)

	return col


func _build_preview_stand() -> void:
	_preview_stand = PanelContainer.new()
	_preview_stand.anchor_left = 1.0
	_preview_stand.anchor_right = 1.0
	_preview_stand.anchor_top = 0.0
	_preview_stand.anchor_bottom = 0.0
	_preview_stand.offset_left = -252.0
	_preview_stand.offset_right = -12.0
	_preview_stand.offset_top = 84.0
	_preview_stand.offset_bottom = 468.0
	_preview_stand.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_preview_stand)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	_preview_stand.add_child(col)

	var hdr := Label.new()
	hdr.text = "PREVIEW"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_override("font", GezTheme.caps_font())
	hdr.add_theme_font_size_override("font_size", 13)
	hdr.add_theme_color_override("font_color", GezTheme.ACCENT)
	col.add_child(hdr)

	_preview_flag_wrap = VBoxContainer.new()
	_preview_flag_wrap.add_theme_constant_override("separation", 3)
	_preview_flag_rect = TextureRect.new()
	_preview_flag_rect.custom_minimum_size = Vector2(168.0, 126.0)
	_preview_flag_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_preview_flag_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_flag_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview_flag_wrap.add_child(_preview_flag_rect)
	var flbl := Label.new()
	flbl.text = "As shown on the map, shields & diplomacy"
	flbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	flbl.add_theme_font_size_override("font_size", 10)
	flbl.add_theme_color_override("font_color", GezTheme.INK_SOFT)
	_preview_flag_wrap.add_child(flbl)
	col.add_child(_preview_flag_wrap)

	_preview_portraits_row = HBoxContainer.new()
	_preview_portraits_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_preview_portraits_row.add_theme_constant_override("separation", 6)
	col.add_child(_preview_portraits_row)

	var r_col := VBoxContainer.new()
	r_col.add_theme_constant_override("separation", 2)
	_preview_ruler_rect = TextureRect.new()
	_preview_ruler_rect.custom_minimum_size = Vector2(106.0, 180.0)
	_preview_ruler_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_ruler_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r_col.add_child(_preview_ruler_rect)
	_preview_ruler_lbl = Label.new()
	_preview_ruler_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preview_ruler_lbl.add_theme_font_size_override("font_size", 11)
	r_col.add_child(_preview_ruler_lbl)
	_preview_portraits_row.add_child(r_col)

	var h_col := VBoxContainer.new()
	h_col.add_theme_constant_override("separation", 2)
	_preview_heir_rect = TextureRect.new()
	_preview_heir_rect.custom_minimum_size = Vector2(84.0, 148.0)
	_preview_heir_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_heir_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h_col.add_child(_preview_heir_rect)
	_preview_heir_lbl = Label.new()
	_preview_heir_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preview_heir_lbl.add_theme_font_size_override("font_size", 10)
	_preview_heir_lbl.add_theme_color_override("font_color", GezTheme.INK_SOFT)
	h_col.add_child(_preview_heir_lbl)
	_preview_portraits_row.add_child(h_col)

	_preview_caption_lbl = Label.new()
	_preview_caption_lbl.text = "Live 3D · full-body portrait"
	_preview_caption_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preview_caption_lbl.add_theme_font_size_override("font_size", 10)
	_preview_caption_lbl.add_theme_color_override("font_color", GezTheme.INK_SOFT)
	col.add_child(_preview_caption_lbl)


func _build_budget_ribbon() -> void:
	_budget_ribbon = PanelContainer.new()
	_budget_ribbon.anchor_left = 0.0
	_budget_ribbon.anchor_right = 1.0
	_budget_ribbon.anchor_top = 1.0
	_budget_ribbon.anchor_bottom = 1.0
	_budget_ribbon.offset_left = 524.0
	_budget_ribbon.offset_right = -62.0
	_budget_ribbon.offset_top = -78.0
	_budget_ribbon.offset_bottom = -12.0
	_budget_ribbon.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_budget_ribbon)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	_budget_ribbon.add_child(col)

	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 8)
	col.add_child(r1)

	_ribbon_total_lbl = Label.new()
	_ribbon_total_lbl.text = "BUDGET  0 / 200"
	_ribbon_total_lbl.add_theme_font_size_override("font_size", 14)
	r1.add_child(_ribbon_total_lbl)

	_ribbon_ach_badge = _make_ach_badge()
	r1.add_child(_ribbon_ach_badge)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r1.add_child(sp)

	var lim_lbl := Label.new()
	lim_lbl.text = "Limit"
	lim_lbl.add_theme_font_size_override("font_size", 11)
	lim_lbl.add_theme_color_override("font_color", GezTheme.INK_SOFT)
	r1.add_child(lim_lbl)
	for spec in [["standard", "200"], ["generous", "400"], ["grand", "600"], ["imperial", "800"], ["infinite", "∞"]]:
		var pk: String = spec[0]
		var b := Button.new()
		b.text = spec[1]
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(36.0, 22.0)
		b.add_theme_font_size_override("font_size", 11)
		b.pressed.connect(func() -> void: _set_budget_preset(pk))
		r1.add_child(b)
		_ribbon_preset_btns[pk] = b

	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 8)
	col.add_child(r2)

	_ribbon_bar = Control.new()
	_ribbon_bar.custom_minimum_size = Vector2(180.0, 8.0)
	_ribbon_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_ribbon_bar.draw.connect(func() -> void: _draw_segmented_bar(_ribbon_bar))
	r2.add_child(_ribbon_bar)

	_ribbon_chips_lbl = Label.new()
	_ribbon_chips_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ribbon_chips_lbl.add_theme_font_size_override("font_size", 11)
	_ribbon_chips_lbl.add_theme_color_override("font_color", GezTheme.INK_SOFT)
	r2.add_child(_ribbon_chips_lbl)

	_ribbon_prov_lbl = Label.new()
	_ribbon_prov_lbl.text = "0 / 25 prov."
	_ribbon_prov_lbl.add_theme_font_size_override("font_size", 11)
	_ribbon_prov_lbl.add_theme_color_override("font_color", GezTheme.INK_SOFT)
	r2.add_child(_ribbon_prov_lbl)


func _build_hover_tooltip() -> void:
	_hover_tip = PanelContainer.new()
	_hover_tip.theme_type_variation = "Card"
	_hover_tip.add_theme_stylebox_override("panel", GezTheme.tooltip_style())
	_hover_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_tip.visible = false
	_hover_tip_box = VBoxContainer.new()
	_hover_tip_box.add_theme_constant_override("separation", 2)
	_hover_tip.add_child(_hover_tip_box)
	add_child(_hover_tip)


func _build_find_popup() -> void:
	_find_popup = PanelContainer.new()
	_find_popup.custom_minimum_size = Vector2(320.0, 260.0)
	_find_popup.anchor_left = 0.0
	_find_popup.anchor_top = 0.5
	_find_popup.offset_left = 524.0
	_find_popup.offset_top = -130.0
	_find_popup.visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	_find_popup.add_child(v)
	var hr := HBoxContainer.new()
	var hl := Label.new()
	hl.text = "Find Province"
	hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hl.add_theme_color_override("font_color", GezTheme.ACCENT)
	hr.add_child(hl)
	var xb := Button.new()
	xb.text = "✕"
	xb.pressed.connect(func() -> void: _find_popup.visible = false)
	hr.add_child(xb)
	v.add_child(hr)
	_find_input = LineEdit.new()
	_find_input.placeholder_text = "Type province or state name…"
	_find_input.text_changed.connect(_refresh_find_results)
	v.add_child(_find_input)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_find_results = VBoxContainer.new()
	_find_results.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_find_results)
	v.add_child(sc)
	add_child(_find_popup)


# MARK: - Refresh Logic

func _reevaluate_and_refresh_all() -> void:
	var json_str := JSON.stringify(_design)
	_eval = _bridge("evaluateCustomNationDesign", [json_str], {})

	# Header
	var rank_s := str(_design.get("rank", "duchy")).capitalize()
	var n_s := str(_design.get("name", "New Realm")).strip_edges()
	if n_s.is_empty():
		n_s = "Unnamed Realm"
	_hdr_title.text = ("%s OF %s" % [rank_s, n_s]).to_upper()
	var flag_tex := CustomFlagRenderer.render_dict(_design.get("flag", {}))
	_hdr_flag.texture = flag_tex
	_preview_flag_rect.texture = flag_tex

	# Start / Confirm button enabled state
	var is_valid := bool(_eval.get("valid", false))
	_start_btn.disabled = not is_valid
	var errs: Array = _eval.get("errors", [])
	_start_btn.tooltip_text = "" if is_valid else ("\n".join(errs))

	_refresh_budget_ribbon()
	_refresh_preview_stand()
	_refresh_active_tab()
	_map_overlay.queue_redraw()


func _refresh_active_tab() -> void:
	match _active_tab:
		"flag": _refresh_flag_tab()
		"identity": _refresh_identity_tab()
		"ruler": _refresh_ruler_tab()
		"land": _refresh_land_tab()
		"budget": _refresh_budget_tab()


func _update_preview_stand_layout() -> void:
	var is_ruler := (_active_tab == "ruler")
	_preview_flag_wrap.visible = not is_ruler
	var gov := str(_design.get("government", "monarchy"))
	var has_heir := (gov != "republic" and gov != "theocracy")
	_preview_heir_rect.get_parent().visible = has_heir
	if is_ruler:
		_preview_stand.offset_bottom = 486.0
		_preview_ruler_rect.custom_minimum_size = Vector2(138.0, 260.0)
		_preview_heir_rect.custom_minimum_size = Vector2(76.0, 170.0)
		_preview_caption_lbl.text = "Live 3D · full-body portrait"
	else:
		_preview_stand.offset_bottom = 456.0
		_preview_ruler_rect.custom_minimum_size = Vector2(106.0, 180.0)
		_preview_heir_rect.custom_minimum_size = Vector2(84.0, 148.0)
		_preview_caption_lbl.text = ""


func _refresh_preview_stand() -> void:
	_update_preview_stand_layout()
	var r_dict: Dictionary = _design.get("ruler", {})
	var h_dict: Dictionary = _design.get("heir", {})
	var ck := str(_design.get("cultureKey", "greek"))
	var rk := str(_design.get("religion", "catholic"))
	var rnk := str(_design.get("rank", "duchy"))

	_preview_ruler_lbl.text = "%s, %d" % [str(r_dict.get("name", "Ruler")), int(r_dict.get("age", 30))]
	_preview_heir_lbl.text = "%s, %d" % [str(h_dict.get("name", "Heir")), int(h_dict.get("age", 12))]

	var r_payload: Dictionary = _bridge("buildCustomCharacterPortraitData", [JSON.stringify(r_dict), ck, rk, rnk, false], {})
	if not r_payload.is_empty():
		Portrait3D.request(self, r_payload, _preview_ruler_rect, true)

	var gov := str(_design.get("government", "monarchy"))
	if gov != "republic" and gov != "theocracy" and not h_dict.is_empty():
		var h_payload: Dictionary = _bridge("buildCustomCharacterPortraitData", [JSON.stringify(h_dict), ck, rk, rnk, true], {})
		if not h_payload.is_empty():
			Portrait3D.request(self, h_payload, _preview_heir_rect, true)


func _refresh_budget_ribbon() -> void:
	var total := int(_eval.get("totalPoints", 0))
	var lim := int(_eval.get("budgetLimit", 200))
	var over := (lim >= 0 and total > lim)
	var lim_str := "∞" if lim < 0 else str(lim)
	_ribbon_total_lbl.text = "BUDGET  %d / %s" % [total, lim_str]
	_ribbon_total_lbl.add_theme_color_override("font_color", Color(0.95, 0.35, 0.30) if over else GezTheme.ACCENT)
	_ribbon_ach_badge.visible = bool(_eval.get("isAchievementEligible", false))

	var cur_preset := str(_design.get("budgetPreset", "standard"))
	for pk in _ribbon_preset_btns.keys():
		var b: Button = _ribbon_preset_btns[pk]
		b.button_pressed = (pk == cur_preset)
		_style_tab_button(b, pk == cur_preset)

	_ribbon_chips_lbl.text = "Land %d · Rank %d · Ruler %d · Heir %d · Traits %d · Tech %d" % [
		int(_eval.get("provincesCost", 0)),
		int(_eval.get("rankCost", 0)),
		int(_eval.get("rulerSkillsCost", 0)),
		int(_eval.get("heirSkillsCost", 0)),
		int(_eval.get("traitsCost", 0)),
		int(_eval.get("techCost", 0)),
	]
	var pc := int(_eval.get("provinceCount", 0))
	var pl := int(_eval.get("provinceLimit", 25))
	_ribbon_prov_lbl.text = ("%d / %d prov." % [pc, pl]) if pl >= 0 else ("%d prov." % pc)
	_ribbon_bar.queue_redraw()


func _refresh_flag_tab() -> void:
	var flag: Dictionary = _design.get("flag", {})
	var cur_shape := str(flag.get("shape", "shield"))
	var cur_pat := str(flag.get("pattern", "verticalSplit"))
	var cur_ch := str(flag.get("charge", "star"))

	_clear(_flag_shape_grid)
	for s in _catalog.get("flagShapes", []):
		var sk := str(s.get("key", ""))
		var sn := str(s.get("name", sk))
		if sk == cur_shape:
			_flag_shape_lbl.text = sn
		var spec := flag.duplicate(true)
		spec["shape"] = sk
		var b := _make_flag_tile_btn(spec, sn, sk == cur_shape, Vector2(88.0, 62.0))
		b.pressed.connect(func() -> void:
			_design["flag"]["shape"] = sk
			_reevaluate_and_refresh_all()
		)
		_flag_shape_grid.add_child(b)

	_clear(_flag_pattern_grid)
	for p in _catalog.get("flagPatterns", []):
		var pk := str(p.get("key", ""))
		var pn := str(p.get("name", pk))
		if pk == cur_pat:
			_flag_pattern_lbl.text = pn
		var spec := flag.duplicate(true)
		spec["shape"] = "banner"
		spec["pattern"] = pk
		spec["charge"] = "none"
		var b := _make_flag_tile_btn(spec, "", pk == cur_pat, Vector2(72.0, 44.0))
		b.tooltip_text = pn
		b.pressed.connect(func() -> void:
			_design["flag"]["pattern"] = pk
			_reevaluate_and_refresh_all()
		)
		_flag_pattern_grid.add_child(b)

	_clear(_flag_charge_grid)
	for c in _catalog.get("flagCharges", []):
		var ck := str(c.get("key", ""))
		var cn := str(c.get("name", ck))
		if ck == cur_ch:
			_flag_charge_lbl.text = cn
		var spec := {
			"shape": "banner",
			"pattern": "solid",
			"charge": ck,
			"primaryColor": {"r": 32, "g": 27, "b": 22},
			"secondaryColor": {"r": 32, "g": 27, "b": 22},
			"chargeColor": {"r": 217, "g": 169, "b": 59},
		}
		var b := _make_flag_tile_btn(spec, "", ck == cur_ch, Vector2(46.0, 38.0), ck)
		b.tooltip_text = cn
		b.pressed.connect(func() -> void:
			_design["flag"]["charge"] = ck
			_reevaluate_and_refresh_all()
		)
		_flag_charge_grid.add_child(b)

	var palette: Array = _catalog.get("palette", [])
	for field_key in ["primaryColor", "secondaryColor", "chargeColor"]:
		var row: HBoxContainer = _flag_color_rows[field_key]
		_clear(row)
		var cur_rgb: Dictionary = flag.get(field_key, {})
		for sw in palette:
			var rgb: Dictionary = sw.get("rgb", {})
			var active := _rgb_equal(cur_rgb, rgb)
			var sb := _make_swatch_btn(rgb, str(sw.get("name", "")), active, Vector2(22.0, 20.0))
			var fk: String = field_key
			var rgb_copy := rgb.duplicate(true)
			sb.pressed.connect(func() -> void:
				_design["flag"][fk] = rgb_copy
				_reevaluate_and_refresh_all()
			)
			row.add_child(sb)


func _refresh_identity_tab() -> void:
	_syncing_ui = true
	if _id_name_edit.text != str(_design.get("name", "")):
		_id_name_edit.text = str(_design.get("name", ""))
	if _id_adj_edit.text != str(_design.get("adjective", "")):
		_id_adj_edit.text = str(_design.get("adjective", ""))
	if _id_tag_edit.text != str(_design.get("tag", "")):
		_id_tag_edit.text = str(_design.get("tag", ""))

	# Map colour swatches
	_clear(_id_color_row)
	var cur_mc: Dictionary = _design.get("mapColor", {})
	for sw in _catalog.get("palette", []):
		var rgb: Dictionary = sw.get("rgb", {})
		var sb := _make_swatch_btn(rgb, str(sw.get("name", "")), _rgb_equal(cur_mc, rgb), Vector2(24.0, 22.0))
		var rgb_copy := rgb.duplicate(true)
		sb.pressed.connect(func() -> void:
			_design["mapColor"] = rgb_copy
			_reevaluate_and_refresh_all()
		)
		_id_color_row.add_child(sb)

	_populate_option_if_empty(_id_religion_opt, _catalog.get("religions", []), "key", "name")
	_select_option_by_meta(_id_religion_opt, str(_design.get("religion", "catholic")))

	_populate_option_if_empty(_id_lang_opt, _catalog.get("languages", []), "key", "name")
	_select_option_by_meta(_id_lang_opt, str(_design.get("courtLanguageKey", "")))

	_populate_option_if_empty(_id_culture_opt, _catalog.get("cultures", []), "key", "name")
	_select_option_by_meta(_id_culture_opt, str(_design.get("cultureKey", "greek")))

	if _id_group_opt.item_count == 0:
		for fam in _catalog.get("cultureFamilies", []):
			var idx := _id_group_opt.item_count
			_id_group_opt.add_item(str(fam).capitalize())
			_id_group_opt.set_item_metadata(idx, str(fam))
	var cur_fam := _culture_family_for(str(_design.get("cultureKey", "")))
	_select_option_by_meta(_id_group_opt, cur_fam)

	var cur_gov := str(_design.get("government", "monarchy"))
	for gk in _id_gov_btns.keys():
		var gb: Button = _id_gov_btns[gk]
		gb.button_pressed = (gk == cur_gov)
		_style_tab_button(gb, gk == cur_gov)

	var cur_rank := str(_design.get("rank", "duchy"))
	for rk in _id_rank_btns.keys():
		var rb: Button = _id_rank_btns[rk]
		rb.button_pressed = (rk == cur_rank)
		_style_tab_button(rb, rk == cur_rank)

	# Tech steppers
	for spec in [
		["adminTech", "baselineAdminTech"],
		["dipTech", "baselineDipTech"],
		["milTech", "baselineMilTech"],
	]:
		var tk: String = spec[0]
		var base := int(_eval.get(spec[1], 3))
		var cur := int(_design.get(tk, 0))
		var eff := base if cur <= 0 else cur
		var delta_pts := maxi(0, eff - base) * 20
		var lbl: Label = _id_tech_lbls[tk]
		lbl.text = "%d  (base %d, +%d)" % [eff, base, delta_pts]

	# Mission trees
	if _id_mission_opt.item_count == 0:
		_id_mission_opt.add_item("Automatic Regional Match")
		_id_mission_opt.set_item_metadata(0, "")
		for mt in _catalog.get("missionTrees", []):
			var idx := _id_mission_opt.item_count
			_id_mission_opt.add_item("%s · %d missions" % [str(mt.get("name", "")), int(mt.get("missionCount", 0))])
			_id_mission_opt.set_item_metadata(idx, str(mt.get("id", "")))
	_select_option_by_meta(_id_mission_opt, str(_design.get("missionTreeID", "")))
	_syncing_ui = false


func _refresh_ruler_tab() -> void:
	_syncing_ui = true
	var gov := str(_design.get("government", "monarchy"))
	var has_heir := (gov != "republic" and gov != "theocracy")
	if not has_heir:
		_editing_heir = false
	_heir_toggle_btn.visible = has_heir
	_heir_summary_card.visible = has_heir
	_ruler_toggle_btn.button_pressed = not _editing_heir
	_heir_toggle_btn.button_pressed = _editing_heir
	_style_tab_button(_ruler_toggle_btn, not _editing_heir)
	_style_tab_button(_heir_toggle_btn, _editing_heir)

	var ch := _active_char()
	if _char_name_edit.text != str(ch.get("name", "")):
		_char_name_edit.text = str(ch.get("name", ""))
	if _char_dynasty_edit.text != str(ch.get("dynasty", "")):
		_char_dynasty_edit.text = str(ch.get("dynasty", ""))
	var is_f := bool(ch.get("isFemale", false))
	_char_male_btn.button_pressed = not is_f
	_char_female_btn.button_pressed = is_f
	_style_tab_button(_char_male_btn, not is_f)
	_style_tab_button(_char_female_btn, is_f)
	_char_age_spin.min_value = 0 if _editing_heir else 16
	_char_age_spin.max_value = 40 if _editing_heir else 70
	_char_age_spin.value = int(ch.get("age", 12 if _editing_heir else 30))

	for sk in _char_skill_lbls.keys():
		var lbl: Label = _char_skill_lbls[sk]
		lbl.text = str(int(ch.get(sk, 5)))
	var sk_pts := int(_eval.get("heirSkillsCost" if _editing_heir else "rulerSkillsCost", 0))
	_char_skill_pts_lbl.text = "%d pts · +4 per point above 5" % sk_pts

	# Traits row
	_clear(_char_traits_row)
	var tkeys: Array = ch.get("traitKeys", [])
	for raw_tk in tkeys:
		var tk := str(raw_tk)
		var tb := Button.new()
		tb.text = "%s ✕" % _trait_name_for(tk)
		tb.add_theme_font_size_override("font_size", 11)
		tb.pressed.connect(func() -> void:
			var arr: Array = _active_char().get("traitKeys", []).duplicate()
			arr.erase(tk)
			_active_char()["traitKeys"] = arr
			_reevaluate_and_refresh_all()
		)
		_char_traits_row.add_child(tb)
	if tkeys.size() < 3:
		var add_b := Button.new()
		add_b.text = "+ Add trait"
		add_b.add_theme_font_size_override("font_size", 11)
		add_b.pressed.connect(_open_trait_popup)
		_char_traits_row.add_child(add_b)
	_char_traits_pts_lbl.text = "%d pts" % int(_eval.get("traitsCost", 0))

	_refresh_looks_sliders()

	var cult_name := _culture_name_for(str(_design.get("cultureKey", "")))
	_char_genes_caption.text = "From %s genes" % cult_name

	if has_heir:
		var hd: Dictionary = _design.get("heir", {})
		var h_traits: Array = hd.get("traitKeys", [])
		var t_str := ", ".join(h_traits.map(func(k: Variant) -> String: return _trait_name_for(str(k))))
		_heir_summary_lbl.text = "Heir %s, %d · %d %d %d %d %d%s · %d pts — hidden for Republic & Theocracy" % [
			str(hd.get("name", "Heir")),
			int(hd.get("age", 12)),
			int(hd.get("diplomacy", 5)),
			int(hd.get("martial", 5)),
			int(hd.get("stewardship", 5)),
			int(hd.get("intrigue", 5)),
			int(hd.get("learning", 5)),
			("" if t_str.is_empty() else " · " + t_str),
			int(_eval.get("heirSkillsCost", 0)),
		]
	_syncing_ui = false


func _refresh_looks_sliders() -> void:
	for gk in _char_looks_btns.keys():
		var b: Button = _char_looks_btns[gk]
		b.button_pressed = (gk == _looks_group)
		_style_tab_button(b, gk == _looks_group)

	_clear(_char_sliders_box)
	var ch := _active_char()
	var ck := str(_design.get("cultureKey", "greek"))
	var rk := str(_design.get("religion", "catholic"))
	var rnk := str(_design.get("rank", "duchy"))
	var payload: Dictionary = _bridge("buildCustomCharacterPortraitData", [JSON.stringify(ch), ck, rk, rnk, _editing_heir], {})
	var sliders_dict: Dictionary = payload.get("sliders", {})

	var specs: Array = []
	match _looks_group:
		"face":
			specs = [
				["faceWidth", "Face Width"], ["faceLength", "Face Length"], ["jawWidth", "Jaw Width"],
				["noseLength", "Nose Length"], ["noseBridge", "Nose Bridge"], ["eyeSize", "Eye Size"],
				["eyeTilt", "Eye Tilt"], ["lipFullness", "Lip Fullness"],
			]
		"colouring":
			specs = [
				["skinMelanin", "Skin Melanin"], ["skinWarmth", "Skin Warmth"],
				["hairColor", "Hair Colour"], ["eyeColor", "Eye Colour"], ["beardThickness", "Beard"],
			]
		"body":
			specs = [
				["height", "Height"], ["buildMuscle", "Build"],
				["weightPropensity", "Weight"], ["shoulderFrame", "Shoulders"],
			]

	for s in specs:
		var sk: String = s[0]
		var sn: String = s[1]
		var cur_v := int(sliders_dict.get(sk, 128))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var lbl := Label.new()
		lbl.text = sn
		lbl.custom_minimum_size = Vector2(96.0, 0.0)
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", GezTheme.INK_SOFT)
		row.add_child(lbl)

		var sl := HSlider.new()
		sl.min_value = 0
		sl.max_value = 255
		sl.step = 1
		sl.value = cur_v
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var val_lbl := Label.new()
		val_lbl.text = str(cur_v)
		val_lbl.custom_minimum_size = Vector2(28.0, 0.0)
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val_lbl.add_theme_font_size_override("font_size", 11)

		sl.value_changed.connect(func(v: float) -> void:
			val_lbl.text = str(int(v))
			_apply_single_slider(sk, int(v))
		)
		row.add_child(sl)
		row.add_child(val_lbl)
		_char_sliders_box.add_child(row)


func _refresh_land_tab() -> void:
	var provs: Array = _design.get("provinceIndices", [])
	var cap_idx := int(_design.get("capitalProvinceIndex", -1))
	var pl := int(_eval.get("provinceLimit", 25))
	_land_count_lbl.text = ("%d / %d provinces" % [provs.size(), pl]) if pl >= 0 else ("%d provinces (∞)" % provs.size())
	_land_pts_lbl.text = "%d pts" % int(_eval.get("provincesCost", 0))
	_land_bar.max_value = maxf(1.0, float(pl if pl > 0 else maxi(25, provs.size())))
	_land_bar.value = float(provs.size())

	_clear(_land_list_box)
	var taken_by: Dictionary = {} # ownerName -> {"count": int, "total": int}
	for raw_p in provs:
		var p_idx := int(raw_p)
		var info := _get_prov_info(p_idx)
		var pname := str(info.get("name", "Province #%d" % p_idx))
		var dev := int(info.get("development", 1))
		var cost := int(info.get("cost", 2 + dev))
		var oname := str(info.get("ownerName", "Uncolonised"))
		var ototal := int(info.get("ownerProvinceCount", 0))
		if not taken_by.has(oname):
			taken_by[oname] = {"count": 0, "total": ototal}
		taken_by[oname]["count"] = int(taken_by[oname]["count"]) + 1

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var name_btn := Button.new()
		name_btn.flat = true
		name_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		name_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_btn.text = ("%s ★ capital" % pname) if (p_idx == cap_idx) else pname
		name_btn.add_theme_font_size_override("font_size", 12)
		if p_idx == cap_idx:
			name_btn.add_theme_color_override("font_color", GezTheme.ACCENT)
		name_btn.pressed.connect(func() -> void:
			_design["capitalProvinceIndex"] = p_idx
			_reevaluate_and_refresh_all()
		)
		row.add_child(name_btn)

		var meta := Label.new()
		meta.text = "dev %d · %d pts" % [dev, cost]
		meta.add_theme_font_size_override("font_size", 11)
		meta.add_theme_color_override("font_color", GezTheme.INK_SOFT)
		row.add_child(meta)

		var rm := Button.new()
		rm.text = "✕"
		rm.flat = true
		rm.pressed.connect(func() -> void:
			var arr: Array = _design.get("provinceIndices", []).duplicate()
			arr.erase(p_idx)
			_design["provinceIndices"] = arr
			if int(_design.get("capitalProvinceIndex", -1)) == p_idx:
				_design["capitalProvinceIndex"] = int(arr[0]) if not arr.is_empty() else -1
			_reevaluate_and_refresh_all()
		)
		row.add_child(rm)
		_land_list_box.add_child(row)

	_clear(_land_taken_box)
	if taken_by.is_empty():
		var empty_l := Label.new()
		empty_l.text = "No provinces picked yet."
		empty_l.add_theme_font_size_override("font_size", 11)
		empty_l.add_theme_color_override("font_color", GezTheme.INK_SOFT)
		_land_taken_box.add_child(empty_l)
	else:
		for oname in taken_by.keys():
			var rec: Dictionary = taken_by[oname]
			var c := int(rec["count"])
			var keeps := maxi(0, int(rec["total"]) - c)
			var l := Label.new()
			l.text = "%s · %d %s (keeps %d)" % [oname, c, "province" if c == 1 else "provinces", keeps]
			l.add_theme_font_size_override("font_size", 11)
			l.add_theme_color_override("font_color", GezTheme.INK_SOFT)
			_land_taken_box.add_child(l)


func _refresh_budget_tab() -> void:
	var total := int(_eval.get("totalPoints", 0))
	var lim := int(_eval.get("budgetLimit", 200))
	var over := (lim >= 0 and total > lim)
	_budget_total_lbl.text = "%d / %s" % [total, "∞" if lim < 0 else str(lim)]
	_budget_total_lbl.add_theme_color_override("font_color", Color(0.95, 0.35, 0.30) if over else GezTheme.ACCENT)
	_budget_bar.queue_redraw()
	_budget_ach_badge.visible = bool(_eval.get("isAchievementEligible", false))

	_clear(_budget_rows_box)
	var rows := [
		["Provinces (%d)" % int(_eval.get("provinceCount", 0)), int(_eval.get("provincesCost", 0)), SEG_COLORS["land"]],
		["Rank: %s" % str(_design.get("rank", "duchy")).capitalize(), int(_eval.get("rankCost", 0)), SEG_COLORS["rank"]],
		["Ruler skills", int(_eval.get("rulerSkillsCost", 0)), SEG_COLORS["ruler"]],
		["Heir skills", int(_eval.get("heirSkillsCost", 0)), SEG_COLORS["heir"]],
		["Traits", int(_eval.get("traitsCost", 0)), SEG_COLORS["traits"]],
		["Starting tech", int(_eval.get("techCost", 0)), SEG_COLORS["tech"]],
	]
	for item in rows:
		var r := HBoxContainer.new()
		var dot := ColorRect.new()
		dot.color = item[2]
		dot.custom_minimum_size = Vector2(9.0, 9.0)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(dot)
		var l := Label.new()
		l.text = item[0]
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.add_theme_font_size_override("font_size", 12)
		r.add_child(l)
		var v := Label.new()
		v.text = str(item[1])
		v.add_theme_font_size_override("font_size", 12)
		r.add_child(v)
		_budget_rows_box.add_child(r)

	var free_r := HBoxContainer.new()
	var fl := Label.new()
	fl.text = "Flag, names, culture, religion, looks"
	fl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fl.add_theme_font_size_override("font_size", 11)
	fl.add_theme_color_override("font_color", GezTheme.INK_SOFT)
	free_r.add_child(fl)
	var fv := Label.new()
	fv.text = "free"
	fv.add_theme_font_size_override("font_size", 11)
	fv.add_theme_color_override("font_color", GezTheme.INK_SOFT)
	free_r.add_child(fv)
	_budget_rows_box.add_child(free_r)

	var cur_preset := str(_design.get("budgetPreset", "standard"))
	for pk in _budget_preset_btns.keys():
		var pb: Button = _budget_preset_btns[pk]
		pb.button_pressed = (pk == cur_preset)
		_style_tab_button(pb, pk == cur_preset)

	_clear(_budget_saved_box)
	if _saved_designs.is_empty():
		var empty_l := Label.new()
		empty_l.text = "No saved designs yet — click Save below."
		empty_l.add_theme_font_size_override("font_size", 11)
		empty_l.add_theme_color_override("font_color", GezTheme.INK_SOFT)
		_budget_saved_box.add_child(empty_l)
	else:
		for i in range(_saved_designs.size()):
			var entry: Dictionary = _saved_designs[i]
			var parsed: Variant = JSON.parse_string(str(entry.get("designJson", "{}")))
			var d_dict: Dictionary = parsed if (parsed is Dictionary) else {}
			var ev: Dictionary = _bridge("evaluateCustomNationDesign", [str(entry.get("designJson", "{}"))], {})
			var pts := int(ev.get("totalPoints", 0))
			var ach := bool(ev.get("isAchievementEligible", false))
			var btn := Button.new()
			btn.toggle_mode = true
			btn.button_pressed = (i == _selected_saved_index)
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.text = "%s   %d pts%s · %d prov." % [
				str(entry.get("name", "Design")),
				pts,
				" ★" if ach else "",
				int(entry.get("provinceCount", 0)),
			]
			if d_dict.has("flag"):
				var icon_tex := CustomFlagRenderer.render_dict(d_dict["flag"])
				if icon_tex != null:
					btn.icon = icon_tex
					btn.expand_icon = true
			var idx := i
			btn.pressed.connect(func() -> void:
				_selected_saved_index = idx
				_refresh_budget_tab()
			)
			_budget_saved_box.add_child(btn)


# MARK: - Actions & Callbacks

func _on_random_flag() -> void:
	var res: Dictionary = _bridge("rollCustomFlag", [_flag_seed], {})
	_flag_seed = int(res.get("nextSeed", _flag_seed + 1))
	var fjson := str(res.get("flagJson", ""))
	var parsed: Variant = JSON.parse_string(fjson)
	if parsed is Dictionary:
		_design["flag"] = parsed
		_reevaluate_and_refresh_all()


func _on_swap_flag_colors() -> void:
	var flag: Dictionary = _design.get("flag", {})
	var tmp: Variant = flag.get("primaryColor", {})
	flag["primaryColor"] = flag.get("secondaryColor", {})
	flag["secondaryColor"] = tmp
	_reevaluate_and_refresh_all()


func _on_roll_character_genes() -> void:
	var ck := str(_design.get("cultureKey", "greek"))
	var res: Dictionary = _bridge("rollCustomCharacterGenes", [ck, _gene_seed], {})
	_gene_seed = int(res.get("nextSeed", _gene_seed + 1))
	var ch := _active_char()
	ch["maternalGenes"] = res.get("maternalGenes", [])
	ch["paternalGenes"] = res.get("paternalGenes", [])
	ch["geneSeed"] = _gene_seed
	_reevaluate_and_refresh_all()


func _apply_single_slider(slider_key: String, val: int) -> void:
	var ch := _active_char()
	var ck := str(_design.get("cultureKey", "greek"))
	var res: Dictionary = _bridge("applyCustomCharacterSliders", [JSON.stringify(ch), ck, JSON.stringify({slider_key: val})], {})
	ch["maternalGenes"] = res.get("maternalGenes", ch.get("maternalGenes", []))
	ch["paternalGenes"] = res.get("paternalGenes", ch.get("paternalGenes", []))
	_refresh_preview_stand()


func _step_skill(skill_key: String, delta: int) -> void:
	var ch := _active_char()
	ch[skill_key] = clampi(int(ch.get(skill_key, 5)) + delta, 1, 20)
	_reevaluate_and_refresh_all()


func _step_tech(tech_key: String, delta: int) -> void:
	var base_key := "baselineAdminTech" if tech_key == "adminTech" else ("baselineDipTech" if tech_key == "dipTech" else "baselineMilTech")
	var base := int(_eval.get(base_key, 3))
	var cur := int(_design.get(tech_key, 0))
	var eff := base if cur <= 0 else cur
	_design[tech_key] = clampi(eff + delta, 1, 20)
	_reevaluate_and_refresh_all()


func _set_budget_preset(preset_key: String) -> void:
	_design["budgetPreset"] = preset_key
	_reevaluate_and_refresh_all()


func _on_religion_selected(idx: int) -> void:
	if _syncing_ui: return
	_design["religion"] = str(_id_religion_opt.get_item_metadata(idx))
	_reevaluate_and_refresh_all()


func _on_language_selected(idx: int) -> void:
	if _syncing_ui: return
	_design["courtLanguageKey"] = str(_id_lang_opt.get_item_metadata(idx))
	_reevaluate_and_refresh_all()


func _on_culture_selected(idx: int) -> void:
	if _syncing_ui: return
	var ck := str(_id_culture_opt.get_item_metadata(idx))
	_design["cultureKey"] = ck
	for c in _catalog.get("cultures", []):
		if str(c.get("key", "")) == ck:
			_design["courtLanguageKey"] = str(c.get("languageKey", ""))
			break
	_reevaluate_and_refresh_all()


func _on_group_selected(idx: int) -> void:
	if _syncing_ui: return
	var fam := str(_id_group_opt.get_item_metadata(idx))
	for c in _catalog.get("cultures", []):
		if str(c.get("family", "")) == fam:
			_design["cultureKey"] = str(c.get("key", ""))
			_design["courtLanguageKey"] = str(c.get("languageKey", ""))
			break
	_reevaluate_and_refresh_all()


func _on_mission_selected(idx: int) -> void:
	if _syncing_ui: return
	_design["missionTreeID"] = str(_id_mission_opt.get_item_metadata(idx))
	_reevaluate_and_refresh_all()


func _open_trait_popup() -> void:
	_trait_popup.clear()
	var existing: Array = _active_char().get("traitKeys", [])
	var traits: Array = _catalog.get("traits", [])
	for i in range(traits.size()):
		var t: Dictionary = traits[i]
		var tk := str(t.get("key", ""))
		if existing.has(tk):
			continue
		_trait_popup.add_item("%s (+%d pts)" % [str(t.get("name", tk)), int(t.get("cost", 5))], i)
	_trait_popup.position = Vector2i(get_global_mouse_position())
	_trait_popup.popup()


func _on_add_trait_selected(id: int) -> void:
	var traits: Array = _catalog.get("traits", [])
	if id < 0 or id >= traits.size():
		return
	var tk := str(traits[id].get("key", ""))
	var arr: Array = _active_char().get("traitKeys", []).duplicate()
	if arr.size() < 3 and not arr.has(tk):
		arr.append(tk)
		_active_char()["traitKeys"] = arr
		_reevaluate_and_refresh_all()


func _on_undo_land() -> void:
	if _undo_stack.is_empty():
		return
	var prev: Dictionary = _undo_stack.pop_back()
	_design["provinceIndices"] = prev["provs"]
	_design["capitalProvinceIndex"] = prev["cap"]
	_reevaluate_and_refresh_all()


func _on_clear_land() -> void:
	_undo_stack.append({"provs": _design.get("provinceIndices", []).duplicate(), "cap": int(_design.get("capitalProvinceIndex", -1))})
	_design["provinceIndices"] = []
	_design["capitalProvinceIndex"] = -1
	_reevaluate_and_refresh_all()


func _open_find_popup() -> void:
	_find_popup.visible = true
	_find_input.text = ""
	_refresh_find_results("")
	_find_input.grab_focus()


func _refresh_find_results(q: String) -> void:
	_clear(_find_results)
	var hits: Array = _bridge("searchProvincesForCustomNation", [q], [])
	for h in hits:
		if not (h is Dictionary):
			continue
		var p_idx := int(h.get("provinceIndex", -1))
		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text = "%s (%s) · dev %d · %d pts" % [
			str(h.get("name", "")),
			str(h.get("state", "")),
			int(h.get("development", 1)),
			int(h.get("cost", 3)),
		]
		b.pressed.connect(func() -> void:
			var arr: Array = _design.get("provinceIndices", []).duplicate()
			if not arr.has(p_idx):
				arr.append(p_idx)
				_design["provinceIndices"] = arr
				if int(_design.get("capitalProvinceIndex", -1)) < 0:
					_design["capitalProvinceIndex"] = p_idx
			_find_popup.visible = false
			_reevaluate_and_refresh_all()
		)
		_find_results.add_child(b)


func _set_map_mode(mode_key: String) -> void:
	for k in _land_map_btns.keys():
		var b: Button = _land_map_btns[k]
		b.button_pressed = (k == mode_key)
		_style_tab_button(b, k == mode_key)
	if main_view != null and main_view.has_method("_set_map_mode_by_key"):
		main_view.call("_set_map_mode_by_key", mode_key)


func _on_save_design() -> void:
	var res: Dictionary = _bridge("saveCustomNationDesign", [JSON.stringify(_design)], {"ok": false})
	if bool(res.get("ok", false)):
		_refresh_saved_designs()
		_refresh_budget_tab()
		_show_toast("Saved %s" % str(res.get("filename", "")))
	else:
		_show_toast("Save failed: %s" % str(res.get("error", "")))


func _on_load_menu_selected(id: int) -> void:
	if id >= 0 and id < _saved_designs.size():
		var parsed: Variant = JSON.parse_string(str(_saved_designs[id].get("designJson", "{}")))
		if parsed is Dictionary:
			_design = parsed
			_reevaluate_and_refresh_all()
			_show_toast("Loaded %s" % str(_design.get("name", "")))


func _on_load_selected_saved() -> void:
	if _selected_saved_index >= 0 and _selected_saved_index < _saved_designs.size():
		_on_load_menu_selected(_selected_saved_index)


func _on_delete_selected_saved() -> void:
	if _selected_saved_index < 0 or _selected_saved_index >= _saved_designs.size():
		return
	var fname := str(_saved_designs[_selected_saved_index].get("filename", ""))
	if bool(_bridge("deleteSavedCustomNationDesign", [fname], false)):
		_selected_saved_index = -1
		_refresh_saved_designs()
		_refresh_budget_tab()
		_show_toast("Deleted %s" % fname)


func _on_share_design() -> void:
	var res: Dictionary = _bridge("saveCustomNationDesign", [JSON.stringify(_design)], {"ok": false})
	DisplayServer.clipboard_set(JSON.stringify(_design))
	if bool(res.get("ok", false)):
		_show_toast("Saved & copied .geznation: %s" % str(res.get("path", "")))
	else:
		_show_toast("Copied design JSON to clipboard")


func _on_import_design() -> void:
	var clip := DisplayServer.clipboard_get().strip_edges()
	var parsed: Variant = JSON.parse_string(clip)
	if parsed is Dictionary:
		var inner: Variant = parsed.get("design", parsed)
		if inner is Dictionary and inner.has("name"):
			_design = inner
			_reevaluate_and_refresh_all()
			_show_toast("Imported %s from clipboard" % str(_design.get("name", "")))
			return
	_show_toast("Copy a .geznation file's text to clipboard, then click Import.")


func _on_start_pressed() -> void:
	var json_str := JSON.stringify(_design)
	if lobby_mode:
		if _lobby_callback.is_valid():
			_lobby_callback.call(json_str)
		close_designer()
		return
	var res: Dictionary = _bridge("startNewGameWithCustomNation", [json_str, "historical", true, false], {"ok": false})
	if bool(res.get("ok", false)):
		close_designer()
		if main_view != null and main_view.has_method("on_custom_nation_started"):
			main_view.call("on_custom_nation_started", str(res.get("tag", "")))
	else:
		_show_toast(str(res.get("error", "Could not start custom nation.")))


# MARK: - Internal helpers

func _refresh_saved_designs() -> void:
	_saved_designs = _bridge("listSavedCustomNationDesigns", [], [])
	var pop := _load_menu_btn.get_popup()
	pop.clear()
	for i in range(_saved_designs.size()):
		pop.add_item(str(_saved_designs[i].get("name", "Design")), i)


func _ensure_catalog() -> void:
	if not _catalog.is_empty():
		return
	var raw := str(_bridge("getCustomNationCatalog", [], "{}"))
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		_catalog = parsed


func _make_default_design() -> Dictionary:
	return {
		"tag": "C01",
		"name": "New Realm",
		"adjective": "New",
		"mapColor": {"r": 156, "g": 30, "b": 36},
		"flag": {
			"shape": "shield",
			"pattern": "verticalSplit",
			"charge": "star",
			"primaryColor": {"r": 156, "g": 30, "b": 36},
			"secondaryColor": {"r": 28, "g": 56, "b": 112},
			"chargeColor": {"r": 217, "g": 169, "b": 59},
		},
		"religion": "catholic",
		"cultureKey": "greek",
		"courtLanguageKey": "",
		"government": "monarchy",
		"rank": "duchy",
		"ruler": {
			"name": "Alexios",
			"dynasty": "Komnenos",
			"isFemale": false,
			"age": 28,
			"diplomacy": 5,
			"martial": 5,
			"stewardship": 5,
			"intrigue": 5,
			"learning": 5,
			"traitKeys": [],
			"maternalGenes": [],
			"paternalGenes": [],
			"geneSeed": 1453,
		},
		"heir": {
			"name": "Ioannes",
			"dynasty": "Komnenos",
			"isFemale": false,
			"age": 12,
			"diplomacy": 5,
			"martial": 5,
			"stewardship": 5,
			"intrigue": 5,
			"learning": 5,
			"traitKeys": [],
			"maternalGenes": [],
			"paternalGenes": [],
			"geneSeed": 1454,
		},
		"adminTech": 0,
		"dipTech": 0,
		"milTech": 0,
		"missionTreeID": "",
		"provinceIndices": [],
		"capitalProvinceIndex": -1,
		"budgetPreset": "standard",
	}


func _active_char() -> Dictionary:
	if _editing_heir:
		if not (_design.get("heir", null) is Dictionary):
			_design["heir"] = _make_default_design()["heir"]
		return _design["heir"]
	return _design["ruler"]


func _get_prov_info(p_idx: int) -> Dictionary:
	if _prov_cache.has(p_idx):
		return _prov_cache[p_idx]
	var info: Dictionary = _bridge("getCustomNationProvinceInfo", [p_idx], {"valid": false})
	if bool(info.get("valid", false)):
		_prov_cache[p_idx] = info
	return info


func _update_hover_tooltip() -> void:
	if not bool(_hover_prov.get("valid", false)):
		_hover_tip.visible = false
		return
	_clear(_hover_tip_box)
	var pname := str(_hover_prov.get("name", ""))
	var st := str(_hover_prov.get("state", ""))
	var dev := int(_hover_prov.get("development", 1))
	var cost := int(_hover_prov.get("cost", 3))
	var rel := str(_hover_prov.get("religion", ""))
	var cult := str(_hover_prov.get("culture", ""))
	var p_idx := int(_hover_prov.get("provinceIndex", -1))
	var provs: Array = _design.get("provinceIndices", [])
	var owned_by_us := provs.has(p_idx)
	var cur_total := int(_eval.get("totalPoints", 0))
	var lim := int(_eval.get("budgetLimit", 200))
	var next_total := cur_total - cost if owned_by_us else cur_total + cost

	var l1 := Label.new()
	l1.text = "%s · %s" % [pname, st]
	l1.add_theme_font_size_override("font_size", 13)
	l1.add_theme_color_override("font_color", GezTheme.ACCENT)
	_hover_tip_box.add_child(l1)

	var l2 := Label.new()
	l2.text = "Development %d · %s · %s" % [dev, rel, cult]
	l2.add_theme_font_size_override("font_size", 11)
	_hover_tip_box.add_child(l2)

	var l3 := Label.new()
	var sign_s := "−" if owned_by_us else "+"
	l3.text = "Cost %s%d pts → %d / %s" % [sign_s, cost, next_total, "∞" if lim < 0 else str(lim)]
	l3.add_theme_font_size_override("font_size", 11)
	l3.add_theme_color_override("font_color", Color(0.95, 0.78, 0.34))
	_hover_tip_box.add_child(l3)

	var l4 := Label.new()
	l4.text = "Click to %s · right-click for capital" % ("remove" if owned_by_us else "add")
	l4.add_theme_font_size_override("font_size", 10)
	l4.add_theme_color_override("font_color", GezTheme.INK_SOFT)
	_hover_tip_box.add_child(l4)

	_hover_tip.visible = true
	var pos := _hover_screen_pos + Vector2(18.0, 14.0)
	pos.x = clampf(pos.x, 524.0, maxf(524.0, size.x - 270.0))
	pos.y = clampf(pos.y, 90.0, maxf(90.0, size.y - 175.0))
	_hover_tip.position = pos


func _draw_segmented_bar(bar: Control) -> void:
	var w := bar.size.x
	var h := bar.size.y
	if w <= 2.0 or h <= 1.0:
		return
	bar.draw_rect(Rect2(0, 0, w, h), Color(0.14, 0.12, 0.10, 0.95))
	var total := int(_eval.get("totalPoints", 0))
	var lim := int(_eval.get("budgetLimit", 200))
	var denom := float(lim if lim > 0 else maxi(200, total))
	var over := (lim >= 0 and total > lim)
	var x := 0.0
	for pair in [
		[int(_eval.get("provincesCost", 0)), SEG_COLORS["land"]],
		[int(_eval.get("rankCost", 0)), SEG_COLORS["rank"]],
		[int(_eval.get("rulerSkillsCost", 0)), SEG_COLORS["ruler"]],
		[int(_eval.get("heirSkillsCost", 0)), SEG_COLORS["heir"]],
		[int(_eval.get("traitsCost", 0)), SEG_COLORS["traits"]],
		[int(_eval.get("techCost", 0)), SEG_COLORS["tech"]],
	]:
		var pts := float(pair[0])
		if pts <= 0.0:
			continue
		var sw := minf(w - x, (pts / denom) * w)
		if sw > 0.5:
			bar.draw_rect(Rect2(x, 0, sw, h), Color(0.88, 0.25, 0.22) if over else pair[1])
			x += sw


func _make_flag_tile_btn(flag_spec: Dictionary, caption: String, active: bool, min_sz: Vector2, charge_cache_key: String = "") -> Button:
	var b := Button.new()
	b.custom_minimum_size = min_sz
	b.toggle_mode = true
	b.button_pressed = active
	_style_tab_button(b, active)
	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tr := TextureRect.new()
	if not charge_cache_key.is_empty():
		if not _charge_thumb_cache.has(charge_cache_key):
			_charge_thumb_cache[charge_cache_key] = CustomFlagRenderer.render_dict(flag_spec, 48, 36)
		tr.texture = _charge_thumb_cache[charge_cache_key]
	else:
		tr.texture = CustomFlagRenderer.render_dict(flag_spec, 48, 36)
	tr.custom_minimum_size = Vector2(min_sz.x - 10.0, min_sz.y - (22.0 if not caption.is_empty() else 8.0))
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(tr)
	if not caption.is_empty():
		var l := Label.new()
		l.text = caption
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 10)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(l)
	b.add_child(vb)
	return b


func _make_swatch_btn(rgb: Dictionary, tip: String, active: bool, sz: Vector2) -> Button:
	var b := Button.new()
	b.custom_minimum_size = sz
	b.tooltip_text = tip
	var st := StyleBoxFlat.new()
	st.bg_color = _rgb_to_color(rgb, Color.GRAY)
	st.border_width_left = 2 if active else 1
	st.border_width_right = 2 if active else 1
	st.border_width_top = 2 if active else 1
	st.border_width_bottom = 2 if active else 1
	st.border_color = Color(0.98, 0.85, 0.42) if active else Color(0.25, 0.21, 0.17)
	st.corner_radius_top_left = 3
	st.corner_radius_top_right = 3
	st.corner_radius_bottom_left = 3
	st.corner_radius_bottom_right = 3
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", st)
	b.add_theme_stylebox_override("pressed", st)
	return b


func _make_ach_badge() -> PanelContainer:
	var p := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.12, 0.24, 0.14, 0.92)
	st.border_color = Color(0.45, 0.72, 0.42, 0.9)
	st.set_border_width_all(1)
	st.set_corner_radius_all(10)
	st.content_margin_left = 8
	st.content_margin_right = 8
	st.content_margin_top = 2
	st.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", st)
	var l := Label.new()
	l.text = "★ Achievements allowed"
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", Color(0.76, 0.94, 0.72))
	p.add_child(l)
	return p


func _section_row(parent: Control, left_text: String, right_text: String) -> Label:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = left_text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", GezTheme.ACCENT)
	row.add_child(l)
	var r := Label.new()
	r.text = right_text
	r.add_theme_font_size_override("font_size", 11)
	r.add_theme_color_override("font_color", GezTheme.INK_SOFT)
	row.add_child(r)
	parent.add_child(row)
	return r


func _labeled_col(parent: Control, caption: String, stretch: float) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 2)
	if stretch > 0.0:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_stretch_ratio = stretch
	var l := Label.new()
	l.text = caption
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", GezTheme.INK_SOFT)
	c.add_child(l)
	parent.add_child(c)
	return c


func _style_tab_button(b: Button, active: bool) -> void:
	if active:
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.38, 0.28, 0.13, 0.95)
		st.border_color = Color(0.86, 0.69, 0.34, 0.95)
		st.set_border_width_all(1)
		st.set_corner_radius_all(3)
		b.add_theme_stylebox_override("normal", st)
		b.add_theme_stylebox_override("pressed", st)
		b.add_theme_stylebox_override("hover", st)
	else:
		b.remove_theme_stylebox_override("normal")
		b.remove_theme_stylebox_override("pressed")
		b.remove_theme_stylebox_override("hover")


func _style_gold_button(b: Button) -> void:
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.68, 0.52, 0.22, 0.95)
	st.border_color = Color(0.92, 0.78, 0.42, 1.0)
	st.set_border_width_all(1)
	st.set_corner_radius_all(3)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_color_override("font_color", Color(0.10, 0.08, 0.05))


func _show_toast(msg: String) -> void:
	_status_toast.text = msg
	_status_toast.visible = not msg.is_empty()


func _populate_option_if_empty(opt: OptionButton, items: Array, key_f: String, name_f: String) -> void:
	if opt.item_count > 0:
		return
	for item in items:
		if item is Dictionary:
			var idx := opt.item_count
			opt.add_item(str(item.get(name_f, "")))
			opt.set_item_metadata(idx, str(item.get(key_f, "")))


func _select_option_by_meta(opt: OptionButton, meta_val: String) -> void:
	for i in range(opt.item_count):
		if str(opt.get_item_metadata(i)) == meta_val:
			opt.select(i)
			return


func _culture_family_for(ck: String) -> String:
	for c in _catalog.get("cultures", []):
		if str(c.get("key", "")) == ck:
			return str(c.get("family", ""))
	return ""


func _culture_name_for(ck: String) -> String:
	for c in _catalog.get("cultures", []):
		if str(c.get("key", "")) == ck:
			return str(c.get("name", ck))
	return ck


func _trait_name_for(tk: String) -> String:
	for t in _catalog.get("traits", []):
		if str(t.get("key", "")) == tk:
			return str(t.get("name", tk))
	return tk.capitalize()


func _find_culture_key(candidates: Array) -> String:
	for cand in candidates:
		for c in _catalog.get("cultures", []):
			if str(c.get("key", "")).to_lower() == str(cand).to_lower():
				return str(c.get("key", ""))
	var all_c: Array = _catalog.get("cultures", [])
	return str(all_c[0].get("key", "greek")) if not all_c.is_empty() else "greek"


func _find_language_key(candidates: Array) -> String:
	for cand in candidates:
		for l in _catalog.get("languages", []):
			if str(l.get("key", "")).to_lower() == str(cand).to_lower():
				return str(l.get("key", ""))
	return ""


func _find_mission_tree_id(substrings: Array) -> String:
	for sub in substrings:
		for mt in _catalog.get("missionTrees", []):
			if str(mt.get("id", "")).to_lower().contains(str(sub).to_lower()) \
				or str(mt.get("name", "")).to_lower().contains(str(sub).to_lower()):
				return str(mt.get("id", ""))
	return ""


func _pick_existing_traits(candidates: Array) -> Array:
	var out: Array = []
	for cand in candidates:
		for t in _catalog.get("traits", []):
			if str(t.get("key", "")).to_lower() == str(cand).to_lower():
				out.append(str(t.get("key", "")))
				break
	return out


func _rgb_to_color(d: Variant, fallback: Color) -> Color:
	if d is Dictionary:
		return Color(
			clampf(float(d.get("r", d.get("red", 180))) / 255.0, 0.0, 1.0),
			clampf(float(d.get("g", d.get("green", 140))) / 255.0, 0.0, 1.0),
			clampf(float(d.get("b", d.get("blue", 80))) / 255.0, 0.0, 1.0),
			1.0
		)
	return fallback


func _rgb_equal(a: Dictionary, b: Dictionary) -> bool:
	return int(a.get("r", a.get("red", -1))) == int(b.get("r", b.get("red", -2))) \
		and int(a.get("g", a.get("green", -1))) == int(b.get("g", b.get("green", -2))) \
		and int(a.get("b", a.get("blue", -1))) == int(b.get("b", b.get("blue", -2)))


func _clear(node: Node) -> void:
	for ch in node.get_children():
		ch.queue_free()


func _bridge(method: String, args: Array = [], fallback: Variant = null) -> Variant:
	if main_view != null and main_view.has_method("_call_bridge"):
		return main_view.call("_call_bridge", method, args, fallback)
	return fallback
