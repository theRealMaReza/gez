class_name Portrait3D
extends Node

# Phase 29: On-demand 3D full-body & cropped portrait renderer (Style B —
# Stylized Oil Realism, owner's pick 5 Dec 2026).
#
# Renders each character ONCE in a small hidden SubViewport (280x520) from
# their 36 GezCore diploid genes, age, weight, role pose, culture/faith/rank
# wardrobe, and overlays, then crops head-and-shoulders (120x150) from the
# exact same render and caches both textures in an LRU cache (max 128 people,
# ~70 MB RAM on an 8 GB M1 Mac). Only characters actually shown on screen are
# rendered; one character per frame keeps scrolling and panel opens smooth.

const BASE_GLB := "res://assets/portraits/base_human.glb"
const WARDROBE_GLB := "res://assets/portraits/wardrobe.glb"
const SKIN_SHADER_PATH := "res://shaders/portrait_skin.gdshader"
const EYE_SHADER_PATH := "res://shaders/portrait_eye.gdshader"

const FULL_W := 280
const FULL_H := 520
const SMALL_W := 120
const SMALL_H := 150
const MAX_CACHE := 128
const STYLE_MODE := 1  # Owner's pick: Style B (Stylized Oil Realism)

static var _singleton: Node = null
static var _cache: Dictionary = {}       # cache_key -> {"full": ImageTexture, "small": ImageTexture}
static var _cache_order: Array[String] = []
static var _queue: Array[Dictionary] = [] # pending render jobs
static var _busy: bool = false

var _skin_shader: Shader
var _eye_shader: Shader
var _vp: SubViewport
var _cam: Camera3D
var _env: Environment
var _key_light: DirectionalLight3D
var _fill_light: DirectionalLight3D
var _rim_light: DirectionalLight3D
var _stage: Node3D
var _bg_mesh: MeshInstance3D
var _bg_mat: StandardMaterial3D

var _base_scene: Node3D
var _body_mesh: MeshInstance3D
var _skeleton: Skeleton3D
var _wardrobe_meshes: Dictionary = {}
var _ready_ok: bool = false


static func is_available() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	return FileAccess.file_exists(BASE_GLB) and FileAccess.file_exists(WARDROBE_GLB)


static func ensure(host: Node) -> Node:
	if _singleton != null and is_instance_valid(_singleton):
		return _singleton
	if not is_available():
		return null
	var tree := host.get_tree()
	if tree == null or tree.root == null:
		return null
	var p: Node = new()
	p.name = "GezPortrait3DStage"
	tree.root.add_child(p)
	p.call("_init_stage")
	_singleton = p
	return p


static func cache_key_for(ch: Dictionary) -> String:
	var age := int(ch.get("age", 30))
	var age_bucket := age if age < 16 else (age / 5) * 5
	var genes_arr: Array = ch.get("genes", [])
	var g_sig := ""
	if genes_arr.size() >= 36:
		g_sig = "%d_%d_%d_%d_%d" % [int(genes_arr[11]), int(genes_arr[20]), int(genes_arr[22]), int(genes_arr[23]), int(genes_arr[26])]
	return "%s|%s|%d|%s|%s|%s|%s|%s|%d|%d|%d|%d|%d|%d|%s" % [
		str(ch.get("key", "")),
		str(ch.get("characterIndex", -1)),
		age_bucket,
		"f" if bool(ch.get("female", false)) else "m",
		str(ch.get("cultureFamily", "")),
		str(ch.get("religionFamily", "")),
		str(ch.get("courtTag", "")),
		str(ch.get("portraitRank", "")),
		int(ch.get("effectiveWeight", 128)) / 12,
		int(ch.get("scarLevel", 0)),
		1 if bool(ch.get("hasEyePatch", false)) else 0,
		1 if bool(ch.get("isMourning", false)) else 0,
		1 if bool(ch.get("isIll", false)) else 0,
		1 if bool(ch.get("isPrisoner", false)) or bool(ch.get("isExile", false)) else 0,
		g_sig,
	]


static func request(host: Node, ch: Dictionary, target: TextureRect, full_body: bool) -> bool:
	var mgr: Node = ensure(host)
	if mgr == null or not bool(mgr.get("_ready_ok")):
		return false
	var ckey := cache_key_for(ch)
	if _cache.has(ckey):
		var entry: Dictionary = _cache[ckey]
		target.texture = entry["full"] if full_body else entry["small"]
		return true
	_queue.append({"key": ckey, "ch": ch.duplicate(true), "target": target, "full_body": full_body})
	if not _busy:
		mgr.call_deferred("_drain_queue")
	return true


func _init_stage() -> void:
	_skin_shader = load(SKIN_SHADER_PATH)
	_eye_shader = load(EYE_SHADER_PATH)
	if _skin_shader == null or _eye_shader == null:
		return

	_vp = SubViewport.new()
	_vp.size = Vector2i(FULL_W, FULL_H)
	_vp.transparent_bg = false
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.own_world_3d = true
	add_child(_vp)

	var world_env := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.07, 0.06, 0.05)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.36, 0.32, 0.29)
	_env.ambient_light_energy = 0.28
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	world_env.environment = _env
	_vp.add_child(world_env)

	_cam = Camera3D.new()
	_cam.fov = 26.0
	_cam.near = 0.1
	_cam.far = 30.0
	_vp.add_child(_cam)

	_key_light = DirectionalLight3D.new()
	_key_light.rotation_degrees = Vector3(-24.0, 32.0, 0.0)
	_key_light.light_color = Color(1.0, 0.93, 0.84)
	_key_light.light_energy = 1.05
	_key_light.shadow_enabled = true
	_vp.add_child(_key_light)

	_fill_light = DirectionalLight3D.new()
	_fill_light.rotation_degrees = Vector3(-10.0, -48.0, 0.0)
	_fill_light.light_color = Color(0.58, 0.65, 0.78)
	_fill_light.light_energy = 0.26
	_vp.add_child(_fill_light)

	_rim_light = DirectionalLight3D.new()
	_rim_light.rotation_degrees = Vector3(-18.0, 152.0, 0.0)
	_rim_light.light_color = Color(0.98, 0.85, 0.64)
	_rim_light.light_energy = 0.50
	_vp.add_child(_rim_light)

	_stage = Node3D.new()
	_vp.add_child(_stage)

	_bg_mesh = MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(5.0, 5.0)
	_bg_mesh.mesh = q
	_bg_mesh.position = Vector3(0.0, 1.0, -1.4)
	_bg_mesh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_bg_mat = StandardMaterial3D.new()
	_bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bg_mesh.material_override = _bg_mat
	_vp.add_child(_bg_mesh)

	_base_scene = _load_glb(BASE_GLB)
	if _base_scene == null:
		return
	_stage.add_child(_base_scene)
	_skeleton = _find_first_of_type(_base_scene, "Skeleton3D") as Skeleton3D
	_body_mesh = _find_first_of_type(_base_scene, "MeshInstance3D") as MeshInstance3D

	var ward_root := _load_glb(WARDROBE_GLB)
	if ward_root != null:
		var w_meshes: Array = []
		_collect_meshes(ward_root, w_meshes)
		for m in w_meshes:
			var mi := m as MeshInstance3D
			var dup := MeshInstance3D.new()
			dup.name = mi.name
			dup.mesh = mi.mesh
			dup.skin = mi.skin
			dup.visible = false
			_skeleton.add_child(dup)
			dup.skeleton = NodePath("..")
			_wardrobe_meshes[mi.name] = dup
		ward_root.queue_free()

	_ready_ok = _skeleton != null and _body_mesh != null


func _load_glb(res_path: String) -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var abs_path := ProjectSettings.globalize_path(res_path)
	var err := doc.append_from_file(abs_path, state)
	if err != OK:
		return null
	return doc.generate_scene(state) as Node3D


func _find_first_of_type(node: Node, type_name: String) -> Node:
	if node.get_class() == type_name:
		return node
	for c in node.get_children():
		var hit := _find_first_of_type(c, type_name)
		if hit != null:
			return hit
	return null


func _collect_meshes(node: Node, out: Array) -> void:
	if node is MeshInstance3D:
		out.append(node)
	for c in node.get_children():
		_collect_meshes(c, out)


func _drain_queue() -> void:
	if _busy:
		return
	_busy = true
	while not _queue.is_empty():
		var job: Dictionary = _queue.pop_front()
		var ckey: String = job["key"]
		var target: Variant = job["target"]
		if target == null or not is_instance_valid(target):
			continue
		if not _cache.has(ckey):
			var imgs := await render_pair_sync(job["ch"])
			var entry := {
				"full": ImageTexture.create_from_image(imgs["full"]),
				"small": ImageTexture.create_from_image(imgs["small"]),
			}
			_put_cache(ckey, entry)
		if is_instance_valid(target):
			var entry: Dictionary = _cache[ckey]
			(target as TextureRect).texture = entry["full"] if bool(job["full_body"]) else entry["small"]
	_busy = false


func _put_cache(ckey: String, entry: Dictionary) -> void:
	if not _cache.has(ckey):
		_cache_order.append(ckey)
	_cache[ckey] = entry
	while _cache_order.size() > MAX_CACHE:
		var evict: String = str(_cache_order.pop_front())
		_cache.erase(evict)


## Synchronously render both the full-body (280x520) and cropped head-and-shoulders
## (120x150) Image pair for a character dictionary. Used by both runtime cache and CI shots.
func render_pair_sync(ch: Dictionary) -> Dictionary:
	_configure_character(ch)
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var full_img := _vp.get_texture().get_image()
	var small_img := _crop_head_and_shoulders(full_img, ch)
	return {"full": full_img, "small": small_img}


# ------------------------------------------------------------------ gene & wardrobe mapping

func _genes_for(ch: Dictionary) -> Array[int]:
	var raw: Array = ch.get("genes", [])
	var out: Array[int] = []
	if raw.size() >= 36:
		for i in range(36):
			out.append(clampi(int(raw[i]), 0, 255))
		return out
	# Deterministic fallback when called from tools without GezCore genes
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(ch.get("key", "fallback")))
	for i in range(36):
		out.append(rng.randi_range(96, 160))
	return out


func _g(genes: Array[int], idx: int) -> float:
	return float(genes[idx]) / 255.0


func _gsigned(genes: Array[int], idx: int) -> float:
	return (float(genes[idx]) / 127.5) - 1.0


func _skin_color(melanin: float, warmth: float, is_ill: bool, is_alive: bool) -> Color:
	# Smooth realistic spectrum from very fair (0.0) -> olive (0.35) -> tan/brown (0.65) -> deep (1.0)
	var fair := Color(0.90, 0.74, 0.63)
	var olive := Color(0.80, 0.63, 0.48)
	var brown := Color(0.56, 0.37, 0.25)
	var deep := Color(0.28, 0.17, 0.11)
	var c: Color
	if melanin < 0.35:
		c = fair.lerp(olive, melanin / 0.35)
	elif melanin < 0.68:
		c = olive.lerp(brown, (melanin - 0.35) / 0.33)
	else:
		c = brown.lerp(deep, (melanin - 0.68) / 0.32)
	# Subtle warmth shift (cool rosy vs warm golden)
	c.r = clampf(c.r + (warmth - 0.5) * 0.04, 0.05, 0.96)
	c.g = clampf(c.g + (warmth - 0.5) * 0.03, 0.05, 0.94)
	c.b = clampf(c.b - (warmth - 0.5) * 0.05, 0.04, 0.90)
	if is_ill:
		c = c.lerp(Color(0.64, 0.68, 0.58), 0.35)
	if not is_alive:
		c = c.lerp(Color(0.55, 0.52, 0.48), 0.45)
	return c


func _hair_color(val: float, age: int) -> Color:
	var blonde := Color(0.76, 0.61, 0.34)
	var auburn := Color(0.46, 0.22, 0.12)
	var chestnut := Color(0.28, 0.16, 0.09)
	var dark := Color(0.11, 0.08, 0.07)
	var c: Color
	if val < 0.28:
		c = blonde.lerp(auburn, val / 0.28)
	elif val < 0.58:
		c = auburn.lerp(chestnut, (val - 0.28) / 0.30)
	else:
		c = chestnut.lerp(dark, (val - 0.58) / 0.42)
	if age >= 65:
		return c.lerp(Color(0.84, 0.82, 0.79), clampf((age - 58) / 14.0, 0.55, 0.96))
	if age >= 45:
		return c.lerp(Color(0.58, 0.56, 0.54), clampf((age - 45) / 22.0, 0.0, 0.65))
	return c


func _eye_color(val: float, is_blind: bool) -> Color:
	if is_blind:
		return Color(0.62, 0.64, 0.66)
	var blue := Color(0.26, 0.44, 0.64)
	var green := Color(0.26, 0.48, 0.30)
	var hazel := Color(0.42, 0.34, 0.18)
	var brown := Color(0.24, 0.15, 0.09)
	if val < 0.30:
		return blue.lerp(green, val / 0.30)
	if val < 0.58:
		return green.lerp(hazel, (val - 0.30) / 0.28)
	return hazel.lerp(brown, (val - 0.58) / 0.42)


func _backdrop_colors(religion_family: String, rank: String, is_prisoner: bool) -> Array:
	if is_prisoner:
		return [Color(0.12, 0.13, 0.15), Color(0.04, 0.04, 0.05)]
	var royal := rank == "ruler" or rank == "heir"
	match religion_family:
		"christian":
			return [Color(0.24, 0.18, 0.12), Color(0.08, 0.06, 0.05)] if royal else [Color(0.16, 0.14, 0.12), Color(0.06, 0.05, 0.05)]
		"muslim":
			return [Color(0.12, 0.22, 0.18), Color(0.05, 0.08, 0.07)] if royal else [Color(0.12, 0.16, 0.15), Color(0.05, 0.06, 0.06)]
		"eastern", "confucian", "buddhist", "shinto":
			return [Color(0.26, 0.13, 0.10), Color(0.08, 0.05, 0.04)] if royal else [Color(0.18, 0.14, 0.11), Color(0.06, 0.05, 0.04)]
		"dharmic":
			return [Color(0.26, 0.17, 0.10), Color(0.09, 0.06, 0.04)] if royal else [Color(0.18, 0.14, 0.10), Color(0.07, 0.05, 0.04)]
		_:
			return [Color(0.18, 0.15, 0.13), Color(0.07, 0.06, 0.05)]


static func _look_group(culture_family: String, religion_family: String) -> String:
	var muslim := religion_family == "muslim"
	match culture_family:
		"iberian", "french", "dutch", "british", "gaelic", "german", "nordic", "italian", "finnic", "baltic":
			return "arab" if muslim else "west"
		"west_slavic", "magyar":
			return "central"
		"east_slavic", "south_slavic", "hellenic", "eastern_romance", "kartvelian", "armenian", "albanian", "caucasian":
			return "turk" if muslim else "orthodox"
		"oghuz", "kipchak", "central_asian_turkic", "siberian_turkic", "turkic":
			return "turk" if muslim else "steppe"
		"volga_ural", "mongolic", "tungusic":
			return "steppe"
		"iranian":
			return "iran"
		"arab", "maghrebi", "berber", "jewish":
			return "arab"
		"indo_aryan", "dravidian", "sinhalese", "himalayan":
			return "indian"
		"ethiopian", "cushitic":
			return "arab" if muslim else "ethiopian"
		"nilo_saharan", "bantu", "west_african", "mande", "akan", "yoruba", "sahelian", "congolese", "khoisan":
			return "african"
		"sinitic", "korean", "vietic":
			return "ming"
		"japanese":
			return "japan"
		"tibeto_burman", "austroasiatic", "tai", "austronesian":
			return "ming"
	return "arab" if muslim else "west"


func _pick_wardrobe(ch: Dictionary, genes: Array[int]) -> Dictionary:
	var female := bool(ch.get("female", false))
	var age := int(ch.get("age", 30))
	var rank := str(ch.get("portraitRank", "ruler" if bool(ch.get("isRuler", false)) else "court"))
	var royal := rank == "ruler"
	var heir := rank == "heir"
	var tag := str(ch.get("courtTag", ""))
	var cfam := str(ch.get("cultureFamily", ""))
	var rfam := str(ch.get("religionFamily", ""))
	var pose := str(ch.get("rolePose", ""))
	var is_prisoner := bool(ch.get("isPrisoner", false))
	var is_exile := bool(ch.get("isExile", false))
	var is_mourning := bool(ch.get("isMourning", false))

	var group := _look_group(cfam, rfam)

	# Determine pose if not explicitly passed
	if pose.is_empty():
		if is_prisoner or is_exile:
			pose = "prisoner"
		elif age < 14:
			pose = "child"
		elif tag == "PAP" and royal:
			pose = "cleric"
		elif royal:
			pose = "ruler"
		else:
			pose = "courtier"

	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(ch.get("key", "")) + "_cloth")

	var outfit := "outfit_western_court"
	var hat := ""
	var hair := "hair_long" if female else "hair_short"
	var beard := ""
	var prop := ""
	var primary_col := Color(0.46, 0.10, 0.12)

	var royal_cols := [Color(0.52, 0.08, 0.10), Color(0.14, 0.24, 0.48), Color(0.36, 0.14, 0.42), Color(0.12, 0.34, 0.22)]
	var court_cols := [Color(0.22, 0.32, 0.24), Color(0.34, 0.24, 0.16), Color(0.18, 0.26, 0.40), Color(0.42, 0.20, 0.18), Color(0.28, 0.28, 0.32)]
	primary_col = royal_cols[rng.randi_range(0, royal_cols.size() - 1)] if (royal or heir) else court_cols[rng.randi_range(0, court_cols.size() - 1)]

	if female:
		outfit = "outfit_women_gown"
		if age >= 14:
			hat = "hat_queen_crown" if royal else "hat_women_veil"
	elif pose == "commander":
		outfit = "outfit_commander_armour"
		prop = "prop_ottoman_sword"
	else:
		match group:
			"turk":
				outfit = "outfit_ottoman_kaftan"
				hat = "hat_ottoman_prince_cap" if age < 14 else "hat_ottoman_kavuk"
				if royal:
					primary_col = Color(0.52, 0.08, 0.10)
					prop = "prop_ottoman_sword"
			"iran":
				outfit = "outfit_ottoman_kaftan"
				hat = "hat_ottoman_prince_cap" if age < 14 else "hat_persian_taj"
			"arab":
				outfit = "outfit_ottoman_kaftan"
				hat = "hat_mamluk_turban" if (tag == "MAM" or royal) else "hat_ottoman_kavuk"
			"orthodox":
				outfit = "outfit_byzantine_court" if royal else "outfit_western_court"
				hat = "hat_byzantine_crown" if royal else "hat_western_bonnet"
				hair = "hair_long"
			"steppe":
				outfit = "outfit_steppe_deel"
				hat = "hat_steppe_fur"
			"ming":
				outfit = "outfit_ming_official"
				hat = "hat_ming_wushamao"
				primary_col = Color(0.64, 0.11, 0.09) if (royal or rank == "court") else Color(0.14, 0.26, 0.46)
				prop = "prop_ming_hu"
			"japan":
				outfit = "outfit_japanese_court"
				hat = "hat_japanese_eboshi"
				primary_col = Color(0.12, 0.12, 0.16)
			"ethiopian":
				outfit = "outfit_african_royal"
				primary_col = Color(0.92, 0.90, 0.85)
				hat = "hat_ethiopian_crown" if royal else "hat_african_headwrap"
			"african":
				outfit = "outfit_african_royal"
				primary_col = Color(0.86, 0.72, 0.34) if royal else Color(0.88, 0.85, 0.78)
				hat = "hat_african_headwrap"
			"indian":
				outfit = "outfit_ottoman_kaftan"
				hat = "hat_ottoman_kavuk"
				primary_col = Color(0.76, 0.44, 0.12) if royal else Color(0.58, 0.18, 0.16)
			_:
				# Western / Central European & Papal & Venetian
				if tag == "PAP" and royal:
					outfit = "outfit_papal"
					primary_col = Color(0.93, 0.91, 0.87)
					hat = "hat_papal_tiara"
					hair = "hair_tonsure"
					prop = "prop_papal_staff"
				elif tag == "VEN" and royal:
					outfit = "outfit_western_court"
					primary_col = Color(0.72, 0.56, 0.20)
					hat = "hat_venetian_corno"
				else:
					outfit = "outfit_western_court"
					hat = "hat_western_crown" if royal else ("hat_western_bonnet" if age >= 16 else "")
					if royal:
						prop = "prop_ottoman_sword"

	# Facial hair from beardThickness gene + age + culture
	if not female and age >= 17 and not (tag == "PAP" and royal):
		var bt := _g(genes, 25)
		if group in ["ming", "japan"]:
			if bt > 0.28:
				beard = "beard_ming_wispy"
		elif group == "orthodox":
			beard = "beard_long" if bt > 0.65 else ("beard_ottoman_trimmed" if bt > 0.30 else "")
		elif group in ["turk", "iran", "arab", "indian"]:
			beard = "beard_ottoman_trimmed" if bt > 0.35 else ("beard_moustache" if bt > 0.22 else "")
		else:
			if bt > 0.72:
				beard = "beard_ottoman_trimmed"
			elif bt > 0.52 and group in ["central", "steppe"]:
				beard = "beard_moustache"

	# Mourning darkens clothing to charcoal/black
	if is_mourning:
		primary_col = Color(0.11, 0.11, 0.12)
	if is_prisoner:
		hat = ""
		prop = ""
		primary_col = Color(0.24, 0.22, 0.20)
	elif is_exile:
		hat = ""
		prop = ""
		primary_col = Color(0.18, 0.16, 0.15)

	return {
		"outfit": outfit,
		"outfit_primary": primary_col,
		"hat": hat,
		"hair": hair,
		"beard": beard,
		"prop": prop,
		"pose": pose,
	}


func _build_shapes(ch: Dictionary, genes: Array[int]) -> Dictionary:
	var female := bool(ch.get("female", false))
	var age := int(ch.get("age", 30))
	var eff_w := float(int(ch.get("effectiveWeight", int(genes[28])))) / 255.0

	var shapes: Dictionary = {}
	if female:
		shapes["macro_female"] = 1.0
	if age >= 45:
		var old_t := clampf((age - 42.0) / 33.0, 0.0, 1.0)
		shapes["macro_old"] = old_t
		shapes["gene_face_age"] = old_t * 0.95
		shapes["gene_eye_bags"] = old_t * 0.85
		shapes["gene_cheeks_sunken"] = old_t * 0.55
	if age < 14:
		var child_t := clampf((14.0 - age) / 10.0, 0.0, 1.0)
		shapes["gene_face_round"] = 0.65 * child_t
		shapes["gene_cheeks_full"] = 0.55 * child_t
		shapes["gene_eye_big"] = 0.45 * child_t
		shapes["gene_jaw_narrow"] = 0.35 * child_t

	# Weight & muscularity
	if eff_w > 0.55:
		shapes["macro_heavy"] = (eff_w - 0.55) / 0.45
		shapes["gene_face_fat"] = (eff_w - 0.55) / 0.55
	elif eff_w < 0.45:
		shapes["macro_thin"] = (0.45 - eff_w) / 0.45
		shapes["gene_face_gaunt"] = (0.45 - eff_w) / 0.55
	var musc := _g(genes, 27)
	if musc > 0.55:
		shapes["macro_muscular"] = (musc - 0.55) / 0.45

	# Cranial ancestry proportions
	shapes["macro_caucasian"] = _g(genes, 30) * 0.85
	shapes["macro_east_asian"] = _g(genes, 31) * 0.92
	shapes["macro_african"] = _g(genes, 32) * 0.90

	# 20 Facial genes -> blend shapes
	var fw := _gsigned(genes, 0)
	if fw > 0: shapes["gene_face_wide"] = fw * 0.75
	else: shapes["gene_face_narrow"] = -fw * 0.75

	var fl := _gsigned(genes, 1)
	if fl > 0: shapes["gene_face_long"] = fl * 0.70

	var rs := _gsigned(genes, 2)
	if rs > 0.1: shapes["gene_face_square"] = rs * 0.65
	elif rs < -0.1 and age >= 14: shapes["gene_face_round"] = -rs * 0.65

	var jw := _gsigned(genes, 3)
	if jw > 0: shapes["gene_jaw_wide"] = jw * 0.75
	else: shapes["gene_jaw_narrow"] = -jw * 0.75

	var cl := _gsigned(genes, 4)
	if cl > 0: shapes["gene_chin_long"] = cl * 0.70
	var cp := _gsigned(genes, 5)
	if cp > 0: shapes["gene_chin_prominent"] = cp * 0.85
	else: shapes["gene_chin_receded"] = -cp * 0.70
	if _g(genes, 6) > 0.72:
		shapes["gene_chin_cleft"] = (_g(genes, 6) - 0.72) / 0.28

	var cb := _gsigned(genes, 7)
	if cb > 0: shapes["gene_cheekbones_high"] = cb * 0.80
	var cf := _gsigned(genes, 8)
	if cf > 0 and age >= 14: shapes["gene_cheeks_full"] = cf * 0.70
	elif cf < 0: shapes["gene_cheeks_sunken"] = maxf(float(shapes.get("gene_cheeks_sunken", 0.0)), -cf * 0.70)

	var nl := _gsigned(genes, 9)
	if nl > 0: shapes["gene_nose_long"] = nl * 0.80
	else: shapes["gene_nose_short"] = -nl * 0.70
	var nw := _gsigned(genes, 10)
	if nw > 0: shapes["gene_nose_wide"] = nw * 0.75
	else: shapes["gene_nose_narrow"] = -nw * 0.75
	var nb := _gsigned(genes, 11)
	if nb > 0.15: shapes["gene_nose_aquiline"] = nb * 1.05
	elif nb < -0.15: shapes["gene_nose_upturned"] = -nb * 0.85
	var np := _gsigned(genes, 12)
	if np > 0: shapes["gene_nose_prominent"] = np * 0.80

	var es := _gsigned(genes, 13)
	if es > 0 and age >= 14: shapes["gene_eye_big"] = es * 0.70
	elif es < 0: shapes["gene_eye_small"] = -es * 0.70
	var et := _gsigned(genes, 14)
	if et > 0: shapes["gene_eye_tilt_up"] = et * 0.75
	else: shapes["gene_eye_tilt_down"] = -et * 0.75
	if _g(genes, 15) > 0.35:
		shapes["gene_eye_epicanthus"] = (_g(genes, 15) - 0.35) / 0.65

	var bh := _gsigned(genes, 16)
	if bh > 0: shapes["gene_brow_high"] = bh * 0.75
	else: shapes["gene_brow_low"] = -bh * 0.75
	if _gsigned(genes, 17) > 0:
		shapes["gene_forehead_high"] = _gsigned(genes, 17) * 0.75

	var lf := _gsigned(genes, 18)
	if lf > 0: shapes["gene_lips_full"] = lf * 0.75
	else: shapes["gene_lips_thin"] = -lf * 0.75
	if _gsigned(genes, 19) > 0:
		shapes["gene_ears_big"] = _gsigned(genes, 19) * 0.70

	return shapes


func _make_style_mat(col: Color, roughness: float, metallic: float, skin_warmth: float, wrinkle: float) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = _skin_shader
	sm.set_shader_parameter("base_color", col)
	sm.set_shader_parameter("shadow_tint", col * Color(0.55, 0.36, 0.30))
	sm.set_shader_parameter("roughness_val", roughness)
	sm.set_shader_parameter("metallic_val", metallic)
	sm.set_shader_parameter("style_mode", STYLE_MODE)
	sm.set_shader_parameter("skin_warmth", skin_warmth)
	sm.set_shader_parameter("age_wrinkle", wrinkle)
	return sm


func _make_eye_mat(iris_col: Color) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = _eye_shader
	sm.set_shader_parameter("iris_color", iris_col)
	return sm


func _set_bone_deg(bone_name: String, euler_deg: Vector3) -> void:
	var idx := _skeleton.find_bone(bone_name)
	if idx < 0:
		return
	var q := Quaternion.from_euler(Vector3(deg_to_rad(euler_deg.x), deg_to_rad(euler_deg.y), deg_to_rad(euler_deg.z)))
	_skeleton.set_bone_pose_rotation(idx, _skeleton.get_bone_rest(idx).basis.get_rotation_quaternion() * q)


func _apply_pose(pose_name: String) -> void:
	_skeleton.reset_bone_poses()
	_base_scene.rotation_degrees = Vector3(0.0, 14.0, 0.0)

	match pose_name:
		"ruler":
			_set_bone_deg("spine_02", Vector3(-2.0, -4.0, 0.0))
			_set_bone_deg("head", Vector3(2.0, -10.0, 0.0))
			_set_bone_deg("upperarm_l", Vector3(12.0, 0.0, -28.0))
			_set_bone_deg("lowerarm_l", Vector3(24.0, 0.0, -22.0))
			_set_bone_deg("upperarm_r", Vector3(6.0, 0.0, 32.0))
			_set_bone_deg("lowerarm_r", Vector3(12.0, 0.0, 10.0))
		"commander":
			_base_scene.rotation_degrees = Vector3(0.0, 18.0, 0.0)
			_set_bone_deg("spine_02", Vector3(-3.0, -6.0, 0.0))
			_set_bone_deg("head", Vector3(1.0, -14.0, 0.0))
			_set_bone_deg("upperarm_l", Vector3(16.0, 0.0, -24.0))
			_set_bone_deg("lowerarm_l", Vector3(28.0, 0.0, -24.0))
			_set_bone_deg("upperarm_r", Vector3(10.0, 0.0, 34.0))
			_set_bone_deg("lowerarm_r", Vector3(18.0, 0.0, 16.0))
		"child":
			_base_scene.rotation_degrees = Vector3(0.0, 10.0, 0.0)
			_set_bone_deg("head", Vector3(4.0, -8.0, 3.0))
			_set_bone_deg("upperarm_l", Vector3(4.0, 0.0, -26.0))
			_set_bone_deg("upperarm_r", Vector3(4.0, 0.0, 26.0))
		"cleric":
			_set_bone_deg("spine_01", Vector3(3.0, 0.0, 0.0))
			_set_bone_deg("spine_03", Vector3(4.0, 0.0, 0.0))
			_set_bone_deg("head", Vector3(-3.0, -11.0, 0.0))
			_set_bone_deg("upperarm_l", Vector3(14.0, 0.0, -28.0))
			_set_bone_deg("lowerarm_l", Vector3(32.0, 0.0, -24.0))
			_set_bone_deg("upperarm_r", Vector3(10.0, 0.0, 26.0))
			_set_bone_deg("lowerarm_r", Vector3(8.0, 0.0, 4.0))
			_set_bone_deg("hand_r", Vector3(-16.0, 0.0, -30.0))
		"prisoner":
			_base_scene.rotation_degrees = Vector3(0.0, 8.0, 0.0)
			_set_bone_deg("spine_01", Vector3(8.0, 0.0, 0.0))
			_set_bone_deg("spine_03", Vector3(10.0, 0.0, 0.0))
			_set_bone_deg("head", Vector3(12.0, -6.0, 0.0))
			_set_bone_deg("upperarm_l", Vector3(22.0, 0.0, -22.0))
			_set_bone_deg("lowerarm_l", Vector3(46.0, 0.0, -32.0))
			_set_bone_deg("upperarm_r", Vector3(22.0, 0.0, 22.0))
			_set_bone_deg("lowerarm_r", Vector3(46.0, 0.0, 32.0))
		_:
			# courtier
			_set_bone_deg("spine_02", Vector3(2.0, -5.0, 0.0))
			_set_bone_deg("head", Vector3(0.0, -10.0, 0.0))
			_set_bone_deg("upperarm_l", Vector3(18.0, 0.0, -26.0))
			_set_bone_deg("lowerarm_l", Vector3(38.0, 0.0, -28.0))
			_set_bone_deg("upperarm_r", Vector3(18.0, 0.0, 26.0))
			_set_bone_deg("lowerarm_r", Vector3(38.0, 0.0, 28.0))


func _apply_shapes_to_mesh(mi: MeshInstance3D, shapes: Dictionary) -> void:
	for i in range(mi.get_blend_shape_count()):
		var bname: String = str(mi.mesh.get_blend_shape_name(i))
		mi.set_blend_shape_value(i, float(shapes.get(bname, 0.0)))


func _style_wardrobe_mesh(mi: MeshInstance3D, override_slot0: Variant = null) -> void:
	if mi.mesh == null:
		return
	for s in range(mi.mesh.get_surface_count()):
		var orig := mi.mesh.surface_get_material(s)
		var col := Color(0.5, 0.5, 0.5)
		var rough := 0.72
		var metal := 0.0
		if orig is StandardMaterial3D:
			col = orig.albedo_color
			rough = orig.roughness
			metal = orig.metallic
		if s == 0 and override_slot0 is Color:
			col = override_slot0
		mi.set_surface_override_material(s, _make_style_mat(col, rough, metal, 0.0, 0.0))


func _configure_character(ch: Dictionary) -> void:
	var genes := _genes_for(ch)
	var age := int(ch.get("age", 30))
	var is_alive := bool(ch.get("isAlive", true))
	var is_ill := bool(ch.get("isIll", false))
	var is_blind := bool(ch.get("isBlind", false))
	var is_prisoner := bool(ch.get("isPrisoner", false))
	var is_exile := bool(ch.get("isExile", false))
	var scar_level := int(ch.get("scarLevel", 0))
	var has_eyepatch := bool(ch.get("hasEyePatch", false))

	var shapes := _build_shapes(ch, genes)
	var ward := _pick_wardrobe(ch, genes)

	# Backdrop by faith & rank
	var bg_pair := _backdrop_colors(str(ch.get("religionFamily", "")), str(ch.get("portraitRank", "court")), is_prisoner)
	_env.background_color = bg_pair[1]
	var gtex := GradientTexture2D.new()
	gtex.width = 32
	gtex.height = 64
	gtex.fill = GradientTexture2D.FILL_RADIAL
	gtex.fill_from = Vector2(0.5, 0.38)
	gtex.fill_to = Vector2(0.5, 1.05)
	var grad := Gradient.new()
	grad.set_color(0, bg_pair[0])
	grad.set_color(1, bg_pair[1])
	gtex.gradient = grad
	_bg_mat.albedo_texture = gtex

	# Height & child proportion scale
	var h_gene := _g(genes, 26)
	var hscale := lerpf(0.92, 1.10, h_gene)
	var head_sc := 1.0
	if age < 14:
		var ct := clampf((14.0 - age) / 10.0, 0.0, 1.0)
		hscale = lerpf(0.94, 0.64, ct)
		head_sc = lerpf(1.03, 1.20, ct)

	_apply_shapes_to_mesh(_body_mesh, shapes)
	_base_scene.scale = Vector3.ONE * hscale

	var skin := _skin_color(_g(genes, 20), _g(genes, 21), is_ill, is_alive)
	var lips := skin * Color(0.84, 0.72, 0.70)
	var hair_col := _hair_color(_g(genes, 22), age)
	var eye_col := _eye_color(_g(genes, 23), is_blind)
	var wrinkle := clampf((age - 38.0) / 36.0, 0.0, 1.0)

	_body_mesh.set_surface_override_material(0, _make_style_mat(skin, 0.58, 0.0, 0.75, wrinkle))
	_body_mesh.set_surface_override_material(1, _make_eye_mat(eye_col))
	_body_mesh.set_surface_override_material(2, _make_style_mat(lips, 0.44, 0.0, 0.55, wrinkle * 0.5))

	# Active wardrobe + overlays
	var active := {}
	for k in ["outfit", "hat", "hair", "beard", "prop"]:
		var mname := str(ward.get(k, ""))
		if not mname.is_empty():
			active[mname] = k
	active["eyebrows_default"] = "brows"
	if has_eyepatch:
		active["overlay_eyepatch"] = "overlay"
	if scar_level > 0:
		active["overlay_scar"] = "overlay"
	if is_exile:
		active["overlay_exile_hood"] = "overlay"
	if is_prisoner:
		active["overlay_prisoner_bars"] = "overlay"

	for mname in _wardrobe_meshes:
		var mi: MeshInstance3D = _wardrobe_meshes[mname]
		if active.has(mname):
			mi.visible = true
			_apply_shapes_to_mesh(mi, shapes)
			var kind: String = active[mname]
			if kind == "hair" or kind == "beard" or kind == "brows":
				_style_wardrobe_mesh(mi, hair_col)
			elif kind == "outfit":
				_style_wardrobe_mesh(mi, ward["outfit_primary"])
			else:
				_style_wardrobe_mesh(mi, null)
		else:
			mi.visible = false

	_apply_pose(ward["pose"])
	if absf(head_sc - 1.0) > 0.001:
		var hidx := _skeleton.find_bone("head")
		if hidx >= 0:
			_skeleton.set_bone_pose_scale(hidx, Vector3.ONE * head_sc)

	var fig_h := 1.98 * hscale
	var mid_y := fig_h * 0.50
	var dist := maxf(2.40, fig_h * 2.42)
	_cam.position = Vector3(0.0, mid_y + 0.04, dist)
	_cam.look_at(Vector3(0.0, mid_y, 0.0), Vector3.UP)


func _crop_head_and_shoulders(full_img: Image, ch: Dictionary) -> Image:
	var fw := full_img.get_width()
	var fh := full_img.get_height()
	var age := int(ch.get("age", 30))
	var crop_h := int(fh * (0.38 if age < 14 else 0.34))
	var crop_w := mini(fw, int(crop_h * float(SMALL_W) / float(SMALL_H)))
	var x0 := (fw - crop_w) / 2
	var y0 := int(fh * 0.04)
	var sub := full_img.get_region(Rect2i(x0, y0, crop_w, crop_h))
	sub.resize(SMALL_W, SMALL_H, Image.INTERPOLATE_LANCZOS)
	return sub
