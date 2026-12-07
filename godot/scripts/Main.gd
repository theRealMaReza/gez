extends Control

const Map3DScript := preload("res://scripts/Map3D.gd")
const MapProjectorScript := preload("res://scripts/MapProjector.gd")
const MapModelsScript := preload("res://scripts/MapModels.gd")
const IconsLayerScript := preload("res://scripts/MapIconsLayer.gd")
const LabelsLayerScript := preload("res://scripts/MapLabelsLayer.gd")
const ArmiesLayerScript := preload("res://scripts/MapArmiesLayer.gd")
const FleetsLayerScript := preload("res://scripts/MapFleetsLayer.gd")
const RoutesLayerScript := preload("res://scripts/MapRoutesLayer.gd")
const FaithLayerScript := preload("res://scripts/MapFaithLayer.gd")
const CalamityLayerScript := preload("res://scripts/MapCalamityLayer.gd")
const TechLayerScript := preload("res://scripts/MapTechLayer.gd")
const ArmyPanelScript := preload("res://scripts/ArmyPanel.gd")
const FleetPanelScript := preload("res://scripts/FleetPanel.gd")
const BudgetPanelScript := preload("res://scripts/BudgetPanel.gd")
const TradePanelScript := preload("res://scripts/TradePanel.gd")
const CourtPanelScript := preload("res://scripts/CourtPanel.gd")
const GovernmentPanelScript := preload("res://scripts/GovernmentPanel.gd")
const ReligionPanelScript := preload("res://scripts/ReligionPanel.gd")
const RebelsPanelScript := preload("res://scripts/RebelsPanel.gd")
const TechnologyPanelScript := preload("res://scripts/TechnologyPanel.gd")
const ChroniclePanelScript := preload("res://scripts/ChroniclePanel.gd")
const ImperialDietPanelScript := preload("res://scripts/ImperialDietPanel.gd")
const FormablesPanelScript := preload("res://scripts/FormablesPanel.gd")
const ShogunatePanelScript := preload("res://scripts/ShogunatePanel.gd")
const MandatePanelScript := preload("res://scripts/MandatePanel.gd")
const SejmPanelScript := preload("res://scripts/SejmPanel.gd")
const KurultaiPanelScript := preload("res://scripts/KurultaiPanel.gd")
const MandalaPanelScript := preload("res://scripts/MandalaPanel.gd")
const MissionsPanelScript := preload("res://scripts/MissionsPanel.gd")
const GreatPowersAgesPanelScript := preload("res://scripts/GreatPowersAgesPanel.gd")
const PlotsPanelScript := preload("res://scripts/PlotsPanel.gd")
const PlotJudgementModalScript := preload("res://scripts/PlotJudgementModal.gd")
const ConsolePanelScript := preload("res://scripts/ConsolePanel.gd")
const CustomNationPanelScript := preload("res://scripts/CustomNationPanel.gd")
const LedgerPanelScript := preload("res://scripts/LedgerPanel.gd")
const TimelapsePanelScript := preload("res://scripts/TimelapsePanel.gd")
const DiplomacyPanelScript := preload("res://scripts/DiplomacyPanel.gd")
const WarsPanelScript := preload("res://scripts/WarsPanel.gd")
const BattleViewScript := preload("res://scripts/BattleView.gd")
const EventPopupScript := preload("res://scripts/EventPopup.gd")
const TooltipManagerScript := preload("res://scripts/TooltipManager.gd")
const AlertsRowScript := preload("res://scripts/AlertsRow.gd")
const ChartLayerScript := preload("res://scripts/MapChartLayer.gd")
const TitleScreensScript := preload("res://scripts/TitleScreens.gd")
const MultiplayerScript := preload("res://scripts/Multiplayer.gd")
const ProvinceDrawerScript := preload("res://scripts/ProvinceDrawer.gd")
const MarketPanelScript := preload("res://scripts/MarketPanel.gd")
const MapModeBarScript := preload("res://scripts/MapModeBar.gd")
const OutlinerScript := preload("res://scripts/Outliner.gd")

var bridge: RefCounted = null
var warned_missing_methods: Dictionary = {}

# Hover tracking on map army/fleet counters
var _hover_map_army_id: int = -1
var _hover_map_fleet_id: int = -1

# Game menu audio widgets
var menu_mute_check: CheckBox
var menu_ui_slider: HSlider
var menu_fx_slider: HSlider
var menu_amb_slider: HSlider
var menu_ui_val_lbl: Label
var menu_fx_val_lbl: Label
var menu_amb_val_lbl: Label

var map3d: Node3D
var map_models: Node3D  # 3D towns, forts, ports, armies and fleets (Phase 17 part 2)
var projector: RefCounted = MapProjectorScript.new()
var view_pitch: float = 90.0  # shown camera tilt (eases towards the zoom's pitch)
var map_material: ShaderMaterial
var icons_layer: Control
var labels_layer: Control
var chart_layer: Control   # Phase 20 part 8: sea creatures, ships, compass rose
var last_town_icons_rev: int = -1
var _last_fps: int = -1
var _last_top_country_str: String = ""
var _last_top_arms_key: String = ""
var _last_ducats_str: String = ""
var _last_stab_str: String = ""
var _last_stab_neg: int = -1
var _last_wars_str: String = ""
var _last_wars_vis: int = -1
var _last_wars_offer: int = -1
var _last_armies_btn_str: String = ""
var _last_fleets_btn_str: String = ""
var _last_date_str: String = ""
var _last_paused_int: int = -1
var _last_speed_int: int = -99
var _last_alerts_sig: String = "__init__"
var _last_armies_sig: int = -999999
var _last_fleets_sig: int = -999999
var _style_img: Image = null
var armies_layer: Control
var fleets_layer: Control
var routes_layer: Control
var faith_layer: Control
var calamity_layer: Control
var tech_layer: Control
var army_ui: Control
var windows_layer: Control   # every window lives here (right of the side column)
var side_bar: PanelContainer
var side_bar_buttons: Dictionary = {}   # screen key -> medallion TextureButton
const SIDEBAR_WIDTH := 70.0
const WINDOWS_TOP_SHIFT := 44.0   # under the top bar and the menu tabs
const MENU_TABS_TOP := 50.0
const MENU_TABS_H := 38.0
var fleet_ui: Control
var budget_ui: Control
var trade_ui: Control
var court_ui: Control
var gov_ui: Control
var religion_ui: Control
var rebels_ui: Control
var tech_ui: Control
var chronicle_ui: Control
var imperial_diet_ui: Control
var formables_ui: Control
var shogunate_ui: Control
var mandate_ui: Control
var sejm_ui: Control
var kurultai_ui: Control
var mandala_ui: Control
var ledger_ui: Control
var timelapse_ui: Control
var diplomacy_ui: Control
var wars_ui: Control

# Top bar widgets
var top_country_btn: Button
var top_arms_rect: TextureRect
var country_label: Label
var treasury_btn: Button
var trade_btn: Button
var court_btn: Button
var stability_btn: Button
var religion_btn: Button
var rebels_btn: Button
var tech_btn: Button
var _last_rebels_btn_str: String = ""
var _last_rel_btn_str: String = ""
var _last_tech_btn_str: String = ""
var inflation_label: Button
var diplomacy_btn: Button
var wars_btn: Button
var armies_btn: Button
var fleets_btn: Button
var alerts_row: Container   # Phase 20 part 5 (AlertsRow.gd)
var recent_events_panel: PanelContainer
var recent_events_toggle_btn: Button
var recent_events_list_box: VBoxContainer
var recent_events_expanded: bool = false
var _last_recent_events_sig: String = "__init__"
var date_label: Label
var selection_label: Label
var fps_label: Label
var top_bar_hbox: HBoxContainer
var top_bar_panel: PanelContainer
var pause_btn: TextureButton
var play_as_btn: Button
var missions_btn: TextureButton
var missions_glow: TextureRect
var missions_badge: PanelContainer
var missions_badge_label: Label
var missions_ui: PanelContainer
var great_powers_ui: PanelContainer
var plots_ui: PanelContainer
var plot_judgement_modal: Control
var console_ui: Control
var custom_nation_ui: Control
var _picker_designs_menu: MenuButton
var age_pill_btn: Button
var _last_age_pill_str: String = ""
var menu_btn: TextureButton
var speed_buttons: Array[Button] = []

# Map mode bar and zoom buttons (MapModeBar.gd, Phase 20.6 part 2)
var map_mode_bar: Control
var current_map_mode: String = "political"
var outliner: Control   # Outliner.gd (Phase 20.6 part 3b)
var map_mode_buttons: Dictionary:
	get:
		return map_mode_bar.map_mode_buttons if map_mode_bar != null else {}

# Province drawer & sea panel (ProvinceDrawer.gd, bottom left) and the
# market window (MarketPanel.gd, bottom right), Phase 20.6 part 2. The
# properties below forward to them, so other screens and the CI screenshot
# script can keep using the old names.
var province_drawer: Control
var market_ui: Control
var province_panel: PanelContainer:
	get:
		return province_drawer.province_panel if province_drawer != null else null
var sea_panel: PanelContainer:
	get:
		return province_drawer.sea_panel if province_drawer != null else null
var current_prov_tab: String:
	get:
		return province_drawer.current_prov_tab if province_drawer != null else "overview"
	set(v):
		if province_drawer != null:
			province_drawer.current_prov_tab = v
var prov_show_build: bool:
	get:
		return province_drawer.prov_show_build if province_drawer != null else false
	set(v):
		if province_drawer != null:
			province_drawer.prov_show_build = v
var prov_show_shipbuild: bool:
	get:
		return province_drawer.prov_show_shipbuild if province_drawer != null else false
	set(v):
		if province_drawer != null:
			province_drawer.prov_show_shipbuild = v
var market_panel: PanelContainer:
	get:
		return market_ui.market_panel if market_ui != null else null

# Game menu widgets (center modal)
var game_menu_panel: PanelContainer
var menu_playing_label: Label
var menu_playing_arms: TextureRect
var menu_status_label: Label
var save_name_input: LineEdit
var autosave_option_btn: OptionButton
var autosave_keys: Array[String] = []
var menu_pause_events_check: CheckBox
var saves_list_box: VBoxContainer

# Nation picker widgets
var nation_picker_panel: PanelContainer
var picker_featured_flow: HFlowContainer
var picker_search_input: LineEdit
var picker_list_box: VBoxContainer
var picker_arms_rect: TextureRect
var picker_name_label: Label
var picker_meta_label: Label
var picker_ruler_label: Label
var picker_treasury_label: Label
var picker_provinces_label: Label
var picker_ai_option: OptionButton
var picker_fog_check: CheckBox   # owner, 5 Dec 2026: fog of war on/off for a new game
var _last_fog_sig: int = 0
var picker_ai_keys: Array[String] = []
var picker_ai_descs: Array[String] = []
var picker_ai_desc_label: Label
var selected_picker_tag: String = "TUR"
var cached_all_countries: Array = []

# Tactical battle modal & view (Phase 9)
var battle_choice_panel: PanelContainer
var battle_choice_title: Label
var battle_choice_sub: Label
var battle_choice_details: Label
var battle_view: Control

# Historical & Chronicle Event pop-up modal (Phase 14)
var event_popup: Control

# Heraldry cache (tag -> Texture2D)
var arms_cache: Dictionary = {}
var arms_icon_cache: Dictionary = {}

# Map dimensions & GPU textures
var map_size := Vector2(8304.0, 5112.0)
var style_tex_width: int = 8192
var id_tex: ImageTexture
var sea_tex: ImageTexture
var style_tex: ImageTexture
var terrain_tex: ImageTexture

# Camera state (in viewport points, matching App/Shared/Map/MapCanvasView.swift)
var zoom: float = 0.0
var offset: Vector2 = Vector2.ZERO
var elapsed_time: float = 0.0

# Pointer / drag state
var is_pointer_down: bool = false
var is_dragging: bool = false
var pointer_down_pos: Vector2 = Vector2.ZERO
var drag_start_offset: Vector2 = Vector2.ZERO

## Phase 20 part 9: show the main menu once the world is ready (the CI
## screenshot script turns this off).
var show_main_menu_at_start: bool = true
var title_screens: Control
var mp_ui: Control   # Multiplayer.gd (Phase 19 part 9)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_scene_ui()
	resized.connect(_on_viewport_resized)
	# The loading screen is drawn first; the world is built a moment later.
	title_screens.call("show_loading")
	call_deferred("_start_world")

func _start_world() -> void:
	for _i in range(2):
		await get_tree().process_frame
	_init_bridge_and_map()
	_reset_to_start_camera()
	if show_main_menu_at_start:
		title_screens.call("show_menu")
	else:
		title_screens.call("hide_screens")

func open_main_menu() -> void:
	title_screens.call("show_menu")

## Phase 19: the main menu's "Play with Friends".
func open_play_with_friends() -> void:
	if mp_ui != null:
		mp_ui.call("open_play_with_friends")

# Safe bridge caller that always checks bridge.has_method() first so an
# out-of-date GDExtension binary logs a clear warning instead of crashing.
func _call_bridge(method_name: String, args: Array = [], fallback: Variant = null) -> Variant:
	if bridge == null:
		return fallback
	if not bridge.has_method(method_name):
		if not warned_missing_methods.has(method_name):
			warned_missing_methods[method_name] = true
			push_warning("GezGodot is missing '%s': run godot/build_mac.sh, then quit (Cmd+Q) and reopen Godot." % method_name)
		return fallback
	return bridge.callv(method_name, args)

func _audio() -> Node:
	return get_node_or_null("/root/AudioManager")

func _tip() -> Node:
	return get_node_or_null("/root/TooltipManager")

func play_sfx(cue: String) -> void:
	var a := _audio()
	if a != null:
		a.call("play_effect", cue)

func play_ui_sfx(cue: String = "ui_wood") -> void:
	var a := _audio()
	if a != null:
		a.call("play_ui", cue)

# A top-bar number and its medallion show the same tooltip.
func _share_tip(ctrl: Control) -> void:
	if ctrl.has_meta("gez_medallion_node"):
		var med: Control = ctrl.get_meta("gez_medallion_node")
		med.set_meta("gez_tip", ctrl.get_meta("gez_tip"))
		med.mouse_filter = Control.MOUSE_FILTER_PASS

func bind_tip(ctrl: Control, title: String, summary: String = "") -> void:
	if ctrl == null:
		return
	if ctrl.mouse_filter == Control.MOUSE_FILTER_IGNORE:
		ctrl.mouse_filter = Control.MOUSE_FILTER_PASS
	TooltipManagerScript.bind_text(ctrl, title, summary)
	_share_tip(ctrl)

func bind_breakdown(ctrl: Control, callback: Callable, fallback_title: String = "") -> void:
	if ctrl == null:
		return
	if ctrl.mouse_filter == Control.MOUSE_FILTER_IGNORE:
		ctrl.mouse_filter = Control.MOUSE_FILTER_PASS
	TooltipManagerScript.bind_breakdown(ctrl, callback, fallback_title)
	_share_tip(ctrl)

func bind_tip_data(ctrl: Control, data: Dictionary) -> void:
	if ctrl == null:
		return
	if ctrl.mouse_filter == Control.MOUSE_FILTER_IGNORE:
		ctrl.mouse_filter = Control.MOUSE_FILTER_PASS
	TooltipManagerScript.bind_data(ctrl, data)
	_share_tip(ctrl)

func _build_scene_ui() -> void:
	# 1. The 3D map (Phase 17): terrain mesh + camera; drawn under every 2D layer.
	map3d = Map3DScript.new()
	add_child(map3d)
	map_material = map3d.terrain_material
	map_models = MapModelsScript.new()
	map_models.set("projector", projector)
	map3d.add_child(map_models)

	# 1b. Town icons layer (towns, capitals, forts, ports — redrawn only on camera or icon change)
	icons_layer = Control.new()
	icons_layer.name = "MapIconsLayer"
	icons_layer.set_script(IconsLayerScript)
	icons_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	icons_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(icons_layer)

	# 2. Country / Sea / Province labels overlay
	# 1c. Painted-chart decorations (Phase 20 part 8), under the labels
	chart_layer = Control.new()
	chart_layer.name = "ChartLayer"
	chart_layer.set_script(ChartLayerScript)
	chart_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	chart_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chart_layer.visible = false
	add_child(chart_layer)

	labels_layer = Control.new()
	labels_layer.name = "LabelsLayer"
	labels_layer.set_script(LabelsLayerScript)
	labels_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	labels_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(labels_layer)

	# 2b. Army & fleet counters / arrows layers (redrawn only when units or camera change)
	armies_layer = Control.new()
	armies_layer.name = "ArmiesLayer"
	armies_layer.set_script(ArmiesLayerScript)
	armies_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	armies_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(armies_layer)

	fleets_layer = Control.new()
	fleets_layer.name = "FleetsLayer"
	fleets_layer.set_script(FleetsLayerScript)
	fleets_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	fleets_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fleets_layer)

	# 2c. Player trade routes overlay (visible & redrawn only while Trade window is open)
	routes_layer = Control.new()
	routes_layer.name = "RoutesLayer"
	routes_layer.set_script(RoutesLayerScript)
	routes_layer.visible = false
	routes_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	routes_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(routes_layer)

	# 2d. Religion & Culture map overlay (visible only in religion/culture map modes)
	faith_layer = Control.new()
	faith_layer.name = "FaithLayer"
	faith_layer.set_script(FaithLayerScript)
	faith_layer.visible = false
	faith_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	faith_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(faith_layer)

	# 2e. Plague & Unrest map overlay (visible only in those two map modes)
	calamity_layer = Control.new()
	calamity_layer.name = "CalamityLayer"
	calamity_layer.set_script(CalamityLayerScript)
	calamity_layer.visible = false
	calamity_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	calamity_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(calamity_layer)

	# 2f. Institutions map overlay (visible only in institutions map mode)
	tech_layer = Control.new()
	tech_layer.name = "TechLayer"
	tech_layer.set_script(TechLayerScript)
	tech_layer.visible = false
	tech_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	tech_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tech_layer)

	# 2g. Windows sit right of the side column and just under the top bar
	# (Phase 20). New screens: add them with add_window(node).
	windows_layer = Control.new()
	windows_layer.name = "Windows"
	windows_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	windows_layer.offset_left = 0.0   # the side column became the menu tabs (5 Dec 2026)
	windows_layer.offset_top = WINDOWS_TOP_SHIFT
	windows_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(windows_layer)

	# 3. Top bar panel & alerts row
	_build_top_bar()
	_build_alerts_bar()
	_build_recent_events_bar()

	# 4-5. Map mode bar (top-right, below top bar) and the bottom-right
	# zoom buttons (+, -, Fit): MapModeBar.gd
	map_mode_bar = Control.new()
	map_mode_bar.name = "MapModeControls"
	map_mode_bar.set_script(MapModeBarScript)
	add_child(map_mode_bar)
	map_mode_bar.call("setup", self)
	# Right-hand outliner (Outliner.gd, Phase 20.6 part 3b)
	outliner = Control.new()
	outliner.name = "OutlinerControls"
	outliner.set_script(OutlinerScript)
	add_child(outliner)
	outliner.call("setup", self)

	# 6. Province panel & Sea panel (bottom-left): ProvinceDrawer.gd
	province_drawer = Control.new()
	province_drawer.name = "ProvinceDrawer"
	province_drawer.set_script(ProvinceDrawerScript)
	windows_layer.add_child(province_drawer)
	province_drawer.call("setup", self)

	# 6b. Army & Fleet panels (Selected inspector & Top-Bar windows)
	army_ui = Control.new()
	army_ui.name = "ArmyUI"
	army_ui.set_script(ArmyPanelScript)
	army_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	army_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	windows_layer.add_child(army_ui)
	army_ui.call("setup", self)

	fleet_ui = Control.new()
	fleet_ui.name = "FleetUI"
	fleet_ui.set_script(FleetPanelScript)
	fleet_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	fleet_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	windows_layer.add_child(fleet_ui)
	fleet_ui.call("setup", self)

	# 6c. Economy windows (Budget & Trade)
	budget_ui = Control.new()
	budget_ui.name = "BudgetUI"
	budget_ui.set_script(BudgetPanelScript)
	budget_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	budget_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	windows_layer.add_child(budget_ui)
	budget_ui.call("setup", self)

	trade_ui = Control.new()
	trade_ui.name = "TradeUI"
	trade_ui.set_script(TradePanelScript)
	trade_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	trade_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	windows_layer.add_child(trade_ui)
	trade_ui.call("setup", self)

	# 6d. Court & Government windows
	court_ui = Control.new()
	court_ui.name = "CourtUI"
	court_ui.set_script(CourtPanelScript)
	court_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	court_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	windows_layer.add_child(court_ui)
	court_ui.call("setup", self)

	gov_ui = Control.new()
	gov_ui.name = "GovernmentUI"
	gov_ui.set_script(GovernmentPanelScript)
	gov_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	gov_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	windows_layer.add_child(gov_ui)
	gov_ui.call("setup", self)

	religion_ui = Control.new()
	religion_ui.name = "ReligionUI"
	religion_ui.set_script(ReligionPanelScript)
	religion_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	religion_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	windows_layer.add_child(religion_ui)
	religion_ui.call("setup", self)

	rebels_ui = Control.new()
	rebels_ui.name = "RebelsUI"
	rebels_ui.set_script(RebelsPanelScript)
	rebels_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	rebels_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	windows_layer.add_child(rebels_ui)
	rebels_ui.call("setup", self)

	tech_ui = Control.new()
	tech_ui.name = "TechnologyUI"
	tech_ui.set_script(TechnologyPanelScript)
	tech_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	tech_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	windows_layer.add_child(tech_ui)
	tech_ui.call("setup", self)

	chronicle_ui = Control.new()
	chronicle_ui.name = "ChronicleUI"
	chronicle_ui.set_script(ChroniclePanelScript)
	chronicle_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	chronicle_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_window(chronicle_ui)
	chronicle_ui.call("setup", self)

	imperial_diet_ui = Control.new()
	imperial_diet_ui.name = "ImperialDietUI"
	imperial_diet_ui.set_script(ImperialDietPanelScript)
	imperial_diet_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	imperial_diet_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_window(imperial_diet_ui)
	imperial_diet_ui.call("setup", self)
	formables_ui = Control.new()
	formables_ui.name = "FormablesUI"
	formables_ui.set_script(FormablesPanelScript)
	formables_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	formables_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_window(formables_ui)
	formables_ui.call("setup", self)
	shogunate_ui = Control.new()
	shogunate_ui.name = "ShogunateUI"
	shogunate_ui.set_script(ShogunatePanelScript)
	shogunate_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	shogunate_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_window(shogunate_ui)
	shogunate_ui.call("setup", self)
	mandate_ui = Control.new()
	mandate_ui.name = "MandateUI"
	mandate_ui.set_script(MandatePanelScript)
	mandate_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	mandate_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_window(mandate_ui)
	mandate_ui.call("setup", self)
	sejm_ui = Control.new()
	sejm_ui.name = "SejmUI"
	sejm_ui.set_script(SejmPanelScript)
	sejm_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	sejm_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_window(sejm_ui)
	sejm_ui.call("setup", self)
	kurultai_ui = Control.new()
	kurultai_ui.name = "KurultaiUI"
	kurultai_ui.set_script(KurultaiPanelScript)
	kurultai_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	kurultai_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_window(kurultai_ui)
	kurultai_ui.call("setup", self)
	mandala_ui = Control.new()
	mandala_ui.name = "MandalaUI"
	mandala_ui.set_script(MandalaPanelScript)
	mandala_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	mandala_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_window(mandala_ui)
	mandala_ui.call("setup", self)

	ledger_ui = Control.new()
	ledger_ui.name = "LedgerUI"
	ledger_ui.set_script(LedgerPanelScript)
	ledger_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ledger_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_window(ledger_ui)
	ledger_ui.call("setup", self)

	timelapse_ui = Control.new()
	timelapse_ui.name = "TimelapseUI"
	timelapse_ui.set_script(TimelapsePanelScript)
	timelapse_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	timelapse_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_window(timelapse_ui)
	timelapse_ui.call("setup", self)

	missions_ui = PanelContainer.new()
	missions_ui.name = "MissionsUI"
	missions_ui.set_script(MissionsPanelScript)
	add_window(missions_ui)
	missions_ui.call("setup", self)

	great_powers_ui = PanelContainer.new()
	great_powers_ui.name = "GreatPowersAgesUI"
	great_powers_ui.set_script(GreatPowersAgesPanelScript)
	add_window(great_powers_ui)
	great_powers_ui.call("setup", self)

	plots_ui = PanelContainer.new()
	plots_ui.name = "PlotsUI"
	plots_ui.set_script(PlotsPanelScript)
	add_window(plots_ui)
	plots_ui.call("setup", self)

	# 6e. Diplomacy & Wars/Peace windows
	diplomacy_ui = PanelContainer.new()
	diplomacy_ui.name = "DiplomacyUI"
	diplomacy_ui.set_script(DiplomacyPanelScript)
	windows_layer.add_child(diplomacy_ui)
	diplomacy_ui.call("setup", self)

	wars_ui = Control.new()
	wars_ui.name = "WarsUI"
	wars_ui.set_script(WarsPanelScript)
	windows_layer.add_child(wars_ui)
	wars_ui.call("setup", self)

	# 6f. Phase 26: Command console overlay (Option A — top-left drawer on ~ key)
	console_ui = Control.new()
	console_ui.name = "ConsoleUI"
	console_ui.set_script(ConsolePanelScript)
	windows_layer.add_child(console_ui)
	console_ui.call("setup", self)

	custom_nation_ui = Control.new()
	custom_nation_ui.name = "CustomNationUI"
	custom_nation_ui.set_script(CustomNationPanelScript)
	windows_layer.add_child(custom_nation_ui)
	custom_nation_ui.call("setup", self)

	# 7. Market panel (bottom-right, left of zoom buttons): MarketPanel.gd
	market_ui = Control.new()
	market_ui.name = "MarketUI"
	market_ui.set_script(MarketPanelScript)
	windows_layer.add_child(market_ui)
	market_ui.call("setup", self)

	# 8. Nation picker panel (top-left, below top bar so map stays clickable)
	_build_nation_picker_panel()

	# 9. Game menu panel (center)
	_build_game_menu_panel()

	# 10. Battle choice modal & 2D tactical battle view (Phase 9)
	_build_battle_choice_modal()
	battle_view = Control.new()
	battle_view.set_script(BattleViewScript)
	add_child(battle_view)
	battle_view.call("setup", self, bridge)

	# 11. Historical & Chronicle Event pop-up modal (Phase 14)
	event_popup = Control.new()
	event_popup.name = "EventPopupUI"
	event_popup.set_script(EventPopupScript)
	add_child(event_popup)
	event_popup.call("setup", self)

	plot_judgement_modal = Control.new()
	plot_judgement_modal.name = "PlotJudgementModalUI"
	plot_judgement_modal.set_script(PlotJudgementModalScript)
	add_child(plot_judgement_modal)
	plot_judgement_modal.call("setup", self)

	# 12. Loading screen and main menu (Phase 20 part 9), over everything
	title_screens = TitleScreensScript.new()
	add_child(title_screens)
	title_screens.call("setup", self)

	# 13. Multiplayer (Phase 19 part 9): Play with Friends, the lobby on the
	# map and the Players window. On top, so its windows show over the menu.
	mp_ui = MultiplayerScript.new()
	add_child(mp_ui)
	mp_ui.call("setup", self)

# Every window uses the shared Phase 20 window style (gold frame, leather
# band, parchment page). `bg` is kept so older callers still work.
func _make_panel_style(_bg := Color(0.14, 0.11, 0.08, 0.96)) -> StyleBox:
	return GezTheme.window_style()

func _build_top_bar() -> void:
	# Phase 20: tooled leather bar between gold mouldings; each figure is a
	# gold medallion plus its number (names and breakdowns on hover).
	var top_bar := PanelContainer.new()
	top_bar.name = "TopBar"
	top_bar.theme_type_variation = "TopBar"
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.custom_minimum_size = Vector2(0.0, 56.0)
	add_child(top_bar)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 4)
	top_bar.add_child(hbox)
	top_bar_hbox = hbox
	top_bar_panel = top_bar
	top_bar.resized.connect(_fit_top_bar)
	get_viewport().size_changed.connect(_fit_top_bar)

	top_arms_rect = TextureRect.new()
	top_arms_rect.custom_minimum_size = Vector2(34.0, 40.0)
	top_arms_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	top_arms_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bind_tip(top_arms_rect, "National Coat of Arms", "Your realm banner on 30 May 1453 and beyond.")
	hbox.add_child(top_arms_rect)

	top_country_btn = Button.new()
	top_country_btn.text = "Ottoman Empire"
	top_country_btn.theme_type_variation = "BarButton"
	bind_tip(top_country_btn, "Active Realm", "Click to open the Nation Picker or start a new campaign.")
	top_country_btn.pressed.connect(_toggle_nation_picker)
	top_country_btn.clip_text = true
	top_country_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	top_country_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top_country_btn.custom_minimum_size = Vector2(190.0, 34.0)
	hbox.add_child(top_country_btn)

	treasury_btn = _add_bar_indicator(hbox, "treasury", 130.0, _toggle_budget_window)
	bind_breakdown(treasury_btn, func() -> Variant: return _call_bridge("getMonthlyIncomeBreakdown", [], {}), "Treasury & Monthly Net")

	inflation_label = _add_bar_indicator(hbox, "inflation", 54.0, _toggle_budget_window)
	bind_tip(inflation_label, "Currency Inflation", "Each 1% of inflation increases building, unit, technology and stability costs. Reduce it over time or through laws.")
	inflation_label.get_parent().visible = false

	stability_btn = _add_bar_indicator(hbox, "stability", 48.0, _toggle_government_window)
	bind_breakdown(stability_btn, func() -> Variant: return _call_bridge("getStabilityBreakdown", [], {}), "Realm Stability & Government")

	religion_btn = _add_bar_indicator(hbox, "faith", 70.0, _toggle_religion_window)
	# the whole faith name ("Theravada", "Confucian"), never cut to "Therav"
	religion_btn.clip_text = false
	# a button that may trim to "…" leaves its text out of its minimum width
	religion_btn.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	bind_tip(religion_btn, "State Religion & Missionaries", "Your state faith and missionaries in use / available. Click for Religion & Cultures.")

	armies_btn = _add_bar_indicator(hbox, "manpower", 62.0, _toggle_armies_window)
	bind_breakdown(armies_btn, func() -> Variant: return _call_bridge("getManpowerBreakdown", [], {}), "Armies & Manpower (Fit Men)")

	fleets_btn = _add_bar_indicator(hbox, "sailors", 66.0, _toggle_fleets_window)
	bind_breakdown(fleets_btn, func() -> Variant: return _call_bridge("getSailorsBreakdown", [], {}), "Fleets & Maximum Sailors")

	selection_label = Label.new()
	selection_label.text = "Click a province to inspect"
	selection_label.theme_type_variation = "BarLabel"
	selection_label.add_theme_font_size_override("font_size", 15)
	selection_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	selection_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# May shrink (with "…") so the date, pause and speed buttons always fit.
	selection_label.clip_text = true
	selection_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bind_tip(selection_label, "Selected Map Tile", "Click any province or sea zone on the map to inspect its owner, population, terrain and garrison.")
	hbox.add_child(selection_label)

	play_as_btn = Button.new()
	play_as_btn.visible = false
	bind_tip(play_as_btn, "Play As Selected Nation", "Take immediate control of the country owning the currently selected province.")
	play_as_btn.pressed.connect(_on_play_as_pressed)
	hbox.add_child(play_as_btn)

	# Phase 25: compact Age pill left of the Missions medallion (opens Ages tab)
	age_pill_btn = Button.new()
	age_pill_btn.name = "AgePillButton"
	age_pill_btn.text = "AGE OF DISCOVERY"
	age_pill_btn.theme_type_variation = "BarButton"
	age_pill_btn.custom_minimum_size = Vector2(148.0, 30.0)
	age_pill_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bind_tip(age_pill_btn, "Current Historical Age", "Open Great Powers & Ages to view active Age rules, goals, splendor, and bonuses.")
	age_pill_btn.pressed.connect(_toggle_ages_window)
	hbox.add_child(age_pill_btn)

	# Phase 21: Missions medallion left of the Game Menu button (glows + red count badge when ready)
	var missions_wrap := Control.new()
	missions_wrap.name = "MissionsMedallionWrap"
	missions_wrap.custom_minimum_size = Vector2(38.0, 38.0)
	missions_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hbox.add_child(missions_wrap)

	missions_glow = TextureRect.new()
	missions_glow.texture = GezStyle.tex("res://assets/ui/alert_glow.png")
	missions_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	missions_glow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	missions_glow.position = Vector2(-9.0, -9.0)
	missions_glow.size = Vector2(56.0, 56.0)
	missions_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	missions_glow.visible = false
	missions_wrap.add_child(missions_glow)

	missions_btn = GezStyle.medallion_button("missions", 36.0)
	missions_btn.position = Vector2(1.0, 1.0)
	bind_tip(missions_btn, "Missions", "Open your country's branching mission tree.")
	missions_btn.pressed.connect(_toggle_missions_window)
	missions_wrap.add_child(missions_btn)

	missions_badge = PanelContainer.new()
	missions_badge.position = Vector2(22.0, -2.0)
	missions_badge.custom_minimum_size = Vector2(16.0, 16.0)
	missions_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge_sb := StyleBoxFlat.new()
	badge_sb.bg_color = Color("#A81D18")
	badge_sb.border_color = Color("#D6A654")
	badge_sb.set_border_width_all(1)
	badge_sb.set_corner_radius_all(8)
	badge_sb.set_content_margin_all(0)
	missions_badge.add_theme_stylebox_override("panel", badge_sb)
	missions_badge.visible = false
	missions_wrap.add_child(missions_badge)

	missions_badge_label = Label.new()
	missions_badge_label.text = "1"
	missions_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	missions_badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	missions_badge_label.add_theme_font_size_override("font_size", 10)
	missions_badge_label.add_theme_color_override("font_color", Color("#FAF0D7"))
	missions_badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	missions_badge.add_child(missions_badge_label)

	menu_btn = GezStyle.medallion_button("menu", 36.0)
	bind_tip(menu_btn, "Game Menu (Esc)", "Save/load campaigns, configure autosaves, toggle event pausing, adjust sound effects and quit.")
	menu_btn.pressed.connect(_toggle_game_menu)
	hbox.add_child(menu_btn)

	date_label = Label.new()
	date_label.text = "30 May 1453"
	date_label.theme_type_variation = "BarTitle"
	date_label.custom_minimum_size = Vector2(150.0, 0.0)
	date_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bind_tip(date_label, "Campaign Date", "Current calendar date (campaign begins 30 May 1453). Economy, manpower, unrest and sieges tick daily and settle each 1st of the month.")
	hbox.add_child(date_label)

	pause_btn = GezStyle.medallion_button("pause", 38.0)
	bind_tip(pause_btn, "Pause / Resume (Space)", "Red: the game is paused. Pause keeps the simulation and ambient map sound effects silent while still letting you issue orders.")
	pause_btn.pressed.connect(_on_pause_pressed)
	hbox.add_child(pause_btn)

	var speed_box := HBoxContainer.new()
	speed_box.add_theme_constant_override("separation", 0)
	hbox.add_child(speed_box)

	speed_buttons.clear()
	for s in range(1, 6):
		var b := Button.new()
		b.text = "›"
		b.theme_type_variation = "BarButton"
		b.add_theme_font_size_override("font_size", 26)
		b.custom_minimum_size = Vector2(13.0, 34.0)
		bind_tip(b, "Game Speed %d (Key %d)" % [s, s], "Advance time at speed %d. Higher speeds step more days per real second." % s)
		var spd := s
		b.pressed.connect(func() -> void: _on_speed_selected(spd))
		speed_box.add_child(b)
		speed_buttons.append(b)

	# Frame counter sits at the bottom centre of the map, not in the full top bar.
	fps_label = _make_label("60 FPS", Color(0.72, 0.82, 0.72), 12)
	fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fps_label)
	fps_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 6)

	_build_side_bar()
	_build_menu_tabs()

## One top-bar figure: a medallion and its number. Clicking either opens the
## matching screen. Returns the number (a flat bar button).
func _add_bar_indicator(parent: Control, key: String, min_w: float, on_press: Callable) -> Button:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	parent.add_child(box)
	var med := GezStyle.medallion_button(key, 36.0)
	med.pressed.connect(on_press)
	box.add_child(med)
	var b := Button.new()
	b.theme_type_variation = "BarButton"
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(min_w, 34.0)
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.pressed.connect(on_press)
	box.add_child(b)
	# the medallion shows the same tooltip as the number
	b.set_meta("gez_medallion_node", med)
	return b

# The side column of screens (Phase 20, owner's choice): big gold medallions
# down the left edge. Gemini's Phase 18 screens: add_side_button(...).
const SIDE_SCREENS := [
	["budget", "Budget & Treasury", "Income, expenses, loans and the monthly balance."],
	["trade", "Trade & Markets", "Manage trade routes, merchant capacity, tolls and embargoes across regional markets."],
	["court", "Royal Court & Family", "Inspect the ruler, heir, dynasty, royal council seats, vassals and court chronicle."],
	["government", "Government & Estates", "Laws, reforms, estates and realm stability."],
	["religion", "Religion & Cultures", "Direct missionaries, guard holy sites, watch historical movements and manage accepted cultures."],
	["rebels", "Unrest & Rebel Factions", "Inspect province unrest causes, active rebel factions, uprising progress and countermeasures."],
	["technology", "Technology & Institutions", "Research administrative, diplomatic and military technology; embrace institutions."],
	["diplomacy", "Diplomacy", "Relations, alliances, marriages, rivals and declarations of war."],
	["wars", "Wars & Peace", "Inspect ongoing wars, war score breakdowns, allies and peace offers."],
	["armies", "Armies", "All your armies, regiments, generals and recruitment."],
	["fleets", "Fleets", "All your fleets, ships, admirals and shipbuilding."],
]

func _build_side_bar() -> void:
	side_bar = PanelContainer.new()
	side_bar.name = "SideBar"
	side_bar.theme_type_variation = "SideBar"
	side_bar.anchor_top = 0.0
	side_bar.anchor_bottom = 1.0
	side_bar.offset_left = 0.0
	side_bar.offset_top = 50.0
	side_bar.offset_right = SIDEBAR_WIDTH
	side_bar.offset_bottom = 0.0
	add_child(side_bar)
	move_child(side_bar, top_bar_panel.get_index())   # under the top bar's gold moulding
	# Owner's pick B (5 Dec 2026): the screens are reached from five named
	# tabs under the top bar (_build_menu_tabs). The column stays, hidden, as
	# the record of each screen's badge, glow and visibility.
	side_bar.visible = false
	var col := VBoxContainer.new()
	col.name = "SideButtons"
	col.add_theme_constant_override("separation", 4)
	side_bar.add_child(col)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0.0, 6.0)
	col.add_child(gap)
	var toggles := {
		"budget": _toggle_budget_window, "trade": _toggle_trade_window, "court": _toggle_court_window,
		"government": _toggle_government_window, "religion": _toggle_religion_window,
		"rebels": _toggle_rebels_window, "technology": _toggle_tech_window,
		"diplomacy": _toggle_diplomacy_window, "wars": _toggle_wars_window,
		"armies": _toggle_armies_window, "fleets": _toggle_fleets_window,
	}
	for spec in SIDE_SCREENS:
		add_side_button(spec[0], spec[1], spec[2], toggles[spec[0]])
	# Phase 18 screens
	add_side_button("chronicle", "Chronicle", "The history of your realm, chapter by chapter, reign by reign.", _toggle_chronicle_window)
	add_side_button("ledger", "Ledger & Graphs", "Compare countries over time: population, income, armies, navies, technology, faiths and cultures.", _toggle_ledger_window)
	add_side_button("timelapse", "Map Timelapse", "Replay how borders and religions changed year by year since 1453.", _toggle_timelapse_window)
	# Phase 20.8 HRE and Formables screens
	add_side_button("capital", "Imperial Diet", "The Holy Roman Emperor, Imperial Authority, the seven Prince-Electors, and the Reichstag reforms.", _toggle_imperial_diet_window)
	add_side_button("crowns", "Crowns to Claim", "Formable nations your realm can proclaim.", _toggle_formables_window)
	add_side_button("shogunate", "The Bakufu", "The Shogun, Bakufu Authority, Kanrei rotation, Kamakura Kubō, and Shugo loyalty.", _toggle_shogunate_window)
	set_side_visible("shogunate", false)
	add_side_button("mandate", "The Tributary Court", "The Son of Heaven, Mandate of Heaven, tributaries, tusi, and the northern frontier.", _toggle_mandate_window)
	set_side_visible("mandate", false)
	add_side_button("sejm", "The Sejm", "The King, Golden Liberty, Crown Cohesion, crown lands, and the next Royal Election.", _toggle_sejm_window)
	set_side_visible("sejm", false)
	add_side_button("kurultai", "The Kurultai", "The Great Khagan, Khaganate Authority, Chinggisid bloodlines, horde legitimacy, and Great Kurultai forecast.", _toggle_kurultai_window)
	set_side_visible("kurultai", false)
	add_side_button("globe", "Players", "Who is playing, who is connected, what everyone is waiting for, and chat.", func() -> void:
		if mp_ui != null:
			mp_ui.call("toggle_players_window"))
	set_side_visible("globe", false)
	add_side_button("mandala", "The Mandala", "Mandala Splendour, rival centres, outer tribute rings, and Bunga Mas.", _toggle_mandala_window)
	set_side_visible("mandala", false)
	# old names, still used by the refresh code
	trade_btn = null
	court_btn = null
	diplomacy_btn = null
	tech_btn = null
	rebels_btn = null
	wars_btn = null

## Add a screen to the side column: `key` picks the medallion picture
## (see GezStyle / tools/uiart MEDALLIONS, e.g. "chronicle", "ledger",
## "timelapse"); on_press opens or closes the screen.
func add_side_button(key: String, title: String, summary: String, on_press: Callable) -> TextureButton:
	var col: Control = side_bar.get_node("SideButtons")
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(52.0, 52.0)
	col.add_child(holder)
	var glow := TextureRect.new()
	glow.name = "Glow"
	glow.texture = GezStyle.tex("res://assets/ui/glow.png")
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.position = Vector2(-11.0, -11.0)
	glow.size = Vector2(74.0, 74.0)
	glow.modulate = Color(1.0, 0.85, 0.35, 0.92)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.visible = false
	holder.add_child(glow)
	var b := GezStyle.medallion_button(key, 50.0)
	b.position = Vector2(1.0, 1.0)
	holder.add_child(b)
	bind_tip(b, title, summary)
	side_info[key] = [title, summary, on_press]
	b.pressed.connect(func() -> void:
		on_press.call()
		call_deferred("_sync_side_bar")
	)
	var badge := Label.new()
	badge.name = "Badge"
	badge.visible = false
	badge.add_theme_font_size_override("font_size", 12)
	badge.add_theme_color_override("font_color", Color(1, 0.95, 0.85))
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(0.62, 0.10, 0.07)
	bs.border_color = Color(0.95, 0.80, 0.45)
	bs.set_border_width_all(1)
	bs.set_corner_radius_all(9)
	bs.content_margin_left = 5.0
	bs.content_margin_right = 5.0
	badge.add_theme_stylebox_override("normal", bs)
	badge.position = Vector2(34.0, -2.0)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(badge)
	side_bar_buttons[key] = b
	return b

## Small red count on a side-column medallion ("" hides it).
func set_side_badge(key: String, text: String) -> void:
	var b: TextureButton = side_bar_buttons.get(key, null)
	if b == null:
		return
	var badge: Label = b.get_parent().get_node("Badge")
	badge.text = text
	badge.visible = not text.is_empty()

## Gold halo behind a side-column medallion (e.g. when a crown can be proclaimed).
func set_side_glow(key: String, on: bool) -> void:
	var b: TextureButton = side_bar_buttons.get(key, null)
	if b == null:
		return
	var glow := b.get_parent().get_node_or_null("Glow")
	if glow is Control:
		(glow as Control).visible = on

## Show or hide a side-column medallion (used for ruling-system screens).
func set_side_visible(key: String, vis: bool) -> void:
	var b: TextureButton = side_bar_buttons.get(key, null)
	if b == null:
		return
	var holder := b.get_parent()
	if holder is Control:
		(holder as Control).visible = vis

var _last_side_sig: String = ""

# ---------- menu tabs (owner's pick B, 5 Dec 2026) ----------
# Five named tabs under the top bar; each drops down its screens, named and
# described, so nothing hides behind an unlabelled medallion.
const MENU_GROUPS := [
	["Realm", "government", ["government", "court", "plots", "religion", "rebels", "technology", "missions", "crowns",
		"capital", "shogunate", "mandate", "sejm", "kurultai", "mandala"]],
	["Economy", "budget", ["budget", "trade"]],
	["Military", "armies", ["armies", "fleets", "wars"]],
	["Diplomacy", "diplomacy", ["diplomacy", "great_powers", "globe"]],
	["Records", "chronicle", ["chronicle", "ledger", "great_powers", "timelapse"]],
]
var side_info: Dictionary = {}       # key -> [title, summary, on_press]
var menu_tabs: PanelContainer
var menu_tab_buttons: Array = []     # one Button per group
var menu_drop: PanelContainer
var menu_catcher: Control
var _menu_open := -1
var _last_menu_sig := ""

func _build_menu_tabs() -> void:
	side_info["missions"] = ["Missions", "Your country's branching mission tree.", _toggle_missions_window]
	side_info["great_powers"] = ["Great Powers & Ages", "Top 8 realms, war intervention, and historical Age goals & bonuses.", _toggle_great_powers_window]
	side_info["plots"] = ["Plots & Intrigue", "Start plots, recruit helpers, track Spymaster warnings and secrets.", _toggle_plots_window]
	menu_tabs = PanelContainer.new()
	menu_tabs.name = "MenuTabs"
	var sb := GezTheme.dark_box(GezTheme.PANEL_2, GezTheme.EDGE_DIM, 0, 8.0, 3.0, 4)
	sb.border_width_bottom = 1
	sb.set_corner_radius_all(0)
	menu_tabs.add_theme_stylebox_override("panel", sb)
	menu_tabs.set_anchors_preset(Control.PRESET_TOP_WIDE)
	menu_tabs.offset_top = MENU_TABS_TOP
	menu_tabs.offset_bottom = MENU_TABS_TOP + MENU_TABS_H
	add_child(menu_tabs)
	move_child(menu_tabs, top_bar_panel.get_index())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	menu_tabs.add_child(row)
	for i in MENU_GROUPS.size():
		var g: Array = MENU_GROUPS[i]
		var b := Button.new()
		b.theme_type_variation = "Tab"
		b.toggle_mode = true
		b.text = "%s  ▾" % g[0]
		b.icon = GezStyle.medallion(str(g[1]))
		b.expand_icon = false
		b.add_theme_constant_override("icon_max_width", 22)
		b.add_theme_font_override("font", GezTheme.caps_font())
		b.add_theme_font_size_override("font_size", GezStyle.fs(16))
		b.custom_minimum_size = Vector2(0, MENU_TABS_H - 6.0)
		var idx := i
		b.pressed.connect(func() -> void: _toggle_menu(idx))
		row.add_child(b)
		menu_tab_buttons.append(b)
	# a click anywhere else closes an open menu
	menu_catcher = Control.new()
	menu_catcher.name = "MenuCatcher"
	menu_catcher.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	menu_catcher.visible = false
	menu_catcher.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			_close_menu())
	add_child(menu_catcher)
	menu_drop = PanelContainer.new()
	menu_drop.name = "MenuDrop"
	menu_drop.visible = false
	add_child(menu_drop)

func _toggle_menu(i: int) -> void:
	if _menu_open == i:
		_close_menu()
		return
	_menu_open = i
	for k in menu_tab_buttons.size():
		(menu_tab_buttons[k] as Button).set_pressed_no_signal(k == i)
	for c in menu_drop.get_children():
		menu_drop.remove_child(c)
		c.queue_free()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	menu_drop.add_child(col)
	for key in MENU_GROUPS[i][2]:
		if not _menu_item_shown(key):
			continue
		var info: Array = side_info[key]
		var item := Button.new()
		item.theme_type_variation = "BarButton"
		item.custom_minimum_size = Vector2(340, 50)
		item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		h.set_anchors_preset(Control.PRESET_FULL_RECT)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.add_child(h)
		var m_tex: Texture2D = GezStyle.medallion(key)
		if m_tex == null:
			m_tex = GezStyle.medallion("court")
		var ic := GezStyle.icon_rect(m_tex, 36.0)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(ic)
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 0)
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(tv)
		var t := Label.new()
		t.text = str(info[0])
		t.add_theme_font_override("font", GezTheme.bold_font())
		t.add_theme_font_size_override("font_size", GezStyle.fs(17))
		tv.add_child(t)
		var sm := Label.new()
		sm.text = str(info[1])
		sm.add_theme_font_size_override("font_size", GezStyle.fs(14))
		sm.add_theme_color_override("font_color", GezTheme.INK_SOFT)
		sm.clip_text = true
		sm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		sm.custom_minimum_size = Vector2(270, 0)
		tv.add_child(sm)
		var note := _menu_item_note(key)
		if not note.is_empty():
			var nl := Label.new()
			nl.text = note
			nl.add_theme_color_override("font_color", GezTheme.GOOD)
			h.add_child(nl)
		var on_press: Callable = info[2]
		item.pressed.connect(func() -> void:
			_close_menu()
			on_press.call()
			call_deferred("_sync_side_bar"))
		col.add_child(item)
	menu_catcher.visible = true
	menu_drop.visible = true
	menu_drop.reset_size()
	var tab: Button = menu_tab_buttons[i]
	menu_drop.position = Vector2(tab.get_global_rect().position.x, MENU_TABS_TOP + MENU_TABS_H + 2.0)
	move_child(menu_catcher, get_child_count() - 1)
	move_child(menu_drop, get_child_count() - 1)

func _close_menu() -> void:
	_menu_open = -1
	if menu_drop != null:
		menu_drop.visible = false
	if menu_catcher != null:
		menu_catcher.visible = false
	for b in menu_tab_buttons:
		(b as Button).set_pressed_no_signal(false)

## Screens whose side medallion is hidden (another realm's ruling system,
## Players outside multiplayer) are left out of the menus too.
func _menu_item_shown(key: String) -> bool:
	if not side_info.has(key):
		return false
	if key == "missions":
		return true
	var b: TextureButton = side_bar_buttons.get(key, null)
	return b != null and (b.get_parent() as Control).visible

## The badge or glow a side medallion would show ("" when none).
func _menu_item_note(key: String) -> String:
	var b: TextureButton = side_bar_buttons.get(key, null)
	if b == null:
		return ""
	var badge: Label = b.get_parent().get_node_or_null("Badge")
	if badge != null and badge.visible:
		return "● " + badge.text
	var glow := b.get_parent().get_node_or_null("Glow")
	if glow is Control and (glow as Control).visible:
		return "● ready"
	return ""

## A dot on a tab when one of its screens has news.
func _sync_menu_tabs() -> void:
	if menu_tab_buttons.is_empty():
		return
	var marks: Array = []
	for g in MENU_GROUPS:
		var any := false
		for key in g[2]:
			if _menu_item_shown(key) and not _menu_item_note(key).is_empty():
				any = true
		marks.append(any)
	var sig := str(marks)
	if sig == _last_menu_sig:
		return
	_last_menu_sig = sig
	for i in MENU_GROUPS.size():
		(menu_tab_buttons[i] as Button).text = "%s  ▾%s" % [MENU_GROUPS[i][0], "  ●" if marks[i] else ""]

## Red enamel on the medallion of every open screen.
func _sync_side_bar() -> void:
	var open := {
		"budget": _window_open(budget_ui, "budget_panel"), "trade": _window_open(trade_ui, "trade_panel"),
		"court": _window_open(court_ui, "court_panel"), "government": _window_open(gov_ui, "gov_panel"),
		"religion": _window_open(religion_ui, "rel_panel"), "rebels": _window_open(rebels_ui, "rebels_panel"),
		"technology": _window_open(tech_ui, "tech_panel"), "diplomacy": diplomacy_ui != null and diplomacy_ui.visible,
		"wars": _window_open(wars_ui, "wars_panel"), "armies": _window_open(army_ui, "armies_window_panel"),
		"fleets": _window_open(fleet_ui, "fleets_window_panel"),
		"capital": _window_open(imperial_diet_ui, "diet_panel"),
		"crowns": _window_open(formables_ui, "formables_panel"),
		"shogunate": _window_open(shogunate_ui, "bakufu_panel"),
		"mandate": _window_open(mandate_ui, "mandate_panel"),
		"sejm": _window_open(sejm_ui, "sejm_panel"),
		"kurultai": _window_open(kurultai_ui, "kurultai_panel"),
		"mandala": _window_open(mandala_ui, "mandala_panel"),
		"globe": mp_ui != null and bool(mp_ui.players_window.visible),
	}
	_sync_menu_tabs()
	var sig := str(open)
	if sig == _last_side_sig:
		return
	_last_side_sig = sig
	for k in open.keys():
		GezStyle.set_medallion_on(side_bar_buttons.get(k, null), bool(open[k]))

func _window_open(host: Node, panel_prop: String) -> bool:
	if host == null:
		return false
	var p: Variant = host.get(panel_prop)
	return p is Control and (p as Control).visible

func _build_nation_picker_panel() -> void:
	nation_picker_panel = PanelContainer.new()
	nation_picker_panel.name = "NationPickerPanel"
	nation_picker_panel.visible = false
	nation_picker_panel.custom_minimum_size = Vector2(470.0, 0.0)
	nation_picker_panel.add_theme_stylebox_override("panel", _make_panel_style())
	windows_layer.add_child(nation_picker_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	nation_picker_panel.add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)
	var title := _make_label("Choose Nation (1453)", Color(0.97, 0.90, 0.68), 18)
	GezStyle.as_title(title)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_btn := GezStyle.medallion_button("close", 30.0)
	close_btn.pressed.connect(func() -> void: nation_picker_panel.visible = false)
	header.add_child(close_btn)

	vbox.add_child(_make_label("Click any country on the map, or pick a featured 1453 power below:", Color(0.82, 0.78, 0.68), 12))

	picker_featured_flow = HFlowContainer.new()
	picker_featured_flow.add_theme_constant_override("h_separation", 5)
	picker_featured_flow.add_theme_constant_override("v_separation", 5)
	vbox.add_child(picker_featured_flow)

	picker_search_input = LineEdit.new()
	picker_search_input.placeholder_text = "Search all countries by name or tag..."
	picker_search_input.text_changed.connect(func(_new_text: String) -> void: _refresh_picker_country_list())
	vbox.add_child(picker_search_input)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(440.0, 170.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	picker_list_box = VBoxContainer.new()
	picker_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker_list_box.add_theme_constant_override("separation", 3)
	scroll.add_child(picker_list_box)

	vbox.add_child(HSeparator.new())

	# Selected country details: name, coat of arms, ruler, treasury, provinces
	var card := HBoxContainer.new()
	card.add_theme_constant_override("separation", 12)
	vbox.add_child(card)

	picker_arms_rect = TextureRect.new()
	picker_arms_rect.custom_minimum_size = Vector2(54.0, 46.0)
	picker_arms_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picker_arms_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bind_tip(picker_arms_rect, "Selected Nation Arms", "Coat of arms of the realm currently previewed below.")
	card.add_child(picker_arms_rect)

	var info_box := VBoxContainer.new()
	info_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_box.add_theme_constant_override("separation", 2)
	card.add_child(info_box)

	picker_name_label = _make_label("Ottoman Empire (TUR)", Color(0.98, 0.90, 0.65), 16)
	bind_tip(picker_name_label, "Country & Tag", "Official realm title and three-letter scenario tag.")
	info_box.add_child(picker_name_label)
	picker_meta_label = _make_label("Monarchy · Sunni", Color(0.80, 0.75, 0.65), 12)
	bind_tip(picker_meta_label, "Government & State Religion", "Starting government form and primary state faith on 30 May 1453.")
	info_box.add_child(picker_meta_label)
	picker_ruler_label = _make_label("Ruler: Mehmed II", Color(0.92, 0.89, 0.82), 13)
	bind_tip(picker_ruler_label, "Starting Ruler", "Monarch, Doge, Sultan or council leading this country at scenario start.")
	info_box.add_child(picker_ruler_label)

	var stats_row := HBoxContainer.new()
	stats_row.add_theme_constant_override("separation", 16)
	info_box.add_child(stats_row)
	picker_treasury_label = _make_label("Treasury: 0 ducats", Color(0.96, 0.82, 0.34), 13)
	bind_tip(picker_treasury_label, "Starting Treasury", "Initial ducat reserve available for armies, ships, buildings and trade.")
	stats_row.add_child(picker_treasury_label)
	picker_provinces_label = _make_label("Provinces: 0", Color(0.88, 0.85, 0.78), 13)
	bind_tip(picker_provinces_label, "Starting Realm Size", "Number of owned provinces and combined province development.")
	stats_row.add_child(picker_provinces_label)

	var ai_row := HBoxContainer.new()
	ai_row.add_theme_constant_override("separation", 8)
	vbox.add_child(ai_row)
	var ai_lbl := _make_label("AI behaviour:", Color(0.90, 0.86, 0.76), 13)
	ai_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bind_tip(ai_lbl, "Campaign AI Behaviour", "Choose Historical (1453-1553 historical objectives) or Free AI (opportunistic sandbox goals).")
	ai_row.add_child(ai_lbl)
	picker_ai_option = OptionButton.new()
	picker_ai_option.custom_minimum_size = Vector2(150.0, 0.0)
	bind_tip(picker_ai_option, "AI Mode Selector", "Applied when starting a new 1453 campaign.")
	picker_ai_option.item_selected.connect(_on_picker_ai_selected)
	ai_row.add_child(picker_ai_option)

	picker_ai_desc_label = _make_label("", Color(0.74, 0.71, 0.64), 11)
	picker_ai_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(picker_ai_desc_label)

	picker_fog_check = CheckBox.new()
	picker_fog_check.text = "Fog of war"
	picker_fog_check.button_pressed = true
	bind_tip(picker_fog_check, "Fog of War", "On: you see only your own land and the provinces next to it, what your allies and subjects see, and the land around your armies and fleets. Armies elsewhere are hidden. The computer players are not affected.")
	vbox.add_child(picker_fog_check)

	var actions_row := HBoxContainer.new()
	actions_row.add_theme_constant_override("separation", 10)
	vbox.add_child(actions_row)

	var switch_btn := Button.new()
	switch_btn.text = "Switch Nation Now"
	switch_btn.tooltip_text = "Switch player country in the current campaign"
	switch_btn.pressed.connect(_on_picker_switch_pressed)
	actions_row.add_child(switch_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions_row.add_child(spacer)

	var start_btn := Button.new()
	start_btn.text = "Start"
	start_btn.custom_minimum_size = Vector2(120.0, 34.0)
	start_btn.tooltip_text = "Start a new 1453 game as the selected country"
	start_btn.pressed.connect(_on_picker_start_pressed)
	actions_row.add_child(start_btn)

	# Dock top-left below the top bar so the map stays exposed for clicking countries.
	nation_picker_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, 12)
	nation_picker_panel.offset_top = 60.0

func _build_game_menu_panel() -> void:
	game_menu_panel = PanelContainer.new()
	game_menu_panel.name = "GameMenuPanel"
	game_menu_panel.visible = false
	game_menu_panel.custom_minimum_size = Vector2(460.0, 0.0)
	game_menu_panel.add_theme_stylebox_override("panel", _make_panel_style())
	add_child(game_menu_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	game_menu_panel.add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)
	var title := _make_label("Game Menu", Color(0.97, 0.90, 0.68), 18)
	GezStyle.as_title(title)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_btn := GezStyle.medallion_button("close", 30.0)
	close_btn.pressed.connect(func() -> void: game_menu_panel.visible = false)
	header.add_child(close_btn)

	var playing_row := HBoxContainer.new()
	playing_row.add_theme_constant_override("separation", 8)
	vbox.add_child(playing_row)
	menu_playing_arms = TextureRect.new()
	menu_playing_arms.custom_minimum_size = Vector2(28.0, 24.0)
	menu_playing_arms.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	menu_playing_arms.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	playing_row.add_child(menu_playing_arms)
	menu_playing_label = _make_label("Playing as Ottoman Empire · 30 May 1453", Color(0.90, 0.86, 0.78), 14)
	playing_row.add_child(menu_playing_label)

	menu_status_label = _make_label("", Color(0.96, 0.84, 0.42), 12)
	menu_status_label.visible = false
	vbox.add_child(menu_status_label)

	var new_game_btn := Button.new()
	new_game_btn.text = "New Game / Choose Nation..."
	new_game_btn.custom_minimum_size = Vector2(0.0, 32.0)
	new_game_btn.pressed.connect(func() -> void:
		game_menu_panel.visible = false
		_open_nation_picker()
	)
	vbox.add_child(new_game_btn)

	vbox.add_child(HSeparator.new())

	# Save & Quick Save
	vbox.add_child(_make_label("Save Game", Color(0.95, 0.88, 0.70), 14))
	var save_row := HBoxContainer.new()
	save_row.add_theme_constant_override("separation", 6)
	vbox.add_child(save_row)

	save_name_input = LineEdit.new()
	save_name_input.placeholder_text = "Save name (optional)"
	save_name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_row.add_child(save_name_input)

	var save_btn := Button.new()
	save_btn.text = "Save"
	save_btn.pressed.connect(_on_save_pressed)
	save_row.add_child(save_btn)

	var quick_save_btn := Button.new()
	quick_save_btn.text = "Quick Save"
	quick_save_btn.pressed.connect(_on_quick_save_pressed)
	save_row.add_child(quick_save_btn)

	# Autosave frequency
	var auto_row := HBoxContainer.new()
	auto_row.add_theme_constant_override("separation", 8)
	vbox.add_child(auto_row)
	var auto_lbl := _make_label("Autosave frequency:", Color(0.84, 0.80, 0.72), 13)
	auto_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	auto_row.add_child(auto_lbl)

	autosave_option_btn = OptionButton.new()
	autosave_option_btn.item_selected.connect(_on_autosave_selected)
	auto_row.add_child(autosave_option_btn)

	menu_pause_events_check = CheckBox.new()
	menu_pause_events_check.text = "Pause game on historical & chronicle events"
	menu_pause_events_check.button_pressed = true
	menu_pause_events_check.toggled.connect(func(enabled: bool) -> void:
		_call_bridge("setPauseOnEvents", [enabled], enabled)
	)
	vbox.add_child(menu_pause_events_check)

	vbox.add_child(HSeparator.new())

	# Load Game list
	var load_hdr := HBoxContainer.new()
	vbox.add_child(load_hdr)
	var load_title := _make_label("Load Game", Color(0.95, 0.88, 0.70), 14)
	load_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	load_hdr.add_child(load_title)
	var refresh_btn := Button.new()
	refresh_btn.text = "Refresh"
	refresh_btn.pressed.connect(_refresh_game_menu)
	load_hdr.add_child(refresh_btn)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(430.0, 180.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	saves_list_box = VBoxContainer.new()
	saves_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	saves_list_box.add_theme_constant_override("separation", 4)
	scroll.add_child(saves_list_box)

	vbox.add_child(HSeparator.new())

	# Audio Settings (non-musical sound effects & ambience only)
	var audio_hdr := HBoxContainer.new()
	vbox.add_child(audio_hdr)
	var audio_title := _make_label("Sound Effects & Ambience", Color(0.95, 0.88, 0.70), 14)
	audio_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bind_tip(audio_title, "Sound Effects Only", "Volume controls for UI clicks, world/battle sound effects and camera-zoom ambience. Strictly no music.")
	audio_hdr.add_child(audio_title)

	menu_mute_check = CheckBox.new()
	menu_mute_check.text = "Mute All"
	bind_tip(menu_mute_check, "Master Mute", "Silence all UI clicks, effects and ambience across the whole game.")
	menu_mute_check.toggled.connect(func(muted: bool) -> void:
		var a := _audio()
		if a != null:
			a.call("set_master_muted", muted)
	)
	audio_hdr.add_child(menu_mute_check)

	var ui_row := HBoxContainer.new()
	ui_row.add_theme_constant_override("separation", 8)
	vbox.add_child(ui_row)
	var ui_lbl := _make_label("UI Clicks", Color(0.84, 0.80, 0.72), 12)
	ui_lbl.custom_minimum_size = Vector2(110.0, 0.0)
	ui_row.add_child(ui_lbl)
	menu_ui_slider = HSlider.new()
	menu_ui_slider.min_value = 0.0
	menu_ui_slider.max_value = 1.0
	menu_ui_slider.step = 0.05
	menu_ui_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bind_tip(menu_ui_slider, "UI Bus Volume", "Adjusts parchment and wood click volume. Saved in local settings.")
	menu_ui_slider.value_changed.connect(func(v: float) -> void:
		var a := _audio()
		if a != null:
			a.call("set_ui_volume", v)
		if menu_ui_val_lbl != null:
			menu_ui_val_lbl.text = "%d%%" % int(round(v * 100.0))
	)
	ui_row.add_child(menu_ui_slider)
	menu_ui_val_lbl = _make_label("85%", Color(0.92, 0.88, 0.78), 12)
	menu_ui_val_lbl.custom_minimum_size = Vector2(40.0, 0.0)
	menu_ui_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ui_row.add_child(menu_ui_val_lbl)

	var fx_row := HBoxContainer.new()
	fx_row.add_theme_constant_override("separation", 8)
	vbox.add_child(fx_row)
	var fx_lbl := _make_label("Effects", Color(0.84, 0.80, 0.72), 12)
	fx_lbl.custom_minimum_size = Vector2(110.0, 0.0)
	fx_row.add_child(fx_lbl)
	menu_fx_slider = HSlider.new()
	menu_fx_slider.min_value = 0.0
	menu_fx_slider.max_value = 1.0
	menu_fx_slider.step = 0.05
	menu_fx_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bind_tip(menu_fx_slider, "Effects Bus Volume", "Adjusts coin clinks, marching boots, hoofbeats, construction hammers, cannons, swords and muskets.")
	menu_fx_slider.value_changed.connect(func(v: float) -> void:
		var a := _audio()
		if a != null:
			a.call("set_effects_volume", v)
		if menu_fx_val_lbl != null:
			menu_fx_val_lbl.text = "%d%%" % int(round(v * 100.0))
	)
	fx_row.add_child(menu_fx_slider)
	menu_fx_val_lbl = _make_label("80%", Color(0.92, 0.88, 0.78), 12)
	menu_fx_val_lbl.custom_minimum_size = Vector2(40.0, 0.0)
	menu_fx_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fx_row.add_child(menu_fx_val_lbl)

	var amb_row := HBoxContainer.new()
	amb_row.add_theme_constant_override("separation", 8)
	vbox.add_child(amb_row)
	var amb_lbl := _make_label("Ambience", Color(0.84, 0.80, 0.72), 12)
	amb_lbl.custom_minimum_size = Vector2(110.0, 0.0)
	amb_row.add_child(amb_lbl)
	menu_amb_slider = HSlider.new()
	menu_amb_slider.min_value = 0.0
	menu_amb_slider.max_value = 1.0
	menu_amb_slider.step = 0.05
	menu_amb_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bind_tip(menu_amb_slider, "Ambience Bus Volume", "Adjusts wind, sea waves and city murmur as camera zoom and focus change.")
	menu_amb_slider.value_changed.connect(func(v: float) -> void:
		var a := _audio()
		if a != null:
			a.call("set_ambience_volume", v)
		if menu_amb_val_lbl != null:
			menu_amb_val_lbl.text = "%d%%" % int(round(v * 100.0))
	)
	amb_row.add_child(menu_amb_slider)
	menu_amb_val_lbl = _make_label("55%", Color(0.92, 0.88, 0.78), 12)
	menu_amb_val_lbl.custom_minimum_size = Vector2(40.0, 0.0)
	menu_amb_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	amb_row.add_child(menu_amb_val_lbl)

	vbox.add_child(HSeparator.new())

	var title_btn := Button.new()
	title_btn.text = "Main Menu"
	title_btn.custom_minimum_size = Vector2(0.0, 32.0)
	bind_tip(title_btn, "Main Menu", "Back to the title screen with the painting of Constantinople.")
	title_btn.pressed.connect(func() -> void:
		_toggle_game_menu()
		open_main_menu())
	vbox.add_child(title_btn)
	var quit_btn := Button.new()
	quit_btn.text = "Quit Game"
	quit_btn.custom_minimum_size = Vector2(0.0, 32.0)
	bind_tip(quit_btn, "Quit Game", "Exit Gez to desktop.")
	quit_btn.pressed.connect(func() -> void: get_tree().quit())
	vbox.add_child(quit_btn)

	game_menu_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)

## Add a window (a new screen) next to the others: right of the side
## column, under the top bar. Use this for new screens.
func add_window(node: Control) -> void:
	windows_layer.add_child(node)

var _fit_windows_t := 0.0

## Screen check before "Kayser": while a window fills, its wrapping text
## briefly asks for a huge height; the window grew to that and never shrank,
## so Religion, Technology and Rebels ran off the bottom of the screen.
## Open windows are fitted again a few times a second: those with their own
## layout() run it; any other window reaching past the bottom is trimmed
## back towards the height its content needs.
func _fit_open_windows() -> void:
	if windows_layer == null:
		return
	var vs := get_viewport_rect().size
	for holder in windows_layer.get_children():
		var nodes: Array = [holder]
		nodes.append_array(holder.get_children())
		for c in nodes:
			if not (c is PanelContainer) or not (c as Control).is_visible_in_tree():
				continue
			var p := c as Control
			if holder != p and holder.has_method("layout"):
				holder.call("layout", vs)
				continue
			var r := p.get_global_rect()
			var min_h := p.get_combined_minimum_size().y
			if r.end.y > vs.y - 4.0 and p.size.y > min_h + 0.5:
				p.size = Vector2(p.size.x, maxf(min_h, vs.y - 4.0 - r.position.y))

func _make_label(txt: String, col: Color, fsize: int) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.add_theme_color_override("font_color", GezStyle.ink(col))
	lbl.add_theme_font_size_override("font_size", GezStyle.fs(fsize))
	return lbl

func _make_separator() -> VSeparator:
	var sep := VSeparator.new()
	sep.modulate = Color(0.68, 0.55, 0.28, 0.5)
	return sep

func _clear_children(node: Node) -> void:
	if node == null:
		return
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()

func _find_data_dir() -> String:
	var exe_dir := OS.get_executable_path().get_base_dir()
	var candidates := [
		exe_dir.path_join("Resources/data"),
		exe_dir.path_join("../Resources/data"),
		ProjectSettings.globalize_path("res://Resources/data"),
		ProjectSettings.globalize_path("res://../Packages/GezCore/Sources/GezCore/Resources"),
	]
	for dir_path in candidates:
		if FileAccess.file_exists(dir_path.path_join("scenario1453.json")):
			return dir_path
	return candidates[3]

func _find_asset_file(rel_path: String, dev_res_path: String) -> String:
	var exe_dir := OS.get_executable_path().get_base_dir()
	var candidates := [
		exe_dir.path_join("Resources").path_join(rel_path),
		exe_dir.path_join("../Resources").path_join(rel_path),
		ProjectSettings.globalize_path("res://Resources").path_join(rel_path),
		ProjectSettings.globalize_path(dev_res_path),
	]
	for p in candidates:
		if FileAccess.file_exists(p):
			return p
	return ""

# Loads arms_<TAG>.png from App/Resources/Heraldry/ (or bundled Resources/Heraldry/) or creates a fallback banner in the country's colour.
func _get_country_arms_texture(country_tag: String, r: int = 180, g: int = 140, b: int = 80) -> Texture2D:
	# Phase 27: custom nations render their procedural shield/flag live from design JSON.
	if not country_tag.is_empty():
		var custom_flag_json := str(_call_bridge("getCountryCustomFlag", [country_tag], ""))
		if not custom_flag_json.is_empty():
			var c_key := "custom_%s_%s" % [country_tag, str(custom_flag_json.hash())]
			if arms_cache.has(c_key):
				return arms_cache[c_key]
			var c_tex: Texture2D = CustomFlagRenderer.render_from_json(custom_flag_json)
			if c_tex != null:
				arms_cache[c_key] = c_tex
				return c_tex

	# Phase 20.8: a country that formed a nation (Castile -> Spain) shows the
	# formable's arms; the bridge gives the shield key (the tag otherwise).
	var tag := country_tag
	if not country_tag.is_empty():
		tag = str(_call_bridge("getCountryShieldKey", [country_tag], country_tag))
	var cache_key := tag if not tag.is_empty() else ("rgb_%d_%d_%d" % [r, g, b])
	if arms_cache.has(cache_key):
		return arms_cache[cache_key]

	# Phase 20 part 4: the arms in a gold-framed shield of the country's region
	# (made by tools/uiart/ui_art_concept.py --kit from the Heraldry pictures).
	if not tag.is_empty():
		var shield := GezStyle.tex("res://assets/ui/shields/%s.png" % tag)
		if shield != null:
			arms_cache[cache_key] = shield
			return shield

	if not tag.is_empty():
		var path := _find_asset_file("Heraldry/arms_%s.png" % tag, "res://../App/Resources/Heraldry/arms_%s.png" % tag)
		if not path.is_empty():
			var img := Image.load_from_file(path)
			if img != null:
				var tex := ImageTexture.create_from_image(img)
				arms_cache[cache_key] = tex
				return tex

	# Fallback plain swallow-tailed banner in the country's map colour (matches PlainBannerView)
	var w := 42
	var h := 30
	var fallback_img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	fallback_img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var fill_col := Color(float(r) / 255.0, float(g) / 255.0, float(b) / 255.0, 1.0)
	var border_col := Color(0.10, 0.08, 0.06, 0.90)
	var notch_x := float(w) * 0.78
	for y in range(h):
		var yn := absf(float(y) / float(h - 1) - 0.5) * 2.0
		var max_x := int(round(lerpf(notch_x, float(w - 1), yn)))
		for x in range(max_x + 1):
			var is_edge := (y == 0 or y == h - 1 or x == 0 or x >= max_x - 1)
			if is_edge:
				fallback_img.set_pixel(x, y, border_col)
			else:
				var shade := 1.08 - 0.16 * (float(x) / float(w) * 0.5 + float(y) / float(h) * 0.5)
				fallback_img.set_pixel(x, y, Color(
					clampf(fill_col.r * shade, 0.0, 1.0),
					clampf(fill_col.g * shade, 0.0, 1.0),
					clampf(fill_col.b * shade, 0.0, 1.0),
					1.0
				))
	var fallback_tex := ImageTexture.create_from_image(fallback_img)
	arms_cache[cache_key] = fallback_tex
	return fallback_tex

func _get_country_arms_icon(tag: String, r: int = 180, g: int = 140, b: int = 80) -> Texture2D:
	var shield_key := tag
	if not tag.is_empty():
		shield_key = str(_call_bridge("getCountryShieldKey", [tag], tag))
	var cache_key := shield_key if not shield_key.is_empty() else ("rgb_%d_%d_%d" % [r, g, b])
	if arms_icon_cache.has(cache_key):
		return arms_icon_cache[cache_key]
	var full_tex := _get_country_arms_texture(tag, r, g, b)
	var img := full_tex.get_image()
	if img != null and not img.is_empty():
		var scaled := img.duplicate()
		if scaled.is_compressed():
			scaled.decompress()
		# keep the picture's shape (shields are taller than wide)
		var h := 18
		var w := maxi(1, int(round(float(scaled.get_width()) * h / float(scaled.get_height()))))
		scaled.resize(w, h, Image.INTERPOLATE_BILINEAR)
		var icon_tex := ImageTexture.create_from_image(scaled)
		arms_icon_cache[cache_key] = icon_tex
		return icon_tex
	arms_icon_cache[cache_key] = full_tex
	return full_tex

func _init_bridge_and_map() -> void:
	if not ClassDB.class_exists(&"GezGodotBridge"):
		selection_label.text = "ERROR: GezGodotBridge GDExtension not loaded. Run ./build_mac.sh first."
		push_error("GezGodotBridge class not found. Run ./build_mac.sh inside godot/.")
		return

	bridge = ClassDB.instantiate(&"GezGodotBridge")
	var data_dir := _find_data_dir()
	var ok: bool = bool(_call_bridge("setup", [data_dir, "TUR"], false))
	if not ok:
		selection_label.text = "Failed to load 1453 scenario from " + data_dir
		push_error("GezGodotBridge.setup failed for path: " + data_dir)
		return
	# CI's export jobs look for this line to prove the exported game starts.
	print("Gez: 1453 world loaded from ", data_dir)

	# Phase 20.7: how fine the map is (MapScale.k = pixels per degree / 32).
	var p0: Vector2 = _call_bridge("getFocusPoint", [0.0, 0.0], Vector2.ZERO)
	var p1: Vector2 = _call_bridge("getFocusPoint", [0.0, 1.0], Vector2(48.0, 0.0))
	MapScale.set_pixels_per_degree(p1.x - p0.x)
	var w: int = int(_call_bridge("getMapWidth", [], 8304))
	var h: int = int(_call_bridge("getMapHeight", [], 5112))
	map_size = Vector2(float(w), float(h))
	style_tex_width = int(_call_bridge("getStyleTextureWidth", [], 8192))

	# Build ID map, sea map, and style textures.
	var id_bytes: PackedByteArray = _call_bridge("getProvinceIDBytes", [], PackedByteArray())
	var id_img := Image.create_from_data(w, h, false, Image.FORMAT_RG8, id_bytes)
	id_tex = ImageTexture.create_from_image(id_img)
	map_models.set("id_image", id_img)
	map_models.set("map_size", map_size)
	# Phase 20.7: where the named landmarks stand (MapModels.LANDMARKS).
	var landmark_pts: Array = []
	for lm in map_models.call("landmark_list"):
		landmark_pts.append(_call_bridge("getFocusPoint", [float(lm[1]), float(lm[2])], Vector2(-1, -1)))
	map_models.call("set_landmark_points", landmark_pts)

	var sea_bytes: PackedByteArray = _call_bridge("getSeaIDBytes", [], PackedByteArray())
	var sea_img := Image.create_from_data(w, h, false, Image.FORMAT_RG8, sea_bytes)
	sea_tex = ImageTexture.create_from_image(sea_img)

	var style_bytes: PackedByteArray = _call_bridge("getStyleBytes", [], PackedByteArray())
	var style_img := Image.create_from_data(style_tex_width, _style_rows(style_bytes), false, Image.FORMAT_RGBA8, style_bytes)
	style_tex = ImageTexture.create_from_image(style_img)

	var terrain_path := _find_asset_file("Terrain/terrain.jpg", "res://../App/Resources/Terrain/terrain.jpg")
	if not terrain_path.is_empty():
		var terrain_img := Image.load_from_file(terrain_path)
		if terrain_img != null:
			terrain_tex = ImageTexture.create_from_image(terrain_img)

	map3d.call("set_map_size", map_size)
	projector.set("map_size", map_size)
	var height_path := _find_asset_file("Terrain/height.png", "res://../App/Resources/Terrain/height.png")
	if not height_path.is_empty():
		var height_img := Image.load_from_file(height_path)
		if height_img != null:
			height_img.convert(Image.FORMAT_L8)
			projector.call("set_height_image", height_img)
			map3d.call("set_height_texture", ImageTexture.create_from_image(height_img))
	# Phase 20.7: smooth borders and coasts come from a baked distance field
	# (tools/terrain/bake_terrain.py). Without it (or if it is stale) every
	# pixel reads as far from any edge, so the map shows no borders.
	var edge_tex: Texture2D = null
	var edges_path := _find_asset_file("Terrain/edges.png", "res://../App/Resources/Terrain/edges.png")
	if not edges_path.is_empty():
		var edges_img := Image.load_from_file(edges_path)
		if edges_img != null and edges_img.get_width() == w and edges_img.get_height() == h:
			edges_img.convert(Image.FORMAT_R8)
			edge_tex = ImageTexture.create_from_image(edges_img)
		else:
			push_error("Terrain/edges.png is missing or not the map's size: run tools/terrain/bake_terrain.py")
	if edge_tex == null:
		var blank := Image.create(1, 1, false, Image.FORMAT_R8)
		blank.fill(Color(1, 1, 1))
		edge_tex = ImageTexture.create_from_image(blank)
	map_material.set_shader_parameter("edge_tex", edge_tex)
	map_material.set_shader_parameter("map_size", map_size)
	map_material.set_shader_parameter("id_tex", id_tex)
	map_material.set_shader_parameter("sea_tex", sea_tex)
	map_material.set_shader_parameter("style_tex", style_tex)
	if terrain_tex != null:
		map_material.set_shader_parameter("terrain_tex", terrain_tex)

	_refresh_all_labels()
	_refresh_town_icons()
	# Phase 20 part 8: forests, and the chart decorations' places
	if map_models != null and bool(map_models.call("ready_ok")):
		map_models.call("set_forests", _call_bridge("getProvinceTerrainKeys", [], PackedStringArray()),
			_call_bridge("getProvinceLabelMetrics", [], PackedFloat32Array()))
	if chart_layer != null:
		chart_layer.call("setup", bridge)
	_populate_autosave_options()
	if battle_view != null:
		battle_view.call("set_bridge", bridge)
	_refresh_top_bar()
	_refresh_armies()

func _refresh_town_icons() -> void:
	if bridge == null or icons_layer == null:
		return
	var rev: int = int(_call_bridge("getTownIconsRevision", [], -1))
	if rev == last_town_icons_rev and rev >= 0:
		return
	last_town_icons_rev = rev
	var packed: PackedFloat32Array = _call_bridge("getTownIconsData", [], PackedFloat32Array())
	icons_layer.call("set_icons_data", packed, rev)
	# Phase 17: 3D towns replace the 2D icons (the 2D layer stays as a fallback
	# if the model library cannot be loaded).
	if map_models != null and bool(map_models.call("ready_ok")):
		icons_layer.visible = false
		var model_data: PackedFloat32Array = _call_bridge("getTownModelData", [], PackedFloat32Array())
		map_models.call("set_towns", packed, model_data)

func _refresh_all_labels() -> void:
	if bridge == null:
		return
	labels_layer.call("set_country_curves", _call_bridge("getCountryLabelCurves", [], PackedFloat32Array()))
	labels_layer.call(
		"set_country_labels",
		_call_bridge("getCountryLabelTexts", [], PackedStringArray()),
		_call_bridge("getCountryLabelMetrics", [], PackedFloat32Array())
	)
	labels_layer.call(
		"set_province_labels",
		_call_bridge("getProvinceLabelTexts", [], PackedStringArray()),
		_call_bridge("getProvinceLabelMetrics", [], PackedFloat32Array())
	)
	labels_layer.call(
		"set_sea_labels",
		_call_bridge("getSeaLabelTexts", [], PackedStringArray()),
		_call_bridge("getSeaLabelMetrics", [], PackedFloat32Array())
	)

func _process(delta: float) -> void:
	elapsed_time += delta
	_fit_windows_t -= delta
	if _fit_windows_t <= 0.0:
		_fit_windows_t = 0.3
		_fit_open_windows()
	map_material.set_shader_parameter("time_sec", elapsed_time)
	# Ease the camera tilt towards the pitch for the current zoom.
	if zoom > 0.0:
		var want_pitch := _target_pitch()
		if absf(want_pitch - view_pitch) > 0.05:
			view_pitch = lerpf(view_pitch, want_pitch, clampf(delta * 7.0, 0.0, 1.0))
			_sync_camera_uniforms()
	var cur_fps := int(Engine.get_frames_per_second())
	if cur_fps != _last_fps:
		_last_fps = cur_fps
		fps_label.text = "%d FPS" % cur_fps

	var in_battle := (battle_view != null and battle_view.visible) or (battle_choice_panel != null and battle_choice_panel.visible)
	# The battle view covers the screen: do not draw the 3D map under it.
	if map3d != null:
		map3d.visible = not (battle_view != null and battle_view.visible)

	# Arrow-key panning when no text input is focused
	if not in_battle and not _is_text_input_focused():
		var pan_dir := Vector2.ZERO
		if Input.is_key_pressed(KEY_LEFT):
			pan_dir.x += 1.0
		if Input.is_key_pressed(KEY_RIGHT):
			pan_dir.x -= 1.0
		if Input.is_key_pressed(KEY_UP):
			pan_dir.y += 1.0
		if Input.is_key_pressed(KEY_DOWN):
			pan_dir.y -= 1.0
		if pan_dir != Vector2.ZERO and zoom > 0.0:
			offset = _clamped_offset(offset + pan_dir.normalized() * 650.0 * delta, zoom)
			_sync_camera_uniforms()

	if bridge == null or in_battle:
		return

	var mask: int = int(_call_bridge("tickFrame", [delta], 0))
	if bool(_call_bridge("hasPendingBattlePrompt", [], false)):
		open_battle_choice_modal()
		_refresh_top_bar()
		_refresh_armies()
		_refresh_fleets()
	if event_popup != null and bool(_call_bridge("hasPendingEvent", [], false)):
		event_popup.call("open_pending_if_new", false)
	if plot_judgement_modal != null:
		plot_judgement_modal.call("open_pending_if_new", false)
	if plots_ui != null and bool(plots_ui.call("is_open")):
		plots_ui.call("refresh", false)
		_refresh_top_bar()
	if mask != 0:
		_refresh_top_bar()
		if (mask & 1) != 0:
			_refresh_fog_if_changed()
			_refresh_armies()
			_refresh_fleets()
			if province_panel.visible and current_prov_tab == "overview":
				_refresh_province_panel()
			if wars_ui != null:
				wars_ui.call("refresh_if_open")
			var audio_evts: Variant = _call_bridge("consumeAudioEvents", [], [])
			if audio_evts is Array and not (audio_evts as Array).is_empty():
				var a := _audio()
				if a != null:
					a.call("play_events", audio_evts)
		if (mask & 2) != 0:
			_refresh_fleets()
			# Monthly tick updated economy, constructions, populations, or markets
			if province_panel.visible:
				_refresh_province_panel()
			if market_panel.visible:
				_refresh_market_panel()
			if budget_ui != null:
				budget_ui.call("refresh_if_open")
			if trade_ui != null:
				trade_ui.call("refresh_if_open")
				if bool(trade_ui.call("is_open")):
					_refresh_trade_routes()
			if court_ui != null:
				court_ui.call("refresh_if_open")
			if gov_ui != null:
				gov_ui.call("refresh_if_open")
			if religion_ui != null:
				religion_ui.call("refresh_if_open")
			if rebels_ui != null:
				rebels_ui.call("refresh_if_open")
			if tech_ui != null:
				tech_ui.call("refresh_if_open")
			if diplomacy_ui != null:
				diplomacy_ui.call("refresh_if_open")
			if imperial_diet_ui != null and bool(imperial_diet_ui.call("is_open")):
				imperial_diet_ui.call("refresh")
			if formables_ui != null:
				formables_ui.call("refresh_if_open")
			if shogunate_ui != null:
				shogunate_ui.call("refresh_if_open")
			if mandate_ui != null:
				mandate_ui.call("refresh_if_open")
			if sejm_ui != null:
				sejm_ui.call("refresh_if_open")
			if kurultai_ui != null:
				kurultai_ui.call("refresh_if_open")
			if mandala_ui != null:
				mandala_ui.call("refresh_if_open")
			if current_map_mode == "religion" or current_map_mode == "culture" or current_map_mode == "plague" or current_map_mode == "unrest" or current_map_mode == "institutions":
				_refresh_styles_and_country_labels()
				_refresh_faith_overlay()
		if (mask & 4) != 0:
			_refresh_styles_and_country_labels()
		if (mask & 6) != 0:
			_refresh_town_icons()
		if (mask & 8) != 0 and game_menu_panel.visible:
			_refresh_game_menu()

func _is_text_input_focused() -> bool:
	var focused := get_viewport().gui_get_focus_owner()
	return focused is LineEdit

# Rows in the style texture (Phase 20.9: 3, the third holding occupiers'
# colours for the occupation stripes), read from the size the bridge sent.
func _style_rows(style_bytes: PackedByteArray) -> int:
	return maxi(1, style_bytes.size() / maxi(1, style_tex_width * 4))

## Owner, 5 Dec 2026: what the player can see changes as armies move; the
## fogged land is dimmed through the style texture, so rebuild it then.
func _refresh_fog_if_changed() -> void:
	if bridge == null:
		return
	var sig: int = int(_call_bridge("getFogSignature", [], 0))
	if sig == _last_fog_sig:
		return
	_last_fog_sig = sig
	var style_bytes: PackedByteArray = _call_bridge("getStyleBytes", [], PackedByteArray())
	if style_bytes.is_empty() or _style_img == null:
		return
	_style_img.set_data(style_tex_width, _style_rows(style_bytes), false, Image.FORMAT_RGBA8, style_bytes)
	style_tex.update(_style_img)

func _refresh_styles_and_country_labels() -> void:
	if bridge == null:
		return
	var style_bytes: PackedByteArray = _call_bridge("getStyleBytes", [], PackedByteArray())
	if not style_bytes.is_empty():
		var rows := _style_rows(style_bytes)
		if _style_img == null:
			_style_img = Image.create_from_data(style_tex_width, rows, false, Image.FORMAT_RGBA8, style_bytes)
		else:
			_style_img.set_data(style_tex_width, rows, false, Image.FORMAT_RGBA8, style_bytes)
		style_tex.update(_style_img)
	labels_layer.call("set_country_curves", _call_bridge("getCountryLabelCurves", [], PackedFloat32Array()))
	labels_layer.call(
		"set_country_labels",
		_call_bridge("getCountryLabelTexts", [], PackedStringArray()),
		_call_bridge("getCountryLabelMetrics", [], PackedFloat32Array())
	)
	_refresh_area_labels()

# Phase 20.9: culture names on the culture map, faith names on the religion
# map (the bridge sends nothing in other modes).
func _refresh_area_labels() -> void:
	if bridge == null or labels_layer == null:
		return
	labels_layer.call(
		"set_area_labels",
		_call_bridge("getAreaLabelTexts", [], PackedStringArray()),
		_call_bridge("getAreaLabelMetrics", [], PackedFloat32Array()),
		_call_bridge("getAreaLabelCurves", [], PackedFloat32Array())
	)

# If the top bar's buttons need more room than the window has, shrink the
# whole row a little so the date, pause and speed buttons stay on screen
# (new buttons such as "Fleets" kept pushing them off the right edge).
func _fit_top_bar() -> void:
	if top_bar_hbox == null or top_bar_panel == null:
		return
	# The country name gets the room it needs (150-300 px); only longer
	# names end in "…". The whole bar shrinks below if it no longer fits.
	if top_country_btn != null:
		var font: Font = top_country_btn.get_theme_font("font")
		var fsize: int = top_country_btn.get_theme_font_size("font_size")
		var tw: float = font.get_string_size(top_country_btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x if font != null else 190.0
		top_country_btn.custom_minimum_size.x = clampf(tw + 16.0, 150.0, 300.0)
	var need := top_bar_hbox.get_combined_minimum_size().x + 32.0
	var vw := get_viewport_rect().size.x
	var s := 1.0
	if need > 0.0 and vw > 0.0 and need > vw:
		s = maxf(0.6, vw / need)
	top_bar_panel.anchor_right = 0.0
	top_bar_panel.pivot_offset = Vector2.ZERO
	top_bar_panel.scale = Vector2(s, s)
	if vw > 0.0:
		top_bar_panel.size = Vector2(vw / s, top_bar_panel.size.y)

func _refresh_top_bar() -> void:
	call_deferred("_fit_top_bar")
	if bridge == null:
		return
	var top_var: Variant = _call_bridge("getPlayerTopBarDetails", [], {})
	var top: Dictionary = top_var if top_var is Dictionary else {}
	var c_name: String = str(top.get("name", "Observer"))
	var c_tag: String = str(top.get("tag", "OBS"))
	var cr: int = int(top.get("colorR", 180))
	var cg: int = int(top.get("colorG", 140))
	var cb: int = int(top.get("colorB", 80))
	_refresh_missions_badge()
	_refresh_age_pill()

	var country_str := "%s (%s)" % [c_name, c_tag]
	if country_str != _last_top_country_str:
		_last_top_country_str = country_str
		top_country_btn.text = c_name
		top_country_btn.tooltip_text = "%s · choose or switch nation" % country_str
	var arms_key := "%s|%d|%d|%d" % [c_tag, cr, cg, cb]
	if arms_key != _last_top_arms_key:
		_last_top_arms_key = arms_key
		top_arms_rect.texture = _get_country_arms_texture(c_tag, cr, cg, cb)

	if treasury_btn != null:
		var duc_str := str(top.get("ducatsText", "0 (+0.0/mo)"))
		if duc_str != _last_ducats_str:
			_last_ducats_str = duc_str
			# "417 (+14.0/mo)" -> "417  +14.0"
			treasury_btn.text = duc_str.replace(" (", "  ").replace("/mo)", "")
	if inflation_label != null:
		var infl: int = int(top.get("inflationPercent", 0))
		inflation_label.get_parent().visible = infl >= 1
		inflation_label.text = "%d%%" % infl
	if stability_btn != null:
		var stab: int = int(top.get("stability", 0))
		var stab_str: String = str(top.get("stabilityText", "Stability +0"))
		if stab_str != _last_stab_str:
			_last_stab_str = stab_str
			stability_btn.text = stab_str.replace("Stability", "").strip_edges()
		var stab_neg := 1 if stab < 0 else 0
		if stab_neg != _last_stab_neg:
			_last_stab_neg = stab_neg
			stability_btn.modulate = Color(1.0, 0.55, 0.48) if stab < 0 else Color(1, 1, 1)
	if religion_btn != null:
		var r_str: String = str(top.get("religionButtonText", "Religion"))
		if r_str != _last_rel_btn_str:
			_last_rel_btn_str = r_str
			# "Sunni · 0/1": the faith's name; missionaries in the tooltip
			religion_btn.text = r_str.get_slice(" · ", 0)
			bind_tip(religion_btn, "State Religion: %s" % r_str.get_slice(" · ", 0), "Missionaries in use / available: %s. Click for Religion & Cultures." % (r_str.get_slice(" · ", 1) if r_str.contains(" · ") else "—"))
	var rb_str: String = str(top.get("rebelsButtonText", "Rebels"))
	if rb_str != _last_rebels_btn_str:
		_last_rebels_btn_str = rb_str
		# "Rebels", "Rebels 2" or "Rebels 2!" -> a badge on the side column
		set_side_badge("rebels", rb_str.replace("Rebels", "").strip_edges())
	var t_str: String = str(top.get("techButtonText", "Tech"))
	if t_str != _last_tech_btn_str:
		_last_tech_btn_str = t_str
		var tb: Control = side_bar_buttons.get("technology", null)
		if tb != null:
			bind_breakdown(tb, func() -> Variant: return _call_bridge("getResearchSpeedBreakdown", ["administrative"], {}), "Technology %s" % t_str.replace("Tech", "").strip_edges())
	var wars_cnt: int = int(top.get("activeWarsCount", 0))
	var pending_cnt: int = int(top.get("pendingPeaceOffersCount", 0))
	var wars_str := "%d!" % wars_cnt if pending_cnt > 0 else ("%d" % wars_cnt if wars_cnt > 0 else "")
	if wars_str != _last_wars_str:
		_last_wars_str = wars_str
		set_side_badge("wars", wars_str)
	if armies_btn != null:
		var a_str: String = str(top.get("armiesText", "Armies 0 · MP 0"))
		if a_str != _last_armies_btn_str:
			_last_armies_btn_str = a_str
			# "Armies 24k · MP 39k" -> manpower "39k" (army size on hover)
			armies_btn.text = a_str.get_slice("MP ", 1) if a_str.contains("MP ") else a_str
			var ab: Control = side_bar_buttons.get("armies", null)
			if ab != null:
				bind_tip(ab, "Armies (%s)" % a_str.get_slice(" · ", 0).replace("Armies ", ""), "All your armies, regiments, generals and recruitment.")
	if fleets_btn != null:
		var f_str: String = str(top.get("fleetsText", "Fleets 0"))
		if f_str != _last_fleets_btn_str:
			_last_fleets_btn_str = f_str
			# "Fleets 24 · Sailors 18.7k" -> sailors "18.7k"
			fleets_btn.text = f_str.get_slice("Sailors ", 1) if f_str.contains("Sailors ") else f_str
			var fb: Control = side_bar_buttons.get("fleets", null)
			if fb != null:
				bind_tip(fb, "Fleets (%s ships)" % f_str.get_slice(" · ", 0).replace("Fleets ", ""), "All your fleets, ships, admirals and shipbuilding.")

	var d_str: String = str(top.get("dateText", "30 May 1453"))
	if d_str != _last_date_str:
		_last_date_str = d_str
		date_label.text = d_str

	var paused: bool = bool(top.get("isPaused", true))
	var spd: int = int(top.get("speed", 0))
	var p_int := 1 if paused else 0
	if p_int != _last_paused_int or spd != _last_speed_int:
		_last_paused_int = p_int
		_last_speed_int = spd
		var a := _audio()
		if a != null:
			a.call("set_game_paused", paused)
		GezStyle.set_medallion_on(pause_btn, paused)
		for i in range(speed_buttons.size()):
			# lit chevrons up to the current speed (dim while paused)
			var lit := i < spd
			speed_buttons[i].modulate = (Color(1, 1, 1) if not paused else Color(0.85, 0.72, 0.52)) if lit else Color(0.62, 0.50, 0.38)
	_sync_side_bar()

	var alerts_sig: String = str(top.get("alertsSignature", ""))
	if alerts_sig != _last_alerts_sig:
		_last_alerts_sig = alerts_sig
		_refresh_alerts_bar()

	var recent_sig: String = str(top.get("recentEventsSignature", ""))
	if recent_sig != _last_recent_events_sig:
		_last_recent_events_sig = recent_sig
		_refresh_recent_events()

# MARK: - Map Modes (Q to I)

func _select_map_mode(mode_key: String) -> void:
	if bridge == null:
		return
	var ok: bool = bool(_call_bridge("setMapMode", [mode_key], false))
	if not ok:
		return
	current_map_mode = str(_call_bridge("getMapMode", [], mode_key))
	var shader_mode: int = int(_call_bridge("getShaderModeIndex", [], 0))
	map_material.set_shader_parameter("mode", shader_mode)
	if labels_layer != null and labels_layer.has_method("set_map_mode"):
		labels_layer.call("set_map_mode", current_map_mode)
	if map_mode_bar != null:
		map_mode_bar.call("update_styles", current_map_mode)
	_sync_camera_uniforms()
	_refresh_styles_and_country_labels()
	_refresh_faith_overlay()

# MARK: - Game Menu (Esc & Top-Bar Button)

func _populate_autosave_options() -> void:
	if autosave_option_btn == null:
		return
	autosave_option_btn.clear()
	autosave_keys.clear()
	var opts: Array = _call_bridge("getAutosaveOptions", [], [])
	if opts.is_empty():
		opts = [
			{"key": "monthly", "title": "Monthly"},
			{"key": "every_three_months", "title": "Every 3 months"},
			{"key": "every_six_months", "title": "Every 6 months"},
			{"key": "yearly", "title": "Yearly"},
			{"key": "never", "title": "Never"}
		]
	for item in opts:
		if item is Dictionary:
			var k: String = str(item.get("key", ""))
			var t: String = str(item.get("title", k))
			autosave_keys.append(k)
			autosave_option_btn.add_item(t)

func _toggle_game_menu() -> void:
	if game_menu_panel.visible:
		game_menu_panel.visible = false
	else:
		nation_picker_panel.visible = false
		game_menu_panel.visible = true
		_refresh_game_menu()

func _refresh_game_menu() -> void:
	if bridge == null or game_menu_panel == null:
		return
	var c_name: String = str(_call_bridge("getCountryName", [], "Observer"))
	var d_text: String = str(_call_bridge("getDateText", [], "30 May 1453"))
	var ai_name: String = str(_call_bridge("getAISettingDisplayName", [], "Historical"))
	menu_playing_label.text = "Playing as %s · %s · AI: %s" % [c_name, d_text, ai_name]
	# Same coat of arms as the top bar (the Apple game menu shows it too).
	if menu_playing_arms != null and top_arms_rect != null:
		menu_playing_arms.texture = top_arms_rect.texture
		menu_playing_arms.visible = top_arms_rect.texture != null

	var status: String = str(_call_bridge("getLastSaveStatus", [], ""))
	menu_status_label.text = status
	menu_status_label.visible = not status.is_empty()

	var cur_freq: String = str(_call_bridge("getAutosaveFrequency", [], "never"))
	var freq_idx := autosave_keys.find(cur_freq)
	if freq_idx >= 0 and freq_idx < autosave_option_btn.item_count:
		autosave_option_btn.selected = freq_idx

	_sync_pause_on_events_ui()

	var a := _audio()
	if a != null:
		if menu_mute_check != null:
			menu_mute_check.set_pressed_no_signal(bool(a.get("master_muted")))
		if menu_ui_slider != null:
			var uv := float(a.get("ui_volume"))
			menu_ui_slider.set_value_no_signal(uv)
			if menu_ui_val_lbl != null:
				menu_ui_val_lbl.text = "%d%%" % int(round(uv * 100.0))
		if menu_fx_slider != null:
			var fv := float(a.get("effects_volume"))
			menu_fx_slider.set_value_no_signal(fv)
			if menu_fx_val_lbl != null:
				menu_fx_val_lbl.text = "%d%%" % int(round(fv * 100.0))
		if menu_amb_slider != null:
			var av := float(a.get("ambience_volume"))
			menu_amb_slider.set_value_no_signal(av)
			if menu_amb_val_lbl != null:
				menu_amb_val_lbl.text = "%d%%" % int(round(av * 100.0))

	_clear_children(saves_list_box)
	var saves: Array = _call_bridge("getSavedGames", [], [])
	if saves.is_empty():
		saves_list_box.add_child(_make_label("No saved games found yet.", Color(0.75, 0.72, 0.65), 12))
		return

	for entry in saves:
		if not (entry is Dictionary):
			continue
		var idx: int = int(entry.get("index", 0))
		var s_name: String = str(entry.get("name", "Save"))
		var s_date: String = str(entry.get("gameDate", ""))
		var s_player: String = str(entry.get("playerName", "Unknown"))
		var is_auto: bool = bool(entry.get("isAutosave", false))
		var is_cheated: bool = bool(entry.get("cheated", false))
		var loadable: bool = bool(entry.get("loadable", true))
		var made_with: String = str(entry.get("gameVersion", ""))

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		saves_list_box.add_child(row)

		var text_col := VBoxContainer.new()
		text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text_col)

		var title_line := s_name + (" [AUTO]" if is_auto else "") + (" [Cheated]" if is_cheated else "")
		text_col.add_child(_make_label(title_line, Color(0.96, 0.92, 0.82), 13))
		var sub_line := "%s · %s" % [s_player, s_date]
		if not loadable:
			sub_line += " · from %s" % ("an older version" if made_with.is_empty() else "Gez " + made_with)
		text_col.add_child(_make_label(sub_line, Color(0.78, 0.74, 0.66), 11))

		var load_btn := Button.new()
		load_btn.text = "Load"
		# Saves from other versions of Gez can't be loaded (owner, 2 Dec 2026).
		load_btn.disabled = not loadable
		if not loadable:
			load_btn.tooltip_text = "Made with another version of Gez. Start a new game."
		var save_idx := idx
		load_btn.pressed.connect(func() -> void: _on_load_save_pressed(save_idx))
		row.add_child(load_btn)

		var del_btn := Button.new()
		del_btn.text = "Delete"
		del_btn.pressed.connect(func() -> void: _on_delete_save_pressed(save_idx))
		row.add_child(del_btn)

func _on_save_pressed() -> void:
	var custom_name := save_name_input.text
	_call_bridge("saveGame", [custom_name], false)
	save_name_input.text = ""
	_refresh_game_menu()

func _on_quick_save_pressed() -> void:
	_call_bridge("quickSave", [], false)
	_refresh_game_menu()

func _on_autosave_selected(idx: int) -> void:
	if idx >= 0 and idx < autosave_keys.size():
		_call_bridge("setAutosaveFrequency", [autosave_keys[idx]], false)

func _on_load_save_pressed(idx: int) -> void:
	var loaded: bool = bool(_call_bridge("loadSavedGame", [idx], false))
	if loaded:
		_after_world_replaced()
		_refresh_game_menu()

func _on_delete_save_pressed(idx: int) -> void:
	_call_bridge("deleteSavedGame", [idx], false)
	_refresh_game_menu()

func _after_world_replaced() -> void:
	map_material.set_shader_parameter("selected", 0)
	map_material.set_shader_parameter("selected_sea", 0)
	province_panel.visible = false
	sea_panel.visible = false
	market_ui.call("close")
	if event_popup != null:
		event_popup.visible = false
		event_popup.call("reset_seen")
	_last_alerts_sig = "__init__"
	_last_recent_events_sig = "__init__"
	_close_top_left_windows()
	_refresh_all_labels()
	_refresh_styles_and_country_labels()
	_refresh_town_icons()
	_refresh_top_bar()
	_refresh_recent_events()
	_refresh_play_as_button()
	_refresh_armies()
	_refresh_fleets()
	_refresh_trade_routes()
	_refresh_faith_overlay()
	if formables_ui != null:
		formables_ui.call("sync_medallion")
	if shogunate_ui != null:
		shogunate_ui.call("sync_medallion")
	if mandate_ui != null:
		mandate_ui.call("sync_medallion")
	if sejm_ui != null:
		sejm_ui.call("sync_medallion")
	if kurultai_ui != null:
		kurultai_ui.call("sync_medallion")
	if mandala_ui != null:
		mandala_ui.call("sync_medallion")

func _refresh_armies(force: bool = false) -> void:
	if bridge == null:
		return
	var sig: int = int(_call_bridge("getMapArmiesSignature", [], -1))
	if not force and sig == _last_armies_sig:
		return
	_last_armies_sig = sig
	var armies_data: Variant = _call_bridge("getMapArmiesData", [], {})
	if armies_data is Dictionary and map_models != null and bool(map_models.call("ready_ok")):
		# Marching figures: where each army is walking and how far along it is.
		var motion: Dictionary = {}
		var mv: Variant = _call_bridge("getMapArmyMotion", [], {})
		if mv is Dictionary:
			for a in (mv as Dictionary).get("armies", []):
				if a is Dictionary:
					motion[int(a.get("armyId", -1))] = a
		var counters: Array = (armies_data as Dictionary).get("counters", [])
		for c in counters:
			if c is Dictionary:
				var dp: Vector2 = MapModelsScript.army_draw_point(c, motion.get(int(c.get("armyId", -1)), {}))
				c["drawX"] = dp.x
				c["drawY"] = dp.y
		map_models.call("set_armies", counters, motion)
	if armies_layer != null:
		armies_layer.call("set_armies_data", armies_data)
	if army_ui != null:
		army_ui.call("refresh_all")

func _refresh_fleets(force: bool = false) -> void:
	if bridge == null:
		return
	var sig: int = int(_call_bridge("getMapFleetsSignature", [], -1))
	if not force and sig == _last_fleets_sig:
		return
	_last_fleets_sig = sig
	var fleets_data: Variant = _call_bridge("getMapFleetsData", [], {})
	if fleets_data is Dictionary and map_models != null and bool(map_models.call("ready_ok")):
		var styles: Dictionary = {}
		var fs: Variant = _call_bridge("getMapFleetStyles", [], {})
		if fs is Dictionary:
			var ids: Array = (fs as Dictionary).get("fleetIds", [])
			var sts: Array = (fs as Dictionary).get("styles", [])
			for k in range(mini(ids.size(), sts.size())):
				styles[int(ids[k])] = int(sts[k])
		map_models.call("set_fleets", (fleets_data as Dictionary).get("counters", []), styles)
	if fleets_layer != null:
		fleets_layer.call("set_fleets_data", fleets_data)
	if fleet_ui != null:
		fleet_ui.call("refresh_all")

func _after_army_action() -> void:
	_refresh_armies(true)
	_refresh_fleets(true)
	_refresh_top_bar()
	if province_panel.visible:
		_refresh_province_panel()

func _after_fleet_action() -> void:
	_refresh_fleets(true)
	_refresh_armies(true)
	_refresh_top_bar()
	if province_panel.visible:
		_refresh_province_panel()
	if sea_panel.visible:
		_refresh_sea_panel()

func _select_province_by_index(prov_idx: int) -> void:
	var sel_id: int = int(_call_bridge("selectProvinceByIndex", [prov_idx], 0))
	if sel_id >= 2:
		map_material.set_shader_parameter("selected", sel_id)
		map_material.set_shader_parameter("selected_sea", 0)
		prov_show_build = false
		prov_show_shipbuild = false
		_refresh_province_panel()
		_refresh_play_as_button()

# MARK: - Nation Picker

func _toggle_nation_picker() -> void:
	if nation_picker_panel.visible:
		nation_picker_panel.visible = false
	else:
		_open_nation_picker()

func _open_nation_picker() -> void:
	game_menu_panel.visible = false
	_close_top_left_windows()
	nation_picker_panel.visible = true
	var cur_tag: String = str(_call_bridge("getCountryTag", [], "TUR"))
	if not cur_tag.is_empty() and cur_tag != "OBS":
		selected_picker_tag = cur_tag

	# Populate featured 1453 powers
	_clear_children(picker_featured_flow)
	var featured: Array = _call_bridge("getFeaturedCountries", [], [])
	for item in featured:
		if not (item is Dictionary):
			continue
		var tag: String = str(item.get("tag", ""))
		var cname: String = str(item.get("name", tag))
		var cr: int = int(item.get("colorR", 180))
		var cg: int = int(item.get("colorG", 140))
		var cb: int = int(item.get("colorB", 80))
		var btn := Button.new()
		btn.text = cname
		btn.icon = _get_country_arms_icon(tag, cr, cg, cb)
		var t := tag
		btn.pressed.connect(func() -> void: _select_picker_country(t, true))
		picker_featured_flow.add_child(btn)

	# Phase 27 (owner's pick B): "✦ Create Custom Nation…" gold button and "My designs ▾"
	var custom_btn := Button.new()
	custom_btn.text = "✦ Create Custom Nation…"
	var gold_st := StyleBoxFlat.new()
	gold_st.bg_color = Color(0.68, 0.52, 0.22, 0.95)
	gold_st.border_color = Color(0.92, 0.78, 0.42, 1.0)
	gold_st.set_border_width_all(1)
	gold_st.set_corner_radius_all(3)
	custom_btn.add_theme_stylebox_override("normal", gold_st)
	custom_btn.add_theme_color_override("font_color", Color(0.10, 0.08, 0.05))
	custom_btn.pressed.connect(func() -> void:
		nation_picker_panel.visible = false
		if custom_nation_ui != null:
			custom_nation_ui.call("open_designer", {}, false)
	)
	picker_featured_flow.add_child(custom_btn)

	_picker_designs_menu = MenuButton.new()
	_picker_designs_menu.text = "My designs ▾"
	_populate_picker_designs_menu(_picker_designs_menu)
	picker_featured_flow.add_child(_picker_designs_menu)

	cached_all_countries = _call_bridge("getAllCountries", [], [])
	_populate_ai_setting_options()
	_refresh_picker_country_list()
	_refresh_picker_selected_details()

func _populate_ai_setting_options() -> void:
	if picker_ai_option == null:
		return
	picker_ai_option.clear()
	picker_ai_keys.clear()
	picker_ai_descs.clear()
	var opts: Array = _call_bridge("getAISettingOptions", [], [])
	if opts.is_empty():
		opts = [
			{
				"key": "historical",
				"title": "Historical",
				"description": "AI pursues post-1453 historical goals when feasible, falling back to Free if its list runs out."
			},
			{
				"key": "free",
				"title": "Free",
				"description": "AI evaluates opportunities purely from threats, weak neighbours, wealth, alliances, and ruler traits."
			}
		]
	for item in opts:
		if item is Dictionary:
			var k: String = str(item.get("key", "historical"))
			var t: String = str(item.get("title", k.capitalize()))
			var desc: String = str(item.get("description", ""))
			picker_ai_keys.append(k)
			picker_ai_descs.append(desc)
			picker_ai_option.add_item(t)
	var cur_ai: String = str(_call_bridge("getAISetting", [], "historical"))
	var sel_idx := picker_ai_keys.find(cur_ai)
	if sel_idx < 0:
		sel_idx = 0
	if picker_ai_option.item_count > 0:
		picker_ai_option.select(sel_idx)
		_on_picker_ai_selected(sel_idx)

func _on_picker_ai_selected(idx: int) -> void:
	if picker_ai_desc_label != null and idx >= 0 and idx < picker_ai_descs.size():
		picker_ai_desc_label.text = picker_ai_descs[idx]

func _refresh_picker_country_list() -> void:
	_clear_children(picker_list_box)
	var q := picker_search_input.text.strip_edges().to_lower()
	for item in cached_all_countries:
		if not (item is Dictionary):
			continue
		var tag: String = str(item.get("tag", ""))
		var cname: String = str(item.get("name", ""))
		if not q.is_empty() and not cname.to_lower().contains(q) and not tag.to_lower().contains(q):
			continue
		var provs: int = int(item.get("provinces", 0))
		var dev: int = int(item.get("development", 0))
		var cr: int = int(item.get("colorR", 180))
		var cg: int = int(item.get("colorG", 140))
		var cb: int = int(item.get("colorB", 80))
		var btn := Button.new()
		btn.text = "%s (%s) — %d prov, %d dev" % [cname, tag, provs, dev]
		btn.icon = _get_country_arms_icon(tag, cr, cg, cb)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if tag == selected_picker_tag:
			btn.modulate = Color(1.0, 0.88, 0.42)
		var t := tag
		btn.pressed.connect(func() -> void: _select_picker_country(t, true))
		picker_list_box.add_child(btn)

func _select_picker_country(tag: String, pan_to_country: bool = false) -> void:
	if tag.is_empty():
		return
	selected_picker_tag = tag
	_refresh_picker_country_list()
	var details: Dictionary = _call_bridge("getCountryDetails", [tag], {})
	_apply_picker_details(details)
	if pan_to_country and details.has("focusX") and details.has("focusY") and zoom > 0.0:
		var fx := float(details["focusX"])
		var fy := float(details["focusY"])
		offset = _clamped_offset(Vector2(size.x * 0.5 - fx * zoom, size.y * 0.5 - fy * zoom), zoom)
		_sync_camera_uniforms()

func _refresh_picker_selected_details() -> void:
	var details: Dictionary = _call_bridge("getCountryDetails", [selected_picker_tag], {})
	_apply_picker_details(details)

func _apply_picker_details(details: Dictionary) -> void:
	if details.is_empty():
		return
	var tag: String = str(details.get("tag", selected_picker_tag))
	var cname: String = str(details.get("name", tag))
	var gov: String = str(details.get("government", ""))
	var rel: String = str(details.get("religion", ""))
	var ruler: String = str(details.get("ruler", "Interregnum"))
	var treasury_txt: String = str(details.get("treasuryText", "0 ducats"))
	var provs: int = int(details.get("provinces", 0))
	var dev: int = int(details.get("development", 0))
	var cr: int = int(details.get("colorR", 180))
	var cg: int = int(details.get("colorG", 140))
	var cb: int = int(details.get("colorB", 80))

	picker_arms_rect.texture = _get_country_arms_texture(tag, cr, cg, cb)
	picker_name_label.text = "%s (%s)" % [cname, tag]
	picker_meta_label.text = "%s · %s" % [gov, rel]
	picker_ruler_label.text = "Ruler: %s" % ruler
	picker_treasury_label.text = "Treasury: %s" % treasury_txt
	picker_provinces_label.text = "Provinces: %d (%d dev)" % [provs, dev]

func _on_picker_switch_pressed() -> void:
	var ok: bool = bool(_call_bridge("switchPlayer", [selected_picker_tag], false))
	if ok:
		nation_picker_panel.visible = false
		_refresh_styles_and_country_labels()
		_refresh_top_bar()
		_refresh_play_as_button()
		_refresh_armies()
		_after_economy_action()

func _on_picker_start_pressed() -> void:
	var details: Dictionary = _call_bridge("getCountryDetails", [selected_picker_tag], {})
	var ai_key := "historical"
	if picker_ai_option != null and picker_ai_option.selected >= 0 and picker_ai_option.selected < picker_ai_keys.size():
		ai_key = picker_ai_keys[picker_ai_option.selected]
	var fog_on: bool = picker_fog_check == null or picker_fog_check.button_pressed
	var ok: bool = bool(_call_bridge("startNewGameWithOptions", [selected_picker_tag, ai_key, fog_on], false))
	if ok:
		nation_picker_panel.visible = false
		_after_world_replaced()
		if details.has("focusX") and details.has("focusY") and zoom > 0.0:
			var fx := float(details["focusX"])
			var fy := float(details["focusY"])
			offset = _clamped_offset(Vector2(size.x * 0.5 - fx * zoom, size.y * 0.5 - fy * zoom), zoom)
			_sync_camera_uniforms()

# MARK: - Province Panel, Sea Panel & Market Panel

# Thin wrappers: the drawer and market live in their own scripts (Phase
# 20.6 part 2); other screens call these names.
func _refresh_province_panel() -> void:
	if province_drawer != null:
		province_drawer.call("refresh_province")

func _refresh_sea_panel() -> void:
	if province_drawer != null:
		province_drawer.call("refresh_sea")

func _open_market_panel(market_idx: int) -> void:
	if market_ui != null:
		market_ui.call("open_market", market_idx)

func _refresh_market_panel() -> void:
	if market_ui != null:
		market_ui.call("refresh")

func _clear_selection() -> void:
	_call_bridge("clearSelection")
	map_material.set_shader_parameter("selected", 0)
	map_material.set_shader_parameter("selected_sea", 0)
	province_panel.visible = false
	sea_panel.visible = false
	selection_label.text = "Click a province to inspect"
	_refresh_play_as_button()

# MARK: - Camera & Input (matches App/Shared/Map/MapCanvasView.swift)

func _fit_zoom() -> float:
	if size.x <= 0.0 or size.y <= 0.0:
		return 0.3
	return minf(size.x / map_size.x, size.y / map_size.y)

# Zoomed all the way out, the map still fills the screen: no empty space
# past its edges (owner, 2 Dec 2026).
func _cover_zoom() -> float:
	if size.x <= 0.0 or size.y <= 0.0:
		return 0.3
	return maxf(size.x / map_size.x, size.y / map_size.y)

func _min_zoom() -> float:
	return _cover_zoom()

func _max_zoom() -> float:
	return 8.0 * MapScale.k

func _reset_to_start_camera() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var fit := _fit_zoom()
	zoom = minf(fit * 3.0, _max_zoom())
	var focus: Vector2 = _call_bridge("getFocusPoint", [41.0, 29.0], Vector2(2592.0, 1464.0))
	var x := size.x * 0.5 - focus.x * zoom
	var y := size.y * 0.5 - focus.y * zoom
	offset = _clamped_offset(Vector2(x, y), zoom)
	view_pitch = _target_pitch()
	_sync_camera_uniforms()

func _show_whole_map() -> void:
	zoom = _min_zoom()
	offset = _clamped_offset(Vector2.ZERO, zoom)
	view_pitch = _target_pitch()
	_sync_camera_uniforms()

# Jump the camera to a map point at a zoom, with the tilt already settled
# (screenshots and "go to" buttons).
# Phase 20.9: a click on a merged army or fleet badge (zoomed out) zooms in
# on those armies or fleets, where each has its own badge again.
func _zoom_into_merged_badge(layer: Control, screen_pos: Vector2) -> bool:
	if layer == null or not layer.has_method("merged_center_at"):
		return false
	var c: Vector2 = layer.call("merged_center_at", screen_pos)
	if c.x < 0.0:
		return false
	focus_map_point(c, maxf(zoom, 1.25 / MapScale.k))
	return true

func focus_map_point(map_pt: Vector2, new_zoom: float) -> void:
	zoom = clampf(new_zoom, _min_zoom(), _max_zoom())
	offset = _clamped_offset(Vector2(size.x * 0.5 - map_pt.x * zoom, size.y * 0.5 - map_pt.y * zoom), zoom)
	view_pitch = _target_pitch()
	_sync_camera_uniforms()

func _clamped_offset(o: Vector2, z: float) -> Vector2:
	var w := map_size.x * z
	var h := map_size.y * z
	var margin := 0.0
	var x := o.x
	var y := o.y
	if w <= size.x:
		x = (size.x - w) * 0.5
	else:
		x = minf(maxf(x, size.x - w - margin), margin)
	if h <= size.y:
		y = (size.y - h) * 0.5
	else:
		y = minf(maxf(y, size.y - h - margin), margin)
	return Vector2(x, y)

func _zoom_by(factor: float, anchor: Vector2) -> void:
	if zoom <= 0.0:
		return
	var new_zoom := clampf(zoom * factor, _min_zoom(), _max_zoom())
	var ratio := new_zoom / zoom
	var new_offset := Vector2(
		anchor.x - (anchor.x - offset.x) * ratio,
		anchor.y - (anchor.y - offset.y) * ratio
	)
	var before: Vector2 = screen_to_map(anchor)
	zoom = new_zoom
	offset = _clamped_offset(new_offset, new_zoom)
	_sync_camera_uniforms()
	# With the camera tilted, keep the map point under the cursor in place.
	if view_pitch < 89.9:
		var after: Vector2 = screen_to_map(anchor)
		offset = _clamped_offset(offset + (after - before) * zoom, zoom)
		_sync_camera_uniforms()

# Tilt for the current zoom (straight down when zoomed out).
func _target_pitch() -> float:
	return float(MapProjectorScript.pitch_for_zoom(zoom, _fit_zoom(), _max_zoom()))

# Screen point -> map pixel, through the 3D camera and the terrain.
func screen_to_map(screen_pos: Vector2) -> Vector2:
	if zoom <= 0.0:
		return Vector2.ZERO
	return projector.call("to_map", screen_pos)

# Map pixel -> screen point, standing on the terrain.
func map_to_screen(map_pt: Vector2) -> Vector2:
	return projector.call("to_screen", map_pt)


# Phase 27 Part 4: helpers used by CustomNationPanel.gd
func map_pixel_to_screen(map_px: Vector2) -> Vector2:
	return map_to_screen(map_px)


func set_outliner_hidden_for_designer(hide_it: bool) -> void:
	if outliner != null:
		outliner.visible = not hide_it


func _set_map_mode_by_key(mode_key: String) -> void:
	_select_map_mode(mode_key)


func on_custom_nation_started(_tag: String) -> void:
	nation_picker_panel.visible = false
	_after_world_replaced()
	_close_top_left_windows("")
	_refresh_top_bar()


func _populate_picker_designs_menu(menu_btn: MenuButton) -> void:
	var pop := menu_btn.get_popup()
	pop.clear()
	var saved: Array = _call_bridge("listSavedCustomNationDesigns", [], [])
	for i in range(saved.size()):
		var entry: Dictionary = saved[i]
		var djson := str(entry.get("designJson", "{}"))
		var ev: Dictionary = _call_bridge("evaluateCustomNationDesign", [djson], {})
		var pts := int(ev.get("totalPoints", 0))
		var ach := bool(ev.get("isAchievementEligible", false))
		var label := "%s   %d pts%s" % [str(entry.get("name", "Design")), pts, " ★" if ach else ""]
		pop.add_item(label, i)
		pop.set_item_metadata(i, djson)
	pop.add_separator()
	var imp_id := saved.size() + 100
	pop.add_item("Import .geznation file…", imp_id)
	pop.id_pressed.connect(func(id: int) -> void:
		nation_picker_panel.visible = false
		if custom_nation_ui == null:
			return
		if id == imp_id:
			custom_nation_ui.call("open_designer", {}, false)
			custom_nation_ui.call("select_tab", "budget")
		else:
			var idx := pop.get_item_index(id)
			var raw := str(pop.get_item_metadata(idx))
			var parsed: Variant = JSON.parse_string(raw)
			custom_nation_ui.call("open_designer", parsed if (parsed is Dictionary) else {}, false)
	)

## The tilted camera sees more of the map's far side than the flat
## clamp in _clamped_offset expects, so the view could drift past the
## map's edge. Measure where the screen's corners land on the ground and
## slide the view back inside the map (a couple of passes, as the tilt
## is not linear).
func _keep_view_on_map() -> void:
	if zoom <= 0.0 or size.x <= 0.0:
		return
	for _pass in range(3):
		var tl: Vector2 = projector.call("to_map_flat", Vector2(0.0, 0.0), 0.0)
		var tr: Vector2 = projector.call("to_map_flat", Vector2(size.x, 0.0), 0.0)
		var bl: Vector2 = projector.call("to_map_flat", Vector2(0.0, size.y), 0.0)
		var br: Vector2 = projector.call("to_map_flat", Vector2(size.x, size.y), 0.0)
		var left := minf(tl.x, bl.x)
		var right := maxf(tr.x, br.x)
		var top := minf(tl.y, tr.y)
		var bottom := maxf(bl.y, br.y)
		var shift := Vector2.ZERO
		if right - left >= map_size.x:
			shift.x = (map_size.x - (left + right)) * 0.5
		elif left < 0.0:
			shift.x = -left
		elif right > map_size.x:
			shift.x = map_size.x - right
		if bottom - top >= map_size.y:
			shift.y = (map_size.y - (top + bottom)) * 0.5
		elif top < 0.0:
			shift.y = -top
		elif bottom > map_size.y:
			shift.y = map_size.y - bottom
		if shift.length() < 0.5:
			return
		offset -= shift * zoom
		projector.call("update", size, zoom, offset, view_pitch)

func _sync_camera_uniforms() -> void:
	if map_material == null:
		return
	var look_zoom := MapScale.look(zoom)
	map_material.set_shader_parameter("zoom", look_zoom)
	projector.call("update", size, zoom, offset, view_pitch)
	_keep_view_on_map()
	map3d.call("apply_projector", projector)
	if map_models != null:
		map_models.call("update_zoom", zoom)
	var cam_rev: int = int(projector.get("revision"))
	var default_tint := clampf(0.72 - 0.2 * look_zoom, 0.38, 0.66)
	var tint: float = float(_call_bridge("getTintForZoom", [look_zoom], default_tint))
	map_material.set_shader_parameter("tint", tint)
	# Phase 20 part 8: the painted-chart look fades in as the map is zoomed out
	var chart_k := smoothstep(0.0, 1.0, clampf((0.78 - look_zoom) / 0.32, 0.0, 1.0))
	map_material.set_shader_parameter("chart", chart_k)
	if chart_layer != null:
		chart_layer.call("update_view", chart_k, projector)

	if bridge != null and zoom > 0.0:
		var center_map_x := int(round((size.x * 0.5 - offset.x) / zoom))
		var center_map_y := int(round((size.y * 0.5 - offset.y) / zoom))
		var amb_v: Variant = _call_bridge("getAmbienceContext", [center_map_x, center_map_y, look_zoom], {})
		if amb_v is Dictionary:
			var amb: Dictionary = amb_v
			var a := _audio()
			if a != null:
				a.call("update_ambience_weights",
					float(amb.get("seaWeight", 0.0)),
					float(amb.get("windWeight", 0.45)),
					float(amb.get("cityWeight", 0.0)))
	if icons_layer != null:
		icons_layer.call("update_camera", zoom, offset, projector, cam_rev)
	if labels_layer != null:
		labels_layer.call("update_camera", zoom, offset, projector, cam_rev)
	if armies_layer != null:
		armies_layer.call("update_camera", zoom, offset, projector, cam_rev)
	if fleets_layer != null:
		fleets_layer.call("update_camera", zoom, offset, projector, cam_rev)
	if routes_layer != null:
		routes_layer.call("update_camera", zoom, offset, projector, cam_rev)
	if faith_layer != null:
		faith_layer.call("update_camera", zoom, offset, projector, cam_rev)
	if calamity_layer != null:
		calamity_layer.call("update_camera", zoom, offset, projector, cam_rev)
	if tech_layer != null:
		tech_layer.call("update_camera", zoom, offset, projector, cam_rev)

func _on_viewport_resized() -> void:
	if zoom <= 0.0:
		_reset_to_start_camera()
	else:
		offset = _clamped_offset(offset, zoom)
		_sync_camera_uniforms()

func _unhandled_input(event: InputEvent) -> void:
	if title_screens != null and title_screens.visible:
		# main menu or loading screen: only Esc (back to the game) works
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE \
				and bool(title_screens.call("is_menu_open")):
			title_screens.call("hide_screens")
			get_viewport().set_input_as_handled()
		return
	if (battle_view != null and battle_view.visible) or (battle_choice_panel != null and battle_choice_panel.visible):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_QUOTELEFT:
			if console_ui != null:
				console_ui.call("toggle_console")
				get_viewport().set_input_as_handled()
				return
		if event.keycode == KEY_ESCAPE:
			if console_ui != null and bool(console_ui.call("is_open")):
				console_ui.call("close_console")
				get_viewport().set_input_as_handled()
				return
			if int(_call_bridge("getMoveModeArmyId", [], -1)) >= 0:
				_call_bridge("setMoveModeForArmy", [-1], false)
				_after_army_action()
			elif int(_call_bridge("getMoveModeFleetId", [], -1)) >= 0:
				_call_bridge("setMoveModeForFleet", [-1], false)
				_after_fleet_action()
			else:
				_toggle_game_menu()
			get_viewport().set_input_as_handled()
			return

		if _is_text_input_focused():
			return

		match event.keycode:
			KEY_SPACE:
				_on_pause_pressed()
				get_viewport().set_input_as_handled()
			KEY_1:
				_on_speed_selected(1)
				get_viewport().set_input_as_handled()
			KEY_2:
				_on_speed_selected(2)
				get_viewport().set_input_as_handled()
			KEY_3:
				_on_speed_selected(3)
				get_viewport().set_input_as_handled()
			KEY_4:
				_on_speed_selected(4)
				get_viewport().set_input_as_handled()
			KEY_5:
				_on_speed_selected(5)
				get_viewport().set_input_as_handled()
			KEY_EQUAL, KEY_KP_ADD:
				_zoom_by(1.25, size * 0.5)
				get_viewport().set_input_as_handled()
			KEY_MINUS, KEY_KP_SUBTRACT:
				_zoom_by(1.0 / 1.25, size * 0.5)
				get_viewport().set_input_as_handled()
			KEY_F:
				_show_whole_map()
				get_viewport().set_input_as_handled()
			KEY_Q:
				_select_map_mode("political")
				get_viewport().set_input_as_handled()
			KEY_O:
				_select_map_mode("diplomatic")
				get_viewport().set_input_as_handled()
			KEY_W:
				_select_map_mode("states")
				get_viewport().set_input_as_handled()
			KEY_E:
				_select_map_mode("terrain")
				get_viewport().set_input_as_handled()
			KEY_R:
				_select_map_mode("religion")
				get_viewport().set_input_as_handled()
			KEY_T:
				_select_map_mode("culture")
				get_viewport().set_input_as_handled()
			KEY_Y:
				_select_map_mode("development")
				get_viewport().set_input_as_handled()
			KEY_U:
				_select_map_mode("goods")
				get_viewport().set_input_as_handled()
			KEY_I:
				_select_map_mode("markets")
				get_viewport().set_input_as_handled()
			KEY_P:
				_select_map_mode("plague")
				get_viewport().set_input_as_handled()
			KEY_L:
				_select_map_mode("unrest")
				get_viewport().set_input_as_handled()
			KEY_K:
				_select_map_mode("institutions")
				get_viewport().set_input_as_handled()
		return

	# macOS trackpad two-finger scroll pan
	if event is InputEventPanGesture:
		offset = _clamped_offset(offset - event.delta * 18.0, zoom)
		_sync_camera_uniforms()
		get_viewport().set_input_as_handled()
		return

	# macOS trackpad pinch-to-zoom
	if event is InputEventMagnifyGesture:
		_zoom_by(event.factor, get_viewport().get_mouse_position())
		get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_zoom_by(1.12, event.position)
			get_viewport().set_input_as_handled()
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_zoom_by(1.0 / 1.12, event.position)
			get_viewport().set_input_as_handled()
			return
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			if custom_nation_ui != null and bool(custom_nation_ui.call("is_designer_open")) and zoom > 0.0:
				var c_map: Vector2 = screen_to_map(event.position)
				custom_nation_ui.call("handle_map_click", int(floor(c_map.x)), int(floor(c_map.y)), true)
				get_viewport().set_input_as_handled()
				return
			var sel_army: int = int(_call_bridge("getSelectedArmyId", [], -1))
			if sel_army >= 0 and zoom > 0.0:
				var r_map: Vector2 = screen_to_map(event.position)
				var r_map_x := int(floor(r_map.x))
				var r_map_y := int(floor(r_map.y))
				if bool(_call_bridge("orderArmyMoveAt", [sel_army, r_map_x, r_map_y], false)):
					play_sfx("march_boots")
					_after_army_action()
				get_viewport().set_input_as_handled()
				return
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				is_pointer_down = true
				is_dragging = false
				pointer_down_pos = event.position
				drag_start_offset = offset
			else:
				if is_pointer_down and not is_dragging:
					_handle_map_click(event.position)
				is_pointer_down = false
				is_dragging = false
			get_viewport().set_input_as_handled()
			return

	if event is InputEventMouseMotion:
		if is_pointer_down:
			var delta_pos: Vector2 = event.position - pointer_down_pos
			if not is_dragging and delta_pos.length() >= 3.0:
				is_dragging = true
			if is_dragging:
				offset = _clamped_offset(drag_start_offset + delta_pos, zoom)
				_sync_camera_uniforms()
			var t_drag := _tip()
			if t_drag != null:
				t_drag.call("clear_canvas_tip", "map_unit")
			_hover_map_army_id = -1
			get_viewport().set_input_as_handled()
		elif custom_nation_ui != null and bool(custom_nation_ui.call("is_designer_open")) and zoom > 0.0:
			var h_map: Vector2 = screen_to_map(event.position)
			custom_nation_ui.call("handle_map_hover", int(floor(h_map.x)), int(floor(h_map.y)), event.position)
		elif not nation_picker_panel.visible and armies_layer != null and bridge != null:
			var t := _tip()
			if t != null:
				var hit_army: int = int(armies_layer.call("pick_army_at", event.position))
				if hit_army >= 0:
					if hit_army != _hover_map_army_id:
						_hover_map_army_id = hit_army
						var morale_d: Variant = _call_bridge("getArmyMoraleBreakdown", [hit_army], {})
						if morale_d is Dictionary and bool((morale_d as Dictionary).get("valid", false)):
							t.call("set_canvas_tip", "map_unit", morale_d)
				elif _hover_map_army_id >= 0:
					_hover_map_army_id = -1
					t.call("clear_canvas_tip", "map_unit")

func _handle_map_click(screen_pos: Vector2) -> void:
	if bridge == null or zoom <= 0.0:
		return
	var click_map: Vector2 = screen_to_map(screen_pos)
	var map_x := int(floor(click_map.x))
	var map_y := int(floor(click_map.y))

	if custom_nation_ui != null and bool(custom_nation_ui.call("is_designer_open")):
		custom_nation_ui.call("handle_map_click", map_x, map_y, false)
		return

	# 1. If an army or fleet is in Move target-picking mode, clicking a province/sea orders a move there.
	var move_army_id: int = int(_call_bridge("getMoveModeArmyId", [], -1))
	if move_army_id >= 0:
		if bool(_call_bridge("orderArmyMoveAt", [move_army_id, map_x, map_y], false)):
			play_sfx("march_boots")
		_call_bridge("setMoveModeForArmy", [-1], false)
		_after_army_action()
		return
	var move_fleet_id: int = int(_call_bridge("getMoveModeFleetId", [], -1))
	if move_fleet_id >= 0:
		_call_bridge("orderFleetMoveAt", [move_fleet_id, map_x, map_y], false)
		_call_bridge("setMoveModeForFleet", [-1], false)
		_after_fleet_action()
		return

	# 2. Check if the click hit an army or fleet counter on the map.
	if not nation_picker_panel.visible and armies_layer != null:
		var hit_army: int = int(armies_layer.call("pick_army_at", screen_pos))
		if hit_army >= 0 and _zoom_into_merged_badge(armies_layer, screen_pos):
			return
		if hit_army >= 0:
			_call_bridge("clearSelectedFleet", [])
			_call_bridge("selectArmy", [hit_army], false)
			_after_army_action()
			return
	if not nation_picker_panel.visible and fleets_layer != null:
		var hit_fleet: int = int(fleets_layer.call("pick_fleet_at", screen_pos))
		if hit_fleet >= 0 and _zoom_into_merged_badge(fleets_layer, screen_pos):
			return
		if hit_fleet >= 0:
			_call_bridge("clearSelectedArmy", [])
			_call_bridge("selectFleet", [hit_fleet], false)
			_after_fleet_action()
			return

	var sel_id: int = int(_call_bridge("selectAt", [map_x, map_y], 0))
	var sel_sea: int = int(_call_bridge("getSelectedSeaValue", [], 0))
	map_material.set_shader_parameter("selected", sel_id)
	map_material.set_shader_parameter("selected_sea", sel_sea)
	var summary: String = str(_call_bridge("getProvinceSummaryAt", [map_x, map_y], ""))
	selection_label.text = summary if not summary.is_empty() else "Deep Sea"
	_refresh_play_as_button()

	# Phase 19: in the multiplayer lobby, clicking a country picks it.
	if mp_ui != null and bool(mp_ui.call("lobby_open")) and sel_id >= 2:
		var lobby_tag: String = str(_call_bridge("getSelectedProvinceOwnerTag", [], ""))
		mp_ui.call("pick_country", lobby_tag)
		return

	# If Nation Picker is open, clicking any country on the map selects it in the Nation Picker.
	if nation_picker_panel.visible and sel_id >= 2:
		var clicked_tag: String = str(_call_bridge("getSelectedProvinceOwnerTag", [], ""))
		if not clicked_tag.is_empty():
			_select_picker_country(clicked_tag, false)
		return

	if sel_id >= 2:
		prov_show_build = false
		prov_show_shipbuild = false
		# Owner, 5 Dec 2026: close up, a click opens only the province window.
		# Zoomed out (once the big country names show), a click opens that
		# country's diplomacy, or your own Realm window for your own land.
		if _is_far_zoom():
			var pd_v: Variant = _call_bridge("getSelectedProvinceDetails", [false], {})
			var pd: Dictionary = pd_v if pd_v is Dictionary else {}
			var owner_idx := int(pd.get("ownerIndex", -1))
			if bool(pd.get("isForeignOwner", false)) and owner_idx >= 0:
				province_panel.visible = false
				_open_diplomacy_with(owner_idx)
				return
			if bool(pd.get("isPlayerOwned", false)):
				province_panel.visible = false
				if gov_ui != null and not bool(gov_ui.call("is_open")):
					_toggle_government_window()
				return
		_refresh_province_panel()
	elif sel_sea > 0:
		_refresh_sea_panel()
	else:
		province_panel.visible = false
		sea_panel.visible = false

## True once the map is zoomed out far enough to show big country names
## instead of province names (same test as MapLabelsLayer).
func _is_far_zoom() -> bool:
	return MapScale.look(zoom) < 1.1

func _refresh_play_as_button() -> void:
	if bridge == null or play_as_btn == null:
		return
	# Owner, 5 Dec 2026: no "Play as …" once a game is running; you pick
	# your country in the nation picker before the game starts.
	play_as_btn.visible = false

func _on_play_as_pressed() -> void:
	var switched: bool = bool(_call_bridge("playAsSelectedOwner", [], false))
	if switched:
		_refresh_styles_and_country_labels()
		_refresh_top_bar()
		_refresh_play_as_button()
		_refresh_armies()
		_refresh_fleets(true)
		_after_economy_action()

func _on_console_command_executed() -> void:
	_refresh_styles_and_country_labels()
	_refresh_top_bar()
	_refresh_play_as_button()
	_refresh_armies()
	_refresh_fleets(true)
	_after_economy_action()

func _on_pause_pressed() -> void:
	_call_bridge("togglePause")
	_refresh_top_bar()

func _on_speed_selected(spd: int) -> void:
	_call_bridge("setSpeed", [spd])
	_refresh_top_bar()

func _close_top_left_windows(except_key: String = "") -> void:
	if except_key != "great_powers" and great_powers_ui != null:
		great_powers_ui.visible = false
	if except_key != "plots" and plots_ui != null:
		plots_ui.visible = false
	if except_key != "missions" and missions_ui != null:
		missions_ui.visible = false
		if missions_btn != null:
			GezStyle.set_medallion_on(missions_btn, false)
	if except_key != "budget" and budget_ui != null:
		budget_ui.call("close_window")
	if except_key != "trade" and trade_ui != null:
		trade_ui.call("close_window")
	if except_key != "court" and court_ui != null:
		court_ui.call("close_window")
	if except_key != "government" and gov_ui != null:
		gov_ui.call("close_window")
	if except_key != "religion" and religion_ui != null:
		religion_ui.call("close_window")
	if except_key != "rebels" and rebels_ui != null:
		rebels_ui.call("close_window")
	if except_key != "tech" and tech_ui != null:
		tech_ui.call("close_window")
	if except_key != "chronicle" and chronicle_ui != null:
		chronicle_ui.call("close_window")
	if except_key != "imperial_diet" and imperial_diet_ui != null:
		imperial_diet_ui.call("close_window")
	if except_key != "formables" and formables_ui != null:
		formables_ui.call("close_window")
	if except_key != "shogunate" and shogunate_ui != null:
		shogunate_ui.call("close_window")
	if except_key != "mandate" and mandate_ui != null:
		mandate_ui.call("close_window")
	if except_key != "sejm" and sejm_ui != null:
		sejm_ui.call("close_window")
	if except_key != "kurultai" and kurultai_ui != null:
		kurultai_ui.call("close_window")
	if except_key != "mandala" and mandala_ui != null:
		mandala_ui.call("close_window")
	if except_key != "ledger" and ledger_ui != null:
		ledger_ui.call("close_window")
	if except_key != "timelapse" and timelapse_ui != null:
		timelapse_ui.call("close_window")
	if except_key != "diplomacy" and diplomacy_ui != null:
		diplomacy_ui.call("close_window")
	if except_key != "wars" and wars_ui != null:
		wars_ui.call("close_window")
	if except_key != "armies" and army_ui != null:
		var aw: Variant = army_ui.get("armies_window_panel")
		if aw is Control:
			(aw as Control).visible = false
	if except_key != "fleets" and fleet_ui != null:
		var fw: Variant = fleet_ui.get("fleets_window_panel")
		if fw is Control:
			(fw as Control).visible = false

func _toggle_budget_window() -> void:
	if budget_ui == null:
		return
	var opening: bool = not bool(budget_ui.call("is_open"))
	if opening:
		_close_top_left_windows("budget")
	budget_ui.call("toggle_window")

# ---------- one Economy window (owner's pick B, 5 Dec 2026) ----------
# The Budget and Trade windows share one tab row, so they act as one
# Economy window: Budget | Trade Routes | Markets | Loans.
func economy_tabs(active: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	for spec in [["budget", "Budget"], ["trade", "Trade Routes"], ["markets", "Markets"], ["loans", "Loans"]]:
		var b := Button.new()
		b.theme_type_variation = "Tab"
		b.toggle_mode = true
		b.text = str(spec[1])
		b.button_pressed = spec[0] == active
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var key: String = spec[0]
		b.pressed.connect(func() -> void:
			b.set_pressed_no_signal(key == active)
			_open_economy_tab(key))
		row.add_child(b)
	return row

func _open_economy_tab(key: String) -> void:
	match key:
		"budget", "loans":
			if not _window_open(budget_ui, "budget_panel"):
				_toggle_budget_window()
			if key == "loans" and budget_ui != null and budget_ui.has_method("show_loans"):
				budget_ui.call("show_loans")
		"trade":
			if not _window_open(trade_ui, "trade_panel"):
				_toggle_trade_window()
		"markets":
			_select_map_mode("markets")
			if not _window_open(trade_ui, "trade_panel"):
				_toggle_trade_window()
	call_deferred("_sync_side_bar")

func _toggle_trade_window() -> void:
	if trade_ui == null:
		return
	var opening: bool = not bool(trade_ui.call("is_open"))
	if opening:
		_close_top_left_windows("trade")
	trade_ui.call("toggle_window")

func _toggle_court_window() -> void:
	if court_ui == null:
		return
	var opening: bool = not bool(court_ui.call("is_open"))
	if opening:
		_close_top_left_windows("court")
	court_ui.call("toggle_window")

func _toggle_government_window() -> void:
	if gov_ui == null:
		return
	var opening: bool = not bool(gov_ui.call("is_open"))
	if opening:
		_close_top_left_windows("government")
	gov_ui.call("toggle_window")

func _toggle_religion_window() -> void:
	if religion_ui == null:
		return
	var opening: bool = not bool(religion_ui.call("is_open"))
	if opening:
		_close_top_left_windows("religion")
	religion_ui.call("toggle_window")

func _toggle_rebels_window() -> void:
	if rebels_ui == null:
		return
	var opening: bool = not bool(rebels_ui.call("is_open"))
	if opening:
		_close_top_left_windows("rebels")
	rebels_ui.call("toggle_window")

func _open_rebels_window() -> void:
	if rebels_ui == null:
		return
	_close_top_left_windows("rebels")
	rebels_ui.call("open_window")

func _toggle_tech_window() -> void:
	if tech_ui == null:
		return
	var opening: bool = not bool(tech_ui.call("is_open"))
	if opening:
		_close_top_left_windows("tech")
	tech_ui.call("toggle_window")

func _open_tech_window() -> void:
	if tech_ui == null:
		return
	_close_top_left_windows("tech")
	tech_ui.call("open_window")

func _toggle_chronicle_window() -> void:
	if chronicle_ui == null:
		return
	var opening: bool = not bool(chronicle_ui.call("is_open"))
	if opening:
		_close_top_left_windows("chronicle")
	chronicle_ui.call("toggle_window")

func _toggle_imperial_diet_window() -> void:
	if imperial_diet_ui == null:
		return
	var opening: bool = not bool(imperial_diet_ui.call("is_open"))
	if opening:
		_close_top_left_windows("imperial_diet")
	imperial_diet_ui.call("toggle_window")

func _toggle_formables_window() -> void:
	if formables_ui == null:
		return
	var opening: bool = not bool(formables_ui.call("is_open"))
	if opening:
		_close_top_left_windows("formables")
	formables_ui.call("toggle_window")

func _toggle_shogunate_window() -> void:
	if shogunate_ui == null:
		return
	var opening: bool = not bool(shogunate_ui.call("is_open"))
	if opening:
		_close_top_left_windows("shogunate")
	shogunate_ui.call("toggle_window")

func _toggle_mandate_window() -> void:
	if mandate_ui == null:
		return
	var opening: bool = not bool(mandate_ui.call("is_open"))
	if opening:
		_close_top_left_windows("mandate")
	mandate_ui.call("toggle_window")

func _toggle_sejm_window() -> void:
	if sejm_ui == null:
		return
	var opening: bool = not bool(sejm_ui.call("is_open"))
	if opening:
		_close_top_left_windows("sejm")
	sejm_ui.call("toggle_window")

func _toggle_kurultai_window() -> void:
	if kurultai_ui == null:
		return
	var opening: bool = not bool(kurultai_ui.call("is_open"))
	if opening:
		_close_top_left_windows("kurultai")
	kurultai_ui.call("toggle_window")

func _toggle_mandala_window() -> void:
	if mandala_ui == null:
		return
	var opening: bool = not bool(mandala_ui.call("is_open"))
	if opening:
		_close_top_left_windows("mandala")
	mandala_ui.call("toggle_window")

func _toggle_ledger_window() -> void:
	if ledger_ui == null:
		return
	var opening: bool = not bool(ledger_ui.call("is_open"))
	if opening:
		_close_top_left_windows("ledger")
	ledger_ui.call("toggle_window")

func _toggle_timelapse_window() -> void:
	if timelapse_ui == null:
		return
	var opening: bool = not bool(timelapse_ui.call("is_open"))
	if opening:
		_close_top_left_windows("timelapse")
	timelapse_ui.call("toggle_window")

func _toggle_great_powers_window() -> void:
	if great_powers_ui == null:
		return
	var opening: bool = not bool(great_powers_ui.call("is_open"))
	if opening:
		_close_top_left_windows("great_powers")
	great_powers_ui.call("toggle_window", 0)

func _toggle_ages_window() -> void:
	if great_powers_ui == null:
		return
	var opening: bool = not bool(great_powers_ui.call("is_open"))
	if opening:
		_close_top_left_windows("great_powers")
	great_powers_ui.call("toggle_window", 1)

func _toggle_plots_window() -> void:
	if plots_ui == null:
		return
	var opening: bool = not bool(plots_ui.call("is_open"))
	if opening:
		_close_top_left_windows("plots")
	plots_ui.call("toggle_window")

func _open_plots_for_character(char_idx: int, country_idx: int, default_kind: String = "murder") -> void:
	if plots_ui == null:
		return
	_close_top_left_windows("plots")
	plots_ui.call("open_start_plot_for", char_idx, country_idx, default_kind)

func _open_spies_window(focus_country_idx: int = -1) -> void:
	if plots_ui == null:
		return
	_close_top_left_windows("plots")
	plots_ui.call("open_spies_tab", focus_country_idx)

func _refresh_age_pill() -> void:
	if bridge == null or age_pill_btn == null:
		return
	var d: Variant = _call_bridge("getGreatPowersAndAgesData", [], {})
	if typeof(d) != TYPE_DICTIONARY or not bool(d.get("ready", false)):
		return
	var age_d: Dictionary = d.get("age", {})
	var name_s := str(age_d.get("name", "Age of Discovery")).to_upper()
	var can_buy := bool(age_d.get("canBuyAnyBonus", false))
	var label_s := "%s ★" % name_s if can_buy else name_s
	if label_s != _last_age_pill_str:
		_last_age_pill_str = label_s
		age_pill_btn.text = label_s

func _toggle_missions_window() -> void:
	if missions_ui == null:
		return
	var opening: bool = not missions_ui.visible
	if opening:
		_close_top_left_windows("missions")
		missions_ui.call("open_panel")
	else:
		missions_ui.visible = false
	if missions_btn != null:
		GezStyle.set_medallion_on(missions_btn, opening)

func _on_missions_closed() -> void:
	if missions_btn != null:
		GezStyle.set_medallion_on(missions_btn, false)

func _refresh_missions_badge() -> void:
	if bridge == null or missions_btn == null:
		return
	var raw: Variant = _call_bridge("getMissionTreeData", [], {})
	if not (raw is Dictionary):
		return
	var d: Dictionary = raw
	var ready_c: int = int(d.get("readyCount", 0))
	var done_c: int = int(d.get("doneCount", 0))
	var total_c: int = int(d.get("totalCount", 0))
	if missions_glow != null:
		missions_glow.visible = ready_c > 0
	if missions_badge != null and missions_badge_label != null:
		missions_badge.visible = ready_c > 0
		missions_badge_label.text = str(ready_c)
	var tip_title := "Missions — %d ready" % ready_c if ready_c > 0 else "Missions — %d of %d done" % [done_c, total_c]
	bind_tip(missions_btn, tip_title, "Open your country's branching mission tree.")

# Markers for the Plague, Unrest and Institutions map modes (called with the faith overlay).
func _refresh_calamity_overlay() -> void:
	if calamity_layer != null and bridge != null:
		if current_map_mode == "plague" or current_map_mode == "unrest":
			var data_v: Variant = _call_bridge("getCalamityOverlayData", [], {})
			var data: Dictionary = data_v if data_v is Dictionary else {}
			calamity_layer.call("set_overlay_data", current_map_mode, data)
			calamity_layer.call("update_camera", zoom, offset, projector, int(projector.get("revision")))
		else:
			calamity_layer.call("set_overlay_data", current_map_mode, {})
	if tech_layer != null and bridge != null:
		if current_map_mode == "institutions":
			var td_v: Variant = _call_bridge("getTechOverlayData", [], {})
			var td: Dictionary = td_v if td_v is Dictionary else {}
			tech_layer.call("set_overlay_data", current_map_mode, td)
			tech_layer.call("update_camera", zoom, offset, projector, int(projector.get("revision")))
		else:
			tech_layer.call("set_overlay_data", current_map_mode, {})

func _refresh_faith_overlay() -> void:
	_refresh_calamity_overlay()
	if faith_layer == null or bridge == null:
		return
	if current_map_mode == "religion" or current_map_mode == "culture":
		var data_v: Variant = _call_bridge("getFaithOverlayData", [], {})
		var data: Dictionary = data_v if data_v is Dictionary else {}
		faith_layer.call("set_overlay_data", current_map_mode, data)
		faith_layer.call("update_camera", zoom, offset, projector, int(projector.get("revision")))
	else:
		faith_layer.call("set_overlay_data", current_map_mode, {})

func _toggle_diplomacy_window() -> void:
	if diplomacy_ui == null:
		return
	var opening: bool = not bool(diplomacy_ui.call("is_open"))
	if opening:
		_close_top_left_windows("diplomacy")
	diplomacy_ui.call("toggle_window")

func _toggle_wars_window() -> void:
	if wars_ui == null:
		return
	var opening: bool = not bool(wars_ui.call("is_open"))
	if opening:
		_close_top_left_windows("wars")
	wars_ui.call("toggle_window")

func _open_diplomacy_with(country_idx: int = -1) -> void:
	if diplomacy_ui == null:
		return
	_close_top_left_windows("diplomacy")
	diplomacy_ui.call("open_with_country", country_idx)

func _open_wars_and_peace(war_id: String = "") -> void:
	if wars_ui == null:
		return
	_close_top_left_windows("wars")
	wars_ui.call("open_wars_window")
	if not war_id.is_empty():
		wars_ui.call("open_peace_for_war", war_id)

# Phase 20 part 5: glowing medallions centred under the top bar (AlertsRow.gd).
func _build_alerts_bar() -> void:
	alerts_row = AlertsRowScript.new()
	alerts_row.call("setup", self)
	add_child(alerts_row)
	# AlertsRow places itself over the open map (owner's pick A, 2 Dec 2026)
	alerts_row.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE)
	alerts_row.position = Vector2(get_viewport_rect().size.x * 0.5, MENU_TABS_TOP + MENU_TABS_H + 4.0)

func _refresh_alerts_bar() -> void:
	if alerts_row == null or bridge == null:
		return
	var alerts: Array = _call_bridge("getActiveAlerts", [], [])
	alerts_row.call("show_alerts", alerts)
	_layout_recent_events_bar()

func _build_recent_events_bar() -> void:
	recent_events_panel = PanelContainer.new()
	recent_events_panel.name = "RecentEventsPanel"
	recent_events_panel.position = Vector2(12.0, 88.0)
	recent_events_panel.custom_minimum_size = Vector2(360.0, 0.0)
	var st := _make_panel_style(Color(0.12, 0.10, 0.08, 0.90))
	st.content_margin_left = 8.0
	st.content_margin_right = 8.0
	st.content_margin_top = 4.0
	st.content_margin_bottom = 4.0
	recent_events_panel.add_theme_stylebox_override("panel", st)
	recent_events_panel.visible = false
	windows_layer.add_child(recent_events_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	recent_events_panel.add_child(vbox)

	recent_events_toggle_btn = Button.new()
	recent_events_toggle_btn.text = "Recent Events"
	recent_events_toggle_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	recent_events_toggle_btn.modulate = Color(0.95, 0.86, 0.58)
	recent_events_toggle_btn.pressed.connect(func() -> void:
		recent_events_expanded = not recent_events_expanded
		_refresh_recent_events()
	)
	vbox.add_child(recent_events_toggle_btn)

	recent_events_list_box = VBoxContainer.new()
	recent_events_list_box.add_theme_constant_override("separation", 3)
	recent_events_list_box.visible = false
	vbox.add_child(recent_events_list_box)

func _layout_recent_events_bar() -> void:
	if recent_events_panel == null:
		return
	recent_events_panel.position = Vector2(12.0, 52.0)

func _refresh_recent_events() -> void:
	if recent_events_panel == null or recent_events_list_box == null or bridge == null:
		return
	_clear_children(recent_events_list_box)
	var items: Array = _call_bridge("getRecentEvents", [], [])
	if items.is_empty():
		recent_events_panel.visible = false
		return
	recent_events_panel.visible = true
	_layout_recent_events_bar()
	var latest: Dictionary = items[0] if items[0] is Dictionary else {}
	var arrow := "v" if recent_events_expanded else ">"
	recent_events_toggle_btn.text = "%s Recent Events (%d): %s" % [
		arrow,
		items.size(),
		str(latest.get("title", ""))
	]
	recent_events_list_box.visible = recent_events_expanded
	if not recent_events_expanded:
		return
	for item_v in items:
		if not (item_v is Dictionary):
			continue
		var item: Dictionary = item_v
		var title_s: String = str(item.get("title", ""))
		var date_s: String = str(item.get("dateText", ""))
		var choice_s: String = str(item.get("chosenLabel", ""))
		var eff_s: String = str(item.get("effectSummary", ""))
		var row_lbl := _make_label("%s · %s (%s)" % [date_s, title_s, choice_s], Color(0.92, 0.87, 0.74), 11)
		row_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row_lbl.custom_minimum_size = Vector2(340.0, 0.0)
		recent_events_list_box.add_child(row_lbl)
		if not eff_s.is_empty():
			var eff_lbl := _make_label("   " + eff_s, Color(0.72, 0.82, 0.66), 10)
			eff_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			eff_lbl.custom_minimum_size = Vector2(340.0, 0.0)
			recent_events_list_box.add_child(eff_lbl)

func _open_event_popup() -> void:
	if event_popup != null:
		event_popup.call("open_pending_if_new", true)

func _sync_pause_on_events_ui() -> void:
	if menu_pause_events_check != null and bridge != null:
		var enabled: bool = bool(_call_bridge("getPauseOnEvents", [], true))
		menu_pause_events_check.set_pressed_no_signal(enabled)

func _on_event_resolved() -> void:
	_last_alerts_sig = "__init__"
	_last_recent_events_sig = "__init__"
	_refresh_top_bar()
	_refresh_recent_events()
	_refresh_styles_and_country_labels()
	_refresh_faith_overlay()
	if formables_ui != null:
		formables_ui.call("sync_medallion")
	if shogunate_ui != null:
		shogunate_ui.call("sync_medallion")
	if mandate_ui != null:
		mandate_ui.call("sync_medallion")
	if sejm_ui != null:
		sejm_ui.call("sync_medallion")
	if kurultai_ui != null:
		kurultai_ui.call("sync_medallion")
	if mandala_ui != null:
		mandala_ui.call("sync_medallion")
	_refresh_armies(true)
	_refresh_fleets(true)
	if province_panel.visible:
		_refresh_province_panel()
	if event_popup != null and bool(_call_bridge("hasPendingEvent", [], false)):
		event_popup.call("open_pending_if_new", false)
	if plot_judgement_modal != null:
		plot_judgement_modal.call("open_pending_if_new", false)
	if plots_ui != null and bool(plots_ui.call("is_open")):
		plots_ui.call("refresh", false)

func _on_alert_pressed(alert: Dictionary) -> void:
	var kind: String = str(alert.get("kind", ""))
	var p_idx: int = int(alert.get("provinceIndex", -1))
	var war_id: String = str(alert.get("warID", ""))
	match kind:
		"event":
			_open_event_popup()
		"plotSuspected":
			if plots_ui != null and not bool(plots_ui.call("is_open")):
				_toggle_plots_window()
			elif plots_ui != null:
				plots_ui.call("refresh", true)
		"plotDiscovered":
			if plot_judgement_modal != null:
				plot_judgement_modal.call("open_pending_if_new", true)
			if plots_ui != null and not bool(plots_ui.call("is_open")):
				_toggle_plots_window()
		"spySuspected", "spyCaught":
			_open_spies_window(-1)
		"peaceOffer":
			_open_wars_and_peace(war_id)
		"breach", "underSiege", "blockadedPort", "plague", "famine", "earthquake":
			if p_idx >= 0:
				_focus_and_select_province(p_idx)
		"rebels":
			if p_idx >= 0:
				_focus_and_select_province(p_idx)
			_open_rebels_window()
		"techLevel":
			_open_tech_window()
		"institution":
			if p_idx >= 0:
				_focus_and_select_province(p_idx)
			_open_tech_window()
		"navalBattle":
			var sz_idx: int = int(alert.get("seaZoneIndex", -1))
			if sz_idx >= 0 and zoom > 0.0:
				var fp_v: Variant = _call_bridge("getSeaZoneFocusPoint", [sz_idx], Vector2.ZERO)
				if fp_v is Vector2:
					var fp := fp_v as Vector2
					if fp != Vector2.ZERO:
						var x: float = size.x * 0.5 - fp.x * zoom
						var y: float = size.y * 0.5 - fp.y * zoom
						offset = _clamped_offset(Vector2(x, y), zoom)
						_sync_camera_uniforms()
			_open_wars_and_peace(war_id)
		"coalition":
			_open_diplomacy_with(-1)
		"lowStability", "disloyalEstate":
			_close_top_left_windows("government")
			if gov_ui != null:
				gov_ui.call("open_window")
		"refusingVassal":
			_close_top_left_windows("court")
			if court_ui != null:
				court_ui.call("open_window")
		"bankrupt", "highInflation":
			_close_top_left_windows("budget")
			if budget_ui != null:
				budget_ui.call("open_window")
		# Owner's picks (5 Dec 2026)
		"warDeclared":
			_open_wars_and_peace(war_id)
		"armyStarving", "idleArmy", "claimExpiring", "canBuild":
			if p_idx >= 0:
				_focus_and_select_province(p_idx)
			if kind == "idleArmy" and p_idx < 0:
				_toggle_armies_window()
		"idleFleet":
			_toggle_fleets_window()
		"tradePaused":
			if not _window_open(trade_ui, "trade_panel"):
				_toggle_trade_window()
		"lowManpower":
			_toggle_armies_window()
		"diplomatFree":
			_open_diplomacy_with(-1)
		"missionReady":
			if missions_ui == null or not missions_ui.visible:
				_toggle_missions_window()
		"crownReady":
			if formables_ui != null and not bool(formables_ui.call("is_open")):
				_toggle_formables_window()

func _focus_and_select_province(prov_idx: int) -> void:
	if prov_idx < 0:
		return
	_select_province_by_index(prov_idx)
	var fp_var: Variant = _call_bridge("getProvinceFocusPoint", [prov_idx], {})
	var fp: Dictionary = fp_var if fp_var is Dictionary else {}
	if bool(fp.get("hasCenter", false)) and zoom > 0.0:
		var fx: float = float(fp.get("x", 0.0))
		var fy: float = float(fp.get("y", 0.0))
		var x: float = size.x * 0.5 - fx * zoom
		var y: float = size.y * 0.5 - fy * zoom
		offset = _clamped_offset(Vector2(x, y), zoom)
		_sync_camera_uniforms()

func _after_diplomacy_action(refresh_map: bool = false) -> void:
	if refresh_map:
		_refresh_styles_and_country_labels()
		_refresh_town_icons()
	_refresh_top_bar()
	if diplomacy_ui != null:
		diplomacy_ui.call("refresh_if_open")
	if wars_ui != null:
		wars_ui.call("refresh_if_open")
	if gov_ui != null:
		gov_ui.call("refresh_if_open")
	if court_ui != null:
		court_ui.call("refresh_if_open")
	if budget_ui != null:
		budget_ui.call("refresh_if_open")
	if trade_ui != null:
		trade_ui.call("refresh_if_open")
	if province_panel.visible:
		_refresh_province_panel()
	if army_ui != null:
		_refresh_armies()
	if fleet_ui != null:
		_refresh_fleets()

func _toggle_armies_window() -> void:
	if army_ui == null:
		return
	var aw: Variant = army_ui.get("armies_window_panel")
	var was_open: bool = (aw is Control) and (aw as Control).visible
	if not was_open:
		_close_top_left_windows("armies")
	army_ui.call("toggle_armies_window")

func _toggle_fleets_window() -> void:
	if fleet_ui == null:
		return
	var fw: Variant = fleet_ui.get("fleets_window_panel")
	var was_open: bool = (fw is Control) and (fw as Control).visible
	if not was_open:
		_close_top_left_windows("fleets")
	fleet_ui.call("toggle_fleets_window")

func _on_trade_window_visibility_changed(is_now_open: bool) -> void:
	if routes_layer != null:
		routes_layer.call("set_active", is_now_open)
		if is_now_open:
			_refresh_trade_routes()

func _refresh_trade_routes() -> void:
	if bridge == null or routes_layer == null:
		return
	if trade_ui == null or not bool(trade_ui.call("is_open")):
		return
	var d_var: Variant = _call_bridge("getMapTradeRoutesData", [], {})
	var d: Dictionary = d_var if d_var is Dictionary else {}
	routes_layer.call("set_routes_data", d)

func _after_economy_action() -> void:
	_refresh_top_bar()
	if budget_ui != null:
		budget_ui.call("refresh_if_open")
	if trade_ui != null:
		trade_ui.call("refresh_if_open")
		_refresh_trade_routes()
	if court_ui != null:
		court_ui.call("refresh_if_open")
	if gov_ui != null:
		gov_ui.call("refresh_if_open")
	if tech_ui != null:
		tech_ui.call("refresh_if_open")
	if province_panel.visible:
		_refresh_province_panel()
	if market_panel.visible:
		_refresh_market_panel()

func _after_court_or_gov_action() -> void:
	_refresh_top_bar()
	if court_ui != null:
		court_ui.call("refresh_if_open")
	if gov_ui != null:
		gov_ui.call("refresh_if_open")
	if tech_ui != null:
		tech_ui.call("refresh_if_open")
	if province_panel.visible:
		_refresh_province_panel()

func _build_battle_choice_modal() -> void:
	battle_choice_panel = PanelContainer.new()
	battle_choice_panel.name = "BattleChoiceModal"
	battle_choice_panel.visible = false
	battle_choice_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	battle_choice_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.14, 0.11, 0.08, 0.98)))
	battle_choice_panel.custom_minimum_size = Vector2(490.0, 260.0)
	add_child(battle_choice_panel)
	battle_choice_panel.set_anchors_preset(Control.PRESET_CENTER)
	battle_choice_panel.offset_left = -245.0
	battle_choice_panel.offset_right = 245.0
	battle_choice_panel.offset_top = -135.0
	battle_choice_panel.offset_bottom = 135.0

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	battle_choice_panel.add_child(vbox)

	battle_choice_title = _make_label("Battle Imminent!", Color(0.98, 0.88, 0.48), 18)
	battle_choice_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(battle_choice_title)

	battle_choice_sub = _make_label("", Color(0.90, 0.86, 0.78), 13)
	battle_choice_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(battle_choice_sub)

	vbox.add_child(HSeparator.new())

	battle_choice_details = _make_label("", Color(0.94, 0.91, 0.84), 13)
	battle_choice_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	battle_choice_details.custom_minimum_size = Vector2(440.0, 72.0)
	vbox.add_child(battle_choice_details)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 16)
	vbox.add_child(btn_row)

	var lead_btn := Button.new()
	lead_btn.text = "Lead Battle in Person"
	lead_btn.custom_minimum_size = Vector2(210.0, 46.0)
	lead_btn.modulate = Color(0.75, 1.0, 0.78)
	bind_tip(lead_btn, "Command Tactical Battle", "Switch to the real-time tactical battlefield to position regiments, give orders and fire artillery or storm forts.")
	lead_btn.pressed.connect(func() -> void:
		battle_choice_panel.visible = false
		if bool(_call_bridge("chooseLeadBattleInPerson", [], false)):
			if battle_view != null:
				battle_view.call("open_battle")
		_refresh_top_bar()
	)
	btn_row.add_child(lead_btn)

	var auto_btn := Button.new()
	auto_btn.text = "Auto-Resolve"
	auto_btn.custom_minimum_size = Vector2(180.0, 46.0)
	auto_btn.modulate = Color(0.96, 0.84, 0.56)
	bind_tip(auto_btn, "Resolve on Strategic Map", "Let commanders resolve the engagement automatically using strength, terrain, leaders and morale.")
	auto_btn.pressed.connect(func() -> void:
		battle_choice_panel.visible = false
		_call_bridge("chooseAutoResolveBattle", [], {})
		_after_army_action()
		_refresh_styles_and_country_labels()
	)
	btn_row.add_child(auto_btn)

func open_battle_choice_modal() -> void:
	if bridge == null or battle_choice_panel == null:
		return
	var prompt: Dictionary = _call_bridge("getPendingBattlePrompt", [], {})
	if not bool(prompt.get("active", false)):
		battle_choice_panel.visible = false
		return
	var prov_name: String = str(prompt.get("provinceName", "Province"))
	var terr_name: String = str(prompt.get("terrainName", "Plains"))
	var is_assault := bool(prompt.get("isAssault", false))
	var is_river := bool(prompt.get("isRiverCrossing", false))
	var att_ambushed := bool(prompt.get("attackerAmbushed", false)) and str(prompt.get("playerSide", "attacker")) == "attacker"

	battle_choice_title.text = ("Storm Assault at %s" % prov_name) if is_assault else ("Battle at %s" % prov_name)
	var extra := ""
	if is_assault:
		extra = " · Fort Lv %d (Walls Breached)" % int(prompt.get("fortLevel", 1))
	else:
		var width := int(prompt.get("frontlineWidth", 0))
		if width > 0:
			extra += " · Frontline: %d regiments" % width
		if is_river:
			extra += " · River Crossing" + (" (Ambushed!)" if att_ambushed else "")
	battle_choice_sub.text = "Terrain: %s%s" % [terr_name, extra]

	var att_str := "%s (%s) — %d men · Cmdr: %s (Martial %d)" % [
		str(prompt.get("attackerName", "Attacker")),
		str(prompt.get("attackerTag", "")),
		int(prompt.get("attackerMen", 0)),
		str(prompt.get("attackerCommander", "Field Captain")),
		int(prompt.get("attackerMartial", 0))
	]
	var def_str := "%s (%s) — %d men · Cmdr: %s (Martial %d)" % [
		str(prompt.get("defenderName", "Defender")),
		str(prompt.get("defenderTag", "")),
		int(prompt.get("defenderMen", 0)),
		str(prompt.get("defenderCommander", "Castellan")),
		int(prompt.get("defenderMartial", 0))
	]
	var detail_lines: PackedStringArray = [
		"Attacker: %s" % att_str,
		"Defender: %s" % def_str
	]
	if not is_assault:
		var flank_txt := str(prompt.get("flankingPreview", ""))
		var odds_txt := str(prompt.get("oddsSummary", ""))
		var line_parts: PackedStringArray = []
		if not odds_txt.is_empty():
			line_parts.append("Odds: %s" % odds_txt)
		if not flank_txt.is_empty():
			line_parts.append(flank_txt)
		if not line_parts.is_empty():
			detail_lines.append(" · ".join(line_parts))
	battle_choice_details.text = "\n".join(detail_lines)
	battle_choice_panel.visible = true

func _on_tactical_battle_closed() -> void:
	_after_army_action()
	_refresh_styles_and_country_labels()
	_refresh_town_icons()
	_refresh_top_bar()
	if wars_ui != null:
		wars_ui.call("refresh_if_open")
