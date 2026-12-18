class_name CharacterRigAnimator
extends Node3D

# Reusable Skeletal Character Rig & 14+4-Clip Animation Controller for VN Squadmates and KR Enemies.
# Drives MPFB2 53-bone Skeleton3D + AnimationPlayer + BoneAttachment3D ("hand_r") weapon mounting
# + live bone-tracked head & muzzle queries + Stage B acting clips with mobile Forward/Metal shadow budgeting.

const LOOPING_CLIPS: Array[String] = [
	"idle_ready",
	"walk_tactical",
	"run_combat",
	"crouch_idle",
	"crouch_walk",
	"prone_idle",
	"prone_crawl",
	"suppressed_duck",
	"downed_idle",
	"sit_truck_ride",
	"radio_check",
	"treat_wounded_kneel",
	"write_notebook",
]

const ACTING_CLIPS: Array[String] = [
	"sit_truck_ride",
	"radio_check",
	"treat_wounded_kneel",
	"write_notebook",
]

const ACTING_CLIP_FALLBACKS: Dictionary = {
	"sit_truck_ride": ["crouch_idle", "idle_ready"],
	"radio_check": ["idle_ready", "crouch_idle"],
	"treat_wounded_kneel": ["crouch_idle", "idle_ready"],
	"write_notebook": ["crouch_idle", "idle_ready"],
}

const ONESHOT_CLIPS: Array[String] = [
	"aim_fire",
	"reload",
	"hit_flinch",
	"death_front",
	"death_back",
]

const DEATH_CLIPS: Array[String] = [
	"death_front",
	"death_back",
]

# Calibrated local quaternion inside hand_r bone space so mounted weapons point dead-straight -Z with +Y up
# in aim_fire and follow hand motion naturally through all 14 animations.
const HAND_R_ALIGN_QUAT: Quaternion = Quaternion(0.2567, 0.3305, -0.5848, 0.6949)
const DEFAULT_BLEND_SEC: float = 0.14
const CRISP_BLEND_SEC: float = 0.06
const FLINCH_SPRING_OMEGA: float = 16.5
const FLINCH_SPRING_ZETA: float = 0.78
const SLUMP_SPRING_OMEGA: float = 15.0
const SLUMP_SPRING_ZETA: float = 0.82
const DEATH_JOLT_DURATION: float = 0.22

var is_dead: bool = false

var _body_root: Node3D = null
var _skeleton: Skeleton3D = null
var _anim_player: AnimationPlayer = null
var _weapon_bone_attach: BoneAttachment3D = null
var _weapon_align_pivot: Node3D = null
var _weapon_node: Node3D = null
var _muzzle_marker: Marker3D = null

var _head_bone_idx: int = -1
var _hand_r_bone_idx: int = -1
var _current_anim: String = ""
var _anim_count: int = 0
var _anim_name_map: Dictionary = {} # short clip name -> AnimationPlayer key
var _body_glb_path: String = ""
var _weapon_glb_path: String = ""
var _geometry_nodes: Array[GeometryInstance3D] = []

var _base_weapon_pos: Vector3 = Vector3.ZERO
var _base_body_pos: Vector3 = Vector3.ZERO
var _recoil_kick: float = 0.0

# Directional procedural upper-body/root hit-flinch damped spring, knee-buckle slump & death-snap jolt
var _flinch_spring_rot: Vector3 = Vector3.ZERO
var _flinch_spring_vel: Vector3 = Vector3.ZERO
var _flinch_slump_y: float = 0.0
var _flinch_slump_vel: float = 0.0
var _flinch_impulse_strength: float = 0.0
var _death_jolt_start_rot: Vector3 = Vector3.ZERO
var _death_jolt_timer: float = 0.0
var _death_jolt_duration: float = DEATH_JOLT_DURATION


func _process(delta: float) -> void:
	if _recoil_kick > 0.0001:
		_recoil_kick = lerpf(_recoil_kick, 0.0, minf(delta * 16.0, 1.0))
		if _recoil_kick < 0.0005:
			_recoil_kick = 0.0
		if is_instance_valid(_weapon_node):
			_weapon_node.position = _base_weapon_pos + Vector3(0.0, _recoil_kick * 0.14, _recoil_kick * 0.65)

	if is_dead:
		if (
			_flinch_spring_rot != Vector3.ZERO
			or _flinch_spring_vel != Vector3.ZERO
			or absf(_flinch_slump_y) > 0.0001
			or absf(_flinch_slump_vel) > 0.0001
			or _flinch_impulse_strength > 0.0
		):
			_reset_flinch_spring()
		if _death_jolt_timer > 0.0:
			_death_jolt_timer = maxf(_death_jolt_timer - delta, 0.0)
			var t: float = clampf(_death_jolt_timer / maxf(_death_jolt_duration, 0.001), 0.0, 1.0)
			var ease_t: float = t * t
			if is_instance_valid(_body_root):
				_body_root.rotation = _death_jolt_start_rot * ease_t
			if _death_jolt_timer <= 0.0:
				_death_jolt_start_rot = Vector3.ZERO
				if is_instance_valid(_body_root):
					_body_root.rotation = Vector3.ZERO
		elif is_instance_valid(_body_root) and _body_root.rotation != Vector3.ZERO:
			_body_root.rotation = Vector3.ZERO
		return

	var has_rot_spring: bool = _flinch_spring_rot.length_squared() > 0.000001 or _flinch_spring_vel.length_squared() > 0.000001
	var has_slump_spring: bool = absf(_flinch_slump_y) > 0.0001 or absf(_flinch_slump_vel) > 0.0005
	if has_rot_spring or has_slump_spring:
		var clamped_dt: float = clampf(delta, 0.0, 0.10)
		if clamped_dt > 0.00001:
			var substeps: int = maxi(1, int(ceil(clamped_dt / 0.0167)))
			var step_dt: float = clamped_dt / float(substeps)
			if has_rot_spring:
				var omega_sq: float = FLINCH_SPRING_OMEGA * FLINCH_SPRING_OMEGA
				var damp_k: float = 2.0 * FLINCH_SPRING_ZETA * FLINCH_SPRING_OMEGA
				for _i in range(substeps):
					var acc: Vector3 = -_flinch_spring_rot * omega_sq - _flinch_spring_vel * damp_k
					_flinch_spring_vel += acc * step_dt
					_flinch_spring_rot += _flinch_spring_vel * step_dt
				if _flinch_spring_rot.length_squared() < 0.00000025 and _flinch_spring_vel.length_squared() < 0.00001:
					_flinch_spring_rot = Vector3.ZERO
					_flinch_spring_vel = Vector3.ZERO
			if has_slump_spring:
				var s_omega_sq: float = SLUMP_SPRING_OMEGA * SLUMP_SPRING_OMEGA
				var s_damp_k: float = 2.0 * SLUMP_SPRING_ZETA * SLUMP_SPRING_OMEGA
				for _i in range(substeps):
					var s_acc: float = -_flinch_slump_y * s_omega_sq - _flinch_slump_vel * s_damp_k
					_flinch_slump_vel += s_acc * step_dt
					_flinch_slump_y = clampf(_flinch_slump_y + _flinch_slump_vel * step_dt, -0.095, 0.015)
				if absf(_flinch_slump_y) < 0.0004 and absf(_flinch_slump_vel) < 0.002:
					_flinch_slump_y = 0.0
					_flinch_slump_vel = 0.0
			if is_instance_valid(_body_root):
				_body_root.rotation = _flinch_spring_rot
				_body_root.position = Vector3(_base_body_pos.x, _base_body_pos.y + _flinch_slump_y, _base_body_pos.z)
	elif is_instance_valid(_body_root):
		if _body_root.rotation != Vector3.ZERO:
			_body_root.rotation = Vector3.ZERO
		if _body_root.position != _base_body_pos:
			_body_root.position = _base_body_pos

	if _flinch_impulse_strength > 0.0:
		_flinch_impulse_strength = maxf(_flinch_impulse_strength - delta * 3.2, 0.0)


func _exit_tree() -> void:
	if is_instance_valid(_anim_player):
		_anim_player.stop()
	_reset_death_jolt()
	_reset_flinch_spring()
	_geometry_nodes.clear()
	_anim_name_map.clear()


func setup(body_glb_path: String, weapon_glb_path: String = "") -> bool:
	_clear_rig()
	is_dead = false
	_current_anim = ""
	_body_glb_path = body_glb_path
	_weapon_glb_path = ""
	_recoil_kick = 0.0
	_base_body_pos = Vector3.ZERO
	_flinch_spring_rot = Vector3.ZERO
	_flinch_spring_vel = Vector3.ZERO
	_flinch_slump_y = 0.0
	_flinch_slump_vel = 0.0
	_flinch_impulse_strength = 0.0
	_death_jolt_start_rot = Vector3.ZERO
	_death_jolt_timer = 0.0
	_death_jolt_duration = DEATH_JOLT_DURATION

	var loaded_scene: PackedScene = null
	if body_glb_path != "" and ResourceLoader.exists(body_glb_path):
		loaded_scene = ResourceLoader.load(body_glb_path) as PackedScene

	if loaded_scene != null:
		_body_root = loaded_scene.instantiate() as Node3D

	var used_fallback: bool = false
	if _body_root == null:
		used_fallback = true
		_body_root = _build_fallback_body()

	_body_root.name = "RigBody"
	_base_body_pos = _body_root.position
	add_child(_body_root)

	_skeleton = _find_skeleton_recursive(_body_root)
	_anim_player = _find_anim_player_recursive(_body_root)

	_geometry_nodes.clear()
	_collect_geometry_and_apply_shadow_budget(_body_root)

	if is_instance_valid(_skeleton):
		_head_bone_idx = _skeleton.find_bone("head")
		_hand_r_bone_idx = _skeleton.find_bone("hand_r")
	else:
		_head_bone_idx = -1
		_hand_r_bone_idx = -1

	_configure_animations()

	if weapon_glb_path != "":
		mount_weapon(weapon_glb_path)
	else:
		_ensure_fallback_muzzle()

	if is_instance_valid(_anim_player) and _anim_name_map.has("idle_ready"):
		play_state("idle_ready", 0.0, true)
		_anim_player.advance(0.0)

	return (not used_fallback) and has_skeleton()


func mount_weapon(weapon_glb_path: String) -> bool:
	_clear_weapon()
	_weapon_glb_path = weapon_glb_path

	var mount_parent: Node3D = null
	if is_instance_valid(_skeleton) and _hand_r_bone_idx >= 0:
		_weapon_bone_attach = BoneAttachment3D.new()
		_weapon_bone_attach.name = "RightHandWeaponAttach"
		_weapon_bone_attach.bone_name = "hand_r"
		_skeleton.add_child(_weapon_bone_attach)

		_weapon_align_pivot = Node3D.new()
		_weapon_align_pivot.name = "WeaponAlignPivot"
		_weapon_align_pivot.quaternion = HAND_R_ALIGN_QUAT.normalized()
		_weapon_bone_attach.add_child(_weapon_align_pivot)
		mount_parent = _weapon_align_pivot
	elif is_instance_valid(_body_root):
		_weapon_align_pivot = Node3D.new()
		_weapon_align_pivot.name = "FallbackWeaponPivot"
		_weapon_align_pivot.position = Vector3(0.18, 1.18, -0.32)
		_body_root.add_child(_weapon_align_pivot)
		mount_parent = _weapon_align_pivot
	else:
		return false

	var loaded_weapon: PackedScene = null
	if weapon_glb_path != "" and ResourceLoader.exists(weapon_glb_path):
		loaded_weapon = ResourceLoader.load(weapon_glb_path) as PackedScene

	var ok: bool = false
	if loaded_weapon != null:
		_weapon_node = loaded_weapon.instantiate() as Node3D
		if _weapon_node != null:
			ok = true

	if _weapon_node == null:
		_weapon_node = _build_fallback_weapon()

	_weapon_node.name = "MountedWeapon"
	var w_lower: String = weapon_glb_path.to_lower()
	var muzzle_local: Vector3 = Vector3(0.0, 0.020, -0.60)
	if w_lower.contains("b41") or w_lower.contains("rpg"):
		_weapon_node.scale = Vector3(0.95, 0.95, 0.95)
		_base_weapon_pos = Vector3(0.02, 0.14, 0.16)
		muzzle_local = Vector3(0.0, 0.020, -0.82)
	elif w_lower.contains("rpd"):
		_weapon_node.scale = Vector3(0.90, 0.90, 0.90)
		_base_weapon_pos = Vector3(0.0, 0.058, -0.055)
		muzzle_local = Vector3(0.0, 0.026, -0.70)
	elif w_lower.contains("m79"):
		_weapon_node.scale = Vector3(0.92, 0.92, 0.92)
		_base_weapon_pos = Vector3(0.0, 0.050, -0.045)
		muzzle_local = Vector3(0.0, 0.024, -0.42)
	elif w_lower.contains("k54"):
		_weapon_node.scale = Vector3(0.95, 0.95, 0.95)
		_base_weapon_pos = Vector3(0.0, 0.045, -0.022)
		muzzle_local = Vector3(0.0, 0.030, -0.17)
	else:
		# AKM rifle seated cleanly with pistol grip in hand_r and stock at right shoulder
		_weapon_node.scale = Vector3(0.92, 0.92, 0.92)
		_base_weapon_pos = Vector3(0.0, 0.062, -0.055)
		muzzle_local = Vector3(0.0, 0.020, -0.60)

	_weapon_node.position = _base_weapon_pos
	_weapon_node.rotation = Vector3.ZERO
	mount_parent.add_child(_weapon_node)
	_set_shadow_casting_recursive(_weapon_node, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_collect_geometry_nodes(_weapon_node)

	_muzzle_marker = Marker3D.new()
	_muzzle_marker.name = "MuzzleMarker"
	_muzzle_marker.position = muzzle_local
	_weapon_node.add_child(_muzzle_marker)
	return ok


func get_head_world_pos() -> Vector3:
	if is_instance_valid(_skeleton) and _head_bone_idx >= 0:
		var pose: Transform3D = _skeleton.get_bone_global_pose(_head_bone_idx)
		var local_eye: Vector3 = pose.origin + pose.basis.y * 0.06
		if _skeleton.is_inside_tree():
			return _skeleton.to_global(local_eye)
		return global_position + local_eye
	if is_inside_tree():
		return global_position + Vector3(0.0, 1.54, 0.0)
	return position + Vector3(0.0, 1.54, 0.0)


func get_muzzle_world_pos() -> Vector3:
	if is_instance_valid(_muzzle_marker) and _muzzle_marker.is_inside_tree():
		return _muzzle_marker.global_position
	var fwd: Vector3 = -global_transform.basis.z.normalized() if is_inside_tree() else Vector3.FORWARD
	var base_p: Vector3 = global_position if is_inside_tree() else position
	return base_p + Vector3(0.0, 1.28, 0.0) + fwd * 0.65


func play_state(anim_name: String, blend_sec: float = -1.0, force_restart: bool = false) -> void:
	if anim_name == "":
		return

	var is_death_clip: bool = DEATH_CLIPS.has(anim_name)
	if is_dead:
		if not (is_death_clip and force_restart):
			return

	if is_death_clip:
		is_dead = true
		_reset_flinch_spring()
	elif anim_name == "hit_flinch" and _flinch_spring_rot.length_squared() < 0.0004 and _flinch_impulse_strength < 0.10:
		_inject_flinch_impulse(Vector3(0.0, 0.0, -1.0), false)

	if not is_instance_valid(_anim_player):
		_current_anim = anim_name
		return

	var resolved_key: String = _resolve_anim_key(anim_name)
	if resolved_key == "":
		resolved_key = _resolve_anim_key("idle_ready")
		if resolved_key == "":
			return

	if not force_restart and _current_anim == anim_name:
		if is_death_clip or _anim_player.is_playing():
			return

	var effective_blend: float = blend_sec
	if effective_blend < 0.0:
		effective_blend = CRISP_BLEND_SEC if (anim_name == "hit_flinch" or anim_name == "aim_fire") else DEFAULT_BLEND_SEC
	var safe_blend: float = maxf(effective_blend, 0.0)
	if force_restart and _current_anim == anim_name:
		if is_death_clip:
			_anim_player.stop()
			_anim_player.play(resolved_key, 0.0)
			_anim_player.seek(0.0, true)
		else:
			_anim_player.seek(0.0, true)
			_anim_player.play(resolved_key, safe_blend)
	else:
		_anim_player.play(resolved_key, safe_blend)

	_current_anim = anim_name


func _world_hit_to_local_from(hit_from_world: Vector3) -> Vector3:
	var local_from: Vector3 = Vector3(0.0, 0.0, -1.0)
	if hit_from_world != Vector3.ZERO and is_inside_tree():
		var world_vec: Vector3 = hit_from_world - global_position
		world_vec.y = 0.0
		if world_vec.length_squared() > 0.0001:
			var inv_dir: Vector3 = global_transform.basis.inverse() * world_vec.normalized()
			inv_dir.y = 0.0
			if inv_dir.length_squared() > 0.0001:
				local_from = inv_dir.normalized()
	return local_from


func trigger_hit_flinch(
	hit_from_world: Vector3 = Vector3.ZERO,
	is_headshot: bool = false,
	intensity_mult: float = 1.0
) -> void:
	if is_dead:
		return

	var local_from: Vector3 = _world_hit_to_local_from(hit_from_world)
	_inject_flinch_impulse(local_from, is_headshot, intensity_mult)
	play_state("hit_flinch", CRISP_BLEND_SEC, true)


func play_hit_flinch(
	hit_from_world: Vector3 = Vector3.ZERO,
	is_headshot: bool = false,
	intensity_mult: float = 1.0
) -> void:
	trigger_hit_flinch(hit_from_world, is_headshot, intensity_mult)


func trigger_death_jolt(hit_from_world: Vector3 = Vector3.ZERO, is_headshot: bool = false) -> void:
	var local_from: Vector3 = _world_hit_to_local_from(hit_from_world)
	var lat_x: float = local_from.x
	if absf(lat_x) < 0.12:
		lat_x = 0.25 if ((get_instance_id() & 1) == 0) else -0.25

	var pitch_mag: float = deg_to_rad(30.0 if is_headshot else 19.0)
	var yaw_mag: float = deg_to_rad(18.0 if is_headshot else 13.0)
	var roll_mag: float = deg_to_rad(14.0 if is_headshot else 10.0)

	# Front hit (-Z) violently snaps upper body backward (+X pitch); headshot adds sharp backward whip
	_death_jolt_start_rot = Vector3(
		clampf(-local_from.z * pitch_mag + (deg_to_rad(6.0) if is_headshot else 0.0), deg_to_rad(-34.0), deg_to_rad(38.0)),
		clampf(-lat_x * yaw_mag, deg_to_rad(-26.0), deg_to_rad(26.0)),
		clampf(lat_x * roll_mag, deg_to_rad(-22.0), deg_to_rad(22.0))
	)
	_death_jolt_duration = DEATH_JOLT_DURATION
	_death_jolt_timer = DEATH_JOLT_DURATION
	if is_instance_valid(_body_root):
		_body_root.rotation = _death_jolt_start_rot


func get_flinch_impulse_strength() -> float:
	if is_dead:
		return 0.0
	var spring_ratio: float = clampf(_flinch_spring_rot.length() / deg_to_rad(22.0), 0.0, 1.0)
	return clampf(maxf(_flinch_impulse_strength, spring_ratio), 0.0, 1.0)


func _inject_flinch_impulse(local_from: Vector3, is_headshot: bool, intensity_mult: float = 1.0) -> void:
	# local_from points from character toward attacker in character local space (-Z = front, +X = right)
	var mult: float = clampf(intensity_mult, 0.7, 1.5)
	var pitch_mag: float = deg_to_rad((26.0 if is_headshot else 17.5) * mult)
	var yaw_mag: float = deg_to_rad(16.0 * mult)
	var roll_mag: float = deg_to_rad(12.0 * mult)

	var lat_x: float = local_from.x
	if absf(lat_x) < 0.08:
		lat_x = 0.22 if ((Time.get_ticks_usec() & 1) == 0) else -0.22

	# Front hit (-Z) snaps torso backward (+X pitch); right hit (+X) twists right shoulder back (-Y yaw) & leans left (+Z roll)
	var impulse_rot: Vector3 = Vector3(
		-local_from.z * pitch_mag + (deg_to_rad(6.0 * mult) if is_headshot else 0.0),
		-lat_x * yaw_mag,
		lat_x * roll_mag
	)
	_flinch_spring_rot = Vector3(
		clampf(_flinch_spring_rot.x + impulse_rot.x * 0.62, deg_to_rad(-34.0), deg_to_rad(38.0)),
		clampf(_flinch_spring_rot.y + impulse_rot.y * 0.62, deg_to_rad(-28.0), deg_to_rad(28.0)),
		clampf(_flinch_spring_rot.z + impulse_rot.z * 0.62, deg_to_rad(-22.0), deg_to_rad(22.0))
	)
	var vel_scale: float = (13.0 if is_headshot else 9.0) * mult
	_flinch_spring_vel += impulse_rot * vel_scale

	# Downward knee-buckle slump (0.05..0.09m) on _body_root.position.y that springs smoothly back to 0.0
	var slump_mag: float = clampf((0.085 if is_headshot else 0.058) * mult, 0.05, 0.09)
	_flinch_slump_y = clampf(_flinch_slump_y - slump_mag * 0.65, -0.09, 0.0)
	_flinch_slump_vel = clampf(_flinch_slump_vel - slump_mag * 8.5, -1.6, 0.5)

	_flinch_impulse_strength = clampf(maxf(_flinch_impulse_strength, (1.0 if is_headshot else 0.72) * mult), 0.0, 1.0)
	if is_instance_valid(_body_root):
		_body_root.rotation = _flinch_spring_rot
		_body_root.position = Vector3(_base_body_pos.x, _base_body_pos.y + _flinch_slump_y, _base_body_pos.z)


func _reset_flinch_spring() -> void:
	_flinch_spring_rot = Vector3.ZERO
	_flinch_spring_vel = Vector3.ZERO
	_flinch_slump_y = 0.0
	_flinch_slump_vel = 0.0
	_flinch_impulse_strength = 0.0
	if is_instance_valid(_body_root):
		if _death_jolt_timer <= 0.0:
			_body_root.rotation = Vector3.ZERO
		_body_root.position = _base_body_pos


func _reset_death_jolt() -> void:
	_death_jolt_start_rot = Vector3.ZERO
	_death_jolt_timer = 0.0
	_death_jolt_duration = DEATH_JOLT_DURATION
	if is_instance_valid(_body_root):
		_body_root.rotation = Vector3.ZERO


func reset_dead_lock() -> void:
	is_dead = false
	_reset_death_jolt()
	_reset_flinch_spring()


func is_dead_locked() -> bool:
	return is_dead


func get_current_anim() -> String:
	return _current_anim


func has_skeleton() -> bool:
	return is_instance_valid(_skeleton) and _skeleton.get_bone_count() > 0


func get_animation_count() -> int:
	return _anim_count


func has_clip(anim_name: String) -> bool:
	if anim_name.is_empty():
		return false
	if _anim_name_map.has(anim_name):
		return true
	return is_instance_valid(_anim_player) and _anim_player.has_animation(anim_name)


func get_skeleton() -> Skeleton3D:
	return _skeleton


func get_animation_player() -> AnimationPlayer:
	return _anim_player


func apply_recoil_kick(strength: float = 0.055) -> void:
	_recoil_kick = clampf(_recoil_kick + strength, 0.0, 0.14)


func set_fade_alpha(alpha: float) -> void:
	var transp: float = clampf(1.0 - alpha, 0.0, 1.0)
	for g in _geometry_nodes:
		if is_instance_valid(g):
			g.transparency = transp


func _configure_animations() -> void:
	_anim_name_map.clear()
	_anim_count = 0
	if not is_instance_valid(_anim_player):
		return

	_anim_player.playback_default_blend_time = DEFAULT_BLEND_SEC
	var anim_list: PackedStringArray = _anim_player.get_animation_list()
	for raw_name_v in anim_list:
		var full_name: String = str(raw_name_v)
		if full_name == "RESET":
			continue
		var short_name: String = full_name
		var slash_idx: int = full_name.rfind("/")
		if slash_idx >= 0:
			short_name = full_name.substr(slash_idx + 1)

		_anim_name_map[full_name] = full_name
		_anim_name_map[short_name] = full_name
		_anim_count += 1

		var anim_res: Animation = _anim_player.get_animation(full_name)
		if anim_res != null:
			if LOOPING_CLIPS.has(short_name):
				anim_res.loop_mode = Animation.LOOP_LINEAR
			elif ONESHOT_CLIPS.has(short_name):
				anim_res.loop_mode = Animation.LOOP_NONE


func _resolve_anim_key(anim_name: String) -> String:
	if _anim_name_map.has(anim_name):
		return str(_anim_name_map[anim_name])
	if is_instance_valid(_anim_player) and _anim_player.has_animation(anim_name):
		return anim_name
	if ACTING_CLIP_FALLBACKS.has(anim_name):
		var fallbacks_v: Variant = ACTING_CLIP_FALLBACKS[anim_name]
		if fallbacks_v is Array:
			for fb_v in (fallbacks_v as Array):
				var fb: String = str(fb_v)
				if _anim_name_map.has(fb):
					return str(_anim_name_map[fb])
				if is_instance_valid(_anim_player) and _anim_player.has_animation(fb):
					return fb
	return ""


func _clear_weapon() -> void:
	if is_instance_valid(_muzzle_marker):
		_muzzle_marker.queue_free()
		_muzzle_marker = null
	if is_instance_valid(_weapon_node):
		_weapon_node.queue_free()
		_weapon_node = null
	if is_instance_valid(_weapon_align_pivot):
		_weapon_align_pivot.queue_free()
		_weapon_align_pivot = null
	if is_instance_valid(_weapon_bone_attach):
		_weapon_bone_attach.queue_free()
		_weapon_bone_attach = null


func _clear_rig() -> void:
	_clear_weapon()
	if is_instance_valid(_anim_player):
		_anim_player.stop()
	if is_instance_valid(_body_root):
		var parent_n: Node = _body_root.get_parent()
		if parent_n != null:
			parent_n.remove_child(_body_root)
		_body_root.queue_free()
		_body_root = null
	_skeleton = null
	_anim_player = null
	_head_bone_idx = -1
	_hand_r_bone_idx = -1
	_anim_count = 0
	_anim_name_map.clear()
	_geometry_nodes.clear()


func _ensure_fallback_muzzle() -> void:
	if is_instance_valid(_muzzle_marker) or not is_instance_valid(_body_root):
		return
	_muzzle_marker = Marker3D.new()
	_muzzle_marker.name = "MuzzleMarker"
	_muzzle_marker.position = Vector3(0.18, 1.24, -0.68)
	_body_root.add_child(_muzzle_marker)


func _find_skeleton_recursive(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found: Skeleton3D = _find_skeleton_recursive(child)
		if found != null:
			return found
	return null


func _find_anim_player_recursive(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found: AnimationPlayer = _find_anim_player_recursive(child)
		if found != null:
			return found
	return null


func _collect_geometry_and_apply_shadow_budget(node: Node) -> void:
	if node is GeometryInstance3D:
		var gi: GeometryInstance3D = node as GeometryInstance3D
		_geometry_nodes.append(gi)
		var lower_n: String = node.name.to_lower()
		# Mobile Forward/Metal shadow budget: primary body silhouette casts shadows; small accessories skip shadow pass
		if lower_n.contains("body") or lower_n.contains("torso") or lower_n.contains("fallback"):
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		else:
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_collect_geometry_and_apply_shadow_budget(child)


func _collect_geometry_nodes(node: Node) -> void:
	if node is GeometryInstance3D:
		_geometry_nodes.append(node as GeometryInstance3D)
	for child in node.get_children():
		_collect_geometry_nodes(child)


func _set_shadow_casting_recursive(node: Node, mode: GeometryInstance3D.ShadowCastingSetting) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = mode
	for child in node.get_children():
		_set_shadow_casting_recursive(child, mode)


func _build_fallback_body() -> Node3D:
	var root_n: Node3D = Node3D.new()
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "FallbackBody"
	var cm: CapsuleMesh = CapsuleMesh.new()
	cm.radius = 0.28
	cm.height = 1.66
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.24, 0.30, 0.18)
	mi.mesh = cm
	mi.material_override = mat
	mi.position = Vector3(0.0, 0.85, 0.0)
	root_n.add_child(mi)
	return root_n


func _build_fallback_weapon() -> Node3D:
	var root_n: Node3D = Node3D.new()
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.05, 0.08, 0.62)
	mi.mesh = bm
	mi.position = Vector3(0.0, 0.0, -0.22)
	root_n.add_child(mi)
	return root_n
