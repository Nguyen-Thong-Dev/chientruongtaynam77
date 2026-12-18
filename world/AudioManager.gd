extends Node

# Full v3.10.2 AAA 6-Bus Player-Priority Dynamic Acoustic Engine (Autoload: AudioManager)
# 6-Bus Limiter/HPF Mixing (Master/Weapons/AIWeapons/SFX/Ambience/Music) + Pure MilSim Zero-Battle-Music
# + Fused Single-Shot Haas Layering + Zero-allocation pooled 3D/2D voices + HDR Dynamic Mixing (-15 dB)
# + Indoor/Outdoor reflections + Close/Mid/Far distance-layered weapon acoustics + 9-material surface ballistics
# + quiet atmospheric jungle/weather/distant-war soundscapes + crisp zero-TTS PRC-25 radio PTT
# + instant pack_audio_hq.pck hot-reload + suppression/tinnitus ducking for 60 FPS iOS Metal.

const POOL_3D_SIZE: int = 36
const POOL_2D_SIZE: int = 14
const DEFAULT_UNIT_SIZE_3D: float = 14.0
const DEFAULT_MAX_DISTANCE_3D: float = 140.0
const SILENT_DB: float = -80.0
const DISTANT_WAR_BED_TRIM_DB: float = -4.5
const MAX_DELAYED_CUES: int = 48
const MAX_VO_CACHE_SIZE: int = 24
const HQ_PACK_PREFIX: String = "res://assets/packs/pack_audio_hq/"

const LOOPING_STREAM_KEYS: PackedStringArray = [
	"amb_jungle_border",
	"amb_jungle_insects",
	"amb_weather_rain_heavy",
	"amb_weather_rain_light",
	"amb_distant_war",
	"mus_stealth_loop",
	"mus_combat_loop",
	"amb_heartbeat_loop",
	"amb_tinnitus_loop",
	"sfx_breath_heavy",
	"sfx_radio_static",
]

const SURFACE_ROCK_ID: int = 7
const SURFACE_FOLIAGE_ID: int = 8

# All 109 Base IPA WAV assets (101 legacy + 8 v3.10.0 indoor reflections & far weapon cracks)
const AUDIO_ASSET_MAP: Dictionary = {
	# Legacy 35 Base WAV keys (exact contracts preserved)
	"amb_jungle_border": "res://assets/audio/amb_jungle_border.wav",
	"mus_stealth_loop": "res://assets/audio/mus_stealth_loop.wav",
	"mus_combat_loop": "res://assets/audio/mus_combat_loop.wav",
	"sfx_akm_shot": "res://assets/audio/sfx_akm_shot.wav",
	"sfx_rpd_shot": "res://assets/audio/sfx_rpd_shot.wav",
	"sfx_b41_launch": "res://assets/audio/sfx_b41_launch.wav",
	"sfx_m79_shot": "res://assets/audio/sfx_m79_shot.wav",
	"sfx_k54_shot": "res://assets/audio/sfx_k54_shot.wav",
	"sfx_tank_cannon": "res://assets/audio/sfx_tank_cannon.wav",
	"sfx_explosion_heavy": "res://assets/audio/sfx_explosion_heavy.wav",
	"sfx_explosion_frag": "res://assets/audio/sfx_explosion_frag.wav",
	"sfx_mortar_whistle": "res://assets/audio/sfx_mortar_whistle.wav",
	"sfx_reload": "res://assets/audio/sfx_reload.wav",
	"sfx_reload_m79": "res://assets/audio/sfx_reload_m79.wav",
	"sfx_reload_b41": "res://assets/audio/sfx_reload_b41.wav",
	"sfx_hitmarker": "res://assets/audio/sfx_hitmarker.wav",
	"sfx_hitmarker_kill": "res://assets/audio/sfx_hitmarker_kill.wav",
	"sfx_hitmarker_headshot": "res://assets/audio/sfx_hitmarker_headshot.wav",
	"sfx_bullet_whiz": "res://assets/audio/sfx_bullet_whiz.wav",
	"sfx_footstep": "res://assets/audio/sfx_footstep.wav",
	"sfx_radio_beep": "res://assets/audio/sfx_radio_beep.wav",
	"sfx_ui_click": "res://assets/audio/sfx_ui_click.wav",
	"sfx_revive_done": "res://assets/audio/sfx_revive_done.wav",
	"sfx_impact_wood": "res://assets/audio/sfx_impact_wood.wav",
	"sfx_impact_rock": "res://assets/audio/sfx_impact_rock.wav",
	"sfx_impact_dirt": "res://assets/audio/sfx_impact_dirt.wav",
	"sfx_impact_metal": "res://assets/audio/sfx_impact_metal.wav",
	"sfx_impact_foliage": "res://assets/audio/sfx_impact_foliage.wav",
	"sfx_impact_water": "res://assets/audio/sfx_impact_water.wav",
	"sfx_foliage_rustle": "res://assets/audio/sfx_foliage_rustle.wav",
	"sfx_shell_casing": "res://assets/audio/sfx_shell_casing.wav",
	"sfx_fire_selector": "res://assets/audio/sfx_fire_selector.wav",
	"sfx_bandage": "res://assets/audio/sfx_bandage.wav",
	"sfx_grenade_pin": "res://assets/audio/sfx_grenade_pin.wav",
	"sfx_ping": "res://assets/audio/sfx_ping.wav",
	# v3.7.0 Weapons: Heavy MG, Mechanical Bolt Layers & Outdoor Distance Echo Tails
	"sfx_dshk_shot": "res://assets/audio/sfx_dshk_shot.wav",
	"sfx_akm_mech": "res://assets/audio/sfx_akm_mech.wav",
	"sfx_rpd_mech": "res://assets/audio/sfx_rpd_mech.wav",
	"sfx_k54_mech": "res://assets/audio/sfx_k54_mech.wav",
	"sfx_m79_mech": "res://assets/audio/sfx_m79_mech.wav",
	"sfx_b41_mech": "res://assets/audio/sfx_b41_mech.wav",
	"sfx_dshk_mech": "res://assets/audio/sfx_dshk_mech.wav",
	"sfx_tail_rifle_jungle": "res://assets/audio/sfx_tail_rifle_jungle.wav",
	"sfx_tail_rifle_urban": "res://assets/audio/sfx_tail_rifle_urban.wav",
	"sfx_tail_heavy_valley": "res://assets/audio/sfx_tail_heavy_valley.wav",
	"sfx_tail_pistol": "res://assets/audio/sfx_tail_pistol.wav",
	"sfx_tail_launcher": "res://assets/audio/sfx_tail_launcher.wav",
	# v3.7.0 Ballistics, Impacts, Shell Casings & Explosions/Debris
	"sfx_bullet_whiz_crack": "res://assets/audio/sfx_bullet_whiz_crack.wav",
	"sfx_impact_brick": "res://assets/audio/sfx_impact_brick.wav",
	"sfx_impact_sandbag": "res://assets/audio/sfx_impact_sandbag.wav",
	"sfx_impact_flesh": "res://assets/audio/sfx_impact_flesh.wav",
	"sfx_shell_casing_dirt": "res://assets/audio/sfx_shell_casing_dirt.wav",
	"sfx_shell_casing_water": "res://assets/audio/sfx_shell_casing_water.wav",
	"sfx_explosion_artillery": "res://assets/audio/sfx_explosion_artillery.wav",
	"sfx_debris_fall_dirt": "res://assets/audio/sfx_debris_fall_dirt.wav",
	"sfx_debris_fall_wood_brick": "res://assets/audio/sfx_debris_fall_wood_brick.wav",
	"sfx_shrapnel_whiz": "res://assets/audio/sfx_shrapnel_whiz.wav",
	# v3.7.0 Multi-Surface Footsteps, Movement & Tactical Gear Foley
	"sfx_footstep_wood": "res://assets/audio/sfx_footstep_wood.wav",
	"sfx_footstep_stone": "res://assets/audio/sfx_footstep_stone.wav",
	"sfx_footstep_water": "res://assets/audio/sfx_footstep_water.wav",
	"sfx_footstep_metal": "res://assets/audio/sfx_footstep_metal.wav",
	"sfx_footstep_foliage": "res://assets/audio/sfx_footstep_foliage.wav",
	"sfx_land_impact": "res://assets/audio/sfx_land_impact.wav",
	"sfx_prone_crawl": "res://assets/audio/sfx_prone_crawl.wav",
	"sfx_gear_rattle_step": "res://assets/audio/sfx_gear_rattle_step.wav",
	"sfx_gear_rattle_sprint": "res://assets/audio/sfx_gear_rattle_sprint.wav",
	"sfx_gear_stance_change": "res://assets/audio/sfx_gear_stance_change.wav",
	"sfx_gear_vault": "res://assets/audio/sfx_gear_vault.wav",
	# v3.7.0 Weapon Handling & Distinct Reloads
	"sfx_weapon_equip_rifle": "res://assets/audio/sfx_weapon_equip_rifle.wav",
	"sfx_weapon_equip_heavy": "res://assets/audio/sfx_weapon_equip_heavy.wav",
	"sfx_weapon_equip_pistol": "res://assets/audio/sfx_weapon_equip_pistol.wav",
	"sfx_weapon_ads_in": "res://assets/audio/sfx_weapon_ads_in.wav",
	"sfx_weapon_ads_out": "res://assets/audio/sfx_weapon_ads_out.wav",
	"sfx_weapon_dry_fire": "res://assets/audio/sfx_weapon_dry_fire.wav",
	"sfx_bipod_deploy": "res://assets/audio/sfx_bipod_deploy.wav",
	"sfx_grenade_throw": "res://assets/audio/sfx_grenade_throw.wav",
	"sfx_reload_rpd": "res://assets/audio/sfx_reload_rpd.wav",
	"sfx_reload_k54": "res://assets/audio/sfx_reload_k54.wav",
	# v3.7.0 Exertion, Injury & Survival Feedback
	"sfx_breath_heavy": "res://assets/audio/sfx_breath_heavy.wav",
	"sfx_breath_exhale": "res://assets/audio/sfx_breath_exhale.wav",
	"sfx_player_hurt_light": "res://assets/audio/sfx_player_hurt_light.wav",
	"sfx_player_hurt_heavy": "res://assets/audio/sfx_player_hurt_heavy.wav",
	"sfx_player_downed_gasp": "res://assets/audio/sfx_player_downed_gasp.wav",
	# v3.7.0 Layered Jungle, Weather & Horizon War Soundscape
	"amb_jungle_insects": "res://assets/audio/amb_jungle_insects.wav",
	"sfx_bird_call_01": "res://assets/audio/sfx_bird_call_01.wav",
	"sfx_bird_call_02": "res://assets/audio/sfx_bird_call_02.wav",
	"sfx_bamboo_creak": "res://assets/audio/sfx_bamboo_creak.wav",
	"amb_weather_rain_heavy": "res://assets/audio/amb_weather_rain_heavy.wav",
	"amb_weather_rain_light": "res://assets/audio/amb_weather_rain_light.wav",
	"sfx_thunder_close": "res://assets/audio/sfx_thunder_close.wav",
	"sfx_thunder_distant": "res://assets/audio/sfx_thunder_distant.wav",
	"amb_distant_war": "res://assets/audio/amb_distant_war.wav",
	"sfx_distant_artillery": "res://assets/audio/sfx_distant_artillery.wav",
	"sfx_distant_mg_burst": "res://assets/audio/sfx_distant_mg_burst.wav",
	"sfx_distant_rifle_skirmish": "res://assets/audio/sfx_distant_rifle_skirmish.wav",
	# v3.7.0 PRC-25 Radio, 4-Tier Hitmarker & Health/Tinnitus Loops
	"sfx_radio_open": "res://assets/audio/sfx_radio_open.wav",
	"sfx_radio_close": "res://assets/audio/sfx_radio_close.wav",
	"sfx_radio_static": "res://assets/audio/sfx_radio_static.wav",
	"sfx_hitmarker_armor": "res://assets/audio/sfx_hitmarker_armor.wav",
	"amb_heartbeat_loop": "res://assets/audio/amb_heartbeat_loop.wav",
	"amb_tinnitus_loop": "res://assets/audio/amb_tinnitus_loop.wav",
	# v3.10.0 Indoor Architecture Reflection Tails (4) & Far Distance Weapon Cracks (4)
	"sfx_tail_rifle_indoor": "res://assets/audio/sfx_tail_rifle_indoor.wav",
	"sfx_tail_heavy_indoor": "res://assets/audio/sfx_tail_heavy_indoor.wav",
	"sfx_tail_pistol_indoor": "res://assets/audio/sfx_tail_pistol_indoor.wav",
	"sfx_tail_launcher_indoor": "res://assets/audio/sfx_tail_launcher_indoor.wav",
	"sfx_akm_shot_far": "res://assets/audio/sfx_akm_shot_far.wav",
	"sfx_rpd_shot_far": "res://assets/audio/sfx_rpd_shot_far.wav",
	"sfx_k54_shot_far": "res://assets/audio/sfx_k54_shot_far.wav",
	"sfx_dshk_shot_far": "res://assets/audio/sfx_dshk_shot_far.wav",
}

# Stream registries & HQ DLC state
var _streams: Dictionary = {} # key: String -> AudioStream
var _variant_streams: Dictionary = {} # key: String -> Array[AudioStream] (primary + HQ variants)
var _variant_cursors: Dictionary = {} # key: String -> int
var _hq_manifest: Dictionary = {} # parsed audio_hq_manifest.json
var _vo_stream_cache: Dictionary = {} # res_path: String -> AudioStream (bounded LRU)
var _vo_cache_order: Array[String] = [] # oldest at index 0
var _chatter_cursors: Dictionary = {} # "cat:callsign" -> int

var _hq_audio_active: bool = false
var _hq_stream_count: int = 0
var _hq_variant_streams_loaded: int = 0
var _last_pick_used_hq_variant: bool = false
var _last_reload_frame: int = -1
var _last_reload_hq_active: bool = false

# Pooled spatial & stereo voices
var _pool_3d: Array[AudioStreamPlayer3D] = []
var _pool_2d: Array[AudioStreamPlayer] = []
var _cursor_3d: int = 0
var _cursor_2d: int = 0

# Dedicated looping & managed tracks
var _amb_player: AudioStreamPlayer = null
var _amb_insects_player: AudioStreamPlayer = null
var _amb_rain_player: AudioStreamPlayer = null
var _amb_distant_war_player: AudioStreamPlayer = null
var _mus_stealth_player: AudioStreamPlayer = null
var _mus_combat_player: AudioStreamPlayer = null
var _heartbeat_player: AudioStreamPlayer = null
var _tinnitus_player: AudioStreamPlayer = null
var _breath_player: AudioStreamPlayer = null
var _radio_vo_player: AudioStreamPlayer = null
var _radio_static_player: AudioStreamPlayer = null
var _chatter_3d_player: AudioStreamPlayer3D = null

# Chapter ambience & environmental scheduler profile
var _ambience_active: bool = false
var _music_active: bool = false
var _cinematic_music_active: bool = false
var _cinematic_music_level: float = 0.0
var _cinematic_music_fade_rate: float = 1.0
var _current_chapter_id: String = ""
var _chapter_amb_pitch: float = 1.0
var _chapter_amb_gain_db: float = -8.0
var _chapter_insects_gain_db: float = SILENT_DB
var _chapter_rain_key: String = ""
var _chapter_rain_gain_db: float = SILENT_DB
var _chapter_distant_war_gain_db: float = SILENT_DB
var _chapter_wildlife_enabled: bool = false
var _chapter_wildlife_interval: Vector2 = Vector2(10.0, 20.0)
var _chapter_thunder_enabled: bool = false
var _chapter_thunder_interval: Vector2 = Vector2(16.0, 28.0)
var _chapter_thunder_close_chance: float = 0.35
var _chapter_distant_war_events_enabled: bool = false
var _chapter_distant_war_interval: Vector2 = Vector2(12.0, 22.0)
var _chapter_distant_war_heavy_weight: float = 0.35

var _wildlife_timer: float = 8.0
var _wildlife_scared_timer: float = 0.0
var _thunder_timer: float = 14.0
var _distant_war_timer: float = 12.0

# Adaptive combat music, BF6 suppression, heartbeat, breath & tinnitus state
var _target_combat_intensity: float = 0.0
var _current_combat_intensity: float = 0.0
var _target_suppression: float = 0.0
var _current_suppression: float = 0.0

var _heartbeat_active: bool = false
var _target_heartbeat_level: float = 0.0
var _current_heartbeat_level: float = 0.0
var _heartbeat_pitch: float = 1.0

var _tinnitus_level: float = 0.0
var _tinnitus_decay_rate: float = 0.25

var _target_breath_level: float = 0.0
var _current_breath_level: float = 0.0
var _was_exhausted: bool = false
var _was_player_downed: bool = false

var _radio_vo_playing: bool = false
var _radio_static_active: bool = false
var _radio_static_gain_db: float = -24.0
var _radio_carrier_token: int = 0
var _radio_vo_callsign: String = ""
var _chatter_3d_callsign: String = ""

# v3.10.0 HDR Dynamic Mixing, Indoor/Outdoor & Close/Mid/Far Acoustic State
var _hdr_duck_db: float = 0.0
var _hdr_duck_target_db: float = 0.0
var _hdr_duck_hold_timer: float = 0.0
var _level_builder: Node = null
var _last_shot_indoor: bool = false
var _last_shot_distance_band: String = "close"

# Pause-aware lightweight delayed cue queue (zero SceneTreeTimer leaks)
var _delayed_cues: Array[Dictionary] = []
var _was_tree_paused: bool = false

# Volume settings synced from CampaignState
var _master_volume: float = 0.85
var _sfx_volume: float = 0.90
var _music_volume: float = 0.65

# Anti-stacking dedupe timestamps (milliseconds)
var _last_hitmarker_msec: int = -1000
var _last_hitmarker_tier: int = 0
var _last_impact_msec: int = -1000
var _last_whiz_msec: int = -1000
var _last_radio_msec: int = -1000
var _last_radio_text: String = ""
var _last_rustle_msec: int = -1000
var _last_casing_msec: int = -1000
var _last_bandage_msec: int = -1000
var _last_ping_msec: int = -1000
var _last_gear_msec: int = -1000
var _last_hurt_msec: int = -1000
var _last_chatter_msec: int = -10000
var _last_chatter_sig: String = ""
var _last_explosion_msec: int = -1000
var _last_explosion_pos: Vector3 = Vector3(99999.0, 99999.0, 99999.0)
var _last_ai_shot_msec: int = -1000

# QA Telemetry counters
var _weapon_shots_played: int = 0
var _last_weapon_layers_fired: Dictionary = {}
var _tinnitus_triggers: int = 0
var _radio_vo_played_count: int = 0
var _battle_chatter_played_count: int = 0
var _ui_click_played_count: int = 0
var _last_hitmarker_stream_key: String = ""
var _last_cinematic_sfx_key: String = ""
var _cinematic_sfx_played_count: int = 0

var _signals_connected: bool = false
var _is_shutting_down: bool = false
var _dummy_flushed: bool = false
var _cached_eb: Node = null
var _cached_state: Node = null
var _cached_dlc: Node = null


func _eb() -> Node:
	if not is_instance_valid(_cached_eb):
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_eb = tree.root.get_node_or_null("EventBus")
	return _cached_eb


func _state() -> Node:
	if not is_instance_valid(_cached_state):
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_state = tree.root.get_node_or_null("CampaignState")
	return _cached_state


func _dlc() -> Node:
	if not is_instance_valid(_cached_dlc):
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_dlc = tree.root.get_node_or_null("DLCManager")
	return _cached_dlc


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_audio_buses()
	_load_all_streams()
	_init_voice_pools()
	_init_music_and_ambience_players()
	apply_volume_settings()
	_connect_event_bus()


func _exit_tree() -> void:
	_shutdown_all_audio()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		_shutdown_all_audio()


func _shutdown_all_audio() -> void:
	_is_shutting_down = true
	_ambience_active = false
	_music_active = false
	_cinematic_music_active = false
	_cinematic_music_level = 0.0
	_cinematic_music_fade_rate = 1.0
	_last_cinematic_sfx_key = ""
	_target_combat_intensity = 0.0
	_current_combat_intensity = 0.0
	_target_suppression = 0.0
	_current_suppression = 0.0
	_heartbeat_active = false
	_target_heartbeat_level = 0.0
	_current_heartbeat_level = 0.0
	_tinnitus_level = 0.0
	_target_breath_level = 0.0
	_current_breath_level = 0.0
	_was_exhausted = false
	_was_player_downed = false
	_radio_vo_playing = false
	_radio_static_active = false
	_radio_static_gain_db = GameConstants.AUDIO_RADIO_PTT_STATIC_DB
	_radio_carrier_token += 1
	_radio_vo_callsign = ""
	_chatter_3d_callsign = ""
	_hdr_duck_db = 0.0
	_hdr_duck_target_db = 0.0
	_hdr_duck_hold_timer = 0.0
	_level_builder = null
	_last_shot_indoor = false
	_last_shot_distance_band = "close"
	_last_radio_msec = -1000
	_last_radio_text = ""
	_last_chatter_msec = -10000
	_last_chatter_sig = ""
	_last_ai_shot_msec = -1000
	_delayed_cues.clear()

	_disconnect_event_bus()

	# 1. Disconnect finished signals from all managed players first
	_disconnect_finished(_amb_player, _on_amb_finished)
	_disconnect_finished(_amb_insects_player, _on_amb_insects_finished)
	_disconnect_finished(_amb_rain_player, _on_amb_rain_finished)
	_disconnect_finished(_amb_distant_war_player, _on_amb_distant_war_finished)
	_disconnect_finished(_mus_stealth_player, _on_mus_stealth_finished)
	_disconnect_finished(_mus_combat_player, _on_mus_combat_finished)
	_disconnect_finished(_heartbeat_player, _on_heartbeat_finished)
	_disconnect_finished(_tinnitus_player, _on_tinnitus_finished)
	_disconnect_finished(_breath_player, _on_breath_finished)
	_disconnect_finished(_radio_vo_player, _on_radio_vo_finished)
	_disconnect_finished(_radio_static_player, _on_radio_static_finished)
	if is_instance_valid(_chatter_3d_player) and _chatter_3d_player.finished.is_connected(_on_chatter_3d_finished):
		_chatter_3d_player.finished.disconnect(_on_chatter_3d_finished)

	# 2. Stop, unpause, and release AudioStream references on all dedicated & pooled players
	var dedicated_2d: Array[AudioStreamPlayer] = [
		_amb_player,
		_amb_insects_player,
		_amb_rain_player,
		_amb_distant_war_player,
		_mus_stealth_player,
		_mus_combat_player,
		_heartbeat_player,
		_tinnitus_player,
		_breath_player,
		_radio_vo_player,
		_radio_static_player,
	]
	for lp in dedicated_2d:
		if is_instance_valid(lp):
			lp.stop()
			lp.stream_paused = false
			lp.volume_db = SILENT_DB
			lp.stream = null

	if is_instance_valid(_chatter_3d_player):
		_chatter_3d_player.stop()
		_chatter_3d_player.stream_paused = false
		_chatter_3d_player.volume_db = SILENT_DB
		_chatter_3d_player.stream = null

	for p3d in _pool_3d:
		if is_instance_valid(p3d):
			p3d.stop()
			p3d.stream_paused = false
			p3d.stream = null

	for p2d in _pool_2d:
		if is_instance_valid(p2d):
			p2d.stop()
			p2d.stream_paused = false
			p2d.stream = null

	# 3. Release cached WAV/OGG streams, variants, VO cache, and manifest dictionaries
	_streams.clear()
	_variant_streams.clear()
	_variant_cursors.clear()
	_vo_stream_cache.clear()
	_vo_cache_order.clear()
	_hq_manifest.clear()
	_chatter_cursors.clear()
	_hq_audio_active = false
	_hq_stream_count = 0
	_hq_variant_streams_loaded = 0
	_cached_eb = null
	_cached_state = null
	_cached_dlc = null

	# Under headless --audio-driver Dummy, allow mixer fade-out cycles to finish releasing
	# AudioStreamPlayback references before ObjectDB shutdown checks.
	if not _dummy_flushed and AudioServer.get_driver_name() == "Dummy":
		_dummy_flushed = true
		OS.delay_msec(80)


func _disconnect_finished(player: AudioStreamPlayer, cb: Callable) -> void:
	if is_instance_valid(player) and player.finished.is_connected(cb):
		player.finished.disconnect(cb)


# ==============================================================================
# ASSET LOADING, HQ DLC OVERRIDE & LIVE HOT-RELOAD
# ==============================================================================

func _resolve_dlc_audio(res_path: String) -> String:
	if res_path.is_empty() or not is_inside_tree():
		return res_path
	var dlc: Node = _dlc()
	if dlc != null and dlc.has_method("resolve_audio_path"):
		var resolved_v: Variant = dlc.call("resolve_audio_path", res_path)
		if resolved_v is String and not (resolved_v as String).is_empty():
			return resolved_v as String
	return res_path


func _is_dlc_hq_requested() -> bool:
	var dlc: Node = _dlc()
	if dlc != null and dlc.has_method("is_hq_audio_active"):
		return bool(dlc.call("is_hq_audio_active"))
	return false


func _load_audio_stream_from_path(path: String) -> AudioStream:
	if path.is_empty():
		return null
	if ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path)
		if res is AudioStream:
			return res as AudioStream
	if FileAccess.file_exists(path):
		var lower_p: String = path.to_lower()
		if lower_p.ends_with(".ogg"):
			var ogg_direct: AudioStreamOggVorbis = AudioStreamOggVorbis.load_from_file(path)
			if ogg_direct != null:
				return ogg_direct
		elif lower_p.ends_with(".wav"):
			var wav_direct: AudioStreamWAV = AudioStreamWAV.load_from_file(path)
			if wav_direct != null:
				return wav_direct
		var raw: PackedByteArray = FileAccess.get_file_as_bytes(path)
		if not raw.is_empty():
			if lower_p.ends_with(".ogg"):
				return AudioStreamOggVorbis.load_from_buffer(raw)
			if lower_p.ends_with(".wav"):
				return AudioStreamWAV.load_from_buffer(raw)
	return null


func _load_audio_stream(path: String) -> AudioStream:
	return _load_audio_stream_from_path(path)


func _configure_looping_stream(stream_res: AudioStream, enable_loop: bool = true) -> void:
	if stream_res == null:
		return
	if stream_res is AudioStreamOggVorbis:
		(stream_res as AudioStreamOggVorbis).loop = enable_loop
	elif stream_res is AudioStreamWAV:
		var wav: AudioStreamWAV = stream_res as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD if enable_loop else AudioStreamWAV.LOOP_DISABLED
		if enable_loop:
			wav.loop_begin = 0
			if wav.mix_rate > 0 and wav.get_length() > 0.0:
				wav.loop_end = int(round(wav.get_length() * float(wav.mix_rate)))


func _load_all_streams() -> void:
	_streams.clear()
	_variant_streams.clear()
	_variant_cursors.clear()
	_vo_stream_cache.clear()
	_vo_cache_order.clear()
	_hq_manifest.clear()
	_hq_stream_count = 0
	_hq_variant_streams_loaded = 0

	var dlc: Node = _dlc()
	var hq_requested: bool = _is_dlc_hq_requested()
	var sfx_overrides: Dictionary = {}
	var ambience_loops: Dictionary = {}
	if hq_requested:
		_load_hq_manifest()
		var sfx_ov_v: Variant = _hq_manifest.get("sfx_overrides", {})
		if sfx_ov_v is Dictionary:
			sfx_overrides = sfx_ov_v as Dictionary
		var amb_lp_v: Variant = _hq_manifest.get("ambience_loops", {})
		if amb_lp_v is Dictionary:
			ambience_loops = amb_lp_v as Dictionary

	var can_resolve_hq: bool = (dlc != null and dlc.has_method("resolve_hq_audio_path"))
	for key_var in AUDIO_ASSET_MAP.keys():
		var key: String = str(key_var)
		var base_path: String = str(AUDIO_ASSET_MAP[key])
		var resolved_path: String = ""
		var is_amb_loop: bool = false

		if hq_requested and can_resolve_hq:
			if ambience_loops.has(key):
				is_amb_loop = true
				var rel_amb: String = str(ambience_loops[key]).strip_edges()
				if not rel_amb.is_empty():
					resolved_path = str(dlc.call("resolve_hq_audio_path", rel_amb)).strip_edges()
			elif sfx_overrides.has(key):
				var rel_sfx: String = str(sfx_overrides[key]).strip_edges()
				if not rel_sfx.is_empty():
					resolved_path = str(dlc.call("resolve_hq_audio_path", rel_sfx)).strip_edges()

		if resolved_path.is_empty():
			resolved_path = _resolve_dlc_audio(base_path)

		var stream_res: AudioStream = _load_audio_stream(resolved_path)
		if stream_res == null and resolved_path != base_path:
			resolved_path = base_path
			stream_res = _load_audio_stream(base_path)
		if stream_res != null:
			if is_amb_loop or LOOPING_STREAM_KEYS.has(key):
				_configure_looping_stream(stream_res, true)
			_streams[key] = stream_res
			if resolved_path.begins_with(HQ_PACK_PREFIX):
				_hq_stream_count += 1

	if hq_requested and not _hq_manifest.is_empty():
		_load_hq_variants()

	_hq_audio_active = hq_requested and (_hq_stream_count > 0 or not _hq_manifest.is_empty())
	_last_reload_frame = Engine.get_process_frames()
	_last_reload_hq_active = hq_requested


func _load_hq_manifest() -> void:
	var dlc: Node = _dlc()
	if dlc == null or not dlc.has_method("get_audio_hq_manifest_path"):
		return
	var manifest_path: String = str(dlc.call("get_audio_hq_manifest_path")).strip_edges()
	if manifest_path.is_empty() or not FileAccess.file_exists(manifest_path):
		return
	var f: FileAccess = FileAccess.open(manifest_path, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		_hq_manifest = parsed as Dictionary


func _load_hq_variants() -> void:
	var dlc: Node = _dlc()
	if dlc == null or not dlc.has_method("resolve_hq_audio_path") or _hq_manifest.is_empty():
		return
	var variants_v: Variant = _hq_manifest.get("variants", {})
	if not (variants_v is Dictionary):
		return
	var variants_dict: Dictionary = variants_v as Dictionary
	for key_v in variants_dict.keys():
		var key: String = str(key_v)
		var rel_list_v: Variant = variants_dict[key_v]
		if not (rel_list_v is Array):
			continue
		var pool: Array[AudioStream] = []
		if _streams.has(key) and _streams[key] is AudioStream:
			pool.append(_streams[key] as AudioStream)
		for rel_item in (rel_list_v as Array):
			var rel_path: String = str(rel_item).strip_edges()
			if rel_path.is_empty():
				continue
			var resolved_v: String = str(dlc.call("resolve_hq_audio_path", rel_path)).strip_edges()
			var v_stream: AudioStream = _load_audio_stream(resolved_v)
			if v_stream != null:
				pool.append(v_stream)
				_hq_variant_streams_loaded += 1
		if pool.size() > 1:
			_variant_streams[key] = pool
			_variant_cursors[key] = 0


func _load_hq_manifest_and_variants() -> void:
	_load_hq_manifest()
	_load_hq_variants()


func reload_audio_streams() -> void:
	if _is_shutting_down:
		return
	var hq_requested: bool = _is_dlc_hq_requested()
	var cur_frame: int = Engine.get_process_frames()
	# Coalesce duplicate signal + direct call reload in the exact same frame when HQ state is unchanged
	if cur_frame == _last_reload_frame and hq_requested == _last_reload_hq_active and not _streams.is_empty():
		return

	var was_amb: bool = _ambience_active
	var was_mus: bool = _music_active
	var ch_id: String = _current_chapter_id
	var was_hb: bool = _heartbeat_active
	var was_tin: bool = (_tinnitus_level > 0.005)
	var was_br: bool = (_current_breath_level > 0.005 or _target_breath_level > 0.005)

	# Release transient & dedicated streams cleanly prior to reloading
	for p3d in _pool_3d:
		if is_instance_valid(p3d):
			p3d.stop()
			p3d.stream_paused = false
			p3d.stream = null
	for p2d in _pool_2d:
		if is_instance_valid(p2d):
			p2d.stop()
			p2d.stream_paused = false
			p2d.stream = null

	if is_instance_valid(_radio_vo_player):
		_radio_vo_player.stop()
		_radio_vo_player.stream_paused = false
		_radio_vo_player.stream = null
	if is_instance_valid(_radio_static_player):
		_radio_static_player.stop()
		_radio_static_player.stream_paused = false
		_radio_static_player.stream = null
	if is_instance_valid(_chatter_3d_player):
		_chatter_3d_player.stop()
		_chatter_3d_player.stream_paused = false
		_chatter_3d_player.stream = null
	_radio_vo_playing = false
	_radio_static_active = false
	_radio_static_gain_db = GameConstants.AUDIO_RADIO_PTT_STATIC_DB
	_radio_carrier_token += 1
	_radio_vo_callsign = ""
	_chatter_3d_callsign = ""
	_last_radio_msec = -1000
	_last_radio_text = ""
	_last_chatter_msec = -10000
	_last_chatter_sig = ""

	var loop_players: Array[AudioStreamPlayer] = [
		_amb_player,
		_amb_insects_player,
		_amb_rain_player,
		_amb_distant_war_player,
		_mus_stealth_player,
		_mus_combat_player,
		_heartbeat_player,
		_tinnitus_player,
		_breath_player,
	]
	for lp in loop_players:
		if is_instance_valid(lp):
			lp.stop()
			lp.stream_paused = false
			lp.stream = null

	_load_all_streams()
	_bind_loop_player_streams()

	if was_amb or was_mus:
		start_chapter_ambience(ch_id)
	if was_hb and is_instance_valid(_heartbeat_player) and _heartbeat_player.stream != null:
		_heartbeat_player.play(0.0)
	if was_tin and is_instance_valid(_tinnitus_player) and _tinnitus_player.stream != null:
		_tinnitus_player.play(0.0)
	if was_br and is_instance_valid(_breath_player) and _breath_player.stream != null:
		_breath_player.play(0.0)

	var tree: SceneTree = get_tree()
	var paused_now: bool = (tree != null and tree.paused)
	_was_tree_paused = paused_now
	_sync_gameplay_pause_state(paused_now)
	_update_loop_track_mix()


func _pick_stream(stream_key: String) -> AudioStream:
	if _variant_streams.has(stream_key):
		var pool_v: Variant = _variant_streams[stream_key]
		if pool_v is Array and (pool_v as Array).size() > 0:
			var pool: Array = pool_v as Array
			var idx: int = int(_variant_cursors.get(stream_key, 0)) % pool.size()
			_variant_cursors[stream_key] = (idx + 1) % pool.size()
			_last_pick_used_hq_variant = (pool.size() > 1)
			return pool[idx] as AudioStream
	_last_pick_used_hq_variant = false
	if _streams.has(stream_key):
		return _streams[stream_key] as AudioStream
	return null


func _get_vo_stream(rel_or_res_path: String) -> AudioStream:
	var cleaned: String = rel_or_res_path.strip_edges()
	if cleaned.is_empty():
		return null
	var resolved: String = cleaned
	if not resolved.begins_with("res://"):
		var dlc: Node = _dlc()
		if dlc == null or not dlc.has_method("resolve_hq_audio_path"):
			return null
		resolved = str(dlc.call("resolve_hq_audio_path", cleaned)).strip_edges()
	if resolved.is_empty():
		return null

	if _vo_stream_cache.has(resolved):
		var idx: int = _vo_cache_order.find(resolved)
		if idx >= 0:
			_vo_cache_order.remove_at(idx)
		_vo_cache_order.append(resolved)
		return _vo_stream_cache[resolved] as AudioStream

	var stream_res: AudioStream = _load_audio_stream(resolved)
	if stream_res == null:
		return null
	_configure_looping_stream(stream_res, false)

	while _vo_cache_order.size() >= MAX_VO_CACHE_SIZE:
		var oldest: String = _vo_cache_order[0]
		_vo_cache_order.remove_at(0)
		_vo_stream_cache.erase(oldest)

	_vo_stream_cache[resolved] = stream_res
	_vo_cache_order.append(resolved)
	return stream_res


# ==============================================================================
# AAA 6-BUS AUDIO ARCHITECTURE, VOICE POOLS & DEDICATED PLAYERS INITIALIZATION
# ==============================================================================

func _setup_audio_buses() -> void:
	if AudioServer.get_bus_count() <= 0:
		return

	# Bus 0: Master + soft-clipping brickwall AudioEffectLimiter (prevents iPhone SmartAmp AGC crushing gunshots)
	var has_limiter: bool = false
	for ei in range(AudioServer.get_bus_effect_count(0)):
		var eff: AudioEffect = AudioServer.get_bus_effect(0, ei)
		if eff is AudioEffectLimiter:
			var lim: AudioEffectLimiter = eff as AudioEffectLimiter
			lim.ceiling_db = -0.5
			lim.threshold_db = -1.5
			lim.soft_clip_db = 2.0
			lim.soft_clip_ratio = 8.0
			has_limiter = true
			break
	if not has_limiter:
		var limiter: AudioEffectLimiter = AudioEffectLimiter.new()
		limiter.ceiling_db = -0.5
		limiter.threshold_db = -1.5
		limiter.soft_clip_db = 2.0
		limiter.soft_clip_ratio = 8.0
		AudioServer.add_bus_effect(0, limiter)

	# Bus 1: Weapons (+4.0 dB -> Master) -- EXCLUSIVE to Player 1st-person gunshots & very close explosions
	_ensure_audio_bus(GameConstants.AUDIO_BUS_WEAPONS, GameConstants.AUDIO_BUS_MASTER, GameConstants.AUDIO_WEAPONS_BUS_GAIN_DB)

	# Bus 2: AIWeapons (-6.0 dB -> Master) -- ALL teammate & enemy AI gunshots and distant blasts
	_ensure_audio_bus(GameConstants.AUDIO_BUS_AI_WEAPONS, GameConstants.AUDIO_BUS_MASTER, GameConstants.AUDIO_AI_WEAPONS_BUS_GAIN_DB)

	# Bus 3: General tactical SFX, footsteps, foley, impacts, whiz, casings, hitmarkers, radio & UI (0.0 dB -> Master)
	_ensure_audio_bus(GameConstants.AUDIO_BUS_SFX, GameConstants.AUDIO_BUS_MASTER, 0.0)

	# Bus 4: Environmental ambience (-12.0 dB + 85 Hz HPF so low rumble never steals speaker headroom from weapons)
	var amb_idx: int = _ensure_audio_bus(GameConstants.AUDIO_BUS_AMBIENCE, GameConstants.AUDIO_BUS_MASTER, GameConstants.AUDIO_AMBIENCE_BUS_GAIN_DB)
	_ensure_bus_hpf(amb_idx, GameConstants.AUDIO_AMBIENCE_HPF_HZ, 0.5)

	# Bus 5: Menu music (-6.0 dB + 80 Hz HPF; strictly silenced in combat chapters under Pure MilSim doctrine)
	var mus_idx: int = _ensure_audio_bus(GameConstants.AUDIO_BUS_MUSIC, GameConstants.AUDIO_BUS_MASTER, GameConstants.AUDIO_MUSIC_BUS_GAIN_DB)
	_ensure_bus_hpf(mus_idx, GameConstants.AUDIO_MUSIC_HPF_HZ, 0.5)


func _ensure_audio_bus(bus_name: StringName, send_to: StringName, volume_db: float) -> int:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx < 0:
		idx = AudioServer.get_bus_count()
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, bus_name)
	if idx > 0 and send_to != &"":
		AudioServer.set_bus_send(idx, send_to)
	AudioServer.set_bus_volume_db(idx, volume_db)
	return idx


func _ensure_bus_hpf(bus_idx: int, cutoff_hz: float, resonance: float) -> void:
	if bus_idx < 0 or bus_idx >= AudioServer.get_bus_count():
		return
	for ei in range(AudioServer.get_bus_effect_count(bus_idx)):
		var eff: AudioEffect = AudioServer.get_bus_effect(bus_idx, ei)
		if eff is AudioEffectHighPassFilter:
			var hpf_existing: AudioEffectHighPassFilter = eff as AudioEffectHighPassFilter
			hpf_existing.cutoff_hz = cutoff_hz
			hpf_existing.resonance = resonance
			return
	var hpf: AudioEffectHighPassFilter = AudioEffectHighPassFilter.new()
	hpf.cutoff_hz = cutoff_hz
	hpf.resonance = resonance
	AudioServer.add_bus_effect(bus_idx, hpf)


func _resolve_valid_bus(bus_name: StringName) -> StringName:
	if AudioServer.get_bus_index(bus_name) >= 0:
		return bus_name
	return GameConstants.AUDIO_BUS_MASTER


func _init_voice_pools() -> void:
	var default_sfx_bus: StringName = _resolve_valid_bus(GameConstants.AUDIO_BUS_SFX)
	if _pool_3d.is_empty():
		for i in range(POOL_3D_SIZE):
			var p3d: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
			p3d.name = "SpatialVoice3D_%02d" % i
			p3d.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
			p3d.unit_size = DEFAULT_UNIT_SIZE_3D
			p3d.max_distance = DEFAULT_MAX_DISTANCE_3D
			p3d.max_db = 2.0
			p3d.panning_strength = 1.0
			p3d.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
			p3d.bus = default_sfx_bus
			add_child(p3d)
			_pool_3d.append(p3d)

	if _pool_2d.is_empty():
		for i in range(POOL_2D_SIZE):
			var p2d: AudioStreamPlayer = AudioStreamPlayer.new()
			p2d.name = "StereoVoice2D_%02d" % i
			p2d.bus = default_sfx_bus
			add_child(p2d)
			_pool_2d.append(p2d)


func _create_dedicated_2d_player(node_name: String, finished_cb: Callable, bus_name: StringName = GameConstants.AUDIO_BUS_SFX) -> AudioStreamPlayer:
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	p.name = node_name
	p.bus = _resolve_valid_bus(bus_name)
	p.volume_db = SILENT_DB
	if finished_cb.is_valid():
		p.finished.connect(finished_cb)
	add_child(p)
	return p


func _init_music_and_ambience_players() -> void:
	if _amb_player == null:
		_amb_player = _create_dedicated_2d_player("AmbienceTrack", _on_amb_finished, GameConstants.AUDIO_BUS_AMBIENCE)
	if _amb_insects_player == null:
		_amb_insects_player = _create_dedicated_2d_player("AmbienceInsectsTrack", _on_amb_insects_finished, GameConstants.AUDIO_BUS_AMBIENCE)
	if _amb_rain_player == null:
		_amb_rain_player = _create_dedicated_2d_player("AmbienceRainTrack", _on_amb_rain_finished, GameConstants.AUDIO_BUS_AMBIENCE)
	if _amb_distant_war_player == null:
		_amb_distant_war_player = _create_dedicated_2d_player("AmbienceDistantWarTrack", _on_amb_distant_war_finished, GameConstants.AUDIO_BUS_AMBIENCE)
	if _mus_stealth_player == null:
		_mus_stealth_player = _create_dedicated_2d_player("MusicStealthTrack", _on_mus_stealth_finished, GameConstants.AUDIO_BUS_MUSIC)
	if _mus_combat_player == null:
		_mus_combat_player = _create_dedicated_2d_player("MusicCombatTrack", _on_mus_combat_finished, GameConstants.AUDIO_BUS_MUSIC)
	if _heartbeat_player == null:
		_heartbeat_player = _create_dedicated_2d_player("HeartbeatTrack", _on_heartbeat_finished, GameConstants.AUDIO_BUS_SFX)
	if _tinnitus_player == null:
		_tinnitus_player = _create_dedicated_2d_player("TinnitusTrack", _on_tinnitus_finished, GameConstants.AUDIO_BUS_SFX)
	if _breath_player == null:
		_breath_player = _create_dedicated_2d_player("BreathTrack", _on_breath_finished, GameConstants.AUDIO_BUS_SFX)
	if _radio_vo_player == null:
		_radio_vo_player = _create_dedicated_2d_player("RadioVOTrack", _on_radio_vo_finished, GameConstants.AUDIO_BUS_SFX)
	if _radio_static_player == null:
		_radio_static_player = _create_dedicated_2d_player("RadioStaticTrack", _on_radio_static_finished, GameConstants.AUDIO_BUS_SFX)

	if _chatter_3d_player == null:
		_chatter_3d_player = AudioStreamPlayer3D.new()
		_chatter_3d_player.name = "SquadChatter3DTrack"
		_chatter_3d_player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		_chatter_3d_player.unit_size = 16.0
		_chatter_3d_player.max_distance = 65.0
		_chatter_3d_player.max_db = 4.0
		_chatter_3d_player.panning_strength = 1.0
		_chatter_3d_player.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		_chatter_3d_player.bus = _resolve_valid_bus(GameConstants.AUDIO_BUS_SFX)
		_chatter_3d_player.volume_db = SILENT_DB
		_chatter_3d_player.finished.connect(_on_chatter_3d_finished)
		add_child(_chatter_3d_player)

	_bind_loop_player_streams()


func _assign_loop_stream(player: AudioStreamPlayer, stream_key: String) -> void:
	if not is_instance_valid(player):
		return
	if not stream_key.is_empty() and _streams.has(stream_key):
		var s: AudioStream = _streams[stream_key] as AudioStream
		_configure_looping_stream(s, true)
		player.stream = s
	else:
		player.stream = null


func _bind_loop_player_streams() -> void:
	_assign_loop_stream(_amb_player, "amb_jungle_border")
	_assign_loop_stream(_amb_insects_player, "amb_jungle_insects")
	_assign_loop_stream(_amb_rain_player, _chapter_rain_key if not _chapter_rain_key.is_empty() else "amb_weather_rain_heavy")
	_assign_loop_stream(_amb_distant_war_player, "amb_distant_war")
	_assign_loop_stream(_mus_stealth_player, "mus_stealth_loop")
	_assign_loop_stream(_mus_combat_player, "mus_combat_loop")
	_assign_loop_stream(_heartbeat_player, "amb_heartbeat_loop")
	_assign_loop_stream(_tinnitus_player, "amb_tinnitus_loop")
	_assign_loop_stream(_breath_player, "sfx_breath_heavy")
	_assign_loop_stream(_radio_static_player, "sfx_radio_static")


# ==============================================================================
# EVENTBUS SIGNAL BRIDGING (ZERO LEAKS ON EXIT)
# ==============================================================================

func _get_event_bus_pairs() -> Array:
	return [
		["combat_intensity_changed", _on_combat_intensity_changed],
		["player_suppression_changed", _on_player_suppression_changed],
		["radio_message", _on_radio_message],
		["hit_confirmed", _on_hit_confirmed],
		["dlc_pack_installed", _on_dlc_pack_installed],
		["dlc_pack_deleted", _on_dlc_pack_deleted],
		["dlc_audio_hq_toggled", _on_dlc_audio_hq_toggled],
		["squad_battle_chatter", _on_squad_battle_chatter],
		["player_health_changed", _on_player_health_changed],
	]


func _connect_event_bus() -> void:
	if _signals_connected:
		return
	var eb: Node = _eb()
	if eb == null:
		return
	for pair_v in _get_event_bus_pairs():
		var pair: Array = pair_v as Array
		var sig_name: String = str(pair[0])
		var cb: Callable = pair[1] as Callable
		if eb.has_signal(sig_name) and not eb.is_connected(sig_name, cb):
			eb.connect(sig_name, cb)
	_signals_connected = true


func _disconnect_event_bus() -> void:
	if not _signals_connected:
		return
	var eb: Node = _eb()
	if eb != null and is_instance_valid(eb):
		for pair_v in _get_event_bus_pairs():
			var pair: Array = pair_v as Array
			var sig_name: String = str(pair[0])
			var cb: Callable = pair[1] as Callable
			if eb.has_signal(sig_name) and eb.is_connected(sig_name, cb):
				eb.disconnect(sig_name, cb)
	_signals_connected = false


# ==============================================================================
# PAUSE-AWARE PROCESS LOOP, DELAYED CUE QUEUE & ENVIRONMENT SCHEDULERS
# ==============================================================================

func _process(delta: float) -> void:
	if _is_shutting_down:
		return
	var tree: SceneTree = get_tree()
	var tree_paused: bool = (tree != null and tree.paused)
	if tree_paused != _was_tree_paused:
		_was_tree_paused = tree_paused
		_sync_gameplay_pause_state(tree_paused)
	if tree_paused:
		return

	_process_delayed_cues(delta)

	var ramp_speed: float = 1.65 if _target_combat_intensity > _current_combat_intensity else 0.55
	var prev_intensity: float = _current_combat_intensity
	var prev_supp: float = _current_suppression
	var prev_tin: float = _tinnitus_level
	var prev_hb: float = _current_heartbeat_level
	var prev_br: float = _current_breath_level
	var prev_hdr: float = _hdr_duck_db
	var prev_cin_mus: float = _cinematic_music_level

	var cin_target: float = 1.0 if _cinematic_music_active else 0.0
	if absf(_cinematic_music_level - cin_target) > 0.0001:
		_cinematic_music_level = move_toward(_cinematic_music_level, cin_target, delta * maxf(_cinematic_music_fade_rate, 0.1))
		if not _cinematic_music_active and _cinematic_music_level <= 0.001:
			_cinematic_music_level = 0.0
			if not _music_active and is_instance_valid(_mus_stealth_player):
				_mus_stealth_player.stop()
				_mus_stealth_player.stream_paused = false
				_mus_stealth_player.volume_db = SILENT_DB

	_current_combat_intensity = move_toward(_current_combat_intensity, _target_combat_intensity, delta * ramp_speed)
	var supp_speed: float = 4.5 if _target_suppression > _current_suppression else 1.8
	_current_suppression = move_toward(_current_suppression, _target_suppression, delta * supp_speed)

	# v3.10.0 HDR Dynamic Mix Envelope (strictly frozen while SceneTree.paused == true)
	var hdr_max_abs: float = absf(GameConstants.AUDIO_HDR_DUCK_MAX_DB)
	var hdr_attack_rate: float = hdr_max_abs / maxf(0.001, GameConstants.AUDIO_HDR_ATTACK_SEC)
	var hdr_release_rate: float = hdr_max_abs / maxf(0.01, GameConstants.AUDIO_HDR_RELEASE_SEC)
	if _hdr_duck_target_db < _hdr_duck_db:
		_hdr_duck_db = move_toward(_hdr_duck_db, _hdr_duck_target_db, delta * hdr_attack_rate)
	elif _hdr_duck_hold_timer > 0.0:
		_hdr_duck_hold_timer = maxf(0.0, _hdr_duck_hold_timer - delta)
		if _hdr_duck_hold_timer <= 0.0:
			_hdr_duck_target_db = 0.0
	elif _hdr_duck_db < 0.0:
		_hdr_duck_target_db = 0.0
		_hdr_duck_db = move_toward(_hdr_duck_db, 0.0, delta * hdr_release_rate)
	_hdr_duck_db = clampf(_hdr_duck_db, GameConstants.AUDIO_HDR_DUCK_MAX_DB, 0.0)

	if _tinnitus_level > 0.0:
		_tinnitus_level = maxf(0.0, _tinnitus_level - _tinnitus_decay_rate * delta)
		if _tinnitus_level <= 0.005:
			_tinnitus_level = 0.0
			if is_instance_valid(_tinnitus_player) and _tinnitus_player.playing:
				_tinnitus_player.stop()

	var hb_speed: float = 2.6 if _target_heartbeat_level > _current_heartbeat_level else 1.2
	_current_heartbeat_level = move_toward(_current_heartbeat_level, _target_heartbeat_level, delta * hb_speed)
	if _current_heartbeat_level <= 0.005 and not _heartbeat_active:
		_current_heartbeat_level = 0.0
		if is_instance_valid(_heartbeat_player) and _heartbeat_player.playing:
			_heartbeat_player.stop()

	var br_speed: float = 2.4 if _target_breath_level > _current_breath_level else 1.1
	_current_breath_level = move_toward(_current_breath_level, _target_breath_level, delta * br_speed)
	if _current_breath_level <= 0.005 and _target_breath_level <= 0.005:
		_current_breath_level = 0.0
		if is_instance_valid(_breath_player) and _breath_player.playing:
			_breath_player.stop()

	if _ambience_active and not _current_chapter_id.is_empty() and _current_chapter_id != "menu":
		_process_environment_schedulers(delta)

	var mix_dirty: bool = (
		_ambience_active
		or _music_active
		or _cinematic_music_active
		or _cinematic_music_level > 0.001
		or _tinnitus_level > 0.0
		or _current_heartbeat_level > 0.0
		or _current_breath_level > 0.0
		or _hdr_duck_db < -0.001
		or absf(_current_combat_intensity - prev_intensity) > 0.0001
		or absf(_current_suppression - prev_supp) > 0.0001
		or absf(_tinnitus_level - prev_tin) > 0.0001
		or absf(_current_heartbeat_level - prev_hb) > 0.0001
		or absf(_current_breath_level - prev_br) > 0.0001
		or absf(_hdr_duck_db - prev_hdr) > 0.0001
		or absf(_cinematic_music_level - prev_cin_mus) > 0.0001
	)
	if mix_dirty:
		_update_loop_track_mix()


func _impulse_hdr_duck(intensity: float, hold_sec: float = 0.07) -> void:
	if _is_shutting_down:
		return
	var clamped: float = clampf(intensity, 0.0, 1.0)
	if clamped <= 0.001:
		return
	var desired_db: float = clampf(GameConstants.AUDIO_HDR_DUCK_MAX_DB * clamped, GameConstants.AUDIO_HDR_DUCK_MAX_DB, 0.0)
	_hdr_duck_target_db = minf(_hdr_duck_target_db, desired_db)
	_hdr_duck_hold_timer = maxf(_hdr_duck_hold_timer, maxf(0.01, hold_sec))
	# Immediate transient-shaper initial knee; remaining attack finishes within AUDIO_HDR_ATTACK_SEC in _process()
	_hdr_duck_db = clampf(minf(_hdr_duck_db, desired_db * 0.35), GameConstants.AUDIO_HDR_DUCK_MAX_DB, 0.0)
	_update_loop_track_mix()


func _sync_gameplay_pause_state(paused: bool) -> void:
	# Pause all gameplay loops/VO/spatial voices while leaving _pool_2d free for Pause UI clicks
	var gameplay_loops: Array[AudioStreamPlayer] = [
		_amb_insects_player,
		_amb_rain_player,
		_amb_distant_war_player,
		_heartbeat_player,
		_tinnitus_player,
		_breath_player,
		_radio_vo_player,
		_radio_static_player,
	]
	for lp in gameplay_loops:
		if is_instance_valid(lp) and (lp.playing or lp.stream_paused):
			lp.stream_paused = paused
	if is_instance_valid(_chatter_3d_player) and (_chatter_3d_player.playing or _chatter_3d_player.stream_paused):
		_chatter_3d_player.stream_paused = paused
	for p3d in _pool_3d:
		if is_instance_valid(p3d) and (p3d.playing or p3d.stream_paused):
			p3d.stream_paused = paused


func _schedule_delayed_cue(delay_sec: float, cue: Dictionary) -> void:
	if _is_shutting_down:
		return
	if _delayed_cues.size() >= MAX_DELAYED_CUES:
		_delayed_cues.remove_at(0)
	var entry: Dictionary = cue.duplicate(false)
	entry["remaining"] = maxf(0.005, delay_sec)
	_delayed_cues.append(entry)


func _process_delayed_cues(delta: float) -> void:
	if _delayed_cues.is_empty():
		return
	var i: int = 0
	while i < _delayed_cues.size():
		var cue: Dictionary = _delayed_cues[i]
		var rem: float = float(cue.get("remaining", 0.0)) - delta
		if rem <= 0.0:
			_delayed_cues.remove_at(i)
			_execute_delayed_cue(cue)
		else:
			cue["remaining"] = rem
			i += 1


func _execute_delayed_cue(cue: Dictionary) -> void:
	if _is_shutting_down:
		return
	var kind: String = str(cue.get("kind", ""))
	match kind:
		"sfx_2d":
			var bus_2d: StringName = StringName(str(cue.get("bus", GameConstants.AUDIO_BUS_SFX)))
			_play_2d_sfx(
				str(cue.get("key", "")),
				float(cue.get("gain_db", -4.0)),
				float(cue.get("pitch", 1.0)),
				bool(cue.get("duck", false)),
				bus_2d
			)
		"sfx_3d":
			var bus_3d: StringName = StringName(str(cue.get("bus", GameConstants.AUDIO_BUS_SFX)))
			_play_3d_sfx(
				str(cue.get("key", "")),
				cue.get("pos", Vector3.ZERO) as Vector3,
				float(cue.get("gain_db", -4.0)),
				float(cue.get("pitch", 1.0)),
				float(cue.get("unit_sz", DEFAULT_UNIT_SIZE_3D)),
				float(cue.get("max_dist", DEFAULT_MAX_DISTANCE_3D)),
				bus_3d,
				float(cue.get("max_db", 2.0))
			)
		"debris_fall":
			play_debris_fall(cue.get("pos", Vector3.ZERO) as Vector3, str(cue.get("material", "dirt")))
		"radio_close_base":
			if int(cue.get("token", -1)) != _radio_carrier_token:
				return
			if not _radio_vo_playing:
				_stop_radio_static()
				_play_2d_sfx("sfx_radio_close", -10.5, randf_range(0.97, 1.03), false, GameConstants.AUDIO_BUS_SFX)


func _process_environment_schedulers(delta: float) -> void:
	if _wildlife_scared_timer > 0.0:
		_wildlife_scared_timer = maxf(0.0, _wildlife_scared_timer - delta)

	var listener: Vector3 = _get_listener_pos()

	# 1. 3D Jungle Wildlife (quiet atmospheric birds & bamboo creaks on -12 dB Ambience bus -- silenced when gunfire scares them)
	if _chapter_wildlife_enabled and _wildlife_scared_timer <= 0.0:
		_wildlife_timer -= delta
		if _wildlife_timer <= 0.0:
			_wildlife_timer = randf_range(_chapter_wildlife_interval.x, _chapter_wildlife_interval.y)
			var roll: float = randf()
			var w_key: String = "sfx_bird_call_01"
			var w_gain: float = -21.0
			if roll < 0.42:
				w_key = "sfx_bird_call_01"
				w_gain = -21.0
			elif roll < 0.78:
				w_key = "sfx_bird_call_02"
				w_gain = -21.0
			else:
				w_key = "sfx_bamboo_creak"
				w_gain = -22.0
			var az: float = randf() * TAU
			var rad: float = randf_range(18.0, 40.0)
			var elev: float = randf_range(3.5, 11.0) if w_key != "sfx_bamboo_creak" else randf_range(0.5, 3.0)
			var w_pos: Vector3 = listener + Vector3(cos(az) * rad, elev, sin(az) * rad)
			_play_3d_sfx(w_key, w_pos, w_gain, randf_range(0.92, 1.08), 12.0, 75.0, GameConstants.AUDIO_BUS_AMBIENCE, -12.0)

	# 2. Periodic 3D Monsoon Thunder (quiet atmospheric Ambience bus)
	if _chapter_thunder_enabled:
		_thunder_timer -= delta
		if _thunder_timer <= 0.0:
			_thunder_timer = randf_range(_chapter_thunder_interval.x, _chapter_thunder_interval.y)
			var is_close: bool = randf() < _chapter_thunder_close_chance
			var t_key: String = "sfx_thunder_close" if is_close else "sfx_thunder_distant"
			var t_gain: float = -11.0 if is_close else -15.0
			var t_unit_sz: float = 32.0 if is_close else 34.0
			var t_max_db: float = -6.0 if is_close else -10.0
			var az: float = randf() * TAU
			var rad: float = randf_range(50.0, 105.0)
			var t_pos: Vector3 = listener + Vector3(cos(az) * rad, 32.0, sin(az) * rad)
			_play_3d_sfx(t_key, t_pos, t_gain, randf_range(0.90, 1.06), t_unit_sz, 260.0, GameConstants.AUDIO_BUS_AMBIENCE, t_max_db)

	# 3. 3D Horizon Distant War Events (artillery, MG bursts, rifle skirmishes on quiet Ambience bus)
	if _chapter_distant_war_events_enabled:
		_distant_war_timer -= delta
		if _distant_war_timer <= 0.0:
			_distant_war_timer = randf_range(_chapter_distant_war_interval.x, _chapter_distant_war_interval.y)
			var roll: float = randf()
			var dw_key: String = "sfx_distant_rifle_skirmish"
			var dw_gain: float = -18.5
			var dw_unit_sz: float = 28.0
			var dw_max_db: float = -12.0
			if roll < _chapter_distant_war_heavy_weight * 0.65:
				dw_key = "sfx_distant_artillery"
				dw_gain = -15.5
				dw_unit_sz = 30.0
				dw_max_db = -9.0
			elif roll < _chapter_distant_war_heavy_weight + 0.30:
				dw_key = "sfx_distant_mg_burst"
				dw_gain = -17.5
				dw_unit_sz = 28.0
				dw_max_db = -11.0
			var az: float = randf() * TAU
			var rad: float = randf_range(65.0, 120.0)
			var dw_pos: Vector3 = listener + Vector3(cos(az) * rad, randf_range(2.0, 6.0), sin(az) * rad)
			_play_3d_sfx(dw_key, dw_pos, dw_gain, randf_range(0.92, 1.08), dw_unit_sz, 280.0, GameConstants.AUDIO_BUS_AMBIENCE, dw_max_db)


func _update_loop_track_mix() -> void:
	var master_scale: float = 1.0 if AudioServer.get_bus_count() > 0 else _master_volume

	# Battlefield 6 tunnel-focus suppression + blast tinnitus + v3.10.0 HDR dynamic mix ducking
	var tinnitus_duck_db: float = -10.0 * _tinnitus_level
	var amb_duck_db: float = -9.0 * _current_suppression + tinnitus_duck_db + _hdr_duck_db
	var stealth_duck_db: float = -4.5 * _current_suppression + tinnitus_duck_db + _hdr_duck_db
	var combat_duck_db: float = tinnitus_duck_db * 0.75 + _hdr_duck_db

	if is_instance_valid(_amb_player):
		if _ambience_active:
			var amb_linear: float = clampf(_sfx_volume * 0.52 * master_scale, 0.0, 1.5)
			var amb_db: float = _linear_to_safe_db(amb_linear) + _chapter_amb_gain_db + amb_duck_db
			_amb_player.volume_db = clampf(amb_db, SILENT_DB, 2.0)
			_amb_player.pitch_scale = _chapter_amb_pitch
		else:
			_amb_player.volume_db = SILENT_DB

	if is_instance_valid(_amb_insects_player):
		if _ambience_active and _chapter_insects_gain_db > SILENT_DB + 1.0:
			var ins_lin: float = clampf(_sfx_volume * 0.45 * master_scale, 0.0, 1.5)
			var scared_duck: float = -6.0 if _wildlife_scared_timer > 0.0 else 0.0
			_amb_insects_player.volume_db = clampf(_linear_to_safe_db(ins_lin) + _chapter_insects_gain_db + amb_duck_db + scared_duck, SILENT_DB, 0.0)
		else:
			_amb_insects_player.volume_db = SILENT_DB

	if is_instance_valid(_amb_rain_player):
		if _ambience_active and not _chapter_rain_key.is_empty() and _chapter_rain_gain_db > SILENT_DB + 1.0:
			var rain_lin: float = clampf(_sfx_volume * 0.58 * master_scale, 0.0, 1.5)
			_amb_rain_player.volume_db = clampf(_linear_to_safe_db(rain_lin) + _chapter_rain_gain_db + amb_duck_db * 0.7, SILENT_DB, 1.0)
		else:
			_amb_rain_player.volume_db = SILENT_DB

	if is_instance_valid(_amb_distant_war_player):
		if _ambience_active and _chapter_distant_war_gain_db > SILENT_DB + 1.0:
			var dw_lin: float = clampf(_sfx_volume * 0.50 * master_scale, 0.0, 1.5)
			_amb_distant_war_player.volume_db = clampf(
				_linear_to_safe_db(dw_lin) + _chapter_distant_war_gain_db + DISTANT_WAR_BED_TRIM_DB + amb_duck_db,
				SILENT_DB,
				0.0
			)
		else:
			_amb_distant_war_player.volume_db = SILENT_DB

	if is_instance_valid(_mus_stealth_player) and is_instance_valid(_mus_combat_player):
		var cin_mus_on: bool = (_cinematic_music_active or _cinematic_music_level > 0.001)
		if _music_active and _music_volume > 0.001:
			# Smooth equal-power crossfade between stealth & combat stems (gentle -8.0 dB menu trim on -6.0 dB Music bus)
			var norm_ch: String = _current_chapter_id.strip_edges().to_lower()
			var menu_trim_db: float = -8.0 if (norm_ch.is_empty() or norm_ch == "menu" or norm_ch == "briefing") else 0.0
			var t: float = clampf(_current_combat_intensity, 0.0, 1.0)
			var stealth_weight: float = cos(t * PI * 0.5)
			var combat_weight: float = sin(t * PI * 0.5)

			var stealth_lin: float = _music_volume * master_scale * stealth_weight * 0.62
			var combat_lin: float = _music_volume * master_scale * combat_weight * 0.72

			_mus_stealth_player.volume_db = clampf(_linear_to_safe_db(stealth_lin) + stealth_duck_db + menu_trim_db, SILENT_DB, 2.0)
			_mus_combat_player.volume_db = clampf(_linear_to_safe_db(combat_lin) + combat_duck_db + menu_trim_db, SILENT_DB, 2.0)
		elif cin_mus_on and _music_volume > 0.001:
			# Stage B Cutscene-Only warm atmospheric music (fades strictly to 0% / -80 dB before active combat resumes)
			var cin_lin: float = _music_volume * master_scale * clampf(_cinematic_music_level, 0.0, 1.0) * 0.62
			_mus_stealth_player.volume_db = clampf(_linear_to_safe_db(cin_lin) + stealth_duck_db - 6.0, SILENT_DB, 0.0)
			_mus_combat_player.volume_db = SILENT_DB
		else:
			_mus_stealth_player.volume_db = SILENT_DB
			_mus_combat_player.volume_db = SILENT_DB

	if is_instance_valid(_heartbeat_player):
		if _current_heartbeat_level > 0.005 and _sfx_volume > 0.001 and _master_volume > 0.001:
			var hb_lin: float = clampf(_sfx_volume * master_scale * _current_heartbeat_level * 0.78, 0.0, 1.2)
			_heartbeat_player.volume_db = clampf(_linear_to_safe_db(hb_lin) - 3.0, SILENT_DB, -3.0)
			_heartbeat_player.pitch_scale = clampf(_heartbeat_pitch, 0.85, 1.35)
		else:
			_heartbeat_player.volume_db = SILENT_DB

	if is_instance_valid(_tinnitus_player):
		if _tinnitus_level > 0.005 and _sfx_volume > 0.001 and _master_volume > 0.001:
			# Gently capped at -14.0 dB so concussive ear ringing is atmospheric and ear-safe
			var tin_lin: float = clampf(_sfx_volume * master_scale * _tinnitus_level, 0.0, 1.0)
			_tinnitus_player.volume_db = clampf(_linear_to_safe_db(tin_lin) - 14.0, SILENT_DB, -14.0)
		else:
			_tinnitus_player.volume_db = SILENT_DB

	if is_instance_valid(_breath_player):
		if _current_breath_level > 0.005 and _sfx_volume > 0.001 and _master_volume > 0.001:
			var br_lin: float = clampf(_sfx_volume * master_scale * _current_breath_level * 0.65, 0.0, 1.0)
			_breath_player.volume_db = clampf(_linear_to_safe_db(br_lin) - 5.5, SILENT_DB, -5.5)
		else:
			_breath_player.volume_db = SILENT_DB

	if is_instance_valid(_radio_static_player):
		if _radio_static_active and _sfx_volume > 0.001 and _master_volume > 0.001:
			var rs_lin: float = clampf(_sfx_volume * master_scale, 0.0, 1.0)
			_radio_static_player.volume_db = clampf(_linear_to_safe_db(rs_lin) + _radio_static_gain_db, SILENT_DB, -8.0)
		else:
			_radio_static_player.volume_db = SILENT_DB


# ==============================================================================
# EVENTBUS SIGNAL HANDLERS
# ==============================================================================

func _on_combat_intensity_changed(intensity: float) -> void:
	set_combat_intensity(intensity)


func _on_player_suppression_changed(suppression_level: float) -> void:
	set_suppression(suppression_level)


func _on_radio_message(speaker: String, callsign: String, text: String, duration: float, priority: int) -> void:
	play_radio_transmission(speaker, callsign, text, duration, priority)


func _on_hit_confirmed(is_kill: bool, is_headshot: bool, is_armor: bool, _damage: float, _world_pos: Vector3) -> void:
	play_hitmarker(is_kill, is_headshot, is_armor)


func _on_dlc_pack_installed(pack_id: String) -> void:
	if pack_id == GameConstants.DLC_PACK_AUDIO_HQ:
		reload_audio_streams()


func _on_dlc_pack_deleted(pack_id: String, _freed_bytes: int) -> void:
	if pack_id == GameConstants.DLC_PACK_AUDIO_HQ:
		reload_audio_streams()


func _on_dlc_audio_hq_toggled(_enabled: bool) -> void:
	reload_audio_streams()


func _on_squad_battle_chatter(category: String, callsign: String, world_pos: Vector3) -> void:
	play_battle_chatter(category, callsign, world_pos)


func _on_player_health_changed(current_hp: float, max_hp: float, _damage_origin: Vector3) -> void:
	var denom: float = maxf(1.0, max_hp)
	update_player_health_audio(current_hp / denom, current_hp <= 0.0)


# ==============================================================================
# SEAMLESS LOOP CALLBACKS
# ==============================================================================

func _on_amb_finished() -> void:
	if not _is_shutting_down and _ambience_active and is_instance_valid(_amb_player) and _amb_player.stream != null:
		_amb_player.play(0.0)


func _on_amb_insects_finished() -> void:
	if not _is_shutting_down and _ambience_active and _chapter_insects_gain_db > SILENT_DB + 1.0 and is_instance_valid(_amb_insects_player) and _amb_insects_player.stream != null:
		_amb_insects_player.play(0.0)


func _on_amb_rain_finished() -> void:
	if not _is_shutting_down and _ambience_active and not _chapter_rain_key.is_empty() and is_instance_valid(_amb_rain_player) and _amb_rain_player.stream != null:
		_amb_rain_player.play(0.0)


func _on_amb_distant_war_finished() -> void:
	if not _is_shutting_down and _ambience_active and _chapter_distant_war_gain_db > SILENT_DB + 1.0 and is_instance_valid(_amb_distant_war_player) and _amb_distant_war_player.stream != null:
		_amb_distant_war_player.play(0.0)


func _on_mus_stealth_finished() -> void:
	if not _is_shutting_down and (_music_active or _cinematic_music_active) and is_instance_valid(_mus_stealth_player) and _mus_stealth_player.stream != null:
		_mus_stealth_player.play(0.0)


func _on_mus_combat_finished() -> void:
	if not _is_shutting_down and _music_active and is_instance_valid(_mus_combat_player) and _mus_combat_player.stream != null:
		_mus_combat_player.play(0.0)


func _on_heartbeat_finished() -> void:
	if not _is_shutting_down and _current_heartbeat_level > 0.005 and is_instance_valid(_heartbeat_player) and _heartbeat_player.stream != null:
		_heartbeat_player.play(0.0)


func _on_tinnitus_finished() -> void:
	if not _is_shutting_down and _tinnitus_level > 0.005 and is_instance_valid(_tinnitus_player) and _tinnitus_player.stream != null:
		_tinnitus_player.play(0.0)


func _on_breath_finished() -> void:
	if not _is_shutting_down and _current_breath_level > 0.005 and is_instance_valid(_breath_player) and _breath_player.stream != null:
		_breath_player.play(0.0)


func _on_radio_static_finished() -> void:
	if not _is_shutting_down and _radio_static_active and is_instance_valid(_radio_static_player) and _radio_static_player.stream != null:
		_radio_static_player.play(0.0)


func _on_radio_vo_finished() -> void:
	if _is_shutting_down:
		return
	var was_playing: bool = _radio_vo_playing
	_radio_vo_playing = false
	_radio_vo_callsign = ""
	_stop_radio_static()
	if was_playing:
		_play_2d_sfx("sfx_radio_close", -10.5, randf_range(0.97, 1.03), false, GameConstants.AUDIO_BUS_SFX)


func _on_chatter_3d_finished() -> void:
	_chatter_3d_callsign = ""


func _stop_radio_static() -> void:
	_radio_static_active = false
	_radio_carrier_token += 1
	if is_instance_valid(_radio_static_player):
		_radio_static_player.stop()
		_radio_static_player.stream_paused = false
		_radio_static_player.volume_db = SILENT_DB


# ==============================================================================
# PUBLIC GAMEPLAY & UI AUDIO CONTRACT (16 COMBAT AUDIO DOMAINS + V3.10.0 ACOUSTICS)
# ==============================================================================

func set_level_builder(lb: Node) -> void:
	_level_builder = lb if is_instance_valid(lb) else null


func is_position_indoor(world_pos: Vector3) -> bool:
	if is_instance_valid(_level_builder) and _level_builder.has_method("is_point_inside_enterable"):
		var res_v: Variant = _level_builder.call("is_point_inside_enterable", world_pos)
		return not str(res_v).strip_edges().is_empty()
	return false


# Domain 1: Fused 3-Layer Dynamic Weapon Fire (Player Priority Weapons Bus vs Quiet AIWeapons Bus + HDR Mix)
func play_weapon_shot(weapon_id: String, world_pos: Vector3, is_player: bool = true, is_ally: bool = false) -> void:
	var norm_id: String = weapon_id.strip_edges().to_lower()
	var effective_ally: bool = (not is_player) and (is_ally or norm_id.begins_with("squad_"))
	var is_urban: bool = (_current_chapter_id == "ch03_ba_chuc_1978" or _current_chapter_id == "ch05_phnom_penh_1979")

	var stream_key: String = "sfx_akm_shot"
	var far_key: String = "sfx_akm_shot_far"
	var mech_key: String = "sfx_akm_mech"
	var outdoor_tail_key: String = "sfx_tail_rifle_urban" if is_urban else "sfx_tail_rifle_jungle"
	var indoor_tail_key: String = "sfx_tail_rifle_indoor"
	var base_pitch: float = 1.0
	var gain_db: float = 1.2
	var ai_unit_sz: float = GameConstants.AUDIO_AI_SHOT_UNIT_SIZE_M
	var max_dist: float = 150.0
	var hdr_intensity: float = 0.85

	if norm_id.contains("rpd") or norm_id.contains("lmg"):
		stream_key = "sfx_rpd_shot"
		far_key = "sfx_rpd_shot_far"
		mech_key = "sfx_rpd_mech"
		outdoor_tail_key = "sfx_tail_heavy_valley"
		indoor_tail_key = "sfx_tail_heavy_indoor"
		gain_db = 1.2
		ai_unit_sz = 7.5
		max_dist = 165.0
		hdr_intensity = 0.90
	elif norm_id.contains("dshk") or norm_id.contains("50cal") or norm_id.contains("apc") or norm_id.contains("m113"):
		stream_key = "sfx_dshk_shot"
		far_key = "sfx_dshk_shot_far"
		mech_key = "sfx_dshk_mech"
		outdoor_tail_key = "sfx_tail_heavy_valley"
		indoor_tail_key = "sfx_tail_heavy_indoor"
		gain_db = 1.6
		ai_unit_sz = 7.5
		max_dist = 185.0
		hdr_intensity = 0.95
	elif norm_id.contains("b41") or norm_id.contains("rpg"):
		stream_key = "sfx_b41_launch"
		far_key = ""
		mech_key = "sfx_b41_mech"
		outdoor_tail_key = "sfx_tail_launcher"
		indoor_tail_key = "sfx_tail_launcher_indoor"
		gain_db = 1.6
		ai_unit_sz = 7.5
		max_dist = 175.0
		hdr_intensity = 0.98
	elif norm_id.contains("m79") or norm_id.contains("grenade"):
		stream_key = "sfx_m79_shot"
		far_key = ""
		mech_key = "sfx_m79_mech"
		outdoor_tail_key = "sfx_tail_launcher"
		indoor_tail_key = "sfx_tail_launcher_indoor"
		gain_db = 0.8
		ai_unit_sz = GameConstants.AUDIO_AI_SHOT_UNIT_SIZE_M
		max_dist = 150.0
		hdr_intensity = 0.90
	elif norm_id.contains("k54") or norm_id.contains("pistol"):
		stream_key = "sfx_k54_shot"
		far_key = "sfx_k54_shot_far"
		mech_key = "sfx_k54_mech"
		outdoor_tail_key = "sfx_tail_pistol"
		indoor_tail_key = "sfx_tail_pistol_indoor"
		gain_db = 0.4
		ai_unit_sz = 5.0
		max_dist = 120.0
		hdr_intensity = 0.76
	elif norm_id.contains("tank") or norm_id.contains("cannon") or norm_id.contains("t54") or norm_id.contains("100mm"):
		stream_key = "sfx_tank_cannon"
		far_key = ""
		mech_key = ""
		outdoor_tail_key = "sfx_tail_heavy_valley"
		indoor_tail_key = "sfx_tail_heavy_indoor"
		gain_db = 2.2
		ai_unit_sz = 7.5
		max_dist = 220.0
		hdr_intensity = 1.00

	var dist_m: float = 0.0 if is_player else world_pos.distance_to(_get_listener_pos())
	var indoor: bool = is_position_indoor(world_pos)
	_last_shot_indoor = indoor

	var far_start_m: float = GameConstants.AUDIO_WEAPON_FAR_START_M
	var far_full_m: float = GameConstants.AUDIO_WEAPON_FAR_FULL_M
	var dist_band: String = "close"
	if dist_m >= far_full_m:
		dist_band = "far"
	elif dist_m >= far_start_m:
		dist_band = "mid"
	_last_shot_distance_band = dist_band

	var tail_key: String = outdoor_tail_key
	if indoor and dist_band != "far":
		if not indoor_tail_key.is_empty() and _streams.has(indoor_tail_key):
			tail_key = indoor_tail_key

	var has_far_stream: bool = not far_key.is_empty() and _streams.has(far_key)
	var pitch: float = base_pitch * randf_range(0.95, 1.05)

	# Lightweight anti-pileup voice throttle for rapid overlapping AI infantry bursts (never throttles player, single shots, or heavy ordnance)
	var is_heavy_ordnance: bool = (
		stream_key == "sfx_tank_cannon"
		or stream_key == "sfx_b41_launch"
		or stream_key == "sfx_m79_shot"
	)
	var ai_throttled: bool = false
	if not is_player and not is_heavy_ordnance:
		var ai_bus_resolved: StringName = _resolve_valid_bus(GameConstants.AUDIO_BUS_AI_WEAPONS)
		var active_ai_voices: int = 0
		for p3d in _pool_3d:
			if is_instance_valid(p3d) and p3d.playing and p3d.bus == ai_bus_resolved:
				active_ai_voices += 1
		var now_msec: int = Time.get_ticks_msec()
		if active_ai_voices >= 5 and (now_msec - _last_ai_shot_msec) < 30:
			ai_throttled = true
		else:
			_last_ai_shot_msec = now_msec

	# HDR Dynamic Mixing impulse: full -15 dB punch for player, 0 for friendly squadmates, mild <= 0.30 for close enemies
	var hdr_scale: float = 0.0
	if is_player:
		hdr_scale = 1.0
	elif not effective_ally and not ai_throttled:
		hdr_scale = clampf(1.0 - dist_m / 36.0, 0.0, 0.30)
	if hdr_intensity * hdr_scale > 0.08:
		_impulse_hdr_duck(hdr_intensity * hdr_scale, 0.07)

	# Layer 1: Primary Blast (Player -> Priority Weapons +4 dB; AI -> Dedicated Quiet AIWeapons -6 dB)
	var shot_bus: StringName = GameConstants.AUDIO_BUS_WEAPONS if is_player else GameConstants.AUDIO_BUS_AI_WEAPONS
	var played_shot_key: String = stream_key
	var used_hq_var: bool = false
	var layers_fired: int = 1
	var shot_unit_sz: float = 0.0
	var shot_max_db: float = 4.0

	var ai_max_db: float = -5.0 if effective_ally else GameConstants.AUDIO_AI_SHOT_MAX_DB
	var ai_gain_db: float = gain_db - 4.0 + (GameConstants.AUDIO_SQUAD_NEAR_TRIM_DB if effective_ally else 0.0)

	if is_player:
		_play_2d_sfx(stream_key, gain_db, pitch, false, GameConstants.AUDIO_BUS_WEAPONS)
		used_hq_var = _last_pick_used_hq_variant
	elif dist_band == "far":
		shot_unit_sz = maxf(ai_unit_sz * 1.8, 14.0)
		shot_max_db = -6.0
		if has_far_stream:
			played_shot_key = far_key
			if not ai_throttled:
				_play_3d_sfx(far_key, world_pos, ai_gain_db - 1.0, pitch, shot_unit_sz, 240.0, GameConstants.AUDIO_BUS_AI_WEAPONS, shot_max_db)
				used_hq_var = _last_pick_used_hq_variant
		else:
			if not ai_throttled:
				_play_3d_sfx(stream_key, world_pos, ai_gain_db - 4.5, pitch, shot_unit_sz, 240.0, GameConstants.AUDIO_BUS_AI_WEAPONS, shot_max_db)
				used_hq_var = _last_pick_used_hq_variant
	elif dist_band == "mid":
		shot_unit_sz = ai_unit_sz
		shot_max_db = ai_max_db
		if not ai_throttled:
			var t_mid: float = clampf((dist_m - far_start_m) / maxf(1.0, far_full_m - far_start_m), 0.0, 1.0)
			var close_fade_db: float = lerpf(0.0, -7.5, t_mid)
			_play_3d_sfx(stream_key, world_pos, ai_gain_db + close_fade_db, pitch, ai_unit_sz, max_dist, GameConstants.AUDIO_BUS_AI_WEAPONS, ai_max_db)
			used_hq_var = _last_pick_used_hq_variant
			if has_far_stream:
				var far_fade_db: float = lerpf(-9.0, 0.0, t_mid)
				_play_3d_sfx(far_key, world_pos, ai_gain_db + far_fade_db, pitch, maxf(ai_unit_sz * 1.5, 11.0), maxf(max_dist, 220.0), GameConstants.AUDIO_BUS_AI_WEAPONS, minf(ai_max_db, -5.0))
				used_hq_var = used_hq_var or _last_pick_used_hq_variant
	else:
		shot_unit_sz = ai_unit_sz
		shot_max_db = ai_max_db
		if not ai_throttled:
			_play_3d_sfx(stream_key, world_pos, ai_gain_db, pitch, ai_unit_sz, max_dist, GameConstants.AUDIO_BUS_AI_WEAPONS, ai_max_db)
			used_hq_var = _last_pick_used_hq_variant

	# Layer 2: Fused Mechanical Bolt/Action (Haas-fused 8ms / -18 dB for player; ultra-quiet 10ms / -22 dB for close/mid AI)
	var played_mech_key: String = ""
	var mech_delay_sec: float = 0.0
	var mech_offset_db: float = 0.0
	if not mech_key.is_empty() and dist_band != "far":
		played_mech_key = mech_key
		if is_player:
			mech_delay_sec = GameConstants.AUDIO_PLAYER_MECH_DELAY_SEC
			mech_offset_db = GameConstants.AUDIO_PLAYER_MECH_OFFSET_DB
			_schedule_delayed_cue(mech_delay_sec, {
				"kind": "sfx_2d",
				"key": mech_key,
				"gain_db": gain_db + mech_offset_db,
				"pitch": randf_range(0.96, 1.04),
				"duck": false,
				"bus": GameConstants.AUDIO_BUS_WEAPONS,
			})
		else:
			mech_delay_sec = 0.010
			mech_offset_db = -22.0
			if not ai_throttled:
				_schedule_delayed_cue(mech_delay_sec, {
					"kind": "sfx_3d",
					"key": mech_key,
					"pos": world_pos,
					"gain_db": ai_gain_db + mech_offset_db,
					"pitch": randf_range(0.95, 1.05),
					"unit_sz": 3.5,
					"max_dist": 18.0,
					"bus": GameConstants.AUDIO_BUS_AI_WEAPONS,
					"max_db": -14.0,
				})
		layers_fired += 1

	# Layer 3: Fused Spatial Reflection Tail (15ms / -12 dB indoor or -15 dB outdoor for player; quiet AIWeapons tail for AI)
	var played_tail_key: String = ""
	var tail_delay_sec: float = 0.0
	var tail_offset_db: float = 0.0
	if not tail_key.is_empty():
		played_tail_key = tail_key
		if is_player:
			tail_delay_sec = GameConstants.AUDIO_PLAYER_TAIL_DELAY_SEC
			tail_offset_db = GameConstants.AUDIO_PLAYER_TAIL_INDOOR_OFFSET_DB if indoor else GameConstants.AUDIO_PLAYER_TAIL_OUTDOOR_OFFSET_DB
			_schedule_delayed_cue(tail_delay_sec, {
				"kind": "sfx_2d",
				"key": tail_key,
				"gain_db": gain_db + tail_offset_db,
				"pitch": randf_range(0.96, 1.04),
				"duck": true,
				"bus": GameConstants.AUDIO_BUS_WEAPONS,
			})
		else:
			tail_delay_sec = 0.018
			tail_offset_db = -12.0 if dist_band == "far" else -16.0
			if not ai_throttled:
				_schedule_delayed_cue(tail_delay_sec, {
					"kind": "sfx_3d",
					"key": tail_key,
					"pos": world_pos,
					"gain_db": ai_gain_db + tail_offset_db,
					"pitch": randf_range(0.94, 1.04),
					"unit_sz": 16.0 if dist_band == "far" else 10.0,
					"max_dist": 180.0,
					"bus": GameConstants.AUDIO_BUS_AI_WEAPONS,
					"max_db": -9.0,
				})
		layers_fired += 1

	# Loud gunfire quiets jungle birds & cicadas temporarily
	_wildlife_scared_timer = maxf(_wildlife_scared_timer, randf_range(12.0, 22.0))
	_weapon_shots_played += 1
	_last_weapon_layers_fired = {
		"weapon": norm_id if not norm_id.is_empty() else "akm",
		"shot": played_shot_key,
		"mech": played_mech_key,
		"tail": played_tail_key,
		"shot_key": played_shot_key,
		"mech_key": played_mech_key,
		"tail_key": played_tail_key,
		"shot_bus": str(shot_bus),
		"mech_delay_sec": mech_delay_sec,
		"mech_offset_db": mech_offset_db,
		"tail_delay_sec": tail_delay_sec,
		"tail_offset_db": tail_offset_db,
		"unit_size": shot_unit_sz,
		"max_db": shot_max_db,
		"is_ally": effective_ally,
		"distance_band": dist_band,
		"distance_m": dist_m,
		"indoor": indoor,
		"layers": layers_fired,
		"used_hq_variant": used_hq_var,
		"is_player": is_player,
	}


func play_tank_cannon(world_pos: Vector3) -> void:
	play_weapon_shot("tank", world_pos, false)


# Domain 8: Weapon Handling & Multi-Stage Reload
func play_reload(weapon_id: String) -> void:
	var norm_id: String = weapon_id.strip_edges().to_lower()
	if norm_id.contains("m79") or norm_id.contains("grenade_launcher"):
		_play_2d_sfx("sfx_reload_m79", -2.2, randf_range(0.97, 1.03), false)
		return
	if norm_id.contains("b41") or norm_id.contains("rpg"):
		_play_2d_sfx("sfx_reload_b41", -2.0, randf_range(0.97, 1.03), false)
		return
	if norm_id.contains("rpd") or norm_id.contains("lmg"):
		_play_2d_sfx("sfx_reload_rpd", -2.4, randf_range(0.97, 1.03), false)
		return
	if norm_id.contains("k54") or norm_id.contains("pistol"):
		_play_2d_sfx("sfx_reload_k54", -2.8, randf_range(0.97, 1.03), false)
		return
	_play_2d_sfx("sfx_reload", -2.6, randf_range(0.97, 1.03), false)


func play_weapon_handling(action: String, weapon_id: String = "akm") -> void:
	var act: String = action.strip_edges().to_lower()
	var wid: String = weapon_id.strip_edges().to_lower()
	match act:
		"equip":
			if wid.contains("b41") or wid.contains("rpg") or wid.contains("rpd") or wid.contains("lmg"):
				_play_2d_sfx("sfx_weapon_equip_heavy", -3.5, randf_range(0.96, 1.04), false)
			elif wid.contains("k54") or wid.contains("pistol"):
				_play_2d_sfx("sfx_weapon_equip_pistol", -4.2, randf_range(0.96, 1.04), false)
			else:
				_play_2d_sfx("sfx_weapon_equip_rifle", -3.8, randf_range(0.96, 1.04), false)
		"ads_in":
			_play_2d_sfx("sfx_weapon_ads_in", -7.5, randf_range(0.96, 1.04), true)
		"ads_out":
			_play_2d_sfx("sfx_weapon_ads_out", -8.0, randf_range(0.96, 1.04), true)
		"dry_fire":
			_play_2d_sfx("sfx_weapon_dry_fire", -2.8, randf_range(0.96, 1.04), false)
		"bipod_deploy":
			_play_2d_sfx("sfx_bipod_deploy", -3.5, randf_range(0.96, 1.04), false)
		"grenade_throw":
			_play_2d_sfx("sfx_grenade_throw", -3.2, randf_range(0.95, 1.05), false)


# Domain 5: Explosions, Falling Debris & Concussive Blast Tinnitus
func play_explosion(world_pos: Vector3, intensity: float = 1.0, damage_type: int = 1) -> void:
	var now_msec: int = Time.get_ticks_msec()
	if now_msec - _last_explosion_msec < 35 and world_pos.distance_to(_last_explosion_pos) < 1.0:
		return
	_last_explosion_msec = now_msec
	_last_explosion_pos = world_pos

	var clamped_int: float = clampf(intensity, 0.35, 2.0)
	var stream_key: String = "sfx_explosion_frag"
	if damage_type == GameConstants.DamageType.ARTILLERY or clamped_int >= 1.45:
		stream_key = "sfx_explosion_artillery"
	elif clamped_int >= 0.95:
		stream_key = "sfx_explosion_heavy"

	var gain_db: float = clampf((clamped_int - 1.0) * 3.5 + 1.2, -3.5, 3.8)
	var pitch: float = clampf(1.06 - clamped_int * 0.10, 0.82, 1.08) * randf_range(0.95, 1.05)
	var unit_sz: float = clampf(20.0 * clamped_int, 15.0, 42.0)
	var max_dist: float = clampf(155.0 * maxf(clamped_int, 1.0), 155.0, 240.0)
	var listener: Vector3 = _get_listener_pos()
	var dist: float = world_pos.distance_to(listener)
	var is_close_blast: bool = dist < 22.0
	var exp_bus: StringName = GameConstants.AUDIO_BUS_WEAPONS if is_close_blast else GameConstants.AUDIO_BUS_AI_WEAPONS
	var exp_max_db: float = 3.0 if is_close_blast else 0.0
	_play_3d_sfx(stream_key, world_pos, gain_db, pitch, unit_sz, max_dist, exp_bus, exp_max_db)

	# HDR Dynamic Mixing impulse for concussive blast headroom
	var hdr_exp_range: float = maxf(48.0, clamped_int * 42.0)
	var exp_hdr: float = clampf((1.0 - dist / hdr_exp_range) * clamped_int, 0.0, 1.0)
	if dist < 18.0:
		exp_hdr = maxf(exp_hdr, clampf(clamped_int, 0.85, 1.0))
	if exp_hdr > 0.08:
		_impulse_hdr_duck(exp_hdr, 0.12)

	# Schedule shrapnel whiz + falling debris rain (SFX bus so Weapons stays exclusive to player shots & close blasts)
	if dist < 26.0:
		var mid_pos: Vector3 = world_pos.lerp(listener, 0.45)
		_schedule_delayed_cue(0.18, {
			"kind": "sfx_3d",
			"key": "sfx_shrapnel_whiz",
			"pos": mid_pos,
			"gain_db": -2.5,
			"pitch": randf_range(0.92, 1.10),
			"unit_sz": 14.0,
			"max_dist": 45.0,
			"bus": GameConstants.AUDIO_BUS_SFX,
			"max_db": 0.0,
		})

	_schedule_delayed_cue(0.35, {
		"kind": "debris_fall",
		"pos": world_pos,
		"material": "dirt",
	})
	var is_urban: bool = (_current_chapter_id == "ch03_ba_chuc_1978" or _current_chapter_id == "ch05_phnom_penh_1979")
	if clamped_int >= 0.85 or is_urban:
		_schedule_delayed_cue(0.55, {
			"kind": "debris_fall",
			"pos": world_pos,
			"material": "wood_brick",
		})

	# Near-field blast concussive tinnitus
	var tin_range: float = maxf(14.0, clamped_int * 12.0)
	if dist < tin_range:
		var tin_strength: float = clampf(1.0 - dist / tin_range, 0.25, 0.95) * clamped_int
		trigger_tinnitus(tin_strength, 4.2)

	_wildlife_scared_timer = maxf(_wildlife_scared_timer, 22.0)


func play_debris_fall(world_pos: Vector3, material_kind: String = "dirt") -> void:
	var norm: String = material_kind.strip_edges().to_lower()
	var key: String = "sfx_debris_fall_dirt"
	if norm.contains("wood") or norm.contains("brick") or norm.contains("stone") or norm.contains("urban"):
		key = "sfx_debris_fall_wood_brick"
	_play_3d_sfx(key, world_pos, -4.8, randf_range(0.90, 1.10), 14.0, 85.0, GameConstants.AUDIO_BUS_SFX, -2.0)


# Domain 3: Distinct 9-Material Surface Impacts
func play_impact(world_pos: Vector3, surface_material: int) -> void:
	var now_msec: int = Time.get_ticks_msec()
	if now_msec - _last_impact_msec < 22:
		return
	_last_impact_msec = now_msec

	var stream_key: String = "sfx_impact_dirt"
	var gain_db: float = -4.6
	var pitch: float = randf_range(0.92, 1.10)
	var unit_sz: float = 10.5
	var max_dist: float = 72.0

	match surface_material:
		GameConstants.SurfaceMaterial.METAL:
			stream_key = "sfx_impact_metal"
			gain_db = -3.4
			pitch = randf_range(0.92, 1.14)
			unit_sz = 13.0
			max_dist = 90.0
		GameConstants.SurfaceMaterial.WOOD:
			stream_key = "sfx_impact_wood"
			gain_db = -4.0
			pitch = randf_range(0.92, 1.12)
			unit_sz = 11.0
			max_dist = 76.0
		GameConstants.SurfaceMaterial.BRICK:
			stream_key = "sfx_impact_brick"
			gain_db = -3.6
			pitch = randf_range(0.92, 1.10)
			unit_sz = 12.0
			max_dist = 82.0
		SURFACE_ROCK_ID:
			stream_key = "sfx_impact_rock"
			gain_db = -3.4
			pitch = randf_range(0.93, 1.13)
			unit_sz = 12.5
			max_dist = 88.0
		GameConstants.SurfaceMaterial.SANDBAG:
			stream_key = "sfx_impact_sandbag"
			gain_db = -4.8
			pitch = randf_range(0.90, 1.08)
			unit_sz = 9.5
			max_dist = 65.0
		GameConstants.SurfaceMaterial.FLESH:
			stream_key = "sfx_impact_flesh"
			gain_db = -2.6
			pitch = randf_range(0.86, 1.02)
			unit_sz = 13.0
			max_dist = 68.0
		GameConstants.SurfaceMaterial.WATER:
			stream_key = "sfx_impact_water"
			gain_db = -4.2
			pitch = randf_range(0.90, 1.12)
			unit_sz = 10.5
			max_dist = 68.0
		SURFACE_FOLIAGE_ID:
			stream_key = "sfx_impact_foliage"
			gain_db = -5.5
			pitch = randf_range(0.90, 1.15)
			unit_sz = 9.0
			max_dist = 56.0
		GameConstants.SurfaceMaterial.DIRT:
			stream_key = "sfx_impact_dirt"
			gain_db = -4.6
			pitch = randf_range(0.90, 1.12)
			unit_sz = 10.0
			max_dist = 70.0
		_:
			stream_key = "sfx_impact_dirt"
			gain_db = -4.8
			pitch = randf_range(0.92, 1.10)

	_play_3d_sfx(stream_key, world_pos, gain_db, pitch, unit_sz, max_dist, GameConstants.AUDIO_BUS_SFX, 0.0)


# Domain 13: Visceral Ballistic Hit Confirmation (Flesh Thud / Bone Crunch / Armor Clank)
func play_hitmarker(is_kill: bool, is_headshot: bool, is_armor: bool = false) -> void:
	var tier: int = 4 if is_headshot else (3 if is_kill else (2 if is_armor else 1))
	var now_msec: int = Time.get_ticks_msec()
	# Deduplicate paired EventBus.hit_confirmed + direct play_hitmarker calls in the same frame
	if now_msec - _last_hitmarker_msec < 25 and tier <= _last_hitmarker_tier:
		return
	_last_hitmarker_msec = now_msec
	_last_hitmarker_tier = tier

	if is_headshot:
		_last_hitmarker_stream_key = "sfx_hitmarker_headshot"
		_play_2d_sfx("sfx_impact_flesh", -2.2, randf_range(0.80, 0.88), false, GameConstants.AUDIO_BUS_SFX)
		_play_2d_sfx("sfx_hitmarker_headshot", -0.8, randf_range(0.88, 0.96), false, GameConstants.AUDIO_BUS_SFX)
	elif is_armor:
		_last_hitmarker_stream_key = "sfx_hitmarker_armor"
		_play_2d_sfx("sfx_hitmarker_armor", -2.0, randf_range(0.94, 1.04), false, GameConstants.AUDIO_BUS_SFX)
	elif is_kill:
		_last_hitmarker_stream_key = "sfx_impact_flesh"
		_play_2d_sfx("sfx_impact_flesh", -1.0, randf_range(0.76, 0.86), false, GameConstants.AUDIO_BUS_SFX)
		_play_2d_sfx("sfx_hitmarker_kill", -6.5, randf_range(0.72, 0.80), false, GameConstants.AUDIO_BUS_SFX)
	else:
		_last_hitmarker_stream_key = "sfx_impact_flesh"
		_play_2d_sfx("sfx_impact_flesh", -2.4, randf_range(0.86, 0.98), false, GameConstants.AUDIO_BUS_SFX)


# Domain 2: Bullet Whiz & Close Supersonic Crack
func play_bullet_whiz(world_pos: Vector3, is_close_snap: bool = false) -> void:
	var now_msec: int = Time.get_ticks_msec()
	if now_msec - _last_whiz_msec < 40:
		return
	_last_whiz_msec = now_msec
	var close: bool = is_close_snap or (world_pos.distance_to(_get_listener_pos()) < 3.5)
	var key: String = "sfx_bullet_whiz_crack" if close else "sfx_bullet_whiz"
	var gain: float = -0.4 if close else -1.5
	var unit_sz: float = 14.0 if close else 12.0
	_play_3d_sfx(key, world_pos, gain, randf_range(0.92, 1.12), unit_sz, 52.0, GameConstants.AUDIO_BUS_SFX, 1.0)


func play_ui_click() -> void:
	if not GameConstants.UI_BUTTON_CLICK_AUDIO_ENABLED:
		return
	_ui_click_played_count += 1
	_play_2d_sfx("sfx_ui_click", -3.0, randf_range(0.97, 1.03), false)


func play_radio_beep() -> void:
	var now_msec: int = Time.get_ticks_msec()
	if now_msec - _last_radio_msec < 80:
		return
	_last_radio_msec = now_msec
	_play_2d_sfx("sfx_radio_beep", -4.5, randf_range(0.98, 1.02), false)


# Domain 11: Real PRC-25 Military Radio Cues (Zero-TTS in v3.10.1, Stage B Human VA Hook Preserved)
func play_radio_vo(line_id: String, callsign: String = "") -> bool:
	if _is_shutting_down:
		return false
	var clean_id: String = line_id.strip_edges()
	var cs_norm: String = callsign.strip_edges().to_upper()

	# Crisp PRC-25 military PTT open click (SFX bus)
	var open_key: String = "sfx_radio_open" if _streams.has("sfx_radio_open") else "sfx_radio_beep"
	_play_2d_sfx(open_key, -9.5, randf_range(0.98, 1.02), false, GameConstants.AUDIO_BUS_SFX)

	# Optional Stage B custom human VA lookup via radio_vo_by_id
	var vo_rel: String = ""
	if _hq_audio_active and not _hq_manifest.is_empty() and not clean_id.is_empty():
		var by_id_v: Variant = _hq_manifest.get("radio_vo_by_id", {})
		if by_id_v is Dictionary and (by_id_v as Dictionary).has(clean_id):
			vo_rel = str((by_id_v as Dictionary)[clean_id]).strip_edges()

	if not vo_rel.is_empty():
		var vo_stream: AudioStream = _get_vo_stream(vo_rel)
		if vo_stream != null and is_instance_valid(_radio_vo_player):
			if is_instance_valid(_chatter_3d_player) and _chatter_3d_player.playing and not cs_norm.is_empty() and _chatter_3d_callsign == cs_norm:
				_chatter_3d_player.stop()
				_chatter_3d_player.stream_paused = false
				_chatter_3d_callsign = ""
			_radio_carrier_token += 1
			_configure_looping_stream(vo_stream, false)
			_radio_vo_player.stop()
			_radio_vo_player.stream_paused = false
			_radio_vo_player.stream = vo_stream
			var master_scale: float = 1.0 if AudioServer.get_bus_count() > 0 else _master_volume
			var vo_db: float = _linear_to_safe_db(_sfx_volume * master_scale) - 1.0
			_radio_vo_player.volume_db = clampf(vo_db, SILENT_DB, 3.0)
			_radio_vo_player.pitch_scale = 1.0
			_radio_vo_playing = true
			_radio_vo_callsign = cs_norm
			_radio_vo_played_count += 1
			_radio_vo_player.play(0.0)
			if is_instance_valid(_radio_static_player) and _radio_static_player.stream != null:
				_radio_static_gain_db = GameConstants.AUDIO_RADIO_PTT_STATIC_DB
				_radio_static_active = true
				_update_loop_track_mix()
				if not _radio_static_player.playing:
					_radio_static_player.play(0.0)
			return true

	# Standard v3.10.1 zero-TTS crisp PRC-25 radio carrier (-24 dB, 0.12s) + QA-V310-01 generation token guard
	_radio_carrier_token += 1
	var tok: int = _radio_carrier_token
	if is_instance_valid(_radio_static_player) and _radio_static_player.stream != null and not _radio_vo_playing:
		_radio_static_gain_db = GameConstants.AUDIO_RADIO_PTT_STATIC_DB
		_radio_static_active = true
		_update_loop_track_mix()
		if not _radio_static_player.playing:
			_radio_static_player.play(0.0)
	_schedule_delayed_cue(GameConstants.AUDIO_RADIO_PTT_CARRIER_SEC, {"kind": "radio_close_base", "token": tok})
	return true


func play_radio_transmission(
	_speaker: String,
	callsign: String,
	text: String,
	_duration: float = 3.5,
	priority: int = 1
) -> void:
	if _is_shutting_down:
		return
	var clean_text: String = text.strip_edges()
	var cs_norm: String = callsign.strip_edges().to_upper()
	var now_msec: int = Time.get_ticks_msec()
	if now_msec - _last_radio_msec < 140 and clean_text == _last_radio_text:
		return
	if _radio_vo_playing and priority < 2 and now_msec - _last_radio_msec < 450:
		return
	_last_radio_msec = now_msec
	_last_radio_text = clean_text

	# Crisp PRC-25 PTT open squelch (SFX bus)
	var open_key: String = "sfx_radio_open" if _streams.has("sfx_radio_open") else "sfx_radio_beep"
	_play_2d_sfx(open_key, -9.5, randf_range(0.98, 1.02), false, GameConstants.AUDIO_BUS_SFX)

	var vo_rel: String = _lookup_radio_vo_path(clean_text)
	if _hq_audio_active and not vo_rel.is_empty():
		var vo_stream: AudioStream = _get_vo_stream(vo_rel)
		if vo_stream != null and is_instance_valid(_radio_vo_player):
			# Arbitration: stop same-callsign 3D shout so one soldier never double-talks
			if is_instance_valid(_chatter_3d_player) and _chatter_3d_player.playing and not cs_norm.is_empty() and _chatter_3d_callsign == cs_norm:
				_chatter_3d_player.stop()
				_chatter_3d_player.stream_paused = false
				_chatter_3d_callsign = ""
			_radio_carrier_token += 1
			_configure_looping_stream(vo_stream, false)
			_radio_vo_player.stop()
			_radio_vo_player.stream_paused = false
			_radio_vo_player.stream = vo_stream
			var master_scale: float = 1.0 if AudioServer.get_bus_count() > 0 else _master_volume
			var vo_db: float = _linear_to_safe_db(_sfx_volume * master_scale) - 1.0
			_radio_vo_player.volume_db = clampf(vo_db, SILENT_DB, 3.0)
			_radio_vo_player.pitch_scale = 1.0
			_radio_vo_playing = true
			_radio_vo_callsign = cs_norm
			_radio_vo_played_count += 1
			_radio_vo_player.play(0.0)

			# Whisper-quiet PRC-25 carrier static beneath live VO
			if is_instance_valid(_radio_static_player) and _radio_static_player.stream != null:
				_radio_static_gain_db = GameConstants.AUDIO_RADIO_PTT_STATIC_DB
				_radio_static_active = true
				_update_loop_track_mix()
				if not _radio_static_player.playing:
					_radio_static_player.play(0.0)
			return

	# Zero-TTS crisp PRC-25 radio carrier (-24 dB, 0.12s) + QA-V310-01 generation token guard
	_radio_carrier_token += 1
	var tok: int = _radio_carrier_token
	if is_instance_valid(_radio_static_player) and _radio_static_player.stream != null and not _radio_vo_playing:
		_radio_static_gain_db = GameConstants.AUDIO_RADIO_PTT_STATIC_DB
		_radio_static_active = true
		_update_loop_track_mix()
		if not _radio_static_player.playing:
			_radio_static_player.play(0.0)
	_schedule_delayed_cue(GameConstants.AUDIO_RADIO_PTT_CARRIER_SEC, {"kind": "radio_close_base", "token": tok})


func _lookup_radio_vo_path(clean_text: String) -> String:
	if not _hq_audio_active or _hq_manifest.is_empty() or clean_text.is_empty():
		return ""
	var exact_v: Variant = _hq_manifest.get("radio_vo_exact", {})
	if exact_v is Dictionary and (exact_v as Dictionary).has(clean_text):
		return str((exact_v as Dictionary)[clean_text])

	var by_id_v: Variant = _hq_manifest.get("radio_vo_by_id", {})
	if by_id_v is Dictionary and (by_id_v as Dictionary).has(clean_text):
		return str((by_id_v as Dictionary)[clean_text])

	var prefix_v: Variant = _hq_manifest.get("radio_vo", {})
	if prefix_v is Dictionary:
		var prefix_dict: Dictionary = prefix_v as Dictionary
		var norm: String = clean_text.to_lower()
		if prefix_dict.has(norm):
			return str(prefix_dict[norm])
		if norm.length() >= 48:
			var p48: String = norm.substr(0, 48)
			if prefix_dict.has(p48):
				return str(prefix_dict[p48])
		if norm.length() >= 32:
			var p32: String = norm.substr(0, 32)
			if prefix_dict.has(p32):
				return str(prefix_dict[p32])
		for k_v in prefix_dict.keys():
			var k: String = str(k_v)
			if k.length() >= 18 and norm.begins_with(k):
				return str(prefix_dict[k_v])
	return ""


# Domain 12: 3D Squad Battle Chatter (Zero-TTS safe in v3.10.0; plays custom Stage B human VA when present)
func play_battle_chatter(category: String, callsign: String, world_pos: Vector3) -> bool:
	if _is_shutting_down or _sfx_volume <= 0.001 or _master_volume <= 0.001:
		return false
	var norm_cat: String = category.strip_edges().to_lower()
	var norm_call: String = callsign.strip_edges().to_upper()
	if norm_cat.is_empty():
		return false

	var is_priority: bool = (norm_cat == "downed" or norm_cat == "b41_fire" or norm_cat == "reviving")
	# Arbitration against active PRC-25 Radio VO
	if is_instance_valid(_radio_vo_player) and _radio_vo_player.playing:
		if not norm_call.is_empty() and _radio_vo_callsign == norm_call:
			return false
		if not is_priority:
			return false

	var now_msec: int = Time.get_ticks_msec()
	var chatter_sig: String = "%s:%s" % [norm_cat, norm_call]
	if is_priority:
		if chatter_sig == _last_chatter_sig and (now_msec - _last_chatter_msec) < 350:
			return false
	else:
		if now_msec - _last_chatter_msec < 2400:
			return false
	if is_instance_valid(_chatter_3d_player) and _chatter_3d_player.playing and not is_priority:
		return false

	if _hq_audio_active and not _hq_manifest.is_empty():
		var chatter_v: Variant = _hq_manifest.get("battle_chatter_by_category", {})
		if not (chatter_v is Dictionary) or (chatter_v as Dictionary).is_empty():
			chatter_v = _hq_manifest.get("battle_chatter", {})
		if chatter_v is Dictionary and (chatter_v as Dictionary).has(norm_cat):
			var cat_entry_v: Variant = (chatter_v as Dictionary)[norm_cat]
			var clips_v: Variant = []
			if cat_entry_v is Dictionary:
				var cat_entry: Dictionary = cat_entry_v as Dictionary
				clips_v = cat_entry.get(norm_call, cat_entry.get("any", []))
			elif cat_entry_v is Array:
				clips_v = cat_entry_v
			if clips_v is Array and (clips_v as Array).size() > 0:
				var clips: Array = clips_v as Array
				var cursor_key: String = "%s:%s" % [norm_cat, norm_call]
				var idx: int = int(_chatter_cursors.get(cursor_key, 0)) % clips.size()
				_chatter_cursors[cursor_key] = (idx + 1) % clips.size()
				var rel_path: String = str(clips[idx])
				var stream_res: AudioStream = _get_vo_stream(rel_path)
				if stream_res != null and is_instance_valid(_chatter_3d_player):
					_last_chatter_msec = now_msec
					_last_chatter_sig = chatter_sig
					_chatter_3d_callsign = norm_call
					_configure_looping_stream(stream_res, false)
					_chatter_3d_player.stop()
					_chatter_3d_player.stream_paused = false
					_chatter_3d_player.stream = stream_res
					_chatter_3d_player.unit_size = 16.0
					_chatter_3d_player.max_distance = 65.0
					_chatter_3d_player.pitch_scale = randf_range(0.98, 1.02)
					var master_scale: float = 1.0 if AudioServer.get_bus_count() > 0 else _master_volume
					var base_db: float = _linear_to_safe_db(_sfx_volume * master_scale)
					_chatter_3d_player.volume_db = clampf(base_db + 1.5, SILENT_DB, 4.0)
					if _chatter_3d_player.is_inside_tree():
						_chatter_3d_player.global_position = world_pos
					else:
						_chatter_3d_player.position = world_pos
					_chatter_3d_player.play(0.0)
					_battle_chatter_played_count += 1
					return true

	# Standard v3.10.0 zero-TTS behavior: return cleanly with 0 errors and 0 warnings
	return false


# Domain 6: Multi-Surface Footsteps + Subtle Tactical Gear Rattle
func play_footstep(world_pos: Vector3, surface_material: int, is_sprinting: bool = false) -> void:
	var stream_key: String = "sfx_footstep"
	var base_pitch: float = 1.0
	match surface_material:
		GameConstants.SurfaceMaterial.WOOD:
			stream_key = "sfx_footstep_wood"
			base_pitch = 1.0
		GameConstants.SurfaceMaterial.METAL:
			stream_key = "sfx_footstep_metal"
			base_pitch = 1.0
		GameConstants.SurfaceMaterial.BRICK, SURFACE_ROCK_ID:
			stream_key = "sfx_footstep_stone"
			base_pitch = 1.0
		GameConstants.SurfaceMaterial.WATER:
			stream_key = "sfx_footstep_water"
			base_pitch = 0.98
		SURFACE_FOLIAGE_ID:
			stream_key = "sfx_footstep_foliage"
			base_pitch = 1.0
		GameConstants.SurfaceMaterial.SANDBAG:
			stream_key = "sfx_footstep"
			base_pitch = 0.90
		_:
			stream_key = "sfx_footstep"
			base_pitch = 1.0

	var gain_db: float = GameConstants.FOOTSTEP_SPRINT_GAIN_DB if is_sprinting else GameConstants.FOOTSTEP_WALK_GAIN_DB
	var pitch: float = (base_pitch + (0.06 if is_sprinting else 0.0)) * randf_range(0.93, 1.07)
	_play_3d_sfx(stream_key, world_pos, gain_db, pitch, 5.8, 32.0)

	if surface_material == SURFACE_FOLIAGE_ID:
		play_foliage_rustle(world_pos, false)

	var is_close_player: bool = world_pos.distance_to(_get_listener_pos()) < 3.5
	if is_close_player:
		play_gear_rattle(world_pos, "sprint" if is_sprinting else "step", true)


# Domain 7: Tactical Gear Rattle & Movement Foley
func play_gear_rattle(world_pos: Vector3, kind: String = "step", is_player: bool = true) -> void:
	var norm: String = kind.strip_edges().to_lower()
	var now_msec: int = Time.get_ticks_msec()
	if (norm == "step" or norm == "sprint" or norm == "prone") and (now_msec - _last_gear_msec < 95):
		return
	_last_gear_msec = now_msec

	var key: String = "sfx_gear_rattle_step"
	var gain_db: float = -18.5
	match norm:
		"sprint":
			key = "sfx_gear_rattle_sprint"
			gain_db = -15.7
		"stance":
			key = "sfx_gear_stance_change"
			gain_db = -8.5
		"vault":
			key = "sfx_gear_vault"
			gain_db = -6.5
		"land":
			key = "sfx_land_impact"
			gain_db = -5.5
		"prone":
			key = "sfx_prone_crawl"
			gain_db = -10.5
		_:
			key = "sfx_gear_rattle_step"
			gain_db = -18.5

	if is_player:
		_play_2d_sfx(key, gain_db, randf_range(0.95, 1.05), true)
	else:
		_play_3d_sfx(key, world_pos, gain_db - 2.0, randf_range(0.94, 1.06), 6.0, 22.0)


func play_foliage_rustle(world_pos: Vector3, is_prone: bool = false) -> void:
	var now_msec: int = Time.get_ticks_msec()
	if now_msec - _last_rustle_msec < 180:
		return
	_last_rustle_msec = now_msec
	var gain_db: float = -11.5 if is_prone else -7.8
	var pitch: float = randf_range(0.80, 0.94) if is_prone else randf_range(0.94, 1.12)
	var unit_sz: float = 5.5 if is_prone else 7.5
	var max_dist: float = 24.0 if is_prone else 34.0
	_play_3d_sfx("sfx_foliage_rustle", world_pos, gain_db, pitch, unit_sz, max_dist)


# Domain 4: Surface-Aware Shell Casings
func play_shell_casing(world_pos: Vector3, surface_material: int = 0, weapon_id: String = "akm") -> void:
	var now_msec: int = Time.get_ticks_msec()
	if now_msec - _last_casing_msec < 45:
		return
	_last_casing_msec = now_msec

	var stream_key: String = "sfx_shell_casing_dirt"
	match surface_material:
		GameConstants.SurfaceMaterial.WATER:
			stream_key = "sfx_shell_casing_water"
		GameConstants.SurfaceMaterial.METAL, SURFACE_ROCK_ID, GameConstants.SurfaceMaterial.BRICK, GameConstants.SurfaceMaterial.WOOD:
			stream_key = "sfx_shell_casing"
		_:
			stream_key = "sfx_shell_casing_dirt"

	var norm_w: String = weapon_id.strip_edges().to_lower()
	var w_pitch: float = 1.0
	if norm_w.contains("k54") or norm_w.contains("pistol"):
		w_pitch = 1.18
	elif norm_w.contains("m79"):
		w_pitch = 0.72
	elif norm_w.contains("rpd") or norm_w.contains("lmg"):
		w_pitch = 0.94
	elif norm_w.contains("dshk"):
		w_pitch = 0.82

	_play_3d_sfx(stream_key, world_pos, -9.2, w_pitch * randf_range(0.92, 1.12), 5.0, 22.0, GameConstants.AUDIO_BUS_SFX, -6.0)


# Domain 9: Breathing, Exertion & Player Injury
func play_player_hurt(damage_amount: float, damage_type: int = 0) -> void:
	var now_msec: int = Time.get_ticks_msec()
	var is_heavy: bool = (
		damage_amount >= 26.0
		or damage_type == GameConstants.DamageType.EXPLOSIVE
		or damage_type == GameConstants.DamageType.ARTILLERY
	)
	if now_msec - _last_hurt_msec < 380 and not is_heavy:
		return
	_last_hurt_msec = now_msec

	if is_heavy:
		_play_2d_sfx("sfx_player_hurt_heavy", -1.8, randf_range(0.96, 1.04), false)
		if damage_amount >= 26.0:
			trigger_tinnitus(0.45, 2.2)
	else:
		_play_2d_sfx("sfx_player_hurt_light", -3.2, randf_range(0.95, 1.05), false)


func play_player_exertion(stamina_ratio: float, is_sprinting: bool = false) -> void:
	if _is_shutting_down:
		return
	var sr: float = clampf(stamina_ratio, 0.0, 1.0)
	if sr < 0.35:
		_was_exhausted = true
		var intensity: float = clampf((0.35 - sr) / 0.35, 0.15, 1.0)
		_target_breath_level = intensity * (1.0 if is_sprinting else 0.78)
		if is_instance_valid(_breath_player) and _breath_player.stream != null and not _breath_player.playing and not _was_tree_paused:
			_breath_player.play(0.0)
	else:
		_target_breath_level = 0.0
		if _was_exhausted and sr >= 0.45:
			_was_exhausted = false
			_play_2d_sfx("sfx_breath_exhale", -9.5, randf_range(0.95, 1.05), true)


# Domain 14: Low Health Heartbeat & Concussive Blast Tinnitus
func update_player_health_audio(hp_ratio: float, is_downed: bool = false) -> void:
	if _is_shutting_down:
		return
	var ratio: float = clampf(hp_ratio, 0.0, 1.0)

	if is_downed or ratio <= 0.0:
		if not _was_player_downed:
			_was_player_downed = true
			_play_2d_sfx("sfx_player_downed_gasp", -1.2, randf_range(0.97, 1.03), false)
	elif ratio > 0.15:
		_was_player_downed = false

	if (ratio < 0.40 and ratio > 0.0) or is_downed:
		_heartbeat_active = true
		var severity: float = 1.0 if is_downed else clampf((0.40 - ratio) / 0.40, 0.08, 1.0)
		_target_heartbeat_level = severity
		_heartbeat_pitch = lerpf(0.95, 1.24, severity)
		if is_instance_valid(_heartbeat_player) and _heartbeat_player.stream != null and not _heartbeat_player.playing and not _was_tree_paused:
			_heartbeat_player.play(0.0)
	elif ratio >= 0.42:
		_heartbeat_active = false
		_target_heartbeat_level = 0.0


func trigger_tinnitus(intensity: float, duration_sec: float = 4.5) -> void:
	if _is_shutting_down:
		return
	var clamped: float = clampf(intensity, 0.15, 1.0)
	_tinnitus_level = maxf(_tinnitus_level, clamped)
	var dur: float = maxf(0.8, duration_sec)
	_tinnitus_decay_rate = maxf(0.10, _tinnitus_level / dur)
	_tinnitus_triggers += 1
	if is_instance_valid(_tinnitus_player) and _tinnitus_player.stream != null and not _tinnitus_player.playing and not _was_tree_paused:
		_tinnitus_player.play(0.0)
	_update_loop_track_mix()


func play_fire_selector() -> void:
	_play_2d_sfx("sfx_fire_selector", -3.0, randf_range(0.96, 1.04), false)


func play_bandage(completed: bool = false) -> void:
	if completed:
		_play_2d_sfx("sfx_revive_done", -2.6, 1.05, false)
		return
	var now_msec: int = Time.get_ticks_msec()
	if now_msec - _last_bandage_msec < 220:
		return
	_last_bandage_msec = now_msec
	_play_2d_sfx("sfx_bandage", -3.2, randf_range(0.95, 1.05), false)


func play_grenade_pin() -> void:
	_play_2d_sfx("sfx_grenade_pin", -2.4, randf_range(0.97, 1.04), false)


func play_ping() -> void:
	var now_msec: int = Time.get_ticks_msec()
	if now_msec - _last_ping_msec < 80:
		return
	_last_ping_msec = now_msec
	_play_2d_sfx("sfx_ping", -2.8, randf_range(0.98, 1.03), false)


func play_mortar_whistle(world_pos: Vector3) -> void:
	_play_3d_sfx("sfx_mortar_whistle", world_pos, 0.5, randf_range(0.94, 1.06), 24.0, 175.0, GameConstants.AUDIO_BUS_SFX, 1.0)


func play_revive_sound(completed: bool) -> void:
	if completed:
		_play_2d_sfx("sfx_revive_done", -1.5, 1.0, false)
	else:
		_play_2d_sfx("sfx_ui_click", -5.5, 0.74, false)


func set_combat_intensity(intensity: float) -> void:
	_target_combat_intensity = clampf(intensity, 0.0, 1.0)


func set_suppression(level: float) -> void:
	_target_suppression = clampf(level, 0.0, 1.0)


# Domain 10: Layered Jungle, Weather & Distant War Chapter Ambience (Pure MilSim Zero-Battle-Music + Clean Mix)
func start_chapter_ambience(chapter_id: String) -> void:
	if _is_shutting_down:
		return
	_current_chapter_id = chapter_id
	_ambience_active = true
	var norm_ch: String = chapter_id.strip_edges().to_lower()
	var is_menu_music: bool = (norm_ch.is_empty() or norm_ch == "menu" or norm_ch == "briefing")
	_music_active = is_menu_music
	if not is_menu_music:
		_cinematic_music_active = false
		_cinematic_music_level = 0.0
	_wildlife_scared_timer = 0.0

	# Clean non-fatiguing quiet default profile (zero insect screech; DISTANT_WAR_BED_TRIM_DB = -4.5 dB applied in mix)
	_chapter_amb_pitch = 1.00
	_chapter_amb_gain_db = -16.0
	_chapter_insects_gain_db = SILENT_DB
	_chapter_rain_key = ""
	_chapter_rain_gain_db = SILENT_DB
	_chapter_distant_war_gain_db = SILENT_DB
	_chapter_wildlife_enabled = false
	_chapter_wildlife_interval = Vector2(12.0, 22.0)
	_chapter_thunder_enabled = false
	_chapter_thunder_interval = Vector2(18.0, 30.0)
	_chapter_thunder_close_chance = 0.30
	_chapter_distant_war_events_enabled = false
	_chapter_distant_war_interval = Vector2(14.0, 24.0)
	_chapter_distant_war_heavy_weight = 0.35

	match chapter_id:
		"menu":
			_chapter_amb_pitch = 1.00
			_chapter_amb_gain_db = -16.0
			_chapter_insects_gain_db = SILENT_DB
		"ch00_thao_truong":
			# Bright daytime training range: clean wind, softened birds/bamboo, zero cicada screech, whisper range fire (-28.0 dB eff.)
			_chapter_amb_pitch = 1.00
			_chapter_amb_gain_db = -16.0
			_chapter_insects_gain_db = SILENT_DB
			_chapter_distant_war_gain_db = -23.5
			_chapter_wildlife_enabled = true
			_chapter_wildlife_interval = Vector2(8.0, 16.0)
			_chapter_distant_war_events_enabled = true
			_chapter_distant_war_interval = Vector2(18.0, 30.0)
			_chapter_distant_war_heavy_weight = 0.15
		"ch01_xa_mat_1977":
			# Monsoon border night: quiet rain (-16.0), periodic 3D thunder, subtle night crickets (-24.0), border skirmish (-23.0 dB eff.)
			_chapter_amb_pitch = 1.00
			_chapter_amb_gain_db = -16.0
			_chapter_insects_gain_db = -24.0
			_chapter_rain_key = "amb_weather_rain_heavy"
			_chapter_rain_gain_db = -16.0
			_chapter_distant_war_gain_db = -18.5
			_chapter_wildlife_enabled = true
			_chapter_wildlife_interval = Vector2(16.0, 28.0)
			_chapter_thunder_enabled = true
			_chapter_thunder_interval = Vector2(14.0, 26.0)
			_chapter_thunder_close_chance = 0.38
			_chapter_distant_war_events_enabled = true
			_chapter_distant_war_interval = Vector2(11.0, 20.0)
			_chapter_distant_war_heavy_weight = 0.35
		"ch02_lo_go_1977":
			# Dawn dipterocarp jungle: clean foliage wind (-15.5), subtle insects (-24.0), 3D birds & bamboo, frontline rumble (-22.5 dB eff.)
			_chapter_amb_pitch = 0.96
			_chapter_amb_gain_db = -15.5
			_chapter_insects_gain_db = -24.0
			_chapter_distant_war_gain_db = -18.0
			_chapter_wildlife_enabled = true
			_chapter_wildlife_interval = Vector2(9.0, 17.0)
			_chapter_distant_war_events_enabled = true
			_chapter_distant_war_interval = Vector2(10.0, 18.0)
			_chapter_distant_war_heavy_weight = 0.45
		"ch03_ba_chuc_1978":
			# Overcast misty morning: light drizzle (-17.5), distant thunder, urban echoes, zero insects, distant war (-22.0 dB eff.)
			_chapter_amb_pitch = 0.92
			_chapter_amb_gain_db = -16.5
			_chapter_insects_gain_db = SILENT_DB
			_chapter_rain_key = "amb_weather_rain_light"
			_chapter_rain_gain_db = -17.5
			_chapter_distant_war_gain_db = -17.5
			_chapter_thunder_enabled = true
			_chapter_thunder_interval = Vector2(24.0, 42.0)
			_chapter_thunder_close_chance = 0.15
			_chapter_distant_war_events_enabled = true
			_chapter_distant_war_interval = Vector2(10.0, 19.0)
			_chapter_distant_war_heavy_weight = 0.45
		"ch04_ben_soi_1978":
			# River crossing sunset: breezy foliage (-15.5) + whisper insects (-25.0), distant armored/artillery war (-20.5 dB eff.)
			_chapter_amb_pitch = 0.94
			_chapter_amb_gain_db = -15.5
			_chapter_insects_gain_db = -25.0
			_chapter_distant_war_gain_db = -16.0
			_chapter_wildlife_enabled = true
			_chapter_wildlife_interval = Vector2(14.0, 24.0)
			_chapter_distant_war_events_enabled = true
			_chapter_distant_war_interval = Vector2(6.0, 13.0)
			_chapter_distant_war_heavy_weight = 0.65
		"ch05_phnom_penh_1979":
			# Urban offensive climax: dry wind (-16.0), urban echoes, zero insects, distant artillery & firefights (-20.0 dB eff.)
			_chapter_amb_pitch = 0.88
			_chapter_amb_gain_db = -16.0
			_chapter_insects_gain_db = SILENT_DB
			_chapter_distant_war_gain_db = -15.5
			_chapter_distant_war_events_enabled = true
			_chapter_distant_war_interval = Vector2(5.0, 11.0)
			_chapter_distant_war_heavy_weight = 0.72

	_wildlife_timer = randf_range(_chapter_wildlife_interval.x * 0.4, _chapter_wildlife_interval.y * 0.8)
	_thunder_timer = randf_range(_chapter_thunder_interval.x * 0.4, _chapter_thunder_interval.y * 0.8)
	_distant_war_timer = randf_range(_chapter_distant_war_interval.x * 0.4, _chapter_distant_war_interval.y * 0.8)

	# Bind chapter-specific rain loop stream
	if is_instance_valid(_amb_rain_player):
		if not _chapter_rain_key.is_empty():
			var desired_rain: AudioStream = _streams.get(_chapter_rain_key, null) as AudioStream
			if desired_rain != null:
				_configure_looping_stream(desired_rain, true)
			if _amb_rain_player.stream != desired_rain:
				_amb_rain_player.stop()
				_amb_rain_player.stream = desired_rain
		else:
			_amb_rain_player.stop()

	apply_volume_settings()

	if is_instance_valid(_amb_player) and _amb_player.stream != null and not _amb_player.playing:
		_amb_player.play(0.0)
	if is_instance_valid(_amb_insects_player):
		if _chapter_insects_gain_db > SILENT_DB + 1.0 and _amb_insects_player.stream != null:
			if not _amb_insects_player.playing:
				_amb_insects_player.play(0.0)
		else:
			_amb_insects_player.stop()
	if is_instance_valid(_amb_rain_player):
		if not _chapter_rain_key.is_empty() and _amb_rain_player.stream != null:
			if not _amb_rain_player.playing:
				_amb_rain_player.play(0.0)
		else:
			_amb_rain_player.stop()
	if is_instance_valid(_amb_distant_war_player):
		if _chapter_distant_war_gain_db > SILENT_DB + 1.0 and _amb_distant_war_player.stream != null:
			if not _amb_distant_war_player.playing:
				_amb_distant_war_player.play(0.0)
		else:
			_amb_distant_war_player.stop()

	# Pure MilSim Policy: menu music plays in menu/briefing only; silence stems completely in active combat chapters
	if _music_active:
		var restart_stems: bool = false
		if is_instance_valid(_mus_stealth_player) and not _mus_stealth_player.playing:
			restart_stems = true
		if is_instance_valid(_mus_combat_player) and not _mus_combat_player.playing:
			restart_stems = true
		if restart_stems:
			if is_instance_valid(_mus_stealth_player) and _mus_stealth_player.stream != null:
				_mus_stealth_player.play(0.0)
			if is_instance_valid(_mus_combat_player) and _mus_combat_player.stream != null:
				_mus_combat_player.play(0.0)
	else:
		if is_instance_valid(_mus_stealth_player):
			_mus_stealth_player.stop()
			_mus_stealth_player.stream_paused = false
			_mus_stealth_player.volume_db = SILENT_DB
		if is_instance_valid(_mus_combat_player):
			_mus_combat_player.stop()
			_mus_combat_player.stream_paused = false
			_mus_combat_player.volume_db = SILENT_DB

	_update_loop_track_mix()


func stop_all_gameplay_audio() -> void:
	_ambience_active = false
	_music_active = false
	_cinematic_music_active = false
	_cinematic_music_level = 0.0
	_cinematic_music_fade_rate = 1.0
	_target_combat_intensity = 0.0
	_current_combat_intensity = 0.0
	_target_suppression = 0.0
	_current_suppression = 0.0
	_heartbeat_active = false
	_target_heartbeat_level = 0.0
	_current_heartbeat_level = 0.0
	_tinnitus_level = 0.0
	_target_breath_level = 0.0
	_current_breath_level = 0.0
	_was_exhausted = false
	_was_player_downed = false
	_radio_vo_playing = false
	_radio_static_active = false
	_radio_static_gain_db = GameConstants.AUDIO_RADIO_PTT_STATIC_DB
	_radio_carrier_token += 1
	_radio_vo_callsign = ""
	_chatter_3d_callsign = ""
	_hdr_duck_db = 0.0
	_hdr_duck_target_db = 0.0
	_hdr_duck_hold_timer = 0.0
	_wildlife_scared_timer = 0.0
	_delayed_cues.clear()
	_last_radio_msec = -1000
	_last_radio_text = ""
	_last_chatter_msec = -10000
	_last_chatter_sig = ""
	_last_ai_shot_msec = -1000

	var dedicated_2d: Array[AudioStreamPlayer] = [
		_amb_player,
		_amb_insects_player,
		_amb_rain_player,
		_amb_distant_war_player,
		_mus_stealth_player,
		_mus_combat_player,
		_heartbeat_player,
		_tinnitus_player,
		_breath_player,
		_radio_vo_player,
		_radio_static_player,
	]
	for lp in dedicated_2d:
		if is_instance_valid(lp):
			lp.stop()
			lp.stream_paused = false
			lp.volume_db = SILENT_DB

	if is_instance_valid(_chatter_3d_player):
		_chatter_3d_player.stop()
		_chatter_3d_player.stream_paused = false
		_chatter_3d_player.volume_db = SILENT_DB

	for p3d in _pool_3d:
		if is_instance_valid(p3d):
			p3d.stop()
			p3d.stream_paused = false
	for p2d in _pool_2d:
		if is_instance_valid(p2d):
			p2d.stop()
			p2d.stream_paused = false


# Stage B Cutscene-Only Atmospheric Music & Diegetic Real-Recording Cinematic SFX (0 TTS, Zero-Battle-Music)
func set_cinematic_music_active(active: bool, fade_sec: float = 1.0) -> void:
	if _is_shutting_down:
		return
	_cinematic_music_active = active
	var dur: float = maxf(0.0, fade_sec)
	_cinematic_music_fade_rate = (1.0 / dur) if dur > 0.02 else 1000.0

	if active:
		if dur <= 0.02:
			_cinematic_music_level = 1.0
		elif _cinematic_music_level < 0.08:
			_cinematic_music_level = 0.08
		if is_instance_valid(_mus_stealth_player):
			if _mus_stealth_player.stream == null:
				_assign_loop_stream(_mus_stealth_player, "mus_stealth_loop")
			if _mus_stealth_player.stream != null and not _mus_stealth_player.playing:
				_mus_stealth_player.stream_paused = false
				_mus_stealth_player.play(0.0)
		if is_instance_valid(_mus_combat_player) and not _music_active:
			_mus_combat_player.stop()
			_mus_combat_player.stream_paused = false
			_mus_combat_player.volume_db = SILENT_DB
	else:
		if dur <= 0.02:
			_cinematic_music_level = 0.0
			if not _music_active:
				if is_instance_valid(_mus_stealth_player):
					_mus_stealth_player.stop()
					_mus_stealth_player.stream_paused = false
					_mus_stealth_player.volume_db = SILENT_DB
				if is_instance_valid(_mus_combat_player):
					_mus_combat_player.stop()
					_mus_combat_player.stream_paused = false
					_mus_combat_player.volume_db = SILENT_DB

	_update_loop_track_mix()


func play_cinematic_sfx(sfx_key: String, world_pos: Vector3 = Vector3.ZERO) -> void:
	if _is_shutting_down:
		return
	var norm_key: String = sfx_key.strip_edges().to_lower()
	if norm_key.is_empty():
		return
	_last_cinematic_sfx_key = norm_key
	_cinematic_sfx_played_count += 1
	var has_pos: bool = (world_pos != Vector3.ZERO)

	match norm_key:
		"telex_tick":
			var key_t: String = "sfx_fire_selector" if _streams.has("sfx_fire_selector") else "sfx_akm_mech"
			_play_2d_sfx(key_t, -11.5, randf_range(1.42, 1.62), false, GameConstants.AUDIO_BUS_SFX)
		"prc25_ptt":
			var open_k: String = "sfx_radio_open" if _streams.has("sfx_radio_open") else "sfx_radio_beep"
			_play_2d_sfx(open_k, -8.5, randf_range(0.97, 1.03), false, GameConstants.AUDIO_BUS_SFX)
			_radio_carrier_token += 1
			var tok: int = _radio_carrier_token
			if is_instance_valid(_radio_static_player) and _radio_static_player.stream != null and not _radio_vo_playing:
				_radio_static_gain_db = GameConstants.AUDIO_RADIO_PTT_STATIC_DB
				_radio_static_active = true
				_update_loop_track_mix()
				if not _radio_static_player.playing:
					_radio_static_player.play(0.0)
			_schedule_delayed_cue(GameConstants.AUDIO_RADIO_PTT_CARRIER_SEC, {"kind": "radio_close_base", "token": tok})
		"prc25_static":
			var st_k: String = "sfx_radio_static" if _streams.has("sfx_radio_static") else "sfx_radio_open"
			_play_2d_sfx(st_k, -14.0, randf_range(0.94, 1.06), false, GameConstants.AUDIO_BUS_SFX)
		"truck_rain":
			var rain_k: String = "amb_weather_rain_heavy" if _streams.has("amb_weather_rain_heavy") else "amb_weather_rain_light"
			if has_pos:
				_play_3d_sfx(rain_k, world_pos, -8.5, 0.88, 12.0, 55.0, GameConstants.AUDIO_BUS_AMBIENCE, -6.0)
			else:
				_play_2d_sfx(rain_k, -8.5, 0.88, false, GameConstants.AUDIO_BUS_AMBIENCE)
		"camp_alarm":
			var bell_k: String = "sfx_impact_metal" if _streams.has("sfx_impact_metal") else "sfx_radio_beep"
			_play_2d_sfx(bell_k, -1.8, 0.80, false, GameConstants.AUDIO_BUS_SFX)
			_schedule_delayed_cue(0.28, {
				"kind": "sfx_2d",
				"key": bell_k,
				"gain_db": -2.2,
				"pitch": 0.84,
				"duck": false,
				"bus": GameConstants.AUDIO_BUS_SFX,
			})
			_schedule_delayed_cue(0.56, {
				"kind": "sfx_2d",
				"key": bell_k,
				"gain_db": -2.6,
				"pitch": 0.81,
				"duck": false,
				"bus": GameConstants.AUDIO_BUS_SFX,
			})
		"tower_crash":
			if has_pos:
				_play_3d_sfx("sfx_explosion_heavy", world_pos, 0.4, 0.90, 24.0, 180.0, GameConstants.AUDIO_BUS_AI_WEAPONS, 1.0)
				_play_3d_sfx("sfx_impact_wood", world_pos, -1.5, 0.74, 20.0, 120.0, GameConstants.AUDIO_BUS_SFX, 0.0)
				_schedule_delayed_cue(0.22, {"kind": "debris_fall", "pos": world_pos, "material": "wood_brick"})
			else:
				_play_2d_sfx("sfx_explosion_heavy", -1.5, 0.90, false, GameConstants.AUDIO_BUS_SFX)
				_play_2d_sfx("sfx_debris_fall_wood_brick", -3.0, 0.88, false, GameConstants.AUDIO_BUS_SFX)
		"bandage_wrap":
			_play_2d_sfx("sfx_bandage", -3.0, randf_range(0.95, 1.05), false, GameConstants.AUDIO_BUS_SFX)
		_:
			if norm_key != "sfx_ui_click" and _streams.has(norm_key):
				if has_pos:
					_play_3d_sfx(norm_key, world_pos, -4.5, 1.0, 14.0, 90.0, GameConstants.AUDIO_BUS_SFX, 0.0)
				else:
					_play_2d_sfx(norm_key, -4.5, 1.0, false, GameConstants.AUDIO_BUS_SFX)


func is_cinematic_music_active() -> bool:
	return _cinematic_music_active or _cinematic_music_level > 0.001


func get_last_cinematic_sfx_key() -> String:
	return _last_cinematic_sfx_key


func apply_volume_settings() -> void:
	var cs: Node = _state()
	if cs != null:
		var mv: Variant = cs.get("master_volume")
		if mv != null:
			_master_volume = clampf(float(mv), 0.0, 1.0)
		var sv: Variant = cs.get("sfx_volume")
		if sv != null:
			_sfx_volume = clampf(float(sv), 0.0, 1.0)
		var muv: Variant = cs.get("music_volume")
		if muv != null:
			_music_volume = clampf(float(muv), 0.0, 1.0)

	if AudioServer.get_bus_count() > 0:
		AudioServer.set_bus_mute(0, _master_volume <= 0.001)
		AudioServer.set_bus_volume_db(0, _linear_to_safe_db(_master_volume))

	_update_loop_track_mix()


# ==============================================================================
# INTERNAL POOLED VOICE HELPERS (ZERO RUNTIME ALLOCATION)
# ==============================================================================

func _get_listener_pos() -> Vector3:
	if not is_inside_tree():
		return Vector3.ZERO
	var vp: Viewport = get_viewport()
	if vp == null:
		return Vector3.ZERO
	var cam: Camera3D = vp.get_camera_3d()
	if is_instance_valid(cam):
		return cam.global_position
	return Vector3.ZERO


func _acquire_3d_player() -> AudioStreamPlayer3D:
	if _pool_3d.is_empty():
		return null
	for offset in range(POOL_3D_SIZE):
		var idx: int = (_cursor_3d + offset) % POOL_3D_SIZE
		var candidate: AudioStreamPlayer3D = _pool_3d[idx]
		if is_instance_valid(candidate) and not candidate.playing:
			_cursor_3d = (idx + 1) % POOL_3D_SIZE
			return candidate
	var stolen: AudioStreamPlayer3D = _pool_3d[_cursor_3d]
	_cursor_3d = (_cursor_3d + 1) % POOL_3D_SIZE
	return stolen


func _acquire_2d_player() -> AudioStreamPlayer:
	if _pool_2d.is_empty():
		return null
	for offset in range(POOL_2D_SIZE):
		var idx: int = (_cursor_2d + offset) % POOL_2D_SIZE
		var candidate: AudioStreamPlayer = _pool_2d[idx]
		if is_instance_valid(candidate) and not candidate.playing:
			_cursor_2d = (idx + 1) % POOL_2D_SIZE
			return candidate
	var stolen: AudioStreamPlayer = _pool_2d[_cursor_2d]
	_cursor_2d = (_cursor_2d + 1) % POOL_2D_SIZE
	return stolen


func _play_3d_sfx(
	stream_key: String,
	world_pos: Vector3,
	gain_db: float,
	pitch: float,
	unit_sz: float = DEFAULT_UNIT_SIZE_3D,
	max_dist: float = DEFAULT_MAX_DISTANCE_3D,
	bus_name: StringName = GameConstants.AUDIO_BUS_SFX,
	max_db: float = 2.0
) -> void:
	if _is_shutting_down or _sfx_volume <= 0.001 or _master_volume <= 0.001:
		return
	var stream_res: AudioStream = _pick_stream(stream_key)
	if stream_res == null:
		return

	var player: AudioStreamPlayer3D = _acquire_3d_player()
	if not is_instance_valid(player):
		return

	var master_scale: float = 1.0 if AudioServer.get_bus_count() > 0 else _master_volume
	var base_db: float = _linear_to_safe_db(_sfx_volume * master_scale)

	player.stop()
	player.stream_paused = false
	player.bus = _resolve_valid_bus(bus_name)
	player.stream = stream_res
	player.unit_size = unit_sz
	player.max_distance = max_dist
	player.max_db = max_db
	player.pitch_scale = clampf(pitch, 0.5, 2.0)
	player.volume_db = clampf(base_db + gain_db, SILENT_DB, 4.0)
	if player.is_inside_tree():
		player.global_position = world_pos
	else:
		player.position = world_pos
	player.play(0.0)


func _play_2d_sfx(
	stream_key: String,
	gain_db: float,
	pitch: float,
	apply_suppression_duck: bool = false,
	bus_name: StringName = GameConstants.AUDIO_BUS_SFX
) -> void:
	if _is_shutting_down or _sfx_volume <= 0.001 or _master_volume <= 0.001:
		return
	var stream_res: AudioStream = _pick_stream(stream_key)
	if stream_res == null:
		return

	var player: AudioStreamPlayer = _acquire_2d_player()
	if not is_instance_valid(player):
		return

	var master_scale: float = 1.0 if AudioServer.get_bus_count() > 0 else _master_volume
	var base_db: float = _linear_to_safe_db(_sfx_volume * master_scale)
	var duck_db: float = (-3.5 * _current_suppression - 4.0 * _tinnitus_level) if apply_suppression_duck else 0.0

	player.stop()
	player.stream_paused = false
	player.bus = _resolve_valid_bus(bus_name)
	player.stream = stream_res
	player.pitch_scale = clampf(pitch, 0.5, 2.0)
	player.volume_db = clampf(base_db + gain_db + duck_db, SILENT_DB, 4.0)
	player.play(0.0)


func _linear_to_safe_db(linear_val: float) -> float:
	if linear_val <= 0.0005:
		return SILENT_DB
	return clampf(linear_to_db(linear_val), SILENT_DB, 6.0)


# ==============================================================================
# QA & TELEMETRY HELPERS
# ==============================================================================

func get_loaded_stream_count() -> int:
	return _streams.size()


func has_stream(stream_key: String) -> bool:
	return _streams.has(stream_key)


func get_combat_intensity() -> float:
	return _current_combat_intensity


func get_suppression() -> float:
	return _current_suppression


func get_pool_3d_size() -> int:
	return _pool_3d.size()


func get_pool_2d_size() -> int:
	return _pool_2d.size()


func is_hq_audio_loaded() -> bool:
	return _hq_audio_active and (_hq_stream_count > 0 or not _hq_manifest.is_empty())


func is_hq_audio_active() -> bool:
	return is_hq_audio_loaded()


func get_hq_stream_count() -> int:
	return _hq_stream_count


func get_hdr_duck_db() -> float:
	return _hdr_duck_db


func get_audio_bus_names() -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	for i in range(AudioServer.get_bus_count()):
		names.append(AudioServer.get_bus_name(i))
	return names


func has_master_limiter() -> bool:
	if AudioServer.get_bus_count() <= 0:
		return false
	for i in range(AudioServer.get_bus_effect_count(0)):
		if AudioServer.get_bus_effect(0, i) is AudioEffectLimiter:
			return true
	return false


func is_battle_music_silenced() -> bool:
	var norm_ch: String = _current_chapter_id.strip_edges().to_lower()
	return (
		not norm_ch.is_empty()
		and norm_ch != "menu"
		and norm_ch != "briefing"
		and not _music_active
		and not _cinematic_music_active
		and _cinematic_music_level <= 0.001
	)


func get_bus_gain_db(bus_name: StringName) -> float:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return 0.0
	return AudioServer.get_bus_volume_db(idx)


func get_radio_carrier_token() -> int:
	return _radio_carrier_token


func get_last_shot_indoor() -> bool:
	return _last_shot_indoor


func get_last_shot_distance_band() -> String:
	return _last_shot_distance_band


func get_last_weapon_fire_layers() -> Dictionary:
	return _last_weapon_layers_fired.duplicate(true)


func get_ui_click_played_count() -> int:
	return _ui_click_played_count


func get_footstep_gains_db() -> Vector2:
	return Vector2(GameConstants.FOOTSTEP_WALK_GAIN_DB, GameConstants.FOOTSTEP_SPRINT_GAIN_DB)


func get_last_hitmarker_stream_key() -> String:
	return _last_hitmarker_stream_key


func is_tts_vo_enabled() -> bool:
	if not _hq_audio_active:
		return false
	if bool(_hq_manifest.get("tts_vo_enabled", false)):
		return true
	var by_id_v: Variant = _hq_manifest.get("radio_vo_by_id", {})
	if by_id_v is Dictionary and not (by_id_v as Dictionary).is_empty():
		return true
	return false


func get_audio_pack_version() -> String:
	if not is_hq_audio_loaded():
		return "base"
	var pv: String = str(_hq_manifest.get("pack_version", "")).strip_edges()
	if pv.is_empty():
		pv = str(_hq_manifest.get("version", "")).strip_edges()
	return pv if not pv.is_empty() else "2.0.0"


func get_vo_manifest_counts() -> Dictionary:
	var variants_d: Dictionary = _hq_manifest.get("variants", {}) as Dictionary if _hq_manifest.get("variants", {}) is Dictionary else {}
	var radio_exact_d: Dictionary = _hq_manifest.get("radio_vo_exact", {}) as Dictionary if _hq_manifest.get("radio_vo_exact", {}) is Dictionary else {}
	var radio_prefix_d: Dictionary = _hq_manifest.get("radio_vo", {}) as Dictionary if _hq_manifest.get("radio_vo", {}) is Dictionary else {}
	var radio_id_d: Dictionary = _hq_manifest.get("radio_vo_by_id", {}) as Dictionary if _hq_manifest.get("radio_vo_by_id", {}) is Dictionary else {}
	var chatter_v: Variant = _hq_manifest.get("battle_chatter_by_category", {})
	if not (chatter_v is Dictionary) or (chatter_v as Dictionary).is_empty():
		chatter_v = _hq_manifest.get("battle_chatter", {})
	var chatter_d: Dictionary = chatter_v as Dictionary if chatter_v is Dictionary else {}
	var chatter_clips: int = 0
	for cat_v in chatter_d.values():
		if cat_v is Dictionary:
			var any_v: Variant = (cat_v as Dictionary).get("any", [])
			if any_v is Array:
				chatter_clips += (any_v as Array).size()
		elif cat_v is Array:
			chatter_clips += (cat_v as Array).size()
	return {
		"variant_keys": variants_d.size(),
		"variant_streams_loaded": _hq_variant_streams_loaded,
		"radio_vo_exact": radio_exact_d.size(),
		"radio_vo_prefix": radio_prefix_d.size(),
		"radio_vo_by_id": radio_id_d.size(),
		"battle_chatter_categories": chatter_d.size(),
		"battle_chatter_clips": chatter_clips,
		"vo_cache_size": _vo_stream_cache.size(),
	}


func get_audio_feature_telemetry() -> Dictionary:
	return {
		"loaded_streams": _streams.size(),
		"asset_map_size": AUDIO_ASSET_MAP.size(),
		"hq_audio_loaded": is_hq_audio_loaded(),
		"hq_stream_count": _hq_stream_count,
		"audio_pack_version": get_audio_pack_version(),
		"tts_vo_enabled": is_tts_vo_enabled(),
		"audio_buses": get_audio_bus_names(),
		"has_master_limiter": has_master_limiter(),
		"battle_music_silenced": is_battle_music_silenced(),
		"radio_carrier_token": _radio_carrier_token,
		"hdr_duck_db": _hdr_duck_db,
		"last_shot_indoor": _last_shot_indoor,
		"last_shot_distance_band": _last_shot_distance_band,
		"variant_pools": _variant_streams.size(),
		"pool_3d_size": _pool_3d.size(),
		"pool_2d_size": _pool_2d.size(),
		"current_chapter": _current_chapter_id,
		"delayed_cues_pending": _delayed_cues.size(),
		"weapon_shots_played": _weapon_shots_played,
		"last_weapon_layers": _last_weapon_layers_fired.duplicate(true),
		"tinnitus_level": _tinnitus_level,
		"tinnitus_triggers": _tinnitus_triggers,
		"heartbeat_level": _current_heartbeat_level,
		"breath_level": _current_breath_level,
		"wildlife_scared_timer": _wildlife_scared_timer,
		"radio_vo_played": _radio_vo_played_count,
		"battle_chatter_played": _battle_chatter_played_count,
		"ui_click_played": _ui_click_played_count,
		"last_hitmarker_stream_key": _last_hitmarker_stream_key,
		"footstep_gains_db": get_footstep_gains_db(),
		"rain_track": _chapter_rain_key,
	}
