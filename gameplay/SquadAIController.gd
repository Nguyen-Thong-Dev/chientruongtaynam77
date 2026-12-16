class_name SquadAIController
extends CharacterBody3D

# Battlefield 6-Inspired Tactical Squadmate AI, Drag-and-Revive & Fireteam Support Controller
# Supports Tieu Doi 3 ("Bao Lua"): HUNG-30 (Leader/AKM), NAM-32 (Support/RPD), DUNG-33 (Engineer-Medic/B41)

const CAPSULE_RADIUS: float = 0.36
const STAND_HEIGHT: float = 1.76
const DOWNED_HEIGHT: float = 0.72

const GRAVITY: float = 20.0
const WALK_SPEED: float = 4.6
const SPRINT_SPEED: float = 6.6
const CROUCH_SPEED: float = 2.6
const ACCEL_RATE: float = 12.0
const TURN_SPEED: float = 10.5

const MAX_BLEEDOUT_TIME: float = 45.0
const ENGAGE_RANGE_DEFAULT: float = 72.0
const ENGAGE_RANGE_RPD: float = 86.0
const SMOKE_ORDER_COOLDOWN: float = 12.0
const B41_ORDER_COOLDOWN: float = 10.0
const RESUPPLY_COOLDOWN: float = 18.0
const RESUPPLY_RANGE: float = 5.5
const RESCUE_REACH_DIST: float = 2.4

const SCAN_INTERVAL: float = 0.24
const STATUS_EMIT_INTERVAL: float = 0.35
const BLEED_EMIT_INTERVAL: float = 0.35
const SPOT_RADIO_COOLDOWN: float = 12.0
const KILL_RADIO_COOLDOWN: float = 9.0

const DEFAULT_SOLDIER_MODEL: String = "res://assets/models/characters/soldier_vn_body.glb"

# Required public identity & state contract
var member_id: String = "hung_30"
var callsign: String = "HUNG-30"
var full_name: String = "Trung sĩ Lê Văn Hùng"
var role: String = GameConstants.ROLE_LEADER
var weapon_id: String = GameConstants.WEAPON_AKM
var model_path: String = DEFAULT_SOLDIER_MODEL
var max_hp: float = 150.0
var formation_offset: Vector3 = Vector3(-2.6, 0.0, 2.2)

var is_downed: bool = false
var is_dead: bool = false
var is_being_dragged: bool = false
var bleedout_timer: float = MAX_BLEEDOUT_TIME
var current_order: int = GameConstants.SquadOrder.FOLLOW

# Components & Rig references
var collision_shape: CollisionShape3D = null
var capsule_shape: CapsuleShape3D = null
var damageable: DamageableComponent = null

var _model_pivot: Node3D = null
var _soldier_model: Node3D = null
var _loaded_model_path: String = ""
var _node_head: Node3D = null
var _node_torso: Node3D = null
var _node_arm_l: Node3D = null
var _node_arm_r: Node3D = null
var _node_leg_l: Node3D = null
var _node_leg_r: Node3D = null
var _weapon_mount: Node3D = null
var _weapon_model: Node3D = null
var _loaded_weapon_id: String = ""
var _muzzle_point: Node3D = null

var _base_head_pos: Vector3 = Vector3(0.0, 1.44, 0.0)
var _base_torso_pos: Vector3 = Vector3(0.0, 0.92, 0.0)
var _base_arm_l_pos: Vector3 = Vector3(-0.186, 1.32, 0.0)
var _base_arm_r_pos: Vector3 = Vector3(0.186, 1.32, 0.0)
var _base_leg_l_pos: Vector3 = Vector3(-0.105, 0.92, 0.0)
var _base_leg_r_pos: Vector3 = Vector3(0.105, 0.92, 0.0)
var _base_mount_pos: Vector3 = Vector3(0.12, 1.18, -0.30)

var _base_head_rot: Vector3 = Vector3.ZERO
var _base_torso_rot: Vector3 = Vector3.ZERO
var _base_arm_l_rot: Vector3 = Vector3.ZERO
var _base_arm_r_rot: Vector3 = Vector3.ZERO
var _base_leg_l_rot: Vector3 = Vector3.ZERO
var _base_leg_r_rot: Vector3 = Vector3.ZERO
var _base_mount_rot: Vector3 = Vector3.ZERO

# External references
var _player_ref: Node3D = null
var _ballistics_ref: ProjectileBallistics = null
var _configured: bool = false
var _rig_built: bool = false

# Tactical Order & Combat AI State
var _order_target_pos: Vector3 = Vector3.ZERO
var _order_target_node: Node = null
var _target_enemy: Node3D = null
var _target_enemy_visible: bool = false
var _scan_timer: float = 0.0

var _is_crouching: bool = false
var _is_sprinting: bool = false
var _burst_shots_left: int = 0
var _shot_timer: float = 0.0
var _burst_pause_timer: float = 0.0
var _suppress_timer: float = 0.0
var _suppress_pulse_timer: float = 0.0

var _smoke_cooldown: float = 0.0
var _b41_cooldown: float = 0.0
var _resupply_cooldown: float = 0.0
var _spot_radio_cooldown: float = 0.0
var _kill_radio_cooldown: float = 0.0
var _status_emit_timer: float = 0.0
var _bleed_emit_timer: float = 0.0

# Autonomous Player Revive state
var _is_reviving_player: bool = false
var _player_revive_timer: float = 0.0
var _rescue_smoke_thrown: bool = false

# Dragged position target (from explicit set_dragged calls)
var _manual_drag_active: bool = false
var _has_drag_target: bool = false
var _drag_target_pos: Vector3 = Vector3.ZERO

# Procedural 60 FPS limb animation state
var _anim_time: float = 0.0
var _stride_phase: float = 0.0
var _crouch_blend: float = 0.0
var _sprint_blend: float = 0.0
var _aim_blend: float = 0.0
var _downed_blend: float = 0.0
var _kia_blend: float = 0.0
var _drag_blend: float = 0.0
var _recoil_kick: float = 0.0

# Cached Autoload Lookups
var _cached_eb: Node = null
var _cached_catalog: Node = null
var _cached_audio: Node = null


func _eb() -> Node:
	if _cached_eb == null:
		if not is_inside_tree():
			return null
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_eb = tree.root.get_node_or_null("EventBus")
	return _cached_eb


func _catalog() -> Node:
	if _cached_catalog == null:
		if not is_inside_tree():
			return null
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_catalog = tree.root.get_node_or_null("DataCatalog")
	return _cached_catalog


func _audio() -> Node:
	if _cached_audio == null:
		if not is_inside_tree():
			return null
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_audio = tree.root.get_node_or_null("AudioManager")
	return _cached_audio


func _get_prop_bool(obj: Object, prop: String, fallback: bool = false) -> bool:
	if obj == null:
		return fallback
	var v: Variant = obj.get(prop)
	if v == null:
		return fallback
	return bool(v)


func _get_prop_str(obj: Object, prop: String, fallback: String = "") -> String:
	if obj == null:
		return fallback
	var v: Variant = obj.get(prop)
	if v == null:
		return fallback
	return str(v)


func _arr_to_vec3(raw: Variant, fallback: Vector3) -> Vector3:
	if raw is Vector3:
		return raw as Vector3
	if raw is Array:
		var a: Array = raw as Array
		if a.size() >= 3:
			return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return fallback


func configure_member(profile: Dictionary, player_ref: Node3D, ballistics_ref: ProjectileBallistics) -> void:
	_configured = true
	if is_instance_valid(player_ref):
		_player_ref = player_ref
	if is_instance_valid(ballistics_ref):
		_ballistics_ref = ballistics_ref

	if not profile.is_empty():
		member_id = str(profile.get("id", member_id))
		callsign = str(profile.get("callsign", callsign))
		full_name = str(profile.get("full_name", full_name))
		role = str(profile.get("role", role))
		weapon_id = str(profile.get("weapon_id", weapon_id))
		model_path = str(profile.get("model_path", model_path))
		max_hp = maxf(float(profile.get("max_hp", max_hp)), 25.0)
		formation_offset = _arr_to_vec3(profile.get("formation_offset", formation_offset), formation_offset)

	name = "Squad_" + callsign
	if _rig_built:
		_apply_profile_to_rig()
		_emit_status_now()


func _ready() -> void:
	collision_layer = GameConstants.LAYER_SQUAD_ALLY | GameConstants.LAYER_PROJECTILE_HITBOX
	collision_mask = GameConstants.LAYER_WORLD_STATIC | GameConstants.LAYER_DESTRUCTIBLE | GameConstants.LAYER_VEHICLE
	floor_stop_on_slope = true
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.32

	if not is_in_group("squad"):
		add_to_group("squad")
	if not is_in_group("damageable"):
		add_to_group("damageable")

	if not _configured and name == "SquadAIController":
		name = "Squad_" + callsign

	_scan_timer = randf_range(0.02, SCAN_INTERVAL)
	_ensure_rig()
	_apply_profile_to_rig()
	_connect_signals()
	_emit_status_now()


func _exit_tree() -> void:
	_disconnect_signals()


func _ensure_rig() -> void:
	if _rig_built:
		return
	_rig_built = true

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

	damageable = get_node_or_null("DamageableComponent") as DamageableComponent
	if damageable == null:
		damageable = DamageableComponent.new()
		damageable.name = "DamageableComponent"
		damageable.faction = GameConstants.FACTION_VN
		damageable.max_hp = max_hp
		damageable.current_hp = max_hp
		damageable.display_name = callsign
		add_child(damageable)

	if not damageable.damaged.is_connected(_on_damageable_damaged):
		damageable.damaged.connect(_on_damageable_damaged)
	if not damageable.died.is_connected(_on_damageable_died):
		damageable.died.connect(_on_damageable_died)

	_model_pivot = get_node_or_null("ModelPivot") as Node3D
	if _model_pivot == null:
		_model_pivot = Node3D.new()
		_model_pivot.name = "ModelPivot"
		add_child(_model_pivot)


func _apply_profile_to_rig() -> void:
	if is_instance_valid(damageable):
		damageable.faction = GameConstants.FACTION_VN
		damageable.display_name = callsign
		if not is_downed and not is_dead:
			damageable.reset_health(max_hp)
		else:
			damageable.max_hp = max_hp

	var desired_model: String = model_path if model_path != "" else DEFAULT_SOLDIER_MODEL
	if _loaded_model_path != desired_model or not is_instance_valid(_soldier_model):
		_rebuild_character_model(desired_model)

	if _loaded_weapon_id != weapon_id or not is_instance_valid(_weapon_model):
		_rebuild_weapon_model(weapon_id)


func _rebuild_character_model(res_path: String) -> void:
	if is_instance_valid(_soldier_model):
		_soldier_model.queue_free()
		_soldier_model = null
	_weapon_model = null
	_loaded_weapon_id = ""
	_loaded_model_path = res_path

	if res_path != "" and ResourceLoader.exists(res_path):
		var ps: PackedScene = load(res_path) as PackedScene
		if ps != null:
			_soldier_model = ps.instantiate() as Node3D

	if _soldier_model == null:
		_soldier_model = _build_fallback_soldier_mesh()

	_soldier_model.name = "SoldierBody"
	_model_pivot.add_child(_soldier_model)

	_node_head = _soldier_model.find_child("Head", true, false) as Node3D
	_node_torso = _soldier_model.find_child("Torso", true, false) as Node3D
	_node_arm_l = _soldier_model.find_child("ArmL", true, false) as Node3D
	_node_arm_r = _soldier_model.find_child("ArmR", true, false) as Node3D
	_node_leg_l = _soldier_model.find_child("LegL", true, false) as Node3D
	_node_leg_r = _soldier_model.find_child("LegR", true, false) as Node3D
	_weapon_mount = _soldier_model.find_child("WeaponMount", true, false) as Node3D

	if _weapon_mount == null:
		_weapon_mount = Node3D.new()
		_weapon_mount.name = "WeaponMount"
		_weapon_mount.position = Vector3(0.12, 1.18, -0.30)
		_soldier_model.add_child(_weapon_mount)

	if is_instance_valid(_node_head):
		_base_head_pos = _node_head.position
		_base_head_rot = _node_head.rotation
	if is_instance_valid(_node_torso):
		_base_torso_pos = _node_torso.position
		_base_torso_rot = _node_torso.rotation
	if is_instance_valid(_node_arm_l):
		_base_arm_l_pos = _node_arm_l.position
		_base_arm_l_rot = _node_arm_l.rotation
	if is_instance_valid(_node_arm_r):
		_base_arm_r_pos = _node_arm_r.position
		_base_arm_r_rot = _node_arm_r.rotation
	if is_instance_valid(_node_leg_l):
		_base_leg_l_pos = _node_leg_l.position
		_base_leg_l_rot = _node_leg_l.rotation
	if is_instance_valid(_node_leg_r):
		_base_leg_r_pos = _node_leg_r.position
		_base_leg_r_rot = _node_leg_r.rotation
	if is_instance_valid(_weapon_mount):
		_base_mount_pos = _weapon_mount.position
		_base_mount_rot = _weapon_mount.rotation

	# Mobile shadow budget: Torso + Legs cast full silhouette; Head + Arms skip shadow pass
	_apply_soldier_shadow_budget()

	_muzzle_point = Node3D.new()
	_muzzle_point.name = "MuzzlePoint"
	_weapon_mount.add_child(_muzzle_point)


func _apply_soldier_shadow_budget() -> void:
	if is_instance_valid(_node_torso):
		_set_shadow_casting_recursive(_node_torso, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	if is_instance_valid(_node_leg_l):
		_set_shadow_casting_recursive(_node_leg_l, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	if is_instance_valid(_node_leg_r):
		_set_shadow_casting_recursive(_node_leg_r, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	if is_instance_valid(_node_head):
		_set_shadow_casting_recursive(_node_head, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	if is_instance_valid(_node_arm_l):
		_set_shadow_casting_recursive(_node_arm_l, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	if is_instance_valid(_node_arm_r):
		_set_shadow_casting_recursive(_node_arm_r, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


func _set_shadow_casting_recursive(node: Node, mode: GeometryInstance3D.ShadowCastingSetting) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = mode
	for child in node.get_children():
		_set_shadow_casting_recursive(child, mode)


func _rebuild_weapon_model(w_id: String) -> void:
	if not is_instance_valid(_weapon_mount):
		return
	if is_instance_valid(_weapon_model):
		_weapon_model.queue_free()
		_weapon_model = null

	_loaded_weapon_id = w_id
	var w_path: String = _resolve_weapon_model_path(w_id)
	if w_path != "" and ResourceLoader.exists(w_path):
		var ps: PackedScene = load(w_path) as PackedScene
		if ps != null:
			_weapon_model = ps.instantiate() as Node3D

	if _weapon_model == null:
		_weapon_model = Node3D.new()
		var mi: MeshInstance3D = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(0.05, 0.08, 0.65)
		mi.mesh = bm
		_weapon_model.add_child(mi)

	_weapon_model.name = "SquadWeapon_" + w_id
	_weapon_model.rotation = Vector3.ZERO
	if w_id == GameConstants.WEAPON_B41:
		# Rest RPG-7 launcher cleanly above right shoulder pointing straight -Z
		_weapon_model.scale = Vector3(0.95, 0.95, 0.95)
		_weapon_model.position = Vector3(0.04, 0.14, 0.04)
	elif w_id == GameConstants.WEAPON_RPD:
		_weapon_model.scale = Vector3(0.90, 0.90, 0.90)
		_weapon_model.position = Vector3(-0.015, -0.016, 0.065)
	else:
		# Seat AKM / M79 / K54 snugly into right shoulder pocket with ArmR on grip & ArmL on handguard
		_weapon_model.scale = Vector3(0.90, 0.90, 0.90)
		_weapon_model.position = Vector3(-0.015, -0.014, 0.065)
	_weapon_mount.add_child(_weapon_model)
	_set_shadow_casting_recursive(_weapon_model, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	if is_instance_valid(_muzzle_point):
		match w_id:
			GameConstants.WEAPON_RPD:
				_muzzle_point.position = Vector3(-0.015, 0.010, -0.56)
			GameConstants.WEAPON_B41:
				_muzzle_point.position = Vector3(0.04, 0.16, -0.78)
			GameConstants.WEAPON_M79:
				_muzzle_point.position = Vector3(-0.015, 0.008, -0.33)
			GameConstants.WEAPON_K54:
				_muzzle_point.position = Vector3(-0.015, 0.013, -0.11)
			_:
				_muzzle_point.position = Vector3(-0.015, 0.008, -0.46)

	_apply_initial_ready_pose()


func _compute_mount_shoulder_arc(pitch_rad: float) -> Vector3:
	var dy0: float = _base_mount_pos.y - _base_arm_r_pos.y
	var dz0: float = _base_mount_pos.z - _base_arm_r_pos.z
	var c_p: float = cos(pitch_rad)
	var s_p: float = sin(pitch_rad)
	return Vector3(
		0.0,
		dy0 * (c_p - 1.0) - dz0 * s_p,
		dy0 * s_p + dz0 * (c_p - 1.0)
	)


func _apply_initial_ready_pose() -> void:
	# Clean tactical low-ready forward -Z stance even before first physics tick
	var ready_pitch: float = deg_to_rad(-11.0)
	var arc: Vector3 = _compute_mount_shoulder_arc(ready_pitch)
	if is_instance_valid(_node_arm_l):
		_node_arm_l.position = _base_arm_l_pos
		_node_arm_l.rotation = _base_arm_l_rot + Vector3(ready_pitch, 0.0, 0.0)
	if is_instance_valid(_node_arm_r):
		_node_arm_r.position = _base_arm_r_pos
		_node_arm_r.rotation = _base_arm_r_rot + Vector3(ready_pitch, 0.0, 0.0)
	if is_instance_valid(_weapon_mount):
		_weapon_mount.position = _base_mount_pos + arc
		_weapon_mount.rotation = _base_mount_rot + Vector3(ready_pitch, 0.0, 0.0)


func _resolve_weapon_model_path(w_id: String) -> String:
	var cat: Node = _catalog()
	if cat != null and cat.has_method("get_weapon"):
		var w_dict: Variant = cat.call("get_weapon", w_id)
		if w_dict is Dictionary:
			var p: String = str((w_dict as Dictionary).get("model_path", ""))
			if p != "":
				return p
	match w_id:
		GameConstants.WEAPON_RPD:
			return "res://assets/models/weapons/rpd_lmg.glb"
		GameConstants.WEAPON_B41:
			return "res://assets/models/weapons/b41_rpg7.glb"
		GameConstants.WEAPON_M79:
			return "res://assets/models/weapons/m79_launcher.glb"
		GameConstants.WEAPON_K54:
			return "res://assets/models/weapons/k54_pistol.glb"
		_:
			return "res://assets/models/weapons/akm_rifle.glb"


func _build_fallback_soldier_mesh() -> Node3D:
	var root_n: Node3D = Node3D.new()
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.28, 0.35, 0.20)
	var torso: MeshInstance3D = MeshInstance3D.new()
	torso.name = "Torso"
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.38, 0.55, 0.22)
	torso.mesh = bm
	torso.material_override = mat
	torso.position = Vector3(0.0, 1.15, 0.0)
	root_n.add_child(torso)
	return root_n


func _connect_signals() -> void:
	var eb: Node = _eb()
	if eb == null:
		return
	var pairs: Array = [
		["squad_order_issued", _on_squad_order_issued],
		["player_downed", _on_player_downed],
		["player_revived", _on_player_revived],
		["drag_revive_prompt_changed", _on_drag_revive_prompt_changed],
	]
	for pair_item in pairs:
		var pair: Array = pair_item as Array
		var sig_name: String = str(pair[0])
		var cb: Callable = pair[1] as Callable
		if eb.has_signal(sig_name) and not eb.is_connected(sig_name, cb):
			eb.connect(sig_name, cb)


func _disconnect_signals() -> void:
	var eb: Node = _eb()
	if eb == null or not is_instance_valid(eb):
		return
	var pairs: Array = [
		["squad_order_issued", _on_squad_order_issued],
		["player_downed", _on_player_downed],
		["player_revived", _on_player_revived],
		["drag_revive_prompt_changed", _on_drag_revive_prompt_changed],
	]
	for pair_item in pairs:
		var pair: Array = pair_item as Array
		var sig_name: String = str(pair[0])
		var cb: Callable = pair[1] as Callable
		if eb.has_signal(sig_name) and eb.is_connected(sig_name, cb):
			eb.disconnect(sig_name, cb)


# --- Public Drag-and-Revive & Telemetry API ---

func set_dragged(active: bool, target_world_pos: Vector3 = Vector3.ZERO) -> void:
	if not is_downed or is_dead:
		_manual_drag_active = false
		is_being_dragged = false
		_has_drag_target = false
		return

	_manual_drag_active = active
	is_being_dragged = active
	if active and target_world_pos != Vector3.ZERO:
		_has_drag_target = true
		_drag_target_pos = target_world_pos
		var immediate_target: Vector3 = Vector3(target_world_pos.x, global_position.y, target_world_pos.z)
		global_position = global_position.lerp(immediate_target, 0.18)
	elif not active:
		_has_drag_target = false


func complete_revive(_reviver_name: String = "QUAN-31") -> void:
	# Idempotent: safely ignore if already alive and healthy or permanently KIA
	if not is_downed:
		return

	is_downed = false
	is_dead = false
	_manual_drag_active = false
	is_being_dragged = false
	_has_drag_target = false
	bleedout_timer = MAX_BLEEDOUT_TIME
	_is_crouching = false
	_is_sprinting = false

	var restored_hp: float = maxf(max_hp * 0.80, 1.0)
	if is_instance_valid(damageable):
		damageable.is_dead = false
		damageable.max_hp = max_hp
		damageable.current_hp = restored_hp

	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("squad_member_revived", member_id, callsign)
	_emit_status_now()
	_send_radio_line("player_revived_me", "Cảm ơn QUAN-31! Tôi đứng dậy chiến đấu tiếp được rồi!", 4.2, 2)


func force_downed() -> void:
	if is_downed or is_dead:
		return

	var was_rescuing: bool = _is_reviving_player
	is_downed = true
	is_dead = false
	_manual_drag_active = false
	is_being_dragged = false
	_has_drag_target = false
	bleedout_timer = MAX_BLEEDOUT_TIME
	_is_reviving_player = false
	_player_revive_timer = 0.0
	_rescue_smoke_thrown = false
	_burst_shots_left = 0
	_suppress_timer = 0.0
	_target_enemy = null
	_target_enemy_visible = false
	_downed_blend = maxf(_downed_blend, 0.25)

	if is_instance_valid(damageable):
		damageable.current_hp = 0.0
		damageable.is_dead = true

	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("squad_member_downed", member_id, callsign, global_position, 1.0)
	_emit_status_now()
	_send_radio_line("squad_downed", "Trúng đạn rồi! QUAN-31 kéo tôi khỏi làn đạn với!", 4.8, 3)

	if was_rescuing:
		_handoff_player_rescue()


func is_alive() -> bool:
	return not is_downed and not is_dead


func get_damageable() -> DamageableComponent:
	return damageable


func get_hp() -> float:
	if is_instance_valid(damageable):
		return damageable.current_hp
	return 0.0 if (is_downed or is_dead) else max_hp


func get_state_name() -> String:
	if is_dead:
		return "KIA"
	if is_downed:
		return "DRAGGED" if is_being_dragged else "DOWNED"
	if _is_reviving_player:
		return "REVIVING"
	match current_order:
		GameConstants.SquadOrder.ADVANCE:
			return "ADVANCE"
		GameConstants.SquadOrder.SUPPRESS:
			return "SUPPRESS"
		GameConstants.SquadOrder.HOLD:
			return "HOLD"
		GameConstants.SquadOrder.SMOKE:
			return "SMOKE"
		GameConstants.SquadOrder.BREACH_B41:
			return "BREACH"
		_:
			return "COMBAT" if is_instance_valid(_target_enemy) and _target_enemy_visible else "FOLLOW"


func get_muzzle_world_pos() -> Vector3:
	if is_instance_valid(_muzzle_point):
		return _muzzle_point.global_position
	var fwd: Vector3 = -global_transform.basis.z.normalized()
	return global_position + Vector3(0.0, 1.32, 0.0) + fwd * 0.65


# --- Main Physics & Animation Loop ---

func _physics_process(delta: float) -> void:
	_tick_cooldowns(delta)

	if is_dead:
		_process_dead_state(delta)
		_update_procedural_animation(delta)
		return

	if is_downed:
		_process_downed_state(delta)
		_update_procedural_animation(delta)
		return

	if _is_reviving_player:
		_process_player_rescue(delta)
	else:
		_update_enemy_scan(delta)
		_process_tactical_movement(delta)
		_process_autonomous_combat(delta)
		_process_support_resupply()

	_update_capsule_height(delta, STAND_HEIGHT)
	_update_procedural_animation(delta)

	_status_emit_timer -= delta
	if _status_emit_timer <= 0.0:
		_status_emit_timer = STATUS_EMIT_INTERVAL
		_emit_status_now()


func _tick_cooldowns(delta: float) -> void:
	if _smoke_cooldown > 0.0:
		_smoke_cooldown = maxf(_smoke_cooldown - delta, 0.0)
	if _b41_cooldown > 0.0:
		_b41_cooldown = maxf(_b41_cooldown - delta, 0.0)
	if _resupply_cooldown > 0.0:
		_resupply_cooldown = maxf(_resupply_cooldown - delta, 0.0)
	if _spot_radio_cooldown > 0.0:
		_spot_radio_cooldown = maxf(_spot_radio_cooldown - delta, 0.0)
	if _kill_radio_cooldown > 0.0:
		_kill_radio_cooldown = maxf(_kill_radio_cooldown - delta, 0.0)
	if _suppress_timer > 0.0:
		_suppress_timer = maxf(_suppress_timer - delta, 0.0)


func _process_dead_state(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	velocity.x = lerpf(velocity.x, 0.0, minf(delta * 8.0, 1.0))
	velocity.z = lerpf(velocity.z, 0.0, minf(delta * 8.0, 1.0))
	move_and_slide()
	_update_capsule_height(delta, DOWNED_HEIGHT)


func _process_downed_state(delta: float) -> void:
	_is_sprinting = false
	_is_crouching = false
	if is_being_dragged and _has_drag_target:
		var target_xz: Vector3 = Vector3(_drag_target_pos.x, global_position.y, _drag_target_pos.z)
		global_position = global_position.lerp(target_xz, minf(delta * 8.5, 1.0))
		var drag_dir: Vector3 = target_xz - global_position
		drag_dir.y = 0.0
		if drag_dir.length_squared() > 0.005:
			_rotate_toward_dir(drag_dir.normalized(), delta * 0.6)
		velocity.x = 0.0
		velocity.z = 0.0
	else:
		velocity.x = lerpf(velocity.x, 0.0, minf(delta * 10.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, minf(delta * 10.0, 1.0))

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif velocity.y < 0.0:
		velocity.y = -0.1
	move_and_slide()
	_update_capsule_height(delta, DOWNED_HEIGHT)

	# Slow bleedout while actively dragged into cover so BF6 rescue feels generous
	var bleed_rate: float = 0.25 if is_being_dragged else 1.0
	bleedout_timer = maxf(bleedout_timer - delta * bleed_rate, 0.0)

	_bleed_emit_timer -= delta
	if _bleed_emit_timer <= 0.0:
		_bleed_emit_timer = BLEED_EMIT_INTERVAL
		var ratio: float = clampf(bleedout_timer / MAX_BLEEDOUT_TIME, 0.0, 1.0)
		var eb: Node = _eb()
		if eb != null:
			eb.emit_signal("squad_member_downed", member_id, callsign, global_position, ratio)
		_emit_status_now()

	if bleedout_timer <= 0.0:
		is_downed = false
		is_dead = true
		_manual_drag_active = false
		is_being_dragged = false
		_has_drag_target = false
		_emit_status_now()


func _process_player_rescue(delta: float) -> void:
	var player: Node3D = _resolve_player()
	if not is_instance_valid(player) or not _get_prop_bool(player, "is_downed", false):
		_is_reviving_player = false
		_player_revive_timer = 0.0
		_rescue_smoke_thrown = false
		return

	if not _rescue_smoke_thrown:
		_rescue_smoke_thrown = true
		_launch_smoke_at(player.global_position)

	var to_player: Vector3 = player.global_position - global_position
	var flat_dist: float = Vector2(to_player.x, to_player.z).length()

	if flat_dist > RESCUE_REACH_DIST:
		_is_crouching = false
		_is_sprinting = true
		_move_toward_point(player.global_position, SPRINT_SPEED, delta, false)
	else:
		_is_crouching = true
		_is_sprinting = false
		_brake_horizontal(delta)
		if to_player.length_squared() > 0.01:
			var face_dir: Vector3 = Vector3(to_player.x, 0.0, to_player.z).normalized()
			_rotate_toward_dir(face_dir, delta)
		_player_revive_timer += delta
		if _player_revive_timer >= GameConstants.DRAG_REVIVE_DURATION:
			if player.has_method("revive_player"):
				player.call("revive_player", callsign)
			_is_reviving_player = false
			_player_revive_timer = 0.0
			_rescue_smoke_thrown = false
			_is_crouching = false
			_emit_status_now()


func _process_tactical_movement(delta: float) -> void:
	var player: Node3D = _resolve_player()
	var desired_pos: Vector3 = global_position
	var desired_speed: float = WALK_SPEED
	var stop_radius: float = 1.1
	_is_crouching = false
	_is_sprinting = false

	match current_order:
		GameConstants.SquadOrder.ADVANCE:
			var spread: Vector3 = _member_spread_offset(2.0)
			desired_pos = _order_target_pos + spread
			var dist_adv: float = _flat_distance(global_position, desired_pos)
			if dist_adv > 6.0:
				desired_speed = SPRINT_SPEED
				_is_sprinting = true
			else:
				desired_speed = WALK_SPEED
			stop_radius = 1.6
		GameConstants.SquadOrder.HOLD:
			var hold_spread: Vector3 = _member_spread_offset(1.8)
			desired_pos = _order_target_pos + hold_spread
			var dist_hold: float = _flat_distance(global_position, desired_pos)
			if dist_hold <= 2.2:
				_is_crouching = true
				desired_speed = 0.0
			else:
				desired_speed = WALK_SPEED if dist_hold < 8.0 else SPRINT_SPEED
				_is_sprinting = dist_hold >= 8.0
			stop_radius = 1.4
		GameConstants.SquadOrder.SUPPRESS:
			var dist_sup: float = _flat_distance(global_position, _order_target_pos)
			if dist_sup > 26.0:
				var toward: Vector3 = (_order_target_pos - global_position)
				toward.y = 0.0
				var dir_s: Vector3 = toward.normalized() if toward.length_squared() > 0.01 else Vector3.FORWARD
				desired_pos = _order_target_pos - dir_s * 20.0 + _member_spread_offset(2.2)
				desired_speed = WALK_SPEED
			else:
				desired_pos = global_position
				desired_speed = 0.0
				_is_crouching = true
			stop_radius = 1.8
		_:
			# FOLLOW (and default post-action posture for SMOKE / BREACH_B41)
			if is_instance_valid(player):
				desired_pos = _compute_formation_world_pos(player)
				var dist_f: float = _flat_distance(global_position, desired_pos)
				if dist_f > 7.5:
					desired_speed = SPRINT_SPEED
					_is_sprinting = true
				elif dist_f > 2.2:
					desired_speed = WALK_SPEED
				else:
					desired_speed = 0.0
					if is_instance_valid(_target_enemy) and _target_enemy_visible:
						_is_crouching = true
			else:
				desired_speed = 0.0
			stop_radius = 1.2

	var dist_to_dest: float = _flat_distance(global_position, desired_pos)
	if desired_speed > 0.05 and dist_to_dest > stop_radius:
		_move_toward_point(desired_pos, desired_speed, delta, true)
	else:
		_brake_horizontal(delta)

	# Face active combat target, suppress target, or movement direction
	var face_target: Vector3 = Vector3.ZERO
	var has_face_target: bool = false
	if current_order == GameConstants.SquadOrder.SUPPRESS and _suppress_timer > 0.0:
		face_target = _order_target_pos
		has_face_target = true
	elif is_instance_valid(_target_enemy) and _target_enemy_visible:
		face_target = _target_enemy.global_position
		has_face_target = true
	elif Vector2(velocity.x, velocity.z).length() > 0.45:
		var move_dir: Vector3 = Vector3(velocity.x, 0.0, velocity.z).normalized()
		_rotate_toward_dir(move_dir, delta)
	elif is_instance_valid(player):
		var p_fwd: Vector3 = -player.global_transform.basis.z
		p_fwd.y = 0.0
		if p_fwd.length_squared() > 0.01:
			_rotate_toward_dir(p_fwd.normalized(), delta * 0.5)

	if has_face_target:
		var to_aim: Vector3 = face_target - global_position
		to_aim.y = 0.0
		if to_aim.length_squared() > 0.01:
			_rotate_toward_dir(to_aim.normalized(), delta)


func _move_toward_point(dest: Vector3, speed: float, delta: float, apply_separation: bool) -> void:
	var to_dest: Vector3 = dest - global_position
	to_dest.y = 0.0
	var dir: Vector3 = to_dest.normalized() if to_dest.length_squared() > 0.001 else Vector3.ZERO

	if apply_separation:
		dir = (dir + _compute_separation_vector()).normalized()

	# Simple obstacle avoidance tangent steer so squadmates slide cleanly around cover
	if dir.length_squared() > 0.01:
		var world: World3D = get_world_3d()
		if world != null and world.direct_space_state != null:
			var probe_from: Vector3 = global_position + Vector3(0.0, 0.75, 0.0)
			var probe_q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				probe_from,
				probe_from + dir * 1.15,
				GameConstants.MASK_PLAYER_MOVE
			)
			probe_q.exclude = [get_rid()]
			var hit: Dictionary = world.direct_space_state.intersect_ray(probe_q)
			if not hit.is_empty():
				var hn: Vector3 = hit.get("normal", Vector3.ZERO) as Vector3
				hn.y = 0.0
				var tangent: Vector3 = Vector3(-hn.z, 0.0, hn.x)
				if tangent.dot(dir) < 0.0:
					tangent = -tangent
				if tangent.length_squared() > 0.01:
					dir = (dir * 0.35 + tangent.normalized() * 0.85).normalized()

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif velocity.y < 0.0:
		velocity.y = -0.1

	velocity.x = lerpf(velocity.x, dir.x * speed, minf(delta * ACCEL_RATE, 1.0))
	velocity.z = lerpf(velocity.z, dir.z * speed, minf(delta * ACCEL_RATE, 1.0))
	move_and_slide()


func _brake_horizontal(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif velocity.y < 0.0:
		velocity.y = -0.1
	velocity.x = lerpf(velocity.x, 0.0, minf(delta * 10.0, 1.0))
	velocity.z = lerpf(velocity.z, 0.0, minf(delta * 10.0, 1.0))
	move_and_slide()


func _compute_formation_world_pos(player: Node3D) -> Vector3:
	var p_fwd: Vector3 = -player.global_transform.basis.z
	p_fwd.y = 0.0
	if p_fwd.length_squared() < 0.001:
		p_fwd = Vector3.FORWARD
	else:
		p_fwd = p_fwd.normalized()
	var p_right: Vector3 = Vector3(-p_fwd.z, 0.0, p_fwd.x).normalized()
	# formation_offset.z positive means trailing behind player (+Z in Godot space)
	return player.global_position + p_right * formation_offset.x - p_fwd * formation_offset.z


func _member_spread_offset(radius: float) -> Vector3:
	match role:
		GameConstants.ROLE_SUPPORT:
			return Vector3(radius, 0.0, 0.6)
		GameConstants.ROLE_ENGINEER_MEDIC:
			return Vector3(0.0, 0.0, radius)
		_:
			return Vector3(-radius, 0.0, 0.5)


func _compute_separation_vector() -> Vector3:
	var push: Vector3 = Vector3.ZERO
	var player: Node3D = _resolve_player()
	if is_instance_valid(player):
		var away_p: Vector3 = global_position - player.global_position
		away_p.y = 0.0
		var dp: float = away_p.length()
		if dp > 0.001 and dp < 1.65:
			push += (away_p / dp) * ((1.65 - dp) * 1.4)

	var tree: SceneTree = get_tree()
	if tree != null:
		for sn in tree.get_nodes_in_group("squad"):
			if sn == self or not (sn is Node3D) or not is_instance_valid(sn):
				continue
			var s3d: Node3D = sn as Node3D
			var away_s: Vector3 = global_position - s3d.global_position
			away_s.y = 0.0
			var ds: float = away_s.length()
			if ds > 0.001 and ds < 1.45:
				push += (away_s / ds) * ((1.45 - ds) * 1.2)
	return push


# --- Autonomous Combat & Suppression ---

func _update_enemy_scan(delta: float) -> void:
	_scan_timer -= delta
	if _scan_timer > 0.0:
		if is_instance_valid(_target_enemy) and not _is_hostile_alive(_target_enemy):
			_target_enemy = null
			_target_enemy_visible = false
		return
	_scan_timer = SCAN_INTERVAL

	var tree: SceneTree = get_tree()
	if tree == null:
		return

	var prev_target: Node3D = _target_enemy
	var max_range: float = ENGAGE_RANGE_RPD if weapon_id == GameConstants.WEAPON_RPD else ENGAGE_RANGE_DEFAULT
	var best_enemy: Node3D = null
	var best_score: float = 999999.0

	var candidates: Array[Node] = []
	for en in tree.get_nodes_in_group("enemy"):
		candidates.append(en)
	for veh in tree.get_nodes_in_group("vehicle"):
		candidates.append(veh)

	for cand in candidates:
		if not (cand is Node3D) or not is_instance_valid(cand):
			continue
		var c3d: Node3D = cand as Node3D
		if not _is_hostile_alive(c3d):
			continue
		var dist: float = global_position.distance_to(c3d.global_position)
		if dist > max_range:
			continue
		if not _has_los_to_target(c3d):
			continue

		var score: float = dist
		# Prioritize enemies near current order target or enemy vehicles for B41 engineer
		if current_order == GameConstants.SquadOrder.SUPPRESS or current_order == GameConstants.SquadOrder.ADVANCE:
			score += c3d.global_position.distance_to(_order_target_pos) * 0.35
		if role == GameConstants.ROLE_ENGINEER_MEDIC and c3d.is_in_group("vehicle"):
			score *= 0.55
		if score < best_score:
			best_score = score
			best_enemy = c3d

	_target_enemy = best_enemy
	_target_enemy_visible = is_instance_valid(best_enemy)

	if _target_enemy_visible and prev_target == null and _spot_radio_cooldown <= 0.0:
		_spot_radio_cooldown = SPOT_RADIO_COOLDOWN
		_send_radio_line("enemy_spotted", "Phát hiện địch phía trước! Chuẩn bị nổ súng!", 3.6, 1)


func _process_autonomous_combat(delta: float) -> void:
	# Sustained suppression order (especially NAM-32 RPD) fires even at cover coordinates
	var doing_suppress_fire: bool = (
		current_order == GameConstants.SquadOrder.SUPPRESS
		and _suppress_timer > 0.0
		and (role == GameConstants.ROLE_SUPPORT or weapon_id == GameConstants.WEAPON_RPD or _target_enemy_visible)
	)

	if doing_suppress_fire:
		_suppress_pulse_timer -= delta
		if _suppress_pulse_timer <= 0.0:
			_suppress_pulse_timer = 0.65
			var sup_amt: float = 0.45 if (role == GameConstants.ROLE_SUPPORT or weapon_id == GameConstants.WEAPON_RPD) else 0.25
			_apply_area_suppression(_order_target_pos, 11.0, sup_amt)

	var has_combat_target: bool = is_instance_valid(_target_enemy) and _target_enemy_visible and _is_hostile_alive(_target_enemy)
	if not has_combat_target and not doing_suppress_fire:
		_burst_shots_left = 0
		return

	# Engineer DUNG-33 launches autonomous B41 rocket against hostile armored vehicles
	if has_combat_target and role == GameConstants.ROLE_ENGINEER_MEDIC and _target_enemy.is_in_group("vehicle") and _b41_cooldown <= 0.0:
		var dist_v: float = global_position.distance_to(_target_enemy.global_position)
		if dist_v >= 8.0 and dist_v <= 78.0:
			_launch_b41_at(_target_enemy.global_position + Vector3(0.0, 1.1, 0.0), _target_enemy)
			_b41_cooldown = B41_ORDER_COOLDOWN
			return

	if _burst_pause_timer > 0.0:
		_burst_pause_timer -= delta
		return

	if _burst_shots_left <= 0:
		if weapon_id == GameConstants.WEAPON_RPD:
			_burst_shots_left = randi_range(9, 14) if doing_suppress_fire else randi_range(6, 9)
		elif weapon_id == GameConstants.WEAPON_B41:
			_burst_shots_left = randi_range(2, 4)
		else:
			_burst_shots_left = randi_range(4, 6) if doing_suppress_fire else randi_range(3, 5)
		_shot_timer = 0.0

	_shot_timer -= delta
	if _shot_timer <= 0.0:
		var aim_pos: Vector3 = _order_target_pos + Vector3(0.0, 1.0, 0.0)
		var target_ref: Node3D = null
		if has_combat_target:
			target_ref = _target_enemy
			aim_pos = _target_enemy.global_position + Vector3(0.0, 1.15, 0.0)

		_fire_support_round(aim_pos, target_ref, doing_suppress_fire)
		_burst_shots_left -= 1

		if weapon_id == GameConstants.WEAPON_RPD:
			_shot_timer = 0.095
		elif weapon_id == GameConstants.WEAPON_B41:
			_shot_timer = 0.22
		else:
			_shot_timer = 0.125

		if _burst_shots_left <= 0:
			if weapon_id == GameConstants.WEAPON_RPD:
				_burst_pause_timer = 0.32 if doing_suppress_fire else 0.55
			else:
				_burst_pause_timer = 0.45 if doing_suppress_fire else 0.72


func _fire_support_round(aim_pos: Vector3, target_node: Node3D, is_suppressing: bool) -> void:
	var muzzle: Vector3 = get_muzzle_world_pos()
	var to_target: Vector3 = aim_pos - muzzle
	if to_target.length_squared() < 0.01:
		return
	var base_dir: Vector3 = to_target.normalized()

	var spread_deg: float = 1.9 if _is_crouching else 3.1
	if is_suppressing:
		spread_deg += 1.5
	var spread_rad: float = deg_to_rad(spread_deg)
	var shot_dir: Vector3 = (
		base_dir
		+ Vector3(
			randf_range(-spread_rad, spread_rad),
			randf_range(-spread_rad * 0.6, spread_rad * 0.6),
			randf_range(-spread_rad, spread_rad)
		)
	).normalized()

	var fire_wid: String = GameConstants.WEAPON_AKM if weapon_id == GameConstants.WEAPON_B41 else weapon_id
	var weapon_disp: String = "RPD 7.62mm" if fire_wid == GameConstants.WEAPON_RPD else "AKM 7.62mm"

	_recoil_kick = minf(_recoil_kick + 0.65, 1.0)
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("weapon_fired", fire_wid, muzzle, shot_dir, false)
	var au: Node = _audio()
	if au != null:
		au.call("play_weapon_shot", fire_wid, muzzle, false)

	# Determine fair support hit & damage
	var dmg: float = 13.5
	var hit_chance: float = 0.64 if _is_crouching else 0.50
	if fire_wid == GameConstants.WEAPON_RPD:
		dmg = 12.0
		hit_chance = 0.58 if _is_crouching else 0.46
	if is_suppressing:
		hit_chance *= 0.85

	if is_instance_valid(target_node) and _is_hostile_alive(target_node):
		if target_node.has_method("add_suppression"):
			var sup_hit: float = 0.45 if (is_suppressing and (role == GameConstants.ROLE_SUPPORT or weapon_id == GameConstants.WEAPON_RPD)) else 0.22
			target_node.call("add_suppression", sup_hit)

		if randf() <= hit_chance:
			var comp: DamageableComponent = _find_damageable(target_node)
			if comp != null and not comp.is_dead and comp.faction != GameConstants.FACTION_VN:
				var hit_pos: Vector3 = target_node.global_position + Vector3(0.0, 1.1, 0.0)
				var res: Dictionary = comp.apply_damage(
					dmg,
					GameConstants.DamageType.BALLISTIC,
					GameConstants.HitZone.TORSO,
					hit_pos,
					muzzle,
					callsign,
					weapon_disp
				)
				if eb != null:
					eb.emit_signal("bullet_impact", hit_pos, -shot_dir, GameConstants.SurfaceMaterial.FLESH, false)
				if bool(res.get("killed", false)):
					if eb != null:
						eb.emit_signal("kill_feed_entry", callsign, comp.display_name, weapon_disp, false)
					if _kill_radio_cooldown <= 0.0:
						_kill_radio_cooldown = KILL_RADIO_COOLDOWN
						_send_radio_line("enemy_killed", "Hạ gọn một mục tiêu! Tiếp tục tiến công!", 3.2, 1)


func _apply_area_suppression(center: Vector3, radius: float, amount: float) -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	for en in tree.get_nodes_in_group("enemy"):
		if not (en is Node3D) or not is_instance_valid(en):
			continue
		if not _is_hostile_alive(en as Node3D):
			continue
		var dist: float = (en as Node3D).global_position.distance_to(center)
		if dist <= radius and en.has_method("add_suppression"):
			en.call("add_suppression", amount)


func _process_support_resupply() -> void:
	if role != GameConstants.ROLE_SUPPORT or _resupply_cooldown > 0.0:
		return
	var player: Node3D = _resolve_player()
	if not is_instance_valid(player) or _get_prop_bool(player, "is_downed", false):
		return
	if global_position.distance_to(player.global_position) > RESUPPLY_RANGE:
		return
	if not player.has_method("get_weapon_system"):
		return
	var ws_var: Variant = player.call("get_weapon_system")
	if ws_var == null or not (ws_var is Object):
		return
	var ws: Object = ws_var as Object
	if not ws.has_method("get_ammo_state") or not ws.has_method("resupply_ammo"):
		return

	var ammo_var: Variant = ws.call("get_ammo_state")
	if not (ammo_var is Dictionary):
		return
	var ammo: Dictionary = ammo_var as Dictionary
	var w_id: String = str(ammo.get("weapon_id", GameConstants.WEAPON_AKM))
	var reserve: int = int(ammo.get("reserve", 0))
	var reserve_max: int = _get_weapon_reserve_max(w_id)
	if reserve_max > 0 and float(reserve) < float(reserve_max) * 0.40:
		ws.call("resupply_ammo", 0.6)
		_resupply_cooldown = RESUPPLY_COOLDOWN
		_send_radio_line("resupply_ammo", "Bắt lấy băng đạn này QUAN-31! NAM-32 tiếp đạn đây!", 4.0, 2)
		var au: Node = _audio()
		if au != null:
			au.call("play_radio_beep")


func _get_weapon_reserve_max(w_id: String) -> int:
	var cat: Node = _catalog()
	if cat != null and cat.has_method("get_weapon"):
		var w_var: Variant = cat.call("get_weapon", w_id)
		if w_var is Dictionary:
			var rmax: int = int((w_var as Dictionary).get("reserve_max", 0))
			if rmax > 0:
				return rmax
	match w_id:
		GameConstants.WEAPON_RPD:
			return 300
		GameConstants.WEAPON_B41:
			return 5
		GameConstants.WEAPON_M79:
			return 12
		GameConstants.WEAPON_K54:
			return 48
		_:
			return 180


# --- Specialist Orders: Smoke & B41 Breach ---

func _launch_smoke_at(target_pos: Vector3) -> void:
	var ballistics: ProjectileBallistics = _resolve_ballistics()
	if ballistics == null:
		return

	var origin: Vector3 = global_position + Vector3(0.0, 1.45, 0.0)
	var delta_vec: Vector3 = target_pos - origin
	var horiz: Vector3 = Vector3(delta_vec.x, 0.0, delta_vec.z)
	var horiz_dist: float = horiz.length()
	if horiz_dist > 34.0:
		horiz = horiz.normalized() * 34.0
		horiz_dist = 34.0
	if horiz_dist > 0.1:
		_rotate_toward_dir(horiz.normalized(), 1.0)

	var t_flight: float = clampf(horiz_dist / 16.0, 0.45, 1.75)
	var vy: float = (delta_vec.y + 0.5 * ProjectileBallistics.GRAVITY_THROWN * t_flight * t_flight) / t_flight
	vy = clampf(vy, 2.2, 16.0)
	var throw_vel: Vector3 = Vector3(horiz.x / t_flight, vy, horiz.z / t_flight)
	var fuse: float = clampf(t_flight + 0.2, 0.55, 2.0)

	ballistics.spawn_smoke_grenade(origin, throw_vel, fuse, 6.8, 16.0)
	_recoil_kick = 0.55


func _launch_b41_at(aim_pos: Vector3, _target_node: Node) -> void:
	var ballistics: ProjectileBallistics = _resolve_ballistics()
	if ballistics == null:
		return

	var shoulder_origin: Vector3 = global_position + Vector3(0.0, 1.38, 0.0)
	var to_target: Vector3 = aim_pos - shoulder_origin
	if to_target.length_squared() < 0.01:
		to_target = -global_transform.basis.z
	var aim_dir: Vector3 = to_target.normalized()

	var flat_aim: Vector3 = Vector3(aim_dir.x, 0.0, aim_dir.z)
	if flat_aim.length_squared() > 0.001:
		var yaw: float = atan2(-flat_aim.x, -flat_aim.z)
		rotation.y = yaw

	var launch_origin: Vector3 = shoulder_origin + aim_dir * 0.85
	ballistics.spawn_rocket(
		launch_origin,
		aim_dir,
		64.0,
		380.0,
		7.5,
		GameConstants.FACTION_VN,
		callsign,
		"B41 (RPG-7)"
	)
	_recoil_kick = 1.0
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("weapon_fired", GameConstants.WEAPON_B41, launch_origin, aim_dir, false)
	var au: Node = _audio()
	if au != null:
		au.call("play_weapon_shot", GameConstants.WEAPON_B41, launch_origin, false)


# --- Line of Sight & Helper Queries ---

func _has_los_to_target(target: Node3D) -> bool:
	var world: World3D = get_world_3d()
	if world == null or world.direct_space_state == null:
		return true

	var from_pos: Vector3 = global_position + Vector3(0.0, 1.48, 0.0)
	var to_pos: Vector3 = target.global_position + Vector3(0.0, 1.15, 0.0)
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from_pos,
		to_pos,
		GameConstants.MASK_AI_LOS
	)
	q.hit_from_inside = true
	q.collide_with_bodies = true
	q.collide_with_areas = true
	q.exclude = [get_rid()]

	var hit: Dictionary = world.direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return true

	var col_obj: Object = hit.get("collider", null)
	if col_obj is Node and _is_same_or_descendant(col_obj as Node, target):
		return true
	return false


func _is_same_or_descendant(node: Node, potential_ancestor: Node) -> bool:
	var cur: Node = node
	var depth: int = 0
	while cur != null and depth < 6:
		if cur == potential_ancestor:
			return true
		cur = cur.get_parent()
		depth += 1
	return false


func _is_hostile_alive(target: Node3D) -> bool:
	if not is_instance_valid(target):
		return false
	if _get_prop_bool(target, "is_dead", false) or _get_prop_bool(target, "is_downed", false):
		return false
	var comp: DamageableComponent = _find_damageable(target)
	if comp != null:
		if comp.is_dead:
			return false
		if comp.faction == GameConstants.FACTION_VN:
			return false
	if target.is_in_group("vehicle"):
		var fac: String = _get_prop_str(target, "faction", "")
		if fac == GameConstants.FACTION_VN:
			return false
		if comp == null and fac != GameConstants.FACTION_KR:
			return false
	return true


func _find_damageable(node: Node) -> DamageableComponent:
	if node is DamageableComponent:
		return node as DamageableComponent
	for c in node.get_children():
		if c is DamageableComponent:
			return c as DamageableComponent
	return null


func _should_handle_specialist_order(preferred_id: String, ref_pos: Vector3) -> bool:
	if not is_alive():
		return false
	if member_id == preferred_id:
		return true

	var tree: SceneTree = get_tree()
	if tree == null:
		return true

	var my_dist: float = global_position.distance_to(ref_pos)
	var my_iid: int = get_instance_id()
	for sn in tree.get_nodes_in_group("squad"):
		if sn == self or not (sn is Node3D) or not is_instance_valid(sn):
			continue
		if _get_prop_bool(sn, "is_downed", false) or _get_prop_bool(sn, "is_dead", false):
			continue
		if _get_prop_str(sn, "member_id", "") == preferred_id:
			return false
		var other_dist: float = (sn as Node3D).global_position.distance_to(ref_pos)
		if other_dist < my_dist - 0.05:
			return false
		if absf(other_dist - my_dist) <= 0.05 and sn.get_instance_id() < my_iid:
			return false
	return true


func _is_highest_priority_rescuer(player_pos: Vector3) -> bool:
	if not is_alive():
		return false
	var my_score: float = _rescue_priority_score(self, player_pos)
	var my_iid: int = get_instance_id()
	var tree: SceneTree = get_tree()
	if tree == null:
		return true
	for sn in tree.get_nodes_in_group("squad"):
		if sn == self or not (sn is Node3D) or not is_instance_valid(sn):
			continue
		if _get_prop_bool(sn, "is_downed", false) or _get_prop_bool(sn, "is_dead", false):
			continue
		var other_score: float = _rescue_priority_score(sn as Node3D, player_pos)
		if other_score > my_score + 0.01:
			return false
		if absf(other_score - my_score) <= 0.01 and sn.get_instance_id() < my_iid:
			return false
	return true


func _rescue_priority_score(node: Node3D, player_pos: Vector3) -> float:
	var mid: String = _get_prop_str(node, "member_id", "")
	var r: String = _get_prop_str(node, "role", "")
	var base: float = 100.0
	if mid == "dung_33" or r == GameConstants.ROLE_ENGINEER_MEDIC:
		base = 300.0
	elif mid == "hung_30" or r == GameConstants.ROLE_LEADER:
		base = 200.0
	elif mid == "nam_32" or r == GameConstants.ROLE_SUPPORT:
		base = 100.0
	return base - node.global_position.distance_to(player_pos) * 0.05


func _handoff_player_rescue() -> void:
	var player: Node3D = _resolve_player()
	if not is_instance_valid(player) or not _get_prop_bool(player, "is_downed", false):
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	for sn in tree.get_nodes_in_group("squad"):
		if sn != self and is_instance_valid(sn) and sn.has_method("_on_player_downed"):
			sn.call("_on_player_downed", true)


func _resolve_player() -> Node3D:
	if is_instance_valid(_player_ref):
		return _player_ref
	if not is_inside_tree():
		return null
	var tree: SceneTree = get_tree()
	if tree != null:
		var players: Array[Node] = tree.get_nodes_in_group("player")
		for p in players:
			if p is Node3D and is_instance_valid(p):
				_player_ref = p as Node3D
				return _player_ref
	return null


func _resolve_ballistics() -> ProjectileBallistics:
	if is_instance_valid(_ballistics_ref):
		return _ballistics_ref
	if not is_inside_tree():
		return null
	var tree: SceneTree = get_tree()
	if tree != null:
		var nodes: Array[Node] = tree.get_nodes_in_group("projectile_ballistics")
		for n in nodes:
			if n is ProjectileBallistics and is_instance_valid(n):
				_ballistics_ref = n as ProjectileBallistics
				return _ballistics_ref
	return null


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _rotate_toward_dir(dir: Vector3, delta: float) -> void:
	if dir.length_squared() < 0.0001:
		return
	var target_yaw: float = atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, minf(delta * TURN_SPEED, 1.0))


func _update_capsule_height(delta: float, target_h: float) -> void:
	if capsule_shape != null and is_instance_valid(collision_shape):
		capsule_shape.height = lerpf(capsule_shape.height, target_h, minf(delta * 12.0, 1.0))
		collision_shape.position.y = capsule_shape.height * 0.5


# --- 60 FPS Procedural Limb Animation ---

func _update_procedural_animation(delta: float) -> void:
	if not is_instance_valid(_model_pivot):
		return

	_anim_time += delta
	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	var speed_ratio: float = clampf(horiz_speed / SPRINT_SPEED, 0.0, 1.0)
	if horiz_speed > 0.25 and is_alive():
		var stride_rate: float = 11.0 if _is_sprinting else 7.8
		_stride_phase += delta * stride_rate * clampf(speed_ratio, 0.4, 1.15)
	else:
		_stride_phase = lerpf(_stride_phase, 0.0, minf(delta * 6.0, 1.0))

	_crouch_blend = lerpf(_crouch_blend, 1.0 if (_is_crouching and is_alive()) else 0.0, minf(delta * 10.0, 1.0))
	var want_sprint: bool = (_is_sprinting and is_alive() and horiz_speed > 1.8)
	_sprint_blend = lerpf(_sprint_blend, 1.0 if want_sprint else 0.0, minf(delta * 8.0, 1.0))
	var want_aim: bool = is_alive() and ((is_instance_valid(_target_enemy) and _target_enemy_visible) or (current_order == GameConstants.SquadOrder.SUPPRESS and _suppress_timer > 0.0))
	_aim_blend = lerpf(_aim_blend, 1.0 if want_aim else 0.0, minf(delta * 8.5, 1.0))
	var target_down: float = 1.0 if (is_downed or is_dead) else 0.0
	_downed_blend = lerpf(_downed_blend, target_down, minf(delta * 10.0, 1.0))
	_kia_blend = lerpf(_kia_blend, 1.0 if is_dead else 0.0, minf(delta * 8.0, 1.0))
	_drag_blend = lerpf(_drag_blend, 1.0 if (is_downed and is_being_dragged) else 0.0, minf(delta * 10.0, 1.0))
	_recoil_kick = lerpf(_recoil_kick, 0.0, minf(delta * 15.0, 1.0))

	# Whole-body downed crawl/brace (-70 deg X) or KIA collapse (-85 deg X) with feet cleanly grounded
	var drag_sway_z: float = sin(_anim_time * 7.5) * 3.2 * _drag_blend
	var target_collapse_deg: float = lerpf(-70.0, -85.0, _kia_blend)
	var target_collapse_y: float = lerpf(0.16, 0.12, _kia_blend)
	_model_pivot.rotation_degrees = Vector3(
		lerpf(0.0, target_collapse_deg, _downed_blend),
		0.0,
		drag_sway_z
	)
	_model_pivot.position.y = lerpf(0.0, target_collapse_y, _downed_blend)

	var alive_w: float = 1.0 - _downed_blend
	var brace_w: float = _downed_blend * (1.0 - _kia_blend)
	var stride_swing: float = sin(_stride_phase) * 0.56 * speed_ratio * alive_w
	var bob_y: float = absf(sin(_stride_phase)) * 0.034 * speed_ratio * alive_w
	var breath: float = sin(_anim_time * 2.1) * 0.007 * alive_w
	var crouch_drop: float = 0.30 * _crouch_blend * alive_w
	var upper_y_off: float = bob_y + breath - crouch_drop

	if is_instance_valid(_node_leg_l):
		_node_leg_l.position = _base_leg_l_pos + Vector3(0.0, -0.20 * _crouch_blend * alive_w, 0.0)
		_node_leg_l.rotation = _base_leg_l_rot + Vector3(
			stride_swing + 0.64 * _crouch_blend * alive_w + 0.16 * brace_w + 0.08 * _kia_blend,
			0.0,
			-0.07 * _downed_blend
		)

	if is_instance_valid(_node_leg_r):
		_node_leg_r.position = _base_leg_r_pos + Vector3(0.0, -0.20 * _crouch_blend * alive_w, 0.0)
		_node_leg_r.rotation = _base_leg_r_rot + Vector3(
			-stride_swing - 0.50 * _crouch_blend * alive_w - 0.12 * brace_w - 0.05 * _kia_blend,
			0.0,
			0.07 * _downed_blend
		)

	var torso_lean_x: float = (-0.14 * _crouch_blend - 0.15 * _sprint_blend - 0.06 * _aim_blend) * alive_w
	if is_instance_valid(_node_torso):
		_node_torso.position = _base_torso_pos + Vector3(0.0, upper_y_off, 0.0)
		_node_torso.rotation = _base_torso_rot + Vector3(
			torso_lean_x + _recoil_kick * 0.07 + 0.10 * brace_w,
			(cos(_stride_phase) * 0.05 * speed_ratio - 0.07 * _aim_blend) * alive_w,
			0.0
		)

	if is_instance_valid(_node_head):
		_node_head.position = _base_head_pos + Vector3(0.0, upper_y_off, 0.0)
		_node_head.rotation = _base_head_rot + Vector3(
			(0.08 * _crouch_blend + 0.09 * _sprint_blend + 0.04 * _aim_blend) * alive_w + 0.34 * brace_w - 0.12 * _kia_blend,
			sin(_anim_time * 0.9) * 0.05 * alive_w + sin(_anim_time * 1.4) * 0.08 * brace_w,
			0.08 * brace_w + 0.16 * _kia_blend
		)

	var drag_arm_pull: float = 0.54 * _drag_blend
	var brace_arm_x: float = -0.38 * brace_w * (1.0 - _drag_blend)
	# Idle low-ready (-11 deg) smoothly raises to dead-straight -Z (0 deg) when engaging/aiming
	var ready_pitch: float = lerpf(deg_to_rad(-11.0), 0.0, _aim_blend) - deg_to_rad(5.0) * _sprint_blend
	var mount_pitch: float = (ready_pitch + _recoil_kick * 0.20) * alive_w
	var mount_arc: Vector3 = _compute_mount_shoulder_arc(mount_pitch)

	if is_instance_valid(_node_arm_l):
		_node_arm_l.position = _base_arm_l_pos + Vector3(0.0, upper_y_off, _recoil_kick * 0.022 * alive_w)
		_node_arm_l.rotation = _base_arm_l_rot + Vector3(
			(ready_pitch + _recoil_kick * 0.14 - stride_swing * 0.12) * alive_w + brace_arm_x + drag_arm_pull - 0.25 * _kia_blend,
			0.0,
			-0.28 * _downed_blend
		)

	if is_instance_valid(_node_arm_r):
		_node_arm_r.position = _base_arm_r_pos + Vector3(0.0, upper_y_off, _recoil_kick * 0.036 * alive_w)
		_node_arm_r.rotation = _base_arm_r_rot + Vector3(
			(ready_pitch + _recoil_kick * 0.22 + stride_swing * 0.10) * alive_w + brace_arm_x + drag_arm_pull - 0.20 * _kia_blend,
			0.0,
			0.28 * _downed_blend
		)

	if is_instance_valid(_weapon_mount):
		_weapon_mount.position = _base_mount_pos + mount_arc + Vector3(0.0, upper_y_off, _recoil_kick * 0.080 * alive_w)
		_weapon_mount.rotation = _base_mount_rot + Vector3(
			mount_pitch - 0.32 * _downed_blend,
			0.0,
			0.22 * _downed_blend
		)


# --- Radio & Telemetry Emission ---

func _emit_status_now() -> void:
	var eb: Node = _eb()
	if eb == null:
		return
	eb.emit_signal(
		"squad_member_status_changed",
		member_id,
		callsign,
		get_hp(),
		max_hp,
		get_state_name(),
		global_position
	)


func _send_radio_line(category: String, fallback_text: String, duration: float = 3.8, priority: int = 1) -> void:
	var text: String = fallback_text
	var cat: Node = _catalog()
	if cat != null and cat.has_method("get_radio_line"):
		var line_var: Variant = cat.call("get_radio_line", category, fallback_text)
		var line_str: String = str(line_var)
		if line_str != "":
			text = line_str
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("radio_message", full_name, callsign, text, duration, priority)


# --- Signal Handlers ---

func _on_damageable_damaged(
	_amount: float,
	_damage_type: int,
	_hit_zone: int,
	_world_pos: Vector3,
	_attacker_pos: Vector3,
	_attacker_name: String,
	_weapon_name: String
) -> void:
	_emit_status_now()


func _on_damageable_died(
	_attacker_name: String,
	_weapon_name: String,
	_is_headshot: bool,
	_world_pos: Vector3
) -> void:
	force_downed()


func _on_squad_order_issued(order: int, target_pos: Vector3, target_node: Node) -> void:
	# Hostile Probe safe: downed or dead squadmate ignores all orders cleanly
	if not is_alive():
		return

	current_order = order
	_order_target_pos = target_pos
	_order_target_node = target_node if is_instance_valid(target_node) else null

	match order:
		GameConstants.SquadOrder.SMOKE:
			if _should_handle_specialist_order("hung_30", target_pos) and _smoke_cooldown <= 0.0:
				_launch_smoke_at(target_pos)
				_smoke_cooldown = SMOKE_ORDER_COOLDOWN
				_send_radio_line("order_smoke", "Ném khói ngay! Che kín tầm nhìn ổ súng địch!", 3.6, 2)
		GameConstants.SquadOrder.BREACH_B41:
			var aim_pt: Vector3 = target_pos + Vector3(0.0, 0.9, 0.0)
			if is_instance_valid(_order_target_node) and _order_target_node is Node3D:
				aim_pt = (_order_target_node as Node3D).global_position + Vector3(0.0, 1.1, 0.0)
			if _should_handle_specialist_order("dung_33", aim_pt) and _b41_cooldown <= 0.0:
				_launch_b41_at(aim_pt, _order_target_node)
				_b41_cooldown = B41_ORDER_COOLDOWN
				_send_radio_line("order_breach", "Tránh luồng phụt phía sau! B41 khai hỏa phá công sự địch!", 4.0, 2)
		GameConstants.SquadOrder.SUPPRESS:
			_suppress_timer = 7.5
			_suppress_pulse_timer = 0.0
			_burst_pause_timer = 0.0
			_shot_timer = 0.0
			if _should_handle_specialist_order("nam_32", target_pos):
				_send_radio_line("order_suppress", "Để RPD lo! Đang trải hỏa lực chế áp ghìm đầu địch xuống!", 3.8, 2)
		GameConstants.SquadOrder.ADVANCE:
			_suppress_timer = 0.0
			if _should_handle_specialist_order("hung_30", target_pos):
				_send_radio_line("order_advance", "Rõ! Tiểu đội 3 xung phong tiến lên!", 3.5, 2)
		GameConstants.SquadOrder.HOLD:
			_suppress_timer = 0.0
			if _should_handle_specialist_order("hung_30", target_pos):
				_send_radio_line("order_hold", "Rõ! Toàn tiểu đội triển khai công sự, giữ chặt vị trí!", 3.5, 2)
		_:
			_suppress_timer = 0.0

	_emit_status_now()


func _on_player_downed(_can_be_revived: bool) -> void:
	if not is_alive():
		return
	var player: Node3D = _resolve_player()
	if not is_instance_valid(player):
		return
	if not _is_highest_priority_rescuer(player.global_position):
		return

	_is_reviving_player = true
	_player_revive_timer = 0.0
	_rescue_smoke_thrown = false
	_send_radio_line("reviving_player", "Cố lên QUAN-31! Tung khói che rồi, tôi chạy tới kéo anh ngay!", 4.4, 3)
	_emit_status_now()


func _on_player_revived(_by_callsign: String) -> void:
	_is_reviving_player = false
	_player_revive_timer = 0.0
	_rescue_smoke_thrown = false


func _on_drag_revive_prompt_changed(vis: bool, target_callsign: String, _progress: float, is_dragging: bool) -> void:
	if not is_downed:
		return
	if _manual_drag_active:
		return
	if target_callsign == callsign:
		is_being_dragged = vis and is_dragging
		if not is_being_dragged:
			_has_drag_target = false
	elif is_being_dragged and not _has_drag_target:
		is_being_dragged = false
