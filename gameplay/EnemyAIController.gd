class_name EnemyAIController
extends CharacterBody3D

# Tactical Khmer Rouge Enemy AI Controller (V3.0):
# - 53-Bone Skeletal CharacterRigAnimator (enemy_kr_body.glb + 14 animations)
# - Live Bone-Tracked HeadHitbox (standing / crouching / suppressed / prone)
# - Fair Zero-Cheat Perception (110-deg Forward Vision Cone, MASK_AI_LOS, Stealth Factor,
#   Continuous Detection Meter 0..1, 0.35s First-Shot Aim Acquire, Zero Wallhack Memory)
# - Physical Ballistic Burst Fire, Lateral Flanking, Suppression Ducking, B40 & 82mm Mortar Crew.

enum AIState {
	PATROL = 0,
	ALERT = 1,
	ENGAGE = 2,
	FLANK = 3,
	SUPPRESSED = 4,
	DEAD = 5,
	SEEK_COVER = 6,
	IN_COVER = 7,
	EVADE_GRENADE = 8,
}

const GRAVITY: float = 20.0
const STAND_CAPSULE_HEIGHT: float = 1.40
const CROUCH_CAPSULE_HEIGHT: float = 0.96
const PRONE_CAPSULE_HEIGHT: float = 0.58
const CAPSULE_RADIUS: float = 0.36
const HEAD_RADIUS: float = 0.21

const SUPPRESSION_THRESHOLD: float = 0.55
const SUPPRESSION_RECOVER_THRESHOLD: float = 0.35
const SUPPRESSION_DECAY_RATE: float = 0.18

const DETECTION_DECAY_RATE: float = 0.35
const HEARING_GUNFIRE_RANGE: float = 55.0
const ALLY_ALERT_RADIUS: float = 18.0
const NIGHT_VISION_CAP: float = 46.0

const FLANK_LATERAL_DIST: float = 9.0
const DEATH_CLEANUP_DELAY: float = 10.0
const DEATH_FADE_DURATION: float = 1.5
const NEAR_MISS_WHIZ_DIST: float = 3.2
const NEAR_MISS_SUPPRESS_RADIUS: float = 4.2
const RELOAD_DURATION: float = 1.85
const COVER_SEARCH_RADIUS: float = 24.0
const COVER_ARRIVE_DIST: float = 1.25
const COVER_MAX_HOLD_DIST: float = 2.0
const MAX_FIRE_MOVE_SPEED: float = 1.8
const MUZZLE_CLEARANCE_DIST: float = 1.4
const MUZZLE_PEEK_RAISE_Y: float = 0.42

const DEFAULT_MODEL_PATH: String = "res://assets/models/characters/enemy_kr_body.glb"
const CharacterRigAnimatorClass = preload("res://gameplay/CharacterRigAnimator.gd")

static var _fallback_archetypes: Dictionary = {}
static var _audio_arity_cache: Dictionary = {}

# Identity & Archetype Configuration
var enemy_id: String = ""
var archetype_id: String = "kr_rifleman"
var display_name: String = "Lính bộ binh Pol Pot"
var weapon_id: String = "akm"
var weapon_display_name: String = "AKM 7.62mm"
var max_hp: float = 85.0
var move_speed: float = 4.2
var fire_rate: float = 0.22
var burst_len: int = 3
var burst_pause: float = 1.25
var mag_size: int = 30
var weapon_damage: float = 12.0
var accuracy: float = 0.72
var sight_range: float = 66.0
var vision_cone_deg: float = 110.0
var aim_acquire_sec: float = 0.35
var detection_rate: float = 1.95
var _base_weapon_damage: float = 12.0
var _base_accuracy: float = 0.72
var _base_detection_rate: float = 1.95
var _base_aim_acquire_sec: float = 0.35
var _applied_difficulty: int = GameConstants.Difficulty.CUU_BINH
var preferred_range: float = 24.0
var flank_bias: float = 0.45
var suppression_power: float = 0.11
var is_static: bool = false
var fires_rockets: bool = false
var calls_mortar: bool = false
var mortar_interval: float = 13.5
var model_path: String = DEFAULT_MODEL_PATH

# Runtime Combat, Fair Perception & FSM State
var is_dead: bool = false
var sector_index: int = 0
var is_retired: bool = false
var suppression: float = 0.0
var detection_meter: float = 0.0
var _ai_state: int = AIState.PATROL
var _configured: bool = false
var _signals_connected: bool = false

var _guard_pos: Vector3 = Vector3.ZERO
var _has_explicit_guard_pos: bool = false
var _patrol_target: Vector3 = Vector3.ZERO
var _patrol_wait_timer: float = 0.0
var _patrol_sweep_phase: float = 0.0

var _current_target: Node3D = null
var _spotted_candidate: Node3D = null
var _last_known_target_pos: Vector3 = Vector3.ZERO
var _has_last_known_pos: bool = false
var _has_target_los: bool = false
var _time_without_los: float = 0.0
var _alert_timer: float = 0.0
var _scan_timer: float = 0.0
var _best_sight_rate: float = 0.0
var _saw_any_candidate_last_scan: bool = false

# Aim-acquire & exposure tightening (fair reaction window + punishes standing in open)
var _aim_acquire_timer: float = 0.0
var _target_exposure_time: float = 0.0
var _blind_suppress_shots_left: int = 0
var _fire_anim_timer: float = 0.0
var _mag_ammo: int = 30
var _reload_timer: float = 0.0
var _shot_counter: int = 0

var _flank_target_pos: Vector3 = Vector3.ZERO
var _flank_timer: float = 0.0
var _flank_cooldown: float = 3.5
var _flank_side: float = 1.0
var _active_flank_side: float = 0.0
var _flank_has_cover: bool = false

# AI 2.0 Grenade Evasion & Coordinated Flank Telemetry
var _evade_grenade_id: int = -1
var _evade_grenade_pos: Vector3 = Vector3.ZERO
var _evade_grenade_radius: float = 6.5
var _evade_target_pos: Vector3 = Vector3.ZERO
var _evade_timer: float = 0.0
var _evade_has_cover: bool = false
var _grenade_evasions_count: int = 0
var _flank_maneuvers_count: int = 0

# Tactical Cover & Peek Cadence State
var _level_builder: Node = null
var _has_claimed_cover: bool = false
var _claimed_cover_id: int = -1
var _claimed_cover_pos: Vector3 = Vector3.ZERO
var _claimed_cover_normal: Vector3 = Vector3.ZERO
var _claimed_cover_height: float = 1.2
var _claimed_cover_type: String = ""
var _cover_hold_timer: float = 0.0
var _cover_seek_cooldown: float = 0.0
var _cover_seek_timer: float = 0.0
var _peek_active: bool = false
var _peek_timer: float = 1.0
var _peek_burst_fired: bool = false
var _blocked_shot_streak: int = 0

var _suppression_hold_timer: float = 0.0
var _suppressed_pin_timer: float = 0.0
var _suppress_immune_timer: float = 0.0
var _fire_cooldown: float = 0.0
var _burst_shots_left: int = 0
var _burst_pause_timer: float = 0.0
var _whiz_cooldown: float = 0.0

# Enemy Mortar Crew delayed targeting (drops shell on older snapshot for fair dodging)
var _mortar_timer: float = 7.5
var _mortar_queued_pos: Vector3 = Vector3.ZERO
var _mortar_pos_ready: bool = false
var _mortar_snapshot_timer: float = 0.0

# Hitbox & Skeletal Rig References
var damageable: DamageableComponent = null
var rig_animator: CharacterRigAnimatorClass = null
var _body_col_shape: CollisionShape3D = null
var _body_capsule: CapsuleShape3D = null
var _head_hitbox: Area3D = null
var _head_col_shape: CollisionShape3D = null
var _loaded_model_path: String = ""
var _loaded_weapon_id: String = ""

# Stance, Flinch, Ballistic Stopping Power & Corpse Cleanup State
var _is_crouching: bool = false
var _is_prone: bool = false
var _crouch_blend: float = 0.0
var _flinch_timer: float = 0.0
var _last_hit_origin: Vector3 = Vector3.ZERO
var _has_hit_origin: bool = false
var _death_cleanup_timer: float = -1.0
var _hit_stagger_timer: float = 0.0
var _hit_stagger_max: float = 0.35
var _hit_knockback_vel: Vector3 = Vector3.ZERO
var _death_knockback_vel: Vector3 = Vector3.ZERO
var _death_slide_timer: float = 0.0
var _last_shot_dir: Vector3 = Vector3.ZERO
var _stagger_voluntary_xz: Vector2 = Vector2.ZERO
var _stagger_vel_active: bool = false

# External & Autoload References
var _ballistics: ProjectileBallistics = null
var _cached_eb: Node = null
var _cached_catalog: Node = null
var _cached_audio: Node = null
var _cached_state: Node = null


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


func _state() -> Node:
	if not is_instance_valid(_cached_state):
		if not is_inside_tree():
			return null
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_state = tree.root.get_node_or_null("CampaignState")
	return _cached_state


func _ready() -> void:
	collision_layer = GameConstants.LAYER_ENEMY | GameConstants.LAYER_PROJECTILE_HITBOX
	collision_mask = GameConstants.LAYER_WORLD_STATIC | GameConstants.LAYER_DESTRUCTIBLE | GameConstants.LAYER_VEHICLE
	floor_stop_on_slope = true
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.32

	if not is_in_group("enemy"):
		add_to_group("enemy")
	if not is_in_group("damageable"):
		add_to_group("damageable")
	set_meta("surface_material", GameConstants.SurfaceMaterial.FLESH)
	set_meta("hit_zone", GameConstants.HitZone.TORSO)

	_init_fallback_archetypes()
	if not _configured:
		_apply_archetype_stats(archetype_id)
	else:
		apply_difficulty_modifiers(_resolve_current_difficulty())
	if not _has_explicit_guard_pos and _guard_pos == Vector3.ZERO:
		_guard_pos = global_position
	_patrol_target = _guard_pos
	_scan_timer = randf_range(0.02, 0.14)
	_flank_cooldown = randf_range(2.8, 5.0)
	_flank_side = 1.0 if randf() > 0.5 else -1.0
	_patrol_sweep_phase = randf() * TAU
	_peek_timer = randf_range(0.6, 1.4)
	_mag_ammo = maxi(mag_size, 1)

	_ensure_components_and_rig()
	_connect_event_bus()


func _exit_tree() -> void:
	_release_enemy_cover()
	_disconnect_event_bus()
	if is_instance_valid(damageable):
		if damageable.damaged.is_connected(_on_damaged):
			damageable.damaged.disconnect(_on_damaged)
		if damageable.died.is_connected(_on_died):
			damageable.died.disconnect(_on_died)
	_level_builder = null
	_ballistics = null
	_current_target = null
	_spotted_candidate = null


func configure_enemy(
	enemy_id_in: String,
	archetype_id_in: String,
	ballistics_ref: ProjectileBallistics,
	guard_pos: Vector3 = Vector3.ZERO
) -> void:
	_init_fallback_archetypes()
	enemy_id = enemy_id_in if enemy_id_in != "" else ("kr_%d" % get_instance_id())
	archetype_id = archetype_id_in if archetype_id_in != "" else "kr_rifleman"
	_ballistics = ballistics_ref

	if guard_pos != Vector3.ZERO:
		_guard_pos = guard_pos
		_has_explicit_guard_pos = true
	elif is_inside_tree():
		_guard_pos = global_position

	_apply_archetype_stats(archetype_id)
	_configured = true
	_release_enemy_cover()

	is_dead = false
	is_retired = false
	_ai_state = AIState.PATROL
	suppression = 0.0
	detection_meter = 0.0
	_best_sight_rate = 0.0
	_saw_any_candidate_last_scan = false
	_aim_acquire_timer = aim_acquire_sec
	_target_exposure_time = 0.0
	_blind_suppress_shots_left = 0
	_suppression_hold_timer = 0.0
	_cover_seek_cooldown = 0.0
	_cover_seek_timer = 0.0
	_peek_timer = randf_range(0.6, 1.4)
	_flank_has_cover = false
	_active_flank_side = 0.0
	_evade_grenade_id = -1
	_evade_timer = 0.0
	_evade_has_cover = false
	_grenade_evasions_count = 0
	_flank_maneuvers_count = 0
	_burst_shots_left = burst_len
	_burst_pause_timer = 0.0
	_fire_cooldown = randf_range(0.12, 0.35)
	_mag_ammo = maxi(mag_size, 1)
	_reload_timer = 0.0
	_mortar_timer = randf_range(5.5, 9.5)
	_patrol_target = _guard_pos
	_death_cleanup_timer = -1.0
	_hit_stagger_timer = 0.0
	_hit_stagger_max = 0.35
	_hit_knockback_vel = Vector3.ZERO
	_death_knockback_vel = Vector3.ZERO
	_death_slide_timer = 0.0
	_last_shot_dir = Vector3.ZERO
	_stagger_voluntary_xz = Vector2.ZERO
	_stagger_vel_active = false
	_is_prone = false
	_is_crouching = calls_mortar

	_ensure_components_and_rig()
	if is_instance_valid(damageable):
		damageable.faction = GameConstants.FACTION_KR
		damageable.display_name = display_name
		damageable.head_multiplier = 2.4
		damageable.reset_health(max_hp)


# --- Public Query, Fair Perception QA & Tactical Interface ---

func set_level_builder(lb: Node = null) -> void:
	if _level_builder != lb:
		_release_enemy_cover()
		_level_builder = lb


func _get_cover_claimer_id() -> String:
	return "enemy_" + str(get_instance_id())


func _release_enemy_cover() -> void:
	if is_instance_valid(_level_builder) and _level_builder.has_method("release_cover_claim"):
		_level_builder.call("release_cover_claim", _get_cover_claimer_id())
	_has_claimed_cover = false
	_claimed_cover_id = -1
	_claimed_cover_pos = Vector3.ZERO
	_claimed_cover_normal = Vector3.ZERO
	_claimed_cover_height = 1.2
	_claimed_cover_type = ""
	_cover_hold_timer = 0.0
	_peek_active = false
	_peek_burst_fired = false
	_blocked_shot_streak = 0


func _is_at_claimed_cover(max_dist: float = COVER_MAX_HOLD_DIST) -> bool:
	if not _has_claimed_cover:
		return false
	return Vector2(global_position.x - _claimed_cover_pos.x, global_position.z - _claimed_cover_pos.z).length() <= max_dist


func is_in_cover() -> bool:
	return not is_dead and (_ai_state == AIState.IN_COVER or (_ai_state == AIState.SUPPRESSED and _is_at_claimed_cover()))


func has_claimed_cover() -> bool:
	return _has_claimed_cover


func is_peeking() -> bool:
	return not is_dead and _ai_state == AIState.IN_COVER and _peek_active and _reload_timer <= 0.0


func get_claimed_cover_pos() -> Vector3:
	return _claimed_cover_pos


func is_alive() -> bool:
	if is_dead or is_retired:
		return false
	if is_instance_valid(damageable):
		return not damageable.is_dead
	return true


func set_sector_index(idx: int) -> void:
	sector_index = maxi(idx, 0)


func get_sector_index() -> int:
	return sector_index


func retire_corpse() -> bool:
	if is_retired:
		return false
	is_retired = true
	is_dead = true
	_ai_state = AIState.DEAD
	_death_cleanup_timer = -1.0
	_death_knockback_vel = Vector3.ZERO
	_death_slide_timer = 0.0
	_release_enemy_cover()
	_disconnect_event_bus()
	if is_instance_valid(damageable):
		damageable.is_dead = true
	if is_in_group("enemy"):
		remove_from_group("enemy")
	collision_layer = 0
	collision_mask = 0
	if is_instance_valid(_body_col_shape):
		_body_col_shape.disabled = true
	if is_instance_valid(_head_hitbox):
		_head_hitbox.collision_layer = 0
		_head_hitbox.monitorable = false
	if is_instance_valid(_head_col_shape):
		_head_col_shape.disabled = true
	set_physics_process(false)
	set_process(false)
	visible = false
	queue_free()
	return true


func get_ai_state() -> int:
	return _ai_state


func get_archetype_id() -> String:
	return archetype_id


func apply_difficulty_modifiers(difficulty: int) -> void:
	var clamped_diff: int = clampi(difficulty, GameConstants.Difficulty.CHIEN_SI, GameConstants.Difficulty.THUC_TE)
	_applied_difficulty = clamped_diff
	var mod: Dictionary = GameConstants.get_difficulty_modifiers(clamped_diff)
	weapon_damage = _base_weapon_damage * float(mod.get("damage_mult", 1.0))
	accuracy = clampf(_base_accuracy * float(mod.get("accuracy_mult", 1.0)), 0.15, 0.96)
	detection_rate = _base_detection_rate * float(mod.get("detect_mult", 1.0))
	aim_acquire_sec = maxf(_base_aim_acquire_sec * float(mod.get("acquire_mult", 1.0)), 0.14)
	if _aim_acquire_timer > aim_acquire_sec:
		_aim_acquire_timer = aim_acquire_sec


func get_effective_difficulty_stats() -> Dictionary:
	var mod: Dictionary = GameConstants.get_difficulty_modifiers(_applied_difficulty)
	return {
		"difficulty": _applied_difficulty,
		"label_vi": str(mod.get("label_vi", "CỰU BINH")),
		"weapon_damage": weapon_damage,
		"accuracy": accuracy,
		"detection_rate": detection_rate,
		"aim_acquire_sec": aim_acquire_sec,
		"base_weapon_damage": _base_weapon_damage,
		"base_accuracy": _base_accuracy,
		"base_detection_rate": _base_detection_rate,
		"base_aim_acquire_sec": _base_aim_acquire_sec,
		"damage_mult": float(mod.get("damage_mult", 1.0)),
		"accuracy_mult": float(mod.get("accuracy_mult", 1.0)),
		"detect_mult": float(mod.get("detect_mult", 1.0)),
		"acquire_mult": float(mod.get("acquire_mult", 1.0)),
	}


func _resolve_current_difficulty() -> int:
	var cs: Node = _state()
	if cs != null:
		var diff_v: Variant = cs.get("difficulty")
		if diff_v != null:
			return clampi(int(diff_v), GameConstants.Difficulty.CHIEN_SI, GameConstants.Difficulty.THUC_TE)
	return GameConstants.Difficulty.CUU_BINH


func get_damageable() -> DamageableComponent:
	return damageable


func get_rig_animator() -> CharacterRigAnimatorClass:
	return rig_animator


func get_detection_meter() -> float:
	return detection_meter


func is_evading_grenade() -> bool:
	return not is_dead and _ai_state == AIState.EVADE_GRENADE and _evade_timer > 0.0


func get_grenade_evasions_count() -> int:
	return _grenade_evasions_count


func get_flank_maneuvers_count() -> int:
	return _flank_maneuvers_count


func get_active_flank_side() -> float:
	return _active_flank_side if (_ai_state == AIState.FLANK and not is_dead) else 0.0


func get_flank_target_pos() -> Vector3:
	return _flank_target_pos


func has_visual_los() -> bool:
	return _has_target_los


func apply_bullet_stopping_impulse(
	shot_dir: Vector3,
	caliber_weight: float = 1.0,
	is_headshot: bool = false,
	is_kill: bool = false
) -> void:
	if is_dead and not is_kill:
		return

	var flat_dir: Vector3 = Vector3(shot_dir.x, 0.0, shot_dir.z)
	if flat_dir.length_squared() < 0.0001:
		if _has_hit_origin:
			flat_dir = Vector3(global_position.x - _last_hit_origin.x, 0.0, global_position.z - _last_hit_origin.z)
		if flat_dir.length_squared() < 0.0001 and is_inside_tree():
			flat_dir = Vector3(global_transform.basis.z.x, 0.0, global_transform.basis.z.z)
	if flat_dir.length_squared() < 0.0001:
		flat_dir = Vector3.BACK
	else:
		flat_dir = flat_dir.normalized()

	_last_shot_dir = flat_dir
	var cw: float = maxf(caliber_weight, 0.1)
	var hs_mult: float = 1.35 if is_headshot else 1.0

	if not is_kill:
		_hit_stagger_max = 0.45 if (is_headshot or cw >= 1.35) else 0.35
		_hit_stagger_timer = _hit_stagger_max
		var shove_spd: float = clampf(2.6 * cw * hs_mult, 1.8, 4.6)
		_hit_knockback_vel = flat_dir * shove_spd
		_fire_cooldown = maxf(_fire_cooldown, 0.28)
		_burst_pause_timer = maxf(_burst_pause_timer, 0.28)
	else:
		if is_static:
			_death_knockback_vel = Vector3.ZERO
			_death_slide_timer = 0.0
		else:
			var death_spd: float = clampf(3.4 * cw * hs_mult, 2.4, 5.6)
			_death_knockback_vel = flat_dir * death_spd
			_death_slide_timer = 0.34


func get_hit_stagger_ratio() -> float:
	return clampf(_hit_stagger_timer / maxf(_hit_stagger_max, 0.01), 0.0, 1.0)


func get_death_knockback_velocity() -> Vector3:
	return _death_knockback_vel


func get_eye_world_pos() -> Vector3:
	if is_instance_valid(rig_animator) and rig_animator.has_skeleton():
		return rig_animator.get_head_world_pos()
	var eye_y: float = 0.50 if _is_prone else lerpf(1.54, 1.08, _crouch_blend)
	return global_position + Vector3(0.0, eye_y, 0.0)


func can_see_point(world_pos: Vector3, stealth_factor: float = 1.0) -> bool:
	if is_dead:
		return false
	var cone_mult: float = _compute_vision_cone_mult(world_pos)
	if cone_mult <= 0.0:
		return false
	var eff_range: float = _get_effective_vision_range()
	var stealth_range_mult: float = clampf(0.45 + 0.55 * stealth_factor, 0.35, 1.05)
	var max_dist: float = eff_range * stealth_range_mult
	if global_position.distance_to(world_pos) > max_dist:
		return false
	return has_los_to(world_pos)


func add_suppression(amount: float) -> void:
	if is_dead or amount <= 0.0:
		return
	var in_safe_cover: bool = _is_at_claimed_cover() and not _peek_active
	var eff_amount: float = amount * 0.45 if in_safe_cover else amount
	if _suppress_immune_timer > 0.0:
		eff_amount *= 0.20
	suppression = clampf(suppression + eff_amount, 0.0, 1.0)
	if _ai_state == AIState.IN_COVER and _peek_active and suppression >= SUPPRESSION_THRESHOLD * 0.85 and _suppress_immune_timer <= 0.0:
		_peek_active = false
		_peek_burst_fired = false
		_peek_timer = randf_range(1.0, 1.7)
	# Never yank an enemy mid-scramble (SEEK_COVER) or mid-grenade-escape (EVADE_GRENADE) onto open dirt in SUPPRESSED
	if _ai_state == AIState.SEEK_COVER or _ai_state == AIState.EVADE_GRENADE:
		return
	if suppression >= SUPPRESSION_THRESHOLD and _suppress_immune_timer <= 0.0:
		if _ai_state != AIState.SUPPRESSED:
			_ai_state = AIState.SUPPRESSED
			_suppressed_pin_timer = 0.0
			_flank_timer = 0.0
			_flank_has_cover = false
			_peek_active = false
			_peek_burst_fired = false
			_suppression_hold_timer = 0.85 if in_safe_cover else 1.25
		else:
			# Cap refresh while already suppressed so enemies stay ducked briefly then fight back
			_suppression_hold_timer = maxf(_suppression_hold_timer, 0.36 if in_safe_cover else 0.58)
	else:
		_suppression_hold_timer = maxf(_suppression_hold_timer, 0.65 if in_safe_cover else 0.95)


func alert_to(world_pos: Vector3) -> void:
	if is_dead:
		return
	_last_known_target_pos = world_pos
	_has_last_known_pos = true
	_alert_timer = 9.5
	if _ai_state == AIState.PATROL:
		_ai_state = AIState.ALERT


func has_los_to(target_pos: Vector3) -> bool:
	var world: World3D = get_world_3d()
	if world == null or world.direct_space_state == null:
		return false
	var eye_origin: Vector3 = get_eye_world_pos()
	if eye_origin.distance_squared_to(target_pos) < 0.04:
		return true

	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		eye_origin,
		target_pos,
		GameConstants.MASK_AI_LOS
	)
	query.hit_from_inside = true
	query.collide_with_bodies = true
	query.collide_with_areas = true
	query.exclude = [get_rid()]

	var hit: Dictionary = world.direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return true

	var collider: Object = hit.get("collider", null)
	if _is_smoke_collider(collider):
		return false
	var hit_pos: Vector3 = hit.get("position", eye_origin) as Vector3
	if hit_pos.distance_to(target_pos) <= 0.45:
		return true
	return false


# --- Physics & AI Loop ---

func _physics_process(delta: float) -> void:
	if is_dead:
		_process_dead(delta)
		return

	if _stagger_vel_active:
		velocity.x = _stagger_voluntary_xz.x
		velocity.z = _stagger_voluntary_xz.y
		_stagger_vel_active = false

	_update_timers_and_suppression(delta)
	_scan_for_targets(delta)
	_step_ai_fsm(delta)
	_update_mortar_crew(delta)
	_apply_movement_and_gravity(delta)
	_sync_hitboxes_and_animate(delta)


func _update_timers_and_suppression(delta: float) -> void:
	if _fire_cooldown > 0.0:
		_fire_cooldown = maxf(_fire_cooldown - delta, 0.0)
	if _burst_pause_timer > 0.0:
		_burst_pause_timer = maxf(_burst_pause_timer - delta, 0.0)
	if _flank_cooldown > 0.0:
		_flank_cooldown = maxf(_flank_cooldown - delta, 0.0)
	if _cover_seek_cooldown > 0.0:
		_cover_seek_cooldown = maxf(_cover_seek_cooldown - delta, 0.0)
	if _whiz_cooldown > 0.0:
		_whiz_cooldown = maxf(_whiz_cooldown - delta, 0.0)
	if _flinch_timer > 0.0:
		_flinch_timer = maxf(_flinch_timer - delta, 0.0)
	if _hit_stagger_timer > 0.0:
		_hit_stagger_timer = maxf(_hit_stagger_timer - delta, 0.0)
	if _fire_anim_timer > 0.0:
		_fire_anim_timer = maxf(_fire_anim_timer - delta, 0.0)
	var in_firing_posture: bool = (_ai_state == AIState.ENGAGE or (_ai_state == AIState.IN_COVER and _peek_active))
	if _aim_acquire_timer > 0.0 and _has_target_los and in_firing_posture:
		_aim_acquire_timer = maxf(_aim_acquire_timer - delta, 0.0)

	if _reload_timer > 0.0:
		_reload_timer = maxf(_reload_timer - delta, 0.0)
		if _reload_timer <= 0.0:
			_mag_ammo = maxi(mag_size, 1)

	if _suppress_immune_timer > 0.0:
		_suppress_immune_timer = maxf(_suppress_immune_timer - delta, 0.0)
	if _ai_state == AIState.SUPPRESSED:
		_suppressed_pin_timer += delta
		# Prevent permanent freeze under continuous squad RPD suppression: break out after 2.3s with brief grit window
		if _suppressed_pin_timer >= 2.3:
			_suppressed_pin_timer = 0.0
			_suppress_immune_timer = 2.0
			_suppression_hold_timer = 0.0
			suppression = minf(suppression, SUPPRESSION_RECOVER_THRESHOLD - 0.12)
	else:
		_suppressed_pin_timer = 0.0

	var in_safe_cover: bool = _is_at_claimed_cover() and (_ai_state == AIState.IN_COVER or _ai_state == AIState.SUPPRESSED) and not _peek_active
	var hold_drain_mult: float = 1.45 if in_safe_cover else 1.0
	var decay_rate: float = 0.46 if in_safe_cover else SUPPRESSION_DECAY_RATE
	if _suppression_hold_timer > 0.0:
		_suppression_hold_timer = maxf(_suppression_hold_timer - delta * hold_drain_mult, 0.0)
	elif suppression > 0.0:
		suppression = maxf(suppression - decay_rate * delta, 0.0)

	if _ai_state == AIState.SUPPRESSED and suppression < SUPPRESSION_RECOVER_THRESHOLD:
		var has_t: bool = _has_last_known_pos or (is_instance_valid(_current_target) and _has_target_los)
		var t_pos: Vector3 = _current_target.global_position if (is_instance_valid(_current_target) and _has_target_los) else _last_known_target_pos
		if _has_claimed_cover and _is_at_claimed_cover():
			if has_t and _is_claimed_cover_still_valid(t_pos, true):
				suppression = minf(suppression, 0.20)
				_enter_in_cover(randf_range(0.35, 0.85))
			elif not has_t:
				_release_enemy_cover()
				_ai_state = AIState.PATROL
			else:
				_release_enemy_cover()
				_enter_combat_or_cover(t_pos)
		elif is_instance_valid(_current_target) and _has_target_los and detection_meter >= 1.0:
			_enter_combat_or_cover(_current_target.global_position)
		elif _has_last_known_pos and _alert_timer > 0.0:
			_ai_state = AIState.ALERT
		else:
			_release_enemy_cover()
			_ai_state = AIState.PATROL


# --- Fair Zero-Cheat Perception Pipeline (110-deg Cone + MASK_AI_LOS + Stealth + Gauge) ---

func _compute_vision_cone_mult(world_pos: Vector3) -> float:
	var fwd: Vector3 = -global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.0001:
		fwd = Vector3.FORWARD
	else:
		fwd = fwd.normalized()

	var to_pt: Vector3 = world_pos - global_position
	to_pt.y = 0.0
	if to_pt.length_squared() < 0.04:
		return 1.0

	var cos_ang: float = clampf(fwd.dot(to_pt.normalized()), -1.0, 1.0)
	var ang_deg: float = rad_to_deg(acos(cos_ang))
	var half_cone: float = vision_cone_deg * 0.5
	var focal_half: float = minf(25.0, half_cone * 0.46)

	if ang_deg <= focal_half:
		return 1.0
	if ang_deg <= half_cone:
		return 0.42
	# Outside 110-degree forward cone: completely blind behind/sides!
	return 0.0


func _get_effective_vision_range() -> float:
	var r: float = sight_range
	var ch_id: String = _resolve_current_chapter_id()
	if ch_id == "ch01_xa_mat_1977":
		r = minf(r, NIGHT_VISION_CAP)
	return r


func _resolve_current_chapter_id() -> String:
	var cs: Node = _state()
	if cs != null:
		var cid_v: Variant = cs.get("current_chapter_id")
		if cid_v != null and str(cid_v) != "":
			return str(cid_v)
	return ""


func _get_target_stealth_factor(target: Node3D) -> float:
	if not is_instance_valid(target):
		return 1.0
	if target.has_method("get_stealth_factor"):
		var sf_v: Variant = target.call("get_stealth_factor")
		if sf_v != null:
			return clampf(float(sf_v), 0.12, 1.25)

	# Clean fallback when target does not expose get_stealth_factor()
	var in_fol: bool = false
	var fol_v: Variant = target.get("in_foliage")
	if fol_v != null:
		in_fol = bool(fol_v)

	var st_v: Variant = target.get("stance")
	if st_v != null:
		var st_i: int = int(st_v)
		if st_i == GameConstants.Stance.PRONE:
			return 0.18 if in_fol else 0.42
		if st_i == GameConstants.Stance.CROUCHING:
			return 0.35 if in_fol else 0.72
	return 0.78 if in_fol else 1.0


func _scan_for_targets(delta: float) -> void:
	# Continuously integrate or decay detection_meter every physics tick (smooth 60 Hz gauge!)
	if _saw_any_candidate_last_scan and is_instance_valid(_spotted_candidate) and _is_valid_hostile(_spotted_candidate):
		var prev_meter: float = detection_meter
		detection_meter = minf(detection_meter + _best_sight_rate * delta, 1.0)
		if detection_meter >= 1.0:
			var was_unengaged: bool = (_ai_state == AIState.PATROL or _ai_state == AIState.ALERT or prev_meter < 1.0)
			_current_target = _spotted_candidate
			_has_target_los = true
			_last_known_target_pos = _spotted_candidate.global_position
			_has_last_known_pos = true
			_time_without_los = 0.0
			_alert_timer = 9.5
			_blind_suppress_shots_left = mini(burst_len, 3)
			if was_unengaged:
				_aim_acquire_timer = maxf(_aim_acquire_timer, aim_acquire_sec)
			if _ai_state == AIState.PATROL or _ai_state == AIState.ALERT:
				_enter_combat_or_cover(_last_known_target_pos)
		elif detection_meter >= 0.35 and _ai_state == AIState.PATROL:
			# Curious glance toward unconfirmed sighting without wallhack firing
			_last_known_target_pos = _spotted_candidate.global_position
			_has_last_known_pos = true
	else:
		var ducking_in_cover: bool = (_ai_state == AIState.IN_COVER and not _peek_active) or (_ai_state == AIState.SUPPRESSED and _is_at_claimed_cover())
		var det_decay: float = DETECTION_DECAY_RATE * 0.15 if ducking_in_cover else DETECTION_DECAY_RATE
		detection_meter = maxf(detection_meter - det_decay * delta, 0.0)
		_has_target_los = false
		_target_exposure_time = maxf(_target_exposure_time - delta * 1.4, 0.0)

	if _has_target_los and is_instance_valid(_current_target) and (_ai_state == AIState.ENGAGE or (_ai_state == AIState.IN_COVER and _peek_active)):
		_target_exposure_time = minf(_target_exposure_time + delta, 3.0)

	_scan_timer -= delta
	if _scan_timer > 0.0:
		if is_instance_valid(_current_target) and not _is_valid_hostile(_current_target):
			_current_target = null
			_has_target_los = false
			_saw_any_candidate_last_scan = false
		return
	_scan_timer = 0.16

	var tree: SceneTree = get_tree()
	if tree == null:
		return

	var eff_range: float = _get_effective_vision_range()
	var my_pos: Vector3 = global_position
	var best_cand: Node3D = null
	var best_score: float = -999999.0
	var best_rate: float = 0.0

	var groups_to_scan: Array[String] = ["player", "squad", "ally_vehicle", "vehicle"]
	var checked_ids: Dictionary = {}

	for grp in groups_to_scan:
		var nodes: Array[Node] = tree.get_nodes_in_group(grp)
		for n in nodes:
			if not (n is Node3D) or not is_instance_valid(n):
				continue
			var nid: int = n.get_instance_id()
			if checked_ids.has(nid):
				continue
			checked_ids[nid] = true

			var cand: Node3D = n as Node3D
			if not _is_valid_hostile(cand):
				continue

			var dist: float = my_pos.distance_to(cand.global_position)
			if dist > eff_range:
				continue

			# 1. Strict 110-degree forward vision cone (completely blind behind!)
			var cone_mult: float = _compute_vision_cone_mult(cand.global_position)
			if cone_mult <= 0.0:
				continue

			# 2. Target stealth scaling (grass crouch/prone heavily reduces visibility & max spot range)
			var stealth_f: float = _get_target_stealth_factor(cand)
			var stealth_max_dist: float = eff_range * clampf(0.45 + 0.55 * stealth_f, 0.35, 1.05)
			if dist > stealth_max_dist:
				continue

			# 3. Strict physical Line-of-Sight raycast via MASK_AI_LOS (trees/boulders/walls/smoke block 100%)
			var aim_pt: Vector3 = _get_target_aim_point(cand)
			if not _has_los_to_node(cand, aim_pt):
				continue

			# 4. Detection gauge fill rate (~0.45s close open, ~1.8s long range or crouched in grass)
			var dist_norm: float = clampf(1.0 - (dist / eff_range), 0.0, 1.0)
			var dist_factor: float = lerpf(0.28, 1.25, dist_norm * dist_norm)
			var rate: float = detection_rate * cone_mult * stealth_f * dist_factor

			var score: float = 120.0 - dist + rate * 18.0
			var is_veh: bool = cand.is_in_group("vehicle") or cand.is_in_group("ally_vehicle")
			if fires_rockets and is_veh:
				score += 55.0
			elif cand.is_in_group("player"):
				score += 18.0
			elif is_veh and not fires_rockets:
				score -= 22.0

			if score > best_score:
				best_score = score
				best_cand = cand
				best_rate = rate

	if best_cand != null:
		var lost_los_long: bool = (not _has_target_los and _time_without_los > 0.9)
		_spotted_candidate = best_cand
		_best_sight_rate = best_rate
		_saw_any_candidate_last_scan = true
		if detection_meter >= 1.0:
			_current_target = best_cand
			_has_target_los = true
			_last_known_target_pos = best_cand.global_position
			_has_last_known_pos = true
			_time_without_los = 0.0
			_alert_timer = 9.5
			_blind_suppress_shots_left = mini(burst_len, 3)
			if lost_los_long:
				_aim_acquire_timer = maxf(_aim_acquire_timer, aim_acquire_sec)
			if _ai_state == AIState.PATROL or _ai_state == AIState.ALERT:
				_enter_combat_or_cover(_last_known_target_pos)
	else:
		_spotted_candidate = null
		_best_sight_rate = 0.0
		_saw_any_candidate_last_scan = false
		_has_target_los = false


func _step_ai_fsm(delta: float) -> void:
	if not _has_target_los:
		var ducking_in_cover: bool = (_ai_state == AIState.IN_COVER and not _peek_active) or (_ai_state == AIState.SUPPRESSED and _is_at_claimed_cover())
		_time_without_los += delta * (0.20 if ducking_in_cover else 1.0)

	match _ai_state:
		AIState.PATROL:
			_process_patrol_state(delta)
		AIState.ALERT:
			_process_alert_state(delta)
		AIState.ENGAGE:
			_process_engage_state(delta)
		AIState.FLANK:
			_process_flank_state(delta)
		AIState.SUPPRESSED:
			_process_suppressed_state(delta)
		AIState.SEEK_COVER:
			_process_seek_cover_state(delta)
		AIState.IN_COVER:
			_process_in_cover_state(delta)
		AIState.EVADE_GRENADE:
			_process_evade_grenade_state(delta)
		_:
			velocity.x = 0.0
			velocity.z = 0.0


func _process_patrol_state(delta: float) -> void:
	_is_crouching = calls_mortar
	_is_prone = false

	# If partially detecting a sighting (0.35..0.99), turn smoothly toward it without shooting
	if detection_meter >= 0.35 and _has_last_known_pos:
		var to_curious: Vector3 = _last_known_target_pos - global_position
		to_curious.y = 0.0
		if to_curious.length_squared() > 0.1:
			_face_direction(to_curious.normalized(), delta, 3.8)
		velocity.x = lerpf(velocity.x, 0.0, minf(delta * 8.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, minf(delta * 8.0, 1.0))
		return

	if is_static or move_speed <= 0.05:
		velocity.x = lerpf(velocity.x, 0.0, minf(delta * 10.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, minf(delta * 10.0, 1.0))
		_patrol_sweep_phase += delta * 0.65
		rotation.y += sin(_patrol_sweep_phase) * 0.25 * delta
		return

	if _patrol_wait_timer > 0.0:
		_patrol_wait_timer -= delta
		velocity.x = lerpf(velocity.x, 0.0, minf(delta * 8.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, minf(delta * 8.0, 1.0))
		return

	var flat_to: Vector3 = _patrol_target - global_position
	flat_to.y = 0.0
	if flat_to.length() < 1.1:
		_patrol_wait_timer = randf_range(1.6, 3.2)
		var ang: float = randf() * TAU
		var rad: float = randf_range(2.2, 4.2)
		_patrol_target = _guard_pos + Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		return

	var dir: Vector3 = flat_to.normalized()
	_face_direction(dir, delta, 4.5)
	var spd: float = move_speed * 0.48
	velocity.x = lerpf(velocity.x, dir.x * spd, minf(delta * 6.0, 1.0))
	velocity.z = lerpf(velocity.z, dir.z * spd, minf(delta * 6.0, 1.0))


func _process_alert_state(delta: float) -> void:
	_alert_timer -= delta
	_is_crouching = calls_mortar
	_is_prone = false

	if _has_target_los and detection_meter >= 1.0 and is_instance_valid(_current_target):
		_enter_combat_or_cover(_current_target.global_position)
		return
	if _alert_timer <= 0.0 or not _has_last_known_pos:
		_release_enemy_cover()
		_ai_state = AIState.PATROL
		return

	# Take cover when exposed in ALERT with LOS, incoming suppression, or while reloading
	if not _is_at_claimed_cover() and (_has_target_los or _saw_any_candidate_last_scan or _reload_timer > 0.0 or suppression >= 0.25):
		if _cover_seek_cooldown <= 0.0 and _try_seek_cover(_last_known_target_pos, global_position, COVER_SEARCH_RADIUS, -1, true):
			_cover_seek_cooldown = randf_range(1.6, 2.6)
			return

	# ZERO WALLHACK: only looks toward & investigates _last_known_target_pos (heard gunfire / last visual spot)
	var to_last: Vector3 = _last_known_target_pos - global_position
	to_last.y = 0.0
	var dist: float = to_last.length()
	if dist > 0.25:
		_face_direction(to_last.normalized(), delta, 6.5)

	if not is_static and move_speed > 0.05 and dist > maxf(preferred_range * 0.65, 8.0):
		var move_dir: Vector3 = _avoid_immediate_obstacle(to_last.normalized())
		var spd: float = move_speed * 0.72
		velocity.x = lerpf(velocity.x, move_dir.x * spd, minf(delta * 7.0, 1.0))
		velocity.z = lerpf(velocity.z, move_dir.z * spd, minf(delta * 7.0, 1.0))
	else:
		velocity.x = lerpf(velocity.x, 0.0, minf(delta * 8.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, minf(delta * 8.0, 1.0))


func _process_engage_state(delta: float) -> void:
	if not is_instance_valid(_current_target) or not _is_valid_hostile(_current_target):
		_current_target = null
		_has_target_los = false
		if not _has_last_known_pos:
			_release_enemy_cover()
		_ai_state = AIState.ALERT if _has_last_known_pos else AIState.PATROL
		return

	# If exposed in ENGAGE (or reloading while exposed), prioritize seeking tactical cover within 24m
	var threat_ref: Vector3 = _current_target.global_position if _has_target_los else _last_known_target_pos
	if not _is_at_claimed_cover() and (not is_static) and move_speed > 0.05:
		var want_cover_now: bool = (_reload_timer > 0.0) or (_cover_seek_cooldown <= 0.0)
		if want_cover_now:
			if _try_seek_cover(threat_ref, global_position, COVER_SEARCH_RADIUS, -1, true):
				_cover_seek_cooldown = randf_range(1.6, 2.6)
				return
			_cover_seek_cooldown = 2.2
	elif _is_at_claimed_cover() and _is_claimed_cover_still_valid(threat_ref, true):
		_enter_in_cover()
		return

	# ZERO WALLHACK MEMORY: When LOS breaks behind cover/smoke, NEVER read live target position!
	if not _has_target_los:
		if _time_without_los > 1.85:
			if not is_static and _cover_hold_timer <= 0.0 and randf() < flank_bias * 0.45 and _has_last_known_pos and _try_begin_flank(_last_known_target_pos):
				return
			_ai_state = AIState.ALERT
			return

		var to_lkp: Vector3 = _last_known_target_pos - global_position
		to_lkp.y = 0.0
		if to_lkp.length_squared() > 0.2:
			_face_direction(to_lkp.normalized(), delta, 6.5)
		velocity.x = lerpf(velocity.x, 0.0, minf(delta * 8.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, minf(delta * 8.0, 1.0))

		# Optionally fire at most 1 short suppressing burst at _last_known_target_pos (never tracking live pos!)
		if _blind_suppress_shots_left > 0 and _time_without_los < 1.35 and not fires_rockets:
			if _try_fire_at_point(_last_known_target_pos + Vector3(0.0, 1.0, 0.0), false, false, true):
				_blind_suppress_shots_left -= 1
		return

	# Confirmed physical LOS -> engage target fairly after 0.35s aim-acquire delay
	var target_pos: Vector3 = _current_target.global_position
	_last_known_target_pos = target_pos
	_has_last_known_pos = true

	var to_target: Vector3 = target_pos - global_position
	var flat_to: Vector3 = Vector3(to_target.x, 0.0, to_target.z)
	var dist: float = flat_to.length()
	if dist > 0.1:
		_face_direction(flat_to.normalized(), delta, 8.5)

	# Periodically launch lateral flanking maneuver only when cover hold expired & disciplined flank roll passes
	if not is_static and move_speed > 0.05 and _cover_hold_timer <= 0.0 and _flank_cooldown <= 0.0 and dist > 9.0 and dist < sight_range * 0.9:
		_flank_cooldown = randf_range(4.5, 7.2)
		if randf() < flank_bias * 0.45:
			if _try_begin_flank(_last_known_target_pos):
				return

	# Tactical range spacing
	var desired_vel: Vector3 = Vector3.ZERO
	if not is_static and move_speed > 0.05 and dist > 0.1:
		var fwd: Vector3 = flat_to.normalized()
		if dist > preferred_range + 9.0:
			desired_vel = _avoid_immediate_obstacle(fwd) * (move_speed * 0.78)
		elif dist < 6.5:
			desired_vel = (-fwd) * (move_speed * 0.55)

	velocity.x = lerpf(velocity.x, desired_vel.x, minf(delta * 7.5, 1.0))
	velocity.z = lerpf(velocity.z, desired_vel.z, minf(delta * 7.5, 1.0))

	_is_crouching = calls_mortar or (desired_vel.length_squared() < 0.04 and archetype_id == "kr_rpd")
	_is_prone = false

	# First-shot aim-acquire window (0.35s): strict no run-and-gun (must be moving <= 1.8 m/s)
	if _aim_acquire_timer <= 0.0 and Vector2(velocity.x, velocity.z).length() <= MAX_FIRE_MOVE_SPEED:
		_try_fire_burst(false, false)


func _enter_combat_or_cover(threat_pos: Vector3) -> void:
	if _has_claimed_cover and _is_at_claimed_cover() and _is_claimed_cover_still_valid(threat_pos, true):
		_enter_in_cover()
		return
	if _cover_seek_cooldown <= 0.0 and _try_seek_cover(threat_pos, global_position, COVER_SEARCH_RADIUS, -1, true):
		_cover_seek_cooldown = randf_range(1.6, 2.6)
		return
	_cover_seek_cooldown = maxf(_cover_seek_cooldown, 2.0)
	_ai_state = AIState.ENGAGE


func _enter_in_cover(initial_peek_delay: float = -1.0) -> void:
	_ai_state = AIState.IN_COVER
	_flank_has_cover = false
	_cover_hold_timer = randf_range(4.8, 8.8)
	_peek_active = false
	_peek_burst_fired = false
	_blocked_shot_streak = 0
	_peek_timer = initial_peek_delay if initial_peek_delay >= 0.0 else randf_range(0.6, 1.4)
	_is_crouching = true
	_is_prone = false


func _is_claimed_cover_still_valid(threat_pos: Vector3, has_threat: bool) -> bool:
	if not _has_claimed_cover:
		return false
	if is_instance_valid(_level_builder) and _claimed_cover_id >= 0 and _level_builder.has_method("has_valid_cover_id"):
		if not bool(_level_builder.call("has_valid_cover_id", _claimed_cover_id)):
			return false
	if has_threat:
		var away: Vector3 = Vector3(_claimed_cover_pos.x - threat_pos.x, 0.0, _claimed_cover_pos.z - threat_pos.z)
		var dist_t: float = away.length()
		if dist_t < 3.5:
			return false
		if _claimed_cover_type != "trench" and dist_t > 0.5 and _claimed_cover_normal.length_squared() > 0.01:
			if _claimed_cover_normal.normalized().dot(away / dist_t) < -0.10:
				return false
	return true


func _try_seek_cover(
	threat_pos: Vector3,
	search_origin: Vector3 = Vector3.INF,
	radius: float = COVER_SEARCH_RADIUS,
	ignore_id: int = -1,
	enter_seek_state: bool = true,
	min_hop_dist: float = 0.0
) -> bool:
	if is_static or move_speed <= 0.05 or not is_instance_valid(_level_builder):
		return false
	if not _level_builder.has_method("find_best_cover_near"):
		return false
	var origin: Vector3 = global_position if not search_origin.is_finite() else search_origin
	var use_probe: bool = min_hop_dist > 0.0 and _level_builder.has_method("claim_cover_id")
	var query_claimer: String = "" if use_probe else _get_cover_claimer_id()
	var raw: Variant = _level_builder.call("find_best_cover_near", origin, threat_pos, radius, query_claimer, ignore_id)
	if not (raw is Dictionary) or (raw as Dictionary).is_empty():
		return false
	var d: Dictionary = raw as Dictionary
	var pos_v: Variant = d.get("pos", null)
	if not (pos_v is Vector3):
		return false
	var cpos: Vector3 = pos_v as Vector3
	if not cpos.is_finite():
		return false
	var cid: int = int(d.get("id", -1))
	if min_hop_dist > 0.0:
		var hop_d: float = Vector2(cpos.x - global_position.x, cpos.z - global_position.z).length()
		if hop_d < min_hop_dist:
			return false
	if use_probe and cid > 0:
		if not bool(_level_builder.call("claim_cover_id", cid, _get_cover_claimer_id())):
			return false
	var cnrm_v: Variant = d.get("normal", Vector3.BACK)
	var cnrm: Vector3 = cnrm_v as Vector3 if cnrm_v is Vector3 else Vector3.BACK
	_has_claimed_cover = true
	_claimed_cover_id = cid
	_claimed_cover_pos = cpos
	_claimed_cover_normal = Vector3(cnrm.x, 0.0, cnrm.z)
	if _claimed_cover_normal.length_squared() > 0.001:
		_claimed_cover_normal = _claimed_cover_normal.normalized()
	_claimed_cover_height = float(d.get("height", 1.2))
	_claimed_cover_type = str(d.get("cover_type", ""))
	_blocked_shot_streak = 0

	if enter_seek_state:
		var dist: float = Vector2(cpos.x - global_position.x, cpos.z - global_position.z).length()
		if dist <= COVER_ARRIVE_DIST:
			_enter_in_cover()
		else:
			_ai_state = AIState.SEEK_COVER
			_flank_has_cover = false
			_cover_seek_timer = clampf(dist / maxf(move_speed, 2.0) + 3.0, 3.5, 9.0)
			_peek_active = false
			_peek_burst_fired = false
			_is_crouching = false
			_is_prone = false
	return true


func _process_seek_cover_state(delta: float) -> void:
	_is_prone = false
	_peek_active = false
	if is_static or not _has_claimed_cover:
		_release_enemy_cover()
		_ai_state = AIState.ENGAGE if (is_instance_valid(_current_target) and _has_target_los and detection_meter >= 1.0) else (AIState.ALERT if _has_last_known_pos else AIState.PATROL)
		return

	var has_t: bool = _has_last_known_pos or (is_instance_valid(_current_target) and _has_target_los)
	var t_pos: Vector3 = _current_target.global_position if (is_instance_valid(_current_target) and _has_target_los) else _last_known_target_pos
	if not _is_claimed_cover_still_valid(t_pos, has_t):
		_release_enemy_cover()
		_cover_seek_cooldown = 1.4
		_ai_state = AIState.ENGAGE if (is_instance_valid(_current_target) and _has_target_los and detection_meter >= 1.0) else (AIState.ALERT if _has_last_known_pos else AIState.PATROL)
		return

	_cover_seek_timer -= delta
	var to_cov: Vector3 = _claimed_cover_pos - global_position
	to_cov.y = 0.0
	var dist: float = to_cov.length()
	if dist <= COVER_ARRIVE_DIST:
		_enter_in_cover()
		velocity.x = lerpf(velocity.x, 0.0, minf(delta * 12.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, minf(delta * 12.0, 1.0))
		return

	if _cover_seek_timer <= 0.0:
		_release_enemy_cover()
		_cover_seek_cooldown = 2.6
		_ai_state = AIState.ENGAGE if (is_instance_valid(_current_target) and _has_target_los and detection_meter >= 1.0) else (AIState.ALERT if _has_last_known_pos else AIState.PATROL)
		return

	var move_dir: Vector3 = _avoid_immediate_obstacle(to_cov.normalized())
	_face_direction(move_dir, delta, 9.0)
	var run_spd: float = move_speed * (1.12 if dist > 3.8 else 0.88)
	_is_crouching = (_reload_timer > 0.0 or suppression >= 0.40) and dist < 3.6
	if _is_crouching:
		run_spd = minf(run_spd, move_speed * 0.65)
	velocity.x = lerpf(velocity.x, move_dir.x * run_spd, minf(delta * 8.5, 1.0))
	velocity.z = lerpf(velocity.z, move_dir.z * run_spd, minf(delta * 8.5, 1.0))


func _process_in_cover_state(delta: float) -> void:
	_is_prone = false
	if is_instance_valid(_current_target) and not _is_valid_hostile(_current_target):
		_current_target = null
		_has_target_los = false

	var has_threat: bool = false
	var threat_pos: Vector3 = _last_known_target_pos
	if is_instance_valid(_current_target) and _has_target_los:
		threat_pos = _current_target.global_position
		_last_known_target_pos = threat_pos
		_has_last_known_pos = true
		has_threat = true
	elif _has_last_known_pos:
		has_threat = true

	if not has_threat:
		_release_enemy_cover()
		_ai_state = AIState.PATROL
		return

	if not _is_claimed_cover_still_valid(threat_pos, true):
		var old_id: int = _claimed_cover_id
		_release_enemy_cover()
		if _try_seek_cover(threat_pos, global_position, COVER_SEARCH_RADIUS, old_id, true):
			_cover_seek_cooldown = 1.8
			return
		_ai_state = AIState.ENGAGE if (is_instance_valid(_current_target) and _has_target_los) else AIState.ALERT
		return

	# Stay firmly anchored behind claimed cover instead of pacing in the open
	var to_cov: Vector3 = _claimed_cover_pos - global_position
	to_cov.y = 0.0
	var cov_dist: float = to_cov.length()
	if cov_dist > 1.8:
		_ai_state = AIState.SEEK_COVER
		_cover_seek_timer = 4.0
		_peek_active = false
		return
	elif cov_dist > 0.45:
		var pull_spd: float = minf(move_speed * 0.42, cov_dist * 2.8)
		var pull_dir: Vector3 = to_cov / cov_dist
		velocity.x = lerpf(velocity.x, pull_dir.x * pull_spd, minf(delta * 8.0, 1.0))
		velocity.z = lerpf(velocity.z, pull_dir.z * pull_spd, minf(delta * 8.0, 1.0))
	else:
		velocity.x = lerpf(velocity.x, 0.0, minf(delta * 12.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, minf(delta * 12.0, 1.0))

	var flat_to: Vector3 = threat_pos - global_position
	flat_to.y = 0.0
	if flat_to.length_squared() > 0.05:
		_face_direction(flat_to.normalized(), delta, 7.5)

	if _reload_timer > 0.0 or suppression >= SUPPRESSION_THRESHOLD:
		_peek_active = false
		_peek_burst_fired = false
		_peek_timer = maxf(_peek_timer, randf_range(0.8, 1.4))
		_is_crouching = true
		return

	if _cover_hold_timer > 0.0:
		_cover_hold_timer = maxf(_cover_hold_timer - delta, 0.0)
	else:
		if not is_static and move_speed > 0.05 and _flank_cooldown <= 0.0:
			_flank_cooldown = randf_range(4.8, 7.6)
			if randf() < flank_bias * 0.45:
				if _try_begin_flank(threat_pos):
					return
		if _time_without_los > 6.5:
			_release_enemy_cover()
			_ai_state = AIState.ALERT
			_alert_timer = maxf(_alert_timer, 6.0)
			return
		_cover_hold_timer = randf_range(4.8, 8.8)

	# Explicit duck -> peek -> short burst -> duck cadence
	if not _peek_active:
		_is_crouching = true
		_peek_timer -= delta
		if _peek_timer <= 0.0:
			var can_peek: bool = false
			var stand_eye: Vector3 = global_position + Vector3(0.0, 1.54, 0.0)
			var eff_range: float = _get_effective_vision_range()
			if is_instance_valid(_current_target) and _is_valid_hostile(_current_target):
				if global_position.distance_to(_current_target.global_position) <= eff_range and _compute_vision_cone_mult(_current_target.global_position) > 0.0:
					var aim_pt: Vector3 = _get_target_aim_point(_current_target)
					if _has_los_from_point(stand_eye, _current_target, aim_pt):
						can_peek = true
						_has_target_los = true
						detection_meter = 1.0
						_last_known_target_pos = _current_target.global_position
						_has_last_known_pos = true
						_time_without_los = 0.0
			if not can_peek and _has_last_known_pos and global_position.distance_to(_last_known_target_pos) <= eff_range and _time_without_los < 5.0:
				can_peek = true
			if can_peek:
				_peek_active = true
				_peek_timer = randf_range(1.1, 1.8)
				_peek_burst_fired = false
				_is_crouching = false
				_burst_pause_timer = 0.0
				if fires_rockets:
					_burst_shots_left = 1
				elif weapon_id == GameConstants.WEAPON_RPD:
					_burst_shots_left = randi_range(4, 6)
				else:
					_burst_shots_left = randi_range(2, 4)
				_aim_acquire_timer = maxf(_aim_acquire_timer, minf(aim_acquire_sec, 0.24))
				_scan_timer = minf(_scan_timer, 0.04)
			else:
				_peek_timer = randf_range(1.4, 2.6)
	else:
		_is_crouching = false
		_peek_timer -= delta
		var h_spd: float = Vector2(velocity.x, velocity.z).length()
		if _crouch_blend < 0.42 and h_spd <= MAX_FIRE_MOVE_SPEED and _aim_acquire_timer <= 0.0 and not _peek_burst_fired:
			var fired: bool = false
			if is_instance_valid(_current_target) and _is_valid_hostile(_current_target) and _has_target_los and detection_meter >= 0.55:
				fired = _try_fire_at_point(_get_target_aim_point(_current_target), false, false, false)
			elif _has_last_known_pos and _blind_suppress_shots_left > 0 and _time_without_los < 2.2 and not fires_rockets:
				fired = _try_fire_at_point(_last_known_target_pos + Vector3(0.0, 1.0, 0.0), false, false, true)
				if fired:
					_blind_suppress_shots_left -= 1
			if fired and (_burst_pause_timer > 0.0 or _reload_timer > 0.0):
				_peek_burst_fired = true
		if _peek_burst_fired or _peek_timer <= 0.0 or _blocked_shot_streak >= 3:
			var was_blocked: bool = _blocked_shot_streak >= 3
			_peek_active = false
			_peek_burst_fired = false
			_peek_timer = randf_range(1.5, 2.7)
			_is_crouching = true
			if was_blocked:
				_blocked_shot_streak = 0
				_cover_hold_timer = 0.0
				_flank_cooldown = 0.0
				var bad_id: int = _claimed_cover_id
				if not _try_seek_cover(threat_pos, global_position, COVER_SEARCH_RADIUS, bad_id, true):
					_release_enemy_cover()
					_cover_seek_cooldown = 2.6
					_ai_state = AIState.ENGAGE if (is_instance_valid(_current_target) and _has_target_los) else AIState.ALERT
				return


func _process_flank_state(delta: float) -> void:
	_is_crouching = false
	_is_prone = false
	_flank_timer -= delta
	var to_flank: Vector3 = _flank_target_pos - global_position
	to_flank.y = 0.0
	var dist_to_pt: float = to_flank.length()

	if is_static or _flank_timer <= 0.0 or dist_to_pt < 1.5:
		if _flank_has_cover and _has_claimed_cover and dist_to_pt <= 1.8:
			_enter_in_cover()
		elif is_instance_valid(_current_target) and _has_target_los and detection_meter >= 1.0:
			_enter_combat_or_cover(_current_target.global_position)
		else:
			if _flank_has_cover and dist_to_pt > 1.8:
				_release_enemy_cover()
			_flank_has_cover = false
			_ai_state = AIState.ALERT
		return

	var move_dir: Vector3 = _avoid_immediate_obstacle(to_flank.normalized())
	_face_direction(move_dir, delta, 9.0)
	var sprint_spd: float = move_speed * 1.18
	velocity.x = lerpf(velocity.x, move_dir.x * sprint_spd, minf(delta * 8.5, 1.0))
	velocity.z = lerpf(velocity.z, move_dir.z * sprint_spd, minf(delta * 8.5, 1.0))
	# Strict no run-and-gun: never fire while sprinting to a flank position


func _process_suppressed_state(delta: float) -> void:
	_is_crouching = true
	_is_prone = false
	_peek_active = false
	velocity.x = lerpf(velocity.x, 0.0, minf(delta * 10.0, 1.0))
	velocity.z = lerpf(velocity.z, 0.0, minf(delta * 10.0, 1.0))

	# If suppressed while caught in the open (after brief initial flinch), scramble to nearest cover
	if not is_static and not _is_at_claimed_cover() and _suppression_hold_timer < 1.05 and _cover_seek_cooldown <= 0.0 and _has_last_known_pos:
		if _try_seek_cover(_last_known_target_pos, global_position, COVER_SEARCH_RADIUS, -1, true):
			_cover_seek_cooldown = 2.2
			return
		_cover_seek_cooldown = 1.6

	# ZERO WALLHACK: face last known position (or visible target); stay pinned and do NOT fire while suppressed
	var look_pos: Vector3 = _last_known_target_pos
	if _has_target_los and is_instance_valid(_current_target):
		look_pos = _current_target.global_position
	if _has_last_known_pos or _has_target_los:
		var flat_to: Vector3 = look_pos - global_position
		flat_to.y = 0.0
		if flat_to.length() > 0.1:
			_face_direction(flat_to.normalized(), delta, 4.5)


func _process_evade_grenade_state(delta: float) -> void:
	_is_prone = false
	_peek_active = false
	_peek_burst_fired = false
	_evade_timer -= delta

	if _evade_timer <= 0.0:
		_evade_grenade_id = -1
		var had_cov: bool = _evade_has_cover
		_evade_has_cover = false
		if had_cov and _has_claimed_cover and _is_at_claimed_cover():
			_enter_in_cover(0.45)
		elif is_instance_valid(_current_target) and _has_target_los and detection_meter >= 1.0:
			_enter_combat_or_cover(_current_target.global_position)
		elif _has_last_known_pos:
			_enter_combat_or_cover(_last_known_target_pos)
		else:
			_ai_state = AIState.ALERT if _alert_timer > 0.0 else AIState.PATROL
		return

	var to_esc: Vector3 = _evade_target_pos - global_position
	to_esc.y = 0.0
	var dist_esc: float = to_esc.length()
	var dist_from_gren: float = Vector2(global_position.x - _evade_grenade_pos.x, global_position.z - _evade_grenade_pos.z).length()

	if dist_esc <= 1.25 or (not _evade_has_cover and dist_from_gren >= _evade_grenade_radius + 4.5):
		_is_crouching = true
		velocity.x = lerpf(velocity.x, 0.0, minf(delta * 12.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, minf(delta * 12.0, 1.0))
		return

	_is_crouching = false
	var move_dir: Vector3 = _avoid_immediate_obstacle(to_esc.normalized())
	_face_direction(move_dir, delta, 11.0)
	var sprint_spd: float = move_speed * 1.24
	velocity.x = lerpf(velocity.x, move_dir.x * sprint_spd, minf(delta * 10.5, 1.0))
	velocity.z = lerpf(velocity.z, move_dir.z * sprint_spd, minf(delta * 10.5, 1.0))


func _has_sibling_flanking_side(cand_pos: Vector3, side_sign: float, radius: float = 6.0) -> bool:
	if not is_inside_tree():
		return false
	var tree: SceneTree = get_tree()
	if tree == null:
		return false
	var r_sq: float = radius * radius
	for n in tree.get_nodes_in_group("enemy"):
		if n == self or not is_instance_valid(n) or not (n is Node3D):
			continue
		if not n.has_method("get_ai_state") or int(n.call("get_ai_state")) != AIState.FLANK:
			continue
		var sib_side: float = float(n.call("get_active_flank_side")) if n.has_method("get_active_flank_side") else 0.0
		var same_side: bool = (absf(sib_side - side_sign) < 0.25)
		var sib_target: Vector3 = n.call("get_flank_target_pos") as Vector3 if n.has_method("get_flank_target_pos") else (n as Node3D).global_position
		var dx_t: float = sib_target.x - cand_pos.x
		var dz_t: float = sib_target.z - cand_pos.z
		if (dx_t * dx_t + dz_t * dz_t) <= r_sq:
			return true
		if same_side:
			var n3d: Node3D = n as Node3D
			var dx_p: float = n3d.global_position.x - global_position.x
			var dz_p: float = n3d.global_position.z - global_position.z
			if (dx_p * dx_p + dz_p * dz_p) <= r_sq:
				return true
	return false


func _compute_grenade_escape_target(grenade_pos: Vector3, safe_radius: float) -> Dictionary:
	var away: Vector3 = Vector3(global_position.x - grenade_pos.x, 0.0, global_position.z - grenade_pos.z)
	var away_dir: Vector3 = away.normalized() if away.length_squared() > 0.01 else Vector3(-global_transform.basis.z.x, 0.0, -global_transform.basis.z.z).normalized()
	if away_dir.length_squared() < 0.01:
		away_dir = Vector3.BACK
	var safe_dist: float = safe_radius + 4.8

	# 1. Prefer safe non-occupied tactical cover outside blast radius via read-only probe + commit
	if is_instance_valid(_level_builder) and _level_builder.has_method("find_best_cover_near") and _level_builder.has_method("claim_cover_id"):
		var threat_ref: Vector3 = _last_known_target_pos if _has_last_known_pos else grenade_pos
		var probe_angles: Array[float] = [0.0, 35.0, -35.0]
		for ang_deg in probe_angles:
			var rot_dir: Vector3 = away_dir.rotated(Vector3.UP, deg_to_rad(ang_deg))
			var search_anchor: Vector3 = grenade_pos + rot_dir * safe_dist
			var raw: Variant = _level_builder.call("find_best_cover_near", search_anchor, threat_ref, 10.0, "", -1)
			if raw is Dictionary and not (raw as Dictionary).is_empty():
				var d: Dictionary = raw as Dictionary
				var pos_v: Variant = d.get("pos", null)
				var cid: int = int(d.get("id", -1))
				if pos_v is Vector3 and cid > 0:
					var cpos: Vector3 = pos_v as Vector3
					var g_dist: float = Vector2(cpos.x - grenade_pos.x, cpos.z - grenade_pos.z).length()
					if cpos.is_finite() and g_dist >= safe_radius + 4.5:
						if bool(_level_builder.call("claim_cover_id", cid, _get_cover_claimer_id())):
							var cnrm_v: Variant = d.get("normal", Vector3.BACK)
							var cnrm: Vector3 = cnrm_v as Vector3 if cnrm_v is Vector3 else Vector3.BACK
							_has_claimed_cover = true
							_claimed_cover_id = cid
							_claimed_cover_pos = cpos
							_claimed_cover_normal = Vector3(cnrm.x, 0.0, cnrm.z).normalized() if Vector3(cnrm.x, 0.0, cnrm.z).length_squared() > 0.001 else Vector3.BACK
							_claimed_cover_height = float(d.get("height", 1.2))
							_claimed_cover_type = str(d.get("cover_type", ""))
							_blocked_shot_streak = 0
							return {"pos": cpos, "has_cover": true}

	# 2. Fallback: cleanest unobstructed ground point >= blast_radius + 4.5m away snapped to terrain
	var world: World3D = get_world_3d()
	var space: PhysicsDirectSpaceState3D = world.direct_space_state if world != null else null
	var best_pt: Vector3 = grenade_pos + away_dir * safe_dist
	var best_clear: float = -1.0
	var dir_angles: Array[float] = [0.0, 35.0, -35.0, 75.0, -75.0]
	for ang_deg in dir_angles:
		var cand_dir: Vector3 = away_dir.rotated(Vector3.UP, deg_to_rad(ang_deg))
		var cand: Vector3 = grenade_pos + cand_dir * safe_dist
		var cy: float = global_position.y
		if is_instance_valid(_level_builder) and _level_builder.has_method("get_terrain_height"):
			cy = float(_level_builder.call("get_terrain_height", cand.x, cand.z)) + 0.08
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
		var clr: float = Vector2(hp.x - grenade_pos.x, hp.z - grenade_pos.z).length()
		if clr > best_clear:
			best_clear = clr
			best_pt = Vector3(hp.x, cy, hp.z) - cand_dir * 0.9
	return {"pos": best_pt, "has_cover": false}


func _try_begin_flank(anchor_pos: Vector3) -> bool:
	var to_target: Vector3 = anchor_pos - global_position
	to_target.y = 0.0
	if to_target.length_squared() < 1.0:
		return false
	var fwd: Vector3 = to_target.normalized()
	var right: Vector3 = Vector3(-fwd.z, 0.0, fwd.x)

	var preferred_side: float = -_flank_side
	var side_order: Array[float] = [-1.0, 1.0]
	var prev_cover_id: int = _claimed_cover_id

	# Evaluate BOTH left (-1.0) and right (+1.0) lateral cover via non-mutating read-only probe,
	# skipping sides where a sibling enemy is already flanking within 6.0m, then commit best via claim_cover_id().
	if is_instance_valid(_level_builder) and _level_builder.has_method("find_best_cover_near") and _level_builder.has_method("claim_cover_id"):
		var best_cand: Dictionary = {}
		var best_side: float = preferred_side
		var best_score: float = -999999.0

		for s in side_order:
			var lat_anchor: Vector3 = global_position + right * (FLANK_LATERAL_DIST * s) + fwd * randf_range(1.5, 5.0)
			var raw: Variant = _level_builder.call("find_best_cover_near", lat_anchor, anchor_pos, 12.0, "", prev_cover_id)
			if not (raw is Dictionary) or (raw as Dictionary).is_empty():
				continue
			var d: Dictionary = raw as Dictionary
			var pos_v: Variant = d.get("pos", null)
			var cid: int = int(d.get("id", -1))
			if not (pos_v is Vector3) or cid <= 0:
				continue
			var cpos: Vector3 = pos_v as Vector3
			if not cpos.is_finite():
				continue
			var hop_d: float = Vector2(cpos.x - global_position.x, cpos.z - global_position.z).length()
			if hop_d < 3.5:
				continue
			if _has_sibling_flanking_side(cpos, s, 6.0):
				continue

			var dist_to_threat: float = Vector2(cpos.x - anchor_pos.x, cpos.z - anchor_pos.z).length()
			var range_err: float = absf(dist_to_threat - preferred_range)
			var score: float = 40.0 - range_err * 0.65 - absf(hop_d - FLANK_LATERAL_DIST) * 0.45
			if absf(s - preferred_side) < 0.1:
				score += 2.5
			if score > best_score:
				best_score = score
				best_cand = d
				best_side = s

		if not best_cand.is_empty():
			var chosen_cid: int = int(best_cand.get("id", -1))
			if bool(_level_builder.call("claim_cover_id", chosen_cid, _get_cover_claimer_id())):
				var chosen_pos: Vector3 = best_cand.get("pos", Vector3.ZERO) as Vector3
				var cnrm_v: Variant = best_cand.get("normal", Vector3.BACK)
				var cnrm: Vector3 = cnrm_v as Vector3 if cnrm_v is Vector3 else Vector3.BACK
				_has_claimed_cover = true
				_claimed_cover_id = chosen_cid
				_claimed_cover_pos = chosen_pos
				_claimed_cover_normal = Vector3(cnrm.x, 0.0, cnrm.z).normalized() if Vector3(cnrm.x, 0.0, cnrm.z).length_squared() > 0.001 else Vector3.BACK
				_claimed_cover_height = float(best_cand.get("height", 1.2))
				_claimed_cover_type = str(best_cand.get("cover_type", ""))
				_blocked_shot_streak = 0

				var hop_dist: float = Vector2(chosen_pos.x - global_position.x, chosen_pos.z - global_position.z).length()
				_flank_side = best_side
				_active_flank_side = best_side
				_flank_target_pos = chosen_pos
				_flank_has_cover = true
				_flank_timer = clampf(hop_dist / maxf(move_speed, 2.0) + 2.8, 3.8, 7.5)
				_peek_active = false
				_ai_state = AIState.FLANK
				_flank_maneuvers_count += 1
				return true

	var world: World3D = get_world_3d()
	var space: PhysicsDirectSpaceState3D = world.direct_space_state if world != null else null
	var fallback_order: Array[float] = [preferred_side, -preferred_side]

	for s in fallback_order:
		var cand: Vector3 = global_position + right * (FLANK_LATERAL_DIST * s) + fwd * randf_range(1.5, 4.5)
		if _has_sibling_flanking_side(cand, s, 6.0):
			continue
		if space != null:
			var probe_from: Vector3 = global_position + Vector3(0.0, 0.9, 0.0)
			var probe_to: Vector3 = cand + Vector3(0.0, 0.9, 0.0)
			var pq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				probe_from,
				probe_to,
				GameConstants.LAYER_WORLD_STATIC | GameConstants.LAYER_DESTRUCTIBLE
			)
			pq.exclude = [get_rid()]
			var phit: Dictionary = space.intersect_ray(pq)
			if not phit.is_empty():
				var hp: Vector3 = phit.get("position", cand) as Vector3
				if hp.distance_to(probe_from) < 3.5:
					continue
				cand = Vector3(hp.x, global_position.y, hp.z) - (cand - global_position).normalized() * 1.1
		_release_enemy_cover()
		_flank_side = s
		_active_flank_side = s
		_flank_target_pos = cand
		_flank_has_cover = false
		_flank_timer = 4.0
		_peek_active = false
		_ai_state = AIState.FLANK
		_flank_maneuvers_count += 1
		return true

	return false


func _avoid_immediate_obstacle(desired_dir: Vector3) -> Vector3:
	var world: World3D = get_world_3d()
	if world == null or world.direct_space_state == null:
		return desired_dir
	var from_p: Vector3 = global_position + Vector3(0.0, 0.75, 0.0)
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from_p,
		from_p + desired_dir * 1.45,
		GameConstants.LAYER_WORLD_STATIC | GameConstants.LAYER_DESTRUCTIBLE | GameConstants.LAYER_VEHICLE
	)
	q.exclude = [get_rid()]
	if world.direct_space_state.intersect_ray(q).is_empty():
		return desired_dir
	var side_dir: Vector3 = Vector3(-desired_dir.z * _flank_side, 0.0, desired_dir.x * _flank_side)
	return (desired_dir * 0.35 + side_dir * 0.85).normalized()


# --- Realistic Physical Ballistic Burst Fire, Rockets & Mortar Crew ---

func _try_fire_burst(is_suppressed: bool, is_flanking: bool) -> void:
	var h_spd: float = Vector2(velocity.x, velocity.z).length()
	if (
		h_spd > MAX_FIRE_MOVE_SPEED
		or _reload_timer > 0.0
		or _ai_state == AIState.SEEK_COVER
		or _ai_state == AIState.FLANK
		or _ai_state == AIState.SUPPRESSED
		or _ai_state == AIState.EVADE_GRENADE
		or _evade_timer > 0.0
		or (_ai_state == AIState.IN_COVER and not _peek_active)
	):
		return
	if not is_instance_valid(_current_target):
		return
	var target_aim: Vector3 = _get_target_aim_point(_current_target)
	_try_fire_at_point(target_aim, is_suppressed, is_flanking, false)


func _try_fire_at_point(target_aim: Vector3, is_suppressed: bool, is_flanking: bool, is_blind_lkp: bool) -> bool:
	var h_spd: float = Vector2(velocity.x, velocity.z).length()
	if (
		h_spd > MAX_FIRE_MOVE_SPEED
		or _reload_timer > 0.0
		or _ai_state == AIState.SEEK_COVER
		or _ai_state == AIState.FLANK
		or _ai_state == AIState.SUPPRESSED
		or _ai_state == AIState.EVADE_GRENADE
		or _evade_timer > 0.0
		or (_ai_state == AIState.IN_COVER and not _peek_active)
	):
		return false
	if _fire_cooldown > 0.0 or _burst_pause_timer > 0.0:
		return false

	if _burst_shots_left <= 0:
		if fires_rockets:
			_burst_shots_left = 1
		elif weapon_id == GameConstants.WEAPON_RPD:
			_burst_shots_left = clampi(burst_len, 4, 6)
		else:
			_burst_shots_left = clampi(burst_len, 1, 4)

	var muzzle_pos: Vector3 = _get_muzzle_world_pos()
	var to_aim: Vector3 = target_aim - muzzle_pos
	var aim_dist: float = to_aim.length()
	var base_dir: Vector3 = to_aim / aim_dist if aim_dist > 0.03 else -global_transform.basis.z.normalized()

	# Muzzle-clearance raycast: do not shoot into own sandbag/cover!
	var world: World3D = get_world_3d()
	if world != null and world.direct_space_state != null:
		var check_dist: float = minf(MUZZLE_CLEARANCE_DIST, maxf(aim_dist - 0.15, 0.12))
		var clear_mask: int = GameConstants.LAYER_WORLD_STATIC | GameConstants.LAYER_DESTRUCTIBLE
		var cq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(muzzle_pos, muzzle_pos + base_dir * check_dist, clear_mask)
		cq.exclude = [get_rid()]
		if not world.direct_space_state.intersect_ray(cq).is_empty():
			var raised_muzzle: Vector3 = muzzle_pos + Vector3(0.0, MUZZLE_PEEK_RAISE_Y, 0.0)
			var raised_to: Vector3 = target_aim - raised_muzzle
			var raised_dir: Vector3 = raised_to.normalized() if raised_to.length_squared() > 0.001 else base_dir
			var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(raised_muzzle, raised_muzzle + raised_dir * check_dist, clear_mask)
			rq.exclude = [get_rid()]
			if not world.direct_space_state.intersect_ray(rq).is_empty():
				_blocked_shot_streak += 1
				_fire_cooldown = maxf(_fire_cooldown, 0.25)
				return false
			muzzle_pos = raised_muzzle
			base_dir = raised_dir
			_is_crouching = false
	_blocked_shot_streak = 0

	# Realistic spread: slightly wider on first exposure, tightens over 2.5s if target stays exposed in open!
	var exposure_t: float = clampf(_target_exposure_time / 2.5, 0.0, 1.0)
	var exposure_mult: float = lerpf(1.35, 0.78, exposure_t)
	var base_spread_deg: float = lerpf(6.5, 1.6, clampf(accuracy, 0.1, 0.99)) * exposure_mult
	if is_suppressed:
		base_spread_deg *= 3.0
	elif is_blind_lkp:
		base_spread_deg *= 2.2
	elif is_flanking:
		base_spread_deg *= 1.55

	var spread_rad: float = deg_to_rad(base_spread_deg)
	var right_v: Vector3 = base_dir.cross(Vector3.UP)
	right_v = right_v.normalized() if right_v.length_squared() > 0.001 else Vector3.RIGHT
	var up_v: Vector3 = right_v.cross(base_dir).normalized()
	var rand_ang: float = randf() * TAU
	var rand_rad: float = sqrt(randf()) * spread_rad
	var shot_dir: Vector3 = (base_dir + right_v * (cos(rand_ang) * rand_rad) + up_v * (sin(rand_ang) * rand_rad)).normalized()

	_fire_anim_timer = 0.26
	if is_instance_valid(rig_animator):
		rig_animator.apply_recoil_kick(0.09 if fires_rockets else 0.05)
		rig_animator.play_state("aim_fire", 0.06, true)

	var effective_interval: float = fire_rate * (2.0 if is_suppressed else 1.0)
	_fire_cooldown = maxf(effective_interval, 0.08)
	_burst_shots_left -= 1
	if _burst_shots_left <= 0:
		_burst_pause_timer = burst_pause * randf_range(0.85, 1.25) * (1.6 if is_suppressed else 1.0)
		_burst_shots_left = maxi(burst_len, 1)

	if not fires_rockets:
		_mag_ammo -= 1
		if _mag_ammo <= 0:
			_reload_timer = RELOAD_DURATION
			_burst_shots_left = 0

	var vfx_weapon_id: String = "dshk" if archetype_id == "kr_dshk_gunner" else weapon_id
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("weapon_fired", vfx_weapon_id, muzzle_pos, shot_dir, false)

	var au: Node = _audio()
	if au != null and au.has_method("play_weapon_shot"):
		au.call("play_weapon_shot", vfx_weapon_id, muzzle_pos, false)

	if fires_rockets:
		_fire_b40_rocket(muzzle_pos, shot_dir)
	else:
		_fire_ballistic_round(muzzle_pos, shot_dir)
	return true


func _fire_b40_rocket(muzzle_pos: Vector3, shot_dir: Vector3) -> void:
	var ballistics: ProjectileBallistics = _resolve_ballistics()
	if ballistics == null:
		return
	var launch_pos: Vector3 = muzzle_pos + shot_dir * 0.55
	ballistics.spawn_rocket(
		launch_pos,
		shot_dir,
		46.0,
		weapon_damage,
		5.8,
		GameConstants.FACTION_KR,
		display_name,
		weapon_display_name
	)


func _fire_ballistic_round(muzzle_pos: Vector3, shot_dir: Vector3) -> void:
	_shot_counter += 1
	var is_tracer: bool = (_shot_counter % 4 == 0) or archetype_id == "kr_rpd" or archetype_id == "kr_dshk_gunner"
	var bullet_speed: float = 285.0 if archetype_id == "kr_dshk_gunner" else 255.0

	# Preferred: real physical ballistic bullet via ProjectileBallistics.spawn_bullet
	var ballistics: ProjectileBallistics = _resolve_ballistics()
	if ballistics != null and ballistics.has_method("spawn_bullet"):
		var pen_power: float = 1.6 if archetype_id == "kr_dshk_gunner" else (1.2 if weapon_id == GameConstants.WEAPON_RPD else 1.0)
		var vfx_wid: String = "dshk" if archetype_id == "kr_dshk_gunner" else weapon_id
		ballistics.call(
			"spawn_bullet",
			muzzle_pos,
			shot_dir,
			bullet_speed,
			weapon_damage,
			1.8,
			self,
			GameConstants.FACTION_KR,
			vfx_wid,
			weapon_display_name,
			is_tracer,
			false,
			muzzle_pos,
			pen_power,
			sight_range + 40.0
		)
		return

	# Clean fallback raycast when ProjectileBallistics.spawn_bullet is absent
	var world: World3D = get_world_3d()
	if world == null or world.direct_space_state == null:
		return

	var max_dist: float = sight_range + 28.0
	var end_pos: Vector3 = muzzle_pos + shot_dir * max_dist
	var hit_mask: int = (
		GameConstants.LAYER_WORLD_STATIC
		| GameConstants.LAYER_DESTRUCTIBLE
		| GameConstants.LAYER_PLAYER
		| GameConstants.LAYER_SQUAD_ALLY
		| GameConstants.LAYER_VEHICLE
		| GameConstants.LAYER_PROJECTILE_HITBOX
	)
	var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(muzzle_pos, end_pos, hit_mask)
	rq.collide_with_bodies = true
	rq.collide_with_areas = true
	rq.exclude = [get_rid()]

	var hit: Dictionary = world.direct_space_state.intersect_ray(rq)
	var seg_end: Vector3 = end_pos
	var hit_player_directly: bool = false

	if not hit.is_empty():
		var hit_pos: Vector3 = hit.get("position", end_pos) as Vector3
		var hit_normal: Vector3 = hit.get("normal", Vector3.UP) as Vector3
		seg_end = hit_pos
		var col_obj: Object = hit.get("collider", null)
		if col_obj is Node:
			var col_node: Node = col_obj as Node
			var root_target: Node = _resolve_target_node(col_node)
			var comp: DamageableComponent = _find_damageable(col_node)
			if comp == null and root_target != null:
				comp = _find_damageable(root_target)

			var eb: Node = _eb()
			if comp != null and comp.faction != GameConstants.FACTION_KR:
				comp.apply_damage(
					weapon_damage,
					GameConstants.DamageType.BALLISTIC,
					GameConstants.HitZone.TORSO,
					hit_pos,
					muzzle_pos,
					display_name,
					weapon_display_name
				)
				if root_target != null and root_target.is_in_group("player"):
					hit_player_directly = true
					if root_target.has_method("add_suppression"):
						root_target.call("add_suppression", suppression_power * 1.15)
					if root_target.has_method("apply_camera_shake"):
						root_target.call("apply_camera_shake", 0.14)
				if eb != null:
					var mat_t: int = GameConstants.SurfaceMaterial.METAL if (root_target != null and root_target.is_in_group("vehicle")) else GameConstants.SurfaceMaterial.FLESH
					eb.emit_signal("bullet_impact", hit_pos, hit_normal, mat_t, false)
			elif root_target != null and (root_target.is_in_group("destructible") or root_target.has_method("apply_damage")):
				_invoke_destructible_damage(root_target, weapon_damage * 0.8, GameConstants.DamageType.BALLISTIC, hit_pos, muzzle_pos)
				if eb != null:
					eb.emit_signal("bullet_impact", hit_pos, hit_normal, GameConstants.SurfaceMaterial.WOOD, false)
			else:
				if eb != null:
					eb.emit_signal("bullet_impact", hit_pos, hit_normal, GameConstants.SurfaceMaterial.DIRT, false)

	if not hit_player_directly:
		_check_player_bullet_whiz(muzzle_pos, seg_end)


func _check_player_bullet_whiz(seg_start: Vector3, seg_end: Vector3) -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var players: Array[Node] = tree.get_nodes_in_group("player")
	for p in players:
		if not (p is Node3D) or not is_instance_valid(p):
			continue
		var p3d: Node3D = p as Node3D
		var head_pos: Vector3 = p3d.global_position + Vector3(0.0, 1.5, 0.0)
		var closest: Vector3 = _closest_point_on_segment(seg_start, seg_end, head_pos)
		var dist: float = closest.distance_to(head_pos)
		if dist <= NEAR_MISS_WHIZ_DIST:
			if p3d.has_method("add_suppression"):
				var prox_scale: float = clampf(1.0 - (dist / NEAR_MISS_WHIZ_DIST) * 0.5, 0.45, 1.0)
				p3d.call("add_suppression", suppression_power * prox_scale)
			if _whiz_cooldown <= 0.0:
				_whiz_cooldown = 0.28
				_call_audio_pos("play_bullet_whiz", closest)


func _update_mortar_crew(delta: float) -> void:
	if not calls_mortar or is_dead or _ai_state == AIState.SUPPRESSED:
		return
	# Fair zero-cheat: mortar crew only fires if alerted/engaged with a confirmed last-known position!
	if _ai_state == AIState.PATROL or not _has_last_known_pos:
		return

	var dist_to_lkp: float = global_position.distance_to(_last_known_target_pos)
	if dist_to_lkp > 95.0 or dist_to_lkp < 11.0:
		return

	_mortar_snapshot_timer -= delta
	if _mortar_snapshot_timer <= 0.0:
		_mortar_snapshot_timer = 3.0
		_mortar_queued_pos = _last_known_target_pos
		_mortar_pos_ready = true

	_mortar_timer -= delta
	if _mortar_timer <= 0.0 and _mortar_pos_ready:
		_mortar_timer = mortar_interval * randf_range(0.88, 1.18)
		var ballistics: ProjectileBallistics = _resolve_ballistics()
		if ballistics != null:
			var scatter: Vector3 = Vector3(randf_range(-4.5, 4.5), 0.0, randf_range(-4.5, 4.5))
			var impact_pt: Vector3 = _mortar_queued_pos + scatter
			ballistics.spawn_artillery_shell(impact_pt, 2.5, 90.0, 7.5, "Cối 82mm địch")


# --- Movement, Gravity, Skeletal Animation & Live Bone-Tracked HeadHitbox ---

func _apply_movement_and_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif velocity.y < 0.0:
		velocity.y = -0.1

	if is_static:
		velocity.x = 0.0
		velocity.z = 0.0
		_hit_knockback_vel = Vector3.ZERO
	elif _hit_stagger_timer > 0.0 or _hit_knockback_vel.length_squared() > 0.0001:
		_stagger_voluntary_xz = Vector2(velocity.x, velocity.z)
		_stagger_vel_active = true
		if _hit_stagger_timer > 0.0:
			var brake_mult: float = lerpf(1.0, 0.28, get_hit_stagger_ratio())
			velocity.x *= brake_mult
			velocity.z *= brake_mult
		if _hit_knockback_vel.length_squared() > 0.0001:
			velocity.x += _hit_knockback_vel.x
			velocity.z += _hit_knockback_vel.z
			_hit_knockback_vel *= exp(-11.0 * delta)
			if _hit_knockback_vel.length_squared() < 0.0004:
				_hit_knockback_vel = Vector3.ZERO

	move_and_slide()
	if _stagger_vel_active and is_on_wall():
		_stagger_voluntary_xz *= 0.5


func _sync_hitboxes_and_animate(delta: float) -> void:
	var want_crouch: bool = (
		_ai_state == AIState.SUPPRESSED
		or (_ai_state == AIState.IN_COVER and not _peek_active)
		or _is_crouching
		or _reload_timer > 0.0
		or (calls_mortar and _ai_state != AIState.FLANK and _ai_state != AIState.SEEK_COVER and _ai_state != AIState.EVADE_GRENADE)
	)
	var target_crouch: float = 1.0 if want_crouch else 0.0
	_crouch_blend = move_toward(_crouch_blend, target_crouch, delta * 5.2)

	# Sync body capsule height to stance (standing / crouching / prone)
	if is_instance_valid(_body_capsule) and is_instance_valid(_body_col_shape):
		var h: float = PRONE_CAPSULE_HEIGHT if _is_prone else lerpf(STAND_CAPSULE_HEIGHT, CROUCH_CAPSULE_HEIGHT, _crouch_blend)
		_body_capsule.height = h
		_body_col_shape.position.y = h * 0.5

	# Drive 14-clip skeletal animation cleanly
	if is_instance_valid(rig_animator):
		var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
		if _flinch_timer > 0.0:
			rig_animator.play_state("hit_flinch", 0.06)
		elif _reload_timer > 0.0:
			rig_animator.play_state("reload", 0.14)
		elif _ai_state == AIState.SUPPRESSED:
			rig_animator.play_state("suppressed_duck", 0.12)
		elif _ai_state == AIState.EVADE_GRENADE:
			rig_animator.play_state("run_combat" if horiz_speed > 0.30 else "suppressed_duck", 0.12)
		elif _is_prone:
			rig_animator.play_state("prone_crawl" if horiz_speed > 0.25 else "prone_idle", 0.16)
		elif _fire_anim_timer > 0.0 and horiz_speed < 3.4:
			rig_animator.play_state("aim_fire", 0.08)
		elif horiz_speed > 0.30:
			if want_crouch:
				rig_animator.play_state("crouch_walk", 0.14)
			elif _ai_state == AIState.FLANK or _ai_state == AIState.SEEK_COVER or horiz_speed > maxf(move_speed * 0.85, 3.8):
				rig_animator.play_state("run_combat", 0.14)
			else:
				rig_animator.play_state("walk_tactical", 0.16)
		elif want_crouch:
			rig_animator.play_state("crouch_idle", 0.16)
		elif (_ai_state == AIState.ENGAGE or (_ai_state == AIState.IN_COVER and _peek_active)) and (_has_target_los or _aim_acquire_timer > 0.0):
			rig_animator.play_state("aim_fire", 0.14)
		else:
			rig_animator.play_state("idle_ready", 0.18)

	# Keep dedicated HeadHitbox locked directly onto the live animated skeletal head bone!
	if is_instance_valid(_head_hitbox):
		var head_world: Vector3 = get_eye_world_pos()
		if is_inside_tree():
			_head_hitbox.position = to_local(head_world)
		else:
			_head_hitbox.position = Vector3(0.0, lerpf(1.56, 1.12, _crouch_blend), -0.06 * _crouch_blend)


func _process_dead(delta: float) -> void:
	if is_retired:
		return
	if is_static:
		_death_knockback_vel = Vector3.ZERO
		_death_slide_timer = 0.0
	elif _death_slide_timer > 0.0 and _death_knockback_vel.length_squared() > 0.01:
		_death_slide_timer = maxf(_death_slide_timer - delta, 0.0)
		var step: Vector3 = Vector3(_death_knockback_vel.x, 0.0, _death_knockback_vel.z) * delta
		var step_len: float = step.length()
		if step_len > 0.0005:
			var step_dir: Vector3 = step / step_len
			var blocked: bool = false
			var world: World3D = get_world_3d()
			if world != null and world.direct_space_state != null:
				var probe_from: Vector3 = global_position + Vector3(0.0, 0.55, 0.0)
				var probe_to: Vector3 = probe_from + step_dir * (step_len + CAPSULE_RADIUS + 0.12)
				var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
					probe_from,
					probe_to,
					GameConstants.MASK_PLAYER_MOVE
				)
				q.exclude = [get_rid()]
				if not world.direct_space_state.intersect_ray(q).is_empty():
					blocked = true
					_death_knockback_vel = Vector3.ZERO
					_death_slide_timer = 0.0
			if not blocked:
				var next_pos: Vector3 = global_position + step
				if is_instance_valid(_level_builder):
					var inside_interior: bool = false
					if _level_builder.has_method("is_point_inside_enterable"):
						var cur_ent: String = str(_level_builder.call("is_point_inside_enterable", global_position + Vector3(0.0, 0.5, 0.0)))
						var nxt_ent: String = str(_level_builder.call("is_point_inside_enterable", next_pos + Vector3(0.0, 0.5, 0.0)))
						inside_interior = (cur_ent != "" or nxt_ent != "")
					if not inside_interior:
						var has_ground_y: bool = false
						var ground_y: float = next_pos.y
						if _level_builder.has_method("get_terrain_height"):
							ground_y = float(_level_builder.call("get_terrain_height", next_pos.x, next_pos.z))
							has_ground_y = true
						elif _level_builder.has_method("get_terrain_height_at"):
							ground_y = float(_level_builder.call("get_terrain_height_at", next_pos.x, next_pos.z))
							has_ground_y = true
						if has_ground_y and (next_pos.y < ground_y or (next_pos.y - ground_y) <= 1.25):
							next_pos.y = ground_y
				global_position = next_pos
		_death_knockback_vel *= exp(-8.5 * delta)
		if _death_slide_timer <= 0.0 or _death_knockback_vel.length_squared() <= 0.01:
			_death_knockback_vel = Vector3.ZERO
			_death_slide_timer = 0.0
	elif _death_knockback_vel != Vector3.ZERO:
		_death_knockback_vel = Vector3.ZERO

	if _death_cleanup_timer > 0.0:
		_death_cleanup_timer -= delta
		if _death_cleanup_timer <= DEATH_FADE_DURATION and is_instance_valid(rig_animator):
			var alpha: float = clampf(_death_cleanup_timer / DEATH_FADE_DURATION, 0.0, 1.0)
			rig_animator.set_fade_alpha(alpha)
		if _death_cleanup_timer <= 0.0:
			queue_free()


# --- Damage & Death Callbacks ---

func _on_damaged(
	amount: float,
	damage_type: int,
	hit_zone: int,
	_world_pos: Vector3,
	attacker_pos: Vector3,
	_attacker_name: String,
	_weapon_name: String
) -> void:
	if is_dead:
		return
	var is_hs: bool = (hit_zone == GameConstants.HitZone.HEAD)
	_flinch_timer = maxf(_flinch_timer, 0.30 if is_hs else 0.24)
	_last_hit_origin = attacker_pos
	_has_hit_origin = true

	var caliber_w: float = clampf(amount / 38.0, 0.75, 1.6)
	var hit_is_lethal: bool = is_instance_valid(damageable) and damageable.is_dead
	if not hit_is_lethal and _hit_stagger_timer <= 0.05:
		var fallback_dir: Vector3 = Vector3(global_position.x - attacker_pos.x, 0.0, global_position.z - attacker_pos.z)
		apply_bullet_stopping_impulse(fallback_dir, caliber_w, is_hs, false)

	var intensity_mult: float = clampf(caliber_w * (1.2 if is_hs else 1.0), 0.7, 1.5)
	if is_instance_valid(rig_animator):
		if rig_animator.has_method("trigger_hit_flinch"):
			rig_animator.call("trigger_hit_flinch", attacker_pos, is_hs, intensity_mult)
		else:
			rig_animator.play_state("hit_flinch", 0.06, true)
	var sup_add: float = 0.48 if damage_type != GameConstants.DamageType.BALLISTIC else clampf(amount * 0.008, 0.12, 0.30)
	add_suppression(sup_add)
	# Turns toward hit origin in ALERT; STILL requires physical LOS before shooting back!
	alert_to(attacker_pos)
	_alert_nearby_allies(attacker_pos, ALLY_ALERT_RADIUS)


func _on_died(attacker_name: String, killer_weapon_name: String, is_headshot: bool, _world_pos: Vector3) -> void:
	if is_dead:
		return
	is_dead = true
	_ai_state = AIState.DEAD
	_evade_grenade_id = -1
	_evade_timer = 0.0
	_evade_has_cover = false
	_active_flank_side = 0.0
	_release_enemy_cover()
	velocity = Vector3.ZERO
	_hit_stagger_timer = 0.0
	_hit_knockback_vel = Vector3.ZERO
	_stagger_vel_active = false
	_has_target_los = false
	detection_meter = 0.0
	_death_cleanup_timer = DEATH_CLEANUP_DELAY

	if is_static:
		_death_knockback_vel = Vector3.ZERO
		_death_slide_timer = 0.0
	elif _death_knockback_vel.length_squared() < 0.01 and _has_hit_origin:
		var away_dir: Vector3 = Vector3(global_position.x - _last_hit_origin.x, 0.0, global_position.z - _last_hit_origin.z)
		if away_dir.length_squared() > 0.0001:
			away_dir = away_dir.normalized()
		elif is_inside_tree():
			var back_v: Vector3 = Vector3(global_transform.basis.z.x, 0.0, global_transform.basis.z.z)
			away_dir = back_v.normalized() if back_v.length_squared() > 0.0001 else Vector3.BACK
		else:
			away_dir = Vector3.BACK
		var collapse_spd: float = 4.4 if is_headshot else 3.2
		_death_knockback_vel = away_dir * collapse_spd
		_death_slide_timer = 0.32

	# Choose death_front vs death_back from incoming hit direction relative to enemy forward!
	var death_clip: String = "death_back"
	if _has_hit_origin:
		var fwd: Vector3 = -global_transform.basis.z
		fwd.y = 0.0
		var to_attacker: Vector3 = _last_hit_origin - global_position
		to_attacker.y = 0.0
		if fwd.length_squared() > 0.001 and to_attacker.length_squared() > 0.001:
			# Shot from front/side falls onto back; shot from behind collapses forward face-down
			var behind_thresh: float = -0.25 if is_headshot else 0.0
			death_clip = "death_back" if fwd.normalized().dot(to_attacker.normalized()) >= behind_thresh else "death_front"
	elif _last_shot_dir.length_squared() > 0.001:
		var fwd2: Vector3 = -global_transform.basis.z
		fwd2.y = 0.0
		if fwd2.length_squared() > 0.001:
			var behind_thresh2: float = -0.25 if is_headshot else 0.0
			death_clip = "death_back" if fwd2.normalized().dot(-_last_shot_dir.normalized()) >= behind_thresh2 else "death_front"
	elif randf() < 0.45:
		death_clip = "death_front"

	if is_instance_valid(rig_animator):
		var death_blend: float = 0.04 if is_headshot else 0.08
		rig_animator.play_state(death_clip, death_blend, true)
		if rig_animator.has_method("trigger_death_jolt"):
			var jolt_origin: Vector3 = _last_hit_origin if _has_hit_origin else (global_position - _last_shot_dir * 4.0)
			rig_animator.call("trigger_death_jolt", jolt_origin, is_headshot)

	# Disable collisions cleanly so bullets & players pass over fallen enemy
	collision_layer = 0
	collision_mask = 0
	if is_instance_valid(_body_col_shape):
		_body_col_shape.set_deferred("disabled", true)
	if is_instance_valid(_head_hitbox):
		_head_hitbox.collision_layer = 0
		_head_hitbox.monitorable = false
	if is_instance_valid(_head_col_shape):
		_head_col_shape.set_deferred("disabled", true)
	if is_in_group("enemy"):
		remove_from_group("enemy")

	# Alert nearby allies within 18m to check out where shots came from (zero wallhack)
	if _has_hit_origin:
		_alert_nearby_allies(_last_hit_origin, ALLY_ALERT_RADIUS)

	var killer_label: String = attacker_name if attacker_name != "" else "QUAN-31"
	var killer_lower: String = killer_label.to_lower()
	var by_player: bool = (
		killer_label == "QUAN-31"
		or killer_lower.contains("quan-31")
		or killer_lower.contains("player")
		or killer_label == "Phao coi 82mm"
		or killer_label == "Pháo cối 82mm"
	)
	var weap_label: String = killer_weapon_name if killer_weapon_name != "" else "AKM 7.62mm"

	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("enemy_killed", enemy_id, archetype_id, global_position, by_player)
		eb.emit_signal("kill_feed_entry", killer_label, display_name, weap_label, is_headshot)


func _alert_nearby_allies(threat_pos: Vector3, radius: float) -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var r_sq: float = radius * radius
	for n in tree.get_nodes_in_group("enemy"):
		if n == self or not is_instance_valid(n) or not (n is Node3D):
			continue
		var n3d: Node3D = n as Node3D
		if n3d.global_position.distance_squared_to(global_position) <= r_sq:
			if n.has_method("alert_to"):
				n.call("alert_to", threat_pos)


# --- EventBus Hearing & Suppressive Fire Reactions ---

func _connect_event_bus() -> void:
	if _signals_connected:
		return
	var eb: Node = _eb()
	if eb == null:
		return
	if eb.has_signal("weapon_fired") and not eb.is_connected("weapon_fired", _on_global_weapon_fired):
		eb.connect("weapon_fired", _on_global_weapon_fired)
	if eb.has_signal("explosion_occurred") and not eb.is_connected("explosion_occurred", _on_global_explosion):
		eb.connect("explosion_occurred", _on_global_explosion)
	if eb.has_signal("difficulty_changed") and not eb.is_connected("difficulty_changed", _on_difficulty_changed):
		eb.connect("difficulty_changed", _on_difficulty_changed)
	if eb.has_signal("grenade_threat_active") and not eb.is_connected("grenade_threat_active", _on_grenade_threat_active):
		eb.connect("grenade_threat_active", _on_grenade_threat_active)
	if eb.has_signal("grenade_threat_cleared") and not eb.is_connected("grenade_threat_cleared", _on_grenade_threat_cleared):
		eb.connect("grenade_threat_cleared", _on_grenade_threat_cleared)
	_signals_connected = true


func _disconnect_event_bus() -> void:
	if not _signals_connected:
		return
	var eb: Node = _eb()
	if eb != null and is_instance_valid(eb):
		if eb.has_signal("weapon_fired") and eb.is_connected("weapon_fired", _on_global_weapon_fired):
			eb.disconnect("weapon_fired", _on_global_weapon_fired)
		if eb.has_signal("explosion_occurred") and eb.is_connected("explosion_occurred", _on_global_explosion):
			eb.disconnect("explosion_occurred", _on_global_explosion)
		if eb.has_signal("difficulty_changed") and eb.is_connected("difficulty_changed", _on_difficulty_changed):
			eb.disconnect("difficulty_changed", _on_difficulty_changed)
		if eb.has_signal("grenade_threat_active") and eb.is_connected("grenade_threat_active", _on_grenade_threat_active):
			eb.disconnect("grenade_threat_active", _on_grenade_threat_active)
		if eb.has_signal("grenade_threat_cleared") and eb.is_connected("grenade_threat_cleared", _on_grenade_threat_cleared):
			eb.disconnect("grenade_threat_cleared", _on_grenade_threat_cleared)
	_signals_connected = false


func _on_difficulty_changed(difficulty: int) -> void:
	apply_difficulty_modifiers(difficulty)


func _on_grenade_threat_active(
	grenade_id: int,
	world_pos: Vector3,
	blast_radius: float,
	_faction: String,
	fuse_remaining: float
) -> void:
	if is_dead or is_static or move_speed <= 0.05 or not is_inside_tree():
		return
	var safe_radius: float = maxf(blast_radius, 3.0)
	var trigger_dist: float = safe_radius + 3.2
	var dist_to_gren: float = Vector2(global_position.x - world_pos.x, global_position.z - world_pos.z).length()
	if dist_to_gren > trigger_dist:
		return

	if _evade_grenade_id == grenade_id and _ai_state == AIState.EVADE_GRENADE and _evade_timer > 0.0:
		_evade_grenade_pos = world_pos
		_evade_grenade_radius = safe_radius
		_evade_timer = maxf(_evade_timer, clampf(fuse_remaining + 0.6, 0.45, 3.2))
		var esc_dist: float = Vector2(_evade_target_pos.x - world_pos.x, _evade_target_pos.z - world_pos.z).length()
		if esc_dist < safe_radius + 4.0:
			var recomputed: Dictionary = _compute_grenade_escape_target(world_pos, safe_radius)
			_evade_target_pos = recomputed["pos"] as Vector3
			_evade_has_cover = bool(recomputed["has_cover"])
		return

	if _ai_state == AIState.EVADE_GRENADE and _evade_grenade_id >= 0 and _evade_timer > 0.0:
		var cur_dist: float = Vector2(global_position.x - _evade_grenade_pos.x, global_position.z - _evade_grenade_pos.z).length()
		if dist_to_gren >= cur_dist - 0.5:
			return

	if _has_claimed_cover:
		var cov_dist: float = Vector2(_claimed_cover_pos.x - world_pos.x, _claimed_cover_pos.z - world_pos.z).length()
		if cov_dist <= safe_radius + 3.5:
			_release_enemy_cover()

	var esc_res: Dictionary = _compute_grenade_escape_target(world_pos, safe_radius)
	_evade_grenade_id = grenade_id
	_evade_grenade_pos = world_pos
	_evade_grenade_radius = safe_radius
	_evade_target_pos = esc_res["pos"] as Vector3
	_evade_has_cover = bool(esc_res["has_cover"])
	_evade_timer = clampf(fuse_remaining + 0.6, 0.55, 3.2)
	_grenade_evasions_count += 1
	_peek_active = false
	_peek_burst_fired = false
	_flank_has_cover = false
	_active_flank_side = 0.0
	_ai_state = AIState.EVADE_GRENADE
	if not _has_last_known_pos:
		_last_known_target_pos = world_pos
		_has_last_known_pos = true
	_alert_timer = maxf(_alert_timer, 9.5)


func _on_grenade_threat_cleared(grenade_id: int) -> void:
	if grenade_id != _evade_grenade_id:
		return
	_evade_grenade_id = -1
	_evade_timer = 0.0
	if is_dead or _ai_state != AIState.EVADE_GRENADE:
		return
	var had_cov: bool = _evade_has_cover
	_evade_has_cover = false
	if had_cov and _has_claimed_cover and _is_at_claimed_cover():
		_enter_in_cover(0.45)
	elif is_instance_valid(_current_target) and _has_target_los and detection_meter >= 1.0:
		_enter_combat_or_cover(_current_target.global_position)
	elif _has_last_known_pos:
		_enter_combat_or_cover(_last_known_target_pos)
	else:
		_ai_state = AIState.ALERT if _alert_timer > 0.0 else AIState.PATROL


func _on_global_weapon_fired(fired_weapon_id: String, muzzle_pos: Vector3, direction: Vector3, is_player: bool) -> void:
	if is_dead or not is_inside_tree():
		return
	var wid_l: String = fired_weapon_id.to_lower()
	var is_friendly_fire: bool = is_player or wid_l.begins_with("vn_") or wid_l.begins_with("ally_") or wid_l.begins_with("squad_")
	if not is_friendly_fire:
		return

	var my_center: Vector3 = global_position + Vector3(0.0, 1.15, 0.0)
	var to_me: Vector3 = my_center - muzzle_pos
	var dist_sq: float = to_me.length_squared()
	if dist_sq > 130.0 * 130.0:
		return

	# Fair gunfire hearing within 55m: enemy turns smoothly toward gunshot origin in ALERT (still requires physical LOS to shoot!)
	if dist_sq <= HEARING_GUNFIRE_RANGE * HEARING_GUNFIRE_RANGE and _ai_state == AIState.PATROL:
		alert_to(muzzle_pos)

	# Suppressive fire near-miss check along bullet ray
	var dir_n: Vector3 = direction.normalized()
	var proj: float = to_me.dot(dir_n)
	if proj > 0.5 and proj < 110.0:
		var closest_pt: Vector3 = muzzle_pos + dir_n * proj
		var miss_dist: float = closest_pt.distance_to(my_center)
		if miss_dist <= NEAR_MISS_SUPPRESS_RADIUS:
			var sup_val: float = 0.22 if wid_l.contains("rpd") or wid_l.contains("dshk") else 0.13
			if wid_l.contains("b41") or wid_l.contains("cannon"):
				sup_val = 0.45
			if not is_player:
				sup_val *= 0.38
			add_suppression(sup_val)
			alert_to(muzzle_pos)


func _on_global_explosion(world_pos: Vector3, radius: float, _intensity: float, _damage_type: int) -> void:
	if is_dead or not is_inside_tree():
		return
	var dist: float = global_position.distance_to(world_pos)
	var shock_rad: float = maxf(radius * 2.2, 12.0)
	if dist <= shock_rad:
		var ratio: float = clampf(1.0 - (dist / shock_rad), 0.25, 1.0)
		add_suppression(0.68 * ratio)
		alert_to(world_pos)


# --- Component, Hitbox & Skeletal Rig Builder ---

func _ensure_components_and_rig() -> void:
	# 1. DamageableComponent
	damageable = get_node_or_null("DamageableComponent") as DamageableComponent
	if damageable == null:
		damageable = DamageableComponent.new()
		damageable.name = "DamageableComponent"
		damageable.faction = GameConstants.FACTION_KR
		damageable.max_hp = max_hp
		damageable.current_hp = max_hp
		damageable.display_name = display_name
		damageable.head_multiplier = 2.4
		add_child(damageable)
	if not damageable.damaged.is_connected(_on_damaged):
		damageable.damaged.connect(_on_damaged)
	if not damageable.died.is_connected(_on_died):
		damageable.died.connect(_on_died)

	# 2. Main Torso/Leg CollisionShape3D (leaves top head zone cleanly exposed to HeadHitbox)
	_body_col_shape = get_node_or_null("BodyCollision") as CollisionShape3D
	if _body_col_shape == null:
		_body_col_shape = CollisionShape3D.new()
		_body_col_shape.name = "BodyCollision"
		_body_capsule = CapsuleShape3D.new()
		_body_capsule.radius = CAPSULE_RADIUS
		_body_capsule.height = STAND_CAPSULE_HEIGHT
		_body_col_shape.shape = _body_capsule
		_body_col_shape.position = Vector3(0.0, STAND_CAPSULE_HEIGHT * 0.5, 0.0)
		add_child(_body_col_shape)
	elif _body_col_shape.shape is CapsuleShape3D:
		_body_capsule = _body_col_shape.shape as CapsuleShape3D

	# 3. Dedicated Head Hitbox Area3D (metadata hit_zone = HEAD -> 2.4x headshot multiplier)
	_head_hitbox = get_node_or_null("HeadHitbox") as Area3D
	if _head_hitbox == null:
		_head_hitbox = Area3D.new()
		_head_hitbox.name = "HeadHitbox"
		_head_hitbox.collision_layer = GameConstants.LAYER_ENEMY | GameConstants.LAYER_PROJECTILE_HITBOX
		_head_hitbox.collision_mask = 0
		_head_hitbox.monitoring = false
		_head_hitbox.monitorable = true
		_head_hitbox.set_meta("hit_zone", GameConstants.HitZone.HEAD)
		_head_hitbox.set_meta("surface_material", GameConstants.SurfaceMaterial.FLESH)
		_head_hitbox.position = Vector3(0.0, 1.56, 0.0)

		_head_col_shape = CollisionShape3D.new()
		_head_col_shape.name = "HeadShape"
		var sph: SphereShape3D = SphereShape3D.new()
		sph.radius = HEAD_RADIUS
		_head_col_shape.shape = sph
		_head_hitbox.add_child(_head_col_shape)
		add_child(_head_hitbox)
	else:
		_head_col_shape = _head_hitbox.get_node_or_null("HeadShape") as CollisionShape3D

	# 4. Skeletal CharacterRigAnimator (enemy_kr_body.glb + mounted weapon GLB)
	rig_animator = get_node_or_null("CharacterRigAnimator") as CharacterRigAnimatorClass
	if rig_animator == null:
		rig_animator = CharacterRigAnimatorClass.new()
		rig_animator.name = "CharacterRigAnimator"
		add_child(rig_animator)

	var desired_model: String = model_path if model_path != "" else DEFAULT_MODEL_PATH
	var weapon_glb: String = _resolve_weapon_model_path(weapon_id)
	if _loaded_model_path != desired_model or not rig_animator.has_skeleton():
		_loaded_model_path = desired_model
		_loaded_weapon_id = weapon_id
		rig_animator.setup(desired_model, weapon_glb)
	elif _loaded_weapon_id != weapon_id:
		_loaded_weapon_id = weapon_id
		rig_animator.mount_weapon(weapon_glb)


# --- Archetype Loading & Helpers ---

func _apply_archetype_stats(arch_id: String) -> void:
	var data: Dictionary = {}
	var dc: Node = _catalog()
	if dc != null and dc.has_method("get_enemy_archetype"):
		var raw: Variant = dc.call("get_enemy_archetype", arch_id)
		if raw is Dictionary and not (raw as Dictionary).is_empty():
			data = raw as Dictionary
	if data.is_empty():
		if _fallback_archetypes.has(arch_id):
			data = _fallback_archetypes[arch_id] as Dictionary
		else:
			data = _fallback_archetypes["kr_rifleman"] as Dictionary

	display_name = str(data.get("display_name", "Lính bộ binh Pol Pot"))
	weapon_id = str(data.get("weapon", "akm"))
	weapon_display_name = str(data.get("weapon_display_name", weapon_id.to_upper()))
	max_hp = maxf(float(data.get("max_hp", 85.0)), 1.0)
	move_speed = maxf(float(data.get("speed", 4.2)), 0.0)
	fire_rate = maxf(float(data.get("fire_rate", 0.22)), 0.08)
	burst_len = maxi(int(data.get("burst_len", 3)), 1)
	burst_pause = maxf(float(data.get("burst_pause", 1.25)), 0.25)
	mag_size = maxi(int(data.get("mag_size", 100 if weapon_id == GameConstants.WEAPON_RPD else 30)), 1)
	_base_weapon_damage = maxf(float(data.get("damage", 12.0)), 1.0)
	_base_accuracy = clampf(float(data.get("accuracy", 0.72)), 0.1, 0.99)
	sight_range = maxf(float(data.get("sight_range", 66.0)), 10.0)
	vision_cone_deg = clampf(float(data.get("vision_cone_deg", 110.0)), 40.0, 160.0)
	_base_aim_acquire_sec = clampf(float(data.get("aim_acquire_sec", 0.35)), 0.10, 1.20)
	_base_detection_rate = clampf(float(data.get("detection_rate", 1.95)), 0.5, 5.0)
	preferred_range = maxf(float(data.get("preferred_range", 24.0)), 8.0)
	flank_bias = clampf(float(data.get("flank_bias", 0.45)), 0.0, 1.0)
	suppression_power = clampf(float(data.get("suppression_power", 0.11)), 0.02, 0.50)
	is_static = bool(data.get("is_static", false))
	fires_rockets = bool(data.get("fires_rockets", false))
	calls_mortar = bool(data.get("calls_mortar", false))
	mortar_interval = maxf(float(data.get("mortar_interval", 13.5)), 5.0)
	model_path = str(data.get("model_path", DEFAULT_MODEL_PATH))
	apply_difficulty_modifiers(_resolve_current_difficulty())


func _resolve_weapon_model_path(w_id: String) -> String:
	var dc: Node = _catalog()
	if dc != null and dc.has_method("get_weapon"):
		var w_raw: Variant = dc.call("get_weapon", w_id)
		if w_raw is Dictionary:
			var p: String = str((w_raw as Dictionary).get("model_path", ""))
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


func _face_direction(dir_flat: Vector3, delta: float, turn_speed: float) -> void:
	if dir_flat.length_squared() < 0.0001:
		return
	var target_yaw: float = atan2(-dir_flat.x, -dir_flat.z)
	var diff: float = angle_difference(rotation.y, target_yaw)
	var max_step: float = turn_speed * delta
	rotation.y += clampf(diff, -max_step, max_step)


func _get_muzzle_world_pos() -> Vector3:
	if is_instance_valid(rig_animator):
		return rig_animator.get_muzzle_world_pos()
	var fwd: Vector3 = -global_transform.basis.z.normalized()
	return global_position + Vector3(0.0, 1.32 - 0.34 * _crouch_blend, 0.0) + fwd * 0.55


func _get_target_aim_point(target: Node3D) -> Vector3:
	if target.is_in_group("vehicle") or target.is_in_group("ally_vehicle"):
		return target.global_position + Vector3(0.0, 1.25, 0.0)
	if target.is_in_group("player"):
		var st_val: Variant = target.get("stance")
		if st_val != null:
			var st_i: int = int(st_val)
			if st_i == GameConstants.Stance.PRONE:
				return target.global_position + Vector3(0.0, 0.38, 0.0)
			if st_i == GameConstants.Stance.CROUCHING:
				return target.global_position + Vector3(0.0, 0.85, 0.0)
		return target.global_position + Vector3(0.0, 1.25, 0.0)
	return target.global_position + Vector3(0.0, 1.15, 0.0)


func _is_valid_hostile(node: Node3D) -> bool:
	if node == self or not is_instance_valid(node):
		return false
	if node.is_in_group("enemy"):
		return false
	if node.is_in_group("player"):
		var downed_v: Variant = node.get("is_downed")
		if downed_v != null and bool(downed_v):
			return false
		var p_dmg: DamageableComponent = _find_direct_damageable_child(node)
		return p_dmg == null or not p_dmg.is_dead
	if node.is_in_group("vehicle") or node.is_in_group("ally_vehicle"):
		var v_fac: Variant = node.get("faction")
		if v_fac != null and str(v_fac) == GameConstants.FACTION_KR:
			return false
		if node.has_method("is_alive"):
			return bool(node.call("is_alive"))
		var v_dmg: DamageableComponent = _find_direct_damageable_child(node)
		return v_dmg == null or not v_dmg.is_dead
	if node.is_in_group("squad"):
		var sq_down: Variant = node.get("is_downed")
		if sq_down != null and bool(sq_down):
			return false
		if node.has_method("is_alive"):
			return bool(node.call("is_alive"))
		var s_dmg: DamageableComponent = _find_direct_damageable_child(node)
		return s_dmg == null or not s_dmg.is_dead
	return false


func _has_los_to_node(target: Node3D, target_pos: Vector3) -> bool:
	var eye_origin: Vector3 = get_eye_world_pos()
	if _ai_state == AIState.IN_COVER and _peek_active:
		eye_origin.y = maxf(eye_origin.y, global_position.y + 1.50)
	return _has_los_from_point(eye_origin, target, target_pos)


func _has_los_from_point(eye_origin: Vector3, target: Node3D, target_pos: Vector3) -> bool:
	var world: World3D = get_world_3d()
	if world == null or world.direct_space_state == null:
		return false
	if eye_origin.distance_squared_to(target_pos) < 0.04:
		return true

	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		eye_origin,
		target_pos,
		GameConstants.MASK_AI_LOS
	)
	query.hit_from_inside = true
	query.collide_with_bodies = true
	query.collide_with_areas = true
	query.exclude = [get_rid()]

	var hit: Dictionary = world.direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return true

	var col_obj: Object = hit.get("collider", null)
	if _is_smoke_collider(col_obj):
		return false
	if col_obj is Node:
		var col_node: Node = col_obj as Node
		if col_node == target or _resolve_target_node(col_node) == target:
			return true
	return false


func _is_smoke_collider(col_obj: Object) -> bool:
	if not (col_obj is Node):
		return false
	var n: Node = col_obj as Node
	if n.is_in_group("smoke_occluder"):
		return true
	if n is CollisionObject3D:
		if ((n as CollisionObject3D).collision_layer & GameConstants.LAYER_SMOKE_OCCLUDER) != 0:
			return true
	return false


func _resolve_ballistics() -> ProjectileBallistics:
	if is_instance_valid(_ballistics):
		return _ballistics
	if not is_inside_tree():
		return null
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	for n in tree.get_nodes_in_group("projectile_ballistics"):
		if n is ProjectileBallistics and is_instance_valid(n):
			_ballistics = n as ProjectileBallistics
			return _ballistics
	return null


func _resolve_target_node(node: Node) -> Node:
	var cur: Node = node
	var depth: int = 0
	while cur != null and depth < 5:
		if cur.is_in_group("player") or cur.is_in_group("squad") or cur.is_in_group("vehicle") or cur.is_in_group("enemy") or cur.is_in_group("destructible"):
			return cur
		if _find_direct_damageable_child(cur) != null or cur.has_method("apply_damage"):
			return cur
		cur = cur.get_parent()
		depth += 1
	return node


func _find_damageable(node: Node) -> DamageableComponent:
	if node is DamageableComponent:
		return node as DamageableComponent
	var direct: DamageableComponent = _find_direct_damageable_child(node)
	if direct != null:
		return direct
	var cur: Node = node.get_parent()
	var depth: int = 0
	while cur != null and depth < 4:
		var found: DamageableComponent = _find_direct_damageable_child(cur)
		if found != null:
			return found
		cur = cur.get_parent()
		depth += 1
	return null


func _find_direct_damageable_child(node: Node) -> DamageableComponent:
	for child in node.get_children():
		if child is DamageableComponent:
			return child as DamageableComponent
	return null


func _invoke_destructible_damage(
	target: Node,
	amount: float,
	damage_type: int,
	world_pos: Vector3,
	attacker_pos: Vector3
) -> void:
	if not target.has_method("apply_damage"):
		return
	var arg_count: int = 3
	var methods: Array[Dictionary] = target.get_method_list()
	for m in methods:
		if str(m.get("name", "")) == "apply_damage":
			var args_arr: Variant = m.get("args", [])
			if args_arr is Array:
				arg_count = (args_arr as Array).size()
			break
	match arg_count:
		1:
			target.call("apply_damage", amount)
		2:
			target.call("apply_damage", amount, damage_type)
		3:
			target.call("apply_damage", amount, damage_type, world_pos)
		4:
			target.call("apply_damage", amount, damage_type, world_pos, display_name)
		5:
			target.call("apply_damage", amount, damage_type, GameConstants.HitZone.TORSO, world_pos, attacker_pos)
		6:
			target.call("apply_damage", amount, damage_type, GameConstants.HitZone.TORSO, world_pos, attacker_pos, display_name)
		_:
			target.call("apply_damage", amount, damage_type, GameConstants.HitZone.TORSO, world_pos, attacker_pos, display_name, weapon_display_name)


func _call_audio_pos(method_name: String, world_pos: Vector3) -> void:
	var au: Node = _audio()
	if au == null or not au.has_method(method_name):
		return
	var arity: int = -1
	if _audio_arity_cache.has(method_name):
		arity = int(_audio_arity_cache[method_name])
	else:
		arity = 1
		var methods: Array[Dictionary] = au.get_method_list()
		for m in methods:
			if str(m.get("name", "")) == method_name:
				var args_v: Variant = m.get("args", [])
				if args_v is Array:
					arity = (args_v as Array).size()
				break
		_audio_arity_cache[method_name] = arity
	if arity <= 0:
		au.call(method_name)
	else:
		au.call(method_name, world_pos)


func _closest_point_on_segment(a: Vector3, b: Vector3, p: Vector3) -> Vector3:
	var ab: Vector3 = b - a
	var ab_len_sq: float = ab.length_squared()
	if ab_len_sq < 0.00001:
		return a
	var t: float = clampf((p - a).dot(ab) / ab_len_sq, 0.0, 1.0)
	return a + ab * t


static func _init_fallback_archetypes() -> void:
	if not _fallback_archetypes.is_empty():
		return
	_fallback_archetypes = {
		"kr_rifleman": {
			"display_name": "Lính bộ binh Pol Pot",
			"weapon": "akm", "weapon_display_name": "AKM 7.62mm",
			"max_hp": 85.0, "speed": 4.2, "fire_rate": 0.22, "burst_len": 3, "burst_pause": 1.25, "mag_size": 30,
			"damage": 12.0, "accuracy": 0.72, "sight_range": 66.0, "vision_cone_deg": 110.0, "aim_acquire_sec": 0.35, "detection_rate": 1.95,
			"preferred_range": 24.0, "flank_bias": 0.34, "suppression_power": 0.11, "is_static": false,
			"fires_rockets": false, "calls_mortar": false, "model_path": DEFAULT_MODEL_PATH,
		},
		"kr_rpd": {
			"display_name": "Xạ thủ trung liên RPD",
			"weapon": "rpd", "weapon_display_name": "RPD 7.62mm",
			"max_hp": 115.0, "speed": 3.4, "fire_rate": 0.14, "burst_len": 5, "burst_pause": 1.75, "mag_size": 100,
			"damage": 11.0, "accuracy": 0.64, "sight_range": 68.0, "vision_cone_deg": 110.0, "aim_acquire_sec": 0.35, "detection_rate": 1.85,
			"preferred_range": 36.0, "flank_bias": 0.15, "suppression_power": 0.20, "is_static": false,
			"fires_rockets": false, "calls_mortar": false, "model_path": DEFAULT_MODEL_PATH,
		},
		"kr_b40": {
			"display_name": "Xạ thủ B40 chống tăng",
			"weapon": "b41", "weapon_display_name": "B40 chống tăng",
			"max_hp": 105.0, "speed": 3.6, "fire_rate": 4.8, "burst_len": 1, "burst_pause": 3.6, "mag_size": 1,
			"damage": 80.0, "accuracy": 0.78, "sight_range": 70.0, "vision_cone_deg": 110.0, "aim_acquire_sec": 0.45, "detection_rate": 1.80,
			"preferred_range": 38.0, "flank_bias": 0.28, "suppression_power": 0.22, "is_static": false,
			"fires_rockets": true, "calls_mortar": false, "model_path": DEFAULT_MODEL_PATH,
		},
		"kr_officer": {
			"display_name": "Chỉ huy chốt Khmer Đỏ",
			"weapon": "akm", "weapon_display_name": "AKM 7.62mm",
			"max_hp": 130.0, "speed": 4.6, "fire_rate": 0.19, "burst_len": 4, "burst_pause": 1.05, "mag_size": 30,
			"damage": 13.5, "accuracy": 0.79, "sight_range": 68.0, "vision_cone_deg": 110.0, "aim_acquire_sec": 0.30, "detection_rate": 2.20,
			"preferred_range": 22.0, "flank_bias": 0.42, "suppression_power": 0.13, "is_static": false,
			"fires_rockets": false, "calls_mortar": false, "model_path": DEFAULT_MODEL_PATH,
		},
		"kr_dshk_gunner": {
			"display_name": "Xạ thủ đại liên DShK 12.7mm",
			"weapon": "rpd", "weapon_display_name": "DShK 12.7mm",
			"max_hp": 140.0, "speed": 0.0, "fire_rate": 0.16, "burst_len": 6, "burst_pause": 1.95, "mag_size": 100,
			"damage": 15.0, "accuracy": 0.68, "sight_range": 82.0, "vision_cone_deg": 100.0, "aim_acquire_sec": 0.35, "detection_rate": 2.10,
			"preferred_range": 48.0, "flank_bias": 0.0, "suppression_power": 0.30, "is_static": true,
			"fires_rockets": false, "calls_mortar": false, "model_path": DEFAULT_MODEL_PATH,
		},
		"kr_mortar_crew": {
			"display_name": "Khẩu đội cối 82mm địch",
			"weapon": "akm", "weapon_display_name": "AKM 7.62mm",
			"max_hp": 95.0, "speed": 2.2, "fire_rate": 0.30, "burst_len": 2, "burst_pause": 1.45, "mag_size": 30,
			"damage": 10.5, "accuracy": 0.62, "sight_range": 56.0, "vision_cone_deg": 110.0, "aim_acquire_sec": 0.45, "detection_rate": 1.65,
			"preferred_range": 34.0, "flank_bias": 0.10, "suppression_power": 0.09, "is_static": false,
			"fires_rockets": false, "calls_mortar": true, "mortar_interval": 13.5, "model_path": DEFAULT_MODEL_PATH,
		},
	}
