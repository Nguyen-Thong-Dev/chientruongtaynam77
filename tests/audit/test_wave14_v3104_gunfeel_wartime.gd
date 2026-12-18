extends SceneTree

# Official QA Gate 14 Master Suite -- V3.10.4 ADS-Gated Fire, Heavier Grounded Sprint,
# Pure Visual-Kinesthetic Gunfeel (0 Haptics), Visceral Enemy Stopping Power,
# Directional Blood/Ground-Pool VFX, Silent UI Clicks, Quieter Footsteps,
# Visceral Hit Audio, Minimal 4-Tick HUD & 3D Filmic Wartime Color Grading.
#
# Runs cleanly in BOTH Headless (--headless --audio-driver Dummy) and Live Forward Mobile Vulkan.
# Snapshots/restores CampaignState save & runtime preferences, verifies Live Vulkan Draw Calls < 350,
# 0 orphan leaks (delta == 0), and always exits cleanly via quit(code).

const SAVE_PATH: String = "user://cttn77_campaign_save.json"
const MAIN_SCENE_PATH: String = "res://scenes/Main.tscn"
const MAX_LIVE_DRAW_CALLS: int = 350
const WATCHDOG_TIMEOUT_SEC: float = 120.0

const ALL_SIX_CHAPTERS: Array[String] = [
	"ch00_thao_truong",
	"ch01_xa_mat_1977",
	"ch02_lo_go_1977",
	"ch03_ba_chuc_1978",
	"ch04_ben_soi_1978",
	"ch05_phnom_penh_1979",
]

const DAYLIGHT_CHAPTERS: Array[String] = [
	"ch00_thao_truong",
	"ch02_lo_go_1977",
	"ch05_phnom_penh_1979",
]

var _passed: int = 0
var _failed: int = 0
var _finished: bool = false


func _init() -> void:
	create_timer(WATCHDOG_TIMEOUT_SEC, true, false, true).timeout.connect(_on_watchdog_timeout)
	call_deferred("_run")


func _on_watchdog_timeout() -> void:
	if _finished:
		return
	_finished = true
	paused = false
	printerr("[TIMEOUT] test_wave14_v3104_gunfeel_wartime exceeded %.0fs watchdog!" % WATCHDOG_TIMEOUT_SEC)
	quit(124)


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] " + msg)
	else:
		_failed += 1
		printerr("  [FAIL] " + msg)


func _wait_frames(n: int = 2) -> void:
	for _i in range(n):
		await physics_frame
		await process_frame


func _wait_wall_msec(ms: int) -> void:
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < ms:
		await process_frame


func _wait_sim_seconds(seconds: float) -> void:
	var target_steps: int = maxi(2, int(ceil(seconds * 60.0)))
	var t0_ms: int = Time.get_ticks_msec()
	var min_ms: int = int(seconds * 1000.0)
	for _i in range(target_steps):
		await physics_frame
		await process_frame
	while Time.get_ticks_msec() - t0_ms < min_ms:
		await process_frame


func _run() -> void:
	var is_headless: bool = (DisplayServer.get_name() == "headless")
	print("=== QA GATE 14: V3.10.4 ADS-GATED FIRE, GUNFEEL, STOPPING POWER, BLOOD VFX, SILENT UI & WARTIME LUT (headless=%s) ===" % str(is_headless))

	await _wait_frames(3)

	var eb: Node = root.get_node_or_null("EventBus")
	var cat: Node = root.get_node_or_null("DataCatalog")
	var cs: Node = root.get_node_or_null("CampaignState")
	var dlc: Node = root.get_node_or_null("DLCManager")
	var audio: Node = root.get_node_or_null("AudioManager")

	_assert(eb != null, "EventBus autoload active")
	_assert(cat != null, "DataCatalog autoload active")
	_assert(cs != null, "CampaignState autoload active")
	_assert(audio != null, "AudioManager autoload active")

	# Backup persistent user save & runtime preferences
	var had_orig_save: bool = FileAccess.file_exists(SAVE_PATH)
	var orig_save_bytes: PackedByteArray = _read_file_bytes(SAVE_PATH) if had_orig_save else PackedByteArray()
	var orig_cs_snap: Dictionary = _snapshot_campaign_state(cs)
	var orig_mouse_mode: Input.MouseMode = Input.mouse_mode if not is_headless else Input.MOUSE_MODE_VISIBLE
	var orig_auto_refresh: bool = bool(dlc.get("_auto_refresh_enabled")) if (dlc != null and "_auto_refresh_enabled" in dlc) else true

	if dlc != null and dlc.has_method("set_auto_refresh_enabled"):
		dlc.call("set_auto_refresh_enabled", false)
	if cat != null and cat.has_method("reload_all"):
		cat.call("reload_all")

	if cs != null:
		if "master_volume" in cs:
			cs.set("master_volume", 0.85)
		if "sfx_volume" in cs:
			cs.set("sfx_volume", 0.90)
		if "auto_ads_on_fire" in cs:
			cs.set("auto_ads_on_fire", true)
		if "camera_fov" in cs:
			cs.set("camera_fov", GameConstants.BASE_FOV)
	if audio != null and audio.has_method("apply_volume_settings"):
		audio.call("apply_volume_settings")

	await _wait_frames(2)
	var orphan_baseline: int = Node.get_orphan_node_ids().size()
	var temp_nodes: Array[Node] = []
	var main_node: Node = null

	if eb == null or cat == null or cs == null or audio == null:
		await _finish_and_quit(cs, dlc, audio, main_node, temp_nodes, had_orig_save, orig_save_bytes, orig_cs_snap, orig_mouse_mode, orig_auto_refresh, orphan_baseline)
		return

	# ==========================================================================
	# SUITE 1 -- FROZEN V3.10.4 CONTRACTS, ADS-GATED FIRE & QUICK-TAP BUFFER
	# ==========================================================================
	print("[1/5] Suite 1: Frozen v3.10.4 Contracts, ADS-Gated Fire & Quick-Tap Buffer...")

	_assert(
		absf(GameConstants.ADS_FIRE_READY_THRESHOLD - 0.92) < 0.0001
		and absf(GameConstants.ADS_TAP_HOLD_SEC - 0.14) < 0.0001
		and absf(GameConstants.SPRINT_SPEED_M_S - 4.5) < 0.0001
		and absf(GameConstants.SPRINT_FOV_BOOST_DEG - 4.5) < 0.0001
		and absf(GameConstants.FOOTSTEP_SPRINT_GAIN_DB - (-11.7)) < 0.001
		and absf(GameConstants.FOOTSTEP_WALK_GAIN_DB - (-14.7)) < 0.001
		and not GameConstants.UI_BUTTON_CLICK_AUDIO_ENABLED
		and GameConstants.WARTIME_LUT_SIZE == 16,
		"All 8 GameConstants v3.10.4 frozen contracts match exact specification"
	)

	# Build isolated test arena for Suites 1, 2, 3 & 4
	var arena: Node3D = Node3D.new()
	arena.name = "QA14GunfeelArena"
	root.add_child(arena)
	temp_nodes.append(arena)

	var floor_body: StaticBody3D = StaticBody3D.new()
	floor_body.collision_layer = GameConstants.LAYER_WORLD_STATIC
	var floor_col: CollisionShape3D = CollisionShape3D.new()
	var floor_box: BoxShape3D = BoxShape3D.new()
	floor_box.size = Vector3(140.0, 1.0, 140.0)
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

	await _wait_frames(3)
	var ws: WeaponSystem = player.get_weapon_system()
	_assert(ws != null, "PlayerController instantiated WeaponSystem for Suites 1 & 2")

	if ws != null:
		ws.set_ballistics_ref(ballistics)
		ws.configure_loadout(GameConstants.WEAPON_AKM, GameConstants.WEAPON_B41)
		cs.set("auto_ads_on_fire", true)
		player.set_simulated_input(Vector2.ZERO, false, false, false, false)
		await _wait_until_weapon_ready(ws, 1.2)
		await _wait_until_hipfire(ws, 0.8)

		# 1a. ADS-Gated Fire: pressing Fire while ads_weight < 0.92 MUST NOT discharge bullet
		_set_weapon_ammo(ws, GameConstants.WEAPON_AKM, 30, 180)
		player.set_simulated_input(Vector2.ZERO, false, false, true, false)
		await _wait_frames(2)
		var early_weight: float = ws.get_ads_weight()
		var early_ready: bool = ws.is_ads_fire_ready()
		var early_mag: int = int(ws.get_ammo_state().get("mag", -1))
		_assert(
			early_weight < GameConstants.ADS_FIRE_READY_THRESHOLD and not early_ready and early_mag == 30,
			"ADS-Gated Fire blocks premature discharge while sights raise (weight=%.2f < 0.92, ready=%s, mag=%d)" % [early_weight, str(early_ready), early_mag]
		)

		# Keep Fire held until ads_weight >= 0.92 -> round discharges cleanly
		var fired_after_ads: bool = false
		var aligned_weight: float = 0.0
		for _s in range(45):
			await physics_frame
			await process_frame
			aligned_weight = ws.get_ads_weight()
			if int(ws.get_ammo_state().get("mag", 30)) < 30:
				fired_after_ads = true
				break
		_assert(
			fired_after_ads and ws.is_ads_fire_ready() and aligned_weight >= GameConstants.ADS_FIRE_READY_THRESHOLD - 0.01,
			"Round discharges cleanly once iron sights align (weight=%.2f, ready=%s, mag=%d)" % [
				aligned_weight,
				str(ws.is_ads_fire_ready()),
				int(ws.get_ammo_state().get("mag", -1)),
			]
		)
		player.set_simulated_input(Vector2.ZERO, false, false, false, false)
		await _wait_until_hipfire(ws, 0.8)

		# 1b. Quick-Tap Buffer: brief 2-frame tap before 0.92 buffers 1 shot -> rises -> fires 1 -> holds 0.14s -> lowers
		_set_weapon_ammo(ws, GameConstants.WEAPON_AKM, 30, 180)
		player.set_simulated_input(Vector2.ZERO, false, false, true, false)
		await _wait_frames(2)
		player.set_simulated_input(Vector2.ZERO, false, false, false, false)
		var tap_armed: bool = ws.has_buffered_ads_tap_shot()
		var tap_mag_before: int = int(ws.get_ammo_state().get("mag", -1))
		var tap_ads_raising: bool = player.is_ads
		_assert(
			tap_armed and tap_mag_before == 30 and tap_ads_raising,
			"Quick Fire tap before 0.92 arms 1-shot buffer & continues raising sights (buffered=%s, mag=%d, is_ads=%s)" % [
				str(tap_armed),
				tap_mag_before,
				str(tap_ads_raising),
			]
		)

		var tap_discharged: bool = false
		var saw_hold_after_shot: bool = false
		for _t in range(45):
			await physics_frame
			await process_frame
			if int(ws.get_ammo_state().get("mag", 30)) < 30:
				tap_discharged = true
				saw_hold_after_shot = ws.is_ads_tap_hold_active() and player.is_ads
				break
		var mag_after_tap_shot: int = int(ws.get_ammo_state().get("mag", -1))
		_assert(
			tap_discharged and mag_after_tap_shot == 29 and not ws.has_buffered_ads_tap_shot() and saw_hold_after_shot,
			"Quick-tap buffer fires exactly 1 round at >=0.92 & enters 0.14s sight hold (mag=%d, hold=%s)" % [mag_after_tap_shot, str(saw_hold_after_shot)]
		)

		await _wait_sim_seconds(0.55)
		var mag_after_lower: int = int(ws.get_ammo_state().get("mag", -1))
		_assert(
			mag_after_lower == 29 and not ws.is_ads_tap_hold_active() and not player.is_ads and ws.get_ads_weight() < 0.1,
			"Post-tap sight hold expires cleanly back to hipfire with 0 extra shots (mag=%d, is_ads=%s, weight=%.3f)" % [
				mag_after_lower,
				str(player.is_ads),
				ws.get_ads_weight(),
			]
		)

		# 1c. Cancelling buffered tap shot on reload, weapon swap & explicit sprint
		_set_weapon_ammo(ws, GameConstants.WEAPON_AKM, 25, 180)
		player.set_simulated_input(Vector2.ZERO, false, false, true, false)
		await _wait_frames(2)
		player.set_simulated_input(Vector2.ZERO, false, false, false, false)
		var armed_reload: bool = ws.has_buffered_ads_tap_shot()
		ws.start_reload()
		var cleared_on_reload: bool = armed_reload and (not ws.has_buffered_ads_tap_shot()) and ws.is_reloading
		ws.equip_slot(1)
		await _wait_frames(2)
		ws.equip_slot(0)
		await _wait_until_weapon_ready(ws, 1.2)
		await _wait_until_hipfire(ws, 0.8)

		player.set_simulated_input(Vector2.ZERO, false, false, true, false)
		await _wait_frames(2)
		player.set_simulated_input(Vector2.ZERO, false, false, false, false)
		var armed_swap: bool = ws.has_buffered_ads_tap_shot()
		ws.equip_slot(1)
		var cleared_on_swap: bool = armed_swap and (not ws.has_buffered_ads_tap_shot())
		ws.equip_slot(0)
		await _wait_until_weapon_ready(ws, 1.2)
		await _wait_until_hipfire(ws, 0.8)

		player.set_simulated_input(Vector2.ZERO, false, false, true, false)
		await _wait_frames(2)
		player.set_simulated_input(Vector2.ZERO, false, false, false, false)
		var armed_sprint: bool = ws.has_buffered_ads_tap_shot()
		player.set_simulated_input(Vector2(0.0, -1.0), true, false, false, false)
		await _wait_frames(2)
		var cleared_on_sprint: bool = armed_sprint and (not ws.has_buffered_ads_tap_shot())
		player.set_simulated_input(Vector2.ZERO, false, false, false, false)
		await _wait_until_hipfire(ws, 0.8)

		_assert(
			cleared_on_reload and cleared_on_swap and cleared_on_sprint,
			"Buffered ADS tap shot cancels cleanly on reload (%s), weapon swap (%s) & explicit sprint (%s)" % [
				str(cleared_on_reload),
				str(cleared_on_swap),
				str(cleared_on_sprint),
			]
		)

		# 1d. Manual Mode (auto_ads_on_fire = false): hipfire discharges immediately (<= 2 frames) without ADS wait
		# Wait for sprint-to-fire recovery lockout (0.24s) from 1c's explicit sprint cancel to clear first
		await _wait_sim_seconds(0.30)
		cs.set("auto_ads_on_fire", false)
		_set_weapon_ammo(ws, GameConstants.WEAPON_AKM, 30, 180)
		await _wait_frames(2)
		player.set_simulated_input(Vector2.ZERO, false, false, true, false)
		await _wait_frames(2)
		var manual_ready: bool = ws.is_ads_fire_ready()
		var manual_mag: int = int(ws.get_ammo_state().get("mag", -1))
		var manual_no_ads: bool = not player.is_ads
		player.set_simulated_input(Vector2.ZERO, false, false, false, false)
		_assert(
			manual_ready and manual_mag < 30 and manual_no_ads,
			"Manual mode (auto_ads_on_fire=false) discharges hipfire immediately in <=2 frames (ready=%s, mag=%d, is_ads=%s)" % [
				str(manual_ready),
				manual_mag,
				str(player.is_ads),
			]
		)
		cs.set("auto_ads_on_fire", true)

	# ==========================================================================
	# SUITE 2 -- HEAVIER SPRINT (4.5 m/s, +4.5 DEG FOV) & AAA GUNFEEL (0 HAPTICS)
	# ==========================================================================
	print("[2/5] Suite 2: Heavier Grounded Sprint (4.5 m/s, +4.5 deg FOV) & Pure Visual-Kinesthetic Gunfeel (0 Haptics)...")

	_assert(
		absf(PlayerController.SPRINT_SPEED - 4.5) < 0.001 and absf(PlayerController.WALK_SPEED - 3.1) < 0.001,
		"PlayerController grounded speeds exact (SPRINT_SPEED=%.2f m/s, WALK_SPEED=%.2f m/s)" % [PlayerController.SPRINT_SPEED, PlayerController.WALK_SPEED]
	)

	var cam: Camera3D = player.get_camera()
	player.position = Vector3(0.0, 0.2, 0.0)
	player.set_simulated_input(Vector2.ZERO, false, false, false, false)
	await _wait_sim_seconds(0.35)
	var base_fov: float = cam.fov if cam != null else 75.0

	player.set_simulated_input(Vector2(0.0, -1.0), true, false, false, false)
	await _wait_sim_seconds(0.65)
	var measured_sprint_spd: float = Vector2(player.velocity.x, player.velocity.z).length()
	var sprint_fov_delta: float = (cam.fov - base_fov) if cam != null else 0.0
	_assert(
		measured_sprint_spd >= 4.15 and measured_sprint_spd <= 4.65
		and sprint_fov_delta >= 3.6 and sprint_fov_delta <= 5.2,
		"Heavier grounded sprint velocity & FOV boost exact (spd=%.2f m/s, fov_delta=+%.2f deg vs +4.50 deg)" % [measured_sprint_spd, sprint_fov_delta]
	)
	player.set_simulated_input(Vector2.ZERO, false, false, false, false)
	player.position = Vector3(0.0, 0.2, 0.0)
	await _wait_sim_seconds(0.40)

	# Per-caliber gunfeel (AKM, RPD, B41): transient FOV punch < -0.5, micro-trauma > 0.1, clean recovery + barrel heat
	if ws != null:
		cs.set("auto_ads_on_fire", false)
		var gunfeel_weapons: Array[Array] = [
			[GameConstants.WEAPON_AKM, GameConstants.WEAPON_B41, 0, "AKM"],
			[GameConstants.WEAPON_RPD, GameConstants.WEAPON_B41, 0, "RPD"],
			[GameConstants.WEAPON_AKM, GameConstants.WEAPON_B41, 1, "B41"],
		]
		var gunfeel_ok: int = 0
		for gw in gunfeel_weapons:
			ws.configure_loadout(str(gw[0]), str(gw[1]))
			ws.equip_slot(int(gw[2]))
			await _wait_until_weapon_ready(ws, 1.4)
			player.reset_recoil_offset()
			player.set_simulated_input(Vector2.ZERO, false, false, true, false)
			var min_fov_punch: float = 0.0
			var max_trauma: float = 0.0
			for _gf in range(6):
				await physics_frame
				await process_frame
				min_fov_punch = minf(min_fov_punch, player.get_fire_fov_punch_deg())
				max_trauma = maxf(max_trauma, player.get_fire_shake_trauma())
			player.set_simulated_input(Vector2.ZERO, false, false, false, false)
			await _wait_sim_seconds(0.45)
			var rec_fov: float = absf(player.get_fire_fov_punch_deg())
			var rec_trauma: float = player.get_fire_shake_trauma()
			if min_fov_punch < -0.5 and max_trauma > 0.1 and rec_fov < 0.08 and rec_trauma < 0.02:
				gunfeel_ok += 1
			print("    [GUNFEEL %s] peak_fov=%.2f deg, peak_trauma=%.2f, rec_fov=%.3f, rec_trauma=%.3f" % [
				str(gw[3]),
				min_fov_punch,
				max_trauma,
				rec_fov,
				rec_trauma,
			])
		_assert(gunfeel_ok == 3, "All 3 calibers (AKM/RPD/B41) produce transient FOV punch & camera micro-trauma with clean recovery (%d/3)" % gunfeel_ok)

		# Sustained burst barrel heat accumulation & idle cooldown
		ws.configure_loadout(GameConstants.WEAPON_AKM, GameConstants.WEAPON_B41)
		ws.equip_slot(0)
		await _wait_until_weapon_ready(ws, 1.2)
		_set_weapon_ammo(ws, GameConstants.WEAPON_AKM, 30, 180)
		player.set_simulated_input(Vector2.ZERO, false, false, true, false)
		await _wait_sim_seconds(0.50)
		player.set_simulated_input(Vector2.ZERO, false, false, false, false)
		var peak_heat: float = ws.get_barrel_heat()
		await _wait_sim_seconds(0.60)
		var cooled_heat: float = ws.get_barrel_heat()
		_assert(
			peak_heat > 0.05 and cooled_heat < peak_heat,
			"WeaponSystem barrel heat builds during sustained burst & cools when idle (peak=%.3f -> cooled=%.3f)" % [peak_heat, cooled_heat]
		)
		cs.set("auto_ads_on_fire", true)

	# Static Source Guard: STRICTLY ZERO Input.vibrate_handheld occurrences across gameplay scripts
	var haptic_files: Array[String] = [
		"res://gameplay/PlayerController.gd",
		"res://gameplay/WeaponSystem.gd",
		"res://gameplay/FPViewmodelAnimator.gd",
	]
	var haptic_hits: Array[String] = []
	for hf in haptic_files:
		if _read_text_file(hf).contains("vibrate_handheld"):
			haptic_hits.append(hf)
	_assert(
		haptic_hits.is_empty(),
		"Zero phone haptic vibration (vibrate_handheld) across PlayerController, WeaponSystem & FPViewmodelAnimator (hits=%s)" % str(haptic_hits)
	)

	# ==========================================================================
	# SUITE 3 -- VISCERAL ENEMY STOPPING POWER, STAGGER & MOMENTUM COLLAPSE
	# ==========================================================================
	print("[3/5] Suite 3: Visceral Enemy Stopping Power, Directional Stagger & Momentum Collapse...")

	var enemy: EnemyAIController = EnemyAIController.new()
	enemy.name = "QA14StoppingPowerEnemy"
	enemy.position = Vector3(0.0, 0.2, -12.0)
	arena.add_child(enemy)
	enemy.configure_enemy("qa14_en_01", "kr_rifleman", ballistics, Vector3(0.0, 0.2, -12.0))
	await _wait_frames(4)

	var pos_before_hit: Vector3 = enemy.global_position
	var shot_dir: Vector3 = Vector3(0.0, 0.0, -1.0)
	enemy.apply_bullet_stopping_impulse(shot_dir, 1.0, false, false)
	var stag_peak: float = enemy.get_hit_stagger_ratio()
	var aim_disrupt_cd: float = float(enemy.get("_fire_cooldown"))
	await _wait_sim_seconds(0.22)
	var hit_disp_along_shot: float = (enemy.global_position - pos_before_hit).dot(shot_dir)
	_assert(
		stag_peak > 0.8 and aim_disrupt_cd >= 0.25 and hit_disp_along_shot > 0.08,
		"Non-fatal stopping impulse triggers stagger, aim disruption & knockback along shot vector (stagger=%.2f, cd=%.2fs, disp=%.3fm)" % [
			stag_peak,
			aim_disrupt_cd,
			hit_disp_along_shot,
		]
	)

	await _wait_sim_seconds(0.45)
	var stag_recovered: float = enemy.get_hit_stagger_ratio()
	_assert(stag_recovered < 0.15, "Enemy hit stagger recovers smoothly back toward 0.0 (after=%.3f)" % stag_recovered)

	# Fatal headshot stopping impulse & momentum collapse
	var pos_pre_kill: Vector3 = enemy.global_position
	enemy.apply_bullet_stopping_impulse(shot_dir, 1.2, true, true)
	var death_kb_vel: Vector3 = enemy.get_death_knockback_velocity()
	var en_dmg: DamageableComponent = enemy.get("damageable") as DamageableComponent
	if is_instance_valid(en_dmg):
		en_dmg.apply_damage(
			500.0,
			GameConstants.DamageType.BALLISTIC,
			GameConstants.HitZone.HEAD,
			pos_pre_kill + Vector3(0.0, 1.5, 0.0),
			pos_pre_kill + Vector3(0.0, 1.5, 4.0),
			"QUAN-31",
			"AKM 7.62mm"
		)
	await _wait_sim_seconds(0.28)
	var kill_disp: float = (enemy.global_position - pos_pre_kill).dot(shot_dir)
	var pos_finite: bool = is_finite(enemy.global_position.x) and is_finite(enemy.global_position.y) and is_finite(enemy.global_position.z)
	_assert(
		death_kb_vel.length() > 1.5 and kill_disp > 0.15 and pos_finite and enemy.is_dead,
		"Fatal headshot impulse drives momentum corpse collapse cleanly along shot vector (vel=%.2f m/s, disp=%.3fm, finite=%s)" % [
			death_kb_vel.length(),
			kill_disp,
			str(pos_finite),
		]
	)

	# Verify CharacterRigAnimator.trigger_death_jolt() & reset_dead_lock()
	var en_rig: CharacterRigAnimator = enemy.get("rig_animator") as CharacterRigAnimator
	if is_instance_valid(en_rig):
		en_rig.trigger_death_jolt(pos_pre_kill + Vector3(0.0, 1.5, 5.0), true)
		var jolt_active_t: float = float(en_rig.get("_death_jolt_timer"))
		en_rig.reset_dead_lock()
		var jolt_cleared_t: float = float(en_rig.get("_death_jolt_timer"))
		_assert(
			jolt_active_t > 0.05 and jolt_cleared_t == 0.0 and not en_rig.is_dead_locked(),
			"CharacterRigAnimator.trigger_death_jolt() engages & resets cleanly via reset_dead_lock() (t=%.2f -> %.2f)" % [jolt_active_t, jolt_cleared_t]
		)
	else:
		_assert(false, "EnemyAIController exposes valid CharacterRigAnimator")

	# ==========================================================================
	# SUITE 4 -- DIRECTIONAL BLOOD/GROUND-POOL VFX & 3D FILMIC WARTIME LUT
	# ==========================================================================
	print("[4/5] Suite 4: Directional Flesh/Blood Pool VFX & Procedural 16x16x16 3D Wartime Color Grading...")

	var bstats_init: Dictionary = vfx_arena.get_blood_vfx_stats()
	var vfx_mesh_types: Dictionary = vfx_arena.get_vfx_mesh_types()
	_assert(
		bool(bstats_init.get("using_array_mesh", false))
		and int(bstats_init.get("droplet_pool_size", 0)) >= 64
		and int(bstats_init.get("blood_decal_pool_size", 0)) >= 24
		and str(vfx_mesh_types.get("blood_droplet", "")) == "ArrayMesh"
		and str(vfx_mesh_types.get("debris", "")) != "BoxMesh"
		and str(vfx_mesh_types.get("spark", "")) != "BoxMesh",
		"CombatVFXManager blood & debris pools use ArrayMesh with zero BoxMesh (droplets=%d, decals=%d, mesh=%s)" % [
			int(bstats_init.get("droplet_pool_size", 0)),
			int(bstats_init.get("blood_decal_pool_size", 0)),
			str(vfx_mesh_types.get("blood_droplet", "")),
		]
	)

	vfx_arena.spawn_flesh_impact_visceral(Vector3(0.0, 1.2, -6.0), Vector3(0.0, 0.0, -1.0), true, true, 1.2)
	vfx_arena.spawn_blood_pool_decal(Vector3(0.0, 1.2, -6.0), Vector3(0.0, 0.0, -1.0), true)
	await _wait_frames(3)
	var bstats_live: Dictionary = vfx_arena.get_blood_vfx_stats()
	_assert(
		int(bstats_live.get("active_blood_decals", 0)) >= 1 and int(bstats_live.get("active_blood_droplets", 0)) >= 1,
		"Visceral flesh impact & ground blood pool spawn cleanly over floor collider (decals=%d, droplets=%d)" % [
			int(bstats_live.get("active_blood_decals", 0)),
			int(bstats_live.get("active_blood_droplets", 0)),
		]
	)
	await _wait_frames(6)
	vfx_arena.clear_all_vfx()
	await _wait_frames(2)
	var bstats_cleared: Dictionary = vfx_arena.get_blood_vfx_stats()
	_assert(
		int(bstats_cleared.get("active_blood_decals", -1)) == 0 and int(bstats_cleared.get("active_blood_droplets", -1)) == 0,
		"CombatVFXManager.clear_all_vfx() resets blood pools & arterial droplets cleanly to 0"
	)

	# Procedural 16x16x16 3D Filmic Wartime LUT & Chapter Grading Verification across ch00..ch05
	var env_light: EnvironmentLighting = EnvironmentLighting.new()
	env_light.name = "QA14EnvironmentLighting"
	arena.add_child(env_light)
	await _wait_frames(2)

	var lut_all_ok: bool = true
	var daylight_grade_ok: bool = true
	var zero_flares_all: bool = true
	var lut_is_tex3d: bool = false
	for ch_id in ALL_SIX_CHAPTERS:
		env_light.apply_chapter_preset(ch_id)
		var has_lut: bool = env_light.has_wartime_color_lut()
		var lut_sz: int = env_light.get_wartime_lut_size()
		var env_obj: Environment = env_light.get("_env") as Environment
		var is_tex3d: bool = (env_obj != null and env_obj.adjustment_color_correction is ImageTexture3D)
		if is_tex3d:
			lut_is_tex3d = true
		if not has_lut or lut_sz != 16 or not is_tex3d:
			lut_all_ok = false
		if env_light.get_active_flare_count() != 0:
			zero_flares_all = false
		var prof: Dictionary = env_light.get_chapter_grading_profile()
		var sat: float = float(prof.get("saturation", 1.0))
		var con: float = float(prof.get("contrast", 1.0))
		if DAYLIGHT_CHAPTERS.has(ch_id):
			if sat > 0.88 or con < 1.08:
				daylight_grade_ok = false
		print("    [GRADE %s] sat=%.2f con=%.2f exp=%.2f lut=%s(%d)" % [ch_id, sat, con, float(prof.get("exposure", 1.0)), str(has_lut), lut_sz])

	_assert(lut_all_ok and lut_is_tex3d, "EnvironmentLighting binds procedural 16x16x16 ImageTexture3D wartime LUT across all 6 chapters")
	_assert(daylight_grade_ok, "Daylight chapters (ch00/ch02/ch05) enforce gritty muted wartime grading (sat<=0.88, contrast>=1.08)")
	_assert(zero_flares_all, "Zero Parachute Flares invariant preserved across all 6 chapters (count==0)")

	# Tear down isolated arena cleanly before Suite 5
	root.remove_child(arena)
	temp_nodes.erase(arena)
	arena.queue_free()
	await _wait_frames(3)

	# ==========================================================================
	# SUITE 5 -- SILENT UI, QUIET FOOTSTEPS, VISCERAL HIT AUDIO, 4-TICK HUD & LIVE CH00
	# ==========================================================================
	print("[5/5] Suite 5: Silent UI Clicks, Quieter Footsteps, Visceral Hit Audio, Minimal 4-Tick HUD & Live ch00...")

	var ui_clicks_before: int = int(audio.call("get_ui_click_played_count"))
	for _c in range(5):
		audio.call("play_ui_click")
	var ui_clicks_after: int = int(audio.call("get_ui_click_played_count"))
	_assert(
		ui_clicks_before == 0 and ui_clicks_after == 0,
		"AudioManager.play_ui_click() is 100%% silent no-op across 5 calls (played_count=%d)" % ui_clicks_after
	)

	var fs_gains: Vector2 = audio.call("get_footstep_gains_db") as Vector2
	_assert(
		fs_gains.is_equal_approx(Vector2(-14.7, -11.7)),
		"AudioManager.get_footstep_gains_db() == (-14.7, -11.7) dB (got %s)" % str(fs_gains)
	)

	await _wait_wall_msec(35)
	audio.call("play_hitmarker", false, false, false)
	var hm_body_key: String = str(audio.call("get_last_hitmarker_stream_key"))
	await _wait_wall_msec(35)
	audio.call("play_hitmarker", true, true, false)
	var hm_hs_key: String = str(audio.call("get_last_hitmarker_stream_key"))
	await _wait_wall_msec(35)
	audio.call("play_hitmarker", false, false, true)
	var hm_armor_key: String = str(audio.call("get_last_hitmarker_stream_key"))
	_assert(
		hm_body_key == "sfx_impact_flesh" and hm_hs_key == "sfx_hitmarker_headshot" and hm_armor_key == "sfx_hitmarker_armor",
		"Visceral hitmarker audio routes body->sfx_impact_flesh, headshot->sfx_hitmarker_headshot, armor->sfx_hitmarker_armor (got %s / %s / %s)" % [
			hm_body_key,
			hm_hs_key,
			hm_armor_key,
		]
	)

	# Minimal 4-tick HUD style check
	var hud_layer: CanvasLayer = CanvasLayer.new()
	hud_layer.name = "QA14HUDLayer"
	root.add_child(hud_layer)
	temp_nodes.append(hud_layer)
	var hud: TacticalHUD = TacticalHUD.new()
	hud_layer.add_child(hud)
	await _wait_frames(2)
	var hm_style: Dictionary = hud.get_hitmarker_style()
	_assert(
		float(hm_style.get("duration", 9.0)) <= 0.13
		and float(hm_style.get("line_width", 9.0)) <= 1.6
		and bool(hm_style.get("minimal_tactical", false))
		and not bool(hm_style.get("virtual_crosshair", true)),
		"TacticalHUD minimal 4-tick hitmarker contract exact (dur=%.2fs, width=%.2f, minimal=%s, xhair=%s)" % [
			float(hm_style.get("duration", 0.0)),
			float(hm_style.get("line_width", 0.0)),
			str(hm_style.get("minimal_tactical", false)),
			str(hm_style.get("virtual_crosshair", true)),
		]
	)
	root.remove_child(hud_layer)
	temp_nodes.erase(hud_layer)
	hud_layer.queue_free()
	await _wait_frames(2)

	# Live Main.tscn -> ch00_thao_truong -> Live Vulkan Draw Calls < 350 -> Clean Teardown
	var main_ps: PackedScene = load(MAIN_SCENE_PATH) as PackedScene
	_assert(main_ps != null, "Loaded %s for live ch00_thao_truong gate" % MAIN_SCENE_PATH)
	if main_ps != null:
		main_node = main_ps.instantiate()
		root.add_child(main_node)
		await _wait_frames(3)

		var battle: Node = main_node.call("start_chapter_direct", GameConstants.SANDBOX_CHAPTER_ID) as Node if main_node.has_method("start_chapter_direct") else null
		await _wait_frames(6)
		_assert(is_instance_valid(battle), "Launched live ch00_thao_truong BattleLevel cleanly")

		if not is_headless:
			await _wait_frames(4)
			var dc_live: int = await _sample_live_draw_calls()
			_assert(
				dc_live > 0 and dc_live < MAX_LIVE_DRAW_CALLS,
				"[ch00_thao_truong v3.10.4] Live Vulkan Draw Calls = %d (< %d budget)" % [dc_live, MAX_LIVE_DRAW_CALLS]
			)

		if main_node.has_method("return_to_menu"):
			main_node.call("return_to_menu")
			await _wait_frames(4)
			_assert(main_node.call("get_active_battle") == null, "Main.return_to_menu() tore down ch00_thao_truong cleanly")

	await _finish_and_quit(
		cs,
		dlc,
		audio,
		main_node,
		temp_nodes,
		had_orig_save,
		orig_save_bytes,
		orig_cs_snap,
		orig_mouse_mode,
		orig_auto_refresh,
		orphan_baseline
	)


# ==============================================================================
# CLEANUP & TEARDOWN
# ==============================================================================

func _finish_and_quit(
	cs: Node,
	dlc: Node,
	audio: Node,
	main_node: Node,
	temp_nodes: Array[Node],
	had_orig_save: bool,
	orig_save_bytes: PackedByteArray,
	orig_cs_snap: Dictionary,
	orig_mouse_mode: Input.MouseMode,
	orig_auto_refresh: bool,
	orphan_baseline: int
) -> void:
	paused = false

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

	if is_instance_valid(dlc) and dlc.has_method("set_auto_refresh_enabled"):
		dlc.call("set_auto_refresh_enabled", orig_auto_refresh)

	if had_orig_save:
		_write_file_bytes(SAVE_PATH, orig_save_bytes)
	elif FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)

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
	print("=== QA GATE 14 SUMMARY: PASSED=%d FAILED=%d ===" % [_passed, _failed])
	if _failed == 0:
		print("[PASS] QA GATE 14 (V3.10.4 ADS-GATED FIRE, GUNFEEL, STOPPING POWER & WARTIME GRADING) PASSED!")
	else:
		printerr("[FAIL] QA GATE 14 FAILED WITH %d ERROR(S)!" % _failed)
	quit(0 if _failed == 0 else 1)


# ==============================================================================
# HELPERS
# ==============================================================================

func _wait_until_weapon_ready(ws: WeaponSystem, max_sec: float) -> void:
	var max_steps: int = maxi(4, int(ceil(max_sec * 60.0)))
	for _i in range(max_steps):
		await physics_frame
		await process_frame
		if not ws.is_drawing_weapon() and not ws.is_reloading:
			return


func _wait_until_hipfire(ws: WeaponSystem, max_sec: float) -> void:
	var max_steps: int = maxi(4, int(ceil(max_sec * 60.0)))
	for _i in range(max_steps):
		await physics_frame
		await process_frame
		if ws.get_ads_weight() < 0.05 and not ws.has_buffered_ads_tap_shot() and not ws.is_ads_tap_hold_active():
			return


func _set_weapon_ammo(ws: WeaponSystem, weapon_id: String, mag: int, reserve: int) -> void:
	var store_v: Variant = ws.get("_ammo_store")
	if store_v is Dictionary and (store_v as Dictionary).has(weapon_id):
		var entry: Dictionary = (store_v as Dictionary)[weapon_id] as Dictionary
		entry["mag"] = mag
		entry["reserve"] = reserve


func _sample_live_draw_calls() -> int:
	await RenderingServer.frame_post_draw
	var dc: int = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	if dc <= 0:
		dc = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	return dc


func _snapshot_campaign_state(cs: Node) -> Dictionary:
	if cs == null:
		return {}
	var snap: Dictionary = {}
	var props: Array[String] = [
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


func _read_text_file(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var txt: String = f.get_as_text()
	f.close()
	return txt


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
