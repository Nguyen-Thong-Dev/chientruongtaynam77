extends SceneTree

# Official QA Gate 3 Suite -- Full 5-Chapter Campaign (1977-1979) + ch00_thao_truong Sandbox,
# Main Flow, HUD/Wheel & Hostile Probe

var _passed: int = 0
var _failed: int = 0
var _orders_received: int = 0
var _pings_received: int = 0
var _victory_received: bool = false


func _init() -> void:
	create_timer(45.0).timeout.connect(func() -> void:
		printerr("[TIMEOUT] test_wave3_campaign_levels exceeded 45s watchdog!")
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


func _on_squad_order_issued(_o: int, _p: Vector3, _n: Node) -> void:
	_orders_received += 1


func _on_tactical_ping_issued(_p: Vector3, _n: Node, _k: String) -> void:
	_pings_received += 1


func _on_mission_completed(_cid: String, _st: Dictionary) -> void:
	_victory_received = true


func _run() -> void:
	print("=== QA GATE 3: 5-CHAPTER CAMPAIGN + SANDBOX (1977-1979) & HOSTILE PROBE ===")

	var catalog: Node = root.get_node_or_null("DataCatalog")
	var eb: Node = root.get_node_or_null("EventBus")
	var cs: Node = root.get_node_or_null("CampaignState")
	catalog.reload_all()

	var ordered: Array = catalog.get_ordered_chapters()
	_assert(ordered.size() == 5, "DataCatalog get_ordered_chapters() preserved all 5 historical campaign chapters (1977-1979)")
	var sandbox_data: Dictionary = catalog.get_chapter(GameConstants.SANDBOX_CHAPTER_ID)
	_assert(not sandbox_data.is_empty(), "DataCatalog loaded ch00_thao_truong tactical sandbox cleanly")
	_assert(cs.is_chapter_unlocked(GameConstants.SANDBOX_CHAPTER_ID), "CampaignState unlocks ch00_thao_truong sandbox by default")

	eb.connect("squad_order_issued", _on_squad_order_issued)
	eb.connect("tactical_ping_issued", _on_tactical_ping_issued)
	eb.connect("mission_completed", _on_mission_completed)

	# Boot official Main.tscn
	var main_ps: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	_assert(main_ps != null, "Main.tscn loaded cleanly")
	var main_node: Node = main_ps.instantiate()
	root.add_child(main_node)
	await process_frame
	await process_frame

	var menu: Control = main_node.call("get_main_menu") as Control
	_assert(menu != null and menu.visible, "Main.tscn booted into visible MainMenuScene")

	# Verify ch00_thao_truong sandbox + ALL 5 campaign chapters boot cleanly, stay within draw call budget
	for ch_id_v in GameConstants.ALL_CHAPTER_IDS:
		var ch_id: String = str(ch_id_v)
		var battle: Node = main_node.call("start_chapter_direct", ch_id)
		await physics_frame
		await physics_frame
		await process_frame
		_assert(battle != null, "[%s] BattleLevel instantiated & loaded" % ch_id)
		var player: PlayerController = battle.call("get_player") as PlayerController
		var md: MissionDirector = battle.call("get_mission_director") as MissionDirector
		var lb: Node = battle.call("get_level_builder")
		var squad: Array = battle.call("get_squad")
		var hud: Control = battle.call("get_hud") as Control
		var est_dc: int = int(lb.call("get_estimated_draw_calls")) if lb != null and lb.has_method("get_estimated_draw_calls") else 999
		_assert(player != null and player.global_position.y > -5.0, "[%s] Player spawned cleanly on terrain (y=%.2f)" % [ch_id, player.global_position.y if player else -99.0])
		_assert(squad.size() == 3, "[%s] All 3 Tieu Doi 3 squadmates spawned" % ch_id)
		_assert(md != null and md.get_alive_enemy_count() >= 3, "[%s] MissionDirector spawned active enemies (%d)" % [ch_id, md.get_alive_enemy_count() if md else 0])
		_assert(hud != null and hud.visible, "[%s] TacticalHUD bound & visible" % ch_id)
		_assert(est_dc < 120, "[%s] Level draw calls within strict mobile budget (%d < 120)" % [ch_id, est_dc])
		if ch_id == "ch04_ben_soi_1978" or ch_id == "ch05_phnom_penh_1979":
			var vehs: Array = md.get_vehicles()
			_assert(vehs.size() >= 2, "[%s] Combined-arms armored vehicles spawned (%d)" % [ch_id, vehs.size()])

	# Verify 1-Tap Tactical Ping (V3.0 replacement for SquadCommandWheel) + Full Objective Chain Victory + Campaign Unlock on Ch01
	var b1: Node = main_node.call("start_chapter_direct", "ch01_xa_mat_1977")
	await physics_frame
	await process_frame
	var wheel: Control = b1.call("get_squad_wheel") as Control
	var p1: PlayerController = b1.call("get_player") as PlayerController
	_assert(wheel != null, "BattleLevel exposes squad wheel compatibility stub cleanly")
	if wheel != null and wheel.has_method("open_wheel"):
		var ord_before: int = _orders_received
		wheel.call("open_wheel")
		wheel.call("select_order", GameConstants.SquadOrder.SMOKE)
		await process_frame
		_assert(_orders_received == ord_before + 1, "SquadCommandWheel emitted exactly 1 squad_order_issued via raycast")
	else:
		var ping_before: int = _pings_received
		p1.trigger_simulated_ping()
		await physics_frame
		await process_frame
		_assert(_pings_received == ping_before + 1, "V3.0 1-Tap Tactical Ping emitted tactical_ping_issued cleanly")

	var md1: MissionDirector = b1.call("get_mission_director") as MissionDirector
	_victory_received = false
	for _step in range(4):
		if _victory_received:
			break
		md1.force_complete_current_objective()
		await process_frame
	_assert(_victory_received, "Completing all Ch01 objectives triggered mission_completed")
	_assert(cs.is_chapter_unlocked("ch02_lo_go_1977"), "CampaignState unlocked Chapter 2 after Chapter 1 victory")

	# Hostile Probe: Rapid chapter switching, pause toggle, restart, return to menu
	eb.emit_signal("request_pause_toggle")
	await process_frame
	eb.emit_signal("request_pause_toggle")
	await process_frame
	eb.emit_signal("request_restart_chapter")
	await physics_frame
	await process_frame
	eb.emit_signal("request_next_chapter", "ch05_phnom_penh_1979")
	await physics_frame
	await process_frame
	eb.emit_signal("request_return_to_menu")
	await process_frame
	await process_frame
	_assert(main_node.call("get_active_battle") == null and menu.visible, "Hostile Probe: Pause -> Restart -> Next Chapter -> Return to Menu cleaned up with 0 crash")

	if eb.is_connected("squad_order_issued", _on_squad_order_issued):
		eb.disconnect("squad_order_issued", _on_squad_order_issued)
	if eb.is_connected("tactical_ping_issued", _on_tactical_ping_issued):
		eb.disconnect("tactical_ping_issued", _on_tactical_ping_issued)
	if eb.is_connected("mission_completed", _on_mission_completed):
		eb.disconnect("mission_completed", _on_mission_completed)

	main_node.queue_free()
	await process_frame
	await process_frame

	print("=== QA GATE 3 SUMMARY: passed=%d failed=%d ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
