extends SceneTree

# Official QA Gate 8 Master Suite -- V3.6.0 Tactical Polish, 5-Weapon Animations, PBR & Cover AI
# Runs cleanly in BOTH Headless and Live Vulkan modes without hanging.
# Always restores CampaignState save file, disconnects all signals, frees temp nodes, and calls quit(code).
# Covers:
#   Suite 1: Pause/Menu Routing & Real World Pause (P0-1, P0-2, P1-2, BUG-13)
#   Suite 2: 100% Fixed Movement Joystick (P1-1)
#   Suite 3: AKM & RPD Recoil & Spring Recovery (P0-3)
#   Suite 4: 16-Clip fp_arms.glb & Per-Weapon Hold/Reload Binding + RPD Bipod (P1-3, P2-2)
#   Suite 5: Tree GLB Alpha-Mask & Bounds Integrity (P1-4 / BUG-07)
#   Suite 6: Weapon PBR Anti-Toy-Gun Validation (P1-5 / BUG-06)
#   Suite 7: Tactical Cover AI & Friendly Fire Tag (P0-4, P0-5, P1-6, P1-7)
#   Suite 8: Version & Static Cleanup (Zero Leaks / Orphan Node Delta == 0)

const SAVE_PATH: String = "user://cttn77_campaign_save.json"
const WEAPONS_JSON_PATH: String = "res://data/weapons.json"
const FP_ARMS_PATH: String = "res://assets/models/weapons/fp_arms.glb"
const SANDBOX_CHAPTER: String = "ch00_thao_truong"
const WATCHDOG_TIMEOUT_SEC: float = 110.0

const REQUIRED_16_CLIPS: Array[String] = [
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

const WEAPON_IDS: Array[String] = ["akm", "rpd", "b41", "m79", "k54"]
const WEAPON_GLB_PATHS: Dictionary = {
	"akm": "res://assets/models/weapons/akm_rifle.glb",
	"rpd": "res://assets/models/weapons/rpd_lmg.glb",
	"b41": "res://assets/models/weapons/b41_rpg7.glb",
	"m79": "res://assets/models/weapons/m79_launcher.glb",
	"k54": "res://assets/models/weapons/k54_pistol.glb",
}

const TREE_GLB_PATHS: Array[String] = [
	"res://assets/models/env/tree_dipterocarp.glb",
	"res://assets/models/env/tree_palm.glb",
	"res://assets/models/env/bamboo_cluster.glb",
]

const RUN_SHOT_SPEED_THRESHOLD: float = 1.9

var _passed: int = 0
var _failed: int = 0
var _finished: bool = false

# Telemetry counters (connected via named handlers and cleaned up on exit)
var _pause_toggle_count: int = 0
var _last_touch_move_vec: Vector2 = Vector2.ZERO
var _touch_move_events: int = 0

var _tracking_ai_shots: bool = false
var _tracked_battle: Node = null
var _squad_total_shots: int = 0
var _squad_run_shots: int = 0
var _squad_bad_tag_shots: int = 0
var _enemy_total_shots: int = 0
var _enemy_run_shots: int = 0
var _run_shot_samples: Array[String] = []


func _init() -> void:
	create_timer(WATCHDOG_TIMEOUT_SEC, true, false, true).timeout.connect(_on_watchdog_timeout)
	call_deferred("_run")


func _on_watchdog_timeout() -> void:
	if _finished:
		return
	_finished = true
	paused = false
	printerr("[TIMEOUT] test_wave8_v36_fixes exceeded %.0fs watchdog!" % WATCHDOG_TIMEOUT_SEC)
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


func _wait_sim_seconds(seconds: float) -> void:
	var target_phys: int = maxi(1, int(ceil(seconds * 60.0)))
	var t0_ms: int = Time.get_ticks_msec()
	for _i in range(target_phys):
		await physics_frame
		await process_frame
	var min_wall_ms: int = int(seconds * 1000.0)
	while Time.get_ticks_msec() - t0_ms < min_wall_ms:
		await process_frame


# ==============================================================================
# SIGNAL HANDLERS
# ==============================================================================

func _on_request_pause_toggle() -> void:
	_pause_toggle_count += 1


func _on_touch_move_vector(move_vec: Vector2, _is_sprinting: bool) -> void:
	_last_touch_move_vec = move_vec
	_touch_move_events += 1


func _on_weapon_fired(weapon_id: String, muzzle_pos: Vector3, _direction: Vector3, is_player: bool) -> void:
	if not _tracking_ai_shots or is_player:
		return
	if not is_instance_valid(_tracked_battle):
		return

	var best_squad: Node3D = null
	var best_squad_dist: float = 3.0
	var sq_arr_v: Variant = _tracked_battle.call("get_squad") if _tracked_battle.has_method("get_squad") else []
	if sq_arr_v is Array:
		var sq_arr: Array = sq_arr_v as Array
		for item in sq_arr:
			var sq: Node3D = item as Node3D
			if not is_instance_valid(sq) or not sq.is_inside_tree():
				continue
			if bool(sq.get("is_dead")):
				continue
			var d: float = sq.global_position.distance_to(muzzle_pos)
			if d < best_squad_dist:
				best_squad_dist = d
				best_squad = sq

	var best_enemy: Node3D = null
	var best_enemy_dist: float = 3.0
	var enemies: Array = _get_battle_enemies(_tracked_battle)
	for item_e in enemies:
		var en: Node3D = item_e as Node3D
		if not is_instance_valid(en) or not en.is_inside_tree():
			continue
		if bool(en.get("is_dead")):
			continue
		var de: float = en.global_position.distance_to(muzzle_pos)
		if de < best_enemy_dist:
			best_enemy_dist = de
			best_enemy = en

	if best_squad != null and (best_enemy == null or best_squad_dist <= best_enemy_dist):
		_squad_total_shots += 1
		if not weapon_id.begins_with("squad_"):
			_squad_bad_tag_shots += 1
		var vel_v: Variant = best_squad.get("velocity")
		var vel: Vector3 = vel_v as Vector3 if vel_v is Vector3 else Vector3.ZERO
		var hspd: float = Vector2(vel.x, vel.z).length()
		if hspd > RUN_SHOT_SPEED_THRESHOLD:
			_squad_run_shots += 1
			if _run_shot_samples.size() < 8:
				_run_shot_samples.append("squad(%s) wid=%s spd=%.2f" % [best_squad.name, weapon_id, hspd])
	elif best_enemy != null:
		_enemy_total_shots += 1
		var vel_ev: Variant = best_enemy.get("velocity")
		var vel_e: Vector3 = vel_ev as Vector3 if vel_ev is Vector3 else Vector3.ZERO
		var hspd_e: float = Vector2(vel_e.x, vel_e.z).length()
		if hspd_e > RUN_SHOT_SPEED_THRESHOLD:
			_enemy_run_shots += 1
			if _run_shot_samples.size() < 8:
				_run_shot_samples.append("enemy(%s) wid=%s spd=%.2f" % [best_enemy.name, weapon_id, hspd_e])


# ==============================================================================
# MAIN TEST ENTRY
# ==============================================================================

func _run() -> void:
	var is_headless: bool = (DisplayServer.get_name() == "headless")
	print("=== QA GATE 8: V3.6.0 TACTICAL POLISH, ANIMATIONS, PBR & COVER AI (headless=%s) ===" % str(is_headless))

	# Snapshot original CampaignState save file so PauseAndSettingsUI.close_panel() never dirties user save
	var had_orig_save: bool = FileAccess.file_exists(SAVE_PATH)
	var orig_save_bytes: PackedByteArray = _read_file_bytes(SAVE_PATH) if had_orig_save else PackedByteArray()

	var eb: Node = root.get_node_or_null("EventBus")
	var cs: Node = root.get_node_or_null("CampaignState")
	var catalog: Node = root.get_node_or_null("DataCatalog")
	var dlc: Node = root.get_node_or_null("DLCManager")
	var audio: Node = root.get_node_or_null("AudioManager")

	var orig_mouse_mode: Input.MouseMode = Input.mouse_mode
	var orig_touch_pref: bool = true
	if cs != null and "show_touch_controls" in cs:
		orig_touch_pref = bool(cs.get("show_touch_controls"))

	if dlc != null and dlc.has_method("set_auto_refresh_enabled"):
		dlc.call("set_auto_refresh_enabled", false)

	if catalog != null and catalog.has_method("reload_all"):
		catalog.call("reload_all")

	if eb != null:
		if eb.has_signal("request_pause_toggle"):
			eb.connect("request_pause_toggle", _on_request_pause_toggle)
		if eb.has_signal("touch_move_vector"):
			eb.connect("touch_move_vector", _on_touch_move_vector)
		if eb.has_signal("weapon_fired"):
			eb.connect("weapon_fired", _on_weapon_fired)

	await _wait_frames(3)
	var orphan_baseline: int = Node.get_orphan_node_ids().size()

	var main_node: Node = null
	var temp_nodes: Array[Node] = []

	_assert(eb != null and cs != null and catalog != null, "Core autoloads (EventBus, CampaignState, DataCatalog) active")

	# Instantiate Main.tscn directly under root so root.push_input(...) exercises real Godot routing
	var main_ps: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	main_node = main_ps.instantiate() if main_ps != null else null
	_assert(main_node != null, "Loaded and instantiated res://scenes/Main.tscn")
	if main_node == null:
		await _finish_and_quit(eb, cs, dlc, audio, main_node, temp_nodes, had_orig_save, orig_save_bytes, orig_touch_pref, orig_mouse_mode, orphan_baseline)
		return

	root.add_child(main_node)
	await _wait_frames(4)

	# --------------------------------------------------------------------------
	# SUITE 1 -- PAUSE / MENU ROUTING & REAL WORLD PAUSE (P0-1, P0-2, P1-2)
	# --------------------------------------------------------------------------
	print("[1/8] Suite 1: Pause/Menu Routing & Real World Pause...")
	var battle: Node = main_node.call("start_chapter_direct", SANDBOX_CHAPTER) as Node
	await _wait_frames(6)
	_assert(battle != null, "Started %s via Main.start_chapter_direct" % SANDBOX_CHAPTER)

	if battle != null:
		if cs != null and "show_touch_controls" in cs:
			cs.set("show_touch_controls", true)
		var touch: Control = battle.call("get_touch_controls") as Control
		var hud: Control = battle.call("get_hud") as Control
		var player: Node3D = battle.call("get_player") as Node3D
		var pause_ui: Control = _get_pause_ui(battle)

		if touch != null:
			touch.visible = true
			if touch.has_method("apply_hud_layout"):
				touch.call("apply_hud_layout")
		await _wait_frames(3)

		_assert(
			touch != null and touch.mouse_filter == Control.MOUSE_FILTER_IGNORE,
			"TouchControlsOverlay.mouse_filter == MOUSE_FILTER_IGNORE (got %s)" % (str(touch.mouse_filter) if touch != null else "null")
		)
		_assert(
			battle.process_mode == Node.PROCESS_MODE_PAUSABLE,
			"BattleLevel.process_mode == PROCESS_MODE_PAUSABLE (got %d)" % int(battle.process_mode)
		)

		var pause_rect: Rect2 = hud.call("get_pause_button_rect") as Rect2 if (hud != null and hud.has_method("get_pause_button_rect")) else Rect2()
		_assert(pause_rect.size.x > 10.0 and pause_rect.size.y > 10.0, "TacticalHUD pause button rect valid (%.0fx%.0f)" % [pause_rect.size.x, pause_rect.size.y])
		var pause_screen: Vector2 = hud.get_global_transform_with_canvas() * pause_rect.get_center() if hud != null else Vector2.ZERO

		# 1a. Real ScreenTouch (press + release) routed through root.push_input(...)
		OS.delay_msec(250)
		_push_touch(0, true, pause_screen)
		await _wait_frames(1)
		_push_touch(0, false, pause_screen)
		await _wait_frames(3)
		var pause_vis_touch: bool = is_instance_valid(pause_ui) and pause_ui.is_visible_in_tree()
		_assert(paused and pause_vis_touch, "ScreenTouch at pause button via root.push_input opens pause (paused=%s, ui_visible=%s)" % [str(paused), str(pause_vis_touch)])

		# 1b. While paused, verify world and actors truly stop processing and cannot move
		if not paused and battle.has_method("toggle_pause"):
			battle.call("toggle_pause")
			await _wait_frames(2)

		if player != null:
			_assert(not player.can_process(), "While paused, PlayerController.can_process() == false")
		_assert(not battle.can_process(), "While paused, BattleLevel.can_process() == false")

		var sq_all_paused: bool = true
		var sq_count: int = 0
		var sq_list_v: Variant = battle.call("get_squad") if battle.has_method("get_squad") else []
		if sq_list_v is Array:
			var sq_list: Array = sq_list_v as Array
			for sq_item in sq_list:
				var sq_n: Node = sq_item as Node
				if is_instance_valid(sq_n):
					sq_count += 1
					if sq_n.can_process():
						sq_all_paused = false
		_assert(sq_count > 0 and sq_all_paused, "While paused, all %d squad members have can_process() == false" % sq_count)

		var en_all_paused: bool = true
		var en_list: Array = _get_battle_enemies(battle)
		for en_item in en_list:
			var en_n: Node = en_item as Node
			if is_instance_valid(en_n) and en_n.can_process():
				en_all_paused = false
		_assert(en_list.size() > 0 and en_all_paused, "While paused, all %d spawned enemies have can_process() == false" % en_list.size())

		if player != null:
			var pos_before: Vector3 = player.global_position
			var has_fwd_action: bool = InputMap.has_action("move_forward")
			if has_fwd_action:
				Input.action_press("move_forward")
			if player.has_method("set_simulated_input"):
				player.call("set_simulated_input", Vector2(0.0, 1.0), true, false, false, false)
			for _pf in range(10):
				await physics_frame
			var moved_m: float = player.global_position.distance_to(pos_before)
			if has_fwd_action:
				Input.action_release("move_forward")
			if player.has_method("clear_simulated_input"):
				player.call("clear_simulated_input")
			_assert(moved_m < 0.01, "Advancing 10 physics frames with forward input while paused moved player %.5fm (< 0.01m)" % moved_m)

		# 1c. Verify PauseAndSettingsUI control guide does NOT contain "Truot" (BUG-13)
		if is_instance_valid(pause_ui):
			var all_texts: Array[String] = []
			_collect_label_texts(pause_ui, all_texts)
			var joined_lower: String = " | ".join(all_texts).to_lower()
			var has_guide: bool = joined_lower.contains("hướng dẫn") or joined_lower.contains("wasd")
			var has_slide_word: bool = joined_lower.contains("trượt")
			_assert(has_guide and not has_slide_word, "PauseAndSettingsUI control guide present (%s) and does NOT contain 'Trượt' (found=%s)" % [str(has_guide), str(has_slide_word)])
		else:
			_assert(false, "PauseAndSettingsUI instance missing for BUG-13 control guide check")

		# 1d. Close pause via pause_menu ESC action or resume button
		OS.delay_msec(250)
		var close_method: String = "none"
		var esc_down: InputEventKey = InputEventKey.new()
		esc_down.keycode = KEY_ESCAPE
		esc_down.physical_keycode = KEY_ESCAPE
		esc_down.pressed = true
		esc_down.echo = false
		root.push_input(esc_down)
		await _wait_frames(2)
		var esc_up: InputEventKey = InputEventKey.new()
		esc_up.keycode = KEY_ESCAPE
		esc_up.physical_keycode = KEY_ESCAPE
		esc_up.pressed = false
		root.push_input(esc_up)
		await _wait_frames(2)
		if not paused:
			close_method = "ESC KEY_ESCAPE"
		elif InputMap.has_action("pause_menu"):
			var act_ev: InputEventAction = InputEventAction.new()
			act_ev.action = &"pause_menu"
			act_ev.pressed = true
			root.push_input(act_ev)
			await _wait_frames(2)
			var act_up: InputEventAction = InputEventAction.new()
			act_up.action = &"pause_menu"
			act_up.pressed = false
			root.push_input(act_up)
			await _wait_frames(2)
			if not paused:
				close_method = "pause_menu action"

		if paused and is_instance_valid(pause_ui):
			var btn_resume: Button = _find_button_containing(pause_ui, "TIẾP TỤC")
			if btn_resume != null:
				btn_resume.emit_signal("pressed")
				await _wait_frames(2)
				if not paused:
					close_method = "resume button"
		_assert(not paused and (close_method == "ESC KEY_ESCAPE" or close_method == "pause_menu action"), "Closed pause cleanly via ESC/pause_menu -> paused == false (via %s)" % close_method)

		# 1e. Real MouseButton (device = 0, MOUSE_BUTTON_LEFT) via root.push_input opens pause
		if paused and is_instance_valid(pause_ui) and pause_ui.has_method("close_panel"):
			pause_ui.call("close_panel")
			await _wait_frames(2)
		if paused:
			paused = false
			await _wait_frames(1)

		if not is_headless:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		OS.delay_msec(250)
		_push_mouse_motion(0, pause_screen)
		_push_mouse_button(0, MOUSE_BUTTON_LEFT, true, pause_screen)
		await _wait_frames(1)
		_push_mouse_button(0, MOUSE_BUTTON_LEFT, false, pause_screen)
		await _wait_frames(3)
		var pause_vis_mouse: bool = is_instance_valid(pause_ui) and pause_ui.is_visible_in_tree()
		_assert(paused and pause_vis_mouse, "Real MouseButton(device=0) at pause center opens pause (paused=%s, ui_visible=%s)" % [str(paused), str(pause_vis_mouse)])

		# Close cleanly before paired touch+emulated mouse test
		if is_instance_valid(pause_ui) and pause_ui.has_method("close_panel"):
			pause_ui.call("close_panel")
		if paused:
			paused = false
		await _wait_frames(3)

		# 1f. Paired ScreenTouch + MouseButton(DEVICE_ID_EMULATION) opens pause EXACTLY ONCE
		OS.delay_msec(250)
		_pause_toggle_count = 0
		_push_touch(0, true, pause_screen)
		_push_mouse_button(InputEvent.DEVICE_ID_EMULATION, MOUSE_BUTTON_LEFT, true, pause_screen)
		await _wait_frames(1)
		_push_touch(0, false, pause_screen)
		_push_mouse_button(InputEvent.DEVICE_ID_EMULATION, MOUSE_BUTTON_LEFT, false, pause_screen)
		await _wait_frames(3)
		_assert(
			paused and _pause_toggle_count == 1,
			"ScreenTouch + MouseButton(DEVICE_ID_EMULATION) opens pause EXACTLY ONCE (paused=%s, toggles=%d)" % [str(paused), _pause_toggle_count]
		)

		# 1g. Verify "VE MENU CHINH" cleanly returns to Main Menu
		if (not paused or not (is_instance_valid(pause_ui) and pause_ui.is_visible_in_tree())) and is_instance_valid(pause_ui) and pause_ui.has_method("open_pause"):
			paused = true
			pause_ui.call("open_pause", true)
			await _wait_frames(2)

		var btn_menu: Button = _find_button_containing(pause_ui, "VỀ MENU CHÍNH") if is_instance_valid(pause_ui) else null
		_assert(btn_menu != null, "PauseAndSettingsUI exposes 'VỀ MENU CHÍNH' button")
		if btn_menu != null:
			btn_menu.emit_signal("pressed")
			await _wait_frames(4)
		var main_menu: Control = main_node.call("get_main_menu") as Control
		var active_after_menu: Node = main_node.call("get_active_battle") as Node
		_assert(
			not paused and active_after_menu == null and main_menu != null and main_menu.is_visible_in_tree(),
			"'VỀ MENU CHÍNH' returned cleanly to MainMenuScene (paused=%s, battle=%s)" % [str(paused), str(active_after_menu)]
		)

	# --------------------------------------------------------------------------
	# SUITE 2 -- 100% FIXED MOVEMENT JOYSTICK (P1-1)
	# --------------------------------------------------------------------------
	print("[2/8] Suite 2: 100% Fixed Movement Joystick...")
	battle = main_node.call("start_chapter_direct", SANDBOX_CHAPTER) as Node
	await _wait_frames(6)
	_assert(battle != null, "Re-entered %s for Suites 2, 3 & 7" % SANDBOX_CHAPTER)

	if battle != null:
		if cs != null and "show_touch_controls" in cs:
			cs.set("show_touch_controls", true)
		var touch2: Control = battle.call("get_touch_controls") as Control
		if touch2 != null:
			touch2.visible = true
			if touch2.has_method("apply_hud_layout"):
				touch2.call("apply_hud_layout")
			if touch2.has_method("reset_all_touches"):
				touch2.call("reset_all_touches")
		await _wait_frames(3)

		if touch2 != null:
			var joy_home: Vector2 = touch2.get("_joystick_home") as Vector2
			var joy_radius: float = float(touch2.get("_joystick_radius"))
			_assert(joy_radius >= 30.0, "TouchControlsOverlay _joystick_radius valid (%.1f px, home=%s)" % [joy_radius, str(joy_home)])

			_last_touch_move_vec = Vector2.ZERO
			_touch_move_events = 0
			var inside_local: Vector2 = joy_home + Vector2(30.0, -20.0)
			var inside_screen: Vector2 = touch2.get_global_transform_with_canvas() * inside_local
			_push_touch(2, true, inside_screen)
			await _wait_frames(2)

			var joy_center_in: Vector2 = touch2.get("_joystick_center") as Vector2
			var joy_vec_in: Vector2 = touch2.get("_joystick_vector") as Vector2
			var joy_active_in: bool = bool(touch2.get("_joystick_active"))
			var move_len: float = maxf(joy_vec_in.length(), _last_touch_move_vec.length())
			_assert(
				joy_center_in.distance_to(joy_home) < 0.5,
				"Touch at home+(30,-20) keeps joystick center anchored (drift=%.3f px)" % joy_center_in.distance_to(joy_home)
			)
			_assert(
				joy_active_in and move_len > 0.1,
				"Touch at home+(30,-20) activates movement immediately (active=%s, len=%.3f, events=%d)" % [str(joy_active_in), move_len, _touch_move_events]
			)

			# Release inside touch
			_push_touch(2, false, inside_screen)
			await _wait_frames(2)

			# Touch far outside ring at upper-left (40, 40)
			var oob_local: Vector2 = Vector2(40.0, 40.0)
			var oob_screen: Vector2 = touch2.get_global_transform_with_canvas() * oob_local
			_push_touch(3, true, oob_screen)
			await _wait_frames(2)
			var joy_active_oob: bool = bool(touch2.get("_joystick_active"))
			var joy_center_oob: Vector2 = touch2.get("_joystick_center") as Vector2
			_assert(
				not joy_active_oob and joy_center_oob.distance_to(joy_home) < 0.5,
				"Touch at upper-left (40,40) does NOT activate or move joystick (active=%s, drift=%.3f px)" % [str(joy_active_oob), joy_center_oob.distance_to(joy_home)]
			)
			_push_touch(3, false, oob_screen)
			if touch2.has_method("reset_all_touches"):
				touch2.call("reset_all_touches")
			await _wait_frames(2)
		else:
			_assert(false, "TouchControlsOverlay missing in Suite 2")

	# --------------------------------------------------------------------------
	# SUITE 3 -- AKM & RPD RECOIL & SPRING RECOVERY (P0-3)
	# --------------------------------------------------------------------------
	print("[3/8] Suite 3: AKM & RPD Recoil & Spring Recovery...")
	var w_json_text: String = _read_text_file(WEAPONS_JSON_PATH)
	var w_parsed: Variant = JSON.parse_string(w_json_text)
	var w_root: Dictionary = w_parsed as Dictionary if w_parsed is Dictionary else {}
	var weapons_map: Dictionary = w_root.get("weapons", {}) as Dictionary if w_root.get("weapons", null) is Dictionary else {}
	var akm_cfg: Dictionary = weapons_map.get("akm", {}) as Dictionary if weapons_map.get("akm", null) is Dictionary else {}
	var rpd_cfg: Dictionary = weapons_map.get("rpd", {}) as Dictionary if weapons_map.get("rpd", null) is Dictionary else {}

	var akm_rp: float = float(akm_cfg.get("recoil_pitch", 99.0))
	var rpd_rp: float = float(rpd_cfg.get("recoil_pitch", 99.0))
	var akm_kz: float = float(akm_cfg.get("kick_z", 99.0))
	var rpd_kz: float = float(rpd_cfg.get("kick_z", 99.0))
	_assert(akm_rp <= 1.0, "weapons.json akm.recoil_pitch <= 1.0 (got %.3f)" % akm_rp)
	_assert(rpd_rp <= 1.1, "weapons.json rpd.recoil_pitch <= 1.1 (got %.3f)" % rpd_rp)
	_assert(akm_kz <= 0.025, "weapons.json akm.kick_z <= 0.025 (got %.4f)" % akm_kz)
	_assert(rpd_kz <= 0.025, "weapons.json rpd.kick_z <= 0.025 (got %.4f)" % rpd_kz)

	if battle != null:
		var player3: Node3D = battle.call("get_player") as Node3D
		if player3 != null and player3.has_method("_on_weapon_recoil_kick"):
			var head_pivot: Node3D = player3.get("head_pivot") as Node3D
			var cam3: Camera3D = player3.call("get_camera") as Camera3D if player3.has_method("get_camera") else null
			var akm_yaw: float = float(akm_cfg.get("recoil_yaw", 0.35)) * float(akm_cfg.get("recoil_right_bias", 0.25))
			var rpd_yaw: float = float(rpd_cfg.get("recoil_yaw", 0.45)) * float(rpd_cfg.get("recoil_right_bias", 0.20))

			# 3a. 10 AKM kicks at 600 RPM (~6 physics frames/shot)
			_keep_player_healthy(player3)
			if head_pivot != null:
				head_pivot.rotation.x = 0.0
			await _wait_frames(4)
			var akm_base_pitch: float = _read_player_pitch_deg(head_pivot, cam3)
			var akm_peak_rise: float = 0.0
			for _s in range(10):
				_keep_player_healthy(player3)
				player3.call("_on_weapon_recoil_kick", akm_rp, akm_yaw)
				for _f in range(6):
					await physics_frame
					await process_frame
					var cur_rise: float = _read_player_pitch_deg(head_pivot, cam3) - akm_base_pitch
					if cur_rise > akm_peak_rise:
						akm_peak_rise = cur_rise
			await _wait_sim_seconds(0.85)
			var akm_end_rise: float = _read_player_pitch_deg(head_pivot, cam3) - akm_base_pitch
			var akm_recov_ratio: float = (akm_peak_rise - akm_end_rise) / maxf(akm_peak_rise, 0.001)
			_assert(
				akm_peak_rise > 0.5 and akm_peak_rise < 12.0,
				"AKM 10-shot burst peak pitch rise < 12.0 deg (got %.2f deg, was 24.5 deg)" % akm_peak_rise
			)
			_assert(
				akm_peak_rise > 0.5 and akm_recov_ratio >= 0.45,
				"AKM pitch recovered >= 45%% after 0.85s (peak=%.2f deg, end=%.2f deg, recovered=%.1f%%)" % [akm_peak_rise, akm_end_rise, akm_recov_ratio * 100.0]
			)

			# 3b. 15 RPD kicks at ~650 RPM (~5 physics frames/shot)
			_keep_player_healthy(player3)
			await _wait_sim_seconds(0.35)
			if head_pivot != null:
				head_pivot.rotation.x = 0.0
			await _wait_frames(4)
			var rpd_base_pitch: float = _read_player_pitch_deg(head_pivot, cam3)
			var rpd_peak_rise: float = 0.0
			for _sr in range(15):
				_keep_player_healthy(player3)
				player3.call("_on_weapon_recoil_kick", rpd_rp, rpd_yaw)
				for _fr in range(5):
					await physics_frame
					await process_frame
					var cur_rise_r: float = _read_player_pitch_deg(head_pivot, cam3) - rpd_base_pitch
					if cur_rise_r > rpd_peak_rise:
						rpd_peak_rise = cur_rise_r
			await _wait_sim_seconds(0.85)
			var rpd_end_rise: float = _read_player_pitch_deg(head_pivot, cam3) - rpd_base_pitch
			var rpd_recov_ratio: float = (rpd_peak_rise - rpd_end_rise) / maxf(rpd_peak_rise, 0.001)
			_assert(
				rpd_peak_rise > 0.5 and rpd_peak_rise < 16.0,
				"RPD 15-shot burst peak pitch rise < 16.0 deg (got %.2f deg, was 42.75 deg)" % rpd_peak_rise
			)
			_assert(
				rpd_peak_rise > 0.5 and rpd_recov_ratio >= 0.45,
				"RPD pitch recovered >= 45%% after 0.85s (peak=%.2f deg, end=%.2f deg, recovered=%.1f%%)" % [rpd_peak_rise, rpd_end_rise, rpd_recov_ratio * 100.0]
			)
		else:
			_assert(false, "PlayerController missing _on_weapon_recoil_kick for Suite 3")

	# --------------------------------------------------------------------------
	# SUITE 4 -- 16-CLIP FP_ARMS.GLB & PER-WEAPON HOLD/RELOAD BINDING (P1-3, P2-2)
	# --------------------------------------------------------------------------
	print("[4/8] Suite 4: 16-Clip fp_arms.glb, Per-Weapon Binding & RPD Bipod...")
	var arms_ps: PackedScene = load(FP_ARMS_PATH) as PackedScene
	var arms_inst: Node = arms_ps.instantiate() if arms_ps != null else null
	var arms_ap: AnimationPlayer = _find_node_by_class(arms_inst, "AnimationPlayer") as AnimationPlayer if arms_inst != null else null
	_assert(arms_ap != null, "fp_arms.glb loads with valid AnimationPlayer")
	if arms_ap != null:
		var raw_list: PackedStringArray = arms_ap.get_animation_list()
		var missing_clips: Array[String] = []
		for clip_name in REQUIRED_16_CLIPS:
			var found_clip: bool = false
			for raw_n in raw_list:
				if raw_n == clip_name or raw_n.ends_with("/" + clip_name):
					found_clip = true
					break
			if not found_clip:
				missing_clips.append(clip_name)
		_assert(
			missing_clips.is_empty(),
			"fp_arms.glb contains all 16 required clips (missing=%s)" % str(missing_clips)
		)
	if arms_inst != null:
		arms_inst.queue_free()

	var stage4: Node3D = Node3D.new()
	stage4.name = "QAWave8AnimStage"
	root.add_child(stage4)
	temp_nodes.append(stage4)

	var anim_script: GDScript = load("res://gameplay/FPViewmodelAnimator.gd") as GDScript
	var anim: Node3D = anim_script.new() as Node3D if anim_script != null else null
	_assert(anim != null, "Instantiated FPViewmodelAnimator")
	if anim != null:
		stage4.add_child(anim)
		await _wait_frames(2)
		var has_clip_getter: bool = anim.has_method("get_active_clip_key")
		_assert(has_clip_getter, "FPViewmodelAnimator exposes get_active_clip_key()")

		var skel: Skeleton3D = anim.call("get_skeleton") as Skeleton3D if anim.has_method("get_skeleton") else null
		var vm_ap: AnimationPlayer = anim.call("get_animation_player") as AnimationPlayer if anim.has_method("get_animation_player") else null
		var hl_idx: int = skel.find_bone("hand_l") if skel != null else -1
		var hr_idx: int = skel.find_bone("hand_r") if skel != null else -1
		_assert(skel != null and hl_idx >= 0 and hr_idx >= 0, "FPViewmodelAnimator skeleton exposes hand_l (%d) and hand_r (%d)" % [hl_idx, hr_idx])

		var akm_hl: Vector3 = Vector3.ZERO
		var akm_hr: Vector3 = Vector3.ZERO
		var k54_hl: Vector3 = Vector3.ZERO
		var k54_hr: Vector3 = Vector3.ZERO

		for wid in WEAPON_IDS:
			var w_path: String = str(WEAPON_GLB_PATHS.get(wid, ""))
			var w_ps: PackedScene = load(w_path) as PackedScene
			var w_inst: Node3D = w_ps.instantiate() as Node3D if w_ps != null else null
			if w_inst != null:
				stage4.add_child(w_inst)

			if wid == "rpd" and w_inst != null:
				var bipod_node: Node3D = w_inst.find_child("Bipod", true, false) as Node3D
				_assert(bipod_node != null, "rpd_lmg.glb contains Bipod node")
				if bipod_node != null:
					var rest_pos: Vector3 = bipod_node.position
					_assert(rest_pos.y > -0.15, "rpd_lmg.glb Bipod rest position.y > -0.15 (got %.4f)" % rest_pos.y)
					anim.call("bind_weapon", "rpd", w_inst, false, GameConstants.FireMode.AUTO)
					for _bp in range(12):
						anim.call("update_animation", 0.08, {
							"weapon_id": "rpd",
							"stance": GameConstants.Stance.PRONE,
							"is_mounted": true,
							"is_reloading": false,
							"is_sprinting": false,
						})
					var deployed_val: float = float(anim.get("_bipod_deploy"))
					var shift_dist: float = bipod_node.position.distance_to(rest_pos)
					var rot_x_deg: float = rad_to_deg(bipod_node.rotation.x)
					_assert(
						deployed_val >= 0.90 and shift_dist < 0.05 and absf(rot_x_deg - 90.0) < 12.0,
						"RPD Bipod pivots +90 deg in place on deploy (deploy=%.2f, rot_x=%.1f deg, pos_shift=%.4fm)" % [deployed_val, rot_x_deg, shift_dist]
					)

			anim.call("bind_weapon", wid, w_inst, false, GameConstants.FireMode.AUTO)
			anim.call("update_animation", 0.02, {
				"weapon_id": wid,
				"is_reloading": false,
				"is_sprinting": false,
				"stance": GameConstants.Stance.STANDING,
			})
			if vm_ap != null:
				vm_ap.advance(0.25)
			await _wait_frames(2)

			var hold_key: String = str(anim.call("get_active_clip_key")) if has_clip_getter else str(anim.get("_active_clip_key"))
			_assert(hold_key == "hold_" + wid, "bind_weapon('%s') activates clip 'hold_%s' (got '%s')" % [wid, wid, hold_key])

			if skel != null and hl_idx >= 0 and hr_idx >= 0:
				if wid == "akm":
					akm_hl = skel.get_bone_global_pose(hl_idx).origin
					akm_hr = skel.get_bone_global_pose(hr_idx).origin
				elif wid == "k54":
					k54_hl = skel.get_bone_global_pose(hl_idx).origin
					k54_hr = skel.get_bone_global_pose(hr_idx).origin

			anim.call("update_animation", 0.05, {
				"weapon_id": wid,
				"is_reloading": true,
				"reload_progress": 0.5,
				"reload_duration": 2.0,
			})
			if vm_ap != null:
				vm_ap.advance(0.05)
			await _wait_frames(1)

			var reload_key: String = str(anim.call("get_active_clip_key")) if has_clip_getter else str(anim.get("_active_clip_key"))
			_assert(reload_key == "reload_" + wid, "update_animation(reload) for '%s' activates 'reload_%s' (got '%s')" % [wid, wid, reload_key])

			if w_inst != null:
				anim.call("bind_weapon", "", null)
				if w_inst.get_parent() != null:
					w_inst.get_parent().remove_child(w_inst)
				w_inst.queue_free()

		var sep_l: float = akm_hl.distance_to(k54_hl)
		var sep_r: float = akm_hr.distance_to(k54_hr)
		_assert(
			maxf(sep_l, sep_r) > 0.05,
			"AKM vs K54 hand bone poses differ > 0.05m (hand_l=%.4fm, hand_r=%.4fm)" % [sep_l, sep_r]
		)

	stage4.get_parent().remove_child(stage4)
	stage4.queue_free()
	temp_nodes.erase(stage4)
	await _wait_frames(2)

	# --------------------------------------------------------------------------
	# SUITE 5 -- TREE GLB ALPHA-MASK & BOUNDS INTEGRITY (P1-4 / BUG-07)
	# --------------------------------------------------------------------------
	print("[5/8] Suite 5: Tree GLB Alpha-Mask & Bounds Integrity...")
	for tree_path in TREE_GLB_PATHS:
		var gltf: Dictionary = _parse_glb_json(tree_path)
		var fname: String = tree_path.get_file()
		_assert(not gltf.is_empty(), "Parsed glTF JSON for %s" % fname)
		if gltf.is_empty():
			continue

		var mats: Array = gltf.get("materials", []) as Array if gltf.get("materials", null) is Array else []
		var foliage_cnt: int = 0
		var foliage_ok: bool = true
		var bark_ok: bool = true
		for m_v in mats:
			if not (m_v is Dictionary):
				continue
			var mat: Dictionary = m_v as Dictionary
			var mname: String = str(mat.get("name", ""))
			var mlow: String = mname.to_lower()
			var pbr: Dictionary = mat.get("pbrMetallicRoughness", {}) as Dictionary if mat.get("pbrMetallicRoughness", null) is Dictionary else {}
			if mlow.contains("leaf") or mlow.contains("frond") or mlow.contains("foliage"):
				foliage_cnt += 1
				var amode: String = str(mat.get("alphaMode", "OPAQUE"))
				var ds: bool = bool(mat.get("doubleSided", false))
				if amode != "MASK" or not ds:
					foliage_ok = false
					printerr("    [DETAIL] %s mat '%s': alphaMode=%s doubleSided=%s" % [fname, mname, amode, str(ds)])
			if mlow.contains("bark") and pbr.has("roughnessFactor"):
				var rf: float = float(pbr.get("roughnessFactor", 1.0))
				if rf > 1.0:
					bark_ok = false
					printerr("    [DETAIL] %s bark mat '%s': roughnessFactor=%.3f" % [fname, mname, rf])
		_assert(foliage_cnt > 0 and foliage_ok, "%s foliage materials (%d) all alphaMode=='MASK' & doubleSided==true" % [fname, foliage_cnt])
		_assert(bark_ok, "%s bark material roughnessFactor <= 1.0" % fname)

		if fname == "tree_dipterocarp.glb":
			var bounds: Dictionary = _measure_gltf_bark_vs_foliage_max_y(gltf)
			var has_bark: bool = bool(bounds.get("has_bark", false))
			var has_fol: bool = bool(bounds.get("has_foliage", false))
			var bark_y: float = float(bounds.get("bark_max_y", 0.0))
			var fol_y: float = float(bounds.get("foliage_max_y", 0.0))
			_assert(
				has_bark and has_fol and fol_y > bark_y + 1.0,
				"tree_dipterocarp.glb foliage max Y (%.2fm) > bark max Y (%.2fm) + 1.0m" % [fol_y, bark_y]
			)

	if battle != null:
		var lb5: Node = battle.call("get_level_builder") as Node
		if lb5 != null and lb5.has_method("_is_alpha_foliage_material"):
			var rejected_tokens: Array[String] = []
			for tok in ["leaves", "canopy", "crown", "branch"]:
				var test_mat: StandardMaterial3D = StandardMaterial3D.new()
				test_mat.resource_name = "TestMat_" + tok
				test_mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
				var accepted: bool = bool(lb5.call("_is_alpha_foliage_material", test_mat, true, "res://assets/models/env/tree_dipterocarp.glb"))
				if not accepted:
					rejected_tokens.append(tok)
			_assert(rejected_tokens.is_empty(), "LevelBuilder._is_alpha_foliage_material accepts leaves/canopy/crown/branch (rejected=%s)" % str(rejected_tokens))

	# --------------------------------------------------------------------------
	# SUITE 6 -- WEAPON PBR ANTI-TOY-GUN VALIDATION (P1-5 / BUG-06)
	# --------------------------------------------------------------------------
	print("[6/8] Suite 6: Weapon PBR Anti-Toy-Gun Validation...")
	for wid6 in WEAPON_IDS:
		var wp6: String = str(WEAPON_GLB_PATHS.get(wid6, ""))
		var wfname: String = wp6.get_file()
		var wgltf: Dictionary = _parse_glb_json(wp6)
		_assert(not wgltf.is_empty(), "Parsed glTF JSON for %s" % wfname)
		if wgltf.is_empty():
			continue

		var wmats: Array = wgltf.get("materials", []) as Array if wgltf.get("materials", null) is Array else []
		var wtexs: Array = wgltf.get("textures", []) as Array if wgltf.get("textures", null) is Array else []
		var wimgs: Array = wgltf.get("images", []) as Array if wgltf.get("images", null) is Array else []
		var mr_count: int = 0
		var bad_mimes: Array[String] = []
		var found_rpd_gunmetal: bool = false
		var rpd_gunmetal_met: float = 1.0
		var found_rpd_drum: bool = false
		var rpd_drum_met: float = 1.0

		for wm_v in wmats:
			if not (wm_v is Dictionary):
				continue
			var wm: Dictionary = wm_v as Dictionary
			var wm_name: String = str(wm.get("name", ""))
			var wpbr: Dictionary = wm.get("pbrMetallicRoughness", {}) as Dictionary if wm.get("pbrMetallicRoughness", null) is Dictionary else {}
			if wpbr.has("metallicRoughnessTexture") and wpbr["metallicRoughnessTexture"] is Dictionary:
				var mrt: Dictionary = wpbr["metallicRoughnessTexture"] as Dictionary
				var tidx: int = int(mrt.get("index", -1))
				if tidx >= 0 and tidx < wtexs.size() and wtexs[tidx] is Dictionary:
					var sidx: int = int((wtexs[tidx] as Dictionary).get("source", -1))
					if sidx >= 0 and sidx < wimgs.size() and wimgs[sidx] is Dictionary:
						mr_count += 1
						var mime: String = str((wimgs[sidx] as Dictionary).get("mimeType", ""))
						if mime != "image/png":
							bad_mimes.append("%s:%s" % [wm_name, mime])

			if wid6 == "rpd":
				if wm_name == "RPD_Gunmetal":
					found_rpd_gunmetal = true
					rpd_gunmetal_met = float(wpbr.get("metallicFactor", 1.0))
				elif wm_name == "RPD_DrumOlive":
					found_rpd_drum = true
					rpd_drum_met = float(wpbr.get("metallicFactor", 1.0))

		_assert(
			mr_count > 0 and bad_mimes.is_empty(),
			"%s metallicRoughnessTextures (%d) are all lossless image/png (bad=%s)" % [wfname, mr_count, str(bad_mimes)]
		)
		if wid6 == "rpd":
			_assert(found_rpd_gunmetal and rpd_gunmetal_met <= 0.70, "rpd_lmg RPD_Gunmetal metallicFactor <= 0.70 (found=%s, val=%.3f)" % [str(found_rpd_gunmetal), rpd_gunmetal_met])
			_assert(found_rpd_drum and rpd_drum_met <= 0.40, "rpd_lmg RPD_DrumOlive metallicFactor <= 0.40 (found=%s, val=%.3f)" % [str(found_rpd_drum), rpd_drum_met])

	# --------------------------------------------------------------------------
	# SUITE 7 -- TACTICAL COVER AI & FRIENDLY FIRE TAG (P0-4, P0-5, P1-6, P1-7)
	# --------------------------------------------------------------------------
	print("[7/8] Suite 7: Tactical Cover AI & Friendly Fire Tag...")
	if battle != null:
		var hud7: Control = battle.call("get_hud") as Control
		var player7: Node3D = battle.call("get_player") as Node3D
		var lb7: Node = battle.call("get_level_builder") as Node

		# 7a. TacticalHUD ignores "squad_akm" gunfire ping (is_player=false) while keeping real enemy pings
		if hud7 != null and eb != null:
			var pings_v: Variant = hud7.get("_gunfire_pings")
			var before_pings: int = (pings_v as Array).size() if pings_v is Array else -1
			if before_pings >= 8 and pings_v is Array:
				(pings_v as Array).pop_front()
				before_pings = (pings_v as Array).size()
			eb.emit_signal("weapon_fired", "squad_akm", Vector3(12.0, 1.5, -18.0), Vector3.FORWARD, false)
			var after_squad_v: Variant = hud7.get("_gunfire_pings")
			var after_squad: int = (after_squad_v as Array).size() if after_squad_v is Array else -1
			_assert(
				before_pings >= 0 and after_squad == before_pings,
				"TacticalHUD ignores 'squad_akm' (is_player=false) for red enemy compass pings (before=%d, after=%d)" % [before_pings, after_squad]
			)

			eb.emit_signal("weapon_fired", "akm", Vector3(-18.0, 1.5, -24.0), Vector3.BACK, false)
			var after_enemy_v: Variant = hud7.get("_gunfire_pings")
			var after_enemy: int = (after_enemy_v as Array).size() if after_enemy_v is Array else -1
			_assert(
				after_enemy == after_squad + 1,
				"TacticalHUD still records real enemy 'akm' compass ping (before=%d, after=%d)" % [after_squad, after_enemy]
			)
			if after_enemy_v is Array and after_enemy > after_squad:
				(after_enemy_v as Array).pop_back()

		# 7b. Every spawned enemy has set_level_builder() and _level_builder != null
		var enemies7: Array = _get_battle_enemies(battle)
		var missing_lb_count: int = 0
		var missing_setter_count: int = 0
		for e_v in enemies7:
			var en7: Node = e_v as Node
			if not is_instance_valid(en7):
				continue
			if not en7.has_method("set_level_builder"):
				missing_setter_count += 1
			if en7.get("_level_builder") == null:
				missing_lb_count += 1
		_assert(
			enemies7.size() > 0 and missing_setter_count == 0 and missing_lb_count == 0,
			"All %d spawned enemies expose set_level_builder() and have _level_builder != null (missing_setter=%d, null_lb=%d)" % [enemies7.size(), missing_setter_count, missing_lb_count]
		)

		# 7c. Static contract: SquadAIController emits "squad_" prefixed weapon_id on every weapon_fired
		var sq_src: String = _read_text_file("res://gameplay/SquadAIController.gd")
		var sq_lines: PackedStringArray = sq_src.split("\n")
		var sq_emit_count: int = 0
		var sq_emit_prefixed: int = 0
		for li in range(sq_lines.size()):
			var line_s: String = sq_lines[li]
			if line_s.contains('emit_signal("weapon_fired"') or line_s.contains("emit_signal('weapon_fired'"):
				sq_emit_count += 1
				var ctx_start: int = maxi(0, li - 5)
				var has_prefix: bool = false
				for ci in range(ctx_start, li + 1):
					if sq_lines[ci].contains('"squad_"') or sq_lines[ci].contains("'squad_'"):
						has_prefix = true
						break
				if has_prefix:
					sq_emit_prefixed += 1
		_assert(
			sq_emit_count > 0 and sq_emit_prefixed == sq_emit_count,
			"SquadAIController prefixes all %d EventBus.weapon_fired emissions with 'squad_' (matched=%d)" % [sq_emit_count, sq_emit_prefixed]
		)

		# 7d. Run ch00_thao_truong for 3.0s (180 physics frames) -> 0 run-and-gun shots (> 1.9 m/s) on BOTH factions
		_squad_total_shots = 0
		_squad_run_shots = 0
		_squad_bad_tag_shots = 0
		_enemy_total_shots = 0
		_enemy_run_shots = 0
		_run_shot_samples.clear()
		_tracked_battle = battle
		_tracking_ai_shots = true
		for _pf7 in range(180):
			if player7 != null:
				_keep_player_healthy(player7)
			await physics_frame
		_tracking_ai_shots = false
		_tracked_battle = null

		_assert(
			_squad_run_shots == 0,
			"VN squad fired 0 run-and-gun shots (> %.1f m/s) in 180 ticks (run_shots=%d, total=%d, samples=%s)" % [RUN_SHOT_SPEED_THRESHOLD, _squad_run_shots, _squad_total_shots, str(_run_shot_samples)]
		)
		_assert(
			_enemy_run_shots == 0,
			"KR enemies fired 0 run-and-gun shots (> %.1f m/s) in 180 ticks (run_shots=%d, total=%d, samples=%s)" % [RUN_SHOT_SPEED_THRESHOLD, _enemy_run_shots, _enemy_total_shots, str(_run_shot_samples)]
		)
		_assert(
			_squad_bad_tag_shots == 0,
			"All %d live VN squad shots carried 'squad_' weapon_id prefix (bad=%d)" % [_squad_total_shots, _squad_bad_tag_shots]
		)

		# 7e. LevelBuilder cover nodes around trees/rocks & strong incumbency hysteresis
		if lb7 != null and lb7.has_method("get_cover_nodes"):
			var cnodes_v: Variant = lb7.call("get_cover_nodes")
			var cnodes: Array = cnodes_v as Array if cnodes_v is Array else []
			var tree_rock_cnt: int = 0
			for cn_v in cnodes:
				if cn_v is Dictionary:
					var ct: String = str((cn_v as Dictionary).get("cover_type", ""))
					if ct == "tree" or ct == "rock":
						tree_rock_cnt += 1
			_assert(
				cnodes.size() >= 60 and tree_rock_cnt > 0,
				"LevelBuilder cover graph populated (%d nodes, %d tree/rock cover nodes)" % [cnodes.size(), tree_rock_cnt]
			)

			# Source incumbency bonus check (was 3.5; v3.6.0 requires stronger hysteresis >= 6.0)
			var lb_src: String = _read_text_file("res://world/LevelBuilder.gd")
			var hyst_bonus: float = _extract_incumbency_bonus(lb_src)
			_assert(
				hyst_bonus >= 6.0,
				"LevelBuilder.find_best_cover_near incumbency hysteresis bonus >= 6.0 (detected=%.2f, was 3.50)" % hyst_bonus
			)

			# Behavioral stability check: claim a cover node and slightly perturb origin/threat
			var test_origin: Vector3 = player7.global_position if player7 != null else Vector3.ZERO
			var test_threat: Vector3 = test_origin + Vector3(0.0, 0.0, -30.0)
			var claimer: String = "qa_wave8_hyst_unit"
			var first_pick_v: Variant = lb7.call("find_best_cover_near", test_origin, test_threat, 28.0, claimer)
			var first_pick: Dictionary = first_pick_v as Dictionary if first_pick_v is Dictionary else {}
			if not first_pick.is_empty():
				var p1: Vector3 = first_pick.get("pos", Vector3.ZERO) as Vector3
				var retained: bool = true
				for step_i in range(4):
					var jitter: Vector3 = Vector3(float(step_i - 1) * 0.45, 0.0, float(step_i % 2) * 0.35)
					var next_v: Variant = lb7.call("find_best_cover_near", p1 + jitter, test_threat + jitter * 1.5, 28.0, claimer)
					var next_d: Dictionary = next_v as Dictionary if next_v is Dictionary else {}
					var p2: Vector3 = next_d.get("pos", Vector3.ZERO) as Vector3
					if next_d.is_empty() or p1.distance_to(p2) > 0.25:
						retained = false
						break
				var cid1: int = int(first_pick.get("id", -1))
				# Verify non-mutating empty-claimer probe leaves incumbent claim intact (NEW-P1-1)
				var probe_v: Variant = lb7.call("find_best_cover_near", p1 + Vector3(8.0, 0.0, 0.0), test_threat, 28.0, "", cid1)
				var probe_d: Dictionary = probe_v as Dictionary if probe_v is Dictionary else {}
				var probe_id: int = int(probe_d.get("id", -1))
				var probe_occ: String = str(probe_d.get("occupied_by", ""))
				_assert(
					probe_occ == "" and (not lb7.has_method("has_active_cover_claim") or bool(lb7.call("has_active_cover_claim", claimer))),
					"Non-mutating cover probe leaves probe unoccupied ('%s') and retains incumbent claim (cid=%d)" % [probe_occ, cid1]
				)
				if probe_id > 0 and probe_id != cid1 and lb7.has_method("claim_cover_id"):
					var claimed_ok: bool = bool(lb7.call("claim_cover_id", probe_id, claimer))
					_assert(claimed_ok, "LevelBuilder.claim_cover_id commits probed cover node cleanly (id=%d)" % probe_id)
				if lb7.has_method("release_cover_claim"):
					lb7.call("release_cover_claim", claimer)
				_assert(retained, "find_best_cover_near retains claimed cover node under minor origin/threat jitter")
			else:
				_assert(false, "find_best_cover_near returned empty dictionary in ch00_thao_truong")

	# --------------------------------------------------------------------------
	# SUITE 8 -- VERSION & STATIC CLEANUP
	# --------------------------------------------------------------------------
	print("[8/8] Suite 8: Version & Static Cleanup...")
	var app_ver: String = str(ProjectSettings.get_setting("application/config/version", ""))
	_assert(_is_version_at_least(app_ver, 3, 6, 0), "application/config/version >= 3.6.0 (got '%s')" % app_ver)

	main_node.call("return_to_menu")
	await _wait_frames(3)
	_assert(main_node.call("get_active_battle") == null, "Main returned to menu cleanly with 0 active battle nodes")

	await _finish_and_quit(eb, cs, dlc, audio, main_node, temp_nodes, had_orig_save, orig_save_bytes, orig_touch_pref, orig_mouse_mode, orphan_baseline)


func _finish_and_quit(
	eb: Node,
	cs: Node,
	dlc: Node,
	audio: Node,
	main_node: Node,
	temp_nodes: Array[Node],
	had_orig_save: bool,
	orig_save_bytes: PackedByteArray,
	orig_touch_pref: bool,
	orig_mouse_mode: Input.MouseMode,
	orphan_baseline: int
) -> void:
	_tracking_ai_shots = false
	_tracked_battle = null
	paused = false

	if is_instance_valid(eb):
		if eb.has_signal("request_pause_toggle") and eb.is_connected("request_pause_toggle", _on_request_pause_toggle):
			eb.disconnect("request_pause_toggle", _on_request_pause_toggle)
		if eb.has_signal("touch_move_vector") and eb.is_connected("touch_move_vector", _on_touch_move_vector):
			eb.disconnect("touch_move_vector", _on_touch_move_vector)
		if eb.has_signal("weapon_fired") and eb.is_connected("weapon_fired", _on_weapon_fired):
			eb.disconnect("weapon_fired", _on_weapon_fired)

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

	if is_instance_valid(cs) and "show_touch_controls" in cs:
		cs.set("show_touch_controls", orig_touch_pref)

	if had_orig_save:
		_write_file_bytes(SAVE_PATH, orig_save_bytes)
	elif FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)

	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = orig_mouse_mode

	await _wait_frames(4)

	var orphan_after: int = Node.get_orphan_node_ids().size()
	var orphan_delta: int = orphan_after - orphan_baseline
	_assert(
		orphan_delta <= 0,
		"Main freed with 0 leaked orphan nodes (before=%d, after=%d, delta=%d)" % [orphan_baseline, orphan_after, orphan_delta]
	)
	if orphan_delta > 0:
		var ids: Array[int] = Node.get_orphan_node_ids()
		var sample_count: int = mini(ids.size(), 10)
		for i in range(sample_count):
			var obj: Object = instance_from_id(ids[i])
			printerr("    [ORPHAN] id=%d obj=%s" % [ids[i], str(obj)])

	_finished = true
	print("=== QA GATE 8 SUMMARY: PASSED=%d  FAILED=%d ===" % [_passed, _failed])
	if _failed == 0:
		print("[PASS] QA GATE 8 (V3.6.0 FIXES & POLISH) PASSED!")
	else:
		printerr("[FAIL] QA GATE 8 FAILED WITH %d ERROR(S)!" % _failed)
	quit(0 if _failed == 0 else 1)


# ==============================================================================
# HELPERS
# ==============================================================================

func _push_touch(idx: int, is_pressed: bool, pos: Vector2) -> void:
	var ev: InputEventScreenTouch = InputEventScreenTouch.new()
	ev.index = idx
	ev.pressed = is_pressed
	ev.position = pos
	# pos is in logical canvas_items viewport space; pass in_local_coords=true so 64x64 headless stretch stays exact
	root.push_input(ev, true)


func _push_mouse_button(dev_id: int, btn_idx: MouseButton, is_pressed: bool, pos: Vector2) -> void:
	var ev: InputEventMouseButton = InputEventMouseButton.new()
	ev.device = dev_id
	ev.button_index = btn_idx
	ev.pressed = is_pressed
	ev.position = pos
	ev.global_position = pos
	root.push_input(ev, true)


func _push_mouse_motion(dev_id: int, pos: Vector2) -> void:
	var ev: InputEventMouseMotion = InputEventMouseMotion.new()
	ev.device = dev_id
	ev.position = pos
	ev.global_position = pos
	root.push_input(ev, true)


func _get_pause_ui(battle: Node) -> Control:
	if not is_instance_valid(battle):
		return null
	if battle.has_method("get_pause_ui"):
		return battle.call("get_pause_ui") as Control
	var prop_v: Variant = battle.get("_pause_ui")
	if prop_v is Control:
		return prop_v as Control
	return battle.find_child("PauseAndSettingsUI", true, false) as Control


func _get_battle_enemies(battle: Node) -> Array:
	if not is_instance_valid(battle):
		return []
	if battle.has_method("get_mission_director"):
		var md: Node = battle.call("get_mission_director") as Node
		if is_instance_valid(md) and md.has_method("get_all_enemies"):
			var arr_v: Variant = md.call("get_all_enemies")
			if arr_v is Array:
				return arr_v as Array
	return []


func _keep_player_healthy(player: Node3D) -> void:
	if not is_instance_valid(player):
		return
	var dmg: Variant = player.get("damageable")
	if dmg is Object and is_instance_valid(dmg as Object):
		var max_hp_v: Variant = (dmg as Object).get("max_hp")
		var max_hp: float = float(max_hp_v) if max_hp_v != null else 100.0
		(dmg as Object).set("current_hp", max_hp)
	if "current_hp" in player:
		player.set("current_hp", 100.0)


func _read_player_pitch_deg(head_pivot: Node3D, cam: Camera3D) -> float:
	if is_instance_valid(cam):
		var fwd_y: float = clampf((-cam.global_transform.basis.z).y, -1.0, 1.0)
		return rad_to_deg(asin(fwd_y))
	if is_instance_valid(head_pivot):
		return rad_to_deg(head_pivot.rotation.x)
	return 0.0


func _find_button_containing(node: Node, needle: String) -> Button:
	if not is_instance_valid(node):
		return null
	if node is Button:
		var b: Button = node as Button
		if b.text.contains(needle):
			return b
	for ch in node.get_children():
		var found: Button = _find_button_containing(ch, needle)
		if found != null:
			return found
	return null


func _collect_label_texts(node: Node, out: Array[String]) -> void:
	if not is_instance_valid(node):
		return
	if node is Label:
		out.append((node as Label).text)
	elif node is RichTextLabel:
		out.append((node as RichTextLabel).text)
	for ch in node.get_children():
		_collect_label_texts(ch, out)


func _find_node_by_class(node: Node, cls_name: String) -> Node:
	if not is_instance_valid(node):
		return null
	if node.is_class(cls_name):
		return node
	for ch in node.get_children():
		var found: Node = _find_node_by_class(ch, cls_name)
		if found != null:
			return found
	return null


func _parse_glb_json(res_path: String) -> Dictionary:
	if not FileAccess.file_exists(res_path):
		return {}
	var f: FileAccess = FileAccess.open(res_path, FileAccess.READ)
	if f == null:
		return {}
	if f.get_length() < 20:
		f.close()
		return {}
	var magic: String = f.get_buffer(4).get_string_from_ascii()
	var _ver: int = f.get_32()
	var _total_len: int = f.get_32()
	if magic != "glTF":
		f.close()
		return {}
	var chunk_len: int = f.get_32()
	var chunk_type: int = f.get_32()
	if chunk_type != 0x4E4F534A or chunk_len <= 0 or chunk_len > f.get_length() - 20:
		f.close()
		return {}
	var json_str: String = f.get_buffer(chunk_len).get_string_from_utf8()
	f.close()
	var parsed: Variant = JSON.parse_string(json_str)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


func _measure_gltf_bark_vs_foliage_max_y(gltf: Dictionary) -> Dictionary:
	var mats: Array = gltf.get("materials", []) as Array if gltf.get("materials", null) is Array else []
	var meshes: Array = gltf.get("meshes", []) as Array if gltf.get("meshes", null) is Array else []
	var accs: Array = gltf.get("accessors", []) as Array if gltf.get("accessors", null) is Array else []
	var nodes: Array = gltf.get("nodes", []) as Array if gltf.get("nodes", null) is Array else []

	var mesh_y_scale: Dictionary = {}
	var mesh_y_offset: Dictionary = {}
	for n_v in nodes:
		if not (n_v is Dictionary):
			continue
		var nd: Dictionary = n_v as Dictionary
		if not nd.has("mesh"):
			continue
		var mi: int = int(nd.get("mesh", -1))
		var sy: float = 1.0
		var ty: float = 0.0
		if nd.has("scale") and nd["scale"] is Array and (nd["scale"] as Array).size() >= 2:
			sy = float((nd["scale"] as Array)[1])
		if nd.has("translation") and nd["translation"] is Array and (nd["translation"] as Array).size() >= 2:
			ty = float((nd["translation"] as Array)[1])
		mesh_y_scale[mi] = sy
		mesh_y_offset[mi] = ty

	var has_bark: bool = false
	var has_foliage: bool = false
	var bark_max_y: float = -1000000.0
	var foliage_max_y: float = -1000000.0

	for mi in range(meshes.size()):
		if not (meshes[mi] is Dictionary):
			continue
		var mesh_d: Dictionary = meshes[mi] as Dictionary
		var prims: Array = mesh_d.get("primitives", []) as Array if mesh_d.get("primitives", null) is Array else []
		var sy: float = float(mesh_y_scale.get(mi, 1.0))
		var ty: float = float(mesh_y_offset.get(mi, 0.0))
		for pr_v in prims:
			if not (pr_v is Dictionary):
				continue
			var pr: Dictionary = pr_v as Dictionary
			var mat_i: int = int(pr.get("material", -1))
			if mat_i < 0 or mat_i >= mats.size() or not (mats[mat_i] is Dictionary):
				continue
			var mlow: String = str((mats[mat_i] as Dictionary).get("name", "")).to_lower()
			var attrs: Dictionary = pr.get("attributes", {}) as Dictionary if pr.get("attributes", null) is Dictionary else {}
			var pos_i: int = int(attrs.get("POSITION", -1))
			if pos_i < 0 or pos_i >= accs.size() or not (accs[pos_i] is Dictionary):
				continue
			var max_v: Variant = (accs[pos_i] as Dictionary).get("max", null)
			if not (max_v is Array) or (max_v as Array).size() < 2:
				continue
			var top_y: float = float((max_v as Array)[1]) * sy + ty
			if mlow.contains("bark") or mlow.contains("trunk"):
				has_bark = true
				bark_max_y = maxf(bark_max_y, top_y)
			elif mlow.contains("leaf") or mlow.contains("frond") or mlow.contains("foliage") or mlow.contains("canopy"):
				has_foliage = true
				foliage_max_y = maxf(foliage_max_y, top_y)

	return {
		"has_bark": has_bark,
		"has_foliage": has_foliage,
		"bark_max_y": bark_max_y,
		"foliage_max_y": foliage_max_y,
	}


func _extract_incumbency_bonus(src: String) -> float:
	var lines: PackedStringArray = src.split("\n")
	var const_vals: Dictionary = {}
	var rx_const: RegEx = RegEx.new()
	rx_const.compile("^const\\s+([A-Z0-9_]+)(?:\\s*:\\s*float)?\\s*=\\s*([0-9]+(?:\\.[0-9]+)?)")
	var rx_add: RegEx = RegEx.new()
	rx_add.compile("score\\s*\\+=\\s*([A-Z0-9_]+|[0-9]+(?:\\.[0-9]+)?)")

	for line in lines:
		var mc: RegExMatch = rx_const.search(line.strip_edges())
		if mc != null:
			const_vals[mc.get_string(1)] = float(mc.get_string(2))

	var best: float = 0.0
	for i in range(lines.size()):
		if lines[i].contains("occ == claimer_id"):
			var end_i: int = mini(lines.size(), i + 4)
			for j in range(i, end_i):
				var ma: RegExMatch = rx_add.search(lines[j])
				if ma != null:
					var tok: String = ma.get_string(1)
					if const_vals.has(tok):
						best = maxf(best, float(const_vals[tok]))
					elif tok.is_valid_float():
						best = maxf(best, float(tok))
	return best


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


func _is_version_at_least(ver_str: String, min_major: int, min_minor: int, min_patch: int) -> bool:
	var core_ver: String = ver_str.strip_edges().split("-", true, 1)[0].split("+", true, 1)[0]
	var parts: PackedStringArray = core_ver.split(".")
	if parts.size() < 2:
		return false
	if not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return false
	var maj: int = int(parts[0])
	var min_v: int = int(parts[1])
	var pat: int = 0
	if parts.size() >= 3:
		if not parts[2].is_valid_int():
			return false
		pat = int(parts[2])
	if maj != min_major:
		return maj > min_major
	if min_v != min_minor:
		return min_v > min_minor
	return pat >= min_patch


func _write_file_bytes(path: String, data: PackedByteArray) -> bool:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(data)
	f.close()
	return true
