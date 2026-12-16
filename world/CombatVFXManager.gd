class_name CombatVFXManager
extends Node3D

# High-Performance Pooled Combat VFX Manager (60 FPS Mobile Forward/Metal Budget)
# Calibrated for ACES Filmic + Poly Haven HDRIs: razor-sharp incandescent tracers,
# high-contrast white-orange-to-soot-black explosions, rich earthy dust & metallic sparks,
# 7-puff volumetric smoke screens, and zero-leak pooled teardown.

const VOLUMETRIC_SMOKE_SHADER: Shader = preload("res://assets/shaders/volumetric_smoke.gdshader")

const MAX_TRACERS: int = 36
const MAX_MUZZLE_FLASHES: int = 16
const MAX_IMPACTS: int = 48
const MAX_EXPLOSIONS: int = 12
const MAX_ACTIVE_BLAST_LIGHTS: int = 4
const MAX_SMOKE_SCREENS: int = 6
const SMOKE_PUFFS_PER_SCREEN: int = 7
const MAX_DEBRIS: int = 24
const GRAVITY: float = 16.8


class TracerSlot extends RefCounted:
	var mesh: MeshInstance3D
	var active: bool = false
	var age: float = 0.0
	var max_age: float = 0.35
	var pos: Vector3 = Vector3.ZERO
	var vel: Vector3 = Vector3.ZERO
	var basis_orient: Basis = Basis.IDENTITY
	var base_scale: Vector3 = Vector3.ONE


class MuzzleFlashSlot extends RefCounted:
	var mesh: MeshInstance3D
	var active: bool = false
	var age: float = 0.0
	var max_age: float = 0.052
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
	var color: Color = Color(0.35, 0.22, 0.14)
	var ground_y: float = 0.0
	var bounced: bool = false
	var is_spark: bool = false


var _pools_ready: bool = false
var _signals_connected: bool = false

var _tracer_mesh: ArrayMesh = null
var _muzzle_mesh: ArrayMesh = null
var _puff_sphere_mesh: SphereMesh = null
var _fireball_sphere_mesh: SphereMesh = null
var _scorch_disc_mesh: CylinderMesh = null

var _mat_tracer_vn: StandardMaterial3D = null
var _mat_tracer_kr: StandardMaterial3D = null
var _mat_tracer_rocket: StandardMaterial3D = null
var _mat_muzzle_flash: StandardMaterial3D = null
var _mat_scorch: StandardMaterial3D = null

var _pool_containers: Array[Node] = []
var _tracers: Array[TracerSlot] = []
var _muzzle_flashes: Array[MuzzleFlashSlot] = []
var _impacts: Array[ImpactSlot] = []
var _explosions: Array[ExplosionSlot] = []
var _smoke_screens: Array[SmokeScreenSlot] = []
var _debris_slots: Array[DebrisSlot] = []

var _debris_multimesh_node: MultiMeshInstance3D = null
var _debris_multimesh: MultiMesh = null

var _tracer_cursor: int = 0
var _muzzle_cursor: int = 0
var _impact_cursor: int = 0
var _explosion_cursor: int = 0
var _smoke_cursor: int = 0
var _debris_cursor: int = 0


func _ready() -> void:
	_ensure_pools()
	_connect_event_bus()


func _exit_tree() -> void:
	_disconnect_event_bus()
	_release_pools()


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

	_tracers.clear()
	_muzzle_flashes.clear()
	_impacts.clear()
	_explosions.clear()
	_smoke_screens.clear()
	_debris_slots.clear()

	_tracer_mesh = null
	_muzzle_mesh = null
	_puff_sphere_mesh = null
	_fireball_sphere_mesh = null
	_scorch_disc_mesh = null

	_mat_tracer_vn = null
	_mat_tracer_kr = null
	_mat_tracer_rocket = null
	_mat_muzzle_flash = null
	_mat_scorch = null

	_tracer_cursor = 0
	_muzzle_cursor = 0
	_impact_cursor = 0
	_explosion_cursor = 0
	_smoke_cursor = 0
	_debris_cursor = 0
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


func _build_shared_meshes_and_materials() -> void:
	_tracer_mesh = _create_tracer_streak_mesh()
	_muzzle_mesh = _create_muzzle_star_mesh()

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

	# Sharp Incandescent Amber-Gold VN Friendly Ballistic Tracer (ACES Filmic white-hot core + soft tail)
	_mat_tracer_vn = StandardMaterial3D.new()
	_mat_tracer_vn.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_tracer_vn.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat_tracer_vn.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_tracer_vn.vertex_color_use_as_albedo = true
	_mat_tracer_vn.no_depth_test = false
	_mat_tracer_vn.albedo_color = Color(4.5, 2.6, 0.72, 0.92)

	# Sharp Soviet/Chinese Green-Phosphor KR Enemy Ballistic Tracer (high tactical clarity, zero bloat)
	_mat_tracer_kr = StandardMaterial3D.new()
	_mat_tracer_kr.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_tracer_kr.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat_tracer_kr.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_tracer_kr.vertex_color_use_as_albedo = true
	_mat_tracer_kr.albedo_color = Color(0.75, 4.0, 0.96, 0.92)

	# B41 / Heavy Ordnance Rocket Motor Exhaust Streak
	_mat_tracer_rocket = StandardMaterial3D.new()
	_mat_tracer_rocket.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_tracer_rocket.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat_tracer_rocket.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_tracer_rocket.vertex_color_use_as_albedo = true
	_mat_tracer_rocket.albedo_color = Color(5.8, 2.3, 0.45, 1.0)

	# Crisp HDR Muzzle Flash Star Material (vertex-faded tips for photorealistic snap)
	_mat_muzzle_flash = StandardMaterial3D.new()
	_mat_muzzle_flash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_muzzle_flash.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat_muzzle_flash.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_muzzle_flash.vertex_color_use_as_albedo = true
	_mat_muzzle_flash.albedo_color = Color(5.2, 3.3, 1.05, 0.92)

	# Dark Charred Ground Scorch Mark Material
	_mat_scorch = StandardMaterial3D.new()
	_mat_scorch.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_scorch.albedo_color = Color(0.035, 0.030, 0.028, 0.84)
	_mat_scorch.roughness = 0.99
	_mat_scorch.metallic = 0.0


func _create_tracer_streak_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Razor-sharp crossed ballistic needle along -Z with incandescent leading tip & fading wake tail
	var hw: float = 0.022
	var tip_z: float = -1.0
	var shoulder_z: float = -0.78
	var tail_z: float = 0.0

	var col_tip: Color = Color(1.0, 1.0, 1.0, 1.0)
	var col_shoulder: Color = Color(0.92, 0.85, 0.72, 0.88)
	var col_tail: Color = Color(0.06, 0.03, 0.01, 0.0)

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
	var f_len: float = 0.48
	var f_rad: float = 0.12
	var f_mid: float = -0.15
	_add_colored_tri(st, Vector3.ZERO, col_core, Vector3(-f_rad, 0.0, f_mid), col_mid, Vector3(0.0, 0.0, -f_len), col_tip)
	_add_colored_tri(st, Vector3.ZERO, col_core, Vector3(0.0, 0.0, -f_len), col_tip, Vector3(f_rad, 0.0, f_mid), col_mid)
	_add_colored_tri(st, Vector3.ZERO, col_core, Vector3(0.0, -f_rad, f_mid), col_mid, Vector3(0.0, 0.0, -f_len), col_tip)
	_add_colored_tri(st, Vector3.ZERO, col_core, Vector3(0.0, 0.0, -f_len), col_tip, Vector3(0.0, f_rad, f_mid), col_mid)

	# Crisp front-facing 4-point star flare (XY plane)
	var s_out: float = 0.28
	var s_in: float = 0.052
	var z_off: float = -0.05
	_add_colored_tri(st, Vector3(0.0, s_in, z_off), col_core, Vector3(s_out, 0.0, z_off), col_tip, Vector3(0.0, -s_in, z_off), col_core)
	_add_colored_tri(st, Vector3(0.0, -s_in, z_off), col_core, Vector3(-s_out, 0.0, z_off), col_tip, Vector3(0.0, s_in, z_off), col_core)
	_add_colored_tri(st, Vector3(-s_in, 0.0, z_off), col_core, Vector3(0.0, s_out, z_off), col_tip, Vector3(s_in, 0.0, z_off), col_core)
	_add_colored_tri(st, Vector3(s_in, 0.0, z_off), col_core, Vector3(0.0, -s_out, z_off), col_tip, Vector3(-s_in, 0.0, z_off), col_core)

	return st.commit()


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
	var box_mesh: BoxMesh = BoxMesh.new()
	box_mesh.size = Vector3(0.20, 0.12, 0.24)

	var debris_mat: StandardMaterial3D = StandardMaterial3D.new()
	debris_mat.vertex_color_use_as_albedo = true
	debris_mat.roughness = 0.88
	debris_mat.metallic = 0.12
	box_mesh.material = debris_mat

	_debris_multimesh = MultiMesh.new()
	_debris_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_debris_multimesh.use_colors = true
	_debris_multimesh.instance_count = MAX_DEBRIS
	_debris_multimesh.mesh = box_mesh

	var hidden_xform: Transform3D = Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0.0, -1000.0, 0.0))
	for i in range(MAX_DEBRIS):
		_debris_multimesh.set_instance_transform(i, hidden_xform)
		_debris_multimesh.set_instance_color(i, Color(0.36, 0.20, 0.12, 1.0))
		_debris_slots.append(DebrisSlot.new())

	_debris_multimesh_node = MultiMeshInstance3D.new()
	_debris_multimesh_node.name = "DebrisMultiMesh"
	_debris_multimesh_node.multimesh = _debris_multimesh
	_debris_multimesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_debris_multimesh_node.visible = false
	add_child(_debris_multimesh_node)


# --- EventBus Signal Handlers ---

func _on_weapon_fired(weapon_id: String, muzzle_pos: Vector3, direction: Vector3, is_player: bool) -> void:
	var wid_lower: String = weapon_id.to_lower()
	var is_friendly: bool = is_player or wid_lower.begins_with("vn_") or wid_lower.begins_with("ally_") or wid_lower.begins_with("squad_")
	spawn_tracer(muzzle_pos, direction, is_friendly, wid_lower, true)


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

	# Lingering volumetric masonry/timber rubble dust cloud (4 staggered Fresnel billows)
	var dust_color: Color = _surface_dust_color(mat)
	for i in range(4):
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

func spawn_tracer(origin: Vector3, direction: Vector3, is_friendly: bool = true, weapon_id: String = "akm", spawn_muzzle_flash: bool = true) -> void:
	_ensure_pools()
	var dir: Vector3 = direction.normalized()
	if dir.length_squared() < 0.0001:
		dir = Vector3.FORWARD

	var slot: TracerSlot = _tracers[_tracer_cursor]
	_tracer_cursor = (_tracer_cursor + 1) % MAX_TRACERS

	var is_rocket: bool = weapon_id.contains("b41") or weapon_id.contains("rpg") or weapon_id.contains("cannon") or weapon_id.contains("m79")
	var is_heavy: bool = is_rocket or weapon_id.contains("rpd") or weapon_id.contains("dshk")
	var is_pistol: bool = weapon_id.contains("k54") or weapon_id.contains("pistol")

	var speed: float = 175.0 if is_friendly else 158.0
	var length_z: float = 3.1
	var thick: float = 0.95
	if is_rocket:
		speed = 78.0
		length_z = 3.2
		thick = 1.85
		slot.mesh.material_override = _mat_tracer_rocket
	else:
		slot.mesh.material_override = _mat_tracer_vn if is_friendly else _mat_tracer_kr
		if is_heavy:
			length_z = 3.6
			thick = 1.22
		elif is_pistol:
			length_z = 1.9
			thick = 0.72

	var orient: Basis = _safe_basis_looking_at(dir)
	slot.active = true
	slot.age = 0.0
	slot.max_age = 0.65 if is_rocket else 0.32
	slot.pos = origin + dir * 0.45
	slot.vel = dir * speed
	slot.basis_orient = orient
	slot.base_scale = Vector3(thick, thick, length_z)

	_set_world_xform(slot.mesh, Transform3D(orient.scaled(slot.base_scale), slot.pos))
	slot.mesh.visible = true

	if spawn_muzzle_flash:
		var flash_scale: float = 0.95
		if is_rocket:
			flash_scale = 1.9
		elif is_heavy:
			flash_scale = 1.25
		elif is_pistol:
			flash_scale = 0.62
		_spawn_muzzle_flash(origin, dir, flash_scale)


func spawn_impact(world_pos: Vector3, normal: Vector3, surface_material: int = GameConstants.SurfaceMaterial.DIRT, is_explosive: bool = false) -> void:
	_ensure_pools()
	var n: Vector3 = normal.normalized()
	if n.length_squared() < 0.0001:
		n = Vector3.UP

	var boost: float = 1.55 if is_explosive else 1.0
	var puff_pos: Vector3 = world_pos + n * 0.08

	match surface_material:
		GameConstants.SurfaceMaterial.DIRT:
			# Rich Tay Ninh red-brown laterite dust kick-up + flying soil clods
			_spawn_custom_puff(
				puff_pos,
				n * randf_range(1.6, 2.7) + Vector3(0.0, 0.95, 0.0),
				Color(0.36, 0.17, 0.10, 1.0),
				0.0,
				Color(1.0, 0.5, 0.15),
				0.16 * boost,
				0.88 * boost,
				0.78,
				0.76,
				1.15
			)
			spawn_debris_burst(puff_pos, GameConstants.SurfaceMaterial.DIRT, 4, 4.8 * boost, n)

		GameConstants.SurfaceMaterial.SANDBAG:
			# Warm ochre-tan burlap sand puff + gritty clods
			_spawn_custom_puff(
				puff_pos,
				n * randf_range(1.4, 2.3) + Vector3(0.0, 0.65, 0.0),
				Color(0.52, 0.43, 0.30, 1.0),
				0.0,
				Color(1.0, 0.6, 0.2),
				0.18 * boost,
				0.98 * boost,
				0.82,
				0.82,
				1.0
			)
			spawn_debris_burst(puff_pos, GameConstants.SurfaceMaterial.SANDBAG, 3, 4.4 * boost, n)

		GameConstants.SurfaceMaterial.WOOD:
			# Rich timber sawdust burst + elongated flying wood splinters
			_spawn_custom_puff(
				puff_pos,
				n * randf_range(1.2, 2.1) + Vector3(0.0, 0.45, 0.0),
				Color(0.38, 0.25, 0.14, 1.0),
				0.0,
				Color(1.0, 0.6, 0.2),
				0.14 * boost,
				0.72 * boost,
				0.72,
				0.64,
				1.0
			)
			spawn_debris_burst(puff_pos, GameConstants.SurfaceMaterial.WOOD, 5, 5.6 * boost, n)

		GameConstants.SurfaceMaterial.BRICK:
			# Deep terracotta masonry dust plume + chipped rubble
			_spawn_custom_puff(
				puff_pos,
				n * randf_range(1.5, 2.5) + Vector3(0.0, 0.75, 0.0),
				Color(0.48, 0.21, 0.14, 1.0),
				0.0,
				Color(1.0, 0.5, 0.18),
				0.17 * boost,
				0.94 * boost,
				0.82,
				0.84,
				1.0
			)
			spawn_debris_burst(puff_pos, GameConstants.SurfaceMaterial.BRICK, 5, 6.0 * boost, n)

		GameConstants.SurfaceMaterial.METAL:
			# Tight, brief incandescent ricochet flash + dark steel smoke wisp + 6 fast hot spark streaks (zero cartoon glowing ball!)
			_spawn_custom_puff(
				puff_pos,
				n * randf_range(1.1, 1.9),
				Color(0.24, 0.22, 0.20, 1.0),
				3.4,
				Color(1.0, 0.78, 0.32, 1.0),
				0.05 * boost,
				0.18 * boost,
				0.82,
				0.10,
				1.0
			)
			_spawn_custom_puff(
				puff_pos,
				n * randf_range(0.8, 1.5) + Vector3(0.0, 0.35, 0.0),
				Color(0.26, 0.26, 0.28, 1.0),
				0.0,
				Color(1.0, 0.65, 0.2),
				0.08 * boost,
				0.36 * boost,
				0.48,
				0.36,
				1.0
			)
			spawn_debris_burst(puff_pos, GameConstants.SurfaceMaterial.METAL, 6, 9.6 * boost, n)

		GameConstants.SurfaceMaterial.FLESH:
			# Subdued dark crimson hit mist
			_spawn_custom_puff(
				puff_pos,
				n * randf_range(0.9, 1.6) + Vector3(0.0, 0.22, 0.0),
				Color(0.28, 0.03, 0.03, 1.0),
				0.0,
				Color(0.4, 0.04, 0.04),
				0.11 * boost,
				0.50 * boost,
				0.74,
				0.42,
				1.0
			)

		GameConstants.SurfaceMaterial.WATER:
			# Tall white-foam river splash plume
			_spawn_custom_puff(
				puff_pos,
				Vector3(n.x * 0.6, randf_range(2.6, 4.0), n.z * 0.6),
				Color(0.80, 0.86, 0.84, 1.0),
				0.0,
				Color(0.9, 0.95, 0.95),
				0.16 * boost,
				0.90 * boost,
				0.76,
				0.68,
				1.95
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


func spawn_explosion(world_pos: Vector3, radius: float = 6.0, intensity: float = 1.0, damage_type: int = GameConstants.DamageType.EXPLOSIVE) -> void:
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
	for j in range(slot.column_meshes.size()):
		var ang: float = float(j) * 2.094 + randf_range(-0.4, 0.4)
		var lateral: float = clamped_radius * randf_range(0.08, 0.22)
		slot.column_offsets[j] = Vector3(cos(ang) * lateral, 0.35 + float(j) * 0.42, sin(ang) * lateral)
		slot.column_rise_speeds[j] = randf_range(2.5, 3.9) * (0.85 + 0.35 * float(j))
		slot.column_delays[j] = 0.08 + 0.08 * float(j)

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
		c_mi.visible = true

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

	# Stage 5: Flying Spinning Earth & Shrapnel Debris Chunks
	var debris_count: int = clampi(int(round(8.0 * clamped_intensity)), 6, 14)
	spawn_debris_burst(world_pos + Vector3(0.0, 0.35, 0.0), GameConstants.SurfaceMaterial.DIRT, debris_count, 9.8 * clamped_intensity, Vector3.UP)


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


func spawn_debris_burst(world_pos: Vector3, surface_material: int = GameConstants.SurfaceMaterial.DIRT, count: int = 8, force: float = 7.5, normal_bias: Vector3 = Vector3.UP) -> void:
	_ensure_pools()
	var n: Vector3 = normal_bias.normalized()
	if n.length_squared() < 0.0001:
		n = Vector3.UP

	var spawn_count: int = clampi(count, 1, MAX_DEBRIS)
	var base_col: Color = _surface_debris_color(surface_material)
	var is_splinter: bool = surface_material == GameConstants.SurfaceMaterial.WOOD
	var is_spark: bool = surface_material == GameConstants.SurfaceMaterial.METAL

	for _i in range(spawn_count):
		var slot: DebrisSlot = _debris_slots[_debris_cursor]
		_debris_cursor = (_debris_cursor + 1) % MAX_DEBRIS

		var spread: Vector3 = Vector3(randf_range(-1.0, 1.0), randf_range(0.25, 1.15), randf_range(-1.0, 1.0)).normalized()
		var launch_dir: Vector3 = (n * 0.55 + spread * 0.85).normalized()
		var speed: float = force * randf_range(0.60, 1.30)

		slot.active = true
		slot.age = 0.0
		slot.is_spark = is_spark
		slot.max_age = randf_range(0.16, 0.30) if is_spark else randf_range(0.85, 1.65)
		slot.pos = world_pos + Vector3(randf_range(-0.14, 0.14), randf_range(0.0, 0.18), randf_range(-0.14, 0.14))
		slot.vel = launch_dir * speed
		slot.rot = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		slot.ang_vel = Vector3(randf_range(-11.0, 11.0), randf_range(-11.0, 11.0), randf_range(-11.0, 11.0))
		slot.ground_y = world_pos.y - 0.15
		slot.bounced = false

		if is_splinter:
			slot.scale_vec = Vector3(randf_range(0.28, 0.55), randf_range(0.20, 0.40), randf_range(1.4, 2.6))
		elif is_spark:
			slot.scale_vec = Vector3(0.09, 0.09, 1.35)
		else:
			var s: float = randf_range(0.50, 1.25)
			slot.scale_vec = Vector3(s * randf_range(0.75, 1.25), s * randf_range(0.6, 1.15), s * randf_range(0.75, 1.25))

		var tint: float = randf_range(0.82, 1.18)
		slot.color = Color(clampf(base_col.r * tint, 0.0, 1.0), clampf(base_col.g * tint, 0.0, 1.0), clampf(base_col.b * tint, 0.0, 1.0), 1.0)

	if is_instance_valid(_debris_multimesh_node):
		_debris_multimesh_node.visible = true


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

	var hidden_xform: Transform3D = Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0.0, -1000.0, 0.0))
	for i in range(_debris_slots.size()):
		_debris_slots[i].active = false
		if _debris_multimesh != null:
			_debris_multimesh.set_instance_transform(i, hidden_xform)
	if is_instance_valid(_debris_multimesh_node):
		_debris_multimesh_node.visible = false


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
	return {
		"tracers": n_tracers,
		"impacts": n_impacts,
		"explosions": n_explosions,
		"smoke_screens": n_smokes,
		"debris": n_debris,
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
		var fade_len: float = lerpf(1.0, 0.38, life_t)
		var fade_thick: float = lerpf(1.0, 0.65, life_t)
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
		var s: float = slot.base_scale * (1.12 - t * 0.76)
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
	var hidden_xform: Transform3D = Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0.0, -1000.0, 0.0))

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
		slot.vel.y -= GRAVITY * delta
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
		var shrink: float = 1.0 - smoothstep(0.65, 1.0, life_ratio)
		var b: Basis
		if slot.is_spark and slot.vel.length_squared() > 0.25:
			# Align metallic sparks along their flight velocity vector for realistic streak arcs
			b = _safe_basis_looking_at(slot.vel).scaled(slot.scale_vec * shrink)
		else:
			b = Basis.from_euler(slot.rot).scaled(slot.scale_vec * shrink)
		_debris_multimesh.set_instance_transform(i, Transform3D(b, slot.pos))
		_debris_multimesh.set_instance_color(i, slot.color)

	if not any_active:
		_debris_multimesh_node.visible = false


# --- Internal Helpers ---

func _spawn_muzzle_flash(origin: Vector3, dir: Vector3, scale_mult: float) -> void:
	var slot: MuzzleFlashSlot = _muzzle_flashes[_muzzle_cursor]
	_muzzle_cursor = (_muzzle_cursor + 1) % MAX_MUZZLE_FLASHES

	var orient: Basis = _safe_basis_looking_at(dir)
	orient = orient.rotated(dir.normalized(), randf() * TAU)
	slot.active = true
	slot.age = 0.0
	slot.max_age = randf_range(0.040, 0.058)
	slot.pos = origin
	slot.orient = orient
	slot.base_scale = scale_mult * randf_range(0.85, 1.18)
	_set_world_xform(slot.mesh, Transform3D(orient.scaled(Vector3(slot.base_scale, slot.base_scale, slot.base_scale)), origin))
	slot.mesh.visible = true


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
	return GameConstants.SurfaceMaterial.DIRT


func _surface_dust_color(surface_material: int) -> Color:
	match surface_material:
		GameConstants.SurfaceMaterial.BRICK:
			return Color(0.48, 0.22, 0.14, 1.0)
		GameConstants.SurfaceMaterial.SANDBAG:
			return Color(0.54, 0.45, 0.31, 1.0)
		GameConstants.SurfaceMaterial.WOOD:
			return Color(0.38, 0.26, 0.15, 1.0)
		GameConstants.SurfaceMaterial.METAL:
			return Color(0.26, 0.26, 0.28, 1.0)
		_:
			return Color(0.36, 0.18, 0.10, 1.0)


func _surface_debris_color(surface_material: int) -> Color:
	match surface_material:
		GameConstants.SurfaceMaterial.BRICK:
			return Color(0.48, 0.18, 0.11, 1.0)
		GameConstants.SurfaceMaterial.SANDBAG:
			return Color(0.50, 0.41, 0.27, 1.0)
		GameConstants.SurfaceMaterial.WOOD:
			return Color(0.36, 0.22, 0.11, 1.0)
		GameConstants.SurfaceMaterial.METAL:
			return Color(1.0, 0.78, 0.30, 1.0)
		_:
			return Color(0.28, 0.14, 0.08, 1.0)
