extends SceneTree

# Official QA Gate 12 Master Suite -- V3.10.2 AAA Real-Recording Audio Overhaul,
# 6-Bus Player-Priority Mix, Fused Single-Shot Acoustics, HDR (-15 dB), Indoor/Outdoor & Far Layers.
# Runs cleanly in BOTH Headless (--headless --audio-driver Dummy) and Live Vulkan modes.
# Strictly isolates DLC writes to user://dlc_qa_wave12/, backs up/restores save & checkpoint paths,
# verifies 0 TTS voiceovers, 0 orphan leaks, < 350 Live Vulkan Draw Calls, and always quits cleanly.

const SAVE_PATH: String = "user://cttn77_campaign_save.json"
const QA_CHECKPOINT_PATH: String = "user://cttn77_qa_wave12_checkpoint.json"
const QA_DLC_ROOT: String = "user://dlc_qa_wave12"
const WATCHDOG_TIMEOUT_SEC: float = 120.0

const V310_NEW_AUDIO_KEYS: Array[String] = [
	"sfx_tail_rifle_indoor",
	"sfx_tail_heavy_indoor",
	"sfx_tail_pistol_indoor",
	"sfx_tail_launcher_indoor",
	"sfx_akm_shot_far",
	"sfx_rpd_shot_far",
	"sfx_k54_shot_far",
	"sfx_dshk_shot_far",
]

var _passed: int = 0
var _failed: int = 0
var _finished: bool = false


func _init() -> void:
	create_timer(WATCHDOG_TIMEOUT_SEC, true, false, true).timeout.connect(_on_watchdog_timeout)
	call_deferred("_run")


func _on_watchdog_timeout() -> void:
	if _finished:
		return
	_finished = true
	paused = false
	printerr("[TIMEOUT] test_wave12_v310_aaa_audio exceeded %.0fs watchdog!" % WATCHDOG_TIMEOUT_SEC)
	quit(124)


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
	print("=== QA GATE 12: V3.10.2 AAA REAL-RECORDING AUDIO, 6-BUS PLAYER-PRIORITY MIX, FUSED SHOTS, HDR (-15 dB) & ACOUSTICS (headless=%s) ===" % str(is_headless))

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
		print("=== QA GATE 12 SUMMARY: PASSED=%d FAILED=%d ===" % [_passed, _failed])
		quit(1)
		return

	# Backup persistent user save, checkpoint override, audio prefs & DLC root
	var had_orig_save: bool = FileAccess.file_exists(SAVE_PATH)
	var orig_save_bytes: PackedByteArray = _read_file_bytes(SAVE_PATH) if had_orig_save else PackedByteArray()
	var orig_master_vol: float = float(cs.get("master_volume")) if "master_volume" in cs else 0.85
	var orig_sfx_vol: float = float(cs.get("sfx_volume")) if "sfx_volume" in cs else 0.90
	var orig_music_vol: float = float(cs.get("music_volume")) if "music_volume" in cs else 0.65
	var orig_hq_audio: bool = bool(cs.get("enable_hq_audio")) if "enable_hq_audio" in cs else true
	var orig_mouse_mode: Input.MouseMode = Input.mouse_mode
	var orig_auto_refresh: bool = bool(dlc.get("_auto_refresh_enabled")) if "_auto_refresh_enabled" in dlc else true

	if cs.has_method("set_checkpoint_path_override"):
		cs.call("set_checkpoint_path_override", QA_CHECKPOINT_PATH)
	if cs.has_method("clear_active_checkpoint"):
		cs.call("clear_active_checkpoint", true)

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

	await _wait_frames(3)
	var orphan_baseline: int = Node.get_orphan_node_ids().size()
	var main_node: Node = null

	# ==========================================================================
	# SUITE 1 (TN-3A0 / v3.10.2) -- CONTRACTS, 6-BUS ARCHITECTURE, 109 REAL BASE WAVS & LEDGER
	# ==========================================================================
	print("[1/5] Suite 1 (TN-3A0 / v3.10.2): Audio Contracts, 6-Bus Player-Priority Mix, 109 Base WAVs & CC0 Ledger...")

	_assert(
		GameConstants.AUDIO_HQ_PACK_FORMAT_VERSION == 2
		and GameConstants.AUDIO_HQ_PACK_MIN_FORMAT_VERSION == 2
		and absf(GameConstants.AUDIO_HDR_DUCK_MAX_DB - (-15.0)) < 0.001
		and absf(GameConstants.AUDIO_HDR_ATTACK_SEC - 0.015) < 0.0001
		and absf(GameConstants.AUDIO_HDR_RELEASE_SEC - 0.34) < 0.001
		and absf(GameConstants.AUDIO_WEAPON_FAR_START_M - 28.0) < 0.001
		and absf(GameConstants.AUDIO_WEAPON_FAR_FULL_M - 75.0) < 0.001
		and absf(GameConstants.AUDIO_INDOOR_TAIL_GAIN_DB - 1.5) < 0.001
		and GameConstants.AUDIO_BUS_MASTER == &"Master"
		and GameConstants.AUDIO_BUS_WEAPONS == &"Weapons"
		and GameConstants.AUDIO_BUS_AI_WEAPONS == &"AIWeapons"
		and GameConstants.AUDIO_BUS_SFX == &"SFX"
		and GameConstants.AUDIO_BUS_AMBIENCE == &"Ambience"
		and GameConstants.AUDIO_BUS_MUSIC == &"Music"
		and absf(GameConstants.AUDIO_WEAPONS_BUS_GAIN_DB - 4.0) < 0.001
		and absf(GameConstants.AUDIO_AI_WEAPONS_BUS_GAIN_DB - (-6.0)) < 0.001
		and absf(GameConstants.AUDIO_AMBIENCE_BUS_GAIN_DB - (-12.0)) < 0.001
		and absf(GameConstants.AUDIO_MUSIC_BUS_GAIN_DB - (-6.0)) < 0.001
		and absf(GameConstants.AUDIO_AMBIENCE_HPF_HZ - 85.0) < 0.001
		and absf(GameConstants.AUDIO_MUSIC_HPF_HZ - 80.0) < 0.001
		and absf(GameConstants.AUDIO_RADIO_PTT_CARRIER_SEC - 0.12) < 0.001
		and absf(GameConstants.AUDIO_RADIO_PTT_STATIC_DB - (-24.0)) < 0.001,
		"GameConstants v3.10.2 frozen audio, 6-bus, HDR (-15 dB), HPF & PTT constants match exact contract values"
	)

	_assert(
		GameConstants.AUDIO_PLAYER_MECH_DELAY_SEC > 0.0
		and GameConstants.AUDIO_PLAYER_MECH_DELAY_SEC <= 0.010
		and GameConstants.AUDIO_PLAYER_MECH_OFFSET_DB <= -16.0
		and GameConstants.AUDIO_PLAYER_TAIL_DELAY_SEC > 0.0
		and GameConstants.AUDIO_PLAYER_TAIL_DELAY_SEC <= 0.020
		and GameConstants.AUDIO_PLAYER_TAIL_OUTDOOR_OFFSET_DB <= -14.0
		and GameConstants.AUDIO_PLAYER_TAIL_INDOOR_OFFSET_DB <= -11.0
		and GameConstants.AUDIO_AI_SHOT_UNIT_SIZE_M > 0.0
		and GameConstants.AUDIO_AI_SHOT_UNIT_SIZE_M <= 7.0
		and GameConstants.AUDIO_AI_SHOT_MAX_DB <= -3.0
		and GameConstants.AUDIO_SQUAD_NEAR_TRIM_DB <= -2.5,
		"GameConstants v3.10.2 Haas fusion & AI/Squad priority constants within strict MilSim budgets (mech=%.3fs/%.1fdB, tail=%.3fs/%.1fdB_out/%.1fdB_in, ai=%.1fm/%.1fdB, squad=%.1fdB)" % [
			GameConstants.AUDIO_PLAYER_MECH_DELAY_SEC,
			GameConstants.AUDIO_PLAYER_MECH_OFFSET_DB,
			GameConstants.AUDIO_PLAYER_TAIL_DELAY_SEC,
			GameConstants.AUDIO_PLAYER_TAIL_OUTDOOR_OFFSET_DB,
			GameConstants.AUDIO_PLAYER_TAIL_INDOOR_OFFSET_DB,
			GameConstants.AUDIO_AI_SHOT_UNIT_SIZE_M,
			GameConstants.AUDIO_AI_SHOT_MAX_DB,
			GameConstants.AUDIO_SQUAD_NEAR_TRIM_DB,
		]
	)

	# v3.10.2 6-Bus Player-Priority AAA Architecture, Master Limiter, Ambience/Music HPF & +10/+16 dB Headroom
	var bus_names: PackedStringArray = audio.call("get_audio_bus_names") as PackedStringArray
	var has_all_6_buses: bool = (
		bus_names.has("Master")
		and bus_names.has("Weapons")
		and bus_names.has("AIWeapons")
		and bus_names.has("SFX")
		and bus_names.has("Ambience")
		and bus_names.has("Music")
	)
	_assert(has_all_6_buses, "AudioManager initialized 6-bus mix architecture: %s" % ", ".join(bus_names))
	_assert(bool(audio.call("has_master_limiter")), "Master bus has active AudioEffectLimiter (anti-iPhone SmartAmp crush)")

	var amb_bus_idx: int = AudioServer.get_bus_index(GameConstants.AUDIO_BUS_AMBIENCE)
	var mus_bus_idx: int = AudioServer.get_bus_index(GameConstants.AUDIO_BUS_MUSIC)
	var amb_hpf_hz: float = _find_bus_hpf_cutoff(amb_bus_idx)
	var mus_hpf_hz: float = _find_bus_hpf_cutoff(mus_bus_idx)
	_assert(
		absf(amb_hpf_hz - GameConstants.AUDIO_AMBIENCE_HPF_HZ) < 1.0
		and absf(mus_hpf_hz - GameConstants.AUDIO_MUSIC_HPF_HZ) < 1.0,
		"Ambience (%.0f Hz) & Music (%.0f Hz) buses enforce AudioEffectHighPassFilter sub-bass cut" % [amb_hpf_hz, mus_hpf_hz]
	)

	var weapons_bus_db: float = float(audio.call("get_bus_gain_db", GameConstants.AUDIO_BUS_WEAPONS))
	var ai_weapons_bus_db: float = float(audio.call("get_bus_gain_db", GameConstants.AUDIO_BUS_AI_WEAPONS))
	var ambience_bus_db: float = float(audio.call("get_bus_gain_db", GameConstants.AUDIO_BUS_AMBIENCE))
	var music_bus_db: float = float(audio.call("get_bus_gain_db", GameConstants.AUDIO_BUS_MUSIC))
	_assert(
		(weapons_bus_db - ai_weapons_bus_db) >= 9.99
		and (weapons_bus_db - ambience_bus_db) >= 15.99
		and (weapons_bus_db - music_bus_db) >= 9.99,
		"Weapons bus (+%.1f dB) exceeds AIWeapons (%.1f dB) by >= 10 dB, Ambience (%.1f dB) by >= 16 dB & Music (%.1f dB) by >= 10 dB" % [
			weapons_bus_db,
			ai_weapons_bus_db,
			ambience_bus_db,
			music_bus_db,
		]
	)

	var asset_map_v: Variant = audio.get("AUDIO_ASSET_MAP")
	var asset_map_sz: int = (asset_map_v as Dictionary).size() if asset_map_v is Dictionary else 0
	var base_loaded: int = int(audio.call("get_loaded_stream_count"))
	_assert(asset_map_sz == 109, "AudioManager.AUDIO_ASSET_MAP has exactly 109 keys (got %d)" % asset_map_sz)
	_assert(base_loaded == 109, "AudioManager loaded all 109 Base real-recording WAVs cleanly (got %d)" % base_loaded)
	_assert(not bool(audio.call("is_hq_audio_loaded")), "AudioManager boots cleanly in Base mode when pack_audio_hq uninstalled")

	# QA-V310-03: Native Base WAV LOOP_FORWARD on looping ambience & menu music stems
	var base_streams_v: Variant = audio.get("_streams")
	var base_amb_wav: AudioStreamWAV = (base_streams_v as Dictionary).get("amb_jungle_border", null) as AudioStreamWAV if base_streams_v is Dictionary else null
	var base_mus_wav: AudioStreamWAV = (base_streams_v as Dictionary).get("mus_stealth_loop", null) as AudioStreamWAV if base_streams_v is Dictionary else null
	_assert(
		base_amb_wav != null
		and base_amb_wav.loop_mode == AudioStreamWAV.LOOP_FORWARD
		and base_mus_wav != null
		and base_mus_wav.loop_mode == AudioStreamWAV.LOOP_FORWARD,
		"QA-V310-03: Base WAV loops (amb_jungle_border & mus_stealth_loop) use native AudioStreamWAV.LOOP_FORWARD"
	)

	var missing_v310: Array[String] = []
	for k in V310_NEW_AUDIO_KEYS:
		if not bool(audio.call("has_stream", k)):
			missing_v310.append(k)
	_assert(
		missing_v310.is_empty(),
		"All 8 new v3.10.0 indoor-tail & far-shot keys loaded in AudioManager (missing=%s)" % ", ".join(missing_v310)
	)

	var wav_stats: Dictionary = _scan_base_wav_budget()
	var wav_count: int = int(wav_stats.get("count", 0))
	var wav_total_mb: float = float(wav_stats.get("bytes", 0)) / (1024.0 * 1024.0)
	_assert(
		wav_count == 109 and wav_total_mb > 1.0 and wav_total_mb < 14.0,
		"Base IPA assets/audio/*.wav budget valid (count=%d, size=%.2f MiB < 14.0 MiB)" % [wav_count, wav_total_mb]
	)

	var lic_text: String = _read_text_file("res://docs/studio/AUDIO_LICENSES.md")
	var cc0_rows: int = 0
	for line in lic_text.split("\n"):
		if line.begins_with("| `") and line.contains("CC0"):
			cc0_rows += 1
	_assert(
		not lic_text.is_empty() and cc0_rows >= 50,
		"docs/studio/AUDIO_LICENSES.md verified with >= 50 CC0 recording entries (got %d)" % cc0_rows
	)

	# ==========================================================================
	# SUITE 2 (TN-3A1 / v3.10.2) -- PACK_AUDIO_HQ V2.0.2 ZERO-TTS, MULTI-TAKE, LOOPS & TOKEN GUARD
	# ==========================================================================
	print("[2/5] Suite 2 (TN-3A1 / v3.10.2): pack_audio_hq v2.0.2 Zero-TTS, 245 WAVs + 10 OGGs, Multi-Take & QA-V310-01...")

	var pack_meta: Dictionary = _read_json_dict("res://assets/packs/pack_audio_hq/pack_meta.json")
	var hq_manifest: Dictionary = _read_json_dict("res://assets/packs/pack_audio_hq/audio_hq_manifest.json")
	var vo_dir_abs: String = ProjectSettings.globalize_path("res://assets/packs/pack_audio_hq/vo")

	_assert(
		str(pack_meta.get("id", "")) == "pack_audio_hq" and str(pack_meta.get("version", "")) == "2.0.2",
		"pack_audio_hq/pack_meta.json locked to v2.0.2 (id='%s', ver='%s')" % [
			str(pack_meta.get("id", "")),
			str(pack_meta.get("version", "")),
		]
	)
	_assert(
		int(hq_manifest.get("format_version", 0)) == 2
		and str(hq_manifest.get("pack_version", "")) == "2.0.2"
		and int(hq_manifest.get("sample_rate_hz", 0)) == 44100
		and not bool(hq_manifest.get("tts_vo_enabled", true))
		and str(hq_manifest.get("source_type", "")) == "real_recordings_mastered",
		"audio_hq_manifest.json v2.0.2 schema exact (fmt=%d, ver='%s', sr=%d, tts=%s, src='%s')" % [
			int(hq_manifest.get("format_version", 0)),
			str(hq_manifest.get("pack_version", "")),
			int(hq_manifest.get("sample_rate_hz", 0)),
			str(hq_manifest.get("tts_vo_enabled", true)),
			str(hq_manifest.get("source_type", "")),
		]
	)
	_assert(
		not DirAccess.dir_exists_absolute(vo_dir_abs),
		"Zero-TTS Gate: assets/packs/pack_audio_hq/vo/ directory does NOT exist"
	)

	var hq_disk_counts: Dictionary = _scan_pack_audio_hq_files("res://assets/packs/pack_audio_hq")
	var hq_disk_wavs: int = int(hq_disk_counts.get("wav", 0))
	var hq_disk_oggs: int = int(hq_disk_counts.get("ogg", 0))
	_assert(
		hq_disk_wavs == 245 and hq_disk_oggs == 10,
		"pack_audio_hq v2.0.2 disk asset count exact (WAVs=%d/245, OGGs=%d/10)" % [hq_disk_wavs, hq_disk_oggs]
	)

	var pck_res: Dictionary = _install_isolated_hq_audio_pck(dlc, cs)
	_assert(bool(pck_res.get("ok", false)), "Built & mounted isolated pack_audio_hq.pck in %s" % QA_DLC_ROOT)
	_assert(bool(dlc.call("is_hq_audio_active")), "DLCManager.is_hq_audio_active() == true")

	var dlc_amb_route: String = str(dlc.call("resolve_audio_path", "res://assets/audio/amb_jungle_border.wav"))
	var dlc_sfx_route: String = str(dlc.call("resolve_audio_path", "res://assets/audio/sfx_akm_shot.wav"))
	_assert(
		dlc_amb_route == "res://assets/packs/pack_audio_hq/ambience/amb_jungle_border.ogg"
		and dlc_sfx_route == "res://assets/packs/pack_audio_hq/sfx/sfx_akm_shot.wav",
		"DLCManager.resolve_audio_path resolves v2.0.2 ambience/*.ogg & sfx/*.wav subfolders cleanly"
	)

	audio.call("reload_audio_streams")
	await _wait_frames(2)

	var hq_loaded: bool = bool(audio.call("is_hq_audio_loaded"))
	var hq_ver: String = str(audio.call("get_audio_pack_version"))
	var tts_enabled: bool = bool(audio.call("is_tts_vo_enabled"))
	var hq_stream_cnt: int = int(audio.call("get_hq_stream_count"))
	var hq_var_cnt: int = int(audio.get("_hq_variant_streams_loaded"))

	_assert(hq_loaded, "AudioManager.is_hq_audio_loaded() == true after mounting pack_audio_hq v2.0.2")
	_assert(hq_ver == "2.0.2", "AudioManager.get_audio_pack_version() == '2.0.2' (got '%s')" % hq_ver)
	_assert(not tts_enabled, "AudioManager.is_tts_vo_enabled() == false")
	_assert(hq_stream_cnt >= 109, "AudioManager loaded >= 109 HQ override streams (got %d)" % hq_stream_cnt)
	_assert(hq_var_cnt >= 140, "AudioManager loaded >= 140 HQ 44.1 kHz multi-take variant streams (got %d)" % hq_var_cnt)

	var var_pools_v: Variant = audio.get("_variant_streams")
	var akm_pool_sz: int = 0
	var casing_pool_sz: int = 0
	if var_pools_v is Dictionary:
		var vp_d: Dictionary = var_pools_v as Dictionary
		if vp_d.has("sfx_akm_shot") and vp_d["sfx_akm_shot"] is Array:
			akm_pool_sz = (vp_d["sfx_akm_shot"] as Array).size()
		if vp_d.has("sfx_shell_casing") and vp_d["sfx_shell_casing"] is Array:
			casing_pool_sz = (vp_d["sfx_shell_casing"] as Array).size()
	_assert(akm_pool_sz >= 6, "sfx_akm_shot HQ multi-take variant pool >= 6 (got %d)" % akm_pool_sz)
	_assert(casing_pool_sz >= 4, "sfx_shell_casing HQ multi-take variant pool >= 4 (got %d)" % casing_pool_sz)

	var streams_v: Variant = audio.get("_streams")
	var amb_s: AudioStream = (streams_v as Dictionary).get("amb_jungle_border", null) as AudioStream if streams_v is Dictionary else null
	var mus_s: AudioStream = (streams_v as Dictionary).get("mus_combat_loop", null) as AudioStream if streams_v is Dictionary else null
	var amb_ogg: AudioStreamOggVorbis = amb_s as AudioStreamOggVorbis
	var mus_ogg: AudioStreamOggVorbis = mus_s as AudioStreamOggVorbis
	_assert(
		amb_ogg != null and amb_ogg.loop and amb_ogg.get_length() >= 30.0,
		"amb_jungle_border is looping AudioStreamOggVorbis >= 30s (loop=%s, len=%.1fs)" % [
			str(amb_ogg.loop if amb_ogg != null else false),
			amb_ogg.get_length() if amb_ogg != null else 0.0,
		]
	)
	_assert(
		mus_ogg != null and mus_ogg.loop and mus_ogg.get_length() >= 30.0,
		"mus_combat_loop is looping AudioStreamOggVorbis >= 30s (loop=%s, len=%.1fs)" % [
			str(mus_ogg.loop if mus_ogg != null else false),
			mus_ogg.get_length() if mus_ogg != null else 0.0,
		]
	)

	# QA-V310-01: Crisp 0.12s -24 dB PRC-25 Radio Carrier + Overlapping Generation Token Guard
	var rvo_p: AudioStreamPlayer = audio.get("_radio_vo_player") as AudioStreamPlayer
	var rs_p: AudioStreamPlayer = audio.get("_radio_static_player") as AudioStreamPlayer
	var tok_before: int = int(audio.call("get_radio_carrier_token"))
	var radio_ok_1: bool = bool(audio.call("play_radio_vo", "obj_ch00_01", "HUNG-30"))
	var tok_after_1: int = int(audio.call("get_radio_carrier_token"))
	_assert(
		radio_ok_1
		and tok_after_1 == tok_before + 1
		and bool(audio.get("_radio_static_active"))
		and is_instance_valid(rs_p)
		and rs_p.playing
		and (not is_instance_valid(rvo_p) or not rvo_p.playing),
		"play_radio_vo('obj_ch00_01', 'HUNG-30') triggers crisp PRC-25 carrier with 0 robotic TTS (tok=%d)" % tok_after_1
	)
	# Deterministic sub-frame simulation stepping (immune to Vulkan frame-time spikes):
	# 1) Advance 0.07s (cue 1 rem=0.05s) -> fire 2nd radio call (cue 2 rem=0.12s, tok increments)
	audio.call("_process_delayed_cues", 0.07)
	var radio_ok_2: bool = bool(audio.call("play_radio_vo", "obj_ch00_02", "NAM-32"))
	var tok_after_2: int = int(audio.call("get_radio_carrier_token"))
	# 2) Advance 0.07s (cue 1 expires at 0.14s > 0.12s and MUST be ignored; cue 2 rem=0.05s stays active)
	audio.call("_process_delayed_cues", 0.07)
	var carrier_alive_after_stale_cue: bool = bool(audio.get("_radio_static_active")) and is_instance_valid(rs_p) and rs_p.playing
	# 3) Advance 0.07s (cue 2 expires at 0.14s > 0.12s -> carrier closes cleanly)
	audio.call("_process_delayed_cues", 0.07)
	var carrier_closed_cleanly: bool = not bool(audio.get("_radio_static_active"))
	_assert(
		radio_ok_2 and tok_after_2 == tok_after_1 + 1 and carrier_alive_after_stale_cue and carrier_closed_cleanly,
		"QA-V310-01: Overlapping radio token guard ignores stale 1st close cue & completes 2nd cleanly (tok=%d->%d, kept=%s, closed=%s)" % [
			tok_after_1,
			tok_after_2,
			str(carrier_alive_after_stale_cue),
			str(carrier_closed_cleanly),
		]
	)
	var chatter_ok: bool = bool(audio.call("play_battle_chatter", "enemy_spotted", "HUNG-30", Vector3.ZERO))
	_assert(not chatter_ok, "play_battle_chatter returns false cleanly in v2.0.2 Zero-TTS mode (0 errors)")

	# ==========================================================================
	# SUITE 3 (TN-3A2 / v3.10.2) -- PURE MILSIM MIX, FUSED SHOTS, AI/SQUAD PRIORITY & HDR -15 dB
	# ==========================================================================
	print("[3/5] Suite 3 (TN-3A2 / v3.10.2): Zero-Battle-Music, Player Fusion, AI/Squad Separation & -15 dB HDR Mix...")

	var mus_stealth_p: AudioStreamPlayer = audio.get("_mus_stealth_player") as AudioStreamPlayer
	var mus_combat_p: AudioStreamPlayer = audio.get("_mus_combat_player") as AudioStreamPlayer
	var insects_p: AudioStreamPlayer = audio.get("_amb_insects_player") as AudioStreamPlayer

	audio.call("stop_all_gameplay_audio")
	audio.call("start_chapter_ambience", "menu")
	await _wait_frames(2)
	_assert(
		bool(audio.get("_music_active"))
		and not bool(audio.call("is_battle_music_silenced"))
		and float(audio.get("_chapter_insects_gain_db")) <= -79.0
		and (not is_instance_valid(insects_p) or not insects_p.playing),
		"v3.10.2 Menu audio: warm menu music active & piercing cicadas muted on 'menu'"
	)

	audio.call("start_chapter_ambience", "ch00_thao_truong")
	await _wait_frames(2)
	_assert(
		bool(audio.call("is_battle_music_silenced"))
		and is_instance_valid(mus_stealth_p) and not mus_stealth_p.playing and mus_stealth_p.volume_db <= -79.0
		and is_instance_valid(mus_combat_p) and not mus_combat_p.playing and mus_combat_p.volume_db <= -79.0
		and float(audio.get("_chapter_insects_gain_db")) <= -79.0
		and (not is_instance_valid(insects_p) or not insects_p.playing)
		and absf(float(audio.get("_chapter_amb_pitch")) - 1.0) < 0.001,
		"v3.10.2 ch00 Pure MilSim: battle music silenced, cicadas muted & natural 1.00x wind pitch"
	)

	audio.call("start_chapter_ambience", "ch01_xa_mat_1977")
	await _wait_frames(2)
	_assert(
		bool(audio.call("is_battle_music_silenced"))
		and is_instance_valid(mus_stealth_p) and not mus_stealth_p.playing
		and is_instance_valid(mus_combat_p) and not mus_combat_p.playing,
		"v3.10.2 ch01 Pure MilSim: battle music strictly silenced in active combat chapter"
	)

	# AI & Squad Priority Separation Telemetry + Squadmate Zero-HDR Impulse Check
	audio.call("stop_all_gameplay_audio")
	audio.call("start_chapter_ambience", "ch00_thao_truong")
	await _wait_frames(2)
	var hdr_baseline: float = float(audio.call("get_hdr_duck_db"))
	_assert(absf(hdr_baseline) < 0.05, "HDR ducking starts at 0.0 dB baseline (got %.2f dB)" % hdr_baseline)

	var lpos_s3: Vector3 = audio.call("_get_listener_pos") as Vector3
	audio.call("play_weapon_shot", "rpd", lpos_s3 + Vector3(6.0, 0.0, 0.0), false, true)
	var l_squad: Dictionary = audio.call("get_last_weapon_fire_layers") as Dictionary
	await _wait_frames(2)
	var hdr_after_squad: float = float(audio.call("get_hdr_duck_db"))
	_assert(
		str(l_squad.get("shot_bus", "")) == "AIWeapons"
		and float(l_squad.get("unit_size", 99.0)) <= 8.0
		and float(l_squad.get("max_db", 99.0)) <= -5.0
		and bool(l_squad.get("is_ally", false))
		and absf(hdr_after_squad) < 0.001,
		"Squadmate RPD shot routes to AIWeapons with ally trim & 0.0 dB HDR duck (bus='%s', unit=%.1fm, max=%.1fdB, ally=%s, hdr=%.2fdB)" % [
			str(l_squad.get("shot_bus", "")),
			float(l_squad.get("unit_size", 99.0)),
			float(l_squad.get("max_db", 99.0)),
			str(l_squad.get("is_ally", false)),
			hdr_after_squad,
		]
	)

	audio.call("play_weapon_shot", "akm", lpos_s3 + Vector3(8.0, 0.0, 0.0), false, false)
	var l_enemy: Dictionary = audio.call("get_last_weapon_fire_layers") as Dictionary
	_assert(
		str(l_enemy.get("shot_bus", "")) == "AIWeapons"
		and float(l_enemy.get("unit_size", 99.0)) <= 7.0
		and float(l_enemy.get("max_db", 99.0)) <= -3.0
		and not bool(l_enemy.get("is_ally", true)),
		"Enemy AKM shot routes to AIWeapons with tight 3D falloff & cap (bus='%s', unit=%.1fm, max=%.1fdB, ally=%s)" % [
			str(l_enemy.get("shot_bus", "")),
			float(l_enemy.get("unit_size", 99.0)),
			float(l_enemy.get("max_db", 99.0)),
			str(l_enemy.get("is_ally", true)),
		]
	)

	# SquadAIController.gd source guard: all squad play_weapon_shot calls pass is_ally = true (4th arg)
	var squad_src: String = _read_text_file("res://gameplay/SquadAIController.gd")
	_assert(
		squad_src.contains("play_weapon_shot\", fire_wid, muzzle, false, true)")
		and squad_src.contains("play_weapon_shot\", GameConstants.WEAPON_B41, launch_origin, false, true)"),
		"SquadAIController.gd passes is_ally=true (4th arg) on both primary & B41 play_weapon_shot calls"
	)

	# Reset HDR baseline cleanly, then verify Player Outdoor Single-Shot Fusion & -15.0 dB HDR Mix
	audio.call("stop_all_gameplay_audio")
	audio.call("start_chapter_ambience", "ch00_thao_truong")
	await _wait_frames(2)

	audio.call("play_weapon_shot", "akm", lpos_s3, true)
	var l_player_out: Dictionary = audio.call("get_last_weapon_fire_layers") as Dictionary
	_assert(
		str(l_player_out.get("shot_bus", "")) == "Weapons"
		and float(l_player_out.get("mech_delay_sec", 99.0)) > 0.0
		and float(l_player_out.get("mech_delay_sec", 99.0)) <= 0.010
		and float(l_player_out.get("mech_offset_db", 0.0)) <= -16.0
		and float(l_player_out.get("tail_delay_sec", 99.0)) > 0.0
		and float(l_player_out.get("tail_delay_sec", 99.0)) <= 0.020
		and float(l_player_out.get("tail_offset_db", 0.0)) <= -14.0,
		"Player outdoor AKM shot Haas-fused on Weapons bus (bus='%s', mech=%.3fs/%.1fdB, tail=%.3fs/%.1fdB)" % [
			str(l_player_out.get("shot_bus", "")),
			float(l_player_out.get("mech_delay_sec", 99.0)),
			float(l_player_out.get("mech_offset_db", 0.0)),
			float(l_player_out.get("tail_delay_sec", 99.0)),
			float(l_player_out.get("tail_offset_db", 0.0)),
		]
	)

	audio.call("play_explosion", lpos_s3 + Vector3(0.0, 0.0, -3.5), 1.6, GameConstants.DamageType.EXPLOSIVE)
	await _wait_frames(3)
	var hdr_peak: float = float(audio.call("get_hdr_duck_db"))
	_assert(
		hdr_peak <= -14.5 and hdr_peak >= GameConstants.AUDIO_HDR_DUCK_MAX_DB - 0.01,
		"Player gunfire + close blast drive v3.10.2 HDR duck to -15.0 dB floor (got %.2f dB)" % hdr_peak
	)

	paused = true
	var hdr_pause_before: float = float(audio.call("get_hdr_duck_db"))
	await _wait_sim_seconds(0.14)
	var hdr_pause_after: float = float(audio.call("get_hdr_duck_db"))
	_assert(
		absf(hdr_pause_after - hdr_pause_before) < 0.0001,
		"HDR ducking envelope strictly freezes while SceneTree.paused == true (before=%.3f, after=%.3f)" % [hdr_pause_before, hdr_pause_after]
	)

	paused = false
	await _wait_sim_seconds(0.75)
	var hdr_recovered: float = float(audio.call("get_hdr_duck_db"))
	_assert(
		hdr_recovered > hdr_pause_after + 6.0 and hdr_recovered > -0.5,
		"HDR ducking smoothly releases back to 0.0 dB after unpause (recovered=%.2f dB)" % hdr_recovered
	)

	# ==========================================================================
	# SUITE 4 (TN-3A3) -- INDOOR VS OUTDOOR & CLOSE/MID/FAR DISTANCE ACOUSTICS
	# ==========================================================================
	print("[4/5] Suite 4 (TN-3A3): Indoor vs Outdoor Acoustics on ch00 & Close/Mid/Far Distance Layers...")

	var main_packed: PackedScene = load("res://scenes/Main.tscn") as PackedScene
	_assert(main_packed != null, "Loaded res://scenes/Main.tscn for live acoustic test")
	if main_packed != null:
		main_node = main_packed.instantiate()
		root.add_child(main_node)
		await _wait_frames(3)

	var battle: Node = null
	if is_instance_valid(main_node) and main_node.has_method("start_chapter_direct"):
		battle = main_node.call("start_chapter_direct", GameConstants.SANDBOX_CHAPTER_ID) as Node
		await _wait_frames(5)
	_assert(is_instance_valid(battle), "Launched live ch00_thao_truong BattleLevel")

	var lb: Node = battle.call("get_level_builder") as Node if is_instance_valid(battle) and battle.has_method("get_level_builder") else null
	var bound_lb: Node = audio.get("_level_builder") as Node
	_assert(is_instance_valid(lb) and bound_lb == lb, "AudioManager bound to live BattleLevel LevelBuilder for indoor acoustics")

	var bunker_in_pos: Vector3 = Vector3.ZERO
	var stilt_in_pos: Vector3 = Vector3.ZERO
	var found_bunker: bool = false
	var found_stilt: bool = false
	if is_instance_valid(lb) and lb.has_method("get_enterable_structures"):
		var structs: Array = lb.call("get_enterable_structures") as Array
		for s_v in structs:
			if not (s_v is Dictionary):
				continue
			var sd: Dictionary = s_v as Dictionary
			var sid: String = str(sd.get("id", ""))
			var snode: Node3D = sd.get("node", null) as Node3D
			if not is_instance_valid(snode):
				continue
			if sid == "ch00_bunker_aframe_01":
				bunker_in_pos = snode.to_global(Vector3(0.0, 1.1, 0.0))
				found_bunker = true
			elif sid == "ch00_stilt_enter_01":
				stilt_in_pos = snode.to_global(Vector3(0.0, 2.2, 0.0))
				found_stilt = true

	_assert(found_bunker and found_stilt, "Located ch00_bunker_aframe_01 & ch00_stilt_enter_01 enterable structures")

	if found_bunker and found_stilt:
		_assert(bool(audio.call("is_position_indoor", bunker_in_pos)), "is_position_indoor == true inside ch00_bunker_aframe_01")
		_assert(bool(audio.call("is_position_indoor", stilt_in_pos)), "is_position_indoor == true on elevated floor of ch00_stilt_enter_01")

		# Test all 4 indoor reflection tail families + v3.10.2 indoor single-shot fusion telemetry
		audio.call("play_weapon_shot", "akm", bunker_in_pos, true)
		var l_akm_in: Dictionary = audio.call("get_last_weapon_fire_layers") as Dictionary
		_assert(
			bool(audio.call("get_last_shot_indoor"))
			and str(l_akm_in.get("tail", "")) == "sfx_tail_rifle_indoor"
			and str(l_akm_in.get("shot_bus", "")) == "Weapons"
			and float(l_akm_in.get("mech_delay_sec", 99.0)) <= 0.010
			and float(l_akm_in.get("mech_offset_db", 0.0)) <= -16.0
			and float(l_akm_in.get("tail_delay_sec", 99.0)) <= 0.020
			and float(l_akm_in.get("tail_offset_db", 0.0)) <= -11.0,
			"Indoor AKM shot inside bunker fuses on Weapons bus -> sfx_tail_rifle_indoor (bus='%s', tail='%s', tail_db=%.1f)" % [
				str(l_akm_in.get("shot_bus", "")),
				str(l_akm_in.get("tail", "")),
				float(l_akm_in.get("tail_offset_db", 0.0)),
			]
		)

		audio.call("play_weapon_shot", "k54", stilt_in_pos, true)
		var l_k54_in: Dictionary = audio.call("get_last_weapon_fire_layers") as Dictionary
		_assert(
			bool(audio.call("get_last_shot_indoor")) and str(l_k54_in.get("tail", "")) == "sfx_tail_pistol_indoor",
			"Indoor K54 shot inside stilt house routes to sfx_tail_pistol_indoor (tail='%s')" % str(l_k54_in.get("tail", ""))
		)

		audio.call("play_weapon_shot", "rpd", bunker_in_pos, true)
		var l_rpd_in: Dictionary = audio.call("get_last_weapon_fire_layers") as Dictionary
		_assert(
			str(l_rpd_in.get("tail", "")) == "sfx_tail_heavy_indoor",
			"Indoor RPD shot routes to sfx_tail_heavy_indoor (tail='%s')" % str(l_rpd_in.get("tail", ""))
		)

		audio.call("play_weapon_shot", "m79", bunker_in_pos, true)
		var l_m79_in: Dictionary = audio.call("get_last_weapon_fire_layers") as Dictionary
		_assert(
			str(l_m79_in.get("tail", "")) == "sfx_tail_launcher_indoor",
			"Indoor M79 shot routes to sfx_tail_launcher_indoor (tail='%s')" % str(l_m79_in.get("tail", ""))
		)

	# Outdoor acoustic test
	var outdoor_pos: Vector3 = Vector3(0.0, 1.5, 25.0)
	_assert(not bool(audio.call("is_position_indoor", outdoor_pos)), "is_position_indoor == false at open outdoor range point")
	audio.call("play_weapon_shot", "akm", outdoor_pos, true)
	var l_akm_out: Dictionary = audio.call("get_last_weapon_fire_layers") as Dictionary
	_assert(
		not bool(audio.call("get_last_shot_indoor"))
		and str(l_akm_out.get("tail", "")) == "sfx_tail_rifle_jungle"
		and str(l_akm_out.get("shot_bus", "")) == "Weapons"
		and float(l_akm_out.get("tail_offset_db", 0.0)) <= -14.0,
		"Outdoor AKM shot fuses on Weapons bus -> sfx_tail_rifle_jungle (indoor=%s, tail='%s', tail_db=%.1f)" % [
			str(audio.call("get_last_shot_indoor")),
			str(l_akm_out.get("tail", "")),
			float(l_akm_out.get("tail_offset_db", 0.0)),
		]
	)

	# Close (5m), Mid (45m) & Far (90m) distance-layered acoustics across AKM, RPD, K54, DShK
	var live_lpos: Vector3 = audio.call("_get_listener_pos") as Vector3
	var pos_close: Vector3 = live_lpos + Vector3(5.0, 0.0, 0.0)
	var pos_mid: Vector3 = live_lpos + Vector3(45.0, 0.0, 0.0)
	var pos_far: Vector3 = live_lpos + Vector3(90.0, 0.0, 0.0)

	var dist_weapons: Array[Array] = [
		["akm", "sfx_akm_shot", "sfx_akm_shot_far", "sfx_akm_mech"],
		["rpd", "sfx_rpd_shot", "sfx_rpd_shot_far", "sfx_rpd_mech"],
		["k54", "sfx_k54_shot", "sfx_k54_shot_far", "sfx_k54_mech"],
		["dshk", "sfx_dshk_shot", "sfx_dshk_shot_far", "sfx_dshk_mech"],
	]
	var close_ok: int = 0
	var mid_ok: int = 0
	var far_ok: int = 0
	for dw in dist_weapons:
		var wid: String = str(dw[0])
		var exp_shot: String = str(dw[1])
		var exp_far: String = str(dw[2])
		var exp_mech: String = str(dw[3])

		audio.call("play_weapon_shot", wid, pos_close, false)
		var lc: Dictionary = audio.call("get_last_weapon_fire_layers") as Dictionary
		if str(audio.call("get_last_shot_distance_band")) == "close" and str(lc.get("shot", "")) == exp_shot and str(lc.get("mech", "")) == exp_mech:
			close_ok += 1

		audio.call("play_weapon_shot", wid, pos_mid, false)
		var lm: Dictionary = audio.call("get_last_weapon_fire_layers") as Dictionary
		if str(audio.call("get_last_shot_distance_band")) == "mid" and str(lm.get("shot", "")) == exp_shot and str(lm.get("mech", "")) == exp_mech:
			mid_ok += 1

		audio.call("play_weapon_shot", wid, pos_far, false)
		var lf: Dictionary = audio.call("get_last_weapon_fire_layers") as Dictionary
		if str(audio.call("get_last_shot_distance_band")) == "far" and str(lf.get("shot", "")) == exp_far and str(lf.get("mech", "")).is_empty():
			far_ok += 1

	_assert(close_ok == 4, "Close (5m) non-player fire routes 'close' band with mechanical bolt for all 4 weapons (%d/4)" % close_ok)
	_assert(mid_ok == 4, "Mid (45m) non-player fire routes 'mid' crossfade band for all 4 weapons (%d/4)" % mid_ok)
	_assert(far_ok == 4, "Far (90m) non-player fire routes 'far' crack stream & strips mech bolt for all 4 weapons (%d/4)" % far_ok)

	if not is_headless:
		await _wait_frames(4)
		var dc_live: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		_assert(
			dc_live > 0 and dc_live < 350,
			"[ch00_thao_truong v3.10.2] Live Vulkan Draw Calls = %d (< 350 budget)" % dc_live
		)

	# ==========================================================================
	# SUITE 5 -- LIVE TOGGLE, CLEAN TEARDOWN & ZERO ORPHAN LEAK GATE
	# ==========================================================================
	print("[5/5] Suite 5: Live HQ Audio Toggle, Clean Teardown & Zero Orphan Leak Gate...")

	cs.set("enable_hq_audio", false)
	eb.emit_signal("dlc_audio_hq_toggled", false)
	await _wait_frames(2)
	_assert(
		not bool(audio.call("is_hq_audio_loaded"))
		and int(audio.call("get_hq_stream_count")) == 0
		and int(audio.call("get_loaded_stream_count")) == 109,
		"Live toggle HQ Audio OFF reverts cleanly to 109 Base real-recording WAVs"
	)

	cs.set("enable_hq_audio", true)
	eb.emit_signal("dlc_audio_hq_toggled", true)
	await _wait_frames(2)
	_assert(
		bool(audio.call("is_hq_audio_loaded"))
		and int(audio.call("get_hq_stream_count")) >= 109,
		"Live toggle HQ Audio ON restores pack_audio_hq v2.0.2 cleanly"
	)

	if is_instance_valid(main_node) and main_node.has_method("return_to_menu"):
		main_node.call("return_to_menu")
		await _wait_frames(4)
		_assert(main_node.call("get_active_battle") == null, "Main.return_to_menu() tore down BattleLevel cleanly")
		_assert(
			not bool(audio.call("is_position_indoor", bunker_in_pos)),
			"AudioManager cleared LevelBuilder reference on BattleLevel teardown (is_position_indoor == false)"
		)

	await _finish_and_quit(
		cs,
		dlc,
		audio,
		main_node,
		had_orig_save,
		orig_save_bytes,
		orig_master_vol,
		orig_sfx_vol,
		orig_music_vol,
		orig_hq_audio,
		orig_mouse_mode,
		orig_auto_refresh,
		orphan_baseline
	)


func _finish_and_quit(
	cs: Node,
	dlc: Node,
	audio: Node,
	main_node: Node,
	had_orig_save: bool,
	orig_save_bytes: PackedByteArray,
	orig_master_vol: float,
	orig_sfx_vol: float,
	orig_music_vol: float,
	orig_hq_audio: bool,
	orig_mouse_mode: Input.MouseMode,
	orig_auto_refresh: bool,
	orphan_baseline: int
) -> void:
	paused = false

	if is_instance_valid(main_node):
		if main_node.get_parent() != null:
			main_node.get_parent().remove_child(main_node)
		main_node.queue_free()

	if is_instance_valid(audio) and audio.has_method("stop_all_gameplay_audio"):
		audio.call("stop_all_gameplay_audio")

	if is_instance_valid(dlc):
		if dlc.has_method("set_auto_refresh_enabled"):
			dlc.call("set_auto_refresh_enabled", false)
		if dlc.has_method("set_dlc_root_override"):
			dlc.call("set_dlc_root_override", GameConstants.DLC_DEFAULT_ROOT_DIR)
		if dlc.has_method("set_auto_refresh_enabled"):
			dlc.call("set_auto_refresh_enabled", orig_auto_refresh)
	_remove_dir_recursive(QA_DLC_ROOT)

	if is_instance_valid(cs):
		if cs.has_method("clear_active_checkpoint"):
			cs.call("clear_active_checkpoint", true)
		if cs.has_method("set_checkpoint_path_override"):
			cs.call("set_checkpoint_path_override", "")
		if "master_volume" in cs:
			cs.set("master_volume", orig_master_vol)
		if "sfx_volume" in cs:
			cs.set("sfx_volume", orig_sfx_vol)
		if "music_volume" in cs:
			cs.set("music_volume", orig_music_vol)
		if "enable_hq_audio" in cs:
			cs.set("enable_hq_audio", orig_hq_audio)

	if FileAccess.file_exists(QA_CHECKPOINT_PATH):
		DirAccess.remove_absolute(QA_CHECKPOINT_PATH)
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
	print("=== QA GATE 12 SUMMARY: PASSED=%d FAILED=%d ===" % [_passed, _failed])
	if _failed == 0:
		print("[PASS] QA GATE 12 (V3.10.2 AAA 6-BUS PLAYER-PRIORITY AUDIO & FUSED SINGLE-SHOT ACOUSTICS) PASSED!")
	else:
		printerr("[FAIL] QA GATE 12 FAILED WITH %d ERROR(S)!" % _failed)
	quit(0 if _failed == 0 else 1)


# ==============================================================================
# HELPERS
# ==============================================================================

func _find_bus_hpf_cutoff(bus_idx: int) -> float:
	if bus_idx < 0 or bus_idx >= AudioServer.get_bus_count():
		return -1.0
	for ei in range(AudioServer.get_bus_effect_count(bus_idx)):
		var eff: AudioEffect = AudioServer.get_bus_effect(bus_idx, ei)
		if eff is AudioEffectHighPassFilter:
			return float((eff as AudioEffectHighPassFilter).cutoff_hz)
	return -1.0


func _scan_base_wav_budget() -> Dictionary:
	var count: int = 0
	var total_bytes: int = 0
	var d: DirAccess = DirAccess.open("res://assets/audio")
	if d == null:
		return {"count": 0, "bytes": 0}
	d.list_dir_begin()
	var fn: String = d.get_next()
	while not fn.is_empty():
		if not d.current_is_dir() and fn.to_lower().ends_with(".wav"):
			var f: FileAccess = FileAccess.open("res://assets/audio/" + fn, FileAccess.READ)
			if f != null:
				count += 1
				total_bytes += int(f.get_length())
				f.close()
		fn = d.get_next()
	d.list_dir_end()
	return {"count": count, "bytes": total_bytes}


func _scan_pack_audio_hq_files(dir_path: String) -> Dictionary:
	var counts: Dictionary = {"wav": 0, "ogg": 0}
	var d: DirAccess = DirAccess.open(dir_path)
	if d == null:
		return counts
	d.list_dir_begin()
	var fn: String = d.get_next()
	while not fn.is_empty():
		if fn != "." and fn != "..":
			var child: String = dir_path.rstrip("/\\") + "/" + fn
			if d.current_is_dir():
				var sub: Dictionary = _scan_pack_audio_hq_files(child)
				counts["wav"] = int(counts["wav"]) + int(sub.get("wav", 0))
				counts["ogg"] = int(counts["ogg"]) + int(sub.get("ogg", 0))
			else:
				var low: String = fn.to_lower()
				if low.ends_with(".wav"):
					counts["wav"] = int(counts["wav"]) + 1
				elif low.ends_with(".ogg"):
					counts["ogg"] = int(counts["ogg"]) + 1
		fn = d.get_next()
	d.list_dir_end()
	return counts


func _install_isolated_hq_audio_pck(dlc: Node, cs: Node) -> Dictionary:
	DirAccess.make_dir_recursive_absolute(QA_DLC_ROOT)
	var marker_src: String = QA_DLC_ROOT + "/qa_wave12_marker_src.json"
	if not _write_text_file(marker_src, "{\"qa_wave12_audio_hq_v2\": true}\n"):
		return {"ok": false}

	var pck_path: String = QA_DLC_ROOT + "/" + GameConstants.DLC_PACK_AUDIO_HQ + ".pck"
	var packer: PCKPacker = PCKPacker.new()
	if packer.pck_start(pck_path) != OK:
		return {"ok": false}
	if packer.add_file("res://assets/packs/pack_audio_hq/qa_wave12_marker.json", marker_src) != OK:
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
				"version": "2.0.2",
				"engine_version": eng_ver,
				"size_bytes": pck_bytes.size(),
				"sha256": sha_hex,
				"category": "audio",
				"replace_files": false,
				"required_for_chapters": [],
				"optional_for_chapters": [],
				"installed_at": "2026-12-18T00:00:00Z",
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
		"updated_at": "2026-12-18T00:00:00Z",
		"engine_version": eng_ver,
		"min_app_version": "3.5.0",
		"release_tag": "dlc-v3.10.2",
		"packs": [
			{
				"id": GameConstants.DLC_PACK_AUDIO_HQ,
				"title_vi": "Gói Âm Thanh Chiến Trường AAA (Bản Thu Thật 44.1 kHz)",
				"description_vi": "QA Gate 12 isolated pack_audio_hq v2.0.2 mount fixture.",
				"category": "audio",
				"version": "2.0.2",
				"engine_version": eng_ver,
				"size_bytes": pck_bytes.size(),
				"sha256": sha_hex,
				"download_url": "https://github.com/Nguyen-Thong-Dev/chientruongtaynam77/releases/download/dlc-v3.10.2/pack_audio_hq.pck",
				"replace_files": false,
				"required_for_chapters": [],
				"coming_soon": false,
			}
		],
	}
	dlc.call("register_mock_manifest_for_test", mock_manifest)
	return {"ok": true, "size_bytes": pck_bytes.size(), "sha256": sha_hex}


func _read_json_dict(path: String) -> Dictionary:
	var txt: String = _read_text_file(path)
	if txt.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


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
