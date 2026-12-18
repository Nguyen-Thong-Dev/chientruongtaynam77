class_name MotionBriefingPlayer
extends Control

# Tier-2 Call of Duty 2.5D Parallax & Animated Indochina Tactical Map Briefing Player.
# 100% zero emoji/dingbat -- pure VectorIconDrawer batched geometry & CanvasItem drawing.
# Safe-area compliant across 1280x720 (16:9) and iPhone 19.5:9 Dynamic Island viewports.
# Enforces DEVICE_ID_EMULATION touch/mouse guard and fades briefing music to 0% (-80 dB) before combat.

signal briefing_finished(briefing_id: String, skipped: bool)

const MIN_SAFE_PAD_X: float = 28.0
const MIN_SAFE_PAD_Y: float = 16.0
const MIN_SAFE_PAD_BOTTOM: float = 18.0
const PLATE_FADE_SEC: float = 0.85
const TYPEWRITER_CPS: float = 30.0
const TELEX_TICK_INTERVAL_SEC: float = 0.075

const COL_PARCHMENT_DARK: Color = Color(0.082, 0.086, 0.070, 1.0)
const COL_PARCHMENT_MID: Color = Color(0.118, 0.120, 0.096, 1.0)
const COL_GRID: Color = Color(0.56, 0.54, 0.42, 0.13)
const COL_CONTOUR: Color = Color(0.52, 0.50, 0.38, 0.17)
const COL_BORDER_LINE: Color = Color(0.86, 0.72, 0.46, 0.52)
const COL_AMBER: Color = Color(0.95, 0.56, 0.16, 1.0)
const COL_GOLD: Color = Color(0.98, 0.80, 0.28, 1.0)
const COL_CRIMSON: Color = Color(0.90, 0.24, 0.20, 1.0)
const COL_TEXT: Color = Color(0.94, 0.92, 0.86, 1.0)
const COL_TEXT_DIM: Color = Color(0.76, 0.75, 0.68, 0.84)
const COL_SUB_BG: Color = Color(0.047, 0.063, 0.078, 0.76)

# Stylized 1970s Vietnam-Cambodia Southwest Border contour in normalized map UVs (0..1)
const BORDER_POLY_UV: Array[Vector2] = [
	Vector2(0.18, 0.86),
	Vector2(0.24, 0.76),
	Vector2(0.31, 0.70),
	Vector2(0.36, 0.62),
	Vector2(0.42, 0.57),
	Vector2(0.49, 0.52),
	Vector2(0.54, 0.45),
	Vector2(0.59, 0.39),
	Vector2(0.65, 0.34),
	Vector2(0.71, 0.25),
	Vector2(0.78, 0.17),
]

const MAP_LANDMARKS: Array[Dictionary] = [
	{"uv": Vector2(0.57, 0.40), "label": "XA MAT (11.57N 105.87E)", "primary": true},
	{"uv": Vector2(0.52, 0.48), "label": "LO GO - TAN BIEN", "primary": false},
	{"uv": Vector2(0.48, 0.57), "label": "BEN SOI - VAM CO DONG", "primary": false},
	{"uv": Vector2(0.33, 0.69), "label": "BA CHUC - AN GIANG", "primary": false},
	{"uv": Vector2(0.22, 0.82), "label": "PHU QUOC / KIEN GIANG", "primary": false},
	{"uv": Vector2(0.37, 0.30), "label": "PHNOM PENH", "primary": false},
]


class TacticalMapCanvas extends Control:
	var owner_player: MotionBriefingPlayer = null

	func _draw() -> void:
		if owner_player != null:
			owner_player._draw_tactical_map(self)


class ParallaxPlateCanvas extends Control:
	var owner_player: MotionBriefingPlayer = null

	func _draw() -> void:
		if owner_player != null:
			owner_player._draw_parallax_plates(self)


class BriefingOverlayCanvas extends Control:
	var owner_player: MotionBriefingPlayer = null

	func _draw() -> void:
		if owner_player != null:
			owner_player._draw_briefing_overlay(self)


var _map_canvas: TacticalMapCanvas = null
var _plate_canvas: ParallaxPlateCanvas = null
var _grain_rect: ColorRect = null
var _grain_mat: ShaderMaterial = null
var _overlay_canvas: BriefingOverlayCanvas = null

# Playback state
var _is_playing: bool = false
var _active_briefing_id: String = ""
var _chapter_id: String = ""
var _duration_sec: float = 20.0
var _elapsed_sec: float = 0.0
var _skippable: bool = true
var _hold_skip_sec: float = GameConstants.CINEMATIC_HOLD_SKIP_SEC
var _fade_music_at_sec: float = -1.0
var _fade_music_duration_sec: float = 1.0
var _asset_pack_chapter_id: String = ""
var _music_fade_started: bool = false
var _is_replay: bool = false

# Loaded briefing content
var _telemetry_lines: Array[String] = []
var _map_arrows: Array[Dictionary] = []
var _plates: Array[Dictionary] = [] # {id, texture, start_sec, end_sec, pan_from, pan_to, zoom_from, zoom_to, rain_intensity}
var _loaded_plate_count: int = 0
var _subtitles: Array[Dictionary] = [] # {start_sec, duration_sec, callsign, speaker, text, color_hex, sfx_key, ptt, fired}
var _active_subtitle: Dictionary = {}
var _current_rain_intensity: float = 0.0
var _typewriter_chars_shown: int = 0
var _telex_tick_accum: float = 0.0

# Safe-area & skip button input state
var _layout_size: Vector2 = Vector2(1280.0, 720.0)
var _ui_scale: float = 1.0
var _safe_left: float = MIN_SAFE_PAD_X
var _safe_right: float = MIN_SAFE_PAD_X
var _safe_top: float = MIN_SAFE_PAD_Y
var _safe_bottom: float = MIN_SAFE_PAD_BOTTOM
var _skip_btn_rect: Rect2 = Rect2()
var _skip_touch_finger: int = -1
var _skip_mouse_held: bool = false
var _skip_key_held: bool = false
var _skip_hold_elapsed: float = 0.0

var _cached_eb: Node = null
var _cached_dlc: Node = null
var _cached_state: Node = null
var _cached_audio: Node = null


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	name = "MotionBriefingPlayer"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	_build_layers()
	_rebuild_metrics()
	if not resized.is_connected(_rebuild_metrics):
		resized.connect(_rebuild_metrics)
	set_process(false)


func _exit_tree() -> void:
	stop_briefing()
	if resized.is_connected(_rebuild_metrics):
		resized.disconnect(_rebuild_metrics)
	if is_instance_valid(_grain_rect):
		_grain_rect.material = null
	_grain_mat = null
	_clear_loaded_data()
	_cached_eb = null
	_cached_dlc = null
	_cached_state = null
	_cached_audio = null


# ==============================================================================
# PUBLIC API
# ==============================================================================

func play_briefing(briefing_data: Dictionary, chapter_id: String = "") -> bool:
	if briefing_data.is_empty():
		return false

	stop_briefing()
	_ensure_layers_built()

	_chapter_id = chapter_id.strip_edges()
	_asset_pack_chapter_id = str(briefing_data.get("asset_pack_chapter_id", "")).strip_edges()
	_active_briefing_id = str(briefing_data.get("id", "briefing_%s" % (_chapter_id if not _chapter_id.is_empty() else "generic"))).strip_edges()
	if _active_briefing_id.is_empty():
		_active_briefing_id = "motion_briefing"

	_skippable = bool(briefing_data.get("skippable", true))
	_hold_skip_sec = maxf(0.25, float(briefing_data.get("hold_skip_sec", GameConstants.CINEMATIC_HOLD_SKIP_SEC)))
	_fade_music_at_sec = float(briefing_data.get("fade_music_at_sec", -1.0))
	_fade_music_duration_sec = maxf(0.15, float(briefing_data.get("fade_music_duration_sec", 1.0)))
	_elapsed_sec = 0.0
	_music_fade_started = false
	_typewriter_chars_shown = 0
	_telex_tick_accum = 0.0
	_skip_hold_elapsed = 0.0
	_skip_touch_finger = -1
	_skip_mouse_held = false
	_skip_key_held = false
	_active_subtitle = {}
	_current_rain_intensity = 0.0
	_is_replay = _check_is_chapter_replay(_chapter_id)

	# Load telemetry lines
	_telemetry_lines.clear()
	var raw_tel: Variant = briefing_data.get("telemetry_lines", [])
	if raw_tel is Array:
		for line_v in (raw_tel as Array):
			var s_line: String = str(line_v).strip_edges()
			if not s_line.is_empty():
				_telemetry_lines.append(s_line)

	# Load operational map arrows
	_map_arrows.clear()
	var raw_arrows: Variant = briefing_data.get("map_arrows", [])
	if raw_arrows is Array:
		for arr_v in (raw_arrows as Array):
			if not (arr_v is Dictionary):
				continue
			var ad: Dictionary = arr_v as Dictionary
			_map_arrows.append({
				"start_sec": float(ad.get("start_sec", 0.0)),
				"end_sec": float(ad.get("end_sec", 12.0)),
				"from_uv": _parse_vec2(ad.get("from_uv", [0.35, 0.35]), Vector2(0.35, 0.35)),
				"to_uv": _parse_vec2(ad.get("to_uv", [0.57, 0.40]), Vector2(0.57, 0.40)),
				"color": Color.from_string(str(ad.get("color_hex", "#D83A2E")), COL_CRIMSON),
				"label": str(ad.get("label", "")).strip_edges(),
			})

	# Load 2.5D Ken Burns Parallax plates via DLCManager with graceful offline Base .ipa fallback
	_plates.clear()
	_loaded_plate_count = 0
	var max_end: float = 0.0
	var raw_plates: Variant = briefing_data.get("plates", [])
	if raw_plates is Array:
		for p_v in (raw_plates as Array):
			if not (p_v is Dictionary):
				continue
			var pd: Dictionary = p_v as Dictionary
			var rel_path: String = str(pd.get("asset_rel_path", "")).strip_edges()
			var tex: Texture2D = _resolve_and_load_plate_texture(rel_path, _chapter_id)
			if tex != null:
				_loaded_plate_count += 1
			var s_sec: float = float(pd.get("start_sec", 0.0))
			var e_sec: float = maxf(s_sec + 1.0, float(pd.get("end_sec", s_sec + 6.0)))
			max_end = maxf(max_end, e_sec)
			_plates.append({
				"id": str(pd.get("id", "plate_%d" % _plates.size())),
				"texture": tex,
				"start_sec": s_sec,
				"end_sec": e_sec,
				"pan_from": _parse_vec2(pd.get("pan_from", [0.0, 0.0]), Vector2.ZERO),
				"pan_to": _parse_vec2(pd.get("pan_to", [0.0, 0.0]), Vector2.ZERO),
				"zoom_from": clampf(float(pd.get("zoom_from", 1.0)), 1.0, 1.45),
				"zoom_to": clampf(float(pd.get("zoom_to", 1.08)), 1.0, 1.45),
				"rain_intensity": clampf(float(pd.get("rain_intensity", 0.0)), 0.0, 1.0),
			})

	# Load color-coded subtitle cues
	_subtitles.clear()
	var raw_subs: Variant = briefing_data.get("subtitles", [])
	if raw_subs is Array:
		for sub_v in (raw_subs as Array):
			if not (sub_v is Dictionary):
				continue
			var sd: Dictionary = sub_v as Dictionary
			var cs_raw: String = str(sd.get("callsign", "")).strip_edges()
			var cs_key: String = cs_raw.to_upper()
			var default_hex: String = str(GameConstants.SUBTITLE_SPEAKER_COLORS.get(cs_key, "#E8E4D8"))
			var hex_str: String = str(sd.get("color_hex", default_hex)).strip_edges()
			if hex_str.is_empty():
				hex_str = default_hex
			var st_s: float = float(sd.get("start_sec", 0.0))
			var dur_s: float = maxf(1.2, float(sd.get("duration_sec", 4.0)))
			max_end = maxf(max_end, st_s + dur_s)
			_subtitles.append({
				"start_sec": st_s,
				"duration_sec": dur_s,
				"callsign": cs_raw,
				"speaker": str(sd.get("speaker", cs_raw)).strip_edges(),
				"text": str(sd.get("text", "")).strip_edges(),
				"color_hex": hex_str,
				"color": Color.from_string(hex_str, COL_TEXT),
				"sfx_key": str(sd.get("sfx_key", "")).strip_edges(),
				"ptt": bool(sd.get("ptt", false)),
				"fired": false,
			})

	var explicit_dur: float = float(briefing_data.get("duration_sec", 0.0))
	_duration_sec = explicit_dur if explicit_dur > 0.5 else maxf(max_end + 1.0, 12.0)

	# Bind 35mm archival film grain shader
	var sh_path: String = str(briefing_data.get("shader_path", GameConstants.FILM_GRAIN_BRIEFING_SHADER_PATH)).strip_edges()
	if sh_path.is_empty():
		sh_path = GameConstants.FILM_GRAIN_BRIEFING_SHADER_PATH
	_apply_grain_shader(sh_path)

	_is_playing = true
	visible = true
	_rebuild_metrics()
	set_process(true)

	# Start warm atmospheric briefing music (strictly silenced to 0% before combat resumes)
	var au: Node = _audio()
	if au != null and au.has_method("set_cinematic_music_active"):
		au.call("set_cinematic_music_active", true, 0.75)

	var eb: Node = _eb()
	if eb != null and eb.has_signal("motion_briefing_started"):
		eb.emit_signal("motion_briefing_started", _active_briefing_id)

	_redraw_all()
	return true


func skip_briefing() -> void:
	if not _is_playing:
		return
	_finish_briefing(true)


func stop_briefing() -> void:
	if not _is_playing and not visible:
		return
	_is_playing = false
	visible = false
	set_process(false)
	_skip_touch_finger = -1
	_skip_mouse_held = false
	_skip_key_held = false
	_skip_hold_elapsed = 0.0
	_active_subtitle = {}
	_music_fade_started = false
	var au: Node = _audio()
	if au != null and au.has_method("set_cinematic_music_active"):
		au.call("set_cinematic_music_active", false, 0.0)
	_clear_loaded_data()


func is_playing() -> bool:
	return _is_playing


func get_active_briefing_id() -> String:
	return _active_briefing_id if _is_playing else ""


func get_loaded_plate_count() -> int:
	return _loaded_plate_count


func get_elapsed_sec() -> float:
	return _elapsed_sec


func get_skip_button_rect() -> Rect2:
	return _skip_btn_rect


# ==============================================================================
# FRAME UPDATE & LIFECYCLE
# ==============================================================================

func _process(delta: float) -> void:
	if not _is_playing:
		return

	var dt: float = clampf(delta, 0.0, 0.1)
	_elapsed_sec += dt

	# Fade briefing music strictly to 0% (-80 dB) ahead of completion so combat is 100% Zero-Battle-Music
	var fade_trigger_sec: float = _fade_music_at_sec if _fade_music_at_sec >= 0.0 else maxf(0.0, _duration_sec - 1.15)
	if not _music_fade_started and _elapsed_sec >= fade_trigger_sec:
		_music_fade_started = true
		var au_fade: Node = _audio()
		if au_fade != null and au_fade.has_method("set_cinematic_music_active"):
			au_fade.call("set_cinematic_music_active", false, _fade_music_duration_sec)

	# Advance typewriter military telemetry + crisp telex ticks
	_update_typewriter(dt)

	# Update subtitle cues & diegetic real SFX
	_update_subtitles()

	# Smoothly blend active plate rain intensity into film_grain_briefing.gdshader
	var target_rain: float = _sample_target_rain_intensity()
	_current_rain_intensity = move_toward(_current_rain_intensity, target_rain, dt * 1.4)
	_push_grain_uniforms()

	# Update Hold-to-Skip progress
	if _skippable:
		var holding: bool = (_skip_touch_finger != -1) or _skip_mouse_held or _skip_key_held
		if holding:
			_skip_hold_elapsed += dt
			if _skip_hold_elapsed >= _hold_skip_sec:
				_finish_briefing(true)
				return
		else:
			_skip_hold_elapsed = maxf(0.0, _skip_hold_elapsed - dt * 3.0)

	if _elapsed_sec >= _duration_sec:
		_finish_briefing(false)
		return

	_redraw_all()


func _finish_briefing(skipped: bool) -> void:
	if not _is_playing:
		return
	var done_id: String = _active_briefing_id
	_is_playing = false
	visible = false
	set_process(false)
	_skip_touch_finger = -1
	_skip_mouse_held = false
	_skip_key_held = false
	_skip_hold_elapsed = 0.0
	_active_subtitle = {}

	# Guarantee briefing music is silenced to 0% (-80 dB) BEFORE briefing_finished emits!
	var au: Node = _audio()
	if au != null and au.has_method("set_cinematic_music_active"):
		au.call("set_cinematic_music_active", false, 0.0)

	_clear_loaded_data()

	var eb: Node = _eb()
	if eb != null and eb.has_signal("motion_briefing_finished"):
		eb.emit_signal("motion_briefing_finished", done_id, skipped)

	briefing_finished.emit(done_id, skipped)


func _update_typewriter(dt: float) -> void:
	if _telemetry_lines.is_empty():
		return
	var total_chars: int = 0
	for ln in _telemetry_lines:
		total_chars += ln.length()
	var target_chars: int = mini(total_chars, int(floor(_elapsed_sec * TYPEWRITER_CPS)))
	if target_chars > _typewriter_chars_shown:
		_typewriter_chars_shown = target_chars
		_telex_tick_accum += dt
		if _telex_tick_accum >= TELEX_TICK_INTERVAL_SEC:
			_telex_tick_accum = 0.0
			var au: Node = _audio()
			if au != null and au.has_method("play_cinematic_sfx"):
				au.call("play_cinematic_sfx", "telex_tick")
	else:
		_telex_tick_accum = minf(_telex_tick_accum + dt, TELEX_TICK_INTERVAL_SEC)


func _update_subtitles() -> void:
	var found_active: Dictionary = {}
	var au: Node = _audio()
	var eb: Node = _eb()
	for i in range(_subtitles.size()):
		var cue: Dictionary = _subtitles[i]
		var s_sec: float = float(cue.get("start_sec", 0.0))
		var dur_s: float = float(cue.get("duration_sec", 4.0))
		if _elapsed_sec >= s_sec and not bool(cue.get("fired", false)):
			cue["fired"] = true
			_subtitles[i] = cue
			if bool(cue.get("ptt", false)) and au != null and au.has_method("play_cinematic_sfx"):
				au.call("play_cinematic_sfx", "prc25_ptt")
			var sfx_k: String = str(cue.get("sfx_key", ""))
			if not sfx_k.is_empty() and au != null and au.has_method("play_cinematic_sfx"):
				au.call("play_cinematic_sfx", sfx_k)
			if eb != null and eb.has_signal("cinematic_subtitle_shown"):
				eb.emit_signal(
					"cinematic_subtitle_shown",
					str(cue.get("callsign", "")),
					str(cue.get("speaker", "")),
					str(cue.get("text", "")),
					str(cue.get("color_hex", "#E8E4D8")),
					dur_s
				)
		if _elapsed_sec >= s_sec and _elapsed_sec <= (s_sec + dur_s):
			found_active = cue
	_active_subtitle = found_active


func _sample_target_rain_intensity() -> float:
	var best_rain: float = 0.16 if _chapter_id == "ch01_xa_mat_1977" else 0.0
	for p in _plates:
		var s_sec: float = float(p.get("start_sec", 0.0))
		var e_sec: float = float(p.get("end_sec", 0.0))
		if _elapsed_sec >= s_sec and _elapsed_sec <= e_sec:
			best_rain = maxf(best_rain, float(p.get("rain_intensity", 0.0)))
	return best_rain


# ==============================================================================
# INPUT HANDLING (100% iOS DEVICE_ID_EMULATION GUARDED)
# ==============================================================================

func _input(event: InputEvent) -> void:
	if not _is_playing or not is_visible_in_tree():
		return
	if (event is InputEventMouseButton or event is InputEventMouseMotion) and event.device == InputEvent.DEVICE_ID_EMULATION:
		return

	var can_instant_tap: bool = _is_replay or (_elapsed_sec >= maxf(0.0, _duration_sec - 2.0))

	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		var is_skip_key: bool = (
			ke.keycode == KEY_SPACE
			or ke.physical_keycode == KEY_SPACE
			or ke.keycode == KEY_ENTER
			or ke.physical_keycode == KEY_ENTER
			or ke.keycode == KEY_KP_ENTER
			or ke.keycode == KEY_ESCAPE
			or ke.physical_keycode == KEY_ESCAPE
		)
		if is_skip_key and _skippable:
			if ke.pressed and not ke.echo:
				if can_instant_tap and (ke.keycode == KEY_SPACE or ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER):
					_mark_viewport_handled()
					skip_briefing()
					return
				_skip_key_held = true
				_mark_viewport_handled()
			elif not ke.pressed:
				_skip_key_held = false
				_mark_viewport_handled()
		return

	if not _skippable:
		return

	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if not is_finite(st.position.x) or not is_finite(st.position.y):
			return
		var local_pt: Vector2 = get_global_transform_with_canvas().affine_inverse() * st.position
		var hit_skip: bool = _skip_btn_rect.grow(10.0 * _ui_scale).has_point(local_pt)
		if st.pressed:
			if hit_skip and _skip_touch_finger == -1:
				_skip_touch_finger = st.index
				_mark_viewport_handled()
		elif st.index == _skip_touch_finger:
			_skip_touch_finger = -1
			if hit_skip and can_instant_tap:
				_mark_viewport_handled()
				skip_briefing()
				return
			_mark_viewport_handled()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if not is_finite(mb.position.x) or not is_finite(mb.position.y):
			return
		var local_pt: Vector2 = get_global_transform_with_canvas().affine_inverse() * mb.position
		var hit_skip: bool = _skip_btn_rect.grow(10.0 * _ui_scale).has_point(local_pt)
		if mb.pressed:
			if hit_skip:
				_skip_mouse_held = true
				_mark_viewport_handled()
		elif _skip_mouse_held:
			_skip_mouse_held = false
			if hit_skip and can_instant_tap:
				_mark_viewport_handled()
				skip_briefing()
				return
			_mark_viewport_handled()


func _mark_viewport_handled() -> void:
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.set_input_as_handled()


# ==============================================================================
# LAYER CONSTRUCTION & SAFE-AREA METRICS
# ==============================================================================

func _ensure_layers_built() -> void:
	if is_instance_valid(_map_canvas):
		return
	_build_layers()


func _build_layers() -> void:
	_map_canvas = TacticalMapCanvas.new()
	_map_canvas.name = "IndochinaTacticalMap"
	_map_canvas.owner_player = self
	_map_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_map_canvas)

	_plate_canvas = ParallaxPlateCanvas.new()
	_plate_canvas.name = "KenBurnsParallaxPlates"
	_plate_canvas.owner_player = self
	_plate_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_plate_canvas.clip_contents = true
	_plate_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_plate_canvas)

	_grain_rect = ColorRect.new()
	_grain_rect.name = "ArchivalFilmGrainOverlay"
	_grain_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_grain_rect.color = Color(1.0, 1.0, 1.0, 1.0)
	_grain_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_grain_rect)

	_overlay_canvas = BriefingOverlayCanvas.new()
	_overlay_canvas.name = "BriefingHUDAndSubtitles"
	_overlay_canvas.owner_player = self
	_overlay_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay_canvas)


func _apply_grain_shader(shader_path: String) -> void:
	if not is_instance_valid(_grain_rect):
		return
	if ResourceLoader.exists(shader_path):
		var sh: Shader = load(shader_path) as Shader
		if sh != null:
			if _grain_mat == null or _grain_mat.shader != sh:
				_grain_mat = ShaderMaterial.new()
				_grain_mat.shader = sh
			_grain_rect.material = _grain_mat
			_grain_rect.color = Color(1.0, 1.0, 1.0, 1.0)
			_push_grain_uniforms()
			return
	_grain_rect.material = null
	_grain_mat = null
	_grain_rect.color = Color(0.0, 0.0, 0.0, 0.0)


func _push_grain_uniforms() -> void:
	if _grain_mat == null:
		return
	_grain_mat.set_shader_parameter("u_time", _elapsed_sec)
	_grain_mat.set_shader_parameter("u_grain_strength", 0.16)
	_grain_mat.set_shader_parameter("u_vignette_strength", 0.56)
	_grain_mat.set_shader_parameter("u_rain_intensity", clampf(_current_rain_intensity, 0.0, 1.0))


func _get_effective_size() -> Vector2:
	if size.x >= 64.0 and size.y >= 64.0:
		return size
	if is_inside_tree():
		var vr: Vector2 = get_viewport_rect().size
		if vr.x >= 64.0 and vr.y >= 64.0:
			return vr
	return Vector2(1280.0, 720.0)


func _rebuild_metrics() -> void:
	var vp: Vector2 = _get_effective_size()
	_layout_size = vp
	_ui_scale = clampf(minf(vp.x / 1280.0, vp.y / 720.0), 0.74, 1.30)

	_safe_left = MIN_SAFE_PAD_X
	_safe_right = MIN_SAFE_PAD_X
	_safe_top = MIN_SAFE_PAD_Y
	_safe_bottom = MIN_SAFE_PAD_BOTTOM

	var win_sz: Vector2i = DisplayServer.window_get_size()
	var safe_r: Rect2i = DisplayServer.get_display_safe_area()
	if win_sz.x > 0 and win_sz.y > 0 and safe_r.size.x > 0 and safe_r.size.y > 0:
		var win_p: Vector2i = DisplayServer.window_get_position()
		var sx: float = vp.x / float(win_sz.x)
		var sy: float = vp.y / float(win_sz.y)
		_safe_left = clampf(maxf(MIN_SAFE_PAD_X, float(maxi(0, safe_r.position.x - win_p.x)) * sx + 12.0), MIN_SAFE_PAD_X, vp.x * 0.14)
		_safe_right = clampf(maxf(MIN_SAFE_PAD_X, float(maxi(0, (win_p.x + win_sz.x) - (safe_r.position.x + safe_r.size.x))) * sx + 12.0), MIN_SAFE_PAD_X, vp.x * 0.14)
		_safe_top = clampf(maxf(MIN_SAFE_PAD_Y, float(maxi(0, safe_r.position.y - win_p.y)) * sy + 6.0), MIN_SAFE_PAD_Y, vp.y * 0.12)
		_safe_bottom = clampf(maxf(MIN_SAFE_PAD_BOTTOM, float(maxi(0, (win_p.y + win_sz.y) - (safe_r.position.y + safe_r.size.y))) * sy + 8.0), MIN_SAFE_PAD_BOTTOM, vp.y * 0.14)

	var s: float = _ui_scale
	var btn_w: float = 196.0 * s
	var btn_h: float = 34.0 * s
	_skip_btn_rect = Rect2(
		vp.x - _safe_right - btn_w,
		vp.y - _safe_bottom - btn_h,
		btn_w,
		btn_h
	)
	_redraw_all()


func _redraw_all() -> void:
	if is_instance_valid(_map_canvas):
		_map_canvas.queue_redraw()
	if is_instance_valid(_plate_canvas):
		_plate_canvas.queue_redraw()
	if is_instance_valid(_overlay_canvas):
		_overlay_canvas.queue_redraw()


# ==============================================================================
# RENDER PASS 1: ANIMATED INDOCHINA BORDER TACTICAL MAP (0 EMOJIS)
# ==============================================================================

func _draw_tactical_map(canvas: Control) -> void:
	var vp: Vector2 = _get_effective_size()
	var s: float = _ui_scale
	var font: Font = ThemeDB.fallback_font
	if vp.x < 16.0 or vp.y < 16.0:
		return

	# Subtle cartographic zoom & slow drift over time
	var t_norm: float = clampf(_elapsed_sec / maxf(_duration_sec, 1.0), 0.0, 1.0)
	var map_zoom: float = lerpf(1.0, 1.12, t_norm)
	var drift: Vector2 = Vector2(lerpf(-10.0, 14.0, t_norm) * s, lerpf(6.0, -8.0, t_norm) * s)
	var center: Vector2 = vp * 0.5

	VectorIconDrawer.begin_batch()

	# Base aged military parchment slate
	VectorIconDrawer.batch_rect_filled(Rect2(Vector2.ZERO, vp), COL_PARCHMENT_DARK)
	VectorIconDrawer.batch_rect_filled(Rect2(vp * 0.08, vp * 0.84), Color(COL_PARCHMENT_MID.r, COL_PARCHMENT_MID.g, COL_PARCHMENT_MID.b, 0.55))

	# Cartographic lat/lon graticule grid
	var grid_step: float = 56.0 * s
	var gx: float = fposmod(drift.x, grid_step)
	while gx < vp.x:
		VectorIconDrawer.batch_line(Vector2(gx, 0.0), Vector2(gx, vp.y), COL_GRID, 1.5)
		gx += grid_step
	var gy: float = fposmod(drift.y, grid_step)
	while gy < vp.y:
		VectorIconDrawer.batch_line(Vector2(0.0, gy), Vector2(vp.x, gy), COL_GRID, 1.5)
		gy += grid_step

	# Topographic elevation contour rings (Tay Ninh plains + Nui Ba Den massif SE)
	var hill_centers: Array[Vector2] = [
		_map_uv_to_px(Vector2(0.64, 0.49), vp, center, map_zoom, drift),
		_map_uv_to_px(Vector2(0.32, 0.72), vp, center, map_zoom, drift),
		_map_uv_to_px(Vector2(0.56, 0.39), vp, center, map_zoom, drift),
	]
	for hc in hill_centers:
		for ring_i in range(1, 5):
			VectorIconDrawer.batch_arc(hc, float(ring_i) * 32.0 * s, 0.0, TAU, 24, COL_CONTOUR, 1.5)

	# Stylized 1977 Vietnam-Cambodia Southwest Border polyline
	var border_pts: PackedVector2Array = PackedVector2Array()
	for uv in BORDER_POLY_UV:
		border_pts.append(_map_uv_to_px(uv, vp, center, map_zoom, drift))
	if border_pts.size() >= 2:
		VectorIconDrawer.batch_polyline(border_pts, Color(0.04, 0.04, 0.03, 0.65), 6.0 * s)
		VectorIconDrawer.batch_polyline(border_pts, COL_BORDER_LINE, 2.2 * s)

	# Landmark reference pins
	var text_cmds: Array[Dictionary] = []
	var fs_lm: int = maxi(9, int(round(10.0 * s)))
	for lm in MAP_LANDMARKS:
		var lp: Vector2 = _map_uv_to_px(lm["uv"] as Vector2, vp, center, map_zoom, drift)
		var is_prim: bool = bool(lm.get("primary", false))
		var pin_col: Color = COL_GOLD if is_prim else Color(0.84, 0.80, 0.68, 0.72)
		VectorIconDrawer.batch_circle(lp, (4.2 if is_prim else 2.8) * s, pin_col, 12)
		if is_prim:
			var pulse_r: float = (10.0 + 4.5 * (0.5 + 0.5 * sin(_elapsed_sec * 4.5))) * s
			VectorIconDrawer.batch_arc(lp, pulse_r, 0.0, TAU, 20, Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.75), 1.6)
		text_cmds.append({"pos": lp + Vector2(8.0 * s, 3.5 * s), "text": str(lm.get("label", "")), "size": fs_lm, "color": pin_col})

	# Animated operational arrows from map_arrows[]
	var fs_arr: int = maxi(9, int(round(10.5 * s)))
	for arrow in _map_arrows:
		var a_start: float = float(arrow.get("start_sec", 0.0))
		var a_end: float = float(arrow.get("end_sec", 12.0))
		if _elapsed_sec < a_start or _elapsed_sec > a_end + 1.5:
			continue
		var fade_out: float = 1.0 if _elapsed_sec <= a_end else clampf(1.0 - (_elapsed_sec - a_end) / 1.5, 0.0, 1.0)
		var grow_dur: float = clampf((a_end - a_start) * 0.42, 0.5, 2.0)
		var prog: float = clampf((_elapsed_sec - a_start) / grow_dur, 0.0, 1.0)
		var ease_p: float = 1.0 - pow(1.0 - prog, 2.2)

		var p0: Vector2 = _map_uv_to_px(arrow["from_uv"] as Vector2, vp, center, map_zoom, drift)
		var p1: Vector2 = _map_uv_to_px(arrow["to_uv"] as Vector2, vp, center, map_zoom, drift)
		var cur_tip: Vector2 = p0.lerp(p1, ease_p)
		var acol: Color = arrow["color"] as Color
		acol.a *= fade_out

		# Curved operational thrust vector
		var delta_v: Vector2 = p1 - p0
		var perp: Vector2 = Vector2(-delta_v.y, delta_v.x).normalized() * (delta_v.length() * 0.08)
		var ctrl_p: Vector2 = (p0 + p1) * 0.5 + perp
		var curve_pts: PackedVector2Array = PackedVector2Array()
		var segs: int = 12
		for si in range(segs + 1):
			var st: float = (float(si) / float(segs)) * ease_p
			var omt: float = 1.0 - st
			var q: Vector2 = omt * omt * p0 + 2.0 * omt * st * ctrl_p + st * st * p1
			curve_pts.append(q)
		if curve_pts.size() >= 2:
			VectorIconDrawer.batch_polyline(curve_pts, Color(0.03, 0.03, 0.02, 0.55 * fade_out), 5.0 * s)
			VectorIconDrawer.batch_polyline(curve_pts, acol, 2.8 * s)
			var last_dir: Vector2 = (curve_pts[curve_pts.size() - 1] - curve_pts[curve_pts.size() - 2]).normalized()
			if last_dir.length_squared() > 0.01:
				var tip_p: Vector2 = curve_pts[curve_pts.size() - 1]
				var right_p: Vector2 = Vector2(-last_dir.y, last_dir.x)
				var head_len: float = 11.0 * s
				var head_w: float = 6.2 * s
				VectorIconDrawer.batch_polygon(PackedVector2Array([
					tip_p + last_dir * (3.0 * s),
					tip_p - last_dir * head_len + right_p * head_w,
					tip_p - last_dir * head_len - right_p * head_w,
				]), acol)

		# Pulsing crosshair ping at target destination once arrow nears arrival
		if ease_p > 0.72:
			var ring_p: float = 0.5 + 0.5 * sin(_elapsed_sec * 6.5)
			var pr: float = (9.0 + 4.0 * ring_p) * s
			VectorIconDrawer.batch_arc(p1, pr, 0.0, TAU, 18, Color(acol.r, acol.g, acol.b, 0.85 * fade_out), 1.6)
			VectorIconDrawer.batch_line(p1 - Vector2(pr + 4.0 * s, 0.0), p1 - Vector2(4.0 * s, 0.0), acol, 1.5)
			VectorIconDrawer.batch_line(p1 + Vector2(4.0 * s, 0.0), p1 + Vector2(pr + 4.0 * s, 0.0), acol, 1.5)
			VectorIconDrawer.batch_line(p1 - Vector2(0.0, pr + 4.0 * s), p1 - Vector2(0.0, 4.0 * s), acol, 1.5)
			VectorIconDrawer.batch_line(p1 + Vector2(0.0, 4.0 * s), p1 + Vector2(0.0, pr + 4.0 * s), acol, 1.5)

		var albl: String = str(arrow.get("label", ""))
		if not albl.is_empty() and font != null:
			var mid_p: Vector2 = cur_tip + Vector2(10.0 * s, -8.0 * s)
			var tw: float = font.get_string_size(albl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_arr).x
			var tag_r: Rect2 = Rect2(mid_p.x - 4.0 * s, mid_p.y - 12.0 * s, tw + 8.0 * s, 16.0 * s)
			VectorIconDrawer.batch_rect_filled(tag_r, Color(0.04, 0.05, 0.04, 0.72 * fade_out))
			VectorIconDrawer.batch_rect_outline(tag_r, Color(acol.r, acol.g, acol.b, 0.75 * fade_out), 1.5)
			text_cmds.append({"pos": Vector2(mid_p.x, mid_p.y), "text": albl, "size": fs_arr, "color": Color(COL_TEXT.r, COL_TEXT.g, COL_TEXT.b, fade_out)})

	# Cartographic compass rose in top-right safe area
	var comp_c: Vector2 = Vector2(vp.x - _safe_right - 34.0 * s, _safe_top + 66.0 * s)
	var comp_r: float = 20.0 * s
	VectorIconDrawer.batch_arc(comp_c, comp_r, 0.0, TAU, 20, Color(COL_BORDER_LINE.r, COL_BORDER_LINE.g, COL_BORDER_LINE.b, 0.65), 1.5)
	VectorIconDrawer.batch_polygon(PackedVector2Array([
		comp_c + Vector2(0.0, -comp_r * 0.92),
		comp_c + Vector2(4.2 * s, 0.0),
		comp_c + Vector2(-4.2 * s, 0.0),
	]), COL_AMBER)
	VectorIconDrawer.batch_polygon(PackedVector2Array([
		comp_c + Vector2(0.0, comp_r * 0.92),
		comp_c + Vector2(3.8 * s, 0.0),
		comp_c + Vector2(-3.8 * s, 0.0),
	]), Color(0.66, 0.64, 0.54, 0.65))
	text_cmds.append({"pos": comp_c + Vector2(-4.5 * s, -comp_r - 5.0 * s), "text": "B", "size": fs_lm, "color": COL_GOLD})

	VectorIconDrawer.flush_batch(canvas)

	if font != null:
		for tc in text_cmds:
			canvas.draw_string(font, tc["pos"] as Vector2, str(tc["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(tc["size"]), tc["color"] as Color)


func _map_uv_to_px(uv: Vector2, vp: Vector2, center: Vector2, zoom: float, drift: Vector2) -> Vector2:
	var raw: Vector2 = Vector2(uv.x * vp.x, uv.y * vp.y)
	return center + (raw - center) * zoom + drift


# ==============================================================================
# RENDER PASS 2: 2.5D KEN BURNS PARALLAX PLATES
# ==============================================================================

func _draw_parallax_plates(canvas: Control) -> void:
	var vp: Vector2 = _get_effective_size()
	if vp.x < 16.0 or vp.y < 16.0 or _plates.is_empty():
		return

	for p in _plates:
		var tex: Texture2D = p.get("texture", null) as Texture2D
		if tex == null:
			continue
		var s_sec: float = float(p.get("start_sec", 0.0))
		var e_sec: float = float(p.get("end_sec", 0.0))
		if _elapsed_sec < s_sec - 0.05 or _elapsed_sec > e_sec + PLATE_FADE_SEC:
			continue

		var fade_in: float = clampf((_elapsed_sec - s_sec) / PLATE_FADE_SEC, 0.0, 1.0)
		var fade_out: float = 1.0
		if _elapsed_sec > e_sec - PLATE_FADE_SEC:
			fade_out = clampf((e_sec - _elapsed_sec) / PLATE_FADE_SEC, 0.0, 1.0)
		var alpha: float = minf(fade_in, fade_out)
		if alpha <= 0.005:
			continue

		var dur: float = maxf(e_sec - s_sec, 0.1)
		var t: float = clampf((_elapsed_sec - s_sec) / dur, 0.0, 1.0)
		var zoom: float = lerpf(float(p.get("zoom_from", 1.0)), float(p.get("zoom_to", 1.08)), t)
		var pan: Vector2 = (p.get("pan_from", Vector2.ZERO) as Vector2).lerp(p.get("pan_to", Vector2.ZERO) as Vector2, t)

		var tex_sz: Vector2 = tex.get_size()
		if tex_sz.x <= 1.0 or tex_sz.y <= 1.0:
			continue
		var cover_scale: float = maxf(vp.x / tex_sz.x, vp.y / tex_sz.y) * zoom
		var draw_sz: Vector2 = tex_sz * cover_scale
		var max_pan_x: float = maxf((draw_sz.x - vp.x) * 0.45, vp.x * 0.06)
		var max_pan_y: float = maxf((draw_sz.y - vp.y) * 0.45, vp.y * 0.06)
		var offset: Vector2 = Vector2(clampf(pan.x, -1.0, 1.0) * max_pan_x, clampf(pan.y, -1.0, 1.0) * max_pan_y)
		var draw_pos: Vector2 = (vp - draw_sz) * 0.5 + offset

		canvas.draw_texture_rect(tex, Rect2(draw_pos, draw_sz), false, Color(0.95, 0.93, 0.88, alpha))


# ==============================================================================
# RENDER PASS 3: LETTERBOX, TYPEWRITER TELEMETRY, SUBTITLES & HOLD-TO-SKIP
# ==============================================================================

func _draw_briefing_overlay(canvas: Control) -> void:
	var vp: Vector2 = _get_effective_size()
	var s: float = _ui_scale
	var font: Font = ThemeDB.fallback_font
	if font == null or vp.x < 16.0 or vp.y < 16.0:
		return

	var text_cmds: Array[Dictionary] = []
	VectorIconDrawer.begin_batch()

	# Subtle cinematic top & bottom archival bars
	var bar_h: float = clampf(vp.y * 0.065, 34.0 * s, 54.0 * s)
	VectorIconDrawer.batch_rect_filled(Rect2(0.0, 0.0, vp.x, bar_h), Color(0.02, 0.025, 0.022, 0.88))
	VectorIconDrawer.batch_rect_filled(Rect2(0.0, vp.y - bar_h, vp.x, bar_h), Color(0.02, 0.025, 0.022, 0.88))
	VectorIconDrawer.batch_rect_filled(Rect2(0.0, bar_h - 1.5, vp.x, 1.5), Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.46))

	# Top-left Typewriter-stamped Military Telemetry
	if not _telemetry_lines.is_empty():
		var fs_tel: int = maxi(10, int(round(12.0 * s)))
		var tel_x: float = _safe_left + 4.0 * s
		var tel_y: float = maxf(bar_h + 14.0 * s, _safe_top + 42.0 * s)
		var chars_left: int = _typewriter_chars_shown
		var line_h: float = 18.0 * s
		var shown_lines: Array[String] = []
		var max_w: float = 0.0
		for ln in _telemetry_lines:
			if chars_left <= 0:
				break
			var take: int = mini(chars_left, ln.length())
			var part: String = ln.substr(0, take)
			shown_lines.append(part)
			max_w = maxf(max_w, font.get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_tel).x)
			chars_left -= ln.length()

		if not shown_lines.is_empty():
			var box_w: float = minf(max_w + 30.0 * s, vp.x - _safe_left - _safe_right - 90.0 * s)
			var box_h: float = float(shown_lines.size()) * line_h + 14.0 * s
			var tel_rect: Rect2 = Rect2(tel_x, tel_y, box_w, box_h)
			VectorIconDrawer.batch_rect_filled(tel_rect, Color(0.04, 0.05, 0.04, 0.72))
			VectorIconDrawer.batch_rect_filled(Rect2(tel_rect.position.x, tel_rect.position.y, 3.0 * s, box_h), COL_AMBER)
			for li in range(shown_lines.size()):
				var ly: float = tel_rect.position.y + 18.0 * s + float(li) * line_h
				var col_ln: Color = COL_GOLD if li == 0 else COL_TEXT
				text_cmds.append({"pos": Vector2(tel_rect.position.x + 12.0 * s, ly), "text": shown_lines[li], "size": fs_tel, "color": col_ln})
			# Blinking rectangular military telex cursor (zero forbidden Unicode block glyphs)
			if int(floor(_elapsed_sec * 3.0)) % 2 == 0:
				var last_str: String = shown_lines[shown_lines.size() - 1]
				var last_w: float = font.get_string_size(last_str, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_tel).x
				var cur_x: float = minf(tel_rect.position.x + 14.0 * s + last_w, tel_rect.end.x - 10.0 * s)
				var cur_y: float = tel_rect.position.y + 7.5 * s + float(shown_lines.size() - 1) * line_h
				VectorIconDrawer.batch_rect_filled(Rect2(cur_x, cur_y, 6.5 * s, 12.0 * s), COL_GOLD)

	# Bottom-center Color-Coded Vietnamese Subtitles (strictly clear of Hold-to-Skip button on 1280x720 & 19.5:9)
	if not _active_subtitle.is_empty():
		var sub_txt: String = str(_active_subtitle.get("text", ""))
		if not sub_txt.is_empty():
			var cs_lbl: String = _format_speaker_callsign(str(_active_subtitle.get("callsign", "")))
			var spk_col: Color = _active_subtitle.get("color", COL_TEXT) as Color
			var fs_sub: int = maxi(12, int(round(14.0 * s)))
			var max_sub_w: float = minf(vp.x - _safe_left - _safe_right - 230.0 * s, 720.0 * s)
			max_sub_w = maxf(max_sub_w, 300.0 * s)
			var prefix: String = "[%s] " % cs_lbl if not cs_lbl.is_empty() else ""
			var wrapped: PackedStringArray = _wrap_lines(font, prefix + sub_txt, fs_sub, max_sub_w - 28.0 * s, 3)
			var line_step: float = 20.0 * s
			var pill_w: float = 0.0
			for wl in wrapped:
				pill_w = maxf(pill_w, font.get_string_size(wl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_sub).x)
			pill_w = clampf(pill_w + 30.0 * s, 260.0 * s, max_sub_w)
			var pill_h: float = float(wrapped.size()) * line_step + 14.0 * s
			var sub_bottom_y: float = minf(vp.y - bar_h - 10.0 * s, vp.y - _safe_bottom - 44.0 * s)
			var sub_rect: Rect2 = Rect2(vp.x * 0.5 - pill_w * 0.5, sub_bottom_y - pill_h, pill_w, pill_h)

			VectorIconDrawer.batch_rect_filled(sub_rect, COL_SUB_BG)
			VectorIconDrawer.batch_rect_filled(Rect2(sub_rect.position.x, sub_rect.position.y, 3.5 * s, pill_h), spk_col)
			VectorIconDrawer.batch_rect_outline(sub_rect, Color(spk_col.r, spk_col.g, spk_col.b, 0.42), 1.5)

			for wi in range(wrapped.size()):
				var wy: float = sub_rect.position.y + 19.5 * s + float(wi) * line_step
				var line_str: String = wrapped[wi]
				if wi == 0 and not prefix.is_empty() and line_str.begins_with(prefix):
					var pw: float = font.get_string_size(prefix, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_sub).x
					var rest: String = line_str.substr(prefix.length())
					text_cmds.append({"pos": Vector2(sub_rect.position.x + 14.0 * s, wy), "text": prefix, "size": fs_sub, "color": spk_col})
					text_cmds.append({"pos": Vector2(sub_rect.position.x + 14.0 * s + pw, wy), "text": rest, "size": fs_sub, "color": COL_TEXT})
				else:
					text_cmds.append({"pos": Vector2(sub_rect.position.x + 14.0 * s, wy), "text": line_str, "size": fs_sub, "color": COL_TEXT})

	# Bottom-right Hold-to-Skip / Continue Pill
	if _skippable:
		var prog: float = clampf(_skip_hold_elapsed / maxf(_hold_skip_sec, 0.1), 0.0, 1.0)
		var is_ready_tap: bool = _is_replay or (_elapsed_sec >= maxf(0.0, _duration_sec - 2.0))
		var lbl_txt: String = "TIẾP TỤC" if is_ready_tap else "NHẤN GIỮ ĐỂ BỎ QUA"
		var fs_btn: int = maxi(10, int(round(11.5 * s)))
		var tw: float = font.get_string_size(lbl_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fs_btn).x
		var btn_w: float = maxf(tw + 32.0 * s, 178.0 * s)
		var btn_h: float = 32.0 * s
		_skip_btn_rect = Rect2(vp.x - _safe_right - btn_w, vp.y - _safe_bottom - btn_h, btn_w, btn_h)

		VectorIconDrawer.batch_rect_filled(_skip_btn_rect, Color(0.05, 0.06, 0.05, 0.84))
		if prog > 0.005:
			VectorIconDrawer.batch_rect_filled(Rect2(_skip_btn_rect.position, Vector2(_skip_btn_rect.size.x * prog, _skip_btn_rect.size.y)), Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.62))
		var bd_col: Color = COL_GOLD if (prog > 0.01 or is_ready_tap) else Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.72)
		VectorIconDrawer.batch_rect_outline(_skip_btn_rect, bd_col, 1.5)
		text_cmds.append({
			"pos": Vector2(_skip_btn_rect.get_center().x - tw * 0.5, _skip_btn_rect.position.y + btn_h * 0.66),
			"text": lbl_txt,
			"size": fs_btn,
			"color": COL_GOLD if prog > 0.01 else COL_TEXT,
		})

	# Subtle mission progress hairline along very bottom edge
	var total_ratio: float = clampf(_elapsed_sec / maxf(_duration_sec, 0.1), 0.0, 1.0)
	VectorIconDrawer.batch_rect_filled(Rect2(0.0, vp.y - 2.5, vp.x * total_ratio, 2.5), Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.72))

	VectorIconDrawer.flush_batch(canvas)

	for tc in text_cmds:
		canvas.draw_string(font, tc["pos"] as Vector2, str(tc["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(tc["size"]), tc["color"] as Color)


# ==============================================================================
# ASSET RESOLUTION & UTILITIES
# ==============================================================================

func _format_speaker_callsign(raw_callsign: String) -> String:
	var cs: String = raw_callsign.strip_edges()
	if cs.is_empty():
		return ""
	var up: String = cs.to_upper()
	match up:
		"TRUC_BAN":
			return "TRỰC BAN"
		"XA_MAT":
			return "ĐỒN XA MÁT"
		"TRUC_BAN_F5":
			return "TRỰC BAN F5"
		_:
			if up.find("_") != -1:
				return up.replace("_", " ")
			return cs


func _resolve_and_load_plate_texture(rel_path: String, chapter_id: String) -> Texture2D:
	var clean_rel: String = rel_path.strip_edges()
	if clean_rel.is_empty():
		return null

	var resolved: String = ""
	if clean_rel.begins_with("res://"):
		resolved = clean_rel
	else:
		var dlc: Node = _dlc()
		if dlc != null and dlc.has_method("resolve_chapter_pack_asset"):
			var pack_ch: String = _asset_pack_chapter_id if not _asset_pack_chapter_id.is_empty() else chapter_id
			resolved = str(dlc.call("resolve_chapter_pack_asset", pack_ch, clean_rel, "")).strip_edges()
			if resolved.is_empty() and pack_ch != chapter_id and not chapter_id.is_empty():
				resolved = str(dlc.call("resolve_chapter_pack_asset", chapter_id, clean_rel, "")).strip_edges()
			if resolved.is_empty() and (chapter_id == GameConstants.SANDBOX_CHAPTER_ID or chapter_id.is_empty()):
				resolved = str(dlc.call("resolve_chapter_pack_asset", "ch01_xa_mat_1977", clean_rel, "")).strip_edges()

	if resolved.is_empty():
		return null

	if ResourceLoader.exists(resolved):
		var res: Resource = ResourceLoader.load(resolved)
		if res is Texture2D:
			return res as Texture2D

	if FileAccess.file_exists(resolved):
		var img: Image = Image.new()
		if img.load(resolved) == OK and not img.is_empty():
			return ImageTexture.create_from_image(img)

	return null


func _clear_loaded_data() -> void:
	_plates.clear()
	_loaded_plate_count = 0
	_map_arrows.clear()
	_telemetry_lines.clear()
	_subtitles.clear()
	_active_subtitle = {}


func _check_is_chapter_replay(chapter_id: String) -> bool:
	if chapter_id.is_empty():
		return false
	var cs: Node = _state()
	if cs != null:
		var comp_v: Variant = cs.get("completed_chapters")
		if comp_v is Dictionary and (comp_v as Dictionary).has(chapter_id):
			return true
	return false


func _parse_vec2(raw: Variant, fallback: Vector2) -> Vector2:
	if raw is Vector2:
		return raw as Vector2
	if raw is Array and (raw as Array).size() >= 2:
		var arr: Array = raw as Array
		return Vector2(float(arr[0]), float(arr[1]))
	return fallback


func _wrap_lines(font: Font, text: String, fsize: int, max_w: float, max_lines: int) -> PackedStringArray:
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x <= max_w:
		return PackedStringArray([text])
	var words: PackedStringArray = text.split(" ", false)
	var out: PackedStringArray = PackedStringArray()
	var current: String = ""
	for w in words:
		var cand: String = w if current.is_empty() else (current + " " + w)
		if font.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x <= max_w or current.is_empty():
			current = cand
		else:
			out.append(current)
			current = w
			if out.size() >= max_lines - 1:
				break
	var used_words: int = 0
	for existing in out:
		used_words += existing.split(" ", false).size()
	if out.size() == max_lines - 1 and used_words < words.size():
		var rem_parts: PackedStringArray = PackedStringArray()
		for wi in range(used_words, words.size()):
			rem_parts.append(words[wi])
		current = " ".join(rem_parts)
	if not current.is_empty():
		if font.get_string_size(current, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x > max_w:
			var trim: String = current
			while trim.length() > 3 and font.get_string_size(trim + "...", HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x > max_w:
				trim = trim.substr(0, trim.length() - 1)
			current = trim + "..."
		out.append(current)
	return out


func _eb() -> Node:
	if not is_instance_valid(_cached_eb) and is_inside_tree():
		_cached_eb = get_node_or_null("/root/EventBus")
	return _cached_eb


func _dlc() -> Node:
	if not is_instance_valid(_cached_dlc) and is_inside_tree():
		_cached_dlc = get_node_or_null("/root/DLCManager")
	return _cached_dlc


func _state() -> Node:
	if not is_instance_valid(_cached_state) and is_inside_tree():
		_cached_state = get_node_or_null("/root/CampaignState")
	return _cached_state


func _audio() -> Node:
	if not is_instance_valid(_cached_audio) and is_inside_tree():
		_cached_audio = get_node_or_null("/root/AudioManager")
	return _cached_audio
