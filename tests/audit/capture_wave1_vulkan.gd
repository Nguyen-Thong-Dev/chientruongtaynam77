extends SceneTree

# QA Gate 1 Live Vulkan Close-Up Screenshot Harness
# Renders real First-Person Gameplay scenes with Blender Viewmodels, Shaders, ACES Lighting, VFX, and Touch Controls!

const OUT_DIR: String = "C:/Users/Administrator/.gemini/antigravity/brain/ce7b87dc-9243-48d6-b896-951e3a6a42ac"

func _init() -> void:
	create_timer(25.0).timeout.connect(func() -> void:
		printerr("[TIMEOUT] capture_wave1_vulkan exceeded 25s watchdog!")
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

	# Environment Lighting (ACES + Chapter presets)
	var env_light: EnvironmentLighting = EnvironmentLighting.new()
	vp.add_child(env_light)
	env_light.apply_chapter_preset("ch02_lo_go_1977")

	# Terrain plane with our custom procedural terrain_splat.gdshader!
	var ground_mesh: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(120.0, 120.0)
	pm.subdivide_width = 24
	pm.subdivide_depth = 24
	var t_shader: Shader = load("res://assets/shaders/terrain_splat.gdshader") as Shader
	var t_mat: ShaderMaterial = ShaderMaterial.new()
	t_mat.shader = t_shader
	pm.material = t_mat
	ground_mesh.mesh = pm
	vp.add_child(ground_mesh)

	var ground_body: StaticBody3D = StaticBody3D.new()
	ground_body.collision_layer = GameConstants.LAYER_WORLD_STATIC
	var gcol: CollisionShape3D = CollisionShape3D.new()
	var gbox: BoxShape3D = BoxShape3D.new()
	gbox.size = Vector3(120.0, 1.0, 120.0)
	gcol.shape = gbox
	ground_body.position = Vector3(0.0, -0.5, 0.0)
	ground_body.add_child(gcol)
	vp.add_child(ground_body)

	# Populate a scenic battle vignette ahead of the player (-Z)
	_spawn_glb(vp, "res://assets/models/env/sandbag_wall_intact.glb", Vector3(0.0, 0.0, -2.8), Vector3.ZERO)
	_spawn_glb(vp, "res://assets/models/env/bunker_log.glb", Vector3(2.8, 0.0, -14.0), Vector3(0.0, 165.0, 0.0))
	_spawn_glb(vp, "res://assets/models/env/watchtower_wood.glb", Vector3(-6.5, 0.0, -19.0), Vector3(0.0, 22.0, 0.0))
	_spawn_glb(vp, "res://assets/models/env/stilt_house.glb", Vector3(10.5, 0.0, -22.0), Vector3(0.0, -30.0, 0.0))
	_spawn_glb(vp, "res://assets/models/env/tree_dipterocarp.glb", Vector3(-11.0, 0.0, -14.0), Vector3.ZERO)
	_spawn_glb(vp, "res://assets/models/env/tree_dipterocarp.glb", Vector3(12.0, 0.0, -12.0), Vector3(0.0, 75.0, 0.0))
	_spawn_glb(vp, "res://assets/models/env/tree_palm.glb", Vector3(-4.0, 0.0, -24.0), Vector3(0.0, 45.0, 0.0))
	_spawn_glb(vp, "res://assets/models/env/bamboo_cluster.glb", Vector3(6.2, 0.0, -8.5), Vector3.ZERO)
	_spawn_glb(vp, "res://assets/models/env/fuel_barrel.glb", Vector3(-1.8, 0.0, -11.5), Vector3.ZERO)
	_spawn_glb(vp, "res://assets/models/vehicles/tank_t54.glb", Vector3(-8.5, 0.0, -10.5), Vector3(0.0, -18.0, 0.0))

	# Squadmate on left & Khmer Rouge enemy dead-ahead for iron-sight alignment test!
	var ally: Node3D = _spawn_glb(vp, "res://assets/models/characters/soldier_vn_body.glb", Vector3(-2.6, 0.0, -4.6), Vector3(0.0, -12.0, 0.0))
	if ally != null:
		var awm: Node = ally.find_child("WeaponMount", true, false)
		if awm is Node3D:
			_spawn_glb(awm, "res://assets/models/weapons/rpd_lmg.glb", Vector3.ZERO, Vector3.ZERO)
	var enemy: Node3D = _spawn_glb(vp, "res://assets/models/characters/enemy_kr_body.glb", Vector3(0.0, 0.0, -11.5), Vector3(0.0, 180.0, 0.0))
	if enemy != null:
		var ewm: Node = enemy.find_child("WeaponMount", true, false)
		if ewm is Node3D:
			_spawn_glb(ewm, "res://assets/models/weapons/akm_rifle.glb", Vector3.ZERO, Vector3.ZERO)

	var vfx: CombatVFXManager = CombatVFXManager.new()
	vp.add_child(vfx)
	var ballistics: ProjectileBallistics = ProjectileBallistics.new()
	vp.add_child(ballistics)

	# PlayerController with Blender FP Viewmodel!
	var player: PlayerController = PlayerController.new()
	player.position = Vector3(0.0, 0.05, 0.0)
	vp.add_child(player)
	await physics_frame
	await physics_frame

	var ws: WeaponSystem = player.get_weapon_system()
	ws.set_ballistics_ref(ballistics)
	ws.configure_loadout("akm", "b41")
	player.get_camera().current = true

	# Add TouchControlsOverlay & ScreenFeedback overlay inside SubViewport for complete visual test
	var screen_fx: ColorRect = ColorRect.new()
	screen_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sfx_mat: ShaderMaterial = ShaderMaterial.new()
	sfx_mat.shader = load("res://assets/shaders/screen_feedback.gdshader") as Shader
	screen_fx.material = sfx_mat
	vp.add_child(screen_fx)

	var touch: TouchControlsOverlay = TouchControlsOverlay.new()
	touch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vp.add_child(touch)

	# SHOT 1: First-Person AKM Hipfire + Golden Jungle Dawn + Squadmate + Touch Controls
	for _i in range(12):
		await process_frame
	await _capture(vp, OUT_DIR + "/qa_w1_fp_akm_hipfire_touch.png")

	# SHOT 2: First-Person AKM ADS Iron Sights aligned directly on Khmer Rouge enemy!
	ws.set_ads(true)
	sfx_mat.set_shader_parameter("ads_vignette", 0.55)
	for _i in range(28):
		await physics_frame
		await process_frame
	await _capture(vp, OUT_DIR + "/qa_w1_fp_akm_ads_ironsights.png")

	# SHOT 3: Monsoon Night (Ch01) + B41 RPG-7 + Illumination Flare + HDR Explosion + Volumetric Smoke + Tracers + Damage/Suppression Shader!
	ws.set_ads(false)
	ws.equip_slot(1) # B41
	env_light.apply_chapter_preset("ch01_xa_mat_1977")
	env_light.spawn_illumination_flare(Vector3(-2.0, 18.0, -14.0), 30.0)
	vfx.spawn_explosion(Vector3(2.8, 1.2, -13.5), 8.0, 1.3)
	vfx.spawn_smoke_screen(Vector3(-3.5, 0.2, -9.0), 5.0, 15.0)
	vfx.spawn_tracer(Vector3(-2.4, 1.4, -4.8), Vector3(1.5, 1.5, -13.0), true)
	vfx.spawn_tracer(Vector3(2.4, 1.5, -13.0), Vector3(0.4, 1.6, -2.0), false)
	sfx_mat.set_shader_parameter("ads_vignette", 0.0)
	sfx_mat.set_shader_parameter("damage_alpha", 0.45)
	sfx_mat.set_shader_parameter("suppression_alpha", 0.55)
	for _i in range(12):
		await physics_frame
		await process_frame
	await _capture(vp, OUT_DIR + "/qa_w1_fp_b41_night_combat.png")

	print("[PASS] Captured all 3 Wave 1 Live Vulkan FP Screenshots!")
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
