extends SceneTree

# Official QA Gate 2 Suite -- Wave 2 Squad AI (Autonomous Default + Orders), Drag-Revive,
# Mortar, Khmer Rouge AI, Tactical Destruction, Vehicles & Studio DSP Audio (35+ WAVs)

var _passed: int = 0
var _failed: int = 0
var _veh_destroyed_count: int = 0
var _revive_events: int = 0
var _breach_events: int = 0
var _mortar_called: int = 0


func _init() -> void:
	create_timer(28.0).timeout.connect(func() -> void:
		printerr("[TIMEOUT] test_wave2_squad_destruction exceeded 28s watchdog!")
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


func _on_vehicle_destroyed(_vid: String, _f: String, _p: Vector3) -> void:
	_veh_destroyed_count += 1


func _on_squad_member_revived(_id: String, _cs: String) -> void:
	_revive_events += 1


func _on_destructible_breached(_id: String, _t: String, _p: Vector3) -> void:
	_breach_events += 1


func _on_mortar_strike_called(_p: Vector3, _n: int) -> void:
	_mortar_called += 1


func _run() -> void:
	print("=== QA GATE 2: WAVE 2 SQUAD, DESTRUCTION, ENEMIES, VEHICLES & AUDIO ===")

	var catalog: Node = root.get_node_or_null("DataCatalog")
	var eb: Node = root.get_node_or_null("EventBus")
	var audio: Node = root.get_node_or_null("AudioManager")

	_assert(catalog != null and eb != null and audio != null, "All core autoloads active")
	catalog.reload_all()
	_assert(catalog.squad_members.size() == 3, "squad.json loaded 3 squadmates (got %d)" % catalog.squad_members.size())
	_assert(catalog.enemies.size() == 6, "enemies.json loaded 6 Khmer Rouge archetypes (got %d)" % catalog.enemies.size())
	var wav_count: int = int(audio.call("get_loaded_stream_count"))
	_assert(wav_count >= 35, "AudioManager loaded >= 35 Studio DSP WAVs (got %d)" % wav_count)

	eb.connect("vehicle_destroyed", _on_vehicle_destroyed)
	eb.connect("squad_member_revived", _on_squad_member_revived)
	eb.connect("destructible_breached", _on_destructible_breached)
	eb.connect("mortar_strike_called", _on_mortar_strike_called)

	# Build integrated combat arena
	var arena: Node3D = Node3D.new()
	root.add_child(arena)

	var floor_body: StaticBody3D = StaticBody3D.new()
	floor_body.collision_layer = GameConstants.LAYER_WORLD_STATIC
	var fcol: CollisionShape3D = CollisionShape3D.new()
	var fbox: BoxShape3D = BoxShape3D.new()
	fbox.size = Vector3(180.0, 1.0, 180.0)
	fcol.shape = fbox
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(fcol)
	arena.add_child(floor_body)

	var ballistics: ProjectileBallistics = ProjectileBallistics.new()
	arena.add_child(ballistics)
	var vfx: CombatVFXManager = CombatVFXManager.new()
	arena.add_child(vfx)

	var player: PlayerController = PlayerController.new()
	player.position = Vector3(0.0, 0.1, 0.0)
	arena.add_child(player)

	var mortar: MortarDesignator = MortarDesignator.new()
	arena.add_child(mortar)

	# Spawn all 3 squadmates
	var squad_nodes: Array[SquadAIController] = []
	var all_auto_default: bool = true
	for i in range(catalog.squad_members.size()):
		var prof: Dictionary = catalog.squad_members[i]
		var sq: SquadAIController = SquadAIController.new()
		sq.position = Vector3(-2.5 + float(i) * 2.5, 0.1, 2.0)
		arena.add_child(sq)
		sq.configure_member(prof, player, ballistics)
		if sq.current_order != GameConstants.SquadOrder.AUTONOMOUS:
			all_auto_default = false
		squad_nodes.append(sq)
	_assert(all_auto_default, "All 3 squadmates default to GameConstants.SquadOrder.AUTONOMOUS")

	# Spawn Khmer Rouge enemies
	var enemy1: EnemyAIController = EnemyAIController.new()
	enemy1.position = Vector3(0.0, 0.1, -24.0)
	arena.add_child(enemy1)
	enemy1.configure_enemy("kr_01", "kr_rifleman", ballistics, enemy1.position)

	var enemy2: EnemyAIController = EnemyAIController.new()
	enemy2.position = Vector3(6.0, 0.1, -26.0)
	arena.add_child(enemy2)
	enemy2.configure_enemy("kr_02", "kr_rpd", ballistics, enemy2.position)

	# Destructible props: Brick wall, Watchtower, 3 adjacent Fuel Barrels
	var brick: DestructibleProp = DestructibleProp.new()
	brick.position = Vector3(14.0, 0.0, -10.0)
	arena.add_child(brick)
	brick.configure_prop("brick_01", "brick_wall", ballistics)

	var tower: DestructibleProp = DestructibleProp.new()
	tower.position = Vector3(-14.0, 0.0, -18.0)
	arena.add_child(tower)
	tower.configure_prop("tower_01", "watchtower", ballistics)

	var barrels: Array[DestructibleProp] = []
	for bi in range(3):
		var br: DestructibleProp = DestructibleProp.new()
		br.position = Vector3(22.0 + float(bi) * 1.4, 0.0, -10.0)
		arena.add_child(br)
		br.configure_prop("barrel_%d" % bi, "fuel_barrel", ballistics)
		barrels.append(br)

	# Friendly T-54 & Enemy M113
	var t54: VehicleController = VehicleController.new()
	t54.position = Vector3(-10.0, 0.1, 4.0)
	arena.add_child(t54)
	t54.configure_vehicle("vn_t54_01", "tank_t54", GameConstants.FACTION_VN, [Vector3(-10.0, 0.0, -6.0)], ballistics)

	var enemy_apc: VehicleController = VehicleController.new()
	enemy_apc.position = Vector3(-10.0, 0.1, -36.0)
	arena.add_child(enemy_apc)
	enemy_apc.configure_vehicle("kr_m113_01", "apc_m113", GameConstants.FACTION_KR, [Vector3(-10.0, 0.0, -28.0)], ballistics)

	await physics_frame
	await physics_frame
	player.get_weapon_system().set_ballistics_ref(ballistics)
	mortar.configure(player, ballistics)

	# 1. Verify Enemy LOS before & after Smoke Grenade occlusion
	_assert(enemy1.has_los_to(player.global_position + Vector3(0.0, 1.3, 0.0)), "Enemy has clear LOS before smoke")
	ballistics.spawn_smoke_grenade(Vector3(0.0, 0.8, -12.0), Vector3.ZERO, 0.05, 5.5, 12.0)
	for _i in range(14):
		await physics_frame
	_assert(not enemy1.has_los_to(player.global_position + Vector3(0.0, 1.3, 0.0)), "Smoke cloud physically blinds enemy LOS raycast")

	# 2. Explicit Squad Orders still honored + Suppression
	eb.emit_signal("squad_order_issued", GameConstants.SquadOrder.SUPPRESS, enemy2.global_position, enemy2)
	_assert(squad_nodes[0].current_order == GameConstants.SquadOrder.SUPPRESS, "Autonomous squad still accepts explicit SUPPRESS order")
	enemy2.add_suppression(0.85)
	for _i in range(10):
		await physics_frame
	_assert(enemy2.get_ai_state() == EnemyAIController.AIState.SUPPRESSED, "Suppressed Khmer Rouge enemy enters SUPPRESSED state")

	eb.emit_signal("squad_order_issued", GameConstants.SquadOrder.SMOKE, Vector3(0.0, 0.0, -15.0), null)
	eb.emit_signal("squad_order_issued", GameConstants.SquadOrder.BREACH_B41, tower.global_position, tower)
	for _i in range(8):
		await physics_frame
	_assert(ballistics.get_active_projectile_count() >= 1, "Squad SMOKE/BREACH_B41 orders launched live projectiles")

	# 3. BF6 Drag & Revive + Hostile Probe (Order downed ally + double revive idempotency)
	var nam: SquadAIController = squad_nodes[1]
	nam.global_position = Vector3(0.0, 0.1, -1.6)
	nam.force_downed()
	_assert(nam.is_downed, "NAM-32 entered downed bleedout state cleanly")
	eb.emit_signal("squad_order_issued", GameConstants.SquadOrder.ADVANCE, Vector3(0.0, 0.0, -20.0), null)
	_assert(nam.is_downed, "Hostile Probe: downed ally safely ignored advance order")
	var nam_start_z: float = nam.global_position.z
	player.set_simulated_input(Vector2(0.0, 1.0), false, false, false, false) # drag backwards (+Z)
	player.set_simulated_interact(true)
	for _i in range(45):
		await physics_frame
	_assert(nam.global_position.z > nam_start_z + 0.25, "Player physically dragged downed NAM-32 backward behind cover")
	for _i in range(140):
		await physics_frame
		if not nam.is_downed:
			break
	player.set_simulated_interact(false)
	player.clear_simulated_input()
	_assert(not nam.is_downed and _revive_events >= 1, "Drag & Revive restored NAM-32 cleanly")
	var rev_before: int = _revive_events
	nam.complete_revive("QUAN-31")
	_assert(_revive_events == rev_before, "Hostile Probe: double complete_revive is strictly idempotent")

	# 4. Tactical Destruction: Brick Wall 2.2m center breach + Watchtower collapse + 3-Barrel chain explosion
	brick.apply_damage(350.0, GameConstants.DamageType.EXPLOSIVE, brick.global_position, "QUAN-31")
	for _i in range(5):
		await physics_frame
	_assert(brick.is_breached(), "Brick wall breached cleanly")
	var space: PhysicsDirectSpaceState3D = arena.get_world_3d().direct_space_state
	var q_center: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(14.0, 1.0, -8.0), Vector3(14.0, 1.0, -12.0), GameConstants.LAYER_DESTRUCTIBLE)
	var q_pillar: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(12.4, 1.0, -8.0), Vector3(12.4, 1.0, -12.0), GameConstants.LAYER_DESTRUCTIBLE)
	_assert(space.intersect_ray(q_center).is_empty(), "Breached brick wall opened walkable center gap (no collision at x=0)")
	_assert(not space.intersect_ray(q_pillar).is_empty(), "Breached brick wall retained solid side pillar collision")

	tower.apply_damage(500.0, GameConstants.DamageType.EXPLOSIVE, tower.global_position, "QUAN-31")
	for _i in range(50):
		await physics_frame
	_assert(tower.is_breached(), "Collapsible Watchtower set-piece breached & toppled")

	barrels[0].apply_damage(60.0, GameConstants.DamageType.BALLISTIC, barrels[0].global_position, "QUAN-31")
	for _i in range(8):
		await physics_frame
	_assert(barrels[0].is_breached() and barrels[1].is_breached() and barrels[2].is_breached(), "Hostile Probe: 3 adjacent fuel barrels chain-detonated with 0 infinite recursion")

	# 5. Vehicles: T-54 turret exists & Enemy M113 destroyed by B41 hits -> cook-off
	_assert(t54.get_turret_node() != null, "T-54 loaded articulated Blender Turret node")
	enemy_apc.get_damageable().apply_damage(260.0, GameConstants.DamageType.EXPLOSIVE, GameConstants.HitZone.ARMOR_WEAKSPOT, enemy_apc.global_position, player.global_position, "QUAN-31", "B41")
	enemy_apc.get_damageable().apply_damage(260.0, GameConstants.DamageType.EXPLOSIVE, GameConstants.HitZone.ARMOR_WEAKSPOT, enemy_apc.global_position, player.global_position, "QUAN-31", "B41")
	for _i in range(6):
		await physics_frame
	_assert(not enemy_apc.is_alive() and _veh_destroyed_count >= 1, "Enemy M113 destroyed by 2 B41 hits with cook-off signal")

	# 6. Mortar Designator strike + cooldown
	var called: bool = mortar.force_call_strike(Vector3(0.0, 0.0, -35.0))
	_assert(called and _mortar_called >= 1 and mortar.get_ready_ratio() < 0.1, "Mortar Designator called 82mm barrage & started cooldown")
	_assert(not mortar.force_call_strike(Vector3(0.0, 0.0, -35.0)), "Hostile Probe: Mortar Designator rejected spam call during cooldown")

	# 7. AudioManager runtime crossfade & clean disconnect
	audio.call("start_chapter_ambience", "ch01_xa_mat_1977")
	audio.call("set_combat_intensity", 0.9)
	audio.call("stop_all_gameplay_audio")
	vfx.clear_all_vfx()
	ballistics.clear_all_projectiles()

	if eb.is_connected("vehicle_destroyed", _on_vehicle_destroyed):
		eb.disconnect("vehicle_destroyed", _on_vehicle_destroyed)
	if eb.is_connected("squad_member_revived", _on_squad_member_revived):
		eb.disconnect("squad_member_revived", _on_squad_member_revived)
	if eb.is_connected("destructible_breached", _on_destructible_breached):
		eb.disconnect("destructible_breached", _on_destructible_breached)
	if eb.is_connected("mortar_strike_called", _on_mortar_strike_called):
		eb.disconnect("mortar_strike_called", _on_mortar_strike_called)

	arena.queue_free()
	await process_frame
	await process_frame

	print("=== QA GATE 2 SUMMARY: passed=%d failed=%d ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
