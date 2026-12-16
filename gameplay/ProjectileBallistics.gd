class_name ProjectileBallistics
extends Node3D

# Active Projectile, Grenade Bounce, Smoke LOS Occluder & Artillery Ballistics Manager

enum ProjectileKind {
	ROCKET = 0,
	GRENADE_40MM = 1,
	FRAG_GRENADE = 2,
	SMOKE_GRENADE = 3,
	ARTILLERY_SHELL = 4,
}

const GRAVITY_ROCKET: float = 2.6
const GRAVITY_40MM: float = 13.5
const GRAVITY_THROWN: float = 16.5
const BOUNCE_RESTITUTION: float = 0.42
const MAX_ROCKET_LIFETIME: float = 5.5
const MAX_40MM_LIFETIME: float = 6.5

var _projectiles: Array[Dictionary] = []
var _smoke_clouds: Array[Dictionary] = []

var _f1_scene: PackedScene = null
var _smoke_scene: PackedScene = null

var _rocket_mesh: CylinderMesh = null
var _rocket_mat: StandardMaterial3D = null
var _flame_mesh: SphereMesh = null
var _flame_mat: StandardMaterial3D = null
var _shell40_mesh: SphereMesh = null
var _shell40_mat: StandardMaterial3D = null
var _tracer_mesh: CylinderMesh = null
var _tracer_mat: StandardMaterial3D = null

var _blast_sphere: SphereShape3D = null
var _blast_query: PhysicsShapeQueryParameters3D = null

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
	if not is_in_group("projectile_ballistics"):
		add_to_group("projectile_ballistics")
	_init_shared_resources()


func _init_shared_resources() -> void:
	if _blast_sphere != null:
		return

	if ResourceLoader.exists("res://assets/models/weapons/f1_grenade.glb"):
		_f1_scene = load("res://assets/models/weapons/f1_grenade.glb") as PackedScene
	if ResourceLoader.exists("res://assets/models/weapons/smoke_grenade.glb"):
		_smoke_scene = load("res://assets/models/weapons/smoke_grenade.glb") as PackedScene

	_rocket_mesh = CylinderMesh.new()
	_rocket_mesh.top_radius = 0.025
	_rocket_mesh.bottom_radius = 0.042
	_rocket_mesh.height = 0.56
	_rocket_mesh.radial_segments = 8
	_rocket_mat = StandardMaterial3D.new()
	_rocket_mat.albedo_color = Color(0.24, 0.34, 0.19)
	_rocket_mat.metallic = 0.35
	_rocket_mat.roughness = 0.5

	_flame_mesh = SphereMesh.new()
	_flame_mesh.radius = 0.08
	_flame_mesh.height = 0.24
	_flame_mesh.radial_segments = 8
	_flame_mesh.rings = 4
	_flame_mat = StandardMaterial3D.new()
	_flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flame_mat.albedo_color = Color(1.0, 0.72, 0.24)
	_flame_mat.emission_enabled = true
	_flame_mat.emission = Color(1.0, 0.58, 0.14)
	_flame_mat.emission_energy_multiplier = 3.5

	_shell40_mesh = SphereMesh.new()
	_shell40_mesh.radius = 0.038
	_shell40_mesh.height = 0.095
	_shell40_mesh.radial_segments = 8
	_shell40_mesh.rings = 4
	_shell40_mat = StandardMaterial3D.new()
	_shell40_mat.albedo_color = Color(0.76, 0.62, 0.20)
	_shell40_mat.metallic = 0.7
	_shell40_mat.roughness = 0.35

	_tracer_mesh = CylinderMesh.new()
	_tracer_mesh.top_radius = 0.045
	_tracer_mesh.bottom_radius = 0.11
	_tracer_mesh.height = 3.2
	_tracer_mesh.radial_segments = 6
	_tracer_mat = StandardMaterial3D.new()
	_tracer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tracer_mat.albedo_color = Color(1.0, 0.82, 0.40)
	_tracer_mat.emission_enabled = true
	_tracer_mat.emission = Color(1.0, 0.52, 0.16)
	_tracer_mat.emission_energy_multiplier = 4.0

	_blast_sphere = SphereShape3D.new()
	_blast_query = PhysicsShapeQueryParameters3D.new()
	_blast_query.shape = _blast_sphere
	_blast_query.collide_with_bodies = true
	_blast_query.collide_with_areas = true


func spawn_rocket(
	origin: Vector3,
	dir: Vector3,
	speed: float,
	blast_damage: float,
	blast_radius: float,
	owner_faction: String,
	owner_name: String,
	weapon_name: String = "B41"
) -> Node3D:
	_init_shared_resources()
	var norm_dir: Vector3 = dir.normalized()
	if norm_dir.length_squared() < 0.001:
		norm_dir = Vector3.FORWARD

	var visual: Node3D = Node3D.new()
	visual.name = "RocketProjectile"
	var body_mi: MeshInstance3D = MeshInstance3D.new()
	body_mi.mesh = _rocket_mesh
	body_mi.material_override = _rocket_mat
	body_mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	body_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.add_child(body_mi)

	var flame_mi: MeshInstance3D = MeshInstance3D.new()
	flame_mi.mesh = _flame_mesh
	flame_mi.material_override = _flame_mat
	flame_mi.position = Vector3(0.0, 0.0, 0.34)
	flame_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.add_child(flame_mi)

	add_child(visual)
	visual.global_position = origin
	_orient_along_dir(visual, norm_dir)

	var entry: Dictionary = {
		"kind": ProjectileKind.ROCKET,
		"node": visual,
		"pos": origin,
		"vel": norm_dir * maxf(speed, 5.0),
		"gravity": GRAVITY_ROCKET,
		"blast_damage": blast_damage,
		"blast_radius": blast_radius,
		"damage_type": GameConstants.DamageType.EXPLOSIVE,
		"owner_faction": owner_faction,
		"owner_name": owner_name,
		"weapon_name": weapon_name,
		"life": MAX_ROCKET_LIFETIME,
		"settled": false,
	}
	_projectiles.append(entry)
	return visual


func spawn_grenade_40mm(
	origin: Vector3,
	dir: Vector3,
	speed: float,
	blast_damage: float,
	blast_radius: float,
	owner_faction: String,
	owner_name: String
) -> Node3D:
	_init_shared_resources()
	var norm_dir: Vector3 = dir.normalized()
	if norm_dir.length_squared() < 0.001:
		norm_dir = Vector3.FORWARD

	var visual: Node3D = Node3D.new()
	visual.name = "Grenade40mm"
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = _shell40_mesh
	mi.material_override = _shell40_mat
	mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.add_child(mi)

	add_child(visual)
	visual.global_position = origin
	_orient_along_dir(visual, norm_dir)

	var entry: Dictionary = {
		"kind": ProjectileKind.GRENADE_40MM,
		"node": visual,
		"pos": origin,
		"vel": norm_dir * maxf(speed, 4.0),
		"gravity": GRAVITY_40MM,
		"blast_damage": blast_damage,
		"blast_radius": blast_radius,
		"damage_type": GameConstants.DamageType.EXPLOSIVE,
		"owner_faction": owner_faction,
		"owner_name": owner_name,
		"weapon_name": "M79 40mm",
		"life": MAX_40MM_LIFETIME,
		"settled": false,
	}
	_projectiles.append(entry)
	return visual


func spawn_frag_grenade(
	origin: Vector3,
	velocity: Vector3,
	fuse_time: float,
	owner_faction: String,
	owner_name: String
) -> Node3D:
	_init_shared_resources()
	var visual: Node3D = _instantiate_grenade_visual(_f1_scene, Color(0.26, 0.34, 0.20), "F1Grenade")
	add_child(visual)
	visual.global_position = origin

	var entry: Dictionary = {
		"kind": ProjectileKind.FRAG_GRENADE,
		"node": visual,
		"pos": origin,
		"vel": velocity,
		"gravity": GRAVITY_THROWN,
		"blast_damage": 165.0,
		"blast_radius": 6.5,
		"damage_type": GameConstants.DamageType.EXPLOSIVE,
		"owner_faction": owner_faction,
		"owner_name": owner_name,
		"weapon_name": "Luu dan F1",
		"life": maxf(fuse_time, 0.1),
		"settled": false,
		"spin": Vector3(randf_range(4.0, 8.0), randf_range(-5.0, 5.0), randf_range(3.0, 7.0)),
	}
	_projectiles.append(entry)
	return visual


func spawn_smoke_grenade(
	origin: Vector3,
	velocity: Vector3,
	fuse_time: float,
	cloud_radius: float = 6.5,
	cloud_duration: float = 16.0
) -> Node3D:
	_init_shared_resources()
	var visual: Node3D = _instantiate_grenade_visual(_smoke_scene, Color(0.65, 0.58, 0.24), "SmokeGrenade")
	add_child(visual)
	visual.global_position = origin

	var entry: Dictionary = {
		"kind": ProjectileKind.SMOKE_GRENADE,
		"node": visual,
		"pos": origin,
		"vel": velocity,
		"gravity": GRAVITY_THROWN,
		"cloud_radius": maxf(cloud_radius, 1.0),
		"cloud_duration": maxf(cloud_duration, 1.0),
		"owner_faction": GameConstants.FACTION_VN,
		"owner_name": "QUAN-31",
		"weapon_name": "Luu dan khoi",
		"life": maxf(fuse_time, 0.1),
		"settled": false,
		"spin": Vector3(randf_range(3.0, 7.0), randf_range(-4.0, 4.0), randf_range(2.0, 6.0)),
	}
	_projectiles.append(entry)
	return visual


func spawn_artillery_shell(
	impact_pos: Vector3,
	fall_delay: float,
	blast_damage: float = 220.0,
	blast_radius: float = 10.0,
	owner_name: String = "Phao coi 82mm"
) -> void:
	_init_shared_resources()
	var au: Node = _audio()
	if au != null:
		au.call("play_mortar_whistle", impact_pos)

	var duration: float = maxf(fall_delay, 0.05)
	var start_pos: Vector3 = impact_pos + Vector3(randf_range(-6.0, 6.0), 82.0, randf_range(-6.0, 6.0))

	var visual: Node3D = Node3D.new()
	visual.name = "ArtilleryShellStreak"
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = _tracer_mesh
	mi.material_override = _tracer_mat
	mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.add_child(mi)

	add_child(visual)
	visual.global_position = start_pos
	_orient_along_dir(visual, (impact_pos - start_pos).normalized())

	var entry: Dictionary = {
		"kind": ProjectileKind.ARTILLERY_SHELL,
		"node": visual,
		"start_pos": start_pos,
		"impact_pos": impact_pos,
		"pos": start_pos,
		"elapsed": 0.0,
		"duration": duration,
		"blast_damage": blast_damage,
		"blast_radius": blast_radius,
		"damage_type": GameConstants.DamageType.ARTILLERY,
		"owner_faction": "",
		"owner_name": owner_name,
		"weapon_name": owner_name,
	}
	_projectiles.append(entry)


func clear_all_projectiles() -> void:
	for entry in _projectiles:
		var n: Node = entry.get("node", null) as Node
		if is_instance_valid(n):
			n.queue_free()
	_projectiles.clear()

	for cloud in _smoke_clouds:
		var body: Node = cloud.get("body", null) as Node
		if is_instance_valid(body):
			body.queue_free()
	_smoke_clouds.clear()


func get_active_projectile_count() -> int:
	return _projectiles.size()


func get_active_smoke_count() -> int:
	return _smoke_clouds.size()


func _physics_process(delta: float) -> void:
	_update_smoke_clouds(delta)
	if _projectiles.is_empty():
		return

	var world: World3D = get_world_3d()
	var space_state: PhysicsDirectSpaceState3D = world.direct_space_state if world != null else null

	var i: int = _projectiles.size() - 1
	while i >= 0:
		var p: Dictionary = _projectiles[i]
		var finished: bool = _step_projectile(p, delta, space_state)
		if finished:
			var visual: Node = p.get("node", null) as Node
			if is_instance_valid(visual):
				visual.queue_free()
			_projectiles.remove_at(i)
		i -= 1


func _step_projectile(p: Dictionary, delta: float, space_state: PhysicsDirectSpaceState3D) -> bool:
	var kind: int = int(p.get("kind", ProjectileKind.ROCKET))
	var visual: Node3D = p.get("node", null) as Node3D

	if kind == ProjectileKind.ARTILLERY_SHELL:
		var elapsed: float = float(p.get("elapsed", 0.0)) + delta
		var duration: float = maxf(float(p.get("duration", 1.0)), 0.05)
		p["elapsed"] = elapsed
		var t: float = clampf(elapsed / duration, 0.0, 1.0)
		var start_pos: Vector3 = p.get("start_pos", Vector3.ZERO) as Vector3
		var impact_pos: Vector3 = p.get("impact_pos", Vector3.ZERO) as Vector3
		var cur_pos: Vector3 = start_pos.lerp(impact_pos, t)
		p["pos"] = cur_pos
		if is_instance_valid(visual):
			visual.global_position = cur_pos
		if elapsed >= duration:
			_detonate(
				impact_pos,
				float(p.get("blast_radius", 10.0)),
				float(p.get("blast_damage", 220.0)),
				int(p.get("damage_type", GameConstants.DamageType.ARTILLERY)),
				str(p.get("owner_faction", "")),
				str(p.get("owner_name", "Phao coi 82mm")),
				str(p.get("weapon_name", "Phao coi 82mm"))
			)
			return true
		return false

	var life: float = float(p.get("life", 0.0)) - delta
	p["life"] = life
	var pos: Vector3 = p.get("pos", Vector3.ZERO) as Vector3
	var vel: Vector3 = p.get("vel", Vector3.ZERO) as Vector3
	var grav: float = float(p.get("gravity", GRAVITY_THROWN))
	var owner_faction: String = str(p.get("owner_faction", ""))

	if kind == ProjectileKind.ROCKET or kind == ProjectileKind.GRENADE_40MM:
		vel.y -= grav * delta
		var next_pos: Vector3 = pos + vel * delta
		var hit_occurred: bool = false
		var hit_pos: Vector3 = next_pos
		var hit_normal: Vector3 = Vector3.UP

		if space_state != null and pos.distance_squared_to(next_pos) > 0.000001:
			var mask: int = GameConstants.MASK_BULLET_HIT
			if owner_faction != GameConstants.FACTION_VN:
				mask = mask | GameConstants.LAYER_PLAYER
			var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(pos, next_pos, mask)
			rq.collide_with_bodies = true
			rq.collide_with_areas = true
			var hit: Dictionary = space_state.intersect_ray(rq)
			if not hit.is_empty():
				hit_occurred = true
				hit_pos = hit.get("position", next_pos) as Vector3
				hit_normal = hit.get("normal", Vector3.UP) as Vector3

		if hit_occurred or life <= 0.0 or next_pos.y < -50.0:
			var det_pos: Vector3 = hit_pos + hit_normal * 0.12 if hit_occurred else pos
			if hit_occurred:
				var eb_imp: Node = _eb()
				if eb_imp != null:
					eb_imp.emit_signal("bullet_impact", hit_pos, hit_normal, GameConstants.SurfaceMaterial.DIRT, true)
			_detonate(
				det_pos,
				float(p.get("blast_radius", 6.0)),
				float(p.get("blast_damage", 180.0)),
				int(p.get("damage_type", GameConstants.DamageType.EXPLOSIVE)),
				owner_faction,
				str(p.get("owner_name", "")),
				str(p.get("weapon_name", "B41"))
			)
			return true

		p["pos"] = next_pos
		p["vel"] = vel
		if is_instance_valid(visual):
			visual.global_position = next_pos
			if vel.length_squared() > 0.01:
				_orient_along_dir(visual, vel.normalized())
		return false

	# Thrown bouncing grenades (FRAG_GRENADE / SMOKE_GRENADE)
	var settled: bool = bool(p.get("settled", false))
	if not settled:
		vel.y -= grav * delta
		var next_pos_g: Vector3 = pos + vel * delta
		if space_state != null and pos.distance_squared_to(next_pos_g) > 0.000001:
			var g_mask: int = GameConstants.MASK_PLAYER_MOVE | GameConstants.LAYER_ENEMY | GameConstants.LAYER_SQUAD_ALLY
			var grq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(pos, next_pos_g, g_mask)
			grq.collide_with_bodies = true
			grq.collide_with_areas = false
			var ghit: Dictionary = space_state.intersect_ray(grq)
			if not ghit.is_empty():
				var hp: Vector3 = ghit.get("position", next_pos_g) as Vector3
				var hn: Vector3 = ghit.get("normal", Vector3.UP) as Vector3
				pos = hp + hn * 0.07
				vel = vel.bounce(hn) * BOUNCE_RESTITUTION
				if hn.y > 0.55:
					vel.x *= 0.72
					vel.z *= 0.72
					if vel.length() < 0.85:
						vel = Vector3.ZERO
						p["settled"] = true
			else:
				pos = next_pos_g
		else:
			pos = next_pos_g

		p["pos"] = pos
		p["vel"] = vel
		if is_instance_valid(visual):
			visual.global_position = pos
			if not bool(p.get("settled", false)):
				var spin: Vector3 = p.get("spin", Vector3(5.0, 2.0, 4.0)) as Vector3
				visual.rotation += spin * delta

	if pos.y < -50.0:
		return true

	if life <= 0.0:
		if kind == ProjectileKind.FRAG_GRENADE:
			_detonate(
				pos + Vector3(0.0, 0.15, 0.0),
				float(p.get("blast_radius", 6.5)),
				float(p.get("blast_damage", 165.0)),
				int(p.get("damage_type", GameConstants.DamageType.EXPLOSIVE)),
				owner_faction,
				str(p.get("owner_name", "")),
				str(p.get("weapon_name", "Luu dan F1"))
			)
		elif kind == ProjectileKind.SMOKE_GRENADE:
			_spawn_smoke_occluder(
				pos + Vector3(0.0, 0.25, 0.0),
				float(p.get("cloud_radius", 6.5)),
				float(p.get("cloud_duration", 16.0))
			)
		return true

	return false


func _spawn_smoke_occluder(world_pos: Vector3, cloud_radius: float, cloud_duration: float) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "SmokeLOSOccluder"
	body.collision_layer = GameConstants.LAYER_SMOKE_OCCLUDER
	body.collision_mask = 0
	body.add_to_group("smoke_occluder")
	body.set_meta("cloud_radius", cloud_radius)

	var shape_node: CollisionShape3D = CollisionShape3D.new()
	var sphere: SphereShape3D = SphereShape3D.new()
	sphere.radius = cloud_radius
	shape_node.shape = sphere
	body.add_child(shape_node)

	add_child(body)
	body.global_position = world_pos

	_smoke_clouds.append({
		"body": body,
		"remaining": cloud_duration,
	})
	var eb_smk: Node = _eb()
	if eb_smk != null:
		eb_smk.emit_signal("smoke_cloud_spawned", world_pos, cloud_radius, cloud_duration)


func _update_smoke_clouds(delta: float) -> void:
	if _smoke_clouds.is_empty():
		return
	var i: int = _smoke_clouds.size() - 1
	while i >= 0:
		var entry: Dictionary = _smoke_clouds[i]
		var rem: float = float(entry.get("remaining", 0.0)) - delta
		entry["remaining"] = rem
		var body: Node = entry.get("body", null) as Node
		if rem <= 0.0 or not is_instance_valid(body):
			if is_instance_valid(body):
				body.queue_free()
			_smoke_clouds.remove_at(i)
		i -= 1


func _detonate(
	pos: Vector3,
	radius: float,
	max_damage: float,
	damage_type: int,
	owner_faction: String,
	owner_name: String,
	weapon_name: String
) -> void:
	var safe_radius: float = maxf(radius, 0.5)
	var intensity: float = clampf(safe_radius / 6.0, 0.5, 2.0)

	var eb_det: Node = _eb()
	if eb_det != null:
		eb_det.emit_signal("explosion_occurred", pos, safe_radius, intensity, damage_type)
	var au_det: Node = _audio()
	if au_det != null:
		au_det.call("play_explosion", pos, intensity)

	var candidates: Array[Node] = []
	var seen_nodes: Dictionary = {}

	# 1. Physics sphere query against MASK_BULLET_HIT | LAYER_PLAYER
	var world: World3D = get_world_3d()
	if world != null and world.direct_space_state != null:
		_blast_sphere.radius = safe_radius
		_blast_query.collision_mask = GameConstants.MASK_BULLET_HIT | GameConstants.LAYER_PLAYER
		_blast_query.transform = Transform3D(Basis.IDENTITY, pos)
		var hits: Array[Dictionary] = world.direct_space_state.intersect_shape(_blast_query, 64)
		for hit_dict in hits:
			var col: Object = hit_dict.get("collider", null)
			if col is Node:
				var col_node: Node = col as Node
				var resolved: Node = _resolve_target_node(col_node)
				var rid_key: int = resolved.get_instance_id()
				if not seen_nodes.has(rid_key):
					seen_nodes[rid_key] = true
					candidates.append(resolved)

	# 2. Group scan so enemies, vehicles, squad, player & destructibles are never missed
	var tree: SceneTree = get_tree()
	if tree != null:
		var scan_groups: Array[String] = ["damageable", "destructible", "enemy", "squad", "vehicle", "player"]
		for grp in scan_groups:
			var group_nodes: Array[Node] = tree.get_nodes_in_group(grp)
			for gn in group_nodes:
				if not is_instance_valid(gn):
					continue
				var resolved_g: Node = gn
				if not (gn is DamageableComponent):
					resolved_g = _resolve_target_node(gn)
				var gid: int = resolved_g.get_instance_id()
				if not seen_nodes.has(gid):
					seen_nodes[gid] = true
					candidates.append(resolved_g)

		# Apply camera shake & suppression to nearby players even outside lethal blast radius
		var players: Array[Node] = tree.get_nodes_in_group("player")
		for p_node in players:
			if p_node is Node3D and is_instance_valid(p_node):
				var p3d: Node3D = p_node as Node3D
				var p_dist: float = p3d.global_position.distance_to(pos)
				var shake_range: float = safe_radius * 2.6
				if p_dist < shake_range:
					var shake_ratio: float = clampf(1.0 - (p_dist / shake_range), 0.0, 1.0)
					if p3d.has_method("apply_camera_shake"):
						p3d.call("apply_camera_shake", shake_ratio * 0.9 * clampf(intensity, 0.6, 1.4))
					if p3d.has_method("add_suppression"):
						p3d.call("add_suppression", shake_ratio * 0.65)

	var damaged_ids: Dictionary = {}
	for cand in candidates:
		if not is_instance_valid(cand):
			continue

		var comp: DamageableComponent = _find_damageable(cand)
		if comp != null:
			var comp_id: int = comp.get_instance_id()
			if damaged_ids.has(comp_id):
				continue

			var target_pos: Vector3 = _get_node_world_pos(comp)
			var dist_feet: float = target_pos.distance_to(pos)
			var dist_mid: float = (target_pos + Vector3(0.0, 0.9, 0.0)).distance_to(pos)
			var dist: float = minf(dist_feet, dist_mid)
			if dist > safe_radius + 0.55:
				continue

			damaged_ids[comp_id] = true
			var falloff: float = clampf(1.0 - (dist / safe_radius) * 0.78, 0.18, 1.0)
			var dmg: float = max_damage * falloff

			# Friendly-fire handling: prevent player blasts from TK-ing squad allies; reduce self-damage
			var comp_parent: Node = comp.get_parent()
			var is_player_target: bool = (comp_parent != null and comp_parent.is_in_group("player"))
			if owner_faction != "" and comp.faction != "" and comp.faction == owner_faction:
				if is_player_target:
					dmg *= 0.35
				else:
					continue

			var res: Dictionary = comp.apply_damage(
				dmg,
				damage_type,
				GameConstants.HitZone.TORSO,
				target_pos + Vector3(0.0, 0.8, 0.0),
				pos,
				owner_name,
				weapon_name
			)
			var applied: float = float(res.get("applied", 0.0))
			if owner_faction == GameConstants.FACTION_VN and comp.faction != GameConstants.FACTION_VN and applied > 0.0:
				if eb_det != null:
					eb_det.emit_signal(
						"hit_confirmed",
						bool(res.get("killed", false)),
						false,
						bool(res.get("armor_hit", false)),
						applied,
						target_pos + Vector3(0.0, 0.9, 0.0)
					)
				if au_det != null:
					au_det.call("play_hitmarker", bool(res.get("killed", false)), false)
		elif cand.is_in_group("destructible") or cand.has_method("apply_damage"):
			var cand_id: int = cand.get_instance_id()
			if damaged_ids.has(cand_id):
				continue
			var d_pos: Vector3 = _get_node_world_pos(cand)
			var d_dist: float = minf(d_pos.distance_to(pos), (d_pos + Vector3(0.0, 0.9, 0.0)).distance_to(pos))
			if d_dist > safe_radius + 0.8:
				continue
			damaged_ids[cand_id] = true
			var d_falloff: float = clampf(1.0 - (d_dist / safe_radius) * 0.75, 0.22, 1.0)
			var d_dmg: float = max_damage * d_falloff
			_invoke_destructible_damage(cand, d_dmg, damage_type, d_pos, pos, owner_name, weapon_name)


func _instantiate_grenade_visual(scene_res: PackedScene, fallback_color: Color, node_name: String) -> Node3D:
	if scene_res != null:
		var inst: Node3D = scene_res.instantiate() as Node3D
		if inst != null:
			inst.name = node_name
			return inst
	var root_n: Node3D = Node3D.new()
	root_n.name = node_name
	var mi: MeshInstance3D = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.045
	sm.height = 0.09
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = fallback_color
	mi.mesh = sm
	mi.material_override = mat
	root_n.add_child(mi)
	return root_n


func _orient_along_dir(node: Node3D, dir: Vector3) -> void:
	if dir.length_squared() < 0.0001:
		return
	var up_vec: Vector3 = Vector3.UP
	if absf(dir.dot(Vector3.UP)) > 0.98:
		up_vec = Vector3.RIGHT
	node.look_at(node.global_position + dir, up_vec)


func _resolve_target_node(node: Node) -> Node:
	if node is DamageableComponent:
		return node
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


func _get_node_world_pos(node: Node) -> Vector3:
	if node is Node3D:
		return (node as Node3D).global_position
	var p: Node = node.get_parent()
	while p != null:
		if p is Node3D:
			return (p as Node3D).global_position
		p = p.get_parent()
	return Vector3.ZERO


func _invoke_destructible_damage(
	target: Node,
	amount: float,
	damage_type: int,
	world_pos: Vector3,
	attacker_pos: Vector3,
	attacker_name: String,
	weapon_name: String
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
			target.call("apply_damage", amount, damage_type, world_pos, attacker_name)
		5:
			target.call("apply_damage", amount, damage_type, GameConstants.HitZone.TORSO, world_pos, attacker_pos)
		6:
			target.call("apply_damage", amount, damage_type, GameConstants.HitZone.TORSO, world_pos, attacker_pos, attacker_name)
		_:
			target.call("apply_damage", amount, damage_type, GameConstants.HitZone.TORSO, world_pos, attacker_pos, attacker_name, weapon_name)
