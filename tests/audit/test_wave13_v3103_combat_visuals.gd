extends SceneTree

# Official QA Gate 13 Master Suite -- V3.10.3 Combat Feel, HD Characters,
# Right-Hand FP Animations, Volumetric Muzzle Flash, Realistic Debris VFX,
# High Sprint Zone & CoD Iron-Sight Auto-ADS Upgrades.
#
# Runs cleanly in BOTH Headless (--headless --audio-driver Dummy) and Live Forward Mobile Vulkan.
# Snapshots/restores CampaignState save & runtime settings, verifies 0 orphan leaks (delta == 0),
# Live Vulkan Draw Calls < 350 on ch00_thao_truong, and always exits cleanly via quit(code).

const SAVE_PATH: String = "user://cttn77_campaign_save.json"
const WEAPONS_JSON_PATH: String = "res://data/weapons.json"
const MAIN_SCENE_PATH: String = "res://scenes/Main.tscn"
const SOLDIER_VN_PATH: String = "res://assets/models/characters/soldier_vn_body.glb"
const ENEMY_KR_PATH: String = "res://assets/models/characters/enemy_kr_body.glb"
const FP_ARMS_PATH: String = "res://assets/models/weapons/fp_arms.glb"
const MAX_CHAR_GLB_BYTES: int = 2306867 # 2.2 MiB hard budget
const MAX_LIVE_DRAW_CALLS: int = 350
const WATCHDOG_TIMEOUT_SEC: float = 110.0

const FROZEN_14_CHAR_CLIPS: Array[String] = [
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

const FIVE_WEAPON_RELOAD_CLIPS: Array[String] = [
	"reload_akm",
	"reload_rpd",
	"reload_k54",
	"reload_m79",
	"reload_b41",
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
	printerr("[TIMEOUT] test_wave13_v3103_combat_visuals exceeded %.0fs watchdog!" % WATCHDOG_TIMEOUT_SEC)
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


func _wait_physics(n: int = 2) -> void:
	for _i in range(n):
		await physics_frame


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
	print("=== QA GATE 13: V3.10.3 COMBAT FEEL, HD CHARACTERS, RIGHT-HAND FP ANIMS, VOLUMETRIC VFX & COD AUTO-ADS (headless=%s) ===" % str(is_headless))

	await _wait_frames(3)

	var eb: Node = root.get_node_or_null("EventBus")
	var cat: Node = root.get_node_or_null("DataCatalog")
	var cs: Node = root.get_node_or_null("CampaignState")
	var dlc: Node = root.get_node_or_null("DLCManager")
	var audio: Node = root.get_node_or_null("AudioManager")

	_assert(eb != null, "EventBus autoload active")
	_assert(cat != null, "DataCatalog autoload active")
	_assert(cs != null, "CampaignState autoload active")

	# Backup persistent save file & runtime preferences
	var had_orig_save: bool = FileAccess.file_exists(SAVE_PATH)
	var orig_save_bytes: PackedByteArray = _read_file_bytes(SAVE_PATH) if had_orig_save else PackedByteArray()
	var orig_cs_snap: Dictionary = _snapshot_campaign_state(cs)
	var orig_mouse_mode: Input.MouseMode = Input.mouse_mode if not is_headless else Input.MOUSE_MODE_VISIBLE
	var orig_auto_refresh: bool = bool(dlc.get("_auto_refresh_enabled")) if (dlc != null and "_auto_refresh_enabled" in dlc) else true

	if dlc != null and dlc.has_method("set_auto_refresh_enabled"):
		dlc.call("set_auto_refresh_enabled", false)
	if cat != null and cat.has_method("reload_all"):
		cat.call("reload_all")

	await _wait_frames(2)
	var orphan_baseline: int = Node.get_orphan_node_ids().size()
	var temp_nodes: Array[Node] = []
	var main_node: Node = null

	if eb == null or cat == null or cs == null:
		await _finish_and_quit(cs, dlc, audio, main_node, temp_nodes, had_orig_save, orig_save_bytes, orig_cs_snap, orig_mouse_mode, orig_auto_refresh, orphan_baseline)
		return

	# ==========================================================================
	# SUITE 1 -- FROZEN CONTRACTS, AUTO-RELOAD WHEN EMPTY & B41 IRON SIGHTS
	# ==========================================================================
	print("[1/5] Suite 1: Frozen v3.10.3 Contracts, Auto-Reload When Empty & B41 Dead-Center Iron Sights...")

	_assert(
		absf(GameConstants.AUTO_RELOAD_EMPTY_DELAY_SEC - 0.16) < 0.0001
		and absf(GameConstants.SPRINT_ZONE_OFFSET_RATIO - 1.85) < 0.001
		and absf(GameConstants.SPRINT_ZONE_ENTER_Y_RATIO - 1.48) < 0.001
		and absf(GameConstants.SPRINT_ZONE_EXIT_Y_RATIO - 1.18) < 0.001
		and absf(GameConstants.SPRINT_ZONE_MAX_X_RATIO - 0.95) < 0.001
		and not GameConstants.SHOW_VIRTUAL_CROSSHAIR
		and GameConstants.MUZZLE_FLASH_SHADER_PATH == "res://assets/shaders/muzzle_flash.gdshader",
		"GameConstants v3.10.3 frozen combat feel, sprint zone, crosshair & muzzle shader constants exact"
	)

	# Verify CampaignState.auto_ads_on_fire default true (even when migrating legacy save) & auto_fire_on_target banned
	_assert(not ("auto_fire_on_target" in cs), "Pure MilSim ADR-0007: auto_fire_on_target remains permanently absent from CampaignState")
	_assert("auto_ads_on_fire" in cs and bool(cs.get("auto_ads_on_fire")), "CampaignState.auto_ads_on_fire exists and defaults to true")

	# Verify legacy save migration defaults auto_ads_on_fire -> true
	var legacy_save_payload: Dictionary = {
		"version": 4,
		"current_chapter_id": "ch01_xa_mat_1977",
		"unlocked_chapters": ["ch01_xa_mat_1977"],
		"settings": {
			"ads_hold_mode": false,
			"auto_fire_on_target": true,
		},
	}
	cs.set("auto_ads_on_fire", false)
	_write_text_file(SAVE_PATH, JSON.stringify(legacy_save_payload, "\t"))
	cs.call("load_progress")
	_assert(
		bool(cs.get("auto_ads_on_fire")) and not ("auto_fire_on_target" in cs),
		"CampaignState.load_progress() migrates legacy save -> auto_ads_on_fire=true & ignores banned auto_fire_on_target"
	)
	cs.set("auto_ads_on_fire", true)

	# Verify data/weapons.json B41 dead-center iron sight tower & ADS speed hierarchy
	var w_json: Dictionary = _read_json_dict(WEAPONS_JSON_PATH)
	var w_map: Dictionary = w_json.get("weapons", {}) as Dictionary if w_json.get("weapons", null) is Dictionary else {}
	var b41_cfg: Dictionary = w_map.get("b41", {}) as Dictionary if w_map.get("b41", null) is Dictionary else {}
	var b41_ads_arr: Array = b41_cfg.get("ads_pos", []) as Array if b41_cfg.get("ads_pos", null) is Array else []
	var b41_ads_x: float = float(b41_ads_arr[0]) if b41_ads_arr.size() >= 3 else 0.0
	_assert(
		b41_ads_x > 0.025,
		"[QA-V38-B41-ADS] data/weapons.json b41.ads_pos.x > 0.025 aligns left-mounted iron sight dead-center (got %.4f)" % b41_ads_x
	)

	var k54_ads_spd: float = float((w_map.get("k54", {}) as Dictionary).get("ads_speed", 0.0))
	var akm_ads_spd: float = float((w_map.get("akm", {}) as Dictionary).get("ads_speed", 0.0))
	var rpd_ads_spd: float = float((w_map.get("rpd", {}) as Dictionary).get("ads_speed", 0.0))
	var b41_ads_spd: float = float(b41_cfg.get("ads_speed", 0.0))
	_assert(
		k54_ads_spd > akm_ads_spd and akm_ads_spd > rpd_ads_spd and akm_ads_spd > b41_ads_spd,
		"ADS speed hierarchy preserved (k54=%.1f > akm=%.1f > rpd=%.1f / b41=%.1f)" % [k54_ads_spd, akm_ads_spd, rpd_ads_spd, b41_ads_spd]
	)

	# Build isolated combat arena for Suites 1, 2 & 4
	var arena: Node3D = Node3D.new()
	arena.name = "QA13CombatArena"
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
	_assert(ws != null, "PlayerController instantiated WeaponSystem for Suites 1, 2 & 4")

	if ws != null:
		ws.set_ballistics_ref(ballistics)
		ws.configure_loadout(GameConstants.WEAPON_AKM, GameConstants.WEAPON_B41)
		player.set_simulated_input(Vector2.ZERO, false, false, false, false)
		await _wait_until_weapon_ready(ws, 1.2)

		# 1a. AKM Auto-Reload When Empty (mag=1, reserve=30; fire 1 round & release immediately)
		_set_weapon_ammo(ws, GameConstants.WEAPON_AKM, 1, 30)
		await _fire_single_round(ws)
		var akm_after_shot: Dictionary = ws.get_ammo_state()
		var akm_pending: bool = ws.is_auto_reload_pending()
		_assert(
			int(akm_after_shot.get("mag", -1)) == 0 and akm_pending and not ws.is_reloading,
			"AKM emptying last round queues auto-reload cleanly (mag=%d, pending=%s, reloading_yet=%s)" % [
				int(akm_after_shot.get("mag", -1)),
				str(akm_pending),
				str(ws.is_reloading),
			]
		)
		await _wait_sim_seconds(0.22)
		_assert(ws.is_reloading, "AKM auto-reload engages automatically after 0.22s delay (is_reloading=%s)" % str(ws.is_reloading))

		# 1b. B41 Auto-Reload When Empty (mag=1, reserve=3)
		ws.equip_slot(1)
		await _wait_until_weapon_ready(ws, 1.4)
		_set_weapon_ammo(ws, GameConstants.WEAPON_B41, 1, 3)
		await _fire_single_round(ws)
		var b41_after_shot: Dictionary = ws.get_ammo_state()
		var b41_pending: bool = ws.is_auto_reload_pending()
		_assert(
			int(b41_after_shot.get("mag", -1)) == 0 and b41_pending and not ws.is_reloading,
			"B41 single-shot launcher emptying round queues auto-reload cleanly (mag=%d, pending=%s)" % [int(b41_after_shot.get("mag", -1)), str(b41_pending)]
		)
		await _wait_sim_seconds(0.22)
		_assert(ws.is_reloading, "B41 auto-reload engages automatically after 0.22s delay (is_reloading=%s)" % str(ws.is_reloading))

		# 1c. Zero Reserve Guard (mag=1, reserve=0 must NOT auto-reload)
		ws.equip_slot(0)
		await _wait_until_weapon_ready(ws, 1.2)
		_set_weapon_ammo(ws, GameConstants.WEAPON_AKM, 1, 0)
		await _fire_single_round(ws)
		var zero_res_mag: int = int(ws.get_ammo_state().get("mag", -1))
		var zero_res_pending: bool = ws.is_auto_reload_pending()
		await _wait_sim_seconds(0.25)
		_assert(
			zero_res_mag == 0 and not zero_res_pending and not ws.is_reloading,
			"Empty magazine with reserve==0 does NOT auto-reload (mag=%d, pending=%s, reloading=%s)" % [zero_res_mag, str(zero_res_pending), str(ws.is_reloading)]
		)

	# ==========================================================================
	# SUITE 2 -- CROSSHAIR-FREE IRON SIGHTS & COD FIRE AUTO-ADS
	# ==========================================================================
	print("[2/5] Suite 2: Crosshair-Free Iron Sights, Settings Toggle & CoD Fire Auto-ADS...")

	var ui_layer: CanvasLayer = CanvasLayer.new()
	ui_layer.name = "QA13UILayer"
	root.add_child(ui_layer)
	temp_nodes.append(ui_layer)

	var hud: TacticalHUD = TacticalHUD.new()
	ui_layer.add_child(hud)
	await _wait_frames(2)
	_assert(not hud.is_virtual_crosshair_enabled(), "TacticalHUD.is_virtual_crosshair_enabled() == false (pure 3D iron sights)")

	cs.set("auto_ads_on_fire", true)
	var pause_ui: PauseAndSettingsUI = PauseAndSettingsUI.new()
	ui_layer.add_child(pause_ui)
	await _wait_frames(2)
	pause_ui.open_settings_only()
	await _wait_frames(2)

	var btn_auto_ads: Button = pause_ui.get_auto_ads_button()
	_assert(is_instance_valid(btn_auto_ads), "PauseAndSettingsUI.get_auto_ads_button() returns valid Button")
	if is_instance_valid(btn_auto_ads):
		_assert(btn_auto_ads.text == "BẬT", "Auto-ADS settings button displays 'BẬT' by default (got '%s')" % btn_auto_ads.text)
		btn_auto_ads.pressed.emit()
		await _wait_frames(2)
		_assert(
			not bool(cs.get("auto_ads_on_fire")) and btn_auto_ads.text == "TẮT",
			"Clicking Auto-ADS button toggles CampaignState.auto_ads_on_fire=false & label='TẮT' (got '%s')" % btn_auto_ads.text
		)
		btn_auto_ads.pressed.emit()
		await _wait_frames(2)
		_assert(
			bool(cs.get("auto_ads_on_fire")) and btn_auto_ads.text == "BẬT",
			"Clicking Auto-ADS button again restores CampaignState.auto_ads_on_fire=true & label='BẬT' (got '%s')" % btn_auto_ads.text
		)
	pause_ui.close_panel()
	await _wait_frames(2)

	# Cleanly free temporary UI layer before PlayerController ADS tests
	root.remove_child(ui_layer)
	temp_nodes.erase(ui_layer)
	ui_layer.queue_free()
	await _wait_frames(2)

	if ws != null:
		cs.set("auto_ads_on_fire", true)
		cs.set("ads_hold_mode", false)
		ws.equip_slot(0)
		await _wait_until_weapon_ready(ws, 1.2)
		_set_weapon_ammo(ws, GameConstants.WEAPON_AKM, 30, 180)

		# 2a. Engage active sprint first, then press Fire -> breaks sprint & raises CoD Auto-ADS
		player.set_simulated_input(Vector2(0.0, -1.0), true, false, false, false)
		await _wait_physics(10)
		var was_sprinting: bool = player.is_sprinting()
		_assert(was_sprinting, "PlayerController enters active sprint before Fire Auto-ADS check")

		player.set_simulated_input(Vector2(0.0, -1.0), true, false, true, false)
		await _wait_sim_seconds(0.24)
		var sprint_broken: bool = not player.is_sprinting()
		var auto_ads_flag: bool = player.is_auto_ads_from_fire()
		var ads_active: bool = player.is_ads
		var ads_w_high: float = ws.get_ads_weight()
		_assert(
			sprint_broken and auto_ads_flag and ads_active and ads_w_high > 0.5,
			"Holding Fire breaks sprint & engages CoD Auto-ADS (sprint_broken=%s, auto_ads=%s, is_ads=%s, weight=%.2f)" % [
				str(sprint_broken),
				str(auto_ads_flag),
				str(ads_active),
				ads_w_high,
			]
		)

		# 2b. Releasing Fire returns cleanly to Hipfire
		player.set_simulated_input(Vector2.ZERO, false, false, false, false)
		await _wait_sim_seconds(0.38)
		var auto_ads_off: bool = not player.is_auto_ads_from_fire()
		var ads_off: bool = not player.is_ads
		var ads_w_low: float = ws.get_ads_weight()
		_assert(
			auto_ads_off and ads_off and ads_w_low < 0.1,
			"Releasing Fire cleanly returns to hipfire (auto_ads=%s, is_ads=%s, weight=%.3f)" % [str(not auto_ads_off), str(not ads_off), ads_w_low]
		)

		# 2c. Auto-Reload triggering while Fire is held cleanly drops ADS to hip view
		_set_weapon_ammo(ws, GameConstants.WEAPON_AKM, 1, 30)
		player.set_simulated_input(Vector2.ZERO, false, false, true, false)
		await _wait_sim_seconds(0.55)
		var reload_started_under_fire: bool = ws.is_reloading
		var ads_dropped_on_reload: bool = (not player.is_ads) and (not player.is_auto_ads_from_fire())
		_assert(
			reload_started_under_fire and ads_dropped_on_reload,
			"Auto-Reload under held Fire cleanly drops ADS to hip view (reloading=%s, is_ads=%s, auto_ads=%s)" % [
				str(reload_started_under_fire),
				str(player.is_ads),
				str(player.is_auto_ads_from_fire()),
			]
		)

		# Cancel reload via quick slot swap back to AKM and verify independent Manual ADS
		player.set_simulated_input(Vector2.ZERO, false, false, false, false)
		ws.equip_slot(1)
		await _wait_frames(2)
		ws.equip_slot(0)
		await _wait_until_weapon_ready(ws, 1.2)
		_set_weapon_ammo(ws, GameConstants.WEAPON_AKM, 30, 180)

		# 2d. Manual Hold ADS via simulated input
		player.set_simulated_input(Vector2.ZERO, false, false, false, true)
		await _wait_sim_seconds(0.24)
		var man_ads_on: bool = player.is_ads and (not player.is_auto_ads_from_fire()) and ws.get_ads_weight() > 0.5
		player.set_simulated_input(Vector2.ZERO, false, false, false, false)
		await _wait_sim_seconds(0.38)
		var man_ads_off: bool = (not player.is_ads) and ws.get_ads_weight() < 0.1
		_assert(
			man_ads_on and man_ads_off,
			"Independent manual Hold ADS engages & releases cleanly without auto-ADS interference (on=%s, off=%s)" % [str(man_ads_on), str(man_ads_off)]
		)

		# 2e. Manual Toggle ADS via EventBus.touch_ads_toggled
		player.clear_simulated_input()
		await _wait_frames(2)
		eb.emit_signal("touch_ads_toggled")
		await _wait_frames(3)
		var tog_ads_on: bool = player.is_ads and (not player.is_auto_ads_from_fire())
		eb.emit_signal("touch_ads_toggled")
		await _wait_frames(3)
		var tog_ads_off: bool = not player.is_ads
		_assert(
			tog_ads_on and tog_ads_off,
			"Independent manual Toggle ADS works cleanly via touch_ads_toggled (on=%s, off=%s)" % [str(tog_ads_on), str(tog_ads_off)]
		)

	# ==========================================================================
	# SUITE 3 -- HIGH "XUNG KICH" SPRINT TRIGGER ZONE (TouchControlsOverlay.gd)
	# ==========================================================================
	print("[3/5] Suite 3: High 'XUNG KICH' Sprint Trigger Zone & Hysteresis (TouchControlsOverlay.gd)...")

	var touch_layer: CanvasLayer = CanvasLayer.new()
	touch_layer.name = "QA13TouchLayer"
	root.add_child(touch_layer)
	temp_nodes.append(touch_layer)

	cs.set("show_touch_controls", true)
	var touch: TouchControlsOverlay = TouchControlsOverlay.new()
	touch.set_anchors_preset(Control.PRESET_TOP_LEFT)
	touch.position = Vector2.ZERO
	touch.size = Vector2(1280.0, 720.0)
	touch_layer.add_child(touch)
	await _wait_frames(2)
	touch.apply_hud_layout()
	touch.reset_all_touches()
	await _wait_frames(2)

	var joy_home: Vector2 = touch.get("_joystick_home") as Vector2
	var joy_radius: float = float(touch.get("_joystick_radius"))
	var sprint_center: Vector2 = touch.get_sprint_zone_center()
	var sprint_radius: float = touch.get_sprint_zone_radius()

	_assert(
		sprint_center.y < joy_home.y - joy_radius * 1.4 and sprint_radius >= 20.0,
		"High sprint zone positioned well above joystick (center=%s, home=%s, joy_r=%.1f, sprint_r=%.1f)" % [
			str(sprint_center),
			str(joy_home),
			joy_radius,
			sprint_radius,
		]
	)

	# 3a. Touch start at joystick home -> drag up to normal walking rim (0.98x radius)
	var home_screen: Vector2 = touch.get_global_transform_with_canvas() * joy_home
	var walk_rim_local: Vector2 = joy_home + Vector2(0.0, -joy_radius * 0.98)
	var walk_rim_screen: Vector2 = touch.get_global_transform_with_canvas() * walk_rim_local
	_push_touch(5, true, home_screen)
	await _wait_frames(1)
	_push_drag(5, walk_rim_screen, walk_rim_screen - home_screen)
	await _wait_frames(2)

	var walk_sprinting: bool = bool(touch.get("_joystick_sprinting"))
	var walk_center: Vector2 = touch.get("_joystick_center") as Vector2
	var walk_drift: float = walk_center.distance_to(joy_home)
	_assert(
		not walk_sprinting and walk_drift < 0.01,
		"Walking at 0.98x joystick rim keeps sprint OFF & joystick fixed (sprinting=%s, drift=%.4fpx)" % [str(walk_sprinting), walk_drift]
	)

	# 3b. Drag up into the high "XUNG KICH" sprint zone center
	var sprint_screen: Vector2 = touch.get_global_transform_with_canvas() * sprint_center
	_push_drag(5, sprint_screen, sprint_screen - walk_rim_screen)
	await _wait_frames(2)
	var high_sprinting: bool = bool(touch.get("_joystick_sprinting"))
	_assert(high_sprinting, "Dragging thumb into high 'XUNG KICH' zone engages sprint (_joystick_sprinting=true)")

	# 3c. Drag back down below exit hysteresis (home + (0, -radius * 1.0))
	var exit_local: Vector2 = joy_home + Vector2(0.0, -joy_radius * 1.0)
	var exit_screen: Vector2 = touch.get_global_transform_with_canvas() * exit_local
	_push_drag(5, exit_screen, exit_screen - sprint_screen)
	await _wait_frames(2)
	var exited_sprinting: bool = bool(touch.get("_joystick_sprinting"))
	_assert(not exited_sprinting, "Dragging thumb below exit hysteresis (-1.18r) disengages sprint (_joystick_sprinting=false)")

	_push_touch(5, false, exit_screen)
	touch.reset_all_touches()
	await _wait_frames(2)

	root.remove_child(touch_layer)
	temp_nodes.erase(touch_layer)
	touch_layer.queue_free()
	await _wait_frames(2)

	# ==========================================================================
	# SUITE 4 -- VOLUMETRIC MUZZLE FLASH SHADER & NON-BOXMESH JAGGED DEBRIS / SPARKS
	# ==========================================================================
	print("[4/5] Suite 4: Volumetric Muzzle Flash Shader & Non-BoxMesh Jagged Debris / Streak Sparks...")

	_assert(
		ResourceLoader.exists(GameConstants.MUZZLE_FLASH_SHADER_PATH),
		"Volumetric muzzle flash shader exists at %s" % GameConstants.MUZZLE_FLASH_SHADER_PATH
	)

	if ws != null:
		var has_vol_flash: bool = ws.has_volumetric_muzzle_flash()
		var smoke_wisp_v: Variant = ws.get("_muzzle_smoke_mesh")
		var has_smoke_wisp: bool = smoke_wisp_v is MeshInstance3D and is_instance_valid(smoke_wisp_v as MeshInstance3D)
		_assert(
			has_vol_flash and has_smoke_wisp,
			"WeaponSystem 1P volumetric muzzle flash & pooled _muzzle_smoke_mesh active (vol=%s, smoke=%s)" % [str(has_vol_flash), str(has_smoke_wisp)]
		)

	var vfx_types: Dictionary = vfx_arena.get_vfx_mesh_types()
	var debris_cls: String = str(vfx_types.get("debris", ""))
	var spark_cls: String = str(vfx_types.get("spark", ""))
	var flash_shader_p: String = str(vfx_types.get("muzzle_flash_shader", ""))
	_assert(
		debris_cls == "ArrayMesh" and debris_cls != "BoxMesh",
		"CombatVFXManager debris uses procedural jagged ArrayMesh (not BoxMesh, got '%s')" % debris_cls
	)
	_assert(
		spark_cls == "ArrayMesh" and spark_cls != "BoxMesh",
		"CombatVFXManager sparks use oriented streak ArrayMesh (not BoxMesh, got '%s')" % spark_cls
	)
	_assert(
		flash_shader_p == GameConstants.MUZZLE_FLASH_SHADER_PATH,
		"CombatVFXManager 3P muzzle flash binds volumetric ShaderMaterial (got '%s')" % flash_shader_p
	)

	# Trigger spawn_impact across all 9 SurfaceMaterials, spawn_explosion & spawn_muzzle_flash, step 10 frames, clear cleanly
	var all_9_materials: Array[int] = [
		GameConstants.SurfaceMaterial.DIRT,
		GameConstants.SurfaceMaterial.WOOD,
		GameConstants.SurfaceMaterial.BRICK,
		GameConstants.SurfaceMaterial.SANDBAG,
		GameConstants.SurfaceMaterial.METAL,
		GameConstants.SurfaceMaterial.FLESH,
		GameConstants.SurfaceMaterial.WATER,
		GameConstants.SurfaceMaterial.ROCK,
		GameConstants.SurfaceMaterial.FOLIAGE,
	]
	for mi in range(all_9_materials.size()):
		vfx_arena.spawn_impact(Vector3(float(mi) * 1.5, 0.5, -5.0), Vector3.UP, all_9_materials[mi], false)
	vfx_arena.spawn_explosion(Vector3(0.0, 0.5, -12.0), 6.5, 1.35, GameConstants.DamageType.EXPLOSIVE)
	vfx_arena.spawn_muzzle_flash(Vector3(0.0, 1.5, -4.0), Vector3(0.0, 0.0, -1.0), 1.0)
	await _wait_frames(10)
	vfx_arena.clear_all_vfx()
	await _wait_frames(2)
	var after_clear_counts: Dictionary = vfx_arena.get_active_counts()
	_assert(
		int(after_clear_counts.get("impacts", -1)) == 0 and int(after_clear_counts.get("explosions", -1)) == 0,
		"CombatVFXManager executed 9-material impacts, explosion & 3P muzzle flash across 10 frames and cleared cleanly"
	)

	# Teardown isolated arena cleanly before Suite 5
	root.remove_child(arena)
	temp_nodes.erase(arena)
	arena.queue_free()
	await _wait_frames(3)

	# ==========================================================================
	# SUITE 5 -- HD CHARACTERS, DYNAMIC RIGHT-HAND FP ARMS, LIVE CH00 & ZERO LEAKS
	# ==========================================================================
	print("[5/5] Suite 5: HD Characters (VN & KR), Dynamic Right-Hand fp_arms.glb, Live ch00 & Zero Leaks...")

	await _verify_hd_character_glb("soldier_vn_body.glb", SOLDIER_VN_PATH)
	await _verify_hd_character_glb("enemy_kr_body.glb", ENEMY_KR_PATH)
	await _verify_fp_arms_right_hand_reloads(FP_ARMS_PATH)

	# Boot live Main.tscn -> launch ch00_thao_truong -> check Live Vulkan Draw Calls < 350 -> clean return
	var main_ps: PackedScene = load(MAIN_SCENE_PATH) as PackedScene
	_assert(main_ps != null, "Loaded %s for live ch00_thao_truong verification" % MAIN_SCENE_PATH)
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
				"[ch00_thao_truong v3.10.3] Live Vulkan Draw Calls = %d (< %d budget)" % [dc_live, MAX_LIVE_DRAW_CALLS]
			)

		if main_node.has_method("return_to_menu"):
			main_node.call("return_to_menu")
			await _wait_frames(4)
			_assert(main_node.call("get_active_battle") == null, "Main.return_to_menu() tore down ch00_thao_truong BattleLevel cleanly")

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
# SUITE 5 VERIFIERS
# ==============================================================================

func _verify_hd_character_glb(label: String, res_path: String) -> void:
	_assert(ResourceLoader.exists(res_path), "%s exists at %s" % [label, res_path])
	if not ResourceLoader.exists(res_path):
		return

	var file_bytes: PackedByteArray = _read_file_bytes(res_path)
	var size_mib: float = float(file_bytes.size()) / (1024.0 * 1024.0)
	_assert(
		file_bytes.size() > 65536 and file_bytes.size() <= MAX_CHAR_GLB_BYTES,
		"%s file size within 2.2 MiB budget (%.2f MiB)" % [label, size_mib]
	)

	# Inspect embedded glTF JSON chunk for HD texture sizes (strictly zero 112-byte legacy palette)
	var glb_meta: Dictionary = _inspect_glb_embedded_images(file_bytes)
	var img_count: int = int(glb_meta.get("image_count", 0))
	var min_img_bytes: int = int(glb_meta.get("min_image_bytes", 0))
	_assert(
		img_count >= 6 and min_img_bytes >= 1024,
		"%s embeds >= 6 HD PBR textures with zero 112-byte palette (images=%d, min_bytes=%d)" % [label, img_count, min_img_bytes]
	)

	var ps: PackedScene = load(res_path) as PackedScene
	_assert(ps != null, "%s loaded cleanly as PackedScene" % label)
	if ps == null:
		return

	var inst: Node3D = ps.instantiate() as Node3D
	root.add_child(inst)
	var skel: Skeleton3D = _find_node_of_type(inst, "Skeleton3D") as Skeleton3D
	var ap: AnimationPlayer = _find_node_of_type(inst, "AnimationPlayer") as AnimationPlayer
	var bone_cnt: int = skel.get_bone_count() if skel != null else 0
	var has_hand_r: bool = skel != null and skel.find_bone("hand_r") >= 0
	_assert(bone_cnt >= 53 and has_hand_r, "%s Skeleton3D preserves >= 53 bones & hand_r socket (bones=%d)" % [label, bone_cnt])

	var missing_clips: Array[String] = []
	var clip_count: int = 0
	if ap != null:
		var norm_clips: Dictionary = _collect_normalized_clip_map(ap)
		clip_count = norm_clips.size()
		for cname in FROZEN_14_CHAR_CLIPS:
			if not norm_clips.has(cname):
				missing_clips.append(cname)
	_assert(
		ap != null and missing_clips.is_empty() and clip_count >= 14,
		"%s retains all 14 frozen character clips (total=%d, missing=%s)" % [label, clip_count, str(missing_clips)]
	)

	var mat_info: Dictionary = _inspect_scene_materials(inst)
	var distinct_mats: int = int(mat_info.get("distinct_pbr", 0))
	var textured_mats: int = int(mat_info.get("textured_pbr", 0))
	_assert(
		distinct_mats >= 6 and textured_mats >= 4,
		"%s uses >= 6 distinct PBR materials with HD textures (distinct=%d, textured=%d)" % [label, distinct_mats, textured_mats]
	)

	root.remove_child(inst)
	inst.queue_free()
	await _wait_frames(1)


func _verify_fp_arms_right_hand_reloads(res_path: String) -> void:
	_assert(ResourceLoader.exists(res_path), "fp_arms.glb exists at %s" % res_path)
	if not ResourceLoader.exists(res_path):
		return

	var ps: PackedScene = load(res_path) as PackedScene
	_assert(ps != null, "fp_arms.glb loaded cleanly as PackedScene")
	if ps == null:
		return

	var inst: Node3D = ps.instantiate() as Node3D
	root.add_child(inst)
	var skel: Skeleton3D = _find_node_of_type(inst, "Skeleton3D") as Skeleton3D
	var ap: AnimationPlayer = _find_node_of_type(inst, "AnimationPlayer") as AnimationPlayer
	var bone_cnt: int = skel.get_bone_count() if skel != null else 0
	var hand_r_idx: int = skel.find_bone("hand_r") if skel != null else -1
	var norm_clips: Dictionary = _collect_normalized_clip_map(ap) if ap != null else {}

	_assert(
		bone_cnt >= 53 and hand_r_idx >= 0 and norm_clips.size() >= 28,
		"fp_arms.glb preserves >= 53 bones, hand_r bone & >= 28 clips (bones=%d, clips=%d)" % [bone_cnt, norm_clips.size()]
	)

	if skel != null and ap != null and hand_r_idx >= 0:
		for clip_short in FIVE_WEAPON_RELOAD_CLIPS:
			if not norm_clips.has(clip_short):
				_assert(false, "fp_arms.glb missing reload clip '%s'" % clip_short)
				continue
			var anim_key: String = str(norm_clips[clip_short])
			var anim: Animation = ap.get_animation(StringName(anim_key))
			var dur: float = anim.length if anim != null else 0.0
			var samples: Array[Transform3D] = []
			var sample_steps: int = 24
			if dur > 0.01:
				ap.play(StringName(anim_key))
				for s in range(sample_steps + 1):
					var t_s: float = dur * (float(s) / float(sample_steps))
					ap.seek(t_s, true, true)
					samples.append(skel.get_bone_global_pose(hand_r_idx))
				ap.stop()

			var max_disp: float = 0.0
			var max_rot_deg: float = 0.0
			for i in range(samples.size()):
				var pi: Transform3D = samples[i]
				var qi: Quaternion = pi.basis.get_rotation_quaternion().normalized()
				for j in range(i + 1, samples.size()):
					var pj: Transform3D = samples[j]
					var d_ij: float = pi.origin.distance_to(pj.origin)
					if d_ij > max_disp:
						max_disp = d_ij
					var qj: Quaternion = pj.basis.get_rotation_quaternion().normalized()
					var ang_deg: float = rad_to_deg(qi.angle_to(qj))
					if ang_deg > max_rot_deg:
						max_rot_deg = ang_deg

			_assert(
				max_disp >= 0.02 or max_rot_deg >= 18.0,
				"fp_arms.glb '%s' actively animates hand_r (disp=%.3fm, rot=%.1f deg)" % [clip_short, max_disp, max_rot_deg]
			)

	root.remove_child(inst)
	inst.queue_free()
	await _wait_frames(1)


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
	print("=== QA GATE 13 SUMMARY: PASSED=%d FAILED=%d ===" % [_passed, _failed])
	if _failed == 0:
		print("[PASS] QA GATE 13 (V3.10.3 COMBAT FEEL, HD CHARACTERS, RIGHT-HAND FP ANIMS & VOLUMETRIC VFX) PASSED!")
	else:
		printerr("[FAIL] QA GATE 13 FAILED WITH %d ERROR(S)!" % _failed)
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


func _set_weapon_ammo(ws: WeaponSystem, weapon_id: String, mag: int, reserve: int) -> void:
	var store_v: Variant = ws.get("_ammo_store")
	if store_v is Dictionary and (store_v as Dictionary).has(weapon_id):
		var entry: Dictionary = (store_v as Dictionary)[weapon_id] as Dictionary
		entry["mag"] = mag
		entry["reserve"] = reserve


func _fire_single_round(ws: WeaponSystem) -> void:
	var start_mag: int = int(ws.get_ammo_state().get("mag", 0))
	ws.set_firing(true)
	for _i in range(45):
		await physics_frame
		await process_frame
		if int(ws.get_ammo_state().get("mag", start_mag)) < start_mag:
			break
	ws.set_firing(false)


func _push_touch(idx: int, is_pressed: bool, pos: Vector2) -> void:
	var ev: InputEventScreenTouch = InputEventScreenTouch.new()
	ev.index = idx
	ev.pressed = is_pressed
	ev.position = pos
	root.push_input(ev, true)


func _push_drag(idx: int, pos: Vector2, rel: Vector2) -> void:
	var ev: InputEventScreenDrag = InputEventScreenDrag.new()
	ev.index = idx
	ev.position = pos
	ev.relative = rel
	root.push_input(ev, true)


func _sample_live_draw_calls() -> int:
	await RenderingServer.frame_post_draw
	var dc: int = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	if dc <= 0:
		dc = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	return dc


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


func _collect_normalized_clip_map(ap: AnimationPlayer) -> Dictionary:
	var out: Dictionary = {}
	if ap == null:
		return out
	for raw_n in ap.get_animation_list():
		var s: String = str(raw_n)
		if s == "RESET":
			continue
		var slash_i: int = s.rfind("/")
		var short_n: String = s.substr(slash_i + 1) if slash_i >= 0 else s
		out[short_n] = s
	return out


func _inspect_scene_materials(root_node: Node) -> Dictionary:
	var distinct_ids: Dictionary = {}
	var textured_ids: Dictionary = {}
	_walk_materials(root_node, distinct_ids, textured_ids)
	return {
		"distinct_pbr": distinct_ids.size(),
		"textured_pbr": textured_ids.size(),
	}


func _walk_materials(node: Node, distinct_ids: Dictionary, textured_ids: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		var m: Mesh = mi.mesh
		if m != null:
			for si in range(m.get_surface_count()):
				var mat: Material = mi.get_active_material(si)
				if mat == null:
					mat = m.surface_get_material(si)
				if mat is BaseMaterial3D:
					var bm: BaseMaterial3D = mat as BaseMaterial3D
					var mid: int = bm.get_instance_id()
					distinct_ids[mid] = true
					if (
						bm.albedo_texture != null
						or bm.normal_texture != null
						or bm.roughness_texture != null
						or bm.metallic_texture != null
					):
						textured_ids[mid] = true
	for child in node.get_children():
		_walk_materials(child, distinct_ids, textured_ids)


func _inspect_glb_embedded_images(glb_bytes: PackedByteArray) -> Dictionary:
	if glb_bytes.size() < 28:
		return {"image_count": 0, "min_image_bytes": 0}
	if glb_bytes.slice(0, 4).get_string_from_ascii() != "glTF":
		return {"image_count": 0, "min_image_bytes": 0}
	var json_len: int = glb_bytes.decode_u32(12)
	if 20 + json_len > glb_bytes.size():
		return {"image_count": 0, "min_image_bytes": 0}
	var json_str: String = glb_bytes.slice(20, 20 + json_len).get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(json_str)
	if not (parsed is Dictionary):
		return {"image_count": 0, "min_image_bytes": 0}
	var root_d: Dictionary = parsed as Dictionary
	var imgs_v: Variant = root_d.get("images", [])
	var bvs_v: Variant = root_d.get("bufferViews", [])
	if not (imgs_v is Array) or not (bvs_v is Array):
		return {"image_count": 0, "min_image_bytes": 0}
	var imgs: Array = imgs_v as Array
	var bvs: Array = bvs_v as Array
	var min_bytes: int = 999999999
	var valid_count: int = 0
	for im_v in imgs:
		if not (im_v is Dictionary):
			continue
		var bv_idx: int = int((im_v as Dictionary).get("bufferView", -1))
		if bv_idx >= 0 and bv_idx < bvs.size() and bvs[bv_idx] is Dictionary:
			var blen: int = int((bvs[bv_idx] as Dictionary).get("byteLength", 0))
			valid_count += 1
			if blen < min_bytes:
				min_bytes = blen
	if valid_count == 0:
		min_bytes = 0
	return {"image_count": valid_count, "min_image_bytes": min_bytes}


func _snapshot_campaign_state(cs: Node) -> Dictionary:
	if cs == null:
		return {}
	var snap: Dictionary = {}
	var props: Array[String] = [
		"auto_ads_on_fire",
		"ads_hold_mode",
		"show_touch_controls",
		"show_left_fire_button",
		"show_manual_lean_buttons",
		"lean_hold_mode",
		"hud_preset_name",
		"graphics_quality",
		"target_fps",
		"camera_fov",
		"brightness",
		"difficulty",
	]
	for p in props:
		if p in cs:
			snap[p] = cs.get(p)
	if "hud_layout" in cs and cs.get("hud_layout") is Dictionary:
		snap["hud_layout"] = (cs.get("hud_layout") as Dictionary).duplicate(true)
	return snap


func _restore_campaign_state(cs: Node, snap: Dictionary) -> void:
	if cs == null or snap.is_empty():
		return
	for k in snap.keys():
		if k in cs:
			var v: Variant = snap[k]
			if v is Dictionary:
				cs.set(k, (v as Dictionary).duplicate(true))
			else:
				cs.set(k, v)
	if cs.has_method("apply_runtime_settings"):
		cs.call("apply_runtime_settings")


func _read_json_dict(path: String) -> Dictionary:
	var txt: String = _read_text_file(path)
	if txt.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


func _read_text_file(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var txt: String = f.get_as_text()
	f.close()
	return txt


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
