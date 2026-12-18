class_name WeaponSystem
extends Node3D

# First-Person Viewmodel, Camera-Aligned Iron Sights ADS, Skeletal FPViewmodelAnimator,
# Physical Ballistic Firing, Fire-Mode Selector, Combined Grenades, Prone/Bipod Recoil & Shell Ejection

signal recoil_kick_applied(pitch_deg: float, yaw_deg: float)

const FPViewmodelAnimatorClass = preload("res://gameplay/FPViewmodelAnimator.gd")

const ADS_BLEND_SPEED: float = 11.5
const ADS_RAISE_RATE_SCALE: float = 0.45
const ADS_LOWER_RATE_SCALE: float = 0.55
const BARREL_HEAT_COOL_RATE: float = 0.24
const BARREL_HEAT_COOL_DELAY_SEC: float = 0.35
const BARREL_HEAT_SMOKE_THRESHOLD: float = 0.26
const GRENADE_THROW_COOLDOWN: float = 0.65
const GRENADE_RELEASE_WINDUP: float = 0.26
const MUZZLE_FLASH_DURATION: float = 0.068
const MUZZLE_SMOKE_DURATION: float = 0.45
const SPRINT_TO_FIRE_LOCKOUT: float = 0.24
const MAX_PENDING_CASING_SFX: int = 6

var weapon_slots: Array[String] = [
	GameConstants.WEAPON_AKM,
	GameConstants.WEAPON_B41,
	GameConstants.WEAPON_K54,
]
var current_slot: int = 0
var is_reloading: bool = false
var is_tactical_reload: bool = false
var is_inspecting: bool = false
var ads_weight: float = 0.0
var is_cover_mounted: bool = false
var bipod_deployed: bool = false

var current_fire_mode: int = GameConstants.FireMode.AUTO
var selected_grenade_type: int = GameConstants.GrenadeType.FRAG

var frag_count: int = 3
var max_frags: int = 4
var smoke_count: int = 2
var max_smokes: int = 3

var viewmodel_pivot: Node3D = null
var fp_animator: FPViewmodelAnimatorClass = null
var muzzle_point: Node3D = null
var eject_point: Node3D = null
var rear_vent_point: Node3D = null
var muzzle_light: OmniLight3D = null

var _fp_arms_node: Node3D = null
var _muzzle_flash_mesh: MeshInstance3D = null
var _muzzle_flash_shader_mat: ShaderMaterial = null
var _muzzle_smoke_mesh: MeshInstance3D = null
var _muzzle_smoke_mat: StandardMaterial3D = null
var _weapon_models: Dictionary = {} # weapon_id -> Node3D
var _ammo_store: Dictionary = {} # weapon_id -> {mag, reserve, mag_size, reserve_max}
var _weapon_fire_modes: Dictionary = {} # weapon_id -> int (GameConstants.FireMode)
var _shot_counters: Dictionary = {} # weapon_id -> int
var _fallback_stats: Dictionary = {}

var _fire_held: bool = false
var _semi_trigger_locked: bool = false
var _fired_during_current_press: bool = false
var _buffered_ads_tap_shot: bool = false
var _ads_tap_hold_timer: float = 0.0
var _ads_requested: bool = false
var _hold_ads_active: bool = false
var _last_emitted_ads: bool = false
var _prev_bipod_deployed: bool = false
var _actions_blocked: bool = false
var _signals_connected: bool = false

var _fire_cooldown: float = 0.0
var _reload_timer: float = 0.0
var _reload_duration: float = 1.0
var _auto_reload_timer: float = 0.0
var _draw_timer: float = 0.0
var _draw_duration: float = 0.55
var _inspect_timer: float = 0.0
var _inspect_duration: float = 2.4
var _throw_cooldown: float = 0.0
var _muzzle_flash_timer: float = 0.0
var _muzzle_flash_base_scale: float = 1.0
var _muzzle_flash_base_scale_vec: Vector3 = Vector3.ONE
var _muzzle_flash_peak_intensity: float = 1.2
var _muzzle_light_peak_energy: float = 4.2
var _muzzle_smoke_timer: float = 0.0
var _muzzle_smoke_duration: float = MUZZLE_SMOKE_DURATION
var _muzzle_smoke_alpha_peak: float = 0.42
var _muzzle_smoke_scale: float = 1.0
var _barrel_heat: float = 0.0
var _barrel_heat_cool_delay: float = 0.0
var _mortar_ready_ratio: float = 1.0
var _sprint_recovery_timer: float = 0.0

var _pending_grenade_type: int = -1
var _pending_grenade_timer: float = 0.0
var _pending_casing_sfx: Array[Dictionary] = []

# Movement, stance, lean & bandage telemetry
var _move_speed_ratio: float = 0.0
var _is_sprinting: bool = false
var _is_sliding: bool = false
var _is_grounded: bool = true
var _player_velocity: Vector3 = Vector3.ZERO
var _look_sway_offset: Vector2 = Vector2.ZERO
var _equip_dip: float = 0.0

var _player_stance: int = GameConstants.Stance.STANDING
var _player_lean_ratio: float = 0.0
var _player_bandaging: bool = false
var _player_bandage_progress: float = 0.0
var _mortar_active: bool = false

var _ballistics: ProjectileBallistics = null
var _vfx_manager: Node = null
var _mortar_designator: Node = null
var _player_exclude_rid: RID = RID()

var _cached_eb: Node = null
var _cached_audio: Node = null
var _cached_catalog: Node = null
var _cached_state: Node = null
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


func _catalog() -> Node:
	if not is_instance_valid(_cached_catalog):
		if not is_inside_tree():
			return null
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_catalog = tree.root.get_node_or_null("DataCatalog")
	return _cached_catalog


func _state() -> Node:
	if not is_instance_valid(_cached_state):
		if not is_inside_tree():
			return null
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_state = tree.root.get_node_or_null("CampaignState")
	return _cached_state


func _ready() -> void:
	_build_fallback_stats()
	_build_viewmodel_rig()
	_connect_signals()

	var cs: Node = _state()
	var prim: String = GameConstants.WEAPON_AKM
	var sec: String = GameConstants.WEAPON_B41
	if cs != null:
		var pv: Variant = cs.get("selected_primary_weapon")
		if pv != null and str(pv) != "":
			prim = str(pv)
		var sv: Variant = cs.get("selected_secondary_weapon")
		if sv != null and str(sv) != "":
			sec = str(sv)
	configure_loadout(prim, sec)


func _exit_tree() -> void:
	_disconnect_signals()
	_pending_casing_sfx.clear()
	_weapon_models.clear()
	_ammo_store.clear()
	_weapon_fire_modes.clear()
	_shot_counters.clear()
	_ballistics = null
	_vfx_manager = null
	_mortar_designator = null
	_cached_eb = null
	_cached_audio = null
	_cached_catalog = null
	_cached_state = null
	_audio_argc_cache.clear()
	_prev_bipod_deployed = false
	is_reloading = false
	is_tactical_reload = false
	is_inspecting = false
	_fired_during_current_press = false
	_buffered_ads_tap_shot = false
	_ads_tap_hold_timer = 0.0
	_auto_reload_timer = 0.0
	_draw_timer = 0.0
	_inspect_timer = 0.0
	_muzzle_flash_timer = 0.0
	_muzzle_smoke_timer = 0.0
	_barrel_heat = 0.0
	_barrel_heat_cool_delay = 0.0
	_muzzle_flash_shader_mat = null
	_muzzle_smoke_mat = null
	_muzzle_smoke_mesh = null


func _get_event_bus_signal_pairs() -> Array:
	return [
		["touch_fire_mode_pressed", _on_touch_fire_mode_pressed],
		["touch_grenade_throw_pressed", _on_touch_grenade_throw_pressed],
		["touch_grenade_cycle_pressed", _on_touch_grenade_cycle_pressed],
		["touch_ads_state", _on_touch_ads_state],
		["touch_ads_toggled", _on_touch_ads_toggled],
		["touch_inspect_pressed", _on_touch_inspect_pressed],
		["range_weapon_swap_requested", _on_range_weapon_swap_requested],
		["player_stance_changed", _on_player_stance_changed],
		["player_lean_changed", _on_player_lean_changed],
		["player_bandage_changed", _on_player_bandage_changed],
		["mortar_designator_toggled", _on_mortar_designator_toggled],
	]


func _connect_signals() -> void:
	if _signals_connected:
		return
	var eb: Node = _eb()
	if eb == null:
		return
	var pairs: Array = _get_event_bus_signal_pairs()
	for pair_item in pairs:
		var pair: Array = pair_item as Array
		var sig_name: String = str(pair[0])
		var cb: Callable = pair[1] as Callable
		if eb.has_signal(sig_name) and not eb.is_connected(sig_name, cb):
			eb.connect(sig_name, cb)
	_signals_connected = true


func _disconnect_signals() -> void:
	if not _signals_connected:
		return
	var eb: Node = _eb()
	if eb != null and is_instance_valid(eb):
		var pairs: Array = _get_event_bus_signal_pairs()
		for pair_item in pairs:
			var pair: Array = pair_item as Array
			var sig_name: String = str(pair[0])
			var cb: Callable = pair[1] as Callable
			if eb.has_signal(sig_name) and eb.is_connected(sig_name, cb):
				eb.disconnect(sig_name, cb)
	_signals_connected = false


func _build_viewmodel_rig() -> void:
	if viewmodel_pivot != null:
		return

	viewmodel_pivot = Node3D.new()
	viewmodel_pivot.name = "ViewmodelPivot"
	add_child(viewmodel_pivot)

	fp_animator = FPViewmodelAnimatorClass.new()
	fp_animator.name = "FPViewmodelAnimator"
	viewmodel_pivot.add_child(fp_animator)
	fp_animator.setup_arms()
	_fp_arms_node = fp_animator.get_arms_root()

	muzzle_point = Node3D.new()
	muzzle_point.name = "MuzzlePoint"
	viewmodel_pivot.add_child(muzzle_point)

	eject_point = Node3D.new()
	eject_point.name = "EjectPoint"
	viewmodel_pivot.add_child(eject_point)

	rear_vent_point = Node3D.new()
	rear_vent_point.name = "RearVentPoint"
	viewmodel_pivot.add_child(rear_vent_point)

	_setup_muzzle_flash()


func _setup_muzzle_flash() -> void:
	if not is_instance_valid(muzzle_point):
		return

	muzzle_light = OmniLight3D.new()
	muzzle_light.name = "MuzzleLight"
	muzzle_light.light_color = Color(1.0, 0.659, 0.267)
	muzzle_light.omni_range = 5.4
	muzzle_light.light_energy = 0.0
	muzzle_light.shadow_enabled = false
	muzzle_point.add_child(muzzle_light)

	_muzzle_flash_mesh = MeshInstance3D.new()
	_muzzle_flash_mesh.name = "MuzzleFlashStar"
	_muzzle_flash_mesh.mesh = _build_muzzle_flash_starburst_mesh()
	_muzzle_flash_shader_mat = null
	if ResourceLoader.exists(GameConstants.MUZZLE_FLASH_SHADER_PATH):
		var flash_shader: Shader = load(GameConstants.MUZZLE_FLASH_SHADER_PATH) as Shader
		if flash_shader != null:
			var smat: ShaderMaterial = ShaderMaterial.new()
			smat.shader = flash_shader
			smat.set_shader_parameter("u_flash_intensity", 0.0)
			smat.set_shader_parameter("u_seed", 0.0)
			smat.set_shader_parameter("u_core_color", Color(5.4, 4.7, 3.0, 1.0))
			smat.set_shader_parameter("u_outer_color", Color(3.4, 1.25, 0.20, 1.0))
			_muzzle_flash_shader_mat = smat
			_muzzle_flash_mesh.material_override = smat

	if _muzzle_flash_shader_mat == null:
		var fmat: StandardMaterial3D = StandardMaterial3D.new()
		fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fmat.vertex_color_use_as_albedo = true
		fmat.albedo_color = Color(2.6, 1.85, 0.78, 0.96)
		fmat.emission_enabled = true
		fmat.emission = Color(1.0, 0.66, 0.24)
		fmat.emission_energy_multiplier = 4.8
		fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		fmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		fmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_muzzle_flash_mesh.material_override = fmat

	_muzzle_flash_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_muzzle_flash_mesh.visible = false
	muzzle_point.add_child(_muzzle_flash_mesh)

	_muzzle_smoke_mesh = MeshInstance3D.new()
	_muzzle_smoke_mesh.name = "MuzzleSmokeWisp"
	_muzzle_smoke_mesh.mesh = _build_muzzle_smoke_wisp_mesh()
	_muzzle_smoke_mat = StandardMaterial3D.new()
	_muzzle_smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_muzzle_smoke_mat.vertex_color_use_as_albedo = true
	_muzzle_smoke_mat.albedo_color = Color(0.84, 0.82, 0.78, 0.0)
	_muzzle_smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_muzzle_smoke_mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	_muzzle_smoke_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_muzzle_smoke_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_muzzle_smoke_mesh.material_override = _muzzle_smoke_mat
	_muzzle_smoke_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_muzzle_smoke_mesh.visible = false
	muzzle_point.add_child(_muzzle_smoke_mesh)


func _build_muzzle_flash_starburst_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var col_core: Color = Color(1.0, 0.97, 0.85, 1.0)
	var col_edge: Color = Color(1.0, 0.56, 0.14, 0.92)
	var col_jet_core: Color = Color(1.0, 0.92, 0.72, 0.96)
	var col_jet_edge: Color = Color(1.0, 0.46, 0.10, 0.88)

	# 1 & 2. Two crossed longitudinal forward flame tongues along -Z (horizontal + vertical)
	# UV=(0.5, 0.5) placed close to muzzle root (z=-0.052) so shader core glows right at barrel exit
	# while turbulent FBM flame petals stretch 25cm forward along -Z with zero hard edges.
	var fwd_z_back: float = 0.024
	var fwd_z_core: float = -0.052
	var fwd_z_tip: float = -0.265
	var fwd_hw: float = 0.064
	var fwd_angles: Array[float] = [0.0, PI * 0.5]
	for ang in fwd_angles:
		var ax: Vector3 = Vector3(cos(ang), sin(ang), 0.0) * fwd_hw
		_push_uv_flame_quad(
			st,
			-ax + Vector3(0.0, 0.0, fwd_z_back),
			ax + Vector3(0.0, 0.0, fwd_z_back),
			ax * 1.12 + Vector3(0.0, 0.0, fwd_z_tip),
			-ax * 1.12 + Vector3(0.0, 0.0, fwd_z_tip),
			Vector3(0.0, 0.0, fwd_z_core),
			col_core,
			col_edge
		)

	# 3 & 4. Two asymmetric side muzzle-brake gas-jet plumes (slant compensator & side ports)
	var jet_specs: Array = [
		{"dir": Vector3(0.86, 0.42, -0.28).normalized(), "up": Vector3(-0.36, 0.90, 0.24).normalized(), "len": 0.155, "hw": 0.044, "z0": -0.022},
		{"dir": Vector3(-0.88, -0.34, -0.32).normalized(), "up": Vector3(0.28, -0.92, 0.26).normalized(), "len": 0.145, "hw": 0.042, "z0": -0.026},
	]
	for jspec_v in jet_specs:
		var js: Dictionary = jspec_v as Dictionary
		var jdir: Vector3 = js["dir"] as Vector3
		var jup: Vector3 = (js["up"] as Vector3) * float(js["hw"])
		var jlen: float = float(js["len"])
		var root_p: Vector3 = Vector3(0.0, 0.0, float(js["z0"])) - jdir * 0.014
		var core_p: Vector3 = Vector3(0.0, 0.0, float(js["z0"])) + jdir * (jlen * 0.26)
		var tip_p: Vector3 = Vector3(0.0, 0.0, float(js["z0"])) + jdir * jlen
		_push_uv_flame_quad(
			st,
			root_p - jup * 0.85,
			root_p + jup * 0.85,
			tip_p + jup * 1.15,
			tip_p - jup * 1.15,
			core_p,
			col_jet_core,
			col_jet_edge
		)

	# 5. Compact incandescent muzzle-crown star disc facing camera in XY plane
	var crown_r: float = 0.094
	var crown_z: float = -0.022
	_push_uv_flame_quad(
		st,
		Vector3(-crown_r, -crown_r, crown_z),
		Vector3(crown_r, -crown_r, crown_z),
		Vector3(crown_r, crown_r, crown_z),
		Vector3(-crown_r, crown_r, crown_z),
		Vector3(0.0, 0.0, crown_z - 0.008),
		col_core,
		col_edge
	)

	return st.commit()


func _build_muzzle_smoke_wisp_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var c_mid: Color = Color(0.86, 0.84, 0.80, 1.0)
	var c_out: Color = Color(0.74, 0.72, 0.68, 0.0)
	var hw: float = 0.048
	var hh: float = 0.068
	var planes: Array[float] = [0.0, PI * 0.5]
	for ang in planes:
		var ax: Vector3 = Vector3(cos(ang), 0.0, sin(ang)) * hw
		_push_uv_flame_quad(
			st,
			-ax + Vector3(0.0, -hh * 0.6, 0.0),
			ax + Vector3(0.0, -hh * 0.6, 0.0),
			ax * 1.25 + Vector3(0.0, hh, 0.0),
			-ax * 1.25 + Vector3(0.0, hh, 0.0),
			Vector3(0.0, hh * 0.15, 0.0),
			c_mid,
			c_out
		)
	return st.commit()


func _push_uv_flame_quad(
	st: SurfaceTool,
	p_bl: Vector3,
	p_br: Vector3,
	p_tr: Vector3,
	p_tl: Vector3,
	p_center: Vector3,
	c_center: Color,
	c_edge: Color
) -> void:
	var uv_c: Vector2 = Vector2(0.5, 0.5)
	var uv_bl: Vector2 = Vector2(0.0, 0.0)
	var uv_br: Vector2 = Vector2(1.0, 0.0)
	var uv_tr: Vector2 = Vector2(1.0, 1.0)
	var uv_tl: Vector2 = Vector2(0.0, 1.0)

	_push_flash_tri_uv(st, p_center, uv_c, c_center, p_bl, uv_bl, c_edge, p_br, uv_br, c_edge)
	_push_flash_tri_uv(st, p_center, uv_c, c_center, p_br, uv_br, c_edge, p_tr, uv_tr, c_edge)
	_push_flash_tri_uv(st, p_center, uv_c, c_center, p_tr, uv_tr, c_edge, p_tl, uv_tl, c_edge)
	_push_flash_tri_uv(st, p_center, uv_c, c_center, p_tl, uv_tl, c_edge, p_bl, uv_bl, c_edge)


func _push_flash_tri_uv(
	st: SurfaceTool,
	v0: Vector3,
	uv0: Vector2,
	c0: Color,
	v1: Vector3,
	uv1: Vector2,
	c1: Color,
	v2: Vector3,
	uv2: Vector2,
	c2: Color
) -> void:
	st.set_uv(uv0)
	st.set_color(c0)
	st.add_vertex(v0)
	st.set_uv(uv1)
	st.set_color(c1)
	st.add_vertex(v1)
	st.set_uv(uv2)
	st.set_color(c2)
	st.add_vertex(v2)


func _get_muzzle_flash_profile(w_id: String) -> Dictionary:
	match w_id:
		GameConstants.WEAPON_RPD:
			return {
				"scale": Vector3(1.24, 1.24, 1.28),
				"light_energy": 4.8,
				"light_color": Color(1.0, 0.68, 0.28),
				"core_color": Color(6.0, 5.2, 3.4, 1.0),
				"outer_color": Color(3.8, 1.35, 0.22, 1.0),
				"intensity": 1.38,
				"smoke_scale": 1.25,
			}
		GameConstants.WEAPON_K54:
			return {
				"scale": Vector3(0.64, 0.64, 0.72),
				"light_energy": 3.2,
				"light_color": Color(1.0, 0.72, 0.34),
				"core_color": Color(5.2, 4.8, 3.3, 1.0),
				"outer_color": Color(3.0, 1.35, 0.26, 1.0),
				"intensity": 1.05,
				"smoke_scale": 0.72,
			}
		GameConstants.WEAPON_M79:
			return {
				"scale": Vector3(0.88, 0.88, 0.78),
				"light_energy": 2.6,
				"light_color": Color(1.0, 0.58, 0.22),
				"core_color": Color(3.4, 2.4, 1.2, 1.0),
				"outer_color": Color(2.2, 0.82, 0.16, 1.0),
				"intensity": 0.78,
				"smoke_scale": 1.45,
			}
		GameConstants.WEAPON_B41:
			return {
				"scale": Vector3(1.52, 1.52, 1.60),
				"light_energy": 5.6,
				"light_color": Color(1.0, 0.62, 0.20),
				"core_color": Color(6.4, 5.1, 2.8, 1.0),
				"outer_color": Color(4.2, 1.15, 0.14, 1.0),
				"intensity": 1.55,
				"smoke_scale": 1.75,
			}
		_:
			return {
				"scale": Vector3(1.05, 1.05, 1.12),
				"light_energy": 4.2,
				"light_color": Color(1.0, 0.659, 0.267),
				"core_color": Color(5.4, 4.7, 3.0, 1.0),
				"outer_color": Color(3.4, 1.25, 0.20, 1.0),
				"intensity": 1.20,
				"smoke_scale": 1.0,
			}


func _reset_muzzle_vfx() -> void:
	_muzzle_flash_timer = 0.0
	_muzzle_smoke_timer = 0.0
	if is_instance_valid(muzzle_light):
		muzzle_light.light_energy = 0.0
	if is_instance_valid(_muzzle_flash_mesh):
		_muzzle_flash_mesh.visible = false
	if _muzzle_flash_shader_mat != null:
		_muzzle_flash_shader_mat.set_shader_parameter("u_flash_intensity", 0.0)
	if is_instance_valid(_muzzle_smoke_mesh):
		_muzzle_smoke_mesh.visible = false
	if _muzzle_smoke_mat != null:
		_muzzle_smoke_mat.albedo_color.a = 0.0


# ==============================================================================
# PUBLIC LOADOUT, EQUIP, FIRE MODE & GADGET API
# ==============================================================================

func configure_loadout(primary_id: String, secondary_id: String) -> void:
	_build_fallback_stats()
	_build_viewmodel_rig()

	var p_id: String = primary_id if not _get_weapon_stats(primary_id).is_empty() else GameConstants.WEAPON_AKM
	var s_id: String = secondary_id if not _get_weapon_stats(secondary_id).is_empty() else GameConstants.WEAPON_B41
	weapon_slots = [p_id, s_id, GameConstants.WEAPON_K54]

	_ammo_store.clear()
	_weapon_fire_modes.clear()
	_shot_counters.clear()
	for w_id in weapon_slots:
		var st: Dictionary = _get_weapon_stats(w_id)
		var mag_sz: int = maxi(int(st.get("mag_size", 30)), 1)
		var res_max: int = maxi(int(st.get("reserve_max", 90)), 0)
		_ammo_store[w_id] = {
			"mag": mag_sz,
			"reserve": res_max,
			"mag_size": mag_sz,
			"reserve_max": res_max,
		}
		var def_mode_str: String = str(st.get("default_fire_mode", "auto" if bool(st.get("automatic", true)) else "semi")).to_lower()
		_weapon_fire_modes[w_id] = GameConstants.FireMode.SEMI if def_mode_str == "semi" else GameConstants.FireMode.AUTO
		_shot_counters[w_id] = 0
		_ensure_weapon_model(w_id, st)

	is_reloading = false
	is_tactical_reload = false
	is_inspecting = false
	_reload_timer = 0.0
	_auto_reload_timer = 0.0
	_fired_during_current_press = false
	_buffered_ads_tap_shot = false
	_ads_tap_hold_timer = 0.0
	_barrel_heat = 0.0
	_barrel_heat_cool_delay = 0.0
	_draw_timer = 0.0
	_inspect_timer = 0.0
	_fire_cooldown = 0.0
	_reset_muzzle_vfx()
	_pending_grenade_type = -1
	_pending_grenade_timer = 0.0
	frag_count = 3
	smoke_count = 2
	selected_grenade_type = GameConstants.GrenadeType.FRAG
	bipod_deployed = false
	_prev_bipod_deployed = false
	current_slot = -1
	equip_slot(0)
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("gadget_counts_changed", frag_count, smoke_count, _mortar_ready_ratio)
		eb.emit_signal("weapon_grenade_selected", selected_grenade_type)


func equip_slot(slot_idx: int) -> void:
	if weapon_slots.is_empty():
		return
	var clamped_idx: int = clampi(slot_idx, 0, weapon_slots.size() - 1)
	if clamped_idx == current_slot and _weapon_models.has(weapon_slots[clamped_idx]):
		return

	var prev_slot: int = current_slot
	# Cancel any active reload, buffered tap or inspect safely on slot switch
	is_reloading = false
	is_tactical_reload = false
	_reload_timer = 0.0
	_auto_reload_timer = 0.0
	_buffered_ads_tap_shot = false
	_ads_tap_hold_timer = 0.0
	_fired_during_current_press = false
	_barrel_heat = 0.0
	_barrel_heat_cool_delay = 0.0
	_reset_muzzle_vfx()
	cancel_inspect()
	_fire_cooldown = 0.0
	_semi_trigger_locked = false
	bipod_deployed = false
	_prev_bipod_deployed = false

	current_slot = clamped_idx
	var w_id: String = get_current_weapon_id()
	var st: Dictionary = _get_weapon_stats(w_id)
	_draw_duration = maxf(float(st.get("draw_time", 0.55)), 0.15)
	if prev_slot >= 0 and prev_slot != clamped_idx:
		_draw_timer = _draw_duration
		_equip_dip = 0.0
		var au_eq: Node = _audio()
		if au_eq != null and au_eq.has_method("play_weapon_handling"):
			au_eq.call("play_weapon_handling", "equip", w_id)
	else:
		_draw_timer = 0.0
		_equip_dip = 0.0
	_ensure_weapon_model(w_id, st)

	var active_model: Node3D = null
	for key in _weapon_models.keys():
		var model_n: Node3D = _weapon_models[key] as Node3D
		if is_instance_valid(model_n):
			var is_cur: bool = (str(key) == w_id)
			model_n.visible = is_cur
			if is_cur:
				active_model = model_n

	if _weapon_fire_modes.has(w_id):
		current_fire_mode = int(_weapon_fire_modes[w_id])
	else:
		var def_fm: String = str(st.get("default_fire_mode", "auto" if bool(st.get("automatic", true)) else "semi")).to_lower()
		current_fire_mode = GameConstants.FireMode.SEMI if def_fm == "semi" else GameConstants.FireMode.AUTO
		_weapon_fire_modes[w_id] = current_fire_mode

	var ammo: Dictionary = _get_current_ammo_entry()
	var mag_cur: int = int(ammo.get("mag", 0))

	if is_instance_valid(fp_animator):
		fp_animator.set_arms_offset(_arr_to_vec3(st.get("arms_offset", [0.0, 0.0, 0.0]), Vector3.ZERO))
		fp_animator.bind_weapon(w_id, active_model, mag_cur <= 0, current_fire_mode)

	if is_instance_valid(muzzle_point):
		muzzle_point.position = _arr_to_vec3(st.get("muzzle_offset", [0.0, 0.0064, -0.5454]), Vector3(0.0, 0.0064, -0.5454))
	if is_instance_valid(eject_point):
		eject_point.position = _arr_to_vec3(st.get("eject_offset", [0.028, 0.018, -0.06]), Vector3(0.028, 0.018, -0.06))
	if is_instance_valid(rear_vent_point):
		rear_vent_point.position = _arr_to_vec3(st.get("rear_vent_offset", [0.0, 0.0, 0.48]), Vector3(0.0, 0.0, 0.48))

	var disp: String = str(st.get("display_name", w_id.to_upper()))
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal(
			"weapon_changed",
			w_id,
			disp,
			mag_cur,
			int(ammo.get("mag_size", 1)),
			int(ammo.get("reserve", 0))
		)
		eb.emit_signal("weapon_fire_mode_changed", w_id, current_fire_mode)
	if _last_emitted_ads:
		_last_emitted_ads = false
		if eb != null:
			eb.emit_signal("weapon_ads_changed", false, w_id)


func swap_active_weapon_direct(weapon_id: String) -> bool:
	if _actions_blocked or _is_player_bandaging_live() or _is_mortar_active_live():
		return false
	var player_n: Node = _get_player_node()
	if player_n != null:
		var downed_v: Variant = player_n.get("is_downed")
		if downed_v is bool and (downed_v as bool):
			return false

	_build_fallback_stats()
	_build_viewmodel_rig()
	var norm_id: String = weapon_id.strip_edges().to_lower()
	var st: Dictionary = _get_weapon_stats(norm_id)
	if st.is_empty():
		return false

	if weapon_slots.size() < 3:
		weapon_slots = [
			GameConstants.WEAPON_AKM,
			GameConstants.WEAPON_B41,
			GameConstants.WEAPON_K54,
		]

	var target_slot: int = 0
	match norm_id:
		GameConstants.WEAPON_AKM, GameConstants.WEAPON_RPD:
			target_slot = 0
		GameConstants.WEAPON_B41, GameConstants.WEAPON_M79:
			target_slot = 1
		GameConstants.WEAPON_K54:
			target_slot = 2
		_:
			target_slot = 0

	weapon_slots[target_slot] = norm_id
	current_slot = target_slot

	# Cancel active ADS completely across PlayerController & WeaponSystem so Toggle ADS never snaps back
	_ads_requested = false
	_hold_ads_active = false
	ads_weight = 0.0
	if player_n != null:
		if player_n.has_method("force_drop_ads"):
			player_n.call("force_drop_ads")
		elif player_n.has_method("_force_drop_ads"):
			player_n.call("_force_drop_ads")

	is_reloading = false
	is_tactical_reload = false
	_reload_timer = 0.0
	_auto_reload_timer = 0.0
	_buffered_ads_tap_shot = false
	_ads_tap_hold_timer = 0.0
	_fired_during_current_press = false
	_barrel_heat = 0.0
	_barrel_heat_cool_delay = 0.0
	_reset_muzzle_vfx()
	cancel_inspect()
	_fire_cooldown = 0.0
	_semi_trigger_locked = false
	bipod_deployed = false
	_prev_bipod_deployed = false

	var mag_sz: int = maxi(int(st.get("mag_size", 30)), 1)
	var res_max: int = maxi(int(st.get("reserve_max", 90)), 0)
	_ammo_store[norm_id] = {
		"mag": mag_sz,
		"reserve": res_max,
		"mag_size": mag_sz,
		"reserve_max": res_max,
	}
	var def_fm: String = str(st.get("default_fire_mode", "auto" if bool(st.get("automatic", true)) else "semi")).to_lower()
	current_fire_mode = GameConstants.FireMode.SEMI if def_fm == "semi" else GameConstants.FireMode.AUTO
	_weapon_fire_modes[norm_id] = current_fire_mode
	_shot_counters[norm_id] = 0

	_ensure_weapon_model(norm_id, st)
	var active_model: Node3D = null
	for key in _weapon_models.keys():
		var model_n: Node3D = _weapon_models[key] as Node3D
		if is_instance_valid(model_n):
			var is_cur: bool = (str(key) == norm_id)
			model_n.visible = is_cur
			if is_cur:
				active_model = model_n

	_draw_duration = maxf(float(st.get("draw_time", 0.55)), 0.15)
	_draw_timer = _draw_duration
	_equip_dip = 0.0

	var au_eq: Node = _audio()
	if au_eq != null and au_eq.has_method("play_weapon_handling"):
		au_eq.call("play_weapon_handling", "equip", norm_id)

	if is_instance_valid(fp_animator):
		fp_animator.set_arms_offset(_arr_to_vec3(st.get("arms_offset", [0.0, 0.0, 0.0]), Vector3.ZERO))
		fp_animator.bind_weapon(norm_id, active_model, false, current_fire_mode)

	if is_instance_valid(muzzle_point):
		muzzle_point.position = _arr_to_vec3(st.get("muzzle_offset", [0.0, 0.0064, -0.5454]), Vector3(0.0, 0.0064, -0.5454))
	if is_instance_valid(eject_point):
		eject_point.position = _arr_to_vec3(st.get("eject_offset", [0.028, 0.018, -0.06]), Vector3(0.028, 0.018, -0.06))
	if is_instance_valid(rear_vent_point):
		rear_vent_point.position = _arr_to_vec3(st.get("rear_vent_offset", [0.0, 0.0, 0.48]), Vector3(0.0, 0.0, 0.48))

	var disp: String = str(st.get("display_name", norm_id.to_upper()))
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("weapon_changed", norm_id, disp, mag_sz, mag_sz, res_max)
		eb.emit_signal("weapon_fire_mode_changed", norm_id, current_fire_mode)
	if _last_emitted_ads:
		_last_emitted_ads = false
		if eb != null:
			eb.emit_signal("weapon_ads_changed", false, norm_id)
	return true


func start_inspect() -> bool:
	if is_inspecting or is_reloading or _actions_blocked or _pending_grenade_type != -1:
		return false
	if _fire_held or _ads_requested or _hold_ads_active:
		return false
	if _is_player_sprinting_live() or _is_player_bandaging_live() or _is_mortar_active_live():
		return false

	var w_id: String = get_current_weapon_id()
	var st: Dictionary = _get_weapon_stats(w_id)
	_draw_timer = 0.0
	_inspect_duration = maxf(float(st.get("inspect_time", 2.4)), 0.5)
	_inspect_timer = _inspect_duration
	is_inspecting = true

	var au: Node = _audio()
	if au != null and au.has_method("play_weapon_handling"):
		au.call("play_weapon_handling", "ads_in", w_id)

	var eb: Node = _eb()
	if eb != null and eb.has_signal("weapon_inspect_started"):
		eb.emit_signal("weapon_inspect_started", w_id, _inspect_duration)
	return true


func cancel_inspect() -> void:
	is_inspecting = false
	_inspect_timer = 0.0


func toggle_fire_mode() -> void:
	if _actions_blocked or _is_player_bandaging_live() or _is_mortar_active_live():
		return
	var w_id: String = get_current_weapon_id()
	var st: Dictionary = _get_weapon_stats(w_id)
	if not bool(st.get("supports_fire_mode", false)):
		return
	cancel_inspect()

	if current_fire_mode == GameConstants.FireMode.AUTO:
		current_fire_mode = GameConstants.FireMode.SEMI
	else:
		current_fire_mode = GameConstants.FireMode.AUTO
	_weapon_fire_modes[w_id] = current_fire_mode
	_semi_trigger_locked = false

	var au: Node = _audio()
	if au != null and au.has_method("play_fire_selector"):
		au.call("play_fire_selector")
	if is_instance_valid(fp_animator):
		fp_animator.play_fire_mode_switch(current_fire_mode)
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("weapon_fire_mode_changed", w_id, current_fire_mode)


func get_fire_mode() -> int:
	return current_fire_mode


func cycle_grenade_type() -> void:
	if _actions_blocked:
		return
	if selected_grenade_type == GameConstants.GrenadeType.FRAG:
		selected_grenade_type = GameConstants.GrenadeType.SMOKE
	else:
		selected_grenade_type = GameConstants.GrenadeType.FRAG
	var au: Node = _audio()
	if au != null and au.has_method("play_ui_click"):
		au.call("play_ui_click")
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("weapon_grenade_selected", selected_grenade_type)


func get_selected_grenade_type() -> int:
	return selected_grenade_type


func throw_selected_grenade() -> bool:
	if _actions_blocked or _is_player_bandaging_live() or _is_mortar_active_live():
		return false
	if _throw_cooldown > 0.0 or _pending_grenade_type != -1:
		return false

	var throw_type: int = selected_grenade_type
	if throw_type == GameConstants.GrenadeType.FRAG and frag_count <= 0:
		if smoke_count > 0:
			throw_type = GameConstants.GrenadeType.SMOKE
		else:
			return false
	elif throw_type == GameConstants.GrenadeType.SMOKE and smoke_count <= 0:
		if frag_count > 0:
			throw_type = GameConstants.GrenadeType.FRAG
		else:
			return false

	# Cancel active reload, buffered tap or inspect safely if player commits to throwing a grenade
	cancel_inspect()
	_auto_reload_timer = 0.0
	cancel_buffered_ads_tap()
	if is_reloading:
		is_reloading = false
		is_tactical_reload = false
		_reload_timer = 0.0

	if throw_type == GameConstants.GrenadeType.FRAG:
		frag_count = maxi(frag_count - 1, 0)
	else:
		smoke_count = maxi(smoke_count - 1, 0)

	_throw_cooldown = GRENADE_THROW_COOLDOWN
	_pending_grenade_type = throw_type
	_pending_grenade_timer = GRENADE_RELEASE_WINDUP

	var au: Node = _audio()
	if au != null and au.has_method("play_grenade_pin"):
		au.call("play_grenade_pin")
	if is_instance_valid(fp_animator):
		fp_animator.play_grenade_throw(throw_type)

	# Auto-switch selected type if the thrown type hit 0 and the other type still has inventory
	var next_sel: int = throw_type
	if throw_type == GameConstants.GrenadeType.FRAG and frag_count == 0 and smoke_count > 0:
		next_sel = GameConstants.GrenadeType.SMOKE
	elif throw_type == GameConstants.GrenadeType.SMOKE and smoke_count == 0 and frag_count > 0:
		next_sel = GameConstants.GrenadeType.FRAG

	var eb: Node = _eb()
	if next_sel != selected_grenade_type:
		selected_grenade_type = next_sel
		if eb != null:
			eb.emit_signal("weapon_grenade_selected", selected_grenade_type)
	if eb != null:
		eb.emit_signal("gadget_counts_changed", frag_count, smoke_count, _mortar_ready_ratio)
	return true


func set_firing(active: bool) -> void:
	var was_held: bool = _fire_held
	_fire_held = active
	if active:
		if not was_held:
			_fired_during_current_press = false
			_semi_trigger_locked = false
		_ads_tap_hold_timer = 0.0
		cancel_inspect()
		_draw_timer = 0.0
	else:
		if (
			was_held
			and _is_auto_ads_on_fire_enabled()
			and not _fired_during_current_press
			and ads_weight < GameConstants.ADS_FIRE_READY_THRESHOLD
			and not _actions_blocked
			and not is_reloading
			and _draw_timer <= 0.0
			and _pending_grenade_type == -1
			and not _is_player_bandaging_live()
			and not _is_mortar_active_live()
			and not _is_player_sprinting_live()
			and not _is_player_downed_live()
		):
			var tap_entry: Dictionary = _get_current_ammo_entry()
			if int(tap_entry.get("mag", 0)) > 0:
				_buffered_ads_tap_shot = true
		_semi_trigger_locked = false


func set_ads(active: bool) -> void:
	_ads_requested = active
	if active:
		cancel_inspect()
	else:
		_hold_ads_active = false
		if not _fire_held:
			_buffered_ads_tap_shot = false
			_ads_tap_hold_timer = 0.0
	var effective: bool = _compute_effective_ads_request()
	if effective != _last_emitted_ads:
		_last_emitted_ads = effective
		var cur_wid: String = get_current_weapon_id()
		_play_ads_foley(effective, cur_wid)
		var eb: Node = _eb()
		if eb != null:
			eb.emit_signal("weapon_ads_changed", effective, cur_wid)


func is_actions_blocked() -> bool:
	return _actions_blocked


func set_actions_blocked(blocked: bool) -> void:
	_actions_blocked = blocked
	if blocked:
		_fire_held = false
		_fired_during_current_press = false
		_buffered_ads_tap_shot = false
		_ads_tap_hold_timer = 0.0
		_ads_requested = false
		_hold_ads_active = false
		_auto_reload_timer = 0.0
		cancel_inspect()
		if _last_emitted_ads:
			_last_emitted_ads = false
			var eb: Node = _eb()
			if eb != null:
				eb.emit_signal("weapon_ads_changed", false, get_current_weapon_id())


func set_movement_telemetry(
	speed_ratio: float,
	sprinting: bool,
	sliding: bool,
	grounded: bool,
	mounted: bool,
	player_vel: Vector3,
	look_delta: Vector2
) -> void:
	_move_speed_ratio = clampf(speed_ratio, 0.0, 1.5)
	_is_sprinting = sprinting
	_is_sliding = sliding
	_is_grounded = grounded
	is_cover_mounted = mounted
	_player_velocity = player_vel
	_look_sway_offset.x = clampf(_look_sway_offset.x - look_delta.x * 0.015, -0.045, 0.045)
	_look_sway_offset.y = clampf(_look_sway_offset.y + look_delta.y * 0.012, -0.035, 0.035)


func set_ballistics_ref(b: ProjectileBallistics) -> void:
	_ballistics = b


func set_player_exclude_rid(rid: RID) -> void:
	_player_exclude_rid = rid


func set_mortar_ready_ratio(ratio: float) -> void:
	var clamped: float = clampf(ratio, 0.0, 1.0)
	if absf(clamped - _mortar_ready_ratio) > 0.02:
		_mortar_ready_ratio = clamped
		var eb: Node = _eb()
		if eb != null:
			eb.emit_signal("gadget_counts_changed", frag_count, smoke_count, _mortar_ready_ratio)


func start_reload() -> void:
	_auto_reload_timer = 0.0
	cancel_buffered_ads_tap()
	if is_reloading or _actions_blocked or _is_player_bandaging_live() or _is_mortar_active_live() or _pending_grenade_type != -1:
		return
	var w_id: String = get_current_weapon_id()
	var ammo: Dictionary = _get_current_ammo_entry()
	var mag: int = int(ammo.get("mag", 0))
	var mag_size: int = int(ammo.get("mag_size", 1))
	var reserve: int = int(ammo.get("reserve", 0))
	if mag >= mag_size or reserve <= 0:
		return

	cancel_inspect()
	_draw_timer = 0.0

	var st: Dictionary = _get_weapon_stats(w_id)
	var supports_chamber: bool = bool(st.get("supports_chamber_round", false))
	is_tactical_reload = supports_chamber and (mag > 0)
	if is_tactical_reload:
		_reload_duration = maxf(float(st.get("reload_time_tac", st.get("reload_time", 2.0))), 0.25)
	else:
		_reload_duration = maxf(float(st.get("reload_time", 2.0)), 0.25)
	_reload_timer = _reload_duration
	is_reloading = true
	var eb: Node = _eb()
	if _last_emitted_ads:
		_last_emitted_ads = false
		if eb != null:
			eb.emit_signal("weapon_ads_changed", false, w_id)

	var au: Node = _audio()
	if au != null:
		au.call("play_reload", w_id)
	if eb != null:
		eb.emit_signal("weapon_reload_started", w_id, _reload_duration)


func throw_frag() -> bool:
	if _actions_blocked or _is_player_bandaging_live() or _is_mortar_active_live() or frag_count <= 0 or _throw_cooldown > 0.0:
		return false
	var ballistics: ProjectileBallistics = _resolve_ballistics()
	if ballistics == null:
		return false

	cancel_inspect()
	_auto_reload_timer = 0.0
	cancel_buffered_ads_tap()
	frag_count = maxi(frag_count - 1, 0)
	_throw_cooldown = GRENADE_THROW_COOLDOWN

	var au: Node = _audio()
	if au != null and au.has_method("play_grenade_pin"):
		au.call("play_grenade_pin")
	if is_instance_valid(fp_animator):
		fp_animator.play_grenade_throw(GameConstants.GrenadeType.FRAG)

	_spawn_thrown_grenade_projectile(ballistics, GameConstants.GrenadeType.FRAG)

	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("gadget_counts_changed", frag_count, smoke_count, _mortar_ready_ratio)
	return true


func throw_smoke() -> bool:
	if _actions_blocked or _is_player_bandaging_live() or _is_mortar_active_live() or smoke_count <= 0 or _throw_cooldown > 0.0:
		return false
	var ballistics: ProjectileBallistics = _resolve_ballistics()
	if ballistics == null:
		return false

	cancel_inspect()
	_auto_reload_timer = 0.0
	cancel_buffered_ads_tap()
	smoke_count = maxi(smoke_count - 1, 0)
	_throw_cooldown = GRENADE_THROW_COOLDOWN

	var au: Node = _audio()
	if au != null and au.has_method("play_grenade_pin"):
		au.call("play_grenade_pin")
	if is_instance_valid(fp_animator):
		fp_animator.play_grenade_throw(GameConstants.GrenadeType.SMOKE)

	_spawn_thrown_grenade_projectile(ballistics, GameConstants.GrenadeType.SMOKE)

	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("gadget_counts_changed", frag_count, smoke_count, _mortar_ready_ratio)
	return true


func resupply_ammo(ratio: float = 1.0) -> void:
	var r: float = clampf(ratio, 0.0, 1.0)
	for w_id in weapon_slots:
		if not _ammo_store.has(w_id):
			continue
		var entry: Dictionary = _ammo_store[w_id] as Dictionary
		var res_max: int = int(entry.get("reserve_max", 30))
		var cur_res: int = int(entry.get("reserve", 0))
		var add_amount: int = maxi(int(ceil(float(res_max) * r)), 1)
		entry["reserve"] = mini(cur_res + add_amount, res_max)
		_ammo_store[w_id] = entry

	if r >= 0.5:
		frag_count = mini(frag_count + 1, max_frags)
		smoke_count = mini(smoke_count + 1, max_smokes)

	var cur_id: String = get_current_weapon_id()
	var cur_ammo: Dictionary = _get_current_ammo_entry()
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal(
			"weapon_ammo_changed",
			cur_id,
			int(cur_ammo.get("mag", 0)),
			int(cur_ammo.get("mag_size", 1)),
			int(cur_ammo.get("reserve", 0))
		)
		eb.emit_signal("gadget_counts_changed", frag_count, smoke_count, _mortar_ready_ratio)


func export_checkpoint_state() -> Dictionary:
	return {
		"weapon_slots": weapon_slots.duplicate(),
		"current_slot": current_slot,
		"ammo_store": _ammo_store.duplicate(true),
		"fire_modes": _weapon_fire_modes.duplicate(true),
		"frags": frag_count,
		"smokes": smoke_count,
		"selected_grenade": selected_grenade_type,
	}


func restore_checkpoint_state(state_dict: Dictionary) -> bool:
	if state_dict.is_empty():
		return false

	_build_fallback_stats()
	_build_viewmodel_rig()

	# Cancel active reload, inspect, ADS, firing & pending grenade throw cleanly
	is_reloading = false
	is_tactical_reload = false
	_reload_timer = 0.0
	_auto_reload_timer = 0.0
	_buffered_ads_tap_shot = false
	_ads_tap_hold_timer = 0.0
	_fired_during_current_press = false
	_barrel_heat = 0.0
	_barrel_heat_cool_delay = 0.0
	_reset_muzzle_vfx()
	cancel_inspect()
	_fire_held = false
	_semi_trigger_locked = false
	_fire_cooldown = 0.0
	_pending_grenade_type = -1
	_pending_grenade_timer = 0.0
	_throw_cooldown = 0.0
	_draw_timer = 0.0
	_equip_dip = 0.0
	bipod_deployed = false
	_prev_bipod_deployed = false
	_ads_requested = false
	_hold_ads_active = false
	ads_weight = 0.0

	var default_slots: Array[String] = [
		GameConstants.WEAPON_AKM,
		GameConstants.WEAPON_B41,
		GameConstants.WEAPON_K54,
	]
	var restored_slots: Array[String] = default_slots.duplicate()
	var raw_slots: Variant = state_dict.get("weapon_slots", [])
	if raw_slots is Array:
		var slot_arr: Array = raw_slots as Array
		for idx in range(mini(slot_arr.size(), 3)):
			var cand_id: String = str(slot_arr[idx]).strip_edges().to_lower()
			if not cand_id.is_empty() and not _get_weapon_stats(cand_id).is_empty():
				restored_slots[idx] = cand_id
	weapon_slots = restored_slots

	_ammo_store.clear()
	_weapon_fire_modes.clear()
	_shot_counters.clear()

	var raw_ammo_v: Variant = state_dict.get("ammo_store", {})
	var raw_ammo: Dictionary = raw_ammo_v as Dictionary if raw_ammo_v is Dictionary else {}
	var raw_modes_v: Variant = state_dict.get("fire_modes", {})
	var raw_modes: Dictionary = raw_modes_v as Dictionary if raw_modes_v is Dictionary else {}

	var known_ids: Array[String] = []
	for w_id in weapon_slots:
		if not known_ids.has(w_id):
			known_ids.append(w_id)
	for extra_k in raw_ammo.keys():
		var ex_id: String = str(extra_k).strip_edges().to_lower()
		if not ex_id.is_empty() and not known_ids.has(ex_id) and not _get_weapon_stats(ex_id).is_empty():
			known_ids.append(ex_id)

	for w_id in known_ids:
		var st: Dictionary = _get_weapon_stats(w_id)
		var mag_sz: int = maxi(int(st.get("mag_size", 30)), 1)
		var res_max: int = maxi(int(st.get("reserve_max", 90)), 0)
		var max_mag_cap: int = mag_sz + (1 if bool(st.get("supports_chamber_round", false)) else 0)
		var saved_mag: int = mag_sz
		var saved_res: int = res_max
		if raw_ammo.has(w_id) and raw_ammo[w_id] is Dictionary:
			var ae: Dictionary = raw_ammo[w_id] as Dictionary
			saved_mag = clampi(int(ae.get("mag", mag_sz)), 0, max_mag_cap)
			saved_res = clampi(int(ae.get("reserve", res_max)), 0, res_max)
		_ammo_store[w_id] = {
			"mag": saved_mag,
			"reserve": saved_res,
			"mag_size": mag_sz,
			"reserve_max": res_max,
		}

		var def_fm_str: String = str(st.get("default_fire_mode", "auto" if bool(st.get("automatic", true)) else "semi")).to_lower()
		var def_fm: int = GameConstants.FireMode.SEMI if def_fm_str == "semi" else GameConstants.FireMode.AUTO
		var restored_fm: int = def_fm
		if bool(st.get("supports_fire_mode", false)) and raw_modes.has(w_id):
			var fm_raw: int = int(raw_modes[w_id])
			restored_fm = GameConstants.FireMode.SEMI if fm_raw == GameConstants.FireMode.SEMI else GameConstants.FireMode.AUTO
		_weapon_fire_modes[w_id] = restored_fm
		_shot_counters[w_id] = 0
		_ensure_weapon_model(w_id, st)

	frag_count = clampi(int(state_dict.get("frags", frag_count)), 0, max_frags)
	smoke_count = clampi(int(state_dict.get("smokes", smoke_count)), 0, max_smokes)
	var sel_g: int = int(state_dict.get("selected_grenade", selected_grenade_type))
	selected_grenade_type = GameConstants.GrenadeType.SMOKE if sel_g == GameConstants.GrenadeType.SMOKE else GameConstants.GrenadeType.FRAG

	var target_slot: int = clampi(int(state_dict.get("current_slot", 0)), 0, weapon_slots.size() - 1)
	current_slot = -1
	equip_slot(target_slot)

	var cur_id: String = get_current_weapon_id()
	var cur_ammo: Dictionary = _get_current_ammo_entry()
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal(
			"weapon_ammo_changed",
			cur_id,
			int(cur_ammo.get("mag", 0)),
			int(cur_ammo.get("mag_size", 1)),
			int(cur_ammo.get("reserve", 0))
		)
		eb.emit_signal("gadget_counts_changed", frag_count, smoke_count, _mortar_ready_ratio)
		eb.emit_signal("weapon_grenade_selected", selected_grenade_type)
	return true


func get_current_weapon_id() -> String:
	if current_slot < 0 or current_slot >= weapon_slots.size():
		return GameConstants.WEAPON_AKM
	return weapon_slots[current_slot]


func get_ammo_state() -> Dictionary:
	var w_id: String = get_current_weapon_id()
	var entry: Dictionary = _get_current_ammo_entry()
	return {
		"weapon_id": w_id,
		"mag": int(entry.get("mag", 0)),
		"mag_size": int(entry.get("mag_size", 1)),
		"reserve": int(entry.get("reserve", 0)),
		"is_reloading": is_reloading,
		"is_tactical_reload": is_reloading and is_tactical_reload,
		"is_inspecting": is_inspecting,
		"slot": current_slot,
		"frags": frag_count,
		"smokes": smoke_count,
		"fire_mode": current_fire_mode,
		"selected_grenade": selected_grenade_type,
		"bipod_deployed": bipod_deployed,
	}


func get_ads_fov() -> float:
	var st: Dictionary = _get_weapon_stats(get_current_weapon_id())
	return float(st.get("ads_fov", 54.0))


func get_ads_weight() -> float:
	return ads_weight


func get_viewmodel_animator() -> FPViewmodelAnimatorClass:
	return fp_animator


func get_muzzle_world_pos() -> Vector3:
	if is_instance_valid(muzzle_point):
		return muzzle_point.global_position
	return global_position + (-global_transform.basis.z * 0.5)


func get_eject_world_pos() -> Vector3:
	if is_instance_valid(eject_point):
		return eject_point.global_position
	return get_muzzle_world_pos()


func get_rear_vent_world_pos() -> Vector3:
	if is_instance_valid(rear_vent_point):
		return rear_vent_point.global_position
	return global_position + (global_transform.basis.z * 0.48)


func is_sprint_fire_locked() -> bool:
	return _is_player_sprinting_live() or _sprint_recovery_timer > 0.0


func is_firing_held() -> bool:
	return _fire_held


func is_tactical_reload_active() -> bool:
	return is_reloading and is_tactical_reload


func is_inspecting_weapon() -> bool:
	return is_inspecting


func is_drawing_weapon() -> bool:
	return _draw_timer > 0.0


func is_auto_reload_pending() -> bool:
	return _auto_reload_timer > 0.0


func is_ads_fire_ready() -> bool:
	if not _is_auto_ads_on_fire_enabled():
		return true
	return ads_weight >= GameConstants.ADS_FIRE_READY_THRESHOLD


func has_buffered_ads_tap_shot() -> bool:
	return _buffered_ads_tap_shot


func is_ads_tap_hold_active() -> bool:
	return _ads_tap_hold_timer > 0.0


func cancel_buffered_ads_tap() -> void:
	_buffered_ads_tap_shot = false
	_ads_tap_hold_timer = 0.0


func get_barrel_heat() -> float:
	return _barrel_heat


func has_volumetric_muzzle_flash() -> bool:
	if not is_instance_valid(_muzzle_flash_mesh) or not (_muzzle_flash_mesh.mesh is ArrayMesh):
		return false
	if _muzzle_flash_shader_mat != null and _muzzle_flash_shader_mat.shader != null:
		return is_instance_valid(_muzzle_smoke_mesh)
	return _muzzle_flash_mesh.material_override != null and is_instance_valid(_muzzle_smoke_mesh)


func notify_landing_impact(strength: float) -> void:
	if is_instance_valid(fp_animator):
		fp_animator.notify_landing_impact(strength)


# ==============================================================================
# FRAME UPDATE LOOPS
# ==============================================================================

func _physics_process(delta: float) -> void:
	if _fire_cooldown > 0.0:
		_fire_cooldown = maxf(_fire_cooldown - delta, 0.0)
	if _throw_cooldown > 0.0:
		_throw_cooldown = maxf(_throw_cooldown - delta, 0.0)
	if _draw_timer > 0.0:
		_draw_timer = maxf(_draw_timer - delta, 0.0)

	# Sprint-to-fire lockout tracking (0.24s authentic recovery from combat low-ready)
	var sprinting_now: bool = _is_player_sprinting_live()
	if sprinting_now:
		_sprint_recovery_timer = SPRINT_TO_FIRE_LOCKOUT
		cancel_buffered_ads_tap()
		if is_inspecting:
			cancel_inspect()
	elif _sprint_recovery_timer > 0.0:
		_sprint_recovery_timer = maxf(_sprint_recovery_timer - delta, 0.0)

	if _ads_tap_hold_timer > 0.0:
		_ads_tap_hold_timer = maxf(_ads_tap_hold_timer - delta, 0.0)

	if _barrel_heat_cool_delay > 0.0:
		_barrel_heat_cool_delay = maxf(_barrel_heat_cool_delay - delta, 0.0)
	elif _barrel_heat > 0.0:
		_barrel_heat = move_toward(_barrel_heat, 0.0, maxf(delta, 0.0) * BARREL_HEAT_COOL_RATE)

	# Keyboard fire-mode toggle (V) & weapon inspect (I)
	if not _actions_blocked and not _is_player_using_sim_input():
		if InputMap.has_action("fire_mode") and Input.is_action_just_pressed("fire_mode"):
			toggle_fire_mode()
		if InputMap.has_action("inspect_weapon") and Input.is_action_just_pressed("inspect_weapon"):
			start_inspect()

	if is_inspecting:
		if (
			is_reloading
			or _fire_held
			or _ads_requested
			or _hold_ads_active
			or _actions_blocked
			or _pending_grenade_type != -1
			or _is_player_bandaging_live()
			or _is_mortar_active_live()
		):
			cancel_inspect()
		else:
			_inspect_timer -= delta
			if _inspect_timer <= 0.0:
				cancel_inspect()

	# Pending animated grenade windup release (0.26s after pin pull)
	if _pending_grenade_type != -1:
		_pending_grenade_timer -= delta
		if _pending_grenade_timer <= 0.0:
			var g_type: int = _pending_grenade_type
			_pending_grenade_type = -1
			_pending_grenade_timer = 0.0
			var ballistics: ProjectileBallistics = _resolve_ballistics()
			if ballistics != null:
				_spawn_thrown_grenade_projectile(ballistics, g_type)

	# Delayed metallic shell casing bounce clink audio
	if not _pending_casing_sfx.is_empty():
		var au: Node = _audio()
		var idx: int = _pending_casing_sfx.size() - 1
		while idx >= 0:
			var item: Dictionary = _pending_casing_sfx[idx]
			var t_rem: float = float(item.get("timer", 0.0)) - delta
			item["timer"] = t_rem
			if t_rem <= 0.0:
				if au != null and au.has_method("play_shell_casing"):
					var c_pos: Vector3 = item.get("pos", global_position) as Vector3
					var item_wid: String = str(item.get("weapon_id", get_current_weapon_id()))
					var surf_mat: int = _detect_casing_ground_surface(c_pos)
					var argc: int = _get_audio_method_argc(au, "play_shell_casing")
					if argc >= 3:
						au.call("play_shell_casing", c_pos, surf_mat, item_wid)
					elif argc == 2:
						au.call("play_shell_casing", c_pos, surf_mat)
					else:
						au.call("play_shell_casing", c_pos)
				_pending_casing_sfx.remove_at(idx)
			idx -= 1

	# Update RPD bipod deployed state
	var w_id: String = get_current_weapon_id()
	var st: Dictionary = _get_weapon_stats(w_id)
	var cur_stance: int = _get_player_stance_live()
	var is_prone: bool = (cur_stance == GameConstants.Stance.PRONE)
	bipod_deployed = (
		bool(st.get("has_bipod", false))
		and (is_prone or is_cover_mounted)
		and not is_reloading
		and not sprinting_now
		and not _is_sliding
	)
	if bipod_deployed and not _prev_bipod_deployed:
		var au_bp: Node = _audio()
		if au_bp != null and au_bp.has_method("play_weapon_handling"):
			au_bp.call("play_weapon_handling", "bipod_deploy", w_id)
	_prev_bipod_deployed = bipod_deployed

	if is_reloading:
		_reload_timer -= delta
		if _reload_timer <= 0.0:
			_complete_reload()

	if _buffered_ads_tap_shot:
		var tap_ammo: Dictionary = _get_current_ammo_entry()
		if (
			not _is_auto_ads_on_fire_enabled()
			or _actions_blocked
			or is_reloading
			or _draw_timer > 0.0
			or _pending_grenade_type != -1
			or sprinting_now
			or _is_player_bandaging_live()
			or _is_mortar_active_live()
			or _is_player_downed_live()
			or int(tap_ammo.get("mag", 0)) <= 0
		):
			_buffered_ads_tap_shot = false

	# Deterministic 60Hz ADS convergence BEFORE discharge gating so ads_weight >= 0.92 never stalls
	_update_ads_weight(delta, w_id, st)

	if _fire_held:
		var live_entry: Dictionary = _get_current_ammo_entry()
		var live_mag: int = int(live_entry.get("mag", 0))
		if live_mag <= 0 and _can_fire_core(sprinting_now):
			_try_fire()
		elif _can_fire_now(sprinting_now):
			_try_fire()
	elif _buffered_ads_tap_shot and _can_fire_now(sprinting_now):
		var prev_mag: int = int(_get_current_ammo_entry().get("mag", 0))
		if prev_mag > 0:
			_semi_trigger_locked = false
			_try_fire()
			_semi_trigger_locked = false
			var post_mag: int = int(_get_current_ammo_entry().get("mag", 0))
			if post_mag < prev_mag:
				_buffered_ads_tap_shot = false
				_ads_tap_hold_timer = GameConstants.ADS_TAP_HOLD_SEC
		else:
			_buffered_ads_tap_shot = false


func _process(delta: float) -> void:
	_update_auto_reload(delta)
	_update_muzzle_flash(delta)
	_update_viewmodel_kinesthetics(delta)


func _update_auto_reload(delta: float) -> void:
	if _auto_reload_timer <= 0.0:
		return
	var entry: Dictionary = _get_current_ammo_entry()
	var mag: int = int(entry.get("mag", 0))
	var reserve: int = int(entry.get("reserve", 0))
	if (
		is_reloading
		or _draw_timer > 0.0
		or _actions_blocked
		or _pending_grenade_type != -1
		or _is_player_bandaging_live()
		or _is_mortar_active_live()
		or mag > 0
		or reserve <= 0
	):
		_auto_reload_timer = 0.0
		return
	_auto_reload_timer = maxf(_auto_reload_timer - maxf(delta, 0.0), 0.0)
	if _auto_reload_timer <= 0.0:
		start_reload()


func _can_fire_core(sprinting_now: bool) -> bool:
	if _actions_blocked or is_reloading or _pending_grenade_type != -1:
		return false
	if sprinting_now or _sprint_recovery_timer > 0.0:
		return false
	if _is_player_bandaging_live() or _is_mortar_active_live() or _is_player_downed_live():
		return false
	return true


func _can_fire_now(sprinting_now: bool) -> bool:
	if not _can_fire_core(sprinting_now):
		return false
	if not is_ads_fire_ready():
		return false
	return true


func _compute_effective_ads_request() -> bool:
	var auto_fire_ads: bool = (
		_is_auto_ads_on_fire_enabled()
		and (_fire_held or _buffered_ads_tap_shot or _ads_tap_hold_timer > 0.0)
		and _draw_timer <= 0.0
	)
	var want_raw: bool = _ads_requested or _hold_ads_active or auto_fire_ads
	if not want_raw:
		return false
	if is_reloading or _actions_blocked or _is_player_sprinting_live() or _is_sliding or _is_player_downed_live():
		return false
	if _is_player_bandaging_live() or _is_mortar_active_live() or _pending_grenade_type != -1:
		return false
	return true


func _update_ads_weight(delta: float, w_id: String, st: Dictionary) -> void:
	var want_ads: bool = _compute_effective_ads_request()
	var target_ads: float = 1.0 if want_ads else 0.0
	var w_ads_speed: float = maxf(float(st.get("ads_speed", ADS_BLEND_SPEED)), 1.0)
	var rate_scale: float = ADS_RAISE_RATE_SCALE if target_ads > ads_weight else ADS_LOWER_RATE_SCALE
	ads_weight = move_toward(ads_weight, target_ads, maxf(delta, 0.0) * w_ads_speed * rate_scale)
	if want_ads != _last_emitted_ads and (ads_weight > 0.5 or ads_weight < 0.05):
		_last_emitted_ads = want_ads
		_play_ads_foley(want_ads, w_id)
		var eb: Node = _eb()
		if eb != null:
			eb.emit_signal("weapon_ads_changed", want_ads, w_id)


# ==============================================================================
# FIRING, PHYSICAL BALLISTICS, RECOIL & SHELL EJECTION
# ==============================================================================

func _try_fire() -> void:
	var w_id: String = get_current_weapon_id()
	var st: Dictionary = _get_weapon_stats(w_id)
	var supports_fm: bool = bool(st.get("supports_fire_mode", false))
	var is_auto: bool = bool(st.get("automatic", true))
	if supports_fm:
		is_auto = (current_fire_mode == GameConstants.FireMode.AUTO)

	if not is_auto and _semi_trigger_locked:
		return

	var entry: Dictionary = _get_current_ammo_entry()
	var mag: int = int(entry.get("mag", 0))
	var mag_size: int = int(entry.get("mag_size", 1))
	var reserve: int = int(entry.get("reserve", 0))

	if mag <= 0:
		if _auto_reload_timer > 0.0:
			return
		if reserve > 0:
			start_reload()
		elif not _semi_trigger_locked:
			var au_dry: Node = _audio()
			if au_dry != null and au_dry.has_method("play_weapon_handling"):
				au_dry.call("play_weapon_handling", "dry_fire", w_id)
		_semi_trigger_locked = true
		return

	if _fire_cooldown > 0.0:
		return

	# Consume 1 round safely (never negative)
	mag = maxi(mag - 1, 0)
	entry["mag"] = mag
	_ammo_store[w_id] = entry
	_semi_trigger_locked = true
	_fired_during_current_press = true
	_barrel_heat = clampf(_barrel_heat + _get_barrel_heat_per_shot(w_id), 0.0, 1.0)
	_barrel_heat_cool_delay = BARREL_HEAT_COOL_DELAY_SEC
	if mag <= 0 and reserve > 0:
		_auto_reload_timer = GameConstants.AUTO_RELOAD_EMPTY_DELAY_SEC

	var rpm: float = maxf(float(st.get("fire_rate_rpm", st.get("rpm", 600.0))), 1.0)
	_fire_cooldown = 60.0 / rpm

	var shot_num: int = int(_shot_counters.get(w_id, 0)) + 1
	_shot_counters[w_id] = shot_num
	var tracer_n: int = int(st.get("tracer_every_n", 0))
	var is_tracer: bool = (tracer_n > 0 and (shot_num % tracer_n) == 0)

	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("weapon_ammo_changed", w_id, mag, mag_size, reserve)

	# Compute firing origin & direction with stance, bipod & fire-mode spread modifiers
	var cam: Camera3D = _get_parent_camera()
	var cam_pos: Vector3 = cam.global_position if cam != null else global_position
	var cam_basis: Basis = cam.global_transform.basis if cam != null else global_transform.basis
	var cam_fwd: Vector3 = -cam_basis.z.normalized()
	var cam_right: Vector3 = cam_basis.x.normalized()
	var cam_up: Vector3 = cam_basis.y.normalized()

	var cur_stance: int = _get_player_stance_live()
	var is_prone: bool = (cur_stance == GameConstants.Stance.PRONE)
	var is_crouching: bool = (cur_stance == GameConstants.Stance.CROUCHING)
	var is_semi_precision: bool = supports_fm and (current_fire_mode == GameConstants.FireMode.SEMI)

	var spread_hip: float = float(st.get("spread_hip", 2.5))
	var spread_ads: float = float(st.get("spread_ads", 0.32))
	var spread_deg: float = lerpf(spread_hip, spread_ads, ads_weight)
	spread_deg += _move_speed_ratio * (1.15 if ads_weight < 0.5 else 0.22)
	if bipod_deployed:
		spread_deg *= 0.32
	elif is_prone:
		spread_deg *= 0.45
	elif is_cover_mounted:
		spread_deg *= 0.45
	elif is_crouching:
		spread_deg *= 0.80
	if is_semi_precision:
		spread_deg *= 0.75 # -25% spread in SEMI fire mode

	var spread_rad: float = deg_to_rad(spread_deg)
	var angle: float = randf() * TAU
	var radius_s: float = sqrt(randf()) * spread_rad
	var shoot_dir: Vector3 = (cam_fwd + cam_right * (cos(angle) * radius_s) + cam_up * (sin(angle) * radius_s)).normalized()

	var muzzle_pos: Vector3 = get_muzzle_world_pos()
	var disp_name: String = str(st.get("display_name", w_id.to_upper()))

	# Trigger volumetric 1st-person muzzle flash, warm amber light, pooled barrel smoke & sound
	var flash_prof: Dictionary = _get_muzzle_flash_profile(w_id)
	var base_sc: Vector3 = flash_prof.get("scale", Vector3.ONE) as Vector3
	var rand_xy: float = randf_range(0.88, 1.18)
	var rand_z: float = randf_range(0.90, 1.18)
	_muzzle_flash_timer = MUZZLE_FLASH_DURATION
	_muzzle_flash_base_scale = base_sc.x * rand_xy
	_muzzle_flash_base_scale_vec = Vector3(base_sc.x * rand_xy, base_sc.y * rand_xy, base_sc.z * rand_z)
	_muzzle_flash_peak_intensity = float(flash_prof.get("intensity", 1.20)) * randf_range(0.92, 1.12)
	_muzzle_light_peak_energy = float(flash_prof.get("light_energy", 4.2))
	if is_instance_valid(muzzle_light):
		muzzle_light.light_color = flash_prof.get("light_color", Color(1.0, 0.659, 0.267)) as Color
		muzzle_light.light_energy = _muzzle_light_peak_energy
	if is_instance_valid(_muzzle_flash_mesh):
		_muzzle_flash_mesh.visible = true
		_muzzle_flash_mesh.rotation = Vector3(randf_range(-0.06, 0.06), randf_range(-0.06, 0.06), randf() * TAU)
		_muzzle_flash_mesh.scale = _muzzle_flash_base_scale_vec
	if _muzzle_flash_shader_mat != null:
		_muzzle_flash_shader_mat.set_shader_parameter("u_seed", randf() * 97.0)
		_muzzle_flash_shader_mat.set_shader_parameter("u_core_color", flash_prof.get("core_color", Color(5.4, 4.7, 3.0, 1.0)) as Color)
		_muzzle_flash_shader_mat.set_shader_parameter("u_outer_color", flash_prof.get("outer_color", Color(3.4, 1.25, 0.20, 1.0)) as Color)
		_muzzle_flash_shader_mat.set_shader_parameter("u_flash_intensity", _muzzle_flash_peak_intensity)
	if is_instance_valid(_muzzle_smoke_mesh) and _muzzle_smoke_mat != null:
		_muzzle_smoke_duration = MUZZLE_SMOKE_DURATION
		_muzzle_smoke_timer = _muzzle_smoke_duration
		_muzzle_smoke_alpha_peak = 0.42
		_muzzle_smoke_scale = float(flash_prof.get("smoke_scale", 1.0))
		_muzzle_smoke_mesh.position = Vector3(0.0, 0.006, -0.032)
		_muzzle_smoke_mesh.rotation = Vector3(0.0, randf() * TAU, randf_range(-0.22, 0.22))
		_muzzle_smoke_mesh.scale = Vector3.ONE * (0.55 * _muzzle_smoke_scale)
		_muzzle_smoke_mat.albedo_color.a = 0.0
		_muzzle_smoke_mesh.visible = true

	if eb != null:
		eb.emit_signal("weapon_fired", w_id, muzzle_pos, shoot_dir, true)
	var au: Node = _audio()
	if au != null:
		au.call("play_weapon_shot", w_id, muzzle_pos, true)

	# Compute stance, bipod, mount & fire-mode recoil modifiers
	var recoil_scale: float = 1.0
	if bipod_deployed:
		recoil_scale = float(st.get("bipod_recoil_mult", 0.28)) # -72% RPD bipod recoil
	elif is_prone:
		recoil_scale = 0.38 # -62% prone recoil
	elif is_cover_mounted:
		recoil_scale = 0.45 # -55% cover-mount recoil
	elif is_crouching:
		recoil_scale = 0.80
	recoil_scale *= lerpf(1.0, 0.56, ads_weight)
	if is_semi_precision:
		recoil_scale *= 0.78 # -22% recoil in SEMI mode

	var kick_z: float = minf(float(st.get("kick_z", st.get("recoil_kick_z", 0.018))) * recoil_scale, 0.042)
	var pitch_deg: float = float(st.get("recoil_pitch", 0.72)) * recoil_scale
	var yaw_range: float = float(st.get("recoil_yaw", 0.34)) * recoil_scale
	var right_bias: float = float(st.get("recoil_right_bias", 0.0)) * recoil_scale
	# Negative yaw rotates clockwise (right) in Godot right-handed Y-up space
	var yaw_deg: float = randf_range(-yaw_range, yaw_range) - right_bias
	var roll_kick_deg: float = float(st.get("camera_roll_kick", 0.42)) * recoil_scale * (1.0 if randf() > 0.35 else -1.0)

	if is_instance_valid(fp_animator):
		fp_animator.notify_shot_fired(w_id, mag, kick_z, pitch_deg, roll_kick_deg)
	var gunfeel_stance_mult: float = 1.0
	if bipod_deployed or is_prone or is_cover_mounted:
		gunfeel_stance_mult = 0.50
	elif is_crouching:
		gunfeel_stance_mult = 0.85
	var p_gunfeel: Node = _get_player_node()
	if p_gunfeel != null and p_gunfeel.has_method("apply_fire_gunfeel"):
		p_gunfeel.call("apply_fire_gunfeel", w_id, gunfeel_stance_mult)
	recoil_kick_applied.emit(pitch_deg, yaw_deg)

	# Execute Explosive Launcher OR Physical Bullet Ballistics + VFX
	var vfx: Node = _resolve_vfx_manager()
	if bool(st.get("is_projectile", false)):
		_fire_launcher_projectile(w_id, st, cam_pos, shoot_dir, disp_name, vfx)
	else:
		_fire_physical_bullet(w_id, st, cam_pos, muzzle_pos, shoot_dir, disp_name, is_tracer)
		_emit_firearm_ejection_vfx(w_id, cam_fwd, cam_right, cam_up, muzzle_pos, shoot_dir, vfx)


func _fire_launcher_projectile(
	w_id: String,
	st: Dictionary,
	cam_pos: Vector3,
	shoot_dir: Vector3,
	disp_name: String,
	vfx: Node
) -> void:
	var ballistics: ProjectileBallistics = _resolve_ballistics()
	if ballistics == null:
		return
	var spawn_origin: Vector3 = cam_pos + shoot_dir * 0.60
	var proj_speed: float = float(st.get("projectile_speed", 58.0))
	var blast_dmg: float = float(st.get("blast_damage", st.get("damage", 200.0)))
	var blast_rad: float = float(st.get("blast_radius", 6.0))
	if w_id == GameConstants.WEAPON_B41:
		ballistics.spawn_rocket(
			spawn_origin,
			shoot_dir,
			proj_speed,
			blast_dmg,
			blast_rad,
			GameConstants.FACTION_VN,
			"QUAN-31",
			disp_name,
			_player_exclude_rid
		)
		if is_instance_valid(vfx) and vfx.has_method("spawn_backblast"):
			var vent_pos: Vector3 = get_rear_vent_world_pos()
			var rear_dir: Vector3 = (-shoot_dir).normalized()
			vfx.call("spawn_backblast", vent_pos, rear_dir)
	else:
		var safe_arm: float = float(st.get("safe_arm_dist", ProjectileBallistics.M79_SAFE_ARM_DIST))
		var proj_grav: float = float(st.get("gravity", ProjectileBallistics.GRAVITY_40MM))
		ballistics.spawn_grenade_40mm(
			spawn_origin,
			shoot_dir,
			proj_speed,
			blast_dmg,
			blast_rad,
			GameConstants.FACTION_VN,
			"QUAN-31",
			safe_arm,
			proj_grav,
			_player_exclude_rid
		)


func _fire_physical_bullet(
	w_id: String,
	st: Dictionary,
	cam_pos: Vector3,
	muzzle_pos: Vector3,
	shoot_dir: Vector3,
	disp_name: String,
	is_tracer: bool
) -> void:
	var base_dmg: float = float(st.get("damage", 40.0))
	var hs_mult: float = float(st.get("headshot_mult", 2.4))
	var pen_power: float = float(st.get("penetration_power", 1.0))
	var proj_speed: float = maxf(float(st.get("projectile_speed", 295.0)), 60.0)
	var range_max: float = float(st.get("range_max", 260.0))

	var ballistics: ProjectileBallistics = _resolve_ballistics()
	if ballistics != null:
		ballistics.spawn_bullet(
			cam_pos,
			shoot_dir,
			proj_speed,
			base_dmg,
			hs_mult,
			_get_player_node(),
			GameConstants.FACTION_VN,
			w_id,
			disp_name,
			is_tracer,
			true,
			muzzle_pos,
			pen_power,
			range_max
		)
		return

	# Safe fallback if unit test runs WeaponSystem without ProjectileBallistics in tree
	_fire_hitscan_fallback(st, cam_pos, shoot_dir, disp_name)


func _emit_firearm_ejection_vfx(
	w_id: String,
	cam_fwd: Vector3,
	cam_right: Vector3,
	cam_up: Vector3,
	muzzle_pos: Vector3,
	shoot_dir: Vector3,
	vfx: Node
) -> void:
	var eject_pos: Vector3 = get_eject_world_pos()
	var eject_dir: Vector3
	if w_id == GameConstants.WEAPON_RPD:
		eject_dir = (cam_right * 0.62 - cam_up * 0.50 - cam_fwd * 0.14).normalized()
	else:
		eject_dir = (cam_right * 0.84 + cam_up * 0.44 + cam_fwd * 0.14).normalized()

	if is_instance_valid(vfx):
		if vfx.has_method("spawn_shell_casing"):
			vfx.call("spawn_shell_casing", eject_pos, eject_dir, w_id)
		if vfx.has_method("spawn_cordite_smoke"):
			vfx.call("spawn_cordite_smoke", muzzle_pos, shoot_dir)

	# Queue brief floor-bounce metallic clink audio
	if _pending_casing_sfx.size() < MAX_PENDING_CASING_SFX:
		_pending_casing_sfx.append({
			"timer": randf_range(0.24, 0.34),
			"pos": eject_pos,
			"weapon_id": w_id,
		})


func _spawn_thrown_grenade_projectile(ballistics: ProjectileBallistics, grenade_type: int) -> void:
	var cam: Camera3D = _get_parent_camera()
	var origin: Vector3 = global_position
	var fwd: Vector3 = -global_transform.basis.z.normalized()
	if cam != null:
		fwd = -cam.global_transform.basis.z.normalized()
		origin = cam.global_position + fwd * 0.55 + Vector3(0.0, -0.1, 0.0)

	var au_gt: Node = _audio()
	if au_gt != null and au_gt.has_method("play_weapon_handling"):
		au_gt.call("play_weapon_handling", "grenade_throw", get_current_weapon_id())

	if grenade_type == GameConstants.GrenadeType.SMOKE:
		var smoke_vel: Vector3 = fwd * 14.5 + Vector3.UP * 3.2 + _player_velocity * 0.30
		ballistics.spawn_smoke_grenade(origin, smoke_vel, 1.8, 6.5, 16.0)
	else:
		var frag_vel: Vector3 = fwd * 16.5 + Vector3.UP * 3.8 + _player_velocity * 0.35
		ballistics.spawn_frag_grenade(origin, frag_vel, 3.0, GameConstants.FACTION_VN, "QUAN-31")


func _fire_hitscan_fallback(st: Dictionary, cam_pos: Vector3, shoot_dir: Vector3, disp_name: String) -> void:
	var world: World3D = get_world_3d()
	if world == null or world.direct_space_state == null:
		return

	var range_max: float = float(st.get("range_max", 220.0))
	var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		cam_pos,
		cam_pos + shoot_dir * range_max,
		GameConstants.MASK_BULLET_HIT
	)
	rq.collide_with_bodies = true
	rq.collide_with_areas = true
	if _player_exclude_rid.is_valid():
		rq.exclude = [_player_exclude_rid]

	var hit: Dictionary = world.direct_space_state.intersect_ray(rq)
	if hit.is_empty():
		return

	var hit_pos: Vector3 = hit.get("position", cam_pos) as Vector3
	var hit_normal: Vector3 = hit.get("normal", Vector3.UP) as Vector3
	var collider_obj: Object = hit.get("collider", null)
	var eb: Node = _eb()
	var au: Node = _audio()
	if not (collider_obj is Node):
		if eb != null:
			eb.emit_signal("bullet_impact", hit_pos, hit_normal, GameConstants.SurfaceMaterial.DIRT, false)
		if au != null:
			au.call("play_impact", hit_pos, GameConstants.SurfaceMaterial.DIRT)
		return

	var col_node: Node = collider_obj as Node
	var root_target: Node = _resolve_target_node(col_node)
	var surf_mat: int = _detect_surface_material(col_node, root_target)
	if eb != null:
		eb.emit_signal("bullet_impact", hit_pos, hit_normal, surf_mat, false)
	if au != null:
		au.call("play_impact", hit_pos, surf_mat)

	var base_dmg: float = float(st.get("damage", 35.0))
	var hs_mult: float = float(st.get("headshot_mult", 2.4))
	var pen_power: float = float(st.get("penetration_power", 1.0))
	var dmg_type: int = int(st.get("damage_type", GameConstants.DamageType.BALLISTIC))

	var comp: DamageableComponent = _find_damageable(col_node)
	if comp == null and root_target != null:
		comp = _find_damageable(root_target)

	if comp != null:
		if comp.faction == GameConstants.FACTION_VN:
			return
		var hit_zone: int = _detect_hit_zone(col_node, root_target, hit_pos, hit_normal)
		var raw_dmg: float = base_dmg
		if hit_zone == GameConstants.HitZone.HEAD:
			raw_dmg = base_dmg * (hs_mult / maxf(comp.head_multiplier, 0.1))

		var res: Dictionary = comp.apply_damage(
			raw_dmg,
			dmg_type,
			hit_zone,
			hit_pos,
			cam_pos,
			"QUAN-31",
			disp_name
		)
		var applied: float = float(res.get("applied", 0.0))
		var armor_hit: bool = bool(res.get("armor_hit", false))
		if applied > 0.0 or armor_hit:
			var killed: bool = bool(res.get("killed", false))
			var is_hs: bool = bool(res.get("headshot", false))
			if eb != null:
				eb.emit_signal("hit_confirmed", killed, is_hs, armor_hit, applied, hit_pos)
			if au != null and au.has_method("play_hitmarker"):
				if _get_audio_method_argc(au, "play_hitmarker") >= 3:
					au.call("play_hitmarker", killed, is_hs, armor_hit)
				else:
					au.call("play_hitmarker", killed, is_hs)
	elif root_target != null and (root_target.is_in_group("destructible") or root_target.has_method("apply_damage")):
		_invoke_destructible_damage(root_target, base_dmg * pen_power, dmg_type, hit_pos, cam_pos, "QUAN-31", disp_name)


func _complete_reload() -> void:
	var was_tactical: bool = is_tactical_reload
	is_reloading = false
	is_tactical_reload = false
	_reload_timer = 0.0

	var w_id: String = get_current_weapon_id()
	var st: Dictionary = _get_weapon_stats(w_id)
	var supports_chamber: bool = bool(st.get("supports_chamber_round", false))
	var entry: Dictionary = _get_current_ammo_entry()
	var mag: int = int(entry.get("mag", 0))
	var mag_size: int = int(entry.get("mag_size", 1))
	var reserve: int = int(entry.get("reserve", 0))

	var target_cap: int = (mag_size + 1) if (was_tactical and supports_chamber and mag > 0) else mag_size
	var needed: int = maxi(target_cap - mag, 0)
	var loaded: int = mini(needed, reserve)
	mag += loaded
	reserve = maxi(reserve - loaded, 0)

	entry["mag"] = mag
	entry["reserve"] = reserve
	_ammo_store[w_id] = entry

	if is_instance_valid(fp_animator):
		fp_animator.set_ammo_empty_state(w_id, mag <= 0)

	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("weapon_ammo_changed", w_id, mag, mag_size, reserve)
		eb.emit_signal("weapon_reload_finished", w_id)


func _update_muzzle_flash(delta: float) -> void:
	var safe_dt: float = maxf(delta, 0.0)
	if _muzzle_flash_timer > 0.0:
		_muzzle_flash_timer = maxf(_muzzle_flash_timer - safe_dt, 0.0)
		var ratio: float = clampf(_muzzle_flash_timer / MUZZLE_FLASH_DURATION, 0.0, 1.0)
		if is_instance_valid(muzzle_light):
			muzzle_light.light_energy = _muzzle_light_peak_energy * pow(ratio, 0.75)
		if _muzzle_flash_shader_mat != null:
			_muzzle_flash_shader_mat.set_shader_parameter("u_flash_intensity", _muzzle_flash_peak_intensity * ratio)
		if is_instance_valid(_muzzle_flash_mesh):
			var dyn_m: float = lerpf(0.68, 1.08, ratio)
			_muzzle_flash_mesh.scale = _muzzle_flash_base_scale_vec * dyn_m
			if _muzzle_flash_timer <= 0.0:
				_muzzle_flash_mesh.visible = false
	else:
		if is_instance_valid(muzzle_light) and muzzle_light.light_energy > 0.0:
			muzzle_light.light_energy = 0.0
		if _muzzle_flash_shader_mat != null and is_instance_valid(_muzzle_flash_mesh) and _muzzle_flash_mesh.visible:
			_muzzle_flash_shader_mat.set_shader_parameter("u_flash_intensity", 0.0)
			_muzzle_flash_mesh.visible = false

	if _muzzle_smoke_timer > 0.0 and is_instance_valid(_muzzle_smoke_mesh) and _muzzle_smoke_mat != null:
		_muzzle_smoke_timer = maxf(_muzzle_smoke_timer - safe_dt, 0.0)
		var smoke_dur: float = maxf(_muzzle_smoke_duration, 0.05)
		var st: float = clampf(1.0 - (_muzzle_smoke_timer / smoke_dur), 0.0, 1.0)
		_muzzle_smoke_mesh.position += Vector3(sin(st * 7.5) * 0.022 * safe_dt, 0.16 * safe_dt, -0.045 * safe_dt)
		var sc: float = lerpf(0.55, 1.85, st) * _muzzle_smoke_scale
		_muzzle_smoke_mesh.scale = Vector3(sc, sc * 1.25, sc)
		var fade_in: float = smoothstep(0.0, 0.14, st)
		var fade_out: float = (1.0 - st) * (1.0 - st)
		_muzzle_smoke_mat.albedo_color.a = fade_in * fade_out * _muzzle_smoke_alpha_peak
		if _muzzle_smoke_timer <= 0.0:
			_muzzle_smoke_mat.albedo_color.a = 0.0
			_muzzle_smoke_mesh.visible = false
	elif (
		_barrel_heat >= BARREL_HEAT_SMOKE_THRESHOLD
		and is_instance_valid(_muzzle_smoke_mesh)
		and _muzzle_smoke_mat != null
		and not is_reloading
		and not _actions_blocked
	):
		# Re-use existing pooled barrel smoke mesh for subtle rising hot-barrel heat wisps (0 extra Draw Calls)
		_muzzle_smoke_duration = MUZZLE_SMOKE_DURATION * 1.25
		_muzzle_smoke_timer = _muzzle_smoke_duration
		_muzzle_smoke_alpha_peak = clampf(_barrel_heat * 0.28, 0.08, 0.26)
		_muzzle_smoke_scale = lerpf(0.55, 0.92, _barrel_heat)
		_muzzle_smoke_mesh.position = Vector3(0.0, 0.008, -0.024)
		_muzzle_smoke_mesh.rotation = Vector3(0.0, randf() * TAU, randf_range(-0.18, 0.18))
		_muzzle_smoke_mesh.scale = Vector3.ONE * (0.45 * _muzzle_smoke_scale)
		_muzzle_smoke_mat.albedo_color.a = 0.0
		_muzzle_smoke_mesh.visible = true


func _update_viewmodel_kinesthetics(delta: float) -> void:
	if not is_instance_valid(viewmodel_pivot):
		return

	var w_id: String = get_current_weapon_id()
	var st: Dictionary = _get_weapon_stats(w_id)

	_look_sway_offset = _look_sway_offset.lerp(Vector2.ZERO, minf(delta * 10.0, 1.0))
	_equip_dip = move_toward(_equip_dip, 0.0, delta * 3.8)

	var reload_prog: float = 0.0
	if is_reloading and _reload_duration > 0.01:
		reload_prog = clampf(1.0 - (_reload_timer / _reload_duration), 0.0, 1.0)

	var ammo: Dictionary = _get_current_ammo_entry()
	var mag_cur: int = int(ammo.get("mag", 0))
	var cur_stance: int = _get_player_stance_live()
	var cur_lean: float = _get_player_lean_live()
	var bandaging_now: bool = _is_player_bandaging_live()

	var weight_inertia: float = float(st.get("weight_inertia", 1.0))
	var is_drawing_now: bool = (
		_draw_timer > 0.0
		and not is_reloading
		and not is_inspecting
		and not bandaging_now
		and _pending_grenade_type == -1
	)
	var draw_prog: float = clampf(1.0 - (_draw_timer / maxf(_draw_duration, 0.05)), 0.0, 1.0) if is_drawing_now else 1.0
	var inspect_prog: float = clampf(1.0 - (_inspect_timer / maxf(_inspect_duration, 0.1)), 0.0, 1.0) if is_inspecting else 0.0

	var strafe_ratio: float = 0.0
	var cam_ref: Camera3D = _get_parent_camera()
	var right_axis: Vector3 = cam_ref.global_transform.basis.x if cam_ref != null else global_transform.basis.x
	right_axis.y = 0.0
	if right_axis.length_squared() > 0.0001:
		strafe_ratio = clampf(_player_velocity.dot(right_axis.normalized()) / 3.2, -1.0, 1.0)

	# Smooth camera-aligned ADS interpolation from exact weapons.json hip_pos -> ads_pos
	var hip_pos: Vector3 = _arr_to_vec3(st.get("hip_pos", [0.145, -0.155, -0.34]), Vector3(0.145, -0.155, -0.34))
	var ads_pos: Vector3 = _arr_to_vec3(st.get("ads_pos", [0.0, -0.0655, -0.225]), Vector3(0.0, -0.0655, -0.225))
	var ads_smooth: float = ads_weight * ads_weight * (3.0 - 2.0 * ads_weight)
	var base_pos: Vector3 = hip_pos.lerp(ads_pos, ads_smooth)

	var pos_offset: Vector3 = Vector3.ZERO
	var rot_offset: Vector3 = Vector3.ZERO
	if is_instance_valid(fp_animator):
		var anim_state: Dictionary = {
			"weapon_id": w_id,
			"ads_weight": ads_smooth,
			"move_speed_ratio": _move_speed_ratio,
			"is_sprinting": _is_player_sprinting_live(),
			"is_sliding": _is_sliding,
			"is_grounded": _is_grounded,
			"stance": cur_stance,
			"is_mounted": is_cover_mounted,
			"lean_ratio": cur_lean,
			"is_reloading": is_reloading,
			"is_tactical_reload": is_reloading and is_tactical_reload,
			"reload_progress": reload_prog,
			"reload_duration": _reload_duration,
			"is_drawing": is_drawing_now,
			"draw_progress": draw_prog,
			"draw_duration": _draw_duration,
			"is_inspecting": is_inspecting,
			"inspect_progress": inspect_prog,
			"inspect_duration": _inspect_duration,
			"weight_inertia": weight_inertia,
			"strafe_ratio": strafe_ratio,
			"is_bandaging": bandaging_now,
			"bandage_progress": _player_bandage_progress,
			"mag_ammo": mag_cur,
			"fire_mode": current_fire_mode,
			"look_sway": _look_sway_offset,
			"equip_dip": _equip_dip,
			"actions_blocked": _actions_blocked or _is_mortar_active_live(),
		}
		var anim_res: Dictionary = fp_animator.update_animation(delta, anim_state)
		pos_offset = anim_res.get("pos_offset", Vector3.ZERO) as Vector3
		rot_offset = anim_res.get("rot_offset", Vector3.ZERO) as Vector3

	viewmodel_pivot.position = base_pos + pos_offset
	viewmodel_pivot.rotation = rot_offset


# ==============================================================================
# EVENTBUS SIGNAL HANDLERS
# ==============================================================================

func _on_touch_fire_mode_pressed() -> void:
	toggle_fire_mode()


func _on_touch_grenade_throw_pressed() -> void:
	throw_selected_grenade()


func _on_touch_grenade_cycle_pressed() -> void:
	cycle_grenade_type()


func _on_touch_ads_state(is_holding: bool) -> void:
	if not is_holding:
		_hold_ads_active = false
		var cs: Node = _state()
		var auto_ads_on: bool = true
		if cs != null:
			var av: Variant = cs.get("auto_ads_on_fire")
			if av != null:
				auto_ads_on = bool(av)
		var player_n: Node = _get_player_node()
		var sustained_by_fire: bool = false
		if (_fire_held or _buffered_ads_tap_shot or _ads_tap_hold_timer > 0.0) and auto_ads_on and not is_reloading and not _actions_blocked and not _is_player_bandaging_live() and not _is_mortar_active_live():
			sustained_by_fire = true
		elif player_n != null and player_n.has_method("is_auto_ads_from_fire") and bool(player_n.call("is_auto_ads_from_fire")):
			sustained_by_fire = true
		if not sustained_by_fire:
			set_ads(false)
		return
	if is_reloading or _actions_blocked or _is_player_bandaging_live() or _is_mortar_active_live():
		_hold_ads_active = false
		set_ads(false)
		return
	_hold_ads_active = true
	set_ads(true)


func _on_touch_ads_toggled() -> void:
	# Only handle standalone toggle when no PlayerController owns touch_ads_toggled
	if _get_player_node() == null:
		set_ads(not _ads_requested)


func _on_touch_inspect_pressed() -> void:
	start_inspect()


func _on_range_weapon_swap_requested(weapon_id: String) -> void:
	swap_active_weapon_direct(weapon_id)


func _on_player_stance_changed(new_stance: int, is_mounted: bool) -> void:
	_player_stance = new_stance
	is_cover_mounted = is_mounted


func _on_player_lean_changed(lean_ratio: float) -> void:
	_player_lean_ratio = clampf(lean_ratio, -1.0, 1.0)


func _on_player_bandage_changed(active: bool, progress: float, _can_bandage: bool) -> void:
	_player_bandaging = active
	_player_bandage_progress = clampf(progress, 0.0, 1.0)
	if is_instance_valid(fp_animator):
		fp_animator.set_bandaging(active, _player_bandage_progress)
	if active:
		cancel_inspect()
		cancel_buffered_ads_tap()
		if is_reloading:
			is_reloading = false
			is_tactical_reload = false
			_reload_timer = 0.0


func _on_mortar_designator_toggled(active: bool) -> void:
	_mortar_active = active
	if active:
		cancel_inspect()
		cancel_buffered_ads_tap()
		if _last_emitted_ads:
			_last_emitted_ads = false
			var eb: Node = _eb()
			if eb != null:
				eb.emit_signal("weapon_ads_changed", false, get_current_weapon_id())


# ==============================================================================
# MODEL LOADING & SCENE RESOLUTION HELPERS
# ==============================================================================

func _ensure_weapon_model(w_id: String, st: Dictionary) -> void:
	if _weapon_models.has(w_id) and is_instance_valid(_weapon_models[w_id]):
		return
	var model_path: String = str(st.get("model_path", ""))
	var inst: Node3D = null
	if model_path != "" and ResourceLoader.exists(model_path):
		var ps: PackedScene = load(model_path) as PackedScene
		if ps != null:
			inst = ps.instantiate() as Node3D
	if inst == null:
		inst = Node3D.new()
		var mi: MeshInstance3D = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(0.05, 0.08, 0.52)
		mi.mesh = bm
		inst.add_child(mi)
	inst.name = "WeaponModel_" + w_id
	inst.visible = false
	viewmodel_pivot.add_child(inst)
	_disable_shadows_recursive(inst)
	_weapon_models[w_id] = inst


func _disable_shadows_recursive(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_disable_shadows_recursive(child)


func _resolve_ballistics() -> ProjectileBallistics:
	if is_instance_valid(_ballistics):
		return _ballistics
	if not is_inside_tree():
		return null
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	var nodes: Array[Node] = tree.get_nodes_in_group("projectile_ballistics")
	for n in nodes:
		if n is ProjectileBallistics and is_instance_valid(n):
			_ballistics = n as ProjectileBallistics
			return _ballistics
	return null


func _resolve_vfx_manager() -> Node:
	if is_instance_valid(_vfx_manager):
		return _vfx_manager
	if not is_inside_tree():
		return null
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	for grp in ["vfx_manager", "combat_vfx"]:
		var gnodes: Array[Node] = tree.get_nodes_in_group(grp)
		for gn in gnodes:
			if is_instance_valid(gn):
				_vfx_manager = gn
				return _vfx_manager
	if tree.root != null:
		var found: Node = tree.root.find_child("CombatVFXManager", true, false)
		if is_instance_valid(found):
			_vfx_manager = found
			return _vfx_manager
	return null


func _resolve_mortar_designator() -> Node:
	if is_instance_valid(_mortar_designator):
		return _mortar_designator
	if not is_inside_tree():
		return null
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	var nodes: Array[Node] = tree.get_nodes_in_group("mortar_designator")
	for n in nodes:
		if is_instance_valid(n):
			_mortar_designator = n
			return _mortar_designator
	return null


func _get_parent_camera() -> Camera3D:
	var p: Node = get_parent()
	if p is Camera3D:
		return p as Camera3D
	return null


func _get_player_node() -> Node:
	var cur: Node = get_parent()
	var depth: int = 0
	while cur != null and depth < 4:
		if cur.is_in_group("player"):
			return cur
		cur = cur.get_parent()
		depth += 1
	return null


func _is_auto_ads_on_fire_enabled() -> bool:
	var cs: Node = _state()
	if cs != null:
		var av: Variant = cs.get("auto_ads_on_fire")
		if av != null:
			return bool(av)
	return true


func _get_barrel_heat_per_shot(w_id: String) -> float:
	match w_id:
		GameConstants.WEAPON_K54:
			return 0.06
		GameConstants.WEAPON_RPD:
			return 0.065
		GameConstants.WEAPON_M79:
			return 0.16
		GameConstants.WEAPON_B41:
			return 0.28
		_:
			return 0.08


func _is_player_downed_live() -> bool:
	var p: Node = _get_player_node()
	if p != null:
		var dv: Variant = p.get("is_downed")
		if dv is bool and (dv as bool):
			return true
	return false


func _is_player_sprinting_live() -> bool:
	if _is_sprinting:
		return true
	var p: Node = _get_player_node()
	if p != null:
		if p.has_method("is_sprinting"):
			return bool(p.call("is_sprinting"))
		var sv: Variant = p.get("is_sprinting")
		if sv is bool:
			return sv as bool
	return false


func _is_player_bandaging_live() -> bool:
	if _player_bandaging or _player_stance == GameConstants.Stance.BANDAGING:
		return true
	var p: Node = _get_player_node()
	if p != null:
		if p.has_method("is_bandaging"):
			if bool(p.call("is_bandaging")):
				return true
		else:
			var bv: Variant = p.get("is_bandaging")
			if bv is bool and (bv as bool):
				return true
		var stv: Variant = p.get("stance")
		if stv is int and (stv as int) == GameConstants.Stance.BANDAGING:
			return true
	return false


func _is_mortar_active_live() -> bool:
	if _mortar_active:
		return true
	var md: Node = _resolve_mortar_designator()
	if is_instance_valid(md):
		var av: Variant = md.get("is_active")
		if av is bool and (av as bool):
			return true
	return false


func _get_player_stance_live() -> int:
	var p: Node = _get_player_node()
	if p != null:
		if p.has_method("get_stance"):
			return int(p.call("get_stance"))
		var stv: Variant = p.get("stance")
		if stv is int:
			return stv as int
	return _player_stance


func _get_player_lean_live() -> float:
	var p: Node = _get_player_node()
	if p != null:
		if p.has_method("get_lean_ratio"):
			return clampf(float(p.call("get_lean_ratio")), -1.0, 1.0)
		var lrv: Variant = p.get("lean_ratio")
		if lrv is float or lrv is int:
			return clampf(float(lrv), -1.0, 1.0)
	return _player_lean_ratio


func _is_player_using_sim_input() -> bool:
	var p: Node = _get_player_node()
	if p != null:
		var sim_v: Variant = p.get("_use_simulated_input")
		if sim_v is bool:
			return sim_v as bool
	return false


func _get_current_ammo_entry() -> Dictionary:
	var w_id: String = get_current_weapon_id()
	if _ammo_store.has(w_id) and _ammo_store[w_id] is Dictionary:
		return _ammo_store[w_id] as Dictionary
	var st: Dictionary = _get_weapon_stats(w_id)
	var mag_sz: int = maxi(int(st.get("mag_size", 30)), 1)
	var res_max: int = maxi(int(st.get("reserve_max", 90)), 0)
	var entry: Dictionary = {
		"mag": mag_sz,
		"reserve": res_max,
		"mag_size": mag_sz,
		"reserve_max": res_max,
	}
	_ammo_store[w_id] = entry
	return entry


func _get_weapon_stats(w_id: String) -> Dictionary:
	var dc: Node = _catalog()
	if dc != null:
		var cat_raw: Variant = dc.call("get_weapon", w_id)
		if cat_raw is Dictionary and not (cat_raw as Dictionary).is_empty():
			return cat_raw as Dictionary
	if _fallback_stats.has(w_id) and _fallback_stats[w_id] is Dictionary:
		return _fallback_stats[w_id] as Dictionary
	return {}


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
		return int(collider.get_meta("surface_material"))
	if root_target != null and root_target.has_meta("surface_material"):
		return int(root_target.get_meta("surface_material"))
	if root_target != null:
		if root_target.is_in_group("enemy") or root_target.is_in_group("squad") or root_target.is_in_group("player"):
			return GameConstants.SurfaceMaterial.FLESH
		if root_target.is_in_group("vehicle"):
			return GameConstants.SurfaceMaterial.METAL
		if root_target.is_in_group("destructible"):
			var n_low: String = root_target.name.to_lower()
			if n_low.contains("sandbag"):
				return GameConstants.SurfaceMaterial.SANDBAG
			if n_low.contains("brick") or n_low.contains("wall"):
				return GameConstants.SurfaceMaterial.BRICK
			if n_low.contains("barrel") or n_low.contains("metal"):
				return GameConstants.SurfaceMaterial.METAL
			return GameConstants.SurfaceMaterial.WOOD
	return GameConstants.SurfaceMaterial.DIRT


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


func _arr_to_vec3(val: Variant, fallback: Vector3) -> Vector3:
	if val is Array:
		var arr: Array = val as Array
		if arr.size() >= 3:
			return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return fallback


func _play_ads_foley(entering_ads: bool, w_id: String) -> void:
	var au: Node = _audio()
	if au != null and au.has_method("play_weapon_handling"):
		au.call("play_weapon_handling", "ads_in" if entering_ads else "ads_out", w_id)


func _detect_casing_ground_surface(fallback_pos: Vector3) -> int:
	var p: Node = _get_player_node()
	if p != null and p.has_method("_detect_footstep_surface"):
		return int(p.call("_detect_footstep_surface"))
	var world: World3D = get_world_3d()
	if world != null and world.direct_space_state != null:
		var origin: Vector3 = (p as Node3D).global_position + Vector3(0.0, 0.35, 0.0) if p is Node3D else fallback_pos
		var to_p: Vector3 = origin + Vector3(0.0, -2.2, 0.0)
		var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, to_p, GameConstants.MASK_PLAYER_MOVE)
		rq.collide_with_bodies = true
		rq.collide_with_areas = false
		if _player_exclude_rid.is_valid():
			rq.exclude = [_player_exclude_rid]
		var hit: Dictionary = world.direct_space_state.intersect_ray(rq)
		if not hit.is_empty():
			var col_obj: Object = hit.get("collider", null)
			if col_obj is Node:
				var col_node: Node = col_obj as Node
				return _detect_surface_material(col_node, _resolve_target_node(col_node))
	return GameConstants.SurfaceMaterial.DIRT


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


func _build_fallback_stats() -> void:
	if not _fallback_stats.is_empty():
		return
	_fallback_stats = {
		"akm": {
			"id": "akm", "display_name": "AKM 7.62mm", "category": "rifle",
			"model_path": "res://assets/models/weapons/akm_rifle.glb",
			"damage": 42.0, "headshot_mult": 2.5, "rpm": 600.0, "fire_rate_rpm": 600.0,
			"automatic": true, "supports_fire_mode": true, "default_fire_mode": "auto",
			"mag_size": 30, "reserve_max": 180, "reload_time": 2.35, "reload_time_tac": 1.85,
			"supports_chamber_round": true, "ads_speed": 12.5, "draw_time": 0.55,
			"weight_inertia": 1.00, "inspect_time": 2.5,
			"spread_hip": 2.5, "spread_ads": 0.30, "recoil_pitch": 0.72, "recoil_yaw": 0.34,
			"recoil_right_bias": 0.14, "kick_z": 0.018, "recoil_kick_z": 0.018,
			"camera_roll_kick": 0.42, "ads_fov": 54.0,
			"muzzle_offset": [0.0, 0.0064, -0.5454], "hip_pos": [0.145, -0.155, -0.34],
			"ads_pos": [0.0, -0.058, -0.225], "eject_offset": [0.028, 0.018, -0.06],
			"arms_offset": [0.0, 0.0, 0.0], "is_projectile": false,
			"projectile_speed": 295.0, "tracer_every_n": 4, "blast_radius": 0.0,
			"blast_damage": 0.0, "penetration_power": 1.25, "range_max": 260.0, "damage_type": 0,
		},
		"rpd": {
			"id": "rpd", "display_name": "RPD 7.62mm", "category": "lmg",
			"model_path": "res://assets/models/weapons/rpd_lmg.glb",
			"damage": 40.0, "headshot_mult": 2.3, "rpm": 650.0, "fire_rate_rpm": 650.0,
			"automatic": true, "supports_fire_mode": false, "default_fire_mode": "auto",
			"has_bipod": true, "bipod_recoil_mult": 0.28,
			"mag_size": 100, "reserve_max": 300, "reload_time": 3.9, "reload_time_tac": 3.90,
			"supports_chamber_round": false, "ads_speed": 8.2, "draw_time": 0.88,
			"weight_inertia": 1.48, "inspect_time": 2.8,
			"spread_hip": 3.6, "spread_ads": 0.58, "recoil_pitch": 0.78, "recoil_yaw": 0.42,
			"recoil_right_bias": 0.10, "kick_z": 0.016, "recoil_kick_z": 0.016,
			"camera_roll_kick": 0.48, "ads_fov": 56.0,
			"muzzle_offset": [0.0, 0.015, -0.7351], "hip_pos": [0.16, -0.175, -0.36],
			"ads_pos": [0.0, -0.066, -0.255], "eject_offset": [0.032, -0.012, -0.10],
			"arms_offset": [0.0, 0.0, 0.0], "is_projectile": false,
			"projectile_speed": 300.0, "tracer_every_n": 3, "blast_radius": 0.0,
			"blast_damage": 0.0, "penetration_power": 1.45, "range_max": 290.0, "damage_type": 0,
		},
		"b41": {
			"id": "b41", "display_name": "B41 (RPG-7)", "category": "launcher",
			"model_path": "res://assets/models/weapons/b41_rpg7.glb",
			"damage": 340.0, "headshot_mult": 1.0, "rpm": 24.0, "fire_rate_rpm": 24.0,
			"automatic": false, "supports_fire_mode": false, "default_fire_mode": "semi",
			"mag_size": 1, "reserve_max": 5, "reload_time": 3.4, "reload_time_tac": 3.40,
			"supports_chamber_round": false, "ads_speed": 7.5, "draw_time": 0.95,
			"weight_inertia": 1.60, "inspect_time": 2.7,
			"spread_hip": 1.8, "spread_ads": 0.25, "recoil_pitch": 2.8, "recoil_yaw": 0.45,
			"recoil_right_bias": 0.0, "kick_z": 0.042, "recoil_kick_z": 0.042,
			"camera_roll_kick": 1.05, "ads_fov": 50.0,
			"muzzle_offset": [0.0, 0.0, -0.8015], "hip_pos": [0.17, -0.18, -0.28],
			"ads_pos": [0.0357, -0.114, -0.22], "rear_vent_offset": [0.0, 0.0, 0.48],
			"arms_offset": [0.0, 0.0, 0.0], "is_projectile": true,
			"projectile_speed": 105.0, "tracer_every_n": 0, "blast_radius": 7.5,
			"blast_damage": 340.0, "backblast_radius": 4.5, "penetration_power": 4.5,
			"range_max": 260.0, "damage_type": 5,
		},
		"m79": {
			"id": "m79", "display_name": "M79 40mm", "category": "launcher",
			"model_path": "res://assets/models/weapons/m79_launcher.glb",
			"damage": 145.0, "headshot_mult": 1.2, "rpm": 35.0, "fire_rate_rpm": 35.0,
			"automatic": false, "supports_fire_mode": false, "default_fire_mode": "semi",
			"mag_size": 1, "reserve_max": 12, "reload_time": 2.25, "reload_time_tac": 2.25,
			"supports_chamber_round": false, "ads_speed": 10.5, "draw_time": 0.68,
			"weight_inertia": 1.18, "inspect_time": 2.4,
			"spread_hip": 2.1, "spread_ads": 0.42, "recoil_pitch": 2.2, "recoil_yaw": 0.35,
			"recoil_right_bias": 0.0, "kick_z": 0.032, "recoil_kick_z": 0.032,
			"camera_roll_kick": 0.80, "ads_fov": 56.0,
			"muzzle_offset": [0.0, 0.004, -0.382], "hip_pos": [0.15, -0.165, -0.31],
			"ads_pos": [0.0, -0.0515, -0.21], "arms_offset": [0.0, 0.0, 0.0],
			"is_projectile": true, "projectile_speed": 58.0, "gravity": 13.5,
			"safe_arm_dist": 6.0, "tracer_every_n": 0, "blast_radius": 5.5,
			"blast_damage": 145.0, "penetration_power": 2.4, "range_max": 180.0, "damage_type": 1,
		},
		"k54": {
			"id": "k54", "display_name": "K54 7.62mm", "category": "pistol",
			"model_path": "res://assets/models/weapons/k54_pistol.glb",
			"damage": 36.0, "headshot_mult": 2.4, "rpm": 360.0, "fire_rate_rpm": 360.0,
			"automatic": false, "supports_fire_mode": false, "default_fire_mode": "semi",
			"mag_size": 8, "reserve_max": 48, "reload_time": 1.55, "reload_time_tac": 1.25,
			"supports_chamber_round": true, "ads_speed": 16.0, "draw_time": 0.36,
			"weight_inertia": 0.62, "inspect_time": 2.2,
			"spread_hip": 1.9, "spread_ads": 0.36, "recoil_pitch": 1.05, "recoil_yaw": 0.28,
			"recoil_right_bias": 0.15, "kick_z": 0.020, "recoil_kick_z": 0.020,
			"camera_roll_kick": 0.35, "ads_fov": 62.0,
			"muzzle_offset": [0.0, 0.028, -0.152], "hip_pos": [0.135, -0.145, -0.32],
			"ads_pos": [0.0, -0.0432, -0.23], "eject_offset": [0.018, 0.030, -0.04],
			"arms_offset": [0.0, 0.0, 0.0], "is_projectile": false,
			"projectile_speed": 210.0, "tracer_every_n": 0, "blast_radius": 0.0,
			"blast_damage": 0.0, "penetration_power": 0.65, "range_max": 100.0, "damage_type": 0,
		},
	}
