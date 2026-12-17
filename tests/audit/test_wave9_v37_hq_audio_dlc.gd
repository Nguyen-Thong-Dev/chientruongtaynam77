extends SceneTree

# Official QA Gate 9 Master Suite -- V3.7.0 HQ Combat Audio Engine & Modular pack_audio_hq.pck DLC
# Runs cleanly in BOTH Headless (--headless --audio-driver Dummy) and Live Vulkan modes.
# Strictly isolates DLC writes to user://dlc_qa_wave9/, backs up/restores save file & preferences,
# disconnects all signals, frees all temp nodes, verifies orphan_delta <= 0, and always quits cleanly.

const SAVE_PATH: String = "user://cttn77_campaign_save.json"
const QA_DLC_ROOT: String = "user://dlc_qa_wave9"
const WATCHDOG_TIMEOUT_SEC: float = 110.0

const REQUIRED_BASE_16_DOMAIN_KEYS: Array[String] = [
	# Domain 1: Weapons, Mechanical Bolt Layers & Outdoor Echo Tails
	"sfx_akm_shot",
	"sfx_akm_mech",
	"sfx_rpd_shot",
	"sfx_rpd_mech",
	"sfx_k54_shot",
	"sfx_k54_mech",
	"sfx_m79_shot",
	"sfx_m79_mech",
	"sfx_b41_launch",
	"sfx_b41_mech",
	"sfx_dshk_shot",
	"sfx_dshk_mech",
	"sfx_tank_cannon",
	"sfx_tail_rifle_jungle",
	"sfx_tail_rifle_urban",
	"sfx_tail_heavy_valley",
	"sfx_tail_pistol",
	"sfx_tail_launcher",
	# Domain 2: Supersonic Bullet Whiz & Crack
	"sfx_bullet_whiz",
	"sfx_bullet_whiz_crack",
	# Domain 3: 9-Material Surface Impacts
	"sfx_impact_dirt",
	"sfx_impact_wood",
	"sfx_impact_brick",
	"sfx_impact_sandbag",
	"sfx_impact_metal",
	"sfx_impact_flesh",
	"sfx_impact_water",
	"sfx_impact_rock",
	"sfx_impact_foliage",
	# Domain 4: Multi-Surface Shell Casings
	"sfx_shell_casing",
	"sfx_shell_casing_dirt",
	"sfx_shell_casing_water",
	# Domain 5: Explosions, Mortar Whistle, Shrapnel & Falling Debris
	"sfx_explosion_frag",
	"sfx_explosion_heavy",
	"sfx_explosion_artillery",
	"sfx_mortar_whistle",
	"sfx_debris_fall_dirt",
	"sfx_debris_fall_wood_brick",
	"sfx_shrapnel_whiz",
	# Domain 6: Multi-Surface Footsteps
	"sfx_footstep",
	"sfx_footstep_wood",
	"sfx_footstep_stone",
	"sfx_footstep_water",
	"sfx_footstep_metal",
	"sfx_footstep_foliage",
	# Domain 7: Movement & Tactical Gear Rattle
	"sfx_land_impact",
	"sfx_prone_crawl",
	"sfx_gear_rattle_step",
	"sfx_gear_rattle_sprint",
	"sfx_gear_stance_change",
	"sfx_gear_vault",
	"sfx_foliage_rustle",
	# Domain 8: Weapon Handling & 5 Distinct Reloads
	"sfx_weapon_equip_rifle",
	"sfx_weapon_equip_heavy",
	"sfx_weapon_equip_pistol",
	"sfx_weapon_ads_in",
	"sfx_weapon_ads_out",
	"sfx_weapon_dry_fire",
	"sfx_bipod_deploy",
	"sfx_grenade_throw",
	"sfx_reload",
	"sfx_reload_rpd",
	"sfx_reload_k54",
	"sfx_reload_m79",
	"sfx_reload_b41",
	# Domain 9: Exertion, Injury & Survival
	"sfx_breath_heavy",
	"sfx_breath_exhale",
	"sfx_player_hurt_light",
	"sfx_player_hurt_heavy",
	"sfx_player_downed_gasp",
	# Domain 10: Jungle Wildlife, Weather & Distant War
	"amb_jungle_border",
	"amb_jungle_insects",
	"sfx_bird_call_01",
	"sfx_bird_call_02",
	"sfx_bamboo_creak",
	"amb_weather_rain_heavy",
	"amb_weather_rain_light",
	"sfx_thunder_close",
	"sfx_thunder_distant",
	"amb_distant_war",
	"sfx_distant_artillery",
	"sfx_distant_mg_burst",
	"sfx_distant_rifle_skirmish",
	# Domain 11-16: Radio, Hitmarkers, Heartbeat/Tinnitus, Adaptive Music & Tactical UI
	"sfx_radio_beep",
	"sfx_radio_open",
	"sfx_radio_close",
	"sfx_radio_static",
	"sfx_hitmarker",
	"sfx_hitmarker_armor",
	"sfx_hitmarker_kill",
	"sfx_hitmarker_headshot",
	"amb_heartbeat_loop",
	"amb_tinnitus_loop",
	"mus_stealth_loop",
	"mus_combat_loop",
	"sfx_ui_click",
	"sfx_fire_selector",
	"sfx_bandage",
	"sfx_grenade_pin",
	"sfx_ping",
	"sfx_revive_done",
]

var _passed: int = 0
var _failed: int = 0
var _finished: bool = false
var _hq_toggle_events: int = 0
var _last_hq_toggle_val: bool = false


func _init() -> void:
	create_timer(WATCHDOG_TIMEOUT_SEC, true, false, true).timeout.connect(_on_watchdog_timeout)
	call_deferred("_run")


func _on_watchdog_timeout() -> void:
	if _finished:
		return
	_finished = true
	paused = false
	printerr("[TIMEOUT] test_wave9_v37_hq_audio_dlc exceeded %.0fs watchdog!" % WATCHDOG_TIMEOUT_SEC)
	quit(124)


func _on_dlc_audio_hq_toggled(enabled: bool) -> void:
	_hq_toggle_events += 1
	_last_hq_toggle_val = enabled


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


func _wait_wall_msec(ms: int) -> void:
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < ms:
		await process_frame


func _wait_sim_seconds(seconds: float) -> void:
	var target_frames: int = maxi(2, int(ceil(seconds * 60.0)))
	var t0: int = Time.get_ticks_msec()
	var min_ms: int = int(seconds * 1000.0)
	for _i in range(target_frames):
		await process_frame
	while Time.get_ticks_msec() - t0 < min_ms:
		await process_frame


func _run() -> void:
	var is_headless: bool = DisplayServer.get_name() == "headless"
	print("=== QA GATE 9: V3.7.0 HQ COMBAT AUDIO ENGINE & PACK_AUDIO_HQ DLC (headless=%s) ===" % str(is_headless))

	await _wait_frames(3)

	var eb: Node = root.get_node_or_null("EventBus")
	var cat: Node = root.get_node_or_null("DataCatalog")
	var cs: Node = root.get_node_or_null("CampaignState")
	var dlc: Node = root.get_node_or_null("DLCManager")
	var audio: Node = root.get_node_or_null("AudioManager")

	_assert(eb != null, "EventBus autoload active")
	_assert(cat != null, "DataCatalog autoload active")
	_assert(cs != null, "CampaignState autoload active")
	_assert(dlc != null, "DLCManager autoload active")
	_assert(audio != null, "AudioManager autoload active")

	if eb == null or cat == null or cs == null or dlc == null or audio == null:
		_finished = true
		print("=== QA GATE 9 SUMMARY: PASSED=%d  FAILED=%d ===" % [_passed, _failed])
		quit(1)
		return

	# Backup persistent save file & in-memory preferences
	var had_orig_save: bool = FileAccess.file_exists(SAVE_PATH)
	var orig_save_bytes: PackedByteArray = _read_file_bytes(SAVE_PATH) if had_orig_save else PackedByteArray()
	var orig_master_vol: float = float(cs.get("master_volume")) if "master_volume" in cs else 0.85
	var orig_sfx_vol: float = float(cs.get("sfx_volume")) if "sfx_volume" in cs else 0.90
	var orig_music_vol: float = float(cs.get("music_volume")) if "music_volume" in cs else 0.65
	var orig_hq_audio: bool = bool(cs.get("enable_hq_audio")) if "enable_hq_audio" in cs else true
	var orig_touch_pref: bool = bool(cs.get("show_touch_controls")) if "show_touch_controls" in cs else true
	var orig_mouse_mode: Input.MouseMode = Input.mouse_mode
	var orig_auto_refresh: bool = bool(dlc.get("_auto_refresh_enabled")) if "_auto_refresh_enabled" in dlc else true

	# Isolate DLCManager to clean QA root and ensure audible volumes during assertions
	_remove_dir_recursive(QA_DLC_ROOT)
	DirAccess.make_dir_recursive_absolute(QA_DLC_ROOT)
	if dlc.has_method("set_auto_refresh_enabled"):
		dlc.call("set_auto_refresh_enabled", false)
	if dlc.has_method("set_dlc_root_override"):
		dlc.call("set_dlc_root_override", QA_DLC_ROOT)

	if "master_volume" in cs:
		cs.set("master_volume", 0.85)
	if "sfx_volume" in cs:
		cs.set("sfx_volume", 0.90)
	if "music_volume" in cs:
		cs.set("music_volume", 0.65)
	if "enable_hq_audio" in cs:
		cs.set("enable_hq_audio", true)
	if audio.has_method("apply_volume_settings"):
		audio.call("apply_volume_settings")
	if audio.has_method("reload_audio_streams"):
		audio.call("reload_audio_streams")

	if eb.has_signal("dlc_audio_hq_toggled") and not eb.is_connected("dlc_audio_hq_toggled", _on_dlc_audio_hq_toggled):
		eb.connect("dlc_audio_hq_toggled", _on_dlc_audio_hq_toggled)

	await _wait_frames(3)
	var orphan_baseline: int = Node.get_orphan_node_ids().size()
	var temp_nodes: Array[Node] = []
	var main_node: Node = null

	# ==========================================================================
	# SUITE 1 -- VERSION, CONTRACTS, BASE 101 WAVS & VOICE POOLS
	# ==========================================================================
	print("[1/5] Suite 1: Version, Contracts, Base 101 WAVs & Voice Pools...")

	var app_ver: String = str(ProjectSettings.get_setting("application/config/version", ""))
	var ver_parts: PackedStringArray = app_ver.split(".")
	var ver_ok: bool = ver_parts.size() >= 3 and (int(ver_parts[0]) > 3 or (int(ver_parts[0]) == 3 and int(ver_parts[1]) >= 7))
	_assert(ver_ok, "application/config/version >= 3.7.0 (got '%s')" % app_ver)
	_assert(
		GameConstants.DLC_AUDIO_HQ_MANIFEST_PATH == "res://assets/packs/pack_audio_hq/audio_hq_manifest.json",
		"GameConstants.DLC_AUDIO_HQ_MANIFEST_PATH contract frozen"
	)
	_assert(eb.has_signal("squad_battle_chatter"), "EventBus exposes squad_battle_chatter signal")
	_assert(eb.has_signal("dlc_audio_hq_toggled"), "EventBus exposes dlc_audio_hq_toggled signal")
	_assert(dlc.has_method("is_hq_audio_active"), "DLCManager exposes is_hq_audio_active()")
	_assert(dlc.has_method("resolve_hq_audio_path"), "DLCManager exposes resolve_hq_audio_path()")
	_assert(dlc.has_method("get_audio_hq_manifest_path"), "DLCManager exposes get_audio_hq_manifest_path()")

	var loaded_streams: int = int(audio.call("get_loaded_stream_count"))
	var pool_3d_sz: int = int(audio.call("get_pool_3d_size"))
	var pool_2d_sz: int = int(audio.call("get_pool_2d_size"))
	_assert(loaded_streams >= 101, "AudioManager loaded >= 101 Base Studio DSP WAV streams (got %d)" % loaded_streams)
	_assert(pool_3d_sz == 36, "AudioManager 3D spatial voice pool == 36 (got %d)" % pool_3d_sz)
	_assert(pool_2d_sz == 14, "AudioManager 2D stereo voice pool == 14 (got %d)" % pool_2d_sz)
	_assert(not bool(audio.call("is_hq_audio_loaded")), "AudioManager starts in clean Base mode when pack_audio_hq is uninstalled")

	var missing_keys: Array[String] = []
	for key in REQUIRED_BASE_16_DOMAIN_KEYS:
		if not bool(audio.call("has_stream", key)):
			missing_keys.append(key)
	_assert(
		missing_keys.is_empty(),
		"All %d Base 16-domain audio keys loaded in AudioManager (missing=%d: %s)" % [
			REQUIRED_BASE_16_DOMAIN_KEYS.size(),
			missing_keys.size(),
			", ".join(missing_keys),
		]
	)

	# ==========================================================================
	# SUITE 2 -- 3-LAYER WEAPON FIRE (AKM HERO + ALL WEAPONS) & PAUSE FREEZE
	# ==========================================================================
	print("[2/5] Suite 2: 3-Layer Weapon Fire (AK-47/AKM Hero + All Weapons) & Pause Freeze...")

	audio.call("start_chapter_ambience", "ch01_xa_mat_1977")
	await _wait_frames(2)

	# Hero AK-47/AKM 3-layer test in jungle chapter
	audio.call("play_weapon_shot", "akm", Vector3.ZERO, true)
	var tel_akm: Dictionary = audio.call("get_audio_feature_telemetry") as Dictionary
	var akm_layers: Dictionary = tel_akm.get("last_weapon_layers", {}) as Dictionary
	_assert(int(akm_layers.get("layers", 0)) == 3, "Player AKM fires 3 layers (got %d)" % int(akm_layers.get("layers", 0)))
	_assert(
		str(akm_layers.get("shot_key", "")) == "sfx_akm_shot"
		and str(akm_layers.get("mech_key", "")) == "sfx_akm_mech"
		and str(akm_layers.get("tail_key", "")) == "sfx_tail_rifle_jungle",
		"AKM jungle 3-layer keys match (shot=%s, mech=%s, tail=%s)" % [
			str(akm_layers.get("shot_key", "")),
			str(akm_layers.get("mech_key", "")),
			str(akm_layers.get("tail_key", "")),
		]
	)
	_assert(int(tel_akm.get("delayed_cues_pending", 0)) >= 2, "AKM scheduled delayed mechanical & tail cues (pending=%d)" % int(tel_akm.get("delayed_cues_pending", 0)))
	_assert(float(tel_akm.get("wildlife_scared_timer", 0.0)) >= 12.0, "Loud gunfire scares jungle wildlife (timer=%.1fs)" % float(tel_akm.get("wildlife_scared_timer", 0.0)))

	# All remaining weapons: RPD, K54, M79, B41, DShK, T-54
	var weapon_expectations: Array[Dictionary] = [
		{"id": "rpd", "is_player": true, "pos": Vector3.ZERO, "layers": 3, "shot": "sfx_rpd_shot", "mech": "sfx_rpd_mech", "tail": "sfx_tail_heavy_valley"},
		{"id": "k54", "is_player": true, "pos": Vector3.ZERO, "layers": 3, "shot": "sfx_k54_shot", "mech": "sfx_k54_mech", "tail": "sfx_tail_pistol"},
		{"id": "m79", "is_player": true, "pos": Vector3.ZERO, "layers": 3, "shot": "sfx_m79_shot", "mech": "sfx_m79_mech", "tail": "sfx_tail_launcher"},
		{"id": "b41", "is_player": true, "pos": Vector3.ZERO, "layers": 3, "shot": "sfx_b41_launch", "mech": "sfx_b41_mech", "tail": "sfx_tail_launcher"},
		{"id": "dshk", "is_player": false, "pos": Vector3(4.0, 0.0, 0.0), "layers": 3, "shot": "sfx_dshk_shot", "mech": "sfx_dshk_mech", "tail": "sfx_tail_heavy_valley"},
		{"id": "t54", "is_player": false, "pos": Vector3(10.0, 0.0, 0.0), "layers": 2, "shot": "sfx_tank_cannon", "mech": "", "tail": "sfx_tail_heavy_valley"},
	]
	for w_exp in weapon_expectations:
		var wid: String = str(w_exp["id"])
		audio.call("play_weapon_shot", wid, w_exp["pos"] as Vector3, bool(w_exp["is_player"]))
		var wt: Dictionary = audio.call("get_audio_feature_telemetry") as Dictionary
		var wl: Dictionary = wt.get("last_weapon_layers", {}) as Dictionary
		_assert(
			int(wl.get("layers", 0)) == int(w_exp["layers"])
			and str(wl.get("shot_key", "")) == str(w_exp["shot"])
			and str(wl.get("mech_key", "")) == str(w_exp["mech"])
			and str(wl.get("tail_key", "")) == str(w_exp["tail"]),
			"Weapon '%s' layer routing exact (layers=%d, shot=%s, mech=%s, tail=%s)" % [
				wid,
				int(wl.get("layers", 0)),
				str(wl.get("shot_key", "")),
				str(wl.get("mech_key", "")),
				str(wl.get("tail_key", "")),
			]
		)

	# V37-P1-02 Regression Guard: DShK 12.7mm Audio Routed from EnemyAIController & VehicleController
	var enemy_ai_src: String = _read_text_file("res://gameplay/EnemyAIController.gd")
	var vehicle_src: String = _read_text_file("res://gameplay/VehicleController.gd")
	_assert(
		enemy_ai_src.contains("play_weapon_shot\", vfx_weapon_id,")
		and not enemy_ai_src.contains("play_weapon_shot\", weapon_id,"),
		"[V37-P1-02] EnemyAIController routes play_weapon_shot using vfx_weapon_id (enables DShK 12.7mm audio)"
	)
	_assert(
		vehicle_src.contains("play_weapon_shot\", \"dshk\",")
		and not vehicle_src.contains("play_weapon_shot\", \"rpd\","),
		"[V37-P1-02] VehicleController M113 gunner routes play_weapon_shot using 'dshk' (not 'rpd')"
	)

	# Urban rifle tail routing in ch05
	audio.call("start_chapter_ambience", "ch05_phnom_penh_1979")
	audio.call("play_weapon_shot", "akm", Vector3.ZERO, true)
	var urban_layers: Dictionary = (audio.call("get_audio_feature_telemetry") as Dictionary).get("last_weapon_layers", {}) as Dictionary
	_assert(
		str(urban_layers.get("tail_key", "")) == "sfx_tail_rifle_urban",
		"AKM switches echo tail to urban slapback in ch05 (tail=%s)" % str(urban_layers.get("tail_key", ""))
	)

	# Wait unpaused so all delayed weapon cues drain to 0
	await _wait_sim_seconds(0.12)
	var after_unpaused_cues: int = int((audio.call("get_audio_feature_telemetry") as Dictionary).get("delayed_cues_pending", -1))
	_assert(after_unpaused_cues == 0, "All delayed weapon cues executed cleanly while unpaused (pending=%d)" % after_unpaused_cues)

	# Pause Freeze Verification: delayed cues stay frozen and gameplay loops pause cleanly
	audio.call("start_chapter_ambience", "ch01_xa_mat_1977")
	await _wait_frames(2)
	audio.call("play_weapon_shot", "akm", Vector3.ZERO, true)
	var queued_before_pause: int = int((audio.call("get_audio_feature_telemetry") as Dictionary).get("delayed_cues_pending", 0))
	paused = true
	await _wait_sim_seconds(0.14)
	var queued_during_pause: int = int((audio.call("get_audio_feature_telemetry") as Dictionary).get("delayed_cues_pending", 0))
	var rain_p: AudioStreamPlayer = audio.get("_amb_rain_player") as AudioStreamPlayer
	var insects_p: AudioStreamPlayer = audio.get("_amb_insects_player") as AudioStreamPlayer
	var dist_war_p: AudioStreamPlayer = audio.get("_amb_distant_war_player") as AudioStreamPlayer
	_assert(
		queued_before_pause >= 2 and queued_during_pause == queued_before_pause,
		"Delayed cues remain strictly frozen while SceneTree.paused == true (before=%d, during=%d)" % [queued_before_pause, queued_during_pause]
	)
	_assert(
		is_instance_valid(rain_p) and rain_p.stream_paused
		and is_instance_valid(insects_p) and insects_p.stream_paused
		and is_instance_valid(dist_war_p) and dist_war_p.stream_paused,
		"Gameplay ambience loops stream_paused == true during pause"
	)

	paused = false
	await _wait_sim_seconds(0.14)
	var queued_after_resume: int = int((audio.call("get_audio_feature_telemetry") as Dictionary).get("delayed_cues_pending", -1))
	_assert(queued_after_resume == 0, "Frozen delayed cues flush cleanly after unpause (pending=%d)" % queued_after_resume)
	_assert(
		is_instance_valid(rain_p) and not rain_p.stream_paused
		and is_instance_valid(insects_p) and not insects_p.stream_paused,
		"Gameplay ambience loops resume cleanly after unpause"
	)

	# ==========================================================================
	# SUITE 3 -- ALL 16 TACTICAL AUDIO DOMAINS END-TO-END
	# ==========================================================================
	print("[3/5] Suite 3: All 16 Tactical Audio Domains End-to-End...")

	var main_packed: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	_assert(main_packed != null, "Loaded res://scenes/Main.tscn")
	if main_packed != null:
		main_node = main_packed.instantiate()
		root.add_child(main_node)
		await _wait_frames(3)

	var battle: Node = null
	if is_instance_valid(main_node) and main_node.has_method("start_chapter_direct"):
		battle = main_node.call("start_chapter_direct", "ch00_thao_truong") as Node
		await _wait_frames(4)
	_assert(is_instance_valid(battle), "Started ch00_thao_truong live BattleLevel for end-to-end audio tests")

	var player: Node3D = battle.call("get_player") as Node3D if is_instance_valid(battle) and battle.has_method("get_player") else null
	var ballistics: Node = battle.call("get_ballistics") as Node if is_instance_valid(battle) and battle.has_method("get_ballistics") else null
	_assert(is_instance_valid(player) and is_instance_valid(ballistics), "PlayerController & ProjectileBallistics active in BattleLevel")

	var p_pos: Vector3 = player.global_position if is_instance_valid(player) else Vector3.ZERO

	# 3.1 Physical enemy near-miss in ProjectileBallistics triggering supersonic whiz crack
	if is_instance_valid(player) and is_instance_valid(ballistics) and ballistics.has_method("spawn_bullet"):
		await _wait_wall_msec(55)
		var prev_whiz_ms: int = int(audio.get("_last_whiz_msec"))
		var head_pos: Vector3 = player.global_position + Vector3(0.0, 1.45, 0.0)
		var b_origin: Vector3 = head_pos + Vector3(1.4, 0.0, -7.0)
		ballistics.call(
			"spawn_bullet",
			b_origin,
			Vector3(0.0, 0.0, 1.0),
			220.0,
			15.0,
			1.5,
			null,
			GameConstants.FACTION_KR,
			"akm",
			"AKM",
			false,
			false
		)
		await _wait_frames(6)
		var after_whiz_ms: int = int(audio.get("_last_whiz_msec"))
		_assert(
			after_whiz_ms > prev_whiz_ms,
			"Physical enemy near-miss bullet in ProjectileBallistics triggered supersonic whiz (prev=%d, after=%d)" % [prev_whiz_ms, after_whiz_ms]
		)

	# 3.2 PlayerController._detect_footstep_surface() in live BattleLevel
	if is_instance_valid(player) and player.has_method("_detect_footstep_surface"):
		var det_surf: int = int(player.call("_detect_footstep_surface"))
		_assert(
			det_surf >= 0 and det_surf <= GameConstants.SurfaceMaterial.FOLIAGE,
			"PlayerController._detect_footstep_surface() returns valid SurfaceMaterial (%d)" % det_surf
		)
	else:
		_assert(false, "PlayerController exposes _detect_footstep_surface()")

	# Return to menu so live AI gunfire cannot race deterministic AudioManager pool checks
	if is_instance_valid(main_node) and main_node.has_method("return_to_menu"):
		main_node.call("return_to_menu")
		await _wait_frames(3)
		_assert(main_node.call("get_active_battle") == null, "BattleLevel torn down cleanly for deterministic domain assertions")

	# 3.3 Supersonic bullet whiz crack vs distant whiz
	await _wait_wall_msec(50)
	audio.call("play_bullet_whiz", Vector3(1.2, 1.4, 0.0), true)
	_assert(
		_last_3d_player_has_stream(audio, _get_stream_by_key(audio, "sfx_bullet_whiz_crack")),
		"Close play_bullet_whiz routes to sfx_bullet_whiz_crack"
	)
	await _wait_wall_msec(50)
	audio.call("play_bullet_whiz", Vector3(5.2, 1.4, 0.0), false)
	_assert(
		_last_3d_player_has_stream(audio, _get_stream_by_key(audio, "sfx_bullet_whiz")),
		"Distant play_bullet_whiz routes to sfx_bullet_whiz"
	)

	# 3.4 All 9 SurfaceMaterial impacts
	var impact_cases: Array[Array] = [
		[GameConstants.SurfaceMaterial.DIRT, "sfx_impact_dirt"],
		[GameConstants.SurfaceMaterial.WOOD, "sfx_impact_wood"],
		[GameConstants.SurfaceMaterial.BRICK, "sfx_impact_brick"],
		[GameConstants.SurfaceMaterial.SANDBAG, "sfx_impact_sandbag"],
		[GameConstants.SurfaceMaterial.METAL, "sfx_impact_metal"],
		[GameConstants.SurfaceMaterial.FLESH, "sfx_impact_flesh"],
		[GameConstants.SurfaceMaterial.WATER, "sfx_impact_water"],
		[GameConstants.SurfaceMaterial.ROCK, "sfx_impact_rock"],
		[GameConstants.SurfaceMaterial.FOLIAGE, "sfx_impact_foliage"],
	]
	var impact_ok_count: int = 0
	for ic in impact_cases:
		await _wait_wall_msec(30)
		audio.call("play_impact", p_pos + Vector3(2.0, 0.5, -3.0), int(ic[0]))
		var exp_s: AudioStream = _get_stream_by_key(audio, str(ic[1]))
		if _last_3d_player_has_stream(audio, exp_s):
			impact_ok_count += 1
	_assert(impact_ok_count == 9, "All 9 SurfaceMaterial impacts route to distinct sfx_impact_* streams (%d/9)" % impact_ok_count)

	# 3.5 Multi-surface shell casings + weapon caliber pitch differentiation
	var casing_cases: Array[Array] = [
		[GameConstants.SurfaceMaterial.METAL, "k54", "sfx_shell_casing"],
		[GameConstants.SurfaceMaterial.DIRT, "akm", "sfx_shell_casing_dirt"],
		[GameConstants.SurfaceMaterial.WATER, "m79", "sfx_shell_casing_water"],
	]
	var casing_ok_count: int = 0
	var k54_casing_pitch: float = 0.0
	var m79_casing_pitch: float = 0.0
	for cc in casing_cases:
		await _wait_wall_msec(52)
		audio.call("play_shell_casing", p_pos + Vector3(0.5, 0.2, 0.0), int(cc[0]), str(cc[1]))
		var lp3d: AudioStreamPlayer3D = _get_last_3d_player(audio)
		var exp_c: AudioStream = _get_stream_by_key(audio, str(cc[2]))
		if is_instance_valid(lp3d) and lp3d.stream == exp_c:
			casing_ok_count += 1
			if str(cc[1]) == "k54":
				k54_casing_pitch = lp3d.pitch_scale
			elif str(cc[1]) == "m79":
				m79_casing_pitch = lp3d.pitch_scale
	_assert(casing_ok_count == 3, "Multi-surface shell casings route METAL/DIRT/WATER cleanly (%d/3)" % casing_ok_count)
	_assert(
		k54_casing_pitch > m79_casing_pitch and m79_casing_pitch > 0.0,
		"Shell casing pitch scales by weapon caliber (k54=%.2f > m79=%.2f)" % [k54_casing_pitch, m79_casing_pitch]
	)

	# 3.6 Explosions (frag, heavy, artillery), mortar whistle, debris fall & ear-safe tinnitus (<= -14 dB)
	audio.call("play_mortar_whistle", p_pos + Vector3(0.0, 20.0, -20.0))
	_assert(
		_last_3d_player_has_stream(audio, _get_stream_by_key(audio, "sfx_mortar_whistle")),
		"play_mortar_whistle routes to sfx_mortar_whistle"
	)

	await _wait_wall_msec(42)
	audio.call("play_explosion", p_pos + Vector3(0.0, 0.0, -45.0), 0.70, GameConstants.DamageType.EXPLOSIVE)
	_assert(
		_last_3d_player_has_stream(audio, _get_stream_by_key(audio, "sfx_explosion_frag")),
		"Frag explosion routes to sfx_explosion_frag"
	)

	await _wait_wall_msec(42)
	audio.call("play_explosion", p_pos + Vector3(6.0, 0.0, -45.0), 1.10, GameConstants.DamageType.EXPLOSIVE)
	_assert(
		_last_3d_player_has_stream(audio, _get_stream_by_key(audio, "sfx_explosion_heavy")),
		"Heavy explosion routes to sfx_explosion_heavy"
	)

	await _wait_wall_msec(42)
	var prev_tin_triggers: int = int((audio.call("get_audio_feature_telemetry") as Dictionary).get("tinnitus_triggers", 0))
	var listener_pos: Vector3 = audio.call("_get_listener_pos") as Vector3
	audio.call("play_explosion", listener_pos + Vector3(0.0, 0.0, -3.5), 1.65, GameConstants.DamageType.ARTILLERY)
	_assert(
		_last_3d_player_has_stream(audio, _get_stream_by_key(audio, "sfx_explosion_artillery")),
		"Artillery explosion routes to sfx_explosion_artillery"
	)
	var tin_tel: Dictionary = audio.call("get_audio_feature_telemetry") as Dictionary
	var tin_player: AudioStreamPlayer = audio.get("_tinnitus_player") as AudioStreamPlayer
	_assert(
		int(tin_tel.get("tinnitus_triggers", 0)) > prev_tin_triggers and float(tin_tel.get("tinnitus_level", 0.0)) > 0.20,
		"Close artillery blast triggers concussive tinnitus (level=%.2f)" % float(tin_tel.get("tinnitus_level", 0.0))
	)
	_assert(
		is_instance_valid(tin_player) and tin_player.volume_db <= -14.0,
		"Blast tinnitus ear-safety cap enforced (volume_db=%.2f <= -14.0 dB)" % (tin_player.volume_db if is_instance_valid(tin_player) else 99.0)
	)
	_assert(int(tin_tel.get("delayed_cues_pending", 0)) >= 2, "Explosion schedules delayed shrapnel & falling debris cues")

	audio.call("play_debris_fall", p_pos + Vector3(3.0, 0.0, -3.0), "dirt")
	_assert(_last_3d_player_has_stream(audio, _get_stream_by_key(audio, "sfx_debris_fall_dirt")), "play_debris_fall('dirt') routes to sfx_debris_fall_dirt")
	audio.call("play_debris_fall", p_pos + Vector3(3.0, 0.0, -3.0), "wood_brick")
	_assert(_last_3d_player_has_stream(audio, _get_stream_by_key(audio, "sfx_debris_fall_wood_brick")), "play_debris_fall('wood_brick') routes to sfx_debris_fall_wood_brick")

	# 3.7 Multi-surface LevelBuilder.get_surface_material_at() across ch01, ch03, ch04, ch05
	var lb_probe: LevelBuilder = LevelBuilder.new()
	lb_probe.name = "QA9SurfaceProbeLevelBuilder"
	root.add_child(lb_probe)
	temp_nodes.append(lb_probe)

	lb_probe.build_level(cat.call("get_chapter", "ch01_xa_mat_1977") as Dictionary)
	var ch01_puddle: int = lb_probe.get_surface_material_at(Vector3(0.0, 0.0, 0.0))
	var ch01_dry: int = lb_probe.get_surface_material_at(Vector3(0.0, 0.0, 4.0))
	_assert(
		ch01_puddle == GameConstants.SurfaceMaterial.WATER and ch01_dry == GameConstants.SurfaceMaterial.DIRT,
		"ch01 LevelBuilder.get_surface_material_at detects monsoon puddle WATER (%d) & dry road DIRT (%d)" % [ch01_puddle, ch01_dry]
	)

	lb_probe.build_level(cat.call("get_chapter", "ch03_ba_chuc_1978") as Dictionary)
	var ch03_road: int = lb_probe.get_surface_material_at(Vector3(0.0, 0.0, 20.0))
	_assert(
		ch03_road == GameConstants.SurfaceMaterial.BRICK,
		"ch03 LevelBuilder.get_surface_material_at detects town pagoda road BRICK (%d)" % ch03_road
	)

	lb_probe.build_level(cat.call("get_chapter", "ch04_ben_soi_1978") as Dictionary)
	var ch04_bridge: int = lb_probe.get_surface_material_at(Vector3(0.0, 0.25, -8.0))
	var ch04_river: int = lb_probe.get_surface_material_at(Vector3(12.0, -0.30, -8.0))
	_assert(
		ch04_bridge == GameConstants.SurfaceMaterial.WOOD and ch04_river == GameConstants.SurfaceMaterial.WATER,
		"ch04 LevelBuilder.get_surface_material_at detects pontoon bridge WOOD (%d) & river WATER (%d)" % [ch04_bridge, ch04_river]
	)

	lb_probe.build_level(cat.call("get_chapter", "ch05_phnom_penh_1979") as Dictionary)
	var ch05_road: int = lb_probe.get_surface_material_at(Vector3(0.0, 0.0, 20.0))
	_assert(
		ch05_road == GameConstants.SurfaceMaterial.BRICK,
		"ch05 LevelBuilder.get_surface_material_at detects urban boulevard BRICK (%d)" % ch05_road
	)

	lb_probe.clear_level()
	root.remove_child(lb_probe)
	temp_nodes.erase(lb_probe)
	lb_probe.queue_free()

	# 3.8 Multi-surface footsteps (6 distinct streams) & gear rattle (all 6 kinds)
	var footstep_cases: Array[Array] = [
		[GameConstants.SurfaceMaterial.DIRT, "sfx_footstep"],
		[GameConstants.SurfaceMaterial.WOOD, "sfx_footstep_wood"],
		[GameConstants.SurfaceMaterial.BRICK, "sfx_footstep_stone"],
		[GameConstants.SurfaceMaterial.WATER, "sfx_footstep_water"],
		[GameConstants.SurfaceMaterial.METAL, "sfx_footstep_metal"],
		[GameConstants.SurfaceMaterial.FOLIAGE, "sfx_footstep_foliage"],
	]
	var footstep_ok: int = 0
	for fc in footstep_cases:
		audio.call("play_footstep", Vector3(8.0, 0.0, 0.0), int(fc[0]), false)
		var exp_fs: AudioStream = _get_stream_by_key(audio, str(fc[1]))
		if _pool_3d_contains_stream(audio, exp_fs):
			footstep_ok += 1
	_assert(footstep_ok == 6, "All 6 distinct footstep surfaces (DIRT/WOOD/STONE/WATER/METAL/FOLIAGE) route cleanly (%d/6)" % footstep_ok)

	var gear_cases: Array[Array] = [
		["step", "sfx_gear_rattle_step"],
		["sprint", "sfx_gear_rattle_sprint"],
		["stance", "sfx_gear_stance_change"],
		["vault", "sfx_gear_vault"],
		["land", "sfx_land_impact"],
		["prone", "sfx_prone_crawl"],
	]
	var gear_ok: int = 0
	for gc in gear_cases:
		await _wait_wall_msec(105)
		audio.call("play_gear_rattle", p_pos, str(gc[0]), true)
		if _last_2d_player_has_stream(audio, _get_stream_by_key(audio, str(gc[1]))):
			gear_ok += 1
	_assert(gear_ok == 6, "All 6 gear rattle & movement foley kinds route cleanly (%d/6)" % gear_ok)

	# 3.9 Weapon handling & all 5 distinct weapon reloads
	var handling_cases: Array[Array] = [
		["equip", "akm", "sfx_weapon_equip_rifle"],
		["equip", "rpd", "sfx_weapon_equip_heavy"],
		["equip", "k54", "sfx_weapon_equip_pistol"],
		["ads_in", "akm", "sfx_weapon_ads_in"],
		["ads_out", "akm", "sfx_weapon_ads_out"],
		["dry_fire", "akm", "sfx_weapon_dry_fire"],
		["bipod_deploy", "rpd", "sfx_bipod_deploy"],
		["grenade_throw", "akm", "sfx_grenade_throw"],
	]
	var handling_ok: int = 0
	for hc in handling_cases:
		audio.call("play_weapon_handling", str(hc[0]), str(hc[1]))
		if _last_2d_player_has_stream(audio, _get_stream_by_key(audio, str(hc[2]))):
			handling_ok += 1
	_assert(handling_ok == 8, "All 8 weapon handling actions route cleanly (%d/8)" % handling_ok)

	var reload_cases: Array[Array] = [
		["akm", "sfx_reload"],
		["rpd", "sfx_reload_rpd"],
		["k54", "sfx_reload_k54"],
		["m79", "sfx_reload_m79"],
		["b41", "sfx_reload_b41"],
	]
	var reload_ok: int = 0
	for rc in reload_cases:
		audio.call("play_reload", str(rc[0]))
		if _last_2d_player_has_stream(audio, _get_stream_by_key(audio, str(rc[1]))):
			reload_ok += 1
	_assert(reload_ok == 5, "All 5 weapons have distinct reload audio streams (%d/5)" % reload_ok)

	# 3.10 Breathing exertion, player hurt grunts & low-health heartbeat
	audio.call("play_player_exertion", 0.15, true)
	await _wait_sim_seconds(0.12)
	var br_tel: Dictionary = audio.call("get_audio_feature_telemetry") as Dictionary
	var breath_p: AudioStreamPlayer = audio.get("_breath_player") as AudioStreamPlayer
	_assert(
		float(br_tel.get("breath_level", 0.0)) > 0.05 and is_instance_valid(breath_p) and breath_p.playing,
		"Low stamina (< 0.35) activates heavy breathing exertion loop (level=%.2f)" % float(br_tel.get("breath_level", 0.0))
	)
	audio.call("play_player_exertion", 0.80, false)
	_assert(
		_last_2d_player_has_stream(audio, _get_stream_by_key(audio, "sfx_breath_exhale")),
		"Stamina recovery triggers sfx_breath_exhale"
	)

	await _wait_wall_msec(400)
	audio.call("play_player_hurt", 12.0, GameConstants.DamageType.BALLISTIC)
	_assert(_last_2d_player_has_stream(audio, _get_stream_by_key(audio, "sfx_player_hurt_light")), "Light damage routes to sfx_player_hurt_light")
	audio.call("play_player_hurt", 34.0, GameConstants.DamageType.EXPLOSIVE)
	_assert(_last_2d_player_has_stream(audio, _get_stream_by_key(audio, "sfx_player_hurt_heavy")), "Heavy/explosive damage routes to sfx_player_hurt_heavy")

	audio.call("update_player_health_audio", 0.22, false)
	await _wait_sim_seconds(0.15)
	var hb_p: AudioStreamPlayer = audio.get("_heartbeat_player") as AudioStreamPlayer
	var hb_active_low: bool = bool(audio.get("_heartbeat_active"))
	var hb_lvl_low: float = float((audio.call("get_audio_feature_telemetry") as Dictionary).get("heartbeat_level", 0.0))
	_assert(
		hb_active_low and hb_lvl_low > 0.05 and is_instance_valid(hb_p) and hb_p.playing,
		"Low health (< 0.40 HP) activates heartbeat loop (level=%.2f)" % hb_lvl_low
	)
	audio.call("update_player_health_audio", 0.85, false)
	await _wait_sim_seconds(0.45)
	var hb_active_healed: bool = bool(audio.get("_heartbeat_active"))
	_assert(
		not hb_active_healed and is_instance_valid(hb_p) and (not hb_p.playing or hb_p.volume_db <= -79.0),
		"Healing above 0.65 HP silences heartbeat loop cleanly"
	)

	# 3.11 Chapter acoustic & weather profiles
	audio.call("start_chapter_ambience", "ch01_xa_mat_1977")
	var ch01_rain: String = str((audio.call("get_audio_feature_telemetry") as Dictionary).get("rain_track", ""))
	var ch01_thunder: bool = bool(audio.get("_chapter_thunder_enabled"))
	_assert(ch01_rain == "amb_weather_rain_heavy" and ch01_thunder, "ch01 profile: heavy monsoon rain + thunder enabled")

	audio.call("start_chapter_ambience", "ch03_ba_chuc_1978")
	var ch03_rain: String = str((audio.call("get_audio_feature_telemetry") as Dictionary).get("rain_track", ""))
	audio.call("play_weapon_shot", "akm", Vector3.ZERO, true)
	var ch03_tail: String = str(((audio.call("get_audio_feature_telemetry") as Dictionary).get("last_weapon_layers", {}) as Dictionary).get("tail_key", ""))
	_assert(ch03_rain == "amb_weather_rain_light" and ch03_tail == "sfx_tail_rifle_urban", "ch03 profile: light rain + urban reflection tail")

	audio.call("start_chapter_ambience", "ch04_ben_soi_1978")
	var ch04_dw: float = float(audio.get("_chapter_distant_war_gain_db"))
	audio.call("start_chapter_ambience", "ch05_phnom_penh_1979")
	var ch05_dw: float = float(audio.get("_chapter_distant_war_gain_db"))
	_assert(ch04_dw >= -12.0 and ch05_dw >= -10.0, "ch04/ch05 profiles: high distant-war ambience (ch04=%.1f dB, ch05=%.1f dB)" % [ch04_dw, ch05_dw])

	audio.call("start_chapter_ambience", "ch00_thao_truong")
	var ch00_wild: bool = bool(audio.get("_chapter_wildlife_enabled"))
	var ch00_rain: String = str((audio.call("get_audio_feature_telemetry") as Dictionary).get("rain_track", ""))
	_assert(ch00_wild and ch00_rain.is_empty(), "ch00 profile: daylight wildlife enabled, dry sky")

	# 3.12 4-Tier Hitmarkers (normal, armor, kill, headshot)
	var hm_cases: Array[Array] = [
		[false, false, false, "sfx_hitmarker"],
		[false, false, true, "sfx_hitmarker_armor"],
		[true, false, false, "sfx_hitmarker_kill"],
		[true, true, false, "sfx_hitmarker_headshot"],
	]
	var hm_ok: int = 0
	for hmc in hm_cases:
		await _wait_wall_msec(30)
		audio.call("play_hitmarker", bool(hmc[0]), bool(hmc[1]), bool(hmc[2]))
		if _last_2d_player_has_stream(audio, _get_stream_by_key(audio, str(hmc[3]))):
			hm_ok += 1
	_assert(hm_ok == 4, "All 4 hitmarker tiers (normal/armor/kill/headshot) route cleanly (%d/4)" % hm_ok)

	# ==========================================================================
	# SUITE 4 -- PACK_AUDIO_HQ DLC HOT-RELOAD, TOGGLE, PRC-25 VO & 3D CHATTER
	# ==========================================================================
	print("[4/5] Suite 4: pack_audio_hq DLC Hot-Reload, Toggle, Vietnamese Radio VO & 3D Squad Chatter...")

	_assert(
		FileAccess.file_exists("res://assets/packs/pack_audio_hq/audio_hq_manifest.json")
		and FileAccess.file_exists("res://assets/packs/pack_audio_hq/amb_jungle_border.ogg")
		and FileAccess.file_exists("res://assets/packs/pack_audio_hq/vo/radio/radio_ch01_o1_start.ogg")
		and FileAccess.file_exists("res://assets/packs/pack_audio_hq/vo/chatter/chatter_b41_fire_dung.ogg"),
		"Real pack_audio_hq files present on disk (manifest, HQ OGG ambience, radio VO, 3D battle chatter)"
	)

	# Build a real Godot 4.7.2 PCKPacker fixture in isolated QA_DLC_ROOT and mount via DLCManager
	var pck_ok: Dictionary = _install_isolated_hq_audio_pck(dlc, cs)
	_assert(bool(pck_ok.get("ok", false)), "Built & mounted isolated Godot 4.7.2 pack_audio_hq.pck in %s" % QA_DLC_ROOT)
	_assert(bool(dlc.call("is_pack_installed", GameConstants.DLC_PACK_AUDIO_HQ)), "DLCManager.is_pack_installed('pack_audio_hq') == true")
	_assert(bool(dlc.call("is_pack_mounted", GameConstants.DLC_PACK_AUDIO_HQ)), "DLCManager.is_pack_mounted('pack_audio_hq') == true")
	_assert(bool(dlc.call("is_hq_audio_active")), "DLCManager.is_hq_audio_active() == true")

	var resolved_amb: String = str(dlc.call("resolve_audio_path", "res://assets/audio/amb_jungle_border.wav"))
	var resolved_akm: String = str(dlc.call("resolve_audio_path", "res://assets/audio/sfx_akm_shot.wav"))
	var resolved_chatter: String = str(dlc.call("resolve_hq_audio_path", "vo/chatter/chatter_b41_fire_dung.ogg"))
	var resolved_manifest: String = str(dlc.call("get_audio_hq_manifest_path"))
	_assert(
		resolved_amb == "res://assets/packs/pack_audio_hq/amb_jungle_border.ogg",
		"DLCManager.resolve_audio_path routes .wav -> HQ .ogg override (got '%s')" % resolved_amb
	)
	_assert(
		resolved_akm == "res://assets/packs/pack_audio_hq/sfx_akm_shot.wav",
		"DLCManager.resolve_audio_path routes .wav -> HQ 44.1kHz .wav (got '%s')" % resolved_akm
	)
	_assert(
		resolved_chatter == "res://assets/packs/pack_audio_hq/vo/chatter/chatter_b41_fire_dung.ogg",
		"DLCManager.resolve_hq_audio_path resolves chatter clip cleanly"
	)
	_assert(
		resolved_manifest == GameConstants.DLC_AUDIO_HQ_MANIFEST_PATH,
		"DLCManager.get_audio_hq_manifest_path returns frozen manifest path"
	)

	audio.call("reload_audio_streams")
	await _wait_frames(2)

	var hq_loaded: bool = bool(audio.call("is_hq_audio_loaded"))
	var hq_count: int = int(audio.call("get_hq_stream_count"))
	var vo_counts: Dictionary = audio.call("get_vo_manifest_counts") as Dictionary
	var radio_vo_count: int = int(vo_counts.get("radio_vo_exact", 0))
	var chatter_cats: int = int(vo_counts.get("battle_chatter_categories", 0))
	var variant_loaded: int = int(vo_counts.get("variant_streams_loaded", 0))

	_assert(hq_loaded, "AudioManager.is_hq_audio_loaded() == true after hot-reload")
	_assert(hq_count >= 100, "AudioManager.get_hq_stream_count() >= 100 (got %d)" % hq_count)
	_assert(radio_vo_count >= 105, "HQ VO manifest radio_vo_exact >= 105 (got %d)" % radio_vo_count)
	_assert(chatter_cats >= 12, "HQ VO manifest battle_chatter_categories >= 12 (got %d)" % chatter_cats)
	_assert(variant_loaded >= 40, "HQ anti-repetition variant streams loaded >= 40 (got %d)" % variant_loaded)

	# Verify HQ anti-repetition variant pickup on AKM
	audio.call("play_weapon_shot", "akm", Vector3.ZERO, true)
	var hq_akm_layers: Dictionary = (audio.call("get_audio_feature_telemetry") as Dictionary).get("last_weapon_layers", {}) as Dictionary
	_assert(bool(hq_akm_layers.get("used_hq_variant", false)), "AKM weapon fire uses HQ anti-repetition variant pool")

	# Emit EventBus.radio_message with real Ch01 Vietnamese objective line -> verify _radio_vo_player plays OGG
	var c3d_player: AudioStreamPlayer3D = audio.get("_chatter_3d_player") as AudioStreamPlayer3D
	if is_instance_valid(c3d_player):
		c3d_player.stop()
	var prev_radio_played: int = int((audio.call("get_audio_feature_telemetry") as Dictionary).get("radio_vo_played", 0))
	eb.emit_signal(
		"radio_message",
		"Tiểu đội trưởng",
		"HUNG-30",
		"Báo động toàn chốt! Địch vượt biên tập kích trong màn mưa đêm! Bám tuyến bao cát giữ chặt cửa khẩu!",
		4.5,
		2
	)
	var rvo_player: AudioStreamPlayer = audio.get("_radio_vo_player") as AudioStreamPlayer
	var radio_played_now: int = int((audio.call("get_audio_feature_telemetry") as Dictionary).get("radio_vo_played", 0))
	_assert(
		is_instance_valid(rvo_player)
		and rvo_player.stream != null
		and rvo_player.stream is AudioStreamOggVorbis
		and rvo_player.playing
		and radio_played_now > prev_radio_played,
		"EventBus.radio_message plays matched Vietnamese Ch01 PRC-25 OGG VO on _radio_vo_player (count=%d)" % radio_played_now
	)

	# V37-P1-03 Regression Guard: Single-Channel Radio vs 3D Battle Chatter Arbitration
	var prev_chatter_played: int = int((audio.call("get_audio_feature_telemetry") as Dictionary).get("battle_chatter_played", 0))
	eb.emit_signal("squad_battle_chatter", "enemy_spotted", "HUNG-30", Vector3(2.0, 0.0, -4.0))
	var after_same_call_count: int = int((audio.call("get_audio_feature_telemetry") as Dictionary).get("battle_chatter_played", 0))
	_assert(
		is_instance_valid(c3d_player)
		and not c3d_player.playing
		and after_same_call_count == prev_chatter_played,
		"[V37-P1-03] Same-callsign ('HUNG-30') 3D chatter blocked during active PRC-25 radio VO (no double-talk)"
	)

	eb.emit_signal("squad_battle_chatter", "flanking", "NAM-32", Vector3(3.0, 0.0, -5.0))
	var after_non_urgent_count: int = int((audio.call("get_audio_feature_telemetry") as Dictionary).get("battle_chatter_played", 0))
	_assert(
		is_instance_valid(c3d_player)
		and not c3d_player.playing
		and after_non_urgent_count == prev_chatter_played,
		"[V37-P1-03] Non-urgent cross-soldier ('NAM-32' flanking) 3D chatter blocked during active PRC-25 radio VO"
	)

	# Urgent cross-soldier callout ('b41_fire' from 'DUNG-33') IS allowed while 'HUNG-30' is on radio
	var chatter_pos: Vector3 = Vector3(4.0, 0.0, -6.0)
	eb.emit_signal("squad_battle_chatter", "b41_fire", "DUNG-33", chatter_pos)
	var chatter_played_now: int = int((audio.call("get_audio_feature_telemetry") as Dictionary).get("battle_chatter_played", 0))
	_assert(
		is_instance_valid(c3d_player)
		and c3d_player.stream != null
		and c3d_player.stream is AudioStreamOggVorbis
		and c3d_player.playing
		and c3d_player.global_position.distance_to(chatter_pos) < 0.05
		and chatter_played_now > prev_chatter_played,
		"[V37-P1-03] Urgent cross-soldier ('DUNG-33' b41_fire) 3D battle chatter plays at %s during active radio" % str(chatter_pos)
	)

	# Live toggle OFF -> instant fallback to Base -> live toggle ON -> instant reload back to HQ
	cs.set("enable_hq_audio", false)
	eb.emit_signal("dlc_audio_hq_toggled", false)
	await _wait_frames(2)
	_assert(
		not bool(dlc.call("is_hq_audio_active"))
		and not bool(audio.call("is_hq_audio_loaded"))
		and int(audio.call("get_hq_stream_count")) == 0
		and int(audio.call("get_loaded_stream_count")) >= 101,
		"Toggling enable_hq_audio=false instantly falls back to Base 101 WAV streams"
	)

	cs.set("enable_hq_audio", true)
	eb.emit_signal("dlc_audio_hq_toggled", true)
	await _wait_frames(2)
	_assert(
		bool(dlc.call("is_hq_audio_active"))
		and bool(audio.call("is_hq_audio_loaded"))
		and int(audio.call("get_hq_stream_count")) >= 100,
		"Toggling enable_hq_audio=true instantly hot-reloads back to HQ 44.1 kHz pack"
	)

	# ==========================================================================
	# SUITE 5 -- PAUSEANDSETTINGSUI & RESOURCEMANAGERUI HQ CONTROLS + ZERO LEAKS
	# ==========================================================================
	print("[5/5] Suite 5: PauseAndSettingsUI & ResourceManagerUI HQ Audio Controls + Zero Leaks...")

	var settings_ui: Control = main_node.call("get_settings_ui") as Control if is_instance_valid(main_node) and main_node.has_method("get_settings_ui") else null
	var rm_ui: Control = main_node.call("get_resource_manager_ui") as Control if is_instance_valid(main_node) and main_node.has_method("get_resource_manager_ui") else null
	_assert(is_instance_valid(settings_ui) and settings_ui.has_method("get_hq_audio_button"), "PauseAndSettingsUI exposes get_hq_audio_button()")
	_assert(is_instance_valid(rm_ui), "Main exposes ResourceManagerUI")

	if is_instance_valid(settings_ui) and settings_ui.has_method("get_hq_audio_button"):
		settings_ui.call("open_settings_only")
		await _wait_frames(2)
		var btn_hq: Button = settings_ui.call("get_hq_audio_button") as Button
		_assert(is_instance_valid(btn_hq), "PauseAndSettingsUI.get_hq_audio_button() returns valid Button")
		if is_instance_valid(btn_hq):
			_assert(
				btn_hq.text == "HQ 44.1KHZ: BẬT",
				"When installed & enabled, HQ button displays 'HQ 44.1KHZ: BẬT' (got '%s')" % btn_hq.text
			)

			# Click to disable HQ audio live
			btn_hq.pressed.emit()
			await _wait_frames(2)
			_assert(
				not bool(cs.get("enable_hq_audio"))
				and btn_hq.text == "HQ 44.1KHZ: TẮT"
				and not bool(audio.call("is_hq_audio_loaded")),
				"Clicking HQ button toggles CampaignState.enable_hq_audio=false, text='HQ 44.1KHZ: TẮT' & reloads Base AudioManager"
			)

			# Click again to re-enable HQ audio live
			btn_hq.pressed.emit()
			await _wait_frames(2)
			_assert(
				bool(cs.get("enable_hq_audio"))
				and btn_hq.text == "HQ 44.1KHZ: BẬT"
				and bool(audio.call("is_hq_audio_loaded")),
				"Clicking HQ button again re-enables CampaignState.enable_hq_audio=true, text='HQ 44.1KHZ: BẬT' & reloads HQ AudioManager"
			)
		settings_ui.call("close_panel")
		await _wait_frames(2)

	# Verify ResourceManagerUI HQ Audio category filter & live toggle
	if is_instance_valid(rm_ui):
		rm_ui.call("open_manager", GameConstants.DLC_PACK_AUDIO_HQ, false)
		await _wait_frames(2)
		rm_ui.call("set_category_filter", "audio")
		await _wait_frames(1)
		var cards_v: Variant = rm_ui.get("_card_widgets")
		var has_hq_card: bool = (cards_v is Dictionary and (cards_v as Dictionary).has(GameConstants.DLC_PACK_AUDIO_HQ))
		_assert(has_hq_card, "ResourceManagerUI renders pack_audio_hq card under 'audio' tab")

		await _wait_wall_msec(180)
		rm_ui.call("_on_pack_toggle_pressed", GameConstants.DLC_PACK_AUDIO_HQ, "enable_hq_audio")
		await _wait_frames(2)
		_assert(
			not bool(cs.get("enable_hq_audio")) and not bool(audio.call("is_hq_audio_loaded")),
			"ResourceManagerUI HQ toggle switches CampaignState & AudioManager to Base live"
		)

		await _wait_wall_msec(180)
		rm_ui.call("_on_pack_toggle_pressed", GameConstants.DLC_PACK_AUDIO_HQ, "enable_hq_audio")
		await _wait_frames(2)
		_assert(
			bool(cs.get("enable_hq_audio")) and bool(audio.call("is_hq_audio_loaded")),
			"ResourceManagerUI HQ toggle restores HQ audio live"
		)
		rm_ui.call("close_manager")
		await _wait_frames(2)

	# Delete pack_audio_hq in isolated root -> verify PauseAndSettingsUI reverts to 'TẢI GÓI HQ'
	var del_res: Dictionary = dlc.call("delete_pack", GameConstants.DLC_PACK_AUDIO_HQ) as Dictionary
	await _wait_frames(2)
	_assert(bool(del_res.get("ok", false)) and not bool(dlc.call("is_pack_installed", GameConstants.DLC_PACK_AUDIO_HQ)), "Deleted isolated pack_audio_hq cleanly")
	_assert(not bool(audio.call("is_hq_audio_loaded")), "Deleting pack_audio_hq auto-reloads AudioManager back to Base")

	if is_instance_valid(settings_ui) and settings_ui.has_method("get_hq_audio_button"):
		settings_ui.call("open_settings_only")
		await _wait_frames(2)
		var btn_hq2: Button = settings_ui.call("get_hq_audio_button") as Button
		_assert(
			is_instance_valid(btn_hq2) and btn_hq2.text == "TẢI GÓI HQ",
			"When uninstalled, PauseAndSettingsUI HQ button displays 'TẢI GÓI HQ' (got '%s')" % (btn_hq2.text if is_instance_valid(btn_hq2) else "<null>")
		)
		settings_ui.call("close_panel")
		await _wait_frames(2)

	# V37-P1-01 Regression Guard: In-Battle Pause 'TẢI GÓI HQ' opens ResourceManagerUI cleanly
	if is_instance_valid(main_node) and main_node.has_method("start_chapter_direct") and is_instance_valid(rm_ui):
		var battle_p1: Node = main_node.call("start_chapter_direct", "ch00_thao_truong") as Node
		await _wait_frames(4)
		_assert(is_instance_valid(battle_p1) and not paused, "[V37-P1-01] Launched ch00_thao_truong for in-battle HQ DLC modal check")

		# Unpaused battle must safely ignore request_open_resource_manager
		eb.emit_signal("request_open_resource_manager", GameConstants.DLC_PACK_AUDIO_HQ, false)
		await _wait_frames(2)
		_assert(not rm_ui.visible, "[V37-P1-01] Unpaused live battle safely ignores request_open_resource_manager")

		# Pause battle -> PauseAndSettingsUI opens -> click 'TẢI GÓI HQ'
		eb.emit_signal("request_pause_toggle")
		await _wait_frames(2)
		var battle_pause_ui: Control = battle_p1.get("_pause_ui") as Control if is_instance_valid(battle_p1) else null
		_assert(
			paused and is_instance_valid(battle_pause_ui) and battle_pause_ui.visible,
			"[V37-P1-01] Battle pause opens PauseAndSettingsUI (paused=%s)" % str(paused)
		)

		if is_instance_valid(battle_pause_ui) and battle_pause_ui.has_method("get_hq_audio_button"):
			var btn_battle_hq: Button = battle_pause_ui.call("get_hq_audio_button") as Button
			_assert(
				is_instance_valid(btn_battle_hq) and btn_battle_hq.text == "TẢI GÓI HQ",
				"[V37-P1-01] In-battle Pause HQ button shows 'TẢI GÓI HQ' when uninstalled"
			)
			if is_instance_valid(btn_battle_hq):
				btn_battle_hq.pressed.emit()
				await _wait_frames(2)
				_assert(
					rm_ui.visible and not battle_pause_ui.visible and paused,
					"[V37-P1-01] Clicking in-battle 'TẢI GÓI HQ' opens ResourceManagerUI (rm_vis=%s, pause_vis=%s, paused=%s)" % [
						str(rm_ui.visible),
						str(battle_pause_ui.visible),
						str(paused),
					]
				)

				# Close ResourceManagerUI -> PauseAndSettingsUI restores cleanly, world stays paused, MainMenu stays hidden
				rm_ui.call("close_manager")
				await _wait_frames(2)
				var main_menu_ctrl: Control = main_node.call("get_main_menu") as Control if main_node.has_method("get_main_menu") else null
				_assert(
					not rm_ui.visible
					and battle_pause_ui.visible
					and paused
					and (not is_instance_valid(main_menu_ctrl) or not main_menu_ctrl.visible),
					"[V37-P1-01] Closing ResourceManagerUI restores in-battle PauseAndSettingsUI while keeping paused=true & MainMenu hidden"
				)

		# Cleanly unpause & return to menu
		paused = false
		main_node.call("return_to_menu")
		await _wait_frames(3)
		_assert(main_node.call("get_active_battle") == null and not paused, "[V37-P1-01] Returned cleanly to Main Menu after in-battle DLC flow")

	await _finish_and_quit(
		eb,
		cs,
		dlc,
		audio,
		main_node,
		temp_nodes,
		had_orig_save,
		orig_save_bytes,
		orig_master_vol,
		orig_sfx_vol,
		orig_music_vol,
		orig_hq_audio,
		orig_touch_pref,
		orig_mouse_mode,
		orig_auto_refresh,
		orphan_baseline
	)


func _finish_and_quit(
	eb: Node,
	cs: Node,
	dlc: Node,
	audio: Node,
	main_node: Node,
	temp_nodes: Array[Node],
	had_orig_save: bool,
	orig_save_bytes: PackedByteArray,
	orig_master_vol: float,
	orig_sfx_vol: float,
	orig_music_vol: float,
	orig_hq_audio: bool,
	orig_touch_pref: bool,
	orig_mouse_mode: Input.MouseMode,
	orig_auto_refresh: bool,
	orphan_baseline: int
) -> void:
	paused = false

	if is_instance_valid(eb) and eb.has_signal("dlc_audio_hq_toggled") and eb.is_connected("dlc_audio_hq_toggled", _on_dlc_audio_hq_toggled):
		eb.disconnect("dlc_audio_hq_toggled", _on_dlc_audio_hq_toggled)

	for tn in temp_nodes:
		if is_instance_valid(tn):
			if tn.get_parent() != null:
				tn.get_parent().remove_child(tn)
			tn.queue_free()
	temp_nodes.clear()

	if is_instance_valid(main_node):
		if main_node.get_parent() != null:
			main_node.get_parent().remove_child(main_node)
		main_node.queue_free()

	if is_instance_valid(audio) and audio.has_method("stop_all_gameplay_audio"):
		audio.call("stop_all_gameplay_audio")

	# Restore DLCManager to default root & wipe QA_DLC_ROOT
	if is_instance_valid(dlc):
		if dlc.has_method("set_auto_refresh_enabled"):
			dlc.call("set_auto_refresh_enabled", false)
		if dlc.has_method("set_dlc_root_override"):
			dlc.call("set_dlc_root_override", GameConstants.DLC_DEFAULT_ROOT_DIR)
		if dlc.has_method("set_auto_refresh_enabled"):
			dlc.call("set_auto_refresh_enabled", orig_auto_refresh)
	_remove_dir_recursive(QA_DLC_ROOT)

	# Restore CampaignState preferences & persistent save file
	if is_instance_valid(cs):
		if "master_volume" in cs:
			cs.set("master_volume", orig_master_vol)
		if "sfx_volume" in cs:
			cs.set("sfx_volume", orig_sfx_vol)
		if "music_volume" in cs:
			cs.set("music_volume", orig_music_vol)
		if "enable_hq_audio" in cs:
			cs.set("enable_hq_audio", orig_hq_audio)
		if "show_touch_controls" in cs:
			cs.set("show_touch_controls", orig_touch_pref)

	if had_orig_save:
		_write_file_bytes(SAVE_PATH, orig_save_bytes)
	elif FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)

	if is_instance_valid(audio):
		if audio.has_method("apply_volume_settings"):
			audio.call("apply_volume_settings")
		if audio.has_method("reload_audio_streams"):
			audio.call("reload_audio_streams")
		if audio.has_method("stop_all_gameplay_audio"):
			audio.call("stop_all_gameplay_audio")

	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = orig_mouse_mode

	await _wait_frames(4)

	var orphan_after: int = Node.get_orphan_node_ids().size()
	var orphan_delta: int = orphan_after - orphan_baseline
	_assert(
		orphan_delta <= 0,
		"Zero leaked orphan nodes after full teardown (before=%d, after=%d, delta=%d)" % [orphan_baseline, orphan_after, orphan_delta]
	)
	if orphan_delta > 0:
		var ids: Array[int] = Node.get_orphan_node_ids()
		var sample_count: int = mini(ids.size(), 10)
		for i in range(sample_count):
			var obj: Object = instance_from_id(ids[i])
			printerr("    [ORPHAN] id=%d obj=%s" % [ids[i], str(obj)])

	_finished = true
	print("=== QA GATE 9 SUMMARY: PASSED=%d  FAILED=%d ===" % [_passed, _failed])
	if _failed == 0:
		print("[PASS] QA GATE 9 (V3.7.0 HQ COMBAT AUDIO ENGINE & PACK_AUDIO_HQ DLC) PASSED!")
	else:
		printerr("[FAIL] QA GATE 9 FAILED WITH %d ERROR(S)!" % _failed)
	quit(0 if _failed == 0 else 1)


# ==============================================================================
# HELPERS
# ==============================================================================

func _get_stream_by_key(audio: Node, key: String) -> AudioStream:
	var streams_v: Variant = audio.get("_streams")
	if streams_v is Dictionary and (streams_v as Dictionary).has(key):
		return (streams_v as Dictionary)[key] as AudioStream
	return null


func _get_last_3d_player(audio: Node) -> AudioStreamPlayer3D:
	var pool_v: Variant = audio.get("_pool_3d")
	if not (pool_v is Array) or (pool_v as Array).is_empty():
		return null
	var pool: Array = pool_v as Array
	var cur: int = int(audio.get("_cursor_3d"))
	var idx: int = (cur - 1 + pool.size()) % pool.size()
	return pool[idx] as AudioStreamPlayer3D


func _last_3d_player_has_stream(audio: Node, expected: AudioStream) -> bool:
	if expected == null:
		return false
	var p: AudioStreamPlayer3D = _get_last_3d_player(audio)
	return is_instance_valid(p) and p.stream == expected


func _pool_3d_contains_stream(audio: Node, expected: AudioStream) -> bool:
	if expected == null:
		return false
	var pool_v: Variant = audio.get("_pool_3d")
	if not (pool_v is Array):
		return false
	for p_v in (pool_v as Array):
		var p: AudioStreamPlayer3D = p_v as AudioStreamPlayer3D
		if is_instance_valid(p) and p.stream == expected:
			return true
	return false


func _get_last_2d_player(audio: Node) -> AudioStreamPlayer:
	var pool_v: Variant = audio.get("_pool_2d")
	if not (pool_v is Array) or (pool_v as Array).is_empty():
		return null
	var pool: Array = pool_v as Array
	var cur: int = int(audio.get("_cursor_2d"))
	var idx: int = (cur - 1 + pool.size()) % pool.size()
	return pool[idx] as AudioStreamPlayer


func _last_2d_player_has_stream(audio: Node, expected: AudioStream) -> bool:
	if expected == null:
		return false
	var p: AudioStreamPlayer = _get_last_2d_player(audio)
	return is_instance_valid(p) and p.stream == expected


func _install_isolated_hq_audio_pck(dlc: Node, cs: Node) -> Dictionary:
	DirAccess.make_dir_recursive_absolute(QA_DLC_ROOT)
	var marker_src: String = QA_DLC_ROOT + "/qa_wave9_marker_src.json"
	if not _write_text_file(marker_src, "{\"qa_wave9_audio_hq_mount\": true}\n"):
		return {"ok": false}

	var pck_path: String = QA_DLC_ROOT + "/" + GameConstants.DLC_PACK_AUDIO_HQ + ".pck"
	var packer: PCKPacker = PCKPacker.new()
	if packer.pck_start(pck_path) != OK:
		return {"ok": false}
	if packer.add_file("res://assets/packs/pack_audio_hq/qa_wave9_marker.json", marker_src) != OK:
		return {"ok": false}
	if packer.flush(true) != OK:
		return {"ok": false}
	if FileAccess.file_exists(marker_src):
		DirAccess.remove_absolute(marker_src)

	var pck_bytes: PackedByteArray = _read_file_bytes(pck_path)
	if pck_bytes.size() < 32:
		return {"ok": false}
	var hc: HashingContext = HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	hc.update(pck_bytes)
	var sha_hex: String = hc.finish().hex_encode()
	var eng_ver: String = str(dlc.call("get_current_engine_version"))

	var state_dict: Dictionary = {
		"state_version": 1,
		"installed": {
			GameConstants.DLC_PACK_AUDIO_HQ: {
				"version": "1.0.0",
				"engine_version": eng_ver,
				"size_bytes": pck_bytes.size(),
				"sha256": sha_hex,
				"category": "audio",
				"replace_files": false,
				"required_for_chapters": [],
				"optional_for_chapters": [],
				"installed_at": "2026-12-17T00:00:00Z",
			}
		}
	}
	if not _write_text_file(QA_DLC_ROOT + "/dlc_state.json", JSON.stringify(state_dict, "\t")):
		return {"ok": false}

	if "enable_hq_audio" in cs:
		cs.set("enable_hq_audio", true)
	dlc.call("set_dlc_root_override", QA_DLC_ROOT)

	var mock_manifest: Dictionary = {
		"manifest_version": 1,
		"updated_at": "2026-12-17T00:00:00Z",
		"engine_version": eng_ver,
		"min_app_version": "3.5.0",
		"release_tag": "dlc-v3.7.0",
		"packs": [
			{
				"id": GameConstants.DLC_PACK_AUDIO_HQ,
				"title_vi": "Gói Âm Thanh Chiến Trường HQ & Lồng Tiếng Bộ Đàm Việt",
				"description_vi": "QA Gate 9 isolated pack_audio_hq mount fixture.",
				"category": "audio",
				"version": "1.0.0",
				"engine_version": eng_ver,
				"size_bytes": pck_bytes.size(),
				"sha256": sha_hex,
				"download_url": "https://github.com/Nguyen-Thong-Dev/chientruongtaynam77/releases/download/dlc-v3.7.0/pack_audio_hq.pck",
				"replace_files": false,
				"required_for_chapters": [],
				"coming_soon": false,
			}
		],
	}
	dlc.call("register_mock_manifest_for_test", mock_manifest)
	return {"ok": true, "size_bytes": pck_bytes.size(), "sha256": sha_hex}


func _remove_dir_recursive(dir_path: String) -> void:
	if not DirAccess.dir_exists_absolute(dir_path):
		return
	var d: DirAccess = DirAccess.open(dir_path)
	if d == null:
		return
	d.list_dir_begin()
	var fname: String = d.get_next()
	while not fname.is_empty():
		if fname != "." and fname != "..":
			var child_path: String = dir_path.rstrip("/\\") + "/" + fname
			if d.current_is_dir():
				_remove_dir_recursive(child_path)
			else:
				DirAccess.remove_absolute(child_path)
		fname = d.get_next()
	d.list_dir_end()
	DirAccess.remove_absolute(dir_path)


func _read_text_file(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var txt: String = f.get_as_text()
	f.close()
	return txt


func _write_text_file(path: String, text: String) -> bool:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.close()
	return true


func _read_file_bytes(path: String) -> PackedByteArray:
	if not FileAccess.file_exists(path):
		return PackedByteArray()
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return PackedByteArray()
	var data: PackedByteArray = f.get_buffer(f.get_length())
	f.close()
	return data


func _write_file_bytes(path: String, data: PackedByteArray) -> bool:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(data)
	f.close()
	return true
