class_name CombatVFXManager
extends Node3D

# High-Performance Pooled Combat VFX Manager (60 FPS Mobile Forward/Metal Budget)
# Calibrated for ACES Filmic + Poly Haven HDRIs:
# - Authentic 9-material surface impact matrix (DIRT, WOOD, BRICK, SANDBAG, METAL, FLESH, WATER, ROCK, FOLIAGE)
# - Single-draw-call pooled MultiMeshInstance3D persistent bullet decals (MAX_DECALS = 48)
# - Single-draw-call pooled MultiMeshInstance3D ejected brass shell casings (MAX_SHELLS = 36)
# - Single-draw-call pooled MultiMeshInstance3D incandescent ricochet sparks & cordite smoke wisps
# - B41 RPG-7 backblast cone, natural ballistic tracer cadence (zero laser spam), and zero-leak teardown.

const VOLUMETRIC_SMOKE_SHADER: Shader = preload("res://assets/shaders/volumetric_smoke.gdshader")

const MAX_TRACERS: int = 36
const MAX_MUZZLE_FLASHES: int = 16
const MAX_IMPACTS: int = 48
const MAX_EXPLOSIONS: int = 12
const MAX_ACTIVE_BLAST_LIGHTS: int = 4
const MAX_SMOKE_SCREENS: int = 6
const SMOKE_PUFFS_PER_SCREEN: int = 7
const MAX_DEBRIS: int = 72
const MAX_SPARKS: int = 48
const MAX_DECALS: int = 48
const MAX_SHELLS: int = 36
const MAX_WISPS: int = 48

const GRAVITY: float = 16.8
const SHELL_GRAVITY: float = 9.8
const SHELL_LIFETIME: float = 4.5
const LEAF_GRAVITY: float = 2.65
const DECAL_SURFACE_OFFSET: float = 0.015
const POOL_CULL_AABB: AABB = AABB(Vector3(-420.0, -120.0, -420.0), Vector3(840.0, 340.0, 840.0))


class TracerSlot extends RefCounted:
	var mesh: MeshInstance3D
	var active: bool = false
	var age: float = 0.0
	var max_age: float = 0.24
	var pos: Vector3 = Vector3.ZERO
	var vel: Vector3 = Vector3.ZERO
	var basis_orient: Basis = Basis.IDENTITY
	var base_scale: Vector3 = Vector3.ONE


class MuzzleFlashSlot extends RefCounted:
	var mesh: MeshInstance3D
	var active: bool = false
	var age: float = 0.0
	var max_age: float = 0.048
	var pos: Vector3 = Vector3.ZERO
	var orient: Basis = Basis.IDENTITY
	var base_scale: float = 1.0


class ImpactSlot extends RefCounted:
	var mesh: MeshInstance3D
	var mat: ShaderMaterial
	var active: bool = false
	var age: float = 0.0
	var max_age: float = 0.55
	var pos: Vector3 = Vector3.ZERO
	var vel: Vector3 = Vector3.ZERO
	var start_scale: float = 0.14
	var end_scale: float = 0.65
	var start_opacity: float = 0.72
	var start_emission: float = 0.0
	var stretch_y: float = 1.0
	var spin_y: float = 0.0


class ExplosionSlot extends RefCounted:
	var active: bool = false
	var age: float = 0.0
	var max_age: float = 3.2
	var scorch_age: float = 0.0
	var scorch_max_age: float = 14.0
	var scorch_active: bool = false
	var origin: Vector3 = Vector3.ZERO
	var radius: float = 6.0
	var intensity: float = 1.0
	var peak_light_energy: float = 10.5
	var has_light: bool = false
	var fireball_mesh: MeshInstance3D
	var fireball_mat: ShaderMaterial
	var column_meshes: Array[MeshInstance3D] = []
	var column_mats: Array[ShaderMaterial] = []
	var column_offsets: Array[Vector3] = []
	var column_rise_speeds: Array[float] = []
	var column_delays: Array[float] = []
	var flash_light: OmniLight3D
	var scorch_mesh: MeshInstance3D


class SmokeScreenSlot extends RefCounted:
	var active: bool = false
	var age: float = 0.0
	var duration: float = 14.0
	var origin: Vector3 = Vector3.ZERO
	var radius: float = 6.5
	var puff_meshes: Array[MeshInstance3D] = []
	var puff_mats: Array[ShaderMaterial] = []
	var puff_offsets: Array[Vector3] = []
	var puff_scales: Array[float] = []
	var puff_rot_speeds: Array[float] = []


class DebrisSlot extends RefCounted:
	var active: bool = false
	var age: float = 0.0
	var max_age: float = 1.4
	var pos: Vector3 = Vector3.ZERO
	var vel: Vector3 = Vector3.ZERO
	var rot: Vector3 = Vector3.ZERO
	var ang_vel: Vector3 = Vector3.ZERO
	var scale_vec: Vector3 = Vector3.ONE
	var color: Color = Color(0.35, 0.22, 0.14, 1.0)
	var ground_y: float = 0.0
	var bounced: bool = false
	var is_leaf: bool = false
	var flutter_phase: float = 0.0
	var flutter_freq: float = 4.5
	var drag: float = 0.0


class SparkSlot extends RefCounted:
	var active: bool = false
	var age: float = 0.0
	var max_age: float = 0.22
	var pos: Vector3 = Vector3.ZERO
	var vel: Vector3 = Vector3.ZERO
	var scale_vec: Vector3 = Vector3(0.016, 0.016, 0.26)
	var color: Color = Color(1.0, 0.85, 0.42, 1.0)
	var ground_y: float = 0.0
	var bounced: bool = false


class DecalSlot extends RefCounted:
	var active: bool = false


class ShellSlot extends RefCounted:
	var active: bool = false
	var age: float = 0.0
	var max_age: float = SHELL_LIFETIME
	var pos: Vector3 = Vector3.ZERO
	var vel: Vector3 = Vector3.ZERO
	var rot: Vector3 = Vector3.ZERO
	var ang_vel: Vector3 = Vector3.ZERO
	var scale_vec: Vector3 = Vector3.ONE
	var color: Color = Color(0.92, 0.74, 0.34, 1.0)
	var ground_y: float = 0.0
	var bounce_count: int = 0
	var settled: bool = false


class WispSlot extends RefCounted:
	var active: bool = false
	var age: float = 0.0
	var max_age: float = 0.5
	var pos: Vector3 = Vector3.ZERO
	var vel: Vector3 = Vector3.ZERO
	var accel_y: float = 0.65
	var drag: float = 2.4
	var start_scale: float = 0.10
	var end_scale: float = 0.42
	var color: Color = Color(0.68, 0.66, 0.62, 0.36)


var _pools_ready: bool = false
var _signals_connected: bool = false

var _tracer_mesh: ArrayMesh = null
var _muzzle_mesh: ArrayMesh = null
var _puff_sphere_mesh: SphereMesh = null
var _fireball_sphere_mesh: SphereMesh = null
var _scorch_disc_mesh: CylinderMesh = null
var _debris_box_mesh: BoxMesh = null
var _spark_box_mesh: BoxMesh = null
var _decal_quad_mesh: QuadMesh = null
var _shell_cyl_mesh: CylinderMesh = null
var _wisp_quad_mesh: QuadMesh = null

var _decal_texture: ImageTexture = null
var _wisp_texture: ImageTexture = null

var _mat_tracer_vn: StandardMaterial3D = null
var _mat_tracer_kr: StandardMaterial3D = null
var _mat_tracer_rocket: StandardMaterial3D = null
var _mat_muzzle_flash: StandardMaterial3D = null
var _mat_scorch: StandardMaterial3D = null
var _mat_debris: StandardMaterial3D = null
var _mat_spark: StandardMaterial3D = null
var _mat_decal: StandardMaterial3D = null
var _mat_shell: StandardMaterial3D = null
var _mat_wisp: StandardMaterial3D = null

var _pool_containers: Array[Node] = []
var _tracers: Array[TracerSlot] = []
var _muzzle_flashes: Array[MuzzleFlashSlot] = []
var _impacts: Array[ImpactSlot] = []
var _explosions: Array[ExplosionSlot] = []
var _smoke_screens: Array[SmokeScreenSlot] = []
var _debris_slots: Array[DebrisSlot] = []
var _spark_slots: Array[SparkSlot] = []
var _decal_slots: Array[DecalSlot] = []
var _shell_slots: Array[ShellSlot] = []
var _wisp_slots: Array[WispSlot] = []

var _debris_multimesh_node: MultiMeshInstance3D = null
var _debris_multimesh: MultiMesh = null
var _spark_multimesh_node: MultiMeshInstance3D = null
var _spark_multimesh: MultiMesh = null
var _decal_multimesh_node: MultiMeshInstance3D = null
var _decal_multimesh: MultiMesh = null
var _shell_multimesh_node: MultiMeshInstance3D = null
var _shell_multimesh: MultiMesh = null
var _wisp_multimesh_node: MultiMeshInstance3D = null
var _wisp_multimesh: MultiMesh = null

var _tracer_cursor: int = 0
var _muzzle_cursor: int = 0
var _impact_cursor: int = 0
var _explosion_cursor: int = 0
var _smoke_cursor: int = 0
var _debris_cursor: int = 0
var _spark_cursor: int = 0
var _decal_cursor: int = 0
var _shell_cursor: int = 0
var _wisp_cursor: int = 0

var _friendly_shot_counter: int = 0
var _enemy_shot_counter: int = 0
var _vfx_density_scale: float = 1.0


func _ready() -> void:
	_ensure_pools()
	_sync_vfx_density_from_state()
	_connect_event_bus()


func _exit_tree() -> void:
	_disconnect_event_bus()
	_release_pools()


func set_vfx_density_scale(scale_v: float) -> void:
	_vfx_density_scale = clampf(scale_v, 0.25, 1.50)


func get_vfx_density_scale() -> float:
	return _vfx_density_scale


func _scaled_vfx_count(base_count: int, min_count: int = 1) -> int:
	if base_count <= 0:
		return 0
	return maxi(min_count, int(round(float(base_count) * _vfx_density_scale)))


func _sync_vfx_density_from_state(preset_override: String = "") -> void:
	if not preset_override.is_empty():
		var prof_ov: Dictionary = GameConstants.get_graphics_preset_profile(preset_override)
		set_vfx_density_scale(float(prof_ov.get("vfx_scale", 1.0)))
		return
	var cs: Node = get_node_or_null("/root/CampaignState") if is_inside_tree() else null
	if cs != null:
		if cs.has_method("get_graphics_profile"):
			var raw_p: Variant = cs.call("get_graphics_profile")
			if raw_p is Dictionary:
				set_vfx_density_scale(float((raw_p as Dictionary).get("vfx_scale", 1.0)))
				return
		if "graphics_quality" in cs:
			var prof_cs: Dictionary = GameConstants.get_graphics_preset_profile(str(cs.get("graphics_quality")))
			set_vfx_density_scale(float(prof_cs.get("vfx_scale", 1.0)))


func _on_graphics_settings_changed(preset: String) -> void:
	_sync_vfx_density_from_state(preset)


func _release_pools() -> void:
	if _pools_ready:
		clear_all_vfx()

	for c in _pool_containers:
		if is_instance_valid(c):
			c.queue_free()
	_pool_containers.clear()

	if is_instance_valid(_debris_multimesh_node):
		_debris_multimesh_node.multimesh = null
		_debris_multimesh_node.queue_free()
	_debris_multimesh_node = null
	_debris_multimesh = null

	if is_instance_valid(_spark_multimesh_node):
		_spark_multimesh_node.multimesh = null
		_spark_multimesh_node.queue_free()
	_spark_multimesh_node = null
	_spark_multimesh = null

	if is_instance_valid(_decal_multimesh_node):
		_decal_multimesh_node.multimesh = null
		_decal_multimesh_node.queue_free()
	_decal_multimesh_node = null
	_decal_multimesh = null

	if is_instance_valid(_shell_multimesh_node):
		_shell_multimesh_node.multimesh = null
		_shell_multimesh_node.queue_free()
	_shell_multimesh_node = null
	_shell_multimesh = null

	if is_instance_valid(_wisp_multimesh_node):
		_wisp_multimesh_node.multimesh = null
		_wisp_multimesh_node.queue_free()
	_wisp_multimesh_node = null
	_wisp_multimesh = null

	_tracers.clear()
	_muzzle_flashes.clear()
	_impacts.clear()
	_explosions.clear()
	_smoke_screens.clear()
	_debris_slots.clear()
	_spark_slots.clear()
	_decal_slots.clear()
	_shell_slots.clear()
	_wisp_slots.clear()

	_tracer_mesh = null
	_muzzle_mesh = null
	_puff_sphere_mesh = null
	_fireball_sphere_mesh = null
	_scorch_disc_mesh = null
	_debris_box_mesh = null
	_spark_box_mesh = null
	_decal_quad_mesh = null
	_shell_cyl_mesh = null
	_wisp_quad_mesh = null

	_decal_texture = null
	_wisp_texture = null

	_mat_tracer_vn = null
	_mat_tracer_kr = null
	_mat_tracer_rocket = null
	_mat_muzzle_flash = null
	_mat_scorch = null
	_mat_debris = null
	_mat_spark = null
	_mat_decal = null
	_mat_shell = null
	_mat_wisp = null

	_tracer_cursor = 0
	_muzzle_cursor = 0
	_impact_cursor = 0
	_explosion_cursor = 0
	_smoke_cursor = 0
	_debris_cursor = 0
	_spark_cursor = 0
	_decal_cursor = 0
	_shell_cursor = 0
	_wisp_cursor = 0
	_friendly_shot_counter = 0
	_enemy_shot_counter = 0
	_pools_ready = false


func _connect_event_bus() -> void:
	if _signals_connected:
		return
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb == null:
		return
	if not eb.weapon_fired.is_connected(_on_weapon_fired):
		eb.weapon_fired.connect(_on_weapon_fired)
	if not eb.bullet_impact.is_connected(_on_bullet_impact):
		eb.bullet_impact.connect(_on_bullet_impact)
	if not eb.explosion_occurred.is_connected(_on_explosion_occurred):
		eb.explosion_occurred.connect(_on_explosion_occurred)
	if not eb.smoke_cloud_spawned.is_connected(_on_smoke_cloud_spawned):
		eb.smoke_cloud_spawned.connect(_on_smoke_cloud_spawned)
	if not eb.destructible_breached.is_connected(_on_destructible_breached):
		eb.destructible_breached.connect(_on_destructible_breached)
	if eb.has_signal("graphics_settings_changed") and not eb.is_connected("graphics_settings_changed", _on_graphics_settings_changed):
		eb.connect("graphics_settings_changed", _on_graphics_settings_changed)
	_signals_connected = true


func _disconnect_event_bus() -> void:
	if not _signals_connected:
		return
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		if eb.weapon_fired.is_connected(_on_weapon_fired):
			eb.weapon_fired.disconnect(_on_weapon_fired)
		if eb.bullet_impact.is_connected(_on_bullet_impact):
			eb.bullet_impact.disconnect(_on_bullet_impact)
		if eb.explosion_occurred.is_connected(_on_explosion_occurred):
			eb.explosion_occurred.disconnect(_on_explosion_occurred)
		if eb.smoke_cloud_spawned.is_connected(_on_smoke_cloud_spawned):
			eb.smoke_cloud_spawned.disconnect(_on_smoke_cloud_spawned)
		if eb.destructible_breached.is_connected(_on_destructible_breached):
			eb.destructible_breached.disconnect(_on_destructible_breached)
		if eb.has_signal("graphics_settings_changed") and eb.is_connected("graphics_settings_changed", _on_graphics_settings_changed):
			eb.disconnect("graphics_settings_changed", _on_graphics_settings_changed)
	_signals_connected = false


func _ensure_pools() -> void:
	if _pools_ready:
		return
	_pools_ready = true

	_build_shared_meshes_and_materials()
	_init_tracer_pool()
	_init_muzzle_flash_pool()
	_init_impact_pool()
	_init_explosion_pool()
	_init_smoke_screen_pool()
	_init_debris_pool()
	_init_spark_pool()
	_init_decal_pool()
	_init_shell_pool()
	_init_wisp_pool()


func _build_shared_meshes_and_materials() -> void:
	_tracer_mesh = _create_tracer_streak_mesh()
	_muzzle_mesh = _create_muzzle_star_mesh()
	_decal_texture = _create_bullet_decal_texture()
	_wisp_texture = _create_soft_wisp_texture()

	_puff_sphere_mesh = SphereMesh.new()
	_puff_sphere_mesh.radius = 0.5
	_puff_sphere_mesh.height = 1.0
	_puff_sphere_mesh.radial_segments = 10
	_puff_sphere_mesh.rings = 6

	_fireball_sphere_mesh = SphereMesh.new()
	_fireball_sphere_mesh.radius = 0.5
	_fireball_sphere_mesh.height = 1.0
	_fireball_sphere_mesh.radial_segments = 14
	_fireball_sphere_mesh.rings = 8

	_scorch_disc_mesh = CylinderMesh.new()
	_scorch_disc_mesh.top_radius = 1.0
	_scorch_disc_mesh.bottom_radius = 1.0
	_scorch_disc_mesh.height = 0.025
	_scorch_disc_mesh.radial_segments = 12
	_scorch_disc_mesh.rings = 1

	# Slender Luminous Brass-Amber VN Friendly Ballistic Tracer (physically grounded, zero neon bloat)
	_mat_tracer_vn = StandardMaterial3D.new()
	_mat_tracer_vn.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_tracer_vn.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat_tracer_vn.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_tracer_vn.vertex_color_use_as_albedo = true
	_mat_tracer_vn.no_depth_test = false
	_mat_tracer_vn.albedo_color = Color(3.6, 2.25, 0.72, 0.88)

	# Authentic Soviet/Type-56 Green-Gold Phosphor KR Tracer (crisp tactical distinction, not arcade laser)
	_mat_tracer_kr = StandardMaterial3D.new()
	_mat_tracer_kr.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_tracer_kr.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat_tracer_kr.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_tracer_kr.vertex_color_use_as_albedo = true
	_mat_tracer_kr.albedo_color = Color(1.05, 3.15, 0.86, 0.88)

	# B41 / Heavy Ordnance Rocket Motor Exhaust Streak
	_mat_tracer_rocket = StandardMaterial3D.new()
	_mat_tracer_rocket.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_tracer_rocket.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat_tracer_rocket.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_tracer_rocket.vertex_color_use_as_albedo = true
	_mat_tracer_rocket.albedo_color = Color(4.9, 2.05, 0.46, 0.96)

	# Crisp HDR Muzzle Flash Star Material (vertex-faded tips for photorealistic snap)
	_mat_muzzle_flash = StandardMaterial3D.new()
	_mat_muzzle_flash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_muzzle_flash.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat_muzzle_flash.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_muzzle_flash.vertex_color_use_as_albedo = true
	_mat_muzzle_flash.albedo_color = Color(4.8, 3.05, 0.98, 0.90)

	# Dark Charred Ground Scorch Mark Material
	_mat_scorch = StandardMaterial3D.new()
	_mat_scorch.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_scorch.albedo_color = Color(0.035, 0.030, 0.028, 0.84)
	_mat_scorch.roughness = 0.99
	_mat_scorch.metallic = 0.0


func _create_tracer_streak_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Slender crossed ballistic needle along -Z with luminous leading core & clean tapered tail
	var hw: float = 0.0115
	var tip_z: float = -1.0
	var shoulder_z: float = -0.80
	var tail_z: float = 0.0

	var col_tip: Color = Color(1.0, 0.98, 0.92, 1.0)
	var col_shoulder: Color = Color(0.88, 0.80, 0.66, 0.82)
	var col_tail: Color = Color(0.04, 0.02, 0.01, 0.0)

	# Horizontal fin (XZ plane)
	_add_colored_tri(st, Vector3(0.0, 0.0, tail_z), col_tail, Vector3(-hw, 0.0, shoulder_z), col_shoulder, Vector3(0.0, 0.0, tip_z), col_tip)
	_add_colored_tri(st, Vector3(0.0, 0.0, tail_z), col_tail, Vector3(0.0, 0.0, tip_z), col_tip, Vector3(hw, 0.0, shoulder_z), col_shoulder)
	# Vertical fin (YZ plane)
	_add_colored_tri(st, Vector3(0.0, 0.0, tail_z), col_tail, Vector3(0.0, -hw, shoulder_z), col_shoulder, Vector3(0.0, 0.0, tip_z), col_tip)
	_add_colored_tri(st, Vector3(0.0, 0.0, tail_z), col_tail, Vector3(0.0, 0.0, tip_z), col_tip, Vector3(0.0, hw, shoulder_z), col_shoulder)

	return st.commit()


func _create_muzzle_star_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var col_core: Color = Color(1.0, 0.96, 0.88, 1.0)
	var col_mid: Color = Color(0.88, 0.62, 0.28, 0.72)
	var col_tip: Color = Color(0.28, 0.10, 0.02, 0.0)

	# Forward 3D flame tongue along -Z (2 perpendicular tapered fins)
	var f_len: float = 0.44
	var f_rad: float = 0.105
	var f_mid: float = -0.14
	_add_colored_tri(st, Vector3.ZERO, col_core, Vector3(-f_rad, 0.0, f_mid), col_mid, Vector3(0.0, 0.0, -f_len), col_tip)
	_add_colored_tri(st, Vector3.ZERO, col_core, Vector3(0.0, 0.0, -f_len), col_tip, Vector3(f_rad, 0.0, f_mid), col_mid)
	_add_colored_tri(st, Vector3.ZERO, col_core, Vector3(0.0, -f_rad, f_mid), col_mid, Vector3(0.0, 0.0, -f_len), col_tip)
	_add_colored_tri(st, Vector3.ZERO, col_core, Vector3(0.0, 0.0, -f_len), col_tip, Vector3(0.0, f_rad, f_mid), col_mid)

	# Crisp front-facing 4-point star flare (XY plane)
	var s_out: float = 0.25
	var s_in: float = 0.046
	var z_off: float = -0.05
	_add_colored_tri(st, Vector3(0.0, s_in, z_off), col_core, Vector3(s_out, 0.0, z_off), col_tip, Vector3(0.0, -s_in, z_off), col_core)
	_add_colored_tri(st, Vector3(0.0, -s_in, z_off), col_core, Vector3(-s_out, 0.0, z_off), col_tip, Vector3(0.0, s_in, z_off), col_core)
	_add_colored_tri(st, Vector3(-s_in, 0.0, z_off), col_core, Vector3(0.0, s_out, z_off), col_tip, Vector3(s_in, 0.0, z_off), col_core)
	_add_colored_tri(st, Vector3(s_in, 0.0, z_off), col_core, Vector3(0.0, -s_out, z_off), col_tip, Vector3(-s_in, 0.0, z_off), col_core)

	return st.commit()


func _create_bullet_decal_texture() -> ImageTexture:
	# Procedural 64x64 RGBA ragged impact crater: dark cavity core + fractured chipped rim + micro-cracks
	var sz: int = 64
	var img: Image = Image.create_empty(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz - 1) * 0.5

	for y in range(sz):
		var dy: float = (float(y) - half) / half
		for x in range(sz):
			var dx: float = (float(x) - half) / half
			var r: float = sqrt(dx * dx + dy * dy)
			if r >= 0.99:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
				continue

			var ang: float = atan2(dy, dx)
			# Deterministic multi-frequency ragged edge & radial fracture spikes
			var jagged: float = 0.09 * sin(ang * 5.0 + 0.7) + 0.06 * cos(ang * 9.0 - 1.3) + 0.04 * sin(ang * 15.0 + 2.4)
			var crack_spike: float = pow(maxf(0.0, cos(ang * 7.0 + 0.5)), 8.0) * 0.20 + pow(maxf(0.0, sin(ang * 11.0 - 0.9)), 10.0) * 0.16
			var grain: float = fposmod(sin(float(x) * 12.9898 + float(y) * 78.233) * 43758.5453, 1.0)

			var core_r: float = 0.28 + jagged * 0.45
			var rim_r: float = 0.58 + jagged + crack_spike
			var halo_r: float = 0.92 + jagged * 0.55

			var val: float = 0.0
			var alpha: float = 0.0
			if r < core_r:
				# Deep shadowed bullet bore cavity
				var inner_t: float = clampf(r / maxf(core_r, 0.05), 0.0, 1.0)
				val = lerpf(0.06, 0.16, inner_t) * (0.85 + 0.25 * grain)
				alpha = 0.96
			elif r < rim_r:
				# Chipped / splintered rim (bright neutral so instance color cleanly tints limestone/brick/wood/metal)
				var rim_t: float = clampf((r - core_r) / maxf(rim_r - core_r, 0.05), 0.0, 1.0)
				val = lerpf(0.92, 0.42, rim_t) * (0.82 + 0.28 * grain)
				alpha = lerpf(0.92, 0.62, rim_t)
			elif r < halo_r:
				# Outer scorch / dust ring tapering smoothly to transparent edge
				var out_t: float = clampf((r - rim_r) / maxf(halo_r - rim_r, 0.05), 0.0, 1.0)
				var crack_vis: float = crack_spike * 2.2 * (1.0 - out_t)
				val = lerpf(0.30, 0.12, out_t) * (0.80 + 0.30 * grain)
				alpha = clampf((1.0 - out_t) * (1.0 - out_t) * 0.52 + crack_vis * 0.45, 0.0, 0.78)

			img.set_pixel(x, y, Color(clampf(val, 0.0, 1.0), clampf(val, 0.0, 1.0), clampf(val, 0.0, 1.0), clampf(alpha, 0.0, 1.0)))

	return ImageTexture.create_from_image(img)


func _create_soft_wisp_texture() -> ImageTexture:
	# Procedural 64x64 RGBA organic smoke wisp (soft billowy core fading smoothly to 0 at edges)
	var sz: int = 64
	var img: Image = Image.create_empty(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz - 1) * 0.5

	for y in range(sz):
		var dy: float = (float(y) - half) / half
		for x in range(sz):
			var dx: float = (float(x) - half) / half
			var r: float = sqrt(dx * dx + dy * dy)
			if r >= 0.99:
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, 0.0))
				continue

			var ang: float = atan2(dy, dx)
			var wisp_lobe: float = 0.84 + 0.12 * sin(ang * 3.0 + 0.9) + 0.08 * cos(ang * 5.0 - 0.6)
			var falloff: float = clampf(1.0 - (r / wisp_lobe), 0.0, 1.0)
			var alpha: float = falloff * falloff * (3.0 - 2.0 * falloff)
			var shade: float = clampf(0.86 + 0.14 * (1.0 - dy * 0.5), 0.70, 1.0)
			img.set_pixel(x, y, Color(shade, shade, shade, clampf(alpha, 0.0, 1.0)))

	return ImageTexture.create_from_image(img)


func _add_colored_tri(
	st: SurfaceTool,
	a: Vector3,
	ca: Color,
	b: Vector3,
	cb: Color,
	c: Vector3,
	cc: Color
) -> void:
	st.set_color(ca)
	st.add_vertex(a)
	st.set_color(cb)
	st.add_vertex(b)
	st.set_color(cc)
	st.add_vertex(c)


func _create_smoke_shader_mat(phase: float = 0.0) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = VOLUMETRIC_SMOKE_SHADER
	mat.set_shader_parameter("smoke_color", Color(0.62, 0.60, 0.56, 1.0))
	mat.set_shader_parameter("emission_color", Color(1.0, 0.48, 0.12, 1.0))
	mat.set_shader_parameter("emission_strength", 0.0)
	mat.set_shader_parameter("opacity", 0.78)
	mat.set_shader_parameter("billow_speed", 0.6)
	mat.set_shader_parameter("edge_softness", 1.75)
	mat.set_shader_parameter("noise_scale", 2.3)
	mat.set_shader_parameter("displace_amount", 0.18)
	mat.set_shader_parameter("phase_offset", phase)
	return mat


func _init_tracer_pool() -> void:
	var container: Node3D = Node3D.new()
	container.name = "TracerPool"
	add_child(container)
	_pool_containers.append(container)
	for i in range(MAX_TRACERS):
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = _tracer_mesh
		mi.material_override = _mat_tracer_vn
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		container.add_child(mi)

		var slot: TracerSlot = TracerSlot.new()
		slot.mesh = mi
		_tracers.append(slot)


func _init_muzzle_flash_pool() -> void:
	var container: Node3D = Node3D.new()
	container.name = "MuzzleFlashPool"
	add_child(container)
	_pool_containers.append(container)
	for i in range(MAX_MUZZLE_FLASHES):
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = _muzzle_mesh
		mi.material_override = _mat_muzzle_flash
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		container.add_child(mi)

		var slot: MuzzleFlashSlot = MuzzleFlashSlot.new()
		slot.mesh = mi
		_muzzle_flashes.append(slot)


func _init_impact_pool() -> void:
	var container: Node3D = Node3D.new()
	container.name = "ImpactPool"
	add_child(container)
	_pool_containers.append(container)
	for i in range(MAX_IMPACTS):
		var mat: ShaderMaterial = _create_smoke_shader_mat(float(i) * 2.37)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = _puff_sphere_mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		container.add_child(mi)

		var slot: ImpactSlot = ImpactSlot.new()
		slot.mesh = mi
		slot.mat = mat
		_impacts.append(slot)


func _init_explosion_pool() -> void:
	var container: Node3D = Node3D.new()
	container.name = "ExplosionPool"
	add_child(container)
	_pool_containers.append(container)
	for i in range(MAX_EXPLOSIONS):
		var slot: ExplosionSlot = ExplosionSlot.new()

		# Core HDR detonation flash -> fireball -> dense soot cloud
		var fb_mat: ShaderMaterial = _create_smoke_shader_mat(float(i) * 5.13)
		var fb_mi: MeshInstance3D = MeshInstance3D.new()
		fb_mi.mesh = _fireball_sphere_mesh
		fb_mi.material_override = fb_mat
		fb_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fb_mi.visible = false
		container.add_child(fb_mi)
		slot.fireball_mesh = fb_mi
		slot.fireball_mat = fb_mat

		# 3 rising soot-black turbulent smoke column billows
		for j in range(3):
			var c_mat: ShaderMaterial = _create_smoke_shader_mat(float(i) * 7.1 + float(j) * 3.7)
			var c_mi: MeshInstance3D = MeshInstance3D.new()
			c_mi.mesh = _puff_sphere_mesh
			c_mi.material_override = c_mat
			c_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			c_mi.visible = false
			container.add_child(c_mi)
			slot.column_meshes.append(c_mi)
			slot.column_mats.append(c_mat)
			slot.column_offsets.append(Vector3.ZERO)
			slot.column_rise_speeds.append(2.2)
			slot.column_delays.append(0.07 * float(j))

		# Pooled non-shadowing OmniLight3D blast flash (decays sharply in 0.24s)
		var light: OmniLight3D = OmniLight3D.new()
		light.light_color = Color(1.0, 0.66, 0.28)
		light.light_energy = 0.0
		light.omni_range = 24.0
		light.omni_attenuation = 1.6
		light.shadow_enabled = false
		light.visible = false
		container.add_child(light)
		slot.flash_light = light

		# Ground charred scorch mark disc
		var scorch_mi: MeshInstance3D = MeshInstance3D.new()
		scorch_mi.mesh = _scorch_disc_mesh
		scorch_mi.material_override = _mat_scorch
		scorch_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		scorch_mi.visible = false
		container.add_child(scorch_mi)
		slot.scorch_mesh = scorch_mi

		_explosions.append(slot)


func _init_smoke_screen_pool() -> void:
	var container: Node3D = Node3D.new()
	container.name = "SmokeScreenPool"
	add_child(container)
	_pool_containers.append(container)
	for i in range(MAX_SMOKE_SCREENS):
		var slot: SmokeScreenSlot = SmokeScreenSlot.new()
		for j in range(SMOKE_PUFFS_PER_SCREEN):
			var s_mat: ShaderMaterial = _create_smoke_shader_mat(float(i) * 11.3 + float(j) * 4.19)
			s_mat.set_shader_parameter("smoke_color", Color(0.68, 0.69, 0.66, 1.0))
			s_mat.set_shader_parameter("emission_strength", 0.0)
			s_mat.set_shader_parameter("billow_speed", 0.52)
			s_mat.set_shader_parameter("edge_softness", 1.75)
			s_mat.set_shader_parameter("displace_amount", 0.20)

			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = _fireball_sphere_mesh
			mi.material_override = s_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visible = false
			container.add_child(mi)

			slot.puff_meshes.append(mi)
			slot.puff_mats.append(s_mat)
			slot.puff_offsets.append(Vector3.ZERO)
			slot.puff_scales.append(1.0)
			slot.puff_rot_speeds.append(0.25)
		_smoke_screens.append(slot)


func _init_debris_pool() -> void:
	_debris_box_mesh = BoxMesh.new()
	_debris_box_mesh.size = Vector3(0.16, 0.10, 0.20)

	_mat_debris = StandardMaterial3D.new()
	_mat_debris.vertex_color_use_as_albedo = true
	_mat_debris.roughness = 0.88
	_mat_debris.metallic = 0.08
	_mat_debris.cull_mode = BaseMaterial3D.CULL_DISABLED
	_debris_box_mesh.material = _mat_debris

	_debris_multimesh = MultiMesh.new()
	_debris_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_debris_multimesh.use_colors = true
	_debris_multimesh.instance_count = MAX_DEBRIS
	_debris_multimesh.mesh = _debris_box_mesh

	var hidden_xform: Transform3D = _hidden_xform()
	for i in range(MAX_DEBRIS):
		_debris_multimesh.set_instance_transform(i, hidden_xform)
		_debris_multimesh.set_instance_color(i, Color(0.36, 0.20, 0.12, 1.0))
		_debris_slots.append(DebrisSlot.new())

	_debris_multimesh_node = MultiMeshInstance3D.new()
	_debris_multimesh_node.name = "DebrisMultiMesh"
	_debris_multimesh_node.multimesh = _debris_multimesh
	_debris_multimesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_debris_multimesh_node.custom_aabb = POOL_CULL_AABB
	_debris_multimesh_node.visible = false
	add_child(_debris_multimesh_node)


func _init_spark_pool() -> void:
	_spark_box_mesh = BoxMesh.new()
	_spark_box_mesh.size = Vector3(1.0, 1.0, 1.0)

	_mat_spark = StandardMaterial3D.new()
	_mat_spark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_spark.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat_spark.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_spark.vertex_color_use_as_albedo = true
	_mat_spark.albedo_color = Color(4.2, 3.6, 2.4, 1.0)
	_spark_box_mesh.material = _mat_spark

	_spark_multimesh = MultiMesh.new()
	_spark_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_spark_multimesh.use_colors = true
	_spark_multimesh.instance_count = MAX_SPARKS
	_spark_multimesh.mesh = _spark_box_mesh

	var hidden_xform: Transform3D = _hidden_xform()
	for i in range(MAX_SPARKS):
		_spark_multimesh.set_instance_transform(i, hidden_xform)
		_spark_multimesh.set_instance_color(i, Color(1.0, 0.85, 0.42, 1.0))
		_spark_slots.append(SparkSlot.new())

	_spark_multimesh_node = MultiMeshInstance3D.new()
	_spark_multimesh_node.name = "SparkMultiMesh"
	_spark_multimesh_node.multimesh = _spark_multimesh
	_spark_multimesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spark_multimesh_node.custom_aabb = POOL_CULL_AABB
	_spark_multimesh_node.visible = false
	add_child(_spark_multimesh_node)


func _init_decal_pool() -> void:
	_decal_quad_mesh = QuadMesh.new()
	_decal_quad_mesh.size = Vector2(1.0, 1.0)

	_mat_decal = StandardMaterial3D.new()
	_mat_decal.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_decal.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_mat_decal.render_priority = 1
	_mat_decal.vertex_color_use_as_albedo = true
	_mat_decal.albedo_texture = _decal_texture
	_mat_decal.roughness = 0.92
	_mat_decal.metallic = 0.05
	_mat_decal.cull_mode = BaseMaterial3D.CULL_BACK
	_decal_quad_mesh.material = _mat_decal

	_decal_multimesh = MultiMesh.new()
	_decal_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_decal_multimesh.use_colors = true
	_decal_multimesh.instance_count = MAX_DECALS
	_decal_multimesh.mesh = _decal_quad_mesh

	var hidden_xform: Transform3D = _hidden_xform()
	for i in range(MAX_DECALS):
		_decal_multimesh.set_instance_transform(i, hidden_xform)
		_decal_multimesh.set_instance_color(i, Color(0.22, 0.16, 0.10, 0.92))
		_decal_slots.append(DecalSlot.new())

	_decal_multimesh_node = MultiMeshInstance3D.new()
	_decal_multimesh_node.name = "BulletDecalPool"
	_decal_multimesh_node.multimesh = _decal_multimesh
	_decal_multimesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_decal_multimesh_node.custom_aabb = POOL_CULL_AABB
	_decal_multimesh_node.visible = false
	add_child(_decal_multimesh_node)


func _init_shell_pool() -> void:
	_shell_cyl_mesh = CylinderMesh.new()
	_shell_cyl_mesh.top_radius = 0.0055
	_shell_cyl_mesh.bottom_radius = 0.0055
	_shell_cyl_mesh.height = 0.038
	_shell_cyl_mesh.radial_segments = 6
	_shell_cyl_mesh.rings = 1

	_mat_shell = StandardMaterial3D.new()
	_mat_shell.vertex_color_use_as_albedo = true
	_mat_shell.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	_mat_shell.metallic = 0.88
	_mat_shell.roughness = 0.25
	_shell_cyl_mesh.material = _mat_shell

	_shell_multimesh = MultiMesh.new()
	_shell_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_shell_multimesh.use_colors = true
	_shell_multimesh.instance_count = MAX_SHELLS
	_shell_multimesh.mesh = _shell_cyl_mesh

	var hidden_xform: Transform3D = _hidden_xform()
	for i in range(MAX_SHELLS):
		_shell_multimesh.set_instance_transform(i, hidden_xform)
		_shell_multimesh.set_instance_color(i, Color(0.92, 0.74, 0.34, 1.0))
		_shell_slots.append(ShellSlot.new())

	_shell_multimesh_node = MultiMeshInstance3D.new()
	_shell_multimesh_node.name = "ShellCasingPool"
	_shell_multimesh_node.multimesh = _shell_multimesh
	_shell_multimesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shell_multimesh_node.custom_aabb = POOL_CULL_AABB
	_shell_multimesh_node.visible = false
	add_child(_shell_multimesh_node)


func _init_wisp_pool() -> void:
	_wisp_quad_mesh = QuadMesh.new()
	_wisp_quad_mesh.size = Vector2(1.0, 1.0)

	_mat_wisp = StandardMaterial3D.new()
	_mat_wisp.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_wisp.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_mat_wisp.vertex_color_use_as_albedo = true
	_mat_wisp.albedo_texture = _wisp_texture
	_mat_wisp.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_mat_wisp.billboard_keep_scale = true
	_mat_wisp.roughness = 1.0
	_mat_wisp.metallic = 0.0
	_mat_wisp.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_mat_wisp.disable_receive_shadows = true
	_wisp_quad_mesh.material = _mat_wisp

	_wisp_multimesh = MultiMesh.new()
	_wisp_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_wisp_multimesh.use_colors = true
	_wisp_multimesh.instance_count = MAX_WISPS
	_wisp_multimesh.mesh = _wisp_quad_mesh

	var hidden_xform: Transform3D = _hidden_xform()
	for i in range(MAX_WISPS):
		_wisp_multimesh.set_instance_transform(i, hidden_xform)
		_wisp_multimesh.set_instance_color(i, Color(0.68, 0.66, 0.62, 0.0))
		_wisp_slots.append(WispSlot.new())

	_wisp_multimesh_node = MultiMeshInstance3D.new()
	_wisp_multimesh_node.name = "CorditeWispPool"
	_wisp_multimesh_node.multimesh = _wisp_multimesh
	_wisp_multimesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wisp_multimesh_node.custom_aabb = POOL_CULL_AABB
	_wisp_multimesh_node.visible = false
	add_child(_wisp_multimesh_node)


# --- EventBus Signal Handlers ---

func _on_weapon_fired(weapon_id: String, muzzle_pos: Vector3, direction: Vector3, is_player: bool) -> void:
	_ensure_pools()
	var wid_lower: String = weapon_id.to_lower()
	var dir: Vector3 = direction.normalized()
	if dir.length_squared() < 0.0001:
		dir = Vector3.FORWARD

	var is_friendly: bool = is_player or wid_lower.begins_with("vn_") or wid_lower.begins_with("ally_") or wid_lower.begins_with("squad_")
	var is_b41: bool = wid_lower.contains("b41") or wid_lower.contains("rpg")
	var is_ordnance: bool = is_b41 or wid_lower.contains("cannon") or wid_lower.contains("m79")
	var is_pistol: bool = wid_lower.contains("k54") or wid_lower.contains("pistol")

	var flash_scale: float = _weapon_flash_scale(wid_lower)

	# B41 RPG-7 backblast cone behind launcher tube
	if is_b41:
		var rear_pos: Vector3 = muzzle_pos - dir * 1.15
		spawn_backblast(rear_pos, -dir)
	elif not is_ordnance:
		# Eject metallic brass shell casing from right breech port on every ballistic shot
		var right: Vector3 = dir.cross(Vector3.UP)
		if right.length_squared() < 0.0001:
			right = Vector3.RIGHT
		else:
			right = right.normalized()
		var eject_origin: Vector3 = muzzle_pos - dir * 0.30 + right * 0.08
		var eject_dir: Vector3 = (right * 0.88 + Vector3.UP * 0.42 - dir * 0.22).normalized()
		spawn_shell_casing(eject_origin, eject_dir, wid_lower)

	# Natural ballistic tracer cadence (NO laser spam — 1-in-3 rifles/LMG, 1-in-2 DShK, 1-in-4 pistol; every shot for ordnance)
	var emit_tracer: bool = true
	if not is_ordnance:
		var cadence: int = 3
		if wid_lower.contains("dshk"):
			cadence = 2
		elif is_pistol:
			cadence = 4
		if is_friendly:
			_friendly_shot_counter += 1
			emit_tracer = (_friendly_shot_counter % cadence) == 1
		else:
			_enemy_shot_counter += 1
			emit_tracer = (_enemy_shot_counter % cadence) == 1

	if emit_tracer:
		spawn_tracer(muzzle_pos, dir, is_friendly, wid_lower, true)
	else:
		# Non-tracer rounds still produce crisp muzzle flash + rising cordite gunsmoke wisp
		spawn_muzzle_flash(muzzle_pos, dir, flash_scale)


func _on_bullet_impact(world_pos: Vector3, normal: Vector3, surface_material: int, is_explosive: bool) -> void:
	spawn_impact(world_pos, normal, surface_material, is_explosive)


func _on_explosion_occurred(world_pos: Vector3, radius: float, intensity: float, damage_type: int) -> void:
	spawn_explosion(world_pos, radius, intensity, damage_type)


func _on_smoke_cloud_spawned(world_pos: Vector3, radius: float, duration: float) -> void:
	spawn_smoke_screen(world_pos, radius, duration)


func _on_destructible_breached(_prop_id: String, prop_type: String, world_pos: Vector3) -> void:
	var mat: int = _infer_material_from_prop_type(prop_type)
	var burst_origin: Vector3 = world_pos + Vector3(0.0, 0.85, 0.0)
	spawn_debris_burst(burst_origin, mat, 12, 8.8, Vector3.UP)

	# Lingering volumetric masonry/timber rubble dust cloud (density-scaled Fresnel billows)
	var dust_color: Color = _surface_dust_color(mat)
	var dust_puffs: int = _scaled_vfx_count(4, 1)
	for i in range(dust_puffs):
		var offset: Vector3 = Vector3(randf_range(-1.1, 1.1), randf_range(0.2, 1.2), randf_range(-1.1, 1.1))
		_spawn_custom_puff(
			burst_origin + offset,
			Vector3(randf_range(-0.6, 0.6), randf_range(0.65, 1.35), randf_range(-0.6, 0.6)),
			dust_color,
			0.0,
			Color(1.0, 0.5, 0.15),
			randf_range(0.85, 1.25),
			randf_range(2.6, 3.8),
			randf_range(0.64, 0.80),
			randf_range(2.2, 3.1),
			1.0
		)


# --- Public Deterministic VFX API ---

func spawn_tracer(
	origin: Vector3,
	direction: Vector3,
	is_friendly: bool = true,
	weapon_id: String = "akm",
	spawn_muzzle_flash_vfx: bool = true
) -> void:
	_ensure_pools()
	var dir: Vector3 = direction.normalized()
	if dir.length_squared() < 0.0001:
		dir = Vector3.FORWARD

	var wid_lower: String = weapon_id.to_lower()
	var slot: TracerSlot = _tracers[_tracer_cursor]
	_tracer_cursor = (_tracer_cursor + 1) % MAX_TRACERS

	var is_rocket: bool = wid_lower.contains("b41") or wid_lower.contains("rpg") or wid_lower.contains("cannon") or wid_lower.contains("m79")
	var is_heavy: bool = is_rocket or wid_lower.contains("rpd") or wid_lower.contains("dshk")
	var is_pistol: bool = wid_lower.contains("k54") or wid_lower.contains("pistol")

	var speed: float = 212.0 if is_friendly else 192.0
	var length_z: float = 1.65
	var thick: float = 0.82
	var max_age: float = 0.22
	if is_rocket:
		speed = 78.0
		length_z = 2.15
		thick = 1.35
		max_age = 0.55
		slot.mesh.material_override = _mat_tracer_rocket
	else:
		slot.mesh.material_override = _mat_tracer_vn if is_friendly else _mat_tracer_kr
		if is_heavy:
			speed = 205.0
			length_z = 2.15
			thick = 1.00
			max_age = 0.26
		elif is_pistol:
			speed = 155.0
			length_z = 1.05
			thick = 0.65
			max_age = 0.16

	var orient: Basis = _safe_basis_looking_at(dir)
	slot.active = true
	slot.age = 0.0
	slot.max_age = max_age
	slot.pos = origin + dir * 0.42
	slot.vel = dir * speed
	slot.basis_orient = orient
	slot.base_scale = Vector3(thick, thick, length_z)

	_set_world_xform(slot.mesh, Transform3D(orient.scaled(slot.base_scale), slot.pos))
	slot.mesh.visible = true

	if spawn_muzzle_flash_vfx:
		spawn_muzzle_flash(origin, dir, _weapon_flash_scale(wid_lower))


func spawn_bullet_streak(
	from_pos: Vector3,
	to_pos: Vector3,
	is_friendly: bool = true,
	is_heavy: bool = false
) -> void:
	_ensure_pools()
	var delta_vec: Vector3 = to_pos - from_pos
	var dist: float = delta_vec.length()
	if dist < 0.25:
		return

	var dir: Vector3 = delta_vec / dist
	var slot: TracerSlot = _tracers[_tracer_cursor]
	_tracer_cursor = (_tracer_cursor + 1) % MAX_TRACERS

	var speed: float = 215.0 if not is_heavy else 198.0
	var length_z: float = minf(dist * 0.45, 2.05 if is_heavy else 1.50)
	var thick: float = 0.96 if is_heavy else 0.78
	var travel_time: float = clampf(dist / speed, 0.04, 0.24)

	var orient: Basis = _safe_basis_looking_at(dir)
	slot.mesh.material_override = _mat_tracer_vn if is_friendly else _mat_tracer_kr
	slot.active = true
	slot.age = 0.0
	slot.max_age = travel_time
	slot.pos = from_pos + dir * minf(0.35, dist * 0.2)
	slot.vel = dir * speed
	slot.basis_orient = orient
	slot.base_scale = Vector3(thick, thick, maxf(length_z, 0.45))

	_set_world_xform(slot.mesh, Transform3D(orient.scaled(slot.base_scale), slot.pos))
	slot.mesh.visible = true


func spawn_muzzle_flash(origin: Vector3, dir: Vector3, scale_mult: float = 1.0) -> void:
	_ensure_pools()
	var fwd: Vector3 = dir.normalized()
	if fwd.length_squared() < 0.0001:
		fwd = Vector3.FORWARD

	var slot: MuzzleFlashSlot = _muzzle_flashes[_muzzle_cursor]
	_muzzle_cursor = (_muzzle_cursor + 1) % MAX_MUZZLE_FLASHES

	var orient: Basis = _safe_basis_looking_at(fwd)
	orient = orient.rotated(fwd, randf() * TAU)
	slot.active = true
	slot.age = 0.0
	slot.max_age = randf_range(0.036, 0.054)
	slot.pos = origin
	slot.orient = orient
	slot.base_scale = scale_mult * randf_range(0.84, 1.14)
	_set_world_xform(slot.mesh, Transform3D(orient.scaled(Vector3(slot.base_scale, slot.base_scale, slot.base_scale)), origin))
	slot.mesh.visible = true

	# Warm translucent cordite gunsmoke wisp drifting gently upward from muzzle (0.35s - 0.60s)
	if _vfx_density_scale >= 0.60 or (_muzzle_cursor % 2) == 0:
		var wisp_pos: Vector3 = origin + fwd * 0.14
		var wisp_vel: Vector3 = fwd * randf_range(0.55, 1.15) + Vector3(
			randf_range(-0.18, 0.18),
			randf_range(0.50, 0.90),
			randf_range(-0.18, 0.18)
		)
		var wisp_scale: float = clampf(scale_mult, 0.55, 1.6)
		_spawn_wisp(
			wisp_pos,
			wisp_vel,
			Color(0.68, 0.66, 0.62, 0.34),
			0.09 * wisp_scale,
			0.38 * wisp_scale,
			randf_range(0.35, 0.60),
			0.85,
			2.6
		)


func spawn_backblast(rear_pos: Vector3, rear_dir: Vector3) -> void:
	_ensure_pools()
	var bdir: Vector3 = rear_dir.normalized()
	if bdir.length_squared() < 0.0001:
		bdir = Vector3.BACK

	# Violent directional fiery flash erupting out the rear venturi of B41 RPG-7
	var slot: MuzzleFlashSlot = _muzzle_flashes[_muzzle_cursor]
	_muzzle_cursor = (_muzzle_cursor + 1) % MAX_MUZZLE_FLASHES
	var orient: Basis = _safe_basis_looking_at(bdir).rotated(bdir, randf() * TAU)
	slot.active = true
	slot.age = 0.0
	slot.max_age = 0.088
	slot.pos = rear_pos
	slot.orient = orient
	slot.base_scale = 2.15
	_set_world_xform(slot.mesh, Transform3D(orient.scaled(Vector3(2.15, 2.15, 2.55)), rear_pos))
	slot.mesh.visible = true

	# Fiery incandescent propellant blast cone
	_spawn_custom_puff(
		rear_pos + bdir * 0.25,
		bdir * 6.8 + Vector3(0.0, 0.4, 0.0),
		Color(0.28, 0.24, 0.20, 1.0),
		4.6,
		Color(1.0, 0.54, 0.14, 1.0),
		0.30,
		1.35,
		0.88,
		0.26,
		1.0
	)

	# Dense grey-brown dust and rocket exhaust cloud billowing rearward
	_spawn_custom_puff(
		rear_pos + bdir * 0.55,
		bdir * 4.8 + Vector3(0.0, 0.55, 0.0),
		Color(0.36, 0.31, 0.26, 1.0),
		0.45,
		Color(1.0, 0.42, 0.10, 1.0),
		0.38,
		2.05,
		0.82,
		1.25,
		1.0
	)
	if _vfx_density_scale >= 0.60:
		_spawn_custom_puff(
			rear_pos + bdir * 1.25,
			bdir * 3.4 + Vector3(0.0, 0.85, 0.0),
			Color(0.44, 0.36, 0.28, 1.0),
			0.0,
			Color(1.0, 0.4, 0.1),
			0.46,
			2.35,
			0.72,
			1.65,
			1.0
		)

	# Fanning cone of high-velocity grey-brown dust wisps in pooled CorditeWispPool
	var basis_cone: Basis = _safe_basis_for_surface_normal(bdir, 0.0)
	var backblast_wisps: int = _scaled_vfx_count(6, 2)
	for i in range(backblast_wisps):
		var ang: float = (float(i) / float(maxi(backblast_wisps, 1))) * TAU + randf_range(-0.35, 0.35)
		var cone_r: float = randf_range(0.18, 0.48)
		var cone_dir: Vector3 = (bdir + basis_cone.x * (cos(ang) * cone_r) + basis_cone.y * (sin(ang) * cone_r)).normalized()
		var speed: float = randf_range(4.6, 9.2)
		var shade: float = randf_range(0.34, 0.52)
		_spawn_wisp(
			rear_pos + bdir * randf_range(0.15, 0.70),
			cone_dir * speed,
			Color(shade, shade * 0.90, shade * 0.78, 0.68),
			randf_range(0.26, 0.42),
			randf_range(1.25, 1.95),
			randf_range(0.65, 1.25),
			0.55,
			3.8
		)

	# Hot unburned propellant sparks shooting out the rear cone
	_spawn_spark_burst(rear_pos + bdir * 0.15, bdir, 6, 13.5, Color(1.0, 0.68, 0.24, 1.0), Color(1.0, 0.90, 0.55, 1.0))


func spawn_shell_casing(origin: Vector3, eject_dir: Vector3, weapon_id: String = "akm") -> void:
	_ensure_pools()
	var dir: Vector3 = eject_dir.normalized()
	if dir.length_squared() < 0.0001:
		dir = Vector3(0.85, 0.45, 0.15).normalized()

	var wid_lower: String = weapon_id.to_lower()
	var idx: int = _shell_cursor
	_shell_cursor = (_shell_cursor + 1) % MAX_SHELLS

	var slot: ShellSlot = _shell_slots[idx]
	slot.active = true
	slot.age = 0.0
	slot.max_age = SHELL_LIFETIME
	slot.bounce_count = 0
	slot.settled = false
	slot.pos = _world_to_local_pos(origin)

	var is_pistol: bool = wid_lower.contains("k54") or wid_lower.contains("pistol")
	var is_heavy: bool = wid_lower.contains("rpd") or wid_lower.contains("dshk")

	var speed: float = randf_range(2.5, 3.6)
	if is_pistol:
		speed = randf_range(1.8, 2.7)
		slot.scale_vec = Vector3(0.85, 0.66, 0.85)
		slot.color = Color(0.98, 0.82, 0.40, 1.0)
	elif is_heavy:
		speed = randf_range(3.0, 4.3)
		slot.scale_vec = Vector3(1.18, 1.28, 1.18)
		slot.color = Color(0.90, 0.68, 0.30, 1.0)
	else:
		slot.scale_vec = Vector3(1.0, 1.0, 1.0)
		slot.color = Color(0.92, 0.72, 0.34, 1.0)

	var jitter: Vector3 = Vector3(randf_range(-0.22, 0.22), randf_range(0.18, 0.48), randf_range(-0.22, 0.22))
	slot.vel = (dir + jitter).normalized() * speed
	slot.rot = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
	slot.ang_vel = Vector3(randf_range(-20.0, 20.0), randf_range(-14.0, 14.0), randf_range(-20.0, 20.0))
	slot.ground_y = maxf(slot.pos.y - 1.38, 0.012) if slot.pos.y > 0.28 else (slot.pos.y - 0.10)

	if _shell_multimesh != null:
		var b: Basis = Basis.from_euler(slot.rot).scaled(slot.scale_vec)
		_shell_multimesh.set_instance_transform(idx, Transform3D(b, slot.pos))
		_shell_multimesh.set_instance_color(idx, slot.color)
	if is_instance_valid(_shell_multimesh_node):
		_shell_multimesh_node.visible = true


func spawn_impact(
	world_pos: Vector3,
	normal: Vector3,
	surface_material: int = GameConstants.SurfaceMaterial.DIRT,
	is_explosive: bool = false
) -> void:
	_ensure_pools()
	var n: Vector3 = normal.normalized()
	if n.length_squared() < 0.0001:
		n = Vector3.UP

	var boost: float = 1.55 if is_explosive else 1.0
	var puff_pos: Vector3 = world_pos + n * 0.07

	match surface_material:
		GameConstants.SurfaceMaterial.DIRT:
			# Rich Tay Ninh red-laterite dirt clods + lingering ochre dust plume + dark earth pockmark decal
			_spawn_custom_puff(
				puff_pos,
				n * randf_range(1.6, 2.8) + Vector3(0.0, 0.95, 0.0),
				Color(0.42, 0.20, 0.11, 1.0),
				0.0,
				Color(1.0, 0.5, 0.15),
				0.17 * boost,
				0.96 * boost,
				0.80,
				0.88,
				1.18
			)
			for _w in range(_scaled_vfx_count(2, 1)):
				_spawn_wisp(
					puff_pos + Vector3(randf_range(-0.08, 0.08), 0.06, randf_range(-0.08, 0.08)),
					n * randf_range(0.9, 1.8) + Vector3(randf_range(-0.45, 0.45), randf_range(0.55, 1.15), randf_range(-0.45, 0.45)),
					Color(0.52, 0.29, 0.16, 0.54),
					0.16 * boost,
					0.72 * boost,
					randf_range(0.75, 1.15),
					0.35,
					2.1
				)
			spawn_debris_burst(puff_pos, GameConstants.SurfaceMaterial.DIRT, 5, 5.2 * boost, n)
			_spawn_bullet_decal(world_pos, n, surface_material, is_explosive)

		GameConstants.SurfaceMaterial.WOOD:
			# Warm brown bark splinters + tan sawdust puff + dark wood gouge decal
			_spawn_custom_puff(
				puff_pos,
				n * randf_range(1.2, 2.2) + Vector3(0.0, 0.45, 0.0),
				Color(0.54, 0.39, 0.23, 1.0),
				0.0,
				Color(1.0, 0.6, 0.2),
				0.13 * boost,
				0.68 * boost,
				0.74,
				0.66,
				1.0
			)
			for _w in range(_scaled_vfx_count(2, 1)):
				_spawn_wisp(
					puff_pos,
					n * randf_range(1.1, 2.2) + Vector3(randf_range(-0.5, 0.5), randf_range(0.2, 0.6), randf_range(-0.5, 0.5)),
					Color(0.62, 0.47, 0.29, 0.50),
					0.12 * boost,
					0.54 * boost,
					randf_range(0.45, 0.78),
					-0.45,
					2.8
				)
			spawn_debris_burst(puff_pos, GameConstants.SurfaceMaterial.WOOD, 6, 5.8 * boost, n)
			_spawn_bullet_decal(world_pos, n, surface_material, is_explosive)

		GameConstants.SurfaceMaterial.BRICK:
			# Terracotta masonry chunks + dense plaster/mortar dust puff + chipped brick decal
			_spawn_custom_puff(
				puff_pos,
				n * randf_range(1.5, 2.6) + Vector3(0.0, 0.70, 0.0),
				Color(0.58, 0.36, 0.26, 1.0),
				0.0,
				Color(1.0, 0.5, 0.18),
				0.18 * boost,
				0.98 * boost,
				0.84,
				0.90,
				1.0
			)
			for _w in range(_scaled_vfx_count(2, 1)):
				_spawn_wisp(
					puff_pos,
					n * randf_range(1.0, 2.0) + Vector3(randf_range(-0.5, 0.5), randf_range(0.35, 0.85), randf_range(-0.5, 0.5)),
					Color(0.74, 0.66, 0.58, 0.56),
					0.16 * boost,
					0.74 * boost,
					randf_range(0.70, 1.10),
					0.20,
					2.3
				)
			spawn_debris_burst(puff_pos, GameConstants.SurfaceMaterial.BRICK, 6, 6.2 * boost, n)
			_spawn_bullet_decal(world_pos, n, surface_material, is_explosive)

		GameConstants.SurfaceMaterial.SANDBAG:
			# Burst of beige burlap fibers + fine sand stream + torn cloth hole decal
			_spawn_custom_puff(
				puff_pos,
				n * randf_range(1.3, 2.2) + Vector3(0.0, 0.45, 0.0),
				Color(0.62, 0.52, 0.36, 1.0),
				0.0,
				Color(1.0, 0.6, 0.2),
				0.16 * boost,
				0.88 * boost,
				0.80,
				0.82,
				1.0
			)
			# Fine pouring sand stream wisps drifting outward and settling downward
			for _w in range(_scaled_vfx_count(3, 1)):
				_spawn_wisp(
					puff_pos,
					n * randf_range(0.8, 1.8) + Vector3(randf_range(-0.35, 0.35), randf_range(-0.25, 0.35), randf_range(-0.35, 0.35)),
					Color(0.72, 0.62, 0.44, 0.55),
					0.11 * boost,
					0.46 * boost,
					randf_range(0.55, 0.92),
					-2.6,
					1.6
				)
			spawn_debris_burst(puff_pos, GameConstants.SurfaceMaterial.SANDBAG, 5, 4.6 * boost, n)
			_spawn_bullet_decal(world_pos, n, surface_material, is_explosive)

		GameConstants.SurfaceMaterial.METAL:
			# High-velocity incandescent orange-white spark spray + metallic flash + dark scorched dent decal
			_spawn_custom_puff(
				puff_pos,
				n * randf_range(0.9, 1.6),
				Color(0.24, 0.22, 0.20, 1.0),
				3.8,
				Color(1.0, 0.84, 0.44, 1.0),
				0.045 * boost,
				0.17 * boost,
				0.86,
				0.09,
				1.0
			)
			if _vfx_density_scale >= 0.60 or is_explosive:
				_spawn_wisp(
					puff_pos,
					n * randf_range(0.8, 1.5) + Vector3(0.0, 0.45, 0.0),
					Color(0.28, 0.28, 0.30, 0.42),
					0.09 * boost,
					0.38 * boost,
					0.42,
					0.60,
					2.5
				)
			_spawn_spark_burst(
				puff_pos,
				n,
				10 if not is_explosive else 14,
				14.5 * boost,
				Color(1.0, 0.72, 0.24, 1.0),
				Color(1.0, 0.97, 0.84, 1.0)
			)
			_spawn_bullet_decal(world_pos, n, surface_material, is_explosive)

		GameConstants.SurfaceMaterial.FLESH:
			# Subtle realistic crimson mist puff (no decal)
			_spawn_custom_puff(
				puff_pos,
				n * randf_range(0.85, 1.5) + Vector3(0.0, 0.18, 0.0),
				Color(0.28, 0.03, 0.03, 1.0),
				0.0,
				Color(0.4, 0.04, 0.04),
				0.10 * boost,
				0.46 * boost,
				0.72,
				0.40,
				1.0
			)
			if _vfx_density_scale >= 0.60 or is_explosive:
				_spawn_wisp(
					puff_pos,
					n * randf_range(0.6, 1.2) + Vector3(0.0, 0.15, 0.0),
					Color(0.34, 0.04, 0.04, 0.42),
					0.10 * boost,
					0.38 * boost,
					0.36,
					-0.8,
					3.0
				)

		GameConstants.SurfaceMaterial.WATER:
			# Tall white-cyan vertical water splash column + expanding spray mist (no decal)
			_spawn_custom_puff(
				puff_pos,
				Vector3(n.x * 0.45, randf_range(3.2, 4.6) * boost, n.z * 0.45),
				Color(0.78, 0.90, 0.92, 1.0),
				0.0,
				Color(0.9, 0.96, 0.98),
				0.15 * boost,
				0.88 * boost,
				0.78,
				0.72,
				2.45
			)
			for _w in range(_scaled_vfx_count(3, 1)):
				_spawn_wisp(
					puff_pos + Vector3(randf_range(-0.12, 0.12), 0.10, randf_range(-0.12, 0.12)),
					Vector3(randf_range(-1.2, 1.2), randf_range(1.6, 3.2), randf_range(-1.2, 1.2)) * boost,
					Color(0.82, 0.93, 0.96, 0.56),
					0.16 * boost,
					0.74 * boost,
					randf_range(0.52, 0.86),
					-4.8,
					1.8
				)
			spawn_debris_burst(puff_pos, GameConstants.SurfaceMaterial.WATER, 4, 5.4 * boost, Vector3.UP)

		GameConstants.SurfaceMaterial.ROCK:
			# Bright white-gold ricochet sparks + pale limestone dust cloud + dark stone chips + chipped stone crater decal
			_spawn_custom_puff(
				puff_pos,
				n * randf_range(1.4, 2.3) + Vector3(0.0, 0.55, 0.0),
				Color(0.72, 0.70, 0.65, 1.0),
				0.0,
				Color(1.0, 0.92, 0.68),
				0.16 * boost,
				0.90 * boost,
				0.78,
				0.84,
				1.0
			)
			for _w in range(_scaled_vfx_count(2, 1)):
				_spawn_wisp(
					puff_pos,
					n * randf_range(1.0, 2.0) + Vector3(randf_range(-0.45, 0.45), randf_range(0.35, 0.80), randf_range(-0.45, 0.45)),
					Color(0.78, 0.76, 0.71, 0.52),
					0.15 * boost,
					0.68 * boost,
					randf_range(0.65, 1.05),
					0.25,
					2.2
				)
			_spawn_spark_burst(
				puff_pos,
				n,
				7 if not is_explosive else 11,
				14.2 * boost,
				Color(1.0, 0.94, 0.68, 1.0),
				Color(1.0, 0.99, 0.90, 1.0)
			)
			spawn_debris_burst(puff_pos, GameConstants.SurfaceMaterial.ROCK, 5, 6.4 * boost, n)
			_spawn_bullet_decal(world_pos, n, surface_material, is_explosive)

		GameConstants.SurfaceMaterial.FOLIAGE:
			# Burst of 6-10 fluttering green torn leaf shreds tumbling downward with gentle gravity & air drag (no decal)
			var leaf_count: int = randi_range(6, 10)
			if is_explosive:
				leaf_count = 12
			spawn_debris_burst(puff_pos, GameConstants.SurfaceMaterial.FOLIAGE, leaf_count, 3.6 * boost, n)
			if _vfx_density_scale >= 0.60 or is_explosive:
				_spawn_wisp(
					puff_pos,
					n * randf_range(0.7, 1.3) + Vector3(0.0, 0.35, 0.0),
					Color(0.34, 0.46, 0.24, 0.36),
					0.12 * boost,
					0.48 * boost,
					0.55,
					0.15,
					2.8
				)

		_:
			_spawn_custom_puff(
				puff_pos,
				n * 1.8 + Vector3(0.0, 0.7, 0.0),
				Color(0.36, 0.20, 0.12, 1.0),
				0.0,
				Color(1.0, 0.5, 0.15),
				0.15 * boost,
				0.80 * boost,
				0.74,
				0.66,
				1.0
			)


func spawn_explosion(
	world_pos: Vector3,
	radius: float = 6.0,
	intensity: float = 1.0,
	damage_type: int = GameConstants.DamageType.EXPLOSIVE
) -> void:
	_ensure_pools()
	var slot: ExplosionSlot = _explosions[_explosion_cursor]
	_explosion_cursor = (_explosion_cursor + 1) % MAX_EXPLOSIONS

	var clamped_radius: float = clampf(radius, 2.0, 18.0)
	var clamped_intensity: float = clampf(intensity, 0.35, 2.5)
	if damage_type == GameConstants.DamageType.ARTILLERY:
		clamped_intensity = maxf(clamped_intensity, 1.35)

	slot.active = true
	slot.age = 0.0
	slot.max_age = clampf(2.8 + clamped_intensity * 0.85, 2.6, 4.4)
	slot.scorch_active = true
	slot.scorch_age = 0.0
	slot.scorch_max_age = 14.0
	slot.origin = world_pos
	slot.radius = clamped_radius
	slot.intensity = clamped_intensity
	slot.peak_light_energy = 10.5 * clamped_intensity

	# Stage 1: Blinding Hot-White-to-Orange Detonation Core -> Cooling into Dense Soot-Black Cloud
	slot.fireball_mat.set_shader_parameter("smoke_color", Color(0.042, 0.038, 0.036, 1.0))
	slot.fireball_mat.set_shader_parameter("emission_color", Color(1.0, 0.94, 0.76, 1.0))
	slot.fireball_mat.set_shader_parameter("emission_strength", 5.8 * clamped_intensity)
	slot.fireball_mat.set_shader_parameter("opacity", 0.94)
	slot.fireball_mat.set_shader_parameter("billow_speed", 1.65)
	slot.fireball_mat.set_shader_parameter("edge_softness", 1.95)
	slot.fireball_mat.set_shader_parameter("noise_scale", 3.2)
	slot.fireball_mat.set_shader_parameter("displace_amount", 0.34)
	_set_world_pos(slot.fireball_mesh, world_pos + Vector3(0.0, 0.45, 0.0))
	slot.fireball_mesh.scale = Vector3(0.5, 0.5, 0.5)
	slot.fireball_mesh.visible = true

	# Stage 2: Rising Turbulent Soot-Black Billowing Smoke Columns (high contrast vs bright HDRI skies)
	var soot_shades: Array[Color] = [
		Color(0.040, 0.036, 0.034, 1.0),
		Color(0.062, 0.056, 0.052, 1.0),
		Color(0.088, 0.080, 0.075, 1.0),
	]
	var active_col_count: int = _scaled_vfx_count(slot.column_meshes.size(), 2)
	for j in range(slot.column_meshes.size()):
		var ang: float = float(j) * 2.094 + randf_range(-0.4, 0.4)
		var lateral: float = clamped_radius * randf_range(0.08, 0.22)
		slot.column_offsets[j] = Vector3(cos(ang) * lateral, 0.35 + float(j) * 0.42, sin(ang) * lateral)
		slot.column_rise_speeds[j] = randf_range(2.5, 3.9) * (0.85 + 0.35 * float(j))
		slot.column_delays[j] = (0.08 + 0.08 * float(j)) if j < active_col_count else 999.0

		var c_mat: ShaderMaterial = slot.column_mats[j]
		c_mat.set_shader_parameter("smoke_color", soot_shades[mini(j, soot_shades.size() - 1)])
		c_mat.set_shader_parameter("emission_color", Color(1.0, 0.30, 0.05, 1.0))
		var init_em: float = 0.85 * clamped_intensity if j == 0 else (0.25 * clamped_intensity if j == 1 else 0.0)
		c_mat.set_shader_parameter("emission_strength", init_em)
		c_mat.set_shader_parameter("opacity", 0.0)
		c_mat.set_shader_parameter("billow_speed", 1.05)
		c_mat.set_shader_parameter("edge_softness", 1.85)
		c_mat.set_shader_parameter("noise_scale", 3.0)
		c_mat.set_shader_parameter("displace_amount", 0.32)

		var c_mi: MeshInstance3D = slot.column_meshes[j]
		_set_world_pos(c_mi, world_pos + slot.column_offsets[j])
		c_mi.scale = Vector3(0.3, 0.3, 0.3)
		c_mi.visible = j < active_col_count

	# Stage 3: OmniLight3D Blast Flash (non-shadowing, respects MAX_ACTIVE_BLAST_LIGHTS mobile cap)
	var active_lights: int = 0
	for other in _explosions:
		if other != slot and other.has_light:
			active_lights += 1
	slot.has_light = active_lights < MAX_ACTIVE_BLAST_LIGHTS
	if slot.has_light:
		_set_world_pos(slot.flash_light, world_pos + Vector3(0.0, 1.2, 0.0))
		slot.flash_light.omni_range = clampf(clamped_radius * 3.8, 12.0, 34.0)
		slot.flash_light.light_energy = slot.peak_light_energy
		slot.flash_light.visible = true
	else:
		slot.flash_light.visible = false

	# Stage 4: Ground Charred Scorch Mark
	var scorch_rad: float = clampf(clamped_radius * 0.42, 1.1, 4.8)
	_set_world_pos(slot.scorch_mesh, world_pos + Vector3(0.0, 0.035, 0.0))
	slot.scorch_mesh.scale = Vector3(scorch_rad, 1.0, scorch_rad)
	slot.scorch_mesh.visible = true

	# Stage 5: Flying Spinning Earth & Shrapnel Debris Chunks + Hot Shrapnel Sparks
	var debris_count: int = clampi(int(round(8.0 * clamped_intensity)), 6, 14)
	spawn_debris_burst(world_pos + Vector3(0.0, 0.35, 0.0), GameConstants.SurfaceMaterial.DIRT, debris_count, 9.8 * clamped_intensity, Vector3.UP)
	_spawn_spark_burst(
		world_pos + Vector3(0.0, 0.45, 0.0),
		Vector3.UP,
		clampi(int(round(7.0 * clamped_intensity)), 6, 12),
		15.0 * clamped_intensity,
		Color(1.0, 0.64, 0.20, 1.0),
		Color(1.0, 0.94, 0.66, 1.0)
	)


func spawn_smoke_screen(world_pos: Vector3, radius: float = 6.5, duration: float = 14.0) -> void:
	_ensure_pools()
	var slot: SmokeScreenSlot = _smoke_screens[_smoke_cursor]
	_smoke_cursor = (_smoke_cursor + 1) % MAX_SMOKE_SCREENS

	var clamped_rad: float = clampf(radius, 2.5, 16.0)
	slot.active = true
	slot.age = 0.0
	slot.duration = maxf(duration, 4.5)
	slot.origin = world_pos
	slot.radius = clamped_rad

	# Arrange 7 overlapping soft Fresnel volumetric billows organically (1 crown + 6 surrounding lobes)
	var base_angle: float = randf() * TAU
	for j in range(SMOKE_PUFFS_PER_SCREEN):
		var offset: Vector3 = Vector3.ZERO
		var puff_scale: float = clamped_rad * 1.05
		if j == 0:
			offset = Vector3(0.0, clamped_rad * 0.38, 0.0)
			puff_scale = clamped_rad * 1.12
		else:
			var ang: float = base_angle + float(j - 1) * (TAU / 6.0) + randf_range(-0.22, 0.22)
			var dist: float = clamped_rad * randf_range(0.36, 0.56)
			var h: float = clamped_rad * randf_range(0.20, 0.36)
			offset = Vector3(cos(ang) * dist, h, sin(ang) * dist)
			puff_scale = clamped_rad * randf_range(0.84, 1.06)

		slot.puff_offsets[j] = offset
		slot.puff_scales[j] = puff_scale
		slot.puff_rot_speeds[j] = randf_range(0.18, 0.42) * (1.0 if (j % 2 == 0) else -1.0)

		var shade: float = randf_range(0.62, 0.74)
		var s_mat: ShaderMaterial = slot.puff_mats[j]
		s_mat.set_shader_parameter("smoke_color", Color(shade, shade * 1.01, shade * 0.96, 1.0))
		s_mat.set_shader_parameter("emission_strength", 0.0)
		s_mat.set_shader_parameter("opacity", 0.0)
		s_mat.set_shader_parameter("billow_speed", randf_range(0.45, 0.72))

		var mi: MeshInstance3D = slot.puff_meshes[j]
		_set_world_pos(mi, world_pos + offset * 0.25)
		mi.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		mi.scale = Vector3(0.25, 0.25, 0.25)
		mi.visible = true


func spawn_debris_burst(
	world_pos: Vector3,
	surface_material: int = GameConstants.SurfaceMaterial.DIRT,
	count: int = 8,
	force: float = 7.5,
	normal_bias: Vector3 = Vector3.UP
) -> void:
	_ensure_pools()
	var n: Vector3 = normal_bias.normalized()
	if n.length_squared() < 0.0001:
		n = Vector3.UP

	var spawn_count: int = clampi(_scaled_vfx_count(count, 1), 1, MAX_DEBRIS)
	var base_col: Color = _surface_debris_color(surface_material)
	var is_splinter: bool = surface_material == GameConstants.SurfaceMaterial.WOOD
	var is_fiber: bool = surface_material == GameConstants.SurfaceMaterial.SANDBAG
	var is_leaf: bool = surface_material == GameConstants.SurfaceMaterial.FOLIAGE
	var is_water: bool = surface_material == GameConstants.SurfaceMaterial.WATER
	var local_origin: Vector3 = _world_to_local_pos(world_pos)

	for _i in range(spawn_count):
		var slot: DebrisSlot = _debris_slots[_debris_cursor]
		_debris_cursor = (_debris_cursor + 1) % MAX_DEBRIS

		var spread: Vector3 = Vector3(randf_range(-1.0, 1.0), randf_range(0.20, 1.15), randf_range(-1.0, 1.0)).normalized()
		var launch_dir: Vector3 = (n * 0.55 + spread * 0.85).normalized()
		var speed: float = force * randf_range(0.58, 1.28)

		slot.active = true
		slot.age = 0.0
		slot.is_leaf = is_leaf
		slot.bounced = false
		slot.pos = local_origin + Vector3(randf_range(-0.14, 0.14), randf_range(0.0, 0.18), randf_range(-0.14, 0.14))
		slot.vel = launch_dir * speed
		slot.rot = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		slot.ground_y = local_origin.y - 0.15

		if is_leaf:
			slot.max_age = randf_range(1.30, 2.15)
			slot.ang_vel = Vector3(randf_range(-5.5, 5.5), randf_range(-4.0, 4.0), randf_range(-6.5, 6.5))
			slot.flutter_phase = randf() * TAU
			slot.flutter_freq = randf_range(3.6, 6.2)
			slot.drag = 3.4
			slot.ground_y = local_origin.y - 1.45
			# Thin flat torn tropical leaf shred
			slot.scale_vec = Vector3(randf_range(0.50, 1.05), 0.07, randf_range(0.65, 1.35))
			var green_mix: float = randf()
			slot.color = Color(
				lerpf(0.16, 0.34, green_mix),
				lerpf(0.38, 0.56, green_mix),
				lerpf(0.11, 0.20, green_mix),
				1.0
			)
		elif is_splinter:
			slot.max_age = randf_range(0.85, 1.45)
			slot.ang_vel = Vector3(randf_range(-12.0, 12.0), randf_range(-12.0, 12.0), randf_range(-12.0, 12.0))
			slot.drag = 0.35
			slot.scale_vec = Vector3(randf_range(0.22, 0.42), randf_range(0.14, 0.30), randf_range(1.25, 2.35))
			var tint_w: float = randf_range(0.78, 1.24)
			slot.color = Color(clampf(base_col.r * tint_w, 0.0, 1.0), clampf(base_col.g * tint_w, 0.0, 1.0), clampf(base_col.b * tint_w, 0.0, 1.0), 1.0)
		elif is_fiber:
			slot.max_age = randf_range(0.75, 1.30)
			slot.ang_vel = Vector3(randf_range(-10.0, 10.0), randf_range(-8.0, 8.0), randf_range(-10.0, 10.0))
			slot.drag = 1.65
			# Flat thin tattered burlap fibers
			slot.scale_vec = Vector3(randf_range(0.30, 0.60), 0.09, randf_range(0.75, 1.45))
			var tint_f: float = randf_range(0.85, 1.15)
			slot.color = Color(clampf(base_col.r * tint_f, 0.0, 1.0), clampf(base_col.g * tint_f, 0.0, 1.0), clampf(base_col.b * tint_f, 0.0, 1.0), 1.0)
		elif is_water:
			slot.max_age = randf_range(0.45, 0.80)
			slot.ang_vel = Vector3(randf_range(-6.0, 6.0), randf_range(-6.0, 6.0), randf_range(-6.0, 6.0))
			slot.drag = 0.4
			var sw: float = randf_range(0.30, 0.65)
			slot.scale_vec = Vector3(sw, sw * 1.4, sw)
			slot.color = Color(0.80, 0.92, 0.96, 1.0)
		else:
			slot.max_age = randf_range(0.85, 1.60)
			slot.ang_vel = Vector3(randf_range(-11.0, 11.0), randf_range(-11.0, 11.0), randf_range(-11.0, 11.0))
			slot.drag = 0.2
			var s: float = randf_range(0.42, 1.05)
			slot.scale_vec = Vector3(s * randf_range(0.75, 1.25), s * randf_range(0.55, 1.10), s * randf_range(0.75, 1.25))
			var tint: float = randf_range(0.80, 1.20)
			slot.color = Color(clampf(base_col.r * tint, 0.0, 1.0), clampf(base_col.g * tint, 0.0, 1.0), clampf(base_col.b * tint, 0.0, 1.0), 1.0)

	if is_instance_valid(_debris_multimesh_node):
		_debris_multimesh_node.visible = true


func clear_vfx() -> void:
	clear_all_vfx()


func clear_all_vfx() -> void:
	if not _pools_ready:
		return

	for t in _tracers:
		t.active = false
		if is_instance_valid(t.mesh):
			t.mesh.visible = false

	for m in _muzzle_flashes:
		m.active = false
		if is_instance_valid(m.mesh):
			m.mesh.visible = false

	for imp in _impacts:
		imp.active = false
		if is_instance_valid(imp.mesh):
			imp.mesh.visible = false

	for ex in _explosions:
		ex.active = false
		ex.scorch_active = false
		ex.has_light = false
		if is_instance_valid(ex.fireball_mesh):
			ex.fireball_mesh.visible = false
		for cm in ex.column_meshes:
			if is_instance_valid(cm):
				cm.visible = false
		if is_instance_valid(ex.flash_light):
			ex.flash_light.visible = false
			ex.flash_light.light_energy = 0.0
		if is_instance_valid(ex.scorch_mesh):
			ex.scorch_mesh.visible = false

	for sm in _smoke_screens:
		sm.active = false
		for pm in sm.puff_meshes:
			if is_instance_valid(pm):
				pm.visible = false

	var hidden_xform: Transform3D = _hidden_xform()

	for i in range(_debris_slots.size()):
		_debris_slots[i].active = false
		if _debris_multimesh != null:
			_debris_multimesh.set_instance_transform(i, hidden_xform)
	if is_instance_valid(_debris_multimesh_node):
		_debris_multimesh_node.visible = false

	for i in range(_spark_slots.size()):
		_spark_slots[i].active = false
		if _spark_multimesh != null:
			_spark_multimesh.set_instance_transform(i, hidden_xform)
	if is_instance_valid(_spark_multimesh_node):
		_spark_multimesh_node.visible = false

	for i in range(_decal_slots.size()):
		_decal_slots[i].active = false
		if _decal_multimesh != null:
			_decal_multimesh.set_instance_transform(i, hidden_xform)
	if is_instance_valid(_decal_multimesh_node):
		_decal_multimesh_node.visible = false

	for i in range(_shell_slots.size()):
		_shell_slots[i].active = false
		if _shell_multimesh != null:
			_shell_multimesh.set_instance_transform(i, hidden_xform)
	if is_instance_valid(_shell_multimesh_node):
		_shell_multimesh_node.visible = false

	for i in range(_wisp_slots.size()):
		_wisp_slots[i].active = false
		if _wisp_multimesh != null:
			_wisp_multimesh.set_instance_transform(i, hidden_xform)
			_wisp_multimesh.set_instance_color(i, Color(0.68, 0.66, 0.62, 0.0))
	if is_instance_valid(_wisp_multimesh_node):
		_wisp_multimesh_node.visible = false

	_decal_cursor = 0
	_shell_cursor = 0
	_spark_cursor = 0
	_wisp_cursor = 0
	_friendly_shot_counter = 0
	_enemy_shot_counter = 0


func get_active_decal_count() -> int:
	var n_decals: int = 0
	for d in _decal_slots:
		if d.active:
			n_decals += 1
	return n_decals


func get_active_shell_count() -> int:
	var n_shells: int = 0
	for s in _shell_slots:
		if s.active:
			n_shells += 1
	return n_shells


func get_active_counts() -> Dictionary:
	var n_tracers: int = 0
	for t in _tracers:
		if t.active:
			n_tracers += 1
	var n_impacts: int = 0
	for imp in _impacts:
		if imp.active:
			n_impacts += 1
	var n_explosions: int = 0
	for ex in _explosions:
		if ex.active:
			n_explosions += 1
	var n_smokes: int = 0
	for sm in _smoke_screens:
		if sm.active:
			n_smokes += 1
	var n_debris: int = 0
	for d in _debris_slots:
		if d.active:
			n_debris += 1
	var n_sparks: int = 0
	for sp in _spark_slots:
		if sp.active:
			n_sparks += 1
	var n_wisps: int = 0
	for w in _wisp_slots:
		if w.active:
			n_wisps += 1
	return {
		"tracers": n_tracers,
		"impacts": n_impacts,
		"explosions": n_explosions,
		"smoke_screens": n_smokes,
		"debris": n_debris,
		"sparks": n_sparks,
		"decals": get_active_decal_count(),
		"shells": get_active_shell_count(),
		"wisps": n_wisps,
	}


# --- Frame Update Loop (Zero Per-Frame Heap Allocations) ---

func _process(delta: float) -> void:
	if not _pools_ready:
		return
	_update_tracers(delta)
	_update_muzzle_flashes(delta)
	_update_impacts(delta)
	_update_explosions(delta)
	_update_smoke_screens(delta)
	_update_debris(delta)
	_update_sparks(delta)
	_update_shells(delta)
	_update_wisps(delta)


func _update_tracers(delta: float) -> void:
	for slot in _tracers:
		if not slot.active:
			continue
		slot.age += delta
		if slot.age >= slot.max_age or not is_instance_valid(slot.mesh):
			slot.active = false
			if is_instance_valid(slot.mesh):
				slot.mesh.visible = false
			continue
		slot.pos += slot.vel * delta
		var life_t: float = slot.age / slot.max_age
		var fade_len: float = lerpf(1.0, 0.36, life_t)
		var fade_thick: float = lerpf(1.0, 0.58, life_t)
		var sc: Vector3 = Vector3(slot.base_scale.x * fade_thick, slot.base_scale.y * fade_thick, slot.base_scale.z * fade_len)
		_set_world_xform(slot.mesh, Transform3D(slot.basis_orient.scaled(sc), slot.pos))


func _update_muzzle_flashes(delta: float) -> void:
	for slot in _muzzle_flashes:
		if not slot.active:
			continue
		slot.age += delta
		if slot.age >= slot.max_age or not is_instance_valid(slot.mesh):
			slot.active = false
			if is_instance_valid(slot.mesh):
				slot.mesh.visible = false
			continue
		var t: float = slot.age / slot.max_age
		var s: float = slot.base_scale * (1.10 - t * 0.78)
		_set_world_xform(slot.mesh, Transform3D(slot.orient.scaled(Vector3(s, s, s)), slot.pos))


func _update_impacts(delta: float) -> void:
	for slot in _impacts:
		if not slot.active:
			continue
		slot.age += delta
		if slot.age >= slot.max_age or not is_instance_valid(slot.mesh):
			slot.active = false
			if is_instance_valid(slot.mesh):
				slot.mesh.visible = false
			continue

		var t: float = slot.age / slot.max_age
		var ease_out: float = 1.0 - (1.0 - t) * (1.0 - t)
		slot.vel *= maxf(0.0, 1.0 - delta * 2.8)
		slot.pos += slot.vel * delta

		var s: float = lerpf(slot.start_scale, slot.end_scale, ease_out)
		_set_world_pos(slot.mesh, slot.pos)
		slot.mesh.rotation.y += slot.spin_y * delta
		slot.mesh.scale = Vector3(s, s * slot.stretch_y, s)

		var alpha_curve: float = (1.0 - t) * (1.0 - t * 0.35)
		slot.mat.set_shader_parameter("opacity", slot.start_opacity * alpha_curve)
		if slot.start_emission > 0.001:
			var em_fade: float = pow(maxf(0.0, 1.0 - t * 1.55), 2.2)
			slot.mat.set_shader_parameter("emission_strength", slot.start_emission * em_fade)


func _update_explosions(delta: float) -> void:
	for slot in _explosions:
		if slot.active:
			slot.age += delta
			if slot.age >= slot.max_age:
				slot.active = false
				slot.has_light = false
				if is_instance_valid(slot.fireball_mesh):
					slot.fireball_mesh.visible = false
				if is_instance_valid(slot.flash_light):
					slot.flash_light.visible = false
				for cm in slot.column_meshes:
					if is_instance_valid(cm):
						cm.visible = false
			else:
				# Blast OmniLight3D decays sharply in 0.24s
				if slot.has_light and is_instance_valid(slot.flash_light):
					if slot.age < 0.24:
						var lt: float = 1.0 - (slot.age / 0.24)
						slot.flash_light.light_energy = slot.peak_light_energy * lt * lt
					else:
						slot.has_light = false
						slot.flash_light.light_energy = 0.0
						slot.flash_light.visible = false

				# Fireball core: blinding hot-white flash (0..0.18s) -> fiery orange -> dark soot cloud
				var fb_dur: float = minf(slot.max_age * 0.72, 2.2)
				var fb_t: float = clampf(slot.age / fb_dur, 0.0, 1.0)
				var fb_ease: float = 1.0 - pow(1.0 - fb_t, 3.0)
				var fb_scale: float = lerpf(0.65, slot.radius * 1.18, fb_ease)
				if is_instance_valid(slot.fireball_mesh):
					_set_world_pos(slot.fireball_mesh, slot.origin + Vector3(0.0, 0.45 + fb_ease * slot.radius * 0.35, 0.0))
					slot.fireball_mesh.scale = Vector3(fb_scale, fb_scale * 0.92, fb_scale)
					slot.fireball_mesh.rotation.y += delta * 0.65

				var cool_t: float = clampf(slot.age / 0.56, 0.0, 1.0)
				var em_val: float = 5.8 * slot.intensity * pow(1.0 - cool_t, 2.6)
				var em_col: Color
				if slot.age < 0.15:
					var flash_t: float = clampf(slot.age / 0.15, 0.0, 1.0)
					em_col = Color(1.0, 0.95, 0.78, 1.0).lerp(Color(1.0, 0.50, 0.10, 1.0), flash_t)
				else:
					var ember_t: float = clampf((slot.age - 0.15) / 0.41, 0.0, 1.0)
					em_col = Color(1.0, 0.50, 0.10, 1.0).lerp(Color(0.92, 0.20, 0.03, 1.0), ember_t)
				var fb_alpha: float = 0.94 * (1.0 - smoothstep(0.36, 1.0, fb_t))
				slot.fireball_mat.set_shader_parameter("emission_color", em_col)
				slot.fireball_mat.set_shader_parameter("emission_strength", em_val)
				slot.fireball_mat.set_shader_parameter("opacity", fb_alpha)
				if is_instance_valid(slot.fireball_mesh):
					slot.fireball_mesh.visible = fb_alpha > 0.01

				# Rising turbulent soot-black smoke columns (3 puffs)
				for j in range(slot.column_meshes.size()):
					var local_age: float = slot.age - slot.column_delays[j]
					var c_mi: MeshInstance3D = slot.column_meshes[j]
					if not is_instance_valid(c_mi):
						continue
					if local_age <= 0.0:
						c_mi.visible = false
						continue
					var c_dur: float = maxf(slot.max_age - slot.column_delays[j], 0.5)
					var ct: float = clampf(local_age / c_dur, 0.0, 1.0)
					var c_ease: float = 1.0 - (1.0 - ct) * (1.0 - ct)
					var rise: float = slot.column_rise_speeds[j] * local_age * (1.0 - ct * 0.36)
					_set_world_pos(c_mi, slot.origin + slot.column_offsets[j] * (1.0 + c_ease * 0.92) + Vector3(0.0, rise, 0.0))
					var cs: float = lerpf(slot.radius * 0.28, slot.radius * (0.98 + 0.24 * float(j)), c_ease)
					c_mi.scale = Vector3(cs, cs * 1.12, cs)
					c_mi.rotation.y += delta * (0.45 + 0.2 * float(j))

					var fade_in: float = clampf(local_age / 0.18, 0.0, 1.0)
					var fade_out: float = 1.0 - smoothstep(0.46, 1.0, ct)
					var c_mat: ShaderMaterial = slot.column_mats[j]
					c_mat.set_shader_parameter("opacity", 0.90 * fade_in * fade_out)
					var base_col_em: float = 0.85 * slot.intensity if j == 0 else (0.25 * slot.intensity if j == 1 else 0.0)
					var c_em: float = base_col_em * pow(maxf(0.0, 1.0 - local_age / 0.38), 2.2)
					c_mat.set_shader_parameter("emission_strength", c_em)
					c_mi.visible = (fade_in * fade_out) > 0.01

		# Independent persistent ground scorch mark fade-out
		if slot.scorch_active:
			slot.scorch_age += delta
			if slot.scorch_age >= slot.scorch_max_age:
				slot.scorch_active = false
				if is_instance_valid(slot.scorch_mesh):
					slot.scorch_mesh.visible = false
			elif slot.scorch_age > slot.scorch_max_age - 2.5 and is_instance_valid(slot.scorch_mesh):
				var shrink: float = clampf((slot.scorch_max_age - slot.scorch_age) / 2.5, 0.0, 1.0)
				var base_r: float = clampf(slot.radius * 0.42, 1.1, 4.8) * shrink
				slot.scorch_mesh.scale = Vector3(base_r, 1.0, base_r)


func _update_smoke_screens(delta: float) -> void:
	for slot in _smoke_screens:
		if not slot.active:
			continue
		slot.age += delta
		if slot.age >= slot.duration:
			slot.active = false
			for pm in slot.puff_meshes:
				if is_instance_valid(pm):
					pm.visible = false
			continue

		# Smooth 3-phase lifecycle: rapid bloom (1.45s) -> dense tactical screen -> graceful dissolve (2.2s)
		var expand_t: float = clampf(slot.age / 1.45, 0.0, 1.0)
		var expand_ease: float = 1.0 - pow(1.0 - expand_t, 3.0)
		var remaining: float = slot.duration - slot.age
		var dissolve_t: float = clampf(remaining / 2.2, 0.0, 1.0)
		var dissolve_lift: float = (1.0 - dissolve_t) * 1.45

		var alpha_val: float = 0.82 * clampf(slot.age / 0.85, 0.0, 1.0) * dissolve_t

		for j in range(SMOKE_PUFFS_PER_SCREEN):
			var mi: MeshInstance3D = slot.puff_meshes[j]
			if not is_instance_valid(mi):
				continue
			var s_mat: ShaderMaterial = slot.puff_mats[j]
			var breathe: float = 1.0 + 0.04 * sin(slot.age * 1.2 + float(j) * 1.3)
			var cur_scale: float = slot.puff_scales[j] * lerpf(0.22, 1.0, expand_ease) * breathe * (1.0 + (1.0 - dissolve_t) * 0.22)
			var spread_mult: float = lerpf(0.25, 1.0, expand_ease) + (1.0 - dissolve_t) * 0.18

			_set_world_pos(mi, slot.origin + slot.puff_offsets[j] * spread_mult + Vector3(0.0, dissolve_lift * (0.7 + 0.12 * float(j)), 0.0))
			mi.scale = Vector3(cur_scale, cur_scale * 0.88, cur_scale)
			mi.rotation.y += slot.puff_rot_speeds[j] * delta
			mi.rotation.x += slot.puff_rot_speeds[j] * 0.35 * delta
			s_mat.set_shader_parameter("opacity", alpha_val)


func _update_debris(delta: float) -> void:
	if _debris_multimesh == null or not is_instance_valid(_debris_multimesh_node):
		return
	if not _debris_multimesh_node.visible:
		return

	var any_active: bool = false
	var hidden_xform: Transform3D = _hidden_xform()

	for i in range(MAX_DEBRIS):
		var slot: DebrisSlot = _debris_slots[i]
		if not slot.active:
			continue
		slot.age += delta
		if slot.age >= slot.max_age:
			slot.active = false
			_debris_multimesh.set_instance_transform(i, hidden_xform)
			continue

		any_active = true
		if slot.is_leaf:
			# Gentle gravity + high air drag + side-to-side flutter for torn green foliage leaves
			slot.vel.y -= LEAF_GRAVITY * delta
			var drag_factor: float = maxf(0.0, 1.0 - slot.drag * delta)
			slot.vel.x *= drag_factor
			slot.vel.z *= drag_factor
			slot.vel.y = maxf(slot.vel.y, -1.25)
			var flutter_x: float = sin(slot.age * slot.flutter_freq + slot.flutter_phase) * 0.65
			var flutter_z: float = cos(slot.age * slot.flutter_freq * 0.82 + slot.flutter_phase) * 0.55
			slot.pos += (slot.vel + Vector3(flutter_x, 0.0, flutter_z)) * delta
			slot.rot += slot.ang_vel * delta
			if slot.pos.y < slot.ground_y:
				slot.pos.y = slot.ground_y
				slot.vel = Vector3.ZERO
				slot.ang_vel = Vector3.ZERO
		else:
			slot.vel.y -= GRAVITY * delta
			if slot.drag > 0.001:
				var df: float = maxf(0.0, 1.0 - slot.drag * delta)
				slot.vel.x *= df
				slot.vel.z *= df
			slot.pos += slot.vel * delta
			slot.rot += slot.ang_vel * delta

			# Single ground bounce for physical weight
			if slot.pos.y < slot.ground_y:
				slot.pos.y = slot.ground_y
				if not slot.bounced:
					slot.bounced = true
					slot.vel.y = absf(slot.vel.y) * 0.34
					slot.vel.x *= 0.55
					slot.vel.z *= 0.55
					slot.ang_vel *= 0.65
				else:
					slot.vel = Vector3.ZERO
					slot.ang_vel = Vector3.ZERO

		var life_ratio: float = slot.age / slot.max_age
		var shrink: float = 1.0 - smoothstep(0.68, 1.0, life_ratio)
		var b: Basis = Basis.from_euler(slot.rot).scaled(slot.scale_vec * shrink)
		_debris_multimesh.set_instance_transform(i, Transform3D(b, slot.pos))
		_debris_multimesh.set_instance_color(i, slot.color)

	if not any_active:
		_debris_multimesh_node.visible = false


func _update_sparks(delta: float) -> void:
	if _spark_multimesh == null or not is_instance_valid(_spark_multimesh_node):
		return
	if not _spark_multimesh_node.visible:
		return

	var any_active: bool = false
	var hidden_xform: Transform3D = _hidden_xform()

	for i in range(MAX_SPARKS):
		var slot: SparkSlot = _spark_slots[i]
		if not slot.active:
			continue
		slot.age += delta
		if slot.age >= slot.max_age:
			slot.active = false
			_spark_multimesh.set_instance_transform(i, hidden_xform)
			continue

		any_active = true
		slot.vel.y -= GRAVITY * 0.85 * delta
		slot.vel *= maxf(0.0, 1.0 - delta * 1.4)
		slot.pos += slot.vel * delta

		if slot.pos.y < slot.ground_y:
			slot.pos.y = slot.ground_y
			if not slot.bounced:
				slot.bounced = true
				slot.vel.y = absf(slot.vel.y) * 0.45
				slot.vel.x *= 0.65
				slot.vel.z *= 0.65

		var life_t: float = slot.age / slot.max_age
		var heat: float = pow(1.0 - life_t, 1.4)
		var streak_len: float = clampf(slot.vel.length() * 0.022, 0.08, 0.36) * heat
		var sc: Vector3 = Vector3(slot.scale_vec.x * heat, slot.scale_vec.y * heat, maxf(streak_len, 0.02))
		var b: Basis = _safe_basis_looking_at(slot.vel) if slot.vel.length_squared() > 0.04 else Basis.IDENTITY
		_spark_multimesh.set_instance_transform(i, Transform3D(b.scaled(sc), slot.pos))
		_spark_multimesh.set_instance_color(i, Color(slot.color.r * heat, slot.color.g * heat, slot.color.b * heat, 1.0))

	if not any_active:
		_spark_multimesh_node.visible = false


func _update_shells(delta: float) -> void:
	if _shell_multimesh == null or not is_instance_valid(_shell_multimesh_node):
		return
	if not _shell_multimesh_node.visible:
		return

	var any_active: bool = false
	var hidden_xform: Transform3D = _hidden_xform()

	for i in range(MAX_SHELLS):
		var slot: ShellSlot = _shell_slots[i]
		if not slot.active:
			continue
		slot.age += delta
		if slot.age >= slot.max_age:
			slot.active = false
			_shell_multimesh.set_instance_transform(i, hidden_xform)
			continue

		any_active = true
		if not slot.settled:
			slot.vel.y -= SHELL_GRAVITY * delta
			slot.pos += slot.vel * delta
			slot.rot += slot.ang_vel * delta

			if slot.pos.y <= slot.ground_y:
				slot.pos.y = slot.ground_y
				slot.bounce_count += 1
				if slot.bounce_count <= 2 and absf(slot.vel.y) > 0.45:
					slot.vel.y = absf(slot.vel.y) * 0.34
					slot.vel.x *= 0.48
					slot.vel.z *= 0.48
					slot.ang_vel *= 0.55
				else:
					slot.settled = true
					slot.vel = Vector3.ZERO
					slot.ang_vel = Vector3.ZERO
					# Settle brass cylinder flat on its side on the ground
					slot.rot.x = PI * 0.5
					slot.rot.z = 0.0

		var remaining: float = slot.max_age - slot.age
		var shrink: float = clampf(remaining / 0.35, 0.0, 1.0) if remaining < 0.35 else 1.0
		var b: Basis = Basis.from_euler(slot.rot).scaled(slot.scale_vec * shrink)
		_shell_multimesh.set_instance_transform(i, Transform3D(b, slot.pos))
		_shell_multimesh.set_instance_color(i, slot.color)

	if not any_active:
		_shell_multimesh_node.visible = false


func _update_wisps(delta: float) -> void:
	if _wisp_multimesh == null or not is_instance_valid(_wisp_multimesh_node):
		return
	if not _wisp_multimesh_node.visible:
		return

	var any_active: bool = false
	var hidden_xform: Transform3D = _hidden_xform()

	for i in range(MAX_WISPS):
		var slot: WispSlot = _wisp_slots[i]
		if not slot.active:
			continue
		slot.age += delta
		if slot.age >= slot.max_age:
			slot.active = false
			_wisp_multimesh.set_instance_transform(i, hidden_xform)
			_wisp_multimesh.set_instance_color(i, Color(slot.color.r, slot.color.g, slot.color.b, 0.0))
			continue

		any_active = true
		var t: float = slot.age / slot.max_age
		var ease_out: float = 1.0 - (1.0 - t) * (1.0 - t)
		var drag_f: float = maxf(0.0, 1.0 - slot.drag * delta)
		slot.vel.x *= drag_f
		slot.vel.z *= drag_f
		slot.vel.y = slot.vel.y * drag_f + slot.accel_y * delta
		slot.pos += slot.vel * delta

		var s: float = lerpf(slot.start_scale, slot.end_scale, ease_out)
		var fade_in: float = clampf(t / 0.14, 0.0, 1.0)
		var fade_out: float = (1.0 - t) * (1.0 - t * 0.25)
		var alpha: float = clampf(slot.color.a * fade_in * fade_out, 0.0, 1.0)

		_wisp_multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s, s, s)), slot.pos))
		_wisp_multimesh.set_instance_color(i, Color(slot.color.r, slot.color.g, slot.color.b, alpha))

	if not any_active:
		_wisp_multimesh_node.visible = false


# --- Internal Helpers ---

func _spawn_muzzle_flash(origin: Vector3, dir: Vector3, scale_mult: float) -> void:
	spawn_muzzle_flash(origin, dir, scale_mult)


func _spawn_bullet_decal(world_pos: Vector3, normal: Vector3, surface_material: int, is_explosive: bool) -> void:
	if _decal_multimesh == null or not is_instance_valid(_decal_multimesh_node):
		return

	var n: Vector3 = normal.normalized()
	if n.length_squared() < 0.0001:
		n = Vector3.UP

	var idx: int = _decal_cursor
	_decal_cursor = (_decal_cursor + 1) % MAX_DECALS
	_decal_slots[idx].active = true

	var decal_world: Vector3 = world_pos + n * DECAL_SURFACE_OFFSET
	var decal_local: Vector3 = _world_to_local_pos(decal_world)
	var size_m: float = randf_range(0.24, 0.32) if is_explosive else randf_range(0.07, 0.13)
	var orient: Basis = _safe_basis_for_surface_normal(n, randf() * TAU)
	var xform: Transform3D = Transform3D(orient.scaled(Vector3(size_m, size_m, size_m)), decal_local)

	_decal_multimesh.set_instance_transform(idx, xform)
	_decal_multimesh.set_instance_color(idx, _surface_decal_color(surface_material))
	_decal_multimesh_node.visible = true


func _spawn_spark_burst(
	world_pos: Vector3,
	normal: Vector3,
	count: int,
	speed_base: float,
	col_a: Color,
	col_b: Color
) -> void:
	if _spark_multimesh == null or not is_instance_valid(_spark_multimesh_node):
		return

	var n: Vector3 = normal.normalized()
	if n.length_squared() < 0.0001:
		n = Vector3.UP
	var local_origin: Vector3 = _world_to_local_pos(world_pos)
	var spawn_count: int = clampi(_scaled_vfx_count(count, 1), 1, MAX_SPARKS)

	for _i in range(spawn_count):
		var idx: int = _spark_cursor
		_spark_cursor = (_spark_cursor + 1) % MAX_SPARKS
		var slot: SparkSlot = _spark_slots[idx]

		var spread: Vector3 = Vector3(randf_range(-1.0, 1.0), randf_range(-0.4, 1.0), randf_range(-1.0, 1.0)).normalized()
		var launch_dir: Vector3 = (n * 0.58 + spread * 0.92).normalized()
		var speed: float = speed_base * randf_range(0.62, 1.32)

		slot.active = true
		slot.age = 0.0
		slot.max_age = randf_range(0.14, 0.28)
		slot.pos = local_origin + n * 0.02
		slot.vel = launch_dir * speed
		slot.scale_vec = Vector3(randf_range(0.011, 0.019), randf_range(0.011, 0.019), randf_range(0.18, 0.34))
		slot.color = col_a.lerp(col_b, randf())
		slot.ground_y = local_origin.y - 0.12
		slot.bounced = false

	_spark_multimesh_node.visible = true


func _spawn_wisp(
	world_pos: Vector3,
	vel: Vector3,
	col: Color,
	start_sc: float,
	end_sc: float,
	lifetime: float,
	accel_y: float,
	drag_val: float
) -> void:
	if _wisp_multimesh == null or not is_instance_valid(_wisp_multimesh_node):
		return

	var idx: int = _wisp_cursor
	_wisp_cursor = (_wisp_cursor + 1) % MAX_WISPS
	var slot: WispSlot = _wisp_slots[idx]

	slot.active = true
	slot.age = 0.0
	slot.max_age = maxf(lifetime, 0.12)
	slot.pos = _world_to_local_pos(world_pos)
	slot.vel = vel
	slot.accel_y = accel_y
	slot.drag = drag_val
	slot.start_scale = start_sc
	slot.end_scale = end_sc
	slot.color = col

	_wisp_multimesh.set_instance_transform(idx, Transform3D(Basis.from_scale(Vector3(start_sc, start_sc, start_sc)), slot.pos))
	_wisp_multimesh.set_instance_color(idx, Color(col.r, col.g, col.b, col.a * 0.35))
	_wisp_multimesh_node.visible = true


func _spawn_custom_puff(
	pos: Vector3,
	vel: Vector3,
	smoke_col: Color,
	emission_str: float,
	emission_col: Color,
	start_sc: float,
	end_sc: float,
	opacity_val: float,
	lifetime: float,
	stretch_y: float
) -> void:
	var slot: ImpactSlot = _impacts[_impact_cursor]
	_impact_cursor = (_impact_cursor + 1) % MAX_IMPACTS

	slot.active = true
	slot.age = 0.0
	slot.max_age = maxf(lifetime, 0.09)
	slot.pos = pos
	slot.vel = vel
	slot.start_scale = start_sc
	slot.end_scale = end_sc
	slot.start_opacity = opacity_val
	slot.start_emission = emission_str
	slot.stretch_y = stretch_y
	slot.spin_y = randf_range(-1.6, 1.6)

	slot.mat.set_shader_parameter("smoke_color", smoke_col)
	slot.mat.set_shader_parameter("emission_color", emission_col)
	slot.mat.set_shader_parameter("emission_strength", emission_str)
	slot.mat.set_shader_parameter("opacity", opacity_val)
	slot.mat.set_shader_parameter("billow_speed", 1.15)
	slot.mat.set_shader_parameter("edge_softness", 1.75)

	_set_world_pos(slot.mesh, pos)
	slot.mesh.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
	slot.mesh.scale = Vector3(start_sc, start_sc * stretch_y, start_sc)
	slot.mesh.visible = true


func _weapon_flash_scale(wid_lower: String) -> float:
	if wid_lower.contains("b41") or wid_lower.contains("rpg") or wid_lower.contains("cannon") or wid_lower.contains("m79"):
		return 1.80
	if wid_lower.contains("rpd") or wid_lower.contains("dshk"):
		return 1.22
	if wid_lower.contains("k54") or wid_lower.contains("pistol"):
		return 0.62
	return 0.94


func _hidden_xform() -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0.0, -1000.0, 0.0))


func _world_to_local_pos(world_pos: Vector3) -> Vector3:
	if is_inside_tree():
		return to_local(world_pos)
	return world_pos


func _set_world_pos(node: Node3D, world_pos: Vector3) -> void:
	if node.is_inside_tree():
		node.global_position = world_pos
	else:
		node.position = world_pos


func _set_world_xform(node: Node3D, xform: Transform3D) -> void:
	if node.is_inside_tree():
		node.global_transform = xform
	else:
		node.transform = xform


func _safe_basis_looking_at(forward: Vector3) -> Basis:
	var fwd: Vector3 = forward.normalized()
	if fwd.length_squared() < 0.0001:
		return Basis.IDENTITY
	var up_ref: Vector3 = Vector3.UP if absf(fwd.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	return Basis.looking_at(fwd, up_ref)


func _safe_basis_for_surface_normal(surface_normal: Vector3, roll_rad: float) -> Basis:
	var n: Vector3 = surface_normal.normalized()
	if n.length_squared() < 0.0001:
		n = Vector3.UP
	var ref: Vector3 = Vector3.UP if absf(n.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var tangent_x: Vector3 = ref.cross(n).normalized()
	var tangent_y: Vector3 = n.cross(tangent_x).normalized()
	# Right-handed orthonormal basis where +Z faces outward along surface_normal for QuadMesh
	var b: Basis = Basis(tangent_x, tangent_y, n)
	return b.rotated(n, roll_rad)


func _infer_material_from_prop_type(prop_type: String) -> int:
	var pt: String = prop_type.to_lower()
	if pt.contains("brick") or pt.contains("wall_brick") or pt.contains("pagoda") or pt.contains("masonry"):
		return GameConstants.SurfaceMaterial.BRICK
	if pt.contains("sandbag"):
		return GameConstants.SurfaceMaterial.SANDBAG
	if pt.contains("wood") or pt.contains("bunker") or pt.contains("tower") or pt.contains("crate") or pt.contains("stilt") or pt.contains("bamboo"):
		return GameConstants.SurfaceMaterial.WOOD
	if pt.contains("metal") or pt.contains("barrel") or pt.contains("tank") or pt.contains("apc") or pt.contains("dshk") or pt.contains("mortar"):
		return GameConstants.SurfaceMaterial.METAL
	if pt.contains("rock") or pt.contains("boulder") or pt.contains("cliff") or pt.contains("stone"):
		return GameConstants.SurfaceMaterial.ROCK
	if pt.contains("leaf") or pt.contains("fern") or pt.contains("foliage") or pt.contains("bush") or pt.contains("palm"):
		return GameConstants.SurfaceMaterial.FOLIAGE
	return GameConstants.SurfaceMaterial.DIRT


func _surface_decal_color(surface_material: int) -> Color:
	match surface_material:
		GameConstants.SurfaceMaterial.WOOD:
			return Color(0.24, 0.15, 0.08, 0.92)
		GameConstants.SurfaceMaterial.ROCK:
			return Color(0.76, 0.74, 0.69, 0.95)
		GameConstants.SurfaceMaterial.DIRT:
			return Color(0.22, 0.11, 0.06, 0.90)
		GameConstants.SurfaceMaterial.BRICK:
			return Color(0.68, 0.36, 0.24, 0.94)
		GameConstants.SurfaceMaterial.SANDBAG:
			return Color(0.36, 0.30, 0.20, 0.93)
		GameConstants.SurfaceMaterial.METAL:
			return Color(0.18, 0.19, 0.21, 0.95)
		_:
			return Color(0.22, 0.16, 0.12, 0.90)


func _surface_dust_color(surface_material: int) -> Color:
	match surface_material:
		GameConstants.SurfaceMaterial.BRICK:
			return Color(0.56, 0.34, 0.24, 1.0)
		GameConstants.SurfaceMaterial.SANDBAG:
			return Color(0.62, 0.52, 0.36, 1.0)
		GameConstants.SurfaceMaterial.WOOD:
			return Color(0.50, 0.36, 0.21, 1.0)
		GameConstants.SurfaceMaterial.METAL:
			return Color(0.26, 0.26, 0.28, 1.0)
		GameConstants.SurfaceMaterial.ROCK:
			return Color(0.72, 0.70, 0.65, 1.0)
		GameConstants.SurfaceMaterial.FOLIAGE:
			return Color(0.30, 0.44, 0.22, 1.0)
		_:
			return Color(0.40, 0.20, 0.11, 1.0)


func _surface_debris_color(surface_material: int) -> Color:
	match surface_material:
		GameConstants.SurfaceMaterial.BRICK:
			return Color(0.54, 0.21, 0.13, 1.0)
		GameConstants.SurfaceMaterial.SANDBAG:
			return Color(0.64, 0.54, 0.38, 1.0)
		GameConstants.SurfaceMaterial.WOOD:
			return Color(0.42, 0.25, 0.12, 1.0)
		GameConstants.SurfaceMaterial.METAL:
			return Color(0.28, 0.29, 0.31, 1.0)
		GameConstants.SurfaceMaterial.ROCK:
			return Color(0.30, 0.31, 0.33, 1.0)
		GameConstants.SurfaceMaterial.FOLIAGE:
			return Color(0.24, 0.48, 0.16, 1.0)
		GameConstants.SurfaceMaterial.WATER:
			return Color(0.80, 0.92, 0.96, 1.0)
		_:
			return Color(0.36, 0.16, 0.09, 1.0)
