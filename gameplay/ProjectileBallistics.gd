class_name ProjectileBallistics
extends Node3D

# Active Physical Ballistic Bullets (Pooled 1-Draw-Call MultiMesh Tracers, Gravity Drop,
# Foliage Pass-Through, M79 6m Safe Arming), Rockets, Bouncing Grenades,
# Smoke LOS Occluders & Artillery Ballistics Manager

enum ProjectileKind {
	ROCKET = 0,
	GRENADE_40MM = 1,
	FRAG_GRENADE = 2,
	SMOKE_GRENADE = 3,
	ARTILLERY_SHELL = 4,
	BULLET = 5,
	TANK_SHELL = 6,
}

enum ProjectileType {
	ROCKET = 0,
	M79_40MM = 1,
	FRAG_GRENADE = 2,
	SMOKE_GRENADE = 3,
	ARTILLERY_SHELL = 4,
	BULLET = 5,
	TANK_SHELL = 6,
}

const MAX_PROJECTILES: int = 64
const GRAVITY_BULLET: float = 4.2
const GRAVITY_ROCKET: float = 2.6
const GRAVITY_40MM: float = 13.5
const GRAVITY_THROWN: float = 16.5
const BOUNCE_RESTITUTION: float = 0.42
const MAX_BULLET_LIFETIME: float = 2.4
const MAX_ROCKET_LIFETIME: float = 5.5
const MAX_40MM_LIFETIME: float = 6.5
const M79_SAFE_ARM_DIST: float = 6.0
const M79_DUD_DAMAGE: float = 45.0
const TRACER_CONVERGE_TIME: float = 0.045
const GRENADE_THREAT_BROADCAST_INTERVAL: float = 0.20
const HIDDEN_XFORM: Transform3D = Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3(0.0, -2000.0, 0.0))


class BulletSlot extends RefCounted:
	var active: bool = false
	var pos: Vector3 = Vector3.ZERO
	var start_pos: Vector3 = Vector3.ZERO
	var visual_offset: Vector3 = Vector3.ZERO
	var vel: Vector3 = Vector3.ZERO
	var damage: float = 35.0
	var headshot_mult: float = 2.4
	var penetration_power: float = 1.0
	var max_range: float = 260.0
	var distance_traveled: float = 0.0
	var age: float = 0.0
	var shooter_rid: RID = RID()
	var shooter_faction: String = ""
	var shooter_name: String = ""
	var weapon_id: String = "akm"
	var weapon_name: String = "AKM 7.62mm"
	var is_tracer: bool = false
	var is_player: bool = false
	var last_foliage_id: int = 0
	var whizzed: bool = false
	var tracer_color: Color = Color(1.0, 0.72, 0.26, 1.0)


var _projectiles: Array[Dictionary] = []
var _smoke_clouds: Array[Dictionary] = []
var _next_grenade_id: int = 1

var _bullet_pool: Array[BulletSlot] = []
var _bullet_cursor: int = 0
var _bullet_tracer_mmi: MultiMeshInstance3D = null
var _bullet_tracer_mm: MultiMesh = null
var _bullet_tracer_mesh: ArrayMesh = null
var _bullet_tracer_mat: StandardMaterial3D = null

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
var _cached_vfx: Node = null
var _audio_argc_cache: Dictionary = {}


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


func _vfx() -> Node:
	if is_instance_valid(_cached_vfx):
		return _cached_vfx
	if not is_inside_tree():
		return null
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	for grp in ["vfx_manager", "combat_vfx"]:
		var gnodes: Array[Node] = tree.get_nodes_in_group(grp)
		for gn in gnodes:
			if is_instance_valid(gn):
				_cached_vfx = gn
				return _cached_vfx
	if tree.root != null:
		var found: Node = tree.root.find_child("CombatVFXManager", true, false)
		if is_instance_valid(found):
			_cached_vfx = found
			return _cached_vfx
	return null


func _get_caliber_weight(weapon_id: String, weapon_name: String) -> float:
	var key: String = (weapon_id + " " + weapon_name).strip_edges().to_lower()
	if key.contains("k54") or key.contains("pistol") or key.contains("tt"):
		return 0.75
	if key.contains("dshk") or key.contains("12.7") or key.contains("heavy") or key.contains("tank") or key.contains("t54") or key.contains("b41") or key.contains("m79"):
		return 1.45
	if key.contains("rpd") or key.contains("lmg") or key.contains("pk"):
		return 1.15
	if key.contains("akm") or key.contains("ak") or key.contains("rifle"):
		return 1.0
	return 1.0


func _ready() -> void:
	if not is_in_group("projectile_ballistics"):
		add_to_group("projectile_ballistics")
	_init_shared_resources()


func _exit_tree() -> void:
	clear_all_projectiles()
	if is_instance_valid(_bullet_tracer_mmi):
		_bullet_tracer_mmi.multimesh = null
		_bullet_tracer_mmi.queue_free()
	_bullet_tracer_mmi = null
	_bullet_tracer_mm = null
	_bullet_tracer_mesh = null
	_bullet_tracer_mat = null
	_bullet_pool.clear()
	_blast_sphere = null
	_blast_query = null
	_f1_scene = null
	_smoke_scene = null
	_rocket_mesh = null
	_rocket_mat = null
	_flame_mesh = null
	_flame_mat = null
	_shell40_mesh = null
	_shell40_mat = null
	_tracer_mesh = null
	_tracer_mat = null
	_cached_eb = null
	_cached_audio = null
	_cached_vfx = null
	_audio_argc_cache.clear()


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

	_init_bullet_pool()


func _init_bullet_pool() -> void:
	if not _bullet_pool.is_empty():
		return

	_bullet_pool.clear()
	for _i in range(MAX_PROJECTILES):
		_bullet_pool.append(BulletSlot.new())

	_bullet_tracer_mesh = _create_bullet_tracer_mesh()
	_bullet_tracer_mat = StandardMaterial3D.new()
	_bullet_tracer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bullet_tracer_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_bullet_tracer_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_bullet_tracer_mat.vertex_color_use_as_albedo = true
	_bullet_tracer_mat.albedo_color = Color(4.2, 4.2, 4.2, 0.96)
	_bullet_tracer_mesh.surface_set_material(0, _bullet_tracer_mat)

	_bullet_tracer_mm = MultiMesh.new()
	_bullet_tracer_mm.transform_format = MultiMesh.TRANSFORM_3D
	_bullet_tracer_mm.use_colors = true
	_bullet_tracer_mm.instance_count = MAX_PROJECTILES
	_bullet_tracer_mm.mesh = _bullet_tracer_mesh

	for idx in range(MAX_PROJECTILES):
		_bullet_tracer_mm.set_instance_transform(idx, HIDDEN_XFORM)
		_bullet_tracer_mm.set_instance_color(idx, Color(1.0, 0.72, 0.24, 1.0))

	_bullet_tracer_mmi = MultiMeshInstance3D.new()
	_bullet_tracer_mmi.name = "PhysicalBulletTracersMMI"
	_bullet_tracer_mmi.multimesh = _bullet_tracer_mm
	_bullet_tracer_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bullet_tracer_mmi.custom_aabb = AABB(Vector3(-600.0, -150.0, -600.0), Vector3(1200.0, 300.0, 1200.0))
	_bullet_tracer_mmi.visible = false
	add_child(_bullet_tracer_mmi)


func _create_bullet_tracer_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Crossed ballistic tracer needle along -Z (leading incandescent head at -Z, soft fading tail at +Z)
	var hw: float = 0.024
	var tip_z: float = 0.0
	var shoulder_z: float = 0.24
	var tail_z: float = 1.0

	var col_tip: Color = Color(1.0, 1.0, 0.95, 1.0)
	var col_mid: Color = Color(0.95, 0.86, 0.72, 0.85)
	var col_tail: Color = Color(0.08, 0.04, 0.01, 0.0)

	# Horizontal fin (XZ)
	_push_tracer_tri(st, Vector3(0.0, 0.0, tail_z), col_tail, Vector3(-hw, 0.0, shoulder_z), col_mid, Vector3(0.0, 0.0, tip_z), col_tip)
	_push_tracer_tri(st, Vector3(0.0, 0.0, tail_z), col_tail, Vector3(0.0, 0.0, tip_z), col_tip, Vector3(hw, 0.0, shoulder_z), col_mid)
	# Vertical fin (YZ)
	_push_tracer_tri(st, Vector3(0.0, 0.0, tail_z), col_tail, Vector3(0.0, -hw, shoulder_z), col_mid, Vector3(0.0, 0.0, tip_z), col_tip)
	_push_tracer_tri(st, Vector3(0.0, 0.0, tail_z), col_tail, Vector3(0.0, 0.0, tip_z), col_tip, Vector3(0.0, hw, shoulder_z), col_mid)

	return st.commit()


func _push_tracer_tri(
	st: SurfaceTool,
	v0: Vector3,
	c0: Color,
	v1: Vector3,
	c1: Color,
	v2: Vector3,
	c2: Color
) -> void:
	st.set_color(c0)
	st.add_vertex(v0)
	st.set_color(c1)
	st.add_vertex(v1)
	st.set_color(c2)
	st.add_vertex(v2)


# ==============================================================================
# PUBLIC PROJECTILE SPAWN API
# ==============================================================================

func spawn_bullet(
	origin: Vector3,
	direction: Vector3,
	speed: float,
	damage: float,
	headshot_mult: float,
	shooter_node: Node,
	shooter_faction: String,
	weapon_id: String,
	weapon_name: String,
	is_tracer: bool = false,
	is_player: bool = false,
	visual_origin: Vector3 = Vector3.INF,
	penetration_power: float = 1.0,
	max_range: float = 260.0
) -> void:
	_init_shared_resources()
	if _bullet_pool.is_empty():
		return

	var norm_dir: Vector3 = direction.normalized()
	if norm_dir.length_squared() < 0.0001:
		norm_dir = Vector3.FORWARD

	# Prefer an inactive pooled slot; otherwise recycle oldest via ring cursor
	var chosen_idx: int = -1
	for offset in range(MAX_PROJECTILES):
		var idx: int = (_bullet_cursor + offset) % MAX_PROJECTILES
		if not _bullet_pool[idx].active:
			chosen_idx = idx
			break
	if chosen_idx < 0:
		chosen_idx = _bullet_cursor
	_bullet_cursor = (chosen_idx + 1) % MAX_PROJECTILES

	var slot: BulletSlot = _bullet_pool[chosen_idx]
	slot.active = true
	slot.pos = origin
	slot.start_pos = origin
	if visual_origin.is_finite():
		slot.visual_offset = visual_origin - origin
	else:
		slot.visual_offset = Vector3.ZERO
	slot.vel = norm_dir * maxf(speed, 25.0)
	slot.damage = maxf(damage, 1.0)
	slot.headshot_mult = maxf(headshot_mult, 1.0)
	slot.penetration_power = maxf(penetration_power, 0.2)
	slot.max_range = maxf(max_range, 20.0)
	slot.distance_traveled = 0.0
	slot.age = 0.0
	slot.shooter_rid = _extract_shooter_rid(shooter_node)
	slot.shooter_faction = shooter_faction
	slot.shooter_name = _resolve_shooter_name(shooter_node, is_player)
	slot.weapon_id = weapon_id
	slot.weapon_name = weapon_name if weapon_name != "" else weapon_id.to_upper()
	slot.is_tracer = is_tracer
	slot.is_player = is_player
	slot.last_foliage_id = 0
	slot.whizzed = false

	var is_vn: bool = is_player or shooter_faction == GameConstants.FACTION_VN
	slot.tracer_color = Color(1.0, 0.66, 0.22, 1.0) if is_vn else Color(0.24, 1.0, 0.34, 1.0)

	if _bullet_tracer_mm != null:
		if is_tracer:
			_bullet_tracer_mm.set_instance_color(chosen_idx, slot.tracer_color)
			var vis_pos: Vector3 = origin + slot.visual_offset
			var b: Basis = _safe_basis_looking_at(norm_dir).scaled(Vector3(0.95, 0.95, 0.65))
			_bullet_tracer_mm.set_instance_transform(chosen_idx, Transform3D(b, vis_pos))
			if is_instance_valid(_bullet_tracer_mmi):
				_bullet_tracer_mmi.visible = true
		else:
			_bullet_tracer_mm.set_instance_transform(chosen_idx, HIDDEN_XFORM)


func fire_hitscan_bullet(
	origin: Vector3,
	direction: Vector3,
	max_range: float,
	damage: float,
	headshot_mult: float,
	shooter_node: Node,
	shooter_faction: String,
	weapon_id: String,
	weapon_name: String,
	is_player: bool = false,
	penetration_power: float = 1.0
) -> Dictionary:
	_init_shared_resources()
	var world: World3D = get_world_3d()
	if world == null or world.direct_space_state == null:
		return {"hit": false}

	var norm_dir: Vector3 = direction.normalized()
	if norm_dir.length_squared() < 0.0001:
		norm_dir = Vector3.FORWARD

	var end_pos: Vector3 = origin + norm_dir * maxf(max_range, 5.0)
	var space_state: PhysicsDirectSpaceState3D = world.direct_space_state
	var shooter_rid: RID = _extract_shooter_rid(shooter_node)
	var shooter_name: String = _resolve_shooter_name(shooter_node, is_player)
	var solid_mask: int = GameConstants.MASK_BULLET_HIT
	if shooter_faction != GameConstants.FACTION_VN and not is_player:
		solid_mask = solid_mask | GameConstants.LAYER_PLAYER

	var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, end_pos, solid_mask)
	rq.collide_with_bodies = true
	rq.collide_with_areas = true
	if shooter_rid.is_valid():
		rq.exclude = [shooter_rid]

	var hit: Dictionary = space_state.intersect_ray(rq)
	var foliage_end: Vector3 = hit.get("position", end_pos) as Vector3 if not hit.is_empty() else end_pos
	_check_foliage_pass_through(space_state, origin, foliage_end, 0)

	if hit.is_empty():
		return {"hit": false}

	var hit_pos: Vector3 = hit.get("position", end_pos) as Vector3
	var hit_normal: Vector3 = hit.get("normal", Vector3.UP) as Vector3
	var col_obj: Object = hit.get("collider", null)
	var dmg_res: Dictionary = _resolve_bullet_solid_impact(
		col_obj,
		hit_pos,
		hit_normal,
		origin,
		damage,
		headshot_mult,
		penetration_power,
		shooter_faction,
		shooter_name,
		weapon_name if weapon_name != "" else weapon_id.to_upper(),
		is_player,
		norm_dir,
		weapon_id
	)
	dmg_res["hit"] = true
	dmg_res["position"] = hit_pos
	dmg_res["normal"] = hit_normal
	return dmg_res


func spawn_rocket(
	origin: Vector3,
	dir: Vector3,
	speed: float,
	blast_damage: float,
	blast_radius: float,
	owner_faction: String,
	owner_name: String,
	weapon_name: String = "B41",
	shooter_rid: RID = RID()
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
		"start_pos": origin,
		"vel": norm_dir * maxf(speed, 5.0),
		"gravity": GRAVITY_ROCKET,
		"blast_damage": blast_damage,
		"blast_radius": blast_radius,
		"damage_type": GameConstants.DamageType.EXPLOSIVE,
		"owner_faction": owner_faction,
		"owner_name": owner_name,
		"weapon_name": weapon_name,
		"shooter_rid": shooter_rid,
		"distance_traveled": 0.0,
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
	owner_name: String,
	safe_arm_dist: float = M79_SAFE_ARM_DIST,
	gravity_override: float = GRAVITY_40MM,
	shooter_rid: RID = RID()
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
		"start_pos": origin,
		"vel": norm_dir * maxf(speed, 4.0),
		"gravity": maxf(gravity_override, 0.5),
		"blast_damage": blast_damage,
		"blast_radius": blast_radius,
		"safe_arm_dist": maxf(safe_arm_dist, 0.0),
		"distance_traveled": 0.0,
		"damage_type": GameConstants.DamageType.EXPLOSIVE,
		"owner_faction": owner_faction,
		"owner_name": owner_name,
		"weapon_name": "M79 40mm",
		"shooter_rid": shooter_rid,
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

	var gid: int = _next_grenade_id
	_next_grenade_id += 1
	var safe_fuse: float = maxf(fuse_time, 0.1)
	var blast_rad: float = 6.5

	var entry: Dictionary = {
		"kind": ProjectileKind.FRAG_GRENADE,
		"grenade_id": gid,
		"node": visual,
		"pos": origin,
		"vel": velocity,
		"gravity": GRAVITY_THROWN,
		"blast_damage": 165.0,
		"blast_radius": blast_rad,
		"damage_type": GameConstants.DamageType.EXPLOSIVE,
		"owner_faction": owner_faction,
		"owner_name": owner_name,
		"weapon_name": "Luu dan F1",
		"life": safe_fuse,
		"threat_broadcast_timer": GRENADE_THREAT_BROADCAST_INTERVAL,
		"threat_cleared": false,
		"settled": false,
		"spin": Vector3(randf_range(4.0, 8.0), randf_range(-5.0, 5.0), randf_range(3.0, 7.0)),
	}
	_projectiles.append(entry)
	var eb_gt: Node = _eb()
	if eb_gt != null and eb_gt.has_signal("grenade_threat_active"):
		eb_gt.emit_signal("grenade_threat_active", gid, origin, blast_rad, owner_faction, safe_fuse)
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
		if int(entry.get("kind", -1)) == ProjectileKind.FRAG_GRENADE:
			_emit_grenade_threat_cleared(entry)
		var n: Node = entry.get("node", null) as Node
		if is_instance_valid(n):
			n.queue_free()
	_projectiles.clear()

	for idx in range(_bullet_pool.size()):
		_bullet_pool[idx].active = false
		_bullet_pool[idx].whizzed = false
		if _bullet_tracer_mm != null:
			_bullet_tracer_mm.set_instance_transform(idx, HIDDEN_XFORM)
	if is_instance_valid(_bullet_tracer_mmi):
		_bullet_tracer_mmi.visible = false

	for cloud in _smoke_clouds:
		var body: Node = cloud.get("body", null) as Node
		if is_instance_valid(body):
			body.queue_free()
	_smoke_clouds.clear()


func get_active_bullet_count() -> int:
	var count: int = 0
	for slot in _bullet_pool:
		if slot.active:
			count += 1
	return count


func get_active_projectile_count() -> int:
	return _projectiles.size() + get_active_bullet_count()


func get_active_smoke_count() -> int:
	return _smoke_clouds.size()


# ==============================================================================
# PHYSICS SIMULATION LOOP
# ==============================================================================

func _physics_process(delta: float) -> void:
	_update_smoke_clouds(delta)

	var world: World3D = get_world_3d()
	var space_state: PhysicsDirectSpaceState3D = world.direct_space_state if world != null else null

	_step_bullets(delta, space_state)

	if _projectiles.is_empty():
		return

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


func _step_bullets(delta: float, space_state: PhysicsDirectSpaceState3D) -> void:
	if _bullet_pool.is_empty():
		return

	var any_tracer_visible: bool = false
	var sub_steps: int = 2 if delta > 0.03 else 1
	var sub_dt: float = delta / float(sub_steps)

	var has_player_head: bool = false
	var player_head_pos: Vector3 = Vector3.ZERO
	if is_inside_tree():
		var tree: SceneTree = get_tree()
		if tree != null:
			var players: Array[Node] = tree.get_nodes_in_group("player")
			for p_node in players:
				if p_node is Node3D and is_instance_valid(p_node):
					player_head_pos = (p_node as Node3D).global_position + Vector3(0.0, 1.45, 0.0)
					has_player_head = true
					break

	for idx in range(_bullet_pool.size()):
		var slot: BulletSlot = _bullet_pool[idx]
		if not slot.active:
			continue

		var finished: bool = false
		for _s in range(sub_steps):
			if _step_single_bullet_substep(slot, sub_dt, space_state, player_head_pos, has_player_head):
				finished = true
				break

		if finished:
			slot.active = false
			if _bullet_tracer_mm != null:
				_bullet_tracer_mm.set_instance_transform(idx, HIDDEN_XFORM)
		elif slot.is_tracer and _bullet_tracer_mm != null:
			any_tracer_visible = true
			var converge_t: float = clampf(1.0 - (slot.age / TRACER_CONVERGE_TIME), 0.0, 1.0)
			var vis_pos: Vector3 = slot.pos + slot.visual_offset * converge_t
			var dir: Vector3 = slot.vel.normalized()
			var streak_len: float = clampf(minf(slot.distance_traveled * 0.45 + 0.55, 3.2), 0.45, 3.2)
			var b: Basis = _safe_basis_looking_at(dir).scaled(Vector3(1.0, 1.0, streak_len))
			_bullet_tracer_mm.set_instance_transform(idx, Transform3D(b, vis_pos))

	if is_instance_valid(_bullet_tracer_mmi):
		_bullet_tracer_mmi.visible = any_tracer_visible


func _step_single_bullet_substep(
	slot: BulletSlot,
	dt: float,
	space_state: PhysicsDirectSpaceState3D,
	player_head_pos: Vector3,
	has_player_head: bool
) -> bool:
	slot.age += dt
	slot.vel.y -= GRAVITY_BULLET * dt
	var prev_pos: Vector3 = slot.pos
	var next_pos: Vector3 = prev_pos + slot.vel * dt
	var seg_len: float = prev_pos.distance_to(next_pos)

	var solid_hit: Dictionary = {}
	if space_state != null and seg_len > 0.0001:
		var solid_mask: int = GameConstants.MASK_BULLET_HIT
		if slot.shooter_faction != GameConstants.FACTION_VN and not slot.is_player:
			solid_mask = solid_mask | GameConstants.LAYER_PLAYER
		var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(prev_pos, next_pos, solid_mask)
		rq.collide_with_bodies = true
		rq.collide_with_areas = true
		if slot.shooter_rid.is_valid():
			rq.exclude = [slot.shooter_rid]
		solid_hit = space_state.intersect_ray(rq)

		var foliage_end: Vector3 = solid_hit.get("position", next_pos) as Vector3 if not solid_hit.is_empty() else next_pos
		slot.last_foliage_id = _check_foliage_pass_through(space_state, prev_pos, foliage_end, slot.last_foliage_id)

	var hit_player_directly: bool = false
	if not solid_hit.is_empty():
		var hit_col_obj: Object = solid_hit.get("collider", null)
		if hit_col_obj is Node:
			var hit_root: Node = _resolve_target_node(hit_col_obj as Node)
			if hit_root != null and hit_root.is_in_group("player"):
				hit_player_directly = true

	if has_player_head and not slot.whizzed and not hit_player_directly and slot.shooter_faction != GameConstants.FACTION_VN and not slot.is_player:
		var whiz_end: Vector3 = solid_hit.get("position", next_pos) as Vector3 if not solid_hit.is_empty() else next_pos
		_check_bullet_whiz_near_player(slot, prev_pos, whiz_end, not solid_hit.is_empty(), player_head_pos)

	if not solid_hit.is_empty():
		var hit_pos: Vector3 = solid_hit.get("position", next_pos) as Vector3
		var hit_normal: Vector3 = solid_hit.get("normal", Vector3.UP) as Vector3
		var col_obj: Object = solid_hit.get("collider", null)
		_resolve_bullet_solid_impact(
			col_obj,
			hit_pos,
			hit_normal,
			slot.start_pos,
			slot.damage,
			slot.headshot_mult,
			slot.penetration_power,
			slot.shooter_faction,
			slot.shooter_name,
			slot.weapon_name,
			slot.is_player,
			slot.vel.normalized(),
			slot.weapon_id
		)
		return true

	slot.pos = next_pos
	slot.distance_traveled += seg_len
	if slot.distance_traveled >= slot.max_range or slot.age >= MAX_BULLET_LIFETIME or next_pos.y < -60.0:
		return true
	return false


func _check_bullet_whiz_near_player(
	slot: BulletSlot,
	prev_pos: Vector3,
	next_pos: Vector3,
	is_terminal: bool,
	head_pos: Vector3
) -> void:
	if slot.whizzed:
		return
	var ab: Vector3 = next_pos - prev_pos
	var ab_len_sq: float = ab.length_squared()
	if ab_len_sq < 0.000001:
		return
	var t_raw: float = (head_pos - prev_pos).dot(ab) / ab_len_sq
	if t_raw < 0.0 and (slot.distance_traveled <= 0.01 or t_raw < -0.05):
		return
	if not is_terminal and t_raw > 1.0:
		return
	var t: float = clampf(t_raw, 0.0, 1.0)
	var closest_pt: Vector3 = prev_pos + ab * t
	var dist: float = closest_pt.distance_to(head_pos)
	if dist < 6.5 and dist > 0.35:
		slot.whizzed = true
		var au: Node = _audio()
		if au != null and au.has_method("play_bullet_whiz"):
			var is_close_snap: bool = dist < 3.4
			if _get_audio_method_argc(au, "play_bullet_whiz") >= 2:
				au.call("play_bullet_whiz", closest_pt, is_close_snap)
			else:
				au.call("play_bullet_whiz", closest_pt)


func _check_foliage_pass_through(
	space_state: PhysicsDirectSpaceState3D,
	from_pos: Vector3,
	to_pos: Vector3,
	last_foliage_id: int
) -> int:
	if space_state == null or from_pos.distance_squared_to(to_pos) < 0.00001:
		return last_foliage_id
	var fq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from_pos,
		to_pos,
		GameConstants.MASK_FOLIAGE_CHECK
	)
	fq.collide_with_bodies = true
	fq.collide_with_areas = true
	var fhit: Dictionary = space_state.intersect_ray(fq)
	if fhit.is_empty():
		return last_foliage_id

	var f_col: Object = fhit.get("collider", null)
	var f_id: int = f_col.get_instance_id() if f_col != null else -1
	if f_id != last_foliage_id:
		var f_pos: Vector3 = fhit.get("position", to_pos) as Vector3
		var f_norm: Vector3 = fhit.get("normal", Vector3.UP) as Vector3
		var eb_f: Node = _eb()
		if eb_f != null:
			eb_f.emit_signal("bullet_impact", f_pos, f_norm, GameConstants.SurfaceMaterial.FOLIAGE, false)
		var au_f: Node = _audio()
		if au_f != null:
			au_f.call("play_impact", f_pos, GameConstants.SurfaceMaterial.FOLIAGE)
		return f_id
	return last_foliage_id


func _resolve_bullet_solid_impact(
	col_obj: Object,
	hit_pos: Vector3,
	hit_normal: Vector3,
	origin_pos: Vector3,
	base_damage: float,
	headshot_mult: float,
	penetration_power: float,
	shooter_faction: String,
	shooter_name: String,
	weapon_name: String,
	is_player: bool,
	shot_dir: Vector3 = Vector3.ZERO,
	weapon_id: String = ""
) -> Dictionary:
	var eb: Node = _eb()
	var au: Node = _audio()

	if not (col_obj is Node):
		if eb != null:
			eb.emit_signal("bullet_impact", hit_pos, hit_normal, GameConstants.SurfaceMaterial.DIRT, false)
		if au != null:
			au.call("play_impact", hit_pos, GameConstants.SurfaceMaterial.DIRT)
		return {"applied": 0.0, "killed": false, "headshot": false, "surface_material": GameConstants.SurfaceMaterial.DIRT}

	var col_node: Node = col_obj as Node
	var root_target: Node = _resolve_target_node(col_node)
	var surf_mat: int = _detect_surface_material(col_node, root_target)
	var defer_flesh_impact_emit: bool = (surf_mat == GameConstants.SurfaceMaterial.FLESH)

	if not defer_flesh_impact_emit and eb != null:
		eb.emit_signal("bullet_impact", hit_pos, hit_normal, surf_mat, false)
	if au != null:
		au.call("play_impact", hit_pos, surf_mat)

	var comp: DamageableComponent = _find_damageable(col_node)
	if comp == null and root_target != null:
		comp = _find_damageable(root_target)

	if comp != null:
		# Friendly-fire guard: never let VN bullets damage allied VN squadmates (or self)
		if shooter_faction != "" and comp.faction != "" and comp.faction == shooter_faction:
			if defer_flesh_impact_emit and eb != null:
				eb.emit_signal("bullet_impact", hit_pos, hit_normal, surf_mat, false)
			return {"applied": 0.0, "killed": false, "headshot": false, "surface_material": surf_mat}

		var hit_zone: int = _detect_hit_zone(col_node, root_target, hit_pos, hit_normal)
		var raw_dmg: float = base_damage
		if hit_zone == GameConstants.HitZone.HEAD:
			raw_dmg = base_damage * (headshot_mult / maxf(comp.head_multiplier, 0.1))

		var res: Dictionary = comp.apply_damage(
			raw_dmg,
			GameConstants.DamageType.BALLISTIC,
			hit_zone,
			hit_pos,
			origin_pos,
			shooter_name,
			weapon_name
		)
		var applied: float = float(res.get("applied", 0.0))
		var armor_hit: bool = bool(res.get("armor_hit", false))
		var killed: bool = bool(res.get("killed", false))
		var is_hs: bool = bool(res.get("headshot", false))
		if applied > 0.0 or killed:
			var dir_norm: Vector3 = shot_dir.normalized() if shot_dir.length_squared() > 0.0001 else (hit_pos - origin_pos).normalized()
			if dir_norm.length_squared() < 0.0001:
				dir_norm = (-hit_normal).normalized() if hit_normal.length_squared() > 0.0001 else Vector3.FORWARD
			var caliber_weight: float = _get_caliber_weight(weapon_id, weapon_name)
			if root_target != null and root_target.has_method("apply_bullet_stopping_impulse"):
				root_target.call("apply_bullet_stopping_impulse", dir_norm, caliber_weight, is_hs, killed)
			if surf_mat == GameConstants.SurfaceMaterial.FLESH:
				var vfx_n: Node = _vfx()
				if is_instance_valid(vfx_n) and vfx_n.has_method("spawn_flesh_impact_visceral"):
					vfx_n.call("spawn_flesh_impact_visceral", hit_pos, dir_norm, is_hs, killed, caliber_weight)
		if defer_flesh_impact_emit and eb != null:
			eb.emit_signal("bullet_impact", hit_pos, hit_normal, surf_mat, false)
		if is_player and (applied > 0.0 or armor_hit):
			if eb != null:
				eb.emit_signal("hit_confirmed", killed, is_hs, armor_hit, applied, hit_pos)
			if au != null and au.has_method("play_hitmarker"):
				if _get_audio_method_argc(au, "play_hitmarker") >= 3:
					au.call("play_hitmarker", killed, is_hs, armor_hit)
				else:
					au.call("play_hitmarker", killed, is_hs)
		res["surface_material"] = surf_mat
		return res

	if defer_flesh_impact_emit and eb != null:
		eb.emit_signal("bullet_impact", hit_pos, hit_normal, surf_mat, false)

	if root_target != null and (root_target.is_in_group("destructible") or root_target.has_method("apply_damage")):
		_invoke_destructible_damage(
			root_target,
			base_damage * penetration_power,
			GameConstants.DamageType.BALLISTIC,
			hit_pos,
			origin_pos,
			shooter_name,
			weapon_name
		)
		return {"applied": base_damage * penetration_power, "killed": false, "headshot": false, "surface_material": surf_mat}

	return {"applied": 0.0, "killed": false, "headshot": false, "surface_material": surf_mat}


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
				str(p.get("weapon_name", "Phao coi 82mm")),
				kind
			)
			return true
		return false

	var life: float = float(p.get("life", 0.0)) - delta
	p["life"] = life
	var pos: Vector3 = p.get("pos", Vector3.ZERO) as Vector3
	var vel: Vector3 = p.get("vel", Vector3.ZERO) as Vector3
	var grav: float = float(p.get("gravity", GRAVITY_THROWN))
	var owner_faction: String = str(p.get("owner_faction", ""))

	if kind == ProjectileKind.ROCKET or kind == ProjectileKind.GRENADE_40MM or kind == ProjectileKind.TANK_SHELL:
		vel.y -= grav * delta
		var next_pos: Vector3 = pos + vel * delta
		var hit_occurred: bool = false
		var hit_pos: Vector3 = next_pos
		var hit_normal: Vector3 = Vector3.UP
		var hit_col: Object = null

		if space_state != null and pos.distance_squared_to(next_pos) > 0.000001:
			var mask: int = GameConstants.MASK_BULLET_HIT
			if owner_faction != GameConstants.FACTION_VN:
				mask = mask | GameConstants.LAYER_PLAYER
			var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(pos, next_pos, mask)
			rq.collide_with_bodies = true
			rq.collide_with_areas = true
			var s_rid_v: Variant = p.get("shooter_rid", RID())
			if s_rid_v is RID and (s_rid_v as RID).is_valid():
				rq.exclude = [s_rid_v as RID]
			var hit: Dictionary = space_state.intersect_ray(rq)
			if not hit.is_empty():
				hit_occurred = true
				hit_pos = hit.get("position", next_pos) as Vector3
				hit_normal = hit.get("normal", Vector3.UP) as Vector3
				hit_col = hit.get("collider", null)

		var prev_dist: float = float(p.get("distance_traveled", 0.0))
		var step_dist: float = pos.distance_to(hit_pos if hit_occurred else next_pos)
		var total_dist: float = prev_dist + step_dist
		p["distance_traveled"] = total_dist

		if hit_occurred or life <= 0.0 or next_pos.y < -50.0:
			# M79 40mm 6.0m Safe Arming: impact before arming distance = kinetic dud thud (no self-detonation)
			if kind == ProjectileKind.GRENADE_40MM and hit_occurred:
				var safe_arm_dist: float = float(p.get("safe_arm_dist", M79_SAFE_ARM_DIST))
				if total_dist < safe_arm_dist:
					_handle_m79_dud_impact(p, hit_col, hit_pos, hit_normal)
					return true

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
				str(p.get("weapon_name", "B41")),
				kind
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
		if kind == ProjectileKind.FRAG_GRENADE:
			_emit_grenade_threat_cleared(p)
		return true

	if life <= 0.0:
		if kind == ProjectileKind.FRAG_GRENADE:
			_emit_grenade_threat_cleared(p)
			_detonate(
				pos + Vector3(0.0, 0.15, 0.0),
				float(p.get("blast_radius", 6.5)),
				float(p.get("blast_damage", 165.0)),
				int(p.get("damage_type", GameConstants.DamageType.EXPLOSIVE)),
				owner_faction,
				str(p.get("owner_name", "")),
				str(p.get("weapon_name", "Luu dan F1")),
				kind
			)
		elif kind == ProjectileKind.SMOKE_GRENADE:
			_spawn_smoke_occluder(
				pos + Vector3(0.0, 0.25, 0.0),
				float(p.get("cloud_radius", 6.5)),
				float(p.get("cloud_duration", 16.0))
			)
		return true

	if kind == ProjectileKind.FRAG_GRENADE:
		var t_bt: float = float(p.get("threat_broadcast_timer", 0.0)) - delta
		if t_bt <= 0.0:
			t_bt = GRENADE_THREAT_BROADCAST_INTERVAL
			var gid: int = int(p.get("grenade_id", 0))
			if gid > 0:
				var eb_live: Node = _eb()
				if eb_live != null and eb_live.has_signal("grenade_threat_active"):
					eb_live.emit_signal(
						"grenade_threat_active",
						gid,
						pos,
						float(p.get("blast_radius", 6.5)),
						owner_faction,
						maxf(life, 0.0)
					)
		p["threat_broadcast_timer"] = t_bt

	return false


func _emit_grenade_threat_cleared(p: Dictionary) -> void:
	if bool(p.get("threat_cleared", false)):
		return
	p["threat_cleared"] = true
	var gid: int = int(p.get("grenade_id", 0))
	if gid <= 0:
		return
	var eb_clr: Node = _eb()
	if eb_clr != null and eb_clr.has_signal("grenade_threat_cleared"):
		eb_clr.emit_signal("grenade_threat_cleared", gid)


func _handle_m79_dud_impact(p: Dictionary, col_obj: Object, hit_pos: Vector3, hit_normal: Vector3) -> void:
	var owner_faction: String = str(p.get("owner_faction", ""))
	var owner_name: String = str(p.get("owner_name", "QUAN-31"))
	var weapon_name: String = str(p.get("weapon_name", "M79 40mm"))
	var start_pos: Vector3 = p.get("start_pos", hit_pos) as Vector3
	var is_player_shot: bool = (owner_faction == GameConstants.FACTION_VN and owner_name == "QUAN-31")
	var dud_vel: Vector3 = p.get("vel", Vector3.ZERO) as Vector3
	var dud_dir: Vector3 = dud_vel.normalized() if dud_vel.length_squared() > 0.0001 else (hit_pos - start_pos).normalized()
	_resolve_bullet_solid_impact(
		col_obj,
		hit_pos,
		hit_normal,
		start_pos,
		M79_DUD_DAMAGE,
		1.2,
		1.0,
		owner_faction,
		owner_name,
		weapon_name,
		is_player_shot,
		dud_dir,
		GameConstants.WEAPON_M79
	)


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
	weapon_name: String,
	projectile_kind: int = -1
) -> void:
	var safe_radius: float = maxf(radius, 0.5)
	var intensity: float = clampf(safe_radius / 6.0, 0.5, 2.0)

	var eb_det: Node = _eb()
	if eb_det != null:
		eb_det.emit_signal("explosion_occurred", pos, safe_radius, intensity, damage_type)
	var au_det: Node = _audio()
	if au_det != null and au_det.has_method("play_explosion"):
		if _get_audio_method_argc(au_det, "play_explosion") >= 3:
			au_det.call("play_explosion", pos, intensity, damage_type)
		else:
			au_det.call("play_explosion", pos, intensity)

	var candidates: Array[Node] = []
	var seen_nodes: Dictionary = {}

	# 1. Physics sphere query against MASK_BULLET_HIT | LAYER_PLAYER
	var world: World3D = get_world_3d()
	if world != null and world.direct_space_state != null and _blast_sphere != null and _blast_query != null:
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
				var blast_killed: bool = bool(res.get("killed", false))
				var blast_armor: bool = bool(res.get("armor_hit", false))
				if eb_det != null:
					eb_det.emit_signal(
						"hit_confirmed",
						blast_killed,
						false,
						blast_armor,
						applied,
						target_pos + Vector3(0.0, 0.9, 0.0)
					)
				if au_det != null and au_det.has_method("play_hitmarker"):
					if _get_audio_method_argc(au_det, "play_hitmarker") >= 3:
						au_det.call("play_hitmarker", blast_killed, false, blast_armor)
					else:
						au_det.call("play_hitmarker", blast_killed, false)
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

	# Stage B Humanitarian ROE Sanctuary check (explosive detonations only; never smoke or bullets)
	var roe_meta: Dictionary = _resolve_roe_explosion_meta(
		projectile_kind,
		damage_type,
		owner_faction,
		owner_name,
		weapon_name
	)
	_notify_roe_sanctuary_zones(
		pos,
		safe_radius,
		str(roe_meta.get("weapon_id", "")),
		bool(roe_meta.get("by_player", false))
	)


func _resolve_roe_explosion_meta(
	projectile_kind: int,
	damage_type: int,
	owner_faction: String,
	owner_name: String,
	weapon_name: String
) -> Dictionary:
	var w_low: String = weapon_name.strip_edges().to_lower()
	var weapon_id: String = ""
	match projectile_kind:
		ProjectileKind.GRENADE_40MM:
			weapon_id = GameConstants.WEAPON_M79
		ProjectileKind.FRAG_GRENADE:
			weapon_id = "frag"
		ProjectileKind.ARTILLERY_SHELL:
			weapon_id = "mortar"
		ProjectileKind.ROCKET:
			weapon_id = "tank_100mm" if (w_low.contains("100mm") or w_low.contains("t-54")) else GameConstants.WEAPON_B41
		ProjectileKind.TANK_SHELL:
			weapon_id = "tank_100mm"
		_:
			if w_low.contains("m79") or w_low.contains("40mm"):
				weapon_id = GameConstants.WEAPON_M79
			elif w_low.contains("frag") or w_low.contains("f1") or w_low.contains("luu dan"):
				weapon_id = "frag"
			elif damage_type == GameConstants.DamageType.ARTILLERY or w_low.contains("mortar") or w_low.contains("coi") or w_low.contains("82mm"):
				weapon_id = "mortar"
			elif w_low.contains("100mm") or w_low.contains("t-54"):
				weapon_id = "tank_100mm"
			elif w_low.contains("b41") or w_low.contains("rpg") or w_low.contains("b40"):
				weapon_id = GameConstants.WEAPON_B41
			else:
				weapon_id = w_low

	var oname_l: String = owner_name.strip_edges().to_lower()
	var by_player: bool = false
	if oname_l == "quan-31" or oname_l == "player":
		by_player = true
	elif projectile_kind == ProjectileKind.ARTILLERY_SHELL or damage_type == GameConstants.DamageType.ARTILLERY:
		var is_enemy_or_scripted: bool = (
			owner_faction == GameConstants.FACTION_KR
			or oname_l.contains("dich")
			or oname_l.contains("địch")
			or oname_l.contains("chi vien")
		)
		by_player = (not is_enemy_or_scripted) and (oname_l.contains("phao coi 82mm") or oname_l == "mortar")

	return {
		"weapon_id": weapon_id,
		"by_player": by_player,
	}


func _notify_roe_sanctuary_zones(
	world_pos: Vector3,
	blast_radius: float,
	weapon_id: String,
	by_player: bool
) -> void:
	if not is_inside_tree():
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var zones: Array[Node] = tree.get_nodes_in_group("roe_sanctuary_zone")
	for roe in zones:
		if is_instance_valid(roe) and roe.has_method("evaluate_explosion"):
			roe.call("evaluate_explosion", world_pos, blast_radius, weapon_id, by_player)


# ==============================================================================
# INTERNAL HELPERS (SURFACE DETECTION, HIT ZONES & TARGET RESOLUTION)
# ==============================================================================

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


func _safe_basis_looking_at(forward: Vector3) -> Basis:
	var fwd: Vector3 = forward.normalized()
	if fwd.length_squared() < 0.0001:
		return Basis.IDENTITY
	var up_ref: Vector3 = Vector3.UP if absf(fwd.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	return Basis.looking_at(fwd, up_ref)


func _extract_shooter_rid(shooter_node: Node) -> RID:
	if shooter_node != null and is_instance_valid(shooter_node) and shooter_node is CollisionObject3D:
		return (shooter_node as CollisionObject3D).get_rid()
	return RID()


func _resolve_shooter_name(shooter_node: Node, is_player: bool) -> String:
	if is_player:
		return "QUAN-31"
	if shooter_node != null and is_instance_valid(shooter_node):
		var cs_v: Variant = shooter_node.get("callsign")
		if cs_v != null and str(cs_v) != "":
			return str(cs_v)
		var dn_v: Variant = shooter_node.get("display_name")
		if dn_v != null and str(dn_v) != "":
			return str(dn_v)
		return shooter_node.name
	return "Unknown"


func _detect_hit_zone(collider: Node, root_target: Node, hit_pos: Vector3, hit_normal: Vector3) -> int:
	if collider.has_meta("hit_zone"):
		return int(collider.get_meta("hit_zone"))

	var lower_name: String = collider.name.to_lower()
	if lower_name.contains("head") or lower_name.contains("helmet"):
		return GameConstants.HitZone.HEAD
	if lower_name.contains("weak") or lower_name.contains("rear") or lower_name.contains("engine"):
		return GameConstants.HitZone.ARMOR_WEAKSPOT
	if lower_name.contains("front") or lower_name.contains("glacis"):
		return GameConstants.HitZone.ARMOR_FRONT
	if lower_name.contains("leg") or lower_name.contains("arm") or lower_name.contains("limb"):
		return GameConstants.HitZone.LIMB

	if root_target is Node3D:
		var root3d: Node3D = root_target as Node3D
		if root_target.is_in_group("vehicle"):
			var veh_fwd: Vector3 = -root3d.global_transform.basis.z.normalized()
			var dot_f: float = hit_normal.normalized().dot(veh_fwd)
			if dot_f > 0.45:
				return GameConstants.HitZone.ARMOR_FRONT
			if dot_f < -0.35:
				return GameConstants.HitZone.ARMOR_WEAKSPOT
			return GameConstants.HitZone.TORSO

		if root_target.is_in_group("enemy") or root_target.is_in_group("squad") or root_target.is_in_group("player"):
			var local_h: float = hit_pos.y - root3d.global_position.y
			if local_h >= 1.38:
				return GameConstants.HitZone.HEAD
			if local_h <= 0.72:
				return GameConstants.HitZone.LIMB
			return GameConstants.HitZone.TORSO

	return GameConstants.HitZone.TORSO


func _detect_surface_material(collider: Node, root_target: Node) -> int:
	if collider.has_meta("surface_material"):
		return int(collider.get_meta("surface_material", GameConstants.SurfaceMaterial.DIRT))
	if root_target != null and root_target.has_meta("surface_material"):
		return int(root_target.get_meta("surface_material", GameConstants.SurfaceMaterial.DIRT))

	if root_target != null:
		if root_target.is_in_group("enemy") or root_target.is_in_group("squad") or root_target.is_in_group("player"):
			return GameConstants.SurfaceMaterial.FLESH
		if root_target.is_in_group("vehicle"):
			return GameConstants.SurfaceMaterial.METAL

	var check_name: String = (collider.name + " " + (root_target.name if root_target != null else "")).to_lower()
	if check_name.contains("foliage") or check_name.contains("canopy") or check_name.contains("leaf") or check_name.contains("bush"):
		return GameConstants.SurfaceMaterial.FOLIAGE
	if check_name.contains("water") or check_name.contains("river"):
		return GameConstants.SurfaceMaterial.WATER
	if check_name.contains("rock") or check_name.contains("boulder") or check_name.contains("cliff") or check_name.contains("stone"):
		return GameConstants.SurfaceMaterial.ROCK
	if check_name.contains("sandbag"):
		return GameConstants.SurfaceMaterial.SANDBAG
	if check_name.contains("brick") or check_name.contains("pagoda") or check_name.contains("wall"):
		return GameConstants.SurfaceMaterial.BRICK
	if check_name.contains("metal") or check_name.contains("barrel") or check_name.contains("steel") or check_name.contains("dshk"):
		return GameConstants.SurfaceMaterial.METAL
	if check_name.contains("wood") or check_name.contains("tree") or check_name.contains("trunk") or check_name.contains("bamboo") or check_name.contains("bunker") or check_name.contains("stilt") or check_name.contains("crate") or check_name.contains("tower"):
		return GameConstants.SurfaceMaterial.WOOD
	return GameConstants.SurfaceMaterial.DIRT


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


func _get_audio_method_argc(au: Node, method_name: String) -> int:
	if au == null or not is_instance_valid(au):
		return -1
	var key: String = "%d:%s" % [au.get_instance_id(), method_name]
	if _audio_argc_cache.has(key):
		return int(_audio_argc_cache[key])
	if not au.has_method(method_name):
		_audio_argc_cache[key] = -1
		return -1
	var argc: int = 0
	for m in au.get_method_list():
		if str(m.get("name", "")) == method_name:
			var args_v: Variant = m.get("args", [])
			if args_v is Array:
				argc = (args_v as Array).size()
			break
	_audio_argc_cache[key] = argc
	return argc
