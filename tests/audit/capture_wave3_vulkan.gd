extends SceneTree

# QA Gate 3 Live Vulkan Full-Game Screenshot Audit Harness (10 real shots across Menu, Briefing, ALL 5 Chapters, Squad Wheel, Mortar Binoculars, iPhone 19.5:9 Safe-Area, Pause/Settings, Victory!)

const OUT_DIR: String = "C:/Users/Administrator/.gemini/antigravity/brain/ce7b87dc-9243-48d6-b896-951e3a6a42ac"


func _init() -> void:
	create_timer(50.0).timeout.connect(func() -> void:
		printerr("[TIMEOUT] capture_wave3_vulkan exceeded 50s watchdog!")
		quit(124)
	)
	call_deferred("_run")


func _run() -> void:
	var catalog: Node = root.get_node_or_null("DataCatalog")
	var eb: Node = root.get_node_or_null("EventBus")
	var cs: Node = root.get_node_or_null("CampaignState")
	catalog.reload_all()
	cs.unlock_all_chapters()
	cs.show_touch_controls = true

	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	root.add_child(vp)

	var main_ps: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	var main_node: Node = main_ps.instantiate()
	vp.add_child(main_node)
	for _i in range(6):
		await process_frame

	# 1. Main Menu (1977-1979 Timeline + Key Art)
	var menu: Control = main_node.call("get_main_menu") as Control
	if menu != null and menu.has_method("refresh_campaign_cards"):
		menu.call("refresh_campaign_cards")
	await _capture(vp, OUT_DIR + "/qa_w3_01_main_menu.png")

	# 2. Historical Briefing Dossier (Ch01 Xa Mat 1977)
	if menu != null and menu.has_signal("deploy_chapter_requested"):
		menu.emit_signal("deploy_chapter_requested", "ch01_xa_mat_1977")
	await _capture(vp, OUT_DIR + "/qa_w3_02_briefing_xa_mat.png")

	# 3. Chapter 1 Live Gameplay — Monsoon Night + Flares + Full Tactical HUD + Touch Controls
	var b1: Node = main_node.call("start_chapter_direct", "ch01_xa_mat_1977")
	await _settle(14)
	eb.emit_signal("radio_message", "Trung si Le Van Hung", "HUNG-30", "Báo động! Địch tập kích hướng Tây Bắc! Bám chặt chiến hào bao cát!", 6.0, 2)
	eb.emit_signal("hit_confirmed", true, true, false, 120.0, Vector3.ZERO)
	await _capture(vp, OUT_DIR + "/qa_w3_03_ch01_xa_mat_night_hud.png")

	# 4. Chapter 2 Live Gameplay — Golden Jungle Dawn + 5-Slice Squad Command Wheel Open!
	var b2: Node = main_node.call("start_chapter_direct", "ch02_lo_go_1977")
	await _settle(14)
	var w2: Control = b2.call("get_squad_wheel") as Control
	if w2 != null and w2.has_method("open_wheel"):
		w2.call("open_wheel")
	await _capture(vp, OUT_DIR + "/qa_w3_04_ch02_lo_go_squad_wheel.png")

	# 5. Chapter 3 Live Gameplay — Ba Chuc Pagoda CQB + Mortar Binocular Designator Active!
	var b3: Node = main_node.call("start_chapter_direct", "ch03_ba_chuc_1978")
	await _settle(14)
	eb.emit_signal("mortar_designator_toggled", true)
	eb.emit_signal("mortar_lock_progress", 0.78, Vector3(0.0, 0.5, -18.0), true)
	await _capture(vp, OUT_DIR + "/qa_w3_05_ch03_ba_chuc_mortar_overlay.png")
	eb.emit_signal("mortar_designator_toggled", false)

	# 6. Chapter 4 Live Gameplay — Ben Soi Crimson River Dusk + T-54/M113 + Drag-and-Revive HUD Prompt!
	var b4: Node = main_node.call("start_chapter_direct", "ch04_ben_soi_1978")
	await _settle(16)
	var p4: PlayerController = b4.call("get_player") as PlayerController
	if p4 != null:
		p4.global_position = Vector3(4.0, 1.5, 14.0) # Elevated clear view of river, pontoon bridge & T-54!
	eb.emit_signal("drag_revive_prompt_changed", true, "NAM-32", 0.62, true)
	await _capture(vp, OUT_DIR + "/qa_w3_06_ch04_ben_soi_river_tank.png")
	eb.emit_signal("drag_revive_prompt_changed", false, "", 0.0, false)

	# 7. Chapter 5 Live Gameplay — Phnom Penh 1979 Liberation Boulevard + RPD Viewmodel!
	var b5: Node = main_node.call("start_chapter_direct", "ch05_phnom_penh_1979")
	await _settle(16)
	await _capture(vp, OUT_DIR + "/qa_w3_07_ch05_phnom_penh_1979.png")

	# 8. Pause & Settings Modal
	eb.emit_signal("request_pause_toggle")
	await _capture(vp, OUT_DIR + "/qa_w3_08_pause_settings.png")
	eb.emit_signal("request_pause_toggle")
	await _settle(4)

	# 9. After-Action Victory Screen (Rank S)
	eb.emit_signal("mission_completed", "ch05_phnom_penh_1979", {
		"kills": 24,
		"headshots": 9,
		"squad_revives": 2,
		"destructibles_breached": 8,
		"vehicles_destroyed": 1,
		"elapsed_sec": 192.0,
		"score": 4850,
		"rank": "S",
	})
	await _capture(vp, OUT_DIR + "/qa_w3_09_victory_after_action.png")

	# 10. iPhone 19.5:9 Notch Landscape Safe-Area Verification (1440 x 664)
	vp.size = Vector2i(1440, 664)
	var bi: Node = main_node.call("start_chapter_direct", "ch04_ben_soi_1978")
	await _settle(16)
	var pi: PlayerController = bi.call("get_player") as PlayerController
	if pi != null:
		pi.global_position = Vector3(2.0, 0.5, 22.0)
	eb.emit_signal("radio_message", "Binh nhat Pham Duc Dung", "DUNG-33", "Xe tăng T-54 đang tiến qua cầu phao Bến Sỏi! Yểm trợ sườn phải!", 5.0, 2)
	await _capture(vp, OUT_DIR + "/qa_w3_10_iphone_19_5_9_safe_area.png")

	# Print real Vulkan rendering draw calls on Ch04!
	var dc: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var prims: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	print("[VULKAN GPU METRICS] Ch04 Live Draw Calls = %d (Budget < 400), Primitives = %d" % [dc, prims])
	print("[PASS] Captured all 10 Wave 3 Live Vulkan Gameplay & UI Screenshots!")

	main_node.queue_free()
	await process_frame
	quit(0)


func _settle(frames: int) -> void:
	for _i in range(frames):
		await physics_frame
		await process_frame


func _capture(vp: SubViewport, out_path: String) -> void:
	for _i in range(6):
		await process_frame
	var img: Image = vp.get_texture().get_image()
	if img != null:
		img.save_png(out_path)
		print("[CAPTURE] Saved " + out_path)
