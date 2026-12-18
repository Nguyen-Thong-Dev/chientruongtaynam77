class_name LevelBuilder
extends Node3D

# Photorealistic AAA v2.0 Procedural 3D Campaign Level Builder for 'Chien Truong Tay Nam 77-79'
# Strict mobile draw-call budget (< 120 draw calls across the entire 180m x 220m battlefield):
# - Single-draw-call 68x84 procedural ArrayMesh terrain with real Poly Haven PBR splat & dug trenches
# - Single-draw-call 360-degree distant Horizon Mountain Ring (Nui Ba Den / That Son / Phnom Penh)
# - Optional Vam Co Dong river water shader plane + PBR wooden pontoon bridge
# - Live multi-stage DestructibleProp instances snapped to terrain
# - MultiMeshInstance3D batched architectural static props + walkable Pagoda Gate archways
# - Shadow-free Ammo Crates with warm-gold beacons in group "ammo_crate"
# - MultiMeshInstance3D alpha-cutout tropical foliage + dense passable fern/grass undergrowth
# - MultiMeshInstance3D tactical clutter (cliff boulders, barbed wire, artillery craters)
# - Batched zero-draw-call solid prop colliders (WOOD/ROCK/METAL) + FOLIAGE canopy hit volumes
# - O(1) undergrowth stealth spatial grid & tactical cover graph for autonomous squad/enemy AI
# - Single-draw-call atmospheric weather GPUParticles3D (monsoon rain / sunlit dust / rising embers)
# - Invisible map perimeter boundary walls

const TERRAIN_SEG_X: int = 68
const TERRAIN_SEG_Z: int = 84
const TERRAIN_LARGE_SEG_X: int = 72
const TERRAIN_LARGE_SEG_Z: int = 136

const CH01_NUI_BA_DEN_AZIMUTH_RAD: float = 2.155
const STAGE_B_RING_RADIUS_M: float = 510.0
const STAGE_B_PEAK_ELEV_DEG: float = 3.2
const STAGE_B_PEAK_ELEV_MAX_DEG: float = 3.6
const STAGE_B_LARGE_CORRIDOR_Z_M: float = 260.0
const COVER_MAX_NODES_LARGE: int = 560

const RIVER_WATER_Y: float = -0.35
const RIVER_BED_DEPTH: float = -1.75
const BRIDGE_DECK_Y: float = 0.18
const BRIDGE_HALF_WIDTH: float = 4.8
const BRIDGE_OVERLAP: float = 1.6
const BRIDGE_RAMP_LEN: float = 3.2

const TRENCH_FLOOR_DEPTH: float = -0.68
const TRENCH_BERM_HEIGHT: float = 0.30

const FOLIAGE_GRID_CELL_SIZE: float = 6.0
const FOLIAGE_MIN_COVER_RADIUS: float = 1.6
const COVER_MIN_SPACING: float = 3.5
const COVER_OPPOSITE_MIN_SPACING: float = 1.75
const COVER_ORTHO_MIN_SPACING: float = 1.32
const COVER_MAX_NODES: int = 360
const TRENCH_COVER_STEP: float = 7.0

const RANGE_HINGE_Y: float = 0.42
const RANGE_TORSO_LOCAL_OFFSET: Vector3 = Vector3(0.0, 0.56, 0.0)
const RANGE_HEAD_LOCAL_OFFSET: Vector3 = Vector3(0.0, 1.18, 0.0)
const RANGE_HIT_TILT_DEG: float = -58.0
const RANGE_DEFAULT_LANE_MIN_X: float = 9.5
const RANGE_DEFAULT_LANE_MAX_X: float = 20.5
const RANGE_DEFAULT_LANE_MIN_Z: float = -36.0
const RANGE_DEFAULT_LANE_MAX_Z: float = 48.0

const TERRAIN_SHADER_PATH: String = "res://assets/shaders/terrain_splat.gdshader"
const RIVER_SHADER_PATH: String = "res://assets/shaders/river_water.gdshader"
const PBR_TEX_DIR: String = "res://assets/textures/pbr/"
const HD_PACK_PREFIX: String = "res://assets/packs/pack_hd_textures/"
const TERRAIN_PBR_BINDINGS: Dictionary = {
	"red_dirt_albedo": "red_dirt_albedo.png",
	"red_dirt_normal": "red_dirt_normal.png",
	"red_dirt_rough": "red_dirt_rough.png",
	"jungle_grass_albedo": "jungle_grass_albedo.png",
	"jungle_grass_normal": "jungle_grass_normal.png",
	"jungle_grass_rough": "jungle_grass_rough.png",
	"mud_road_albedo": "mud_road_albedo.png",
	"mud_road_normal": "mud_road_normal.png",
	"mud_road_rough": "mud_road_rough.png",
	"river_mud_albedo": "river_mud_albedo.png",
	"river_mud_normal": "river_mud_normal.png",
	"river_mud_rough": "river_mud_rough.png",
}

const AMMO_CRATE_GLB: String = "res://assets/models/env/crate_ammo.glb"
const TREE_DIPTEROCARP_GLB: String = "res://assets/models/env/tree_dipterocarp.glb"
const TREE_PALM_GLB: String = "res://assets/models/env/tree_palm.glb"
const BAMBOO_CLUSTER_GLB: String = "res://assets/models/env/bamboo_cluster.glb"
const FERN_GRASS_GLB: String = "res://assets/models/env/fern_grass_clump.glb"
const BOULDER_CLIFF_GLB: String = "res://assets/models/env/boulder_cliff.glb"
const BARBED_WIRE_GLB: String = "res://assets/models/env/barbed_wire.glb"
const ARTILLERY_CRATER_GLB: String = "res://assets/models/env/artillery_crater.glb"

var _terrain_size: Vector2 = Vector2(180.0, 220.0)
var _terrain_center_z: float = 0.0
var _terrain_min_z: float = -110.0
var _terrain_max_z: float = 110.0
var _is_large_corridor: bool = false
var _chapter_id: String = ""
var _height_amp: float = 3.5
var _has_river: bool = false
var _river_z: float = 0.0
var _river_width: float = 0.0
var _road_width: float = 14.0
var _biome: String = "dipterocarp_jungle"
var _chapter_seed: int = 1977

# Stage B Terrain Spline, Copernicus DEM, Horizon Landmark, Occluders & Sector Visibility
var _road_spline_pts: Array[Vector2] = []
var _has_dem_grid: bool = false
var _dem_cols: int = 0
var _dem_rows: int = 0
var _dem_min_x: float = -120.0
var _dem_max_x: float = 120.0
var _dem_min_z: float = -490.0
var _dem_max_z: float = 130.0
var _dem_heights: PackedFloat32Array = PackedFloat32Array()
var _horizon_custom_landmark: bool = false
var _horizon_azimuth_rad: float = 0.30
var _horizon_ring_radius_m: float = 214.0
var _horizon_peak_elev_deg: float = 10.0
var _horizon_flatten_nw: bool = false
var _horizon_center_z: float = 0.0
var _occluder_nodes: Array[OccluderInstance3D] = []
var _sectors_meta: Array[Dictionary] = []
var _sector_visual_groups: Dictionary = {}
var _shared_draw_calls: int = 0
var _active_sector_vis_index: int = 0
var _weather_particles: GPUParticles3D = null
var _weather_intensity: float = 1.0
var _crater_mud_mat: StandardMaterial3D = null

var _flat_pockets: Array[Vector3] = []
var _trench_segments: Array[Dictionary] = []
var _level_root: Node3D = null
var _destructibles_by_id: Dictionary = {}
var _ammo_crates: Array[Node3D] = []
var _estimated_draw_calls: int = 0

var _solid_prop_colliders_root: Node3D = null
var _wood_prop_body: StaticBody3D = null
var _rock_prop_body: StaticBody3D = null
var _metal_prop_body: StaticBody3D = null
var _canopy_foliage_body: StaticBody3D = null
var _shared_collision_shapes: Dictionary = {}

var _foliage_grid: Dictionary = {}
var _foliage_cluster_count: int = 0

var _cover_nodes: Array[Dictionary] = []
var _next_cover_id: int = 1
var _cover_candidates_fort: Array[Dictionary] = []
var _cover_candidates_interior: Array[Dictionary] = []
var _cover_candidates_static: Array[Dictionary] = []
var _cover_candidates_boulders: Array[Dictionary] = []
var _cover_candidates_trees: Array[Dictionary] = []
var _barbed_wire_exclusions: Array[Vector3] = []

var _mesh_extract_cache: Dictionary = {}
var _pbr_tex_cache: Dictionary = {}
var _pbr_resolved_paths: Dictionary = {}
var _terrain_shader_mat: ShaderMaterial = null
var _active_hd_texture_count: int = 0
var _shared_beacon_mat: StandardMaterial3D = null
var _shared_bridge_plank_mat: StandardMaterial3D = null
var _shared_bridge_log_mat: StandardMaterial3D = null
var _shared_enterable_mat: StandardMaterial3D = null
var _soft_particle_tex: GradientTexture2D = null
var _cached_eb: Node = null
var _cached_audio: Node = null
var _signals_connected: bool = false

# Modular Enterable Indochina Architecture Kit (v3.9.0)
var _enterable_structures: Array[Dictionary] = []

# Live MilSim Firing Range & 5-Weapon Swap Rack (ch00_thao_truong)
var _has_firing_range_lane: bool = false
var _range_lane_min_x: float = 0.0
var _range_lane_max_x: float = 0.0
var _range_lane_min_z: float = 0.0
var _range_lane_max_z: float = 0.0
var _has_weapon_rack: bool = false
var _weapon_rack_pos: Vector3 = Vector3.ZERO
var _weapon_rack_node: Node3D = null
var _range_available_weapons: Array[String] = []
var _range_target_nodes: Array[Node3D] = []
var _range_target_states: Array[Dictionary] = []
var _range_elapsed: float = 0.0
var _range_post_mm: MultiMesh = null
var _range_torso_mm: MultiMesh = null
var _range_head_mm: MultiMesh = null
var _range_steel_mat: StandardMaterial3D = null
var _range_head_mat: StandardMaterial3D = null
var _range_wood_mat: StandardMaterial3D = null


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


func _connect_event_bus() -> void:
	if _signals_connected:
		return
	var eb: Node = _eb()
	if eb == null:
		return
	if eb.has_signal("destructible_breached") and not eb.is_connected("destructible_breached", _on_destructible_breached):
		eb.connect("destructible_breached", _on_destructible_breached)
	if eb.has_signal("dlc_hd_textures_toggled") and not eb.is_connected("dlc_hd_textures_toggled", _on_dlc_hd_textures_toggled):
		eb.connect("dlc_hd_textures_toggled", _on_dlc_hd_textures_toggled)
	if eb.has_signal("dlc_pack_installed") and not eb.is_connected("dlc_pack_installed", _on_dlc_pack_installed):
		eb.connect("dlc_pack_installed", _on_dlc_pack_installed)
	if eb.has_signal("dlc_pack_deleted") and not eb.is_connected("dlc_pack_deleted", _on_dlc_pack_deleted):
		eb.connect("dlc_pack_deleted", _on_dlc_pack_deleted)
	_signals_connected = true


func _disconnect_event_bus() -> void:
	if not _signals_connected:
		return
	var eb: Node = _eb()
	if eb != null and is_instance_valid(eb):
		if eb.has_signal("destructible_breached") and eb.is_connected("destructible_breached", _on_destructible_breached):
			eb.disconnect("destructible_breached", _on_destructible_breached)
		if eb.has_signal("dlc_hd_textures_toggled") and eb.is_connected("dlc_hd_textures_toggled", _on_dlc_hd_textures_toggled):
			eb.disconnect("dlc_hd_textures_toggled", _on_dlc_hd_textures_toggled)
		if eb.has_signal("dlc_pack_installed") and eb.is_connected("dlc_pack_installed", _on_dlc_pack_installed):
			eb.disconnect("dlc_pack_installed", _on_dlc_pack_installed)
		if eb.has_signal("dlc_pack_deleted") and eb.is_connected("dlc_pack_deleted", _on_dlc_pack_deleted):
			eb.disconnect("dlc_pack_deleted", _on_dlc_pack_deleted)
	_signals_connected = false


func _on_dlc_hd_textures_toggled(_enabled: bool) -> void:
	reload_hd_textures()


func _on_dlc_pack_installed(pack_id: String) -> void:
	if pack_id == GameConstants.DLC_PACK_HD_TEXTURES:
		reload_hd_textures()


func _on_dlc_pack_deleted(pack_id: String, _freed_bytes: int) -> void:
	if pack_id == GameConstants.DLC_PACK_HD_TEXTURES:
		reload_hd_textures()


func _on_destructible_breached(_prop_id: String, prop_type: String, world_pos: Vector3) -> void:
	var rad: float = 3.2 if prop_type.strip_edges().to_lower() == "bunker_log" else 2.6
	invalidate_cover_near(world_pos, rad)


func _ready() -> void:
	if not is_in_group("level_builder"):
		add_to_group("level_builder")
	_connect_event_bus()
	set_process(not _range_target_states.is_empty())


func _exit_tree() -> void:
	_disconnect_event_bus()
	clear_level()
	_cached_eb = null
	_cached_audio = null


func _process(delta: float) -> void:
	if _range_target_states.is_empty():
		return
	_range_elapsed += delta
	var dt: float = minf(delta, 0.05)

	for st_v in _range_target_states:
		var st: Dictionary = st_v as Dictionary
		var needs_mm_sync: bool = false

		if bool(st.get("is_moving", false)):
			var base_x: float = float(st.get("base_x", 0.0))
			var base_z: float = float(st.get("base_z", 0.0))
			var y_off: float = float(st.get("y_offset", 0.0))
			var span_x: float = float(st.get("patrol_span_x", 0.0))
			var spd: float = float(st.get("speed", 0.0))
			var cur_x: float = base_x + sin(_range_elapsed * spd) * span_x
			var cur_y: float = get_terrain_height(cur_x, base_z) + y_off
			var root_n: Node3D = st.get("node", null) as Node3D
			if is_instance_valid(root_n):
				root_n.position = Vector3(cur_x, cur_y, base_z)
			needs_mm_sync = true

		var angle: float = float(st.get("tilt_angle", 0.0))
		var vel: float = float(st.get("tilt_vel", 0.0))
		if absf(angle) > 0.05 or absf(vel) > 0.05:
			var spring_k: float = 28.0
			var damping: float = 7.8
			var accel: float = -spring_k * angle - damping * vel
			vel += accel * dt
			angle = clampf(angle + vel * dt, -72.0, 12.0)
			if absf(angle) < 0.08 and absf(vel) < 0.4:
				angle = 0.0
				vel = 0.0
			st["tilt_angle"] = angle
			st["tilt_vel"] = vel
			_apply_range_target_tilt(st, angle)
			needs_mm_sync = true

		if needs_mm_sync:
			_sync_range_target_multimesh_entry(st)


func build_level(chapter_data: Dictionary, ballistics_ref: ProjectileBallistics = null) -> Dictionary:
	return build_chapter(chapter_data, ballistics_ref)


func build_chapter(chapter_data: Dictionary, ballistics_ref: ProjectileBallistics = null) -> Dictionary:
	clear_level()
	_estimated_draw_calls = 0
	_shared_draw_calls = 0
	_chapter_id = str(chapter_data.get("chapter_id", "")).strip_edges()

	# 1. Parse terrain parameters, sectors, S-Curve road spline, optional DEM & horizon landmark
	var terrain_cfg: Dictionary = {}
	if chapter_data.has("terrain") and chapter_data["terrain"] is Dictionary:
		terrain_cfg = chapter_data["terrain"]

	var size_arr: Variant = terrain_cfg.get("size", [180.0, 220.0])
	if size_arr is Array and (size_arr as Array).size() >= 2:
		var sa: Array = size_arr as Array
		_terrain_size = Vector2(maxf(float(sa[0]), 60.0), maxf(float(sa[1]), 60.0))
	else:
		_terrain_size = Vector2(180.0, 220.0)

	_init_sectors_meta(chapter_data)
	_is_large_corridor = (_terrain_size.y > STAGE_B_LARGE_CORRIDOR_Z_M) or (_sectors_meta.size() >= 2)
	_terrain_center_z = _resolve_terrain_center_z(terrain_cfg)
	_terrain_min_z = _terrain_center_z - _terrain_size.y * 0.5
	_terrain_max_z = _terrain_center_z + _terrain_size.y * 0.5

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

	_init_road_spline(terrain_cfg)
	_init_dem_grid(terrain_cfg)
	_init_horizon_landmark(terrain_cfg)
	_init_firing_range_lane(chapter_data)
	_collect_flat_pockets(chapter_data)
	_init_combat_trenches(terrain_cfg)

	# 2. Root container for instant clean teardown on chapter switches (0 ObjectDB leaks)
	_level_root = Node3D.new()
	_level_root.name = "LevelRoot_%s" % str(chapter_data.get("chapter_id", "chapter"))
	add_child(_level_root)

	# 2b. Grouped zero-draw-call solid prop & leaf-canopy collider bodies
	_init_solid_prop_colliders()

	# 3. Build procedural PBR terrain mesh with trenches/DEM/S-Curve + ConcavePolygonShape3D collider
	_build_terrain()

	# 4. Build single-draw-call 360-degree distant Horizon Mountain Ring
	_build_horizon_mountains()

	# 4b. Build Stage B OccluderInstance3D sightline blockers (0 Draw Calls)
	_build_occluders(chapter_data)

	# 5. Build river water plane & PBR wooden pontoon bridge if chapter has a river
	if _has_river:
		_build_river_and_bridge()

	# 6. Build live DestructibleProp instances snapped to terrain
	_build_destructibles(chapter_data, ballistics_ref)

	# 7. Build architectural static props (MultiMesh batched visuals + StaticBody3D colliders)
	_build_static_props(chapter_data)

	# 7b. Build Modular Enterable Indochina Architecture Kit (walkable interiors + firing windows)
	_build_enterable_structures(chapter_data)

	# 8. Build shadow-free resupply Ammo Crates with warm-gold beacon strips
	_build_ammo_crates(chapter_data)

	# 8b. Build live MilSim Firing Range & 5-Weapon Swap Rack if configured (ch00_thao_truong)
	_build_firing_range(chapter_data)

	# 9. Build MultiMesh alpha-cutout tropical foliage + dense fern/grass undergrowth
	var exclusions: Array[Vector3] = _collect_foliage_exclusions(chapter_data)
	_build_foliage(foliage_cfg, exclusions)

	# 10. Build MultiMesh tactical battlefield clutter (boulders, barbed wire, artillery craters)
	_build_battlefield_clutter(exclusions)

	# 10b. Build tactical cover anchor graph for autonomous squad & fair enemy AI
	_build_tactical_cover_graph()

	# 11. Build single-draw-call atmospheric weather GPUParticles3D
	_build_weather_atmosphere()

	# 12. Build invisible perimeter walls so player/squad/vehicles cannot leave the map
	_build_boundary_walls()

	# 12b. Apply initial sector visibility window (Sector 0) on multi-sector Stage B chapters
	if _sectors_meta.size() >= 2:
		set_active_sector_visibility(0)

	# 13. Resolve snapped player spawn, squad spawns, and vehicles specification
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
		"weapon_rack_pos": _weapon_rack_pos,
		"range_targets": get_range_targets(),
		"enterable_structures": get_enterable_structures(),
		"player_spawn": player_spawn_vec,
		"squad_spawns": squad_spawn_vecs,
		"vehicles_spec": vehicles_spec,
		"cover_nodes": _cover_nodes,
		"solid_collider_count": get_solid_collider_count(),
		"foliage_cluster_count": _foliage_cluster_count,
		"occluder_count": get_occluder_count(),
		"has_dem_grid": has_dem_grid(),
		"horizon_landmark": get_horizon_landmark_info(),
	}


func clear_level() -> void:
	for st_v in _range_target_states:
		var st: Dictionary = st_v as Dictionary
		var dmg_v: Variant = st.get("damageable", null)
		var cb_v: Variant = st.get("damaged_cb", Callable())
		if dmg_v is DamageableComponent and is_instance_valid(dmg_v):
			var dmg_c: DamageableComponent = dmg_v as DamageableComponent
			if cb_v is Callable and dmg_c.damaged.is_connected(cb_v as Callable):
				dmg_c.damaged.disconnect(cb_v as Callable)
	_range_target_states.clear()
	_range_target_nodes.clear()
	_range_available_weapons.clear()
	_has_firing_range_lane = false
	_range_lane_min_x = 0.0
	_range_lane_max_x = 0.0
	_range_lane_min_z = 0.0
	_range_lane_max_z = 0.0
	_has_weapon_rack = false
	_weapon_rack_pos = Vector3.ZERO
	_weapon_rack_node = null
	_range_elapsed = 0.0
	_range_post_mm = null
	_range_torso_mm = null
	_range_head_mm = null
	_range_steel_mat = null
	_range_head_mat = null
	_range_wood_mat = null
	set_process(false)

	if is_instance_valid(_level_root):
		if _level_root.get_parent() == self:
			remove_child(_level_root)
		_level_root.queue_free()
		_level_root = null
	_solid_prop_colliders_root = null
	_wood_prop_body = null
	_rock_prop_body = null
	_metal_prop_body = null
	_canopy_foliage_body = null
	_shared_collision_shapes.clear()
	_foliage_grid.clear()
	_foliage_cluster_count = 0
	_cover_nodes.clear()
	_next_cover_id = 1
	_cover_candidates_fort.clear()
	_cover_candidates_interior.clear()
	_cover_candidates_static.clear()
	_cover_candidates_boulders.clear()
	_cover_candidates_trees.clear()
	_barbed_wire_exclusions.clear()
	_enterable_structures.clear()
	_destructibles_by_id.clear()
	_ammo_crates.clear()
	_flat_pockets.clear()
	_trench_segments.clear()
	_mesh_extract_cache.clear()
	_pbr_tex_cache.clear()
	_pbr_resolved_paths.clear()
	_terrain_shader_mat = null
	_active_hd_texture_count = 0
	_shared_beacon_mat = null
	_shared_bridge_plank_mat = null
	_shared_bridge_log_mat = null
	_shared_enterable_mat = null
	_soft_particle_tex = null
	_has_river = false
	_river_width = 0.0
	_estimated_draw_calls = 0
	_shared_draw_calls = 0
	_chapter_id = ""
	_terrain_center_z = 0.0
	_terrain_min_z = -110.0
	_terrain_max_z = 110.0
	_is_large_corridor = false
	_road_spline_pts.clear()
	_has_dem_grid = false
	_dem_cols = 0
	_dem_rows = 0
	_dem_heights = PackedFloat32Array()
	_horizon_custom_landmark = false
	_horizon_azimuth_rad = 0.30
	_horizon_ring_radius_m = 214.0
	_horizon_peak_elev_deg = 10.0
	_horizon_flatten_nw = false
	_horizon_center_z = 0.0
	_occluder_nodes.clear()
	_sectors_meta.clear()
	_sector_visual_groups.clear()
	_active_sector_vis_index = 0
	_weather_particles = null
	_weather_intensity = 1.0
	_crater_mud_mat = null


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


func get_horizon_landmark_info() -> Dictionary:
	return {
		"chapter_id": _chapter_id,
		"azimuth_rad": _horizon_azimuth_rad,
		"azimuth_deg": rad_to_deg(_horizon_azimuth_rad),
		"ring_radius_m": _horizon_ring_radius_m,
		"peak_elev_deg": _horizon_peak_elev_deg,
		"flatten_north_west": _horizon_flatten_nw,
		"center_z": _horizon_center_z,
		"godot_dir": Vector3(sin(_horizon_azimuth_rad), 0.0, -cos(_horizon_azimuth_rad)),
	}


func get_occluder_count() -> int:
	var cnt: int = 0
	for occ in _occluder_nodes:
		if is_instance_valid(occ):
			cnt += 1
	return cnt


func has_dem_grid() -> bool:
	return _has_dem_grid and _dem_cols >= 2 and _dem_rows >= 2 and not _dem_heights.is_empty()


func get_active_sector_visibility_index() -> int:
	return _active_sector_vis_index


func set_active_sector_visibility(sector_idx: int) -> void:
	_active_sector_vis_index = maxi(sector_idx, 0)
	if _sectors_meta.size() < 2:
		return

	var visible_sector_dc: int = 0
	for s_key_v in _sector_visual_groups.keys():
		var s_idx: int = int(s_key_v)
		var is_vis: bool = absi(s_idx - _active_sector_vis_index) <= 1
		var items_arr: Array = _sector_visual_groups[s_key_v] as Array
		for entry_v in items_arr:
			var entry: Dictionary = entry_v as Dictionary
			var n3d: Node3D = entry.get("node", null) as Node3D
			if is_instance_valid(n3d):
				n3d.visible = is_vis
				if is_vis:
					visible_sector_dc += int(entry.get("dc", 0))

	_estimated_draw_calls = _shared_draw_calls + visible_sector_dc

	# Keep single-DC monsoon weather particles centered on the active sector across the 525m corridor
	if is_instance_valid(_weather_particles) and _active_sector_vis_index >= 0 and _active_sector_vis_index < _sectors_meta.size():
		var sec_d: Dictionary = _sectors_meta[_active_sector_vis_index]
		var sec_z: float = float(sec_d.get("z_center", _terrain_center_z))
		var sec_x: float = _get_road_center_x(sec_z)
		_weather_particles.position = Vector3(sec_x, _weather_particles.position.y, sec_z)


func set_weather_intensity(ratio: float) -> void:
	_weather_intensity = clampf(ratio, 0.05, 1.0)
	if is_instance_valid(_weather_particles):
		_weather_particles.amount_ratio = _weather_intensity


func get_weather_intensity() -> float:
	return _weather_intensity


func get_range_targets() -> Array:
	var out: Array = []
	for t in _range_target_nodes:
		if is_instance_valid(t):
			out.append(t)
	return out


func get_weapon_rack_pos() -> Vector3:
	return _weapon_rack_pos


func has_weapon_rack() -> bool:
	return _has_weapon_rack and is_instance_valid(_weapon_rack_node)


func get_range_available_weapons() -> Array[String]:
	return _range_available_weapons.duplicate()


func get_active_hd_texture_count() -> int:
	return _active_hd_texture_count


func reload_hd_textures() -> int:
	_pbr_tex_cache.clear()
	_pbr_resolved_paths.clear()

	if _terrain_shader_mat != null:
		var loaded_count: int = 0
		for param_name_v in TERRAIN_PBR_BINDINGS.keys():
			var param_name: String = str(param_name_v)
			var tex: Texture2D = _load_pbr_texture(str(TERRAIN_PBR_BINDINGS[param_name]))
			if tex != null:
				_terrain_shader_mat.set_shader_parameter(param_name, tex)
				loaded_count += 1
		_terrain_shader_mat.set_shader_parameter("use_pbr_textures", 1.0 if loaded_count == TERRAIN_PBR_BINDINGS.size() else 0.0)
	else:
		# Standalone probe when no terrain is built yet: resolve paths cleanly without leaking Texture2D allocations
		for param_name_v in TERRAIN_PBR_BINDINGS.keys():
			var fname: String = str(TERRAIN_PBR_BINDINGS[param_name_v])
			_pbr_resolved_paths[fname] = _resolve_dlc_asset(PBR_TEX_DIR + fname)

	if _shared_bridge_plank_mat != null:
		_rebind_std_pbr_mat(_shared_bridge_plank_mat, "wood_planks_albedo.png", "wood_planks_normal.png", "wood_planks_rough.png")
	if _shared_bridge_log_mat != null:
		_rebind_std_pbr_mat(_shared_bridge_log_mat, "tree_bark_albedo.png", "tree_bark_normal.png", "tree_bark_rough.png")
	if _range_wood_mat != null:
		_rebind_std_pbr_mat(_range_wood_mat, "wood_planks_albedo.png", "wood_planks_normal.png", "wood_planks_rough.png")

	_active_hd_texture_count = _recount_active_hd_textures()
	return _active_hd_texture_count


func get_enterable_structures() -> Array:
	return _enterable_structures.duplicate()


func is_point_inside_enterable(world_pos: Vector3) -> String:
	for entry_v in _enterable_structures:
		var entry: Dictionary = entry_v as Dictionary
		var inv_xf: Transform3D = entry.get("transform_inv", Transform3D.IDENTITY) as Transform3D
		var local_aabb: AABB = entry.get("local_bounds_aabb", AABB()) as AABB
		var local_pt: Vector3 = inv_xf * world_pos
		if local_aabb.has_point(local_pt):
			return str(entry.get("id", ""))
	return ""


func get_solid_collider_count() -> int:
	var total: int = 0
	if is_instance_valid(_wood_prop_body):
		total += _wood_prop_body.get_child_count()
	if is_instance_valid(_rock_prop_body):
		total += _rock_prop_body.get_child_count()
	if is_instance_valid(_metal_prop_body):
		total += _metal_prop_body.get_child_count()
	return total


func get_canopy_collider_count() -> int:
	if is_instance_valid(_canopy_foliage_body):
		return _canopy_foliage_body.get_child_count()
	return 0


func get_foliage_cluster_count() -> int:
	return _foliage_cluster_count


func is_point_in_foliage_cover(world_pos: Vector3) -> bool:
	if _foliage_grid.is_empty():
		return false
	var cx: int = int(floorf(world_pos.x / FOLIAGE_GRID_CELL_SIZE))
	var cz: int = int(floorf(world_pos.z / FOLIAGE_GRID_CELL_SIZE))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var key: Vector2i = Vector2i(cx + dx, cz + dz)
			if not _foliage_grid.has(key):
				continue
			var bucket: Array = _foliage_grid[key] as Array
			for entry_v in bucket:
				var entry: Vector3 = entry_v as Vector3
				var off_x: float = world_pos.x - entry.x
				var off_z: float = world_pos.z - entry.y
				var rad: float = entry.z
				if off_x * off_x + off_z * off_z <= rad * rad:
					return true
	return false


func get_surface_material_at(world_pos: Vector3) -> int:
	# 1. River & wooden pontoon bridge (deck + approach ramps)
	if _has_river and _river_width > 0.5:
		var dz_river: float = absf(world_pos.z - _river_z)
		var bridge_total_half_z: float = _river_width * 0.5 + BRIDGE_OVERLAP + BRIDGE_RAMP_LEN
		if absf(world_pos.x) <= BRIDGE_HALF_WIDTH and dz_river <= bridge_total_half_z and world_pos.y >= RIVER_WATER_Y + 0.15:
			return GameConstants.SurfaceMaterial.WOOD
		if dz_river <= _river_width * 0.52:
			return GameConstants.SurfaceMaterial.WATER

	# 2. Dense tropical undergrowth / foliage stealth clusters
	if is_point_in_foliage_cover(world_pos):
		return GameConstants.SurfaceMaterial.FOLIAGE

	# 3. Road corridor (supports S-Curve road_spline) & chapter biome surface rules
	var dist_road_surf: float = absf(world_pos.x - _get_road_center_x(world_pos.z))
	var road_half_surf: float = _road_width * 0.5
	if dist_road_surf <= road_half_surf:
		if _biome == "urban_boulevard" or _biome == "town_pagoda":
			return GameConstants.SurfaceMaterial.BRICK
		if _biome == "monsoon_outpost":
			var puddle_cell: int = int(floorf(world_pos.x * 0.3) + floorf(world_pos.z * 0.3))
			if puddle_cell % 3 == 0:
				return GameConstants.SurfaceMaterial.WATER
		return GameConstants.SurfaceMaterial.DIRT

	# 3b. Rain-flooded roadside drainage ditches & muddy shoulders along monsoon_outpost Route 22B
	if _biome == "monsoon_outpost" and dist_road_surf <= road_half_surf + 3.5:
		var ditch_depth_w: float = _evaluate_roadside_ditch(dist_road_surf, 1.0)
		var ditch_puddle_cell: int = int(floorf(world_pos.x * 0.3) + floorf(world_pos.z * 0.3))
		if ditch_depth_w >= 0.55 or ditch_puddle_cell % 3 == 0:
			return GameConstants.SurfaceMaterial.WATER

	# 4. Default Tay Ninh laterite / battlefield dirt
	return GameConstants.SurfaceMaterial.DIRT


func get_cover_nodes() -> Array[Dictionary]:
	return _cover_nodes


func release_cover_claim(claimer_id: String) -> void:
	if claimer_id == "":
		return
	for node_d in _cover_nodes:
		if str(node_d.get("occupied_by", "")) == claimer_id:
			node_d["occupied_by"] = ""


func invalidate_cover_near(world_pos: Vector3, radius: float = 2.6) -> int:
	if _cover_nodes.is_empty():
		return 0
	var r_sq: float = maxf(radius, 0.25) * maxf(radius, 0.25)
	var removed: int = 0
	for i in range(_cover_nodes.size() - 1, -1, -1):
		var node_d: Dictionary = _cover_nodes[i]
		if str(node_d.get("cover_type", "")) == "trench" or str(node_d.get("source", "")) == "interior":
			continue
		var cpos: Vector3 = node_d.get("pos", Vector3.ZERO) as Vector3
		var dx: float = cpos.x - world_pos.x
		var dz: float = cpos.z - world_pos.z
		if dx * dx + dz * dz <= r_sq:
			node_d["occupied_by"] = ""
			node_d["valid"] = false
			_cover_nodes.remove_at(i)
			removed += 1
	return removed


func has_valid_cover_id(cover_id: int) -> bool:
	if cover_id < 0:
		return false
	for node_d in _cover_nodes:
		if int(node_d.get("id", -1)) == cover_id and bool(node_d.get("valid", true)):
			return true
	return false


func has_active_cover_claim(claimer_id: String) -> bool:
	if claimer_id == "":
		return false
	for node_d in _cover_nodes:
		if bool(node_d.get("valid", true)) and str(node_d.get("occupied_by", "")) == claimer_id:
			return true
	return false


func find_best_cover_near(
	origin: Vector3,
	threat_pos: Vector3,
	max_radius: float = 22.0,
	claimer_id: String = "",
	ignore_id: int = -1
) -> Dictionary:
	if _cover_nodes.is_empty():
		return {}

	var safe_radius: float = maxf(max_radius, 1.0)
	var max_radius_sq: float = safe_radius * safe_radius

	var orig_to_threat: Vector3 = Vector3(threat_pos.x - origin.x, 0.0, threat_pos.z - origin.z)
	var orig_to_threat_dist: float = orig_to_threat.length()
	var orig_to_threat_dir: Vector3 = (
		orig_to_threat / orig_to_threat_dist
		if orig_to_threat_dist > 0.05
		else Vector3.FORWARD
	)

	var best_idx: int = -1
	var best_score: float = -1000000.0

	for i in range(_cover_nodes.size()):
		var node_d: Dictionary = _cover_nodes[i]
		if not bool(node_d.get("valid", true)):
			continue
		if ignore_id >= 0 and int(node_d.get("id", -1)) == ignore_id:
			continue
		var occ: String = str(node_d.get("occupied_by", ""))
		if occ != "" and (claimer_id == "" or occ != claimer_id):
			continue

		var cpos: Vector3 = node_d.get("pos", Vector3.ZERO) as Vector3
		var dx: float = cpos.x - origin.x
		var dz: float = cpos.z - origin.z
		var dist_sq: float = dx * dx + dz * dz
		if dist_sq > max_radius_sq:
			continue
		var dist: float = sqrt(dist_sq)

		var away_vec: Vector3 = Vector3(cpos.x - threat_pos.x, 0.0, cpos.z - threat_pos.z)
		var dist_to_threat: float = away_vec.length()
		var away_dir: Vector3 = away_vec / dist_to_threat if dist_to_threat > 0.05 else Vector3.BACK

		var nrm: Vector3 = node_d.get("normal", Vector3.BACK) as Vector3
		var nrm_xz: Vector3 = Vector3(nrm.x, 0.0, nrm.z)
		if nrm_xz.length_squared() > 0.0001:
			nrm_xz = nrm_xz.normalized()
		else:
			nrm_xz = Vector3.BACK

		var ctype: String = str(node_d.get("cover_type", "tree"))
		var cover_dot: float = nrm_xz.dot(away_dir)
		var protection: float = cover_dot
		if ctype == "trench":
			# Dug combat trenches provide bilateral cover from both banks, strongest behind raised berm
			protection = maxf(cover_dot, absf(cover_dot) * 0.78)
			if protection < 0.20:
				continue
		else:
			if cover_dot < 0.25:
				continue

		var type_bonus: float = 5.0
		match ctype:
			"trench":
				type_bonus = 10.0
			"sandbag":
				type_bonus = 9.0
			"wall":
				type_bonus = 8.5
			"rock":
				type_bonus = 7.0
			_:
				type_bonus = 5.0

		var score: float = protection * 38.0 + type_bonus - dist * 1.15

		if dist_to_threat < 4.5:
			score -= (4.5 - dist_to_threat) * 5.0
		elif dist_to_threat >= 8.0 and dist_to_threat <= 38.0:
			score += 6.0

		# Prefer advancing cover when closing on distant threat & tactical lateral flanking offset
		if orig_to_threat_dist > 6.0:
			if orig_to_threat_dist > 22.0 and dist_to_threat < orig_to_threat_dist and dist_to_threat >= 9.0:
				score += minf((orig_to_threat_dist - dist_to_threat) * 0.45, 7.0)
			var rel_from_orig: Vector3 = Vector3(dx, 0.0, dz)
			var forward_proj: float = rel_from_orig.dot(orig_to_threat_dir)
			var lat_vec: Vector3 = rel_from_orig - orig_to_threat_dir * forward_proj
			var lat_off: float = lat_vec.length()
			if lat_off >= 2.5 and lat_off <= 16.0:
				score += minf(lat_off * 0.32, 4.5)

		if claimer_id != "" and occ == claimer_id:
			score += 22.0

		if score > best_score:
			best_score = score
			best_idx = i

	if best_idx < 0:
		return {}

	var winner: Dictionary = _cover_nodes[best_idx]
	if claimer_id != "":
		release_cover_claim(claimer_id)
		winner["occupied_by"] = claimer_id
	return winner


func claim_cover_id(cover_id: int, claimer_id: String) -> bool:
	if cover_id <= 0 or claimer_id == "":
		return false
	for entry_v in _cover_nodes:
		var entry: Dictionary = entry_v as Dictionary
		if int(entry.get("id", -1)) == cover_id:
			if not bool(entry.get("valid", true)):
				return false
			var occ: String = str(entry.get("occupied_by", ""))
			if occ != "" and occ != claimer_id:
				return false
			release_cover_claim(claimer_id)
			entry["occupied_by"] = claimer_id
			return true
	return false


# --- Grouped Solid Prop Colliders & Shared Collision Shapes (0 Draw Calls) ---

func _init_solid_prop_colliders() -> void:
	_solid_prop_colliders_root = Node3D.new()
	_solid_prop_colliders_root.name = "SolidPropColliders"
	_level_root.add_child(_solid_prop_colliders_root)

	_wood_prop_body = StaticBody3D.new()
	_wood_prop_body.name = "WoodPropColliders"
	_wood_prop_body.collision_layer = GameConstants.LAYER_WORLD_STATIC
	_wood_prop_body.collision_mask = 0
	_wood_prop_body.set_meta("surface_material", GameConstants.SurfaceMaterial.WOOD)
	_solid_prop_colliders_root.add_child(_wood_prop_body)

	_rock_prop_body = StaticBody3D.new()
	_rock_prop_body.name = "RockPropColliders"
	_rock_prop_body.collision_layer = GameConstants.LAYER_WORLD_STATIC
	_rock_prop_body.collision_mask = 0
	_rock_prop_body.set_meta("surface_material", GameConstants.SurfaceMaterial.ROCK)
	_solid_prop_colliders_root.add_child(_rock_prop_body)

	_metal_prop_body = StaticBody3D.new()
	_metal_prop_body.name = "MetalPropColliders"
	_metal_prop_body.collision_layer = GameConstants.LAYER_WORLD_STATIC
	_metal_prop_body.collision_mask = 0
	_metal_prop_body.set_meta("surface_material", GameConstants.SurfaceMaterial.METAL)
	_solid_prop_colliders_root.add_child(_metal_prop_body)

	_canopy_foliage_body = StaticBody3D.new()
	_canopy_foliage_body.name = "CanopyFoliageColliders"
	_canopy_foliage_body.collision_layer = GameConstants.LAYER_FOLIAGE_HIT
	_canopy_foliage_body.collision_mask = 0
	_canopy_foliage_body.set_meta("surface_material", GameConstants.SurfaceMaterial.FOLIAGE)
	_solid_prop_colliders_root.add_child(_canopy_foliage_body)


func _get_shared_cylinder_shape(radius: float, height: float) -> CylinderShape3D:
	var rq: int = maxi(int(roundf(radius * 20.0)), 2)
	var hq: int = maxi(int(roundf(height * 20.0)), 4)
	var key: String = "cyl_%d_%d" % [rq, hq]
	if _shared_collision_shapes.has(key):
		return _shared_collision_shapes[key] as CylinderShape3D
	var sh: CylinderShape3D = CylinderShape3D.new()
	sh.radius = float(rq) * 0.05
	sh.height = float(hq) * 0.05
	_shared_collision_shapes[key] = sh
	return sh


func _get_shared_sphere_shape(radius: float) -> SphereShape3D:
	var rq: int = maxi(int(roundf(radius * 10.0)), 3)
	var key: String = "sph_%d" % rq
	if _shared_collision_shapes.has(key):
		return _shared_collision_shapes[key] as SphereShape3D
	var sh: SphereShape3D = SphereShape3D.new()
	sh.radius = float(rq) * 0.1
	_shared_collision_shapes[key] = sh
	return sh


func _get_shared_box_shape(size: Vector3) -> BoxShape3D:
	var xq: int = maxi(int(roundf(size.x * 20.0)), 2)
	var yq: int = maxi(int(roundf(size.y * 20.0)), 2)
	var zq: int = maxi(int(roundf(size.z * 20.0)), 2)
	var key: String = "box_%d_%d_%d" % [xq, yq, zq]
	if _shared_collision_shapes.has(key):
		return _shared_collision_shapes[key] as BoxShape3D
	var sh: BoxShape3D = BoxShape3D.new()
	sh.size = Vector3(float(xq) * 0.05, float(yq) * 0.05, float(zq) * 0.05)
	_shared_collision_shapes[key] = sh
	return sh


func _add_collider_shape(parent_body: StaticBody3D, shape: Shape3D, xform: Transform3D, shape_name: String) -> void:
	if not is_instance_valid(parent_body) or shape == null:
		return
	var col: CollisionShape3D = CollisionShape3D.new()
	col.name = shape_name
	col.shape = shape
	col.transform = xform
	parent_body.add_child(col)


func _register_foliage_cluster(fx: float, fz: float, radius: float) -> void:
	var cell: Vector2i = Vector2i(int(floorf(fx / FOLIAGE_GRID_CELL_SIZE)), int(floorf(fz / FOLIAGE_GRID_CELL_SIZE)))
	if not _foliage_grid.has(cell):
		_foliage_grid[cell] = []
	var bucket: Array = _foliage_grid[cell] as Array
	bucket.append(Vector3(fx, fz, maxf(radius, FOLIAGE_MIN_COVER_RADIUS)))
	_foliage_cluster_count += 1


# --- Stage B Sectors, S-Curve Spline, Copernicus DEM, Horizon Landmark & Occluders ---

func _init_sectors_meta(chapter_data: Dictionary) -> void:
	_sectors_meta.clear()
	_sector_visual_groups.clear()
	var raw_sec: Variant = chapter_data.get("sectors", [])
	if not (raw_sec is Array) or (raw_sec as Array).is_empty():
		return
	var arr: Array = raw_sec as Array
	for i in range(arr.size()):
		if not (arr[i] is Dictionary):
			continue
		var d: Dictionary = arr[i] as Dictionary
		var z_min: float = float(d.get("z_min", 0.0))
		var z_max: float = float(d.get("z_max", 0.0))
		var z_lo: float = minf(z_min, z_max)
		var z_hi: float = maxf(z_min, z_max)
		_sectors_meta.append({
			"id": str(d.get("id", "sec_%02d" % i)),
			"index": int(d.get("index", i)),
			"z_lo": z_lo,
			"z_hi": z_hi,
			"z_center": (z_lo + z_hi) * 0.5,
		})
	_sectors_meta.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("index", 0)) < int(b.get("index", 0))
	)
	for i in range(_sectors_meta.size()):
		_sectors_meta[i]["index"] = i
		_sector_visual_groups[i] = []


func _resolve_terrain_center_z(terrain_cfg: Dictionary) -> float:
	var zb: Variant = terrain_cfg.get("z_bounds", null)
	if zb is Array and (zb as Array).size() >= 2:
		return (float((zb as Array)[0]) + float((zb as Array)[1])) * 0.5
	if terrain_cfg.has("center_z"):
		return float(terrain_cfg.get("center_z", 0.0))
	if _sectors_meta.size() >= 2:
		var lo_z: float = INF
		var hi_z: float = -INF
		for sec in _sectors_meta:
			lo_z = minf(lo_z, float(sec["z_lo"]))
			hi_z = maxf(hi_z, float(sec["z_hi"]))
		if is_finite(lo_z) and is_finite(hi_z):
			var mid_z: float = (lo_z + hi_z) * 0.5
			if absf(mid_z - (-180.0)) <= 6.0:
				return -180.0
			return mid_z
	if _chapter_id == "ch01_xa_mat_1977" and _terrain_size.y > STAGE_B_LARGE_CORRIDOR_Z_M:
		return -180.0
	return 0.0


func _sector_index_for_z(world_z: float) -> int:
	if _sectors_meta.size() < 2:
		return 0
	for i in range(_sectors_meta.size()):
		var sec: Dictionary = _sectors_meta[i]
		if world_z >= float(sec["z_lo"]) and world_z <= float(sec["z_hi"]):
			return i
	var best_idx: int = 0
	var best_d: float = INF
	for i in range(_sectors_meta.size()):
		var d: float = absf(world_z - float(_sectors_meta[i]["z_center"]))
		if d < best_d:
			best_d = d
			best_idx = i
	return best_idx


func _register_sector_visual(node: Node3D, world_z: float, est_dc: int) -> void:
	_estimated_draw_calls += est_dc
	if _sectors_meta.size() >= 2 and is_instance_valid(node):
		var s_idx: int = _sector_index_for_z(world_z)
		if not _sector_visual_groups.has(s_idx):
			_sector_visual_groups[s_idx] = []
		(_sector_visual_groups[s_idx] as Array).append({"node": node, "dc": est_dc})


func _register_sector_visual_by_index(node: Node3D, s_idx: int, est_dc: int) -> void:
	_estimated_draw_calls += est_dc
	if _sectors_meta.size() >= 2 and is_instance_valid(node):
		if not _sector_visual_groups.has(s_idx):
			_sector_visual_groups[s_idx] = []
		(_sector_visual_groups[s_idx] as Array).append({"node": node, "dc": est_dc})


func _apply_large_corridor_vis_range(node: Node, range_end: float) -> void:
	if not _is_large_corridor or node == null:
		return
	if node is GeometryInstance3D:
		var gi: GeometryInstance3D = node as GeometryInstance3D
		gi.visibility_range_end = range_end
		gi.visibility_range_end_margin = 10.0
	for ch in node.get_children():
		_apply_large_corridor_vis_range(ch, range_end)


func _init_road_spline(terrain_cfg: Dictionary) -> void:
	_road_spline_pts.clear()
	var raw_sp: Variant = terrain_cfg.get("road_spline", [])
	if not (raw_sp is Array) or (raw_sp as Array).size() < 2:
		return
	for pt_v in (raw_sp as Array):
		if pt_v is Array:
			var a: Array = pt_v as Array
			if a.size() == 2:
				_road_spline_pts.append(Vector2(float(a[0]), float(a[1])))
			elif a.size() >= 3:
				_road_spline_pts.append(Vector2(float(a[0]), float(a[2])))
		elif pt_v is Vector2:
			_road_spline_pts.append(pt_v as Vector2)
		elif pt_v is Vector3:
			var v3: Vector3 = pt_v as Vector3
			_road_spline_pts.append(Vector2(v3.x, v3.z))
	_road_spline_pts.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		return a.y < b.y
	)


func _get_road_center_x(z: float) -> float:
	var n: int = _road_spline_pts.size()
	if n < 2:
		return 0.0
	if z <= _road_spline_pts[0].y:
		return _road_spline_pts[0].x
	if z >= _road_spline_pts[n - 1].y:
		return _road_spline_pts[n - 1].x
	for i in range(n - 1):
		var p0: Vector2 = _road_spline_pts[i]
		var p1: Vector2 = _road_spline_pts[i + 1]
		if z >= p0.y and z <= p1.y:
			var span: float = maxf(p1.y - p0.y, 0.001)
			var t: float = clampf((z - p0.y) / span, 0.0, 1.0)
			# Smoothstep Hermite S-Curve interpolation for natural sweeping 1970s Route 22B bends
			var smooth_t: float = t * t * (3.0 - 2.0 * t)
			return lerpf(p0.x, p1.x, smooth_t)
	return 0.0


func _resolve_chapter_pack_asset(chapter_id: String, rel_path: String, fallback_path: String = "") -> String:
	var clean_rel: String = rel_path.strip_edges()
	if clean_rel.is_empty():
		return fallback_path
	if is_inside_tree():
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			var dlc: Node = tree.root.get_node_or_null("DLCManager")
			if dlc != null and dlc.has_method("resolve_chapter_pack_asset"):
				var resolved_v: Variant = dlc.call("resolve_chapter_pack_asset", chapter_id, clean_rel, fallback_path)
				if resolved_v is String:
					return resolved_v as String
	# Standalone fallback (e.g. LevelBuilder tested outside SceneTree on local dev)
	if not OS.has_feature("ios") and chapter_id == "ch01_xa_mat_1977":
		var dev_res: String = "res://assets/packs/pack_ch01_xa_mat/%s" % clean_rel.lstrip("/")
		if ResourceLoader.exists(dev_res) or FileAccess.file_exists(dev_res):
			return dev_res
	return fallback_path


func _init_dem_grid(terrain_cfg: Dictionary) -> void:
	_has_dem_grid = false
	_dem_cols = 0
	_dem_rows = 0
	_dem_heights = PackedFloat32Array()

	var dem_rel: String = str(terrain_cfg.get("dem_rel_path", "")).strip_edges()
	if dem_rel.is_empty():
		return

	var resolved_dem: String = _resolve_chapter_pack_asset(_chapter_id, dem_rel, "")
	if resolved_dem.is_empty() or not FileAccess.file_exists(resolved_dem):
		return

	var ext: String = resolved_dem.get_extension().to_lower()
	if ext == "json":
		var f: FileAccess = FileAccess.open(resolved_dem, FileAccess.READ)
		if f == null:
			return
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		f.close()
		if not (parsed is Dictionary):
			return
		var d: Dictionary = parsed as Dictionary
		var cols: int = int(d.get("cols", 0))
		var rows: int = int(d.get("rows", 0))
		var h_raw: Variant = d.get("heights", [])
		if cols < 2 or rows < 2 or not (h_raw is Array) or (h_raw as Array).size() < cols * rows:
			return
		var h_arr: Array = h_raw as Array
		_dem_cols = cols
		_dem_rows = rows
		_dem_min_x = float(d.get("min_x", -_terrain_size.x * 0.5))
		_dem_max_x = float(d.get("max_x", _terrain_size.x * 0.5))
		_dem_min_z = float(d.get("min_z", _terrain_min_z))
		_dem_max_z = float(d.get("max_z", _terrain_max_z))
		_dem_heights.resize(cols * rows)
		for i in range(cols * rows):
			_dem_heights[i] = clampf(float(h_arr[i]), -4.0, 12.0)
		_has_dem_grid = true
	elif ext == "png" or ext == "exr" or ext == "webp":
		var raw_bytes: PackedByteArray = FileAccess.get_file_as_bytes(resolved_dem)
		if raw_bytes.is_empty():
			return
		var img: Image = Image.new()
		var err: Error = ERR_FILE_UNRECOGNIZED
		if ext == "png":
			err = img.load_png_from_buffer(raw_bytes)
		elif ext == "webp":
			err = img.load_webp_from_buffer(raw_bytes)
		else:
			err = img.load(resolved_dem)
		if err != OK or img.is_empty() or img.get_width() < 2 or img.get_height() < 2:
			return
		var min_y: float = float(terrain_cfg.get("dem_min_y", -1.20))
		var max_y: float = float(terrain_cfg.get("dem_max_y", 3.40))
		_dem_cols = img.get_width()
		_dem_rows = img.get_height()
		_dem_min_x = -_terrain_size.x * 0.5
		_dem_max_x = _terrain_size.x * 0.5
		_dem_min_z = _terrain_min_z
		_dem_max_z = _terrain_max_z
		_dem_heights.resize(_dem_cols * _dem_rows)
		for rz in range(_dem_rows):
			for cx in range(_dem_cols):
				var v01: float = img.get_pixel(cx, rz).r
				_dem_heights[rz * _dem_cols + cx] = lerpf(min_y, max_y, v01)
		_has_dem_grid = true


func _sample_dem_height(x: float, z: float) -> float:
	if not _has_dem_grid or _dem_cols < 2 or _dem_rows < 2:
		return 0.0
	var u: float = clampf((x - _dem_min_x) / maxf(_dem_max_x - _dem_min_x, 0.01), 0.0, 1.0)
	var v: float = clampf((z - _dem_min_z) / maxf(_dem_max_z - _dem_min_z, 0.01), 0.0, 1.0)
	var fx: float = u * float(_dem_cols - 1)
	var fz: float = v * float(_dem_rows - 1)
	var x0: int = clampi(int(floorf(fx)), 0, _dem_cols - 1)
	var z0: int = clampi(int(floorf(fz)), 0, _dem_rows - 1)
	var x1: int = mini(x0 + 1, _dem_cols - 1)
	var z1: int = mini(z0 + 1, _dem_rows - 1)
	var tx: float = fx - float(x0)
	var tz: float = fz - float(z0)
	var h00: float = _dem_heights[z0 * _dem_cols + x0]
	var h10: float = _dem_heights[z0 * _dem_cols + x1]
	var h01: float = _dem_heights[z1 * _dem_cols + x0]
	var h11: float = _dem_heights[z1 * _dem_cols + x1]
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)


func _init_horizon_landmark(terrain_cfg: Dictionary) -> void:
	var hl_raw: Variant = terrain_cfg.get("horizon_landmark", null)
	var is_ch01: bool = (_chapter_id == "ch01_xa_mat_1977")
	var default_rad: float = STAGE_B_RING_RADIUS_M if (_terrain_size.y > STAGE_B_LARGE_CORRIDOR_Z_M or is_ch01) else 214.0
	if hl_raw is Dictionary and not (hl_raw as Dictionary).is_empty():
		var hl: Dictionary = hl_raw as Dictionary
		_horizon_custom_landmark = true
		_horizon_azimuth_rad = float(hl.get("azimuth_rad", CH01_NUI_BA_DEN_AZIMUTH_RAD))
		_horizon_ring_radius_m = maxf(float(hl.get("ring_radius_m", default_rad)), 185.0)
		var raw_elev: float = float(hl.get("peak_elev_deg", STAGE_B_PEAK_ELEV_DEG))
		if is_ch01:
			_horizon_peak_elev_deg = clampf(maxf(raw_elev, STAGE_B_PEAK_ELEV_DEG), 2.0, STAGE_B_PEAK_ELEV_MAX_DEG)
		else:
			_horizon_peak_elev_deg = clampf(raw_elev, 0.8, 12.0)
		_horizon_flatten_nw = bool(hl.get("flatten_north_west", true))
		_horizon_center_z = float(hl.get("center_z", -180.0 if (is_ch01 and _terrain_size.y > STAGE_B_LARGE_CORRIDOR_Z_M) else _terrain_center_z))
	elif is_ch01:
		# Gate 1 Site Dossier Section 1.3 locked geodetic fix: Nui Ba Den at 123.44 deg SE (2.155 rad)
		_horizon_custom_landmark = true
		_horizon_azimuth_rad = CH01_NUI_BA_DEN_AZIMUTH_RAD
		_horizon_ring_radius_m = STAGE_B_RING_RADIUS_M
		_horizon_peak_elev_deg = STAGE_B_PEAK_ELEV_DEG
		_horizon_flatten_nw = true
		_horizon_center_z = -180.0 if _terrain_size.y > STAGE_B_LARGE_CORRIDOR_Z_M else _terrain_center_z
	else:
		_horizon_custom_landmark = false
		_horizon_azimuth_rad = 0.30
		_horizon_ring_radius_m = default_rad
		_horizon_peak_elev_deg = 10.0
		_horizon_flatten_nw = false
		_horizon_center_z = _terrain_center_z


func _build_occluders(chapter_data: Dictionary) -> void:
	_occluder_nodes.clear()
	var raw_occs: Variant = chapter_data.get("occluders", [])
	if not (raw_occs is Array) or (raw_occs as Array).is_empty():
		return

	var container: Node3D = Node3D.new()
	container.name = "Occluders"
	_level_root.add_child(container)

	var idx: int = 0
	for item_v in (raw_occs as Array):
		if not (item_v is Dictionary):
			continue
		var d: Dictionary = item_v as Dictionary
		var oid: String = str(d.get("id", "occ_%02d" % idx)).strip_edges()
		if oid.is_empty():
			oid = "occ_%02d" % idx
		var pvec: Vector3 = _parse_vec3(d.get("pos", [0.0, 0.0, 0.0]), Vector3.ZERO)
		var svec: Vector3 = _parse_vec3(d.get("size", [24.0, 8.0, 2.0]), Vector3(24.0, 8.0, 2.0))
		var rot_y: float = float(d.get("rot_y_deg", d.get("rot_y", 0.0)))
		var sec_idx: int = int(d.get("sector_index", _sector_index_for_z(pvec.z)))

		var occ: OccluderInstance3D = OccluderInstance3D.new()
		occ.name = "Occluder_%s" % oid
		var box_occ: BoxOccluder3D = BoxOccluder3D.new()
		box_occ.size = Vector3(maxf(svec.x, 1.0), maxf(svec.y, 1.0), maxf(svec.z, 0.5))
		occ.occluder = box_occ
		var ground_y: float = get_terrain_height(pvec.x, pvec.z)
		occ.position = Vector3(pvec.x, ground_y + pvec.y + box_occ.size.y * 0.5, pvec.z)
		occ.rotation_degrees = Vector3(0.0, rot_y, 0.0)
		occ.set_meta("occluder_id", oid)
		occ.set_meta("sector_index", sec_idx)
		container.add_child(occ)
		_occluder_nodes.append(occ)
		idx += 1


# --- Combat Trenches & Deterministic Terrain Height / Splatting ---

func _init_combat_trenches(terrain_cfg: Dictionary = {}) -> void:
	_trench_segments.clear()
	var custom_trenches: Variant = terrain_cfg.get("trenches", null)
	if custom_trenches is Array and not (custom_trenches as Array).is_empty():
		for item_v in (custom_trenches as Array):
			if item_v is Dictionary:
				var td: Dictionary = item_v as Dictionary
				_trench_segments.append({
					"x_min": float(td.get("x_min", -30.0)),
					"x_max": float(td.get("x_max", -12.0)),
					"z_base": float(td.get("z_base", 0.0)),
					"zig_amp": float(td.get("zig_amp", 1.85)),
					"zig_freq": float(td.get("zig_freq", 0.34)),
					"phase": float(td.get("phase", 0.5)),
					"allow_cross_road": bool(td.get("allow_cross_road", false)),
				})
		return
	match _biome:
		"monsoon_outpost":
			if _is_large_corridor:
				# Stage B 5-Sector Xa Mat dug zigzag combat trenches (Sector 1 southern line, Sector 3 flank, Sector 4 interior)
				_trench_segments.append({
					"x_min": -26.0, "x_max": -6.5, "z_base": 32.0,
					"zig_amp": 1.65, "zig_freq": 0.34, "phase": 0.4, "allow_cross_road": false,
				})
				_trench_segments.append({
					"x_min": 6.5, "x_max": 26.0, "z_base": 31.0,
					"zig_amp": 1.65, "zig_freq": 0.34, "phase": 1.5, "allow_cross_road": false,
				})
				_trench_segments.append({
					"x_min": -24.0, "x_max": -4.0, "z_base": -186.0,
					"zig_amp": 1.80, "zig_freq": 0.33, "phase": 0.9, "allow_cross_road": false,
				})
				_trench_segments.append({
					"x_min": 14.0, "x_max": 34.0, "z_base": -288.0,
					"zig_amp": 1.85, "zig_freq": 0.35, "phase": 2.2, "allow_cross_road": false,
				})
				_trench_segments.append({
					"x_min": -28.0, "x_max": -8.0, "z_base": -324.0,
					"zig_amp": 1.75, "zig_freq": 0.34, "phase": 1.1, "allow_cross_road": false,
				})
			else:
				_trench_segments.append({
					"x_min": -32.0, "x_max": -11.5, "z_base": 12.5,
					"zig_amp": 1.85, "zig_freq": 0.34, "phase": 0.4, "allow_cross_road": false,
				})
				_trench_segments.append({
					"x_min": 11.5, "x_max": 32.0, "z_base": -8.5,
					"zig_amp": 2.0, "zig_freq": 0.32, "phase": 1.6, "allow_cross_road": false,
				})
				_trench_segments.append({
					"x_min": -33.0, "x_max": -12.5, "z_base": -36.0,
					"zig_amp": 1.9, "zig_freq": 0.36, "phase": 2.8, "allow_cross_road": false,
				})
		"dipterocarp_jungle":
			_trench_segments.append({
				"x_min": -31.0, "x_max": -11.0, "z_base": 8.0,
				"zig_amp": 1.95, "zig_freq": 0.35, "phase": 0.9,
			})
			_trench_segments.append({
				"x_min": 11.5, "x_max": 31.5, "z_base": -22.0,
				"zig_amp": 2.1, "zig_freq": 0.33, "phase": 2.1,
			})
			_trench_segments.append({
				"x_min": -32.0, "x_max": -12.0, "z_base": -46.0,
				"zig_amp": 1.8, "zig_freq": 0.34, "phase": 3.5,
			})
		"river_crossing":
			_trench_segments.append({
				"x_min": -32.0, "x_max": -12.5, "z_base": 21.5,
				"zig_amp": 1.85, "zig_freq": 0.34, "phase": 0.5,
			})
			_trench_segments.append({
				"x_min": 12.5, "x_max": 32.0, "z_base": -44.5,
				"zig_amp": 2.0, "zig_freq": 0.32, "phase": 1.9,
			})
			_trench_segments.append({
				"x_min": -32.0, "x_max": -13.0, "z_base": -44.0,
				"zig_amp": 1.8, "zig_freq": 0.35, "phase": 2.7,
			})
		_:
			pass


func _get_pocket_mask(x: float, z: float) -> float:
	var pocket_mask: float = 1.0
	for pk in _flat_pockets:
		var dx: float = x - pk.x
		var dz: float = z - pk.y
		var dist: float = sqrt(dx * dx + dz * dz)
		var rad: float = pk.z
		if dist < rad * 1.35:
			pocket_mask = minf(pocket_mask, _smoothstep(rad * 0.65, rad * 1.35, dist))
	return pocket_mask


# Returns Vector3(height_delta, exposed_red_earth_weight, trench_floor_mud_weight)
func _evaluate_trench_effect(x: float, z: float, pocket_mask: float) -> Vector3:
	if _trench_segments.is_empty():
		return Vector3.ZERO

	if pocket_mask <= 0.001:
		return Vector3.ZERO
	if _is_in_firing_range_lane(x, z, 1.5):
		return Vector3.ZERO

	var dist_road: float = absf(x - _get_road_center_x(z))
	var road_min_x: float = _road_width * 0.65
	var road_clear_default: float = _smoothstep(road_min_x, road_min_x + 4.2, dist_road)
	var river_clear: float = 1.0
	if _has_river and _river_width > 0.5:
		var half_rw: float = _river_width * 0.5
		river_clear = _smoothstep(half_rw + 5.5, half_rw + 10.5, absf(z - _river_z))
		if river_clear <= 0.001:
			return Vector3.ZERO

	var h_delta: float = 0.0
	var earth_w: float = 0.0
	var floor_w: float = 0.0

	for seg in _trench_segments:
		var allow_road: bool = bool(seg.get("allow_cross_road", false))
		var road_clear: float = 1.0 if allow_road else road_clear_default
		if road_clear <= 0.001:
			continue
		var x_min: float = float(seg["x_min"])
		var x_max: float = float(seg["x_max"])
		if x < x_min - 3.0 or x > x_max + 3.0:
			continue
		var z_base: float = float(seg["z_base"])
		if absf(z - z_base) > 12.0:
			continue

		var x_mask: float = _smoothstep(x_min - 2.6, x_min + 2.4, x) * (1.0 - _smoothstep(x_max - 2.4, x_max + 2.6, x))
		if x_mask <= 0.001:
			continue

		var zig_amp: float = float(seg["zig_amp"])
		var zig_freq: float = float(seg["zig_freq"])
		var zig_phase: float = float(seg["phase"])
		var z_center: float = z_base + (sin(x * zig_freq + zig_phase) + 0.24 * sin(x * zig_freq * 3.0 + zig_phase)) * zig_amp

		# Negative dz is enemy side (-Z / north); positive dz is friendly side (+Z / south)
		var dz: float = z - z_center
		var cut: float = 1.0 - _smoothstep(1.35, 3.45, absf(dz))
		var berm_arg: float = (dz + 3.55) / 1.95
		var berm: float = exp(-(berm_arg * berm_arg))
		var w: float = road_clear * pocket_mask * river_clear * x_mask

		h_delta += (TRENCH_FLOOR_DEPTH * cut + TRENCH_BERM_HEIGHT * berm) * w
		earth_w = maxf(earth_w, clampf((cut + berm * 0.85) * w, 0.0, 1.0))
		floor_w = maxf(floor_w, clampf(cut * w, 0.0, 1.0))

	return Vector3(h_delta, earth_w, floor_w)


func _evaluate_roadside_ditch(dist_road: float, pocket_mask: float) -> float:
	if _road_spline_pts.size() < 2 or pocket_mask <= 0.01:
		return 0.0
	var road_half: float = _road_width * 0.5
	var ditch_center: float = road_half + 1.85
	var dd: float = absf(dist_road - ditch_center)
	if dd >= 1.65:
		return 0.0
	var cut: float = 1.0 - _smoothstep(0.45, 1.65, dd)
	return cut * pocket_mask


func _get_raw_terrain_height(x: float, z: float) -> float:
	var road_cx: float = _get_road_center_x(z)
	var dist_road: float = absf(x - road_cx)
	var flat_half: float = _road_width * 0.7
	var trans_span: float = maxf(_road_width * 0.85, 8.0)
	var road_mask: float = _smoothstep(flat_half, flat_half + trans_span, dist_road)
	var pocket_mask: float = _get_pocket_mask(x, z)

	var h: float = 0.0
	if _has_dem_grid:
		var dem_h: float = _sample_dem_height(x, z)
		h = lerpf(dem_h * 0.35, dem_h, road_mask * pocket_mask)
	elif _is_large_corridor and _biome == "monsoon_outpost":
		# Deterministic Tay Ninh 20-34m gentle alluvial terrace fallback (Y = -1.20..+3.40m)
		var phase_b: float = float(_chapter_seed % 997) * 0.017
		var swell_a: float = sin(x * 0.028 + z * 0.014 + phase_b) * 0.5 + 0.5
		var swell_b: float = cos(x * 0.019 - z * 0.022 + phase_b * 1.4) * 0.5 + 0.5
		var micro_b: float = sin((x - z) * 0.055 + phase_b * 0.8) * 0.5 + 0.5
		var gentle_roll: float = (swell_a * 0.50 + swell_b * 0.35 + micro_b * 0.15) * minf(_height_amp, 2.4)
		var north_mound: float = _smoothstep(-280.0, -405.0, z) * 1.15
		var half_wb: float = _terrain_size.x * 0.5
		var edge_rim_b: float = _smoothstep(half_wb * 0.62, half_wb * 0.96, absf(x)) * 0.85
		h = (gentle_roll + edge_rim_b) * road_mask * pocket_mask + north_mound * (0.55 + 0.45 * pocket_mask)
	else:
		var phase: float = float(_chapter_seed % 997) * 0.017
		var n1: float = sin(x * 0.042 + z * 0.024 + phase) * 0.5 + 0.5
		var n2: float = cos(x * 0.027 - z * 0.045 + phase * 1.7) * 0.5 + 0.5
		var n3: float = sin((x - z) * 0.072 + phase * 0.6) * 0.5 + 0.5
		var ridge_val: float = n1 * 0.52 + n2 * 0.33 + n3 * 0.15

		var half_w: float = _terrain_size.x * 0.5
		var edge_rim: float = _smoothstep(half_w * 0.56, half_w * 0.96, absf(x)) * 0.72
		h = (ridge_val + edge_rim) * _height_amp * road_mask * pocket_mask

	# Carve recessed wet roadside drainage ditches along narrow S-Curve Route 22B
	var ditch_w: float = _evaluate_roadside_ditch(dist_road, pocket_mask)
	if ditch_w > 0.001:
		h -= 0.52 * ditch_w

	if _has_river and _river_width > 0.5:
		var half_rw: float = _river_width * 0.5
		var dz_r: float = absf(z - _river_z)
		var valley_factor: float = _smoothstep(half_rw + 2.0, half_rw + 18.0, dz_r)
		h *= valley_factor
		var carve_t: float = 1.0 - _smoothstep(maxf(half_rw - 2.2, 1.0), half_rw + 3.2, dz_r)
		if carve_t > 0.0:
			h = lerpf(h, RIVER_BED_DEPTH, carve_t)

	# Carve flanking defensive combat trenches + raised enemy-side earth berms
	if not _trench_segments.is_empty():
		var trench_info: Vector3 = _evaluate_trench_effect(x, z, pocket_mask)
		h += trench_info.x

	if _is_large_corridor and _biome == "monsoon_outpost":
		h = clampf(h, -1.20, 3.40)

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

	var fr_raw: Variant = chapter_data.get("firing_range", null)
	if fr_raw is Dictionary and not (fr_raw as Dictionary).is_empty():
		var fr_d: Dictionary = fr_raw as Dictionary
		if fr_d.has("weapon_rack_pos"):
			var rpos: Vector3 = _parse_vec3(fr_d.get("weapon_rack_pos"), Vector3.ZERO)
			_flat_pockets.append(Vector3(rpos.x, rpos.z, 4.5))
		var t_raw: Variant = fr_d.get("targets", [])
		if t_raw is Array:
			for t_item in (t_raw as Array):
				if t_item is Dictionary:
					var td: Dictionary = t_item as Dictionary
					var tp: Vector3 = _parse_vec3(td.get("pos", [0.0, 0.0, 0.0]), Vector3.ZERO)
					var span: float = maxf(float(td.get("patrol_span_x", 0.0)), 0.0)
					_flat_pockets.append(Vector3(tp.x, tp.z, maxf(4.8, span + 2.6)))

	var ent_raw: Variant = chapter_data.get("enterable_structures", [])
	if ent_raw is Array:
		for e_item in (ent_raw as Array):
			if e_item is Dictionary:
				var ed: Dictionary = e_item as Dictionary
				var ep: Vector3 = _parse_vec3(ed.get("pos", [0.0, 0.0, 0.0]), Vector3.ZERO)
				var etype: String = str(ed.get("type", "")).strip_edges().to_lower()
				var erot: float = float(ed.get("rot_y", 0.0))
				var rot_b: Basis = Basis(Vector3.UP, deg_to_rad(erot))
				var erad: float = 8.8 if etype.contains("colonnade") else (8.6 if etype.contains("stilt") else 7.2)
				_flat_pockets.append(Vector3(ep.x, ep.z, erad))
				if etype.contains("colonnade"):
					for sx in [-3.5, 3.5]:
						var end_pt: Vector3 = ep + rot_b * Vector3(float(sx), 0.0, 0.0)
						_flat_pockets.append(Vector3(end_pt.x, end_pt.z, 5.2))
				elif etype.contains("stilt"):
					var stair_pt: Vector3 = ep + rot_b * Vector3(0.0, 0.0, 4.4)
					_flat_pockets.append(Vector3(stair_pt.x, stair_pt.z, 4.2))

	var cps_raw: Variant = chapter_data.get("checkpoints", [])
	if cps_raw is Array:
		for cp_v in (cps_raw as Array):
			if cp_v is Dictionary and (cp_v as Dictionary).has("pos"):
				var cpp: Vector3 = _parse_vec3((cp_v as Dictionary).get("pos"), Vector3.ZERO)
				_flat_pockets.append(Vector3(cpp.x, cpp.z, 6.0))

	var secs_raw: Variant = chapter_data.get("sectors", [])
	if secs_raw is Array:
		for sec_v in (secs_raw as Array):
			if sec_v is Dictionary and (sec_v as Dictionary).has("supply_pos"):
				var supp: Vector3 = _parse_vec3((sec_v as Dictionary).get("supply_pos"), Vector3.ZERO)
				_flat_pockets.append(Vector3(supp.x, supp.z, 4.5))


func _build_terrain() -> void:
	var seg_x: int = TERRAIN_LARGE_SEG_X if _terrain_size.y > STAGE_B_LARGE_CORRIDOR_Z_M else TERRAIN_SEG_X
	var seg_z: int = TERRAIN_LARGE_SEG_Z if _terrain_size.y > STAGE_B_LARGE_CORRIDOR_Z_M else TERRAIN_SEG_Z
	var cols: int = seg_x + 1
	var rows: int = seg_z + 1
	var vert_count: int = cols * rows
	var half_w: float = _terrain_size.x * 0.5
	var step_x: float = _terrain_size.x / float(seg_x)
	var step_z: float = _terrain_size.y / float(seg_z)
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
		var vz: float = _terrain_min_z + float(iz) * step_z
		var v_coord: float = float(iz) / float(seg_z)
		var road_cx: float = _get_road_center_x(vz)
		for ix in range(cols):
			var vx: float = -half_w + float(ix) * step_x
			var u_coord: float = float(ix) / float(seg_x)
			var idx: int = iz * cols + ix

			var vy: float = _get_raw_terrain_height(vx, vz)
			var nrm: Vector3 = _get_raw_terrain_normal(vx, vz)
			verts[idx] = Vector3(vx, vy, vz)
			norms[idx] = nrm
			uvs[idx] = Vector2(u_coord, v_coord)

			# Vertex splat weights for terrain_splat.gdshader:
			# R = packed border road / boulevard, G = tropical grass, B = wet riverbank mud / slope rock
			var road_wobble: float = sin(vz * 0.085 + phase) * (0.42 if _road_spline_pts.size() >= 2 else 0.65)
			var dist_road: float = absf(vx - (road_cx + road_wobble))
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

			var pm_v: float = _get_pocket_mask(vx, vz)
			var ditch_mud: float = _evaluate_roadside_ditch(absf(vx - road_cx), pm_v) * 0.74
			var slope_rock: float = _smoothstep(0.16, 0.52, 1.0 - nrm.y)
			var w_mud: float = clampf(maxf(maxf(river_mud * 0.95, slope_rock * 0.72), ditch_mud), 0.0, 0.95)

			var grass_noise: float = 0.5 + 0.5 * sin(vx * 0.065 + phase) * cos(vz * 0.058 - phase)
			var shoulder: float = _smoothstep(road_half * 0.82, road_half * 1.60, dist_road)
			var grass_scale: float = 0.62 if _biome == "urban_boulevard" else (0.78 if _biome == "town_pagoda" else 1.0)
			var w_grass: float = clampf(
				shoulder * (1.0 - w_mud) * (1.0 - w_road * 0.85) * lerpf(0.26, 0.92, grass_noise) * grass_scale,
				0.0,
				0.94
			)

			# Paint dug trench walls & earth berms with exposed Tay Ninh red earth and damp trench floor mud
			if not _trench_segments.is_empty():
				var tr_info: Vector3 = _evaluate_trench_effect(vx, vz, pm_v)
				var tr_earth: float = tr_info.y
				var tr_floor: float = tr_info.z
				if tr_earth > 0.01:
					w_grass *= (1.0 - tr_earth * 0.94)
					w_road *= (1.0 - tr_earth * 0.85)
					# Trench berms expose raw red laterite (low R/G/B); dugout floor gathers damp mud
					w_mud = clampf(maxf(w_mud * (1.0 - tr_earth * 0.45), tr_floor * 0.64), 0.0, 0.92)

			# Never emit pure (1,1,1) which terrain_splat.gdshader treats as uncolored fallback
			colors[idx] = Color(clampf(w_road, 0.0, 0.95), w_grass, w_mud, 1.0)

	var quad_count: int = seg_x * seg_z
	var indices: PackedInt32Array = PackedInt32Array()
	indices.resize(quad_count * 6)
	var col_faces: PackedVector3Array = PackedVector3Array()
	col_faces.resize(quad_count * 6)

	var write_i: int = 0
	for iz in range(seg_z):
		for ix in range(seg_x):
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
	_shared_draw_calls += 1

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


func _resolve_dlc_asset(res_path: String) -> String:
	if res_path.is_empty() or not is_inside_tree():
		return res_path
	var tree: SceneTree = get_tree()
	if tree == null or tree.root == null:
		return res_path
	var dlc: Node = tree.root.get_node_or_null("DLCManager")
	if dlc != null and dlc.has_method("resolve_asset_path"):
		var resolved_v: Variant = dlc.call("resolve_asset_path", res_path)
		if resolved_v is String and not (resolved_v as String).is_empty():
			return resolved_v as String
	return res_path


func _load_texture_from_path(res_path: String) -> Texture2D:
	if res_path.is_empty():
		return null
	if ResourceLoader.exists(res_path):
		var loaded: Resource = ResourceLoader.load(res_path)
		if loaded is Texture2D:
			return loaded as Texture2D
	# Runtime-mounted DLC .pck assets (e.g. 2K pack_hd_textures.pck) are raw JPG/PNG without .import metadata
	if FileAccess.file_exists(res_path):
		var raw_bytes: PackedByteArray = FileAccess.get_file_as_bytes(res_path)
		if not raw_bytes.is_empty():
			var img: Image = Image.new()
			var ext: String = res_path.get_extension().to_lower()
			var err: Error = ERR_FILE_UNRECOGNIZED
			if ext == "png":
				err = img.load_png_from_buffer(raw_bytes)
			elif ext == "jpg" or ext == "jpeg":
				err = img.load_jpg_from_buffer(raw_bytes)
			elif ext == "webp":
				err = img.load_webp_from_buffer(raw_bytes)
			else:
				err = img.load(res_path)
			if err == OK and not img.is_empty():
				if not img.has_mipmaps():
					img.generate_mipmaps()
				return ImageTexture.create_from_image(img)
	return null


func _load_pbr_texture(filename: String) -> Texture2D:
	var base_path: String = PBR_TEX_DIR + filename
	var full_path: String = _resolve_dlc_asset(base_path)
	_pbr_resolved_paths[filename] = full_path
	if _pbr_tex_cache.has(full_path):
		var cached_v: Variant = _pbr_tex_cache[full_path]
		if cached_v is Texture2D:
			return cached_v as Texture2D
		_pbr_tex_cache.erase(full_path)
	var tex: Texture2D = _load_texture_from_path(full_path)
	if tex == null and full_path != base_path:
		full_path = base_path
		_pbr_resolved_paths[filename] = base_path
		tex = _load_texture_from_path(base_path)
	_pbr_tex_cache[full_path] = tex
	return tex


func _load_pbr_tex(filename: String) -> Texture2D:
	return _load_pbr_texture(filename)


func _rebind_std_pbr_mat(mat: StandardMaterial3D, alb_f: String, nrm_f: String, rgh_f: String) -> void:
	if mat == null:
		return
	var alb: Texture2D = _load_pbr_texture(alb_f)
	var nrm: Texture2D = _load_pbr_texture(nrm_f)
	var rgh: Texture2D = _load_pbr_texture(rgh_f)
	if alb != null:
		mat.albedo_texture = alb
	if nrm != null:
		mat.normal_enabled = true
		mat.normal_texture = nrm
	if rgh != null:
		mat.roughness_texture = rgh


func _recount_active_hd_textures() -> int:
	var count: int = 0
	for k_v in _pbr_resolved_paths.keys():
		var resolved_p: String = str(_pbr_resolved_paths[k_v])
		if resolved_p.begins_with(HD_PACK_PREFIX):
			count += 1
	return count


func _create_terrain_material() -> Material:
	_terrain_shader_mat = null
	if ResourceLoader.exists(TERRAIN_SHADER_PATH):
		var sh: Shader = load(TERRAIN_SHADER_PATH) as Shader
		if sh != null:
			var sm: ShaderMaterial = ShaderMaterial.new()
			sm.shader = sh
			_terrain_shader_mat = sm

			# Bind all 12 real Poly Haven PBR terrain maps (512px base or 2K pack_hd_textures.pck override)
			var loaded_count: int = 0
			for param_name_v in TERRAIN_PBR_BINDINGS.keys():
				var param_name: String = str(param_name_v)
				var tex: Texture2D = _load_pbr_texture(str(TERRAIN_PBR_BINDINGS[param_name]))
				if tex != null:
					sm.set_shader_parameter(param_name, tex)
					loaded_count += 1

			_active_hd_texture_count = _recount_active_hd_textures()

			sm.set_shader_parameter("uv_tile_scale", 0.22)
			sm.set_shader_parameter("normal_strength", 1.05)
			sm.set_shader_parameter("use_pbr_textures", 1.0 if loaded_count == TERRAIN_PBR_BINDINGS.size() else 0.0)
			# Crucial: push water_level well underground on dry chapters so flat road stays dry
			sm.set_shader_parameter("water_level", RIVER_WATER_Y if _has_river else -10.0)

			# Bright calibrated biome tint multipliers so Poly Haven PBR textures stay rich and natural
			match _biome:
				"monsoon_outpost":
					sm.set_shader_parameter("laterite_color", Color(0.88, 0.50, 0.32))
					sm.set_shader_parameter("grass_color", Color(0.46, 0.78, 0.38))
					sm.set_shader_parameter("road_color", Color(0.74, 0.68, 0.58))
					sm.set_shader_parameter("mud_color", Color(0.72, 0.68, 0.60))
					sm.set_shader_parameter("wetness_boost", 0.44)
				"dipterocarp_jungle":
					sm.set_shader_parameter("laterite_color", Color(0.88, 0.56, 0.37))
					sm.set_shader_parameter("grass_color", Color(0.54, 0.88, 0.44))
					sm.set_shader_parameter("road_color", Color(0.84, 0.78, 0.66))
					sm.set_shader_parameter("mud_color", Color(0.82, 0.76, 0.66))
					sm.set_shader_parameter("wetness_boost", 0.08)
				"town_pagoda":
					sm.set_shader_parameter("laterite_color", Color(0.84, 0.68, 0.52))
					sm.set_shader_parameter("grass_color", Color(0.54, 0.80, 0.46))
					sm.set_shader_parameter("road_color", Color(0.74, 0.84, 0.94))
					sm.set_shader_parameter("mud_color", Color(0.78, 0.76, 0.72))
					sm.set_shader_parameter("wetness_boost", 0.12)
				"river_crossing":
					sm.set_shader_parameter("laterite_color", Color(0.94, 0.55, 0.35))
					sm.set_shader_parameter("grass_color", Color(0.54, 0.88, 0.42))
					sm.set_shader_parameter("road_color", Color(0.84, 0.76, 0.62))
					sm.set_shader_parameter("mud_color", Color(0.76, 0.72, 0.64))
					sm.set_shader_parameter("wetness_boost", 0.28)
				"urban_boulevard":
					sm.set_shader_parameter("laterite_color", Color(0.92, 0.70, 0.48))
					sm.set_shader_parameter("grass_color", Color(0.64, 0.86, 0.46))
					sm.set_shader_parameter("road_color", Color(0.76, 0.88, 0.98))
					sm.set_shader_parameter("mud_color", Color(0.84, 0.80, 0.74))
					sm.set_shader_parameter("wetness_boost", 0.0)
				_:
					sm.set_shader_parameter("laterite_color", Color(0.94, 0.56, 0.35))
					sm.set_shader_parameter("grass_color", Color(0.55, 0.88, 0.44))
					sm.set_shader_parameter("road_color", Color(0.84, 0.78, 0.66))
					sm.set_shader_parameter("mud_color", Color(0.80, 0.76, 0.68))
					sm.set_shader_parameter("wetness_boost", 0.05)
			return sm

	var fallback: StandardMaterial3D = StandardMaterial3D.new()
	fallback.vertex_color_use_as_albedo = true
	fallback.roughness = 0.92
	return fallback


# --- Single-Draw-Call 360-Degree Distant Horizon Mountain Ring ---

func _build_horizon_mountains() -> void:
	const SEG_ANG: int = 160
	const RING_ROWS: int = 4
	var cols: int = SEG_ANG + 1
	var vert_count: int = cols * RING_ROWS

	var base_col: Color = Color(0.14, 0.18, 0.12)
	var mid_col: Color = Color(0.19, 0.23, 0.18)
	var crest_col: Color = Color(0.30, 0.32, 0.29)
	var rock_col: Color = Color(0.24, 0.23, 0.20)

	match _biome:
		"monsoon_outpost":
			# Rich deep slate-indigo atmospheric silhouette (#1E2736) so Tay Ninh's Nui Ba Den reads clearly on SE horizon
			base_col = Color(0.056, 0.072, 0.104)
			mid_col = Color(0.092, 0.120, 0.168)
			crest_col = Color(0.118, 0.153, 0.212)
			rock_col = Color(0.086, 0.112, 0.156)
		"dipterocarp_jungle":
			base_col = Color(0.15, 0.19, 0.13)
			mid_col = Color(0.22, 0.25, 0.20)
			crest_col = Color(0.38, 0.39, 0.35)
			rock_col = Color(0.28, 0.26, 0.22)
		"town_pagoda":
			# Moody misty An Giang / That Son karst limestone hills (never pale chalky cones)
			base_col = Color(0.11, 0.14, 0.10)
			mid_col = Color(0.16, 0.19, 0.16)
			crest_col = Color(0.24, 0.27, 0.25)
			rock_col = Color(0.19, 0.21, 0.19)
		"river_crossing":
			# Moody dark earth-umber silhouette harmonizing naturally with crimson sunset clouds
			base_col = Color(0.095, 0.072, 0.068)
			mid_col = Color(0.135, 0.095, 0.088)
			crest_col = Color(0.195, 0.132, 0.118)
			rock_col = Color(0.150, 0.105, 0.096)
		"urban_boulevard":
			# Warm tropical hazy Mekong valley foothills + subtle blue-green haze (calibrated for bright sun)
			base_col = Color(0.11, 0.15, 0.09)
			mid_col = Color(0.15, 0.21, 0.17)
			crest_col = Color(0.19, 0.26, 0.28)
			rock_col = Color(0.12, 0.15, 0.17)

	var ring_scale: float = _horizon_ring_radius_m / 214.0
	var row_radii: PackedFloat32Array = PackedFloat32Array([
		185.0 * ring_scale,
		199.0 * ring_scale,
		214.0 * ring_scale,
		232.0 * ring_scale,
	])
	if _horizon_custom_landmark:
		row_radii = PackedFloat32Array([
			_horizon_ring_radius_m * 0.90,
			_horizon_ring_radius_m * 0.95,
			_horizon_ring_radius_m * 1.00,
			_horizon_ring_radius_m * 1.05,
		])
	var row_h_fracs: PackedFloat32Array = PackedFloat32Array([0.0, 0.34, 0.72, 1.0])

	var verts: PackedVector3Array = PackedVector3Array()
	var norms: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	verts.resize(vert_count)
	norms.resize(vert_count)
	colors.resize(vert_count)

	for ir in range(RING_ROWS):
		var rad: float = row_radii[ir]
		var h_frac: float = row_h_fracs[ir]
		var is_skirt: bool = (ir == 0)
		for ia in range(cols):
			var ang: float = (float(ia % SEG_ANG) / float(SEG_ANG)) * TAU
			var dir_x: float = sin(ang)
			var dir_z: float = -cos(ang)
			var ridge_h: float = _sample_horizon_ridge_height(ang)

			# Geological spur ribs & irregular rocky folds so mountains read as real peaks, not cones
			var spur_rib: float = sin(ang * 11.0 + 0.5) * 4.5 + cos(ang * 19.0 - 1.1) * 2.4
			var rad_jitter: float = 0.0 if is_skirt else (spur_rib * (0.45 + 0.55 * h_frac))
			var r_cur: float = rad + rad_jitter
			var vy: float = -14.0
			if not is_skirt:
				var fold_scale: float = 0.16 if (_horizon_custom_landmark and _horizon_flatten_nw and ridge_h < 7.5) else 1.0
				var ridge_fold: float = (sin(ang * 17.0 + float(ir) * 1.1) * 1.8 + cos(ang * 29.0 - float(ir) * 0.7) * 1.0) * fold_scale
				vy = ridge_h * h_frac + ridge_fold * h_frac - (0.6 if _horizon_custom_landmark else 1.5)

			var idx: int = ir * cols + ia
			verts[idx] = Vector3(dir_x * r_cur, vy, dir_z * r_cur)
			norms[idx] = Vector3(-dir_x, 0.35, -dir_z).normalized()

			# Subtle ridge/valley AO shading + smooth vertical atmospheric mist gradient
			var fold_shade: float = clampf(0.88 + 0.16 * sin(ang * 17.0 + 0.9), 0.74, 1.12)
			var c: Color = base_col
			if ir == 0:
				c = base_col * 0.85
			elif ir == 1:
				c = base_col.lerp(mid_col, 0.52) * fold_shade
			elif ir == 2:
				var rock_mix: float = clampf((ridge_h - 22.0) / 28.0, 0.0, 0.62)
				c = mid_col.lerp(rock_col, rock_mix) * fold_shade
			else:
				var peak_mix: float = clampf((ridge_h - 14.0) / 38.0, 0.30, 0.90)
				c = mid_col.lerp(crest_col, peak_mix) * lerpf(fold_shade, 1.0, 0.55)
			if _biome == "urban_boulevard" and ir >= 2:
				# Subtle dark-slate distant town silhouettes along northern Mekong horizon
				var d_n_city: float = _angle_dist(ang, 0.0)
				var town_band: float = (1.0 - _smoothstep(0.38, 0.72, d_n_city)) * clampf((ridge_h - 15.0) / 6.0, 0.0, 1.0)
				c = c.lerp(rock_col, town_band * 0.65)
			colors[idx] = c

	var quad_count: int = SEG_ANG * (RING_ROWS - 1)
	var indices: PackedInt32Array = PackedInt32Array()
	indices.resize(quad_count * 6)
	var accum_n: PackedVector3Array = PackedVector3Array()
	accum_n.resize(vert_count)
	for vi in range(vert_count):
		accum_n[vi] = Vector3.ZERO

	var wi: int = 0
	for ir in range(RING_ROWS - 1):
		for ia in range(SEG_ANG):
			var p00: int = ir * cols + ia
			var p10: int = p00 + 1
			var p01: int = (ir + 1) * cols + ia
			var p11: int = p01 + 1

			# Clockwise when viewed from inside the ring looking outward (+Y and inward normal)
			indices[wi] = p00
			indices[wi + 1] = p01
			indices[wi + 2] = p11
			indices[wi + 3] = p00
			indices[wi + 4] = p11
			indices[wi + 5] = p10
			wi += 6

			var fn1: Vector3 = -((verts[p01] - verts[p00]).cross(verts[p11] - verts[p00]))
			var fn2: Vector3 = -((verts[p11] - verts[p00]).cross(verts[p10] - verts[p00]))
			accum_n[p00] += fn1 + fn2
			accum_n[p01] += fn1
			accum_n[p11] += fn1 + fn2
			accum_n[p10] += fn2

	# Weld seam normals cleanly between ia=0 and ia=SEG_ANG
	for ir in range(RING_ROWS):
		var i_start: int = ir * cols
		var i_end: int = i_start + SEG_ANG
		var avg_n: Vector3 = (accum_n[i_start] + accum_n[i_end]).normalized()
		if avg_n.length_squared() < 0.01:
			avg_n = Vector3.UP
		accum_n[i_start] = avg_n
		accum_n[i_end] = avg_n

	for vi in range(vert_count):
		if accum_n[vi].length_squared() > 0.0001:
			norms[vi] = accum_n[vi].normalized()

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices

	var mtn_mesh: ArrayMesh = ArrayMesh.new()
	mtn_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var mtn_mat: StandardMaterial3D = StandardMaterial3D.new()
	mtn_mat.vertex_color_use_as_albedo = true
	mtn_mat.roughness = 0.96
	mtn_mat.metallic = 0.0
	mtn_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	if _horizon_custom_landmark and _biome == "monsoon_outpost":
		# Calibrated unshaded slate-indigo silhouette (#1E2736) prevents moonlight back-face crush at 510m
		mtn_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# Use calibrated baked aerial mist vertex colors so mountains harmonize with night & dusk HDRI skies
	mtn_mat.disable_fog = true
	mtn_mesh.surface_set_material(0, mtn_mat)

	var mtn_mi: MeshInstance3D = MeshInstance3D.new()
	mtn_mi.name = "HorizonMountainRing"
	mtn_mi.mesh = mtn_mesh
	mtn_mi.position = Vector3(0.0, 0.0, _horizon_center_z)
	mtn_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_level_root.add_child(mtn_mi)
	_estimated_draw_calls += 1
	_shared_draw_calls += 1


func _sample_horizon_ridge_height(ang: float) -> float:
	# ang = 0 is due North (-Z, straight ahead from player spawn); +ang turns clockwise toward East (+X)
	var ridged_a: float = 1.0 - absf(sin(ang * 5.0 + 0.6))
	var ridged_b: float = 1.0 - absf(sin(ang * 11.0 - 1.2))
	var ridged_c: float = 1.0 - absf(sin(ang * 23.0 + 0.4))

	if _horizon_custom_landmark:
		# Geodetically calibrated solitary landmark (e.g. Nui Ba Den at 2.155 rad / 123.44 deg SE for Xa Mat)
		var target_peak_h: float = _horizon_ring_radius_m * tan(deg_to_rad(_horizon_peak_elev_deg))
		var treeline_h: float = 3.4 + ridged_a * 1.15 + ridged_b * 0.60 + ridged_c * 0.35
		if not _horizon_flatten_nw:
			treeline_h = 6.5 + ridged_a * 3.2 + ridged_b * 1.8
		var d_main: float = _angle_dist(ang, _horizon_azimuth_rad)
		var peak_shape: float = exp(-pow(d_main / 0.112, 1.72))
		# Subtle asymmetric volcanic shoulders (Nui Phung & Nui Heo) hugging Nui Ba Den
		var sh_phung: float = 0.50 * exp(-pow(_angle_dist(ang, _horizon_azimuth_rad + 0.132) / 0.082, 1.82))
		var sh_heo: float = 0.38 * exp(-pow(_angle_dist(ang, _horizon_azimuth_rad - 0.118) / 0.072, 1.88))
		var combined_massif: float = clampf(peak_shape + sh_phung * 0.54 + sh_heo * 0.44, 0.0, 1.06)
		var peak_boost: float = maxf(target_peak_h - 3.6, 10.0) * combined_massif
		var peak_crag: float = (ridged_b * 1.4 + ridged_c * 0.75) * peak_shape
		return treeline_h + peak_boost + peak_crag

	var rolling: float = 9.0 + ridged_a * 6.5 + ridged_b * 3.8 + ridged_c * 1.9

	match _biome:
		"monsoon_outpost", "dipterocarp_jungle", "river_crossing":
			# Iconic Nui Ba Den towering volcanic massif (+56m) with asymmetric spurs & jagged crest
			var d_main: float = _angle_dist(ang, 0.30)
			var peak_shape: float = exp(-pow(d_main / 0.21, 1.75))
			var crag_boost: float = (ridged_b * 4.5 + ridged_c * 2.8) * peak_shape
			var nui_ba_den: float = 34.5 * peak_shape + crag_boost
			var d_sh1: float = _angle_dist(ang, 0.54)
			var shoulder_e: float = 17.5 * exp(-pow(d_sh1 / 0.24, 1.85))
			var d_sh2: float = _angle_dist(ang, 0.06)
			var shoulder_w: float = 12.5 * exp(-pow(d_sh2 / 0.17, 1.9))
			var d_west: float = _angle_dist(ang, -0.78)
			var west_ridge: float = 14.5 * exp(-pow(d_west / 0.34, 1.8))
			return maxf(rolling + nui_ba_den + shoulder_e + shoulder_w + west_ridge, 7.5)

		"town_pagoda":
			# That Son / Nui Tuong twin karst limestone hills in smoky mist
			var d_k1: float = _angle_dist(ang, -0.32)
			var karst_1: float = 32.0 * exp(-pow(d_k1 / 0.19, 1.7))
			var d_k2: float = _angle_dist(ang, 0.26)
			var karst_2: float = 26.5 * exp(-pow(d_k2 / 0.18, 1.75))
			var d_k3: float = _angle_dist(ang, 1.15)
			var karst_3: float = 17.0 * exp(-pow(d_k3 / 0.24, 1.8))
			var crag: float = (ridged_b * 4.2 + ridged_c * 2.6) * clampf((karst_1 + karst_2) / 28.0, 0.15, 1.0)
			return maxf(rolling * 0.78 + karst_1 + karst_2 + karst_3 + crag, 7.0)

		"urban_boulevard":
			# Gentle 10m-22m rolling Mekong valley hills + subtle dark-slate distant town silhouettes
			var h_wave1: float = 0.5 + 0.5 * sin(ang * 3.0 + 0.85)
			var h_wave2: float = 0.5 + 0.5 * cos(ang * 6.0 - 0.55)
			var h_wave3: float = 0.5 + 0.5 * sin(ang * 11.0 + 1.3)
			var low_hills: float = 10.0 + h_wave1 * 5.2 + h_wave2 * 2.8 + h_wave3 * 1.4
			var d_north: float = _angle_dist(ang, 0.0)
			var city_mask: float = 1.0 - _smoothstep(0.38, 0.75, d_north)
			var town_block: float = _smoothstep(0.42, 0.68, 0.5 + 0.5 * sin(ang * 22.0 + cos(ang * 9.0))) * 3.2
			var pagoda_dome: float = 3.6 * exp(-pow(_angle_dist(ang, 0.12) / 0.09, 2.0))
			return clampf(low_hills + (town_block + pagoda_dome) * city_mask, 10.0, 22.0)

		_:
			return maxf(rolling, 8.0)


func _angle_dist(a: float, b: float) -> float:
	var diff: float = fmod(a - b + PI, TAU)
	if diff < 0.0:
		diff += TAU
	return absf(diff - PI)


# --- River Water Shader Plane & PBR Wooden Pontoon Bridge ---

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
			var sky_refl: Color = Color(0.82, 0.40, 0.24) if _biome == "river_crossing" else Color(0.62, 0.72, 0.68)
			r_mat.set_shader_parameter("sky_reflect_color", sky_refl)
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
	_shared_draw_calls += 1

	# 2. Wooden Pontoon Bridge at x = 0 spanning the river (2 draw calls via 2-surface ArrayMesh)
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
	_append_box_to_st(st_planks, Vector3(deck_w, 0.20, ramp_hyp), Vector3(0.0, ramp_mid_y, ramp_mid_z), ramp_pitch)
	_append_box_to_st(st_planks, Vector3(deck_w, 0.20, ramp_hyp), Vector3(0.0, ramp_mid_y, -ramp_mid_z), -ramp_pitch)

	# Side horizontal wooden guardrails (2 rails per side, chest-low tactical cover)
	var rail_x: float = BRIDGE_HALF_WIDTH - 0.08
	for side_s in [-1.0, 1.0]:
		var sx: float = rail_x * float(side_s)
		_append_box_to_st(st_planks, Vector3(0.14, 0.12, deck_len + 0.4), Vector3(sx, BRIDGE_DECK_Y + 0.42, 0.0), 0.0)
		_append_box_to_st(st_planks, Vector3(0.16, 0.14, deck_len + 0.4), Vector3(sx, BRIDGE_DECK_Y + 0.82, 0.0), 0.0)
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

	# Generate tangents so PBR normal maps render cleanly on bridge planks & logs
	st_planks.generate_tangents()
	st_logs.generate_tangents()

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
	_shared_draw_calls += 2

	# Bridge StaticBody3D (walkable deck + seamless approach ramps + side guardrails)
	var bridge_body: StaticBody3D = StaticBody3D.new()
	bridge_body.name = "WoodenPontoonBridgeCollider"
	bridge_body.position = Vector3(0.0, 0.0, _river_z)
	bridge_body.collision_layer = GameConstants.LAYER_WORLD_STATIC
	bridge_body.collision_mask = 0
	bridge_body.set_meta("surface_material", GameConstants.SurfaceMaterial.WOOD)

	var deck_col: CollisionShape3D = CollisionShape3D.new()
	var deck_box: BoxShape3D = BoxShape3D.new()
	deck_box.size = Vector3(deck_w, 0.32, deck_len)
	deck_col.shape = deck_box
	deck_col.position = Vector3(0.0, BRIDGE_DECK_Y - 0.16, 0.0)
	bridge_body.add_child(deck_col)

	var s_ramp_col: CollisionShape3D = CollisionShape3D.new()
	var s_ramp_box: BoxShape3D = BoxShape3D.new()
	s_ramp_box.size = Vector3(deck_w, 0.28, ramp_hyp + 0.2)
	s_ramp_col.shape = s_ramp_box
	s_ramp_col.position = Vector3(0.0, BRIDGE_DECK_Y - ramp_drop * 0.5 - 0.14, ramp_mid_z)
	s_ramp_col.rotation = Vector3(ramp_pitch, 0.0, 0.0)
	bridge_body.add_child(s_ramp_col)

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
		_shared_bridge_plank_mat.metallic = 0.0
		_shared_bridge_plank_mat.roughness = 0.90
		_shared_bridge_plank_mat.uv1_scale = Vector3(2.0, 2.0, 2.0)
		var plank_alb: Texture2D = _load_pbr_tex("wood_planks_albedo.png")
		var plank_nrm: Texture2D = _load_pbr_tex("wood_planks_normal.png")
		var plank_rgh: Texture2D = _load_pbr_tex("wood_planks_rough.png")
		if plank_alb != null:
			_shared_bridge_plank_mat.albedo_texture = plank_alb
			_shared_bridge_plank_mat.albedo_color = Color(0.90, 0.84, 0.76)
		else:
			_shared_bridge_plank_mat.albedo_color = Color(0.38, 0.27, 0.16)
		if plank_nrm != null:
			_shared_bridge_plank_mat.normal_enabled = true
			_shared_bridge_plank_mat.normal_texture = plank_nrm
			_shared_bridge_plank_mat.normal_scale = 1.05
		if plank_rgh != null:
			_shared_bridge_plank_mat.roughness_texture = plank_rgh

	if _shared_bridge_log_mat == null:
		_shared_bridge_log_mat = StandardMaterial3D.new()
		_shared_bridge_log_mat.metallic = 0.0
		_shared_bridge_log_mat.roughness = 0.82
		_shared_bridge_log_mat.uv1_scale = Vector3(1.5, 1.5, 1.5)
		var log_alb: Texture2D = _load_pbr_tex("tree_bark_albedo.png")
		var log_nrm: Texture2D = _load_pbr_tex("tree_bark_normal.png")
		var log_rgh: Texture2D = _load_pbr_tex("tree_bark_rough.png")
		if log_alb != null:
			_shared_bridge_log_mat.albedo_texture = log_alb
			_shared_bridge_log_mat.albedo_color = Color(0.64, 0.58, 0.50)
		else:
			_shared_bridge_log_mat.albedo_color = Color(0.20, 0.14, 0.09)
		if log_nrm != null:
			_shared_bridge_log_mat.normal_enabled = true
			_shared_bridge_log_mat.normal_texture = log_nrm
			_shared_bridge_log_mat.normal_scale = 1.15
		if log_rgh != null:
			_shared_bridge_log_mat.roughness_texture = log_rgh


func _append_box_to_st(st: SurfaceTool, size: Vector3, center: Vector3, rot_x: float, rot_z: float = 0.0) -> void:
	var hx: float = size.x * 0.5
	var hy: float = size.y * 0.5
	var hz: float = size.z * 0.5
	var basis: Basis = Basis.IDENTITY
	if absf(rot_x) > 0.0001 or absf(rot_z) > 0.0001:
		basis = Basis.from_euler(Vector3(rot_x, 0.0, rot_z))

	# 6 faces with outward normals and clockwise winding when viewed from outside
	var face_defs: Array = [
		[Vector3.UP, Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz)],
		[Vector3.DOWN, Vector3(-hx, -hy, hz), Vector3(hx, -hy, hz), Vector3(hx, -hy, -hz), Vector3(-hx, -hy, -hz)],
		[Vector3.BACK, Vector3(-hx, hy, hz), Vector3(hx, hy, hz), Vector3(hx, -hy, hz), Vector3(-hx, -hy, hz)],
		[Vector3.FORWARD, Vector3(hx, hy, -hz), Vector3(-hx, hy, -hz), Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz)],
		[Vector3.RIGHT, Vector3(hx, hy, hz), Vector3(hx, hy, -hz), Vector3(hx, -hy, -hz), Vector3(hx, -hy, hz)],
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
		_record_destructible_cover_candidates(ptype, Vector3(pvec.x, snapped_y, pvec.z), rot_y)
		if _is_large_corridor and (ptype == "sandbag_wall" or ptype == "fuel_barrel"):
			_disable_shadows_recursive(prop)
		_apply_large_corridor_vis_range(prop, 135.0)
		_register_sector_visual(prop, pvec.z, _estimate_prop_surfaces(ptype))
		idx += 1


func _record_destructible_cover_candidates(prop_type: String, center_pos: Vector3, rot_y_deg: float) -> void:
	var ptype_low: String = prop_type.strip_edges().to_lower()
	var cover_type: String = ""
	var cover_offset: float = 0.0
	match ptype_low:
		"sandbag_wall":
			cover_type = "sandbag"
			cover_offset = 1.18
		"brick_wall":
			cover_type = "wall"
			cover_offset = 1.10
		"bunker_log":
			cover_type = "wall"
			cover_offset = 2.70
		"dshk_nest":
			cover_type = "sandbag"
			cover_offset = 1.95
		_:
			return

	var basis_y: Basis = Basis(Vector3.UP, deg_to_rad(rot_y_deg))
	var local_z: Vector3 = (basis_y * Vector3.BACK)
	local_z.y = 0.0
	if local_z.length_squared() < 0.0001:
		local_z = Vector3.BACK
	else:
		local_z = local_z.normalized()

	for side_sign in [1.0, -1.0]:
		var s: float = float(side_sign)
		var nrm: Vector3 = local_z * s
		_cover_candidates_fort.append({
			"pos": center_pos + nrm * cover_offset,
			"normal": nrm,
			"cover_type": cover_type,
			"height": 1.2,
		})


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

	var grouped_batches: Dictionary = {} # batch_key -> { "model": String, "sector_idx": int, "xforms": Array }
	var use_sector_batches: bool = (_sectors_meta.size() >= 2)
	var idx: int = 0
	for item in (props_raw as Array):
		if not (item is Dictionary):
			continue
		var d: Dictionary = item as Dictionary
		var model_path: String = str(d.get("model", "")).strip_edges()
		var dlc_rel: String = str(d.get("dlc_rel_path", "")).strip_edges()
		if not dlc_rel.is_empty():
			var fb_model: String = str(d.get("fallback_model", model_path)).strip_edges()
			model_path = _resolve_chapter_pack_asset(_chapter_id, dlc_rel, fb_model)
			if model_path.is_empty():
				continue
			if not ResourceLoader.exists(model_path) and not FileAccess.file_exists(model_path):
				continue

		# Gate 1 Site Dossier Anti-Anachronism Guard: strictly 0 pagoda_gate.glb on ch01_xa_mat_1977
		if _chapter_id == "ch01_xa_mat_1977" and model_path.to_lower().ends_with("pagoda_gate.glb"):
			var gate_replacement: String = _resolve_chapter_pack_asset(_chapter_id, "models/border_gate_1977.glb", "")
			if gate_replacement.is_empty() or (not ResourceLoader.exists(gate_replacement) and not FileAccess.file_exists(gate_replacement)):
				continue
			model_path = gate_replacement

		if model_path.is_empty():
			continue

		var pvec: Vector3 = _parse_vec3(d.get("pos", [0.0, 0.0, 0.0]), Vector3.ZERO)
		var rot_y: float = float(d.get("rot_y", 0.0))
		var col_vec: Vector3 = _parse_vec3(d.get("collider", [4.0, 3.0, 4.0]), Vector3(4.0, 3.0, 4.0))
		var scale_v: float = maxf(float(d.get("scale", 1.0)), 0.1)
		var no_collider: bool = bool(d.get("no_collider", false))
		var walkable_arch: bool = bool(d.get("walkable_arch", false))

		var snapped_pos: Vector3 = Vector3(pvec.x, get_terrain_height(pvec.x, pvec.z) + pvec.y, pvec.z)
		var xform: Transform3D = Transform3D(Basis(Vector3.UP, deg_to_rad(rot_y)).scaled(Vector3(scale_v, scale_v, scale_v)), snapped_pos)

		var sec_idx: int = _sector_index_for_z(pvec.z) if use_sector_batches else 0
		var batch_key: String = "%d|%s" % [sec_idx, model_path] if use_sector_batches else model_path
		if not grouped_batches.has(batch_key):
			grouped_batches[batch_key] = {"model": model_path, "sector_idx": sec_idx, "xforms": []}
		(grouped_batches[batch_key]["xforms"] as Array).append(xform)

		var glow_raw: Variant = d.get("ambient_fire_glow", null)
		if glow_raw is Dictionary and not (glow_raw as Dictionary).is_empty():
			var gd: Dictionary = glow_raw as Dictionary
			var g_raw_pos: Vector3 = _parse_vec3(gd.get("pos", [pvec.x, pvec.y + 2.2, pvec.z]), Vector3(pvec.x, pvec.y + 2.2, pvec.z))
			var g_pos: Vector3 = Vector3(g_raw_pos.x, get_terrain_height(g_raw_pos.x, g_raw_pos.z) + g_raw_pos.y, g_raw_pos.z)
			var glow_light: OmniLight3D = OmniLight3D.new()
			glow_light.name = "AmbientFireGlow_%d" % idx
			glow_light.position = g_pos
			var hex_str: String = str(gd.get("color_hex", "#FF6A24")).strip_edges()
			glow_light.light_color = Color.html(hex_str) if Color.html_is_valid(hex_str) else Color(1.0, 0.416, 0.141)
			glow_light.light_energy = clampf(float(gd.get("energy", 2.4)), 0.1, 8.0)
			glow_light.omni_range = clampf(float(gd.get("radius", 18.0)), 2.0, 40.0)
			glow_light.omni_attenuation = 1.25
			glow_light.shadow_enabled = false
			container.add_child(glow_light)
			_register_sector_visual_by_index(glow_light, sec_idx, 0)

		if not no_collider:
			var body: StaticBody3D = StaticBody3D.new()
			body.name = "StaticCol_%d" % idx
			body.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(rot_y)), snapped_pos)
			body.collision_layer = GameConstants.LAYER_WORLD_STATIC
			body.collision_mask = 0
			body.set_meta("surface_material", _resolve_static_prop_surface(d, model_path))

			var m_low: String = model_path.to_lower()
			if m_low.ends_with("pagoda_gate.glb") or m_low.ends_with("border_gate_1977.glb") or walkable_arch:
				# Walkable center archway/roadway: two side pillars/posts + overhead lintel beam
				var arch_w: float = float(d.get("arch_width", 0.0))
				var pillar_x: float = maxf(arch_w * 0.5, maxf(col_vec.x * 0.36, 2.25))
				var pillar_h: float = maxf(col_vec.y, 4.0)
				for px in [-pillar_x, pillar_x]:
					var p_col: CollisionShape3D = CollisionShape3D.new()
					var p_box: BoxShape3D = BoxShape3D.new()
					p_box.size = Vector3(1.25, pillar_h, 1.25)
					p_col.shape = p_box
					p_col.position = Vector3(float(px), pillar_h * 0.5, 0.0)
					body.add_child(p_col)
				var top_col: CollisionShape3D = CollisionShape3D.new()
				var top_box: BoxShape3D = BoxShape3D.new()
				top_box.size = Vector3(maxf(pillar_x * 2.0 + 1.25, maxf(col_vec.x, 6.2)), 1.5, maxf(col_vec.z, 1.35))
				top_col.shape = top_box
				top_col.position = Vector3(0.0, pillar_h + 0.75, 0.0)
				body.add_child(top_col)
			else:
				var c_shape: CollisionShape3D = CollisionShape3D.new()
				var c_box: BoxShape3D = BoxShape3D.new()
				c_box.size = Vector3(maxf(col_vec.x, 0.4), maxf(col_vec.y, 0.4), maxf(col_vec.z, 0.4))
				c_shape.shape = c_box
				c_shape.position = Vector3(0.0, c_box.size.y * 0.5, 0.0)
				body.add_child(c_shape)

			container.add_child(body)
			_record_static_prop_cover_candidates(model_path, Transform3D(Basis(Vector3.UP, deg_to_rad(rot_y)), snapped_pos), col_vec)
		idx += 1

	# Emit MultiMeshInstance3D batches per unique static GLB model (sector-partitioned on Stage B corridors)
	for batch_key_v in grouped_batches.keys():
		var batch: Dictionary = grouped_batches[batch_key_v] as Dictionary
		var mpath: String = str(batch["model"])
		var b_sec_idx: int = int(batch["sector_idx"])
		var xforms: Array = batch["xforms"] as Array
		if xforms.is_empty():
			continue

		var extracted: Dictionary = _extract_mesh_and_local_xform(mpath)
		var mesh_res: Mesh = extracted.get("mesh", null) as Mesh
		var local_xf: Transform3D = extracted.get("local_xform", Transform3D.IDENTITY) as Transform3D
		var multi_node: bool = bool(extracted.get("multi_node", false))

		if mesh_res != null and not multi_node:
			var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
			var bname: String = mpath.get_file().get_basename()
			mmi.name = "StaticBatch_%s_S%d" % [bname, b_sec_idx] if use_sector_batches else "StaticBatch_%s" % bname
			var mm: MultiMesh = MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh_res
			mm.instance_count = xforms.size()
			for i in range(xforms.size()):
				var xf: Transform3D = (xforms[i] as Transform3D) * local_xf
				mm.set_instance_transform(i, xf)
			mmi.multimesh = mm
			var low_prof: bool = _is_large_corridor and _is_low_profile_static_prop(mpath)
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if low_prof else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			_apply_large_corridor_vis_range(mmi, 128.0 if low_prof else 142.0)
			container.add_child(mmi)
			var surf_dc: int = maxi(mesh_res.get_surface_count(), 1)
			if use_sector_batches:
				_register_sector_visual_by_index(mmi, b_sec_idx, surf_dc)
			else:
				_estimated_draw_calls += surf_dc
				_shared_draw_calls += surf_dc
		else:
			var resolved_mpath: String = _resolve_dlc_asset(mpath)
			if ResourceLoader.exists(resolved_mpath):
				var ps: PackedScene = ResourceLoader.load(resolved_mpath) as PackedScene
				if ps != null:
					var low_prof_inst: bool = _is_large_corridor and _is_low_profile_static_prop(mpath)
					for i in range(xforms.size()):
						var inst: Node3D = ps.instantiate() as Node3D
						if inst != null:
							inst.transform = xforms[i] as Transform3D
							if low_prof_inst:
								_disable_shadows_recursive(inst)
							_apply_large_corridor_vis_range(inst, 128.0 if low_prof_inst else 142.0)
							container.add_child(inst)
							var inst_dc: int = clampi(_count_mesh_surfaces_recursive(inst), 1, 4)
							if use_sector_batches:
								_register_sector_visual_by_index(inst, b_sec_idx, inst_dc)
							else:
								_estimated_draw_calls += inst_dc
								_shared_draw_calls += inst_dc


func _is_low_profile_static_prop(model_path: String) -> bool:
	var low: String = model_path.to_lower()
	return (
		low.contains("sandbag")
		or low.contains("crate_ammo")
		or low.contains("microprops")
		or low.contains("milestone")
		or low.contains("barbed_wire")
		or low.contains("notebook")
		or low.contains("brick_wall")
	)


func _resolve_static_prop_surface(prop_dict: Dictionary, model_path: String) -> int:
	if prop_dict.has("surface_material"):
		var raw_mat: Variant = prop_dict["surface_material"]
		if raw_mat is int or raw_mat is float:
			return int(raw_mat)
		var s: String = str(raw_mat).strip_edges().to_lower()
		match s:
			"wood":
				return GameConstants.SurfaceMaterial.WOOD
			"brick":
				return GameConstants.SurfaceMaterial.BRICK
			"sandbag":
				return GameConstants.SurfaceMaterial.SANDBAG
			"metal", "steel":
				return GameConstants.SurfaceMaterial.METAL
			"rock", "stone":
				return GameConstants.SurfaceMaterial.ROCK
			"dirt":
				return GameConstants.SurfaceMaterial.DIRT
	return _surface_for_model_path(model_path)


func _surface_for_model_path(model_path: String) -> int:
	var low: String = model_path.to_lower()
	if low.contains("stilt") or low.contains("bunker") or low.contains("watchtower") or low.contains("wood"):
		return GameConstants.SurfaceMaterial.WOOD
	if low.contains("sandbag"):
		return GameConstants.SurfaceMaterial.SANDBAG
	if low.contains("pagoda") or low.contains("brick"):
		return GameConstants.SurfaceMaterial.BRICK
	if low.contains("metal") or low.contains("steel") or low.contains("barrel") or low.contains("wire"):
		return GameConstants.SurfaceMaterial.METAL
	if low.contains("rock") or low.contains("boulder") or low.contains("stone"):
		return GameConstants.SurfaceMaterial.ROCK
	return GameConstants.SurfaceMaterial.DIRT


func _record_static_prop_cover_candidates(model_path: String, xform: Transform3D, col_vec: Vector3) -> void:
	var low: String = model_path.to_lower()
	var basis: Basis = xform.basis
	var origin: Vector3 = xform.origin
	var axis_x: Vector3 = basis * Vector3.RIGHT
	axis_x.y = 0.0
	axis_x = axis_x.normalized() if axis_x.length_squared() > 0.0001 else Vector3.RIGHT
	var axis_z: Vector3 = basis * Vector3.BACK
	axis_z.y = 0.0
	axis_z = axis_z.normalized() if axis_z.length_squared() > 0.0001 else Vector3.BACK

	if low.ends_with("pagoda_gate.glb"):
		# Cover anchors on front & back of the two stone pillars, leaving walkable center archway open
		for px_v in [-2.25, 2.25]:
			var px: float = float(px_v)
			for side_v in [1.0, -1.0]:
				var s: float = float(side_v)
				var nrm: Vector3 = axis_z * s
				var pos: Vector3 = origin + axis_x * px + nrm * 1.48
				_cover_candidates_static.append({
					"pos": pos,
					"normal": nrm,
					"cover_type": "wall",
					"height": 1.2,
				})
		return

	var ctype: String = "sandbag" if low.contains("sandbag") else "wall"
	var half_x: float = maxf(col_vec.x, 0.4) * 0.5
	var half_z: float = maxf(col_vec.z, 0.4) * 0.5

	for side_z_v in [1.0, -1.0]:
		var sz: float = float(side_z_v)
		var nz: Vector3 = axis_z * sz
		_cover_candidates_static.append({
			"pos": origin + nz * (half_z + 0.90),
			"normal": nz,
			"cover_type": ctype,
			"height": 1.2,
		})

	if low.contains("stilt") or col_vec.x >= 4.0:
		for side_x_v in [1.0, -1.0]:
			var sx: float = float(side_x_v)
			var nx: Vector3 = axis_x * sx
			_cover_candidates_static.append({
				"pos": origin + nx * (half_x + 0.90),
				"normal": nx,
				"cover_type": "wall",
				"height": 1.2,
			})


# --- Modular Enterable Indochina Architecture Kit (v3.9.0) ---

func _build_enterable_structures(chapter_data: Dictionary) -> void:
	_enterable_structures.clear()
	_cover_candidates_interior.clear()

	var ent_raw: Variant = chapter_data.get("enterable_structures", [])
	if not (ent_raw is Array) or (ent_raw as Array).is_empty():
		return

	var container: Node3D = Node3D.new()
	container.name = "EnterableStructures"
	_level_root.add_child(container)

	var idx: int = 0
	for item_v in (ent_raw as Array):
		if not (item_v is Dictionary):
			continue
		var d: Dictionary = item_v as Dictionary
		var sid: String = str(d.get("id", "enterable_%d" % idx)).strip_edges()
		if sid.is_empty():
			sid = "enterable_%d" % idx
		var stype: String = str(d.get("type", "stilt_house_enterable")).strip_edges().to_lower()
		var raw_pos: Vector3 = _parse_vec3(d.get("pos", [0.0, 0.0, 0.0]), Vector3.ZERO)
		var rot_y: float = float(d.get("rot_y", 0.0))

		var snapped_y: float = get_terrain_height(raw_pos.x, raw_pos.z) + raw_pos.y
		var snapped_pos: Vector3 = Vector3(raw_pos.x, snapped_y, raw_pos.z)
		var basis_y: Basis = Basis(Vector3.UP, deg_to_rad(rot_y))
		var xform: Transform3D = Transform3D(basis_y, snapped_pos)

		var struct_root: Node3D = Node3D.new()
		struct_root.name = "Enterable_%s" % sid
		struct_root.transform = xform
		struct_root.add_to_group("enterable_structure")
		struct_root.set_meta("structure_id", sid)
		struct_root.set_meta("structure_type", stype)
		container.add_child(struct_root)

		var glb_path: String = _resolve_enterable_glb_path(stype)
		var surf_mat: int = GameConstants.SurfaceMaterial.BRICK if stype.contains("colonnade") else GameConstants.SurfaceMaterial.WOOD
		var loaded_vis: bool = false
		var ent_dc: int = 0
		if not glb_path.is_empty():
			var resolved_glb: String = _resolve_dlc_asset(glb_path)
			if ResourceLoader.exists(resolved_glb):
				var ps: PackedScene = ResourceLoader.load(resolved_glb) as PackedScene
				if ps != null:
					var vis: Node3D = ps.instantiate() as Node3D
					if vis != null:
						vis.name = "VisualGLB"
						struct_root.add_child(vis)
						var surf_cnt: int = _count_mesh_surfaces_recursive(vis)
						ent_dc = clampi(surf_cnt, 1, 5)
						loaded_vis = true

		var col_body: StaticBody3D = StaticBody3D.new()
		col_body.name = "EnterableCollider"
		col_body.collision_layer = GameConstants.LAYER_WORLD_STATIC
		col_body.collision_mask = 0
		col_body.set_meta("surface_material", surf_mat)
		col_body.set_meta("structure_id", sid)
		struct_root.add_child(col_body)

		var boxes_spec: Array[Dictionary] = []
		var local_aabb: AABB = AABB()
		var local_floor_y: float = 0.0
		var openings: Array[Dictionary] = []

		match stype:
			"colonnade_enterable":
				local_floor_y = 0.16
				local_aabb = AABB(Vector3(-4.80, 0.05, -1.95), Vector3(9.60, 3.40, 3.90))
				boxes_spec = _build_colonnade_enterable_colliders(col_body)
				openings = [
					{"kind": "center_arch", "local_pos": Vector3(0.0, 1.40, -2.0), "size": Vector3(2.50, 2.80, 0.50)},
					{"kind": "west_end", "local_pos": Vector3(-5.0, 1.40, 0.0), "size": Vector3(0.50, 2.80, 3.50)},
					{"kind": "east_end", "local_pos": Vector3(5.0, 1.40, 0.0), "size": Vector3(0.50, 2.80, 3.50)},
					{"kind": "rear_open", "local_pos": Vector3(0.0, 1.40, 2.0), "size": Vector3(8.50, 2.80, 0.50)},
				]
				_queue_interior_cover(xform, Vector3(-3.0, 0.16, -1.05), Vector3(0.0, 0.0, 1.0), Vector3(0.0, 0.0, -1.0), 1.00, sid)
				_queue_interior_cover(xform, Vector3(3.0, 0.16, -1.05), Vector3(0.0, 0.0, 1.0), Vector3(0.0, 0.0, -1.0), 1.00, sid)

			"bunker_aframe_enterable":
				local_floor_y = 0.05
				local_aabb = AABB(Vector3(-2.25, -0.05, -1.92), Vector3(4.50, 2.30, 3.84))
				boxes_spec = _build_bunker_aframe_enterable_colliders(col_body)
				openings = [
					{"kind": "rear_doorway", "local_pos": Vector3(0.0, 1.10, 2.10), "size": Vector3(1.70, 2.20, 0.45)},
					{"kind": "front_firing_slit", "local_pos": Vector3(0.0, 1.45, -2.10), "size": Vector3(3.30, 0.54, 0.45)},
				]
				_queue_interior_cover(xform, Vector3(0.0, 0.05, -1.15), Vector3(0.0, 0.0, 1.0), Vector3(0.0, 0.0, -1.0), 1.18, sid)

			_:
				# Default: "stilt_house_enterable"
				stype = "stilt_house_enterable"
				local_floor_y = 1.42
				local_aabb = AABB(Vector3(-2.75, 1.35, -2.25), Vector3(5.50, 2.20, 4.50))
				boxes_spec = _build_stilt_house_enterable_colliders(col_body)
				openings = [
					{"kind": "rear_doorway", "local_pos": Vector3(0.0, 2.38, 2.38), "size": Vector3(2.00, 1.93, 0.40)},
					{"kind": "front_window", "local_pos": Vector3(0.0, 2.85, -2.38), "size": Vector3(2.40, 0.80, 0.40)},
					{"kind": "west_window", "local_pos": Vector3(-2.88, 2.85, 0.0), "size": Vector3(0.40, 0.80, 1.90)},
					{"kind": "east_window", "local_pos": Vector3(2.88, 2.85, 0.0), "size": Vector3(0.40, 0.80, 1.90)},
				]
				_queue_interior_cover(xform, Vector3(0.0, 1.42, -1.48), Vector3(0.0, 0.0, 1.0), Vector3(0.0, 0.0, -1.0), 1.05, sid)
				_queue_interior_cover(xform, Vector3(-1.95, 1.42, 0.0), Vector3(1.0, 0.0, 0.0), Vector3(-1.0, 0.0, 0.0), 1.05, sid)
				_queue_interior_cover(xform, Vector3(1.95, 1.42, 0.0), Vector3(-1.0, 0.0, 0.0), Vector3(1.0, 0.0, 0.0), 1.05, sid)

		if not loaded_vis:
			var fb_mi: MeshInstance3D = _build_enterable_fallback_mesh(boxes_spec, stype)
			if fb_mi != null:
				struct_root.add_child(fb_mi)
				ent_dc = 1

		_apply_large_corridor_vis_range(struct_root, 142.0)
		_register_sector_visual(struct_root, snapped_pos.z, ent_dc)

		_enterable_structures.append({
			"id": sid,
			"type": stype,
			"world_pos": snapped_pos,
			"rot_y": rot_y,
			"local_bounds_aabb": local_aabb,
			"transform_inv": xform.affine_inverse(),
			"floor_y": snapped_pos.y + local_floor_y,
			"firing_openings": openings,
			"node": struct_root,
		})
		idx += 1


func _resolve_enterable_glb_path(stype: String) -> String:
	match stype:
		"stilt_house_enterable":
			return GameConstants.ENTERABLE_STILT_HOUSE_GLB
		"colonnade_enterable":
			return GameConstants.ENTERABLE_COLONNADE_GLB
		"bunker_aframe_enterable":
			return GameConstants.ENTERABLE_BUNKER_AFRAME_GLB
		_:
			return GameConstants.ENTERABLE_STILT_HOUSE_GLB


func _add_enterable_box(body: StaticBody3D, out_specs: Array[Dictionary], size: Vector3, pos: Vector3, rot_x: float = 0.0, cname: String = "ColBox", rot_z: float = 0.0) -> void:
	var col: CollisionShape3D = CollisionShape3D.new()
	col.name = cname
	col.shape = _get_shared_box_shape(size)
	col.position = pos
	if absf(rot_x) > 0.0001 or absf(rot_z) > 0.0001:
		col.rotation = Vector3(rot_x, 0.0, rot_z)
	body.add_child(col)
	out_specs.append({"size": size, "pos": pos, "rot_x": rot_x, "rot_z": rot_z})


func _build_stilt_house_enterable_colliders(body: StaticBody3D) -> Array[Dictionary]:
	var specs: Array[Dictionary] = []
	# Elevated floor slab: Y = 1.30..1.42, 6.0m x 5.0m
	_add_enterable_box(body, specs, Vector3(6.0, 0.12, 5.0), Vector3(0.0, 1.36, 0.0), 0.0, "FloorSlab")

	# Smooth walkable rear access ramp: X:[-1.1..+1.1], from (Z=+5.10, Y=0.0) up to (Z=+2.50, Y=1.40) (~28.3 deg)
	var ramp_run: float = 2.60
	var ramp_rise: float = 1.40
	var ramp_angle: float = atan2(ramp_rise, ramp_run)
	var ramp_len: float = sqrt(ramp_run * ramp_run + ramp_rise * ramp_rise) + 0.18
	var ramp_thick: float = 0.16
	var ramp_mid_top: Vector3 = Vector3(0.0, ramp_rise * 0.5, 3.80)
	var ramp_normal: Vector3 = Vector3(0.0, cos(ramp_angle), sin(ramp_angle))
	var ramp_center: Vector3 = ramp_mid_top - ramp_normal * (ramp_thick * 0.5)
	_add_enterable_box(body, specs, Vector3(2.20, ramp_thick, ramp_len), ramp_center, ramp_angle, "RearStairRamp")

	# Supporting corner & mid timber stilts beneath elevated floor (Y = 0.0..1.30)
	for sx in [-2.80, 2.80]:
		for sz in [-2.30, 0.0, 2.30]:
			_add_enterable_box(body, specs, Vector3(0.30, 1.30, 0.30), Vector3(float(sx), 0.65, float(sz)), 0.0, "StiltPost")

	# Rear wall (Z = +2.38, thickness 0.24): OPEN DOORWAY X:[-1.0..+1.0], Y:[1.40..3.35]
	_add_enterable_box(body, specs, Vector3(2.00, 2.18, 0.24), Vector3(-2.00, 2.51, 2.38), 0.0, "RearWallLeft")
	_add_enterable_box(body, specs, Vector3(2.00, 2.18, 0.24), Vector3(2.00, 2.51, 2.38), 0.0, "RearWallRight")
	_add_enterable_box(body, specs, Vector3(2.00, 0.25, 0.24), Vector3(0.0, 3.475, 2.38), 0.0, "RearDoorLintel")

	# Front wall (Z = -2.38, thickness 0.24): OPEN WAIST-HIGH FIRING WINDOW X:[-1.20..+1.20], Y:[2.45..3.25]
	_add_enterable_box(body, specs, Vector3(6.00, 1.03, 0.24), Vector3(0.0, 1.935, -2.38), 0.0, "FrontSill")
	_add_enterable_box(body, specs, Vector3(6.00, 0.35, 0.24), Vector3(0.0, 3.425, -2.38), 0.0, "FrontLintel")
	_add_enterable_box(body, specs, Vector3(1.80, 0.80, 0.24), Vector3(-2.10, 2.85, -2.38), 0.0, "FrontPierL")
	_add_enterable_box(body, specs, Vector3(1.80, 0.80, 0.24), Vector3(2.10, 2.85, -2.38), 0.0, "FrontPierR")

	# Left & Right side walls (X = +/-2.88, thickness 0.24): OPEN FIRING WINDOWS Z:[-0.95..+0.95], Y:[2.45..3.25]
	for side_x in [-2.88, 2.88]:
		var sx_f: float = float(side_x)
		_add_enterable_box(body, specs, Vector3(0.24, 1.03, 4.52), Vector3(sx_f, 1.935, 0.0), 0.0, "SideSill")
		_add_enterable_box(body, specs, Vector3(0.24, 0.35, 4.52), Vector3(sx_f, 3.425, 0.0), 0.0, "SideLintel")
		_add_enterable_box(body, specs, Vector3(0.24, 0.80, 1.31), Vector3(sx_f, 2.85, -1.605), 0.0, "SidePierF")
		_add_enterable_box(body, specs, Vector3(0.24, 0.80, 1.31), Vector3(sx_f, 2.85, 1.605), 0.0, "SidePierR")

	# Pitched roof solid cap above headroom
	_add_enterable_box(body, specs, Vector3(6.40, 0.35, 5.40), Vector3(0.0, 3.78, 0.0), 0.0, "RoofCap")
	return specs


func _build_colonnade_enterable_colliders(body: StaticBody3D) -> Array[Dictionary]:
	var specs: Array[Dictionary] = []
	# Terrace floor slab: Y = 0.0..0.16, 10.0m x 4.4m
	_add_enterable_box(body, specs, Vector3(10.0, 0.16, 4.40), Vector3(0.0, 0.08, 0.0), 0.0, "TerraceFloor")

	# Subtle low entry step bevels (~17 deg) along rear, center front arch & open west/east ends so walking onto 0.16m terrace never snags
	var bevel_ang: float = atan2(0.16, 0.52)
	_add_enterable_box(body, specs, Vector3(9.40, 0.08, 0.56), Vector3(0.0, 0.05, 2.42), bevel_ang, "RearBevel")
	_add_enterable_box(body, specs, Vector3(2.40, 0.08, 0.56), Vector3(0.0, 0.05, -2.42), -bevel_ang, "CenterArchBevel")
	_add_enterable_box(body, specs, Vector3(0.56, 0.08, 3.50), Vector3(-5.22, 0.05, 0.0), 0.0, "WestEndBevel", bevel_ang)
	_add_enterable_box(body, specs, Vector3(0.56, 0.08, 3.50), Vector3(5.22, 0.05, 0.0), 0.0, "EastEndBevel", -bevel_ang)

	# 8 individual colonnade pillars (0.45 x 3.34 x 0.45 at X = +/-4.5, +/-1.5, Z = +/-2.0)
	for px in [-4.5, -1.5, 1.5, 4.5]:
		for pz in [-2.0, 2.0]:
			_add_enterable_box(body, specs, Vector3(0.45, 3.34, 0.45), Vector3(float(px), 1.83, float(pz)), 0.0, "Pillar")

	# 2 low outer front parapet walls (Y = 0.16..1.12, X = [-4.2..-1.8] & [+1.8..+4.2] at Z = -2.0)
	_add_enterable_box(body, specs, Vector3(2.40, 0.96, 0.26), Vector3(-3.0, 0.64, -2.0), 0.0, "FrontParapetL")
	_add_enterable_box(body, specs, Vector3(2.40, 0.96, 0.26), Vector3(3.0, 0.64, -2.0), 0.0, "FrontParapetR")

	# Overhead colonnade roof beam slab
	_add_enterable_box(body, specs, Vector3(10.20, 0.36, 4.60), Vector3(0.0, 3.68, 0.0), 0.0, "RoofBeam")
	return specs


func _build_bunker_aframe_enterable_colliders(body: StaticBody3D) -> Array[Dictionary]:
	var specs: Array[Dictionary] = []
	# Interior timber/earth floor: Y = 0.0..0.05
	_add_enterable_box(body, specs, Vector3(5.00, 0.05, 4.20), Vector3(0.0, 0.025, 0.0), 0.0, "BunkerFloor")

	# Left & Right A-frame log walls (X = +/-2.50, 0.45m thick)
	_add_enterable_box(body, specs, Vector3(0.45, 2.35, 4.40), Vector3(-2.50, 1.175, 0.0), 0.0, "LeftWall")
	_add_enterable_box(body, specs, Vector3(0.45, 2.35, 4.40), Vector3(2.50, 1.175, 0.0), 0.0, "RightWall")

	# Rear entry wall (Z = +2.10): WIDE OPEN DOORWAY X:[-0.85..+0.85], Y:[0.0..2.20]
	_add_enterable_box(body, specs, Vector3(1.65, 2.35, 0.36), Vector3(-1.675, 1.175, 2.10), 0.0, "RearJambL")
	_add_enterable_box(body, specs, Vector3(1.65, 2.35, 0.36), Vector3(1.675, 1.175, 2.10), 0.0, "RearJambR")
	_add_enterable_box(body, specs, Vector3(1.70, 0.15, 0.36), Vector3(0.0, 2.275, 2.10), 0.0, "RearLintel")

	# Front fortified wall (Z = -2.10): WIDE OPEN FIRING SLIT X:[-1.65..+1.65], Y:[1.18..1.72]
	_add_enterable_box(body, specs, Vector3(5.00, 1.18, 0.36), Vector3(0.0, 0.59, -2.10), 0.0, "FrontBreastwork")
	_add_enterable_box(body, specs, Vector3(5.00, 0.63, 0.36), Vector3(0.0, 2.035, -2.10), 0.0, "FrontLintel")
	_add_enterable_box(body, specs, Vector3(0.85, 0.54, 0.36), Vector3(-2.075, 1.45, -2.10), 0.0, "FrontCheekL")
	_add_enterable_box(body, specs, Vector3(0.85, 0.54, 0.36), Vector3(2.075, 1.45, -2.10), 0.0, "FrontCheekR")

	# Overhead reinforced log/earth roof (Y = 2.25..2.85)
	_add_enterable_box(body, specs, Vector3(5.40, 0.60, 4.60), Vector3(0.0, 2.55, 0.0), 0.0, "BunkerRoof")
	return specs


func _queue_interior_cover(
	xform: Transform3D,
	local_pos: Vector3,
	local_normal: Vector3,
	local_fire_dir: Vector3,
	cover_height: float,
	structure_id: String
) -> void:
	var w_pos: Vector3 = xform * local_pos
	var w_nrm: Vector3 = (xform.basis * local_normal)
	w_nrm.y = 0.0
	w_nrm = w_nrm.normalized() if w_nrm.length_squared() > 0.001 else Vector3.BACK
	var w_fire: Vector3 = (xform.basis * local_fire_dir)
	w_fire.y = 0.0
	w_fire = w_fire.normalized() if w_fire.length_squared() > 0.001 else -w_nrm
	_cover_candidates_interior.append({
		"pos": w_pos,
		"normal": w_nrm,
		"fire_dir": w_fire,
		"cover_type": "wall",
		"height": cover_height,
		"structure_id": structure_id,
	})


func _build_enterable_fallback_mesh(boxes_spec: Array[Dictionary], stype: String) -> MeshInstance3D:
	if boxes_spec.is_empty():
		return null
	if _shared_enterable_mat == null:
		_shared_enterable_mat = StandardMaterial3D.new()
		_shared_enterable_mat.roughness = 0.88
		_shared_enterable_mat.metallic = 0.0
		_shared_enterable_mat.albedo_color = Color(0.56, 0.48, 0.36) if stype.contains("colonnade") else Color(0.36, 0.26, 0.17)
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b_v in boxes_spec:
		var b: Dictionary = b_v as Dictionary
		_append_box_to_st(st, b["size"] as Vector3, b["pos"] as Vector3, float(b.get("rot_x", 0.0)), float(b.get("rot_z", 0.0)))
	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_material(0, _shared_enterable_mat)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "FallbackEnterableMesh"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi


func _count_mesh_surfaces_recursive(node: Node) -> int:
	var total: int = 0
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			total += maxi(mi.mesh.get_surface_count(), 1)
	for ch in node.get_children():
		total += _count_mesh_surfaces_recursive(ch)
	return total


# --- Shadow-Free Resupply Ammo Crates with Warm-Gold Beacon Strips ---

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

	var crate_path: String = _resolve_dlc_asset(AMMO_CRATE_GLB)
	var crate_ps: PackedScene = null
	if ResourceLoader.exists(crate_path):
		crate_ps = ResourceLoader.load(crate_path) as PackedScene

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

		var crate_dc: int = 0
		if crate_ps != null:
			var vis: Node3D = crate_ps.instantiate() as Node3D
			if vis != null:
				vis.name = "CrateVisual"
				_disable_shadows_recursive(vis)
				crate_body.add_child(vis)
				crate_dc += 3
		else:
			var fb_mi: MeshInstance3D = MeshInstance3D.new()
			var fb_box: BoxMesh = BoxMesh.new()
			fb_box.size = Vector3(0.92, 0.46, 0.54)
			fb_mi.mesh = fb_box
			fb_mi.position = Vector3(0.0, 0.23, 0.0)
			fb_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			crate_body.add_child(fb_mi)
			crate_dc += 1

		var beacon_mi: MeshInstance3D = MeshInstance3D.new()
		beacon_mi.name = "BeaconStrip"
		beacon_mi.mesh = beacon_box
		beacon_mi.material_override = _shared_beacon_mat
		beacon_mi.position = Vector3(0.0, 0.51, 0.0)
		beacon_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		crate_body.add_child(beacon_mi)
		crate_dc += 1

		container.add_child(crate_body)
		_apply_large_corridor_vis_range(crate_body, 128.0)
		_register_sector_visual(crate_body, cpos.z, crate_dc)
		_ammo_crates.append(crate_body)
		idx += 1


func _disable_shadows_recursive(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_disable_shadows_recursive(child)


# --- Live MilSim Firing Range & 5-Weapon Swap Rack (ch00_thao_truong) ---

func _init_firing_range_lane(chapter_data: Dictionary) -> void:
	_has_firing_range_lane = false
	var fr_raw: Variant = chapter_data.get("firing_range", null)
	if not (fr_raw is Dictionary) or (fr_raw as Dictionary).is_empty():
		return
	var fr: Dictionary = fr_raw as Dictionary
	_has_firing_range_lane = true
	_range_lane_min_x = RANGE_DEFAULT_LANE_MIN_X
	_range_lane_max_x = RANGE_DEFAULT_LANE_MAX_X
	_range_lane_min_z = RANGE_DEFAULT_LANE_MIN_Z
	_range_lane_max_z = RANGE_DEFAULT_LANE_MAX_Z

	var targets_raw: Variant = fr.get("targets", [])
	if targets_raw is Array:
		for t_item in (targets_raw as Array):
			if not (t_item is Dictionary):
				continue
			var td: Dictionary = t_item as Dictionary
			var tp: Vector3 = _parse_vec3(td.get("pos", [12.5, 0.0, 33.0]), Vector3(12.5, 0.0, 33.0))
			var span: float = maxf(float(td.get("patrol_span_x", 0.0)), 0.0)
			_range_lane_min_x = minf(_range_lane_min_x, tp.x - span - 2.0)
			_range_lane_max_x = maxf(_range_lane_max_x, tp.x + span + 2.0)
			_range_lane_min_z = minf(_range_lane_min_z, tp.z - 4.0)
			_range_lane_max_z = maxf(_range_lane_max_z, tp.z + 4.0)


func _is_in_firing_range_lane(x: float, z: float, pad: float = 0.0) -> bool:
	if not _has_firing_range_lane:
		return false
	return (
		x >= (_range_lane_min_x - pad)
		and x <= (_range_lane_max_x + pad)
		and z >= (_range_lane_min_z - pad)
		and z <= (_range_lane_max_z + pad)
	)


func _ensure_range_materials() -> void:
	if _range_wood_mat == null:
		_range_wood_mat = StandardMaterial3D.new()
		_range_wood_mat.metallic = 0.0
		_range_wood_mat.roughness = 0.88
		_range_wood_mat.uv1_scale = Vector3(1.5, 1.5, 1.5)
		var wood_alb: Texture2D = _load_pbr_tex("wood_planks_albedo.png")
		var wood_nrm: Texture2D = _load_pbr_tex("wood_planks_normal.png")
		var wood_rgh: Texture2D = _load_pbr_tex("wood_planks_rough.png")
		if wood_alb != null:
			_range_wood_mat.albedo_texture = wood_alb
			_range_wood_mat.albedo_color = Color(0.76, 0.64, 0.48)
		else:
			_range_wood_mat.albedo_color = Color(0.36, 0.25, 0.15)
		if wood_nrm != null:
			_range_wood_mat.normal_enabled = true
			_range_wood_mat.normal_texture = wood_nrm
			_range_wood_mat.normal_scale = 0.95
		if wood_rgh != null:
			_range_wood_mat.roughness_texture = wood_rgh

	if _range_steel_mat == null:
		_range_steel_mat = StandardMaterial3D.new()
		_range_steel_mat.albedo_color = Color(0.24, 0.27, 0.29)
		_range_steel_mat.metallic = 0.72
		_range_steel_mat.roughness = 0.44

	if _range_head_mat == null:
		_range_head_mat = StandardMaterial3D.new()
		_range_head_mat.albedo_color = Color(0.76, 0.14, 0.12)
		_range_head_mat.metallic = 0.55
		_range_head_mat.roughness = 0.42


func _build_weapon_rack_mesh() -> ArrayMesh:
	var st_wood: SurfaceTool = SurfaceTool.new()
	st_wood.begin(Mesh.PRIMITIVE_TRIANGLES)

	var st_steel: SurfaceTool = SurfaceTool.new()
	st_steel.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Timber A-frame rack base, twin upright posts, buttstock tray & barrel rest rail
	_append_box_to_st(st_wood, Vector3(2.04, 0.10, 0.62), Vector3(0.0, 0.05, 0.0), 0.0)
	_append_box_to_st(st_wood, Vector3(1.94, 0.07, 0.44), Vector3(0.0, 0.22, 0.04), 0.0)
	_append_box_to_st(st_wood, Vector3(0.11, 1.32, 0.12), Vector3(-0.94, 0.68, -0.10), 0.0)
	_append_box_to_st(st_wood, Vector3(0.11, 1.32, 0.12), Vector3(0.94, 0.68, -0.10), 0.0)
	_append_box_to_st(st_wood, Vector3(2.02, 0.10, 0.14), Vector3(0.0, 0.96, -0.10), 0.0)
	_append_box_to_st(st_wood, Vector3(2.06, 0.12, 0.16), Vector3(0.0, 1.32, -0.10), 0.0)
	_append_box_to_st(st_wood, Vector3(0.09, 1.24, 0.09), Vector3(-0.94, 0.64, 0.14), -0.22)
	_append_box_to_st(st_wood, Vector3(0.09, 1.24, 0.09), Vector3(0.94, 0.64, 0.14), -0.22)

	# Gunmetal reinforcement brackets & 5 weapon bay dividers + upright weapon silhouettes (AKM, RPD, B41, M79, K54)
	_append_box_to_st(st_steel, Vector3(1.96, 0.04, 0.06), Vector3(0.0, 0.98, 0.01), 0.0)
	_append_box_to_st(st_steel, Vector3(0.14, 0.14, 0.18), Vector3(-0.94, 0.12, -0.10), 0.0)
	_append_box_to_st(st_steel, Vector3(0.14, 0.14, 0.18), Vector3(0.94, 0.12, -0.10), 0.0)

	var bay_x: Array[float] = [-0.72, -0.36, 0.0, 0.36, 0.72]
	# Bay 0: AKM rifle silhouette
	_append_box_to_st(st_steel, Vector3(0.055, 0.92, 0.07), Vector3(bay_x[0], 0.72, 0.03), -0.08)
	_append_box_to_st(st_steel, Vector3(0.045, 0.18, 0.10), Vector3(bay_x[0], 0.62, 0.10), 0.25)
	# Bay 1: RPD LMG + drum mag silhouette
	_append_box_to_st(st_steel, Vector3(0.075, 1.02, 0.085), Vector3(bay_x[1], 0.76, 0.03), -0.07)
	_append_box_to_st(st_steel, Vector3(0.14, 0.14, 0.10), Vector3(bay_x[1], 0.64, 0.11), 0.0)
	# Bay 2: B41 RPG-7 launch tube + warhead cone silhouette
	_append_box_to_st(st_steel, Vector3(0.09, 1.08, 0.09), Vector3(bay_x[2], 0.79, 0.02), -0.06)
	_append_box_to_st(st_steel, Vector3(0.13, 0.22, 0.13), Vector3(bay_x[2], 1.24, -0.01), -0.06)
	# Bay 3: M79 40mm grenade launcher silhouette
	_append_box_to_st(st_steel, Vector3(0.08, 0.78, 0.085), Vector3(bay_x[3], 0.65, 0.04), -0.09)
	# Bay 4: K54 pistol tray + sidearm silhouette
	_append_box_to_st(st_steel, Vector3(0.24, 0.035, 0.20), Vector3(bay_x[4], 0.74, 0.06), 0.0)
	_append_box_to_st(st_steel, Vector3(0.045, 0.08, 0.18), Vector3(bay_x[4], 0.80, 0.06), 0.0)

	st_wood.generate_tangents()
	var rack_mesh: ArrayMesh = ArrayMesh.new()
	st_wood.commit(rack_mesh)
	rack_mesh.surface_set_material(0, _range_wood_mat)
	st_steel.commit(rack_mesh)
	rack_mesh.surface_set_material(1, _range_steel_mat)
	return rack_mesh


func _build_range_target_meshes() -> Dictionary:
	# 1. Timber stand post & ground sled (shared across all targets via MultiMesh -> 1 draw call)
	var st_post: SurfaceTool = SurfaceTool.new()
	st_post.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_box_to_st(st_post, Vector3(0.90, 0.09, 0.16), Vector3(0.0, 0.045, 0.0), 0.0)
	_append_box_to_st(st_post, Vector3(0.18, 0.08, 0.68), Vector3(0.0, 0.04, 0.0), 0.0)
	_append_box_to_st(st_post, Vector3(0.08, 0.48, 0.11), Vector3(-0.18, 0.24, 0.0), 0.0)
	_append_box_to_st(st_post, Vector3(0.08, 0.48, 0.11), Vector3(0.18, 0.24, 0.0), 0.0)
	_append_box_to_st(st_post, Vector3(0.46, 0.06, 0.06), Vector3(0.0, RANGE_HINGE_Y, 0.0), 0.0)
	st_post.generate_tangents()
	var post_mesh: ArrayMesh = ArrayMesh.new()
	st_post.commit(post_mesh)
	post_mesh.surface_set_material(0, _range_wood_mat)

	# 2. Steel torso silhouette plate relative to hinge pivot (shared MultiMesh -> 1 draw call)
	var st_torso: SurfaceTool = SurfaceTool.new()
	st_torso.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_box_to_st(st_torso, Vector3(0.12, 0.22, 0.055), Vector3(0.0, 0.11, 0.0), 0.0)
	_append_box_to_st(st_torso, Vector3(0.44, 0.34, 0.06), Vector3(0.0, 0.36, 0.0), 0.0)
	_append_box_to_st(st_torso, Vector3(0.56, 0.48, 0.06), Vector3(0.0, 0.74, 0.0), 0.0)
	var torso_mesh: ArrayMesh = ArrayMesh.new()
	st_torso.commit(torso_mesh)
	torso_mesh.surface_set_material(0, _range_steel_mat)

	# 3. Crimson head silhouette plate relative to hinge pivot (shared MultiMesh -> 1 draw call)
	var st_head: SurfaceTool = SurfaceTool.new()
	st_head.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_box_to_st(st_head, Vector3(0.11, 0.09, 0.05), Vector3(0.0, 1.01, 0.0), 0.0)
	_append_box_to_st(st_head, Vector3(0.26, 0.30, 0.065), Vector3(0.0, 1.18, 0.0), 0.0)
	var head_mesh: ArrayMesh = ArrayMesh.new()
	st_head.commit(head_mesh)
	head_mesh.surface_set_material(0, _range_head_mat)

	return {
		"post": post_mesh,
		"torso": torso_mesh,
		"head": head_mesh,
	}


func _build_firing_range(chapter_data: Dictionary) -> void:
	var fr_raw: Variant = chapter_data.get("firing_range", null)
	if not (fr_raw is Dictionary) or (fr_raw as Dictionary).is_empty():
		return
	var fr: Dictionary = fr_raw as Dictionary

	_ensure_range_materials()

	var container: Node3D = Node3D.new()
	container.name = "FiringRange"
	_level_root.add_child(container)

	_range_available_weapons.clear()
	var aw_raw: Variant = fr.get("available_weapons", ["akm", "rpd", "b41", "m79", "k54"])
	if aw_raw is Array:
		for w_v in (aw_raw as Array):
			var wid: String = str(w_v).strip_edges().to_lower()
			if not wid.is_empty():
				_range_available_weapons.append(wid)
	if _range_available_weapons.is_empty():
		_range_available_weapons = ["akm", "rpd", "b41", "m79", "k54"]

	# 1. Wooden/Steel 5-Weapon Swap Rack (<= 2 draw calls)
	if fr.has("weapon_rack_pos"):
		var rack_raw: Vector3 = _parse_vec3(fr.get("weapon_rack_pos"), Vector3(3.8, 0.0, 45.2))
		var rack_rot_y: float = float(fr.get("weapon_rack_rot_y", 0.0))
		var rack_y: float = get_terrain_height(rack_raw.x, rack_raw.z) + rack_raw.y
		var rack_pos: Vector3 = Vector3(rack_raw.x, rack_y, rack_raw.z)
		_weapon_rack_pos = rack_pos
		_has_weapon_rack = true

		var rack_body: StaticBody3D = StaticBody3D.new()
		rack_body.name = "WeaponSwapRack"
		rack_body.position = rack_pos
		rack_body.rotation_degrees = Vector3(0.0, rack_rot_y, 0.0)
		rack_body.collision_layer = GameConstants.LAYER_WORLD_STATIC
		rack_body.collision_mask = 0
		rack_body.add_to_group("weapon_rack")
		rack_body.set_meta("surface_material", GameConstants.SurfaceMaterial.WOOD)
		rack_body.set_meta("available_weapons", _range_available_weapons.duplicate())

		var rack_col: CollisionShape3D = CollisionShape3D.new()
		rack_col.name = "RackCollision"
		rack_col.shape = _get_shared_box_shape(Vector3(2.12, 1.38, 0.68))
		rack_col.position = Vector3(0.0, 0.69, 0.0)
		rack_body.add_child(rack_col)

		var rack_mi: MeshInstance3D = MeshInstance3D.new()
		rack_mi.name = "WeaponRackMesh"
		rack_mi.mesh = _build_weapon_rack_mesh()
		rack_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rack_body.add_child(rack_mi)

		container.add_child(rack_body)
		_weapon_rack_node = rack_body
		_estimated_draw_calls += 2

	# 2. Silhouette Firing Range Targets (3 shared MultiMeshes across all targets = 3 draw calls total)
	var targets_raw: Variant = fr.get("targets", [])
	if not (targets_raw is Array):
		return

	var valid_specs: Array[Dictionary] = []
	for item_v in (targets_raw as Array):
		if item_v is Dictionary:
			valid_specs.append(item_v as Dictionary)
	if valid_specs.is_empty():
		return

	var meshes: Dictionary = _build_range_target_meshes()
	var count: int = valid_specs.size()
	var range_aabb: AABB = AABB(Vector3(-90.0, -25.0, -110.0), Vector3(180.0, 55.0, 220.0))

	_range_post_mm = MultiMesh.new()
	_range_post_mm.transform_format = MultiMesh.TRANSFORM_3D
	_range_post_mm.mesh = meshes["post"] as Mesh
	_range_post_mm.instance_count = count

	var post_mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	post_mmi.name = "RangeTargetPostsMMI"
	post_mmi.multimesh = _range_post_mm
	post_mmi.custom_aabb = range_aabb
	post_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	container.add_child(post_mmi)

	_range_torso_mm = MultiMesh.new()
	_range_torso_mm.transform_format = MultiMesh.TRANSFORM_3D
	_range_torso_mm.mesh = meshes["torso"] as Mesh
	_range_torso_mm.instance_count = count

	var torso_mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	torso_mmi.name = "RangeTargetTorsosMMI"
	torso_mmi.multimesh = _range_torso_mm
	torso_mmi.custom_aabb = range_aabb
	torso_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	container.add_child(torso_mmi)

	_range_head_mm = MultiMesh.new()
	_range_head_mm.transform_format = MultiMesh.TRANSFORM_3D
	_range_head_mm.mesh = meshes["head"] as Mesh
	_range_head_mm.instance_count = count

	var head_mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	head_mmi.name = "RangeTargetHeadsMMI"
	head_mmi.multimesh = _range_head_mm
	head_mmi.custom_aabb = range_aabb
	head_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	container.add_child(head_mmi)

	_estimated_draw_calls += 3

	var torso_shape: BoxShape3D = _get_shared_box_shape(Vector3(0.56, 0.84, 0.14))
	var head_shape: BoxShape3D = _get_shared_box_shape(Vector3(0.28, 0.32, 0.20))

	for idx in range(count):
		var td: Dictionary = valid_specs[idx]
		var tgt_id: String = str(td.get("id", "tgt_%d" % idx))
		var dist_m: float = maxf(float(td.get("distance_m", 25.0)), 1.0)
		var raw_pos: Vector3 = _parse_vec3(td.get("pos", [12.5, 0.0, 33.0]), Vector3(12.5, 0.0, 33.0))
		var is_moving: bool = bool(td.get("moving", false))
		var patrol_span_x: float = maxf(float(td.get("patrol_span_x", 3.5 if is_moving else 0.0)), 0.0)
		var move_speed: float = maxf(float(td.get("speed", 1.6 if is_moving else 0.0)), 0.0)
		var snapped_y: float = get_terrain_height(raw_pos.x, raw_pos.z) + raw_pos.y
		var base_pos: Vector3 = Vector3(raw_pos.x, snapped_y, raw_pos.z)

		var target_root: Node3D = Node3D.new()
		target_root.name = "RangeTarget_%s" % tgt_id
		target_root.position = base_pos
		target_root.add_to_group("range_target")
		target_root.set_meta("target_id", tgt_id)
		target_root.set_meta("distance_m", dist_m)
		target_root.set_meta("is_moving", is_moving)
		target_root.set_meta("patrol_span_x", patrol_span_x)
		target_root.set_meta("speed", move_speed)
		target_root.set_meta("base_pos", base_pos)
		target_root.set_meta("tilt_angle", 0.0)
		target_root.set_meta("hit_count", 0)
		target_root.set_meta("surface_material", GameConstants.SurfaceMaterial.METAL)

		var dmg_comp: DamageableComponent = DamageableComponent.new()
		dmg_comp.name = "DamageableComponent"
		dmg_comp.faction = GameConstants.FACTION_KR
		dmg_comp.max_hp = 999999.0
		dmg_comp.current_hp = 999999.0
		dmg_comp.display_name = "Bia %.0fm" % dist_m
		dmg_comp.head_multiplier = 2.5
		target_root.add_child(dmg_comp)

		var pivot: Node3D = Node3D.new()
		pivot.name = "TargetPivot"
		pivot.position = Vector3(0.0, RANGE_HINGE_Y, 0.0)
		target_root.add_child(pivot)

		var torso_body: StaticBody3D = StaticBody3D.new()
		torso_body.name = "TorsoBody"
		torso_body.collision_layer = GameConstants.LAYER_DESTRUCTIBLE
		torso_body.collision_mask = 0
		torso_body.set_meta("hit_zone", GameConstants.HitZone.TORSO)
		torso_body.set_meta("surface_material", GameConstants.SurfaceMaterial.METAL)
		torso_body.position = Vector3(0.0, RANGE_HINGE_Y, 0.0) + RANGE_TORSO_LOCAL_OFFSET

		var torso_col: CollisionShape3D = CollisionShape3D.new()
		torso_col.name = "TorsoShape"
		torso_col.shape = torso_shape
		torso_body.add_child(torso_col)
		target_root.add_child(torso_body)

		var head_area: Area3D = Area3D.new()
		head_area.name = "HeadHitbox"
		head_area.collision_layer = GameConstants.LAYER_PROJECTILE_HITBOX
		head_area.collision_mask = 0
		head_area.monitoring = false
		head_area.monitorable = true
		head_area.set_meta("hit_zone", GameConstants.HitZone.HEAD)
		head_area.set_meta("surface_material", GameConstants.SurfaceMaterial.METAL)
		head_area.position = Vector3(0.0, RANGE_HINGE_Y, 0.0) + RANGE_HEAD_LOCAL_OFFSET

		var head_col: CollisionShape3D = CollisionShape3D.new()
		head_col.name = "HeadShape"
		head_col.shape = head_shape
		head_area.add_child(head_col)
		target_root.add_child(head_area)

		container.add_child(target_root)

		var dmg_cb: Callable = _on_range_target_damaged.bind(idx)
		dmg_comp.damaged.connect(dmg_cb)

		var st: Dictionary = {
			"id": tgt_id,
			"distance_m": dist_m,
			"is_moving": is_moving,
			"base_x": raw_pos.x,
			"base_z": raw_pos.z,
			"y_offset": raw_pos.y,
			"patrol_span_x": patrol_span_x,
			"speed": move_speed,
			"tilt_angle": 0.0,
			"tilt_vel": 0.0,
			"hit_count": 0,
			"mm_idx": idx,
			"node": target_root,
			"pivot": pivot,
			"torso_body": torso_body,
			"head_area": head_area,
			"damageable": dmg_comp,
			"damaged_cb": dmg_cb,
		}
		_range_target_states.append(st)
		_range_target_nodes.append(target_root)
		_sync_range_target_multimesh_entry(st)

	set_process(not _range_target_states.is_empty())


func _apply_range_target_tilt(st: Dictionary, angle_deg: float) -> void:
	var tilt_rad: float = deg_to_rad(angle_deg)
	var piv: Node3D = st.get("pivot", null) as Node3D
	if is_instance_valid(piv):
		piv.rotation.x = tilt_rad
	var tilt_basis: Basis = Basis(Vector3.RIGHT, tilt_rad)
	var hinge_pos: Vector3 = Vector3(0.0, RANGE_HINGE_Y, 0.0)
	var torso_b: StaticBody3D = st.get("torso_body", null) as StaticBody3D
	if is_instance_valid(torso_b):
		torso_b.transform = Transform3D(tilt_basis, hinge_pos + tilt_basis * RANGE_TORSO_LOCAL_OFFSET)
	var head_a: Area3D = st.get("head_area", null) as Area3D
	if is_instance_valid(head_a):
		head_a.transform = Transform3D(tilt_basis, hinge_pos + tilt_basis * RANGE_HEAD_LOCAL_OFFSET)
	var root_n: Node3D = st.get("node", null) as Node3D
	if is_instance_valid(root_n):
		root_n.set_meta("tilt_angle", angle_deg)


func _sync_range_target_multimesh_entry(st: Dictionary) -> void:
	var mm_idx: int = int(st.get("mm_idx", -1))
	if mm_idx < 0:
		return
	var root_n: Node3D = st.get("node", null) as Node3D
	var piv: Node3D = st.get("pivot", null) as Node3D
	if not is_instance_valid(root_n) or not is_instance_valid(piv):
		return
	var base_xf: Transform3D = root_n.transform
	var plate_xf: Transform3D = base_xf * piv.transform
	if _range_post_mm != null and mm_idx < _range_post_mm.instance_count:
		_range_post_mm.set_instance_transform(mm_idx, base_xf)
	if _range_torso_mm != null and mm_idx < _range_torso_mm.instance_count:
		_range_torso_mm.set_instance_transform(mm_idx, plate_xf)
	if _range_head_mm != null and mm_idx < _range_head_mm.instance_count:
		_range_head_mm.set_instance_transform(mm_idx, plate_xf)


func _on_range_target_damaged(
	amount: float,
	_damage_type: int,
	hit_zone: int,
	world_pos: Vector3,
	_attacker_pos: Vector3,
	_attacker_name: String,
	_weapon_name: String,
	target_idx: int
) -> void:
	if target_idx < 0 or target_idx >= _range_target_states.size():
		return
	var st: Dictionary = _range_target_states[target_idx]

	var dmg_comp: DamageableComponent = st.get("damageable", null) as DamageableComponent
	if is_instance_valid(dmg_comp):
		dmg_comp.is_dead = false
		dmg_comp.current_hp = dmg_comp.max_hp

	st["tilt_angle"] = RANGE_HIT_TILT_DEG
	st["tilt_vel"] = 0.0
	var new_hits: int = int(st.get("hit_count", 0)) + 1
	st["hit_count"] = new_hits
	_apply_range_target_tilt(st, RANGE_HIT_TILT_DEG)
	_sync_range_target_multimesh_entry(st)

	var root_n: Node3D = st.get("node", null) as Node3D
	if is_instance_valid(root_n):
		root_n.set_meta("hit_count", new_hits)

	var au: Node = _audio()
	if au != null and au.has_method("play_impact"):
		au.call("play_impact", world_pos, GameConstants.SurfaceMaterial.METAL)

	var eb: Node = _eb()
	if eb != null and eb.has_signal("range_target_hit"):
		eb.emit_signal(
			"range_target_hit",
			str(st.get("id", "")),
			float(st.get("distance_m", 0.0)),
			amount,
			hit_zone == GameConstants.HitZone.HEAD,
			bool(st.get("is_moving", false))
		)


# --- MultiMeshInstance3D Alpha-Cutout Tropical Foliage & Dense Undergrowth ---

func _build_foliage(foliage_cfg: Dictionary, exclusions: Array[Vector3]) -> void:
	var container: Node3D = Node3D.new()
	container.name = "FoliageMultiMeshes"
	_level_root.add_child(container)

	var dip_count: int = maxi(int(foliage_cfg.get("dipterocarp_count", 36)), 0)
	var palm_count: int = maxi(int(foliage_cfg.get("palm_count", 18)), 0)
	var bamboo_count: int = maxi(int(foliage_cfg.get("bamboo_count", 28)), 0)
	# Gate 1 Site Dossier Ecological Filter for Xa Mat (Tan Bien dipterocarp forest): strictly <= 3 palms
	if _chapter_id == "ch01_xa_mat_1977" and palm_count > 3:
		var trimmed: int = palm_count - 3
		palm_count = 3
		dip_count += int(ceilf(float(trimmed) * 0.6))
		bamboo_count += trimmed - int(ceilf(float(trimmed) * 0.6))
	var clearing_x: float = maxf(float(foliage_cfg.get("clearing_radius_x", _road_width * 0.85)), _road_width * 0.65)

	var placed_xz: Array[Vector2] = []

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = _chapter_seed

	var species_specs: Array = [
		{"name": "DipterocarpTrees", "glb": TREE_DIPTEROCARP_GLB, "count": dip_count, "min_space": 4.6, "cast_shadow": true},
		{"name": "SugarPalms", "glb": TREE_PALM_GLB, "count": palm_count, "min_space": 3.8, "cast_shadow": true},
		{"name": "BambooClusters", "glb": BAMBOO_CLUSTER_GLB, "count": bamboo_count, "min_space": 3.0, "cast_shadow": false},
	]

	var half_w: float = _terrain_size.x * 0.5
	var min_x: float = clearing_x
	var max_x: float = half_w - 7.5
	var min_z: float = _terrain_min_z + 12.0
	var max_z: float = _terrain_max_z - 16.0
	var use_sector_chunks: bool = (_sectors_meta.size() >= 2)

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
		var is_multi_node: bool = bool(extracted.get("multi_node", false))
		var parts_raw: Variant = extracted.get("parts", [])
		var parts: Array = parts_raw as Array if parts_raw is Array else []
		if mesh_res == null and parts.is_empty():
			continue

		var spec_name: String = str(spec["name"])
		var base_xforms: Array[Transform3D] = []
		var attempts: int = 0
		var max_attempts: int = target_n * 18

		while base_xforms.size() < target_n and attempts < max_attempts:
			attempts += 1
			var side: float = -1.0 if rng.randf() < 0.5 else 1.0
			var tz: float = rng.randf_range(min_z, max_z)
			var road_cx: float = _get_road_center_x(tz)
			var band_max: float = minf(min_x + 42.0, max_x)
			var abs_x: float = rng.randf_range(min_x, band_max) if rng.randf() < 0.72 else rng.randf_range(band_max, max_x)
			var tx: float = road_cx + side * abs_x
			if absf(tx) > max_x:
				continue

			if _has_river and absf(tz - _river_z) < (_river_width * 0.5 + 3.4):
				continue

			# Keep tall trees out of dug combat trench floors
			if not _trench_segments.is_empty():
				var tr_chk: Vector3 = _evaluate_trench_effect(tx, tz, 1.0)
				if tr_chk.z > 0.25:
					continue

			if _is_in_firing_range_lane(tx, tz, 1.0):
				continue

			if _is_inside_exclusions(tx, tz, exclusions, 1.0):
				continue

			var too_close: bool = false
			for pt in placed_xz:
				var pdx: float = tx - pt.x
				var pdz: float = tz - pt.y
				if pdx * pdx + pdz * pdz < min_space_sq:
					too_close = true
					break
			if too_close:
				continue

			var ty: float = _get_raw_terrain_height(tx, tz) - 0.16
			var sc: float = rng.randf_range(0.85, 1.35)
			var ry: float = rng.randf_range(0.0, TAU)
			var b: Basis = Basis(Vector3.UP, ry).scaled(Vector3(sc, sc, sc))
			var inst_idx: int = base_xforms.size()
			base_xforms.append(Transform3D(b, Vector3(tx, ty, tz)))
			placed_xz.append(Vector2(tx, tz))

			# Solid trunk collider (WOOD, LAYER_WORLD_STATIC) + pass-through leaf canopy collider (FOLIAGE, LAYER_FOLIAGE_HIT)
			var base_pos: Vector3 = Vector3(tx, ty, tz)
			if spec_name == "DipterocarpTrees":
				var trunk_r: float = 0.36 * sc
				var trunk_h: float = 5.8 * sc
				var trunk_sh: CylinderShape3D = _get_shared_cylinder_shape(trunk_r, trunk_h)
				_add_collider_shape(
					_wood_prop_body,
					trunk_sh,
					Transform3D(Basis.IDENTITY, base_pos + Vector3(0.0, trunk_h * 0.5, 0.0)),
					"DipTrunk_%d" % inst_idx
				)
				var crown_sh: SphereShape3D = _get_shared_sphere_shape(3.2 * sc)
				_add_collider_shape(
					_canopy_foliage_body,
					crown_sh,
					Transform3D(Basis.IDENTITY, base_pos + Vector3(0.0, 7.2 * sc, 0.0)),
					"DipCanopy_%d" % inst_idx
				)
				_cover_candidates_trees.append({"pos": base_pos, "radius": trunk_r})
			elif spec_name == "SugarPalms":
				var palm_r: float = 0.32 * sc
				var palm_h: float = 5.8 * sc
				var palm_sh: CylinderShape3D = _get_shared_cylinder_shape(palm_r, palm_h)
				_add_collider_shape(
					_wood_prop_body,
					palm_sh,
					Transform3D(Basis.IDENTITY, base_pos + Vector3(0.0, palm_h * 0.5, 0.0)),
					"PalmTrunk_%d" % inst_idx
				)
				var palm_crown_sh: CylinderShape3D = _get_shared_cylinder_shape(3.0 * sc, 3.0 * sc)
				var palm_crown_off: Vector3 = Basis(Vector3.UP, ry) * Vector3(0.55 * sc, 8.8 * sc, 0.0)
				_add_collider_shape(
					_canopy_foliage_body,
					palm_crown_sh,
					Transform3D(Basis.IDENTITY, base_pos + palm_crown_off),
					"PalmCanopy_%d" % inst_idx
				)
				_cover_candidates_trees.append({"pos": base_pos, "radius": palm_r})
			elif spec_name == "BambooClusters":
				var bam_r: float = 0.65 * sc
				var bam_h: float = 4.2 * sc
				var bam_sh: CylinderShape3D = _get_shared_cylinder_shape(bam_r, bam_h)
				_add_collider_shape(
					_wood_prop_body,
					bam_sh,
					Transform3D(Basis.IDENTITY, base_pos + Vector3(0.0, bam_h * 0.5, 0.0)),
					"BambooCulm_%d" % inst_idx
				)
				var bam_crown_sh: SphereShape3D = _get_shared_sphere_shape(1.65 * sc)
				_add_collider_shape(
					_canopy_foliage_body,
					bam_crown_sh,
					Transform3D(Basis.IDENTITY, base_pos + Vector3(0.0, 5.2 * sc, 0.0)),
					"BambooCanopy_%d" % inst_idx
				)

		if base_xforms.is_empty():
			continue

		var sh_mode: GeometryInstance3D.ShadowCastingSetting = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			if cast_sh
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
		var chunks: Dictionary = {}
		if use_sector_chunks:
			for xf_item in base_xforms:
				var s_idx: int = _sector_index_for_z(xf_item.origin.z)
				if not chunks.has(s_idx):
					chunks[s_idx] = []
				(chunks[s_idx] as Array).append(xf_item)
		else:
			chunks[0] = base_xforms

		for sec_key_v in chunks.keys():
			var sec_idx: int = int(sec_key_v)
			var chunk_xfs: Array = chunks[sec_key_v] as Array
			if chunk_xfs.is_empty():
				continue
			var sec_suffix: String = "_Sec%d" % sec_idx if use_sector_chunks else ""
			if is_multi_node and parts.size() > 1:
				for p_idx in range(parts.size()):
					var pd: Dictionary = parts[p_idx] as Dictionary
					var p_mesh: Mesh = pd.get("mesh", null) as Mesh
					if p_mesh == null:
						continue
					var p_local: Transform3D = pd.get("local_xform", Transform3D.IDENTITY) as Transform3D
					var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
					mmi.name = "%s%s_Part%d" % [spec_name, sec_suffix, p_idx]
					var mm: MultiMesh = MultiMesh.new()
					mm.transform_format = MultiMesh.TRANSFORM_3D
					mm.mesh = p_mesh
					mm.instance_count = chunk_xfs.size()
					for i in range(chunk_xfs.size()):
						mm.set_instance_transform(i, (chunk_xfs[i] as Transform3D) * p_local)
					mmi.multimesh = mm
					mmi.cast_shadow = sh_mode
					_apply_large_corridor_vis_range(mmi, 140.0)
					container.add_child(mmi)
					var dc_p: int = maxi(p_mesh.get_surface_count(), 1)
					if use_sector_chunks:
						_register_sector_visual_by_index(mmi, sec_idx, dc_p)
					else:
						_estimated_draw_calls += dc_p
						_shared_draw_calls += dc_p
			elif mesh_res != null:
				var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
				mmi.name = "%s%s" % [spec_name, sec_suffix]
				var mm: MultiMesh = MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = mesh_res
				mm.instance_count = chunk_xfs.size()
				for i in range(chunk_xfs.size()):
					mm.set_instance_transform(i, (chunk_xfs[i] as Transform3D) * local_xf)
				mmi.multimesh = mm
				mmi.cast_shadow = sh_mode
				_apply_large_corridor_vis_range(mmi, 140.0)
				container.add_child(mmi)
				var dc_m: int = maxi(mesh_res.get_surface_count(), 1)
				if use_sector_chunks:
					_register_sector_visual_by_index(mmi, sec_idx, dc_m)
				else:
					_estimated_draw_calls += dc_m
					_shared_draw_calls += dc_m

	# Dense alpha-cutout fern & elephant grass undergrowth (sector-chunked on Stage B corridors)
	_build_fern_grass_undergrowth(container, rng, exclusions, placed_xz, clearing_x)


func _build_fern_grass_undergrowth(
	container: Node3D,
	rng: RandomNumberGenerator,
	exclusions: Array[Vector3],
	tree_positions: Array[Vector2],
	clearing_x: float
) -> void:
	var extracted: Dictionary = _extract_mesh_and_local_xform(FERN_GRASS_GLB)
	var fern_mesh: Mesh = extracted.get("mesh", null) as Mesh
	var local_xf: Transform3D = extracted.get("local_xform", Transform3D.IDENTITY) as Transform3D
	var fern_multi: bool = bool(extracted.get("multi_node", false))
	var fern_parts_raw: Variant = extracted.get("parts", [])
	var fern_parts: Array = fern_parts_raw as Array if fern_parts_raw is Array else []
	if fern_mesh == null and fern_parts.is_empty():
		return

	var target_count: int = 260
	match _biome:
		"monsoon_outpost", "dipterocarp_jungle", "river_crossing":
			target_count = 440 if _is_large_corridor else 260
		"town_pagoda", "urban_boulevard":
			target_count = 220 if _is_large_corridor else 130

	var half_w: float = _terrain_size.x * 0.5
	# Tighter lush band near road shoulders, sandbag flanks & trench berms
	var shoulder_min: float = maxf(_road_width * 0.46, clearing_x - 3.0)
	var shoulder_mid: float = minf(shoulder_min + 7.5, half_w - 10.0)
	var flank_max: float = minf(clearing_x + 24.0, half_w - 8.0)
	var min_z: float = _terrain_min_z + 16.0
	var max_z: float = _terrain_max_z - 16.0
	var shoulder_min_z: float = min_z + 16.0 if _is_large_corridor else -62.0
	var shoulder_max_z: float = max_z - 16.0 if _is_large_corridor else 52.0
	var use_sector_chunks: bool = (_sectors_meta.size() >= 2)
	var sec0_lo: float = float(_sectors_meta[0]["z_lo"]) if use_sector_chunks else shoulder_min_z
	var sec0_hi: float = float(_sectors_meta[0]["z_hi"]) if use_sector_chunks else shoulder_max_z

	var xforms: Array[Transform3D] = []
	var sec0_placed: int = 0
	var attempts: int = 0
	var max_attempts: int = target_count * 16

	while xforms.size() < target_count and attempts < max_attempts:
		attempts += 1
		var fx: float = 0.0
		var fz: float = 0.0
		var roll: float = rng.randf()

		if use_sector_chunks and sec0_placed < 32 and attempts < 220:
			# Guarantee lush stealth undergrowth in Sector 0 near player spawn
			var side0: float = -1.0 if rng.randf() < 0.5 else 1.0
			fz = rng.randf_range(sec0_lo + 4.0, sec0_hi - 4.0)
			fx = _get_road_center_x(fz) + side0 * rng.randf_range(shoulder_min, shoulder_mid)
		elif roll < 0.44:
			# Richly overgrown road shoulders & sandbag flanks framing the combat corridor
			var side: float = -1.0 if rng.randf() < 0.5 else 1.0
			fz = rng.randf_range(shoulder_min_z, shoulder_max_z)
			fx = _get_road_center_x(fz) + side * rng.randf_range(shoulder_min, shoulder_mid)
		elif roll < 0.66 and not tree_positions.is_empty():
			# Clustered organically around placed tree bases
			var base_pt: Vector2 = tree_positions[rng.randi() % tree_positions.size()]
			var ang: float = rng.randf_range(0.0, TAU)
			var dist: float = rng.randf_range(1.1, 3.8)
			fx = base_pt.x + cos(ang) * dist
			fz = base_pt.y + sin(ang) * dist
		elif roll < 0.82 and not _trench_segments.is_empty():
			# Hugging dug trench earth berm lips for tactical camouflage
			var seg: Dictionary = _trench_segments[rng.randi() % _trench_segments.size()]
			var tx: float = rng.randf_range(float(seg["x_min"]) + 1.0, float(seg["x_max"]) - 1.0)
			var z_c: float = float(seg["z_base"]) + sin(tx * float(seg["zig_freq"]) + float(seg["phase"])) * float(seg["zig_amp"])
			var lip_off: float = -rng.randf_range(2.4, 4.4) if rng.randf() < 0.68 else rng.randf_range(2.2, 3.8)
			fx = tx
			fz = z_c + lip_off
		else:
			# Lush cover flanks within clearing_x - 3.0 .. clearing_x + 24.0
			var side_f: float = -1.0 if rng.randf() < 0.5 else 1.0
			fz = rng.randf_range(min_z, max_z)
			fx = _get_road_center_x(fz) + side_f * rng.randf_range(shoulder_min, flank_max)

		# Keep clear of road centerline, map bounds, and submerged river bed
		var dist_road_f: float = absf(fx - _get_road_center_x(fz))
		if dist_road_f < _road_width * 0.45 or absf(fx) > half_w - 6.0 or fz < min_z or fz > max_z:
			continue
		if _has_river and absf(fz - _river_z) < (_river_width * 0.5 + 1.4):
			continue
		if _is_in_firing_range_lane(fx, fz, 0.0):
			continue
		if _is_near_enterable_footprint(fx, fz, 1.85):
			continue
		if _is_inside_exclusions(fx, fz, exclusions, 0.48):
			continue

		var fy: float = _get_raw_terrain_height(fx, fz) - 0.08
		var nrm: Vector3 = _get_raw_terrain_normal(fx, fz).lerp(Vector3.UP, 0.55).normalized()
		var yaw: float = rng.randf_range(0.0, TAU)
		var sc_xz: float = rng.randf_range(0.95, 1.65)
		var sc_y: float = rng.randf_range(0.88, 1.52)
		var basis: Basis = _basis_aligned_to_normal(nrm, yaw).scaled(Vector3(sc_xz, sc_y, sc_xz))
		xforms.append(Transform3D(basis, Vector3(fx, fy, fz)))
		if use_sector_chunks and _sector_index_for_z(fz) == 0:
			sec0_placed += 1
		# Passable undergrowth: zero solid collision, registered in O(1) stealth spatial grid
		_register_foliage_cluster(fx, fz, maxf(1.8 * sc_xz, FOLIAGE_MIN_COVER_RADIUS))

	if xforms.is_empty():
		return

	var fern_chunks: Dictionary = {}
	if use_sector_chunks:
		for xf_f in xforms:
			var s_idx: int = _sector_index_for_z(xf_f.origin.z)
			if not fern_chunks.has(s_idx):
				fern_chunks[s_idx] = []
			(fern_chunks[s_idx] as Array).append(xf_f)
	else:
		fern_chunks[0] = xforms

	var primary_fern_named: bool = false
	var sorted_keys: Array = fern_chunks.keys()
	sorted_keys.sort()

	for sec_key_v in sorted_keys:
		var sec_idx: int = int(sec_key_v)
		var chunk_xfs: Array = fern_chunks[sec_key_v] as Array
		if chunk_xfs.is_empty():
			continue
		# Preserve canonical "FernGrassUndergrowth" name on Sector 0 / first chunk for Wave 6 QA invariant
		var use_canonical_name: bool = (not use_sector_chunks) or (not primary_fern_named)
		if use_canonical_name:
			primary_fern_named = true
		var base_node_name: String = "FernGrassUndergrowth" if use_canonical_name else ("FernGrassUndergrowth_Sec%d" % sec_idx)

		if fern_multi and fern_parts.size() > 1:
			for p_idx in range(fern_parts.size()):
				var pd: Dictionary = fern_parts[p_idx] as Dictionary
				var p_mesh: Mesh = pd.get("mesh", null) as Mesh
				if p_mesh == null:
					continue
				var p_local: Transform3D = pd.get("local_xform", Transform3D.IDENTITY) as Transform3D
				var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
				mmi.name = base_node_name if (use_canonical_name and p_idx == 0) else ("%s_Part%d" % [base_node_name, p_idx])
				var mm: MultiMesh = MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = p_mesh
				mm.instance_count = chunk_xfs.size()
				for i in range(chunk_xfs.size()):
					mm.set_instance_transform(i, (chunk_xfs[i] as Transform3D) * p_local)
				mmi.multimesh = mm
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_apply_large_corridor_vis_range(mmi, 96.0)
				container.add_child(mmi)
				var dc_fp: int = maxi(p_mesh.get_surface_count(), 1)
				if use_sector_chunks:
					_register_sector_visual_by_index(mmi, sec_idx, dc_fp)
				else:
					_estimated_draw_calls += dc_fp
					_shared_draw_calls += dc_fp
		elif fern_mesh != null:
			var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
			mmi.name = base_node_name
			var mm: MultiMesh = MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = fern_mesh
			mm.instance_count = chunk_xfs.size()
			for i in range(chunk_xfs.size()):
				mm.set_instance_transform(i, (chunk_xfs[i] as Transform3D) * local_xf)
			mmi.multimesh = mm
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_apply_large_corridor_vis_range(mmi, 96.0)
			container.add_child(mmi)
			var dc_fm: int = maxi(fern_mesh.get_surface_count(), 1)
			if use_sector_chunks:
				_register_sector_visual_by_index(mmi, sec_idx, dc_fm)
			else:
				_estimated_draw_calls += dc_fm
				_shared_draw_calls += dc_fm


# --- MultiMesh Tactical Battlefield Clutter (Boulders, Barbed Wire, Artillery Craters) ---

func _build_battlefield_clutter(exclusions: Array[Vector3]) -> void:
	var container: Node3D = Node3D.new()
	container.name = "BattlefieldClutterMultiMeshes"
	_level_root.add_child(container)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = _chapter_seed + 4129

	var is_urban: bool = (_biome == "town_pagoda" or _biome == "urban_boulevard")
	var clutter_mult: float = 2.0 if _is_large_corridor else 1.0
	var boulder_count: int = int(roundf(float(14 if _biome == "urban_boulevard" else (16 if _biome == "town_pagoda" else (20 if _biome == "dipterocarp_jungle" else 18))) * clutter_mult))
	var wire_count: int = int(roundf(float(8 if _biome == "urban_boulevard" else (10 if (_biome == "dipterocarp_jungle" or _biome == "town_pagoda") else 12)) * clutter_mult))
	var crater_count: int = int(roundf(float(8 if _biome == "urban_boulevard" else (10 if _biome == "dipterocarp_jungle" else 12)) * clutter_mult))

	var half_w: float = _terrain_size.x * 0.5
	var road_safe_x: float = _road_width * 0.58 + 1.4
	var boulder_min_z: float = _terrain_min_z + 28.0 if _is_large_corridor else -68.0
	var boulder_max_z: float = _terrain_max_z - 28.0 if _is_large_corridor else 50.0
	var wire_min_z: float = _terrain_min_z + 32.0 if _is_large_corridor else -56.0
	var wire_max_z: float = _terrain_max_z - 32.0 if _is_large_corridor else 38.0
	var crater_min_z: float = _terrain_min_z + 32.0 if _is_large_corridor else -58.0
	var crater_max_z: float = _terrain_max_z - 32.0 if _is_large_corridor else 36.0

	# 1. Poly Haven Photogrammetry Cliff Boulders (sector-chunked on Stage B corridors, cast_shadow = OFF)
	var b_ext: Dictionary = _extract_mesh_and_local_xform(BOULDER_CLIFF_GLB)
	var b_mesh: Mesh = b_ext.get("mesh", null) as Mesh
	var b_local: Transform3D = b_ext.get("local_xform", Transform3D.IDENTITY) as Transform3D
	if b_mesh != null:
		var b_xforms: Array[Transform3D] = []
		var b_placed: Array[Vector2] = []
		var attempts: int = 0
		while b_xforms.size() < boulder_count and attempts < boulder_count * 22:
			attempts += 1
			var side: float = -1.0 if rng.randf() < 0.5 else 1.0
			var bz: float = rng.randf_range(boulder_min_z, boulder_max_z)
			var bx: float = _get_road_center_x(bz) + side * rng.randf_range(road_safe_x, minf(road_safe_x + 34.0, half_w - 8.0))
			if absf(bx) > half_w - 7.5:
				continue
			if _has_river and absf(bz - _river_z) < (_river_width * 0.5 + 1.6):
				continue
			if _is_in_firing_range_lane(bx, bz, 1.5):
				continue
			if _is_inside_exclusions(bx, bz, exclusions, 0.85):
				continue
			if _is_too_close_2d(bx, bz, b_placed, 4.2):
				continue

			var sc: float = rng.randf_range(0.6, 1.5)
			var by: float = _get_raw_terrain_height(bx, bz) - 0.25
			var nrm: Vector3 = _get_raw_terrain_normal(bx, bz).lerp(Vector3.UP, 0.5).normalized()
			var yaw: float = rng.randf_range(0.0, TAU)
			var tilt_x: float = rng.randf_range(-0.14, 0.14)
			var tilt_z: float = rng.randf_range(-0.14, 0.14)
			var sc_y_mult: float = rng.randf_range(0.85, 1.15)
			var sc_y: float = sc * sc_y_mult
			var rot_basis: Basis = (_basis_aligned_to_normal(nrm, yaw) * Basis(Vector3.RIGHT, tilt_x) * Basis(Vector3.FORWARD, tilt_z)).orthonormalized()
			var basis: Basis = rot_basis.scaled(Vector3(sc, sc_y, sc))
			var b_idx: int = b_xforms.size()
			b_xforms.append(Transform3D(basis, Vector3(bx, by, bz)) * b_local)
			b_placed.append(Vector2(bx, bz))

			# Solid photogrammetry boulder collider (ROCK, LAYER_WORLD_STATIC) matching exact scaled extents
			var b_box_size: Vector3 = Vector3(1.22 * sc, 0.94 * sc_y, 1.72 * sc)
			var b_center: Vector3 = Vector3(bx, by, bz) + rot_basis * Vector3(0.0, 0.48 * sc_y, 0.0)
			_add_collider_shape(
				_rock_prop_body,
				_get_shared_box_shape(b_box_size),
				Transform3D(rot_basis, b_center),
				"BoulderCol_%d" % b_idx
			)
			_cover_candidates_boulders.append({"pos": Vector3(bx, by, bz), "radius": 0.95 * sc})

		if not b_xforms.is_empty():
			_emit_clutter_multimesh(container, "CliffBoulders", b_mesh, b_xforms)

	# 2. Defensive Barbed Wire Concertina Obstacles (sector-chunked on Stage B corridors, cast_shadow = OFF)
	var w_ext: Dictionary = _extract_mesh_and_local_xform(BARBED_WIRE_GLB)
	var w_mesh: Mesh = w_ext.get("mesh", null) as Mesh
	var w_local: Transform3D = w_ext.get("local_xform", Transform3D.IDENTITY) as Transform3D
	if w_mesh != null:
		var w_xforms: Array[Transform3D] = []
		var w_placed: Array[Vector2] = []
		var attempts_w: int = 0
		while w_xforms.size() < wire_count and attempts_w < wire_count * 26:
			attempts_w += 1
			var side_w: float = -1.0 if rng.randf() < 0.5 else 1.0
			var wz: float = rng.randf_range(wire_min_z, wire_max_z)
			var wx: float = _get_road_center_x(wz) + side_w * rng.randf_range(road_safe_x + 0.8, minf(road_safe_x + (16.0 if is_urban else 22.0), half_w - 10.0))
			if absf(wx) > half_w - 9.0:
				continue
			if _has_river and absf(wz - _river_z) < (_river_width * 0.5 + 4.0):
				continue
			if _get_pocket_mask(wx, wz) < 0.85:
				continue
			if _is_in_firing_range_lane(wx, wz, 2.0):
				continue
			if _is_inside_exclusions(wx, wz, exclusions, 0.92):
				continue
			if _is_too_close_2d(wx, wz, w_placed, 5.0):
				continue

			var wy: float = _get_raw_terrain_height(wx, wz) - 0.05
			var wnrm: Vector3 = _get_raw_terrain_normal(wx, wz)
			# Orient concertina obstacles roughly perpendicular to player advance with natural defensive angle
			var wyaw: float = deg_to_rad(rng.randf_range(-28.0, 28.0) + (12.0 if side_w < 0.0 else -12.0))
			var wsc: float = rng.randf_range(0.92, 1.12)
			var wrot: Basis = _basis_aligned_to_normal(wnrm, wyaw)
			var wbasis: Basis = wrot.scaled(Vector3(wsc, wsc, wsc))
			var w_idx: int = w_xforms.size()
			w_xforms.append(Transform3D(wbasis, Vector3(wx, wy, wz)) * w_local)
			w_placed.append(Vector2(wx, wz))

			# Solid barbed wire obstacle collider (METAL, LAYER_WORLD_STATIC) blocking player & AI movement
			var w_box_size: Vector3 = Vector3(3.10 * wsc, 1.16 * wsc, 0.78 * wsc)
			var w_center: Vector3 = Vector3(wx, wy, wz) + wrot * Vector3(0.0, 0.56 * wsc, 0.0)
			_add_collider_shape(
				_metal_prop_body,
				_get_shared_box_shape(w_box_size),
				Transform3D(wrot, w_center),
				"BarbedWireCol_%d" % w_idx
			)
			_barbed_wire_exclusions.append(Vector3(wx, wz, 2.25 * wsc))

		if not w_xforms.is_empty():
			_emit_clutter_multimesh(container, "BarbedWireObstacles", w_mesh, w_xforms)

	# 3. Sculpted Artillery Shell Craters (sector-chunked on Stage B corridors, cast_shadow = OFF)
	var c_ext: Dictionary = _extract_mesh_and_local_xform(ARTILLERY_CRATER_GLB)
	var c_mesh: Mesh = c_ext.get("mesh", null) as Mesh
	var c_local: Transform3D = c_ext.get("local_xform", Transform3D.IDENTITY) as Transform3D
	if c_mesh != null:
		var c_xforms: Array[Transform3D] = []
		var c_placed: Array[Vector2] = []
		var attempts_c: int = 0
		while c_xforms.size() < crater_count and attempts_c < crater_count * 26:
			attempts_c += 1
			var side_c: float = -1.0 if rng.randf() < 0.5 else 1.0
			var cz: float = rng.randf_range(crater_min_z, crater_max_z)
			var cx: float = _get_road_center_x(cz) + side_c * rng.randf_range(road_safe_x + 1.8, minf(road_safe_x + 28.0, half_w - 11.0))
			if absf(cx) > half_w - 10.0:
				continue
			if _has_river and absf(cz - _river_z) < (_river_width * 0.5 + 4.5):
				continue
			if _get_pocket_mask(cx, cz) < 0.85:
				continue
			if _is_in_firing_range_lane(cx, cz, 1.5):
				continue
			if _is_inside_exclusions(cx, cz, exclusions, 0.95):
				continue
			if _is_too_close_2d(cx, cz, c_placed, 11.5):
				continue

			var cy: float = _get_raw_terrain_height(cx, cz) - 0.04
			var cnrm: Vector3 = _get_raw_terrain_normal(cx, cz)
			var cyaw: float = rng.randf_range(0.0, TAU)
			var csc_xz: float = rng.randf_range(0.78, 1.18)
			var csc_y: float = rng.randf_range(0.85, 1.08)
			var cbasis: Basis = _basis_aligned_to_normal(cnrm, cyaw).scaled(Vector3(csc_xz, csc_y, csc_xz))
			c_xforms.append(Transform3D(cbasis, Vector3(cx, cy, cz)) * c_local)
			c_placed.append(Vector2(cx, cz))

		if not c_xforms.is_empty():
			var crater_mat: StandardMaterial3D = _get_artillery_crater_material(c_mesh)
			_emit_clutter_multimesh(container, "ArtilleryCraters", c_mesh, c_xforms, crater_mat)


func _get_artillery_crater_material(mesh_res: Mesh) -> StandardMaterial3D:
	if _crater_mud_mat != null:
		return _crater_mud_mat
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	# Wet dark Tay Ninh laterite-brown crater soil so shell holes read as damp earth rather than crushed black ovals
	mat.albedo_color = Color(0.36, 0.25, 0.19)
	mat.roughness = 0.72
	mat.metallic = 0.0
	mat.metallic_specular = 0.34
	var orig_nrm: Texture2D = null
	if mesh_res != null and mesh_res.get_surface_count() > 0:
		var s0_mat: Material = mesh_res.surface_get_material(0)
		if s0_mat is BaseMaterial3D:
			var bm: BaseMaterial3D = s0_mat as BaseMaterial3D
			if bm.normal_enabled and bm.normal_texture != null:
				orig_nrm = bm.normal_texture
	if orig_nrm == null:
		orig_nrm = _load_pbr_tex("red_dirt_normal.png")
	if orig_nrm != null:
		mat.normal_enabled = true
		mat.normal_texture = orig_nrm
		mat.normal_scale = 0.90
	_crater_mud_mat = mat
	return _crater_mud_mat


func _emit_clutter_multimesh(
	container: Node3D,
	node_name: String,
	mesh_res: Mesh,
	xforms: Array[Transform3D],
	mat_override: Material = null
) -> void:
	var use_sector_chunks: bool = (_sectors_meta.size() >= 2)
	var surf_dc: int = maxi(mesh_res.get_surface_count(), 1)
	if not use_sector_chunks:
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = node_name
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh_res
		mm.instance_count = xforms.size()
		for i in range(xforms.size()):
			mm.set_instance_transform(i, xforms[i])
		mmi.multimesh = mm
		if mat_override != null:
			mmi.material_override = mat_override
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_apply_large_corridor_vis_range(mmi, 108.0)
		container.add_child(mmi)
		_estimated_draw_calls += surf_dc
		_shared_draw_calls += surf_dc
		return

	var chunks: Dictionary = {}
	for xf in xforms:
		var s_idx: int = _sector_index_for_z(xf.origin.z)
		if not chunks.has(s_idx):
			chunks[s_idx] = []
		(chunks[s_idx] as Array).append(xf)

	for s_key_v in chunks.keys():
		var s_idx: int = int(s_key_v)
		var c_xfs: Array = chunks[s_key_v] as Array
		if c_xfs.is_empty():
			continue
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = "%s_Sec%d" % [node_name, s_idx]
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh_res
		mm.instance_count = c_xfs.size()
		for i in range(c_xfs.size()):
			mm.set_instance_transform(i, c_xfs[i] as Transform3D)
		mmi.multimesh = mm
		if mat_override != null:
			mmi.material_override = mat_override
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_apply_large_corridor_vis_range(mmi, 108.0)
		container.add_child(mmi)
		_register_sector_visual_by_index(mmi, s_idx, surf_dc)


# --- Tactical Cover Anchor Graph (Zero Draw Calls, Snapped to Terrain) ---

func _build_tactical_cover_graph() -> void:
	_cover_nodes.clear()
	_next_cover_id = 1

	# Priority 1: Sandbag fortifications, brick walls, bunkers & DShK emplacements
	for cand in _cover_candidates_fort:
		_try_add_cover_node(
			cand.get("pos", Vector3.ZERO) as Vector3,
			cand.get("normal", Vector3.BACK) as Vector3,
			str(cand.get("cover_type", "sandbag")),
			float(cand.get("height", 1.2))
		)

	# Priority 1b: Enterable Indochina architecture interior firing-window & firing-slit cover anchors
	for cand_i in _cover_candidates_interior:
		_add_interior_cover_node(
			cand_i.get("pos", Vector3.ZERO) as Vector3,
			cand_i.get("normal", Vector3.BACK) as Vector3,
			str(cand_i.get("cover_type", "wall")),
			float(cand_i.get("height", 1.15)),
			str(cand_i.get("structure_id", "")),
			cand_i.get("fire_dir", Vector3.FORWARD) as Vector3
		)

	# Priority 2: Dug combat trenches (every 7.0m along each zigzag trench line)
	for seg in _trench_segments:
		var x_min: float = float(seg["x_min"])
		var x_max: float = float(seg["x_max"])
		var z_base: float = float(seg["z_base"])
		var zig_amp: float = float(seg["zig_amp"])
		var zig_freq: float = float(seg["zig_freq"])
		var zig_phase: float = float(seg["phase"])

		var tx: float = x_min + 2.5
		while tx <= x_max - 2.0:
			var tz: float = z_base + (sin(tx * zig_freq + zig_phase) + 0.24 * sin(tx * zig_freq * 3.0 + zig_phase)) * zig_amp
			var pm: float = _get_pocket_mask(tx, tz)
			var tr_info: Vector3 = _evaluate_trench_effect(tx, tz, pm)
			if tr_info.z > 0.25:
				_try_add_cover_node(Vector3(tx, 0.0, tz), Vector3(0.0, 0.0, 1.0), "trench", 1.15)
			tx += TRENCH_COVER_STEP

	# Priority 3: Architectural static props (stilt houses, pagoda pillars, static walls)
	for cand_s in _cover_candidates_static:
		_try_add_cover_node(
			cand_s.get("pos", Vector3.ZERO) as Vector3,
			cand_s.get("normal", Vector3.BACK) as Vector3,
			str(cand_s.get("cover_type", "wall")),
			float(cand_s.get("height", 1.2))
		)

	var cover_cap: int = COVER_MAX_NODES_LARGE if _is_large_corridor else COVER_MAX_NODES

	# Priority 4: Cliff boulders sorted nearest combat corridor first (2 opposite sides offset radius + 0.85m)
	_cover_candidates_boulders.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var pa: Vector3 = a.get("pos", Vector3.ZERO) as Vector3
		var pb: Vector3 = b.get("pos", Vector3.ZERO) as Vector3
		return absf(pa.x - _get_road_center_x(pa.z)) < absf(pb.x - _get_road_center_x(pb.z))
	)
	for bc in _cover_candidates_boulders:
		if _cover_nodes.size() >= cover_cap:
			break
		var bpos: Vector3 = bc.get("pos", Vector3.ZERO) as Vector3
		var brad: float = float(bc.get("radius", 0.9))
		var boff: float = brad + 0.85
		_try_add_cover_node(bpos + Vector3(0.0, 0.0, boff), Vector3(0.0, 0.0, 1.0), "rock", 1.4)
		_try_add_cover_node(bpos + Vector3(0.0, 0.0, -boff), Vector3(0.0, 0.0, -1.0), "rock", 1.4)
		_try_add_cover_node(bpos + Vector3(boff, 0.0, 0.0), Vector3(1.0, 0.0, 0.0), "rock", 1.4)
		_try_add_cover_node(bpos + Vector3(-boff, 0.0, 0.0), Vector3(-1.0, 0.0, 0.0), "rock", 1.4)

	# Priority 5: Tree trunks sorted nearest combat corridor first (4 cardinal sides offset 1.0m from trunk center)
	_cover_candidates_trees.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var pa: Vector3 = a.get("pos", Vector3.ZERO) as Vector3
		var pb: Vector3 = b.get("pos", Vector3.ZERO) as Vector3
		return absf(pa.x - _get_road_center_x(pa.z)) < absf(pb.x - _get_road_center_x(pb.z))
	)
	for tc in _cover_candidates_trees:
		if _cover_nodes.size() >= cover_cap:
			break
		var tpos: Vector3 = tc.get("pos", Vector3.ZERO) as Vector3
		var trad: float = float(tc.get("radius", 0.36))
		var toff: float = maxf(1.0, trad + 0.55)
		_try_add_cover_node(tpos + Vector3(0.0, 0.0, toff), Vector3(0.0, 0.0, 1.0), "tree", 2.0)
		_try_add_cover_node(tpos + Vector3(0.0, 0.0, -toff), Vector3(0.0, 0.0, -1.0), "tree", 2.0)
		_try_add_cover_node(tpos + Vector3(toff, 0.0, 0.0), Vector3(1.0, 0.0, 0.0), "tree", 2.0)
		_try_add_cover_node(tpos + Vector3(-toff, 0.0, 0.0), Vector3(-1.0, 0.0, 0.0), "tree", 2.0)

	# Release temporary candidate caches immediately
	_cover_candidates_fort.clear()
	_cover_candidates_interior.clear()
	_cover_candidates_static.clear()
	_cover_candidates_boulders.clear()
	_cover_candidates_trees.clear()
	_barbed_wire_exclusions.clear()


func _add_interior_cover_node(
	world_pos: Vector3,
	raw_normal: Vector3,
	cover_type: String,
	cover_height: float,
	structure_id: String,
	fire_dir: Vector3
) -> bool:
	var cover_cap: int = COVER_MAX_NODES_LARGE if _is_large_corridor else COVER_MAX_NODES
	if _cover_nodes.size() >= cover_cap:
		return false
	var nrm: Vector3 = Vector3(raw_normal.x, 0.0, raw_normal.z)
	nrm = nrm.normalized() if nrm.length_squared() > 0.0001 else Vector3.BACK
	var fdir: Vector3 = Vector3(fire_dir.x, 0.0, fire_dir.z)
	fdir = fdir.normalized() if fdir.length_squared() > 0.0001 else -nrm
	var cid: int = _next_cover_id
	_next_cover_id += 1
	_cover_nodes.append({
		"id": cid,
		"pos": world_pos,
		"normal": nrm,
		"fire_dir": fdir,
		"cover_type": cover_type,
		"height": cover_height,
		"source": "interior",
		"structure_id": structure_id,
		"occupied_by": "",
		"valid": true,
	})
	return true


func _try_add_cover_node(raw_pos: Vector3, raw_normal: Vector3, cover_type: String, cover_height: float) -> bool:
	var cover_cap: int = COVER_MAX_NODES_LARGE if _is_large_corridor else COVER_MAX_NODES
	if _cover_nodes.size() >= cover_cap:
		return false

	var half_w: float = _terrain_size.x * 0.5 - 6.0
	if absf(raw_pos.x) > half_w or raw_pos.z < (_terrain_min_z + 6.0) or raw_pos.z > (_terrain_max_z - 6.0):
		return false

	# Keep cover anchors out of deep river channel
	if _has_river and _river_width > 0.5:
		if absf(raw_pos.z - _river_z) < (_river_width * 0.5 + 1.6):
			return false

	# Keep cover anchors clear of solid barbed wire obstacles
	if _is_inside_exclusions(raw_pos.x, raw_pos.z, _barbed_wire_exclusions, 1.0):
		return false

	var nrm: Vector3 = Vector3(raw_normal.x, 0.0, raw_normal.z)
	if nrm.length_squared() > 0.0001:
		nrm = nrm.normalized()
	else:
		nrm = Vector3.BACK

	var same_min_sq: float = COVER_MIN_SPACING * COVER_MIN_SPACING
	var opp_min_sq: float = COVER_OPPOSITE_MIN_SPACING * COVER_OPPOSITE_MIN_SPACING
	var ortho_min_sq: float = COVER_ORTHO_MIN_SPACING * COVER_ORTHO_MIN_SPACING
	var allow_cardinal_ortho: bool = (cover_type == "rock" or cover_type == "tree")

	for existing in _cover_nodes:
		var ep: Vector3 = existing.get("pos", Vector3.ZERO) as Vector3
		var dx: float = raw_pos.x - ep.x
		var dz: float = raw_pos.z - ep.z
		var dsq: float = dx * dx + dz * dz
		if dsq < same_min_sq:
			var en: Vector3 = existing.get("normal", Vector3.BACK) as Vector3
			var ndot: float = en.dot(nrm)
			if allow_cardinal_ortho and absf(ndot) <= 0.25:
				if dsq < ortho_min_sq:
					return false
			elif ndot > -0.35:
				return false
			elif dsq < opp_min_sq:
				return false

	var snapped_y: float = get_terrain_height(raw_pos.x, raw_pos.z)
	var cid: int = _next_cover_id
	_next_cover_id += 1
	_cover_nodes.append({
		"id": cid,
		"pos": Vector3(raw_pos.x, snapped_y, raw_pos.z),
		"normal": nrm,
		"cover_type": cover_type,
		"height": cover_height,
		"occupied_by": "",
		"valid": true,
	})
	return true


# --- Single-Draw-Call Atmospheric Weather GPUParticles3D ---

func _build_weather_atmosphere() -> void:
	var particles: GPUParticles3D = GPUParticles3D.new()
	particles.name = "WeatherAtmosphereParticles"
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.fixed_fps = 30
	if _is_large_corridor:
		particles.visibility_aabb = AABB(Vector3(-120.0, -24.0, -240.0), Vector3(240.0, 64.0, 480.0))
	else:
		particles.visibility_aabb = AABB(Vector3(-60.0, -24.0, -85.0), Vector3(120.0, 52.0, 170.0))

	var proc_mat: ParticleProcessMaterial = ParticleProcessMaterial.new()
	proc_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX

	var quad: QuadMesh = QuadMesh.new()
	var draw_mat: StandardMaterial3D = StandardMaterial3D.new()
	draw_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	draw_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	draw_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	draw_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	if _biome == "monsoon_outpost":
		# Ch01: Slanted tropical monsoon rain over combat zone (box 48 x 16 x 65)
		particles.position = Vector3(0.0, 11.5, 10.0)
		particles.amount = 180
		particles.lifetime = 0.9
		particles.preprocess = 0.9
		particles.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY

		proc_mat.emission_box_extents = Vector3(24.0, 8.0, 32.5)
		proc_mat.direction = Vector3(0.28, -1.0, -0.18).normalized()
		proc_mat.spread = 4.0
		proc_mat.initial_velocity_min = 18.0
		proc_mat.initial_velocity_max = 24.0
		proc_mat.gravity = Vector3(2.2, -16.0, -1.4)
		proc_mat.scale_min = 0.85
		proc_mat.scale_max = 1.25

		quad.size = Vector2(0.022, 0.86)
		draw_mat.albedo_color = Color(0.68, 0.78, 0.92, 0.30)
	elif _biome == "town_pagoda" or _biome == "river_crossing":
		# Ch03 / Ch04: Rising smoky ash embers drifting in battle smoke
		particles.position = Vector3(0.0, 3.2, 8.0)
		particles.amount = 90
		particles.lifetime = 4.2
		particles.preprocess = 2.5

		proc_mat.emission_box_extents = Vector3(24.0, 4.0, 34.0)
		proc_mat.direction = Vector3(0.24, 1.0, -0.16).normalized()
		proc_mat.spread = 28.0
		proc_mat.initial_velocity_min = 0.65
		proc_mat.initial_velocity_max = 1.65
		proc_mat.gravity = Vector3(0.35, 0.28, -0.22)
		proc_mat.scale_min = 0.65
		proc_mat.scale_max = 1.35

		quad.size = Vector2(0.11, 0.11)
		draw_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		draw_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		draw_mat.albedo_texture = _ensure_soft_particle_tex()
		if _biome == "river_crossing":
			draw_mat.albedo_color = Color(1.35, 0.56, 0.20, 0.74)
		else:
			draw_mat.albedo_color = Color(0.96, 0.64, 0.36, 0.58)
	else:
		# Ch02 / Ch05: Floating sunlit tropical dust motes
		particles.position = Vector3(0.0, 4.5, 10.0)
		particles.amount = 90
		particles.lifetime = 5.4
		particles.preprocess = 3.0

		proc_mat.emission_box_extents = Vector3(22.0, 5.0, 32.0)
		proc_mat.direction = Vector3(0.35, 0.12, -0.20).normalized()
		proc_mat.spread = 42.0
		proc_mat.initial_velocity_min = 0.25
		proc_mat.initial_velocity_max = 0.75
		proc_mat.gravity = Vector3(0.16, 0.03, -0.10)
		proc_mat.scale_min = 0.70
		proc_mat.scale_max = 1.35

		quad.size = Vector2(0.085, 0.085)
		draw_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		draw_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		draw_mat.albedo_texture = _ensure_soft_particle_tex()
		if _biome == "dipterocarp_jungle":
			draw_mat.albedo_color = Color(1.0, 0.88, 0.62, 0.48)
		else:
			draw_mat.albedo_color = Color(0.98, 0.94, 0.84, 0.36)

	quad.material = draw_mat
	particles.process_material = proc_mat
	particles.draw_pass_1 = quad
	particles.emitting = true

	_level_root.add_child(particles)
	_weather_particles = particles
	_weather_intensity = 1.0
	_weather_particles.amount_ratio = 1.0
	_estimated_draw_calls += 1
	_shared_draw_calls += 1


func _ensure_soft_particle_tex() -> GradientTexture2D:
	if _soft_particle_tex != null:
		return _soft_particle_tex
	var grad: Gradient = Gradient.new()
	grad.colors = PackedColorArray([Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	_soft_particle_tex = GradientTexture2D.new()
	_soft_particle_tex.gradient = grad
	_soft_particle_tex.width = 32
	_soft_particle_tex.height = 32
	_soft_particle_tex.fill = GradientTexture2D.FILL_RADIAL
	_soft_particle_tex.fill_from = Vector2(0.5, 0.5)
	_soft_particle_tex.fill_to = Vector2(0.5, 0.0)
	return _soft_particle_tex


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

	var fr_raw: Variant = chapter_data.get("firing_range", null)
	if fr_raw is Dictionary and not (fr_raw as Dictionary).is_empty():
		var fr_d: Dictionary = fr_raw as Dictionary
		if fr_d.has("weapon_rack_pos"):
			var rpos: Vector3 = _parse_vec3(fr_d.get("weapon_rack_pos"), Vector3.ZERO)
			out.append(Vector3(rpos.x, rpos.z, 3.8))
		var t_raw: Variant = fr_d.get("targets", [])
		if t_raw is Array:
			for t_item in (t_raw as Array):
				if t_item is Dictionary:
					var td: Dictionary = t_item as Dictionary
					var tp: Vector3 = _parse_vec3(td.get("pos", [0.0, 0.0, 0.0]), Vector3.ZERO)
					var span: float = maxf(float(td.get("patrol_span_x", 0.0)), 0.0)
					out.append(Vector3(tp.x, tp.z, maxf(4.8, span + 2.6)))

	var ent_raw: Variant = chapter_data.get("enterable_structures", [])
	if ent_raw is Array:
		for e_item in (ent_raw as Array):
			if e_item is Dictionary:
				var ed: Dictionary = e_item as Dictionary
				var ep: Vector3 = _parse_vec3(ed.get("pos", [0.0, 0.0, 0.0]), Vector3.ZERO)
				var etype: String = str(ed.get("type", "")).strip_edges().to_lower()
				var erot: float = float(ed.get("rot_y", 0.0))
				var rot_b: Basis = Basis(Vector3.UP, deg_to_rad(erot))
				var erad: float = 9.8 if etype.contains("colonnade") else (9.4 if etype.contains("stilt") else 7.8)
				out.append(Vector3(ep.x, ep.z, erad))
				if etype.contains("colonnade"):
					for sx in [-3.5, 3.5]:
						var end_pt: Vector3 = ep + rot_b * Vector3(float(sx), 0.0, 0.0)
						out.append(Vector3(end_pt.x, end_pt.z, 6.8))
				elif etype.contains("stilt"):
					var stair_pt: Vector3 = ep + rot_b * Vector3(0.0, 0.0, 4.4)
					out.append(Vector3(stair_pt.x, stair_pt.z, 4.8))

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

	var cps_ex: Variant = chapter_data.get("checkpoints", [])
	if cps_ex is Array:
		for cp_v in (cps_ex as Array):
			if cp_v is Dictionary and (cp_v as Dictionary).has("pos"):
				var cp_p: Vector3 = _parse_vec3((cp_v as Dictionary).get("pos"), Vector3.ZERO)
				out.append(Vector3(cp_p.x, cp_p.z, 5.0))

	var secs_ex: Variant = chapter_data.get("sectors", [])
	if secs_ex is Array:
		for sec_v in (secs_ex as Array):
			if sec_v is Dictionary:
				var sd: Dictionary = sec_v as Dictionary
				if sd.has("supply_pos"):
					var sp_p: Vector3 = _parse_vec3(sd.get("supply_pos"), Vector3.ZERO)
					out.append(Vector3(sp_p.x, sp_p.z, 4.0))
				var s_en: Variant = sd.get("enemy_spawns", [])
				if s_en is Array:
					for se_v in (s_en as Array):
						if se_v is Dictionary:
							var sep: Vector3 = _parse_vec3((se_v as Dictionary).get("pos", [0.0, 0.0, 0.0]), Vector3.ZERO)
							out.append(Vector3(sep.x, sep.z, 3.5))

	return out


func _is_near_enterable_footprint(x: float, z: float, pad_m: float = 1.85) -> bool:
	for entry in _enterable_structures:
		var inv_xf: Transform3D = entry.get("transform_inv", Transform3D.IDENTITY) as Transform3D
		var aabb: AABB = entry.get("local_bounds_aabb", AABB()) as AABB
		var wy: float = float(entry.get("floor_y", 0.0))
		var lp: Vector3 = inv_xf * Vector3(x, wy, z)
		var min_x: float = aabb.position.x - pad_m
		var max_x: float = aabb.position.x + aabb.size.x + pad_m
		var min_z: float = aabb.position.z - pad_m
		var max_z: float = aabb.position.z + aabb.size.z + pad_m
		if str(entry.get("type", "")) == "stilt_house_enterable":
			max_z = maxf(max_z, 5.4 + pad_m * 0.5)
		if lp.x >= min_x and lp.x <= max_x and lp.z >= min_z and lp.z <= max_z:
			return true
	return false


func _is_inside_exclusions(x: float, z: float, exclusions: Array[Vector3], radius_scale: float) -> bool:
	for ex in exclusions:
		var edx: float = x - ex.x
		var edz: float = z - ex.y
		var rad: float = ex.z * radius_scale
		if edx * edx + edz * edz < rad * rad:
			return true
	return false


func _is_too_close_2d(x: float, z: float, placed: Array[Vector2], min_dist: float) -> bool:
	var min_sq: float = min_dist * min_dist
	for pt in placed:
		var dx: float = x - pt.x
		var dz: float = z - pt.y
		if dx * dx + dz * dz < min_sq:
			return true
	return false


func _basis_aligned_to_normal(up_nrm: Vector3, yaw_rad: float) -> Basis:
	var up: Vector3 = up_nrm.normalized()
	if up.length_squared() < 0.01:
		up = Vector3.UP
	var fwd: Vector3 = Vector3(-sin(yaw_rad), 0.0, -cos(yaw_rad))
	var right: Vector3 = up.cross(fwd)
	if right.length_squared() < 0.0001:
		right = Vector3.RIGHT
	else:
		right = right.normalized()
	var ortho_fwd: Vector3 = right.cross(up).normalized()
	return Basis(right, up, -ortho_fwd).orthonormalized()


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
		[Vector3(wall_t, wall_h, half_d * 2.0 + wall_t), Vector3(-half_w - wall_t * 0.5, wall_h * 0.5 - 2.0, _terrain_center_z)],
		[Vector3(wall_t, wall_h, half_d * 2.0 + wall_t), Vector3(half_w + wall_t * 0.5, wall_h * 0.5 - 2.0, _terrain_center_z)],
		[Vector3(half_w * 2.0 + wall_t, wall_h, wall_t), Vector3(0.0, wall_h * 0.5 - 2.0, _terrain_center_z - half_d - wall_t * 0.5)],
		[Vector3(half_w * 2.0 + wall_t, wall_h, wall_t), Vector3(0.0, wall_h * 0.5 - 2.0, _terrain_center_z + half_d + wall_t * 0.5)],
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


# --- GLB Mesh Extraction, Alpha-Scissor Enforcement & Helpers ---

func _is_foliage_glb_path(glb_path: String) -> bool:
	return (
		glb_path == TREE_DIPTEROCARP_GLB
		or glb_path == TREE_PALM_GLB
		or glb_path == BAMBOO_CLUSTER_GLB
		or glb_path == FERN_GRASS_GLB
	)


func _is_alpha_foliage_material(mat: BaseMaterial3D, is_foliage_glb: bool, glb_path: String) -> bool:
	if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return true
	if glb_path == FERN_GRASS_GLB:
		return true
	if is_foliage_glb:
		var mname: String = mat.resource_name.to_lower()
		if (
			mname.contains("leaf")
			or mname.contains("leaves")
			or mname.contains("fern")
			or mname.contains("frond")
			or mname.contains("foliage")
			or mname.contains("canopy")
			or mname.contains("crown")
			or mname.contains("branch")
		):
			return true
	return false


func _is_opaque_bark_material(mat: BaseMaterial3D, is_foliage_glb: bool, glb_path: String) -> bool:
	if _is_alpha_foliage_material(mat, is_foliage_glb, glb_path):
		return false
	if is_foliage_glb:
		return true
	var mname: String = mat.resource_name.to_lower()
	return mname.contains("bark") or mname.contains("trunk")


func _prepare_extracted_mesh(mi: MeshInstance3D, is_foliage: bool, glb_path: String) -> Mesh:
	var mesh_copy: Mesh = mi.mesh
	if mesh_copy == null:
		return null
	var needs_dup: bool = false
	var surf_count: int = mesh_copy.get_surface_count()

	for s in range(surf_count):
		if mi.get_surface_override_material(s) != null:
			needs_dup = true
			break
		var smat: Material = mesh_copy.surface_get_material(s)
		if smat is BaseMaterial3D:
			var bmat: BaseMaterial3D = smat as BaseMaterial3D
			if _is_alpha_foliage_material(bmat, is_foliage, glb_path):
				needs_dup = true
				break
			if _is_opaque_bark_material(bmat, is_foliage, glb_path) and bmat.roughness > 0.96:
				needs_dup = true
				break

	if needs_dup:
		var dup_mesh: Mesh = mesh_copy.duplicate() as Mesh
		if dup_mesh != null:
			for s in range(dup_mesh.get_surface_count()):
				var src_mat: Material = mi.get_surface_override_material(s)
				if src_mat == null:
					src_mat = dup_mesh.surface_get_material(s)
				if src_mat is BaseMaterial3D and _is_alpha_foliage_material(src_mat as BaseMaterial3D, is_foliage, glb_path):
					var m_dup: BaseMaterial3D = (src_mat as BaseMaterial3D).duplicate() as BaseMaterial3D
					if m_dup != null:
						# Force sharp alpha-cutout with zero alpha-sorting artifacts on mobile
						m_dup.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
						m_dup.alpha_scissor_threshold = 0.42
						m_dup.cull_mode = BaseMaterial3D.CULL_DISABLED
						if is_foliage:
							m_dup.backlight_enabled = true
							m_dup.backlight = Color(0.16, 0.22, 0.08)
						dup_mesh.surface_set_material(s, m_dup)
				elif src_mat is BaseMaterial3D and _is_opaque_bark_material(src_mat as BaseMaterial3D, is_foliage, glb_path) and (src_mat as BaseMaterial3D).roughness > 0.96:
					var b_dup: BaseMaterial3D = (src_mat as BaseMaterial3D).duplicate() as BaseMaterial3D
					if b_dup != null:
						b_dup.roughness = minf(b_dup.roughness, 0.96)
						dup_mesh.surface_set_material(s, b_dup)
				elif mi.get_surface_override_material(s) != null:
					dup_mesh.surface_set_material(s, src_mat)
			mesh_copy = dup_mesh
	return mesh_copy


func _extract_mesh_and_local_xform(glb_path: String) -> Dictionary:
	var resolved_path: String = _resolve_dlc_asset(glb_path)
	if _mesh_extract_cache.has(resolved_path):
		return _mesh_extract_cache[resolved_path] as Dictionary

	var result: Dictionary = {"mesh": null, "local_xform": Transform3D.IDENTITY, "multi_node": false, "parts": []}
	if resolved_path == "" or not ResourceLoader.exists(resolved_path):
		_mesh_extract_cache[resolved_path] = result
		return result

	var ps: PackedScene = ResourceLoader.load(resolved_path) as PackedScene
	if ps == null:
		_mesh_extract_cache[resolved_path] = result
		return result

	var inst: Node = ps.instantiate()
	if inst == null:
		_mesh_extract_cache[resolved_path] = result
		return result

	var found_list: Array = []
	_collect_mesh_nodes_recursive(inst, Transform3D.IDENTITY, found_list)

	if found_list.size() >= 1:
		var is_foliage: bool = _is_foliage_glb_path(glb_path)
		var parts: Array = []
		for entry_v in found_list:
			var entry_d: Dictionary = entry_v as Dictionary
			var mi: MeshInstance3D = entry_d["node"] as MeshInstance3D
			var prepared: Mesh = _prepare_extracted_mesh(mi, is_foliage, glb_path)
			if prepared != null:
				parts.append({
					"mesh": prepared,
					"local_xform": entry_d["xform"] as Transform3D,
					"name": str(mi.name),
				})
		if not parts.is_empty():
			var first_p: Dictionary = parts[0] as Dictionary
			result["mesh"] = first_p["mesh"] as Mesh
			result["local_xform"] = first_p["local_xform"] as Transform3D
			result["multi_node"] = parts.size() > 1
			result["parts"] = parts

	# Free detached temp scene immediately to leave zero orphan nodes
	inst.free()
	_mesh_extract_cache[resolved_path] = result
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
