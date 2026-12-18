class_name PlayerController
extends CharacterBody3D

# Tactical Realism FPS Player Controller (Slow Pacing, Prone, Vault, Auto-Peek, Foliage Stealth, Self-Bandage, Tactical Ping & Drag-Revive)

const STAND_HEIGHT: float = 1.80
const CROUCH_HEIGHT: float = 1.18
const PRONE_HEIGHT: float = 0.62
const CAPSULE_RADIUS: float = 0.30
const HEAD_Y_STAND: float = 1.62
const HEAD_Y_CROUCH: float = 1.05
const HEAD_Y_PRONE: float = 0.42
const HEAD_Y_DOWNED: float = 0.50

const GRAVITY: float = 20.0
const JUMP_VELOCITY: float = 5.8
const WALK_SPEED: float = 3.1
const SPRINT_SPEED: float = GameConstants.SPRINT_SPEED_M_S
const ADS_SPEED: float = 1.8
const CROUCH_SPEED: float = 1.9
const PRONE_SPEED: float = 0.95
const DRAG_SPEED: float = 2.0
const BANDAGE_MOVE_SPEED: float = 1.15
const VAULT_DURATION: float = 0.45

const ACCEL_GROUND: float = 16.0
const DECEL_GROUND: float = 13.5
const ACCEL_AIR: float = 4.5

# Lethal pacing: slow out-of-combat stabilization only caps at 45% HP; self-bandage heals back up
const REGEN_DELAY: float = 6.5
const REGEN_RATE: float = 5.5
const PASSIVE_REGEN_CAP_RATIO: float = 0.45
const BANDAGE_THRESHOLD_RATIO: float = 0.75

# Auto-peek / cover lean & gyroscope constants
const PEEK_FORWARD_DIST: float = 1.05
const PEEK_SHOULDER_OFFSET: float = 0.48
const PEEK_CORNER_DIST: float = 1.35
const PEEK_MAX_SPEED: float = 1.2
const PEEK_CAMERA_OFFSET_X: float = 0.28
const PEEK_CAMERA_ROLL_DEG: float = 8.5
const MASK_COVER_CHECK: int = GameConstants.LAYER_WORLD_STATIC | GameConstants.LAYER_DESTRUCTIBLE
const GYRO_DEADZONE_RAD_S: float = 0.012

# Foliage stealth & rustling constants
const FOLIAGE_CHECK_INTERVAL: float = 0.15
const FOLIAGE_RUSTLE_COOLDOWN: float = 0.85
const FOLIAGE_SPEED_MULT: float = 0.85
const FOLIAGE_RUSTLE_MIN_SPEED: float = 0.4

# Tactical ping & binocular constants
const TACTICAL_PING_RANGE: float = 140.0
const MORTAR_BINOCULAR_FOV: float = 42.0

const DRAG_REVIVE_RANGE: float = 2.6
const AIM_ASSIST_CONE_DEG: float = 4.5
const AIM_ASSIST_MAX_DIST: float = 68.0

@export var max_hp: float = 100.0
var current_hp: float = 100.0
var max_stamina: float = 100.0
var current_stamina: float = 100.0
var suppression: float = 0.0

var stance: int = GameConstants.Stance.STANDING
var is_cover_mounted: bool = false
var is_downed: bool = false
var is_ads: bool = false

var collision_shape: CollisionShape3D = null
var capsule_shape: CapsuleShape3D = null
var head_pivot: Node3D = null
var camera: Camera3D = null
var weapon_system: WeaponSystem = null
var damageable: DamageableComponent = null

# Movement & Tactical Posture state
var _is_sprinting: bool = false
var _prev_sprint_intent: bool = false
var _crouch_toggled: bool = false

var _vault_timer: float = 0.0
var _vault_start_pos: Vector3 = Vector3.ZERO
var _vault_mid_pos: Vector3 = Vector3.ZERO
var _vault_end_pos: Vector3 = Vector3.ZERO

var _stamina_regen_delay: float = 0.0
var _last_emitted_stamina: float = 100.0
var _last_emitted_stance: int = GameConstants.Stance.STANDING
var _last_emitted_mounted: bool = false
var _footstep_dist: float = 0.0
var _was_on_floor: bool = true
var _last_air_vy: float = 0.0
var _prone_crawl_dist: float = 0.0
var _exertion_audio_timer: float = 0.0
var _last_health_audio_ratio: float = 1.0
var _last_health_audio_downed: bool = false

# Auto-Peek / Manual Lean state
var _lean_ratio: float = 0.0
var _last_emitted_lean: float = 0.0
var _manual_lean_dir: int = 0
var _touch_lean_left_held: bool = false
var _touch_lean_right_held: bool = false
var _touch_lean_from_state: bool = false
var _kb_lean_active: bool = false

# Foliage Stealth & Rustle state
var _in_foliage: bool = false
var _stealth_factor: float = 1.0
var _foliage_check_timer: float = 0.0
var _foliage_rustle_cooldown: float = 0.0
var _last_emitted_in_foliage: bool = false
var _last_emitted_stealth: float = -1.0

# Self-Bandage state
var _bandage_progress: float = 0.0
var _pre_bandage_stance: int = GameConstants.Stance.STANDING
var _bandage_sfx_timer: float = 0.0
var _last_emitted_bandage_active: bool = false
var _last_emitted_bandage_progress: float = -1.0
var _last_emitted_can_bandage: bool = false

# 1-Tap Tactical Ping state
var _has_active_ping: bool = false
var _active_ping_timer: float = 0.0

# Mortar input lock & ADS single source of truth
var _mortar_active: bool = false
var _mortar_fire_lockout: bool = false
var _auto_ads_from_fire: bool = false
var _level_builder: Node = null
var _mortar_designator: MortarDesignator = null

# Stage B Cinematic lock & semi-free look state
var _cinematic_locked: bool = false
var _cinematic_semi_free_look: bool = false
var _cinematic_max_yaw_rad: float = deg_to_rad(GameConstants.CINEMATIC_FP_MAX_YAW_DEG)
var _cinematic_max_pitch_rad: float = deg_to_rad(GameConstants.CINEMATIC_FP_MAX_PITCH_DEG)
var _cinematic_base_yaw_rad: float = 0.0
var _cinematic_base_pitch_rad: float = 0.0
var _cinematic_look_yaw_offset: float = 0.0
var _cinematic_look_pitch_offset: float = 0.0

# Health, Suppression & Shake
var _time_since_damage: float = 10.0
var _last_damage_origin: Vector3 = Vector3.ZERO
var _suppression_hold: float = 0.0
var _last_emitted_suppression: float = 0.0
var _shake_trauma: float = 0.0
var _shake_time: float = 0.0
var _fire_shake_trauma: float = 0.0
var _fire_shake_time: float = 0.0
var _fire_fov_punch_deg: float = 0.0
var _last_applied_fov_punch_deg: float = 0.0
var _camera_roll_rad: float = 0.0
var _frame_look_delta: Vector2 = Vector2.ZERO
var _recoil_pitch_offset: float = 0.0
var _recoil_yaw_offset: float = 0.0
var _recoil_recover_delay: float = 0.0

# Drag-and-Revive state
var _dragging_target: Node3D = null
var _revive_progress: float = 0.0
var _last_prompt_visible: bool = false
var _last_prompt_callsign: String = ""
var _last_prompt_dragging: bool = false
var _last_prompt_progress: float = -1.0

# Touch bridge state
var _touch_move: Vector2 = Vector2.ZERO
var _touch_sprinting: bool = false
var _touch_firing: bool = false
var _touch_ads: bool = false
var _touch_ads_held: bool = false
var _touch_interact_held: bool = false
var _pending_jump_press: bool = false
var _pending_crouch_press: bool = false
var _pending_prone_press: bool = false
var _pending_bandage_press: bool = false
var _pending_ping_press: bool = false

# Deterministic test simulation hooks
var _use_simulated_input: bool = false
var _sim_move: Vector2 = Vector2.ZERO
var _sim_sprint: bool = false
var _sim_crouch: bool = false
var _sim_prev_crouch: bool = false
var _sim_fire: bool = false
var _sim_ads: bool = false
var _sim_interact: bool = false
var _sim_gyro_active: bool = false
var _sim_gyro_vec: Vector3 = Vector3.ZERO
var _prev_want_fire: bool = false
var _prev_want_ads: bool = false

var _signals_connected: bool = false
var _cached_eb: Node = null
var _cached_audio: Node = null
var _cached_state: Node = null


func _get_prop_bool(obj: Object, prop: String, fallback: bool = false) -> bool:
	if obj == null:
		return fallback
	var v: Variant = obj.get(prop)
	if v == null:
		return fallback
	return bool(v)


func _get_prop_float(obj: Object, prop: String, fallback: float = 0.0) -> float:
	if obj == null:
		return fallback
	var v: Variant = obj.get(prop)
	if v == null:
		return fallback
	return float(v)


func _get_prop_int(obj: Object, prop: String, fallback: int = 0) -> int:
	if obj == null:
		return fallback
	var v: Variant = obj.get(prop)
	if v == null:
		return fallback
	return int(v)


func _eb() -> Node:
	if not is_instance_valid(_cached_eb):
		if not is_inside_tree():
			return null
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_eb = tree.root.get_node_or_null("EventBus")
	return _cached_eb


func _audio() -> Node:
	if not is_instance_valid(_cached_audio):
		if not is_inside_tree():
			return null
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_audio = tree.root.get_node_or_null("AudioManager")
	return _cached_audio


func _state() -> Node:
	if not is_instance_valid(_cached_state):
		if not is_inside_tree():
			return null
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_state = tree.root.get_node_or_null("CampaignState")
	return _cached_state


func _ready() -> void:
	collision_layer = GameConstants.LAYER_PLAYER
	collision_mask = GameConstants.MASK_PLAYER_MOVE
	floor_stop_on_slope = true
	floor_constant_speed = true
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.25

	if not is_in_group("player"):
		add_to_group("player")

	_build_player_rig()
	_connect_signals()

	current_hp = max_hp
	current_stamina = max_stamina
	_stealth_factor = _compute_stealth_factor()
	_last_emitted_in_foliage = _in_foliage
	_last_emitted_stealth = _stealth_factor
	_last_emitted_can_bandage = _can_bandage()
	_sync_health_audio(true)

	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("player_health_changed", current_hp, max_hp, Vector3.ZERO)
		eb.emit_signal("player_stamina_changed", current_stamina, max_stamina)
		eb.emit_signal("player_stance_changed", stance, is_cover_mounted)
		if eb.has_signal("player_stealth_changed"):
			eb.emit_signal("player_stealth_changed", _in_foliage, _stealth_factor)
		if eb.has_signal("player_bandage_changed"):
			eb.emit_signal("player_bandage_changed", false, 0.0, _last_emitted_can_bandage)
		if eb.has_signal("player_lean_changed"):
			eb.emit_signal("player_lean_changed", 0.0)


func _exit_tree() -> void:
	_disconnect_signals()
	if is_instance_valid(weapon_system) and weapon_system.recoil_kick_applied.is_connected(_on_weapon_recoil_kick):
		weapon_system.recoil_kick_applied.disconnect(_on_weapon_recoil_kick)
	if is_instance_valid(damageable):
		if damageable.damaged.is_connected(_on_damageable_damaged):
			damageable.damaged.disconnect(_on_damageable_damaged)
		if damageable.died.is_connected(_on_damageable_died):
			damageable.died.disconnect(_on_damageable_died)
	reset_recoil_offset()
	_fire_shake_trauma = 0.0
	_fire_shake_time = 0.0
	_fire_fov_punch_deg = 0.0
	_last_applied_fov_punch_deg = 0.0
	_manual_lean_dir = 0
	_touch_lean_left_held = false
	_touch_lean_right_held = false
	_touch_lean_from_state = false
	_kb_lean_active = false
	_auto_ads_from_fire = false
	_sim_gyro_active = false
	_sim_gyro_vec = Vector3.ZERO
	_was_on_floor = true
	_last_air_vy = 0.0
	_prone_crawl_dist = 0.0
	_exertion_audio_timer = 0.0
	_last_health_audio_ratio = 1.0
	_last_health_audio_downed = false
	_has_active_ping = false
	_active_ping_timer = 0.0
	_dragging_target = null
	_cinematic_locked = false
	_cinematic_semi_free_look = false
	_cinematic_look_yaw_offset = 0.0
	_cinematic_look_pitch_offset = 0.0
	_level_builder = null
	_mortar_designator = null
	_cached_eb = null
	_cached_audio = null
	_cached_state = null


func _build_player_rig() -> void:
	collision_shape = get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collision_shape == null:
		collision_shape = CollisionShape3D.new()
		collision_shape.name = "CollisionShape3D"
		capsule_shape = CapsuleShape3D.new()
		capsule_shape.radius = CAPSULE_RADIUS
		capsule_shape.height = STAND_HEIGHT
		collision_shape.shape = capsule_shape
		collision_shape.position = Vector3(0.0, STAND_HEIGHT * 0.5, 0.0)
		add_child(collision_shape)
	elif collision_shape.shape is CapsuleShape3D:
		capsule_shape = collision_shape.shape as CapsuleShape3D
		capsule_shape.radius = minf(capsule_shape.radius, CAPSULE_RADIUS)

	head_pivot = get_node_or_null("HeadPivot") as Node3D
	if head_pivot == null:
		head_pivot = Node3D.new()
		head_pivot.name = "HeadPivot"
		head_pivot.position = Vector3(0.0, HEAD_Y_STAND, 0.0)
		add_child(head_pivot)

	camera = head_pivot.get_node_or_null("Camera3D") as Camera3D
	if camera == null:
		camera = Camera3D.new()
		camera.name = "Camera3D"
		var init_fov: float = clampf(
			_get_prop_float(_state(), "camera_fov", GameConstants.BASE_FOV),
			GameConstants.MIN_CAMERA_FOV,
			GameConstants.MAX_CAMERA_FOV
		)
		camera.fov = init_fov
		camera.near = 0.05
		camera.far = 450.0
		camera.current = true
		head_pivot.add_child(camera)

	weapon_system = camera.get_node_or_null("WeaponSystem") as WeaponSystem
	if weapon_system == null:
		weapon_system = WeaponSystem.new()
		weapon_system.name = "WeaponSystem"
		camera.add_child(weapon_system)
	weapon_system.set_player_exclude_rid(get_rid())
	if not weapon_system.recoil_kick_applied.is_connected(_on_weapon_recoil_kick):
		weapon_system.recoil_kick_applied.connect(_on_weapon_recoil_kick)

	damageable = get_node_or_null("DamageableComponent") as DamageableComponent
	if damageable == null:
		damageable = DamageableComponent.new()
		damageable.name = "DamageableComponent"
		damageable.max_hp = max_hp
		damageable.current_hp = max_hp
		damageable.faction = GameConstants.FACTION_VN
		damageable.display_name = "QUAN-31"
		add_child(damageable)
	if not damageable.damaged.is_connected(_on_damageable_damaged):
		damageable.damaged.connect(_on_damageable_damaged)
	if not damageable.died.is_connected(_on_damageable_died):
		damageable.died.connect(_on_damageable_died)


func _get_event_bus_signal_pairs() -> Array:
	return [
		["touch_move_vector", _on_touch_move_vector],
		["touch_look_delta", _on_touch_look_delta],
		["touch_fire_state", _on_touch_fire_state],
		["touch_ads_toggled", _on_touch_ads_toggled],
		["touch_ads_state", _on_touch_ads_state],
		["touch_reload_pressed", _on_touch_reload_pressed],
		["touch_crouch_pressed", _on_touch_crouch_pressed],
		["touch_prone_pressed", _on_touch_prone_pressed],
		["touch_jump_vault_pressed", _on_touch_jump_vault_pressed],
		["touch_weapon_slot_pressed", _on_touch_weapon_slot_pressed],
		["touch_frag_pressed", _on_touch_frag_pressed],
		["touch_smoke_pressed", _on_touch_smoke_pressed],
		["touch_interact_state", _on_touch_interact_state],
		["touch_ping_pressed", _on_touch_ping_pressed],
		["touch_bandage_pressed", _on_touch_bandage_pressed],
		["touch_lean_left_state", _on_touch_lean_left_state],
		["touch_lean_right_state", _on_touch_lean_right_state],
		["touch_lean_toggled", _on_touch_lean_toggled],
		["mortar_designator_toggled", _on_mortar_designator_toggled],
		["weapon_reload_started", _on_weapon_reload_started],
	]


func _connect_signals() -> void:
	if _signals_connected:
		return
	var eb: Node = _eb()
	if eb == null:
		return
	var pairs: Array = _get_event_bus_signal_pairs()
	for pair_item in pairs:
		var pair: Array = pair_item as Array
		var sig_name: String = str(pair[0])
		var cb: Callable = pair[1] as Callable
		if eb.has_signal(sig_name) and not eb.is_connected(sig_name, cb):
			eb.connect(sig_name, cb)
	_signals_connected = true


func _disconnect_signals() -> void:
	if not _signals_connected:
		return
	var eb: Node = _eb()
	if eb != null and is_instance_valid(eb):
		var pairs: Array = _get_event_bus_signal_pairs()
		for pair_item in pairs:
			var pair: Array = pair_item as Array
			var sig_name: String = str(pair[0])
			var cb: Callable = pair[1] as Callable
			if eb.has_signal(sig_name) and eb.is_connected(sig_name, cb):
				eb.disconnect(sig_name, cb)
	_signals_connected = false


func _unhandled_input(event: InputEvent) -> void:
	if _use_simulated_input:
		return

	if event is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			var mm: InputEventMouseMotion = event as InputEventMouseMotion
			_apply_look_delta(mm.relative * 0.16, false)
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var cs: Node = _state()
			var touch_on: bool = _get_prop_bool(cs, "show_touch_controls", true)
			if not touch_on and DisplayServer.get_name() != "headless":
				if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
					Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and ke.keycode == KEY_ESCAPE and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _physics_process(delta: float) -> void:
	if _cinematic_locked:
		_process_cinematic_locked_state(delta)
		return

	_poll_discrete_actions()
	_update_active_ping_timer(delta)
	_update_health_and_suppression(delta)

	if is_downed:
		_process_downed_state(delta)
		_poll_foliage_cover(delta)
		_update_stealth_and_rustle(delta)
		_update_auto_peek(delta)
		_sync_camera_and_viewmodel(delta)
		return

	if _pending_ping_press:
		_pending_ping_press = false
		_execute_tactical_ping()

	_process_gyroscope(delta)
	_update_drag_and_revive(delta)
	_update_bandaging(delta)
	_poll_foliage_cover(delta)

	if stance == GameConstants.Stance.VAULTING:
		_process_vaulting(delta)
	else:
		_process_locomotion(delta)

	_update_stealth_and_rustle(delta)
	_update_cover_mount()
	_update_stance_signals()
	_sync_weapon_controls()
	_update_auto_peek(delta)
	_update_recoil_recovery(delta)
	_sync_camera_and_viewmodel(delta)
	_frame_look_delta = Vector2.ZERO


# --- Public API & Test Hooks ---

func set_simulated_input(move_vec: Vector2, sprint: bool, crouch: bool, fire: bool, ads: bool) -> void:
	_use_simulated_input = true
	_sim_move = move_vec
	_sim_sprint = sprint
	if crouch and not _sim_prev_crouch:
		_pending_crouch_press = true
	elif not crouch and _sim_prev_crouch:
		_crouch_toggled = false
	_sim_prev_crouch = crouch
	_sim_crouch = crouch
	_sim_fire = fire
	_sim_ads = ads
	if is_instance_valid(weapon_system) and not is_downed and not _mortar_active and not _cinematic_locked and stance != GameConstants.Stance.BANDAGING:
		var auto_ads_enabled: bool = _get_prop_bool(_state(), "auto_ads_on_fire", true)
		var can_auto_ads: bool = (
			auto_ads_enabled
			and fire
			and stance != GameConstants.Stance.VAULTING
			and stance != GameConstants.Stance.DRAGGING_ALLY
			and not weapon_system.is_reloading
			and not weapon_system.is_drawing_weapon()
		)
		if sprint and not fire:
			weapon_system.cancel_buffered_ads_tap()
		_prev_want_fire = fire
		weapon_system.set_firing(fire)
		var tap_ads_active: bool = (
			auto_ads_enabled
			and not sprint
			and stance != GameConstants.Stance.VAULTING
			and stance != GameConstants.Stance.DRAGGING_ALLY
			and not weapon_system.is_reloading
			and not weapon_system.is_drawing_weapon()
			and (weapon_system.has_buffered_ads_tap_shot() or weapon_system.is_ads_tap_hold_active())
		)
		if can_auto_ads or tap_ads_active:
			_is_sprinting = false
		_auto_ads_from_fire = (can_auto_ads or tap_ads_active) and not ads
		var eff_ads: bool = (ads or _auto_ads_from_fire) and not weapon_system.is_reloading and not _is_sprinting
		_prev_want_ads = eff_ads
		is_ads = eff_ads
		weapon_system.set_ads(eff_ads)


func clear_simulated_input() -> void:
	_use_simulated_input = false
	_sim_move = Vector2.ZERO
	_sim_sprint = false
	_sim_crouch = false
	_sim_prev_crouch = false
	_sim_fire = false
	_sim_ads = false
	_sim_interact = false
	_auto_ads_from_fire = false


func trigger_simulated_jump() -> void:
	_pending_jump_press = true


func trigger_simulated_prone() -> void:
	_pending_prone_press = true


func trigger_simulated_bandage() -> void:
	_pending_bandage_press = true


func trigger_simulated_ping() -> void:
	_pending_ping_press = true


func set_simulated_interact(holding: bool) -> void:
	_sim_interact = holding


func set_simulated_gyro(vec: Vector3) -> void:
	_sim_gyro_active = true
	_sim_gyro_vec = vec


func clear_simulated_gyro() -> void:
	_sim_gyro_active = false
	_sim_gyro_vec = Vector3.ZERO


func set_simulated_lean(dir: int) -> void:
	_manual_lean_dir = clampi(dir, -1, 1)


func get_manual_lean_dir() -> int:
	return _manual_lean_dir


func set_level_builder(lb: Node) -> void:
	_level_builder = lb


func set_mortar_designator(md: MortarDesignator) -> void:
	_mortar_designator = md


func set_cinematic_lock(
	locked: bool,
	allow_semi_free_look: bool = false,
	max_yaw_deg: float = GameConstants.CINEMATIC_FP_MAX_YAW_DEG,
	max_pitch_deg: float = GameConstants.CINEMATIC_FP_MAX_PITCH_DEG
) -> void:
	if locked:
		_cinematic_locked = true
		_cinematic_semi_free_look = allow_semi_free_look
		_cinematic_max_yaw_rad = deg_to_rad(clampf(max_yaw_deg, 0.0, GameConstants.CINEMATIC_FP_MAX_YAW_DEG))
		_cinematic_max_pitch_rad = deg_to_rad(clampf(max_pitch_deg, 0.0, GameConstants.CINEMATIC_FP_MAX_PITCH_DEG))
		_cinematic_base_yaw_rad = rotation.y
		_cinematic_base_pitch_rad = head_pivot.rotation.x if is_instance_valid(head_pivot) else 0.0
		_cinematic_look_yaw_offset = 0.0
		_cinematic_look_pitch_offset = 0.0

		_is_sprinting = false
		_prev_sprint_intent = false
		is_cover_mounted = false
		velocity = Vector3.ZERO
		_touch_firing = false
		_touch_ads_held = false
		_prev_want_fire = false
		_manual_lean_dir = 0
		_touch_lean_left_held = false
		_touch_lean_right_held = false
		_touch_lean_from_state = false
		_kb_lean_active = false
		_pending_jump_press = false
		_pending_crouch_press = false
		_pending_prone_press = false
		_pending_bandage_press = false
		_pending_ping_press = false
		_force_drop_ads()
		if is_instance_valid(weapon_system):
			weapon_system.set_firing(false)
			weapon_system.set_ads(false)
			weapon_system.set_actions_blocked(true)
	else:
		_cinematic_locked = false
		_cinematic_semi_free_look = false
		_cinematic_look_yaw_offset = 0.0
		_cinematic_look_pitch_offset = 0.0
		_prev_want_fire = false
		_prev_want_ads = false
		_pending_jump_press = false
		_pending_crouch_press = false
		_pending_prone_press = false
		_pending_bandage_press = false
		_pending_ping_press = false
		if is_instance_valid(weapon_system):
			var still_blocked: bool = (
				is_downed
				or _mortar_active
				or stance == GameConstants.Stance.VAULTING
				or stance == GameConstants.Stance.DRAGGING_ALLY
				or stance == GameConstants.Stance.BANDAGING
			)
			weapon_system.set_actions_blocked(still_blocked)


func is_cinematic_locked() -> bool:
	return _cinematic_locked


func is_cinematic_semi_free_look() -> bool:
	return _cinematic_locked and _cinematic_semi_free_look


func get_camera() -> Camera3D:
	return camera


func get_weapon_system() -> WeaponSystem:
	return weapon_system


func get_damageable() -> DamageableComponent:
	return damageable


func get_stance() -> int:
	return stance


func is_sprinting() -> bool:
	return _is_sprinting


func is_auto_ads_from_fire() -> bool:
	return _auto_ads_from_fire


func is_prone() -> bool:
	return stance == GameConstants.Stance.PRONE


func is_bandaging() -> bool:
	return stance == GameConstants.Stance.BANDAGING


func is_in_foliage() -> bool:
	return _in_foliage


func get_stealth_factor() -> float:
	return _stealth_factor


func get_lean_ratio() -> float:
	return _lean_ratio


func can_self_bandage() -> bool:
	return _can_bandage()


func get_bandage_progress() -> float:
	return _bandage_progress


func add_suppression(amount: float) -> void:
	if amount <= 0.0:
		return
	suppression = clampf(suppression + amount, 0.0, 1.0)
	_suppression_hold = 1.2
	_emit_suppression_if_changed(true)


func apply_camera_shake(trauma: float) -> void:
	if trauma <= 0.0:
		return
	_shake_trauma = clampf(_shake_trauma + trauma, 0.0, 1.0)


func apply_fire_gunfeel(weapon_id: String, stance_mult: float = 1.0) -> void:
	var mult: float = clampf(stance_mult, 0.35, 1.25)
	var base_trauma: float = 0.24
	var base_fov_punch: float = -1.25
	match weapon_id:
		GameConstants.WEAPON_K54:
			base_trauma = 0.14
			base_fov_punch = -0.75
		GameConstants.WEAPON_AKM:
			base_trauma = 0.24
			base_fov_punch = -1.25
		GameConstants.WEAPON_RPD:
			base_trauma = 0.26
			base_fov_punch = -1.35
		GameConstants.WEAPON_M79:
			base_trauma = 0.36
			base_fov_punch = -1.65
		GameConstants.WEAPON_B41:
			base_trauma = 0.45
			base_fov_punch = -1.95
	var target_trauma: float = base_trauma * mult
	if _fire_shake_trauma < target_trauma:
		_fire_shake_trauma = target_trauma
	else:
		_fire_shake_trauma = minf(_fire_shake_trauma + target_trauma * 0.28, 0.55)
	var target_fov_punch: float = base_fov_punch * mult
	if _fire_fov_punch_deg > target_fov_punch:
		_fire_fov_punch_deg = target_fov_punch
	else:
		_fire_fov_punch_deg = maxf(_fire_fov_punch_deg + target_fov_punch * 0.18, -2.20)


func get_fire_fov_punch_deg() -> float:
	return _fire_fov_punch_deg


func get_fire_shake_trauma() -> float:
	return _fire_shake_trauma


func get_recoil_pitch_offset_deg() -> float:
	return rad_to_deg(_recoil_pitch_offset)


func reset_recoil_offset() -> void:
	_recoil_pitch_offset = 0.0
	_recoil_yaw_offset = 0.0
	_recoil_recover_delay = 0.0


func revive_player(by_callsign: String = "MINH-33") -> void:
	if not is_downed:
		return
	is_downed = false
	stance = GameConstants.Stance.STANDING
	_crouch_toggled = false
	_is_sprinting = false
	_touch_ads_held = false
	_auto_ads_from_fire = false
	_manual_lean_dir = 0
	_touch_lean_left_held = false
	_touch_lean_right_held = false
	_touch_lean_from_state = false
	_kb_lean_active = false
	reset_recoil_offset()
	_fire_shake_trauma = 0.0
	_fire_fov_punch_deg = 0.0
	_last_applied_fov_punch_deg = 0.0
	_bandage_progress = 0.0
	_pre_bandage_stance = GameConstants.Stance.STANDING
	_was_on_floor = is_on_floor()
	_last_air_vy = 0.0
	_prone_crawl_dist = 0.0
	if is_instance_valid(damageable):
		damageable.is_dead = false
		damageable.current_hp = max_hp * 0.60
		current_hp = damageable.current_hp
	else:
		current_hp = max_hp * 0.60

	if is_instance_valid(weapon_system) and not _mortar_active:
		weapon_system.set_actions_blocked(false)
	var au: Node = _audio()
	if au != null:
		au.call("play_revive_sound", true)
	_sync_health_audio(true)
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("player_health_changed", current_hp, max_hp, Vector3.ZERO)
		eb.emit_signal("player_revived", by_callsign)
	_emit_bandage_state_if_changed(true)
	_update_stance_signals()


func export_checkpoint_state() -> Dictionary:
	return {
		"pos": [global_position.x, global_position.y, global_position.z],
		"yaw": rotation.y,
		"hp": current_hp,
		"max_hp": max_hp,
		"weapon": weapon_system.export_checkpoint_state() if is_instance_valid(weapon_system) else {},
	}


func restore_checkpoint_state(data: Dictionary) -> bool:
	if data.is_empty():
		return false

	# Revive / un-down & clear transient combat, locomotion, recoil, lean & gadget state
	is_downed = false
	stance = GameConstants.Stance.STANDING
	_crouch_toggled = false
	_is_sprinting = false
	_prev_sprint_intent = false
	is_cover_mounted = false
	velocity = Vector3.ZERO
	_vault_timer = 0.0
	_was_on_floor = true
	_last_air_vy = 0.0
	_prone_crawl_dist = 0.0
	_footstep_dist = 0.0
	_pending_jump_press = false
	_pending_crouch_press = false
	_pending_prone_press = false
	_pending_bandage_press = false
	_pending_ping_press = false

	reset_recoil_offset()
	_lean_ratio = 0.0
	_last_emitted_lean = 0.0
	_manual_lean_dir = 0
	_touch_lean_left_held = false
	_touch_lean_right_held = false
	_touch_lean_from_state = false
	_kb_lean_active = false

	_bandage_progress = 0.0
	_pre_bandage_stance = GameConstants.Stance.STANDING
	_dragging_target = null
	_revive_progress = 0.0
	suppression = 0.0
	_suppression_hold = 0.0
	_shake_trauma = 0.0
	_fire_shake_trauma = 0.0
	_fire_fov_punch_deg = 0.0
	_last_applied_fov_punch_deg = 0.0
	_camera_roll_rad = 0.0
	_time_since_damage = 10.0
	current_stamina = max_stamina
	_stamina_regen_delay = 0.0

	var md: MortarDesignator = _resolve_mortar_designator()
	if is_instance_valid(md) and md.is_active:
		md.cancel_designator()
	_mortar_active = false
	_mortar_fire_lockout = false
	_cinematic_locked = false
	_cinematic_semi_free_look = false
	_cinematic_look_yaw_offset = 0.0
	_cinematic_look_pitch_offset = 0.0
	_touch_ads_held = false
	_force_drop_ads()

	# Restore position & yaw (accepts both nested "pos"/"yaw" and flat "player_pos"/"player_yaw")
	var pos_v: Variant = data.get("pos", data.get("player_pos", null))
	if pos_v is Vector3:
		global_position = pos_v as Vector3
	elif pos_v is Array and (pos_v as Array).size() >= 3:
		var parr: Array = pos_v as Array
		global_position = Vector3(float(parr[0]), float(parr[1]), float(parr[2]))

	var yaw_val: float = float(data.get("yaw", data.get("player_yaw", rotation.y)))
	rotation = Vector3(0.0, yaw_val, 0.0)
	if is_instance_valid(head_pivot):
		head_pivot.rotation = Vector3.ZERO
		head_pivot.position = Vector3(0.0, HEAD_Y_STAND, 0.0)
	if capsule_shape != null and is_instance_valid(collision_shape):
		capsule_shape.height = STAND_HEIGHT
		collision_shape.position.y = STAND_HEIGHT * 0.5

	# Restore HP (strictly clamped >= 45% max_hp so player never respawns dead on checkpoint reload)
	max_hp = maxf(float(data.get("max_hp", max_hp)), 1.0)
	var raw_hp: float = float(data.get("hp", data.get("player_hp", max_hp)))
	current_hp = clampf(raw_hp, max_hp * 0.45, max_hp)
	if is_instance_valid(damageable):
		damageable.max_hp = max_hp
		damageable.current_hp = current_hp
		damageable.is_dead = false

	# Restore weapon system state & unblock actions
	if is_instance_valid(weapon_system):
		weapon_system.set_actions_blocked(false)
		var weapon_v: Variant = data.get("weapon", null)
		if weapon_v is Dictionary and not (weapon_v as Dictionary).is_empty():
			weapon_system.restore_checkpoint_state(weapon_v as Dictionary)
		elif data.has("weapon_slots") or data.has("ammo_store"):
			weapon_system.restore_checkpoint_state(data)

	_sync_health_audio(true)
	_emit_suppression_if_changed(true)
	_emit_bandage_state_if_changed(true)
	_emit_drag_prompt(false, "", 0.0, false)

	_last_emitted_stance = stance
	_last_emitted_mounted = is_cover_mounted
	_last_emitted_stamina = current_stamina
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("player_health_changed", current_hp, max_hp, Vector3.ZERO)
		eb.emit_signal("player_stamina_changed", current_stamina, max_stamina)
		eb.emit_signal("player_stance_changed", stance, is_cover_mounted)
		if eb.has_signal("player_lean_changed"):
			eb.emit_signal("player_lean_changed", 0.0)
	return true


# --- Internal Locomotion, Prone, Vault, Auto-Peek & Cover Mount ---

func _poll_discrete_actions() -> void:
	if is_downed:
		_pending_jump_press = false
		_pending_crouch_press = false
		_pending_prone_press = false
		_pending_bandage_press = false
		_pending_ping_press = false
		return

	if not _use_simulated_input:
		if InputMap.has_action("jump") and Input.is_action_just_pressed("jump"):
			_pending_jump_press = true
		if InputMap.has_action("crouch") and Input.is_action_just_pressed("crouch"):
			_pending_crouch_press = true
		if InputMap.has_action("prone") and Input.is_action_just_pressed("prone"):
			_pending_prone_press = true
		if InputMap.has_action("bandage") and Input.is_action_just_pressed("bandage"):
			_pending_bandage_press = true
		if InputMap.has_action("tactical_ping") and Input.is_action_just_pressed("tactical_ping"):
			_pending_ping_press = true
		if InputMap.has_action("reload") and Input.is_action_just_pressed("reload"):
			_handle_reload_request()
		if InputMap.has_action("throw_frag") and Input.is_action_just_pressed("throw_frag"):
			if not _mortar_active and stance != GameConstants.Stance.BANDAGING and is_instance_valid(weapon_system):
				weapon_system.throw_frag()
		if InputMap.has_action("throw_smoke") and Input.is_action_just_pressed("throw_smoke"):
			if not _mortar_active and stance != GameConstants.Stance.BANDAGING and is_instance_valid(weapon_system):
				weapon_system.throw_smoke()
		if InputMap.has_action("weapon_1") and Input.is_action_just_pressed("weapon_1"):
			_handle_weapon_slot_request(0)
		if InputMap.has_action("weapon_2") and Input.is_action_just_pressed("weapon_2"):
			_handle_weapon_slot_request(1)
		if InputMap.has_action("weapon_3") and Input.is_action_just_pressed("weapon_3"):
			_handle_weapon_slot_request(2)

		var lean_hold: bool = _get_prop_bool(_state(), "lean_hold_mode", false)
		var has_lean_l: bool = InputMap.has_action("lean_left")
		var has_lean_r: bool = InputMap.has_action("lean_right")
		if lean_hold:
			var kb_l: bool = has_lean_l and Input.is_action_pressed("lean_left")
			var kb_r: bool = has_lean_r and Input.is_action_pressed("lean_right")
			if kb_l and not kb_r:
				_manual_lean_dir = -1
				_kb_lean_active = true
			elif kb_r and not kb_l:
				_manual_lean_dir = 1
				_kb_lean_active = true
			else:
				if _kb_lean_active:
					if _touch_lean_left_held:
						_manual_lean_dir = -1
					elif _touch_lean_right_held:
						_manual_lean_dir = 1
					else:
						_manual_lean_dir = 0
				_kb_lean_active = false
		else:
			_kb_lean_active = false
			if has_lean_l and Input.is_action_just_pressed("lean_left"):
				_manual_lean_dir = 0 if _manual_lean_dir == -1 else -1
			if has_lean_r and Input.is_action_just_pressed("lean_right"):
				_manual_lean_dir = 0 if _manual_lean_dir == 1 else 1


func _handle_reload_request() -> void:
	if is_downed or stance == GameConstants.Stance.BANDAGING:
		return
	var md: MortarDesignator = _resolve_mortar_designator()
	if _mortar_active or (is_instance_valid(md) and md.is_active):
		if is_instance_valid(md):
			md.cancel_designator()
		_mortar_active = false
		return
	if is_instance_valid(weapon_system):
		_force_drop_ads()
		weapon_system.start_reload()


func _handle_weapon_slot_request(slot_index: int) -> void:
	if is_downed or stance == GameConstants.Stance.BANDAGING:
		return
	var md: MortarDesignator = _resolve_mortar_designator()
	if _mortar_active or (is_instance_valid(md) and md.is_active):
		if is_instance_valid(md):
			md.cancel_designator()
		_mortar_active = false
	if is_instance_valid(weapon_system):
		_force_drop_ads()
		weapon_system.equip_slot(slot_index)


func _read_move_inputs() -> Dictionary:
	if _use_simulated_input:
		return {
			"move": _sim_move.limit_length(1.0),
			"sprint": _sim_sprint,
			"interact": _sim_interact,
		}

	var kb_move: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var combined_move: Vector2 = kb_move if kb_move.length_squared() > 0.01 else _touch_move
	combined_move = combined_move.limit_length(1.0)
	var sprint_req: bool = (InputMap.has_action("sprint") and Input.is_action_pressed("sprint")) or _touch_sprinting
	var interact_req: bool = (InputMap.has_action("interact") and Input.is_action_pressed("interact")) or _touch_interact_held
	return {
		"move": combined_move,
		"sprint": sprint_req,
		"interact": interact_req,
	}


func _process_locomotion(delta: float) -> void:
	var inp: Dictionary = _read_move_inputs()
	var move_vec: Vector2 = inp.get("move", Vector2.ZERO) as Vector2
	var sprint_req: bool = bool(inp.get("sprint", false))

	var fwd_flat: Vector3 = -global_transform.basis.z
	fwd_flat.y = 0.0
	if fwd_flat.length_squared() > 0.0001:
		fwd_flat = fwd_flat.normalized()
	else:
		fwd_flat = Vector3.FORWARD

	var right_flat: Vector3 = global_transform.basis.x
	right_flat.y = 0.0
	if right_flat.length_squared() > 0.0001:
		right_flat = right_flat.normalized()
	else:
		right_flat = Vector3.RIGHT

	var wish_dir: Vector3 = right_flat * move_vec.x + (-fwd_flat) * move_vec.y
	if wish_dir.length_squared() > 1.0:
		wish_dir = wish_dir.normalized()

	var is_dragging: bool = (stance == GameConstants.Stance.DRAGGING_ALLY)
	var is_bandaging_now: bool = (stance == GameConstants.Stance.BANDAGING)
	var forward_moving: bool = (move_vec.y < -0.15) if not _use_simulated_input else (move_vec.length() > 0.25)
	var sprint_intent: bool = sprint_req and forward_moving
	var sprint_just_started: bool = sprint_intent and not _prev_sprint_intent and not _sim_crouch

	# Handle Prone toggle (Z / touch_prone_pressed)
	if _pending_prone_press:
		_pending_prone_press = false
		if not is_dragging and not is_bandaging_now:
			if stance == GameConstants.Stance.PRONE:
				if _has_headroom(STAND_HEIGHT):
					stance = GameConstants.Stance.STANDING
					_crouch_toggled = false
				elif _has_headroom(CROUCH_HEIGHT):
					stance = GameConstants.Stance.CROUCHING
					_crouch_toggled = true
			elif velocity.y <= 1.5:
				stance = GameConstants.Stance.PRONE
				_crouch_toggled = false
				_is_sprinting = false
				is_cover_mounted = false

	# Handle Crouch toggle (NO arcade Slide: crouch while sprinting stops sprint & enters tactical CROUCHING)
	if _pending_crouch_press:
		_pending_crouch_press = false
		if not is_dragging and not is_bandaging_now:
			if stance == GameConstants.Stance.CROUCHING:
				if _has_headroom(STAND_HEIGHT):
					stance = GameConstants.Stance.STANDING
					_crouch_toggled = false
			elif stance == GameConstants.Stance.PRONE:
				if _has_headroom(CROUCH_HEIGHT):
					stance = GameConstants.Stance.CROUCHING
					_crouch_toggled = true
			else:
				_is_sprinting = false
				stance = GameConstants.Stance.CROUCHING
				_crouch_toggled = true

	# Handle Jump / Vault trigger
	if _pending_jump_press:
		_pending_jump_press = false
		if not is_dragging and not is_bandaging_now:
			if stance == GameConstants.Stance.PRONE:
				if _has_headroom(STAND_HEIGHT):
					stance = GameConstants.Stance.STANDING
					_crouch_toggled = false
				elif _has_headroom(CROUCH_HEIGHT):
					stance = GameConstants.Stance.CROUCHING
					_crouch_toggled = true
			else:
				if _has_headroom(STAND_HEIGHT) and _try_start_vault(fwd_flat):
					_prev_sprint_intent = sprint_intent
					return
				if stance == GameConstants.Stance.CROUCHING:
					if _has_headroom(STAND_HEIGHT):
						stance = GameConstants.Stance.STANDING
						_crouch_toggled = false
				if stance == GameConstants.Stance.STANDING and is_on_floor():
					velocity.y = JUMP_VELOCITY

	# Starting Sprint from Crouch/Prone smoothly stands up first (if headroom clear)
	if sprint_just_started and not is_dragging and not is_bandaging_now:
		if stance == GameConstants.Stance.CROUCHING or stance == GameConstants.Stance.PRONE:
			if _has_headroom(STAND_HEIGHT):
				stance = GameConstants.Stance.STANDING
				_crouch_toggled = false
		if is_instance_valid(weapon_system) and (weapon_system.has_buffered_ads_tap_shot() or weapon_system.is_ads_tap_hold_active()):
			weapon_system.cancel_buffered_ads_tap()
			_force_drop_ads()
		elif stance == GameConstants.Stance.STANDING and _touch_ads and not _touch_ads_held:
			_force_drop_ads()

	_prev_sprint_intent = sprint_intent

	# Gravity
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif velocity.y < 0.0:
		velocity.y = -0.1

	# Resolve tactical sprint state (strictly stamina-gated; blocked in crouch/prone/ADS/bandage/drag)
	var want_fire_now: bool = false
	if _use_simulated_input:
		want_fire_now = _sim_fire
	else:
		want_fire_now = (InputMap.has_action("fire") and Input.is_action_pressed("fire")) or _touch_firing
	if _mortar_fire_lockout:
		want_fire_now = false
	var tap_ads_holding_now: bool = (
		is_instance_valid(weapon_system)
		and (weapon_system.has_buffered_ads_tap_shot() or weapon_system.is_ads_tap_hold_active())
	)
	var auto_ads_breaks_sprint: bool = (
		(want_fire_now or tap_ads_holding_now)
		and _get_prop_bool(_state(), "auto_ads_on_fire", true)
		and not is_downed
		and not _mortar_active
		and not is_dragging
		and not is_bandaging_now
		and is_instance_valid(weapon_system)
		and not weapon_system.is_reloading
		and not weapon_system.is_drawing_weapon()
	)
	var can_sprint: bool = (
		sprint_intent
		and not is_dragging
		and not is_bandaging_now
		and not is_ads
		and not auto_ads_breaks_sprint
		and stance == GameConstants.Stance.STANDING
		and current_stamina > 4.0
		and is_on_floor()
	)
	_is_sprinting = can_sprint
	if _is_sprinting and (_touch_ads or is_ads or _auto_ads_from_fire):
		_force_drop_ads()
	_update_stamina(delta, _is_sprinting)

	var target_speed: float = WALK_SPEED
	if is_dragging:
		target_speed = DRAG_SPEED
	elif is_bandaging_now:
		var base_b_spd: float = WALK_SPEED
		if _pre_bandage_stance == GameConstants.Stance.PRONE:
			base_b_spd = PRONE_SPEED
		elif _pre_bandage_stance == GameConstants.Stance.CROUCHING:
			base_b_spd = CROUCH_SPEED
		target_speed = minf(base_b_spd, BANDAGE_MOVE_SPEED)
	elif stance == GameConstants.Stance.PRONE:
		target_speed = PRONE_SPEED
	elif stance == GameConstants.Stance.CROUCHING:
		target_speed = minf(CROUCH_SPEED, ADS_SPEED) if is_ads else CROUCH_SPEED
	elif _is_sprinting:
		target_speed = SPRINT_SPEED
	elif is_ads:
		target_speed = ADS_SPEED

	if _in_foliage:
		target_speed *= FOLIAGE_SPEED_MULT

	var target_vx: float = wish_dir.x * target_speed
	var target_vz: float = wish_dir.z * target_speed
	var rate: float = ACCEL_GROUND if wish_dir.length_squared() > 0.01 else DECEL_GROUND
	if not is_on_floor():
		rate = ACCEL_AIR

	velocity.x = lerpf(velocity.x, target_vx, minf(delta * rate, 1.0))
	velocity.z = lerpf(velocity.z, target_vz, minf(delta * rate, 1.0))

	if not _was_on_floor:
		_last_air_vy = velocity.y

	move_and_slide()

	var now_on_floor: bool = is_on_floor()
	if not _was_on_floor and now_on_floor and _last_air_vy < -2.2:
		if is_instance_valid(weapon_system):
			weapon_system.notify_landing_impact(clampf(absf(_last_air_vy) / 9.0, 0.2, 1.0))
		if _last_air_vy < -3.0:
			var land_surf: int = _detect_footstep_surface()
			var au_land: Node = _audio()
			if au_land != null:
				if au_land.has_method("play_gear_rattle"):
					au_land.call("play_gear_rattle", global_position, "land", true)
				if au_land.has_method("play_footstep"):
					au_land.call("play_footstep", global_position, land_surf, false)
	_was_on_floor = now_on_floor
	if now_on_floor:
		_last_air_vy = 0.0
	else:
		_last_air_vy = velocity.y

	# Tactical multi-surface footstep cadence & quiet prone crawl scuff
	var step_horiz: float = Vector2(velocity.x, velocity.z).length()
	if now_on_floor and not is_dragging:
		if stance == GameConstants.Stance.PRONE:
			if step_horiz > 0.35:
				_prone_crawl_dist += step_horiz * delta
				if _prone_crawl_dist >= 0.95:
					_prone_crawl_dist = 0.0
					var au_pr: Node = _audio()
					if au_pr != null and au_pr.has_method("play_gear_rattle"):
						au_pr.call("play_gear_rattle", global_position, "prone", true)
		else:
			_prone_crawl_dist = 0.0
			if step_horiz > 0.9:
				_footstep_dist += step_horiz * delta
				var stride: float = 2.05 if _is_sprinting else (1.45 if stance == GameConstants.Stance.CROUCHING else 1.70)
				if _footstep_dist >= stride:
					_footstep_dist = 0.0
					var au_fs: Node = _audio()
					if au_fs != null:
						var surf_mat: int = _detect_footstep_surface()
						au_fs.call("play_footstep", global_position, surf_mat, _is_sprinting)


func _detect_footstep_surface() -> int:
	var lb: Node = _resolve_level_builder()
	if _in_foliage:
		if is_instance_valid(lb) and lb.has_method("get_surface_material_at"):
			var fol_lb_mat: int = int(lb.call("get_surface_material_at", global_position))
			if fol_lb_mat == GameConstants.SurfaceMaterial.WATER:
				return GameConstants.SurfaceMaterial.WATER
		return GameConstants.SurfaceMaterial.FOLIAGE

	var world: World3D = get_world_3d()
	if world != null and world.direct_space_state != null:
		var from_p: Vector3 = global_position + Vector3(0.0, 0.35, 0.0)
		var to_p: Vector3 = global_position + Vector3(0.0, -0.45, 0.0)
		var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from_p, to_p, GameConstants.MASK_PLAYER_MOVE)
		rq.collide_with_bodies = true
		rq.collide_with_areas = false
		rq.exclude = [get_rid()]
		var hit: Dictionary = world.direct_space_state.intersect_ray(rq)
		if not hit.is_empty():
			var col_obj: Object = hit.get("collider", null)
			if col_obj is Node:
				var col_node: Node = col_obj as Node
				var parent_n: Node = col_node.get_parent()
				var col_name_l: String = col_node.name.to_lower()
				var is_generic_terrain: bool = (
					col_name_l == "terraincollider"
					or col_name_l == "terrainbody"
					or col_name_l == "terrain"
					or col_name_l.contains("terrain")
				)
				if is_generic_terrain:
					if is_instance_valid(lb) and lb.has_method("get_surface_material_at"):
						return int(lb.call("get_surface_material_at", global_position))
					if col_node.has_meta("surface_material"):
						return int(col_node.get_meta("surface_material", GameConstants.SurfaceMaterial.DIRT))
					return GameConstants.SurfaceMaterial.DIRT

				if col_node.has_meta("surface_material"):
					return int(col_node.get_meta("surface_material", GameConstants.SurfaceMaterial.DIRT))
				if parent_n != null and parent_n.has_meta("surface_material"):
					return int(parent_n.get_meta("surface_material", GameConstants.SurfaceMaterial.DIRT))

				var par_name_l: String = parent_n.name.to_lower() if parent_n != null else ""
				var combined_name: String = col_name_l + " " + par_name_l
				if combined_name.contains("water") or combined_name.contains("river"):
					return GameConstants.SurfaceMaterial.WATER
				if (
					combined_name.contains("bridge")
					or combined_name.contains("pontoon")
					or combined_name.contains("wood")
					or combined_name.contains("plank")
					or combined_name.contains("tower")
					or combined_name.contains("stilt")
					or combined_name.contains("house")
					or combined_name.contains("bunker")
					or combined_name.contains("crate")
				):
					return GameConstants.SurfaceMaterial.WOOD
				if (
					combined_name.contains("brick")
					or combined_name.contains("pagoda")
					or combined_name.contains("road")
					or combined_name.contains("concrete")
					or combined_name.contains("stone")
					or combined_name.contains("wall")
				):
					return GameConstants.SurfaceMaterial.BRICK
				if combined_name.contains("rock") or combined_name.contains("boulder") or combined_name.contains("cliff"):
					return GameConstants.SurfaceMaterial.ROCK
				if (
					combined_name.contains("tank")
					or combined_name.contains("apc")
					or combined_name.contains("m113")
					or combined_name.contains("t54")
					or combined_name.contains("metal")
					or combined_name.contains("barrel")
					or combined_name.contains("dshk")
					or col_node.is_in_group("vehicle")
					or (parent_n != null and parent_n.is_in_group("vehicle"))
				):
					return GameConstants.SurfaceMaterial.METAL
				if combined_name.contains("sandbag"):
					return GameConstants.SurfaceMaterial.SANDBAG

	if is_instance_valid(lb) and lb.has_method("get_surface_material_at"):
		return int(lb.call("get_surface_material_at", global_position))
	return GameConstants.SurfaceMaterial.DIRT


func _try_start_vault(fwd_flat: Vector3) -> bool:
	var world: World3D = get_world_3d()
	if world == null or world.direct_space_state == null:
		return false
	var space: PhysicsDirectSpaceState3D = world.direct_space_state

	# 1. Waist/knee probe forward: must hit obstacle
	var low_from: Vector3 = global_position + Vector3(0.0, 0.55, 0.0)
	var low_to: Vector3 = low_from + fwd_flat * 1.15
	var low_q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(low_from, low_to, GameConstants.MASK_PLAYER_MOVE)
	low_q.exclude = [get_rid()]
	var low_hit: Dictionary = space.intersect_ray(low_q)
	if low_hit.is_empty():
		return false

	# 2. Chest/head probe forward: must be clear above obstacle
	var high_from: Vector3 = global_position + Vector3(0.0, 1.52, 0.0)
	var high_to: Vector3 = high_from + fwd_flat * 1.30
	var high_q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(high_from, high_to, GameConstants.MASK_PLAYER_MOVE)
	high_q.exclude = [get_rid()]
	var high_hit: Dictionary = space.intersect_ray(high_q)
	if not high_hit.is_empty():
		return false

	# 3. Downward probe onto top surface of obstacle
	var hit_pt: Vector3 = low_hit.get("position", low_to) as Vector3
	var top_probe_xz: Vector3 = Vector3(hit_pt.x, global_position.y, hit_pt.z) + fwd_flat * 0.35
	var down_from: Vector3 = top_probe_xz + Vector3(0.0, 1.55, 0.0)
	var down_to: Vector3 = top_probe_xz + Vector3(0.0, 0.30, 0.0)
	var down_q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(down_from, down_to, GameConstants.MASK_PLAYER_MOVE)
	down_q.exclude = [get_rid()]
	var down_hit: Dictionary = space.intersect_ray(down_q)
	if down_hit.is_empty():
		return false

	var top_pos: Vector3 = down_hit.get("position", Vector3.ZERO) as Vector3
	var obs_height: float = top_pos.y - global_position.y
	if obs_height < 0.45 or obs_height > 1.35:
		return false

	# Start smooth tactical vault arc
	stance = GameConstants.Stance.VAULTING
	_vault_timer = VAULT_DURATION
	_vault_start_pos = global_position
	_vault_mid_pos = Vector3(top_pos.x, top_pos.y + 0.22, top_pos.z)
	_vault_end_pos = top_pos + fwd_flat * 0.65 + Vector3(0.0, 0.06, 0.0)
	velocity = Vector3.ZERO
	_is_sprinting = false
	_crouch_toggled = false
	_force_drop_ads()
	var au_vault: Node = _audio()
	if au_vault != null and au_vault.has_method("play_gear_rattle"):
		au_vault.call("play_gear_rattle", global_position, "vault", true)
	return true


func _process_vaulting(delta: float) -> void:
	_vault_timer -= delta
	var t: float = clampf(1.0 - (_vault_timer / VAULT_DURATION), 0.0, 1.0)
	# Quadratic Bezier arc over obstacle lip
	var a: Vector3 = _vault_start_pos.lerp(_vault_mid_pos, t)
	var b: Vector3 = _vault_mid_pos.lerp(_vault_end_pos, t)
	global_position = a.lerp(b, t)
	velocity = Vector3.ZERO

	if _vault_timer <= 0.0:
		global_position = _vault_end_pos
		stance = GameConstants.Stance.STANDING


func _update_cover_mount() -> void:
	var eligible: bool = (
		not is_downed
		and not _mortar_active
		and is_on_floor()
		and stance != GameConstants.Stance.PRONE
		and stance != GameConstants.Stance.VAULTING
		and stance != GameConstants.Stance.DRAGGING_ALLY
		and stance != GameConstants.Stance.BANDAGING
		and (is_ads or stance == GameConstants.Stance.CROUCHING)
	)
	if not eligible:
		is_cover_mounted = false
		return

	var world: World3D = get_world_3d()
	if world == null or world.direct_space_state == null:
		is_cover_mounted = false
		return

	var fwd_flat: Vector3 = -global_transform.basis.z
	fwd_flat.y = 0.0
	if fwd_flat.length_squared() < 0.001:
		is_cover_mounted = false
		return
	fwd_flat = fwd_flat.normalized()

	var space: PhysicsDirectSpaceState3D = world.direct_space_state
	var waist_from: Vector3 = global_position + Vector3(0.0, 0.80, 0.0)
	var waist_q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		waist_from,
		waist_from + fwd_flat * 1.0,
		GameConstants.MASK_PLAYER_MOVE
	)
	waist_q.exclude = [get_rid()]
	var waist_hit: Dictionary = space.intersect_ray(waist_q)
	if waist_hit.is_empty():
		is_cover_mounted = false
		return

	var sight_y: float = 1.48 if stance == GameConstants.Stance.STANDING else 1.12
	var sight_from: Vector3 = global_position + Vector3(0.0, sight_y, 0.0)
	var sight_q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		sight_from,
		sight_from + fwd_flat * 1.15,
		GameConstants.MASK_PLAYER_MOVE
	)
	sight_q.exclude = [get_rid()]
	var sight_hit: Dictionary = space.intersect_ray(sight_q)
	is_cover_mounted = sight_hit.is_empty()


func _update_auto_peek(delta: float) -> void:
	var target_lean: float = 0.0
	var lean_blocked: bool = (
		is_downed
		or _is_sprinting
		or stance == GameConstants.Stance.PRONE
		or stance == GameConstants.Stance.VAULTING
		or stance == GameConstants.Stance.DRAGGING_ALLY
		or stance == GameConstants.Stance.BANDAGING
	)
	if lean_blocked:
		_manual_lean_dir = 0
		_touch_lean_left_held = false
		_touch_lean_right_held = false
		_touch_lean_from_state = false
		_kb_lean_active = false

	var horiz_spd: float = Vector2(velocity.x, velocity.z).length()
	var can_peek: bool = (
		is_ads
		and not lean_blocked
		and not _mortar_active
		and horiz_spd < PEEK_MAX_SPEED
	)

	if not lean_blocked and not _mortar_active and _manual_lean_dir != 0:
		target_lean = float(_manual_lean_dir)
		var world_lean: World3D = get_world_3d()
		if world_lean != null and world_lean.direct_space_state != null:
			var right_lean: Vector3 = global_transform.basis.x
			right_lean.y = 0.0
			if right_lean.length_squared() > 0.0001:
				right_lean = right_lean.normalized()
				var eye_y: float = head_pivot.position.y if is_instance_valid(head_pivot) else (HEAD_Y_CROUCH if stance == GameConstants.Stance.CROUCHING else HEAD_Y_STAND)
				var eye_origin: Vector3 = global_position + Vector3(0.0, eye_y, 0.0)
				var lean_dir_vec: Vector3 = right_lean * float(_manual_lean_dir)
				var ray_len: float = PEEK_CAMERA_OFFSET_X + 0.08
				var lean_q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
					eye_origin,
					eye_origin + lean_dir_vec * ray_len,
					MASK_COVER_CHECK
				)
				lean_q.exclude = [get_rid()]
				var lean_hit: Dictionary = world_lean.direct_space_state.intersect_ray(lean_q)
				if not lean_hit.is_empty():
					var hit_pos: Vector3 = lean_hit.get("position", eye_origin) as Vector3
					var hit_dist: float = eye_origin.distance_to(hit_pos)
					target_lean = clampf((hit_dist - 0.08) / PEEK_CAMERA_OFFSET_X, 0.0, 1.0) * float(_manual_lean_dir)
	elif can_peek:
		var world: World3D = get_world_3d()
		if world != null and world.direct_space_state != null:
			var space: PhysicsDirectSpaceState3D = world.direct_space_state
			var fwd_flat: Vector3 = -global_transform.basis.z
			fwd_flat.y = 0.0
			var right_flat: Vector3 = global_transform.basis.x
			right_flat.y = 0.0
			if fwd_flat.length_squared() > 0.0001 and right_flat.length_squared() > 0.0001:
				fwd_flat = fwd_flat.normalized()
				right_flat = right_flat.normalized()
				var probe_y: float = 1.00 if stance == GameConstants.Stance.CROUCHING else 1.45
				var origin: Vector3 = global_position + Vector3(0.0, probe_y, 0.0)

				# 1. Center chest/eye probe forward (1.05m)
				var center_q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
					origin,
					origin + fwd_flat * PEEK_FORWARD_DIST,
					MASK_COVER_CHECK
				)
				center_q.exclude = [get_rid()]
				var center_hit: Dictionary = space.intersect_ray(center_q)
				if not center_hit.is_empty():
					# 2. Shoulder-offset probes (+/-0.48m laterally, 1.35m forward)
					var right_origin: Vector3 = origin + right_flat * PEEK_SHOULDER_OFFSET
					var left_origin: Vector3 = origin - right_flat * PEEK_SHOULDER_OFFSET

					var r_side_q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, right_origin, MASK_COVER_CHECK)
					r_side_q.exclude = [get_rid()]
					var r_side_clear: bool = space.intersect_ray(r_side_q).is_empty()

					var l_side_q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, left_origin, MASK_COVER_CHECK)
					l_side_q.exclude = [get_rid()]
					var l_side_clear: bool = space.intersect_ray(l_side_q).is_empty()

					var r_fwd_q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
						right_origin,
						right_origin + fwd_flat * PEEK_CORNER_DIST,
						MASK_COVER_CHECK
					)
					r_fwd_q.exclude = [get_rid()]
					var right_open: bool = r_side_clear and space.intersect_ray(r_fwd_q).is_empty()

					var l_fwd_q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
						left_origin,
						left_origin + fwd_flat * PEEK_CORNER_DIST,
						MASK_COVER_CHECK
					)
					l_fwd_q.exclude = [get_rid()]
					var left_open: bool = l_side_clear and space.intersect_ray(l_fwd_q).is_empty()

					if right_open and not left_open:
						target_lean = 1.0
					elif left_open and not right_open:
						target_lean = -1.0

	_lean_ratio = lerpf(_lean_ratio, target_lean, minf(delta * 9.5, 1.0))
	if absf(_lean_ratio) < 0.005 and target_lean == 0.0:
		_lean_ratio = 0.0

	if absf(_lean_ratio - _last_emitted_lean) >= 0.02 or (_lean_ratio == 0.0 and _last_emitted_lean != 0.0):
		_last_emitted_lean = _lean_ratio
		var eb: Node = _eb()
		if eb != null and eb.has_signal("player_lean_changed"):
			eb.emit_signal("player_lean_changed", _lean_ratio)


func _has_headroom(required_height: float) -> bool:
	var world: World3D = get_world_3d()
	if world == null or world.direct_space_state == null:
		return true
	var from_p: Vector3 = global_position + Vector3(0.0, 0.35, 0.0)
	var to_p: Vector3 = global_position + Vector3(0.0, required_height + 0.06, 0.0)
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from_p, to_p, MASK_COVER_CHECK)
	q.exclude = [get_rid()]
	return world.direct_space_state.intersect_ray(q).is_empty()


func _has_standing_headroom() -> bool:
	return _has_headroom(STAND_HEIGHT)


func _update_stamina(delta: float, draining: bool) -> void:
	if draining:
		current_stamina = maxf(current_stamina - 18.0 * delta, 0.0)
		_stamina_regen_delay = 0.85
	else:
		if _stamina_regen_delay > 0.0:
			_stamina_regen_delay = maxf(_stamina_regen_delay - delta, 0.0)
		else:
			current_stamina = minf(current_stamina + 20.0 * delta, max_stamina)

	if absf(current_stamina - _last_emitted_stamina) >= 0.5 or (current_stamina == max_stamina and _last_emitted_stamina != max_stamina):
		_last_emitted_stamina = current_stamina
		var eb: Node = _eb()
		if eb != null:
			eb.emit_signal("player_stamina_changed", current_stamina, max_stamina)

	_exertion_audio_timer -= delta
	if _exertion_audio_timer <= 0.0:
		_exertion_audio_timer = 0.12
		var au_ex: Node = _audio()
		if au_ex != null and au_ex.has_method("play_player_exertion"):
			au_ex.call("play_player_exertion", current_stamina / maxf(max_stamina, 1.0), draining)


func _update_stance_signals() -> void:
	if stance != _last_emitted_stance or is_cover_mounted != _last_emitted_mounted:
		var stance_changed: bool = (stance != _last_emitted_stance)
		_last_emitted_stance = stance
		_last_emitted_mounted = is_cover_mounted
		if stance_changed and stance != GameConstants.Stance.VAULTING and stance != GameConstants.Stance.DOWNED:
			var au_st: Node = _audio()
			if au_st != null and au_st.has_method("play_gear_rattle"):
				au_st.call("play_gear_rattle", global_position, "stance", true)
		var eb: Node = _eb()
		if eb != null:
			eb.emit_signal("player_stance_changed", stance, is_cover_mounted)


# --- Foliage Stealth & Rustling Audio ---

func _resolve_level_builder() -> Node:
	if is_instance_valid(_level_builder):
		return _level_builder
	if not is_inside_tree():
		return null
	var tree: SceneTree = get_tree()
	if tree != null:
		var grouped: Array[Node] = tree.get_nodes_in_group("level_builder")
		for n in grouped:
			if is_instance_valid(n):
				_level_builder = n
				return _level_builder
	var cur: Node = get_parent()
	var depth: int = 0
	while cur != null and depth < 5:
		if cur.has_method("get_level_builder"):
			var lb_v: Variant = cur.call("get_level_builder")
			if lb_v is Node and is_instance_valid(lb_v):
				_level_builder = lb_v as Node
				return _level_builder
		var direct: Node = cur.get_node_or_null("LevelBuilder")
		if is_instance_valid(direct):
			_level_builder = direct
			return _level_builder
		var nested: Node = cur.get_node_or_null("WorldRoot/LevelBuilder")
		if is_instance_valid(nested):
			_level_builder = nested
			return _level_builder
		cur = cur.get_parent()
		depth += 1
	return null


func _poll_foliage_cover(delta: float) -> void:
	_foliage_check_timer -= delta
	if _foliage_check_timer > 0.0:
		return
	_foliage_check_timer = FOLIAGE_CHECK_INTERVAL

	var detected: bool = false
	var lb: Node = _resolve_level_builder()
	if is_instance_valid(lb) and lb.has_method("is_point_in_foliage_cover"):
		detected = bool(lb.call("is_point_in_foliage_cover", global_position))

	if not detected:
		var world: World3D = get_world_3d()
		if world != null and world.direct_space_state != null:
			var pq: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
			pq.position = global_position + Vector3(0.0, 0.45, 0.0)
			pq.collision_mask = GameConstants.MASK_FOLIAGE_CHECK
			pq.collide_with_areas = true
			pq.collide_with_bodies = true
			pq.exclude = [get_rid()]
			var hits: Array[Dictionary] = world.direct_space_state.intersect_point(pq, 1)
			detected = not hits.is_empty()

	_in_foliage = detected


func _compute_stealth_factor() -> float:
	var eff_stance: int = _pre_bandage_stance if stance == GameConstants.Stance.BANDAGING else stance
	if eff_stance == GameConstants.Stance.PRONE or is_downed:
		return 0.18 if _in_foliage else 0.55
	if eff_stance == GameConstants.Stance.CROUCHING:
		return 0.35 if _in_foliage else 0.78
	return 0.72 if _in_foliage else 1.0


func _update_stealth_and_rustle(delta: float) -> void:
	_stealth_factor = _compute_stealth_factor()
	if _in_foliage != _last_emitted_in_foliage or absf(_stealth_factor - _last_emitted_stealth) >= 0.01:
		_last_emitted_in_foliage = _in_foliage
		_last_emitted_stealth = _stealth_factor
		var eb: Node = _eb()
		if eb != null and eb.has_signal("player_stealth_changed"):
			eb.emit_signal("player_stealth_changed", _in_foliage, _stealth_factor)

	if _foliage_rustle_cooldown > 0.0:
		_foliage_rustle_cooldown = maxf(_foliage_rustle_cooldown - delta, 0.0)

	if _in_foliage and not is_downed and _foliage_rustle_cooldown <= 0.0 and velocity.length() > FOLIAGE_RUSTLE_MIN_SPEED:
		_foliage_rustle_cooldown = FOLIAGE_RUSTLE_COOLDOWN
		var au: Node = _audio()
		if au != null and au.has_method("play_foliage_rustle"):
			au.call("play_foliage_rustle", global_position, stance == GameConstants.Stance.PRONE)


# --- Contextual Self-Bandage (2.5s Field Dressing) ---

func _can_bandage() -> bool:
	return (
		not is_downed
		and current_hp > 0.0
		and current_hp < max_hp * BANDAGE_THRESHOLD_RATIO
		and stance != GameConstants.Stance.VAULTING
		and stance != GameConstants.Stance.DRAGGING_ALLY
	)


func _update_bandaging(delta: float) -> void:
	if _pending_bandage_press:
		_pending_bandage_press = false
		if stance != GameConstants.Stance.BANDAGING and _can_bandage():
			_start_self_bandage()

	if stance != GameConstants.Stance.BANDAGING:
		_emit_bandage_state_if_changed(false)
		return

	# Check clean cancellation triggers: firing or sprinting
	var want_fire: bool = false
	if _use_simulated_input:
		want_fire = _sim_fire
	else:
		want_fire = (InputMap.has_action("fire") and Input.is_action_pressed("fire")) or _touch_firing

	var inp: Dictionary = _read_move_inputs()
	var move_vec: Vector2 = inp.get("move", Vector2.ZERO) as Vector2
	var sprint_req: bool = bool(inp.get("sprint", false))
	var forward_moving: bool = (move_vec.y < -0.15) if not _use_simulated_input else (move_vec.length() > 0.25)
	var want_sprint: bool = sprint_req and forward_moving

	if want_fire or want_sprint:
		_cancel_self_bandage(true)
		if want_sprint and (stance == GameConstants.Stance.CROUCHING or stance == GameConstants.Stance.PRONE):
			if _has_headroom(STAND_HEIGHT):
				stance = GameConstants.Stance.STANDING
				_crouch_toggled = false
		return

	var dur: float = maxf(GameConstants.BANDAGE_DURATION, 0.25)
	_bandage_progress = clampf(_bandage_progress + (delta / dur), 0.0, 1.0)

	_bandage_sfx_timer -= delta
	if _bandage_sfx_timer <= 0.0 and _bandage_progress < 0.85:
		_bandage_sfx_timer = 1.15
		var au_tick: Node = _audio()
		if au_tick != null and au_tick.has_method("play_bandage"):
			au_tick.call("play_bandage", false)

	if _bandage_progress >= 1.0:
		_complete_self_bandage()
		return

	_emit_bandage_state_if_changed(false)


func _start_self_bandage() -> void:
	if stance == GameConstants.Stance.PRONE or stance == GameConstants.Stance.CROUCHING or stance == GameConstants.Stance.STANDING:
		_pre_bandage_stance = stance
	else:
		_pre_bandage_stance = GameConstants.Stance.STANDING

	stance = GameConstants.Stance.BANDAGING
	_bandage_progress = 0.0
	_bandage_sfx_timer = 1.15
	_is_sprinting = false
	is_cover_mounted = false
	_force_drop_ads()

	var md: MortarDesignator = _resolve_mortar_designator()
	if is_instance_valid(md) and md.is_active:
		md.cancel_designator()
		_mortar_active = false

	var au: Node = _audio()
	if au != null and au.has_method("play_bandage"):
		au.call("play_bandage", false)

	_emit_bandage_state_if_changed(true)


func _cancel_self_bandage(restore_stance: bool) -> void:
	if stance == GameConstants.Stance.BANDAGING and restore_stance:
		stance = _pre_bandage_stance
	_bandage_progress = 0.0
	_emit_bandage_state_if_changed(true)


func _complete_self_bandage() -> void:
	var target_hp: float = minf(max_hp, maxf(current_hp + 55.0, max_hp * 0.95))
	var heal_delta: float = maxf(target_hp - current_hp, 0.0)
	if is_instance_valid(damageable):
		damageable.heal(heal_delta)
		current_hp = damageable.current_hp
	else:
		current_hp = target_hp

	stance = _pre_bandage_stance
	_bandage_progress = 0.0

	var au: Node = _audio()
	if au != null and au.has_method("play_bandage"):
		au.call("play_bandage", true)
	_sync_health_audio(true)

	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("player_health_changed", current_hp, max_hp, Vector3.ZERO)
	_emit_bandage_state_if_changed(true)


func _emit_bandage_state_if_changed(force: bool) -> void:
	var active: bool = (stance == GameConstants.Stance.BANDAGING)
	var can_b: bool = true if active else _can_bandage()
	var prog: float = _bandage_progress if active else 0.0

	var changed: bool = (
		force
		or active != _last_emitted_bandage_active
		or can_b != _last_emitted_can_bandage
		or absf(prog - _last_emitted_bandage_progress) >= 0.02
	)
	if not changed:
		return

	_last_emitted_bandage_active = active
	_last_emitted_can_bandage = can_b
	_last_emitted_bandage_progress = prog
	var eb: Node = _eb()
	if eb != null and eb.has_signal("player_bandage_changed"):
		eb.emit_signal("player_bandage_changed", active, prog, can_b)


# --- 1-Tap Tactical Ping (Q / touch_ping_pressed) ---

func _execute_tactical_ping() -> void:
	if is_downed or not is_instance_valid(camera):
		return
	var world: World3D = get_world_3d()
	if world == null or world.direct_space_state == null:
		return

	var cam_pos: Vector3 = camera.global_position
	var cam_fwd: Vector3 = -camera.global_transform.basis.z.normalized()
	var ray_end: Vector3 = cam_pos + cam_fwd * TACTICAL_PING_RANGE

	var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		cam_pos,
		ray_end,
		GameConstants.MASK_BULLET_HIT
	)
	rq.collide_with_bodies = true
	rq.collide_with_areas = true
	rq.exclude = [get_rid()]

	var hit: Dictionary = world.direct_space_state.intersect_ray(rq)
	var hit_pos: Vector3 = cam_pos + cam_fwd * 45.0
	var hit_node: Node = null
	var ping_kind: String = "move"

	if not hit.is_empty():
		hit_pos = hit.get("position", ray_end) as Vector3
		var hit_normal: Vector3 = hit.get("normal", Vector3.UP) as Vector3
		var col_obj: Object = hit.get("collider", null)
		if col_obj is Node:
			var classification: Dictionary = _classify_ping_target(col_obj as Node, hit_normal)
			ping_kind = str(classification.get("kind", "move"))
			var node_v: Variant = classification.get("node", null)
			if node_v is Node and is_instance_valid(node_v):
				hit_node = node_v as Node
	else:
		var lb: Node = _resolve_level_builder()
		if is_instance_valid(lb) and lb.has_method("get_terrain_height"):
			hit_pos.y = float(lb.call("get_terrain_height", hit_pos.x, hit_pos.z))

	var au: Node = _audio()
	if au != null and au.has_method("play_ping"):
		au.call("play_ping")

	_has_active_ping = true
	_active_ping_timer = GameConstants.PING_DURATION

	var eb: Node = _eb()
	if eb != null and eb.has_signal("tactical_ping_issued"):
		eb.emit_signal("tactical_ping_issued", hit_pos, hit_node, ping_kind)


func _classify_ping_target(collider: Node, hit_normal: Vector3) -> Dictionary:
	var cur: Node = collider
	var depth: int = 0
	var is_cover_match: bool = false
	var cover_node: Node = collider

	if collider is CollisionObject3D:
		var layer_bits: int = (collider as CollisionObject3D).collision_layer
		if (layer_bits & (GameConstants.LAYER_ENEMY | GameConstants.LAYER_VEHICLE)) != 0:
			var resolved_hostile: Node = _resolve_semantic_ancestor(collider)
			if not resolved_hostile.is_in_group("ally_vehicle"):
				return {"kind": "enemy", "node": resolved_hostile}
			return {"kind": "cover", "node": resolved_hostile}
		if (layer_bits & GameConstants.LAYER_DESTRUCTIBLE) != 0:
			is_cover_match = true

	while cur != null and depth < 6:
		if cur.is_in_group("enemy"):
			return {"kind": "enemy", "node": cur}
		if cur.is_in_group("vehicle"):
			if not cur.is_in_group("ally_vehicle"):
				return {"kind": "enemy", "node": cur}
			return {"kind": "cover", "node": cur}
		if cur.is_in_group("destructible"):
			is_cover_match = true
			cover_node = cur
		var lname: String = cur.name.to_lower()
		if (
			lname.contains("sandbag")
			or lname.contains("rock")
			or lname.contains("boulder")
			or lname.contains("tree")
			or lname.contains("palm")
			or lname.contains("bamboo")
			or lname.contains("wall")
			or lname.contains("brick")
			or lname.contains("bunker")
			or lname.contains("crate")
			or lname.contains("tower")
			or lname.contains("house")
			or lname.contains("pillar")
			or lname.contains("cover")
			or lname.contains("barrel")
			or lname.contains("log")
		):
			is_cover_match = true
			cover_node = cur
		cur = cur.get_parent()
		depth += 1

	if is_cover_match or absf(hit_normal.y) < 0.55:
		return {"kind": "cover", "node": cover_node}
	return {"kind": "move", "node": collider}


func _resolve_semantic_ancestor(node: Node) -> Node:
	var cur: Node = node
	var depth: int = 0
	while cur != null and depth < 6:
		if cur.is_in_group("enemy") or cur.is_in_group("vehicle") or cur.is_in_group("destructible"):
			return cur
		cur = cur.get_parent()
		depth += 1
	return node


func _update_active_ping_timer(delta: float) -> void:
	if not _has_active_ping:
		return
	_active_ping_timer -= delta
	if _active_ping_timer <= 0.0:
		_has_active_ping = false
		_active_ping_timer = 0.0
		var eb: Node = _eb()
		if eb != null and eb.has_signal("tactical_ping_cleared"):
			eb.emit_signal("tactical_ping_cleared")


# --- Health, Suppression & Downed State ---

func _update_health_and_suppression(delta: float) -> void:
	_time_since_damage += delta
	var critical_cap: float = max_hp * PASSIVE_REGEN_CAP_RATIO
	if (
		not is_downed
		and stance != GameConstants.Stance.BANDAGING
		and _time_since_damage >= REGEN_DELAY
		and current_hp < critical_cap
	):
		var heal_amt: float = minf(REGEN_RATE * delta, critical_cap - current_hp)
		if heal_amt > 0.0:
			if is_instance_valid(damageable):
				damageable.heal(heal_amt)
				current_hp = minf(damageable.current_hp, critical_cap)
				damageable.current_hp = current_hp
			else:
				current_hp = minf(current_hp + heal_amt, critical_cap)
			var eb: Node = _eb()
			if eb != null:
				eb.emit_signal("player_health_changed", current_hp, max_hp, Vector3.ZERO)
			_sync_health_audio(current_hp >= critical_cap - 0.001)

	if _suppression_hold > 0.0:
		_suppression_hold = maxf(_suppression_hold - delta, 0.0)
	elif suppression > 0.0:
		suppression = maxf(suppression - 0.24 * delta, 0.0)
		_emit_suppression_if_changed(false)

	if _shake_trauma > 0.0:
		_shake_trauma = maxf(_shake_trauma - 1.85 * delta, 0.0)


func _sync_health_audio(force: bool = false) -> void:
	var hp_ratio: float = clampf(current_hp / maxf(max_hp, 1.0), 0.0, 1.0)
	if not force and is_downed == _last_health_audio_downed and absf(hp_ratio - _last_health_audio_ratio) < 0.02:
		return
	_last_health_audio_ratio = hp_ratio
	_last_health_audio_downed = is_downed
	var au: Node = _audio()
	if au != null and au.has_method("update_player_health_audio"):
		au.call("update_player_health_audio", hp_ratio, is_downed)


func _emit_suppression_if_changed(force: bool) -> void:
	if force or absf(suppression - _last_emitted_suppression) >= 0.02 or (suppression == 0.0 and _last_emitted_suppression > 0.0):
		_last_emitted_suppression = suppression
		var eb: Node = _eb()
		if eb != null:
			eb.emit_signal("player_suppression_changed", suppression)
		var au: Node = _audio()
		if au != null:
			au.call("set_suppression", suppression)


func _process_cinematic_locked_state(delta: float) -> void:
	_pending_jump_press = false
	_pending_crouch_press = false
	_pending_prone_press = false
	_pending_bandage_press = false
	_pending_ping_press = false
	_is_sprinting = false
	is_cover_mounted = false
	velocity = Vector3.ZERO
	if _cinematic_semi_free_look:
		_process_gyroscope(delta)
	if is_instance_valid(weapon_system):
		weapon_system.set_firing(false)
		weapon_system.set_ads(false)
		weapon_system.set_actions_blocked(true)
	if _shake_trauma > 0.0:
		_shake_trauma = maxf(_shake_trauma - 1.85 * delta, 0.0)
	_sync_camera_and_viewmodel(delta)
	_frame_look_delta = Vector2.ZERO


func _process_downed_state(delta: float) -> void:
	_is_sprinting = false
	_force_drop_ads()
	is_cover_mounted = false
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	velocity.x = lerpf(velocity.x, 0.0, minf(delta * 8.0, 1.0))
	velocity.z = lerpf(velocity.z, 0.0, minf(delta * 8.0, 1.0))
	move_and_slide()
	if is_instance_valid(weapon_system):
		weapon_system.set_actions_blocked(true)
	_emit_drag_prompt(false, "", 0.0, false)
	_emit_bandage_state_if_changed(false)


# --- BF6 Drag-and-Revive ---

func _update_drag_and_revive(delta: float) -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return

	var inp: Dictionary = _read_move_inputs()
	var holding_interact: bool = bool(inp.get("interact", false))

	var nearest_downed: Node3D = null
	var nearest_dist: float = DRAG_REVIVE_RANGE
	var squad_nodes: Array[Node] = tree.get_nodes_in_group("squad")
	for sn in squad_nodes:
		if not (sn is Node3D) or not is_instance_valid(sn):
			continue
		if not _get_prop_bool(sn, "is_downed", false):
			continue
		var s3d: Node3D = sn as Node3D
		var d: float = global_position.distance_to(s3d.global_position)
		if d <= nearest_dist:
			nearest_dist = d
			nearest_downed = s3d

	# Keep currently dragged ally if still valid and downed
	if is_instance_valid(_dragging_target) and _get_prop_bool(_dragging_target, "is_downed", false) and holding_interact:
		nearest_downed = _dragging_target

	if nearest_downed == null:
		_dragging_target = null
		_revive_progress = 0.0
		if stance == GameConstants.Stance.DRAGGING_ALLY:
			stance = GameConstants.Stance.STANDING
		_emit_drag_prompt(false, "", 0.0, false)
		return

	var callsign_val: Variant = nearest_downed.get("callsign")
	var ally_callsign: String = str(callsign_val) if callsign_val != null and str(callsign_val) != "" else nearest_downed.name

	if holding_interact:
		if stance == GameConstants.Stance.BANDAGING:
			_cancel_self_bandage(false)
		if _dragging_target != nearest_downed:
			_dragging_target = nearest_downed
			var au_dr: Node = _audio()
			if au_dr != null:
				au_dr.call("play_revive_sound", false)
		stance = GameConstants.Stance.DRAGGING_ALLY
		_is_sprinting = false
		_force_drop_ads()

		# Drag downed ally smoothly alongside/behind player into cover
		var fwd_flat: Vector3 = -global_transform.basis.z
		fwd_flat.y = 0.0
		if fwd_flat.length_squared() > 0.001:
			fwd_flat = fwd_flat.normalized()
		else:
			fwd_flat = Vector3.FORWARD
		var drag_anchor: Vector3 = global_position + fwd_flat * 0.95
		drag_anchor.y = nearest_downed.global_position.y
		nearest_downed.global_position = nearest_downed.global_position.lerp(drag_anchor, minf(delta * 8.0, 1.0))

		_revive_progress = minf(_revive_progress + (delta / GameConstants.DRAG_REVIVE_DURATION), 1.0)
		_emit_drag_prompt(true, ally_callsign, _revive_progress, true)

		if _revive_progress >= 1.0:
			if nearest_downed.has_method("complete_revive"):
				nearest_downed.call("complete_revive", "QUAN-31")
			var au_done: Node = _audio()
			if au_done != null:
				au_done.call("play_revive_sound", true)
			_dragging_target = null
			_revive_progress = 0.0
			stance = GameConstants.Stance.STANDING
			_emit_drag_prompt(false, "", 0.0, false)
	else:
		_dragging_target = null
		_revive_progress = maxf(_revive_progress - delta * 0.8, 0.0)
		if stance == GameConstants.Stance.DRAGGING_ALLY:
			stance = GameConstants.Stance.STANDING
		_emit_drag_prompt(true, ally_callsign, _revive_progress, false)


func _emit_drag_prompt(vis: bool, callsign: String, progress: float, is_dragging: bool) -> void:
	var changed: bool = (
		vis != _last_prompt_visible
		or callsign != _last_prompt_callsign
		or is_dragging != _last_prompt_dragging
		or absf(progress - _last_prompt_progress) >= 0.03
	)
	if changed:
		_last_prompt_visible = vis
		_last_prompt_callsign = callsign
		_last_prompt_dragging = is_dragging
		_last_prompt_progress = progress
		var eb: Node = _eb()
		if eb != null:
			eb.emit_signal("drag_revive_prompt_changed", vis, callsign, progress, is_dragging)


# --- Look Rotation, Recoil & Mobile Aim Assist ---

func _apply_look_delta(raw_delta: Vector2, is_touch: bool) -> void:
	if is_downed:
		return

	if _cinematic_locked:
		if not _cinematic_semi_free_look:
			return
		var cs_cin: Node = _state()
		var sens_cin: float = _get_prop_float(cs_cin, "look_sensitivity", 1.0)
		var scaled_cin: Vector2 = raw_delta * sens_cin
		var yaw_cin: float = -deg_to_rad(scaled_cin.x)
		var inv_y_cin: bool = _get_prop_bool(cs_cin, "invert_y", false)
		var pitch_cin: float = deg_to_rad(scaled_cin.y) * (1.0 if inv_y_cin else -1.0)
		_cinematic_look_yaw_offset = clampf(_cinematic_look_yaw_offset + yaw_cin, -_cinematic_max_yaw_rad, _cinematic_max_yaw_rad)
		_cinematic_look_pitch_offset = clampf(_cinematic_look_pitch_offset + pitch_cin, -_cinematic_max_pitch_rad, _cinematic_max_pitch_rad)
		rotation.y = _cinematic_base_yaw_rad + _cinematic_look_yaw_offset
		if is_instance_valid(head_pivot):
			head_pivot.rotation.x = clampf(_cinematic_base_pitch_rad + _cinematic_look_pitch_offset, deg_to_rad(-82.0), deg_to_rad(82.0))
		_frame_look_delta += scaled_cin
		return

	var cs: Node = _state()
	var sens: float = _get_prop_float(cs, "look_sensitivity", 1.0)
	if is_ads or _mortar_active:
		var ads_scale: float = _get_prop_float(cs, "ads_sensitivity_scale", 0.62)
		sens *= ads_scale
	var firing_now: bool = (
		_prev_want_fire
		or _touch_firing
		or (is_instance_valid(weapon_system) and weapon_system.is_firing_held())
	)
	if firing_now and not _mortar_active:
		var fire_scale: float = _get_prop_float(cs, "firing_sensitivity_scale", 0.85)
		sens *= fire_scale

	var scaled_delta: Vector2 = raw_delta * sens
	var assist_pull: Vector2 = Vector2.ZERO
	var assist_str: float = _get_prop_float(cs, "aim_assist_strength", 0.75)

	if is_touch and assist_str > 0.01 and not _mortar_active:
		var assist: Dictionary = _compute_mobile_aim_assist(scaled_delta, assist_str)
		var friction: float = float(assist.get("friction", 1.0))
		scaled_delta *= friction
		assist_pull = assist.get("pull", Vector2.ZERO) as Vector2

	var yaw_rad: float = -deg_to_rad(scaled_delta.x) + assist_pull.x
	var inv_y: bool = _get_prop_bool(cs, "invert_y", false)
	var pitch_sign: float = 1.0 if inv_y else -1.0
	var pitch_rad: float = deg_to_rad(scaled_delta.y) * pitch_sign + assist_pull.y

	rotate_y(yaw_rad)
	# Absorb manual counter-yaw compensation so recoil recovery does not overshoot after burst release
	if _recoil_yaw_offset > 0.0 and yaw_rad < 0.0:
		_recoil_yaw_offset = maxf(0.0, _recoil_yaw_offset + yaw_rad)
	elif _recoil_yaw_offset < 0.0 and yaw_rad > 0.0:
		_recoil_yaw_offset = minf(0.0, _recoil_yaw_offset + yaw_rad)
	if is_instance_valid(head_pivot):
		var prev_pitch: float = head_pivot.rotation.x
		var new_pitch: float = clampf(prev_pitch + pitch_rad, deg_to_rad(-82.0), deg_to_rad(82.0))
		var look_pitch_delta: float = new_pitch - prev_pitch
		head_pivot.rotation.x = new_pitch
		# Absorb manual pull-down compensation so recoil recovery never dips below target
		if look_pitch_delta < 0.0 and _recoil_pitch_offset > 0.0:
			_recoil_pitch_offset = maxf(0.0, _recoil_pitch_offset + look_pitch_delta)

	_frame_look_delta += scaled_delta


func _process_gyroscope(delta: float) -> void:
	if is_downed or delta <= 0.0:
		return
	if _cinematic_locked and not _cinematic_semi_free_look:
		return
	var tree: SceneTree = get_tree()
	if tree != null and tree.paused:
		return

	var cs: Node = _state()
	var g_mode: int = _get_prop_int(cs, "gyro_mode", GameConstants.GyroMode.OFF)
	if g_mode == GameConstants.GyroMode.OFF:
		return
	if g_mode == GameConstants.GyroMode.ADS_ONLY and not (is_ads or _mortar_active):
		return

	var raw_gyro: Vector3 = _sim_gyro_vec if _sim_gyro_active else Input.get_gyroscope()
	var gx: float = 0.0 if absf(raw_gyro.x) <= GYRO_DEADZONE_RAD_S else signf(raw_gyro.x) * (absf(raw_gyro.x) - GYRO_DEADZONE_RAD_S)
	var gy: float = 0.0 if absf(raw_gyro.y) <= GYRO_DEADZONE_RAD_S else signf(raw_gyro.y) * (absf(raw_gyro.y) - GYRO_DEADZONE_RAD_S)
	if gx == 0.0 and gy == 0.0:
		return

	var gyro_sens: float = clampf(_get_prop_float(cs, "gyro_sensitivity", 1.0), 0.25, 2.50)
	var inv_y: bool = _get_prop_bool(cs, "invert_y", false)
	var yaw_rad: float = gy * gyro_sens * delta
	var pitch_rad: float = gx * gyro_sens * delta * (-1.0 if inv_y else 1.0)

	if _cinematic_locked:
		_cinematic_look_yaw_offset = clampf(_cinematic_look_yaw_offset + yaw_rad, -_cinematic_max_yaw_rad, _cinematic_max_yaw_rad)
		_cinematic_look_pitch_offset = clampf(_cinematic_look_pitch_offset + pitch_rad, -_cinematic_max_pitch_rad, _cinematic_max_pitch_rad)
		rotation.y = _cinematic_base_yaw_rad + _cinematic_look_yaw_offset
		if is_instance_valid(head_pivot):
			head_pivot.rotation.x = clampf(_cinematic_base_pitch_rad + _cinematic_look_pitch_offset, deg_to_rad(-82.0), deg_to_rad(82.0))
		_frame_look_delta += Vector2(-rad_to_deg(yaw_rad), -rad_to_deg(pitch_rad))
		return

	rotate_y(yaw_rad)
	if _recoil_yaw_offset > 0.0 and yaw_rad < 0.0:
		_recoil_yaw_offset = maxf(0.0, _recoil_yaw_offset + yaw_rad)
	elif _recoil_yaw_offset < 0.0 and yaw_rad > 0.0:
		_recoil_yaw_offset = minf(0.0, _recoil_yaw_offset + yaw_rad)

	if is_instance_valid(head_pivot):
		var prev_pitch: float = head_pivot.rotation.x
		var new_pitch: float = clampf(prev_pitch + pitch_rad, deg_to_rad(-82.0), deg_to_rad(82.0))
		var look_pitch_delta: float = new_pitch - prev_pitch
		head_pivot.rotation.x = new_pitch
		if look_pitch_delta < 0.0 and _recoil_pitch_offset > 0.0:
			_recoil_pitch_offset = maxf(0.0, _recoil_pitch_offset + look_pitch_delta)

	_frame_look_delta += Vector2(-rad_to_deg(yaw_rad), -rad_to_deg(pitch_rad))


func _compute_mobile_aim_assist(input_delta: Vector2, raw_strength: float) -> Dictionary:
	var default_res: Dictionary = {"friction": 1.0, "pull": Vector2.ZERO}
	if not is_instance_valid(camera):
		return default_res
	var tree: SceneTree = get_tree()
	if tree == null:
		return default_res

	var world: World3D = get_world_3d()
	var space: PhysicsDirectSpaceState3D = world.direct_space_state if world != null else null

	var cam_pos: Vector3 = camera.global_position
	var cam_fwd: Vector3 = -camera.global_transform.basis.z.normalized()
	var cone_rad: float = deg_to_rad(AIM_ASSIST_CONE_DEG)

	var best_enemy: Node3D = null
	var best_angle: float = cone_rad
	var best_to_target: Vector3 = Vector3.ZERO

	var enemies: Array[Node] = tree.get_nodes_in_group("enemy")
	for en in enemies:
		if not (en is Node3D) or not is_instance_valid(en):
			continue
		if _get_prop_bool(en, "is_dead", false):
			continue
		var en_dmg: DamageableComponent = _find_direct_damageable(en)
		if en_dmg != null and en_dmg.is_dead:
			continue
		var e3d: Node3D = en as Node3D
		var target_pt: Vector3 = e3d.global_position + Vector3(0.0, 1.25, 0.0)
		var to_t: Vector3 = target_pt - cam_pos
		var dist: float = to_t.length()
		if dist < 1.2 or dist > AIM_ASSIST_MAX_DIST:
			continue
		var dir_t: Vector3 = to_t / dist
		var ang: float = acos(clampf(cam_fwd.dot(dir_t), -1.0, 1.0))
		if ang < best_angle:
			if space != null:
				var los_q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
					cam_pos,
					target_pt,
					GameConstants.MASK_AI_LOS
				)
				los_q.hit_from_inside = true
				los_q.collide_with_bodies = true
				los_q.collide_with_areas = true
				los_q.exclude = [get_rid()]
				var los_hit: Dictionary = space.intersect_ray(los_q)
				if not los_hit.is_empty():
					var blocker_obj: Object = los_hit.get("collider", null)
					var is_self_hit: bool = false
					if blocker_obj is Node:
						var bnode: Node = blocker_obj as Node
						is_self_hit = (bnode == e3d) or e3d.is_ancestor_of(bnode)
					if not is_self_hit:
						continue
			best_angle = ang
			best_enemy = e3d
			best_to_target = dir_t

	if best_enemy == null:
		return default_res

	var strength: float = clampf(raw_strength, 0.0, 1.0)
	var closeness: float = clampf(1.0 - (best_angle / cone_rad), 0.0, 1.0)
	var friction: float = lerpf(1.0, 1.0 - 0.48 * strength, closeness)

	var pull: Vector2 = Vector2.ZERO
	if input_delta.length_squared() > 0.002:
		var local_dir: Vector3 = camera.global_transform.basis.inverse() * best_to_target
		var yaw_err: float = atan2(-local_dir.x, -local_dir.z)
		var pitch_err: float = atan2(local_dir.y, maxf(-local_dir.z, 0.001))
		var pull_k: float = 0.14 * strength * closeness
		pull = Vector2(clampf(yaw_err * pull_k, -0.025, 0.025), clampf(pitch_err * pull_k, -0.02, 0.02))

	return {"friction": friction, "pull": pull}


func _find_direct_damageable(node: Node) -> DamageableComponent:
	for c in node.get_children():
		if c is DamageableComponent:
			return c as DamageableComponent
	return null


# --- Single Source of Truth for ADS & Mortar Input Lock ---

func _resolve_mortar_designator() -> MortarDesignator:
	if is_instance_valid(_mortar_designator):
		return _mortar_designator
	if not is_inside_tree():
		return null
	var tree: SceneTree = get_tree()
	if tree != null:
		for md in tree.get_nodes_in_group("mortar_designator"):
			if md is MortarDesignator and is_instance_valid(md):
				_mortar_designator = md as MortarDesignator
				return _mortar_designator
	return null


func force_drop_ads() -> void:
	_force_drop_ads()


func _force_drop_ads() -> void:
	var had_ads: bool = _touch_ads or is_ads or _prev_want_ads or _auto_ads_from_fire
	_touch_ads = false
	_auto_ads_from_fire = false
	is_ads = false
	_prev_want_ads = false
	var w_id: String = GameConstants.WEAPON_AKM
	if is_instance_valid(weapon_system):
		w_id = weapon_system.get_current_weapon_id()
		weapon_system.cancel_buffered_ads_tap()
		weapon_system.set_ads(false)
	if had_ads:
		var eb: Node = _eb()
		if eb != null and eb.has_signal("weapon_ads_changed"):
			eb.emit_signal("weapon_ads_changed", false, w_id)


func _sync_weapon_controls() -> void:
	if not is_instance_valid(weapon_system):
		return

	var md: MortarDesignator = _resolve_mortar_designator()
	var mortar_now: bool = _mortar_active or (is_instance_valid(md) and md.is_active)
	if mortar_now != _mortar_active:
		_mortar_active = mortar_now
		if _mortar_active:
			_force_drop_ads()
		else:
			_mortar_fire_lockout = true

	var blocked: bool = (
		is_downed
		or _mortar_active
		or stance == GameConstants.Stance.VAULTING
		or stance == GameConstants.Stance.DRAGGING_ALLY
		or stance == GameConstants.Stance.BANDAGING
	)
	weapon_system.set_actions_blocked(blocked)

	var want_fire: bool = false
	var manual_ads: bool = false
	if _use_simulated_input:
		want_fire = _sim_fire
		manual_ads = _sim_ads
	else:
		want_fire = (InputMap.has_action("fire") and Input.is_action_pressed("fire")) or _touch_firing
		manual_ads = (InputMap.has_action("ads") and Input.is_action_pressed("ads")) or _touch_ads or _touch_ads_held

	if _mortar_fire_lockout:
		if not want_fire:
			_mortar_fire_lockout = false
		else:
			want_fire = false

	var auto_ads_enabled: bool = _get_prop_bool(_state(), "auto_ads_on_fire", true)
	var reloading_now: bool = weapon_system.is_reloading
	var swapping_now: bool = weapon_system.is_drawing_weapon()

	# Sync fire state first so quick-tap Fire releases arm the ADS tap buffer with 0-frame dip
	var eff_fire: bool = want_fire and not blocked
	if eff_fire != _prev_want_fire or blocked:
		_prev_want_fire = eff_fire
		weapon_system.set_firing(eff_fire)

	var tap_ads_active: bool = (
		auto_ads_enabled
		and not blocked
		and not reloading_now
		and not swapping_now
		and (weapon_system.has_buffered_ads_tap_shot() or weapon_system.is_ads_tap_hold_active())
	)
	var can_auto_ads: bool = (
		auto_ads_enabled
		and (want_fire or tap_ads_active)
		and not blocked
		and not reloading_now
		and not swapping_now
	)
	if can_auto_ads:
		_is_sprinting = false

	if blocked or _is_sprinting or reloading_now:
		if _touch_ads or is_ads or _prev_want_ads or _auto_ads_from_fire:
			_force_drop_ads()
		_auto_ads_from_fire = false
		is_ads = false
	else:
		_auto_ads_from_fire = can_auto_ads and not manual_ads
		var want_ads: bool = manual_ads or _auto_ads_from_fire
		is_ads = want_ads
		if is_ads != _prev_want_ads:
			_prev_want_ads = is_ads
			weapon_system.set_ads(is_ads)

	var horiz_spd: float = Vector2(velocity.x, velocity.z).length()
	var spd_ratio: float = clampf(horiz_spd / SPRINT_SPEED, 0.0, 1.3)
	weapon_system.set_movement_telemetry(
		spd_ratio,
		_is_sprinting,
		false,
		is_on_floor(),
		is_cover_mounted,
		velocity,
		_frame_look_delta
	)


func _sync_camera_and_viewmodel(delta: float) -> void:
	# Smooth capsule & head height transition (1.80m -> 1.18m -> 0.62m)
	var eff_stance: int = _pre_bandage_stance if stance == GameConstants.Stance.BANDAGING else stance
	var target_h: float = STAND_HEIGHT
	var target_head_y: float = HEAD_Y_STAND
	if is_downed:
		target_h = PRONE_HEIGHT
		target_head_y = HEAD_Y_DOWNED
	elif eff_stance == GameConstants.Stance.PRONE:
		target_h = PRONE_HEIGHT
		target_head_y = HEAD_Y_PRONE
	elif eff_stance == GameConstants.Stance.CROUCHING:
		target_h = CROUCH_HEIGHT
		target_head_y = HEAD_Y_CROUCH

	if capsule_shape != null and is_instance_valid(collision_shape):
		var min_valid_h: float = capsule_shape.radius * 2.0
		var lerped_h: float = lerpf(capsule_shape.height, maxf(target_h, min_valid_h), minf(delta * 10.5, 1.0))
		capsule_shape.height = maxf(lerped_h, min_valid_h)
		collision_shape.position.y = capsule_shape.height * 0.5

	if is_instance_valid(head_pivot):
		head_pivot.position.y = lerpf(head_pivot.position.y, target_head_y, minf(delta * 10.5, 1.0))
		head_pivot.position.x = lerpf(head_pivot.position.x, _lean_ratio * PEEK_CAMERA_OFFSET_X, minf(delta * 11.0, 1.0))

	if not is_instance_valid(camera):
		return

	# Dynamic FOV blending (Binocular Mortar vs ADS vs Sprint vs User Base FOV 65..90 deg)
	var w_ads_live: float = 0.0
	if not _cinematic_locked:
		var cs: Node = _state()
		var user_fov: float = clampf(
			_get_prop_float(cs, "camera_fov", GameConstants.BASE_FOV),
			GameConstants.MIN_CAMERA_FOV,
			GameConstants.MAX_CAMERA_FOV
		)
		var base_fov: float = user_fov
		if _mortar_active:
			base_fov = MORTAR_BINOCULAR_FOV
		elif _is_sprinting:
			base_fov = minf(user_fov + GameConstants.SPRINT_FOV_BOOST_DEG, 96.0)

		var target_fov: float = base_fov
		if not _mortar_active and is_instance_valid(weapon_system):
			w_ads_live = weapon_system.get_ads_weight()
			var ads_fov_target: float = minf(weapon_system.get_ads_fov(), user_fov - 8.0)
			target_fov = lerpf(base_fov, ads_fov_target, w_ads_live)
		var unpunched_fov: float = camera.fov - _last_applied_fov_punch_deg
		var smoothed_fov: float = lerpf(unpunched_fov, target_fov, minf(delta * 11.0, 1.0))
		var applied_fov_punch: float = _fire_fov_punch_deg if not _mortar_active else 0.0
		camera.fov = clampf(smoothed_fov + applied_fov_punch, 36.0, 100.0)
		_last_applied_fov_punch_deg = applied_fov_punch

	# Auto-peek lean roll, downed roll, vault dip & camera shake trauma (explosion + firing micro-shock)
	var target_roll: float = -_lean_ratio * deg_to_rad(PEEK_CAMERA_ROLL_DEG)
	if is_downed:
		target_roll = deg_to_rad(10.0)
	_camera_roll_rad = lerpf(_camera_roll_rad, target_roll, minf(delta * 10.0, 1.0))

	var shake_pitch: float = 0.0
	var shake_yaw: float = 0.0
	var shake_roll: float = 0.0
	if _shake_trauma > 0.001:
		_shake_time += delta * 42.0
		var mag: float = _shake_trauma * _shake_trauma
		shake_pitch = sin(_shake_time * 1.13) * deg_to_rad(3.2) * mag
		shake_yaw = cos(_shake_time * 0.91) * deg_to_rad(2.4) * mag
		shake_roll = sin(_shake_time * 1.47) * deg_to_rad(4.0) * mag

	if _fire_shake_trauma > 0.001:
		_fire_shake_time += delta * 74.0
		var fmag: float = pow(_fire_shake_trauma, 1.35)
		var ads_shake_damp: float = lerpf(1.0, 0.55, w_ads_live)
		shake_pitch += sin(_fire_shake_time * 1.27) * deg_to_rad(2.2) * fmag * ads_shake_damp
		shake_yaw += cos(_fire_shake_time * 1.09) * deg_to_rad(1.4) * fmag * ads_shake_damp
		shake_roll += sin(_fire_shake_time * 1.63) * deg_to_rad(2.6) * fmag * ads_shake_damp

	var vault_pitch: float = 0.0
	if stance == GameConstants.Stance.VAULTING:
		var vt: float = clampf(1.0 - (_vault_timer / VAULT_DURATION), 0.0, 1.0)
		vault_pitch = -sin(vt * PI) * deg_to_rad(7.0)

	camera.rotation = Vector3(shake_pitch + vault_pitch, shake_yaw, _camera_roll_rad + shake_roll)

	# Fast framerate-independent recovery of visual firing micro-trauma & transient FOV shockwave
	var safe_dt: float = maxf(delta, 0.0)
	if _fire_shake_trauma > 0.0:
		_fire_shake_trauma = maxf(_fire_shake_trauma - 7.5 * safe_dt, 0.0)
	if absf(_fire_fov_punch_deg) > 0.0001:
		_fire_fov_punch_deg = lerpf(_fire_fov_punch_deg, 0.0, 1.0 - exp(-18.0 * safe_dt))
		if absf(_fire_fov_punch_deg) < 0.005:
			_fire_fov_punch_deg = 0.0


# --- Signal Handlers ---

func _update_recoil_recovery(delta: float) -> void:
	var safe_dt: float = maxf(delta, 0.0)
	if _recoil_recover_delay > 0.0:
		_recoil_recover_delay = maxf(_recoil_recover_delay - safe_dt, 0.0)
		return
	if absf(_recoil_pitch_offset) < 0.00001 and absf(_recoil_yaw_offset) < 0.00001:
		_recoil_pitch_offset = 0.0
		_recoil_yaw_offset = 0.0
		return
	var alpha: float = 1.0 - exp(-6.8 * safe_dt)
	var dpitch: float = _recoil_pitch_offset * alpha
	var dyaw: float = _recoil_yaw_offset * alpha
	_recoil_pitch_offset -= dpitch
	_recoil_yaw_offset -= dyaw
	if is_instance_valid(head_pivot) and absf(dpitch) > 0.0:
		var max_pitch: float = deg_to_rad(82.0)
		head_pivot.rotation.x = clampf(head_pivot.rotation.x - dpitch, -max_pitch, max_pitch)
	if absf(dyaw) > 0.0:
		rotate_y(-dyaw)


func _on_weapon_recoil_kick(pitch_deg: float, yaw_deg: float) -> void:
	var pitch_rad: float = deg_to_rad(pitch_deg)
	var perm_pitch: float = pitch_rad * 0.28
	var rec_pitch: float = pitch_rad * 0.72
	if is_instance_valid(head_pivot):
		var prev_pitch: float = head_pivot.rotation.x
		var max_pitch: float = deg_to_rad(82.0)
		var new_pitch: float = clampf(prev_pitch + perm_pitch + rec_pitch, -max_pitch, max_pitch)
		var actual_delta: float = new_pitch - prev_pitch
		head_pivot.rotation.x = new_pitch
		var applied_rec_pitch: float = minf(rec_pitch, maxf(actual_delta, 0.0)) if rec_pitch >= 0.0 else rec_pitch
		_recoil_pitch_offset = clampf(_recoil_pitch_offset + applied_rec_pitch, 0.0, deg_to_rad(14.0))

	var yaw_rad: float = deg_to_rad(yaw_deg)
	var perm_yaw: float = yaw_rad * 0.35
	var rec_yaw: float = yaw_rad * 0.65
	rotate_y(perm_yaw + rec_yaw)
	_recoil_yaw_offset = clampf(_recoil_yaw_offset + rec_yaw, -deg_to_rad(5.0), deg_to_rad(5.0))

	_recoil_recover_delay = 0.14
	apply_camera_shake(clampf(pitch_deg * 0.032, 0.018, 0.11))


func _on_damageable_damaged(
	amount: float,
	damage_type: int,
	_hit_zone: int,
	_world_pos: Vector3,
	attacker_pos: Vector3,
	_attacker_name: String,
	_weapon_name: String
) -> void:
	if is_instance_valid(damageable):
		current_hp = damageable.current_hp
	else:
		current_hp = maxf(current_hp - amount, 0.0)
	_time_since_damage = 0.0
	_last_damage_origin = attacker_pos
	apply_camera_shake(clampf(amount / 45.0, 0.14, 0.65))
	add_suppression(clampf(amount / 75.0, 0.12, 0.45))
	var au_dmg: Node = _audio()
	if au_dmg != null and au_dmg.has_method("play_player_hurt"):
		au_dmg.call("play_player_hurt", amount, damage_type)
	_sync_health_audio(true)
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("player_health_changed", current_hp, max_hp, attacker_pos)
	_emit_bandage_state_if_changed(false)


func _on_damageable_died(
	_attacker_name: String,
	_weapon_name: String,
	_is_headshot: bool,
	_world_pos: Vector3
) -> void:
	if is_downed:
		return
	is_downed = true
	current_hp = 0.0
	stance = GameConstants.Stance.DOWNED
	_is_sprinting = false
	_bandage_progress = 0.0
	is_cover_mounted = false
	_touch_ads_held = false
	_manual_lean_dir = 0
	_touch_lean_left_held = false
	_touch_lean_right_held = false
	_touch_lean_from_state = false
	_kb_lean_active = false
	reset_recoil_offset()
	_fire_shake_trauma = 0.0
	_fire_fov_punch_deg = 0.0
	_last_applied_fov_punch_deg = 0.0
	_force_drop_ads()

	var au_die: Node = _audio()
	if au_die != null and au_die.has_method("play_player_hurt"):
		au_die.call("play_player_hurt", 100.0, 0)
	_sync_health_audio(true)

	var md: MortarDesignator = _resolve_mortar_designator()
	if is_instance_valid(md) and md.is_active:
		md.cancel_designator()
		_mortar_active = false

	if is_instance_valid(weapon_system):
		weapon_system.set_actions_blocked(true)

	var can_revive: bool = false
	var tree: SceneTree = get_tree()
	if tree != null:
		for sn in tree.get_nodes_in_group("squad"):
			if is_instance_valid(sn) and not _get_prop_bool(sn, "is_downed", false) and not _get_prop_bool(sn, "is_dead", false):
				can_revive = true
				break

	_emit_bandage_state_if_changed(true)
	_update_stance_signals()
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("player_downed", can_revive)


func _on_touch_move_vector(move_vec: Vector2, sprinting: bool) -> void:
	_touch_move = move_vec
	_touch_sprinting = sprinting


func _on_touch_look_delta(delta_vec: Vector2) -> void:
	_apply_look_delta(delta_vec, true)


func _on_touch_fire_state(firing: bool) -> void:
	if _cinematic_locked:
		_touch_firing = false
		return
	_touch_firing = firing


func _is_ads_sustained_by_fire() -> bool:
	return (
		_auto_ads_from_fire
		or (
			(_touch_firing or (is_instance_valid(weapon_system) and (weapon_system.has_buffered_ads_tap_shot() or weapon_system.is_ads_tap_hold_active())))
			and _get_prop_bool(_state(), "auto_ads_on_fire", true)
			and not is_downed
			and not _mortar_active
			and stance != GameConstants.Stance.BANDAGING
			and stance != GameConstants.Stance.VAULTING
			and stance != GameConstants.Stance.DRAGGING_ALLY
			and is_instance_valid(weapon_system)
			and not weapon_system.is_reloading
			and not weapon_system.is_drawing_weapon()
		)
	)


func _on_touch_ads_toggled() -> void:
	if _cinematic_locked or is_downed or _mortar_active or stance == GameConstants.Stance.BANDAGING or stance == GameConstants.Stance.VAULTING or stance == GameConstants.Stance.DRAGGING_ALLY:
		_force_drop_ads()
		return
	if is_instance_valid(weapon_system) and weapon_system.is_reloading:
		_force_drop_ads()
		return
	_touch_ads = not _touch_ads
	_touch_ads_held = false
	if _touch_ads:
		_is_sprinting = false
	else:
		if _is_ads_sustained_by_fire():
			_auto_ads_from_fire = true
			is_ads = true
			_prev_want_ads = true
		else:
			_force_drop_ads()


func _on_touch_ads_state(is_holding: bool) -> void:
	_touch_ads_held = is_holding
	if not is_holding:
		_touch_ads = false
		if _is_ads_sustained_by_fire():
			_auto_ads_from_fire = true
			is_ads = true
			_prev_want_ads = true
		else:
			_force_drop_ads()
		return
	if _cinematic_locked or is_downed or _mortar_active or stance == GameConstants.Stance.BANDAGING or stance == GameConstants.Stance.VAULTING or stance == GameConstants.Stance.DRAGGING_ALLY:
		_touch_ads_held = false
		_force_drop_ads()
		return
	if is_instance_valid(weapon_system) and (weapon_system.is_reloading or weapon_system.is_actions_blocked()):
		_touch_ads_held = false
		_force_drop_ads()
		return
	_touch_ads = true
	_is_sprinting = false


func _on_touch_reload_pressed() -> void:
	if _cinematic_locked:
		return
	_handle_reload_request()


func _on_touch_crouch_pressed() -> void:
	if not is_downed and not _cinematic_locked:
		_pending_crouch_press = true


func _on_touch_prone_pressed() -> void:
	if not is_downed and not _cinematic_locked:
		_pending_prone_press = true


func _on_touch_jump_vault_pressed() -> void:
	if not is_downed and not _cinematic_locked:
		_pending_jump_press = true


func _on_touch_weapon_slot_pressed(slot_index: int) -> void:
	if _cinematic_locked:
		return
	_handle_weapon_slot_request(slot_index)


func _on_touch_frag_pressed() -> void:
	if not is_downed and not _mortar_active and not _cinematic_locked and stance != GameConstants.Stance.BANDAGING and is_instance_valid(weapon_system):
		weapon_system.throw_frag()


func _on_touch_smoke_pressed() -> void:
	if not is_downed and not _mortar_active and not _cinematic_locked and stance != GameConstants.Stance.BANDAGING and is_instance_valid(weapon_system):
		weapon_system.throw_smoke()


func _on_touch_interact_state(is_holding: bool) -> void:
	_touch_interact_held = is_holding and not _cinematic_locked


func _on_touch_ping_pressed() -> void:
	if not is_downed and not _cinematic_locked:
		_pending_ping_press = true


func _on_touch_bandage_pressed() -> void:
	if not is_downed and not _cinematic_locked:
		_pending_bandage_press = true


func _on_touch_lean_left_state(is_active: bool) -> void:
	_touch_lean_left_held = is_active and not _cinematic_locked
	if is_downed or _cinematic_locked:
		_manual_lean_dir = 0
		_touch_lean_from_state = false
		return
	if is_active:
		_touch_lean_from_state = true
		_manual_lean_dir = -1
	else:
		if _touch_lean_right_held:
			_manual_lean_dir = 1
		elif _manual_lean_dir == -1 and (_touch_lean_from_state or _get_prop_bool(_state(), "lean_hold_mode", false)):
			_manual_lean_dir = 0
			_touch_lean_from_state = false


func _on_touch_lean_right_state(is_active: bool) -> void:
	_touch_lean_right_held = is_active and not _cinematic_locked
	if is_downed or _cinematic_locked:
		_manual_lean_dir = 0
		_touch_lean_from_state = false
		return
	if is_active:
		_touch_lean_from_state = true
		_manual_lean_dir = 1
	else:
		if _touch_lean_left_held:
			_manual_lean_dir = -1
		elif _manual_lean_dir == 1 and (_touch_lean_from_state or _get_prop_bool(_state(), "lean_hold_mode", false)):
			_manual_lean_dir = 0
			_touch_lean_from_state = false


func _on_touch_lean_toggled(direction: int) -> void:
	_touch_lean_from_state = false
	if is_downed or _cinematic_locked:
		_manual_lean_dir = 0
		return
	var d: int = clampi(direction, -1, 1)
	if d == 0:
		_manual_lean_dir = 0
	elif _manual_lean_dir == d:
		_manual_lean_dir = 0
	else:
		_manual_lean_dir = d


func _on_mortar_designator_toggled(active: bool) -> void:
	_mortar_active = active
	if active:
		_touch_ads_held = false
		_force_drop_ads()
		if is_instance_valid(weapon_system):
			weapon_system.set_firing(false)
			weapon_system.set_ads(false)
			weapon_system.set_actions_blocked(true)
	else:
		_mortar_fire_lockout = true


func _on_weapon_reload_started(_weapon_id: String, _duration: float) -> void:
	_force_drop_ads()
