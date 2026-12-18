class_name CinematicSequencer
extends Node

# Reusable Stage B Tier-1 In-Engine 3D Cutscene Sequencer (v4.0.0 / ADR-0009)
# Drives all 20 campaign missions directly inside the live 3D battlefield with zero .ogv video
# files and zero robotic TTS: supports First-Person Semi-Free Look (+-30 deg yaw / +-15 deg pitch),
# establishing splines, prop close-ups, over-the-shoulder shots, squad acting clips, color-coded
# cinematic subtitles, PRC-25 PTT / real SFX cues, dawn lighting transitions, 2.39:1 letterbox,
# Hold-to-Skip (1.25s), and strict Zero-Battle-Music handoff into active combat.

const DEFAULT_LETTERBOX_ASPECT: float = GameConstants.CINEMATIC_LETTERBOX_ASPECT
const DEFAULT_HOLD_SKIP_SEC: float = GameConstants.CINEMATIC_HOLD_SKIP_SEC
const DEFAULT_MUSIC_FADE_SEC: float = 0.65
const DEFAULT_CAMERA_FOV: float = 65.0
const CLOSEUP_CAMERA_FOV: float = 48.0
const SKIP_DECAY_RATE: float = 2.5

var _chapter_data: Dictionary = {}
var _sequences: Dictionary = {} # seq_key -> parsed SequenceDict

var _player: Node3D = null
var _world_root: Node3D = null
var _squad_refs: Array = []
var _env_lighting: Node = null

var _cinematic_camera: Camera3D = null
var _interior_light: OmniLight3D = null
var _prev_player_camera: Camera3D = null
var _prev_player_camera_was_current: bool = false

var _playing: bool = false
var _active_key: String = ""
var _active_seq: Dictionary = {}
var _active_seq_id: String = ""
var _elapsed_sec: float = 0.0
var _duration_sec: float = 0.0
var _letterbox_aspect: float = 0.0
var _skippable: bool = true
var _hold_skip_sec: float = DEFAULT_HOLD_SKIP_SEC
var _skip_hold_elapsed: float = 0.0
var _skip_progress: float = 0.0
var _music_active: bool = false
var _fade_music_on_end_sec: float = DEFAULT_MUSIC_FADE_SEC
var _dawn_triggered: bool = false
var _rain_fade_active: bool = false
var _rain_fade_duration_sec: float = 0.0
var _rain_target_ratio: float = 1.0
var _rain_modified: bool = false
var _active_shot_index: int = -1
var _fp_base_yaw_rad: float = 0.0
var _fp_base_pitch_rad: float = 0.0

var _fired_subtitles: Dictionary = {}
var _fired_actor_clips: Dictionary = {}
var _active_actors: Array[Node] = []

var _cached_eb: Node = null
var _cached_audio: Node = null
var _cached_lb: Node = null
var _method_sig_cache: Dictionary = {}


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


func _ready() -> void:
	# Inherit BattleLevel's PROCESS_MODE_PAUSABLE so cutscenes pause cleanly on pause menu
	process_mode = Node.PROCESS_MODE_INHERIT
	if not is_in_group("cinematic_sequencer"):
		add_to_group("cinematic_sequencer")


func _exit_tree() -> void:
	reset()
	_cached_eb = null
	_cached_audio = null
	_cached_lb = null
	_method_sig_cache.clear()


# ==============================================================================
# PUBLIC API
# ==============================================================================

func configure(
	chapter_data: Dictionary,
	player_ref: Node3D,
	world_root: Node3D,
	squad_refs: Array,
	env_lighting_ref: Node = null
) -> void:
	reset()

	_chapter_data = chapter_data.duplicate(true)
	_player = player_ref
	_world_root = world_root
	_squad_refs = squad_refs.duplicate()
	_env_lighting = env_lighting_ref

	var raw_cinematics: Variant = _chapter_data.get("cinematics", {})
	if raw_cinematics is Dictionary:
		var cin_dict: Dictionary = raw_cinematics as Dictionary
		for raw_k in cin_dict.keys():
			var seq_key: String = str(raw_k).strip_edges()
			var raw_v: Variant = cin_dict[raw_k]
			if seq_key.is_empty() or not (raw_v is Dictionary):
				continue
			var parsed: Dictionary = _parse_sequence(raw_v as Dictionary, seq_key)
			if not parsed.is_empty():
				_sequences[seq_key] = parsed


func reset() -> void:
	if _playing:
		_playing = false
		_set_cinematic_music(false, 0.0, "")
		_release_active_actors()
		_restore_player_camera()
		_release_player_lock()

	_free_cinematic_camera()
	_free_interior_light()
	if _rain_modified:
		var lb_rst: Node = _resolve_level_builder()
		if is_instance_valid(lb_rst) and lb_rst.has_method("set_weather_intensity"):
			lb_rst.call("set_weather_intensity", 1.0)
	_rain_fade_active = false
	_rain_fade_duration_sec = 0.0
	_rain_target_ratio = 1.0
	_rain_modified = false

	_active_key = ""
	_active_seq.clear()
	_active_seq_id = ""
	_elapsed_sec = 0.0
	_duration_sec = 0.0
	_letterbox_aspect = 0.0
	_skippable = true
	_hold_skip_sec = DEFAULT_HOLD_SKIP_SEC
	_skip_hold_elapsed = 0.0
	_skip_progress = 0.0
	_music_active = false
	_fade_music_on_end_sec = DEFAULT_MUSIC_FADE_SEC
	_dawn_triggered = false
	_active_shot_index = -1
	_fp_base_yaw_rad = 0.0
	_fp_base_pitch_rad = 0.0
	_fired_subtitles.clear()
	_fired_actor_clips.clear()
	_active_actors.clear()

	_chapter_data.clear()
	_sequences.clear()
	_squad_refs.clear()
	_player = null
	_world_root = null
	_env_lighting = null
	_cached_lb = null
	_prev_player_camera = null
	_prev_player_camera_was_current = false


func has_sequence(seq_key: String) -> bool:
	return not _find_sequence_key(seq_key).is_empty()


func play_sequence(seq_key: String) -> bool:
	var resolved_key: String = _find_sequence_key(seq_key)
	if resolved_key.is_empty():
		return false

	if _playing:
		_finish_active_sequence(true)

	var seq: Dictionary = _sequences[resolved_key] as Dictionary
	_playing = true
	_active_key = resolved_key
	_active_seq = seq
	_active_seq_id = str(seq.get("id", resolved_key))
	_elapsed_sec = 0.0
	_duration_sec = maxf(float(seq.get("duration_sec", 5.0)), 0.1)
	_letterbox_aspect = maxf(float(seq.get("letterbox_aspect", DEFAULT_LETTERBOX_ASPECT)), 0.0)
	_skippable = bool(seq.get("skippable", true))
	_hold_skip_sec = maxf(float(seq.get("hold_skip_sec", DEFAULT_HOLD_SKIP_SEC)), 0.1)
	_skip_hold_elapsed = 0.0
	_skip_progress = 0.0
	_fade_music_on_end_sec = maxf(float(seq.get("fade_music_on_end_sec", DEFAULT_MUSIC_FADE_SEC)), 0.0)
	_dawn_triggered = false
	_active_shot_index = -1
	_fp_base_yaw_rad = 0.0
	_fp_base_pitch_rad = 0.0
	_fired_subtitles.clear()
	_fired_actor_clips.clear()
	_active_actors.clear()

	# Snapshot player camera before switching
	_prev_player_camera = _resolve_player_camera()
	_prev_player_camera_was_current = is_instance_valid(_prev_player_camera) and _prev_player_camera.current

	# Lock player immediately (semi-free look is configured on shot entry if shot 0 is fp_semi_free)
	_lock_player(false, GameConstants.CINEMATIC_FP_MAX_YAW_DEG, GameConstants.CINEMATIC_FP_MAX_PITCH_DEG)

	# Cutscene-only music (strictly silenced on finish/skip to preserve Zero-Battle-Music)
	var music_cue: String = str(seq.get("music_cue", "")).strip_edges()
	if not music_cue.is_empty():
		_music_active = true
		_set_cinematic_music(true, 0.35, music_cue)
	else:
		_music_active = false

	# Optional diegetic interior lantern (e.g. dim hurricane lamp under truck canvas; shadow-free, 0 flares)
	var il_v: Variant = seq.get("interior_light", {})
	if il_v is Dictionary and not (il_v as Dictionary).is_empty():
		_spawn_interior_light(il_v as Dictionary)
	else:
		_free_interior_light()

	# Optional dawn transition & monsoon rain easing (e.g. M01 Closing Vignette 12s dawn + rain 100% -> 28%)
	var dawn_sec: float = maxf(float(seq.get("dawn_transition_sec", 0.0)), 0.0)
	if dawn_sec > 0.0:
		_trigger_dawn_transition(dawn_sec)
	_rain_fade_active = false
	_rain_fade_duration_sec = 0.0
	_rain_target_ratio = 1.0
	if bool(seq.get("has_rain_target", false)):
		_rain_fade_active = true
		_rain_fade_duration_sec = dawn_sec if dawn_sec > 0.0 else _duration_sec
		_rain_target_ratio = clampf(float(seq.get("target_rain_ratio", 1.0)), 0.05, 1.0)

	var eb: Node = _eb()
	if eb != null and eb.has_signal("cinematic_started"):
		eb.emit_signal("cinematic_started", _active_seq_id, int(seq.get("tier", 1)))

	# Evaluate t=0 immediately so shot 0, t=0 actor clips, and t=0 subtitles engage on frame 0
	_evaluate_timeline(0.0)
	return true


func skip_active_sequence() -> void:
	if not _playing:
		return
	_finish_active_sequence(true)


func update_hold_skip(is_holding: bool, delta: float) -> float:
	if not _playing or not _skippable:
		_skip_hold_elapsed = 0.0
		_skip_progress = 0.0
		return 0.0

	var dt: float = maxf(delta, 0.0)
	var hold_dur: float = maxf(_hold_skip_sec, 0.1)
	if is_holding:
		_skip_hold_elapsed += dt
		_skip_progress = clampf(_skip_hold_elapsed / hold_dur, 0.0, 1.0)
		if _skip_progress >= 1.0:
			skip_active_sequence()
			return 1.0
		return _skip_progress

	_skip_hold_elapsed = maxf(_skip_hold_elapsed - dt * SKIP_DECAY_RATE * hold_dur, 0.0)
	_skip_progress = clampf(_skip_hold_elapsed / hold_dur, 0.0, 1.0)
	return _skip_progress


func is_playing() -> bool:
	return _playing


func get_active_sequence_id() -> String:
	return _active_seq_id if _playing else ""


func get_elapsed_sec() -> float:
	return _elapsed_sec


func get_letterbox_ratio() -> float:
	return _letterbox_aspect if _playing else 0.0


func get_skip_progress() -> float:
	return _skip_progress if _playing else 0.0


func get_cinematic_camera() -> Camera3D:
	return _cinematic_camera if is_instance_valid(_cinematic_camera) else null


# ==============================================================================
# FRAME TIMELINE LOOP (PAUSES WITH BATTLELEVEL)
# ==============================================================================

func _process(delta: float) -> void:
	if not _playing:
		return

	var dt: float = maxf(delta, 0.0)
	_elapsed_sec += dt
	_evaluate_timeline(_elapsed_sec)

	if _playing and _elapsed_sec >= _duration_sec:
		_finish_active_sequence(false)


func _evaluate_timeline(elapsed: float) -> void:
	if not _playing:
		return

	_evaluate_actor_clips(elapsed)
	_evaluate_subtitles(elapsed)
	_evaluate_shots(elapsed)
	_update_weather_rain_fade(elapsed)


func _evaluate_actor_clips(elapsed: float) -> void:
	var clips_v: Variant = _active_seq.get("actor_clips", [])
	if not (clips_v is Array):
		return
	var clips: Array = clips_v as Array
	for idx in range(clips.size()):
		if _fired_actor_clips.has(idx):
			continue
		var item_v: Variant = clips[idx]
		if not (item_v is Dictionary):
			continue
		var clip_d: Dictionary = item_v as Dictionary
		var start_sec: float = float(clip_d.get("start_sec", 0.0))
		if elapsed + 0.0001 < start_sec:
			continue
		_fired_actor_clips[idx] = true
		_trigger_actor_clip(clip_d)


func _evaluate_subtitles(elapsed: float) -> void:
	var subs_v: Variant = _active_seq.get("subtitles", [])
	if not (subs_v is Array):
		return
	var subs: Array = subs_v as Array
	for idx in range(subs.size()):
		if _fired_subtitles.has(idx):
			continue
		var item_v: Variant = subs[idx]
		if not (item_v is Dictionary):
			continue
		var cue: Dictionary = item_v as Dictionary
		var start_sec: float = float(cue.get("start_sec", 0.0))
		if elapsed + 0.0001 < start_sec:
			continue
		_fired_subtitles[idx] = true
		_emit_subtitle_cue(cue)


func _evaluate_shots(elapsed: float) -> void:
	var shots_v: Variant = _active_seq.get("shots", [])
	if not (shots_v is Array):
		return
	var shots: Array = shots_v as Array
	if shots.is_empty():
		return

	var chosen_idx: int = _find_active_shot_index(shots, elapsed)
	if chosen_idx < 0 or chosen_idx >= shots.size():
		return
	var shot_v: Variant = shots[chosen_idx]
	if not (shot_v is Dictionary):
		return
	_apply_shot(shot_v as Dictionary, chosen_idx, elapsed)


func _find_active_shot_index(shots: Array, elapsed: float) -> int:
	if shots.is_empty():
		return -1
	var best_idx: int = -1
	for idx in range(shots.size()):
		var sv: Variant = shots[idx]
		if not (sv is Dictionary):
			continue
		var sd: Dictionary = sv as Dictionary
		var s0: float = float(sd.get("start_sec", 0.0))
		var s1: float = float(sd.get("end_sec", _duration_sec))
		if elapsed >= s0 and elapsed <= s1:
			return idx
		if elapsed >= s0:
			best_idx = idx
	if best_idx < 0:
		return 0
	return best_idx


func _apply_shot(shot: Dictionary, shot_index: int, elapsed: float) -> void:
	var mode: String = str(shot.get("mode", "spline")).strip_edges().to_lower()
	var start_sec: float = float(shot.get("start_sec", 0.0))
	var end_sec: float = float(shot.get("end_sec", _duration_sec))
	var span: float = maxf(end_sec - start_sec, 0.001)
	var local_t: float = clampf((elapsed - start_sec) / span, 0.0, 1.0)
	var is_new_shot: bool = (shot_index != _active_shot_index)
	_active_shot_index = shot_index

	var has_pos: bool = bool(shot.get("has_pos", false))
	var has_look: bool = bool(shot.get("has_look_at", false))
	var base_pos: Vector3 = shot.get("pos", Vector3.ZERO) as Vector3
	var base_look: Vector3 = shot.get("look_at", Vector3(0.0, 1.5, -10.0)) as Vector3
	var waypoints: Array = shot.get("waypoints", []) as Array
	var default_fov: float = CLOSEUP_CAMERA_FOV if mode == "static_prop_closeup" else DEFAULT_CAMERA_FOV
	var shot_fov: float = clampf(float(shot.get("fov", default_fov)), 32.0, 96.0)

	if mode == "fp_semi_free":
		var sample: Dictionary = _sample_waypoints(waypoints, local_t, base_pos, base_look, shot_fov)
		var sample_pos: Vector3 = sample.get("pos", base_pos) as Vector3
		var sample_look: Vector3 = sample.get("look_at", base_look) as Vector3
		var eye_world: Vector3 = _to_world_pos(sample_pos)
		var look_world: Vector3 = _to_world_pos(sample_look)
		var max_yaw: float = clampf(
			float(shot.get("max_yaw_deg", GameConstants.CINEMATIC_FP_MAX_YAW_DEG)),
			0.0,
			GameConstants.CINEMATIC_FP_MAX_YAW_DEG
		)
		var max_pitch: float = clampf(
			float(shot.get("max_pitch_deg", GameConstants.CINEMATIC_FP_MAX_PITCH_DEG)),
			0.0,
			GameConstants.CINEMATIC_FP_MAX_PITCH_DEG
		)

		if is_new_shot:
			var base_yaw: float = _player.rotation.y if is_instance_valid(_player) else 0.0
			var base_pitch: float = 0.0
			if has_look or not waypoints.is_empty():
				var delta_v: Vector3 = look_world - eye_world
				var flat_len: float = Vector2(delta_v.x, delta_v.z).length()
				if flat_len > 0.01:
					base_yaw = atan2(-delta_v.x, -delta_v.z)
				if delta_v.length_squared() > 0.001:
					base_pitch = clampf(atan2(delta_v.y, maxf(flat_len, 0.01)), deg_to_rad(-65.0), deg_to_rad(65.0))
			_fp_base_yaw_rad = base_yaw
			_fp_base_pitch_rad = base_pitch

			if is_instance_valid(_player):
				if has_pos or not waypoints.is_empty():
					var player_eye_h: float = _get_player_eye_height()
					var feet_y: float = maxf(eye_world.y - player_eye_h, _get_terrain_height(eye_world.x, eye_world.z))
					_player.global_position = Vector3(eye_world.x, feet_y, eye_world.z)
				if _player is CharacterBody3D:
					(_player as CharacterBody3D).velocity = Vector3.ZERO
				_player.rotation.y = _fp_base_yaw_rad
				var hp_v: Variant = _player.get("head_pivot")
				if hp_v is Node3D and is_instance_valid(hp_v):
					(hp_v as Node3D).rotation.x = _fp_base_pitch_rad
			_lock_player(true, max_yaw, max_pitch)
		elif waypoints.size() >= 2 and is_instance_valid(_player):
			var player_eye_h2: float = _get_player_eye_height()
			var feet_y2: float = maxf(eye_world.y - player_eye_h2, _get_terrain_height(eye_world.x, eye_world.z))
			_player.global_position = Vector3(eye_world.x, feet_y2, eye_world.z)

		# Drive dedicated cinematic camera at exact world eye height (e.g. inside truck bed below 2.85m roof)
		# while mirroring PlayerController's clamped +-30 deg yaw / +-15 deg pitch semi-free look offsets.
		var fp_cam: Camera3D = _ensure_cinematic_camera()
		if is_instance_valid(fp_cam):
			if is_instance_valid(_prev_player_camera):
				_prev_player_camera.current = false
			fp_cam.current = true
			fp_cam.fov = clampf(float(sample.get("fov", shot_fov)), 32.0, 96.0)
			var look_yaw_off: float = 0.0
			var look_pitch_off: float = 0.0
			if is_instance_valid(_player):
				var yv: Variant = _player.get("_cinematic_look_yaw_offset")
				if yv != null:
					look_yaw_off = float(yv)
				var pv: Variant = _player.get("_cinematic_look_pitch_offset")
				if pv != null:
					look_pitch_off = float(pv)
			var max_yaw_rad: float = deg_to_rad(max_yaw)
			var max_pitch_rad: float = deg_to_rad(max_pitch)
			look_yaw_off = clampf(look_yaw_off, -max_yaw_rad, max_yaw_rad)
			look_pitch_off = clampf(look_pitch_off, -max_pitch_rad, max_pitch_rad)
			var final_yaw: float = _fp_base_yaw_rad + look_yaw_off
			var final_pitch: float = clampf(_fp_base_pitch_rad + look_pitch_off, deg_to_rad(-82.0), deg_to_rad(82.0))
			fp_cam.global_transform = Transform3D(
				Basis.from_euler(Vector3(final_pitch, final_yaw, 0.0), EULER_ORDER_YXZ),
				eye_world
			)
		return

	# Dedicated cinematic camera modes: "spline", "static_prop_closeup", "over_shoulder"
	if is_new_shot:
		_lock_player(false, GameConstants.CINEMATIC_FP_MAX_YAW_DEG, GameConstants.CINEMATIC_FP_MAX_PITCH_DEG)

	var cam: Camera3D = _ensure_cinematic_camera()
	if not is_instance_valid(cam):
		return

	if is_instance_valid(_prev_player_camera):
		_prev_player_camera.current = false
	cam.current = true

	var cam_pos: Vector3 = _to_world_pos(base_pos)
	var look_target: Vector3 = _to_world_pos(base_look)
	var target_fov: float = shot_fov

	if mode == "over_shoulder" and not has_pos and waypoints.is_empty():
		var actor_id: String = str(shot.get("actor_id", "")).strip_edges()
		var actor_n: Node3D = _find_squad_actor(actor_id) as Node3D
		if is_instance_valid(actor_n):
			var back_v: Vector3 = actor_n.global_transform.basis.z.normalized()
			var right_v: Vector3 = actor_n.global_transform.basis.x.normalized()
			cam_pos = actor_n.global_position + Vector3(0.0, 1.55, 0.0) + back_v * 1.45 + right_v * 0.48
			if not has_look:
				look_target = actor_n.global_position + Vector3(0.0, 1.15, 0.0) - back_v * 3.0
	elif not waypoints.is_empty():
		var sampled: Dictionary = _sample_waypoints(waypoints, local_t, base_pos, base_look, target_fov)
		cam_pos = _to_world_pos(sampled.get("pos", base_pos) as Vector3)
		look_target = _to_world_pos(sampled.get("look_at", base_look) as Vector3)
		target_fov = clampf(float(sampled.get("fov", target_fov)), 32.0, 96.0)
	elif bool(shot.get("has_pos_end", false)):
		var smooth_t: float = local_t * local_t * (3.0 - 2.0 * local_t)
		var end_pos: Vector3 = _to_world_pos(shot.get("pos_end", base_pos) as Vector3)
		cam_pos = cam_pos.lerp(end_pos, smooth_t)
		if bool(shot.get("has_look_at_end", false)):
			var end_look: Vector3 = _to_world_pos(shot.get("look_at_end", base_look) as Vector3)
			look_target = look_target.lerp(end_look, smooth_t)

	cam.fov = target_fov
	_orient_camera(cam, cam_pos, look_target)


# ==============================================================================
# SEQUENCE COMPLETION & STATE RESTORATION
# ==============================================================================

func _finish_active_sequence(skipped: bool) -> void:
	if not _playing:
		return

	var finished_id: String = _active_seq_id
	var seq_copy: Dictionary = _active_seq
	var fade_sec: float = 0.20 if skipped else _fade_music_on_end_sec

	_playing = false
	_active_key = ""
	_active_seq = {}
	_active_seq_id = ""
	_letterbox_aspect = 0.0
	_active_shot_index = -1
	_fp_base_yaw_rad = 0.0
	_fp_base_pitch_rad = 0.0
	_skip_hold_elapsed = 0.0
	_skip_progress = 0.0

	# ALWAYS silence cutscene music before returning to gameplay (Pure MilSim Zero-Battle-Music!)
	_set_cinematic_music(false, fade_sec, "")
	_music_active = false

	# Ensure dawn transition & target rain ratio settle cleanly on completion/skip
	var dawn_sec: float = maxf(float(seq_copy.get("dawn_transition_sec", 0.0)), 0.0)
	if dawn_sec > 0.0 and not _dawn_triggered:
		_trigger_dawn_transition(dawn_sec)
	if _rain_fade_active:
		var lb_end: Node = _resolve_level_builder()
		if is_instance_valid(lb_end) and lb_end.has_method("set_weather_intensity"):
			lb_end.call("set_weather_intensity", _rain_target_ratio)
			_rain_modified = true
		_rain_fade_active = false

	# Release scripted squad actors
	_release_active_actors()

	# Free dedicated cinematic camera & interior lantern cleanly, then restore PlayerController's camera
	_free_cinematic_camera()
	_free_interior_light()
	_restore_player_camera()

	# Snap player cleanly to configured landing pose (e.g. Sector 1 southern trench)
	if is_instance_valid(_player):
		if bool(seq_copy.get("has_end_player_pos", false)):
			var end_raw: Vector3 = seq_copy.get("end_player_pos", _player.global_position) as Vector3
			var end_world: Vector3 = _to_world_pos(end_raw)
			if absf(end_raw.y) < 0.05 and is_instance_valid(_resolve_level_builder()):
				end_world.y += 0.08
			_player.global_position = end_world
			if _player is CharacterBody3D:
				(_player as CharacterBody3D).velocity = Vector3.ZERO
		if bool(seq_copy.get("has_end_player_yaw", false)):
			_player.rotation = Vector3(0.0, deg_to_rad(float(seq_copy.get("end_player_yaw_deg", 0.0))), 0.0)
			var hp_v: Variant = _player.get("head_pivot")
			if hp_v is Node3D and is_instance_valid(hp_v):
				(hp_v as Node3D).rotation = Vector3.ZERO

	# Immediately restore combat control
	_release_player_lock()

	var eb: Node = _eb()
	if eb != null and eb.has_signal("cinematic_finished"):
		eb.emit_signal("cinematic_finished", finished_id, skipped)


# ==============================================================================
# SQUAD ACTORS, SUBTITLES, AUDIO & ENVIRONMENT HOOKS
# ==============================================================================

func _trigger_actor_clip(clip_d: Dictionary) -> void:
	var actor_id: String = str(clip_d.get("actor_id", "")).strip_edges()
	var clip_name: String = str(clip_d.get("clip", "")).strip_edges()
	if actor_id.is_empty() or clip_name.is_empty():
		return

	var actor: Node = _find_squad_actor(actor_id)
	if not is_instance_valid(actor):
		return

	if not _active_actors.has(actor):
		_active_actors.append(actor)

	var pos: Vector3 = clip_d.get("pos", Vector3.ZERO) as Vector3
	var has_pos: bool = bool(clip_d.get("has_pos", false))
	var yaw_deg: float = float(clip_d.get("yaw_deg", 0.0))
	var has_yaw: bool = bool(clip_d.get("has_yaw", false))

	if has_pos:
		var raw_actor_y: float = pos.y
		pos = _to_world_pos(pos)
		if absf(raw_actor_y) < 0.05 and is_instance_valid(_resolve_level_builder()):
			pos.y += 0.06
	elif actor is Node3D:
		pos = (actor as Node3D).global_position
	if not has_yaw and actor is Node3D:
		yaw_deg = rad_to_deg((actor as Node3D).rotation.y)

	if actor.has_method("enter_cinematic_act"):
		_invoke_enter_cinematic_act(actor, clip_name, pos, yaw_deg)
	else:
		if actor is Node3D:
			var a3d: Node3D = actor as Node3D
			if has_pos:
				a3d.global_position = pos
			if has_yaw:
				a3d.rotation.y = deg_to_rad(yaw_deg)
		var rig_v: Variant = actor.get("rig_animator")
		if rig_v is Node and is_instance_valid(rig_v) and (rig_v as Node).has_method("play_state"):
			(rig_v as Node).call("play_state", clip_name, 0.12, true)


func _invoke_enter_cinematic_act(actor: Node, clip_name: String, pos: Vector3, yaw_deg: float) -> void:
	var sig: Array = _get_method_arg_specs(actor, "enter_cinematic_act")
	var argc: int = sig.size()
	if argc <= 0:
		actor.call("enter_cinematic_act")
		return
	if argc == 1:
		actor.call("enter_cinematic_act", clip_name)
		return

	var arg0: Dictionary = sig[0] as Dictionary
	var arg0_type: int = int(arg0.get("type", TYPE_NIL))
	var arg0_name: String = str(arg0.get("name", "")).to_lower()
	var pos_first: bool = (arg0_type == TYPE_VECTOR3) or arg0_name.contains("pos")

	if argc == 2:
		if pos_first:
			actor.call("enter_cinematic_act", pos, clip_name)
		else:
			actor.call("enter_cinematic_act", clip_name, pos)
		return

	var yaw_arg_idx: int = 1 if pos_first else 2
	var yaw_spec: Dictionary = sig[yaw_arg_idx] as Dictionary
	var yaw_name: String = str(yaw_spec.get("name", "")).to_lower()
	var yaw_val: float = deg_to_rad(yaw_deg) if yaw_name.contains("rad") else yaw_deg

	if pos_first:
		actor.call("enter_cinematic_act", pos, yaw_val, clip_name)
	else:
		actor.call("enter_cinematic_act", clip_name, pos, yaw_val)


func _release_active_actors() -> void:
	for actor in _active_actors:
		if is_instance_valid(actor) and actor.has_method("exit_cinematic_act"):
			actor.call("exit_cinematic_act")
	_active_actors.clear()


func _find_squad_actor(actor_id: String) -> Node:
	var target: String = actor_id.strip_edges().to_lower()
	if target.is_empty():
		return null
	var target_norm: String = target.replace("-", "_")

	var candidates: Array = []
	for ref in _squad_refs:
		if ref is Node and is_instance_valid(ref):
			candidates.append(ref)

	if is_inside_tree():
		var tree: SceneTree = get_tree()
		if tree != null:
			for sn in tree.get_nodes_in_group("squad"):
				if is_instance_valid(sn) and not candidates.has(sn):
					candidates.append(sn)

	for cand in candidates:
		var node: Node = cand as Node
		var mid: String = str(node.get("member_id")).strip_edges().to_lower() if node.get("member_id") != null else ""
		var cs: String = str(node.get("callsign")).strip_edges().to_lower() if node.get("callsign") != null else ""
		var nm: String = node.name.strip_edges().to_lower()
		if mid == target or cs == target or nm == target:
			return node
		if mid.replace("-", "_") == target_norm or cs.replace("-", "_") == target_norm or nm.replace("-", "_") == target_norm:
			return node
	return null


func _emit_subtitle_cue(cue: Dictionary) -> void:
	var text: String = str(cue.get("text", "")).strip_edges()
	if text.is_empty():
		return

	var callsign: String = str(cue.get("callsign", "HUNG-30")).strip_edges()
	if callsign.is_empty():
		callsign = "HUNG-30"

	var speaker: String = str(cue.get("speaker", "")).strip_edges()
	if speaker.is_empty():
		speaker = _speaker_for_callsign(callsign)

	var color_hex: String = str(cue.get("color_hex", "")).strip_edges()
	if color_hex.is_empty():
		color_hex = _color_for_callsign(callsign)

	var duration: float = maxf(float(cue.get("duration_sec", cue.get("duration", 4.0))), 0.5)

	var eb: Node = _eb()
	if eb != null and eb.has_signal("cinematic_subtitle_shown"):
		eb.emit_signal("cinematic_subtitle_shown", callsign, speaker, text, color_hex, duration)

	var au: Node = _audio()
	if au == null:
		return

	var sfx_key: String = str(cue.get("sfx_key", "")).strip_edges()
	if not sfx_key.is_empty() and au.has_method("play_cinematic_sfx"):
		au.call("play_cinematic_sfx", sfx_key)

	# Zero-TTS PRC-25 military PTT squelch/carrier cue
	if bool(cue.get("ptt", false)):
		if au.has_method("play_radio_vo"):
			au.call("play_radio_vo", "", callsign)
		elif au.has_method("play_radio_beep"):
			au.call("play_radio_beep")


func _set_cinematic_music(active: bool, fade_sec: float, music_cue: String) -> void:
	var au: Node = _audio()
	if au == null or not au.has_method("set_cinematic_music_active"):
		return
	var sig: Array = _get_method_arg_specs(au, "set_cinematic_music_active")
	var argc: int = sig.size()
	if argc <= 1:
		au.call("set_cinematic_music_active", active)
		return
	var arg1: Dictionary = sig[1] as Dictionary
	var arg1_type: int = int(arg1.get("type", TYPE_NIL))
	var arg1_name: String = str(arg1.get("name", "")).to_lower()
	if argc == 2:
		if arg1_type == TYPE_STRING or arg1_name.contains("cue"):
			au.call("set_cinematic_music_active", active, music_cue if active else "")
		else:
			au.call("set_cinematic_music_active", active, maxf(fade_sec, 0.0))
		return
	# 3+ args: check whether 2nd arg is fade_sec or cue
	if arg1_type == TYPE_STRING or arg1_name.contains("cue"):
		au.call("set_cinematic_music_active", active, music_cue if active else "", maxf(fade_sec, 0.0))
	else:
		au.call("set_cinematic_music_active", active, maxf(fade_sec, 0.0), music_cue if active else "")


func _trigger_dawn_transition(duration_sec: float) -> void:
	var env: Node = _resolve_env_lighting()
	if is_instance_valid(env) and env.has_method("begin_dawn_transition"):
		env.call("begin_dawn_transition", maxf(duration_sec, 0.5))
		_dawn_triggered = true


func _update_weather_rain_fade(elapsed: float) -> void:
	if not _rain_fade_active:
		return
	var lb: Node = _resolve_level_builder()
	if not is_instance_valid(lb) or not lb.has_method("set_weather_intensity"):
		return
	var progress: float = clampf(elapsed / maxf(_rain_fade_duration_sec, 0.1), 0.0, 1.0)
	if elapsed > 0.0:
		var env: Node = _resolve_env_lighting()
		if is_instance_valid(env) and env.has_method("get_dawn_transition_progress"):
			progress = maxf(progress, clampf(float(env.call("get_dawn_transition_progress")), 0.0, 1.0))
	var ratio: float = lerpf(1.0, _rain_target_ratio, progress)
	lb.call("set_weather_intensity", ratio)
	_rain_modified = true


func _resolve_env_lighting() -> Node:
	if is_instance_valid(_env_lighting):
		return _env_lighting
	if is_inside_tree():
		var tree: SceneTree = get_tree()
		if tree != null:
			for n in tree.get_nodes_in_group("environment_lighting"):
				if is_instance_valid(n):
					_env_lighting = n
					return _env_lighting
			if is_instance_valid(_world_root):
				var in_world: Node = _world_root.find_child("EnvironmentLighting", true, false)
				if is_instance_valid(in_world):
					_env_lighting = in_world
					return _env_lighting
			if tree.root != null:
				var in_root: Node = tree.root.find_child("EnvironmentLighting", true, false)
				if is_instance_valid(in_root):
					_env_lighting = in_root
					return _env_lighting
	return null


func _resolve_level_builder() -> Node:
	if is_instance_valid(_cached_lb):
		return _cached_lb
	if is_inside_tree():
		var tree: SceneTree = get_tree()
		if tree != null:
			for n in tree.get_nodes_in_group("level_builder"):
				if is_instance_valid(n):
					_cached_lb = n
					return _cached_lb
			if is_instance_valid(_world_root):
				var in_world: Node = _world_root.find_child("LevelBuilder", true, false)
				if is_instance_valid(in_world):
					_cached_lb = in_world
					return _cached_lb
			if tree.root != null:
				var in_root: Node = tree.root.find_child("LevelBuilder", true, false)
				if is_instance_valid(in_root):
					_cached_lb = in_root
					return _cached_lb
	return null


func _get_terrain_height(x: float, z: float) -> float:
	var lb: Node = _resolve_level_builder()
	if not is_instance_valid(lb):
		return 0.0
	if lb.has_method("get_terrain_height"):
		return float(lb.call("get_terrain_height", x, z))
	if lb.has_method("get_ground_height"):
		return float(lb.call("get_ground_height", x, z))
	return 0.0


func _to_world_pos(raw_pos: Vector3) -> Vector3:
	return Vector3(raw_pos.x, _get_terrain_height(raw_pos.x, raw_pos.z) + raw_pos.y, raw_pos.z)


func _get_player_eye_height() -> float:
	if is_instance_valid(_player):
		var hp_v: Variant = _player.get("head_pivot")
		if hp_v is Node3D and is_instance_valid(hp_v):
			var local_y: float = (hp_v as Node3D).position.y
			if local_y > 0.2:
				return local_y
	return 1.62


# ==============================================================================
# CAMERA & PLAYER LOCK HELPERS
# ==============================================================================

func _resolve_player_camera() -> Camera3D:
	if not is_instance_valid(_player):
		return null
	if _player.has_method("get_camera"):
		var cam_v: Variant = _player.call("get_camera")
		if cam_v is Camera3D and is_instance_valid(cam_v):
			return cam_v as Camera3D
	var direct_v: Variant = _player.get("camera")
	if direct_v is Camera3D and is_instance_valid(direct_v):
		return direct_v as Camera3D
	return _player.find_child("Camera3D", true, false) as Camera3D


func _ensure_cinematic_camera() -> Camera3D:
	if is_instance_valid(_cinematic_camera):
		return _cinematic_camera
	_cinematic_camera = Camera3D.new()
	_cinematic_camera.name = "CinematicCamera3D"
	_cinematic_camera.fov = DEFAULT_CAMERA_FOV
	_cinematic_camera.near = 0.05
	_cinematic_camera.far = 650.0
	if is_instance_valid(_world_root) and _world_root.is_inside_tree():
		_world_root.add_child(_cinematic_camera)
	elif is_inside_tree():
		add_child(_cinematic_camera)
	elif is_instance_valid(_world_root):
		_world_root.add_child(_cinematic_camera)
	else:
		add_child(_cinematic_camera)
	return _cinematic_camera


func _deactivate_cinematic_camera() -> void:
	if is_instance_valid(_cinematic_camera):
		_cinematic_camera.current = false


func _free_cinematic_camera() -> void:
	if is_instance_valid(_cinematic_camera):
		_cinematic_camera.current = false
		if _cinematic_camera.is_inside_tree():
			_cinematic_camera.queue_free()
		else:
			_cinematic_camera.free()
	_cinematic_camera = null


func _spawn_interior_light(cfg: Dictionary) -> void:
	_free_interior_light()
	var lantern: OmniLight3D = OmniLight3D.new()
	lantern.name = "CinematicInteriorLantern"
	lantern.shadow_enabled = false
	lantern.light_color = _parse_color(cfg.get("color", cfg.get("color_hex", Color(1.0, 0.72, 0.42))), Color(1.0, 0.72, 0.42))
	lantern.light_energy = clampf(float(cfg.get("energy", 0.55)), 0.0, 4.0)
	lantern.omni_range = clampf(float(cfg.get("range", cfg.get("radius", 4.8))), 0.5, 16.0)
	lantern.omni_attenuation = clampf(float(cfg.get("attenuation", 1.25)), 0.25, 4.0)
	if is_instance_valid(_world_root) and _world_root.is_inside_tree():
		_world_root.add_child(lantern)
	elif is_inside_tree():
		add_child(lantern)
	elif is_instance_valid(_world_root):
		_world_root.add_child(lantern)
	else:
		add_child(lantern)
	var world_pos: Vector3 = _to_world_pos(_arr_to_vec3(cfg.get("pos", Vector3.ZERO), Vector3.ZERO))
	lantern.global_position = world_pos
	_interior_light = lantern


func _free_interior_light() -> void:
	if is_instance_valid(_interior_light):
		if _interior_light.is_inside_tree():
			_interior_light.queue_free()
		else:
			_interior_light.free()
	_interior_light = null


func _parse_color(raw: Variant, fallback: Color) -> Color:
	if raw is Color:
		return raw as Color
	if raw is String:
		var s: String = (raw as String).strip_edges()
		if not s.is_empty():
			return Color.from_string(s, fallback)
	if raw is Array:
		var a: Array = raw as Array
		if a.size() >= 3:
			return Color(float(a[0]), float(a[1]), float(a[2]), float(a[3]) if a.size() >= 4 else 1.0)
	return fallback


func _restore_player_camera() -> void:
	var p_cam: Camera3D = _prev_player_camera if is_instance_valid(_prev_player_camera) else _resolve_player_camera()
	if is_instance_valid(p_cam):
		p_cam.current = true


func _lock_player(allow_semi_free: bool, max_yaw_deg: float, max_pitch_deg: float) -> void:
	if not is_instance_valid(_player):
		return
	if _player.has_method("set_cinematic_lock"):
		_player.call("set_cinematic_lock", true, allow_semi_free, max_yaw_deg, max_pitch_deg)


func _release_player_lock() -> void:
	if not is_instance_valid(_player):
		return
	if _player.has_method("set_cinematic_lock"):
		_player.call("set_cinematic_lock", false, false, GameConstants.CINEMATIC_FP_MAX_YAW_DEG, GameConstants.CINEMATIC_FP_MAX_PITCH_DEG)


func _orient_player_toward(look_target: Vector3) -> void:
	if not is_instance_valid(_player):
		return
	var eye_pos: Vector3 = _player.global_position + Vector3(0.0, 1.62, 0.0)
	var hp_v: Variant = _player.get("head_pivot")
	var hp: Node3D = hp_v as Node3D if hp_v is Node3D and is_instance_valid(hp_v) else null
	if hp != null and hp.is_inside_tree():
		eye_pos = hp.global_position
	var delta_v: Vector3 = look_target - eye_pos
	var flat_len: float = Vector2(delta_v.x, delta_v.z).length()
	if flat_len > 0.01:
		_player.rotation.y = atan2(-delta_v.x, -delta_v.z)
	if hp != null and delta_v.length_squared() > 0.001:
		var pitch: float = clampf(atan2(delta_v.y, maxf(flat_len, 0.01)), deg_to_rad(-65.0), deg_to_rad(65.0))
		hp.rotation.x = pitch


func _orient_camera(cam: Camera3D, cam_pos: Vector3, look_target: Vector3) -> void:
	cam.global_position = cam_pos
	var to_t: Vector3 = look_target - cam_pos
	if to_t.length_squared() < 0.0001:
		return
	var dir_n: Vector3 = to_t.normalized()
	var up_ref: Vector3 = Vector3.UP if absf(dir_n.dot(Vector3.UP)) < 0.985 else Vector3.RIGHT
	cam.global_transform = Transform3D(Basis.looking_at(dir_n, up_ref), cam_pos)


# ==============================================================================
# PARSING & SPLINE INTERPOLATION HELPERS
# ==============================================================================

func _find_sequence_key(seq_key: String) -> String:
	var clean: String = seq_key.strip_edges()
	if clean.is_empty():
		return ""
	if _sequences.has(clean):
		return clean
	var lower: String = clean.to_lower()
	for k in _sequences.keys():
		var ks: String = str(k)
		if ks.to_lower() == lower:
			return ks
		var sd: Dictionary = _sequences[k] as Dictionary
		var sid: String = str(sd.get("id", "")).strip_edges()
		if sid == clean or sid.to_lower() == lower:
			return ks
	return ""


func _parse_sequence(raw: Dictionary, fallback_key: String) -> Dictionary:
	var seq_id: String = str(raw.get("id", fallback_key)).strip_edges()
	if seq_id.is_empty():
		seq_id = fallback_key

	var shots: Array[Dictionary] = []
	var max_shot_end: float = 0.0
	var raw_shots: Variant = raw.get("shots", [])
	if raw_shots is Array:
		for item in (raw_shots as Array):
			if not (item is Dictionary):
				continue
			var sd: Dictionary = _parse_shot(item as Dictionary)
			shots.append(sd)
			max_shot_end = maxf(max_shot_end, float(sd.get("end_sec", 0.0)))
	shots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.get("start_sec", 0.0)) < float(b.get("start_sec", 0.0)))

	var subtitles: Array[Dictionary] = []
	var max_sub_end: float = 0.0
	var raw_subs: Variant = raw.get("subtitles", [])
	if raw_subs is Array:
		for item in (raw_subs as Array):
			if not (item is Dictionary):
				continue
			var sub_d: Dictionary = (item as Dictionary).duplicate(true)
			var s_start: float = maxf(float(sub_d.get("start_sec", 0.0)), 0.0)
			var s_dur: float = maxf(float(sub_d.get("duration_sec", sub_d.get("duration", 4.0))), 0.5)
			sub_d["start_sec"] = s_start
			sub_d["duration_sec"] = s_dur
			subtitles.append(sub_d)
			max_sub_end = maxf(max_sub_end, s_start + s_dur)
	subtitles.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.get("start_sec", 0.0)) < float(b.get("start_sec", 0.0)))

	var actor_clips: Array[Dictionary] = []
	var raw_clips: Variant = raw.get("actor_clips", [])
	if raw_clips is Array:
		for item in (raw_clips as Array):
			if not (item is Dictionary):
				continue
			var cd: Dictionary = item as Dictionary
			actor_clips.append({
				"actor_id": str(cd.get("actor_id", "")).strip_edges(),
				"clip": str(cd.get("clip", "")).strip_edges(),
				"start_sec": maxf(float(cd.get("start_sec", 0.0)), 0.0),
				"has_pos": cd.has("pos"),
				"pos": _arr_to_vec3(cd.get("pos", Vector3.ZERO), Vector3.ZERO),
				"has_yaw": cd.has("yaw_deg") or cd.has("yaw"),
				"yaw_deg": float(cd.get("yaw_deg", rad_to_deg(float(cd.get("yaw", 0.0))))),
			})
	actor_clips.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.get("start_sec", 0.0)) < float(b.get("start_sec", 0.0)))

	var dur: float = float(raw.get("duration_sec", 0.0))
	if dur <= 0.0:
		dur = maxf(maxf(max_shot_end, max_sub_end), 4.0)

	var has_end_pos: bool = raw.has("end_player_pos")
	var has_end_yaw: bool = raw.has("end_player_yaw_deg") or raw.has("end_player_yaw")

	var raw_il: Variant = raw.get("interior_light", {})
	var interior_light: Dictionary = (raw_il as Dictionary).duplicate(true) if raw_il is Dictionary else {}
	var raw_dawn_v: Variant = raw.get("dawn_transition", {})
	var dawn_dict: Dictionary = (raw_dawn_v as Dictionary).duplicate(true) if raw_dawn_v is Dictionary else {}
	var dawn_sec: float = maxf(float(raw.get("dawn_transition_sec", dawn_dict.get("duration_sec", 0.0))), 0.0)
	var has_rain_target: bool = raw.has("target_rain_ratio") or dawn_dict.has("target_rain_ratio")
	var target_rain_ratio: float = clampf(
		float(raw.get("target_rain_ratio", dawn_dict.get("target_rain_ratio", 1.0))),
		0.05,
		1.0
	)

	return {
		"id": seq_id,
		"tier": int(raw.get("tier", 1)),
		"duration_sec": dur,
		"letterbox_aspect": maxf(float(raw.get("letterbox_aspect", DEFAULT_LETTERBOX_ASPECT)), 0.0),
		"skippable": bool(raw.get("skippable", true)),
		"hold_skip_sec": maxf(float(raw.get("hold_skip_sec", DEFAULT_HOLD_SKIP_SEC)), 0.1),
		"music_cue": str(raw.get("music_cue", "")).strip_edges(),
		"fade_music_on_end_sec": maxf(float(raw.get("fade_music_on_end_sec", DEFAULT_MUSIC_FADE_SEC)), 0.0),
		"dawn_transition_sec": dawn_sec,
		"has_rain_target": has_rain_target,
		"target_rain_ratio": target_rain_ratio,
		"interior_light": interior_light,
		"has_end_player_pos": has_end_pos,
		"end_player_pos": _arr_to_vec3(raw.get("end_player_pos", Vector3.ZERO), Vector3.ZERO),
		"has_end_player_yaw": has_end_yaw,
		"end_player_yaw_deg": float(raw.get("end_player_yaw_deg", rad_to_deg(float(raw.get("end_player_yaw", 0.0))))),
		"shots": shots,
		"subtitles": subtitles,
		"actor_clips": actor_clips,
	}


func _parse_shot(raw: Dictionary) -> Dictionary:
	var mode: String = str(raw.get("mode", "spline")).strip_edges().to_lower()
	if mode.is_empty():
		mode = "spline"
	var s0: float = maxf(float(raw.get("start_sec", 0.0)), 0.0)
	var s1: float = maxf(float(raw.get("end_sec", s0 + 4.0)), s0 + 0.05)
	var default_fov: float = CLOSEUP_CAMERA_FOV if mode == "static_prop_closeup" else DEFAULT_CAMERA_FOV
	var wps: Array = []
	var raw_wps: Variant = raw.get("waypoints", [])
	if raw_wps is Array:
		wps = (raw_wps as Array).duplicate(true)

	return {
		"start_sec": s0,
		"end_sec": s1,
		"mode": mode,
		"actor_id": str(raw.get("actor_id", "")).strip_edges(),
		"has_pos": raw.has("pos"),
		"pos": _arr_to_vec3(raw.get("pos", Vector3.ZERO), Vector3.ZERO),
		"has_pos_end": raw.has("pos_end"),
		"pos_end": _arr_to_vec3(raw.get("pos_end", Vector3.ZERO), Vector3.ZERO),
		"has_look_at": raw.has("look_at"),
		"look_at": _arr_to_vec3(raw.get("look_at", Vector3(0.0, 1.5, -10.0)), Vector3(0.0, 1.5, -10.0)),
		"has_look_at_end": raw.has("look_at_end"),
		"look_at_end": _arr_to_vec3(raw.get("look_at_end", Vector3(0.0, 1.5, -10.0)), Vector3(0.0, 1.5, -10.0)),
		"waypoints": wps,
		"max_yaw_deg": clampf(float(raw.get("max_yaw_deg", GameConstants.CINEMATIC_FP_MAX_YAW_DEG)), 0.0, GameConstants.CINEMATIC_FP_MAX_YAW_DEG),
		"max_pitch_deg": clampf(float(raw.get("max_pitch_deg", GameConstants.CINEMATIC_FP_MAX_PITCH_DEG)), 0.0, GameConstants.CINEMATIC_FP_MAX_PITCH_DEG),
		"has_fov": raw.has("fov"),
		"fov": clampf(float(raw.get("fov", default_fov)), 32.0, 96.0),
	}


func _sample_waypoints(
	waypoints: Array,
	t: float,
	fallback_pos: Vector3,
	fallback_look: Vector3,
	fallback_fov: float
) -> Dictionary:
	var positions: Array[Vector3] = []
	var looks: Array[Vector3] = []
	var has_custom_looks: bool = false
	var fovs: Array[float] = []

	for wp in waypoints:
		if wp is Vector3:
			positions.append(wp as Vector3)
			looks.append(fallback_look)
			fovs.append(fallback_fov)
		elif wp is Array and (wp as Array).size() >= 3:
			positions.append(_arr_to_vec3(wp, fallback_pos))
			looks.append(fallback_look)
			fovs.append(fallback_fov)
		elif wp is Dictionary:
			var wd: Dictionary = wp as Dictionary
			positions.append(_arr_to_vec3(wd.get("pos", fallback_pos), fallback_pos))
			if wd.has("look_at"):
				has_custom_looks = true
				looks.append(_arr_to_vec3(wd.get("look_at", fallback_look), fallback_look))
			else:
				looks.append(fallback_look)
			fovs.append(clampf(float(wd.get("fov", fallback_fov)), 32.0, 96.0))

	var n: int = positions.size()
	if n == 0:
		return {"pos": fallback_pos, "look_at": fallback_look, "fov": fallback_fov}
	if n == 1:
		return {"pos": positions[0], "look_at": looks[0] if has_custom_looks else fallback_look, "fov": fovs[0]}

	var clamped_t: float = clampf(t, 0.0, 1.0)
	var seg_f: float = clamped_t * float(n - 1)
	var idx: int = mini(int(floor(seg_f)), n - 2)
	var u: float = clampf(seg_f - float(idx), 0.0, 1.0)
	var smooth_u: float = u * u * (3.0 - 2.0 * u)

	var out_pos: Vector3 = Vector3.ZERO
	if n >= 3:
		var p0: Vector3 = positions[maxi(idx - 1, 0)]
		var p1: Vector3 = positions[idx]
		var p2: Vector3 = positions[idx + 1]
		var p3: Vector3 = positions[mini(idx + 2, n - 1)]
		out_pos = _catmull_rom(p0, p1, p2, p3, u)
	else:
		out_pos = positions[0].lerp(positions[1], smooth_u)

	var out_look: Vector3 = fallback_look
	if has_custom_looks:
		out_look = looks[idx].lerp(looks[idx + 1], smooth_u)

	var out_fov: float = lerpf(fovs[idx], fovs[idx + 1], smooth_u)
	return {"pos": out_pos, "look_at": out_look, "fov": out_fov}


func _catmull_rom(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2: float = t * t
	var t3: float = t2 * t
	return 0.5 * (
		(2.0 * p1)
		+ (-p0 + p2) * t
		+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
	)


func _get_method_arg_specs(target: Object, method_name: String) -> Array:
	if target == null or not is_instance_valid(target):
		return []
	var cache_key: String = "%d:%s" % [target.get_instance_id(), method_name]
	if _method_sig_cache.has(cache_key):
		return _method_sig_cache[cache_key] as Array
	var specs: Array = []
	for m in target.get_method_list():
		if str(m.get("name", "")) == method_name:
			var args_v: Variant = m.get("args", [])
			if args_v is Array:
				specs = args_v as Array
			break
	_method_sig_cache[cache_key] = specs
	return specs


func _speaker_for_callsign(callsign: String) -> String:
	var norm: String = _normalize_callsign_key(callsign)
	match norm:
		"HUNG-30":
			return "Trung sĩ Lê Văn Hùng"
		"NAM-32":
			return "Binh nhất Nguyễn Hoàng Nam"
		"DUNG-33":
			return "Binh nhất Phạm Đức Dũng"
		"QUAN-31":
			return "Binh nhất Trần Minh Quân"
		"TRUC_BAN":
			return "Trực ban Trung đoàn"
		"XA_MAT":
			return "Chiến sĩ Đồn Xa Mát"
		_:
			return callsign


func _color_for_callsign(callsign: String) -> String:
	var norm: String = _normalize_callsign_key(callsign)
	if GameConstants.SUBTITLE_SPEAKER_COLORS.has(norm):
		return str(GameConstants.SUBTITLE_SPEAKER_COLORS[norm])
	return "#E8E4D8"


func _normalize_callsign_key(raw: String) -> String:
	var s: String = raw.strip_edges().to_upper()
	if s.contains("TRỰC BAN") or s.contains("TRUC BAN") or s == "TRUC_BAN":
		return "TRUC_BAN"
	if s.contains("XA MÁT") or s.contains("XA MAT") or s == "XA_MAT":
		return "XA_MAT"
	if s.contains("HUNG"):
		return "HUNG-30"
	if s.contains("NAM"):
		return "NAM-32"
	if s.contains("DUNG"):
		return "DUNG-33"
	if s.contains("QUAN"):
		return "QUAN-31"
	return s


func _arr_to_vec3(raw: Variant, fallback: Vector3) -> Vector3:
	if raw is Vector3:
		return raw as Vector3
	if raw is Array:
		var a: Array = raw as Array
		if a.size() >= 3:
			return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return fallback
