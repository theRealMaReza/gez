extends Control
## The province drawer and the sea-zone panel (bottom left), split out of
## Main.gd in Phase 20.6 part 2. Main makes one of these, adds it to the
## windows layer and calls setup(self). Main still owns selection and
## map state; this script only builds and fills the two panels.
## Main keeps thin wrappers (_refresh_province_panel, _refresh_sea_panel,
## province_panel, current_prov_tab, ...) so other screens and the CI
## screenshot script work unchanged.

var main = null   # Main.gd (untyped so its helpers can be called directly)

var _last_prov_sig: String = ""
var province_panel: PanelContainer
var prov_title_label: Label
var prov_subtitle_label: Label
var prov_owner_arms: TextureRect
var prov_owner_label: Label
var prov_diplomacy_btn: Button
var prov_owner_index: int = -1
var prov_capital_label: Label
var prov_capital_row: HBoxContainer
var prov_occupied_label: Label
var prov_status_label: Label
var prov_tab_buttons: Dictionary = {}
var prov_content_box: VBoxContainer   # filled by the tab builders, then flowed into columns
var prov_columns: HBoxContainer       # the strip's columns (owner's pick B, 5 Dec 2026)
var prov_columns_clip: Control        # holds prov_columns; clips instead of scrolling
var prov_summary_box: VBoxContainer   # key numbers under the name (owner's pick A, 5 Dec 2026)
var prov_overflow: Array = []         # rows that did not fit; shown by the "More..." button
# A small window above the strip for long lists (build, shipyard, recruit, More...)
var prov_popup: PanelContainer
var prov_popup_title: Label
var prov_popup_box: VBoxContainer
var prov_popup_kind: String = ""
const STRIP_H := 280.0
const LEFT_W := 270.0
const COL_W := 270.0
const COL_SEP := 18.0
const TAB_ROW_H := 40.0
const TABS := [["overview", "Overview"], ["economy", "Economy"], ["people", "People"], ["military", "Military"]]
var current_prov_tab: String = "overview"
var prov_show_build: bool = false
var prov_show_shipbuild: bool = false
var prov_build_category: String = "production"
var prov_people_show_state: bool = false
var sea_panel: PanelContainer
var sea_title_label: Label
var sea_neighbors_label: Label
var sea_coast_title_label: Label
var sea_coast_label: Label

func setup(host: Control) -> void:
	main = host
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# offsets too: we are already in the tree, so plain set_anchors_preset
	# would keep our zero size
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_province_panel()
	_build_sea_panel()

# Shared helpers, forwarded to Main.
func _call_bridge(method_name: String, args: Array = [], fallback: Variant = null) -> Variant:
	return main._call_bridge(method_name, args, fallback)

func _make_label(txt: String, col: Color, fsize: int) -> Label:
	return main._make_label(txt, col, fsize)

func _make_panel_style() -> StyleBox:
	return main._make_panel_style()

func _clear_children(node: Node) -> void:
	main._clear_children(node)

func bind_tip(ctrl: Control, title: String, summary: String = "") -> void:
	main.bind_tip(ctrl, title, summary)

func bind_breakdown(ctrl: Control, callback: Callable, fallback_title: String = "") -> void:
	main.bind_breakdown(ctrl, callback, fallback_title)

func _build_province_panel() -> void:
	province_panel = PanelContainer.new()
	province_panel.name = "ProvincePanel"
	province_panel.visible = false
	# Owner's pick B (5 Dec 2026): a wide strip along the bottom, EU4-style:
	# name, owner and tabs on the left, the tab's contents in columns.
	province_panel.custom_minimum_size = Vector2(0.0, STRIP_H)
	province_panel.add_theme_stylebox_override("panel", _make_panel_style())
	add_child(province_panel)

	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation", 14)
	province_panel.add_child(strip)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	vbox.custom_minimum_size = Vector2(LEFT_W, 0.0)
	strip.add_child(vbox)

	# Title + close button
	var header := HBoxContainer.new()
	vbox.add_child(header)
	prov_title_label = _make_label("Province", Color(0.97, 0.90, 0.68), 18)
	GezStyle.as_title(prov_title_label)
	prov_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(prov_title_label)
	var close_btn := GezStyle.medallion_button("close", 30.0)
	close_btn.tooltip_text = "Close province panel"
	close_btn.pressed.connect(Callable(main, "_clear_selection"))
	header.add_child(close_btn)

	prov_subtitle_label = _make_label("State · Region", Color(0.80, 0.75, 0.66), 12)
	vbox.add_child(prov_subtitle_label)

	# Owner row
	var owner_row := HBoxContainer.new()
	owner_row.add_theme_constant_override("separation", 6)
	vbox.add_child(owner_row)
	prov_owner_arms = TextureRect.new()
	prov_owner_arms.custom_minimum_size = Vector2(24.0, 20.0)
	prov_owner_arms.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	prov_owner_arms.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bind_tip(prov_owner_arms, "Province Sovereign", "Coat of arms of the realm ruling this province.")
	owner_row.add_child(prov_owner_arms)
	prov_owner_label = _make_label("Owner", Color(0.95, 0.92, 0.85), 14)
	prov_owner_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bind_tip(prov_owner_label, "Province Owner", "Country that owns and taxes this province.")
	owner_row.add_child(prov_owner_label)
	prov_diplomacy_btn = Button.new()
	prov_diplomacy_btn.text = "Diplomacy"
	prov_diplomacy_btn.visible = false
	bind_tip(prov_diplomacy_btn, "Open Foreign Diplomacy", "Inspect relations, treaties and the AI's current strategic goal for this country.")
	prov_diplomacy_btn.pressed.connect(func() -> void:
		if prov_owner_index >= 0:
			main._open_diplomacy_with(prov_owner_index)
	)
	owner_row.add_child(prov_diplomacy_btn)
	prov_capital_label = _make_label("Capital", Color(0.98, 0.84, 0.32), 12)
	prov_capital_row = GezStyle.with_glyph("star", prov_capital_label)
	bind_tip(prov_capital_row, "National Capital", "Seat of government and court. Losing a capital yields major war score.")
	owner_row.add_child(prov_capital_row)

	prov_occupied_label = _make_label("", Color(0.95, 0.42, 0.38), 12)
	prov_occupied_label.visible = false
	vbox.add_child(prov_occupied_label)

	prov_status_label = _make_label("", Color(0.78, 0.73, 0.64), 12)
	prov_status_label.visible = false   # shown on hover over the owner (room for the key numbers)

	# Key numbers, always visible whatever the tab (owner's pick A, 5 Dec 2026)
	vbox.add_child(HSeparator.new())
	prov_summary_box = VBoxContainer.new()
	prov_summary_box.add_theme_constant_override("separation", 3)
	vbox.add_child(prov_summary_box)

	strip.add_child(VSeparator.new())

	# Right side: the four tabs on top, the tab's contents in columns below.
	# Nothing scrolls: rows that do not fit go behind a "More..." button.
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	strip.add_child(right)
	var tabs_row := HBoxContainer.new()
	tabs_row.add_theme_constant_override("separation", 6)
	right.add_child(tabs_row)
	prov_tab_buttons.clear()
	for tab_spec in TABS:
		var tk: String = tab_spec[0]
		var tt: String = tab_spec[1]
		var tb := Button.new()
		tb.text = tt
		tb.custom_minimum_size = Vector2(118.0, 0.0)
		var tab_key := tk
		tb.pressed.connect(func() -> void:
			current_prov_tab = tab_key
			_close_popup()
			refresh_province()
		)
		tabs_row.add_child(tb)
		prov_tab_buttons[tk] = tb

	prov_columns_clip = Control.new()
	prov_columns_clip.clip_contents = true
	prov_columns_clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prov_columns_clip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	prov_columns_clip.custom_minimum_size = Vector2(0.0, STRIP_H - TAB_ROW_H - 30.0)
	right.add_child(prov_columns_clip)
	prov_columns = HBoxContainer.new()
	prov_columns.add_theme_constant_override("separation", int(COL_SEP))
	prov_columns_clip.add_child(prov_columns)
	# The tab builders fill this (hidden) list; _flow_columns() then deals
	# its rows into columns across the strip.
	prov_content_box = VBoxContainer.new()
	prov_content_box.visible = false
	prov_content_box.add_theme_constant_override("separation", 5)
	prov_content_box.custom_minimum_size = Vector2(COL_W, 0.0)
	strip.add_child(prov_content_box)

	province_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 12)
	province_panel.offset_right = -92.0   # clear of the zoom and map-mode buttons
	province_panel.offset_top = -(STRIP_H + 12.0)
	_build_popup()

## A small window just above the strip, for lists too long for it: the
## build menu, the shipyard, recruiting and the "More..." rows.
func _build_popup() -> void:
	prov_popup = PanelContainer.new()
	prov_popup.name = "ProvincePopup"
	prov_popup.visible = false
	prov_popup.add_theme_stylebox_override("panel", _make_panel_style())
	add_child(prov_popup)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	prov_popup.add_child(v)
	var hdr := HBoxContainer.new()
	v.add_child(hdr)
	prov_popup_title = _make_label("", Color(0.97, 0.90, 0.68), 16)
	GezStyle.as_title(prov_popup_title)
	prov_popup_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(prov_popup_title)
	var close_btn := GezStyle.medallion_button("close", 28.0)
	close_btn.tooltip_text = "Close"
	close_btn.pressed.connect(func() -> void:
		_close_popup()
		refresh_province()
	)
	hdr.add_child(close_btn)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(440.0, 360.0)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	prov_popup_box = VBoxContainer.new()
	prov_popup_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prov_popup_box.add_theme_constant_override("separation", 5)
	sc.add_child(prov_popup_box)
	prov_popup.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	prov_popup.grow_vertical = Control.GROW_DIRECTION_BEGIN
	prov_popup.offset_left = 12.0 + LEFT_W + 24.0
	prov_popup.offset_bottom = -(STRIP_H + 18.0)
	prov_popup.offset_top = prov_popup.offset_bottom - 8.0   # grows upward to fit

func _open_popup(kind: String, title: String) -> void:
	prov_popup_kind = kind
	prov_popup_title.text = title
	_clear_children(prov_popup_box)
	prov_popup.visible = true

func _close_popup() -> void:
	prov_popup_kind = ""
	if prov_popup != null:
		prov_popup.visible = false
	prov_show_build = false
	prov_show_shipbuild = false
	if main != null and main.army_ui != null:
		main.army_ui.set("prov_show_recruit", false)

func _build_sea_panel() -> void:
	sea_panel = PanelContainer.new()
	sea_panel.name = "SeaPanel"
	sea_panel.visible = false
	sea_panel.custom_minimum_size = Vector2(300.0, 0.0)
	sea_panel.add_theme_stylebox_override("panel", _make_panel_style())
	add_child(sea_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	sea_panel.add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)
	sea_title_label = _make_label("Sea Zone", Color(0.86, 0.93, 0.98), 17)
	sea_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bind_tip(sea_title_label, "Sea Zone", "Maritime region navigable by fleets. Blockading enemy coasts disrupts trade and fort sieges.")
	header.add_child(sea_title_label)
	var close_btn := GezStyle.medallion_button("close", 30.0)
	bind_tip(close_btn, "Close Sea Panel")
	close_btn.pressed.connect(Callable(main, "_clear_selection"))
	header.add_child(close_btn)

	vbox.add_child(_make_label("Sea zone", Color(0.75, 0.82, 0.88), 12))
	vbox.add_child(HSeparator.new())
	vbox.add_child(_make_label("Connects to", Color(0.95, 0.90, 0.78), 13))
	sea_neighbors_label = _make_label("", Color(0.85, 0.83, 0.78), 12)
	sea_neighbors_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bind_tip(sea_neighbors_label, "Adjacent Waters & Activity", "Connected sea zones and any friendly or hostile fleets patrolling here.")
	vbox.add_child(sea_neighbors_label)

	sea_coast_title_label = _make_label("Coast", Color(0.95, 0.90, 0.78), 13)
	vbox.add_child(sea_coast_title_label)
	sea_coast_label = _make_label("", Color(0.85, 0.83, 0.78), 12)
	sea_coast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bind_tip(sea_coast_label, "Coastal Provinces", "Land provinces bordering this sea zone.")
	vbox.add_child(sea_coast_label)

	sea_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 12)

func refresh_province() -> void:
	var d: Dictionary = _call_bridge("getSelectedProvinceDetails", [prov_people_show_state], {})
	if not bool(d.get("hasSelection", false)):
		province_panel.visible = false
		if prov_popup != null:
			prov_popup.visible = false
		_last_prov_sig = ""
		return

	var show_recruit: bool = main.army_ui != null and bool(main.army_ui.get("prov_show_recruit"))
	var sig := "%s|%s|%s|%s|%s" % [current_prov_tab, str(prov_show_build), str(prov_show_shipbuild), str(show_recruit), var_to_str(d)]
	if sig == _last_prov_sig and province_panel.visible:
		return
	_last_prov_sig = sig

	sea_panel.visible = false
	province_panel.visible = true

	prov_title_label.text = str(d.get("name", "Province"))
	prov_subtitle_label.text = str(d.get("subtitle", ""))

	var owner_tag: String = str(d.get("ownerTag", ""))
	var owner_name: String = str(d.get("ownerName", "Unclaimed land"))
	var cr: int = int(d.get("ownerColorR", 196))
	var cg: int = int(d.get("ownerColorG", 182))
	var cb: int = int(d.get("ownerColorB", 150))
	prov_owner_arms.visible = not owner_tag.is_empty()
	prov_owner_arms.texture = main._get_country_arms_texture(owner_tag, cr, cg, cb) if prov_owner_arms.visible else null
	prov_owner_label.text = owner_name
	prov_owner_index = int(d.get("ownerIndex", -1))
	if prov_diplomacy_btn != null:
		prov_diplomacy_btn.visible = bool(d.get("isForeignOwner", false)) and prov_owner_index >= 0
	prov_capital_row.visible = bool(d.get("isCapital", false))

	var occ: String = str(d.get("occupiedByName", ""))
	prov_occupied_label.visible = not occ.is_empty()
	prov_occupied_label.text = "Occupied by " + occ

	var status: String = str(d.get("countryStatus", ""))
	prov_status_label.text = status
	prov_owner_label.tooltip_text = owner_name + ("\n" + status if not status.is_empty() else "")

	for k in prov_tab_buttons.keys():
		var btn: Button = prov_tab_buttons[k]
		btn.modulate = Color(1.0, 0.88, 0.40) if k == current_prov_tab else Color(0.86, 0.84, 0.78)

	var p_idx: int = int(d.get("provinceIndex", -1))
	var cal_v: Variant = _call_bridge("getProvinceCalamityDetails", [p_idx], {}) if p_idx >= 0 else {}
	var cal: Dictionary = cal_v if cal_v is Dictionary else {}
	_fill_summary(d, cal)

	_clear_children(prov_content_box)
	for c in prov_columns.get_children():
		prov_columns.remove_child(c)
		c.queue_free()
	for o in prov_overflow:
		if is_instance_valid(o) and (o as Node).get_parent() == null:
			(o as Node).queue_free()
	prov_overflow.clear()
	match current_prov_tab:
		"overview":
			_build_province_overview_tab(d)
		"economy":
			_build_province_economy_tab(d)
		"people":
			_build_province_people_tab(d)
		"military":
			_build_province_military_tab(d)
	_flow_columns()
	_refresh_popup(d)

## The numbers under the province's name (owner's pick A, 5 Dec 2026).
func _fill_summary(d: Dictionary, cal: Dictionary) -> void:
	_clear_children(prov_summary_box)
	var p_idx: int = int(d.get("provinceIndex", -1))
	_add_kv_row(prov_summary_box, "Development", str(d.get("developmentText", "")), "Province Development", "Raises local tax base, trade production, manpower recovery, fort capacity and building slots.")
	_add_kv_row(prov_summary_box, "Population", str(d.get("populationText", "0")), "Total Inhabitants", "Combined population supporting taxes, production, manpower and sailors.")
	if bool(cal.get("hasProvince", false)):
		var unrest: float = float(cal.get("unrest", 0.0))
		var u_row := _add_kv_row(prov_summary_box, "Unrest", "%s / 100" % str(cal.get("unrestText", "0")))
		var u_col: Color = Color(0.96, 0.42, 0.38) if unrest >= 40.0 else (Color(0.96, 0.78, 0.40) if unrest >= 20.0 else Color(0.62, 0.86, 0.56))
		(u_row.get_child(1) as Label).add_theme_color_override("font_color", GezStyle.ink(u_col))
		if p_idx >= 0:
			bind_breakdown(u_row, func() -> Variant: return _call_bridge("getUnrestBreakdown", [p_idx], {}), "Province Unrest Breakdown")
	var sup_row := _add_kv_row(prov_summary_box, "Supply", str(d.get("supplyText", "")))
	if p_idx >= 0:
		bind_breakdown(sup_row, func() -> Variant: return _call_bridge("getProvinceSupplyBreakdown", [p_idx], {}), "Province Supply Limit")
	var fort_lvl: int = int(d.get("fortLevel", 0))
	if fort_lvl > 0:
		var garrison: int = int(d.get("fortGarrison", 0))
		var g_txt: String = "unknown" if bool(d.get("fogged", false)) or garrison < 0 else str(garrison)
		_add_kv_row(prov_summary_box, "Fortress", "Lv %d · %s" % [fort_lvl, g_txt], "Fortress", "Fort level and the men in its garrison.")
	var worth: String = str(d.get("worthText", ""))
	if not worth.is_empty():
		_add_kv_row(prov_summary_box, "Worth", worth.split(" · ")[0], "Total Monthly Value", "Estimated combined market value of all goods produced in this province.")

## Deal the tab's rows into columns across the strip, starting a new column
## when the current one is full. Headings (and separators) never end a column.
## Owner, 5 Dec 2026: the strip never scrolls. When the columns run out of
## room, the rest goes behind a "More..." button that opens a small window.
func _flow_columns() -> void:
	var max_h := STRIP_H - TAB_ROW_H - 40.0
	# Width the strip is about to have (it stops short of the market window
	# or the zoom buttons), not its size from the last frame.
	var avail_w := get_viewport_rect().size.x + _wanted_offset_right() - 12.0 - LEFT_W - 64.0
	var max_cols: int = maxi(1, int(floor((avail_w + COL_SEP) / (COL_W + COL_SEP))))
	var more_h := 34.0
	var col: VBoxContainer = null
	var cols := 0
	var h := 0.0
	var pending_heading: Array = []
	var items: Array = prov_content_box.get_children()
	# Measure while still in the tree (theme fonts), wrapping text at COL_W.
	var heights: Array = []
	for k in items:
		heights.append(_est_h(k, COL_W))
	for k in items:
		prov_content_box.remove_child(k)
	for n in range(items.size()):
		var k: Node = items[n]
		if not prov_overflow.is_empty():
			prov_overflow.append(k)
			continue
		var kh: float = heights[n]
		var is_heading := k is HSeparator or (k is Label and (k as Label).theme_type_variation == "Heading")
		var limit := max_h - (more_h if cols == max_cols else 0.0)
		if col == null or (h > 0.0 and h + kh > limit):
			if cols >= max_cols:
				# out of room: this row and the rest go behind "More..."
				for ph in pending_heading:
					ph.get_parent().remove_child(ph)
					prov_overflow.append(ph)
				pending_heading.clear()
				if not (k is HSeparator):
					prov_overflow.append(k)
				continue
			col = VBoxContainer.new()
			col.custom_minimum_size = Vector2(COL_W, 0.0)
			col.add_theme_constant_override("separation", 5)
			prov_columns.add_child(col)
			cols += 1
			h = 0.0
			# a heading left at the foot of the last column moves with its rows
			for ph in pending_heading:
				ph.get_parent().remove_child(ph)
				col.add_child(ph)
				h += (ph as Control).get_combined_minimum_size().y + 5.0
			pending_heading.clear()
			if k is HSeparator:
				continue   # no rule at the top of a column
		col.add_child(k)
		h += kh + 5.0
		if is_heading:
			pending_heading = [k]
		else:
			pending_heading.clear()
	if not prov_overflow.is_empty() and col != null:
		var more := Button.new()
		more.text = "More... (%d)" % prov_overflow.size()
		more.tooltip_text = "Show the rest of this tab"
		more.pressed.connect(func() -> void:
			_open_popup("more", "%s: %s" % [prov_title_label.text, _tab_title(current_prov_tab)])
			for o in prov_overflow:
				if is_instance_valid(o):
					prov_popup_box.add_child(o)
			prov_overflow.clear()
		)
		col.add_child(more)

## Height a row will take in a column `w` wide. Wrapping labels report a
## huge height before they are laid out, so their text is measured with the
## font instead; boxes add up (VBox) or take the tallest part (HBox).
func _est_h(n: Node, w: float) -> float:
	if not (n is Control):
		return 0.0
	var c := n as Control
	if c is Label and (c as Label).autowrap_mode != TextServer.AUTOWRAP_OFF:
		var l := c as Label
		var font := l.get_theme_font("font")
		var fs := l.get_theme_font_size("font_size")
		if font == null:
			return 20.0
		return font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, maxf(w, 40.0), fs).y + 2.0
	if c is VBoxContainer:
		var sep := float(c.get_theme_constant("separation"))
		var tot := 0.0
		var cnt := 0
		for ch in c.get_children():
			if ch is Control and (ch as Control).visible:
				tot += _est_h(ch, w)
				cnt += 1
		return tot + sep * maxf(0.0, float(cnt - 1))
	if c is HBoxContainer:
		var fixed := 0.0
		var flex: Array = []
		for ch in c.get_children():
			if not (ch is Control) or not (ch as Control).visible:
				continue
			var cc := ch as Control
			if cc is Label and (cc as Label).autowrap_mode != TextServer.AUTOWRAP_OFF:
				flex.append(cc)
			else:
				fixed += cc.get_combined_minimum_size().x
		var rest := maxf(60.0, (w - fixed) / maxf(1.0, float(flex.size())))
		var hmax := c.get_combined_minimum_size().y if flex.is_empty() else 0.0
		for ch in c.get_children():
			if ch is Control and (ch as Control).visible:
				var cc := ch as Control
				hmax = maxf(hmax, _est_h(cc, rest) if flex.has(cc) else cc.get_combined_minimum_size().y)
		return hmax
	return c.get_combined_minimum_size().y

func _tab_title(key: String) -> String:
	for t in TABS:
		if t[0] == key:
			return t[1]
	return key

## A section heading inside a tab.
func _heading(txt: String) -> Label:
	var l := _make_label(txt, Color(0.95, 0.88, 0.65), 13)
	l.theme_type_variation = "Heading"
	prov_content_box.add_child(l)
	return l

## Keeps the small window above the strip in step with the build, shipyard
## and recruit buttons.
func _refresh_popup(d: Dictionary) -> void:
	var show_recruit: bool = main.army_ui != null and bool(main.army_ui.get("prov_show_recruit"))
	var name_txt: String = str(d.get("name", "Province"))
	if prov_show_build and bool(d.get("isPlayerOwned", false)):
		_open_popup("build", "Build in " + name_txt)
		_fill_build_menu(d, prov_popup_box)
	elif prov_show_shipbuild:
		_open_popup("ships", "Shipyard: " + name_txt)
		_fill_shipyard(d, prov_popup_box)
	elif show_recruit and bool(d.get("isPlayerOwned", false)):
		_open_popup("recruit", "Recruit in " + name_txt)
		var units_var: Variant = d.get("recruitUnits", [])
		var units: Array = units_var if units_var is Array else []
		main.army_ui.call("_build_recruit_unit_rows", prov_popup_box, units, int(d.get("provinceIndex", -1)))
	elif prov_popup_kind == "more" and prov_popup.visible:
		_clear_children(prov_popup_box)
		for o in prov_overflow:
			if is_instance_valid(o):
				prov_popup_box.add_child(o)
		prov_overflow.clear()
	else:
		prov_popup_kind = ""
		prov_popup.visible = false

func _add_kv_row(parent: VBoxContainer, label_txt: String, value_txt: String, tip_title: String = "", tip_body: String = "") -> HBoxContainer:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var l := _make_label(label_txt, Color(0.80, 0.75, 0.66), 13)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var v := _make_label(value_txt, Color(0.95, 0.92, 0.84), 13)
	row.add_child(v)
	if not tip_title.is_empty():
		bind_tip(row, tip_title, tip_body)
	return row

func _build_province_overview_tab(d: Dictionary) -> void:
	var is_mine: bool = bool(d.get("isPlayerOwned", false))
	var holder_name: String = str(d.get("holderName", "The crown"))
	var holder_idx: int = int(d.get("holderIndex", -1))
	var stance: String = str(d.get("holderStance", ""))
	var has_holder: bool = bool(d.get("hasHolder", false))

	var holder_row := HBoxContainer.new()
	holder_row.add_theme_constant_override("separation", 6)
	prov_content_box.add_child(holder_row)
	if has_holder and holder_idx >= 0:
		holder_row.add_child(_make_label("Held by:", Color(0.92, 0.88, 0.78), 13))
		var h_btn := Button.new()
		h_btn.text = holder_name + (" (%s)" % stance if not stance.is_empty() else "")
		h_btn.flat = true
		h_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		h_btn.add_theme_color_override("font_color", GezStyle.ink(Color(0.97, 0.88, 0.62)))
		h_btn.add_theme_font_size_override("font_size", GezStyle.fs(13))
		h_btn.pressed.connect(func() -> void:
			if main.court_ui != null:
				main._close_top_left_windows("court")
				main.court_ui.call("open_window", holder_idx)
		)
		holder_row.add_child(h_btn)
	else:
		var h_lbl := _make_label("Held by: " + holder_name + (" (%s)" % stance if not stance.is_empty() else ""), Color(0.92, 0.88, 0.78), 13)
		h_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		holder_row.add_child(h_lbl)

	if is_mine:
		if has_holder:
			var rev_btn := Button.new()
			rev_btn.text = "Revoke"
			rev_btn.tooltip_text = "Take the province back from its vassal holder"
			rev_btn.pressed.connect(func() -> void:
				if bool(_call_bridge("revokeSelectedProvince", [], false)):
					refresh_province()
			)
			holder_row.add_child(rev_btn)
		else:
			var cands: Array = d.get("grantCandidates", [])
			if not cands.is_empty():
				var grant_menu := MenuButton.new()
				grant_menu.text = "Grant..."
				grant_menu.flat = false
				var popup := grant_menu.get_popup()
				for idx in range(cands.size()):
					var c_item: Dictionary = cands[idx]
					popup.add_item(str(c_item.get("label", "Vassal")), int(c_item.get("characterIndex", 0)))
				popup.id_pressed.connect(func(char_id: int) -> void:
					if bool(_call_bridge("grantSelectedProvince", [char_id], false)):
						refresh_province()
				)
				holder_row.add_child(grant_menu)

	var prov_idx_here: int = int(d.get("provinceIndex", -1))
	if bool(d.get("isForeignOwner", false)) and prov_idx_here >= 0:
		var has_core: bool = bool(d.get("playerHasCore", false))
		var has_claim: bool = bool(d.get("playerHasClaim", false))
		var perm_claim: bool = bool(d.get("playerClaimPermanent", false))
		var claim_yrs: int = int(d.get("playerClaimYearsLeft", -1))
		var fab_id: int = int(d.get("fabricateMissionID", -1))
		var fab_phase: String = str(d.get("fabricateMissionPhase", ""))
		var fab_pct: int = int(d.get("fabricateMissionProgressPct", 0))
		var fab_days: int = int(d.get("fabricateMissionDaysLeft", 0))
		var can_recall_fab: bool = bool(d.get("canRecallFabricate", false))
		var can_fab: bool = bool(d.get("canFabricateClaim", false))
		var fab_reason: String = str(d.get("fabricateClaimReason", ""))
		var fab_months: int = int(d.get("fabricateClaimMonths", 12))

		var claim_row := HBoxContainer.new()
		claim_row.add_theme_constant_override("separation", 6)
		prov_content_box.add_child(claim_row)

		if has_core:
			var cl := _make_label("Claim: Your core province", Color(0.95, 0.85, 0.56), 13)
			cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			claim_row.add_child(cl)
		elif has_claim:
			var claim_txt: String = "Claim: Permanent" if perm_claim else "Claim: Fabricated (%d yr left)" % max(1, claim_yrs)
			var cl := _make_label(claim_txt, Color(0.95, 0.85, 0.56), 13)
			cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bind_tip(cl, "Territorial Claim", "Grants a Claim casus belli against the province's owner. Fabricated claims expire after 25 years; historical and event claims are permanent.")
			claim_row.add_child(cl)
		elif fab_id > 0:
			var status_txt: String = "Fabricating claim (%d%%)" % fab_pct
			if fab_phase == "traveling_out":
				status_txt = "Diplomat travelling (%dd)" % fab_days
			elif fab_phase == "returning":
				status_txt = "Diplomat returning (%dd)" % fab_days
			var fl := _make_label(status_txt, Color(0.95, 0.85, 0.56), 13)
			fl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			claim_row.add_child(fl)
			if can_recall_fab:
				var rec_btn := Button.new()
				rec_btn.text = "Recall"
				rec_btn.pressed.connect(func() -> void:
					if bool(_call_bridge("recallDiplomat", [fab_id], false)):
						refresh_province()
						if main.diplomacy_ui != null:
							main.diplomacy_ui.call("refresh_if_open")
				)
				claim_row.add_child(rec_btn)
		else:
			var fab_btn := Button.new()
			fab_btn.text = "Fabricate Claim (~%d mo)" % fab_months
			fab_btn.disabled = not can_fab
			fab_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if not can_fab and not fab_reason.is_empty():
				fab_btn.tooltip_text = fab_reason
			else:
				fab_btn.tooltip_text = "Send a diplomat to fabricate a 25-year territorial claim on this province."
			fab_btn.pressed.connect(func() -> void:
				if bool(_call_bridge("fabricateClaim", [prov_idx_here], false)):
					refresh_province()
					if main.diplomacy_ui != null:
						main.diplomacy_ui.call("refresh_if_open")
			)
			claim_row.add_child(fab_btn)

	_add_kv_row(prov_content_box, "Land", str(d.get("landText", "")), "Terrain & Geography", "Affects army combat width, movement speed, attacker terrain penalties and supply capacity.")
	var river_txt: String = str(d.get("riverBordersText", ""))
	if not river_txt.is_empty():
		_add_kv_row(prov_content_box, "River borders", river_txt, "River Crossings", "Attacking across a river inflicts a crossing penalty in land battles unless outmanoeuvred.")
	_append_holy_lines(d)
	_append_province_tech_section(prov_idx_here)
	_append_province_calamity_section(prov_idx_here)

	# Buildings: small cards, two to a row; effects and upkeep on hover
	if bool(d.get("fogged", false)):
		_heading("Buildings")
		prov_content_box.add_child(_make_label("Unknown: in fog of war", Color(0.70, 0.66, 0.58), 12))
		return
	_heading("Buildings  " + str(d.get("slotsText", "0 / 0 slots")))
	var built_details_var: Variant = d.get("builtBuildingDetails", [])
	var built_details: Array = built_details_var if built_details_var is Array else []
	if not built_details.is_empty():
		var grid: GridContainer = null
		for n in range(built_details.size()):
			var bd: Variant = built_details[n]
			if not (bd is Dictionary):
				continue
			if grid == null or grid.get_child_count() >= 2:
				grid = GridContainer.new()
				grid.columns = 2
				grid.add_theme_constant_override("h_separation", 6)
				prov_content_box.add_child(grid)
			var bdict: Dictionary = bd
			var bname: String = str(bdict.get("name", ""))
			var blvl: int = int(bdict.get("level", 1))
			var bmax: int = int(bdict.get("maxLevel", 3))
			var bup: String = str(bdict.get("upkeepText", ""))
			var beff: String = str(bdict.get("effectText", ""))
			var card := HBoxContainer.new()
			card.custom_minimum_size = Vector2((COL_W - 6.0) * 0.5, 0.0)
			card.add_theme_constant_override("separation", 4)
			var b_icon := GezStyle.building_icon(bname)
			if b_icon != null:
				card.add_child(GezStyle.icon_rect(b_icon, 26.0))
			var b_title := _make_label("%s %d/%d" % [bname, blvl, bmax], Color(0.94, 0.90, 0.80), 12)
			b_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_title.clip_text = true
			b_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			card.add_child(b_title)
			var tip := beff
			if not bup.is_empty():
				tip += ("\n" if not tip.is_empty() else "") + "Upkeep " + bup
			bind_tip(card, "%s (level %d of %d)" % [bname, blvl, bmax], tip)
			grid.add_child(card)
	else:
		var built_arr: Array = d.get("builtBuildings", [])
		if built_arr.is_empty():
			prov_content_box.add_child(_make_label("None built", Color(0.70, 0.66, 0.58), 12))
		else:
			var built_lbl := _make_label(", ".join(PackedStringArray(built_arr)), Color(0.94, 0.90, 0.80), 12)
			built_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			prov_content_box.add_child(built_lbl)

	var constructions: Array = d.get("constructions", [])
	for con in constructions:
		if con is Dictionary:
			var cname: String = str(con.get("name", ""))
			var clvl: int = int(con.get("level", 1))
			var cmo: int = int(con.get("monthsLeft", 0))
			var ctot: int = int(con.get("totalMonths", cmo))
			var cprog: float = float(con.get("progress", 0.0)) * 100.0
			var c_row := VBoxContainer.new()
			c_row.add_theme_constant_override("separation", 2)
			c_row.add_child(_make_label("Building %s Lv %d (%d%% · %d/%d mo left)" % [cname, clvl, int(round(cprog)), cmo, ctot], Color(0.96, 0.84, 0.42), 12))
			var c_bar := ProgressBar.new()
			c_bar.min_value = 0.0
			c_bar.max_value = 100.0
			c_bar.value = clampf(cprog, 0.0, 100.0)
			c_bar.show_percentage = false
			c_bar.custom_minimum_size = Vector2(0.0, 8.0)
			c_row.add_child(c_bar)
			prov_content_box.add_child(c_row)

	if is_mine:
		var build_btn := Button.new()
		build_btn.text = "Build..."
		build_btn.tooltip_text = "Choose a building to build or upgrade here"
		build_btn.pressed.connect(func() -> void:
			_close_popup()
			prov_show_build = true
			refresh_province()
		)
		prov_content_box.add_child(build_btn)

## The build menu, in the small window above the strip.
func _fill_build_menu(d: Dictionary, box: VBoxContainer) -> void:
	var cat_row := HBoxContainer.new()
	cat_row.add_theme_constant_override("separation", 4)
	box.add_child(cat_row)
	var cats: Array = d.get("buildCategories", [])
	for cat in cats:
		if cat is Dictionary:
			var ck: String = str(cat.get("key", ""))
			var ct: String = str(cat.get("title", ck))
			var cbtn := Button.new()
			cbtn.text = ct
			cbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if ck == prov_build_category:
				cbtn.modulate = Color(1.0, 0.88, 0.40)
			var cat_key := ck
			cbtn.pressed.connect(func() -> void:
				prov_build_category = cat_key
				refresh_province()
			)
			cat_row.add_child(cbtn)

	var options: Array = d.get("buildableOptions", [])
	for opt in options:
		if not (opt is Dictionary):
			continue
		if str(opt.get("category", "")) != prov_build_category:
			continue
		var t_idx: int = int(opt.get("typeIndex", -1))
		var b_name: String = str(opt.get("name", ""))
		var base_name: String = str(opt.get("baseName", b_name))
		var cur_lvl: int = int(opt.get("currentLevel", 0))
		var max_lvl: int = int(opt.get("maxLevel", 3))
		var next_lvl: int = int(opt.get("level", 1))
		var b_cost: int = int(opt.get("cost", 0))
		var b_ducats_base: int = int(opt.get("ducatsBase", b_cost))
		var b_months: int = int(opt.get("months", 0))
		var mats_txt: String = str(opt.get("materialsText", "None"))
		var can_build: bool = bool(opt.get("canBuild", false))
		var is_applicable: bool = bool(opt.get("isApplicable", true))
		var refusal: String = str(opt.get("refusalReason", ""))
		var effect: String = str(opt.get("effectText", ""))

		var card := VBoxContainer.new()
		card.add_theme_constant_override("separation", 2)
		box.add_child(card)

		var hdr := HBoxContainer.new()
		hdr.add_theme_constant_override("separation", 6)
		card.add_child(hdr)

		var lvl_str := "Lv %d/%d" % [cur_lvl, max_lvl] if cur_lvl >= max_lvl else "Lv %d → %d/%d" % [cur_lvl, next_lvl, max_lvl]
		var title_col := Color(0.95, 0.92, 0.84) if (can_build or is_applicable) else Color(0.62, 0.58, 0.52)
		var opt_icon := GezStyle.building_icon(base_name)
		if opt_icon != null:
			var oi := GezStyle.icon_rect(opt_icon, 40.0)
			if not (can_build or is_applicable):
				oi.modulate = Color(1, 1, 1, 0.5)
			hdr.add_child(oi)
		var title_lbl := _make_label("%s (%s)" % [base_name, lvl_str], title_col, 12)
		title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hdr.add_child(title_lbl)

		var b_btn := Button.new()
		b_btn.text = "%dd · %d mo" % [b_cost, b_months]
		b_btn.disabled = not can_build
		b_btn.tooltip_text = refusal if not refusal.is_empty() else ("Build " + b_name)
		var build_idx := t_idx
		b_btn.pressed.connect(func() -> void:
			if bool(_call_bridge("buildInSelectedProvince", [build_idx], false)):
				main.play_sfx("building_finished")
				main._after_economy_action()
		)
		hdr.add_child(b_btn)

		var cost_txt := "Cost: %dd (base %dd) · Goods: %s" % [b_cost, b_ducats_base, mats_txt]
		var cost_lbl := _make_label(cost_txt, Color(0.82, 0.78, 0.70), 11)
		cost_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.add_child(cost_lbl)

		if not effect.is_empty():
			var eff_lbl := _make_label(effect, Color(0.72, 0.78, 0.68), 11)
			eff_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			card.add_child(eff_lbl)

		if not can_build and not refusal.is_empty():
			var ref_col := Color(0.95, 0.44, 0.38) if is_applicable else Color(0.70, 0.55, 0.50)
			var ref_lbl := _make_label(refusal, ref_col, 11)
			ref_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			card.add_child(ref_lbl)

		card.add_child(HSeparator.new())

func _build_province_economy_tab(d: Dictionary) -> void:
	var hdr := HBoxContainer.new()
	prov_content_box.add_child(hdr)

	var m_idx: int = int(d.get("marketIndex", -1))
	var m_name: String = str(d.get("marketName", ""))
	if m_idx >= 0 and not m_name.is_empty():
		var m_btn := Button.new()
		m_btn.text = "%s market" % m_name
		m_btn.tooltip_text = "Show prices, supply and demand in this market"
		var market_id := m_idx
		m_btn.pressed.connect(func() -> void: main._open_market_panel(market_id))
		m_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hdr.add_child(m_btn)
	_heading("Goods made here")

	var goods: Array = d.get("goodsProduced", [])
	for g in goods:
		if not (g is Dictionary):
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		prov_content_box.add_child(row)

		var g_icon := GezStyle.good_icon(str(g.get("name", "")))
		if g_icon != null:
			row.add_child(GezStyle.icon_rect(g_icon, 24.0))
		else:
			var swatch := ColorRect.new()
			swatch.custom_minimum_size = Vector2(10.0, 10.0)
			swatch.color = Color(
				float(int(g.get("colorR", 180))) / 255.0,
				float(int(g.get("colorG", 180))) / 255.0,
				float(int(g.get("colorB", 180))) / 255.0
			)
			row.add_child(swatch)

		var g_name := str(g.get("name", "")) + (" [Workshop]" if bool(g.get("isWorkshop", false)) else "")
		var n_lbl := _make_label(g_name, Color(0.94, 0.90, 0.82), 12)
		n_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(n_lbl)

		row.add_child(_make_label(str(g.get("amountText", "")), Color(0.76, 0.72, 0.64), 12))
		var v_lbl := _make_label(str(g.get("valueText", "")), Color(0.96, 0.86, 0.52), 12)
		v_lbl.custom_minimum_size = Vector2(44.0, 0.0)
		v_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(v_lbl)

	prov_content_box.add_child(HSeparator.new())
	_add_kv_row(prov_content_box, "Worth", str(d.get("worthText", "")), "Total Monthly Value", "Estimated combined market value of all goods produced in this province.")

	var sats: Array = d.get("classSatisfactions", [])
	if not sats.is_empty():
		var sat_row := HBoxContainer.new()
		sat_row.add_theme_constant_override("separation", 10)
		prov_content_box.add_child(sat_row)
		for s in sats:
			if s is Dictionary:
				var col := VBoxContainer.new()
				col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				bind_tip(col, "%s Needs Met" % str(s.get("name", "Estate")), "Share of monthly consumer and luxury goods available in the local market.")
				sat_row.add_child(col)
				col.add_child(_make_label(str(s.get("percentText", "")), Color(0.95, 0.92, 0.84), 12))
				col.add_child(_make_label(str(s.get("name", "")), Color(0.75, 0.70, 0.62), 11))

func _build_province_people_tab(d: Dictionary) -> void:
	var hdr := HBoxContainer.new()
	prov_content_box.add_child(hdr)
	var p_lbl := _make_label(str(d.get("peopleTitle", "People")), Color(0.96, 0.90, 0.72), 14)
	p_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(p_lbl)

	var btn_prov := Button.new()
	btn_prov.text = "Province"
	btn_prov.modulate = Color(1.0, 0.88, 0.40) if not prov_people_show_state else Color(0.85, 0.85, 0.85)
	btn_prov.pressed.connect(func() -> void:
		prov_people_show_state = false
		refresh_province()
	)
	hdr.add_child(btn_prov)

	var btn_state := Button.new()
	btn_state.text = "State"
	btn_state.modulate = Color(1.0, 0.88, 0.40) if prov_people_show_state else Color(0.85, 0.85, 0.85)
	btn_state.pressed.connect(func() -> void:
		prov_people_show_state = true
		refresh_province()
	)
	hdr.add_child(btn_state)

	_heading("Cultures")
	var cultures: Array = d.get("cultures", [])
	for c_item in _top_with_rest(cultures, 5, "other cultures"):
		if c_item is Dictionary:
			var cname: String = str(c_item.get("name", ""))
			var speaks: String = str(c_item.get("speaksText", ""))
			var label_txt: String = ("%s · %s" % [cname, speaks]) if not speaks.is_empty() else cname
			var lang_tip: String = str(c_item.get("languageTip", ""))
			_add_kv_row(prov_content_box, label_txt, str(c_item.get("percentText", "")), cname if not lang_tip.is_empty() else "", lang_tip)

	_heading("Religions")
	var religions: Array = d.get("religions", [])
	for r_item in _top_with_rest(religions, 4, "other faiths"):
		if r_item is Dictionary:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			prov_content_box.add_child(row)
			var swatch := ColorRect.new()
			swatch.custom_minimum_size = Vector2(10.0, 10.0)
			swatch.color = Color(
				float(int(r_item.get("colorR", 180))) / 255.0,
				float(int(r_item.get("colorG", 180))) / 255.0,
				float(int(r_item.get("colorB", 180))) / 255.0
			)
			row.add_child(swatch)
			var rl := _make_label(str(r_item.get("name", "")), Color(0.94, 0.90, 0.82), 12)
			rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(rl)
			row.add_child(_make_label(str(r_item.get("percentText", "")), Color(0.95, 0.92, 0.84), 12))

	var classes: Array = d.get("classes", [])
	if not classes.is_empty():
		_heading("Classes")
		var cls_row := HBoxContainer.new()
		cls_row.add_theme_constant_override("separation", 8)
		prov_content_box.add_child(cls_row)
		for cl in classes:
			if cl is Dictionary:
				var col := VBoxContainer.new()
				col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				cls_row.add_child(col)
				col.add_child(_make_label(str(cl.get("percentText", "")), Color(0.95, 0.92, 0.84), 12))
				col.add_child(_make_label(str(cl.get("name", "")), Color(0.75, 0.70, 0.62), 11))

	var sufi_txt: String = str(d.get("sufiText", ""))
	if not sufi_txt.is_empty():
		var s_lbl := _make_label(sufi_txt, Color(0.82, 0.78, 0.68), 12)
		s_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		prov_content_box.add_child(s_lbl)

	if not prov_people_show_state:
		_heading("Faith & culture")
		var p_idx: int = int(d.get("provinceIndex", -1))
		var is_mine: bool = bool(d.get("isPlayerOwned", false))
		var conv_rate := str(d.get("monthlyConversionRateText", "—"))
		_add_kv_row(
			prov_content_box,
			"Conversion",
			"%s (%s)" % [str(d.get("conversionText", "100%")), conv_rate],
			"Religious Conversion",
			"Share of the population following your state faith, and current monthly missionary conversion rate."
		)
		_add_kv_row(
			prov_content_box,
			"Assimilation",
			str(d.get("assimilationText", "100%")),
			"Cultural Assimilation",
			str(d.get("assimilationTip", "Share belonging to an accepted or primary culture of the realm."))
		)
		_add_kv_row(prov_content_box, "Religious Unrest", str(d.get("religiousUnrestText", "0.0")), "Religious Tension", "Local unrest contributed by unaccepted faiths in the province.")
		_add_kv_row(
			prov_content_box,
			"Migration / Devast.",
			"%s · Devast %s" % [str(d.get("netMigrationText", "+0")), str(d.get("devastationText", "0%"))],
			"Population Migration & Devastation",
			"Net monthly migration from war/plague/famine and current physical devastation reducing local output."
		)


		if is_mine and p_idx >= 0:
			var has_miss := bool(d.get("hasMissionary", false))
			if has_miss:
				var rec_btn := Button.new()
				rec_btn.text = "Recall Missionary"
				rec_btn.pressed.connect(func() -> void:
					_call_bridge("recallMissionary", [p_idx], false)
					refresh_province()
					main._refresh_top_bar()
					main._refresh_faith_overlay()
					if main.religion_ui != null:
						main.religion_ui.call("refresh_if_open")
				)
				prov_content_box.add_child(rec_btn)
			else:
				var send_btn := Button.new()
				send_btn.text = "Send Missionary (0.5/mo)"
				send_btn.disabled = not bool(d.get("canSendMissionary", false))
				send_btn.tooltip_text = str(d.get("missionaryRefusal", ""))
				send_btn.pressed.connect(func() -> void:
					_call_bridge("sendMissionary", [p_idx], {})
					refresh_province()
					main._refresh_top_bar()
					main._refresh_faith_overlay()
					if main.religion_ui != null:
						main.religion_ui.call("refresh_if_open")
				)
				prov_content_box.add_child(send_btn)

## Military tab: soldiers from here, levies and recruiting, the fortress
## and any siege, the port and its ships.
func _build_province_military_tab(d: Dictionary) -> void:
	if bool(d.get("fogged", false)):
		var f_lbl := _make_label("In fog of war: troops, garrison and ships here are unknown. Move an army or fleet nearby, or ally with a neighbour, to see.", Color(0.78, 0.74, 0.66), 12)
		f_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		prov_content_box.add_child(f_lbl)
		return
	_add_kv_row(prov_content_box, "In service", str(d.get("militaryServiceText", "None")), "Soldiers & Sailors from Here", str(d.get("militaryServiceTip", "")))
	if main.army_ui != null:
		main.army_ui.call("append_province_military_sections", prov_content_box, d)
	_append_province_docks_section(d)
	if prov_content_box.get_child_count() <= 1:
		prov_content_box.add_child(_make_label("No fort, port or levies here.", Color(0.70, 0.66, 0.58), 12))

## Holy sites and the Centre of Reformation (Overview tab).
func _append_holy_lines(d: Dictionary) -> void:
	var hs_list: Array = d.get("holySites", [])
	for hs_v in hs_list:
		if hs_v is Dictionary:
			var hs: Dictionary = hs_v
			var hl := _make_label(
				"Holy Site: %s (%s)" % [str(hs.get("name", "")), str(hs.get("religions", ""))],
				Color(0.95, 0.84, 0.42),
				12
			)
			hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			prov_content_box.add_child(hl)
	var rc_v: Variant = d.get("reformationCentre", {})
	if rc_v is Dictionary and bool((rc_v as Dictionary).get("exists", false)):
		var rc := rc_v as Dictionary
		prov_content_box.add_child(_make_label(
			"Centre of Reformation: %s (%d)" % [str(rc.get("religion", "")), int(rc.get("foundedYear", 0))],
			Color(0.98, 0.68, 0.42),
			12
		))

## The first `keep` entries of a list of {name, percentText}; the rest are
## folded into one "N other ..." entry whose hover lists them.
func _top_with_rest(items: Array, keep: int, rest_name: String) -> Array:
	if items.size() <= keep + 1:
		return items
	var out: Array = items.slice(0, keep)
	var names: PackedStringArray = PackedStringArray()
	for it in items.slice(keep):
		if it is Dictionary:
			names.append("%s %s" % [str((it as Dictionary).get("name", "")), str((it as Dictionary).get("percentText", ""))])
	out.append({"name": "%d %s" % [names.size(), rest_name], "percentText": "", "languageTip": "\n".join(names), "colorR": 120, "colorG": 110, "colorB": 100})
	return out

# Phase 12: plague, immunity, famine, unrest with its causes and rebel progress.
func _append_province_calamity_section(p_idx: int) -> void:
	if p_idx < 0:
		return
	var c_v: Variant = _call_bridge("getProvinceCalamityDetails", [p_idx], {})
	var c: Dictionary = c_v if c_v is Dictionary else {}
	if not bool(c.get("hasProvince", false)):
		return
	var mine: bool = bool(c.get("isPlayerOwned", false))
	_heading("Health & harvest")

	var outbreaks: Array = c.get("outbreaks", [])
	for o_v in outbreaks:
		if o_v is Dictionary:
			var o_lbl := _make_label(str((o_v as Dictionary).get("text", "")), Color(0.98, 0.50, 0.44), 12)
			o_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			prov_content_box.add_child(o_lbl)
	var plague_dead: String = str(c.get("plagueDeathsText", ""))
	if not plague_dead.is_empty():
		_add_kv_row(prov_content_box, "Died of sickness (month)", plague_dead)
	if outbreaks.is_empty():
		_add_kv_row(prov_content_box, "Sickness", "None")
	var immunities: Array = c.get("immunities", [])
	if not immunities.is_empty():
		var parts: PackedStringArray = PackedStringArray()
		for i_v in immunities:
			if i_v is Dictionary:
				parts.append("%s %s" % [str((i_v as Dictionary).get("name", "")), str((i_v as Dictionary).get("text", ""))])
		_add_kv_row(prov_content_box, "Immune", ", ".join(parts))

	var famine: float = float(c.get("famine", 0.0))
	_add_kv_row(prov_content_box, "Harvest / Crop", "%s · %s" % [str(c.get("harvestText", "100%")), str(c.get("cropText", "100%"))])
	if famine >= 0.05:
		var fam_txt: String = "Famine %s" % str(c.get("famineText", "0%"))
		var starved: String = str(c.get("famineDeathsText", ""))
		if not starved.is_empty():
			fam_txt += " · %s starved this month" % starved
		prov_content_box.add_child(_make_label(fam_txt, Color(0.96, 0.72, 0.36), 12))
	var quake_txt: String = str(c.get("lastQuakeText", ""))
	if not quake_txt.is_empty():
		var q_lbl := _make_label("Last earthquake: %s" % quake_txt, Color(0.80, 0.70, 0.56), 11)
		q_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		prov_content_box.add_child(q_lbl)

	if mine:
		var measures := HBoxContainer.new()
		measures.add_theme_constant_override("separation", 6)
		prov_content_box.add_child(measures)
		if bool(c.get("isPort", false)):
			var q_on: bool = bool(c.get("isQuarantined", false))
			var q_btn := Button.new()
			q_btn.text = "Lift Quarantine" if q_on else "Port Quarantine (%s/mo)" % str(c.get("quarantineCostText", "1"))
			q_btn.disabled = not bool(c.get("canQuarantine", false))
			q_btn.tooltip_text = "Ships wait offshore: far less plague arrives or leaves by sea, but the province pays 15% less tax and its market's sea trade is halved. %s" % str(c.get("quarantineRefusal", ""))
			q_btn.pressed.connect(func() -> void:
				_call_bridge("setProvinceQuarantine", [p_idx, not q_on], {})
				_after_calamity_action()
			)
			measures.add_child(q_btn)
		var c_on: bool = bool(c.get("isCordoned", false))
		var c_btn := Button.new()
		c_btn.text = "Lift Cordon" if c_on else "Cordon (%s/mo)" % str(c.get("cordonCostText", "1"))
		c_btn.disabled = not bool(c.get("canCordon", false))
		c_btn.tooltip_text = "Guards close the roads: far less plague crosses by land and nobody flees, but the province pays 10% less tax and armies march half as slow again. %s" % str(c.get("cordonRefusal", ""))
		c_btn.pressed.connect(func() -> void:
			_call_bridge("setProvinceCordon", [p_idx, not c_on], {})
			_after_calamity_action()
		)
		measures.add_child(c_btn)

	_heading("Unrest")
	var unrest: float = float(c.get("unrest", 0.0))
	var u_col: Color = Color(0.96, 0.42, 0.38) if unrest >= 40.0 else (Color(0.96, 0.78, 0.40) if unrest >= 20.0 else Color(0.84, 0.78, 0.66))
	var u_lbl := _make_label("Unrest %s / 100" % str(c.get("unrestText", "0")), u_col, 12)
	bind_breakdown(u_lbl, func() -> Variant: return _call_bridge("getUnrestBreakdown", [p_idx], {}), "Province Unrest Breakdown")
	prov_content_box.add_child(u_lbl)
	var causes: Array = c.get("unrestCauses", [])
	for u_v in causes:
		if u_v is Dictionary:
			var u_row := _add_kv_row(prov_content_box, "  " + str((u_v as Dictionary).get("name", "")), str((u_v as Dictionary).get("text", "")))
			bind_breakdown(u_row, func() -> Variant: return _call_bridge("getUnrestBreakdown", [p_idx], {}), "Province Unrest Breakdown")
	var rebels: Array = c.get("rebels", [])
	for r_v in rebels:
		if r_v is Dictionary:
			var r_btn := Button.new()
			r_btn.text = str((r_v as Dictionary).get("text", "Rebels"))
			r_btn.flat = true
			r_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			r_btn.add_theme_color_override("font_color", GezStyle.ink(Color(0.98, 0.62, 0.50)))
			r_btn.tooltip_text = "Open the Unrest & Rebels window"
			r_btn.pressed.connect(Callable(main, "_open_rebels_window"))
			prov_content_box.add_child(r_btn)

func _after_calamity_action() -> void:
	refresh_province()
	main._refresh_top_bar()
	main._refresh_styles_and_country_labels()
	main._refresh_faith_overlay()

func _append_province_tech_section(p_idx: int) -> void:
	if p_idx < 0:
		return
	var t_v: Variant = _call_bridge("getProvinceTechDetails", [p_idx], {})
	var t: Dictionary = t_v if t_v is Dictionary else {}
	if not bool(t.get("hasProvince", false)):
		return
	var insts: Array = t.get("institutions", [])
	if insts.is_empty():
		return
	_heading("Institutions")
	for i_v in insts:
		if not (i_v is Dictionary):
			continue
		var inst: Dictionary = i_v
		var pct_txt: String = str(inst.get("percentText", ""))
		if bool(inst.get("isOrigin", false)):
			pct_txt += " (Origin)"
		elif bool(inst.get("ownerEmbraced", false)):
			pct_txt += " (Embraced)"
		_add_kv_row(prov_content_box, str(inst.get("name", "")), pct_txt)

func _append_province_docks_section(d: Dictionary) -> void:
	var has_docks: bool = bool(d.get("hasDocks", false))
	var blockaded: bool = bool(d.get("isPortBlockaded", false))
	var ship_jobs_v: Variant = d.get("shipConstructions", [])
	var ship_jobs: Array = ship_jobs_v if ship_jobs_v is Array else []
	var stationed_v: Variant = d.get("stationedFleets", [])
	var stationed: Array = stationed_v if stationed_v is Array else []
	if not has_docks and not blockaded and ship_jobs.is_empty() and stationed.is_empty():
		return

	_heading("Port")
	if blockaded:
		prov_content_box.add_child(_make_label("PORT BLOCKADED BY ENEMY FLEET", Color(0.96, 0.42, 0.38), 12))

	for sf_v in stationed:
		if sf_v is Dictionary:
			var sf: Dictionary = sf_v
			var fid: int = int(sf.get("fleetId", -1))
			var f_btn := Button.new()
			f_btn.text = "Fleet: %s (%s · %d ships)" % [str(sf.get("name", "Fleet")), str(sf.get("ownerTag", "")), int(sf.get("ships", 0))]
			f_btn.pressed.connect(func() -> void:
				_call_bridge("clearSelectedArmy", [])
				_call_bridge("selectFleet", [fid], false)
				main._after_fleet_action()
			)
			prov_content_box.add_child(f_btn)

	if not has_docks:
		return

	var dock_cap: int = int(d.get("dockCapacity", 1))
	_add_kv_row(prov_content_box, "Docks", "Level %d (Shipyard Ready)" % dock_cap)
	for job_v in ship_jobs:
		if job_v is Dictionary:
			var job: Dictionary = job_v
			_add_kv_row(prov_content_box, "Building " + str(job.get("shipName", "Ship")), "%d / %d mo" % [int(job.get("monthsLeft", 0)), int(job.get("monthsTotal", 0))])

	var buildable_v: Variant = d.get("buildableShips", [])
	var buildable: Array = buildable_v if buildable_v is Array else []
	if not buildable.is_empty():
		var ship_btn := Button.new()
		ship_btn.text = "Build Ships..."
		ship_btn.pressed.connect(func() -> void:
			_close_popup()
			prov_show_shipbuild = true
			refresh_province()
		)
		prov_content_box.add_child(ship_btn)

## The shipyard, in the small window above the strip.
func _fill_shipyard(d: Dictionary, box: VBoxContainer) -> void:
	var buildable_v: Variant = d.get("buildableShips", [])
	var buildable: Array = buildable_v if buildable_v is Array else []
	if buildable.is_empty():
		box.add_child(_make_label("No ships can be built here.", Color(0.80, 0.75, 0.66), 12))
	for sh_v in buildable:
		if not (sh_v is Dictionary):
			continue
		var sh: Dictionary = sh_v
		var st_idx: int = int(sh.get("shipTypeIndex", -1))
		var can_b: bool = bool(sh.get("canBuild", false))
		var sbtn := Button.new()
		sbtn.text = "%s (%s) · %dd · %d sailors · %dmo" % [
			str(sh.get("name", "Ship")),
			str(sh.get("shipClass", "")),
			int(sh.get("cost", 0)),
			int(sh.get("sailorsCost", 0)),
			int(sh.get("months", 0))
		]
		sbtn.tooltip_text = ("Goods: " + str(sh.get("materialsText", "None"))) if can_b else str(sh.get("refusalReason", "Cannot build"))
		sbtn.disabled = not can_b
		sbtn.pressed.connect(func() -> void:
			if bool(_call_bridge("buildShipInSelectedProvince", [st_idx], false)):
				main.play_sfx("building_finished")
				main._after_fleet_action()
		)
		box.add_child(sbtn)

func refresh_sea() -> void:
	var d: Dictionary = _call_bridge("getSelectedSeaDetails", [], {})
	if not bool(d.get("hasSelection", false)):
		sea_panel.visible = false
		return
	province_panel.visible = false
	if prov_popup != null:
		prov_popup.visible = false
	sea_panel.visible = true
	var title: String = str(d.get("name", "Sea Zone"))
	if bool(d.get("isInland", false)):
		title += " (Inland)"
	sea_title_label.text = title
	var extra_lines: PackedStringArray = []
	var battle_txt: String = str(d.get("activeBattleText", ""))
	if not battle_txt.is_empty():
		extra_lines.append("NAVAL BATTLE: " + battle_txt)
	var fleets_v: Variant = d.get("fleets", [])
	var fleets_arr: Array = fleets_v if fleets_v is Array else []
	if not fleets_arr.is_empty():
		var fnames: PackedStringArray = []
		for fv in fleets_arr:
			if fv is Dictionary:
				var fdict: Dictionary = fv
				fnames.append("%s %s (%d)" % [str(fdict.get("ownerTag", "")), str(fdict.get("name", "")), int(fdict.get("ships", 0))])
		extra_lines.append("Fleets: " + ", ".join(fnames))
	var nb_str: String = str(d.get("neighborsText", ""))
	if not extra_lines.is_empty():
		sea_neighbors_label.text = nb_str + "\n" + "\n".join(extra_lines)
	else:
		sea_neighbors_label.text = nb_str
	sea_coast_title_label.text = "Coast (%d provinces)" % int(d.get("coastCount", 0))
	sea_coast_label.text = str(d.get("coastText", ""))

## The strip stops short of the market window when that is open (it sits at
## the bottom right), and of the zoom buttons otherwise.
func _process(_delta: float) -> void:
	if province_panel == null or not province_panel.visible or main == null:
		if prov_popup != null and prov_popup.visible:
			prov_popup.visible = false
		return
	var want := _wanted_offset_right()
	if not is_equal_approx(province_panel.offset_right, want):
		province_panel.offset_right = want

## Right edge of the strip: short of the market window when it is open,
## of the zoom and map-mode buttons otherwise.
func _wanted_offset_right() -> float:
	if main != null:
		var mp: Variant = main.get("market_panel")
		if mp is Control and (mp as Control).visible:
			return (mp as Control).offset_left - 12.0
	return -92.0
