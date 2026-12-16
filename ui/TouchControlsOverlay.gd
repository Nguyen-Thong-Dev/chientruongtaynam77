class_name TouchControlsOverlay
extends Control

# AAA Mobile Touch FPS Controls Overlay for Chien Truong Tay Nam 77-79.
# Responsive iPhone 19.5:9 Dynamic Island / Notch Safe-Area aware + 16:9 desktop/tablet.
# Zero Unicode emojis -- 100% crisp CanvasItem glass circles + VectorIconDrawer icons.

const MIN_SAFE_PAD_X: float = 28.0
const MIN_SAFE_PAD_Y: float = 18.0
const MIN_SAFE_PAD_BOTTOM: float = 22.0

const JOYSTICK_DEADZONE: float = 0.08
const SPRINT_LOCK_RATIO: float = 0.88
const SPRINT_UNLOCK_RATIO: float = 0.60
const MAX_ACTIVE_TOUCHES: int = 10
const MAX_VALID_TOUCH_INDEX: int = 64
const MAX_LOOK_DELTA_PX: float = 240.0
const BUTTON_HIT_SLOP: float = 6.0

# Battlefield-inspired tactical military glass palette
const COL_GLASS_BG: Color = Color(0.07, 0.09, 0.10, 0.50)
const COL_GLASS_PRESSED: Color = Color(0.18, 0.22, 0.24, 0.76)
const COL_GLASS_ACTIVE: Color = Color(0.32, 0.22, 0.06, 0.66)
const COL_BORDER_METAL: Color = Color(0.76, 0.80, 0.78, 0.44)
const COL_BORDER_BRIGHT: Color = Color(0.96, 0.74, 0.26, 0.94)
const COL_FIRE_BG: Color = Color(0.15, 0.08, 0.04, 0.60)
const COL_FIRE_PRESSED_BG: Color = Color(0.42, 0.19, 0.05, 0.84)
const COL_FIRE_RING: Color = Color(0.96, 0.49, 0.14, 0.92)
const COL_FIRE_RING_HOT: Color = Color(1.0, 0.76, 0.26, 1.0)
const COL_ICON_MAIN: Color = Color(0.95, 0.96, 0.93, 0.94)
const COL_ICON_DIM: Color = Color(0.62, 0.65, 0.63, 0.48)
const COL_AMBER: Color = Color(1.0, 0.76, 0.20, 0.96)
const COL_EMERALD: Color = Color(0.24, 0.92, 0.56, 0.96)
const COL_TRACK_BG: Color = Color(0.30, 0.34, 0.36, 0.45)

# Layout metrics (recomputed on viewport resize)
var _layout_size: Vector2 = Vector2.ZERO
var _ui_scale: float = 1.0
var _safe_left: float = MIN_SAFE_PAD_X
var _safe_right: float = MIN_SAFE_PAD_X
var _safe_top: float = MIN_SAFE_PAD_Y
var _safe_bottom: float = MIN_SAFE_PAD_BOTTOM

# Button geometry registry (id -> Dictionary {shape, center, radius, rect, icon, label})
var _buttons: Dictionary = {}
var _button_rects: Dictionary = {}
var _button_order: PackedStringArray = PackedStringArray([
	"revive",
	"fire",
	"fire_left",
	"ads",
	"reload",
	"crouch",
	"jump_vault",
	"frag",
	"smoke",
	"mortar",
	"squad_wheel",
	"weapon_0",
	"weapon_1",
	"weapon_2",
])

# Floating virtual joystick state
var _joystick_home: Vector2 = Vector2(154.0, 576.0)
var _joystick_center: Vector2 = Vector2(154.0, 576.0)
var _joystick_radius: float = 76.0
var _joystick_knob_radius: float = 30.0
var _joystick_knob_offset: Vector2 = Vector2.ZERO
var _joystick_finger: int = -1
var _joystick_active: bool = false
var _joystick_vector: Vector2 = Vector2.ZERO
var _joystick_sprinting: bool = false

# Multi-touch tracking: finger_index (int) -> Dictionary
var _active_touches: Dictionary = {}
var _look_finger: int = -1
var _primary_fire_finger: int = -1

# Separate mouse tracking for PC / automated QA clicks (never collides with touch indices)
var _mouse_active: bool = false
var _mouse_role: String = ""
var _mouse_btn_id: String = ""
var _mouse_last_pos: Vector2 = Vector2.ZERO

# Composite gameplay input states
var _primary_fire_held: bool = false
var _left_fire_held: bool = false
var _sim_fire_held: bool = false
var _emitting_fire_state: bool = false
var _revive_held: bool = false
var _pressed_buttons: Dictionary = {} # btn_id -> int refcount

# Live HUD telemetry states synced from EventBus
var _is_ads: bool = false
var _is_crouching: bool = false
var _squad_wheel_open: bool = false
var _mortar_active: bool = false
var _frag_count: int = 2
var _smoke_count: int = 2
var _mortar_ready_ratio: float = 1.0
var _active_weapon_slot: int = 0
var _slot_icons: PackedStringArray = PackedStringArray(["akm", "b41", "k54"])

# Reload arc animation state
var _reloading: bool = false
var _reload_elapsed: float = 0.0
var _reload_duration: float = 1.0

# Contextual Drag & Revive prompt state
var _revive_visible: bool = false
var _revive_callsign: String = ""
var _revive_progress: float = 0.0
var _revive_is_dragging: bool = false

# Lightweight animation timer (redraw only when active animation needs it)
var _anim_time: float = 0.0
var _last_campaign_touch_pref: bool = true
var _was_paused: bool = false


func _ready() -> void:
	name = "TouchControlsOverlay"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	process_mode = Node.PROCESS_MODE_ALWAYS

	_sync_initial_campaign_state()
	_connect_event_bus()
	resized.connect(_rebuild_layout)
	_rebuild_layout()


func _exit_tree() -> void:
	reset_all_touches()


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

	if not is_visible_in_tree() or is_paused:
		return

	var cur_size: Vector2 = _get_effective_size()
	if cur_size.distance_squared_to(_layout_size) > 1.0:
		_rebuild_layout()

	var needs_redraw: bool = false
	if _reloading:
		_reload_elapsed += delta
		if _reload_elapsed >= _reload_duration:
			_reloading = false
			_reload_elapsed = 0.0
		needs_redraw = true

	if _revive_visible or _joystick_sprinting or _mortar_active:
		_anim_time += delta
		needs_redraw = true

	if needs_redraw:
		queue_redraw()


# ==============================================================================
# PUBLIC API & AUTOMATED QA HELPERS
# ==============================================================================

func get_button_rects() -> Dictionary:
	var cur_size: Vector2 = _get_effective_size()
	if _button_rects.is_empty() or cur_size.distance_squared_to(_layout_size) > 1.0:
		_rebuild_layout()
	return _button_rects.duplicate(true)


func is_revive_button_visible() -> bool:
	return _revive_visible


func set_controls_visible(enabled: bool) -> void:
	visible = enabled
	if not enabled:
		reset_all_touches()
	queue_redraw()


func reset_all_touches() -> void:
	var had_move: bool = _joystick_active or _joystick_vector.length_squared() > 0.0001 or _joystick_sprinting
	var had_revive: bool = _revive_held

	_active_touches.clear()
	_pressed_buttons.clear()
	_joystick_finger = -1
	_joystick_active = false
	_joystick_center = _joystick_home
	_joystick_knob_offset = Vector2.ZERO
	_joystick_vector = Vector2.ZERO
	_joystick_sprinting = false
	_look_finger = -1
	_primary_fire_finger = -1
	_mouse_active = false
	_mouse_role = ""
	_mouse_btn_id = ""

	_primary_fire_held = false
	_left_fire_held = false
	_sim_fire_held = false
	_revive_held = false

	if had_move:
		_emit_bus(&"touch_move_vector", [Vector2.ZERO, false])
	_sync_fire_state()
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
			if pressed:
				_is_ads = not _is_ads
				_emit_bus(&"touch_ads_toggled")
		"reload":
			_set_button_pressed_visual("reload", pressed)
			if pressed:
				_emit_bus(&"touch_reload_pressed")
		"crouch", "slide":
			_set_button_pressed_visual("crouch", pressed)
			if pressed:
				_emit_bus(&"touch_crouch_pressed")
		"jump", "vault", "jump_vault":
			_set_button_pressed_visual("jump_vault", pressed)
			if pressed:
				_emit_bus(&"touch_jump_vault_pressed")
		"frag":
			_set_button_pressed_visual("frag", pressed)
			if pressed:
				_emit_bus(&"touch_frag_pressed")
		"smoke":
			_set_button_pressed_visual("smoke", pressed)
			if pressed:
				_emit_bus(&"touch_smoke_pressed")
		"mortar":
			_set_button_pressed_visual("mortar", pressed)
			if pressed:
				_emit_bus(&"touch_mortar_pressed")
		"squad", "squad_wheel":
			_set_button_pressed_visual("squad_wheel", pressed)
			_squad_wheel_open = pressed
			_emit_bus(&"touch_squad_wheel_toggled", [_squad_wheel_open])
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
				_emit_bus(&"touch_move_vector", [_joystick_vector, true])
			else:
				_joystick_active = false
				_joystick_knob_offset = Vector2.ZERO
				_joystick_vector = Vector2.ZERO
				_joystick_sprinting = false
				_emit_bus(&"touch_move_vector", [Vector2.ZERO, false])
		_:
			return
	queue_redraw()


# ==============================================================================
# SAFE-AREA RESPONSIVE LAYOUT (iPhone 19.5:9 Dynamic Island + 16:9 Tablet/PC)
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
	if win_size.x <= 0 or win_size.y <= 0 or safe_rect.size.x <= 0 or safe_rect.size.y <= 0:
		return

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


func _rebuild_layout() -> void:
	var vp: Vector2 = _get_effective_size()
	_layout_size = vp
	_compute_safe_insets(vp)
	_ui_scale = clampf(minf(vp.x / 1280.0, vp.y / 720.0), 0.72, 1.35)
	var s: float = _ui_scale

	var left_x: float = _safe_left
	var right_x: float = vp.x - _safe_right
	var bot_y: float = vp.y - _safe_bottom

	_buttons.clear()
	_button_rects.clear()

	# Floating Virtual Joystick home position (bottom-left open zone)
	_joystick_radius = 76.0 * s
	_joystick_knob_radius = 30.0 * s
	_joystick_home = Vector2(left_x + 126.0 * s, bot_y - 122.0 * s)
	if not _joystick_active:
		_joystick_center = _joystick_home
	_button_rects["joystick_home"] = Rect2(
		_joystick_home - Vector2(_joystick_radius, _joystick_radius),
		Vector2(_joystick_radius * 2.0, _joystick_radius * 2.0)
	)

	# --- RIGHT-THUMB ERGONOMIC ACTION ARC ---
	# Primary Fire (88px diameter = 44px radius, drag-to-aim enabled)
	_reg_circle("fire", Vector2(right_x - 108.0 * s, bot_y - 118.0 * s), 44.0 * s, "fire", "")

	# Jump / Vault (56px diameter = 28px radius, right edge above Fire)
	_reg_circle("jump_vault", Vector2(right_x - 42.0 * s, bot_y - 210.0 * s), 28.0 * s, "vault", "")

	# ADS (66px diameter = 33px radius, arched above-left of Fire)
	_reg_circle("ads", Vector2(right_x - 196.0 * s, bot_y - 196.0 * s), 33.0 * s, "ads", "")

	# Reload (56px diameter = 28px radius, arched top-center above Fire)
	_reg_circle("reload", Vector2(right_x - 118.0 * s, bot_y - 242.0 * s), 28.0 * s, "reload", "")

	# Crouch / Slide (56px diameter = 28px radius, bottom-right inner)
	_reg_circle("crouch", Vector2(right_x - 208.0 * s, bot_y - 54.0 * s), 28.0 * s, "crouch", "")

	# Mortar Binocular Designator (58px diameter = 29px radius, right edge mid-arc)
	_reg_circle("mortar", Vector2(right_x - 44.0 * s, bot_y - 294.0 * s), 29.0 * s, "mortar", "")

	# Frag & Smoke Grenade compact pill buttons (68 x 42 px)
	_reg_pill("frag", Vector2(right_x - 282.0 * s, bot_y - 134.0 * s), Vector2(68.0 * s, 42.0 * s), "frag")
	_reg_pill("smoke", Vector2(right_x - 282.0 * s, bot_y - 188.0 * s), Vector2(68.0 * s, 42.0 * s), "smoke")

	# --- LEFT-THUMB CLAW & COMMAND ACCESS ---
	# Secondary Left Fire (56px diameter = 28px radius, above left joystick)
	_reg_circle("fire_left", Vector2(left_x + 56.0 * s, bot_y - 266.0 * s), 28.0 * s, "fire", "")

	# Squad Wheel toggle (58px diameter = 29px radius, left-mid easy thumb reach)
	_reg_circle("squad_wheel", Vector2(left_x + 56.0 * s, bot_y - 344.0 * s), 29.0 * s, "squad", "Q")

	# --- CONTEXTUAL DRAG & REVIVE HOLD BUTTON ---
	# Prominent 82px diameter button centered cleanly above weapon strip (shown ONLY when prompted)
	_reg_circle("revive", Vector2(vp.x * 0.5, bot_y - 156.0 * s), 41.0 * s, "revive", "")

	# --- WEAPON QUICK-SWITCH STRIP (Bottom-Center-Right, 3 vector silhouette slots) ---
	var slot_w: float = 80.0 * s
	var slot_h: float = 42.0 * s
	var slot_gap: float = 8.0 * s
	var strip_right: float = right_x - 252.0 * s
	var strip_y: float = bot_y - slot_h - 4.0 * s
	for idx in range(3):
		var slot_x: float = strip_right - float(3 - idx) * slot_w - float(2 - idx) * slot_gap
		var slot_rect: Rect2 = Rect2(Vector2(slot_x, strip_y), Vector2(slot_w, slot_h))
		var bid: String = "weapon_%d" % idx
		_buttons[bid] = {
			"shape": "rect",
			"center": slot_rect.get_center(),
			"radius": slot_h * 0.5,
			"rect": slot_rect,
			"icon": _slot_icons[idx],
			"label": str(idx + 1),
		}
		_button_rects[bid] = slot_rect

	queue_redraw()


func _reg_circle(id: String, center: Vector2, radius: float, icon: String, label: String) -> void:
	var rect: Rect2 = Rect2(center - Vector2(radius, radius), Vector2(radius * 2.0, radius * 2.0))
	_buttons[id] = {
		"shape": "circle",
		"center": center,
		"radius": radius,
		"rect": rect,
		"icon": icon,
		"label": label,
	}
	_button_rects[id] = rect


func _reg_pill(id: String, center: Vector2, pill_size: Vector2, icon: String) -> void:
	var rect: Rect2 = Rect2(center - pill_size * 0.5, pill_size)
	_buttons[id] = {
		"shape": "pill",
		"center": center,
		"radius": pill_size.y * 0.5,
		"rect": rect,
		"icon": icon,
		"label": "",
	}
	_button_rects[id] = rect


# ==============================================================================
# MULTI-TOUCH & MOUSE INPUT HANDLING (Hostile Probe Resilient)
# ==============================================================================

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_handle_screen_touch(event as InputEventScreenTouch)
		return
	if event is InputEventScreenDrag:
		_handle_screen_drag(event as InputEventScreenDrag)
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed and _mouse_active:
			_release_mouse_interaction()


func _gui_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var tree: SceneTree = get_tree()
	if tree != null and tree.paused:
		return
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		var pos: Vector2 = mb.position
		if not _is_valid_point(pos):
			return
		if mb.pressed:
			var hit_id: String = _hit_test_button(pos)
			if not hit_id.is_empty():
				_start_mouse_button(hit_id, pos)
				accept_event()
				return
			# Allow PC/QA click-drag inside resting joystick ring
			if pos.distance_to(_joystick_home) <= _joystick_radius + BUTTON_HIT_SLOP * _ui_scale:
				_start_mouse_joystick(pos)
				accept_event()
		elif _mouse_active:
			_release_mouse_interaction()
			accept_event()
	elif event is InputEventMouseMotion and _mouse_active:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if not _is_valid_point(mm.position):
			return
		_drag_mouse_interaction(mm.position)
		accept_event()


func _handle_screen_touch(ev: InputEventScreenTouch) -> void:
	var idx: int = ev.index
	if idx < 0 or idx > MAX_VALID_TOUCH_INDEX:
		return
	if not _is_valid_point(ev.position):
		if not ev.pressed and _active_touches.has(idx):
			_release_touch_index(idx)
		return

	var tree: SceneTree = get_tree()
	if not is_visible_in_tree() or (tree != null and tree.paused):
		if not ev.pressed and _active_touches.has(idx):
			_release_touch_index(idx)
		return

	var pos: Vector2 = _to_local_pos(ev.position)
	var vp: Vector2 = _get_effective_size()

	if ev.pressed:
		if pos.x < -8.0 or pos.y < -8.0 or pos.x > vp.x + 8.0 or pos.y > vp.y + 8.0:
			return
		if _active_touches.has(idx):
			_release_touch_index(idx)
		if _active_touches.size() >= MAX_ACTIVE_TOUCHES:
			return

		var hit_id: String = _hit_test_button(pos)
		# While Squad Wheel is open, allow toggling Squad Wheel off, pass other touches to wheel
		if _squad_wheel_open and hit_id != "squad_wheel":
			return

		if not hit_id.is_empty():
			_begin_touch_button(idx, hit_id, pos)
			_mark_viewport_handled()
			return

		# Open Left Zone -> Dynamic Floating Virtual Joystick
		if pos.x < vp.x * 0.5 and _joystick_finger == -1:
			_begin_touch_joystick(idx, pos)
			_mark_viewport_handled()
			return

		# Open Right Zone -> Smooth Camera Look Pad
		if pos.x >= vp.x * 0.5 and _look_finger == -1:
			_look_finger = idx
			_active_touches[idx] = {"type": "look", "last_pos": pos}
			_mark_viewport_handled()
	else:
		if _active_touches.has(idx):
			_release_touch_index(idx)
			_mark_viewport_handled()


func _handle_screen_drag(ev: InputEventScreenDrag) -> void:
	var idx: int = ev.index
	if idx < 0 or idx > MAX_VALID_TOUCH_INDEX:
		return
	if not _active_touches.has(idx):
		return
	if not _is_valid_point(ev.position) or not _is_valid_point(ev.relative):
		return

	var tree: SceneTree = get_tree()
	if not is_visible_in_tree() or (tree != null and tree.paused):
		_release_touch_index(idx)
		return

	var pos: Vector2 = _to_local_pos(ev.position)
	var info: Dictionary = _active_touches[idx]
	var kind: String = str(info.get("type", ""))

	if kind == "joystick":
		_update_joystick_drag(pos)
		_mark_viewport_handled()
	elif kind == "look" or kind == "fire_primary":
		# Both open look pad and Primary Fire Drag-to-Aim emit smooth look deltas!
		var prev_pos: Vector2 = info.get("last_pos", pos)
		var delta: Vector2 = pos - prev_pos
		info["last_pos"] = pos
		_active_touches[idx] = info
		var clamped_delta: Vector2 = delta.limit_length(MAX_LOOK_DELTA_PX)
		if clamped_delta.length_squared() > 0.0001:
			_emit_bus(&"touch_look_delta", [clamped_delta])
		_mark_viewport_handled()


func _begin_touch_joystick(idx: int, pos: Vector2) -> void:
	var vp: Vector2 = _get_effective_size()
	var margin_r: float = _joystick_radius + 8.0 * _ui_scale
	var clamped_center: Vector2 = Vector2(
		clampf(pos.x, _safe_left + margin_r * 0.55, vp.x * 0.46),
		clampf(pos.y, _safe_top + margin_r, vp.y - _safe_bottom - margin_r * 0.55)
	)
	_joystick_finger = idx
	_joystick_active = true
	_joystick_center = clamped_center
	_joystick_knob_offset = Vector2.ZERO
	_joystick_vector = Vector2.ZERO
	_joystick_sprinting = false
	_active_touches[idx] = {"type": "joystick"}
	queue_redraw()


func _update_joystick_drag(pos: Vector2) -> void:
	var raw: Vector2 = pos - _joystick_center
	var max_r: float = maxf(_joystick_radius, 1.0)
	var dist: float = raw.length()
	var ratio: float = clampf(dist / max_r, 0.0, 1.0)

	var move_vec: Vector2 = Vector2.ZERO
	if ratio >= JOYSTICK_DEADZONE:
		var scaled: float = (ratio - JOYSTICK_DEADZONE) / (1.0 - JOYSTICK_DEADZONE)
		move_vec = (raw / maxf(dist, 0.0001)) * clampf(scaled, 0.0, 1.0)

	# Auto-sprint latches past 88% outer radius and holds until pulled below 60%
	if dist >= max_r * SPRINT_LOCK_RATIO:
		_joystick_sprinting = true
	elif dist < max_r * SPRINT_UNLOCK_RATIO:
		_joystick_sprinting = false

	_joystick_knob_offset = raw.limit_length(max_r)
	_joystick_vector = move_vec
	# Screen-aligned stick space: +X right, -Y forward (matches Input.get_vector)
	_emit_bus(&"touch_move_vector", [_joystick_vector, _joystick_sprinting])
	queue_redraw()


func _begin_touch_button(idx: int, btn_id: String, pos: Vector2) -> void:
	_inc_button_press(btn_id)
	match btn_id:
		"fire":
			_primary_fire_finger = idx
			_primary_fire_held = true
			_active_touches[idx] = {"type": "fire_primary", "id": btn_id, "last_pos": pos}
			_sync_fire_state()
		"fire_left":
			_left_fire_held = true
			_active_touches[idx] = {"type": "fire_left", "id": btn_id}
			_sync_fire_state()
		"revive":
			_revive_held = true
			_active_touches[idx] = {"type": "revive", "id": btn_id}
			_emit_bus(&"touch_interact_state", [true])
		_:
			_active_touches[idx] = {"type": "button", "id": btn_id}
			_trigger_instant_button(btn_id)
	queue_redraw()


func _release_touch_index(idx: int) -> void:
	if not _active_touches.has(idx):
		return
	var info: Dictionary = _active_touches[idx]
	_active_touches.erase(idx)

	var kind: String = str(info.get("type", ""))
	var btn_id: String = str(info.get("id", ""))
	if not btn_id.is_empty():
		_dec_button_press(btn_id)

	match kind:
		"joystick":
			if _joystick_finger == idx:
				_joystick_finger = -1
			_joystick_active = false
			_joystick_center = _joystick_home
			_joystick_knob_offset = Vector2.ZERO
			_joystick_vector = Vector2.ZERO
			_joystick_sprinting = false
			_emit_bus(&"touch_move_vector", [Vector2.ZERO, false])
		"look":
			if _look_finger == idx:
				_look_finger = -1
		"fire_primary":
			if _primary_fire_finger == idx:
				_primary_fire_finger = -1
			_primary_fire_held = _has_active_touch_of_type("fire_primary") or (_mouse_active and _mouse_role == "fire_primary")
			_sync_fire_state()
		"fire_left":
			_left_fire_held = _has_active_touch_of_type("fire_left") or (_mouse_active and _mouse_role == "fire_left")
			_sync_fire_state()
		"revive":
			_revive_held = _has_active_touch_of_type("revive") or (_mouse_active and _mouse_role == "revive")
			if not _revive_held:
				_emit_bus(&"touch_interact_state", [false])
		_:
			pass
	queue_redraw()


func _start_mouse_button(btn_id: String, pos: Vector2) -> void:
	if _mouse_active:
		_release_mouse_interaction()
	_mouse_active = true
	_mouse_btn_id = btn_id
	_mouse_last_pos = pos
	_inc_button_press(btn_id)

	match btn_id:
		"fire":
			_mouse_role = "fire_primary"
			_primary_fire_held = true
			_sync_fire_state()
		"fire_left":
			_mouse_role = "fire_left"
			_left_fire_held = true
			_sync_fire_state()
		"revive":
			_mouse_role = "revive"
			_revive_held = true
			_emit_bus(&"touch_interact_state", [true])
		_:
			_mouse_role = "button"
			_trigger_instant_button(btn_id)
	queue_redraw()


func _start_mouse_joystick(pos: Vector2) -> void:
	if _mouse_active:
		_release_mouse_interaction()
	_mouse_active = true
	_mouse_role = "joystick"
	_mouse_btn_id = ""
	_mouse_last_pos = pos
	_joystick_active = true
	_joystick_center = _joystick_home
	_update_joystick_drag(pos)


func _drag_mouse_interaction(pos: Vector2) -> void:
	if _mouse_role == "joystick":
		_update_joystick_drag(pos)
	elif _mouse_role == "fire_primary":
		var delta: Vector2 = (pos - _mouse_last_pos).limit_length(MAX_LOOK_DELTA_PX)
		_mouse_last_pos = pos
		if delta.length_squared() > 0.0001:
			_emit_bus(&"touch_look_delta", [delta])


func _release_mouse_interaction() -> void:
	if not _mouse_active:
		return
	var role: String = _mouse_role
	var bid: String = _mouse_btn_id
	_mouse_active = false
	_mouse_role = ""
	_mouse_btn_id = ""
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
				_emit_bus(&"touch_move_vector", [Vector2.ZERO, false])
		"fire_primary":
			_primary_fire_held = _has_active_touch_of_type("fire_primary")
			_sync_fire_state()
		"fire_left":
			_left_fire_held = _has_active_touch_of_type("fire_left")
			_sync_fire_state()
		"revive":
			_revive_held = _has_active_touch_of_type("revive")
			if not _revive_held:
				_emit_bus(&"touch_interact_state", [false])
		_:
			pass
	queue_redraw()


func _trigger_instant_button(btn_id: String) -> void:
	_play_ui_click()
	match btn_id:
		"ads":
			_is_ads = not _is_ads
			_emit_bus(&"touch_ads_toggled")
		"reload":
			_emit_bus(&"touch_reload_pressed")
		"crouch":
			_emit_bus(&"touch_crouch_pressed")
		"jump_vault":
			_emit_bus(&"touch_jump_vault_pressed")
		"frag":
			_emit_bus(&"touch_frag_pressed")
		"smoke":
			_emit_bus(&"touch_smoke_pressed")
		"mortar":
			_emit_bus(&"touch_mortar_pressed")
		"squad_wheel":
			_squad_wheel_open = not _squad_wheel_open
			_emit_bus(&"touch_squad_wheel_toggled", [_squad_wheel_open])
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
	for bid in _button_order:
		if bid == "revive" and not _revive_visible:
			continue
		if not _buttons.has(bid):
			continue
		var b: Dictionary = _buttons[bid]
		var shape: String = str(b.get("shape", "circle"))
		if shape == "circle":
			var center: Vector2 = b.get("center", Vector2.ZERO)
			var rad: float = float(b.get("radius", 24.0)) + slop
			if pos.distance_squared_to(center) <= rad * rad:
				return bid
		else:
			var rect: Rect2 = b.get("rect", Rect2())
			if rect.grow(slop * 0.65).has_point(pos):
				return bid
	return ""


func _sync_fire_state() -> void:
	var want_fire: bool = _primary_fire_held or _left_fire_held or _sim_fire_held
	if want_fire != _emitting_fire_state:
		_emitting_fire_state = want_fire
		_emit_bus(&"touch_fire_state", [want_fire])


func _has_active_touch_of_type(target_type: String) -> bool:
	for k in _active_touches.keys():
		var info: Dictionary = _active_touches[k]
		if str(info.get("type", "")) == target_type:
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
# CUSTOM AAA TACTICAL VECTOR RENDERING (ZERO EMOJI, 2-PASS SINGLE-BATCH VULKAN)
# ==============================================================================

func _draw() -> void:
	if _buttons.is_empty():
		_rebuild_layout()
	var s: float = _ui_scale
	var font: Font = ThemeDB.fallback_font
	var text_queue: Array[Dictionary] = []

	# Pass 1: Batch ALL vector geometry (glass circles, arcs, pills, joystick, icons) into 1 draw call
	VectorIconDrawer.begin_batch()

	_draw_virtual_joystick(s, font, text_queue)
	_draw_primary_fire_button(s)
	_draw_circle_action("fire_left", s, false, COL_FIRE_RING, false, font, text_queue)
	_draw_circle_action("ads", s, _is_ads, COL_BORDER_BRIGHT, false, font, text_queue)
	_draw_reload_button(s)
	_draw_circle_action("crouch", s, _is_crouching, COL_BORDER_BRIGHT, false, font, text_queue)
	_draw_circle_action("jump_vault", s, false, COL_BORDER_BRIGHT, false, font, text_queue)
	_draw_mortar_button(s)
	_draw_circle_action("squad_wheel", s, _squad_wheel_open, COL_BORDER_BRIGHT, true, font, text_queue)
	_draw_grenade_pill("frag", _frag_count, s, font, text_queue)
	_draw_grenade_pill("smoke", _smoke_count, s, font, text_queue)
	_draw_weapon_strip(s, font, text_queue)

	if _revive_visible:
		_draw_revive_hold_button(s, font, text_queue)

	VectorIconDrawer.flush_batch(self)

	# Pass 2: Render ALL queued text labels consecutively in one contiguous font-atlas pass
	if font != null:
		for item in text_queue:
			var pos: Vector2 = item.get("pos", Vector2.ZERO)
			var txt: String = str(item.get("text", ""))
			var fsize: int = int(item.get("size", 12))
			var col: Color = item.get("color", COL_ICON_MAIN)
			draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)


func _draw_virtual_joystick(s: float, font: Font, text_queue: Array[Dictionary]) -> void:
	var c: Vector2 = _joystick_center
	var outer_r: float = _joystick_radius
	var knob_r: float = _joystick_knob_radius
	var base_alpha: float = 0.88 if _joystick_active else 0.42

	# Outer translucent gunmetal pad
	VectorIconDrawer.batch_circle(c, outer_r, Color(0.06, 0.08, 0.09, 0.34 * base_alpha), 24)
	VectorIconDrawer.batch_arc(c, outer_r, 0.0, TAU, 24, Color(0.78, 0.82, 0.80, 0.42 * base_alpha), maxf(1.8 * s, 1.5))
	# Subtle inner deadzone reference ring
	VectorIconDrawer.batch_arc(c, outer_r * 0.42, 0.0, TAU, 20, Color(0.75, 0.80, 0.78, 0.16 * base_alpha), 1.5)

	# Four subtle cardinal directional ticks inside outer ring
	var tick_col: Color = Color(0.86, 0.90, 0.88, 0.36 * base_alpha)
	var t_in: float = outer_r * 0.78
	var t_out: float = outer_r * 0.92
	var tick_w: float = maxf(1.8 * s, 1.5)
	VectorIconDrawer.batch_line(c + Vector2(0.0, -t_in), c + Vector2(0.0, -t_out), tick_col, tick_w)
	VectorIconDrawer.batch_line(c + Vector2(0.0, t_in), c + Vector2(0.0, t_out), tick_col, tick_w)
	VectorIconDrawer.batch_line(c + Vector2(-t_in, 0.0), c + Vector2(-t_out, 0.0), tick_col, tick_w)
	VectorIconDrawer.batch_line(c + Vector2(t_in, 0.0), c + Vector2(t_out, 0.0), tick_col, tick_w)

	# Auto-Sprint arc & bright amber double-chevron indicator past 88% threshold
	if _joystick_active:
		var sprint_col: Color = COL_AMBER if _joystick_sprinting else Color(0.92, 0.78, 0.34, 0.40)
		var pulse: float = 0.84 + 0.16 * sin(_anim_time * 9.0) if _joystick_sprinting else 1.0
		var arc_col: Color = Color(sprint_col.r, sprint_col.g, sprint_col.b, sprint_col.a * pulse)
		VectorIconDrawer.batch_arc(c, outer_r + 3.0 * s, -PI * 0.74, -PI * 0.26, 16, arc_col, maxf(2.6 * s, 1.8))

		var chev_center: Vector2 = c + Vector2(0.0, -(outer_r + 22.0 * s))
		var chev_w: float = 11.0 * s
		var chev_h: float = 6.5 * s
		var stroke_w: float = maxf((2.6 if _joystick_sprinting else 1.8) * s, 1.5)
		var top_chev: PackedVector2Array = PackedVector2Array([
			chev_center + Vector2(-chev_w, 0.0),
			chev_center + Vector2(0.0, -chev_h),
			chev_center + Vector2(chev_w, 0.0),
		])
		var bot_chev: PackedVector2Array = PackedVector2Array([
			chev_center + Vector2(-chev_w * 0.85, 7.5 * s),
			chev_center + Vector2(0.0, 7.5 * s - chev_h * 0.85),
			chev_center + Vector2(chev_w * 0.85, 7.5 * s),
		])
		VectorIconDrawer.batch_polyline(top_chev, arc_col, stroke_w)
		VectorIconDrawer.batch_polyline(bot_chev, arc_col, maxf(stroke_w * 0.88, 1.5))

		if _joystick_sprinting and font != null:
			var fsize: int = maxi(10, int(round(11.0 * s)))
			var txt: String = "XUNG KICH"
			var tw: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize).x
			text_queue.append({
				"pos": Vector2(chev_center.x - tw * 0.5, chev_center.y - 11.0 * s),
				"text": txt,
				"size": fsize,
				"color": arc_col,
			})

	# Thumbstick knob
	var knob_pos: Vector2 = c + _joystick_knob_offset
	var knob_fill: Color = Color(0.24, 0.20, 0.10, 0.82) if _joystick_sprinting else Color(0.14, 0.17, 0.19, 0.76 * base_alpha + 0.18)
	var knob_border: Color = COL_AMBER if _joystick_sprinting else Color(0.92, 0.94, 0.90, 0.78 * base_alpha + 0.16)
	VectorIconDrawer.batch_circle(knob_pos, knob_r, knob_fill, 24)
	VectorIconDrawer.batch_arc(knob_pos, knob_r, 0.0, TAU, 24, knob_border, maxf(2.2 * s, 1.5))
	VectorIconDrawer.batch_circle(knob_pos, knob_r * 0.28, Color(knob_border.r, knob_border.g, knob_border.b, 0.65), 14)


func _draw_primary_fire_button(s: float) -> void:
	if not _buttons.has("fire"):
		return
	var b: Dictionary = _buttons["fire"]
	var c: Vector2 = b.get("center", Vector2.ZERO)
	var r: float = float(b.get("radius", 44.0))
	var pressed: bool = _primary_fire_held or _sim_fire_held or _is_button_pressed("fire")

	var bg: Color = COL_FIRE_PRESSED_BG if pressed else COL_FIRE_BG
	var ring: Color = COL_FIRE_RING_HOT if pressed else COL_FIRE_RING
	var icon_col: Color = COL_FIRE_RING_HOT if pressed else COL_ICON_MAIN

	if pressed:
		VectorIconDrawer.batch_circle(c, r + 5.0 * s, Color(1.0, 0.52, 0.12, 0.24), 24)

	VectorIconDrawer.batch_circle(c, r, bg, 24)
	VectorIconDrawer.batch_arc(c, r, 0.0, TAU, 24, ring, maxf((3.4 if pressed else 2.6) * s, 1.8))
	VectorIconDrawer.batch_arc(c, r - 5.5 * s, 0.0, TAU, 24, Color(ring.r, ring.g, ring.b, 0.34), 1.5)
	VectorIconDrawer.draw_icon(self, "fire", c, r * 1.08, icon_col, maxf(2.2 * s, 1.5))


func _draw_circle_action(
	btn_id: String,
	s: float,
	is_active: bool,
	active_ring: Color,
	draw_sub_label: bool,
	font: Font,
	text_queue: Array[Dictionary]
) -> void:
	if not _buttons.has(btn_id):
		return
	var b: Dictionary = _buttons[btn_id]
	var c: Vector2 = b.get("center", Vector2.ZERO)
	var r: float = float(b.get("radius", 28.0))
	var icon_name: String = str(b.get("icon", ""))
	var pressed: bool = _is_button_pressed(btn_id) or (btn_id == "fire_left" and _left_fire_held)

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
		VectorIconDrawer.batch_circle(c, r + 3.0 * s, Color(active_ring.r, active_ring.g, active_ring.b, 0.18), 24)

	VectorIconDrawer.batch_circle(c, r, bg, 24)
	VectorIconDrawer.batch_arc(c, r, 0.0, TAU, 24, border, maxf((2.5 if (is_active or pressed) else 1.8) * s, 1.5))
	VectorIconDrawer.draw_icon(self, icon_name, c, r * 1.06, icon_col, maxf(2.0 * s, 1.5))

	if draw_sub_label and font != null:
		var lbl: String = str(b.get("label", ""))
		if not lbl.is_empty():
			var fsize: int = maxi(9, int(round(10.0 * s)))
			var tw: float = font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize).x
			text_queue.append({
				"pos": Vector2(c.x - tw * 0.5, c.y + r - 4.0 * s),
				"text": lbl,
				"size": fsize,
				"color": Color(icon_col.r, icon_col.g, icon_col.b, 0.72),
			})


func _draw_reload_button(s: float) -> void:
	if not _buttons.has("reload"):
		return
	var b: Dictionary = _buttons["reload"]
	var c: Vector2 = b.get("center", Vector2.ZERO)
	var r: float = float(b.get("radius", 28.0))
	var pressed: bool = _is_button_pressed("reload")

	var bg: Color = COL_GLASS_PRESSED if pressed else (COL_GLASS_ACTIVE if _reloading else COL_GLASS_BG)
	var border: Color = COL_BORDER_BRIGHT if pressed else COL_BORDER_METAL
	VectorIconDrawer.batch_circle(c, r, bg, 24)
	VectorIconDrawer.batch_arc(c, r, 0.0, TAU, 24, border, maxf(1.8 * s, 1.5))

	if _reloading and _reload_duration > 0.01:
		var ratio: float = clampf(_reload_elapsed / _reload_duration, 0.0, 1.0)
		VectorIconDrawer.batch_arc(c, r - 2.5 * s, -PI * 0.5, -PI * 0.5 + TAU * ratio, 24, COL_AMBER, maxf(3.0 * s, 2.0))

	var icon_col: Color = COL_AMBER if (_reloading or pressed) else COL_ICON_MAIN
	VectorIconDrawer.draw_icon(self, "reload", c, r * 1.05, icon_col, maxf(2.0 * s, 1.5))


func _draw_mortar_button(s: float) -> void:
	if not _buttons.has("mortar"):
		return
	var b: Dictionary = _buttons["mortar"]
	var c: Vector2 = b.get("center", Vector2.ZERO)
	var r: float = float(b.get("radius", 29.0))
	var pressed: bool = _is_button_pressed("mortar")
	var ready: bool = _mortar_ready_ratio >= 0.999

	var bg: Color = COL_GLASS_PRESSED if pressed else (COL_GLASS_ACTIVE if _mortar_active else COL_GLASS_BG)
	VectorIconDrawer.batch_circle(c, r, bg, 24)
	VectorIconDrawer.batch_arc(c, r, 0.0, TAU, 24, COL_TRACK_BG, maxf(2.8 * s, 1.8))

	var prog_col: Color = COL_AMBER
	if _mortar_active:
		var pulse: float = 0.78 + 0.22 * sin(_anim_time * 7.5)
		prog_col = Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, pulse)
	elif ready:
		prog_col = COL_EMERALD

	if _mortar_ready_ratio > 0.01:
		VectorIconDrawer.batch_arc(
			c,
			r,
			-PI * 0.5,
			-PI * 0.5 + TAU * clampf(_mortar_ready_ratio, 0.0, 1.0),
			24,
			prog_col,
			maxf(3.0 * s, 2.0)
		)

	var icon_col: Color = COL_AMBER if _mortar_active else (COL_ICON_MAIN if ready else COL_ICON_DIM)
	VectorIconDrawer.draw_icon(self, "mortar", c, r * 1.05, icon_col, maxf(2.0 * s, 1.5))


func _draw_grenade_pill(
	btn_id: String,
	count: int,
	s: float,
	font: Font,
	text_queue: Array[Dictionary]
) -> void:
	if not _buttons.has(btn_id):
		return
	var b: Dictionary = _buttons[btn_id]
	var rect: Rect2 = b.get("rect", Rect2())
	var icon_name: String = str(b.get("icon", btn_id))
	var pressed: bool = _is_button_pressed(btn_id)
	var available: bool = count > 0

	var bg: Color = COL_GLASS_PRESSED if pressed else COL_GLASS_BG
	var border: Color = COL_BORDER_BRIGHT if pressed else (COL_BORDER_METAL if available else Color(0.50, 0.52, 0.52, 0.28))
	var icon_col: Color = COL_ICON_MAIN if available else COL_ICON_DIM

	VectorIconDrawer.batch_pill(rect, bg, border, maxf(1.8 * s, 1.5), 8)

	var icon_center: Vector2 = Vector2(rect.position.x + rect.size.x * 0.34, rect.position.y + rect.size.y * 0.5)
	VectorIconDrawer.draw_icon(self, icon_name, icon_center, rect.size.y * 0.68, icon_col, maxf(1.8 * s, 1.5))

	if font != null:
		var fsize: int = maxi(12, int(round(16.0 * s)))
		var txt: String = str(maxi(0, count))
		var txt_col: Color = COL_AMBER if (pressed and available) else (COL_ICON_MAIN if available else Color(0.86, 0.34, 0.30, 0.72))
		var tsize: Vector2 = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
		var tx: float = rect.position.x + rect.size.x * 0.72 - tsize.x * 0.5
		var ty: float = rect.position.y + rect.size.y * 0.5 + tsize.y * 0.30
		text_queue.append({
			"pos": Vector2(tx, ty),
			"text": txt,
			"size": fsize,
			"color": txt_col,
		})


func _draw_weapon_strip(s: float, font: Font, text_queue: Array[Dictionary]) -> void:
	for idx in range(3):
		var bid: String = "weapon_%d" % idx
		if not _buttons.has(bid):
			continue
		var b: Dictionary = _buttons[bid]
		var rect: Rect2 = b.get("rect", Rect2())
		var active: bool = (_active_weapon_slot == idx)
		var pressed: bool = _is_button_pressed(bid)
		var icon_name: String = _slot_icons[idx]

		var bg: Color = COL_GLASS_ACTIVE if active else (COL_GLASS_PRESSED if pressed else COL_GLASS_BG)
		var border: Color = COL_BORDER_BRIGHT if (active or pressed) else COL_BORDER_METAL
		var icon_col: Color = COL_ICON_MAIN if (active or pressed) else Color(0.82, 0.85, 0.82, 0.72)

		VectorIconDrawer.batch_rect_filled(rect, bg)
		VectorIconDrawer.batch_rect_outline(rect, border, maxf((2.0 if active else 1.5) * s, 1.5))

		if active:
			var bar: Rect2 = Rect2(rect.position.x + 3.0 * s, rect.position.y + rect.size.y - 3.5 * s, rect.size.x - 6.0 * s, 3.0 * s)
			VectorIconDrawer.batch_rect_filled(bar, COL_AMBER)

		var icon_c: Vector2 = Vector2(rect.position.x + rect.size.x * 0.54, rect.position.y + rect.size.y * 0.48)
		VectorIconDrawer.draw_icon(self, icon_name, icon_c, minf(rect.size.x * 0.74, rect.size.y * 1.15), icon_col, maxf(1.7 * s, 1.5))

		if font != null:
			var fsize: int = maxi(9, int(round(11.0 * s)))
			var num_col: Color = COL_AMBER if active else Color(0.74, 0.78, 0.76, 0.64)
			text_queue.append({
				"pos": Vector2(rect.position.x + 5.0 * s, rect.position.y + 13.0 * s),
				"text": str(idx + 1),
				"size": fsize,
				"color": num_col,
			})


func _draw_revive_hold_button(s: float, font: Font, text_queue: Array[Dictionary]) -> void:
	if not _buttons.has("revive"):
		return
	var b: Dictionary = _buttons["revive"]
	var c: Vector2 = b.get("center", Vector2.ZERO)
	var r: float = float(b.get("radius", 41.0))
	var pulse: float = 0.5 + 0.5 * sin(_anim_time * 6.5)

	var outer_pulse_r: float = r + (4.0 + 7.0 * pulse) * s
	var pulse_col: Color = COL_AMBER if _revive_is_dragging else COL_EMERALD
	VectorIconDrawer.batch_arc(c, outer_pulse_r, 0.0, TAU, 24, Color(pulse_col.r, pulse_col.g, pulse_col.b, 0.55 * (1.0 - pulse * 0.45)), maxf(2.4 * s, 1.6))

	var bg: Color = Color(0.10, 0.24, 0.16, 0.80) if _revive_held else Color(0.07, 0.15, 0.12, 0.72)
	VectorIconDrawer.batch_circle(c, r, bg, 24)
	VectorIconDrawer.batch_arc(c, r, 0.0, TAU, 24, COL_TRACK_BG, maxf(4.0 * s, 2.2))

	var base_ring_col: Color = COL_AMBER if _revive_is_dragging else COL_EMERALD
	VectorIconDrawer.batch_arc(c, r - 4.0 * s, 0.0, TAU, 24, Color(base_ring_col.r, base_ring_col.g, base_ring_col.b, 0.45), 1.5)
	if _revive_progress > 0.005:
		VectorIconDrawer.batch_arc(
			c,
			r,
			-PI * 0.5,
			-PI * 0.5 + TAU * clampf(_revive_progress, 0.0, 1.0),
			24,
			COL_AMBER if _revive_progress < 0.99 else COL_EMERALD,
			maxf(4.2 * s, 2.4)
		)

	VectorIconDrawer.draw_icon(self, "revive", c, r * 1.02, COL_EMERALD if not _revive_is_dragging else COL_AMBER, maxf(2.2 * s, 1.5))

	if font != null:
		var fsize: int = maxi(11, int(round(13.0 * s)))
		var caption: String = "DANG KEO & CUU" if _revive_is_dragging else "GIU: KEO & CUU"
		if not _revive_callsign.is_empty():
			caption = "%s (%s)" % [caption, _revive_callsign]
		var tsize: Vector2 = font.get_string_size(caption, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
		var pill_w: float = tsize.x + 18.0 * s
		var pill_h: float = 22.0 * s
		var pill_rect: Rect2 = Rect2(c.x - pill_w * 0.5, c.y + r + 8.0 * s, pill_w, pill_h)
		VectorIconDrawer.batch_rect_filled(pill_rect, Color(0.05, 0.08, 0.08, 0.76))
		VectorIconDrawer.batch_rect_outline(pill_rect, Color(base_ring_col.r, base_ring_col.g, base_ring_col.b, 0.65), 1.5)
		text_queue.append({
			"pos": Vector2(c.x - tsize.x * 0.5, pill_rect.position.y + pill_h * 0.72),
			"text": caption,
			"size": fsize,
			"color": COL_ICON_MAIN,
		})


# ==============================================================================
# EVENTBUS & AUTOLOAD BRIDGE
# ==============================================================================

func _get_event_bus() -> Node:
	if is_inside_tree():
		return get_node_or_null("/root/EventBus")
	return null


func _get_campaign_state() -> Node:
	if is_inside_tree():
		return get_node_or_null("/root/CampaignState")
	return null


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
	if "selected_primary_weapon" in cs:
		var p_id: String = str(cs.get("selected_primary_weapon"))
		if VectorIconDrawer.has_icon(p_id):
			_slot_icons[0] = p_id
	if "selected_secondary_weapon" in cs:
		var s_id: String = str(cs.get("selected_secondary_weapon"))
		if VectorIconDrawer.has_icon(s_id):
			_slot_icons[1] = s_id


func _connect_event_bus() -> void:
	var bus: Node = _get_event_bus()
	if bus == null:
		return
	_safe_connect(bus, &"gadget_counts_changed", _on_gadget_counts_changed)
	_safe_connect(bus, &"drag_revive_prompt_changed", _on_drag_revive_prompt_changed)
	_safe_connect(bus, &"weapon_ads_changed", _on_weapon_ads_changed)
	_safe_connect(bus, &"weapon_changed", _on_weapon_changed)
	_safe_connect(bus, &"weapon_reload_started", _on_weapon_reload_started)
	_safe_connect(bus, &"weapon_reload_finished", _on_weapon_reload_finished)
	_safe_connect(bus, &"mortar_designator_toggled", _on_mortar_designator_toggled)
	_safe_connect(bus, &"player_stance_changed", _on_player_stance_changed)
	_safe_connect(bus, &"touch_squad_wheel_toggled", _on_squad_wheel_toggled)


func _safe_connect(bus: Node, sig: StringName, cb: Callable) -> void:
	if bus.has_signal(sig) and not bus.is_connected(sig, cb):
		bus.connect(sig, cb)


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


func _on_mortar_designator_toggled(active: bool) -> void:
	_mortar_active = active
	queue_redraw()


func _on_player_stance_changed(new_stance: int, _is_mounted: bool) -> void:
	_is_crouching = (new_stance == GameConstants.Stance.CROUCHING or new_stance == GameConstants.Stance.SLIDING)
	queue_redraw()


func _on_squad_wheel_toggled(open: bool) -> void:
	_squad_wheel_open = open
	queue_redraw()
