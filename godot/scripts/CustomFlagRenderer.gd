class_name CustomFlagRenderer
extends RefCounted

# Phase 27 part 2: Deterministic live procedural heraldry renderer for Custom Nations.
# Draws any CustomFlagDesign (5 shapes, 12 patterns, 18 charges, 3 RGB colours)
# into a crisp RGBA8 ImageTexture with dark-ink & gold-bevel frame matching Gez's
# Phase 20 shields. Used both in the live Designer preview and in Main.gd's
# _get_country_arms_texture() across every in-game screen.

const W := 144
const H := 108
const INK := Color(0.165, 0.125, 0.094, 1.0)
const GOLD_TRIM := Color(0.82, 0.65, 0.28, 0.92)


static func render_from_json(flag_json: String) -> ImageTexture:
	if flag_json.is_empty():
		return null
	var parsed: Variant = JSON.parse_string(flag_json)
	if not (parsed is Dictionary):
		return null
	return render_dict(parsed)


static func render_dict(spec: Dictionary) -> ImageTexture:
	var shape := str(spec.get("shape", "shield"))
	var pattern := str(spec.get("pattern", "verticalSplit"))
	var charge := str(spec.get("charge", "star"))
	var c1 := _rgb_color(spec.get("primaryColor", {}), Color(0.55, 0.13, 0.14))
	var c2 := _rgb_color(spec.get("secondaryColor", {}), Color(0.11, 0.20, 0.36))
	var cc := _rgb_color(spec.get("chargeColor", {}), Color(0.85, 0.66, 0.23))

	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	for y in range(H):
		var v := (float(y) + 0.5) / float(H)
		for x in range(W):
			var u := (float(x) + 0.5) / float(W)
			var sd := _shape_sdf(shape, u, v)
			if sd > 0.018:
				continue
			if sd > 0.0:
				# Outer dark ink outline
				img.set_pixel(x, y, INK)
				continue
			if sd > -0.014:
				# Inner subtle gold bevel trim
				img.set_pixel(x, y, GOLD_TRIM)
				continue

			var col := _pattern_color(pattern, u, v, c1, c2)
			if _in_charge(charge, u, v):
				col = cc

			# Subtle heraldic fabric/enamel shading (lighter top-left, richer bottom-right)
			var shade := 1.06 - 0.14 * (u * 0.45 + v * 0.55)
			img.set_pixel(x, y, Color(
				clampf(col.r * shade, 0.0, 1.0),
				clampf(col.g * shade, 0.0, 1.0),
				clampf(col.b * shade, 0.0, 1.0),
				1.0
			))

	return ImageTexture.create_from_image(img)


static func _rgb_color(d: Variant, fallback: Color) -> Color:
	if d is Dictionary:
		var r := float(d.get("r", d.get("red", int(fallback.r * 255.0)))) / 255.0
		var g := float(d.get("g", d.get("green", int(fallback.g * 255.0)))) / 255.0
		var b := float(d.get("b", d.get("blue", int(fallback.b * 255.0)))) / 255.0
		return Color(clampf(r, 0.0, 1.0), clampf(g, 0.0, 1.0), clampf(b, 0.0, 1.0), 1.0)
	return fallback


# Signed distance to shape boundary (<= 0 is inside, > 0 is outside).
static func _shape_sdf(shape: String, u: float, v: float) -> float:
	var pad := 0.04
	match shape:
		"banner":
			var dx := maxf(pad - u, u - (1.0 - pad))
			var dy := maxf(pad - v, v - (1.0 - pad))
			return maxf(dx, dy)
		"square":
			var dx := maxf(0.16 - u, u - 0.84)
			var dy := maxf(pad - v, v - (1.0 - pad))
			return maxf(dx, dy)
		"swallow":
			var notch := lerpf(0.76, 1.0 - pad, absf(v - 0.5) * 2.0)
			var dx := maxf(pad - u, u - notch)
			var dy := maxf(pad - v, v - (1.0 - pad))
			return maxf(dx, dy)
		"pennant":
			var right_edge := lerpf(1.0 - pad, pad, absf(v - 0.5) * 2.0)
			var dx := maxf(pad - u, u - right_edge)
			var dy := maxf(pad - v, v - (1.0 - pad))
			return maxf(dx, dy)
		_:
			# "shield" — classic heater shield
			if v < 0.46:
				var dx := maxf(0.08 - u, u - 0.92)
				var dy := pad - v
				return maxf(dx, dy)
			var t := clampf((v - 0.46) / 0.50, 0.0, 1.2)
			var half_w := 0.42 * sqrt(maxf(0.0, 1.0 - t * t))
			var dx := absf(u - 0.5) - half_w
			var dy := v - 0.96
			return maxf(dx, dy)


static func _pattern_color(pattern: String, u: float, v: float, c1: Color, c2: Color) -> Color:
	match pattern:
		"solid":
			return c1
		"verticalSplit":
			return c1 if u < 0.5 else c2
		"horizontalSplit":
			return c1 if v < 0.5 else c2
		"quarters":
			return c1 if ((u < 0.5) == (v < 0.5)) else c2
		"diagonal":
			return c1 if (u - v) < 0.0 else c2
		"diagonalReverse":
			return c1 if (u + v) < 1.0 else c2
		"chevron":
			var cy := 0.68 - absf(u - 0.5) * 0.85
			return c2 if absf(v - cy) < 0.11 else c1
		"cross":
			return c2 if (absf(u - 0.5) < 0.095 or absf(v - 0.5) < 0.12) else c1
		"saltire":
			var d1 := absf((u - 0.5) - (v - 0.5))
			var d2 := absf((u - 0.5) + (v - 0.5))
			return c2 if (d1 < 0.095 or d2 < 0.095) else c1
		"border":
			var inset := (u < 0.18 or u > 0.82 or v < 0.18 or v > 0.82)
			return c2 if inset else c1
		"horizontalStripes":
			return c1 if (int(floor(v * 6.0)) % 2 == 0) else c2
		"verticalStripes":
			return c1 if (int(floor(u * 6.0)) % 2 == 0) else c2
		_:
			return c1


static func _in_charge(charge: String, u: float, v: float) -> bool:
	if charge == "none" or charge.is_empty():
		return false
	# Aspect-corrected centred coordinates (-0.5..+0.5 vertically)
	var aspect := float(W) / float(H)
	var x := (u - 0.5) * aspect
	var y := (v - 0.48)
	var r := sqrt(x * x + y * y)

	match charge:
		"crescent":
			var outer := r < 0.26
			var inner := sqrt((x - 0.095) * (x - 0.095) + y * y) < 0.21
			return outer and not inner
		"star":
			return _in_star(x, y, 0.24, 0.10, 5)
		"crescentStar":
			var outer := sqrt((x + 0.07) * (x + 0.07) + y * y) < 0.24
			var inner := sqrt((x - 0.02) * (x - 0.02) + y * y) < 0.19
			if outer and not inner:
				return true
			return _in_star(x - 0.14, y, 0.11, 0.048, 5)
		"sun":
			if r < 0.13:
				return true
			if r < 0.27:
				var a := atan2(y, x)
				var ray := absf(sin(a * 6.0))
				return ray < (0.28 - (r - 0.13) * 1.4)
			return false
		"crossPlain":
			return (absf(x) < 0.06 and absf(y) < 0.26) or (absf(y) < 0.06 and absf(x) < 0.24)
		"crossPatriarchal":
			if absf(x) < 0.048 and absf(y) < 0.28:
				return true
			if absf(y + 0.13) < 0.036 and absf(x) < 0.13:
				return true
			if absf(y - 0.01) < 0.038 and absf(x) < 0.21:
				return true
			return false
		"crossMaltese":
			if r > 0.26 or r < 0.03:
				return false
			var ax := absf(x)
			var ay := absf(y)
			var in_h := ay < ax * 0.55 and ax < 0.25 and not (ax > 0.20 and ay < (ax - 0.20) * 1.8)
			var in_v := ax < ay * 0.55 and ay < 0.25 and not (ay > 0.20 and ax < (ay - 0.20) * 1.8)
			return in_h or in_v
		"sword":
			if absf(x) < 0.028 and y > -0.27 and y < 0.14:
				return true
			if absf(y - 0.14) < 0.026 and absf(x) < 0.12:
				return true
			if absf(x) < 0.024 and y >= 0.14 and y < 0.26:
				return true
			return false
		"zulfiqar":
			# Forked-tip sword
			if y > -0.27 and y < -0.15 and absf(x) < 0.065 and absf(x) > 0.018:
				return true
			if absf(x) < 0.038 and y >= -0.15 and y < 0.14:
				return true
			if absf(y - 0.14) < 0.028 and absf(x) < 0.13:
				return true
			if absf(x) < 0.026 and y >= 0.14 and y < 0.26:
				return true
			return false
		"crown":
			if y > 0.06 and y < 0.15 and absf(x) < 0.22:
				return true
			if y > -0.14 and y <= 0.06 and absf(x) < 0.22:
				var peaks := 0.06 - absf(sin((x + 0.22) * PI / 0.146)) * 0.19
				return y > peaks
			return false
		"eagle":
			# Stylized heraldic spread eagle silhouette
			if absf(x) < 0.055 and y > -0.20 and y < 0.18:
				return true
			if absf(x) < 0.045 and y <= -0.18 and y > -0.25:
				return true
			if absf(x) >= 0.04 and absf(x) < 0.27 and y > -0.14 and y < 0.07:
				var wing_top := -0.14 + (absf(x) - 0.04) * 0.25
				var wing_bot := 0.06 - (absf(x) - 0.04) * 0.35
				return y > wing_top and y < wing_bot
			if absf(x) < 0.12 and y >= 0.14 and y < 0.24:
				return absf(x) < (y - 0.10) * 0.9
			return false
		"lion":
			# Stylized rampant heraldic lion silhouette
			var body := ((x * x) / 0.012 + ((y - 0.02) * (y - 0.02)) / 0.028) < 1.0
			var head := sqrt((x + 0.03) * (x + 0.03) + (y + 0.16) * (y + 0.16)) < 0.075
			var paw := absf(y + 0.08) < 0.035 and x > -0.20 and x < -0.02
			var tail := absf(sqrt((x - 0.11) * (x - 0.11) + (y + 0.02) * (y + 0.02)) - 0.09) < 0.022 and x > 0.08
			var leg := absf(x - 0.05) < 0.04 and y > 0.10 and y < 0.24
			return body or head or paw or tail or leg
		"lotus":
			if y > 0.08 and y < 0.15 and absf(x) < 0.20:
				return true
			for a_deg in [-55.0, -28.0, 0.0, 28.0, 55.0]:
				var a := deg_to_rad(a_deg)
				var rx := x * cos(a) + (y - 0.06) * sin(a)
				var ry := -x * sin(a) + (y - 0.06) * cos(a) + 0.12
				if (rx * rx) / 0.0028 + (ry * ry) / 0.018 < 1.0:
					return true
			return false
		"wheel":
			if absf(r - 0.21) < 0.032 or r < 0.055:
				return true
			if r < 0.21:
				var a := atan2(y, x)
				return absf(sin(a * 4.0)) < 0.14
			return false
		"parasol":
			var dome := y < 0.0 and y > -0.22 and absf(x) < 0.24 and (y > -0.22 + (x * x) * 3.8)
			var pole := absf(x) < 0.022 and y >= 0.0 and y < 0.24
			return dome or pole
		"tamga":
			# Classic nomadic fork/trident tamga
			var stem := absf(x) < 0.028 and y > -0.02 and y < 0.24
			var bar := absf(y + 0.02) < 0.028 and absf(x) < 0.16
			var prongs := y > -0.22 and y <= -0.02 and (absf(absf(x) - 0.14) < 0.028 or absf(x) < 0.026)
			return stem or bar or prongs
		"mon":
			# Japanese round family crest (ring + inner triple-dot / circle)
			if absf(r - 0.22) < 0.032:
				return true
			if r < 0.085:
				return true
			return false
		_:
			return false


static func _in_star(x: float, y: float, r_outer: float, r_inner: float, points: int) -> bool:
	var r := sqrt(x * x + y * y)
	if r > r_outer:
		return false
	if r < r_inner:
		return true
	var a := atan2(y, x) + PI * 0.5
	var sector := TAU / float(points)
	var local_a := fposmod(a, sector)
	var half := sector * 0.5
	var t := absf(local_a - half) / half
	var edge_r := lerpf(r_inner, r_outer, t)
	return r <= edge_r
