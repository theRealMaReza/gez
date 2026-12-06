extends Control

# Phase 23 part 3: "Plot uncovered" Judgement modal (owner's pick Y).
# Centered dark modal with three-portrait stage (victim left, plotter large center,
# helpers right), four round punishment medallions (Imprison, Execute, Exile, Forgive)
# with PlotModel effects underneath, gold selection glow, and Pass judgement button.
# Pauses single player while open; in multiplayer follows the host's pause rule.

class MedallionGlyph extends Control:
	var kind: String = "imprison"
	var selected: bool = false

	func _init(p_kind: String) -> void:
		kind = p_kind
		custom_minimum_size = Vector2(88.0, 88.0)
		mouse_filter = Control.MOUSE_FILTER_PASS

	func set_selected(v: bool) -> void:
		selected = v
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := 34.0
		# Soft gold halo when selected (matches pick Y).
		if selected:
			draw_circle(c, r + 9.0, Color(0.95, 0.78, 0.36, 0.14))
			draw_circle(c, r + 5.0, Color(0.95, 0.80, 0.42, 0.28))
		draw_circle(c, r, Color(0.11, 0.095, 0.075, 1.0))
		var rim_col := Color(0.96, 0.84, 0.48, 1.0) if selected else Color(0.68, 0.54, 0.28, 1.0)
		draw_arc(c, r, 0.0, TAU, 48, rim_col, 2.6 if selected else 1.8, true)

		var fg := Color(0.96, 0.88, 0.68, 1.0) if selected else Color(0.84, 0.75, 0.56, 1.0)
		match kind:
			"imprison":
				# Prison bars + horizontal lock bars.
				for dx in [-10.0, -3.5, 3.5, 10.0]:
					draw_line(c + Vector2(dx, -13.0), c + Vector2(dx, 13.0), fg, 2.0, true)
				draw_line(c + Vector2(-13.0, -6.0), c + Vector2(13.0, -6.0), fg, 2.0, true)
				draw_line(c + Vector2(-13.0, 6.0), c + Vector2(13.0, 6.0), fg, 2.0, true)
			"execute":
				# Crossed swords.
				draw_line(c + Vector2(-13.0, -13.0), c + Vector2(13.0, 13.0), fg, 2.4, true)
				draw_line(c + Vector2(13.0, -13.0), c + Vector2(-13.0, 13.0), fg, 2.4, true)
				draw_line(c + Vector2(-12.0, 6.0), c + Vector2(-6.0, 12.0), fg, 2.2, true)
				draw_line(c + Vector2(12.0, 6.0), c + Vector2(6.0, 12.0), fg, 2.2, true)
			"exile":
				# Ship hull + sail.
				var hull := PackedVector2Array([c + Vector2(-14.0, 6.0), c + Vector2(14.0, 6.0), c + Vector2(9.0, 13.0), c + Vector2(-9.0, 13.0)])
				draw_colored_polygon(hull, Color(0.58, 0.36, 0.18, 1.0))
				draw_line(c + Vector2(0.0, 6.0), c + Vector2(0.0, -14.0), fg, 2.0, true)
				var sail := PackedVector2Array([c + Vector2(1.0, -13.0), c + Vector2(12.0, 3.0), c + Vector2(1.0, 3.0)])
				draw_colored_polygon(sail, Color(0.92, 0.86, 0.72, 1.0))
				var sail2 := PackedVector2Array([c + Vector2(-1.0, -10.0), c + Vector2(-10.0, 3.0), c + Vector2(-1.0, 3.0)])
				draw_colored_polygon(sail2, Color(0.84, 0.34, 0.24, 1.0))
			"forgive":
				# Open hand (palm + fingers).
				draw_circle(c + Vector2(0.0, 5.0), 7.0, fg)
				for dx in [-7.0, -2.5, 2.5, 7.0]:
					draw_line(c + Vector2(dx, 2.0), c + Vector2(dx, -11.0), fg, 2.4, true)

var main_view: Control = null
var backdrop: ColorRect
var modal_panel: PanelContainer

var subtitle_lbl: Label
var stage_box: HBoxContainer
var story_lbl: Label
var medallions_row: HBoxContainer
var chosen_lbl: Label
var pass_btn: Button

var _current_disc_id: int = -1
var _last_opened_disc_id: int = -1
var _selected_punishment: String = "execute"
var _glyphs: Dictionary = {} # punishment key -> MedallionGlyph
var _punishment_labels: Dictionary = {} # key -> Display Name

func setup(host: Control) -> void:
	main_view = host
	name = "PlotJudgementModal"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_build_ui()

func _call_bridge(method_name: String, args: Array = [], fallback: Variant = null) -> Variant:
	if main_view == null:
		return fallback
	return main_view.call("_call_bridge", method_name, args, fallback)

func _make_label(txt: String, col: Color, fsize: int) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_font_size_override("font_size", GezStyle.fs(fsize))
	return lbl

func _clear(node: Node) -> void:
	if node == null:
		return
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()

func _build_ui() -> void:
	backdrop = ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.03, 0.02, 0.02, 0.62)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(center)

	modal_panel = PanelContainer.new()
	modal_panel.name = "JudgementPanel"
	modal_panel.custom_minimum_size = Vector2(760.0, 0.0)
	modal_panel.add_theme_stylebox_override("panel", GezTheme.dark_box(GezTheme.PANEL, GezTheme.EDGE, 2, 24.0, 18.0, 14))
	center.add_child(modal_panel)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	modal_panel.add_child(outer)

	var title := GezStyle.as_title(_make_label("JUDGEMENT", GezTheme.ACCENT, 22))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outer.add_child(title)

	subtitle_lbl = _make_label("A plot against your life is uncovered", GezTheme.INK_SOFT, 12)
	subtitle_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outer.add_child(subtitle_lbl)

	# Three-portrait stage (victim left, plotter large center, helpers right)
	stage_box = HBoxContainer.new()
	stage_box.alignment = BoxContainer.ALIGNMENT_CENTER
	stage_box.add_theme_constant_override("separation", 34)
	outer.add_child(stage_box)

	story_lbl = _make_label("", GezTheme.INK, 13)
	story_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	story_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	outer.add_child(story_lbl)

	# Four round medallions
	medallions_row = HBoxContainer.new()
	medallions_row.alignment = BoxContainer.ALIGNMENT_CENTER
	medallions_row.add_theme_constant_override("separation", 22)
	outer.add_child(medallions_row)

	chosen_lbl = _make_label("Other rulers will hear of what you choose. Chosen: Execute", GezTheme.INK_SOFT, 11)
	chosen_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outer.add_child(chosen_lbl)

	var btn_center := CenterContainer.new()
	outer.add_child(btn_center)

	pass_btn = Button.new()
	pass_btn.text = "Pass judgement"
	pass_btn.custom_minimum_size = Vector2(150.0, 34.0)
	pass_btn.add_theme_stylebox_override("normal", GezTheme.dark_box(Color(0.62, 0.48, 0.21, 1.0), Color(0.95, 0.82, 0.46), 1, 16.0, 6.0, 3))
	pass_btn.add_theme_stylebox_override("hover", GezTheme.dark_box(Color(0.72, 0.56, 0.26, 1.0), Color(0.98, 0.88, 0.56), 1, 16.0, 6.0, 4))
	pass_btn.add_theme_color_override("font_color", Color(0.08, 0.06, 0.04))
	pass_btn.add_theme_font_size_override("font_size", GezStyle.fs(13))
	pass_btn.pressed.connect(_on_pass_judgement)
	btn_center.add_child(pass_btn)

func is_open() -> bool:
	return visible

func open_pending_if_new(force: bool = false) -> void:
	var d_var: Variant = _call_bridge("getPendingPlotDiscovery", [], {})
	if not (d_var is Dictionary):
		return
	var d: Dictionary = d_var
	if not bool(d.get("hasPending", false)):
		visible = false
		_current_disc_id = -1
		return
	var disc_id := int(d.get("id", -1))
	if not force and visible and disc_id == _current_disc_id:
		return
	if not force and disc_id == _last_opened_disc_id:
		return
	_current_disc_id = disc_id
	_last_opened_disc_id = disc_id
	_selected_punishment = "execute"

	# Pause single player while Judgement is open (matches EventPopup behavior).
	if not bool(d.get("isMultiplayer", false)):
		_call_bridge("setSpeed", [0], null)
		if main_view != null and main_view.has_method("_refresh_top_bar"):
			main_view.call("_refresh_top_bar")

	_populate(d)
	var vp := get_viewport_rect().size
	if vp.x > 0.0:
		modal_panel.custom_minimum_size = Vector2(minf(760.0, vp.x - 100.0), 0.0)
	visible = true

func _populate(d: Dictionary) -> void:
	subtitle_lbl.text = str(d.get("headline", "A plot is uncovered"))
	story_lbl.text = str(d.get("storyLine", ""))

	# 1. Three-portrait stage
	_clear(stage_box)

	# Left: victim (You)
	var left_col := VBoxContainer.new()
	left_col.alignment = BoxContainer.ALIGNMENT_CENTER
	left_col.add_theme_constant_override("separation", 4)
	stage_box.add_child(left_col)
	left_col.add_child(Portrait.make(d.get("victimPortrait", {}), Vector2(88.0, 110.0)))
	var you_lbl := _make_label("You", GezTheme.INK, 12)
	you_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left_col.add_child(you_lbl)

	# Center: plotter (large)
	var mid_col := VBoxContainer.new()
	mid_col.alignment = BoxContainer.ALIGNMENT_CENTER
	mid_col.add_theme_constant_override("separation", 4)
	stage_box.add_child(mid_col)
	var p_center := CenterContainer.new()
	p_center.add_child(Portrait.make(d.get("plotterPortrait", {}), Vector2(126.0, 154.0)))
	mid_col.add_child(p_center)
	var pname := _make_label(str(d.get("plotterName", "")), GezTheme.CREAM, 15)
	pname.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid_col.add_child(pname)
	var prole := "%s · plotted %s · %d%%" % [str(d.get("plotterRole", "")), str(d.get("plotKindName", "")), int(d.get("progress", 0))]
	var prole_lbl := _make_label(prole, GezTheme.INK_SOFT, 11)
	prole_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid_col.add_child(prole_lbl)

	# Right: helpers
	var right_col := VBoxContainer.new()
	right_col.alignment = BoxContainer.ALIGNMENT_CENTER
	right_col.add_theme_constant_override("separation", 4)
	stage_box.add_child(right_col)
	var h_hdr := _make_label("Helpers", GezTheme.INK_SOFT, 11)
	h_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	right_col.add_child(h_hdr)
	var helpers: Array = d.get("helpers", [])
	var h_row := HBoxContainer.new()
	h_row.alignment = BoxContainer.ALIGNMENT_CENTER
	h_row.add_theme_constant_override("separation", 6)
	right_col.add_child(h_row)
	var h_names: Array[String] = []
	if helpers.is_empty():
		h_row.add_child(_make_label("None", GezTheme.INK_SOFT, 11))
	else:
		for hv in helpers.slice(0, 4):
			if not (hv is Dictionary):
				continue
			var h: Dictionary = hv
			h_row.add_child(Portrait.make(h.get("portrait", {}), Vector2(36.0, 46.0)))
			h_names.append(str(h.get("name", "")))
		var h_names_lbl := _make_label(", ".join(h_names), GezTheme.INK_SOFT, 10)
		h_names_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		h_names_lbl.custom_minimum_size = Vector2(130.0, 0.0)
		h_names_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		right_col.add_child(h_names_lbl)

	# 2. Four round medallions with PlotModel effects underneath
	_clear(medallions_row)
	_glyphs.clear()
	_punishment_labels.clear()
	var punishments: Array = d.get("punishments", [])
	for pv in punishments:
		if not (pv is Dictionary):
			continue
		var p: Dictionary = pv
		var key := str(p.get("key", "imprison"))
		var label_txt := str(p.get("label", key.to_upper()))
		_punishment_labels[key] = label_txt.capitalize()

		var col := VBoxContainer.new()
		col.custom_minimum_size = Vector2(142.0, 0.0)
		col.alignment = BoxContainer.ALIGNMENT_BEGIN
		col.add_theme_constant_override("separation", 3)
		medallions_row.add_child(col)

		var g_center := CenterContainer.new()
		col.add_child(g_center)
		var glyph := MedallionGlyph.new(key)
		glyph.set_selected(key == _selected_punishment)
		glyph.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				_select_punishment(key)
		)
		g_center.add_child(glyph)
		_glyphs[key] = glyph

		var lbl := GezStyle.as_heading(_make_label(label_txt, GezTheme.ACCENT, 12))
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(lbl)

		for g_txt in p.get("green", []):
			var el := _make_label(str(g_txt), GezTheme.GOOD, 11)
			el.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			col.add_child(el)
		for n_txt in p.get("neutral", []):
			var el := _make_label(str(n_txt), GezTheme.INK_SOFT, 11)
			el.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			col.add_child(el)
		for r_txt in p.get("red", []):
			var el := _make_label(str(r_txt), GezTheme.BAD, 11)
			el.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			col.add_child(el)

	_update_chosen_label()

func _select_punishment(key: String) -> void:
	_selected_punishment = key
	for k in _glyphs.keys():
		(_glyphs[k] as MedallionGlyph).set_selected(k == key)
	_update_chosen_label()

func _update_chosen_label() -> void:
	var disp := str(_punishment_labels.get(_selected_punishment, _selected_punishment.capitalize()))
	chosen_lbl.text = "Other rulers will hear of what you choose. Chosen: %s" % disp

func _on_pass_judgement() -> void:
	if _current_disc_id < 0:
		return
	var res: Dictionary = _call_bridge("resolvePlotDiscovery", [_current_disc_id, _selected_punishment], {})
	if bool(res.get("ok", false)):
		visible = false
		_current_disc_id = -1
		if main_view != null:
			if main_view.has_method("_refresh_top_bar"):
				main_view.call("_refresh_top_bar")
			var pui = main_view.get("plots_ui")
			if pui != null and bool(pui.call("is_open")):
				pui.call("refresh", true)
		# If another pending discovery is queued, open it next.
		open_pending_if_new(true)
