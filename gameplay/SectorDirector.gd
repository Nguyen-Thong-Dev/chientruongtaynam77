class_name SectorDirector
extends Node

# Reusable 5-Sector Streaming Director for Stage B 20-Minute Campaign Missions (v4.0.0 / ADR-0009).
# Gracefully inactive (single-sector passthrough) on legacy chapters without `sectors[]`.
# Enforces hard concurrent live enemy cap (<= STAGE_B_SECTOR_ENEMY_CAP = 14),
# coordinates LevelBuilder sector visibility culling, retires cleared sectors >= retire_lag behind,
# and triggers named sector checkpoints cleanly via MissionDirector.

const POLL_INTERVAL: float = 0.25
const DEFAULT_ENEMY_CAP: int = GameConstants.STAGE_B_SECTOR_ENEMY_CAP
const DEFAULT_RETIRE_LAG: int = GameConstants.STAGE_B_SECTOR_RETIRE_LAG

var _chapter_data: Dictionary = {}
var _chapter_id: String = ""
var _player: Node3D = null
var _mission_director: Node = null
var _level_builder: Node = null

var _sectors: Array[Dictionary] = []
var _active_sector_index: int = 0
var _retired_sector_indices: Array[int] = []
var _spawn_queue: Array[Dictionary] = []

var _streaming_active: bool = false
var _configured: bool = false
var _advances_north: bool = true
var _suppress_checkpoints: bool = false
var _poll_timer: float = 0.0
var _spawn_seq: int = 0

var _cached_eb: Node = null


func _eb() -> Node:
	if not is_instance_valid(_cached_eb):
		if not is_inside_tree():
			return null
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_eb = tree.root.get_node_or_null("EventBus")
	return _cached_eb


func _ready() -> void:
	# Inherit BattleLevel's PROCESS_MODE_PAUSABLE so sector polling pauses cleanly
	process_mode = Node.PROCESS_MODE_INHERIT
	if not is_in_group("sector_director"):
		add_to_group("sector_director")
	set_process(false)


func _exit_tree() -> void:
	reset()
	_cached_eb = null


# ==============================================================================
# PUBLIC API
# ==============================================================================

func configure(
	chapter_data: Dictionary,
	player_ref: Node3D,
	mission_dir_ref: Node,
	level_builder_ref: Node,
	initial_sector_index: int = 0
) -> void:
	reset()

	_chapter_data = chapter_data.duplicate(true)
	_chapter_id = str(_chapter_data.get("chapter_id", "")).strip_edges()
	_player = player_ref
	_mission_director = mission_dir_ref
	_level_builder = level_builder_ref

	var raw_sectors: Variant = _chapter_data.get("sectors", [])
	if raw_sectors is Array and not (raw_sectors as Array).is_empty():
		var raw_arr: Array = raw_sectors as Array
		for i in range(raw_arr.size()):
			var item: Variant = raw_arr[i]
			if item is Dictionary:
				_sectors.append(_parse_sector_entry(item as Dictionary, i))

	if _sectors.is_empty():
		_streaming_active = false
		_configured = true
		_active_sector_index = 0
		set_process(false)
		return

	_sectors.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("index", 0)) < int(b.get("index", 0))
	)
	for i in range(_sectors.size()):
		_sectors[i]["index"] = i

	if _sectors.size() >= 2:
		var z0: float = float(_sectors[0].get("z_center", 0.0))
		var z_last: float = float(_sectors[_sectors.size() - 1].get("z_center", -100.0))
		_advances_north = (z_last <= z0)
	else:
		_advances_north = true

	_streaming_active = true
	_configured = true
	_active_sector_index = -1
	_poll_timer = 0.0
	set_process(true)

	# Activate initial target sector (0 for new runs, or restored sector on checkpoint reload without spawning Sector 0)
	var start_sec: int = clampi(initial_sector_index, 0, _sectors.size() - 1)
	for pre_idx in range(start_sec):
		_sectors[pre_idx]["spawned"] = true
		if pre_idx <= start_sec - DEFAULT_RETIRE_LAG and not _retired_sector_indices.has(pre_idx):
			_retired_sector_indices.append(pre_idx)
	_suppress_checkpoints = true
	activate_sector(start_sec, false)
	_suppress_checkpoints = false


func reset() -> void:
	_configured = false
	_streaming_active = false
	_advances_north = true
	_suppress_checkpoints = false
	_poll_timer = 0.0
	_spawn_seq = 0
	_active_sector_index = 0
	_sectors.clear()
	_retired_sector_indices.clear()
	_spawn_queue.clear()
	_chapter_data.clear()
	_chapter_id = ""
	_player = null
	_mission_director = null
	_level_builder = null
	set_process(false)


func activate_sector(index: int, force_checkpoint: bool = false) -> bool:
	if not _streaming_active or _sectors.is_empty():
		return false
	if index < 0 or index >= _sectors.size():
		return false

	var prev_index: int = _active_sector_index
	if index == prev_index and not force_checkpoint:
		return true

	_active_sector_index = index
	var sec: Dictionary = _sectors[index]
	var sec_id: String = str(sec.get("id", "sec_%02d" % index))
	var title_vi: String = str(sec.get("title_vi", sec_id))

	# Update LevelBuilder sector visibility culling to keep Live Vulkan Draw Calls < 280
	if is_instance_valid(_level_builder) and _level_builder.has_method("set_active_sector_visibility"):
		_level_builder.call("set_active_sector_visibility", index)

	# Retire cleared sectors >= STAGE_B_SECTOR_RETIRE_LAG behind active sector
	var retire_cutoff: int = index - DEFAULT_RETIRE_LAG
	if retire_cutoff >= 0:
		for r_idx in range(retire_cutoff + 1):
			_retire_sector(r_idx)

	# Emit forward/sector change signal
	var eb: Node = _eb()
	if eb != null and eb.has_signal("sector_changed"):
		eb.emit_signal("sector_changed", index, sec_id, title_vi)

	# Queue any sector-defined enemy spawns once per sector, respecting live enemy cap
	if not bool(sec.get("spawned", false)):
		sec["spawned"] = true
		var spawns_raw: Variant = sec.get("enemy_spawns", [])
		if spawns_raw is Array:
			for sp_v in (spawns_raw as Array):
				if sp_v is Dictionary:
					enqueue_enemy_spawn(sp_v as Dictionary, index, sec_id)
		_flush_spawn_queue()

	# Save named sector checkpoint when advancing forward or explicitly forced
	var should_checkpoint: bool = (force_checkpoint or (prev_index >= 0 and index > prev_index)) and not _suppress_checkpoints
	if should_checkpoint:
		var cp_id: String = str(sec.get("checkpoint_id", "")).strip_edges()
		if not cp_id.is_empty() and is_instance_valid(_mission_director) and _mission_director.has_method("save_checkpoint"):
			var cp_label: String = _resolve_checkpoint_label(cp_id, title_vi)
			_mission_director.call("save_checkpoint", cp_id, cp_label)

	return true


func sync_sector_for_checkpoint(index: int) -> bool:
	if not _streaming_active or _sectors.is_empty():
		return false
	var clamped: int = clampi(index, 0, _sectors.size() - 1)
	_suppress_checkpoints = true
	var ok: bool = activate_sector(clamped, false)
	_suppress_checkpoints = false
	return ok


func enqueue_enemy_spawn(spec: Dictionary, sector_index: int = -1, sector_id: String = "") -> void:
	if spec.is_empty():
		return
	var resolved_sec: int = sector_index if sector_index >= 0 else maxi(_active_sector_index, 0)
	var resolved_id: String = sector_id
	if resolved_id.is_empty() and resolved_sec >= 0 and resolved_sec < _sectors.size():
		resolved_id = str(_sectors[resolved_sec].get("id", "sec_%02d" % resolved_sec))
	_spawn_seq += 1
	_spawn_queue.append({
		"spec": spec.duplicate(true),
		"sector_index": resolved_sec,
		"sector_id": resolved_id,
		"seq": _spawn_seq,
	})


func get_sector_count() -> int:
	return _sectors.size()


func get_active_sector_index() -> int:
	return maxi(_active_sector_index, 0)


func get_active_sector() -> Dictionary:
	if not _streaming_active or _active_sector_index < 0 or _active_sector_index >= _sectors.size():
		return {}
	return (_sectors[_active_sector_index] as Dictionary).duplicate(true)


func get_retired_sector_indices() -> Array[int]:
	var out: Array[int] = []
	for idx in _retired_sector_indices:
		out.append(idx)
	return out


func get_enemy_cap() -> int:
	if _streaming_active and _active_sector_index >= 0 and _active_sector_index < _sectors.size():
		var sec_cap: int = maxi(int(_sectors[_active_sector_index].get("enemy_cap", DEFAULT_ENEMY_CAP)), 1)
		return mini(sec_cap, GameConstants.STAGE_B_SECTOR_ENEMY_CAP)
	return GameConstants.STAGE_B_SECTOR_ENEMY_CAP


func is_streaming_active() -> bool:
	return _streaming_active


func get_queued_spawn_count() -> int:
	return _spawn_queue.size()


func get_sector_index_for_z(world_z: float) -> int:
	if _sectors.is_empty():
		return 0
	for i in range(_sectors.size()):
		var sec: Dictionary = _sectors[i]
		var z_lo: float = float(sec.get("z_lo", 0.0))
		var z_hi: float = float(sec.get("z_hi", 0.0))
		if world_z >= z_lo and world_z <= z_hi:
			return i
	var best_idx: int = 0
	var best_dist: float = INF
	for i in range(_sectors.size()):
		var z_c: float = float(_sectors[i].get("z_center", 0.0))
		var d: float = absf(world_z - z_c)
		if d < best_dist:
			best_dist = d
			best_idx = i
	return best_idx


# ==============================================================================
# STREAMING POLL LOOP
# ==============================================================================

func _process(delta: float) -> void:
	if not _configured or not _streaming_active:
		return

	_poll_timer -= delta
	if _poll_timer > 0.0:
		return
	_poll_timer = POLL_INTERVAL

	if is_instance_valid(_mission_director) and _mission_director.has_method("is_mission_finished"):
		if bool(_mission_director.call("is_mission_finished")):
			return

	_check_player_sector_advancement()
	_flush_spawn_queue()


func _check_player_sector_advancement() -> void:
	if not is_instance_valid(_player) or _sectors.is_empty():
		return

	var player_z: float = _player.global_position.z
	var next_idx: int = _active_sector_index + 1
	while next_idx < _sectors.size():
		var next_sec: Dictionary = _sectors[next_idx]
		var trig_z: float = float(next_sec.get("trigger_z", 0.0))
		var crossed: bool = (player_z <= trig_z) if _advances_north else (player_z >= trig_z)
		if crossed:
			activate_sector(next_idx, false)
			next_idx = _active_sector_index + 1
		else:
			break


func _flush_spawn_queue() -> void:
	if _spawn_queue.is_empty():
		return
	if not is_instance_valid(_mission_director):
		return
	if not _mission_director.has_method("spawn_sector_enemy"):
		return

	var cap: int = get_enemy_cap()
	var alive: int = _get_live_enemy_count()
	while not _spawn_queue.is_empty() and alive < cap:
		var item: Dictionary = _spawn_queue.pop_front() as Dictionary
		var sec_idx: int = int(item.get("sector_index", 0))
		if _retired_sector_indices.has(sec_idx):
			continue
		var spec: Dictionary = item.get("spec", {}) as Dictionary
		var sec_id: String = str(item.get("sector_id", "sec_%02d" % sec_idx))
		var seq: int = int(item.get("seq", 0))
		var spawned: Variant = _mission_director.call("spawn_sector_enemy", spec, sec_idx, sec_id, seq)
		if spawned != null:
			alive += 1
		else:
			break


func _retire_sector(sector_idx: int) -> void:
	if sector_idx < 0 or sector_idx >= _sectors.size():
		return
	if _retired_sector_indices.has(sector_idx):
		return

	_retired_sector_indices.append(sector_idx)
	var sec: Dictionary = _sectors[sector_idx]
	var sec_id: String = str(sec.get("id", "sec_%02d" % sector_idx))
	var z_lo: float = float(sec.get("z_lo", 0.0))
	var z_hi: float = float(sec.get("z_hi", 0.0))

	# Drop any unspawned queued enemies belonging to the retired sector
	if not _spawn_queue.is_empty():
		var kept: Array[Dictionary] = []
		for entry in _spawn_queue:
			if int(entry.get("sector_index", -1)) != sector_idx:
				kept.append(entry)
		_spawn_queue = kept

	# Retire dead corpses and living non-objective stragglers in retired sector via MissionDirector
	if is_instance_valid(_mission_director):
		if _mission_director.has_method("retire_sector_enemies"):
			_mission_director.call("retire_sector_enemies", sector_idx, z_lo, z_hi)
		elif _mission_director.has_method("retire_corpses_in_z_range"):
			_mission_director.call("retire_corpses_in_z_range", z_lo, z_hi, sector_idx)

	# Optionally trim distant decals/casings via CombatVFXManager if helper exists
	_trim_distant_vfx(z_lo, z_hi)

	var eb: Node = _eb()
	if eb != null and eb.has_signal("sector_retired"):
		eb.emit_signal("sector_retired", sector_idx, sec_id)

	# Flush queued spawns now that retired sector freed enemy-cap slots
	_flush_spawn_queue()


func _trim_distant_vfx(z_lo: float, z_hi: float) -> void:
	if not is_inside_tree():
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	for vfx_n in tree.get_nodes_in_group("combat_vfx"):
		if not is_instance_valid(vfx_n):
			continue
		if vfx_n.has_method("trim_distant_vfx"):
			vfx_n.call("trim_distant_vfx", z_lo, z_hi)
		elif vfx_n.has_method("trim_vfx_in_z_range"):
			vfx_n.call("trim_vfx_in_z_range", z_lo, z_hi)
		elif vfx_n.has_method("retire_sector_vfx"):
			vfx_n.call("retire_sector_vfx", z_lo, z_hi)
		break


func _get_live_enemy_count() -> int:
	if is_instance_valid(_mission_director) and _mission_director.has_method("get_alive_enemy_count"):
		return int(_mission_director.call("get_alive_enemy_count"))
	return 0


func _resolve_checkpoint_label(cp_id: String, fallback_title: String) -> String:
	var raw_cps: Variant = _chapter_data.get("checkpoints", [])
	if raw_cps is Array:
		for item in (raw_cps as Array):
			if item is Dictionary:
				var d: Dictionary = item as Dictionary
				if str(d.get("id", "")).strip_edges() == cp_id:
					var lbl: String = str(d.get("label_vi", "")).strip_edges()
					if not lbl.is_empty():
						return lbl
	return fallback_title


func _parse_sector_entry(raw: Dictionary, fallback_idx: int) -> Dictionary:
	var sec_idx: int = int(raw.get("index", fallback_idx))
	var sec_id: String = str(raw.get("id", "sec_%02d" % sec_idx)).strip_edges()
	if sec_id.is_empty():
		sec_id = "sec_%02d" % sec_idx
	var title_vi: String = str(raw.get("title_vi", raw.get("title", sec_id))).strip_edges()
	var z_min: float = float(raw.get("z_min", 0.0))
	var z_max: float = float(raw.get("z_max", 0.0))
	var z_lo: float = minf(z_min, z_max)
	var z_hi: float = maxf(z_min, z_max)
	var default_trigger: float = z_hi if z_min < z_max else z_max
	var trigger_z: float = float(raw.get("trigger_z", default_trigger))
	var cap: int = mini(maxi(int(raw.get("enemy_cap", DEFAULT_ENEMY_CAP)), 1), GameConstants.STAGE_B_SECTOR_ENEMY_CAP)
	var sightline_cap: float = maxf(float(raw.get("sightline_cap_m", 120.0)), 35.0)
	var cp_id: String = str(raw.get("checkpoint_id", "")).strip_edges()

	var spawns_out: Array[Dictionary] = []
	var raw_spawns: Variant = raw.get("enemy_spawns", [])
	if raw_spawns is Array:
		for sp_item in (raw_spawns as Array):
			if sp_item is Dictionary:
				spawns_out.append((sp_item as Dictionary).duplicate(true))

	var supply_pos: Vector3 = _arr_to_vec3(raw.get("supply_pos", [0.0, 0.0, (z_lo + z_hi) * 0.5]), Vector3.ZERO)

	return {
		"id": sec_id,
		"index": sec_idx,
		"title_vi": title_vi,
		"z_min": z_min,
		"z_max": z_max,
		"z_lo": z_lo,
		"z_hi": z_hi,
		"z_center": (z_lo + z_hi) * 0.5,
		"trigger_z": trigger_z,
		"sightline_cap_m": sightline_cap,
		"enemy_cap": cap,
		"checkpoint_id": cp_id,
		"enemy_spawns": spawns_out,
		"supply_pos": supply_pos,
		"spawned": false,
	}


func _arr_to_vec3(raw: Variant, fallback: Vector3) -> Vector3:
	if raw is Vector3:
		return raw as Vector3
	if raw is Array:
		var a: Array = raw as Array
		if a.size() >= 3:
			return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return fallback
