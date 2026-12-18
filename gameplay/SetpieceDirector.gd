class_name SetpieceDirector
extends Node

# Reusable Data-Driven Narrative & Cinematic Setpiece Director (TN-393 / v3.9.0)
# Parses optional chapter JSON `setpieces[]` array so current and future Stage B
# historical campaign chapters run scripted banners, radio, camera shake, smoke curtains,
# artillery barrages, and named checkpoints without custom per-chapter GDScript.

const POLL_INTERVAL: float = 0.20
const DEFAULT_ZONE_RADIUS: float = 8.0
const DEFAULT_SAFE_BARRAGE_DIST: float = 16.0
const MAX_BARRAGE_SHELLS: int = 8

var _chapter_data: Dictionary = {}
var _player: Node3D = null
var _ballistics: Node = null
var _mission_director: Node = null

var _setpieces: Array[Dictionary] = []
var _triggered_ids: Array[String] = []
var _pending_actions: Array[Dictionary] = []

var _configured: bool = false
var _poll_timer: float = 0.0
var _cached_eb: Node = null
var _cached_audio: Node = null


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
	# Inherit BattleLevel's PROCESS_MODE_PAUSABLE so timed setpiece timelines pause cleanly
	process_mode = Node.PROCESS_MODE_INHERIT
	if not is_in_group("setpiece_director"):
		add_to_group("setpiece_director")


func _exit_tree() -> void:
	reset()
	_cached_eb = null
	_cached_audio = null


# ==============================================================================
# PUBLIC API
# ==============================================================================

func configure(
	chapter_data: Dictionary,
	player_ref: Node3D,
	ballistics_ref: Node,
	mission_dir_ref: Node
) -> void:
	reset()

	_chapter_data = chapter_data.duplicate(true)
	_player = player_ref
	_ballistics = ballistics_ref
	_mission_director = mission_dir_ref

	var raw_list: Variant = _chapter_data.get("setpieces", [])
	if raw_list is Array:
		var arr: Array = raw_list as Array
		for idx in range(arr.size()):
			var item: Variant = arr[idx]
			if not (item is Dictionary):
				continue
			var parsed: Dictionary = _parse_setpiece_entry(item as Dictionary, idx)
			if not parsed.is_empty():
				_setpieces.append(parsed)

	_configured = true
	_poll_timer = 0.0


func reset() -> void:
	_configured = false
	_poll_timer = 0.0
	_setpieces.clear()
	_triggered_ids.clear()
	_pending_actions.clear()
	_chapter_data.clear()
	_player = null
	_ballistics = null
	_mission_director = null


func evaluate_event(trigger_type: String, trigger_value: String = "") -> int:
	if not _configured or _setpieces.is_empty():
		return 0

	var norm_type: String = trigger_type.strip_edges().to_lower()
	var norm_val: String = trigger_value.strip_edges()
	if norm_type.is_empty():
		return 0

	var triggered_count: int = 0
	for sp in _setpieces:
		if not _can_trigger(sp):
			continue
		if str(sp.get("trigger_type", "")) != norm_type:
			continue
		if not _matches_event_trigger(sp, norm_type, norm_val):
			continue
		_trigger_setpiece(sp)
		triggered_count += 1
		if not _configured:
			break

	return triggered_count


func get_triggered_ids() -> Array[String]:
	var out: Array[String] = []
	for sid in _triggered_ids:
		out.append(sid)
	return out


func restore_triggered_ids(ids: Array) -> void:
	_triggered_ids.clear()
	for item in ids:
		var sid: String = str(item).strip_edges()
		if not sid.is_empty() and not _triggered_ids.has(sid):
			_triggered_ids.append(sid)


func get_setpiece_count() -> int:
	return _setpieces.size()


func has_triggered(setpiece_id: String) -> bool:
	return _triggered_ids.has(setpiece_id.strip_edges())


func get_pending_action_count() -> int:
	return _pending_actions.size()


# ==============================================================================
# TIMELINE & POLLING LOOP (PAUSABLE WITH BATTLELEVEL)
# ==============================================================================

func _process(delta: float) -> void:
	if not _configured:
		return

	_step_pending_actions(delta)
	if not _configured:
		return

	for sp in _setpieces:
		var cd: float = float(sp.get("cooldown_remaining", 0.0))
		if cd > 0.0:
			sp["cooldown_remaining"] = maxf(cd - delta, 0.0)

	_poll_timer -= delta
	if _poll_timer <= 0.0:
		_poll_timer = POLL_INTERVAL
		_poll_dynamic_triggers()


func _step_pending_actions(delta: float) -> void:
	if _pending_actions.is_empty():
		return

	var due: Array[Dictionary] = []
	var keep: Array[Dictionary] = []
	for entry in _pending_actions:
		var rem: float = float(entry.get("remaining", 0.0)) - delta
		if rem <= 0.0:
			due.append(entry)
		else:
			entry["remaining"] = rem
			keep.append(entry)

	_pending_actions = keep

	for entry in due:
		if not _configured:
			return
		var act_v: Variant = entry.get("action", {})
		var sp_v: Variant = entry.get("setpiece", {})
		if act_v is Dictionary and sp_v is Dictionary:
			_execute_action(act_v as Dictionary, sp_v as Dictionary)


func _poll_dynamic_triggers() -> void:
	if _setpieces.is_empty():
		return

	if is_instance_valid(_mission_director) and _mission_director.has_method("is_mission_finished"):
		if bool(_mission_director.call("is_mission_finished")):
			return

	var has_player: bool = is_instance_valid(_player)
	var player_pos: Vector3 = _player.global_position if has_player else Vector3.ZERO
	var active_obj_id: String = _get_active_objective_id()

	var enemy_count_cached: bool = false
	var alive_obj_enemies: int = -1
	var wave_active: bool = false

	for sp in _setpieces:
		if not _can_trigger(sp):
			continue

		var scope_obj: String = str(sp.get("objective_id", ""))
		if not scope_obj.is_empty() and scope_obj != active_obj_id:
			continue

		var trig_type: String = str(sp.get("trigger_type", ""))
		if trig_type == "zone_enter":
			if not has_player:
				continue
			var z_pos: Vector3 = sp.get("zone_pos", Vector3.ZERO) as Vector3
			var z_rad: float = float(sp.get("zone_radius", DEFAULT_ZONE_RADIUS))
			if z_rad <= 0.0:
				z_rad = DEFAULT_ZONE_RADIUS
			var dx: float = player_pos.x - z_pos.x
			var dz: float = player_pos.z - z_pos.z
			var inside: bool = (dx * dx + dz * dz) <= (z_rad * z_rad)
			if inside:
				var is_once: bool = bool(sp.get("once", true))
				var was_in: bool = bool(sp.get("was_in_zone", false))
				if is_once or not was_in:
					sp["was_in_zone"] = true
					_trigger_setpiece(sp)
					if not _configured:
						return
			else:
				sp["was_in_zone"] = false

		elif trig_type == "enemy_count_lte":
			if not enemy_count_cached:
				enemy_count_cached = true
				var wave_info: Dictionary = _query_alive_objective_enemies()
				wave_active = bool(wave_info.get("valid", false))
				alive_obj_enemies = int(wave_info.get("alive", 999))
			if not wave_active:
				continue
			var threshold: int = int(sp.get("trigger_value", 0))
			if alive_obj_enemies <= threshold:
				_trigger_setpiece(sp)
				if not _configured:
					return


# ==============================================================================
# TRIGGER MATCHING & ACTION EXECUTION
# ==============================================================================

func _parse_setpiece_entry(raw: Dictionary, idx: int) -> Dictionary:
	var sp_id: String = str(raw.get("id", "sp_%02d" % idx)).strip_edges()
	if sp_id.is_empty():
		sp_id = "sp_%02d" % idx

	var trig_type: String = str(raw.get("trigger_type", "")).strip_edges().to_lower()
	if trig_type.is_empty():
		return {}

	var raw_rad: float = float(raw.get("zone_radius", 0.0))
	if trig_type == "zone_enter" and raw_rad <= 0.0:
		raw_rad = DEFAULT_ZONE_RADIUS
	else:
		raw_rad = maxf(raw_rad, 0.0)

	var actions_out: Array[Dictionary] = []
	var raw_actions: Variant = raw.get("actions", [])
	if raw_actions is Array:
		for act_item in (raw_actions as Array):
			if act_item is Dictionary:
				actions_out.append((act_item as Dictionary).duplicate(true))

	var desc: String = str(raw.get("description", raw.get("desc", sp_id))).strip_edges()
	if desc.is_empty():
		desc = sp_id

	return {
		"id": sp_id,
		"description": desc,
		"trigger_type": trig_type,
		"trigger_value": raw.get("trigger_value", ""),
		"objective_id": str(raw.get("objective_id", "")).strip_edges(),
		"zone_pos": _arr_to_vec3(raw.get("zone_pos", [0.0, 0.0, 0.0]), Vector3.ZERO),
		"zone_radius": raw_rad,
		"once": bool(raw.get("once", true)),
		"cooldown": maxf(float(raw.get("cooldown", 1.0)), 0.0),
		"cooldown_remaining": 0.0,
		"was_in_zone": false,
		"actions": actions_out,
	}


func _can_trigger(sp: Dictionary) -> bool:
	var sp_id: String = str(sp.get("id", ""))
	if sp_id.is_empty():
		return false
	if bool(sp.get("once", true)) and _triggered_ids.has(sp_id):
		return false
	if not bool(sp.get("once", true)) and float(sp.get("cooldown_remaining", 0.0)) > 0.0:
		return false
	return true


func _matches_event_trigger(sp: Dictionary, norm_type: String, norm_val: String) -> bool:
	var expected_raw: Variant = sp.get("trigger_value", "")
	var expected_str: String = str(expected_raw).strip_edges()

	match norm_type:
		"objective_start", "objective_complete":
			return (not expected_str.is_empty()) and (expected_str == norm_val)
		"zone_enter":
			if norm_val.is_empty():
				return true
			return expected_str == norm_val or str(sp.get("id", "")) == norm_val
		"enemy_count_lte":
			if not norm_val.is_valid_int():
				return false
			return int(norm_val) <= int(expected_raw)
		_:
			return expected_str == norm_val


func _trigger_setpiece(sp: Dictionary) -> void:
	var sp_id: String = str(sp.get("id", ""))
	if sp_id.is_empty():
		return
	if bool(sp.get("once", true)) and _triggered_ids.has(sp_id):
		return

	if not _triggered_ids.has(sp_id):
		_triggered_ids.append(sp_id)
	if not bool(sp.get("once", true)):
		sp["cooldown_remaining"] = maxf(float(sp.get("cooldown", 1.0)), 0.5)

	var desc: String = str(sp.get("description", sp_id))
	var eb: Node = _eb()
	if eb != null and eb.has_signal("setpiece_triggered"):
		eb.emit_signal("setpiece_triggered", sp_id, desc)

	var actions_v: Variant = sp.get("actions", [])
	if not (actions_v is Array):
		return

	for act_item in (actions_v as Array):
		if not _configured:
			return
		if not (act_item is Dictionary):
			continue
		var act: Dictionary = act_item as Dictionary
		var delay: float = maxf(float(act.get("delay", 0.0)), 0.0)
		if delay <= 0.0001:
			_execute_action(act, sp)
		else:
			_pending_actions.append({
				"remaining": delay,
				"action": act.duplicate(true),
				"setpiece": sp,
			})


func _execute_action(act: Dictionary, sp: Dictionary) -> void:
	var act_type: String = str(act.get("type", act.get("action", ""))).strip_edges().to_lower()
	match act_type:
		"banner":
			_exec_banner(act)
		"radio":
			_exec_radio(act)
		"camera_shake":
			_exec_camera_shake(act)
		"smoke_curtain":
			_exec_smoke_curtain(act, sp)
		"artillery_barrage":
			_exec_artillery_barrage(act, sp)
		"checkpoint":
			_exec_checkpoint(act, sp)
		"firelight":
			_exec_firelight(act, sp)
		"cinematic":
			_exec_cinematic(act)
		"subtitle":
			_exec_subtitle(act)
		_:
			pass


func _exec_banner(act: Dictionary) -> void:
	var eb: Node = _eb()
	if eb == null or not eb.has_signal("cinematic_banner_shown"):
		return
	var title: String = str(act.get("title", "")).strip_edges()
	var subtitle: String = str(act.get("subtitle", "")).strip_edges()
	if title.is_empty() and subtitle.is_empty():
		return
	var duration: float = maxf(float(act.get("duration", 3.8)), 0.5)
	eb.emit_signal("cinematic_banner_shown", title, subtitle, duration)


func _exec_radio(act: Dictionary) -> void:
	var eb: Node = _eb()
	if eb == null or not eb.has_signal("radio_message"):
		return
	var text: String = str(act.get("text", "")).strip_edges()
	if text.is_empty():
		return
	var callsign: String = str(act.get("callsign", "HUNG-30")).strip_edges()
	if callsign.is_empty():
		callsign = "HUNG-30"
	var speaker: String = str(act.get("speaker", "")).strip_edges()
	if speaker.is_empty():
		speaker = _speaker_for_callsign(callsign)
	var duration: float = maxf(float(act.get("duration", 4.8)), 1.0)
	var priority: int = int(act.get("priority", 2))
	eb.emit_signal("radio_message", speaker, callsign, text, duration, priority)


func _exec_camera_shake(act: Dictionary) -> void:
	if not is_instance_valid(_player) or not _player.has_method("apply_camera_shake"):
		return
	var trauma: float = clampf(float(act.get("trauma", act.get("intensity", 0.35))), 0.05, 1.0)
	_player.call("apply_camera_shake", trauma)


func _exec_smoke_curtain(act: Dictionary, sp: Dictionary) -> void:
	var radius: float = maxf(float(act.get("radius", act.get("cloud_radius", 6.5))), 1.5)
	var duration: float = maxf(float(act.get("duration", act.get("cloud_duration", 16.0))), 2.0)
	var fuse_time: float = maxf(float(act.get("fuse_time", 0.15)), 0.05)

	var points: Array[Vector3] = []
	var raw_positions: Variant = act.get("positions", null)
	if raw_positions is Array and (raw_positions as Array).size() > 0:
		for p_item in (raw_positions as Array):
			points.append(_arr_to_vec3(p_item, Vector3.ZERO))
	else:
		var anchor: Vector3 = _resolve_action_anchor(act, sp, 14.0)
		var count: int = clampi(int(act.get("count", 1)), 1, 6)
		var spread: float = maxf(float(act.get("spread", act.get("spread_m", 6.0))), 1.0)
		if count == 1:
			points.append(anchor)
		else:
			var half_span: float = spread * float(count - 1) * 0.5
			for i in range(count):
				var offset_x: float = (float(i) * spread) - half_span
				points.append(anchor + Vector3(offset_x, 0.0, 0.0))

	var eb: Node = _eb()
	var use_ballistics: bool = (
		not bool(act.get("instant", false))
		and is_instance_valid(_ballistics)
		and _ballistics.has_method("spawn_smoke_grenade")
	)

	for raw_pt in points:
		var pt: Vector3 = _ground_point(raw_pt, 0.35)
		if use_ballistics:
			_ballistics.call("spawn_smoke_grenade", pt, Vector3(0.0, 0.5, 0.0), fuse_time, radius, duration)
		elif eb != null and eb.has_signal("smoke_cloud_spawned"):
			eb.emit_signal("smoke_cloud_spawned", pt, radius, duration)


func _exec_artillery_barrage(act: Dictionary, sp: Dictionary) -> void:
	var anchor: Vector3 = _resolve_action_anchor(act, sp, 28.0)
	var count: int = clampi(int(act.get("count", 3)), 1, MAX_BARRAGE_SHELLS)
	var spread: float = maxf(float(act.get("spread", act.get("radius", 14.0))), 2.0)
	var base_delay: float = maxf(float(act.get("fall_delay", 1.2)), 0.1)
	var stagger: float = maxf(float(act.get("stagger", 0.45)), 0.0)
	var damage: float = maxf(float(act.get("damage", act.get("blast_damage", 90.0))), 10.0)
	var blast_radius: float = maxf(float(act.get("blast_radius", 6.5)), 2.0)
	var owner_name: String = str(act.get("owner_name", "Phao binh chi vien")).strip_edges()
	if owner_name.is_empty():
		owner_name = "Phao binh chi vien"
	var safe_dist: float = maxf(float(act.get("safe_player_dist", DEFAULT_SAFE_BARRAGE_DIST)), 10.0)
	var shake: float = clampf(float(act.get("shake", act.get("trauma", 0.28))), 0.0, 1.0)

	var eb: Node = _eb()
	var has_mortar_fn: bool = is_instance_valid(_ballistics) and _ballistics.has_method("spawn_mortar_shell")
	var has_artillery_fn: bool = is_instance_valid(_ballistics) and _ballistics.has_method("spawn_artillery_shell")

	for i in range(count):
		var angle: float = (TAU * float(i) / float(maxi(count, 1))) + 0.35
		var ring: float = 0.0 if count == 1 else spread * (0.45 + 0.55 * float(i % 2))
		var raw_pt: Vector3 = anchor + Vector3(cos(angle) * ring, 0.0, sin(angle) * ring)
		var shell_pt: Vector3 = _enforce_safe_player_distance(_ground_point(raw_pt, 0.0), safe_dist)
		var shell_delay: float = base_delay + float(i) * stagger

		if has_mortar_fn:
			_ballistics.call("spawn_mortar_shell", shell_pt, shell_delay, damage, blast_radius, owner_name)
		elif has_artillery_fn:
			_ballistics.call("spawn_artillery_shell", shell_pt, shell_delay, damage, blast_radius, owner_name)
		elif eb != null and eb.has_signal("explosion_occurred"):
			eb.emit_signal("explosion_occurred", shell_pt, blast_radius, 0.85, GameConstants.DamageType.ARTILLERY)

	if shake > 0.01 and is_instance_valid(_player) and _player.has_method("apply_camera_shake"):
		_player.call("apply_camera_shake", shake)


func _exec_checkpoint(act: Dictionary, sp: Dictionary) -> void:
	if not is_instance_valid(_mission_director) or not _mission_director.has_method("save_checkpoint"):
		return
	var cp_id: String = str(act.get("checkpoint_id", act.get("id", sp.get("id", "")))).strip_edges()
	var label_vi: String = str(act.get("label_vi", act.get("label", sp.get("description", "")))).strip_edges()
	_mission_director.call("save_checkpoint", cp_id, label_vi)


func _exec_firelight(act: Dictionary, sp: Dictionary) -> void:
	var env: Node = _resolve_env_lighting()
	if not is_instance_valid(env) or not env.has_method("trigger_temporary_firelight"):
		return
	var raw_pos: Vector3 = _resolve_action_anchor(act, sp, 18.0)
	var has_explicit_pos: bool = act.has("pos") or act.has("position") or act.has("target_pos")
	var pos: Vector3 = raw_pos
	if not has_explicit_pos:
		pos = _ground_point(raw_pos, float(act.get("y_offset", 2.2)))
	elif absf(raw_pos.y) < 0.05:
		pos = _ground_point(raw_pos, float(act.get("y_offset", 2.2)))
	var duration: float = maxf(float(act.get("duration", act.get("duration_sec", 3.5))), 0.25)
	var radius: float = maxf(float(act.get("radius", act.get("range", 38.0))), 4.0)
	env.call("trigger_temporary_firelight", pos, duration, radius)


func _exec_cinematic(act: Dictionary) -> void:
	var sequence_id: String = str(act.get("sequence_id", act.get("sequence", act.get("id", "")))).strip_edges()
	if sequence_id.is_empty():
		return
	var seq: Node = _resolve_cinematic_sequencer()
	if is_instance_valid(seq) and seq.has_method("play_sequence"):
		seq.call("play_sequence", sequence_id)


func _exec_subtitle(act: Dictionary) -> void:
	var text: String = str(act.get("text", "")).strip_edges()
	if text.is_empty():
		return
	var callsign: String = str(act.get("callsign", "HUNG-30")).strip_edges()
	if callsign.is_empty():
		callsign = "HUNG-30"
	var speaker: String = str(act.get("speaker", "")).strip_edges()
	if speaker.is_empty():
		speaker = _speaker_for_callsign(callsign)
	var color_hex: String = str(act.get("color_hex", act.get("color", ""))).strip_edges()
	if color_hex.is_empty():
		color_hex = _color_for_callsign(callsign)
	var duration: float = maxf(float(act.get("duration", act.get("duration_sec", 4.5))), 0.5)

	var eb: Node = _eb()
	if eb != null and eb.has_signal("cinematic_subtitle_shown"):
		eb.emit_signal("cinematic_subtitle_shown", callsign, speaker, text, color_hex, duration)

	var au: Node = _audio()
	if au == null:
		return
	var sfx_key: String = str(act.get("sfx_key", "")).strip_edges()
	if not sfx_key.is_empty() and au.has_method("play_cinematic_sfx"):
		au.call("play_cinematic_sfx", sfx_key)
	if bool(act.get("ptt", false)):
		if au.has_method("play_radio_vo"):
			au.call("play_radio_vo", "", callsign)
		elif au.has_method("play_radio_beep"):
			au.call("play_radio_beep")


func _resolve_env_lighting() -> Node:
	if not is_inside_tree():
		return null
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	for n in tree.get_nodes_in_group("environment_lighting"):
		if is_instance_valid(n):
			return n
	if tree.root != null:
		var found: Node = tree.root.find_child("EnvironmentLighting", true, false)
		if is_instance_valid(found):
			return found
	return null


func _resolve_cinematic_sequencer() -> Node:
	if not is_inside_tree():
		return null
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	for n in tree.get_nodes_in_group("cinematic_sequencer"):
		if is_instance_valid(n):
			return n
	if tree.root != null:
		var found: Node = tree.root.find_child("CinematicSequencer", true, false)
		if is_instance_valid(found):
			return found
	return null


func _color_for_callsign(callsign: String) -> String:
	var s: String = callsign.strip_edges().to_upper()
	var key: String = s
	if s.contains("TRỰC BAN") or s.contains("TRUC BAN") or s == "TRUC_BAN":
		key = "TRUC_BAN"
	elif s.contains("XA MÁT") or s.contains("XA MAT") or s == "XA_MAT":
		key = "XA_MAT"
	if GameConstants.SUBTITLE_SPEAKER_COLORS.has(key):
		return str(GameConstants.SUBTITLE_SPEAKER_COLORS[key])
	return "#E8E4D8"


# ==============================================================================
# INTERNAL HELPERS
# ==============================================================================

func _get_active_objective_id() -> String:
	if not is_instance_valid(_mission_director) or not _mission_director.has_method("get_active_objective"):
		return ""
	var obj_v: Variant = _mission_director.call("get_active_objective")
	if obj_v is Dictionary:
		return str((obj_v as Dictionary).get("id", "")).strip_edges()
	return ""


func _query_alive_objective_enemies() -> Dictionary:
	if not is_instance_valid(_mission_director):
		return {"valid": false, "alive": 999}

	if _mission_director.has_method("get_active_objective_index"):
		if int(_mission_director.call("get_active_objective_index")) < 0:
			return {"valid": false, "alive": 999}

	if _mission_director.has_method("get_objective_initial_enemy_count"):
		if int(_mission_director.call("get_objective_initial_enemy_count")) <= 0:
			return {"valid": false, "alive": 999}

	if _mission_director.has_method("get_alive_objective_enemy_count"):
		return {"valid": true, "alive": int(_mission_director.call("get_alive_objective_enemy_count"))}

	if _mission_director.has_method("get_alive_enemy_count"):
		return {"valid": true, "alive": int(_mission_director.call("get_alive_enemy_count"))}

	return {"valid": false, "alive": 999}


func _resolve_action_anchor(act: Dictionary, sp: Dictionary, forward_fallback_m: float) -> Vector3:
	for key_name in ["pos", "position", "target_pos"]:
		if act.has(key_name):
			return _arr_to_vec3(act.get(key_name), Vector3.ZERO)

	var z_pos: Vector3 = sp.get("zone_pos", Vector3.ZERO) as Vector3
	if z_pos.length_squared() > 0.01:
		return z_pos

	if is_instance_valid(_mission_director) and _mission_director.has_method("get_active_target_pos"):
		var t_pos: Variant = _mission_director.call("get_active_target_pos")
		if t_pos is Vector3 and (t_pos as Vector3).length_squared() > 0.01:
			return t_pos as Vector3

	if is_instance_valid(_player):
		var fwd: Vector3 = -_player.global_transform.basis.z
		fwd.y = 0.0
		if fwd.length_squared() < 0.001:
			fwd = Vector3(0.0, 0.0, -1.0)
		return _player.global_position + fwd.normalized() * forward_fallback_m

	return Vector3(0.0, 0.0, -forward_fallback_m)


func _enforce_safe_player_distance(pt: Vector3, min_dist: float) -> Vector3:
	if not is_instance_valid(_player):
		return pt
	var delta_xz: Vector3 = Vector3(pt.x - _player.global_position.x, 0.0, pt.z - _player.global_position.z)
	var dist_xz: float = delta_xz.length()
	if dist_xz >= min_dist:
		return pt
	var push_dir: Vector3 = delta_xz.normalized() if dist_xz > 0.05 else Vector3(0.0, 0.0, -1.0)
	var pushed: Vector3 = _player.global_position + push_dir * (min_dist + 4.0)
	return _ground_point(pushed, 0.0)


func _ground_point(raw_pos: Vector3, y_offset: float) -> Vector3:
	var ty: float = raw_pos.y
	if is_instance_valid(_mission_director) and _mission_director.has_method("get_level_builder"):
		var lb: Variant = _mission_director.call("get_level_builder")
		if lb is Node and is_instance_valid(lb) and (lb as Node).has_method("get_terrain_height"):
			ty = float((lb as Node).call("get_terrain_height", raw_pos.x, raw_pos.z))
	return Vector3(raw_pos.x, ty + y_offset, raw_pos.z)


func _speaker_for_callsign(callsign: String) -> String:
	var upper: String = callsign.strip_edges().to_upper()
	match upper:
		"HUNG-30":
			return "Trung sĩ Lê Văn Hùng"
		"NAM-32":
			return "Binh nhất Nguyễn Hoàng Nam"
		"DUNG-33":
			return "Binh nhất Phạm Đức Dũng"
		"QUAN-31":
			return "Hạ sĩ Trần Minh Quân"
		"TRUC_BAN", "TRỰC BAN", "TRUC BAN":
			return "Trực ban Trung đoàn"
		"XA_MAT", "XA MÁT", "XA MAT":
			return "Chiến sĩ Đồn Xa Mát"
		_:
			return "Trung sĩ Lê Văn Hùng"


func _arr_to_vec3(raw: Variant, fallback: Vector3) -> Vector3:
	if raw is Vector3:
		return raw as Vector3
	if raw is Array:
		var a: Array = raw as Array
		if a.size() >= 3:
			return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return fallback
