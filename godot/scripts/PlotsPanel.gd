extends PanelContainer

# Phase 23 part 3: Plots & Intrigue window (owner's pick B: two columns, no tabs).
# Built in the dark UI (GezTheme), matching Court and the peace window; fits 1280 x 800.

var main_view: Control = null

var spymaster_lbl: Label
var dig_picker: OptionButton
var _dig_country_indices: Array[int] = []
var _suppress_dig_signal := false

var left_scroll: ScrollContainer
var left_col: VBoxContainer
var your_plots_heading: Label
var your_plots_box: VBoxContainer
var start_plot_btn: Button
var invite_helper_btn: Button
var abandon_plot_btn: Button
var sub_drawer_box: VBoxContainer

var right_scroll: ScrollContainer
var right_col: VBoxContainer
var against_box: VBoxContainer
var secrets_box: VBoxContainer
var prisoners_box: VBoxContainer
var feedback_lbl: Label

var selected_plot_id: int = -1
var _active_drawer: String = "" # "", "start", "invite"
var _invite_bribe: bool = false
var _invite_hook: bool = false
var _start_kind_key: String = "murder"
var _start_target_char: int = -1
var _start_target_country: int = -1
var _last_sig: String = ""
var _last_data: Dictionary = {}

func setup(host: Control) -> void:
	main_view = host
	name = "PlotsPanel"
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

func _gold_button_style(primary: bool) -> StyleBoxFlat:
	if primary:
		return GezTheme.dark_box(Color(0.58, 0.44, 0.19, 1.0), Color(0.92, 0.78, 0.44), 1, 12.0, 5.0, 2)
	return GezTheme.dark_box(GezTheme.PANEL_2, GezTheme.EDGE_DIM, 1, 10.0, 5.0, 1)

func _style_button(btn: Button, primary: bool = false) -> void:
	btn.add_theme_stylebox_override("normal", _gold_button_style(primary))
	btn.add_theme_stylebox_override("hover", GezTheme.dark_box(Color(0.68, 0.52, 0.24, 1.0) if primary else Color(0.22, 0.18, 0.13, 1.0), GezTheme.EDGE, 1, 12.0 if primary else 10.0, 5.0, 2))
	btn.add_theme_stylebox_override("pressed", GezTheme.dark_box(GezTheme.PRESSED, GezTheme.EDGE, 1, 12.0 if primary else 10.0, 5.0, 1))
	btn.add_theme_color_override("font_color", Color(0.08, 0.06, 0.04) if primary else GezTheme.INK)
	btn.add_theme_font_size_override("font_size", GezStyle.fs(12))

func _build_ui() -> void:
	add_theme_stylebox_override("panel", GezTheme.dark_box(GezTheme.PANEL, GezTheme.EDGE, 2, 14.0, 12.0, 10))
	custom_minimum_size = Vector2(880.0, 540.0)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	add_child(outer)

	# Header: Title + Close button
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	outer.add_child(header)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 2)
	header.add_child(title_col)

	var title := GezStyle.as_title(_make_label("INTRIGUE", GezTheme.ACCENT, 18))
	title_col.add_child(title)

	var spy_row := HBoxContainer.new()
	spy_row.add_theme_constant_override("separation", 6)
	title_col.add_child(spy_row)

	spymaster_lbl = _make_label("Spymaster: —", GezTheme.INK_SOFT, 12)
	spy_row.add_child(spymaster_lbl)

	dig_picker = OptionButton.new()
	dig_picker.custom_minimum_size = Vector2(210.0, 24.0)
	dig_picker.add_theme_font_size_override("font_size", GezStyle.fs(12))
	dig_picker.item_selected.connect(_on_dig_selected)
	spy_row.add_child(dig_picker)

	var close_btn := GezStyle.medallion_button("close", 30.0)
	close_btn.tooltip_text = "Close Intrigue window"
	close_btn.pressed.connect(close_window)
	header.add_child(close_btn)

	var sep := HSeparator.new()
	outer.add_child(sep)

	# Two-column body (no tabs — pick B)
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 14)
	outer.add_child(columns)

	# Left column: YOUR PLOTS
	left_scroll = ScrollContainer.new()
	left_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	columns.add_child(left_scroll)

	left_col = VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 8)
	left_scroll.add_child(left_col)

	your_plots_heading = GezStyle.as_heading(_make_label("YOUR PLOTS · 0 OF 2", GezTheme.ACCENT, 13))
	left_col.add_child(your_plots_heading)

	your_plots_box = VBoxContainer.new()
	your_plots_box.add_theme_constant_override("separation", 8)
	left_col.add_child(your_plots_box)

	var actions_row := HBoxContainer.new()
	actions_row.add_theme_constant_override("separation", 8)
	left_col.add_child(actions_row)

	start_plot_btn = Button.new()
	start_plot_btn.text = "Start a plot..."
	_style_button(start_plot_btn, true)
	start_plot_btn.pressed.connect(_on_start_plot_clicked)
	actions_row.add_child(start_plot_btn)

	invite_helper_btn = Button.new()
	invite_helper_btn.text = "Invite helper..."
	_style_button(invite_helper_btn, false)
	invite_helper_btn.pressed.connect(_on_invite_helper_clicked)
	actions_row.add_child(invite_helper_btn)

	abandon_plot_btn = Button.new()
	abandon_plot_btn.text = "Abandon..."
	_style_button(abandon_plot_btn, false)
	abandon_plot_btn.pressed.connect(_on_abandon_clicked)
	actions_row.add_child(abandon_plot_btn)

	sub_drawer_box = VBoxContainer.new()
	sub_drawer_box.add_theme_constant_override("separation", 6)
	left_col.add_child(sub_drawer_box)

	# Vertical divider
	var vsep := VSeparator.new()
	columns.add_child(vsep)

	# Right column: AGAINST YOU / SECRETS / PRISONERS & EXILES
	right_scroll = ScrollContainer.new()
	right_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	columns.add_child(right_scroll)

	right_col = VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 10)
	right_scroll.add_child(right_col)

	var against_hdr := GezStyle.as_heading(_make_label("AGAINST YOU", Color(0.92, 0.45, 0.36), 13))
	right_col.add_child(against_hdr)

	against_box = VBoxContainer.new()
	against_box.add_theme_constant_override("separation", 8)
	right_col.add_child(against_box)

	var secrets_hdr := GezStyle.as_heading(_make_label("SECRETS YOU KNOW", GezTheme.ACCENT, 13))
	right_col.add_child(secrets_hdr)

	secrets_box = VBoxContainer.new()
	secrets_box.add_theme_constant_override("separation", 6)
	right_col.add_child(secrets_box)

	var prisoners_hdr := GezStyle.as_heading(_make_label("PRISONERS & EXILES", GezTheme.ACCENT, 13))
	right_col.add_child(prisoners_hdr)

	prisoners_box = VBoxContainer.new()
	prisoners_box.add_theme_constant_override("separation", 6)
	right_col.add_child(prisoners_box)

	# Footer
	var footer_row := HBoxContainer.new()
	outer.add_child(footer_row)
	var hint := _make_label("Hover any number to see how it is worked out.", GezTheme.INK_SOFT, 11)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_row.add_child(hint)

	feedback_lbl = _make_label("", GezTheme.GOOD, 11)
	footer_row.add_child(feedback_lbl)

func is_open() -> bool:
	return visible

func toggle_window() -> void:
	if visible:
		close_window()
	else:
		open_window()

func open_window(keep_drawer: bool = false) -> void:
	if not keep_drawer:
		_active_drawer = ""
	_fit_to_viewport()
	visible = true
	feedback_lbl.text = ""
	refresh(true)

func open_start_plot_for(target_char_index: int, target_country_index: int, default_kind: String = "murder") -> void:
	_start_target_char = target_char_index
	_start_target_country = target_country_index
	_start_kind_key = default_kind
	_active_drawer = "start"
	open_window(true)

func open_invite_helper_for_snapshots() -> void:
	_active_drawer = "invite"
	_invite_bribe = true
	_invite_hook = false
	open_window(true)

func close_window() -> void:
	visible = false
	_active_drawer = ""
	if main_view != null and main_view.has_method("_sync_side_bar"):
		main_view.call("_sync_side_bar")

func _fit_to_viewport() -> void:
	var vp := get_viewport_rect().size
	if vp.x <= 10.0 or vp.y <= 10.0:
		vp = Vector2(1280.0, 800.0)
	var top_safe := 96.0
	var bottom_safe := 16.0
	var w := clampf(vp.x - 310.0, 760.0, 920.0)
	var h := clampf(vp.y - top_safe - bottom_safe, 480.0, 680.0)
	custom_minimum_size = Vector2(w, h)
	size = Vector2(w, h)
	position = Vector2(12.0, top_safe)

func refresh(force: bool = false) -> void:
	if not visible:
		return
	_fit_to_viewport()
	var d_var: Variant = _call_bridge("getPlotsData", [], {})
	if not (d_var is Dictionary):
		return
	var d: Dictionary = d_var
	if not bool(d.get("ready", false)):
		return
	var sig := "%s|%d|%s|%s|%s" % [str(d.get("signature", "")), selected_plot_id, _active_drawer, str(_invite_bribe), str(_invite_hook)]
	if not force and sig == _last_sig:
		return
	_last_sig = sig
	_last_data = d

	_rebuild_spymaster(d)
	_rebuild_your_plots(d)
	_rebuild_against_you(d)
	_rebuild_secrets(d)
	_rebuild_prisoners(d)
	_rebuild_sub_drawer(d)

func _rebuild_spymaster(d: Dictionary) -> void:
	var spy: Dictionary = d.get("spymaster", {})
	var s_name := str(spy.get("name", "No Spymaster"))
	var s_int := int(spy.get("intrigue", 4))
	spymaster_lbl.text = "Spymaster: %s · Intrigue %d ·" % [s_name, s_int]

	var dig_idx := int(spy.get("digTargetIndex", -1))
	var targets: Array = d.get("digTargets", [])
	_suppress_dig_signal = true
	dig_picker.clear()
	_dig_country_indices.clear()
	dig_picker.add_item("Guarding the court")
	_dig_country_indices.append(-1)
	var sel_pos := 0
	for item_v in targets:
		if not (item_v is Dictionary):
			continue
		var item: Dictionary = item_v
		var ci := int(item.get("countryIndex", -1))
		var cname := str(item.get("name", ""))
		dig_picker.add_item("Digging at %s" % cname)
		_dig_country_indices.append(ci)
		if ci == dig_idx:
			sel_pos = _dig_country_indices.size() - 1
	dig_picker.select(sel_pos)
	_suppress_dig_signal = false

func _on_dig_selected(index: int) -> void:
	if _suppress_dig_signal or index < 0 or index >= _dig_country_indices.size():
		return
	var ci := _dig_country_indices[index]
	_call_bridge("setSpymasterDig", [ci], false)
	refresh(true)

func _make_meter_bar(pct: int, fill_col: Color, bar_width: float = 190.0) -> Control:
	var bg := PanelContainer.new()
	bg.custom_minimum_size = Vector2(bar_width, 10.0)
	bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color(0.18, 0.16, 0.13, 1.0)
	bg_sb.border_color = Color(0.32, 0.27, 0.18, 1.0)
	bg_sb.set_border_width_all(1)
	bg_sb.set_corner_radius_all(2)
	bg.add_theme_stylebox_override("panel", bg_sb)

	var fill := ColorRect.new()
	fill.color = fill_col
	fill.custom_minimum_size = Vector2(maxf(2.0, bar_width * clampf(float(pct) / 100.0, 0.0, 1.0)), 8.0)
	fill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bg.add_child(fill)
	return bg

func _rebuild_your_plots(d: Dictionary) -> void:
	_clear(your_plots_box)
	var plots: Array = d.get("yourPlots", [])
	var max_plots := int(d.get("maxPlots", 2))
	your_plots_heading.text = "YOUR PLOTS · %d OF %d" % [plots.size(), max_plots]

	# Keep selected_plot_id valid.
	var found := false
	for pv in plots:
		if pv is Dictionary and int((pv as Dictionary).get("id", -1)) == selected_plot_id:
			found = true
			break
	if not found:
		selected_plot_id = int((plots[0] as Dictionary).get("id", -1)) if not plots.is_empty() and plots[0] is Dictionary else -1

	if plots.is_empty():
		var empty_lbl := _make_label("No active plots. Click 'Start a plot...' below to begin a scheme.", GezTheme.INK_SOFT, 12)
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		your_plots_box.add_child(empty_lbl)
	else:
		for pv in plots:
			if not (pv is Dictionary):
				continue
			var p: Dictionary = pv
			var pid := int(p.get("id", -1))
			var is_sel := (pid == selected_plot_id)

			var card := PanelContainer.new()
			var edge := GezTheme.EDGE if is_sel else GezTheme.EDGE_DIM
			card.add_theme_stylebox_override("panel", GezTheme.dark_box(GezTheme.PANEL_2, edge, 2 if is_sel else 1, 10.0, 8.0, 2))
			card.gui_input.connect(func(ev: InputEvent) -> void:
				if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
					selected_plot_id = pid
					refresh(true)
			)
			your_plots_box.add_child(card)

			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			card.add_child(row)

			var port_dict: Dictionary = p.get("targetPortrait", {})
			row.add_child(Portrait.make(port_dict, Vector2(64.0, 80.0)))

			var info := VBoxContainer.new()
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info.add_theme_constant_override("separation", 4)
			row.add_child(info)

			var title_row := HBoxContainer.new()
			title_row.add_theme_constant_override("separation", 4)
			info.add_child(title_row)
			title_row.add_child(_make_label(str(p.get("kindName", "Plot")), GezTheme.GOLD_TEXT, 14))
			title_row.add_child(_make_label("· " + str(p.get("targetName", "")), GezTheme.INK, 14))

			# Progress bar (gold)
			var prog := int(p.get("progress", 0))
			var prog_row := HBoxContainer.new()
			prog_row.add_theme_constant_override("separation", 6)
			info.add_child(prog_row)
			var p_lbl := _make_label("Progress", GezTheme.INK_SOFT, 11)
			p_lbl.custom_minimum_size = Vector2(52.0, 0.0)
			prog_row.add_child(p_lbl)
			var p_bar := _make_meter_bar(prog, Color(0.84, 0.68, 0.34), 170.0)
			p_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			prog_row.add_child(p_bar)
			var p_val := _make_label("%d%%" % prog, GezTheme.INK, 11)
			p_val.custom_minimum_size = Vector2(32.0, 0.0)
			p_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			prog_row.add_child(p_val)
			if main_view != null:
				main_view.call("bind_tip", prog_row, "Plot Progress (%d%%)" % prog, str(p.get("progressTip", "")))

			# Secrecy bar (blue)
			var sec := int(p.get("secrecy", 0))
			var sec_row := HBoxContainer.new()
			sec_row.add_theme_constant_override("separation", 6)
			info.add_child(sec_row)
			var s_lbl := _make_label("Secrecy", GezTheme.INK_SOFT, 11)
			s_lbl.custom_minimum_size = Vector2(52.0, 0.0)
			sec_row.add_child(s_lbl)
			var s_bar := _make_meter_bar(sec, Color(0.42, 0.63, 0.78), 170.0)
			s_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sec_row.add_child(s_bar)
			var s_val := _make_label("%d%%" % sec, GezTheme.INK, 11)
			s_val.custom_minimum_size = Vector2(32.0, 0.0)
			s_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			sec_row.add_child(s_val)
			if main_view != null:
				main_view.call("bind_tip", sec_row, "Plot Secrecy (%d%%)" % sec, str(p.get("secrecyTip", "")))

			# Bottom row: helpers' small portraits + Success %
			var bot_row := HBoxContainer.new()
			bot_row.add_theme_constant_override("separation", 6)
			info.add_child(bot_row)

			var helpers_box := HBoxContainer.new()
			helpers_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			helpers_box.add_theme_constant_override("separation", 4)
			bot_row.add_child(helpers_box)
			var helpers: Array = p.get("helpers", [])
			for hv in helpers:
				if not (hv is Dictionary):
					continue
				var h: Dictionary = hv
				var hp := Portrait.make(h.get("portrait", {}), Vector2(26.0, 32.0))
				if main_view != null:
					main_view.call("bind_tip", hp, str(h.get("name", "Helper")), "Helper · Intrigue %d" % int(h.get("intrigue", 0)))
				helpers_box.add_child(hp)

			var succ := int(p.get("successChance", 0))
			var succ_lbl := _make_label("Success %d%%" % succ, GezTheme.GOOD if succ >= 50 else GezTheme.ACCENT, 12)
			if main_view != null:
				main_view.call("bind_tip", succ_lbl, "Success Chance (%d%%)" % succ, str(p.get("successTip", "")))
			bot_row.add_child(succ_lbl)

	# Enable/disable action buttons cleanly.
	var sel_allows_helpers := false
	for pv in plots:
		if pv is Dictionary and int((pv as Dictionary).get("id", -1)) == selected_plot_id:
			sel_allows_helpers = bool((pv as Dictionary).get("allowsHelpers", false))
	start_plot_btn.disabled = plots.size() >= max_plots
	invite_helper_btn.disabled = selected_plot_id < 0 or not sel_allows_helpers
	abandon_plot_btn.disabled = selected_plot_id < 0

func _rebuild_against_you(d: Dictionary) -> void:
	_clear(against_box)
	var list: Array = d.get("suspectedAgainstYou", [])
	if list.is_empty():
		against_box.add_child(_make_label("Your Spymaster reports no suspected plots against your court.", GezTheme.INK_SOFT, 12))
		return
	for sv in list:
		if not (sv is Dictionary):
			continue
		var s: Dictionary = sv
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", GezTheme.dark_box(Color(0.18, 0.06, 0.06, 0.96), Color(0.68, 0.25, 0.20), 1, 10.0, 8.0, 2))
		against_box.add_child(card)

		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 5)
		card.add_child(col)

		var top := HBoxContainer.new()
		col.add_child(top)
		var hl := _make_label("▲ " + str(s.get("headline", "Suspected plot")), Color(0.96, 0.45, 0.36), 13)
		hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(hl)
		var ago := int(s.get("monthsAgo", 1))
		top.add_child(_make_label("suspected %d %s ago" % [ago, "month" if ago == 1 else "months"], GezTheme.INK_SOFT, 11))

		var p_row := HBoxContainer.new()
		col.add_child(p_row)
		var pl_lbl := _make_label("Plotter", GezTheme.INK_SOFT, 11)
		pl_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p_row.add_child(pl_lbl)
		p_row.add_child(_make_label(str(s.get("plotterName", "unknown")), GezTheme.INK, 11))

		var rip := int(s.get("ripeness", 40))
		var r_row := HBoxContainer.new()
		r_row.add_theme_constant_override("separation", 6)
		col.add_child(r_row)
		var rl := _make_label("Ripening", GezTheme.INK_SOFT, 11)
		rl.custom_minimum_size = Vector2(54.0, 0.0)
		r_row.add_child(rl)
		var r_bar := _make_meter_bar(rip, Color(0.84, 0.56, 0.26), 160.0)
		r_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r_row.add_child(r_bar)
		r_row.add_child(_make_label("~%d%%" % rip, GezTheme.INK, 11))

		var btn_row := HBoxContainer.new()
		btn_row.add_theme_constant_override("separation", 8)
		col.add_child(btn_row)
		var guard_btn := Button.new()
		var guarding := bool(s.get("isSpymasterGuarding", true))
		guard_btn.text = "Spymaster guarding" if guarding else "Set spymaster to guard you"
		guard_btn.disabled = guarding
		_style_button(guard_btn, false)
		guard_btn.pressed.connect(func() -> void:
			_call_bridge("setSpymasterDig", [-1], false)
			feedback_lbl.text = "Spymaster recalled to guard your court."
			refresh(true)
		)
		btn_row.add_child(guard_btn)

func _rebuild_secrets(d: Dictionary) -> void:
	_clear(secrets_box)
	var list: Array = d.get("knownSecrets", [])
	if list.is_empty():
		secrets_box.add_child(_make_label("No secrets uncovered yet. Assign your Spymaster to dig at a foreign court.", GezTheme.INK_SOFT, 12))
		return
	for sv in list:
		if not (sv is Dictionary):
			continue
		var s: Dictionary = sv
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		secrets_box.add_child(row)

		row.add_child(Portrait.make(s.get("ownerPortrait", {}), Vector2(26.0, 32.0)))

		var lbl := _make_label("%s · %s" % [str(s.get("ownerName", "")), str(s.get("kindName", ""))], GezTheme.INK, 12)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.clip_text = true
		row.add_child(lbl)

		if bool(s.get("hasActiveHook", false)):
			var hook_id := int(s.get("hookID", -1))
			var gold_amt := int(s.get("hookGoldAmount", 50))
			var plotting_us := bool(s.get("targetPlottingAgainstUs", false))
			var mb := MenuButton.new()
			mb.text = "Use hook ▾"
			_style_button(mb, false)
			var pop := mb.get_popup()
			pop.add_item("Demand %d gold" % gold_amt, 0)
			pop.add_item("Force abandon plot", 1)
			pop.set_item_disabled(1, not plotting_us)
			pop.add_item("Force join selected plot", 2)
			pop.set_item_disabled(2, selected_plot_id < 0)
			pop.id_pressed.connect(func(item_id: int) -> void:
				var use_key := "demand_gold" if item_id == 0 else ("abandon_plot" if item_id == 1 else "force_join_plot")
				var res: Dictionary = _call_bridge("usePlotHook", [hook_id, use_key, selected_plot_id if item_id == 2 else -1], {})
				if bool(res.get("ok", false)):
					feedback_lbl.add_theme_color_override("font_color", GezTheme.GOOD)
					feedback_lbl.text = "Hook spent."
				else:
					feedback_lbl.add_theme_color_override("font_color", GezTheme.BAD)
					feedback_lbl.text = str(res.get("reason", "Could not use hook."))
				refresh(true)
			)
			row.add_child(mb)
		else:
			var bm_btn := Button.new()
			bm_btn.text = "Blackmail"
			_style_button(bm_btn, false)
			var o_idx := int(s.get("ownerIndex", -1))
			var c_idx := int(s.get("ownerCountryIndex", -1))
			bm_btn.pressed.connect(func() -> void:
				var res: Dictionary = _call_bridge("startPlot", ["blackmail", o_idx, c_idx], {})
				if bool(res.get("ok", false)):
					feedback_lbl.add_theme_color_override("font_color", GezTheme.GOOD)
					feedback_lbl.text = "Blackmail plot started."
				else:
					feedback_lbl.add_theme_color_override("font_color", GezTheme.BAD)
					feedback_lbl.text = str(res.get("reason", "Could not start blackmail."))
				refresh(true)
			)
			row.add_child(bm_btn)

func _rebuild_prisoners(d: Dictionary) -> void:
	_clear(prisoners_box)
	var list: Array = d.get("prisonersAndExiles", [])
	if list.is_empty():
		prisoners_box.add_child(_make_label("No prisoners or exiles.", GezTheme.INK_SOFT, 12))
		return
	for pv in list:
		if not (pv is Dictionary):
			continue
		var p: Dictionary = pv
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		prisoners_box.add_child(row)

		row.add_child(Portrait.make(p.get("portrait", {}), Vector2(26.0, 32.0)))
		var lbl := _make_label("%s · %s" % [str(p.get("name", "")), str(p.get("detail", ""))], GezTheme.INK, 12)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.clip_text = true
		var reason := str(p.get("reason", ""))
		if not reason.is_empty() and main_view != null:
			main_view.call("bind_tip", row, str(p.get("name", "")), reason)
		row.add_child(lbl)

func _rebuild_sub_drawer(d: Dictionary) -> void:
	_clear(sub_drawer_box)
	if _active_drawer == "start":
		_build_start_plot_drawer(d)
	elif _active_drawer == "invite" and selected_plot_id > 0:
		_build_invite_helper_drawer(d)

func _build_start_plot_drawer(d: Dictionary) -> void:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", GezTheme.dark_box(GezTheme.PANEL_2, GezTheme.EDGE, 1, 10.0, 8.0, 2))
	sub_drawer_box.add_child(box)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	box.add_child(col)

	col.add_child(GezStyle.as_heading(_make_label("START A PLOT", GezTheme.ACCENT, 12)))

	var kinds: Array = d.get("plotKinds", [])
	var kind_picker := OptionButton.new()
	var kind_keys: Array[String] = []
	var kind_reqs: Array[String] = []
	var sel_k := 0
	for kv in kinds:
		if not (kv is Dictionary):
			continue
		var k: Dictionary = kv
		var key := str(k.get("key", ""))
		kind_picker.add_item(str(k.get("name", key)))
		kind_keys.append(key)
		kind_reqs.append(str(k.get("requirement", "")))
		if key == _start_kind_key:
			sel_k = kind_keys.size() - 1
	kind_picker.select(sel_k)
	col.add_child(kind_picker)

	var req_lbl := _make_label(kind_reqs[sel_k] if sel_k < kind_reqs.size() else "", GezTheme.INK_SOFT, 11)
	req_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(req_lbl)

	var targets: Array = d.get("plotTargets", [])
	var target_picker := OptionButton.new()
	var t_chars: Array[int] = []
	var t_countries: Array[int] = []
	var sel_t := 0
	for tv in targets:
		if not (tv is Dictionary):
			continue
		var t: Dictionary = tv
		var c_idx := int(t.get("characterIndex", -1))
		var tc_idx := int(t.get("countryIndex", -1))
		var sec_tag := " [Secret]" if bool(t.get("hasKnownSecret", false)) else ""
		target_picker.add_item("%s (%s)%s" % [str(t.get("name", "")), str(t.get("countryName", "")), sec_tag])
		t_chars.append(c_idx)
		t_countries.append(tc_idx)
		if c_idx == _start_target_char:
			sel_t = t_chars.size() - 1
	if not t_chars.is_empty():
		target_picker.select(sel_t)
	col.add_child(target_picker)

	kind_picker.item_selected.connect(func(i: int) -> void:
		if i >= 0 and i < kind_keys.size():
			_start_kind_key = kind_keys[i]
			req_lbl.text = kind_reqs[i]
	)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)

	var begin_btn := Button.new()
	begin_btn.text = "Begin plot"
	_style_button(begin_btn, true)
	begin_btn.pressed.connect(func() -> void:
		var idx := target_picker.selected
		if idx < 0 or idx >= t_chars.size():
			return
		var res: Dictionary = _call_bridge("startPlot", [_start_kind_key, t_chars[idx], t_countries[idx]], {})
		if bool(res.get("ok", false)):
			selected_plot_id = int(res.get("plotID", -1))
			_active_drawer = ""
			feedback_lbl.add_theme_color_override("font_color", GezTheme.GOOD)
			feedback_lbl.text = "Plot started."
		else:
			feedback_lbl.add_theme_color_override("font_color", GezTheme.BAD)
			feedback_lbl.text = str(res.get("reason", "Cannot start plot."))
		refresh(true)
	)
	row.add_child(begin_btn)

	var cancel_btn := Button.new()
	cancel_btn.text = "Cancel"
	_style_button(cancel_btn, false)
	cancel_btn.pressed.connect(func() -> void:
		_active_drawer = ""
		refresh(true)
	)
	row.add_child(cancel_btn)

func _build_invite_helper_drawer(d: Dictionary) -> void:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", GezTheme.dark_box(GezTheme.PANEL_2, GezTheme.EDGE, 1, 10.0, 8.0, 2))
	sub_drawer_box.add_child(box)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	box.add_child(col)

	var hdr := HBoxContainer.new()
	col.add_child(hdr)
	var h_lbl := GezStyle.as_heading(_make_label("INVITE HELPER", GezTheme.ACCENT, 12))
	h_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(h_lbl)
	var close_sub := Button.new()
	close_sub.text = "Close"
	_style_button(close_sub, false)
	close_sub.pressed.connect(func() -> void:
		_active_drawer = ""
		refresh(true)
	)
	hdr.add_child(close_sub)

	var bribe_cost := int(d.get("bribeCost", 25))
	var toggles := HBoxContainer.new()
	toggles.add_theme_constant_override("separation", 12)
	col.add_child(toggles)

	var bribe_cb := CheckBox.new()
	bribe_cb.text = "Bribe %d gold" % bribe_cost
	bribe_cb.button_pressed = _invite_bribe
	bribe_cb.toggled.connect(func(v: bool) -> void:
		_invite_bribe = v
		refresh(true)
	)
	toggles.add_child(bribe_cb)

	var hook_cb := CheckBox.new()
	hook_cb.text = "Use a hook"
	hook_cb.button_pressed = _invite_hook
	hook_cb.toggled.connect(func(v: bool) -> void:
		_invite_hook = v
		refresh(true)
	)
	toggles.add_child(hook_cb)

	var c_data_var: Variant = _call_bridge("getPlotHelperCandidates", [selected_plot_id, _invite_bribe, _invite_hook], {})
	var c_data: Dictionary = c_data_var if c_data_var is Dictionary else {}
	var cands: Array = c_data.get("candidates", [])
	if cands.is_empty():
		col.add_child(_make_label("No eligible helpers available.", GezTheme.INK_SOFT, 11))
		return

	for cv in cands.slice(0, 8):
		if not (cv is Dictionary):
			continue
		var c: Dictionary = cv
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		col.add_child(row)

		row.add_child(Portrait.make(c.get("portrait", {}), Vector2(24.0, 30.0)))
		var cname := str(c.get("name", ""))
		var cint := int(c.get("intrigue", 0))
		var lbl := _make_label("%s (Int %d)" % [cname, cint], GezTheme.INK, 11)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.clip_text = true
		row.add_child(lbl)

		var acc := int(c.get("acceptance", 0))
		var will := bool(c.get("willAccept", false))
		var acc_lbl := _make_label("%+d" % acc, GezTheme.GOOD if will else GezTheme.BAD, 11)
		row.add_child(acc_lbl)

		var inv_btn := Button.new()
		inv_btn.text = "Invite"
		inv_btn.disabled = not will
		_style_button(inv_btn, will)
		var h_idx := int(c.get("characterIndex", -1))
		var use_h := _invite_hook and bool(c.get("hasHook", false))
		inv_btn.pressed.connect(func() -> void:
			var res: Dictionary = _call_bridge("invitePlotHelper", [selected_plot_id, h_idx, _invite_bribe, use_h], {})
			if bool(res.get("ok", false)):
				feedback_lbl.add_theme_color_override("font_color", GezTheme.GOOD)
				feedback_lbl.text = "%s joined your plot." % cname
			else:
				feedback_lbl.add_theme_color_override("font_color", GezTheme.BAD)
				feedback_lbl.text = str(res.get("reason", "Refused."))
			refresh(true)
		)
		row.add_child(inv_btn)

func _on_start_plot_clicked() -> void:
	_active_drawer = "" if _active_drawer == "start" else "start"
	refresh(true)

func _on_invite_helper_clicked() -> void:
	_active_drawer = "" if _active_drawer == "invite" else "invite"
	refresh(true)

func _on_abandon_clicked() -> void:
	if selected_plot_id < 0:
		return
	if bool(_call_bridge("abandonPlot", [selected_plot_id], false)):
		feedback_lbl.add_theme_color_override("font_color", GezTheme.INK_SOFT)
		feedback_lbl.text = "Plot abandoned."
		_active_drawer = ""
		refresh(true)
