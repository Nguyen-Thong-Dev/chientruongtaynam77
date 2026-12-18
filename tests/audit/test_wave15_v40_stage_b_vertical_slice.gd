extends SceneTree

# Official QA Gate 15 Master Suite -- V4.0.0 Stage B Reusable Core & Ch01 Xa Mat Vertical Slice (ADR-0009)
# Runs cleanly in BOTH Headless (--headless --audio-driver Dummy) and Live Forward Mobile Vulkan
# (--rendering-driver vulkan --rendering-method mobile), enforcing 0 orphan leaks & 0 emojis.

const MAIN_SCENE_PATH: String = "res://scenes/Main.tscn"
const SOLDIER_VN_GLB_PATH: String = "res://assets/models/characters/soldier_vn_body.glb"
const SAVE_PATH: String = "user://cttn77_campaign_save.json"
const DEFAULT_CAPTURE_DIR: String = "user://v40_captures"
const MAX_LIVE_DRAW_CALLS: int = 350
const TARGET_LIVE_DRAW_CALLS: int = 280

const REQUIRED_SOLDIER_18_CLIPS: Array[String] = [
	"idle_ready",
	"walk_tactical",
	"run_combat",
	"crouch_idle",
	"crouch_walk",
	"prone_idle",
	"prone_crawl",
	"aim_fire",
	"reload",
	"suppressed_duck",
	"hit_flinch",
	"downed_idle",
	"death_front",
	"death_back",
	"sit_truck_ride",
	"radio_check",
	"treat_wounded_kneel",
	"write_notebook",
]

const REQUIRED_STAGE_B_SIGNALS: Array[String] = [
	"sector_changed",
	"sector_retired",
	"cinematic_started",
	"cinematic_finished",
	"cinematic_subtitle_shown",
	"motion_briefing_started",
	"motion_briefing_finished",
	"roe_sanctuary_entered",
	"roe_sanctuary_exited",
	"roe_violation_triggered",
	"vehicle_mobility_changed",
	"prologue_mode_requested",
]

var _passed: int = 0
var _failed: int = 0
var _finished: bool = false
var _capture_dir: String = DEFAULT_CAPTURE_DIR

# EventBus telemetry trackers
var _sector_changed_events: Array[Dictionary] = []
var _sector_retired_events: Array[Dictionary] = []
var _checkpoint_events: Array[String] = []
var _motion_started_ids: Array[String] = []
var _motion_finished_events: Array[Dictionary] = []
var _cinematic_started_events: Array[Dictionary] = []
var _cinematic_finished_events: Array[Dictionary] = []
var _subtitle_events: Array[Dictionary] = []
var _roe_entered_events: Array[String] = []
var _roe_exited_events: Array[String] = []
var _roe_violation_events: Array[Dictionary] = []
var _mission_failed_events: Array[Dictionary] = []
var _vehicle_mobility_events: Array[Dictionary] = []


func _init() -> void:
	create_timer(160.0).timeout.connect(func() -> void:
		if not _finished:
			printerr("[TIMEOUT] test_wave15_v40_stage_b_vertical_slice exceeded 160s watchdog!")
			quit(124)
	)
	call_deferred("_run")


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] " + msg)
	else:
		_failed += 1
		printerr("  [FAIL] " + msg)


func _wait_frames(n: int = 3) -> void:
	for _i in range(n):
		await process_frame


func _wait_physics(n: int = 2) -> void:
	for _i in range(n):
		await physics_frame


func _on_sector_changed(sector_index: int, sector_id: String, title_vi: String) -> void:
	_sector_changed_events.append({"index": sector_index, "id": sector_id, "title": title_vi})


func _on_sector_retired(sector_index: int, sector_id: String) -> void:
	_sector_retired_events.append({"index": sector_index, "id": sector_id})


func _on_checkpoint_reached(checkpoint_id: String, _obj_idx: int, _label_vi: String) -> void:
	if not checkpoint_id.is_empty():
		_checkpoint_events.append(checkpoint_id)


func _on_motion_briefing_started(briefing_id: String) -> void:
	_motion_started_ids.append(briefing_id)


func _on_motion_briefing_finished(briefing_id: String, skipped: bool) -> void:
	_motion_finished_events.append({"id": briefing_id, "skipped": skipped})


func _on_cinematic_started(sequence_id: String, tier: int) -> void:
	_cinematic_started_events.append({"id": sequence_id, "tier": tier})


func _on_cinematic_finished(sequence_id: String, skipped: bool) -> void:
	_cinematic_finished_events.append({"id": sequence_id, "skipped": skipped})


func _on_cinematic_subtitle_shown(callsign: String, speaker: String, text: String, color_hex: String, duration: float) -> void:
	_subtitle_events.append({
		"callsign": callsign,
		"speaker": speaker,
		"text": text,
		"color_hex": color_hex,
		"duration": duration,
	})


func _on_roe_entered(zone_id: String, _label_vi: String) -> void:
	_roe_entered_events.append(zone_id)


func _on_roe_exited(zone_id: String) -> void:
	_roe_exited_events.append(zone_id)


func _on_roe_violation(zone_id: String, weapon_id: String, reason_vi: String) -> void:
	_roe_violation_events.append({"zone_id": zone_id, "weapon_id": weapon_id, "reason": reason_vi})


func _on_mission_failed(chapter_id: String, reason: String) -> void:
	_mission_failed_events.append({"chapter_id": chapter_id, "reason": reason})


func _on_vehicle_mobility_changed(vehicle_id: String, is_immobilized: bool, repair_progress: float) -> void:
	_vehicle_mobility_events.append({
		"vehicle_id": vehicle_id,
		"is_immobilized": is_immobilized,
		"repair_progress": repair_progress,
	})


func _run() -> void:
	var is_headless: bool = (DisplayServer.get_name() == "headless")
	var env_cap: String = OS.get_environment("CTTN77_CAPTURE_DIR").strip_edges()
	_capture_dir = env_cap if not env_cap.is_empty() else DEFAULT_CAPTURE_DIR

	if not is_headless:
		DisplayServer.window_set_size(Vector2i(1280, 720))
		root.size = Vector2i(1280, 720)
		await _wait_frames(2)

	print("=== QA GATE 15: V4.0.0 STAGE B REUSABLE CORE & CH01 XA MAT VERTICAL SLICE (headless=%s) ===" % str(is_headless))

	var eb: Node = root.get_node_or_null("EventBus")
	var catalog: Node = root.get_node_or_null("DataCatalog")
	var cs: Node = root.get_node_or_null("CampaignState")
	var dlc: Node = root.get_node_or_null("DLCManager")
	var audio: Node = root.get_node_or_null("AudioManager")

	var orig_mouse_mode: Input.MouseMode = Input.mouse_mode
	var orig_auto_refresh: bool = true
	if dlc != null and dlc.get("_auto_refresh_enabled") != null:
		orig_auto_refresh = bool(dlc.get("_auto_refresh_enabled"))
		if dlc.has_method("set_auto_refresh_enabled"):
			dlc.call("set_auto_refresh_enabled", false)

	var cp_path: String = GameConstants.CHECKPOINT_SAVE_PATH
	if cs != null and cs.has_method("get_checkpoint_path"):
		cp_path = str(cs.call("get_checkpoint_path"))
	var had_orig_save: bool = FileAccess.file_exists(SAVE_PATH)
	var orig_save_bytes: PackedByteArray = _read_file_bytes(SAVE_PATH) if had_orig_save else PackedByteArray()
	var had_orig_cp: bool = FileAccess.file_exists(cp_path)
	var orig_cp_bytes: PackedByteArray = _read_file_bytes(cp_path) if had_orig_cp else PackedByteArray()
	var orig_cs_snap: Dictionary = _snapshot_campaign_state(cs)

	var orphan_baseline: int = Node.get_orphan_node_ids().size()
	var main_node: Node = null
	var temp_nodes: Array[Node] = []

	# ==========================================================================
	# SUITE 1 -- FROZEN V4.0.0 CONTRACTS & PACK_CH01_XA_MAT INTEGRITY
	# ==========================================================================
	print("[1/5] Suite 1: Frozen v4.0.0 Contracts, pack_ch01_xa_mat Integrity & 18-Clip VN Soldier Rig...")
	_assert(eb != null, "EventBus autoload active")
	_assert(catalog != null, "DataCatalog autoload active")
	_assert(cs != null, "CampaignState autoload active")
	_assert(dlc != null, "DLCManager autoload active")
	_assert(audio != null, "AudioManager autoload active")

	if eb == null or catalog == null or cs == null or dlc == null or audio == null:
		await _finish_and_quit(
			eb, cs, dlc, audio, main_node, temp_nodes,
			had_orig_save, orig_save_bytes, cp_path, had_orig_cp, orig_cp_bytes,
			orig_cs_snap, orig_mouse_mode, orig_auto_refresh, orphan_baseline
		)
		return

	_connect_eb_trackers(eb)

	if catalog.has_method("reload_all"):
		catalog.call("reload_all")

	var app_ver: String = str(ProjectSettings.get_setting("application/config/version", ""))
	_assert(_is_version_at_least(app_ver, 4, 0, 0), "application/config/version >= 4.0.0 (got '%s')" % app_ver)

	var sub_cols: Dictionary = GameConstants.SUBTITLE_SPEAKER_COLORS
	var sub_cols_ok: bool = (
		str(sub_cols.get("QUAN-31", "")) == "#E8E4D8"
		and str(sub_cols.get("HUNG-30", "")) == "#E5C16C"
		and str(sub_cols.get("NAM-32", "")) == "#8CC4A2"
		and str(sub_cols.get("DUNG-33", "")) == "#89B9D8"
		and str(sub_cols.get("TRUC_BAN", "")) == "#D9936A"
		and str(sub_cols.get("XA_MAT", "")) == "#D9936A"
	)
	var gc_v40_ok: bool = (
		GameConstants.DLC_PACK_CH01_XA_MAT == "pack_ch01_xa_mat"
		and GameConstants.DLC_CH01_STAGE_B_MANIFEST_PATH == "res://assets/packs/pack_ch01_xa_mat/ch01_stage_b_manifest.json"
		and GameConstants.STAGE_B_SECTOR_ENEMY_CAP == 14
		and GameConstants.STAGE_B_SECTOR_RETIRE_LAG == 2
		and is_equal_approx(GameConstants.CINEMATIC_LETTERBOX_ASPECT, 2.39)
		and is_equal_approx(GameConstants.CINEMATIC_FP_MAX_YAW_DEG, 30.0)
		and is_equal_approx(GameConstants.CINEMATIC_FP_MAX_PITCH_DEG, 15.0)
		and is_equal_approx(GameConstants.CINEMATIC_HOLD_SKIP_SEC, 1.25)
		and GameConstants.FILM_GRAIN_BRIEFING_SHADER_PATH == "res://assets/shaders/film_grain_briefing.gdshader"
		and GameConstants.ROE_SANCTUARY_MAX_VIOLATIONS == 1
		and is_equal_approx(GameConstants.VEHICLE_TRACK_DAMAGE_HP_RATIO, 0.55)
		and is_equal_approx(GameConstants.VEHICLE_TRACK_REPAIR_SEC, 10.0)
		and sub_cols_ok
	)
	_assert(gc_v40_ok, "All 13 GameConstants v4.0.0 Stage B frozen contracts match exact specification")

	var missing_sigs: Array[String] = []
	for sig_name in REQUIRED_STAGE_B_SIGNALS:
		if not eb.has_signal(sig_name):
			missing_sigs.append(sig_name)
	_assert(missing_sigs.is_empty(), "EventBus exposes all 12 additive Stage B signals (missing=%s)" % str(missing_sigs))

	var ch01_pack_id: String = str(dlc.call("get_chapter_pack_id", "ch01_xa_mat_1977"))
	_assert(ch01_pack_id == "pack_ch01_xa_mat", "DLCManager.get_chapter_pack_id('ch01_xa_mat_1977') == 'pack_ch01_xa_mat' (got '%s')" % ch01_pack_id)

	var mf_v: Variant = catalog.call("get_chapter_stage_b_manifest", "ch01_xa_mat_1977")
	var stage_b_mf: Dictionary = mf_v as Dictionary if mf_v is Dictionary else {}
	var mf_models: Array = stage_b_mf.get("models", []) as Array if stage_b_mf.get("models", null) is Array else []
	var mf_plates: Array = stage_b_mf.get("plates", []) as Array if stage_b_mf.get("plates", null) is Array else []
	_assert(
		not stage_b_mf.is_empty()
		and str(stage_b_mf.get("pack_id", "")) == "pack_ch01_xa_mat"
		and str(stage_b_mf.get("chapter_id", "")) == "ch01_xa_mat_1977"
		and mf_models.size() >= 6
		and mf_plates.size() >= 6,
		"DataCatalog.get_chapter_stage_b_manifest('ch01_xa_mat_1977') valid (models=%d, plates=%d)" % [mf_models.size(), mf_plates.size()]
	)

	# Verify soldier_vn_body.glb 53 bones + all 18 animation clips (14 legacy + 4 Stage B acting clips)
	var vn_ps: PackedScene = load(SOLDIER_VN_GLB_PATH) as PackedScene
	var vn_bones: int = 0
	var missing_clips: Array[String] = []
	if vn_ps != null:
		var vn_inst: Node = vn_ps.instantiate()
		if vn_inst != null:
			var skel: Skeleton3D = _find_skeleton_recursive(vn_inst)
			if skel != null:
				vn_bones = skel.get_bone_count()
			var anim_p: AnimationPlayer = _find_anim_player_recursive(vn_inst)
			var clip_set: Dictionary = {}
			if anim_p != null:
				for c_name in anim_p.get_animation_list():
					clip_set[str(c_name)] = true
			for req_c in REQUIRED_SOLDIER_18_CLIPS:
				if not clip_set.has(req_c):
					missing_clips.append(req_c)
			vn_inst.free()
	_assert(
		vn_ps != null and vn_bones == 53 and missing_clips.is_empty(),
		"soldier_vn_body.glb preserves 53 bones & all 18 clips (bones=%d, missing=%s)" % [vn_bones, str(missing_clips)]
	)

	# ==========================================================================
	# SUITE 2 -- SECTORDIRECTOR 5-SECTOR STREAMING, DEM, NUI BA DEN & 1977 FILTER
	# ==========================================================================
	print("[2/5] Suite 2: SectorDirector 5-Sector Streaming, DEM, Nui Ba Den Azimuth & 1977 Anti-Anachronism...")
	var main_ps: PackedScene = load(MAIN_SCENE_PATH) as PackedScene
	_assert(main_ps != null, "Loaded %s" % MAIN_SCENE_PATH)
	if main_ps == null:
		await _finish_and_quit(
			eb, cs, dlc, audio, main_node, temp_nodes,
			had_orig_save, orig_save_bytes, cp_path, had_orig_cp, orig_cp_bytes,
			orig_cs_snap, orig_mouse_mode, orig_auto_refresh, orphan_baseline
		)
		return

	main_node = main_ps.instantiate()
	root.add_child(main_node)
	await _wait_frames(4)

	_clear_event_trackers()
	var battle_ch01: Node = main_node.call("start_chapter_direct", "ch01_xa_mat_1977") as Node
	await _wait_frames(8)
	_assert(is_instance_valid(battle_ch01), "Main.start_chapter_direct('ch01_xa_mat_1977') booted BattleLevel cleanly")

	if is_instance_valid(battle_ch01):
		var lb: Node = battle_ch01.call("get_level_builder") as Node
		var sd: Node = battle_ch01.call("get_sector_director") as Node
		var md: Node = battle_ch01.call("get_mission_director") as Node
		var env: Node = battle_ch01.call("get_environment_lighting") as Node
		var player: Node3D = battle_ch01.call("get_player") as Node3D

		_assert(is_instance_valid(lb) and bool(lb.call("has_dem_grid")), "LevelBuilder.has_dem_grid() == true for ch01_xa_mat_1977")
		var occ_cnt: int = int(lb.call("get_occluder_count")) if is_instance_valid(lb) else 0
		_assert(occ_cnt >= 4, "LevelBuilder.get_occluder_count() >= 4 (got %d)" % occ_cnt)

		var h_info_v: Variant = lb.call("get_horizon_landmark_info") if is_instance_valid(lb) else {}
		var h_info: Dictionary = h_info_v as Dictionary if h_info_v is Dictionary else {}
		var az_rad: float = float(h_info.get("azimuth_rad", -1.0))
		var ring_r: float = float(h_info.get("ring_radius_m", 0.0))
		_assert(
			absf(az_rad - 2.155) < 0.05 and ring_r >= 480.0,
			"Nui Ba Den SE horizon azimuth exact & expanded ring (az=%.3f rad / %.1f deg, radius=%.1fm)" % [az_rad, rad_to_deg(az_rad), ring_r]
		)

		# 1977 Anti-Anachronism verification (0 pagoda_gate, <= 3 tree_palm, 0 parachute flares)
		var ch01_raw: Dictionary = catalog.call("get_chapter", "ch01_xa_mat_1977") as Dictionary
		var ch01_json_str: String = JSON.stringify(ch01_raw)
		var has_pagoda_gate: bool = ch01_json_str.contains("pagoda_gate")
		var fol_cfg: Dictionary = ch01_raw.get("foliage", {}) as Dictionary if ch01_raw.get("foliage", null) is Dictionary else {}
		var palm_cnt: int = int(fol_cfg.get("palm_count", 99))
		var flare_cnt: int = int(env.call("get_active_flare_count")) if is_instance_valid(env) else -1
		_assert(
			not has_pagoda_gate and palm_cnt <= 3 and flare_cnt == 0,
			"1977 Anti-Anachronism & Zero-Flares verified (pagoda_gate=%s, palm_count=%d <= 3, flares=%d)" % [str(has_pagoda_gate), palm_cnt, flare_cnt]
		)

		var sec_cnt: int = int(sd.call("get_sector_count")) if is_instance_valid(sd) else 0
		_assert(sec_cnt == 5 and bool(sd.call("is_streaming_active")), "SectorDirector streaming active with 5 sectors (got %d)" % sec_cnt)

		# Verify all 5 checkpoints exist in chapter data
		var raw_cps: Array = ch01_raw.get("checkpoints", []) as Array if ch01_raw.get("checkpoints", null) is Array else []
		var cp_id_map: Dictionary = {}
		for cp_v in raw_cps:
			if cp_v is Dictionary:
				cp_id_map[str((cp_v as Dictionary).get("id", ""))] = true
		var all_5_cp_defined: bool = (
			cp_id_map.has("cp_ch01_01")
			and cp_id_map.has("cp_ch01_02")
			and cp_id_map.has("cp_ch01_03")
			and cp_id_map.has("cp_ch01_04")
			and cp_id_map.has("cp_ch01_05")
		)
		_assert(all_5_cp_defined, "ch01_xa_mat_1977 defines all 5 named checkpoints (cp_ch01_01..05)")

		var cap_ok: bool = true
		var peak_alive: int = 0
		var live_dc_by_sector: Array[int] = []
		var peak_live_dc: int = 0

		# Sector 1 (index 0) live check & POV capture
		var alive_s0: int = int(md.call("get_alive_enemy_count")) if is_instance_valid(md) else 0
		peak_alive = maxi(peak_alive, alive_s0)
		if alive_s0 > GameConstants.STAGE_B_SECTOR_ENEMY_CAP:
			cap_ok = false

		if not is_headless and is_instance_valid(player) and is_instance_valid(lb):
			_place_player_pov(player, lb, Vector3(-1.5, 0.0, 34.0), 0.0, -2.0)
			await _wait_frames(4)
			var dc0: int = await _sample_live_draw_calls()
			live_dc_by_sector.append(dc0)
			peak_live_dc = maxi(peak_live_dc, dc0)
			await _save_shot("v40_01_ch01_s1_trench.png")

		# Progress Sector 0 -> 1 -> 2 -> 3 -> 4 via real player position crossing + SectorDirector polling
		var sector_povs: Array[Dictionary] = [
			{"idx": 1, "pos": Vector3(-6.0, 0.0, -116.0), "yaw_rad": -2.155, "pitch_deg": 2.5, "shot": "v40_02_ch01_s2_stilt_nui_ba_den.png"},
			{"idx": 2, "pos": Vector3(8.0, 0.0, -196.0), "yaw_rad": -0.32, "pitch_deg": 2.0, "shot": "v40_03_ch01_s3_border_gate_tower.png"},
			{"idx": 3, "pos": Vector3(6.0, 0.0, -278.0), "yaw_rad": -0.35, "pitch_deg": 0.0, "shot": "v40_04_ch01_s4_bunker_aframe.png"},
			{"idx": 4, "pos": Vector3(0.0, 0.0, -396.0), "yaw_rad": 0.0, "pitch_deg": 3.0, "shot": "v40_05_ch01_s5_flagpole.png"},
		]
		for spov in sector_povs:
			var s_idx: int = int(spov["idx"])
			var s_pos: Vector3 = spov["pos"] as Vector3
			if is_instance_valid(player) and is_instance_valid(lb):
				_place_player_pov(player, lb, s_pos, float(spov["yaw_rad"]), float(spov["pitch_deg"]))
			if is_instance_valid(sd):
				sd.call("_process", 0.30)
			await _wait_frames(3)
			var alive_now: int = int(md.call("get_alive_enemy_count")) if is_instance_valid(md) else 0
			peak_alive = maxi(peak_alive, alive_now)
			if alive_now > GameConstants.STAGE_B_SECTOR_ENEMY_CAP:
				cap_ok = false
			if not is_headless:
				await _wait_frames(3)
				var dc_s: int = await _sample_live_draw_calls()
				live_dc_by_sector.append(dc_s)
				peak_live_dc = maxi(peak_live_dc, dc_s)
				await _save_shot(str(spov["shot"]))

		_assert(
			cap_ok and peak_alive <= GameConstants.STAGE_B_SECTOR_ENEMY_CAP,
			"Concurrent live enemies stayed <= %d across all 5 sectors (peak=%d)" % [GameConstants.STAGE_B_SECTOR_ENEMY_CAP, peak_alive]
		)

		var seen_sec_indices: Dictionary = {}
		for ev in _sector_changed_events:
			seen_sec_indices[int(ev.get("index", -1))] = true
		_assert(
			seen_sec_indices.has(1) and seen_sec_indices.has(2) and seen_sec_indices.has(3) and seen_sec_indices.has(4),
			"Forward progression 0->1->2->3->4 emitted sector_changed for sectors 1..4 (seen=%s)" % str(seen_sec_indices.keys())
		)

		var retired_v: Variant = sd.call("get_retired_sector_indices") if is_instance_valid(sd) else []
		var retired_arr: Array = retired_v as Array if retired_v is Array else []
		var retired_sig_0: bool = false
		for rev in _sector_retired_events:
			if int(rev.get("index", -1)) == 0:
				retired_sig_0 = true
				break
		_assert(
			retired_arr.has(0) and retired_sig_0,
			"Advancing to Sector 2+ retired Sector 0 & emitted sector_retired (retired=%s)" % str(retired_arr)
		)

		# Permanent Regression Guard V40-AUD-P1-02 (Part A): retiring sectors >= 2 behind frees non-objective living enemies
		var obj_enemies_v: Variant = md.get("_objective_enemies") if is_instance_valid(md) else []
		var obj_enemy_ids: Dictionary = {}
		if obj_enemies_v is Array:
			for oen in (obj_enemies_v as Array):
				if oen is Object and is_instance_valid(oen):
					obj_enemy_ids[(oen as Object).get_instance_id()] = true
		var lingering_retired_non_obj: int = 0
		for en_n in get_nodes_in_group("enemy"):
			if not (en_n is EnemyAIController) or not is_instance_valid(en_n):
				continue
			var e_ctrl: EnemyAIController = en_n as EnemyAIController
			if not e_ctrl.is_alive():
				continue
			if obj_enemy_ids.has(e_ctrl.get_instance_id()):
				continue
			if retired_arr.has(e_ctrl.sector_index):
				lingering_retired_non_obj += 1
		_assert(
			lingering_retired_non_obj == 0,
			"[V40-AUD-P1-02] Retiring sectors >= 2 behind cleared non-objective living enemies (lingering=%d, retired=%s)" % [
				lingering_retired_non_obj, str(retired_arr)
			]
		)

		var cp_saved_ok: bool = (
			_checkpoint_events.has("cp_ch01_02")
			and _checkpoint_events.has("cp_ch01_03")
			and _checkpoint_events.has("cp_ch01_04")
			and _checkpoint_events.has("cp_ch01_05")
			and bool(cs.call("has_active_checkpoint", "ch01_xa_mat_1977"))
		)
		_assert(
			cp_saved_ok,
			"Sector progression persisted checkpoints through cp_ch01_05 (reached=%s)" % str(_checkpoint_events)
		)

		# Permanent Regression Guard V40-AUD-P1-03 + Sector 5B Medic Hold:
		# Activating obj_ch01_04 while player is far away (Z=-305, > 28m from medic_pos) must NOT prematurely teleport DUNG-33;
		# moving within 28m (Z=-396) activates DUNG-33 treat_wounded_kneel and exits cleanly.
		if is_instance_valid(md) and is_instance_valid(player) and is_instance_valid(lb):
			_place_player_pov(player, lb, Vector3(3.0, 0.0, -305.0), 0.0, 0.0)
			md.call("_activate_objective", 3)
			md.call("_process", 0.25)
			await _wait_frames(2)
			var far_medic_active: bool = bool(md.call("is_medic_hold_active"))
			var far_dung_acting: bool = false
			for sq_n in get_nodes_in_group("squad"):
				if is_instance_valid(sq_n) and str(sq_n.get("callsign")).to_upper() == "DUNG-33":
					far_dung_acting = bool(sq_n.call("is_in_cinematic_act"))
					break
			_assert(
				not far_medic_active and not far_dung_acting,
				"[V40-AUD-P1-03] Activating obj_ch01_04 at Z=-305 (>28m) does NOT prematurely teleport DUNG-33 (active=%s, acting=%s)" % [
					str(far_medic_active), str(far_dung_acting)
				]
			)

			_place_player_pov(player, lb, Vector3(0.0, 0.0, -396.0), 0.0, 0.0)
			md.call("_process", 0.25)
			await _wait_frames(3)
			var medic_active: bool = bool(md.call("is_medic_hold_active"))
			var medic_actor: Node = md.call("get_medic_hold_actor") as Node
			var medic_in_act: bool = is_instance_valid(medic_actor) and bool(medic_actor.call("is_in_cinematic_act"))
			var medic_clip: String = str(medic_actor.call("get_cinematic_act_clip")) if is_instance_valid(medic_actor) else ""
			var medic_cs: String = str(medic_actor.get("callsign")).to_upper() if is_instance_valid(medic_actor) else ""
			_assert(
				medic_active and medic_in_act and medic_clip == "treat_wounded_kneel" and medic_cs == "DUNG-33",
				"[V40-AUD-P1-03] Moving within 28m (Z=-396) activates DUNG-33 treat_wounded_kneel (active=%s, actor=%s, clip='%s')" % [
					str(medic_active), medic_cs, medic_clip
				]
			)
			md.call("_end_medic_hold")
			await _wait_frames(2)
			var medic_still_active: bool = bool(md.call("is_medic_hold_active"))
			var actor_still_in_act: bool = is_instance_valid(medic_actor) and bool(medic_actor.call("is_in_cinematic_act"))
			_assert(
				not medic_still_active and not actor_still_in_act,
				"Sector 5B Medic Hold exits cleanly & releases DUNG-33 back to squad AI"
			)

		# Permanent Regression Guard V40-AUD-P1-02 (Part B): checkpoint reload directly to Sector 4 (cp_ch01_05)
		# must NOT spawn Sector 0 enemies.
		if is_instance_valid(battle_ch01) and battle_ch01.has_method("reload_from_checkpoint"):
			var cp_s4_payload: Dictionary = {
				"chapter_id": "ch01_xa_mat_1977",
				"checkpoint_id": "cp_ch01_05",
				"sector_index": 4,
				"objective_index": 3,
				"label_vi": "TỬ THỦ CỘT CỜ XA MÁT",
				"player_pos": [0.0, 0.0, -396.0],
				"player_yaw": 0.0,
				"player_hp": 100.0,
				"weapon_slots": ["akm", "b41"],
				"current_slot": 0,
				"ammo_store": {},
				"frags": 2,
				"smokes": 2,
				"squad_positions": [[-3.0, 0.0, -394.0], [3.0, 0.0, -394.0], [1.4, 0.0, -398.0]],
				"mission_stats": {"kills": 12, "headshots": 4, "squad_revives": 0, "destructibles_breached": 2, "vehicles_destroyed": 0, "elapsed_sec": 780.0, "score": 2400},
				"triggered_setpieces": ["sp_ch01_s1_trench_entry", "sp_ch01_s2_village_entry", "sp_ch01_tower_collapse"],
			}
			cs.call("save_active_checkpoint", cp_s4_payload)
			var reload_ok: bool = bool(battle_ch01.call("reload_from_checkpoint"))
			await _wait_frames(4)
			var sec0_live_after_cp: int = 0
			var total_live_after_cp: int = 0
			for en_cp in get_nodes_in_group("enemy"):
				if not (en_cp is EnemyAIController) or not is_instance_valid(en_cp):
					continue
				var ec: EnemyAIController = en_cp as EnemyAIController
				if not ec.is_alive():
					continue
				total_live_after_cp += 1
				if ec.sector_index == 0 or ec.global_position.z > -20.0:
					sec0_live_after_cp += 1
			var sd_reloaded: Node = battle_ch01.call("get_sector_director") as Node
			var reloaded_sec_idx: int = int(sd_reloaded.call("get_active_sector_index")) if is_instance_valid(sd_reloaded) else -1
			_assert(
				reload_ok
				and reloaded_sec_idx == 4
				and sec0_live_after_cp == 0
				and total_live_after_cp > 0
				and total_live_after_cp <= GameConstants.STAGE_B_SECTOR_ENEMY_CAP,
				"[V40-AUD-P1-02] Checkpoint reload to Sector 4 (cp_ch01_05) spawns 0 Sector-0 enemies (sec=%d, sec0_live=%d, total_live=%d)" % [
					reloaded_sec_idx, sec0_live_after_cp, total_live_after_cp
				]
			)

		if not is_headless:
			_assert(
				peak_live_dc > 0 and peak_live_dc < MAX_LIVE_DRAW_CALLS,
				"[ch01_xa_mat_1977 Sectors 1-5] Live Vulkan Draw Calls peak=%d (< %d hard cap, target < %d; per-sector=%s)" % [
					peak_live_dc, MAX_LIVE_DRAW_CALLS, TARGET_LIVE_DRAW_CALLS, str(live_dc_by_sector)
				]
			)

	# ==========================================================================
	# SUITE 3 -- 2-TIER HYBRID CINEMATICS & CUTSCENE-ONLY MUSIC (ZERO-BATTLE-MUSIC)
	# ==========================================================================
	print("[3/5] Suite 3: 2-Tier Hybrid Cinematics (MotionBriefingPlayer + CinematicSequencer) & Cutscene-Only Music...")
	main_node.call("return_to_menu")
	await _wait_frames(4)
	_clear_event_trackers()

	var mb_player: Control = main_node.call("get_motion_briefing_player") as Control
	var briefing_ui: Control = main_node.call("get_briefing_ui") as Control
	_assert(is_instance_valid(mb_player) and is_instance_valid(briefing_ui), "Main exposes MotionBriefingPlayer and BriefingCinematicUI")

	if is_instance_valid(mb_player) and is_instance_valid(briefing_ui):
		briefing_ui.emit_signal("watch_motion_briefing_requested", "ch01_xa_mat_1977")
		await _wait_frames(4)
		var mb_playing: bool = bool(mb_player.call("is_playing"))
		var mb_plates: int = int(mb_player.call("get_loaded_plate_count"))
		var mb_music_on: bool = bool(audio.call("is_cinematic_music_active"))
		_assert(
			mb_playing and mb_plates >= 3 and mb_music_on,
			"MotionBriefingPlayer playing ch01_xa_mat_1977 with 2.5D plates & cutscene music (playing=%s, plates=%d, cin_music=%s)" % [
				str(mb_playing), mb_plates, str(mb_music_on)
			]
		)

		if not is_headless:
			# Advance to t=28.0s so m01_plate_01_border_dusk.jpg + PRC-25 subtitle + telemetry + 35mm grain render together
			mb_player.set("_elapsed_sec", 28.0)
			mb_player.call("_process", 0.05)
			await _wait_frames(4)
			await _save_shot("v40_06_motion_briefing_m01.png")

		mb_player.call("skip_briefing")
		await _wait_frames(6)
		var mb_done_sig: bool = not _motion_finished_events.is_empty() and bool((_motion_finished_events[0] as Dictionary).get("skipped", false))
		var post_mb_cin_music: bool = bool(audio.call("is_cinematic_music_active"))
		var post_mb_battle_silenced: bool = bool(audio.call("is_battle_music_silenced"))
		_assert(
			mb_done_sig and not bool(mb_player.call("is_playing")) and not post_mb_cin_music and post_mb_battle_silenced,
			"MotionBriefingPlayer skip emitted motion_briefing_finished & silenced music to 0%% (cin_music=%s, battle_silenced=%s)" % [
				str(post_mb_cin_music), str(post_mb_battle_silenced)
			]
		)

	# Opening Tier-1 3D Cinematic on ch01_xa_mat_1977 (launched cleanly by Main after MotionBriefing skip)
	var battle_cin: Node = main_node.call("get_active_battle") as Node
	if not is_instance_valid(battle_cin):
		battle_cin = main_node.call("start_chapter_direct", "ch01_xa_mat_1977") as Node
		await _wait_frames(6)
	_assert(is_instance_valid(battle_cin), "BattleLevel active for Tier-1 CinematicSequencer verification")

	if is_instance_valid(battle_cin):
		var seq: Node = battle_cin.call("get_cinematic_sequencer") as Node
		var hud: Control = battle_cin.call("get_hud") as Control
		var player_c: Node3D = battle_cin.call("get_player") as Node3D
		var env_c: Node = battle_cin.call("get_environment_lighting") as Node
		var sd_c: Node = battle_cin.call("get_sector_director") as Node

		_assert(is_instance_valid(seq) and is_instance_valid(hud) and is_instance_valid(player_c), "BattleLevel exposes CinematicSequencer, TacticalHUD & PlayerController")
		if is_instance_valid(seq) and is_instance_valid(hud) and is_instance_valid(player_c):
			if not bool(seq.call("is_playing")):
				seq.call("play_sequence", "opening")
				await _wait_frames(3)

			var op_playing: bool = bool(seq.call("is_playing"))
			var lb_active: bool = bool(hud.call("is_letterbox_active"))
			var p_locked: bool = bool(player_c.call("is_cinematic_locked"))
			var p_semi_free: bool = bool(player_c.call("is_cinematic_semi_free_look"))
			_assert(
				op_playing and lb_active and p_locked and p_semi_free,
				"Opening Tier-1 cutscene active with 2.39:1 letterbox & FP semi-free look (playing=%s, letterbox=%s, locked=%s, semi_free=%s)" % [
					str(op_playing), str(lb_active), str(p_locked), str(p_semi_free)
				]
			)

			# Test Semi-Free Look clamp within +-30 deg yaw / +-15 deg pitch
			eb.emit_signal("touch_look_delta", Vector2(220.0, 220.0))
			await _wait_frames(1)
			var yaw_pos_deg: float = absf(rad_to_deg(float(player_c.get("_cinematic_look_yaw_offset"))))
			var pitch_pos_deg: float = absf(rad_to_deg(float(player_c.get("_cinematic_look_pitch_offset"))))
			eb.emit_signal("touch_look_delta", Vector2(-440.0, -440.0))
			await _wait_frames(1)
			var yaw_neg_deg: float = absf(rad_to_deg(float(player_c.get("_cinematic_look_yaw_offset"))))
			var pitch_neg_deg: float = absf(rad_to_deg(float(player_c.get("_cinematic_look_pitch_offset"))))
			eb.emit_signal("touch_look_delta", Vector2(30.0, 15.0))
			await _wait_frames(1)
			_assert(
				yaw_pos_deg > 10.0 and yaw_pos_deg <= 30.05 and yaw_neg_deg <= 30.05
				and pitch_pos_deg > 5.0 and pitch_pos_deg <= 15.05 and pitch_neg_deg <= 15.05,
				"Semi-free look responds & clamps strictly within +-30 deg yaw / +-15 deg pitch (yaw=%.1f/%.1f, pitch=%.1f/%.1f)" % [
					yaw_pos_deg, yaw_neg_deg, pitch_pos_deg, pitch_neg_deg
				]
			)

			# Advance to t=6.0s so HUNG-30 color-coded opening subtitle fires on HUD
			seq.call("_process", 6.0)
			await _wait_frames(3)
			var sub_info_v: Variant = hud.call("get_active_subtitle_info")
			var sub_info: Dictionary = sub_info_v as Dictionary if sub_info_v is Dictionary else {}
			_assert(
				bool(sub_info.get("visible", false))
				and str(sub_info.get("callsign", "")) == "HUNG-30"
				and str(sub_info.get("color_hex", "")) == "#E5C16C"
				and not str(sub_info.get("text", "")).is_empty(),
				"TacticalHUD displays color-coded cinematic subtitle (callsign='%s', color='%s')" % [
					str(sub_info.get("callsign", "")), str(sub_info.get("color_hex", ""))
				]
			)

			if not is_headless:
				await _save_shot("v40_07_cinematic_truck_opening.png")

			# Verify Hold-to-Skip (1.25s): 0.50s holds without skipping, additional 0.80s (>= 1.25s) skips cleanly
			_cinematic_finished_events.clear()
			var p_half: float = float(seq.call("update_hold_skip", true, 0.50))
			var still_playing_half: bool = bool(seq.call("is_playing"))
			var p_done: float = float(seq.call("update_hold_skip", true, 0.80))
			await _wait_frames(3)
			var after_skip_playing: bool = bool(seq.call("is_playing"))
			var after_skip_lb: bool = bool(hud.call("is_letterbox_active"))
			var after_skip_locked: bool = bool(player_c.call("is_cinematic_locked"))
			var trench_dist: float = Vector2(player_c.global_position.x - (-1.5), player_c.global_position.z - 34.0).length()
			var combat_silenced: bool = bool(audio.call("is_battle_music_silenced")) and not bool(audio.call("is_cinematic_music_active"))
			_assert(
				p_half > 0.30 and p_half < 0.90 and still_playing_half and p_done >= 1.0
				and not after_skip_playing and not after_skip_lb and not after_skip_locked
				and trench_dist < 4.5 and combat_silenced,
				"Hold-to-Skip (1.25s) exits cleanly to Sector 1 trench with combat music silenced (half=%.2f, trench_dist=%.2fm, silenced=%s)" % [
					p_half, trench_dist, str(combat_silenced)
				]
			)

			# Firelight 3.5s (0 flares) + Closing Dawn Transition Vignette
			if is_instance_valid(env_c):
				env_c.call("trigger_temporary_firelight", Vector3(27.5, 0.0, -212.0), 3.5, 38.0)
				await _wait_frames(2)
				_assert(
					bool(env_c.call("is_firelight_active")) and int(env_c.call("get_active_flare_count")) == 0,
					"EnvironmentLighting.trigger_temporary_firelight(3.5s) active with strictly 0 parachute flares"
				)

			if is_instance_valid(sd_c):
				sd_c.call("activate_sector", 4, false)
				await _wait_frames(2)
			var closing_ok: bool = bool(seq.call("play_sequence", "closing"))
			if is_instance_valid(env_c):
				env_c.call("_update_dawn_transition", 5.5)
			seq.call("_process", 4.0)
			await _wait_frames(4)
			var dawn_prog: float = float(env_c.call("get_dawn_transition_progress")) if is_instance_valid(env_c) else 0.0
			var closing_flares: int = int(env_c.call("get_active_flare_count")) if is_instance_valid(env_c) else -1
			_assert(
				closing_ok and bool(seq.call("is_playing")) and dawn_prog > 0.20 and closing_flares == 0,
				"Closing vignette runs begin_dawn_transition() cleanly with 0 flares (progress=%.2f)" % dawn_prog
			)

			if not is_headless:
				await _save_shot("v40_08_cinematic_dawn_closing.png")

			seq.call("skip_active_sequence")
			# Advance audio fade (0.20s on skip) so cutscene music drops cleanly to 0% (-80 dB)
			audio.call("_process", 0.35)
			await _wait_frames(2)
			_assert(
				not bool(seq.call("is_playing"))
				and not bool(audio.call("is_cinematic_music_active"))
				and bool(audio.call("is_battle_music_silenced")),
				"Closing cutscene skip silences cutscene music cleanly back to Zero-Battle-Music"
			)

	# ==========================================================================
	# SUITE 4 -- REUSABLE STAGE B MECHANICS (ROE, VEHICLE ESCORT & CH00 PROLOGUE)
	# ==========================================================================
	print("[4/5] Suite 4: ROESanctuaryZone, VehicleController Escort Mobility & ch00 Guided Prologue Toggle...")
	if is_instance_valid(battle_cin):
		var roe: Node = battle_cin.call("get_roe_sanctuary_zone") as Node
		var md_roe: Node = battle_cin.call("get_mission_director") as Node
		var hud_roe: Control = battle_cin.call("get_hud") as Control
		var probe_player: Node3D = Node3D.new()
		probe_player.name = "QAROEProbePlayer"
		root.add_child(probe_player)
		temp_nodes.append(probe_player)
		probe_player.global_position = Vector3.ZERO

		_clear_event_trackers()
		var roe_cfg: Dictionary = {
			"roe_zones": [
				{
					"id": "roe_tam_buu_qa",
					"label_vi": "CHÙA TAM BỬU — KHU TRÚ ẨN THƯỜNG DÂN",
					"center": [50.0, 0.0, 50.0],
					"radius": 12.0,
					"forbidden_weapons": ["m79", "b41", "frag", "mortar"],
					"max_violations": GameConstants.ROE_SANCTUARY_MAX_VIOLATIONS,
				}
			]
		}
		if is_instance_valid(roe):
			roe.call("configure", roe_cfg, probe_player, md_roe)
			probe_player.global_position = Vector3(50.0, 0.0, 50.0)
			roe.call("_process", 0.25)
			await _wait_frames(2)
			var entered_ok: bool = (
				_roe_entered_events.has("roe_tam_buu_qa")
				and bool(roe.call("is_player_inside_sanctuary"))
				and is_instance_valid(hud_roe)
				and bool(hud_roe.call("is_roe_banner_visible"))
			)
			_assert(entered_ok, "ROESanctuaryZone entry emits roe_sanctuary_entered & displays TacticalHUD ROE banner")

			probe_player.global_position = Vector3.ZERO
			roe.call("_process", 0.25)
			await _wait_frames(2)
			var exited_ok: bool = (
				_roe_exited_events.has("roe_tam_buu_qa")
				and not bool(roe.call("is_player_inside_sanctuary"))
				and is_instance_valid(hud_roe)
				and not bool(hud_roe.call("is_roe_banner_visible"))
			)
			_assert(exited_ok, "ROESanctuaryZone exit emits roe_sanctuary_exited & hides TacticalHUD ROE banner")

			var smoke_viol: bool = bool(roe.call("evaluate_explosion", Vector3(50.0, 0.0, 50.0), 6.0, "smoke", true))
			var akm_viol: bool = bool(roe.call("evaluate_explosion", Vector3(50.0, 0.0, 50.0), 2.0, "akm", true))
			_assert(
				not smoke_viol and not akm_viol and int(roe.call("get_violation_count")) == 0,
				"ROESanctuaryZone strictly permits smoke grenades & AKM small arms (violations=0)"
			)

			# Permanent Regression Guard V40-AUD-P1-01:
			# 1) Non-player/enemy explosion inside sanctuary right after a player explosive outside produces 0 violations (no false positive).
			# 2) Single player M79 detonation inside sanctuary increments violations by EXACTLY 1 (no double-counting).
			var ball_roe: Node = battle_cin.call("get_ballistics") as Node
			if is_instance_valid(ball_roe) and ball_roe.has_method("_detonate"):
				eb.emit_signal("weapon_fired", GameConstants.WEAPON_M79, Vector3(-40.0, 1.5, -40.0), Vector3.FORWARD, true)
				ball_roe.call(
					"_detonate",
					Vector3(-40.0, 0.0, -40.0),
					5.0,
					100.0,
					GameConstants.DamageType.EXPLOSIVE,
					GameConstants.FACTION_VN,
					"QUAN-31",
					"M79 40mm",
					ProjectileBallistics.ProjectileKind.GRENADE_40MM
				)
				ball_roe.call(
					"_detonate",
					Vector3(50.0, 0.0, 50.0),
					6.0,
					120.0,
					GameConstants.DamageType.EXPLOSIVE,
					GameConstants.FACTION_KR,
					"Linh B40",
					"B40",
					ProjectileBallistics.ProjectileKind.ROCKET
				)
				await _wait_frames(2)
				_assert(
					int(roe.call("get_violation_count")) == 0 and _roe_violation_events.is_empty() and _mission_failed_events.is_empty(),
					"[V40-AUD-P1-01] Enemy explosion inside sanctuary after player explosive outside triggers 0 ROE violations (count=%d)" % int(roe.call("get_violation_count"))
				)

				ball_roe.call(
					"_detonate",
					Vector3(50.0, 0.0, 50.0),
					6.0,
					120.0,
					GameConstants.DamageType.EXPLOSIVE,
					GameConstants.FACTION_VN,
					"QUAN-31",
					"M79 40mm",
					ProjectileBallistics.ProjectileKind.GRENADE_40MM
				)
				await _wait_frames(2)
				_assert(
					int(roe.call("get_violation_count")) == 1
					and _roe_violation_events.size() == 1
					and not _mission_failed_events.is_empty(),
					"[V40-AUD-P1-01] Single player M79 inside sanctuary increments ROE violations by EXACTLY 1 (count=%d, events=%d) & triggers mission_failed" % [
						int(roe.call("get_violation_count")),
						_roe_violation_events.size(),
					]
				)
			else:
				var m79_viol: bool = bool(roe.call("evaluate_explosion", Vector3(50.0, 0.0, 50.0), 6.0, "m79", true))
				await _wait_frames(2)
				_assert(
					m79_viol
					and int(roe.call("get_violation_count")) == 1
					and not _roe_violation_events.is_empty()
					and not _mission_failed_events.is_empty(),
					"ROESanctuaryZone M79 explosion triggers roe_violation_triggered & mission_failed cleanly"
				)

		root.remove_child(probe_player)
		temp_nodes.erase(probe_player)
		probe_player.queue_free()

	main_node.call("return_to_menu")
	await _wait_frames(4)

	# VehicleController Escort Mobility (tank_t54, vn)
	_vehicle_mobility_events.clear()
	var veh: VehicleController = VehicleController.new()
	veh.name = "QAT54EscortVehicle"
	root.add_child(veh)
	temp_nodes.append(veh)
	veh.configure_vehicle("t54_escort_qa", "tank_t54", GameConstants.FACTION_VN, [Vector3(0.0, 0.0, -40.0)], null)
	await _wait_frames(2)

	var init_mobile: bool = not veh.is_immobilized()
	veh.apply_track_damage(50.0)
	var immo_now: bool = veh.is_immobilized()
	var turret_ready: bool = veh.is_alive() and is_instance_valid(veh.get_turret_node())
	var saw_immo_sig: bool = false
	for mev in _vehicle_mobility_events:
		if str(mev.get("vehicle_id", "")) == "t54_escort_qa" and bool(mev.get("is_immobilized", false)):
			saw_immo_sig = true
			break
	_assert(
		init_mobile and immo_now and saw_immo_sig and turret_ready,
		"VehicleController.apply_track_damage() immobilizes T-54, emits vehicle_mobility_changed & keeps defensive turret armed"
	)

	# Step deterministic field repair over VEHICLE_TRACK_REPAIR_SEC (10.0s)
	for _step in range(21):
		veh._physics_process(0.5)
	var repaired_ok: bool = not veh.is_immobilized() and is_equal_approx(veh.get_repair_progress(), 1.0)
	var saw_repair_sig: bool = false
	for mev2 in _vehicle_mobility_events:
		if (
			str(mev2.get("vehicle_id", "")) == "t54_escort_qa"
			and not bool(mev2.get("is_immobilized", true))
			and is_equal_approx(float(mev2.get("repair_progress", 0.0)), 1.0)
		):
			saw_repair_sig = true
			break
	_assert(
		repaired_ok and saw_repair_sig,
		"VehicleController auto-repairs tracks after %.1fs (immobilized=%s, repair=%.2f)" % [
			GameConstants.VEHICLE_TRACK_REPAIR_SEC, str(veh.is_immobilized()), veh.get_repair_progress()
		]
	)

	root.remove_child(veh)
	temp_nodes.erase(veh)
	veh.queue_free()
	await _wait_frames(2)

	# ch00_thao_truong Dual Mode: Default Free Firing Range vs Guided Campaign Prologue
	var battle_free: Node = main_node.call("start_chapter_direct", GameConstants.SANDBOX_CHAPTER_ID) as Node
	await _wait_frames(5)
	_assert(
		is_instance_valid(battle_free) and not bool(battle_free.call("is_prologue_mode")),
		"ch00_thao_truong default deploy preserves Free Firing Range (prologue_mode == false)"
	)
	main_node.call("return_to_menu")
	await _wait_frames(4)

	var main_menu: Control = main_node.call("get_main_menu") as Control
	var mb_pro: Control = main_node.call("get_motion_briefing_player") as Control

	# Permanent Regression Guard: Redesigned 5-Phase Historical Story Campaign MainMenu (1975-1989, 22 milestones)
	if is_instance_valid(main_menu):
		var phase_cnt: int = int(main_menu.call("get_phase_count")) if main_menu.has_method("get_phase_count") else -1
		var milestone_cnt: int = int(main_menu.call("get_total_milestone_count")) if main_menu.has_method("get_total_milestone_count") else -1
		_assert(
			phase_cnt == 5 and milestone_cnt == 22,
			"MainMenu 5-Phase Story Campaign exposes 5 phases & 22 milestones (phases=%d, milestones=%d)" % [phase_cnt, milestone_cnt]
		)

		var legacy_row: Node = main_menu.find_child("TimelineCardsRow", true, false)
		var legacy_card: Node = main_menu.find_child("Card_ch01_xa_mat_1977", true, false)
		var legacy_unlock_btn: Button = _find_button_with_text(main_menu, "MỞ KHÓA 5 CHƯƠNG")
		_assert(
			legacy_row == null and legacy_card == null and legacy_unlock_btn == null,
			"Legacy 5-chapter flat timeline & unlock button are completely removed from MainMenu"
		)

		var phase_row: Node = main_menu.find_child("PhaseTimelineRow", true, false)
		var missing_phase_cards: Array[String] = []
		for p_idx in range(1, 6):
			var p_card_name: String = "PhaseCard_phase_%d" % p_idx
			if main_menu.find_child(p_card_name, true, false) == null:
				missing_phase_cards.append(p_card_name)
		_assert(
			phase_row != null and missing_phase_cards.is_empty(),
			"MainMenu exposes PhaseTimelineRow & all 5 phase cards PhaseCard_phase_1..5 (missing=%s)" % str(missing_phase_cards)
		)

		var has_nav_api: bool = (
			main_menu.has_method("select_phase")
			and main_menu.has_method("select_milestone")
			and main_menu.has_method("is_selected_milestone_playable")
		)
		var p1_m00_ok: bool = false
		var p1_m01_ok: bool = false
		var p1_m02_upcoming: bool = false
		var p2_m06_upcoming: bool = false
		var p5_m20_upcoming: bool = false
		if has_nav_api:
			main_menu.call("select_phase", "phase_1")
			main_menu.call("select_milestone", "m00_prologue")
			p1_m00_ok = bool(main_menu.call("is_selected_milestone_playable"))
			main_menu.call("select_milestone", "m01_xa_mat")
			p1_m01_ok = bool(main_menu.call("is_selected_milestone_playable"))
			main_menu.call("select_milestone", "m02_lo_go")
			p1_m02_upcoming = not bool(main_menu.call("is_selected_milestone_playable"))
			main_menu.call("select_phase", "phase_2")
			main_menu.call("select_milestone", "m06_phnom_penh")
			p2_m06_upcoming = not bool(main_menu.call("is_selected_milestone_playable"))
			main_menu.call("select_phase", "phase_5")
			main_menu.call("select_milestone", "m20_ngay_tro_ve")
			p5_m20_upcoming = not bool(main_menu.call("is_selected_milestone_playable"))
			main_menu.call("select_phase", "phase_1")
			await _wait_frames(1)
		_assert(
			has_nav_api and p1_m00_ok and p1_m01_ok and p1_m02_upcoming and p2_m06_upcoming and p5_m20_upcoming,
			"MainMenu 5-Phase browsing verified: m00/m01 playable=%s/%s, m02/m06/m20 upcoming=%s/%s/%s" % [
				str(p1_m00_ok), str(p1_m01_ok), str(p1_m02_upcoming), str(p2_m06_upcoming), str(p5_m20_upcoming)
			]
		)

	_clear_event_trackers()
	eb.emit_signal("prologue_mode_requested", true)
	if is_instance_valid(main_menu):
		main_menu.emit_signal("deploy_chapter_requested", GameConstants.SANDBOX_CHAPTER_ID)
	await _wait_frames(4)

	var pro_mb_playing: bool = is_instance_valid(mb_pro) and bool(mb_pro.call("is_playing"))
	var pro_mb_id: String = str(mb_pro.call("get_active_briefing_id")) if is_instance_valid(mb_pro) else ""
	var pro_mb_plates: int = int(mb_pro.call("get_loaded_plate_count")) if is_instance_valid(mb_pro) else 0
	_assert(
		pro_mb_playing and pro_mb_id == "briefing_ch00_prologue" and pro_mb_plates == 3,
		"ch00 Guided Prologue launches 1975-1977 Tier-2 MotionBriefingPlayer with 3 plates (id='%s', plates=%d)" % [pro_mb_id, pro_mb_plates]
	)

	if is_instance_valid(mb_pro) and bool(mb_pro.call("is_playing")):
		mb_pro.call("skip_briefing")
		await _wait_frames(6)

	var battle_pro: Node = main_node.call("get_active_battle") as Node
	var pro_seq: Node = battle_pro.call("get_cinematic_sequencer") as Node if is_instance_valid(battle_pro) else null
	var pro_has_seqs: bool = (
		is_instance_valid(pro_seq)
		and bool(pro_seq.call("has_sequence", "opening"))
		and bool(pro_seq.call("has_sequence", "closing"))
	)
	_assert(
		is_instance_valid(battle_pro) and bool(battle_pro.call("is_prologue_mode")) and pro_has_seqs,
		"ch00 Guided Prologue boots BattleLevel in prologue_mode == true with prologue_cinematics (opening & closing)"
	)
	if is_instance_valid(pro_seq) and bool(pro_seq.call("is_playing")):
		pro_seq.call("skip_active_sequence")
		await _wait_frames(2)

	main_node.call("return_to_menu")
	await _wait_frames(4)
	_assert(main_node.call("get_active_battle") == null, "Main.return_to_menu() tore down ch00 Guided Prologue cleanly")

	# ==========================================================================
	# SUITE 5 -- ZERO-LEAK TEARDOWN & SUMMARY
	# ==========================================================================
	print("[5/5] Suite 5: Zero-Leak Teardown & Summary...")
	await _finish_and_quit(
		eb, cs, dlc, audio, main_node, temp_nodes,
		had_orig_save, orig_save_bytes, cp_path, had_orig_cp, orig_cp_bytes,
		orig_cs_snap, orig_mouse_mode, orig_auto_refresh, orphan_baseline
	)


func _finish_and_quit(
	eb: Node,
	cs: Node,
	dlc: Node,
	audio: Node,
	main_node: Node,
	temp_nodes: Array[Node],
	had_orig_save: bool,
	orig_save_bytes: PackedByteArray,
	cp_path: String,
	had_orig_cp: bool,
	orig_cp_bytes: PackedByteArray,
	orig_cs_snap: Dictionary,
	orig_mouse_mode: Input.MouseMode,
	orig_auto_refresh: bool,
	orphan_baseline: int
) -> void:
	paused = false
	_disconnect_eb_trackers(eb)

	for tn in temp_nodes:
		if is_instance_valid(tn):
			if tn.get_parent() != null:
				tn.get_parent().remove_child(tn)
			tn.queue_free()
	temp_nodes.clear()

	if is_instance_valid(main_node):
		if main_node.get_parent() != null:
			main_node.get_parent().remove_child(main_node)
		main_node.queue_free()

	if is_instance_valid(audio) and audio.has_method("stop_all_gameplay_audio"):
		audio.call("stop_all_gameplay_audio")
	if is_instance_valid(audio) and audio.has_method("set_cinematic_music_active"):
		audio.call("set_cinematic_music_active", false, 0.0)

	if is_instance_valid(dlc) and dlc.has_method("set_auto_refresh_enabled"):
		dlc.call("set_auto_refresh_enabled", orig_auto_refresh)

	if had_orig_save:
		_write_file_bytes(SAVE_PATH, orig_save_bytes)
	elif FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)

	if had_orig_cp:
		_write_file_bytes(cp_path, orig_cp_bytes)
		if is_instance_valid(cs) and cs.has_method("load_active_checkpoint"):
			cs.call("load_active_checkpoint")
	else:
		if is_instance_valid(cs) and cs.has_method("clear_active_checkpoint"):
			cs.call("clear_active_checkpoint", true)
		elif FileAccess.file_exists(cp_path):
			DirAccess.remove_absolute(cp_path)

	_restore_campaign_state(cs, orig_cs_snap)

	if is_instance_valid(audio) and audio.has_method("apply_volume_settings"):
		audio.call("apply_volume_settings")

	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = orig_mouse_mode

	await _wait_frames(4)

	var orphan_after: int = Node.get_orphan_node_ids().size()
	var orphan_delta: int = orphan_after - orphan_baseline
	_assert(
		orphan_delta <= 0,
		"Zero leaked orphan nodes after full teardown (before=%d, after=%d, delta=%d)" % [orphan_baseline, orphan_after, orphan_delta]
	)
	if orphan_delta > 0:
		var ids: Array[int] = Node.get_orphan_node_ids()
		var sample_n: int = mini(ids.size(), 10)
		for i in range(sample_n):
			var obj: Object = instance_from_id(ids[i])
			printerr("    [ORPHAN] id=%d obj=%s" % [ids[i], str(obj)])

	_finished = true
	print("=== QA GATE 15 SUMMARY: PASSED=%d FAILED=%d ===" % [_passed, _failed])
	if _failed == 0:
		print("[PASS] QA GATE 15 (V4.0.0 STAGE B REUSABLE CORE & CH01 XA MAT VERTICAL SLICE) PASSED!")
	else:
		printerr("[FAIL] QA GATE 15 FAILED WITH %d ERROR(S)!" % _failed)
	quit(0 if _failed == 0 else 1)


# ==============================================================================
# HELPERS
# ==============================================================================

func _clear_event_trackers() -> void:
	_sector_changed_events.clear()
	_sector_retired_events.clear()
	_checkpoint_events.clear()
	_motion_started_ids.clear()
	_motion_finished_events.clear()
	_cinematic_started_events.clear()
	_cinematic_finished_events.clear()
	_subtitle_events.clear()
	_roe_entered_events.clear()
	_roe_exited_events.clear()
	_roe_violation_events.clear()
	_mission_failed_events.clear()
	_vehicle_mobility_events.clear()


func _connect_eb_trackers(eb: Node) -> void:
	if eb == null:
		return
	var pairs: Array = [
		["sector_changed", _on_sector_changed],
		["sector_retired", _on_sector_retired],
		["checkpoint_reached", _on_checkpoint_reached],
		["motion_briefing_started", _on_motion_briefing_started],
		["motion_briefing_finished", _on_motion_briefing_finished],
		["cinematic_started", _on_cinematic_started],
		["cinematic_finished", _on_cinematic_finished],
		["cinematic_subtitle_shown", _on_cinematic_subtitle_shown],
		["roe_sanctuary_entered", _on_roe_entered],
		["roe_sanctuary_exited", _on_roe_exited],
		["roe_violation_triggered", _on_roe_violation],
		["mission_failed", _on_mission_failed],
		["vehicle_mobility_changed", _on_vehicle_mobility_changed],
	]
	for p in pairs:
		var sig: String = str(p[0])
		var cb: Callable = p[1] as Callable
		if eb.has_signal(sig) and not eb.is_connected(sig, cb):
			eb.connect(sig, cb)


func _disconnect_eb_trackers(eb: Node) -> void:
	if not is_instance_valid(eb):
		return
	var pairs: Array = [
		["sector_changed", _on_sector_changed],
		["sector_retired", _on_sector_retired],
		["checkpoint_reached", _on_checkpoint_reached],
		["motion_briefing_started", _on_motion_briefing_started],
		["motion_briefing_finished", _on_motion_briefing_finished],
		["cinematic_started", _on_cinematic_started],
		["cinematic_finished", _on_cinematic_finished],
		["cinematic_subtitle_shown", _on_cinematic_subtitle_shown],
		["roe_sanctuary_entered", _on_roe_entered],
		["roe_sanctuary_exited", _on_roe_exited],
		["roe_violation_triggered", _on_roe_violation],
		["mission_failed", _on_mission_failed],
		["vehicle_mobility_changed", _on_vehicle_mobility_changed],
	]
	for p in pairs:
		var sig: String = str(p[0])
		var cb: Callable = p[1] as Callable
		if eb.has_signal(sig) and eb.is_connected(sig, cb):
			eb.disconnect(sig, cb)


func _place_player_pov(player: Node3D, lb: Node, xz_pos: Vector3, yaw_rad: float, pitch_deg: float) -> void:
	var gy: float = xz_pos.y
	if is_instance_valid(lb) and lb.has_method("get_ground_height"):
		gy = float(lb.call("get_ground_height", xz_pos.x, xz_pos.z))
	player.global_position = Vector3(xz_pos.x, gy + 0.08, xz_pos.z)
	player.rotation = Vector3(0.0, yaw_rad, 0.0)
	var hp_v: Variant = player.get("head_pivot")
	if hp_v is Node3D and is_instance_valid(hp_v):
		(hp_v as Node3D).rotation = Vector3(deg_to_rad(pitch_deg), 0.0, 0.0)
	if player is CharacterBody3D:
		(player as CharacterBody3D).velocity = Vector3.ZERO


func _find_skeleton_recursive(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for ch in node.get_children():
		var found: Skeleton3D = _find_skeleton_recursive(ch)
		if found != null:
			return found
	return null


func _find_anim_player_recursive(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for ch in node.get_children():
		var found: AnimationPlayer = _find_anim_player_recursive(ch)
		if found != null:
			return found
	return null


func _find_button_with_text(node: Node, needle: String) -> Button:
	if node == null:
		return null
	var needle_low: String = needle.strip_edges().to_lower()
	if node is Button:
		var btn: Button = node as Button
		if btn.text.to_lower().contains(needle_low):
			return btn
	for ch in node.get_children():
		var found: Button = _find_button_with_text(ch, needle)
		if found != null:
			return found
	return null


func _is_version_at_least(ver_str: String, min_maj: int, min_min: int, min_patch: int) -> bool:
	var parts: PackedStringArray = ver_str.strip_edges().split(".")
	if parts.size() < 3:
		return false
	if not parts[0].is_valid_int() or not parts[1].is_valid_int() or not parts[2].is_valid_int():
		return false
	var maj: int = int(parts[0])
	var minor: int = int(parts[1])
	var pat: int = int(parts[2])
	if maj != min_maj:
		return maj > min_maj
	if minor != min_min:
		return minor > min_min
	return pat >= min_patch


func _sample_live_draw_calls() -> int:
	await RenderingServer.frame_post_draw
	var dc: int = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	if dc <= 0:
		dc = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	return dc


func _save_shot(fname: String) -> void:
	await RenderingServer.frame_post_draw
	var tex: ViewportTexture = root.get_texture()
	if tex == null:
		printerr("  [SHOT FAIL] Null root viewport texture for %s" % fname)
		return
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		printerr("  [SHOT FAIL] Empty viewport image for %s" % fname)
		return
	DirAccess.make_dir_recursive_absolute(_capture_dir)
	var out_path: String = _capture_dir.rstrip("/\\") + "/" + fname
	var err: Error = img.save_png(out_path)
	if err == OK:
		var lum: Dictionary = _measure_image_luminance(img)
		print("  [SHOT] Saved %s (%dx%d | mean_luma=%.3f, crushed=%.2f%%, clipped=%.2f%%)" % [
			out_path,
			img.get_width(),
			img.get_height(),
			float(lum["mean"]),
			float(lum["crushed_pct"]),
			float(lum["clipped_pct"]),
		])
	else:
		printerr("  [SHOT FAIL] Could not save %s (err=%d)" % [out_path, int(err)])


func _measure_image_luminance(img: Image) -> Dictionary:
	var w: int = img.get_width()
	var h: int = img.get_height()
	if w <= 0 or h <= 0:
		return {"mean": 0.0, "crushed_pct": 0.0, "clipped_pct": 0.0}
	var step: int = 8
	var sum_luma: float = 0.0
	var crushed: int = 0
	var clipped: int = 0
	var count: int = 0
	for y in range(0, h, step):
		for x in range(0, w, step):
			var c: Color = img.get_pixel(x, y)
			var l: float = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			sum_luma += l
			if l < 0.04:
				crushed += 1
			elif l > 0.98:
				clipped += 1
			count += 1
	var denom: float = maxf(float(count), 1.0)
	return {
		"mean": sum_luma / denom,
		"crushed_pct": (float(crushed) / denom) * 100.0,
		"clipped_pct": (float(clipped) / denom) * 100.0,
	}


func _snapshot_campaign_state(cs: Node) -> Dictionary:
	if cs == null:
		return {}
	var snap: Dictionary = {}
	var props: Array[String] = [
		"current_chapter_id",
		"auto_ads_on_fire",
		"ads_hold_mode",
		"master_volume",
		"sfx_volume",
		"music_volume",
		"show_touch_controls",
		"graphics_quality",
		"target_fps",
		"camera_fov",
		"brightness",
		"difficulty",
	]
	for p in props:
		if p in cs:
			snap[p] = cs.get(p)
	return snap


func _restore_campaign_state(cs: Node, snap: Dictionary) -> void:
	if cs == null or snap.is_empty():
		return
	for k in snap.keys():
		if k in cs:
			cs.set(k, snap[k])
	if cs.has_method("apply_runtime_settings"):
		cs.call("apply_runtime_settings")


func _read_file_bytes(path: String) -> PackedByteArray:
	if not FileAccess.file_exists(path):
		return PackedByteArray()
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return PackedByteArray()
	var data: PackedByteArray = f.get_buffer(f.get_length())
	f.close()
	return data


func _write_file_bytes(path: String, data: PackedByteArray) -> bool:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(data)
	f.flush()
	f.close()
	return true
