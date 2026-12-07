extends SceneTree

const Portrait3D := preload("res://scripts/Portrait3D.gd")

# Phase 29: 3D portrait gallery, 3-generation family likeness, ageing (5/30/70),
# big courts dress, and overlays verification sheets (needs no Swift bridge).
# Saves into $GEZ_GODOT_SNAPSHOT_DIR (or res://snapshots):
#   portrait_gallery.png      (big courts dress + overlays, full body & small)
#   portrait_family_3gen.png  (3-generation family likeness)
#   portrait_ageing.png       (one person at 5, 30 and 70)

const COURTS_SAMPLES := [
	{"key": "mehmed2", "name": "Mehmed II", "sub": "Ottoman Sultan", "age": 21, "cultureFamily": "oghuz", "religionFamily": "muslim", "portraitRank": "ruler", "courtTag": "TUR", "genes": [128,142,116,136,128,142,128,132,128,145,118,232,202,165,128,32,102,195,120,128, 48,118,78,148,110,216, 132,145,142,135, 190,45,18, 128,128,128]},
	{"key": "foscari", "name": "Francesco Foscari", "sub": "Venetian Doge, 80", "age": 80, "cultureFamily": "italian", "religionFamily": "christian", "portraitRank": "ruler", "courtTag": "VEN", "genes": [108,162,128,124,132,142,128,142,60,185,110,165,162,118,128,14,128,148,72,140, 52,118,168,142,105,18, 124,98,86,115, 210,15,15, 128,128,128]},
	{"key": "nicholas5", "name": "Pope Nicholas V", "sub": "Papal States, 55", "age": 55, "cultureFamily": "italian", "religionFamily": "christian", "portraitRank": "ruler", "courtTag": "PAP", "genes": [120,142,116,122,128,128,128,130,115,135,120,132,132,126,128,15,128,205,115,130, 48,115,180,108,95,18, 122,95,102,112, 210,15,15, 128,128,128]},
	{"key": "thomas_p", "name": "Thomas Palaiologos", "sub": "Byzantine Court", "age": 44, "cultureFamily": "hellenic", "religionFamily": "christian", "portraitRank": "ruler", "courtTag": "BYZ", "genes": [122,148,128,132,132,136,128,138,122,145,118,205,165,132,128,16,122,138,124,128, 76,144,195,188,118,225, 130,128,128,128, 200,18,20, 128,128,128]},
	{"key": "inal", "name": "Sultan Inal", "sub": "Mamluk Sultan, 72", "age": 72, "cultureFamily": "arab", "religionFamily": "muslim", "portraitRank": "ruler", "courtTag": "MAM", "genes": [132,140,136,142,128,138,128,136,112,138,126,178,156,128,128,18,118,132,132,128, 86,150,208,196,128,220, 148,142,135,138, 178,16,42, 128,128,128]},
	{"key": "jahan_shah", "name": "Jahan Shah", "sub": "Persianate Court", "age": 56, "cultureFamily": "iranian", "religionFamily": "muslim", "portraitRank": "ruler", "courtTag": "QAR", "genes": [134,136,132,142,128,135,128,142,128,136,124,182,158,130,128,28,116,130,132,128, 98,158,222,208,125,218, 136,148,145,142, 172,38,24, 128,128,128]},
	{"key": "abulkhayr", "name": "Abu'l-Khayr", "sub": "Steppe Khan", "age": 41, "cultureFamily": "mongolic", "religionFamily": "pagan", "portraitRank": "ruler", "courtTag": "UZB", "genes": [162,128,152,158,128,132,128,192,142,122,146,112,122,118,148,205,128,128,132,128, 84,154,238,226,42,112, 134,162,148,152, 65,192,12, 128,128,128]},
	{"key": "yu_qian", "name": "Yu Qian", "sub": "Ming Official, 55", "age": 55, "cultureFamily": "sinitic", "religionFamily": "confucian", "portraitRank": "court", "courtTag": "MNG", "genes": [136,146,128,136,128,128,128,176,124,126,142,102,118,122,146,215,128,136,130,128, 86,162,242,238,32,96, 128,118,120,124, 22,222,12, 128,128,128]},
	{"key": "yoshimasa", "name": "Ashikaga Yoshimasa", "sub": "Japanese Shogun", "age": 18, "cultureFamily": "japanese", "religionFamily": "shinto", "portraitRank": "ruler", "courtTag": "ASH", "genes": [126,142,118,126,128,126,128,168,126,124,132,106,122,124,148,208,128,138,128,128, 76,154,242,238,34,18, 124,108,112,118, 22,218,12, 128,128,128]},
	{"key": "zara_yaqob", "name": "Zara Yaqob", "sub": "Ethiopian Emperor", "age": 54, "cultureFamily": "ethiopian", "religionFamily": "christian", "portraitRank": "ruler", "courtTag": "ETH", "genes": [126,144,124,132,128,132,128,156,124,132,142,144,136,136,128,14,128,142,166,128, 196,152,244,236,215,152, 138,136,124,132, 76,12,182, 128,128,128]},
	{"key": "mali_mansa", "name": "Mansa Mahmud", "sub": "West African Royal", "age": 38, "cultureFamily": "west_african", "religionFamily": "muslim", "portraitRank": "ruler", "courtTag": "MAL", "genes": [138,134,132,142,128,132,128,162,134,124,182,96,126,138,128,16,128,134,188,128, 232,148,248,242,238,138, 144,152,136,146, 16,12,232, 128,128,128]},
	{"key": "charles7", "name": "Charles VII", "sub": "Western European", "age": 50, "cultureFamily": "french", "religionFamily": "christian", "portraitRank": "ruler", "courtTag": "FRA", "genes": [96,152,122,112,128,122,128,126,64,205,112,158,182,78,120,12,122,136,68,132, 26,95,186,52,88,18, 118,68,78,95, 212,16,12, 24,128,128]},
	{"key": "margaret_an", "name": "Margaret of Anjou", "sub": "Queen Consort", "age": 23, "female": true, "cultureFamily": "french", "religionFamily": "christian", "portraitRank": "ruler", "courtTag": "ENG", "genes": [118,136,112,114,122,126,128,144,132,124,114,128,128,148,134,14,142,134,142,118, 72,142,192,175,112,10, 88,108,118,108, 205,16,14, 238,128,128]},
	{"key": "montefeltro", "name": "F. da Montefeltro", "sub": "Commander + Eye-patch", "age": 31, "cultureFamily": "italian", "religionFamily": "christian", "portraitRank": "ruler", "courtTag": "URB", "rolePose": "commander", "hasEyePatch": true, "scarLevel": 2, "genes": [136,142,148,196,132,188,128,142,126,148,122,226,196,128,128,14,116,136,122,128, 74,142,192,178,108,18, 146,196,136,178, 204,16,16, 128,128,232]},
	{"key": "prisoner_ex", "name": "Captured Noble", "sub": "Prisoner Overlay", "age": 36, "cultureFamily": "german", "religionFamily": "christian", "portraitRank": "court", "isPrisoner": true, "isIll": true, "genes": [122,140,128,128,128,128,128,132,96,132,120,136,132,124,128,16,124,132,114,128, 42,102,136,88,92,120, 128,112,92,120, 205,18,12, 128,128,128]},
	{"key": "exile_ex", "name": "Exiled Prince", "sub": "Exile + Mourning", "age": 29, "cultureFamily": "eastern_romance", "religionFamily": "christian", "portraitRank": "court", "isExile": true, "isMourning": true, "genes": [126,144,132,142,128,140,128,136,118,138,122,212,176,148,128,18,112,136,122,128, 52,122,238,88,215,82, 134,158,128,148, 202,18,18, 128,128,128]},
]

func _initialize() -> void:
	call_deferred("_run_all")

func _run_all() -> void:
	var p3d := Portrait3D.ensure(root)
	if p3d == null:
		push_error("Portrait3D unavailable")
		quit(1)
		return

	var out_dir := OS.get_environment("GEZ_GODOT_SNAPSHOT_DIR")
	if out_dir.is_empty():
		out_dir = ProjectSettings.globalize_path("res://snapshots")
	DirAccess.make_dir_recursive_absolute(out_dir)

	# 1. Big Courts & Overlays Gallery (8x2 grid, full-body + small cropped badge)
	var court_pairs: Array = []
	for s in COURTS_SAMPLES:
		court_pairs.append(await p3d.render_pair_sync(s))
	var sheet_courts := await _compose_grid_sheet("Gez 3D Portraits — Big Courts, Regional Dress & Overlays", COURTS_SAMPLES, court_pairs, 8, 160, 296)
	sheet_courts.save_png(out_dir.path_join("portrait_gallery.png"))
	print("snapshot: portrait_gallery.png")

	# 2. Three-generation family sheet (Mehmed II -> Bayezid -> Grandson Korkut + Granddaughter)
	var fam_samples := [
		COURTS_SAMPLES[0],
		{"key": "bayezid2_30", "name": "Bayezid II (Gen 2)", "sub": "Son of Mehmed II, 30", "age": 30, "cultureFamily": "oghuz", "religionFamily": "muslim", "portraitRank": "heir", "courtTag": "TUR", "genes": [126,140,118,132,126,138,128,134,132,142,118,218,188,158,128,30,108,182,124,128, 52,122,118,162,112,208, 130,138,148,134, 192,40,18, 128,128,128]},
		{"key": "korkut_25", "name": "Prince Korkut (Gen 3)", "sub": "Grandson, 25", "age": 25, "cultureFamily": "oghuz", "religionFamily": "muslim", "portraitRank": "heir", "courtTag": "TUR", "genes": [124,138,120,130,126,136,128,140,128,138,120,206,178,152,128,28,112,172,126,128, 58,128,142,172,114,196, 128,134,136,130, 190,38,20, 128,128,128]},
		{"key": "ayse_22", "name": "Ayşe Sultan (Gen 3)", "sub": "Granddaughter, 22", "age": 22, "female": true, "cultureFamily": "oghuz", "religionFamily": "muslim", "portraitRank": "court", "courtTag": "TUR", "genes": [118,136,114,116,122,130,128,142,136,134,116,194,166,162,132,26,132,168,138,120, 50,120,82,152,116,12, 120,112,124,114, 192,36,18, 128,128,128]},
	]
	var fam_pairs: Array = []
	for s in fam_samples:
		fam_pairs.append(await p3d.render_pair_sync(s))
	var sheet_fam := await _compose_grid_sheet("Three-Generation Dynasty Likeness (Osmanoğlu — Gen 1 to Gen 3, Recessive Reddish Hair Reappearing in Gen 3)", fam_samples, fam_pairs, 4, 240, 444)
	sheet_fam.save_png(out_dir.path_join("portrait_family_3gen.png"))
	print("snapshot: portrait_family_3gen.png")

	# 3. Same person ageing at 5, 30, and 70
	var base_g: Array = COURTS_SAMPLES[0]["genes"]
	var age_samples := [
		{"key": "age_5", "name": "Age 5 (Child)", "sub": "Child proportions & cap", "age": 5, "cultureFamily": "oghuz", "religionFamily": "muslim", "portraitRank": "heir", "courtTag": "TUR", "genes": base_g},
		{"key": "age_30", "name": "Age 30 (Adult)", "sub": "Prime Sultan regalia", "age": 30, "cultureFamily": "oghuz", "religionFamily": "muslim", "portraitRank": "ruler", "courtTag": "TUR", "genes": base_g},
		{"key": "age_70", "name": "Age 70 (Elder)", "sub": "White beard, wrinkles, aged build", "age": 70, "cultureFamily": "oghuz", "religionFamily": "muslim", "portraitRank": "ruler", "courtTag": "TUR", "genes": base_g},
	]
	var age_pairs: Array = []
	for s in age_samples:
		age_pairs.append(await p3d.render_pair_sync(s))
	var sheet_age := await _compose_grid_sheet("Ageing Progression — Same Genes at Age 5, 30, and 70", age_samples, age_pairs, 3, 280, 520)
	sheet_age.save_png(out_dir.path_join("portrait_ageing.png"))
	print("snapshot: portrait_ageing.png")

	quit(0)


func _compose_grid_sheet(heading: String, samples: Array, pairs: Array, cols: int, card_w: int, card_h: int) -> Image:
	var rows := int(ceil(float(samples.size()) / float(cols)))
	var sheet_w := cols * (card_w + 22) + 56
	var sheet_h := rows * (card_h + 114) + 92
	var vp2 := SubViewport.new()
	vp2.size = Vector2i(sheet_w, sheet_h)
	vp2.render_target_update_mode = SubViewport.UPDATE_ONCE
	root.add_child(vp2)

	var bg := ColorRect.new()
	bg.color = Color(0.11, 0.10, 0.09)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vp2.add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	vp2.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	var title := Label.new()
	title.text = heading
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.92, 0.78, 0.44))
	vbox.add_child(title)

	var grid := GridContainer.new()
	grid.columns = cols
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	vbox.add_child(grid)

	for i in range(samples.size()):
		var s: Dictionary = samples[i]
		var pair: Dictionary = pairs[i]
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 4)
		cell.alignment = BoxContainer.ALIGNMENT_CENTER

		var panel := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.07, 0.06, 0.05)
		sb.border_color = Color(0.72, 0.56, 0.24)
		sb.set_border_width_all(2)
		sb.set_content_margin_all(2)
		panel.add_theme_stylebox_override("panel", sb)

		var frect := TextureRect.new()
		frect.texture = ImageTexture.create_from_image(pair["full"])
		frect.custom_minimum_size = Vector2(card_w, card_h)
		frect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		frect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		panel.add_child(frect)
		cell.add_child(panel)

		var bot := HBoxContainer.new()
		bot.add_theme_constant_override("separation", 6)
		bot.alignment = BoxContainer.ALIGNMENT_CENTER

		var srect := TextureRect.new()
		srect.texture = ImageTexture.create_from_image(pair["small"])
		srect.custom_minimum_size = Vector2(48, 60)
		srect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		srect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bot.add_child(srect)

		var meta := VBoxContainer.new()
		meta.alignment = BoxContainer.ALIGNMENT_CENTER
		var nl := Label.new()
		nl.text = str(s["name"])
		nl.add_theme_font_size_override("font_size", 12)
		nl.add_theme_color_override("font_color", Color(0.95, 0.90, 0.78))
		nl.custom_minimum_size = Vector2(maxf(80.0, float(card_w - 56)), 0.0)
		nl.clip_text = true
		meta.add_child(nl)
		var rl := Label.new()
		rl.text = str(s.get("sub", ""))
		rl.add_theme_font_size_override("font_size", 10)
		rl.add_theme_color_override("font_color", Color(0.74, 0.70, 0.62))
		rl.custom_minimum_size = Vector2(maxf(80.0, float(card_w - 56)), 0.0)
		rl.clip_text = true
		meta.add_child(rl)
		bot.add_child(meta)

		cell.add_child(bot)
		grid.add_child(cell)

	vp2.render_target_update_mode = SubViewport.UPDATE_ONCE
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img := vp2.get_texture().get_image()
	vp2.queue_free()
	return img
