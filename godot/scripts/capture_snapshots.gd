extends SceneTree

# Renders screenshots of the main Godot map screen and each UI window, saving
# PNGs into $GEZ_GODOT_SNAPSHOT_DIR (or res://snapshots).
# Run: godot --path godot --script res://scripts/capture_snapshots.gd

var main_scene: PackedScene = load("res://scenes/Main.tscn")
var root_node: Control
var out_dir: String

func _initialize() -> void:
	out_dir = OS.get_environment("GEZ_GODOT_SNAPSHOT_DIR")
	if out_dir.is_empty():
		out_dir = ProjectSettings.globalize_path("res://snapshots")
	DirAccess.make_dir_recursive_absolute(out_dir)

	# The game's default window (project.godot), so overflow shows up here.
	root.size = Vector2i(1440, 900)
	DisplayServer.window_set_size(Vector2i(1440, 900))

	var motion := root.get_node_or_null("Motion")
	if motion != null:
		motion.set("enabled", false)   # windows open at once for screenshots (Phase 20 part 7)
	root_node = main_scene.instantiate()
	root_node.set("show_main_menu_at_start", false)   # Phase 20 part 9: shot separately
	root.add_child(root_node)
	call_deferred("_run_captures")

func _settle(frames: int = 3) -> void:
	for _i in range(frames):
		await process_frame
	await RenderingServer.frame_post_draw

func _save_shot(filename: String) -> void:
	await _settle(4)
	var img := root.get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		push_error("Empty viewport image for " + filename)
		return
	var path := out_dir.path_join(filename)
	var err := img.save_png(path)
	if err == OK:
		print("snapshot: " + path)
	else:
		push_error("Failed saving %s (err=%d)" % [path, err])

## Answers every waiting event (first choice) and hides the pop-up, so a
## window shot after a long run is not covered by it.
func _clear_events(bridge: Object) -> void:
	for _i in range(60):
		if not bool(bridge.call("hasPendingEvent")):
			break
		var ev: Dictionary = bridge.call("getPendingEventDetails")
		bridge.call("chooseEventOption", int(ev.get("instanceID", -1)), 0)
	root_node.call("_on_event_resolved")
	root_node.call("_open_event_popup")

## The game window at another size (Main lays itself out again).
func _set_window_size(sz: Vector2i) -> void:
	root.size = sz
	DisplayServer.window_set_size(sz)
	await _settle(6)
	root_node.call("_fit_top_bar")

func _run_captures() -> void:
	await _settle(6)
	# the world is built a couple of frames after the loading screen (Phase 20 part 9)
	for _i in range(120):
		if root_node.get("bridge") != null and bool(root_node.get("title_screens") != null and not root_node.get("title_screens").visible):
			break
		await process_frame

	var bridge = root_node.get("bridge")
	if bridge == null:
		push_error("GezGodotBridge not loaded — aborting snapshots.")
		quit(1)
		return

	# Ensure paused at start date.
	bridge.call("setSpeed", 0)

	# Owner, 5 Dec 2026: fog of war (on by default) dims land the Ottomans
	# cannot see. One shot with it, then off so the other shots still show
	# battles and enemy armies.
	root_node.call("_refresh_fog_if_changed")
	await _save_shot("godot_fog_of_war.png")
	bridge.call("setFogOfWarForSnapshots", false)
	root_node.call("_refresh_styles_and_country_labels")
	root_node.call("_refresh_armies", true)

	# Focus Konstantiniyye (~41N, 29E), open its province panel and market panel for main screen shot.
	var focus_pt: Vector2 = bridge.call("getFocusPoint", 41.01, 28.95)
	var sel_id: int = int(bridge.call("selectAt", int(round(focus_pt.x)), int(round(focus_pt.y))))
	if sel_id >= 2:
		root_node.call("_select_province_by_index", sel_id - 2)
		var details: Dictionary = bridge.call("getSelectedProvinceDetails", false)
		var mkt_idx: int = int(details.get("marketIndex", -1))
		if mkt_idx >= 0:
			root_node.call("_open_market_panel", mkt_idx)
	await _save_shot("godot_screen_main.png")

	# Phase 20 part 2: the province's buildings and build menu (building and goods icons).
	root_node.set("current_prov_tab", "economy")
	root_node.set("prov_show_build", true)
	root_node.call("_refresh_province_panel")
	await _save_shot("godot_province_build.png")
	root_node.set("prov_show_build", false)
	root_node.set("current_prov_tab", "overview")

	# Owner's pick A (5 Dec 2026): each province tab must fit the strip
	# without scrolling. Shot with the market window closed.
	var mp0 = root_node.get("market_panel")
	if mp0 is Control:
		(mp0 as Control).visible = false
	for tab in ["overview", "economy", "people", "military"]:
		root_node.set("current_prov_tab", tab)
		root_node.call("_refresh_province_panel")
		await _save_shot("godot_province_%s.png" % tab)
	root_node.set("current_prov_tab", "overview")
	root_node.call("_refresh_province_panel")

	# Close province/market panels for clean per-window captures.
	var pp = root_node.get("province_panel")
	if pp is Control:
		(pp as Control).visible = false
	var mp = root_node.get("market_panel")
	if mp is Control:
		(mp as Control).visible = false

	# Phase 20.6 part 3b: the right-hand outliner (top right), alone.
	var outl = root_node.get("outliner")
	if outl != null:
		outl.call("refresh", true)
		await _save_shot("godot_outliner.png")
	# Owner's pick B (5 Dec 2026): the menu tabs, Economy open.
	if root_node.has_method("_toggle_menu"):
		root_node.call("_toggle_menu", 1)
		await _settle(3)
		await _save_shot("godot_menu_tabs.png")
		root_node.call("_close_menu")

	# Each top-left window.
	var windows := [
		["_toggle_budget_window", "godot_budget.png"],
		["_toggle_trade_window", "godot_trade.png"],
		["_toggle_court_window", "godot_court.png"],
		["_toggle_government_window", "godot_government.png"],
		["_toggle_religion_window", "godot_religion_window.png"],
		["_toggle_diplomacy_window", "godot_diplomacy.png"],
		["_toggle_wars_window", "godot_wars.png"],
		["_toggle_armies_window", "godot_armies.png"],
		["_toggle_imperial_diet_window", "godot_imperial_diet.png"],
	]
	for entry in windows:
		root_node.call(entry[0])
		await _save_shot(entry[1])

	root_node.call("_close_top_left_windows", "")

	# Phase 22: the peace window for the player's first war (1453: the
	# Ottomans against Albania), with one province picked so the meter moves.
	var wd_var: Variant = bridge.call("getWarsDetails", false)
	var wd: Dictionary = wd_var if wd_var is Dictionary else {}
	var war_rows: Array = wd.get("wars", [])
	if not war_rows.is_empty() and war_rows[0] is Dictionary:
		var wid := str((war_rows[0] as Dictionary).get("warID", (war_rows[0] as Dictionary).get("id", "")))
		if not wid.is_empty():
			root_node.call("_open_wars_and_peace", wid)
			await _save_shot("godot_peace.png")
			var wui = root_node.get("wars_ui")
			var pd_var: Variant = bridge.call("getPeaceNegotiationDetails", wid, -1, "", 0.0, false, 0, "", "", false, false)
			var pd: Dictionary = pd_var if pd_var is Dictionary else {}
			var cede: Array = pd.get("cedeProvinces", [])
			if wui != null and not cede.is_empty() and cede[0] is Dictionary:
				var sel: Dictionary = wui.get("selected_provinces")
				sel[int((cede[0] as Dictionary).get("provinceIndex", -1))] = true
				wui.set("demand_humiliate", true)
				wui.set("include_reparations", true)
				wui.call("_refresh_peace_modal")
				await _save_shot("godot_peace_demand.png")
			root_node.call("_close_top_left_windows", "")

	# Phase 23 (owner's picks B & Y): Plots screen with plots on both sides,
	# invite-helper list, and the Judgement modal at 1440 x 900.
	bridge.call("setupPlotsShowcaseForSnapshots", false)
	root_node.call("_toggle_plots_window")
	await _save_shot("godot_plots.png")
	var pui1 = root_node.get("plots_ui")
	if pui1 != null:
		pui1.call("open_invite_helper_for_snapshots")
		await _save_shot("godot_plots_invite.png")
	# Phase 24 (owner's pick B): Spies tab inside Intrigue window at 1440 x 900.
	bridge.call("setupSpiesShowcaseForSnapshots")
	if pui1 != null:
		pui1.call("open_spies_tab", -1)
		await _save_shot("godot_spies.png")
		pui1.call("switch_tab", "plots")
	root_node.call("_close_top_left_windows", "")
	bridge.call("setupPlotsShowcaseForSnapshots", true)
	var pjm1 = root_node.get("plot_judgement_modal")
	if pjm1 != null:
		pjm1.call("open_pending_if_new", true)
		await _save_shot("godot_plot_judgement.png")
		pjm1.visible = false

	# Phase 26 (owner's pick A): Console drawer with help, cheated badge, and live auto-complete at 1440 x 900.
	var cui1 = root_node.get("console_ui")
	if cui1 != null:
		cui1.call("setup_for_snapshot")
		await _save_shot("godot_console.png")
		cui1.call("close_console")

	# Nation picker & Game menu modals.
	root_node.call("_toggle_nation_picker")
	await _save_shot("godot_nation_picker.png")
	root_node.call("_toggle_nation_picker")

	root_node.call("_toggle_game_menu")
	await _save_shot("godot_game_menu.png")
	root_node.call("_toggle_game_menu")

	# Phase 20 part 9: main menu and loading screen (stand-ins until the paintings arrive).
	root_node.call("open_main_menu")
	await _save_shot("godot_main_menu.png")
	var ts: Control = root_node.get("title_screens")
	ts.call("show_loading")
	await _save_shot("godot_loading.png")
	ts.call("hide_screens")

	# Phase 19: Play with Friends, the lobby on the map (a local-network game
	# hosted here, so it needs no internet) and the Players window.
	var mp_screen: Control = root_node.get("mp_ui")
	if mp_screen != null:
		root_node.call("open_main_menu")
		root_node.call("open_play_with_friends")
		await _save_shot("godot_mp_friends.png")
		mp_screen.call("_host_local")
		for _i in range(6):
			await _settle(2)
		await _save_shot("godot_mp_lobby.png")
		mp_screen.call("_tuck_lobby")
		await _settle(2)
		await _save_shot("godot_mp_lobby_tucked.png")
		mp_screen.call("_show_lobby")
		mp_screen.call("_ask_leave")
		for _i in range(3):
			await _settle(2)
		await _save_shot("godot_mp_leave.png")
		mp_screen.call("_leave")
		ts.call("hide_screens")

	# Whole-world map & sample map modes.
	root_node.call("_show_whole_map")
	await _save_shot("godot_map_world.png")

	# Phase 20.6 part 3: the map-mode dock, opened (bottom right).
	var mmb = root_node.get("map_mode_bar")
	if mmb != null:
		mmb.call("open_grid")
		await _save_shot("godot_map_mode_dock.png")
		mmb.call("close_grid")

	var mode_btns: Dictionary = root_node.get("map_mode_buttons")
	for mode_key in ["terrain", "religion", "diplomatic"]:
		if mode_btns.has(mode_key):
			(mode_btns[mode_key] as BaseButton).emit_signal("pressed")
			await _save_shot("godot_map_%s.png" % mode_key)

	# Phase 20.9: culture and faith names, zoomed out (whole map, Europe)
	# and in (Balkans); the "_before" shots hide the names.
	var lbl_layer: Control = root_node.get("labels_layer")
	var names_europe: Vector2 = bridge.call("getFocusPoint", 48.0, 18.0)
	var names_balkans: Vector2 = bridge.call("getFocusPoint", 42.5, 23.5)
	for nm in ["culture", "religion"]:
		root_node.call("_select_map_mode", nm)
		root_node.call("_show_whole_map")
		await _save_shot("godot_names_%s_world.png" % nm)
		root_node.call("focus_map_point", names_europe, 0.8 / MapScale.k)
		await _save_shot("godot_names_%s_europe.png" % nm)
		lbl_layer.visible = false
		await _save_shot("godot_names_%s_europe_before.png" % nm)
		lbl_layer.visible = true
		root_node.call("focus_map_point", names_balkans, 2.6 / MapScale.k)
		await _save_shot("godot_names_%s_close.png" % nm)

	# Phase 17: the 3D map, tilted as you zoom in (political mode).
	if mode_btns.has("political"):
		(mode_btns["political"] as BaseButton).emit_signal("pressed")
	var bosporus: Vector2 = bridge.call("getFocusPoint", 41.0, 29.0)
	root_node.call("focus_map_point", bosporus, 3.0 / MapScale.k)
	await _save_shot("godot_map_3d_balkans.png")
	var alps: Vector2 = bridge.call("getFocusPoint", 46.5, 9.5)
	root_node.call("focus_map_point", alps, 6.5 / MapScale.k)
	await _save_shot("godot_map_3d_alps.png")
	# Phase 17 part 2: towns, forts, ports and armies as 3D models.
	root_node.call("focus_map_point", bosporus + Vector2(-30, 10) * MapScale.k, 5.5 / MapScale.k)
	await _save_shot("godot_map_3d_models.png")
	var cairo: Vector2 = bridge.call("getFocusPoint", 30.0, 31.2)
	root_node.call("focus_map_point", cairo, 4.5 / MapScale.k)
	await _save_shot("godot_map_3d_islamic.png")
	var delhi: Vector2 = bridge.call("getFocusPoint", 28.6, 77.2)
	root_node.call("focus_map_point", delhi, 4.5 / MapScale.k)
	await _save_shot("godot_map_3d_indian.png")
	var steppe: Vector2 = bridge.call("getFocusPoint", 47.0, 55.0)
	root_node.call("focus_map_point", steppe, 4.0 / MapScale.k)
	await _save_shot("godot_map_3d_steppe.png")
	var tibet: Vector2 = bridge.call("getFocusPoint", 29.6, 91.1)
	root_node.call("focus_map_point", tibet, 4.5 / MapScale.k)
	await _save_shot("godot_map_3d_eastasian.png")
	var caucasus: Vector2 = bridge.call("getFocusPoint", 42.5, 44.0)
	root_node.call("focus_map_point", caucasus, 4.0 / MapScale.k)
	await _save_shot("godot_map_3d_caucasus.png")
	# Screen check before "Kayser": Africa (Niger bend; Great Lakes with Lake Victoria).
	var niger: Vector2 = bridge.call("getFocusPoint", 16.5, -3.5)
	root_node.call("focus_map_point", niger, 4.0 / MapScale.k)
	await _save_shot("godot_map_3d_westafrica.png")
	var victoria: Vector2 = bridge.call("getFocusPoint", -1.5, 33.0)
	root_node.call("focus_map_point", victoria, 2.5 / MapScale.k)
	await _save_shot("godot_map_3d_eastafrica.png")
	# Phase 20.9: Southeast Asia zoomed out (army badges merge per country
	# instead of piling up) and the Ural on the steppe.
	var seasia: Vector2 = bridge.call("getFocusPoint", 15.0, 101.0)
	root_node.call("focus_map_point", seasia, 0.75 / MapScale.k)
	await _save_shot("godot_badges_seasia.png")
	var ural: Vector2 = bridge.call("getFocusPoint", 49.5, 52.5)
	root_node.call("focus_map_point", ural, 2.0 / MapScale.k)
	await _save_shot("godot_map_ural.png")
	# Phase 20.7: border and coast close-ups (smooth lines from the baked field).
	root_node.call("focus_map_point", bosporus, 7.5 / MapScale.k)
	await _save_shot("godot_map_borders_close.png")
	var tuscany: Vector2 = bridge.call("getFocusPoint", 43.5, 11.5)
	root_node.call("focus_map_point", tuscany, 2.2 / MapScale.k)
	await _save_shot("godot_map_borders_italy.png")
	var aegean: Vector2 = bridge.call("getFocusPoint", 38.0, 24.5)
	root_node.call("focus_map_point", aegean, 0.6 / MapScale.k)
	await _save_shot("godot_map_borders_chart.png")

	# Phase 20.7: close-up shots of the 1453 landmarks.
	for lm in [
		["godot_landmark_florence.png", 43.770, 11.260],
		["godot_landmark_paris.png", 48.860, 2.350],
		["godot_landmark_cologne.png", 50.940, 6.960],
		["godot_landmark_london.png", 51.510, -0.130],
		["godot_landmark_granada.png", 37.180, -3.600],
		["godot_landmark_cairo.png", 30.040, 31.240],
		["godot_landmark_jerusalem.png", 31.770, 35.210],
		["godot_landmark_lalibela.png", 12.030, 39.040],
		["godot_landmark_samarkand.png", 39.650, 66.960],
		["godot_landmark_delhi.png", 28.610, 77.210],
		["godot_landmark_vijayanagara.png", 15.340, 76.460],
		["godot_landmark_gyantse.png", 28.910, 89.600],
		["godot_landmark_beijing.png", 39.900, 116.400],
		["godot_landmark_kyoto.png", 35.010, 135.770],
		["godot_landmark_hanyang.png", 37.570, 126.980],
	]:
		var lpt: Vector2 = bridge.call("getFocusPoint", lm[1], lm[2])
		root_node.call("focus_map_point", lpt, 5.5 / MapScale.k)
		await _save_shot(lm[0])

	# Phase 9 Battle & Siege Assault Snapshots:
	# Start a fresh Ottoman game and march the Imperial Army to Kruje (660) to engage Albania.
	bridge.call("startNewGame", "TUR")
	await _settle(3)
	var army_id := -1
	var armies_info: Dictionary = bridge.call("getArmiesWindowDetails")
	for a_item in armies_info.get("armies", []):
		if a_item is Dictionary and str(a_item.get("name", "")).contains("Imperial"):
			army_id = int(a_item.get("armyId", -1))
			break
	if army_id < 0:
		var fallback_armies: Array = armies_info.get("armies", [])
		if not fallback_armies.is_empty():
			army_id = int(fallback_armies[0].get("armyId", -1))

	if army_id >= 0:
		bridge.call("orderArmyMove", army_id, 660)
		bridge.call("setSpeed", 5)
		var steps := 0
		while steps < 2500 and not bool(bridge.call("hasPendingBattlePrompt")):
			bridge.call("tickFrame", 0.1)
			steps += 1
		if bool(bridge.call("hasPendingBattlePrompt")):
			bridge.call("chooseLeadBattleInPerson")
			var bc: Variant = root_node.get("battle_choice_panel")
			if bc is Control:
				(bc as Control).visible = false
			var bv: Variant = root_node.get("battle_view")
			if bv is Control:
				bv.call("open_battle")
				bv.call("_select_all_player_units")
				bv.call("refresh_state")
				await _save_shot("godot_battle_deploy.png")

				bridge.call("startTacticalBattle")
				bridge.call("setTacticalBattleSpeed", 2)
				var st_b: Dictionary = bridge.call("getBattleState")
				var p_side_int := 1 if str(st_b.get("playerSide", "attacker")) == "defender" else 0
				var unit_indices: PackedStringArray = []
				var march_x := 460.0 if p_side_int == 0 else 650.0
				for u in st_b.get("units", []):
					if u is Dictionary and int(u.get("side", 0)) == p_side_int:
						unit_indices.append(str(int(u.get("index", -1))))
				var csv := ",".join(unit_indices)
				bridge.call("orderBattleStance", csv, "advance")
				bridge.call("orderBattleFrontline", csv, march_x, 180.0, march_x, 620.0)
				for _t in range(28):
					bridge.call("tickTacticalBattle", 0.5)
				bv.call("refresh_state")
				await _save_shot("godot_battle_fight.png")

				bridge.call("setTacticalBattleSpeed", 3)
				var guard := 0
				while guard < 1200:
					var cur_st: Dictionary = bridge.call("getBattleState")
					if str(cur_st.get("phase", "")) == "ended":
						break
					bridge.call("tickTacticalBattle", 0.5)
					guard += 1
				bv.call("refresh_state")
				await _save_shot("godot_battle_result.png")

				bridge.call("finishTacticalBattle")
				bv.call("close_battle")
				root_node.call("_on_tactical_battle_closed")

				# Deterministic breached fort storm assault: Muscovy besieging Tver (571).
				bridge.call("startNewGame", "MOS")
				await _settle(2)
				bridge.call("selectProvinceByIndex", 571)
				var tve_info: Dictionary = bridge.call("getSelectedProvinceDetails", false)
				var tve_cid := int(tve_info.get("ownerIndex", -1))
				bridge.call("declareWar", tve_cid, 0, true, "")
				var mos_armies: Array = bridge.call("getArmiesWindowDetails").get("armies", [])
				var mos_aid := -1
				if not mos_armies.is_empty() and mos_armies[0] is Dictionary:
					mos_aid = int(mos_armies[0].get("armyId", -1))
				if mos_aid >= 0:
					bridge.call("orderArmyMove", mos_aid, 571)
				bridge.call("setSpeed", 5)
				var siege_steps := 0
				var assault_opened := false
				while siege_steps < 400:
					bridge.call("tickFrame", 0.08)
					if bool(bridge.call("hasPendingBattlePrompt")):
						bridge.call("chooseAutoResolveBattle")
						if mos_aid >= 0:
							bridge.call("orderArmyMove", mos_aid, 571)
						bridge.call("setSpeed", 5)
					var req: Dictionary = bridge.call("requestStormAssaultChoice", 571)
					if bool(req.get("opened", false)):
						bridge.call("chooseLeadBattleInPerson")
						if bc is Control:
							(bc as Control).visible = false
						bv.call("open_battle")
						bv.call("_select_all_player_units")
						# Assign ladders / battering ram to attacking infantry regiments
						var ast: Dictionary = bridge.call("getBattleState")
						var inf_list: PackedStringArray = []
						for u in ast.get("units", []):
							if u is Dictionary and int(u.get("side", 0)) == 0 and str(u.get("category", "")) == "infantry":
								inf_list.append(str(int(u.get("index", -1))))
						if inf_list.size() >= 1:
							bridge.call("orderBattleSiegeEquipment", inf_list[0], "ladders")
						if inf_list.size() >= 2:
							bridge.call("orderBattleSiegeEquipment", inf_list[1], "ram")
						bridge.call("startTacticalBattle")
						bridge.call("setTacticalBattleSpeed", 2)
						for _s in range(18):
							bridge.call("tickTacticalBattle", 0.5)
						bv.call("refresh_state")
						await _save_shot("godot_assault.png")
						bridge.call("finishTacticalBattle")
						bv.call("close_battle")
						root_node.call("_on_tactical_battle_closed")
						assault_opened = true
						break
					siege_steps += 1
				if not assault_opened:
					push_warning("Tver siege did not breach within snapshot guard; godot_assault.png skipped.")
		else:
			push_warning("No field battle prompt occurred while marching Imperial Army to Kruje (660).")

	# Phase 20.6: the battle view on a fixed picture (BattleShowcase), so the
	# 3D battle is always shot even when no field battle comes up above:
	# whole view plus a close-up of the melee (labels, selection, smoke).
	var bv_show: Variant = root_node.get("battle_view")
	if bv_show is Control:
		var sel: Array[int] = [0, 2]
		bv_show.call("show_state", preload("res://scripts/BattleShowcase.gd").state(), sel)
		await _save_shot("godot_battle_showcase.png")
		var full := root.get_viewport().get_texture().get_image()
		if full != null and not full.is_empty():
			var w := full.get_width()
			var h := full.get_height()
			var crop := full.get_region(Rect2i(int(w * 0.33), int(h * 0.2), int(w * 0.31), int(h * 0.49)))
			crop.resize(crop.get_width() * 2, crop.get_height() * 2, Image.INTERPOLATE_LANCZOS)
			crop.save_png(out_dir.path_join("godot_battle_closeup.png"))
		bv_show.call("close_battle")

	# Phase 10 Naval Snapshots (Venice, Adriatic & Aegean fleets, Fleet Panel, Naval Battle):
	bridge.call("startNewGame", "VEN")
	root_node.call("_after_world_replaced")
	await _settle(2)
	if mode_btns.has("political"):
		(mode_btns["political"] as BaseButton).emit_signal("pressed")
	var med_fp: Vector2 = bridge.call("getFocusPoint", 41.2, 19.5)
	var fleet_zoom := 2.8 / MapScale.k
	root_node.set("zoom", fleet_zoom)
	root_node.set("offset", root_node.call("_clamped_offset", root_node.size * 0.5 - med_fp * fleet_zoom, fleet_zoom))
	root_node.call("_sync_camera_uniforms")
	root_node.call("_refresh_fleets", true)
	await _save_shot("godot_fleets_map.png")

	# Open Venice Fleet Panel (SelectedFleetPanel at bottom-right + NaviesWindowPanel at top-left, zero overlap)
	var navies_info: Dictionary = bridge.call("getNaviesWindowDetails")
	var ven_fleets: Array = navies_info.get("fleets", [])
	var ven_fid := -1
	if not ven_fleets.is_empty() and ven_fleets[0] is Dictionary:
		ven_fid = int((ven_fleets[0] as Dictionary).get("fleetId", -1))
	if ven_fid >= 0:
		bridge.call("selectFleet", ven_fid)
	root_node.call("_toggle_fleets_window")
	root_node.call("_after_fleet_action")
	await _save_shot("godot_fleet_panel.png")

	root_node.call("_close_top_left_windows", "")
	if pp is Control:
		(pp as Control).visible = false

	# Trigger a Venice vs Ottoman naval battle in the Aegean Sea
	var tur_fp: Vector2 = bridge.call("getFocusPoint", 41.01, 28.95)
	var tur_sel: int = int(bridge.call("selectAt", int(round(tur_fp.x)), int(round(tur_fp.y))))
	if tur_sel >= 2:
		var tur_info: Dictionary = bridge.call("getSelectedProvinceDetails", false)
		var tur_cid: int = int(tur_info.get("ownerIndex", -1))
		if tur_cid >= 0:
			bridge.call("declareWar", tur_cid, 0, true, "")
	if ven_fid >= 0:
		var aeg_fp: Vector2 = bridge.call("getFocusPoint", 40.0, 25.4)
		bridge.call("orderFleetMoveAt", ven_fid, int(round(aeg_fp.x)), int(round(aeg_fp.y)))
		if ven_fleets.size() > 1 and ven_fleets[1] is Dictionary:
			var aeg_fid := int((ven_fleets[1] as Dictionary).get("fleetId", -1))
			if aeg_fid >= 0:
				bridge.call("orderFleetMoveAt", aeg_fid, int(round(aeg_fp.x)), int(round(aeg_fp.y)))
		bridge.call("setSpeed", 5)
		var n_steps := 0
		var found_battle := false
		var battle_sz := -1
		while n_steps < 800:
			bridge.call("tickFrame", 0.1)
			if bool(bridge.call("hasPendingBattlePrompt")):
				bridge.call("chooseAutoResolveBattle")
			var mf: Dictionary = bridge.call("getMapFleetsData")
			var bats: Array = mf.get("battles", [])
			for b_v in bats:
				if b_v is Dictionary:
					var bd: Dictionary = b_v
					var atag: String = str(bd.get("attackerTag", ""))
					var dtag: String = str(bd.get("defenderTag", ""))
					if atag == "VEN" or dtag == "VEN" or atag == "TUR" or dtag == "TUR":
						found_battle = true
						battle_sz = int(bd.get("seaZoneIndex", -1))
						break
			if found_battle:
				bridge.call("setSpeed", 0)
				break
			n_steps += 1
		if found_battle and battle_sz >= 0:
			var b_pt: Vector2 = bridge.call("getSeaZoneFocusPoint", battle_sz)
			var b_zoom := 5.0 / MapScale.k
			root_node.set("zoom", b_zoom)
			root_node.set("offset", root_node.call("_clamped_offset", root_node.size * 0.5 - b_pt * b_zoom, b_zoom))
			root_node.call("_sync_camera_uniforms")
		else:
			push_warning("No VEN vs TUR naval battle found within snapshot guard.")
	root_node.call("_toggle_wars_window")
	root_node.call("_after_fleet_action")
	await _save_shot("godot_naval_battle.png")

	# Phase 12: the Plague map and the Rebels window after five years. The
	# Ottoman peasants are taxed double from day one so a faction is brewing.
	bridge.call("startNewGame", "TUR")
	root_node.call("_after_world_replaced")
	root_node.call("_close_top_left_windows", "")
	bridge.call("setTaxLevel", 0, 2.0)
	bridge.call("advanceSimulationDays", 1825)
	root_node.call("_after_world_replaced")
	root_node.call("_select_map_mode", "plague")
	root_node.call("_show_whole_map")
	await _save_shot("godot_map_plague.png")
	_clear_events(bridge)
	root_node.call("_select_map_mode", "unrest")
	root_node.call("_toggle_rebels_window")
	await _save_shot("godot_rebels_window.png")
	root_node.call("_close_top_left_windows", "")

	# Phase 20.9: occupation stripes, mid-war. Run on (a month at a time,
	# up to two more years) until somewhere has a few occupied provinces,
	# then look at the biggest cluster with and without the stripes.
	var occ_focus: Vector3 = bridge.call("getOccupationFocus")
	var occ_tries := 0
	while occ_focus.z < 4.0 and occ_tries < 24:
		bridge.call("advanceSimulationDays", 30)
		occ_focus = bridge.call("getOccupationFocus")
		occ_tries += 1
	_clear_events(bridge)
	root_node.call("_after_world_replaced")
	root_node.call("_select_map_mode", "political")
	if occ_focus.x >= 0.0:
		var occ_mat: ShaderMaterial = root_node.get("map_material")
		root_node.call("focus_map_point", Vector2(occ_focus.x, occ_focus.y), 2.6 / MapScale.k)
		await _save_shot("godot_occupation_war.png")
		occ_mat.set_shader_parameter("show_occupation", false)
		await _save_shot("godot_occupation_war_before.png")
		occ_mat.set_shader_parameter("show_occupation", true)
		root_node.call("focus_map_point", Vector2(occ_focus.x, occ_focus.y), 0.9 / MapScale.k)
		await _save_shot("godot_occupation_war_far.png")
	else:
		push_warning("No occupied provinces for godot_occupation_war.png")

	# Phase 11 1520 Religion & Culture snapshot (simulate headless to 1520):
	bridge.call("startNewGame", "TUR")
	root_node.call("_after_world_replaced")
	root_node.call("_close_top_left_windows", "")
	bridge.call("advanceSimulationDays", 24400)
	var top_info: Dictionary = bridge.call("getPlayerTopBarDetails")
	var yr: int = int(top_info.get("year", 1453))
	while yr < 1520:
		bridge.call("advanceSimulationDays", 30)
		top_info = bridge.call("getPlayerTopBarDetails")
		yr = int(top_info.get("year", 1453))
	root_node.call("_after_world_replaced")
	if mode_btns.has("religion"):
		(mode_btns["religion"] as BaseButton).emit_signal("pressed")
	else:
		root_node.call("_select_map_mode", "religion")
	root_node.call("_show_whole_map")
	await _save_shot("godot_map_religion_1520.png")
	# Phase 18 screens, with 67 years of history behind them.
	_clear_events(bridge)
	root_node.call("_select_map_mode", "political")
	for entry in [
		["_toggle_chronicle_window", "godot_chronicle.png"],
		["_toggle_ledger_window", "godot_ledger.png"],
		["_toggle_timelapse_window", "godot_timelapse.png"],
	]:
		root_node.call(entry[0])
		await _save_shot(entry[1])
	root_node.call("_close_top_left_windows", "")

	# Phase 13: Technology window and Institutions map after simulating past Printing Press (1462).
	bridge.call("startNewGame", "VEN")
	root_node.call("_after_world_replaced")
	root_node.call("_close_top_left_windows", "")
	bridge.call("advanceSimulationDays", 4400) # ~1465: Renaissance spreading + Printing Press at Mainz
	root_node.call("_after_world_replaced")
	root_node.call("_select_map_mode", "institutions")
	root_node.call("_show_whole_map")
	await _save_shot("godot_map_institutions.png")
	_clear_events(bridge)
	root_node.call("_toggle_tech_window")
	await _save_shot("godot_technology_window.png")
	root_node.call("_close_top_left_windows", "")

	# Phase 14: Historical event pop-up (advance Hungary until a historical or chronicle event fires).
	bridge.call("startNewGame", "HUN")
	root_node.call("_after_world_replaced")
	root_node.call("_close_top_left_windows", "")
	root_node.call("_select_map_mode", "political")
	var event_steps: int = 0
	while not bool(bridge.call("hasPendingEvent")) and event_steps < 120:
		bridge.call("advanceSimulationDays", 30)
		event_steps += 1
	root_node.call("_refresh_styles_and_country_labels")
	root_node.call("_refresh_top_bar")
	root_node.call("_open_event_popup")
	await _save_shot("godot_event_popup.png")
	var pending_ev: Dictionary = bridge.call("getPendingEventDetails")
	if bool(pending_ev.get("hasPending", false)):
		bridge.call("chooseEventOption", int(pending_ev.get("instanceID", -1)), 0)
		root_node.call("_on_event_resolved")

	# Phase 20.8: Crowns to claim (Castile 1453).
	bridge.call("startNewGame", "CAS")
	root_node.call("_after_world_replaced")
	root_node.call("_close_top_left_windows", "")
	root_node.call("_select_map_mode", "political")
	root_node.call("_toggle_formables_window")
	await _save_shot("godot_crowns.png")
	root_node.call("_close_top_left_windows", "")

	# Phase 20.8: The Bakufu (Ashikaga Shogunate 1453).
	bridge.call("startNewGame", "ASH")
	root_node.call("_after_world_replaced")
	root_node.call("_close_top_left_windows", "")
	root_node.call("_toggle_shogunate_window")
	await _save_shot("godot_bakufu.png")
	root_node.call("_close_top_left_windows", "")

	# Phase 20.8: The Tributary Court (Ming 1453).
	bridge.call("startNewGame", "MNG")
	root_node.call("_after_world_replaced")
	root_node.call("_close_top_left_windows", "")
	root_node.call("_toggle_mandate_window")
	await _save_shot("godot_tributary_court.png")
	root_node.call("_close_top_left_windows", "")

	# Phase 20.8: The Sejm (Poland 1453).
	bridge.call("startNewGame", "POL")
	root_node.call("_after_world_replaced")
	root_node.call("_close_top_left_windows", "")
	root_node.call("_toggle_sejm_window")
	await _save_shot("godot_sejm.png")
	root_node.call("_close_top_left_windows", "")

	# Phase 20.8: The Kurultai (Northern Yuan 1453).
	bridge.call("startNewGame", "NYU")
	root_node.call("_after_world_replaced")
	root_node.call("_close_top_left_windows", "")
	root_node.call("_toggle_kurultai_window")
	await _save_shot("godot_kurultai.png")
	root_node.call("_close_top_left_windows", "")

	# Phase 20.8: The Mandala (Ayutthaya 1453).
	bridge.call("startNewGame", "AYU")
	root_node.call("_after_world_replaced")
	root_node.call("_close_top_left_windows", "")
	root_node.call("_toggle_mandala_window")
	await _save_shot("godot_mandala.png")
	root_node.call("_close_top_left_windows", "")

	# Phase 21: Mission trees (Ottomans 1453, with done, ready, open, and fork visible).
	bridge.call("startNewGame", "TUR")
	root_node.call("_after_world_replaced")
	root_node.call("_close_top_left_windows", "")
	# Phase 22 (owner's pick A): the peace window must fit a 1280 x 800 screen.
	var peace_wd_var: Variant = bridge.call("getWarsDetails", false)
	var peace_wd: Dictionary = peace_wd_var if peace_wd_var is Dictionary else {}
	var peace_rows: Array = peace_wd.get("wars", [])
	if not peace_rows.is_empty() and peace_rows[0] is Dictionary:
		root_node.call("_open_wars_and_peace", str((peace_rows[0] as Dictionary).get("warID", "")))
		await _save_shot("godot_1280_peace.png")
		root_node.call("_close_top_left_windows", "")
	bridge.call("completeMission", "ott_the_city_is_ours")
	bridge.call("completeMission", "ott_janissary_corps")
	bridge.call("completeMission", "ott_caffas_gate")
	root_node.call("_refresh_top_bar")
	root_node.call("_toggle_missions_window")
	var mui = root_node.get("missions_ui")
	if mui != null:
		mui.call("select_mission", "ott_kayser_i_rum")
	await _save_shot("godot_missions.png")
	root_node.call("_close_top_left_windows", "")

	# Screen check before "Kayser": long names. Hildesheim's prince-bishop has
	# the longest ruler name of 1453 (Bernhard II of Brunswick-Lüneburg); the
	# top bar also gets the longest crown name, as after forming it.
	var long_country := "Polish-Lithuanian Commonwealth"
	bridge.call("startNewGame", "HLD")
	root_node.call("_after_world_replaced")
	root_node.call("_close_top_left_windows", "")
	root_node.call("_select_map_mode", "political")
	var hld: Vector2 = bridge.call("getFocusPoint", 52.15, 9.95)
	root_node.call("focus_map_point", hld, 1.6 / MapScale.k)
	var tcb: Button = root_node.get("top_country_btn")
	tcb.text = long_country
	root_node.call("_fit_top_bar")
	root_node.call("_toggle_court_window")
	await _save_shot("godot_long_names_court.png")
	root_node.call("_toggle_imperial_diet_window")
	await _save_shot("godot_long_names_diet.png")
	root_node.call("_close_top_left_windows", "")

	# Screen check before "Kayser": a small laptop screen (1280 x 800).
	await _set_window_size(Vector2i(1280, 800))
	tcb.text = long_country
	root_node.call("_fit_top_bar")
	root_node.call("_toggle_court_window")
	await _save_shot("godot_1280_long_names.png")
	root_node.call("_close_top_left_windows", "")
	bridge.call("startNewGame", "TUR")
	root_node.call("_after_world_replaced")
	root_node.call("_close_top_left_windows", "")
	focus_pt = bridge.call("getFocusPoint", 41.01, 28.95)
	sel_id = int(bridge.call("selectAt", int(round(focus_pt.x)), int(round(focus_pt.y))))
	if sel_id >= 2:
		root_node.call("_select_province_by_index", sel_id - 2)
		var d2: Dictionary = bridge.call("getSelectedProvinceDetails", false)
		if int(d2.get("marketIndex", -1)) >= 0:
			root_node.call("_open_market_panel", int(d2.get("marketIndex", -1)))
	await _save_shot("godot_1280_main.png")
	var pp2 = root_node.get("province_panel")
	if pp2 is Control:
		(pp2 as Control).visible = false
	var mp2 = root_node.get("market_panel")
	if mp2 is Control:
		(mp2 as Control).visible = false
	for entry in [
		["_toggle_religion_window", "godot_1280_religion.png"],
		["_toggle_government_window", "godot_1280_government.png"],
		["_toggle_court_window", "godot_1280_court.png"],
		["_toggle_diplomacy_window", "godot_1280_diplomacy.png"],
	]:
		root_node.call(entry[0])
		await _save_shot(entry[1])
	root_node.call("_close_top_left_windows", "")
	# Phase 22 (owner's pick A): the peace window must fit a 1280 x 800 screen.
	var wd2_var: Variant = bridge.call("getWarsDetails", false)
	var wd2: Dictionary = wd2_var if wd2_var is Dictionary else {}
	var war_rows2: Array = wd2.get("wars", [])
	if not war_rows2.is_empty() and war_rows2[0] is Dictionary:
		root_node.call("_open_wars_and_peace", str((war_rows2[0] as Dictionary).get("warID", "")))
		await _save_shot("godot_1280_peace.png")
		root_node.call("_close_top_left_windows", "")
	bridge.call("completeMission", "ott_the_city_is_ours")
	bridge.call("completeMission", "ott_janissary_corps")
	bridge.call("completeMission", "ott_caffas_gate")
	root_node.call("_refresh_top_bar")
	root_node.call("_toggle_missions_window")
	var mui2 = root_node.get("missions_ui")
	if mui2 != null:
		mui2.call("select_mission", "ott_kayser_i_rum")
	await _save_shot("godot_1280_missions.png")
	root_node.call("_close_top_left_windows", "")
	# Phase 25 (owner's pick A): Great Powers & Ages tabbed window at 1280 x 800.
	root_node.call("_toggle_great_powers_window")
	await _save_shot("godot_1280_great_powers.png")
	root_node.call("_toggle_ages_window")
	await _save_shot("godot_1280_ages.png")
	root_node.call("_close_top_left_windows", "")
	# Phase 23 (owner's picks B & Y): Plots, invite-helper list, and Judgement at 1280 x 800.
	bridge.call("setupPlotsShowcaseForSnapshots", false)
	root_node.call("_toggle_plots_window")
	await _save_shot("godot_1280_plots.png")
	var pui2 = root_node.get("plots_ui")
	if pui2 != null:
		pui2.call("open_invite_helper_for_snapshots")
		await _save_shot("godot_1280_plots_invite.png")
	# Phase 24 (owner's pick B): Spies tab inside the tabbed Intrigue window at 1280 x 800.
	bridge.call("setupSpiesShowcaseForSnapshots")
	if pui2 != null:
		pui2.call("open_spies_tab", -1)
		await _save_shot("godot_1280_spies.png")
		pui2.call("switch_tab", "plots")
	root_node.call("_close_top_left_windows", "")
	bridge.call("setupPlotsShowcaseForSnapshots", true)
	var pjm2 = root_node.get("plot_judgement_modal")
	if pjm2 != null:
		pjm2.call("open_pending_if_new", true)
		await _save_shot("godot_1280_plot_judgement.png")
		pjm2.visible = false
	# Phase 26 (owner's pick A): Console drawer with help, cheated badge, and live auto-complete at 1280 x 800.
	var cui2 = root_node.get("console_ui")
	if cui2 != null:
		cui2.call("setup_for_snapshot")
		await _save_shot("godot_1280_console.png")
		cui2.call("close_console")

	# Phase 27 (owner's pick B): Custom Nation Designer entry points, all 5 tabs, and Day 1 playing as custom nation at 1280 x 800.
	var cn_ui = root_node.get("custom_nation_ui")
	if cn_ui != null:
		# 1. Seed a saved design so "My designs ▾" and Budget tab show saved entries cleanly
		cn_ui.call("load_showcase_arborea")
		cn_ui.call("_on_save_design")
		cn_ui.call("close_designer")

		# 2. Entry point: Choose Nation with "✦ Create Custom Nation…" & "My designs ▾"
		root_node.call("_close_top_left_windows", "")
		root_node.call("_open_nation_picker")
		await _settle(4)
		await _save_shot("godot_1280_custom_entry.png")
		var np_panel = root_node.get("nation_picker_panel")
		if np_panel != null:
			np_panel.visible = false

		# 3. Entry point: Multiplayer Lobby with "✦ Custom nation…" and custom nation player row
		var mp_ui = root_node.get("mp_ui")
		if mp_ui != null:
			bridge.call("mpHostLocal", "Player")
			cn_ui.call("load_showcase_arborea")
			var arb_json := JSON.stringify(cn_ui.get("_design"))
			cn_ui.call("close_designer")
			bridge.call("mpLobbyCommand", "custom_nation", arb_json, 0)
			mp_ui.call("_enter_lobby")
			mp_ui.set("_last_lobby_sig", "")
			mp_ui.call("_refresh_lobby")
			var cw_pos = mp_ui.get("chat_window")
			if cw_pos != null:
				cw_pos.visible = false
			await _settle(4)
			await _save_shot("godot_1280_custom_lobby.png")
			bridge.call("mpLeave")
			var lp = mp_ui.get("lobby_panel")
			if lp != null:
				lp.visible = false
			var cw = mp_ui.get("chat_window")
			if cw != null:
				cw.visible = false

		# 4. Layout B Designer: centre camera over Sardinia/Corsica, capture Flag, Identity, Ruler (3D), Land (with tooltip), Budget
		var sard_pt: Vector2 = bridge.call("getFocusPoint", 40.2, 9.0)
		root_node.call("focus_map_point", sard_pt, 2.2 / MapScale.k)
		cn_ui.call("load_showcase_arborea")
		await _settle(8)
		cn_ui.call("select_tab", "flag")
		await _settle(6)
		await _save_shot("godot_1280_custom_flag.png")

		cn_ui.call("select_tab", "identity")
		await _settle(4)
		await _save_shot("godot_1280_custom_identity.png")

		cn_ui.call("select_tab", "ruler")
		await _settle(10)
		await _save_shot("godot_1280_custom_ruler.png")

		cn_ui.call("select_tab", "land")
		cn_ui.call("show_hover_tooltip_for_province_name", "Grosseto", Vector2(920, 490))
		await _settle(4)
		await _save_shot("godot_1280_custom_land.png")

		cn_ui.call("select_tab", "budget")
		await _settle(4)
		await _save_shot("godot_1280_custom_budget.png")

		# 5. Day 1 playing as the custom nation (flag in top bar, land on the map)
		var start_res: Dictionary = cn_ui.call("start_current_design")
		cn_ui.call("close_designer")
		if bool(start_res.get("ok", false)):
			root_node.call("on_custom_nation_started", str(start_res.get("tag", "ARB")))
			root_node.call("focus_map_point", sard_pt, 2.2 / MapScale.k)
			await _settle(8)
			await _save_shot("godot_1280_custom_day1.png")

		# Restore standard 1453 Ottoman Empire for subsequent snapshots
		bridge.call("startNewGame", "TUR")
		root_node.call("_after_world_replaced")
		root_node.call("_close_top_left_windows", "")
	for entry in [
		["AYU", "_toggle_mandala_window", "godot_1280_mandala.png"],
		["POL", "_toggle_sejm_window", "godot_1280_sejm.png"],
		["NYU", "_toggle_kurultai_window", "godot_1280_kurultai.png"],
		["CAS", "_toggle_formables_window", "godot_1280_crowns.png"],
	]:
		bridge.call("startNewGame", entry[0])
		root_node.call("_after_world_replaced")
		root_node.call("_close_top_left_windows", "")
		root_node.call(entry[1])
		await _save_shot(entry[2])
		root_node.call("_close_top_left_windows", "")
	bridge.call("startNewGame", "HUN")
	root_node.call("_after_world_replaced")
	root_node.call("_close_top_left_windows", "")
	var ev_steps := 0
	while not bool(bridge.call("hasPendingEvent")) and ev_steps < 120:
		bridge.call("advanceSimulationDays", 30)
		ev_steps += 1
	root_node.call("_refresh_top_bar")
	root_node.call("_open_event_popup")
	await _save_shot("godot_1280_event_popup.png")
	_clear_events(bridge)

	# Owner's picks (5 Dec 2026): the new alerts at the start of a game, then
	# work under way in the outliner (bars and time left).
	bridge.call("startNewGame", "TUR")
	root_node.call("_after_world_replaced")
	root_node.call("_close_top_left_windows", "")
	root_node.call("_refresh_top_bar")
	root_node.set("_last_alerts_sig", "__init__")
	await _settle(4)
	await _save_shot("godot_alerts_start.png")
	var places := {"kons": Vector2(41.01, 28.95), "bursa": Vector2(40.19, 29.06),
		"venice": Vector2(45.44, 12.33), "smederevo": Vector2(44.66, 20.93)}
	var prov := {}
	for key in places:
		var pt: Vector2 = bridge.call("getFocusPoint", places[key].x, places[key].y)
		prov[key] = int(bridge.call("selectAt", int(round(pt.x)), int(round(pt.y)))) - 2
	for key in ["kons", "bursa"]:
		if int(prov[key]) < 0:
			continue
		root_node.call("_select_province_by_index", int(prov[key]))
		for t in range(60):
			if bool(bridge.call("buildInSelectedProvince", t)):
				break
	if int(prov["venice"]) >= 0:
		root_node.call("_select_province_by_index", int(prov["venice"]))
		var vd: Dictionary = bridge.call("getSelectedProvinceDetails", false)
		bridge.call("improveRelations", int(vd.get("ownerIndex", -1)))
	if int(prov["smederevo"]) >= 0:
		bridge.call("fabricateClaim", int(prov["smederevo"]))
	bridge.call("advanceSimulationDays", 45)
	_clear_events(bridge)
	root_node.call("_close_top_left_windows", "")
	root_node.call("_refresh_top_bar")
	var outl2 = root_node.get("outliner")
	if outl2 != null:
		outl2.call("refresh", true)
	await _settle(4)
	await _save_shot("godot_outliner_progress.png")

	print("All Godot snapshots captured to: " + out_dir)
	quit(0)
