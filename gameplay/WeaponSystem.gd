class_name WeaponSystem
extends Node3D

# First-Person Viewmodel, Smooth ADS, Kinesthetic Recoil, Hitscan/Projectile Firing & Gadgets

signal recoil_kick_applied(pitch_deg: float, yaw_deg: float)

const FP_ARMS_PATH: String = "res://assets/models/weapons/fp_arms.glb"
const ADS_BLEND_SPEED: float = 11.5
const GRENADE_THROW_COOLDOWN: float = 0.65
const MUZZLE_FLASH_DURATION: float = 0.05

var weapon_slots: Array[String] = [
	GameConstants.WEAPON_AKM,
	GameConstants.WEAPON_B41,
	GameConstants.WEAPON_K54,
]
var current_slot: int = 0
var is_reloading: bool = false
var ads_weight: float = 0.0
var is_cover_mounted: bool = false

var frag_count: int = 3
var max_frags: int = 4
var smoke_count: int = 2
var max_smokes: int = 3

var viewmodel_pivot: Node3D = null
var muzzle_point: Node3D = null
var muzzle_light: OmniLight3D = null

var _fp_arms_node: Node3D = null
var _muzzle_flash_mesh: MeshInstance3D = null
var _weapon_models: Dictionary = {} # weapon_id -> Node3D
var _ammo_store: Dictionary = {} # weapon_id -> {mag, reserve, mag_size, reserve_max}
var _fallback_stats: Dictionary = {}

var _fire_held: bool = false
var _semi_auto_consumed: bool = false
var _ads_requested: bool = false
var _last_emitted_ads: bool = false
var _actions_blocked: bool = false

var _fire_cooldown: float = 0.0
var _reload_timer: float = 0.0
var _reload_duration: float = 1.0
var _throw_cooldown: float = 0.0
var _muzzle_flash_timer: float = 0.0
var _muzzle_flash_base_scale: float = 1.0
var _mortar_ready_ratio: float = 1.0

# Procedural kinesthetic animation state
var _sway_time: float = 0.0
var _bob_time: float = 0.0
var _move_speed_ratio: float = 0.0
var _is_sprinting: bool = false
var _is_sliding: bool = false
var _is_grounded: bool = true
var _player_velocity: Vector3 = Vector3.ZERO
var _look_sway_offset: Vector2 = Vector2.ZERO
var _recoil_kick_z: float = 0.0
var _recoil_kick_pitch: float = 0.0
var _recoil_kick_roll: float = 0.0
var _equip_dip: float = 0.0

var _ballistics: ProjectileBallistics = null
var _player_exclude_rid: RID = RID()

var _cached_eb: Node = null
var _cached_audio: Node = null
var _cached_catalog: Node = null
var _cached_state: Node = null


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


func _catalog() -> Node:
	if _cached_catalog == null:
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_catalog = tree.root.get_node_or_null("DataCatalog")
	return _cached_catalog


func _state() -> Node:
	if _cached_state == null:
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_state = tree.root.get_node_or_null("CampaignState")
	return _cached_state


func _ready() -> void:
	_build_fallback_stats()
	_build_viewmodel_rig()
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


func _build_viewmodel_rig() -> void:
	if viewmodel_pivot != null:
		return

	viewmodel_pivot = Node3D.new()
	viewmodel_pivot.name = "ViewmodelPivot"
	add_child(viewmodel_pivot)

	if ResourceLoader.exists(FP_ARMS_PATH):
		var arms_ps: PackedScene = load(FP_ARMS_PATH) as PackedScene
		if arms_ps != null:
			_fp_arms_node = arms_ps.instantiate() as Node3D
			if _fp_arms_node != null:
				_fp_arms_node.name = "FPArms"
				viewmodel_pivot.add_child(_fp_arms_node)
				_disable_shadows_recursive(_fp_arms_node)

	muzzle_point = Node3D.new()
	muzzle_point.name = "MuzzlePoint"
	viewmodel_pivot.add_child(muzzle_point)

	muzzle_light = OmniLight3D.new()
	muzzle_light.name = "MuzzleLight"
	muzzle_light.light_color = Color(1.0, 0.78, 0.36)
	muzzle_light.omni_range = 4.6
	muzzle_light.light_energy = 0.0
	muzzle_light.shadow_enabled = false
	muzzle_point.add_child(muzzle_light)

	_muzzle_flash_mesh = MeshInstance3D.new()
	_muzzle_flash_mesh.name = "MuzzleFlashStar"
	var fmat: StandardMaterial3D = StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.vertex_color_use_as_albedo = true
	fmat.albedo_color = Color(2.6, 1.85, 0.78, 0.96)
	fmat.emission_enabled = true
	fmat.emission = Color(1.0, 0.72, 0.22)
	fmat.emission_energy_multiplier = 4.8
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	fmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_muzzle_flash_mesh.mesh = _build_muzzle_flash_starburst_mesh()
	_muzzle_flash_mesh.material_override = fmat
	_muzzle_flash_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_muzzle_flash_mesh.visible = false
	muzzle_point.add_child(_muzzle_flash_mesh)


func _build_muzzle_flash_starburst_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var col_core: Color = Color(1.0, 0.97, 0.84, 1.0)
	var col_mid: Color = Color(1.0, 0.66, 0.16, 0.88)
	var col_tip: Color = Color(1.0, 0.28, 0.04, 0.0)

	# 3 crossed elongated diamond flame fins along -Z (0, 60, 120 deg around barrel axis)
	var fin_angles: Array[float] = [0.0, PI / 3.0, 2.0 * PI / 3.0]
	var fin_len: float = 0.21
	var fin_half_w: float = 0.046
	var z_root: float = 0.008
	var z_mid: float = -0.058
	var z_tip: float = -fin_len

	for ang in fin_angles:
		var axis_x: float = cos(ang) * fin_half_w
		var axis_y: float = sin(ang) * fin_half_w
		var p_root: Vector3 = Vector3(0.0, 0.0, z_root)
		var p_center: Vector3 = Vector3(0.0, 0.0, z_mid)
		var p_wing_a: Vector3 = Vector3(axis_x, axis_y, z_mid)
		var p_wing_b: Vector3 = Vector3(-axis_x, -axis_y, z_mid)
		var p_tip: Vector3 = Vector3(0.0, 0.0, z_tip)

		# 4 triangles per fin radiating from hot center spine to soft wings & needle tip
		_push_flash_tri(st, p_root, col_core, p_wing_a, col_mid, p_center, col_core)
		_push_flash_tri(st, p_root, col_core, p_center, col_core, p_wing_b, col_mid)
		_push_flash_tri(st, p_center, col_core, p_wing_a, col_mid, p_tip, col_tip)
		_push_flash_tri(st, p_center, col_core, p_tip, col_tip, p_wing_b, col_mid)

	# 6-point radial cross-starburst disc right at muzzle exit (cinematic in ADS & hip-fire)
	var spike_count: int = 6
	var p_disc_center: Vector3 = Vector3(0.0, 0.0, -0.018)
	var inner_r: float = 0.016
	for idx in range(spike_count):
		var a0: float = (float(idx) / float(spike_count)) * TAU
		var a_mid: float = a0 + (PI / float(spike_count))
		var a1: float = ((float(idx) + 1.0) / float(spike_count)) * TAU
		var outer_r: float = 0.074 if (idx % 2 == 0) else 0.056

		var v_in0: Vector3 = Vector3(cos(a0) * inner_r, sin(a0) * inner_r, -0.024)
		var v_tip: Vector3 = Vector3(cos(a_mid) * outer_r, sin(a_mid) * outer_r, -0.042)
		var v_in1: Vector3 = Vector3(cos(a1) * inner_r, sin(a1) * inner_r, -0.024)

		_push_flash_tri(st, p_disc_center, col_core, v_in0, col_mid, v_tip, col_tip)
		_push_flash_tri(st, p_disc_center, col_core, v_tip, col_tip, v_in1, col_mid)

	return st.commit()


func _push_flash_tri(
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


func configure_loadout(primary_id: String, secondary_id: String) -> void:
	_build_fallback_stats()
	_build_viewmodel_rig()

	var p_id: String = primary_id if not _get_weapon_stats(primary_id).is_empty() else GameConstants.WEAPON_AKM
	var s_id: String = secondary_id if not _get_weapon_stats(secondary_id).is_empty() else GameConstants.WEAPON_B41
	weapon_slots = [p_id, s_id, GameConstants.WEAPON_K54]

	_ammo_store.clear()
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
		_ensure_weapon_model(w_id, st)

	is_reloading = false
	_reload_timer = 0.0
	_fire_cooldown = 0.0
	frag_count = 3
	smoke_count = 2
	current_slot = -1
	equip_slot(0)
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("gadget_counts_changed", frag_count, smoke_count, _mortar_ready_ratio)


func equip_slot(slot_idx: int) -> void:
	if weapon_slots.is_empty():
		return
	var clamped_idx: int = clampi(slot_idx, 0, weapon_slots.size() - 1)
	if clamped_idx == current_slot and _weapon_models.has(weapon_slots[clamped_idx]):
		return

	# Cancel any active reload safely on slot switch
	is_reloading = false
	_reload_timer = 0.0
	_fire_cooldown = 0.0
	_semi_auto_consumed = false
	_equip_dip = 1.0

	current_slot = clamped_idx
	var w_id: String = get_current_weapon_id()
	var st: Dictionary = _get_weapon_stats(w_id)
	_ensure_weapon_model(w_id, st)

	for key in _weapon_models.keys():
		var model_n: Node3D = _weapon_models[key] as Node3D
		if is_instance_valid(model_n):
			model_n.visible = (str(key) == w_id)

	if is_instance_valid(_fp_arms_node):
		_fp_arms_node.position = _arr_to_vec3(st.get("arms_offset", [0.0, 0.0, 0.0]), Vector3.ZERO)

	if is_instance_valid(muzzle_point):
		muzzle_point.position = _arr_to_vec3(st.get("muzzle_offset", [0.0, 0.024, -0.58]), Vector3(0.0, 0.024, -0.58))

	var ammo: Dictionary = _get_current_ammo_entry()
	var disp: String = str(st.get("display_name", w_id.to_upper()))
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal(
			"weapon_changed",
			w_id,
			disp,
			int(ammo.get("mag", 0)),
			int(ammo.get("mag_size", 1)),
			int(ammo.get("reserve", 0))
		)
	if _last_emitted_ads:
		_last_emitted_ads = false
		if eb != null:
			eb.emit_signal("weapon_ads_changed", false, w_id)


func set_firing(active: bool) -> void:
	_fire_held = active
	if not active:
		_semi_auto_consumed = false


func set_ads(active: bool) -> void:
	_ads_requested = active
	var effective: bool = active and not is_reloading and not _actions_blocked and not _is_sprinting and not _is_sliding
	if effective != _last_emitted_ads:
		_last_emitted_ads = effective
		var eb: Node = _eb()
		if eb != null:
			eb.emit_signal("weapon_ads_changed", effective, get_current_weapon_id())


func set_actions_blocked(blocked: bool) -> void:
	_actions_blocked = blocked
	if blocked:
		_fire_held = false
		_ads_requested = false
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
	if is_reloading or _actions_blocked:
		return
	var w_id: String = get_current_weapon_id()
	var ammo: Dictionary = _get_current_ammo_entry()
	var mag: int = int(ammo.get("mag", 0))
	var mag_size: int = int(ammo.get("mag_size", 1))
	var reserve: int = int(ammo.get("reserve", 0))
	if mag >= mag_size or reserve <= 0:
		return

	var st: Dictionary = _get_weapon_stats(w_id)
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
	if _actions_blocked or frag_count <= 0 or _throw_cooldown > 0.0:
		return false
	var ballistics: ProjectileBallistics = _resolve_ballistics()
	if ballistics == null:
		return false

	frag_count = maxi(frag_count - 1, 0)
	_throw_cooldown = GRENADE_THROW_COOLDOWN
	var cam: Camera3D = _get_parent_camera()
	var origin: Vector3 = global_position
	var fwd: Vector3 = -global_transform.basis.z.normalized()
	if cam != null:
		fwd = -cam.global_transform.basis.z.normalized()
		origin = cam.global_position + fwd * 0.55 + Vector3(0.0, -0.1, 0.0)

	var throw_vel: Vector3 = fwd * 16.5 + Vector3.UP * 3.8 + _player_velocity * 0.35
	ballistics.spawn_frag_grenade(origin, throw_vel, 3.0, GameConstants.FACTION_VN, "QUAN-31")
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("gadget_counts_changed", frag_count, smoke_count, _mortar_ready_ratio)
	return true


func throw_smoke() -> bool:
	if _actions_blocked or smoke_count <= 0 or _throw_cooldown > 0.0:
		return false
	var ballistics: ProjectileBallistics = _resolve_ballistics()
	if ballistics == null:
		return false

	smoke_count = maxi(smoke_count - 1, 0)
	_throw_cooldown = GRENADE_THROW_COOLDOWN
	var cam: Camera3D = _get_parent_camera()
	var origin: Vector3 = global_position
	var fwd: Vector3 = -global_transform.basis.z.normalized()
	if cam != null:
		fwd = -cam.global_transform.basis.z.normalized()
		origin = cam.global_position + fwd * 0.55 + Vector3(0.0, -0.1, 0.0)

	var throw_vel: Vector3 = fwd * 14.5 + Vector3.UP * 3.2 + _player_velocity * 0.30
	ballistics.spawn_smoke_grenade(origin, throw_vel, 1.8, 6.5, 16.0)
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
		"slot": current_slot,
		"frags": frag_count,
		"smokes": smoke_count,
	}


func get_ads_fov() -> float:
	var st: Dictionary = _get_weapon_stats(get_current_weapon_id())
	return float(st.get("ads_fov", 50.0))


func get_ads_weight() -> float:
	return ads_weight


func get_muzzle_world_pos() -> Vector3:
	if is_instance_valid(muzzle_point):
		return muzzle_point.global_position
	return global_position + (-global_transform.basis.z * 0.5)


func _physics_process(delta: float) -> void:
	if _fire_cooldown > 0.0:
		_fire_cooldown = maxf(_fire_cooldown - delta, 0.0)
	if _throw_cooldown > 0.0:
		_throw_cooldown = maxf(_throw_cooldown - delta, 0.0)

	if is_reloading:
		_reload_timer -= delta
		if _reload_timer <= 0.0:
			_complete_reload()

	if _fire_held and not _actions_blocked and not is_reloading:
		_try_fire()


func _process(delta: float) -> void:
	_update_muzzle_flash(delta)
	_update_viewmodel_kinesthetics(delta)


func _try_fire() -> void:
	var w_id: String = get_current_weapon_id()
	var st: Dictionary = _get_weapon_stats(w_id)
	var is_auto: bool = bool(st.get("automatic", true))
	if not is_auto and _semi_auto_consumed:
		return

	var entry: Dictionary = _get_current_ammo_entry()
	var mag: int = int(entry.get("mag", 0))
	var mag_size: int = int(entry.get("mag_size", 1))
	var reserve: int = int(entry.get("reserve", 0))

	if mag <= 0:
		if reserve > 0:
			start_reload()
		_semi_auto_consumed = true
		return

	if _fire_cooldown > 0.0:
		return

	# Consume 1 round safely (never negative)
	mag = maxi(mag - 1, 0)
	entry["mag"] = mag
	_ammo_store[w_id] = entry
	_semi_auto_consumed = true

	var rpm: float = maxf(float(st.get("rpm", 600.0)), 1.0)
	_fire_cooldown = 60.0 / rpm

	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("weapon_ammo_changed", w_id, mag, mag_size, reserve)

	# Compute firing origin & direction with spread
	var cam: Camera3D = _get_parent_camera()
	var cam_pos: Vector3 = cam.global_position if cam != null else global_position
	var cam_basis: Basis = cam.global_transform.basis if cam != null else global_transform.basis
	var cam_fwd: Vector3 = -cam_basis.z.normalized()
	var cam_right: Vector3 = cam_basis.x.normalized()
	var cam_up: Vector3 = cam_basis.y.normalized()

	var spread_hip: float = float(st.get("spread_hip", 2.5))
	var spread_ads: float = float(st.get("spread_ads", 0.35))
	var spread_deg: float = lerpf(spread_hip, spread_ads, ads_weight)
	spread_deg += _move_speed_ratio * (1.15 if ads_weight < 0.5 else 0.22)
	if is_cover_mounted:
		spread_deg *= 0.45

	var spread_rad: float = deg_to_rad(spread_deg)
	var angle: float = randf() * TAU
	var radius_s: float = sqrt(randf()) * spread_rad
	var shoot_dir: Vector3 = (cam_fwd + cam_right * (cos(angle) * radius_s) + cam_up * (sin(angle) * radius_s)).normalized()

	var muzzle_pos: Vector3 = get_muzzle_world_pos()
	var disp_name: String = str(st.get("display_name", w_id.to_upper()))

	# Trigger muzzle flash & sound
	_muzzle_flash_timer = MUZZLE_FLASH_DURATION
	if is_instance_valid(muzzle_light):
		muzzle_light.light_energy = 2.8
	if is_instance_valid(_muzzle_flash_mesh):
		var w_flash_scale: float = 1.0
		match w_id:
			GameConstants.WEAPON_K54:
				w_flash_scale = 0.62
			GameConstants.WEAPON_M79:
				w_flash_scale = 0.85
			GameConstants.WEAPON_RPD:
				w_flash_scale = 1.15
			GameConstants.WEAPON_B41:
				w_flash_scale = 1.35
			_:
				w_flash_scale = 1.0
		_muzzle_flash_base_scale = w_flash_scale * randf_range(0.88, 1.18)
		_muzzle_flash_mesh.visible = true
		_muzzle_flash_mesh.rotation.z = randf() * TAU
		_muzzle_flash_mesh.scale = Vector3(
			_muzzle_flash_base_scale,
			_muzzle_flash_base_scale,
			_muzzle_flash_base_scale * randf_range(0.92, 1.16)
		)

	if eb != null:
		eb.emit_signal("weapon_fired", w_id, muzzle_pos, shoot_dir, true)
	var au: Node = _audio()
	if au != null:
		au.call("play_weapon_shot", w_id, muzzle_pos, true)

	# Apply kinesthetic recoil kick (mount cuts recoil by 55%)
	var recoil_scale: float = 0.45 if is_cover_mounted else 1.0
	if ads_weight > 0.5:
		recoil_scale *= 0.80
	var kick_z: float = float(st.get("recoil_kick_z", 0.045)) * recoil_scale
	var pitch_deg: float = float(st.get("recoil_pitch", 1.2)) * recoil_scale
	var yaw_range: float = float(st.get("recoil_yaw", 0.5)) * recoil_scale
	var yaw_deg: float = randf_range(-yaw_range, yaw_range)

	_recoil_kick_z = clampf(_recoil_kick_z + kick_z, 0.0, 0.14)
	_recoil_kick_pitch = clampf(_recoil_kick_pitch + deg_to_rad(pitch_deg * 1.4), 0.0, deg_to_rad(14.0))
	_recoil_kick_roll = clampf(_recoil_kick_roll + randf_range(-0.04, 0.04) * recoil_scale, -0.09, 0.09)
	recoil_kick_applied.emit(pitch_deg, yaw_deg)

	# Execute projectile OR hitscan ballistics
	if bool(st.get("is_projectile", false)):
		_fire_projectile(w_id, st, cam_pos, shoot_dir, disp_name)
	else:
		_fire_hitscan(st, cam_pos, shoot_dir, disp_name)


func _fire_projectile(w_id: String, st: Dictionary, cam_pos: Vector3, shoot_dir: Vector3, disp_name: String) -> void:
	var ballistics: ProjectileBallistics = _resolve_ballistics()
	if ballistics == null:
		return
	var spawn_origin: Vector3 = cam_pos + shoot_dir * 0.60
	var proj_speed: float = float(st.get("projectile_speed", 50.0))
	var blast_dmg: float = float(st.get("blast_damage", 200.0))
	var blast_rad: float = float(st.get("blast_radius", 6.0))
	if w_id == GameConstants.WEAPON_B41:
		ballistics.spawn_rocket(spawn_origin, shoot_dir, proj_speed, blast_dmg, blast_rad, GameConstants.FACTION_VN, "QUAN-31", disp_name)
	else:
		ballistics.spawn_grenade_40mm(spawn_origin, shoot_dir, proj_speed, blast_dmg, blast_rad, GameConstants.FACTION_VN, "QUAN-31")


func _fire_hitscan(st: Dictionary, cam_pos: Vector3, shoot_dir: Vector3, disp_name: String) -> void:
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
		# Do not friendly-fire allied VN squadmates
		if comp.faction == GameConstants.FACTION_VN:
			return
		var hit_zone: int = _detect_hit_zone(col_node, root_target, hit_pos, hit_normal)
		var raw_dmg: float = base_dmg
		if hit_zone == GameConstants.HitZone.HEAD:
			# Normalize so weapon's headshot_mult determines final headshot damage cleanly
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
			if au != null:
				au.call("play_hitmarker", killed, is_hs)
	elif root_target != null and (root_target.is_in_group("destructible") or root_target.has_method("apply_damage")):
		_invoke_destructible_damage(root_target, base_dmg * pen_power, dmg_type, hit_pos, cam_pos, "QUAN-31", disp_name)


func _complete_reload() -> void:
	is_reloading = false
	_reload_timer = 0.0

	var w_id: String = get_current_weapon_id()
	var entry: Dictionary = _get_current_ammo_entry()
	var mag: int = int(entry.get("mag", 0))
	var mag_size: int = int(entry.get("mag_size", 1))
	var reserve: int = int(entry.get("reserve", 0))

	var needed: int = maxi(mag_size - mag, 0)
	var loaded: int = mini(needed, reserve)
	mag += loaded
	reserve = maxi(reserve - loaded, 0)

	entry["mag"] = mag
	entry["reserve"] = reserve
	_ammo_store[w_id] = entry

	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("weapon_ammo_changed", w_id, mag, mag_size, reserve)
		eb.emit_signal("weapon_reload_finished", w_id)


func _update_muzzle_flash(delta: float) -> void:
	if _muzzle_flash_timer > 0.0:
		_muzzle_flash_timer = maxf(_muzzle_flash_timer - delta, 0.0)
		var ratio: float = _muzzle_flash_timer / MUZZLE_FLASH_DURATION
		if is_instance_valid(muzzle_light):
			muzzle_light.light_energy = 2.8 * ratio
		if is_instance_valid(_muzzle_flash_mesh):
			var dyn_s: float = _muzzle_flash_base_scale * lerpf(0.62, 1.0, ratio)
			_muzzle_flash_mesh.scale = Vector3(dyn_s, dyn_s, dyn_s)
			if _muzzle_flash_timer <= 0.0:
				_muzzle_flash_mesh.visible = false
	else:
		if is_instance_valid(muzzle_light) and muzzle_light.light_energy > 0.0:
			muzzle_light.light_energy = 0.0


func _update_viewmodel_kinesthetics(delta: float) -> void:
	if not is_instance_valid(viewmodel_pivot):
		return

	var w_id: String = get_current_weapon_id()
	var st: Dictionary = _get_weapon_stats(w_id)

	var want_ads: bool = _ads_requested and not is_reloading and not _actions_blocked and not _is_sprinting and not _is_sliding
	var target_ads: float = 1.0 if want_ads else 0.0
	ads_weight = move_toward(ads_weight, target_ads, delta * ADS_BLEND_SPEED)
	if want_ads != _last_emitted_ads and (ads_weight > 0.5 or ads_weight < 0.05):
		_last_emitted_ads = want_ads
		var eb: Node = _eb()
		if eb != null:
			eb.emit_signal("weapon_ads_changed", want_ads, w_id)

	# Decay springs
	_recoil_kick_z = lerpf(_recoil_kick_z, 0.0, minf(delta * 16.0, 1.0))
	_recoil_kick_pitch = lerpf(_recoil_kick_pitch, 0.0, minf(delta * 14.0, 1.0))
	_recoil_kick_roll = lerpf(_recoil_kick_roll, 0.0, minf(delta * 14.0, 1.0))
	_look_sway_offset = _look_sway_offset.lerp(Vector2.ZERO, minf(delta * 10.0, 1.0))
	_equip_dip = move_toward(_equip_dip, 0.0, delta * 3.8)

	# Breathing & walk/sprint bob
	_sway_time += delta * 1.4
	if _is_grounded and _move_speed_ratio > 0.05:
		var bob_rate: float = 11.5 if _is_sprinting else 7.8
		_bob_time += delta * bob_rate * clampf(_move_speed_ratio, 0.35, 1.25)

	var damp: float = lerpf(1.0, 0.12, ads_weight)
	if is_cover_mounted:
		damp *= 0.45
	var breath_x: float = sin(_sway_time) * 0.0020 * damp
	var breath_y: float = cos(_sway_time * 2.0) * 0.0016 * damp

	var bob_amp: float = _move_speed_ratio * (0.015 if _is_sprinting else 0.0085) * damp
	if not _is_grounded or _is_sliding:
		bob_amp *= 0.25
	var bob_x: float = cos(_bob_time) * bob_amp
	var bob_y: float = absf(sin(_bob_time)) * bob_amp * 1.15

	# Crisp reload dip/cant curve with subtle bolt-rack pulse near completion
	var reload_curve: float = 0.0
	var reload_rack_z: float = 0.0
	if is_reloading and _reload_duration > 0.01:
		var prog: float = clampf(1.0 - (_reload_timer / _reload_duration), 0.0, 1.0)
		reload_curve = pow(sin(prog * PI), 0.85)
		if prog > 0.78 and prog < 0.94:
			var rack_t: float = (prog - 0.78) / 0.16
			reload_rack_z = sin(rack_t * PI) * 0.022

	var hip_pos: Vector3 = _arr_to_vec3(st.get("hip_pos", [0.19, -0.20, -0.34]), Vector3(0.19, -0.20, -0.34))
	var ads_pos: Vector3 = _arr_to_vec3(st.get("ads_pos", [0.0, -0.068, -0.26]), Vector3(0.0, -0.068, -0.26))
	var base_pos: Vector3 = hip_pos.lerp(ads_pos, ads_weight)

	var pos_offset: Vector3 = Vector3(
		breath_x + bob_x + _look_sway_offset.x * damp,
		breath_y - bob_y + _look_sway_offset.y * damp - reload_curve * 0.12 - _equip_dip * 0.15,
		_recoil_kick_z + reload_curve * 0.036 + reload_rack_z
	)
	if _actions_blocked:
		pos_offset.y -= 0.22
	viewmodel_pivot.position = base_pos + pos_offset

	var sprint_tilt_x: float = deg_to_rad(-10.0) if (_is_sprinting and not _is_sliding) else 0.0
	var sprint_tilt_y: float = deg_to_rad(18.0) if (_is_sprinting and not _is_sliding) else 0.0
	var slide_roll: float = deg_to_rad(-12.0) if _is_sliding else 0.0
	var ads_kick_damp: float = lerpf(1.0, 0.65, ads_weight)

	var rot_x: float = _recoil_kick_pitch * ads_kick_damp + sprint_tilt_x * (1.0 - ads_weight) - reload_curve * deg_to_rad(20.0) - _equip_dip * deg_to_rad(24.0)
	var rot_y: float = sprint_tilt_y * (1.0 - ads_weight) + _look_sway_offset.x * 1.4 * damp + reload_curve * deg_to_rad(13.0)
	var rot_z: float = _recoil_kick_roll * ads_kick_damp + slide_roll * (1.0 - ads_weight) + reload_curve * deg_to_rad(26.0)
	viewmodel_pivot.rotation = Vector3(rot_x, rot_y, rot_z)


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
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	var nodes: Array[Node] = tree.get_nodes_in_group("projectile_ballistics")
	for n in nodes:
		if n is ProjectileBallistics and is_instance_valid(n):
			_ballistics = n as ProjectileBallistics
			return _ballistics
	return null


func _get_parent_camera() -> Camera3D:
	var p: Node = get_parent()
	if p is Camera3D:
		return p as Camera3D
	return null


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


func _build_fallback_stats() -> void:
	if not _fallback_stats.is_empty():
		return
	_fallback_stats = {
		"akm": {
			"id": "akm", "display_name": "AKM 7.62mm", "category": "rifle",
			"model_path": "res://assets/models/weapons/akm_rifle.glb",
			"damage": 40.0, "headshot_mult": 2.6, "rpm": 600.0, "automatic": true,
			"mag_size": 30, "reserve_max": 180, "reload_time": 2.1,
			"spread_hip": 2.5, "spread_ads": 0.32, "recoil_pitch": 1.35, "recoil_yaw": 0.55,
			"recoil_kick_z": 0.048, "ads_fov": 48.0, "muzzle_offset": [0.0, 0.024, -0.58],
			"hip_pos": [0.19, -0.20, -0.34], "ads_pos": [0.0, -0.068, -0.26],
			"arms_offset": [0.0, 0.0, 0.0], "is_projectile": false,
			"projectile_speed": 0.0, "blast_radius": 0.0, "blast_damage": 0.0,
			"penetration_power": 1.25, "range_max": 240.0, "damage_type": 0,
		},
		"rpd": {
			"id": "rpd", "display_name": "RPD 7.62mm", "category": "lmg",
			"model_path": "res://assets/models/weapons/rpd_lmg.glb",
			"damage": 36.0, "headshot_mult": 2.3, "rpm": 650.0, "automatic": true,
			"mag_size": 100, "reserve_max": 300, "reload_time": 3.6,
			"spread_hip": 3.6, "spread_ads": 0.62, "recoil_pitch": 1.05, "recoil_yaw": 0.72,
			"recoil_kick_z": 0.038, "ads_fov": 52.0, "muzzle_offset": [0.0, 0.028, -0.69],
			"hip_pos": [0.21, -0.22, -0.35], "ads_pos": [0.0, -0.068, -0.32],
			"arms_offset": [0.0, -0.004, -0.02], "is_projectile": false,
			"projectile_speed": 0.0, "blast_radius": 0.0, "blast_damage": 0.0,
			"penetration_power": 1.45, "range_max": 280.0, "damage_type": 0,
		},
		"b41": {
			"id": "b41", "display_name": "B41 (RPG-7)", "category": "launcher",
			"model_path": "res://assets/models/weapons/b41_rpg7.glb",
			"damage": 450.0, "headshot_mult": 1.0, "rpm": 24.0, "automatic": false,
			"mag_size": 1, "reserve_max": 5, "reload_time": 2.9,
			"spread_hip": 1.8, "spread_ads": 0.25, "recoil_pitch": 3.4, "recoil_yaw": 0.75,
			"recoil_kick_z": 0.11, "ads_fov": 44.0, "muzzle_offset": [0.0, 0.020, -0.83],
			"hip_pos": [0.23, -0.20, -0.26], "ads_pos": [0.036, -0.088, -0.22],
			"arms_offset": [0.0, -0.015, -0.14], "is_projectile": true,
			"projectile_speed": 68.0, "blast_radius": 7.5, "blast_damage": 380.0,
			"penetration_power": 4.5, "range_max": 240.0, "damage_type": 5,
		},
		"m79": {
			"id": "m79", "display_name": "M79 40mm", "category": "launcher",
			"model_path": "res://assets/models/weapons/m79_launcher.glb",
			"damage": 165.0, "headshot_mult": 1.2, "rpm": 35.0, "automatic": false,
			"mag_size": 1, "reserve_max": 12, "reload_time": 1.9,
			"spread_hip": 2.1, "spread_ads": 0.42, "recoil_pitch": 2.4, "recoil_yaw": 0.48,
			"recoil_kick_z": 0.085, "ads_fov": 56.0, "muzzle_offset": [0.0, 0.024, -0.43],
			"hip_pos": [0.19, -0.20, -0.32], "ads_pos": [0.0, -0.064, -0.24],
			"arms_offset": [0.0, 0.0, 0.01], "is_projectile": true,
			"projectile_speed": 38.0, "blast_radius": 5.5, "blast_damage": 155.0,
			"penetration_power": 2.4, "range_max": 150.0, "damage_type": 1,
		},
		"k54": {
			"id": "k54", "display_name": "K54 7.62mm", "category": "pistol",
			"model_path": "res://assets/models/weapons/k54_pistol.glb",
			"damage": 32.0, "headshot_mult": 2.4, "rpm": 360.0, "automatic": false,
			"mag_size": 8, "reserve_max": 48, "reload_time": 1.45,
			"spread_hip": 1.9, "spread_ads": 0.38, "recoil_pitch": 1.6, "recoil_yaw": 0.45,
			"recoil_kick_z": 0.042, "ads_fov": 60.0, "muzzle_offset": [0.0, 0.030, -0.175],
			"hip_pos": [0.17, -0.18, -0.33], "ads_pos": [0.0, -0.050, -0.23],
			"arms_offset": [0.0, 0.012, -0.03], "is_projectile": false,
			"projectile_speed": 0.0, "blast_radius": 0.0, "blast_damage": 0.0,
			"penetration_power": 0.65, "range_max": 90.0, "damage_type": 0,
		},
	}
