class_name VehicleController
extends CharacterBody3D

# Combined-Arms Armored Vehicle Controller (T-54 Main Battle Tank & M113 APC)
# Supports Allied VN ("vn") and Enemy Khmer Rouge ("kr") Factions, Waypoint Navigation,
# Polite Player Yielding, Turret Tracking, 100mm Cannon & .50cal Bursts, Rear Weakspot Armor,
# Visible Barrel Recoil & Fiery Cook-Off Destruction Wrecks.

const GRAVITY: float = 20.0
const T54_GLB_PATH: String = "res://assets/models/vehicles/tank_t54.glb"
const M113_GLB_PATH: String = "res://assets/models/vehicles/apc_m113.glb"

const T54_MAX_HP: float = 900.0
const T54_ARMOR_RATING: float = 0.90
const T54_SPEED: float = 4.2
const T54_TURN_SPEED: float = 0.85
const T54_TURRET_SPEED: float = 1.05
const T54_CANNON_COOLDOWN: float = 4.6
const T54_CANNON_SPEED: float = 65.0
const T54_CANNON_DAMAGE: float = 280.0
const T54_CANNON_RADIUS: float = 8.5
const T54_ENGAGE_RANGE: float = 115.0

const M113_MAX_HP: float = 420.0
const M113_ARMOR_RATING: float = 0.80
const M113_SPEED: float = 5.5
const M113_TURN_SPEED: float = 1.25
const M113_TURRET_SPEED: float = 2.15
const M113_MG_FIRE_INTERVAL: float = 0.13
const M113_MG_BURST_LEN: int = 6
const M113_MG_BURST_PAUSE: float = 1.65
const M113_MG_DAMAGE: float = 16.0
const M113_ENGAGE_RANGE: float = 88.0

static var _audio_arity_cache: Dictionary = {}

# Vehicle Identity & Configuration
var vehicle_id: String = ""
var vehicle_type: String = "tank_t54"
var faction: String = GameConstants.FACTION_VN
var display_name: String = "Xe tang T-54"
var max_hp: float = T54_MAX_HP
var armor_rating: float = T54_ARMOR_RATING
var move_speed: float = T54_SPEED
var hull_turn_speed: float = T54_TURN_SPEED
var turret_turn_speed: float = T54_TURRET_SPEED
var engage_range: float = T54_ENGAGE_RANGE

# Runtime State
var is_dead: bool = false
var _configured: bool = false
var _applying_ap_bonus: bool = false
var _damaged_smoke_emitted: bool = false

# Stage B Armored Escort track mobility & field repair state
var _is_immobilized: bool = false
var _repair_elapsed: float = 0.0
var _track_damage_triggered: bool = false
var _last_repair_emit_progress: float = 0.0

var _waypoints: Array[Vector3] = []
var _waypoint_idx: int = 0
var _current_speed: float = 0.0

var _current_target: Node3D = null
var _target_scan_timer: float = 0.0
var _fire_cooldown: float = 1.0
var _burst_shots_left: int = M113_MG_BURST_LEN
var _burst_pause_timer: float = 0.0
var _whiz_cooldown: float = 0.0
var _status_emit_timer: float = 0.0
var _last_emitted_pos: Vector3 = Vector3.ZERO
var _wreck_smoke_timer: float = 0.0

# Visual, Collider & Articulated Nodes
var damageable: DamageableComponent = null
var _hull_col_shape: CollisionShape3D = null
var _turret_col_shape: CollisionShape3D = null
var _rear_weakspot: Area3D = null
var _rear_col_shape: CollisionShape3D = null

var _visual_pivot: Node3D = null
var _model_instance: Node3D = null
var _hull_node: Node3D = null
var _turret_node: Node3D = null
var _barrel_node: Node3D = null

var _hull_rest_pos: Vector3 = Vector3.ZERO
var _barrel_rest_pos: Vector3 = Vector3.ZERO
var _barrel_rest_rot: Vector3 = Vector3.ZERO
var _barrel_recoil: float = 0.0
var _hull_rock_pitch: float = 0.0
var _hull_rock_vel: float = 0.0
var _engine_idle_time: float = 0.0

# External & Autoload References
var _ballistics: ProjectileBallistics = null
var _cached_eb: Node = null
var _cached_audio: Node = null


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


func _ready() -> void:
	collision_layer = GameConstants.LAYER_VEHICLE | GameConstants.LAYER_PROJECTILE_HITBOX
	collision_mask = GameConstants.LAYER_WORLD_STATIC | GameConstants.LAYER_DESTRUCTIBLE
	floor_stop_on_slope = true
	floor_max_angle = deg_to_rad(42.0)
	floor_snap_length = 0.48

	set_meta("surface_material", GameConstants.SurfaceMaterial.METAL)

	if not _configured:
		_apply_vehicle_profile(vehicle_type, faction)
	_sync_faction_groups()
	_ensure_components_and_rig()

	_target_scan_timer = randf_range(0.05, 0.25)
	_last_emitted_pos = global_position
	_emit_status_signal()


func configure_vehicle(
	veh_id: String,
	veh_type: String,
	veh_faction: String,
	route_waypoints: Array,
	ballistics_ref: ProjectileBallistics
) -> void:
	vehicle_id = veh_id if veh_id != "" else ("veh_%d" % get_instance_id())
	var clean_type: String = veh_type.to_lower()
	if clean_type != "tank_t54" and clean_type != "apc_m113":
		clean_type = "apc_m113" if clean_type.contains("m113") or clean_type.contains("apc") else "tank_t54"
	var clean_faction: String = GameConstants.FACTION_KR if veh_faction.to_lower() == GameConstants.FACTION_KR else GameConstants.FACTION_VN

	var type_changed: bool = (_configured and (clean_type != vehicle_type or clean_faction != faction))
	vehicle_type = clean_type
	faction = clean_faction
	_ballistics = ballistics_ref

	_apply_vehicle_profile(vehicle_type, faction)
	set_waypoints(route_waypoints)
	_configured = true

	is_dead = false
	_damaged_smoke_emitted = false
	_is_immobilized = false
	_repair_elapsed = 0.0
	_track_damage_triggered = false
	_last_repair_emit_progress = 0.0
	_current_speed = 0.0
	_fire_cooldown = 1.0
	_burst_shots_left = M113_MG_BURST_LEN
	_burst_pause_timer = 0.0
	_barrel_recoil = 0.0
	_hull_rock_pitch = 0.0
	_hull_rock_vel = 0.0

	_sync_faction_groups()
	if type_changed:
		_rebuild_visual_and_colliders()
	else:
		_ensure_components_and_rig()

	if is_instance_valid(damageable):
		damageable.faction = faction
		damageable.armor_rating = armor_rating
		damageable.display_name = display_name
		damageable.weakspot_multiplier = 2.2
		damageable.reset_health(max_hp)

	if is_inside_tree():
		_emit_status_signal()


# --- Public Helpers ---

func is_alive() -> bool:
	if is_dead:
		return false
	if is_instance_valid(damageable):
		return not damageable.is_dead
	return true


func get_hp_ratio() -> float:
	if is_dead:
		return 0.0
	if is_instance_valid(damageable):
		return damageable.get_hp_ratio()
	return 1.0


func set_waypoints(pts: Array) -> void:
	_waypoints.clear()
	_waypoint_idx = 0
	for item in pts:
		if item is Vector3:
			_waypoints.append(item as Vector3)
		elif item is Array:
			var a: Array = item as Array
			if a.size() >= 3:
				_waypoints.append(Vector3(float(a[0]), float(a[1]), float(a[2])))


func get_hull_node() -> Node3D:
	return _hull_node


func get_turret_node() -> Node3D:
	return _turret_node


func get_barrel_node() -> Node3D:
	return _barrel_node


func get_damageable() -> DamageableComponent:
	return damageable


func get_faction() -> String:
	return faction


func get_vehicle_type() -> String:
	return vehicle_type


func is_immobilized() -> bool:
	return _is_immobilized and not is_dead


func get_repair_progress() -> float:
	if is_dead:
		return 0.0
	return clampf(_repair_elapsed / maxf(GameConstants.VEHICLE_TRACK_REPAIR_SEC, 0.1), 0.0, 1.0)


func apply_track_damage(amount: float = 0.0) -> void:
	if is_dead:
		return
	_track_damage_triggered = true
	if amount > 0.0 and is_instance_valid(damageable) and not damageable.is_dead:
		damageable.apply_damage(
			amount,
			GameConstants.DamageType.EXPLOSIVE,
			GameConstants.HitZone.TORSO,
			global_position + Vector3(0.0, 0.55, 0.0),
			global_position,
			"",
			"Track Damage"
		)
	if is_dead:
		return
	_is_immobilized = true
	_repair_elapsed = 0.0
	_last_repair_emit_progress = 0.0
	_current_speed = 0.0
	velocity.x = 0.0
	velocity.z = 0.0
	var eb: Node = _eb()
	if eb != null and eb.has_signal("vehicle_mobility_changed"):
		eb.emit_signal("vehicle_mobility_changed", vehicle_id, true, 0.0)


# --- Physics Loop ---

func _physics_process(delta: float) -> void:
	if is_dead:
		_process_destroyed_wreck(delta)
		return

	if _fire_cooldown > 0.0:
		_fire_cooldown = maxf(_fire_cooldown - delta, 0.0)
	if _burst_pause_timer > 0.0:
		_burst_pause_timer = maxf(_burst_pause_timer - delta, 0.0)
	if _whiz_cooldown > 0.0:
		_whiz_cooldown = maxf(_whiz_cooldown - delta, 0.0)

	_process_waypoint_navigation(delta)
	_scan_hostile_targets(delta)
	_process_turret_and_weapons(delta)
	_update_recoil_and_suspension(delta)
	_update_status_telemetry(delta)


func _process_waypoint_navigation(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif velocity.y < 0.0:
		velocity.y = -0.15

	if _is_immobilized:
		_current_speed = 0.0
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		var repair_dur: float = maxf(GameConstants.VEHICLE_TRACK_REPAIR_SEC, 0.1)
		_repair_elapsed = minf(_repair_elapsed + maxf(delta, 0.0), repair_dur)
		var prog: float = clampf(_repair_elapsed / repair_dur, 0.0, 1.0)
		if _repair_elapsed >= repair_dur:
			_is_immobilized = false
			_last_repair_emit_progress = 1.0
			var eb_done: Node = _eb()
			if eb_done != null and eb_done.has_signal("vehicle_mobility_changed"):
				eb_done.emit_signal("vehicle_mobility_changed", vehicle_id, false, 1.0)
		elif prog - _last_repair_emit_progress >= 0.10:
			_last_repair_emit_progress = prog
			var eb_prog: Node = _eb()
			if eb_prog != null and eb_prog.has_signal("vehicle_mobility_changed"):
				eb_prog.emit_signal("vehicle_mobility_changed", vehicle_id, true, prog)
		return

	var want_move: bool = false
	var target_speed: float = 0.0

	if _waypoint_idx < _waypoints.size():
		var wp: Vector3 = _waypoints[_waypoint_idx]
		var to_wp: Vector3 = wp - global_position
		to_wp.y = 0.0
		var dist: float = to_wp.length()
		if dist <= 2.4:
			_waypoint_idx += 1
		else:
			want_move = true
			var dir_flat: Vector3 = to_wp.normalized()
			var desired_yaw: float = atan2(-dir_flat.x, -dir_flat.z)
			var yaw_diff: float = angle_difference(rotation.y, desired_yaw)
			var max_step: float = hull_turn_speed * delta
			rotation.y += clampf(yaw_diff, -max_step, max_step)

			# Slow down during sharp hull pivot turns or when approaching final stop
			var align_factor: float = clampf(1.0 - absf(yaw_diff) / 1.35, 0.20, 1.0)
			target_speed = move_speed * align_factor
			if _waypoint_idx == _waypoints.size() - 1 and dist < 6.0:
				target_speed *= clampf(dist / 6.0, 0.35, 1.0)

	# Friendly VN armored vehicles politely yield if player is directly in front
	if want_move and faction == GameConstants.FACTION_VN and _is_player_directly_ahead():
		target_speed = 0.0

	var accel: float = 3.2 if target_speed > _current_speed else 6.5
	_current_speed = move_toward(_current_speed, target_speed, accel * delta)

	var fwd: Vector3 = -global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() > 0.0001:
		fwd = fwd.normalized()
	else:
		fwd = Vector3.FORWARD

	velocity.x = fwd.x * _current_speed
	velocity.z = fwd.z * _current_speed
	move_and_slide()


func _is_player_directly_ahead() -> bool:
	var tree: SceneTree = get_tree()
	if tree == null:
		return false
	var fwd: Vector3 = -global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.0001:
		return false
	fwd = fwd.normalized()
	var right: Vector3 = global_transform.basis.x
	right.y = 0.0
	if right.length_squared() > 0.0001:
		right = right.normalized()

	var stop_dist: float = 7.2 if vehicle_type == "tank_t54" else 6.2
	for p in tree.get_nodes_in_group("player"):
		if not (p is Node3D) or not is_instance_valid(p):
			continue
		var p3d: Node3D = p as Node3D
		var delta_v: Vector3 = p3d.global_position - global_position
		delta_v.y = 0.0
		var d: float = delta_v.length()
		if d < 0.1 or d > stop_dist:
			continue
		var fwd_proj: float = delta_v.dot(fwd)
		var lat_proj: float = absf(delta_v.dot(right))
		if fwd_proj > 1.5 and fwd_proj < stop_dist and lat_proj < 2.65:
			return true
	return false


# --- Target Selection, Turret Tracking & Weapons ---

func _scan_hostile_targets(delta: float) -> void:
	_target_scan_timer -= delta
	if _target_scan_timer > 0.0:
		if is_instance_valid(_current_target) and not _is_valid_hostile(_current_target):
			_current_target = null
		return
	_target_scan_timer = 0.26

	var tree: SceneTree = get_tree()
	if tree == null:
		return

	var groups: Array[String] = []
	if faction == GameConstants.FACTION_VN:
		groups = ["enemy", "vehicle", "destructible"]
	else:
		groups = ["ally_vehicle", "vehicle", "player", "squad"]

	var best_target: Node3D = null
	var best_score: float = -999999.0
	var seen_ids: Dictionary = {}
	var my_pos: Vector3 = global_position

	for grp in groups:
		for n in tree.get_nodes_in_group(grp):
			if not (n is Node3D) or not is_instance_valid(n) or n == self:
				continue
			var nid: int = n.get_instance_id()
			if seen_ids.has(nid):
				continue
			seen_ids[nid] = true

			var cand: Node3D = n as Node3D
			if not _is_valid_hostile(cand):
				continue

			var dist: float = my_pos.distance_to(cand.global_position)
			if dist > engage_range or dist < 3.5:
				continue

			var aim_pt: Vector3 = _get_target_aim_point(cand)
			if not _has_turret_los(cand, aim_pt):
				continue

			var score: float = 140.0 - dist
			if cand.is_in_group("vehicle") or cand.is_in_group("ally_vehicle"):
				score += 65.0 if vehicle_type == "tank_t54" else 28.0
			elif cand.is_in_group("destructible"):
				score -= 35.0
			elif cand.is_in_group("player"):
				score += 22.0
			elif cand.has_method("get_archetype_id"):
				var arch: String = str(cand.call("get_archetype_id"))
				if arch == "kr_b40" or arch == "kr_dshk_gunner":
					score += 32.0

			if score > best_score:
				best_score = score
				best_target = cand

	_current_target = best_target


func _process_turret_and_weapons(delta: float) -> void:
	if not is_instance_valid(_turret_node):
		return

	if not is_instance_valid(_current_target) or not _is_valid_hostile(_current_target):
		_current_target = null
		# Return turret gradually toward hull forward
		var yaw_home: float = angle_difference(_turret_node.rotation.y, 0.0)
		var home_step: float = turret_turn_speed * 0.55 * delta
		_turret_node.rotation.y += clampf(yaw_home, -home_step, home_step)
		if is_instance_valid(_barrel_node):
			_barrel_node.rotation.x = move_toward(_barrel_node.rotation.x, _barrel_rest_rot.x, delta * 0.6)
		return

	var target_aim: Vector3 = _get_target_aim_point(_current_target)
	var turret_parent: Node3D = _turret_node.get_parent() as Node3D
	if not is_instance_valid(turret_parent):
		return

	var local_target: Vector3 = turret_parent.to_local(target_aim) - _turret_node.position
	var horiz_dist: float = Vector2(local_target.x, local_target.z).length()
	if horiz_dist < 0.05:
		return

	var desired_yaw: float = atan2(-local_target.x, -local_target.z)
	var yaw_err: float = angle_difference(_turret_node.rotation.y, desired_yaw)
	var max_yaw_step: float = turret_turn_speed * delta
	_turret_node.rotation.y += clampf(yaw_err, -max_yaw_step, max_yaw_step)

	if is_instance_valid(_barrel_node):
		var desired_pitch: float = clampf(atan2(local_target.y - 0.32, maxf(horiz_dist, 1.0)), deg_to_rad(-6.0), deg_to_rad(18.0))
		_barrel_node.rotation.x = move_toward(_barrel_node.rotation.x, _barrel_rest_rot.x + desired_pitch, delta * 1.4)

	# Fire when aligned on target
	if absf(yaw_err) <= deg_to_rad(8.5):
		if vehicle_type == "tank_t54":
			_try_fire_t54_cannon(target_aim)
		else:
			_try_fire_m113_mg(target_aim)


func _try_fire_t54_cannon(target_aim: Vector3) -> void:
	if _fire_cooldown > 0.0:
		return
	var ballistics: ProjectileBallistics = _resolve_ballistics()
	if ballistics == null:
		return

	_fire_cooldown = T54_CANNON_COOLDOWN * randf_range(0.92, 1.12)
	var muzzle_pos: Vector3 = _get_muzzle_world_pos()
	var to_target: Vector3 = target_aim - muzzle_pos
	var dist: float = to_target.length()
	var dir: Vector3 = to_target.normalized()
	if dir.length_squared() < 0.001:
		dir = -_turret_node.global_transform.basis.z.normalized()
	# Slight elevation lead compensating rocket gravity over flight time
	var flight_t: float = dist / maxf(T54_CANNON_SPEED, 10.0)
	dir = (dir + Vector3(0.0, 0.5 * ProjectileBallistics.GRAVITY_ROCKET * flight_t / maxf(T54_CANNON_SPEED, 10.0), 0.0)).normalized()

	var launch_pos: Vector3 = muzzle_pos + dir * 0.45
	ballistics.spawn_rocket(
		launch_pos,
		dir,
		T54_CANNON_SPEED,
		T54_CANNON_DAMAGE,
		T54_CANNON_RADIUS,
		faction,
		display_name,
		"Phao 100mm T-54"
	)

	# Visible barrel recoil kickback + punchy hull pitch rock on 100mm discharge
	_barrel_recoil = 0.58
	_hull_rock_vel = -deg_to_rad(16.0)

	var vfx_id: String = "vn_cannon" if faction == GameConstants.FACTION_VN else "kr_cannon"
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("weapon_fired", vfx_id, muzzle_pos, dir, false)

	_call_audio_pos("play_tank_cannon", muzzle_pos, "play_explosion")
	_apply_nearby_player_shake(muzzle_pos, 26.0, 0.48)


func _try_fire_m113_mg(target_aim: Vector3) -> void:
	if _fire_cooldown > 0.0 or _burst_pause_timer > 0.0:
		return
	if _burst_shots_left <= 0:
		_burst_shots_left = M113_MG_BURST_LEN

	_fire_cooldown = M113_MG_FIRE_INTERVAL
	_burst_shots_left -= 1
	if _burst_shots_left <= 0:
		_burst_pause_timer = M113_MG_BURST_PAUSE * randf_range(0.85, 1.2)
		_burst_shots_left = M113_MG_BURST_LEN

	var muzzle_pos: Vector3 = _get_muzzle_world_pos()
	var base_dir: Vector3 = (target_aim - muzzle_pos).normalized()
	if base_dir.length_squared() < 0.001:
		base_dir = -_turret_node.global_transform.basis.z.normalized()

	# Slight .50cal dispersion cone
	var spread_rad: float = deg_to_rad(2.3)
	var right_v: Vector3 = base_dir.cross(Vector3.UP)
	if right_v.length_squared() < 0.001:
		right_v = Vector3.RIGHT
	else:
		right_v = right_v.normalized()
	var up_v: Vector3 = right_v.cross(base_dir).normalized()
	var ang: float = randf() * TAU
	var rad_s: float = sqrt(randf()) * spread_rad
	var shot_dir: Vector3 = (base_dir + right_v * (cos(ang) * rad_s) + up_v * (sin(ang) * rad_s)).normalized()

	_barrel_recoil = 0.08
	var vfx_id: String = "vn_dshk" if faction == GameConstants.FACTION_VN else "dshk"
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("weapon_fired", vfx_id, muzzle_pos, shot_dir, false)

	var au: Node = _audio()
	if au != null and au.has_method("play_weapon_shot"):
		au.call("play_weapon_shot", "dshk", muzzle_pos, false)

	# Ballistic raycast hit resolution
	var world: World3D = get_world_3d()
	if world == null or world.direct_space_state == null:
		return

	var end_pos: Vector3 = muzzle_pos + shot_dir * (engage_range + 20.0)
	var mask: int = GameConstants.MASK_BULLET_HIT
	if faction == GameConstants.FACTION_KR:
		mask = mask | GameConstants.LAYER_PLAYER
	var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(muzzle_pos, end_pos, mask)
	rq.collide_with_bodies = true
	rq.collide_with_areas = true
	rq.exclude = [get_rid()]

	var hit: Dictionary = world.direct_space_state.intersect_ray(rq)
	var seg_end: Vector3 = end_pos
	var hit_player_direct: bool = false

	if not hit.is_empty():
		var hit_pos: Vector3 = hit.get("position", end_pos) as Vector3
		var hit_normal: Vector3 = hit.get("normal", Vector3.UP) as Vector3
		seg_end = hit_pos
		var col_obj: Object = hit.get("collider", null)
		if col_obj is Node:
			var col_node: Node = col_obj as Node
			var root_t: Node = _resolve_target_node(col_node)
			var comp: DamageableComponent = _find_damageable(col_node)
			if comp == null and root_t != null:
				comp = _find_damageable(root_t)

			if comp != null and comp.faction != faction:
				comp.apply_damage(
					M113_MG_DAMAGE,
					GameConstants.DamageType.BALLISTIC,
					GameConstants.HitZone.TORSO,
					hit_pos,
					muzzle_pos,
					display_name,
					"Dai lien 12.7mm M113"
				)
				if root_t != null and root_t.is_in_group("player"):
					hit_player_direct = true
					if root_t.has_method("add_suppression"):
						root_t.call("add_suppression", 0.24)
					if root_t.has_method("apply_camera_shake"):
						root_t.call("apply_camera_shake", 0.18)
				if eb != null:
					var surf: int = GameConstants.SurfaceMaterial.METAL if (root_t != null and root_t.is_in_group("vehicle")) else GameConstants.SurfaceMaterial.FLESH
					eb.emit_signal("bullet_impact", hit_pos, hit_normal, surf, false)
			elif root_t != null and (root_t.is_in_group("destructible") or root_t.has_method("apply_damage")):
				_invoke_destructible_damage(root_t, M113_MG_DAMAGE * 1.4, GameConstants.DamageType.BALLISTIC, hit_pos, muzzle_pos)
				if eb != null:
					eb.emit_signal("bullet_impact", hit_pos, hit_normal, GameConstants.SurfaceMaterial.WOOD, false)
			else:
				if eb != null:
					eb.emit_signal("bullet_impact", hit_pos, hit_normal, GameConstants.SurfaceMaterial.DIRT, false)

	if faction == GameConstants.FACTION_KR and not hit_player_direct:
		_check_player_whiz(muzzle_pos, seg_end)


func _update_recoil_and_suspension(delta: float) -> void:
	if _barrel_recoil > 0.0005:
		var recover_rate: float = 4.2 if vehicle_type == "tank_t54" else 18.0
		_barrel_recoil = lerpf(_barrel_recoil, 0.0, minf(delta * recover_rate, 1.0))
	else:
		_barrel_recoil = 0.0

	if is_instance_valid(_barrel_node):
		_barrel_node.position = _barrel_rest_pos + Vector3(0.0, 0.0, _barrel_recoil)

	# Subtle diesel engine idle tremor (max 0.004m damped vibration on Hull while alive)
	_engine_idle_time += delta
	if is_instance_valid(_hull_node):
		var speed_factor: float = clampf(_current_speed / maxf(move_speed, 1.0), 0.0, 1.0)
		var vib_freq: float = lerpf(24.0, 38.0, speed_factor)
		var vib_amp: float = lerpf(0.0030, 0.0040, speed_factor)
		var tremor_y: float = (sin(_engine_idle_time * vib_freq) * 0.7 + sin(_engine_idle_time * vib_freq * 1.73) * 0.3) * vib_amp
		_hull_node.position = _hull_rest_pos + Vector3(0.0, tremor_y, 0.0)

	# Spring-damped hull pitch rock on tank cannon discharge
	if absf(_hull_rock_pitch) > 0.0002 or absf(_hull_rock_vel) > 0.0002:
		var spring_acc: float = -34.0 * _hull_rock_pitch - 7.5 * _hull_rock_vel
		_hull_rock_vel += spring_acc * delta
		_hull_rock_pitch = clampf(_hull_rock_pitch + _hull_rock_vel * delta, deg_to_rad(-5.0), deg_to_rad(5.0))
		if is_instance_valid(_visual_pivot):
			_visual_pivot.rotation.x = _hull_rock_pitch
	elif _hull_rock_pitch != 0.0 or _hull_rock_vel != 0.0:
		_hull_rock_pitch = 0.0
		_hull_rock_vel = 0.0
		if is_instance_valid(_visual_pivot):
			_visual_pivot.rotation.x = 0.0


func _update_status_telemetry(delta: float) -> void:
	_status_emit_timer -= delta
	if _status_emit_timer <= 0.0:
		_status_emit_timer = 0.45
		if global_position.distance_squared_to(_last_emitted_pos) > 0.4:
			_last_emitted_pos = global_position
			_emit_status_signal()


func _emit_status_signal() -> void:
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("vehicle_status_changed", vehicle_id, faction, get_hp_ratio(), global_position)


# --- Damage, AP Overmatch & Fiery Cook-Off Destruction ---

func _on_damaged(
	_amount: float,
	damage_type: int,
	_hit_zone: int,
	world_pos: Vector3,
	attacker_pos: Vector3,
	attacker_name: String,
	weapon_name: String
) -> void:
	if is_dead:
		return

	# Aluminum-armored M113 hit by a 100mm T-54 APHE cannon shell suffers catastrophic penetration (1-shot kill)
	if (
		vehicle_type == "apc_m113"
		and not _applying_ap_bonus
		and weapon_name.contains("100mm")
		and is_instance_valid(damageable)
		and not damageable.is_dead
	):
		_applying_ap_bonus = true
		damageable.apply_damage(
			280.0,
			GameConstants.DamageType.ARMOR_PIERCING,
			GameConstants.HitZone.TORSO,
			world_pos,
			attacker_pos,
			attacker_name,
			weapon_name
		)
		_applying_ap_bonus = false

	if is_dead:
		return

	_emit_status_signal()

	var is_heavy_track_hit: bool = (
		damage_type == GameConstants.DamageType.EXPLOSIVE
		or damage_type == GameConstants.DamageType.ARMOR_PIERCING
		or damage_type == GameConstants.DamageType.ARTILLERY
	)
	if (
		not _track_damage_triggered
		and not _is_immobilized
		and is_heavy_track_hit
		and get_hp_ratio() <= GameConstants.VEHICLE_TRACK_DAMAGE_HP_RATIO
	):
		apply_track_damage(0.0)

	if not _damaged_smoke_emitted and get_hp_ratio() <= 0.45:
		_damaged_smoke_emitted = true
		var eb: Node = _eb()
		if eb != null:
			eb.emit_signal("smoke_cloud_spawned", global_position + Vector3(0.0, 1.7, 0.0), 3.6, 12.0)


func _on_died(attacker_name: String, weapon_name: String, _is_headshot: bool, _world_pos: Vector3) -> void:
	if is_dead:
		return
	is_dead = true
	_is_immobilized = false
	_repair_elapsed = 0.0
	velocity = Vector3.ZERO
	_current_speed = 0.0
	_current_target = null
	_wreck_smoke_timer = 22.0

	# Keep static hull collider as hard battlefield cover, but remove combat targeting groups & weakspot
	if is_in_group("enemy"):
		remove_from_group("enemy")
	if is_in_group("ally_vehicle"):
		remove_from_group("ally_vehicle")
	if is_instance_valid(_rear_weakspot):
		_rear_weakspot.collision_layer = 0
		_rear_weakspot.monitorable = false
	if is_instance_valid(_rear_col_shape):
		_rear_col_shape.set_deferred("disabled", true)

	# Darken all hull/turret/barrel materials to charred steel (safe duplicated materials)
	_apply_charred_steel_materials()

	# Dramatic knocked-out turret sag & stop engine idle tremor
	if is_instance_valid(_hull_node):
		_hull_node.position = _hull_rest_pos
	if is_instance_valid(_turret_node):
		_turret_node.rotation.z += deg_to_rad(7.5)
	if is_instance_valid(_barrel_node):
		_barrel_node.rotation.x -= deg_to_rad(10.0)

	var cookoff_pos: Vector3 = global_position + Vector3(0.0, 1.45, 0.0)
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("explosion_occurred", cookoff_pos, 8.5, 1.85, GameConstants.DamageType.EXPLOSIVE)
		eb.emit_signal("smoke_cloud_spawned", global_position + Vector3(0.0, 1.85, 0.0), 5.8, 28.0)
		eb.emit_signal("vehicle_status_changed", vehicle_id, faction, 0.0, global_position)
		eb.emit_signal("vehicle_destroyed", vehicle_id, faction, global_position)
		var killer_lbl: String = attacker_name if attacker_name != "" else "QUAN-31"
		var weap_lbl: String = weapon_name if weapon_name != "" else "B41 (RPG-7)"
		eb.emit_signal("kill_feed_entry", killer_lbl, display_name, weap_lbl, false)

	var au: Node = _audio()
	if au != null and au.has_method("play_explosion"):
		au.call("play_explosion", cookoff_pos, 1.85)
	_apply_nearby_player_shake(cookoff_pos, 26.0, 0.72)


func _process_destroyed_wreck(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()

	_wreck_smoke_timer -= delta
	if _wreck_smoke_timer <= 0.0:
		_wreck_smoke_timer = 24.0
		var eb: Node = _eb()
		if eb != null:
			eb.emit_signal("smoke_cloud_spawned", global_position + Vector3(0.0, 1.75, 0.0), 4.8, 24.0)


# --- Component, Collider & GLB Rig Builder ---

func _apply_vehicle_profile(v_type: String, v_fac: String) -> void:
	if v_type == "tank_t54":
		max_hp = T54_MAX_HP
		armor_rating = T54_ARMOR_RATING
		move_speed = T54_SPEED
		hull_turn_speed = T54_TURN_SPEED
		turret_turn_speed = T54_TURRET_SPEED
		engage_range = T54_ENGAGE_RANGE
		display_name = "Xe tang T-54" if v_fac == GameConstants.FACTION_VN else "Xe tang dich T-54"
	else:
		max_hp = M113_MAX_HP
		armor_rating = M113_ARMOR_RATING
		move_speed = M113_SPEED
		hull_turn_speed = M113_TURN_SPEED
		turret_turn_speed = M113_TURRET_SPEED
		engage_range = M113_ENGAGE_RANGE
		display_name = "Thiet giap M113" if v_fac == GameConstants.FACTION_VN else "Thiet giap M113 Khmer Do"


func _sync_faction_groups() -> void:
	if not is_in_group("vehicle"):
		add_to_group("vehicle")
	if not is_in_group("damageable"):
		add_to_group("damageable")
	if faction == GameConstants.FACTION_KR:
		if not is_in_group("enemy"):
			add_to_group("enemy")
		if is_in_group("ally_vehicle"):
			remove_from_group("ally_vehicle")
	else:
		if not is_in_group("ally_vehicle"):
			add_to_group("ally_vehicle")
		if is_in_group("enemy"):
			remove_from_group("enemy")


func _rebuild_visual_and_colliders() -> void:
	if is_instance_valid(_model_instance):
		_model_instance.queue_free()
		_model_instance = null
	_hull_node = null
	_turret_node = null
	_barrel_node = null
	if is_instance_valid(_hull_col_shape):
		_hull_col_shape.queue_free()
		_hull_col_shape = null
	if is_instance_valid(_turret_col_shape):
		_turret_col_shape.queue_free()
		_turret_col_shape = null
	if is_instance_valid(_rear_weakspot):
		_rear_weakspot.queue_free()
		_rear_weakspot = null
		_rear_col_shape = null
	_ensure_components_and_rig()


func _ensure_components_and_rig() -> void:
	# 1. DamageableComponent
	damageable = get_node_or_null("DamageableComponent") as DamageableComponent
	if damageable == null:
		damageable = DamageableComponent.new()
		damageable.name = "DamageableComponent"
		damageable.max_hp = max_hp
		damageable.current_hp = max_hp
		damageable.armor_rating = armor_rating
		damageable.faction = faction
		damageable.display_name = display_name
		damageable.weakspot_multiplier = 2.2
		add_child(damageable)
	if not damageable.damaged.is_connected(_on_damaged):
		damageable.damaged.connect(_on_damaged)
	if not damageable.died.is_connected(_on_died):
		damageable.died.connect(_on_died)

	# 2. Main Armored Hull Collider + Turret Dome Collider
	_hull_col_shape = get_node_or_null("HullCollision") as CollisionShape3D
	if _hull_col_shape == null:
		_hull_col_shape = CollisionShape3D.new()
		_hull_col_shape.name = "HullCollision"
		var hull_box: BoxShape3D = BoxShape3D.new()
		if vehicle_type == "tank_t54":
			hull_box.size = Vector3(3.2, 1.50, 5.4)
			_hull_col_shape.position = Vector3(0.0, 0.85, -0.15)
		else:
			hull_box.size = Vector3(2.7, 1.85, 4.3)
			_hull_col_shape.position = Vector3(0.0, 1.02, -0.05)
		_hull_col_shape.shape = hull_box
		add_child(_hull_col_shape)

	if vehicle_type == "tank_t54":
		_turret_col_shape = get_node_or_null("TurretCollision") as CollisionShape3D
		if _turret_col_shape == null:
			_turret_col_shape = CollisionShape3D.new()
			_turret_col_shape.name = "TurretCollision"
			var t_cyl: CylinderShape3D = CylinderShape3D.new()
			t_cyl.radius = 1.18
			t_cyl.height = 0.85
			_turret_col_shape.shape = t_cyl
			_turret_col_shape.position = Vector3(0.0, 1.88, -0.20)
			add_child(_turret_col_shape)

	# 3. Rear Weakspot Area3D (metadata hit_zone = ARMOR_WEAKSPOT -> 2.2x damage from flanking RPG/fire!)
	_rear_weakspot = get_node_or_null("RearWeakspot") as Area3D
	if _rear_weakspot == null:
		_rear_weakspot = Area3D.new()
		_rear_weakspot.name = "RearWeakspot"
		_rear_weakspot.collision_layer = GameConstants.LAYER_VEHICLE | GameConstants.LAYER_PROJECTILE_HITBOX
		_rear_weakspot.collision_mask = 0
		_rear_weakspot.monitoring = false
		_rear_weakspot.monitorable = true
		_rear_weakspot.set_meta("hit_zone", GameConstants.HitZone.ARMOR_WEAKSPOT)
		_rear_weakspot.set_meta("surface_material", GameConstants.SurfaceMaterial.METAL)

		_rear_col_shape = CollisionShape3D.new()
		_rear_col_shape.name = "RearWeakspotShape"
		var rbox: BoxShape3D = BoxShape3D.new()
		if vehicle_type == "tank_t54":
			rbox.size = Vector3(2.35, 1.15, 0.85)
			_rear_weakspot.position = Vector3(0.0, 1.02, 2.75)
		else:
			rbox.size = Vector3(2.15, 1.35, 0.65)
			_rear_weakspot.position = Vector3(0.0, 1.10, 2.35)
		_rear_col_shape.shape = rbox
		_rear_weakspot.add_child(_rear_col_shape)
		add_child(_rear_weakspot)
	else:
		_rear_col_shape = _rear_weakspot.get_node_or_null("RearWeakspotShape") as CollisionShape3D

	# 4. Visual Pivot & Armored Vehicle GLB
	_visual_pivot = get_node_or_null("VisualPivot") as Node3D
	if _visual_pivot == null:
		_visual_pivot = Node3D.new()
		_visual_pivot.name = "VisualPivot"
		add_child(_visual_pivot)

	if not is_instance_valid(_model_instance):
		var glb_path: String = T54_GLB_PATH if vehicle_type == "tank_t54" else M113_GLB_PATH
		var ps: PackedScene = _load_cached_scene(glb_path)
		if ps != null:
			_model_instance = ps.instantiate() as Node3D
		if _model_instance == null:
			_model_instance = _create_fallback_vehicle_mesh()
		_model_instance.name = "VehicleGLB"
		_visual_pivot.add_child(_model_instance)

		_hull_node = _model_instance.find_child("Hull", true, false) as Node3D
		_turret_node = _model_instance.find_child("Turret", true, false) as Node3D
		_barrel_node = _model_instance.find_child("Barrel", true, false) as Node3D
		if is_instance_valid(_hull_node):
			_hull_rest_pos = _hull_node.position
			_set_shadow_casting_recursive(_hull_node, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		if is_instance_valid(_turret_node):
			_set_shadow_casting_recursive(_turret_node, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		if is_instance_valid(_barrel_node):
			_barrel_rest_pos = _barrel_node.position
			_barrel_rest_rot = _barrel_node.rotation
			_set_shadow_casting_recursive(_barrel_node, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

		if faction == GameConstants.FACTION_KR:
			_tint_enemy_vehicle_materials(_model_instance)


func _set_shadow_casting_recursive(node: Node, mode: GeometryInstance3D.ShadowCastingSetting) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = mode
	for child in node.get_children():
		_set_shadow_casting_recursive(child, mode)


func _create_fallback_vehicle_mesh() -> Node3D:
	var r: Node3D = Node3D.new()
	var hull: MeshInstance3D = MeshInstance3D.new()
	hull.name = "Hull"
	var hb: BoxMesh = BoxMesh.new()
	hb.size = Vector3(2.8, 1.4, 5.0)
	hull.mesh = hb
	hull.position = Vector3(0.0, 0.85, 0.0)
	r.add_child(hull)

	var turret: Node3D = Node3D.new()
	turret.name = "Turret"
	turret.position = Vector3(0.0, 1.65, -0.2)
	r.add_child(turret)

	var barrel: Node3D = Node3D.new()
	barrel.name = "Barrel"
	barrel.position = Vector3(0.0, 0.25, -1.0)
	turret.add_child(barrel)
	return r


func _tint_enemy_vehicle_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		var mesh: Mesh = mi.mesh
		if mesh != null:
			for surf_idx in range(mesh.get_surface_count()):
				var base_mat: Material = mi.get_active_material(surf_idx)
				if base_mat is StandardMaterial3D:
					var dup: StandardMaterial3D = (base_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					if not dup.emission_enabled:
						# Captured KR dark charcoal-ochre finish so enemy armor reads cleanly against VN olive
						dup.albedo_color = dup.albedo_color.lerp(Color(0.14, 0.13, 0.11), 0.55)
					mi.set_surface_override_material(surf_idx, dup)
	for child in node.get_children():
		_tint_enemy_vehicle_materials(child)


func _apply_charred_steel_materials() -> void:
	if not is_instance_valid(_model_instance):
		return
	var charred: StandardMaterial3D = StandardMaterial3D.new()
	charred.albedo_color = Color(0.065, 0.06, 0.058)
	charred.metallic = 0.28
	charred.roughness = 0.94
	charred.emission_enabled = false
	_override_materials_recursive(_model_instance, charred)


func _override_materials_recursive(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		mi.material_override = mat
	for child in node.get_children():
		_override_materials_recursive(child, mat)


# --- Targeting, LOS & Helper Utilities ---

func _get_muzzle_world_pos() -> Vector3:
	if is_instance_valid(_barrel_node):
		var tip_z: float = -4.45 if vehicle_type == "tank_t54" else -1.65
		var tip_y: float = 0.0 if vehicle_type == "tank_t54" else 0.02
		return _barrel_node.to_global(Vector3(0.0, tip_y, tip_z))
	if is_instance_valid(_turret_node):
		var fwd: Vector3 = -_turret_node.global_transform.basis.z.normalized()
		return _turret_node.global_position + Vector3(0.0, 0.35, 0.0) + fwd * 2.0
	return global_position + Vector3(0.0, 1.9, 0.0) + (-global_transform.basis.z.normalized() * 2.5)


func _get_target_aim_point(target: Node3D) -> Vector3:
	if target.is_in_group("vehicle") or target.is_in_group("ally_vehicle"):
		return target.global_position + Vector3(0.0, 1.15, 0.0)
	if target.is_in_group("destructible"):
		return target.global_position + Vector3(0.0, 1.10, 0.0)
	return target.global_position + Vector3(0.0, 1.05, 0.0)


func _is_valid_hostile(node: Node3D) -> bool:
	if node == self or not is_instance_valid(node):
		return false
	if faction == GameConstants.FACTION_VN:
		if node.is_in_group("player") or node.is_in_group("squad") or node.is_in_group("ally_vehicle"):
			return false
		if node.is_in_group("vehicle"):
			var vf_str: String = _read_node_faction(node)
			if vf_str != GameConstants.FACTION_KR:
				return false
			return _is_node_alive(node)
		if node.is_in_group("enemy"):
			return _is_node_alive(node)
		if node.is_in_group("destructible"):
			var n_low: String = node.name.to_lower()
			var ptype_low: String = ""
			if node.has_method("get_prop_type"):
				ptype_low = str(node.call("get_prop_type")).to_lower()
			else:
				var pt_v: Variant = node.get("prop_type")
				if pt_v is String:
					ptype_low = (pt_v as String).to_lower()
			var combined_lbl: String = n_low + " " + ptype_low
			if not (combined_lbl.contains("bunker") or combined_lbl.contains("nest") or combined_lbl.contains("dshk")):
				return false
			if node.has_method("is_breached"):
				if bool(node.call("is_breached")):
					return false
			else:
				var breached_v: Variant = node.get("is_breached")
				if breached_v is bool and bool(breached_v):
					return false
			if node.has_method("get_stage"):
				if int(node.call("get_stage")) == GameConstants.DestructibleStage.BREACHED:
					return false
			else:
				var st_v: Variant = node.get("stage")
				if (st_v is int or st_v is float) and int(st_v) == GameConstants.DestructibleStage.BREACHED:
					return false
			return true
		return false
	else:
		# KR vehicle targets player, VN squad, and VN vehicles
		if node.is_in_group("enemy"):
			return false
		if node.is_in_group("player"):
			if _is_node_downed(node):
				return false
			return _is_node_alive(node)
		if node.is_in_group("squad"):
			if _is_node_downed(node):
				return false
			return _is_node_alive(node)
		if node.is_in_group("ally_vehicle") or node.is_in_group("vehicle"):
			var vf2_str: String = _read_node_faction(node)
			if vf2_str == GameConstants.FACTION_KR:
				return false
			return _is_node_alive(node)
		return false


func _read_node_faction(node: Node) -> String:
	if node.has_method("get_faction"):
		return str(node.call("get_faction"))
	var fv: Variant = node.get("faction")
	if fv is String:
		return fv as String
	return ""


func _is_node_downed(node: Node) -> bool:
	if node.has_method("is_downed"):
		return bool(node.call("is_downed"))
	var dv: Variant = node.get("is_downed")
	if dv is bool:
		return bool(dv)
	return false


func _is_node_alive(node: Node) -> bool:
	if node.has_method("is_alive"):
		return bool(node.call("is_alive"))
	var dead_v: Variant = node.get("is_dead")
	if dead_v is bool and bool(dead_v):
		return false
	var dmg: DamageableComponent = _find_direct_damageable_child(node)
	return dmg == null or not dmg.is_dead


func _has_turret_los(target: Node3D, target_pos: Vector3) -> bool:
	var world: World3D = get_world_3d()
	if world == null or world.direct_space_state == null:
		return false
	var origin: Vector3 = _turret_node.global_position + Vector3(0.0, 0.45, 0.0) if is_instance_valid(_turret_node) else (global_position + Vector3(0.0, 2.0, 0.0))
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, target_pos, GameConstants.MASK_AI_LOS)
	q.hit_from_inside = true
	q.collide_with_bodies = true
	q.collide_with_areas = true
	q.exclude = [get_rid()]
	var hit: Dictionary = world.direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return true
	var col_obj: Object = hit.get("collider", null)
	if col_obj is Node:
		var col_node: Node = col_obj as Node
		if col_node.is_in_group("smoke_occluder"):
			return false
		if col_node is CollisionObject3D and ((col_node as CollisionObject3D).collision_layer & GameConstants.LAYER_SMOKE_OCCLUDER) != 0:
			return false
		if col_node == target or _resolve_target_node(col_node) == target:
			return true
	return false


func _check_player_whiz(seg_start: Vector3, seg_end: Vector3) -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	for p in tree.get_nodes_in_group("player"):
		if not (p is Node3D) or not is_instance_valid(p):
			continue
		var p3d: Node3D = p as Node3D
		var head_p: Vector3 = p3d.global_position + Vector3(0.0, 1.5, 0.0)
		var closest: Vector3 = _closest_point_on_segment(seg_start, seg_end, head_p)
		if closest.distance_to(head_p) <= 3.6:
			if p3d.has_method("add_suppression"):
				p3d.call("add_suppression", 0.20)
			if _whiz_cooldown <= 0.0:
				_whiz_cooldown = 0.25
				_call_audio_pos("play_bullet_whiz", closest)


func _apply_nearby_player_shake(world_pos: Vector3, radius: float, max_trauma: float) -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	for p in tree.get_nodes_in_group("player"):
		if p is Node3D and is_instance_valid(p):
			var d: float = (p as Node3D).global_position.distance_to(world_pos)
			if d < radius and p.has_method("apply_camera_shake"):
				var ratio: float = clampf(1.0 - (d / radius), 0.0, 1.0)
				p.call("apply_camera_shake", max_trauma * ratio)


func _load_cached_scene(res_path: String) -> PackedScene:
	if res_path == "" or not ResourceLoader.exists(res_path):
		return null
	return load(res_path) as PackedScene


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
		if cur.is_in_group("enemy") or cur.is_in_group("squad") or cur.is_in_group("vehicle") or cur.is_in_group("player") or cur.is_in_group("destructible"):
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
			target.call("apply_damage", amount, damage_type, GameConstants.HitZone.TORSO, world_pos, attacker_pos, display_name, "Dai lien 12.7mm M113")


func _call_audio_pos(method_name: String, world_pos: Vector3, fallback_method: String = "") -> void:
	var au: Node = _audio()
	if au == null:
		return
	if au.has_method(method_name):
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
	elif fallback_method != "" and au.has_method(fallback_method):
		if fallback_method == "play_explosion":
			au.call(fallback_method, world_pos, 1.15)
		else:
			au.call(fallback_method, world_pos)


func _closest_point_on_segment(a: Vector3, b: Vector3, p: Vector3) -> Vector3:
	var ab: Vector3 = b - a
	var ab_len_sq: float = ab.length_squared()
	if ab_len_sq < 0.00001:
		return a
	var t: float = clampf((p - a).dot(ab) / ab_len_sq, 0.0, 1.0)
	return a + ab * t
