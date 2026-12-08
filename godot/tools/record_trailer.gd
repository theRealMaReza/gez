extends SceneTree

# Records the game footage for the website trailer (owner, 1 Dec 2026:
# paintings plus real footage, remade each release). Every shot is a short
# scripted camera move in the real game; each frame is saved as a PNG under
# $GEZ_TRAILER_DIR/<shot>/00000.png. CI ("Record trailer footage") turns each
# folder into a clip; tools/trailer/assemble.sh adds the paintings, captions
# and the choir.
#
# Run with a fixed frame time so the waving flags and sails move at real
# speed however slowly the machine draws:
#   godot --rendering-driver opengl3 --fixed-fps 30 --path godot \
#         --script res://tools/record_trailer.gd

const FPS := 30.0
const SIZE := Vector2i(1920, 1080)
# The timelapse needs a long simulated run; stop early if it takes too long.
const TIMELAPSE_END_YEAR := 1600
const SIM_BUDGET_MSEC := 45 * 60 * 1000

var main_scene: PackedScene = load("res://scenes/Main.tscn")
var root_node: Control
var bridge: Object
var out_dir: String
var shot_log: PackedStringArray = []

func _initialize() -> void:
	out_dir = OS.get_environment("GEZ_TRAILER_DIR")
	if out_dir.is_empty():
		out_dir = ProjectSettings.globalize_path("res://trailer-frames")
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = SIZE
	DisplayServer.window_set_size(SIZE)
	var motion := root.get_node_or_null("Motion")
	if motion != null:
		motion.set("enabled", false)   # windows open at once
	root_node = main_scene.instantiate()
	root_node.set("show_main_menu_at_start", false)
	root.add_child(root_node)
	call_deferred("_run")

# --- helpers -----------------------------------------------------------------

func _settle(frames: int = 3) -> void:
	for _i in range(frames):
		await process_frame
	await RenderingServer.frame_post_draw

func _pt(lat: float, lon: float) -> Vector2:
	return bridge.call("getFocusPoint", lat, lon)

func _k(z: float) -> float:
	return z / MapScale.k

func _ease(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)

func _node(n: String) -> Node:
	return root_node.find_child(n, true, false)

## Hides the interface for map shots. With `top_bar` the top bar stays, for
## shots of a window.
func _hud(top_bar: bool) -> void:
	for n in ["SideBar", "MapModeControls", "OutlinerControls", "ProvinceDrawer",
			"MenuTabs", "RecentEventsPanel", "EventPopupUI", "PlotJudgementModalUI",
			"NationPickerPanel", "GameMenuPanel"]:
		var c := _node(n)
		if c is CanvasItem:
			(c as CanvasItem).visible = false
	for key in ["event_popup", "plot_judgement_modal"]:
		var pv = root_node.get(key)
		if pv is CanvasItem:
			(pv as CanvasItem).visible = false
	var tb := _node("TopBar")
	if tb is CanvasItem:
		(tb as CanvasItem).visible = top_bar
	for key in ["alerts_row", "fps_label", "province_panel", "market_panel"]:
		var v = root_node.get(key)
		if v is CanvasItem:
			(v as CanvasItem).visible = false

## Answers every waiting event and plot judgement so no pop-up covers a shot.
func _clear_popups() -> void:
	for _i in range(60):
		if not bool(bridge.call("hasPendingEvent")):
			break
		var ev: Dictionary = bridge.call("getPendingEventDetails")
		bridge.call("chooseEventOption", int(ev.get("instanceID", -1)), 0)
	if bridge.has_method("getPendingPlotDiscovery"):
		for _i in range(60):
			var d: Dictionary = bridge.call("getPendingPlotDiscovery")
			if not bool(d.get("hasPending", false)):
				break
			bridge.call("resolvePlotDiscovery", int(d.get("id", -1)), "imprison")
	for key in ["event_popup", "plot_judgement_modal"]:
		var v = root_node.get(key)
		if v is CanvasItem:
			(v as CanvasItem).visible = false

func _new_game(tag: String) -> void:
	bridge.call("startNewGame", tag)
	root_node.call("_after_world_replaced")
	root_node.call("_close_top_left_windows", "")
	bridge.call("setSpeed", 0)
	if bridge.has_method("setFogOfWarForSnapshots"):
		bridge.call("setFogOfWarForSnapshots", false)
	root_node.call("_select_map_mode", "political")
	root_node.call("_refresh_styles_and_country_labels")
	root_node.call("_refresh_armies", true)
	_clear_popups()
	await _settle(6)

## Records one shot. `move` gets t from 0 to 1 and sets the camera (and
## anything else) for that frame. A few frames before the first saved one
## let models, labels and the camera tilt settle.
func _wanted(name: String) -> bool:
	var only := OS.get_environment("GEZ_TRAILER_SHOTS").strip_edges()
	if only.is_empty():
		return true
	for p in only.split(",", false):
		if name.begins_with(p.strip_edges()):
			return true
	return false

func _shot(name: String, seconds: float, move: Callable, top_bar: bool = false) -> void:
	if not _wanted(name):
		return
	var dir := out_dir.path_join(name)
	DirAccess.make_dir_recursive_absolute(dir)
	var frames := int(round(seconds * FPS))
	move.call(0.0)
	_hud(top_bar)
	await _settle(10)
	var t0 := Time.get_ticks_msec()
	for i in range(frames):
		move.call(float(i) / float(maxi(1, frames - 1)))
		_hud(top_bar)
		await RenderingServer.frame_post_draw
		var img := root.get_viewport().get_texture().get_image()
		if img == null or img.is_empty():
			push_error("trailer: empty frame %s/%d" % [name, i])
			continue
		img.save_png(dir.path_join("%05d.png" % i))
		await process_frame
	shot_log.append("%s %d" % [name, frames])
	print("trailer: %s %d frames in %d s" % [name, frames, (Time.get_ticks_msec() - t0) / 1000])

## A camera move from one point and zoom to another, zoom eased in log space.
func _fly(a: Vector2, za: float, b: Vector2, zb: float) -> Callable:
	return func(t: float) -> void:
		var e := _ease(t)
		var z := exp(lerpf(log(za), log(zb), e))
		root_node.call("focus_map_point", a.lerp(b, e), z)

# --- the shots ---------------------------------------------------------------

func _run() -> void:
	await _settle(6)
	for _i in range(240):
		if root_node.get("bridge") != null and root_node.get("title_screens") != null and not root_node.get("title_screens").visible:
			break
		await process_frame
	bridge = root_node.get("bridge")
	if bridge == null:
		push_error("trailer: GezGodotBridge not loaded")
		quit(1)
		return

	# 1. The painted chart of the whole Old World closing in on Constantinople.
	await _new_game("TUR")
	root_node.call("_show_whole_map")
	await _settle(3)
	var whole_zoom: float = root_node.get("zoom")
	var map_size: Vector2 = root_node.get("map_size")
	var bosporus := _pt(41.0, 29.0)
	await _shot("01_chart_zoom", 7.0, _fly(map_size * 0.5, whole_zoom, bosporus, _k(2.6)))
	# 2. Down into the 3D city, the towns and fleets of the Marmara.
	var models := bosporus + Vector2(-30, 10) * MapScale.k
	await _shot("02_constantinople", 5.0, _fly(bosporus, _k(2.6), models, _k(5.5)))
	# 3. Venice and its lagoon, drifting east.
	var venice := _pt(45.44, 12.33)
	await _shot("03_venice", 4.0, _fly(venice + Vector2(-12, 4) * MapScale.k, _k(5.2), venice + Vector2(10, -2) * MapScale.k, _k(5.6)))

	# 4. The Holy Roman Empire: Cologne close up, then the Imperial Diet.
	await _new_game("HAB")
	var cologne := _pt(50.94, 6.96)
	await _shot("04_cologne", 3.0, _fly(cologne + Vector2(-8, 6) * MapScale.k, _k(5.0), cologne, _k(5.6)))
	var empire := _pt(49.5, 11.0)
	root_node.call("_toggle_imperial_diet_window")
	await _shot("05_imperial_diet", 4.5, _fly(empire + Vector2(-20, 0) * MapScale.k, _k(1.3), empire, _k(1.6)), true)
	root_node.call("_close_top_left_windows", "")

	# 5. Japan: Kyoto, then the Bakufu.
	await _new_game("ASH")
	var kyoto := _pt(35.01, 135.77)
	await _shot("06_kyoto", 3.0, _fly(kyoto + Vector2(10, 6) * MapScale.k, _k(4.6), kyoto, _k(5.4)))
	root_node.call("_toggle_shogunate_window")
	await _shot("07_bakufu", 4.5, _fly(_pt(35.5, 137.0), _k(1.7), _pt(35.2, 136.0), _k(2.1)), true)
	root_node.call("_close_top_left_windows", "")

	# 6. Ming China: Beijing, then the Tributary Court.
	await _new_game("MNG")
	var beijing := _pt(39.9, 116.4)
	await _shot("08_beijing", 3.0, _fly(beijing + Vector2(-10, 8) * MapScale.k, _k(4.6), beijing, _k(5.4)))
	root_node.call("_toggle_mandate_window")
	await _shot("09_tributary_court", 4.5, _fly(_pt(33.0, 112.0), _k(0.9), _pt(34.0, 114.0), _k(1.1)), true)
	root_node.call("_close_top_left_windows", "")

	# 7. The map timelapse, 1453 to 1600 (or as far as the time budget allows).
	if _wanted("10_timelapse"):
		await _new_game("TUR")
		var t0 := Time.get_ticks_msec()
		var yr := 1453
		while yr < TIMELAPSE_END_YEAR and Time.get_ticks_msec() - t0 < SIM_BUDGET_MSEC:
			bridge.call("advanceSimulationDays", 365)
			var top: Dictionary = bridge.call("getPlayerTopBarDetails")
			yr = int(top.get("year", yr))
			if yr % 10 == 0:
				print("trailer: simulated to %d" % yr)
		print("trailer: timelapse runs to %d (%d s)" % [yr, (Time.get_ticks_msec() - t0) / 1000])
		_clear_popups()
		root_node.call("_after_world_replaced")
		root_node.call("_select_map_mode", "political")
		root_node.call("_show_whole_map")
		root_node.call("_toggle_timelapse_window")
		var tl = root_node.get("timelapse_ui")
		var years: int = 0
		if tl != null:
			tl.call("refresh")
			years = int((tl.get("_years") as Array).size())
		var europe := _pt(46.0, 25.0)
		var wz: float = root_node.get("zoom")
		var tl_move := func(t: float) -> void:
			var e := _ease(t)
			root_node.call("focus_map_point", map_size * 0.5 + (europe - map_size * 0.5) * 0.35 * e, wz * lerpf(1.0, 1.25, e))
			if tl != null and years > 1:
				# Hold the first and last years a moment.
				var u := clampf((t - 0.08) / 0.84, 0.0, 1.0)
				tl.call("_on_slider_changed", float(int(round(u * float(years - 1)))))
		await _shot("10_timelapse", 7.0, tl_move, true)

	var f := FileAccess.open(out_dir.path_join("shots.txt"), FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(shot_log) + "\n")
		f.close()
	print("trailer: done")
	quit(0)
