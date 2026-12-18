class_name EnvironmentLighting
extends Node3D

# Photorealistic AAA ACES Filmic Environment Lighting & Poly Haven HDRI Sky Controller
# Manages WorldEnvironment, PanoramaSkyMaterial (with ProceduralSkyMaterial fallback),
# SSAO/ACES post-FX, mobile-safe Orthogonal DirectionalLight3D rig, and horizon-matched
# exponential height fog across all campaign chapters and the Thao Truong sandbox.
# Zero parachute illumination flares across all chapters.

const HDRI_CH00_THAO_TRUONG: String = "res://assets/hdri/ch05_clear_morning.hdr"
const HDRI_CH01_NIGHT_MONSOON: String = "res://assets/hdri/ch01_night_monsoon.hdr"
const HDRI_CH02_JUNGLE_DAWN: String = "res://assets/hdri/ch02_jungle_dawn.hdr"
const HDRI_CH03_OVERCAST_MORNING: String = "res://assets/hdri/ch03_overcast_morning.hdr"
const HDRI_CH04_CRIMSON_DUSK: String = "res://assets/hdri/ch04_crimson_dusk.hdr"
const HDRI_CH05_CLEAR_MORNING: String = "res://assets/hdri/ch05_clear_morning.hdr"
const FIRELIGHT_COLOR_2300K: Color = Color(1.0, 0.48, 0.16)
const FIRELIGHT_EMBER_COLOR: Color = Color(0.95, 0.34, 0.10)
const FIRELIGHT_EMBER_RADIUS_M: float = 10.0
const FIRELIGHT_FADE_TO_EMBER_SEC: float = 2.0
const FIRELIGHT_EMBER_TAIL_SEC: float = 6.5

var _world_env: WorldEnvironment = null
var _env: Environment = null
var _sky: Sky = null
var _panorama_sky_mat: PanoramaSkyMaterial = null
var _fallback_sky_mat: ProceduralSkyMaterial = null
var _sun_light: DirectionalLight3D = null
var _fill_light: DirectionalLight3D = null
var _firelight_node: OmniLight3D = null
var _wartime_lut_tex: ImageTexture3D = null
var _wartime_lut_size: int = 0

var _firelight_active: bool = false
var _firelight_elapsed: float = 0.0
var _firelight_blaze_duration: float = 3.5
var _firelight_max_radius: float = 38.0

var _dawn_active: bool = false
var _dawn_elapsed: float = 0.0
var _dawn_duration: float = 12.0
var _dawn_progress: float = 0.0
var _dawn_start: Dictionary = {}

var _hdri_cache: Dictionary = {}
var _base_hdri_path: String = ""
var _active_hdri_path: String = ""
var _last_sky_energy_mult: float = 0.88
var _last_sky_yaw_deg: float = 0.0
var _last_fallback_top: Color = Color(0.18, 0.31, 0.52)
var _last_fallback_horizon: Color = Color(0.88, 0.62, 0.36)
var _last_fallback_ground_bottom: Color = Color(0.14, 0.11, 0.08)
var _last_fallback_ground_horizon: Color = Color(0.56, 0.42, 0.26)
var _current_chapter_id: String = ""
var _sky_reflection_color: Color = Color(0.55, 0.62, 0.68)
var _chapter_base_brightness: float = 1.0
var _rig_initialized: bool = false
var _signals_connected: bool = false


func _ready() -> void:
	_ensure_rig()
	_connect_event_bus()
	set_process(false)
	if _current_chapter_id.is_empty():
		apply_chapter_preset("ch02_lo_go_1977")
	else:
		apply_graphics_and_display_settings()


func _exit_tree() -> void:
	set_process(false)
	_disconnect_event_bus()
	_firelight_active = false
	_dawn_active = false
	_dawn_start.clear()
	if is_instance_valid(_firelight_node):
		_firelight_node.visible = false
		_firelight_node.light_energy = 0.0
	_firelight_node = null
	if _env != null:
		_env.adjustment_color_correction = null
	_wartime_lut_tex = null
	_wartime_lut_size = 0
	if _panorama_sky_mat != null:
		_panorama_sky_mat.panorama = null
	_hdri_cache.clear()
	_base_hdri_path = ""
	_active_hdri_path = ""


func _process(delta: float) -> void:
	if _firelight_active:
		_update_temporary_firelight(delta)
	if _dawn_active:
		_update_dawn_transition(delta)
	if not _firelight_active and not _dawn_active:
		set_process(false)


func _connect_event_bus() -> void:
	if _signals_connected or not is_inside_tree():
		return
	var tree: SceneTree = get_tree()
	if tree == null or tree.root == null:
		return
	var eb: Node = tree.root.get_node_or_null("EventBus")
	if eb == null:
		return
	if eb.has_signal("graphics_settings_changed") and not eb.is_connected("graphics_settings_changed", _on_graphics_settings_changed):
		eb.connect("graphics_settings_changed", _on_graphics_settings_changed)
	if eb.has_signal("display_settings_changed") and not eb.is_connected("display_settings_changed", _on_display_settings_changed):
		eb.connect("display_settings_changed", _on_display_settings_changed)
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
	var eb: Node = get_node_or_null("/root/EventBus") if is_inside_tree() else null
	if eb != null and is_instance_valid(eb):
		if eb.has_signal("graphics_settings_changed") and eb.is_connected("graphics_settings_changed", _on_graphics_settings_changed):
			eb.disconnect("graphics_settings_changed", _on_graphics_settings_changed)
		if eb.has_signal("display_settings_changed") and eb.is_connected("display_settings_changed", _on_display_settings_changed):
			eb.disconnect("display_settings_changed", _on_display_settings_changed)
		if eb.has_signal("dlc_hd_textures_toggled") and eb.is_connected("dlc_hd_textures_toggled", _on_dlc_hd_textures_toggled):
			eb.disconnect("dlc_hd_textures_toggled", _on_dlc_hd_textures_toggled)
		if eb.has_signal("dlc_pack_installed") and eb.is_connected("dlc_pack_installed", _on_dlc_pack_installed):
			eb.disconnect("dlc_pack_installed", _on_dlc_pack_installed)
		if eb.has_signal("dlc_pack_deleted") and eb.is_connected("dlc_pack_deleted", _on_dlc_pack_deleted):
			eb.disconnect("dlc_pack_deleted", _on_dlc_pack_deleted)
	_signals_connected = false


func _on_graphics_settings_changed(_preset: String) -> void:
	apply_graphics_and_display_settings()


func _on_display_settings_changed() -> void:
	apply_graphics_and_display_settings()


func _on_dlc_hd_textures_toggled(_enabled: bool) -> void:
	reload_hd_sky()


func _on_dlc_pack_installed(pack_id: String) -> void:
	if pack_id == GameConstants.DLC_PACK_HD_TEXTURES:
		reload_hd_sky()


func _on_dlc_pack_deleted(pack_id: String, _freed_bytes: int) -> void:
	if pack_id == GameConstants.DLC_PACK_HD_TEXTURES:
		reload_hd_sky()


func reload_hd_sky() -> bool:
	_ensure_rig()
	_hdri_cache.clear()
	if _base_hdri_path.is_empty():
		if not _current_chapter_id.is_empty():
			apply_chapter_preset(_current_chapter_id)
			return not _active_hdri_path.is_empty()
		return false
	_apply_chapter_sky(
		_base_hdri_path,
		_last_sky_energy_mult,
		_last_sky_yaw_deg,
		_last_fallback_top,
		_last_fallback_horizon,
		_last_fallback_ground_bottom,
		_last_fallback_ground_horizon
	)
	apply_graphics_and_display_settings()
	return not _active_hdri_path.is_empty()


func is_using_hd_hdri() -> bool:
	return _active_hdri_path.begins_with("res://assets/packs/pack_hd_textures/")


func apply_graphics_and_display_settings() -> void:
	_ensure_rig()
	var cs: Node = null
	if is_inside_tree():
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			cs = tree.root.get_node_or_null("CampaignState")

	var prof: Dictionary = GameConstants.get_graphics_preset_profile(GameConstants.GRAPHICS_PRESET_HIGH)
	var user_brightness: float = 1.0
	if cs != null:
		if cs.has_method("get_graphics_profile"):
			var raw_p: Variant = cs.call("get_graphics_profile")
			if raw_p is Dictionary:
				prof = raw_p as Dictionary
		elif "graphics_quality" in cs:
			prof = GameConstants.get_graphics_preset_profile(str(cs.get("graphics_quality")))
		if "brightness" in cs:
			user_brightness = clampf(float(cs.get("brightness")), GameConstants.MIN_BRIGHTNESS, GameConstants.MAX_BRIGHTNESS)

	if _sun_light != null:
		var shadows_en: bool = bool(prof.get("shadows_enabled", true))
		_sun_light.shadow_enabled = shadows_en
		if shadows_en:
			var sdist: float = float(prof.get("shadow_dist", 82.0))
			if sdist > 0.0:
				_sun_light.directional_shadow_max_distance = sdist

	if _env != null:
		_env.glow_enabled = bool(prof.get("glow_enabled", true))
		_env.adjustment_enabled = true
		_env.adjustment_brightness = _chapter_base_brightness * user_brightness


func _ensure_rig() -> void:
	if _rig_initialized:
		return
	_rig_initialized = true

	# Primary real Poly Haven HDRI PanoramaSkyMaterial (bilinear filtered for smooth sky dome)
	_panorama_sky_mat = PanoramaSkyMaterial.new()
	_panorama_sky_mat.filter = true
	_panorama_sky_mat.energy_multiplier = 0.88

	# Automatic defensive ProceduralSkyMaterial fallback if an HDRI asset is absent
	_fallback_sky_mat = ProceduralSkyMaterial.new()
	_fallback_sky_mat.sky_curve = 0.18
	_fallback_sky_mat.ground_curve = 0.08
	_fallback_sky_mat.sun_angle_max = 26.0
	_fallback_sky_mat.sun_curve = 0.14

	_sky = Sky.new()
	_sky.sky_material = _panorama_sky_mat
	_sky.radiance_size = Sky.RADIANCE_SIZE_128

	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.background_energy_multiplier = 1.0
	_env.sky = _sky
	_env.sky_rotation = Vector3.ZERO

	# Calibrated ACES Filmic Tonemapping (high-contrast photorealistic PBR response)
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_exposure = 0.96
	_env.tonemap_white = 6.5

	# Subtle Crisp HDR Glow (tracers, muzzle flashes, sparks & blasts — zero neon washout)
	_env.glow_enabled = true
	_env.glow_intensity = 0.36
	_env.glow_strength = 0.78
	_env.glow_bloom = 0.12
	_env.glow_hdr_threshold = 1.25
	_env.glow_hdr_scale = 1.45
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	# Mobile-safe Contact & Crevice Ambient Occlusion (enabled on Forward+ / Compatibility; 0 warnings on Forward Mobile)
	var ssao_supported: bool = _is_ssao_supported()
	_env.ssao_radius = 1.0
	_env.ssao_intensity = 1.35
	_env.ssao_power = 1.6
	_env.ssao_detail = 0.35
	_env.ssao_horizon = 0.08
	_env.ssao_sharpness = 0.88
	_env.ssao_light_affect = 0.12
	_env.ssao_enabled = ssao_supported

	# Image-Based Lighting (IBL) Ambient Sky Bounce from 128px HDRI radiance cubemap
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_sky_contribution = 0.80
	_env.ambient_light_energy = 0.58

	# Horizon-matched Exponential + Height Fog (zero Forward+ volumetric cost on Mobile)
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	_env.fog_density = 0.0078
	_env.fog_aerial_perspective = 0.50
	_env.fog_sun_scatter = 0.45
	_env.fog_sky_affect = 0.48
	_env.fog_height = 6.0
	_env.fog_height_density = 0.036

	# Warm-Muted Gritty Military Wartime Filmic Color Grading + 16x16x16 3D LUT (0 extra Draw Calls)
	_wartime_lut_tex = _create_wartime_color_lut(GameConstants.WARTIME_LUT_SIZE)
	_wartime_lut_size = GameConstants.WARTIME_LUT_SIZE if _wartime_lut_tex != null else 0
	_env.adjustment_enabled = true
	_env.adjustment_brightness = 1.0
	_env.adjustment_contrast = 1.09
	_env.adjustment_saturation = 0.82
	if _wartime_lut_tex != null:
		_env.adjustment_color_correction = _wartime_lut_tex

	_world_env = WorldEnvironment.new()
	_world_env.name = "WorldEnvironment"
	_world_env.environment = _env
	add_child(_world_env)

	# Primary Shadow-Casting Sun / Moon DirectionalLight3D (strict single orthogonal shadow pass)
	_sun_light = DirectionalLight3D.new()
	_sun_light.name = "PrimaryDirectionalLight"
	_sun_light.shadow_enabled = true
	_sun_light.shadow_bias = 0.035
	_sun_light.shadow_normal_bias = 1.4
	_sun_light.shadow_blur = 1.15
	_sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun_light.directional_shadow_max_distance = 82.0
	_sun_light.directional_shadow_fade_start = 0.78
	add_child(_sun_light)

	# Non-shadowing Sky-Bounce Fill DirectionalLight3D (lifts shadow crevices without flattening)
	_fill_light = DirectionalLight3D.new()
	_fill_light.name = "SkyFillLight"
	_fill_light.shadow_enabled = false
	_fill_light.light_energy = 0.24
	_fill_light.light_color = Color(0.56, 0.70, 0.88)
	_fill_light.rotation_degrees = Vector3(-52.0, -135.0, 0.0)
	add_child(_fill_light)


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


func _load_hdri_from_resolved_path(resolved_path: String) -> Texture2D:
	if resolved_path.is_empty():
		return null
	if _hdri_cache.has(resolved_path):
		var cached: Variant = _hdri_cache[resolved_path]
		if cached is Texture2D:
			return cached as Texture2D
		_hdri_cache.erase(resolved_path)
	if ResourceLoader.exists(resolved_path):
		var res: Resource = ResourceLoader.load(resolved_path)
		if res is Texture2D:
			var tex: Texture2D = res as Texture2D
			_hdri_cache[resolved_path] = tex
			return tex
	# Fallback for runtime-mounted .pck raw HDRI assets without baked .import metadata
	if FileAccess.file_exists(resolved_path):
		var img: Image = Image.new()
		if img.load(resolved_path) == OK and not img.is_empty():
			var dyn_tex: ImageTexture = ImageTexture.create_from_image(img)
			if dyn_tex != null:
				_hdri_cache[resolved_path] = dyn_tex
				return dyn_tex
	return null


func _load_hdri_cached(hdr_path: String) -> Texture2D:
	if hdr_path.is_empty():
		return null
	var resolved_path: String = _resolve_dlc_asset(hdr_path)
	var tex: Texture2D = _load_hdri_from_resolved_path(resolved_path)
	if tex != null:
		return tex
	if resolved_path != hdr_path:
		return _load_hdri_from_resolved_path(hdr_path)
	return null


func _apply_chapter_sky(
	hdr_path: String,
	energy_mult: float,
	sky_yaw_deg: float,
	fallback_top: Color,
	fallback_horizon: Color,
	fallback_ground_bottom: Color,
	fallback_ground_horizon: Color
) -> void:
	_base_hdri_path = hdr_path
	_last_sky_energy_mult = energy_mult
	_last_sky_yaw_deg = sky_yaw_deg
	_last_fallback_top = fallback_top
	_last_fallback_horizon = fallback_horizon
	_last_fallback_ground_bottom = fallback_ground_bottom
	_last_fallback_ground_horizon = fallback_ground_horizon

	var resolved_path: String = _resolve_dlc_asset(hdr_path)
	var active_path: String = resolved_path
	var hdr_tex: Texture2D = _load_hdri_from_resolved_path(resolved_path)
	if hdr_tex == null and resolved_path != hdr_path:
		active_path = hdr_path
		hdr_tex = _load_hdri_from_resolved_path(hdr_path)

	_sky.radiance_size = Sky.RADIANCE_SIZE_128
	if hdr_tex != null:
		_panorama_sky_mat.panorama = hdr_tex
		_panorama_sky_mat.energy_multiplier = energy_mult
		_panorama_sky_mat.filter = true
		_sky.sky_material = _panorama_sky_mat
		_env.sky_rotation = Vector3(0.0, deg_to_rad(sky_yaw_deg), 0.0)
		_active_hdri_path = active_path
	else:
		_fallback_sky_mat.sky_top_color = fallback_top
		_fallback_sky_mat.sky_horizon_color = fallback_horizon
		_fallback_sky_mat.sky_energy_multiplier = maxf(energy_mult, 0.75)
		_fallback_sky_mat.ground_bottom_color = fallback_ground_bottom
		_fallback_sky_mat.ground_horizon_color = fallback_ground_horizon
		_sky.sky_material = _fallback_sky_mat
		_env.sky_rotation = Vector3.ZERO
		_active_hdri_path = ""


func _is_ssao_supported() -> bool:
	var render_method: String = RenderingServer.get_current_rendering_method()
	return render_method == "forward_plus" or render_method == "gl_compatibility"


func _apply_shared_post_fx() -> void:
	_env.background_energy_multiplier = 1.0
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_white = 6.5

	_env.glow_enabled = true
	_env.glow_intensity = 0.36
	_env.glow_strength = 0.78
	_env.glow_bloom = 0.12
	_env.glow_hdr_threshold = 1.25
	_env.glow_hdr_scale = 1.45
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	_env.ssao_radius = 1.0
	_env.ssao_intensity = 1.35
	_env.ssao_power = 1.6
	_env.ssao_detail = 0.35
	_env.ssao_horizon = 0.08
	_env.ssao_sharpness = 0.88
	_env.ssao_light_affect = 0.12
	_env.ssao_enabled = _is_ssao_supported()

	_sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun_light.directional_shadow_max_distance = 82.0
	_sun_light.shadow_bias = 0.035
	_sun_light.shadow_normal_bias = 1.4
	_fill_light.shadow_enabled = false

	if _wartime_lut_tex == null:
		_wartime_lut_tex = _create_wartime_color_lut(GameConstants.WARTIME_LUT_SIZE)
		_wartime_lut_size = GameConstants.WARTIME_LUT_SIZE if _wartime_lut_tex != null else 0
	if _wartime_lut_tex != null:
		_env.adjustment_color_correction = _wartime_lut_tex


func _create_wartime_color_lut(lut_size: int = GameConstants.WARTIME_LUT_SIZE) -> ImageTexture3D:
	# Procedural 16x16x16 3D Filmic Wartime LUT (v3.10.5 Mobile-Readable Platoon / FMJ Grade):
	# - Mobile-readable shadow-lifting filmic tone curve (~+12% mid-shadow lift, soft highlight roll-off)
	# - Luma-neutral subtle cool-olive shadow tint (dark uniforms & interiors stay legible on iPhone)
	# - Warm dry-ochre / tungsten-amber sunlit highlights (+0.030 R, +0.014 G, -0.022 B)
	# - Pulls oversaturated lime green -> Indochina olive-moss & softens bright cyan -> dusty slate
	# - Keeps arterial crimson blood & warm orange muzzle flash rich and punchy
	var sz: int = maxi(lut_size, 4)
	var inv_max: float = 1.0 / float(sz - 1)
	var slices: Array[Image] = []
	slices.resize(sz)

	for z in range(sz):
		var b_in: float = float(z) * inv_max
		var slice_img: Image = Image.create_empty(sz, sz, false, Image.FORMAT_RGB8)
		for y in range(sz):
			var g_in: float = float(y) * inv_max
			for x in range(sz):
				var r_in: float = float(x) * inv_max

				var luma: float = 0.2126 * r_in + 0.7152 * g_in + 0.0722 * b_in
				var lifted: float = pow(maxf(luma, 0.0001), 0.91)
				var hi_roll: float = smoothstep(0.62, 1.0, luma)
				var target_luma: float = lerpf(lifted, luma, hi_roll * 0.65)
				var luma_scale: float = (target_luma / luma) if luma > 0.001 else 1.0

				var gr: float = clampf(r_in * luma_scale, 0.0, 1.0)
				var gg: float = clampf(g_in * luma_scale, 0.0, 1.0)
				var gb: float = clampf(b_in * luma_scale, 0.0, 1.0)

				# Pull bright lime/candy greens toward muted Indochina olive-moss
				var green_excess: float = maxf(gg - maxf(gr, gb), 0.0)
				if green_excess > 0.0:
					gr += green_excess * 0.14
					gg -= green_excess * 0.16
					gb -= green_excess * 0.04

				# Soften electric cyan / park sky blue toward humid dusty slate-horizon
				var blue_excess: float = maxf(gb - gr, 0.0)
				if blue_excess > 0.0:
					gr += blue_excess * 0.12
					gg += blue_excess * 0.03
					gb -= blue_excess * 0.15

				# Preserve arterial crimson blood & fiery muzzle-flash punch
				var warm_red: float = maxf(gr - maxf(gg * 0.92, gb), 0.0)
				if warm_red > 0.0:
					gr += warm_red * 0.045

				# Luma-neutral subtle cool-olive shadow tint (prevents black crush on mobile screens)
				var shadow_w: float = (1.0 - smoothstep(0.04, 0.28, luma)) * smoothstep(0.0, 0.05, luma)
				gr -= 0.006 * shadow_w
				gg += 0.004 * shadow_w
				gb += 0.002 * shadow_w

				# Highlight split-tone: warm dry-ochre / tungsten-amber sunlit highlights (luma > 0.52)
				var hi_w: float = smoothstep(0.52, 0.92, luma)
				gr += 0.030 * hi_w
				gg += 0.014 * hi_w
				gb -= 0.022 * hi_w

				slice_img.set_pixel(x, y, Color(clampf(gr, 0.0, 1.0), clampf(gg, 0.0, 1.0), clampf(gb, 0.0, 1.0), 1.0))
		slices[z] = slice_img

	var tex3d: ImageTexture3D = ImageTexture3D.new()
	var err: Error = tex3d.create(Image.FORMAT_RGB8, sz, sz, sz, false, slices)
	if err != OK:
		return null
	return tex3d


func apply_chapter_preset(chapter_id: String) -> void:
	_ensure_rig()
	_current_chapter_id = chapter_id
	_stop_temporary_firelight()
	_dawn_active = false
	_dawn_elapsed = 0.0
	_dawn_progress = 0.0
	_dawn_start.clear()
	set_process(false)
	_apply_shared_post_fx()

	match chapter_id:
		"ch00_thao_truong":
			# Ch00 Thao Truong - Mobile-Readable Humid Wartime Indochina Dry-Season Daylight (Platoon / FMJ Grade)
			_apply_chapter_sky(
				HDRI_CH00_THAO_TRUONG,
				0.96,
				24.0,
				Color(0.24, 0.34, 0.44),
				Color(0.72, 0.68, 0.58),
				Color(0.18, 0.14, 0.10),
				Color(0.56, 0.50, 0.40)
			)

			_sun_light.light_color = Color(1.0, 0.88, 0.70)
			_sun_light.light_energy = 2.18
			_sun_light.rotation_degrees = Vector3(-34.0, 38.0, 0.0)
			_sun_light.shadow_opacity = 0.76

			_fill_light.light_color = Color(0.66, 0.65, 0.58)
			_fill_light.light_energy = 0.40
			_fill_light.rotation_degrees = Vector3(-50.0, -142.0, 0.0)

			_env.background_energy_multiplier = 1.00
			_env.tonemap_exposure = 1.06
			_env.ambient_light_color = Color(0.42, 0.42, 0.36)
			_env.ambient_light_sky_contribution = 0.78
			_env.ambient_light_energy = 0.68

			_env.fog_enabled = true
			_env.fog_light_color = Color(0.66, 0.62, 0.52)
			_env.fog_light_energy = 0.88
			_env.fog_density = 0.0046
			_env.fog_aerial_perspective = 0.36
			_env.fog_sun_scatter = 0.42
			_env.fog_sky_affect = 0.26
			_env.fog_height = 4.2
			_env.fog_height_density = 0.016

			_chapter_base_brightness = 1.05
			_env.adjustment_brightness = _chapter_base_brightness
			_env.adjustment_contrast = 1.08
			_env.adjustment_saturation = 0.82
			_sky_reflection_color = Color(0.56, 0.58, 0.54)

		"ch01_xa_mat_1977":
			# Ch01 Xa Mat 1977 - Grim Heavy Monsoon Night: Silver-Blue Moonlight, Zero Flares, Clean 65m Silhouettes
			_apply_chapter_sky(
				HDRI_CH01_NIGHT_MONSOON,
				0.94,
				-68.0,
				Color(0.036, 0.058, 0.115),
				Color(0.110, 0.155, 0.235),
				Color(0.024, 0.032, 0.046),
				Color(0.078, 0.112, 0.170)
			)

			# Cool silver-blue directional moonlight preserving 65m enemy legibility on iPhone screens
			_sun_light.light_color = Color(0.608, 0.706, 0.847)
			_sun_light.light_energy = 1.15
			_sun_light.rotation_degrees = Vector3(-40.0, -34.0, 0.0)
			_sun_light.shadow_opacity = 0.66

			_fill_light.light_color = Color(0.34, 0.44, 0.62)
			_fill_light.light_energy = 0.48
			_fill_light.rotation_degrees = Vector3(-56.0, 146.0, 0.0)

			_env.background_energy_multiplier = 0.66
			_env.tonemap_exposure = 1.24
			_env.ambient_light_color = Color(0.22, 0.30, 0.44)
			_env.ambient_light_sky_contribution = 0.64
			_env.ambient_light_energy = 0.58

			# Damp monsoon slate mist keeping enemy silhouettes unmistakable out to 65m
			_env.fog_enabled = true
			_env.fog_light_color = Color(0.14, 0.19, 0.27)
			_env.fog_light_energy = 0.90
			_env.fog_density = 0.0074
			_env.fog_aerial_perspective = 0.44
			_env.fog_sun_scatter = 0.26
			_env.fog_sky_affect = 0.46
			_env.fog_height = 4.4
			_env.fog_height_density = 0.028

			_chapter_base_brightness = 1.08
			_env.adjustment_brightness = _chapter_base_brightness
			_env.adjustment_contrast = 1.08
			_env.adjustment_saturation = 0.78
			_sky_reflection_color = Color(0.20, 0.28, 0.40)

		"ch02_lo_go_1977":
			# Ch02 Lo Go 1977 - Smoky Warm Golden-Ochre Jungle Dawn (anti-clip sky dome, mobile-readable ground)
			_apply_chapter_sky(
				HDRI_CH02_JUNGLE_DAWN,
				0.74,
				84.0,
				Color(0.19, 0.26, 0.36),
				Color(0.80, 0.58, 0.34),
				Color(0.13, 0.10, 0.07),
				Color(0.50, 0.38, 0.24)
			)

			_sun_light.light_color = Color(1.0, 0.80, 0.52)
			_sun_light.light_energy = 2.15
			_sun_light.rotation_degrees = Vector3(-22.0, 48.0, 0.0)
			_sun_light.shadow_opacity = 0.72

			_fill_light.light_color = Color(0.56, 0.60, 0.62)
			_fill_light.light_energy = 0.46
			_fill_light.rotation_degrees = Vector3(-48.0, -132.0, 0.0)

			_env.background_energy_multiplier = 0.29
			_env.tonemap_exposure = 1.02
			_env.ambient_light_color = Color(0.46, 0.41, 0.34)
			_env.ambient_light_sky_contribution = 0.72
			_env.ambient_light_energy = 0.70

			_env.fog_enabled = true
			_env.fog_light_color = Color(0.62, 0.48, 0.34)
			_env.fog_light_energy = 0.60
			_env.fog_density = 0.0086
			_env.fog_aerial_perspective = 0.38
			_env.fog_sun_scatter = 0.28
			_env.fog_sky_affect = 0.12
			_env.fog_height = 6.2
			_env.fog_height_density = 0.036

			_chapter_base_brightness = 1.03
			_env.adjustment_brightness = _chapter_base_brightness
			_env.adjustment_contrast = 1.08
			_env.adjustment_saturation = 0.84
			_sky_reflection_color = Color(0.66, 0.54, 0.38)

		"ch03_ba_chuc_1978":
			# Ch03 Ba Chuc 1978 - Oppressive Ash-Heavy Smoky Overcast (dramatic ash clouds, readable HUD)
			_apply_chapter_sky(
				HDRI_CH03_OVERCAST_MORNING,
				0.68,
				-52.0,
				Color(0.22, 0.24, 0.26),
				Color(0.44, 0.42, 0.38),
				Color(0.12, 0.11, 0.10),
				Color(0.28, 0.26, 0.24)
			)

			_sun_light.light_color = Color(0.92, 0.88, 0.80)
			_sun_light.light_energy = 1.62
			_sun_light.rotation_degrees = Vector3(-42.0, 22.0, 0.0)
			_sun_light.shadow_opacity = 0.62

			_fill_light.light_color = Color(0.56, 0.57, 0.56)
			_fill_light.light_energy = 0.48
			_fill_light.rotation_degrees = Vector3(-58.0, -158.0, 0.0)

			_env.background_energy_multiplier = 0.26
			_env.tonemap_exposure = 1.03
			_env.ambient_light_color = Color(0.40, 0.39, 0.36)
			_env.ambient_light_sky_contribution = 0.70
			_env.ambient_light_energy = 0.76

			_env.fog_enabled = true
			_env.fog_light_color = Color(0.38, 0.36, 0.33)
			_env.fog_light_energy = 0.64
			_env.fog_density = 0.0104
			_env.fog_aerial_perspective = 0.52
			_env.fog_sun_scatter = 0.22
			_env.fog_sky_affect = 0.14
			_env.fog_height = 6.2
			_env.fog_height_density = 0.048

			_chapter_base_brightness = 1.03
			_env.adjustment_brightness = _chapter_base_brightness
			_env.adjustment_contrast = 1.09
			_env.adjustment_saturation = 0.78
			_sky_reflection_color = Color(0.40, 0.40, 0.38)

		"ch04_ben_soi_1978":
			# Ch04 Ben Soi 1978 - Heavy Burnished Amber-Rust Wartime Dusk (rich sunset gradient, cool twilight shadow fill)
			_apply_chapter_sky(
				HDRI_CH04_CRIMSON_DUSK,
				0.90,
				-74.0,
				Color(0.14, 0.14, 0.22),
				Color(0.80, 0.34, 0.18),
				Color(0.10, 0.07, 0.06),
				Color(0.48, 0.24, 0.15)
			)

			_sun_light.light_color = Color(1.0, 0.72, 0.46)
			_sun_light.light_energy = 2.32
			_sun_light.rotation_degrees = Vector3(-24.0, -48.0, 0.0)
			_sun_light.shadow_opacity = 0.42

			_fill_light.light_color = Color(0.58, 0.78, 0.88)
			_fill_light.light_energy = 1.06
			_fill_light.rotation_degrees = Vector3(-28.0, 122.0, 0.0)

			_env.background_energy_multiplier = 0.24
			_env.tonemap_exposure = 1.12
			_env.ambient_light_color = Color(0.56, 0.76, 0.84)
			_env.ambient_light_sky_contribution = 0.12
			_env.ambient_light_energy = 1.56

			_env.fog_enabled = true
			_env.fog_light_color = Color(0.62, 0.40, 0.26)
			_env.fog_light_energy = 0.70
			_env.fog_density = 0.0086
			_env.fog_aerial_perspective = 0.42
			_env.fog_sun_scatter = 0.34
			_env.fog_sky_affect = 0.14
			_env.fog_height = 4.8
			_env.fog_height_density = 0.034

			_chapter_base_brightness = 1.08
			_env.adjustment_brightness = _chapter_base_brightness
			_env.adjustment_contrast = 1.09
			_env.adjustment_saturation = 0.86
			_sky_reflection_color = Color(0.72, 0.42, 0.26)

		"ch05_phnom_penh_1979":
			# Ch05 Phnom Penh 1979 - Gritty Dusty Dry-Season Warfront Morning
			_apply_chapter_sky(
				HDRI_CH05_CLEAR_MORNING,
				0.96,
				0.0,
				Color(0.22, 0.31, 0.42),
				Color(0.70, 0.64, 0.52),
				Color(0.18, 0.14, 0.10),
				Color(0.56, 0.48, 0.38)
			)

			_sun_light.light_color = Color(1.0, 0.89, 0.72)
			_sun_light.light_energy = 2.18
			_sun_light.rotation_degrees = Vector3(-36.0, 35.0, 0.0)
			_sun_light.shadow_opacity = 0.76

			_fill_light.light_color = Color(0.64, 0.65, 0.60)
			_fill_light.light_energy = 0.40
			_fill_light.rotation_degrees = Vector3(-50.0, -145.0, 0.0)

			_env.background_energy_multiplier = 1.00
			_env.tonemap_exposure = 1.06
			_env.ambient_light_color = Color(0.42, 0.41, 0.36)
			_env.ambient_light_sky_contribution = 0.78
			_env.ambient_light_energy = 0.68

			_env.fog_enabled = true
			_env.fog_light_color = Color(0.68, 0.62, 0.50)
			_env.fog_light_energy = 0.86
			_env.fog_density = 0.0066
			_env.fog_aerial_perspective = 0.40
			_env.fog_sun_scatter = 0.46
			_env.fog_sky_affect = 0.28
			_env.fog_height = 4.5
			_env.fog_height_density = 0.024

			_chapter_base_brightness = 1.05
			_env.adjustment_brightness = _chapter_base_brightness
			_env.adjustment_contrast = 1.08
			_env.adjustment_saturation = 0.80
			_sky_reflection_color = Color(0.54, 0.56, 0.52)

		_:
			# Safe fallback to Golden Jungle Dawn
			apply_chapter_preset("ch02_lo_go_1977")
			return

	apply_graphics_and_display_settings()


# Legacy no-op compatibility stubs — parachute illumination flares are permanently disabled.
func spawn_illumination_flare(_world_pos: Vector3, _duration: float = 28.0) -> void:
	pass


func clear_flares() -> void:
	_stop_temporary_firelight()


# Stage B Natural Grounded Firelight (e.g., 3.5s watchtower collapse fire -> 10m ember; strictly NOT a parachute flare).
func trigger_temporary_firelight(world_pos: Vector3, duration_sec: float = 3.5, radius_m: float = 38.0) -> void:
	_ensure_rig()
	if not is_instance_valid(_firelight_node):
		_firelight_node = OmniLight3D.new()
		_firelight_node.name = "TemporaryFirelight"
		_firelight_node.shadow_enabled = false
		_firelight_node.omni_attenuation = 1.55
		add_child(_firelight_node)

	_firelight_blaze_duration = clampf(duration_sec, 0.5, 18.0)
	_firelight_max_radius = clampf(radius_m, 6.0, 64.0)
	_firelight_elapsed = 0.0
	_firelight_active = true

	var grounded_pos: Vector3 = Vector3(world_pos.x, world_pos.y + 1.8, world_pos.z)
	if _firelight_node.is_inside_tree():
		_firelight_node.global_position = grounded_pos
	else:
		_firelight_node.position = grounded_pos
	_firelight_node.light_color = FIRELIGHT_COLOR_2300K
	_firelight_node.omni_range = _firelight_max_radius
	_firelight_node.light_energy = 3.35
	_firelight_node.visible = true
	set_process(true)


func _stop_temporary_firelight() -> void:
	_firelight_active = false
	_firelight_elapsed = 0.0
	if is_instance_valid(_firelight_node):
		_firelight_node.visible = false
		_firelight_node.light_energy = 0.0


func _update_temporary_firelight(delta: float) -> void:
	if not is_instance_valid(_firelight_node):
		_firelight_active = false
		return
	_firelight_elapsed += maxf(delta, 0.0)
	var t: float = _firelight_elapsed
	var blaze_end: float = _firelight_blaze_duration
	var ember_settle_end: float = blaze_end + FIRELIGHT_FADE_TO_EMBER_SEC
	var total_end: float = ember_settle_end + FIRELIGHT_EMBER_TAIL_SEC

	# Smooth multi-harmonic natural wood-fire flicker
	var flicker: float = 1.0 + 0.14 * sin(t * 17.5) + 0.09 * sin(t * 29.3 + 1.1) + 0.05 * cos(t * 43.0)
	var target_range: float = _firelight_max_radius
	var target_energy: float = 3.35
	var target_color: Color = FIRELIGHT_COLOR_2300K

	if t <= blaze_end:
		var ramp_in: float = clampf(t / 0.18, 0.35, 1.0)
		target_range = _firelight_max_radius * lerpf(0.85, 1.0, ramp_in)
		target_energy = 3.35 * ramp_in * flicker
	elif t <= ember_settle_end:
		var k: float = clampf((t - blaze_end) / FIRELIGHT_FADE_TO_EMBER_SEC, 0.0, 1.0)
		var smooth_k: float = k * k * (3.0 - 2.0 * k)
		target_range = lerpf(_firelight_max_radius, FIRELIGHT_EMBER_RADIUS_M, smooth_k)
		target_energy = lerpf(3.20, 0.68, smooth_k) * lerpf(flicker, 0.96 + 0.06 * sin(t * 9.0), smooth_k)
		target_color = FIRELIGHT_COLOR_2300K.lerp(FIRELIGHT_EMBER_COLOR, smooth_k)
	elif t <= total_end:
		var ek: float = clampf((t - ember_settle_end) / FIRELIGHT_EMBER_TAIL_SEC, 0.0, 1.0)
		target_range = lerpf(FIRELIGHT_EMBER_RADIUS_M, 4.5, ek)
		target_energy = lerpf(0.68, 0.0, ek) * (0.94 + 0.06 * sin(t * 8.5))
		target_color = FIRELIGHT_EMBER_COLOR
	else:
		_stop_temporary_firelight()
		return

	_firelight_node.light_color = target_color
	_firelight_node.omni_range = maxf(target_range, 1.0)
	_firelight_node.light_energy = maxf(target_energy, 0.0)


# Stage B Closing Vignette 04:50 ICT Soft Misty Dawn Interpolation (clipped < 0.8%, mean ~0.40-0.48, 0 flares).
func begin_dawn_transition(duration_sec: float = 12.0) -> void:
	_ensure_rig()
	_dawn_duration = maxf(duration_sec, 0.05)
	_dawn_elapsed = 0.0
	_dawn_progress = 0.0
	_dawn_start = {
		"sun_color": _sun_light.light_color if _sun_light != null else Color(0.608, 0.706, 0.847),
		"sun_energy": _sun_light.light_energy if _sun_light != null else 1.15,
		"sun_rot": _sun_light.rotation_degrees if _sun_light != null else Vector3(-40.0, -34.0, 0.0),
		"fill_color": _fill_light.light_color if _fill_light != null else Color(0.34, 0.44, 0.62),
		"fill_energy": _fill_light.light_energy if _fill_light != null else 0.48,
		"bg_energy": _env.background_energy_multiplier if _env != null else 0.66,
		"exposure": _env.tonemap_exposure if _env != null else 1.24,
		"ambient_color": _env.ambient_light_color if _env != null else Color(0.22, 0.30, 0.44),
		"ambient_energy": _env.ambient_light_energy if _env != null else 0.58,
		"fog_color": _env.fog_light_color if _env != null else Color(0.14, 0.19, 0.27),
		"fog_energy": _env.fog_light_energy if _env != null else 0.90,
		"fog_density": _env.fog_density if _env != null else 0.0074,
		"fog_sky_affect": _env.fog_sky_affect if _env != null else 0.46,
		"fog_sun_scatter": _env.fog_sun_scatter if _env != null else 0.26,
		"glow_intensity": _env.glow_intensity if _env != null else 0.36,
		"glow_bloom": _env.glow_bloom if _env != null else 0.12,
		"brightness": _env.adjustment_brightness if _env != null else _chapter_base_brightness,
		"saturation": _env.adjustment_saturation if _env != null else 0.78,
		"sky_refl": _sky_reflection_color,
	}
	_dawn_active = true
	set_process(true)


func _update_dawn_transition(delta: float) -> void:
	_dawn_elapsed += maxf(delta, 0.0)
	var raw_t: float = clampf(_dawn_elapsed / maxf(_dawn_duration, 0.05), 0.0, 1.0)
	_dawn_progress = raw_t
	var t: float = raw_t * raw_t * (3.0 - 2.0 * raw_t)

	# Calibrated cool-warm misty 04:50 ICT pre-sunrise profile (prevents sky dome highlight clipping > 0.98)
	var target_sun_col: Color = Color(0.76, 0.74, 0.79)
	var target_sun_rot: Vector3 = Vector3(-28.0, -22.0, 0.0)
	var target_fill_col: Color = Color(0.42, 0.48, 0.58)
	var target_amb_col: Color = Color(0.28, 0.33, 0.42)
	var target_fog_col: Color = Color(0.21, 0.25, 0.31)
	var target_refl_col: Color = Color(0.30, 0.35, 0.44)

	if _sun_light != null:
		_sun_light.light_color = (_dawn_start.get("sun_color", Color(0.608, 0.706, 0.847)) as Color).lerp(target_sun_col, t)
		_sun_light.light_energy = lerpf(float(_dawn_start.get("sun_energy", 1.15)), 1.22, t)
		_sun_light.rotation_degrees = (_dawn_start.get("sun_rot", Vector3(-40.0, -34.0, 0.0)) as Vector3).lerp(target_sun_rot, t)
	if _fill_light != null:
		_fill_light.light_color = (_dawn_start.get("fill_color", Color(0.34, 0.44, 0.62)) as Color).lerp(target_fill_col, t)
		_fill_light.light_energy = lerpf(float(_dawn_start.get("fill_energy", 0.48)), 0.50, t)
	if _env != null:
		_env.background_energy_multiplier = lerpf(float(_dawn_start.get("bg_energy", 0.66)), 0.34, t)
		_env.tonemap_exposure = minf(lerpf(float(_dawn_start.get("exposure", 1.24)), 1.12, t), 1.16)
		_env.ambient_light_color = (_dawn_start.get("ambient_color", Color(0.22, 0.30, 0.44)) as Color).lerp(target_amb_col, t)
		_env.ambient_light_energy = lerpf(float(_dawn_start.get("ambient_energy", 0.58)), 0.56, t)
		_env.fog_light_color = (_dawn_start.get("fog_color", Color(0.14, 0.19, 0.27)) as Color).lerp(target_fog_col, t)
		_env.fog_light_energy = lerpf(float(_dawn_start.get("fog_energy", 0.90)), 0.78, t)
		_env.fog_density = lerpf(float(_dawn_start.get("fog_density", 0.0074)), 0.0068, t)
		_env.fog_sky_affect = lerpf(float(_dawn_start.get("fog_sky_affect", 0.46)), 0.30, t)
		_env.fog_sun_scatter = lerpf(float(_dawn_start.get("fog_sun_scatter", 0.26)), 0.14, t)
		_env.glow_intensity = lerpf(float(_dawn_start.get("glow_intensity", 0.36)), 0.20, t)
		_env.glow_bloom = lerpf(float(_dawn_start.get("glow_bloom", 0.12)), 0.06, t)
		_env.adjustment_brightness = lerpf(float(_dawn_start.get("brightness", _chapter_base_brightness)), 1.03, t)
		_env.adjustment_saturation = lerpf(float(_dawn_start.get("saturation", 0.78)), 0.80, t)
	_sky_reflection_color = (_dawn_start.get("sky_refl", _sky_reflection_color) as Color).lerp(target_refl_col, t)

	if raw_t >= 1.0:
		_dawn_active = false


func is_firelight_active() -> bool:
	return _firelight_active and is_instance_valid(_firelight_node) and _firelight_node.visible


func get_dawn_transition_progress() -> float:
	return _dawn_progress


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
	return 0


func get_active_hdri_path() -> String:
	return _active_hdri_path


func has_wartime_color_lut() -> bool:
	_ensure_rig()
	return _wartime_lut_tex != null and _env != null and _env.adjustment_color_correction == _wartime_lut_tex


func get_wartime_lut_size() -> int:
	_ensure_rig()
	return _wartime_lut_size if _wartime_lut_tex != null else 0


func get_chapter_grading_profile() -> Dictionary:
	_ensure_rig()
	return {
		"chapter_id": _current_chapter_id,
		"saturation": _env.adjustment_saturation if _env != null else 0.0,
		"contrast": _env.adjustment_contrast if _env != null else 0.0,
		"exposure": _env.tonemap_exposure if _env != null else 0.0,
		"has_lut": has_wartime_color_lut(),
		"lut_size": get_wartime_lut_size(),
	}
