class_name MissionDirector
extends Node

# Campaign Mission Director for Chien Truong Tay Nam 77-79 (5 Historical Chapters)
# Orchestrates chapter vehicles, sequential tactical objectives, enemy wave spawning,
# Battlefield-style dynamic combat intensity, setpieces, stats/rank scoring & defeat evaluation.

const SetpieceDirectorClass = preload("res://gameplay/SetpieceDirector.gd")
const SectorDirectorClass = preload("res://gameplay/SectorDirector.gd")
const ROESanctuaryZoneClass = preload("res://gameplay/ROESanctuaryZone.gd")

const DEFAULT_CAPTURE_RADIUS: float = 9.5
const DEFAULT_CAPTURE_TIME: float = 6.5
const DEFAULT_MEDIC_HOLD_DURATION: float = 60.0
const MEDIC_HOLD_PROXIMITY_RADIUS: float = 28.0
const DOWNED_NO_RESCUER_TIMEOUT: float = 18.0
const INTENSITY_EMIT_INTERVAL: float = 0.45

var _chapter_data: Dictionary = {}
var _chapter_id: String = ""
var _world_root: Node3D = null
var _level_builder: Node = null
var _player: PlayerController = null
var _ballistics: ProjectileBallistics = null
var _destructibles_map: Dictionary = {} # prop_id -> DestructibleProp

var _enemies_root: Node3D = null
var _vehicles_root: Node3D = null

var _objectives: Array[Dictionary] = []
var _active_objective_index: int = -1
var _active_objective: Dictionary = {}
var _active_target_pos: Vector3 = Vector3.ZERO
var _active_target_prop_existed: bool = false
var _active_target_vehicle_existed: bool = false
var _capture_progress: float = 0.0
var _last_emitted_progress: float = -1.0
var _last_emitted_target_pos: Vector3 = Vector3.ZERO

var _objective_enemies: Array[EnemyAIController] = []
var _objective_initial_enemy_count: int = 0
var _all_enemies: Array[EnemyAIController] = []
var _vehicles_map: Dictionary = {} # vehicle_id -> VehicleController
var _vehicles_list: Array[VehicleController] = []

var _mission_active: bool = false
var _mission_finished: bool = false
var _signals_connected: bool = false

# Telemetry & Mission Statistics
var kills: int = 0
var headshots: int = 0
var squad_revives: int = 0
var destructibles_breached: int = 0
var vehicles_destroyed: int = 0
var elapsed_sec: float = 0.0
var score: int = 0
var rank: String = "B"
var _player_was_downed: bool = false

# Dynamic Pacing & Defeat Timers (Zero Parachute Flares)
var _combat_intensity: float = 0.20
var _last_emitted_intensity: float = -1.0
var _intensity_emit_timer: float = 0.0
var _recent_firefight_heat: float = 0.0
var _player_downed_elapsed: float = 0.0

var _setpiece_director: SetpieceDirectorClass = null
var _owns_setpiece_director: bool = false
var _sector_director: SectorDirectorClass = null
var _owns_sector_director: bool = false
var _roe_sanctuary_zone: ROESanctuaryZoneClass = null
var _owns_roe_sanctuary_zone: bool = false
var _restoring_checkpoint: bool = false
var _checkpoint_saved_for_obj_idx: int = -1

# Stage B 5-Sector Cap Queue, Named Checkpoints, Medic Hold & Natural Fire Glow
var _pending_enemy_spawns: Array[Dictionary] = []
var _named_checkpoints: Array[Dictionary] = []
var _checkpoints_by_id: Dictionary = {}
var _medic_hold_active: bool = false
var _medic_hold_pending: bool = false
var _medic_hold_pending_pos: Vector3 = Vector3.ZERO
var _medic_hold_elapsed: float = 0.0
var _medic_hold_duration: float = DEFAULT_MEDIC_HOLD_DURATION
var _medic_hold_actor: SquadAIController = null
var _setpiece_fire_light: OmniLight3D = null
var _setpiece_fire_timer: float = 0.0
var _setpiece_fire_duration: float = 3.5

var _cached_eb: Node = null
var _cached_state: Node = null
var _cached_catalog: Node = null
var _cached_audio: Node = null


func _eb() -> Node:
	if not is_instance_valid(_cached_eb):
		if not is_inside_tree():
			return null
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_eb = tree.root.get_node_or_null("EventBus")
	return _cached_eb


func _state() -> Node:
	if not is_instance_valid(_cached_state):
		if not is_inside_tree():
			return null
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_state = tree.root.get_node_or_null("CampaignState")
	return _cached_state


func _catalog() -> Node:
	if not is_instance_valid(_cached_catalog):
		if not is_inside_tree():
			return null
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_catalog = tree.root.get_node_or_null("DataCatalog")
	return _cached_catalog


func _audio() -> Node:
	if not is_instance_valid(_cached_audio):
		if not is_inside_tree():
			return null
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_audio = tree.root.get_node_or_null("AudioManager")
	return _cached_audio


func _ready() -> void:
	if not is_in_group("mission_director"):
		add_to_group("mission_director")
	_ensure_stage_b_directors()


func _exit_tree() -> void:
	cleanup_mission()
	if not _owns_setpiece_director:
		_setpiece_director = null
	if not _owns_sector_director:
		_sector_director = null
	if not _owns_roe_sanctuary_zone:
		_roe_sanctuary_zone = null
	_cached_eb = null
	_cached_state = null
	_cached_catalog = null
	_cached_audio = null


# ==============================================================================
# PUBLIC API
# ==============================================================================

func set_setpiece_director(sd: SetpieceDirectorClass) -> void:
	if sd == _setpiece_director:
		return
	if _owns_setpiece_director and is_instance_valid(_setpiece_director):
		_setpiece_director.reset()
		_setpiece_director.queue_free()
	_setpiece_director = sd
	_owns_setpiece_director = false


func get_setpiece_director() -> SetpieceDirectorClass:
	return _ensure_setpiece_director()


func set_sector_director(sd: SectorDirectorClass) -> void:
	if sd == _sector_director:
		return
	if _owns_sector_director and is_instance_valid(_sector_director):
		_sector_director.reset()
		_sector_director.queue_free()
	_sector_director = sd
	_owns_sector_director = false


func get_sector_director() -> SectorDirectorClass:
	return _ensure_sector_director()


func set_roe_sanctuary_zone(roe: ROESanctuaryZoneClass) -> void:
	if roe == _roe_sanctuary_zone:
		return
	if _owns_roe_sanctuary_zone and is_instance_valid(_roe_sanctuary_zone):
		_roe_sanctuary_zone.reset()
		_roe_sanctuary_zone.queue_free()
	_roe_sanctuary_zone = roe
	_owns_roe_sanctuary_zone = false


func get_roe_sanctuary_zone() -> ROESanctuaryZoneClass:
	return _ensure_roe_sanctuary_zone()


func is_medic_hold_active() -> bool:
	return _medic_hold_active


func is_medic_hold_pending() -> bool:
	return _medic_hold_pending


func get_medic_hold_actor() -> SquadAIController:
	return _medic_hold_actor if is_instance_valid(_medic_hold_actor) else null


func _ensure_stage_b_directors() -> void:
	_ensure_setpiece_director()
	_ensure_sector_director()
	_ensure_roe_sanctuary_zone()


func _ensure_setpiece_director() -> SetpieceDirectorClass:
	if is_instance_valid(_setpiece_director):
		return _setpiece_director
	var sd: SetpieceDirectorClass = SetpieceDirectorClass.new()
	sd.name = "SetpieceDirector"
	add_child(sd)
	_setpiece_director = sd
	_owns_setpiece_director = true
	return _setpiece_director


func _ensure_sector_director() -> SectorDirectorClass:
	if is_instance_valid(_sector_director):
		return _sector_director
	var sec_d: SectorDirectorClass = SectorDirectorClass.new()
	sec_d.name = "SectorDirector"
	add_child(sec_d)
	_sector_director = sec_d
	_owns_sector_director = true
	return _sector_director


func _ensure_roe_sanctuary_zone() -> ROESanctuaryZoneClass:
	if is_instance_valid(_roe_sanctuary_zone):
		return _roe_sanctuary_zone
	var roe_z: ROESanctuaryZoneClass = ROESanctuaryZoneClass.new()
	roe_z.name = "ROESanctuaryZone"
	add_child(roe_z)
	_roe_sanctuary_zone = roe_z
	_owns_roe_sanctuary_zone = true
	return _roe_sanctuary_zone


func start_chapter(
	chapter_data: Dictionary,
	world_root: Node3D,
	level_builder: Node,
	player_ref: PlayerController,
	ballistics_ref: ProjectileBallistics,
	destructibles_map: Dictionary
) -> void:
	_begin_chapter_internal(chapter_data, world_root, level_builder, player_ref, ballistics_ref, destructibles_map)

	_restoring_checkpoint = false
	_checkpoint_saved_for_obj_idx = -1

	if _objectives.size() > 0:
		_activate_objective(0)
	else:
		_finish_mission_victory()


func start_chapter_from_checkpoint(
	chapter_data: Dictionary,
	world_root: Node3D,
	level_builder: Node,
	player_ref: PlayerController,
	ballistics_ref: ProjectileBallistics,
	destructibles_map: Dictionary,
	checkpoint_data: Dictionary
) -> bool:
	if chapter_data.is_empty() or checkpoint_data.is_empty():
		return false

	var ch_id: String = str(chapter_data.get("chapter_id", "")).strip_edges()
	var cp_ch_id: String = str(checkpoint_data.get("chapter_id", "")).strip_edges()
	if not cp_ch_id.is_empty() and not ch_id.is_empty() and cp_ch_id != ch_id:
		return false

	var initial_sec_idx: int = _resolve_checkpoint_sector_index(chapter_data, checkpoint_data)
	_begin_chapter_internal(
		chapter_data,
		world_root,
		level_builder,
		player_ref,
		ballistics_ref,
		destructibles_map,
		initial_sec_idx
	)

	# Restore accumulated mission telemetry
	var stats_v: Variant = checkpoint_data.get("mission_stats", {})
	if stats_v is Dictionary:
		var st: Dictionary = stats_v as Dictionary
		kills = maxi(0, int(st.get("kills", 0)))
		headshots = maxi(0, int(st.get("headshots", 0)))
		squad_revives = maxi(0, int(st.get("squad_revives", st.get("revives", 0))))
		destructibles_breached = maxi(0, int(st.get("destructibles_breached", st.get("destructibles", 0))))
		vehicles_destroyed = maxi(0, int(st.get("vehicles_destroyed", 0)))
		elapsed_sec = maxf(0.0, float(st.get("elapsed_sec", st.get("time_sec", 0.0))))
		score = maxi(0, int(st.get("score", 0)))

	# Restore already-triggered setpiece IDs BEFORE activating the target objective so nothing replays
	var trig_v: Variant = checkpoint_data.get("triggered_setpieces", [])
	if trig_v is Array and is_instance_valid(_setpiece_director):
		_setpiece_director.restore_triggered_ids(trig_v as Array)

	# Restore player checkpoint state (position/yaw/hp/loadout) if present in checkpoint payload
	_apply_checkpoint_player_state(checkpoint_data)

	_restoring_checkpoint = true
	_checkpoint_saved_for_obj_idx = -1

	# Sync SectorDirector state for restored checkpoint without re-saving checkpoint or spawning Sector 0
	if is_instance_valid(_sector_director) and _sector_director.is_streaming_active():
		if initial_sec_idx >= 0 and initial_sec_idx != _sector_director.get_active_sector_index():
			_sector_director.sync_sector_for_checkpoint(initial_sec_idx)

	if _objectives.size() > 0:
		var raw_idx: int = int(checkpoint_data.get("objective_index", 0))
		var target_idx: int = clampi(raw_idx, 0, maxi(0, _objectives.size() - 1))
		_activate_objective(target_idx)
	else:
		_finish_mission_victory()

	_restoring_checkpoint = false
	return true


func save_checkpoint(
	checkpoint_id: String,
	label_vi: String = "",
	squad_refs: Array = []
) -> Dictionary:
	if _chapter_id.is_empty():
		return {}

	var obj_idx: int = maxi(_active_objective_index, 0)
	var resolved_cp_id: String = checkpoint_id.strip_edges()
	if resolved_cp_id.is_empty():
		var obj_id: String = str(_active_objective.get("id", "obj_%02d" % obj_idx))
		resolved_cp_id = "cp_%s_%s" % [_chapter_id, obj_id]

	var resolved_label: String = label_vi.strip_edges()
	if resolved_label.is_empty():
		resolved_label = str(_active_objective.get("title", "ĐIỂM LƯU %d" % (obj_idx + 1))).strip_edges()

	var player_state: Dictionary = _capture_player_checkpoint_state()
	var squad_positions: Array = _capture_squad_positions(squad_refs)
	var mission_stats: Dictionary = {
		"kills": kills,
		"headshots": headshots,
		"squad_revives": squad_revives,
		"destructibles_breached": destructibles_breached,
		"vehicles_destroyed": vehicles_destroyed,
		"elapsed_sec": elapsed_sec,
		"score": score,
	}

	var triggered_arr: Array = []
	if is_instance_valid(_setpiece_director):
		for sid in _setpiece_director.get_triggered_ids():
			triggered_arr.append(sid)

	var diff: int = GameConstants.Difficulty.CUU_BINH
	var cs: Node = _state()
	if cs != null:
		var diff_v: Variant = cs.get("difficulty")
		if diff_v != null:
			diff = clampi(int(diff_v), GameConstants.Difficulty.CHIEN_SI, GameConstants.Difficulty.THUC_TE)

	var weapon_slots_raw: Variant = player_state.get("weapon_slots", [])
	var weapon_slots_copy: Array = (weapon_slots_raw as Array).duplicate(true) if weapon_slots_raw is Array else []
	var ammo_store_raw: Variant = player_state.get("ammo_store", {})
	var ammo_store_copy: Dictionary = (ammo_store_raw as Dictionary).duplicate(true) if ammo_store_raw is Dictionary else {}
	var pos_raw: Variant = player_state.get("player_pos", [0.0, 0.0, 0.0])
	var pos_arr: Array = (pos_raw as Array).duplicate(true) if pos_raw is Array else [0.0, 0.0, 0.0]

	var active_sec_idx: int = _sector_director.get_active_sector_index() if is_instance_valid(_sector_director) else 0
	var payload: Dictionary = {
		"chapter_id": _chapter_id,
		"checkpoint_id": resolved_cp_id,
		"objective_index": _active_objective_index,
		"sector_index": active_sec_idx,
		"label_vi": resolved_label,
		"player_pos": pos_arr,
		"player_yaw": float(player_state.get("player_yaw", 0.0)),
		"player_hp": float(player_state.get("player_hp", 100.0)),
		"weapon_slots": weapon_slots_copy,
		"current_slot": int(player_state.get("current_slot", 0)),
		"ammo_store": ammo_store_copy,
		"frags": int(player_state.get("frags", 0)),
		"smokes": int(player_state.get("smokes", 0)),
		"player": player_state.duplicate(true),
		"squad_positions": squad_positions,
		"mission_stats": mission_stats,
		"triggered_setpieces": triggered_arr,
		"difficulty": diff,
	}

	if cs != null and cs.has_method("save_active_checkpoint"):
		cs.call("save_active_checkpoint", payload)

	_checkpoint_saved_for_obj_idx = _active_objective_index

	var eb: Node = _eb()
	if eb != null and eb.has_signal("checkpoint_reached"):
		eb.emit_signal("checkpoint_reached", resolved_cp_id, _active_objective_index, resolved_label)

	return payload


func _resolve_checkpoint_sector_index(chapter_data: Dictionary, checkpoint_data: Dictionary) -> int:
	if checkpoint_data.has("sector_index"):
		return maxi(0, int(checkpoint_data.get("sector_index", 0)))
	var cp_id: String = str(checkpoint_data.get("checkpoint_id", "")).strip_edges()
	var raw_cps: Variant = chapter_data.get("checkpoints", [])
	if not cp_id.is_empty() and raw_cps is Array:
		for cp_v in (raw_cps as Array):
			if cp_v is Dictionary and str((cp_v as Dictionary).get("id", "")).strip_edges() == cp_id:
				return maxi(0, int((cp_v as Dictionary).get("sector_index", 0)))
	var raw_objs: Variant = chapter_data.get("objectives", [])
	var obj_idx: int = int(checkpoint_data.get("objective_index", 0))
	if raw_objs is Array and obj_idx >= 0 and obj_idx < (raw_objs as Array).size():
		var obj_v: Variant = (raw_objs as Array)[obj_idx]
		if obj_v is Dictionary:
			var od: Dictionary = obj_v as Dictionary
			if od.has("sector_index"):
				return maxi(0, int(od.get("sector_index", 0)))
			var s_arr: Variant = od.get("sector_indices", [])
			if s_arr is Array and not (s_arr as Array).is_empty():
				return maxi(0, int((s_arr as Array)[0]))
	return 0


func _begin_chapter_internal(
	chapter_data: Dictionary,
	world_root: Node3D,
	level_builder: Node,
	player_ref: PlayerController,
	ballistics_ref: ProjectileBallistics,
	destructibles_map: Dictionary,
	initial_sector_index: int = 0
) -> void:
	cleanup_mission()

	_chapter_data = chapter_data.duplicate(true)
	_chapter_id = str(_chapter_data.get("chapter_id", "ch01_xa_mat_1977"))
	_world_root = world_root
	_level_builder = level_builder
	_player = player_ref
	_ballistics = ballistics_ref
	_destructibles_map = destructibles_map.duplicate()

	var container_parent: Node = _world_root if is_instance_valid(_world_root) else self
	_enemies_root = Node3D.new()
	_enemies_root.name = "MissionEnemies"
	container_parent.add_child(_enemies_root)

	_vehicles_root = Node3D.new()
	_vehicles_root.name = "MissionVehicles"
	container_parent.add_child(_vehicles_root)

	_objectives.clear()
	var raw_objs: Variant = _chapter_data.get("objectives", [])
	if raw_objs is Array:
		for item in (raw_objs as Array):
			if item is Dictionary:
				_objectives.append((item as Dictionary).duplicate(true))

	_named_checkpoints.clear()
	_checkpoints_by_id.clear()
	var raw_cps: Variant = _chapter_data.get("checkpoints", [])
	if raw_cps is Array:
		for cp_v in (raw_cps as Array):
			if cp_v is Dictionary:
				var cp_d: Dictionary = (cp_v as Dictionary).duplicate(true)
				var cp_id_str: String = str(cp_d.get("id", "")).strip_edges()
				if not cp_id_str.is_empty():
					_named_checkpoints.append(cp_d)
					_checkpoints_by_id[cp_id_str] = cp_d

	kills = 0
	headshots = 0
	squad_revives = 0
	destructibles_breached = 0
	vehicles_destroyed = 0
	elapsed_sec = 0.0
	score = 0
	rank = "B"
	_player_was_downed = false

	_combat_intensity = 0.22
	_last_emitted_intensity = -1.0
	_intensity_emit_timer = 0.0
	_recent_firefight_heat = 0.0
	_player_downed_elapsed = 0.0
	_active_objective_index = -1
	_active_objective = {}
	_active_target_pos = Vector3.ZERO
	_capture_progress = 0.0
	_last_emitted_progress = -1.0
	_pending_enemy_spawns.clear()
	_medic_hold_active = false
	_medic_hold_pending = false
	_medic_hold_pending_pos = Vector3.ZERO
	_medic_hold_elapsed = 0.0
	_medic_hold_duration = DEFAULT_MEDIC_HOLD_DURATION
	_medic_hold_actor = null
	_mission_active = true
	_mission_finished = false

	_ensure_stage_b_directors()
	_setpiece_director.configure(_chapter_data, _player, _ballistics, self)
	_sector_director.configure(_chapter_data, _player, self, _level_builder, initial_sector_index)
	_roe_sanctuary_zone.configure(_chapter_data, _player, self)

	_connect_event_bus()
	_spawn_chapter_vehicles()

	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("combat_intensity_changed", _combat_intensity)


func get_active_objective() -> Dictionary:
	if _active_objective.is_empty():
		return {}
	var res: Dictionary = _active_objective.duplicate(true)
	res["index"] = _active_objective_index
	res["total"] = _objectives.size()
	res["world_pos"] = _active_target_pos
	res["progress"] = _compute_current_objective_progress()
	res["is_completed"] = _mission_finished
	return res


func get_alive_enemy_count() -> int:
	var count: int = 0
	for en in _all_enemies:
		if is_instance_valid(en) and en.is_alive() and not en.is_in_group("range_target"):
			count += 1
	return count


func get_alive_objective_enemy_count() -> int:
	return _count_alive_objective_enemies()


func get_objective_initial_enemy_count() -> int:
	return _objective_initial_enemy_count


func get_level_builder() -> Node:
	return _level_builder


func get_active_target_pos() -> Vector3:
	return _active_target_pos


func get_stats() -> Dictionary:
	var diff: int = GameConstants.Difficulty.CUU_BINH
	var cs: Node = _state()
	if cs != null:
		var diff_v: Variant = cs.get("difficulty")
		if diff_v != null:
			diff = clampi(int(diff_v), GameConstants.Difficulty.CHIEN_SI, GameConstants.Difficulty.THUC_TE)
	var diff_mod: Dictionary = GameConstants.get_difficulty_modifiers(diff)
	return {
		"chapter_id": _chapter_id,
		"difficulty": diff,
		"difficulty_label_vi": str(diff_mod.get("label_vi", "CỰU BINH")),
		"kills": kills,
		"headshots": headshots,
		"squad_revives": squad_revives,
		"revives": squad_revives,
		"destructibles_breached": destructibles_breached,
		"destructibles": destructibles_breached,
		"vehicles_destroyed": vehicles_destroyed,
		"elapsed_sec": elapsed_sec,
		"time_sec": elapsed_sec,
		"score": score,
		"rank": rank,
	}


func get_vehicles() -> Array:
	var out: Array = []
	for veh in _vehicles_list:
		if is_instance_valid(veh):
			out.append(veh)
	return out


func get_all_enemies() -> Array:
	var out: Array = []
	for en in _all_enemies:
		if is_instance_valid(en):
			out.append(en)
	return out


func get_chapter_id() -> String:
	return _chapter_id


func get_active_objective_index() -> int:
	return _active_objective_index


func get_total_objectives() -> int:
	return _objectives.size()


func is_mission_finished() -> bool:
	return _mission_finished


func get_chapter_checkpoints() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for cp in _named_checkpoints:
		out.append(cp.duplicate(true))
	return out


func get_checkpoint_spec(checkpoint_id: String) -> Dictionary:
	var cid: String = checkpoint_id.strip_edges()
	if _checkpoints_by_id.has(cid):
		return (_checkpoints_by_id[cid] as Dictionary).duplicate(true)
	return {}


func trigger_roe_failure(reason_vi: String) -> void:
	var msg: String = reason_vi.strip_edges()
	if msg.is_empty():
		msg = "Vi phạm quy tắc tác chiến bảo vệ thường dân"
	_trigger_mission_failed(msg)


func retire_sector_enemies(sector_index: int, z_min: float, z_max: float) -> int:
	return retire_corpses_in_z_range(z_min, z_max, sector_index)


func retire_corpses_in_z_range(z_min: float, z_max: float, max_sector_index: int = -1) -> int:
	var z_lo: float = minf(z_min, z_max) - 2.0
	var z_hi: float = maxf(z_min, z_max) + 2.0
	var retired_count: int = 0
	var keep_all: Array[EnemyAIController] = []

	for en in _all_enemies:
		if not is_instance_valid(en):
			continue
		var in_z: bool = (en.global_position.z >= z_lo and en.global_position.z <= z_hi)
		var in_sec: bool = (max_sector_index >= 0 and en.sector_index <= max_sector_index)
		var should_retire: bool = false
		if not en.is_alive():
			should_retire = (in_z or in_sec)
		elif in_sec and not _objective_enemies.has(en) and not en.is_in_group("range_target"):
			# Retire living non-objective stragglers left behind in retired sectors so later sectors never starve the 14-cap
			should_retire = true

		if should_retire:
			if en.has_method("retire_corpse"):
				en.call("retire_corpse")
			else:
				_retire_enemy_safely(en)
			retired_count += 1
			continue
		keep_all.append(en)
	_all_enemies = keep_all

	if retired_count > 0 and not _objective_enemies.is_empty():
		var keep_obj: Array[EnemyAIController] = []
		for oen in _objective_enemies:
			if is_instance_valid(oen) and not oen.is_retired:
				keep_obj.append(oen)
		_objective_enemies = keep_obj

	if retired_count > 0:
		_flush_pending_objective_enemies()

	return retired_count


func force_complete_current_objective() -> void:
	if not _mission_active or _mission_finished:
		return
	if _active_objective_index < 0 or _active_objective_index >= _objectives.size():
		return

	_end_medic_hold()
	_pending_enemy_spawns.clear()

	# Cleanly retire leftover enemies from the skipped objective so waves never pile up
	for en in _objective_enemies:
		if is_instance_valid(en):
			_retire_enemy_safely(en)
	_objective_enemies.clear()

	_complete_current_objective()


func _retire_enemy_safely(en: EnemyAIController) -> void:
	if en.has_method("retire_corpse"):
		en.call("retire_corpse")
		return
	en.is_dead = true
	if is_instance_valid(en.damageable):
		en.damageable.is_dead = true
	if en.is_in_group("enemy"):
		en.remove_from_group("enemy")
	en.collision_layer = 0
	en.collision_mask = 0
	en.set_physics_process(false)
	en.set_process(false)
	en.visible = false
	en.queue_free()


func cleanup_mission() -> void:
	_disconnect_event_bus()
	_end_medic_hold()
	_clear_setpiece_fire_light()
	if is_instance_valid(_setpiece_director):
		_setpiece_director.reset()
	if is_instance_valid(_sector_director):
		_sector_director.reset()
	if is_instance_valid(_roe_sanctuary_zone):
		_roe_sanctuary_zone.reset()
	_mission_active = false
	_mission_finished = false
	_restoring_checkpoint = false
	_checkpoint_saved_for_obj_idx = -1
	_active_objective_index = -1
	_active_objective = {}
	_active_target_pos = Vector3.ZERO
	_capture_progress = 0.0
	_last_emitted_progress = -1.0
	_player_downed_elapsed = 0.0
	_pending_enemy_spawns.clear()
	_named_checkpoints.clear()
	_checkpoints_by_id.clear()

	for en in _all_enemies:
		if is_instance_valid(en):
			_retire_enemy_safely(en)
	_all_enemies.clear()
	_objective_enemies.clear()

	for veh in _vehicles_list:
		if is_instance_valid(veh):
			veh.is_dead = true
			if is_instance_valid(veh.damageable):
				veh.damageable.is_dead = true
			veh.set_physics_process(false)
			veh.set_process(false)
			veh.visible = false
			veh.queue_free()
	_vehicles_list.clear()
	_vehicles_map.clear()

	if is_instance_valid(_enemies_root):
		_enemies_root.queue_free()
	_enemies_root = null

	if is_instance_valid(_vehicles_root):
		_vehicles_root.queue_free()
	_vehicles_root = null

	_objectives.clear()
	_destructibles_map.clear()
	_chapter_data.clear()
	_world_root = null
	_level_builder = null
	_player = null
	_ballistics = null


# ==============================================================================
# MAIN LOOP: OBJECTIVES, INTENSITY, FLARES & DEFEAT EVALUATION
# ==============================================================================

func _process(delta: float) -> void:
	_update_setpiece_fire_light(delta)
	if not _mission_active or _mission_finished:
		return

	elapsed_sec += delta
	_recent_firefight_heat = maxf(_recent_firefight_heat - delta * 0.18, 0.0)

	if _evaluate_defeat(delta):
		return

	_flush_pending_objective_enemies()
	_update_active_objective(delta)
	_update_combat_intensity(delta)


func _update_active_objective(delta: float) -> void:
	if _active_objective.is_empty():
		return

	if _medic_hold_pending and not _medic_hold_active:
		if _is_player_within_medic_hold_range(_medic_hold_pending_pos):
			_medic_hold_pending = false
			_begin_medic_hold(_active_objective)

	var obj_id: String = str(_active_objective.get("id", "obj_%d" % _active_objective_index))
	var obj_type: String = str(_active_objective.get("type", "clear_wave")).strip_edges().to_lower()
	var title: String = str(_active_objective.get("title", "Muc tieu chien dau"))
	var subtitle: String = str(_active_objective.get("subtitle", ""))

	var completed: bool = false
	var progress: float = 0.0

	match obj_type:
		"clear_wave":
			var alive: int = _count_alive_objective_enemies()
			var denom: int = maxi(_objective_initial_enemy_count, 1)
			progress = clampf(1.0 - (float(alive) / float(denom)), 0.0, 1.0)
			if alive <= 0:
				completed = true

		"destroy_prop":
			var prop_id: String = str(_active_objective.get("target_prop_id", ""))
			var prop: DestructibleProp = _resolve_target_prop(prop_id)
			if is_instance_valid(prop):
				_active_target_prop_existed = true
				if prop.is_breached():
					progress = 1.0
					completed = true
				else:
					_active_target_pos = prop.global_position
					progress = clampf(1.0 - prop.get_hp_ratio(), 0.0, 0.99)
			elif _active_target_prop_existed:
				progress = 1.0
				completed = true
			else:
				# Fallback if level_builder/prop was not spawned in standalone test: track wave enemies
				var alive_p: int = _count_alive_objective_enemies()
				var denom_p: int = maxi(_objective_initial_enemy_count, 1)
				progress = clampf(1.0 - (float(alive_p) / float(denom_p)), 0.0, 1.0)
				if alive_p <= 0:
					completed = true

		"destroy_vehicle":
			var veh_id: String = str(_active_objective.get("target_vehicle_id", ""))
			var veh: VehicleController = _resolve_target_vehicle(veh_id)
			if is_instance_valid(veh):
				_active_target_vehicle_existed = true
				if not veh.is_alive():
					progress = 1.0
					completed = true
				else:
					_active_target_pos = veh.global_position
					progress = clampf(1.0 - veh.get_hp_ratio(), 0.0, 0.99)
			elif _active_target_vehicle_existed:
				progress = 1.0
				completed = true
			else:
				var alive_v: int = _count_alive_objective_enemies()
				var denom_v: int = maxi(_objective_initial_enemy_count, 1)
				progress = clampf(1.0 - (float(alive_v) / float(denom_v)), 0.0, 1.0)
				if alive_v <= 0:
					completed = true

		"capture_zone":
			var cap_rad: float = maxf(float(_active_objective.get("capture_radius", DEFAULT_CAPTURE_RADIUS)), 2.5)
			var cap_time: float = maxf(float(_active_objective.get("capture_time", DEFAULT_CAPTURE_TIME)), 0.5)
			var player_in_zone: bool = false
			if is_instance_valid(_player) and not _player.is_downed:
				var dx: float = _player.global_position.x - _active_target_pos.x
				var dz: float = _player.global_position.z - _active_target_pos.z
				var horiz_dist: float = sqrt(dx * dx + dz * dz)
				player_in_zone = horiz_dist <= cap_rad

			var nearby_enemies: int = _count_nearby_objective_enemies(_active_target_pos, maxf(cap_rad + 12.0, 22.0))
			if player_in_zone and nearby_enemies <= 1:
				_capture_progress = clampf(_capture_progress + (delta / cap_time), 0.0, 1.0)

			progress = _capture_progress
			if _capture_progress >= 1.0:
				completed = true

		"protect_medic_hold", "hold_medic":
			var player_alive: bool = (not is_instance_valid(_player)) or (not _player.is_downed)
			var medic_alive: bool = (not is_instance_valid(_medic_hold_actor)) or _medic_hold_actor.is_alive()
			if _medic_hold_active and player_alive and medic_alive:
				_medic_hold_elapsed = minf(_medic_hold_elapsed + delta, _medic_hold_duration)
			progress = clampf(_medic_hold_elapsed / maxf(_medic_hold_duration, 0.1), 0.0, 1.0)
			if _medic_hold_elapsed >= _medic_hold_duration:
				completed = true

		_:
			var alive_fb: int = _count_alive_objective_enemies()
			progress = 1.0 if alive_fb <= 0 else 0.0
			completed = (alive_fb <= 0)

	if completed:
		_complete_current_objective()
		return

	var pos_moved: bool = _active_target_pos.distance_squared_to(_last_emitted_target_pos) >= 1.0
	if absf(progress - _last_emitted_progress) >= 0.03 or pos_moved:
		_last_emitted_progress = progress
		_last_emitted_target_pos = _active_target_pos
		var eb: Node = _eb()
		if eb != null:
			eb.emit_signal("objective_updated", obj_id, title, subtitle, _active_target_pos, progress, false)


func _activate_objective(idx: int) -> void:
	if idx < 0 or idx >= _objectives.size():
		_finish_mission_victory()
		return

	_end_medic_hold()
	_pending_enemy_spawns.clear()
	_active_objective_index = idx
	_active_objective = _objectives[idx]
	_capture_progress = 0.0
	_last_emitted_progress = 0.0
	_active_target_prop_existed = false
	_active_target_vehicle_existed = false
	_objective_enemies.clear()

	# Sync SectorDirector forward if objective explicitly targets a later sector
	if is_instance_valid(_sector_director) and _sector_director.is_streaming_active():
		var obj_sec: int = -1
		if _active_objective.has("sector_index"):
			obj_sec = int(_active_objective.get("sector_index", 0))
		elif _active_objective.has("sector_indices"):
			var raw_s_arr: Variant = _active_objective.get("sector_indices", [])
			if raw_s_arr is Array and not (raw_s_arr as Array).is_empty():
				obj_sec = int((raw_s_arr as Array)[0])
		if obj_sec > _sector_director.get_active_sector_index():
			if _restoring_checkpoint:
				_sector_director.sync_sector_for_checkpoint(obj_sec)
			else:
				_sector_director.activate_sector(obj_sec, false)

	var obj_id: String = str(_active_objective.get("id", "obj_%d" % idx))
	var obj_type: String = str(_active_objective.get("type", "clear_wave")).strip_edges().to_lower()
	var title: String = str(_active_objective.get("title", "Muc tieu %d" % (idx + 1)))
	var subtitle: String = str(_active_objective.get("subtitle", ""))

	var raw_target: Vector3 = _arr_to_vec3(_active_objective.get("target_pos", [0.0, 0.0, 0.0]), Vector3.ZERO)
	_active_target_pos = _ground_point(raw_target, 0.0)

	# Snap target marker to prop or vehicle if target_pos was omitted
	var prop_id: String = str(_active_objective.get("target_prop_id", ""))
	if prop_id != "":
		var prop: DestructibleProp = _resolve_target_prop(prop_id)
		if is_instance_valid(prop):
			_active_target_prop_existed = true
			_active_target_pos = prop.global_position

	var veh_id: String = str(_active_objective.get("target_vehicle_id", ""))
	if veh_id != "":
		var veh: VehicleController = _resolve_target_vehicle(veh_id)
		if is_instance_valid(veh):
			_active_target_vehicle_existed = true
			_active_target_pos = veh.global_position

	_last_emitted_target_pos = _active_target_pos

	# Gate Sector 5B Medic Protection Hold on player XZ proximity (<= 28m) so DUNG-33 never teleports ahead into uncleared Sector 5
	var medic_prot_sec: float = float(_active_objective.get("medic_protection_sec", 0.0))
	if obj_type == "protect_medic_hold" or obj_type == "hold_medic" or medic_prot_sec > 0.0:
		var raw_mpos: Vector3 = _arr_to_vec3(_active_objective.get("medic_pos", _active_objective.get("target_pos", [0.0, 0.0, 0.0])), _active_target_pos)
		_medic_hold_pending_pos = _ground_point(raw_mpos, 0.06)
		if _is_player_within_medic_hold_range(_medic_hold_pending_pos):
			_begin_medic_hold(_active_objective)
		else:
			_medic_hold_pending = true

	# Spawn enemies for this objective wave (respecting SectorDirector live enemy cap <= 14)
	var planned_enemy_count: int = 0
	var enemies_spec: Variant = _active_objective.get("enemies", [])
	if enemies_spec is Array:
		var e_arr: Array = enemies_spec as Array
		for i in range(e_arr.size()):
			var item: Variant = e_arr[i]
			if item is Dictionary:
				planned_enemy_count += 1
				_spawn_objective_enemy(item as Dictionary, obj_id, i)

	_objective_initial_enemy_count = maxi(planned_enemy_count, _objective_enemies.size())

	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("objective_updated", obj_id, title, subtitle, _active_target_pos, 0.0, false)

	_emit_radio_spec(_active_objective.get("radio_on_start", null), 2)

	if is_instance_valid(_setpiece_director):
		_setpiece_director.evaluate_event("objective_start", obj_id)

	# Auto-save Mid-Mission Checkpoint whenever advancing to a subsequent objective during normal play
	# (Skip when restoring from a checkpoint or if an objective_start setpiece already saved one)
	if idx > 0 and not _restoring_checkpoint and _checkpoint_saved_for_obj_idx != idx:
		var named_cp: Dictionary = _find_checkpoint_for_objective(idx)
		var auto_cp_id: String = str(named_cp.get("id", "cp_%s_%s" % [_chapter_id, obj_id])).strip_edges()
		var auto_cp_lbl: String = str(named_cp.get("label_vi", title)).strip_edges()
		if auto_cp_id.is_empty():
			auto_cp_id = "cp_%s_%s" % [_chapter_id, obj_id]
		if auto_cp_lbl.is_empty():
			auto_cp_lbl = title
		save_checkpoint(auto_cp_id, auto_cp_lbl)


func _complete_current_objective() -> void:
	if _active_objective.is_empty():
		return

	_end_medic_hold()
	var obj_id: String = str(_active_objective.get("id", "obj_%d" % _active_objective_index))
	var title: String = str(_active_objective.get("title", "Muc tieu"))
	var subtitle: String = str(_active_objective.get("subtitle", ""))
	var setpiece_id: String = str(_active_objective.get("setpiece_id", ""))
	var setpiece_desc: String = str(_active_objective.get("setpiece_desc", title))

	score += 500

	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("objective_updated", obj_id, title, subtitle, _active_target_pos, 1.0, true)

	_emit_radio_spec(_active_objective.get("radio_on_complete", null), 2)

	if is_instance_valid(_setpiece_director):
		_setpiece_director.evaluate_event("objective_complete", obj_id)

	if setpiece_id != "":
		var already_ran: bool = is_instance_valid(_setpiece_director) and _setpiece_director.has_triggered(setpiece_id)
		if not already_ran:
			_execute_setpiece(setpiece_id, setpiece_desc)

	var next_idx: int = _active_objective_index + 1
	if next_idx < _objectives.size():
		_activate_objective(next_idx)
	else:
		_finish_mission_victory()


func _finish_mission_victory() -> void:
	if _mission_finished:
		return
	_mission_finished = true
	_mission_active = false

	# Time & combat efficiency bonuses
	var time_bonus: int = maxi(0, int(round((480.0 - elapsed_sec) * 2.0)))
	var survival_bonus: int = 300 if not _player_was_downed else 0
	score += time_bonus + survival_bonus

	if score >= 2600:
		rank = "S"
	elif score >= 1500:
		rank = "A"
	else:
		rank = "B"

	var final_stats: Dictionary = get_stats()

	var cs: Node = _state()
	if cs != null:
		if cs.has_method("clear_active_checkpoint"):
			cs.call("clear_active_checkpoint", true)
		if cs.has_method("record_chapter_victory"):
			cs.call("record_chapter_victory", _chapter_id, final_stats)

	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("combat_intensity_changed", 0.15)
		eb.emit_signal("mission_completed", _chapter_id, final_stats)


func _evaluate_defeat(delta: float) -> bool:
	if not is_instance_valid(_player):
		return false

	if not _player.is_downed:
		_player_downed_elapsed = 0.0
		return false

	_player_was_downed = true
	_player_downed_elapsed += delta

	var living_squad: int = 0
	var rescuer_close: bool = false
	var tree: SceneTree = get_tree()
	if tree != null:
		for n in tree.get_nodes_in_group("squad"):
			if not is_instance_valid(n):
				continue
			var is_d: bool = bool(n.get("is_downed")) if n.get("is_downed") != null else false
			var is_k: bool = bool(n.get("is_dead")) if n.get("is_dead") != null else false
			if not is_d and not is_k:
				living_squad += 1
				if n is Node3D:
					var dist_p: float = (n as Node3D).global_position.distance_to(_player.global_position)
					if dist_p <= 4.5:
						rescuer_close = true

	if living_squad <= 0:
		_trigger_mission_failed("Tieu doi 3 da mat kha nang chien dau")
		return true

	if _player_downed_elapsed > DOWNED_NO_RESCUER_TIMEOUT and not rescuer_close:
		_trigger_mission_failed("Tieu doi 3 da mat kha nang chien dau")
		return true

	if _player_downed_elapsed > DOWNED_NO_RESCUER_TIMEOUT + 8.0:
		_trigger_mission_failed("Tieu doi 3 da mat kha nang chien dau")
		return true

	return false


func _trigger_mission_failed(reason: String) -> void:
	if _mission_finished:
		return
	_mission_finished = true
	_mission_active = false

	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("combat_intensity_changed", 0.12)
		eb.emit_signal("mission_failed", _chapter_id, reason)


func _update_combat_intensity(delta: float) -> void:
	var alive_count: int = 0
	var engaged_count: int = 0
	var player_pos: Vector3 = _player.global_position if is_instance_valid(_player) else Vector3.ZERO

	for en in _all_enemies:
		if not is_instance_valid(en) or not en.is_alive():
			continue
		alive_count += 1
		var st: int = en.get_ai_state()
		if (
			st == EnemyAIController.AIState.ENGAGE
			or st == EnemyAIController.AIState.FLANK
			or st == EnemyAIController.AIState.SUPPRESSED
			or st == EnemyAIController.AIState.SEEK_COVER
			or st == EnemyAIController.AIState.IN_COVER
		):
			engaged_count += 1
		elif is_instance_valid(_player) and en.global_position.distance_to(player_pos) <= 38.0:
			engaged_count += 1

	var enemy_vehicles_alive: int = 0
	for veh in _vehicles_list:
		if is_instance_valid(veh) and veh.is_alive() and veh.get_faction() == GameConstants.FACTION_KR:
			enemy_vehicles_alive += 1

	var player_sup: float = _player.suppression if is_instance_valid(_player) else 0.0

	var target: float = 0.20
	if alive_count > 0 or enemy_vehicles_alive > 0 or _recent_firefight_heat > 0.05:
		target = 0.28
		target += clampf(float(engaged_count) * 0.12, 0.0, 0.42)
		target += float(enemy_vehicles_alive) * 0.16
		target += clampf(_recent_firefight_heat * 0.35, 0.0, 0.32)
		target += clampf(player_sup * 0.28, 0.0, 0.22)
		target = clampf(target, 0.20, 0.95)

	var rate: float = 0.65 if target > _combat_intensity else 0.28
	_combat_intensity = move_toward(_combat_intensity, target, delta * rate)

	_intensity_emit_timer -= delta
	if _intensity_emit_timer <= 0.0 and absf(_combat_intensity - _last_emitted_intensity) >= 0.03:
		_intensity_emit_timer = INTENSITY_EMIT_INTERVAL
		_last_emitted_intensity = _combat_intensity
		var eb: Node = _eb()
		if eb != null:
			eb.emit_signal("combat_intensity_changed", _combat_intensity)


func _spawn_tower_collapse_fire_light(ground_anchor: Vector3) -> void:
	_clear_setpiece_fire_light()
	var host: Node = _world_root if is_instance_valid(_world_root) else self
	var light: OmniLight3D = OmniLight3D.new()
	light.name = "TowerCollapseFireGlow"
	light.light_color = Color(1.0, 0.48, 0.16)
	light.light_energy = 5.2
	light.omni_range = 38.0
	light.omni_attenuation = 1.15
	light.shadow_enabled = false
	light.position = Vector3(ground_anchor.x, ground_anchor.y + 3.2, ground_anchor.z)
	host.add_child(light)
	_setpiece_fire_light = light
	_setpiece_fire_duration = 3.5
	_setpiece_fire_timer = 7.5


func _update_setpiece_fire_light(delta: float) -> void:
	if not is_instance_valid(_setpiece_fire_light):
		_setpiece_fire_light = null
		_setpiece_fire_timer = 0.0
		return
	_setpiece_fire_timer -= delta
	if _setpiece_fire_timer <= 0.0:
		_clear_setpiece_fire_light()
		return
	var elapsed_fire: float = 7.5 - _setpiece_fire_timer
	var flicker: float = 0.88 + 0.12 * sin(elapsed_fire * 21.0)
	if elapsed_fire <= _setpiece_fire_duration:
		# 3.5s bright natural wood fire illuminating border gate retreat (Zero Parachute Flares)
		var t_fire: float = clampf(elapsed_fire / maxf(_setpiece_fire_duration, 0.1), 0.0, 1.0)
		_setpiece_fire_light.omni_range = lerpf(38.0, 14.0, t_fire * t_fire)
		_setpiece_fire_light.light_energy = lerpf(5.2, 2.0, t_fire) * flicker
	else:
		# Soft dying ember glow (10m radius) before extinguishing cleanly
		var t_ember: float = clampf((elapsed_fire - _setpiece_fire_duration) / 4.0, 0.0, 1.0)
		_setpiece_fire_light.omni_range = lerpf(10.0, 4.0, t_ember)
		_setpiece_fire_light.light_energy = lerpf(1.6, 0.0, t_ember) * flicker


func _clear_setpiece_fire_light() -> void:
	if is_instance_valid(_setpiece_fire_light):
		var parent_n: Node = _setpiece_fire_light.get_parent()
		if parent_n != null:
			parent_n.remove_child(_setpiece_fire_light)
		_setpiece_fire_light.queue_free()
	_setpiece_fire_light = null
	_setpiece_fire_timer = 0.0


func _execute_setpiece(setpiece_id: String, description: String) -> void:
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("setpiece_triggered", setpiece_id, description)

	# Cinematic battlefield feedback for major campaign setpieces (Zero Parachute Flares)
	if is_instance_valid(_player):
		_player.apply_camera_shake(0.28)

	var sp_lower: String = setpiece_id.to_lower()
	if sp_lower.contains("watchtower") or sp_lower.contains("tower_collapse"):
		_spawn_tower_collapse_fire_light(_active_target_pos)
	if (sp_lower.contains("barrage") or sp_lower.contains("artillery") or sp_lower.contains("breach")) and is_instance_valid(_ballistics):
		# Distant dramatic off-target atmospheric artillery shell so setpiece feels alive
		var safe_offset: Vector3 = Vector3(randf_range(-16.0, 16.0), 0.0, -24.0)
		var shell_pt: Vector3 = _ground_point(_active_target_pos + safe_offset, 0.0)
		if not is_instance_valid(_player) or shell_pt.distance_to(_player.global_position) > 16.0:
			_ballistics.spawn_artillery_shell(shell_pt, 1.5, 90.0, 6.5, "Phao binh chi vien")


# ==============================================================================
# SPAWNING: VEHICLES & ENEMIES
# ==============================================================================

func _spawn_chapter_vehicles() -> void:
	if not is_instance_valid(_vehicles_root):
		return
	var raw_vehs: Variant = _chapter_data.get("vehicles", [])
	if not (raw_vehs is Array):
		return

	var v_arr: Array = raw_vehs as Array
	for idx in range(v_arr.size()):
		var item: Variant = v_arr[idx]
		if not (item is Dictionary):
			continue
		var spec: Dictionary = item as Dictionary
		var veh_id: String = str(spec.get("id", spec.get("vehicle_id", "veh_%d" % idx)))
		var veh_type: String = str(spec.get("type", spec.get("vehicle_type", "tank_t54")))
		var veh_faction: String = str(spec.get("faction", GameConstants.FACTION_VN))
		var raw_pos: Vector3 = _arr_to_vec3(spec.get("pos", spec.get("position", spec.get("spawn_pos", [0.0, 0.0, 0.0]))), Vector3.ZERO)
		var spawn_pos: Vector3 = _ground_point(raw_pos, 0.06)
		var yaw_deg: float = float(spec.get("yaw_deg", spec.get("rot_y", spec.get("rotation_y", 0.0))))

		var grounded_wps: Array = []
		var raw_wps: Variant = spec.get("waypoints", spec.get("route", []))
		if raw_wps is Array:
			for wp_item in (raw_wps as Array):
				var wp_v: Vector3 = _arr_to_vec3(wp_item, Vector3.ZERO)
				grounded_wps.append(_ground_point(wp_v, 0.05))

		var veh: VehicleController = VehicleController.new()
		veh.name = "Vehicle_" + veh_id
		_vehicles_root.add_child(veh)
		veh.global_position = spawn_pos
		veh.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
		veh.configure_vehicle(veh_id, veh_type, veh_faction, grounded_wps, _ballistics)

		_vehicles_map[veh_id] = veh
		_vehicles_list.append(veh)


func _get_live_enemy_cap() -> int:
	if is_instance_valid(_sector_director):
		return mini(maxi(_sector_director.get_enemy_cap(), 1), GameConstants.STAGE_B_SECTOR_ENEMY_CAP)
	return GameConstants.STAGE_B_SECTOR_ENEMY_CAP


func _resolve_enemy_spawn_pos(spec: Dictionary) -> Vector3:
	var raw_pos: Vector3 = _arr_to_vec3(spec.get("pos", spec.get("position", [0.0, 0.0, 0.0])), Vector3.ZERO)
	var ground_y: float = _sample_terrain_y(raw_pos.x, raw_pos.z)
	# Preserve intentional vertical elevation (watchtower / stilt house balcony) above terrain
	var final_y: float = (ground_y + raw_pos.y) if raw_pos.y > 0.35 else (ground_y + 0.06)
	return Vector3(raw_pos.x, final_y, raw_pos.z)


func _find_alive_enemy_near(spawn_pos: Vector3, max_horiz_dist: float = 0.85) -> EnemyAIController:
	var max_sq: float = max_horiz_dist * max_horiz_dist
	for en in _all_enemies:
		if not is_instance_valid(en) or not en.is_alive():
			continue
		var dx: float = en.global_position.x - spawn_pos.x
		var dz: float = en.global_position.z - spawn_pos.z
		if (dx * dx + dz * dz) <= max_sq and absf(en.global_position.y - spawn_pos.y) <= 1.25:
			return en
	return null


func spawn_sector_enemy(spec: Dictionary, sector_index: int, sector_id: String, idx: int = 0) -> EnemyAIController:
	if not is_instance_valid(_enemies_root):
		return null
	var spawn_pos: Vector3 = _resolve_enemy_spawn_pos(spec)
	var existing: EnemyAIController = _find_alive_enemy_near(spawn_pos, 0.85)
	if is_instance_valid(existing):
		return existing
	if get_alive_enemy_count() >= _get_live_enemy_cap():
		return null
	return _instantiate_enemy_from_spec(spec, sector_id, idx, sector_index, false)


func _spawn_objective_enemy(spec: Dictionary, obj_id: String, idx: int) -> void:
	if not is_instance_valid(_enemies_root):
		return

	var raw_pos: Vector3 = _arr_to_vec3(spec.get("pos", spec.get("position", [0.0, 0.0, 0.0])), Vector3.ZERO)
	var spawn_pos: Vector3 = _resolve_enemy_spawn_pos(spec)
	var existing: EnemyAIController = _find_alive_enemy_near(spawn_pos, 0.85)
	if is_instance_valid(existing):
		if not _objective_enemies.has(existing):
			_objective_enemies.append(existing)
		return

	var sec_idx: int = int(spec.get("sector_index", -1))
	if sec_idx < 0:
		if is_instance_valid(_sector_director) and _sector_director.is_streaming_active():
			sec_idx = _sector_director.get_sector_index_for_z(raw_pos.z)
		else:
			sec_idx = 0

	if get_alive_enemy_count() >= _get_live_enemy_cap():
		_pending_enemy_spawns.append({
			"spec": spec.duplicate(true),
			"obj_id": obj_id,
			"idx": idx,
			"sector_index": sec_idx,
		})
		return

	_instantiate_enemy_from_spec(spec, obj_id, idx, sec_idx, true)


func _instantiate_enemy_from_spec(
	spec: Dictionary,
	prefix_id: String,
	idx: int,
	sector_idx: int,
	add_to_objective: bool
) -> EnemyAIController:
	if not is_instance_valid(_enemies_root):
		return null

	var e_id: String = str(spec.get("id", "%s_kr_%02d" % [prefix_id, idx]))
	var arch_id: String = str(spec.get("archetype", spec.get("type", spec.get("role", "kr_rifleman"))))
	var spawn_pos: Vector3 = _resolve_enemy_spawn_pos(spec)
	var yaw_deg: float = float(spec.get("yaw_deg", spec.get("rot_y", spec.get("rotation_y", 0.0))))

	var enemy: EnemyAIController = EnemyAIController.new()
	enemy.name = "Enemy_" + e_id
	enemy.sector_index = maxi(sector_idx, 0)
	_enemies_root.add_child(enemy)
	enemy.global_position = spawn_pos
	enemy.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	enemy.configure_enemy(e_id, arch_id, _ballistics, spawn_pos)
	if is_instance_valid(_level_builder) and enemy.has_method("set_level_builder"):
		enemy.set_level_builder(_level_builder)

	if add_to_objective:
		_objective_enemies.append(enemy)
	_all_enemies.append(enemy)
	return enemy


func _flush_pending_objective_enemies() -> void:
	if _pending_enemy_spawns.is_empty() or not is_instance_valid(_enemies_root):
		return
	var cap: int = _get_live_enemy_cap()
	while not _pending_enemy_spawns.is_empty():
		var entry: Dictionary = _pending_enemy_spawns[0] as Dictionary
		var spec: Dictionary = entry.get("spec", {}) as Dictionary
		var existing: EnemyAIController = _find_alive_enemy_near(_resolve_enemy_spawn_pos(spec), 0.85)
		if is_instance_valid(existing):
			_pending_enemy_spawns.pop_front()
			if not _objective_enemies.has(existing):
				_objective_enemies.append(existing)
			continue
		if get_alive_enemy_count() >= cap:
			break
		_pending_enemy_spawns.pop_front()
		var obj_id: String = str(entry.get("obj_id", "obj"))
		var idx: int = int(entry.get("idx", 0))
		var sec_idx: int = int(entry.get("sector_index", 0))
		_instantiate_enemy_from_spec(spec, obj_id, idx, sec_idx, true)


func _is_player_within_medic_hold_range(medic_pos: Vector3) -> bool:
	if not is_instance_valid(_player):
		return true
	var dx: float = _player.global_position.x - medic_pos.x
	var dz: float = _player.global_position.z - medic_pos.z
	return (dx * dx + dz * dz) <= (MEDIC_HOLD_PROXIMITY_RADIUS * MEDIC_HOLD_PROXIMITY_RADIUS)


func _begin_medic_hold(obj_dict: Dictionary) -> void:
	_end_medic_hold()
	_medic_hold_pending = false
	_medic_hold_active = true
	_medic_hold_elapsed = 0.0
	_medic_hold_duration = maxf(
		float(obj_dict.get("medic_protection_sec", obj_dict.get("hold_duration", obj_dict.get("capture_time", DEFAULT_MEDIC_HOLD_DURATION)))),
		1.0
	)
	_medic_hold_actor = null

	var raw_mpos: Vector3 = _arr_to_vec3(obj_dict.get("medic_pos", obj_dict.get("target_pos", [0.0, 0.0, 0.0])), _active_target_pos)
	var medic_pos: Vector3 = _ground_point(raw_mpos, 0.06)
	var medic_yaw: float = float(obj_dict.get("medic_yaw_deg", 0.0))
	var medic_clip: String = str(obj_dict.get("medic_clip", "treat_wounded_kneel")).strip_edges()
	var medic_callsign: String = str(obj_dict.get("medic_callsign", "DUNG-33")).strip_edges().to_upper()

	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var chosen: SquadAIController = null
	for n in tree.get_nodes_in_group("squad"):
		if not (n is SquadAIController) or not is_instance_valid(n):
			continue
		var sq: SquadAIController = n as SquadAIController
		if not sq.is_alive():
			continue
		if sq.callsign.to_upper() == medic_callsign or sq.member_id == "dung_33" or sq.role == GameConstants.ROLE_ENGINEER_MEDIC:
			chosen = sq
			break
	if is_instance_valid(chosen) and chosen.has_method("enter_cinematic_act"):
		chosen.enter_cinematic_act(medic_clip, medic_pos, medic_yaw)
		_medic_hold_actor = chosen


func _end_medic_hold() -> void:
	if is_instance_valid(_medic_hold_actor) and _medic_hold_actor.has_method("exit_cinematic_act"):
		_medic_hold_actor.exit_cinematic_act()
	_medic_hold_actor = null
	_medic_hold_active = false
	_medic_hold_pending = false
	_medic_hold_pending_pos = Vector3.ZERO
	_medic_hold_elapsed = 0.0


func _find_checkpoint_for_objective(obj_idx: int) -> Dictionary:
	for cp in _named_checkpoints:
		if int(cp.get("objective_index", -1)) == obj_idx:
			return cp
	return {}


# ==============================================================================
# EVENTBUS HANDLERS (STATS & FIREFIGHT HEAT)
# ==============================================================================

func _connect_event_bus() -> void:
	if _signals_connected:
		return
	var eb: Node = _eb()
	if eb == null:
		return
	var pairs: Array = [
		["enemy_killed", _on_enemy_killed],
		["kill_feed_entry", _on_kill_feed_entry],
		["squad_member_revived", _on_squad_member_revived],
		["destructible_breached", _on_destructible_breached],
		["vehicle_destroyed", _on_vehicle_destroyed],
		["weapon_fired", _on_weapon_fired],
		["explosion_occurred", _on_explosion_occurred],
	]
	for p_item in pairs:
		var p: Array = p_item as Array
		var sig_name: String = str(p[0])
		var cb: Callable = p[1] as Callable
		if eb.has_signal(sig_name) and not eb.is_connected(sig_name, cb):
			eb.connect(sig_name, cb)
	_signals_connected = true


func _disconnect_event_bus() -> void:
	if not _signals_connected:
		return
	var eb: Node = _eb()
	if eb != null and is_instance_valid(eb):
		var pairs: Array = [
			["enemy_killed", _on_enemy_killed],
			["kill_feed_entry", _on_kill_feed_entry],
			["squad_member_revived", _on_squad_member_revived],
			["destructible_breached", _on_destructible_breached],
			["vehicle_destroyed", _on_vehicle_destroyed],
			["weapon_fired", _on_weapon_fired],
			["explosion_occurred", _on_explosion_occurred],
		]
		for p_item in pairs:
			var p: Array = p_item as Array
			var sig_name: String = str(p[0])
			var cb: Callable = p[1] as Callable
			if eb.has_signal(sig_name) and eb.is_connected(sig_name, cb):
				eb.disconnect(sig_name, cb)
	_signals_connected = false


func _on_enemy_killed(_enemy_id: String, _enemy_role: String, _world_pos: Vector3, by_player: bool) -> void:
	if not _mission_active or _mission_finished:
		return
	kills += 1
	score += 120 if by_player else 60
	_recent_firefight_heat = clampf(_recent_firefight_heat + 0.18, 0.0, 1.5)
	_flush_pending_objective_enemies()


func _on_kill_feed_entry(_killer_name: String, _victim_name: String, _weapon_name: String, is_headshot: bool) -> void:
	if not _mission_active or _mission_finished:
		return
	if is_headshot:
		headshots += 1
		score += 65


func _on_squad_member_revived(_member_id: String, _callsign: String) -> void:
	if not _mission_active or _mission_finished:
		return
	squad_revives += 1
	score += 200


func _on_destructible_breached(_prop_id: String, _prop_type: String, _world_pos: Vector3) -> void:
	if not _mission_active or _mission_finished:
		return
	destructibles_breached += 1
	score += 140
	_recent_firefight_heat = clampf(_recent_firefight_heat + 0.25, 0.0, 1.5)


func _on_vehicle_destroyed(_vehicle_id: String, faction: String, _world_pos: Vector3) -> void:
	if not _mission_active or _mission_finished:
		return
	if faction == GameConstants.FACTION_KR:
		vehicles_destroyed += 1
		score += 450
	_recent_firefight_heat = clampf(_recent_firefight_heat + 0.45, 0.0, 1.5)


func _on_weapon_fired(_weapon_id: String, _muzzle_pos: Vector3, _direction: Vector3, _is_player: bool) -> void:
	if not _mission_active or _mission_finished:
		return
	_recent_firefight_heat = clampf(_recent_firefight_heat + 0.05, 0.0, 1.5)


func _on_explosion_occurred(_world_pos: Vector3, _radius: float, intensity: float, _damage_type: int) -> void:
	if not _mission_active or _mission_finished:
		return
	_recent_firefight_heat = clampf(_recent_firefight_heat + 0.30 * clampf(intensity, 0.4, 2.0), 0.0, 1.5)


# ==============================================================================
# INTERNAL HELPERS
# ==============================================================================

func _count_alive_objective_enemies() -> int:
	var alive: int = _pending_enemy_spawns.size()
	for en in _objective_enemies:
		if is_instance_valid(en) and en.is_alive() and not en.is_in_group("range_target"):
			alive += 1
	return alive


func _count_nearby_objective_enemies(center: Vector3, radius: float) -> int:
	var r_sq: float = radius * radius
	var nearby: int = 0
	for en in _objective_enemies:
		if not is_instance_valid(en) or not en.is_alive() or en.is_in_group("range_target"):
			continue
		var dx: float = en.global_position.x - center.x
		var dz: float = en.global_position.z - center.z
		if (dx * dx + dz * dz) <= r_sq:
			nearby += 1
	return nearby


func _compute_current_objective_progress() -> float:
	if _active_objective.is_empty():
		return 1.0 if _mission_finished else 0.0
	var obj_type: String = str(_active_objective.get("type", "clear_wave")).strip_edges().to_lower()
	match obj_type:
		"clear_wave":
			var denom: int = maxi(_objective_initial_enemy_count, 1)
			return clampf(1.0 - (float(_count_alive_objective_enemies()) / float(denom)), 0.0, 1.0)
		"destroy_prop":
			var prop: DestructibleProp = _resolve_target_prop(str(_active_objective.get("target_prop_id", "")))
			if prop == null or not is_instance_valid(prop) or prop.is_breached():
				return 1.0
			return clampf(1.0 - prop.get_hp_ratio(), 0.0, 0.99)
		"destroy_vehicle":
			var veh: VehicleController = _resolve_target_vehicle(str(_active_objective.get("target_vehicle_id", "")))
			if veh == null or not is_instance_valid(veh) or not veh.is_alive():
				return 1.0
			return clampf(1.0 - veh.get_hp_ratio(), 0.0, 0.99)
		"capture_zone":
			return clampf(_capture_progress, 0.0, 1.0)
		"protect_medic_hold", "hold_medic":
			return clampf(_medic_hold_elapsed / maxf(_medic_hold_duration, 0.1), 0.0, 1.0)
		_:
			return 0.0


func _resolve_target_prop(prop_id: String) -> DestructibleProp:
	if prop_id == "":
		return null
	if _destructibles_map.has(prop_id):
		var raw: Variant = _destructibles_map[prop_id]
		if raw is DestructibleProp and is_instance_valid(raw):
			return raw as DestructibleProp
	var tree: SceneTree = get_tree()
	if tree != null:
		for n in tree.get_nodes_in_group("destructible"):
			if n is DestructibleProp and is_instance_valid(n):
				var dp: DestructibleProp = n as DestructibleProp
				if dp.get_prop_id() == prop_id:
					_destructibles_map[prop_id] = dp
					return dp
	return null


func _resolve_target_vehicle(veh_id: String) -> VehicleController:
	if veh_id == "":
		return null
	if _vehicles_map.has(veh_id):
		var raw: Variant = _vehicles_map[veh_id]
		if raw is VehicleController and is_instance_valid(raw):
			return raw as VehicleController
	var tree: SceneTree = get_tree()
	if tree != null:
		for n in tree.get_nodes_in_group("vehicle"):
			if n is VehicleController and is_instance_valid(n):
				var vc: VehicleController = n as VehicleController
				if vc.vehicle_id == veh_id:
					_vehicles_map[veh_id] = vc
					return vc
	return null


func _emit_radio_spec(raw: Variant, default_priority: int) -> void:
	if raw == null:
		return
	var eb: Node = _eb()
	if eb == null:
		return
	if raw is String:
		var txt: String = (raw as String).strip_edges()
		if txt != "":
			eb.emit_signal("radio_message", "Trung si Le Van Hung", "HUNG-30", txt, 4.8, default_priority)
		return
	if raw is Dictionary:
		var d: Dictionary = raw as Dictionary
		var txt: String = str(d.get("text", "")).strip_edges()
		if txt == "":
			return
		var callsign: String = str(d.get("callsign", "HUNG-30"))
		var speaker: String = str(d.get("speaker", "")).strip_edges()
		if speaker == "":
			speaker = _speaker_for_callsign(callsign)
		var dur: float = maxf(float(d.get("duration", 4.8)), 1.5)
		var prio: int = int(d.get("priority", default_priority))
		eb.emit_signal("radio_message", speaker, callsign, txt, dur, prio)


func _speaker_for_callsign(callsign: String) -> String:
	match callsign.strip_edges().to_upper():
		"HUNG-30":
			return "Trung sĩ Lê Văn Hùng"
		"NAM-32":
			return "Binh nhất Nguyễn Hoàng Nam"
		"DUNG-33":
			return "Binh nhất Phạm Đức Dũng"
		"QUAN-31":
			return "Hạ sĩ Trần Minh Quân"
		_:
			return "Trung sĩ Lê Văn Hùng"


func _sample_terrain_y(x: float, z: float) -> float:
	if is_instance_valid(_level_builder) and _level_builder.has_method("get_terrain_height"):
		return float(_level_builder.call("get_terrain_height", x, z))
	return 0.0


func _ground_point(raw_pos: Vector3, y_offset: float) -> Vector3:
	var ty: float = _sample_terrain_y(raw_pos.x, raw_pos.z)
	return Vector3(raw_pos.x, ty + y_offset, raw_pos.z)


func _find_environment_lighting() -> EnvironmentLighting:
	if is_instance_valid(_world_root):
		for child in _world_root.get_children():
			if child is EnvironmentLighting and is_instance_valid(child):
				return child as EnvironmentLighting
	var parent_n: Node = get_parent()
	if is_instance_valid(parent_n):
		for child in parent_n.get_children():
			if child is EnvironmentLighting and is_instance_valid(child):
				return child as EnvironmentLighting
	return null


func _capture_player_checkpoint_state() -> Dictionary:
	var out: Dictionary = {
		"player_pos": [0.0, 0.0, 0.0],
		"player_yaw": 0.0,
		"player_hp": 100.0,
		"weapon_slots": [],
		"current_slot": 0,
		"ammo_store": {},
		"frags": 0,
		"smokes": 0,
	}
	if not is_instance_valid(_player):
		return out

	var exported: Dictionary = {}
	if _player.has_method("export_checkpoint_state"):
		var raw_exp: Variant = _player.call("export_checkpoint_state")
		if raw_exp is Dictionary:
			exported = _sanitize_json_dict(raw_exp as Dictionary)
			for k in exported.keys():
				out[k] = exported[k]

	if exported.has("player_pos"):
		out["player_pos"] = _vec3_or_arr_to_arr(exported["player_pos"], _vec3_to_arr(_player.global_position))
	elif exported.has("pos"):
		out["player_pos"] = _vec3_or_arr_to_arr(exported["pos"], _vec3_to_arr(_player.global_position))
	else:
		out["player_pos"] = _vec3_to_arr(_player.global_position)

	if exported.has("player_yaw"):
		out["player_yaw"] = float(exported["player_yaw"])
	elif exported.has("yaw"):
		out["player_yaw"] = float(exported["yaw"])
	else:
		out["player_yaw"] = float(_player.rotation.y)

	if exported.has("player_hp"):
		out["player_hp"] = float(exported["player_hp"])
	elif exported.has("hp"):
		out["player_hp"] = float(exported["hp"])
	else:
		out["player_hp"] = float(_player.current_hp)

	var w_sub: Dictionary = {}
	var raw_w_sub: Variant = exported.get("weapon", null)
	if raw_w_sub is Dictionary:
		w_sub = raw_w_sub as Dictionary

	if w_sub.has("weapon_slots") and w_sub["weapon_slots"] is Array:
		out["weapon_slots"] = (w_sub["weapon_slots"] as Array).duplicate(true)
	if w_sub.has("current_slot"):
		out["current_slot"] = int(w_sub["current_slot"])
	if w_sub.has("ammo_store") and w_sub["ammo_store"] is Dictionary:
		out["ammo_store"] = (w_sub["ammo_store"] as Dictionary).duplicate(true)
	if w_sub.has("frags"):
		out["frags"] = int(w_sub["frags"])
	if w_sub.has("smokes"):
		out["smokes"] = int(w_sub["smokes"])

	var ws: WeaponSystem = _player.get_weapon_system() if _player.has_method("get_weapon_system") else _player.weapon_system
	if is_instance_valid(ws):
		if not exported.has("weapon_slots") and not w_sub.has("weapon_slots"):
			var slots_arr: Array = []
			for wid in ws.weapon_slots:
				slots_arr.append(str(wid))
			out["weapon_slots"] = slots_arr
		if not exported.has("current_slot") and not w_sub.has("current_slot"):
			out["current_slot"] = int(ws.current_slot)
		if not exported.has("ammo_store") and not w_sub.has("ammo_store"):
			var raw_ammo: Variant = ws.get("_ammo_store")
			var ammo_copy: Dictionary = {}
			if raw_ammo is Dictionary:
				for wid_k in (raw_ammo as Dictionary).keys():
					var entry_v: Variant = (raw_ammo as Dictionary)[wid_k]
					if entry_v is Dictionary:
						var ed: Dictionary = entry_v as Dictionary
						ammo_copy[str(wid_k)] = {
							"mag": int(ed.get("mag", 0)),
							"reserve": int(ed.get("reserve", 0)),
							"mag_size": int(ed.get("mag_size", 0)),
							"reserve_max": int(ed.get("reserve_max", 0)),
						}
			out["ammo_store"] = ammo_copy
		if not exported.has("frags") and not w_sub.has("frags"):
			out["frags"] = int(ws.frag_count)
		if not exported.has("smokes") and not w_sub.has("smokes"):
			out["smokes"] = int(ws.smoke_count)

	return out


func _capture_squad_positions(squad_refs: Array) -> Array:
	var source_nodes: Array = []
	if not squad_refs.is_empty():
		source_nodes = squad_refs
	elif is_inside_tree():
		var tree: SceneTree = get_tree()
		if tree != null:
			source_nodes = tree.get_nodes_in_group("squad")

	var out: Array = []
	for item in source_nodes:
		if not (item is Node3D) or not is_instance_valid(item):
			continue
		var sq: Node3D = item as Node3D
		var mid: String = str(sq.get("member_id")) if sq.get("member_id") != null else sq.name
		var cs_label: String = str(sq.get("callsign")) if sq.get("callsign") != null else sq.name
		var hp_val: float = 100.0
		var dmg_v: Variant = sq.get("damageable")
		if dmg_v is Object and is_instance_valid(dmg_v):
			var cur_hp_v: Variant = (dmg_v as Object).get("current_hp")
			if cur_hp_v != null:
				hp_val = float(cur_hp_v)
		elif sq.get("max_hp") != null:
			hp_val = float(sq.get("max_hp"))
		var downed_val: bool = bool(sq.get("is_downed")) if sq.get("is_downed") != null else false
		var dead_val: bool = bool(sq.get("is_dead")) if sq.get("is_dead") != null else false
		out.append({
			"member_id": mid,
			"callsign": cs_label,
			"pos": _vec3_to_arr(sq.global_position),
			"yaw": float(sq.rotation.y),
			"hp": hp_val,
			"is_downed": downed_val,
			"is_dead": dead_val,
		})
	return out


func _apply_checkpoint_player_state(checkpoint_data: Dictionary) -> void:
	if not is_instance_valid(_player):
		return

	var merged: Dictionary = {}
	var p_sub: Variant = checkpoint_data.get("player", null)
	if p_sub is Dictionary:
		merged = (p_sub as Dictionary).duplicate(true)

	for key_name in ["player_pos", "player_yaw", "player_hp", "weapon_slots", "current_slot", "ammo_store", "frags", "smokes"]:
		if checkpoint_data.has(key_name) and not merged.has(key_name):
			merged[key_name] = checkpoint_data[key_name]

	if merged.is_empty():
		return

	if _player.has_method("restore_checkpoint_state"):
		_player.call("restore_checkpoint_state", merged)
		return
	if _player.has_method("import_checkpoint_state"):
		_player.call("import_checkpoint_state", merged)
		return
	if _player.has_method("apply_checkpoint_state"):
		_player.call("apply_checkpoint_state", merged)
		return

	# Lightweight fallback when PlayerController has no dedicated restore hook
	if merged.has("player_pos") or merged.has("pos"):
		var raw_p: Variant = merged.get("player_pos", merged.get("pos", null))
		var target_pos: Vector3 = _arr_to_vec3(raw_p, _player.global_position)
		_player.global_position = target_pos
	if merged.has("player_yaw") or merged.has("yaw"):
		_player.rotation.y = float(merged.get("player_yaw", merged.get("yaw", _player.rotation.y)))
	if merged.has("player_hp") or merged.has("hp"):
		var hp_val: float = float(merged.get("player_hp", merged.get("hp", _player.max_hp)))
		if hp_val > 0.0:
			_player.current_hp = clampf(hp_val, 1.0, _player.max_hp)
			if is_instance_valid(_player.damageable):
				_player.damageable.current_hp = _player.current_hp


func _sanitize_json_dict(raw: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k in raw.keys():
		var v: Variant = raw[k]
		if v is Vector3:
			out[str(k)] = _vec3_to_arr(v as Vector3)
		elif v is Dictionary:
			out[str(k)] = _sanitize_json_dict(v as Dictionary)
		elif v is Array:
			var a_out: Array = []
			for item in (v as Array):
				if item is Vector3:
					a_out.append(_vec3_to_arr(item as Vector3))
				elif item is Dictionary:
					a_out.append(_sanitize_json_dict(item as Dictionary))
				else:
					a_out.append(item)
			out[str(k)] = a_out
		else:
			out[str(k)] = v
	return out


func _vec3_to_arr(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


func _vec3_or_arr_to_arr(raw: Variant, fallback: Array) -> Array:
	if raw is Vector3:
		return _vec3_to_arr(raw as Vector3)
	if raw is Array:
		var a: Array = raw as Array
		if a.size() >= 3:
			return [float(a[0]), float(a[1]), float(a[2])]
	return fallback.duplicate()


func _arr_to_vec3(raw: Variant, fallback: Vector3) -> Vector3:
	if raw is Vector3:
		return raw as Vector3
	if raw is Array:
		var a: Array = raw as Array
		if a.size() >= 3:
			return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return fallback
