class_name BadgeDeclutter
extends RefCounted

## Phase 20.9 (owner's pick A, 3 Dec 2026): when zoomed out, army and fleet
## badges no longer pile on top of each other. Badges of one country that
## would overlap become one badge (the total, with a small count of how many
## armies or fleets), and badges of different countries are nudged apart.
##
## A badge is a Dictionary: "ids" (Array), "lead" (id of the biggest one),
## "p" (screen point), "map" (map point), "men" (men or ships), "label"
## (its text when alone), "key" (owner; only equal keys merge), "sel",
## "player", "enemy", "marker" ("B" battle, "S" siege, "R" retreat or "").
## "fleet" (bool) makes the merged text "TAG ships" instead of "12k".

const GAP := 2.0

static func men_text(men: int) -> String:
	return "%dk" % int((men + 500) / 1000) if men >= 1000 else str(men)

static func badge_width(txt: String, font_size: int, scale_factor: float) -> float:
	return maxf(26.0 * scale_factor, float(txt.length()) * float(font_size) * 0.62 + 12.0 * scale_factor)

## The text a (possibly merged) badge shows.
static func label_of(b: Dictionary) -> String:
	if (b["ids"] as Array).size() == 1:
		return str(b["label"])
	if bool(b.get("fleet", false)):
		return "%s %d" % [str(b.get("tag", "")), int(b["men"])]
	var marker: String = str(b.get("marker", ""))
	return men_text(int(b["men"])) + (" [" + marker + "]" if not marker.is_empty() else "")

static func rect_of(b: Dictionary, font_size: int, h: float, scale_factor: float) -> Rect2:
	var w := badge_width(label_of(b), font_size, scale_factor)
	var p: Vector2 = b["p"]
	return Rect2(p.x - w * 0.5, p.y - h * 0.5, w, h)

static func _marker_rank(m: String) -> int:
	match m:
		"B": return 3
		"S": return 2
		"R": return 1
	return 0

static func merge_and_spread(badges: Array, font_size: int, h: float, scale_factor: float) -> Array:
	# 1. Merge one country's overlapping badges (never the selected one).
	var groups: Array = []
	for b_v in badges:
		var b: Dictionary = (b_v as Dictionary).duplicate()
		b["n"] = 1
		var r := rect_of(b, font_size, h, scale_factor).grow(GAP)
		var merged := false
		if not bool(b["sel"]):
			for g in groups:
				if bool(g["sel"]) or str(g["key"]) != str(b["key"]):
					continue
				if not rect_of(g, font_size, h, scale_factor).grow(GAP).intersects(r):
					continue
				var n: int = int(g["n"])
				g["p"] = ((g["p"] as Vector2) * float(n) + (b["p"] as Vector2)) / float(n + 1)
				g["map"] = ((g["map"] as Vector2) * float(n) + (b["map"] as Vector2)) / float(n + 1)
				g["n"] = n + 1
				(g["ids"] as Array).append_array(b["ids"])
				if int(b["men"]) > int(g["lead_men"]):
					g["lead"] = b["lead"]
					g["lead_men"] = int(b["men"])
				g["men"] = int(g["men"]) + int(b["men"])
				if _marker_rank(str(b["marker"])) > _marker_rank(str(g["marker"])):
					g["marker"] = b["marker"]
				merged = true
				break
		if not merged:
			b["ids"] = (b["ids"] as Array).duplicate()
			b["lead_men"] = int(b["men"])
			groups.append(b)

	# 2. Place the most important first (selected, yours, enemies, biggest),
	# each nudged to the nearest free spot if it would cover one placed before.
	groups.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ka := [1 if bool(a["sel"]) else 0, 1 if bool(a["player"]) else 0, 1 if bool(a["enemy"]) else 0, int(a["men"])]
		var kb := [1 if bool(b["sel"]) else 0, 1 if bool(b["player"]) else 0, 1 if bool(b["enemy"]) else 0, int(b["men"])]
		for i in range(ka.size()):
			if ka[i] != kb[i]:
				return ka[i] > kb[i]
		return int(a["lead"]) < int(b["lead"]))
	var placed: Array = []
	for g in groups:
		var base := rect_of(g, font_size, h, scale_factor)
		var step_y := h + GAP
		var step_x := base.size.x * 0.5 + GAP
		var best := Vector2.ZERO
		for off in _offsets(step_x, step_y):
			var r := Rect2(base.position + off, base.size)
			var free := true
			for q in placed:
				if (q as Rect2).intersects(r):
					free = false
					break
			if free:
				best = off
				break
		g["p"] = (g["p"] as Vector2) + best
		placed.append(Rect2(base.position + best, base.size).grow(GAP * 0.5))
	return groups

# Below, above, right, left, then the diagonals and one ring further out.
static func _offsets(sx: float, sy: float) -> Array:
	var out: Array = [Vector2.ZERO]
	for ring in [1, 2]:
		var r := float(ring)
		out.append_array([
			Vector2(0, sy * r), Vector2(0, -sy * r), Vector2(sx * r, 0), Vector2(-sx * r, 0),
			Vector2(sx * r, sy * r), Vector2(-sx * r, sy * r), Vector2(sx * r, -sy * r), Vector2(-sx * r, -sy * r),
		])
	return out

## The small round count on a merged badge's top-right corner.
static func draw_count(canvas: CanvasItem, font: Font, rect: Rect2, count: int, font_size: int, ink: Color) -> void:
	var r := maxf(6.0, float(font_size) * 0.62)
	var c := Vector2(rect.end.x - 1.0, rect.position.y + 1.0)
	canvas.draw_circle(c, r, Color(0.96, 0.92, 0.82, 0.98))
	canvas.draw_arc(c, r, 0.0, TAU, 20, ink, 1.2, true)
	var fs := maxi(8, font_size - 2)
	var txt := str(count)
	canvas.draw_string(font, Vector2(c.x - r, c.y + float(fs) * 0.36), txt, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, ink)
