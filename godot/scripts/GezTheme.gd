class_name GezTheme
extends RefCounted

# Builds the one shared Theme for every screen (Phase 20 part 1).
#
# The art comes from tools/uiart/ui_art_concept.py --kit godot/assets/ui.
# The theme itself is saved as res://assets/ui/gez_theme.tres by
#   godot --headless --path godot --script res://tools/build_theme.gd
# and set as the project's default theme (project.godot, gui/theme/custom),
# so any plain Godot control (including new screens) gets this look
# without per-panel styling. Re-run the tool after changing this file.

const UI := "res://assets/ui/"

# The dark look (owner, 5 Dec 2026: "darker, like EU4/EU5"): cream text on
# near-black panels with gold edges. The names stay as in the parchment
# days so every screen follows: INK is the main text colour, ACCENT the
# names-and-headings colour (now gold instead of deep red).
const INK := Color(0.93, 0.88, 0.76)
const INK_SOFT := Color(0.70, 0.64, 0.52)
const ACCENT := Color(0.88, 0.70, 0.36)      # gold: names, headings
const GOOD := Color(0.52, 0.84, 0.44)
const BAD := Color(0.96, 0.46, 0.36)
const CREAM := Color(0.97, 0.91, 0.75)
const GOLD_TEXT := Color(0.95, 0.80, 0.48)
const ON_GOLD := Color(0.95, 0.89, 0.74)     # text on buttons
# Panels
const PANEL := Color(0.085, 0.075, 0.065, 0.97)
const PANEL_2 := Color(0.14, 0.12, 0.10, 0.98)   # cards, fields, inactive tabs
const EDGE := Color(0.78, 0.62, 0.30)            # gold edge
const EDGE_DIM := Color(0.46, 0.36, 0.19)
const PRESSED := Color(0.36, 0.23, 0.10)         # chosen tab or button

const WINDOW_MARGIN := 26    # border of window.png (gold + leather + bead)

static func _tex(name: String) -> Texture2D:
	return load(UI + name) as Texture2D

static func _font(file: String, weight: int) -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = load("res://assets/fonts/" + file) as Font
	var ts := TextServerManager.get_primary_interface()
	fv.variation_opentype = {ts.name_to_tag("wght"): weight}
	return fv

static func body_font() -> Font:
	return _font("EBGaramond.ttf", 500)

static func bold_font() -> Font:
	return _font("EBGaramond.ttf", 700)

static func italic_font() -> Font:
	return _font("EBGaramond-Italic.ttf", 500)

static func title_font() -> Font:
	return _font("Cinzel.ttf", 700)

static func caps_font() -> Font:
	return _font("Cinzel.ttf", 600)

static func nine(file: String, m: int, content_lr: float, content_tb: float, center := true, tile := false) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = _tex(file)
	sb.set_texture_margin_all(m)
	sb.content_margin_left = content_lr
	sb.content_margin_right = content_lr
	sb.content_margin_top = content_tb
	sb.content_margin_bottom = content_tb
	sb.draw_center = center
	if tile:
		sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
		sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	return sb

## A dark panel with a gold edge and a soft shadow.
static func dark_box(bg := PANEL, edge := EDGE, bw := 2, lr := 14.0, tb := 12.0, shadow := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(bw)
	s.set_corner_radius_all(3)
	s.content_margin_left = lr
	s.content_margin_right = lr
	s.content_margin_top = tb
	s.content_margin_bottom = tb
	s.shadow_color = Color(0, 0, 0, 0.5)
	s.shadow_size = shadow
	s.anti_aliasing = true
	return s

static func window_style() -> StyleBoxFlat:
	return dark_box(PANEL, EDGE, 2, 16.0, 14.0, 10)

static func card_style() -> StyleBoxFlat:
	return dark_box(PANEL_2, EDGE_DIM, 1, 10.0, 8.0, 0)

static func tooltip_style() -> StyleBoxFlat:
	return dark_box(Color(0.06, 0.05, 0.045, 0.98), EDGE, 1, 12.0, 10.0, 6)

## Window titles: gold capitals over a thin gold rule (was a red cloth banner).
static func banner_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0, 0, 0, 0)
	s.border_color = EDGE_DIM
	s.border_width_bottom = 1
	s.content_margin_left = 2.0
	s.content_margin_right = 2.0
	s.content_margin_top = 2.0
	s.content_margin_bottom = 5.0
	return s

static func topbar_style() -> StyleBoxFlat:
	var s := dark_box(Color(0.06, 0.055, 0.05, 0.98), EDGE, 0, 14.0, 4.0, 6)
	s.border_width_bottom = 2
	s.corner_radius_top_left = 0
	s.corner_radius_top_right = 0
	s.corner_radius_bottom_left = 0
	s.corner_radius_bottom_right = 0
	return s

static func sidebar_style() -> StyleBoxFlat:
	var s := dark_box(PANEL, EDGE, 0, 6.0, 10.0, 0)
	s.border_width_right = 2
	return s

static func _flat(bg: Color, border := Color(0, 0, 0, 0), bw := 0, radius := 3, pad := 4.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad + 2.0
	s.content_margin_right = pad + 2.0
	s.content_margin_top = pad
	s.content_margin_bottom = pad
	return s

static func build() -> Theme:
	var t := Theme.new()
	var body := body_font()
	var bold := bold_font()
	var title := title_font()
	var caps := caps_font()
	t.default_font = body
	t.default_font_size = 16

	# --- windows and cards
	var win := window_style()
	for typ in ["PanelContainer", "Panel"]:
		t.set_stylebox("panel", typ, win)
	t.set_type_variation("Card", "PanelContainer")
	t.set_stylebox("panel", "Card", card_style())
	t.set_type_variation("Warning", "PanelContainer")
	var warn_sb := _flat(Color(0.34, 0.08, 0.06, 0.96), EDGE, 1, 3, 6.0)
	t.set_stylebox("panel", "Warning", warn_sb)
	t.set_stylebox("normal", "Warning", warn_sb)
	t.set_color("font_color", "Warning", GOLD_TEXT)
	t.set_type_variation("WarningLabel", "Label")
	t.set_color("font_color", "WarningLabel", GOLD_TEXT)
	t.set_type_variation("TopBar", "PanelContainer")
	t.set_stylebox("panel", "TopBar", topbar_style())
	t.set_type_variation("SideBar", "PanelContainer")
	t.set_stylebox("panel", "SideBar", sidebar_style())
	t.set_type_variation("Bare", "PanelContainer")
	t.set_stylebox("panel", "Bare", StyleBoxEmpty.new())
	t.set_stylebox("panel", "TooltipPanel", tooltip_style())
	t.set_stylebox("panel", "PopupPanel", tooltip_style())
	t.set_stylebox("panel", "PopupMenu", tooltip_style())
	t.set_stylebox("hover", "PopupMenu", _flat(Color(0.78, 0.62, 0.30, 0.22), Color(0, 0, 0, 0), 0, 2, 2.0))
	t.set_color("font_color", "PopupMenu", INK)
	t.set_color("font_hover_color", "PopupMenu", ACCENT)
	t.set_color("font_disabled_color", "PopupMenu", Color(0.50, 0.47, 0.42))
	t.set_color("font_separator_color", "PopupMenu", INK_SOFT)
	t.set_color("font_color", "TooltipLabel", INK)
	t.set_font("font", "TooltipLabel", body)
	t.set_stylebox("embedded_border", "Window", tooltip_style())
	t.set_stylebox("embedded_unfocused_border", "Window", tooltip_style())
	t.set_color("title_color", "Window", INK)
	t.set_font("title_font", "Window", title)

	# --- text
	t.set_color("font_color", "Label", INK)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0))
	t.set_type_variation("Title", "Label")
	t.set_font("font", "Title", title)
	t.set_font_size("font_size", "Title", 19)
	t.set_color("font_color", "Title", ACCENT)
	t.set_color("font_shadow_color", "Title", Color(0, 0, 0, 0.7))
	t.set_constant("shadow_offset_x", "Title", 1)
	t.set_constant("shadow_offset_y", "Title", 1)
	t.set_stylebox("normal", "Title", banner_style())
	t.set_type_variation("Heading", "Label")
	t.set_font("font", "Heading", caps)
	t.set_font_size("font_size", "Heading", 16)
	t.set_color("font_color", "Heading", ACCENT)
	t.set_type_variation("BarLabel", "Label")
	t.set_font("font", "BarLabel", bold)
	t.set_font_size("font_size", "BarLabel", 18)
	t.set_color("font_color", "BarLabel", CREAM)
	t.set_color("font_shadow_color", "BarLabel", Color(0, 0, 0, 0.75))
	t.set_constant("shadow_offset_x", "BarLabel", 1)
	t.set_constant("shadow_offset_y", "BarLabel", 1)
	t.set_type_variation("BarTitle", "Label")
	t.set_font("font", "BarTitle", title)
	t.set_font_size("font_size", "BarTitle", 18)
	t.set_color("font_color", "BarTitle", GOLD_TEXT)
	t.set_color("font_shadow_color", "BarTitle", Color(0, 0, 0, 0.8))
	t.set_constant("shadow_offset_x", "BarTitle", 1)
	t.set_constant("shadow_offset_y", "BarTitle", 1)
	t.set_color("default_color", "RichTextLabel", INK)
	t.set_font("normal_font", "RichTextLabel", body)
	t.set_font("bold_font", "RichTextLabel", bold)
	t.set_font("italics_font", "RichTextLabel", italic_font())

	# --- buttons: bevelled gold
	var bn := dark_box(PANEL_2, EDGE, 1, 12.0, 4.0, 0)
	var bh := dark_box(Color(0.24, 0.18, 0.11), Color(0.95, 0.78, 0.42), 1, 12.0, 4.0, 0)
	var bp := dark_box(PRESSED, Color(0.95, 0.78, 0.42), 1, 12.0, 4.0, 0)
	var bd := dark_box(Color(0.12, 0.11, 0.10, 0.9), Color(0.30, 0.27, 0.22), 1, 12.0, 4.0, 0)
	for typ in ["Button", "OptionButton", "MenuButton"]:
		t.set_stylebox("normal", typ, bn)
		t.set_stylebox("hover", typ, bh)
		t.set_stylebox("pressed", typ, bp)
		t.set_stylebox("hover_pressed", typ, bp)
		t.set_stylebox("disabled", typ, bd)
		t.set_stylebox("focus", typ, StyleBoxEmpty.new())
		t.set_font("font", typ, bold)
		t.set_font_size("font_size", typ, 16)
		t.set_color("font_color", typ, ON_GOLD)
		t.set_color("font_hover_color", typ, Color(1, 0.94, 0.80))
		t.set_color("font_pressed_color", typ, ACCENT)
		t.set_color("font_hover_pressed_color", typ, ACCENT)
		t.set_color("font_focus_color", typ, ON_GOLD)
		# light parchment on the grey plate: readable, still clearly unavailable
		# (screen check before "Kayser", owner's pick 2 Dec 2026)
		t.set_color("font_disabled_color", typ, Color(0.50, 0.47, 0.42))
		t.set_color("icon_normal_color", typ, Color(1, 1, 1))
	# Leather tabs (toggles, tab rows)
	t.set_type_variation("Tab", "Button")
	t.set_stylebox("normal", "Tab", dark_box(PANEL_2, EDGE_DIM, 1, 10.0, 3.0, 0))
	t.set_stylebox("hover", "Tab", dark_box(Color(0.22, 0.17, 0.11), EDGE, 1, 10.0, 3.0, 0))
	t.set_stylebox("pressed", "Tab", dark_box(PRESSED, EDGE, 1, 10.0, 3.0, 0))
	t.set_stylebox("hover_pressed", "Tab", dark_box(PRESSED, EDGE, 1, 10.0, 3.0, 0))
	t.set_stylebox("disabled", "Tab", dark_box(Color(0.10, 0.09, 0.08), Color(0.28, 0.25, 0.20), 1, 10.0, 3.0, 0))
	t.set_color("font_color", "Tab", INK_SOFT)
	t.set_color("font_hover_color", "Tab", Color(1, 0.95, 0.82))
	t.set_color("font_pressed_color", "Tab", ACCENT)
	t.set_color("font_hover_pressed_color", "Tab", ACCENT)
	t.set_color("font_disabled_color", "Tab", Color(0.7, 0.66, 0.6))
	# A bar button: no plate, cream text (top bar, side column)
	t.set_type_variation("BarButton", "Button")
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		t.set_stylebox(st, "BarButton", StyleBoxEmpty.new())
	t.set_font("font", "BarButton", title)
	t.set_font_size("font_size", "BarButton", 18)
	t.set_color("font_color", "BarButton", GOLD_TEXT)
	t.set_color("font_hover_color", "BarButton", Color(1, 0.93, 0.70))
	t.set_color("font_pressed_color", "BarButton", Color(1, 0.85, 0.5))
	t.set_color("font_hover_pressed_color", "BarButton", Color(1, 0.85, 0.5))
	t.set_color("font_outline_color", "BarButton", Color(0, 0, 0, 0.6))
	t.set_constant("outline_size", "BarButton", 2)

	# --- checks, inputs, sliders, scroll bars
	for typ in ["CheckBox", "CheckButton"]:
		t.set_icon("checked", typ, _tex("check_on.png"))
		t.set_icon("unchecked", typ, _tex("check_off.png"))
		t.set_icon("checked_disabled", typ, _tex("check_on.png"))
		t.set_icon("unchecked_disabled", typ, _tex("check_off.png"))
		t.set_icon("radio_checked", typ, _tex("check_on.png"))
		t.set_icon("radio_unchecked", typ, _tex("check_off.png"))
		for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			t.set_stylebox(st, typ, StyleBoxEmpty.new())
		t.set_color("font_color", typ, INK)
		t.set_color("font_hover_color", typ, ACCENT)
		t.set_color("font_pressed_color", typ, INK)
		t.set_color("font_hover_pressed_color", typ, ACCENT)
		t.set_color("font_focus_color", typ, INK)
		t.set_color("font_disabled_color", typ, Color(0.50, 0.47, 0.42))
	var field := _flat(Color(0.05, 0.045, 0.04, 0.95), EDGE_DIM, 1, 3, 4.0)
	for typ in ["LineEdit", "TextEdit", "SpinBox"]:
		t.set_stylebox("normal", typ, field)
		t.set_stylebox("focus", typ, _flat(Color(0.07, 0.06, 0.05, 1), ACCENT, 1, 3, 4.0))
		t.set_stylebox("read_only", typ, field)
		t.set_color("font_color", typ, INK)
		t.set_color("font_placeholder_color", typ, Color(0.62, 0.57, 0.47, 0.75))
		t.set_color("caret_color", typ, INK)
		t.set_color("selection_color", typ, Color(0.75, 0.55, 0.25, 0.45))
	var track := _flat(Color(0.22, 0.13, 0.08, 0.85), Color(0.55, 0.40, 0.20), 1, 4, 2.0)
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", _flat(Color(0.55, 0.14, 0.09), Color(0, 0, 0, 0), 0, 4, 2.0))
	t.set_stylebox("grabber_area_highlight", "HSlider", _flat(Color(0.66, 0.18, 0.11), Color(0, 0, 0, 0), 0, 4, 2.0))
	t.set_icon("grabber", "HSlider", _tex("grabber.png"))
	t.set_icon("grabber_highlight", "HSlider", _tex("grabber_hover.png"))
	for typ in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", typ, _flat(Color(0.30, 0.19, 0.11, 0.22), Color(0, 0, 0, 0), 0, 5, 2.0))
		t.set_stylebox("grabber", typ, _flat(Color(0.70, 0.52, 0.24, 0.9), Color(0.45, 0.30, 0.12), 1, 5, 2.0))
		t.set_stylebox("grabber_highlight", typ, _flat(Color(0.82, 0.64, 0.30, 1.0), Color(0.45, 0.30, 0.12), 1, 5, 2.0))
		t.set_stylebox("grabber_pressed", typ, _flat(Color(0.55, 0.14, 0.09, 1.0), Color(0.45, 0.30, 0.12), 1, 5, 2.0))
	var bar_bg := _flat(Color(0.22, 0.19, 0.15, 0.9), EDGE_DIM, 1, 3, 0.0)
	t.set_stylebox("background", "ProgressBar", bar_bg)
	t.set_stylebox("fill", "ProgressBar", _flat(EDGE, Color(0, 0, 0, 0), 0, 3, 0.0))
	t.set_color("font_color", "ProgressBar", INK)
	t.set_color("font_outline_color", "ProgressBar", Color(0, 0, 0, 0.8))
	t.set_constant("outline_size", "ProgressBar", 2)

	# --- separators: thin gold-brown lines
	for typ in ["HSeparator", "VSeparator"]:
		var ln := StyleBoxLine.new()
		ln.color = Color(0.60, 0.42, 0.18, 0.75)
		ln.thickness = 1
		ln.vertical = typ == "VSeparator"
		ln.grow_begin = -4.0
		ln.grow_end = -4.0
		t.set_stylebox("separator", typ, ln)
		t.set_constant("separation", typ, 8)

	# --- tabs (TabContainer / TabBar)
	for typ in ["TabContainer", "TabBar"]:
		t.set_stylebox("tab_selected", typ, dark_box(PRESSED, EDGE, 1, 10.0, 3.0, 0))
		t.set_stylebox("tab_unselected", typ, dark_box(PANEL_2, EDGE_DIM, 1, 10.0, 3.0, 0))
		t.set_stylebox("tab_hovered", typ, dark_box(Color(0.22, 0.17, 0.11), EDGE, 1, 10.0, 3.0, 0))
		t.set_stylebox("tab_disabled", typ, dark_box(Color(0.10, 0.09, 0.08), Color(0.28, 0.25, 0.20), 1, 10.0, 3.0, 0))
		t.set_color("font_selected_color", typ, ACCENT)
		t.set_color("font_unselected_color", typ, INK_SOFT)
		t.set_color("font_hovered_color", typ, Color(1, 0.95, 0.82))
	t.set_stylebox("panel", "TabContainer", card_style())

	# --- lists
	for typ in ["ItemList", "Tree"]:
		t.set_stylebox("panel", typ, card_style())
		t.set_color("font_color", typ, INK)
		t.set_color("font_selected_color", typ, ACCENT)
		t.set_stylebox("selected", typ, _flat(Color(0.78, 0.62, 0.30, 0.18)))
		t.set_stylebox("selected_focus", typ, _flat(Color(0.78, 0.62, 0.30, 0.26)))
	return t
