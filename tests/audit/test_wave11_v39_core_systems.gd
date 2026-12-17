extends SceneTree

# Official QA Gate 11 Master Suite -- V3.9.0 Core Pure MilSim Systems
# Covers:
#   Suite 1 (TN-390): Tactical AI 2.0 (Grenade Evasion, Coordinated Flanking, 53-Bone/14-Clip Rigs & Directional Flinch)
#   Suite 2 (TN-391): Real 2K PBR & Sharp 2K HDRI pack_hd_textures.pck Runtime Mount & Live Toggle
#   Suite 3 (TN-392): Modular Enterable Indochina Architecture Kit on ch00_thao_truong (Stairs, Doorways, Firing Slits & Interior Cover)
#   Suite 4 (TN-393): Reusable SetpieceDirector, Mid-Mission Checkpoint Progression Core & QA-V38-07 Mortar+Swap Fix
#   Suite 5: Clean Teardown, Live Vulkan Draw Calls (< 350) & Zero Orphan Leak Gate (orphan_delta == 0)
#
# Runs cleanly in BOTH Headless (--headless --audio-driver Dummy) and Live Vulkan modes.
# Strictly isolates CampaignState save/checkpoint and DLCManager paths so real user state is NEVER polluted.

const SetpieceDirectorScript: GDScript = preload("res://gameplay/SetpieceDirector.gd")
const CharacterRigAnimatorScript: GDScript = preload("res://gameplay/CharacterRigAnimator.gd")

const SAVE_PATH: String = "user://cttn77_campaign_save.json"
const QA_CHECKPOINT_PATH: String = "user://qa_wave11_checkpoint.json"
const QA_DLC_ROOT: String = "user://dlc_qa_wave11"
const MAIN_SCENE_PATH: String = "res://scenes/Main.tscn"
const SOLDIER_VN_GLB: String = "res://assets/models/characters/soldier_vn_body.glb"
const ENEMY_KR_GLB: String = "res://assets/models/characters/enemy_kr_body.glb"
const MAX_LIVE_DRAW_CALLS: int = 350
const WATCHDOG_TIMEOUT_SEC: float = 160.0

const REQUIRED_CHAR_14_CLIPS: Array[String] = [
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
]

var _passed: int = 0
var _failed: int = 0
var _finished: bool = false

# EventBus probe state (named callbacks for clean disconnect and 0 leaks)
var _grenade_threats_seen: Array[Dictionary] = []
var _hd_toggle_events: Array[bool] = []
var _checkpoint_events: Array[Dictionary] = []
var _banner_events: Array[Dictionary] = []
var _tracked_evading_enemy: EnemyAIController = null
var _tracked_evading_squad: SquadAIController = null
var _shots_during_enemy_evade: int = 0
var _shots_during_squad_evade: int = 0


func _init() -> void:
	create_timer(WATCHDOG_TIMEOUT_SEC).timeout.connect(func() -> void:
		if not _finished:
			printerr("[TIMEOUT] test_wave11_v39_core_systems exceeded %.0fs watchdog!" % WATCHDOG_TIMEOUT_SEC)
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


func _wait_frames(count: int) -> void:
	for _i in range(count):
		await process_frame


func _wait_physics(count: int) -> void:
	for _i in range(count):
		await physics_frame


func _on_grenade_threat_active(grenade_id: int, world_pos: Vector3, blast_radius: float, faction: String, fuse_remaining: float) -> void:
	_grenade_threats_seen.append({
		"id": grenade_id,
		"pos": world_pos,
		"radius": blast_radius,
		"faction": faction,
		"fuse": fuse_remaining,
	})


func _on_weapon_fired(weapon_id: String, muzzle_pos: Vector3, _direction: Vector3, is_player: bool) -> void:
	if is_player:
		return
	if is_instance_valid(_tracked_evading_enemy) and _tracked_evading_enemy.is_evading_grenade():
		if not weapon_id.begins_with("squad_") and muzzle_pos.distance_to(_tracked_evading_enemy.global_position) <= 2.4:
			_shots_during_enemy_evade += 1
	if is_instance_valid(_tracked_evading_squad) and _tracked_evading_squad.is_evading_grenade():
		if weapon_id.begins_with("squad_") and muzzle_pos.distance_to(_tracked_evading_squad.global_position) <= 2.4:
			_shots_during_squad_evade += 1


func _on_dlc_hd_textures_toggled(enabled: bool) -> void:
	_hd_toggle_events.append(enabled)


func _on_checkpoint_reached(checkpoint_id: String, objective_index: int, label_vi: String) -> void:
	_checkpoint_events.append({
		"checkpoint_id": checkpoint_id,
		"objective_index": objective_index,
		"label_vi": label_vi,
	})


func _on_cinematic_banner_shown(title: String, subtitle: String, duration: float) -> void:
	_banner_events.append({
		"title": title,
		"subtitle": subtitle,
		"duration": duration,
	})


func _run() -> void:
	var is_headless: bool = (DisplayServer.get_name() == "headless")
	print("=== QA GATE 11: V3.9.0 AI 2.0, 2K PBR/HDRI DLC, ENTERABLE KIT & SETPIECE/CHECKPOINT CORE (headless=%s) ===" % str(is_headless))

	await _wait_frames(2)

	var eb: Node = root.get_node_or_null("EventBus")
	var cs: Node = root.get_node_or_null("CampaignState")
	var cat: Node = root.get_node_or_null("DataCatalog")
	var dlc: Node = root.get_node_or_null("DLCManager")
	var audio: Node = root.get_node_or_null("AudioManager")

	_assert(eb != null, "EventBus autoload active")
	_assert(cs != null, "CampaignState autoload active")
	_assert(cat != null, "DataCatalog autoload active")
	_assert(dlc != null, "DLCManager autoload active")

	# Snapshot user save, CampaignState prefs & mouse mode for spotless restoration
	var had_orig_save: bool = FileAccess.file_exists(SAVE_PATH)
	var orig_save_bytes: PackedByteArray = _read_file_bytes(SAVE_PATH) if had_orig_save else PackedByteArray()
	var orig_cs_snap: Dictionary = _snapshot_campaign_state(cs)
	var orig_mouse_mode: Input.MouseMode = Input.mouse_mode if not is_headless else Input.MOUSE_MODE_VISIBLE

	if cat != null and cat.has_method("reload_all"):
		cat.call("reload_all")

	# Isolate checkpoint & DLC paths so real user data is never touched
	if cs != null and cs.has_method("set_checkpoint_path_override"):
		cs.call("set_checkpoint_path_override", QA_CHECKPOINT_PATH)
		cs.call("clear_active_checkpoint", true)
	if dlc != null:
		if dlc.has_method("set_auto_refresh_enabled"):
			dlc.call("set_auto_refresh_enabled", false)
		_remove_dir_recursive(QA_DLC_ROOT)
		if dlc.has_method("set_dlc_root_override"):
			dlc.call("set_dlc_root_override", QA_DLC_ROOT)

	await _wait_frames(2)
	var orphan_baseline: int = Node.get_orphan_node_ids().size()
	var temp_nodes: Array[Node] = []
	var main_node: Node = null

	if eb == null or cs == null or cat == null or dlc == null:
		await _finish_and_quit(eb, cs, dlc, audio, main_node, temp_nodes, had_orig_save, orig_save_bytes, orig_cs_snap, orig_mouse_mode, orphan_baseline)
		return

	# Connect named EventBus probes
	if eb.has_signal("grenade_threat_active"):
		eb.connect("grenade_threat_active", _on_grenade_threat_active)
	if eb.has_signal("weapon_fired"):
		eb.connect("weapon_fired", _on_weapon_fired)
	if eb.has_signal("dlc_hd_textures_toggled"):
		eb.connect("dlc_hd_textures_toggled", _on_dlc_hd_textures_toggled)
	if eb.has_signal("checkpoint_reached"):
		eb.connect("checkpoint_reached", _on_checkpoint_reached)
	if eb.has_signal("cinematic_banner_shown"):
		eb.connect("cinematic_banner_shown", _on_cinematic_banner_shown)

	# ==========================================================================
	# SUITE 1 (TN-390): TACTICAL AI 2.0 -- RIGS, GRENADE EVASION, FLANKING & FLINCH
	# ==========================================================================
	print("[1/5] Suite 1 (TN-390): 53-Bone/14-Clip Rigs, Grenade Evasion, Coordinated Flanking & Directional Flinch...")

	for rig_spec in [[SOLDIER_VN_GLB, "soldier_vn_body.glb"], [ENEMY_KR_GLB, "enemy_kr_body.glb"]]:
		var glb_path: String = str(rig_spec[0])
		var glb_label: String = str(rig_spec[1])
		var res_ok: bool = ResourceLoader.exists(glb_path)
		_assert(res_ok, "%s exists at %s" % [glb_label, glb_path])
		if res_ok:
			var ps: PackedScene = load(glb_path) as PackedScene
			if ps != null:
				var inst: Node3D = ps.instantiate() as Node3D
				root.add_child(inst)
				var skel: Skeleton3D = _find_node_of_type(inst, "Skeleton3D") as Skeleton3D
				var ap: AnimationPlayer = _find_node_of_type(inst, "AnimationPlayer") as AnimationPlayer
				_assert(
					skel != null and skel.get_bone_count() == 53,
					"%s Skeleton3D has 53 bones (got %d)" % [glb_label, skel.get_bone_count() if skel != null else 0]
				)
				var missing_clips: Array[String] = []
				var found_count: int = 0
				if ap != null:
					var norm_set: Dictionary = {}
					for raw_c in ap.get_animation_list():
						var s_c: String = str(raw_c)
						var sl: int = s_c.rfind("/")
						norm_set[s_c.substr(sl + 1) if sl >= 0 else s_c] = true
					found_count = norm_set.size()
					for req_c in REQUIRED_CHAR_14_CLIPS:
						if not norm_set.has(req_c):
							missing_clips.append(req_c)
				else:
					missing_clips = REQUIRED_CHAR_14_CLIPS.duplicate()
				_assert(
					missing_clips.is_empty() and found_count >= 14,
					"%s has all 14 character animation clips (found=%d, missing=%s)" % [glb_label, found_count, str(missing_clips)]
				)
				root.remove_child(inst)
				inst.queue_free()
				await _wait_frames(1)

	# Boot live Main -> ch00_thao_truong
	var main_ps: PackedScene = load(MAIN_SCENE_PATH) as PackedScene
	_assert(main_ps != null, "Main.tscn loaded for v3.9.0 live suites")
	if main_ps == null:
		await _finish_and_quit(eb, cs, dlc, audio, main_node, temp_nodes, had_orig_save, orig_save_bytes, orig_cs_snap, orig_mouse_mode, orphan_baseline)
		return

	_banner_events.clear()
	_checkpoint_events.clear()
	main_node = main_ps.instantiate()
	root.add_child(main_node)
	await _wait_frames(3)

	var battle: Node = main_node.call("start_chapter_direct", GameConstants.SANDBOX_CHAPTER_ID) as Node
	await _wait_frames(4)
	_assert(battle != null and is_instance_valid(battle), "Launched live ch00_thao_truong BattleLevel cleanly")
	if battle == null:
		await _finish_and_quit(eb, cs, dlc, audio, main_node, temp_nodes, had_orig_save, orig_save_bytes, orig_cs_snap, orig_mouse_mode, orphan_baseline)
		return

	var player: PlayerController = battle.call("get_player") as PlayerController
	var squad_arr: Array = battle.call("get_squad") as Array
	var md: MissionDirector = battle.call("get_mission_director") as MissionDirector
	var lb: Node = battle.call("get_level_builder") as Node
	var env_light: EnvironmentLighting = battle.call("get_environment_lighting") as EnvironmentLighting
	var hud: Control = battle.call("get_hud") as Control
	var pause_ui: Control = battle.call("get_pause_ui") as Control
	var aar_ui: Control = battle.call("get_after_action_ui") as Control
	var ballistics: ProjectileBallistics = battle.call("get_ballistics") as ProjectileBallistics
	var mortar: MortarDesignator = battle.call("get_mortar_designator") as MortarDesignator

	# Capture initial obj_ch00_01 briefing banner state right after launch (for Suite 4!)
	var initial_banner_state: Dictionary = hud.call("get_active_cinematic_banner") as Dictionary if is_instance_valid(hud) else {}
	var initial_banner_visible: bool = bool(initial_banner_state.get("visible", false))
	var initial_banner_events: int = _banner_events.size()

	# 1a. Live Grenade Evasion on Enemy AI & Squad AI (real ProjectileBallistics.spawn_frag_grenade + EventBus)
	var all_enemies: Array = md.get_all_enemies() if is_instance_valid(md) else []
	var ev_enemy: EnemyAIController = null
	var flank_enemies: Array[EnemyAIController] = []
	for en_v in all_enemies:
		var en: EnemyAIController = en_v as EnemyAIController
		if is_instance_valid(en) and en.is_alive() and not en.is_static and en.move_speed > 0.5:
			if ev_enemy == null:
				ev_enemy = en
			flank_enemies.append(en)

	var ev_squad: SquadAIController = null
	for sq_v in squad_arr:
		var sq: SquadAIController = sq_v as SquadAIController
		if is_instance_valid(sq) and sq.is_alive():
			ev_squad = sq
			break

	_assert(ev_enemy != null and ev_squad != null, "Located alive mobile Enemy & Squadmate for Grenade Evasion QA")
	if ev_enemy != null and ev_squad != null and is_instance_valid(ballistics):
		_tracked_evading_enemy = ev_enemy
		_tracked_evading_squad = ev_squad
		_shots_during_enemy_evade = 0
		_shots_during_squad_evade = 0
		_grenade_threats_seen.clear()

		var en_origin: Vector3 = ev_enemy.global_position
		var sq_origin: Vector3 = ev_squad.global_position
		var en_gren_pos: Vector3 = en_origin + Vector3(1.1, 0.35, 0.0)
		var sq_gren_pos: Vector3 = sq_origin + Vector3(1.1, 0.35, 0.0)

		# Real ProjectileBallistics.spawn_frag_grenade near enemy (long 3.5s fuse so it does not kill enemy mid-test)
		var real_frag: Node3D = ballistics.spawn_frag_grenade(en_gren_pos, Vector3.ZERO, 3.5, GameConstants.FACTION_VN, "QUAN-31")
		_assert(real_frag != null and _grenade_threats_seen.size() >= 1, "ProjectileBallistics.spawn_frag_grenade broadcasts EventBus.grenade_threat_active")
		var real_gid: int = int(_grenade_threats_seen[0].get("id", -1)) if not _grenade_threats_seen.is_empty() else -1

		# Broadcast hostile grenade threat near squadmate
		var sq_gid: int = 99101
		eb.emit_signal("grenade_threat_active", sq_gid, sq_gren_pos, 6.5, GameConstants.FACTION_KR, 2.5)

		await _wait_physics(2)
		var en_entered_evade: bool = ev_enemy.is_evading_grenade() and ev_enemy.get_ai_state() == EnemyAIController.AIState.EVADE_GRENADE
		var sq_entered_evade: bool = ev_squad.is_evading_grenade() and ev_squad.get_state_name() == "EVADE_GRENADE"
		_assert(
			en_entered_evade and ev_enemy.get_grenade_evasions_count() >= 1,
			"Enemy AI enters EVADE_GRENADE cleanly (evasions=%d, state=%d)" % [ev_enemy.get_grenade_evasions_count(), ev_enemy.get_ai_state()]
		)
		_assert(
			sq_entered_evade and ev_squad.get_grenade_evasions_count() >= 1,
			"Squad AI enters EVADE_GRENADE cleanly (evasions=%d, state=%s)" % [ev_squad.get_grenade_evasions_count(), ev_squad.get_state_name()]
		)

		# Step 36 physics frames (~0.6s) to verify sprint away from blast and zero shots fired while evading
		await _wait_physics(36)
		var en_dist_after: float = Vector2(ev_enemy.global_position.x - en_gren_pos.x, ev_enemy.global_position.z - en_gren_pos.z).length()
		var sq_dist_after: float = Vector2(ev_squad.global_position.x - sq_gren_pos.x, ev_squad.global_position.z - sq_gren_pos.z).length()
		_assert(en_dist_after > 2.2, "Enemy AI physically sprints away from frag blast (1.1m -> %.2fm)" % en_dist_after)
		_assert(sq_dist_after > 2.2, "Squad AI physically sprints away from frag blast (1.1m -> %.2fm)" % sq_dist_after)
		_assert(
			_shots_during_enemy_evade == 0 and _shots_during_squad_evade == 0,
			"Zero shots fired by Enemy or Squad AI while evading grenade (enemy=%d, squad=%d)" % [_shots_during_enemy_evade, _shots_during_squad_evade]
		)

		# Clear threats -> both exit EVADE_GRENADE cleanly
		ballistics.clear_all_projectiles()
		if real_gid >= 0:
			eb.emit_signal("grenade_threat_cleared", real_gid)
		eb.emit_signal("grenade_threat_cleared", sq_gid)
		await _wait_physics(3)
		_assert(
			(not ev_enemy.is_evading_grenade()) and (not ev_squad.is_evading_grenade()),
			"grenade_threat_cleared cleanly exits EVADE_GRENADE on both Enemy & Squad AI"
		)
		_tracked_evading_enemy = null
		_tracked_evading_squad = null

	# 1b. Multi-AI Coordinated Flanking (opposite sides or >= 6m target separation)
	_assert(flank_enemies.size() >= 2, "Found >= 2 mobile enemies for Coordinated Flanking QA (got %d)" % flank_enemies.size())
	if flank_enemies.size() >= 2:
		var en_a: EnemyAIController = flank_enemies[0]
		var en_b: EnemyAIController = flank_enemies[1]
		var anchor_pos: Vector3 = Vector3(0.0, lb.call("get_terrain_height", 0.0, 22.0), 22.0)
		var pos_a: Vector3 = Vector3(-1.8, lb.call("get_terrain_height", -1.8, 6.0) + 0.1, 6.0)
		var pos_b: Vector3 = Vector3(1.8, lb.call("get_terrain_height", 1.8, 6.0) + 0.1, 6.0)
		en_a.global_position = pos_a
		en_b.global_position = pos_b
		await _wait_physics(2)

		var fl_a: bool = bool(en_a.call("_try_begin_flank", anchor_pos))
		var fl_b: bool = bool(en_b.call("_try_begin_flank", anchor_pos))
		var side_a: float = en_a.get_active_flank_side()
		var side_b: float = en_b.get_active_flank_side()
		var sep_m: float = en_a.get_flank_target_pos().distance_to(en_b.get_flank_target_pos())
		_assert(
			fl_a and fl_b and en_a.get_flank_maneuvers_count() >= 1 and en_b.get_flank_maneuvers_count() >= 1,
			"Both sibling enemies initiated coordinated flank maneuvers (cntA=%d, cntB=%d)" % [en_a.get_flank_maneuvers_count(), en_b.get_flank_maneuvers_count()]
		)
		_assert(
			(side_a * side_b < 0.0) or sep_m >= 6.0,
			"Coordinated flanking splits sibling enemies onto opposite sides or >= 6m separation (sideA=%.1f, sideB=%.1f, sep=%.2fm)" % [side_a, side_b, sep_m]
		)

	# 1c. CharacterRigAnimator Directional Hit Flinch & Clean Death Reset (death_front + death_back)
	if not flank_enemies.is_empty():
		var live_rig: Node3D = flank_enemies[0].get_rig_animator()
		_assert(live_rig != null, "Live EnemyAIController has active CharacterRigAnimator")
		if live_rig != null:
			live_rig.call("trigger_hit_flinch", flank_enemies[0].global_position + Vector3(0.0, 1.1, 5.0), true)
			await _wait_frames(1)
			var live_flinch: float = float(live_rig.call("get_flinch_impulse_strength"))
			_assert(live_flinch > 0.05, "Live CharacterRigAnimator.trigger_hit_flinch applies non-zero directional impulse (%.3f)" % live_flinch)

	# Standalone CharacterRigAnimator probes for lethal death_front & death_back flinch resets
	for death_clip in ["death_front", "death_back"]:
		var rig_probe: Node3D = CharacterRigAnimatorScript.new() as Node3D
		rig_probe.name = "QA11RigProbe_" + death_clip
		root.add_child(rig_probe)
		rig_probe.call("setup", ENEMY_KR_GLB, "res://assets/models/weapons/akm_rifle.glb")
		await _wait_frames(1)
		rig_probe.call("trigger_hit_flinch", Vector3(2.0, 1.2, -4.0), false)
		await _wait_frames(1)
		var pre_death_str: float = float(rig_probe.call("get_flinch_impulse_strength"))
		rig_probe.call("play_state", death_clip, 0.0, true)
		await _wait_frames(1)
		var post_death_str: float = float(rig_probe.call("get_flinch_impulse_strength"))
		_assert(
			pre_death_str > 0.05 and is_equal_approx(post_death_str, 0.0),
			"CharacterRigAnimator flinch resets cleanly to 0.0 on %s (before=%.3f, after=%.3f)" % [death_clip, pre_death_str, post_death_str]
		)
		root.remove_child(rig_probe)
		rig_probe.queue_free()
		await _wait_frames(1)

	# ==========================================================================
	# SUITE 2 (TN-391): REAL 2K PBR & SHARP 2K HDRI pack_hd_textures.pck LIVE TOGGLE
	# ==========================================================================
	print("[2/5] Suite 2 (TN-391): Real 2K PBR & 2K HDRI pack_hd_textures.pck Mount & Live Toggle...")

	_assert(
		FileAccess.file_exists(GameConstants.DLC_HD_TEXTURES_MANIFEST_PATH),
		"pack_hd_textures/hd_textures_manifest.json exists"
	)
	_assert(
		FileAccess.file_exists("res://assets/packs/pack_hd_textures/pbr/hd_probe_albedo.png"),
		"pack_hd_textures/pbr/hd_probe_albedo.png preserved for Wave 7 backward compatibility"
	)

	# Uninstalled state check on PauseAndSettingsUI.get_hd_textures_button() + QA-V39-G01 Pause Overlay Hiding
	_assert(is_instance_valid(pause_ui), "BattleLevel.get_pause_ui() active")
	var rbar_g01: Control = battle.call("get_range_weapon_bar") as Control
	if is_instance_valid(pause_ui):
		var pre_pause_vis_ok: bool = is_instance_valid(hud) and hud.visible and is_instance_valid(rbar_g01) and rbar_g01.visible
		battle.call("toggle_pause")
		await _wait_frames(2)
		var hidden_on_pause_ok: bool = is_instance_valid(hud) and (not hud.visible) and is_instance_valid(rbar_g01) and (not rbar_g01.visible)
		_assert(
			pre_pause_vis_ok and hidden_on_pause_ok,
			"QA-V39-G01: BattleLevel hides TacticalHUD & RangeWeaponBar while paused (pre=%s, hidden=%s)" % [str(pre_pause_vis_ok), str(hidden_on_pause_ok)]
		)
		var hd_btn: Button = pause_ui.call("get_hd_textures_button") as Button
		_assert(is_instance_valid(hd_btn), "PauseAndSettingsUI.get_hd_textures_button() returns valid Button")
		if is_instance_valid(hd_btn):
			var uninst_txt: String = hd_btn.text.to_upper()
			_assert(
				(uninst_txt.find("TẢI") >= 0 or uninst_txt.find("2K") >= 0) and not bool(dlc.call("is_hd_textures_active")),
				"Uninstalled pack_hd_textures shows download prompt ('%s', active=false)" % hd_btn.text
			)

		# Pack & mount isolated pack_hd_textures.pck via PCKPacker + DLCManager
		var mount_res: Dictionary = _install_isolated_hd_textures_pck(dlc, cs)
		_assert(bool(mount_res.get("ok", false)) and bool(dlc.call("is_hd_textures_active")), "Mounted isolated pack_hd_textures.pck -> DLCManager.is_hd_textures_active() == true")
		_assert(
			str(dlc.call("get_hd_textures_manifest_path")) == GameConstants.DLC_HD_TEXTURES_MANIFEST_PATH,
			"DLCManager.get_hd_textures_manifest_path() resolves live manifest path"
		)

		# Verify EnvironmentLighting & LevelBuilder switch to real 2K HDRI & 2K PBR when active
		var sky_ok: bool = env_light.reload_hd_sky() if is_instance_valid(env_light) else false
		var hd_tex_cnt_on: int = int(lb.call("reload_hd_textures")) if is_instance_valid(lb) else 0
		_assert(
			sky_ok and env_light.is_using_hd_hdri(),
			"EnvironmentLighting.reload_hd_sky() loads 2K HDRI (active='%s')" % env_light.get_active_hdri_path()
		)
		_assert(
			hd_tex_cnt_on > 0 and int(lb.call("get_active_hd_texture_count")) == hd_tex_cnt_on,
			"LevelBuilder.reload_hd_textures() binds live 2K PBR textures (count=%d > 0)" % hd_tex_cnt_on
		)

		# Toggle OFF then ON via PauseAndSettingsUI.get_hd_textures_button()
		if is_instance_valid(hd_btn):
			pause_ui.call("select_tab", 2)
			if pause_ui.has_method("refresh_hd_textures_state"):
				pause_ui.call("refresh_hd_textures_state")
			elif pause_ui.has_method("_pull_values_from_state"):
				pause_ui.call("_pull_values_from_state")
			_hd_toggle_events.clear()

			# Click 1: ON -> OFF
			hd_btn.emit_signal("pressed")
			await _wait_frames(2)
			_assert(
				_hd_toggle_events.size() >= 1 and _hd_toggle_events[_hd_toggle_events.size() - 1] == false
				and not bool(dlc.call("is_hd_textures_active"))
				and not env_light.is_using_hd_hdri()
				and int(lb.call("get_active_hd_texture_count")) == 0,
				"Toggling HD Textures OFF emits dlc_hd_textures_toggled(false) & reverts HDRI/PBR cleanly (hdri=%s, pbr=%d)" % [
					str(env_light.is_using_hd_hdri()),
					int(lb.call("get_active_hd_texture_count")),
				]
			)

			# Click 2: OFF -> ON
			hd_btn.emit_signal("pressed")
			await _wait_frames(2)
			_assert(
				_hd_toggle_events.size() >= 2 and _hd_toggle_events[_hd_toggle_events.size() - 1] == true
				and bool(dlc.call("is_hd_textures_active"))
				and env_light.is_using_hd_hdri()
				and int(lb.call("get_active_hd_texture_count")) > 0,
				"Toggling HD Textures ON emits dlc_hd_textures_toggled(true) & restores 2K HDRI/PBR live (pbr=%d)" % int(lb.call("get_active_hd_texture_count"))
			)

			# Toggle back OFF before proceeding so base mode stays clean
			hd_btn.emit_signal("pressed")
			await _wait_frames(1)

			# QA-V39-G01 Live Vulkan Paused Tab 2 Draw Calls Gate (< 350)
			if not is_headless:
				pause_ui.call("select_tab", 2)
				await _wait_frames(3)
				var dc_paused: int = _sample_live_draw_calls()
				_assert(
					dc_paused > 0 and dc_paused < MAX_LIVE_DRAW_CALLS,
					"QA-V39-G01: [ch00 Paused Tab 2] Live Vulkan Draw Calls = %d (< %d budget)" % [dc_paused, MAX_LIVE_DRAW_CALLS]
				)

		battle.call("toggle_pause")
		await _wait_frames(2)
		_assert(
			is_instance_valid(hud) and hud.visible and is_instance_valid(rbar_g01) and rbar_g01.visible,
			"QA-V39-G01: Resuming BattleLevel restores TacticalHUD & RangeWeaponBar visibility"
		)

	# ==========================================================================
	# SUITE 3 (TN-392): MODULAR ENTERABLE INDOCHINA ARCHITECTURE KIT ON ch00
	# ==========================================================================
	print("[3/5] Suite 3 (TN-392): Modular Enterable Indochina Architecture Kit (Stilt House, Colonnade, A-Frame Bunker)...")

	var enterables: Array = lb.call("get_enterable_structures") as Array if is_instance_valid(lb) else []
	_assert(enterables.size() == 3, "LevelBuilder spawned all 3 enterable Indochina structures on ch00 (got %d)" % enterables.size())

	var stilt_info: Dictionary = {}
	var colonnade_info: Dictionary = {}
	var bunker_info: Dictionary = {}
	for e_v in enterables:
		var ed: Dictionary = e_v as Dictionary
		match str(ed.get("type", "")):
			"stilt_house_enterable":
				stilt_info = ed
			"colonnade_enterable":
				colonnade_info = ed
			"bunker_aframe_enterable":
				bunker_info = ed
	_assert(
		not stilt_info.is_empty() and not colonnade_info.is_empty() and not bunker_info.is_empty(),
		"All 3 enterable archetypes present (stilt_house_enterable, colonnade_enterable, bunker_aframe_enterable)"
	)

	var space: PhysicsDirectSpaceState3D = battle.get_world_3d().direct_space_state if battle is Node3D else null

	# 3a. Stilt House: Physical PlayerController stair ramp climb + interior/exterior/crawlspace bounds + window raycasts
	if not stilt_info.is_empty() and is_instance_valid(player):
		var st_xf: Transform3D = _get_enterable_transform(stilt_info)
		var st_id: String = str(stilt_info.get("id", ""))
		var st_base_y: float = st_xf.origin.y

		# Outside & under-floor crawlspace MUST return ""
		var outside_id: String = str(lb.call("is_point_inside_enterable", st_xf * Vector3(0.0, 1.60, 6.2)))
		var crawl_id: String = str(lb.call("is_point_inside_enterable", st_xf * Vector3(0.0, 0.55, 0.0)))
		_assert(
			outside_id == "" and crawl_id == "",
			"is_point_inside_enterable returns '' outside ('%s') & in stilt crawlspace ('%s')" % [outside_id, crawl_id]
		)

		# Physically walk PlayerController up the rear stair ramp (Z=+5.35 -> interior elevated floor Y~1.42)
		var start_pos: Vector3 = st_xf * Vector3(0.0, 0.20, 5.35)
		var climb_fwd: Vector3 = (-st_xf.basis.z)
		climb_fwd.y = 0.0
		climb_fwd = climb_fwd.normalized()
		player.global_position = start_pos
		player.velocity = Vector3.ZERO
		player.rotation = Vector3(0.0, atan2(-climb_fwd.x, -climb_fwd.z), 0.0)
		player.set_simulated_input(Vector2(0.0, -1.0), false, false, false, false)
		for _step in range(110):
			await physics_frame
			var cur_in: String = str(lb.call("is_point_inside_enterable", player.global_position + Vector3(0.0, 0.35, 0.0)))
			if cur_in == st_id and (player.global_position.y - st_base_y) >= 1.25:
				break
		player.set_simulated_input(Vector2.ZERO, false, false, false, false)
		player.clear_simulated_input()
		await _wait_physics(4)

		var rel_y: float = player.global_position.y - st_base_y
		var climbed_id: String = str(lb.call("is_point_inside_enterable", player.global_position + Vector3(0.0, 0.35, 0.0)))
		_assert(
			rel_y >= 1.25 and climbed_id == st_id,
			"PlayerController physically climbed stilt house rear stairs onto elevated floor (rel_y=%.2fm, inside='%s')" % [rel_y, climbed_id]
		)

		# Raycast OUT through Stilt House front firing window (must be UNOBSTRUCTED) vs sill/lintel/pier (must HIT)
		if space != null:
			var win_hit: Dictionary = _ray_static(space, st_xf * Vector3(0.0, 2.85, -0.5), st_xf * Vector3(0.0, 2.85, -6.0))
			var sill_hit: Dictionary = _ray_static(space, st_xf * Vector3(0.0, 1.90, -0.5), st_xf * Vector3(0.0, 1.90, -4.5))
			var lintel_hit: Dictionary = _ray_static(space, st_xf * Vector3(0.0, 3.42, -0.5), st_xf * Vector3(0.0, 3.42, -4.5))
			var pier_hit: Dictionary = _ray_static(space, st_xf * Vector3(-2.1, 2.85, -0.5), st_xf * Vector3(-2.1, 2.85, -4.5))
			_assert(win_hit.is_empty(), "Stilt house front firing window raycast is 100% UNOBSTRUCTED (0 invisible wall)")
			_assert(
				(not sill_hit.is_empty()) and (not lintel_hit.is_empty()) and (not pier_hit.is_empty()),
				"Stilt house front sill, lintel & pier block solid LAYER_WORLD_STATIC raycasts"
			)

	# 3b. Colonnade: Open center arch + solid pillar + walkable interior bounds + QA-V39-05 East/West end bevels
	if not colonnade_info.is_empty():
		var col_xf: Transform3D = _get_enterable_transform(colonnade_info)
		var col_id: String = str(colonnade_info.get("id", ""))
		var col_node: Node = colonnade_info.get("node", null) as Node
		var inside_col: String = str(lb.call("is_point_inside_enterable", col_xf * Vector3(0.0, 0.80, 0.0)))
		_assert(inside_col == col_id, "Colonnade walkable interior detected by is_point_inside_enterable ('%s')" % inside_col)
		if space != null:
			var arch_hit: Dictionary = _ray_static(space, col_xf * Vector3(0.0, 1.40, 3.2), col_xf * Vector3(0.0, 1.40, -3.2))
			var pillar_hit: Dictionary = _ray_static(space, col_xf * Vector3(-1.5, 1.40, 0.0), col_xf * Vector3(-1.5, 1.40, -3.2))
			_assert(arch_hit.is_empty() and not pillar_hit.is_empty(), "Colonnade center arch is open while pillars are solid")
			var west_bevel_hit: Dictionary = _ray_static(space, col_xf * Vector3(-5.22, 0.45, 0.0), col_xf * Vector3(-5.22, -0.05, 0.0))
			var east_bevel_hit: Dictionary = _ray_static(space, col_xf * Vector3(5.22, 0.45, 0.0), col_xf * Vector3(5.22, -0.05, 0.0))
			var has_bevel_nodes: bool = (
				is_instance_valid(col_node)
				and col_node.find_child("WestEndBevel", true, false) != null
				and col_node.find_child("EastEndBevel", true, false) != null
			)
			_assert(
				has_bevel_nodes and (not west_bevel_hit.is_empty()) and (not east_bevel_hit.is_empty()),
				"QA-V39-05: Colonnade WestEndBevel & EastEndBevel provide solid walkable end-ramps at local X=+/-5.22"
			)

	# 3c. A-Frame Bunker: Walkable rear doorway + interior bounds + front firing slit unobstructed vs breastwork/lintel solid
	if not bunker_info.is_empty():
		var bnk_xf: Transform3D = _get_enterable_transform(bunker_info)
		var bnk_id: String = str(bunker_info.get("id", ""))
		var inside_bnk: String = str(lb.call("is_point_inside_enterable", bnk_xf * Vector3(0.0, 0.80, 0.0)))
		_assert(inside_bnk == bnk_id, "A-frame bunker interior detected by is_point_inside_enterable ('%s')" % inside_bnk)
		if space != null:
			var rear_door_hit: Dictionary = _ray_static(space, bnk_xf * Vector3(0.0, 1.10, 3.5), bnk_xf * Vector3(0.0, 1.10, 0.0))
			var slit_hit: Dictionary = _ray_static(space, bnk_xf * Vector3(0.0, 1.45, -0.4), bnk_xf * Vector3(0.0, 1.45, -6.0))
			var breast_hit: Dictionary = _ray_static(space, bnk_xf * Vector3(0.0, 0.65, -0.4), bnk_xf * Vector3(0.0, 0.65, -4.5))
			var bnk_lintel_hit: Dictionary = _ray_static(space, bnk_xf * Vector3(0.0, 2.02, -0.4), bnk_xf * Vector3(0.0, 2.02, -4.5))
			_assert(rear_door_hit.is_empty(), "A-frame bunker rear doorway raycast is UNOBSTRUCTED for walkable entry")
			_assert(slit_hit.is_empty(), "A-frame bunker front horizontal firing slit raycast is 100% UNOBSTRUCTED")
			_assert(
				(not breast_hit.is_empty()) and (not bnk_lintel_hit.is_empty()),
				"A-frame bunker lower breastwork & upper lintel block solid LAYER_WORLD_STATIC raycasts"
			)

	# 3d. Interior cover nodes registered in LevelBuilder cover graph
	var cover_nodes: Array = lb.call("get_cover_nodes") as Array if is_instance_valid(lb) else []
	var interior_cover_count: int = 0
	for cn_v in cover_nodes:
		if cn_v is Dictionary and str((cn_v as Dictionary).get("source", "")) == "interior":
			interior_cover_count += 1
	_assert(interior_cover_count >= 6, "LevelBuilder registered >= 6 interior cover nodes (got %d)" % interior_cover_count)

	# ==========================================================================
	# SUITE 4 (TN-393 & QA-V38-07): SETPIECE DIRECTOR, CHECKPOINT CORE & MORTAR SWAP
	# ==========================================================================
	print("[4/5] Suite 4 (TN-393 & QA-V38-07): SetpieceDirector, Mid-Mission Checkpoints & Mortar+Range Swap...")

	var sp_dir: Node = md.get_setpiece_director() if is_instance_valid(md) else null
	_assert(sp_dir != null and int(sp_dir.call("get_setpiece_count")) >= 2, "MissionDirector.get_setpiece_director() loaded >= 2 setpieces on ch00 (got %d)" % (int(sp_dir.call("get_setpiece_count")) if sp_dir != null else 0))

	# Verify sp_ch00_briefing_banner triggered on obj_ch00_01 and is once-idempotent
	if sp_dir != null:
		_assert(
			bool(sp_dir.call("has_triggered", "sp_ch00_briefing_banner")) and initial_banner_visible and initial_banner_events >= 1,
			"sp_ch00_briefing_banner triggered on obj_ch00_01 & populated TacticalHUD cinematic banner"
		)
		var dup_triggers: int = int(sp_dir.call("evaluate_event", "objective_start", "obj_ch00_01"))
		_assert(dup_triggers == 0, "SetpieceDirector 'once' idempotency prevents duplicate sp_ch00_briefing_banner trigger (re-triggers=%d)" % dup_triggers)

	# Move player back to safe spawn before advancing to obj_ch00_02 checkpoint
	if is_instance_valid(player):
		player.global_position = Vector3(0.0, lb.call("get_terrain_height", 0.0, 44.0) + 0.15, 44.0)
		player.current_hp = player.max_hp
		if is_instance_valid(player.damageable):
			player.damageable.current_hp = player.max_hp
			player.damageable.is_dead = false
		player.is_downed = false

	# QA-V38-07: Opening mortar designator on ch00 and tapping RangeWeaponBar cancels mortar & swaps weapon in 1 tap
	var rbar: Control = battle.call("get_range_weapon_bar") as Control
	if is_instance_valid(mortar) and is_instance_valid(rbar) and is_instance_valid(player):
		var b_ws: WeaponSystem = player.get_weapon_system()
		var rbtns: Dictionary = rbar.call("get_weapon_buttons") as Dictionary
		mortar.toggle_designator()
		await _wait_frames(2)
		var mortar_was_open: bool = mortar.is_active
		var rpd_btn: Button = rbtns.get(GameConstants.WEAPON_RPD, null) as Button
		if is_instance_valid(rpd_btn):
			rpd_btn.emit_signal("pressed")
		await _wait_frames(2)
		_assert(
			mortar_was_open and (not mortar.is_active) and b_ws.get_current_weapon_id() == GameConstants.WEAPON_RPD,
			"QA-V38-07: Range weapon swap while Mortar Designator active cancels mortar & swaps to RPD in 1 tap"
		)
		# Swap back to AKM
		var akm_btn: Button = rbtns.get(GameConstants.WEAPON_AKM, null) as Button
		if is_instance_valid(akm_btn):
			akm_btn.emit_signal("pressed")
			await _wait_frames(2)

	# Advance to obj_ch00_02 -> triggers sp_ch00_bunker_assault (banner + camera_shake + checkpoint cp_ch00_obj2)
	_checkpoint_events.clear()
	_banner_events.clear()
	if is_instance_valid(md):
		md.force_complete_current_objective()
	await _wait_frames(4)

	var cp_saved_ok: bool = bool(cs.call("has_active_checkpoint", GameConstants.SANDBOX_CHAPTER_ID))
	var toast_txt: String = str(hud.call("get_last_checkpoint_toast")) if is_instance_valid(hud) else ""
	var obj2_banner: Dictionary = hud.call("get_active_cinematic_banner") as Dictionary if is_instance_valid(hud) else {}
	_assert(
		sp_dir != null and bool(sp_dir.call("has_triggered", "sp_ch00_bunker_assault"))
		and cp_saved_ok and _checkpoint_events.size() >= 1
		and str(_checkpoint_events[0].get("checkpoint_id", "")) == "cp_ch00_obj2",
		"Advancing to obj_ch00_02 triggers sp_ch00_bunker_assault & saves cp_ch00_obj2 checkpoint"
	)
	_assert(
		bool(obj2_banner.get("visible", false)) and not toast_txt.is_empty(),
		"Checkpoint & setpiece update TacticalHUD banner & toast ('%s')" % toast_txt
	)

	# PauseAndSettingsUI.get_reload_checkpoint_button() MUST be visible when paused with active checkpoint
	if is_instance_valid(pause_ui):
		battle.call("toggle_pause")
		await _wait_frames(2)
		var cp_pause_btn: Button = pause_ui.call("get_reload_checkpoint_button") as Button
		_assert(
			is_instance_valid(cp_pause_btn) and cp_pause_btn.visible,
			"PauseAndSettingsUI.get_reload_checkpoint_button() is visible when paused with active checkpoint"
		)
		battle.call("toggle_pause")
		await _wait_frames(2)

	# Record checkpoint snapshot expectations, then heavily mutate player state and reload from checkpoint!
	var cp_data: Dictionary = cs.call("load_active_checkpoint") as Dictionary
	var cp_obj_idx: int = int(cp_data.get("objective_index", 1))
	var cp_saved_pos: Vector3 = _arr_to_vec3(cp_data.get("player_pos", [0.0, 0.0, 44.0]), Vector3.ZERO)
	var b_ws_cp: WeaponSystem = player.get_weapon_system()

	# Mutate: drop HP to 12%, drain AKM ammo, teleport player 35m away, and force Squadmate KIA (QA-V39-01)
	player.current_hp = 12.0
	if is_instance_valid(player.damageable):
		player.damageable.current_hp = 12.0
	var ammo_st_v: Variant = b_ws_cp.get("_ammo_store")
	if ammo_st_v is Dictionary and (ammo_st_v as Dictionary).has(GameConstants.WEAPON_AKM):
		((ammo_st_v as Dictionary)[GameConstants.WEAPON_AKM] as Dictionary)["mag"] = 3
	player.global_position = Vector3(28.0, lb.call("get_terrain_height", 28.0, -5.0) + 0.15, -5.0)

	var kia_sq: SquadAIController = squad_arr[0] as SquadAIController if not squad_arr.is_empty() else null
	var kia_rig: Node3D = kia_sq.get_rig_animator() if is_instance_valid(kia_sq) else null
	if is_instance_valid(kia_sq):
		kia_sq.is_dead = true
		kia_sq.is_downed = true
		kia_sq.bleedout_timer = 0.0
		if is_instance_valid(kia_sq.damageable):
			kia_sq.damageable.current_hp = 0.0
			kia_sq.damageable.is_dead = true
		if is_instance_valid(kia_rig):
			kia_rig.call("play_state", "death_back", 0.05, true)
		_assert(
			kia_sq.is_dead and (kia_rig == null or bool(kia_rig.get("is_dead"))),
			"QA-V39-01 setup: Forced squadmate KIA with rig_animator.is_dead=true prior to checkpoint reload"
		)
	await _wait_frames(2)

	_banner_events.clear()
	var reloaded_ok: bool = bool(battle.call("reload_from_checkpoint"))
	await _wait_frames(4)

	var restored_hp_ratio: float = player.current_hp / maxf(player.max_hp, 1.0)
	var restored_mag: int = int(b_ws_cp.get_ammo_state().get("mag", 0))
	var restored_pos_dist: float = Vector2(player.global_position.x - cp_saved_pos.x, player.global_position.z - cp_saved_pos.z).length()
	var restored_obj_idx: int = md.get_active_objective_index() if is_instance_valid(md) else -1
	_assert(reloaded_ok, "BattleLevel.reload_from_checkpoint() returned true")
	_assert(
		restored_hp_ratio >= 0.45 and restored_mag > 3 and restored_pos_dist < 2.5 and restored_obj_idx == cp_obj_idx,
		"Checkpoint restore recovered HP (>=45%%: %.0f%%), ammo (mag=%d), pos (dist=%.2fm) & objective_index (%d)" % [
			restored_hp_ratio * 100.0,
			restored_mag,
			restored_pos_dist,
			restored_obj_idx,
		]
	)
	if is_instance_valid(kia_sq):
		var kia_rig_dead_after: bool = bool(kia_rig.get("is_dead")) if is_instance_valid(kia_rig) else false
		_assert(
			(not kia_sq.is_dead) and (not kia_sq.is_downed) and kia_sq.bleedout_timer > 10.0 and (not kia_rig_dead_after),
			"QA-V39-01: Checkpoint reload fully revives KIA squadmate (is_dead=%s, is_downed=%s, bleedout=%.1f, rig_dead=%s)" % [
				str(kia_sq.is_dead),
				str(kia_sq.is_downed),
				kia_sq.bleedout_timer,
				str(kia_rig_dead_after),
			]
		)
	_assert(
		_banner_events.is_empty() and sp_dir != null and bool(sp_dir.call("has_triggered", "sp_ch00_bunker_assault")),
		"Already-triggered setpieces do NOT replay after checkpoint reload (banner_replays=%d)" % _banner_events.size()
	)

	# QA-V39-02: Corrupt/Missing Checkpoint Softlock Recovery on Pause Menu
	if is_instance_valid(pause_ui):
		battle.call("toggle_pause")
		await _wait_frames(2)
		var pause_cp_btn_corrupt: Button = pause_ui.call("get_reload_checkpoint_button") as Button
		var pause_btn_was_vis: bool = is_instance_valid(pause_cp_btn_corrupt) and pause_cp_btn_corrupt.visible
		_write_text_file(QA_CHECKPOINT_PATH, "{\"chapter_id\":\"\",\"checkpoint_id\":\"\"}")
		if is_instance_valid(pause_cp_btn_corrupt):
			pause_cp_btn_corrupt.emit_signal("pressed")
		await _wait_frames(2)
		_assert(
			pause_btn_was_vis and pause_ui.visible and (not pause_cp_btn_corrupt.visible),
			"QA-V39-02: Corrupt checkpoint during Pause reload recovers Pause UI cleanly & hides reload button (0 softlock)"
		)
		battle.call("toggle_pause")
		await _wait_frames(2)

	# QA-V39-02 + Defeat screen BriefingCinematicUI reload button & softlock recovery
	if is_instance_valid(aar_ui):
		cs.call("save_active_checkpoint", {
			"chapter_id": GameConstants.SANDBOX_CHAPTER_ID,
			"checkpoint_id": "cp_ch00_defeat_qa",
			"objective_index": 1,
		})
		battle.call("_show_after_action_modal", false, md.get_stats(), "QA11 simulated defeat")
		await _wait_frames(2)
		var defeat_cp_btn: Button = aar_ui.call("get_reload_checkpoint_button") as Button
		_assert(
			is_instance_valid(defeat_cp_btn) and defeat_cp_btn.visible,
			"Defeat After-Action modal shows BriefingCinematicUI.get_reload_checkpoint_button() when checkpoint exists"
		)
		if FileAccess.file_exists(QA_CHECKPOINT_PATH):
			DirAccess.remove_absolute(QA_CHECKPOINT_PATH)
		if is_instance_valid(defeat_cp_btn):
			defeat_cp_btn.emit_signal("pressed")
		await _wait_frames(2)
		_assert(
			aar_ui.visible and (not defeat_cp_btn.visible),
			"QA-V39-02: Missing checkpoint during Defeat reload recovers Defeat UI cleanly & hides reload button (0 softlock)"
		)
		battle.set("_after_action_showing", false)
		paused = false
		if aar_ui.has_method("hide_overlay"):
			aar_ui.call("hide_overlay")
		if battle.has_method("_restore_gameplay_overlays_after_pause"):
			battle.call("_restore_gameplay_overlays_after_pause")
		await _wait_frames(1)

	# Re-seed active checkpoint before testing Victory auto-clear
	cs.call("save_active_checkpoint", {
		"chapter_id": GameConstants.SANDBOX_CHAPTER_ID,
		"checkpoint_id": "cp_ch00_victory_clear",
		"objective_index": 1,
	})
	# Victory clears active checkpoint cleanly
	if is_instance_valid(md):
		md.force_complete_current_objective()
	await _wait_frames(3)
	_assert(
		not bool(cs.call("has_active_checkpoint", GameConstants.SANDBOX_CHAPTER_ID)),
		"Chapter Victory automatically clears active checkpoint"
	)

	# Explicit chapter restart clears active checkpoint cleanly
	var dummy_cp_saved: bool = bool(cs.call("save_active_checkpoint", {
		"chapter_id": GameConstants.SANDBOX_CHAPTER_ID,
		"checkpoint_id": "cp_restart_test",
		"objective_index": 0,
	}))
	_assert(dummy_cp_saved and bool(cs.call("has_active_checkpoint", GameConstants.SANDBOX_CHAPTER_ID)), "Saved checkpoint before explicit restart test")
	eb.emit_signal("request_restart_chapter")
	await _wait_frames(4)
	_assert(
		not bool(cs.call("has_active_checkpoint", GameConstants.SANDBOX_CHAPTER_ID)),
		"Explicit request_restart_chapter cleanly clears active checkpoint"
	)

	# Live Vulkan Draw Calls check (only meaningful in non-headless Vulkan mode)
	if not is_headless:
		await _wait_frames(5)
		var dc: int = _sample_live_draw_calls()
		_assert(dc > 0 and dc < MAX_LIVE_DRAW_CALLS, "[ch00_thao_truong v3.9.0] Live Vulkan Draw Calls = %d (< %d budget)" % [dc, MAX_LIVE_DRAW_CALLS])

	# ==========================================================================
	# SUITE 5: CLEAN TEARDOWN & ZERO ORPHAN LEAK GATE
	# ==========================================================================
	print("[5/5] Suite 5: Clean Teardown & Zero Orphan Leak Gate...")
	if is_instance_valid(main_node) and main_node.has_method("return_to_menu"):
		main_node.call("return_to_menu")
		await _wait_frames(4)
		_assert(main_node.call("get_active_battle") == null, "Main.return_to_menu() tore down active BattleLevel cleanly")

	await _finish_and_quit(eb, cs, dlc, audio, main_node, temp_nodes, had_orig_save, orig_save_bytes, orig_cs_snap, orig_mouse_mode, orphan_baseline)


func _finish_and_quit(
	eb: Node,
	cs: Node,
	dlc: Node,
	audio: Node,
	main_node: Node,
	temp_nodes: Array[Node],
	had_orig_save: bool,
	orig_save_bytes: PackedByteArray,
	orig_cs_snap: Dictionary,
	orig_mouse_mode: Input.MouseMode,
	orphan_baseline: int
) -> void:
	paused = false
	_tracked_evading_enemy = null
	_tracked_evading_squad = null

	if is_instance_valid(eb):
		if eb.has_signal("grenade_threat_active") and eb.is_connected("grenade_threat_active", _on_grenade_threat_active):
			eb.disconnect("grenade_threat_active", _on_grenade_threat_active)
		if eb.has_signal("weapon_fired") and eb.is_connected("weapon_fired", _on_weapon_fired):
			eb.disconnect("weapon_fired", _on_weapon_fired)
		if eb.has_signal("dlc_hd_textures_toggled") and eb.is_connected("dlc_hd_textures_toggled", _on_dlc_hd_textures_toggled):
			eb.disconnect("dlc_hd_textures_toggled", _on_dlc_hd_textures_toggled)
		if eb.has_signal("checkpoint_reached") and eb.is_connected("checkpoint_reached", _on_checkpoint_reached):
			eb.disconnect("checkpoint_reached", _on_checkpoint_reached)
		if eb.has_signal("cinematic_banner_shown") and eb.is_connected("cinematic_banner_shown", _on_cinematic_banner_shown):
			eb.disconnect("cinematic_banner_shown", _on_cinematic_banner_shown)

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

	if is_instance_valid(dlc):
		if dlc.has_method("_cancel_in_flight_without_deleting"):
			dlc.call("_cancel_in_flight_without_deleting")
		if dlc.has_method("set_dlc_root_override"):
			dlc.call("set_dlc_root_override", "")
		if dlc.has_method("set_auto_refresh_enabled"):
			dlc.call("set_auto_refresh_enabled", true)

	_remove_dir_recursive(QA_DLC_ROOT)

	if is_instance_valid(cs):
		if cs.has_method("clear_active_checkpoint"):
			cs.call("clear_active_checkpoint", true)
		if cs.has_method("set_checkpoint_path_override"):
			cs.call("set_checkpoint_path_override", "")
		_restore_campaign_state(cs, orig_cs_snap)

	if FileAccess.file_exists(QA_CHECKPOINT_PATH):
		DirAccess.remove_absolute(QA_CHECKPOINT_PATH)

	if had_orig_save:
		_write_file_bytes(SAVE_PATH, orig_save_bytes)
	elif FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)

	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = orig_mouse_mode

	await _wait_frames(5)

	var orphan_after: int = Node.get_orphan_node_ids().size()
	var orphan_delta: int = orphan_after - orphan_baseline
	_assert(
		orphan_delta == 0,
		"Zero leaked orphan nodes after full teardown (before=%d, after=%d, delta=%d)" % [orphan_baseline, orphan_after, orphan_delta]
	)
	if orphan_delta != 0:
		var ids: Array[int] = Node.get_orphan_node_ids()
		var sample_count: int = mini(ids.size(), 10)
		for i in range(sample_count):
			var obj: Object = instance_from_id(ids[i])
			printerr("    [ORPHAN] id=%d obj=%s" % [ids[i], str(obj)])

	_finished = true
	print("=== QA GATE 11 SUMMARY: PASSED=%d FAILED=%d ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _install_isolated_hd_textures_pck(dlc: Node, cs: Node) -> Dictionary:
	DirAccess.make_dir_recursive_absolute(QA_DLC_ROOT)
	var marker_src: String = QA_DLC_ROOT + "/qa_wave11_hd_marker_src.json"
	if not _write_text_file(marker_src, "{\"qa_wave11_hd_textures_mount\": true}\n"):
		return {"ok": false}

	var pck_path: String = QA_DLC_ROOT + "/" + GameConstants.DLC_PACK_HD_TEXTURES + ".pck"
	var packer: PCKPacker = PCKPacker.new()
	if packer.pck_start(pck_path) != OK:
		return {"ok": false}
	if packer.add_file("res://assets/packs/pack_hd_textures/qa_wave11_hd_marker.json", marker_src) != OK:
		return {"ok": false}
	if packer.flush(true) != OK:
		return {"ok": false}
	if FileAccess.file_exists(marker_src):
		DirAccess.remove_absolute(marker_src)

	var pck_bytes: PackedByteArray = _read_file_bytes(pck_path)
	if pck_bytes.size() < 32:
		return {"ok": false}
	var hc: HashingContext = HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	hc.update(pck_bytes)
	var sha_hex: String = hc.finish().hex_encode()
	var eng_ver: String = str(dlc.call("get_current_engine_version"))

	var state_dict: Dictionary = {
		"state_version": 1,
		"installed": {
			GameConstants.DLC_PACK_HD_TEXTURES: {
				"version": "1.1.0",
				"engine_version": eng_ver,
				"size_bytes": pck_bytes.size(),
				"sha256": sha_hex,
				"category": "graphics",
				"replace_files": false,
				"required_for_chapters": [],
				"optional_for_chapters": [],
				"installed_at": "2026-12-17T00:00:00Z",
			}
		}
	}
	if not _write_text_file(QA_DLC_ROOT + "/dlc_state.json", JSON.stringify(state_dict, "\t")):
		return {"ok": false}

	if "enable_hd_textures" in cs:
		cs.set("enable_hd_textures", true)
	dlc.call("set_dlc_root_override", QA_DLC_ROOT)
	return {"ok": true, "size_bytes": pck_bytes.size(), "sha256": sha_hex}


func _get_enterable_transform(info: Dictionary) -> Transform3D:
	var n_v: Variant = info.get("node", null)
	if n_v is Node3D and is_instance_valid(n_v):
		return (n_v as Node3D).global_transform
	if info.has("transform_inv") and info["transform_inv"] is Transform3D:
		return (info["transform_inv"] as Transform3D).affine_inverse()
	return Transform3D.IDENTITY


func _ray_static(space: PhysicsDirectSpaceState3D, from_pt: Vector3, to_pt: Vector3) -> Dictionary:
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from_pt, to_pt, GameConstants.LAYER_WORLD_STATIC)
	q.hit_from_inside = true
	q.collide_with_bodies = true
	q.collide_with_areas = false
	return space.intersect_ray(q)


func _find_node_of_type(node: Node, type_name: String) -> Node:
	if node == null:
		return null
	if node.is_class(type_name):
		return node
	for child in node.get_children():
		var found: Node = _find_node_of_type(child, type_name)
		if found != null:
			return found
	return null


func _sample_live_draw_calls() -> int:
	var dc: int = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	if dc <= 0:
		dc = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	return dc


func _arr_to_vec3(raw: Variant, fallback: Vector3) -> Vector3:
	if raw is Vector3:
		return raw as Vector3
	if raw is Array and (raw as Array).size() >= 3:
		var a: Array = raw as Array
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return fallback


func _snapshot_campaign_state(cs: Node) -> Dictionary:
	if cs == null:
		return {}
	var keys: Array[String] = [
		"current_chapter_id",
		"selected_primary_weapon",
		"selected_secondary_weapon",
		"enable_hd_textures",
		"enable_hq_audio",
		"graphics_quality",
		"target_fps",
		"difficulty",
	]
	var snap: Dictionary = {}
	for k in keys:
		if k in cs:
			snap[k] = cs.get(k)
	if "unlocked_chapters" in cs:
		snap["unlocked_chapters"] = (cs.get("unlocked_chapters") as PackedStringArray).duplicate()
	if "completed_chapters" in cs and cs.get("completed_chapters") is Dictionary:
		snap["completed_chapters"] = (cs.get("completed_chapters") as Dictionary).duplicate(true)
	return snap


func _restore_campaign_state(cs: Node, snap: Dictionary) -> void:
	if cs == null or snap.is_empty():
		return
	for k_v in snap.keys():
		var k: String = str(k_v)
		if k in cs:
			if k == "completed_chapters" and snap[k] is Dictionary:
				cs.set(k, (snap[k] as Dictionary).duplicate(true))
			elif k == "unlocked_chapters" and snap[k] is PackedStringArray:
				cs.set(k, (snap[k] as PackedStringArray).duplicate())
			else:
				cs.set(k, snap[k])
	if cs.has_method("apply_runtime_settings"):
		cs.call("apply_runtime_settings")


func _remove_dir_recursive(dir_path: String) -> void:
	if not DirAccess.dir_exists_absolute(dir_path):
		return
	var d: DirAccess = DirAccess.open(dir_path)
	if d == null:
		return
	d.list_dir_begin()
	var fname: String = d.get_next()
	while not fname.is_empty():
		if fname != "." and fname != "..":
			var child_path: String = dir_path.rstrip("/\\") + "/" + fname
			if d.current_is_dir():
				_remove_dir_recursive(child_path)
			else:
				DirAccess.remove_absolute(child_path)
		fname = d.get_next()
	d.list_dir_end()
	DirAccess.remove_absolute(dir_path)


func _write_text_file(path: String, text: String) -> bool:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.close()
	return true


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
	f.close()
	return true
