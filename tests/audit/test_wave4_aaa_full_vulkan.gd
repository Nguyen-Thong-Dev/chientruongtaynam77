extends SceneTree

# Official QA Gate 4 Suite — Release Candidate v1.0.0 Full Campaign Soak, Save Persistence, Hostile Stress & Real Vulkan Draw-Call Budget (< 400)

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	create_timer(55.0).timeout.connect(func() -> void:
		printerr("[TIMEOUT] test_wave4_aaa_full_vulkan exceeded 55s watchdog!")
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


func _run() -> void:
	var is_headless: bool = (DisplayServer.get_name() == "headless")
	print("=== QA GATE 4: RELEASE CANDIDATE v1.0.0 SOAK & BUDGET AUDIT (headless=%s) ===" % str(is_headless))

	var catalog: Node = root.get_node_or_null("DataCatalog")
	var cs: Node = root.get_node_or_null("CampaignState")
	var eb: Node = root.get_node_or_null("EventBus")
	var audio: Node = root.get_node_or_null("AudioManager")
	_assert(catalog != null and cs != null and eb != null and audio != null, "All 4 core Autoloads active")
	catalog.reload_all()

	var vp: Node = root
	var sub_vp: SubViewport = null
	if not is_headless:
		sub_vp = SubViewport.new()
		sub_vp.size = Vector2i(1280, 720)
		sub_vp.msaa_3d = Viewport.MSAA_2X
		sub_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		sub_vp.own_world_3d = true
		root.add_child(sub_vp)
		vp = sub_vp

	var main_ps: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	var main_node: Node = main_ps.instantiate()
	vp.add_child(main_node)
	await process_frame
	await process_frame

	# Full 1977 -> 1979 Sequential Campaign Soak across ALL 5 Chapters
	var peak_draw_calls: int = 0
	for ch_id_v in GameConstants.CHAPTER_IDS:
		var ch_id: String = str(ch_id_v)
		var battle: Node = main_node.call("start_chapter_direct", ch_id)
		for _i in range(10):
			await physics_frame
			await process_frame

		var player: PlayerController = battle.call("get_player") as PlayerController
		var md: MissionDirector = battle.call("get_mission_director") as MissionDirector
		var lb: Node = battle.call("get_level_builder")
		_assert(player != null and md != null and lb != null, "[%s] Core battle systems initialized" % ch_id)

		# Simulate live combat bursts, movement & squad order in every chapter
		player.set_simulated_input(Vector2(0.0, -1.0), true, false, true, false)
		eb.emit_signal("squad_order_issued", GameConstants.SquadOrder.ADVANCE, player.global_position + Vector3(0.0, 0.0, -25.0), null)
		for _i in range(12):
			await physics_frame
			await process_frame
		player.set_simulated_input(Vector2.ZERO, false, false, false, false)
		player.clear_simulated_input()

		if not is_headless:
			var dc: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			var prims: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
			peak_draw_calls = maxi(peak_draw_calls, dc)
			_assert(dc < GameConstants.MAX_DRAW_CALLS_MOBILE, "[%s] Live Vulkan GPU Draw Calls = %d (< %d mobile budget, prims=%d)" % [ch_id, dc, GameConstants.MAX_DRAW_CALLS_MOBILE, prims])

		# Complete all objectives in chapter cleanly
		for _step in range(4):
			var ao: Dictionary = md.get_active_objective()
			if ao.is_empty():
				break
			md.force_complete_current_objective()
			await process_frame

		var stats: Dictionary = md.get_stats()
		_assert(int(stats.get("score", 0)) > 0, "[%s] Chapter completed with valid combat score (%d, rank=%s)" % [ch_id, int(stats.get("score", 0)), str(stats.get("rank", "?"))])

	# Verify save & reload persistence of all 5 chapters + settings
	cs.look_sensitivity = 1.35
	cs.aim_assist_strength = 0.80
	cs.target_fps = 60
	_assert(cs.save_progress(), "CampaignState saved 5-chapter progress & settings to JSON")
	cs.look_sensitivity = 0.5
	_assert(cs.load_progress() and is_equal_approx(cs.look_sensitivity, 1.35), "CampaignState reloaded persisted settings accurately")
	_assert(cs.is_chapter_unlocked("ch05_phnom_penh_1979"), "All 5 chapters (1977 -> 1979) unlocked via sequential victory progression")

	# Hostile Stress: 3 rapid battle-to-menu-to-battle cycles
	for _c in range(3):
		main_node.call("return_to_menu")
		await process_frame
		main_node.call("start_chapter_direct", "ch04_ben_soi_1978")
		await physics_frame
		await process_frame
	main_node.call("return_to_menu")
	await process_frame
	_assert(main_node.call("get_active_battle") == null, "Hostile Stress: 3 rapid battle/menu cycles completed cleanly")

	if not is_headless:
		print("[VULKAN GPU PEAK] Peak Draw Calls across all 5 Chapters = %d / %d max" % [peak_draw_calls, GameConstants.MAX_DRAW_CALLS_MOBILE])

	main_node.queue_free()
	if sub_vp != null:
		sub_vp.queue_free()
	await process_frame
	await process_frame

	print("=== QA GATE 4 SUMMARY: passed=%d failed=%d ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
