class_name LevelBuilder
extends Node3D

# Procedural 3D Campaign Level Builder for 'Chien Truong Tay Nam 77-79'
# Strict mobile draw-call budget (< 120 draw calls across the entire 180m x 220m battlefield):
# - Single-draw-call 56x64 procedural ArrayMesh terrain with vertex splat colors & ConcavePolygonShape3D
# - Optional Vam Co Dong river water shader plane + unified ArrayMesh wooden pontoon bridge
# - Live multi-stage DestructibleProp instances snapped to terrain
# - MultiMeshInstance3D batched architectural static props + walkable Pagoda Gate archways
# - Glowing warm-gold beacon Ammo Crates in group "ammo_crate"
# - MultiMeshInstance3D tropical Indochina foliage (Dipterocarp, Sugar Palm, Bamboo)
# - Invisible map perimeter boundary walls

const TERRAIN_SEG_X: int = 56
const TERRAIN_SEG_Z: int = 64

const RIVER_WATER_Y: float = -0.35
const RIVER_BED_DEPTH: float = -1.75
const BRIDGE_DECK_Y: float = 0.18
const BRIDGE_HALF_WIDTH: float = 4.8
const BRIDGE_OVERLAP: float = 1.6
const BRIDGE_RAMP_LEN: float = 3.2

const TERRAIN_SHADER_PATH: String = "res://assets/shaders/terrain_splat.gdshader"
const RIVER_SHADER_PATH: String = "res://assets/shaders/river_water.gdshader"
const AMMO_CRATE_GLB: String = "res://assets/models/env/crate_ammo.glb"
const TREE_DIPTEROCARP_GLB: String = "res://assets/models/env/tree_dipterocarp.glb"
const TREE_PALM_GLB: String = "res://assets/models/env/tree_palm.glb"
const BAMBOO_CLUSTER_GLB: String = "res://assets/models/env/bamboo_cluster.glb"

var _terrain_size: Vector2 = Vector2(180.0, 220.0)
var _height_amp: float = 3.5
var _has_river: bool = false
var _river_z: float = 0.0
var _river_width: float = 0.0
var _road_width: float = 14.0
var _biome: String = "dipterocarp_jungle"
var _chapter_seed: int = 1977

var _flat_pockets: Array[Vector3] = []
var _level_root: Node3D = null
var _destructibles_by_id: Dictionary = {}
var _ammo_crates: Array[Node3D] = []
var _estimated_draw_calls: int = 0

var _mesh_extract_cache: Dictionary = {}
var _shared_beacon_mat: StandardMaterial3D = null
var _shared_bridge_plank_mat: StandardMaterial3D = null
var _shared_bridge_log_mat: StandardMaterial3D = null


func build_chapter(chapter_data: Dictionary, ballistics_ref: ProjectileBallistics = null) -> Dictionary:
	clear_level()
	_estimated_draw_calls = 0

	# 1. Parse terrain parameters & combat flattening pockets
	var terrain_cfg: Dictionary = {}
	if chapter_data.has("terrain") and chapter_data["terrain"] is Dictionary:
		terrain_cfg = chapter_data["terrain"]

	var size_arr: Variant = terrain_cfg.get("size", [180.0, 220.0])
	if size_arr is Array and (size_arr as Array).size() >= 2:
		var sa: Array = size_arr as Array
		_terrain_size = Vector2(maxf(float(sa[0]), 60.0), maxf(float(sa[1]), 60.0))
	else:
		_terrain_size = Vector2(180.0, 220.0)

	_height_amp = clampf(float(terrain_cfg.get("height_amp", 3.5)), 0.0, 16.0)
	_has_river = bool(terrain_cfg.get("has_river", false))
	_river_z = float(terrain_cfg.get("river_z", 0.0))
	_river_width = maxf(float(terrain_cfg.get("river_width", 0.0)), 0.0)
	if not _has_river or _river_width < 1.0:
		_has_river = false
		_river_width = 0.0
	_road_width = clampf(float(terrain_cfg.get("road_width", 14.0)), 6.0, 36.0)
	_biome = str(terrain_cfg.get("biome", "dipterocarp_jungle"))

	var foliage_cfg: Dictionary = {}
	if chapter_data.has("foliage") and chapter_data["foliage"] is Dictionary:
		foliage_cfg = chapter_data["foliage"]
	_chapter_seed = int(foliage_cfg.get("seed", int(chapter_data.get("chapter_number", 1)) * 1977))

	_collect_flat_pockets(chapter_data)

	# 2. Root container for instant clean teardown on chapter switches
	_level_root = Node3D.new()
	_level_root.name = "LevelRoot_%s" % str(chapter_data.get("chapter_id", "chapter"))
	add_child(_level_root)

	# 3. Build procedural 56x64 terrain mesh + ConcavePolygonShape3D collider
	_build_terrain()

	# 4. Build river water plane & wooden pontoon bridge if chapter has a river
	if _has_river:
		_build_river_and_bridge()

	# 5. Build live DestructibleProp instances
	_build_destructibles(chapter_data, ballistics_ref)

	# 6. Build architectural static props (MultiMesh batched visuals + StaticBody3D colliders)
	_build_static_props(chapter_data)

	# 7. Build resupply Ammo Crates with warm-gold beacon strips
	_build_ammo_crates(chapter_data)

	# 8. Build MultiMesh tropical foliage avoiding combat road, river & prop footprints
	_build_foliage(chapter_data, foliage_cfg)

	# 9. Build invisible perimeter walls so player/squad/vehicles cannot leave the map
	_build_boundary_walls()

	# 10. Resolve snapped player spawn, squad spawns, and vehicles specification
	var raw_p_spawn: Vector3 = _parse_vec3(chapter_data.get("player_spawn", [0.0, 0.0, 48.0]), Vector3(0.0, 0.0, 48.0))
	var player_spawn_vec: Vector3 = Vector3(
		raw_p_spawn.x,
		get_terrain_height(raw_p_spawn.x, raw_p_spawn.z) + raw_p_spawn.y + 0.15,
		raw_p_spawn.z
	)

	var squad_spawn_vecs: Array[Vector3] = []
	var sq_raw: Variant = chapter_data.get("squad_spawns", [])
	if sq_raw is Array:
		for item in (sq_raw as Array):
			var sv: Vector3 = _parse_vec3(item, Vector3.ZERO)
			squad_spawn_vecs.append(Vector3(sv.x, get_terrain_height(sv.x, sv.z) + sv.y + 0.15, sv.z))

	var vehicles_spec: Array[Dictionary] = _resolve_vehicles_spec(chapter_data)

	return {
		"destructibles": _destructibles_by_id,
		"ammo_crates": _ammo_crates,
		"player_spawn": player_spawn_vec,
		"squad_spawns": squad_spawn_vecs,
		"vehicles_spec": vehicles_spec,
	}


func clear_level() -> void:
	if is_instance_valid(_level_root):
		if _level_root.get_parent() == self:
			remove_child(_level_root)
		_level_root.queue_free()
		_level_root = null
	_destructibles_by_id.clear()
	_ammo_crates.clear()
	_flat_pockets.clear()
	_has_river = false
	_river_width = 0.0
	_estimated_draw_calls = 0


func get_terrain_height(x: float, z: float) -> float:
	# Account for walkable wooden pontoon bridge deck & smooth approach ramps when crossing river
	if _has_river and _river_width > 0.5:
		var deck_half_z: float = _river_width * 0.5 + BRIDGE_OVERLAP
		var total_half_z: float = deck_half_z + BRIDGE_RAMP_LEN
		var dz: float = absf(z - _river_z)
		if absf(x) <= BRIDGE_HALF_WIDTH and dz <= total_half_z:
			if dz <= deck_half_z:
				return BRIDGE_DECK_Y
			var ramp_t: float = clampf((dz - deck_half_z) / BRIDGE_RAMP_LEN, 0.0, 1.0)
			var ground_h: float = _get_raw_terrain_height(x, z)
			return lerpf(BRIDGE_DECK_Y, ground_h, ramp_t)
	return _get_raw_terrain_height(x, z)


func get_destructible_by_id(prop_id: String) -> DestructibleProp:
	if _destructibles_by_id.has(prop_id):
		var cand: Variant = _destructibles_by_id[prop_id]
		if cand is DestructibleProp and is_instance_valid(cand):
			return cand as DestructibleProp
	return null


func get_estimated_draw_calls() -> int:
	return _estimated_draw_calls


# --- Deterministic Terrain Height & Vertex Splatting ---

func _get_raw_terrain_height(x: float, z: float) -> float:
	var flat_half: float = _road_width * 0.7
	var trans_span: float = maxf(_road_width * 0.85, 8.0)
	var road_mask: float = _smoothstep(flat_half, flat_half + trans_span, absf(x))

	var pocket_mask: float = 1.0
	for pk in _flat_pockets:
		var dx: float = x - pk.x
		var dz: float = z - pk.y
		var dist: float = sqrt(dx * dx + dz * dz)
		var rad: float = pk.z
		if dist < rad * 1.35:
			pocket_mask = minf(pocket_mask, _smoothstep(rad * 0.65, rad * 1.35, dist))

	var phase: float = float(_chapter_seed % 997) * 0.017
	var n1: float = sin(x * 0.042 + z * 0.024 + phase) * 0.5 + 0.5
	var n2: float = cos(x * 0.027 - z * 0.045 + phase * 1.7) * 0.5 + 0.5
	var n3: float = sin((x - z) * 0.072 + phase * 0.6) * 0.5 + 0.5
	var ridge_val: float = n1 * 0.52 + n2 * 0.33 + n3 * 0.15

	var half_w: float = _terrain_size.x * 0.5
	var edge_rim: float = _smoothstep(half_w * 0.56, half_w * 0.96, absf(x)) * 0.72
	var h: float = (ridge_val + edge_rim) * _height_amp * road_mask * pocket_mask

	if _has_river and _river_width > 0.5:
		var half_rw: float = _river_width * 0.5
		var dz_r: float = absf(z - _river_z)
		var valley_factor: float = _smoothstep(half_rw + 2.0, half_rw + 18.0, dz_r)
		h *= valley_factor
		var carve_t: float = 1.0 - _smoothstep(maxf(half_rw - 2.2, 1.0), half_rw + 3.2, dz_r)
		if carve_t > 0.0:
			h = lerpf(h, RIVER_BED_DEPTH, carve_t)

	return h


func _get_raw_terrain_normal(x: float, z: float) -> Vector3:
	var eps: float = 0.65
	var h_l: float = _get_raw_terrain_height(x - eps, z)
	var h_r: float = _get_raw_terrain_height(x + eps, z)
	var h_u: float = _get_raw_terrain_height(x, z - eps)
	var h_d: float = _get_raw_terrain_height(x, z + eps)
	return Vector3(h_l - h_r, 2.0 * eps, h_u - h_d).normalized()


func _collect_flat_pockets(chapter_data: Dictionary) -> void:
	_flat_pockets.clear()
	var p_spawn: Vector3 = _parse_vec3(chapter_data.get("player_spawn", [0.0, 0.0, 48.0]), Vector3(0.0, 0.0, 48.0))
	_flat_pockets.append(Vector3(p_spawn.x, p_spawn.z, 11.0))

	var objs: Variant = chapter_data.get("objectives", [])
	if objs is Array:
		for obj_v in (objs as Array):
			if obj_v is Dictionary:
				var obj_d: Dictionary = obj_v as Dictionary
				var tpos: Vector3 = _parse_vec3(obj_d.get("target_pos", [0.0, 0.0, 0.0]), Vector3.ZERO)
				var rad: float = maxf(float(obj_d.get("capture_radius", 9.0)), 9.5)
				_flat_pockets.append(Vector3(tpos.x, tpos.z, rad))


func _build_terrain() -> void:
	var cols: int = TERRAIN_SEG_X + 1
	var rows: int = TERRAIN_SEG_Z + 1
	var vert_count: int = cols * rows
	var half_w: float = _terrain_size.x * 0.5
	var half_d: float = _terrain_size.y * 0.5
	var step_x: float = _terrain_size.x / float(TERRAIN_SEG_X)
	var step_z: float = _terrain_size.y / float(TERRAIN_SEG_Z)
	var phase: float = float(_chapter_seed % 997) * 0.017
	var road_half: float = _road_width * 0.5
	var is_urban: bool = (_biome == "town_pagoda" or _biome == "urban_boulevard")

	var verts: PackedVector3Array = PackedVector3Array()
	var norms: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var colors: PackedColorArray = PackedColorArray()
	verts.resize(vert_count)
	norms.resize(vert_count)
	uvs.resize(vert_count)
	colors.resize(vert_count)

	for iz in range(rows):
		var vz: float = -half_d + float(iz) * step_z
		var v_coord: float = float(iz) / float(TERRAIN_SEG_Z)
		for ix in range(cols):
			var vx: float = -half_w + float(ix) * step_x
			var u_coord: float = float(ix) / float(TERRAIN_SEG_X)
			var idx: int = iz * cols + ix

			var vy: float = _get_raw_terrain_height(vx, vz)
			var nrm: Vector3 = _get_raw_terrain_normal(vx, vz)
			verts[idx] = Vector3(vx, vy, vz)
			norms[idx] = nrm
			uvs[idx] = Vector2(u_coord, v_coord)

			# Vertex splat weights for terrain_splat.gdshader:
			# R = packed border road / boulevard, G = tropical grass, B = wet riverbank mud / slope rock
			var road_wobble: float = sin(vz * 0.085 + phase) * 0.65
			var dist_road: float = absf(vx - road_wobble)
			var w_road: float = 1.0 - _smoothstep(road_half * 0.72, road_half * 1.18, dist_road)

			if is_urban:
				for pk in _flat_pockets:
					var pdx: float = vx - pk.x
					var pdz: float = vz - pk.y
					var pdist: float = sqrt(pdx * pdx + pdz * pdz)
					if pdist < pk.z * 1.3:
						var plaza_w: float = 1.0 - _smoothstep(pk.z * 0.75, pk.z * 1.3, pdist)
						w_road = maxf(w_road, plaza_w * 0.88)

			var river_mud: float = 0.0
			if _has_river and _river_width > 0.5:
				var half_rw: float = _river_width * 0.5
				var dz_r: float = absf(vz - _river_z)
				river_mud = 1.0 - _smoothstep(maxf(half_rw - 1.2, 0.5), half_rw + 6.5, dz_r)
				var river_submerge: float = 1.0 - _smoothstep(maxf(half_rw - 2.0, 0.5), half_rw + 1.5, dz_r)
				w_road *= (1.0 - river_submerge * 0.95)

			var slope_rock: float = _smoothstep(0.16, 0.52, 1.0 - nrm.y)
			var w_mud: float = clampf(maxf(river_mud * 0.95, slope_rock * 0.72), 0.0, 0.95)

			var grass_noise: float = 0.5 + 0.5 * sin(vx * 0.065 + phase) * cos(vz * 0.058 - phase)
			var shoulder: float = _smoothstep(road_half * 0.82, road_half * 1.60, dist_road)
			var grass_scale: float = 0.62 if _biome == "urban_boulevard" else (0.78 if _biome == "town_pagoda" else 1.0)
			var w_grass: float = clampf(
				shoulder * (1.0 - w_mud) * (1.0 - w_road * 0.85) * lerpf(0.26, 0.92, grass_noise) * grass_scale,
				0.0,
				0.94
			)

			# Never emit pure (1,1,1) which terrain_splat.gdshader treats as uncolored fallback
			colors[idx] = Color(clampf(w_road, 0.0, 0.95), w_grass, w_mud, 1.0)

	var quad_count: int = TERRAIN_SEG_X * TERRAIN_SEG_Z
	var indices: PackedInt32Array = PackedInt32Array()
	indices.resize(quad_count * 6)
	var col_faces: PackedVector3Array = PackedVector3Array()
	col_faces.resize(quad_count * 6)

	var write_i: int = 0
	for iz in range(TERRAIN_SEG_Z):
		for ix in range(TERRAIN_SEG_X):
			var i00: int = iz * cols + ix
			var i10: int = i00 + 1
			var i01: int = (iz + 1) * cols + ix
			var i11: int = i01 + 1

			# Clockwise winding viewed from +Y looking down (-Y) for Godot front-face rendering
			indices[write_i] = i00
			indices[write_i + 1] = i10
			indices[write_i + 2] = i11
			indices[write_i + 3] = i00
			indices[write_i + 4] = i11
			indices[write_i + 5] = i01

			col_faces[write_i] = verts[i00]
			col_faces[write_i + 1] = verts[i10]
			col_faces[write_i + 2] = verts[i11]
			col_faces[write_i + 3] = verts[i00]
			col_faces[write_i + 4] = verts[i11]
			col_faces[write_i + 5] = verts[i01]
			write_i += 6

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices

	var terrain_mesh: ArrayMesh = ArrayMesh.new()
	terrain_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var terrain_mat: Material = _create_terrain_material()
	terrain_mesh.surface_set_material(0, terrain_mat)

	var terrain_mi: MeshInstance3D = MeshInstance3D.new()
	terrain_mi.name = "TerrainMesh"
	terrain_mi.mesh = terrain_mesh
	terrain_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_level_root.add_child(terrain_mi)
	_estimated_draw_calls += 1

	var terrain_body: StaticBody3D = StaticBody3D.new()
	terrain_body.name = "TerrainCollider"
	terrain_body.collision_layer = GameConstants.LAYER_WORLD_STATIC
	terrain_body.collision_mask = 0
	terrain_body.set_meta("surface_material", GameConstants.SurfaceMaterial.DIRT)

	var col_shape: CollisionShape3D = CollisionShape3D.new()
	var concave: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	concave.set_faces(col_faces)
	col_shape.shape = concave
	terrain_body.add_child(col_shape)
	_level_root.add_child(terrain_body)


func _create_terrain_material() -> Material:
	if ResourceLoader.exists(TERRAIN_SHADER_PATH):
		var sh: Shader = load(TERRAIN_SHADER_PATH) as Shader
		if sh != null:
			var sm: ShaderMaterial = ShaderMaterial.new()
			sm.shader = sh
			# Crucial: push water_level well underground on dry chapters so flat road stays dry!
			sm.set_shader_parameter("water_level", RIVER_WATER_Y if _has_river else -10.0)
			match _biome:
				"monsoon_outpost":
					sm.set_shader_parameter("laterite_color", Color(0.28, 0.14, 0.08))
					sm.set_shader_parameter("grass_color", Color(0.11, 0.20, 0.08))
					sm.set_shader_parameter("road_color", Color(0.27, 0.22, 0.16))
					sm.set_shader_parameter("mud_color", Color(0.12, 0.10, 0.08))
					sm.set_shader_parameter("wetness_boost", 0.42)
				"dipterocarp_jungle":
					sm.set_shader_parameter("laterite_color", Color(0.35, 0.17, 0.09))
					sm.set_shader_parameter("grass_color", Color(0.13, 0.25, 0.08))
					sm.set_shader_parameter("road_color", Color(0.36, 0.28, 0.19))
					sm.set_shader_parameter("mud_color", Color(0.17, 0.14, 0.10))
					sm.set_shader_parameter("wetness_boost", 0.08)
				"town_pagoda":
					sm.set_shader_parameter("laterite_color", Color(0.28, 0.22, 0.16))
					sm.set_shader_parameter("grass_color", Color(0.15, 0.22, 0.10))
					sm.set_shader_parameter("road_color", Color(0.37, 0.34, 0.30))
					sm.set_shader_parameter("mud_color", Color(0.18, 0.16, 0.14))
					sm.set_shader_parameter("wetness_boost", 0.12)
				"river_crossing":
					sm.set_shader_parameter("laterite_color", Color(0.31, 0.16, 0.09))
					sm.set_shader_parameter("grass_color", Color(0.14, 0.25, 0.09))
					sm.set_shader_parameter("road_color", Color(0.34, 0.27, 0.19))
					sm.set_shader_parameter("mud_color", Color(0.14, 0.12, 0.09))
					sm.set_shader_parameter("wetness_boost", 0.28)
				"urban_boulevard":
					sm.set_shader_parameter("laterite_color", Color(0.36, 0.25, 0.15))
					sm.set_shader_parameter("grass_color", Color(0.20, 0.25, 0.11))
					sm.set_shader_parameter("road_color", Color(0.39, 0.37, 0.34))
					sm.set_shader_parameter("mud_color", Color(0.22, 0.20, 0.17))
					sm.set_shader_parameter("wetness_boost", 0.0)
				_:
					sm.set_shader_parameter("wetness_boost", 0.05)
			return sm

	var fallback: StandardMaterial3D = StandardMaterial3D.new()
	fallback.vertex_color_use_as_albedo = true
	fallback.roughness = 0.92
	return fallback


# --- River Water Shader Plane & Unified ArrayMesh Wooden Pontoon Bridge ---

func _build_river_and_bridge() -> void:
	var river_group: Node3D = Node3D.new()
	river_group.name = "RiverAndBridge"
	_level_root.add_child(river_group)

	# 1. Vam Co Dong animated water plane (1 draw call)
	var water_mi: MeshInstance3D = MeshInstance3D.new()
	water_mi.name = "RiverWaterPlane"
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(_terrain_size.x, _river_width + 7.5)
	pm.subdivide_width = 24
	pm.subdivide_depth = 12
	if ResourceLoader.exists(RIVER_SHADER_PATH):
		var r_sh: Shader = load(RIVER_SHADER_PATH) as Shader
		if r_sh != null:
			var r_mat: ShaderMaterial = ShaderMaterial.new()
			r_mat.shader = r_sh
			r_mat.set_shader_parameter("flow_direction", Vector2(1.0, 0.0))
			r_mat.set_shader_parameter("sky_reflect_color", Color(0.82, 0.40, 0.24))
			pm.material = r_mat
	else:
		var w_fb: StandardMaterial3D = StandardMaterial3D.new()
		w_fb.albedo_color = Color(0.12, 0.22, 0.18, 0.90)
		w_fb.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		w_fb.roughness = 0.16
		pm.material = w_fb
	water_mi.mesh = pm
	water_mi.position = Vector3(0.0, RIVER_WATER_Y, _river_z)
	water_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	river_group.add_child(water_mi)
	_estimated_draw_calls += 1

	# 2. Wooden Pontoon Bridge at x = 0 spanning the river (2 draw calls total via 2-surface ArrayMesh!)
	_ensure_bridge_materials()
	var deck_w: float = BRIDGE_HALF_WIDTH * 2.0
	var deck_len: float = _river_width + BRIDGE_OVERLAP * 2.0
	var deck_half_z: float = deck_len * 0.5
	var ramp_drop: float = BRIDGE_DECK_Y + 0.04
	var ramp_pitch: float = atan2(ramp_drop, BRIDGE_RAMP_LEN)
	var ramp_hyp: float = sqrt(BRIDGE_RAMP_LEN * BRIDGE_RAMP_LEN + ramp_drop * ramp_drop)

	var st_planks: SurfaceTool = SurfaceTool.new()
	st_planks.begin(Mesh.PRIMITIVE_TRIANGLES)

	var st_logs: SurfaceTool = SurfaceTool.new()
	st_logs.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Main horizontal deck plank surface (top at y = BRIDGE_DECK_Y)
	_append_box_to_st(st_planks, Vector3(deck_w, 0.22, deck_len), Vector3(0.0, BRIDGE_DECK_Y - 0.11, 0.0), 0.0)

	# Transverse plank relief strips along deck for visual authenticity
	var plank_step: float = 1.15
	var pz_cur: float = -deck_half_z + 0.55
	while pz_cur < deck_half_z - 0.3:
		_append_box_to_st(st_planks, Vector3(deck_w - 0.16, 0.02, 0.88), Vector3(0.0, BRIDGE_DECK_Y + 0.005, pz_cur), 0.0)
		pz_cur += plank_step

	# Smooth sloped north (-Z) and south (+Z) wooden approach ramps
	var ramp_mid_y: float = BRIDGE_DECK_Y - ramp_drop * 0.5 - 0.10
	var ramp_mid_z: float = deck_half_z + BRIDGE_RAMP_LEN * 0.5
	# South ramp (+Z descends as Z increases -> positive X rotation tilts +Z downward!)
	_append_box_to_st(st_planks, Vector3(deck_w, 0.20, ramp_hyp), Vector3(0.0, ramp_mid_y, ramp_mid_z), ramp_pitch)
	# North ramp (-Z descends as Z decreases -> negative X rotation tilts -Z downward!)
	_append_box_to_st(st_planks, Vector3(deck_w, 0.20, ramp_hyp), Vector3(0.0, ramp_mid_y, -ramp_mid_z), -ramp_pitch)

	# Side horizontal wooden guardrails (2 rails per side, chest-low tactical cover)
	var rail_x: float = BRIDGE_HALF_WIDTH - 0.08
	for side_s in [-1.0, 1.0]:
		var sx: float = rail_x * float(side_s)
		_append_box_to_st(st_planks, Vector3(0.14, 0.12, deck_len + 0.4), Vector3(sx, BRIDGE_DECK_Y + 0.42, 0.0), 0.0)
		_append_box_to_st(st_planks, Vector3(0.16, 0.14, deck_len + 0.4), Vector3(sx, BRIDGE_DECK_Y + 0.82, 0.0), 0.0)
		# Low side curb timber along road edge
		_append_box_to_st(st_logs, Vector3(0.24, 0.18, deck_len + BRIDGE_RAMP_LEN * 1.4), Vector3((BRIDGE_HALF_WIDTH - 0.14) * float(side_s), BRIDGE_DECK_Y + 0.06, 0.0), 0.0)

	# Dark wet timber longitudinal stringers underneath deck
	for str_x in [-3.4, 0.0, 3.4]:
		_append_box_to_st(st_logs, Vector3(0.34, 0.28, deck_len + 1.2), Vector3(float(str_x), BRIDGE_DECK_Y - 0.34, 0.0), 0.0)

	# Submerged timber pontoon float logs resting in the water across the span
	var float_count: int = 7
	for fi in range(float_count):
		var frac: float = float(fi) / float(float_count - 1)
		var fz: float = lerpf(-_river_width * 0.44, _river_width * 0.44, frac)
		_append_box_to_st(st_logs, Vector3(deck_w + 1.4, 0.48, 0.72), Vector3(0.0, RIVER_WATER_Y - 0.06, fz), 0.0)

	# Vertical guardrail timber posts along both sides
	var post_count: int = 9
	for pi in range(post_count):
		var pfrac: float = float(pi) / float(post_count - 1)
		var post_z: float = lerpf(-deck_half_z, deck_half_z, pfrac)
		for side_p in [-1.0, 1.0]:
			_append_box_to_st(st_logs, Vector3(0.20, 1.25, 0.20), Vector3(rail_x * float(side_p), BRIDGE_DECK_Y + 0.36, post_z), 0.0)

	var bridge_mesh: ArrayMesh = ArrayMesh.new()
	st_planks.commit(bridge_mesh)
	bridge_mesh.surface_set_material(0, _shared_bridge_plank_mat)
	st_logs.commit(bridge_mesh)
	bridge_mesh.surface_set_material(1, _shared_bridge_log_mat)

	var bridge_mi: MeshInstance3D = MeshInstance3D.new()
	bridge_mi.name = "WoodenPontoonBridgeMesh"
	bridge_mi.mesh = bridge_mesh
	bridge_mi.position = Vector3(0.0, 0.0, _river_z)
	bridge_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	river_group.add_child(bridge_mi)
	_estimated_draw_calls += 2

	# Bridge StaticBody3D (walkable deck + seamless approach ramps + side guardrails)
	var bridge_body: StaticBody3D = StaticBody3D.new()
	bridge_body.name = "WoodenPontoonBridgeCollider"
	bridge_body.position = Vector3(0.0, 0.0, _river_z)
	bridge_body.collision_layer = GameConstants.LAYER_WORLD_STATIC
	bridge_body.collision_mask = 0
	bridge_body.set_meta("surface_material", GameConstants.SurfaceMaterial.WOOD)

	# Deck collider (top surface flush at y = BRIDGE_DECK_Y)
	var deck_col: CollisionShape3D = CollisionShape3D.new()
	var deck_box: BoxShape3D = BoxShape3D.new()
	deck_box.size = Vector3(deck_w, 0.32, deck_len)
	deck_col.shape = deck_box
	deck_col.position = Vector3(0.0, BRIDGE_DECK_Y - 0.16, 0.0)
	bridge_body.add_child(deck_col)

	# South ramp collider (+Z)
	var s_ramp_col: CollisionShape3D = CollisionShape3D.new()
	var s_ramp_box: BoxShape3D = BoxShape3D.new()
	s_ramp_box.size = Vector3(deck_w, 0.28, ramp_hyp + 0.2)
	s_ramp_col.shape = s_ramp_box
	s_ramp_col.position = Vector3(0.0, BRIDGE_DECK_Y - ramp_drop * 0.5 - 0.14, ramp_mid_z)
	s_ramp_col.rotation = Vector3(ramp_pitch, 0.0, 0.0)
	bridge_body.add_child(s_ramp_col)

	# North ramp collider (-Z)
	var n_ramp_col: CollisionShape3D = CollisionShape3D.new()
	var n_ramp_box: BoxShape3D = BoxShape3D.new()
	n_ramp_box.size = Vector3(deck_w, 0.28, ramp_hyp + 0.2)
	n_ramp_col.shape = n_ramp_box
	n_ramp_col.position = Vector3(0.0, BRIDGE_DECK_Y - ramp_drop * 0.5 - 0.14, -ramp_mid_z)
	n_ramp_col.rotation = Vector3(-ramp_pitch, 0.0, 0.0)
	bridge_body.add_child(n_ramp_col)

	# Side guardrail colliders leaving 9.2m clear interior lane for T-54 & M113
	for side_c in [-1.0, 1.0]:
		var rail_col: CollisionShape3D = CollisionShape3D.new()
		var rail_box: BoxShape3D = BoxShape3D.new()
		rail_box.size = Vector3(0.24, 0.90, deck_len)
		rail_col.shape = rail_box
		rail_col.position = Vector3((BRIDGE_HALF_WIDTH - 0.06) * float(side_c), BRIDGE_DECK_Y + 0.45, 0.0)
		bridge_body.add_child(rail_col)

	river_group.add_child(bridge_body)


func _ensure_bridge_materials() -> void:
	if _shared_bridge_plank_mat == null:
		_shared_bridge_plank_mat = StandardMaterial3D.new()
		_shared_bridge_plank_mat.albedo_color = Color(0.38, 0.27, 0.16)
		_shared_bridge_plank_mat.roughness = 0.88
		_shared_bridge_plank_mat.metallic = 0.0
	if _shared_bridge_log_mat == null:
		_shared_bridge_log_mat = StandardMaterial3D.new()
		_shared_bridge_log_mat.albedo_color = Color(0.20, 0.14, 0.09)
		_shared_bridge_log_mat.roughness = 0.78
		_shared_bridge_log_mat.metallic = 0.0


func _append_box_to_st(st: SurfaceTool, size: Vector3, center: Vector3, rot_x: float) -> void:
	var hx: float = size.x * 0.5
	var hy: float = size.y * 0.5
	var hz: float = size.z * 0.5
	var basis: Basis = Basis(Vector3.RIGHT, rot_x) if absf(rot_x) > 0.0001 else Basis.IDENTITY

	# 6 faces with outward normals and clockwise winding when viewed from outside
	var face_defs: Array = [
		# Top (+Y)
		[Vector3.UP, Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz)],
		# Bottom (-Y)
		[Vector3.DOWN, Vector3(-hx, -hy, hz), Vector3(hx, -hy, hz), Vector3(hx, -hy, -hz), Vector3(-hx, -hy, -hz)],
		# Front (+Z)
		[Vector3.BACK, Vector3(-hx, hy, hz), Vector3(hx, hy, hz), Vector3(hx, -hy, hz), Vector3(-hx, -hy, hz)],
		# Back (-Z)
		[Vector3.FORWARD, Vector3(hx, hy, -hz), Vector3(-hx, hy, -hz), Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz)],
		# Right (+X)
		[Vector3.RIGHT, Vector3(hx, hy, hz), Vector3(hx, hy, -hz), Vector3(hx, -hy, -hz), Vector3(hx, -hy, hz)],
		# Left (-X)
		[Vector3.LEFT, Vector3(-hx, hy, -hz), Vector3(-hx, hy, hz), Vector3(-hx, -hy, hz), Vector3(-hx, -hy, -hz)],
	]

	for fd in face_defs:
		var f_arr: Array = fd as Array
		var nrm: Vector3 = (basis * (f_arr[0] as Vector3)).normalized()
		var p0: Vector3 = center + basis * (f_arr[1] as Vector3)
		var p1: Vector3 = center + basis * (f_arr[2] as Vector3)
		var p2: Vector3 = center + basis * (f_arr[3] as Vector3)
		var p3: Vector3 = center + basis * (f_arr[4] as Vector3)

		st.set_normal(nrm)
		st.set_uv(Vector2(0.0, 0.0))
		st.add_vertex(p0)
		st.set_normal(nrm)
		st.set_uv(Vector2(1.0, 0.0))
		st.add_vertex(p1)
		st.set_normal(nrm)
		st.set_uv(Vector2(1.0, 1.0))
		st.add_vertex(p2)

		st.set_normal(nrm)
		st.set_uv(Vector2(0.0, 0.0))
		st.add_vertex(p0)
		st.set_normal(nrm)
		st.set_uv(Vector2(1.0, 1.0))
		st.add_vertex(p2)
		st.set_normal(nrm)
		st.set_uv(Vector2(0.0, 1.0))
		st.add_vertex(p3)


# --- Live Multi-Stage Destructible Props ---

func _build_destructibles(chapter_data: Dictionary, ballistics_ref: ProjectileBallistics) -> void:
	var container: Node3D = Node3D.new()
	container.name = "Destructibles"
	_level_root.add_child(container)

	var dest_list: Variant = chapter_data.get("destructibles", [])
	if not (dest_list is Array):
		return

	var idx: int = 0
	for item in (dest_list as Array):
		if not (item is Dictionary):
			continue
		var d: Dictionary = item as Dictionary
		var pid: String = str(d.get("id", "dest_%d" % idx))
		var ptype: String = str(d.get("type", "sandbag_wall"))
		var pvec: Vector3 = _parse_vec3(d.get("pos", [0.0, 0.0, 0.0]), Vector3.ZERO)
		var rot_y: float = float(d.get("rot_y", 0.0))

		var snapped_y: float = get_terrain_height(pvec.x, pvec.z) + pvec.y
		var prop: DestructibleProp = DestructibleProp.new()
		prop.name = "Destructible_%s" % pid
		prop.position = Vector3(pvec.x, snapped_y, pvec.z)
		prop.rotation_degrees = Vector3(0.0, rot_y, 0.0)
		container.add_child(prop)
		prop.configure_prop(pid, ptype, ballistics_ref)
		_destructibles_by_id[pid] = prop
		_estimated_draw_calls += _estimate_prop_surfaces(ptype)
		idx += 1


func _estimate_prop_surfaces(prop_type: String) -> int:
	match prop_type:
		"sandbag_wall":
			return 3
		"brick_wall":
			return 4
		"bunker_log":
			return 4
		"watchtower":
			return 4
		"fuel_barrel":
			return 3
		"dshk_nest":
			return 4
		"mortar_82mm":
			return 3
		_:
			return 3


# --- Architectural Static Props (MultiMesh Batched Visuals + Walkable Archway Colliders) ---

func _build_static_props(chapter_data: Dictionary) -> void:
	var container: Node3D = Node3D.new()
	container.name = "StaticProps"
	_level_root.add_child(container)

	var props_raw: Variant = chapter_data.get("static_props", [])
	if not (props_raw is Array):
		return

	var grouped_transforms: Dictionary = {} # model_path -> Array[Transform3D]
	var idx: int = 0
	for item in (props_raw as Array):
		if not (item is Dictionary):
			continue
		var d: Dictionary = item as Dictionary
		var model_path: String = str(d.get("model", ""))
		if model_path == "":
			continue
		var pvec: Vector3 = _parse_vec3(d.get("pos", [0.0, 0.0, 0.0]), Vector3.ZERO)
		var rot_y: float = float(d.get("rot_y", 0.0))
		var col_vec: Vector3 = _parse_vec3(d.get("collider", [4.0, 3.0, 4.0]), Vector3(4.0, 3.0, 4.0))

		var snapped_pos: Vector3 = Vector3(pvec.x, get_terrain_height(pvec.x, pvec.z) + pvec.y, pvec.z)
		var xform: Transform3D = Transform3D(Basis(Vector3.UP, deg_to_rad(rot_y)), snapped_pos)

		if not grouped_transforms.has(model_path):
			grouped_transforms[model_path] = []
		(grouped_transforms[model_path] as Array).append(xform)

		# Individual StaticBody3D collider on LAYER_WORLD_STATIC
		var body: StaticBody3D = StaticBody3D.new()
		body.name = "StaticCol_%d" % idx
		body.transform = xform
		body.collision_layer = GameConstants.LAYER_WORLD_STATIC
		body.collision_mask = 0
		body.set_meta("surface_material", _surface_for_model_path(model_path))

		if model_path.ends_with("pagoda_gate.glb"):
			# Walkable 3.2m center archway: two stone side pillars + top lintel beam
			for px in [-2.25, 2.25]:
				var p_col: CollisionShape3D = CollisionShape3D.new()
				var p_box: BoxShape3D = BoxShape3D.new()
				p_box.size = Vector3(1.25, 4.0, 1.25)
				p_col.shape = p_box
				p_col.position = Vector3(float(px), 2.0, 0.0)
				body.add_child(p_col)
			var top_col: CollisionShape3D = CollisionShape3D.new()
			var top_box: BoxShape3D = BoxShape3D.new()
			top_box.size = Vector3(6.2, 1.5, 1.35)
			top_col.shape = top_box
			top_col.position = Vector3(0.0, 4.75, 0.0)
			body.add_child(top_col)
		else:
			var c_shape: CollisionShape3D = CollisionShape3D.new()
			var c_box: BoxShape3D = BoxShape3D.new()
			c_box.size = Vector3(maxf(col_vec.x, 0.4), maxf(col_vec.y, 0.4), maxf(col_vec.z, 0.4))
			c_shape.shape = c_box
			c_shape.position = Vector3(0.0, c_box.size.y * 0.5, 0.0)
			body.add_child(c_shape)

		container.add_child(body)
		idx += 1

	# Emit 1 MultiMeshInstance3D per unique static GLB model (drastically cuts draw calls!)
	for model_path_v in grouped_transforms.keys():
		var mpath: String = str(model_path_v)
		var xforms: Array = grouped_transforms[mpath] as Array
		if xforms.is_empty():
			continue

		var extracted: Dictionary = _extract_mesh_and_local_xform(mpath)
		var mesh_res: Mesh = extracted.get("mesh", null) as Mesh
		var local_xf: Transform3D = extracted.get("local_xform", Transform3D.IDENTITY) as Transform3D
		var multi_node: bool = bool(extracted.get("multi_node", false))

		if mesh_res != null and not multi_node:
			var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
			mmi.name = "StaticBatch_%s" % mpath.get_file().get_basename()
			var mm: MultiMesh = MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh_res
			mm.instance_count = xforms.size()
			for i in range(xforms.size()):
				var xf: Transform3D = (xforms[i] as Transform3D) * local_xf
				mm.set_instance_transform(i, xf)
			mmi.multimesh = mm
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			container.add_child(mmi)
			_estimated_draw_calls += maxi(mesh_res.get_surface_count(), 1)
		elif ResourceLoader.exists(mpath):
			var ps: PackedScene = load(mpath) as PackedScene
			if ps != null:
				for i in range(xforms.size()):
					var inst: Node3D = ps.instantiate() as Node3D
					if inst != null:
						inst.transform = xforms[i] as Transform3D
						container.add_child(inst)
						_estimated_draw_calls += 2


func _surface_for_model_path(model_path: String) -> int:
	var low: String = model_path.to_lower()
	if low.contains("stilt") or low.contains("bunker") or low.contains("watchtower"):
		return GameConstants.SurfaceMaterial.WOOD
	if low.contains("sandbag"):
		return GameConstants.SurfaceMaterial.SANDBAG
	if low.contains("pagoda") or low.contains("brick"):
		return GameConstants.SurfaceMaterial.BRICK
	return GameConstants.SurfaceMaterial.DIRT


# --- Resupply Ammo Crates with Warm-Gold Beacon Strips ---

func _build_ammo_crates(chapter_data: Dictionary) -> void:
	var container: Node3D = Node3D.new()
	container.name = "AmmoCrates"
	_level_root.add_child(container)

	var crates_raw: Variant = chapter_data.get("ammo_crates", [])
	if not (crates_raw is Array):
		return

	if _shared_beacon_mat == null:
		_shared_beacon_mat = StandardMaterial3D.new()
		_shared_beacon_mat.albedo_color = Color(1.0, 0.82, 0.28)
		_shared_beacon_mat.emission_enabled = true
		_shared_beacon_mat.emission = Color(1.0, 0.76, 0.20)
		_shared_beacon_mat.emission_energy_multiplier = 2.4
		_shared_beacon_mat.roughness = 0.35

	var crate_ps: PackedScene = null
	if ResourceLoader.exists(AMMO_CRATE_GLB):
		crate_ps = load(AMMO_CRATE_GLB) as PackedScene

	var beacon_box: BoxMesh = BoxMesh.new()
	beacon_box.size = Vector3(0.84, 0.055, 0.10)

	var idx: int = 0
	for item in (crates_raw as Array):
		var cpos: Vector3 = _parse_vec3(item, Vector3.ZERO)
		var snapped_y: float = get_terrain_height(cpos.x, cpos.z) + cpos.y

		var crate_body: StaticBody3D = StaticBody3D.new()
		crate_body.name = "AmmoCrate_%d" % idx
		crate_body.position = Vector3(cpos.x, snapped_y, cpos.z)
		crate_body.collision_layer = GameConstants.LAYER_WORLD_STATIC
		crate_body.collision_mask = 0
		crate_body.add_to_group("ammo_crate")
		crate_body.set_meta("used", false)
		crate_body.set_meta("crate_index", idx)
		crate_body.set_meta("surface_material", GameConstants.SurfaceMaterial.WOOD)

		var col: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(0.96, 0.52, 0.58)
		col.shape = box
		col.position = Vector3(0.0, 0.26, 0.0)
		crate_body.add_child(col)

		if crate_ps != null:
			var vis: Node3D = crate_ps.instantiate() as Node3D
			if vis != null:
				vis.name = "CrateVisual"
				crate_body.add_child(vis)
				_estimated_draw_calls += 3
		else:
			var fb_mi: MeshInstance3D = MeshInstance3D.new()
			var fb_box: BoxMesh = BoxMesh.new()
			fb_box.size = Vector3(0.92, 0.46, 0.54)
			fb_mi.mesh = fb_box
			fb_mi.position = Vector3(0.0, 0.23, 0.0)
			crate_body.add_child(fb_mi)
			_estimated_draw_calls += 1

		# Subtle glowing warm-gold beacon strip atop crate so player spots ammo resupply immediately
		var beacon_mi: MeshInstance3D = MeshInstance3D.new()
		beacon_mi.name = "BeaconStrip"
		beacon_mi.mesh = beacon_box
		beacon_mi.material_override = _shared_beacon_mat
		beacon_mi.position = Vector3(0.0, 0.51, 0.0)
		beacon_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		crate_body.add_child(beacon_mi)
		_estimated_draw_calls += 1

		container.add_child(crate_body)
		_ammo_crates.append(crate_body)
		idx += 1


# --- MultiMeshInstance3D Tropical Indochina Foliage ---

func _build_foliage(chapter_data: Dictionary, foliage_cfg: Dictionary) -> void:
	var container: Node3D = Node3D.new()
	container.name = "FoliageMultiMeshes"
	_level_root.add_child(container)

	var dip_count: int = maxi(int(foliage_cfg.get("dipterocarp_count", 36)), 0)
	var palm_count: int = maxi(int(foliage_cfg.get("palm_count", 18)), 0)
	var bamboo_count: int = maxi(int(foliage_cfg.get("bamboo_count", 28)), 0)
	var clearing_x: float = maxf(float(foliage_cfg.get("clearing_radius_x", _road_width * 0.85)), _road_width * 0.65)

	var exclusions: Array[Vector3] = _collect_foliage_exclusions(chapter_data)
	var placed_xz: Array[Vector2] = []

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = _chapter_seed

	var species_specs: Array = [
		{"name": "DipterocarpTrees", "glb": TREE_DIPTEROCARP_GLB, "count": dip_count, "min_space": 4.6, "cast_shadow": true},
		{"name": "SugarPalms", "glb": TREE_PALM_GLB, "count": palm_count, "min_space": 3.8, "cast_shadow": true},
		{"name": "BambooClusters", "glb": BAMBOO_CLUSTER_GLB, "count": bamboo_count, "min_space": 3.0, "cast_shadow": false},
	]

	var half_w: float = _terrain_size.x * 0.5
	var half_d: float = _terrain_size.y * 0.5
	var min_x: float = clearing_x
	var max_x: float = half_w - 7.5
	var min_z: float = -half_d + 12.0
	var max_z: float = half_d - 16.0

	for spec_v in species_specs:
		var spec: Dictionary = spec_v as Dictionary
		var target_n: int = int(spec["count"])
		if target_n <= 0:
			continue
		var glb_path: String = str(spec["glb"])
		var min_space: float = float(spec["min_space"])
		var min_space_sq: float = min_space * min_space
		var cast_sh: bool = bool(spec["cast_shadow"])

		var extracted: Dictionary = _extract_mesh_and_local_xform(glb_path)
		var mesh_res: Mesh = extracted.get("mesh", null) as Mesh
		var local_xf: Transform3D = extracted.get("local_xform", Transform3D.IDENTITY) as Transform3D
		if mesh_res == null:
			continue

		var xforms: Array[Transform3D] = []
		var attempts: int = 0
		var max_attempts: int = target_n * 18

		while xforms.size() < target_n and attempts < max_attempts:
			attempts += 1
			var side: float = -1.0 if rng.randf() < 0.5 else 1.0
			# Frame the combat corridor richly (~70% in near-mid visual zone, ~30% in deep outer jungle)
			var band_max: float = minf(min_x + 42.0, max_x)
			var abs_x: float = rng.randf_range(min_x, band_max) if rng.randf() < 0.72 else rng.randf_range(band_max, max_x)
			var tx: float = side * abs_x
			var tz: float = rng.randf_range(min_z, max_z)

			if _has_river and absf(tz - _river_z) < (_river_width * 0.5 + 3.4):
				continue

			var blocked: bool = false
			for ex in exclusions:
				var edx: float = tx - ex.x
				var edz: float = tz - ex.y
				if edx * edx + edz * edz < ex.z * ex.z:
					blocked = true
					break
			if blocked:
				continue

			for pt in placed_xz:
				var pdx: float = tx - pt.x
				var pdz: float = tz - pt.y
				if pdx * pdx + pdz * pdz < min_space_sq:
					blocked = true
					break
			if blocked:
				continue

			var ty: float = _get_raw_terrain_height(tx, tz) - 0.16
			var sc: float = rng.randf_range(0.85, 1.35)
			var ry: float = rng.randf_range(0.0, TAU)
			var b: Basis = Basis(Vector3.UP, ry).scaled(Vector3(sc, sc, sc))
			var world_xf: Transform3D = Transform3D(b, Vector3(tx, ty, tz)) * local_xf
			xforms.append(world_xf)
			placed_xz.append(Vector2(tx, tz))

		if xforms.is_empty():
			continue

		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = str(spec["name"])
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh_res
		mm.instance_count = xforms.size()
		for i in range(xforms.size()):
			mm.set_instance_transform(i, xforms[i])
		mmi.multimesh = mm
		mmi.cast_shadow = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			if cast_sh
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
		container.add_child(mmi)
		_estimated_draw_calls += maxi(mesh_res.get_surface_count(), 1)


func _collect_foliage_exclusions(chapter_data: Dictionary) -> Array[Vector3]:
	var out: Array[Vector3] = []

	var ps: Vector3 = _parse_vec3(chapter_data.get("player_spawn", [0.0, 0.0, 48.0]), Vector3(0.0, 0.0, 48.0))
	out.append(Vector3(ps.x, ps.z, 7.5))

	var sq: Variant = chapter_data.get("squad_spawns", [])
	if sq is Array:
		for item in (sq as Array):
			var sv: Vector3 = _parse_vec3(item, Vector3.ZERO)
			out.append(Vector3(sv.x, sv.z, 4.5))

	var dests: Variant = chapter_data.get("destructibles", [])
	if dests is Array:
		for item in (dests as Array):
			if item is Dictionary:
				var pv: Vector3 = _parse_vec3((item as Dictionary).get("pos", [0.0, 0.0, 0.0]), Vector3.ZERO)
				out.append(Vector3(pv.x, pv.z, 5.2))

	var sprops: Variant = chapter_data.get("static_props", [])
	if sprops is Array:
		for item in (sprops as Array):
			if item is Dictionary:
				var sv: Vector3 = _parse_vec3((item as Dictionary).get("pos", [0.0, 0.0, 0.0]), Vector3.ZERO)
				out.append(Vector3(sv.x, sv.z, 6.8))

	var crates: Variant = chapter_data.get("ammo_crates", [])
	if crates is Array:
		for item in (crates as Array):
			var cv: Vector3 = _parse_vec3(item, Vector3.ZERO)
			out.append(Vector3(cv.x, cv.z, 3.5))

	var vehs: Variant = chapter_data.get("vehicles", [])
	if vehs is Array:
		for item in (vehs as Array):
			if item is Dictionary:
				var vd: Dictionary = item as Dictionary
				var vp: Vector3 = _parse_vec3(vd.get("pos", [0.0, 0.0, 0.0]), Vector3.ZERO)
				out.append(Vector3(vp.x, vp.z, 6.5))
				var wps: Variant = vd.get("waypoints", [])
				if wps is Array:
					for wp in (wps as Array):
						var wv: Vector3 = _parse_vec3(wp, Vector3.ZERO)
						out.append(Vector3(wv.x, wv.z, 6.0))

	var objs: Variant = chapter_data.get("objectives", [])
	if objs is Array:
		for item in (objs as Array):
			if item is Dictionary:
				var od: Dictionary = item as Dictionary
				var tp: Vector3 = _parse_vec3(od.get("target_pos", [0.0, 0.0, 0.0]), Vector3.ZERO)
				out.append(Vector3(tp.x, tp.z, 7.5))
				var en_list: Variant = od.get("enemies", [])
				if en_list is Array:
					for en in (en_list as Array):
						if en is Dictionary:
							var ep: Vector3 = _parse_vec3((en as Dictionary).get("pos", [0.0, 0.0, 0.0]), Vector3.ZERO)
							out.append(Vector3(ep.x, ep.z, 3.5))

	return out


# --- Invisible Perimeter Boundary Walls ---

func _build_boundary_walls() -> void:
	var wall_body: StaticBody3D = StaticBody3D.new()
	wall_body.name = "MapBoundaryWalls"
	wall_body.collision_layer = GameConstants.LAYER_WORLD_STATIC
	wall_body.collision_mask = 0

	var half_w: float = _terrain_size.x * 0.5 - 4.0
	var half_d: float = _terrain_size.y * 0.5 - 4.0
	var wall_h: float = 24.0
	var wall_t: float = 4.0

	var defs: Array = [
		[Vector3(wall_t, wall_h, half_d * 2.0 + wall_t), Vector3(-half_w - wall_t * 0.5, wall_h * 0.5 - 2.0, 0.0)],
		[Vector3(wall_t, wall_h, half_d * 2.0 + wall_t), Vector3(half_w + wall_t * 0.5, wall_h * 0.5 - 2.0, 0.0)],
		[Vector3(half_w * 2.0 + wall_t, wall_h, wall_t), Vector3(0.0, wall_h * 0.5 - 2.0, -half_d - wall_t * 0.5)],
		[Vector3(half_w * 2.0 + wall_t, wall_h, wall_t), Vector3(0.0, wall_h * 0.5 - 2.0, half_d + wall_t * 0.5)],
	]

	for i in range(defs.size()):
		var entry: Array = defs[i] as Array
		var col: CollisionShape3D = CollisionShape3D.new()
		col.name = "Boundary_%d" % i
		var box: BoxShape3D = BoxShape3D.new()
		box.size = entry[0] as Vector3
		col.shape = box
		col.position = entry[1] as Vector3
		wall_body.add_child(col)

	_level_root.add_child(wall_body)


# --- GLB Mesh Extraction & Helpers ---

func _extract_mesh_and_local_xform(glb_path: String) -> Dictionary:
	if _mesh_extract_cache.has(glb_path):
		return _mesh_extract_cache[glb_path] as Dictionary

	var result: Dictionary = {"mesh": null, "local_xform": Transform3D.IDENTITY, "multi_node": false}
	if glb_path == "" or not ResourceLoader.exists(glb_path):
		_mesh_extract_cache[glb_path] = result
		return result

	var ps: PackedScene = load(glb_path) as PackedScene
	if ps == null:
		_mesh_extract_cache[glb_path] = result
		return result

	var inst: Node = ps.instantiate()
	if inst == null:
		_mesh_extract_cache[glb_path] = result
		return result

	var found_list: Array = []
	_collect_mesh_nodes_recursive(inst, Transform3D.IDENTITY, found_list)

	if found_list.size() >= 1:
		var first_d: Dictionary = found_list[0] as Dictionary
		var mi: MeshInstance3D = first_d["node"] as MeshInstance3D
		var mesh_copy: Mesh = mi.mesh
		if mesh_copy != null:
			# Preserve any per-surface material overrides cleanly without mutating shared imported resource
			var has_override: bool = false
			for s in range(mesh_copy.get_surface_count()):
				if mi.get_surface_override_material(s) != null:
					has_override = true
					break
			if has_override:
				var dup_mesh: Mesh = mesh_copy.duplicate() as Mesh
				if dup_mesh != null:
					for s in range(dup_mesh.get_surface_count()):
						var ov: Material = mi.get_surface_override_material(s)
						if ov != null:
							dup_mesh.surface_set_material(s, ov)
					mesh_copy = dup_mesh
			result["mesh"] = mesh_copy
			result["local_xform"] = first_d["xform"] as Transform3D
			result["multi_node"] = found_list.size() > 1

	# Free detached temp scene immediately to leave zero orphan nodes
	inst.free()
	_mesh_extract_cache[glb_path] = result
	return result


func _collect_mesh_nodes_recursive(node: Node, parent_xf: Transform3D, out_list: Array) -> void:
	var cur_xf: Transform3D = parent_xf
	if node is Node3D:
		cur_xf = parent_xf * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			out_list.append({"node": mi, "xform": cur_xf})
	for child in node.get_children():
		_collect_mesh_nodes_recursive(child, cur_xf, out_list)


func _resolve_vehicles_spec(chapter_data: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var veh_raw: Variant = chapter_data.get("vehicles", [])
	if not (veh_raw is Array):
		return out

	for item in (veh_raw as Array):
		if not (item is Dictionary):
			continue
		var vd: Dictionary = (item as Dictionary).duplicate(true)
		var vp: Vector3 = _parse_vec3(vd.get("pos", [0.0, 0.0, 0.0]), Vector3.ZERO)
		var snapped_y: float = get_terrain_height(vp.x, vp.z) + vp.y + 0.12
		vd["pos"] = [vp.x, snapped_y, vp.z]

		var snapped_wps: Array = []
		var wps_raw: Variant = vd.get("waypoints", [])
		if wps_raw is Array:
			for wp in (wps_raw as Array):
				var wv: Vector3 = _parse_vec3(wp, Vector3.ZERO)
				snapped_wps.append([wv.x, get_terrain_height(wv.x, wv.z) + wv.y, wv.z])
		vd["waypoints"] = snapped_wps
		out.append(vd)

	return out


func _parse_vec3(val: Variant, fallback: Vector3) -> Vector3:
	if val is Vector3:
		return val as Vector3
	if val is Array:
		var a: Array = val as Array
		if a.size() >= 3:
			return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return fallback


func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	if is_equal_approx(edge0, edge1):
		return 0.0 if x < edge0 else 1.0
	var t: float = clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
