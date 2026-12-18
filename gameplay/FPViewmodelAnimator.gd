class_name FPViewmodelAnimator
extends Node3D

# Skeletal First-Person Arms + Articulated Weapon Sub-Part Procedural Animator
# Drives fp_arms.glb (53-bone Skeleton3D + 28 AnimationPlayer clips, graceful fallback to 16 legacy clips)
# in lockstep with per-weapon moving mechanics (BoltCarrier, Magazine, SelectorSwitch, Trigger, DrumMag,
# TopCover, Bipod, PG7_Warhead, HingedBarrel, Shell40mm, Slide) and second-order spring kinesthetics.

const FP_ARMS_PATH: String = "res://assets/models/weapons/fp_arms.glb"
const F1_GRENADE_PATH: String = "res://assets/models/weapons/f1_grenade.glb"
const SMOKE_GRENADE_PATH: String = "res://assets/models/weapons/smoke_grenade.glb"

const CLIP_IDLE: String = "idle_hold"
const CLIP_FIRE: String = "fire_recoil"
const CLIP_RELOAD: String = "reload_rifle"
const CLIP_GRENADE: String = "grenade_throw"
const CLIP_BANDAGE: String = "bandage_wrap"
const CLIP_SPRINT: String = "sprint_low"

const GRENADE_ANIM_DURATION: float = 0.56
const GRENADE_RELEASE_TIME: float = 0.34

const TRACKED_PART_NAMES: Array[String] = [
	"BoltCarrier",
	"Magazine",
	"SelectorSwitch",
	"Trigger",
	"DrumMag",
	"TopCover",
	"Bipod",
	"PG7_Warhead",
	"HingedBarrel",
	"Shell40mm",
	"Slide",
]

var _arms_root: Node3D = null
var _skeleton: Skeleton3D = null
var _anim_player: AnimationPlayer = null
var _clip_map: Dictionary = {} # base_name -> StringName
var _clip_lengths: Dictionary = {} # base_name -> float

var _left_hand_anchor: Node3D = null
var _held_frag_node: Node3D = null
var _held_smoke_node: Node3D = null
var _held_bandage_node: Node3D = null

var _current_weapon_id: String = GameConstants.WEAPON_AKM
var _weapon_root: Node3D = null
var _parts: Dictionary = {} # part_name -> Node3D
var _rest_pos: Dictionary = {} # part_name -> Vector3
var _rest_rot: Dictionary = {} # part_name -> Vector3
var _weapon_rest_db: Dictionary = {} # weapon_instance_id -> { "pos": Dictionary, "rot": Dictionary }

# Procedural locomotion & stance springs
var _sway_time: float = 0.0
var _bob_time: float = 0.0
var _sprint_blend: float = 0.0
var _stance_roll: float = 0.0
var _stance_y: float = 0.0
var _stance_z: float = 0.0
var _lean_smooth: float = 0.0
var _bipod_deploy: float = 0.0

# Second-order damped spring physics (scaled by weapon weight_inertia)
var _sway_pos: Vector2 = Vector2.ZERO
var _sway_vel: Vector2 = Vector2.ZERO
var _sway_rot: Vector2 = Vector2.ZERO
var _sway_rot_vel: Vector2 = Vector2.ZERO
var _land_dip: float = 0.0
var _land_vel: float = 0.0
var _strafe_roll: float = 0.0
var _strafe_roll_vel: float = 0.0
var _last_weight_inertia: float = 1.0

# Firing, bolt/slide blowback, shoulder-pivot harmonics & selector springs
var _recoil_z: float = 0.0
var _recoil_pitch: float = 0.0
var _recoil_yaw: float = 0.0
var _recoil_roll: float = 0.0
var _shot_harmonic_amp: float = 0.0
var _shot_harmonic_phase: float = 0.0
var _shot_lateral_jitter: float = 0.0
var _shoulder_torque_pitch: float = 0.0
var _bolt_cycle: float = 0.0
var _trigger_pull: float = 0.0
var _selector_angle: float = 0.0
var _selector_target_angle: float = 0.0
var _selector_bump: float = 0.0
var _fire_anim_timer: float = 0.0

# State tracking for reload, draw, inspect, grenade throw & self-bandage
var _was_reloading: bool = false
var _was_tactical_reload: bool = false
var _was_drawing: bool = false
var _was_inspecting: bool = false
var _reload_duration: float = 2.0
var _mag_is_empty: bool = false

var _grenade_anim_elapsed: float = -1.0
var _grenade_anim_type: int = GameConstants.GrenadeType.FRAG

var _bandaging_active: bool = false
var _bandage_progress: float = 0.0
var _bandage_blend: float = 0.0

var _active_clip_key: String = ""
var _pending_arms_offset: Vector3 = Vector3.ZERO
var _initialized: bool = false


func _ready() -> void:
	setup_arms()


func _exit_tree() -> void:
	_parts.clear()
	_rest_pos.clear()
	_rest_rot.clear()
	_weapon_rest_db.clear()
	_clip_map.clear()
	_clip_lengths.clear()
	_weapon_root = null
	_arms_root = null
	_skeleton = null
	_anim_player = null
	_left_hand_anchor = null
	_held_frag_node = null
	_held_smoke_node = null
	_held_bandage_node = null
	_active_clip_key = ""
	_pending_arms_offset = Vector3.ZERO
	_sway_pos = Vector2.ZERO
	_sway_vel = Vector2.ZERO
	_sway_rot = Vector2.ZERO
	_sway_rot_vel = Vector2.ZERO
	_land_dip = 0.0
	_land_vel = 0.0
	_strafe_roll = 0.0
	_strafe_roll_vel = 0.0
	_shot_harmonic_amp = 0.0
	_shot_harmonic_phase = 0.0
	_shot_lateral_jitter = 0.0
	_shoulder_torque_pitch = 0.0
	_was_reloading = false
	_was_tactical_reload = false
	_was_drawing = false
	_was_inspecting = false


func setup_arms() -> void:
	if _initialized:
		return
	_initialized = true

	if ResourceLoader.exists(FP_ARMS_PATH):
		var arms_ps: PackedScene = load(FP_ARMS_PATH) as PackedScene
		if arms_ps != null:
			_arms_root = arms_ps.instantiate() as Node3D
			if _arms_root != null:
				_arms_root.name = "FPArms"
				_arms_root.position = _pending_arms_offset
				add_child(_arms_root)
				_disable_shadows_recursive(_arms_root)
				_skeleton = _find_node_of_type(_arms_root, "Skeleton3D") as Skeleton3D
				_anim_player = _find_node_of_type(_arms_root, "AnimationPlayer") as AnimationPlayer
				_cache_animation_clips()

	_build_hand_props()
	_play_clip(get_hold_clip_for_weapon(_current_weapon_id), 0.0, 1.0, true)
	if is_instance_valid(_anim_player):
		_anim_player.advance(0.0)


func bind_weapon(weapon_id: String, weapon_root: Node3D, mag_empty: bool = false, fire_mode: int = GameConstants.FireMode.AUTO) -> void:
	setup_arms()
	reset_all_parts_to_rest()
	if is_instance_valid(_weapon_root):
		_weapon_root.position = Vector3.ZERO
		_weapon_root.rotation = Vector3.ZERO

	_current_weapon_id = weapon_id
	_weapon_root = weapon_root
	_parts.clear()
	_rest_pos.clear()
	_rest_rot.clear()
	_was_reloading = false
	_was_tactical_reload = false
	_was_drawing = false
	_was_inspecting = false
	_bolt_cycle = 0.0
	_trigger_pull = 0.0
	_fire_anim_timer = 0.0
	_shot_harmonic_amp = 0.0
	_shot_harmonic_phase = 0.0
	_shot_lateral_jitter = 0.0
	_shoulder_torque_pitch = 0.0
	_mag_is_empty = mag_empty
	_selector_target_angle = deg_to_rad(-14.0) if fire_mode == GameConstants.FireMode.SEMI else 0.0
	_selector_angle = _selector_target_angle

	if not is_instance_valid(_weapon_root):
		if not _bandaging_active and _grenade_anim_elapsed < 0.0:
			_play_clip(get_hold_clip_for_weapon(weapon_id), 0.0, 1.0, true)
			if is_instance_valid(_anim_player):
				_anim_player.advance(0.0)
		return

	var inst_id: int = _weapon_root.get_instance_id()
	var has_saved_rest: bool = _weapon_rest_db.has(inst_id)
	var saved_pos_map: Dictionary = {}
	var saved_rot_map: Dictionary = {}
	if has_saved_rest:
		var db_entry: Dictionary = _weapon_rest_db[inst_id] as Dictionary
		saved_pos_map = db_entry.get("pos", {}) as Dictionary
		saved_rot_map = db_entry.get("rot", {}) as Dictionary

	_collect_weapon_parts(_weapon_root)

	for part_name_v in _parts.keys():
		var part_name: String = str(part_name_v)
		var part_node: Node3D = _parts[part_name] as Node3D
		if not is_instance_valid(part_node):
			continue
		if has_saved_rest and saved_pos_map.has(part_name):
			_rest_pos[part_name] = saved_pos_map[part_name] as Vector3
			_rest_rot[part_name] = saved_rot_map[part_name] as Vector3
		else:
			_rest_pos[part_name] = part_node.position
			_rest_rot[part_name] = part_node.rotation
			saved_pos_map[part_name] = part_node.position
			saved_rot_map[part_name] = part_node.rotation

	if not has_saved_rest:
		_weapon_rest_db[inst_id] = {
			"pos": saved_pos_map,
			"rot": saved_rot_map,
		}

	reset_all_parts_to_rest()
	_apply_static_ammo_and_selector_pose()
	if not _bandaging_active and _grenade_anim_elapsed < 0.0:
		_play_clip(get_hold_clip_for_weapon(weapon_id), 0.0, 1.0, true)
		if is_instance_valid(_anim_player):
			_anim_player.advance(0.0)


func set_arms_offset(offset: Vector3) -> void:
	_pending_arms_offset = offset
	if is_instance_valid(_arms_root):
		_arms_root.position = offset


func get_arms_root() -> Node3D:
	return _arms_root


func get_skeleton() -> Skeleton3D:
	return _skeleton


func get_animation_player() -> AnimationPlayer:
	return _anim_player


func get_hold_clip_for_weapon(weapon_id: String) -> String:
	var key: String = "hold_" + weapon_id
	if _clip_map.has(key):
		return key
	return CLIP_IDLE


func get_reload_clip_for_weapon(weapon_id: String) -> String:
	var key: String = "reload_" + weapon_id
	if _clip_map.has(key):
		return key
	return CLIP_RELOAD


func get_tactical_reload_clip_for_weapon(weapon_id: String) -> String:
	var tac_key: String = "reload_" + weapon_id + "_tac"
	if _clip_map.has(tac_key):
		return tac_key
	return get_reload_clip_for_weapon(weapon_id)


func get_draw_clip_for_weapon(weapon_id: String) -> String:
	var draw_key: String = "draw_" + weapon_id
	if _clip_map.has(draw_key):
		return draw_key
	return get_hold_clip_for_weapon(weapon_id)


func get_inspect_clip_for_weapon(weapon_id: String) -> String:
	var inspect_key: String = "inspect_" + weapon_id
	if _clip_map.has(inspect_key):
		return inspect_key
	return get_hold_clip_for_weapon(weapon_id)


func notify_landing_impact(strength: float) -> void:
	var s: float = clampf(strength, 0.0, 1.5)
	if s <= 0.001:
		return
	var w_scale: float = 0.42 + 0.28 * clampf(_last_weight_inertia, 0.45, 2.0)
	_land_vel = clampf(_land_vel - s * w_scale, -1.8, 1.2)


func get_spring_telemetry() -> Dictionary:
	return {
		"sway_pos": _sway_pos,
		"sway_vel": _sway_vel,
		"sway_rot": _sway_rot,
		"sway_rot_vel": _sway_rot_vel,
		"land_dip": _land_dip,
		"land_vel": _land_vel,
		"strafe_roll": _strafe_roll,
		"weight_inertia": _last_weight_inertia,
		"shot_harmonic_amp": _shot_harmonic_amp,
		"shoulder_torque_pitch": _shoulder_torque_pitch,
	}


func get_active_clip_key() -> String:
	return _active_clip_key


func get_cached_part(part_name: String) -> Node3D:
	if _parts.has(part_name):
		var n: Node3D = _parts[part_name] as Node3D
		if is_instance_valid(n):
			return n
	return null


func notify_shot_fired(
	weapon_id: String,
	mag_remaining: int,
	kick_z: float,
	pitch_deg: float,
	roll_deg: float
) -> void:
	_current_weapon_id = weapon_id
	_mag_is_empty = (mag_remaining <= 0)
	_bolt_cycle = 1.0
	_trigger_pull = 1.0
	_fire_anim_timer = 0.22

	var pitch_mult: float = 1.25 if weapon_id == GameConstants.WEAPON_M79 else 1.0
	_recoil_z = clampf(_recoil_z + kick_z, 0.0, 0.042)
	_recoil_pitch = clampf(_recoil_pitch + deg_to_rad(pitch_deg * 0.55 * pitch_mult), 0.0, deg_to_rad(8.5))
	_recoil_yaw = clampf(_recoil_yaw + deg_to_rad(-pitch_deg * 0.14 if weapon_id == GameConstants.WEAPON_AKM else randf_range(-0.35, 0.35)), deg_to_rad(-4.5), deg_to_rad(4.5))
	_recoil_roll = clampf(_recoil_roll + deg_to_rad(roll_deg * 0.85), deg_to_rad(-6.5), deg_to_rad(6.5))

	# Crisp shoulder-pivot receiver/bolt kick harmonics & rear-shoulder torque impulse
	var cal_imp: float = 1.0
	match weapon_id:
		GameConstants.WEAPON_K54:
			cal_imp = 0.72
		GameConstants.WEAPON_RPD:
			cal_imp = 1.12
		GameConstants.WEAPON_M79:
			cal_imp = 1.35
		GameConstants.WEAPON_B41:
			cal_imp = 1.55
	_shot_harmonic_amp = clampf(maxf(_shot_harmonic_amp, 0.0055 * cal_imp) + 0.0018 * cal_imp, 0.0, 0.014)
	_shot_harmonic_phase = 0.0
	_shot_lateral_jitter = clampf(_shot_lateral_jitter + randf_range(-1.0, 1.0) * 0.0038 * cal_imp, -0.008, 0.008)
	_shoulder_torque_pitch = clampf(_shoulder_torque_pitch + deg_to_rad(clampf(pitch_deg * 0.95, 0.45, 2.8) * cal_imp), 0.0, deg_to_rad(4.6))

	# Immediate visual state for B41 warhead launch and K54 slide lock
	if weapon_id == GameConstants.WEAPON_B41:
		var warhead: Node3D = get_cached_part("PG7_Warhead")
		if warhead != null:
			warhead.visible = (mag_remaining > 0)

	# Keep per-weapon hold_<id> playing so both hands remain locked to the exact
	# grip/forend while procedural recoil kicks the entire ViewmodelPivot.
	if not _bandaging_active and _grenade_anim_elapsed < 0.0:
		var hold_clip: String = get_hold_clip_for_weapon(weapon_id)
		if _active_clip_key != hold_clip or (is_instance_valid(_anim_player) and not _anim_player.is_playing()):
			_play_clip(hold_clip, 0.04, 1.0, false)


func set_ammo_empty_state(weapon_id: String, is_empty: bool) -> void:
	if weapon_id == _current_weapon_id:
		_mag_is_empty = is_empty
		if weapon_id == GameConstants.WEAPON_B41:
			var warhead: Node3D = get_cached_part("PG7_Warhead")
			if warhead != null:
				warhead.visible = not is_empty


func play_fire_mode_switch(fire_mode: int) -> void:
	_selector_target_angle = deg_to_rad(-14.0) if fire_mode == GameConstants.FireMode.SEMI else 0.0
	_selector_bump = 1.0


func play_grenade_throw(grenade_type: int) -> void:
	_grenade_anim_type = grenade_type
	_grenade_anim_elapsed = 0.0
	var clip_len: float = float(_clip_lengths.get(CLIP_GRENADE, 0.875))
	var spd: float = clampf(clip_len / maxf(GRENADE_ANIM_DURATION, 0.25), 1.0, 2.2)
	_play_clip(CLIP_GRENADE, 0.06, spd, true)


func set_bandaging(active: bool, progress: float = 0.0) -> void:
	var started: bool = active and not _bandaging_active
	_bandaging_active = active
	_bandage_progress = clampf(progress, 0.0, 1.0)
	if started:
		_play_clip(CLIP_BANDAGE, 0.08, 1.0, true)


func is_grenade_anim_active() -> bool:
	return _grenade_anim_elapsed >= 0.0


func reset_all_parts_to_rest() -> void:
	for part_name_v in _parts.keys():
		var part_name: String = str(part_name_v)
		var part_node: Node3D = _parts[part_name] as Node3D
		if not is_instance_valid(part_node):
			continue
		if _rest_pos.has(part_name):
			part_node.position = _rest_pos[part_name] as Vector3
		if _rest_rot.has(part_name):
			part_node.rotation = _rest_rot[part_name] as Vector3
		part_node.visible = true


func update_animation(delta: float, state: Dictionary) -> Dictionary:
	setup_arms()

	var w_id: String = str(state.get("weapon_id", _current_weapon_id))
	var ads_weight: float = clampf(float(state.get("ads_weight", 0.0)), 0.0, 1.0)
	var move_speed_ratio: float = clampf(float(state.get("move_speed_ratio", 0.0)), 0.0, 1.4)
	var is_sprinting: bool = bool(state.get("is_sprinting", false))
	var is_sliding: bool = bool(state.get("is_sliding", false))
	var is_grounded: bool = bool(state.get("is_grounded", true))
	var stance: int = int(state.get("stance", GameConstants.Stance.STANDING))
	var is_mounted: bool = bool(state.get("is_mounted", false))
	var lean_ratio: float = clampf(float(state.get("lean_ratio", 0.0)), -1.0, 1.0)
	var is_reloading: bool = bool(state.get("is_reloading", false))
	var is_tactical_reload: bool = bool(state.get("is_tactical_reload", false))
	var reload_progress: float = clampf(float(state.get("reload_progress", 0.0)), 0.0, 1.0)
	var reload_duration: float = maxf(float(state.get("reload_duration", 2.0)), 0.3)
	var is_drawing: bool = bool(state.get("is_drawing", false))
	var draw_progress: float = clampf(float(state.get("draw_progress", 1.0)), 0.0, 1.0)
	var draw_duration: float = maxf(float(state.get("draw_duration", 0.55)), 0.15)
	var is_inspecting: bool = bool(state.get("is_inspecting", false))
	var inspect_progress: float = clampf(float(state.get("inspect_progress", 0.0)), 0.0, 1.0)
	var inspect_duration: float = maxf(float(state.get("inspect_duration", 2.4)), 0.5)
	var is_bandaging: bool = bool(state.get("is_bandaging", _bandaging_active))
	var bandage_prog: float = clampf(float(state.get("bandage_progress", _bandage_progress)), 0.0, 1.0)
	var mag_ammo: int = int(state.get("mag_ammo", 0 if _mag_is_empty else 1))
	var fire_mode: int = int(state.get("fire_mode", GameConstants.FireMode.AUTO))
	var look_sway: Vector2 = state.get("look_sway", Vector2.ZERO) as Vector2
	var equip_dip: float = clampf(float(state.get("equip_dip", 0.0)), 0.0, 1.0)
	var actions_blocked: bool = bool(state.get("actions_blocked", false))
	var weight_inertia: float = clampf(float(state.get("weight_inertia", _default_weight_inertia(w_id))), 0.45, 2.0)
	var strafe_ratio: float = clampf(float(state.get("strafe_ratio", 0.0)), -1.0, 1.0)

	_current_weapon_id = w_id
	_last_weight_inertia = weight_inertia
	_mag_is_empty = (mag_ammo <= 0)
	_reload_duration = reload_duration
	_selector_target_angle = deg_to_rad(-14.0) if fire_mode == GameConstants.FireMode.SEMI else 0.0

	if is_bandaging != _bandaging_active:
		set_bandaging(is_bandaging, bandage_prog)
	else:
		_bandage_progress = bandage_prog

	var is_prone: bool = (stance == GameConstants.Stance.PRONE)
	var is_crouching: bool = (stance == GameConstants.Stance.CROUCHING)

	# Decay springs (framerate-independent exponential damping)
	var safe_dt: float = maxf(delta, 0.0)
	var recoil_decay: float = 16.5 if w_id != GameConstants.WEAPON_B41 else 10.5
	_recoil_z = lerpf(_recoil_z, 0.0, 1.0 - exp(-recoil_decay * safe_dt))
	_recoil_pitch = lerpf(_recoil_pitch, 0.0, 1.0 - exp(-13.0 * safe_dt))
	_recoil_yaw = lerpf(_recoil_yaw, 0.0, 1.0 - exp(-12.0 * safe_dt))
	_recoil_roll = lerpf(_recoil_roll, 0.0, 1.0 - exp(-13.0 * safe_dt))
	_shot_harmonic_phase += safe_dt * 64.0
	_shot_harmonic_amp *= exp(-22.0 * safe_dt)
	if _shot_harmonic_amp < 0.00005:
		_shot_harmonic_amp = 0.0
	_shot_lateral_jitter *= exp(-24.0 * safe_dt)
	if absf(_shot_lateral_jitter) < 0.00005:
		_shot_lateral_jitter = 0.0
	_shoulder_torque_pitch *= exp(-19.5 * safe_dt)
	if _shoulder_torque_pitch < 0.0001:
		_shoulder_torque_pitch = 0.0
	_bolt_cycle = move_toward(_bolt_cycle, 0.0, delta * 18.0)
	_trigger_pull = move_toward(_trigger_pull, 0.0, delta * 16.0)
	_selector_bump = move_toward(_selector_bump, 0.0, delta * 9.0)
	_selector_angle = lerpf(_selector_angle, _selector_target_angle, minf(delta * 24.0, 1.0))

	if _fire_anim_timer > 0.0:
		_fire_anim_timer = maxf(_fire_anim_timer - delta, 0.0)

	# Smooth stance, sprint, lean, bipod & bandage blends
	var want_sprint_low: bool = (
		is_sprinting
		and not is_sliding
		and not is_reloading
		and not is_inspecting
		and not _bandaging_active
		and _grenade_anim_elapsed < 0.0
	)
	_sprint_blend = lerpf(_sprint_blend, 1.0 if want_sprint_low else 0.0, minf(delta * 9.5, 1.0))
	_lean_smooth = lerpf(_lean_smooth, lean_ratio, minf(delta * 11.0, 1.0))
	_bandage_blend = lerpf(_bandage_blend, 1.0 if _bandaging_active else 0.0, minf(delta * 9.0, 1.0))

	var target_stance_roll: float = 0.0
	var target_stance_y: float = 0.0
	var target_stance_z: float = 0.0
	if is_sliding:
		target_stance_roll = deg_to_rad(-12.0)
		target_stance_y = -0.028
	elif is_prone:
		target_stance_roll = deg_to_rad(-6.0)
		target_stance_y = -0.022
		target_stance_z = 0.016
	elif is_crouching:
		target_stance_roll = deg_to_rad(-3.0)
		target_stance_y = -0.012
	_stance_roll = lerpf(_stance_roll, target_stance_roll, minf(delta * 10.0, 1.0))
	_stance_y = lerpf(_stance_y, target_stance_y, minf(delta * 10.0, 1.0))
	_stance_z = lerpf(_stance_z, target_stance_z, minf(delta * 10.0, 1.0))

	var want_bipod: bool = (w_id == GameConstants.WEAPON_RPD) and (is_prone or is_mounted) and not is_reloading and not is_sprinting
	_bipod_deploy = move_toward(_bipod_deploy, 1.0 if want_bipod else 0.0, delta * 4.2)

	# Advance grenade throw timeline
	var grenade_dip: float = 0.0
	if _grenade_anim_elapsed >= 0.0:
		_grenade_anim_elapsed += delta
		if _grenade_anim_elapsed >= GRENADE_ANIM_DURATION:
			_grenade_anim_elapsed = -1.0
		else:
			var g_t: float = clampf(_grenade_anim_elapsed / GRENADE_ANIM_DURATION, 0.0, 1.0)
			grenade_dip = sin(g_t * PI)

	# Update skeletal fp_arms AnimationPlayer state machine (28-clip contract + 16-clip fallback)
	_update_skeletal_clips(
		is_reloading,
		is_tactical_reload,
		reload_progress,
		reload_duration,
		is_drawing,
		draw_progress,
		draw_duration,
		is_inspecting,
		inspect_progress,
		inspect_duration,
		want_sprint_low
	)
	_update_hand_prop_visibility()

	# Breathing & natural figure-8 tactical walk bob
	_sway_time += delta * 1.45
	if is_grounded and move_speed_ratio > 0.05:
		var bob_rate: float = 11.2 if is_sprinting else (5.6 if is_prone else 7.8)
		_bob_time += delta * bob_rate * clampf(move_speed_ratio, 0.35, 1.25)

	var damp: float = lerpf(1.0, 0.08, ads_weight)
	if is_mounted:
		damp *= 0.42
	elif is_prone:
		damp *= 0.48
	elif is_crouching:
		damp *= 0.78

	# Second-order damped spring physics for look sway inertia, landing dip & strafe roll
	_step_second_order_springs(safe_dt, look_sway, strafe_ratio, ads_weight, weight_inertia)

	var breath_x: float = sin(_sway_time) * 0.0018 * damp
	var breath_y: float = cos(_sway_time * 2.0) * 0.0014 * damp

	var bob_amp: float = move_speed_ratio * (0.015 if is_sprinting else 0.0082) * damp
	if not is_grounded or is_sliding:
		bob_amp *= 0.25
	var bob_x: float = cos(_bob_time) * bob_amp
	var bob_y: float = sin(_bob_time * 2.0) * bob_amp * 0.65

	# Apply weapon sub-part mechanics (reload OR inspect OR active firing/idle)
	var reload_pose: Dictionary = {"pos": Vector3.ZERO, "rot": Vector3.ZERO}
	var inspect_pose: Dictionary = {"pos": Vector3.ZERO, "rot": Vector3.ZERO}
	if is_reloading:
		if _was_inspecting:
			reset_all_parts_to_rest()
		reload_pose = _animate_weapon_reload(w_id, reload_progress, is_tactical_reload)
	elif is_inspecting:
		if _was_reloading:
			reset_all_parts_to_rest()
		inspect_pose = _animate_weapon_inspect(w_id, inspect_progress)
	else:
		if _was_reloading or _was_inspecting:
			reset_all_parts_to_rest()
		_animate_weapon_idle_and_fire(w_id)
	_was_reloading = is_reloading
	_was_tactical_reload = is_reloading and is_tactical_reload
	_was_drawing = is_drawing
	_was_inspecting = is_inspecting

	# Lower ONLY the weapon GLB cleanly during bandage or grenade throw so fp_arms stay in full view!
	if is_instance_valid(_weapon_root):
		var drop_weight: float = maxf(_bandage_blend, grenade_dip * 0.55)
		if drop_weight > 0.005:
			_weapon_root.position = Vector3(
				grenade_dip * 0.08,
				-_bandage_blend * 0.36 - grenade_dip * 0.14,
				_bandage_blend * 0.12
			)
			_weapon_root.rotation = Vector3(
				deg_to_rad(-36.0) * _bandage_blend + deg_to_rad(-18.0) * grenade_dip,
				deg_to_rad(14.0) * grenade_dip,
				deg_to_rad(-16.0) * _bandage_blend
			)
			_weapon_root.visible = (_bandage_blend < 0.88)
		else:
			_weapon_root.position = Vector3.ZERO
			_weapon_root.rotation = Vector3.ZERO
			_weapon_root.visible = true

	# Combine overall WeaponPivot procedural offsets
	var reload_pos: Vector3 = reload_pose.get("pos", Vector3.ZERO) as Vector3
	var reload_rot: Vector3 = reload_pose.get("rot", Vector3.ZERO) as Vector3
	var inspect_pos: Vector3 = inspect_pose.get("pos", Vector3.ZERO) as Vector3
	var inspect_rot: Vector3 = inspect_pose.get("rot", Vector3.ZERO) as Vector3

	# Per-weapon Sprint Low-Ready posture offsets
	var sprint_cfg: Dictionary = _get_sprint_low_ready_pose(w_id)
	var sprint_scale: float = _sprint_blend * (1.0 - ads_weight)
	var sprint_pos: Vector3 = (sprint_cfg.get("pos", Vector3(-0.038, -0.058, 0.024)) as Vector3) * sprint_scale
	var sprint_rot: Vector3 = (sprint_cfg.get("rot", Vector3(deg_to_rad(-14.0), deg_to_rad(26.0), deg_to_rad(11.0))) as Vector3) * sprint_scale

	# Weighted Draw/Holster raise curve
	var draw_pos: Vector3 = Vector3.ZERO
	var draw_rot: Vector3 = Vector3.ZERO
	var legacy_dip: float = equip_dip
	if is_drawing and not is_reloading and not _bandaging_active:
		legacy_dip = 0.0
		var raise_rem: float = 1.0 - _smooth01(draw_progress)
		var weight_norm: float = clampf((weight_inertia - 0.6) / 1.0, 0.0, 1.0)
		var drop_scale: float = lerpf(0.75, 1.25, weight_norm)
		var settle_t: float = clampf((draw_progress - 0.72) / 0.28, 0.0, 1.0)
		var settle_bump: float = sin(settle_t * PI) * 0.008 * weight_inertia
		draw_pos = Vector3(
			0.026 * raise_rem,
			-0.175 * raise_rem * drop_scale + settle_bump,
			0.052 * raise_rem
		)
		draw_rot = Vector3(
			deg_to_rad(-28.0) * raise_rem * drop_scale,
			deg_to_rad(14.0) * raise_rem,
			deg_to_rad(-11.0) * raise_rem
		)

	var lean_scale: float = lerpf(1.0, 0.55, ads_weight)
	var lean_roll: float = _lean_smooth * deg_to_rad(-10.0) * lean_scale
	var lean_x: float = _lean_smooth * 0.022 * (1.0 - ads_weight * 0.65)

	var ads_kick_damp: float = lerpf(1.0, 0.62, ads_weight)
	var ads_z_damp: float = lerpf(1.0, 0.30, ads_weight)
	var harm_damp: float = lerpf(1.0, 0.48, ads_weight)
	var bolt_vib_z: float = sin(_shot_harmonic_phase) * _shot_harmonic_amp * harm_damp
	var bolt_vib_y: float = cos(_shot_harmonic_phase * 1.45) * _shot_harmonic_amp * 0.55 * harm_damp
	var jitter_x: float = _shot_lateral_jitter * harm_damp
	var torque_pitch: float = _shoulder_torque_pitch * lerpf(1.0, 0.52, ads_weight)
	var torque_roll: float = sin(_shot_harmonic_phase * 0.85) * _shot_harmonic_amp * 2.4 * harm_damp
	var land_pos_y: float = _land_dip * lerpf(1.0, 0.35, ads_weight)
	var land_pitch: float = _land_dip * deg_to_rad(135.0) * lerpf(1.0, 0.40, ads_weight)
	var selector_jolt: float = sin(_selector_bump * PI) * 0.008

	var pos_offset: Vector3 = Vector3(
		breath_x + bob_x + _sway_pos.x * damp + lean_x + jitter_x + sprint_pos.x + reload_pos.x + draw_pos.x + inspect_pos.x,
		breath_y - bob_y + _sway_pos.y * damp + bolt_vib_y + land_pos_y + _stance_y * (1.0 - ads_weight) + sprint_pos.y + reload_pos.y + draw_pos.y + inspect_pos.y - legacy_dip * 0.15 - selector_jolt,
		_recoil_z * ads_z_damp + bolt_vib_z + _stance_z * (1.0 - ads_weight) + sprint_pos.z + reload_pos.z + draw_pos.z + inspect_pos.z
	)
	if actions_blocked and not _bandaging_active:
		pos_offset.y -= 0.22

	var rot_offset: Vector3 = Vector3(
		_recoil_pitch * ads_kick_damp + torque_pitch + _sway_rot.x * damp + land_pitch + sprint_rot.x + reload_rot.x + draw_rot.x + inspect_rot.x - legacy_dip * deg_to_rad(22.0),
		_recoil_yaw * ads_kick_damp + jitter_x * 2.2 + _sway_rot.y * damp + sprint_rot.y + reload_rot.y + draw_rot.y + inspect_rot.y,
		_recoil_roll * ads_kick_damp + torque_roll + _strafe_roll + _stance_roll * (1.0 - ads_weight * 0.75) + lean_roll + sprint_rot.z + reload_rot.z + draw_rot.z + inspect_rot.z + selector_jolt * 4.0
	)

	return {
		"pos_offset": pos_offset,
		"rot_offset": rot_offset,
	}


# ==============================================================================
# SECOND-ORDER SPRING PHYSICS & PER-WEAPON SPRINT POSTURES
# ==============================================================================

func _step_second_order_springs(
	dt: float,
	look_sway: Vector2,
	strafe_ratio: float,
	ads_weight: float,
	weight_inertia: float
) -> void:
	if dt <= 0.00001:
		return
	var clamped_dt: float = minf(dt, 0.10)
	var substeps: int = maxi(1, int(ceil(clamped_dt / 0.0167)))
	var step_dt: float = clamped_dt / float(substeps)

	var inv_sqrt_w: float = 1.0 / sqrt(maxf(weight_inertia, 0.45))
	var omega_sway: float = 14.5 * inv_sqrt_w
	var zeta_sway: float = 0.72
	var omega_land: float = 13.5 * inv_sqrt_w
	var zeta_land: float = 0.62
	var omega_strafe: float = 13.0 * inv_sqrt_w
	var zeta_strafe: float = 0.78

	var target_pos: Vector2 = Vector2(
		clampf(look_sway.x * weight_inertia, -0.055, 0.055),
		clampf(look_sway.y * weight_inertia, -0.045, 0.045)
	)
	var target_rot: Vector2 = Vector2(
		clampf(look_sway.y * 1.45 * weight_inertia, -0.14, 0.14),
		clampf(look_sway.x * 1.65 * weight_inertia, -0.16, 0.16)
	)
	var w_norm: float = clampf((weight_inertia - 0.6) / 1.0, 0.0, 1.0)
	var target_strafe: float = -strafe_ratio * deg_to_rad(3.8) * lerpf(0.75, 1.35, w_norm) * (1.0 - ads_weight * 0.75)

	for _i in range(substeps):
		var sx: Vector2 = _integrate_spring_1d(_sway_pos.x, _sway_vel.x, target_pos.x, omega_sway, zeta_sway, step_dt)
		var sy: Vector2 = _integrate_spring_1d(_sway_pos.y, _sway_vel.y, target_pos.y, omega_sway, zeta_sway, step_dt)
		_sway_pos = Vector2(clampf(sx.x, -0.07, 0.07), clampf(sy.x, -0.06, 0.06))
		_sway_vel = Vector2(sx.y, sy.y)

		var rx: Vector2 = _integrate_spring_1d(_sway_rot.x, _sway_rot_vel.x, target_rot.x, omega_sway, zeta_sway, step_dt)
		var ry: Vector2 = _integrate_spring_1d(_sway_rot.y, _sway_rot_vel.y, target_rot.y, omega_sway, zeta_sway, step_dt)
		_sway_rot = Vector2(clampf(rx.x, -0.20, 0.20), clampf(ry.x, -0.22, 0.22))
		_sway_rot_vel = Vector2(rx.y, ry.y)

		var ld: Vector2 = _integrate_spring_1d(_land_dip, _land_vel, 0.0, omega_land, zeta_land, step_dt)
		_land_dip = clampf(ld.x, -0.095, 0.045)
		_land_vel = ld.y

		var sr: Vector2 = _integrate_spring_1d(_strafe_roll, _strafe_roll_vel, target_strafe, omega_strafe, zeta_strafe, step_dt)
		_strafe_roll = clampf(sr.x, deg_to_rad(-8.0), deg_to_rad(8.0))
		_strafe_roll_vel = sr.y


func _integrate_spring_1d(val: float, vel: float, target: float, omega: float, zeta: float, dt: float) -> Vector2:
	var acc: float = (target - val) * (omega * omega) - 2.0 * zeta * omega * vel
	var new_vel: float = vel + acc * dt
	var new_val: float = val + new_vel * dt
	return Vector2(new_val, new_vel)


func _default_weight_inertia(w_id: String) -> float:
	match w_id:
		GameConstants.WEAPON_K54:
			return 0.62
		GameConstants.WEAPON_M79:
			return 1.18
		GameConstants.WEAPON_RPD:
			return 1.48
		GameConstants.WEAPON_B41:
			return 1.60
		_:
			return 1.00


func _get_sprint_low_ready_pose(w_id: String) -> Dictionary:
	match w_id:
		GameConstants.WEAPON_K54:
			return {
				"pos": Vector3(-0.026, -0.042, 0.034),
				"rot": Vector3(deg_to_rad(-22.0), deg_to_rad(16.0), deg_to_rad(8.0)),
			}
		GameConstants.WEAPON_RPD:
			return {
				"pos": Vector3(-0.048, -0.076, 0.032),
				"rot": Vector3(deg_to_rad(-18.0), deg_to_rad(32.0), deg_to_rad(14.0)),
			}
		GameConstants.WEAPON_B41:
			return {
				"pos": Vector3(0.024, -0.048, 0.042),
				"rot": Vector3(deg_to_rad(11.0), deg_to_rad(-14.0), deg_to_rad(-8.0)),
			}
		GameConstants.WEAPON_M79:
			return {
				"pos": Vector3(-0.032, -0.052, 0.028),
				"rot": Vector3(deg_to_rad(-16.0), deg_to_rad(22.0), deg_to_rad(12.0)),
			}
		_:
			return {
				"pos": Vector3(-0.038, -0.058, 0.024),
				"rot": Vector3(deg_to_rad(-14.0), deg_to_rad(26.0), deg_to_rad(11.0)),
			}


# ==============================================================================
# SKELETAL ANIMATION & HAND PROP HELPERS
# ==============================================================================

func _update_skeletal_clips(
	is_reloading: bool,
	is_tactical_reload: bool,
	reload_progress: float,
	reload_duration: float,
	is_drawing: bool,
	draw_progress: float,
	draw_duration: float,
	is_inspecting: bool,
	inspect_progress: float,
	inspect_duration: float,
	_want_sprint_low: bool
) -> void:
	if not is_instance_valid(_anim_player):
		return

	if _bandaging_active:
		if _active_clip_key != CLIP_BANDAGE or not _anim_player.is_playing():
			_play_clip(CLIP_BANDAGE, 0.08, 1.0, false)
		return

	if _grenade_anim_elapsed >= 0.0:
		if _active_clip_key != CLIP_GRENADE:
			var g_len: float = float(_clip_lengths.get(CLIP_GRENADE, 0.875))
			_play_clip(CLIP_GRENADE, 0.06, clampf(g_len / GRENADE_ANIM_DURATION, 1.0, 2.2), true)
		return

	if is_reloading:
		var r_clip: String = get_tactical_reload_clip_for_weapon(_current_weapon_id) if is_tactical_reload else get_reload_clip_for_weapon(_current_weapon_id)
		var r_len: float = float(_clip_lengths.get(r_clip, 1.0))
		var r_spd: float = clampf(r_len / maxf(reload_duration, 0.4), 0.15, 2.5)
		var target_t: float = clampf(reload_progress, 0.0, 0.999) * r_len
		if not _was_reloading or _active_clip_key != r_clip or not _anim_player.is_playing():
			var r_blend: float = 0.0 if reload_progress > 0.08 else 0.06
			_play_clip(r_clip, r_blend, r_spd, true)
			if _clip_map.has(r_clip):
				_anim_player.seek(target_t, true)
		elif absf(_anim_player.current_animation_position - target_t) > 0.045:
			_anim_player.seek(target_t, true)
		return

	if is_drawing:
		var d_clip: String = get_draw_clip_for_weapon(_current_weapon_id)
		if d_clip.begins_with("draw_"):
			var d_len: float = float(_clip_lengths.get(d_clip, 0.55))
			var d_spd: float = clampf(d_len / maxf(draw_duration, 0.15), 0.25, 3.0)
			var d_target_t: float = clampf(draw_progress, 0.0, 0.999) * d_len
			if not _was_drawing or _active_clip_key != d_clip or not _anim_player.is_playing():
				_play_clip(d_clip, 0.04, d_spd, true)
				if _clip_map.has(d_clip):
					_anim_player.seek(d_target_t, true)
			elif absf(_anim_player.current_animation_position - d_target_t) > 0.045:
				_anim_player.seek(d_target_t, true)
			return

	if is_inspecting:
		var i_clip: String = get_inspect_clip_for_weapon(_current_weapon_id)
		if i_clip.begins_with("inspect_"):
			var i_len: float = float(_clip_lengths.get(i_clip, 2.4))
			var i_spd: float = clampf(i_len / maxf(inspect_duration, 0.5), 0.25, 2.5)
			var i_target_t: float = clampf(inspect_progress, 0.0, 0.999) * i_len
			if not _was_inspecting or _active_clip_key != i_clip or not _anim_player.is_playing():
				_play_clip(i_clip, 0.08, i_spd, true)
				if _clip_map.has(i_clip):
					_anim_player.seek(i_target_t, true)
			elif absf(_anim_player.current_animation_position - i_target_t) > 0.05:
				_anim_player.seek(i_target_t, true)
			return

	# Keep per-weapon hold_<id> active across idle, fire & sprint so hands stay on
	# the exact grip/forend while procedural offsets lower/kick ViewmodelPivot.
	var hold_clip: String = get_hold_clip_for_weapon(_current_weapon_id)
	if _active_clip_key != hold_clip or not _anim_player.is_playing():
		_play_clip(hold_clip, 0.10, 1.0, false)


func _update_hand_prop_visibility() -> void:
	var show_grenade: bool = (_grenade_anim_elapsed >= 0.03 and _grenade_anim_elapsed < GRENADE_RELEASE_TIME)
	if is_instance_valid(_held_frag_node):
		_held_frag_node.visible = show_grenade and (_grenade_anim_type == GameConstants.GrenadeType.FRAG)
	if is_instance_valid(_held_smoke_node):
		_held_smoke_node.visible = show_grenade and (_grenade_anim_type == GameConstants.GrenadeType.SMOKE)
	if is_instance_valid(_held_bandage_node):
		_held_bandage_node.visible = _bandaging_active
		if _bandaging_active:
			_held_bandage_node.rotation.y = _bandage_progress * TAU * 2.0


func _play_clip(clip_key: String, blend_sec: float, speed: float, restart_if_same: bool) -> void:
	if not is_instance_valid(_anim_player):
		return
	if not _clip_map.has(clip_key):
		return
	var anim_name: StringName = _clip_map[clip_key] as StringName
	if not restart_if_same and _active_clip_key == clip_key and _anim_player.is_playing():
		return
	_active_clip_key = clip_key
	if restart_if_same and _anim_player.current_animation == String(anim_name):
		_anim_player.seek(0.0, true)
	_anim_player.play(anim_name, blend_sec, speed)


func _cache_animation_clips() -> void:
	_clip_map.clear()
	_clip_lengths.clear()
	if not is_instance_valid(_anim_player):
		return
	var anim_list: PackedStringArray = _anim_player.get_animation_list()
	for raw_name_v in anim_list:
		var raw_name: String = str(raw_name_v)
		var slash_idx: int = raw_name.rfind("/")
		var base_key: String = raw_name.substr(slash_idx + 1) if slash_idx >= 0 else raw_name
		if base_key.is_empty() or base_key == "RESET":
			continue
		if not _clip_map.has(base_key) or raw_name == base_key:
			var matched: StringName = StringName(raw_name)
			_clip_map[base_key] = matched
			_configure_cached_clip(base_key, matched)

	var wanted: Array[String] = [CLIP_IDLE, CLIP_FIRE, CLIP_RELOAD, CLIP_GRENADE, CLIP_BANDAGE, CLIP_SPRINT]
	for key in wanted:
		if _clip_map.has(key):
			continue
		var matched_fb: StringName = &""
		if _anim_player.has_animation(StringName(key)):
			matched_fb = StringName(key)
		else:
			for raw_name_fb in anim_list:
				if raw_name_fb == key or raw_name_fb.ends_with("/" + key):
					matched_fb = StringName(raw_name_fb)
					break
		if matched_fb != &"":
			_clip_map[key] = matched_fb
			_configure_cached_clip(key, matched_fb)


func _configure_cached_clip(base_key: String, anim_name: StringName) -> void:
	if not is_instance_valid(_anim_player):
		return
	var anim_res: Animation = _anim_player.get_animation(anim_name)
	if anim_res == null:
		return
	_clip_lengths[base_key] = maxf(anim_res.length, 0.1)
	if base_key.begins_with("hold_") or base_key == CLIP_IDLE or base_key == CLIP_SPRINT:
		anim_res.loop_mode = Animation.LOOP_LINEAR
	elif base_key.begins_with("reload_") or base_key.begins_with("draw_") or base_key.begins_with("inspect_") or base_key == CLIP_FIRE or base_key == CLIP_GRENADE or base_key == CLIP_BANDAGE:
		anim_res.loop_mode = Animation.LOOP_NONE


func _build_hand_props() -> void:
	if is_instance_valid(_skeleton) and _skeleton.find_bone("hand_l") >= 0:
		var ba: BoneAttachment3D = BoneAttachment3D.new()
		ba.name = "LeftHandPropAnchor"
		ba.bone_name = "hand_l"
		_skeleton.add_child(ba)
		_left_hand_anchor = ba
	else:
		var fallback_anchor: Node3D = Node3D.new()
		fallback_anchor.name = "LeftHandPropAnchorFallback"
		fallback_anchor.position = Vector3(-0.08, -0.04, -0.22)
		add_child(fallback_anchor)
		_left_hand_anchor = fallback_anchor

	# Held F1 Frag Grenade
	_held_frag_node = _instantiate_prop_scene(F1_GRENADE_PATH, Color(0.24, 0.34, 0.18), "HeldF1Grenade")
	_held_frag_node.position = Vector3(0.0, 0.045, 0.02)
	_held_frag_node.visible = false
	_left_hand_anchor.add_child(_held_frag_node)

	# Held Smoke Canister
	_held_smoke_node = _instantiate_prop_scene(SMOKE_GRENADE_PATH, Color(0.62, 0.56, 0.24), "HeldSmokeGrenade")
	_held_smoke_node.position = Vector3(0.0, 0.045, 0.02)
	_held_smoke_node.visible = false
	_left_hand_anchor.add_child(_held_smoke_node)

	# Clean White Field Bandage Roll
	var bandage_root: Node3D = Node3D.new()
	bandage_root.name = "HeldFieldBandage"
	var roll_mi: MeshInstance3D = MeshInstance3D.new()
	var roll_mesh: CylinderMesh = CylinderMesh.new()
	roll_mesh.top_radius = 0.026
	roll_mesh.bottom_radius = 0.026
	roll_mesh.height = 0.078
	roll_mesh.radial_segments = 10
	var roll_mat: StandardMaterial3D = StandardMaterial3D.new()
	roll_mat.albedo_color = Color(0.92, 0.90, 0.84)
	roll_mat.roughness = 0.88
	roll_mi.mesh = roll_mesh
	roll_mi.material_override = roll_mat
	roll_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bandage_root.add_child(roll_mi)

	var strap_mi: MeshInstance3D = MeshInstance3D.new()
	var strap_mesh: BoxMesh = BoxMesh.new()
	strap_mesh.size = Vector3(0.058, 0.014, 0.058)
	var strap_mat: StandardMaterial3D = StandardMaterial3D.new()
	strap_mat.albedo_color = Color(0.68, 0.18, 0.14)
	strap_mat.roughness = 0.80
	strap_mi.mesh = strap_mesh
	strap_mi.material_override = strap_mat
	strap_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bandage_root.add_child(strap_mi)

	bandage_root.position = Vector3(0.01, 0.04, 0.015)
	bandage_root.rotation_degrees = Vector3(0.0, 0.0, 75.0)
	bandage_root.visible = false
	_left_hand_anchor.add_child(bandage_root)
	_held_bandage_node = bandage_root


func _instantiate_prop_scene(res_path: String, fallback_col: Color, node_name: String) -> Node3D:
	if ResourceLoader.exists(res_path):
		var ps: PackedScene = load(res_path) as PackedScene
		if ps != null:
			var inst: Node3D = ps.instantiate() as Node3D
			if inst != null:
				inst.name = node_name
				_disable_shadows_recursive(inst)
				return inst
	var root_n: Node3D = Node3D.new()
	root_n.name = node_name
	var mi: MeshInstance3D = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.036
	sm.height = 0.072
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = fallback_col
	mi.mesh = sm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root_n.add_child(mi)
	return root_n


# ==============================================================================
# PER-WEAPON MECHANICAL SUB-PART ANIMATIONS
# ==============================================================================

func _apply_static_ammo_and_selector_pose() -> void:
	var sel: Node3D = get_cached_part("SelectorSwitch")
	if sel != null and _rest_rot.has("SelectorSwitch"):
		var rr: Vector3 = _rest_rot["SelectorSwitch"] as Vector3
		sel.rotation = rr + Vector3(_selector_angle, 0.0, 0.0)

	if _current_weapon_id == GameConstants.WEAPON_B41:
		var warhead: Node3D = get_cached_part("PG7_Warhead")
		if warhead != null:
			warhead.visible = not _mag_is_empty
	elif _current_weapon_id == GameConstants.WEAPON_K54:
		var slide: Node3D = get_cached_part("Slide")
		if slide != null and _rest_pos.has("Slide"):
			var rp: Vector3 = _rest_pos["Slide"] as Vector3
			slide.position = rp + Vector3(0.0, 0.0, 0.038 if _mag_is_empty else 0.0)


func _animate_weapon_idle_and_fire(w_id: String) -> void:
	match w_id:
		GameConstants.WEAPON_AKM:
			var bolt: Node3D = get_cached_part("BoltCarrier")
			if bolt != null and _rest_pos.has("BoltCarrier"):
				var rp: Vector3 = _rest_pos["BoltCarrier"] as Vector3
				bolt.position = rp + Vector3(0.0, 0.0, 0.075 * _bolt_cycle)
			var trig: Node3D = get_cached_part("Trigger")
			if trig != null and _rest_rot.has("Trigger"):
				var rr: Vector3 = _rest_rot["Trigger"] as Vector3
				trig.rotation = rr + Vector3(deg_to_rad(-22.0) * _trigger_pull, 0.0, 0.0)
			var sel: Node3D = get_cached_part("SelectorSwitch")
			if sel != null and _rest_rot.has("SelectorSwitch"):
				var srr: Vector3 = _rest_rot["SelectorSwitch"] as Vector3
				sel.rotation = srr + Vector3(_selector_angle, 0.0, 0.0)

		GameConstants.WEAPON_RPD:
			var bolt_r: Node3D = get_cached_part("BoltCarrier")
			if bolt_r != null and _rest_pos.has("BoltCarrier"):
				var rp_r: Vector3 = _rest_pos["BoltCarrier"] as Vector3
				bolt_r.position = rp_r + Vector3(0.0, 0.0, 0.085 * _bolt_cycle)
			var trig_r: Node3D = get_cached_part("Trigger")
			if trig_r != null and _rest_rot.has("Trigger"):
				var rr_r: Vector3 = _rest_rot["Trigger"] as Vector3
				trig_r.rotation = rr_r + Vector3(deg_to_rad(-20.0) * _trigger_pull, 0.0, 0.0)
			var bipod: Node3D = get_cached_part("Bipod")
			if bipod != null and _rest_rot.has("Bipod") and _rest_pos.has("Bipod"):
				var bp_rot: Vector3 = _rest_rot["Bipod"] as Vector3
				var bp_pos: Vector3 = _rest_pos["Bipod"] as Vector3
				# Pivoted cleanly at (0, -0.022, -0.56) with folded legs along +Z;
				# +90 deg around +X (right-hand rule) swings legs straight down to -Y.
				bipod.rotation = bp_rot + Vector3(deg_to_rad(90.0) * _bipod_deploy, 0.0, 0.0)
				bipod.position = bp_pos

		GameConstants.WEAPON_B41:
			var warhead: Node3D = get_cached_part("PG7_Warhead")
			if warhead != null:
				warhead.visible = not _mag_is_empty
				if _rest_pos.has("PG7_Warhead"):
					warhead.position = _rest_pos["PG7_Warhead"] as Vector3
				if _rest_rot.has("PG7_Warhead"):
					warhead.rotation = _rest_rot["PG7_Warhead"] as Vector3

		GameConstants.WEAPON_M79:
			var barrel: Node3D = get_cached_part("HingedBarrel")
			if barrel != null and _rest_rot.has("HingedBarrel"):
				barrel.rotation = _rest_rot["HingedBarrel"] as Vector3
			var shell: Node3D = get_cached_part("Shell40mm")
			if shell != null and _rest_pos.has("Shell40mm"):
				shell.position = _rest_pos["Shell40mm"] as Vector3
				shell.visible = true

		GameConstants.WEAPON_K54:
			var slide: Node3D = get_cached_part("Slide")
			if slide != null and _rest_pos.has("Slide"):
				var sl_rp: Vector3 = _rest_pos["Slide"] as Vector3
				var slide_back: float = 1.0 if _mag_is_empty else _bolt_cycle
				slide.position = sl_rp + Vector3(0.0, 0.0, 0.038 * slide_back)


func _animate_weapon_inspect(w_id: String, p: float) -> Dictionary:
	var env: float = _phase_trapezoid(p, 0.0, 0.16, 0.82, 1.0)
	var left_view: float = _phase_trapezoid(p, 0.12, 0.28, 0.44, 0.56)
	var right_view: float = _phase_trapezoid(p, 0.50, 0.64, 0.76, 0.88)

	var pos: Vector3 = Vector3(
		-0.044 * env + 0.018 * right_view,
		0.032 * env,
		0.038 * env
	)
	var rot: Vector3 = Vector3(
		deg_to_rad(8.0) * env - deg_to_rad(4.0) * right_view,
		deg_to_rad(24.0) * left_view - deg_to_rad(20.0) * right_view,
		deg_to_rad(22.0) * left_view - deg_to_rad(18.0) * right_view
	)

	# Subtle chamber press-check during Phase B for AKM / K54
	if w_id == GameConstants.WEAPON_AKM:
		var bolt: Node3D = get_cached_part("BoltCarrier")
		if bolt != null and _rest_pos.has("BoltCarrier"):
			var brp: Vector3 = _rest_pos["BoltCarrier"] as Vector3
			var press_w: float = 0.0
			if p >= 0.58 and p <= 0.76:
				press_w = sin(((p - 0.58) / 0.18) * PI)
			bolt.position = brp + Vector3(0.0, 0.0, 0.026 * press_w)
	elif w_id == GameConstants.WEAPON_K54:
		var slide: Node3D = get_cached_part("Slide")
		if slide != null and _rest_pos.has("Slide"):
			var srp: Vector3 = _rest_pos["Slide"] as Vector3
			var press_k: float = 0.0
			if not _mag_is_empty and p >= 0.58 and p <= 0.76:
				press_k = sin(((p - 0.58) / 0.18) * PI)
			var slide_off: float = 0.038 if _mag_is_empty else (0.016 * press_k)
			slide.position = srp + Vector3(0.0, 0.0, slide_off)

	return {
		"pos": pos,
		"rot": rot,
	}


func _animate_weapon_reload(w_id: String, p: float, is_tactical: bool = false) -> Dictionary:
	var pos: Vector3 = Vector3.ZERO
	var rot: Vector3 = Vector3.ZERO

	match w_id:
		GameConstants.WEAPON_AKM:
			if is_tactical:
				# Tactical Reload (+1 chambered): Tilt -> Remove partial mag -> Rock-in fresh mag -> Return (NO BoltCarrier rack)
				var cant_t: float = _phase_trapezoid(p, 0.0, 0.15, 0.82, 1.0)
				pos = Vector3(-0.026 * cant_t, 0.034 * cant_t, 0.014 * cant_t)
				rot = Vector3(deg_to_rad(-7.0) * cant_t, deg_to_rad(13.0) * cant_t, deg_to_rad(26.0) * cant_t)

				var tmag: Node3D = get_cached_part("Magazine")
				if tmag != null and _rest_pos.has("Magazine") and _rest_rot.has("Magazine"):
					var tmrp: Vector3 = _rest_pos["Magazine"] as Vector3
					var tmrr: Vector3 = _rest_rot["Magazine"] as Vector3
					if p >= 0.15 and p < 0.45:
						var tt_out: float = _smooth01((p - 0.15) / 0.30)
						tmag.visible = (p < 0.43)
						tmag.rotation = tmrr + Vector3(deg_to_rad(24.0) * minf(tt_out * 1.8, 1.0), 0.0, 0.0)
						tmag.position = tmrp + Vector3(0.0, -0.24 * tt_out * tt_out, -0.04 * tt_out)
					elif p >= 0.45 and p < 0.76:
						var tt_in: float = _smooth01((p - 0.45) / 0.31)
						tmag.visible = (p > 0.47)
						var tinv: float = 1.0 - tt_in
						tmag.rotation = tmrr + Vector3(deg_to_rad(22.0) * tinv, 0.0, 0.0)
						tmag.position = tmrp + Vector3(0.0, -0.24 * tinv, -0.03 * tinv)
					else:
						tmag.visible = true
						tmag.position = tmrp
						tmag.rotation = tmrr

				# Crisp seating bump at magazine lock
				if p >= 0.72 and p <= 0.80:
					pos.y += sin(((p - 0.72) / 0.08) * PI) * 0.016

				# Keep BoltCarrier closed and forward (round already chambered)
				var tbolt: Node3D = get_cached_part("BoltCarrier")
				if tbolt != null and _rest_pos.has("BoltCarrier"):
					tbolt.position = _rest_pos["BoltCarrier"] as Vector3
			else:
				# v3.10.3 Empty Reload (Exact 1:1 fp_arms.glb Sync): Magazine out 0.18-0.42, in 0.42-0.64 (bump 0.62-0.68),
				# Right-hand BoltCarrier pull back 0.76-0.84 and slam forward 0.84-0.89
				var cant_w: float = _phase_trapezoid(p, 0.0, 0.14, 0.89, 1.0)
				pos = Vector3(-0.028 * cant_w, 0.036 * cant_w, 0.015 * cant_w)
				rot = Vector3(deg_to_rad(-8.0) * cant_w, deg_to_rad(14.0) * cant_w, deg_to_rad(28.0) * cant_w)

				var mag: Node3D = get_cached_part("Magazine")
				if mag != null and _rest_pos.has("Magazine") and _rest_rot.has("Magazine"):
					var mrp: Vector3 = _rest_pos["Magazine"] as Vector3
					var mrr: Vector3 = _rest_rot["Magazine"] as Vector3
					if p >= 0.18 and p < 0.42:
						var t_out: float = _smooth01((p - 0.18) / 0.24)
						mag.visible = (p < 0.40)
						mag.rotation = mrr + Vector3(deg_to_rad(24.0) * minf(t_out * 1.8, 1.0), 0.0, 0.0)
						mag.position = mrp + Vector3(0.0, -0.24 * t_out * t_out, -0.04 * t_out)
					elif p >= 0.42 and p < 0.64:
						var t_in: float = _smooth01((p - 0.42) / 0.22)
						mag.visible = (p > 0.44)
						var inv: float = 1.0 - t_in
						mag.rotation = mrr + Vector3(deg_to_rad(22.0) * inv, 0.0, 0.0)
						mag.position = mrp + Vector3(0.0, -0.24 * inv, -0.03 * inv)
					else:
						mag.visible = true
						mag.position = mrp
						mag.rotation = mrr

				# Crisp seating bump at magazine lock (0.62-0.68)
				if p >= 0.62 and p <= 0.68:
					pos.y += sin(((p - 0.62) / 0.06) * PI) * 0.016

				var bolt: Node3D = get_cached_part("BoltCarrier")
				if bolt != null and _rest_pos.has("BoltCarrier"):
					var brp: Vector3 = _rest_pos["BoltCarrier"] as Vector3
					var rack_w: float = 0.0
					if p >= 0.76 and p < 0.84:
						rack_w = _smooth01((p - 0.76) / 0.08)
					elif p >= 0.84 and p <= 0.89:
						rack_w = 1.0 - _smooth01((p - 0.84) / 0.05)
					if rack_w > 0.001:
						pos.z += rack_w * 0.018
						rot.z -= rack_w * deg_to_rad(8.0)
					bolt.position = brp + Vector3(0.0, 0.0, 0.075 * rack_w)

		GameConstants.WEAPON_RPD:
			# v3.10.3 Exact 1:1 fp_arms.glb Sync: TopCover open 0.08-0.20, hold 0.20-0.79, close 0.79-0.87 (jolt 0.85-0.90);
			# DrumMag out 0.30-0.48, in 0.48-0.71 (bump 0.69-0.75); BoltCarrier pull 0.91-0.95, slam 0.95-0.99
			var cant_r: float = _phase_trapezoid(p, 0.0, 0.10, 0.96, 1.0)
			pos = Vector3(-0.024 * cant_r, 0.038 * cant_r, 0.015 * cant_r)
			rot = Vector3(deg_to_rad(-8.0) * cant_r, deg_to_rad(12.0) * cant_r, deg_to_rad(22.0) * cant_r)

			var cover: Node3D = get_cached_part("TopCover")
			if cover != null and _rest_rot.has("TopCover"):
				var crr: Vector3 = _rest_rot["TopCover"] as Vector3
				var open_w: float = _phase_trapezoid(p, 0.08, 0.20, 0.79, 0.87)
				# Rear-extending TopCover rotates around -X to swing upward +58 deg cleanly
				cover.rotation = crr + Vector3(deg_to_rad(-58.0) * open_w, 0.0, 0.0)

			var drum: Node3D = get_cached_part("DrumMag")
			if drum != null and _rest_pos.has("DrumMag"):
				var drp: Vector3 = _rest_pos["DrumMag"] as Vector3
				if p >= 0.30 and p < 0.48:
					var td_out: float = _smooth01((p - 0.30) / 0.18)
					drum.visible = (p < 0.46)
					drum.position = drp + Vector3(-0.04 * td_out, -0.26 * td_out, 0.02 * td_out)
				elif p >= 0.48 and p < 0.71:
					var td_in: float = _smooth01((p - 0.48) / 0.23)
					drum.visible = (p > 0.50)
					var dinv: float = 1.0 - td_in
					drum.position = drp + Vector3(-0.03 * dinv, -0.26 * dinv, 0.02 * dinv)
				else:
					drum.visible = true
					drum.position = drp

			# Drum seating bump (0.69-0.75) & TopCover slam jolt (0.85-0.90)
			if p >= 0.69 and p <= 0.75:
				pos.y += sin(((p - 0.69) / 0.06) * PI) * 0.014
			if p >= 0.85 and p <= 0.90:
				pos.y -= sin(((p - 0.85) / 0.05) * PI) * 0.020

			var bolt_r: Node3D = get_cached_part("BoltCarrier")
			if bolt_r != null and _rest_pos.has("BoltCarrier"):
				var brp_r: Vector3 = _rest_pos["BoltCarrier"] as Vector3
				var rack_r: float = 0.0
				if p >= 0.91 and p < 0.95:
					rack_r = _smooth01((p - 0.91) / 0.04)
				elif p >= 0.95 and p <= 0.99:
					rack_r = 1.0 - _smooth01((p - 0.95) / 0.04)
				if rack_r > 0.001:
					pos.z += rack_r * 0.022
				bolt_r.position = brp_r + Vector3(0.0, 0.0, 0.085 * rack_r)

		GameConstants.WEAPON_B41:
			# v3.10.3 Exact 1:1 fp_arms.glb Sync: PG7_Warhead slides 0.30-0.76 (twist 0.62-0.76), seat bump 0.72-0.78
			var tilt_w: float = _phase_trapezoid(p, 0.0, 0.24, 0.78, 1.0)
			pos = Vector3(-0.04 * tilt_w, 0.055 * tilt_w, 0.06 * tilt_w)
			rot = Vector3(deg_to_rad(-24.0) * tilt_w, deg_to_rad(18.0) * tilt_w, deg_to_rad(12.0) * tilt_w)

			var warhead: Node3D = get_cached_part("PG7_Warhead")
			if warhead != null and _rest_pos.has("PG7_Warhead") and _rest_rot.has("PG7_Warhead"):
				var wrp: Vector3 = _rest_pos["PG7_Warhead"] as Vector3
				var wrr: Vector3 = _rest_rot["PG7_Warhead"] as Vector3
				if p < 0.30:
					warhead.visible = false
				elif p <= 0.76:
					warhead.visible = true
					var slide_t: float = _smooth01((p - 0.30) / 0.36)
					var twist_t: float = _smooth01((p - 0.62) / 0.14) if p >= 0.62 else 0.0
					warhead.position = wrp + Vector3(0.0, 0.0, -0.46 * (1.0 - slide_t))
					warhead.rotation = wrr + Vector3(0.0, 0.0, deg_to_rad(32.0) * (1.0 - twist_t))
				else:
					warhead.visible = true
					warhead.position = wrp
					warhead.rotation = wrr

			if p >= 0.72 and p <= 0.78:
				pos.z += sin(((p - 0.72) / 0.06) * PI) * 0.025

		GameConstants.WEAPON_M79:
			# v3.10.3 Exact 1:1 fp_arms.glb Sync: HingedBarrel open 0.10-0.22, hold 0.22-0.78, close 0.78-0.89 (pulse 0.85-0.92);
			# Shell40mm out 0.30-0.48, in 0.48-0.74
			var cant_m: float = _phase_trapezoid(p, 0.0, 0.14, 0.89, 1.0)
			pos = Vector3(-0.02 * cant_m, -0.034 * cant_m, 0.02 * cant_m)
			rot = Vector3(deg_to_rad(-6.0) * cant_m, deg_to_rad(10.0) * cant_m, deg_to_rad(14.0) * cant_m)

			var barrel: Node3D = get_cached_part("HingedBarrel")
			if barrel != null and _rest_rot.has("HingedBarrel"):
				var brr: Vector3 = _rest_rot["HingedBarrel"] as Vector3
				var break_w: float = _phase_trapezoid(p, 0.10, 0.22, 0.78, 0.89)
				# Forward-extending HingedBarrel rotates around -X to break downward 42 deg cleanly
				barrel.rotation = brr + Vector3(deg_to_rad(-42.0) * break_w, 0.0, 0.0)

			var shell: Node3D = get_cached_part("Shell40mm")
			if shell != null and _rest_pos.has("Shell40mm"):
				var srp: Vector3 = _rest_pos["Shell40mm"] as Vector3
				if p >= 0.30 and p < 0.48:
					var ts_out: float = _smooth01((p - 0.30) / 0.18)
					shell.visible = (p < 0.46)
					shell.position = srp + Vector3(0.0, -0.03 * ts_out, 0.19 * ts_out)
				elif p >= 0.48 and p < 0.74:
					var ts_in: float = _smooth01((p - 0.48) / 0.26)
					shell.visible = (p > 0.50)
					var sinv: float = 1.0 - ts_in
					shell.position = srp + Vector3(0.0, 0.015 * sinv, 0.18 * sinv)
				else:
					shell.visible = true
					shell.position = srp

			# Crisp barrel-snap shut pulse (0.85-0.92)
			if p >= 0.85 and p <= 0.92:
				rot.x += sin(((p - 0.85) / 0.07) * PI) * deg_to_rad(6.5)

		GameConstants.WEAPON_K54:
			if is_tactical:
				# Tactical Reload (+1 chambered): Drop partial mag -> Slam fresh mag -> Return (Slide stays forward!)
				var cant_kt: float = _phase_trapezoid(p, 0.0, 0.16, 0.84, 1.0)
				pos = Vector3(-0.020 * cant_kt, 0.030 * cant_kt, 0.010 * cant_kt)
				rot = Vector3(deg_to_rad(10.0) * cant_kt, deg_to_rad(12.0) * cant_kt, deg_to_rad(22.0) * cant_kt)

				var ktmag: Node3D = get_cached_part("Magazine")
				if ktmag != null and _rest_pos.has("Magazine"):
					var ktmrp: Vector3 = _rest_pos["Magazine"] as Vector3
					if p >= 0.18 and p < 0.44:
						var tkt_out: float = _smooth01((p - 0.18) / 0.26)
						ktmag.visible = (p < 0.42)
						ktmag.position = ktmrp + Vector3(0.0, -0.17 * tkt_out, 0.045 * tkt_out)
					elif p >= 0.44 and p < 0.74:
						var tkt_in: float = _smooth01((p - 0.44) / 0.30)
						ktmag.visible = (p > 0.46)
						var ktinv: float = 1.0 - tkt_in
						ktmag.position = ktmrp + Vector3(0.0, -0.17 * ktinv, 0.045 * ktinv)
					else:
						ktmag.visible = true
						ktmag.position = ktmrp

				if p >= 0.70 and p <= 0.78:
					pos.y += sin(((p - 0.70) / 0.08) * PI) * 0.012

				# Keep Slide fully forward (no slide-lock release needed when round is chambered)
				var ktslide: Node3D = get_cached_part("Slide")
				if ktslide != null and _rest_pos.has("Slide"):
					ktslide.position = _rest_pos["Slide"] as Vector3
			else:
				# v3.10.3 Empty Reload (Exact 1:1 fp_arms.glb Sync): Magazine out 0.18-0.44, in 0.44-0.73 (bump 0.71-0.77);
				# Empty Slide stays locked back < 0.82, pull back 0.82-0.88, slam forward 0.88-0.93 (pulse 0.90-0.96)
				var cant_k: float = _phase_trapezoid(p, 0.0, 0.16, 0.92, 1.0)
				pos = Vector3(-0.022 * cant_k, 0.032 * cant_k, 0.012 * cant_k)
				rot = Vector3(deg_to_rad(12.0) * cant_k, deg_to_rad(14.0) * cant_k, deg_to_rad(24.0) * cant_k)

				var kmag: Node3D = get_cached_part("Magazine")
				if kmag != null and _rest_pos.has("Magazine"):
					var kmrp: Vector3 = _rest_pos["Magazine"] as Vector3
					if p >= 0.18 and p < 0.44:
						var tk_out: float = _smooth01((p - 0.18) / 0.26)
						kmag.visible = (p < 0.42)
						kmag.position = kmrp + Vector3(0.0, -0.17 * tk_out, 0.045 * tk_out)
					elif p >= 0.44 and p < 0.73:
						var tk_in: float = _smooth01((p - 0.44) / 0.29)
						kmag.visible = (p > 0.46)
						var kinv: float = 1.0 - tk_in
						kmag.position = kmrp + Vector3(0.0, -0.17 * kinv, 0.045 * kinv)
					else:
						kmag.visible = true
						kmag.position = kmrp

				if p >= 0.71 and p <= 0.77:
					pos.y += sin(((p - 0.71) / 0.06) * PI) * 0.012

				var kslide: Node3D = get_cached_part("Slide")
				if kslide != null and _rest_pos.has("Slide"):
					var ksrp: Vector3 = _rest_pos["Slide"] as Vector3
					var slide_w: float = 0.0
					if p < 0.82:
						slide_w = 1.0
					elif p < 0.88:
						slide_w = lerpf(1.0, 1.08, _smooth01((p - 0.82) / 0.06))
					elif p <= 0.93:
						slide_w = lerpf(1.08, 0.0, _smooth01((p - 0.88) / 0.05))
					kslide.position = ksrp + Vector3(0.0, 0.0, 0.038 * slide_w)
					if p >= 0.90 and p <= 0.96:
						pos.z -= sin(((p - 0.90) / 0.06) * PI) * 0.012

		_:
			var curve: float = pow(sin(p * PI), 0.85)
			pos = Vector3(0.0, -0.045 * curve, 0.03 * curve)
			rot = Vector3(deg_to_rad(-18.0) * curve, deg_to_rad(12.0) * curve, deg_to_rad(22.0) * curve)

	return {
		"pos": pos,
		"rot": rot,
	}


# ==============================================================================
# UTILITY HELPERS
# ==============================================================================

func _collect_weapon_parts(node: Node) -> void:
	if node is Node3D and TRACKED_PART_NAMES.has(node.name):
		_parts[node.name] = node as Node3D
	for child in node.get_children():
		_collect_weapon_parts(child)


func _find_node_of_type(node: Node, type_name: String) -> Node:
	if node.get_class() == type_name:
		return node
	for child in node.get_children():
		var found: Node = _find_node_of_type(child, type_name)
		if found != null:
			return found
	return null


func _disable_shadows_recursive(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_disable_shadows_recursive(child)


func _smooth01(t: float) -> float:
	var c: float = clampf(t, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)


func _phase_trapezoid(p: float, in_start: float, in_end: float, out_start: float, out_end: float) -> float:
	if p <= in_start or p >= out_end:
		return 0.0
	if p < in_end:
		return _smooth01((p - in_start) / maxf(in_end - in_start, 0.001))
	if p <= out_start:
		return 1.0
	return 1.0 - _smooth01((p - out_start) / maxf(out_end - out_start, 0.001))
