class_name TacticalHUD
extends Control

# V3.0 Minimalist Modern Military HUD for Chien Truong Tay Nam 77-79.
# Ultra-clean unobstructed viewport: zero minimap box, zero bulky squad strip.
# 100% zero emoji/dingbat -- crisp VectorIconDrawer batched primitives.
# Full iOS double-touch immunity (strictly ignores DEVICE_ID_EMULATION mouse events).

const MIN_SAFE_PAD_X: float = 28.0
const MIN_SAFE_PAD_Y: float = 14.0
const MIN_SAFE_PAD_BOTTOM: float = 20.0

# Modern Minimalist Military Glass Palette
const COL_BG_SLATE: Color = Color(0.05, 0.07, 0.06, 0.62)
const COL_BG_DARK: Color = Color(0.03, 0.05, 0.04, 0.78)
const COL_AMBER: Color = Color(0.95, 0.56, 0.16, 1.0)
const COL_GOLD: Color = Color(0.98, 0.80, 0.28, 1.0)
const COL_CYAN: Color = Color(0.24, 0.86, 0.96, 1.0)
const COL_EMERALD: Color = Color(0.24, 0.86, 0.52, 1.0)
const COL_CRIMSON: Color = Color(0.92, 0.24, 0.22, 1.0)
const COL_TEXT: Color = Color(0.95, 0.94, 0.90, 1.0)
const COL_TEXT_DIM: Color = Color(0.76, 0.79, 0.75, 0.82)
const COL_HAIRLINE: Color = Color(0.78, 0.82, 0.78, 0.28)
const COL_TRACK: Color = Color(0.14, 0.18, 0.16, 0.64)

const HITMARKER_DURATION: float = 0.12
const HITMARKER_KILL_DURATION: float = 0.16
const HITMARKER_LINE_WIDTH: float = 1.5
const HITMARKER_KILL_LINE_WIDTH: float = 1.9
const DAMAGE_ARC_DURATION: float = 1.15
const GUNFIRE_PING_DURATION: float = 1.35
const KILL_FEED_MAX: int = 3
const KILL_FEED_DURATION: float = 4.5
const RADIO_DEFAULT_DURATION: float = 3.5
const PAUSE_DEBOUNCE_MSEC: int = 180
const PAUSE_VISUAL_RADIUS_BASE: float = 22.0
const PAUSE_HIT_SLOP_BASE: float = 12.0
const FPS_REFRESH_INTERVAL: float = 0.25
const RANGE_HIT_DURATION: float = 2.6
const CHECKPOINT_TOAST_DURATION: float = 2.8
const CINEMATIC_BANNER_DEFAULT_DURATION: float = 4.2
const SECTOR_TOAST_DURATION: float = 3.6
const ROE_VIOLATION_DURATION: float = 4.5
const COL_SUBTITLE_PILL_BG: Color = Color(12.0 / 255.0, 16.0 / 255.0, 20.0 / 255.0, 0.84)

# Bound gameplay references
var _player_ref: Node3D = null
var _mission_dir_ref: Node = null

# Cached Autoloads
var _cached_eb: Node = null
var _cached_state: Node = null
var _cached_audio: Node = null
var _signals_connected: bool = false

# Responsive safe-area metrics
var _layout_size: Vector2 = Vector2(1280.0, 720.0)
var _ui_scale: float = 1.0
var _safe_left: float = MIN_SAFE_PAD_X
var _safe_right: float = MIN_SAFE_PAD_X
var _safe_top: float = MIN_SAFE_PAD_Y
var _safe_bottom: float = MIN_SAFE_PAD_BOTTOM

# Top-right minimalist circular pause button state
var _pause_rect: Rect2 = Rect2()
var _pause_center: Vector2 = Vector2.ZERO
var _pause_radius: float = PAUSE_VISUAL_RADIUS_BASE
var _pause_hovered: bool = false
var _pause_pressed: bool = false
var _pause_mouse_pressed: bool = false
var _pause_touch_finger: int = -1
var _last_pause_trigger_msec: int = -PAUSE_DEBOUNCE_MSEC
var _last_input_mouse_id: int = 0
var _last_input_mouse_pressed: bool = false

# Player & Weapon Telemetry
var _hp: float = 100.0
var _max_hp: float = 100.0
var _stamina: float = 100.0
var _max_stamina: float = 100.0
var _stance: int = GameConstants.Stance.STANDING
var _is_mounted: bool = false
var _is_downed: bool = false
var _suppression: float = 0.0
var _lean_ratio: float = 0.0
var _low_hp_pulse: float = 0.0

# Foliage Stealth & Self-Bandage State
var _in_foliage: bool = false
var _stealth_factor: float = 0.0
var _bandage_active: bool = false
var _bandage_progress: float = 0.0
var _can_bandage: bool = false

# Weapon State
var _weapon_id: String = GameConstants.WEAPON_AKM
var _weapon_name: String = "AKM 7.62mm"
var _fire_mode: int = GameConstants.FireMode.AUTO
var _grenade_type: int = GameConstants.GrenadeType.FRAG
var _mag_ammo: int = 30
var _mag_size: int = 30
var _reserve_ammo: int = 120
var _is_ads: bool = false
var _ads_blend: float = 0.0
var _is_reloading: bool = false
var _reload_elapsed: float = 0.0
var _reload_duration: float = 2.0

# Dynamic Crosshair, Hitmarkers, Damage Arcs & Compass Gunfire Ticks
var _crosshair_bloom: float = 0.0
var _hitmarker_timer: float = 0.0
var _hitmarker_max_duration: float = HITMARKER_DURATION
var _hitmarker_kill: bool = false
var _hitmarker_headshot: bool = false
var _hitmarker_armor: bool = false
var _damage_arcs: Array[Dictionary] = [] # {origin: Vector3, timer: float, max_time: float}
var _gunfire_pings: Array[Dictionary] = [] # {pos: Vector3, timer: float}

# Objective State
var _obj_title: String = "GIỮ VỮNG TRẬN ĐỊA"
var _obj_subtitle: String = ""
var _obj_world_pos: Vector3 = Vector3.ZERO
var _obj_has_pos: bool = false
var _obj_progress: float = 0.0
var _obj_completed: bool = false

# 3D Tactical Ping State (auto-fades after GameConstants.PING_DURATION = 8.0s)
var _ping_active: bool = false
var _ping_world_pos: Vector3 = Vector3.ZERO
var _ping_target_node: Node3D = null
var _ping_kind: String = "move"
var _ping_timer: float = 0.0

# Subtle Kill Feed
var _kill_feed: Array[Dictionary] = [] # {text: String, headshot: bool, timer: float}

# Subtle Bottom-Left Tactical Radio Subtitle Toast (3.5s auto-fade)
var _radio_active: bool = false
var _radio_callsign: String = ""
var _radio_text: String = ""
var _radio_timer: float = 0.0
var _radio_duration: float = RADIO_DEFAULT_DURATION
var _radio_priority: int = 1

# Contextual Drag & Revive Prompt
var _revive_visible: bool = false
var _revive_callsign: String = ""
var _revive_progress: float = 0.0
var _revive_is_dragging: bool = false

# Mortar Binocular Designator
var _mortar_active: bool = false
var _mortar_lock_progress: float = 0.0
var _mortar_target_pos: Vector3 = Vector3.ZERO
var _mortar_target_valid: bool = false

# Optional Top-Left Live FPS Counter (throttled 0.25s refresh, zero allocations)
var _fps_refresh_accum: float = FPS_REFRESH_INTERVAL
var _cached_fps_val: int = 60
var _cached_fps_text: String = "FPS: 60"

# Firing Range Hit Telemetry Banner (EventBus.range_target_hit)
var _range_hit_text: String = ""
var _range_hit_timer: float = 0.0
var _range_hit_is_headshot: bool = false
var _range_hit_count: int = 0

# Weapon Inspect Subtle Caption (EventBus.weapon_inspect_started)
var _inspect_label_timer: float = 0.0
var _inspect_label_duration: float = 2.0

# Checkpoint Saved Toast (EventBus.checkpoint_reached)
var _checkpoint_toast_text: String = ""
var _checkpoint_toast_timer: float = 0.0

# Cinematic Setpiece Banner (EventBus.cinematic_banner_shown)
var _banner_title: String = ""
var _banner_title_upper: String = ""
var _banner_subtitle: String = ""
var _banner_timer: float = 0.0
var _banner_duration: float = CINEMATIC_BANNER_DEFAULT_DURATION

# Stage B Color-Coded 5-Speaker Cinematic Subtitle Bar (EventBus.cinematic_subtitle_shown)
var _sub_active: bool = false
var _sub_callsign: String = ""
var _sub_speaker: String = ""
var _sub_text: String = ""
var _sub_color_hex: String = "#E8E4D8"
var _sub_color: Color = Color(0.91, 0.894, 0.847, 1.0)
var _sub_timer: float = 0.0
var _sub_duration: float = 4.0

# Stage B Tier-1 Letterbox 2.39:1 & Hold-to-Skip State (EventBus.cinematic_started / finished)
var _letterbox_active: bool = false
var _letterbox_blend: float = 0.0
var _letterbox_sequence_id: String = ""
var _skip_hold_progress: float = 0.0
var _skip_btn_rect: Rect2 = Rect2()
var _skip_touch_finger: int = -1
var _skip_mouse_pressed: bool = false

# Stage B Sector Transition Toast (EventBus.sector_changed)
var _sector_toast_text: String = ""
var _sector_toast_timer: float = 0.0
var _active_sector_index: int = 0
var _active_sector_id: String = ""

# Stage B ROE Sanctuary Banner (EventBus.roe_sanctuary_entered / exited / violation)
var _roe_banner_visible: bool = false
var _roe_zone_id: String = ""
var _roe_label_vi: String = ""
var _roe_violation_text: String = ""
var _roe_violation_timer: float = 0.0

# Stage B Armored Escort Vehicle Mobility Indicator (EventBus.vehicle_mobility_changed)
var _escort_vehicle_id: String = ""
var _escort_immobilized: bool = false
var _escort_repair_progress: float = 0.0
var _escort_status_timer: float = 0.0

var _anim_time: float = 0.0
var _text_queue: Array[Dictionary] = []
var _text_queue_count: int = 0


func _ready() -> void:
	name = "TacticalHUD"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	_connect_event_bus()
	resized.connect(_rebuild_metrics)
	_rebuild_metrics()


func _exit_tree() -> void:
	_disconnect_event_bus()
	_player_ref = null
	_mission_dir_ref = null
	_ping_target_node = null


# ==============================================================================
# PUBLIC API & QA HELPERS
# ==============================================================================

func bind_battle_context(player_ref: Node3D, mission_dir_ref: Node) -> void:
	_player_ref = player_ref
	_mission_dir_ref = mission_dir_ref
	_sync_from_bound_player()
	queue_redraw()


func set_hud_visible(enabled: bool) -> void:
	visible = enabled
	if not enabled:
		_pause_pressed = false
		_pause_mouse_pressed = false
		_pause_hovered = false
		_pause_touch_finger = -1
		_skip_touch_finger = -1
		_skip_mouse_pressed = false
	queue_redraw()


func reset_pause_input() -> void:
	_pause_pressed = false
	_pause_mouse_pressed = false
	_pause_hovered = false
	_pause_touch_finger = -1
	_skip_touch_finger = -1
	_skip_mouse_pressed = false
	queue_redraw()


func get_pause_button_rect() -> Rect2:
	var cur_size: Vector2 = _get_effective_size()
	if _pause_rect.size.x < 1.0 or cur_size.distance_squared_to(_layout_size) > 1.0:
		_rebuild_metrics()
	return _pause_rect


func has_minimap() -> bool:
	return false


func has_active_ping() -> bool:
	return _ping_active and _ping_timer > 0.0


func is_stealth_indicator_visible() -> bool:
	return _in_foliage


func is_bandage_bar_visible() -> bool:
	return _bandage_active


func is_fps_counter_visible() -> bool:
	var cs: Node = _state()
	if cs != null and "show_fps_counter" in cs:
		return bool(cs.get("show_fps_counter"))
	return false


func is_virtual_crosshair_enabled() -> bool:
	return GameConstants.SHOW_VIRTUAL_CROSSHAIR


func get_hitmarker_style() -> Dictionary:
	return {
		"duration": HITMARKER_DURATION,
		"kill_duration": HITMARKER_KILL_DURATION,
		"line_width": HITMARKER_LINE_WIDTH,
		"minimal_tactical": true,
		"virtual_crosshair": GameConstants.SHOW_VIRTUAL_CROSSHAIR,
	}


func get_last_range_hit_text() -> String:
	return _range_hit_text


func get_last_checkpoint_toast() -> String:
	return _checkpoint_toast_text


func is_checkpoint_toast_visible() -> bool:
	return _checkpoint_toast_timer > 0.0 and not _checkpoint_toast_text.is_empty()


func get_active_cinematic_banner() -> Dictionary:
	var vis: bool = _banner_timer > 0.0 and (not _banner_title.is_empty() or not _banner_subtitle.is_empty())
	return {
		"visible": vis,
		"title": _banner_title if vis else "",
		"subtitle": _banner_subtitle if vis else "",
	}


func get_active_subtitle_info() -> Dictionary:
	var vis: bool = _sub_active and _sub_timer > 0.0 and not _sub_text.is_empty()
	return {
		"visible": vis,
		"callsign": _sub_callsign if vis else "",
		"speaker": _sub_speaker if vis else "",
		"text": _sub_text if vis else "",
		"color_hex": _sub_color_hex if vis else "",
		"remaining": _sub_timer if vis else 0.0,
	}


func is_letterbox_active() -> bool:
	return _letterbox_active


func is_roe_banner_visible() -> bool:
	return _roe_banner_visible or _roe_violation_timer > 0.0


func get_last_sector_toast() -> String:
	return _sector_toast_text


func get_escort_mobility_state() -> Dictionary:
	return {
		"visible": _escort_immobilized or _escort_status_timer > 0.0,
		"vehicle_id": _escort_vehicle_id,
		"is_immobilized": _escort_immobilized,
		"repair_progress": _escort_repair_progress,
	}


func set_cinematic_skip_progress(progress: float) -> void:
	_skip_hold_progress = clampf(progress, 0.0, 1.0)
	queue_redraw()


func is_skip_button_held() -> bool:
	return _letterbox_active and ((_skip_touch_finger != -1) or _skip_mouse_pressed)


func get_skip_button_rect() -> Rect2:
	if _skip_btn_rect.size.x < 1.0:
		_rebuild_metrics()
	return _skip_btn_rect


func reset_hud_state() -> void:
	_hp = 100.0
	_max_hp = 100.0
	_stamina = 100.0
	_max_stamina = 100.0
	_stance = GameConstants.Stance.STANDING
	_is_mounted = false
	_is_downed = false
	_suppression = 0.0
	_lean_ratio = 0.0
	_in_foliage = false
	_stealth_factor = 0.0
	_bandage_active = false
	_bandage_progress = 0.0
	_can_bandage = false
	_fire_mode = GameConstants.FireMode.AUTO
	_grenade_type = GameConstants.GrenadeType.FRAG
	_is_ads = false
	_ads_blend = 0.0
	_is_reloading = false
	_reload_elapsed = 0.0
	_crosshair_bloom = 0.0
	_hitmarker_timer = 0.0
	_hitmarker_max_duration = HITMARKER_DURATION
	_damage_arcs.clear()
	_gunfire_pings.clear()
	_kill_feed.clear()
	_ping_active = false
	_ping_target_node = null
	_ping_timer = 0.0
	_radio_active = false
	_radio_timer = 0.0
	_revive_visible = false
	_revive_progress = 0.0
	_revive_is_dragging = false
	_mortar_active = false
	_mortar_lock_progress = 0.0
	_mortar_target_valid = false
	_fps_refresh_accum = FPS_REFRESH_INTERVAL
	_range_hit_text = ""
	_range_hit_timer = 0.0
	_range_hit_is_headshot = false
	_range_hit_count = 0
	_inspect_label_timer = 0.0
	_inspect_label_duration = 2.0
	_checkpoint_toast_text = ""
	_checkpoint_toast_timer = 0.0
	_banner_title = ""
	_banner_title_upper = ""
	_banner_subtitle = ""
	_banner_timer = 0.0
	_banner_duration = CINEMATIC_BANNER_DEFAULT_DURATION
	_sub_active = false
	_sub_callsign = ""
	_sub_speaker = ""
	_sub_text = ""
	_sub_color_hex = "#E8E4D8"
	_sub_color = Color(0.91, 0.894, 0.847, 1.0)
	_sub_timer = 0.0
	_sub_duration = 4.0
	_letterbox_active = false
	_letterbox_blend = 0.0
	_letterbox_sequence_id = ""
	_skip_hold_progress = 0.0
	_skip_touch_finger = -1
	_skip_mouse_pressed = false
	_sector_toast_text = ""
	_sector_toast_timer = 0.0
	_active_sector_index = 0
	_active_sector_id = ""
	_roe_banner_visible = false
	_roe_zone_id = ""
	_roe_label_vi = ""
	_roe_violation_text = ""
	_roe_violation_timer = 0.0
	_escort_vehicle_id = ""
	_escort_immobilized = false
	_escort_repair_progress = 0.0
	_escort_status_timer = 0.0
	_obj_progress = 0.0
	_obj_completed = false
	_pause_pressed = false
	_pause_mouse_pressed = false
	_pause_hovered = false
	_pause_touch_finger = -1
	queue_redraw()


# ==============================================================================
# FRAME UPDATE
# ==============================================================================

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return

	var cur_size: Vector2 = _get_effective_size()
	if cur_size.distance_squared_to(_layout_size) > 1.0:
		_rebuild_metrics()

	_anim_time += delta
	_low_hp_pulse += delta * 6.0

	if is_fps_counter_visible():
		_fps_refresh_accum += delta
		if _fps_refresh_accum >= FPS_REFRESH_INTERVAL:
			_fps_refresh_accum = 0.0
			var cur_fps: int = int(round(Engine.get_frames_per_second()))
			if cur_fps != _cached_fps_val:
				_cached_fps_val = cur_fps
				_cached_fps_text = "FPS: %d" % _cached_fps_val
	else:
		_fps_refresh_accum = FPS_REFRESH_INTERVAL

	if _range_hit_timer > 0.0:
		_range_hit_timer = maxf(0.0, _range_hit_timer - delta)

	if _inspect_label_timer > 0.0:
		_inspect_label_timer = maxf(0.0, _inspect_label_timer - delta)

	if _checkpoint_toast_timer > 0.0:
		_checkpoint_toast_timer = maxf(0.0, _checkpoint_toast_timer - delta)

	if _banner_timer > 0.0:
		_banner_timer = maxf(0.0, _banner_timer - delta)

	if _sub_active:
		_sub_timer = maxf(0.0, _sub_timer - delta)
		if _sub_timer <= 0.0:
			_sub_active = false
			_sub_text = ""

	var lb_target: float = 1.0 if _letterbox_active else 0.0
	if absf(_letterbox_blend - lb_target) > 0.001:
		_letterbox_blend = move_toward(_letterbox_blend, lb_target, delta * 3.8)
	else:
		_letterbox_blend = lb_target

	if _sector_toast_timer > 0.0:
		_sector_toast_timer = maxf(0.0, _sector_toast_timer - delta)

	if _roe_violation_timer > 0.0:
		_roe_violation_timer = maxf(0.0, _roe_violation_timer - delta)

	if not _escort_immobilized and _escort_status_timer > 0.0:
		_escort_status_timer = maxf(0.0, _escort_status_timer - delta)

	var target_ads: float = 1.0 if _is_ads else 0.0
	var ws: Node = _get_bound_weapon_system()
	if is_instance_valid(ws) and ws.has_method("get_ads_weight"):
		target_ads = clampf(float(ws.call("get_ads_weight")), 0.0, 1.0)
	_ads_blend = lerpf(_ads_blend, target_ads, clampf(delta * 14.0, 0.0, 1.0))

	_crosshair_bloom = maxf(0.0, _crosshair_bloom - delta * 26.0)

	if _is_reloading:
		_reload_elapsed += delta
		if _reload_elapsed >= _reload_duration:
			_is_reloading = false
			_reload_elapsed = 0.0

	if _hitmarker_timer > 0.0:
		_hitmarker_timer = maxf(0.0, _hitmarker_timer - delta)

	if _ping_active:
		_ping_timer -= delta
		if _ping_target_node != null and is_instance_valid(_ping_target_node) and _ping_target_node.is_inside_tree():
			var dead_v: Variant = _ping_target_node.get("is_dead")
			if dead_v != null and bool(dead_v):
				_ping_target_node = null
			else:
				_ping_world_pos = _ping_target_node.global_position + Vector3(0.0, 1.85, 0.0)
		if _ping_timer <= 0.0:
			_ping_active = false
			_ping_target_node = null
			_ping_timer = 0.0

	if _radio_active:
		_radio_timer -= delta
		if _radio_timer <= 0.0:
			_radio_active = false
			_radio_timer = 0.0

	for i in range(_damage_arcs.size() - 1, -1, -1):
		var entry: Dictionary = _damage_arcs[i]
		var rem: float = float(entry.get("timer", 0.0)) - delta
		if rem <= 0.0:
			_damage_arcs.remove_at(i)
		else:
			entry["timer"] = rem
			_damage_arcs[i] = entry

	for i in range(_gunfire_pings.size() - 1, -1, -1):
		var gp: Dictionary = _gunfire_pings[i]
		var rem_p: float = float(gp.get("timer", 0.0)) - delta
		if rem_p <= 0.0:
			_gunfire_pings.remove_at(i)
		else:
			gp["timer"] = rem_p
			_gunfire_pings[i] = gp

	for i in range(_kill_feed.size() - 1, -1, -1):
		var kf: Dictionary = _kill_feed[i]
		var rem_k: float = float(kf.get("timer", 0.0)) - delta
		if rem_k <= 0.0:
			_kill_feed.remove_at(i)
		else:
			kf["timer"] = rem_k
			_kill_feed[i] = kf

	queue_redraw()


# ==============================================================================
# INPUT HANDLING (100% iOS DOUBLE-TOUCH IMMUNE, SINGLE-TRIGGER PAUSE)
# ==============================================================================

func _input(event: InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventMouseMotion) and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	var tree: SceneTree = get_tree()
	var blocked: bool = (not is_visible_in_tree()) or (tree != null and tree.paused)

	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if _letterbox_active:
			if blocked:
				if not st.pressed and st.index == _skip_touch_finger:
					_skip_touch_finger = -1
				return
			if not is_finite(st.position.x) or not is_finite(st.position.y):
				if not st.pressed and st.index == _skip_touch_finger:
					_skip_touch_finger = -1
				return
			var skip_local: Vector2 = _to_local_pos(st.position)
			var in_skip: bool = _skip_btn_rect.grow(10.0 * _ui_scale).has_point(skip_local)
			if st.pressed:
				if in_skip and _skip_touch_finger == -1:
					_skip_touch_finger = st.index
					queue_redraw()
					_mark_viewport_handled()
			elif st.index == _skip_touch_finger:
				_skip_touch_finger = -1
				queue_redraw()
				_mark_viewport_handled()
			return
		if blocked:
			if not st.pressed and st.index == _pause_touch_finger:
				_pause_touch_finger = -1
				_pause_pressed = _pause_mouse_pressed
			return
		if not is_finite(st.position.x) or not is_finite(st.position.y):
			if not st.pressed and st.index == _pause_touch_finger:
				_pause_touch_finger = -1
				_pause_pressed = _pause_mouse_pressed
				queue_redraw()
			return
		var local_pt: Vector2 = _to_local_pos(st.position)
		if not is_finite(local_pt.x) or not is_finite(local_pt.y):
			return
		var in_pause: bool = _is_point_in_pause(local_pt)
		if st.pressed:
			if in_pause and _pause_touch_finger == -1:
				_pause_touch_finger = st.index
				_pause_pressed = true
				queue_redraw()
				_mark_viewport_handled()
		else:
			if st.index == _pause_touch_finger:
				_pause_touch_finger = -1
				var was_pressed: bool = _pause_pressed
				_pause_pressed = _pause_mouse_pressed
				queue_redraw()
				if was_pressed and in_pause:
					_trigger_pause()
				_mark_viewport_handled()
	elif event is InputEventMouseButton:
		if _letterbox_active:
			_handle_skip_mouse_button(event as InputEventMouseButton, false, blocked)
		else:
			_handle_pause_mouse_button(event as InputEventMouseButton, false, blocked)


func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventMouseMotion) and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	var tree: SceneTree = get_tree()
	var blocked: bool = (not is_visible_in_tree()) or (tree != null and tree.paused)

	if event is InputEventMouseMotion:
		if blocked or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			if _pause_hovered:
				_pause_hovered = false
				queue_redraw()
			return
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if not is_finite(mm.position.x) or not is_finite(mm.position.y):
			return
		var over: bool = _is_point_in_pause(mm.position)
		if over != _pause_hovered:
			_pause_hovered = over
			queue_redraw()
	elif event is InputEventMouseButton:
		if _letterbox_active:
			_handle_skip_mouse_button(event as InputEventMouseButton, true, blocked)
		else:
			_handle_pause_mouse_button(event as InputEventMouseButton, true, blocked)


func _handle_skip_mouse_button(mb: InputEventMouseButton, from_gui: bool, blocked: bool) -> void:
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

	if blocked:
		if not mb.pressed:
			_skip_mouse_pressed = false
		return
	if not is_finite(mb.position.x) or not is_finite(mb.position.y):
		if not mb.pressed:
			_skip_mouse_pressed = false
		return
	var local_pt: Vector2 = mb.position if from_gui else _to_local_pos(mb.position)
	var in_skip: bool = _skip_btn_rect.grow(10.0 * _ui_scale).has_point(local_pt)
	if mb.pressed and in_skip:
		_skip_mouse_pressed = true
		queue_redraw()
		if from_gui:
			accept_event()
		else:
			_mark_viewport_handled()
	elif not mb.pressed and _skip_mouse_pressed:
		_skip_mouse_pressed = false
		queue_redraw()
		if from_gui:
			accept_event()
		else:
			_mark_viewport_handled()


func _handle_pause_mouse_button(mb: InputEventMouseButton, from_gui: bool, blocked: bool) -> void:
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
		if not mb.pressed and _pause_mouse_pressed:
			_pause_mouse_pressed = false
			_pause_pressed = (_pause_touch_finger != -1)
			queue_redraw()
		return
	if not is_finite(mb.position.x) or not is_finite(mb.position.y):
		if not mb.pressed and _pause_mouse_pressed:
			_pause_mouse_pressed = false
			_pause_pressed = (_pause_touch_finger != -1)
			queue_redraw()
		return
	var local_pt: Vector2 = mb.position if from_gui else _to_local_pos(mb.position)
	if not is_finite(local_pt.x) or not is_finite(local_pt.y):
		return
	var in_pause: bool = _is_point_in_pause(local_pt)
	if mb.pressed and in_pause:
		_pause_mouse_pressed = true
		_pause_pressed = true
		queue_redraw()
		if from_gui:
			accept_event()
		else:
			_mark_viewport_handled()
	elif not mb.pressed and _pause_mouse_pressed:
		_pause_mouse_pressed = false
		_pause_pressed = (_pause_touch_finger != -1)
		queue_redraw()
		if in_pause:
			_trigger_pause()
		if from_gui:
			accept_event()
		else:
			_mark_viewport_handled()


func _is_point_in_pause(local_pt: Vector2) -> bool:
	var cur_size: Vector2 = _get_effective_size()
	if _pause_rect.size.x < 1.0 or cur_size.distance_squared_to(_layout_size) > 1.0:
		_rebuild_metrics()
	var hit_r: float = _pause_radius + PAUSE_HIT_SLOP_BASE * _ui_scale
	return local_pt.distance_squared_to(_pause_center) <= hit_r * hit_r


func _to_local_pos(screen_pos: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * screen_pos


func _trigger_pause() -> void:
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _last_pause_trigger_msec < PAUSE_DEBOUNCE_MSEC:
		return
	_last_pause_trigger_msec = now_ms
	var au: Node = _audio()
	if au != null and au.has_method("play_ui_click"):
		au.call("play_ui_click")
	var eb: Node = _eb()
	if eb != null and eb.has_signal("request_pause_toggle"):
		eb.emit_signal("request_pause_toggle")


func _mark_viewport_handled() -> void:
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.set_input_as_handled()


# ==============================================================================
# SAFE-AREA LAYOUT METRICS
# ==============================================================================

func _get_effective_size() -> Vector2:
	if size.x >= 64.0 and size.y >= 64.0:
		return size
	if is_inside_tree():
		var vp: Vector2 = get_viewport_rect().size
		if vp.x >= 64.0 and vp.y >= 64.0:
			return vp
	return Vector2(1280.0, 720.0)


func _rebuild_metrics() -> void:
	var vp: Vector2 = _get_effective_size()
	_layout_size = vp
	_ui_scale = clampf(minf(vp.x / 1280.0, vp.y / 720.0), 0.74, 1.30)

	_safe_left = MIN_SAFE_PAD_X
	_safe_right = MIN_SAFE_PAD_X
	_safe_top = MIN_SAFE_PAD_Y
	_safe_bottom = MIN_SAFE_PAD_BOTTOM

	var win_size: Vector2i = DisplayServer.window_get_size()
	var safe_rect: Rect2i = DisplayServer.get_display_safe_area()
	if win_size.x > 0 and win_size.y > 0 and safe_rect.size.x > 0 and safe_rect.size.y > 0:
		var win_pos: Vector2i = DisplayServer.window_get_position()
		var sx: float = vp.x / float(win_size.x)
		var sy: float = vp.y / float(win_size.y)
		var l_px: float = float(maxi(0, safe_rect.position.x - win_pos.x)) * sx
		var t_px: float = float(maxi(0, safe_rect.position.y - win_pos.y)) * sy
		var r_px: float = float(maxi(0, (win_pos.x + win_size.x) - (safe_rect.position.x + safe_rect.size.x))) * sx
		var b_px: float = float(maxi(0, (win_pos.y + win_size.y) - (safe_rect.position.y + safe_rect.size.y))) * sy
		_safe_left = clampf(maxf(MIN_SAFE_PAD_X, l_px + 10.0), MIN_SAFE_PAD_X, vp.x * 0.14)
		_safe_right = clampf(maxf(MIN_SAFE_PAD_X, r_px + 10.0), MIN_SAFE_PAD_X, vp.x * 0.14)
		_safe_top = clampf(maxf(MIN_SAFE_PAD_Y, t_px + 4.0), MIN_SAFE_PAD_Y, vp.y * 0.12)
		_safe_bottom = clampf(maxf(MIN_SAFE_PAD_BOTTOM, b_px + 6.0), MIN_SAFE_PAD_BOTTOM, vp.y * 0.14)

	var s: float = _ui_scale
	_pause_radius = PAUSE_VISUAL_RADIUS_BASE * s
	_pause_center = Vector2(vp.x - _safe_right - _pause_radius, _safe_top + _pause_radius + 2.0 * s)
	var pause_hit_r: float = _pause_radius + PAUSE_HIT_SLOP_BASE * s
	_pause_rect = Rect2(
		_pause_center - Vector2(pause_hit_r, pause_hit_r),
		Vector2(pause_hit_r * 2.0, pause_hit_r * 2.0)
	)
	var skip_w: float = 186.0 * s
	var skip_h: float = 30.0 * s
	_skip_btn_rect = Rect2(
		vp.x - _safe_right - skip_w,
		vp.y - _safe_bottom - skip_h,
		skip_w,
		skip_h
	)
	queue_redraw()


# ==============================================================================
# MASTER MINIMALIST HUD DRAW PASS (ULTRA-LOW DRAW CALLS)
# ==============================================================================

func _draw() -> void:
	var vp: Vector2 = _get_effective_size()
	if vp.distance_squared_to(_layout_size) > 1.0:
		_rebuild_metrics()
	var s: float = _ui_scale
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return

	_text_queue_count = 0

	var cam_info: Dictionary = _get_player_camera_pose()
	var player_pos: Vector3 = cam_info.get("pos", Vector3.ZERO) as Vector3
	var heading_deg: float = float(cam_info.get("heading_deg", 0.0))
	var yaw_rad: float = float(cam_info.get("yaw_rad", 0.0))
	var active_cam: Camera3D = cam_info.get("camera", null) as Camera3D

	# PASS 0: Mortar binocular optical vignette when active
	if _mortar_active and not _letterbox_active:
		_draw_mortar_binocular_backdrop(vp, s)

	# PASS 1: Single batched VectorIconDrawer geometry pass for ALL HUD visuals!
	VectorIconDrawer.begin_batch()

	if _letterbox_active or _letterbox_blend > 0.01:
		_draw_cinematic_letterbox_overlay(vp, s, font)

	if not _letterbox_active:
		_draw_status_vignettes(vp, s, font)
		_draw_world_3d_markers(vp, s, font, active_cam, player_pos)
		_draw_slim_compass_bar(vp, s, font, player_pos, heading_deg)
		if is_fps_counter_visible():
			_draw_fps_counter_pill(s, font)
		if _escort_immobilized or _escort_status_timer > 0.0:
			_draw_escort_mobility_pill(s, font)
		if _range_hit_timer > 0.0 and not _range_hit_text.is_empty():
			_draw_range_hit_banner(vp, s, font)
		if _sector_toast_timer > 0.0 and not _sector_toast_text.is_empty():
			_draw_sector_transition_toast(vp, s, font)
		if _checkpoint_toast_timer > 0.0 and not _checkpoint_toast_text.is_empty():
			_draw_checkpoint_toast(vp, s, font)
		if _roe_banner_visible or _roe_violation_timer > 0.0:
			_draw_roe_sanctuary_banner(vp, s, font)
		if _banner_timer > 0.0 and (not _banner_title_upper.is_empty() or not _banner_subtitle.is_empty()):
			_draw_cinematic_banner(vp, s, font)
		_draw_pause_circle(s)
		_draw_kill_feed(vp, s, font)

		if not _mortar_active:
			if GameConstants.SHOW_VIRTUAL_CROSSHAIR:
				_draw_dynamic_crosshair(vp, s)
		else:
			_draw_mortar_reticle(vp, s, font, player_pos)

		_draw_hitmarker(vp, s)
		_draw_damage_arcs(vp, s, player_pos, yaw_rad)

		if _bandage_active:
			_draw_bandage_progress_ring(vp, s, font)
		if _revive_visible:
			_draw_drag_revive_bar(vp, s, font)
		if _radio_active and not _radio_text.is_empty():
			_draw_radio_toast_bottom_left(vp, s, font)

		_draw_bottom_tactical_readout(vp, s, font)
	else:
		if _banner_timer > 0.0 and (not _banner_title_upper.is_empty() or not _banner_subtitle.is_empty()):
			_draw_cinematic_banner(vp, s, font)

	# Color-coded 5-speaker cinematic subtitle bar (active in both live gameplay & Tier-1 cutscenes)
	if _sub_active and _sub_timer > 0.0 and not _sub_text.is_empty():
		_draw_cinematic_subtitle_bar(vp, s, font)

	VectorIconDrawer.flush_batch(self)

	# PASS 2: Single contiguous font-atlas text flush
	_flush_text_queue(font)


func _queue_text(pos: Vector2, text: String, fsize: int, col: Color) -> void:
	if text.is_empty():
		return
	if _text_queue_count < _text_queue.size():
		var entry: Dictionary = _text_queue[_text_queue_count]
		entry["pos"] = pos
		entry["text"] = text
		entry["size"] = fsize
		entry["color"] = col
	else:
		_text_queue.append({
			"pos": pos,
			"text": text,
			"size": fsize,
			"color": col,
		})
	_text_queue_count += 1


func _flush_text_queue(font: Font) -> void:
	for i in range(_text_queue_count):
		var entry: Dictionary = _text_queue[i]
		draw_string(
			font,
			entry["pos"] as Vector2,
			str(entry["text"]),
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			int(entry["size"]),
			entry["color"] as Color
		)
	_text_queue_count = 0


# ==============================================================================
# 1. LOW-HP VIGNETTE, SUPPRESSION & DOWNED ALERT
# ==============================================================================

func _draw_status_vignettes(vp: Vector2, s: float, font: Font) -> void:
	var hp_ratio: float = clampf(_hp / maxf(_max_hp, 1.0), 0.0, 1.0)
	if hp_ratio < 0.36 or _is_downed:
		var sev: float = 1.0 if _is_downed else clampf((0.36 - hp_ratio) / 0.36, 0.0, 1.0)
		var pulse: float = 0.65 + 0.35 * sin(_low_hp_pulse)
		var edge_a: float = sev * 0.34 * pulse
		var col_red: Color = Color(0.76, 0.08, 0.08, edge_a)
		var band: float = 24.0 * s
		VectorIconDrawer.batch_rect_filled(Rect2(0.0, 0.0, vp.x, band), col_red)
		VectorIconDrawer.batch_rect_filled(Rect2(0.0, vp.y - band, vp.x, band), col_red)
		VectorIconDrawer.batch_rect_filled(Rect2(0.0, band, band, vp.y - band * 2.0), col_red)
		VectorIconDrawer.batch_rect_filled(Rect2(vp.x - band, band, band, vp.y - band * 2.0), col_red)

	if _suppression > 0.14:
		var sa: float = clampf(_suppression * 0.28, 0.0, 0.28)
		var col_sup: Color = Color(0.02, 0.03, 0.03, sa)
		var sband: float = 34.0 * s
		VectorIconDrawer.batch_rect_filled(Rect2(0.0, 0.0, vp.x, sband), col_sup)
		VectorIconDrawer.batch_rect_filled(Rect2(0.0, vp.y - sband, vp.x, sband), col_sup)

	if _is_downed:
		var msg: String = "BẠN ĐÃ BỊ THƯƠNG - CHỜ ĐỒNG ĐỘI TIỂU ĐỘI 3 ĐẾN CỨU!"
		var fsize: int = maxi(12, int(round(15.0 * s)))
		var tw: float = font.get_string_size(msg, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize).x
		var bw: float = tw + 30.0 * s
		var bh: float = 32.0 * s
		var rect: Rect2 = Rect2(vp.x * 0.5 - bw * 0.5, vp.y * 0.33, bw, bh)
		VectorIconDrawer.batch_rect_filled(rect, Color(0.22, 0.04, 0.04, 0.86))
		VectorIconDrawer.batch_rect_outline(rect, COL_CRIMSON, 1.6 * s)
		_queue_text(Vector2(rect.position.x + 15.0 * s, rect.position.y + bh * 0.68), msg, fsize, COL_TEXT)


# ==============================================================================
# 2. ULTRA-SLIM TOP COMPASS BAR (NO MINIMAP, NO SQUAD STRIP)
# ==============================================================================

func _draw_slim_compass_bar(vp: Vector2, s: float, font: Font, player_pos: Vector3, heading_deg: float) -> void:
	var tape_w: float = minf(340.0 * s, vp.x * 0.36)
	var tape_h: float = 24.0 * s
	var cx: float = vp.x * 0.5
	var top_y: float = _safe_top + 2.0 * s
	var rect: Rect2 = Rect2(cx - tape_w * 0.5, top_y, tape_w, tape_h)

	# Ultra-slim translucent backdrop + crisp bottom hairline
	VectorIconDrawer.batch_rect_filled(rect, Color(0.04, 0.06, 0.05, 0.44))
	VectorIconDrawer.batch_rect_filled(Rect2(rect.position.x, rect.end.y - 1.0 * s, tape_w, 1.0 * s), COL_HAIRLINE)

	var span_deg: float = 120.0
	var px_per_deg: float = tape_w / span_deg
	var half_w: float = tape_w * 0.48
	var base_deg: int = int(floor(heading_deg / 15.0)) * 15
	var fs_card: int = maxi(10, int(round(11.5 * s)))
	var fs_deg: int = maxi(8, int(round(9.5 * s)))

	for step_i in range(-5, 6):
		var mark_deg: int = posmod(base_deg + step_i * 15, 360)
		var delta_deg: float = _angle_diff_deg(float(mark_deg), heading_deg)
		if absf(delta_deg) > span_deg * 0.48:
			continue
		var mx: float = cx + delta_deg * px_per_deg
		var edge_fade: float = clampf(1.0 - absf(delta_deg) / (span_deg * 0.5), 0.12, 1.0)
		var is_cardinal: bool = (mark_deg % 90 == 0)
		var tick_h: float = (6.5 if is_cardinal else 3.8) * s
		var tick_w: float = (1.5 if is_cardinal else 1.0) * s
		var tick_col: Color = Color(COL_TEXT.r, COL_TEXT.g, COL_TEXT.b, 0.78 * edge_fade)
		VectorIconDrawer.batch_rect_filled(Rect2(mx - tick_w * 0.5, rect.end.y - tick_h, tick_w, tick_h), tick_col)

		var lbl: String = _compass_label_for_deg(mark_deg)
		if not lbl.is_empty():
			var fs: int = fs_card if is_cardinal else fs_deg
			var lcol: Color = Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, edge_fade) if mark_deg == 0 else Color(COL_TEXT.r, COL_TEXT.g, COL_TEXT.b, (0.94 if is_cardinal else 0.62) * edge_fade)
			var tw: float = font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
			_queue_text(Vector2(mx - tw * 0.5, rect.position.y + 14.0 * s), lbl, fs, lcol)

	# Brief red enemy gunfire edge ticks on compass
	for gp in _gunfire_pings:
		var gpos: Vector3 = gp.get("pos", Vector3.ZERO) as Vector3
		var gb: float = _bearing_deg_to(player_pos, gpos)
		var gd: float = _angle_diff_deg(gb, heading_deg)
		var gx: float = clampf(cx + gd * px_per_deg, cx - half_w, cx + half_w)
		var galpha: float = clampf(float(gp.get("timer", 0.0)) / GUNFIRE_PING_DURATION, 0.0, 1.0)
		VectorIconDrawer.batch_rect_filled(Rect2(gx - 2.2 * s, rect.position.y + 1.5 * s, 4.4 * s, 4.4 * s), Color(COL_CRIMSON.r, COL_CRIMSON.g, COL_CRIMSON.b, 0.92 * galpha))

	# Pulsing Gold Objective Diamond + distance on compass
	if _obj_has_pos:
		var ob: float = _bearing_deg_to(player_pos, _obj_world_pos)
		var od: float = _angle_diff_deg(ob, heading_deg)
		var ox: float = clampf(cx + od * px_per_deg, cx - half_w, cx + half_w)
		var pulse_r: float = (4.8 + 1.0 * sin(_anim_time * 5.2)) * s
		var opip: Vector2 = Vector2(ox, rect.end.y - 3.5 * s)
		var diamond: PackedVector2Array = PackedVector2Array([
			opip + Vector2(0.0, -pulse_r),
			opip + Vector2(pulse_r, 0.0),
			opip + Vector2(0.0, pulse_r),
			opip + Vector2(-pulse_r, 0.0),
		])
		VectorIconDrawer.batch_polygon(diamond, COL_GOLD)

		var dist_m: int = int(round(Vector2(_obj_world_pos.x - player_pos.x, _obj_world_pos.z - player_pos.z).length()))
		var dtxt: String = "%dm" % dist_m
		var fs_d: int = maxi(8, int(round(9.5 * s)))
		var dtw: float = font.get_string_size(dtxt, HORIZONTAL_ALIGNMENT_CENTER, -1, fs_d).x
		var dx_pos: float = ox - dtw * 0.5
		if absf(ox - cx) < 28.0 * s:
			dx_pos = cx + 22.0 * s
		_queue_text(Vector2(dx_pos, rect.end.y + 11.5 * s), dtxt, fs_d, COL_GOLD)

	# Active Tactical Ping Chevron on compass (Cyan / Red)
	if _ping_active and _ping_timer > 0.0:
		var pb: float = _bearing_deg_to(player_pos, _ping_world_pos)
		var pd: float = _angle_diff_deg(pb, heading_deg)
		var px: float = clampf(cx + pd * px_per_deg, cx - half_w, cx + half_w)
		var pcol: Color = _get_ping_color()
		var palpha: float = clampf(_ping_timer / 1.2, 0.0, 1.0)
		pcol.a *= palpha
		var pc: Vector2 = Vector2(px, rect.position.y + 5.5 * s)
		var chev: PackedVector2Array = PackedVector2Array([
			pc + Vector2(-4.5 * s, -2.5 * s),
			pc + Vector2(0.0, 3.0 * s),
			pc + Vector2(4.5 * s, -2.5 * s),
		])
		VectorIconDrawer.batch_polyline(chev, pcol, maxf(2.0 * s, 1.5))

	# Center pointer triangle & subtle heading digits
	var tri: PackedVector2Array = PackedVector2Array([
		Vector2(cx, rect.position.y + 4.5 * s),
		Vector2(cx - 4.0 * s, rect.position.y - 1.5 * s),
		Vector2(cx + 4.0 * s, rect.position.y - 1.5 * s),
	])
	VectorIconDrawer.batch_polygon(tri, COL_AMBER)

	var h_txt: String = "%03d" % posmod(int(round(heading_deg)), 360)
	var h_fs: int = maxi(8, int(round(9.5 * s)))
	var h_tw: float = font.get_string_size(h_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, h_fs).x
	_queue_text(Vector2(cx - h_tw * 0.5, rect.end.y + 11.5 * s), h_txt, h_fs, COL_TEXT_DIM)

	# Ultra-minimal objective whisper centered below compass (no bulky card!)
	if not _obj_title.is_empty():
		var fs_obj: int = maxi(9, int(round(10.5 * s)))
		var max_obj_w: float = minf(380.0 * s, vp.x * 0.42)
		var obj_disp: String = _truncate_string(font, _obj_title, fs_obj, max_obj_w)
		var otw: float = font.get_string_size(obj_disp, HORIZONTAL_ALIGNMENT_CENTER, -1, fs_obj).x
		var obj_col: Color = COL_EMERALD if _obj_completed else Color(COL_TEXT.r, COL_TEXT.g, COL_TEXT.b, 0.80)
		_queue_text(Vector2(cx - otw * 0.5, rect.end.y + 25.0 * s), obj_disp, fs_obj, obj_col)
		if _obj_progress > 0.005 and not _obj_completed:
			var pw: float = minf(otw, 160.0 * s)
			var prect: Rect2 = Rect2(cx - pw * 0.5, rect.end.y + 28.5 * s, pw, 2.5 * s)
			VectorIconDrawer.batch_rect_filled(prect, COL_TRACK)
			VectorIconDrawer.batch_rect_filled(Rect2(prect.position, Vector2(pw * clampf(_obj_progress, 0.0, 1.0), prect.size.y)), COL_GOLD)


# ==============================================================================
# 3. TOP-RIGHT PAUSE BUTTON, TOP-LEFT FPS PILL & FIRING RANGE TELEMETRY BANNER
# ==============================================================================

func _draw_fps_counter_pill(s: float, font: Font) -> void:
	var fs: int = maxi(9, int(round(10.5 * s)))
	var tw: float = font.get_string_size(_cached_fps_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pill_w: float = maxf(tw + 24.0 * s, 64.0 * s)
	var pill_h: float = 20.0 * s
	var rect: Rect2 = Rect2(_safe_left, _safe_top + 2.0 * s, pill_w, pill_h)
	var dot_col: Color = COL_EMERALD if _cached_fps_val >= 50 else (COL_AMBER if _cached_fps_val >= 30 else COL_CRIMSON)
	VectorIconDrawer.batch_pill(rect, Color(0.04, 0.06, 0.05, 0.58), Color(dot_col.r, dot_col.g, dot_col.b, 0.52), 1.5, 6)
	VectorIconDrawer.batch_circle(Vector2(rect.position.x + 10.0 * s, rect.get_center().y), 2.8 * s, dot_col, 10)
	_queue_text(Vector2(rect.position.x + 17.5 * s, rect.position.y + 13.8 * s), _cached_fps_text, fs, COL_TEXT)


func _draw_range_hit_banner(vp: Vector2, s: float, font: Font) -> void:
	var fade_in: float = clampf((RANGE_HIT_DURATION - _range_hit_timer) / 0.14, 0.0, 1.0)
	var fade_out: float = clampf(_range_hit_timer / 0.45, 0.0, 1.0)
	var alpha: float = minf(fade_in, fade_out)
	if alpha <= 0.02:
		return
	var fs: int = maxi(10, int(round(11.5 * s)))
	var tw: float = font.get_string_size(_range_hit_text, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
	var strip_w: float = clampf(tw + 28.0 * s, 180.0 * s, vp.x * 0.56)
	var strip_h: float = 24.0 * s
	var cx: float = vp.x * 0.5
	var top_y: float = _safe_top + 60.0 * s
	var rect: Rect2 = Rect2(cx - strip_w * 0.5, top_y, strip_w, strip_h)

	var bg_col: Color = Color(0.04, 0.10, 0.06, 0.78 * alpha) if _range_hit_is_headshot else Color(0.08, 0.07, 0.04, 0.74 * alpha)
	var accent_col: Color = COL_GOLD if _range_hit_is_headshot else COL_AMBER
	var bar_col: Color = COL_EMERALD if _range_hit_is_headshot else COL_AMBER
	VectorIconDrawer.batch_rect_filled(rect, bg_col)
	VectorIconDrawer.batch_rect_outline(rect, Color(accent_col.r, accent_col.g, accent_col.b, 0.84 * alpha), 1.5)
	VectorIconDrawer.batch_rect_filled(Rect2(rect.position.x, rect.position.y, 3.5 * s, strip_h), Color(bar_col.r, bar_col.g, bar_col.b, alpha))
	VectorIconDrawer.batch_rect_filled(Rect2(rect.end.x - 3.5 * s, rect.position.y, 3.5 * s, strip_h), Color(bar_col.r, bar_col.g, bar_col.b, alpha))
	var text_col: Color = Color(accent_col.r, accent_col.g, accent_col.b, alpha) if _range_hit_is_headshot else Color(COL_TEXT.r, COL_TEXT.g, COL_TEXT.b, alpha)
	_queue_text(Vector2(cx - tw * 0.5, rect.position.y + 16.0 * s), _range_hit_text, fs, text_col)


func _draw_checkpoint_toast(vp: Vector2, s: float, font: Font) -> void:
	var fade_in: float = clampf((CHECKPOINT_TOAST_DURATION - _checkpoint_toast_timer) / 0.22, 0.0, 1.0)
	var fade_out: float = clampf(_checkpoint_toast_timer / 0.55, 0.0, 1.0)
	var alpha: float = minf(fade_in, fade_out)
	if alpha <= 0.02:
		return

	var fs: int = maxi(9, int(round(10.5 * s)))
	var max_text_w: float = minf(420.0 * s, vp.x * 0.54)
	var disp: String = _truncate_string(font, _checkpoint_toast_text, fs, max_text_w)
	var tw: float = font.get_string_size(disp, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pill_w: float = tw + 36.0 * s
	var pill_h: float = 22.0 * s
	var cx: float = vp.x * 0.5
	var top_y: float = _safe_top + (88.0 * s if _range_hit_timer > 0.0 else 60.0 * s)
	var rect: Rect2 = Rect2(cx - pill_w * 0.5, top_y, pill_w, pill_h)

	var em_col: Color = Color(COL_EMERALD.r, COL_EMERALD.g, COL_EMERALD.b, alpha)
	VectorIconDrawer.batch_pill(
		rect,
		Color(0.03, 0.10, 0.06, 0.78 * alpha),
		Color(COL_EMERALD.r, COL_EMERALD.g, COL_EMERALD.b, 0.82 * alpha),
		1.5,
		6
	)
	VectorIconDrawer.draw_icon(
		self,
		"check",
		Vector2(rect.position.x + 14.0 * s, rect.get_center().y),
		11.0 * s,
		em_col,
		maxf(1.8 * s, 1.5)
	)
	_queue_text(
		Vector2(rect.position.x + 25.0 * s, rect.position.y + 15.0 * s),
		disp,
		fs,
		Color(COL_TEXT.r, COL_TEXT.g, COL_TEXT.b, 0.96 * alpha)
	)


func _get_cinematic_banner_bottom_y(s: float) -> float:
	if _banner_timer <= 0.0 or (_banner_title_upper.is_empty() and _banner_subtitle.is_empty()):
		return -1.0
	var has_title: bool = not _banner_title_upper.is_empty()
	var has_sub: bool = not _banner_subtitle.is_empty()
	var banner_h: float = (48.0 if (has_title and has_sub) else 32.0) * s
	var top_offset: float = 72.0 * s
	if _checkpoint_toast_timer > 0.0 and _range_hit_timer > 0.0:
		top_offset = 116.0 * s
	elif _checkpoint_toast_timer > 0.0 or _range_hit_timer > 0.0:
		top_offset = 90.0 * s
	return _safe_top + top_offset + banner_h


func _format_speaker_callsign(raw_callsign: String) -> String:
	var cs: String = raw_callsign.strip_edges()
	if cs.is_empty():
		return ""
	var up: String = cs.to_upper()
	match up:
		"TRUC_BAN":
			return "TRỰC BAN"
		"XA_MAT":
			return "ĐỒN XA MÁT"
		"TRUC_BAN_F5":
			return "TRỰC BAN F5"
		_:
			if up.find("_") != -1:
				return up.replace("_", " ")
			return cs


func _draw_cinematic_banner(vp: Vector2, s: float, font: Font) -> void:
	var fade_in: float = clampf((_banner_duration - _banner_timer) / 0.35, 0.0, 1.0)
	var fade_out: float = clampf(_banner_timer / 0.65, 0.0, 1.0)
	var alpha: float = minf(fade_in, fade_out)
	if alpha <= 0.02:
		return

	var has_title: bool = not _banner_title_upper.is_empty()
	var has_sub: bool = not _banner_subtitle.is_empty()
	var fs_title: int = maxi(12, int(round(15.0 * s)))
	var fs_sub: int = maxi(9, int(round(11.0 * s)))
	var max_text_w: float = minf(520.0 * s, vp.x * 0.64)

	var disp_title: String = _truncate_string(font, _banner_title_upper, fs_title, max_text_w) if has_title else ""
	var disp_sub: String = _truncate_string(font, _banner_subtitle, fs_sub, max_text_w) if has_sub else ""
	var title_w: float = font.get_string_size(disp_title, HORIZONTAL_ALIGNMENT_CENTER, -1, fs_title).x if has_title else 0.0
	var sub_w: float = font.get_string_size(disp_sub, HORIZONTAL_ALIGNMENT_CENTER, -1, fs_sub).x if has_sub else 0.0

	var banner_w: float = clampf(maxf(title_w, sub_w) + 54.0 * s, 260.0 * s, vp.x * 0.70)
	var banner_h: float = (48.0 if (has_title and has_sub) else 32.0) * s
	var cx: float = vp.x * 0.5
	var top_offset: float = 72.0 * s
	if _checkpoint_toast_timer > 0.0 and _range_hit_timer > 0.0:
		top_offset = 116.0 * s
	elif _checkpoint_toast_timer > 0.0 or _range_hit_timer > 0.0:
		top_offset = 90.0 * s
	var rect: Rect2 = Rect2(cx - banner_w * 0.5, _safe_top + top_offset, banner_w, banner_h)

	# Dark military slate translucent backing
	VectorIconDrawer.batch_rect_filled(rect, Color(0.03, 0.05, 0.04, 0.74 * alpha))

	# Expanding CoD-style amber top accent hairline & crisp bottom hairline
	var reveal: float = clampf((_banner_duration - _banner_timer) / 0.28, 0.0, 1.0)
	var accent_w: float = banner_w * (0.25 + 0.75 * reveal)
	VectorIconDrawer.batch_rect_filled(
		Rect2(cx - accent_w * 0.5, rect.position.y, accent_w, 2.0 * s),
		Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.94 * alpha)
	)
	VectorIconDrawer.batch_rect_filled(
		Rect2(rect.position.x, rect.end.y - 1.0 * s, banner_w, 1.0 * s),
		Color(COL_HAIRLINE.r, COL_HAIRLINE.g, COL_HAIRLINE.b, 0.55 * alpha)
	)

	# Crisp vertical amber edge bars
	var edge_col: Color = Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.86 * alpha)
	VectorIconDrawer.batch_rect_filled(Rect2(rect.position.x, rect.position.y, 3.0 * s, banner_h), edge_col)
	VectorIconDrawer.batch_rect_filled(Rect2(rect.end.x - 3.0 * s, rect.position.y, 3.0 * s, banner_h), edge_col)

	if has_title and has_sub:
		_queue_text(
			Vector2(cx - title_w * 0.5, rect.position.y + 21.5 * s),
			disp_title,
			fs_title,
			Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.98 * alpha)
		)
		_queue_text(
			Vector2(cx - sub_w * 0.5, rect.position.y + 39.0 * s),
			disp_sub,
			fs_sub,
			Color(COL_TEXT.r, COL_TEXT.g, COL_TEXT.b, 0.86 * alpha)
		)
	elif has_title:
		_queue_text(
			Vector2(cx - title_w * 0.5, rect.position.y + 21.5 * s),
			disp_title,
			fs_title,
			Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.98 * alpha)
		)
	else:
		_queue_text(
			Vector2(cx - sub_w * 0.5, rect.position.y + 20.5 * s),
			disp_sub,
			fs_sub,
			Color(COL_TEXT.r, COL_TEXT.g, COL_TEXT.b, 0.90 * alpha)
		)


func _draw_pause_circle(s: float) -> void:
	var c: Vector2 = _pause_center
	var r: float = _pause_radius
	var bg: Color = Color(0.24, 0.16, 0.08, 0.84) if _pause_pressed else (Color(0.12, 0.16, 0.14, 0.72) if _pause_hovered else Color(0.05, 0.07, 0.06, 0.50))
	var ring: Color = COL_AMBER if (_pause_pressed or _pause_hovered) else COL_HAIRLINE
	var icon_col: Color = COL_GOLD if _pause_pressed else COL_TEXT

	VectorIconDrawer.batch_circle(c, r, bg, 22)
	VectorIconDrawer.batch_arc(c, r, 0.0, TAU, 22, ring, maxf((2.0 if (_pause_pressed or _pause_hovered) else 1.4) * s, 1.5))
	VectorIconDrawer.draw_icon(self, "pause", c, r * 0.92, icon_col, maxf(1.8 * s, 1.5))


# ==============================================================================
# 4. 3D WORLD-PROJECTED MARKERS (OBJECTIVE DIAMOND & TACTICAL PING)
# ==============================================================================

func _draw_world_3d_markers(vp: Vector2, s: float, font: Font, cam: Camera3D, player_pos: Vector3) -> void:
	if cam == null or not is_instance_valid(cam):
		return
	var screen_c: Vector2 = vp * 0.5

	# 4A. World Objective Diamond Marker
	if _obj_has_pos and not _obj_completed:
		var obj_wpos: Vector3 = _obj_world_pos + Vector3(0.0, 2.2, 0.0)
		var proj: Dictionary = _project_world_point(cam, obj_wpos, vp, s)
		var pt: Vector2 = proj.get("pos", screen_c) as Vector2
		var dist_m: int = int(round(player_pos.distance_to(_obj_world_pos)))
		var center_dist: float = pt.distance_to(screen_c)
		var aim_fade: float = clampf((center_dist - 18.0 * s) / (56.0 * s), 0.24, 0.92)
		if not bool(proj.get("on_screen", true)):
			aim_fade = 0.58

		var pulse: float = 1.0 + 0.12 * sin(_anim_time * 4.8)
		var dr: float = 8.5 * s * pulse
		var gcol: Color = Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, aim_fade)
		var diamond_pts: PackedVector2Array = PackedVector2Array([
			pt + Vector2(0.0, -dr),
			pt + Vector2(dr, 0.0),
			pt + Vector2(0.0, dr),
			pt + Vector2(-dr, 0.0),
			pt + Vector2(0.0, -dr),
		])
		VectorIconDrawer.batch_polyline(diamond_pts, gcol, maxf(1.8 * s, 1.5))
		VectorIconDrawer.batch_circle(pt, 2.4 * s, gcol, 10)

		var dtxt: String = "%dm" % dist_m
		var fs_m: int = maxi(9, int(round(10.0 * s)))
		var tw: float = font.get_string_size(dtxt, HORIZONTAL_ALIGNMENT_CENTER, -1, fs_m).x
		_queue_text(Vector2(pt.x - tw * 0.5, pt.y + dr + 12.0 * s), dtxt, fs_m, gcol)

	# 4B. 3D Tactical Ping Marker (diamond + distance + Vietnamese label, fades after 8s)
	if _ping_active and _ping_timer > 0.0:
		var p_proj: Dictionary = _project_world_point(cam, _ping_world_pos, vp, s)
		var ppt: Vector2 = p_proj.get("pos", screen_c) as Vector2
		var p_dist: int = int(round(player_pos.distance_to(_ping_world_pos)))
		var fade_out: float = clampf(_ping_timer / 1.2, 0.0, 1.0)
		var pcol: Color = _get_ping_color()
		pcol.a = 0.95 * fade_out

		var pr: float = (9.5 + 1.2 * sin(_anim_time * 6.5)) * s
		var p_diamond: PackedVector2Array = PackedVector2Array([
			ppt + Vector2(0.0, -pr),
			ppt + Vector2(pr, 0.0),
			ppt + Vector2(0.0, pr),
			ppt + Vector2(-pr, 0.0),
			ppt + Vector2(0.0, -pr),
		])
		VectorIconDrawer.batch_polyline(p_diamond, pcol, maxf(2.1 * s, 1.6))
		VectorIconDrawer.batch_circle(ppt, 2.8 * s, pcol, 10)

		var ping_lbl: String = "%s  %dm" % [_get_ping_label(), p_dist]
		var fs_p: int = maxi(9, int(round(10.5 * s)))
		var ptw: float = font.get_string_size(ping_lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, fs_p).x
		var pill_r: Rect2 = Rect2(ppt.x - ptw * 0.5 - 6.0 * s, ppt.y - pr - 20.0 * s, ptw + 12.0 * s, 16.0 * s)
		VectorIconDrawer.batch_rect_filled(pill_r, Color(0.04, 0.06, 0.05, 0.72 * fade_out))
		VectorIconDrawer.batch_rect_outline(pill_r, Color(pcol.r, pcol.g, pcol.b, 0.70 * fade_out), 1.5)
		_queue_text(Vector2(pill_r.position.x + 6.0 * s, pill_r.position.y + 12.0 * s), ping_lbl, fs_p, pcol)


func _project_world_point(cam: Camera3D, wpos: Vector3, vp: Vector2, s: float) -> Dictionary:
	var pad_x: float = _safe_left + 32.0 * s
	var pad_r: float = vp.x - _safe_right - 32.0 * s
	var pad_t: float = _safe_top + 46.0 * s
	var pad_b: float = vp.y - _safe_bottom - 110.0 * s
	if cam == null or not is_instance_valid(cam) or not cam.is_inside_tree():
		return {"pos": vp * 0.5, "on_screen": false, "behind": true}
	var is_behind: bool = cam.is_position_behind(wpos)
	var raw_pt: Vector2 = cam.unproject_position(wpos)
	var center: Vector2 = vp * 0.5

	if is_behind:
		var dir: Vector2 = (center - raw_pt)
		if dir.length_squared() < 0.001:
			dir = Vector2(0.0, 1.0)
		else:
			dir = dir.normalized()
		raw_pt = center + dir * maxf(vp.x, vp.y)

	var on_screen: bool = (not is_behind) and raw_pt.x >= pad_x and raw_pt.x <= pad_r and raw_pt.y >= pad_t and raw_pt.y <= pad_b
	var clamped: Vector2 = Vector2(
		clampf(raw_pt.x, pad_x, maxf(pad_x + 4.0, pad_r)),
		clampf(raw_pt.y, pad_t, maxf(pad_t + 4.0, pad_b))
	)
	return {"pos": clamped, "on_screen": on_screen, "behind": is_behind}


func _get_ping_color() -> Color:
	var k: String = _ping_kind.to_lower()
	if k == "enemy" or k == "hostile" or k == "target" or k == "vehicle":
		return COL_CRIMSON
	if k == "cover" or k == "hold" or k == "defend":
		return COL_GOLD
	return COL_CYAN


func _get_ping_label() -> String:
	var k: String = _ping_kind.to_lower()
	if k == "enemy" or k == "hostile" or k == "target" or k == "vehicle":
		return "ĐỊCH"
	if k == "cover" or k == "hold" or k == "defend":
		return "ẨN NẤP"
	return "TIẾN"


# ==============================================================================
# 5. COMPACT BOTTOM TACTICAL READOUT (ABOVE WEAPON STRIP)
# ==============================================================================

func _draw_bottom_tactical_readout(vp: Vector2, s: float, font: Font) -> void:
	var pill_w: float = minf(284.0 * s, vp.x * 0.34)
	var pill_h: float = 42.0 * s
	var cx: float = vp.x * 0.5

	# Sit cleanly above bottom-center weapon strip
	var strip_top_y: float = vp.y - _safe_bottom - 62.0 * s
	var cs: Node = _state()
	if cs != null and cs.has_method("get_hud_control_config"):
		var ws_cfg: Dictionary = cs.call("get_hud_control_config", "weapon_strip") as Dictionary
		var ws_y_norm: float = float(ws_cfg.get("y", 0.92))
		var ws_scale: float = float(ws_cfg.get("scale", 1.0))
		if ws_y_norm > 0.72:
			var safe_h: float = maxf(vp.y - _safe_top - _safe_bottom, 120.0)
			var ws_cy: float = _safe_top + ws_y_norm * safe_h
			strip_top_y = minf(strip_top_y, ws_cy - 21.0 * s * ws_scale - 8.0 * s)

	var pill_y: float = clampf(strip_top_y - pill_h, vp.y * 0.55, vp.y - _safe_bottom - pill_h - 46.0 * s)
	var rect: Rect2 = Rect2(cx - pill_w * 0.5, pill_y, pill_w, pill_h)

	# Sleek translucent military pill
	VectorIconDrawer.batch_pill(rect, COL_BG_SLATE, COL_HAIRLINE, maxf(1.2 * s, 1.5), 8)

	var hp_ratio: float = clampf(_hp / maxf(_max_hp, 1.0), 0.0, 1.0)
	var hp_col: Color = Color(COL_EMERALD.r, COL_EMERALD.g, COL_EMERALD.b, 0.42)
	if hp_ratio <= 0.30:
		var pulse_c: float = 0.60 + 0.40 * sin(_low_hp_pulse)
		hp_col = Color(COL_CRIMSON.r, COL_CRIMSON.g, COL_CRIMSON.b, pulse_c)
	elif hp_ratio <= 0.60:
		var pulse_a: float = 0.68 + 0.32 * sin(_low_hp_pulse * 0.75)
		hp_col = Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, pulse_a)
	elif hp_ratio < 0.99:
		hp_col = Color(COL_EMERALD.r, COL_EMERALD.g, COL_EMERALD.b, 0.78)

	# Thin HP bar along inner bottom edge (subtle at full HP, pulses amber/red below 60%)
	var bar_inset: float = 18.0 * s
	var bar_w: float = pill_w - bar_inset * 2.0
	var bar_y: float = rect.end.y - 5.5 * s
	var bar_h: float = 3.0 * s
	VectorIconDrawer.batch_rect_filled(Rect2(rect.position.x + bar_inset, bar_y, bar_w, bar_h), Color(0.14, 0.18, 0.16, 0.45 if hp_ratio >= 0.99 else 0.78))
	if hp_ratio > 0.005:
		VectorIconDrawer.batch_rect_filled(Rect2(rect.position.x + bar_inset, bar_y, bar_w * hp_ratio, bar_h), hp_col)

	# Left: Active stance label (DUNG / NGOI / NAM / ...) + optional HP number when damaged
	var stance_txt: String = _get_active_stance_label()
	var fs_st: int = maxi(9, int(round(10.5 * s)))
	var st_col: Color = COL_AMBER if (_stance == GameConstants.Stance.PRONE or _stance == GameConstants.Stance.CROUCHING or _is_mounted) else COL_TEXT_DIM
	var lx: float = rect.position.x + 16.0 * s
	if hp_ratio < 0.96:
		_queue_text(Vector2(lx, rect.position.y + 15.5 * s), stance_txt, fs_st, st_col)
		var hp_txt: String = "%d HP" % int(ceil(_hp))
		_queue_text(Vector2(lx, rect.position.y + 29.0 * s), hp_txt, maxi(9, int(round(10.0 * s))), hp_col)
	else:
		_queue_text(Vector2(lx, rect.position.y + 23.0 * s), stance_txt, fs_st, st_col)

	# Center: Large crisp MAG / RESERVE ammo readout (or sleek reload bar)
	var mid_x: float = rect.position.x + pill_w * 0.48
	if _is_reloading and _reload_duration > 0.05:
		var r_ratio: float = clampf(_reload_elapsed / _reload_duration, 0.0, 1.0)
		var r_lbl: String = "NẠP ĐẠN..."
		var r_tw: float = font.get_string_size(r_lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, fs_st).x
		_queue_text(Vector2(mid_x - r_tw * 0.5, rect.position.y + 16.5 * s), r_lbl, fs_st, COL_GOLD)
		var rb_w: float = 84.0 * s
		var rbar: Rect2 = Rect2(mid_x - rb_w * 0.5, rect.position.y + 22.0 * s, rb_w, 4.5 * s)
		VectorIconDrawer.batch_rect_filled(rbar, COL_TRACK)
		VectorIconDrawer.batch_rect_filled(Rect2(rbar.position, Vector2(rb_w * r_ratio, rbar.size.y)), COL_GOLD)
	else:
		var low_ammo: bool = (_mag_size > 1 and _mag_ammo <= maxi(1, int(ceil(float(_mag_size) * 0.25)))) or (_mag_ammo == 0)
		var mag_col: Color = COL_CRIMSON if low_ammo else COL_TEXT
		var fs_mag: int = maxi(16, int(round(21.0 * s)))
		var fs_res: int = maxi(10, int(round(12.5 * s)))
		var mag_str: String = str(_mag_ammo)
		var res_str: String = " / %d" % _reserve_ammo
		var mag_w: float = font.get_string_size(mag_str, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_mag).x
		var res_w: float = font.get_string_size(res_str, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_res).x
		var start_ammo_x: float = mid_x - (mag_w + res_w) * 0.5
		_queue_text(Vector2(start_ammo_x, rect.position.y + 26.0 * s), mag_str, fs_mag, mag_col)
		_queue_text(Vector2(start_ammo_x + mag_w + 1.0 * s, rect.position.y + 24.5 * s), res_str, fs_res, COL_TEXT_DIM)

	# Right: AUTO / SEMI Fire-Mode badge
	var fm_txt: String = "AUTO" if _fire_mode == GameConstants.FireMode.AUTO else "SEMI"
	var fs_fm: int = maxi(8, int(round(9.5 * s)))
	var fm_tw: float = font.get_string_size(fm_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fs_fm).x
	var fm_w: float = maxf(fm_tw + 12.0 * s, 40.0 * s)
	var fm_h: float = 17.0 * s
	var fm_rect: Rect2 = Rect2(rect.end.x - fm_w - 14.0 * s, rect.position.y + (pill_h - fm_h) * 0.5 - 2.0 * s, fm_w, fm_h)
	var fm_col: Color = COL_AMBER if _fire_mode == GameConstants.FireMode.AUTO else COL_TEXT_DIM
	VectorIconDrawer.batch_rect_filled(fm_rect, Color(fm_col.r, fm_col.g, fm_col.b, 0.16))
	VectorIconDrawer.batch_rect_outline(fm_rect, Color(fm_col.r, fm_col.g, fm_col.b, 0.65), 1.5)
	_queue_text(Vector2(fm_rect.get_center().x - fm_tw * 0.5, fm_rect.position.y + 12.2 * s), fm_txt, fs_fm, fm_col)

	# Subtle green "AN THAN" foliage stealth pill right above readout when in_foliage == true
	if _in_foliage:
		var st_label: String = "ẨN THÂN"
		var fs_s: int = maxi(9, int(round(10.0 * s)))
		var st_tw: float = font.get_string_size(st_label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_s).x
		var sp_w: float = st_tw + 32.0 * s
		var sp_h: float = 20.0 * s
		var sp_rect: Rect2 = Rect2(cx - sp_w * 0.5, rect.position.y - sp_h - 6.0 * s, sp_w, sp_h)
		var pulse_g: float = 0.78 + 0.22 * sin(_anim_time * 3.8)
		var g_col: Color = Color(COL_EMERALD.r, COL_EMERALD.g, COL_EMERALD.b, pulse_g)
		VectorIconDrawer.batch_pill(sp_rect, Color(0.04, 0.14, 0.08, 0.72), g_col, 1.5, 6)
		VectorIconDrawer.draw_icon(self, "stealth", Vector2(sp_rect.position.x + 13.0 * s, sp_rect.get_center().y), 12.5 * s, g_col, 1.5)
		_queue_text(Vector2(sp_rect.position.x + 23.0 * s, sp_rect.position.y + 14.0 * s), st_label, fs_s, g_col)

	# Subtle fading "KIEM TRA VU KHI" caption near bottom-center during weapon inspection
	if _inspect_label_timer > 0.0:
		var i_fade_in: float = clampf((_inspect_label_duration - _inspect_label_timer) / 0.22, 0.0, 1.0)
		var i_fade_out: float = clampf(_inspect_label_timer / 0.45, 0.0, 1.0)
		var i_alpha: float = minf(i_fade_in, i_fade_out)
		if i_alpha > 0.02:
			var cap_txt: String = "KIỂM TRA VŨ KHÍ"
			var fs_i: int = maxi(9, int(round(10.0 * s)))
			var cap_tw: float = font.get_string_size(cap_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fs_i).x
			var cap_w: float = cap_tw + 20.0 * s
			var cap_h: float = 19.0 * s
			var cap_offset: float = 30.0 * s if _in_foliage else 6.0 * s
			var cap_rect: Rect2 = Rect2(cx - cap_w * 0.5, rect.position.y - cap_h - cap_offset, cap_w, cap_h)
			VectorIconDrawer.batch_pill(
				cap_rect,
				Color(0.04, 0.06, 0.05, 0.64 * i_alpha),
				Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.58 * i_alpha),
				1.5,
				6
			)
			_queue_text(
				Vector2(cx - cap_tw * 0.5, cap_rect.position.y + 13.5 * s),
				cap_txt,
				fs_i,
				Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.92 * i_alpha)
			)


func _get_active_stance_label() -> String:
	if _bandage_active or _stance == GameConstants.Stance.BANDAGING:
		return "BĂNG BÓ"
	if _stance == GameConstants.Stance.DRAGGING_ALLY:
		return "KÉO CỨU"
	if _stance == GameConstants.Stance.VAULTING:
		return "VƯỢT RÀO"
	if _is_mounted:
		return "TỰA SÚNG"
	if _stance == GameConstants.Stance.PRONE:
		return "NẰM"
	if _stance == GameConstants.Stance.CROUCHING:
		return "NGỒI"
	return "ĐỨNG"


# ==============================================================================
# 6. CONTEXTUAL PROGRESS BARS (SELF-BANDAGE, DRAG-REVIVE & RADIO TOAST)
# ==============================================================================

func _draw_bandage_progress_ring(vp: Vector2, s: float, font: Font) -> void:
	var c: Vector2 = Vector2(vp.x * 0.5, vp.y * 0.60)
	var ring_r: float = 24.0 * s
	var prog: float = clampf(_bandage_progress, 0.0, 1.0)

	VectorIconDrawer.batch_circle(c, ring_r + 3.0 * s, Color(0.04, 0.07, 0.06, 0.76), 24)
	VectorIconDrawer.batch_arc(c, ring_r, 0.0, TAU, 24, COL_TRACK, maxf(3.2 * s, 2.0))
	if prog > 0.005:
		VectorIconDrawer.batch_arc(c, ring_r, -PI * 0.5, -PI * 0.5 + TAU * prog, 24, COL_EMERALD, maxf(3.6 * s, 2.2))
	VectorIconDrawer.draw_icon(self, "bandage", c, ring_r * 0.96, COL_EMERALD, maxf(1.8 * s, 1.5))

	var msg: String = "ĐANG BĂNG BÓ... %d%%" % int(round(prog * 100.0))
	var fs: int = maxi(10, int(round(11.5 * s)))
	var tw: float = font.get_string_size(msg, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
	var bar_w: float = maxf(tw + 20.0 * s, 156.0 * s)
	var pill_rect: Rect2 = Rect2(c.x - bar_w * 0.5, c.y + ring_r + 8.0 * s, bar_w, 22.0 * s)
	VectorIconDrawer.batch_rect_filled(pill_rect, COL_BG_DARK)
	VectorIconDrawer.batch_rect_outline(pill_rect, COL_EMERALD, 1.5)
	_queue_text(Vector2(c.x - tw * 0.5, pill_rect.position.y + 15.0 * s), msg, fs, COL_TEXT)


func _draw_drag_revive_bar(vp: Vector2, s: float, font: Font) -> void:
	var target_tag: String = _revive_callsign if not _revive_callsign.is_empty() else "ĐỒNG ĐỘI"
	var msg: String = ("ĐANG KÉO & BĂNG BÓ [%s]" if _revive_is_dragging else "GIỮ NÚT CỨU: KÉO & BĂNG BÓ [%s]") % target_tag
	var fs: int = maxi(10, int(round(12.0 * s)))
	var tw: float = font.get_string_size(msg, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
	var bw: float = maxf(tw + 56.0 * s, 280.0 * s)
	var bh: float = 38.0 * s
	var by: float = vp.y * (0.69 if _bandage_active else 0.58)
	var rect: Rect2 = Rect2(vp.x * 0.5 - bw * 0.5, by, bw, bh)

	var accent: Color = COL_AMBER if _revive_is_dragging else COL_EMERALD
	VectorIconDrawer.batch_rect_filled(rect, COL_BG_DARK)
	VectorIconDrawer.batch_rect_outline(rect, accent, 1.5)

	var icon_c: Vector2 = Vector2(rect.position.x + 20.0 * s, rect.get_center().y)
	var icon_r: float = 12.0 * s
	VectorIconDrawer.batch_arc(icon_c, icon_r, 0.0, TAU, 18, COL_TRACK, maxf(2.4 * s, 1.6))
	if _revive_progress > 0.005:
		VectorIconDrawer.batch_arc(icon_c, icon_r, -PI * 0.5, -PI * 0.5 + TAU * clampf(_revive_progress, 0.0, 1.0), 18, accent, maxf(2.6 * s, 1.8))
	VectorIconDrawer.draw_icon(self, "revive", icon_c, 13.0 * s, accent, 1.5)

	var tx: float = rect.position.x + 38.0 * s
	_queue_text(Vector2(tx, rect.position.y + 16.5 * s), msg, fs, COL_TEXT)
	var bar_w: float = bw - 48.0 * s
	var bar_rect: Rect2 = Rect2(tx, rect.position.y + 24.0 * s, bar_w, 5.5 * s)
	VectorIconDrawer.batch_rect_filled(bar_rect, COL_TRACK)
	if _revive_progress > 0.005:
		VectorIconDrawer.batch_rect_filled(Rect2(bar_rect.position, Vector2(bar_w * clampf(_revive_progress, 0.0, 1.0), bar_rect.size.y)), accent)


func _draw_radio_toast_bottom_left(vp: Vector2, s: float, font: Font) -> void:
	var fade_in: float = clampf((_radio_duration - _radio_timer) / 0.22, 0.0, 1.0)
	var fade_out: float = clampf(_radio_timer / 0.45, 0.0, 1.0)
	var alpha: float = minf(fade_in, fade_out)
	if alpha <= 0.02:
		return

	var bw: float = clampf(vp.x * 0.29, 250.0 * s, 360.0 * s)
	var fs: int = maxi(10, int(round(11.0 * s)))
	var disp_radio_cs: String = _format_speaker_callsign(_radio_callsign)
	var prefix: String = "[%s] " % disp_radio_cs if not disp_radio_cs.is_empty() else "[RADIO] "
	var full_line: String = prefix + _radio_text
	var lines: PackedStringArray = _wrap_two_lines(font, full_line, fs, bw - 34.0 * s)
	var bh: float = (38.0 if lines.size() > 1 else 26.0) * s

	# Subtle bottom-left toast neatly positioned clear ABOVE elevated 1.85r "XUNG KICH" sprint zone & label
	var rx: float = _safe_left + 8.0 * s
	var target_bottom_y: float = vp.y - _safe_bottom - 300.0 * s
	var cs: Node = _state()
	if cs != null and cs.has_method("get_hud_control_config"):
		var joy_cfg: Dictionary = cs.call("get_hud_control_config", "joystick") as Dictionary
		if bool(joy_cfg.get("visible", true)):
			var joy_x_norm: float = clampf(float(joy_cfg.get("x", 0.12)), 0.0, 1.0)
			var joy_y_norm: float = clampf(float(joy_cfg.get("y", 0.78)), 0.0, 1.0)
			if joy_x_norm < 0.45 and joy_y_norm > 0.45:
				var joy_sc: float = clampf(float(joy_cfg.get("scale", 1.0)), 0.6, 1.6)
				var touch_s: float = clampf(minf(vp.x / 1280.0, vp.y / 720.0), 0.72, 1.35)
				var joy_r: float = 70.0 * touch_s * joy_sc
				var safe_h: float = maxf(vp.y - _safe_top - _safe_bottom, 120.0)
				var joy_cy: float = clampf(_safe_top + joy_y_norm * safe_h, maxf(6.0, joy_r + 4.0), maxf(6.0, vp.y - joy_r - 4.0))
				var sprint_cy: float = maxf(joy_cy - joy_r * GameConstants.SPRINT_ZONE_OFFSET_RATIO, 52.0 * touch_s)
				var sprint_r: float = maxf(joy_r * 0.34, 22.0 * touch_s)
				var sprint_label_top_y: float = sprint_cy - sprint_r - 26.0 * touch_s
				target_bottom_y = minf(target_bottom_y, sprint_label_top_y - 10.0 * s)

	var min_ry: float = _safe_top + 46.0 * s
	var max_ry: float = maxf(min_ry, vp.y * 0.56 - bh)
	var ry: float = clampf(target_bottom_y - bh, min_ry, max_ry)
	var rect: Rect2 = Rect2(rx, ry, bw, bh)

	var accent: Color = COL_GOLD if _radio_priority >= 3 else COL_AMBER
	VectorIconDrawer.batch_rect_filled(rect, Color(0.04, 0.06, 0.05, 0.72 * alpha))
	VectorIconDrawer.batch_rect_filled(Rect2(rect.position.x, rect.position.y, 3.0 * s, bh), Color(accent.r, accent.g, accent.b, alpha))

	# Compact 4-bar animated waveform
	var eq_x: float = rect.position.x + 8.0 * s
	var eq_cy: float = rect.get_center().y
	for bi in range(4):
		var wave: float = 0.25 + 0.75 * absf(sin(_anim_time * (7.2 + float(bi) * 1.8) + float(bi) * 0.9))
		var bar_h: float = (4.0 + 10.0 * wave) * s
		VectorIconDrawer.batch_rect_filled(Rect2(eq_x + float(bi) * 3.6 * s, eq_cy - bar_h * 0.5, 2.0 * s, bar_h), Color(accent.r, accent.g, accent.b, 0.88 * alpha))

	var tx: float = rect.position.x + 26.0 * s
	for li in range(lines.size()):
		var ly: float = rect.position.y + (16.5 if lines.size() == 1 else (14.5 + float(li) * 15.0)) * s
		_queue_text(Vector2(tx, ly), lines[li], fs, Color(COL_TEXT.r, COL_TEXT.g, COL_TEXT.b, alpha))


# ==============================================================================
# 7. DYNAMIC CROSSHAIR, HITMARKERS, DAMAGE ARCS & SUBTLE KILL FEED
# ==============================================================================

func _draw_dynamic_crosshair(vp: Vector2, s: float) -> void:
	if not GameConstants.SHOW_VIRTUAL_CROSSHAIR:
		return
	var alpha: float = clampf(1.0 - _ads_blend * 1.18, 0.0, 1.0)
	if alpha <= 0.02 or _is_downed:
		return

	var c: Vector2 = vp * 0.5
	var move_spread: float = 0.0
	if is_instance_valid(_player_ref) and _player_ref is CharacterBody3D:
		var vel: Vector3 = (_player_ref as CharacterBody3D).velocity
		var hspeed: float = Vector2(vel.x, vel.z).length()
		move_spread = clampf(hspeed * 1.85, 0.0, 16.0)

	var stance_mult: float = 1.0
	if _stance == GameConstants.Stance.PRONE:
		stance_mult = 0.50
	elif _is_mounted:
		stance_mult = 0.55
	elif _stance == GameConstants.Stance.CROUCHING:
		stance_mult = 0.72

	var gap: float = (8.5 + (move_spread + _crosshair_bloom) * stance_mult) * s
	var tick_len: float = 7.5 * s
	var lw: float = 1.8 * s
	var slw: float = lw + 1.4 * s
	var shadow_col: Color = Color(0.02, 0.03, 0.03, 0.50 * alpha)
	var tick_col: Color = Color(COL_TEXT.r, COL_TEXT.g, COL_TEXT.b, 0.90 * alpha)

	VectorIconDrawer.batch_rect_filled(Rect2(c.x - slw * 0.5, c.y - gap - tick_len, slw, tick_len), shadow_col)
	VectorIconDrawer.batch_rect_filled(Rect2(c.x - slw * 0.5, c.y + gap, slw, tick_len), shadow_col)
	VectorIconDrawer.batch_rect_filled(Rect2(c.x - gap - tick_len, c.y - slw * 0.5, tick_len, slw), shadow_col)
	VectorIconDrawer.batch_rect_filled(Rect2(c.x + gap, c.y - slw * 0.5, tick_len, slw), shadow_col)

	VectorIconDrawer.batch_rect_filled(Rect2(c.x - lw * 0.5, c.y - gap - tick_len, lw, tick_len), tick_col)
	VectorIconDrawer.batch_rect_filled(Rect2(c.x - lw * 0.5, c.y + gap, lw, tick_len), tick_col)
	VectorIconDrawer.batch_rect_filled(Rect2(c.x - gap - tick_len, c.y - lw * 0.5, tick_len, lw), tick_col)
	VectorIconDrawer.batch_rect_filled(Rect2(c.x + gap, c.y - lw * 0.5, tick_len, lw), tick_col)

	var dot: float = 2.8 * s
	VectorIconDrawer.batch_rect_filled(Rect2(c.x - dot * 0.5, c.y - dot * 0.5, dot, dot), tick_col)


func _draw_hitmarker(vp: Vector2, s: float) -> void:
	if _hitmarker_timer <= 0.0:
		return
	var c: Vector2 = vp * 0.5
	var max_dur: float = maxf(_hitmarker_max_duration, 0.01)
	var linear_ratio: float = clampf(_hitmarker_timer / max_dur, 0.0, 1.0)
	var fade: float = linear_ratio * linear_ratio
	var is_lethal: bool = _hitmarker_kill or _hitmarker_headshot
	var kick: float = (1.0 - linear_ratio) * (2.6 if is_lethal else 1.8) * s
	var inner_r: float = (5.5 + kick * 0.30) * s
	var tick_len: float = (7.5 if is_lethal else 5.5) * s
	var outer_r: float = inner_r + tick_len + kick * 0.45

	var base_col: Color = Color(0.92, 0.88, 0.82, 0.72)
	if _hitmarker_headshot:
		base_col = Color(0.90, 0.22, 0.09, 0.92)
	elif _hitmarker_kill:
		base_col = Color(0.76, 0.10, 0.08, 0.88)
	elif _hitmarker_armor:
		base_col = Color(0.72, 0.76, 0.80, 0.75)

	var lw: float = maxf((HITMARKER_KILL_LINE_WIDTH if is_lethal else HITMARKER_LINE_WIDTH) * s, HITMARKER_LINE_WIDTH)
	var draw_col: Color = Color(base_col.r, base_col.g, base_col.b, base_col.a * fade)
	var diags: Array[Vector2] = [
		Vector2(-1.0, -1.0).normalized(),
		Vector2(1.0, -1.0).normalized(),
		Vector2(1.0, 1.0).normalized(),
		Vector2(-1.0, 1.0).normalized(),
	]
	for d in diags:
		VectorIconDrawer.batch_line(c + d * inner_r, c + d * outer_r, draw_col, lw)


func _draw_damage_arcs(vp: Vector2, s: float, player_pos: Vector3, yaw_rad: float) -> void:
	if _damage_arcs.is_empty():
		return
	var c: Vector2 = vp * 0.5
	var arc_r: float = 84.0 * s
	var half_span: float = deg_to_rad(24.0)

	for entry in _damage_arcs:
		var origin: Vector3 = entry.get("origin", Vector3.ZERO) as Vector3
		var rem: float = float(entry.get("timer", 0.0))
		var max_t: float = maxf(float(entry.get("max_time", DAMAGE_ARC_DURATION)), 0.01)
		var alpha: float = clampf(rem / max_t, 0.0, 1.0)

		var screen_angle: float = -PI * 0.5
		if origin.distance_squared_to(player_pos) > 0.04:
			var rel: Vector2 = _world_rel_flat(origin, player_pos, yaw_rad)
			if rel.length_squared() > 0.0001:
				screen_angle = atan2(rel.y, rel.x)

		var col: Color = Color(COL_CRIMSON.r, COL_CRIMSON.g, COL_CRIMSON.b, 0.88 * alpha)
		VectorIconDrawer.batch_arc(c, arc_r, screen_angle - half_span, screen_angle + half_span, 16, col, maxf(4.8 * s, 2.4))
		var dir: Vector2 = Vector2(cos(screen_angle), sin(screen_angle))
		var perp: Vector2 = Vector2(-dir.y, dir.x)
		var tip: Vector2 = c + dir * (arc_r + 8.5 * s)
		var base_p: Vector2 = c + dir * (arc_r + 1.5 * s)
		VectorIconDrawer.batch_polygon(PackedVector2Array([tip, base_p + perp * (5.2 * s), base_p - perp * (5.2 * s)]), col)


func _draw_kill_feed(vp: Vector2, s: float, font: Font) -> void:
	if _kill_feed.is_empty():
		return
	var right_x: float = vp.x - _safe_right
	var start_y: float = _pause_rect.end.y + 8.0 * s
	var row_h: float = 19.0 * s
	var row_gap: float = 3.5 * s
	var fs: int = maxi(9, int(round(10.0 * s)))

	for i in range(_kill_feed.size()):
		var kf: Dictionary = _kill_feed[i]
		var txt: String = str(kf.get("text", ""))
		var is_hs: bool = bool(kf.get("headshot", false))
		var rem: float = float(kf.get("timer", 1.0))
		var alpha: float = clampf(rem / 0.7, 0.0, 1.0)

		var disp: String = txt + (" [HS]" if is_hs else "")
		var tw: float = font.get_string_size(disp, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var box_w: float = minf(tw + 16.0 * s, 260.0 * s)
		var ry: float = start_y + float(i) * (row_h + row_gap)
		var rect: Rect2 = Rect2(right_x - box_w, ry, box_w, row_h)

		VectorIconDrawer.batch_rect_filled(rect, Color(0.04, 0.06, 0.05, 0.56 * alpha))
		var bar_col: Color = COL_GOLD if is_hs else COL_AMBER
		VectorIconDrawer.batch_rect_filled(Rect2(rect.end.x - 2.5 * s, ry, 2.5 * s, row_h), Color(bar_col.r, bar_col.g, bar_col.b, alpha))
		var truncated: String = _truncate_string(font, disp, fs, box_w - 12.0 * s)
		_queue_text(Vector2(rect.position.x + 6.0 * s, ry + 13.5 * s), truncated, fs, Color(COL_TEXT.r, COL_TEXT.g, COL_TEXT.b, 0.90 * alpha))


# ==============================================================================
# 8. MORTAR 82MM BINOCULAR DESIGNATOR OVERLAY
# ==============================================================================

func _draw_mortar_binocular_backdrop(vp: Vector2, s: float) -> void:
	var c: Vector2 = Vector2(round(vp.x * 0.5), round(vp.y * 0.5))
	var lens_r: float = minf(vp.y * 0.42, vp.x * 0.28)
	var offset_x: float = lens_r * 0.62
	var left_eye: Vector2 = Vector2(c.x - offset_x, c.y)
	var right_eye: Vector2 = Vector2(c.x + offset_x, c.y)
	var half_h_inter: float = sqrt(maxf(lens_r * lens_r - offset_x * offset_x, 0.0))

	var ang_bot_l: float = atan2(half_h_inter, offset_x)
	var ang_top_l_wrapped: float = atan2(-half_h_inter, offset_x) + TAU
	var ang_top_r: float = atan2(-half_h_inter, -offset_x)
	var ang_bot_r: float = atan2(half_h_inter, -offset_x)

	var matte_col: Color = Color(0.015, 0.024, 0.020, 0.88)
	var arc_steps: int = 28
	var left_matte: PackedVector2Array = PackedVector2Array()
	for i in range(arc_steps + 1):
		var a: float = lerpf(ang_bot_l, ang_top_l_wrapped, float(i) / float(arc_steps))
		left_matte.append(left_eye + Vector2(cos(a), sin(a)) * lens_r)
	left_matte.append(Vector2(c.x, 0.0))
	left_matte.append(Vector2(0.0, 0.0))
	left_matte.append(Vector2(0.0, vp.y))
	left_matte.append(Vector2(c.x, vp.y))
	draw_polygon(left_matte, PackedColorArray([matte_col]))

	var right_matte: PackedVector2Array = PackedVector2Array()
	for i in range(arc_steps + 1):
		var a: float = lerpf(ang_top_r, ang_bot_r, float(i) / float(arc_steps))
		right_matte.append(right_eye + Vector2(cos(a), sin(a)) * lens_r)
	right_matte.append(Vector2(c.x, vp.y))
	right_matte.append(Vector2(vp.x, vp.y))
	right_matte.append(Vector2(vp.x, 0.0))
	right_matte.append(Vector2(c.x, 0.0))
	draw_polygon(right_matte, PackedColorArray([matte_col]))

	var outer_contour: PackedVector2Array = _build_binocular_contour(left_eye, right_eye, lens_r, offset_x, arc_steps)
	if outer_contour.size() >= 3:
		draw_polygon(outer_contour, PackedColorArray([Color(0.09, 0.13, 0.08, 0.12)]))
		var closed_outer: PackedVector2Array = outer_contour.duplicate()
		closed_outer.append(outer_contour[0])
		draw_polyline(closed_outer, Color(0.025, 0.04, 0.032, 0.96), 12.0 * s, false)


func _draw_mortar_reticle(vp: Vector2, s: float, font: Font, player_pos: Vector3) -> void:
	var c: Vector2 = Vector2(round(vp.x * 0.5), round(vp.y * 0.5))
	var grid_col: Color = Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.78)
	var span: float = 136.0 * s
	var glw: float = maxf(1.5 * s, 1.5)
	var tlw: float = maxf(1.3 * s, 1.3)
	VectorIconDrawer.batch_rect_filled(Rect2(c.x - span, c.y - glw * 0.5, span - 28.0 * s, glw), grid_col)
	VectorIconDrawer.batch_rect_filled(Rect2(c.x + 28.0 * s, c.y - glw * 0.5, span - 28.0 * s, glw), grid_col)
	VectorIconDrawer.batch_rect_filled(Rect2(c.x - glw * 0.5, c.y - span * 0.66, glw, span * 0.66 - 28.0 * s), grid_col)
	VectorIconDrawer.batch_rect_filled(Rect2(c.x - glw * 0.5, c.y + 28.0 * s, glw, 28.0 * s), grid_col)

	for step_m in range(1, 5):
		var dx: float = float(step_m) * 28.0 * s
		var th: float = (7.5 if step_m % 2 == 0 else 4.5) * s
		VectorIconDrawer.batch_rect_filled(Rect2(c.x - dx - tlw * 0.5, c.y - th, tlw, th * 2.0), grid_col)
		VectorIconDrawer.batch_rect_filled(Rect2(c.x + dx - tlw * 0.5, c.y - th, tlw, th * 2.0), grid_col)

	var lock_col: Color = COL_EMERALD if (_mortar_target_valid and _mortar_lock_progress >= 0.85) else (COL_AMBER if _mortar_target_valid else COL_CRIMSON)
	var gauge_r: float = 34.0 * s
	VectorIconDrawer.batch_circle(c, 2.5 * s, lock_col, 10)
	VectorIconDrawer.batch_arc(c, gauge_r, 0.0, TAU, 28, Color(0.55, 0.62, 0.56, 0.35), maxf(2.2 * s, 1.6))
	if _mortar_lock_progress > 0.01:
		VectorIconDrawer.batch_arc(c, gauge_r, -PI * 0.5, -PI * 0.5 + TAU * clampf(_mortar_lock_progress, 0.0, 1.0), 28, lock_col, maxf(3.4 * s, 2.0))

	var dist_m: float = player_pos.distance_to(_mortar_target_pos)
	var status_txt: String = "NHẮM VÀO MẶT ĐẤT ĐỂ KHÓA TỌA ĐỘ"
	var status_col: Color = COL_AMBER
	if _mortar_target_valid:
		if _mortar_lock_progress >= 0.85:
			status_txt = "ĐÃ KHÓA - KHAI HỎA!  [%dM]" % int(round(dist_m))
			status_col = COL_EMERALD
		else:
			status_txt = "ĐANG KHÓA CỐI 82MM... %d%%  [%dM]" % [int(round(_mortar_lock_progress * 100.0)), int(round(dist_m))]
			status_col = COL_GOLD
	elif _mortar_target_pos != Vector3.ZERO and dist_m < 14.5:
		status_txt = "QUÁ GẦN - CẦN >= 14M  [%dM]" % int(round(dist_m))
		status_col = COL_CRIMSON

	var fs: int = maxi(10, int(round(12.5 * s)))
	var tw: float = font.get_string_size(status_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
	var pill_w: float = tw + 24.0 * s
	var pill_h: float = 26.0 * s
	var prect: Rect2 = Rect2(c.x - pill_w * 0.5, c.y + gauge_r + 24.0 * s, pill_w, pill_h)
	VectorIconDrawer.batch_rect_filled(prect, COL_BG_DARK)
	VectorIconDrawer.batch_rect_outline(prect, status_col, 1.5)
	_queue_text(Vector2(prect.position.x + 12.0 * s, prect.position.y + 17.5 * s), status_txt, fs, status_col)


# ==============================================================================
# 9. STAGE B CINEMATIC LETTERBOX, 5-SPEAKER SUBTITLES, SECTOR, ROE & ESCORT HUD
# ==============================================================================

func _compute_letterbox_bar_height(vp: Vector2, s: float) -> float:
	var aspect_h: float = vp.x / maxf(GameConstants.CINEMATIC_LETTERBOX_ASPECT, 1.5)
	var ideal_bar: float = maxf((vp.y - aspect_h) * 0.5, 36.0 * s)
	return clampf(ideal_bar, 34.0 * s, vp.y * 0.17) * clampf(_letterbox_blend, 0.0, 1.0)


func _draw_cinematic_letterbox_overlay(vp: Vector2, s: float, font: Font) -> void:
	var bar_h: float = _compute_letterbox_bar_height(vp, s)
	if bar_h <= 0.5:
		return
	var bar_col: Color = Color(0.015, 0.02, 0.018, 0.96)
	VectorIconDrawer.batch_rect_filled(Rect2(0.0, 0.0, vp.x, bar_h), bar_col)
	VectorIconDrawer.batch_rect_filled(Rect2(0.0, vp.y - bar_h, vp.x, bar_h), bar_col)
	VectorIconDrawer.batch_rect_filled(Rect2(0.0, bar_h - 1.2, vp.x, 1.2), Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.32 * _letterbox_blend))
	VectorIconDrawer.batch_rect_filled(Rect2(0.0, vp.y - bar_h, vp.x, 1.2), Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.28 * _letterbox_blend))

	if not _letterbox_active:
		return

	# Bottom-right Hold-to-Skip progress pill inside safe area
	var lbl: String = "NHẤN GIỮ ĐỂ BỎ QUA"
	var fs: int = maxi(9, int(round(11.0 * s)))
	var tw: float = font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
	var btn_w: float = maxf(tw + 26.0 * s, 168.0 * s)
	var btn_h: float = 28.0 * s
	var btn_y: float = minf(vp.y - _safe_bottom - btn_h, vp.y - maxf(bar_h * 0.5 + btn_h * 0.5, _safe_bottom + btn_h))
	btn_y = clampf(btn_y, vp.y - bar_h - btn_h - 8.0 * s, vp.y - _safe_bottom - btn_h)
	_skip_btn_rect = Rect2(vp.x - _safe_right - btn_w, btn_y, btn_w, btn_h)

	VectorIconDrawer.batch_rect_filled(_skip_btn_rect, Color(0.05, 0.06, 0.05, 0.84))
	if _skip_hold_progress > 0.005:
		VectorIconDrawer.batch_rect_filled(
			Rect2(_skip_btn_rect.position, Vector2(_skip_btn_rect.size.x * _skip_hold_progress, _skip_btn_rect.size.y)),
			Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.64)
		)
	var border_col: Color = COL_GOLD if (_skip_hold_progress > 0.01 or is_skip_button_held()) else Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.70)
	VectorIconDrawer.batch_rect_outline(_skip_btn_rect, border_col, 1.5)
	_queue_text(
		Vector2(_skip_btn_rect.get_center().x - tw * 0.5, _skip_btn_rect.position.y + btn_h * 0.68),
		lbl,
		fs,
		COL_GOLD if _skip_hold_progress > 0.01 else COL_TEXT
	)


func _draw_cinematic_subtitle_bar(vp: Vector2, s: float, font: Font) -> void:
	var elapsed_sub: float = maxf(_sub_duration - _sub_timer, 0.0)
	var fade_in: float = clampf((elapsed_sub + 0.03) / 0.15, 0.0, 1.0)
	var fade_out: float = clampf(_sub_timer / 0.15, 0.0, 1.0)
	var alpha: float = minf(fade_in, fade_out)
	if alpha <= 0.02:
		return

	var fs: int = maxi(11, int(round(13.0 * s)))
	var disp_cs: String = _format_speaker_callsign(_sub_callsign)
	var prefix: String = "[%s] " % disp_cs if not disp_cs.is_empty() else ""
	var full_str: String = prefix + _sub_text

	# Strictly stay in center safe corridor clear of left elevated 1.85r "XUNG KICH" sprint zone & right buttons
	var cx: float = vp.x * 0.5
	var max_w: float = minf(vp.x - _safe_left - _safe_right - 220.0 * s, 640.0 * s) if _letterbox_active else minf(vp.x * 0.44, 540.0 * s)
	max_w = maxf(max_w, 260.0 * s)

	var bottom_y: float = vp.y - _safe_bottom - 122.0 * s
	var gren_rect: Rect2 = Rect2()
	var has_gren_rect: bool = false
	if _letterbox_active:
		var lb_h: float = _compute_letterbox_bar_height(vp, s)
		bottom_y = minf(vp.y - lb_h - 10.0 * s, vp.y - _safe_bottom - 44.0 * s)
	else:
		# Compute exact ammo/weapon-strip ceiling matching _draw_bottom_tactical_readout()
		var strip_top_y: float = vp.y - _safe_bottom - 62.0 * s
		var safe_w: float = maxf(vp.x - _safe_left - _safe_right, 240.0)
		var safe_h: float = maxf(vp.y - _safe_top - _safe_bottom, 120.0)
		var cs: Node = _state()
		if cs != null and cs.has_method("get_hud_control_config"):
			var ws_cfg: Dictionary = cs.call("get_hud_control_config", "weapon_strip") as Dictionary
			var ws_y_norm: float = float(ws_cfg.get("y", 0.92))
			var ws_scale: float = clampf(float(ws_cfg.get("scale", 1.0)), 0.6, 1.6)
			if ws_y_norm > 0.72:
				var ws_cy: float = _safe_top + ws_y_norm * safe_h
				strip_top_y = minf(strip_top_y, ws_cy - 21.0 * s * ws_scale - 8.0 * s)

			# Query "grenade" ("3 F1 | DOI") pill bounds so subtitle lifts cleanly above it on 19.5:9 & 16:9
			var gren_cfg: Dictionary = cs.call("get_hud_control_config", "grenade") as Dictionary
			if bool(gren_cfg.get("visible", true)):
				var touch_s: float = clampf(minf(vp.x / 1280.0, vp.y / 720.0), 0.72, 1.35)
				var g_sc: float = clampf(float(gren_cfg.get("scale", 1.0)), 0.6, 1.6)
				var g_sz: Vector2 = Vector2(94.0 * touch_s * g_sc, 40.0 * touch_s * g_sc)
				var g_cx: float = clampf(_safe_left + clampf(float(gren_cfg.get("x", 0.70)), 0.0, 1.0) * safe_w, g_sz.x * 0.5 + 4.0, vp.x - g_sz.x * 0.5 - 4.0)
				var g_cy: float = clampf(_safe_top + clampf(float(gren_cfg.get("y", 0.75)), 0.0, 1.0) * safe_h, g_sz.y * 0.5 + 4.0, vp.y - g_sz.y * 0.5 - 4.0)
				gren_rect = Rect2(Vector2(g_cx, g_cy) - g_sz * 0.5, g_sz)
				has_gren_rect = true

		var readout_h: float = 42.0 * s
		var readout_top_y: float = clampf(strip_top_y - readout_h, vp.y * 0.55, vp.y - _safe_bottom - readout_h - 46.0 * s)
		if _in_foliage:
			readout_top_y -= 26.0 * s
		if _inspect_label_timer > 0.0:
			readout_top_y -= 24.0 * s
		# Hard ceiling strictly above ammo/stance readout (never drop below readout_top_y - 10*s)
		bottom_y = readout_top_y - 10.0 * s

	var lines: PackedStringArray = _wrap_two_lines(font, full_str, fs, max_w - 26.0 * s)
	var text_w: float = 0.0
	for ln in lines:
		text_w = maxf(text_w, font.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	var pill_w: float = clampf(text_w + 26.0 * s, 210.0 * s, max_w)
	var line_h: float = 17.5 * s
	var pill_h: float = float(lines.size()) * line_h + 12.0 * s

	# Lift cleanly >= 12px ABOVE the "3 F1 | DOI" grenade pill if horizontally overlapping (never push down onto ammo readout)
	if not _letterbox_active and has_gren_rect:
		var sub_left_x: float = cx - pill_w * 0.5
		var sub_right_x: float = cx + pill_w * 0.5
		if sub_right_x > gren_rect.position.x - 10.0 * s and sub_left_x < gren_rect.end.x + 10.0 * s:
			var lifted_y: float = gren_rect.position.y - 12.0 * s
			if lifted_y - pill_h >= _safe_top + 110.0 * s:
				bottom_y = minf(bottom_y, lifted_y)

	var rect: Rect2 = Rect2(cx - pill_w * 0.5, bottom_y - pill_h, pill_w, pill_h)
	var bg: Color = Color(COL_SUBTITLE_PILL_BG.r, COL_SUBTITLE_PILL_BG.g, COL_SUBTITLE_PILL_BG.b, COL_SUBTITLE_PILL_BG.a * alpha)
	var accent: Color = Color(_sub_color.r, _sub_color.g, _sub_color.b, alpha)

	VectorIconDrawer.batch_rect_filled(rect, bg)
	VectorIconDrawer.batch_rect_filled(Rect2(rect.position.x, rect.position.y, 3.0 * s, pill_h), accent)
	VectorIconDrawer.batch_rect_outline(rect, Color(_sub_color.r, _sub_color.g, _sub_color.b, 0.34 * alpha), 1.5)

	for li in range(lines.size()):
		var ly: float = rect.position.y + 17.0 * s + float(li) * line_h
		var ln_str: String = lines[li]
		if li == 0 and not prefix.is_empty() and ln_str.begins_with(prefix):
			var pw: float = font.get_string_size(prefix, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var rest: String = ln_str.substr(prefix.length())
			_queue_text(Vector2(rect.position.x + 12.0 * s, ly), prefix, fs, accent)
			_queue_text(Vector2(rect.position.x + 12.0 * s + pw, ly), rest, fs, Color(COL_TEXT.r, COL_TEXT.g, COL_TEXT.b, alpha))
		else:
			_queue_text(Vector2(rect.position.x + 12.0 * s, ly), ln_str, fs, Color(COL_TEXT.r, COL_TEXT.g, COL_TEXT.b, alpha))


func _draw_sector_transition_toast(vp: Vector2, s: float, font: Font) -> void:
	var fade_in: float = clampf((SECTOR_TOAST_DURATION - _sector_toast_timer) / 0.25, 0.0, 1.0)
	var fade_out: float = clampf(_sector_toast_timer / 0.65, 0.0, 1.0)
	var alpha: float = minf(fade_in, fade_out)
	if alpha <= 0.02:
		return

	var fs: int = maxi(10, int(round(11.5 * s)))
	var max_tw: float = minf(460.0 * s, vp.x * 0.58)
	var disp: String = _truncate_string(font, _sector_toast_text, fs, max_tw)
	var tw: float = font.get_string_size(disp, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
	var pill_w: float = tw + 34.0 * s
	var pill_h: float = 23.0 * s
	var cx: float = vp.x * 0.5
	var top_y: float = _safe_top + 60.0 * s
	if _range_hit_timer > 0.0:
		top_y += 28.0 * s
	if _checkpoint_toast_timer > 0.0:
		top_y += 26.0 * s
	var banner_bottom_y: float = _get_cinematic_banner_bottom_y(s)
	if banner_bottom_y > 0.0:
		top_y = maxf(top_y, banner_bottom_y + maxf(10.0 * s, 10.0))
	var rect: Rect2 = Rect2(cx - pill_w * 0.5, top_y, pill_w, pill_h)

	VectorIconDrawer.batch_rect_filled(rect, Color(0.04, 0.06, 0.05, 0.78 * alpha))
	VectorIconDrawer.batch_rect_filled(Rect2(rect.position.x, rect.position.y, 3.0 * s, pill_h), Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, alpha))
	VectorIconDrawer.batch_rect_filled(Rect2(rect.end.x - 3.0 * s, rect.position.y, 3.0 * s, pill_h), Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, alpha))
	VectorIconDrawer.batch_rect_outline(rect, Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.62 * alpha), 1.5)
	_queue_text(
		Vector2(cx - tw * 0.5, rect.position.y + 15.8 * s),
		disp,
		fs,
		Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.98 * alpha)
	)


func _draw_roe_sanctuary_banner(vp: Vector2, s: float, font: Font) -> void:
	var is_violation: bool = _roe_violation_timer > 0.0
	var msg: String = _roe_violation_text if (is_violation and not _roe_violation_text.is_empty()) else _roe_label_vi
	if msg.is_empty():
		msg = "VI PHẠM QUY TẮC GIAO CHIẾN — CẤM HỎA LỰC NỔ" if is_violation else "KHU VỰC DÂN THƯỜNG — CẤM HỎA LỰC NỔ (M79/B41/CỐI)"
	var fs: int = maxi(9, int(round(10.5 * s)))
	var max_tw: float = minf(480.0 * s, vp.x * 0.60)
	var disp: String = _truncate_string(font, msg.to_upper(), fs, max_tw)
	var tw: float = font.get_string_size(disp, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pill_w: float = tw + 38.0 * s
	var pill_h: float = 23.0 * s
	var cx: float = vp.x * 0.5
	var top_y: float = _safe_top + 60.0 * s
	if _checkpoint_toast_timer > 0.0:
		top_y += 26.0 * s
	var banner_bottom_y: float = _get_cinematic_banner_bottom_y(s)
	if banner_bottom_y > 0.0:
		top_y = maxf(top_y, banner_bottom_y + maxf(10.0 * s, 10.0))
	if _sector_toast_timer > 0.0:
		top_y += 27.0 * s
	var rect: Rect2 = Rect2(cx - pill_w * 0.5, top_y, pill_w, pill_h)

	var pulse: float = 0.78 + 0.22 * sin(_anim_time * (8.0 if is_violation else 3.2))
	var accent: Color = Color(COL_CRIMSON.r, COL_CRIMSON.g, COL_CRIMSON.b, pulse) if is_violation else Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.92)
	var bg: Color = Color(0.22, 0.04, 0.04, 0.84) if is_violation else Color(0.08, 0.07, 0.03, 0.76)
	VectorIconDrawer.batch_pill(rect, bg, accent, 1.5, 6)
	VectorIconDrawer.draw_icon(self, "warning", Vector2(rect.position.x + 15.0 * s, rect.get_center().y), 12.0 * s, accent, 1.5)
	_queue_text(Vector2(rect.position.x + 26.0 * s, rect.position.y + 15.5 * s), disp, fs, COL_TEXT if is_violation else COL_GOLD)


func _draw_escort_mobility_pill(s: float, font: Font) -> void:
	var tag: String = _escort_vehicle_id.to_upper() if not _escort_vehicle_id.is_empty() else "XE HỘ TỐNG"
	var msg: String = ""
	var accent: Color = COL_EMERALD
	if _escort_immobilized:
		var pct: int = int(round(clampf(_escort_repair_progress, 0.0, 1.0) * 100.0))
		msg = "%s: ĐỨT XÍCH — SỬA CHỮA %d%%" % [tag, pct]
		accent = COL_AMBER
	else:
		msg = "%s: ĐÃ KHÔI PHỤC CƠ ĐỘNG" % tag
		accent = COL_EMERALD

	var fs: int = maxi(9, int(round(10.0 * s)))
	var tw: float = font.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pill_w: float = maxf(tw + 26.0 * s, 160.0 * s)
	var pill_h: float = 26.0 * s if _escort_immobilized else 20.0 * s
	var top_y: float = _safe_top + (26.0 * s if is_fps_counter_visible() else 2.0 * s)
	var rect: Rect2 = Rect2(_safe_left, top_y, pill_w, pill_h)

	VectorIconDrawer.batch_rect_filled(rect, Color(0.05, 0.06, 0.05, 0.76))
	VectorIconDrawer.batch_rect_filled(Rect2(rect.position.x, rect.position.y, 3.0 * s, pill_h), accent)
	VectorIconDrawer.batch_rect_outline(rect, Color(accent.r, accent.g, accent.b, 0.62), 1.5)
	_queue_text(Vector2(rect.position.x + 10.0 * s, rect.position.y + 14.0 * s), msg, fs, COL_GOLD if _escort_immobilized else COL_EMERALD)

	if _escort_immobilized:
		var bw: float = pill_w - 20.0 * s
		var bar_r: Rect2 = Rect2(rect.position.x + 10.0 * s, rect.end.y - 6.0 * s, bw, 3.0 * s)
		VectorIconDrawer.batch_rect_filled(bar_r, COL_TRACK)
		if _escort_repair_progress > 0.005:
			VectorIconDrawer.batch_rect_filled(Rect2(bar_r.position, Vector2(bw * clampf(_escort_repair_progress, 0.0, 1.0), bar_r.size.y)), COL_GOLD)


func _build_binocular_contour(
	left_eye: Vector2,
	right_eye: Vector2,
	radius: float,
	offset_x: float,
	arc_steps: int
) -> PackedVector2Array:
	var half_h: float = sqrt(maxf(radius * radius - offset_x * offset_x, 0.0))
	var ang_bot_l: float = atan2(half_h, offset_x)
	var ang_top_l_wrapped: float = atan2(-half_h, offset_x) + TAU
	var ang_top_r: float = atan2(-half_h, -offset_x)
	var ang_bot_r: float = atan2(half_h, -offset_x)

	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(arc_steps + 1):
		var a: float = lerpf(ang_bot_l, ang_top_l_wrapped, float(i) / float(arc_steps))
		pts.append(left_eye + Vector2(cos(a), sin(a)) * radius)
	for i in range(1, arc_steps):
		var a: float = lerpf(ang_top_r, ang_bot_r, float(i) / float(arc_steps))
		pts.append(right_eye + Vector2(cos(a), sin(a)) * radius)
	return pts


# ==============================================================================
# GEOMETRY, CAMERA & TEXT HELPERS
# ==============================================================================

func _get_player_camera_pose() -> Dictionary:
	var pos: Vector3 = Vector3.ZERO
	var fwd: Vector3 = Vector3.FORWARD
	var cam: Camera3D = null

	if is_instance_valid(_player_ref) and _player_ref.is_inside_tree():
		pos = _player_ref.global_position
		if _player_ref.has_method("get_camera"):
			var c_var: Variant = _player_ref.call("get_camera")
			if c_var is Camera3D and is_instance_valid(c_var) and (c_var as Camera3D).is_inside_tree():
				cam = c_var as Camera3D
		if cam != null:
			fwd = -cam.global_transform.basis.z
		else:
			fwd = -_player_ref.global_transform.basis.z
	elif is_inside_tree():
		var vp_cam: Camera3D = get_viewport().get_camera_3d()
		if is_instance_valid(vp_cam) and vp_cam.is_inside_tree():
			cam = vp_cam
			pos = vp_cam.global_position
			fwd = -vp_cam.global_transform.basis.z

	var flat_fwd: Vector2 = Vector2(fwd.x, fwd.z)
	if flat_fwd.length_squared() < 0.0001:
		flat_fwd = Vector2(0.0, -1.0)
	else:
		flat_fwd = flat_fwd.normalized()

	var yaw_rad: float = atan2(flat_fwd.x, -flat_fwd.y)
	var heading_deg: float = fposmod(rad_to_deg(yaw_rad), 360.0)
	return {"pos": pos, "heading_deg": heading_deg, "yaw_rad": yaw_rad, "camera": cam}


func _world_rel_flat(target_pos: Vector3, player_pos: Vector3, yaw_rad: float) -> Vector2:
	var dx: float = target_pos.x - player_pos.x
	var dz: float = target_pos.z - player_pos.z
	var cos_y: float = cos(yaw_rad)
	var sin_y: float = sin(yaw_rad)
	var right_dist: float = dx * cos_y + dz * sin_y
	var fwd_dist: float = dx * sin_y - dz * cos_y
	return Vector2(right_dist, -fwd_dist)


func _bearing_deg_to(from_pos: Vector3, to_pos: Vector3) -> float:
	var dx: float = to_pos.x - from_pos.x
	var dz: float = to_pos.z - from_pos.z
	return fposmod(rad_to_deg(atan2(dx, -dz)), 360.0)


func _angle_diff_deg(target_deg: float, current_deg: float) -> float:
	return wrapf(target_deg - current_deg, -180.0, 180.0)


func _compass_label_for_deg(deg_val: int) -> String:
	match deg_val:
		0:
			return "B"
		45:
			return "045"
		90:
			return "Đ"
		135:
			return "135"
		180:
			return "N"
		225:
			return "225"
		270:
			return "T"
		315:
			return "315"
		_:
			return ""


func _truncate_string(font: Font, text: String, fsize: int, max_width: float) -> String:
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x <= max_width:
		return text
	var trimmed: String = text
	while trimmed.length() > 3:
		trimmed = trimmed.substr(0, trimmed.length() - 1)
		if font.get_string_size(trimmed + "...", HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x <= max_width:
			return trimmed + "..."
	return trimmed


func _wrap_two_lines(font: Font, text: String, fsize: int, max_width: float) -> PackedStringArray:
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x <= max_width:
		return PackedStringArray([text])
	var words: PackedStringArray = text.split(" ", false)
	var line1: String = ""
	var line2: String = ""
	var on_second: bool = false
	for w in words:
		if not on_second:
			var cand: String = w if line1.is_empty() else (line1 + " " + w)
			if font.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x <= max_width or line1.is_empty():
				line1 = cand
			else:
				on_second = true
				line2 = w
		else:
			line2 = line2 + " " + w
	if line2.is_empty():
		return PackedStringArray([line1])
	return PackedStringArray([line1, _truncate_string(font, line2, fsize, max_width)])


func _sync_from_bound_player() -> void:
	if not is_instance_valid(_player_ref):
		return
	var hp_v: Variant = _player_ref.get("current_hp")
	var mhp_v: Variant = _player_ref.get("max_hp")
	if hp_v != null:
		_hp = float(hp_v)
	if mhp_v != null:
		_max_hp = maxf(float(mhp_v), 1.0)
	var st_v: Variant = _player_ref.get("current_stamina")
	if st_v != null:
		_stamina = float(st_v)
	var ws: Node = _get_bound_weapon_system()
	if is_instance_valid(ws) and ws.has_method("get_ammo_state"):
		var ammo_v: Variant = ws.call("get_ammo_state")
		if ammo_v is Dictionary:
			var ad: Dictionary = ammo_v as Dictionary
			_weapon_id = str(ad.get("weapon_id", _weapon_id))
			_mag_ammo = int(ad.get("mag", _mag_ammo))
			_mag_size = maxi(int(ad.get("mag_size", _mag_size)), 1)
			_reserve_ammo = int(ad.get("reserve", _reserve_ammo))
			_fire_mode = _default_fire_mode_for(_weapon_id)


func _default_fire_mode_for(wid: String) -> int:
	var low: String = wid.to_lower()
	if low == GameConstants.WEAPON_AKM or low == GameConstants.WEAPON_RPD:
		return GameConstants.FireMode.AUTO
	return GameConstants.FireMode.SEMI


func _get_bound_weapon_system() -> Node:
	if not is_instance_valid(_player_ref):
		return null
	if _player_ref.has_method("get_weapon_system"):
		var ws_v: Variant = _player_ref.call("get_weapon_system")
		if ws_v is Node and is_instance_valid(ws_v):
			return ws_v as Node
	return null


# ==============================================================================
# AUTOLOAD & EVENTBUS WIRING (100% CLEAN DISCONNECT ON _exit_tree)
# ==============================================================================

func _eb() -> Node:
	if not is_instance_valid(_cached_eb) and is_inside_tree():
		_cached_eb = get_node_or_null("/root/EventBus")
	return _cached_eb


func _state() -> Node:
	if not is_instance_valid(_cached_state) and is_inside_tree():
		_cached_state = get_node_or_null("/root/CampaignState")
	return _cached_state


func _audio() -> Node:
	if not is_instance_valid(_cached_audio) and is_inside_tree():
		_cached_audio = get_node_or_null("/root/AudioManager")
	return _cached_audio


func _get_signal_pairs() -> Array:
	return [
		["player_health_changed", _on_player_health_changed],
		["player_stamina_changed", _on_player_stamina_changed],
		["player_stance_changed", _on_player_stance_changed],
		["player_suppression_changed", _on_player_suppression_changed],
		["player_downed", _on_player_downed],
		["player_revived", _on_player_revived],
		["player_lean_changed", _on_player_lean_changed],
		["player_bandage_changed", _on_player_bandage_changed],
		["player_stealth_changed", _on_player_stealth_changed],
		["weapon_changed", _on_weapon_changed],
		["weapon_ammo_changed", _on_weapon_ammo_changed],
		["weapon_fired", _on_weapon_fired],
		["weapon_reload_started", _on_weapon_reload_started],
		["weapon_reload_finished", _on_weapon_reload_finished],
		["weapon_ads_changed", _on_weapon_ads_changed],
		["weapon_fire_mode_changed", _on_weapon_fire_mode_changed],
		["weapon_inspect_started", _on_weapon_inspect_started],
		["weapon_grenade_selected", _on_weapon_grenade_selected],
		["hit_confirmed", _on_hit_confirmed],
		["range_target_hit", _on_range_target_hit],
		["kill_feed_entry", _on_kill_feed_entry],
		["tactical_ping_issued", _on_tactical_ping_issued],
		["tactical_ping_cleared", _on_tactical_ping_cleared],
		["drag_revive_prompt_changed", _on_drag_revive_prompt_changed],
		["mortar_designator_toggled", _on_mortar_designator_toggled],
		["mortar_lock_progress", _on_mortar_lock_progress],
		["objective_updated", _on_objective_updated],
		["radio_message", _on_radio_message],
		["checkpoint_reached", _on_checkpoint_reached],
		["cinematic_banner_shown", _on_cinematic_banner_shown],
		["hud_layout_changed", _on_hud_layout_changed],
		["cinematic_subtitle_shown", _on_cinematic_subtitle_shown],
		["cinematic_started", _on_cinematic_started],
		["cinematic_finished", _on_cinematic_finished],
		["sector_changed", _on_sector_changed],
		["roe_sanctuary_entered", _on_roe_sanctuary_entered],
		["roe_sanctuary_exited", _on_roe_sanctuary_exited],
		["roe_violation_triggered", _on_roe_violation_triggered],
		["vehicle_mobility_changed", _on_vehicle_mobility_changed],
	]


func _connect_event_bus() -> void:
	if _signals_connected:
		return
	var eb: Node = _eb()
	if eb == null:
		return
	for pair_item in _get_signal_pairs():
		var pair: Array = pair_item as Array
		var sig_name: String = str(pair[0])
		var cb: Callable = pair[1] as Callable
		if eb.has_signal(sig_name) and not eb.is_connected(sig_name, cb):
			eb.connect(sig_name, cb)
	_signals_connected = true


func _disconnect_event_bus() -> void:
	if not _signals_connected:
		return
	var eb: Node = _eb()
	if eb != null and is_instance_valid(eb):
		for pair_item in _get_signal_pairs():
			var pair: Array = pair_item as Array
			var sig_name: String = str(pair[0])
			var cb: Callable = pair[1] as Callable
			if eb.has_signal(sig_name) and eb.is_connected(sig_name, cb):
				eb.disconnect(sig_name, cb)
	_signals_connected = false


# ==============================================================================
# EVENTBUS SIGNAL HANDLERS
# ==============================================================================

func _on_player_health_changed(current_hp: float, max_hp: float, damage_origin: Vector3) -> void:
	var took_dmg: bool = current_hp < _hp - 0.1
	_hp = maxf(current_hp, 0.0)
	_max_hp = maxf(max_hp, 1.0)
	if took_dmg and damage_origin != Vector3.ZERO:
		if _damage_arcs.size() >= 4:
			_damage_arcs.remove_at(0)
		_damage_arcs.append({"origin": damage_origin, "timer": DAMAGE_ARC_DURATION, "max_time": DAMAGE_ARC_DURATION})


func _on_player_stamina_changed(current_stamina: float, max_stamina: float) -> void:
	_stamina = clampf(current_stamina, 0.0, maxf(max_stamina, 1.0))
	_max_stamina = maxf(max_stamina, 1.0)


func _on_player_stance_changed(new_stance: int, is_mounted: bool) -> void:
	_stance = new_stance
	_is_mounted = is_mounted


func _on_player_suppression_changed(suppression_level: float) -> void:
	_suppression = clampf(suppression_level, 0.0, 1.0)


func _on_player_downed(_can_be_revived: bool) -> void:
	_is_downed = true


func _on_player_revived(_by_callsign: String) -> void:
	_is_downed = false


func _on_player_lean_changed(lean_ratio: float) -> void:
	_lean_ratio = clampf(lean_ratio, -1.0, 1.0)


func _on_player_bandage_changed(active: bool, progress: float, can_bandage: bool) -> void:
	_bandage_active = active
	_bandage_progress = clampf(progress, 0.0, 1.0)
	_can_bandage = can_bandage


func _on_player_stealth_changed(in_foliage: bool, stealth_factor: float) -> void:
	_in_foliage = in_foliage
	_stealth_factor = clampf(stealth_factor, 0.0, 1.0)


func _on_weapon_changed(weapon_id: String, weapon_name: String, mag_ammo: int, mag_size: int, reserve_ammo: int) -> void:
	_weapon_id = weapon_id
	_weapon_name = weapon_name if not weapon_name.is_empty() else weapon_id.to_upper()
	_fire_mode = _default_fire_mode_for(weapon_id)
	_mag_ammo = mag_ammo
	_mag_size = maxi(mag_size, 1)
	_reserve_ammo = reserve_ammo
	_is_reloading = false
	_reload_elapsed = 0.0


func _on_weapon_ammo_changed(_weapon_id: String, mag_ammo: int, mag_size: int, reserve_ammo: int) -> void:
	_mag_ammo = mag_ammo
	_mag_size = maxi(mag_size, 1)
	_reserve_ammo = reserve_ammo


func _on_weapon_fired(fired_weapon_id: String, muzzle_pos: Vector3, _direction: Vector3, is_player: bool) -> void:
	if is_player:
		_crosshair_bloom = minf(_crosshair_bloom + 7.5, 22.0)
		return
	var wid_l: String = fired_weapon_id.to_lower()
	if wid_l.begins_with("vn_") or wid_l.begins_with("ally_") or wid_l.begins_with("squad_"):
		return
	if _gunfire_pings.size() >= 8:
		_gunfire_pings.remove_at(0)
	_gunfire_pings.append({"pos": muzzle_pos, "timer": GUNFIRE_PING_DURATION})


func _on_weapon_reload_started(_weapon_id: String, duration: float) -> void:
	_is_reloading = true
	_reload_elapsed = 0.0
	_reload_duration = maxf(duration, 0.1)


func _on_weapon_reload_finished(_weapon_id: String) -> void:
	_is_reloading = false
	_reload_elapsed = 0.0


func _on_weapon_ads_changed(is_ads: bool, _weapon_id: String) -> void:
	_is_ads = is_ads


func _on_weapon_fire_mode_changed(_weapon_id: String, fire_mode: int) -> void:
	_fire_mode = fire_mode


func _on_weapon_inspect_started(_weapon_id: String, duration: float) -> void:
	var dur: float = clampf(duration if duration > 0.2 else 2.2, 0.5, 6.0)
	_inspect_label_duration = dur
	_inspect_label_timer = dur


func _on_weapon_grenade_selected(grenade_type: int) -> void:
	_grenade_type = grenade_type


func _on_hit_confirmed(is_kill: bool, is_headshot: bool, is_armor: bool, _damage: float, _world_pos: Vector3) -> void:
	var dur: float = HITMARKER_KILL_DURATION if (is_kill or is_headshot) else HITMARKER_DURATION
	_hitmarker_max_duration = dur
	_hitmarker_timer = dur
	_hitmarker_kill = is_kill
	_hitmarker_headshot = is_headshot
	_hitmarker_armor = is_armor


func _on_range_target_hit(_target_id: String, distance_m: float, damage: float, is_headshot: bool, is_moving: bool) -> void:
	var prefix: String = "BIA DI ĐỘNG" if is_moving else "BIA"
	var dist_i: int = int(round(maxf(distance_m, 0.0)))
	var zone_lbl: String = "ĐẦU" if is_headshot else "THÂN"
	var dmg_i: int = int(round(maxf(damage, 0.0)))
	_range_hit_text = "%s %dM | %s | %d DMG" % [prefix, dist_i, zone_lbl, dmg_i]
	_range_hit_timer = RANGE_HIT_DURATION
	_range_hit_is_headshot = is_headshot
	_range_hit_count += 1


func _on_kill_feed_entry(killer_name: String, victim_name: String, weapon_name: String, is_headshot: bool) -> void:
	var short_w: String = weapon_name.split(" ")[0] if not weapon_name.is_empty() else "SÚNG"
	var entry_text: String = "%s [%s] %s" % [killer_name, short_w, victim_name]
	_kill_feed.push_front({"text": entry_text, "headshot": is_headshot, "timer": KILL_FEED_DURATION})
	while _kill_feed.size() > KILL_FEED_MAX:
		_kill_feed.pop_back()


func _on_tactical_ping_issued(world_pos: Vector3, target_node: Node, ping_kind: String) -> void:
	_ping_active = true
	_ping_world_pos = world_pos
	_ping_target_node = target_node as Node3D if (target_node is Node3D and is_instance_valid(target_node)) else null
	_ping_kind = ping_kind if not ping_kind.is_empty() else "move"
	_ping_timer = GameConstants.PING_DURATION


func _on_tactical_ping_cleared() -> void:
	_ping_active = false
	_ping_target_node = null
	_ping_timer = 0.0


func _on_drag_revive_prompt_changed(is_vis: bool, target_callsign: String, progress: float, is_dragging: bool) -> void:
	_revive_visible = is_vis
	_revive_callsign = target_callsign
	_revive_progress = clampf(progress, 0.0, 1.0)
	_revive_is_dragging = is_dragging


func _on_mortar_designator_toggled(active: bool) -> void:
	_mortar_active = active
	if not active:
		_mortar_lock_progress = 0.0
		_mortar_target_valid = false


func _on_mortar_lock_progress(progress: float, target_pos: Vector3, is_valid: bool) -> void:
	_mortar_lock_progress = clampf(progress, 0.0, 1.0)
	_mortar_target_pos = target_pos
	_mortar_target_valid = is_valid


func _on_objective_updated(_objective_id: String, title: String, subtitle: String, world_pos: Vector3, progress: float, is_completed: bool) -> void:
	if not title.is_empty():
		_obj_title = title
	_obj_subtitle = subtitle
	_obj_world_pos = world_pos
	_obj_has_pos = (world_pos != Vector3.ZERO)
	_obj_progress = clampf(progress, 0.0, 1.0)
	_obj_completed = is_completed


func _on_radio_message(_speaker: String, callsign: String, text: String, duration: float, priority: int) -> void:
	if text.is_empty():
		return
	if _radio_active and priority < _radio_priority and _radio_timer > 0.6:
		return
	_radio_active = true
	_radio_callsign = callsign
	_radio_text = text
	var dur: float = duration if duration > 0.5 else RADIO_DEFAULT_DURATION
	_radio_duration = clampf(dur, 2.2, 4.5)
	_radio_timer = _radio_duration
	_radio_priority = priority


func _on_checkpoint_reached(_checkpoint_id: String, _objective_index: int, label_vi: String) -> void:
	var clean_lbl: String = label_vi.strip_edges()
	if clean_lbl.is_empty():
		_checkpoint_toast_text = "ĐÃ LƯU ĐIỂM CHECKPOINT"
	else:
		_checkpoint_toast_text = "ĐÃ LƯU CHECKPOINT: %s" % clean_lbl
	_checkpoint_toast_timer = CHECKPOINT_TOAST_DURATION


func _on_cinematic_banner_shown(title: String, subtitle: String, duration: float) -> void:
	var clean_title: String = title.strip_edges()
	var clean_sub: String = subtitle.strip_edges()
	if clean_title.is_empty() and clean_sub.is_empty():
		return
	_banner_title = clean_title
	_banner_title_upper = clean_title.to_upper()
	_banner_subtitle = clean_sub
	var dur: float = duration if duration > 0.2 else CINEMATIC_BANNER_DEFAULT_DURATION
	_banner_duration = clampf(dur, 1.0, 12.0)
	_banner_timer = _banner_duration


func _on_hud_layout_changed() -> void:
	queue_redraw()


func _on_cinematic_subtitle_shown(callsign: String, speaker: String, text: String, color_hex: String, duration: float) -> void:
	var clean_txt: String = text.strip_edges()
	if clean_txt.is_empty():
		return
	var cs_clean: String = callsign.strip_edges()
	var cs_key: String = cs_clean.to_upper()
	var fallback_hex: String = str(GameConstants.SUBTITLE_SPEAKER_COLORS.get(cs_key, "#E8E4D8"))
	var resolved_hex: String = color_hex.strip_edges()
	if resolved_hex.is_empty():
		resolved_hex = fallback_hex
	_sub_active = true
	_sub_callsign = cs_clean
	_sub_speaker = speaker.strip_edges()
	_sub_text = clean_txt
	_sub_color_hex = resolved_hex
	_sub_color = Color.from_string(resolved_hex, COL_TEXT)
	var dur: float = clampf(duration if duration > 0.3 else 4.0, 1.0, 14.0)
	_sub_duration = dur
	_sub_timer = dur
	queue_redraw()


func _on_cinematic_started(sequence_id: String, _tier: int) -> void:
	_letterbox_active = true
	_letterbox_sequence_id = sequence_id.strip_edges()
	_skip_hold_progress = 0.0
	_skip_touch_finger = -1
	_skip_mouse_pressed = false
	_pause_pressed = false
	_pause_mouse_pressed = false
	_pause_hovered = false
	_pause_touch_finger = -1
	# Clear any stale subtitles or banner from prior gameplay / opening vignette before new t=0 cues arrive
	_sub_active = false
	_sub_timer = 0.0
	_sub_callsign = ""
	_sub_speaker = ""
	_sub_text = ""
	_banner_timer = 0.0
	_banner_title = ""
	_banner_title_upper = ""
	_banner_subtitle = ""
	queue_redraw()


func _on_cinematic_finished(_sequence_id: String, _skipped: bool) -> void:
	_letterbox_active = false
	_letterbox_sequence_id = ""
	_skip_hold_progress = 0.0
	_skip_touch_finger = -1
	_skip_mouse_pressed = false
	# Clear leftover cutscene subtitles & banner cleanly on finish/skip
	_sub_active = false
	_sub_timer = 0.0
	_sub_callsign = ""
	_sub_speaker = ""
	_sub_text = ""
	_banner_timer = 0.0
	_banner_title = ""
	_banner_title_upper = ""
	_banner_subtitle = ""
	queue_redraw()


func _on_sector_changed(sector_index: int, sector_id: String, title_vi: String) -> void:
	_active_sector_index = sector_index
	_active_sector_id = sector_id.strip_edges()
	var clean_title: String = title_vi.strip_edges()
	if clean_title.is_empty():
		_sector_toast_text = "PHÂN KHU %02d" % (maxi(sector_index, 0) + 1)
	elif clean_title.to_upper().begins_with("PHÂN KHU"):
		_sector_toast_text = clean_title.to_upper()
	else:
		_sector_toast_text = "PHÂN KHU %02d — %s" % [maxi(sector_index, 0) + 1, clean_title.to_upper()]
	_sector_toast_timer = SECTOR_TOAST_DURATION
	queue_redraw()


func _on_roe_sanctuary_entered(zone_id: String, label_vi: String) -> void:
	_roe_banner_visible = true
	_roe_zone_id = zone_id.strip_edges()
	_roe_label_vi = label_vi.strip_edges()
	if _roe_label_vi.is_empty():
		_roe_label_vi = "KHU VỰC DÂN THƯỜNG — CẤM HỎA LỰC NỔ"
	queue_redraw()


func _on_roe_sanctuary_exited(zone_id: String) -> void:
	var zid: String = zone_id.strip_edges()
	if zid.is_empty() or zid == _roe_zone_id:
		_roe_banner_visible = false
		_roe_zone_id = ""
		_roe_label_vi = ""
	queue_redraw()


func _on_roe_violation_triggered(zone_id: String, _weapon_id: String, reason_vi: String) -> void:
	_roe_zone_id = zone_id.strip_edges()
	_roe_violation_text = reason_vi.strip_edges()
	if _roe_violation_text.is_empty():
		_roe_violation_text = "VI PHẠM QUY TẮC GIAO CHIẾN — CẤM HỎA LỰC NỔ TRONG KHU DÂN CƯ"
	_roe_violation_timer = ROE_VIOLATION_DURATION
	queue_redraw()


func _on_vehicle_mobility_changed(vehicle_id: String, is_immobilized: bool, repair_progress: float) -> void:
	_escort_vehicle_id = vehicle_id.strip_edges()
	_escort_immobilized = is_immobilized
	_escort_repair_progress = clampf(repair_progress, 0.0, 1.0)
	_escort_status_timer = 0.0 if is_immobilized else 2.2
	queue_redraw()
