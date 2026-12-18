class_name BattleLevel
extends Node3D

# Complete Playable AAA FPS BattleLevel Orchestrator for Chien Truong Tay Nam 77-79 (V3.0)
# Manages 3D World (EnvironmentLighting, LevelBuilder, ProjectileBallistics, CombatVFXManager),
# Entities (PlayerController, 3x SquadAIController, MortarDesignator, MissionDirector),
# Layered Canvas UI Stack (ScreenFeedback Shader, TacticalHUD, TouchControls, Modals, HUDLayoutEditorUI),
# and Ammo Crate Proximity Resupply.

const LEVEL_BUILDER_PATH: String = "res://world/LevelBuilder.gd"
const CINEMATIC_SEQUENCER_PATH: String = "res://gameplay/CinematicSequencer.gd"
const SCREEN_FEEDBACK_SHADER_PATH: String = "res://assets/shaders/screen_feedback.gdshader"
const TACTICAL_HUD_PATH: String = "res://ui/TacticalHUD.gd"
const TOUCH_CONTROLS_PATH: String = "res://ui/TouchControlsOverlay.gd"
const PAUSE_UI_PATH: String = "res://ui/PauseAndSettingsUI.gd"
const BRIEFING_UI_PATH: String = "res://ui/BriefingCinematicUI.gd"
const HUD_LAYOUT_EDITOR_PATH: String = "res://ui/HUDLayoutEditorUI.gd"

const AMMO_CRATE_PICKUP_RANGE: float = 2.4
const RANGE_WEAPON_IDS: Array[String] = [
	GameConstants.WEAPON_AKM,
	GameConstants.WEAPON_RPD,
	GameConstants.WEAPON_B41,
	GameConstants.WEAPON_M79,
	GameConstants.WEAPON_K54,
]
const RANGE_WEAPON_LABELS: Dictionary = {
	GameConstants.WEAPON_AKM: "AKM",
	GameConstants.WEAPON_RPD: "RPD",
	GameConstants.WEAPON_B41: "B41",
	GameConstants.WEAPON_M79: "M79",
	GameConstants.WEAPON_K54: "K54",
}


class RangeWeaponBar extends PanelContainer:
	signal weapon_selected(weapon_id: String)

	const BAR_HEIGHT: float = 34.0
	const BAR_WIDTH: float = 288.0
	const COL_BAR_BG: Color = Color(0.05, 0.07, 0.06, 0.80)
	const COL_BAR_BORDER: Color = Color(0.70, 0.75, 0.70, 0.36)
	const COL_BTN_BG: Color = Color(0.08, 0.11, 0.09, 0.90)
	const COL_BTN_BORDER: Color = Color(0.56, 0.62, 0.56, 0.38)
	const COL_AMBER: Color = Color(0.92, 0.48, 0.14, 0.96)
	const COL_GOLD: Color = Color(0.98, 0.78, 0.24, 1.0)
	const COL_TEXT: Color = Color(0.92, 0.91, 0.86, 0.94)
	const COL_TEXT_DARK: Color = Color(0.05, 0.06, 0.05, 1.0)

	var _buttons: Dictionary = {}
	var _active_weapon_id: String = GameConstants.WEAPON_AKM
	var _touch_finger_id: int = -1
	var _touch_target_wid: String = ""
	var _mouse_target_wid: String = ""
	var _last_input_mouse_id: int = 0
	var _last_input_mouse_pressed: bool = false

	func _ready() -> void:
		name = "RangeWeaponBar"
		mouse_filter = Control.MOUSE_FILTER_STOP
		custom_minimum_size = Vector2(BAR_WIDTH, BAR_HEIGHT)
		size = Vector2(BAR_WIDTH, BAR_HEIGHT)
		visible = false
		add_theme_stylebox_override("panel", _make_style(COL_BAR_BG, COL_BAR_BORDER, 1, 3))

		var pad: MarginContainer = MarginContainer.new()
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.add_theme_constant_override("margin_left", 4)
		pad.add_theme_constant_override("margin_right", 4)
		pad.add_theme_constant_override("margin_top", 3)
		pad.add_theme_constant_override("margin_bottom", 3)
		add_child(pad)

		var row: HBoxContainer = HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 4)
		pad.add_child(row)

		_buttons.clear()
		for wid in RANGE_WEAPON_IDS:
			var btn: Button = Button.new()
			btn.name = "BtnRangeWeapon_%s" % wid
			btn.text = str(RANGE_WEAPON_LABELS.get(wid, wid.to_upper()))
			btn.custom_minimum_size = Vector2(52.0, 26.0)
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.focus_mode = Control.FOCUS_NONE
			btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
			btn.add_theme_font_size_override("font_size", 11)
			var captured_wid: String = wid
			btn.pressed.connect(func() -> void: weapon_selected.emit(captured_wid))
			row.add_child(btn)
			_buttons[wid] = btn

		set_active_weapon(_active_weapon_id)

	func get_weapon_buttons() -> Dictionary:
		return _buttons.duplicate()

	func get_active_weapon_id() -> String:
		return _active_weapon_id

	func set_active_weapon_id(weapon_id: String) -> void:
		set_active_weapon(weapon_id)

	func set_active_weapon(weapon_id: String) -> void:
		var wid_norm: String = weapon_id.strip_edges().to_lower()
		if RANGE_WEAPON_IDS.has(wid_norm):
			_active_weapon_id = wid_norm
		for key_wid in _buttons.keys():
			var btn: Button = _buttons[key_wid] as Button
			if not is_instance_valid(btn):
				continue
			var active: bool = (str(key_wid) == _active_weapon_id)
			if active:
				btn.add_theme_stylebox_override("normal", _make_style(COL_AMBER, COL_GOLD, 1, 2))
				btn.add_theme_stylebox_override("hover", _make_style(COL_AMBER, COL_GOLD, 2, 2))
				btn.add_theme_stylebox_override("pressed", _make_style(COL_AMBER, COL_GOLD, 1, 2))
				btn.add_theme_color_override("font_color", COL_TEXT_DARK)
				btn.add_theme_color_override("font_hover_color", COL_TEXT_DARK)
			else:
				btn.add_theme_stylebox_override("normal", _make_style(COL_BTN_BG, COL_BTN_BORDER, 1, 2))
				btn.add_theme_stylebox_override("hover", _make_style(Color(0.14, 0.17, 0.15, 0.94), COL_AMBER, 1, 2))
				btn.add_theme_stylebox_override("pressed", _make_style(Color(0.22, 0.15, 0.08, 0.94), COL_GOLD, 1, 2))
				btn.add_theme_color_override("font_color", COL_TEXT)
				btn.add_theme_color_override("font_hover_color", COL_GOLD)

	func reset_input_state() -> void:
		_touch_finger_id = -1
		_touch_target_wid = ""
		_mouse_target_wid = ""
		_last_input_mouse_id = 0
		_last_input_mouse_pressed = false

	func _input(event: InputEvent) -> void:
		if (event is InputEventMouseButton or event is InputEventMouseMotion) and event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		var tree: SceneTree = get_tree()
		var blocked: bool = (not is_visible_in_tree()) or (tree != null and tree.paused)

		if event is InputEventScreenTouch:
			var st: InputEventScreenTouch = event as InputEventScreenTouch
			if blocked:
				if not st.pressed and st.index == _touch_finger_id:
					_touch_finger_id = -1
					_touch_target_wid = ""
				return
			if not is_finite(st.position.x) or not is_finite(st.position.y):
				return
			var local_pt: Vector2 = get_global_transform_with_canvas().affine_inverse() * st.position
			var hit_wid: String = _hit_test_bar_local(local_pt)
			if st.pressed:
				if not hit_wid.is_empty() and _touch_finger_id == -1:
					_touch_finger_id = st.index
					_touch_target_wid = hit_wid
					_mark_handled()
			elif st.index == _touch_finger_id:
				var prev_wid: String = _touch_target_wid
				_touch_finger_id = -1
				_touch_target_wid = ""
				if not prev_wid.is_empty() and hit_wid == prev_wid:
					_trigger_weapon_button(prev_wid)
				_mark_handled()
		elif event is InputEventMouseButton:
			_handle_mouse_button(event as InputEventMouseButton, false, blocked)

	func _gui_input(event: InputEvent) -> void:
		if (event is InputEventMouseButton or event is InputEventMouseMotion) and event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		var tree: SceneTree = get_tree()
		var blocked: bool = (not is_visible_in_tree()) or (tree != null and tree.paused)
		if event is InputEventMouseButton:
			_handle_mouse_button(event as InputEventMouseButton, true, blocked)

	func _handle_mouse_button(mb: InputEventMouseButton, from_gui: bool, blocked: bool) -> void:
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		var ev_id: int = mb.get_instance_id()
		if from_gui:
			if ev_id != 0 and ev_id == _last_input_mouse_id and mb.pressed == _last_input_mouse_pressed:
				_last_input_mouse_id = 0
				return
		else:
			_last_input_mouse_id = ev_id
			_last_input_mouse_pressed = mb.pressed

		if blocked or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			if not mb.pressed:
				_mouse_target_wid = ""
			return
		if not is_finite(mb.position.x) or not is_finite(mb.position.y):
			return
		var local_pt: Vector2 = mb.position if from_gui else (get_global_transform_with_canvas().affine_inverse() * mb.position)
		var hit_wid: String = _hit_test_bar_local(local_pt)
		if mb.pressed and not hit_wid.is_empty():
			_mouse_target_wid = hit_wid
			if from_gui:
				accept_event()
			else:
				_mark_handled()
		elif not mb.pressed and not _mouse_target_wid.is_empty():
			var prev_wid: String = _mouse_target_wid
			_mouse_target_wid = ""
			if hit_wid == prev_wid:
				_trigger_weapon_button(prev_wid)
			if from_gui:
				accept_event()
			else:
				_mark_handled()

	func _hit_test_bar_local(local_pt: Vector2) -> String:
		if not Rect2(Vector2.ZERO, size).grow(4.0).has_point(local_pt):
			return ""
		for wid in RANGE_WEAPON_IDS:
			var btn: Button = _buttons.get(wid) as Button
			if not is_instance_valid(btn) or not btn.is_visible_in_tree():
				continue
			var r: Rect2 = Rect2(btn.global_position - global_position, btn.size).grow(2.0)
			if r.has_point(local_pt):
				return wid
		return ""

	func _trigger_weapon_button(wid: String) -> void:
		var btn: Button = _buttons.get(wid) as Button
		if is_instance_valid(btn):
			btn.pressed.emit()
		else:
			weapon_selected.emit(wid)

	func _mark_handled() -> void:
		var vp: Viewport = get_viewport()
		if vp != null:
			vp.set_input_as_handled()

	func _make_style(bg: Color, border: Color, bw: int, rad: int) -> StyleBoxFlat:
		var sb: StyleBoxFlat = StyleBoxFlat.new()
		sb.bg_color = bg
		sb.border_color = border
		sb.set_border_width_all(bw)
		sb.corner_radius_top_left = rad
		sb.corner_radius_top_right = rad
		sb.corner_radius_bottom_left = rad
		sb.corner_radius_bottom_right = rad
		return sb

# Core 3D Systems
var _world_root: Node3D = null
var _entities_root: Node3D = null
var _fallback_floor: StaticBody3D = null

var _env_lighting: EnvironmentLighting = null
var _level_builder: Node = null
var _ballistics: ProjectileBallistics = null
var _vfx_manager: CombatVFXManager = null
var _mortar_designator: MortarDesignator = null
var _mission_director: MissionDirector = null
var _cinematic_sequencer: Node = null

# Active Entities
var _player: PlayerController = null
var _squad: Array[SquadAIController] = []
var _destructibles_map: Dictionary = {}
var _ammo_crates: Array[Dictionary] = []

# Chapter State
var _chapter_id: String = ""
var _chapter_data: Dictionary = {}
var _is_loaded: bool = false
var _cleaned_up: bool = false
var _is_paused: bool = false
var _after_action_showing: bool = false
var _prologue_mode: bool = false
var _cinematics_enabled_for_run: bool = false
var _cinematic_active: bool = false
var _cinematic_skip_key_held: bool = false
var _cinematic_local_skip_active: bool = false
var _cinematic_look_finger: int = -1
var _cinematic_look_last_pos: Vector2 = Vector2.ZERO
var _cinematic_closing_playing: bool = false
var _pending_victory_stats: Dictionary = {}
var _pending_prologue_transition_to_ch01: bool = false
var _hud_editor_open: bool = false
var _pause_was_open_before_hud_editor: bool = false
var _was_paused_before_hud_editor: bool = false
var _systems_built: bool = false
var _signals_connected: bool = false
var _warm_resource_cache: Array[Resource] = []

# Layered Canvas UI Stack
var _layer_feedback: CanvasLayer = null
var _layer_hud: CanvasLayer = null
var _layer_touch: CanvasLayer = null
var _layer_wheel: CanvasLayer = null
var _layer_modals: CanvasLayer = null
var _layer_hud_editor: CanvasLayer = null

var _feedback_rect: ColorRect = null
var _feedback_mat: ShaderMaterial = null
var _hud: Control = null
var _range_weapon_bar: RangeWeaponBar = null
var _range_active_weapon_id: String = GameConstants.WEAPON_AKM
var _touch_overlay: Control = null
var _squad_wheel: Control = null # Disabled inert stub (replaced by 1-Tap Tactical Ping)
var _pause_ui: Control = null
var _after_action_ui: Control = null
var _hud_layout_editor: Control = null

# Screen Feedback Shader Runtime State
var _damage_alpha: float = 0.0
var _damage_spike: float = 0.0
var _suppression_alpha: float = 0.0
var _target_suppression: float = 0.0
var _flash_alpha: float = 0.0
var _heal_alpha: float = 0.0
var _ads_vignette: float = 0.0
var _target_ads_vignette: float = 0.0
var _hit_dir_angle: float = 0.0
var _hit_dir_alpha: float = 0.0
var _last_hit_world_origin: Vector3 = Vector3.ZERO
var _has_hit_origin: bool = false
var _last_player_hp: float = 100.0
var _last_player_max_hp: float = 100.0

var _cached_eb: Node = null
var _cached_catalog: Node = null
var _cached_state: Node = null
var _cached_audio: Node = null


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


func _ready() -> void:
	name = "BattleLevel"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_ensure_systems_and_ui()
	_connect_event_bus()


func _exit_tree() -> void:
	cleanup_level()
	_disconnect_event_bus()
	_disconnect_local_ui_signals()
	if is_instance_valid(_feedback_rect):
		_feedback_rect.material = null
	_feedback_mat = null
	_warm_resource_cache.clear()
	_cached_eb = null
	_cached_catalog = null
	_cached_state = null
	_cached_audio = null


# ==============================================================================
# PUBLIC API
# ==============================================================================

func setup_chapter(chapter_id: String, play_opening_cinematic: bool = false, prologue_mode: bool = false) -> bool:
	return load_chapter(chapter_id, play_opening_cinematic, prologue_mode)


func load_chapter(chapter_id: String, play_opening_cinematic: bool = false, prologue_mode: bool = false) -> bool:
	_ensure_systems_and_ui()
	_connect_event_bus()
	cleanup_level()

	var cat: Node = _catalog()
	var ch_data: Dictionary = {}
	if cat != null and (cat.has_method("get_chapter_with_dlc_override") or cat.has_method("get_chapter")):
		var fetch_method: String = "get_chapter_with_dlc_override" if cat.has_method("get_chapter_with_dlc_override") else "get_chapter"
		var raw: Variant = cat.call(fetch_method, chapter_id)
		if raw is Dictionary:
			ch_data = raw as Dictionary
		if ch_data.is_empty() and cat.has_method("reload_all"):
			cat.call("reload_all")
			var retry: Variant = cat.call(fetch_method, chapter_id)
			if retry is Dictionary:
				ch_data = retry as Dictionary

	if ch_data.is_empty():
		push_warning("BattleLevel: Chapter data not found for '%s'." % chapter_id)
		return false

	_chapter_id = chapter_id
	_chapter_data = ch_data.duplicate(true)
	_prologue_mode = prologue_mode and (chapter_id == GameConstants.SANDBOX_CHAPTER_ID)
	_cinematics_enabled_for_run = play_opening_cinematic or _prologue_mode
	_cinematic_active = false
	_cinematic_skip_key_held = false
	_cinematic_look_finger = -1
	_cinematic_closing_playing = false
	_pending_victory_stats.clear()
	_pending_prologue_transition_to_ch01 = false
	_is_loaded = true
	_cleaned_up = false
	_is_paused = false
	_after_action_showing = false
	_hud_editor_open = false
	_pause_was_open_before_hud_editor = false
	_was_paused_before_hud_editor = false
	_reset_screen_feedback()

	if is_inside_tree():
		var tree: SceneTree = get_tree()
		if tree != null:
			tree.paused = false

	var cs: Node = _state()
	if cs != null and "current_chapter_id" in cs:
		cs.set("current_chapter_id", chapter_id)

	# 1. Apply atmospheric ACES lighting & sky preset (supports ch00_thao_truong + ch01..ch05)
	if is_instance_valid(_env_lighting):
		_env_lighting.apply_chapter_preset(chapter_id)

	# 2. Build chapter terrain, river, props, foliage, destructibles & ammo crates
	var build_result: Dictionary = {}
	if is_instance_valid(_level_builder) and _level_builder.has_method("build_chapter"):
		var res_var: Variant = _level_builder.call("build_chapter", _chapter_data, _ballistics)
		if res_var is Dictionary:
			build_result = res_var as Dictionary
	else:
		_ensure_fallback_floor()

	_destructibles_map.clear()
	var raw_dest: Variant = build_result.get("destructibles", {})
	if raw_dest is Dictionary:
		_destructibles_map = (raw_dest as Dictionary).duplicate()

	_register_ammo_crates(build_result.get("ammo_crates", []), _chapter_data.get("ammo_crates", []))

	# 3. Spawn PlayerController grounded onto terrain & wire LevelBuilder + Mortar + WeaponSystem
	var raw_p_spawn: Variant = build_result.get("player_spawn", _chapter_data.get("player_spawn", [0.0, 0.0, 0.0]))
	var p_spawn_raw: Vector3 = _arr_to_vec3(raw_p_spawn, Vector3.ZERO)
	var p_spawn: Vector3 = _ground_point(p_spawn_raw, 0.14)
	_spawn_player(p_spawn)

	# 4. Bind MortarDesignator & explicitly wire LevelBuilder + Mortar references onto Player & WeaponSystem
	if is_instance_valid(_mortar_designator):
		_mortar_designator.configure(_player, _ballistics)
	if is_instance_valid(_player):
		if _player.has_method("set_level_builder"):
			_player.call("set_level_builder", _level_builder)
		if _player.has_method("set_mortar_designator"):
			_player.call("set_mortar_designator", _mortar_designator)
		_wire_weapon_system_refs(_player.get_weapon_system())

	# 5. Spawn Tieu Doi 3 (3 SquadAIController allies) with full system references
	var raw_sq_spawns: Variant = build_result.get("squad_spawns", _chapter_data.get("squad_spawns", []))
	var sq_spawns: Array = raw_sq_spawns as Array if raw_sq_spawns is Array else []
	_spawn_squad(p_spawn, sq_spawns)

	# 6. Start MissionDirector (spawns chapter vehicles, target enemies & sequential objectives)
	if is_instance_valid(_mission_director):
		_mission_director.start_chapter(
			_chapter_data,
			_world_root,
			_level_builder,
			_player,
			_ballistics,
			_destructibles_map
		)

	# 7. Bind TacticalHUD, sync TouchControls layout, runtime settings & Firing Range weapon bar
	if is_instance_valid(_hud) and _hud.has_method("bind_battle_context"):
		_hud.call("bind_battle_context", _player, _mission_director)

	if cs != null and cs.has_method("apply_runtime_settings"):
		cs.call("apply_runtime_settings")

	if is_instance_valid(_pause_ui) and _pause_ui.has_method("close_panel"):
		_pause_ui.call("close_panel")
	if is_instance_valid(_after_action_ui) and _after_action_ui.has_method("hide_overlay"):
		_after_action_ui.call("hide_overlay")
	_close_hud_editor_silently()

	if is_instance_valid(_touch_overlay):
		if _touch_overlay.has_method("_sync_initial_campaign_state"):
			_touch_overlay.call("_sync_initial_campaign_state")
		if _touch_overlay.has_method("apply_hud_layout"):
			_touch_overlay.call("apply_hud_layout")
	_restore_gameplay_overlays_after_pause()

	# 8. Bind LevelBuilder indoor/outdoor acoustics & start chapter ambience + adaptive combat music
	var au: Node = _audio()
	if au != null:
		if au.has_method("set_level_builder"):
			au.call("set_level_builder", _level_builder)
		if au.has_method("start_chapter_ambience"):
			au.call("start_chapter_ambience", chapter_id)

	# 9. Configure Tier-1 In-Engine 3D CinematicSequencer & optionally launch Opening Vignette
	if is_instance_valid(_cinematic_sequencer) and _cinematic_sequencer.has_method("configure"):
		var cin_cfg: Dictionary = _build_cinematic_chapter_data(_chapter_data, _prologue_mode)
		_cinematic_sequencer.call("configure", cin_cfg, _player, _world_root, _squad, _env_lighting)
		if play_opening_cinematic and _cinematic_sequencer.has_method("has_sequence") and bool(_cinematic_sequencer.call("has_sequence", "opening")):
			_cinematic_sequencer.call("play_sequence", "opening")

	return true


func cleanup_level() -> void:
	if _cleaned_up and not _is_loaded and not is_instance_valid(_player) and _squad.is_empty():
		return
	_cleaned_up = true
	_is_loaded = false
	_is_paused = false
	_after_action_showing = false
	_prologue_mode = false
	_cinematics_enabled_for_run = false
	_cinematic_active = false
	_cinematic_skip_key_held = false
	_cinematic_local_skip_active = false
	_cinematic_look_finger = -1
	_cinematic_closing_playing = false
	_pending_victory_stats.clear()
	_pending_prologue_transition_to_ch01 = false
	_close_hud_editor_silently()

	if is_instance_valid(_cinematic_sequencer) and _cinematic_sequencer.has_method("reset"):
		_cinematic_sequencer.call("reset")

	if is_inside_tree():
		var tree: SceneTree = get_tree()
		if tree != null:
			tree.paused = false

	if is_instance_valid(_mission_director):
		_mission_director.cleanup_mission()

	if is_instance_valid(_mortar_designator):
		_mortar_designator.cancel_designator()

	if is_instance_valid(_ballistics):
		_ballistics.clear_all_projectiles()

	if is_instance_valid(_vfx_manager) and _vfx_manager.has_method("clear_all_vfx"):
		_vfx_manager.call("clear_all_vfx")

	if is_instance_valid(_env_lighting):
		_env_lighting.clear_flares()

	var au_clean: Node = _audio()
	if au_clean != null and au_clean.has_method("set_level_builder"):
		au_clean.call("set_level_builder", null)

	if is_instance_valid(_level_builder) and _level_builder.has_method("clear_level"):
		_level_builder.call("clear_level")

	if is_instance_valid(_fallback_floor):
		var pf: Node = _fallback_floor.get_parent()
		if pf != null:
			pf.remove_child(_fallback_floor)
		_fallback_floor.queue_free()
		_fallback_floor = null

	for sq in _squad:
		if is_instance_valid(sq):
			sq.is_dead = true
			sq.set_physics_process(false)
			sq.set_process(false)
			sq.visible = false
			if sq.is_in_group("squad"):
				sq.remove_from_group("squad")
			var sq_parent: Node = sq.get_parent()
			if sq_parent != null:
				sq_parent.remove_child(sq)
			sq.queue_free()
	_squad.clear()

	if is_instance_valid(_hud) and _hud.has_method("bind_battle_context"):
		_hud.call("bind_battle_context", null, null)

	if is_instance_valid(_player):
		_player.set_physics_process(false)
		_player.set_process(false)
		_player.visible = false
		if _player.is_in_group("player"):
			_player.remove_from_group("player")
		var pl_parent: Node = _player.get_parent()
		if pl_parent != null:
			pl_parent.remove_child(_player)
		_player.queue_free()
		_player = null

	_destructibles_map.clear()
	_ammo_crates.clear()
	_chapter_data.clear()
	_reset_screen_feedback()

	if is_instance_valid(_hud) and _hud.has_method("reset_hud_state"):
		_hud.call("reset_hud_state")
	if is_instance_valid(_range_weapon_bar):
		_range_weapon_bar.reset_input_state()
		_range_weapon_bar.visible = false
	if is_instance_valid(_pause_ui):
		_pause_ui.visible = false
	if is_instance_valid(_after_action_ui) and _after_action_ui.has_method("hide_overlay"):
		_after_action_ui.call("hide_overlay")


func get_player() -> PlayerController:
	return _player


func get_mission_director() -> MissionDirector:
	return _mission_director


func get_squad() -> Array:
	var out: Array = []
	for sq in _squad:
		if is_instance_valid(sq):
			out.append(sq)
	return out


func get_level_builder() -> Node:
	return _level_builder


func get_hud() -> Control:
	return _hud


func get_pause_ui() -> Control:
	return _pause_ui


func get_after_action_ui() -> Control:
	return _after_action_ui


func get_range_weapon_bar() -> Control:
	return _range_weapon_bar


func get_squad_wheel() -> Control:
	return _squad_wheel


func get_touch_controls() -> Control:
	return _touch_overlay


func get_hud_layout_editor() -> Control:
	return _hud_layout_editor


func get_environment_lighting() -> EnvironmentLighting:
	return _env_lighting


func get_ballistics() -> ProjectileBallistics:
	return _ballistics


func get_vfx_manager() -> CombatVFXManager:
	return _vfx_manager


func get_mortar_designator() -> MortarDesignator:
	return _mortar_designator


func get_cinematic_sequencer() -> Node:
	return _cinematic_sequencer if is_instance_valid(_cinematic_sequencer) else null


func get_sector_director() -> Node:
	if is_instance_valid(_mission_director):
		if _mission_director.has_method("get_sector_director"):
			var sd_v: Variant = _mission_director.call("get_sector_director")
			if sd_v is Node and is_instance_valid(sd_v):
				return sd_v as Node
		var found_sd: Node = _mission_director.find_child("SectorDirector", true, false)
		if is_instance_valid(found_sd):
			return found_sd
	return find_child("SectorDirector", true, false)


func get_roe_sanctuary_zone() -> Node:
	if is_instance_valid(_mission_director):
		if _mission_director.has_method("get_roe_sanctuary_zone"):
			var roe_v: Variant = _mission_director.call("get_roe_sanctuary_zone")
			if roe_v is Node and is_instance_valid(roe_v):
				return roe_v as Node
		var found_roe: Node = _mission_director.find_child("ROESanctuaryZone", true, false)
		if is_instance_valid(found_roe):
			return found_roe
	return find_child("ROESanctuaryZone", true, false)


func is_prologue_mode() -> bool:
	return _prologue_mode


func set_cinematics_enabled_for_run(enabled: bool) -> void:
	_cinematics_enabled_for_run = enabled


func is_cinematics_enabled_for_run() -> bool:
	return _cinematics_enabled_for_run


func get_chapter_id() -> String:
	return _chapter_id


func toggle_pause() -> void:
	if not _is_loaded or _after_action_showing or not is_inside_tree():
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return

	if _hud_editor_open and is_instance_valid(_hud_layout_editor) and _hud_layout_editor.has_method("close_editor"):
		_hud_layout_editor.call("close_editor")
		return

	if _is_paused:
		_is_paused = false
		tree.paused = false
		if is_instance_valid(_pause_ui) and _pause_ui.has_method("close_panel"):
			_pause_ui.call("close_panel")
		_restore_gameplay_overlays_after_pause()
	else:
		_is_paused = true
		tree.paused = true
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_hide_gameplay_overlays_for_pause()
		if is_instance_valid(_pause_ui) and _pause_ui.has_method("open_pause"):
			_pause_ui.call("open_pause", true)


# ==============================================================================
# SYSTEM & 5-LAYER UI STACK CONSTRUCTION
# ==============================================================================

func _ensure_systems_and_ui() -> void:
	if _systems_built:
		return
	_systems_built = true

	_world_root = Node3D.new()
	_world_root.name = "WorldRoot"
	add_child(_world_root)

	_env_lighting = EnvironmentLighting.new()
	_env_lighting.name = "EnvironmentLighting"
	_world_root.add_child(_env_lighting)
	if not _env_lighting.is_in_group("environment_lighting"):
		_env_lighting.add_to_group("environment_lighting")

	if ResourceLoader.exists(LEVEL_BUILDER_PATH):
		var lb_res: Resource = load(LEVEL_BUILDER_PATH)
		if lb_res is GDScript:
			var lb_inst: Variant = (lb_res as GDScript).new()
			if lb_inst is Node:
				_level_builder = lb_inst as Node
				_level_builder.name = "LevelBuilder"
				_world_root.add_child(_level_builder)
				if not _level_builder.is_in_group("level_builder"):
					_level_builder.add_to_group("level_builder")

	_ballistics = ProjectileBallistics.new()
	_ballistics.name = "ProjectileBallistics"
	_world_root.add_child(_ballistics)
	if not _ballistics.is_in_group("projectile_ballistics"):
		_ballistics.add_to_group("projectile_ballistics")

	_vfx_manager = CombatVFXManager.new()
	_vfx_manager.name = "CombatVFXManager"
	_world_root.add_child(_vfx_manager)
	if not _vfx_manager.is_in_group("vfx_manager"):
		_vfx_manager.add_to_group("vfx_manager")
	if not _vfx_manager.is_in_group("combat_vfx"):
		_vfx_manager.add_to_group("combat_vfx")

	_entities_root = Node3D.new()
	_entities_root.name = "EntitiesRoot"
	_world_root.add_child(_entities_root)

	_mortar_designator = MortarDesignator.new()
	_mortar_designator.name = "MortarDesignator"
	add_child(_mortar_designator)
	if not _mortar_designator.is_in_group("mortar_designator"):
		_mortar_designator.add_to_group("mortar_designator")

	_mission_director = MissionDirector.new()
	_mission_director.name = "MissionDirector"
	add_child(_mission_director)
	if not _mission_director.is_in_group("mission_director"):
		_mission_director.add_to_group("mission_director")

	if ResourceLoader.exists(CINEMATIC_SEQUENCER_PATH):
		var cs_res: Resource = load(CINEMATIC_SEQUENCER_PATH)
		if cs_res is GDScript:
			var cs_inst: Variant = (cs_res as GDScript).new()
			if cs_inst is Node:
				_cinematic_sequencer = cs_inst as Node
				_cinematic_sequencer.name = "CinematicSequencer"
				_cinematic_sequencer.process_mode = Node.PROCESS_MODE_INHERIT
				add_child(_cinematic_sequencer)
				if not _cinematic_sequencer.is_in_group("cinematic_sequencer"):
					_cinematic_sequencer.add_to_group("cinematic_sequencer")

	_build_ui_stack()


func _build_ui_stack() -> void:
	# Layer 1: Fullscreen Combat Screen Feedback Shader
	_layer_feedback = CanvasLayer.new()
	_layer_feedback.name = "ScreenFeedbackLayer"
	_layer_feedback.layer = 1
	add_child(_layer_feedback)

	_feedback_rect = ColorRect.new()
	_feedback_rect.name = "ScreenFeedbackRect"
	_feedback_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_feedback_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feedback_rect.color = Color(1.0, 1.0, 1.0, 1.0)
	if ResourceLoader.exists(SCREEN_FEEDBACK_SHADER_PATH):
		var sh: Shader = load(SCREEN_FEEDBACK_SHADER_PATH) as Shader
		if sh != null:
			_feedback_mat = ShaderMaterial.new()
			_feedback_mat.shader = sh
			_feedback_rect.material = _feedback_mat
			_push_feedback_uniforms()
	else:
		_feedback_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_layer_feedback.add_child(_feedback_rect)

	# Layer 2: TacticalHUD
	_layer_hud = CanvasLayer.new()
	_layer_hud.name = "TacticalHUDLayer"
	_layer_hud.layer = 2
	add_child(_layer_hud)

	_hud = _instantiate_control_script(TACTICAL_HUD_PATH, "TacticalHUD")
	if is_instance_valid(_hud):
		_layer_hud.add_child(_hud)
		if not _hud.resized.is_connected(_update_range_weapon_bar_layout):
			_hud.resized.connect(_update_range_weapon_bar_layout)

	# Firing Range 5-Weapon Quick-Swap Bar (visible ONLY on ch00_thao_truong)
	_range_weapon_bar = RangeWeaponBar.new()
	_layer_hud.add_child(_range_weapon_bar)
	_range_weapon_bar.weapon_selected.connect(_on_range_weapon_bar_selected)
	_update_range_weapon_bar_layout()

	# Layer 3: Mobile TouchControlsOverlay
	_layer_touch = CanvasLayer.new()
	_layer_touch.name = "TouchControlsLayer"
	_layer_touch.layer = 3
	add_child(_layer_touch)

	_touch_overlay = _instantiate_control_script(TOUCH_CONTROLS_PATH, "TouchControlsOverlay")
	if is_instance_valid(_touch_overlay):
		_layer_touch.add_child(_touch_overlay)
		if _touch_overlay.has_method("set_excluded_rect_provider"):
			_touch_overlay.call("set_excluded_rect_provider", Callable(self, "_get_touch_excluded_rects"))

	# Layer 4: Harmless Disabled SquadWheel Stub (SquadCommandWheel replaced by 1-Tap Tactical Ping)
	_layer_wheel = CanvasLayer.new()
	_layer_wheel.name = "SquadCommandWheelLayer"
	_layer_wheel.layer = 4
	_layer_wheel.visible = false
	add_child(_layer_wheel)

	_squad_wheel = Control.new()
	_squad_wheel.name = "SquadCommandWheelDisabledStub"
	_squad_wheel.visible = false
	_squad_wheel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_squad_wheel.set_process(false)
	_squad_wheel.set_physics_process(false)
	_squad_wheel.set_process_input(false)
	_squad_wheel.set_process_unhandled_input(false)
	_squad_wheel.set_process_unhandled_key_input(false)
	_layer_wheel.add_child(_squad_wheel)

	# Layer 5: Pause & Settings + After-Action Briefing Modal (runs while paused!)
	_layer_modals = CanvasLayer.new()
	_layer_modals.name = "OverlayModalsLayer"
	_layer_modals.layer = 5
	_layer_modals.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_layer_modals)

	_pause_ui = _instantiate_control_script(PAUSE_UI_PATH, "PauseAndSettingsUI")
	if is_instance_valid(_pause_ui):
		_pause_ui.process_mode = Node.PROCESS_MODE_ALWAYS
		_layer_modals.add_child(_pause_ui)
		if _pause_ui.has_signal("closed"):
			_pause_ui.connect("closed", _on_pause_ui_closed)
		if _pause_ui.has_method("close_panel"):
			_pause_ui.call("close_panel")

	_after_action_ui = _instantiate_control_script(BRIEFING_UI_PATH, "AfterActionUI")
	if is_instance_valid(_after_action_ui):
		_after_action_ui.process_mode = Node.PROCESS_MODE_ALWAYS
		_layer_modals.add_child(_after_action_ui)
		if _after_action_ui.has_signal("back_to_menu_requested"):
			_after_action_ui.connect("back_to_menu_requested", _on_after_action_back_to_menu)
		if _after_action_ui.has_signal("briefing_confirmed"):
			_after_action_ui.connect("briefing_confirmed", _on_after_action_confirmed)
		if _after_action_ui.has_method("hide_overlay"):
			_after_action_ui.call("hide_overlay")

	# Layer 40: Live Interactive HUDLayoutEditorUI Modal (initially hidden, runs while paused!)
	_layer_hud_editor = CanvasLayer.new()
	_layer_hud_editor.name = "HUDLayoutEditorLayer"
	_layer_hud_editor.layer = 40
	_layer_hud_editor.process_mode = Node.PROCESS_MODE_ALWAYS
	_layer_hud_editor.visible = false
	add_child(_layer_hud_editor)

	_hud_layout_editor = _instantiate_control_script(HUD_LAYOUT_EDITOR_PATH, "HUDLayoutEditorUI")
	if is_instance_valid(_hud_layout_editor):
		_hud_layout_editor.process_mode = Node.PROCESS_MODE_ALWAYS
		_hud_layout_editor.visible = false
		_layer_hud_editor.add_child(_hud_layout_editor)
		if _hud_layout_editor.has_signal("editor_closed"):
			_hud_layout_editor.connect("editor_closed", _on_hud_editor_closed)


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


func _ensure_fallback_floor() -> void:
	if is_instance_valid(_fallback_floor):
		return
	_fallback_floor = StaticBody3D.new()
	_fallback_floor.name = "FallbackTerrainFloor"
	_fallback_floor.collision_layer = GameConstants.LAYER_WORLD_STATIC
	_fallback_floor.collision_mask = 0

	var col: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(320.0, 2.0, 320.0)
	col.shape = box
	col.position = Vector3(0.0, -1.0, 0.0)
	_fallback_floor.add_child(col)

	var mi: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(320.0, 320.0)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.28, 0.24, 0.16)
	mat.roughness = 0.92
	mi.mesh = pm
	mi.material_override = mat
	_fallback_floor.add_child(mi)

	_world_root.add_child(_fallback_floor)


# ==============================================================================
# ENTITY SPAWNING (PLAYER, SQUAD & AMMO CRATES)
# ==============================================================================

func _spawn_player(spawn_pos: Vector3) -> void:
	_player = PlayerController.new()
	_player.name = "Player_QUAN31"
	_entities_root.add_child(_player)
	_player.global_position = spawn_pos

	# Orient player cleanly toward explicit chapter yaw or first objective
	var yaw_rad: float = 0.0
	if _chapter_data.has("player_yaw_deg"):
		yaw_rad = deg_to_rad(float(_chapter_data.get("player_yaw_deg", 0.0)))
	else:
		var objs: Variant = _chapter_data.get("objectives", [])
		if objs is Array and (objs as Array).size() > 0:
			var first_obj: Variant = (objs as Array)[0]
			if first_obj is Dictionary:
				var tpos: Vector3 = _arr_to_vec3((first_obj as Dictionary).get("target_pos", [0.0, 0.0, -30.0]), Vector3(0.0, 0.0, -30.0))
				var delta_xz: Vector3 = Vector3(tpos.x - spawn_pos.x, 0.0, tpos.z - spawn_pos.z)
				if delta_xz.length_squared() > 4.0:
					yaw_rad = atan2(-delta_xz.x, -delta_xz.z)
	_player.rotation.y = yaw_rad

	_last_player_hp = _player.current_hp
	_last_player_max_hp = maxf(_player.max_hp, 1.0)

	# Wire LevelBuilder & MortarDesignator onto PlayerController immediately
	if _player.has_method("set_level_builder"):
		_player.call("set_level_builder", _level_builder)
	if _player.has_method("set_mortar_designator"):
		_player.call("set_mortar_designator", _mortar_designator)

	# CRITICAL: Honor the player's Menu Loadout choice from CampaignState (NEVER overwrite with chapter default_loadout!)
	var ws: WeaponSystem = _player.get_weapon_system()
	if is_instance_valid(ws):
		_wire_weapon_system_refs(ws)
		var prim: String = ""
		var sec: String = ""
		var cs: Node = _state()
		if cs != null:
			var cs_p: Variant = cs.get("selected_primary_weapon")
			if cs_p != null:
				prim = str(cs_p).strip_edges().to_lower()
			var cs_s: Variant = cs.get("selected_secondary_weapon")
			if cs_s != null:
				sec = str(cs_s).strip_edges().to_lower()
		if not _is_valid_weapon_id(prim):
			prim = GameConstants.WEAPON_AKM
		if not _is_valid_weapon_id(sec):
			sec = GameConstants.WEAPON_B41
		ws.configure_loadout(prim, sec)


func _is_valid_weapon_id(weapon_id: String) -> bool:
	if weapon_id.is_empty():
		return false
	var cat: Node = _catalog()
	if cat != null and cat.has_method("get_weapon"):
		var raw: Variant = cat.call("get_weapon", weapon_id)
		if raw is Dictionary and not (raw as Dictionary).is_empty():
			return true
	var known_ids: Array[String] = [
		GameConstants.WEAPON_AKM,
		GameConstants.WEAPON_RPD,
		GameConstants.WEAPON_B41,
		GameConstants.WEAPON_M79,
		GameConstants.WEAPON_K54,
	]
	return known_ids.has(weapon_id)


func _wire_weapon_system_refs(ws: WeaponSystem) -> void:
	if not is_instance_valid(ws):
		return
	ws.set_ballistics_ref(_ballistics)
	if is_instance_valid(_player):
		ws.set_player_exclude_rid(_player.get_rid())
	if is_instance_valid(_vfx_manager):
		if ws.has_method("set_vfx_manager"):
			ws.call("set_vfx_manager", _vfx_manager)
		elif "_vfx_manager" in ws:
			ws.set("_vfx_manager", _vfx_manager)
	if is_instance_valid(_mortar_designator):
		if ws.has_method("set_mortar_designator"):
			ws.call("set_mortar_designator", _mortar_designator)
		elif "_mortar_designator" in ws:
			ws.set("_mortar_designator", _mortar_designator)


func _spawn_squad(player_spawn: Vector3, squad_spawns: Array) -> void:
	_squad.clear()
	var profiles: Array[Dictionary] = _resolve_squad_profiles()

	for i in range(profiles.size()):
		var prof: Dictionary = profiles[i]
		var sq_pos: Vector3 = Vector3.ZERO
		if i < squad_spawns.size():
			sq_pos = _arr_to_vec3(squad_spawns[i], Vector3.ZERO)
		else:
			var form_off: Vector3 = _arr_to_vec3(prof.get("formation_offset", [float(i - 1) * 2.6, 0.0, 2.5]), Vector3(float(i - 1) * 2.6, 0.0, 2.5))
			sq_pos = player_spawn + form_off
		var grounded_sq: Vector3 = _ground_point(sq_pos, 0.12)

		var sq: SquadAIController = SquadAIController.new()
		_entities_root.add_child(sq)
		sq.global_position = grounded_sq
		sq.configure_member(prof, _player, _ballistics)
		if is_instance_valid(_level_builder):
			if sq.has_method("set_level_builder"):
				sq.call("set_level_builder", _level_builder)
			elif "_level_builder_ref" in sq:
				sq.set("_level_builder_ref", _level_builder)
		if is_instance_valid(_mission_director):
			if sq.has_method("set_mission_director"):
				sq.call("set_mission_director", _mission_director)
			elif "_mission_director_ref" in sq:
				sq.set("_mission_director_ref", _mission_director)
		_squad.append(sq)


func _resolve_squad_profiles() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var cat: Node = _catalog()
	if cat != null:
		var members_v: Variant = cat.get("squad_members")
		if members_v is Array and (members_v as Array).size() > 0:
			for item in (members_v as Array):
				if item is Dictionary:
					out.append((item as Dictionary).duplicate(true))
	if not out.is_empty():
		return out

	return [
		{
			"id": "hung_30",
			"callsign": "HUNG-30",
			"full_name": "Trung si Le Van Hung",
			"role": GameConstants.ROLE_LEADER,
			"weapon_id": GameConstants.WEAPON_AKM,
			"model_path": "res://assets/models/characters/soldier_vn_body.glb",
			"max_hp": 150.0,
			"formation_offset": [-2.6, 0.0, 2.2],
		},
		{
			"id": "nam_32",
			"callsign": "NAM-32",
			"full_name": "Binh nhat Nguyen Hoang Nam",
			"role": GameConstants.ROLE_SUPPORT,
			"weapon_id": GameConstants.WEAPON_RPD,
			"model_path": "res://assets/models/characters/soldier_vn_body.glb",
			"max_hp": 165.0,
			"formation_offset": [2.8, 0.0, 2.4],
		},
		{
			"id": "dung_33",
			"callsign": "DUNG-33",
			"full_name": "Binh nhat Pham Duc Dung",
			"role": GameConstants.ROLE_ENGINEER_MEDIC,
			"weapon_id": GameConstants.WEAPON_B41,
			"model_path": "res://assets/models/characters/soldier_vn_body.glb",
			"max_hp": 155.0,
			"formation_offset": [0.2, 0.0, 3.6],
		},
	]


func _register_ammo_crates(built_crates: Variant, chapter_crates: Variant) -> void:
	_ammo_crates.clear()
	var source: Array = []
	if built_crates is Array and (built_crates as Array).size() > 0:
		source = built_crates as Array
	elif chapter_crates is Array:
		source = chapter_crates as Array

	for item in source:
		if item is Node3D and is_instance_valid(item):
			var n3: Node3D = item as Node3D
			_ammo_crates.append({
				"node": n3,
				"pos": n3.global_position if n3.is_inside_tree() else n3.position,
				"used": false,
			})
		elif item is Dictionary:
			var d: Dictionary = item as Dictionary
			var n_v: Variant = d.get("node", null)
			var node_ref: Node3D = n_v as Node3D if (n_v is Node3D and is_instance_valid(n_v)) else null
			var pos_v: Vector3 = Vector3.ZERO
			if node_ref != null:
				pos_v = node_ref.global_position if node_ref.is_inside_tree() else node_ref.position
			else:
				pos_v = _ground_point(_arr_to_vec3(d.get("pos", d.get("position", [0.0, 0.0, 0.0])), Vector3.ZERO), 0.0)
			_ammo_crates.append({
				"node": node_ref,
				"pos": pos_v,
				"used": bool(d.get("used", false)),
			})
		elif item is Vector3 or item is Array:
			var p: Vector3 = _ground_point(_arr_to_vec3(item, Vector3.ZERO), 0.0)
			_ammo_crates.append({
				"node": null,
				"pos": p,
				"used": false,
			})


# ==============================================================================
# FRAME UPDATE: SCREEN FEEDBACK, AMMO RESUPPLY & INPUT SHORTCUTS
# ==============================================================================

func _input(event: InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventMouseMotion) and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if not _is_loaded or _is_paused or _after_action_showing:
		return
	if not _is_cinematic_playing():
		return

	var vp: Viewport = get_viewport()
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		var is_skip_key: bool = (
			ke.keycode == KEY_SPACE
			or ke.physical_keycode == KEY_SPACE
			or ke.keycode == KEY_ESCAPE
			or ke.physical_keycode == KEY_ESCAPE
		)
		if is_skip_key:
			_cinematic_skip_key_held = ke.pressed
			if vp != null:
				vp.set_input_as_handled()
		return

	# Semi-Free Look touch drag during Tier-1 cinematics (while TouchControlsOverlay is hidden)
	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if not is_finite(st.position.x) or not is_finite(st.position.y):
			return
		var skip_rect: Rect2 = Rect2()
		if is_instance_valid(_hud) and _hud.has_method("get_skip_button_rect"):
			var sr_v: Variant = _hud.call("get_skip_button_rect")
			if sr_v is Rect2:
				skip_rect = (sr_v as Rect2).grow(12.0)
		var local_pt: Vector2 = _hud.get_global_transform_with_canvas().affine_inverse() * st.position if is_instance_valid(_hud) else st.position
		if st.pressed:
			if _cinematic_look_finger == -1 and not skip_rect.has_point(local_pt):
				_cinematic_look_finger = st.index
				_cinematic_look_last_pos = st.position
		elif st.index == _cinematic_look_finger:
			_cinematic_look_finger = -1
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		if sd.index == _cinematic_look_finger and is_finite(sd.position.x) and is_finite(sd.position.y):
			var delta_px: Vector2 = sd.position - _cinematic_look_last_pos
			_cinematic_look_last_pos = sd.position
			delta_px = Vector2(clampf(delta_px.x, -160.0, 160.0), clampf(delta_px.y, -160.0, 160.0))
			var eb: Node = _eb()
			if eb != null and eb.has_signal("touch_look_delta"):
				eb.emit_signal("touch_look_delta", delta_px)


func _unhandled_input(event: InputEvent) -> void:
	if not _is_loaded or _after_action_showing:
		return
	var vp: Viewport = get_viewport()
	if vp != null and vp.is_input_handled():
		return
	if _is_cinematic_playing():
		return

	var is_pause_press: bool = InputMap.has_action(&"pause_menu") and event.is_action_pressed(&"pause_menu")
	if not is_pause_press and event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		is_pause_press = ke.pressed and not ke.echo and (ke.keycode == KEY_ESCAPE or ke.physical_keycode == KEY_ESCAPE)
	if is_pause_press:
		toggle_pause()
		if vp != null:
			vp.set_input_as_handled()
		return

	if not _is_paused and _chapter_id == GameConstants.SANDBOX_CHAPTER_ID:
		var is_range_swap: bool = (not event.is_echo()) and InputMap.has_action(&"range_swap_weapon") and event.is_action_pressed(&"range_swap_weapon")
		if not is_range_swap and event is InputEventKey:
			var rke: InputEventKey = event as InputEventKey
			is_range_swap = rke.pressed and not rke.echo and (rke.keycode == KEY_U or rke.physical_keycode == KEY_U)
		if is_range_swap:
			_cycle_range_weapon()
			if vp != null:
				vp.set_input_as_handled()
			return


func _process(delta: float) -> void:
	if not _is_loaded:
		return
	if _is_cinematic_playing() and not _is_paused:
		var hud_skip_held: bool = is_instance_valid(_hud) and _hud.has_method("is_skip_button_held") and bool(_hud.call("is_skip_button_held"))
		var holding_skip: bool = _cinematic_skip_key_held or hud_skip_held
		var prog: float = 0.0
		if holding_skip:
			_cinematic_local_skip_active = true
			if _cinematic_sequencer.has_method("update_hold_skip"):
				prog = float(_cinematic_sequencer.call("update_hold_skip", true, delta))
		elif _cinematic_local_skip_active:
			if _cinematic_sequencer.has_method("update_hold_skip"):
				prog = float(_cinematic_sequencer.call("update_hold_skip", false, delta))
			if prog <= 0.001:
				_cinematic_local_skip_active = false
		elif _cinematic_sequencer.has_method("get_skip_progress"):
			prog = float(_cinematic_sequencer.call("get_skip_progress"))
		if is_instance_valid(_hud) and _hud.has_method("set_cinematic_skip_progress"):
			_hud.call("set_cinematic_skip_progress", prog)
	_update_screen_feedback(delta)
	_update_ammo_crate_resupply()


func _is_cinematic_playing() -> bool:
	return is_instance_valid(_cinematic_sequencer) and _cinematic_sequencer.has_method("is_playing") and bool(_cinematic_sequencer.call("is_playing"))


func _build_cinematic_chapter_data(raw_data: Dictionary, use_prologue: bool) -> Dictionary:
	var cfg: Dictionary = raw_data.duplicate(true)
	if use_prologue:
		var pro_v: Variant = cfg.get("prologue_cinematics", null)
		if pro_v is Dictionary and not (pro_v as Dictionary).is_empty():
			cfg["cinematics"] = (pro_v as Dictionary).duplicate(true)
	var cin_v: Variant = cfg.get("cinematics", null)
	if not (cin_v is Dictionary) or (cin_v as Dictionary).is_empty():
		var cat: Node = _catalog()
		if cat != null and cat.has_method("get_chapter_stage_b_manifest"):
			var mf_v: Variant = cat.call("get_chapter_stage_b_manifest", _chapter_id)
			if mf_v is Dictionary and (mf_v as Dictionary).has("cinematics"):
				cfg["cinematics"] = ((mf_v as Dictionary).get("cinematics", {}) as Dictionary).duplicate(true)
	# Normalize schema aliases (landing_player_pos -> end_player_pos, dawn_transition.duration_sec -> dawn_transition_sec)
	var final_cin_v: Variant = cfg.get("cinematics", null)
	if final_cin_v is Dictionary:
		var final_cin: Dictionary = final_cin_v as Dictionary
		for key_v in final_cin.keys():
			var seq_v: Variant = final_cin[key_v]
			if not (seq_v is Dictionary):
				continue
			var seq_d: Dictionary = seq_v as Dictionary
			if seq_d.has("landing_player_pos") and not seq_d.has("end_player_pos"):
				seq_d["end_player_pos"] = seq_d["landing_player_pos"]
			if seq_d.has("landing_player_yaw_deg") and not seq_d.has("end_player_yaw_deg"):
				seq_d["end_player_yaw_deg"] = seq_d["landing_player_yaw_deg"]
			if seq_d.has("dawn_transition") and seq_d["dawn_transition"] is Dictionary and not seq_d.has("dawn_transition_sec"):
				seq_d["dawn_transition_sec"] = float((seq_d["dawn_transition"] as Dictionary).get("duration_sec", 12.0))
	return cfg


func _update_ammo_crate_resupply() -> void:
	if _ammo_crates.is_empty() or not is_instance_valid(_player) or _player.is_downed:
		return

	var p_pos: Vector3 = _player.global_position
	var max_r_sq: float = AMMO_CRATE_PICKUP_RANGE * AMMO_CRATE_PICKUP_RANGE

	for entry in _ammo_crates:
		if bool(entry.get("used", false)):
			continue
		var c_pos: Vector3 = entry.get("pos", Vector3.ZERO) as Vector3
		var node_v: Variant = entry.get("node", null)
		if node_v is Node3D and is_instance_valid(node_v):
			var n3: Node3D = node_v as Node3D
			c_pos = n3.global_position
			entry["pos"] = c_pos

		var dx: float = p_pos.x - c_pos.x
		var dz: float = p_pos.z - c_pos.z
		var dy: float = absf(p_pos.y - c_pos.y)
		if (dx * dx + dz * dz) <= max_r_sq and dy <= 2.6:
			entry["used"] = true
			if node_v is Node3D and is_instance_valid(node_v):
				var crate_n: Node3D = node_v as Node3D
				crate_n.set_meta("used", true)
				crate_n.scale = Vector3(0.95, 0.80, 0.95)

			var ws: WeaponSystem = _player.get_weapon_system()
			if is_instance_valid(ws):
				ws.resupply_ammo(1.0)

			var au: Node = _audio()
			if au != null and au.has_method("play_reload"):
				au.call("play_reload", GameConstants.WEAPON_AKM)

			_heal_alpha = maxf(_heal_alpha, 0.36)

			var eb: Node = _eb()
			if eb != null:
				eb.emit_signal(
					"radio_message",
					"Hạ sĩ Trần Minh Quân",
					"QUAN-31",
					"Đã bổ sung đầy đủ đạn dược và lựu đạn từ hòm tiếp tế!",
					3.8,
					1
				)
			break


func _update_screen_feedback(delta: float) -> void:
	if _feedback_mat == null:
		return

	# Low-HP sustained crimson vignette + transient hit spike
	var hp_ratio: float = clampf(_last_player_hp / maxf(_last_player_max_hp, 1.0), 0.0, 1.0)
	var low_hp_base: float = clampf((0.40 - hp_ratio) / 0.40, 0.0, 1.0) * 0.72
	if is_instance_valid(_player) and _player.is_downed:
		low_hp_base = 0.85

	_damage_spike = maxf(_damage_spike - delta * 1.45, 0.0)
	var target_dmg: float = clampf(maxf(low_hp_base, _damage_spike), 0.0, 1.0)
	var dmg_rate: float = 10.0 if target_dmg > _damage_alpha else 3.2
	_damage_alpha = move_toward(_damage_alpha, target_dmg, delta * dmg_rate)

	var sup_rate: float = 5.5 if _target_suppression > _suppression_alpha else 2.2
	_suppression_alpha = move_toward(_suppression_alpha, _target_suppression, delta * sup_rate)

	_flash_alpha = maxf(_flash_alpha - delta * 1.85, 0.0)
	_heal_alpha = maxf(_heal_alpha - delta * 1.25, 0.0)
	_ads_vignette = move_toward(_ads_vignette, _target_ads_vignette, delta * 7.5)

	if _hit_dir_alpha > 0.0:
		_hit_dir_alpha = maxf(_hit_dir_alpha - delta * 0.85, 0.0)
		if _has_hit_origin and is_instance_valid(_player):
			_hit_dir_angle = _compute_hit_direction_angle(_last_hit_world_origin)

	_push_feedback_uniforms()


func _push_feedback_uniforms() -> void:
	if _feedback_mat == null:
		return
	_feedback_mat.set_shader_parameter("damage_alpha", clampf(_damage_alpha, 0.0, 1.0))
	_feedback_mat.set_shader_parameter("suppression_alpha", clampf(_suppression_alpha, 0.0, 1.0))
	_feedback_mat.set_shader_parameter("flash_alpha", clampf(_flash_alpha, 0.0, 1.0))
	_feedback_mat.set_shader_parameter("heal_alpha", clampf(_heal_alpha, 0.0, 1.0))
	_feedback_mat.set_shader_parameter("ads_vignette", clampf(_ads_vignette, 0.0, 1.0))
	_feedback_mat.set_shader_parameter("hit_dir_angle", _hit_dir_angle)
	_feedback_mat.set_shader_parameter("hit_dir_alpha", clampf(_hit_dir_alpha, 0.0, 1.0))


func _reset_screen_feedback() -> void:
	_damage_alpha = 0.0
	_damage_spike = 0.0
	_suppression_alpha = 0.0
	_target_suppression = 0.0
	_flash_alpha = 0.0
	_heal_alpha = 0.0
	_ads_vignette = 0.0
	_target_ads_vignette = 0.0
	_hit_dir_angle = 0.0
	_hit_dir_alpha = 0.0
	_last_hit_world_origin = Vector3.ZERO
	_has_hit_origin = false
	_last_player_hp = 100.0
	_last_player_max_hp = 100.0
	_push_feedback_uniforms()


func _compute_hit_direction_angle(origin: Vector3) -> float:
	if not is_instance_valid(_player):
		return 0.0
	var to_src: Vector3 = origin - _player.global_position
	to_src.y = 0.0
	if to_src.length_squared() < 0.001:
		return 0.0
	var fwd: Vector3 = -_player.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.0001 else Vector3.FORWARD
	var right: Vector3 = _player.global_transform.basis.x
	right.y = 0.0
	right = right.normalized() if right.length_squared() > 0.0001 else Vector3.RIGHT
	return atan2(to_src.dot(right), to_src.dot(fwd))


# ==============================================================================
# LIVE HUD LAYOUT EDITOR LIFECYCLE
# ==============================================================================

func _on_request_open_hud_editor() -> void:
	if not _is_loaded or _after_action_showing or _hud_editor_open:
		return
	if not is_instance_valid(_hud_layout_editor):
		return

	_pause_was_open_before_hud_editor = is_instance_valid(_pause_ui) and _pause_ui.visible
	_was_paused_before_hud_editor = _is_paused

	# Pause battle if not already paused
	if not _is_paused:
		_is_paused = true
		if is_inside_tree():
			var tree: SceneTree = get_tree()
			if tree != null:
				tree.paused = true
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_hide_gameplay_overlays_for_pause()

	# Hide PauseAndSettingsUI temporarily without emitting its closed signal
	if is_instance_valid(_pause_ui):
		_pause_ui.visible = false

	_hud_editor_open = true
	if is_instance_valid(_layer_hud_editor):
		_layer_hud_editor.visible = true
	if _hud_layout_editor.has_method("open_editor"):
		_hud_layout_editor.call("open_editor")


func _on_hud_editor_closed() -> void:
	_hud_editor_open = false
	if is_instance_valid(_layer_hud_editor):
		_layer_hud_editor.visible = false

	# Apply any moved/resized/hidden controls to live TouchControlsOverlay immediately
	if is_instance_valid(_touch_overlay) and _touch_overlay.has_method("apply_hud_layout"):
		_touch_overlay.call("apply_hud_layout")

	var restore_pause: bool = _pause_was_open_before_hud_editor
	var was_paused: bool = _was_paused_before_hud_editor
	_pause_was_open_before_hud_editor = false
	_was_paused_before_hud_editor = false

	if not _is_loaded or _after_action_showing:
		return

	if restore_pause and is_instance_valid(_pause_ui):
		_is_paused = true
		if is_inside_tree():
			var tree: SceneTree = get_tree()
			if tree != null:
				tree.paused = true
		if _pause_ui.has_method("open_pause"):
			_pause_ui.call("open_pause", true)
		else:
			_pause_ui.visible = true
	elif not was_paused:
		_is_paused = false
		if is_inside_tree():
			var tree: SceneTree = get_tree()
			if tree != null:
				tree.paused = false
		_restore_gameplay_overlays_after_pause()


func _close_hud_editor_silently() -> void:
	_hud_editor_open = false
	_pause_was_open_before_hud_editor = false
	_was_paused_before_hud_editor = false
	if is_instance_valid(_hud_layout_editor):
		_hud_layout_editor.visible = false
	if is_instance_valid(_layer_hud_editor):
		_layer_hud_editor.visible = false


# ==============================================================================
# EVENTBUS & MODAL HANDLERS
# ==============================================================================

func _get_event_bus_signal_pairs() -> Array:
	return [
		["player_health_changed", _on_player_health_changed],
		["player_suppression_changed", _on_player_suppression_changed],
		["player_revived", _on_player_revived],
		["squad_member_revived", _on_squad_member_revived],
		["weapon_changed", _on_weapon_changed],
		["weapon_ads_changed", _on_weapon_ads_changed],
		["explosion_occurred", _on_explosion_occurred],
		["request_pause_toggle", _on_request_pause_toggle],
		["request_open_hud_editor", _on_request_open_hud_editor],
		["request_reload_checkpoint", _on_request_reload_checkpoint],
		["mission_completed", _on_mission_completed],
		["mission_failed", _on_mission_failed],
		["cinematic_started", _on_cinematic_started],
		["cinematic_finished", _on_cinematic_finished],
		["setpiece_triggered", _on_setpiece_triggered],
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
	if is_instance_valid(_hud) and _hud.resized.is_connected(_update_range_weapon_bar_layout):
		_hud.resized.disconnect(_update_range_weapon_bar_layout)
	if is_instance_valid(_range_weapon_bar) and _range_weapon_bar.weapon_selected.is_connected(_on_range_weapon_bar_selected):
		_range_weapon_bar.weapon_selected.disconnect(_on_range_weapon_bar_selected)
	if is_instance_valid(_pause_ui) and _pause_ui.has_signal("closed"):
		if _pause_ui.is_connected("closed", _on_pause_ui_closed):
			_pause_ui.disconnect("closed", _on_pause_ui_closed)
	if is_instance_valid(_after_action_ui):
		if _after_action_ui.has_signal("back_to_menu_requested") and _after_action_ui.is_connected("back_to_menu_requested", _on_after_action_back_to_menu):
			_after_action_ui.disconnect("back_to_menu_requested", _on_after_action_back_to_menu)
		if _after_action_ui.has_signal("briefing_confirmed") and _after_action_ui.is_connected("briefing_confirmed", _on_after_action_confirmed):
			_after_action_ui.disconnect("briefing_confirmed", _on_after_action_confirmed)
	if is_instance_valid(_hud_layout_editor) and _hud_layout_editor.has_signal("editor_closed"):
		if _hud_layout_editor.is_connected("editor_closed", _on_hud_editor_closed):
			_hud_layout_editor.disconnect("editor_closed", _on_hud_editor_closed)


func _on_player_health_changed(current_hp: float, max_hp: float, damage_origin: Vector3) -> void:
	var prev_hp: float = _last_player_hp
	_last_player_hp = current_hp
	_last_player_max_hp = maxf(max_hp, 1.0)

	if current_hp < prev_hp - 0.1:
		var loss_ratio: float = clampf((prev_hp - current_hp) / maxf(max_hp * 0.45, 1.0), 0.25, 1.0)
		_damage_spike = maxf(_damage_spike, loss_ratio)
		if damage_origin != Vector3.ZERO and is_instance_valid(_player):
			_last_hit_world_origin = damage_origin
			_has_hit_origin = true
			_hit_dir_angle = _compute_hit_direction_angle(damage_origin)
			_hit_dir_alpha = 1.0
	elif current_hp > prev_hp + 12.0:
		_heal_alpha = maxf(_heal_alpha, 0.55)


func _on_player_suppression_changed(suppression_level: float) -> void:
	_target_suppression = clampf(suppression_level, 0.0, 1.0)


func _on_player_revived(_by_callsign: String) -> void:
	_heal_alpha = 0.95
	_damage_spike = 0.0


func _on_squad_member_revived(_member_id: String, _callsign: String) -> void:
	_heal_alpha = maxf(_heal_alpha, 0.58)


func _on_weapon_changed(weapon_id: String, _weapon_name: String, _mag_ammo: int, _mag_size: int, _reserve_ammo: int) -> void:
	var wid: String = weapon_id.strip_edges().to_lower()
	if RANGE_WEAPON_IDS.has(wid):
		_range_active_weapon_id = wid
		if is_instance_valid(_range_weapon_bar):
			_range_weapon_bar.set_active_weapon_id(wid)


func _on_weapon_ads_changed(is_ads: bool, _weapon_id: String) -> void:
	_target_ads_vignette = 1.0 if is_ads else 0.0


# ==============================================================================
# FIRING RANGE 5-WEAPON QUICK-SWAP BAR (CH00_THAO_TRUONG ONLY)
# ==============================================================================

func _get_touch_excluded_rects() -> Array:
	var rects: Array = []
	if is_instance_valid(_hud) and _hud.has_method("get_pause_button_rect"):
		var pr: Variant = _hud.call("get_pause_button_rect")
		if pr is Rect2 and (pr as Rect2).size.x > 0.0 and (pr as Rect2).size.y > 0.0:
			rects.append(pr as Rect2)
	if is_instance_valid(_range_weapon_bar) and _range_weapon_bar.is_visible_in_tree():
		var rr: Rect2 = _range_weapon_bar.get_rect()
		if rr.size.x > 0.0 and rr.size.y > 0.0:
			rects.append(rr)
	return rects


func _update_range_weapon_bar_state() -> void:
	if not is_instance_valid(_range_weapon_bar):
		return
	var is_sandbox: bool = (_chapter_id == GameConstants.SANDBOX_CHAPTER_ID)
	_range_weapon_bar.reset_input_state()
	_range_weapon_bar.visible = is_sandbox
	if not is_sandbox:
		return
	var active_wid: String = GameConstants.WEAPON_AKM
	if is_instance_valid(_player):
		var ws: WeaponSystem = _player.get_weapon_system()
		if is_instance_valid(ws):
			if ws.has_method("get_current_weapon_id"):
				var live_wid: String = str(ws.call("get_current_weapon_id")).strip_edges().to_lower()
				if RANGE_WEAPON_IDS.has(live_wid):
					active_wid = live_wid
			elif "weapon_slots" in ws and ws.weapon_slots is Array and not (ws.weapon_slots as Array).is_empty():
				var slot0: String = str((ws.weapon_slots as Array)[0]).strip_edges().to_lower()
				if RANGE_WEAPON_IDS.has(slot0):
					active_wid = slot0
	_range_active_weapon_id = active_wid
	_range_weapon_bar.set_active_weapon(active_wid)
	_update_range_weapon_bar_layout()


func _update_range_weapon_bar_layout() -> void:
	if not is_instance_valid(_range_weapon_bar):
		return
	var vp: Vector2 = Vector2(1280.0, 720.0)
	if is_instance_valid(_hud) and _hud.size.x >= 64.0 and _hud.size.y >= 64.0:
		vp = _hud.size
	elif is_inside_tree() and get_viewport() != null:
		var vr: Vector2 = get_viewport().get_visible_rect().size
		if vr.x >= 64.0 and vr.y >= 64.0:
			vp = vr

	var safe_left: float = 28.0
	var safe_top: float = 14.0
	var win_sz: Vector2i = DisplayServer.window_get_size()
	var safe_r: Rect2i = DisplayServer.get_display_safe_area()
	if win_sz.x > 0 and win_sz.y > 0 and safe_r.size.x > 0 and safe_r.size.y > 0:
		var win_p: Vector2i = DisplayServer.window_get_position()
		var sx: float = vp.x / float(win_sz.x)
		var sy: float = vp.y / float(win_sz.y)
		var l_px: float = float(maxi(0, safe_r.position.x - win_p.x)) * sx
		var t_px: float = float(maxi(0, safe_r.position.y - win_p.y)) * sy
		safe_left = clampf(maxf(28.0, l_px + 10.0), 28.0, vp.x * 0.14)
		safe_top = clampf(maxf(14.0, t_px + 4.0), 14.0, vp.y * 0.12)

	var bar_y: float = maxf(78.0, safe_top + 48.0)
	_range_weapon_bar.position = Vector2(safe_left, bar_y)
	_range_weapon_bar.size = Vector2(RangeWeaponBar.BAR_WIDTH, RangeWeaponBar.BAR_HEIGHT)


func _on_range_weapon_bar_selected(weapon_id: String) -> void:
	_request_range_weapon_swap(weapon_id)


func _cycle_range_weapon() -> void:
	if _chapter_id != GameConstants.SANDBOX_CHAPTER_ID:
		return
	var cur_id: String = _range_active_weapon_id
	if is_instance_valid(_player):
		var ws: WeaponSystem = _player.get_weapon_system()
		if is_instance_valid(ws) and ws.has_method("get_current_weapon_id"):
			var live_id: String = str(ws.call("get_current_weapon_id")).strip_edges().to_lower()
			if RANGE_WEAPON_IDS.has(live_id):
				cur_id = live_id
	var idx: int = RANGE_WEAPON_IDS.find(cur_id)
	var next_idx: int = (idx + 1) % RANGE_WEAPON_IDS.size()
	_request_range_weapon_swap(RANGE_WEAPON_IDS[next_idx])


func _request_range_weapon_swap(weapon_id: String) -> void:
	if not _is_loaded or _is_paused or _after_action_showing or _chapter_id != GameConstants.SANDBOX_CHAPTER_ID:
		return
	var wid: String = weapon_id.strip_edges().to_lower()
	if not RANGE_WEAPON_IDS.has(wid):
		return
	if is_instance_valid(_player):
		if (
			_player.is_downed
			or _player.stance == GameConstants.Stance.BANDAGING
			or _player.stance == GameConstants.Stance.DRAGGING_ALLY
			or _player.stance == GameConstants.Stance.VAULTING
		):
			return
	if is_instance_valid(_mortar_designator) and _mortar_designator.is_active:
		_mortar_designator.cancel_designator()
		if is_instance_valid(_player):
			var ws_unblock: WeaponSystem = _player.get_weapon_system()
			if is_instance_valid(ws_unblock) and ws_unblock.has_method("set_actions_blocked"):
				ws_unblock.call("set_actions_blocked", false)
	if is_instance_valid(_player):
		if _player.has_method("force_drop_ads"):
			_player.call("force_drop_ads")
		elif _player.has_method("_force_drop_ads"):
			_player.call("_force_drop_ads")
	var au: Node = _audio()
	if au != null and au.has_method("play_ui_click"):
		au.call("play_ui_click")
	var eb: Node = _eb()
	if eb != null and eb.has_signal("range_weapon_swap_requested"):
		eb.emit_signal("range_weapon_swap_requested", wid)


# ==============================================================================
# V3.9.0 MID-MISSION CHECKPOINT RELOAD
# ==============================================================================

func save_manual_checkpoint(checkpoint_id: String, label_vi: String = "ĐIỂM LƯU CHIẾN THUẬT") -> Dictionary:
	if not _is_loaded or _chapter_id.is_empty():
		return {}
	var cp_id: String = checkpoint_id.strip_edges()
	if cp_id.is_empty():
		cp_id = "manual_cp"
	var sq_nodes: Array = get_squad()
	if is_instance_valid(_mission_director) and _mission_director.has_method("save_checkpoint"):
		var argc: int = _get_method_arg_count(_mission_director, "save_checkpoint")
		var res_v: Variant = null
		if argc >= 3:
			res_v = _mission_director.call("save_checkpoint", cp_id, label_vi, sq_nodes)
		elif argc == 2:
			res_v = _mission_director.call("save_checkpoint", cp_id, label_vi)
		else:
			res_v = _mission_director.call("save_checkpoint", cp_id)
		if res_v is Dictionary:
			return res_v as Dictionary

	# Defensive standalone fallback when MissionDirector lacks save_checkpoint
	var sq_positions: Array = _collect_squad_checkpoint_positions()
	var p_export: Dictionary = {}
	if is_instance_valid(_player) and _player.has_method("export_checkpoint_state"):
		var raw_pe: Variant = _player.call("export_checkpoint_state")
		if raw_pe is Dictionary:
			p_export = raw_pe as Dictionary
	var p_pos: Array = [0.0, 0.0, 0.0]
	var p_yaw: float = 0.0
	var p_hp: float = 100.0
	if is_instance_valid(_player):
		p_pos = [_player.global_position.x, _player.global_position.y, _player.global_position.z]
		p_yaw = _player.rotation.y
		p_hp = _player.current_hp
	var w_export: Dictionary = p_export.get("weapon", {}) as Dictionary if p_export.get("weapon", null) is Dictionary else {}
	var fallback_cp: Dictionary = {
		"chapter_id": _chapter_id,
		"checkpoint_id": cp_id,
		"objective_index": 0,
		"label_vi": label_vi,
		"player_pos": p_export.get("pos", p_pos),
		"player_yaw": float(p_export.get("yaw", p_yaw)),
		"player_hp": float(p_export.get("hp", p_hp)),
		"weapon_slots": w_export.get("weapon_slots", [GameConstants.WEAPON_AKM, GameConstants.WEAPON_B41, GameConstants.WEAPON_K54]),
		"current_slot": int(w_export.get("current_slot", 0)),
		"ammo_store": w_export.get("ammo_store", {}),
		"frags": int(w_export.get("frags", 3)),
		"smokes": int(w_export.get("smokes", 2)),
		"player": p_export,
		"squad_positions": sq_positions,
		"mission_stats": _mission_director.get_stats() if (is_instance_valid(_mission_director) and _mission_director.has_method("get_stats")) else {},
		"triggered_setpieces": [],
	}
	var cs: Node = _state()
	if cs != null and cs.has_method("save_active_checkpoint"):
		cs.call("save_active_checkpoint", fallback_cp)
	var eb: Node = _eb()
	if eb != null and eb.has_signal("checkpoint_reached"):
		eb.emit_signal("checkpoint_reached", cp_id, int(fallback_cp.get("objective_index", 0)), label_vi)
	return fallback_cp


func reload_from_checkpoint() -> bool:
	if not _is_loaded or _chapter_id.is_empty():
		return false
	var cs: Node = _state()
	if cs == null or not cs.has_method("load_active_checkpoint"):
		return false
	var raw_cp: Variant = cs.call("load_active_checkpoint")
	if not (raw_cp is Dictionary):
		return false
	var cp: Dictionary = raw_cp as Dictionary
	if cp.is_empty():
		return false
	var cp_ch: String = str(cp.get("chapter_id", "")).strip_edges()
	if cp_ch != _chapter_id:
		return false

	# 1. Close modals, stop any active cutscene cleanly & resume SceneTree
	_is_paused = false
	_after_action_showing = false
	_cinematic_active = false
	_cinematic_closing_playing = false
	_cinematic_skip_key_held = false
	_cinematic_local_skip_active = false
	_cinematic_look_finger = -1
	_pending_victory_stats.clear()
	_pending_prologue_transition_to_ch01 = false
	if is_instance_valid(_cinematic_sequencer) and _cinematic_sequencer.has_method("is_playing") and bool(_cinematic_sequencer.call("is_playing")):
		if _cinematic_sequencer.has_method("reset"):
			_cinematic_sequencer.call("reset")
	_close_hud_editor_silently()
	if is_inside_tree():
		var tree: SceneTree = get_tree()
		if tree != null:
			tree.paused = false
	if is_instance_valid(_pause_ui) and _pause_ui.has_method("close_panel"):
		_pause_ui.call("close_panel")
	elif is_instance_valid(_pause_ui):
		_pause_ui.visible = false
	if is_instance_valid(_after_action_ui) and _after_action_ui.has_method("hide_overlay"):
		_after_action_ui.call("hide_overlay")
	elif is_instance_valid(_after_action_ui):
		_after_action_ui.visible = false

	# 2. Clean up mission enemies, vehicles, mortar, projectiles, VFX & transient HUD feedback
	if is_instance_valid(_mission_director):
		_mission_director.cleanup_mission()
	if is_instance_valid(_mortar_designator):
		_mortar_designator.cancel_designator()
	if is_instance_valid(_ballistics):
		_ballistics.clear_all_projectiles()
	if is_instance_valid(_vfx_manager) and _vfx_manager.has_method("clear_all_vfx"):
		_vfx_manager.call("clear_all_vfx")
	_reset_screen_feedback()
	if is_instance_valid(_hud) and _hud.has_method("reset_hud_state"):
		_hud.call("reset_hud_state")

	# 3. Restore PlayerController state (accepts both nested cp["player"] and flat frozen schema)
	if not is_instance_valid(_player):
		var raw_ppos: Vector3 = _arr_to_vec3(cp.get("player_pos", [0.0, 0.0, 0.0]), Vector3.ZERO)
		_spawn_player(_ground_point(raw_ppos, 0.14))
	if is_instance_valid(_player):
		var player_state: Dictionary = cp
		if cp.has("player") and cp["player"] is Dictionary and not (cp["player"] as Dictionary).is_empty():
			player_state = cp["player"] as Dictionary
		if _player.has_method("restore_checkpoint_state"):
			_player.call("restore_checkpoint_state", player_state)
		else:
			_apply_player_checkpoint_fallback(_player, player_state)
		_last_player_hp = _player.current_hp
		_last_player_max_hp = maxf(_player.max_hp, 1.0)

	# 4. Reposition alive squad members cleanly to saved squad_positions
	_restore_squad_from_checkpoint(cp)

	# 5. Restart MissionDirector from saved checkpoint objective / stats / setpieces
	if is_instance_valid(_mission_director):
		if _mission_director.has_method("start_chapter_from_checkpoint"):
			_mission_director.call(
				"start_chapter_from_checkpoint",
				_chapter_data,
				_world_root,
				_level_builder,
				_player,
				_ballistics,
				_destructibles_map,
				cp
			)
		else:
			_mission_director.start_chapter(
				_chapter_data,
				_world_root,
				_level_builder,
				_player,
				_ballistics,
				_destructibles_map
			)

	# 6. Re-bind TacticalHUD, re-arm CinematicSequencer, sync range bar & restore touch controls
	if is_instance_valid(_cinematic_sequencer) and _cinematic_sequencer.has_method("configure"):
		var cin_cfg_cp: Dictionary = _build_cinematic_chapter_data(_chapter_data, _prologue_mode)
		_cinematic_sequencer.call("configure", cin_cfg_cp, _player, _world_root, _squad, _env_lighting)
	if is_instance_valid(_hud) and _hud.has_method("bind_battle_context"):
		_hud.call("bind_battle_context", _player, _mission_director)
	_restore_gameplay_overlays_after_pause()
	if is_instance_valid(_touch_overlay) and _touch_overlay.has_method("reset_all_touches"):
		_touch_overlay.call("reset_all_touches")

	var au: Node = _audio()
	if au != null:
		if au.has_method("set_level_builder"):
			au.call("set_level_builder", _level_builder)
		if au.has_method("start_chapter_ambience"):
			au.call("start_chapter_ambience", _chapter_id)

	return true


func _collect_squad_checkpoint_positions() -> Array:
	var out: Array = []
	for sq in _squad:
		if is_instance_valid(sq):
			var p: Vector3 = sq.global_position if sq.is_inside_tree() else sq.position
			out.append([p.x, p.y, p.z])
	return out


func _restore_squad_from_checkpoint(cp: Dictionary) -> void:
	var raw_sq_pos: Variant = cp.get("squad_positions", [])
	var p_origin: Vector3 = _player.global_position if is_instance_valid(_player) else Vector3.ZERO
	for i in range(_squad.size()):
		var sq: SquadAIController = _squad[i]
		if not is_instance_valid(sq):
			continue
		var target_pos: Vector3 = p_origin + Vector3(float(i - 1) * 2.6, 0.0, 2.4)
		var has_saved: bool = false
		var has_saved_yaw: bool = false
		var saved_yaw: float = sq.rotation.y
		var sq_mid: String = str(sq.get("member_id")) if "member_id" in sq else sq.name
		if raw_sq_pos is Array:
			var arr: Array = raw_sq_pos as Array
			var matched_entry: Variant = null
			for elem in arr:
				if elem is Dictionary and str((elem as Dictionary).get("member_id", "")) == sq_mid and not sq_mid.is_empty():
					matched_entry = elem
					break
			if matched_entry == null and i < arr.size():
				matched_entry = arr[i]
			if matched_entry is Dictionary:
				var ed: Dictionary = matched_entry as Dictionary
				target_pos = _arr_to_vec3(ed.get("pos", ed.get("position", target_pos)), target_pos)
				has_saved = true
				if ed.has("yaw"):
					saved_yaw = float(ed.get("yaw", saved_yaw))
					has_saved_yaw = true
			elif matched_entry is Array or matched_entry is Vector3:
				target_pos = _arr_to_vec3(matched_entry, target_pos)
				has_saved = true
		elif raw_sq_pos is Dictionary:
			var d: Dictionary = raw_sq_pos as Dictionary
			if d.has(sq_mid):
				target_pos = _arr_to_vec3(d[sq_mid], target_pos)
				has_saved = true
			elif d.has(str(i)):
				target_pos = _arr_to_vec3(d[str(i)], target_pos)
				has_saved = true

		var ty: float = _sample_terrain_y(target_pos.x, target_pos.z)
		if has_saved:
			target_pos.y = maxf(target_pos.y, ty + 0.08)
		else:
			target_pos.y = ty + 0.12

		if sq.has_method("restore_checkpoint_state"):
			sq.call("restore_checkpoint_state", target_pos, saved_yaw, has_saved_yaw)
		else:
			if sq.is_dead:
				sq.is_dead = false
				sq.visible = true
				sq.set_physics_process(true)
				sq.set_process(true)
			if "is_downed" in sq and bool(sq.get("is_downed")):
				sq.set("is_downed", false)
			if "damageable" in sq:
				var dmg_v: Variant = sq.get("damageable")
				if dmg_v != null and is_instance_valid(dmg_v):
					dmg_v.set("is_dead", false)
					var max_h: float = float(dmg_v.get("max_hp")) if "max_hp" in dmg_v else 150.0
					dmg_v.set("current_hp", max_h)
			sq.global_position = target_pos
			if has_saved_yaw:
				sq.rotation.y = saved_yaw
			sq.velocity = Vector3.ZERO


func _apply_player_checkpoint_fallback(p: PlayerController, data: Dictionary) -> void:
	if not is_instance_valid(p):
		return
	var pos_v: Variant = data.get("pos", data.get("player_pos", null))
	if pos_v is Vector3 or pos_v is Array:
		var dest: Vector3 = _arr_to_vec3(pos_v, p.global_position)
		dest.y = maxf(dest.y, _sample_terrain_y(dest.x, dest.z) + 0.10)
		p.global_position = dest
	p.rotation.y = float(data.get("yaw", data.get("player_yaw", p.rotation.y)))
	p.is_downed = false
	p.stance = GameConstants.Stance.STANDING
	p.velocity = Vector3.ZERO
	var max_h: float = maxf(float(data.get("max_hp", p.max_hp)), 1.0)
	var saved_hp: float = clampf(float(data.get("hp", data.get("player_hp", max_h))), max_h * 0.45, max_h)
	p.current_hp = saved_hp
	if is_instance_valid(p.damageable):
		p.damageable.is_dead = false
		p.damageable.current_hp = saved_hp


func _get_method_arg_count(target: Object, method_name: String) -> int:
	if target == null:
		return -1
	for info in target.get_method_list():
		if info is Dictionary and str((info as Dictionary).get("name", "")) == method_name:
			var args_v: Variant = (info as Dictionary).get("args", [])
			if args_v is Array:
				return (args_v as Array).size()
	return -1


func _on_request_reload_checkpoint() -> void:
	if reload_from_checkpoint():
		return

	# QA-V39-02: Recover cleanly if checkpoint data is missing, corrupt, or mismatched
	# after PauseAndSettingsUI or BriefingCinematicUI already hid its modal.
	var cs: Node = _state()
	if cs != null and cs.has_method("clear_active_checkpoint"):
		cs.call("clear_active_checkpoint", false)

	if _after_action_showing and is_instance_valid(_after_action_ui):
		if _after_action_ui.has_method("get_reload_checkpoint_button"):
			var rbtn_v: Variant = _after_action_ui.call("get_reload_checkpoint_button")
			if rbtn_v is Control and is_instance_valid(rbtn_v):
				(rbtn_v as Control).visible = false
		_after_action_ui.visible = true
	elif _is_paused and is_instance_valid(_pause_ui):
		if _pause_ui.has_method("open_pause"):
			_pause_ui.call("open_pause", true)
		else:
			_pause_ui.visible = true
	else:
		_is_paused = false
		if is_inside_tree():
			var tree: SceneTree = get_tree()
			if tree != null:
				tree.paused = false
		if _is_loaded and not _after_action_showing:
			_restore_gameplay_overlays_after_pause()


func _on_explosion_occurred(world_pos: Vector3, radius: float, intensity: float, _damage_type: int) -> void:
	if not is_instance_valid(_player):
		return
	var dist: float = _player.global_position.distance_to(world_pos)
	var flash_range: float = maxf(radius * 3.0, 14.0)
	if dist < flash_range:
		var prox: float = clampf(1.0 - (dist / flash_range), 0.0, 1.0)
		_flash_alpha = clampf(maxf(_flash_alpha, prox * 0.85 * clampf(intensity, 0.5, 1.6)), 0.0, 0.92)


func _on_request_pause_toggle() -> void:
	toggle_pause()


func _on_pause_ui_closed() -> void:
	_is_paused = false
	if is_inside_tree():
		var tree: SceneTree = get_tree()
		if tree != null:
			tree.paused = false
	if _is_loaded and not _after_action_showing:
		_restore_gameplay_overlays_after_pause()


func _on_mission_completed(_chapter_id_done: String, stats: Dictionary) -> void:
	# Guided Prologue (ch00_thao_truong) transitions via camp alarm directly into ch01_xa_mat_1977
	if _prologue_mode and _chapter_id == GameConstants.SANDBOX_CHAPTER_ID:
		var au: Node = _audio()
		if au != null and au.has_method("play_cinematic_sfx"):
			au.call("play_cinematic_sfx", "camp_alarm")
		if is_instance_valid(_cinematic_sequencer) and _cinematic_sequencer.has_method("has_sequence") and bool(_cinematic_sequencer.call("has_sequence", "closing")):
			_pending_prologue_transition_to_ch01 = true
			_cinematic_sequencer.call("play_sequence", "closing")
			return
		var eb: Node = _eb()
		if eb != null and eb.has_signal("request_next_chapter"):
			eb.emit_signal("request_next_chapter", "ch01_xa_mat_1977")
		return

	# Campaign chapters launched via story flow play Tier-1 Closing Vignette before After-Action modal
	if _cinematics_enabled_for_run and is_instance_valid(_cinematic_sequencer) and _cinematic_sequencer.has_method("has_sequence") and bool(_cinematic_sequencer.call("has_sequence", "closing")):
		_pending_victory_stats = stats.duplicate(true)
		_cinematic_closing_playing = true
		_cinematic_sequencer.call("play_sequence", "closing")
		return

	_show_after_action_modal(true, stats, "")


func _on_cinematic_started(_sequence_id: String, _tier: int) -> void:
	_cinematic_active = true
	_cinematic_skip_key_held = false
	_cinematic_local_skip_active = false
	_cinematic_look_finger = -1
	if is_instance_valid(_range_weapon_bar):
		_range_weapon_bar.reset_input_state()
		_range_weapon_bar.visible = false
	if is_instance_valid(_touch_overlay):
		if _touch_overlay.has_method("reset_all_touches"):
			_touch_overlay.call("reset_all_touches")
		if _touch_overlay.has_method("set_controls_visible"):
			_touch_overlay.call("set_controls_visible", false)
		else:
			_touch_overlay.visible = false


func _on_cinematic_finished(_sequence_id: String, _skipped: bool) -> void:
	_cinematic_active = false
	_cinematic_skip_key_held = false
	_cinematic_local_skip_active = false
	_cinematic_look_finger = -1
	if _pending_prologue_transition_to_ch01:
		_pending_prologue_transition_to_ch01 = false
		var eb: Node = _eb()
		if eb != null and eb.has_signal("request_next_chapter"):
			eb.emit_signal("request_next_chapter", "ch01_xa_mat_1977")
		return
	if _cinematic_closing_playing:
		_cinematic_closing_playing = false
		var saved_stats: Dictionary = _pending_victory_stats.duplicate(true)
		_pending_victory_stats.clear()
		_show_after_action_modal(true, saved_stats, "")
		return
	if _is_loaded and not _is_paused and not _after_action_showing:
		_restore_gameplay_overlays_after_pause()


func _on_setpiece_triggered(setpiece_id: String, _description: String) -> void:
	var sid: String = setpiece_id.strip_edges().to_lower()
	if sid == "sp_ch01_tower_collapse" or sid == "xamat_watchtower_collapse":
		var tower_pos: Vector3 = Vector3(27.5, 0.0, -212.0)
		if _destructibles_map.has("tower_xamat_01"):
			var tn: Variant = _destructibles_map["tower_xamat_01"]
			if tn is Node3D and is_instance_valid(tn):
				tower_pos = (tn as Node3D).global_position
		# SetpieceDirector._exec_firelight() is the single authoritative trigger for tower firelight (V40-AUD-P2-04).
		var au: Node = _audio()
		if au != null and au.has_method("play_cinematic_sfx"):
			au.call("play_cinematic_sfx", "tower_crash", tower_pos)


func _on_mission_failed(_chapter_id_fail: String, reason: String) -> void:
	var stats: Dictionary = _mission_director.get_stats() if is_instance_valid(_mission_director) else {}
	_show_after_action_modal(false, stats, reason)


func _show_after_action_modal(victory: bool, stats: Dictionary, reason: String) -> void:
	if _after_action_showing:
		return
	_after_action_showing = true
	_is_paused = false
	_close_hud_editor_silently()

	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	if is_instance_valid(_pause_ui) and _pause_ui.has_method("close_panel"):
		_pause_ui.call("close_panel")

	_hide_gameplay_overlays_for_pause()

	if is_instance_valid(_after_action_ui) and _after_action_ui.has_method("show_after_action"):
		_after_action_ui.call("show_after_action", victory, _chapter_data, stats, reason)


func _on_after_action_back_to_menu() -> void:
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("request_return_to_menu")


func _on_after_action_confirmed(target_chapter_id: String) -> void:
	var eb: Node = _eb()
	if eb == null:
		return
	if target_chapter_id == "" or target_chapter_id == _chapter_id:
		eb.emit_signal("request_restart_chapter")
	else:
		eb.emit_signal("request_next_chapter", target_chapter_id)


func _hide_gameplay_overlays_for_pause() -> void:
	_cinematic_skip_key_held = false
	_cinematic_local_skip_active = false
	_cinematic_look_finger = -1
	if is_instance_valid(_hud):
		if _hud.has_method("set_hud_visible"):
			_hud.call("set_hud_visible", false)
		else:
			if _hud.has_method("reset_pause_input"):
				_hud.call("reset_pause_input")
			_hud.visible = false
	if is_instance_valid(_range_weapon_bar):
		_range_weapon_bar.reset_input_state()
		_range_weapon_bar.visible = false
	if is_instance_valid(_touch_overlay):
		if _touch_overlay.has_method("reset_all_touches"):
			_touch_overlay.call("reset_all_touches")
		if _touch_overlay.has_method("set_controls_visible"):
			_touch_overlay.call("set_controls_visible", false)
		else:
			_touch_overlay.visible = false


func _restore_gameplay_overlays_after_pause() -> void:
	if is_instance_valid(_hud):
		if _hud.has_method("set_hud_visible"):
			_hud.call("set_hud_visible", true)
		else:
			_hud.visible = true
	if _cinematic_active or _is_cinematic_playing():
		if is_instance_valid(_range_weapon_bar):
			_range_weapon_bar.visible = false
		if is_instance_valid(_touch_overlay):
			if _touch_overlay.has_method("set_controls_visible"):
				_touch_overlay.call("set_controls_visible", false)
			else:
				_touch_overlay.visible = false
		return
	_update_range_weapon_bar_state()
	_restore_touch_controls_visibility()


func _restore_touch_controls_visibility() -> void:
	if not is_instance_valid(_touch_overlay):
		return
	var show_touch: bool = true
	var cs: Node = _state()
	if cs != null and "show_touch_controls" in cs:
		show_touch = bool(cs.get("show_touch_controls"))
	if _touch_overlay.has_method("set_controls_visible"):
		_touch_overlay.call("set_controls_visible", show_touch)
	else:
		_touch_overlay.visible = show_touch


# ==============================================================================
# TERRAIN & VECTOR HELPERS
# ==============================================================================

func _sample_terrain_y(x: float, z: float) -> float:
	if is_instance_valid(_level_builder) and _level_builder.has_method("get_terrain_height"):
		return float(_level_builder.call("get_terrain_height", x, z))
	return 0.0


func _ground_point(raw_pos: Vector3, y_offset: float) -> Vector3:
	var ty: float = _sample_terrain_y(raw_pos.x, raw_pos.z)
	return Vector3(raw_pos.x, ty + y_offset, raw_pos.z)


func _arr_to_vec3(raw: Variant, fallback: Vector3) -> Vector3:
	if raw is Vector3:
		return raw as Vector3
	if raw is Array:
		var a: Array = raw as Array
		if a.size() >= 3:
			return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return fallback
