extends Node

# Full Studio DSP Spatial Audio & Adaptive Music Engine (Autoload: AudioManager)
# Zero-allocation pooled 3D/2D voices + synchronized adaptive stealth/combat music crossfade
# + Battlefield 6 suppression ducking for 60 FPS Mobile Vulkan/Metal.

const POOL_3D_SIZE: int = 24
const POOL_2D_SIZE: int = 8
const DEFAULT_UNIT_SIZE_3D: float = 14.0
const DEFAULT_MAX_DISTANCE_3D: float = 140.0
const SILENT_DB: float = -80.0

const SURFACE_ROCK_ID: int = 7
const SURFACE_FOLIAGE_ID: int = 8

const AUDIO_ASSET_MAP: Dictionary = {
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
}

var _streams: Dictionary = {} # key: String -> AudioStream
var _pool_3d: Array[AudioStreamPlayer3D] = []
var _pool_2d: Array[AudioStreamPlayer] = []
var _cursor_3d: int = 0
var _cursor_2d: int = 0

var _amb_player: AudioStreamPlayer = null
var _mus_stealth_player: AudioStreamPlayer = null
var _mus_combat_player: AudioStreamPlayer = null

var _ambience_active: bool = false
var _music_active: bool = false
var _current_chapter_id: String = ""
var _chapter_amb_pitch: float = 1.0
var _chapter_amb_gain_db: float = -8.0

# Adaptive combat music & BF6 suppression ducking state
var _target_combat_intensity: float = 0.0
var _current_combat_intensity: float = 0.0
var _target_suppression: float = 0.0
var _current_suppression: float = 0.0

# Volume settings synced from CampaignState
var _master_volume: float = 0.85
var _sfx_volume: float = 0.90
var _music_volume: float = 0.65

# Anti-stacking dedupe timestamps (milliseconds)
var _last_hitmarker_msec: int = -1000
var _last_hitmarker_tier: int = 0
var _last_impact_msec: int = -1000
var _last_radio_msec: int = -1000
var _last_rustle_msec: int = -1000
var _last_casing_msec: int = -1000
var _last_bandage_msec: int = -1000
var _last_ping_msec: int = -1000

var _signals_connected: bool = false
var _is_shutting_down: bool = false
var _dummy_flushed: bool = false
var _cached_eb: Node = null
var _cached_state: Node = null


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


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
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
	_target_combat_intensity = 0.0
	_current_combat_intensity = 0.0
	_target_suppression = 0.0
	_current_suppression = 0.0

	_disconnect_event_bus()

	# 1. Disconnect finished signals from ambient/music players first
	if is_instance_valid(_amb_player) and _amb_player.finished.is_connected(_on_amb_finished):
		_amb_player.finished.disconnect(_on_amb_finished)
	if is_instance_valid(_mus_stealth_player) and _mus_stealth_player.finished.is_connected(_on_mus_stealth_finished):
		_mus_stealth_player.finished.disconnect(_on_mus_stealth_finished)
	if is_instance_valid(_mus_combat_player) and _mus_combat_player.finished.is_connected(_on_mus_combat_finished):
		_mus_combat_player.finished.disconnect(_on_mus_combat_finished)

	# 2. Stop, unpause, and release AudioStream references on all 3 music/ambience + 24 3D + 8 2D players
	var loop_players: Array[AudioStreamPlayer] = [_amb_player, _mus_stealth_player, _mus_combat_player]
	for lp in loop_players:
		if is_instance_valid(lp):
			lp.stop()
			lp.stream_paused = false
			lp.volume_db = SILENT_DB
			lp.stream = null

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

	# 3. Release cached WAV stream dictionary
	_streams.clear()

	# Under headless --audio-driver Dummy, allow mixer fade-out cycles to finish releasing
	# AudioStreamPlaybackWAV references before ObjectDB shutdown checks.
	if not _dummy_flushed and AudioServer.get_driver_name() == "Dummy":
		_dummy_flushed = true
		OS.delay_msec(80)


func _resolve_dlc_audio(res_path: String) -> String:
	if res_path.is_empty() or not is_inside_tree():
		return res_path
	var tree: SceneTree = get_tree()
	if tree == null or tree.root == null:
		return res_path
	var dlc: Node = tree.root.get_node_or_null("DLCManager")
	if dlc != null and dlc.has_method("resolve_audio_path"):
		var resolved_v: Variant = dlc.call("resolve_audio_path", res_path)
		if resolved_v is String and not (resolved_v as String).is_empty():
			return resolved_v as String
	return res_path


func _load_all_streams() -> void:
	_streams.clear()
	for key_var in AUDIO_ASSET_MAP.keys():
		var key: String = str(key_var)
		var path: String = _resolve_dlc_audio(str(AUDIO_ASSET_MAP[key]))
		if ResourceLoader.exists(path):
			var res: Resource = ResourceLoader.load(path)
			if res is AudioStream:
				_streams[key] = res as AudioStream


func _init_voice_pools() -> void:
	if _pool_3d.is_empty():
		for i in range(POOL_3D_SIZE):
			var p3d: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
			p3d.name = "SpatialVoice3D_%02d" % i
			p3d.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
			p3d.unit_size = DEFAULT_UNIT_SIZE_3D
			p3d.max_distance = DEFAULT_MAX_DISTANCE_3D
			p3d.max_db = 4.0
			p3d.panning_strength = 1.0
			p3d.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
			p3d.bus = &"Master"
			add_child(p3d)
			_pool_3d.append(p3d)

	if _pool_2d.is_empty():
		for i in range(POOL_2D_SIZE):
			var p2d: AudioStreamPlayer = AudioStreamPlayer.new()
			p2d.name = "StereoVoice2D_%02d" % i
			p2d.bus = &"Master"
			add_child(p2d)
			_pool_2d.append(p2d)


func _init_music_and_ambience_players() -> void:
	if _amb_player == null:
		_amb_player = AudioStreamPlayer.new()
		_amb_player.name = "AmbienceTrack"
		_amb_player.bus = &"Master"
		_amb_player.volume_db = SILENT_DB
		if _streams.has("amb_jungle_border"):
			_amb_player.stream = _streams["amb_jungle_border"] as AudioStream
		_amb_player.finished.connect(_on_amb_finished)
		add_child(_amb_player)

	if _mus_stealth_player == null:
		_mus_stealth_player = AudioStreamPlayer.new()
		_mus_stealth_player.name = "MusicStealthTrack"
		_mus_stealth_player.bus = &"Master"
		_mus_stealth_player.volume_db = SILENT_DB
		if _streams.has("mus_stealth_loop"):
			_mus_stealth_player.stream = _streams["mus_stealth_loop"] as AudioStream
		_mus_stealth_player.finished.connect(_on_mus_stealth_finished)
		add_child(_mus_stealth_player)

	if _mus_combat_player == null:
		_mus_combat_player = AudioStreamPlayer.new()
		_mus_combat_player.name = "MusicCombatTrack"
		_mus_combat_player.bus = &"Master"
		_mus_combat_player.volume_db = SILENT_DB
		if _streams.has("mus_combat_loop"):
			_mus_combat_player.stream = _streams["mus_combat_loop"] as AudioStream
		_mus_combat_player.finished.connect(_on_mus_combat_finished)
		add_child(_mus_combat_player)


func _connect_event_bus() -> void:
	if _signals_connected:
		return
	var eb: Node = _eb()
	if eb == null:
		return
	if eb.has_signal("combat_intensity_changed") and not eb.is_connected("combat_intensity_changed", _on_combat_intensity_changed):
		eb.connect("combat_intensity_changed", _on_combat_intensity_changed)
	if eb.has_signal("player_suppression_changed") and not eb.is_connected("player_suppression_changed", _on_player_suppression_changed):
		eb.connect("player_suppression_changed", _on_player_suppression_changed)
	if eb.has_signal("radio_message") and not eb.is_connected("radio_message", _on_radio_message):
		eb.connect("radio_message", _on_radio_message)
	if eb.has_signal("hit_confirmed") and not eb.is_connected("hit_confirmed", _on_hit_confirmed):
		eb.connect("hit_confirmed", _on_hit_confirmed)
	_signals_connected = true


func _disconnect_event_bus() -> void:
	if not _signals_connected:
		return
	var eb: Node = _eb()
	if eb != null:
		if eb.is_connected("combat_intensity_changed", _on_combat_intensity_changed):
			eb.disconnect("combat_intensity_changed", _on_combat_intensity_changed)
		if eb.is_connected("player_suppression_changed", _on_player_suppression_changed):
			eb.disconnect("player_suppression_changed", _on_player_suppression_changed)
		if eb.is_connected("radio_message", _on_radio_message):
			eb.disconnect("radio_message", _on_radio_message)
		if eb.is_connected("hit_confirmed", _on_hit_confirmed):
			eb.disconnect("hit_confirmed", _on_hit_confirmed)
	_signals_connected = false


func _process(delta: float) -> void:
	var ramp_speed: float = 1.65 if _target_combat_intensity > _current_combat_intensity else 0.55
	var prev_intensity: float = _current_combat_intensity
	var prev_supp: float = _current_suppression

	_current_combat_intensity = move_toward(_current_combat_intensity, _target_combat_intensity, delta * ramp_speed)
	var supp_speed: float = 4.5 if _target_suppression > _current_suppression else 1.8
	_current_suppression = move_toward(_current_suppression, _target_suppression, delta * supp_speed)

	if _ambience_active or _music_active or absf(_current_combat_intensity - prev_intensity) > 0.0001 or absf(_current_suppression - prev_supp) > 0.0001:
		_update_loop_track_mix()


func _update_loop_track_mix() -> void:
	var master_scale: float = 1.0 if AudioServer.get_bus_count() > 0 else _master_volume

	# Battlefield 6 tunnel-focus suppression ducking on non-essential ambience & calm music
	var amb_duck_db: float = -9.0 * _current_suppression
	var stealth_duck_db: float = -4.5 * _current_suppression

	if is_instance_valid(_amb_player):
		if _ambience_active:
			var amb_linear: float = clampf(_sfx_volume * 0.52 * master_scale, 0.0, 1.5)
			var amb_db: float = _linear_to_safe_db(amb_linear) + _chapter_amb_gain_db + amb_duck_db
			_amb_player.volume_db = clampf(amb_db, SILENT_DB, 2.0)
			_amb_player.pitch_scale = _chapter_amb_pitch
		else:
			_amb_player.volume_db = SILENT_DB

	if is_instance_valid(_mus_stealth_player) and is_instance_valid(_mus_combat_player):
		if _music_active and _music_volume > 0.001:
			# Smooth equal-power crossfade between stealth & combat stems
			var t: float = clampf(_current_combat_intensity, 0.0, 1.0)
			var stealth_weight: float = cos(t * PI * 0.5)
			var combat_weight: float = sin(t * PI * 0.5)

			var stealth_lin: float = _music_volume * master_scale * stealth_weight * 0.62
			var combat_lin: float = _music_volume * master_scale * combat_weight * 0.72

			_mus_stealth_player.volume_db = clampf(_linear_to_safe_db(stealth_lin) + stealth_duck_db, SILENT_DB, 2.0)
			_mus_combat_player.volume_db = clampf(_linear_to_safe_db(combat_lin), SILENT_DB, 2.0)
		else:
			_mus_stealth_player.volume_db = SILENT_DB
			_mus_combat_player.volume_db = SILENT_DB


# --- EventBus Signal Handlers ---

func _on_combat_intensity_changed(intensity: float) -> void:
	set_combat_intensity(intensity)


func _on_player_suppression_changed(suppression_level: float) -> void:
	set_suppression(suppression_level)


func _on_radio_message(_speaker: String, _callsign: String, _text: String, _duration: float, _priority: int) -> void:
	play_radio_beep()


func _on_hit_confirmed(is_kill: bool, is_headshot: bool, _is_armor: bool, _damage: float, _world_pos: Vector3) -> void:
	play_hitmarker(is_kill, is_headshot)


# --- Seamless Loop Callbacks ---

func _on_amb_finished() -> void:
	if not _is_shutting_down and _ambience_active and is_instance_valid(_amb_player) and _amb_player.stream != null:
		_amb_player.play(0.0)


func _on_mus_stealth_finished() -> void:
	if not _is_shutting_down and _music_active and is_instance_valid(_mus_stealth_player) and _mus_stealth_player.stream != null:
		_mus_stealth_player.play(0.0)


func _on_mus_combat_finished() -> void:
	if not _is_shutting_down and _music_active and is_instance_valid(_mus_combat_player) and _mus_combat_player.stream != null:
		_mus_combat_player.play(0.0)


# --- Public Gameplay & UI Audio Contract ---

func play_weapon_shot(weapon_id: String, world_pos: Vector3, is_player: bool = true) -> void:
	var norm_id: String = weapon_id.strip_edges().to_lower()
	var stream_key: String = "sfx_akm_shot"
	var base_pitch: float = 1.0
	var gain_db: float = -1.5
	var unit_sz: float = DEFAULT_UNIT_SIZE_3D
	var max_dist: float = DEFAULT_MAX_DISTANCE_3D

	if norm_id.contains("rpd") or norm_id.contains("lmg"):
		stream_key = "sfx_rpd_shot"
		gain_db = -0.6
		unit_sz = 18.0
	elif norm_id.contains("dshk") or norm_id.contains("50cal") or norm_id.contains("apc") or norm_id.contains("m113"):
		stream_key = "sfx_rpd_shot"
		base_pitch = 0.78
		gain_db = 0.8
		unit_sz = 24.0
		max_dist = 170.0
	elif norm_id.contains("b41") or norm_id.contains("rpg"):
		stream_key = "sfx_b41_launch"
		gain_db = 0.4
		unit_sz = 22.0
		max_dist = 160.0
	elif norm_id.contains("m79") or norm_id.contains("grenade"):
		stream_key = "sfx_m79_shot"
		gain_db = -0.8
		unit_sz = 16.0
	elif norm_id.contains("k54") or norm_id.contains("pistol"):
		stream_key = "sfx_k54_shot"
		gain_db = -2.0
		unit_sz = 11.0
	elif norm_id.contains("tank") or norm_id.contains("cannon") or norm_id.contains("t54") or norm_id.contains("100mm"):
		stream_key = "sfx_tank_cannon"
		gain_db = 2.0
		unit_sz = 34.0
		max_dist = 200.0
	else:
		stream_key = "sfx_akm_shot"
		gain_db = -1.0
		unit_sz = 15.0

	var pitch: float = base_pitch * randf_range(0.95, 1.05)
	if is_player:
		_play_2d_sfx(stream_key, gain_db, pitch, false)
	else:
		_play_3d_sfx(stream_key, world_pos, gain_db - 1.2, pitch, unit_sz, max_dist)


func play_reload(weapon_id: String) -> void:
	var norm_id: String = weapon_id.strip_edges().to_lower()
	if norm_id.contains("m79") or norm_id.contains("grenade_launcher"):
		_play_2d_sfx("sfx_reload_m79", -2.2, randf_range(0.97, 1.03), false)
		return
	if norm_id.contains("b41") or norm_id.contains("rpg"):
		_play_2d_sfx("sfx_reload_b41", -2.0, randf_range(0.97, 1.03), false)
		return
	var base_pitch: float = 1.0
	if norm_id.contains("k54") or norm_id.contains("pistol"):
		base_pitch = 1.15
	elif norm_id.contains("rpd") or norm_id.contains("lmg"):
		base_pitch = 0.89
	_play_2d_sfx("sfx_reload", -2.8, base_pitch * randf_range(0.97, 1.03), false)


func play_explosion(world_pos: Vector3, intensity: float = 1.0) -> void:
	var clamped_int: float = clampf(intensity, 0.35, 2.0)
	var stream_key: String = "sfx_explosion_heavy" if clamped_int >= 0.95 else "sfx_explosion_frag"
	var gain_db: float = clampf((clamped_int - 1.0) * 3.5 + 1.0, -4.0, 3.5)
	var pitch: float = clampf(1.06 - clamped_int * 0.10, 0.82, 1.08) * randf_range(0.95, 1.05)
	var unit_sz: float = clampf(18.0 * clamped_int, 14.0, 38.0)
	var max_dist: float = clampf(140.0 * maxf(clamped_int, 1.0), 140.0, 220.0)
	_play_3d_sfx(stream_key, world_pos, gain_db, pitch, unit_sz, max_dist)


func play_impact(world_pos: Vector3, surface_material: int) -> void:
	var now_msec: int = Time.get_ticks_msec()
	if now_msec - _last_impact_msec < 22:
		return
	_last_impact_msec = now_msec

	var stream_key: String = "sfx_impact_dirt"
	var gain_db: float = -4.8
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
			stream_key = "sfx_impact_rock"
			gain_db = -3.8
			pitch = randf_range(0.76, 0.90)
			unit_sz = 11.5
			max_dist = 78.0
		SURFACE_ROCK_ID:
			stream_key = "sfx_impact_rock"
			gain_db = -3.4
			pitch = randf_range(0.93, 1.13)
			unit_sz = 12.5
			max_dist = 88.0
		GameConstants.SurfaceMaterial.SANDBAG:
			stream_key = "sfx_impact_dirt"
			gain_db = -5.2
			pitch = randf_range(0.72, 0.86)
			unit_sz = 9.5
			max_dist = 65.0
		GameConstants.SurfaceMaterial.FLESH:
			stream_key = "sfx_impact_dirt"
			gain_db = -7.8
			pitch = randf_range(0.60, 0.72)
			unit_sz = 8.0
			max_dist = 46.0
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

	_play_3d_sfx(stream_key, world_pos, gain_db, pitch, unit_sz, max_dist)


func play_hitmarker(is_kill: bool, is_headshot: bool) -> void:
	var tier: int = 3 if is_headshot else (2 if is_kill else 1)
	var now_msec: int = Time.get_ticks_msec()
	# Deduplicate paired EventBus.hit_confirmed + direct play_hitmarker calls in the same frame
	if now_msec - _last_hitmarker_msec < 25 and tier <= _last_hitmarker_tier:
		return
	_last_hitmarker_msec = now_msec
	_last_hitmarker_tier = tier

	var stream_key: String = "sfx_hitmarker"
	var gain_db: float = -2.5
	if is_headshot:
		stream_key = "sfx_hitmarker_headshot"
		gain_db = -1.0
	elif is_kill:
		stream_key = "sfx_hitmarker_kill"
		gain_db = -1.5
	_play_2d_sfx(stream_key, gain_db, randf_range(0.98, 1.03), false)


func play_bullet_whiz(world_pos: Vector3) -> void:
	_play_3d_sfx("sfx_bullet_whiz", world_pos, -1.5, randf_range(0.92, 1.12), 12.0, 48.0)


func play_ui_click() -> void:
	_play_2d_sfx("sfx_ui_click", -3.0, randf_range(0.97, 1.03), false)


func play_radio_beep() -> void:
	var now_msec: int = Time.get_ticks_msec()
	if now_msec - _last_radio_msec < 80:
		return
	_last_radio_msec = now_msec
	_play_2d_sfx("sfx_radio_beep", -4.5, randf_range(0.98, 1.02), false)


func play_footstep(world_pos: Vector3, surface_material: int, is_sprinting: bool = false) -> void:
	var base_pitch: float = 1.0
	match surface_material:
		GameConstants.SurfaceMaterial.WOOD:
			base_pitch = 1.14
		GameConstants.SurfaceMaterial.METAL:
			base_pitch = 1.24
		GameConstants.SurfaceMaterial.BRICK:
			base_pitch = 1.18
		SURFACE_ROCK_ID:
			base_pitch = 1.22
		GameConstants.SurfaceMaterial.WATER:
			base_pitch = 0.80
		GameConstants.SurfaceMaterial.SANDBAG:
			base_pitch = 0.88
		SURFACE_FOLIAGE_ID:
			base_pitch = 0.92
		_:
			base_pitch = 1.0

	var gain_db: float = -7.5 if is_sprinting else -10.5
	var pitch: float = (base_pitch + (0.07 if is_sprinting else 0.0)) * randf_range(0.93, 1.07)
	_play_3d_sfx("sfx_footstep", world_pos, gain_db, pitch, 7.5, 38.0)
	if surface_material == SURFACE_FOLIAGE_ID:
		play_foliage_rustle(world_pos, false)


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


func play_shell_casing(world_pos: Vector3) -> void:
	var now_msec: int = Time.get_ticks_msec()
	if now_msec - _last_casing_msec < 45:
		return
	_last_casing_msec = now_msec
	_play_3d_sfx("sfx_shell_casing", world_pos, -9.2, randf_range(0.90, 1.15), 5.0, 22.0)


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
	_play_3d_sfx("sfx_mortar_whistle", world_pos, 0.5, randf_range(0.94, 1.06), 24.0, 175.0)


func play_revive_sound(completed: bool) -> void:
	if completed:
		_play_2d_sfx("sfx_revive_done", -1.5, 1.0, false)
	else:
		_play_2d_sfx("sfx_ui_click", -5.5, 0.74, false)


func set_combat_intensity(intensity: float) -> void:
	_target_combat_intensity = clampf(intensity, 0.0, 1.0)


func set_suppression(level: float) -> void:
	_target_suppression = clampf(level, 0.0, 1.0)


func start_chapter_ambience(chapter_id: String) -> void:
	if _is_shutting_down:
		return
	_current_chapter_id = chapter_id
	_ambience_active = true
	_music_active = true

	# Subtle acoustic coloring across the training range & 5 historical 1977-1979 theaters
	match chapter_id:
		"ch00_thao_truong":
			_chapter_amb_pitch = 1.04
			_chapter_amb_gain_db = -8.5
		"ch01_xa_mat_1977":
			_chapter_amb_pitch = 1.00
			_chapter_amb_gain_db = -7.0
		"ch02_lo_go_1977":
			_chapter_amb_pitch = 0.96
			_chapter_amb_gain_db = -6.5
		"ch03_ba_chuc_1978":
			_chapter_amb_pitch = 0.92
			_chapter_amb_gain_db = -7.5
		"ch04_ben_soi_1978":
			_chapter_amb_pitch = 0.94
			_chapter_amb_gain_db = -6.0
		"ch05_phnom_penh_1979":
			_chapter_amb_pitch = 0.88
			_chapter_amb_gain_db = -7.0
		_:
			_chapter_amb_pitch = 1.00
			_chapter_amb_gain_db = -7.5

	apply_volume_settings()

	if is_instance_valid(_amb_player) and _amb_player.stream != null and not _amb_player.playing:
		_amb_player.play(0.0)

	# Start stealth & combat stems synchronously so D-minor bars stay locked during crossfade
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

	_update_loop_track_mix()


func stop_all_gameplay_audio() -> void:
	_ambience_active = false
	_music_active = false
	_target_combat_intensity = 0.0
	_current_combat_intensity = 0.0
	_target_suppression = 0.0
	_current_suppression = 0.0

	if is_instance_valid(_amb_player):
		_amb_player.stop()
		_amb_player.stream_paused = false
		_amb_player.volume_db = SILENT_DB
	if is_instance_valid(_mus_stealth_player):
		_mus_stealth_player.stop()
		_mus_stealth_player.stream_paused = false
		_mus_stealth_player.volume_db = SILENT_DB
	if is_instance_valid(_mus_combat_player):
		_mus_combat_player.stop()
		_mus_combat_player.stream_paused = false
		_mus_combat_player.volume_db = SILENT_DB

	for p3d in _pool_3d:
		if is_instance_valid(p3d):
			p3d.stop()
			p3d.stream_paused = false
	for p2d in _pool_2d:
		if is_instance_valid(p2d):
			p2d.stop()
			p2d.stream_paused = false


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


# --- Internal Pooled Voice Helpers (Zero Runtime Allocation) ---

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
	max_dist: float = DEFAULT_MAX_DISTANCE_3D
) -> void:
	if _is_shutting_down or _sfx_volume <= 0.001 or _master_volume <= 0.001:
		return
	if not _streams.has(stream_key):
		return
	var stream_res: AudioStream = _streams[stream_key] as AudioStream
	if stream_res == null:
		return

	var player: AudioStreamPlayer3D = _acquire_3d_player()
	if not is_instance_valid(player):
		return

	var master_scale: float = 1.0 if AudioServer.get_bus_count() > 0 else _master_volume
	var base_db: float = _linear_to_safe_db(_sfx_volume * master_scale)

	player.stop()
	player.stream = stream_res
	player.unit_size = unit_sz
	player.max_distance = max_dist
	player.pitch_scale = clampf(pitch, 0.5, 2.0)
	player.volume_db = clampf(base_db + gain_db, SILENT_DB, 4.0)
	if player.is_inside_tree():
		player.global_position = world_pos
	else:
		player.position = world_pos
	player.play(0.0)


func _play_2d_sfx(stream_key: String, gain_db: float, pitch: float, apply_suppression_duck: bool = false) -> void:
	if _is_shutting_down or _sfx_volume <= 0.001 or _master_volume <= 0.001:
		return
	if not _streams.has(stream_key):
		return
	var stream_res: AudioStream = _streams[stream_key] as AudioStream
	if stream_res == null:
		return

	var player: AudioStreamPlayer = _acquire_2d_player()
	if not is_instance_valid(player):
		return

	var master_scale: float = 1.0 if AudioServer.get_bus_count() > 0 else _master_volume
	var base_db: float = _linear_to_safe_db(_sfx_volume * master_scale)
	var duck_db: float = -3.5 * _current_suppression if apply_suppression_duck else 0.0

	player.stop()
	player.stream = stream_res
	player.pitch_scale = clampf(pitch, 0.5, 2.0)
	player.volume_db = clampf(base_db + gain_db + duck_db, SILENT_DB, 4.0)
	player.play(0.0)


func _linear_to_safe_db(linear_val: float) -> float:
	if linear_val <= 0.0005:
		return SILENT_DB
	return clampf(linear_to_db(linear_val), SILENT_DB, 6.0)


# --- QA & Telemetry Helpers ---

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
