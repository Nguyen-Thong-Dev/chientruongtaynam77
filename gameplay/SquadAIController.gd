class_name SquadAIController
extends CharacterBody3D

# Call of Duty-Inspired Autonomous Skeletal Squadmate AI, Bounding Overwatch,
# 1-Tap Tactical Ping Response, Drag-and-Revive & Fireteam Support Controller.
# Supports Tieu Doi 3 ("Bao Lua"): HUNG-30 (Leader/AKM), NAM-32 (Support/RPD), DUNG-33 (Engineer-Medic/B41).

const CAPSULE_RADIUS: float = 0.36
const STAND_HEIGHT: float = 1.76
const CROUCH_HEIGHT: float = 1.18
const DOWNED_HEIGHT: float = 0.72

const GRAVITY: float = 20.0
const WALK_SPEED: float = 3.8
const SPRINT_SPEED: float = 5.0
const CROUCH_SPEED: float = 2.4
const ACCEL_RATE: float = 12.0
const TURN_SPEED: float = 10.5

const MAX_BLEEDOUT_TIME: float = 45.0
const ENGAGE_RANGE_DEFAULT: float = 74.0
const ENGAGE_RANGE_RPD: float = 88.0
const SMOKE_ORDER_COOLDOWN: float = 12.0
const B41_ORDER_COOLDOWN: float = 10.0
const RESUPPLY_COOLDOWN: float = 18.0
const RESUPPLY_RANGE: float = 6.2
const RESCUE_REACH_DIST: float = 2.4

const SCAN_INTERVAL: float = 0.24
const COVER_REFRESH_INTERVAL: float = 1.75
const STATUS_EMIT_INTERVAL: float = 0.35
const BLEED_EMIT_INTERVAL: float = 0.35
const SPOT_RADIO_COOLDOWN: float = 12.0
const KILL_RADIO_COOLDOWN: float = 9.0
const PING_RADIO_COOLDOWN: float = 4.5
const BATTLE_CHATTER_COOLDOWN: float = 5.5
const PING_ACTIVE_DURATION: float = 12.0
const RELOAD_DURATION: float = 1.65
const COVER_ARRIVE_DIST: float = 1.35
const MAX_FIRE_MOVE_SPEED: float = 1.8
const MUZZLE_CLEARANCE_DIST: float = 1.5
const MUZZLE_PEEK_RAISE_Y: float = 0.42
const B41_VISUAL_HOLD_SEC: float = 1.95

const DEFAULT_SOLDIER_MODEL: String = "res://assets/models/characters/soldier_vn_body.glb"
const CharacterRigAnimatorClass = preload("res://gameplay/CharacterRigAnimator.gd")

# Required public identity & state contract
var member_id: String = "hung_30"
var callsign: String = "HUNG-30"
var full_name: String = "Trung sĩ Lê Văn Hùng"
var role: String = GameConstants.ROLE_LEADER
var autonomous_role: String = "pointman"
var weapon_id: String = GameConstants.WEAPON_AKM
var primary_rifle_id: String = GameConstants.WEAPON_AKM
var model_path: String = DEFAULT_SOLDIER_MODEL
var max_hp: float = 155.0
var formation_offset: Vector3 = Vector3(-5.2, 0.0, 3.8)
var flank_lateral_m: float = -10.5
var frontline_lead_m: float = 14.5
var min_player_space_m: float = 7.0
var mag_size: int = 30
var engage_range: float = ENGAGE_RANGE_DEFAULT

var is_downed: bool = false
var is_dead: bool = false
var is_being_dragged: bool = false
var bleedout_timer: float = MAX_BLEEDOUT_TIME
var current_order: int = GameConstants.SquadOrder.AUTONOMOUS

# Components & Skeletal Rig references
var collision_shape: CollisionShape3D = null
var capsule_shape: CapsuleShape3D = null
var damageable: DamageableComponent = null
var rig_animator: CharacterRigAnimatorClass = null

var _loaded_model_path: String = ""
var _loaded_weapon_id: String = ""

# External references
var _player_ref: Node3D = null
var _ballistics_ref: ProjectileBallistics = null
var _level_builder_ref: Node = null
var _mission_director_ref: Node = null
var _configured: bool = false
var _rig_built: bool = false

# Mission & Autonomous Frontline Cover / Bounding Overwatch State
var _active_objective_pos: Vector3 = Vector3.ZERO
var _has_objective_pos: bool = false
var _claimed_cover_pos: Vector3 = Vector3.ZERO
var _claimed_cover_id: int = -1
var _claimed_cover_normal: Vector3 = Vector3.ZERO
var _claimed_cover_type: String = ""
var _claimed_cover_height: float = 1.2
var _claimed_cover_from_lb: bool = false
var _has_claimed_cover: bool = false
var _was_in_cover: bool = false
var _cover_is_crouch: bool = true
var _cover_refresh_timer: float = 0.0
var _cover_hold_timer: float = 0.0
var _overwatch_hold_timer: float = 0.0
var _is_bounding: bool = false
var _is_bounding_active: bool = false
var _bound_travel_timer: float = 0.0
var _is_overwatch_firing: bool = false
var _bound_cooldown: float = 4.5
var _peek_active: bool = false
var _peek_timer: float = 0.8
var _peek_fired_any: bool = false
var _force_stand_peek_timer: float = 0.0
var _blocked_shot_streak: int = 0
var _blocked_cover_ignore_id: int = -1
var _b41_visual_timer: float = 0.0
var _spawn_clearance_checked: bool = false

# 1-Tap Tactical Ping State
var _ping_active: bool = false
var _ping_pos: Vector3 = Vector3.ZERO
var _ping_target_node: Node = null
var _ping_kind: String = ""
var _ping_timer: float = 0.0
var _ping_radio_cooldown: float = 0.0

# Tactical Order & Combat AI State
var _order_target_pos: Vector3 = Vector3.ZERO
var _order_target_node: Node = null
var _target_enemy: Node3D = null
var _target_enemy_visible: bool = false
var _last_threat_pos: Vector3 = Vector3.ZERO
var _has_last_threat_pos: bool = false
var _scan_timer: float = 0.0

var _is_crouching: bool = false
var _is_sprinting: bool = false
var _burst_shots_left: int = 0
var _shot_timer: float = 0.0
var _burst_pause_timer: float = 0.0
var _suppress_timer: float = 0.0
var _suppress_pulse_timer: float = 0.0
var _mag_ammo: int = 30
var _reload_timer: float = 0.0
var _shot_counter: int = 0

# Skeletal animation state timers & combat reaction
var _suppression_level: float = 0.0
var _suppressed_duck_timer: float = 0.0
var _hit_flinch_timer: float = 0.0
var _fire_anim_timer: float = 0.0
var _last_hit_origin: Vector3 = Vector3.ZERO
var _has_hit_origin: bool = false

# AI 2.0 Grenade Evasion & Coordinated Flank Telemetry
var _evade_grenade_id: int = -1
var _evade_grenade_pos: Vector3 = Vector3.ZERO
var _evade_grenade_radius: float = 6.5
var _evade_target_pos: Vector3 = Vector3.ZERO
var _evade_timer: float = 0.0
var _grenade_evasions_count: int = 0
var _flank_maneuvers_count: int = 0
var _active_flank_side: float = 0.0

var _smoke_cooldown: float = 0.0
var _b41_cooldown: float = 0.0
var _resupply_cooldown: float = 0.0
var _spot_radio_cooldown: float = 0.0
var _kill_radio_cooldown: float = 0.0
var _chatter_cooldown_timer: float = 0.0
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

# Stage B Cinematic & Scripted Acting State (CinematicSequencer / Sector 5B Medic Hold)
var _cinematic_act_active: bool = false
var _cinematic_act_clip: String = ""
var _cinematic_act_target_pos: Vector3 = Vector3.ZERO
var _cinematic_act_yaw_rad: float = 0.0
var _cinematic_act_arrived: bool = false

# Dynamic inter-wave method cache
var _cover_query_arity: int = -1

# Cached Autoload Lookups
var _cached_eb: Node = null
var _cached_catalog: Node = null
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


func _audio() -> Node:
	if not is_instance_valid(_cached_audio):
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
	_release_claimed_cover()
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
		autonomous_role = str(profile.get("autonomous_role", _default_autonomous_role_for(role)))
		weapon_id = str(profile.get("weapon_id", weapon_id))
		model_path = str(profile.get("model_path", model_path))
		max_hp = maxf(float(profile.get("max_hp", max_hp)), 25.0)
		formation_offset = _arr_to_vec3(profile.get("formation_offset", formation_offset), formation_offset)
		flank_lateral_m = float(profile.get("flank_lateral_m", _default_flank_lateral_for(role)))
		frontline_lead_m = float(profile.get("frontline_lead_m", _default_frontline_lead_for(role)))
		min_player_space_m = maxf(float(profile.get("min_player_space_m", 7.0)), 4.5)
		mag_size = maxi(int(profile.get("mag_size", 100 if weapon_id == GameConstants.WEAPON_RPD else 30)), 8)
		engage_range = maxf(float(profile.get("engagement_range", ENGAGE_RANGE_RPD if weapon_id == GameConstants.WEAPON_RPD else ENGAGE_RANGE_DEFAULT)), 30.0)
	else:
		autonomous_role = _default_autonomous_role_for(role)
		flank_lateral_m = _default_flank_lateral_for(role)
		frontline_lead_m = _default_frontline_lead_for(role)
		mag_size = 100 if weapon_id == GameConstants.WEAPON_RPD else 30
		engage_range = ENGAGE_RANGE_RPD if weapon_id == GameConstants.WEAPON_RPD else ENGAGE_RANGE_DEFAULT

	var default_rifle: String = GameConstants.WEAPON_AKM if weapon_id == GameConstants.WEAPON_B41 else weapon_id
	if not profile.is_empty():
		primary_rifle_id = str(profile.get("primary_rifle_id", default_rifle))
		if primary_rifle_id == "":
			primary_rifle_id = default_rifle
	else:
		primary_rifle_id = default_rifle

	_mag_ammo = mag_size
	_b41_visual_timer = 0.0
	_chatter_cooldown_timer = 0.0
	_bound_cooldown = randf_range(3.5, 6.0)
	_peek_timer = randf_range(0.5, 1.2)
	_spawn_clearance_checked = false
	_evade_grenade_id = -1
	_evade_timer = 0.0
	_grenade_evasions_count = 0
	_flank_maneuvers_count = 0
	_active_flank_side = 0.0
	name = "Squad_" + callsign
	if _rig_built:
		_apply_profile_to_rig()
		_emit_status_now()


func _default_autonomous_role_for(r: String) -> String:
	match r:
		GameConstants.ROLE_SUPPORT:
			return "overwatch_suppression"
		GameConstants.ROLE_ENGINEER_MEDIC:
			return "anti_armor_medic"
		_:
			return "pointman"


func _default_flank_lateral_for(r: String) -> float:
	match r:
		GameConstants.ROLE_SUPPORT:
			return 11.5
		GameConstants.ROLE_ENGINEER_MEDIC:
			return 5.5
		_:
			return -10.5


func _default_frontline_lead_for(r: String) -> float:
	match r:
		GameConstants.ROLE_SUPPORT:
			return 9.5
		GameConstants.ROLE_ENGINEER_MEDIC:
			return 11.5
		_:
			return 14.5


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
	_cover_refresh_timer = randf_range(0.10, 0.55)
	_bound_cooldown = randf_range(3.5, 6.0)
	_peek_timer = randf_range(0.5, 1.2)
	_mag_ammo = maxi(mag_size, 8)
	_ensure_rig()
	_apply_profile_to_rig()
	_connect_signals()
	_sync_initial_objective()
	_emit_status_now()


func _exit_tree() -> void:
	_release_claimed_cover()
	_disconnect_signals()
	if is_instance_valid(damageable):
		if damageable.damaged.is_connected(_on_damageable_damaged):
			damageable.damaged.disconnect(_on_damageable_damaged)
		if damageable.died.is_connected(_on_damageable_died):
			damageable.died.disconnect(_on_damageable_died)
	_player_ref = null
	_ballistics_ref = null
	_level_builder_ref = null
	_mission_director_ref = null
	_target_enemy = null
	_order_target_node = null
	_ping_target_node = null
	_chatter_cooldown_timer = 0.0
	_evade_grenade_id = -1
	_evade_timer = 0.0
	_active_flank_side = 0.0
	_cinematic_act_active = false
	_cinematic_act_clip = ""
	_cinematic_act_arrived = false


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

	rig_animator = get_node_or_null("CharacterRigAnimator") as CharacterRigAnimatorClass
	if rig_animator == null:
		rig_animator = CharacterRigAnimatorClass.new()
		rig_animator.name = "CharacterRigAnimator"
		add_child(rig_animator)


func _apply_profile_to_rig() -> void:
	if is_instance_valid(damageable):
		damageable.faction = GameConstants.FACTION_VN
		damageable.display_name = callsign
		if not is_downed and not is_dead:
			damageable.reset_health(max_hp)
		else:
			damageable.max_hp = max_hp

	var desired_model: String = model_path if model_path != "" else DEFAULT_SOLDIER_MODEL
	var vis_wid: String = _get_visual_weapon_id()
	var weapon_glb: String = _resolve_weapon_model_path(vis_wid)
	if is_instance_valid(rig_animator):
		if _loaded_model_path != desired_model or not rig_animator.has_skeleton():
			_loaded_model_path = desired_model
			_loaded_weapon_id = vis_wid
			rig_animator.setup(desired_model, weapon_glb)
		elif _loaded_weapon_id != vis_wid:
			_loaded_weapon_id = vis_wid
			rig_animator.mount_weapon(weapon_glb)


func _get_visual_weapon_id() -> String:
	if weapon_id == GameConstants.WEAPON_B41 and _b41_visual_timer <= 0.0:
		return primary_rifle_id if primary_rifle_id != "" else GameConstants.WEAPON_AKM
	return weapon_id


func _sync_mounted_weapon_visual() -> void:
	if not is_instance_valid(rig_animator) or not rig_animator.has_skeleton():
		return
	var vis_wid: String = _get_visual_weapon_id()
	if _loaded_weapon_id != vis_wid:
		_loaded_weapon_id = vis_wid
		rig_animator.mount_weapon(_resolve_weapon_model_path(vis_wid))


func _resolve_weapon_model_path(w_id: String) -> String:
	var cat: Node = _catalog()
	if cat != null and cat.has_method("get_weapon"):
		var w_dict: Variant = cat.call("get_weapon", w_id)
		if w_dict is Dictionary:
			var p: String = str((w_dict as Dictionary).get("model_path", ""))
			if p != "" and ResourceLoader.exists(p):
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


func _connect_signals() -> void:
	var eb: Node = _eb()
	if eb == null:
		return
	var pairs: Array = [
		["squad_order_issued", _on_squad_order_issued],
		["tactical_ping_issued", _on_tactical_ping_issued],
		["tactical_ping_cleared", _on_tactical_ping_cleared],
		["objective_updated", _on_objective_updated],
		["player_downed", _on_player_downed],
		["player_revived", _on_player_revived],
		["drag_revive_prompt_changed", _on_drag_revive_prompt_changed],
		["kill_feed_entry", _on_kill_feed_entry],
		["grenade_threat_active", _on_grenade_threat_active],
		["grenade_threat_cleared", _on_grenade_threat_cleared],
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
		["tactical_ping_issued", _on_tactical_ping_issued],
		["tactical_ping_cleared", _on_tactical_ping_cleared],
		["objective_updated", _on_objective_updated],
		["player_downed", _on_player_downed],
		["player_revived", _on_player_revived],
		["drag_revive_prompt_changed", _on_drag_revive_prompt_changed],
		["kill_feed_entry", _on_kill_feed_entry],
		["grenade_threat_active", _on_grenade_threat_active],
		["grenade_threat_cleared", _on_grenade_threat_cleared],
	]
	for pair_item in pairs:
		var pair: Array = pair_item as Array
		var sig_name: String = str(pair[0])
		var cb: Callable = pair[1] as Callable
		if eb.has_signal(sig_name) and eb.is_connected(sig_name, cb):
			eb.disconnect(sig_name, cb)


# --- Public Drag-and-Revive, Suppression & Telemetry API ---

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
	_suppression_level = 0.0
	_suppressed_duck_timer = 0.0
	_hit_flinch_timer = 0.0
	_evade_grenade_id = -1
	_evade_timer = 0.0
	_active_flank_side = 0.0

	var restored_hp: float = maxf(max_hp * 0.80, 1.0)
	if is_instance_valid(damageable):
		damageable.is_dead = false
		damageable.max_hp = max_hp
		damageable.current_hp = restored_hp

	if is_instance_valid(rig_animator):
		rig_animator.reset_dead_lock()
		rig_animator.play_state("idle_ready", 0.20, true)

	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("squad_member_revived", member_id, callsign)
	_emit_status_now()
	_send_radio_line("player_revived_me", "Cảm ơn QUAN-31! Tôi đứng dậy chiến đấu tiếp được rồi!", 4.2, 2)


func restore_checkpoint_state(target_pos: Vector3, yaw: float = 0.0, has_yaw: bool = false) -> void:
	_release_claimed_cover()
	visible = true
	set_physics_process(true)
	set_process(true)

	is_dead = false
	is_downed = false
	bleedout_timer = MAX_BLEEDOUT_TIME
	_manual_drag_active = false
	is_being_dragged = false
	_has_drag_target = false
	_drag_target_pos = Vector3.ZERO
	_is_reviving_player = false
	_player_revive_timer = 0.0
	_rescue_smoke_thrown = false
	_cinematic_act_active = false
	_cinematic_act_clip = ""
	_cinematic_act_arrived = false

	_suppression_level = 0.0
	_suppressed_duck_timer = 0.0
	_hit_flinch_timer = 0.0
	_fire_anim_timer = 0.0
	_has_hit_origin = false

	_evade_grenade_id = -1
	_evade_timer = 0.0
	_evade_target_pos = Vector3.ZERO
	_evade_grenade_pos = Vector3.ZERO
	_active_flank_side = 0.0

	_target_enemy = null
	_target_enemy_visible = false
	_has_last_threat_pos = false
	_is_crouching = false
	_is_sprinting = false
	_burst_shots_left = 0
	_shot_timer = 0.0
	_burst_pause_timer = 0.0
	_suppress_timer = 0.0
	_suppress_pulse_timer = 0.0
	_reload_timer = 0.0
	_mag_ammo = maxi(mag_size, 8)

	_is_bounding = false
	_is_bounding_active = false
	_bound_travel_timer = 0.0
	_is_overwatch_firing = false
	_was_in_cover = false
	_cover_hold_timer = 0.0
	_overwatch_hold_timer = 0.0
	_cover_refresh_timer = 0.0
	_peek_active = false
	_peek_fired_any = false
	_force_stand_peek_timer = 0.0
	_blocked_shot_streak = 0
	_blocked_cover_ignore_id = -1
	_b41_visual_timer = 0.0

	_ping_active = false
	_ping_target_node = null
	_ping_kind = ""
	_ping_timer = 0.0
	current_order = GameConstants.SquadOrder.AUTONOMOUS
	_order_target_node = null

	if is_instance_valid(damageable):
		damageable.is_dead = false
		damageable.max_hp = max_hp
		damageable.current_hp = maxf(damageable.max_hp, 1.0)

	global_position = target_pos
	velocity = Vector3.ZERO
	if has_yaw:
		rotation.y = yaw

	_sync_mounted_weapon_visual()
	if is_instance_valid(rig_animator):
		if rig_animator.has_method("reset_dead_lock"):
			rig_animator.call("reset_dead_lock")
		rig_animator.play_state("idle_ready", 0.14, true)

	_emit_status_now()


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
	_reload_timer = 0.0
	_target_enemy = null
	_target_enemy_visible = false
	_is_overwatch_firing = false
	_is_bounding = false
	_is_bounding_active = false
	_bound_travel_timer = 0.0
	_peek_active = false
	_peek_fired_any = false
	_force_stand_peek_timer = 0.0
	_b41_visual_timer = 0.0
	_blocked_cover_ignore_id = -1
	_evade_grenade_id = -1
	_evade_timer = 0.0
	_active_flank_side = 0.0
	_cinematic_act_active = false
	_cinematic_act_clip = ""
	_cinematic_act_arrived = false
	_sync_mounted_weapon_visual()
	_release_claimed_cover()

	if is_instance_valid(damageable):
		damageable.current_hp = 0.0
		damageable.is_dead = true

	if is_instance_valid(rig_animator):
		rig_animator.play_state("downed_idle", 0.14, true)

	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("squad_member_downed", member_id, callsign, global_position, 1.0)
	_emit_status_now()
	if not _send_radio_line("squad_downed", "Trúng đạn rồi! QUAN-31 kéo tôi khỏi làn đạn với!", 4.8, 3):
		_emit_battle_chatter("downed")

	if was_rescuing:
		_handoff_player_rescue()


func add_suppression(amount: float) -> void:
	if not is_alive() or amount <= 0.0:
		return
	_suppression_level = clampf(_suppression_level + amount, 0.0, 1.0)
	if _suppression_level >= 0.55:
		_suppressed_duck_timer = maxf(_suppressed_duck_timer, 1.35)


func set_level_builder(lb: Node = null) -> void:
	if _level_builder_ref != lb:
		_release_claimed_cover()
		_level_builder_ref = lb
		_cover_query_arity = -1


func _get_cover_claimer_id() -> String:
	return "squad_" + member_id if member_id != "" else ("squad_" + str(get_instance_id()))


func is_alive() -> bool:
	return not is_downed and not is_dead


func is_bounding() -> bool:
	return is_alive() and (_is_bounding or _is_bounding_active)


func has_claimed_cover() -> bool:
	return _has_claimed_cover


func is_in_cover() -> bool:
	return is_alive() and _has_claimed_cover and _flat_distance(global_position, _claimed_cover_pos) <= 1.85


func is_peeking() -> bool:
	return is_alive() and _peek_active and _reload_timer <= 0.0 and _suppressed_duck_timer <= 0.0


func is_anchored_in_cover() -> bool:
	return (
		is_alive()
		and not _is_bounding
		and not _is_bounding_active
		and Vector2(velocity.x, velocity.z).length() <= MAX_FIRE_MOVE_SPEED
		and _has_claimed_cover
		and _flat_distance(global_position, _claimed_cover_pos) <= 2.2
	)


func is_providing_overwatch() -> bool:
	return is_alive() and not _is_bounding and not _is_bounding_active and (_is_overwatch_firing or is_anchored_in_cover())


func get_claimed_cover_pos() -> Vector3:
	return _claimed_cover_pos


func is_evading_grenade() -> bool:
	return is_alive() and _evade_timer > 0.0


func get_grenade_evasions_count() -> int:
	return _grenade_evasions_count


func get_flank_maneuvers_count() -> int:
	return _flank_maneuvers_count


func get_active_flank_side() -> float:
	return _active_flank_side if (is_alive() and (_is_bounding or _is_bounding_active)) else 0.0


func get_rig_animator() -> CharacterRigAnimatorClass:
	return rig_animator


func get_damageable() -> DamageableComponent:
	return damageable


func enter_cinematic_act(clip_name: String, target_pos: Vector3, yaw_deg: float) -> void:
	if is_dead or is_downed:
		return

	_release_claimed_cover()
	_burst_shots_left = 0
	_suppress_timer = 0.0
	_is_bounding = false
	_is_bounding_active = false
	_bound_travel_timer = 0.0
	_is_overwatch_firing = false
	_peek_active = false
	_peek_fired_any = false
	_evade_grenade_id = -1
	_evade_timer = 0.0
	_active_flank_side = 0.0
	_is_reviving_player = false
	_player_revive_timer = 0.0

	var clean_clip: String = clip_name.strip_edges()
	if clean_clip.is_empty():
		clean_clip = "idle_ready"

	var resolved_pos: Vector3 = target_pos
	if absf(resolved_pos.y) < 0.01 and clean_clip != "sit_truck_ride":
		var lb: Node = _resolve_level_builder()
		if lb != null and lb.has_method("get_terrain_height"):
			resolved_pos.y = float(lb.call("get_terrain_height", resolved_pos.x, resolved_pos.z)) + 0.08

	_cinematic_act_active = true
	_cinematic_act_clip = clean_clip
	_cinematic_act_target_pos = resolved_pos
	_cinematic_act_yaw_rad = deg_to_rad(yaw_deg)

	var dist_xz: float = _flat_distance(global_position, resolved_pos)
	var snap_immediately: bool = (clean_clip == "sit_truck_ride" or dist_xz <= 1.6 or dist_xz > 45.0)
	if snap_immediately:
		global_position = resolved_pos
		rotation.y = _cinematic_act_yaw_rad
		velocity = Vector3.ZERO
		_cinematic_act_arrived = true
		_is_sprinting = false
		_is_crouching = (clean_clip == "treat_wounded_kneel" or clean_clip == "sit_truck_ride")
	else:
		_cinematic_act_arrived = false

	_update_skeletal_animation()
	_emit_status_now()


func exit_cinematic_act() -> void:
	if not _cinematic_act_active:
		return
	_cinematic_act_active = false
	_cinematic_act_clip = ""
	_cinematic_act_arrived = false
	_is_crouching = false
	_is_sprinting = false
	_cover_refresh_timer = 0.0
	if is_alive() and is_instance_valid(rig_animator):
		rig_animator.play_state("idle_ready", 0.16, true)
	_emit_status_now()


func is_in_cinematic_act() -> bool:
	return _cinematic_act_active


func get_cinematic_act_clip() -> String:
	return _cinematic_act_clip


func get_hp() -> float:
	if is_instance_valid(damageable):
		return damageable.current_hp
	return 0.0 if (is_downed or is_dead) else max_hp


func get_state_name() -> String:
	if is_dead:
		return "KIA"
	if is_downed:
		return "DRAGGED" if is_being_dragged else "DOWNED"
	if _cinematic_act_active:
		return "MEDIC_TREAT" if _cinematic_act_clip == "treat_wounded_kneel" else "CINEMATIC"
	if _evade_timer > 0.0:
		return "EVADE_GRENADE"
	if _is_reviving_player:
		return "REVIVING"
	if _ping_active:
		return "PING_ENGAGE" if _ping_kind == "enemy" else "PING_BOUND"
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
		GameConstants.SquadOrder.FOLLOW:
			return "COMBAT" if is_instance_valid(_target_enemy) and _target_enemy_visible else "FOLLOW"
		_:
			if _is_overwatch_firing:
				return "OVERWATCH"
			if _is_bounding:
				return "BOUNDING"
			return "COMBAT" if is_instance_valid(_target_enemy) and _target_enemy_visible else "AUTONOMOUS"


func get_muzzle_world_pos() -> Vector3:
	if is_instance_valid(rig_animator):
		return rig_animator.get_muzzle_world_pos()
	var fwd: Vector3 = -global_transform.basis.z.normalized()
	return global_position + Vector3(0.0, 1.32, 0.0) + fwd * 0.65


func get_head_world_pos() -> Vector3:
	if is_instance_valid(rig_animator):
		return rig_animator.get_head_world_pos()
	return global_position + Vector3(0.0, 1.54, 0.0)


# --- Main Physics & Animation Loop ---

func _physics_process(delta: float) -> void:
	_tick_cooldowns(delta)

	if is_dead:
		_process_dead_state(delta)
		_update_skeletal_animation()
		return

	if is_downed:
		_process_downed_state(delta)
		_update_skeletal_animation()
		return

	if not _spawn_clearance_checked:
		_ensure_spawn_clear_of_crates()

	if _cinematic_act_active:
		_process_cinematic_act(delta)
	else:
		_check_autonomous_player_rescue()

		if _is_reviving_player:
			_process_player_rescue(delta)
		else:
			_update_enemy_scan(delta)
			_process_tactical_movement(delta)
			_process_autonomous_combat(delta)
			_process_support_resupply()

	var target_h: float = CROUCH_HEIGHT if (_is_crouching or _suppressed_duck_timer > 0.0) else STAND_HEIGHT
	_update_capsule_height(delta, target_h)
	_update_skeletal_animation()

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
	if _ping_radio_cooldown > 0.0:
		_ping_radio_cooldown = maxf(_ping_radio_cooldown - delta, 0.0)
	if _chatter_cooldown_timer > 0.0:
		_chatter_cooldown_timer = maxf(_chatter_cooldown_timer - delta, 0.0)
	if _suppress_timer > 0.0:
		_suppress_timer = maxf(_suppress_timer - delta, 0.0)
	if _hit_flinch_timer > 0.0:
		_hit_flinch_timer = maxf(_hit_flinch_timer - delta, 0.0)
	if _fire_anim_timer > 0.0:
		_fire_anim_timer = maxf(_fire_anim_timer - delta, 0.0)
	if _bound_cooldown > 0.0:
		_bound_cooldown = maxf(_bound_cooldown - delta, 0.0)
	if _overwatch_hold_timer > 0.0:
		_overwatch_hold_timer = maxf(_overwatch_hold_timer - delta, 0.0)
	if _force_stand_peek_timer > 0.0:
		_force_stand_peek_timer = maxf(_force_stand_peek_timer - delta, 0.0)
	if _is_bounding_active:
		_bound_travel_timer -= delta
		if _bound_travel_timer <= 0.0:
			_is_bounding_active = false
			_active_flank_side = 0.0
	if _evade_timer > 0.0:
		_evade_timer = maxf(_evade_timer - delta, 0.0)
		if _evade_timer <= 0.0:
			_evade_grenade_id = -1
	if _cover_hold_timer > 0.0 and _was_in_cover and _has_claimed_cover and _reload_timer <= 0.0 and _suppressed_duck_timer <= 0.0:
		if _flat_distance(global_position, _claimed_cover_pos) <= 1.85:
			_cover_hold_timer = maxf(_cover_hold_timer - delta, 0.0)
	if _b41_visual_timer > 0.0:
		_b41_visual_timer = maxf(_b41_visual_timer - delta, 0.0)
		if _b41_visual_timer <= 0.0 and not is_dead and not is_downed:
			_sync_mounted_weapon_visual()

	if _suppressed_duck_timer > 0.0:
		_suppressed_duck_timer = maxf(_suppressed_duck_timer - delta, 0.0)
	elif _suppression_level > 0.0:
		_suppression_level = maxf(_suppression_level - 0.22 * delta, 0.0)

	if _reload_timer > 0.0:
		_reload_timer = maxf(_reload_timer - delta, 0.0)
		if _reload_timer <= 0.0:
			_mag_ammo = maxi(mag_size, 8)

	if _ping_active:
		_ping_timer -= delta
		if _ping_timer <= 0.0:
			_ping_active = false
			_ping_target_node = null
			_ping_kind = ""
			if current_order == GameConstants.SquadOrder.PING_TARGET:
				current_order = GameConstants.SquadOrder.AUTONOMOUS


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

	# Slow bleedout while actively dragged into cover so rescue feels fair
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
		_play_death_clip()
		_emit_status_now()


func _play_death_clip() -> void:
	if not is_instance_valid(rig_animator):
		return
	var clip: String = "death_back"
	if _has_hit_origin:
		var fwd: Vector3 = -global_transform.basis.z
		fwd.y = 0.0
		var to_hit: Vector3 = _last_hit_origin - global_position
		to_hit.y = 0.0
		if fwd.length_squared() > 0.001 and to_hit.length_squared() > 0.001:
			# Shot from behind collapses forward; shot from front falls backward
			clip = "death_back" if fwd.normalized().dot(to_hit.normalized()) >= 0.0 else "death_front"
	rig_animator.play_state(clip, 0.12, true)


func _check_autonomous_player_rescue() -> void:
	if _is_reviving_player:
		return
	var player: Node3D = _resolve_player()
	if not is_instance_valid(player) or not _get_prop_bool(player, "is_downed", false):
		return
	if _is_highest_priority_rescuer(player.global_position):
		_is_reviving_player = true
		_player_revive_timer = 0.0
		_rescue_smoke_thrown = false
		if not _send_radio_line("reviving_player", "Cố lên QUAN-31! Tung khói che rồi, tôi chạy tới kéo anh ngay!", 4.4, 3):
			_emit_battle_chatter("reviving")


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


# --- Call of Duty Autonomous Frontline Cover & Bounding Overwatch ---

func _process_tactical_movement(delta: float) -> void:
	# Highest-priority AI 2.0 override: sprint out of incoming frag grenade blast zone, then duck!
	if _evade_timer > 0.0:
		_peek_active = false
		_peek_fired_any = false
		_is_bounding = false
		_is_bounding_active = false
		_is_overwatch_firing = false
		var dist_ev: float = _flat_distance(global_position, _evade_target_pos)
		var dist_from_g: float = _flat_distance(global_position, _evade_grenade_pos)
		if dist_ev > 1.25 and dist_from_g < _evade_grenade_radius + 4.6:
			_is_crouching = false
			_is_sprinting = true
			_move_toward_point(_evade_target_pos, SPRINT_SPEED * 1.12, delta, true)
			var ev_vel: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
			if ev_vel.length_squared() > 0.08:
				_rotate_toward_dir(ev_vel.normalized(), delta)
		else:
			_is_crouching = true
			_is_sprinting = false
			_brake_horizontal(delta)
		return

	var player: Node3D = _resolve_player()
	var desired_pos: Vector3 = global_position
	var desired_speed: float = WALK_SPEED
	var stop_radius: float = 1.25
	if _has_claimed_cover:
		var cov_d_now: float = _flat_distance(global_position, _claimed_cover_pos)
		if cov_d_now < COVER_ARRIVE_DIST:
			if not _was_in_cover:
				_was_in_cover = true
				_cover_hold_timer = randf_range(4.8, 8.2)
				_peek_active = false
				_peek_fired_any = false
				_peek_timer = randf_range(0.5, 1.2)
			if _is_bounding_active:
				_is_bounding_active = false
				_bound_travel_timer = 0.0
		elif cov_d_now > 2.2:
			_was_in_cover = false
	else:
		_was_in_cover = false

	_is_crouching = false
	_is_sprinting = false
	_is_bounding = _is_bounding_active
	_is_overwatch_firing = false

	# 1. Tactical Ping Move / Cover / Enemy override (12s window, then seamless resume AUTONOMOUS)
	if _ping_active:
		var ping_res: Dictionary = _compute_ping_movement(delta)
		desired_pos = ping_res["pos"] as Vector3
		desired_speed = float(ping_res["speed"])
		stop_radius = float(ping_res["stop_radius"])
		_is_crouching = bool(ping_res["crouch"])
		_is_sprinting = bool(ping_res["sprint"])
		_is_bounding = bool(ping_res["bounding"])
	else:
		match current_order:
			GameConstants.SquadOrder.FOLLOW:
				if is_instance_valid(player):
					desired_pos = _compute_formation_world_pos(player)
					var dist_f: float = _flat_distance(global_position, desired_pos)
					if dist_f > 8.5:
						desired_speed = SPRINT_SPEED
						_is_sprinting = true
					elif dist_f > 2.6:
						desired_speed = WALK_SPEED
					else:
						desired_speed = 0.0
						if is_instance_valid(_target_enemy) and _target_enemy_visible:
							_is_crouching = true
				else:
					desired_speed = 0.0
				stop_radius = 1.4
			GameConstants.SquadOrder.ADVANCE:
				var spread_adv: Vector3 = _member_spread_offset(4.2)
				var adv_anchor: Vector3 = _order_target_pos + spread_adv
				_maybe_refresh_cover(delta, adv_anchor, _resolve_threat_pos(_order_target_pos))
				desired_pos = _claimed_cover_pos if _has_claimed_cover else adv_anchor
				var dist_adv: float = _flat_distance(global_position, desired_pos)
				if dist_adv > 6.0:
					desired_speed = SPRINT_SPEED
					_is_sprinting = true
					_is_bounding = true
				elif dist_adv > COVER_ARRIVE_DIST:
					desired_speed = WALK_SPEED
				else:
					desired_speed = 0.0
					_is_crouching = _cover_is_crouch
				stop_radius = 1.05 if _has_claimed_cover else 1.5
			GameConstants.SquadOrder.HOLD:
				var hold_spread: Vector3 = _member_spread_offset(3.2)
				var hold_anchor: Vector3 = _order_target_pos + hold_spread
				_maybe_refresh_cover(delta, hold_anchor, _resolve_threat_pos(hold_anchor + Vector3(0.0, 0.0, -25.0)))
				desired_pos = _claimed_cover_pos if _has_claimed_cover else hold_anchor
				var dist_hold: float = _flat_distance(global_position, desired_pos)
				if dist_hold <= COVER_ARRIVE_DIST:
					_is_crouching = true
					desired_speed = 0.0
				else:
					desired_speed = WALK_SPEED if dist_hold < 8.0 else SPRINT_SPEED
					_is_sprinting = dist_hold >= 8.0
				stop_radius = 1.05 if _has_claimed_cover else 1.4
			GameConstants.SquadOrder.SUPPRESS:
				var dist_sup: float = _flat_distance(global_position, _order_target_pos)
				if dist_sup > 28.0:
					var toward: Vector3 = _order_target_pos - global_position
					toward.y = 0.0
					var dir_s: Vector3 = toward.normalized() if toward.length_squared() > 0.01 else Vector3.FORWARD
					var sup_anchor: Vector3 = _order_target_pos - dir_s * 22.0 + _member_spread_offset(4.5)
					_maybe_refresh_cover(delta, sup_anchor, _order_target_pos)
					desired_pos = _claimed_cover_pos if _has_claimed_cover else sup_anchor
					desired_speed = WALK_SPEED
				else:
					desired_pos = global_position
					desired_speed = 0.0
					_is_crouching = true
					_is_overwatch_firing = true
				stop_radius = 1.8
			_:
				# Default: AUTONOMOUS Call of Duty frontline cover-to-cover & bounding overwatch
				var auto_res: Dictionary = _compute_autonomous_movement(delta, player)
				desired_pos = auto_res["pos"] as Vector3
				desired_speed = float(auto_res["speed"])
				stop_radius = float(auto_res["stop_radius"])
				_is_crouching = bool(auto_res["crouch"])
				_is_sprinting = bool(auto_res["sprint"])
				_is_bounding = bool(auto_res["bounding"])
				_is_overwatch_firing = bool(auto_res["overwatch"])

	# Duck cleanly behind cover when reloading or suppressed; stand cleanly while actively peeking!
	if _reload_timer > 0.0 or _suppressed_duck_timer > 0.0:
		_is_crouching = true
		_peek_active = false
		_peek_fired_any = false
		if _flat_distance(global_position, desired_pos) < 3.5:
			desired_speed = 0.0
			_is_sprinting = false
		else:
			desired_speed = minf(desired_speed, CROUCH_SPEED)
			_is_sprinting = false
	elif _peek_active or _force_stand_peek_timer > 0.0:
		_is_crouching = false

	var dist_to_dest: float = _flat_distance(global_position, desired_pos)
	if desired_speed > 0.05 and dist_to_dest > stop_radius:
		_move_toward_point(desired_pos, desired_speed, delta, true)
	else:
		_brake_horizontal(delta)

	# Face active combat target, ping target, suppress target, or movement direction
	var face_target: Vector3 = Vector3.ZERO
	var has_face_target: bool = false
	if _ping_active and _ping_kind == "enemy":
		face_target = _ping_pos
		has_face_target = true
	elif current_order == GameConstants.SquadOrder.SUPPRESS and _suppress_timer > 0.0:
		face_target = _order_target_pos
		has_face_target = true
	elif is_instance_valid(_target_enemy) and _target_enemy_visible:
		face_target = _target_enemy.global_position
		has_face_target = true
	elif Vector2(velocity.x, velocity.z).length() > 0.45:
		var move_dir: Vector3 = Vector3(velocity.x, 0.0, velocity.z).normalized()
		_rotate_toward_dir(move_dir, delta)
	elif _has_last_threat_pos:
		face_target = _last_threat_pos
		has_face_target = true
	elif _has_objective_pos:
		face_target = _active_objective_pos
		has_face_target = true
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


func _compute_autonomous_movement(delta: float, player: Node3D) -> Dictionary:
	var anchor: Vector3 = _compute_autonomous_anchor(player)
	var threat_pos: Vector3 = _resolve_threat_pos(anchor)
	var in_firefight: bool = _has_active_firefight()

	# Continue committed bounding overwatch move straight to cover without refreshing mid-bound
	if _is_bounding_active:
		if not _has_claimed_cover or not _is_claimed_cover_still_valid(threat_pos):
			_is_bounding_active = false
			_bound_travel_timer = 0.0
		else:
			var bound_dist: float = _flat_distance(global_position, _claimed_cover_pos)
			if bound_dist > COVER_ARRIVE_DIST:
				var bound_sprint: bool = bound_dist > 3.8
				return {
					"pos": _claimed_cover_pos,
					"speed": SPRINT_SPEED if bound_sprint else WALK_SPEED,
					"stop_radius": 1.05,
					"crouch": false,
					"sprint": bound_sprint,
					"bounding": true,
					"overwatch": false,
				}
			_is_bounding_active = false
			_bound_travel_timer = 0.0

	_maybe_refresh_cover(delta, anchor, threat_pos, true)
	var dest: Vector3 = _claimed_cover_pos if _has_claimed_cover else anchor
	var dist_to_cover: float = _flat_distance(global_position, dest)

	# Bounding Overwatch coordination during active firefight
	var should_overwatch: bool = false
	var should_bound: bool = false
	var speed: float = WALK_SPEED
	var crouch: bool = false
	var sprint: bool = false

	if in_firefight:
		var teammate_overwatching: bool = _is_other_squadmate_overwatching()
		if role == GameConstants.ROLE_SUPPORT or weapon_id == GameConstants.WEAPON_RPD:
			# Support RPD prefers holding cover to lay suppressing overwatch while others bound
			if dist_to_cover <= 1.65:
				if _overwatch_hold_timer <= 0.0:
					_overwatch_hold_timer = randf_range(4.8, 7.6)
				should_overwatch = true
				speed = 0.0
				crouch = not _peek_active
			elif _overwatch_hold_timer > 0.0 and _target_enemy_visible and dist_to_cover < 12.0 and not _has_claimed_cover:
				should_overwatch = true
				speed = 0.0
				crouch = true
			else:
				should_bound = dist_to_cover > 3.5
				sprint = dist_to_cover > 5.0
				speed = SPRINT_SPEED if sprint else WALK_SPEED
		else:
			# Pointman HUNG-30 and Anti-Armor DUNG-33 bound forward only once hold expires and >=1 ally holds overwatch cover
			if dist_to_cover <= 1.65:
				speed = 0.0
				crouch = (_cover_is_crouch or _target_enemy_visible) and not _peek_active
				should_overwatch = true
				if _cover_hold_timer <= 0.0 and _bound_cooldown <= 0.0 and teammate_overwatching and _has_objective_pos:
					var hop_dir: Vector3 = _active_objective_pos - global_position
					hop_dir.y = 0.0
					if hop_dir.length() > 14.0:
						var hop_fwd_n: Vector3 = hop_dir.normalized()
						var hop_right_n: Vector3 = Vector3(-hop_fwd_n.z, 0.0, hop_fwd_n.x)
						var pref_side: float = 1.0 if flank_lateral_m >= 0.0 else -1.0
						var chosen_hop: Dictionary = {}
						var chosen_side: float = 0.0
						var best_hop_score: float = -999999.0

						# Evaluate BOTH lateral flank sides (-1.0 and +1.0) non-mutating and avoid stacking squadmates
						for s in [-1.0, 1.0]:
							var lat_anchor: Vector3 = global_position + hop_fwd_n * randf_range(6.5, 11.5) + hop_right_n * (s * randf_range(6.0, 9.5))
							var cand_cov: Dictionary = _query_tactical_cover(lat_anchor, threat_pos, 13.0, false, _claimed_cover_id, false)
							if not bool(cand_cov.get("found", false)):
								continue
							var cpos: Vector3 = cand_cov["pos"] as Vector3
							var cdist: float = _flat_distance(cpos, global_position)
							if cdist < 3.5:
								continue
							if _is_near_other_squadmate(cpos, 4.5) or _has_sibling_squad_flanking_side(cpos, s, 6.0):
								continue
							var sc_hop: float = 36.0 - absf(cdist - 9.0) * 0.6
							if absf(s - pref_side) < 0.1:
								sc_hop += 3.0
							if sc_hop > best_hop_score:
								best_hop_score = sc_hop
								chosen_hop = cand_cov
								chosen_side = s

						if chosen_hop.is_empty():
							var fwd_anchor: Vector3 = global_position + hop_fwd_n * randf_range(7.0, 13.0)
							var fwd_cov: Dictionary = _query_tactical_cover(fwd_anchor, threat_pos, 14.0, false, _claimed_cover_id, false)
							if bool(fwd_cov.get("found", false)):
								var fpos: Vector3 = fwd_cov["pos"] as Vector3
								if _flat_distance(fpos, global_position) >= 3.5 and not _is_near_other_squadmate(fpos, 4.0):
									chosen_hop = fwd_cov
									chosen_side = 0.0

						if not chosen_hop.is_empty():
							var hop_pos: Vector3 = chosen_hop["pos"] as Vector3
							var hop_id: int = int(chosen_hop.get("id", -1))
							var hop_claimed: bool = true
							if bool(chosen_hop.get("from_lb", false)) and hop_id > 0:
								var lb_hop: Node = _resolve_level_builder()
								if lb_hop != null and lb_hop.has_method("claim_cover_id"):
									hop_claimed = bool(lb_hop.call("claim_cover_id", hop_id, _get_cover_claimer_id()))
							if hop_claimed:
								var hop_delta: Vector3 = Vector3(hop_pos.x - global_position.x, 0.0, hop_pos.z - global_position.z)
								var lat_comp: float = absf(hop_delta.dot(hop_right_n))
								var fwd_comp: float = hop_delta.dot(hop_fwd_n)
								if chosen_side != 0.0 or lat_comp > maxf(absf(fwd_comp) * 0.75, 2.5):
									_emit_battle_chatter("flanking")
								else:
									_emit_battle_chatter("advancing")
								_apply_claimed_cover(chosen_hop)
								_active_flank_side = chosen_side
								_flank_maneuvers_count += 1
								_is_bounding_active = true
								_bound_travel_timer = 6.5
								_bound_cooldown = randf_range(5.0, 8.0)
								_was_in_cover = false
								_cover_hold_timer = 0.0
								_peek_active = false
								_peek_fired_any = false
								dest = _claimed_cover_pos
								dist_to_cover = _flat_distance(global_position, dest)
								should_bound = true
								should_overwatch = false
								speed = SPRINT_SPEED
								sprint = true
								crouch = false
							else:
								_bound_cooldown = 3.0
						else:
							_bound_cooldown = 3.0
			else:
				if teammate_overwatching or dist_to_cover > 7.5 or not _target_enemy_visible or _has_claimed_cover:
					should_bound = dist_to_cover > 3.5
					sprint = dist_to_cover > 5.0
					speed = SPRINT_SPEED if sprint else WALK_SPEED
				else:
					# Briefly hold & cover fire if nobody else is overwatching yet
					should_overwatch = true
					speed = 0.0
					crouch = true
	else:
		# Out of immediate contact: advance smartly along flanks to forward cover
		if dist_to_cover > 9.0:
			speed = SPRINT_SPEED
			sprint = true
			should_bound = true
		elif dist_to_cover > 1.65:
			speed = WALK_SPEED
		else:
			speed = 0.0
			crouch = _cover_is_crouch and _has_claimed_cover

	# Never crowd player's personal space while standing idle outside active cover firefight
	if is_instance_valid(player) and speed <= 0.05 and not (_has_claimed_cover and in_firefight):
		var flat_from_p: Vector3 = global_position - player.global_position
		flat_from_p.y = 0.0
		if flat_from_p.length() < min_player_space_m * 0.65:
			var push_dir: Vector3 = flat_from_p.normalized() if flat_from_p.length_squared() > 0.01 else Vector3(signf(flank_lateral_m), 0.0, -0.5).normalized()
			dest = player.global_position + push_dir * min_player_space_m
			speed = WALK_SPEED
			crouch = false

	return {
		"pos": dest,
		"speed": speed,
		"stop_radius": 1.05 if _has_claimed_cover else 1.45,
		"crouch": crouch,
		"sprint": sprint,
		"bounding": should_bound,
		"overwatch": should_overwatch,
	}


func _compute_ping_movement(delta: float) -> Dictionary:
	var threat_pos: Vector3 = _ping_pos if _ping_kind == "enemy" else _resolve_threat_pos(_ping_pos)
	var target_anchor: Vector3 = _ping_pos
	if _ping_kind == "enemy":
		# Shift to a flanking firing lane 16-24m from the pinged enemy
		var from_enemy: Vector3 = global_position - _ping_pos
		from_enemy.y = 0.0
		var dist_e: float = from_enemy.length()
		var base_dir: Vector3 = from_enemy.normalized() if dist_e > 0.5 else Vector3(0.0, 0.0, 1.0)
		var right_e: Vector3 = Vector3(-base_dir.z, 0.0, base_dir.x)
		var ideal_dist: float = clampf(dist_e, 16.0, 26.0)
		target_anchor = _ping_pos + base_dir * ideal_dist + right_e * (flank_lateral_m * 0.65)
	else:
		# Move / cover ping: fan out cleanly around pinged cover sector (5-11m spread)
		target_anchor = _ping_pos + _member_spread_offset(6.5)

	_maybe_refresh_cover(delta, target_anchor, threat_pos)
	var dest: Vector3 = _claimed_cover_pos if _has_claimed_cover else target_anchor
	var dist_d: float = _flat_distance(global_position, dest)

	if dist_d <= COVER_ARRIVE_DIST:
		return {
			"pos": dest,
			"speed": 0.0,
			"stop_radius": 1.05,
			"crouch": true,
			"sprint": false,
			"bounding": false,
		}
	return {
		"pos": dest,
		"speed": SPRINT_SPEED if dist_d > 5.0 else WALK_SPEED,
		"stop_radius": 1.05 if _has_claimed_cover else 1.45,
		"crouch": false,
		"sprint": dist_d > 5.0,
		"bounding": dist_d > 5.0,
	}


func _compute_autonomous_anchor(player: Node3D) -> Vector3:
	_refresh_objective_from_director()
	var origin: Vector3 = player.global_position if is_instance_valid(player) else global_position
	var front_dir: Vector3 = Vector3.FORWARD

	if _has_objective_pos:
		var to_obj: Vector3 = _active_objective_pos - origin
		to_obj.y = 0.0
		var obj_dist: float = to_obj.length()
		if obj_dist > 2.0:
			front_dir = to_obj / obj_dist
			var lead: float = minf(frontline_lead_m, maxf(obj_dist - 4.0, 4.0))
			var right_v: Vector3 = Vector3(-front_dir.z, 0.0, front_dir.x)
			# Blend between player sector and objective corridor, fanned 8m-26m wide across flanks
			return origin + front_dir * lead + right_v * flank_lateral_m
		else:
			# Already at objective perimeter: spread defensively around the objective
			return _active_objective_pos + Vector3(flank_lateral_m * 0.9, 0.0, -4.5 if role == GameConstants.ROLE_LEADER else 4.5)

	if is_instance_valid(_target_enemy):
		var to_en: Vector3 = _target_enemy.global_position - origin
		to_en.y = 0.0
		if to_en.length_squared() > 4.0:
			front_dir = to_en.normalized()
	elif is_instance_valid(player):
		var pf: Vector3 = -player.global_transform.basis.z
		pf.y = 0.0
		if pf.length_squared() > 0.01:
			front_dir = pf.normalized()

	var right_f: Vector3 = Vector3(-front_dir.z, 0.0, front_dir.x)
	return origin + front_dir * (frontline_lead_m * 0.85) + right_f * flank_lateral_m


func _apply_claimed_cover(res: Dictionary) -> void:
	var new_pos: Vector3 = res["pos"] as Vector3
	var moved_slot: bool = (not _has_claimed_cover) or (_flat_distance(_claimed_cover_pos, new_pos) > 1.0)
	_claimed_cover_pos = new_pos
	_claimed_cover_id = int(res.get("id", -1))
	var nrm_v: Variant = res.get("normal", Vector3.ZERO)
	_claimed_cover_normal = nrm_v as Vector3 if nrm_v is Vector3 else Vector3.ZERO
	_claimed_cover_type = str(res.get("cover_type", ""))
	_claimed_cover_height = float(res.get("height", 1.2))
	_claimed_cover_from_lb = bool(res.get("from_lb", false))
	_cover_is_crouch = bool(res.get("crouch", true))
	_has_claimed_cover = true
	if moved_slot:
		_was_in_cover = false
		_cover_hold_timer = 0.0
		_blocked_shot_streak = 0


func _is_claimed_cover_still_valid(threat_pos: Vector3) -> bool:
	if not _has_claimed_cover:
		return false
	if _claimed_cover_from_lb and _claimed_cover_id >= 0:
		var lb: Node = _resolve_level_builder()
		if lb != null and lb.has_method("has_valid_cover_id"):
			if not bool(lb.call("has_valid_cover_id", _claimed_cover_id)):
				return false
	if _claimed_cover_type != "trench" and _claimed_cover_normal.length_squared() > 0.01:
		var away: Vector3 = Vector3(_claimed_cover_pos.x - threat_pos.x, 0.0, _claimed_cover_pos.z - threat_pos.z)
		if away.length_squared() > 1.0:
			var nrm_xz: Vector3 = Vector3(_claimed_cover_normal.x, 0.0, _claimed_cover_normal.z)
			if nrm_xz.length_squared() > 0.01 and nrm_xz.normalized().dot(away.normalized()) < -0.10:
				return false
	return true


func _maybe_refresh_cover(delta: float, anchor: Vector3, threat_pos: Vector3, check_player_anchor: bool = false) -> void:
	# Never refresh or drop cover mid-bound!
	if _is_bounding_active:
		return

	if _has_claimed_cover and not _is_claimed_cover_still_valid(threat_pos):
		_release_claimed_cover()

	var anchor_dist: float = _flat_distance(_claimed_cover_pos, anchor) if _has_claimed_cover else 999.0
	var player_moved_far: bool = anchor_dist > 22.0
	if check_player_anchor and _has_claimed_cover and not player_moved_far:
		var p: Node3D = _resolve_player()
		if is_instance_valid(p) and _flat_distance(p.global_position, _claimed_cover_pos) > 22.0 and anchor_dist > 14.0:
			player_moved_far = true

	# Hold claimed cover firmly while hold timer is active unless breached/flanked or anchor shifted > 22m
	if _has_claimed_cover and _cover_hold_timer > 0.0 and not player_moved_far:
		return

	_cover_refresh_timer -= delta
	if _cover_refresh_timer > 0.0 and _has_claimed_cover and not player_moved_far:
		return
	_cover_refresh_timer = randf_range(COVER_REFRESH_INTERVAL * 0.85, COVER_REFRESH_INTERVAL * 1.25)

	var excl_id: int = _blocked_cover_ignore_id
	_blocked_cover_ignore_id = -1
	var res: Dictionary = _query_tactical_cover(anchor, threat_pos, 24.0, true, excl_id, true)
	if bool(res.get("found", false)):
		var new_cov_pos: Vector3 = res["pos"] as Vector3
		var moved_new_slot: bool = (not _has_claimed_cover) or (_flat_distance(_claimed_cover_pos, new_cov_pos) > 1.0)
		_apply_claimed_cover(res)
		if moved_new_slot and _has_active_firefight() and _flat_distance(global_position, new_cov_pos) >= 4.5:
			var to_threat_v: Vector3 = Vector3(threat_pos.x - global_position.x, 0.0, threat_pos.z - global_position.z)
			if to_threat_v.length_squared() > 16.0:
				var fwd_t: Vector3 = to_threat_v.normalized()
				var right_t: Vector3 = Vector3(-fwd_t.z, 0.0, fwd_t.x)
				var move_v: Vector3 = Vector3(new_cov_pos.x - global_position.x, 0.0, new_cov_pos.z - global_position.z)
				if absf(move_v.dot(right_t)) > maxf(absf(move_v.dot(fwd_t)) * 0.85, 3.2):
					_flank_maneuvers_count += 1
					_emit_battle_chatter("flanking")
	else:
		_release_claimed_cover()
		_claimed_cover_pos = anchor
		_cover_is_crouch = false


func _query_tactical_cover(
	anchor: Vector3,
	threat_pos: Vector3,
	search_radius: float,
	release_on_miss: bool = true,
	ignore_id: int = -1,
	commit_claim: bool = true
) -> Dictionary:
	# 1. Preferred: query LevelBuilder tactical cover graph (trees, boulders, trenches, sandbags, walls)
	var lb: Node = _resolve_level_builder()
	if lb != null and lb.has_method("find_best_cover_near"):
		var raw: Variant = _call_level_builder_cover(lb, anchor, threat_pos, search_radius, ignore_id, commit_claim)
		var parsed: Dictionary = _parse_cover_result(raw, anchor)
		if bool(parsed.get("found", false)):
			parsed["from_lb"] = true
			return parsed
		# Release prior LevelBuilder claim when graph query returns empty before falling back
		if release_on_miss:
			_release_claimed_cover()

	# 2. Fallback: physical obstacle cover probe around anchor (ensures cover-seeking even in standalone arenas)
	return _find_fallback_cover_near(anchor, threat_pos, minf(search_radius, 18.0))


func _call_level_builder_cover(lb: Node, anchor: Vector3, threat_pos: Vector3, radius: float, ignore_id: int = -1, commit_claim: bool = true) -> Variant:
	if _cover_query_arity < 0:
		_cover_query_arity = 4
		var methods: Array[Dictionary] = lb.get_method_list()
		for m in methods:
			if str(m.get("name", "")) == "find_best_cover_near":
				var args_v: Variant = m.get("args", [])
				if args_v is Array:
					_cover_query_arity = (args_v as Array).size()
				break
	var claimer: String = _get_cover_claimer_id() if commit_claim else ""
	match _cover_query_arity:
		2:
			return lb.call("find_best_cover_near", anchor, threat_pos)
		3:
			return lb.call("find_best_cover_near", anchor, threat_pos, radius)
		4:
			return lb.call("find_best_cover_near", anchor, threat_pos, radius, claimer)
		_:
			return lb.call("find_best_cover_near", anchor, threat_pos, radius, claimer, ignore_id)


func _parse_cover_result(raw: Variant, anchor: Vector3) -> Dictionary:
	if raw is Vector3:
		var v: Vector3 = raw as Vector3
		if v.is_finite() and v != Vector3.ZERO and _flat_distance(v, anchor) <= 32.0:
			return {"found": true, "pos": v, "crouch": true, "id": -1, "normal": Vector3.ZERO, "cover_type": "", "height": 1.2}
		return {"found": false}
	if raw is Dictionary:
		var d: Dictionary = raw as Dictionary
		if d.is_empty():
			return {"found": false}
		if d.has("found") and not bool(d.get("found", false)):
			return {"found": false}
		var pos_v: Variant = d.get("pos", d.get("position", d.get("cover_pos", d.get("world_pos", null))))
		if pos_v is Vector3:
			var p3: Vector3 = pos_v as Vector3
			if p3.is_finite():
				var is_cr: bool = bool(d.get("is_crouch", d.get("crouch", str(d.get("stance", "crouch")) != "stand")))
				var nrm_v: Variant = d.get("normal", Vector3.ZERO)
				var nrm: Vector3 = nrm_v as Vector3 if nrm_v is Vector3 else Vector3.ZERO
				return {
					"found": true,
					"pos": p3,
					"crouch": is_cr,
					"id": int(d.get("id", -1)),
					"normal": nrm,
					"cover_type": str(d.get("cover_type", "")),
					"height": float(d.get("height", 1.2)),
				}
	return {"found": false}


func _find_fallback_cover_near(anchor: Vector3, threat_pos: Vector3, radius: float) -> Dictionary:
	var world: World3D = get_world_3d()
	if world == null or world.direct_space_state == null:
		return {"found": false}
	var space: PhysicsDirectSpaceState3D = world.direct_space_state
	var player: Node3D = _resolve_player()

	var to_threat: Vector3 = threat_pos - anchor
	to_threat.y = 0.0
	var threat_dir: Vector3 = to_threat.normalized() if to_threat.length_squared() > 1.0 else Vector3.FORWARD

	var best_pos: Vector3 = anchor
	var best_score: float = -9999.0
	var best_has_cover: bool = false

	# Probe 8 tactical offsets around anchor looking for physical chest-high cover toward threat
	var probe_r: float = clampf(radius * 0.45, 3.5, 9.0)
	for i in range(8):
		var ang: float = (float(i) / 8.0) * TAU
		var cand: Vector3 = anchor + Vector3(cos(ang) * probe_r, 0.0, sin(ang) * probe_r)
		cand.y = global_position.y

		var score: float = 10.0 - _flat_distance(cand, anchor) * 0.25
		# Keep respectful spacing from player and squadmates
		if is_instance_valid(player):
			var dp: float = _flat_distance(cand, player.global_position)
			if dp < min_player_space_m:
				score -= (min_player_space_m - dp) * 4.5
		if _is_near_other_squadmate(cand, 4.5):
			score -= 12.0

		# Check for solid cover 1.0m..3.4m in front of candidate toward threat
		var low_from: Vector3 = cand + Vector3(0.0, 0.82, 0.0)
		var low_to: Vector3 = low_from + threat_dir * 3.4
		var q_low: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			low_from,
			low_to,
			GameConstants.LAYER_WORLD_STATIC | GameConstants.LAYER_DESTRUCTIBLE
		)
		q_low.exclude = [get_rid()]
		var low_hit: Dictionary = space.intersect_ray(q_low)
		var has_physical_cover: bool = false
		if not low_hit.is_empty():
			var hp: Vector3 = low_hit.get("position", low_to) as Vector3
			var cover_dist: float = hp.distance_to(low_from)
			if cover_dist >= 0.75 and cover_dist <= 3.2:
				score += 18.0
				has_physical_cover = true
				# Bonus if we can still shoot over/around it cleanly
				var high_from: Vector3 = cand + Vector3(0.0, 1.52, 0.0)
				var q_high: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
					high_from,
					high_from + threat_dir * 6.0,
					GameConstants.LAYER_WORLD_STATIC | GameConstants.LAYER_DESTRUCTIBLE
				)
				q_high.exclude = [get_rid()]
				if space.intersect_ray(q_high).is_empty():
					score += 9.0

		if score > best_score:
			best_score = score
			best_pos = cand
			best_has_cover = has_physical_cover

	return {"found": best_has_cover, "pos": best_pos, "crouch": best_has_cover, "id": -1, "normal": Vector3.ZERO, "cover_type": "fallback", "height": 1.15, "from_lb": false}


func _is_other_squadmate_overwatching() -> bool:
	var tree: SceneTree = get_tree()
	if tree == null:
		return false
	for sn in tree.get_nodes_in_group("squad"):
		if sn == self or not is_instance_valid(sn):
			continue
		if sn.has_method("is_bounding") and bool(sn.call("is_bounding")):
			continue
		if sn.has_method("is_anchored_in_cover") and bool(sn.call("is_anchored_in_cover")):
			return true
		if sn.has_method("is_providing_overwatch") and bool(sn.call("is_providing_overwatch")):
			return true
	return false


func _is_near_other_squadmate(pos: Vector3, min_dist: float) -> bool:
	var tree: SceneTree = get_tree()
	if tree == null:
		return false
	for sn in tree.get_nodes_in_group("squad"):
		if sn == self or not (sn is Node3D) or not is_instance_valid(sn):
			continue
		var s3d: Node3D = sn as Node3D
		if _flat_distance(pos, s3d.global_position) < min_dist:
			return true
		if sn.has_method("get_claimed_cover_pos"):
			var cpos: Variant = sn.call("get_claimed_cover_pos")
			if cpos is Vector3 and (cpos as Vector3) != Vector3.ZERO and _flat_distance(pos, cpos as Vector3) < min_dist:
				return true
	return false


func _has_active_firefight() -> bool:
	if is_instance_valid(_target_enemy) and _target_enemy_visible:
		return true
	if _suppress_timer > 0.0 or _suppression_level >= 0.25:
		return true
	var tree: SceneTree = get_tree()
	if tree == null:
		return false
	for en in tree.get_nodes_in_group("enemy"):
		if en is Node3D and is_instance_valid(en) and _is_hostile_alive(en as Node3D):
			if global_position.distance_squared_to((en as Node3D).global_position) <= 62.0 * 62.0:
				return true
	return false


func _resolve_threat_pos(fallback_anchor: Vector3) -> Vector3:
	if is_instance_valid(_target_enemy) and _is_hostile_alive(_target_enemy):
		return _target_enemy.global_position
	if _ping_active and _ping_kind == "enemy":
		return _ping_pos
	if _has_last_threat_pos:
		return _last_threat_pos
	if _has_objective_pos:
		return _active_objective_pos
	return fallback_anchor + Vector3(0.0, 0.0, -24.0)


func _move_toward_point(dest: Vector3, speed: float, delta: float, apply_separation: bool) -> void:
	var to_dest: Vector3 = dest - global_position
	to_dest.y = 0.0
	var dir: Vector3 = to_dest.normalized() if to_dest.length_squared() > 0.001 else Vector3.ZERO

	if apply_separation:
		dir = (dir + _compute_separation_vector()).normalized()

	# Obstacle avoidance tangent steer so squadmates slide cleanly around trees & cover
	if dir.length_squared() > 0.01:
		var world: World3D = get_world_3d()
		if world != null and world.direct_space_state != null:
			var probe_from: Vector3 = global_position + Vector3(0.0, 0.75, 0.0)
			var probe_q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				probe_from,
				probe_from + dir * 1.25,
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
	return player.global_position + p_right * formation_offset.x - p_fwd * formation_offset.z


func _member_spread_offset(radius: float) -> Vector3:
	match role:
		GameConstants.ROLE_SUPPORT:
			return Vector3(radius, 0.0, 1.2)
		GameConstants.ROLE_ENGINEER_MEDIC:
			return Vector3(0.4, 0.0, radius)
		_:
			return Vector3(-radius, 0.0, 0.8)


func _compute_separation_vector() -> Vector3:
	var push: Vector3 = Vector3.ZERO
	var player: Node3D = _resolve_player()
	if is_instance_valid(player) and not _is_reviving_player:
		var away_p: Vector3 = global_position - player.global_position
		away_p.y = 0.0
		var dp: float = away_p.length()
		var player_pad: float = 4.6 if current_order == GameConstants.SquadOrder.AUTONOMOUS else 2.2
		if dp > 0.001 and dp < player_pad:
			push += (away_p / dp) * ((player_pad - dp) * 0.85)

	var tree: SceneTree = get_tree()
	if tree != null:
		for sn in tree.get_nodes_in_group("squad"):
			if sn == self or not (sn is Node3D) or not is_instance_valid(sn):
				continue
			var s3d: Node3D = sn as Node3D
			var away_s: Vector3 = global_position - s3d.global_position
			away_s.y = 0.0
			var ds: float = away_s.length()
			if ds > 0.001 and ds < 2.6:
				push += (away_s / ds) * ((2.6 - ds) * 1.15)
	return push


# --- Autonomous Combat, Physical Ballistics & Suppression ---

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
	var max_range: float = maxf(engage_range, ENGAGE_RANGE_RPD if weapon_id == GameConstants.WEAPON_RPD else ENGAGE_RANGE_DEFAULT)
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
		if _ping_active and _ping_kind == "enemy":
			if is_instance_valid(_ping_target_node) and _ping_target_node == c3d:
				score *= 0.35
			else:
				score += c3d.global_position.distance_to(_ping_pos) * 0.45
		elif current_order == GameConstants.SquadOrder.SUPPRESS or current_order == GameConstants.SquadOrder.ADVANCE:
			score += c3d.global_position.distance_to(_order_target_pos) * 0.35
		if role == GameConstants.ROLE_ENGINEER_MEDIC and c3d.is_in_group("vehicle"):
			score *= 0.50
		if score < best_score:
			best_score = score
			best_enemy = c3d

	_target_enemy = best_enemy
	_target_enemy_visible = is_instance_valid(best_enemy)
	if _target_enemy_visible:
		_last_threat_pos = best_enemy.global_position
		_has_last_threat_pos = true

	if _target_enemy_visible and prev_target == null:
		var spot_radio_sent: bool = false
		if _spot_radio_cooldown <= 0.0:
			spot_radio_sent = _send_radio_line("enemy_spotted", "Phát hiện địch phía trước! Chuẩn bị nổ súng!", 3.6, 1)
			if spot_radio_sent:
				_spot_radio_cooldown = SPOT_RADIO_COOLDOWN
		if not spot_radio_sent:
			_emit_battle_chatter("enemy_spotted")


func _process_autonomous_combat(delta: float) -> void:
	# Strict no run-and-gun & full suppression duck hold-fire rule
	var h_spd: float = Vector2(velocity.x, velocity.z).length()
	if (
		_reload_timer > 0.0
		or _suppressed_duck_timer > 0.0
		or _evade_timer > 0.0
		or _is_sprinting
		or _is_bounding
		or _is_bounding_active
		or h_spd > MAX_FIRE_MOVE_SPEED
	):
		_burst_shots_left = 0
		_peek_active = false
		_peek_fired_any = false
		return

	var ping_suppress: bool = (
		_ping_active
		and _ping_kind == "enemy"
		and _suppress_timer > 0.0
		and (role == GameConstants.ROLE_SUPPORT or weapon_id == GameConstants.WEAPON_RPD or _target_enemy_visible)
	)
	var order_suppress: bool = (
		current_order == GameConstants.SquadOrder.SUPPRESS
		and _suppress_timer > 0.0
		and (role == GameConstants.ROLE_SUPPORT or weapon_id == GameConstants.WEAPON_RPD or _target_enemy_visible)
	)
	var doing_suppress_fire: bool = ping_suppress or order_suppress
	var suppress_coord: Vector3 = _ping_pos if ping_suppress else _order_target_pos

	if doing_suppress_fire:
		_suppress_pulse_timer -= delta
		if _suppress_pulse_timer <= 0.0:
			_suppress_pulse_timer = 0.65
			var sup_amt: float = 0.45 if (role == GameConstants.ROLE_SUPPORT or weapon_id == GameConstants.WEAPON_RPD) else 0.25
			_apply_area_suppression(suppress_coord, 11.0, sup_amt)

	var has_combat_target: bool = is_instance_valid(_target_enemy) and _target_enemy_visible and _is_hostile_alive(_target_enemy)
	if not has_combat_target and not doing_suppress_fire:
		_burst_shots_left = 0
		_peek_active = false
		_peek_fired_any = false
		return

	# Engineer DUNG-33 launches autonomous B41 rocket against hostile armored vehicles (or pinged armor/bunkers)
	if role == GameConstants.ROLE_ENGINEER_MEDIC and _b41_cooldown <= 0.0:
		if has_combat_target and _target_enemy.is_in_group("vehicle"):
			var dist_v: float = global_position.distance_to(_target_enemy.global_position)
			if dist_v >= 8.0 and dist_v <= 80.0:
				_launch_b41_at(_target_enemy.global_position + Vector3(0.0, 1.1, 0.0), _target_enemy)
				_b41_cooldown = B41_ORDER_COOLDOWN
				return

	# Explicit duck -> peek -> burst -> duck cycle when anchored in cover
	var settled_in_cover: bool = _has_claimed_cover and _flat_distance(global_position, _claimed_cover_pos) <= 1.75
	if settled_in_cover:
		if not _peek_active:
			_is_crouching = true
			_peek_timer -= delta
			if _peek_timer <= 0.0:
				_peek_active = true
				_peek_timer = randf_range(1.1, 1.9)
				_peek_fired_any = false
				_burst_pause_timer = 0.0
				_burst_shots_left = randi_range(4, 6) if weapon_id == GameConstants.WEAPON_RPD else randi_range(2, 4)
				_shot_timer = 0.14
				_is_crouching = false
				if (role == GameConstants.ROLE_SUPPORT or weapon_id == GameConstants.WEAPON_RPD) and (doing_suppress_fire or _is_overwatch_firing):
					_emit_battle_chatter("suppressing")
			return
		else:
			_is_crouching = false
			_peek_timer -= delta
			if _peek_timer <= 0.0 or _blocked_shot_streak >= 3:
				if _blocked_shot_streak >= 3:
					_blocked_cover_ignore_id = _claimed_cover_id
					_cover_hold_timer = 0.0
					_cover_refresh_timer = 0.0
					_blocked_shot_streak = 0
				_peek_active = false
				_peek_fired_any = false
				_burst_shots_left = 0
				_peek_timer = randf_range(1.2, 2.2)
				_is_crouching = true
				return

	if _burst_pause_timer > 0.0:
		_burst_pause_timer -= delta
		return

	if _burst_shots_left <= 0:
		if weapon_id == GameConstants.WEAPON_RPD:
			_burst_shots_left = randi_range(4, 6)
		else:
			_burst_shots_left = randi_range(2, 4)
		_shot_timer = 0.0
		if (role == GameConstants.ROLE_SUPPORT or weapon_id == GameConstants.WEAPON_RPD) and (doing_suppress_fire or _is_overwatch_firing):
			_emit_battle_chatter("suppressing")

	_shot_timer -= delta
	if _shot_timer <= 0.0:
		var aim_pos: Vector3 = suppress_coord + Vector3(0.0, 1.0, 0.0)
		var target_ref: Node3D = null
		if has_combat_target:
			target_ref = _target_enemy
			aim_pos = _target_enemy.global_position + Vector3(0.0, 1.15, 0.0)

		var fired: bool = _fire_support_round(aim_pos, target_ref, doing_suppress_fire or _is_overwatch_firing)
		if fired:
			_burst_shots_left -= 1
			if settled_in_cover:
				_peek_fired_any = true
			if weapon_id == GameConstants.WEAPON_RPD:
				_shot_timer = 0.105
			elif weapon_id == GameConstants.WEAPON_B41:
				_shot_timer = 0.20
			else:
				_shot_timer = 0.135

			if _burst_shots_left <= 0:
				if settled_in_cover:
					_peek_active = false
					_peek_fired_any = false
					_peek_timer = randf_range(1.2, 2.2)
					_is_crouching = true
				else:
					if weapon_id == GameConstants.WEAPON_RPD:
						_burst_pause_timer = 0.55 if doing_suppress_fire else 0.85
					else:
						_burst_pause_timer = 0.72 if doing_suppress_fire else 1.05
		else:
			_shot_timer = 0.22


func _fire_support_round(aim_pos: Vector3, target_node: Node3D, is_suppressing: bool) -> bool:
	var h_spd: float = Vector2(velocity.x, velocity.z).length()
	if (
		_reload_timer > 0.0
		or _suppressed_duck_timer > 0.0
		or _evade_timer > 0.0
		or _is_sprinting
		or _is_bounding
		or _is_bounding_active
		or h_spd > MAX_FIRE_MOVE_SPEED
	):
		return false

	var fire_wid: String = primary_rifle_id if weapon_id == GameConstants.WEAPON_B41 else weapon_id
	if fire_wid == "":
		fire_wid = GameConstants.WEAPON_AKM
	if weapon_id == GameConstants.WEAPON_B41 and _loaded_weapon_id != fire_wid:
		_b41_visual_timer = 0.0
		_sync_mounted_weapon_visual()

	var muzzle: Vector3 = get_muzzle_world_pos()
	var to_target: Vector3 = aim_pos - muzzle
	if to_target.length_squared() < 0.01:
		return false
	var base_dir: Vector3 = to_target.normalized()

	# Muzzle-clearance raycast: never splash rounds into own sandbag/wall!
	var world: World3D = get_world_3d()
	if world != null and world.direct_space_state != null:
		var check_dist: float = minf(MUZZLE_CLEARANCE_DIST, maxf(to_target.length() - 0.15, 0.12))
		var clear_mask: int = GameConstants.LAYER_WORLD_STATIC | GameConstants.LAYER_DESTRUCTIBLE
		var cq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(muzzle, muzzle + base_dir * check_dist, clear_mask)
		cq.exclude = [get_rid()]
		if not world.direct_space_state.intersect_ray(cq).is_empty():
			var raised_muzzle: Vector3 = muzzle + Vector3(0.0, MUZZLE_PEEK_RAISE_Y, 0.0)
			var raised_to: Vector3 = aim_pos - raised_muzzle
			var raised_dir: Vector3 = raised_to.normalized() if raised_to.length_squared() > 0.001 else base_dir
			var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(raised_muzzle, raised_muzzle + raised_dir * check_dist, clear_mask)
			rq.exclude = [get_rid()]
			if not world.direct_space_state.intersect_ray(rq).is_empty():
				_blocked_shot_streak += 1
				return false
			muzzle = raised_muzzle
			base_dir = raised_dir
			_is_crouching = false
			_force_stand_peek_timer = 0.55
	_blocked_shot_streak = 0

	var spread_deg: float = 1.6 if _is_crouching else 2.5
	if is_suppressing:
		spread_deg += 1.4
	var spread_rad: float = deg_to_rad(spread_deg)
	var right_v: Vector3 = base_dir.cross(Vector3.UP)
	right_v = right_v.normalized() if right_v.length_squared() > 0.001 else Vector3.RIGHT
	var up_v: Vector3 = right_v.cross(base_dir).normalized()
	var rand_ang: float = randf() * TAU
	var rand_r: float = sqrt(randf()) * spread_rad
	var shot_dir: Vector3 = (base_dir + right_v * (cos(rand_ang) * rand_r) + up_v * (sin(rand_ang) * rand_r)).normalized()

	var weapon_disp: String = "RPD 7.62mm" if fire_wid == GameConstants.WEAPON_RPD else "AKM 7.62mm"

	_shot_counter += 1
	var is_tracer: bool = (_shot_counter % 4 == 0) or is_suppressing
	_fire_anim_timer = 0.26
	if is_instance_valid(rig_animator):
		rig_animator.apply_recoil_kick(0.055)
		rig_animator.play_state("aim_fire", 0.06, true)

	_mag_ammo -= 1
	if _mag_ammo <= 0:
		_reload_timer = RELOAD_DURATION
		_burst_shots_left = 0
		_emit_battle_chatter("reloading")

	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("weapon_fired", "squad_" + fire_wid, muzzle, shot_dir, false)
	var au: Node = _audio()
	if au != null and au.has_method("play_weapon_shot"):
		au.call("play_weapon_shot", fire_wid, muzzle, false, true)

	var dmg: float = 15.0 if fire_wid == GameConstants.WEAPON_AKM else 13.5
	var bullet_speed: float = 280.0 if fire_wid == GameConstants.WEAPON_RPD else 260.0
	var sup_hit: float = 0.42 if (is_suppressing and (role == GameConstants.ROLE_SUPPORT or weapon_id == GameConstants.WEAPON_RPD)) else 0.22

	# Preferred: fire real physical ballistic bullet via ProjectileBallistics.spawn_bullet
	var ballistics: ProjectileBallistics = _resolve_ballistics()
	if ballistics != null and ballistics.has_method("spawn_bullet"):
		var pen_power: float = 1.25 if fire_wid == GameConstants.WEAPON_RPD else 1.0
		ballistics.call(
			"spawn_bullet",
			muzzle,
			shot_dir,
			bullet_speed,
			dmg,
			2.0,
			self,
			GameConstants.FACTION_VN,
			fire_wid,
			weapon_disp,
			is_tracer,
			false,
			muzzle,
			pen_power,
			220.0
		)
		return true

	# Clean fallback when ProjectileBallistics.spawn_bullet is unavailable
	var hit_chance: float = 0.64 if _is_crouching else 0.50
	if fire_wid == GameConstants.WEAPON_RPD:
		hit_chance = 0.58 if _is_crouching else 0.46
	if is_suppressing:
		hit_chance *= 0.85

	if is_instance_valid(target_node) and _is_hostile_alive(target_node):
		if target_node.has_method("add_suppression"):
			target_node.call("add_suppression", sup_hit)
		if randf() <= hit_chance and _has_los_to_target(target_node):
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
					if _kill_radio_cooldown <= 0.0:
						if _send_radio_line("enemy_killed", "Hạ gọn một mục tiêu! Tiếp tục tiến công!", 3.2, 1):
							_kill_radio_cooldown = KILL_RADIO_COOLDOWN
					if eb != null:
						eb.emit_signal("kill_feed_entry", callsign, comp.display_name, weapon_disp, false)
	return true


func _release_claimed_cover() -> void:
	_has_claimed_cover = false
	_claimed_cover_id = -1
	_claimed_cover_normal = Vector3.ZERO
	_claimed_cover_type = ""
	_claimed_cover_height = 1.2
	_claimed_cover_from_lb = false
	_was_in_cover = false
	_cover_hold_timer = 0.0
	var lb: Node = _resolve_level_builder()
	if lb != null and lb.has_method("release_cover_claim"):
		lb.call("release_cover_claim", _get_cover_claimer_id())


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
		if not _send_radio_line("resupply_ammo", "Bắt lấy băng đạn này QUAN-31! NAM-32 tiếp đạn đây!", 4.0, 2):
			_emit_battle_chatter("resupply")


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

func _launch_smoke_at(target_pos: Vector3, emit_chatter: bool = true) -> void:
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
	_fire_anim_timer = 0.25
	if emit_chatter:
		_emit_battle_chatter("grenade_out")


func _launch_b41_at(aim_pos: Vector3, _target_node: Node, emit_chatter: bool = true) -> void:
	var ballistics: ProjectileBallistics = _resolve_ballistics()
	if ballistics == null:
		return

	var shoulder_origin: Vector3 = get_muzzle_world_pos()
	if shoulder_origin.distance_to(global_position) > 2.6:
		shoulder_origin = global_position + Vector3(0.0, 1.42, 0.0) - global_transform.basis.z.normalized() * 0.55
	if weapon_id == GameConstants.WEAPON_B41:
		_b41_visual_timer = B41_VISUAL_HOLD_SEC
		_sync_mounted_weapon_visual()
	# Plant feet cleanly before launching B41 (prevents sprinting rocket launches on player orders)
	velocity.x = 0.0
	velocity.z = 0.0
	_is_sprinting = false
	_is_bounding = false
	_is_bounding_active = false
	_is_crouching = false
	_force_stand_peek_timer = 0.80
	var to_target: Vector3 = aim_pos - shoulder_origin
	if to_target.length_squared() < 0.01:
		to_target = -global_transform.basis.z
	var aim_dir: Vector3 = to_target.normalized()

	var flat_aim: Vector3 = Vector3(aim_dir.x, 0.0, aim_dir.z)
	if flat_aim.length_squared() > 0.001:
		rotation.y = atan2(-flat_aim.x, -flat_aim.z)

	var launch_origin: Vector3 = shoulder_origin + aim_dir * 0.45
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
	_fire_anim_timer = 0.36
	if is_instance_valid(rig_animator):
		rig_animator.apply_recoil_kick(0.11)
		rig_animator.play_state("aim_fire", 0.06, true)
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("weapon_fired", "squad_" + GameConstants.WEAPON_B41, launch_origin, aim_dir, false)
	var au: Node = _audio()
	if au != null and au.has_method("play_weapon_shot"):
		au.call("play_weapon_shot", GameConstants.WEAPON_B41, launch_origin, false, true)
	if emit_chatter:
		_emit_battle_chatter("b41_fire")


func _process_cinematic_act(delta: float) -> void:
	_burst_shots_left = 0
	_is_overwatch_firing = false
	_is_bounding = false
	_is_bounding_active = false
	_peek_active = false

	if not _cinematic_act_arrived:
		var flat_dist: float = _flat_distance(global_position, _cinematic_act_target_pos)
		if flat_dist > 0.75:
			_is_crouching = false
			_is_sprinting = flat_dist > 3.5
			_move_toward_point(_cinematic_act_target_pos, SPRINT_SPEED if _is_sprinting else WALK_SPEED, delta, false)
			var mv: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
			if mv.length_squared() > 0.04:
				_rotate_toward_dir(mv.normalized(), delta)
			return
		_cinematic_act_arrived = true
		velocity = Vector3.ZERO

	_is_sprinting = false
	_is_crouching = (_cinematic_act_clip == "treat_wounded_kneel" or _cinematic_act_clip == "sit_truck_ride")
	if _cinematic_act_clip == "sit_truck_ride":
		global_position = _cinematic_act_target_pos
		velocity = Vector3.ZERO
	else:
		_brake_horizontal(delta)
	rotation.y = lerp_angle(rotation.y, _cinematic_act_yaw_rad, minf(delta * TURN_SPEED, 1.0))


# --- Skeletal Animation Driver ---

func _rig_has_clip(ap: AnimationPlayer, clip_name: String) -> bool:
	if ap == null or clip_name.is_empty():
		return false
	if ap.has_animation(StringName(clip_name)):
		return true
	for raw_n in ap.get_animation_list():
		if raw_n == clip_name or raw_n.ends_with("/" + clip_name):
			return true
	return false


func _update_skeletal_animation() -> void:
	if not is_instance_valid(rig_animator):
		return

	if is_dead:
		if not rig_animator.is_dead_locked():
			_play_death_clip()
		return

	if is_downed:
		rig_animator.play_state("downed_idle", 0.14)
		return

	if _cinematic_act_active:
		var act_speed: float = Vector2(velocity.x, velocity.z).length()
		if not _cinematic_act_arrived and act_speed > 0.35:
			rig_animator.play_state("run_combat" if (_is_sprinting or act_speed > 4.0) else "walk_tactical", 0.14)
			return
		var play_clip: String = _cinematic_act_clip
		var ap: AnimationPlayer = rig_animator.get_animation_player()
		if play_clip != "" and (ap == null or not _rig_has_clip(ap, play_clip)):
			if play_clip == "treat_wounded_kneel" or play_clip == "sit_truck_ride":
				play_clip = "crouch_idle"
			else:
				play_clip = "idle_ready"
		rig_animator.play_state(play_clip, 0.14)
		return

	if _hit_flinch_timer > 0.0:
		rig_animator.play_state("hit_flinch", 0.06)
		return

	if _reload_timer > 0.0:
		rig_animator.play_state("reload", 0.14)
		return

	if _suppressed_duck_timer > 0.0:
		rig_animator.play_state("suppressed_duck", 0.12)
		return

	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	if _fire_anim_timer > 0.0 and horiz_speed < 3.6:
		rig_animator.play_state("aim_fire", 0.08)
		return

	if horiz_speed > 0.35:
		if _is_crouching:
			rig_animator.play_state("crouch_walk", 0.14)
		elif _is_sprinting or horiz_speed > 4.2:
			rig_animator.play_state("run_combat", 0.14)
		else:
			rig_animator.play_state("walk_tactical", 0.16)
		return

	if _is_crouching:
		rig_animator.play_state("crouch_idle", 0.16)
	elif _peek_active or (is_instance_valid(_target_enemy) and _target_enemy_visible) or _is_overwatch_firing:
		rig_animator.play_state("aim_fire", 0.14)
	else:
		rig_animator.play_state("idle_ready", 0.18)


# --- Line of Sight & Helper Queries ---

func _has_los_to_target(target: Node3D) -> bool:
	var world: World3D = get_world_3d()
	if world == null or world.direct_space_state == null:
		return true

	var from_pos: Vector3 = get_head_world_pos()
	if _has_claimed_cover and _flat_distance(global_position, _claimed_cover_pos) <= 1.85:
		from_pos.y = maxf(from_pos.y, global_position.y + 1.54)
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
	return base - node.global_position.distance_to(player_pos) * 0.08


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


func _resolve_level_builder() -> Node:
	if is_instance_valid(_level_builder_ref):
		return _level_builder_ref
	if not is_inside_tree():
		return null
	var tree: SceneTree = get_tree()
	if tree != null:
		var lbs: Array[Node] = tree.get_nodes_in_group("level_builder")
		for lb in lbs:
			if is_instance_valid(lb):
				_level_builder_ref = lb
				_cover_query_arity = -1
				return _level_builder_ref
	var cur: Node = get_parent()
	var depth: int = 0
	while cur != null and depth < 4:
		var sibling: Node = cur.get_node_or_null("LevelBuilder")
		if is_instance_valid(sibling):
			_level_builder_ref = sibling
			_cover_query_arity = -1
			return _level_builder_ref
		if cur.has_method("get_level_builder"):
			var got_lb: Variant = cur.call("get_level_builder")
			if got_lb is Node and is_instance_valid(got_lb as Node):
				_level_builder_ref = got_lb as Node
				_cover_query_arity = -1
				return _level_builder_ref
		cur = cur.get_parent()
		depth += 1
	return null


func _resolve_mission_director() -> Node:
	if is_instance_valid(_mission_director_ref):
		return _mission_director_ref
	if not is_inside_tree():
		return null
	var tree: SceneTree = get_tree()
	if tree != null:
		var mds: Array[Node] = tree.get_nodes_in_group("mission_director")
		for md in mds:
			if is_instance_valid(md):
				_mission_director_ref = md
				return _mission_director_ref
	return null


func _sync_initial_objective() -> void:
	_refresh_objective_from_director()


func _refresh_objective_from_director() -> void:
	var md: Node = _resolve_mission_director()
	if md == null or not md.has_method("get_active_objective"):
		return
	var raw: Variant = md.call("get_active_objective")
	if raw is Dictionary:
		var d: Dictionary = raw as Dictionary
		if d.has("world_pos") and d["world_pos"] is Vector3:
			var wp: Vector3 = d["world_pos"] as Vector3
			if wp.is_finite() and not bool(d.get("is_completed", false)):
				_active_objective_pos = wp
				_has_objective_pos = true


func _ensure_spawn_clear_of_crates() -> void:
	_spawn_clearance_checked = true
	if not is_inside_tree():
		return
	var tree: SceneTree = get_tree()
	var lb: Node = _resolve_level_builder()
	if tree != null:
		for crate_n in tree.get_nodes_in_group("ammo_crate"):
			if not (crate_n is Node3D) or not is_instance_valid(crate_n):
				continue
			var cpos: Vector3 = (crate_n as Node3D).global_position
			var diff: Vector3 = Vector3(global_position.x - cpos.x, 0.0, global_position.z - cpos.z)
			var d: float = diff.length()
			if d < 1.35:
				var push_dir: Vector3 = diff / d if d > 0.05 else Vector3(0.85, 0.0, 0.52).normalized()
				var nx: float = cpos.x + push_dir.x * 1.48
				var nz: float = cpos.z + push_dir.z * 1.48
				var ny: float = global_position.y
				if lb != null and lb.has_method("get_terrain_height"):
					ny = float(lb.call("get_terrain_height", nx, nz)) + 0.12
				global_position = Vector3(nx, ny, nz)

	var world: World3D = get_world_3d()
	if world == null or world.direct_space_state == null:
		return
	var space: PhysicsDirectSpaceState3D = world.direct_space_state
	var sph: SphereShape3D = SphereShape3D.new()
	sph.radius = 0.40
	var sq: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	sq.shape = sph
	sq.collision_mask = GameConstants.LAYER_WORLD_STATIC | GameConstants.LAYER_DESTRUCTIBLE
	sq.exclude = [get_rid()]
	sq.transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0.0, 0.56, 0.0))
	if space.intersect_shape(sq, 1).is_empty():
		return
	for rad in [1.25, 1.85]:
		for i in range(8):
			var ang: float = (float(i) / 8.0) * TAU
			var cx: float = global_position.x + cos(ang) * float(rad)
			var cz: float = global_position.z + sin(ang) * float(rad)
			var cy: float = global_position.y
			if lb != null and lb.has_method("get_terrain_height"):
				cy = float(lb.call("get_terrain_height", cx, cz)) + 0.12
			sq.transform = Transform3D(Basis.IDENTITY, Vector3(cx, cy + 0.56, cz))
			if space.intersect_shape(sq, 1).is_empty():
				global_position = Vector3(cx, cy, cz)
				return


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


func _emit_battle_chatter(category: String) -> void:
	if category == "" or is_dead:
		return
	var high_priority: bool = (
		category == "downed"
		or category == "b41_fire"
		or category == "reviving"
	)
	if not high_priority and _chatter_cooldown_timer > 0.0:
		return
	var eb: Node = _eb()
	if eb == null or not eb.has_signal("squad_battle_chatter"):
		return
	_chatter_cooldown_timer = BATTLE_CHATTER_COOLDOWN
	var emit_pos: Vector3 = global_position if is_inside_tree() else position
	eb.emit_signal("squad_battle_chatter", category, callsign, emit_pos)


func _send_radio_line(category: String, fallback_text: String, duration: float = 3.8, priority: int = 1) -> bool:
	var eb: Node = _eb()
	if eb == null or not eb.has_signal("radio_message"):
		return false
	var text: String = fallback_text
	var cat: Node = _catalog()
	if cat != null and cat.has_method("get_radio_line"):
		var line_var: Variant = cat.call("get_radio_line", category, fallback_text)
		var line_str: String = str(line_var)
		if line_str != "":
			text = line_str
	eb.emit_signal("radio_message", full_name, callsign, text, duration, priority)
	_chatter_cooldown_timer = maxf(_chatter_cooldown_timer, maxf(duration, 2.5))
	return true


# --- Signal Handlers ---

func _on_damageable_damaged(
	amount: float,
	_damage_type: int,
	_hit_zone: int,
	_world_pos: Vector3,
	attacker_pos: Vector3,
	_attacker_name: String,
	_weapon_name: String
) -> void:
	if is_alive():
		_hit_flinch_timer = 0.28
		_last_hit_origin = attacker_pos
		_has_hit_origin = true
		if is_instance_valid(rig_animator):
			if rig_animator.has_method("trigger_hit_flinch"):
				rig_animator.call("trigger_hit_flinch", attacker_pos, false)
			else:
				rig_animator.play_state("hit_flinch", 0.06, true)
		add_suppression(clampf(amount * 0.012, 0.14, 0.35))
		if amount >= 12.0 and is_instance_valid(damageable) and not damageable.is_dead and damageable.current_hp > 0.0:
			_emit_battle_chatter("taking_fire")
	_emit_status_now()


func _has_sibling_squad_flanking_side(cand_pos: Vector3, side_sign: float, radius: float = 6.0) -> bool:
	if not is_inside_tree():
		return false
	var tree: SceneTree = get_tree()
	if tree == null:
		return false
	var r_sq: float = radius * radius
	for sn in tree.get_nodes_in_group("squad"):
		if sn == self or not is_instance_valid(sn) or not (sn is Node3D):
			continue
		var sib_side: float = float(sn.call("get_active_flank_side")) if sn.has_method("get_active_flank_side") else 0.0
		if absf(sib_side) < 0.1:
			continue
		if absf(sib_side - side_sign) < 0.25:
			var s_cov: Variant = sn.call("get_claimed_cover_pos") if sn.has_method("get_claimed_cover_pos") else (sn as Node3D).global_position
			var check_p: Vector3 = s_cov as Vector3 if (s_cov is Vector3 and (s_cov as Vector3) != Vector3.ZERO) else (sn as Node3D).global_position
			var dx: float = check_p.x - cand_pos.x
			var dz: float = check_p.z - cand_pos.z
			if (dx * dx + dz * dz) <= r_sq:
				return true
	return false


func _compute_grenade_escape_target(grenade_pos: Vector3, safe_radius: float) -> Vector3:
	var away: Vector3 = Vector3(global_position.x - grenade_pos.x, 0.0, global_position.z - grenade_pos.z)
	var away_dir: Vector3 = away.normalized() if away.length_squared() > 0.01 else Vector3(-global_transform.basis.z.x, 0.0, -global_transform.basis.z.z).normalized()
	if away_dir.length_squared() < 0.01:
		away_dir = Vector3.BACK
	var safe_dist: float = safe_radius + 4.8

	var lb: Node = _resolve_level_builder()
	if lb != null and lb.has_method("find_best_cover_near") and lb.has_method("claim_cover_id"):
		var threat_ref: Vector3 = _resolve_threat_pos(grenade_pos)
		for ang_deg in [0.0, 35.0, -35.0]:
			var rdir: Vector3 = away_dir.rotated(Vector3.UP, deg_to_rad(float(ang_deg)))
			var anchor: Vector3 = grenade_pos + rdir * safe_dist
			var raw: Variant = _call_level_builder_cover(lb, anchor, threat_ref, 10.0, -1, false)
			var parsed: Dictionary = _parse_cover_result(raw, anchor)
			if bool(parsed.get("found", false)):
				var cpos: Vector3 = parsed["pos"] as Vector3
				var cid: int = int(parsed.get("id", -1))
				if _flat_distance(cpos, grenade_pos) >= safe_radius + 4.5 and not _is_near_other_squadmate(cpos, 3.0):
					if cid > 0 and bool(lb.call("claim_cover_id", cid, _get_cover_claimer_id())):
						parsed["from_lb"] = true
						_apply_claimed_cover(parsed)
						return cpos

	var world: World3D = get_world_3d()
	var space: PhysicsDirectSpaceState3D = world.direct_space_state if world != null else null
	var best_pt: Vector3 = grenade_pos + away_dir * safe_dist
	var best_clear: float = -1.0
	for ang_deg in [0.0, 35.0, -35.0, 75.0, -75.0]:
		var cand_dir: Vector3 = away_dir.rotated(Vector3.UP, deg_to_rad(float(ang_deg)))
		var cand: Vector3 = grenade_pos + cand_dir * safe_dist
		var cy: float = global_position.y
		if lb != null and lb.has_method("get_terrain_height"):
			cy = float(lb.call("get_terrain_height", cand.x, cand.z)) + 0.08
		cand.y = cy
		if space == null:
			best_pt = cand
			break
		var from_p: Vector3 = global_position + Vector3(0.0, 0.85, 0.0)
		var to_p: Vector3 = cand + Vector3(0.0, 0.85, 0.0)
		var pq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			from_p,
			to_p,
			GameConstants.LAYER_WORLD_STATIC | GameConstants.LAYER_DESTRUCTIBLE
		)
		pq.exclude = [get_rid()]
		var phit: Dictionary = space.intersect_ray(pq)
		if phit.is_empty():
			best_pt = cand
			break
		var hp: Vector3 = phit.get("position", cand) as Vector3
		var clr: float = _flat_distance(hp, grenade_pos)
		if clr > best_clear:
			best_clear = clr
			best_pt = Vector3(hp.x, cy, hp.z) - cand_dir * 0.9
	return best_pt


func _on_grenade_threat_active(
	grenade_id: int,
	world_pos: Vector3,
	blast_radius: float,
	faction: String,
	fuse_remaining: float
) -> void:
	if not is_alive() or not is_inside_tree() or _cinematic_act_active:
		return
	var safe_radius: float = maxf(blast_radius, 3.0)
	var is_hostile: bool = (faction != GameConstants.FACTION_VN)
	var trigger_dist: float = safe_radius + 3.2 if is_hostile else safe_radius + 2.6
	var dist_to_gren: float = _flat_distance(global_position, world_pos)
	if dist_to_gren > trigger_dist:
		return

	if _evade_grenade_id == grenade_id and _evade_timer > 0.0:
		_evade_grenade_pos = world_pos
		_evade_grenade_radius = safe_radius
		_evade_timer = maxf(_evade_timer, clampf(fuse_remaining + 0.6, 0.45, 3.2))
		if _flat_distance(_evade_target_pos, world_pos) < safe_radius + 3.8:
			_evade_target_pos = _compute_grenade_escape_target(world_pos, safe_radius)
		return

	if _evade_grenade_id >= 0 and _evade_timer > 0.0:
		if dist_to_gren >= _flat_distance(global_position, _evade_grenade_pos) - 0.5:
			return

	if _has_claimed_cover and _flat_distance(_claimed_cover_pos, world_pos) <= safe_radius + 2.8:
		_release_claimed_cover()

	_evade_grenade_id = grenade_id
	_evade_grenade_pos = world_pos
	_evade_grenade_radius = safe_radius
	_evade_target_pos = _compute_grenade_escape_target(world_pos, safe_radius)
	_evade_timer = clampf(fuse_remaining + 0.6, 0.55, 3.2)
	_is_bounding = false
	_is_bounding_active = false
	_peek_active = false
	_peek_fired_any = false
	_burst_shots_left = 0
	_grenade_evasions_count += 1
	_emit_battle_chatter("taking_fire")
	_emit_status_now()


func _on_grenade_threat_cleared(grenade_id: int) -> void:
	if grenade_id != _evade_grenade_id:
		return
	_evade_grenade_id = -1
	_evade_timer = 0.0
	_emit_status_now()


func _on_kill_feed_entry(killer_name: String, _victim_name: String, _weapon_name: String, _is_headshot: bool) -> void:
	if not is_alive():
		return
	if killer_name == callsign:
		_emit_battle_chatter("enemy_killed")


func _on_damageable_died(
	_attacker_name: String,
	_weapon_name: String,
	_is_headshot: bool,
	_world_pos: Vector3
) -> void:
	force_downed()


func _on_objective_updated(
	_objective_id: String,
	_title: String,
	_subtitle: String,
	world_pos: Vector3,
	_progress: float,
	is_completed: bool
) -> void:
	if not is_completed and world_pos.is_finite():
		_active_objective_pos = world_pos
		_has_objective_pos = true
		_cover_refresh_timer = 0.0


func _on_tactical_ping_issued(world_pos: Vector3, target_node: Node, ping_kind: String) -> void:
	if not is_alive() or _cinematic_act_active:
		return

	var kind_l: String = ping_kind.to_lower()
	if kind_l == "":
		kind_l = "move"

	_ping_active = true
	_ping_pos = world_pos
	_ping_target_node = target_node if is_instance_valid(target_node) else null
	_ping_kind = "enemy" if (kind_l == "enemy" or kind_l == "armor" or kind_l == "vehicle" or kind_l == "bunker" or kind_l == "target") else "move"
	_ping_timer = PING_ACTIVE_DURATION
	_cover_refresh_timer = 0.0
	_cover_hold_timer = 0.0
	_is_bounding_active = false
	_bound_travel_timer = 0.0

	if _ping_kind == "enemy":
		_last_threat_pos = world_pos
		_has_last_threat_pos = true
		var ping_enemy_radio_sent: bool = false
		if _ping_radio_cooldown <= 0.0 and _should_handle_specialist_order("nam_32", world_pos):
			ping_enemy_radio_sent = _send_radio_line("ping_enemy", "Nhận điểm chỉ thị địch! RPD chuyển hướng chế áp mục tiêu ngay!", 3.2, 2)
			if ping_enemy_radio_sent:
				_ping_radio_cooldown = PING_RADIO_COOLDOWN
		if role == GameConstants.ROLE_SUPPORT or weapon_id == GameConstants.WEAPON_RPD:
			_suppress_timer = 7.5
			_suppress_pulse_timer = 0.0
			_burst_pause_timer = 0.0
			if not ping_enemy_radio_sent:
				_emit_battle_chatter("suppressing")

		# Anti-Armor B41 fires rocket immediately on pinged enemy vehicle or bunker/destructible
		var is_hard_target: bool = (kind_l == "armor" or kind_l == "vehicle" or kind_l == "bunker")
		if is_instance_valid(_ping_target_node):
			if _ping_target_node.is_in_group("vehicle") or _ping_target_node.is_in_group("destructible"):
				is_hard_target = true
		if is_hard_target and _should_handle_specialist_order("dung_33", world_pos) and _b41_cooldown <= 0.0:
			var aim_pt: Vector3 = world_pos + Vector3(0.0, 1.0, 0.0)
			if is_instance_valid(_ping_target_node) and _ping_target_node is Node3D:
				aim_pt = (_ping_target_node as Node3D).global_position + Vector3(0.0, 1.1, 0.0)
			_launch_b41_at(aim_pt, _ping_target_node)
			_b41_cooldown = B41_ORDER_COOLDOWN
	else:
		_suppress_timer = 0.0
		if _should_handle_specialist_order("hung_30", world_pos):
			var ping_move_radio_sent: bool = false
			if _ping_radio_cooldown <= 0.0:
				ping_move_radio_sent = _send_radio_line("ping_move", "Rõ tọa độ cơ động! Tiểu đội bật lên chiếm vật che ngay!", 3.0, 2)
				if ping_move_radio_sent:
					_ping_radio_cooldown = PING_RADIO_COOLDOWN
			if not ping_move_radio_sent:
				_emit_battle_chatter("advancing")

	_emit_status_now()


func _on_tactical_ping_cleared() -> void:
	_ping_active = false
	_ping_target_node = null
	_ping_kind = ""
	_ping_timer = 0.0
	if current_order == GameConstants.SquadOrder.PING_TARGET:
		current_order = GameConstants.SquadOrder.AUTONOMOUS


func _on_squad_order_issued(order: int, target_pos: Vector3, target_node: Node) -> void:
	# Hostile Probe safe: downed or dead squadmate ignores all orders cleanly
	if not is_alive() or _cinematic_act_active:
		return

	current_order = order
	_order_target_pos = target_pos
	_order_target_node = target_node if is_instance_valid(target_node) else null
	_cover_refresh_timer = 0.0
	_cover_hold_timer = 0.0
	_is_bounding_active = false
	_bound_travel_timer = 0.0

	match order:
		GameConstants.SquadOrder.SMOKE:
			if _should_handle_specialist_order("hung_30", target_pos) and _smoke_cooldown <= 0.0:
				var smoke_radio_sent: bool = _send_radio_line("order_smoke", "Ném khói ngay! Che kín tầm nhìn ổ súng địch!", 3.6, 2)
				_launch_smoke_at(target_pos, not smoke_radio_sent)
				_smoke_cooldown = SMOKE_ORDER_COOLDOWN
		GameConstants.SquadOrder.BREACH_B41:
			var aim_pt: Vector3 = target_pos + Vector3(0.0, 0.9, 0.0)
			if is_instance_valid(_order_target_node) and _order_target_node is Node3D:
				aim_pt = (_order_target_node as Node3D).global_position + Vector3(0.0, 1.1, 0.0)
			if _should_handle_specialist_order("dung_33", aim_pt) and _b41_cooldown <= 0.0:
				var breach_radio_sent: bool = _send_radio_line("order_breach", "Tránh luồng phụt phía sau! B41 khai hỏa phá công sự địch!", 4.0, 2)
				_launch_b41_at(aim_pt, _order_target_node, not breach_radio_sent)
				_b41_cooldown = B41_ORDER_COOLDOWN
		GameConstants.SquadOrder.SUPPRESS:
			_suppress_timer = 7.5
			_suppress_pulse_timer = 0.0
			_burst_pause_timer = 0.0
			_shot_timer = 0.0
			var order_sup_radio_sent: bool = false
			if _should_handle_specialist_order("nam_32", target_pos):
				order_sup_radio_sent = _send_radio_line("order_suppress", "Để RPD lo! Đang trải hỏa lực chế áp ghìm đầu địch xuống!", 3.8, 2)
			if not order_sup_radio_sent and (role == GameConstants.ROLE_SUPPORT or weapon_id == GameConstants.WEAPON_RPD or _should_handle_specialist_order("nam_32", target_pos)):
				_emit_battle_chatter("suppressing")
		GameConstants.SquadOrder.ADVANCE:
			_suppress_timer = 0.0
			if _should_handle_specialist_order("hung_30", target_pos):
				if not _send_radio_line("order_advance", "Rõ! Tiểu đội 3 xung phong tiến lên!", 3.5, 2):
					_emit_battle_chatter("advancing")
		GameConstants.SquadOrder.HOLD:
			_suppress_timer = 0.0
			if _should_handle_specialist_order("hung_30", target_pos):
				_send_radio_line("order_hold", "Rõ! Toàn tiểu đội triển khai công sự, giữ chặt vị trí!", 3.5, 2)
		GameConstants.SquadOrder.PING_TARGET:
			var inferred_kind: String = "enemy" if is_instance_valid(_order_target_node) else "move"
			_on_tactical_ping_issued(target_pos, _order_target_node, inferred_kind)
			return
		_:
			_suppress_timer = 0.0

	_emit_status_now()


func _on_player_downed(_can_be_revived: bool) -> void:
	if not is_alive() or _cinematic_act_active:
		return
	var player: Node3D = _resolve_player()
	if not is_instance_valid(player):
		return
	if not _is_highest_priority_rescuer(player.global_position):
		return

	var was_reviving: bool = _is_reviving_player
	_is_reviving_player = true
	_player_revive_timer = 0.0
	_rescue_smoke_thrown = false
	var rev_radio_sent: bool = _send_radio_line("reviving_player", "Cố lên QUAN-31! Tung khói che rồi, tôi chạy tới kéo anh ngay!", 4.4, 3)
	if not was_reviving and not rev_radio_sent:
		_emit_battle_chatter("reviving")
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
