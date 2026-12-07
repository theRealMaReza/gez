extends Control
class_name ConsolePanel

## Phase 26: EU4-style command console (owner's pick A — top-left floating drawer
## with live auto-complete dropdown below, up/down history, and quiet cheated pill).
## All commands execute in Swift through `GameSession`; GDScript never mutates world data.

const PANEL_POS := Vector2(20, 100)
const PANEL_SIZE := Vector2(620, 336)
const AUTOCOMPLETE_MAX_ROWS := 6

var _main: Node = null
var _drawer: PanelContainer = null
var _cheated_pill: PanelContainer = null
var _log_label: RichTextLabel = null
var _input_edit: LineEdit = null
var _suggest_popup: PanelContainer = null
var _suggest_list: VBoxContainer = null

var _history: Array[String] = []
var _history_cursor: int = -1
var _history_draft: String = ""
var _suggestions: Array = []
var _selected_suggestion: int = 0
var _suppress_text_changed: bool = false


func setup(main_node: Node) -> void:
	_main = main_node
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	z_index = 90
	_build_ui()


func is_open() -> bool:
	return visible


func toggle_console() -> void:
	if visible:
		close_console()
	else:
		open_console()


func open_console() -> void:
	if _main == null:
		return
	var status: Dictionary = _main.call("_call_bridge", "getConsoleStatus", [], {})
	var allowed: bool = bool(status.get("allowed", false))
	if not allowed:
		var reason: String = str(status.get("blockReason", "Console is unavailable."))
		if _main.has_method("_show_status_toast"):
			_main.call("_show_status_toast", reason)
		return

	_sync_status(status)
	visible = true
	if _log_label.get_parsed_text().is_empty():
		_append_line("[color=#9a8d75]Type [b]help[/b] to list commands. Press [b]Tab[/b] to auto-complete, [b]↑/↓[/b] for history, [b]~[/b] or [b]Esc[/b] to close.[/color]")
	_input_edit.grab_focus()
	_input_edit.caret_column = _input_edit.text.length()
	_update_autocomplete(_input_edit.text)


func close_console() -> void:
	visible = false
	_hide_suggestions()
	if _input_edit != null and _input_edit.has_focus():
		_input_edit.release_focus()


func setup_for_snapshot() -> void:
	## Deterministic showcase state for CI screenshots (help + cheat + live autocomplete).
	if _main == null:
		return
	open_console()
	_log_label.clear()
	_run_line("help")
	_run_line("cash 500")
	_suppress_text_changed = true
	_input_edit.text = "own Edir"
	_input_edit.caret_column = _input_edit.text.length()
	_suppress_text_changed = false
	_update_autocomplete("own Edir")


# ---------------------------------------------------------------------------
# UI Construction (Option A: dark obsidian + gold hairline border)
# ---------------------------------------------------------------------------

func _build_ui() -> void:
	_drawer = PanelContainer.new()
	_drawer.position = PANEL_POS
	_drawer.custom_minimum_size = PANEL_SIZE
	_drawer.size = PANEL_SIZE
	_drawer.mouse_filter = Control.MOUSE_FILTER_STOP
	_drawer.add_theme_stylebox_override("panel", _make_box(Color(0.082, 0.078, 0.071, 0.94), Color(0.72, 0.59, 0.32, 0.95), 2, 6, 0))
	add_child(_drawer)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 0)
	_drawer.add_child(root_vbox)

	# Header bar
	var header_bg := PanelContainer.new()
	header_bg.add_theme_stylebox_override("panel", _make_box(Color(0.13, 0.118, 0.098, 0.98), Color(0.42, 0.34, 0.19, 0.8), 0, 5, 6))
	root_vbox.add_child(header_bg)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	header_bg.add_child(header)

	var title := Label.new()
	title.text = "CONSOLE"
	title.add_theme_color_override("font_color", Color(0.90, 0.78, 0.51))
	title.add_theme_font_size_override("font_size", 14)
	header.add_child(title)

	# Quiet cheated pill (shown only once a cheat command has been used)
	_cheated_pill = PanelContainer.new()
	_cheated_pill.visible = false
	_cheated_pill.add_theme_stylebox_override("panel", _make_box(Color(0.29, 0.12, 0.11, 0.95), Color(0.65, 0.29, 0.26, 0.95), 1, 8, 2))
	var pill_lbl := Label.new()
	pill_lbl.text = "  CHEATED · Achievements off  "
	pill_lbl.add_theme_color_override("font_color", Color(0.94, 0.66, 0.63))
	pill_lbl.add_theme_font_size_override("font_size", 11)
	_cheated_pill.add_child(pill_lbl)
	header.add_child(_cheated_pill)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)

	var close_btn := Button.new()
	close_btn.text = "~ Close"
	close_btn.flat = true
	close_btn.add_theme_color_override("font_color", Color(0.66, 0.61, 0.52))
	close_btn.add_theme_font_size_override("font_size", 11)
	close_btn.pressed.connect(close_console)
	header.add_child(close_btn)

	# Divider
	var div1 := ColorRect.new()
	div1.custom_minimum_size = Vector2(0, 1)
	div1.color = Color(0.42, 0.34, 0.19, 0.85)
	root_vbox.add_child(div1)

	# Scrollable log area
	var log_margin := MarginContainer.new()
	log_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_margin.add_theme_constant_override("margin_left", 10)
	log_margin.add_theme_constant_override("margin_right", 10)
	log_margin.add_theme_constant_override("margin_top", 8)
	log_margin.add_theme_constant_override("margin_bottom", 8)
	root_vbox.add_child(log_margin)

	_log_label = RichTextLabel.new()
	_log_label.bbcode_enabled = true
	_log_label.scroll_following = true
	_log_label.selection_enabled = true
	_log_label.fit_content = false
	_log_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log_label.add_theme_color_override("default_color", Color(0.85, 0.81, 0.72))
	_log_label.add_theme_font_size_override("normal_font_size", 12)
	_log_label.add_theme_font_size_override("bold_font_size", 12)
	log_margin.add_child(_log_label)

	# Divider above input bar
	var div2 := ColorRect.new()
	div2.custom_minimum_size = Vector2(0, 1)
	div2.color = Color(0.42, 0.34, 0.19, 0.85)
	root_vbox.add_child(div2)

	# Input row
	var input_margin := MarginContainer.new()
	input_margin.add_theme_constant_override("margin_left", 10)
	input_margin.add_theme_constant_override("margin_right", 10)
	input_margin.add_theme_constant_override("margin_top", 7)
	input_margin.add_theme_constant_override("margin_bottom", 8)
	root_vbox.add_child(input_margin)

	var input_row := HBoxContainer.new()
	input_row.add_theme_constant_override("separation", 6)
	input_margin.add_child(input_row)

	var prompt_lbl := Label.new()
	prompt_lbl.text = ">"
	prompt_lbl.add_theme_color_override("font_color", Color(0.90, 0.78, 0.51))
	prompt_lbl.add_theme_font_size_override("font_size", 14)
	input_row.add_child(prompt_lbl)

	_input_edit = LineEdit.new()
	_input_edit.placeholder_text = "Type a command or 'help'...   (Tab: complete · ↑↓ history)"
	_input_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input_edit.add_theme_stylebox_override("normal", _make_box(Color(0.05, 0.047, 0.043, 0.98), Color(0.72, 0.59, 0.32, 0.85), 1, 4, 4))
	_input_edit.add_theme_stylebox_override("focus", _make_box(Color(0.05, 0.047, 0.043, 1.0), Color(0.92, 0.78, 0.45, 1.0), 1, 4, 4))
	_input_edit.add_theme_color_override("font_color", Color(0.96, 0.94, 0.89))
	_input_edit.add_theme_color_override("font_placeholder_color", Color(0.55, 0.50, 0.41))
	_input_edit.add_theme_font_size_override("font_size", 13)
	_input_edit.text_submitted.connect(_on_text_submitted)
	_input_edit.text_changed.connect(_on_text_changed)
	_input_edit.gui_input.connect(_on_input_gui_input)
	input_row.add_child(_input_edit)

	# Auto-complete dropdown directly below the drawer
	_suggest_popup = PanelContainer.new()
	_suggest_popup.visible = false
	_suggest_popup.position = Vector2(PANEL_POS.x + 10, PANEL_POS.y + PANEL_SIZE.y + 3)
	_suggest_popup.custom_minimum_size = Vector2(460, 0)
	_suggest_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	_suggest_popup.add_theme_stylebox_override("panel", _make_box(Color(0.10, 0.095, 0.082, 0.97), Color(0.72, 0.59, 0.32, 0.95), 1, 4, 4))
	add_child(_suggest_popup)

	_suggest_list = VBoxContainer.new()
	_suggest_list.add_theme_constant_override("separation", 2)
	_suggest_popup.add_child(_suggest_list)


func _make_box(bg: Color, border: Color, border_w: int, radius: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb


# ---------------------------------------------------------------------------
# Input, History & Auto-complete
# ---------------------------------------------------------------------------

func _on_input_gui_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed:
		return
	var key := (event as InputEventKey).keycode

	# Close on ~ or Esc even while typing
	if key == KEY_QUOTELEFT or key == KEY_ESCAPE:
		close_console()
		get_viewport().set_input_as_handled()
		return

	# Tab accepts the highlighted auto-complete suggestion
	if key == KEY_TAB:
		if not _suggestions.is_empty():
			_apply_suggestion(_selected_suggestion)
		get_viewport().set_input_as_handled()
		return

	# Up / Down: navigate suggestions if open, otherwise cycle command history
	if key == KEY_UP:
		if _suggest_popup.visible and not _suggestions.is_empty():
			_selected_suggestion = (_selected_suggestion - 1 + _suggestions.size()) % _suggestions.size()
			_render_suggestions()
		else:
			_cycle_history(-1)
		get_viewport().set_input_as_handled()
		return

	if key == KEY_DOWN:
		if _suggest_popup.visible and not _suggestions.is_empty():
			_selected_suggestion = (_selected_suggestion + 1) % _suggestions.size()
			_render_suggestions()
		else:
			_cycle_history(1)
		get_viewport().set_input_as_handled()
		return


func _cycle_history(direction: int) -> void:
	if _history.is_empty():
		return
	if _history_cursor == -1:
		if direction < 0:
			_history_draft = _input_edit.text
			_history_cursor = _history.size() - 1
		else:
			return
	else:
		_history_cursor += direction
		if _history_cursor < 0:
			_history_cursor = 0
		elif _history_cursor >= _history.size():
			_history_cursor = -1
			_set_input_text(_history_draft)
			return
	_set_input_text(_history[_history_cursor])


func _set_input_text(txt: String) -> void:
	_suppress_text_changed = true
	_input_edit.text = txt
	_input_edit.caret_column = txt.length()
	_suppress_text_changed = false
	_update_autocomplete(txt)


func _on_text_changed(new_text: String) -> void:
	if _suppress_text_changed:
		return
	# Ignore stray tilde/backtick typed while toggling
	if new_text.ends_with("`") or new_text.ends_with("~"):
		_set_input_text(new_text.substr(0, new_text.length() - 1))
		return
	_history_cursor = -1
	_update_autocomplete(new_text)


func _on_text_submitted(text: String) -> void:
	var trimmed := text.strip_edges()
	if trimmed.is_empty():
		return
	_set_input_text("")
	_hide_suggestions()
	_history_cursor = -1
	_run_line(trimmed)


func _run_line(command_line: String) -> void:
	_append_line("[color=#9a8d75]> %s[/color]" % _escape_bb(command_line))
	if _main == null:
		return
	var res: Dictionary = _main.call("_call_bridge", "runConsoleCommand", [command_line], {})
	var ok: bool = bool(res.get("succeeded", false))
	var out_text: String = str(res.get("output", ""))
	var is_cheated: bool = bool(res.get("cheated", false))
	_cheated_pill.visible = is_cheated

	var raw_hist: Array = res.get("history", [])
	_history.clear()
	for h in raw_hist:
		_history.append(str(h))

	for line in out_text.split("\n"):
		if line == "Achievements disabled for this game.":
			_append_line("[color=#e89a8c]%s[/color]" % _escape_bb(line))
		elif not ok:
			_append_line("[color=#e88a7d]%s[/color]" % _escape_bb(line))
		elif bool(res.get("isCheat", false)):
			_append_line("[color=#9dd69c]%s[/color]" % _escape_bb(line))
		else:
			_append_line("[color=#d9cfb8]%s[/color]" % _escape_bb(line))

	if ok and _main.has_method("_on_console_command_executed"):
		_main.call("_on_console_command_executed")


func _sync_status(status: Dictionary) -> void:
	_cheated_pill.visible = bool(status.get("cheated", false))
	var raw_hist: Array = status.get("history", [])
	_history.clear()
	for h in raw_hist:
		_history.append(str(h))
	_history_cursor = -1


func _update_autocomplete(current_text: String) -> void:
	if _main == null or current_text.strip_edges().is_empty():
		_hide_suggestions()
		return
	var raw: Array = _main.call("_call_bridge", "getConsoleAutocomplete", [current_text], [])
	_suggestions = raw.slice(0, AUTOCOMPLETE_MAX_ROWS)
	_selected_suggestion = 0
	if _suggestions.is_empty():
		_hide_suggestions()
	else:
		_render_suggestions()
		_suggest_popup.visible = true


func _render_suggestions() -> void:
	for ch in _suggest_list.get_children():
		ch.queue_free()
	for i in range(_suggestions.size()):
		var entry: Dictionary = _suggestions[i]
		var display_str: String = str(entry.get("display", ""))
		var detail_str: String = str(entry.get("detail", ""))
		var is_sel: bool = (i == _selected_suggestion)

		var row_btn := Button.new()
		row_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row_btn.text = "%-22s %s" % [display_str, detail_str]
		row_btn.add_theme_font_size_override("font_size", 12)
		if is_sel:
			row_btn.add_theme_stylebox_override("normal", _make_box(Color(0.23, 0.19, 0.11, 0.98), Color(0.72, 0.59, 0.32, 0.7), 1, 3, 4))
			row_btn.add_theme_color_override("font_color", Color(0.96, 0.89, 0.70))
		else:
			row_btn.add_theme_stylebox_override("normal", _make_box(Color(0.0, 0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0, 0.0), 0, 3, 4))
			row_btn.add_theme_color_override("font_color", Color(0.84, 0.80, 0.71))
		row_btn.add_theme_stylebox_override("hover", _make_box(Color(0.28, 0.23, 0.14, 0.98), Color(0.82, 0.69, 0.39, 0.8), 1, 3, 4))
		var idx := i
		row_btn.pressed.connect(func() -> void: _apply_suggestion(idx))
		_suggest_list.add_child(row_btn)


func _apply_suggestion(idx: int) -> void:
	if idx < 0 or idx >= _suggestions.size():
		return
	var entry: Dictionary = _suggestions[idx]
	var insertion: String = str(entry.get("insertion", ""))
	if not insertion.is_empty():
		_set_input_text(insertion)
		_input_edit.grab_focus()


func _hide_suggestions() -> void:
	_suggestions.clear()
	if _suggest_popup != null:
		_suggest_popup.visible = false


func _append_line(bbcode_line: String) -> void:
	if _log_label == null:
		return
	_log_label.append_text(bbcode_line + "\n")


func _escape_bb(s: String) -> String:
	return s.replace("[", "[lb]")
