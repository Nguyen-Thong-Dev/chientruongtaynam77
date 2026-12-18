class_name Main
extends Node

# Root Application Router for Chien Truong Tay Nam 77-79: Tieu Doi Xung Kich
# Manages transitions between MainMenuScene -> BriefingCinematicUI -> BattleLevel
# and handles restart, next-chapter, settings, and zero-leak return-to-menu lifecycle.

const BATTLE_LEVEL_SCENE_PATH: String = "res://scenes/BattleLevel.tscn"
const MAIN_MENU_SCRIPT_PATH: String = "res://ui/MainMenuScene.gd"
const BRIEFING_SCRIPT_PATH: String = "res://ui/BriefingCinematicUI.gd"
const SETTINGS_SCRIPT_PATH: String = "res://ui/PauseAndSettingsUI.gd"
const HUD_LAYOUT_EDITOR_PATH: String = "res://ui/HUDLayoutEditorUI.gd"
const RESOURCE_MANAGER_PATH: String = "res://ui/ResourceManagerUI.gd"
const MOTION_BRIEFING_SCRIPT_PATH: String = "res://ui/MotionBriefingPlayer.gd"

var _battle_container: Node = null
var _menu_layer: CanvasLayer = null
var _motion_briefing_layer: CanvasLayer = null
var _hud_editor_layer: CanvasLayer = null
var _resource_manager_layer: CanvasLayer = null

var _main_menu: Control = null
var _briefing_ui: Control = null
var _settings_ui: Control = null
var _motion_briefing_player: Control = null
var _hud_layout_editor: Control = null
var _resource_manager_ui: Control = null
var _active_battle: Node = null

var _current_chapter_id: String = GameConstants.CHAPTER_IDS[0]
var _pending_briefing_chapter_id: String = ""
var _pending_prologue_mode: bool = false
var _active_prologue_run: bool = false
var _active_cinematics_run: bool = false
var _pending_motion_launch_chapter: String = ""
var _pending_motion_launch_prologue: bool = false
var _signals_connected: bool = false
var _hud_editor_open: bool = false
var _settings_was_open_before_hud_editor: bool = false
var _resource_manager_open: bool = false
var _settings_was_open_before_resource_manager: bool = false
var _restore_battle_pause_after_rm: bool = false
var _warm_resource_cache: Array[Resource] = []

const WARM_CACHE_PATHS: Array[String] = [
	"res://assets/models/characters/soldier_vn_body.glb",
	"res://assets/models/characters/enemy_kr_body.glb",
	"res://assets/models/weapons/fp_arms.glb",
	"res://assets/models/weapons/akm_rifle.glb",
	"res://assets/models/weapons/rpd_lmg.glb",
	"res://assets/models/weapons/b41_rpg7.glb",
	"res://assets/models/weapons/m79_launcher.glb",
	"res://assets/models/weapons/k54_pistol.glb",
	"res://assets/models/vehicles/tank_t54.glb",
	"res://assets/models/vehicles/apc_m113.glb",
	"res://assets/models/env/tree_dipterocarp.glb",
	"res://assets/models/env/tree_palm.glb",
	"res://assets/models/env/bamboo_cluster.glb",
	"res://assets/models/env/fern_grass_clump.glb",
	"res://assets/models/env/boulder_cliff.glb",
	"res://assets/models/env/barbed_wire.glb",
	"res://assets/models/env/artillery_crater.glb",
	"res://assets/models/env/sandbag_wall_intact.glb",
	"res://assets/models/env/brick_wall_intact.glb",
	"res://assets/models/env/bunker_log.glb",
	"res://assets/models/env/stilt_house.glb",
	"res://assets/models/env/crate_ammo.glb",
	"res://assets/models/env/fuel_barrel.glb",
]

var _cached_eb: Node = null
var _cached_catalog: Node = null
var _cached_state: Node = null
var _cached_audio: Node = null
var _cached_dlc: Node = null


func _eb() -> Node:
	if not is_instance_valid(_cached_eb):
		if not is_inside_tree():
			return null
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_eb = tree.root.get_node_or_null("EventBus")
	return _cached_eb


func _catalog() -> Node:
	if not is_instance_valid(_cached_catalog):
		if not is_inside_tree():
			return null
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_catalog = tree.root.get_node_or_null("DataCatalog")
	return _cached_catalog


func _state() -> Node:
	if not is_instance_valid(_cached_state):
		if not is_inside_tree():
			return null
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_state = tree.root.get_node_or_null("CampaignState")
	return _cached_state


func _audio() -> Node:
	if not is_instance_valid(_cached_audio):
		if not is_inside_tree():
			return null
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_audio = tree.root.get_node_or_null("AudioManager")
	return _cached_audio


func _dlc() -> Node:
	if not is_instance_valid(_cached_dlc):
		if not is_inside_tree():
			return null
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_dlc = tree.root.get_node_or_null("DLCManager")
	return _cached_dlc


func _ready() -> void:
	name = "Main"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_root_containers()
	_connect_event_bus()
	return_to_menu()


func _exit_tree() -> void:
	var au: Node = _audio()
	if is_instance_valid(au) and au.has_method("stop_all_gameplay_audio"):
		au.call("stop_all_gameplay_audio")
	_disconnect_event_bus()
	_disconnect_local_ui_signals()
	_stop_motion_briefing_silently()
	_close_menu_hud_editor_silently()
	_close_resource_manager_silently()
	if is_instance_valid(_active_battle):
		_destroy_active_battle()
	_warm_resource_cache.clear()
	_cached_eb = null
	_cached_catalog = null
	_cached_state = null
	_cached_audio = null
	_cached_dlc = null


func _ensure_warm_resource_cache() -> void:
	if not _warm_resource_cache.is_empty():
		return
	for p in WARM_CACHE_PATHS:
		if ResourceLoader.exists(p):
			var r: Resource = load(p)
			if r != null:
				_warm_resource_cache.append(r)


# ==============================================================================
# PUBLIC QA & ROUTING API
# ==============================================================================

func start_chapter_direct(chapter_id: String) -> Node:
	return _start_chapter_with_options(chapter_id, false, false)


func _start_chapter_with_options(
	chapter_id: String,
	play_opening_cinematic: bool,
	prologue_mode: bool
) -> Node:
	var target_id: String = chapter_id.strip_edges()
	if target_id == "":
		target_id = GameConstants.CHAPTER_IDS[0]

	_ensure_warm_resource_cache()
	_stop_motion_briefing_silently()
	_destroy_active_battle()
	_hide_menu_overlays()

	if is_inside_tree():
		var tree: SceneTree = get_tree()
		if tree != null:
			tree.paused = false

	var battle_node: Node = _instantiate_battle_level()
	if battle_node == null:
		push_error("Main: Failed to instantiate BattleLevel.")
		return null

	_battle_container.add_child(battle_node)
	_active_battle = battle_node
	_current_chapter_id = target_id
	_active_prologue_run = prologue_mode and (target_id == GameConstants.SANDBOX_CHAPTER_ID)
	_active_cinematics_run = play_opening_cinematic or _active_prologue_run

	var ok: bool = true
	if battle_node.has_method("setup_chapter"):
		ok = bool(battle_node.call("setup_chapter", target_id, play_opening_cinematic, _active_prologue_run))
	elif battle_node.has_method("load_chapter"):
		ok = bool(battle_node.call("load_chapter", target_id, play_opening_cinematic, _active_prologue_run))

	if not ok:
		push_warning("Main: BattleLevel failed to load chapter '%s'; returning to menu." % target_id)
		return_to_menu()
		return null

	return _active_battle


func return_to_menu() -> void:
	_stop_motion_briefing_silently()
	_pending_prologue_mode = false
	_active_prologue_run = false
	_active_cinematics_run = false
	_destroy_active_battle()

	if is_inside_tree():
		var tree: SceneTree = get_tree()
		if tree != null:
			tree.paused = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	_close_menu_hud_editor_silently()
	_close_resource_manager_silently()
	if is_instance_valid(_briefing_ui) and _briefing_ui.has_method("hide_overlay"):
		_briefing_ui.call("hide_overlay")
	if is_instance_valid(_settings_ui) and _settings_ui.has_method("close_panel"):
		_settings_ui.call("close_panel")

	if is_instance_valid(_main_menu):
		_main_menu.visible = true
		if _main_menu.has_method("refresh_campaign_cards"):
			_main_menu.call("refresh_campaign_cards")
		if _main_menu.has_method("refresh_dlc_badge"):
			_main_menu.call("refresh_dlc_badge")

	_start_menu_ambience()


func get_active_battle() -> Node:
	if is_instance_valid(_active_battle):
		return _active_battle
	return null


func get_main_menu() -> Control:
	if is_instance_valid(_main_menu):
		return _main_menu
	return null


func get_briefing_ui() -> Control:
	if is_instance_valid(_briefing_ui):
		return _briefing_ui
	return null


func get_settings_ui() -> Control:
	if is_instance_valid(_settings_ui):
		return _settings_ui
	return null


func get_hud_layout_editor() -> Control:
	if is_instance_valid(_hud_layout_editor):
		return _hud_layout_editor
	return null


func get_resource_manager_ui() -> Control:
	if is_instance_valid(_resource_manager_ui):
		return _resource_manager_ui
	return null


func get_motion_briefing_player() -> Control:
	if is_instance_valid(_motion_briefing_player):
		return _motion_briefing_player
	return null


func get_current_chapter_id() -> String:
	return _current_chapter_id


# ==============================================================================
# SCENE CONSTRUCTION & MENU FLOW
# ==============================================================================

func _build_root_containers() -> void:
	_battle_container = Node.new()
	_battle_container.name = "BattleContainer"
	_battle_container.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_battle_container)

	_menu_layer = CanvasLayer.new()
	_menu_layer.name = "MenuUILayer"
	_menu_layer.layer = 10
	_menu_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_menu_layer)

	_main_menu = _instantiate_control_script(MAIN_MENU_SCRIPT_PATH, "MainMenuScene")
	if is_instance_valid(_main_menu):
		_menu_layer.add_child(_main_menu)
		if _main_menu.has_signal("deploy_chapter_requested"):
			_main_menu.connect("deploy_chapter_requested", _on_deploy_chapter_requested)
		if _main_menu.has_signal("open_settings_requested"):
			_main_menu.connect("open_settings_requested", _on_open_settings_requested)

	_briefing_ui = _instantiate_control_script(BRIEFING_SCRIPT_PATH, "BriefingCinematicUI")
	if is_instance_valid(_briefing_ui):
		_menu_layer.add_child(_briefing_ui)
		if _briefing_ui.has_signal("briefing_confirmed"):
			_briefing_ui.connect("briefing_confirmed", _on_briefing_confirmed)
		if _briefing_ui.has_signal("back_to_menu_requested"):
			_briefing_ui.connect("back_to_menu_requested", _on_briefing_back_to_menu)
		if _briefing_ui.has_signal("watch_motion_briefing_requested"):
			_briefing_ui.connect("watch_motion_briefing_requested", _on_watch_motion_briefing_requested)
		if _briefing_ui.has_method("hide_overlay"):
			_briefing_ui.call("hide_overlay")

	_settings_ui = _instantiate_control_script(SETTINGS_SCRIPT_PATH, "MenuSettingsUI")
	if is_instance_valid(_settings_ui):
		_menu_layer.add_child(_settings_ui)
		if _settings_ui.has_signal("closed"):
			_settings_ui.connect("closed", _on_settings_closed)
		if _settings_ui.has_method("close_panel"):
			_settings_ui.call("close_panel")

	# Dedicated High CanvasLayer (layer = 48, PROCESS_MODE_ALWAYS) for Tier-2 MotionBriefingPlayer
	_motion_briefing_layer = CanvasLayer.new()
	_motion_briefing_layer.name = "MotionBriefingLayer"
	_motion_briefing_layer.layer = 48
	_motion_briefing_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_motion_briefing_layer.visible = false
	add_child(_motion_briefing_layer)

	_motion_briefing_player = _instantiate_control_script(MOTION_BRIEFING_SCRIPT_PATH, "MotionBriefingPlayer")
	if is_instance_valid(_motion_briefing_player):
		_motion_briefing_player.process_mode = Node.PROCESS_MODE_ALWAYS
		_motion_briefing_player.visible = false
		_motion_briefing_layer.add_child(_motion_briefing_player)
		if _motion_briefing_player.has_signal("briefing_finished"):
			_motion_briefing_player.connect("briefing_finished", _on_motion_briefing_finished)

	# High CanvasLayer (layer = 50, PROCESS_MODE_ALWAYS) for Main Menu HUDLayoutEditorUI
	_hud_editor_layer = CanvasLayer.new()
	_hud_editor_layer.name = "MenuHUDLayoutEditorLayer"
	_hud_editor_layer.layer = 50
	_hud_editor_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_hud_editor_layer.visible = false
	add_child(_hud_editor_layer)

	_hud_layout_editor = _instantiate_control_script(HUD_LAYOUT_EDITOR_PATH, "MenuHUDLayoutEditorUI")
	if is_instance_valid(_hud_layout_editor):
		_hud_layout_editor.process_mode = Node.PROCESS_MODE_ALWAYS
		_hud_layout_editor.visible = false
		_hud_editor_layer.add_child(_hud_layout_editor)
		if _hud_layout_editor.has_signal("editor_closed"):
			_hud_layout_editor.connect("editor_closed", _on_hud_editor_closed)

	# High CanvasLayer (layer = 55, PROCESS_MODE_ALWAYS) for Modular DLC ResourceManagerUI
	_resource_manager_layer = CanvasLayer.new()
	_resource_manager_layer.name = "ResourceManagerLayer"
	_resource_manager_layer.layer = 55
	_resource_manager_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_resource_manager_layer.visible = false
	add_child(_resource_manager_layer)

	_resource_manager_ui = _instantiate_control_script(RESOURCE_MANAGER_PATH, "ResourceManagerUI")
	if is_instance_valid(_resource_manager_ui):
		_resource_manager_ui.process_mode = Node.PROCESS_MODE_ALWAYS
		_resource_manager_ui.visible = false
		_resource_manager_layer.add_child(_resource_manager_ui)
		if _resource_manager_ui.has_signal("manager_closed"):
			_resource_manager_ui.connect("manager_closed", _on_resource_manager_closed)


func _instantiate_control_script(script_path: String, node_name: String) -> Control:
	if not ResourceLoader.exists(script_path):
		return null
	var res: Resource = load(script_path)
	if res is GDScript:
		var inst: Variant = (res as GDScript).new()
		if inst is Control:
			var ctrl: Control = inst as Control
			ctrl.name = node_name
			return ctrl
	return null


func _instantiate_battle_level() -> Node:
	if ResourceLoader.exists(BATTLE_LEVEL_SCENE_PATH):
		var ps: PackedScene = load(BATTLE_LEVEL_SCENE_PATH) as PackedScene
		if ps != null:
			var inst: Node = ps.instantiate()
			if inst != null:
				return inst
	return BattleLevel.new()


func _destroy_active_battle() -> void:
	var battle: Node = _active_battle
	_active_battle = null
	if is_instance_valid(battle):
		if battle.has_method("cleanup_level"):
			battle.call("cleanup_level")
		var parent_n: Node = battle.get_parent()
		if parent_n != null:
			parent_n.remove_child(battle)
		battle.queue_free()


func _hide_menu_overlays() -> void:
	_close_menu_hud_editor_silently()
	_close_resource_manager_silently()
	if is_instance_valid(_main_menu):
		_main_menu.visible = false
	if is_instance_valid(_briefing_ui) and _briefing_ui.has_method("hide_overlay"):
		_briefing_ui.call("hide_overlay")
	if is_instance_valid(_settings_ui) and _settings_ui.has_method("close_panel"):
		_settings_ui.call("close_panel")


func _stop_motion_briefing_silently() -> void:
	_pending_motion_launch_chapter = ""
	_pending_motion_launch_prologue = false
	if is_instance_valid(_motion_briefing_player):
		if _motion_briefing_player.has_method("stop_briefing"):
			_motion_briefing_player.call("stop_briefing")
		_motion_briefing_player.visible = false
	if is_instance_valid(_motion_briefing_layer):
		_motion_briefing_layer.visible = false


func _close_menu_hud_editor_silently() -> void:
	_hud_editor_open = false
	_settings_was_open_before_hud_editor = false
	if is_instance_valid(_hud_layout_editor):
		_hud_layout_editor.visible = false
	if is_instance_valid(_hud_editor_layer):
		_hud_editor_layer.visible = false


func _close_resource_manager_silently() -> void:
	_resource_manager_open = false
	_settings_was_open_before_resource_manager = false
	_restore_battle_pause_after_rm = false
	if is_instance_valid(_resource_manager_ui):
		_resource_manager_ui.visible = false
	if is_instance_valid(_resource_manager_layer):
		_resource_manager_layer.visible = false


func _get_battle_pause_ui() -> Control:
	if not is_instance_valid(_active_battle):
		return null
	if _active_battle.has_method("get_pause_ui"):
		var p_v: Variant = _active_battle.call("get_pause_ui")
		if p_v is Control and is_instance_valid(p_v as Control):
			return p_v as Control
	var prop_v: Variant = _active_battle.get("_pause_ui")
	if prop_v is Control and is_instance_valid(prop_v as Control):
		return prop_v as Control
	var found: Node = _active_battle.find_child("PauseAndSettingsUI", true, false)
	if found is Control and is_instance_valid(found as Control):
		return found as Control
	return null


func _start_menu_ambience() -> void:
	var au: Node = _audio()
	if au == null:
		return
	if au.has_method("stop_all_gameplay_audio"):
		au.call("stop_all_gameplay_audio")
	if au.has_method("set_combat_intensity"):
		au.call("set_combat_intensity", 0.0)
	if au.has_method("start_chapter_ambience"):
		au.call("start_chapter_ambience", "menu")


func _fetch_chapter_data(chapter_id: String) -> Dictionary:
	var cat: Node = _catalog()
	if cat == null or not cat.has_method("get_chapter"):
		return {}
	var raw: Variant = cat.call("get_chapter", chapter_id)
	if raw is Dictionary and not (raw as Dictionary).is_empty():
		return raw as Dictionary
	if cat.has_method("reload_all"):
		cat.call("reload_all")
		var retry: Variant = cat.call("get_chapter", chapter_id)
		if retry is Dictionary:
			return retry as Dictionary
	return {}


# ==============================================================================
# MENU & EVENTBUS SIGNAL HANDLERS
# ==============================================================================

func _get_event_bus_signal_pairs() -> Array:
	return [
		["request_return_to_menu", _on_request_return_to_menu],
		["request_restart_chapter", _on_request_restart_chapter],
		["request_next_chapter", _on_request_next_chapter],
		["request_open_hud_editor", _on_request_open_hud_editor],
		["request_open_resource_manager", _on_request_open_resource_manager],
		["prologue_mode_requested", _on_prologue_mode_requested],
	]


func _connect_event_bus() -> void:
	if _signals_connected:
		return
	var eb: Node = _eb()
	if eb == null:
		return
	var pairs: Array = _get_event_bus_signal_pairs()
	for p_item in pairs:
		var p: Array = p_item as Array
		var sig_name: String = str(p[0])
		var cb: Callable = p[1] as Callable
		if eb.has_signal(sig_name) and not eb.is_connected(sig_name, cb):
			eb.connect(sig_name, cb)
	_signals_connected = true


func _disconnect_event_bus() -> void:
	if not _signals_connected:
		return
	var eb: Node = _eb()
	if eb != null and is_instance_valid(eb):
		var pairs: Array = _get_event_bus_signal_pairs()
		for p_item in pairs:
			var p: Array = p_item as Array
			var sig_name: String = str(p[0])
			var cb: Callable = p[1] as Callable
			if eb.has_signal(sig_name) and eb.is_connected(sig_name, cb):
				eb.disconnect(sig_name, cb)
	_signals_connected = false


func _disconnect_local_ui_signals() -> void:
	if is_instance_valid(_main_menu):
		if _main_menu.has_signal("deploy_chapter_requested") and _main_menu.is_connected("deploy_chapter_requested", _on_deploy_chapter_requested):
			_main_menu.disconnect("deploy_chapter_requested", _on_deploy_chapter_requested)
		if _main_menu.has_signal("open_settings_requested") and _main_menu.is_connected("open_settings_requested", _on_open_settings_requested):
			_main_menu.disconnect("open_settings_requested", _on_open_settings_requested)
	if is_instance_valid(_briefing_ui):
		if _briefing_ui.has_signal("briefing_confirmed") and _briefing_ui.is_connected("briefing_confirmed", _on_briefing_confirmed):
			_briefing_ui.disconnect("briefing_confirmed", _on_briefing_confirmed)
		if _briefing_ui.has_signal("back_to_menu_requested") and _briefing_ui.is_connected("back_to_menu_requested", _on_briefing_back_to_menu):
			_briefing_ui.disconnect("back_to_menu_requested", _on_briefing_back_to_menu)
		if _briefing_ui.has_signal("watch_motion_briefing_requested") and _briefing_ui.is_connected("watch_motion_briefing_requested", _on_watch_motion_briefing_requested):
			_briefing_ui.disconnect("watch_motion_briefing_requested", _on_watch_motion_briefing_requested)
	if is_instance_valid(_motion_briefing_player) and _motion_briefing_player.has_signal("briefing_finished"):
		if _motion_briefing_player.is_connected("briefing_finished", _on_motion_briefing_finished):
			_motion_briefing_player.disconnect("briefing_finished", _on_motion_briefing_finished)
	if is_instance_valid(_settings_ui) and _settings_ui.has_signal("closed"):
		if _settings_ui.is_connected("closed", _on_settings_closed):
			_settings_ui.disconnect("closed", _on_settings_closed)
	if is_instance_valid(_hud_layout_editor) and _hud_layout_editor.has_signal("editor_closed"):
		if _hud_layout_editor.is_connected("editor_closed", _on_hud_editor_closed):
			_hud_layout_editor.disconnect("editor_closed", _on_hud_editor_closed)
	if is_instance_valid(_resource_manager_ui) and _resource_manager_ui.has_signal("manager_closed"):
		if _resource_manager_ui.is_connected("manager_closed", _on_resource_manager_closed):
			_resource_manager_ui.disconnect("manager_closed", _on_resource_manager_closed)


func _on_deploy_chapter_requested(chapter_id: String) -> void:
	var target_id: String = chapter_id.strip_edges()

	# Smart Chapter-Pack Intercept: prompt download instead of launching an un-downloaded DLC chapter
	var dlc: Node = _dlc()
	if dlc != null and dlc.has_method("get_required_missing_packs_for_chapter"):
		var missing_v: Variant = dlc.call("get_required_missing_packs_for_chapter", target_id)
		if missing_v is Array and (missing_v as Array).size() > 0:
			var missing: Array = missing_v as Array
			var title: String = target_id
			var cat: Node = _catalog()
			if cat != null and cat.has_method("get_chapter"):
				var raw_ch: Variant = cat.call("get_chapter", target_id)
				if raw_ch is Dictionary:
					var cand_title: String = str((raw_ch as Dictionary).get("title", target_id)).strip_edges()
					if not cand_title.is_empty():
						title = cand_title
			if is_instance_valid(_resource_manager_ui) and _resource_manager_ui.has_method("show_missing_chapter_prompt"):
				if not _resource_manager_open:
					_settings_was_open_before_resource_manager = is_instance_valid(_settings_ui) and _settings_ui.visible
				if is_instance_valid(_settings_ui) and _settings_ui.visible:
					_settings_ui.visible = false
				_resource_manager_open = true
				if is_instance_valid(_resource_manager_layer):
					_resource_manager_layer.visible = true
				_resource_manager_ui.call("show_missing_chapter_prompt", title, missing)
			return

	_pending_briefing_chapter_id = target_id
	_current_chapter_id = target_id

	# Sandbox Training Range deploys immediately unless Guided Campaign Prologue mode was requested
	if target_id == GameConstants.SANDBOX_CHAPTER_ID:
		if _pending_prologue_mode:
			_pending_prologue_mode = false
			if _play_motion_briefing_then_launch(target_id, true):
				return
			_start_chapter_with_options(target_id, true, true)
			return
		start_chapter_direct(target_id)
		return

	_pending_prologue_mode = false
	var ch_data: Dictionary = _fetch_chapter_data(target_id)
	if not ch_data.is_empty() and is_instance_valid(_briefing_ui) and _briefing_ui.has_method("show_briefing"):
		if is_instance_valid(_main_menu):
			_main_menu.visible = false
		_briefing_ui.call("show_briefing", ch_data)
	else:
		start_chapter_direct(target_id)


func _on_prologue_mode_requested(enabled: bool) -> void:
	_pending_prologue_mode = enabled


func _on_open_settings_requested() -> void:
	if is_instance_valid(_settings_ui) and _settings_ui.has_method("open_settings_only"):
		_settings_ui.call("open_settings_only")


func _on_settings_closed() -> void:
	if is_instance_valid(_main_menu) and _main_menu.visible and _main_menu.has_method("refresh_campaign_cards"):
		_main_menu.call("refresh_campaign_cards")


func _on_request_open_hud_editor() -> void:
	# Strictly handle ONLY when in Main Menu (_active_battle == null) so BattleLevel handles in-battle edits without duplicates
	if is_instance_valid(_active_battle):
		return
	if _hud_editor_open or not is_instance_valid(_hud_layout_editor):
		return

	_settings_was_open_before_hud_editor = is_instance_valid(_settings_ui) and _settings_ui.visible
	if _settings_was_open_before_hud_editor:
		_settings_ui.visible = false

	_hud_editor_open = true
	if is_instance_valid(_hud_editor_layer):
		_hud_editor_layer.visible = true
	if _hud_layout_editor.has_method("open_editor"):
		_hud_layout_editor.call("open_editor")


func _on_hud_editor_closed() -> void:
	_hud_editor_open = false
	if is_instance_valid(_hud_editor_layer):
		_hud_editor_layer.visible = false

	var restore_settings: bool = _settings_was_open_before_hud_editor
	_settings_was_open_before_hud_editor = false

	if is_instance_valid(_active_battle):
		return

	if restore_settings and is_instance_valid(_settings_ui):
		if _settings_ui.has_method("open_settings_only"):
			_settings_ui.call("open_settings_only")
		else:
			_settings_ui.visible = true
	elif is_instance_valid(_main_menu) and _main_menu.visible and _main_menu.has_method("refresh_campaign_cards"):
		_main_menu.call("refresh_campaign_cards")


func _on_request_open_resource_manager(focus_pack_id: String = "", auto_start_download: bool = false) -> void:
	if not is_instance_valid(_resource_manager_ui):
		return
	if is_instance_valid(_active_battle):
		var tree: SceneTree = get_tree()
		if tree == null or not tree.paused:
			return
		var battle_pause_ui: Control = _get_battle_pause_ui()
		if not _resource_manager_open:
			_restore_battle_pause_after_rm = is_instance_valid(battle_pause_ui) and battle_pause_ui.visible
		if is_instance_valid(battle_pause_ui) and battle_pause_ui.visible:
			battle_pause_ui.visible = false
		_resource_manager_open = true
		if is_instance_valid(_resource_manager_layer):
			_resource_manager_layer.visible = true
		if _resource_manager_ui.has_method("open_manager"):
			_resource_manager_ui.call("open_manager", focus_pack_id, auto_start_download)
		return
	if not _resource_manager_open:
		_settings_was_open_before_resource_manager = is_instance_valid(_settings_ui) and _settings_ui.visible
	if is_instance_valid(_settings_ui) and _settings_ui.visible:
		_settings_ui.visible = false
	_resource_manager_open = true
	if is_instance_valid(_resource_manager_layer):
		_resource_manager_layer.visible = true
	if _resource_manager_ui.has_method("open_manager"):
		_resource_manager_ui.call("open_manager", focus_pack_id, auto_start_download)


func _on_resource_manager_closed() -> void:
	_resource_manager_open = false
	if is_instance_valid(_resource_manager_layer):
		_resource_manager_layer.visible = false

	var restore_battle_pause: bool = _restore_battle_pause_after_rm
	_restore_battle_pause_after_rm = false
	var restore_settings: bool = _settings_was_open_before_resource_manager
	_settings_was_open_before_resource_manager = false

	if is_instance_valid(_active_battle):
		if restore_battle_pause:
			var tree: SceneTree = get_tree()
			if tree != null:
				tree.paused = true
			var battle_pause_ui: Control = _get_battle_pause_ui()
			if is_instance_valid(battle_pause_ui):
				battle_pause_ui.visible = true
				var refreshed: bool = false
				if battle_pause_ui.has_method("refresh_hq_audio_state"):
					battle_pause_ui.call("refresh_hq_audio_state")
					refreshed = true
				if battle_pause_ui.has_method("refresh_hd_textures_state"):
					battle_pause_ui.call("refresh_hd_textures_state")
					refreshed = true
				if not refreshed and battle_pause_ui.has_method("_pull_values_from_state"):
					battle_pause_ui.call("_pull_values_from_state")
		return

	if restore_settings and is_instance_valid(_settings_ui):
		if _settings_ui.has_method("open_settings_only"):
			_settings_ui.call("open_settings_only")
		else:
			_settings_ui.visible = true
			if _settings_ui.has_method("refresh_hq_audio_state"):
				_settings_ui.call("refresh_hq_audio_state")
			if _settings_ui.has_method("refresh_hd_textures_state"):
				_settings_ui.call("refresh_hd_textures_state")
	if is_instance_valid(_main_menu) and _main_menu.visible and _main_menu.has_method("refresh_dlc_badge"):
		_main_menu.call("refresh_dlc_badge")


func _on_briefing_confirmed(chapter_id: String) -> void:
	var target_id: String = chapter_id if chapter_id != "" else _pending_briefing_chapter_id
	if target_id == "":
		target_id = _current_chapter_id
	if _play_motion_briefing_then_launch(target_id, false):
		return
	var ch_data: Dictionary = _fetch_chapter_data(target_id)
	var has_opening: bool = _chapter_has_opening_cinematic(ch_data, target_id)
	_start_chapter_with_options(target_id, has_opening, false)


func _on_watch_motion_briefing_requested(chapter_id: String) -> void:
	var target_id: String = chapter_id if chapter_id != "" else _pending_briefing_chapter_id
	if target_id == "":
		target_id = _current_chapter_id
	if not _play_motion_briefing_then_launch(target_id, false):
		_start_chapter_with_options(target_id, true, false)


func _play_motion_briefing_then_launch(chapter_id: String, is_prologue: bool) -> bool:
	if not is_instance_valid(_motion_briefing_player) or not _motion_briefing_player.has_method("play_briefing"):
		return false
	var mb_data: Dictionary = _resolve_motion_briefing_data(chapter_id)
	if mb_data.is_empty():
		return false

	_destroy_active_battle()
	_hide_menu_overlays()
	if is_inside_tree():
		var tree: SceneTree = get_tree()
		if tree != null:
			tree.paused = false

	_pending_motion_launch_chapter = chapter_id
	_pending_motion_launch_prologue = is_prologue
	if is_instance_valid(_motion_briefing_layer):
		_motion_briefing_layer.visible = true
	var started: bool = bool(_motion_briefing_player.call("play_briefing", mb_data, chapter_id))
	if not started:
		_stop_motion_briefing_silently()
		return false
	return true


func _on_motion_briefing_finished(_briefing_id: String, _skipped: bool) -> void:
	var target_id: String = _pending_motion_launch_chapter
	var is_pro: bool = _pending_motion_launch_prologue
	_pending_motion_launch_chapter = ""
	_pending_motion_launch_prologue = false
	if is_instance_valid(_motion_briefing_layer):
		_motion_briefing_layer.visible = false
	if not target_id.is_empty():
		_start_chapter_with_options(target_id, true, is_pro)


func _resolve_motion_briefing_data(chapter_id: String) -> Dictionary:
	var ch_data: Dictionary = _fetch_chapter_data(chapter_id)
	var mb_v: Variant = ch_data.get("motion_briefing", null)
	if mb_v is Dictionary and not (mb_v as Dictionary).is_empty():
		return (mb_v as Dictionary).duplicate(true)
	var cat: Node = _catalog()
	if cat != null and cat.has_method("get_chapter_stage_b_manifest"):
		var mf_v: Variant = cat.call("get_chapter_stage_b_manifest", chapter_id)
		if mf_v is Dictionary:
			var mf_mb: Variant = (mf_v as Dictionary).get("motion_briefing", null)
			if mf_mb is Dictionary and not (mf_mb as Dictionary).is_empty():
				return (mf_mb as Dictionary).duplicate(true)
	return {}


func _chapter_has_opening_cinematic(ch_data: Dictionary, chapter_id: String) -> bool:
	var cin_v: Variant = ch_data.get("cinematics", null)
	if cin_v is Dictionary and (cin_v as Dictionary).has("opening"):
		return true
	var cat: Node = _catalog()
	if cat != null and cat.has_method("get_chapter_stage_b_manifest"):
		var mf_v: Variant = cat.call("get_chapter_stage_b_manifest", chapter_id)
		if mf_v is Dictionary:
			var mf_c: Variant = (mf_v as Dictionary).get("cinematics", null)
			if mf_c is Dictionary and (mf_c as Dictionary).has("opening"):
				return true
	return false


func _on_briefing_back_to_menu() -> void:
	if is_instance_valid(_briefing_ui) and _briefing_ui.has_method("hide_overlay"):
		_briefing_ui.call("hide_overlay")
	if is_instance_valid(_main_menu):
		_main_menu.visible = true
		if _main_menu.has_method("refresh_campaign_cards"):
			_main_menu.call("refresh_campaign_cards")


func _on_request_return_to_menu() -> void:
	return_to_menu()


func _on_request_restart_chapter() -> void:
	var cs: Node = _state()
	if cs != null and cs.has_method("clear_active_checkpoint"):
		cs.call("clear_active_checkpoint", true)
	var restart_id: String = _current_chapter_id
	if restart_id == "":
		restart_id = GameConstants.CHAPTER_IDS[0]
	var keep_prologue: bool = _active_prologue_run and (restart_id == GameConstants.SANDBOX_CHAPTER_ID)
	var battle_had_cinematics: bool = false
	if is_instance_valid(_active_battle):
		if _active_battle.has_method("is_cinematics_enabled_for_run"):
			battle_had_cinematics = bool(_active_battle.call("is_cinematics_enabled_for_run"))
		elif "_cinematics_enabled_for_run" in _active_battle:
			battle_had_cinematics = bool(_active_battle.get("_cinematics_enabled_for_run"))
	var keep_cinematics: bool = _active_cinematics_run or battle_had_cinematics or keep_prologue
	var restarted_battle: Node = _start_chapter_with_options(restart_id, false, keep_prologue)
	_active_cinematics_run = keep_cinematics
	if is_instance_valid(restarted_battle) and keep_cinematics:
		if restarted_battle.has_method("set_cinematics_enabled_for_run"):
			restarted_battle.call("set_cinematics_enabled_for_run", true)
		elif "_cinematics_enabled_for_run" in restarted_battle:
			restarted_battle.set("_cinematics_enabled_for_run", true)


func _on_request_next_chapter(next_chapter_id: String) -> void:
	var was_prologue: bool = _active_prologue_run
	var target_id: String = next_chapter_id.strip_edges()
	if target_id == "":
		var cat: Node = _catalog()
		if cat != null and cat.has_method("get_next_chapter_id"):
			target_id = str(cat.call("get_next_chapter_id", _current_chapter_id))

	if target_id == "":
		return_to_menu()
		return

	if was_prologue and target_id == "ch01_xa_mat_1977":
		_active_prologue_run = false
		if _play_motion_briefing_then_launch(target_id, false):
			return
		_start_chapter_with_options(target_id, true, false)
		return

	start_chapter_direct(target_id)
