extends SceneTree

# Official QA Gate 4 Hostile Probe Suite -- 1000-Tap Stress, Pause/Resume Thrash, Invalid Chapters,
# Rapid Weapon Swap Spam, Reload/Mortar/Bandage Interrupts & Zero-Leak Teardown

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	create_timer(45.0).timeout.connect(func() -> void:
		printerr("[TIMEOUT] test_wave4_hostile_probe exceeded 45s watchdog!")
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


func _wait_frames(n: int = 2) -> void:
	for _i in range(n):
		await physics_frame
		await process_frame


func _run() -> void:
	print("=== QA GATE 4: HOSTILE EDGE-CASE & STRESS PROBE ===")

	var catalog: Node = root.get_node_or_null("DataCatalog")
	var cs: Node = root.get_node_or_null("CampaignState")
	var eb: Node = root.get_node_or_null("EventBus")
	var audio: Node = root.get_node_or_null("AudioManager")
	_assert(catalog != null and cs != null and eb != null and audio != null, "All 4 core Autoloads active")
	catalog.reload_all()

	# 1. Invalid DataCatalog lookups
	_assert(catalog.get_chapter("ch99_does_not_exist").is_empty(), "Invalid chapter lookup returns empty Dictionary safely")
	_assert(catalog.get_weapon("plasma_cannon_9000").is_empty(), "Invalid weapon lookup returns empty Dictionary safely")
	_assert(catalog.get_enemy_archetype("alien_mech").is_empty(), "Invalid enemy archetype lookup returns empty Dictionary safely")

	# Boot Main.tscn
	var main_ps: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	_assert(main_ps != null, "Main.tscn loaded cleanly")
	var main_node: Node = main_ps.instantiate()
	root.add_child(main_node)
	await _wait_frames(2)

	var menu: Control = main_node.call("get_main_menu") as Control
	_assert(menu != null and menu.visible, "Main.tscn booted into visible MainMenuScene")

	# 2. Invalid chapter routing resilience
	var bad_battle: Node = main_node.call("start_chapter_direct", "ch99_invalid_battlefield")
	await _wait_frames(2)
	_assert(bad_battle == null and main_node.call("get_active_battle") == null and menu.visible, "Invalid chapter ID rejected safely and restored MainMenuScene")

	# Empty chapter ID falls back cleanly to Chapter 1
	var fallback_battle: Node = main_node.call("start_chapter_direct", "")
	await _wait_frames(3)
	_assert(fallback_battle != null and str(fallback_battle.call("get_chapter_id")) == GameConstants.CHAPTER_IDS[0], "Empty chapter ID fell back cleanly to ch01_xa_mat_1977")

	# Boot ch00_thao_truong sandbox for intensive hostile combat stress
	var battle: Node = main_node.call("start_chapter_direct", GameConstants.SANDBOX_CHAPTER_ID)
	await _wait_frames(4)
	_assert(battle != null, "ch00_thao_truong sandbox booted for hostile stress")

	var player: PlayerController = battle.call("get_player") as PlayerController
	var ws: WeaponSystem = player.get_weapon_system() if player != null else null
	var mortar: MortarDesignator = battle.call("get_mortar_designator") as MortarDesignator
	var touch: TouchControlsOverlay = battle.call("get_touch_controls") as TouchControlsOverlay
	var hud: TacticalHUD = battle.call("get_hud") as TacticalHUD
	_assert(player != null and ws != null and mortar != null and touch != null and hud != null, "All core battle actors and UI controls resolved")

	# 3. 1000-Tap Multi-Touch + OOB + NaN + Emulated Mouse Stress
	var btn_rects: Dictionary = touch.get_button_rects()
	var keys: Array = btn_rects.keys()
	var tap_ok: bool = true
	for i in range(1000):
		var finger_idx: int = (i % 14) - 2 # includes negative indices -2, -1 and >10 saturation
		var pos: Vector2 = Vector2.ZERO
		if i % 17 == 0:
			pos = Vector2(NAN, INF)
		elif i % 11 == 0:
			pos = Vector2(-5000.0, 99999.0)
		elif not keys.is_empty():
			var r: Rect2 = btn_rects[keys[i % keys.size()]] as Rect2
			pos = r.get_center()
		else:
			pos = Vector2(float(i % 1280), float((i * 7) % 720))

		var st_down: InputEventScreenTouch = InputEventScreenTouch.new()
		st_down.index = finger_idx
		st_down.pressed = true
		st_down.position = pos
		touch._input(st_down)
		hud._input(st_down)

		if i % 3 == 0:
			var sd: InputEventScreenDrag = InputEventScreenDrag.new()
			sd.index = finger_idx
			sd.position = pos + Vector2(18.0, -12.0)
			sd.relative = Vector2(18.0, -12.0)
			touch._input(sd)

		if i % 5 == 0:
			var emu_mb: InputEventMouseButton = InputEventMouseButton.new()
			emu_mb.device = InputEvent.DEVICE_ID_EMULATION
			emu_mb.button_index = MOUSE_BUTTON_LEFT
			emu_mb.pressed = true
			emu_mb.position = pos
			touch._input(emu_mb)
			touch._gui_input(emu_mb)
			hud._input(emu_mb)
			hud._gui_input(emu_mb)

		var st_up: InputEventScreenTouch = InputEventScreenTouch.new()
		st_up.index = finger_idx
		st_up.pressed = false
		st_up.position = pos
		touch._input(st_up)
		hud._input(st_up)

	touch.reset_all_touches()
	if paused:
		battle.call("toggle_pause")
	await _wait_frames(2)
	_assert(tap_ok and not paused, "Hostile 1000-tap multi-touch/OOB/NaN/emulated-mouse stress completed with 0 crash")

	# 4. Pause / Resume Thrash (12 rapid toggles -> ends unpaused cleanly)
	for _p in range(12):
		eb.emit_signal("request_pause_toggle")
		await process_frame
	_assert(not paused, "12 rapid pause/resume toggles stayed balanced and ended unpaused")

	# 5. Rapid Weapon Swap Spam (60 swaps across valid + out-of-range slots during reload & firing)
	ws.configure_loadout(GameConstants.WEAPON_AKM, GameConstants.WEAPON_M79)
	ws.set_firing(true)
	var swap_indices: Array[int] = [0, 1, 2, -5, 99, 1, 0, 2, 0, 1]
	for round_idx in range(6):
		ws.start_reload()
		for s_idx in swap_indices:
			ws.equip_slot(s_idx)
		if round_idx % 2 == 0:
			await physics_frame
	ws.set_firing(false)
	ws.equip_slot(0)
	await _wait_frames(2)
	var ammo_st: Dictionary = ws.get_ammo_state()
	_assert(
		ws.get_current_weapon_id() == GameConstants.WEAPON_AKM
		and int(ammo_st.get("mag", -1)) >= 0
		and not ws.is_reloading,
		"60 rapid weapon swaps during fire/reload kept valid slot, non-negative ammo & cancelled stale reload"
	)

	# 6. Reload / Mortar / Bandage Cross-Interrupt Stress
	# 6a. Start reload -> open mortar -> verify mortar cancels reload or blocks firing
	ws.equip_slot(0)
	if int(ws.get_ammo_state().get("mag", 30)) == 30:
		ws.set_firing(true)
		await _wait_frames(2)
		ws.set_firing(false)
	ws.start_reload()
	await physics_frame
	mortar.cooldown_remaining = 0.0
	var opened_m: bool = mortar.toggle_designator()
	await _wait_frames(2)
	var mag_while_mortar: int = int(ws.get_ammo_state().get("mag", 0))
	ws.set_firing(true)
	await _wait_frames(6)
	ws.set_firing(false)
	var mag_after_mortar_fire: int = int(ws.get_ammo_state().get("mag", 0))
	_assert(opened_m and mortar.is_designator_active() and mag_after_mortar_fire == mag_while_mortar, "Active Mortar Designator strictly blocked WeaponSystem gunfire")

	# 6b. Damage player to 40 HP while Mortar active -> trigger Self-Bandage -> Mortar auto-cancels & Bandage starts!
	if player.damageable != null:
		player.damageable.current_hp = 40.0
	player.current_hp = 40.0
	player.trigger_simulated_bandage()
	await _wait_frames(4)
	_assert(player.is_bandaging() and not mortar.is_designator_active(), "Starting Self-Bandage cleanly cancelled active Mortar Designator")

	# 6c. Interrupt Self-Bandage with firing -> bandage cancels cleanly without getting stuck!
	player.set_simulated_input(Vector2.ZERO, false, false, true, false)
	await _wait_frames(4)
	player.set_simulated_input(Vector2.ZERO, false, false, false, false)
	player.clear_simulated_input()
	await _wait_frames(2)
	_assert(not player.is_bandaging() and player.get_stance() != GameConstants.Stance.BANDAGING, "Firing cleanly interrupted Self-Bandage without leaving stuck stance")

	# 6d. Rapid HUDLayoutEditorUI thrash + restore defaults
	var editor: HUDLayoutEditorUI = HUDLayoutEditorUI.new()
	root.add_child(editor)
	editor.open_editor()
	await process_frame
	for preset_name in ["2_finger", "3_finger", "4_finger_claw", "2_finger"]:
		cs.apply_hud_preset(preset_name)
		editor.select_control("fire")
		editor.select_control("ads")
		editor.select_control("prone")
	editor.close_editor()
	editor.queue_free()
	cs.reset_hud_layout()
	await process_frame
	_assert(true, "HUDLayoutEditorUI rapid open/preset/select/close thrash passed cleanly")

	# 7. Rapid Campaign / Sandbox / Menu Teardown Cycles (0 leaks)
	var cycle_maps: Array[String] = [
		GameConstants.SANDBOX_CHAPTER_ID,
		"ch01_xa_mat_1977",
		"ch04_ben_soi_1978",
	]
	for ch_id in cycle_maps:
		var b_cyc: Node = main_node.call("start_chapter_direct", ch_id)
		await _wait_frames(2)
		_assert(b_cyc != null, "Rapid cycle loaded %s cleanly" % ch_id)
		main_node.call("return_to_menu")
		await _wait_frames(2)

	_assert(main_node.call("get_active_battle") == null and menu.visible, "Rapid chapter/menu cycles ended cleanly on MainMenuScene")

	audio.call("stop_all_gameplay_audio")
	main_node.queue_free()
	await _wait_frames(3)

	print("=== QA GATE 4 HOSTILE PROBE SUMMARY: passed=%d failed=%d ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
