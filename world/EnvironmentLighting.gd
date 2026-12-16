class_name EnvironmentLighting
extends Node3D

# AAA ACES Filmic Environment Lighting & Atmospheric Preset Controller
# Manages WorldEnvironment, ProceduralSkyMaterial, Dual DirectionalLight3D rig,
# volumetric-feel exponential height fog, and parachute illumination flares.

const VOLUMETRIC_SMOKE_SHADER: Shader = preload("res://assets/shaders/volumetric_smoke.gdshader")
const MAX_ACTIVE_FLARES: int = 3
const CH01_FLARE_RELAUNCH_INTERVAL: float = 24.0

class IlluminationFlare extends RefCounted:
	var root: Node3D
	var light: OmniLight3D
	var halo_mesh: MeshInstance3D
	var halo_mat: ShaderMaterial
	var core_mesh: MeshInstance3D
	var age: float = 0.0
	var duration: float = 28.0
	var base_energy: float = 5.4
	var descent_speed: float = 1.05
	var sway_phase: float = 0.0
	var sway_freq: float = 0.9
	var drift_vel: Vector2 = Vector2.ZERO
	var anchor_xz: Vector2 = Vector2.ZERO

var _world_env: WorldEnvironment = null
var _env: Environment = null
var _sky_mat: ProceduralSkyMaterial = null
var _sun_light: DirectionalLight3D = null
var _fill_light: DirectionalLight3D = null
var _flare_container: Node3D = null

var _flare_core_mesh: SphereMesh = null
var _flare_halo_mesh: SphereMesh = null
var _flare_chute_mesh: SphereMesh = null
var _flare_cord_mesh: CylinderMesh = null
var _flare_core_mat: StandardMaterial3D = null
var _flare_chute_mat: StandardMaterial3D = null

var _active_flares: Array[IlluminationFlare] = []
var _current_chapter_id: String = ""
var _sky_reflection_color: Color = Color(0.55, 0.62, 0.68)
var _night_flare_timer: float = 0.0
var _night_flare_cycle_index: int = 0
var _rig_initialized: bool = false


func _ready() -> void:
	_ensure_rig()
	if _current_chapter_id.is_empty():
		apply_chapter_preset("ch02_lo_go_1977")


func _ensure_rig() -> void:
	if _rig_initialized:
		return
	_rig_initialized = true

	# ACES Filmic Environment + ProceduralSkyMaterial + HDR Bloom + Exponential Fog
	_sky_mat = ProceduralSkyMaterial.new()
	_sky_mat.sky_curve = 0.18
	_sky_mat.ground_curve = 0.08
	_sky_mat.sun_angle_max = 26.0
	_sky_mat.sun_curve = 0.14

	var sky: Sky = Sky.new()
	sky.sky_material = _sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128

	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky

	# ACES Filmic Tonemapping
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_exposure = 0.98
	_env.tonemap_white = 6.0

	# Calibrated Subtle HDR Glow / Bloom for tracers, muzzle flashes, explosions & night flares
	_env.glow_enabled = true
	_env.glow_intensity = 0.45
	_env.glow_strength = 0.85
	_env.glow_bloom = 0.18
	_env.glow_hdr_threshold = 1.15
	_env.glow_hdr_scale = 1.6
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	# Ambient sky bounce
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_sky_contribution = 0.78
	_env.ambient_light_energy = 0.65

	# Volumetric-feel distance & height fog (zero Forward+ overhead on Mobile)
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	_env.fog_density = 0.0085
	_env.fog_aerial_perspective = 0.42
	_env.fog_sun_scatter = 0.35
	_env.fog_sky_affect = 0.62
	_env.fog_height = 6.0
	_env.fog_height_density = 0.035

	# Subtle filmic color grading
	_env.adjustment_enabled = true
	_env.adjustment_brightness = 1.0
	_env.adjustment_contrast = 1.04
	_env.adjustment_saturation = 1.02

	_world_env = WorldEnvironment.new()
	_world_env.name = "WorldEnvironment"
	_world_env.environment = _env
	add_child(_world_env)

	# Primary Shadow-Casting Sun / Moon DirectionalLight3D (single orthogonal shadow pass for < 400 mobile draw calls)
	_sun_light = DirectionalLight3D.new()
	_sun_light.name = "PrimaryDirectionalLight"
	_sun_light.shadow_enabled = true
	_sun_light.shadow_bias = 0.04
	_sun_light.shadow_normal_bias = 1.5
	_sun_light.shadow_blur = 1.2
	_sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun_light.directional_shadow_max_distance = 88.0
	_sun_light.directional_shadow_fade_start = 0.78
	add_child(_sun_light)

	# Subtle Sky-Bounce Fill DirectionalLight3D (no shadows — keeps shadow pockets rich, never pitch black)
	_fill_light = DirectionalLight3D.new()
	_fill_light.name = "SkyFillLight"
	_fill_light.shadow_enabled = false
	_fill_light.light_energy = 0.26
	_fill_light.light_color = Color(0.62, 0.74, 0.90)
	_fill_light.rotation_degrees = Vector3(-52.0, -135.0, 0.0)
	add_child(_fill_light)

	# Container & shared geometry/materials for parachute illumination flares
	_flare_container = Node3D.new()
	_flare_container.name = "IlluminationFlares"
	add_child(_flare_container)
	_init_flare_assets()


func _init_flare_assets() -> void:
	_flare_core_mesh = SphereMesh.new()
	_flare_core_mesh.radius = 0.26
	_flare_core_mesh.height = 0.52
	_flare_core_mesh.radial_segments = 10
	_flare_core_mesh.rings = 6

	_flare_halo_mesh = SphereMesh.new()
	_flare_halo_mesh.radius = 1.85
	_flare_halo_mesh.height = 3.70
	_flare_halo_mesh.radial_segments = 14
	_flare_halo_mesh.rings = 8

	_flare_chute_mesh = SphereMesh.new()
	_flare_chute_mesh.radius = 0.85
	_flare_chute_mesh.height = 0.55
	_flare_chute_mesh.radial_segments = 10
	_flare_chute_mesh.rings = 5

	_flare_cord_mesh = CylinderMesh.new()
	_flare_cord_mesh.top_radius = 0.015
	_flare_cord_mesh.bottom_radius = 0.015
	_flare_cord_mesh.height = 1.35
	_flare_cord_mesh.radial_segments = 5

	_flare_core_mat = StandardMaterial3D.new()
	_flare_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flare_core_mat.albedo_color = Color(6.2, 3.8, 1.15, 1.0)

	_flare_chute_mat = StandardMaterial3D.new()
	_flare_chute_mat.albedo_color = Color(0.26, 0.27, 0.20)
	_flare_chute_mat.roughness = 0.92


func apply_chapter_preset(chapter_id: String) -> void:
	_ensure_rig()
	clear_flares()
	_current_chapter_id = chapter_id
	_night_flare_timer = 0.0
	_night_flare_cycle_index = 0

	match chapter_id:
		"ch01_xa_mat_1977":
			# Monsoon Night: Deep indigo moonlit sky, cool silver-blue moonlight, moody mist, orange flares
			_sky_mat.sky_top_color = Color(0.025, 0.042, 0.105)
			_sky_mat.sky_horizon_color = Color(0.085, 0.125, 0.215)
			_sky_mat.sky_curve = 0.24
			_sky_mat.sky_energy_multiplier = 0.85
			_sky_mat.ground_bottom_color = Color(0.025, 0.032, 0.045)
			_sky_mat.ground_horizon_color = Color(0.065, 0.095, 0.145)
			_sky_mat.sun_angle_max = 12.0
			_sky_mat.sun_curve = 0.22

			_sun_light.light_color = Color(0.66, 0.78, 1.0)
			_sun_light.light_energy = 0.72
			_sun_light.rotation_degrees = Vector3(-38.0, -32.0, 0.0)
			_sun_light.shadow_opacity = 0.78

			_fill_light.light_color = Color(0.32, 0.44, 0.66)
			_fill_light.light_energy = 0.48
			_fill_light.rotation_degrees = Vector3(-55.0, 148.0, 0.0)

			_env.tonemap_exposure = 1.14
			_env.ambient_light_color = Color(0.20, 0.28, 0.42)
			_env.ambient_light_sky_contribution = 0.56
			_env.ambient_light_energy = 1.12

			_env.glow_intensity = 0.58
			_env.glow_bloom = 0.24
			_env.glow_hdr_threshold = 1.05

			_env.fog_enabled = true
			_env.fog_light_color = Color(0.12, 0.17, 0.26)
			_env.fog_light_energy = 0.92
			_env.fog_density = 0.0115
			_env.fog_aerial_perspective = 0.52
			_env.fog_sun_scatter = 0.22
			_env.fog_sky_affect = 0.78
			_env.fog_height = 5.5
			_env.fog_height_density = 0.055

			_env.adjustment_brightness = 1.04
			_env.adjustment_contrast = 1.08
			_env.adjustment_saturation = 0.96
			_sky_reflection_color = Color(0.18, 0.26, 0.40)

			# Spawn 2 slow-descending orange Battlefield illumination flares above the night border post
			spawn_illumination_flare(Vector3(-12.0, 23.0, -22.0), 30.0)
			spawn_illumination_flare(Vector3(16.0, 28.0, -48.0), 34.0)

		"ch02_lo_go_1977":
			# Golden Jungle Dawn: Warm amber-gold low-angle sun shafts, golden mist & dust haze
			_sky_mat.sky_top_color = Color(0.18, 0.31, 0.52)
			_sky_mat.sky_horizon_color = Color(0.88, 0.62, 0.36)
			_sky_mat.sky_curve = 0.16
			_sky_mat.sky_energy_multiplier = 1.05
			_sky_mat.ground_bottom_color = Color(0.14, 0.11, 0.08)
			_sky_mat.ground_horizon_color = Color(0.56, 0.42, 0.26)
			_sky_mat.sun_angle_max = 32.0
			_sky_mat.sun_curve = 0.12

			_sun_light.light_color = Color(1.0, 0.82, 0.56)
			_sun_light.light_energy = 1.85
			_sun_light.rotation_degrees = Vector3(-22.0, 48.0, 0.0)
			_sun_light.shadow_opacity = 0.88

			_fill_light.light_color = Color(0.54, 0.68, 0.82)
			_fill_light.light_energy = 0.28
			_fill_light.rotation_degrees = Vector3(-48.0, -132.0, 0.0)

			_env.tonemap_exposure = 0.98
			_env.ambient_light_color = Color(0.42, 0.38, 0.32)
			_env.ambient_light_sky_contribution = 0.80
			_env.ambient_light_energy = 0.68

			_env.glow_intensity = 0.48
			_env.glow_bloom = 0.20
			_env.glow_hdr_threshold = 1.15

			_env.fog_enabled = true
			_env.fog_light_color = Color(0.76, 0.58, 0.38)
			_env.fog_light_energy = 0.95
			_env.fog_density = 0.0095
			_env.fog_aerial_perspective = 0.55
			_env.fog_sun_scatter = 0.68
			_env.fog_sky_affect = 0.58
			_env.fog_height = 7.0
			_env.fog_height_density = 0.045

			_env.adjustment_brightness = 1.0
			_env.adjustment_contrast = 1.05
			_env.adjustment_saturation = 1.06
			_sky_reflection_color = Color(0.78, 0.60, 0.40)

		"ch03_ba_chuc_1978":
			# Smoky Overcast Morning: Desaturated ash-slate sky, diffused pale sun, battle smoke fog
			_sky_mat.sky_top_color = Color(0.24, 0.27, 0.30)
			_sky_mat.sky_horizon_color = Color(0.48, 0.46, 0.42)
			_sky_mat.sky_curve = 0.22
			_sky_mat.sky_energy_multiplier = 0.92
			_sky_mat.ground_bottom_color = Color(0.13, 0.12, 0.11)
			_sky_mat.ground_horizon_color = Color(0.32, 0.30, 0.27)
			_sky_mat.sun_angle_max = 38.0
			_sky_mat.sun_curve = 0.26

			_sun_light.light_color = Color(0.93, 0.90, 0.84)
			_sun_light.light_energy = 1.35
			_sun_light.rotation_degrees = Vector3(-44.0, 22.0, 0.0)
			_sun_light.shadow_opacity = 0.72

			_fill_light.light_color = Color(0.56, 0.58, 0.60)
			_fill_light.light_energy = 0.34
			_fill_light.rotation_degrees = Vector3(-58.0, -155.0, 0.0)

			_env.tonemap_exposure = 0.96
			_env.ambient_light_color = Color(0.36, 0.35, 0.33)
			_env.ambient_light_sky_contribution = 0.76
			_env.ambient_light_energy = 0.74

			_env.glow_intensity = 0.42
			_env.glow_bloom = 0.16
			_env.glow_hdr_threshold = 1.18

			_env.fog_enabled = true
			_env.fog_light_color = Color(0.38, 0.36, 0.32)
			_env.fog_light_energy = 0.88
			_env.fog_density = 0.0115
			_env.fog_aerial_perspective = 0.60
			_env.fog_sun_scatter = 0.28
			_env.fog_sky_affect = 0.72
			_env.fog_height = 6.5
			_env.fog_height_density = 0.055

			_env.adjustment_brightness = 0.99
			_env.adjustment_contrast = 1.07
			_env.adjustment_saturation = 0.84
			_sky_reflection_color = Color(0.44, 0.44, 0.42)

		"ch04_ben_soi_1978":
			# Crimson River Dusk: Dramatic Battlefield crimson-orange sunset glinting off Vam Co Dong
			_sky_mat.sky_top_color = Color(0.12, 0.12, 0.24)
			_sky_mat.sky_horizon_color = Color(0.88, 0.34, 0.17)
			_sky_mat.sky_curve = 0.14
			_sky_mat.sky_energy_multiplier = 1.02
			_sky_mat.ground_bottom_color = Color(0.11, 0.07, 0.06)
			_sky_mat.ground_horizon_color = Color(0.54, 0.26, 0.16)
			_sky_mat.sun_angle_max = 34.0
			_sky_mat.sun_curve = 0.11

			_sun_light.light_color = Color(1.0, 0.56, 0.30)
			_sun_light.light_energy = 1.75
			_sun_light.rotation_degrees = Vector3(-16.0, -58.0, 0.0)
			_sun_light.shadow_opacity = 0.88

			_fill_light.light_color = Color(0.42, 0.44, 0.66)
			_fill_light.light_energy = 0.30
			_fill_light.rotation_degrees = Vector3(-46.0, 122.0, 0.0)

			_env.tonemap_exposure = 0.98
			_env.ambient_light_color = Color(0.38, 0.26, 0.24)
			_env.ambient_light_sky_contribution = 0.76
			_env.ambient_light_energy = 0.68

			_env.glow_intensity = 0.52
			_env.glow_bloom = 0.22
			_env.glow_hdr_threshold = 1.12

			_env.fog_enabled = true
			_env.fog_light_color = Color(0.68, 0.36, 0.24)
			_env.fog_light_energy = 0.92
			_env.fog_density = 0.0098
			_env.fog_aerial_perspective = 0.56
			_env.fog_sun_scatter = 0.78
			_env.fog_sky_affect = 0.64
			_env.fog_height = 5.0
			_env.fog_height_density = 0.042

			_env.adjustment_brightness = 1.0
			_env.adjustment_contrast = 1.08
			_env.adjustment_saturation = 1.10
			_sky_reflection_color = Color(0.82, 0.40, 0.24)

		"ch05_phnom_penh_1979":
			# Heroic Dry-Season Liberation Morning: Crisp blue sky, bright warm sun, dusty amber haze
			_sky_mat.sky_top_color = Color(0.13, 0.35, 0.68)
			_sky_mat.sky_horizon_color = Color(0.72, 0.77, 0.82)
			_sky_mat.sky_curve = 0.17
			_sky_mat.sky_energy_multiplier = 1.08
			_sky_mat.ground_bottom_color = Color(0.20, 0.16, 0.12)
			_sky_mat.ground_horizon_color = Color(0.62, 0.56, 0.46)
			_sky_mat.sun_angle_max = 26.0
			_sky_mat.sun_curve = 0.14

			_sun_light.light_color = Color(1.0, 0.95, 0.85)
			_sun_light.light_energy = 1.95
			_sun_light.rotation_degrees = Vector3(-42.0, 35.0, 0.0)
			_sun_light.shadow_opacity = 0.86

			_fill_light.light_color = Color(0.56, 0.72, 0.92)
			_fill_light.light_energy = 0.30
			_fill_light.rotation_degrees = Vector3(-50.0, -145.0, 0.0)

			_env.tonemap_exposure = 0.96
			_env.ambient_light_color = Color(0.45, 0.48, 0.52)
			_env.ambient_light_sky_contribution = 0.82
			_env.ambient_light_energy = 0.66

			_env.glow_intensity = 0.45
			_env.glow_bloom = 0.18
			_env.glow_hdr_threshold = 1.18

			_env.fog_enabled = true
			_env.fog_light_color = Color(0.76, 0.72, 0.63)
			_env.fog_light_energy = 0.96
			_env.fog_density = 0.0068
			_env.fog_aerial_perspective = 0.48
			_env.fog_sun_scatter = 0.44
			_env.fog_sky_affect = 0.50
			_env.fog_height = 4.5
			_env.fog_height_density = 0.024

			_env.adjustment_brightness = 1.0
			_env.adjustment_contrast = 1.06
			_env.adjustment_saturation = 1.05
			_sky_reflection_color = Color(0.64, 0.74, 0.84)

		_:
			# Safe fallback to Golden Jungle Dawn
			apply_chapter_preset("ch02_lo_go_1977")


func spawn_illumination_flare(world_pos: Vector3, duration: float = 28.0) -> void:
	_ensure_rig()
	if not is_instance_valid(_flare_container):
		return

	# Respect strict mobile light budget by retiring oldest flare if cap reached
	while _active_flares.size() >= MAX_ACTIVE_FLARES:
		var oldest: IlluminationFlare = _active_flares[0]
		_active_flares.remove_at(0)
		if is_instance_valid(oldest.root):
			oldest.root.queue_free()

	var flare_root: Node3D = Node3D.new()
	flare_root.name = "Flare_%d" % _active_flares.size()
	flare_root.position = world_pos
	_flare_container.add_child(flare_root)

	# Bright incandescent flare core
	var core_mi: MeshInstance3D = MeshInstance3D.new()
	core_mi.mesh = _flare_core_mesh
	core_mi.material_override = _flare_core_mat
	core_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flare_root.add_child(core_mi)

	# Soft Fresnel volumetric orange halo (zero hard edges!)
	var halo_mat: ShaderMaterial = ShaderMaterial.new()
	halo_mat.shader = VOLUMETRIC_SMOKE_SHADER
	halo_mat.set_shader_parameter("smoke_color", Color(1.0, 0.60, 0.24, 1.0))
	halo_mat.set_shader_parameter("emission_color", Color(1.0, 0.46, 0.12, 1.0))
	halo_mat.set_shader_parameter("emission_strength", 3.4)
	halo_mat.set_shader_parameter("opacity", 0.56)
	halo_mat.set_shader_parameter("billow_speed", 1.1)
	halo_mat.set_shader_parameter("edge_softness", 2.1)
	halo_mat.set_shader_parameter("displace_amount", 0.14)
	halo_mat.set_shader_parameter("phase_offset", randf() * 20.0)

	var halo_mi: MeshInstance3D = MeshInstance3D.new()
	halo_mi.mesh = _flare_halo_mesh
	halo_mi.material_override = halo_mat
	halo_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flare_root.add_child(halo_mi)

	# Parachute canopy & suspension cord above flare
	var cord_mi: MeshInstance3D = MeshInstance3D.new()
	cord_mi.mesh = _flare_cord_mesh
	cord_mi.material_override = _flare_chute_mat
	cord_mi.position = Vector3(0.0, 0.85, 0.0)
	cord_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flare_root.add_child(cord_mi)

	var chute_mi: MeshInstance3D = MeshInstance3D.new()
	chute_mi.mesh = _flare_chute_mesh
	chute_mi.material_override = _flare_chute_mat
	chute_mi.position = Vector3(0.0, 1.65, 0.0)
	chute_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flare_root.add_child(chute_mi)

	# Warm orange flickering OmniLight3D (shadows disabled on mobile so only primary DirectionalLight casts shadows)
	var omni: OmniLight3D = OmniLight3D.new()
	omni.light_color = Color(1.0, 0.54, 0.18)
	omni.light_energy = 9.5
	omni.omni_range = 72.0
	omni.omni_attenuation = 1.05
	omni.shadow_enabled = false
	flare_root.add_child(omni)

	var inst: IlluminationFlare = IlluminationFlare.new()
	inst.root = flare_root
	inst.light = omni
	inst.halo_mesh = halo_mi
	inst.halo_mat = halo_mat
	inst.core_mesh = core_mi
	inst.age = 0.0
	inst.duration = maxf(duration, 4.0)
	inst.base_energy = 9.5
	inst.descent_speed = randf_range(0.68, 0.95)
	inst.sway_phase = randf() * TAU
	inst.sway_freq = randf_range(0.75, 1.15)
	inst.drift_vel = Vector2(randf_range(-0.45, 0.45), randf_range(-0.35, 0.35))
	inst.anchor_xz = Vector2(world_pos.x, world_pos.z)
	_active_flares.append(inst)


func clear_flares() -> void:
	for inst in _active_flares:
		if is_instance_valid(inst.root):
			inst.root.queue_free()
	_active_flares.clear()


func _process(delta: float) -> void:
	if _active_flares.size() > 0:
		var idx: int = _active_flares.size() - 1
		while idx >= 0:
			var f: IlluminationFlare = _active_flares[idx]
			f.age += delta
			if f.age >= f.duration or not is_instance_valid(f.root):
				if is_instance_valid(f.root):
					f.root.queue_free()
				_active_flares.remove_at(idx)
				idx -= 1
				continue

			# Smooth parachute descent, pendulum swing, and horizontal monsoon wind drift
			var pos: Vector3 = f.root.position
			pos.y = maxf(pos.y - f.descent_speed * delta, 2.5)
			f.anchor_xz += f.drift_vel * delta
			var sway: float = sin(f.age * f.sway_freq + f.sway_phase)
			pos.x = f.anchor_xz.x + sway * 1.15
			pos.z = f.anchor_xz.y + cos(f.age * f.sway_freq * 0.72 + f.sway_phase) * 0.85
			f.root.position = pos
			f.root.rotation.z = sway * 0.14

			# Ignition ramp-in (0.4s) + organic flare sputter flicker + smooth burn-out fade (last 3.2s)
			var fade_in: float = clampf(f.age / 0.45, 0.0, 1.0)
			var remaining: float = f.duration - f.age
			var fade_out: float = clampf(remaining / 3.2, 0.0, 1.0)
			var flicker: float = 0.86 + 0.10 * sin(f.age * 17.3 + f.sway_phase) + 0.06 * sin(f.age * 31.7)
			var envelope: float = fade_in * fade_out * flicker

			if is_instance_valid(f.light):
				f.light.light_energy = f.base_energy * envelope
			if f.halo_mat != null:
				f.halo_mat.set_shader_parameter("opacity", 0.56 * fade_in * fade_out)
				f.halo_mat.set_shader_parameter("emission_strength", 3.4 * envelope)
			if is_instance_valid(f.core_mesh):
				var core_s: float = maxf(0.15, envelope)
				f.core_mesh.scale = Vector3(core_s, core_s, core_s)

			idx -= 1

	# Keep Monsoon Night (Ch01) dramatically illuminated by periodically launching fresh flares
	if _current_chapter_id == "ch01_xa_mat_1977":
		_night_flare_timer += delta
		if _night_flare_timer >= CH01_FLARE_RELAUNCH_INTERVAL and _active_flares.size() < 2:
			_night_flare_timer = 0.0
			_night_flare_cycle_index += 1
			var side: float = -1.0 if (_night_flare_cycle_index % 2 == 0) else 1.0
			var spawn_pos: Vector3 = Vector3(side * randf_range(10.0, 18.0), randf_range(23.0, 29.0), randf_range(-52.0, -18.0))
			spawn_illumination_flare(spawn_pos, 30.0)


func get_world_environment() -> WorldEnvironment:
	_ensure_rig()
	return _world_env


func get_sun_light() -> DirectionalLight3D:
	_ensure_rig()
	return _sun_light


func get_fill_light() -> DirectionalLight3D:
	_ensure_rig()
	return _fill_light


func get_current_chapter_id() -> String:
	return _current_chapter_id


func get_sky_reflection_color() -> Color:
	return _sky_reflection_color


func get_active_flare_count() -> int:
	return _active_flares.size()
