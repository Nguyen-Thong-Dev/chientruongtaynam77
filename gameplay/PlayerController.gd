class_name PlayerController
extends CharacterBody3D

# BF6-Inspired Kinesthetic FPS Player Controller (Slide, Vault, Cover-Mount, Aim Assist, Drag-Revive)

const STAND_HEIGHT: float = 1.78
const CROUCH_HEIGHT: float = 1.15
const CAPSULE_RADIUS: float = 0.38
const HEAD_Y_STAND: float = 1.62
const HEAD_Y_CROUCH: float = 1.02
const HEAD_Y_DOWNED: float = 0.55

const GRAVITY: float = 20.0
const JUMP_VELOCITY: float = 6.2
const WALK_SPEED: float = 4.6
const SPRINT_SPEED: float = 7.4
const CROUCH_SPEED: float = 2.7
const SLIDE_SPEED: float = 9.6
const SLIDE_DURATION: float = 0.62
const SLIDE_COOLDOWN: float = 0.45
const DRAG_SPEED: float = 2.2
const VAULT_DURATION: float = 0.36

const ACCEL_GROUND: float = 16.0
const DECEL_GROUND: float = 13.5
const ACCEL_AIR: float = 4.5

const REGEN_DELAY: float = 5.5
const REGEN_RATE: float = 14.0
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
var is_sprinting: bool = false
var is_ads: bool = false

var collision_shape: CollisionShape3D = null
var capsule_shape: CapsuleShape3D = null
var head_pivot: Node3D = null
var camera: Camera3D = null
var weapon_system: WeaponSystem = null
var damageable: DamageableComponent = null

# Movement & Kinesthetic state
var _crouch_toggled: bool = false
var _slide_timer: float = 0.0
var _slide_cooldown_timer: float = 0.0
var _slide_dir: Vector3 = Vector3.FORWARD

var _vault_timer: float = 0.0
var _vault_start_pos: Vector3 = Vector3.ZERO
var _vault_mid_pos: Vector3 = Vector3.ZERO
var _vault_end_pos: Vector3 = Vector3.ZERO

var _stamina_regen_delay: float = 0.0
var _last_emitted_stamina: float = 100.0
var _last_emitted_stance: int = GameConstants.Stance.STANDING
var _last_emitted_mounted: bool = false
var _footstep_dist: float = 0.0

# Health, Suppression & Shake
var _time_since_damage: float = 10.0
var _last_damage_origin: Vector3 = Vector3.ZERO
var _suppression_hold: float = 0.0
var _last_emitted_suppression: float = 0.0
var _shake_trauma: float = 0.0
var _shake_time: float = 0.0
var _camera_roll_rad: float = 0.0
var _frame_look_delta: Vector2 = Vector2.ZERO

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
var _touch_interact_held: bool = false
var _pending_jump_press: bool = false
var _pending_crouch_press: bool = false

# Deterministic test simulation hooks
var _use_simulated_input: bool = false
var _sim_move: Vector2 = Vector2.ZERO
var _sim_sprint: bool = false
var _sim_crouch: bool = false
var _sim_prev_crouch: bool = false
var _sim_fire: bool = false
var _sim_ads: bool = false
var _sim_interact: bool = false
var _prev_want_fire: bool = false
var _prev_want_ads: bool = false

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


func _eb() -> Node:
	if _cached_eb == null:
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_eb = tree.root.get_node_or_null("EventBus")
	return _cached_eb


func _audio() -> Node:
	if _cached_audio == null:
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_audio = tree.root.get_node_or_null("AudioManager")
	return _cached_audio


func _state() -> Node:
	if _cached_state == null:
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_state = tree.root.get_node_or_null("CampaignState")
	return _cached_state


func _ready() -> void:
	collision_layer = GameConstants.LAYER_PLAYER
	collision_mask = GameConstants.MASK_PLAYER_MOVE
	floor_stop_on_slope = true
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.25

	if not is_in_group("player"):
		add_to_group("player")

	_build_player_rig()
	_connect_signals()

	current_hp = max_hp
	current_stamina = max_stamina
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("player_health_changed", current_hp, max_hp, Vector3.ZERO)
		eb.emit_signal("player_stamina_changed", current_stamina, max_stamina)
		eb.emit_signal("player_stance_changed", stance, is_cover_mounted)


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
		camera.fov = GameConstants.BASE_FOV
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


func _connect_signals() -> void:
	var eb: Node = _eb()
	if eb == null:
		return
	var pairs: Array = [
		["touch_move_vector", _on_touch_move_vector],
		["touch_look_delta", _on_touch_look_delta],
		["touch_fire_state", _on_touch_fire_state],
		["touch_ads_toggled", _on_touch_ads_toggled],
		["touch_reload_pressed", _on_touch_reload_pressed],
		["touch_crouch_pressed", _on_touch_crouch_pressed],
		["touch_jump_vault_pressed", _on_touch_jump_vault_pressed],
		["touch_weapon_slot_pressed", _on_touch_weapon_slot_pressed],
		["touch_frag_pressed", _on_touch_frag_pressed],
		["touch_smoke_pressed", _on_touch_smoke_pressed],
		["touch_interact_state", _on_touch_interact_state],
	]
	for pair_item in pairs:
		var pair: Array = pair_item as Array
		var sig_name: String = str(pair[0])
		var cb: Callable = pair[1] as Callable
		if eb.has_signal(sig_name) and not eb.is_connected(sig_name, cb):
			eb.connect(sig_name, cb)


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
	_poll_discrete_actions()
	_update_health_and_suppression(delta)

	if is_downed:
		_process_downed_state(delta)
		_sync_camera_and_viewmodel(delta)
		return

	_update_drag_and_revive(delta)

	if stance == GameConstants.Stance.VAULTING:
		_process_vaulting(delta)
	else:
		_process_locomotion(delta)

	_update_cover_mount()
	_update_stance_signals()
	_sync_weapon_controls()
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
	if is_instance_valid(weapon_system) and not is_downed:
		_prev_want_fire = fire
		_prev_want_ads = ads
		weapon_system.set_firing(fire)
		weapon_system.set_ads(ads)


func clear_simulated_input() -> void:
	_use_simulated_input = false
	_sim_move = Vector2.ZERO
	_sim_sprint = false
	_sim_crouch = false
	_sim_prev_crouch = false
	_sim_fire = false
	_sim_ads = false
	_sim_interact = false


func trigger_simulated_jump() -> void:
	_pending_jump_press = true


func set_simulated_interact(holding: bool) -> void:
	_sim_interact = holding


func get_camera() -> Camera3D:
	return camera


func get_weapon_system() -> WeaponSystem:
	return weapon_system


func get_damageable() -> DamageableComponent:
	return damageable


func get_stance() -> int:
	return stance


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


func revive_player(by_callsign: String = "MINH-33") -> void:
	if not is_downed:
		return
	is_downed = false
	stance = GameConstants.Stance.STANDING
	_crouch_toggled = false
	if is_instance_valid(damageable):
		damageable.is_dead = false
		damageable.current_hp = max_hp * 0.60
		current_hp = damageable.current_hp
	else:
		current_hp = max_hp * 0.60

	if is_instance_valid(weapon_system):
		weapon_system.set_actions_blocked(false)
	var au: Node = _audio()
	if au != null:
		au.call("play_revive_sound", true)
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("player_health_changed", current_hp, max_hp, Vector3.ZERO)
		eb.emit_signal("player_revived", by_callsign)
	_update_stance_signals()


# --- Internal Locomotion, Slide, Vault & Cover Mount ---

func _poll_discrete_actions() -> void:
	if is_downed:
		_pending_jump_press = false
		_pending_crouch_press = false
		return

	if not _use_simulated_input:
		if Input.is_action_just_pressed("jump"):
			_pending_jump_press = true
		if Input.is_action_just_pressed("crouch"):
			_pending_crouch_press = true
		if Input.is_action_just_pressed("reload") and is_instance_valid(weapon_system):
			weapon_system.start_reload()
		if Input.is_action_just_pressed("throw_frag") and is_instance_valid(weapon_system):
			weapon_system.throw_frag()
		if Input.is_action_just_pressed("throw_smoke") and is_instance_valid(weapon_system):
			weapon_system.throw_smoke()
		if Input.is_action_just_pressed("weapon_1") and is_instance_valid(weapon_system):
			weapon_system.equip_slot(0)
		if Input.is_action_just_pressed("weapon_2") and is_instance_valid(weapon_system):
			weapon_system.equip_slot(1)
		if Input.is_action_just_pressed("weapon_3") and is_instance_valid(weapon_system):
			weapon_system.equip_slot(2)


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
	var sprint_req: bool = Input.is_action_pressed("sprint") or _touch_sprinting
	var interact_req: bool = Input.is_action_pressed("interact") or _touch_interact_held
	return {
		"move": combined_move,
		"sprint": sprint_req,
		"interact": interact_req,
	}


func _process_locomotion(delta: float) -> void:
	if _slide_cooldown_timer > 0.0:
		_slide_cooldown_timer = maxf(_slide_cooldown_timer - delta, 0.0)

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
	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()

	# Handle crouch / Tactical Slide trigger
	if _pending_crouch_press:
		_pending_crouch_press = false
		if not is_dragging:
			var fast_enough_for_slide: bool = (is_sprinting or (sprint_req and move_vec.length() > 0.25) or horiz_speed >= 5.5)
			if stance != GameConstants.Stance.SLIDING and is_on_floor() and fast_enough_for_slide and _slide_cooldown_timer <= 0.0:
				_start_tactical_slide(wish_dir, fwd_flat)
			elif stance == GameConstants.Stance.SLIDING:
				_slide_timer = 0.0
				stance = GameConstants.Stance.CROUCHING
				_crouch_toggled = true
			elif stance == GameConstants.Stance.CROUCHING:
				if _has_standing_headroom():
					stance = GameConstants.Stance.STANDING
					_crouch_toggled = false
			else:
				stance = GameConstants.Stance.CROUCHING
				_crouch_toggled = true

	# Handle jump / Vault trigger
	if _pending_jump_press:
		_pending_jump_press = false
		if not is_dragging:
			if _try_start_vault(fwd_flat):
				return
			if stance == GameConstants.Stance.SLIDING or stance == GameConstants.Stance.CROUCHING:
				if _has_standing_headroom():
					stance = GameConstants.Stance.STANDING
					_crouch_toggled = false
					_slide_timer = 0.0
			if is_on_floor():
				velocity.y = JUMP_VELOCITY

	# Gravity
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif velocity.y < 0.0:
		velocity.y = -0.1

	# Active Tactical Slide physics
	if stance == GameConstants.Stance.SLIDING:
		is_sprinting = false
		_slide_timer -= delta
		var slide_ratio: float = clampf(_slide_timer / SLIDE_DURATION, 0.0, 1.0)
		var cur_slide_spd: float = lerpf(CROUCH_SPEED, SLIDE_SPEED, pow(slide_ratio, 0.65))
		velocity.x = _slide_dir.x * cur_slide_spd
		velocity.z = _slide_dir.z * cur_slide_spd
		if _slide_timer <= 0.0:
			_slide_cooldown_timer = SLIDE_COOLDOWN
			if _sim_crouch or _crouch_toggled or not _has_standing_headroom():
				stance = GameConstants.Stance.CROUCHING
				_crouch_toggled = true
			else:
				stance = GameConstants.Stance.STANDING
		move_and_slide()
		_update_stamina(delta, false)
		return

	# Resolve sprint state
	var forward_moving: bool = (move_vec.y < -0.15) if not _use_simulated_input else (move_vec.length() > 0.25)
	var can_sprint: bool = (
		sprint_req
		and forward_moving
		and not is_dragging
		and not is_ads
		and stance == GameConstants.Stance.STANDING
		and current_stamina > 4.0
		and is_on_floor()
	)
	is_sprinting = can_sprint
	_update_stamina(delta, is_sprinting)

	var target_speed: float = WALK_SPEED
	if is_dragging:
		target_speed = DRAG_SPEED
	elif stance == GameConstants.Stance.CROUCHING:
		target_speed = CROUCH_SPEED
	elif is_sprinting:
		target_speed = SPRINT_SPEED
	elif is_ads:
		target_speed = WALK_SPEED * 0.72

	var target_vx: float = wish_dir.x * target_speed
	var target_vz: float = wish_dir.z * target_speed
	var rate: float = ACCEL_GROUND if wish_dir.length_squared() > 0.01 else DECEL_GROUND
	if not is_on_floor():
		rate = ACCEL_AIR

	velocity.x = lerpf(velocity.x, target_vx, minf(delta * rate, 1.0))
	velocity.z = lerpf(velocity.z, target_vz, minf(delta * rate, 1.0))

	move_and_slide()

	# Footstep cadence
	if is_on_floor() and not is_dragging:
		var step_horiz: float = Vector2(velocity.x, velocity.z).length()
		if step_horiz > 1.2:
			_footstep_dist += step_horiz * delta
			var stride: float = 2.25 if is_sprinting else 1.85
			if _footstep_dist >= stride:
				_footstep_dist = 0.0
				var au_fs: Node = _audio()
				if au_fs != null:
					au_fs.call("play_footstep", global_position, GameConstants.SurfaceMaterial.DIRT, is_sprinting)


func _start_tactical_slide(wish_dir: Vector3, fwd_flat: Vector3) -> void:
	stance = GameConstants.Stance.SLIDING
	_slide_timer = SLIDE_DURATION
	is_sprinting = false
	if wish_dir.length_squared() > 0.05:
		_slide_dir = wish_dir.normalized()
	else:
		_slide_dir = fwd_flat
	velocity.x = _slide_dir.x * SLIDE_SPEED
	velocity.z = _slide_dir.z * SLIDE_SPEED
	var au_sl: Node = _audio()
	if au_sl != null:
		au_sl.call("play_footstep", global_position, GameConstants.SurfaceMaterial.DIRT, true)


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

	# Start smooth vault arc
	stance = GameConstants.Stance.VAULTING
	_vault_timer = VAULT_DURATION
	_vault_start_pos = global_position
	_vault_mid_pos = Vector3(top_pos.x, top_pos.y + 0.22, top_pos.z)
	_vault_end_pos = top_pos + fwd_flat * 0.65 + Vector3(0.0, 0.06, 0.0)
	velocity = Vector3.ZERO
	_crouch_toggled = false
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
		and is_on_floor()
		and stance != GameConstants.Stance.SLIDING
		and stance != GameConstants.Stance.VAULTING
		and stance != GameConstants.Stance.DRAGGING_ALLY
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


func _has_standing_headroom() -> bool:
	var world: World3D = get_world_3d()
	if world == null or world.direct_space_state == null:
		return true
	var from_p: Vector3 = global_position + Vector3(0.0, 0.9, 0.0)
	var to_p: Vector3 = global_position + Vector3(0.0, STAND_HEIGHT + 0.06, 0.0)
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from_p, to_p, GameConstants.MASK_PLAYER_MOVE)
	q.exclude = [get_rid()]
	return world.direct_space_state.intersect_ray(q).is_empty()


func _update_stamina(delta: float, draining: bool) -> void:
	if draining:
		current_stamina = maxf(current_stamina - 18.0 * delta, 0.0)
		_stamina_regen_delay = 0.8
	else:
		if _stamina_regen_delay > 0.0:
			_stamina_regen_delay = maxf(_stamina_regen_delay - delta, 0.0)
		else:
			current_stamina = minf(current_stamina + 22.0 * delta, max_stamina)

	if absf(current_stamina - _last_emitted_stamina) >= 0.5 or (current_stamina == max_stamina and _last_emitted_stamina != max_stamina):
		_last_emitted_stamina = current_stamina
		var eb: Node = _eb()
		if eb != null:
			eb.emit_signal("player_stamina_changed", current_stamina, max_stamina)


func _update_stance_signals() -> void:
	if stance != _last_emitted_stance or is_cover_mounted != _last_emitted_mounted:
		_last_emitted_stance = stance
		_last_emitted_mounted = is_cover_mounted
		var eb: Node = _eb()
		if eb != null:
			eb.emit_signal("player_stance_changed", stance, is_cover_mounted)


# --- Health, Suppression & Downed State ---

func _update_health_and_suppression(delta: float) -> void:
	_time_since_damage += delta
	if not is_downed and _time_since_damage >= REGEN_DELAY and current_hp < max_hp:
		var heal_amt: float = REGEN_RATE * delta
		if is_instance_valid(damageable):
			damageable.heal(heal_amt)
			current_hp = damageable.current_hp
		else:
			current_hp = minf(current_hp + heal_amt, max_hp)
		var eb: Node = _eb()
		if eb != null:
			eb.emit_signal("player_health_changed", current_hp, max_hp, Vector3.ZERO)

	if _suppression_hold > 0.0:
		_suppression_hold = maxf(_suppression_hold - delta, 0.0)
	elif suppression > 0.0:
		suppression = maxf(suppression - 0.24 * delta, 0.0)
		_emit_suppression_if_changed(false)

	if _shake_trauma > 0.0:
		_shake_trauma = maxf(_shake_trauma - 1.85 * delta, 0.0)


func _emit_suppression_if_changed(force: bool) -> void:
	if force or absf(suppression - _last_emitted_suppression) >= 0.02 or (suppression == 0.0 and _last_emitted_suppression > 0.0):
		_last_emitted_suppression = suppression
		var eb: Node = _eb()
		if eb != null:
			eb.emit_signal("player_suppression_changed", suppression)
		var au: Node = _audio()
		if au != null:
			au.call("set_suppression", suppression)


func _process_downed_state(delta: float) -> void:
	is_sprinting = false
	is_ads = false
	is_cover_mounted = false
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	velocity.x = lerpf(velocity.x, 0.0, minf(delta * 8.0, 1.0))
	velocity.z = lerpf(velocity.z, 0.0, minf(delta * 8.0, 1.0))
	move_and_slide()
	if is_instance_valid(weapon_system):
		weapon_system.set_actions_blocked(true)
	_emit_drag_prompt(false, "", 0.0, false)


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
		if _dragging_target != nearest_downed:
			_dragging_target = nearest_downed
			var au_dr: Node = _audio()
			if au_dr != null:
				au_dr.call("play_revive_sound", false)
		stance = GameConstants.Stance.DRAGGING_ALLY
		is_sprinting = false
		is_ads = false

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

	var cs: Node = _state()
	var sens: float = _get_prop_float(cs, "look_sensitivity", 1.0)
	if is_ads:
		var ads_scale: float = _get_prop_float(cs, "ads_sensitivity_scale", 0.62)
		sens *= ads_scale

	var scaled_delta: Vector2 = raw_delta * sens
	var assist_pull: Vector2 = Vector2.ZERO
	var assist_str: float = _get_prop_float(cs, "aim_assist_strength", 0.75)

	if is_touch and assist_str > 0.01:
		var assist: Dictionary = _compute_mobile_aim_assist(scaled_delta, assist_str)
		var friction: float = float(assist.get("friction", 1.0))
		scaled_delta *= friction
		assist_pull = assist.get("pull", Vector2.ZERO) as Vector2

	var yaw_rad: float = -deg_to_rad(scaled_delta.x) + assist_pull.x
	var inv_y: bool = _get_prop_bool(cs, "invert_y", false)
	var pitch_sign: float = 1.0 if inv_y else -1.0
	var pitch_rad: float = deg_to_rad(scaled_delta.y) * pitch_sign + assist_pull.y

	rotate_y(yaw_rad)
	if is_instance_valid(head_pivot):
		var new_pitch: float = clampf(head_pivot.rotation.x + pitch_rad, deg_to_rad(-82.0), deg_to_rad(82.0))
		head_pivot.rotation.x = new_pitch

	_frame_look_delta += scaled_delta


func _compute_mobile_aim_assist(input_delta: Vector2, raw_strength: float) -> Dictionary:
	var default_res: Dictionary = {"friction": 1.0, "pull": Vector2.ZERO}
	if not is_instance_valid(camera):
		return default_res
	var tree: SceneTree = get_tree()
	if tree == null:
		return default_res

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


func _sync_weapon_controls() -> void:
	if not is_instance_valid(weapon_system):
		return

	var blocked: bool = (
		is_downed
		or stance == GameConstants.Stance.VAULTING
		or stance == GameConstants.Stance.DRAGGING_ALLY
	)
	weapon_system.set_actions_blocked(blocked)

	var want_fire: bool = false
	var want_ads: bool = false
	if _use_simulated_input:
		want_fire = _sim_fire
		want_ads = _sim_ads
	else:
		want_fire = Input.is_action_pressed("fire") or _touch_firing
		want_ads = Input.is_action_pressed("ads") or _touch_ads

	is_ads = want_ads and not blocked and not is_sprinting and stance != GameConstants.Stance.SLIDING
	if is_ads != _prev_want_ads or blocked:
		_prev_want_ads = is_ads
		weapon_system.set_ads(is_ads)

	var eff_fire: bool = want_fire and not blocked
	if eff_fire != _prev_want_fire or blocked:
		_prev_want_fire = eff_fire
		weapon_system.set_firing(eff_fire)

	var horiz_spd: float = Vector2(velocity.x, velocity.z).length()
	var spd_ratio: float = clampf(horiz_spd / SPRINT_SPEED, 0.0, 1.3)
	weapon_system.set_movement_telemetry(
		spd_ratio,
		is_sprinting,
		stance == GameConstants.Stance.SLIDING,
		is_on_floor(),
		is_cover_mounted,
		velocity,
		_frame_look_delta
	)


func _sync_camera_and_viewmodel(delta: float) -> void:
	# Smooth capsule & head height transition
	var target_h: float = STAND_HEIGHT
	var target_head_y: float = HEAD_Y_STAND
	if is_downed:
		target_h = CROUCH_HEIGHT
		target_head_y = HEAD_Y_DOWNED
	elif stance == GameConstants.Stance.CROUCHING or stance == GameConstants.Stance.SLIDING:
		target_h = CROUCH_HEIGHT
		target_head_y = HEAD_Y_CROUCH

	if capsule_shape != null and is_instance_valid(collision_shape):
		capsule_shape.height = lerpf(capsule_shape.height, target_h, minf(delta * 12.0, 1.0))
		collision_shape.position.y = capsule_shape.height * 0.5

	if is_instance_valid(head_pivot):
		head_pivot.position.y = lerpf(head_pivot.position.y, target_head_y, minf(delta * 12.0, 1.0))

	if not is_instance_valid(camera):
		return

	# Dynamic BF6 FOV blending (ADS vs Slide vs Sprint vs Base)
	var base_fov: float = GameConstants.BASE_FOV
	if stance == GameConstants.Stance.SLIDING:
		base_fov = GameConstants.SLIDE_FOV
	elif is_sprinting:
		base_fov = GameConstants.SPRINT_FOV

	var target_fov: float = base_fov
	if is_instance_valid(weapon_system):
		var w_ads: float = weapon_system.get_ads_weight()
		target_fov = lerpf(base_fov, weapon_system.get_ads_fov(), w_ads)
	camera.fov = lerpf(camera.fov, target_fov, minf(delta * 11.0, 1.0))

	# Slide roll, downed roll, vault dip & camera shake trauma
	var target_roll: float = 0.0
	if is_downed:
		target_roll = deg_to_rad(10.0)
	elif stance == GameConstants.Stance.SLIDING:
		target_roll = deg_to_rad(-8.0)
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

	var vault_pitch: float = 0.0
	if stance == GameConstants.Stance.VAULTING:
		var vt: float = clampf(1.0 - (_vault_timer / VAULT_DURATION), 0.0, 1.0)
		vault_pitch = -sin(vt * PI) * deg_to_rad(7.0)

	camera.rotation = Vector3(shake_pitch + vault_pitch, shake_yaw, _camera_roll_rad + shake_roll)


# --- Signal Handlers ---

func _on_weapon_recoil_kick(pitch_deg: float, yaw_deg: float) -> void:
	if is_instance_valid(head_pivot):
		var new_pitch: float = clampf(head_pivot.rotation.x + deg_to_rad(pitch_deg), deg_to_rad(-82.0), deg_to_rad(82.0))
		head_pivot.rotation.x = new_pitch
	rotate_y(deg_to_rad(yaw_deg))
	apply_camera_shake(clampf(pitch_deg * 0.045, 0.03, 0.22))


func _on_damageable_damaged(
	amount: float,
	_damage_type: int,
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
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("player_health_changed", current_hp, max_hp, attacker_pos)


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
	is_sprinting = false
	is_ads = false
	is_cover_mounted = false
	if is_instance_valid(weapon_system):
		weapon_system.set_actions_blocked(true)

	var can_revive: bool = false
	var tree: SceneTree = get_tree()
	if tree != null:
		for sn in tree.get_nodes_in_group("squad"):
			if is_instance_valid(sn) and not _get_prop_bool(sn, "is_downed", false) and not _get_prop_bool(sn, "is_dead", false):
				can_revive = true
				break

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
	_touch_firing = firing


func _on_touch_ads_toggled() -> void:
	_touch_ads = not _touch_ads


func _on_touch_reload_pressed() -> void:
	if not is_downed and is_instance_valid(weapon_system):
		weapon_system.start_reload()


func _on_touch_crouch_pressed() -> void:
	if not is_downed:
		_pending_crouch_press = true


func _on_touch_jump_vault_pressed() -> void:
	if not is_downed:
		_pending_jump_press = true


func _on_touch_weapon_slot_pressed(slot_index: int) -> void:
	if not is_downed and is_instance_valid(weapon_system):
		weapon_system.equip_slot(slot_index)


func _on_touch_frag_pressed() -> void:
	if not is_downed and is_instance_valid(weapon_system):
		weapon_system.throw_frag()


func _on_touch_smoke_pressed() -> void:
	if not is_downed and is_instance_valid(weapon_system):
		weapon_system.throw_smoke()


func _on_touch_interact_state(is_holding: bool) -> void:
	_touch_interact_held = is_holding
