extends PanelContainer

# Phase 21: Mission Tree window (owner's pick B, docs/DESIGN.md & docs/mockups/missions_B.jpg).
# Left: 5-column scrollable tree with 16:9 cards, wax seals, progress bars, gold arrows, and OR discs.
# Right: chosen mission's page with large painting, banner, requirements, rewards, fork warning, and Complete button.

const PIC_W := 104.0
const PIC_H := 59.0
const ROW_STEP := 162.0
const HEADER_H := 38.0
const PAD_X := 14.0
const PAD_TOP := 8.0

var main: Control = null
var _data: Dictionary = {}
var _signature: String = ""
var _selected_key: String = ""
var _poll_accum: float = 0.0
var _just_opened: bool = false

var _title_label: Label
var _summary_label: Label
var _tree_scroll: ScrollContainer
var _tree_canvas: Control
var _page_card: PanelContainer
var _page_scroll: ScrollContainer
var _page_pic_frame: PanelContainer
var _page_pic: TextureRect
var _page_qmark: Label
var _page_banner: Label
var _page_status: Label
var _page_desc: Label
var _page_req_box: VBoxContainer
var _page_rew_box: VBoxContainer
var _page_warn_panel: PanelContainer
var _page_warn_label: Label
var _page_btn: Button

var _card_rects: Dictionary = {} # key -> { "pic": Rect2, "box": Rect2, "mission": Dictionary }
var _missions_by_key: Dictionary = {}
var _col_step: float = 118.0
var _canvas_w: float = 600.0


class _TreeBackdrop extends Control:
	var panel_ref: PanelContainer = null

	func _draw() -> void:
		if panel_ref != null:
			panel_ref.call("_draw_tree_backdrop", self)


func setup(host: Control) -> void:
	main = host
	name = "MissionsWindow"
	visible = false
	_build_ui()
	_layout_window()
	if main.get_viewport() != null:
		main.get_viewport().size_changed.connect(_layout_window)


func _layout_window() -> void:
	if main == null or main.get_viewport() == null:
		return
	var vp := main.get_viewport().get_visible_rect().size
	var parent_ctrl := get_parent() as Control
	var p_left := parent_ctrl.offset_left if parent_ctrl != null else 70.0
	var p_top := parent_ctrl.offset_top if parent_ctrl != null else 6.0
	var left_pad := 8.0
	var top_pad := 62.0
	var outliner_w := 314.0
	var win_w := maxf(740.0, vp.x - p_left - left_pad - outliner_w)
	var win_h := maxf(520.0, vp.y - p_top - top_pad - 10.0)
	position = Vector2(left_pad, top_pad)
	size = Vector2(win_w, win_h)
	var page_w := 352.0 if vp.x >= 1380.0 else 304.0
	var pic_h := 162.0 if vp.x >= 1380.0 else 134.0
	if _page_card != null:
		_page_card.custom_minimum_size = Vector2(page_w, 0.0)
	if _page_pic_frame != null:
		_page_pic_frame.custom_minimum_size = Vector2(0.0, pic_h + 6.0)
	if _page_pic != null and _page_pic.get_parent() is Control:
		(_page_pic.get_parent() as Control).custom_minimum_size = Vector2(0.0, pic_h)
	var tree_w := maxf(520.0, win_w - page_w - 64.0)
	_canvas_w = tree_w
	_col_step = (tree_w - PAD_X * 2.0) / 5.0
	if visible and not _data.is_empty():
		_rebuild_tree()


func _build_ui() -> void:
	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 6)
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(root_vbox)

	# Title bar
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	root_vbox.add_child(hdr)

	_title_label = GezStyle.title("Missions")
	hdr.add_child(_title_label)
	hdr.add_child(GezStyle.close_button(func() -> void:
		visible = false
		if main != null and main.has_method("_on_missions_closed"):
			main.call("_on_missions_closed")
	))

	# Summary line
	_summary_label = Label.new()
	_summary_label.text = "0 of 0 done"
	_summary_label.add_theme_font_size_override("font_size", GezStyle.fs(14))
	_summary_label.add_theme_color_override("font_color", GezTheme.INK)
	root_vbox.add_child(_summary_label)

	# Body split: left tree, right page card
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(body)

	# Left: vertical-only ScrollContainer
	_tree_scroll = ScrollContainer.new()
	_tree_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tree_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_tree_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tree_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_tree_scroll)

	_tree_canvas = _TreeBackdrop.new()
	_tree_canvas.panel_ref = self
	_tree_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tree_canvas.mouse_filter = Control.MOUSE_FILTER_PASS
	_tree_scroll.add_child(_tree_canvas)

	# Right: mission page Card
	_page_card = PanelContainer.new()
	_page_card.theme_type_variation = "Card"
	_page_card.custom_minimum_size = Vector2(356.0, 0.0)
	_page_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_page_card)

	var page_outer := VBoxContainer.new()
	page_outer.add_theme_constant_override("separation", 8)
	page_outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page_card.add_child(page_outer)

	_page_scroll = ScrollContainer.new()
	_page_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_page_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page_outer.add_child(_page_scroll)

	var page_vbox := VBoxContainer.new()
	page_vbox.add_theme_constant_override("separation", 5)
	page_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page_scroll.add_child(page_vbox)

	# Big 16:9 painting in gold frame
	_page_pic_frame = _make_gold_frame(0.0, 180.0)
	_page_pic_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_vbox.add_child(_page_pic_frame)

	var page_pic_wrap := Control.new()
	page_pic_wrap.custom_minimum_size = Vector2(0.0, 174.0)
	page_pic_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_pic_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page_pic_frame.add_child(page_pic_wrap)

	_page_pic = TextureRect.new()
	_page_pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	_page_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_page_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	page_pic_wrap.add_child(_page_pic)

	_page_qmark = _make_placeholder_qmark(74)
	page_pic_wrap.add_child(_page_qmark)

	# Red banner with mission name
	_page_banner = GezStyle.title("Mission")
	page_vbox.add_child(_page_banner)

	# Italic column + state line
	_page_status = Label.new()
	_page_status.add_theme_font_size_override("font_size", GezStyle.fs(13))
	_page_status.add_theme_color_override("font_color", GezTheme.INK_SOFT)
	page_vbox.add_child(_page_status)

	# Description
	_page_desc = Label.new()
	_page_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_page_desc.add_theme_font_size_override("font_size", GezStyle.fs(14))
	_page_desc.add_theme_color_override("font_color", GezTheme.INK)
	page_vbox.add_child(_page_desc)

	# REQUIREMENTS section
	var req_hdr := Label.new()
	req_hdr.text = "REQUIREMENTS"
	GezStyle.as_heading(req_hdr)
	page_vbox.add_child(req_hdr)

	_page_req_box = VBoxContainer.new()
	_page_req_box.add_theme_constant_override("separation", 4)
	page_vbox.add_child(_page_req_box)

	# REWARDS section
	var rew_hdr := Label.new()
	rew_hdr.text = "REWARDS"
	GezStyle.as_heading(rew_hdr)
	page_vbox.add_child(rew_hdr)

	_page_rew_box = VBoxContainer.new()
	_page_rew_box.add_theme_constant_override("separation", 3)
	page_vbox.add_child(_page_rew_box)

	# Fork Warning strip
	_page_warn_panel = PanelContainer.new()
	_page_warn_panel.theme_type_variation = "Warning"
	_page_warn_panel.visible = false
	page_vbox.add_child(_page_warn_panel)

	_page_warn_label = Label.new()
	_page_warn_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_page_warn_label.add_theme_font_size_override("font_size", GezStyle.fs(12))
	_page_warn_label.add_theme_color_override("font_color", Color("#F4E4C1"))
	_page_warn_panel.add_child(_page_warn_label)

	# Bottom Complete Mission button
	_page_btn = Button.new()
	_page_btn.text = "Complete mission"
	_page_btn.custom_minimum_size = Vector2(0.0, 36.0)
	_page_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page_btn.pressed.connect(_on_complete_pressed)
	page_outer.add_child(_page_btn)


func _make_gold_frame(w: float, h: float) -> PanelContainer:
	var p := PanelContainer.new()
	if w > 0.0:
		p.custom_minimum_size = Vector2(w, h)
	else:
		p.custom_minimum_size = Vector2(0.0, h)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#5C3E1E")
	sb.border_color = Color("#966834")
	sb.set_border_width_all(2)
	sb.set_content_margin_all(1)
	p.add_theme_stylebox_override("panel", sb)
	return p


func _process(delta: float) -> void:
	if not visible or main == null:
		return
	_poll_accum += delta
	if _poll_accum >= 0.5:
		_poll_accum = 0.0
		refresh(false)


func open_panel() -> void:
	_layout_window()
	_just_opened = true
	visible = true
	refresh(true)


func select_mission(key: String) -> void:
	if _missions_by_key.has(key):
		_selected_key = key
		_refresh_page()
		_tree_canvas.queue_redraw()


func refresh(force: bool = false) -> void:
	if main == null:
		return
	var raw: Variant = main.call("_call_bridge", "getMissionTreeData", [])
	if not (raw is Dictionary):
		return
	var d: Dictionary = raw
	var sig := str(d.get("signature", ""))
	if not force and sig == _signature and not _just_opened:
		return
	_signature = sig
	_data = d
	if not bool(d.get("hasTree", false)):
		_title_label.text = "Missions"
		_summary_label.text = "No mission tree available"
		return

	var cname := str(d.get("countryName", ""))
	_title_label.text = "Missions of %s" % cname

	var done_c := int(d.get("doneCount", 0))
	var total_c := int(d.get("totalCount", 0))
	var ready_c := int(d.get("readyCount", 0))
	var summary := "%d of %d done" % [done_c, total_c]
	if ready_c > 0:
		summary += " · %d ready" % ready_c
	var branches: Array = d.get("branches", [])
	if not branches.is_empty():
		summary += " · Branch: %s" % ", ".join(PackedStringArray(branches))
	_summary_label.text = summary

	_rebuild_tree()

	if _just_opened or _selected_key.is_empty() or not _missions_by_key.has(_selected_key):
		_selected_key = _pick_default_mission()
		_just_opened = false
		_scroll_to_selected()

	_refresh_page()
	_tree_canvas.queue_redraw()


func _pick_default_mission() -> String:
	var missions: Array = _data.get("missions", [])
	for m in missions:
		if str(m.get("state", "")) == "ready":
			return str(m.get("key", ""))
	for m in missions:
		var st := str(m.get("state", ""))
		if st == "in_progress" or st == "open":
			return str(m.get("key", ""))
	if not missions.is_empty():
		return str(missions[0].get("key", ""))
	return ""


func _scroll_to_selected() -> void:
	if _card_rects.has(_selected_key):
		var rect: Rect2 = _card_rects[_selected_key]["box"]
		var target_y := maxf(0.0, rect.position.y - 120.0)
		_tree_scroll.scroll_vertical = int(round(target_y))


func _rebuild_tree() -> void:
	for child in _tree_canvas.get_children():
		child.queue_free()
	_card_rects.clear()
	_missions_by_key.clear()

	var cols: Array = _data.get("columns", [])
	var missions: Array = _data.get("missions", [])
	var max_row := 0
	for m in missions:
		max_row = maxi(max_row, int(m.get("row", 0)))
		_missions_by_key[str(m.get("key", ""))] = m

	var total_h := PAD_TOP + HEADER_H + float(max_row + 1) * ROW_STEP + 24.0
	_tree_canvas.custom_minimum_size = Vector2(_canvas_w, total_h)

	# 5 Column headings
	for c in range(mini(5, cols.size())):
		var lbl := Label.new()
		lbl.text = str(cols[c]).to_upper()
		GezStyle.as_heading(lbl)
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.position = Vector2(PAD_X + float(c) * _col_step, PAD_TOP)
		lbl.size = Vector2(_col_step, HEADER_H - 4.0)
		_tree_canvas.add_child(lbl)

	# Mission cards
	for m in missions:
		var key := str(m.get("key", ""))
		var col := int(m.get("column", 0))
		var row := int(m.get("row", 0))
		var state := str(m.get("state", "open"))
		var prog := float(m.get("progress", 0.0))

		var cx := PAD_X + (float(col) + 0.5) * _col_step
		var pic_x := cx - PIC_W * 0.5
		var pic_y := PAD_TOP + HEADER_H + float(row) * ROW_STEP + 6.0
		var pic_rect := Rect2(pic_x, pic_y, PIC_W, PIC_H)
		var box_rect := Rect2(pic_x - 5.0, pic_y - 5.0, PIC_W + 10.0, PIC_H + 46.0)
		_card_rects[key] = {"pic": pic_rect, "box": box_rect, "mission": m}

		# Ready alert glow behind card
		if state == "ready":
			var glow_tex := GezStyle.tex("res://assets/ui/alert_glow.png")
			if glow_tex != null:
				var glow := TextureRect.new()
				glow.texture = glow_tex
				glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				glow.stretch_mode = TextureRect.STRETCH_SCALE
				glow.position = Vector2(pic_x - 16.0, pic_y - 16.0)
				glow.size = Vector2(PIC_W + 32.0, PIC_H + 32.0)
				glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
				_tree_canvas.add_child(glow)

		# Clickable button covering picture + name
		var hit := Button.new()
		hit.flat = true
		hit.focus_mode = Control.FOCUS_NONE
		hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		hit.position = box_rect.position
		hit.size = box_rect.size
		var empty_sb := StyleBoxEmpty.new()
		hit.add_theme_stylebox_override("normal", empty_sb)
		hit.add_theme_stylebox_override("hover", empty_sb)
		hit.add_theme_stylebox_override("pressed", empty_sb)
		hit.pressed.connect(func() -> void: select_mission(key))
		_tree_canvas.add_child(hit)

		# Gold-framed 16:9 picture
		var frame := _make_gold_frame(PIC_W, PIC_H)
		frame.position = pic_rect.position
		frame.size = pic_rect.size
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tree_canvas.add_child(frame)

		var pic_wrap := Control.new()
		pic_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pic_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		pic_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(pic_wrap)

		var tex_info := _load_mission_texture(str(m.get("picture", "")), key)
		var pic := TextureRect.new()
		pic.set_anchors_preset(Control.PRESET_FULL_RECT)
		pic.texture = tex_info["tex"]
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if state == "locked":
			pic.modulate = Color(0.76, 0.70, 0.60, 0.72)
		elif state == "closed":
			pic.modulate = Color(0.70, 0.44, 0.42, 0.78)
		pic_wrap.add_child(pic)

		if bool(tex_info["is_placeholder"]):
			var qm := _make_placeholder_qmark(30)
			if state == "locked":
				qm.modulate = Color(0.85, 0.80, 0.72, 0.75)
			elif state == "closed":
				qm.modulate = Color(0.82, 0.56, 0.54, 0.80)
			pic_wrap.add_child(qm)

		# In-progress red bar along bottom of picture
		if state == "in_progress" and prog > 0.0:
			var bar_bg := ColorRect.new()
			bar_bg.color = Color(0.16, 0.10, 0.08, 0.85)
			bar_bg.position = Vector2(pic_x + 3.0, pic_y + PIC_H - 7.0)
			bar_bg.size = Vector2(PIC_W - 6.0, 5.0)
			bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_tree_canvas.add_child(bar_bg)

			var bar_fill := ColorRect.new()
			bar_fill.color = Color("#9B1D1A")
			bar_fill.position = Vector2(pic_x + 3.0, pic_y + PIC_H - 7.0)
			bar_fill.size = Vector2((PIC_W - 6.0) * clampf(prog, 0.05, 1.0), 5.0)
			bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_tree_canvas.add_child(bar_fill)

		# Wax seal at top-right corner for done / ready / closed
		if state == "done" or state == "ready" or state == "closed":
			var seal_path := "res://assets/ui/seals/temper.png" if state == "done" else ("res://assets/ui/seals/virtue.png" if state == "ready" else "res://assets/ui/seals/vice.png")
			var seal_tex := GezStyle.tex(seal_path)
			if seal_tex != null:
				var seal := TextureRect.new()
				seal.texture = seal_tex
				seal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				seal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				seal.position = Vector2(pic_x + PIC_W - 14.0, pic_y - 10.0)
				seal.size = Vector2(22.0, 22.0)
				seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
				_tree_canvas.add_child(seal)

				var mark := Label.new()
				mark.text = "✓" if state == "done" else ("!" if state == "ready" else "×")
				mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				mark.add_theme_font_size_override("font_size", 12)
				mark.add_theme_color_override("font_color", Color("#F8EBD0"))
				mark.position = seal.position
				mark.size = seal.size
				mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
				_tree_canvas.add_child(mark)

		# Mission name under picture
		var nlbl := Label.new()
		nlbl.text = str(m.get("name", key))
		nlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nlbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		nlbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nlbl.max_lines_visible = 2
		nlbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nlbl.add_theme_font_size_override("font_size", 13)
		nlbl.add_theme_color_override("font_color", GezTheme.INK_SOFT if (state == "locked" or state == "closed") else GezTheme.INK)
		nlbl.position = Vector2(pic_x - 4.0, pic_y + PIC_H + 3.0)
		nlbl.size = Vector2(PIC_W + 8.0, 36.0)
		nlbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tree_canvas.add_child(nlbl)


func _draw_tree_backdrop(canvas: Control) -> void:
	var gold := Color("#966834")
	var gold_edge := Color("#5C3E1E")
	var dim := Color(0.54, 0.49, 0.41, 0.55)

	# 1. Draw arrows from each prerequisite to its unlocked mission
	for key in _card_rects.keys():
		var dst_info: Dictionary = _card_rects[key]
		var dst_m: Dictionary = dst_info["mission"]
		var dst_pic: Rect2 = dst_info["pic"]
		var dst_state := str(dst_m.get("state", "open"))
		var is_dim := (dst_state == "locked" or dst_state == "closed")
		var line_col := dim if is_dim else gold
		var line_w := 1.8 if is_dim else 2.6

		var reqs: Array = dst_m.get("requires", [])
		for rk in reqs:
			var rkey := str(rk)
			if not _card_rects.has(rkey):
				continue
			var src_box: Rect2 = _card_rects[rkey]["box"]
			var p0 := Vector2(src_box.position.x + src_box.size.x * 0.5, src_box.position.y + src_box.size.y - 4.0)
			var p1 := Vector2(dst_pic.position.x + dst_pic.size.x * 0.5, dst_pic.position.y - 3.0)

			if absf(p0.x - p1.x) < 2.0:
				if not is_dim:
					canvas.draw_line(p0, p1 - Vector2(0, 5), gold_edge, line_w + 1.4, true)
				canvas.draw_line(p0, p1 - Vector2(0, 5), line_col, line_w, true)
			else:
				var mid_y := (p0.y + p1.y) * 0.5
				var pts := PackedVector2Array([p0, Vector2(p0.x, mid_y), Vector2(p1.x, mid_y), p1 - Vector2(0, 5)])
				if not is_dim:
					canvas.draw_polyline(pts, gold_edge, line_w + 1.4, true)
				canvas.draw_polyline(pts, line_col, line_w, true)

			# Arrowhead
			var tip := p1
			var tri := PackedVector2Array([tip, tip + Vector2(-5.0, -7.0), tip + Vector2(5.0, -7.0)])
			canvas.draw_colored_polygon(tri, line_col)

	# 2. Draw "OR" discs between adjacent fork siblings
	var fork_groups: Dictionary = {}
	for key in _card_rects.keys():
		var m: Dictionary = _card_rects[key]["mission"]
		var fg := str(m.get("forkGroup", ""))
		if not fg.is_empty():
			if not fork_groups.has(fg):
				fork_groups[fg] = []
			fork_groups[fg].append(key)

	var font := get_theme_default_font()
	for fg in fork_groups.keys():
		var keys: Array = fork_groups[fg]
		keys.sort_custom(func(a: String, b: String) -> bool:
			return int(_card_rects[a]["mission"].get("column", 0)) < int(_card_rects[b]["mission"].get("column", 0))
		)
		for i in range(keys.size() - 1):
			var r_a: Rect2 = _card_rects[keys[i]]["pic"]
			var r_b: Rect2 = _card_rects[keys[i + 1]]["pic"]
			var mid := Vector2((r_a.end.x + r_b.position.x) * 0.5, (r_a.position.y + r_a.end.y) * 0.5)
			canvas.draw_circle(mid, 12.0, Color("#C89B54"))
			canvas.draw_circle(mid, 10.2, Color("#7D1E18"))
			if font != null:
				canvas.draw_string(font, mid + Vector2(-8.0, 4.0), "OR", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#F8EBD0"))

	# 3. Highlight selected mission card with 3 px red outline & faint red tint
	if _card_rects.has(_selected_key):
		var sel_box: Rect2 = _card_rects[_selected_key]["box"]
		canvas.draw_rect(sel_box, Color(0.56, 0.12, 0.10, 0.08), true)
		canvas.draw_rect(sel_box, Color("#8E1E1A"), false, 3.0)


func _refresh_page() -> void:
	if not _missions_by_key.has(_selected_key):
		return
	var m: Dictionary = _missions_by_key[_selected_key]
	var key := str(m.get("key", ""))
	var state := str(m.get("state", "open"))
	var cols: Array = _data.get("columns", [])
	var col_idx := int(m.get("column", 0))
	var col_name := str(cols[col_idx]) if col_idx >= 0 and col_idx < cols.size() else ""

	var tex_info := _load_mission_texture(str(m.get("picture", "")), key)
	_page_pic.texture = tex_info["tex"]
	if _page_qmark != null:
		_page_qmark.visible = bool(tex_info["is_placeholder"])
	_page_banner.text = str(m.get("name", key))

	var state_text := ""
	match state:
		"done":
			var dd := str(m.get("doneDate", ""))
			state_text = "done %s" % dd if not dd.is_empty() else "done"
		"ready":
			state_text = "ready"
		"in_progress":
			state_text = "in progress"
		"closed":
			var cb := str(m.get("closedBy", ""))
			state_text = "closed by %s" % cb if not cb.is_empty() else "closed"
		_:
			var unmet := int(m.get("unmetCount", 0))
			state_text = "needs %d more" % unmet if unmet > 0 else "open"
	_page_status.text = "%s · %s" % [col_name, state_text]
	_page_desc.text = str(m.get("description", ""))

	# Requirements list
	for c in _page_req_box.get_children():
		c.queue_free()
	var reqs: Array = m.get("requirements", [])
	var check_on := GezStyle.tex("res://assets/ui/check_on.png")
	var check_off := GezStyle.tex("res://assets/ui/check_off.png")
	for r in reqs:
		var met := bool(r.get("met", false))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_page_req_box.add_child(row)

		var chk := GezStyle.icon_rect(check_on if met else check_off, 16.0)
		row.add_child(chk)

		var rlbl := Label.new()
		rlbl.text = str(r.get("text", ""))
		rlbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rlbl.add_theme_font_size_override("font_size", GezStyle.fs(13))
		rlbl.add_theme_color_override("font_color", GezTheme.INK if met else GezTheme.INK_SOFT)
		row.add_child(rlbl)

		var ptxt := str(r.get("progressText", ""))
		if not met and not ptxt.is_empty():
			var plbl := Label.new()
			plbl.text = "    " + ptxt
			plbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			plbl.add_theme_font_size_override("font_size", GezStyle.fs(12))
			plbl.add_theme_color_override("font_color", Color("#8E1E1A"))
			_page_req_box.add_child(plbl)

	# Rewards list (green "+ ...")
	for c in _page_rew_box.get_children():
		c.queue_free()
	var rewards: Array = m.get("rewards", [])
	if rewards.is_empty():
		var none_lbl := Label.new()
		none_lbl.text = "+ Prestige and historical progression"
		none_lbl.add_theme_font_size_override("font_size", GezStyle.fs(13))
		none_lbl.add_theme_color_override("font_color", Color("#24602E"))
		_page_rew_box.add_child(none_lbl)
	else:
		for rw in rewards:
			var rws := str(rw)
			var rwl := Label.new()
			rwl.text = rws if (rws.begins_with("+") or rws.begins_with("-")) else "+ " + rws
			rwl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rwl.add_theme_font_size_override("font_size", GezStyle.fs(13))
			rwl.add_theme_color_override("font_color", Color("#24602E"))
			_page_rew_box.add_child(rwl)

	# Fork warning strip
	var peers: Array = m.get("forkPeers", [])
	if not peers.is_empty():
		var joined := "”, “".join(PackedStringArray(peers))
		var cname := str(_data.get("countryName", "this realm"))
		_page_warn_label.text = "Choosing this closes “%s” for this realm. A realm that forms %s later may choose again." % [joined, cname]
		_page_warn_panel.visible = true
	else:
		_page_warn_panel.visible = false

	# Bottom Complete button
	if state == "done":
		_page_btn.visible = false
	elif state == "ready":
		_page_btn.visible = true
		_page_btn.disabled = false
		_page_btn.text = "Complete mission"
	elif state == "closed":
		_page_btn.visible = true
		_page_btn.disabled = true
		_page_btn.text = "Closed by another branch"
	else:
		_page_btn.visible = true
		_page_btn.disabled = true
		var unmet := int(m.get("unmetCount", 0))
		_page_btn.text = "Not yet: %d requirement%s left" % [unmet, "" if unmet == 1 else "s"]


func _on_complete_pressed() -> void:
	if main == null or _selected_key.is_empty():
		return
	var ok: Variant = main.call("_call_bridge", "completeMission", [_selected_key])
	if bool(ok):
		refresh(true)
		if main.has_method("_refresh_missions_badge"):
			main.call("_refresh_missions_badge")


func _make_placeholder_qmark(font_sz: int) -> Label:
	var q := Label.new()
	q.text = "?"
	q.set_anchors_preset(Control.PRESET_FULL_RECT)
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	q.mouse_filter = Control.MOUSE_FILTER_IGNORE
	q.add_theme_font_size_override("font_size", font_sz)
	q.add_theme_color_override("font_color", Color("#C9963E"))
	q.add_theme_color_override("font_outline_color", Color("#4A2F12"))
	q.add_theme_constant_override("outline_size", maxi(2, int(round(float(font_sz) * 0.08))))
	q.add_theme_color_override("font_shadow_color", Color(0.18, 0.11, 0.05, 0.65))
	q.add_theme_constant_override("shadow_offset_x", 1)
	q.add_theme_constant_override("shadow_offset_y", 2)
	return q


func _load_mission_texture(picture_key: String, mission_key: String) -> Dictionary:
	if not picture_key.is_empty() and not picture_key.begins_with("events/"):
		var m_tex := GezStyle.painting("missions", picture_key)
		if m_tex != null:
			return {"tex": m_tex, "is_placeholder": false}
	var fallback_m := GezStyle.painting("missions", mission_key)
	if fallback_m != null:
		return {"tex": fallback_m, "is_placeholder": false}
	return {"tex": GezStyle.tex("res://assets/ui/event_placeholder.jpg"), "is_placeholder": true}
