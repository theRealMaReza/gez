extends SceneTree

# Phase 29 Prototype: renders the 5 brief characters full-body AND cropped as
# small gold-framed portraits in three visual styles (A: Painterly,
# B: Stylized Oil / In-Between, C: Closer to CK3 Realism).
#
# Run locally or in CI:
#   godot --rendering-driver opengl3 --path godot --script res://tools/portrait_prototype.gd
#
# Outputs into $GEZ_PORTRAIT_PROTO_OUT (default res://snapshots):
#   portrait_proto_style_A.png
#   portrait_proto_style_B.png
#   portrait_proto_style_C.png
#   portrait_proto_compare.png

const BASE_GLB := "res://assets/portraits/base_human.glb"
const WARDROBE_GLB := "res://assets/portraits/wardrobe.glb"
const SKIN_SHADER_PATH := "res://shaders/portrait_skin.gdshader"
const EYE_SHADER_PATH := "res://shaders/portrait_eye.gdshader"

const FULL_W := 280
const FULL_H := 520
const SMALL_W := 120
const SMALL_H := 150

const STYLES := [
	{
		"id": "A",
		"name": "Style A — Painterly (Manuscript / Oil Portrait)",
		"subtitle": "Warm brushstroke oil shading, soft golden rim, parchment-tapestry backdrop matching Gez's gold frames",
		"mode": 0,
		"bg_top": Color(0.28, 0.21, 0.14),
		"bg_bot": Color(0.11, 0.08, 0.06),
		"ambient": Color(0.42, 0.34, 0.26),
		"ambient_energy": 0.34,
		"key_col": Color(1.0, 0.90, 0.74),
		"key_energy": 0.92,
		"fill_col": Color(0.72, 0.60, 0.48),
		"fill_energy": 0.30,
		"rim_col": Color(1.0, 0.82, 0.48),
		"rim_energy": 0.58,
	},
	{
		"id": "B",
		"name": "Style B — In-Between (Stylized Oil Realism)  [Recommended]",
		"subtitle": "Balanced portrait painting & 3D sculpture: warm subsurface skin, crisp silk & gold, rich dark court backdrop",
		"mode": 1,
		"bg_top": Color(0.18, 0.15, 0.13),
		"bg_bot": Color(0.07, 0.06, 0.05),
		"ambient": Color(0.36, 0.32, 0.29),
		"ambient_energy": 0.28,
		"key_col": Color(1.0, 0.93, 0.84),
		"key_energy": 1.05,
		"fill_col": Color(0.58, 0.65, 0.78),
		"fill_energy": 0.26,
		"rim_col": Color(0.98, 0.85, 0.64),
		"rim_energy": 0.50,
	},
	{
		"id": "C",
		"name": "Style C — Closer to CK3 Realism",
		"subtitle": "Neutral-warm studio 3-point lighting, crisper PBR specular & deeper shadows, atmospheric stone court",
		"mode": 2,
		"bg_top": Color(0.15, 0.16, 0.19),
		"bg_bot": Color(0.05, 0.06, 0.07),
		"ambient": Color(0.28, 0.30, 0.34),
		"ambient_energy": 0.20,
		"key_col": Color(1.0, 0.96, 0.91),
		"key_energy": 1.18,
		"fill_col": Color(0.50, 0.60, 0.78),
		"fill_energy": 0.22,
		"rim_col": Color(0.84, 0.89, 1.0),
		"rim_energy": 0.45,
	},
]

const CHARACTERS := [
	{
		"key": "mehmed2",
		"name": "Mehmed II",
		"role": "Ottoman Sultan, 21",
		"age": 21,
		"height_scale": 1.02,
		"skin": Color(0.84, 0.67, 0.55),
		"lips": Color(0.71, 0.52, 0.46),
		"hair_col": Color(0.34, 0.19, 0.11),  # reddish-brown / chestnut per contemporary reports
		"eye_col": Color(0.32, 0.25, 0.16),
		"wrinkle": 0.05,
		"outfit": "outfit_ottoman_kaftan",
		"outfit_primary": Color(0.52, 0.08, 0.10),
		"hat": "hat_ottoman_kavuk",
		"hair": "hair_short",
		"beard": "beard_ottoman_trimmed",
		"prop": "prop_ottoman_sword",
		"pose": "ruler",
		"shapes": {
			"macro_caucasian": 0.65,
			"macro_thin": 0.25,
			"macro_muscular": 0.35,
			"gene_nose_aquiline": 0.95,
			"gene_nose_long": 0.38,
			"gene_nose_prominent": 0.45,
			"gene_brow_low": 0.40,
			"gene_jaw_wide": 0.25,
			"gene_chin_prominent": 0.35,
			"gene_face_long": 0.20,
		},
	},
	{
		"key": "bayezid2",
		"name": "Bayezid (age 5)",
		"role": "Son of Mehmed II, 5",
		"age": 5,
		"height_scale": 0.68,
		"head_scale": 1.18,
		"fig_height": 1.38,
		"skin": Color(0.85, 0.68, 0.56),
		"lips": Color(0.74, 0.54, 0.48),
		"hair_col": Color(0.24, 0.14, 0.09),  # darker chestnut from Mehmed + Gulbahar
		"eye_col": Color(0.28, 0.20, 0.13),
		"wrinkle": 0.0,
		"outfit": "outfit_ottoman_kaftan",
		"outfit_primary": Color(0.14, 0.25, 0.48),
		"hat": "hat_ottoman_prince_cap",
		"hair": "hair_short",
		"beard": "",
		"prop": "",
		"pose": "child",
		"shapes": {
			"macro_caucasian": 0.60,
			"macro_thin": 0.30,
			"gene_nose_aquiline": 0.38,
			"gene_face_round": 0.72,
			"gene_eye_big": 0.48,
			"gene_cheeks_full": 0.55,
			"gene_chin_receded": 0.25,
			"gene_jaw_narrow": 0.35,
		},
	},
	{
		"key": "grandson",
		"name": "Prince Korkut",
		"role": "Grandson (Bayezid's genes), 25",
		"age": 25,
		"height_scale": 1.00,
		"skin": Color(0.81, 0.64, 0.52),
		"lips": Color(0.68, 0.50, 0.44),
		"hair_col": Color(0.22, 0.13, 0.08),
		"eye_col": Color(0.26, 0.19, 0.12),
		"wrinkle": 0.08,
		"outfit": "outfit_ottoman_kaftan",
		"outfit_primary": Color(0.11, 0.34, 0.22),
		"hat": "hat_ottoman_kavuk",
		"hair": "hair_short",
		"beard": "beard_ottoman_trimmed",
		"prop": "prop_ottoman_sword",
		"pose": "courtier",
		"shapes": {
			"macro_caucasian": 0.58,
			"macro_muscular": 0.25,
			"gene_nose_aquiline": 0.72,  # inherited Osmanoğlu nose!
			"gene_nose_long": 0.22,
			"gene_brow_low": 0.32,
			"gene_cheekbones_high": 0.35,
			"gene_face_oval": 0.20,
			"gene_chin_prominent": 0.25,
		},
	},
	{
		"key": "nicholas5",
		"name": "Pope Nicholas V",
		"role": "Old Pope (elder), 70",
		"age": 70,
		"height_scale": 0.96,
		"skin": Color(0.80, 0.66, 0.58),
		"lips": Color(0.66, 0.52, 0.48),
		"hair_col": Color(0.82, 0.80, 0.77),  # white elder hair
		"eye_col": Color(0.38, 0.44, 0.50),   # muted grey-blue
		"wrinkle": 0.95,
		"outfit": "outfit_papal",
		"outfit_primary": Color(0.93, 0.91, 0.87),
		"hat": "hat_papal_tiara",
		"hair": "hair_tonsure",
		"beard": "",
		"prop": "prop_papal_staff",
		"pose": "cleric",
		"shapes": {
			"macro_old": 1.0,
			"macro_caucasian": 0.80,
			"macro_thin": 0.45,
			"gene_face_age": 0.95,
			"gene_eye_bags": 0.85,
			"gene_cheeks_sunken": 0.65,
			"gene_face_gaunt": 0.55,
			"gene_nose_long": 0.42,
			"gene_lips_thin": 0.50,
			"gene_ears_big": 0.35,
		},
	},
	{
		"key": "yu_qian",
		"name": "Yu Qian",
		"role": "Ming Minister of War, 55",
		"age": 55,
		"height_scale": 0.99,
		"skin": Color(0.79, 0.64, 0.49),
		"lips": Color(0.65, 0.48, 0.42),
		"hair_col": Color(0.28, 0.27, 0.27),  # salt-and-pepper dark grey
		"eye_col": Color(0.14, 0.10, 0.08),
		"wrinkle": 0.48,
		"outfit": "outfit_ming_official",
		"outfit_primary": Color(0.64, 0.11, 0.09),
		"hat": "hat_ming_wushamao",
		"hair": "hair_short",
		"beard": "beard_ming_wispy",
		"prop": "prop_ming_hu",
		"pose": "courtier",
		"shapes": {
			"macro_east_asian": 0.92,
			"macro_old": 0.42,
			"gene_eye_epicanthus": 0.85,
			"gene_cheekbones_high": 0.65,
			"gene_nose_wide": 0.22,
			"gene_face_age": 0.40,
			"gene_eye_bags": 0.30,
			"gene_jaw_wide": 0.20,
		},
	},
]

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


func _initialize() -> void:
	_skin_shader = load(SKIN_SHADER_PATH)
	_eye_shader = load(EYE_SHADER_PATH)
	_setup_stage()
	_load_assets()
	call_deferred("_run_prototype")


func _setup_stage() -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(FULL_W, FULL_H)
	_vp.transparent_bg = false
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.own_world_3d = true
	root.add_child(_vp)

	var world_env := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.14, 0.11, 0.09)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.45, 0.40, 0.35)
	_env.ambient_light_energy = 0.55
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
	_key_light.shadow_enabled = true
	_vp.add_child(_key_light)

	_fill_light = DirectionalLight3D.new()
	_fill_light.rotation_degrees = Vector3(-10.0, -48.0, 0.0)
	_fill_light.shadow_enabled = false
	_vp.add_child(_fill_light)

	_rim_light = DirectionalLight3D.new()
	_rim_light.rotation_degrees = Vector3(-18.0, 152.0, 0.0)
	_rim_light.shadow_enabled = false
	_vp.add_child(_rim_light)

	_stage = Node3D.new()
	_vp.add_child(_stage)

	# Subtle backdrop plane behind character for depth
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


func _load_glb(res_path: String) -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var abs_path := ProjectSettings.globalize_path(res_path)
	var err := doc.append_from_file(abs_path, state)
	if err != OK:
		push_error("Failed to load GLB %s: err=%d" % [abs_path, err])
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


func _load_assets() -> void:
	_base_scene = _load_glb(BASE_GLB)
	_stage.add_child(_base_scene)
	_skeleton = _find_first_of_type(_base_scene, "Skeleton3D") as Skeleton3D
	_body_mesh = _find_first_of_type(_base_scene, "MeshInstance3D") as MeshInstance3D

	var ward_root := _load_glb(WARDROBE_GLB)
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
	print("Loaded base human (%d blend shapes) + %d wardrobe meshes" % [_body_mesh.get_blend_shape_count(), _wardrobe_meshes.size()])


func _make_style_mat(col: Color, roughness: float, metallic: float, style_mode: int, skin_warmth: float, wrinkle: float) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = _skin_shader
	sm.set_shader_parameter("base_color", col)
	sm.set_shader_parameter("shadow_tint", col * Color(0.55, 0.36, 0.30))
	sm.set_shader_parameter("roughness_val", roughness)
	sm.set_shader_parameter("metallic_val", metallic)
	sm.set_shader_parameter("style_mode", style_mode)
	sm.set_shader_parameter("skin_warmth", skin_warmth)
	sm.set_shader_parameter("age_wrinkle", wrinkle)
	return sm


func _make_eye_mat(iris_col: Color) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = _eye_shader
	sm.set_shader_parameter("iris_color", iris_col)
	return sm


func _apply_style_lighting(style: Dictionary) -> void:
	_env.background_color = style["bg_bot"]
	_env.ambient_light_color = style["ambient"]
	_env.ambient_light_energy = style["ambient_energy"]
	_key_light.light_color = style["key_col"]
	_key_light.light_energy = style["key_energy"]
	_fill_light.light_color = style["fill_col"]
	_fill_light.light_energy = style["fill_energy"]
	_rim_light.light_color = style["rim_col"]
	_rim_light.light_energy = style["rim_energy"]

	# Build subtle vertical gradient texture for backdrop
	var gtex := GradientTexture2D.new()
	gtex.width = 64
	gtex.height = 128
	gtex.fill = GradientTexture2D.FILL_RADIAL
	gtex.fill_from = Vector2(0.5, 0.38)
	gtex.fill_to = Vector2(0.5, 1.05)
	var grad := Gradient.new()
	grad.set_color(0, style["bg_top"])
	grad.set_color(1, style["bg_bot"])
	gtex.gradient = grad
	_bg_mat.albedo_texture = gtex


func _set_bone_deg(bone_name: String, euler_deg: Vector3) -> void:
	var idx := _skeleton.find_bone(bone_name)
	if idx < 0:
		return
	var q := Quaternion.from_euler(Vector3(deg_to_rad(euler_deg.x), deg_to_rad(euler_deg.y), deg_to_rad(euler_deg.z)))
	_skeleton.set_bone_pose_rotation(idx, _skeleton.get_bone_rest(idx).basis.get_rotation_quaternion() * q)


func _apply_pose(pose_name: String) -> void:
	_skeleton.reset_bone_poses()
	# Turn character slightly 3/4 for natural portrait depth
	_base_scene.rotation_degrees = Vector3(0.0, 14.0, 0.0)

	match pose_name:
		"ruler":
			_set_bone_deg("spine_02", Vector3(-2.0, -4.0, 0.0))
			_set_bone_deg("head", Vector3(2.0, -10.0, 0.0))
			_set_bone_deg("upperarm_l", Vector3(12.0, 0.0, -28.0))
			_set_bone_deg("lowerarm_l", Vector3(24.0, 0.0, -22.0))
			_set_bone_deg("upperarm_r", Vector3(6.0, 0.0, 32.0))
			_set_bone_deg("lowerarm_r", Vector3(12.0, 0.0, 10.0))
		"child":
			_base_scene.rotation_degrees = Vector3(0.0, 10.0, 0.0)
			_set_bone_deg("head", Vector3(4.0, -8.0, 3.0))
			_set_bone_deg("upperarm_l", Vector3(4.0, 0.0, -26.0))
			_set_bone_deg("upperarm_r", Vector3(4.0, 0.0, 26.0))
		"courtier":
			_set_bone_deg("spine_02", Vector3(2.0, -5.0, 0.0))
			_set_bone_deg("head", Vector3(0.0, -10.0, 0.0))
			_set_bone_deg("upperarm_l", Vector3(18.0, 0.0, -26.0))
			_set_bone_deg("lowerarm_l", Vector3(38.0, 0.0, -28.0))
			_set_bone_deg("upperarm_r", Vector3(18.0, 0.0, 26.0))
			_set_bone_deg("lowerarm_r", Vector3(38.0, 0.0, 28.0))
		"cleric":
			_set_bone_deg("spine_01", Vector3(3.0, 0.0, 0.0))
			_set_bone_deg("spine_03", Vector3(4.0, 0.0, 0.0))
			_set_bone_deg("head", Vector3(-3.0, -11.0, 0.0))
			_set_bone_deg("upperarm_l", Vector3(14.0, 0.0, -28.0))
			_set_bone_deg("lowerarm_l", Vector3(32.0, 0.0, -24.0))
			_set_bone_deg("upperarm_r", Vector3(10.0, 0.0, 26.0))
			_set_bone_deg("lowerarm_r", Vector3(8.0, 0.0, 4.0))
			_set_bone_deg("hand_r", Vector3(-16.0, 0.0, -30.0))


func _apply_shapes_to_mesh(mi: MeshInstance3D, shapes: Dictionary) -> void:
	for i in range(mi.get_blend_shape_count()):
		var bname: String = str(mi.mesh.get_blend_shape_name(i))
		mi.set_blend_shape_value(i, float(shapes.get(bname, 0.0)))


func _style_wardrobe_mesh(mi: MeshInstance3D, style_mode: int, override_slot0: Variant = null) -> void:
	if mi.mesh == null:
		return
	for s in range(mi.mesh.get_surface_count()):
		var orig := mi.mesh.surface_get_material(s)
		var col := Color(0.5, 0.5, 0.5)
		var rough := 0.65
		var metal := 0.0
		if orig is StandardMaterial3D:
			col = orig.albedo_color
			rough = orig.roughness
			metal = orig.metallic
		if s == 0 and override_slot0 is Color:
			col = override_slot0
		mi.set_surface_override_material(s, _make_style_mat(col, rough, metal, style_mode, 0.0, 0.0))


func _configure_character(ch: Dictionary, style: Dictionary) -> void:
	var mode: int = style["mode"]
	var shapes: Dictionary = ch["shapes"]

	# 1. Body blend shapes & scale
	_apply_shapes_to_mesh(_body_mesh, shapes)
	var hscale: float = float(ch.get("height_scale", 1.0))
	_base_scene.scale = Vector3.ONE * hscale

	# 2. Body materials (0: Skin, 1: Eyes, 2: Lips)
	var wrinkle: float = float(ch.get("wrinkle", 0.0))
	_body_mesh.set_surface_override_material(0, _make_style_mat(ch["skin"], 0.58, 0.0, mode, 0.75, wrinkle))
	_body_mesh.set_surface_override_material(1, _make_eye_mat(ch["eye_col"]))
	_body_mesh.set_surface_override_material(2, _make_style_mat(ch["lips"], 0.44, 0.0, mode, 0.55, wrinkle * 0.5))

	# 3. Wardrobe visibility, blend shapes & styled materials
	var active := {}
	for k in ["outfit", "hat", "hair", "beard", "prop"]:
		var mname := str(ch.get(k, ""))
		if not mname.is_empty():
			active[mname] = k
	active["eyebrows_default"] = "brows"

	for mname in _wardrobe_meshes:
		var mi: MeshInstance3D = _wardrobe_meshes[mname]
		if active.has(mname):
			mi.visible = true
			_apply_shapes_to_mesh(mi, shapes)
			var kind: String = active[mname]
			if kind == "hair" or kind == "beard" or kind == "brows":
				_style_wardrobe_mesh(mi, mode, ch["hair_col"])
			elif kind == "outfit":
				_style_wardrobe_mesh(mi, mode, ch.get("outfit_primary", null))
			else:
				_style_wardrobe_mesh(mi, mode, null)
		else:
			mi.visible = false

	# 4. Pose (and optional child head proportion scale)
	_apply_pose(ch["pose"])
	var head_sc: float = float(ch.get("head_scale", 1.0))
	if absf(head_sc - 1.0) > 0.001:
		var hidx := _skeleton.find_bone("head")
		if hidx >= 0:
			_skeleton.set_bone_pose_scale(hidx, Vector3.ONE * head_sc)

	# 5. Frame full-body camera cleanly regardless of child vs adult height
	var fig_h: float = float(ch.get("fig_height", 1.98 * hscale))
	var mid_y := fig_h * 0.50
	var dist := maxf(2.45, fig_h * 2.42)
	_cam.position = Vector3(0.0, mid_y + 0.04, dist)
	_cam.look_at(Vector3(0.0, mid_y, 0.0), Vector3.UP)


func _render_one(ch: Dictionary, style: Dictionary) -> Image:
	_configure_character(ch, style)
	for _i in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	return _vp.get_texture().get_image()


func _crop_head_and_shoulders(full_img: Image, ch: Dictionary) -> Image:
	# Crop top ~36% of the full-body render centered horizontally, preserving 4:5 portrait ratio
	var fw := full_img.get_width()
	var fh := full_img.get_height()
	var crop_h := int(fh * (0.38 if ch["age"] < 12 else 0.34))
	var crop_w := int(crop_h * float(SMALL_W) / float(SMALL_H))
	crop_w = mini(crop_w, fw)
	var x0 := (fw - crop_w) / 2
	var y0 := int(fh * (0.04 if ch["age"] < 12 else 0.04))
	var sub := full_img.get_region(Rect2i(x0, y0, crop_w, crop_h))
	sub.resize(SMALL_W, SMALL_H, Image.INTERPOLATE_LANCZOS)
	return sub


func _apply_gold_frame(portrait_img: Image) -> Image:
	# Composite the cropped portrait into Gez's existing gold frame + mask!
	var mask_path := ProjectSettings.globalize_path("res://assets/ui/portrait/mask.png")
	var frame_path := ProjectSettings.globalize_path("res://assets/ui/portrait/frame.png")
	var out := Image.create(SMALL_W, SMALL_H, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	if not FileAccess.file_exists(mask_path) or not FileAccess.file_exists(frame_path):
		return portrait_img
	var mask := Image.load_from_file(mask_path)
	var frame := Image.load_from_file(frame_path)
	mask.resize(SMALL_W, SMALL_H, Image.INTERPOLATE_BILINEAR)
	frame.resize(SMALL_W, SMALL_H, Image.INTERPOLATE_BILINEAR)

	var p: Image = portrait_img.duplicate() as Image
	p.convert(Image.FORMAT_RGBA8)
	for y in range(SMALL_H):
		for x in range(SMALL_W):
			var ma := mask.get_pixel(x, y).a
			var pc := p.get_pixel(x, y)
			var fc := frame.get_pixel(x, y)
			var base := Color(pc.r, pc.g, pc.b, pc.a * ma)
			# Alpha-over gold frame
			var a := fc.a + base.a * (1.0 - fc.a)
			if a > 0.001:
				var r := (fc.r * fc.a + base.r * base.a * (1.0 - fc.a)) / a
				var g := (fc.g * fc.a + base.g * base.a * (1.0 - fc.a)) / a
				var b := (fc.b * fc.a + base.b * base.a * (1.0 - fc.a)) / a
				out.set_pixel(x, y, Color(r, g, b, a))
	return out


func _compose_style_sheet(style: Dictionary, full_imgs: Array, small_imgs: Array) -> Image:
	# Render a clean dark-parchment gallery sheet via a 2D SubViewport with labels
	var sheet_w := 1520
	var sheet_h := 820
	var vp2 := SubViewport.new()
	vp2.size = Vector2i(sheet_w, sheet_h)
	vp2.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp2)

	var bg := ColorRect.new()
	bg.color = Color(0.11, 0.10, 0.09)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vp2.add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	vp2.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	var title := Label.new()
	title.text = style["name"]
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(0.92, 0.78, 0.44))
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = style["subtitle"]
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", Color(0.80, 0.76, 0.68))
	vbox.add_child(sub)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(row)

	for i in range(CHARACTERS.size()):
		var ch: Dictionary = CHARACTERS[i]
		var col_box := VBoxContainer.new()
		col_box.add_theme_constant_override("separation", 8)
		col_box.alignment = BoxContainer.ALIGNMENT_CENTER

		# Full-body frame
		var fpanel := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.07, 0.06, 0.05)
		sb.border_color = Color(0.72, 0.56, 0.24)
		sb.set_border_width_all(2)
		sb.set_content_margin_all(3)
		fpanel.add_theme_stylebox_override("panel", sb)

		var frect := TextureRect.new()
		frect.texture = ImageTexture.create_from_image(full_imgs[i])
		frect.custom_minimum_size = Vector2(FULL_W, FULL_H)
		frect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		frect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		fpanel.add_child(frect)
		col_box.add_child(fpanel)

		# Small portrait + name row
		var bottom := HBoxContainer.new()
		bottom.add_theme_constant_override("separation", 10)
		bottom.alignment = BoxContainer.ALIGNMENT_CENTER

		var srect := TextureRect.new()
		srect.texture = ImageTexture.create_from_image(small_imgs[i])
		srect.custom_minimum_size = Vector2(SMALL_W, SMALL_H)
		srect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		srect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		bottom.add_child(srect)

		var meta := VBoxContainer.new()
		meta.alignment = BoxContainer.ALIGNMENT_CENTER
		var nl := Label.new()
		nl.text = ch["name"]
		nl.add_theme_font_size_override("font_size", 16)
		nl.add_theme_color_override("font_color", Color(0.95, 0.90, 0.78))
		meta.add_child(nl)
		var rl := Label.new()
		rl.text = ch["role"]
		rl.add_theme_font_size_override("font_size", 12)
		rl.add_theme_color_override("font_color", Color(0.74, 0.70, 0.62))
		rl.autowrap_mode = TextServer.AUTOWRAP_WORD
		rl.custom_minimum_size = Vector2(130, 0)
		meta.add_child(rl)
		bottom.add_child(meta)

		col_box.add_child(bottom)
		row.add_child(col_box)

	for _i in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	var img := vp2.get_texture().get_image()
	vp2.queue_free()
	return img


func _run_prototype() -> void:
	var out_dir := OS.get_environment("GEZ_PORTRAIT_PROTO_OUT")
	if out_dir.is_empty():
		out_dir = ProjectSettings.globalize_path("res://snapshots")
	DirAccess.make_dir_recursive_absolute(out_dir)

	var total_ms := 0.0
	var total_renders := 0

	for style in STYLES:
		_apply_style_lighting(style)
		var full_imgs: Array = []
		var small_imgs: Array = []
		for ch in CHARACTERS:
			var t0 := Time.get_ticks_usec()
			var full := await _render_one(ch, style)
			var dt_ms := (Time.get_ticks_usec() - t0) / 1000.0
			total_ms += dt_ms
			total_renders += 1
			var small := _apply_gold_frame(_crop_head_and_shoulders(full, ch))
			full_imgs.append(full)
			small_imgs.append(small)

		var sheet := await _compose_style_sheet(style, full_imgs, small_imgs)
		var fname := "portrait_proto_style_%s.png" % style["id"]
		sheet.save_png(out_dir.path_join(fname))
		print("Saved %s (%dx%d)" % [fname, sheet.get_width(), sheet.get_height()])

	var avg_ms := total_ms / maxf(1.0, float(total_renders))
	var full_kb := (FULL_W * FULL_H * 4) / 1024.0
	var small_kb := (SMALL_W * SMALL_H * 4) / 1024.0
	print("METRICS: avg_render_ms=%.1f full_tex_kb=%.0f small_tex_kb=%.0f" % [avg_ms, full_kb, small_kb])
	quit(0)
