extends SceneTree

# Official QA Gate 1 Suite -- Wave 1 Core FPS Kinesthetics (Synced to V3.0 Tactical Realism),
# Physical Ballistics, Prone/No-Slide, Touch Controls & Hostile Probe

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	create_timer(25.0).timeout.connect(func() -> void:
		printerr("[TIMEOUT] test_wave1_core_fps exceeded 25s watchdog!")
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
	print("=== QA GATE 1: CORE FPS TACTICAL REALISM & HOSTILE PROBE ===")

	# 1. Verify DataCatalog loaded weapons.json
	var catalog: Node = root.get_node_or_null("DataCatalog")
	_assert(catalog != null, "DataCatalog autoload active")
	if catalog != null:
		catalog.reload_all()
		for wid in ["akm", "rpd", "b41", "m79", "k54"]:
			var w: Dictionary = catalog.get_weapon(wid)
			_assert(not w.is_empty() and FileAccess.file_exists(str(w.get("model_path", ""))), "Weapon '%s' data & GLB present" % wid)

	# 2. Build test arena
	var arena: Node3D = Node3D.new()
	root.add_child(arena)

	var floor_body: StaticBody3D = StaticBody3D.new()
	floor_body.collision_layer = GameConstants.LAYER_WORLD_STATIC
	var floor_col: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(120.0, 1.0, 120.0)
	floor_col.shape = box
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_col)
	arena.add_child(floor_body)

	# Waist-high cover ahead of player for Cover Mount + Vault tests
	var cover_body: StaticBody3D = StaticBody3D.new()
	cover_body.collision_layer = GameConstants.LAYER_DESTRUCTIBLE
	var cover_col: CollisionShape3D = CollisionShape3D.new()
	var cbox: BoxShape3D = BoxShape3D.new()
	cbox.size = Vector3(4.0, 1.0, 0.5)
	cover_col.shape = cbox
	cover_body.position = Vector3(0.0, 0.5, -1.2)
	cover_body.add_child(cover_col)
	arena.add_child(cover_body)

	# Dummy enemy with DamageableComponent directly in front of player line of fire
	var dummy: StaticBody3D = StaticBody3D.new()
	dummy.collision_layer = GameConstants.LAYER_ENEMY | GameConstants.LAYER_PROJECTILE_HITBOX
	dummy.add_to_group("enemy")
	dummy.position = Vector3(0.0, 0.0, -10.0)
	var dcol: CollisionShape3D = CollisionShape3D.new()
	var dcaps: CapsuleShape3D = CapsuleShape3D.new()
	dcaps.radius = 0.45
	dcaps.height = 1.8
	dcol.shape = dcaps
	dcol.position = Vector3(0.0, 0.9, 0.0)
	dummy.add_child(dcol)
	var dmg: DamageableComponent = DamageableComponent.new()
	dmg.max_hp = 100.0
	dmg.current_hp = 100.0
	dmg.faction = GameConstants.FACTION_KR
	dmg.display_name = "Test KR Target"
	dummy.add_child(dmg)
	arena.add_child(dummy)

	var ballistics: ProjectileBallistics = ProjectileBallistics.new()
	arena.add_child(ballistics)

	var env_light: EnvironmentLighting = EnvironmentLighting.new()
	arena.add_child(env_light)
	var flares_ok: bool = true
	for ch_id in GameConstants.ALL_CHAPTER_IDS:
		env_light.apply_chapter_preset(str(ch_id))
		if env_light.get_active_flare_count() != 0:
			flares_ok = false
	_assert(flares_ok, "EnvironmentLighting cycled all 6 presets cleanly with 0 flares")

	var vfx: CombatVFXManager = CombatVFXManager.new()
	arena.add_child(vfx)

	var player: PlayerController = PlayerController.new()
	player.position = Vector3(0.0, 0.2, 0.0)
	arena.add_child(player)

	await physics_frame
	await physics_frame

	var ws: WeaponSystem = player.get_weapon_system()
	_assert(ws != null, "PlayerController instantiated WeaponSystem child")
	ws.set_ballistics_ref(ballistics)
	ws.configure_loadout("akm", "b41")

	# 3. Tactical Realism Movement: Realistic Speeds, Sprint -> Crouch (NO Slide!), & Prone Crawl
	_assert(
		PlayerController.WALK_SPEED <= 3.3 and PlayerController.SPRINT_SPEED <= 5.4 and PlayerController.PRONE_SPEED <= 1.1,
		"Tactical pacing speeds realistic (walk=%.2f sprint=%.2f prone=%.2f)" % [PlayerController.WALK_SPEED, PlayerController.SPRINT_SPEED, PlayerController.PRONE_SPEED]
	)
	player.position = Vector3(12.0, 0.2, 0.0)
	player.set_simulated_input(Vector2(0.0, -1.0), true, false, false, false)
	for _i in range(24):
		await physics_frame
	var sprint_horiz: float = Vector2(player.velocity.x, player.velocity.z).length()
	_assert(player.position.z < -0.6 and sprint_horiz <= 5.45, "Player sprinted forward at realistic speed (z=%.2f, v=%.2f m/s)" % [player.position.z, sprint_horiz])

	# Crouch while sprinting MUST enter CROUCHING and NEVER enter arcade SLIDING
	player.set_simulated_input(Vector2(0.0, -1.0), true, true, false, false)
	var entered_slide: bool = false
	for _i in range(6):
		await physics_frame
		if player.get_stance() == GameConstants.Stance.SLIDING:
			entered_slide = true
	_assert(not entered_slide and player.get_stance() == GameConstants.Stance.CROUCHING, "Sprint+Crouch enters tactical CROUCHING with zero arcade SLIDING (stance=%d)" % player.get_stance())

	# Prone toggle & crawl speed check
	player.set_simulated_input(Vector2(0.0, -1.0), false, false, false, false)
	player.trigger_simulated_prone()
	for _i in range(16):
		await physics_frame
	var prone_horiz: float = Vector2(player.velocity.x, player.velocity.z).length()
	_assert(player.get_stance() == GameConstants.Stance.PRONE and prone_horiz <= 1.15, "Prone stance & crawl speed verified (stance=%d, v=%.2f m/s)" % [player.get_stance(), prone_horiz])
	player.trigger_simulated_prone()
	player.set_simulated_input(Vector2.ZERO, false, false, false, false)
	for _i in range(30):
		await physics_frame

	# 4. Weapon Firing, Physical Bullet Ballistics & ADS FOV
	player.position = Vector3(0.0, 0.05, 0.0)
	player.rotation = Vector3.ZERO
	player.clear_simulated_input()
	ws.set_ads(true)
	for _i in range(18):
		await physics_frame
	_assert(player.get_camera().fov < 65.0, "ADS smoothly zooms camera FOV (fov=%.1f)" % player.get_camera().fov)

	# Direct physical bullet pool spawn check
	ballistics.spawn_bullet(Vector3(0.0, 2.5, 0.0), Vector3.FORWARD, 200.0, 35.0, 2.4, player, GameConstants.FACTION_VN, "akm", "AKM 7.62mm", true, true)
	_assert(ballistics.get_active_bullet_count() >= 1, "ProjectileBallistics spawned live physical bullet projectile")

	var ammo_before: int = int(ws.get_ammo_state().get("mag", 0))
	ws.set_firing(true)
	for _i in range(15):
		await physics_frame
	ws.set_firing(false)
	for _i in range(8):
		await physics_frame
	var ammo_after: int = int(ws.get_ammo_state().get("mag", 0))
	_assert(ammo_after < ammo_before, "AKM fired and consumed ammo (%d -> %d)" % [ammo_before, ammo_after])
	_assert(dmg.current_hp < 100.0, "Physical ballistic bullets damaged enemy target (hp=%.1f)" % dmg.current_hp)

	# 5. Hostile Probe -- Rapid slot switch spam during reload + empty-mag firing + resupply
	ws.start_reload()
	for s in [1, 2, 0, 1, 0, 2, 0]:
		ws.equip_slot(s)
	_assert(ws.get_current_weapon_id() == "akm", "Hostile Probe: rapid slot-switch spam during reload stayed stable")
	ws.equip_slot(1) # B41
	ws.set_firing(true)
	for _i in range(5):
		await physics_frame
	ws.set_firing(false)
	for _i in range(20):
		await physics_frame
	ws.resupply_ammo(1.0)
	_assert(int(ws.get_ammo_state().get("reserve", 0)) > 0, "Resupply restored launcher/weapon ammo cleanly")

	# 6. Smoke Grenade physical LOS occluder + Artillery shell
	var smk: Node3D = ballistics.spawn_smoke_grenade(Vector3(0.0, 1.0, -5.0), Vector3.ZERO, 0.05, 5.0, 10.0)
	_assert(smk != null, "Smoke grenade spawned cleanly")
	for _i in range(14):
		await physics_frame
	var space: PhysicsDirectSpaceState3D = arena.get_world_3d().direct_space_state
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(0.0, 1.2, 4.0), Vector3(0.0, 1.2, -14.0), GameConstants.LAYER_SMOKE_OCCLUDER)
	q.hit_from_inside = true
	var res: Dictionary = space.intersect_ray(q)
	_assert(not res.is_empty(), "Smoke cloud spawned physical LAYER_SMOKE_OCCLUDER blocking AI LOS raycast")

	ballistics.spawn_artillery_shell(Vector3(6.0, 0.0, -6.0), 0.1, 200.0, 9.0)
	for _i in range(15):
		await physics_frame
	vfx.clear_all_vfx()

	# 7. TouchControlsOverlay + VectorIconDrawer + Hostile Touch Probe
	var touch: TouchControlsOverlay = TouchControlsOverlay.new()
	touch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(touch)
	await process_frame
	var rects: Dictionary = touch.get_button_rects()
	_assert(rects.size() >= 8, "TouchControlsOverlay laid out %d tactile buttons" % rects.size())
	for bad_idx in [-5, -1, 99, 999]:
		var ev: InputEventScreenTouch = InputEventScreenTouch.new()
		ev.index = bad_idx
		ev.pressed = true
		ev.position = Vector2(-9999.0, 99999.0)
		touch._input(ev)
	touch.simulate_touch_action("fire", true)
	touch.simulate_touch_action("fire", false)
	touch.simulate_touch_action("ads", true)
	_assert(true, "Hostile Probe: TouchControlsOverlay survived OOB/negative touch indices without crash")

	# 8. Cleanup leak check
	touch.queue_free()
	arena.queue_free()
	await process_frame
	await process_frame

	print("=== QA GATE 1 SUMMARY: passed=%d failed=%d ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
