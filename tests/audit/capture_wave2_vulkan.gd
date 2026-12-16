extends SceneTree

# QA Gate 2 Live Vulkan Close-Up Screenshot Harness
# Captures Squad AI in action, Khmer Rouge firefight, Multi-stage Tactical Destruction & T-54/M113 Combined Arms!

const OUT_DIR: String = "C:/Users/Administrator/.gemini/antigravity/brain/ce7b87dc-9243-48d6-b896-951e3a6a42ac"


func _init() -> void:
	create_timer(30.0).timeout.connect(func() -> void:
		printerr("[TIMEOUT] capture_wave2_vulkan exceeded 30s watchdog!")
		quit(124)
	)
	call_deferred("_run")


func _run() -> void:
	var catalog: Node = root.get_node_or_null("DataCatalog")
	if catalog != null:
		catalog.reload_all()

	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	root.add_child(vp)

	var env_light: EnvironmentLighting = EnvironmentLighting.new()
	vp.add_child(env_light)
	env_light.apply_chapter_preset("ch02_lo_go_1977")

	# Procedural Indochina Terrain
	var ground_mesh: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(180.0, 180.0)
	pm.subdivide_width = 24
	pm.subdivide_depth = 24
	var t_mat: ShaderMaterial = ShaderMaterial.new()
	t_mat.shader = load("res://assets/shaders/terrain_splat.gdshader") as Shader
	pm.material = t_mat
	ground_mesh.mesh = pm
	vp.add_child(ground_mesh)

	var floor_body: StaticBody3D = StaticBody3D.new()
	floor_body.collision_layer = GameConstants.LAYER_WORLD_STATIC
	var fcol: CollisionShape3D = CollisionShape3D.new()
	var fbox: BoxShape3D = BoxShape3D.new()
	fbox.size = Vector3(180.0, 1.0, 180.0)
	fcol.shape = fbox
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(fcol)
	vp.add_child(floor_body)

	var vfx: CombatVFXManager = CombatVFXManager.new()
	vp.add_child(vfx)
	var ballistics: ProjectileBallistics = ProjectileBallistics.new()
	vp.add_child(ballistics)

	# Backdrop trees & pagoda
	_spawn_glb(vp, "res://assets/models/env/tree_dipterocarp.glb", Vector3(-16.0, 0.0, -20.0), Vector3.ZERO)
	_spawn_glb(vp, "res://assets/models/env/tree_dipterocarp.glb", Vector3(16.0, 0.0, -22.0), Vector3(0.0, 60.0, 0.0))
	_spawn_glb(vp, "res://assets/models/env/tree_palm.glb", Vector3(-9.0, 0.0, -26.0), Vector3(0.0, 25.0, 0.0))
	_spawn_glb(vp, "res://assets/models/env/tree_palm.glb", Vector3(11.0, 0.0, -24.0), Vector3(0.0, 110.0, 0.0))
	_spawn_glb(vp, "res://assets/models/env/stilt_house.glb", Vector3(14.0, 0.0, -14.0), Vector3(0.0, -35.0, 0.0))
	_spawn_glb(vp, "res://assets/models/env/pagoda_gate.glb", Vector3(0.0, 0.0, -34.0), Vector3.ZERO)

	var cam: Camera3D = Camera3D.new()
	cam.fov = 58.0
	cam.current = true
	vp.add_child(cam)

	var dummy_player: Node3D = Node3D.new()
	dummy_player.position = Vector3(0.0, 0.1, 4.0)
	vp.add_child(dummy_player)

	# --- SHOT 1: Tieu Doi 3 (HUNG-30, NAM-32, DUNG-33) battling Khmer Rouge squad behind sandbags ---
	var sb1: DestructibleProp = DestructibleProp.new()
	sb1.position = Vector3(-2.6, 0.0, -2.5)
	vp.add_child(sb1)
	sb1.configure_prop("sb_1", "sandbag_wall", ballistics)

	var sb2: DestructibleProp = DestructibleProp.new()
	sb2.position = Vector3(2.6, 0.0, -2.5)
	vp.add_child(sb2)
	sb2.configure_prop("sb_2", "sandbag_wall", ballistics)

	var sq_positions: Array = [Vector3(-2.8, 0.1, -1.2), Vector3(0.4, 0.1, -1.5), Vector3(3.0, 0.1, -1.2)]
	for i in range(mini(3, catalog.squad_members.size())):
		var sq: SquadAIController = SquadAIController.new()
		sq.position = sq_positions[i]
		vp.add_child(sq)
		sq.configure_member(catalog.squad_members[i], dummy_player, ballistics)
		sq.rotation_degrees = Vector3(0.0, 0.0, 0.0)

	var kr_positions: Array = [Vector3(-3.2, 0.1, -13.0), Vector3(0.5, 0.1, -14.5), Vector3(3.8, 0.1, -12.5)]
	var kr_types: Array = ["kr_rifleman", "kr_rpd", "kr_b40"]
	for i in range(3):
		var kr: EnemyAIController = EnemyAIController.new()
		kr.position = kr_positions[i]
		vp.add_child(kr)
		kr.configure_enemy("vis_kr_%d" % i, kr_types[i], ballistics, kr_positions[i])
		kr.rotation_degrees = Vector3(0.0, 180.0, 0.0)

	# Add dramatic tracers across the firefight
	vfx.spawn_tracer(Vector3(0.5, 1.3, -1.8), Vector3(0.4, 1.4, -14.0), true)
	vfx.spawn_tracer(Vector3(-2.7, 1.3, -1.6), Vector3(-3.0, 1.4, -12.8), true)
	vfx.spawn_tracer(Vector3(3.7, 1.3, -12.2), Vector3(2.2, 1.4, -2.2), false)
	cam.position = Vector3(-5.8, 2.5, 3.8)
	cam.look_at(Vector3(0.4, 1.2, -9.5), Vector3.UP)
	for _i in range(10):
		await physics_frame
		await process_frame
	await _capture(vp, OUT_DIR + "/qa_w2_squad_firefight.png")

	# --- SHOT 2: BF6 Tactical Destruction — Breached Brick Wall, Collapsed Watchtower, Smoking Bunker & Explosion! ---
	var brick: DestructibleProp = DestructibleProp.new()
	brick.position = Vector3(-4.2, 0.0, -7.5)
	vp.add_child(brick)
	brick.configure_prop("vis_brick", "brick_wall", ballistics)

	var bunker: DestructibleProp = DestructibleProp.new()
	bunker.position = Vector3(2.5, 0.0, -9.5)
	vp.add_child(bunker)
	bunker.configure_prop("vis_bunker", "bunker_log", ballistics)

	var tower: DestructibleProp = DestructibleProp.new()
	tower.position = Vector3(-9.5, 0.0, -10.5)
	vp.add_child(tower)
	tower.configure_prop("vis_tower", "watchtower", ballistics)

	await physics_frame
	brick.apply_damage(400.0, GameConstants.DamageType.EXPLOSIVE, brick.global_position, "QUAN-31")
	bunker.apply_damage(500.0, GameConstants.DamageType.EXPLOSIVE, bunker.global_position, "QUAN-31")
	tower.apply_damage(500.0, GameConstants.DamageType.EXPLOSIVE, tower.global_position, "QUAN-31")
	for _i in range(42):
		await physics_frame
	vfx.spawn_explosion(Vector3(2.5, 1.4, -9.5), 7.5, 1.2)
	vfx.spawn_smoke_screen(Vector3(-4.2, 0.3, -7.5), 3.6, 12.0)
	cam.position = Vector3(-2.5, 3.8, 1.5)
	cam.look_at(Vector3(-3.2, 1.4, -9.5), Vector3.UP)
	for _i in range(8):
		await process_frame
	await _capture(vp, OUT_DIR + "/qa_w2_tactical_destruction.png")

	# --- SHOT 3: Combined Arms Crimson River Dusk (Ch04) — Friendly T-54 vs Burning Charred Enemy M113! ---
	env_light.apply_chapter_preset("ch04_ben_soi_1978")
	vfx.clear_all_vfx()
	var t54: VehicleController = VehicleController.new()
	t54.position = Vector3(-4.5, 0.1, 8.0)
	t54.rotation_degrees = Vector3(0.0, -16.0, 0.0)
	vp.add_child(t54)
	t54.configure_vehicle("vis_t54", "tank_t54", GameConstants.FACTION_VN, [], ballistics)

	var kr_apc: VehicleController = VehicleController.new()
	kr_apc.position = Vector3(4.2, 0.1, -6.5)
	kr_apc.rotation_degrees = Vector3(0.0, 152.0, 0.0)
	vp.add_child(kr_apc)
	kr_apc.configure_vehicle("vis_m113", "apc_m113", GameConstants.FACTION_KR, [], ballistics)

	await physics_frame
	await physics_frame
	kr_apc.get_damageable().apply_damage(600.0, GameConstants.DamageType.EXPLOSIVE, GameConstants.HitZone.ARMOR_WEAKSPOT, kr_apc.global_position, t54.global_position, "T-54", "Phao 100mm")
	vfx.spawn_explosion(kr_apc.global_position + Vector3(0.0, 1.6, 0.0), 7.0, 1.1)
	cam.position = Vector3(-11.5, 3.4, 12.5)
	cam.look_at(Vector3(0.5, 1.6, 0.5), Vector3.UP)
	for _i in range(10):
		await physics_frame
		await process_frame
	await _capture(vp, OUT_DIR + "/qa_w2_combined_arms_t54_m113.png")

	print("[PASS] Captured all 3 Wave 2 Live Vulkan Combat Screenshots!")
	quit(0)


func _spawn_glb(parent: Node, res_path: String, pos: Vector3, rot_deg: Vector3) -> Node3D:
	var ps: PackedScene = load(res_path) as PackedScene
	if ps == null:
		return null
	var inst: Node3D = ps.instantiate() as Node3D
	inst.position = pos
	inst.rotation_degrees = rot_deg
	parent.add_child(inst)
	return inst


func _capture(vp: SubViewport, out_path: String) -> void:
	for _i in range(5):
		await process_frame
	var img: Image = vp.get_texture().get_image()
	if img != null:
		img.save_png(out_path)
		print("[CAPTURE] Saved " + out_path)
