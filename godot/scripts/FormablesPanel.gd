extends Control

# Formable nations — "Crowns to claim" window (Phase 20.8, mock-up A).
# Plain Godot controls styled by the shared Phase 20 Theme:
# - Left-column medallion (`crowns`) shown to everyone, glows when a crown can be proclaimed
# - One card per open formable: shield, name, "4 of 5 provinces held", Proclaim button
#   (faded until every requirement is met), and a two-column checklist of requirements
#   (check_on / check_off icons). Far-off crowns show only the count.

var main_view: Control = null
var formables_panel: PanelContainer = null

var subtitle_lbl: Label
var list_box: VBoxContainer
var warning_lbl: Label

var _last_sig: String = ""
var _check_on_tex: Texture2D = null
var _check_off_tex: Texture2D = null

func setup(host: Control) -> void:
	main_view = host
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_check_on_tex = GezStyle.tex("res://assets/ui/check_on.png")
	_check_off_tex = GezStyle.tex("res://assets/ui/check_off.png")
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
	formables_panel = PanelContainer.new()
	formables_panel.name = "FormablesPanel"
	formables_panel.visible = false
	formables_panel.custom_minimum_size = Vector2(660.0, 580.0)
	add_child(formables_panel)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	formables_panel.add_child(outer)

	# Header: red banner title + gold close medallion
	var header := HBoxContainer.new()
	outer.add_child(header)

	var title_lbl := GezStyle.title("Crowns to Claim")
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_lbl)

	var close_btn := GezStyle.close_button(close_window)
	close_btn.tooltip_text = "Close Crowns to Claim"
	header.add_child(close_btn)

	# Realm summary line
	subtitle_lbl = Label.new()
	subtitle_lbl.text = ""
	outer.add_child(subtitle_lbl)

	# Scrollable list of open formable cards
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(600.0, 410.0)
	outer.add_child(scroll)

	list_box = VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 8)
	scroll.add_child(list_box)

	# Footer status strip ("Warning" card variation)
	var warn_card := PanelContainer.new()
	warn_card.theme_type_variation = "Warning"
	outer.add_child(warn_card)

	warning_lbl = Label.new()
	warning_lbl.theme_type_variation = "WarningLabel"
	warning_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warning_lbl.text = ""
	warn_card.add_child(warning_lbl)

func is_open() -> bool:
	return formables_panel != null and formables_panel.visible

func open_window() -> void:
	if formables_panel == null:
		return
	formables_panel.visible = true
	_position_panel()
	_last_sig = ""
	refresh()

func close_window() -> void:
	if formables_panel != null:
		formables_panel.visible = false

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
	var data: Variant = _call_bridge("getFormablesData", [], {})
	if data is Dictionary and main_view != null:
		var can_any := bool((data as Dictionary).get("canProclaimAny", false))
		main_view.call("set_side_glow", "crowns", can_any)

func _position_panel() -> void:
	if formables_panel == null:
		return
	formables_panel.position = Vector2(8.0, 62.0)

func refresh() -> void:
	if not is_open():
		return
	var data: Variant = _call_bridge("getFormablesData", [], {})
	if not (data is Dictionary):
		return
	var d: Dictionary = data
	var can_any := bool(d.get("canProclaimAny", false))
	if main_view != null:
		main_view.call("set_side_glow", "crowns", can_any)

	var sig := str(d)
	if sig == _last_sig:
		return
	_last_sig = sig

	var player_name := str(d.get("playerName", ""))
	var formed_name := str(d.get("formedName", ""))
	var formables: Array = d.get("formables", [])

	if not formed_name.is_empty():
		subtitle_lbl.text = "%s — already proclaimed %s. Open crowns: %d" % [player_name, formed_name, formables.size()]
	else:
		subtitle_lbl.text = "Open crowns for %s: %d" % [player_name, formables.size()]

	_clear_children(list_box)

	if formables.is_empty():
		var empty_card := PanelContainer.new()
		empty_card.theme_type_variation = "Card"
		var empty_lbl := Label.new()
		empty_lbl.text = "No crowns are currently open to claim for %s." % player_name
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_card.add_child(empty_lbl)
		list_box.add_child(empty_card)
		warning_lbl.text = "Crowns to claim: none open to this realm."
		return

	for f_v in formables:
		if not (f_v is Dictionary):
			continue
		var fd: Dictionary = f_v
		var fid := str(fd.get("id", ""))
		var fname := str(fd.get("name", fid))
		var shield_key := str(fd.get("shield", fid))
		var can_form := bool(fd.get("canForm", false))
		var is_far_off := bool(fd.get("isFarOff", false))
		var summary := str(fd.get("summary", ""))
		var eff_tip := str(fd.get("effectSummary", ""))

		var card := PanelContainer.new()
		card.theme_type_variation = "Card"
		list_box.add_child(card)

		var card_box := VBoxContainer.new()
		card_box.add_theme_constant_override("separation", 6)
		card.add_child(card_box)

		# Top row: shield, name + progress summary, Proclaim button
		var top_row := HBoxContainer.new()
		top_row.add_theme_constant_override("separation", 10)
		card_box.add_child(top_row)

		var shield_rect := TextureRect.new()
		shield_rect.custom_minimum_size = Vector2(44.0, 50.0)
		shield_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shield_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if main_view != null and not shield_key.is_empty():
			shield_rect.texture = main_view.call(
				"_get_country_arms_texture",
				shield_key,
				int(fd.get("r", 180)),
				int(fd.get("g", 140)),
				int(fd.get("b", 80))
			)
		top_row.add_child(shield_rect)

		var info_col := VBoxContainer.new()
		info_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_row.add_child(info_col)

		var name_lbl := GezStyle.as_heading(Label.new())
		name_lbl.text = fname
		info_col.add_child(name_lbl)

		var count_lbl := Label.new()
		count_lbl.text = summary
		info_col.add_child(count_lbl)

		var btn := Button.new()
		btn.text = "Proclaim"
		btn.disabled = not can_form
		if not can_form:
			btn.modulate = Color(1.0, 1.0, 1.0, 0.55)
		btn.tooltip_text = eff_tip if not eff_tip.is_empty() else ("Proclaim %s." % fname)
		var captured_id := fid
		btn.pressed.connect(func() -> void: _on_proclaim(captured_id))
		top_row.add_child(btn)

		# Two-column requirements checklist (hidden for far-off crowns)
		if not is_far_off:
			var reqs: Array = fd.get("requirements", [])
			if not reqs.is_empty():
				var sep := HSeparator.new()
				card_box.add_child(sep)

				var grid := GridContainer.new()
				grid.columns = 2
				grid.add_theme_constant_override("h_separation", 16)
				grid.add_theme_constant_override("v_separation", 4)
				card_box.add_child(grid)

				for r_v in reqs:
					if not (r_v is Dictionary):
						continue
					var rd: Dictionary = r_v
					var met := bool(rd.get("met", false))
					var r_row := HBoxContainer.new()
					r_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					r_row.add_theme_constant_override("separation", 6)

					var icon := TextureRect.new()
					icon.custom_minimum_size = Vector2(16.0, 16.0)
					icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
					icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
					icon.texture = _check_on_tex if met else _check_off_tex
					r_row.add_child(icon)

					var r_lbl := Label.new()
					r_lbl.text = str(rd.get("label", ""))
					r_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					if not met:
						r_lbl.modulate = Color(1.0, 1.0, 1.0, 0.65)
					r_row.add_child(r_lbl)

					grid.add_child(r_row)

	if can_any:
		warning_lbl.text = "A crown is ready to be proclaimed."
	else:
		warning_lbl.text = "No crown ready yet: fulfill every requirement on a card to proclaim it."

func _on_proclaim(formable_id: String) -> void:
	if formable_id.is_empty():
		return
	var ok := bool(_call_bridge("proclaimFormable", [formable_id], false))
	if ok:
		_last_sig = ""
		refresh()
		if main_view != null:
			main_view.call("_refresh_styles_and_country_labels")
			main_view.call("_refresh_top_bar")
