class_name EnemyAIController
extends CharacterBody3D

# Tactical Khmer Rouge Enemy AI Controller (6 Archetypes, Physical Smoke/Cover LOS,
# BF6 Suppression Ducking, Lateral Flanking, B40 Anti-Armor Rockets, Enemy Mortar Crew,
# Dedicated Head Hitbox & 60 FPS Articulated Procedural Limb Animation)

enum AIState {
	PATROL = 0,
	ALERT = 1,
	ENGAGE = 2,
	FLANK = 3,
	SUPPRESSED = 4,
	DEAD = 5,
}

const GRAVITY: float = 20.0
const STAND_CAPSULE_HEIGHT: float = 1.40
const CROUCH_CAPSULE_HEIGHT: float = 0.96
const CAPSULE_RADIUS: float = 0.36
const HEAD_RADIUS: float = 0.21
const SUPPRESSION_THRESHOLD: float = 0.55
const SUPPRESSION_RECOVER_THRESHOLD: float = 0.35
const SUPPRESSION_DECAY_RATE: float = 0.18
const FLANK_LATERAL_DIST: float = 9.0
const DEATH_CLEANUP_DELAY: float = 12.0
const NEAR_MISS_WHIZ_DIST: float = 3.2
const NEAR_MISS_SUPPRESS_RADIUS: float = 4.2

const DEFAULT_MODEL_PATH: String = "res://assets/models/characters/enemy_kr_body.glb"

static var _fallback_archetypes: Dictionary = {}
static var _audio_arity_cache: Dictionary = {}

# Identity & Archetype Configuration
var enemy_id: String = ""
var archetype_id: String = "kr_rifleman"
var display_name: String = "Linh bo binh Pol Pot"
var weapon_id: String = "akm"
var weapon_display_name: String = "AKM 7.62mm"
var max_hp: float = 85.0
var move_speed: float = 4.2
var fire_rate: float = 0.26
var burst_len: int = 3
var burst_pause: float = 1.15
var weapon_damage: float = 9.0
var accuracy: float = 0.70
var sight_range: float = 62.0
var preferred_range: float = 24.0
var flank_bias: float = 0.45
var suppression_power: float = 0.09
var is_static: bool = false
var fires_rockets: bool = false
var calls_mortar: bool = false
var mortar_interval: float = 13.5
var model_path: String = DEFAULT_MODEL_PATH

# Runtime Combat & FSM State
var is_dead: bool = false
var suppression: float = 0.0
var _ai_state: int = AIState.PATROL
var _configured: bool = false
var _signals_connected: bool = false

var _guard_pos: Vector3 = Vector3.ZERO
var _has_explicit_guard_pos: bool = false
var _patrol_target: Vector3 = Vector3.ZERO
var _patrol_wait_timer: float = 0.0
var _patrol_sweep_phase: float = 0.0

var _current_target: Node3D = null
var _last_known_target_pos: Vector3 = Vector3.ZERO
var _has_last_known_pos: bool = false
var _has_target_los: bool = false
var _time_without_los: float = 0.0
var _alert_timer: float = 0.0
var _scan_timer: float = 0.0

var _flank_target_pos: Vector3 = Vector3.ZERO
var _flank_timer: float = 0.0
var _flank_cooldown: float = 3.5
var _flank_side: float = 1.0

var _suppression_hold_timer: float = 0.0
var _fire_cooldown: float = 0.0
var _burst_shots_left: int = 0
var _burst_pause_timer: float = 0.0
var _whiz_cooldown: float = 0.0

# Enemy Mortar Crew delayed targeting (drops shell on player's older position for fair dodging)
var _mortar_timer: float = 7.5
var _mortar_queued_pos: Vector3 = Vector3.ZERO
var _mortar_pos_ready: bool = false
var _mortar_snapshot_timer: float = 0.0

# Visual, Hitbox & Articulated Limb References
var damageable: DamageableComponent = null
var _body_col_shape: CollisionShape3D = null
var _body_capsule: CapsuleShape3D = null
var _head_hitbox: Area3D = null
var _head_col_shape: CollisionShape3D = null

var _visual_pivot: Node3D = null
var _model_instance: Node3D = null
var _weapon_instance: Node3D = null
var _muzzle_node: Node3D = null

var _node_head: Node3D = null
var _node_torso: Node3D = null
var _node_arm_l: Node3D = null
var _node_arm_r: Node3D = null
var _node_leg_l: Node3D = null
var _node_leg_r: Node3D = null
var _node_weapon_mount: Node3D = null

var _rest_pos: Dictionary = {}
var _rest_rot: Dictionary = {}

# Procedural 60 FPS Animation State
var _anim_time: float = 0.0
var _stride_phase: float = 0.0
var _crouch_blend: float = 0.0
var _lean_x_blend: float = 0.0
var _aim_raise_blend: float = -0.22
var _aim_pitch_rad: float = 0.0
var _recoil_kick: float = 0.0
var _flinch_timer: float = 0.0
var _death_anim_t: float = 0.0
var _death_start_crouch: float = 0.0
var _death_fall_dir: Vector2 = Vector2(0.25, 1.0)
var _death_cleanup_timer: float = -1.0

# External & Autoload References
var _ballistics: ProjectileBallistics = null
var _cached_eb: Node = null
var _cached_catalog: Node = null
var _cached_audio: Node = null


func _eb() -> Node:
	if _cached_eb == null:
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_eb = tree.root.get_node_or_null("EventBus")
	return _cached_eb


func _catalog() -> Node:
	if _cached_catalog == null:
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_catalog = tree.root.get_node_or_null("DataCatalog")
	return _cached_catalog


func _audio() -> Node:
	if _cached_audio == null:
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_audio = tree.root.get_node_or_null("AudioManager")
	return _cached_audio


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
	if not _has_explicit_guard_pos and _guard_pos == Vector3.ZERO:
		_guard_pos = global_position
	_patrol_target = _guard_pos
	_scan_timer = randf_range(0.02, 0.18)
	_flank_cooldown = randf_range(2.6, 4.8)
	_flank_side = 1.0 if randf() > 0.5 else -1.0
	_patrol_sweep_phase = randf() * TAU

	_ensure_components_and_rig()
	_connect_event_bus()


func _exit_tree() -> void:
	_disconnect_event_bus()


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

	is_dead = false
	_ai_state = AIState.PATROL
	suppression = 0.0
	_suppression_hold_timer = 0.0
	_burst_shots_left = burst_len
	_burst_pause_timer = 0.0
	_fire_cooldown = randf_range(0.15, 0.45)
	_mortar_timer = randf_range(5.5, 9.5)
	_patrol_target = _guard_pos
	_death_anim_t = 0.0
	_death_cleanup_timer = -1.0

	_ensure_components_and_rig()
	if is_instance_valid(damageable):
		damageable.faction = GameConstants.FACTION_KR
		damageable.display_name = display_name
		damageable.head_multiplier = 2.4
		damageable.reset_health(max_hp)


# --- Public Query & Tactical Interface ---

func is_alive() -> bool:
	if is_dead:
		return false
	if is_instance_valid(damageable):
		return not damageable.is_dead
	return true


func get_ai_state() -> int:
	return _ai_state


func get_archetype_id() -> String:
	return archetype_id


func get_damageable() -> DamageableComponent:
	return damageable


func add_suppression(amount: float) -> void:
	if is_dead or amount <= 0.0:
		return
	suppression = clampf(suppression + amount, 0.0, 1.0)
	_suppression_hold_timer = 1.45
	if suppression >= SUPPRESSION_THRESHOLD and _ai_state != AIState.SUPPRESSED:
		_ai_state = AIState.SUPPRESSED
		_flank_timer = 0.0


func alert_to(world_pos: Vector3) -> void:
	if is_dead:
		return
	_last_known_target_pos = world_pos
	_has_last_known_pos = true
	_alert_timer = 9.0
	if _ai_state == AIState.PATROL:
		_ai_state = AIState.ALERT


func has_los_to(target_pos: Vector3) -> bool:
	var world: World3D = get_world_3d()
	if world == null or world.direct_space_state == null:
		return false
	var eye_y: float = lerpf(1.52, 1.06, _crouch_blend)
	var eye_origin: Vector3 = global_position + Vector3(0.0, eye_y, 0.0)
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
	if _whiz_cooldown > 0.0:
		_whiz_cooldown = maxf(_whiz_cooldown - delta, 0.0)
	if _flinch_timer > 0.0:
		_flinch_timer = maxf(_flinch_timer - delta, 0.0)

	if _suppression_hold_timer > 0.0:
		_suppression_hold_timer = maxf(_suppression_hold_timer - delta, 0.0)
	elif suppression > 0.0:
		suppression = maxf(suppression - SUPPRESSION_DECAY_RATE * delta, 0.0)

	if _ai_state == AIState.SUPPRESSED and suppression < SUPPRESSION_RECOVER_THRESHOLD:
		if is_instance_valid(_current_target) and _has_target_los:
			_ai_state = AIState.ENGAGE
		elif _has_last_known_pos and _alert_timer > 0.0:
			_ai_state = AIState.ALERT
		else:
			_ai_state = AIState.PATROL


func _scan_for_targets(delta: float) -> void:
	_scan_timer -= delta
	if _scan_timer > 0.0:
		if is_instance_valid(_current_target) and not _is_valid_hostile(_current_target):
			_current_target = null
			_has_target_los = false
		return
	_scan_timer = 0.22

	var tree: SceneTree = get_tree()
	if tree == null:
		return

	var best_target: Node3D = null
	var best_score: float = -999999.0
	var best_los: bool = false
	var my_pos: Vector3 = global_position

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
			if dist > sight_range:
				continue

			var aim_pt: Vector3 = _get_target_aim_point(cand)
			var los: bool = _has_los_to_node(cand, aim_pt)
			if not los:
				continue

			var score: float = 120.0 - dist
			var is_veh: bool = cand.is_in_group("vehicle") or cand.is_in_group("ally_vehicle")
			if fires_rockets and is_veh:
				score += 55.0
			elif cand.is_in_group("player"):
				score += 18.0
			elif is_veh and not fires_rockets:
				score -= 22.0

			if score > best_score:
				best_score = score
				best_target = cand
				best_los = true

	if best_target != null:
		_current_target = best_target
		_has_target_los = best_los
		_last_known_target_pos = best_target.global_position
		_has_last_known_pos = true
		_time_without_los = 0.0
		_alert_timer = 9.0
		if _ai_state == AIState.PATROL or _ai_state == AIState.ALERT:
			_ai_state = AIState.ENGAGE
	else:
		if is_instance_valid(_current_target) and _is_valid_hostile(_current_target):
			var cur_aim: Vector3 = _get_target_aim_point(_current_target)
			var cur_dist: float = my_pos.distance_to(_current_target.global_position)
			if cur_dist <= sight_range * 1.15 and _has_los_to_node(_current_target, cur_aim):
				_has_target_los = true
				_last_known_target_pos = _current_target.global_position
				_has_last_known_pos = true
				_time_without_los = 0.0
			else:
				_has_target_los = false
		else:
			_current_target = null
			_has_target_los = false


func _step_ai_fsm(delta: float) -> void:
	if not _has_target_los:
		_time_without_los += delta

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
		_:
			velocity.x = 0.0
			velocity.z = 0.0


func _process_patrol_state(delta: float) -> void:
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
	if _has_target_los and is_instance_valid(_current_target):
		_ai_state = AIState.ENGAGE
		return
	if _alert_timer <= 0.0 or not _has_last_known_pos:
		_ai_state = AIState.PATROL
		return

	var to_last: Vector3 = _last_known_target_pos - global_position
	to_last.y = 0.0
	var dist: float = to_last.length()
	if dist > 0.2:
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
		_ai_state = AIState.ALERT if _has_last_known_pos else AIState.PATROL
		return

	if not _has_target_los and _time_without_los > 2.2:
		if not is_static and flank_bias > 0.2 and _try_begin_flank(_last_known_target_pos):
			return
		_ai_state = AIState.ALERT
		return

	var target_pos: Vector3 = _current_target.global_position
	var to_target: Vector3 = target_pos - global_position
	var flat_to: Vector3 = Vector3(to_target.x, 0.0, to_target.z)
	var dist: float = flat_to.length()
	if dist > 0.1:
		_face_direction(flat_to.normalized(), delta, 8.5)
	_aim_pitch_rad = clampf(atan2((_get_target_aim_point(_current_target).y - (global_position.y + 1.35)), maxf(dist, 1.0)), -0.55, 0.55)

	# Periodically launch lateral flanking maneuver
	if not is_static and move_speed > 0.05 and _flank_cooldown <= 0.0 and dist > 9.0 and dist < sight_range * 0.9:
		_flank_cooldown = randf_range(3.6, 5.8)
		if randf() < flank_bias:
			if _try_begin_flank(target_pos):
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

	if _has_target_los:
		_try_fire_burst(false, false)


func _process_flank_state(delta: float) -> void:
	_flank_timer -= delta
	var to_flank: Vector3 = _flank_target_pos - global_position
	to_flank.y = 0.0
	var dist_to_pt: float = to_flank.length()

	if is_static or _flank_timer <= 0.0 or dist_to_pt < 1.6:
		_ai_state = AIState.ENGAGE if (is_instance_valid(_current_target) and _has_target_los) else AIState.ALERT
		return

	var move_dir: Vector3 = _avoid_immediate_obstacle(to_flank.normalized())
	_face_direction(move_dir, delta, 9.0)
	var sprint_spd: float = move_speed * 1.22
	velocity.x = lerpf(velocity.x, move_dir.x * sprint_spd, minf(delta * 8.5, 1.0))
	velocity.z = lerpf(velocity.z, move_dir.z * sprint_spd, minf(delta * 8.5, 1.0))

	# Snap-shot while flanking if target is openly visible
	if _has_target_los and is_instance_valid(_current_target):
		_try_fire_burst(false, true)


func _process_suppressed_state(delta: float) -> void:
	# Duck low, dramatically reduced movement, half fire rate, triple spread
	velocity.x = lerpf(velocity.x, 0.0, minf(delta * 10.0, 1.0))
	velocity.z = lerpf(velocity.z, 0.0, minf(delta * 10.0, 1.0))

	if is_instance_valid(_current_target) and _is_valid_hostile(_current_target):
		var flat_to: Vector3 = _current_target.global_position - global_position
		flat_to.y = 0.0
		if flat_to.length() > 0.1:
			_face_direction(flat_to.normalized(), delta, 4.5)
		if _has_target_los:
			_try_fire_burst(true, false)


func _try_begin_flank(target_pos: Vector3) -> bool:
	var to_target: Vector3 = target_pos - global_position
	to_target.y = 0.0
	if to_target.length_squared() < 1.0:
		return false
	var fwd: Vector3 = to_target.normalized()
	var right: Vector3 = Vector3(-fwd.z, 0.0, fwd.x)

	# Flip side each attempt for unpredictable Battlefield flanking
	_flank_side = -_flank_side
	var side_order: Array[float] = [_flank_side, -_flank_side]
	var world: World3D = get_world_3d()
	var space: PhysicsDirectSpaceState3D = world.direct_space_state if world != null else null

	for s in side_order:
		var cand: Vector3 = global_position + right * (FLANK_LATERAL_DIST * s) + fwd * randf_range(1.5, 4.5)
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
		_flank_target_pos = cand
		_flank_timer = 4.0
		_ai_state = AIState.FLANK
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


# --- Firing, Rockets, Bullet Whiz & Mortar Crew ---

func _try_fire_burst(is_suppressed: bool, is_flanking: bool) -> void:
	if not is_instance_valid(_current_target) or _fire_cooldown > 0.0 or _burst_pause_timer > 0.0:
		return

	if _burst_shots_left <= 0:
		_burst_shots_left = maxi(burst_len, 1)

	var muzzle_pos: Vector3 = _get_muzzle_world_pos()
	var target_aim: Vector3 = _get_target_aim_point(_current_target)
	var base_dir: Vector3 = (target_aim - muzzle_pos).normalized()
	if base_dir.length_squared() < 0.001:
		base_dir = -global_transform.basis.z.normalized()

	# Spread: Suppressed triples spread; Flanking increases spread 1.55x
	var base_spread_deg: float = lerpf(7.2, 1.5, clampf(accuracy, 0.1, 0.99))
	if is_suppressed:
		base_spread_deg *= 3.0
	elif is_flanking:
		base_spread_deg *= 1.55

	var spread_rad: float = deg_to_rad(base_spread_deg)
	var right_v: Vector3 = base_dir.cross(Vector3.UP)
	if right_v.length_squared() < 0.001:
		right_v = Vector3.RIGHT
	else:
		right_v = right_v.normalized()
	var up_v: Vector3 = right_v.cross(base_dir).normalized()
	var rand_ang: float = randf() * TAU
	var rand_rad: float = sqrt(randf()) * spread_rad
	var shot_dir: Vector3 = (base_dir + right_v * (cos(rand_ang) * rand_rad) + up_v * (sin(rand_ang) * rand_rad)).normalized()

	# Recoil & cooldown (Suppressed halves fire rate -> 2.0x interval)
	_recoil_kick = clampf(_recoil_kick + (0.28 if fires_rockets else 0.12), 0.0, 0.42)
	var effective_interval: float = fire_rate * (2.0 if is_suppressed else 1.0)
	_fire_cooldown = maxf(effective_interval, 0.08)
	_burst_shots_left -= 1
	if _burst_shots_left <= 0:
		_burst_pause_timer = burst_pause * randf_range(0.85, 1.25) * (1.6 if is_suppressed else 1.0)
		_burst_shots_left = maxi(burst_len, 1)

	var vfx_weapon_id: String = "dshk" if archetype_id == "kr_dshk_gunner" else weapon_id
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("weapon_fired", vfx_weapon_id, muzzle_pos, shot_dir, false)

	var au: Node = _audio()
	if au != null and au.has_method("play_weapon_shot"):
		au.call("play_weapon_shot", weapon_id, muzzle_pos, false)

	if fires_rockets:
		_fire_b40_rocket(muzzle_pos, shot_dir)
	else:
		_fire_ballistic_round(muzzle_pos, shot_dir)


func _fire_b40_rocket(muzzle_pos: Vector3, shot_dir: Vector3) -> void:
	var ballistics: ProjectileBallistics = _resolve_ballistics()
	if ballistics == null:
		return
	var launch_pos: Vector3 = muzzle_pos + shot_dir * 0.65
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
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var players: Array[Node] = tree.get_nodes_in_group("player")
	if players.is_empty():
		return
	var player_node: Node3D = players[0] as Node3D
	if not is_instance_valid(player_node):
		return
	if bool(player_node.get("is_downed")):
		return

	var dist_to_player: float = global_position.distance_to(player_node.global_position)
	if dist_to_player > 95.0 or dist_to_player < 11.0:
		return

	# Snapshot player's position every 2.8s so mortar shells drop near player's OLD position (fair & readable)
	_mortar_snapshot_timer -= delta
	if _mortar_snapshot_timer <= 0.0:
		_mortar_snapshot_timer = 2.8
		_mortar_queued_pos = player_node.global_position
		_mortar_pos_ready = true

	if _ai_state == AIState.PATROL and dist_to_player > sight_range * 1.15:
		return

	_mortar_timer -= delta
	if _mortar_timer <= 0.0 and _mortar_pos_ready:
		_mortar_timer = mortar_interval * randf_range(0.88, 1.18)
		var ballistics: ProjectileBallistics = _resolve_ballistics()
		if ballistics != null:
			var scatter: Vector3 = Vector3(randf_range(-4.2, 4.2), 0.0, randf_range(-4.2, 4.2))
			var impact_pt: Vector3 = _mortar_queued_pos + scatter
			ballistics.spawn_artillery_shell(impact_pt, 2.4, 95.0, 7.5, "Coi 82mm dich")


# --- Movement, Gravity & 60 FPS Procedural Limb Animation ---

func _apply_movement_and_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif velocity.y < 0.0:
		velocity.y = -0.1

	if is_static:
		velocity.x = 0.0
		velocity.z = 0.0
	move_and_slide()


func _sync_hitboxes_and_animate(delta: float) -> void:
	_anim_time += delta
	_recoil_kick = lerpf(_recoil_kick, 0.0, minf(delta * 14.0, 1.0))

	var want_crouch: bool = (_ai_state == AIState.SUPPRESSED or (calls_mortar and _ai_state != AIState.FLANK))
	var target_crouch: float = 1.0 if want_crouch else 0.0
	_crouch_blend = move_toward(_crouch_blend, target_crouch, delta * 5.2)

	# Sync body capsule height to crouch state
	if is_instance_valid(_body_capsule) and is_instance_valid(_body_col_shape):
		var h: float = lerpf(STAND_CAPSULE_HEIGHT, CROUCH_CAPSULE_HEIGHT, _crouch_blend)
		_body_capsule.height = h
		_body_col_shape.position.y = h * 0.5

	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	if horiz_speed > 0.25:
		_stride_phase += delta * clampf(horiz_speed * 2.45, 3.0, 13.0)
	else:
		_stride_phase = lerpf(_stride_phase, 0.0, minf(delta * 6.0, 1.0))

	if is_instance_valid(_visual_pivot):
		_visual_pivot.position = Vector3.ZERO
		_visual_pivot.rotation = Vector3.ZERO

	var speed_ratio: float = clampf(horiz_speed / maxf(move_speed, 1.0), 0.0, 1.25)
	var stride_amp: float = speed_ratio * (0.56 if _ai_state == AIState.FLANK else 0.42)
	var sin_s: float = sin(_stride_phase)
	var bob_y: float = absf(sin_s) * 0.032 * speed_ratio
	var breath_y: float = sin(_anim_time * 2.3) * 0.006
	var crouch_drop_upper: float = 0.30 * _crouch_blend
	var crouch_drop_hip: float = 0.18 * _crouch_blend
	var upper_y_off: float = bob_y + breath_y - crouch_drop_upper
	var flinch_pitch: float = -0.26 * (_flinch_timer / 0.18) if _flinch_timer > 0.0 else 0.0

	var target_lean_x: float = 0.0
	if _ai_state == AIState.FLANK:
		target_lean_x = -0.18
	elif _ai_state == AIState.SUPPRESSED:
		target_lean_x = -0.28
	elif _ai_state == AIState.ENGAGE:
		target_lean_x = -0.07
	_lean_x_blend = lerpf(_lean_x_blend, target_lean_x, minf(delta * 8.0, 1.0))

	var target_aim_raise: float = 0.0
	if _ai_state == AIState.PATROL:
		target_aim_raise = deg_to_rad(-11.0)
	elif _ai_state == AIState.FLANK:
		target_aim_raise = deg_to_rad(-14.0)
	elif _ai_state == AIState.SUPPRESSED:
		target_aim_raise = deg_to_rad(-18.0)
	else:
		target_aim_raise = _aim_pitch_rad * 0.85
	_aim_raise_blend = lerpf(_aim_raise_blend, target_aim_raise, minf(delta * 9.0, 1.0))

	if is_instance_valid(_node_leg_l) and _rest_pos.has("LegL") and _rest_rot.has("LegL"):
		var lp: Vector3 = _rest_pos["LegL"] as Vector3
		var lr: Vector3 = _rest_rot["LegL"] as Vector3
		var crouch_knee: float = 0.58 * _crouch_blend
		_node_leg_l.position = lp + Vector3(0.0, -crouch_drop_hip, 0.0)
		_node_leg_l.rotation = Vector3(lr.x + sin_s * stride_amp + crouch_knee, lr.y, lr.z)
	if is_instance_valid(_node_leg_r) and _rest_pos.has("LegR") and _rest_rot.has("LegR"):
		var rp: Vector3 = _rest_pos["LegR"] as Vector3
		var rr: Vector3 = _rest_rot["LegR"] as Vector3
		var crouch_knee_r: float = -0.42 * _crouch_blend
		_node_leg_r.position = rp + Vector3(0.0, -crouch_drop_hip, 0.0)
		_node_leg_r.rotation = Vector3(rr.x - sin_s * stride_amp + crouch_knee_r, rr.y, rr.z)

	if is_instance_valid(_node_torso) and _rest_pos.has("Torso") and _rest_rot.has("Torso"):
		var tp: Vector3 = _rest_pos["Torso"] as Vector3
		var tr: Vector3 = _rest_rot["Torso"] as Vector3
		var breath: float = sin(_anim_time * 2.4) * 0.016
		var jitter: float = sin(_anim_time * 28.0) * 0.025 * _crouch_blend if _ai_state == AIState.SUPPRESSED else 0.0
		_node_torso.position = tp + Vector3(0.0, upper_y_off, 0.0)
		_node_torso.rotation = Vector3(tr.x + _lean_x_blend + breath + flinch_pitch - _recoil_kick * 0.20, tr.y + sin_s * stride_amp * 0.14, tr.z + jitter)

	if is_instance_valid(_node_head) and _rest_pos.has("Head") and _rest_rot.has("Head"):
		var hp: Vector3 = _rest_pos["Head"] as Vector3
		var hr: Vector3 = _rest_rot["Head"] as Vector3
		var head_yaw: float = sin(_anim_time * 1.1) * 0.26 if _ai_state == AIState.PATROL else 0.0
		var head_pitch: float = -0.22 * _crouch_blend + _aim_pitch_rad * 0.45 + flinch_pitch * 0.65
		_node_head.position = hp + Vector3(0.0, upper_y_off, 0.0)
		_node_head.rotation = Vector3(hr.x + head_pitch, hr.y + head_yaw, hr.z)

	if is_instance_valid(_node_arm_r) and _rest_pos.has("ArmR") and _rest_rot.has("ArmR"):
		var arp: Vector3 = _rest_pos["ArmR"] as Vector3
		var ar: Vector3 = _rest_rot["ArmR"] as Vector3
		_node_arm_r.position = arp + Vector3(0.0, upper_y_off, _recoil_kick * 0.060)
		_node_arm_r.rotation = Vector3(ar.x + _aim_raise_blend + _recoil_kick * 0.55 + sin_s * stride_amp * 0.12, ar.y, ar.z)
	if is_instance_valid(_node_arm_l) and _rest_pos.has("ArmL") and _rest_rot.has("ArmL"):
		var alp: Vector3 = _rest_pos["ArmL"] as Vector3
		var al: Vector3 = _rest_rot["ArmL"] as Vector3
		_node_arm_l.position = alp + Vector3(0.0, upper_y_off, _recoil_kick * 0.038)
		_node_arm_l.rotation = Vector3(al.x + _aim_raise_blend + _recoil_kick * 0.38 - sin_s * stride_amp * 0.14, al.y, al.z)
	if is_instance_valid(_node_weapon_mount) and _rest_pos.has("WeaponMount") and _rest_rot.has("WeaponMount"):
		var wp: Vector3 = _rest_pos["WeaponMount"] as Vector3
		var wr: Vector3 = _rest_rot["WeaponMount"] as Vector3
		var mount_pitch: float = _aim_raise_blend + _recoil_kick * 0.48
		var mount_arc: Vector3 = _compute_mount_shoulder_arc(mount_pitch)
		_node_weapon_mount.position = wp + mount_arc + Vector3(0.0, upper_y_off, _recoil_kick * 0.16)
		_node_weapon_mount.rotation = Vector3(wr.x + mount_pitch, wr.y, wr.z)

	# Keep dedicated HeadHitbox locked directly onto the animated Head node!
	if is_instance_valid(_head_hitbox):
		var head_local_y: float = 1.57 - crouch_drop_upper
		var head_local_z: float = -0.06 * _crouch_blend
		_head_hitbox.position = Vector3(0.0, head_local_y, head_local_z)


func _process_dead(delta: float) -> void:
	if _death_anim_t < 1.0:
		_death_anim_t = minf(_death_anim_t + delta * 1.85, 1.0)
		var ease_t: float = 1.0 - pow(1.0 - _death_anim_t, 3.0)
		var cur_crouch: float = lerpf(_death_start_crouch, 0.0, ease_t)
		var upper_drop: float = -0.30 * cur_crouch
		var hip_drop: float = -0.18 * cur_crouch

		if is_instance_valid(_visual_pivot):
			_visual_pivot.rotation.x = lerpf(0.0, deg_to_rad(84.0) * _death_fall_dir.y, ease_t)
			_visual_pivot.rotation.z = lerpf(0.0, deg_to_rad(22.0) * _death_fall_dir.x, ease_t)
			_visual_pivot.position.y = lerpf(0.0, 0.12, ease_t)
		if is_instance_valid(_node_leg_l) and _rest_pos.has("LegL") and _rest_rot.has("LegL"):
			var lp: Vector3 = _rest_pos["LegL"] as Vector3
			var lr: Vector3 = _rest_rot["LegL"] as Vector3
			_node_leg_l.position = lp + Vector3(0.0, hip_drop, 0.0)
			_node_leg_l.rotation = lr.lerp(Vector3(lr.x + 0.12, lr.y, lr.z - 0.10), ease_t)
		if is_instance_valid(_node_leg_r) and _rest_pos.has("LegR") and _rest_rot.has("LegR"):
			var rp: Vector3 = _rest_pos["LegR"] as Vector3
			var rr: Vector3 = _rest_rot["LegR"] as Vector3
			_node_leg_r.position = rp + Vector3(0.0, hip_drop, 0.0)
			_node_leg_r.rotation = rr.lerp(Vector3(rr.x - 0.08, rr.y, rr.z + 0.12), ease_t)
		if is_instance_valid(_node_torso) and _rest_pos.has("Torso") and _rest_rot.has("Torso"):
			_node_torso.position = (_rest_pos["Torso"] as Vector3) + Vector3(0.0, upper_drop, 0.0)
			_node_torso.rotation = (_rest_rot["Torso"] as Vector3)
		if is_instance_valid(_node_head) and _rest_pos.has("Head") and _rest_rot.has("Head"):
			var hr: Vector3 = _rest_rot["Head"] as Vector3
			_node_head.position = (_rest_pos["Head"] as Vector3) + Vector3(0.0, upper_drop, 0.0)
			_node_head.rotation = hr.lerp(Vector3(hr.x + 0.22, hr.y + 0.18 * _death_fall_dir.x, hr.z + 0.15 * _death_fall_dir.x), ease_t)
		if is_instance_valid(_node_arm_l) and _rest_pos.has("ArmL") and _rest_rot.has("ArmL"):
			var al: Vector3 = _rest_rot["ArmL"] as Vector3
			_node_arm_l.position = (_rest_pos["ArmL"] as Vector3) + Vector3(0.0, upper_drop, 0.0)
			_node_arm_l.rotation = al.lerp(Vector3(al.x - 0.55, al.y, al.z + 0.48), ease_t)
		if is_instance_valid(_node_arm_r) and _rest_pos.has("ArmR") and _rest_rot.has("ArmR"):
			var ar: Vector3 = _rest_rot["ArmR"] as Vector3
			_node_arm_r.position = (_rest_pos["ArmR"] as Vector3) + Vector3(0.0, upper_drop, 0.0)
			_node_arm_r.rotation = ar.lerp(Vector3(ar.x - 0.45, ar.y, ar.z - 0.42), ease_t)
		if is_instance_valid(_node_weapon_mount) and _rest_pos.has("WeaponMount") and _rest_rot.has("WeaponMount"):
			var wr: Vector3 = _rest_rot["WeaponMount"] as Vector3
			_node_weapon_mount.position = (_rest_pos["WeaponMount"] as Vector3) + Vector3(0.0, upper_drop, 0.0)
			_node_weapon_mount.rotation = wr.lerp(Vector3(wr.x - 0.35, wr.y, wr.z + 0.30), ease_t)

	if _death_cleanup_timer > 0.0:
		_death_cleanup_timer -= delta
		if _death_cleanup_timer <= 0.0:
			queue_free()


# --- Damage & Death Callbacks ---

func _on_damaged(
	amount: float,
	damage_type: int,
	_hit_zone: int,
	_world_pos: Vector3,
	attacker_pos: Vector3,
	_attacker_name: String,
	_weapon_name: String
) -> void:
	if is_dead:
		return
	_flinch_timer = 0.18
	var sup_add: float = 0.48 if damage_type != GameConstants.DamageType.BALLISTIC else clampf(amount * 0.008, 0.12, 0.30)
	add_suppression(sup_add)
	alert_to(attacker_pos)
	_alert_nearby_allies(attacker_pos, 16.0)


func _on_died(attacker_name: String, killer_weapon_name: String, is_headshot: bool, _world_pos: Vector3) -> void:
	if is_dead:
		return
	is_dead = true
	_ai_state = AIState.DEAD
	velocity = Vector3.ZERO
	_death_anim_t = 0.0
	_death_start_crouch = _crouch_blend
	_death_cleanup_timer = DEATH_CLEANUP_DELAY
	_death_fall_dir = Vector2(randf_range(-1.0, 1.0), 1.0 if randf() > 0.25 else -1.0)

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

	var killer_label: String = attacker_name if attacker_name != "" else "QUAN-31"
	var killer_lower: String = killer_label.to_lower()
	var by_player: bool = (
		killer_label == "QUAN-31"
		or killer_lower.contains("quan-31")
		or killer_lower.contains("player")
		or killer_label == "Phao coi 82mm"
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


# --- EventBus Suppressive Fire Reactions ---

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
	_signals_connected = true


func _disconnect_event_bus() -> void:
	if not _signals_connected:
		return
	var eb: Node = _eb()
	if eb != null:
		if eb.has_signal("weapon_fired") and eb.is_connected("weapon_fired", _on_global_weapon_fired):
			eb.disconnect("weapon_fired", _on_global_weapon_fired)
		if eb.has_signal("explosion_occurred") and eb.is_connected("explosion_occurred", _on_global_explosion):
			eb.disconnect("explosion_occurred", _on_global_explosion)
	_signals_connected = false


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

	# Gunfire sound alerts nearby patrolling enemies
	if dist_sq < 42.0 * 42.0 and _ai_state == AIState.PATROL:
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


# --- Component, Hitbox & GLB Rig Builder ---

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
		_head_hitbox.position = Vector3(0.0, 1.57, 0.0)

		_head_col_shape = CollisionShape3D.new()
		_head_col_shape.name = "HeadShape"
		var sph: SphereShape3D = SphereShape3D.new()
		sph.radius = HEAD_RADIUS
		_head_col_shape.shape = sph
		_head_hitbox.add_child(_head_col_shape)
		add_child(_head_hitbox)
	else:
		_head_col_shape = _head_hitbox.get_node_or_null("HeadShape") as CollisionShape3D

	# 4. Visual Pivot + Articulated Enemy GLB + Weapon GLB
	_visual_pivot = get_node_or_null("VisualPivot") as Node3D
	if _visual_pivot == null:
		_visual_pivot = Node3D.new()
		_visual_pivot.name = "VisualPivot"
		add_child(_visual_pivot)

	if not is_instance_valid(_model_instance):
		var body_scene: PackedScene = _load_cached_scene(model_path)
		if body_scene != null:
			_model_instance = body_scene.instantiate() as Node3D
		if _model_instance == null:
			_model_instance = _create_fallback_soldier_mesh()
		_model_instance.name = "EnemyBodyGLB"
		_visual_pivot.add_child(_model_instance)
		_bind_articulated_nodes()

	_mount_weapon_glb()


func _bind_articulated_nodes() -> void:
	_rest_pos.clear()
	_rest_rot.clear()
	if not is_instance_valid(_model_instance):
		return

	_node_head = _model_instance.find_child("Head", true, false) as Node3D
	_node_torso = _model_instance.find_child("Torso", true, false) as Node3D
	_node_arm_l = _model_instance.find_child("ArmL", true, false) as Node3D
	_node_arm_r = _model_instance.find_child("ArmR", true, false) as Node3D
	_node_leg_l = _model_instance.find_child("LegL", true, false) as Node3D
	_node_leg_r = _model_instance.find_child("LegR", true, false) as Node3D
	_node_weapon_mount = _model_instance.find_child("WeaponMount", true, false) as Node3D

	var named_nodes: Dictionary = {
		"Head": _node_head,
		"Torso": _node_torso,
		"ArmL": _node_arm_l,
		"ArmR": _node_arm_r,
		"LegL": _node_leg_l,
		"LegR": _node_leg_r,
		"WeaponMount": _node_weapon_mount,
	}
	for k in named_nodes.keys():
		var n: Node3D = named_nodes[k] as Node3D
		if is_instance_valid(n):
			_rest_pos[k] = n.position
			_rest_rot[k] = n.rotation

	# Mobile shadow budget: Torso + Legs cast crisp silhouette; Head + Arms skip shadow pass
	_apply_soldier_shadow_budget()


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


func _mount_weapon_glb() -> void:
	if is_instance_valid(_weapon_instance):
		_weapon_instance.queue_free()
		_weapon_instance = null
	if is_instance_valid(_muzzle_node):
		_muzzle_node.queue_free()
		_muzzle_node = null

	var parent_mount: Node3D = _node_weapon_mount if is_instance_valid(_node_weapon_mount) else _visual_pivot
	if not is_instance_valid(parent_mount):
		return

	var w_glb_path: String = _resolve_weapon_model_path(weapon_id)
	var w_scene: PackedScene = _load_cached_scene(w_glb_path)
	if w_scene != null:
		_weapon_instance = w_scene.instantiate() as Node3D
	if _weapon_instance == null:
		_weapon_instance = Node3D.new()
		var mi: MeshInstance3D = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(0.05, 0.08, 0.56)
		mi.mesh = bm
		_weapon_instance.add_child(mi)

	_weapon_instance.name = "MountedWeapon_" + weapon_id
	_weapon_instance.rotation = Vector3.ZERO
	if weapon_id == GameConstants.WEAPON_B41:
		# Rest RPG tube cleanly above right shoulder pointing straight -Z
		_weapon_instance.scale = Vector3(0.95, 0.95, 0.95)
		_weapon_instance.position = Vector3(0.04, 0.14, 0.04)
	elif weapon_id == GameConstants.WEAPON_RPD:
		_weapon_instance.scale = Vector3(0.90, 0.90, 0.90)
		_weapon_instance.position = Vector3(-0.015, -0.016, 0.065)
	else:
		# Seat AKM snugly into right shoulder pocket with ArmR on grip & ArmL on handguard
		_weapon_instance.scale = Vector3(0.90, 0.90, 0.90)
		_weapon_instance.position = Vector3(-0.015, -0.014, 0.065)
	parent_mount.add_child(_weapon_instance)
	_set_shadow_casting_recursive(_weapon_instance, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	_muzzle_node = Node3D.new()
	_muzzle_node.name = "MuzzlePoint"
	if weapon_id == GameConstants.WEAPON_RPD:
		_muzzle_node.position = Vector3(-0.015, 0.010, -0.56)
	elif weapon_id == GameConstants.WEAPON_B41:
		_muzzle_node.position = Vector3(0.04, 0.16, -0.78)
	else:
		_muzzle_node.position = Vector3(-0.015, 0.008, -0.46)
	parent_mount.add_child(_muzzle_node)

	_apply_initial_ready_pose()


func _compute_mount_shoulder_arc(pitch_rad: float) -> Vector3:
	var wp: Vector3 = _rest_pos.get("WeaponMount", Vector3(0.12, 1.18, -0.30)) as Vector3
	var arp: Vector3 = _rest_pos.get("ArmR", Vector3(0.186, 1.32, 0.0)) as Vector3
	var dy0: float = wp.y - arp.y
	var dz0: float = wp.z - arp.z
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
	_aim_raise_blend = ready_pitch
	var arc: Vector3 = _compute_mount_shoulder_arc(ready_pitch)
	if is_instance_valid(_node_arm_l) and _rest_pos.has("ArmL") and _rest_rot.has("ArmL"):
		_node_arm_l.position = _rest_pos["ArmL"] as Vector3
		_node_arm_l.rotation = (_rest_rot["ArmL"] as Vector3) + Vector3(ready_pitch, 0.0, 0.0)
	if is_instance_valid(_node_arm_r) and _rest_pos.has("ArmR") and _rest_rot.has("ArmR"):
		_node_arm_r.position = _rest_pos["ArmR"] as Vector3
		_node_arm_r.rotation = (_rest_rot["ArmR"] as Vector3) + Vector3(ready_pitch, 0.0, 0.0)
	if is_instance_valid(_node_weapon_mount) and _rest_pos.has("WeaponMount") and _rest_rot.has("WeaponMount"):
		_node_weapon_mount.position = (_rest_pos["WeaponMount"] as Vector3) + arc
		_node_weapon_mount.rotation = (_rest_rot["WeaponMount"] as Vector3) + Vector3(ready_pitch, 0.0, 0.0)


func _create_fallback_soldier_mesh() -> Node3D:
	var r: Node3D = Node3D.new()
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cm: CapsuleMesh = CapsuleMesh.new()
	cm.radius = 0.28
	cm.height = 1.65
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.12, 0.13)
	mi.mesh = cm
	mi.material_override = mat
	mi.position = Vector3(0.0, 0.85, 0.0)
	r.add_child(mi)
	return r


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

	display_name = str(data.get("display_name", "Linh bo binh Pol Pot"))
	weapon_id = str(data.get("weapon", "akm"))
	weapon_display_name = str(data.get("weapon_display_name", weapon_id.to_upper()))
	max_hp = maxf(float(data.get("max_hp", 85.0)), 1.0)
	move_speed = maxf(float(data.get("speed", 4.2)), 0.0)
	fire_rate = maxf(float(data.get("fire_rate", 0.26)), 0.08)
	burst_len = maxi(int(data.get("burst_len", 3)), 1)
	burst_pause = maxf(float(data.get("burst_pause", 1.15)), 0.25)
	weapon_damage = maxf(float(data.get("damage", 9.0)), 1.0)
	accuracy = clampf(float(data.get("accuracy", 0.70)), 0.1, 0.99)
	sight_range = maxf(float(data.get("sight_range", 62.0)), 10.0)
	preferred_range = maxf(float(data.get("preferred_range", 24.0)), 8.0)
	flank_bias = clampf(float(data.get("flank_bias", 0.45)), 0.0, 1.0)
	suppression_power = clampf(float(data.get("suppression_power", 0.10)), 0.02, 0.50)
	is_static = bool(data.get("is_static", false))
	fires_rockets = bool(data.get("fires_rockets", false))
	calls_mortar = bool(data.get("calls_mortar", false))
	mortar_interval = maxf(float(data.get("mortar_interval", 13.5)), 5.0)
	model_path = str(data.get("model_path", DEFAULT_MODEL_PATH))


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
		_:
			return "res://assets/models/weapons/akm_rifle.glb"


func _load_cached_scene(res_path: String) -> PackedScene:
	if res_path == "" or not ResourceLoader.exists(res_path):
		return null
	return load(res_path) as PackedScene


func _face_direction(dir_flat: Vector3, delta: float, turn_speed: float) -> void:
	if dir_flat.length_squared() < 0.0001:
		return
	var target_yaw: float = atan2(-dir_flat.x, -dir_flat.z)
	var diff: float = angle_difference(rotation.y, target_yaw)
	var max_step: float = turn_speed * delta
	rotation.y += clampf(diff, -max_step, max_step)


func _get_muzzle_world_pos() -> Vector3:
	if is_instance_valid(_muzzle_node):
		return _muzzle_node.global_position
	var fwd: Vector3 = -global_transform.basis.z.normalized()
	return global_position + Vector3(0.0, 1.32 - 0.34 * _crouch_blend, 0.0) + fwd * 0.55


func _get_target_aim_point(target: Node3D) -> Vector3:
	if target.is_in_group("vehicle") or target.is_in_group("ally_vehicle"):
		return target.global_position + Vector3(0.0, 1.25, 0.0)
	if target.is_in_group("player"):
		var st_val: Variant = target.get("stance")
		if st_val != null and int(st_val) == GameConstants.Stance.CROUCHING:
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
	var world: World3D = get_world_3d()
	if world == null or world.direct_space_state == null:
		return false
	var eye_y: float = lerpf(1.52, 1.06, _crouch_blend)
	var eye_origin: Vector3 = global_position + Vector3(0.0, eye_y, 0.0)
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
			"display_name": "Linh bo binh Pol Pot",
			"weapon": "akm", "weapon_display_name": "AKM 7.62mm",
			"max_hp": 85.0, "speed": 4.2, "fire_rate": 0.26, "burst_len": 3, "burst_pause": 1.15,
			"damage": 9.0, "accuracy": 0.70, "sight_range": 62.0, "preferred_range": 24.0,
			"flank_bias": 0.45, "suppression_power": 0.09, "is_static": false,
			"fires_rockets": false, "calls_mortar": false, "model_path": DEFAULT_MODEL_PATH,
		},
		"kr_rpd": {
			"display_name": "Xa thu trung lien RPD",
			"weapon": "rpd", "weapon_display_name": "RPD 7.62mm",
			"max_hp": 115.0, "speed": 3.4, "fire_rate": 0.14, "burst_len": 7, "burst_pause": 1.65,
			"damage": 8.0, "accuracy": 0.62, "sight_range": 72.0, "preferred_range": 36.0,
			"flank_bias": 0.15, "suppression_power": 0.18, "is_static": false,
			"fires_rockets": false, "calls_mortar": false, "model_path": DEFAULT_MODEL_PATH,
		},
		"kr_b40": {
			"display_name": "Xa thu B40 chong tang",
			"weapon": "b41", "weapon_display_name": "B40 chong tang",
			"max_hp": 105.0, "speed": 3.6, "fire_rate": 4.8, "burst_len": 1, "burst_pause": 3.4,
			"damage": 75.0, "accuracy": 0.78, "sight_range": 75.0, "preferred_range": 38.0,
			"flank_bias": 0.25, "suppression_power": 0.22, "is_static": false,
			"fires_rockets": true, "calls_mortar": false, "model_path": DEFAULT_MODEL_PATH,
		},
		"kr_officer": {
			"display_name": "Chi huy chot Khmer Do",
			"weapon": "akm", "weapon_display_name": "AKM 7.62mm",
			"max_hp": 130.0, "speed": 4.6, "fire_rate": 0.20, "burst_len": 4, "burst_pause": 0.90,
			"damage": 11.0, "accuracy": 0.78, "sight_range": 70.0, "preferred_range": 22.0,
			"flank_bias": 0.65, "suppression_power": 0.11, "is_static": false,
			"fires_rockets": false, "calls_mortar": false, "model_path": DEFAULT_MODEL_PATH,
		},
		"kr_dshk_gunner": {
			"display_name": "Xa thu dai lien DShK 12.7mm",
			"weapon": "rpd", "weapon_display_name": "DShK 12.7mm",
			"max_hp": 140.0, "speed": 0.0, "fire_rate": 0.15, "burst_len": 9, "burst_pause": 1.85,
			"damage": 12.0, "accuracy": 0.68, "sight_range": 95.0, "preferred_range": 48.0,
			"flank_bias": 0.0, "suppression_power": 0.28, "is_static": true,
			"fires_rockets": false, "calls_mortar": false, "model_path": DEFAULT_MODEL_PATH,
		},
		"kr_mortar_crew": {
			"display_name": "Khau doi coi 82mm dich",
			"weapon": "akm", "weapon_display_name": "AKM 7.62mm",
			"max_hp": 95.0, "speed": 2.2, "fire_rate": 0.32, "burst_len": 2, "burst_pause": 1.35,
			"damage": 8.5, "accuracy": 0.60, "sight_range": 55.0, "preferred_range": 34.0,
			"flank_bias": 0.10, "suppression_power": 0.08, "is_static": false,
			"fires_rockets": false, "calls_mortar": true, "mortar_interval": 13.5, "model_path": DEFAULT_MODEL_PATH,
		},
	}
