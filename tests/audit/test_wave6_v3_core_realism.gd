extends SceneTree

# Official QA Gate 6 Master Suite -- V3.0 Tactical Realism Core Foundation
# Runs seamlessly in BOTH Headless and Live Vulkan modes.
# Verifies:
#   1. MPFB2 53-bone Skeletal Rigs (VN/KR >= 50 bones, >= 14 clips, hand_r mount, head tracking) & fp_arms (>= 50 bones, >= 6 clips)
#   2. All 5 Weapons mechanical sub-parts (AKM/RPD/B41/M79/K54), physical ballistics, foliage pass-through, decals & shell casings
#   3. 100% Solid Prop Collisions (WOOD/ROCK/METAL), Cover Graph >= 120, Foliage Clusters >= 100 & Undergrowth Stealth
#   4. Zero Parachute Flares across ALL 6 maps (ch00_thao_truong .. ch05_phnom_penh_1979)
#   5. Slow Tactical Pacing (Walk/Sprint/Prone, ZERO Slide), Self-Bandage (<75% heal, <=45% passive cap), Ping & Mortar Lock
#   6. CoD Autonomous Squad AI (AUTONOMOUS default + Ping response) & Fair 110-deg Enemy Perception (Zero Wallhack)
#   7. iOS Double-Touch Immunity (DEVICE_ID_EMULATION ignored), Minimalist HUD (zero minimap), HUD Layout Editor & Menu Loadout Survival
#   8. Live Vulkan Draw Calls (< 350 across all 6 maps) & 10 Close-Up High-Clarity QA Screenshots (incl. iPhone 19.5:9)

const MAX_V3_DRAW_CALLS: int = 350
const OUT_DIR: String = "C:/Users/Administrator/.gemini/antigravity/brain/ce7b87dc-9243-48d6-b896-951e3a6a42ac"

const REQUIRED_SOLDIER_CLIPS: Array[String] = [
	"idle_ready",
	"walk_tactical",
	"run_combat",
	"crouch_idle",
	"prone_idle",
	"aim_fire",
	"reload",
	"suppressed_duck",
	"hit_flinch",
	"downed_idle",
	"death_front",
	"death_back",
]

const REQUIRED_FP_ARMS_CLIPS: Array[String] = [
	"idle_hold",
	"fire_recoil",
	"reload_rifle",
	"grenade_throw",
	"bandage_wrap",
	"sprint_low",
]

var _passed: int = 0
var _failed: int = 0

# Signal telemetry counters (connected/disconnected cleanly via named handlers)
var _explosion_count: int = 0
var _impact_materials: Dictionary = {}
var _ping_count: int = 0
var _ads_toggle_count: int = 0
var _crouch_press_count: int = 0
var _prone_press_count: int = 0
var _pause_toggle_count: int = 0


func _init() -> void:
	create_timer(85.0).timeout.connect(func() -> void:
		printerr("[TIMEOUT] test_wave6_v3_core_realism exceeded 85s watchdog!")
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


func _wait_frames(n: int = 4) -> void:
	for _i in range(n):
		await physics_frame
		await process_frame


func _save_shot(vp: Viewport, fname: String) -> void:
	await RenderingServer.frame_post_draw
	var tex: ViewportTexture = vp.get_texture()
	if tex == null:
		printerr("  [SHOT FAIL] Null viewport texture for %s" % fname)
		return
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		printerr("  [SHOT FAIL] Empty image for %s" % fname)
		return
	var full_path: String = OUT_DIR + "/" + fname
	var err: Error = img.save_png(full_path)
	if err == OK:
		print("  [SHOT] Saved %s (%dx%d)" % [fname, img.get_width(), img.get_height()])
	else:
		printerr("  [SHOT FAIL] Could not save %s (err=%d)" % [fname, int(err)])


func _on_explosion_occurred(_pos: Vector3, _rad: float, _int: float, _dtype: int) -> void:
	_explosion_count += 1


func _on_bullet_impact(_pos: Vector3, _nrm: Vector3, surface_mat: int, _is_exp: bool) -> void:
	_impact_materials[surface_mat] = int(_impact_materials.get(surface_mat, 0)) + 1


func _on_tactical_ping_issued(_pos: Vector3, _node: Node, _kind: String) -> void:
	_ping_count += 1


func _on_touch_ads_toggled() -> void:
	_ads_toggle_count += 1


func _on_touch_crouch_pressed() -> void:
	_crouch_press_count += 1


func _on_touch_prone_pressed() -> void:
	_prone_press_count += 1


func _on_request_pause_toggle() -> void:
	_pause_toggle_count += 1


func _has_anim_clip(ap: AnimationPlayer, short_name: String) -> bool:
	if ap == null:
		return false
	if ap.has_animation(StringName(short_name)):
		return true
	var anims: PackedStringArray = ap.get_animation_list()
	for raw_n in anims:
		if raw_n == short_name or raw_n.ends_with("/" + short_name):
			return true
	return false


func _count_non_reset_clips(ap: AnimationPlayer) -> int:
	if ap == null:
		return 0
	var count: int = 0
	for raw_n in ap.get_animation_list():
		if raw_n != "RESET":
			count += 1
	return count


func _find_bone_attachment(root_node: Node, bone_name_target: String) -> BoneAttachment3D:
	if root_node is BoneAttachment3D:
		var ba: BoneAttachment3D = root_node as BoneAttachment3D
		if ba.bone_name == bone_name_target:
			return ba
	for child in root_node.get_children():
		var found: BoneAttachment3D = _find_bone_attachment(child, bone_name_target)
		if found != null:
			return found
	return null


func _sample_live_draw_calls() -> int:
	await RenderingServer.frame_post_draw
	var dc: int = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	if dc <= 0:
		dc = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	return dc


func _freeze_battle_enemies(battle: Node) -> void:
	var md: MissionDirector = battle.call("get_mission_director") as MissionDirector
	if md == null:
		return
	for en in get_nodes_in_group("enemy"):
		if is_instance_valid(en):
			en.set_physics_process(false)
			en.set_process(false)


func _connect_eb_probes(eb: Node) -> void:
	if eb == null:
		return
	eb.connect("explosion_occurred", _on_explosion_occurred)
	eb.connect("bullet_impact", _on_bullet_impact)
	eb.connect("tactical_ping_issued", _on_tactical_ping_issued)
	eb.connect("touch_ads_toggled", _on_touch_ads_toggled)
	eb.connect("touch_crouch_pressed", _on_touch_crouch_pressed)
	eb.connect("touch_prone_pressed", _on_touch_prone_pressed)
	eb.connect("request_pause_toggle", _on_request_pause_toggle)


func _disconnect_eb_probes(eb: Node) -> void:
	if eb == null or not is_instance_valid(eb):
		return
	var pairs: Array = [
		["explosion_occurred", _on_explosion_occurred],
		["bullet_impact", _on_bullet_impact],
		["tactical_ping_issued", _on_tactical_ping_issued],
		["touch_ads_toggled", _on_touch_ads_toggled],
		["touch_crouch_pressed", _on_touch_crouch_pressed],
		["touch_prone_pressed", _on_touch_prone_pressed],
		["request_pause_toggle", _on_request_pause_toggle],
	]
	for p_item in pairs:
		var p: Array = p_item as Array
		var sname: String = str(p[0])
		var cb: Callable = p[1] as Callable
		if eb.is_connected(sname, cb):
			eb.disconnect(sname, cb)


func _run() -> void:
	var is_headless: bool = (DisplayServer.get_name() == "headless")
	print("=== QA GATE 6: V3.0 TACTICAL REALISM MASTER AUDIT & VULKAN CAPTURES (headless=%s) ===" % str(is_headless))

	var catalog: Node = root.get_node_or_null("DataCatalog")
	var cs: Node = root.get_node_or_null("CampaignState")
	var eb: Node = root.get_node_or_null("EventBus")
	var audio: Node = root.get_node_or_null("AudioManager")
	_assert(catalog != null and cs != null and eb != null and audio != null, "All 4 core Autoloads active")
	catalog.reload_all()
	_connect_eb_probes(eb)

	# Run isolated unit/physics realism suites first (fast, deterministic, zero interference)
	await _test_group1_skeletal_rigs()
	await _test_group2_weapons_and_ballistics()
	await _test_group5_pacing_bandage_ping_mortar()
	await _test_group6_autonomous_squad_and_fair_enemy()

	# Run full Main.tscn Live Campaign & Sandbox suite (+ Live Vulkan Draw Calls + 10 Screenshots)
	await _test_live_world_hud_and_vulkan(is_headless, cs, eb)

	_disconnect_eb_probes(eb)
	if audio != null and audio.has_method("stop_all_gameplay_audio"):
		audio.call("stop_all_gameplay_audio")
	await _wait_frames(3)

	print("=== QA GATE 6 V3.0 SUMMARY: passed=%d failed=%d ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


# ==============================================================================
# GROUP 1: SKELETAL RIGS & ANIMATIONS (VN, KR, FP_ARMS)
# ==============================================================================

func _test_group1_skeletal_rigs() -> void:
	print("--- [GROUP 1] SKELETAL RIGS & ANIMATIONS ---")
	var stage: Node3D = Node3D.new()
	stage.name = "QA_Group1_SkeletalStage"
	root.add_child(stage)

	var body_specs: Array = [
		{"label": "VN Soldier", "body": "res://assets/models/characters/soldier_vn_body.glb", "weapon": "res://assets/models/weapons/akm_rifle.glb"},
		{"label": "KR Enemy", "body": "res://assets/models/characters/enemy_kr_body.glb", "weapon": "res://assets/models/weapons/rpd_lmg.glb"},
	]
	for spec_v in body_specs:
		var spec: Dictionary = spec_v as Dictionary
		var lbl: String = str(spec["label"])
		var rig: CharacterRigAnimator = CharacterRigAnimator.new()
		stage.add_child(rig)
		var ok: bool = rig.setup(str(spec["body"]), str(spec["weapon"]))
		var skel: Skeleton3D = rig.get_skeleton()
		var ap: AnimationPlayer = rig.get_animation_player()
		var bone_count: int = skel.get_bone_count() if skel != null else 0
		var clip_count: int = rig.get_animation_count()

		_assert(ok and skel != null and bone_count >= 50, "[%s] Skeleton3D loaded with >= 50 bones (got %d)" % [lbl, bone_count])
		_assert(ap != null and clip_count >= 14, "[%s] AnimationPlayer loaded >= 14 clips (got %d)" % [lbl, clip_count])

		var missing_clips: Array[String] = []
		for cname in REQUIRED_SOLDIER_CLIPS:
			if not _has_anim_clip(ap, cname):
				missing_clips.append(cname)
		_assert(missing_clips.is_empty(), "[%s] All 12 core combat clips present (missing=%s)" % [lbl, str(missing_clips)])

		var ba: BoneAttachment3D = _find_bone_attachment(rig, "hand_r")
		_assert(ba != null and ba.get_child_count() >= 1, "[%s] Weapon mounted onto hand_r BoneAttachment3D" % lbl)

		rig.play_state("idle_ready", 0.0, true)
		if ap != null:
			ap.advance(0.1)
		await process_frame
		var stand_head_y: float = rig.get_head_world_pos().y

		rig.play_state("prone_idle", 0.0, true)
		if ap != null:
			ap.advance(0.25)
		await process_frame
		var prone_head_y: float = rig.get_head_world_pos().y
		_assert(stand_head_y > prone_head_y + 0.30, "[%s] get_head_world_pos() tracks bone posture (stand=%.2fm -> prone=%.2fm)" % [lbl, stand_head_y, prone_head_y])

	# fp_arms.glb verification via FPViewmodelAnimator
	var fp_anim: FPViewmodelAnimator = FPViewmodelAnimator.new()
	stage.add_child(fp_anim)
	fp_anim.setup_arms()
	var fp_skel: Skeleton3D = fp_anim.get_skeleton()
	var fp_ap: AnimationPlayer = fp_anim.get_animation_player()
	var fp_bones: int = fp_skel.get_bone_count() if fp_skel != null else 0
	var fp_clips: int = _count_non_reset_clips(fp_ap)
	_assert(fp_skel != null and fp_bones >= 50, "[fp_arms.glb] Skeleton3D loaded with >= 50 bones (got %d)" % fp_bones)
	_assert(fp_ap != null and fp_clips >= 6, "[fp_arms.glb] AnimationPlayer loaded >= 6 clips (got %d)" % fp_clips)
	var missing_fp: Array[String] = []
	for cname in REQUIRED_FP_ARMS_CLIPS:
		if not _has_anim_clip(fp_ap, cname):
			missing_fp.append(cname)
	_assert(missing_fp.is_empty(), "[fp_arms.glb] All 6 required FP arms clips present (missing=%s)" % str(missing_fp))

	stage.queue_free()
	await _wait_frames(2)


# ==============================================================================
# GROUP 2: ALL 5 WEAPONS SUB-PARTS, RELOADS, PHYSICAL BALLISTICS, DECALS & SHELLS
# ==============================================================================

func _test_group2_weapons_and_ballistics() -> void:
	print("--- [GROUP 2] 5 WEAPONS SUB-PARTS, BALLISTICS, 9-MATERIAL IMPACTS, DECALS & SHELLS ---")
	var arena: Node3D = Node3D.new()
	arena.name = "QA_Group2_WeaponsArena"
	root.add_child(arena)

	var floor_body: StaticBody3D = _make_solid_box("FloorDirt", Vector3(120.0, 1.0, 120.0), Vector3(0.0, -0.5, 0.0), GameConstants.LAYER_WORLD_STATIC, GameConstants.SurfaceMaterial.DIRT)
	arena.add_child(floor_body)

	# Pass-through foliage canopy at z=-6, solid WOOD wall behind it at z=-12, ROCK at x=-5, DIRT bank at x=+5
	var fol_body: StaticBody3D = _make_solid_box("FoliageCanopy", Vector3(6.0, 4.0, 1.2), Vector3(0.0, 1.6, -6.0), GameConstants.LAYER_FOLIAGE_HIT, GameConstants.SurfaceMaterial.FOLIAGE)
	arena.add_child(fol_body)

	var wood_wall: StaticBody3D = _make_solid_box("SolidWoodWall", Vector3(6.0, 4.0, 0.8), Vector3(0.0, 1.8, -12.0), GameConstants.LAYER_WORLD_STATIC, GameConstants.SurfaceMaterial.WOOD)
	arena.add_child(wood_wall)

	var rock_wall: StaticBody3D = _make_solid_box("SolidRockWall", Vector3(4.0, 4.0, 0.8), Vector3(-6.0, 1.8, -12.0), GameConstants.LAYER_WORLD_STATIC, GameConstants.SurfaceMaterial.ROCK)
	arena.add_child(rock_wall)

	var ballistics: ProjectileBallistics = ProjectileBallistics.new()
	arena.add_child(ballistics)
	var vfx: CombatVFXManager = CombatVFXManager.new()
	arena.add_child(vfx)
	var player: PlayerController = PlayerController.new()
	player.position = Vector3(0.0, 0.1, 0.0)
	arena.add_child(player)

	await _wait_frames(3)
	var ws: WeaponSystem = player.get_weapon_system()
	ws.set_ballistics_ref(ballistics)
	var fpa: FPViewmodelAnimator = ws.get_viewmodel_animator()
	_assert(ws != null and fpa != null, "WeaponSystem and FPViewmodelAnimator bound cleanly")

	# 2a. AKM sub-parts + AUTO <-> SEMI fire mode toggle
	ws.configure_loadout(GameConstants.WEAPON_AKM, GameConstants.WEAPON_RPD)
	ws.equip_slot(0)
	await process_frame
	_assert(
		fpa.get_cached_part("Magazine") != null
		and fpa.get_cached_part("BoltCarrier") != null
		and fpa.get_cached_part("SelectorSwitch") != null,
		"[AKM] Cached sub-parts Magazine, BoltCarrier & SelectorSwitch present"
	)
	var fm0: int = ws.get_fire_mode()
	ws.toggle_fire_mode()
	var fm1: int = ws.get_fire_mode()
	ws.toggle_fire_mode()
	var fm2: int = ws.get_fire_mode()
	_assert(
		fm0 == GameConstants.FireMode.AUTO and fm1 == GameConstants.FireMode.SEMI and fm2 == GameConstants.FireMode.AUTO,
		"[AKM] Fire mode selector toggles cleanly AUTO -> SEMI -> AUTO"
	)

	# 2b. RPD sub-parts + Bipod auto-deploys when prone
	ws.equip_slot(1)
	await _wait_frames(2)
	_assert(
		fpa.get_cached_part("DrumMag") != null
		and fpa.get_cached_part("TopCover") != null
		and fpa.get_cached_part("Bipod") != null,
		"[RPD] Cached sub-parts DrumMag, TopCover & Bipod present"
	)
	_assert(not ws.bipod_deployed, "[RPD] Bipod folded while standing in open")
	player.trigger_simulated_prone()
	await _wait_frames(6)
	_assert(player.is_prone() and ws.bipod_deployed, "[RPD] Bipod auto-deploys when player enters PRONE")
	player.trigger_simulated_prone()
	await _wait_frames(4)

	# 2c. B41 PG7_Warhead hides on launch + backblast VFX spawned
	ws.configure_loadout(GameConstants.WEAPON_B41, GameConstants.WEAPON_M79)
	ws.equip_slot(0)
	await _wait_frames(2)
	var warhead: Node3D = fpa.get_cached_part("PG7_Warhead")
	_assert(warhead != null and warhead.visible, "[B41] PG7_Warhead present and visible while loaded")
	vfx.clear_all_vfx()
	ws.set_firing(true)
	for _bf in range(40):
		await physics_frame
		await process_frame
		if int(ws.get_ammo_state().get("mag", 1)) == 0:
			break
	ws.set_firing(false)
	await _wait_frames(2)
	var b41_vfx_counts: Dictionary = vfx.get_active_counts()
	_assert(
		warhead != null and not warhead.visible and int(b41_vfx_counts.get("impacts", 0)) >= 1,
		"[B41] PG7_Warhead hidden on launch & backblast exhaust spawned"
	)

	# 2d. M79 HingedBarrel + Shell40mm + 6m safe arming prevents detonation at 3m (detonates at 10m)
	ws.equip_slot(1)
	await _wait_frames(2)
	_assert(
		fpa.get_cached_part("HingedBarrel") != null and fpa.get_cached_part("Shell40mm") != null,
		"[M79] Cached sub-parts HingedBarrel & Shell40mm present"
	)
	ballistics.clear_all_projectiles()
	_explosion_count = 0
	# Fire M79 40mm from z=-9.0 directly into solid wood wall at z=-12.0 (3.0m < 6.0m safe arm!)
	ballistics.spawn_grenade_40mm(Vector3(0.0, 1.6, -9.0), Vector3.FORWARD, 58.0, 145.0, 5.5, GameConstants.FACTION_VN, "QUAN-31", 6.0, 13.5)
	for _i in range(14):
		await physics_frame
	_assert(_explosion_count == 0, "[M79] 6m safe arming prevented explosive detonation on 3m impact (explosions=%d)" % _explosion_count)

	# Verify M79 DOES detonate cleanly beyond 6m safe arming distance (10m travel)
	ballistics.spawn_grenade_40mm(Vector3(0.0, 1.6, -1.5), Vector3.FORWARD, 58.0, 145.0, 5.5, GameConstants.FACTION_VN, "QUAN-31", 6.0, 13.5)
	for _i in range(20):
		await physics_frame
	_assert(_explosion_count >= 1, "[M79] Detonated cleanly past 6m safe arming distance (explosions=%d)" % _explosion_count)

	# 2e. K54 Slide locks back on empty magazine (raise ADS first under v3.10.4 ADS-gated fire)
	ws.equip_slot(2)
	await _wait_frames(2)
	ws.set_ads(true)
	for _ka in range(25):
		await physics_frame
		await process_frame
		if ws.is_ads_fire_ready():
			break
	var k54_slide: Node3D = fpa.get_cached_part("Slide")
	_assert(k54_slide != null, "[K54] Cached sub-part Slide present")
	var slide_rest_z: float = k54_slide.position.z if k54_slide != null else 0.0
	var k54_attempts: int = 0
	while int(ws.get_ammo_state().get("mag", 0)) > 0 and k54_attempts < 16:
		k54_attempts += 1
		ws.set_firing(true)
		await physics_frame
		await physics_frame
		ws.set_firing(false)
		if int(ws.get_ammo_state().get("mag", 0)) == 0:
			break
		for _cd in range(12):
			await physics_frame
	ws.set_ads(false)
	await _wait_frames(2)
	var k54_mag_after: int = int(ws.get_ammo_state().get("mag", -1))
	var slide_empty_z: float = k54_slide.position.z if k54_slide != null else 0.0
	_assert(
		k54_mag_after == 0 and slide_empty_z > slide_rest_z + 0.025,
		"[K54] Slide locked rearward on empty mag (mag=%d, dz=+%.4fm)" % [k54_mag_after, slide_empty_z - slide_rest_z]
	)

	# 2f. Physical Ballistics: spawn_bullet -> pass through LAYER_FOLIAGE_HIT -> impact WOOD/ROCK/DIRT -> Decals + Shells
	ballistics.clear_all_projectiles()
	vfx.clear_all_vfx()
	_impact_materials.clear()

	ballistics.spawn_bullet(Vector3(0.0, 1.6, 0.0), Vector3.FORWARD, 180.0, 42.0, 2.4, player, GameConstants.FACTION_VN, "akm", "AKM 7.62mm", true, true)
	_assert(ballistics.get_active_bullet_count() >= 1, "[Ballistics] spawn_bullet() created active physical bullet projectile")
	for _i in range(12):
		await physics_frame
		await process_frame
	_assert(
		int(_impact_materials.get(GameConstants.SurfaceMaterial.FOLIAGE, 0)) >= 1
		and int(_impact_materials.get(GameConstants.SurfaceMaterial.WOOD, 0)) >= 1,
		"[Ballistics] Physical bullet passed through LAYER_FOLIAGE_HIT (leaf burst) without stopping and struck solid WOOD wall"
	)

	# Strike ROCK wall and DIRT floor
	ballistics.spawn_bullet(Vector3(-6.0, 1.6, -4.0), Vector3.FORWARD, 180.0, 42.0, 2.4, player, GameConstants.FACTION_VN, "akm", "AKM 7.62mm", false, true)
	ballistics.spawn_bullet(Vector3(4.0, 2.0, -4.0), Vector3(0.0, -1.0, -0.3).normalized(), 180.0, 42.0, 2.4, player, GameConstants.FACTION_VN, "akm", "AKM 7.62mm", false, true)
	for _i in range(10):
		await physics_frame
		await process_frame
	_assert(
		int(_impact_materials.get(GameConstants.SurfaceMaterial.ROCK, 0)) >= 1
		and int(_impact_materials.get(GameConstants.SurfaceMaterial.DIRT, 0)) >= 1,
		"[Ballistics] Solid ROCK and DIRT surface impacts triggered cleanly"
	)
	_assert(vfx.get_active_decal_count() >= 1, "[VFX] Persistent bullet decals spawned (count=%d)" % vfx.get_active_decal_count())

	# Fire live AKM shots to confirm brass shell casing ejection (allow ADS-gated fire align)
	ws.configure_loadout(GameConstants.WEAPON_AKM, GameConstants.WEAPON_B41)
	ws.equip_slot(0)
	await _wait_frames(2)
	ws.set_firing(true)
	for _sf in range(30):
		await physics_frame
		await process_frame
		if vfx.get_active_shell_count() >= 1:
			break
	ws.set_firing(false)
	await _wait_frames(2)
	_assert(vfx.get_active_shell_count() >= 1, "[VFX] Ejected brass shell casings active (count=%d)" % vfx.get_active_shell_count())

	vfx.clear_all_vfx()
	ballistics.clear_all_projectiles()
	arena.queue_free()
	await _wait_frames(2)


# ==============================================================================
# GROUP 5: TACTICAL PACING, PRONE, NO-SLIDE, BANDAGE, PASSIVE CAP, PING & MORTAR LOCK
# ==============================================================================

func _test_group5_pacing_bandage_ping_mortar() -> void:
	print("--- [GROUP 5] TACTICAL PACING, PRONE, BANDAGE, PING & MORTAR LOCK ---")
	var arena: Node3D = Node3D.new()
	arena.name = "QA_Group5_PacingArena"
	root.add_child(arena)

	arena.add_child(_make_solid_box("FlatFloor", Vector3(140.0, 1.0, 140.0), Vector3(0.0, -0.5, 0.0), GameConstants.LAYER_WORLD_STATIC, GameConstants.SurfaceMaterial.DIRT))
	var ballistics: ProjectileBallistics = ProjectileBallistics.new()
	arena.add_child(ballistics)
	var player: PlayerController = PlayerController.new()
	player.position = Vector3(0.0, 0.1, 0.0)
	arena.add_child(player)
	var mortar: MortarDesignator = MortarDesignator.new()
	arena.add_child(mortar)

	await _wait_frames(3)
	var ws: WeaponSystem = player.get_weapon_system()
	ws.set_ballistics_ref(ballistics)
	mortar.configure(player, ballistics)

	# Speed caps: Walk <= 3.3, Sprint <= 5.4, Prone <= 1.1
	player.set_simulated_input(Vector2(0.0, -1.0), false, false, false, false)
	for _i in range(22):
		await physics_frame
	var walk_v: float = Vector2(player.velocity.x, player.velocity.z).length()
	_assert(walk_v > 0.5 and walk_v <= 3.3, "Walk velocity <= 3.3 m/s (measured=%.2f m/s)" % walk_v)

	player.set_simulated_input(Vector2(0.0, -1.0), true, false, false, false)
	for _i in range(24):
		await physics_frame
	var sprint_v: float = Vector2(player.velocity.x, player.velocity.z).length()
	_assert(sprint_v > walk_v and sprint_v <= 5.4, "Sprint velocity <= 5.4 m/s (measured=%.2f m/s)" % sprint_v)

	# Sprint + Crouch MUST NEVER enter Stance.SLIDING
	player.set_simulated_input(Vector2(0.0, -1.0), true, true, false, false)
	var ever_slid: bool = false
	for _i in range(8):
		await physics_frame
		if player.get_stance() == GameConstants.Stance.SLIDING:
			ever_slid = true
	_assert(not ever_slid and player.get_stance() == GameConstants.Stance.CROUCHING, "Zero arcade Slide: Stance.SLIDING never entered on sprint+crouch")

	# Prone speed <= 1.1 m/s
	player.set_simulated_input(Vector2(0.0, -1.0), false, false, false, false)
	player.trigger_simulated_prone()
	for _i in range(22):
		await physics_frame
	var prone_v: float = Vector2(player.velocity.x, player.velocity.z).length()
	_assert(player.is_prone() and prone_v > 0.2 and prone_v <= 1.1, "Prone crawl velocity <= 1.1 m/s (measured=%.2f m/s)" % prone_v)
	player.trigger_simulated_prone()
	player.set_simulated_input(Vector2.ZERO, false, false, false, false)
	player.clear_simulated_input()
	await _wait_frames(4)

	# Passive regen caps at <= 45% HP
	player.damageable.current_hp = 25.0
	player.current_hp = 25.0
	player._time_since_damage = 10.0
	for _sec in range(12):
		player._update_health_and_suppression(1.0)
	_assert(player.current_hp <= player.max_hp * 0.45 + 0.05 and player.current_hp >= 40.0, "Passive HP regeneration strictly caps at <= 45%% (hp=%.1f)" % player.current_hp)

	# Self-Bandage heals HP when < 75%
	_assert(player.can_self_bandage(), "Self-bandage available when HP < 75%% (hp=%.1f)" % player.current_hp)
	var hp_before_bandage: float = player.current_hp
	player.trigger_simulated_bandage()
	await _wait_frames(3)
	_assert(player.is_bandaging(), "Player entered Stance.BANDAGING cleanly")
	for _f in range(185):
		await physics_frame
		if not player.is_bandaging():
			break
	_assert(not player.is_bandaging() and player.current_hp > hp_before_bandage + 35.0, "Self-bandage completed and healed HP (%.1f -> %.1f)" % [hp_before_bandage, player.current_hp])

	# 1-Tap Tactical Ping
	var ping_before: int = _ping_count
	player.trigger_simulated_ping()
	await _wait_frames(2)
	_assert(_ping_count == ping_before + 1, "1-Tap Tactical Ping emitted EventBus.tactical_ping_issued")

	# Mortar active strictly blocks WeaponSystem firing
	ws.configure_loadout(GameConstants.WEAPON_AKM, GameConstants.WEAPON_B41)
	ws.equip_slot(0)
	await _wait_frames(2)
	mortar.cooldown_remaining = 0.0
	var m_open: bool = mortar.toggle_designator()
	await _wait_frames(2)
	var mag_before: int = int(ws.get_ammo_state().get("mag", 0))
	ws.set_firing(true)
	for _i in range(12):
		await physics_frame
	ws.set_firing(false)
	var mag_after: int = int(ws.get_ammo_state().get("mag", 0))
	_assert(m_open and mortar.is_designator_active() and mag_after == mag_before, "Active Mortar Designator strictly blocked WeaponSystem firing (mag %d == %d)" % [mag_before, mag_after])
	mortar.cancel_designator()

	arena.queue_free()
	await _wait_frames(2)


# ==============================================================================
# GROUP 6: COD AUTONOMOUS SQUAD AI & FAIR 110-DEG ENEMY PERCEPTION
# ==============================================================================

func _test_group6_autonomous_squad_and_fair_enemy() -> void:
	print("--- [GROUP 6] AUTONOMOUS SQUAD AI & FAIR 110-DEG ENEMY PERCEPTION ---")
	var eb: Node = root.get_node_or_null("EventBus")

	# 6a. Autonomous Squad AI default & Tactical Ping response
	var sq_arena: Node3D = Node3D.new()
	sq_arena.name = "QA_Group6_SquadArena"
	root.add_child(sq_arena)
	sq_arena.add_child(_make_solid_box("SqFloor", Vector3(120.0, 1.0, 120.0), Vector3(0.0, -0.5, 0.0), GameConstants.LAYER_WORLD_STATIC, GameConstants.SurfaceMaterial.DIRT))
	var sq_ballistics: ProjectileBallistics = ProjectileBallistics.new()
	sq_arena.add_child(sq_ballistics)
	var sq_player: PlayerController = PlayerController.new()
	sq_player.position = Vector3(0.0, 0.1, 12.0)
	sq_arena.add_child(sq_player)
	var sq: SquadAIController = SquadAIController.new()
	sq.position = Vector3(-4.0, 0.1, 10.0)
	sq_arena.add_child(sq)
	sq.configure_member({"id": "hung_30", "callsign": "HUNG-30", "role": GameConstants.ROLE_LEADER, "weapon_id": GameConstants.WEAPON_AKM}, sq_player, sq_ballistics)
	await _wait_frames(3)
	_assert(sq.current_order == GameConstants.SquadOrder.AUTONOMOUS, "[Squad] Defaults to SquadOrder.AUTONOMOUS")
	eb.emit_signal("tactical_ping_issued", Vector3(0.0, 0.1, -14.0), null, "move")
	await _wait_frames(4)
	var ping_state: String = sq.get_state_name()
	_assert(ping_state.begins_with("PING_"), "[Squad] Responded cleanly to EventBus.tactical_ping_issued (state=%s)" % ping_state)
	sq_arena.queue_free()
	await _wait_frames(3)

	# 6b. Fair 110-deg Enemy Perception (Zero Wallhack, Progressive Detection Meter)
	var en_arena: Node3D = Node3D.new()
	en_arena.name = "QA_Group6_EnemyPerceptionArena"
	root.add_child(en_arena)
	en_arena.add_child(_make_solid_box("EnFloor", Vector3(120.0, 1.0, 120.0), Vector3(0.0, -0.5, 0.0), GameConstants.LAYER_WORLD_STATIC, GameConstants.SurfaceMaterial.DIRT))
	var en_ballistics: ProjectileBallistics = ProjectileBallistics.new()
	en_arena.add_child(en_ballistics)
	var en_player: PlayerController = PlayerController.new()
	en_player.position = Vector3(0.0, 0.1, 12.0) # Directly BEHIND enemy (enemy faces -Z!)
	en_arena.add_child(en_player)

	var enemy: EnemyAIController = EnemyAIController.new()
	enemy.position = Vector3(0.0, 0.1, 0.0)
	enemy.rotation = Vector3.ZERO # facing -Z
	en_arena.add_child(enemy)
	enemy.configure_enemy("qa_fair_kr", "kr_rifleman", en_ballistics, Vector3(0.0, 0.1, 0.0))
	enemy.is_static = true # keep steady facing -Z for pure deterministic vision cone checks
	enemy.move_speed = 0.0
	await _wait_frames(3)

	# Scenario 1: Target directly behind enemy (180 deg) -> can_see_point == false & detection_meter == 0.0
	enemy.rotation = Vector3.ZERO
	for _i in range(18):
		enemy.rotation = Vector3.ZERO
		await physics_frame
	var sees_behind: bool = enemy.can_see_point(en_player.global_position + Vector3(0.0, 1.2, 0.0))
	_assert(not sees_behind and enemy.get_detection_meter() == 0.0, "[Enemy Perception] Blind behind 180 deg (can_see=%s, meter=%.2f)" % [str(sees_behind), enemy.get_detection_meter()])

	# Scenario 2: Target in front but occluded by solid rock wall -> has_visual_los == false & meter == 0.0
	var rock_blocker: StaticBody3D = _make_solid_box("SolidRockBlocker", Vector3(8.0, 4.5, 1.4), Vector3(0.0, 2.0, -7.0), GameConstants.LAYER_WORLD_STATIC, GameConstants.SurfaceMaterial.ROCK)
	en_arena.add_child(rock_blocker)
	en_player.global_position = Vector3(0.0, 0.1, -14.0)
	await _wait_frames(2)
	for _i in range(20):
		enemy.rotation = Vector3.ZERO
		await physics_frame
	var sees_blocked: bool = enemy.can_see_point(en_player.global_position + Vector3(0.0, 1.2, 0.0))
	_assert(
		not sees_blocked and not enemy.has_visual_los() and enemy.get_detection_meter() == 0.0,
		"[Enemy Perception] Blocked behind solid rock wall (can_see=%s, has_los=%s, meter=%.2f)" % [str(sees_blocked), str(enemy.has_visual_los()), enemy.get_detection_meter()]
	)

	# Scenario 3: Open front view -> detection_meter rises progressively (NOT instant frame-1 snap!)
	rock_blocker.queue_free()
	await _wait_frames(2)
	var saw_progressive_mid: bool = false
	var first_nonzero_meter: float = 0.0
	for _step in range(55):
		enemy.rotation = Vector3.ZERO
		await physics_frame
		var m: float = enemy.get_detection_meter()
		if m > 0.0 and first_nonzero_meter == 0.0:
			first_nonzero_meter = m
		if m > 0.02 and m < 0.98:
			saw_progressive_mid = true
		if m >= 1.0:
			break
	_assert(
		saw_progressive_mid and first_nonzero_meter < 0.50 and enemy.get_detection_meter() >= 0.99,
		"[Enemy Perception] Open front raises detection_meter progressively (first=%.2f -> final=%.2f, zero frame-1 snap)" % [first_nonzero_meter, enemy.get_detection_meter()]
	)

	en_arena.queue_free()
	await _wait_frames(3)


# ==============================================================================
# GROUPS 3, 4, 7 & 8: LIVE CAMPAIGN + SANDBOX, COLLISIONS, ZERO FLARES,
# iOS DOUBLE-TOUCH FIX, HUD EDITOR, LOADOUT SURVIVAL, DRAW CALLS & 10 SHOTS
# ==============================================================================

func _test_live_world_hud_and_vulkan(is_headless: bool, cs: Node, eb: Node) -> void:
	print("--- [GROUPS 3, 4, 7 & 8] LIVE WORLD, COLLISIONS, HUD, DOUBLE-TOUCH, VULKAN PERF & 10 SHOTS ---")

	var vp: Viewport = root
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
	await _wait_frames(3)

	# --- A. Menu Loadout Choice (RPD + M79) survives BattleLevel.setup_chapter("ch01_xa_mat_1977")! ---
	var saved_orig_prim: String = str(cs.get("selected_primary_weapon"))
	var saved_orig_sec: String = str(cs.get("selected_secondary_weapon"))
	cs.set("selected_primary_weapon", GameConstants.WEAPON_RPD)
	cs.set("selected_secondary_weapon", GameConstants.WEAPON_M79)
	var b_loadout: Node = main_node.call("start_chapter_direct", "ch01_xa_mat_1977")
	await _wait_frames(3)
	if b_loadout != null and b_loadout.has_method("setup_chapter"):
		b_loadout.call("setup_chapter", "ch01_xa_mat_1977")
		await _wait_frames(3)
	var p_loadout: PlayerController = b_loadout.call("get_player") as PlayerController if b_loadout != null else null
	var ws_loadout: WeaponSystem = p_loadout.get_weapon_system() if p_loadout != null else null
	var slots_ok: bool = (
		ws_loadout != null
		and ws_loadout.weapon_slots.size() >= 2
		and ws_loadout.weapon_slots[0] == GameConstants.WEAPON_RPD
		and ws_loadout.weapon_slots[1] == GameConstants.WEAPON_M79
	)
	_assert(slots_ok, "[Loadout] Menu selection (RPD + M79) survived BattleLevel.setup_chapter('ch01_xa_mat_1977') (slots=%s)" % str(ws_loadout.weapon_slots if ws_loadout != null else []))
	cs.set("selected_primary_weapon", saved_orig_prim if saved_orig_prim != "" else GameConstants.WEAPON_AKM)
	cs.set("selected_secondary_weapon", saved_orig_sec if saved_orig_sec != "" else GameConstants.WEAPON_B41)

	# --- B. Verify ALL 6 maps: Zero Flares + Live Vulkan Draw Calls < 350 + Collisions/Stealth on ch00 & ch01 + 10 Screenshots ---
	var peak_dc: int = 0
	var per_map_dc: Dictionary = {}

	# Visit ch02, ch03, ch04, ch05 first for Zero Flares + Draw Call telemetry
	for mid_id in ["ch02_lo_go_1977", "ch03_ba_chuc_1978", "ch04_ben_soi_1978", "ch05_phnom_penh_1979"]:
		var bm: Node = main_node.call("start_chapter_direct", mid_id)
		await _wait_frames(8)
		var envm: EnvironmentLighting = bm.call("get_environment_lighting") as EnvironmentLighting
		var lbm: Node = bm.call("get_level_builder")
		var flm: int = envm.get_active_flare_count() if envm != null else -1
		_assert(flm == 0, "[%s] Zero parachute illumination flares (flares=%d)" % [mid_id, flm])
		var dcm: int = 0
		if not is_headless:
			dcm = await _sample_live_draw_calls()
			per_map_dc[mid_id] = dcm
			peak_dc = maxi(peak_dc, dcm)
			_assert(dcm < MAX_V3_DRAW_CALLS, "[%s] Live Vulkan Draw Calls = %d (< %d budget)" % [mid_id, dcm, MAX_V3_DRAW_CALLS])
		_log_v3_perf(mid_id, dcm, is_headless, lbm, flm)

	# --- C. ch01_xa_mat_1977: Zero Flares, Solid Collisions, Foliage Stealth, Draw Calls & Shot #8 ---
	var b1: Node = main_node.call("start_chapter_direct", "ch01_xa_mat_1977")
	await _wait_frames(10)
	var env1: EnvironmentLighting = b1.call("get_environment_lighting") as EnvironmentLighting
	var lb1: Node = b1.call("get_level_builder")
	var p1: PlayerController = b1.call("get_player") as PlayerController
	var fl1: int = env1.get_active_flare_count() if env1 != null else -1
	_assert(fl1 == 0, "[ch01_xa_mat_1977] Zero parachute illumination flares (flares=%d)" % fl1)
	_verify_solid_collisions_and_counts("ch01_xa_mat_1977", lb1, b1.get_world_3d())
	await _verify_foliage_stealth("ch01_xa_mat_1977", lb1, p1)
	var dc1: int = 0
	if not is_headless:
		_freeze_battle_enemies(b1)
		if p1 != null and p1.damageable != null:
			p1.damageable.current_hp = p1.damageable.max_hp
			p1.current_hp = p1.max_hp
		b1.call("_reset_screen_feedback")
		await _wait_frames(4)
		dc1 = await _sample_live_draw_calls()
		per_map_dc["ch01_xa_mat_1977"] = dc1
		peak_dc = maxi(peak_dc, dc1)
		_assert(dc1 < MAX_V3_DRAW_CALLS, "[ch01_xa_mat_1977] Live Vulkan Draw Calls = %d (< %d budget)" % [dc1, MAX_V3_DRAW_CALLS])
		# Shot 08: Ch01 Xa Mat Monsoon Night with ZERO flares & clean moonlit visibility
		await _save_shot(vp, "qa_v3_08_ch01_monsoon_zero_flares.png")
	_log_v3_perf("ch01_xa_mat_1977", dc1, is_headless, lb1, fl1)

	# --- D. ch00_thao_truong: Collisions, Stealth, Double-Touch Fix, Minimalist HUD, HUD Editor & Shots #1-#7, #9, #10 ---
	var b0: Node = main_node.call("start_chapter_direct", GameConstants.SANDBOX_CHAPTER_ID)
	await _wait_frames(10)
	var env0: EnvironmentLighting = b0.call("get_environment_lighting") as EnvironmentLighting
	var lb0: Node = b0.call("get_level_builder")
	var p0: PlayerController = b0.call("get_player") as PlayerController
	var ws0: WeaponSystem = p0.get_weapon_system() if p0 != null else null
	var hud0: TacticalHUD = b0.call("get_hud") as TacticalHUD
	var touch0: TouchControlsOverlay = b0.call("get_touch_controls") as TouchControlsOverlay
	var vfx0: CombatVFXManager = b0.call("get_vfx_manager") as CombatVFXManager
	var fl0: int = env0.get_active_flare_count() if env0 != null else -1
	_assert(fl0 == 0, "[ch00_thao_truong] Zero parachute illumination flares (flares=%d)" % fl0)
	_verify_solid_collisions_and_counts("ch00_thao_truong", lb0, b0.get_world_3d())
	await _verify_foliage_stealth("ch00_thao_truong", lb0, p0)

	# Measure live draw calls on ch00_thao_truong before opening temporary showcase stages
	var dc0: int = 0
	if not is_headless:
		_freeze_battle_enemies(b0)
		if p0 != null and p0.damageable != null:
			p0.damageable.current_hp = p0.damageable.max_hp
			p0.current_hp = p0.max_hp
		b0.call("_reset_screen_feedback")
		await _wait_frames(4)
		dc0 = await _sample_live_draw_calls()
		per_map_dc[GameConstants.SANDBOX_CHAPTER_ID] = dc0
		peak_dc = maxi(peak_dc, dc0)
		_assert(dc0 < MAX_V3_DRAW_CALLS, "[ch00_thao_truong] Live Vulkan Draw Calls = %d (< %d budget)" % [dc0, MAX_V3_DRAW_CALLS])
	_log_v3_perf(GameConstants.SANDBOX_CHAPTER_ID, dc0, is_headless, lb0, fl0)

	# --- E. Minimalist HUD + iOS Double-Touch Fix Verification ---
	_assert(hud0 != null and not hud0.has_minimap(), "[HUD] Minimalist HUD active with has_minimap() == false")
	await _verify_ios_double_touch_immunity(cs, touch0, hud0, b0)

	# --- F. Custom HUD Layout Editor Persistence Verification (using BattleLevel live editor if wired!) ---
	var editor_layer: CanvasLayer = null
	var editor: HUDLayoutEditorUI = null
	if b0.has_method("get_hud_layout_editor"):
		editor = b0.call("get_hud_layout_editor") as HUDLayoutEditorUI
	if editor != null:
		eb.emit_signal("request_open_hud_editor")
		await _wait_frames(2)
	else:
		editor_layer = CanvasLayer.new()
		editor_layer.name = "QA_HUDEditorLayer"
		editor_layer.layer = 20
		vp.add_child(editor_layer)
		editor = HUDLayoutEditorUI.new()
		editor_layer.add_child(editor)
		await _wait_frames(2)
		editor.open_editor()

	editor.select_control("fire")
	await _wait_frames(2)
	_assert(editor.visible and editor.get_selected_control_id() == "fire", "[HUD Editor] Opened cleanly and selected 'fire' control")

	# Modify fire pos/scale/alpha -> save -> scramble -> reload -> verify exact persistence!
	cs.call("set_hud_control_override", "fire", Vector2(0.81, 0.72), 1.25, 0.75, true)
	_assert(bool(cs.call("save_progress")), "[HUD Editor] Saved custom HUD layout to persistent JSON")
	var raw_hl: Dictionary = cs.get("hud_layout") as Dictionary
	raw_hl["fire"] = {"x": 0.50, "y": 0.50, "scale": 1.0, "alpha": 1.0, "visible": true}
	_assert(bool(cs.call("load_progress")), "[HUD Editor] Reloaded saved JSON via CampaignState.load_progress()")
	var cfg_fire: Dictionary = cs.call("get_hud_control_config", "fire") as Dictionary
	_assert(
		is_equal_approx(float(cfg_fire.get("x", 0.0)), 0.81)
		and is_equal_approx(float(cfg_fire.get("y", 0.0)), 0.72)
		and is_equal_approx(float(cfg_fire.get("scale", 0.0)), 1.25)
		and is_equal_approx(float(cfg_fire.get("alpha", 0.0)), 0.75),
		"[HUD Editor] Persisted exact custom 'fire' coordinates/scale/alpha (x=%.2f y=%.2f sc=%.2f al=%.2f)" % [
			float(cfg_fire.get("x", 0.0)),
			float(cfg_fire.get("y", 0.0)),
			float(cfg_fire.get("scale", 0.0)),
			float(cfg_fire.get("alpha", 0.0)),
		]
	)

	# Restore clean 2-finger default layout before capturing live HUD & Editor screenshots
	cs.call("reset_hud_layout")
	editor.select_control("fire")
	await _wait_frames(2)

	if not is_headless:
		# Shot 10: Interactive HUDLayoutEditorUI live with control ghost boxes & top inspector bar
		await _save_shot(vp, "qa_v3_10_hud_layout_editor_live.png")

	editor.close_editor()
	if editor_layer != null:
		editor_layer.queue_free()
	if paused:
		paused = false
	await _wait_frames(2)

	# --- G. Live Vulkan Close-Up QA Captures #1-#7 & #9 (iPhone 19.5:9) ---
	if not is_headless and p0 != null and ws0 != null:
		await _capture_v3_vulkan_closeups(vp, sub_vp, b0, lb0, p0, ws0, hud0, touch0, vfx0)

	# Clean teardown (0 ObjectDB leaks!)
	main_node.call("return_to_menu")
	await _wait_frames(3)
	main_node.queue_free()
	if sub_vp != null:
		sub_vp.queue_free()
	await _wait_frames(4)

	if not is_headless:
		print("[V3_PERF_SUMMARY] Peak Live Vulkan Draw Calls = %d / %d max | Per-map = %s" % [peak_dc, MAX_V3_DRAW_CALLS, str(per_map_dc)])


func _log_v3_perf(ch_id: String, dc: int, is_headless: bool, lb: Node, flares: int) -> void:
	var solid_c: int = int(lb.call("get_solid_collider_count")) if lb != null and lb.has_method("get_solid_collider_count") else 0
	var cover_c: int = (lb.call("get_cover_nodes") as Array).size() if lb != null and lb.has_method("get_cover_nodes") else 0
	var fol_c: int = int(lb.call("get_foliage_cluster_count")) if lb != null and lb.has_method("get_foliage_cluster_count") else 0
	var mode_str: String = "headless" if is_headless else "vulkan"
	print("[V3_PERF] chapter=%s mode=%s draw_calls=%d budget=%d flares=%d solid_colliders=%d cover_nodes=%d foliage_clusters=%d" % [
		ch_id, mode_str, dc, MAX_V3_DRAW_CALLS, flares, solid_c, cover_c, fol_c
	])


func _verify_solid_collisions_and_counts(ch_id: String, lb: Node, world3d: World3D) -> void:
	var solid_c: int = int(lb.call("get_solid_collider_count")) if lb != null and lb.has_method("get_solid_collider_count") else 0
	var canopy_c: int = int(lb.call("get_canopy_collider_count")) if lb != null and lb.has_method("get_canopy_collider_count") else 0
	var cover_arr: Array = lb.call("get_cover_nodes") as Array if lb != null and lb.has_method("get_cover_nodes") else []
	var fol_c: int = int(lb.call("get_foliage_cluster_count")) if lb != null and lb.has_method("get_foliage_cluster_count") else 0

	_assert(solid_c >= 90, "[%s] Solid prop colliders >= 90 (got %d)" % [ch_id, solid_c])
	_assert(canopy_c >= 70, "[%s] Leaf canopy colliders >= 70 (got %d)" % [ch_id, canopy_c])
	_assert(cover_arr.size() >= 120, "[%s] Tactical cover graph nodes >= 120 (got %d)" % [ch_id, cover_arr.size()])
	_assert(fol_c >= 100, "[%s] Foliage undergrowth clusters >= 100 (got %d)" % [ch_id, fol_c])

	if lb == null or world3d == null or world3d.direct_space_state == null:
		_assert(false, "[%s] World3D space state available for solid collision raycasts" % ch_id)
		return

	var space: PhysicsDirectSpaceState3D = world3d.direct_space_state
	var mask: int = GameConstants.MASK_PLAYER_MOVE | GameConstants.MASK_BULLET_HIT

	# Verify physics raycast hits Dipterocarp trunk (WOOD), CliffBoulder (ROCK), and BarbedWire (METAL)
	var hit_wood: bool = _raycast_body_child_prefix(space, lb, "WoodPropColliders", "DipTrunk_", mask, GameConstants.SurfaceMaterial.WOOD)
	var hit_rock: bool = _raycast_body_child_prefix(space, lb, "RockPropColliders", "BoulderCol_", mask, GameConstants.SurfaceMaterial.ROCK)
	var hit_metal: bool = _raycast_body_child_prefix(space, lb, "MetalPropColliders", "BarbedWireCol_", mask, GameConstants.SurfaceMaterial.METAL)

	_assert(hit_wood, "[%s] Physics raycast blocked by solid Dipterocarp trunk (WOOD) -- zero walk-through" % ch_id)
	_assert(hit_rock, "[%s] Physics raycast blocked by solid CliffBoulder (ROCK) -- zero walk-through" % ch_id)
	_assert(hit_metal, "[%s] Physics raycast blocked by solid BarbedWire (METAL) -- zero walk-through" % ch_id)


func _raycast_body_child_prefix(
	space: PhysicsDirectSpaceState3D,
	lb: Node,
	body_name: String,
	shape_prefix: String,
	mask: int,
	expected_mat: int
) -> bool:
	var body: StaticBody3D = lb.find_child(body_name, true, false) as StaticBody3D
	if body == null:
		return false
	var target_shape: CollisionShape3D = null
	for ch in body.get_children():
		if ch is CollisionShape3D and ch.name.begins_with(shape_prefix):
			target_shape = ch as CollisionShape3D
			break
	if target_shape == null:
		return false

	var center: Vector3 = target_shape.global_position
	var offsets: Array[Vector3] = [
		Vector3(0.0, 0.25, 3.2),
		Vector3(0.0, 0.25, -3.2),
		Vector3(3.2, 0.25, 0.0),
		Vector3(-3.2, 0.25, 0.0),
		Vector3(0.0, 3.2, 0.0),
	]
	for off in offsets:
		var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(center + off, center, mask)
		rq.collide_with_bodies = true
		rq.collide_with_areas = false
		var res: Dictionary = space.intersect_ray(rq)
		if not res.is_empty():
			var col: Object = res.get("collider", null)
			if col == body and int(body.get_meta("surface_material", -1)) == expected_mat:
				return true
	return false


func _find_sample_fern_world_pos(lb: Node) -> Vector3:
	if lb == null:
		return Vector3.ZERO
	# Live Vulkan: MultiMeshInstance3D holds GPU instance transforms; Headless Dummy RS returns IDENTITY,
	# so also check LevelBuilder's authoritative CPU spatial foliage grid!
	var fern_mmi: MultiMeshInstance3D = lb.find_child("FernGrassUndergrowth", true, false) as MultiMeshInstance3D
	if fern_mmi != null and fern_mmi.multimesh != null and fern_mmi.multimesh.instance_count > 0:
		var mmi_origin: Vector3 = fern_mmi.global_transform * fern_mmi.multimesh.get_instance_transform(0).origin
		if mmi_origin.length_squared() > 0.25:
			return mmi_origin
	var grid_v: Variant = lb.get("_foliage_grid")
	if grid_v is Dictionary:
		var grid: Dictionary = grid_v as Dictionary
		for cell_key in grid.keys():
			var bucket_v: Variant = grid[cell_key]
			if bucket_v is Array and not (bucket_v as Array).is_empty():
				var entry: Vector3 = (bucket_v as Array)[0] as Vector3
				var ty: float = float(lb.call("get_terrain_height", entry.x, entry.y)) if lb.has_method("get_terrain_height") else 0.0
				return Vector3(entry.x, ty, entry.y)
	return Vector3.ZERO


func _verify_foliage_stealth(ch_id: String, lb: Node, player: PlayerController) -> void:
	if lb == null or player == null:
		_assert(false, "[%s] LevelBuilder and Player available for foliage stealth test" % ch_id)
		return
	var fern_mmi: MultiMeshInstance3D = lb.find_child("FernGrassUndergrowth", true, false) as MultiMeshInstance3D
	if fern_mmi == null or fern_mmi.multimesh == null or fern_mmi.multimesh.instance_count <= 0:
		_assert(false, "[%s] FernGrassUndergrowth MultiMesh present" % ch_id)
		return

	var fern_world: Vector3 = _find_sample_fern_world_pos(lb)
	var in_cov: bool = bool(lb.call("is_point_in_foliage_cover", fern_world))
	_assert(in_cov, "[%s] is_point_in_foliage_cover() == true inside fern cluster (pos=%.1f,%.1f)" % [ch_id, fern_world.x, fern_world.z])

	var orig_pos: Vector3 = player.global_position
	var ty: float = float(lb.call("get_terrain_height", fern_world.x, fern_world.z))
	player.set_level_builder(lb)
	player.global_position = Vector3(fern_world.x, ty + 0.14, fern_world.z)

	# Crouch inside fern -> stealth_factor <= 0.35
	player.set_simulated_input(Vector2.ZERO, false, true, false, false)
	for _i in range(14):
		await physics_frame
	var crouch_sf: float = player.get_stealth_factor()
	_assert(player.is_in_foliage() and crouch_sf <= 0.35, "[%s] Crouching in fern cluster lowers stealth_factor <= 0.35 (got %.2f)" % [ch_id, crouch_sf])

	# Prone inside fern -> stealth_factor <= 0.20
	player.set_simulated_input(Vector2.ZERO, false, false, false, false)
	player.trigger_simulated_prone()
	for _i in range(14):
		await physics_frame
	var prone_sf: float = player.get_stealth_factor()
	_assert(player.is_prone() and prone_sf <= 0.20, "[%s] Prone in fern cluster lowers stealth_factor <= 0.20 (got %.2f)" % [ch_id, prone_sf])

	# Stand back up & restore player position cleanly
	player.trigger_simulated_prone()
	player.clear_simulated_input()
	player.global_position = orig_pos
	await _wait_frames(3)


func _verify_ios_double_touch_immunity(cs: Node, touch: TouchControlsOverlay, hud: TacticalHUD, battle: Node) -> void:
	if touch == null or hud == null:
		_assert(false, "[iOS Touch] TouchControlsOverlay & TacticalHUD present")
		return

	var prev_ads_hold: bool = bool(cs.get("ads_hold_mode"))
	cs.set("ads_hold_mode", false)
	touch.apply_hud_layout()
	await process_frame

	# 1. ADS button: real ScreenTouch + iOS DEVICE_ID_EMULATION MouseButton -> EXACTLY 1 toggle
	_ads_toggle_count = 0
	var ads_pt: Vector2 = touch.get_control_rect("ads").get_center()
	_inject_touch_plus_emulated_mouse(touch, ads_pt, 0)
	_assert(_ads_toggle_count == 1, "[iOS Double-Touch Fix] ADS triggered EXACTLY ONCE (count=%d)" % _ads_toggle_count)

	# 2. Crouch button -> EXACTLY 1 trigger
	_crouch_press_count = 0
	var crouch_pt: Vector2 = touch.get_control_rect("crouch").get_center()
	_inject_touch_plus_emulated_mouse(touch, crouch_pt, 1)
	_assert(_crouch_press_count == 1, "[iOS Double-Touch Fix] Crouch triggered EXACTLY ONCE (count=%d)" % _crouch_press_count)

	# 3. Prone button -> EXACTLY 1 trigger
	_prone_press_count = 0
	var prone_pt: Vector2 = touch.get_control_rect("prone").get_center()
	_inject_touch_plus_emulated_mouse(touch, prone_pt, 2)
	_assert(_prone_press_count == 1, "[iOS Double-Touch Fix] Prone triggered EXACTLY ONCE (count=%d)" % _prone_press_count)

	# 4. Pause button on TacticalHUD -> EXACTLY 1 trigger (then cleanly unpause)
	_pause_toggle_count = 0
	var pause_pt: Vector2 = hud.get_pause_button_rect().get_center()
	var t_down: InputEventScreenTouch = InputEventScreenTouch.new()
	t_down.index = 3
	t_down.pressed = true
	t_down.position = pause_pt
	hud._input(t_down)
	var m_down: InputEventMouseButton = InputEventMouseButton.new()
	m_down.device = InputEvent.DEVICE_ID_EMULATION
	m_down.button_index = MOUSE_BUTTON_LEFT
	m_down.pressed = true
	m_down.position = pause_pt
	hud._input(m_down)
	hud._gui_input(m_down)
	var t_up: InputEventScreenTouch = InputEventScreenTouch.new()
	t_up.index = 3
	t_up.pressed = false
	t_up.position = pause_pt
	hud._input(t_up)
	var m_up: InputEventMouseButton = InputEventMouseButton.new()
	m_up.device = InputEvent.DEVICE_ID_EMULATION
	m_up.button_index = MOUSE_BUTTON_LEFT
	m_up.pressed = false
	m_up.position = pause_pt
	hud._input(m_up)
	hud._gui_input(m_up)
	_assert(_pause_toggle_count == 1, "[iOS Double-Touch Fix] Pause button triggered EXACTLY ONCE (count=%d)" % _pause_toggle_count)

	if paused and battle != null:
		battle.call("toggle_pause")
	touch.reset_all_touches()
	cs.set("ads_hold_mode", prev_ads_hold)
	await _wait_frames(2)


func _inject_touch_plus_emulated_mouse(ctrl: Control, pt: Vector2, finger_idx: int) -> void:
	var t_down: InputEventScreenTouch = InputEventScreenTouch.new()
	t_down.index = finger_idx
	t_down.pressed = true
	t_down.position = pt
	ctrl._input(t_down)

	var m_down: InputEventMouseButton = InputEventMouseButton.new()
	m_down.device = InputEvent.DEVICE_ID_EMULATION
	m_down.button_index = MOUSE_BUTTON_LEFT
	m_down.pressed = true
	m_down.position = pt
	ctrl._input(m_down)
	ctrl._gui_input(m_down)

	var t_up: InputEventScreenTouch = InputEventScreenTouch.new()
	t_up.index = finger_idx
	t_up.pressed = false
	t_up.position = pt
	ctrl._input(t_up)

	var m_up: InputEventMouseButton = InputEventMouseButton.new()
	m_up.device = InputEvent.DEVICE_ID_EMULATION
	m_up.button_index = MOUSE_BUTTON_LEFT
	m_up.pressed = false
	m_up.position = pt
	ctrl._input(m_up)
	ctrl._gui_input(m_up)


func _capture_v3_vulkan_closeups(
	vp: Viewport,
	sub_vp: SubViewport,
	battle: Node,
	lb: Node,
	player: PlayerController,
	ws: WeaponSystem,
	hud: TacticalHUD,
	touch: TouchControlsOverlay,
	vfx: CombatVFXManager
) -> void:
	# Ensure clean undamaged framing in bright ch00_thao_truong daylight
	var spawn_y: float = float(lb.call("get_terrain_height", 0.0, 44.0)) if lb != null else 0.0
	player.global_position = Vector3(0.0, spawn_y + 0.14, 44.0)
	player.rotation = Vector3.ZERO
	if player.head_pivot != null:
		player.head_pivot.rotation = Vector3.ZERO
	player.clear_simulated_input()
	if player.is_prone():
		player.trigger_simulated_prone()
		await _wait_frames(4)
	if player.damageable != null:
		player.damageable.current_hp = player.damageable.max_hp
		player.current_hp = player.max_hp

	# Hide HUD & Touch temporarily for crisp unobstructed FP weapon close-ups #1-#5
	if touch != null:
		touch.visible = false
	if hud != null:
		hud.visible = false

	# Shot 01: AKM Hipfire + 10-Finger Skeletal FP Arms in ch00_thao_truong daylight
	ws.configure_loadout(GameConstants.WEAPON_AKM, GameConstants.WEAPON_M79)
	ws.equip_slot(0)
	ws.set_ads(false)
	battle.call("_reset_screen_feedback")
	await _wait_frames(8)
	battle.call("_reset_screen_feedback")
	await _wait_frames(2)
	await _save_shot(vp, "qa_v3_01_akm_hipfire_fparms.png")

	# Shot 02: AKM Exact ADS Iron Sights Aligned
	ws.set_ads(true)
	await _wait_frames(18)
	battle.call("_reset_screen_feedback")
	await _wait_frames(2)
	await _save_shot(vp, "qa_v3_02_akm_ads_ironsights.png")

	# Shot 03: M79 Mid-Reload HingedBarrel cracked open + golden Shell40mm + FP hands
	ws.set_ads(false)
	ws.equip_slot(1)
	await _wait_frames(4)
	# Consume 1 shell into sky & trigger reload, then seek to p ~ 0.60 where HingedBarrel is -42 deg & Shell40mm inserts!
	ws.set_firing(true)
	await physics_frame
	ws.set_firing(false)
	await _wait_frames(2)
	ws.start_reload()
	ws._reload_timer = ws._reload_duration * 0.42
	await _wait_frames(3)
	battle.call("_reset_screen_feedback")
	await _save_shot(vp, "qa_v3_03_m79_reload_breakopen.png")
	# Cancel reload cleanly before switching weapons
	ws.is_reloading = false
	ws._reload_timer = 0.0

	# Shot 04: RPD Prone with Bipod deployed (clear line of sight beside jungle grass!)
	ws.configure_loadout(GameConstants.WEAPON_RPD, GameConstants.WEAPON_B41)
	ws.equip_slot(0)
	var rpd_y: float = float(lb.call("get_terrain_height", 0.0, 42.5)) if lb != null else spawn_y
	player.global_position = Vector3(0.0, rpd_y + 0.14, 42.5)
	player.trigger_simulated_prone()
	await _wait_frames(22)
	battle.call("_reset_screen_feedback")
	await _save_shot(vp, "qa_v3_04_rpd_prone_bipod.png")

	# Stand back up for B41 RPG-7
	player.trigger_simulated_prone()
	player.global_position = Vector3(0.0, spawn_y + 0.14, 44.0)
	await _wait_frames(6)

	# Shot 05: B41 RPG-7 with PG-7 Warhead + Skeletal Hands
	ws.equip_slot(1)
	ws.set_ads(false)
	await _wait_frames(10)
	battle.call("_reset_screen_feedback")
	await _save_shot(vp, "qa_v3_05_b41_rpg7_warhead.png")

	# Shot 06: Close-up of Skeletal VN Soldier + KR Enemies in aim_fire / crouch_idle / death_back
	var stage_s: Node3D = Node3D.new()
	stage_s.name = "QA_V3_SkeletalSoldiersStage"
	battle.add_child(stage_s)
	var sy: float = float(lb.call("get_terrain_height", 0.0, 38.0)) if lb != null else 0.0

	var rig_vn: CharacterRigAnimator = CharacterRigAnimator.new()
	stage_s.add_child(rig_vn)
	rig_vn.global_position = Vector3(-1.15, sy, 38.0)
	rig_vn.rotation_degrees = Vector3(0.0, 158.0, 0.0)
	rig_vn.setup("res://assets/models/characters/soldier_vn_body.glb", "res://assets/models/weapons/akm_rifle.glb")
	rig_vn.play_state("aim_fire", 0.0, true)
	if rig_vn.get_animation_player() != null:
		rig_vn.get_animation_player().advance(0.18)

	var rig_kr_crouch: CharacterRigAnimator = CharacterRigAnimator.new()
	stage_s.add_child(rig_kr_crouch)
	rig_kr_crouch.global_position = Vector3(0.15, sy, 38.0)
	rig_kr_crouch.rotation_degrees = Vector3(0.0, -162.0, 0.0)
	rig_kr_crouch.setup("res://assets/models/characters/enemy_kr_body.glb", "res://assets/models/weapons/rpd_lmg.glb")
	rig_kr_crouch.play_state("crouch_idle", 0.0, true)
	if rig_kr_crouch.get_animation_player() != null:
		rig_kr_crouch.get_animation_player().advance(0.25)

	var rig_kr_dead: CharacterRigAnimator = CharacterRigAnimator.new()
	stage_s.add_child(rig_kr_dead)
	rig_kr_dead.global_position = Vector3(1.45, sy, 38.4)
	rig_kr_dead.rotation_degrees = Vector3(0.0, -145.0, 0.0)
	rig_kr_dead.setup("res://assets/models/characters/enemy_kr_body.glb", "res://assets/models/weapons/akm_rifle.glb")
	rig_kr_dead.play_state("death_back", 0.0, true)
	if rig_kr_dead.get_animation_player() != null:
		rig_kr_dead.get_animation_player().advance(1.6)

	var cam_s: Camera3D = Camera3D.new()
	cam_s.fov = 38.0
	stage_s.add_child(cam_s)
	cam_s.global_position = Vector3(0.12, sy + 1.32, 42.6)
	cam_s.look_at(Vector3(0.15, sy + 0.88, 38.0), Vector3.UP)
	cam_s.current = true
	await _wait_frames(6)
	await _save_shot(vp, "qa_v3_06_soldiers_vn_kr_skeletal_closeup.png")
	stage_s.queue_free()

	# Shot 07: Close-up of Bullet Decals, Wood/Rock Impacts & Ejected Brass Shell Casings
	var stage_i: Node3D = Node3D.new()
	stage_i.name = "QA_V3_ImpactsDecalsShellsStage"
	battle.add_child(stage_i)
	var iy: float = float(lb.call("get_terrain_height", 0.0, 35.0)) if lb != null else 0.0

	var wood_mi: MeshInstance3D = MeshInstance3D.new()
	var wbox: BoxMesh = BoxMesh.new()
	wbox.size = Vector3(1.8, 1.5, 0.25)
	var wmat: StandardMaterial3D = StandardMaterial3D.new()
	wmat.albedo_color = Color(0.46, 0.30, 0.16)
	wmat.roughness = 0.86
	wood_mi.mesh = wbox
	wood_mi.material_override = wmat
	stage_i.add_child(wood_mi)
	wood_mi.global_position = Vector3(-0.95, iy + 0.75, 35.0)

	var rock_mi: MeshInstance3D = MeshInstance3D.new()
	var rbox: BoxMesh = BoxMesh.new()
	rbox.size = Vector3(1.8, 1.5, 0.32)
	var rmat: StandardMaterial3D = StandardMaterial3D.new()
	rmat.albedo_color = Color(0.42, 0.41, 0.38)
	rmat.roughness = 0.92
	rock_mi.mesh = rbox
	rock_mi.material_override = rmat
	stage_i.add_child(rock_mi)
	rock_mi.global_position = Vector3(0.95, iy + 0.75, 35.0)

	var cam_i: Camera3D = Camera3D.new()
	cam_i.fov = 40.0
	stage_i.add_child(cam_i)
	cam_i.global_position = Vector3(0.0, iy + 0.92, 37.8)
	cam_i.look_at(Vector3(0.0, iy + 0.68, 35.0), Vector3.UP)
	cam_i.current = true

	if vfx != null:
		vfx.clear_all_vfx()
		var wood_pts: Array[Vector3] = [
			Vector3(-1.35, iy + 0.95, 35.13),
			Vector3(-0.95, iy + 0.78, 35.13),
			Vector3(-0.55, iy + 0.62, 35.13),
			Vector3(-0.78, iy + 1.04, 35.13),
		]
		for wp in wood_pts:
			vfx.spawn_impact(wp, Vector3.BACK, GameConstants.SurfaceMaterial.WOOD, false)

		var rock_pts: Array[Vector3] = [
			Vector3(0.55, iy + 0.98, 35.17),
			Vector3(0.95, iy + 0.76, 35.17),
			Vector3(1.30, iy + 0.66, 35.17),
			Vector3(0.75, iy + 0.56, 35.17),
		]
		for rp in rock_pts:
			vfx.spawn_impact(rp, Vector3.BACK, GameConstants.SurfaceMaterial.ROCK, false)

		# Eject glinting brass shell casings right in front of close-up camera
		for s_idx in range(12):
			var sh_origin: Vector3 = Vector3(-0.45 + float(s_idx) * 0.08, iy + 0.65 + float(s_idx % 3) * 0.12, 36.15)
			var sh_dir: Vector3 = Vector3(0.35 - float(s_idx % 4) * 0.15, 0.55, 0.20).normalized()
			vfx.spawn_shell_casing(sh_origin, sh_dir, "akm")

	await _wait_frames(5)
	await _save_shot(vp, "qa_v3_07_impacts_decals_shells.png")

	# Restore player camera & UI cleanly for Shot 09 (Minimalist V3.0 HUD + Touch on iPhone 19.5:9)
	if player.get_camera() != null:
		player.get_camera().current = true
	stage_i.queue_free()
	ws.configure_loadout(GameConstants.WEAPON_AKM, GameConstants.WEAPON_B41)
	ws.equip_slot(0)
	ws.set_ads(false)
	if touch != null:
		touch.visible = true
		touch.apply_hud_layout()
	if hud != null:
		hud.visible = true
	battle.call("_reset_screen_feedback")

	if sub_vp != null:
		sub_vp.size = Vector2i(1170, 540) # Exact iPhone 19.5:9 aspect ratio!
		await _wait_frames(6)
		await _save_shot(vp, "qa_v3_09_hud_minimalist_iphone_19_5_9.png")
		sub_vp.size = Vector2i(1280, 720)
		await _wait_frames(2)


func _make_solid_box(
	node_name: String,
	box_size: Vector3,
	pos: Vector3,
	layer_bits: int,
	surf_mat: int
) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.collision_layer = layer_bits
	body.collision_mask = 0
	body.position = pos
	body.set_meta("surface_material", surf_mat)
	var col: CollisionShape3D = CollisionShape3D.new()
	var sh: BoxShape3D = BoxShape3D.new()
	sh.size = box_size
	col.shape = sh
	body.add_child(col)
	return body
