class_name RulingMeterBar
extends ProgressBar

# Shared 0..100 meter bar for Phase 20.8 ruling-system screens.
# Supports a named bar fill colour and thin vertical threshold tick marks
# (e.g. dark red for danger thresholds, gold for zenith thresholds).

const FILL_DARK_RED := Color(0.56, 0.12, 0.08)
const FILL_DARK_GOLD := Color(0.68, 0.48, 0.14)
const FILL_GREEN := Color(0.20, 0.48, 0.22)
const TICK_RED := Color(0.58, 0.08, 0.06, 0.95)
const TICK_GOLD := Color(0.84, 0.66, 0.22, 0.95)

var _ticks: Array = []

func _init() -> void:
	min_value = 0.0
	max_value = 100.0
	value = 0.0
	show_percentage = false
	custom_minimum_size = Vector2(0.0, 18.0)

func set_fill_color(col: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(3)
	add_theme_stylebox_override("fill", sb)

func set_ticks(tick_specs: Array) -> void:
	_ticks = tick_specs
	queue_redraw()

func _draw() -> void:
	if _ticks.is_empty() or size.x <= 1.0 or size.y <= 1.0:
		return
	var span := maxf(0.001, max_value - min_value)
	for spec in _ticks:
		if not (spec is Dictionary):
			continue
		var sd: Dictionary = spec
		var v := float(sd.get("value", 0.0))
		var col: Color = sd.get("color", TICK_RED)
		var frac := clampf((v - min_value) / span, 0.0, 1.0)
		var x := roundf(frac * size.x)
		draw_line(Vector2(x, 0.0), Vector2(x, size.y), col, 2.0)
