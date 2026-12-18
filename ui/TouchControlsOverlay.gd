class_name TouchControlsOverlay
extends Control

# V3.0 Mobile Multi-Touch FPS Controls Overlay for Chien Truong Tay Nam 77-79.
# 100% iOS Double-Touch immune (strictly ignores DEVICE_ID_EMULATION synthetic mouse events).
# 100% live-driven by CampaignState.get_hud_control_config(ctrl_id) inside viewport safe area.
# Zero Unicode emojis -- 100% crisp VectorIconDrawer single-batch triangle geometry.

const MIN_SAFE_PAD_X: float = 28.0
const MIN_SAFE_PAD_Y: float = 18.0
const MIN_SAFE_PAD_BOTTOM: float = 22.0

const JOYSTICK_DEADZONE: float = 0.08
const JOYSTICK_TOUCH_CAPTURE_MULT: float = 1.48
const SPRINT_ZONE_RADIUS_RATIO: float = 0.34
const SPRINT_ZONE_HIT_MULT: float = 1.15
const SPRINT_ZONE_MIN_RADIUS_BASE: float = 22.0
const SPRINT_ZONE_MIN_Y_BASE: float = 52.0
const MAX_ACTIVE_TOUCHES: int = 10
const MAX_VALID_TOUCH_INDEX: int = 64
const MAX_LOOK_DELTA_PX: float = 240.0
const BUTTON_HIT_SLOP: float = 6.0

# Modern Minimalist Military Glass Palette
const COL_GLASS_BG: Color = Color(0.06, 0.08, 0.09, 0.50)
const COL_GLASS_PRESSED: Color = Color(0.18, 0.22, 0.24, 0.78)
const COL_GLASS_ACTIVE: Color = Color(0.32, 0.22, 0.06, 0.68)
const COL_BORDER_METAL: Color = Color(0.76, 0.80, 0.78, 0.44)
const COL_BORDER_BRIGHT: Color = Color(0.96, 0.74, 0.26, 0.94)
const COL_FIRE_BG: Color = Color(0.15, 0.08, 0.04, 0.62)
const COL_FIRE_PRESSED_BG: Color = Color(0.42, 0.19, 0.05, 0.84)
const COL_FIRE_RING: Color = Color(0.96, 0.49, 0.14, 0.92)
const COL_FIRE_RING_HOT: Color = Color(1.0, 0.76, 0.26, 1.0)
const COL_ICON_MAIN: Color = Color(0.95, 0.96, 0.93, 0.94)
const COL_ICON_DIM: Color = Color(0.62, 0.65, 0.63, 0.48)
const COL_AMBER: Color = Color(1.0, 0.76, 0.20, 0.96)
const COL_CYAN: Color = Color(0.24, 0.86, 0.96, 0.96)
const COL_EMERALD: Color = Color(0.24, 0.92, 0.56, 0.96)
const COL_TRACK_BG: Color = Color(0.30, 0.34, 0.36, 0.45)

const SLOT_SHORT_LABELS: Array = ["1: CHÍNH", "2: PHỤ", "3: LỤC"]
const DEFAULT_HUD_CONTROL_IDS: Array = [
	"joystick",
	"fire",
	"fire_left",
	"ads",
	"reload",
	"crouch",
	"prone",
	"jump_vault",
	"grenade",
	"fire_mode",
	"ping",
	"mortar",
	"weapon_strip",
	"bandage",
	"revive",
	"lean_left",
	"lean_right",
	"inspect",
]

# Layout metrics (recomputed on viewport resize or CampaignState HUD layout updates)
var _layout_size: Vector2 = Vector2.ZERO
var _ui_scale: float = 1.0
var _safe_left: float = MIN_SAFE_PAD_X
var _safe_right: float = MIN_SAFE_PAD_X
var _safe_top: float = MIN_SAFE_PAD_Y
var _safe_bottom: float = MIN_SAFE_PAD_BOTTOM
var _safe_rect: Rect2 = Rect2(28.0, 18.0, 1224.0, 680.0)

# Control geometry registries
var _buttons: Dictionary = {} # ctrl_id -> Dictionary {shape, center, radius, rect, icon, scale, alpha, visible, ...}
var _control_rects: Dictionary = {} # ctrl_id (all 18 HUD_CONTROL_IDS + weapon_0..2) -> Rect2
var _hit_order: PackedStringArray = PackedStringArray([
	"revive",
	"bandage",
	"fire",
	"fire_left",
	"ads",
	"reload",
	"crouch",
	"prone",
	"jump_vault",
	"grenade",
	"fire_mode",
	"ping",
	"mortar",
	"lean_left",
	"lean_right",
	"inspect",
	"weapon_0",
	"weapon_1",
	"weapon_2",
])

# Fixed virtual joystick state (driven by "joystick" config)
var _joystick_home: Vector2 = Vector2(154.0, 560.0)
var _joystick_center: Vector2 = Vector2(154.0, 560.0)
var _joystick_radius: float = 72.0
var _joystick_knob_radius: float = 28.0
var _joystick_alpha: float = 0.85
var _joystick_visible: bool = true
var _joystick_knob_offset: Vector2 = Vector2.ZERO
var _joystick_finger: int = -1
var _joystick_active: bool = false
var _joystick_vector: Vector2 = Vector2.ZERO
var _joystick_sprinting: bool = false
var _joystick_sprint_progress: float = 0.0

# Multi-touch role tracker: finger_index (int) -> Dictionary {role, ctrl_id, last_pos, sub_action}
var _touch_roles: Dictionary = {}
var _look_finger: int = -1
var _primary_fire_finger: int = -1

# Separate non-emulated PC/QA mouse tracker (never fires on iOS synthetic touch mouse events)
var _mouse_active: bool = false
var _mouse_role: String = ""
var _mouse_ctrl_id: String = ""
var _mouse_last_pos: Vector2 = Vector2.ZERO
var _last_input_mouse_id: int = 0
var _last_input_mouse_pressed: bool = false
var _excluded_rect_provider: Callable = Callable()

# Composite gameplay input states
var _primary_fire_held: bool = false
var _left_fire_held: bool = false
var _sim_fire_held: bool = false
var _emitting_fire_state: bool = false
var _ads_hold_finger: int = -1
var _ads_hold_mouse: bool = false
var _emitting_ads_hold: bool = false
var _lean_left_hold_finger: int = -1
var _lean_right_hold_finger: int = -1
var _lean_left_hold_mouse: bool = false
var _lean_right_hold_mouse: bool = false
var _sim_lean_left_held: bool = false
var _sim_lean_right_held: bool = false
var _emitting_lean_left_hold: bool = false
var _emitting_lean_right_hold: bool = false
var _revive_held: bool = false
var _pressed_buttons: Dictionary = {} # ctrl_id -> int refcount

# Live HUD telemetry states synced strictly from EventBus (Single Source of Truth)
var _is_ads: bool = false
var _lean_ratio: float = 0.0
var _current_stance: int = GameConstants.Stance.STANDING
var _mortar_active: bool = false
var _ping_active: bool = false
var _ping_timer: float = 0.0
var _weapon_id: String = GameConstants.WEAPON_AKM
var _fire_mode: int = GameConstants.FireMode.AUTO
var _selected_grenade: int = GameConstants.GrenadeType.FRAG
var _frag_count: int = 3
var _smoke_count: int = 2
var _mortar_ready_ratio: float = 1.0
var _active_weapon_slot: int = 0
var _slot_icons: PackedStringArray = PackedStringArray(["akm", "b41", "k54"])

# Reload arc animation state
var _reloading: bool = false
var _reload_elapsed: float = 0.0
var _reload_duration: float = 1.0

# Contextual Self-Bandage state
var _can_bandage: bool = false
var _bandage_active: bool = false
var _bandage_progress: float = 0.0

# Contextual Drag & Revive prompt state
var _revive_visible: bool = false
var _revive_callsign: String = ""
var _revive_progress: float = 0.0
var _revive_is_dragging: bool = false

# Animation timer & signal tracking
var _anim_time: float = 0.0
var _last_campaign_touch_pref: bool = true
var _last_manual_lean_pref: bool = true
var _was_paused: bool = false
var _signals_connected: bool = false
var _cached_eb: Node = null
var _cached_state: Node = null


func _ready() -> void:
	name = "TouchControlsOverlay"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS

	_sync_initial_campaign_state()
	_connect_event_bus()
	resized.connect(apply_hud_layout)
	apply_hud_layout()


func _exit_tree() -> void:
	reset_all_touches()
	_excluded_rect_provider = Callable()
	_disconnect_event_bus()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		reset_all_touches()


func _process(delta: float) -> void:
	var tree: SceneTree = get_tree()
	var is_paused: bool = tree != null and tree.paused
	if is_paused and not _was_paused:
		reset_all_touches()
	_was_paused = is_paused

	var cs: Node = _get_campaign_state()
	if cs != null and "show_touch_controls" in cs:
		var pref: bool = bool(cs.get("show_touch_controls"))
		if pref != _last_campaign_touch_pref:
			_last_campaign_touch_pref = pref
			visible = pref
			if not visible:
				reset_all_touches()
	if cs != null and "show_manual_lean_buttons" in cs:
		var lean_pref: bool = bool(cs.get("show_manual_lean_buttons"))
		if lean_pref != _last_manual_lean_pref:
			_last_manual_lean_pref = lean_pref
			if not lean_pref:
				_release_all_held_lean_inputs()
			apply_hud_layout()

	if not is_visible_in_tree() or is_paused:
		return

	var cur_size: Vector2 = _get_effective_size()
	if cur_size.distance_squared_to(_layout_size) > 1.0:
		apply_hud_layout()

	var needs_redraw: bool = false
	if _reloading:
		_reload_elapsed += delta
		if _reload_elapsed >= _reload_duration:
			_reloading = false
			_reload_elapsed = 0.0
		needs_redraw = true

	if _ping_active:
		_ping_timer -= delta
		if _ping_timer <= 0.0:
			_ping_active = false
			_ping_timer = 0.0
			needs_redraw = true

	if _revive_visible or _can_bandage or _bandage_active or _joystick_sprinting or _mortar_active:
		_anim_time += delta
		needs_redraw = true

	if needs_redraw:
		queue_redraw()


# ==============================================================================
# PUBLIC API & AUTOMATED QA HELPERS
# ==============================================================================

func apply_hud_layout() -> void:
	_rebuild_layout()


func set_excluded_rect_provider(cb: Callable) -> void:
	_excluded_rect_provider = cb


func _is_pos_in_excluded_rect(pos: Vector2) -> bool:
	if not _excluded_rect_provider.is_valid():
		return false
	var res: Variant = _excluded_rect_provider.call()
	var pad: float = 10.0 * _ui_scale
	if res is Rect2:
		var r: Rect2 = res as Rect2
		return r.size.x > 0.0 and r.size.y > 0.0 and r.grow(pad).has_point(pos)
	if res is Array:
		for item in (res as Array):
			if item is Rect2:
				var ri: Rect2 = item as Rect2
				if ri.size.x > 0.0 and ri.size.y > 0.0 and ri.grow(pad).has_point(pos):
					return true
	return false


func get_joystick_center() -> Vector2:
	var cur_size: Vector2 = _get_effective_size()
	if _control_rects.is_empty() or cur_size.distance_squared_to(_layout_size) > 1.0:
		_rebuild_layout()
	return _joystick_center


func get_sprint_zone_center() -> Vector2:
	var cur_size: Vector2 = _get_effective_size()
	if _control_rects.is_empty() or cur_size.distance_squared_to(_layout_size) > 1.0:
		_rebuild_layout()
	var max_r: float = maxf(_joystick_radius, 1.0)
	var s: float = _ui_scale
	var raw_y: float = _joystick_center.y - max_r * GameConstants.SPRINT_ZONE_OFFSET_RATIO
	return Vector2(_joystick_center.x, maxf(raw_y, SPRINT_ZONE_MIN_Y_BASE * s))


func get_sprint_zone_radius() -> float:
	var cur_size: Vector2 = _get_effective_size()
	if _control_rects.is_empty() or cur_size.distance_squared_to(_layout_size) > 1.0:
		_rebuild_layout()
	return maxf(_joystick_radius * SPRINT_ZONE_RADIUS_RATIO, SPRINT_ZONE_MIN_RADIUS_BASE * _ui_scale)


func get_control_rect(ctrl_id: String) -> Rect2:
	var cur_size: Vector2 = _get_effective_size()
	if _control_rects.is_empty() or cur_size.distance_squared_to(_layout_size) > 1.0:
		_rebuild_layout()
	if _control_rects.has(ctrl_id):
		return _control_rects[ctrl_id] as Rect2
	return Rect2()


func _get_hud_control_ids() -> Array:
	var cs: Node = _get_campaign_state()
	if cs != null and "HUD_CONTROL_IDS" in cs:
		var ids_v: Variant = cs.get("HUD_CONTROL_IDS")
		if ids_v is Array and not (ids_v as Array).is_empty():
			return ids_v as Array
	return DEFAULT_HUD_CONTROL_IDS


func get_active_button_count() -> int:
	if _buttons.is_empty():
		_rebuild_layout()
	var count: int = 0
	if _joystick_visible:
		count += 1
	for ctrl_id_v in _get_hud_control_ids():
		var cid: String = str(ctrl_id_v)
		if cid == "joystick":
			continue
		if _is_control_currently_active(cid):
			count += 1
	return count


func get_button_rects() -> Dictionary:
	var cur_size: Vector2 = _get_effective_size()
	if _control_rects.is_empty() or cur_size.distance_squared_to(_layout_size) > 1.0:
		_rebuild_layout()
	return _control_rects.duplicate(true)


func is_revive_button_visible() -> bool:
	return _revive_visible and _is_control_config_visible("revive")


func set_controls_visible(enabled: bool) -> void:
	visible = enabled
	if not enabled:
		reset_all_touches()
	queue_redraw()


func reset_all_touches() -> void:
	var had_move: bool = _joystick_active or _joystick_vector.length_squared() > 0.0001 or _joystick_sprinting
	var had_revive: bool = _revive_held
	var had_ads_hold: bool = _emitting_ads_hold
	var had_lean_left: bool = _emitting_lean_left_hold
	var had_lean_right: bool = _emitting_lean_right_hold

	_touch_roles.clear()
	_pressed_buttons.clear()
	_joystick_finger = -1
	_joystick_active = false
	_joystick_center = _joystick_home
	_joystick_knob_offset = Vector2.ZERO
	_joystick_vector = Vector2.ZERO
	_joystick_sprinting = false
	_joystick_sprint_progress = 0.0
	_look_finger = -1
	_primary_fire_finger = -1
	_ads_hold_finger = -1
	_ads_hold_mouse = false
	_lean_left_hold_finger = -1
	_lean_right_hold_finger = -1
	_lean_left_hold_mouse = false
	_lean_right_hold_mouse = false
	_sim_lean_left_held = false
	_sim_lean_right_held = false
	_mouse_active = false
	_mouse_role = ""
	_mouse_ctrl_id = ""

	_primary_fire_held = false
	_left_fire_held = false
	_sim_fire_held = false
	_revive_held = false
	_emitting_ads_hold = false
	_emitting_lean_left_hold = false
	_emitting_lean_right_hold = false

	if had_move:
		_emit_bus(&"touch_move_vector", [Vector2.ZERO, false])
	_sync_fire_state()
	if had_ads_hold:
		_emit_bus(&"touch_ads_state", [false])
	if had_lean_left:
		_emit_bus(&"touch_lean_left_state", [false])
	if had_lean_right:
		_emit_bus(&"touch_lean_right_state", [false])
	if had_revive:
		_emit_bus(&"touch_interact_state", [false])
	queue_redraw()


func simulate_touch_action(action_name: String, pressed: bool) -> void:
	var key: String = action_name.strip_edges().to_lower()
	if key.is_empty():
		return

	match key:
		"fire", "fire_primary":
			_sim_fire_held = pressed
			_set_button_pressed_visual("fire", pressed)
			_sync_fire_state()
		"fire_left":
			_left_fire_held = pressed
			_set_button_pressed_visual("fire_left", pressed)
			_sync_fire_state()
		"ads":
			_set_button_pressed_visual("ads", pressed)
			if _is_ads_hold_mode():
				_emitting_ads_hold = pressed
				_emit_bus(&"touch_ads_state", [pressed])
			elif pressed:
				_emit_bus(&"touch_ads_toggled")
		"reload":
			_set_button_pressed_visual("reload", pressed)
			if pressed:
				_emit_bus(&"touch_reload_pressed")
		"crouch", "slide":
			_set_button_pressed_visual("crouch", pressed)
			if pressed:
				_emit_bus(&"touch_crouch_pressed")
		"prone":
			_set_button_pressed_visual("prone", pressed)
			if pressed:
				_emit_bus(&"touch_prone_pressed")
		"jump", "vault", "jump_vault":
			_set_button_pressed_visual("jump_vault", pressed)
			if pressed:
				_emit_bus(&"touch_jump_vault_pressed")
		"grenade", "grenade_throw":
			_set_button_pressed_visual("grenade", pressed)
			if pressed:
				_emit_bus(&"touch_grenade_throw_pressed")
		"grenade_cycle", "grenade_swap":
			_set_button_pressed_visual("grenade", pressed)
			if pressed:
				_emit_bus(&"touch_grenade_cycle_pressed")
		"frag":
			_set_button_pressed_visual("grenade", pressed)
			if pressed:
				_emit_bus(&"touch_frag_pressed")
		"smoke":
			_set_button_pressed_visual("grenade", pressed)
			if pressed:
				_emit_bus(&"touch_smoke_pressed")
		"fire_mode":
			_set_button_pressed_visual("fire_mode", pressed)
			if pressed:
				_emit_bus(&"touch_fire_mode_pressed")
		"ping", "tactical_ping":
			_set_button_pressed_visual("ping", pressed)
			if pressed:
				_emit_bus(&"touch_ping_pressed")
		"bandage":
			_set_button_pressed_visual("bandage", pressed)
			if pressed:
				_emit_bus(&"touch_bandage_pressed")
		"mortar":
			_set_button_pressed_visual("mortar", pressed)
			if pressed:
				_emit_bus(&"touch_mortar_pressed")
		"lean_left":
			_set_button_pressed_visual("lean_left", pressed)
			if _is_lean_hold_mode():
				_sim_lean_left_held = pressed
				_sync_lean_hold_states()
			else:
				if _sim_lean_left_held:
					_sim_lean_left_held = false
					_sync_lean_hold_states()
				if pressed:
					_emit_bus(&"touch_lean_toggled", [-1])
		"lean_right":
			_set_button_pressed_visual("lean_right", pressed)
			if _is_lean_hold_mode():
				_sim_lean_right_held = pressed
				_sync_lean_hold_states()
			else:
				if _sim_lean_right_held:
					_sim_lean_right_held = false
					_sync_lean_hold_states()
				if pressed:
					_emit_bus(&"touch_lean_toggled", [1])
		"inspect", "inspect_weapon":
			_set_button_pressed_visual("inspect", pressed)
			if pressed:
				_emit_bus(&"touch_inspect_pressed")
		"revive", "interact", "drag_revive":
			_revive_held = pressed
			_set_button_pressed_visual("revive", pressed)
			_emit_bus(&"touch_interact_state", [pressed])
		"weapon_0", "slot_0":
			_set_button_pressed_visual("weapon_0", pressed)
			if pressed:
				_active_weapon_slot = 0
				_emit_bus(&"touch_weapon_slot_pressed", [0])
		"weapon_1", "slot_1":
			_set_button_pressed_visual("weapon_1", pressed)
			if pressed:
				_active_weapon_slot = 1
				_emit_bus(&"touch_weapon_slot_pressed", [1])
		"weapon_2", "slot_2":
			_set_button_pressed_visual("weapon_2", pressed)
			if pressed:
				_active_weapon_slot = 2
				_emit_bus(&"touch_weapon_slot_pressed", [2])
		"sprint", "move_forward":
			if pressed:
				_joystick_active = true
				_joystick_center = _joystick_home
				_joystick_knob_offset = Vector2(0.0, -_joystick_radius)
				_joystick_vector = Vector2(0.0, -1.0)
				_joystick_sprinting = true
				_joystick_sprint_progress = 1.0
				_emit_bus(&"touch_move_vector", [_joystick_vector, true])
			else:
				_joystick_active = false
				_joystick_knob_offset = Vector2.ZERO
				_joystick_vector = Vector2.ZERO
				_joystick_sprinting = false
				_joystick_sprint_progress = 0.0
				_emit_bus(&"touch_move_vector", [Vector2.ZERO, false])
		_:
			return
	queue_redraw()


# ==============================================================================
# SAFE-AREA & LIVE CUSTOM LAYOUT BUILDER (18 CONTROLS FROM CAMPAIGNSTATE)
# ==============================================================================

func _get_effective_size() -> Vector2:
	if size.x >= 64.0 and size.y >= 64.0:
		return size
	if is_inside_tree():
		var vp: Vector2 = get_viewport_rect().size
		if vp.x >= 64.0 and vp.y >= 64.0:
			return vp
	return Vector2(1280.0, 720.0)


func _compute_safe_insets(vp_size: Vector2) -> void:
	_safe_left = MIN_SAFE_PAD_X
	_safe_right = MIN_SAFE_PAD_X
	_safe_top = MIN_SAFE_PAD_Y
	_safe_bottom = MIN_SAFE_PAD_BOTTOM

	var win_size: Vector2i = DisplayServer.window_get_size()
	var safe_rect: Rect2i = DisplayServer.get_display_safe_area()
	if win_size.x > 0 and win_size.y > 0 and safe_rect.size.x > 0 and safe_rect.size.y > 0:
		var win_pos: Vector2i = DisplayServer.window_get_position()
		var scale_x: float = vp_size.x / float(win_size.x)
		var scale_y: float = vp_size.y / float(win_size.y)

		var left_px: float = float(maxi(0, safe_rect.position.x - win_pos.x)) * scale_x
		var top_px: float = float(maxi(0, safe_rect.position.y - win_pos.y)) * scale_y
		var right_px: float = float(maxi(0, (win_pos.x + win_size.x) - (safe_rect.position.x + safe_rect.size.x))) * scale_x
		var bottom_px: float = float(maxi(0, (win_pos.y + win_size.y) - (safe_rect.position.y + safe_rect.size.y))) * scale_y

		_safe_left = clampf(maxf(MIN_SAFE_PAD_X, left_px + 10.0), MIN_SAFE_PAD_X, vp_size.x * 0.14)
		_safe_right = clampf(maxf(MIN_SAFE_PAD_X, right_px + 10.0), MIN_SAFE_PAD_X, vp_size.x * 0.14)
		_safe_top = clampf(maxf(MIN_SAFE_PAD_Y, top_px + 6.0), MIN_SAFE_PAD_Y, vp_size.y * 0.12)
		_safe_bottom = clampf(maxf(MIN_SAFE_PAD_BOTTOM, bottom_px + 8.0), MIN_SAFE_PAD_BOTTOM, vp_size.y * 0.14)

	_safe_rect = Rect2(
		_safe_left,
		_safe_top,
		maxf(vp_size.x - _safe_left - _safe_right, 200.0),
		maxf(vp_size.y - _safe_top - _safe_bottom, 120.0)
	)


func _get_ctrl_cfg(ctrl_id: String) -> Dictionary:
	var cs: Node = _get_campaign_state()
	if cs != null and cs.has_method("get_hud_control_config"):
		var raw: Variant = cs.call("get_hud_control_config", ctrl_id)
		if raw is Dictionary:
			return raw as Dictionary
	return {"x": 0.5, "y": 0.5, "scale": 1.0, "alpha": 0.85, "visible": true}


func _map_cfg_center(cfg: Dictionary, half_ext: Vector2) -> Vector2:
	var vp: Vector2 = _layout_size
	var nx: float = clampf(float(cfg.get("x", 0.5)), 0.0, 1.0)
	var ny: float = clampf(float(cfg.get("y", 0.5)), 0.0, 1.0)
	var raw_c: Vector2 = Vector2(
		_safe_rect.position.x + nx * _safe_rect.size.x,
		_safe_rect.position.y + ny * _safe_rect.size.y
	)
	var min_x: float = maxf(6.0, half_ext.x + 4.0)
	var max_x: float = maxf(min_x, vp.x - half_ext.x - 4.0)
	var min_y: float = maxf(6.0, half_ext.y + 4.0)
	var max_y: float = maxf(min_y, vp.y - half_ext.y - 4.0)
	return Vector2(clampf(raw_c.x, min_x, max_x), clampf(raw_c.y, min_y, max_y))


func _rebuild_layout() -> void:
	var vp: Vector2 = _get_effective_size()
	_layout_size = vp
	_compute_safe_insets(vp)
	_ui_scale = clampf(minf(vp.x / 1280.0, vp.y / 720.0), 0.72, 1.35)
	var s: float = _ui_scale

	_buttons.clear()
	_control_rects.clear()

	# 1. Virtual Joystick
	var joy_cfg: Dictionary = _get_ctrl_cfg("joystick")
	var joy_sc: float = clampf(float(joy_cfg.get("scale", 1.0)), 0.6, 1.6)
	_joystick_alpha = clampf(float(joy_cfg.get("alpha", 0.85)), 0.25, 1.0)
	_joystick_visible = bool(joy_cfg.get("visible", true))
	_joystick_radius = 70.0 * s * joy_sc
	_joystick_knob_radius = 27.0 * s * joy_sc
	_joystick_home = _map_cfg_center(joy_cfg, Vector2(_joystick_radius, _joystick_radius))
	_joystick_center = _joystick_home
	var joy_rect: Rect2 = Rect2(
		_joystick_home - Vector2(_joystick_radius, _joystick_radius),
		Vector2(_joystick_radius * 2.0, _joystick_radius * 2.0)
	)
	_control_rects["joystick"] = joy_rect
	_control_rects["joystick_home"] = joy_rect

	# 2. Circular Action Controls (Combat -> Posture/Peek -> Tactical Utility)
	_reg_cfg_circle("fire", 42.0 * s, "fire")
	_reg_cfg_circle("fire_left", 28.0 * s, "fire")
	_reg_cfg_circle("ads", 32.0 * s, "ads")
	_reg_cfg_circle("reload", 26.0 * s, "reload")
	_reg_cfg_circle("crouch", 26.0 * s, "crouch")
	_reg_cfg_circle("prone", 25.0 * s, "prone")
	_reg_cfg_circle("jump_vault", 27.0 * s, "vault")
	_reg_cfg_circle("lean_left", 24.0 * s, "lean_left")
	_reg_cfg_circle("lean_right", 24.0 * s, "lean_right")
	_reg_cfg_circle("inspect", 22.0 * s, "inspect")
	_reg_cfg_circle("ping", 26.0 * s, "ping")
	_reg_cfg_circle("mortar", 27.0 * s, "mortar")
	_reg_cfg_circle("bandage", 28.0 * s, "bandage")
	_reg_cfg_circle("revive", 38.0 * s, "revive")

	# 3. Combined Grenade Dual-Zone Pill (Throw main body + Swap sub-zone on right edge)
	var gren_cfg: Dictionary = _get_ctrl_cfg("grenade")
	var gren_sc: float = clampf(float(gren_cfg.get("scale", 1.0)), 0.6, 1.6)
	var gren_sz: Vector2 = Vector2(94.0 * s * gren_sc, 40.0 * s * gren_sc)
	var gren_c: Vector2 = _map_cfg_center(gren_cfg, gren_sz * 0.5)
	var gren_rect: Rect2 = Rect2(gren_c - gren_sz * 0.5, gren_sz)
	var swap_w: float = gren_sz.x * 0.34
	var swap_rect: Rect2 = Rect2(gren_rect.end.x - swap_w, gren_rect.position.y, swap_w, gren_sz.y)
	_buttons["grenade"] = {
		"shape": "pill",
		"center": gren_c,
		"radius": gren_sz.y * 0.5,
		"rect": gren_rect,
		"swap_rect": swap_rect,
		"icon": "frag",
		"scale": gren_sc,
		"alpha": clampf(float(gren_cfg.get("alpha", 0.88)), 0.25, 1.0),
		"visible": bool(gren_cfg.get("visible", true)),
	}
	_control_rects["grenade"] = gren_rect
	_control_rects["grenade_swap"] = swap_rect

	# 4. Fire-Mode Pill (AKM AUTO / SEMI)
	var fm_cfg: Dictionary = _get_ctrl_cfg("fire_mode")
	var fm_sc: float = clampf(float(fm_cfg.get("scale", 1.0)), 0.6, 1.6)
	var fm_sz: Vector2 = Vector2(76.0 * s * fm_sc, 32.0 * s * fm_sc)
	var fm_c: Vector2 = _map_cfg_center(fm_cfg, fm_sz * 0.5)
	var fm_rect: Rect2 = Rect2(fm_c - fm_sz * 0.5, fm_sz)
	_buttons["fire_mode"] = {
		"shape": "pill",
		"center": fm_c,
		"radius": fm_sz.y * 0.5,
		"rect": fm_rect,
		"icon": "fire_mode",
		"scale": fm_sc,
		"alpha": clampf(float(fm_cfg.get("alpha", 0.85)), 0.25, 1.0),
		"visible": bool(fm_cfg.get("visible", true)),
	}
	_control_rects["fire_mode"] = fm_rect

	# 5. Compact Weapon Strip (3 sub-pills centered at weapon_strip config)
	var ws_cfg: Dictionary = _get_ctrl_cfg("weapon_strip")
	var ws_sc: float = clampf(float(ws_cfg.get("scale", 1.0)), 0.6, 1.6)
	var ws_alpha: float = clampf(float(ws_cfg.get("alpha", 0.90)), 0.25, 1.0)
	var ws_vis: bool = bool(ws_cfg.get("visible", true))
	var slot_w: float = 76.0 * s * ws_sc
	var slot_h: float = 38.0 * s * ws_sc
	var slot_gap: float = 6.0 * s * ws_sc
	var total_w: float = slot_w * 3.0 + slot_gap * 2.0
	var ws_c: Vector2 = _map_cfg_center(ws_cfg, Vector2(total_w * 0.5, slot_h * 0.5))
	var ws_rect: Rect2 = Rect2(ws_c - Vector2(total_w * 0.5, slot_h * 0.5), Vector2(total_w, slot_h))
	_buttons["weapon_strip"] = {
		"shape": "rect",
		"center": ws_c,
		"radius": slot_h * 0.5,
		"rect": ws_rect,
		"scale": ws_sc,
		"alpha": ws_alpha,
		"visible": ws_vis,
	}
	_control_rects["weapon_strip"] = ws_rect

	for idx in range(3):
		var sx_pos: float = ws_rect.position.x + float(idx) * (slot_w + slot_gap)
		var slot_rect: Rect2 = Rect2(Vector2(sx_pos, ws_rect.position.y), Vector2(slot_w, slot_h))
		var bid: String = "weapon_%d" % idx
		_buttons[bid] = {
			"shape": "rect",
			"center": slot_rect.get_center(),
			"radius": slot_h * 0.5,
			"rect": slot_rect,
			"icon": _slot_icons[idx],
			"label": str(SLOT_SHORT_LABELS[idx]),
			"scale": ws_sc,
			"alpha": ws_alpha,
			"visible": ws_vis,
		}
		_control_rects[bid] = slot_rect

	queue_redraw()


func _reg_cfg_circle(ctrl_id: String, base_radius: float, icon_name: String) -> void:
	var cfg: Dictionary = _get_ctrl_cfg(ctrl_id)
	var sc: float = clampf(float(cfg.get("scale", 1.0)), 0.6, 1.6)
	var alpha: float = clampf(float(cfg.get("alpha", 0.88)), 0.25, 1.0)
	var vis: bool = bool(cfg.get("visible", true))
	var rad: float = base_radius * sc
	var center: Vector2 = _map_cfg_center(cfg, Vector2(rad, rad))
	var rect: Rect2 = Rect2(center - Vector2(rad, rad), Vector2(rad * 2.0, rad * 2.0))
	_buttons[ctrl_id] = {
		"shape": "circle",
		"center": center,
		"radius": rad,
		"rect": rect,
		"icon": icon_name,
		"scale": sc,
		"alpha": alpha,
		"visible": vis,
	}
	_control_rects[ctrl_id] = rect


func _is_control_config_visible(ctrl_id: String) -> bool:
	if ctrl_id == "joystick":
		return _joystick_visible
	if not _buttons.has(ctrl_id):
		return false
	var b: Dictionary = _buttons[ctrl_id] as Dictionary
	return bool(b.get("visible", true))


func _is_control_currently_active(ctrl_id: String) -> bool:
	if not _is_control_config_visible(ctrl_id):
		return false
	if ctrl_id == "lean_left" or ctrl_id == "lean_right":
		var cs: Node = _get_campaign_state()
		if cs != null and "show_manual_lean_buttons" in cs and not bool(cs.get("show_manual_lean_buttons")):
			return false
	if ctrl_id == "revive":
		return _revive_visible
	if ctrl_id == "bandage":
		return _can_bandage or _bandage_active
	if ctrl_id == "fire_mode":
		return _weapon_id == GameConstants.WEAPON_AKM
	return true


# ==============================================================================
# MULTI-TOUCH & NON-EMULATED MOUSE INPUT (100% iOS DOUBLE-TOUCH IMMUNE)
# ==============================================================================

func _input(event: InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventMouseMotion) and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		_handle_screen_touch(event as InputEventScreenTouch)
		return
	if event is InputEventScreenDrag:
		_handle_screen_drag(event as InputEventScreenDrag)
		return
	if event is InputEventMouseButton or event is InputEventMouseMotion:
		_handle_mouse_input(event, false)


func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventMouseMotion) and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseButton or event is InputEventMouseMotion:
		_handle_mouse_input(event, true)


func _handle_mouse_input(event: InputEvent, from_gui: bool) -> void:
	var tree: SceneTree = get_tree()
	var blocked: bool = (not is_visible_in_tree()) or (tree != null and tree.paused) or (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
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
			if not mb.pressed and _mouse_active:
				_release_mouse_interaction()
			return
		if not _is_valid_point(mb.position):
			if not mb.pressed and _mouse_active:
				_release_mouse_interaction()
			return
		var pos: Vector2 = mb.position if from_gui else _to_local_pos(mb.position)
		if not _is_valid_point(pos):
			if not mb.pressed and _mouse_active:
				_release_mouse_interaction()
			return
		if mb.pressed:
			if _is_pos_in_excluded_rect(pos):
				return
			var hit_id: String = _hit_test_button(pos)
			if not hit_id.is_empty():
				_start_mouse_button(hit_id, pos)
				if from_gui:
					accept_event()
				else:
					_mark_viewport_handled()
				return
			if _joystick_visible and _joystick_finger == -1 and pos.distance_to(_joystick_home) <= _joystick_radius + BUTTON_HIT_SLOP * _ui_scale:
				_start_mouse_joystick(pos)
				if from_gui:
					accept_event()
				else:
					_mark_viewport_handled()
		elif _mouse_active:
			_release_mouse_interaction()
			if from_gui:
				accept_event()
			else:
				_mark_viewport_handled()
	elif event is InputEventMouseMotion and _mouse_active:
		if blocked:
			return
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if not _is_valid_point(mm.position):
			return
		var pos_m: Vector2 = mm.position if from_gui else _to_local_pos(mm.position)
		if not _is_valid_point(pos_m):
			return
		_drag_mouse_interaction(pos_m)
		if from_gui:
			accept_event()
		else:
			_mark_viewport_handled()


func _handle_screen_touch(ev: InputEventScreenTouch) -> void:
	var idx: int = ev.index
	if idx < 0 or idx > MAX_VALID_TOUCH_INDEX:
		return
	if not _is_valid_point(ev.position):
		if not ev.pressed and _touch_roles.has(idx):
			_release_touch_index(idx)
		return

	var tree: SceneTree = get_tree()
	if not is_visible_in_tree() or (tree != null and tree.paused):
		if not ev.pressed and _touch_roles.has(idx):
			_release_touch_index(idx)
		return

	var pos: Vector2 = _to_local_pos(ev.position)
	var vp: Vector2 = _get_effective_size()

	if ev.pressed:
		if pos.x < -8.0 or pos.y < -8.0 or pos.x > vp.x + 8.0 or pos.y > vp.y + 8.0:
			return
		if _touch_roles.has(idx):
			_release_touch_index(idx)
		if _is_pos_in_excluded_rect(pos):
			return
		if _touch_roles.size() >= MAX_ACTIVE_TOUCHES:
			return

		var hit_id: String = _hit_test_button(pos)
		if not hit_id.is_empty():
			_begin_touch_button(idx, hit_id, pos)
			_mark_viewport_handled()
			return

		# Fixed Virtual Joystick (capture only inside generous ring around _joystick_home)
		if _joystick_visible and _joystick_finger == -1 and pos.distance_to(_joystick_home) <= _joystick_radius * JOYSTICK_TOUCH_CAPTURE_MULT:
			_begin_touch_joystick(idx, pos)
			_mark_viewport_handled()
			return

		# Open Right Zone -> Smooth Camera Look Pad
		if pos.x >= vp.x * 0.5 and _look_finger == -1:
			_look_finger = idx
			_touch_roles[idx] = {"role": "look", "ctrl_id": "", "last_pos": pos, "sub_action": ""}
			_mark_viewport_handled()
	else:
		if _touch_roles.has(idx):
			_release_touch_index(idx)
			_mark_viewport_handled()


func _handle_screen_drag(ev: InputEventScreenDrag) -> void:
	var idx: int = ev.index
	if idx < 0 or idx > MAX_VALID_TOUCH_INDEX:
		return
	if not _touch_roles.has(idx):
		return
	if not _is_valid_point(ev.position) or not _is_valid_point(ev.relative):
		return

	var tree: SceneTree = get_tree()
	if not is_visible_in_tree() or (tree != null and tree.paused):
		_release_touch_index(idx)
		return

	var pos: Vector2 = _to_local_pos(ev.position)
	var info: Dictionary = _touch_roles[idx] as Dictionary
	var role: String = str(info.get("role", ""))

	if role == "joystick":
		_update_joystick_drag(pos)
		_mark_viewport_handled()
	elif role == "look" or role == "fire":
		var prev_pos: Vector2 = info.get("last_pos", pos) as Vector2
		var delta: Vector2 = pos - prev_pos
		info["last_pos"] = pos
		_touch_roles[idx] = info
		var norm_scale: float = 1280.0 / maxf(_layout_size.x, 320.0)
		var clamped_delta: Vector2 = (delta * norm_scale).limit_length(MAX_LOOK_DELTA_PX)
		if clamped_delta.length_squared() > 0.0001:
			_emit_bus(&"touch_look_delta", [clamped_delta])
		_mark_viewport_handled()


func _begin_touch_joystick(idx: int, pos: Vector2) -> void:
	_joystick_finger = idx
	_joystick_active = true
	_joystick_center = _joystick_home
	_joystick_knob_offset = Vector2.ZERO
	_joystick_vector = Vector2.ZERO
	_joystick_sprinting = false
	_joystick_sprint_progress = 0.0
	_touch_roles[idx] = {"role": "joystick", "ctrl_id": "joystick", "last_pos": pos, "sub_action": ""}
	_inc_button_press("joystick")
	_update_joystick_drag(pos)


func _update_joystick_drag(pos: Vector2) -> void:
	# Fixed joystick anchor (0.000px drift, preserving P1-1)
	_joystick_center = _joystick_home
	var raw: Vector2 = pos - _joystick_center
	var max_r: float = maxf(_joystick_radius, 1.0)
	var dist: float = raw.length()
	var ratio: float = clampf(dist / max_r, 0.0, 1.0)

	var move_vec: Vector2 = Vector2.ZERO
	if ratio >= JOYSTICK_DEADZONE:
		var scaled: float = (ratio - JOYSTICK_DEADZONE) / (1.0 - JOYSTICK_DEADZONE)
		move_vec = (raw / maxf(dist, 0.0001)) * clampf(scaled, 0.0, 1.0)

	# Elevated "XUNG KICH" sprint trigger zone with hysteresis (walking at joystick rim stays non-sprinting)
	var sprint_center: Vector2 = get_sprint_zone_center()
	var sprint_r: float = get_sprint_zone_radius()
	var enter_y: float = -max_r * GameConstants.SPRINT_ZONE_ENTER_Y_RATIO
	var exit_y: float = -max_r * GameConstants.SPRINT_ZONE_EXIT_Y_RATIO
	var max_x: float = max_r * GameConstants.SPRINT_ZONE_MAX_X_RATIO
	var in_sprint_corridor: bool = (raw.y <= enter_y and absf(raw.x) <= max_x)
	var in_sprint_badge: bool = pos.distance_to(sprint_center) <= sprint_r * SPRINT_ZONE_HIT_MULT

	if in_sprint_corridor or in_sprint_badge:
		_joystick_sprinting = true
	elif raw.y > exit_y or absf(raw.x) > max_r * 1.25:
		_joystick_sprinting = false

	if _joystick_sprinting:
		_joystick_sprint_progress = 1.0
	elif raw.y < -max_r * 0.55 and absf(raw.x) <= max_r * 1.25:
		var span: float = maxf(max_r * (GameConstants.SPRINT_ZONE_ENTER_Y_RATIO - 0.55), 1.0)
		_joystick_sprint_progress = clampf((-raw.y - max_r * 0.55) / span, 0.0, 0.96)
	else:
		_joystick_sprint_progress = 0.0

	_joystick_knob_offset = raw.limit_length(max_r)
	_joystick_vector = move_vec
	_emit_bus(&"touch_move_vector", [_joystick_vector, _joystick_sprinting])
	queue_redraw()


func _begin_touch_button(idx: int, ctrl_id: String, pos: Vector2) -> void:
	_inc_button_press(ctrl_id)
	match ctrl_id:
		"fire":
			_primary_fire_finger = idx
			_primary_fire_held = true
			_touch_roles[idx] = {"role": "fire", "ctrl_id": ctrl_id, "last_pos": pos, "sub_action": ""}
			_sync_fire_state()
		"fire_left":
			_left_fire_held = true
			_touch_roles[idx] = {"role": "fire_left", "ctrl_id": ctrl_id, "last_pos": pos, "sub_action": ""}
			_sync_fire_state()
		"ads":
			if _is_ads_hold_mode():
				_ads_hold_finger = idx
				_touch_roles[idx] = {"role": "ads_hold", "ctrl_id": ctrl_id, "last_pos": pos, "sub_action": ""}
				_sync_ads_hold_state()
			else:
				_touch_roles[idx] = {"role": "button", "ctrl_id": ctrl_id, "last_pos": pos, "sub_action": ""}
				_play_ui_click()
				_emit_bus(&"touch_ads_toggled")
		"lean_left":
			if _is_lean_hold_mode():
				_lean_left_hold_finger = idx
				_touch_roles[idx] = {"role": "lean_left_hold", "ctrl_id": ctrl_id, "last_pos": pos, "sub_action": ""}
				_play_ui_click()
				_sync_lean_hold_states()
			else:
				_touch_roles[idx] = {"role": "button", "ctrl_id": ctrl_id, "last_pos": pos, "sub_action": ""}
				_play_ui_click()
				_emit_bus(&"touch_lean_toggled", [-1])
		"lean_right":
			if _is_lean_hold_mode():
				_lean_right_hold_finger = idx
				_touch_roles[idx] = {"role": "lean_right_hold", "ctrl_id": ctrl_id, "last_pos": pos, "sub_action": ""}
				_play_ui_click()
				_sync_lean_hold_states()
			else:
				_touch_roles[idx] = {"role": "button", "ctrl_id": ctrl_id, "last_pos": pos, "sub_action": ""}
				_play_ui_click()
				_emit_bus(&"touch_lean_toggled", [1])
		"revive":
			_revive_held = true
			_touch_roles[idx] = {"role": "revive", "ctrl_id": ctrl_id, "last_pos": pos, "sub_action": ""}
			_emit_bus(&"touch_interact_state", [true])
		"grenade":
			var is_swap: bool = _is_point_in_grenade_swap(pos)
			_touch_roles[idx] = {"role": "button", "ctrl_id": ctrl_id, "last_pos": pos, "sub_action": "swap" if is_swap else "throw"}
			_play_ui_click()
			if is_swap:
				_emit_bus(&"touch_grenade_cycle_pressed")
			else:
				_emit_bus(&"touch_grenade_throw_pressed")
		_:
			_touch_roles[idx] = {"role": "button", "ctrl_id": ctrl_id, "last_pos": pos, "sub_action": ""}
			_trigger_instant_button(ctrl_id)
	queue_redraw()


func _release_touch_index(idx: int) -> void:
	if not _touch_roles.has(idx):
		return
	var info: Dictionary = _touch_roles[idx] as Dictionary
	_touch_roles.erase(idx)

	var role: String = str(info.get("role", ""))
	var ctrl_id: String = str(info.get("ctrl_id", ""))
	if not ctrl_id.is_empty():
		_dec_button_press(ctrl_id)

	match role:
		"joystick":
			if _joystick_finger == idx:
				_joystick_finger = -1
			_joystick_active = false
			_joystick_center = _joystick_home
			_joystick_knob_offset = Vector2.ZERO
			_joystick_vector = Vector2.ZERO
			_joystick_sprinting = false
			_joystick_sprint_progress = 0.0
			_emit_bus(&"touch_move_vector", [Vector2.ZERO, false])
		"look":
			if _look_finger == idx:
				_look_finger = -1
		"fire":
			if _primary_fire_finger == idx:
				_primary_fire_finger = -1
			_primary_fire_held = _has_active_touch_of_role("fire") or (_mouse_active and _mouse_role == "fire")
			_sync_fire_state()
		"fire_left":
			_left_fire_held = _has_active_touch_of_role("fire_left") or (_mouse_active and _mouse_role == "fire_left")
			_sync_fire_state()
		"ads_hold":
			if _ads_hold_finger == idx:
				_ads_hold_finger = -1
			_sync_ads_hold_state()
		"lean_left_hold":
			if _lean_left_hold_finger == idx:
				_lean_left_hold_finger = -1
			_sync_lean_hold_states()
		"lean_right_hold":
			if _lean_right_hold_finger == idx:
				_lean_right_hold_finger = -1
			_sync_lean_hold_states()
		"revive":
			_revive_held = _has_active_touch_of_role("revive") or (_mouse_active and _mouse_role == "revive")
			if not _revive_held:
				_emit_bus(&"touch_interact_state", [false])
		_:
			pass
	queue_redraw()


func _start_mouse_button(ctrl_id: String, pos: Vector2) -> void:
	if _mouse_active:
		_release_mouse_interaction()
	_mouse_active = true
	_mouse_ctrl_id = ctrl_id
	_mouse_last_pos = pos
	_inc_button_press(ctrl_id)

	match ctrl_id:
		"fire":
			_mouse_role = "fire"
			_primary_fire_held = true
			_sync_fire_state()
		"fire_left":
			_mouse_role = "fire_left"
			_left_fire_held = true
			_sync_fire_state()
		"ads":
			if _is_ads_hold_mode():
				_mouse_role = "ads_hold"
				_ads_hold_mouse = true
				_sync_ads_hold_state()
			else:
				_mouse_role = "button"
				_play_ui_click()
				_emit_bus(&"touch_ads_toggled")
		"lean_left":
			if _is_lean_hold_mode():
				_mouse_role = "lean_left_hold"
				_lean_left_hold_mouse = true
				_play_ui_click()
				_sync_lean_hold_states()
			else:
				_mouse_role = "button"
				_play_ui_click()
				_emit_bus(&"touch_lean_toggled", [-1])
		"lean_right":
			if _is_lean_hold_mode():
				_mouse_role = "lean_right_hold"
				_lean_right_hold_mouse = true
				_play_ui_click()
				_sync_lean_hold_states()
			else:
				_mouse_role = "button"
				_play_ui_click()
				_emit_bus(&"touch_lean_toggled", [1])
		"revive":
			_mouse_role = "revive"
			_revive_held = true
			_emit_bus(&"touch_interact_state", [true])
		"grenade":
			_mouse_role = "button"
			_play_ui_click()
			if _is_point_in_grenade_swap(pos):
				_emit_bus(&"touch_grenade_cycle_pressed")
			else:
				_emit_bus(&"touch_grenade_throw_pressed")
		_:
			_mouse_role = "button"
			_trigger_instant_button(ctrl_id)
	queue_redraw()


func _start_mouse_joystick(pos: Vector2) -> void:
	if _mouse_active:
		_release_mouse_interaction()
	_mouse_active = true
	_mouse_role = "joystick"
	_mouse_ctrl_id = "joystick"
	_mouse_last_pos = pos
	_inc_button_press("joystick")
	_joystick_active = true
	_joystick_center = _joystick_home
	_update_joystick_drag(pos)


func _drag_mouse_interaction(pos: Vector2) -> void:
	if _mouse_role == "joystick":
		_update_joystick_drag(pos)
	elif _mouse_role == "fire":
		var norm_scale: float = 1280.0 / maxf(_layout_size.x, 320.0)
		var delta: Vector2 = ((pos - _mouse_last_pos) * norm_scale).limit_length(MAX_LOOK_DELTA_PX)
		_mouse_last_pos = pos
		if delta.length_squared() > 0.0001:
			_emit_bus(&"touch_look_delta", [delta])


func _release_mouse_interaction() -> void:
	if not _mouse_active:
		return
	var role: String = _mouse_role
	var bid: String = _mouse_ctrl_id
	_mouse_active = false
	_mouse_role = ""
	_mouse_ctrl_id = ""
	if not bid.is_empty():
		_dec_button_press(bid)

	match role:
		"joystick":
			if _joystick_finger == -1:
				_joystick_active = false
				_joystick_center = _joystick_home
				_joystick_knob_offset = Vector2.ZERO
				_joystick_vector = Vector2.ZERO
				_joystick_sprinting = false
				_joystick_sprint_progress = 0.0
				_emit_bus(&"touch_move_vector", [Vector2.ZERO, false])
		"fire":
			_primary_fire_held = _has_active_touch_of_role("fire")
			_sync_fire_state()
		"fire_left":
			_left_fire_held = _has_active_touch_of_role("fire_left")
			_sync_fire_state()
		"ads_hold":
			_ads_hold_mouse = false
			_sync_ads_hold_state()
		"lean_left_hold":
			_lean_left_hold_mouse = false
			_sync_lean_hold_states()
		"lean_right_hold":
			_lean_right_hold_mouse = false
			_sync_lean_hold_states()
		"revive":
			_revive_held = _has_active_touch_of_role("revive")
			if not _revive_held:
				_emit_bus(&"touch_interact_state", [false])
		_:
			pass
	queue_redraw()


func _trigger_instant_button(ctrl_id: String) -> void:
	_play_ui_click()
	match ctrl_id:
		"reload":
			_emit_bus(&"touch_reload_pressed")
		"crouch":
			_emit_bus(&"touch_crouch_pressed")
		"prone":
			_emit_bus(&"touch_prone_pressed")
		"jump_vault":
			_emit_bus(&"touch_jump_vault_pressed")
		"fire_mode":
			_emit_bus(&"touch_fire_mode_pressed")
		"ping":
			_emit_bus(&"touch_ping_pressed")
		"bandage":
			_emit_bus(&"touch_bandage_pressed")
		"mortar":
			_emit_bus(&"touch_mortar_pressed")
		"inspect":
			_emit_bus(&"touch_inspect_pressed")
		"weapon_0":
			_active_weapon_slot = 0
			_emit_bus(&"touch_weapon_slot_pressed", [0])
		"weapon_1":
			_active_weapon_slot = 1
			_emit_bus(&"touch_weapon_slot_pressed", [1])
		"weapon_2":
			_active_weapon_slot = 2
			_emit_bus(&"touch_weapon_slot_pressed", [2])
		_:
			pass


func _hit_test_button(pos: Vector2) -> String:
	var slop: float = BUTTON_HIT_SLOP * _ui_scale
	for bid in _hit_order:
		if not _buttons.has(bid):
			continue
		var check_id: String = "weapon_strip" if bid.begins_with("weapon_") else bid
		if not _is_control_currently_active(check_id):
			continue
		var b: Dictionary = _buttons[bid] as Dictionary
		var shape: String = str(b.get("shape", "circle"))
		if shape == "circle":
			var center: Vector2 = b.get("center", Vector2.ZERO) as Vector2
			var rad: float = float(b.get("radius", 24.0)) + slop
			if pos.distance_squared_to(center) <= rad * rad:
				return bid
		else:
			var rect: Rect2 = b.get("rect", Rect2()) as Rect2
			if rect.grow(slop * 0.65).has_point(pos):
				return bid
	return ""


func _is_point_in_grenade_swap(pos: Vector2) -> bool:
	if not _buttons.has("grenade"):
		return false
	var b: Dictionary = _buttons["grenade"] as Dictionary
	var swap_rect: Rect2 = b.get("swap_rect", Rect2()) as Rect2
	return swap_rect.grow(4.0 * _ui_scale).has_point(pos)


func _is_ads_hold_mode() -> bool:
	var cs: Node = _get_campaign_state()
	if cs != null and "ads_hold_mode" in cs:
		return bool(cs.get("ads_hold_mode"))
	return false


func _is_lean_hold_mode() -> bool:
	var cs: Node = _get_campaign_state()
	if cs != null and "lean_hold_mode" in cs:
		return bool(cs.get("lean_hold_mode"))
	return false


func _sync_fire_state() -> void:
	var want_fire: bool = _primary_fire_held or _left_fire_held or _sim_fire_held
	if want_fire != _emitting_fire_state:
		_emitting_fire_state = want_fire
		_emit_bus(&"touch_fire_state", [want_fire])


func _sync_ads_hold_state() -> void:
	var want_ads: bool = _has_active_touch_of_role("ads_hold") or _ads_hold_mouse
	if want_ads != _emitting_ads_hold:
		_emitting_ads_hold = want_ads
		_emit_bus(&"touch_ads_state", [want_ads])


func _sync_lean_hold_states() -> void:
	var want_left: bool = _has_active_touch_of_role("lean_left_hold") or _lean_left_hold_mouse or _sim_lean_left_held
	if want_left != _emitting_lean_left_hold:
		_emitting_lean_left_hold = want_left
		_emit_bus(&"touch_lean_left_state", [want_left])
	var want_right: bool = _has_active_touch_of_role("lean_right_hold") or _lean_right_hold_mouse or _sim_lean_right_held
	if want_right != _emitting_lean_right_hold:
		_emitting_lean_right_hold = want_right
		_emit_bus(&"touch_lean_right_state", [want_right])


func _release_all_held_lean_inputs() -> void:
	var to_release: Array[int] = []
	for k_v in _touch_roles.keys():
		var k_i: int = int(k_v)
		var info_r: Dictionary = _touch_roles[k_i] as Dictionary
		var r_str: String = str(info_r.get("role", ""))
		if r_str == "lean_left_hold" or r_str == "lean_right_hold":
			to_release.append(k_i)
	for k_rel in to_release:
		_release_touch_index(k_rel)
	if _mouse_active and (_mouse_role == "lean_left_hold" or _mouse_role == "lean_right_hold"):
		_release_mouse_interaction()
	if _sim_lean_left_held or _sim_lean_right_held:
		_sim_lean_left_held = false
		_sim_lean_right_held = false
		_sync_lean_hold_states()
	_emit_bus(&"touch_lean_toggled", [0])


func _has_active_touch_of_role(target_role: String) -> bool:
	for k in _touch_roles.keys():
		var info: Dictionary = _touch_roles[k] as Dictionary
		if str(info.get("role", "")) == target_role:
			return true
	return false


func _inc_button_press(btn_id: String) -> void:
	var cur: int = int(_pressed_buttons.get(btn_id, 0))
	_pressed_buttons[btn_id] = cur + 1


func _dec_button_press(btn_id: String) -> void:
	var cur: int = int(_pressed_buttons.get(btn_id, 0))
	if cur <= 1:
		_pressed_buttons.erase(btn_id)
	else:
		_pressed_buttons[btn_id] = cur - 1


func _set_button_pressed_visual(btn_id: String, pressed: bool) -> void:
	if pressed:
		_pressed_buttons[btn_id] = 1
	else:
		_pressed_buttons.erase(btn_id)


func _is_button_pressed(btn_id: String) -> bool:
	return int(_pressed_buttons.get(btn_id, 0)) > 0


func _to_local_pos(screen_pos: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * screen_pos


func _is_valid_point(p: Vector2) -> bool:
	return is_finite(p.x) and is_finite(p.y)


func _mark_viewport_handled() -> void:
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.set_input_as_handled()


# ==============================================================================
# SINGLE-BATCH TACTICAL VECTOR RENDERING (ZERO EMOJI, ALPHA-CONFIG DRIVEN)
# ==============================================================================

func _col_a(c: Color, mult: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * clampf(mult, 0.0, 1.0))


func _draw() -> void:
	if _buttons.is_empty():
		_rebuild_layout()
	var s: float = _ui_scale
	var font: Font = ThemeDB.fallback_font
	var text_queue: Array[Dictionary] = []

	VectorIconDrawer.begin_batch()

	if _joystick_visible:
		_draw_virtual_joystick(s, font, text_queue)
	if _is_control_currently_active("fire"):
		_draw_primary_fire_button(s)
	if _is_control_currently_active("fire_left"):
		_draw_circle_action("fire_left", s, false, COL_FIRE_RING)
	if _is_control_currently_active("ads"):
		_draw_circle_action("ads", s, _is_ads, COL_BORDER_BRIGHT)
	if _is_control_currently_active("reload"):
		_draw_reload_button(s)
	if _is_control_currently_active("crouch"):
		var crouch_act: bool = (_current_stance == GameConstants.Stance.CROUCHING or _current_stance == GameConstants.Stance.SLIDING)
		_draw_circle_action("crouch", s, crouch_act, COL_BORDER_BRIGHT)
	if _is_control_currently_active("prone"):
		var prone_act: bool = (_current_stance == GameConstants.Stance.PRONE)
		_draw_circle_action("prone", s, prone_act, COL_BORDER_BRIGHT)
	if _is_control_currently_active("jump_vault"):
		_draw_circle_action("jump_vault", s, false, COL_BORDER_BRIGHT)
	if _is_control_currently_active("ping"):
		_draw_circle_action("ping", s, _ping_active, COL_CYAN)
	if _is_control_currently_active("mortar"):
		_draw_mortar_button(s)
	if _is_control_currently_active("lean_left"):
		_draw_circle_action("lean_left", s, _lean_ratio < -0.25, COL_BORDER_BRIGHT)
	if _is_control_currently_active("lean_right"):
		_draw_circle_action("lean_right", s, _lean_ratio > 0.25, COL_BORDER_BRIGHT)
	if _is_control_currently_active("inspect"):
		_draw_circle_action("inspect", s, false, COL_BORDER_BRIGHT)
	if _is_control_currently_active("grenade"):
		_draw_combined_grenade_pill(s, font, text_queue)
	if _is_control_currently_active("fire_mode"):
		_draw_fire_mode_pill(s, font, text_queue)
	if _is_control_currently_active("weapon_strip"):
		_draw_weapon_strip(s, font, text_queue)
	if _is_control_currently_active("bandage"):
		_draw_bandage_button(s, font, text_queue)
	if _is_control_currently_active("revive"):
		_draw_revive_hold_button(s, font, text_queue)

	VectorIconDrawer.flush_batch(self)

	if font != null:
		for item in text_queue:
			var pos: Vector2 = item.get("pos", Vector2.ZERO) as Vector2
			var txt: String = str(item.get("text", ""))
			var fsize: int = int(item.get("size", 11))
			var col: Color = item.get("color", COL_ICON_MAIN) as Color
			draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)


func _draw_virtual_joystick(s: float, font: Font, text_queue: Array[Dictionary]) -> void:
	var c: Vector2 = _joystick_center
	var outer_r: float = _joystick_radius
	var knob_r: float = _joystick_knob_radius
	var base_alpha: float = (0.92 if _joystick_active else 0.46) * _joystick_alpha

	VectorIconDrawer.batch_circle(c, outer_r, Color(0.06, 0.08, 0.09, 0.34 * base_alpha), 24)
	VectorIconDrawer.batch_arc(c, outer_r, 0.0, TAU, 24, Color(0.78, 0.82, 0.80, 0.44 * base_alpha), maxf(1.8 * s, 1.5))
	VectorIconDrawer.batch_arc(c, outer_r * 0.42, 0.0, TAU, 18, Color(0.75, 0.80, 0.78, 0.16 * base_alpha), 1.5)

	var tick_col: Color = Color(0.86, 0.90, 0.88, 0.36 * base_alpha)
	var t_in: float = outer_r * 0.78
	var t_out: float = outer_r * 0.92
	var tick_w: float = maxf(1.6 * s, 1.5)
	VectorIconDrawer.batch_line(c + Vector2(0.0, -t_in), c + Vector2(0.0, -t_out), tick_col, tick_w)
	VectorIconDrawer.batch_line(c + Vector2(0.0, t_in), c + Vector2(0.0, t_out), tick_col, tick_w)
	VectorIconDrawer.batch_line(c + Vector2(-t_in, 0.0), c + Vector2(-t_out, 0.0), tick_col, tick_w)
	VectorIconDrawer.batch_line(c + Vector2(t_in, 0.0), c + Vector2(t_out, 0.0), tick_col, tick_w)

	if _joystick_active:
		var sprint_c: Vector2 = get_sprint_zone_center()
		var sprint_r: float = get_sprint_zone_radius()
		var prog: float = 1.0 if _joystick_sprinting else _joystick_sprint_progress
		var pulse_wave: float = 0.5 + 0.5 * sin(_anim_time * 9.0)
		var pulse: float = (0.86 + 0.14 * pulse_wave) if _joystick_sprinting else 1.0
		var ring_col: Color = COL_AMBER if _joystick_sprinting else Color(0.94, 0.80, 0.40, lerpf(0.30, 0.76, prog))
		var arc_col: Color = Color(ring_col.r, ring_col.g, ring_col.b, ring_col.a * pulse * _joystick_alpha)
		VectorIconDrawer.batch_arc(c, outer_r + 3.0 * s, -PI * 0.72, -PI * 0.28, 16, arc_col, maxf((2.6 if _joystick_sprinting else 1.8) * s, 1.5))

		# Sleek vertical guide rail + progressive chevron ticks from outer ring up to elevated sprint zone
		var track_bot_y: float = c.y - outer_r - 5.0 * s
		var track_top_y: float = sprint_c.y + sprint_r + 4.0 * s
		if track_bot_y > track_top_y + 4.0 * s:
			var track_bg_col: Color = Color(0.84, 0.86, 0.82, 0.20 * _joystick_alpha)
			VectorIconDrawer.batch_line(Vector2(c.x, track_bot_y), Vector2(c.x, track_top_y), track_bg_col, maxf(1.6 * s, 1.5))
			if prog > 0.02:
				var fill_y: float = lerpf(track_bot_y, track_top_y, prog)
				var track_fill_col: Color = Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, lerpf(0.42, 0.94, prog) * pulse * _joystick_alpha)
				VectorIconDrawer.batch_line(Vector2(c.x, track_bot_y), Vector2(c.x, fill_y), track_fill_col, maxf(2.2 * s, 1.6))
			for ti in range(1, 4):
				var frac: float = float(ti) / 4.0
				var ty: float = lerpf(track_bot_y, track_top_y, frac)
				var lit: bool = _joystick_sprinting or prog >= frac
				var t_col: Color = Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, (0.88 if _joystick_sprinting else 0.72) * pulse * _joystick_alpha) if lit else Color(0.84, 0.88, 0.84, 0.26 * _joystick_alpha)
				var tw_half: float = (5.5 if lit else 4.0) * s
				var guide_chev: PackedVector2Array = PackedVector2Array([
					Vector2(c.x - tw_half, ty + 2.2 * s),
					Vector2(c.x, ty - 2.2 * s),
					Vector2(c.x + tw_half, ty + 2.2 * s),
				])
				VectorIconDrawer.batch_polyline(guide_chev, t_col, maxf(1.6 * s, 1.5))

		# Elevated circular "XUNG KICH" sprint target badge
		if _joystick_sprinting:
			var halo_r: float = sprint_r + (3.5 + 3.5 * pulse_wave) * s
			VectorIconDrawer.batch_arc(
				sprint_c,
				halo_r,
				0.0,
				TAU,
				22,
				Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, (0.58 - 0.22 * pulse_wave) * _joystick_alpha),
				maxf(2.2 * s, 1.6)
			)

		var badge_bg: Color = Color(0.36, 0.23, 0.05, 0.84 * _joystick_alpha) if _joystick_sprinting else Color(0.07, 0.09, 0.10, lerpf(0.46, 0.66, prog) * _joystick_alpha)
		var badge_ring: Color = Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.98 * pulse * _joystick_alpha) if _joystick_sprinting else Color(0.95, 0.84, 0.52, lerpf(0.44, 0.82, prog) * _joystick_alpha)
		VectorIconDrawer.batch_circle(sprint_c, sprint_r, badge_bg, 22)
		VectorIconDrawer.batch_arc(sprint_c, sprint_r, 0.0, TAU, 22, badge_ring, maxf((2.6 if _joystick_sprinting else 1.7) * s, 1.5))

		# Double upward chevron centered inside the elevated sprint badge
		var chev_w: float = sprint_r * 0.44
		var chev_h: float = sprint_r * 0.26
		var stroke_w: float = maxf((2.4 if _joystick_sprinting else 1.7) * s, 1.5)
		var chev_col: Color = Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.98 * pulse * _joystick_alpha) if _joystick_sprinting else Color(0.96, 0.88, 0.66, lerpf(0.56, 0.90, prog) * _joystick_alpha)
		var top_chev: PackedVector2Array = PackedVector2Array([
			sprint_c + Vector2(-chev_w, -1.5 * s),
			sprint_c + Vector2(0.0, -1.5 * s - chev_h),
			sprint_c + Vector2(chev_w, -1.5 * s),
		])
		var bot_chev: PackedVector2Array = PackedVector2Array([
			sprint_c + Vector2(-chev_w * 0.88, 5.5 * s),
			sprint_c + Vector2(0.0, 5.5 * s - chev_h * 0.92),
			sprint_c + Vector2(chev_w * 0.88, 5.5 * s),
		])
		VectorIconDrawer.batch_polyline(top_chev, chev_col, stroke_w)
		VectorIconDrawer.batch_polyline(bot_chev, chev_col, maxf(stroke_w * 0.88, 1.5))

		if font != null:
			var fsize: int = maxi(9, int(round(10.5 * s)))
			var txt: String = "XUNG KÍCH"
			var tw: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize).x
			var pill_w: float = tw + 14.0 * s
			var pill_h: float = maxf(float(fsize) + 6.0 * s, 16.0 * s)
			var pill_top: float = maxf(sprint_c.y - sprint_r - pill_h - 4.0 * s, 4.0 * s)
			var pill_rect: Rect2 = Rect2(sprint_c.x - pill_w * 0.5, pill_top, pill_w, pill_h)
			var pill_bg: Color = Color(0.04, 0.06, 0.07, (0.78 if _joystick_sprinting else 0.68) * _joystick_alpha)
			var pill_bd: Color = Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.90 * pulse * _joystick_alpha) if _joystick_sprinting else Color(0.95, 0.84, 0.52, lerpf(0.36, 0.72, prog) * _joystick_alpha)
			VectorIconDrawer.batch_pill(pill_rect, pill_bg, pill_bd, maxf((1.6 if _joystick_sprinting else 1.2) * s, 1.5), 6)

			var lbl_col: Color = Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.98 * pulse * _joystick_alpha) if _joystick_sprinting else Color(0.96, 0.88, 0.64, lerpf(0.76, 0.94, prog) * _joystick_alpha)
			var shadow_col: Color = Color(0.02, 0.03, 0.03, 0.85 * _joystick_alpha)
			var lbl_x: float = sprint_c.x - tw * 0.5
			var lbl_y: float = pill_rect.position.y + pill_h * 0.73
			text_queue.append({
				"pos": Vector2(lbl_x + 1.0, lbl_y + 1.0),
				"text": txt,
				"size": fsize,
				"color": shadow_col,
			})
			text_queue.append({
				"pos": Vector2(lbl_x, lbl_y),
				"text": txt,
				"size": fsize,
				"color": lbl_col,
			})

	var knob_pos: Vector2 = c + _joystick_knob_offset
	var knob_fill: Color = Color(0.24, 0.20, 0.10, 0.82 * _joystick_alpha) if _joystick_sprinting else Color(0.14, 0.17, 0.19, (0.76 * base_alpha + 0.14) * _joystick_alpha)
	var knob_border: Color = _col_a(COL_AMBER, _joystick_alpha) if _joystick_sprinting else Color(0.92, 0.94, 0.90, clampf(0.78 * base_alpha + 0.16, 0.2, 1.0))
	VectorIconDrawer.batch_circle(knob_pos, knob_r, knob_fill, 22)
	VectorIconDrawer.batch_arc(knob_pos, knob_r, 0.0, TAU, 22, knob_border, maxf(2.1 * s, 1.5))
	VectorIconDrawer.batch_circle(knob_pos, knob_r * 0.26, Color(knob_border.r, knob_border.g, knob_border.b, knob_border.a * 0.65), 12)


func _draw_primary_fire_button(s: float) -> void:
	var b: Dictionary = _buttons["fire"] as Dictionary
	var c: Vector2 = b.get("center", Vector2.ZERO) as Vector2
	var r: float = float(b.get("radius", 42.0))
	var al: float = float(b.get("alpha", 0.92))
	var pressed: bool = _primary_fire_held or _sim_fire_held or _is_button_pressed("fire")

	var bg: Color = _col_a(COL_FIRE_PRESSED_BG if pressed else COL_FIRE_BG, al)
	var ring: Color = _col_a(COL_FIRE_RING_HOT if pressed else COL_FIRE_RING, al)
	var icon_col: Color = _col_a(COL_FIRE_RING_HOT if pressed else COL_ICON_MAIN, al)

	if pressed:
		VectorIconDrawer.batch_circle(c, r + 5.0 * s, Color(1.0, 0.52, 0.12, 0.24 * al), 22)

	VectorIconDrawer.batch_circle(c, r, bg, 22)
	VectorIconDrawer.batch_arc(c, r, 0.0, TAU, 22, ring, maxf((3.2 if pressed else 2.4) * s, 1.8))
	VectorIconDrawer.batch_arc(c, r - 5.0 * s, 0.0, TAU, 22, Color(ring.r, ring.g, ring.b, ring.a * 0.34), 1.5)
	VectorIconDrawer.draw_icon(self, "fire", c, r * 1.06, icon_col, maxf(2.1 * s, 1.5))


func _draw_circle_action(ctrl_id: String, s: float, is_active: bool, active_ring: Color) -> void:
	var b: Dictionary = _buttons[ctrl_id] as Dictionary
	var c: Vector2 = b.get("center", Vector2.ZERO) as Vector2
	var r: float = float(b.get("radius", 26.0))
	var al: float = float(b.get("alpha", 0.88))
	var icon_name: String = str(b.get("icon", ""))
	var pressed: bool = _is_button_pressed(ctrl_id) or (ctrl_id == "fire_left" and _left_fire_held)

	var bg: Color = COL_GLASS_BG
	var border: Color = COL_BORDER_METAL
	var icon_col: Color = COL_ICON_MAIN
	if pressed:
		bg = COL_GLASS_PRESSED
		border = active_ring
		icon_col = active_ring
	elif is_active:
		bg = COL_GLASS_ACTIVE
		border = active_ring
		icon_col = active_ring

	if is_active or pressed:
		VectorIconDrawer.batch_circle(c, r + 3.0 * s, Color(active_ring.r, active_ring.g, active_ring.b, 0.18 * al), 20)

	VectorIconDrawer.batch_circle(c, r, _col_a(bg, al), 20)
	VectorIconDrawer.batch_arc(c, r, 0.0, TAU, 20, _col_a(border, al), maxf((2.4 if (is_active or pressed) else 1.7) * s, 1.5))
	VectorIconDrawer.draw_icon(self, icon_name, c, r * 1.04, _col_a(icon_col, al), maxf(1.9 * s, 1.5))


func _draw_reload_button(s: float) -> void:
	var b: Dictionary = _buttons["reload"] as Dictionary
	var c: Vector2 = b.get("center", Vector2.ZERO) as Vector2
	var r: float = float(b.get("radius", 26.0))
	var al: float = float(b.get("alpha", 0.88))
	var pressed: bool = _is_button_pressed("reload")

	var bg: Color = COL_GLASS_PRESSED if pressed else (COL_GLASS_ACTIVE if _reloading else COL_GLASS_BG)
	var border: Color = COL_BORDER_BRIGHT if pressed else COL_BORDER_METAL
	VectorIconDrawer.batch_circle(c, r, _col_a(bg, al), 20)
	VectorIconDrawer.batch_arc(c, r, 0.0, TAU, 20, _col_a(border, al), maxf(1.7 * s, 1.5))

	if _reloading and _reload_duration > 0.01:
		var ratio: float = clampf(_reload_elapsed / _reload_duration, 0.0, 1.0)
		VectorIconDrawer.batch_arc(c, r - 2.4 * s, -PI * 0.5, -PI * 0.5 + TAU * ratio, 20, _col_a(COL_AMBER, al), maxf(2.8 * s, 1.8))

	var icon_col: Color = COL_AMBER if (_reloading or pressed) else COL_ICON_MAIN
	VectorIconDrawer.draw_icon(self, "reload", c, r * 1.04, _col_a(icon_col, al), maxf(1.9 * s, 1.5))


func _draw_mortar_button(s: float) -> void:
	var b: Dictionary = _buttons["mortar"] as Dictionary
	var c: Vector2 = b.get("center", Vector2.ZERO) as Vector2
	var r: float = float(b.get("radius", 27.0))
	var al: float = float(b.get("alpha", 0.85))
	var pressed: bool = _is_button_pressed("mortar")
	var ready: bool = _mortar_ready_ratio >= 0.999

	var bg: Color = COL_GLASS_PRESSED if pressed else (COL_GLASS_ACTIVE if _mortar_active else COL_GLASS_BG)
	VectorIconDrawer.batch_circle(c, r, _col_a(bg, al), 20)
	VectorIconDrawer.batch_arc(c, r, 0.0, TAU, 20, _col_a(COL_TRACK_BG, al), maxf(2.6 * s, 1.7))

	var prog_col: Color = COL_AMBER
	if _mortar_active:
		var pulse: float = 0.78 + 0.22 * sin(_anim_time * 7.5)
		prog_col = Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, pulse)
	elif ready:
		prog_col = COL_EMERALD

	if _mortar_ready_ratio > 0.01:
		VectorIconDrawer.batch_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * clampf(_mortar_ready_ratio, 0.0, 1.0), 20, _col_a(prog_col, al), maxf(2.8 * s, 1.9))

	var icon_col: Color = COL_AMBER if _mortar_active else (COL_ICON_MAIN if ready else COL_ICON_DIM)
	VectorIconDrawer.draw_icon(self, "mortar", c, r * 1.04, _col_a(icon_col, al), maxf(1.9 * s, 1.5))


func _draw_combined_grenade_pill(s: float, font: Font, text_queue: Array[Dictionary]) -> void:
	var b: Dictionary = _buttons["grenade"] as Dictionary
	var rect: Rect2 = b.get("rect", Rect2()) as Rect2
	var swap_rect: Rect2 = b.get("swap_rect", Rect2()) as Rect2
	var sc: float = float(b.get("scale", 1.0))
	var al: float = float(b.get("alpha", 0.88))
	var pressed: bool = _is_button_pressed("grenade")

	var is_smoke: bool = (_selected_grenade == GameConstants.GrenadeType.SMOKE)
	var icon_key: String = "smoke" if is_smoke else "frag"
	var type_lbl: String = "KHÓI" if is_smoke else "F1"
	var cur_count: int = _smoke_count if is_smoke else _frag_count
	var available: bool = cur_count > 0

	var bg: Color = COL_GLASS_PRESSED if pressed else COL_GLASS_BG
	var border: Color = COL_BORDER_BRIGHT if pressed else (COL_BORDER_METAL if available else Color(0.50, 0.52, 0.52, 0.30))
	var icon_col: Color = COL_ICON_MAIN if available else COL_ICON_DIM

	VectorIconDrawer.batch_pill(rect, _col_a(bg, al), _col_a(border, al), maxf(1.7 * s, 1.5), 8)

	# Divider between main throw zone and right swap sub-zone
	var div_x: float = swap_rect.position.x
	VectorIconDrawer.batch_line(
		Vector2(div_x, rect.position.y + 5.0 * s * sc),
		Vector2(div_x, rect.end.y - 5.0 * s * sc),
		Color(0.80, 0.84, 0.80, 0.34 * al),
		1.5
	)

	# Main throw zone: Icon + F1/KHOI + remaining count
	var icon_c: Vector2 = Vector2(rect.position.x + (div_x - rect.position.x) * 0.32, rect.get_center().y)
	VectorIconDrawer.draw_icon(self, icon_key, icon_c, rect.size.y * 0.64, _col_a(icon_col, al), maxf(1.7 * s, 1.5))

	if font != null:
		var fs_cnt: int = maxi(10, int(round(13.0 * s * sc)))
		var fs_sub: int = maxi(8, int(round(8.5 * s * sc)))
		var cnt_txt: String = str(maxi(0, cur_count))
		var cnt_col: Color = _col_a(COL_AMBER if (pressed and available) else (COL_ICON_MAIN if available else Color(0.90, 0.34, 0.30, 0.80)), al)
		var main_tx: float = rect.position.x + (div_x - rect.position.x) * 0.62
		text_queue.append({
			"pos": Vector2(main_tx, rect.position.y + rect.size.y * 0.48),
			"text": cnt_txt,
			"size": fs_cnt,
			"color": cnt_col,
		})
		text_queue.append({
			"pos": Vector2(main_tx - 3.0 * s, rect.position.y + rect.size.y * 0.82),
			"text": type_lbl,
			"size": fs_sub,
			"color": _col_a(COL_AMBER if is_smoke else COL_ICON_DIM, al),
		})

		# Swap sub-zone label ("DOI")
		var sw_txt: String = "ĐỔI"
		var sw_tw: float = font.get_string_size(sw_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fs_sub).x
		text_queue.append({
			"pos": Vector2(swap_rect.get_center().x - sw_tw * 0.5, swap_rect.get_center().y + 3.5 * s * sc),
			"text": sw_txt,
			"size": fs_sub,
			"color": _col_a(COL_BORDER_BRIGHT, al),
		})


func _draw_fire_mode_pill(s: float, font: Font, text_queue: Array[Dictionary]) -> void:
	var b: Dictionary = _buttons["fire_mode"] as Dictionary
	var rect: Rect2 = b.get("rect", Rect2()) as Rect2
	var sc: float = float(b.get("scale", 1.0))
	var al: float = float(b.get("alpha", 0.85))
	var pressed: bool = _is_button_pressed("fire_mode")
	var is_auto: bool = (_fire_mode == GameConstants.FireMode.AUTO)

	var bg: Color = COL_GLASS_PRESSED if pressed else COL_GLASS_BG
	var border: Color = COL_BORDER_BRIGHT if (pressed or is_auto) else COL_BORDER_METAL
	var accent: Color = COL_AMBER if is_auto else COL_ICON_MAIN

	VectorIconDrawer.batch_pill(rect, _col_a(bg, al), _col_a(border, al), maxf(1.6 * s, 1.5), 7)
	var icon_key: String = "fire_mode" if is_auto else "fire_mode_semi"
	var icon_c: Vector2 = Vector2(rect.position.x + rect.size.y * 0.58, rect.get_center().y)
	VectorIconDrawer.draw_icon(self, icon_key, icon_c, rect.size.y * 0.62, _col_a(accent, al), 1.5)

	if font != null:
		var lbl: String = "AUTO" if is_auto else "SEMI"
		var fs: int = maxi(9, int(round(10.5 * s * sc)))
		var tw: float = font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		text_queue.append({
			"pos": Vector2(rect.end.x - tw - 10.0 * s * sc, rect.get_center().y + 4.0 * s * sc),
			"text": lbl,
			"size": fs,
			"color": _col_a(accent, al),
		})


func _draw_bandage_button(s: float, font: Font, text_queue: Array[Dictionary]) -> void:
	var b: Dictionary = _buttons["bandage"] as Dictionary
	var c: Vector2 = b.get("center", Vector2.ZERO) as Vector2
	var r: float = float(b.get("radius", 28.0))
	var al: float = float(b.get("alpha", 0.88))
	var pulse: float = 0.5 + 0.5 * sin(_anim_time * 6.5)

	var ring_col: Color = COL_EMERALD if _bandage_active else COL_AMBER
	VectorIconDrawer.batch_arc(c, r + (3.0 + 4.5 * pulse) * s, 0.0, TAU, 20, Color(ring_col.r, ring_col.g, ring_col.b, 0.50 * al * (1.0 - pulse * 0.4)), maxf(2.0 * s, 1.5))
	VectorIconDrawer.batch_circle(c, r, _col_a(Color(0.18, 0.12, 0.04, 0.78) if not _bandage_active else Color(0.06, 0.20, 0.12, 0.82), al), 20)
	VectorIconDrawer.batch_arc(c, r, 0.0, TAU, 20, _col_a(ring_col, al), maxf(2.4 * s, 1.6))

	if _bandage_active and _bandage_progress > 0.005:
		VectorIconDrawer.batch_arc(c, r - 3.0 * s, -PI * 0.5, -PI * 0.5 + TAU * clampf(_bandage_progress, 0.0, 1.0), 20, _col_a(COL_EMERALD, al), maxf(3.2 * s, 2.0))

	VectorIconDrawer.draw_icon(self, "bandage", c, r * 1.04, _col_a(ring_col, al), maxf(1.9 * s, 1.5))

	if font != null:
		var lbl: String = "BĂNG BÓ"
		var fs: int = maxi(8, int(round(9.5 * s)))
		var tw: float = font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
		text_queue.append({
			"pos": Vector2(c.x - tw * 0.5, c.y + r + 12.0 * s),
			"text": lbl,
			"size": fs,
			"color": _col_a(ring_col, al),
		})


func _draw_weapon_strip(s: float, font: Font, text_queue: Array[Dictionary]) -> void:
	for idx in range(3):
		var bid: String = "weapon_%d" % idx
		if not _buttons.has(bid):
			continue
		var b: Dictionary = _buttons[bid] as Dictionary
		var rect: Rect2 = b.get("rect", Rect2()) as Rect2
		var sc: float = float(b.get("scale", 1.0))
		var al: float = float(b.get("alpha", 0.90))
		var active: bool = (_active_weapon_slot == idx)
		var pressed: bool = _is_button_pressed(bid)
		var icon_name: String = _slot_icons[idx]

		var bg: Color = COL_GLASS_ACTIVE if active else (COL_GLASS_PRESSED if pressed else COL_GLASS_BG)
		var border: Color = COL_BORDER_BRIGHT if (active or pressed) else COL_BORDER_METAL
		var icon_col: Color = COL_ICON_MAIN if (active or pressed) else Color(0.82, 0.85, 0.82, 0.72)

		VectorIconDrawer.batch_rect_filled(rect, _col_a(bg, al))
		VectorIconDrawer.batch_rect_outline(rect, _col_a(border, al), maxf((1.9 if active else 1.4) * s, 1.5))

		if active:
			var bar: Rect2 = Rect2(rect.position.x + 2.5 * s, rect.end.y - 3.0 * s, rect.size.x - 5.0 * s, 2.5 * s)
			VectorIconDrawer.batch_rect_filled(bar, _col_a(COL_AMBER, al))

		var icon_c: Vector2 = Vector2(rect.get_center().x, rect.position.y + rect.size.y * 0.58)
		VectorIconDrawer.draw_icon(self, icon_name, icon_c, minf(rect.size.x * 0.66, rect.size.y * 0.92), _col_a(icon_col, al), maxf(1.6 * s, 1.5))

		if font != null:
			var fsize: int = maxi(8, int(round(9.0 * s * sc)))
			var num_col: Color = _col_a(COL_AMBER if active else Color(0.76, 0.80, 0.78, 0.72), al)
			var tag: String = str(SLOT_SHORT_LABELS[idx])
			text_queue.append({
				"pos": Vector2(rect.position.x + 4.5 * s * sc, rect.position.y + 10.5 * s * sc),
				"text": tag,
				"size": fsize,
				"color": num_col,
			})


func _draw_revive_hold_button(s: float, font: Font, text_queue: Array[Dictionary]) -> void:
	var b: Dictionary = _buttons["revive"] as Dictionary
	var c: Vector2 = b.get("center", Vector2.ZERO) as Vector2
	var r: float = float(b.get("radius", 38.0))
	var al: float = float(b.get("alpha", 0.95))
	var pulse: float = 0.5 + 0.5 * sin(_anim_time * 6.5)

	var outer_pulse_r: float = r + (4.0 + 6.5 * pulse) * s
	var pulse_col: Color = COL_AMBER if _revive_is_dragging else COL_EMERALD
	VectorIconDrawer.batch_arc(c, outer_pulse_r, 0.0, TAU, 22, Color(pulse_col.r, pulse_col.g, pulse_col.b, 0.55 * al * (1.0 - pulse * 0.45)), maxf(2.2 * s, 1.6))

	var bg: Color = Color(0.10, 0.24, 0.16, 0.82) if _revive_held else Color(0.07, 0.15, 0.12, 0.74)
	VectorIconDrawer.batch_circle(c, r, _col_a(bg, al), 22)
	VectorIconDrawer.batch_arc(c, r, 0.0, TAU, 22, _col_a(COL_TRACK_BG, al), maxf(3.8 * s, 2.0))

	if _revive_progress > 0.005:
		VectorIconDrawer.batch_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * clampf(_revive_progress, 0.0, 1.0), 22, _col_a(COL_AMBER if _revive_progress < 0.99 else COL_EMERALD, al), maxf(4.0 * s, 2.2))

	VectorIconDrawer.draw_icon(self, "revive", c, r * 1.0, _col_a(COL_EMERALD if not _revive_is_dragging else COL_AMBER, al), maxf(2.1 * s, 1.5))

	if font != null:
		var fsize: int = maxi(10, int(round(11.5 * s)))
		var caption: String = "ĐANG KÉO & CỨU" if _revive_is_dragging else "GIỮ: KÉO & CỨU"
		if not _revive_callsign.is_empty():
			caption = "%s (%s)" % [caption, _revive_callsign]
		var tsize: Vector2 = font.get_string_size(caption, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
		var pill_w: float = tsize.x + 16.0 * s
		var pill_h: float = 20.0 * s
		var pill_rect: Rect2 = Rect2(c.x - pill_w * 0.5, c.y + r + 7.0 * s, pill_w, pill_h)
		VectorIconDrawer.batch_rect_filled(pill_rect, Color(0.05, 0.08, 0.08, 0.76 * al))
		VectorIconDrawer.batch_rect_outline(pill_rect, Color(pulse_col.r, pulse_col.g, pulse_col.b, 0.65 * al), 1.5)
		text_queue.append({
			"pos": Vector2(c.x - tsize.x * 0.5, pill_rect.position.y + pill_h * 0.72),
			"text": caption,
			"size": fsize,
			"color": _col_a(COL_ICON_MAIN, al),
		})


# ==============================================================================
# EVENTBUS & AUTOLOAD BRIDGE (CLEAN DISCONNECT ON _exit_tree)
# ==============================================================================

func _get_event_bus() -> Node:
	if not is_instance_valid(_cached_eb) and is_inside_tree():
		_cached_eb = get_node_or_null("/root/EventBus")
	return _cached_eb


func _get_campaign_state() -> Node:
	if not is_instance_valid(_cached_state) and is_inside_tree():
		_cached_state = get_node_or_null("/root/CampaignState")
	return _cached_state


func _play_ui_click() -> void:
	if not is_inside_tree():
		return
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_ui_click"):
		am.call("play_ui_click")


func _emit_bus(signal_name: StringName, args: Array = []) -> void:
	var bus: Node = _get_event_bus()
	if bus == null or not bus.has_signal(signal_name):
		return
	match args.size():
		0:
			bus.emit_signal(signal_name)
		1:
			bus.emit_signal(signal_name, args[0])
		2:
			bus.emit_signal(signal_name, args[0], args[1])
		_:
			var call_args: Array = [signal_name]
			call_args.append_array(args)
			bus.callv("emit_signal", call_args)


func _sync_initial_campaign_state() -> void:
	var cs: Node = _get_campaign_state()
	if cs == null:
		return
	if "show_touch_controls" in cs:
		_last_campaign_touch_pref = bool(cs.get("show_touch_controls"))
		visible = _last_campaign_touch_pref
	if "show_manual_lean_buttons" in cs:
		_last_manual_lean_pref = bool(cs.get("show_manual_lean_buttons"))
	if "selected_primary_weapon" in cs:
		var p_id: String = str(cs.get("selected_primary_weapon"))
		if VectorIconDrawer.has_icon(p_id):
			_slot_icons[0] = p_id
			_weapon_id = p_id
	if "selected_secondary_weapon" in cs:
		var s_id: String = str(cs.get("selected_secondary_weapon"))
		if VectorIconDrawer.has_icon(s_id):
			_slot_icons[1] = s_id


func _get_signal_pairs() -> Array:
	return [
		["gadget_counts_changed", _on_gadget_counts_changed],
		["drag_revive_prompt_changed", _on_drag_revive_prompt_changed],
		["weapon_ads_changed", _on_weapon_ads_changed],
		["weapon_changed", _on_weapon_changed],
		["weapon_reload_started", _on_weapon_reload_started],
		["weapon_reload_finished", _on_weapon_reload_finished],
		["weapon_fire_mode_changed", _on_weapon_fire_mode_changed],
		["weapon_grenade_selected", _on_weapon_grenade_selected],
		["mortar_designator_toggled", _on_mortar_designator_toggled],
		["player_stance_changed", _on_player_stance_changed],
		["player_lean_changed", _on_player_lean_changed],
		["player_bandage_changed", _on_player_bandage_changed],
		["tactical_ping_issued", _on_tactical_ping_issued],
		["tactical_ping_cleared", _on_tactical_ping_cleared],
		["hud_layout_changed", _on_hud_layout_changed],
	]


func _connect_event_bus() -> void:
	if _signals_connected:
		return
	var bus: Node = _get_event_bus()
	if bus == null:
		return
	for pair_item in _get_signal_pairs():
		var pair: Array = pair_item as Array
		var sig_name: String = str(pair[0])
		var cb: Callable = pair[1] as Callable
		if bus.has_signal(sig_name) and not bus.is_connected(sig_name, cb):
			bus.connect(sig_name, cb)
	_signals_connected = true


func _disconnect_event_bus() -> void:
	if not _signals_connected:
		return
	var bus: Node = _get_event_bus()
	if bus != null and is_instance_valid(bus):
		for pair_item in _get_signal_pairs():
			var pair: Array = pair_item as Array
			var sig_name: String = str(pair[0])
			var cb: Callable = pair[1] as Callable
			if bus.has_signal(sig_name) and bus.is_connected(sig_name, cb):
				bus.disconnect(sig_name, cb)
	_signals_connected = false


func _on_hud_layout_changed() -> void:
	apply_hud_layout()


func _on_gadget_counts_changed(frags: int, smokes: int, mortar_ready_ratio: float) -> void:
	_frag_count = maxi(0, frags)
	_smoke_count = maxi(0, smokes)
	_mortar_ready_ratio = clampf(mortar_ready_ratio, 0.0, 1.0)
	queue_redraw()


func _on_drag_revive_prompt_changed(
	is_vis: bool,
	target_callsign: String,
	progress: float,
	is_dragging: bool
) -> void:
	_revive_visible = is_vis
	_revive_callsign = target_callsign
	_revive_progress = clampf(progress, 0.0, 1.0)
	_revive_is_dragging = is_dragging
	if not is_vis and _revive_held:
		_revive_held = false
		_pressed_buttons.erase("revive")
		_emit_bus(&"touch_interact_state", [false])
	queue_redraw()


func _on_weapon_ads_changed(is_ads: bool, _weapon_id: String) -> void:
	_is_ads = is_ads
	queue_redraw()


func _on_weapon_changed(
	weapon_id: String,
	_weapon_name: String,
	_mag_ammo: int,
	_mag_size: int,
	_reserve_ammo: int
) -> void:
	var wid: String = weapon_id.to_lower()
	_weapon_id = wid
	if wid == GameConstants.WEAPON_AKM or wid == GameConstants.WEAPON_RPD:
		_slot_icons[0] = wid
		_active_weapon_slot = 0
	elif wid == GameConstants.WEAPON_B41 or wid == GameConstants.WEAPON_M79:
		_slot_icons[1] = wid
		_active_weapon_slot = 1
	elif wid == GameConstants.WEAPON_K54:
		_slot_icons[2] = wid
		_active_weapon_slot = 2
	_reloading = false
	_reload_elapsed = 0.0
	queue_redraw()


func _on_weapon_reload_started(_weapon_id: String, duration: float) -> void:
	_reloading = true
	_reload_elapsed = 0.0
	_reload_duration = maxf(duration, 0.1)
	queue_redraw()


func _on_weapon_reload_finished(_weapon_id: String) -> void:
	_reloading = false
	_reload_elapsed = 0.0
	queue_redraw()


func _on_weapon_fire_mode_changed(_weapon_id: String, fire_mode: int) -> void:
	_fire_mode = fire_mode
	queue_redraw()


func _on_weapon_grenade_selected(grenade_type: int) -> void:
	_selected_grenade = grenade_type
	queue_redraw()


func _on_mortar_designator_toggled(active: bool) -> void:
	_mortar_active = active
	queue_redraw()


func _on_player_stance_changed(new_stance: int, _is_mounted: bool) -> void:
	_current_stance = new_stance
	queue_redraw()


func _on_player_lean_changed(lean_ratio: float) -> void:
	_lean_ratio = clampf(lean_ratio, -1.0, 1.0)
	queue_redraw()


func _on_player_bandage_changed(active: bool, progress: float, can_bandage: bool) -> void:
	_bandage_active = active
	_bandage_progress = clampf(progress, 0.0, 1.0)
	_can_bandage = can_bandage
	queue_redraw()


func _on_tactical_ping_issued(_world_pos: Vector3, _target_node: Node, _ping_kind: String) -> void:
	_ping_active = true
	_ping_timer = GameConstants.PING_DURATION
	queue_redraw()


func _on_tactical_ping_cleared() -> void:
	_ping_active = false
	_ping_timer = 0.0
	queue_redraw()
