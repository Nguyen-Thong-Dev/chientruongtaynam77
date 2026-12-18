extends SceneTree

# Official QA Gate 10 Suite -- V3.8.0 Core Pure MilSim AAA Foundation
# Covers:
#   Suite 1: 28-Clip Anatomical fp_arms.glb & 5-Weapon MilSim Kinesthetics (TN-380)
#   Suite 2: Pure MilSim Doctrine, 3-Slider Sensitivity, Gyroscope, Manual Lean & Aim Assist LOS Fix (TN-381, TN-382)
#   Suite 3: 4-Tab Settings UI, 1-Tap 4-Tier Graphics Presets, 30/60/120 FPS, FOV, Brightness, FPS Counter & 3-Tier AI Difficulty (TN-381)
#   Suite 4: ch00_thao_truong Live Firing Range, 5-Weapon Instant Swap Rack & Live Vulkan Draw Calls (TN-383)
#   Suite 5: Zero Orphan & Memory Leak Cleanup
#
# Runs cleanly in BOTH Headless (--headless --audio-driver Dummy) and Live Vulkan modes.
# Snapshots/restores user CampaignState save file and runtime preferences so user state stays clean.

const SAVE_PATH: String = "user://cttn77_campaign_save.json"
const FP_ARMS_PATH: String = "res://assets/models/weapons/fp_arms.glb"
const MAIN_SCENE_PATH: String = "res://scenes/Main.tscn"
const MAX_LIVE_DRAW_CALLS: int = 350
const WATCHDOG_TIMEOUT_SEC: float = 110.0

const LEGACY_16_CLIPS: Array[String] = [
	"hold_akm",
	"hold_rpd",
	"hold_b41",
	"hold_m79",
	"hold_k54",
	"idle_hold",
	"reload_akm",
	"reload_rpd",
	"reload_b41",
	"reload_m79",
	"reload_k54",
	"reload_rifle",
	"fire_recoil",
	"grenade_throw",
	"bandage_wrap",
	"sprint_low",
]

const NEW_12_CLIPS: Array[String] = [
	"reload_akm_tac",
	"reload_k54_tac",
	"draw_akm",
	"draw_rpd",
	"draw_b41",
	"draw_m79",
	"draw_k54",
	"inspect_akm",
	"inspect_rpd",
	"inspect_b41",
	"inspect_m79",
	"inspect_k54",
]

var _passed: int = 0
var _failed: int = 0
var _finished: bool = false

# EventBus signal capture buffers (disconnected cleanly in _finish_and_quit)
var _inspect_events: Array[Dictionary] = []
var _range_swap_events: Array[String] = []
var _range_hit_events: Array[Dictionary] = []


func _init() -> void:
	create_timer(WATCHDOG_TIMEOUT_SEC).timeout.connect(func() -> void:
		if not _finished:
			printerr("[TIMEOUT] test_wave10_v38_core_milsim exceeded %.0fs watchdog!" % WATCHDOG_TIMEOUT_SEC)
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


func _on_weapon_inspect_started(weapon_id: String, duration: float) -> void:
	_inspect_events.append({"weapon_id": weapon_id, "duration": duration})


func _on_range_weapon_swap_requested(weapon_id: String) -> void:
	_range_swap_events.append(weapon_id)


func _on_range_target_hit(target_id: String, distance_m: float, damage: float, is_headshot: bool, is_moving: bool) -> void:
	_range_hit_events.append({
		"target_id": target_id,
		"distance_m": distance_m,
		"damage": damage,
		"is_headshot": is_headshot,
		"is_moving": is_moving,
	})


func _run() -> void:
	var is_headless: bool = (DisplayServer.get_name() == "headless")
	print("=== QA GATE 10: V3.8.0 CORE MILSIM FP RIG, 4-TAB SETTINGS, LEAN, LOS AIM ASSIST & FIRING RANGE (headless=%s) ===" % str(is_headless))

	await _wait_frames(2)

	var eb: Node = root.get_node_or_null("EventBus")
	var cs: Node = root.get_node_or_null("CampaignState")
	var cat: Node = root.get_node_or_null("DataCatalog")
	var dlc: Node = root.get_node_or_null("DLCManager")
	var audio: Node = root.get_node_or_null("AudioManager")

	_assert(eb != null, "EventBus autoload active")
	_assert(cs != null, "CampaignState autoload active")
	_assert(cat != null, "DataCatalog autoload active")

	# Snapshot user save & CampaignState runtime preferences for spotless restoration
	var had_orig_save: bool = FileAccess.file_exists(SAVE_PATH)
	var orig_save_bytes: PackedByteArray = _read_file_bytes(SAVE_PATH) if had_orig_save else PackedByteArray()
	var orig_cs_snap: Dictionary = _snapshot_campaign_state(cs)
	var orig_mouse_mode: Input.MouseMode = Input.mouse_mode if not is_headless else Input.MOUSE_MODE_VISIBLE

	if cat != null and cat.has_method("reload_all"):
		cat.call("reload_all")

	await _wait_frames(2)
	var orphan_baseline: int = Node.get_orphan_node_ids().size()
	var temp_nodes: Array[Node] = []
	var main_node: Node = null

	if eb == null or cs == null or cat == null:
		await _finish_and_quit(eb, cs, dlc, audio, main_node, temp_nodes, had_orig_save, orig_save_bytes, orig_cs_snap, orig_mouse_mode, orphan_baseline)
		return

	# Connect EventBus probes
	if eb.has_signal("weapon_inspect_started"):
		eb.connect("weapon_inspect_started", _on_weapon_inspect_started)
	if eb.has_signal("range_weapon_swap_requested"):
		eb.connect("range_weapon_swap_requested", _on_range_weapon_swap_requested)
	if eb.has_signal("range_target_hit"):
		eb.connect("range_target_hit", _on_range_target_hit)

	# ==========================================================================
	# SUITE 1: 28-CLIP ANATOMICAL fp_arms.glb & 5-WEAPON MILSIM KINESTHETICS
	# ==========================================================================
	print("[1/5] Suite 1: 28-Clip Anatomical fp_arms.glb & 5-Weapon MilSim Kinesthetics...")

	_assert(ResourceLoader.exists(FP_ARMS_PATH), "fp_arms.glb exists at %s" % FP_ARMS_PATH)
	if ResourceLoader.exists(FP_ARMS_PATH):
		var arms_ps: PackedScene = load(FP_ARMS_PATH) as PackedScene
		_assert(arms_ps != null, "fp_arms.glb loaded as PackedScene")
		if arms_ps != null:
			var arms_inst: Node3D = arms_ps.instantiate() as Node3D
			root.add_child(arms_inst)
			var skel: Skeleton3D = _find_node_of_type(arms_inst, "Skeleton3D") as Skeleton3D
			var ap: AnimationPlayer = _find_node_of_type(arms_inst, "AnimationPlayer") as AnimationPlayer
			_assert(skel != null and skel.get_bone_count() >= 50, "fp_arms.glb Skeleton3D has >= 50 bones (got %d)" % (skel.get_bone_count() if skel != null else 0))
			_assert(ap != null, "fp_arms.glb contains AnimationPlayer")
			if ap != null:
				var raw_list: PackedStringArray = ap.get_animation_list()
				var norm_clips: Dictionary = {}
				for raw_name in raw_list:
					var s_name: String = str(raw_name)
					var slash_i: int = s_name.rfind("/")
					var short_name: String = s_name.substr(slash_i + 1) if slash_i >= 0 else s_name
					norm_clips[short_name] = true
				var missing_legacy: Array[String] = []
				for cname in LEGACY_16_CLIPS:
					if not norm_clips.has(cname):
						missing_legacy.append(cname)
				var missing_new: Array[String] = []
				for cname in NEW_12_CLIPS:
					if not norm_clips.has(cname):
						missing_new.append(cname)
				_assert(missing_legacy.is_empty(), "fp_arms.glb retains all 16 legacy clips (missing=%s)" % str(missing_legacy))
				_assert(missing_new.is_empty(), "fp_arms.glb contains all 12 new v3.8.0 clips (missing=%s)" % str(missing_new))
				_assert(norm_clips.size() >= 28, "fp_arms.glb total unique clip count >= 28 (got %d)" % norm_clips.size())
			root.remove_child(arms_inst)
			arms_inst.queue_free()
			await _wait_frames(1)

	# Weapon catalog distinct MilSim kinesthetic parameters
	var st_k54: Dictionary = cat.call("get_weapon", GameConstants.WEAPON_K54) as Dictionary
	var st_akm: Dictionary = cat.call("get_weapon", GameConstants.WEAPON_AKM) as Dictionary
	var st_m79: Dictionary = cat.call("get_weapon", GameConstants.WEAPON_M79) as Dictionary
	var st_rpd: Dictionary = cat.call("get_weapon", GameConstants.WEAPON_RPD) as Dictionary
	var st_b41: Dictionary = cat.call("get_weapon", GameConstants.WEAPON_B41) as Dictionary

	_assert(
		float(st_k54.get("ads_speed", 0.0)) > float(st_akm.get("ads_speed", 0.0))
		and float(st_akm.get("ads_speed", 0.0)) > float(st_rpd.get("ads_speed", 0.0))
		and float(st_akm.get("ads_speed", 0.0)) > float(st_b41.get("ads_speed", 0.0)),
		"Distinct per-weapon ads_speed hierarchy (k54=%.1f > akm=%.1f > rpd=%.1f / b41=%.1f)" % [
			float(st_k54.get("ads_speed", 0.0)),
			float(st_akm.get("ads_speed", 0.0)),
			float(st_rpd.get("ads_speed", 0.0)),
			float(st_b41.get("ads_speed", 0.0)),
		]
	)
	_assert(
		float(st_k54.get("draw_time", 99.0)) < float(st_akm.get("draw_time", 0.0))
		and float(st_akm.get("draw_time", 99.0)) < float(st_rpd.get("draw_time", 0.0))
		and float(st_rpd.get("draw_time", 99.0)) < float(st_b41.get("draw_time", 0.0)),
		"Distinct per-weapon draw_time hierarchy (k54=%.2f < akm=%.2f < rpd=%.2f < b41=%.2f)" % [
			float(st_k54.get("draw_time", 0.0)),
			float(st_akm.get("draw_time", 0.0)),
			float(st_rpd.get("draw_time", 0.0)),
			float(st_b41.get("draw_time", 0.0)),
		]
	)
	_assert(
		float(st_k54.get("weight_inertia", 99.0)) < float(st_akm.get("weight_inertia", 0.0))
		and float(st_akm.get("weight_inertia", 99.0)) < float(st_rpd.get("weight_inertia", 0.0))
		and float(st_rpd.get("weight_inertia", 99.0)) < float(st_b41.get("weight_inertia", 0.0)),
		"Distinct per-weapon weight_inertia hierarchy (k54=%.2f < akm=%.2f < rpd=%.2f < b41=%.2f)" % [
			float(st_k54.get("weight_inertia", 0.0)),
			float(st_akm.get("weight_inertia", 0.0)),
			float(st_rpd.get("weight_inertia", 0.0)),
			float(st_b41.get("weight_inertia", 0.0)),
		]
	)
	_assert(
		bool(st_akm.get("supports_chamber_round", false))
		and bool(st_k54.get("supports_chamber_round", false))
		and not bool(st_rpd.get("supports_chamber_round", false))
		and not bool(st_b41.get("supports_chamber_round", false))
		and not bool(st_m79.get("supports_chamber_round", false)),
		"Chamber +1 support enabled strictly on AKM & K54 (not open-bolt RPD / single-shot B41 & M79)"
	)

	# Build isolated test arena for Suites 1 & 2
	var arena: Node3D = Node3D.new()
	arena.name = "QA10CoreArena"
	root.add_child(arena)
	temp_nodes.append(arena)

	var floor_body: StaticBody3D = StaticBody3D.new()
	floor_body.collision_layer = GameConstants.LAYER_WORLD_STATIC
	var floor_col: CollisionShape3D = CollisionShape3D.new()
	var floor_box: BoxShape3D = BoxShape3D.new()
	floor_box.size = Vector3(120.0, 1.0, 120.0)
	floor_col.shape = floor_box
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_col)
	arena.add_child(floor_body)

	var ballistics: ProjectileBallistics = ProjectileBallistics.new()
	arena.add_child(ballistics)
	var vfx_arena: CombatVFXManager = CombatVFXManager.new()
	arena.add_child(vfx_arena)
	var player: PlayerController = PlayerController.new()
	player.position = Vector3(0.0, 0.2, 0.0)
	arena.add_child(player)

	await _wait_physics(3)
	var ws: WeaponSystem = player.get_weapon_system()
	_assert(ws != null, "PlayerController instantiated WeaponSystem for Suite 1")
	if ws != null:
		ws.set_ballistics_ref(ballistics)
		ws.configure_loadout(GameConstants.WEAPON_AKM, GameConstants.WEAPON_B41)
		await _wait_frames(2)

		var fp_anim: FPViewmodelAnimator = ws.get_viewmodel_animator()
		_assert(fp_anim != null, "WeaponSystem created FPViewmodelAnimator")
		if fp_anim != null:
			# Verify clip resolution for all 5 weapons
			var clip_res_ok: bool = (
				fp_anim.get_tactical_reload_clip_for_weapon("akm") == "reload_akm_tac"
				and fp_anim.get_tactical_reload_clip_for_weapon("k54") == "reload_k54_tac"
			)
			for wid_c in ["akm", "rpd", "b41", "m79", "k54"]:
				if fp_anim.get_draw_clip_for_weapon(wid_c) != "draw_" + wid_c:
					clip_res_ok = false
				if fp_anim.get_inspect_clip_for_weapon(wid_c) != "inspect_" + wid_c:
					clip_res_ok = false
			_assert(clip_res_ok, "FPViewmodelAnimator resolves tactical reload, draw & inspect clips for all 5 weapons")

			# Second-order spring telemetry response to look delta & landing impact + clean decay
			player.call("_apply_look_delta", Vector2(22.0, -10.0), false)
			ws.notify_landing_impact(1.1)
			await _wait_frames(3)
			var tel_excited: Dictionary = fp_anim.get_spring_telemetry()
			var sw_pos_e: Vector2 = tel_excited.get("sway_pos", Vector2.ZERO) as Vector2
			var sw_vel_e: Vector2 = tel_excited.get("sway_vel", Vector2.ZERO) as Vector2
			var land_dip_e: float = float(tel_excited.get("land_dip", 0.0))
			var land_vel_e: float = float(tel_excited.get("land_vel", 0.0))
			var spring_moved: bool = (
				sw_pos_e.length() > 0.0002
				or sw_vel_e.length() > 0.001
				or absf(land_dip_e) > 0.0005
				or absf(land_vel_e) > 0.005
			)
			_assert(spring_moved, "Second-order spring responds to look delta & landing impact (sway=%.4f, dip=%.4f)" % [sw_pos_e.length(), land_dip_e])

			await _wait_frames(65)
			var tel_settled: Dictionary = fp_anim.get_spring_telemetry()
			var sw_pos_s: Vector2 = tel_settled.get("sway_pos", Vector2.ZERO) as Vector2
			var land_dip_s: float = float(tel_settled.get("land_dip", 0.0))
			_assert(
				is_finite(sw_pos_s.x) and is_finite(sw_pos_s.y) and is_finite(land_dip_s)
				and sw_pos_s.length() < 0.015 and absf(land_dip_s) < 0.015,
				"Second-order spring decays cleanly without divergence (sway=%.5f, dip=%.5f)" % [sw_pos_s.length(), land_dip_s]
			)

			# AKM Tactical Reload: fire 5 rounds (mag=25) -> reload_akm_tac (skips BoltCarrier rack) -> mag==31
			player.set_simulated_input(Vector2.ZERO, false, false, false, false)
			ws.set_firing(true)
			for _f in range(90):
				await physics_frame
				if int(ws.get_ammo_state().get("mag", 30)) <= 25:
					break
			ws.set_firing(false)
			await _wait_physics(3)
			var akm_partial_mag: int = int(ws.get_ammo_state().get("mag", 0))
			_assert(akm_partial_mag > 0 and akm_partial_mag <= 25, "AKM fired partial burst down to mag=%d" % akm_partial_mag)

			var akm_bolt: Node3D = fp_anim.get_cached_part("BoltCarrier")
			var akm_bolt_rest_z: float = akm_bolt.position.z if akm_bolt != null else 0.0
			var akm_rest_map_v: Variant = fp_anim.get("_rest_pos")
			if akm_rest_map_v is Dictionary and (akm_rest_map_v as Dictionary).has("BoltCarrier"):
				akm_bolt_rest_z = ((akm_rest_map_v as Dictionary)["BoltCarrier"] as Vector3).z

			ws.start_reload()
			await _wait_frames(2)
			var akm_tac_active: bool = ws.is_tactical_reload_active()
			var akm_tac_clip: String = fp_anim.get_active_clip_key()
			_assert(akm_tac_active and akm_tac_clip == "reload_akm_tac", "AKM partial reload triggers tactical reload_akm_tac (active=%s, clip=%s)" % [str(akm_tac_active), akm_tac_clip])

			var max_tac_bolt_delta: float = 0.0
			for _r in range(360):
				await physics_frame
				if akm_bolt != null and ws.is_reloading:
					max_tac_bolt_delta = maxf(max_tac_bolt_delta, absf(akm_bolt.position.z - akm_bolt_rest_z))
				if not ws.is_reloading:
					break
			var akm_tac_mag_after: int = int(ws.get_ammo_state().get("mag", 0))
			_assert(max_tac_bolt_delta < 0.003, "AKM tactical reload skips BoltCarrier rack (max_delta=%.5f)" % max_tac_bolt_delta)
			_assert(akm_tac_mag_after == 31, "AKM tactical reload completes to 31 (+1 chambered, got %d)" % akm_tac_mag_after)

			# AKM Empty Reload: drop to 1 round -> fire last round -> empty reload -> racks BoltCarrier -> mag==30
			var akm_store_v: Variant = ws.get("_ammo_store")
			if akm_store_v is Dictionary and (akm_store_v as Dictionary).has(GameConstants.WEAPON_AKM):
				((akm_store_v as Dictionary)[GameConstants.WEAPON_AKM] as Dictionary)["mag"] = 1
			ws.set_firing(true)
			for _f in range(25):
				await physics_frame
				if int(ws.get_ammo_state().get("mag", 1)) == 0:
					break
			ws.set_firing(false)
			await _wait_physics(3)
			_assert(int(ws.get_ammo_state().get("mag", -1)) == 0, "AKM emptied to mag=0 for empty reload test")

			ws.start_reload()
			await _wait_frames(2)
			var akm_empty_tac: bool = ws.is_tactical_reload_active()
			var akm_empty_clip: String = fp_anim.get_active_clip_key()
			_assert(not akm_empty_tac and akm_empty_clip == "reload_akm", "AKM empty reload uses full reload_akm (tac=%s, clip=%s)" % [str(akm_empty_tac), akm_empty_clip])
			for _r in range(360):
				await physics_frame
				if not ws.is_reloading:
					break
			var akm_empty_mag_after: int = int(ws.get_ammo_state().get("mag", 0))
			_assert(akm_empty_mag_after == 30, "AKM empty reload completes to 30 (no +1 chambered, got %d)" % akm_empty_mag_after)

			# K54 Tactical Reload: fire 2 rounds (mag=6) -> reload_k54_tac (Slide stays forward) -> mag==9
			ws.equip_slot(2)
			await _wait_frames(3)
			_assert(ws.get_current_weapon_id() == GameConstants.WEAPON_K54, "Equipped K54 pistol in slot 2")
			for _shot in range(2):
				ws.set_firing(true)
				await _wait_physics(3)
				ws.set_firing(false)
				await _wait_physics(14)
			var k54_partial_mag: int = int(ws.get_ammo_state().get("mag", 0))
			_assert(k54_partial_mag == 6, "K54 fired 2 semi-auto rounds (mag=%d, expected 6)" % k54_partial_mag)

			var k54_slide: Node3D = fp_anim.get_cached_part("Slide")
			var k54_slide_rest_z: float = k54_slide.position.z if k54_slide != null else 0.0
			var k54_rest_map_v: Variant = fp_anim.get("_rest_pos")
			if k54_rest_map_v is Dictionary and (k54_rest_map_v as Dictionary).has("Slide"):
				k54_slide_rest_z = ((k54_rest_map_v as Dictionary)["Slide"] as Vector3).z

			ws.start_reload()
			await _wait_frames(2)
			var k54_tac_active: bool = ws.is_tactical_reload_active()
			var k54_tac_clip: String = fp_anim.get_active_clip_key()
			_assert(k54_tac_active and k54_tac_clip == "reload_k54_tac", "K54 partial reload triggers tactical reload_k54_tac (active=%s, clip=%s)" % [str(k54_tac_active), k54_tac_clip])

			var max_k54_tac_slide_delta: float = 0.0
			for _r in range(260):
				await physics_frame
				if k54_slide != null and ws.is_reloading:
					max_k54_tac_slide_delta = maxf(max_k54_tac_slide_delta, absf(k54_slide.position.z - k54_slide_rest_z))
				if not ws.is_reloading:
					break
			var k54_tac_mag_after: int = int(ws.get_ammo_state().get("mag", 0))
			_assert(max_k54_tac_slide_delta < 0.005, "K54 tactical reload keeps Slide forward (max_delta=%.5f)" % max_k54_tac_slide_delta)
			_assert(k54_tac_mag_after == 9, "K54 tactical reload completes to 9 (+1 chambered, got %d)" % k54_tac_mag_after)

			# K54 Empty Reload: drop to 1 -> fire final round -> mag==0 -> empty reload -> mag==8
			if akm_store_v is Dictionary and (akm_store_v as Dictionary).has(GameConstants.WEAPON_K54):
				((akm_store_v as Dictionary)[GameConstants.WEAPON_K54] as Dictionary)["mag"] = 1
			ws.set_firing(true)
			await _wait_physics(4)
			ws.set_firing(false)
			await _wait_physics(4)
			_assert(int(ws.get_ammo_state().get("mag", -1)) == 0, "K54 emptied to mag=0 for empty reload test")

			ws.start_reload()
			await _wait_frames(2)
			var k54_empty_tac: bool = ws.is_tactical_reload_active()
			var k54_empty_clip: String = fp_anim.get_active_clip_key()
			_assert(not k54_empty_tac and k54_empty_clip == "reload_k54", "K54 empty reload uses full reload_k54 (tac=%s, clip=%s)" % [str(k54_empty_tac), k54_empty_clip])
			for _r in range(260):
				await physics_frame
				if not ws.is_reloading:
					break
			var k54_empty_mag_after: int = int(ws.get_ammo_state().get("mag", 0))
			_assert(k54_empty_mag_after == 8, "K54 empty reload completes to 8 (no +1 chambered, got %d)" % k54_empty_mag_after)

			# Weapon Inspect + Immediate Cancel on ADS, Fire & Reload
			ws.equip_slot(0)
			await _wait_frames(3)
			ws.set_ads(false)
			ws.set_firing(false)
			_inspect_events.clear()
			var ins_ok: bool = ws.start_inspect()
			await _wait_frames(2)
			_assert(
				ins_ok and ws.is_inspecting_weapon() and _inspect_events.size() == 1
				and str(_inspect_events[0].get("weapon_id", "")) == GameConstants.WEAPON_AKM
				and fp_anim.get_active_clip_key() == "inspect_akm",
				"Weapon Inspect starts cleanly, emits weapon_inspect_started & plays inspect_akm"
			)

			# Cancel on ADS
			ws.set_ads(true)
			await _wait_physics(2)
			_assert(not ws.is_inspecting_weapon(), "Weapon Inspect cancels immediately on ADS")
			ws.set_ads(false)
			await _wait_physics(2)

			# Cancel on Fire (wait for v3.10.4 ADS-gated shot to decrement mag < 30 for reload test)
			var ins_ok_2: bool = ws.start_inspect()
			await _wait_frames(1)
			ws.set_firing(true)
			await _wait_physics(2)
			_assert(ins_ok_2 and not ws.is_inspecting_weapon(), "Weapon Inspect cancels immediately on Fire")
			for _wf in range(28):
				await physics_frame
				await process_frame
				if int(ws.get_ammo_state().get("mag", 30)) < 30:
					break
			ws.set_firing(false)
			ws.cancel_buffered_ads_tap()
			await _wait_physics(3)

			# Cancel on Reload (mag is now < 30 after 1 fired shot)
			var ins_ok_3: bool = ws.start_inspect()
			await _wait_frames(1)
			ws.start_reload()
			await _wait_physics(1)
			_assert(ins_ok_3 and not ws.is_inspecting_weapon() and ws.is_reloading, "Weapon Inspect cancels immediately on Reload")
			# Switch away & back to cleanly cancel active reload before Suite 2
			ws.equip_slot(1)
			ws.equip_slot(0)
			await _wait_frames(2)

	# ==========================================================================
	# SUITE 2: PURE MILSIM DOCTRINE, 3-SLIDER SENSITIVITY, GYRO, LEAN & LOS AIM ASSIST
	# ==========================================================================
	print("[2/5] Suite 2: Pure MilSim Doctrine, 3-Slider Sensitivity, Gyro, Manual Lean & Aim Assist LOS Fix...")

	_assert(not ("auto_fire_on_target" in cs), "Pure MilSim ADR-0007: auto_fire_on_target permanently removed from CampaignState")
	_assert(int(cs.get("SAVE_VERSION")) == 4, "CampaignState.SAVE_VERSION == 4")
	var hud_ids_v: Variant = cs.get("HUD_CONTROL_IDS")
	var hud_ids: Array = hud_ids_v as Array if (hud_ids_v is Array) else []
	_assert(
		hud_ids.size() == 18 and hud_ids.has("lean_left") and hud_ids.has("lean_right") and hud_ids.has("inspect"),
		"CampaignState.HUD_CONTROL_IDS has 18 controls including lean_left, lean_right, inspect (got %d)" % hud_ids.size()
	)

	# 2a. 3-Slider Sensitivity Linear Scaling (Hipfire / ADS / Firing)
	cs.set("aim_assist_strength", 0.0)
	cs.set("invert_y", false)
	cs.set("gyro_mode", GameConstants.GyroMode.OFF)
	cs.set("look_sensitivity", 1.0)
	cs.set("ads_sensitivity_scale", 0.50)
	cs.set("firing_sensitivity_scale", 0.40)

	player.clear_simulated_input()
	player.is_ads = false
	ws.set_ads(false)
	ws.set_firing(false)
	player.rotation = Vector3.ZERO
	player.call("_apply_look_delta", Vector2(10.0, 0.0), false)
	var dy_hip_1: float = absf(player.rotation.y)

	cs.set("look_sensitivity", 2.0)
	player.rotation = Vector3.ZERO
	player.call("_apply_look_delta", Vector2(10.0, 0.0), false)
	var dy_hip_2: float = absf(player.rotation.y)
	_assert(dy_hip_1 > 0.01 and is_equal_approx(dy_hip_2, dy_hip_1 * 2.0), "Hipfire sensitivity scales linearly (1.0x=%.4f, 2.0x=%.4f)" % [dy_hip_1, dy_hip_2])

	cs.set("look_sensitivity", 1.0)
	player.is_ads = true
	player.rotation = Vector3.ZERO
	player.call("_apply_look_delta", Vector2(10.0, 0.0), false)
	var dy_ads: float = absf(player.rotation.y)
	_assert(is_equal_approx(dy_ads, dy_hip_1 * 0.50), "ADS sensitivity slider scales cleanly (ads=%.4f == 0.50x hip=%.4f)" % [dy_ads, dy_hip_1 * 0.50])

	player.is_ads = false
	ws.set_firing(true)
	player.rotation = Vector3.ZERO
	player.call("_apply_look_delta", Vector2(10.0, 0.0), false)
	var dy_fire: float = absf(player.rotation.y)
	_assert(is_equal_approx(dy_fire, dy_hip_1 * 0.40), "Firing sensitivity slider scales cleanly (fire=%.4f == 0.40x hip=%.4f)" % [dy_fire, dy_hip_1 * 0.40])

	player.is_ads = true
	player.rotation = Vector3.ZERO
	player.call("_apply_look_delta", Vector2(10.0, 0.0), false)
	var dy_ads_fire: float = absf(player.rotation.y)
	_assert(is_equal_approx(dy_ads_fire, dy_hip_1 * 0.20), "Combined ADS + Firing sensitivity multiplies cleanly (ads+fire=%.4f == 0.20x)" % dy_ads_fire)

	ws.set_firing(false)
	ws.set_ads(false)
	player.is_ads = false
	player.reset_recoil_offset()
	await _wait_physics(2)

	# 2b. Gyroscope (OFF / ADS_ONLY / ALWAYS) via set_simulated_gyro()
	cs.set("gyro_sensitivity", 1.0)
	player.set_simulated_gyro(Vector3(0.45, 0.90, 0.0))

	cs.set("gyro_mode", GameConstants.GyroMode.OFF)
	player.reset_recoil_offset()
	player.rotation = Vector3.ZERO
	await _wait_physics(5)
	var gyro_off_yaw: float = absf(player.rotation.y)
	_assert(gyro_off_yaw < 0.0001, "Gyroscope OFF produces 0 yaw delta (got %.6f)" % gyro_off_yaw)

	cs.set("gyro_mode", GameConstants.GyroMode.ADS_ONLY)
	player.is_ads = false
	ws.set_ads(false)
	player.reset_recoil_offset()
	player.rotation = Vector3.ZERO
	await _wait_physics(5)
	var gyro_ads_hip_yaw: float = absf(player.rotation.y)
	_assert(gyro_ads_hip_yaw < 0.0001, "Gyroscope ADS_ONLY produces 0 delta in hipfire (got %.6f)" % gyro_ads_hip_yaw)

	player.set_simulated_input(Vector2.ZERO, false, false, false, true)
	player.reset_recoil_offset()
	player.rotation = Vector3.ZERO
	await _wait_physics(6)
	var gyro_ads_on_yaw: float = absf(player.rotation.y)
	_assert(gyro_ads_on_yaw > 0.02, "Gyroscope ADS_ONLY rotates smoothly while ADS (yaw=%.4f rad)" % gyro_ads_on_yaw)

	player.set_simulated_input(Vector2.ZERO, false, false, false, false)
	ws.set_ads(false)
	player.is_ads = false
	cs.set("gyro_mode", GameConstants.GyroMode.ALWAYS)
	player.rotation = Vector3.ZERO
	await _wait_physics(6)
	var gyro_always_yaw: float = absf(player.rotation.y)
	_assert(gyro_always_yaw > 0.02, "Gyroscope ALWAYS rotates smoothly in hipfire (yaw=%.4f rad)" % gyro_always_yaw)

	player.clear_simulated_gyro()
	cs.set("gyro_mode", GameConstants.GyroMode.OFF)

	# 2c. Manual Lean Left/Right (Tap & Hold), Auto-Cancel on Sprint & Prone
	player.position = Vector3(10.0, 0.2, 0.0)
	player.set_simulated_input(Vector2.ZERO, false, false, false, false)
	await _wait_physics(4)

	cs.set("lean_hold_mode", false)
	eb.emit_signal("touch_lean_toggled", -1)
	await _wait_physics(16)
	_assert(player.get_manual_lean_dir() == -1 and player.get_lean_ratio() < -0.5, "Manual Lean Tap Left engages cleanly (dir=%d, ratio=%.2f)" % [player.get_manual_lean_dir(), player.get_lean_ratio()])

	eb.emit_signal("touch_lean_toggled", -1)
	await _wait_physics(4)
	_assert(player.get_manual_lean_dir() == 0, "Manual Lean Tap Left toggles back to center (dir=%d)" % player.get_manual_lean_dir())

	eb.emit_signal("touch_lean_toggled", 1)
	await _wait_physics(16)
	_assert(player.get_manual_lean_dir() == 1 and player.get_lean_ratio() > 0.5, "Manual Lean Tap Right engages cleanly (dir=%d, ratio=%.2f)" % [player.get_manual_lean_dir(), player.get_lean_ratio()])

	# Sprint auto-cancels manual lean
	player.set_simulated_input(Vector2(0.0, -1.0), true, false, false, false)
	await _wait_physics(10)
	_assert(player.get_manual_lean_dir() == 0, "Sprinting auto-cancels active manual lean (dir=%d)" % player.get_manual_lean_dir())

	# Prone auto-cancels manual lean
	player.set_simulated_input(Vector2.ZERO, false, false, false, false)
	await _wait_physics(4)
	eb.emit_signal("touch_lean_toggled", -1)
	await _wait_physics(3)
	_assert(player.get_manual_lean_dir() == -1, "Re-engaged manual lean left before prone test")
	player.trigger_simulated_prone()
	await _wait_physics(10)
	_assert(player.get_stance() == GameConstants.Stance.PRONE and player.get_manual_lean_dir() == 0, "Going Prone auto-cancels active manual lean (stance=%d, dir=%d)" % [player.get_stance(), player.get_manual_lean_dir()])
	player.trigger_simulated_prone()
	await _wait_physics(16)

	# Hold mode
	cs.set("lean_hold_mode", true)
	eb.emit_signal("touch_lean_left_state", true)
	await _wait_physics(2)
	var hold_l_on: int = player.get_manual_lean_dir()
	eb.emit_signal("touch_lean_left_state", false)
	await _wait_physics(2)
	var hold_l_off: int = player.get_manual_lean_dir()
	eb.emit_signal("touch_lean_right_state", true)
	await _wait_physics(2)
	var hold_r_on: int = player.get_manual_lean_dir()
	eb.emit_signal("touch_lean_right_state", false)
	await _wait_physics(2)
	var hold_r_off: int = player.get_manual_lean_dir()
	_assert(
		hold_l_on == -1 and hold_l_off == 0 and hold_r_on == 1 and hold_r_off == 0,
		"Manual Lean Hold mode tracks press/release cleanly (L=%d->%d, R=%d->%d)" % [hold_l_on, hold_l_off, hold_r_on, hold_r_off]
	)
	cs.set("lean_hold_mode", false)

	# 2d. HUDLayoutEditorUI 18 Controls & DEVICE_ID_EMULATION Immunity
	var hud_ed: HUDLayoutEditorUI = HUDLayoutEditorUI.new()
	hud_ed.name = "QA10HUDLayoutEditor"
	root.add_child(hud_ed)
	hud_ed.open_editor()
	await _wait_frames(2)
	var ed_rects: Dictionary = hud_ed.get_all_preview_rects()
	_assert(
		ed_rects.size() == 18 and ed_rects.has("lean_left") and ed_rects.has("lean_right") and ed_rects.has("inspect"),
		"HUDLayoutEditorUI previews all 18 controls incl lean_left, lean_right & inspect (got %d)" % ed_rects.size()
	)
	hud_ed.select_control("fire")
	var lean_rect: Rect2 = hud_ed.get_control_preview_rect("lean_left")
	var emu_mb: InputEventMouseButton = InputEventMouseButton.new()
	emu_mb.device = InputEvent.DEVICE_ID_EMULATION
	emu_mb.button_index = MOUSE_BUTTON_LEFT
	emu_mb.pressed = true
	emu_mb.position = lean_rect.get_center()
	emu_mb.global_position = lean_rect.get_center()
	hud_ed._input(emu_mb)
	await _wait_frames(1)
	_assert(hud_ed.get_selected_control_id() == "fire", "HUDLayoutEditorUI strictly ignores DEVICE_ID_EMULATION synthetic mouse input")
	hud_ed.select_control("lean_left")
	var sel_ll: String = hud_ed.get_selected_control_id()
	hud_ed.select_control("inspect")
	var sel_ins: String = hud_ed.get_selected_control_id()
	_assert(sel_ll == "lean_left" and sel_ins == "inspect", "HUDLayoutEditorUI selects lean_left & inspect cleanly")
	hud_ed.close_editor()
	root.remove_child(hud_ed)
	hud_ed.queue_free()
	await _wait_frames(1)

	# 2e. Aim Assist Wallhack Fix (strict MASK_AI_LOS raycast)
	player.clear_simulated_input()
	player.position = Vector3(0.0, 0.05, 0.0)
	player.rotation = Vector3.ZERO
	if is_instance_valid(player.head_pivot):
		player.head_pivot.rotation = Vector3.ZERO
	cs.set("aim_assist_strength", 1.0)

	var dummy_en: StaticBody3D = StaticBody3D.new()
	dummy_en.name = "QA10LosDummyEnemy"
	dummy_en.collision_layer = GameConstants.LAYER_ENEMY
	dummy_en.add_to_group("enemy")
	dummy_en.position = Vector3(0.45, 0.0, -12.0)
	var en_col: CollisionShape3D = CollisionShape3D.new()
	var en_caps: CapsuleShape3D = CapsuleShape3D.new()
	en_caps.radius = 0.4
	en_caps.height = 1.8
	en_col.shape = en_caps
	en_col.position = Vector3(0.0, 0.9, 0.0)
	dummy_en.add_child(en_col)
	var en_dmg: DamageableComponent = DamageableComponent.new()
	en_dmg.max_hp = 100.0
	en_dmg.current_hp = 100.0
	en_dmg.faction = GameConstants.FACTION_KR
	dummy_en.add_child(en_dmg)
	arena.add_child(dummy_en)

	var wall_body: StaticBody3D = StaticBody3D.new()
	wall_body.name = "QA10LosBlockerWall"
	wall_body.collision_layer = GameConstants.LAYER_WORLD_STATIC
	wall_body.position = Vector3(0.0, 1.5, -6.0)
	var wall_col: CollisionShape3D = CollisionShape3D.new()
	var wall_box: BoxShape3D = BoxShape3D.new()
	wall_box.size = Vector3(8.0, 4.5, 0.6)
	wall_col.shape = wall_box
	wall_body.add_child(wall_col)
	arena.add_child(wall_body)

	await _wait_physics(3)
	var blocked_aa: Dictionary = player.call("_compute_mobile_aim_assist", Vector2(2.0, 0.0), 1.0) as Dictionary
	var blocked_fric: float = float(blocked_aa.get("friction", 0.0))
	var blocked_pull: Vector2 = blocked_aa.get("pull", Vector2.ONE) as Vector2
	_assert(
		is_equal_approx(blocked_fric, 1.0) and blocked_pull.length() < 0.0001,
		"Aim Assist LOS wallhack fix: solid wall blocks friction & pull (fric=%.3f, pull=%s)" % [blocked_fric, str(blocked_pull)]
	)

	arena.remove_child(wall_body)
	wall_body.queue_free()
	await _wait_physics(3)
	var clear_aa: Dictionary = player.call("_compute_mobile_aim_assist", Vector2(2.0, 0.0), 1.0) as Dictionary
	var clear_fric: float = float(clear_aa.get("friction", 1.0))
	var clear_pull: Vector2 = clear_aa.get("pull", Vector2.ZERO) as Vector2
	_assert(
		clear_fric < 1.0 and clear_pull.length() > 0.0001,
		"Aim Assist engages cleanly once wall is removed (fric=%.3f < 1.0, pull=%.5f)" % [clear_fric, clear_pull.length()]
	)

	# Tear down standalone arena cleanly before live Main / ch00_thao_truong tests
	vfx_arena.clear_all_vfx()
	root.remove_child(arena)
	temp_nodes.erase(arena)
	arena.queue_free()
	await _wait_frames(3)

	# ==========================================================================
	# SUITE 3: 4-TAB SETTINGS UI, 4-TIER GRAPHICS PRESETS, FPS/FOV/BRIGHTNESS & AI DIFFICULTY
	# ==========================================================================
	print("[3/5] Suite 3: 4-Tab Settings UI, 4-Tier Graphics Presets, 30/60/120 FPS, FOV, Brightness & 3-Tier AI Difficulty...")

	var main_ps: PackedScene = load(MAIN_SCENE_PATH) as PackedScene
	_assert(main_ps != null, "Main.tscn loaded for Suites 3 & 4")
	if main_ps == null:
		await _finish_and_quit(eb, cs, dlc, audio, main_node, temp_nodes, had_orig_save, orig_save_bytes, orig_cs_snap, orig_mouse_mode, orphan_baseline)
		return

	main_node = main_ps.instantiate()
	root.add_child(main_node)
	await _wait_frames(3)

	var battle: Node = main_node.call("start_chapter_direct", GameConstants.SANDBOX_CHAPTER_ID) as Node
	await _wait_frames(4)
	_assert(battle != null and is_instance_valid(battle), "Main.start_chapter_direct('ch00_thao_truong') launched live BattleLevel")
	if battle == null:
		await _finish_and_quit(eb, cs, dlc, audio, main_node, temp_nodes, had_orig_save, orig_save_bytes, orig_cs_snap, orig_mouse_mode, orphan_baseline)
		return

	var b_player: PlayerController = battle.call("get_player") as PlayerController
	var b_hud: Control = battle.call("get_hud") as Control
	var b_env: EnvironmentLighting = battle.call("get_environment_lighting") as EnvironmentLighting
	var b_vfx: CombatVFXManager = battle.call("get_vfx_manager") as CombatVFXManager
	var b_lb: Node = battle.call("get_level_builder") as Node
	var b_md: MissionDirector = battle.call("get_mission_director") as MissionDirector
	var pause_ui: Control = battle.get("_pause_ui") as Control
	if not is_instance_valid(pause_ui):
		pause_ui = battle.find_child("PauseAndSettingsUI", true, false) as Control

	_assert(is_instance_valid(pause_ui), "BattleLevel PauseAndSettingsUI active")
	if is_instance_valid(pause_ui):
		battle.call("toggle_pause")
		await _wait_frames(2)

		_assert(int(pause_ui.call("get_tab_count")) == 4, "PauseAndSettingsUI has exactly 4 tabs (got %d)" % int(pause_ui.call("get_tab_count")))

		var tabs_ok: bool = true
		var pages_v: Variant = pause_ui.get("_tab_pages")
		var pages: Array = pages_v as Array if (pages_v is Array) else []
		for ti in range(4):
			pause_ui.call("select_tab", ti)
			if int(pause_ui.call("get_active_tab")) != ti:
				tabs_ok = false
			if pages.size() == 4:
				for pi in range(4):
					var pg: Control = pages[pi] as Control
					if is_instance_valid(pg) and pg.visible != (pi == ti):
						tabs_ok = false
		_assert(tabs_ok, "Switching all 4 Settings tabs updates active tab & single visible page cleanly")

		# Pure MilSim text audit: zero "Truot" / "Auto-Fire" text anywhere inside PauseAndSettingsUI
		var all_ui_texts: Array[String] = []
		_collect_ui_texts(pause_ui, all_ui_texts)
		var forbidden_hits: Array[String] = []
		for txt in all_ui_texts:
			var low_t: String = txt.to_lower()
			if low_t.find("trượt") >= 0 or low_t.find("auto-fire") >= 0 or low_t.find("tự động bắn") >= 0:
				forbidden_hits.append(txt)
		_assert(forbidden_hits.is_empty(), "PauseAndSettingsUI contains zero arcade Slide ('Truot') or Auto-Fire labels (found=%s)" % str(forbidden_hits))

		# Legacy & v3.8.0 QA getters valid
		var legacy_getters_ok: bool = (
			is_instance_valid(pause_ui.call("get_hud_editor_button"))
			and is_instance_valid(pause_ui.call("get_ads_mode_button"))
			and is_instance_valid(pause_ui.call("get_left_fire_button"))
			and is_instance_valid(pause_ui.call("get_hq_audio_button"))
			and is_instance_valid(pause_ui.call("get_manual_lean_button"))
			and is_instance_valid(pause_ui.call("get_lean_mode_button"))
			and is_instance_valid(pause_ui.call("get_fov_slider"))
			and is_instance_valid(pause_ui.call("get_brightness_slider"))
			and is_instance_valid(pause_ui.call("get_fps_counter_button"))
		)
		_assert(legacy_getters_ok, "All legacy & v3.8.0 PauseAndSettingsUI button/slider getters return valid Controls")

		# 1-Tap 4-Tier Graphics Presets -> live EnvironmentLighting, CombatVFXManager & Viewport update
		pause_ui.call("select_tab", 2)
		var gfx_btns: Dictionary = pause_ui.call("get_graphics_preset_buttons") as Dictionary
		var sun: DirectionalLight3D = b_env.get_sun_light() if is_instance_valid(b_env) else null
		var we: WorldEnvironment = b_env.get_world_environment() if is_instance_valid(b_env) else null
		var env_res: Environment = we.environment if (we != null) else null
		var vp: Viewport = cs.get_viewport()

		var presets_passed: int = 0
		for pname in GameConstants.GRAPHICS_PRESETS:
			var btn_p: Button = gfx_btns.get(pname, null) as Button
			if not is_instance_valid(btn_p):
				continue
			btn_p.emit_signal("pressed")
			await _wait_frames(1)
			var prof: Dictionary = GameConstants.get_graphics_preset_profile(pname)
			var exp_msaa: Viewport.MSAA = Viewport.MSAA_2X
			match int(prof["msaa"]):
				0:
					exp_msaa = Viewport.MSAA_DISABLED
				2:
					exp_msaa = Viewport.MSAA_4X
				_:
					exp_msaa = Viewport.MSAA_2X
			var exp_aa: Viewport.ScreenSpaceAA = Viewport.SCREEN_SPACE_AA_FXAA if bool(prof["fxaa"]) else Viewport.SCREEN_SPACE_AA_DISABLED
			var shadows_exp: bool = bool(prof["shadows_enabled"])
			var sdist_ok: bool = (not shadows_exp) or (sun != null and is_equal_approx(sun.directional_shadow_max_distance, float(prof["shadow_dist"])))
			var one_ok: bool = (
				str(cs.get("graphics_quality")) == pname
				and sun != null and sun.shadow_enabled == shadows_exp and sdist_ok
				and env_res != null and env_res.glow_enabled == bool(prof["glow_enabled"])
				and is_instance_valid(b_vfx) and is_equal_approx(b_vfx.get_vfx_density_scale(), float(prof["vfx_scale"]))
				and vp != null and is_equal_approx(vp.scaling_3d_scale, float(prof["render_scale"]))
				and vp.msaa_3d == exp_msaa and vp.screen_space_aa == exp_aa
			)
			if one_ok:
				presets_passed += 1
		_assert(presets_passed == 4, "All 4 Graphics Presets (low/medium/high/ultra) drive EnvLighting, VFX scale & Viewport live (%d/4)" % presets_passed)
		# Restore High preset
		if gfx_btns.has(GameConstants.GRAPHICS_PRESET_HIGH) and is_instance_valid(gfx_btns[GameConstants.GRAPHICS_PRESET_HIGH]):
			(gfx_btns[GameConstants.GRAPHICS_PRESET_HIGH] as Button).emit_signal("pressed")

		# 30 / 60 / 120 FPS buttons
		var fps_btns: Dictionary = pause_ui.call("get_fps_buttons") as Dictionary
		var fps_ok_count: int = 0
		for fps_val in GameConstants.ALLOWED_TARGET_FPS:
			var fbtn: Button = fps_btns.get(fps_val, null) as Button
			if is_instance_valid(fbtn):
				fbtn.emit_signal("pressed")
				if int(cs.get("target_fps")) == fps_val and Engine.max_fps == fps_val:
					fps_ok_count += 1
		_assert(fps_ok_count == 3, "Target FPS selector supports 30 / 60 / 120 FPS live (%d/3)" % fps_ok_count)
		if fps_btns.has(60) and is_instance_valid(fps_btns[60]):
			(fps_btns[60] as Button).emit_signal("pressed")

		# Brightness scaling without base-brightness drift
		var bright_sld: HSlider = pause_ui.call("get_brightness_slider") as HSlider
		var base_b: float = float(b_env.get("_chapter_base_brightness")) if is_instance_valid(b_env) else 1.0
		bright_sld.value = 1.25
		var b_hi_ok: bool = env_res != null and is_equal_approx(env_res.adjustment_brightness, base_b * bright_sld.value) and is_equal_approx(bright_sld.value, 1.25)
		bright_sld.value = 0.85
		var b_lo_ok: bool = env_res != null and is_equal_approx(env_res.adjustment_brightness, base_b * bright_sld.value) and is_equal_approx(bright_sld.value, 0.85)
		for bv in [1.15, 0.91, 1.21, 1.05]:
			bright_sld.value = bv
		var b_slider_exact: bool = env_res != null and is_equal_approx(env_res.adjustment_brightness, base_b * bright_sld.value)
		cs.set("brightness", 1.0)
		cs.call("apply_runtime_settings")
		var b_zero_drift: bool = (
			env_res != null
			and is_equal_approx(env_res.adjustment_brightness, base_b * 1.00)
			and is_equal_approx(float(b_env.get("_chapter_base_brightness")), base_b)
		)
		_assert(b_hi_ok and b_lo_ok and b_slider_exact and b_zero_drift, "Brightness slider (0.85..1.25) scales EnvLighting live with 0 base-brightness drift")

		# FPS Counter HUD toggle
		var fps_cnt_btn: Button = pause_ui.call("get_fps_counter_button") as Button
		var orig_fps_vis: bool = bool(cs.get("show_fps_counter"))
		fps_cnt_btn.emit_signal("pressed")
		var toggled_vis_1: bool = is_instance_valid(b_hud) and bool(b_hud.call("is_fps_counter_visible"))
		fps_cnt_btn.emit_signal("pressed")
		var toggled_vis_2: bool = is_instance_valid(b_hud) and bool(b_hud.call("is_fps_counter_visible"))
		_assert(
			toggled_vis_1 == (not orig_fps_vis) and toggled_vis_2 == orig_fps_vis,
			"FPS Counter button toggles TacticalHUD.is_fps_counter_visible() cleanly (%s -> %s -> %s)" % [str(orig_fps_vis), str(toggled_vis_1), str(toggled_vis_2)]
		)

		# 3-Tier Combat Difficulty -> live EnemyAIController update with 0 compounding
		pause_ui.call("select_tab", 1)
		var diff_btns: Dictionary = pause_ui.call("get_difficulty_buttons") as Dictionary
		var sample_enemy: EnemyAIController = _find_live_enemy(battle)
		_assert(is_instance_valid(sample_enemy), "Found live EnemyAIController in ch00_thao_truong for Difficulty QA")
		if is_instance_valid(sample_enemy):
			var st0: Dictionary = sample_enemy.get_effective_difficulty_stats()
			var base_dmg: float = float(st0.get("base_weapon_damage", 12.0))
			var base_acc: float = float(st0.get("base_accuracy", 0.72))
			var base_det: float = float(st0.get("base_detection_rate", 1.95))
			var base_acq: float = float(st0.get("base_aim_acquire_sec", 0.35))

			var diff_cycle: Array[int] = [
				GameConstants.Difficulty.CHIEN_SI,
				GameConstants.Difficulty.THUC_TE,
				GameConstants.Difficulty.CUU_BINH,
				GameConstants.Difficulty.THUC_TE,
				GameConstants.Difficulty.CHIEN_SI,
				GameConstants.Difficulty.CUU_BINH,
			]
			var diff_all_exact: bool = true
			for d_tier in diff_cycle:
				var dbtn: Button = diff_btns.get(d_tier, null) as Button
				if not is_instance_valid(dbtn):
					diff_all_exact = false
					break
				dbtn.emit_signal("pressed")
				var eff: Dictionary = sample_enemy.get_effective_difficulty_stats()
				var mods: Dictionary = GameConstants.get_difficulty_modifiers(d_tier)
				var exp_dmg: float = base_dmg * float(mods["damage_mult"])
				var exp_acc: float = clampf(base_acc * float(mods["accuracy_mult"]), 0.15, 0.96)
				var exp_det: float = base_det * float(mods["detect_mult"])
				var exp_acq: float = maxf(base_acq * float(mods["acquire_mult"]), 0.14)
				if (
					int(eff.get("difficulty", -1)) != d_tier
					or not is_equal_approx(float(eff.get("weapon_damage", -1.0)), exp_dmg)
					or not is_equal_approx(float(eff.get("accuracy", -1.0)), exp_acc)
					or not is_equal_approx(float(eff.get("detection_rate", -1.0)), exp_det)
					or not is_equal_approx(float(eff.get("aim_acquire_sec", -1.0)), exp_acq)
				):
					diff_all_exact = false
			_assert(diff_all_exact, "3-tier Difficulty (CHIEN_SI/CUU_BINH/THUC_TE) updates live EnemyAIController with 0 compounding over 6 toggles")

		# Camera FOV slider dynamically drives PlayerController.camera.fov when unpaused
		pause_ui.call("select_tab", 2)
		var fov_sld: HSlider = pause_ui.call("get_fov_slider") as HSlider
		fov_sld.value = 88.0
		battle.call("toggle_pause")
		await _wait_physics(32)
		var fov_hi: float = b_player.get_camera().fov if is_instance_valid(b_player) else 0.0
		battle.call("toggle_pause")
		await _wait_frames(1)
		fov_sld.value = 67.0
		battle.call("toggle_pause")
		await _wait_physics(32)
		var fov_lo: float = b_player.get_camera().fov if is_instance_valid(b_player) else 0.0
		_assert(fov_hi > 83.0 and fov_lo < 71.0, "FOV slider (65..90) smoothly drives live PlayerController camera FOV (hi=%.1f, lo=%.1f)" % [fov_hi, fov_lo])
		cs.set("camera_fov", GameConstants.BASE_FOV)
		cs.call("apply_runtime_settings")
		await _wait_frames(2)

	# ==========================================================================
	# SUITE 4: ch00_thao_truong LIVE FIRING RANGE & 5-WEAPON INSTANT SWAP RACK
	# ==========================================================================
	print("[4/5] Suite 4: ch00_thao_truong Live Firing Range, 5-Weapon Swap Rack & Vulkan Draw Calls...")

	_assert(is_instance_valid(b_lb), "ch00_thao_truong LevelBuilder active")
	if is_instance_valid(b_lb):
		var range_targets: Array = b_lb.call("get_range_targets") as Array
		_assert(range_targets.size() == 6, "LevelBuilder spawned 6 firing range targets (got %d)" % range_targets.size())

		var static_dists: Array[int] = []
		var moving_nodes: Array[Node3D] = []
		var moving_init_x: Array[float] = []
		var tgt_15m: Node3D = null
		var tgt_move_25m: Node3D = null
		for t_v in range_targets:
			var tn: Node3D = t_v as Node3D
			if not is_instance_valid(tn):
				continue
			var tid: String = str(tn.get_meta("target_id", ""))
			var d_m: int = int(round(float(tn.get_meta("distance_m", 0.0))))
			var is_mv: bool = bool(tn.get_meta("is_moving", false))
			if is_mv:
				moving_nodes.append(tn)
				moving_init_x.append(tn.position.x)
				if tid == "tgt_move_25m" or tgt_move_25m == null:
					tgt_move_25m = tn
			else:
				static_dists.append(d_m)
				if tid == "tgt_15m" or tgt_15m == null:
					tgt_15m = tn

		static_dists.sort()
		_assert(
			static_dists == [15, 30, 50, 80] and moving_nodes.size() == 2,
			"Firing range layout matches 15m/30m/50m/80m static (%s) + 2 moving targets (%d)" % [str(static_dists), moving_nodes.size()]
		)
		_assert(bool(b_lb.call("has_weapon_rack")), "LevelBuilder spawned physical 5-weapon rack on ch00_thao_truong")

		# Moving targets oscillate along X over frames
		await _wait_frames(18)
		var moved_ok: bool = (moving_nodes.size() == 2)
		for mi in range(moving_nodes.size()):
			var dx: float = absf(moving_nodes[mi].position.x - moving_init_x[mi])
			if dx <= 0.01:
				moved_ok = false
		_assert(moved_ok, "Both moving firing-range targets (25m & 45m) patrol dynamically along X")

		# MissionDirector does NOT count range targets as enemies
		if is_instance_valid(b_md):
			var alive_en: int = b_md.get_alive_enemy_count()
			_assert(alive_en <= 5, "MissionDirector.get_alive_enemy_count() excludes the 6 range targets (alive=%d <= 5)" % alive_en)

		# BattleLevel.get_range_weapon_bar() visible & swaps all 5 weapons live with full ammo
		var rbar: Control = battle.call("get_range_weapon_bar") as Control
		_assert(is_instance_valid(rbar) and rbar.visible, "BattleLevel.get_range_weapon_bar() is visible on ch00_thao_truong")
		if is_instance_valid(rbar) and is_instance_valid(b_player):
			var b_ws: WeaponSystem = b_player.get_weapon_system()
			var rbtns: Dictionary = rbar.call("get_weapon_buttons") as Dictionary
			_assert(rbtns.size() == 5, "RangeWeaponBar exposes all 5 weapon swap buttons (got %d)" % rbtns.size())

			_range_swap_events.clear()
			var swap_order: Array[String] = [
				GameConstants.WEAPON_RPD,
				GameConstants.WEAPON_B41,
				GameConstants.WEAPON_M79,
				GameConstants.WEAPON_K54,
				GameConstants.WEAPON_AKM,
			]
			var swaps_ok: int = 0
			for sw_wid in swap_order:
				var sw_btn: Button = rbtns.get(sw_wid, null) as Button
				if not is_instance_valid(sw_btn):
					continue
				sw_btn.emit_signal("pressed")
				await _wait_frames(2)
				var ammo_st: Dictionary = b_ws.get_ammo_state()
				var exp_w: Dictionary = cat.call("get_weapon", sw_wid) as Dictionary
				var exp_mag: int = int(exp_w.get("mag_size", 1))
				var exp_res: int = int(exp_w.get("reserve_max", 0))
				if (
					b_ws.get_current_weapon_id() == sw_wid
					and int(ammo_st.get("mag", -1)) == exp_mag
					and int(ammo_st.get("reserve", -1)) == exp_res
					and _range_swap_events.has(sw_wid)
				):
					swaps_ok += 1
			_assert(swaps_ok == 5, "RangeWeaponBar emits range_weapon_swap_requested & equips all 5 weapons with full ammo (%d/5)" % swaps_ok)

			# QA-V38-01 Regression: Canonical 3-Slot Mapping (slot0=primary, slot1=secondary, slot2=k54)
			var slots_after: Array = b_ws.weapon_slots
			var slot0_ok: bool = slots_after.size() == 3 and (slots_after[0] == GameConstants.WEAPON_AKM or slots_after[0] == GameConstants.WEAPON_RPD)
			var slot1_ok: bool = slots_after.size() == 3 and (slots_after[1] == GameConstants.WEAPON_B41 or slots_after[1] == GameConstants.WEAPON_M79)
			var slot2_ok: bool = slots_after.size() == 3 and slots_after[2] == GameConstants.WEAPON_K54
			_assert(
				slot0_ok and slot1_ok and slot2_ok,
				"QA-V38-01: Canonical 3-slot mapping preserved after 5-weapon range swaps (slots=%s)" % str(slots_after)
			)

			var exp_s0: String = str(slots_after[0]) if slots_after.size() >= 1 else ""
			var exp_s1: String = str(slots_after[1]) if slots_after.size() >= 2 else ""
			var exp_s2: String = str(slots_after[2]) if slots_after.size() >= 3 else ""
			b_ws.equip_slot(0)
			await _wait_frames(1)
			var cur_s0: String = b_ws.get_current_weapon_id()
			b_ws.equip_slot(1)
			await _wait_frames(1)
			var cur_s1: String = b_ws.get_current_weapon_id()
			b_ws.equip_slot(2)
			await _wait_frames(1)
			var cur_s2: String = b_ws.get_current_weapon_id()
			_assert(
				cur_s0 == exp_s0 and cur_s1 == exp_s1 and cur_s2 == exp_s2 and cur_s0 != cur_s1 and cur_s1 != cur_s2 and cur_s0 != cur_s2,
				"QA-V38-01: equip_slot(0->1->2) actively equips 3 distinct canonical weapons (%s -> %s -> %s)" % [cur_s0, cur_s1, cur_s2]
			)
			# Equip slot 0 back to AKM before ADS teardown test
			b_ws.equip_slot(0)
			await _wait_frames(2)

			# QA-V38-02 Regression: Toggle ADS Teardown on Range Swap (zero 1-frame snap-back)
			b_player.clear_simulated_input()
			eb.emit_signal("touch_ads_toggled")
			await _wait_physics(14)
			var ads_engaged_before: bool = b_player.is_ads and b_ws.get_ads_weight() > 0.30
			_assert(ads_engaged_before, "QA-V38-02 setup: Toggle ADS engaged cleanly before range swap (is_ads=%s, weight=%.2f)" % [str(b_player.is_ads), b_ws.get_ads_weight()])

			var rpd_btn: Button = rbtns.get(GameConstants.WEAPON_RPD, null) as Button
			if is_instance_valid(rpd_btn):
				rpd_btn.emit_signal("pressed")
			var snapped_back: bool = false
			for _af in range(6):
				await physics_frame
				if b_player.is_ads or b_ws.get_ads_weight() >= 0.05:
					snapped_back = true
			_assert(
				(not snapped_back) and (not b_player.is_ads) and b_ws.get_ads_weight() < 0.05,
				"QA-V38-02: Range weapon swap cleanly drops Toggle ADS with 0 snap-back over 6 frames (is_ads=%s, weight=%.3f)" % [str(b_player.is_ads), b_ws.get_ads_weight()]
			)

			# QA-V38-02 Regression: Combat State Guard (rejects swap while is_downed or BANDAGING)
			var wid_before_guard: String = b_ws.get_current_weapon_id()
			var orig_downed: bool = b_player.is_downed
			var orig_stance: int = b_player.stance

			b_player.is_downed = true
			var swap_downed_ok: bool = b_ws.swap_active_weapon_direct(GameConstants.WEAPON_AKM)
			var wid_after_downed: String = b_ws.get_current_weapon_id()
			b_player.is_downed = orig_downed
			_assert(
				(not swap_downed_ok) and wid_after_downed == wid_before_guard,
				"QA-V38-02: swap_active_weapon_direct rejected cleanly while player is_downed=true (ret=%s, active=%s)" % [str(swap_downed_ok), wid_after_downed]
			)

			b_player.stance = GameConstants.Stance.BANDAGING
			var swap_bandage_ok: bool = b_ws.swap_active_weapon_direct(GameConstants.WEAPON_K54)
			var wid_after_bandage: String = b_ws.get_current_weapon_id()
			b_player.stance = orig_stance
			_assert(
				(not swap_bandage_ok) and wid_after_bandage == wid_before_guard,
				"QA-V38-02: swap_active_weapon_direct rejected cleanly while player stance==BANDAGING (ret=%s, active=%s)" % [str(swap_bandage_ok), wid_after_bandage]
			)

			# Confirm normal range swap works cleanly once restored
			var akm_btn_restore: Button = rbtns.get(GameConstants.WEAPON_AKM, null) as Button
			if is_instance_valid(akm_btn_restore):
				akm_btn_restore.emit_signal("pressed")
				await _wait_frames(2)
			_assert(b_ws.get_current_weapon_id() == GameConstants.WEAPON_AKM, "QA-V38-02: Range weapon swap resumes normally after combat state restore")

		# Hit static range target (torso & head) + moving target -> telemetry & infinite auto-heal
		if is_instance_valid(tgt_15m) and is_instance_valid(b_player):
			var dmg_15: DamageableComponent = tgt_15m.get_node_or_null("DamageableComponent") as DamageableComponent
			_assert(dmg_15 != null, "Static 15m range target has DamageableComponent")
			if dmg_15 != null:
				_range_hit_events.clear()
				dmg_15.apply_damage(
					42.0,
					GameConstants.DamageType.BALLISTIC,
					GameConstants.HitZone.TORSO,
					tgt_15m.global_position + Vector3(0.0, 0.9, 0.0),
					b_player.global_position,
					"QUAN-31",
					"AKM 7.62mm"
				)
				await _wait_frames(1)
				var hit_torso_ok: bool = (
					_range_hit_events.size() == 1
					and str(_range_hit_events[0].get("target_id", "")) == "tgt_15m"
					and is_equal_approx(float(_range_hit_events[0].get("distance_m", 0.0)), 15.0)
					and not bool(_range_hit_events[0].get("is_headshot", true))
					and not bool(_range_hit_events[0].get("is_moving", true))
				)
				var hud_txt_torso: String = str(b_hud.call("get_last_range_hit_text")) if is_instance_valid(b_hud) else ""
				_assert(
					hit_torso_ok and hud_txt_torso.find("15M") >= 0 and hud_txt_torso.find("THÂN") >= 0,
					"Torso hit emits range_target_hit(15m, headshot=false) & updates HUD ('%s')" % hud_txt_torso
				)
				_assert(
					is_equal_approx(dmg_15.current_hp, dmg_15.max_hp) and not dmg_15.is_dead,
					"Static range target auto-heals to full HP after torso hit (hp=%.0f/%.0f)" % [dmg_15.current_hp, dmg_15.max_hp]
				)

				# Headshot on same target (infinitely reusable!)
				_range_hit_events.clear()
				dmg_15.apply_damage(
					42.0,
					GameConstants.DamageType.BALLISTIC,
					GameConstants.HitZone.HEAD,
					tgt_15m.global_position + Vector3(0.0, 1.6, 0.0),
					b_player.global_position,
					"QUAN-31",
					"AKM 7.62mm"
				)
				await _wait_frames(1)
				var hit_head_ok: bool = (
					_range_hit_events.size() == 1
					and bool(_range_hit_events[0].get("is_headshot", false))
					and float(_range_hit_events[0].get("damage", 0.0)) > 80.0
				)
				var hud_txt_head: String = str(b_hud.call("get_last_range_hit_text")) if is_instance_valid(b_hud) else ""
				_assert(
					hit_head_ok and hud_txt_head.find("ĐẦU") >= 0 and is_equal_approx(dmg_15.current_hp, dmg_15.max_hp),
					"Headshot hit emits amplified damage, updates HUD ('%s') & target stays infinitely reusable" % hud_txt_head
				)

		if is_instance_valid(tgt_move_25m) and is_instance_valid(b_player):
			var dmg_mv: DamageableComponent = tgt_move_25m.get_node_or_null("DamageableComponent") as DamageableComponent
			if dmg_mv != null:
				_range_hit_events.clear()
				dmg_mv.apply_damage(
					40.0,
					GameConstants.DamageType.BALLISTIC,
					GameConstants.HitZone.TORSO,
					tgt_move_25m.global_position + Vector3(0.0, 0.9, 0.0),
					b_player.global_position,
					"QUAN-31",
					"RPD 7.62mm"
				)
				await _wait_frames(1)
				var hud_txt_mv: String = str(b_hud.call("get_last_range_hit_text")) if is_instance_valid(b_hud) else ""
				_assert(
					_range_hit_events.size() == 1 and bool(_range_hit_events[0].get("is_moving", false)) and hud_txt_mv.find("BIA DI ĐỘNG") >= 0,
					"Moving target hit flags is_moving=true & updates HUD ('%s')" % hud_txt_mv
				)

	# Live Vulkan Draw Calls check (only meaningful in non-headless Vulkan mode)
	if not is_headless:
		await _wait_frames(4)
		var dc: int = _sample_live_draw_calls()
		_assert(dc > 0 and dc < MAX_LIVE_DRAW_CALLS, "[ch00_thao_truong] Live Vulkan Draw Calls = %d (< %d budget)" % [dc, MAX_LIVE_DRAW_CALLS])

	# ==========================================================================
	# SUITE 5: ZERO ORPHAN & MEMORY LEAK CLEANUP
	# ==========================================================================
	print("[5/5] Suite 5: Return to Menu & Zero Orphan Leak Verification...")
	if is_instance_valid(main_node) and main_node.has_method("return_to_menu"):
		main_node.call("return_to_menu")
		await _wait_frames(4)
		_assert(main_node.call("get_active_battle") == null, "Main.return_to_menu() tore down ch00_thao_truong cleanly")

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

	if is_instance_valid(eb):
		if eb.has_signal("weapon_inspect_started") and eb.is_connected("weapon_inspect_started", _on_weapon_inspect_started):
			eb.disconnect("weapon_inspect_started", _on_weapon_inspect_started)
		if eb.has_signal("range_weapon_swap_requested") and eb.is_connected("range_weapon_swap_requested", _on_range_weapon_swap_requested):
			eb.disconnect("range_weapon_swap_requested", _on_range_weapon_swap_requested)
		if eb.has_signal("range_target_hit") and eb.is_connected("range_target_hit", _on_range_target_hit):
			eb.disconnect("range_target_hit", _on_range_target_hit)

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

	if is_instance_valid(dlc) and dlc.has_method("_cancel_in_flight_without_deleting"):
		dlc.call("_cancel_in_flight_without_deleting")

	_restore_campaign_state(cs, orig_cs_snap)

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
	print("=== QA GATE 10 SUMMARY: passed=%d failed=%d ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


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


func _find_live_enemy(scope: Node) -> EnemyAIController:
	if not is_instance_valid(scope):
		return null
	if scope is EnemyAIController and (scope as EnemyAIController).is_alive():
		return scope as EnemyAIController
	for child in scope.get_children():
		var found: EnemyAIController = _find_live_enemy(child)
		if found != null:
			return found
	return null


func _collect_ui_texts(node: Node, out: Array[String]) -> void:
	if not is_instance_valid(node):
		return
	if node is Label:
		out.append((node as Label).text)
	elif node is Button:
		out.append((node as Button).text)
	elif node is RichTextLabel:
		out.append((node as RichTextLabel).text)
	for child in node.get_children():
		_collect_ui_texts(child, out)


func _sample_live_draw_calls() -> int:
	var dc: int = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	if dc <= 0:
		dc = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	return dc


func _snapshot_campaign_state(cs: Node) -> Dictionary:
	if cs == null:
		return {}
	var keys: Array[String] = [
		"look_sensitivity",
		"ads_sensitivity_scale",
		"firing_sensitivity_scale",
		"aim_assist_strength",
		"gyro_mode",
		"gyro_sensitivity",
		"target_fps",
		"master_volume",
		"sfx_volume",
		"music_volume",
		"invert_y",
		"show_touch_controls",
		"graphics_quality",
		"camera_fov",
		"brightness",
		"show_fps_counter",
		"difficulty",
		"ads_hold_mode",
		"show_left_fire_button",
		"show_manual_lean_buttons",
		"lean_hold_mode",
		"hud_preset_name",
	]
	var snap: Dictionary = {}
	for k in keys:
		if k in cs:
			snap[k] = cs.get(k)
	if "hud_layout" in cs and cs.get("hud_layout") is Dictionary:
		snap["hud_layout"] = (cs.get("hud_layout") as Dictionary).duplicate(true)
	return snap


func _restore_campaign_state(cs: Node, snap: Dictionary) -> void:
	if cs == null or snap.is_empty():
		return
	for k_v in snap.keys():
		var k: String = str(k_v)
		if k in cs:
			if k == "hud_layout" and snap[k] is Dictionary:
				cs.set(k, (snap[k] as Dictionary).duplicate(true))
			else:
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
	f.close()
	return true
