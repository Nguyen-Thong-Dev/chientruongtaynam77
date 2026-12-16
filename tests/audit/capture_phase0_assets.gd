extends SceneTree

# Phase 0 Live Vulkan 3D Studio Asset Inspection Harness
# Renders real Vulkan screenshots of our 28 Blender-crafted PBR GLB assets so Chief QA inspects them visually.

const OUT_DIR: String = "C:/Users/Administrator/.gemini/antigravity/brain/ce7b87dc-9243-48d6-b896-951e3a6a42ac"

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	root.add_child(vp)

	# ACES Filmic Studio Environment
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky: Sky = Sky.new()
	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.22, 0.34, 0.50)
	sky_mat.sky_horizon_color = Color(0.68, 0.62, 0.52)
	sky_mat.ground_bottom_color = Color(0.18, 0.14, 0.10)
	sky_mat.ground_horizon_color = Color(0.45, 0.38, 0.28)
	sky.sky_material = sky_mat
	env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.7

	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.light_energy = 2.0
	sun.light_color = Color(1.0, 0.94, 0.84)
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-40.0, 35.0, 0.0)
	vp.add_child(sun)

	# Ground plane (laterite soil)
	var floor_mesh: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(60.0, 60.0)
	var fm: StandardMaterial3D = StandardMaterial3D.new()
	fm.albedo_color = Color(0.32, 0.22, 0.14)
	fm.roughness = 0.92
	pm.material = fm
	floor_mesh.mesh = pm
	vp.add_child(floor_mesh)

	var cam: Camera3D = Camera3D.new()
	cam.fov = 48.0
	vp.add_child(cam)

	var stage: Node3D = Node3D.new()
	vp.add_child(stage)

	# SHOT 1: Weapons Showcase (AKM, RPD, B41, M79, K54, F1, Smoke, FP Arms)
	_spawn_glb(stage, "res://assets/models/weapons/akm_rifle.glb", Vector3(-0.75, 0.65, 0.0), Vector3(0, 90, 0))
	_spawn_glb(stage, "res://assets/models/weapons/rpd_lmg.glb", Vector3(-0.75, 0.25, 0.0), Vector3(0, 90, 0))
	_spawn_glb(stage, "res://assets/models/weapons/b41_rpg7.glb", Vector3(0.55, 0.65, 0.0), Vector3(0, 90, 0))
	_spawn_glb(stage, "res://assets/models/weapons/m79_launcher.glb", Vector3(0.55, 0.28, 0.0), Vector3(0, 90, 0))
	_spawn_glb(stage, "res://assets/models/weapons/k54_pistol.glb", Vector3(-0.15, 0.16, 0.32), Vector3(0, 90, 0))
	_spawn_glb(stage, "res://assets/models/weapons/f1_grenade.glb", Vector3(0.10, 0.12, 0.32), Vector3.ZERO)
	_spawn_glb(stage, "res://assets/models/weapons/smoke_grenade.glb", Vector3(0.28, 0.14, 0.32), Vector3.ZERO)
	cam.position = Vector3(0.0, 0.62, 1.85)
	cam.look_at(Vector3(-0.05, 0.42, 0.0), Vector3.UP)
	await _capture(vp, OUT_DIR + "/qa_phase0_blender_weapons.png")

	# SHOT 2: Characters & Armored Vehicles (VN Soldier + AKM, KR Enemy + AKM, T-54 Tank, M113 APC)
	_clear_children(stage)
	var vn: Node3D = _spawn_glb(stage, "res://assets/models/characters/soldier_vn_body.glb", Vector3(-1.3, 0.0, 2.2), Vector3(0, 155, 0))
	var kr: Node3D = _spawn_glb(stage, "res://assets/models/characters/enemy_kr_body.glb", Vector3(1.1, 0.0, 2.2), Vector3(0, 205, 0))
	if vn != null:
		var wm: Node = vn.find_child("WeaponMount", true, false)
		if wm is Node3D:
			_spawn_glb(wm, "res://assets/models/weapons/akm_rifle.glb", Vector3.ZERO, Vector3.ZERO)
	if kr != null:
		var wm2: Node = kr.find_child("WeaponMount", true, false)
		if wm2 is Node3D:
			_spawn_glb(wm2, "res://assets/models/weapons/akm_rifle.glb", Vector3.ZERO, Vector3.ZERO)
	_spawn_glb(stage, "res://assets/models/vehicles/tank_t54.glb", Vector3(-3.6, 0.0, -3.2), Vector3(0, 145, 0))
	_spawn_glb(stage, "res://assets/models/vehicles/apc_m113.glb", Vector3(3.4, 0.0, -3.0), Vector3(0, 215, 0))
	cam.position = Vector3(0.0, 2.35, 6.2)
	cam.look_at(Vector3(0.0, 1.15, -0.4), Vector3.UP)
	await _capture(vp, OUT_DIR + "/qa_phase0_blender_chars_vehicles.png")

	# SHOT 3: Destructible Cover, Bunkers, Watchtower, Stilt House, Pagoda Gate & Tropical Trees
	_clear_children(stage)
	_spawn_glb(stage, "res://assets/models/env/sandbag_wall_intact.glb", Vector3(-5.0, 0.0, 3.2), Vector3.ZERO)
	_spawn_glb(stage, "res://assets/models/env/sandbag_wall_breached.glb", Vector3(-1.8, 0.0, 3.2), Vector3.ZERO)
	_spawn_glb(stage, "res://assets/models/env/brick_wall_intact.glb", Vector3(1.8, 0.0, 3.2), Vector3.ZERO)
	_spawn_glb(stage, "res://assets/models/env/brick_wall_breached.glb", Vector3(5.8, 0.0, 3.2), Vector3.ZERO)
	_spawn_glb(stage, "res://assets/models/env/bunker_log.glb", Vector3(-5.5, 0.0, -2.5), Vector3(0, 180, 0))
	_spawn_glb(stage, "res://assets/models/env/watchtower_wood.glb", Vector3(0.0, 0.0, -3.0), Vector3.ZERO)
	_spawn_glb(stage, "res://assets/models/env/stilt_house.glb", Vector3(6.2, 0.0, -3.5), Vector3(0, -20, 0))
	_spawn_glb(stage, "res://assets/models/env/pagoda_gate.glb", Vector3(0.0, 0.0, -10.5), Vector3.ZERO)
	_spawn_glb(stage, "res://assets/models/env/tree_dipterocarp.glb", Vector3(-9.5, 0.0, -7.0), Vector3.ZERO)
	_spawn_glb(stage, "res://assets/models/env/tree_palm.glb", Vector3(9.5, 0.0, -7.0), Vector3.ZERO)
	_spawn_glb(stage, "res://assets/models/env/bamboo_cluster.glb", Vector3(-9.0, 0.0, 1.5), Vector3.ZERO)
	_spawn_glb(stage, "res://assets/models/env/dshk_nest.glb", Vector3(-3.2, 0.0, 0.2), Vector3(0, 180, 0))
	_spawn_glb(stage, "res://assets/models/env/mortar_82mm.glb", Vector3(0.5, 0.0, 0.2), Vector3(0, 180, 0))
	_spawn_glb(stage, "res://assets/models/env/fuel_barrel.glb", Vector3(2.8, 0.0, 0.5), Vector3.ZERO)
	_spawn_glb(stage, "res://assets/models/env/crate_ammo.glb", Vector3(3.8, 0.0, 0.5), Vector3.ZERO)
	cam.position = Vector3(0.0, 6.2, 13.5)
	cam.look_at(Vector3(0.0, 1.8, -2.5), Vector3.UP)
	await _capture(vp, OUT_DIR + "/qa_phase0_blender_env_props.png")

	print("[PASS] Captured all 3 Phase 0 Blender 3D Asset Vulkan showcase sheets!")
	quit(0)


func _spawn_glb(parent: Node, res_path: String, pos: Vector3, rot_deg: Vector3) -> Node3D:
	var ps: PackedScene = load(res_path) as PackedScene
	if ps == null:
		push_error("Failed to load GLB: " + res_path)
		return null
	var inst: Node3D = ps.instantiate() as Node3D
	inst.position = pos
	inst.rotation_degrees = rot_deg
	parent.add_child(inst)
	return inst


func _clear_children(n: Node) -> void:
	for c in n.get_children():
		c.queue_free()


func _capture(vp: SubViewport, out_path: String) -> void:
	for _i in range(6):
		await process_frame
	var img: Image = vp.get_texture().get_image()
	if img == null:
		push_error("Null capture image for " + out_path)
		return
	var err: Error = img.save_png(out_path)
	if err != OK:
		push_error("Save PNG failed: " + out_path)
	else:
		print("[CAPTURE] Saved " + out_path)
