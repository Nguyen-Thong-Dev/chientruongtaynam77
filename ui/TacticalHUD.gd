class_name TacticalHUD
extends Control

# AAA Battlefield 6 Mobile Tactical HUD for Chien Truong Tay Nam 77-79.
# 100% zero emoji/dingbat -- crisp CanvasItem vector primitives + VectorIconDrawer.
# Safe-area compliant for iPhone 19.5:9 Dynamic Island and 16:9 tablet/desktop.
# Designed for zero overlap with TouchControlsOverlay buttons.

const MIN_SAFE_PAD_X: float = 28.0
const MIN_SAFE_PAD_Y: float = 14.0
const MIN_SAFE_PAD_BOTTOM: float = 20.0

# Battlefield 6 Visual Identity Palette
const COL_BG_SLATE: Color = Color(0.06, 0.08, 0.07, 0.84)
const COL_BG_DARK: Color = Color(0.04, 0.06, 0.05, 0.90)
const COL_AMBER: Color = Color(0.92, 0.48, 0.14, 1.0)
const COL_GOLD: Color = Color(0.98, 0.78, 0.24, 1.0)
const COL_OLIVE: Color = Color(0.30, 0.40, 0.22, 1.0)
const COL_EMERALD: Color = Color(0.24, 0.82, 0.48, 1.0)
const COL_CRIMSON: Color = Color(0.90, 0.24, 0.22, 1.0)
const COL_TEXT: Color = Color(0.94, 0.92, 0.87, 1.0)
const COL_TEXT_DIM: Color = Color(0.74, 0.76, 0.71, 0.82)
const COL_BORDER: Color = Color(0.58, 0.64, 0.58, 0.36)
const COL_TRACK: Color = Color(0.16, 0.20, 0.18, 0.72)

const RADAR_RANGE_M: float = 70.0
const HITMARKER_DURATION: float = 0.22
const DAMAGE_ARC_DURATION: float = 1.15
const KILL_FEED_MAX: int = 3
const KILL_FEED_DURATION: float = 5.5
const RADAR_SCAN_INTERVAL: float = 0.12

# Bound gameplay references
var _player_ref: Node3D = null
var _mission_dir_ref: Node = null

# Cached Autoloads
var _cached_eb: Node = null
var _cached_catalog: Node = null
var _cached_audio: Node = null
var _signals_connected: bool = false

# Responsive safe-area metrics
var _layout_size: Vector2 = Vector2(1280.0, 720.0)
var _ui_scale: float = 1.0
var _safe_left: float = MIN_SAFE_PAD_X
var _safe_right: float = MIN_SAFE_PAD_X
var _safe_top: float = MIN_SAFE_PAD_Y
var _safe_bottom: float = MIN_SAFE_PAD_BOTTOM
var _pause_rect: Rect2 = Rect2()
var _pause_hovered: bool = false
var _pause_pressed: bool = false

# Player & Weapon HUD Telemetry
var _hp: float = 100.0
var _max_hp: float = 100.0
var _stamina: float = 100.0
var _max_stamina: float = 100.0
var _stance: int = GameConstants.Stance.STANDING
var _is_mounted: bool = false
var _is_downed: bool = false
var _suppression: float = 0.0
var _low_hp_pulse: float = 0.0

var _weapon_id: String = GameConstants.WEAPON_AKM
var _weapon_name: String = "AKM 7.62mm"
var _mag_ammo: int = 30
var _mag_size: int = 30
var _reserve_ammo: int = 120
var _is_ads: bool = false
var _ads_blend: float = 0.0
var _is_reloading: bool = false
var _reload_elapsed: float = 0.0
var _reload_duration: float = 2.0

# Dynamic Crosshair, Hitmarkers & Damage Arcs
var _crosshair_bloom: float = 0.0
var _hitmarker_timer: float = 0.0
var _hitmarker_kill: bool = false
var _hitmarker_headshot: bool = false
var _hitmarker_armor: bool = false
var _damage_arcs: Array[Dictionary] = [] # {origin: Vector3, timer: float, max_time: float}
var _gunfire_pings: Array[Dictionary] = [] # {pos: Vector3, timer: float}

# Squad Status & Radar Snapshots
var _squad_order_keys: PackedStringArray = PackedStringArray(["hung_30", "nam_32", "dung_33"])
var _squad_status: Dictionary = {} # member_id -> Dictionary
var _vehicle_blips: Dictionary = {} # vehicle_id -> {faction, hp_ratio, pos}
var _radar_enemies: Array[Vector3] = []
var _radar_vehicles: Array[Dictionary] = []
var _radar_scan_timer: float = 0.0
var _order_toast_text: String = ""
var _order_toast_timer: float = 0.0

# Objective State
var _obj_title: String = "GIỮ VỮNG TRẬN ĐỊA"
var _obj_subtitle: String = "Phương án tác chiến Tiểu đội 3"
var _obj_world_pos: Vector3 = Vector3.ZERO
var _obj_has_pos: bool = false
var _obj_progress: float = 0.0
var _obj_completed: bool = false

# Kill Feed
var _kill_feed: Array[Dictionary] = [] # {text: String, headshot: bool, timer: float}

# Radio Comms Subtitle
var _radio_active: bool = false
var _radio_callsign: String = ""
var _radio_text: String = ""
var _radio_timer: float = 0.0
var _radio_duration: float = 4.0
var _radio_priority: int = 1

# Drag & Revive Prompt
var _revive_visible: bool = false
var _revive_callsign: String = ""
var _revive_progress: float = 0.0
var _revive_is_dragging: bool = false

# Mortar Binocular Designator
var _mortar_active: bool = false
var _mortar_lock_progress: float = 0.0
var _mortar_target_pos: Vector3 = Vector3.ZERO
var _mortar_target_valid: bool = false

var _anim_time: float = 0.0
var _text_queue: Array[Dictionary] = []
var _text_queue_count: int = 0
var _overlay_icons: Array[Dictionary] = []
var _overlay_icon_count: int = 0


func _ready() -> void:
	name = "TacticalHUD"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	_init_default_squad_rows()
	_connect_event_bus()
	resized.connect(_rebuild_metrics)
	_rebuild_metrics()


func _exit_tree() -> void:
	_disconnect_event_bus()


func bind_battle_context(player_ref: Node3D, mission_dir_ref: Node) -> void:
	_player_ref = player_ref
	_mission_dir_ref = mission_dir_ref
	_sync_from_bound_player()
	queue_redraw()


func set_hud_visible(enabled: bool) -> void:
	visible = enabled
	queue_redraw()


func get_pause_button_rect() -> Rect2:
	if _pause_rect.size.x < 1.0:
		_rebuild_metrics()
	return _pause_rect


func reset_hud_state() -> void:
	_hp = 100.0
	_max_hp = 100.0
	_stamina = 100.0
	_max_stamina = 100.0
	_stance = GameConstants.Stance.STANDING
	_is_mounted = false
	_is_downed = false
	_suppression = 0.0
	_is_ads = false
	_ads_blend = 0.0
	_is_reloading = false
	_reload_elapsed = 0.0
	_crosshair_bloom = 0.0
	_hitmarker_timer = 0.0
	_damage_arcs.clear()
	_gunfire_pings.clear()
	_kill_feed.clear()
	_vehicle_blips.clear()
	_radar_enemies.clear()
	_radar_vehicles.clear()
	_radio_active = false
	_radio_timer = 0.0
	_revive_visible = false
	_revive_progress = 0.0
	_revive_is_dragging = false
	_mortar_active = false
	_mortar_lock_progress = 0.0
	_mortar_target_valid = false
	_obj_progress = 0.0
	_obj_completed = false
	_order_toast_timer = 0.0
	_init_default_squad_rows()
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return

	var cur_size: Vector2 = _get_effective_size()
	if cur_size.distance_squared_to(_layout_size) > 1.0:
		_rebuild_metrics()

	_anim_time += delta
	_low_hp_pulse += delta * 6.0

	# Smooth ADS crosshair fade (use exact WeaponSystem ads_weight if bound)
	var target_ads: float = 1.0 if _is_ads else 0.0
	var ws: Node = _get_bound_weapon_system()
	if is_instance_valid(ws) and ws.has_method("get_ads_weight"):
		target_ads = clampf(float(ws.call("get_ads_weight")), 0.0, 1.0)
	_ads_blend = lerpf(_ads_blend, target_ads, clampf(delta * 14.0, 0.0, 1.0))

	# Crosshair firing bloom decay
	_crosshair_bloom = maxf(0.0, _crosshair_bloom - delta * 26.0)

	# Reload progress tracking
	if _is_reloading:
		_reload_elapsed += delta
		if _reload_elapsed >= _reload_duration:
			_is_reloading = false
			_reload_elapsed = 0.0

	# Hitmarker timer
	if _hitmarker_timer > 0.0:
		_hitmarker_timer = maxf(0.0, _hitmarker_timer - delta)

	# Order toast timer
	if _order_toast_timer > 0.0:
		_order_toast_timer = maxf(0.0, _order_toast_timer - delta)

	# Radio subtitle timer
	if _radio_active:
		_radio_timer -= delta
		if _radio_timer <= 0.0:
			_radio_active = false
			_radio_timer = 0.0

	# Damage arc decay
	for i in range(_damage_arcs.size() - 1, -1, -1):
		var entry: Dictionary = _damage_arcs[i]
		var rem: float = float(entry.get("timer", 0.0)) - delta
		if rem <= 0.0:
			_damage_arcs.remove_at(i)
		else:
			entry["timer"] = rem
			_damage_arcs[i] = entry

	# Gunfire compass ping decay
	for i in range(_gunfire_pings.size() - 1, -1, -1):
		var ping: Dictionary = _gunfire_pings[i]
		var rem_p: float = float(ping.get("timer", 0.0)) - delta
		if rem_p <= 0.0:
			_gunfire_pings.remove_at(i)
		else:
			ping["timer"] = rem_p
			_gunfire_pings[i] = ping

	# Kill feed decay
	for i in range(_kill_feed.size() - 1, -1, -1):
		var kf: Dictionary = _kill_feed[i]
		var rem_k: float = float(kf.get("timer", 0.0)) - delta
		if rem_k <= 0.0:
			_kill_feed.remove_at(i)
		else:
			kf["timer"] = rem_k
			_kill_feed[i] = kf

	# Throttled radar entity scan (10 Hz)
	_radar_scan_timer -= delta
	if _radar_scan_timer <= 0.0:
		_radar_scan_timer = RADAR_SCAN_INTERVAL
		_scan_radar_entities()

	queue_redraw()


# ==============================================================================
# INPUT HANDLING (ONLY PAUSE BUTTON CONSUMES CLICK / TOUCH)
# ==============================================================================

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var tree: SceneTree = get_tree()
	if tree != null and tree.paused:
		return

	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		var local_pt: Vector2 = get_global_transform_with_canvas().affine_inverse() * st.position
		if _pause_rect.grow(6.0 * _ui_scale).has_point(local_pt):
			if st.pressed:
				_pause_pressed = true
				queue_redraw()
			else:
				if _pause_pressed:
					_pause_pressed = false
					_trigger_pause()
			var vp: Viewport = get_viewport()
			if vp != null:
				vp.set_input_as_handled()
		elif not st.pressed and _pause_pressed:
			_pause_pressed = false
			queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var tree: SceneTree = get_tree()
	if tree != null and tree.paused:
		return

	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		var over: bool = _pause_rect.grow(4.0 * _ui_scale).has_point(mm.position)
		if over != _pause_hovered:
			_pause_hovered = over
			queue_redraw()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		var in_pause: bool = _pause_rect.grow(4.0 * _ui_scale).has_point(mb.position)
		if mb.pressed and in_pause:
			_pause_pressed = true
			queue_redraw()
			accept_event()
		elif not mb.pressed and _pause_pressed:
			_pause_pressed = false
			queue_redraw()
			if in_pause:
				_trigger_pause()
			accept_event()


func _trigger_pause() -> void:
	var au: Node = _audio()
	if au != null and au.has_method("play_ui_click"):
		au.call("play_ui_click")
	var eb: Node = _eb()
	if eb != null and eb.has_signal("request_pause_toggle"):
		eb.emit_signal("request_pause_toggle")


# ==============================================================================
# SAFE-AREA LAYOUT METRICS
# ==============================================================================

func _get_effective_size() -> Vector2:
	if size.x >= 64.0 and size.y >= 64.0:
		return size
	if is_inside_tree():
		var vp: Vector2 = get_viewport_rect().size
		if vp.x >= 64.0 and vp.y >= 64.0:
			return vp
	return Vector2(1280.0, 720.0)


func _rebuild_metrics() -> void:
	var vp: Vector2 = _get_effective_size()
	_layout_size = vp
	_ui_scale = clampf(minf(vp.x / 1280.0, vp.y / 720.0), 0.74, 1.30)

	_safe_left = MIN_SAFE_PAD_X
	_safe_right = MIN_SAFE_PAD_X
	_safe_top = MIN_SAFE_PAD_Y
	_safe_bottom = MIN_SAFE_PAD_BOTTOM

	var win_size: Vector2i = DisplayServer.window_get_size()
	var safe_rect: Rect2i = DisplayServer.get_display_safe_area()
	if win_size.x > 0 and win_size.y > 0 and safe_rect.size.x > 0 and safe_rect.size.y > 0:
		var win_pos: Vector2i = DisplayServer.window_get_position()
		var sx: float = vp.x / float(win_size.x)
		var sy: float = vp.y / float(win_size.y)
		var l_px: float = float(maxi(0, safe_rect.position.x - win_pos.x)) * sx
		var t_px: float = float(maxi(0, safe_rect.position.y - win_pos.y)) * sy
		var r_px: float = float(maxi(0, (win_pos.x + win_size.x) - (safe_rect.position.x + safe_rect.size.x))) * sx
		var b_px: float = float(maxi(0, (win_pos.y + win_size.y) - (safe_rect.position.y + safe_rect.size.y))) * sy
		_safe_left = clampf(maxf(MIN_SAFE_PAD_X, l_px + 10.0), MIN_SAFE_PAD_X, vp.x * 0.14)
		_safe_right = clampf(maxf(MIN_SAFE_PAD_X, r_px + 10.0), MIN_SAFE_PAD_X, vp.x * 0.14)
		_safe_top = clampf(maxf(MIN_SAFE_PAD_Y, t_px + 4.0), MIN_SAFE_PAD_Y, vp.y * 0.12)
		_safe_bottom = clampf(maxf(MIN_SAFE_PAD_BOTTOM, b_px + 6.0), MIN_SAFE_PAD_BOTTOM, vp.y * 0.14)

	var s: float = _ui_scale
	var right_x: float = vp.x - _safe_right
	var pause_sz: float = 42.0 * s
	_pause_rect = Rect2(right_x - pause_sz, _safe_top + 2.0 * s, pause_sz, pause_sz)
	queue_redraw()


# ==============================================================================
# MASTER HUD VECTOR DRAW PASS
# ==============================================================================

func _draw() -> void:
	var vp: Vector2 = _get_effective_size()
	if vp.distance_squared_to(_layout_size) > 1.0:
		_rebuild_metrics()
	var s: float = _ui_scale
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return

	_text_queue_count = 0
	_overlay_icon_count = 0

	var player_pos: Vector3 = Vector3.ZERO
	var heading_deg: float = 0.0
	var yaw_rad: float = 0.0
	var cam_info: Dictionary = _get_player_camera_pose()
	player_pos = cam_info.get("pos", Vector3.ZERO) as Vector3
	heading_deg = float(cam_info.get("heading_deg", 0.0))
	yaw_rad = float(cam_info.get("yaw_rad", 0.0))

	# === PASS 0: BINOCULAR BACKDROP (ONLY WHEN MORTAR ACTIVE) ===
	if _mortar_active:
		_draw_mortar_binocular_backdrop(vp, s)

	# === PASS 1A: ALL PURE-RECT HUD PANELS, BARS, BORDERS, TICKS & CROSSHAIR (1 BATCH) ===
	_draw_status_vignettes(vp, s, font)
	_draw_compass_tape_rects(vp, s, font, player_pos, heading_deg)
	_draw_minimap_rects(s, player_pos, yaw_rad)
	_draw_squad_status_strip(s, font)
	_draw_objective_and_pause(vp, s, font)
	_draw_kill_feed(vp, s, font)
	if not _mortar_active:
		_draw_dynamic_crosshair(vp, s)
	if _revive_visible:
		_draw_drag_revive_rects(vp, s, font)
	if _radio_active and not _radio_text.is_empty():
		_draw_radio_subtitle(vp, s, font)
	_draw_bottom_status_bar(vp, s, font)
	if _mortar_active:
		_draw_mortar_reticle_rects(vp, s, font, player_pos)

	# === PASS 1B: OVERLAY ARCS, POLYGONS, HITMARKERS & VECTOR ICONS ===
	_draw_compass_tape_overlays(vp, s, player_pos, heading_deg)
	_draw_minimap_overlays(s, player_pos, yaw_rad)
	if _revive_visible:
		_draw_drag_revive_arcs(vp, s)
	if _mortar_active:
		_draw_mortar_lock_arcs(vp, s)
	_draw_hitmarker(vp, s)
	_draw_damage_arcs(vp, s, player_pos, yaw_rad)
	_flush_overlay_icons()

	# === PASS 2: BATCHED TEXT FLUSH (SINGLE FONT-ATLAS TEXT PASS) ===
	_flush_text_queue(font)


func _queue_icon(icon_name: String, center: Vector2, icon_size: float, col: Color, lw: float) -> void:
	if _overlay_icon_count < _overlay_icons.size():
		var entry: Dictionary = _overlay_icons[_overlay_icon_count]
		entry["name"] = icon_name
		entry["center"] = center
		entry["size"] = icon_size
		entry["color"] = col
		entry["lw"] = lw
	else:
		_overlay_icons.append({
			"name": icon_name,
			"center": center,
			"size": icon_size,
			"color": col,
			"lw": lw,
		})
	_overlay_icon_count += 1


func _flush_overlay_icons() -> void:
	for i in range(_overlay_icon_count):
		var entry: Dictionary = _overlay_icons[i]
		VectorIconDrawer.draw_icon(
			self,
			str(entry["name"]),
			entry["center"] as Vector2,
			float(entry["size"]),
			entry["color"] as Color,
			float(entry["lw"])
		)
	_overlay_icon_count = 0


func _queue_text(pos: Vector2, text: String, fsize: int, col: Color) -> void:
	if text.is_empty():
		return
	if _text_queue_count < _text_queue.size():
		var entry: Dictionary = _text_queue[_text_queue_count]
		entry["pos"] = pos
		entry["text"] = text
		entry["size"] = fsize
		entry["color"] = col
	else:
		_text_queue.append({
			"pos": pos,
			"text": text,
			"size": fsize,
			"color": col,
		})
	_text_queue_count += 1


func _flush_text_queue(font: Font) -> void:
	for i in range(_text_queue_count):
		var entry: Dictionary = _text_queue[i]
		draw_string(
			font,
			entry["pos"] as Vector2,
			str(entry["text"]),
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			int(entry["size"]),
			entry["color"] as Color
		)
	_text_queue_count = 0


func _draw_box_outline(rect: Rect2, col: Color, width: float) -> void:
	var w: float = maxf(width, 1.25)
	draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, w), col, true)
	draw_rect(Rect2(rect.position.x, rect.end.y - w, rect.size.x, w), col, true)
	draw_rect(Rect2(rect.position.x, rect.position.y + w, w, maxf(rect.size.y - w * 2.0, 0.0)), col, true)
	draw_rect(Rect2(rect.end.x - w, rect.position.y + w, w, maxf(rect.size.y - w * 2.0, 0.0)), col, true)


func _draw_status_vignettes(vp: Vector2, s: float, font: Font) -> void:
	var hp_ratio: float = clampf(_hp / maxf(_max_hp, 1.0), 0.0, 1.0)
	if hp_ratio < 0.34 or _is_downed:
		var sev: float = 1.0 if _is_downed else clampf((0.34 - hp_ratio) / 0.34, 0.0, 1.0)
		var pulse: float = 0.65 + 0.35 * sin(_low_hp_pulse)
		var edge_a: float = sev * 0.34 * pulse
		var col_red: Color = Color(0.75, 0.08, 0.08, edge_a)
		var band: float = 28.0 * s
		draw_rect(Rect2(0.0, 0.0, vp.x, band), col_red, true)
		draw_rect(Rect2(0.0, vp.y - band, vp.x, band), col_red, true)
		draw_rect(Rect2(0.0, band, band, vp.y - band * 2.0), col_red, true)
		draw_rect(Rect2(vp.x - band, band, band, vp.y - band * 2.0), col_red, true)

	if _suppression > 0.12:
		var sa: float = clampf(_suppression * 0.32, 0.0, 0.32)
		var col_sup: Color = Color(0.02, 0.03, 0.03, sa)
		var sband: float = 42.0 * s
		draw_rect(Rect2(0.0, 0.0, vp.x, sband), col_sup, true)
		draw_rect(Rect2(0.0, vp.y - sband, vp.x, sband), col_sup, true)

	if _is_downed:
		var msg: String = "BẠN ĐÃ BỊ THƯƠNG — CHỜ ĐỒNG ĐỘI TIỂU ĐỘI 3 ĐẾN CỨU!"
		var fsize: int = maxi(13, int(round(16.0 * s)))
		var tw: float = font.get_string_size(msg, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize).x
		var bw: float = tw + 34.0 * s
		var bh: float = 34.0 * s
		var rect: Rect2 = Rect2(vp.x * 0.5 - bw * 0.5, vp.y * 0.34, bw, bh)
		draw_rect(rect, Color(0.24, 0.05, 0.05, 0.90), true)
		_draw_box_outline(rect, COL_CRIMSON, 1.8 * s)
		_queue_text(Vector2(rect.position.x + 17.0 * s, rect.position.y + bh * 0.68), msg, fsize, COL_TEXT)


func _draw_compass_tape_rects(vp: Vector2, s: float, font: Font, player_pos: Vector3, heading_deg: float) -> void:
	var tape_w: float = minf(340.0 * s, vp.x * 0.34)
	var tape_h: float = 34.0 * s
	var cx: float = vp.x * 0.5
	var top_y: float = _safe_top
	var rect: Rect2 = Rect2(cx - tape_w * 0.5, top_y, tape_w, tape_h)

	# Dark slate tactical tape housing (all axis-aligned rects batch in 1 draw call)
	draw_rect(rect, COL_BG_SLATE, true)
	draw_rect(Rect2(rect.position.x, rect.position.y + tape_h - 1.2 * s, tape_w, 1.2 * s), COL_BORDER, true)
	draw_rect(Rect2(rect.position.x, rect.position.y, 14.0 * s, 2.0 * s), COL_AMBER, true)
	draw_rect(Rect2(rect.end.x - 14.0 * s, rect.position.y, 14.0 * s, 2.0 * s), COL_AMBER, true)

	# Visible angular span: 120 degrees across tape width
	var span_deg: float = 120.0
	var px_per_deg: float = tape_w / span_deg
	var base_deg: int = int(floor(heading_deg / 15.0)) * 15
	var fsize_card: int = maxi(10, int(round(12.0 * s)))
	var fsize_deg: int = maxi(9, int(round(10.0 * s)))

	for step_i in range(-5, 6):
		var mark_deg: int = posmod(base_deg + step_i * 15, 360)
		var delta_deg: float = _angle_diff_deg(float(mark_deg), heading_deg)
		if absf(delta_deg) > span_deg * 0.48:
			continue
		var mx: float = cx + delta_deg * px_per_deg
		var edge_fade: float = clampf(1.0 - absf(delta_deg) / (span_deg * 0.5), 0.15, 1.0)
		var is_cardinal: bool = (mark_deg % 90 == 0)
		var tick_len: float = (9.0 if is_cardinal else 5.5) * s
		var tick_w: float = (1.6 if is_cardinal else 1.1) * s
		var tick_col: Color = Color(COL_TEXT.r, COL_TEXT.g, COL_TEXT.b, 0.85 * edge_fade)
		draw_rect(Rect2(mx - tick_w * 0.5, rect.position.y + tape_h - tick_len, tick_w, tick_len), tick_col, true)

		var lbl: String = _compass_label_for_deg(mark_deg)
		if not lbl.is_empty():
			var fs: int = fsize_card if is_cardinal else fsize_deg
			var lcol: Color = Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, edge_fade) if mark_deg == 0 else Color(COL_TEXT.r, COL_TEXT.g, COL_TEXT.b, (0.95 if is_cardinal else 0.70) * edge_fade)
			var tw: float = font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
			_queue_text(Vector2(mx - tw * 0.5, rect.position.y + 18.0 * s), lbl, fs, lcol)

	# Crimson enemy ping ticks on compass (enemies within 70m + active gunfire pings)
	var half_w: float = tape_w * 0.48
	for epos in _radar_enemies:
		var eb: float = _bearing_deg_to(player_pos, epos)
		var d_deg: float = _angle_diff_deg(eb, heading_deg)
		if absf(d_deg) <= span_deg * 0.48:
			var ex: float = cx + d_deg * px_per_deg
			draw_rect(Rect2(ex - 2.0 * s, rect.position.y + 2.0 * s, 4.0 * s, 6.0 * s), COL_CRIMSON, true)
	for ping in _gunfire_pings:
		var ppos: Vector3 = ping.get("pos", Vector3.ZERO) as Vector3
		var pb: float = _bearing_deg_to(player_pos, ppos)
		var d_deg: float = _angle_diff_deg(pb, heading_deg)
		var px: float = clampf(cx + d_deg * px_per_deg, cx - half_w, cx + half_w)
		var palpha: float = clampf(float(ping.get("timer", 0.0)) / 1.4, 0.2, 1.0)
		draw_rect(Rect2(px - 2.5 * s, rect.position.y + 3.0 * s, 5.0 * s, 5.0 * s), Color(COL_CRIMSON.r, COL_CRIMSON.g, COL_CRIMSON.b, palpha), true)

	# Center digital bearing box
	var h_txt: String = "%03d" % posmod(int(round(heading_deg)), 360)
	var h_fs: int = maxi(9, int(round(10.5 * s)))
	var h_tw: float = font.get_string_size(h_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, h_fs).x
	var h_box: Rect2 = Rect2(cx - h_tw * 0.5 - 6.0 * s, rect.position.y + tape_h + 1.0 * s, h_tw + 12.0 * s, 14.0 * s)
	draw_rect(h_box, COL_BG_DARK, true)
	_queue_text(Vector2(cx - h_tw * 0.5, h_box.position.y + 11.0 * s), h_txt, h_fs, COL_TEXT)

	# Queue objective distance readout cleanly beside bearing box
	if _obj_has_pos:
		var obj_bearing: float = _bearing_deg_to(player_pos, _obj_world_pos)
		var obj_delta: float = _angle_diff_deg(obj_bearing, heading_deg)
		var clamped_x: float = clampf(cx + obj_delta * px_per_deg, cx - half_w, cx + half_w)
		var dist_m: int = int(round(Vector2(_obj_world_pos.x - player_pos.x, _obj_world_pos.z - player_pos.z).length()))
		var dist_txt: String = "%dm" % dist_m
		var fs_d: int = maxi(9, int(round(10.5 * s)))
		var dtw: float = font.get_string_size(dist_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fs_d).x
		var dist_x: float = clamped_x - dtw * 0.5
		if absf(clamped_x - cx) < (h_box.size.x * 0.5 + dtw * 0.5 + 4.0 * s):
			dist_x = h_box.end.x + 5.0 * s
		_queue_text(Vector2(dist_x, rect.position.y + tape_h + 12.0 * s), dist_txt, fs_d, COL_GOLD)

	# Brief squad order confirmation toast below compass
	if _order_toast_timer > 0.0 and not _order_toast_text.is_empty():
		var ta: float = clampf(_order_toast_timer / 0.5, 0.0, 1.0)
		var t_fs: int = maxi(10, int(round(11.5 * s)))
		var t_tw: float = font.get_string_size(_order_toast_text, HORIZONTAL_ALIGNMENT_CENTER, -1, t_fs).x
		var t_rect: Rect2 = Rect2(cx - t_tw * 0.5 - 12.0 * s, rect.position.y + tape_h + 20.0 * s, t_tw + 24.0 * s, 20.0 * s)
		draw_rect(t_rect, Color(COL_BG_DARK.r, COL_BG_DARK.g, COL_BG_DARK.b, 0.85 * ta), true)
		draw_rect(Rect2(t_rect.position.x, t_rect.position.y, 3.0 * s, t_rect.size.y), Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, ta), true)
		_queue_text(Vector2(t_rect.position.x + 12.0 * s, t_rect.position.y + 14.5 * s), _order_toast_text, t_fs, Color(COL_TEXT.r, COL_TEXT.g, COL_TEXT.b, ta))


func _draw_compass_tape_overlays(vp: Vector2, s: float, player_pos: Vector3, heading_deg: float) -> void:
	var tape_w: float = minf(340.0 * s, vp.x * 0.34)
	var tape_h: float = 34.0 * s
	var cx: float = vp.x * 0.5
	var top_y: float = _safe_top
	var half_w: float = tape_w * 0.48
	var px_per_deg: float = tape_w / 120.0

	if _obj_has_pos:
		var obj_bearing: float = _bearing_deg_to(player_pos, _obj_world_pos)
		var obj_delta: float = _angle_diff_deg(obj_bearing, heading_deg)
		var clamped_x: float = clampf(cx + obj_delta * px_per_deg, cx - half_w, cx + half_w)
		var pip_c: Vector2 = Vector2(clamped_x, top_y + tape_h - 4.0 * s)
		var dr: float = 5.5 * s
		var diamond: PackedVector2Array = PackedVector2Array([
			pip_c + Vector2(0.0, -dr),
			pip_c + Vector2(dr, 0.0),
			pip_c + Vector2(0.0, dr),
			pip_c + Vector2(-dr, 0.0),
		])
		draw_polygon(diamond, PackedColorArray([COL_GOLD]))

	var tri: PackedVector2Array = PackedVector2Array([
		Vector2(cx, top_y + 6.0 * s),
		Vector2(cx - 5.0 * s, top_y - 1.0 * s),
		Vector2(cx + 5.0 * s, top_y - 1.0 * s),
	])
	draw_polygon(tri, PackedColorArray([COL_AMBER]))


func _draw_minimap_rects(s: float, player_pos: Vector3, yaw_rad: float) -> void:
	var map_sz: float = 124.0 * s
	var rect: Rect2 = Rect2(_safe_left + 8.0 * s, _safe_top + 2.0 * s, map_sz, map_sz)
	var center: Vector2 = rect.get_center()
	var max_r: float = map_sz * 0.45

	# Tactical slate radar panel + border + corner brackets + crosshairs (all batched rects)
	draw_rect(rect, COL_BG_SLATE, true)
	_draw_box_outline(rect, COL_BORDER, 1.2 * s)
	_draw_corner_brackets(rect, 9.0 * s, COL_AMBER, 1.8 * s)

	var grid_col: Color = Color(0.55, 0.68, 0.58, 0.22)
	draw_rect(Rect2(rect.position.x + 6.0 * s, center.y - 0.6 * s, map_sz - 12.0 * s, 1.2 * s), grid_col, true)
	draw_rect(Rect2(center.x - 0.6 * s, rect.position.y + 6.0 * s, 1.2 * s, map_sz - 12.0 * s), grid_col, true)

	# Vehicles (boxes)
	for v_item in _radar_vehicles:
		var vpos: Vector3 = v_item.get("pos", Vector3.ZERO) as Vector3
		var vfac: String = str(v_item.get("faction", GameConstants.FACTION_VN))
		var v_pt: Vector2 = _world_to_radar(vpos, player_pos, yaw_rad, max_r, false)
		if v_pt.length() <= max_r:
			var vc: Vector2 = center + v_pt
			var vcol: Color = COL_EMERALD if vfac == GameConstants.FACTION_VN else COL_CRIMSON
			var vsz: float = 7.0 * s
			var vrect: Rect2 = Rect2(vc.x - vsz * 0.5, vc.y - vsz * 0.5, vsz, vsz)
			draw_rect(vrect, vcol, true)
			_draw_box_outline(vrect, COL_TEXT, 1.0 * s)

	# Enemies within 70m (crisp crimson pips as batched rects)
	var esz: float = 5.4 * s
	for epos in _radar_enemies:
		var e_pt: Vector2 = _world_to_radar(epos, player_pos, yaw_rad, max_r, false)
		if e_pt.length() <= max_r:
			var ec: Vector2 = center + e_pt
			draw_rect(Rect2(ec.x - esz * 0.5, ec.y - esz * 0.5, esz, esz), COL_CRIMSON, true)

	# Squadmates (emerald pips / flashing red medic cross when downed)
	for mid in _squad_order_keys:
		if not _squad_status.has(mid):
			continue
		var st: Dictionary = _squad_status[mid]
		if not bool(st.get("has_pos", false)):
			continue
		var spos: Vector3 = st.get("pos", Vector3.ZERO) as Vector3
		var s_pt: Vector2 = _world_to_radar(spos, player_pos, yaw_rad, max_r, true)
		var sc: Vector2 = center + s_pt
		var is_sq_down: bool = bool(st.get("downed", false))
		if is_sq_down:
			var blink: float = 0.55 + 0.45 * sin(_anim_time * 9.0)
			var ccol: Color = Color(COL_CRIMSON.r, COL_CRIMSON.g, COL_CRIMSON.b, blink)
			draw_rect(Rect2(sc.x - 4.0 * s, sc.y - 1.1 * s, 8.0 * s, 2.2 * s), ccol, true)
			draw_rect(Rect2(sc.x - 1.1 * s, sc.y - 4.0 * s, 2.2 * s, 8.0 * s), ccol, true)
		else:
			var ssz: float = 6.4 * s
			var srect: Rect2 = Rect2(sc.x - ssz * 0.5, sc.y - ssz * 0.5, ssz, ssz)
			draw_rect(srect, COL_EMERALD, true)
			_draw_box_outline(srect, Color(0.06, 0.14, 0.09, 0.9), 1.0 * s)

	# Micro scale label in bottom-left corner
	var mfs: int = maxi(8, int(round(9.0 * s)))
	_queue_text(Vector2(rect.position.x + 5.0 * s, rect.end.y - 4.0 * s), "70M", mfs, COL_TEXT_DIM)


func _draw_minimap_overlays(s: float, player_pos: Vector3, yaw_rad: float) -> void:
	var map_sz: float = 124.0 * s
	var rect: Rect2 = Rect2(_safe_left + 8.0 * s, _safe_top + 2.0 * s, map_sz, map_sz)
	var center: Vector2 = rect.get_center()
	var max_r: float = map_sz * 0.45
	var grid_col: Color = Color(0.55, 0.68, 0.58, 0.22)

	draw_arc(center, max_r, 0.0, TAU, 32, grid_col, maxf(1.2 * s, 1.2), false)
	draw_arc(center, max_r * 0.5, 0.0, TAU, 24, grid_col, maxf(1.2 * s, 1.2), false)

	var fov_poly: PackedVector2Array = PackedVector2Array([
		center,
		center + Vector2(-max_r * 0.52, -max_r * 0.88),
		center + Vector2(max_r * 0.52, -max_r * 0.88),
	])
	draw_polygon(fov_poly, PackedColorArray([Color(0.85, 0.92, 0.88, 0.09)]))

	if _obj_has_pos:
		var o_pt: Vector2 = _world_to_radar(_obj_world_pos, player_pos, yaw_rad, max_r, true)
		var oc: Vector2 = center + o_pt
		var pulse_sz: float = (11.5 + 2.0 * sin(_anim_time * 5.0)) * s
		_queue_icon("star", oc, pulse_sz, COL_GOLD, 1.5 * s)

	var p_arrow: PackedVector2Array = PackedVector2Array([
		center + Vector2(0.0, -6.5 * s),
		center + Vector2(4.5 * s, 4.8 * s),
		center + Vector2(0.0, 2.2 * s),
		center + Vector2(-4.5 * s, 4.8 * s),
	])
	draw_polygon(p_arrow, PackedColorArray([COL_TEXT]))


func _draw_squad_status_strip(s: float, font: Font) -> void:
	var start_x: float = _safe_left + 142.0 * s
	var start_y: float = _safe_top + 2.0 * s
	var strip_w: float = 175.0 * s
	var row_h: float = 38.0 * s
	var row_gap: float = 5.0 * s

	var fs_call: int = maxi(10, int(round(11.5 * s)))
	var fs_sub: int = maxi(8, int(round(9.5 * s)))

	for i in range(_squad_order_keys.size()):
		var mid: String = _squad_order_keys[i]
		if not _squad_status.has(mid):
			continue
		var st: Dictionary = _squad_status[mid]
		var callsign: String = str(st.get("callsign", mid.to_upper()))
		var role_tag: String = str(st.get("role_tag", "AKM"))
		var cur_hp: float = float(st.get("hp", 150.0))
		var m_hp: float = maxf(float(st.get("max_hp", 150.0)), 1.0)
		var hp_ratio: float = clampf(cur_hp / m_hp, 0.0, 1.0)
		var downed: bool = bool(st.get("downed", false))
		var bleed_ratio: float = clampf(float(st.get("bleed_ratio", 1.0)), 0.0, 1.0)

		var ry: float = start_y + float(i) * (row_h + row_gap)
		var rrect: Rect2 = Rect2(start_x, ry, strip_w, row_h)

		var bg_col: Color = Color(0.24, 0.06, 0.06, 0.88) if downed else COL_BG_SLATE
		var accent_col: Color = COL_CRIMSON if downed else (COL_EMERALD if hp_ratio > 0.45 else COL_AMBER)
		draw_rect(rrect, bg_col, true)
		draw_rect(Rect2(rrect.position.x, rrect.position.y, 3.5 * s, row_h), accent_col, true)
		_draw_box_outline(rrect, Color(COL_CRIMSON.r, COL_CRIMSON.g, COL_CRIMSON.b, 0.72) if downed else COL_BORDER, 1.0 * s)

		_queue_text(Vector2(rrect.position.x + 10.0 * s, ry + 15.0 * s), callsign, fs_call, COL_TEXT)

		if downed:
			var blink: float = 0.55 + 0.45 * sin(_anim_time * 8.5)
			var badge_txt: String = "BỊ THƯƠNG!"
			var btw: float = font.get_string_size(badge_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fs_sub).x
			var brect: Rect2 = Rect2(rrect.end.x - btw - 12.0 * s, ry + 4.0 * s, btw + 8.0 * s, 14.0 * s)
			draw_rect(brect, Color(COL_CRIMSON.r, COL_CRIMSON.g, COL_CRIMSON.b, 0.85 * blink), true)
			_queue_text(Vector2(brect.position.x + 4.0 * s, brect.position.y + 11.0 * s), badge_txt, fs_sub, COL_TEXT)
		else:
			var rtw: float = font.get_string_size(role_tag, HORIZONTAL_ALIGNMENT_RIGHT, -1, fs_sub).x
			_queue_text(Vector2(rrect.end.x - rtw - 8.0 * s, ry + 14.5 * s), role_tag, fs_sub, COL_TEXT_DIM)

		# HP or Bleedout progress bar
		var bar_rect: Rect2 = Rect2(rrect.position.x + 10.0 * s, ry + 24.0 * s, strip_w - 18.0 * s, 6.0 * s)
		draw_rect(bar_rect, COL_TRACK, true)
		var fill_ratio: float = bleed_ratio if downed else hp_ratio
		var fill_col: Color = COL_CRIMSON if downed else (COL_EMERALD if hp_ratio > 0.5 else (COL_AMBER if hp_ratio > 0.25 else COL_CRIMSON))
		if fill_ratio > 0.005:
			draw_rect(Rect2(bar_rect.position, Vector2(bar_rect.size.x * fill_ratio, bar_rect.size.y)), fill_col, true)


func _draw_objective_and_pause(vp: Vector2, s: float, font: Font) -> void:
	var right_x: float = vp.x - _safe_right
	var banner_x: float = right_x - 310.0 * s
	var banner_y: float = _safe_top + 2.0 * s
	var pause_w: float = _pause_rect.size.x
	var banner_w: float = 310.0 * s - pause_w - 8.0 * s
	var has_prog: bool = (_obj_progress > 0.001 and not _obj_completed)
	var banner_h: float = (66.0 if has_prog else 54.0) * s
	var brect: Rect2 = Rect2(banner_x, banner_y, banner_w, banner_h)

	# Objective Banner Card
	draw_rect(brect, COL_BG_SLATE, true)
	var accent: Color = COL_EMERALD if _obj_completed else COL_AMBER
	draw_rect(Rect2(brect.position.x, brect.position.y, 4.0 * s, banner_h), accent, true)
	_draw_box_outline(brect, COL_BORDER, 1.0 * s)

	# Small star icon (queued to Pass 1B so all rects stay in 1 unbroken batch)
	_queue_icon("star", Vector2(brect.position.x + 15.0 * s, brect.position.y + 13.0 * s), 11.0 * s, COL_GOLD, 1.3 * s)
	var fs_tag: int = maxi(8, int(round(9.5 * s)))
	var tag_str: String = "HOÀN THÀNH" if _obj_completed else "MỤC TIÊU TÁC CHIẾN"
	_queue_text(Vector2(brect.position.x + 25.0 * s, brect.position.y + 16.0 * s), tag_str, fs_tag, accent)

	# Objective Vietnamese Title & Subtitle (clipped cleanly to width)
	var fs_title: int = maxi(11, int(round(13.0 * s)))
	var fs_sub: int = maxi(9, int(round(10.5 * s)))
	var max_txt_w: float = banner_w - 18.0 * s
	var title_disp: String = _truncate_string(font, _obj_title, fs_title, max_txt_w)
	var sub_disp: String = _truncate_string(font, _obj_subtitle, fs_sub, max_txt_w)
	_queue_text(Vector2(brect.position.x + 11.0 * s, brect.position.y + 33.0 * s), title_disp, fs_title, COL_TEXT)
	_queue_text(Vector2(brect.position.x + 11.0 * s, brect.position.y + 47.0 * s), sub_disp, fs_sub, COL_TEXT_DIM)

	if has_prog:
		var prog_rect: Rect2 = Rect2(brect.position.x + 11.0 * s, brect.position.y + 54.0 * s, max_txt_w, 6.0 * s)
		draw_rect(prog_rect, COL_TRACK, true)
		draw_rect(Rect2(prog_rect.position, Vector2(prog_rect.size.x * clampf(_obj_progress, 0.0, 1.0), prog_rect.size.y)), COL_GOLD, true)

	# Clickable Pause Button
	var pbg: Color = Color(0.24, 0.16, 0.08, 0.92) if _pause_pressed else (Color(0.14, 0.17, 0.15, 0.90) if _pause_hovered else COL_BG_SLATE)
	var pbd: Color = COL_AMBER if (_pause_pressed or _pause_hovered) else COL_BORDER
	draw_rect(_pause_rect, pbg, true)
	_draw_box_outline(_pause_rect, pbd, (1.8 if (_pause_pressed or _pause_hovered) else 1.2) * s)
	VectorIconDrawer.draw_icon(self, "pause", _pause_rect.get_center(), _pause_rect.size.x * 0.46, COL_AMBER if _pause_pressed else COL_TEXT, 2.0 * s)


func _draw_kill_feed(vp: Vector2, s: float, font: Font) -> void:
	if _kill_feed.is_empty():
		return
	var right_x: float = vp.x - _safe_right
	var start_y: float = _safe_top + 78.0 * s
	var row_h: float = 22.0 * s
	var row_gap: float = 4.0 * s
	var fs: int = maxi(9, int(round(11.0 * s)))
	var fs_hs: int = maxi(8, int(round(9.0 * s)))

	for i in range(_kill_feed.size()):
		var kf: Dictionary = _kill_feed[i]
		var txt: String = str(kf.get("text", ""))
		var is_hs: bool = bool(kf.get("headshot", false))
		var rem: float = float(kf.get("timer", 1.0))
		var alpha: float = clampf(rem / 0.8, 0.0, 1.0)

		var tw: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var hs_w: float = 64.0 * s if is_hs else 0.0
		var box_w: float = minf(tw + hs_w + 20.0 * s, 310.0 * s)
		var ry: float = start_y + float(i) * (row_h + row_gap)
		var rect: Rect2 = Rect2(right_x - box_w, ry, box_w, row_h)

		draw_rect(rect, Color(COL_BG_DARK.r, COL_BG_DARK.g, COL_BG_DARK.b, 0.78 * alpha), true)
		var bar_col: Color = COL_GOLD if is_hs else COL_AMBER
		draw_rect(Rect2(rect.end.x - 3.0 * s, ry, 3.0 * s, row_h), Color(bar_col.r, bar_col.g, bar_col.b, alpha), true)

		var avail_txt_w: float = box_w - hs_w - 16.0 * s
		var disp_txt: String = _truncate_string(font, txt, fs, avail_txt_w)
		_queue_text(Vector2(rect.position.x + 8.0 * s, ry + 15.0 * s), disp_txt, fs, Color(COL_TEXT.r, COL_TEXT.g, COL_TEXT.b, alpha))

		if is_hs:
			var hs_rect: Rect2 = Rect2(rect.end.x - hs_w - 6.0 * s, ry + 4.0 * s, hs_w - 2.0 * s, row_h - 8.0 * s)
			draw_rect(hs_rect, Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.24 * alpha), true)
			_draw_box_outline(hs_rect, Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.82 * alpha), 1.0 * s)
			var hs_tw: float = font.get_string_size("HEADSHOT", HORIZONTAL_ALIGNMENT_CENTER, -1, fs_hs).x
			_queue_text(Vector2(hs_rect.get_center().x - hs_tw * 0.5, hs_rect.position.y + 11.0 * s), "HEADSHOT", fs_hs, Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, alpha))


func _draw_dynamic_crosshair(vp: Vector2, s: float) -> void:
	var alpha: float = clampf(1.0 - _ads_blend * 1.15, 0.0, 1.0)
	if alpha <= 0.02 or _is_downed:
		return

	var c: Vector2 = vp * 0.5
	var move_spread: float = 0.0
	if is_instance_valid(_player_ref) and _player_ref is CharacterBody3D:
		var vel: Vector3 = (_player_ref as CharacterBody3D).velocity
		var hspeed: float = Vector2(vel.x, vel.z).length()
		move_spread = clampf(hspeed * 1.85, 0.0, 16.0)

	var stance_mult: float = 1.0
	if _is_mounted:
		stance_mult = 0.55
	elif _stance == GameConstants.Stance.CROUCHING:
		stance_mult = 0.72
	elif _stance == GameConstants.Stance.SLIDING:
		stance_mult = 1.25

	var gap: float = (9.5 + (move_spread + _crosshair_bloom) * stance_mult) * s
	var tick_len: float = 8.5 * s
	var lw: float = 2.0 * s
	var slw: float = lw + 1.6 * s
	var shadow_col: Color = Color(0.02, 0.03, 0.03, 0.55 * alpha)
	var tick_col: Color = Color(COL_TEXT.r, COL_TEXT.g, COL_TEXT.b, 0.90 * alpha)

	# Axis-aligned filled rects batch directly into the 1-call rect pipeline
	draw_rect(Rect2(c.x - slw * 0.5, c.y - gap - tick_len, slw, tick_len), shadow_col, true)
	draw_rect(Rect2(c.x - slw * 0.5, c.y + gap, slw, tick_len), shadow_col, true)
	draw_rect(Rect2(c.x - gap - tick_len, c.y - slw * 0.5, tick_len, slw), shadow_col, true)
	draw_rect(Rect2(c.x + gap, c.y - slw * 0.5, tick_len, slw), shadow_col, true)

	draw_rect(Rect2(c.x - lw * 0.5, c.y - gap - tick_len, lw, tick_len), tick_col, true)
	draw_rect(Rect2(c.x - lw * 0.5, c.y + gap, lw, tick_len), tick_col, true)
	draw_rect(Rect2(c.x - gap - tick_len, c.y - lw * 0.5, tick_len, lw), tick_col, true)
	draw_rect(Rect2(c.x + gap, c.y - lw * 0.5, tick_len, lw), tick_col, true)

	# Crisp micro center dot
	var dot: float = 3.2 * s
	draw_rect(Rect2(c.x - dot * 0.5, c.y - dot * 0.5, dot, dot), tick_col, true)


func _draw_hitmarker(vp: Vector2, s: float) -> void:
	if _hitmarker_timer <= 0.0:
		return
	var c: Vector2 = vp * 0.5
	var ratio: float = clampf(_hitmarker_timer / HITMARKER_DURATION, 0.0, 1.0)
	var expand: float = (1.0 - ratio) * 4.5 * s
	var inner_r: float = (6.5 + expand * 0.35) * s
	var outer_r: float = (15.0 + expand) * s

	var col: Color = COL_TEXT
	var lw: float = 2.2 * s
	if _hitmarker_headshot:
		col = COL_GOLD
		lw = 2.8 * s
	elif _hitmarker_kill:
		col = COL_CRIMSON
		lw = 2.6 * s
	elif _hitmarker_armor:
		col = Color(0.62, 0.80, 0.96, 1.0)

	var draw_col: Color = Color(col.r, col.g, col.b, ratio)
	var diags: Array[Vector2] = [
		Vector2(-1.0, -1.0).normalized(),
		Vector2(1.0, -1.0).normalized(),
		Vector2(1.0, 1.0).normalized(),
		Vector2(-1.0, 1.0).normalized(),
	]
	for d in diags:
		draw_line(c + d * inner_r, c + d * outer_r, draw_col, lw, false)
		if _hitmarker_headshot:
			draw_line(c + d * (outer_r + 3.5 * s), c + d * (outer_r + 8.5 * s), Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, ratio), lw * 0.9, false)


func _draw_damage_arcs(vp: Vector2, s: float, player_pos: Vector3, yaw_rad: float) -> void:
	if _damage_arcs.is_empty():
		return
	var c: Vector2 = vp * 0.5
	var arc_r: float = 88.0 * s
	var half_span: float = deg_to_rad(24.0)

	for entry in _damage_arcs:
		var origin: Vector3 = entry.get("origin", Vector3.ZERO) as Vector3
		var rem: float = float(entry.get("timer", 0.0))
		var max_t: float = maxf(float(entry.get("max_time", DAMAGE_ARC_DURATION)), 0.01)
		var alpha: float = clampf(rem / max_t, 0.0, 1.0)

		var screen_angle: float = -PI * 0.5
		if origin.distance_squared_to(player_pos) > 0.04:
			var rel: Vector2 = _world_to_radar(origin, player_pos, yaw_rad, 1.0, false)
			if rel.length_squared() > 0.0001:
				screen_angle = atan2(rel.y, rel.x)

		var col: Color = Color(COL_CRIMSON.r, COL_CRIMSON.g, COL_CRIMSON.b, 0.88 * alpha)
		draw_arc(c, arc_r, screen_angle - half_span, screen_angle + half_span, 18, col, 5.2 * s, false)
		# Sharp inner pointer tip toward damage direction
		var dir: Vector2 = Vector2(cos(screen_angle), sin(screen_angle))
		var perp: Vector2 = Vector2(-dir.y, dir.x)
		var tip: Vector2 = c + dir * (arc_r + 9.0 * s)
		var base: Vector2 = c + dir * (arc_r + 1.5 * s)
		var tri: PackedVector2Array = PackedVector2Array([tip, base + perp * (5.5 * s), base - perp * (5.5 * s)])
		draw_polygon(tri, PackedColorArray([col]))


func _draw_mortar_binocular_backdrop(vp: Vector2, s: float) -> void:
	var c: Vector2 = Vector2(round(vp.x * 0.5), round(vp.y * 0.5))
	var lens_r: float = minf(vp.y * 0.42, vp.x * 0.28)
	var offset_x: float = lens_r * 0.62
	var left_eye: Vector2 = Vector2(c.x - offset_x, c.y)
	var right_eye: Vector2 = Vector2(c.x + offset_x, c.y)
	var half_h_inter: float = sqrt(maxf(lens_r * lens_r - offset_x * offset_x, 0.0))

	# Exact twin-lens intersection angles at vertical centerline
	var ang_bot_l: float = atan2(half_h_inter, offset_x)
	var ang_top_l_wrapped: float = atan2(-half_h_inter, offset_x) + TAU
	var ang_top_r: float = atan2(-half_h_inter, -offset_x)
	var ang_bot_r: float = atan2(half_h_inter, -offset_x)

	# Full-viewport seamless dark binocular matte in ONLY 2 polygons
	var matte_col: Color = Color(0.015, 0.024, 0.020, 0.88)
	var arc_steps: int = 32
	var left_matte: PackedVector2Array = PackedVector2Array()
	for i in range(arc_steps + 1):
		var a: float = lerpf(ang_bot_l, ang_top_l_wrapped, float(i) / float(arc_steps))
		left_matte.append(left_eye + Vector2(cos(a), sin(a)) * lens_r)
	left_matte.append(Vector2(c.x, 0.0))
	left_matte.append(Vector2(0.0, 0.0))
	left_matte.append(Vector2(0.0, vp.y))
	left_matte.append(Vector2(c.x, vp.y))
	draw_polygon(left_matte, PackedColorArray([matte_col]))

	var right_matte: PackedVector2Array = PackedVector2Array()
	for i in range(arc_steps + 1):
		var a: float = lerpf(ang_top_r, ang_bot_r, float(i) / float(arc_steps))
		right_matte.append(right_eye + Vector2(cos(a), sin(a)) * lens_r)
	right_matte.append(Vector2(c.x, vp.y))
	right_matte.append(Vector2(vp.x, vp.y))
	right_matte.append(Vector2(vp.x, 0.0))
	right_matte.append(Vector2(c.x, 0.0))
	draw_polygon(right_matte, PackedColorArray([matte_col]))

	# Unified figure-8 optical aperture contour (antialiased=false for Vulkan batching)
	var outer_contour: PackedVector2Array = _build_binocular_contour(left_eye, right_eye, lens_r, offset_x, arc_steps)
	if outer_contour.size() >= 3:
		draw_polygon(outer_contour, PackedColorArray([Color(0.09, 0.13, 0.08, 0.12)]))
		var closed_outer: PackedVector2Array = outer_contour.duplicate()
		closed_outer.append(outer_contour[0])
		draw_polyline(closed_outer, Color(0.025, 0.04, 0.032, 0.96), 12.0 * s, false)

	var inner_r: float = maxf(lens_r - 6.0 * s, offset_x + 4.0)
	var inner_contour: PackedVector2Array = _build_binocular_contour(left_eye, right_eye, inner_r, offset_x, arc_steps)
	if inner_contour.size() >= 3:
		inner_contour.append(inner_contour[0])
		draw_polyline(inner_contour, Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.48), 1.5 * s, false)


func _draw_mortar_reticle_rects(vp: Vector2, s: float, font: Font, player_pos: Vector3) -> void:
	var c: Vector2 = Vector2(round(vp.x * 0.5), round(vp.y * 0.5))
	var grid_col: Color = Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.78)
	var span: float = 140.0 * s
	var glw: float = maxf(1.6 * s, 1.5)
	var tlw: float = maxf(1.4 * s, 1.3)
	draw_rect(Rect2(c.x - span, c.y - glw * 0.5, span - 28.0 * s, glw), grid_col, true)
	draw_rect(Rect2(c.x + 28.0 * s, c.y - glw * 0.5, span - 28.0 * s, glw), grid_col, true)
	draw_rect(Rect2(c.x - glw * 0.5, c.y - span * 0.68, glw, span * 0.68 - 28.0 * s), grid_col, true)
	draw_rect(Rect2(c.x - glw * 0.5, c.y + 28.0 * s, glw, 28.0 * s), grid_col, true)

	for step_m in range(1, 5):
		var dx: float = float(step_m) * 28.0 * s
		var th: float = (8.0 if step_m % 2 == 0 else 5.0) * s
		draw_rect(Rect2(c.x - dx - tlw * 0.5, c.y - th, tlw, th * 2.0), grid_col, true)
		draw_rect(Rect2(c.x + dx - tlw * 0.5, c.y - th, tlw, th * 2.0), grid_col, true)
		if step_m <= 2:
			var dy: float = float(step_m) * 24.0 * s
			draw_rect(Rect2(c.x - th, c.y - dy - tlw * 0.5, th * 2.0, tlw), grid_col, true)

	var lock_col: Color = COL_EMERALD if (_mortar_target_valid and _mortar_lock_progress >= 0.85) else (COL_AMBER if _mortar_target_valid else COL_CRIMSON)
	var dot: float = 4.6 * s
	draw_rect(Rect2(c.x - dot * 0.5, c.y - dot * 0.5, dot, dot), lock_col, true)

	var gauge_r: float = 34.0 * s
	var dist_m: float = player_pos.distance_to(_mortar_target_pos)
	var status_txt: String = "NHẮM VÀO MẶT ĐẤT ĐỂ KHÓA TỌA ĐỘ"
	var status_col: Color = COL_AMBER
	if _mortar_target_valid:
		if _mortar_lock_progress >= 0.85:
			status_txt = "ĐÃ KHÓA — KHAI HỎA!  [%dM]" % int(round(dist_m))
			status_col = COL_EMERALD
		else:
			status_txt = "ĐANG KHÓA TỌA ĐỘ PHÁO CỐI 82MM...  %d%%  [%dM]" % [int(round(_mortar_lock_progress * 100.0)), int(round(dist_m))]
			status_col = COL_GOLD
	elif _mortar_target_pos != Vector3.ZERO and dist_m < 14.5:
		status_txt = "QUÁ GẦN — CẦN >= 14M  [%dM]" % int(round(dist_m))
		status_col = COL_CRIMSON

	var fs: int = maxi(11, int(round(13.5 * s)))
	var tw: float = font.get_string_size(status_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
	var pill_w: float = tw + 28.0 * s
	var pill_h: float = 28.0 * s
	var prect: Rect2 = Rect2(c.x - pill_w * 0.5, c.y + gauge_r + 30.0 * s, pill_w, pill_h)
	draw_rect(prect, COL_BG_DARK, true)
	_draw_box_outline(prect, status_col, 1.5 * s)
	_queue_text(Vector2(prect.position.x + 14.0 * s, prect.position.y + 19.0 * s), status_txt, fs, status_col)


func _draw_mortar_lock_arcs(vp: Vector2, s: float) -> void:
	var c: Vector2 = Vector2(round(vp.x * 0.5), round(vp.y * 0.5))
	var gauge_r: float = 34.0 * s
	draw_arc(c, gauge_r, 0.0, TAU, 36, Color(0.55, 0.62, 0.56, 0.35), 2.4 * s, false)
	var lock_col: Color = COL_EMERALD if (_mortar_target_valid and _mortar_lock_progress >= 0.85) else (COL_AMBER if _mortar_target_valid else COL_CRIMSON)
	if _mortar_lock_progress > 0.01:
		draw_arc(c, gauge_r, -PI * 0.5, -PI * 0.5 + TAU * clampf(_mortar_lock_progress, 0.0, 1.0), 36, lock_col, 3.6 * s, false)


func _build_binocular_contour(
	left_eye: Vector2,
	right_eye: Vector2,
	radius: float,
	offset_x: float,
	arc_steps: int
) -> PackedVector2Array:
	var half_h: float = sqrt(maxf(radius * radius - offset_x * offset_x, 0.0))
	var ang_bot_l: float = atan2(half_h, offset_x)
	var ang_top_l_wrapped: float = atan2(-half_h, offset_x) + TAU
	var ang_top_r: float = atan2(-half_h, -offset_x)
	var ang_bot_r: float = atan2(half_h, -offset_x)

	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(arc_steps + 1):
		var a: float = lerpf(ang_bot_l, ang_top_l_wrapped, float(i) / float(arc_steps))
		pts.append(left_eye + Vector2(cos(a), sin(a)) * radius)
	for i in range(1, arc_steps):
		var a: float = lerpf(ang_top_r, ang_bot_r, float(i) / float(arc_steps))
		pts.append(right_eye + Vector2(cos(a), sin(a)) * radius)
	return pts


func _get_revive_banner_top_y(vp: Vector2, s: float) -> float:
	return (vp.y - _safe_bottom) - 248.0 * s


func _draw_drag_revive_rects(vp: Vector2, s: float, font: Font) -> void:
	var target_tag: String = _revive_callsign if not _revive_callsign.is_empty() else "ĐỒNG ĐỘI"
	var msg: String = ("ĐANG KÉO & BĂNG BÓ [%s]" if _revive_is_dragging else "GIỮ NÚT CỨU ĐỂ KÉO & BĂNG BÓ [%s]") % target_tag

	var fs: int = maxi(11, int(round(13.0 * s)))
	var tw: float = font.get_string_size(msg, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
	var bw: float = maxf(tw + 66.0 * s, 320.0 * s)
	var bh: float = 42.0 * s
	var by: float = _get_revive_banner_top_y(vp, s)
	var rect: Rect2 = Rect2(vp.x * 0.5 - bw * 0.5, by, bw, bh)

	var accent: Color = COL_AMBER if _revive_is_dragging else COL_EMERALD
	draw_rect(rect, COL_BG_DARK, true)
	_draw_box_outline(rect, accent, 1.5 * s)

	var icon_c: Vector2 = Vector2(rect.position.x + 22.0 * s, rect.get_center().y)
	var arm: float = 5.2 * s
	var half_t: float = 1.7 * s
	draw_rect(Rect2(icon_c.x - half_t, icon_c.y - arm, half_t * 2.0, arm * 2.0), accent, true)
	draw_rect(Rect2(icon_c.x - arm, icon_c.y - half_t, arm * 2.0, half_t * 2.0), accent, true)

	var tx: float = rect.position.x + 44.0 * s
	_queue_text(Vector2(tx, rect.position.y + 18.0 * s), msg, fs, COL_TEXT)
	var bar_w: float = bw - 58.0 * s
	var bar_rect: Rect2 = Rect2(tx, rect.position.y + 26.0 * s, bar_w, 7.0 * s)
	draw_rect(bar_rect, COL_TRACK, true)
	if _revive_progress > 0.005:
		draw_rect(Rect2(bar_rect.position, Vector2(bar_w * clampf(_revive_progress, 0.0, 1.0), bar_rect.size.y)), accent, true)


func _draw_drag_revive_arcs(vp: Vector2, s: float) -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var target_tag: String = _revive_callsign if not _revive_callsign.is_empty() else "ĐỒNG ĐỘI"
	var msg: String = ("ĐANG KÉO & BĂNG BÓ [%s]" if _revive_is_dragging else "GIỮ NÚT CỨU ĐỂ KÉO & BĂNG BÓ [%s]") % target_tag
	var fs: int = maxi(11, int(round(13.0 * s)))
	var tw: float = font.get_string_size(msg, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
	var bw: float = maxf(tw + 66.0 * s, 320.0 * s)
	var bh: float = 42.0 * s
	var by: float = _get_revive_banner_top_y(vp, s)
	var rect: Rect2 = Rect2(vp.x * 0.5 - bw * 0.5, by, bw, bh)
	var accent: Color = COL_AMBER if _revive_is_dragging else COL_EMERALD
	var icon_c: Vector2 = Vector2(rect.position.x + 22.0 * s, rect.get_center().y)
	var icon_r: float = 13.0 * s
	draw_arc(icon_c, icon_r, 0.0, TAU, 20, COL_TRACK, 2.6 * s, false)
	if _revive_progress > 0.005:
		draw_arc(icon_c, icon_r, -PI * 0.5, -PI * 0.5 + TAU * clampf(_revive_progress, 0.0, 1.0), 20, accent, 2.8 * s, false)


func _draw_radio_subtitle(vp: Vector2, s: float, font: Font) -> void:
	var fade_in: float = clampf((_radio_duration - _radio_timer) / 0.22, 0.0, 1.0)
	var fade_out: float = clampf(_radio_timer / 0.45, 0.0, 1.0)
	var alpha: float = minf(fade_in, fade_out)
	if alpha <= 0.02:
		return

	var bw: float = clampf(vp.x * 0.44, 340.0 * s, 520.0 * s)
	var fs: int = maxi(11, int(round(12.5 * s)))
	var prefix: String = "[%s] " % _radio_callsign if not _radio_callsign.is_empty() else "[RADIO] "
	var full_line: String = prefix + _radio_text
	var text_max_w: float = bw - 48.0 * s
	var lines: PackedStringArray = _wrap_two_lines(font, full_line, fs, text_max_w)
	var bh: float = (44.0 if lines.size() > 1 else 32.0) * s

	# Strictly clear of Drag & Revive banner when both are visible simultaneously (16px minimum gap)
	var base_y: float = (vp.y - _safe_bottom) - 196.0 * s - bh
	if _revive_visible:
		base_y = _get_revive_banner_top_y(vp, s) - bh - 16.0 * s
	var rect: Rect2 = Rect2(vp.x * 0.5 - bw * 0.5, base_y, bw, bh)

	draw_rect(rect, Color(COL_BG_DARK.r, COL_BG_DARK.g, COL_BG_DARK.b, 0.86 * alpha), true)
	var accent: Color = COL_GOLD if _radio_priority >= 3 else COL_AMBER
	draw_rect(Rect2(rect.position.x, rect.position.y, 4.0 * s, bh), Color(accent.r, accent.g, accent.b, alpha), true)
	_draw_box_outline(rect, Color(COL_BORDER.r, COL_BORDER.g, COL_BORDER.b, 0.55 * alpha), 1.0 * s)

	# Animated 5-bar radio waveform equalizer
	var eq_x: float = rect.position.x + 12.0 * s
	var eq_cy: float = rect.get_center().y
	for bi in range(5):
		var wave: float = 0.25 + 0.75 * absf(sin(_anim_time * (7.5 + float(bi) * 1.9) + float(bi) * 0.85))
		var bar_h: float = (5.0 + 13.0 * wave) * s
		var bx: float = eq_x + float(bi) * 4.2 * s
		draw_rect(Rect2(bx, eq_cy - bar_h * 0.5, 2.6 * s, bar_h), Color(accent.r, accent.g, accent.b, 0.92 * alpha), true)

	# Vietnamese comms text lines
	var tx: float = rect.position.x + 38.0 * s
	for li in range(lines.size()):
		var ly: float = rect.position.y + (19.0 if lines.size() == 1 else (17.0 + float(li) * 17.0)) * s
		_queue_text(Vector2(tx, ly), lines[li], fs, Color(COL_TEXT.r, COL_TEXT.g, COL_TEXT.b, alpha))


func _draw_bottom_status_bar(vp: Vector2, s: float, font: Font) -> void:
	# Cleanly positioned between TouchControlsOverlay Left Joystick (ends ~left_x+202*s)
	# and Right Weapon Strip (starts ~right_x-508*s) -- ZERO overlap across 16:9 & 19.5:9!
	var left_edge: float = _safe_left + 224.0 * s
	var right_limit: float = minf(vp.x * 0.565, (vp.x - _safe_right) - 520.0 * s)
	var bar_w: float = maxf(right_limit - left_edge, 330.0 * s)
	if left_edge + bar_w > (vp.x - _safe_right) - 512.0 * s:
		left_edge = maxf(_safe_left + 212.0 * s, (vp.x - _safe_right) - 512.0 * s - bar_w)
	var bar_h: float = 58.0 * s
	var bar_y: float = vp.y - _safe_bottom - bar_h - 2.0 * s
	var rect: Rect2 = Rect2(left_edge, bar_y, bar_w, bar_h)

	draw_rect(rect, COL_BG_SLATE, true)
	_draw_box_outline(rect, COL_BORDER, 1.1 * s)
	draw_rect(Rect2(rect.position.x, rect.position.y, 3.5 * s, bar_h), COL_AMBER, true)

	# Split horizontally: Left 47% Vitals + Stances | Right 53% Weapon + Ammo
	var split_x: float = rect.position.x + bar_w * 0.47
	draw_rect(Rect2(split_x - 0.5 * s, rect.position.y + 8.0 * s, 1.0 * s, bar_h - 16.0 * s), COL_BORDER, true)

	# --- LEFT: HEALTH, STAMINA & TACTICAL STANCE BADGES ---
	var hp_ratio: float = clampf(_hp / maxf(_max_hp, 1.0), 0.0, 1.0)
	var stam_ratio: float = clampf(_stamina / maxf(_max_stamina, 1.0), 0.0, 1.0)
	var hp_col: Color = COL_EMERALD
	if hp_ratio <= 0.30:
		var pulse: float = 0.65 + 0.35 * sin(_low_hp_pulse)
		hp_col = Color(COL_CRIMSON.r, COL_CRIMSON.g, COL_CRIMSON.b, pulse)
	elif hp_ratio <= 0.60:
		hp_col = COL_AMBER

	var lx: float = rect.position.x + 12.0 * s
	var lw_area: float = split_x - lx - 10.0 * s
	var fs_hp: int = maxi(15, int(round(20.0 * s)))
	var fs_lbl: int = maxi(8, int(round(9.5 * s)))

	_queue_text(Vector2(lx, rect.position.y + 22.0 * s), str(int(ceil(_hp))), fs_hp, hp_col)
	_queue_text(Vector2(lx + 42.0 * s, rect.position.y + 18.0 * s), "HP", fs_lbl, COL_TEXT_DIM)

	# Stance badges right-aligned in vitals top row
	var badge: String = _get_active_stance_badge()
	if not badge.is_empty():
		var btw: float = font.get_string_size(badge, HORIZONTAL_ALIGNMENT_CENTER, -1, fs_lbl).x
		var brect: Rect2 = Rect2(split_x - btw - 18.0 * s, rect.position.y + 6.0 * s, btw + 10.0 * s, 15.0 * s)
		var bcol: Color = COL_EMERALD if badge == "KÉO CỨU" else COL_AMBER
		draw_rect(brect, Color(bcol.r, bcol.g, bcol.b, 0.22), true)
		_draw_box_outline(brect, bcol, 1.0 * s)
		_queue_text(Vector2(brect.position.x + 5.0 * s, brect.position.y + 11.5 * s), badge, fs_lbl, bcol)

	# Health progress bar
	var hp_bar: Rect2 = Rect2(lx, rect.position.y + 30.0 * s, lw_area, 9.0 * s)
	draw_rect(hp_bar, COL_TRACK, true)
	if hp_ratio > 0.005:
		draw_rect(Rect2(hp_bar.position, Vector2(lw_area * hp_ratio, hp_bar.size.y)), hp_col, true)

	# Thin stamina bar underneath
	var st_bar: Rect2 = Rect2(lx, rect.position.y + 43.0 * s, lw_area, 4.5 * s)
	draw_rect(st_bar, COL_TRACK, true)
	if stam_ratio > 0.005:
		draw_rect(Rect2(st_bar.position, Vector2(lw_area * stam_ratio, st_bar.size.y)), Color(0.84, 0.88, 0.78, 0.85), true)

	# --- RIGHT: CURRENT WEAPON, AMMO COUNTER & RELOAD BAR ---
	var rx: float = split_x + 10.0 * s
	var rw_area: float = rect.end.x - rx - 10.0 * s

	# Weapon silhouette icon (queued to Pass 1B so all rects stay in 1 unbroken batch)
	var icon_key: String = _weapon_id.to_lower()
	if not VectorIconDrawer.has_icon(icon_key):
		icon_key = "akm"
	_queue_icon(icon_key, Vector2(rx + 22.0 * s, rect.position.y + 18.0 * s), 34.0 * s, COL_TEXT, 1.6 * s)

	# Weapon display name
	var fs_wname: int = maxi(10, int(round(11.5 * s)))
	var wname_disp: String = _truncate_string(font, _weapon_name, fs_wname, rw_area - 46.0 * s)
	_queue_text(Vector2(rx + 46.0 * s, rect.position.y + 19.0 * s), wname_disp, fs_wname, COL_AMBER)

	if _is_reloading and _reload_duration > 0.05:
		var r_ratio: float = clampf(_reload_elapsed / _reload_duration, 0.0, 1.0)
		_queue_text(Vector2(rx, rect.position.y + 39.0 * s), "ĐANG NẠP ĐẠN...", fs_lbl, COL_GOLD)
		var rbar: Rect2 = Rect2(rx, rect.position.y + 44.0 * s, rw_area, 6.0 * s)
		draw_rect(rbar, COL_TRACK, true)
		draw_rect(Rect2(rbar.position, Vector2(rw_area * r_ratio, rbar.size.y)), COL_GOLD, true)
	else:
		var low_ammo: bool = (_mag_size > 1 and _mag_ammo <= maxi(1, int(ceil(float(_mag_size) * 0.25)))) or (_mag_ammo == 0)
		var mag_col: Color = COL_CRIMSON if low_ammo else COL_TEXT
		var fs_mag: int = maxi(16, int(round(21.0 * s)))
		var fs_res: int = maxi(11, int(round(13.5 * s)))
		var mag_str: String = str(_mag_ammo)
		var res_str: String = " / %d" % _reserve_ammo
		var mag_w: float = font.get_string_size(mag_str, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_mag).x
		_queue_text(Vector2(rx + 46.0 * s, rect.position.y + 46.0 * s), mag_str, fs_mag, mag_col)
		_queue_text(Vector2(rx + 48.0 * s + mag_w, rect.position.y + 44.0 * s), res_str, fs_res, COL_TEXT_DIM)


func _get_active_stance_badge() -> String:
	if _stance == GameConstants.Stance.DRAGGING_ALLY:
		return "KÉO CỨU"
	if _stance == GameConstants.Stance.SLIDING:
		return "TRƯỢT"
	if _stance == GameConstants.Stance.VAULTING:
		return "VƯỢT RÀO"
	if _is_mounted:
		return "TỰA SÚNG"
	if _stance == GameConstants.Stance.CROUCHING:
		return "NGỒI"
	return ""


# ==============================================================================
# RADAR & GEOMETRY HELPERS
# ==============================================================================

func _scan_radar_entities() -> void:
	_radar_enemies.clear()
	_radar_vehicles.clear()
	if not is_inside_tree():
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return

	var player_pos: Vector3 = _player_ref.global_position if is_instance_valid(_player_ref) else Vector3.ZERO
	var max_dist_sq: float = RADAR_RANGE_M * RADAR_RANGE_M

	# Live Enemies within 70m
	for node in tree.get_nodes_in_group("enemy"):
		if not is_instance_valid(node) or not (node is Node3D):
			continue
		if node.is_in_group("vehicle"):
			continue
		var dead_v: Variant = node.get("is_dead")
		if dead_v != null and bool(dead_v):
			continue
		var pos: Vector3 = (node as Node3D).global_position
		if pos.distance_squared_to(player_pos) <= max_dist_sq:
			_radar_enemies.append(pos)

	# Live Squad positions fallback (keeps minimap ultra-fresh between status signal intervals)
	for node in tree.get_nodes_in_group("squad"):
		if not is_instance_valid(node) or not (node is Node3D):
			continue
		var mid_v: Variant = node.get("member_id")
		if mid_v == null:
			continue
		var mid: String = str(mid_v)
		if _squad_status.has(mid):
			var st: Dictionary = _squad_status[mid]
			st["pos"] = (node as Node3D).global_position
			st["has_pos"] = true
			_squad_status[mid] = st

	# Live Vehicles (from group + EventBus tracked blips)
	var seen_ids: Dictionary = {}
	for node in tree.get_nodes_in_group("vehicle"):
		if not is_instance_valid(node) or not (node is Node3D):
			continue
		var dead_v: Variant = node.get("is_dead")
		if dead_v != null and bool(dead_v):
			continue
		var vid: String = str(node.get("vehicle_id"))
		var fac: String = str(node.get("faction"))
		var pos: Vector3 = (node as Node3D).global_position
		if pos.distance_squared_to(player_pos) <= max_dist_sq * 1.44:
			_radar_vehicles.append({"faction": fac, "pos": pos})
			if not vid.is_empty():
				seen_ids[vid] = true

	for vid_key in _vehicle_blips.keys():
		if seen_ids.has(vid_key):
			continue
		var vb: Dictionary = _vehicle_blips[vid_key]
		var vpos: Vector3 = vb.get("pos", Vector3.ZERO) as Vector3
		if vpos.distance_squared_to(player_pos) <= max_dist_sq * 1.44:
			_radar_vehicles.append({"faction": str(vb.get("faction", GameConstants.FACTION_VN)), "pos": vpos})


func _get_player_camera_pose() -> Dictionary:
	var pos: Vector3 = Vector3.ZERO
	var fwd: Vector3 = Vector3.FORWARD
	var cam: Camera3D = null

	if is_instance_valid(_player_ref):
		pos = _player_ref.global_position
		if _player_ref.has_method("get_camera"):
			var c_var: Variant = _player_ref.call("get_camera")
			if c_var is Camera3D and is_instance_valid(c_var):
				cam = c_var as Camera3D
		if cam != null:
			fwd = -cam.global_transform.basis.z
		else:
			fwd = -_player_ref.global_transform.basis.z
	elif is_inside_tree():
		var vp_cam: Camera3D = get_viewport().get_camera_3d()
		if is_instance_valid(vp_cam):
			pos = vp_cam.global_position
			fwd = -vp_cam.global_transform.basis.z

	var flat_fwd: Vector2 = Vector2(fwd.x, fwd.z)
	if flat_fwd.length_squared() < 0.0001:
		flat_fwd = Vector2(0.0, -1.0)
	else:
		flat_fwd = flat_fwd.normalized()

	# Heading: -Z = 0 deg (North/B), +X = 90 deg (East/D), +Z = 180 deg (South/N), -X = 270 deg (West/T)
	var yaw_rad: float = atan2(flat_fwd.x, -flat_fwd.y)
	var heading_deg: float = fposmod(rad_to_deg(yaw_rad), 360.0)
	return {"pos": pos, "heading_deg": heading_deg, "yaw_rad": yaw_rad}


func _world_to_radar(
	target_pos: Vector3,
	player_pos: Vector3,
	yaw_rad: float,
	max_r: float,
	clamp_to_rim: bool
) -> Vector2:
	var dx: float = target_pos.x - player_pos.x
	var dz: float = target_pos.z - player_pos.z
	# Forward vector is (sin(yaw), -cos(yaw)); Right vector is (cos(yaw), sin(yaw))
	var cos_y: float = cos(yaw_rad)
	var sin_y: float = sin(yaw_rad)
	var right_dist: float = dx * cos_y + dz * sin_y
	var fwd_dist: float = dx * sin_y - dz * cos_y
	var px_per_m: float = max_r / RADAR_RANGE_M
	var pt: Vector2 = Vector2(right_dist * px_per_m, -fwd_dist * px_per_m)
	if clamp_to_rim and pt.length() > max_r:
		pt = pt.normalized() * max_r
	return pt


func _bearing_deg_to(from_pos: Vector3, to_pos: Vector3) -> float:
	var dx: float = to_pos.x - from_pos.x
	var dz: float = to_pos.z - from_pos.z
	return fposmod(rad_to_deg(atan2(dx, -dz)), 360.0)


func _angle_diff_deg(target_deg: float, current_deg: float) -> float:
	return wrapf(target_deg - current_deg, -180.0, 180.0)


func _compass_label_for_deg(deg_val: int) -> String:
	match deg_val:
		0:
			return "B"
		45:
			return "045"
		90:
			return "Đ"
		135:
			return "135"
		180:
			return "N"
		225:
			return "225"
		270:
			return "T"
		315:
			return "315"
		_:
			return ""


func _draw_corner_brackets(rect: Rect2, arm: float, col: Color, lw: float) -> void:
	var p: Vector2 = rect.position
	var e: Vector2 = rect.end
	var w: float = maxf(lw, 1.0)
	draw_rect(Rect2(p.x, p.y, arm, w), col, true)
	draw_rect(Rect2(p.x, p.y, w, arm), col, true)
	draw_rect(Rect2(e.x - arm, p.y, arm, w), col, true)
	draw_rect(Rect2(e.x - w, p.y, w, arm), col, true)
	draw_rect(Rect2(p.x, e.y - w, arm, w), col, true)
	draw_rect(Rect2(p.x, e.y - arm, w, arm), col, true)
	draw_rect(Rect2(e.x - arm, e.y - w, arm, w), col, true)
	draw_rect(Rect2(e.x - w, e.y - arm, w, arm), col, true)


func _truncate_string(font: Font, text: String, fsize: int, max_width: float) -> String:
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x <= max_width:
		return text
	var trimmed: String = text
	while trimmed.length() > 3:
		trimmed = trimmed.substr(0, trimmed.length() - 1)
		if font.get_string_size(trimmed + "...", HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x <= max_width:
			return trimmed + "..."
	return trimmed


func _wrap_two_lines(font: Font, text: String, fsize: int, max_width: float) -> PackedStringArray:
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x <= max_width:
		return PackedStringArray([text])
	var words: PackedStringArray = text.split(" ", false)
	var line1: String = ""
	var line2: String = ""
	var on_second: bool = false
	for w in words:
		if not on_second:
			var cand: String = w if line1.is_empty() else (line1 + " " + w)
			if font.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x <= max_width or line1.is_empty():
				line1 = cand
			else:
				on_second = true
				line2 = w
		else:
			line2 = line2 + " " + w
	if line2.is_empty():
		return PackedStringArray([line1])
	return PackedStringArray([line1, _truncate_string(font, line2, fsize, max_width)])


func _init_default_squad_rows() -> void:
	_squad_status = {
		"hung_30": {"callsign": "HUNG-30", "role_tag": "AKM", "hp": 150.0, "max_hp": 150.0, "downed": false, "bleed_ratio": 1.0, "pos": Vector3.ZERO, "has_pos": false},
		"nam_32": {"callsign": "NAM-32", "role_tag": "RPD", "hp": 165.0, "max_hp": 165.0, "downed": false, "bleed_ratio": 1.0, "pos": Vector3.ZERO, "has_pos": false},
		"dung_33": {"callsign": "DUNG-33", "role_tag": "B41", "hp": 155.0, "max_hp": 155.0, "downed": false, "bleed_ratio": 1.0, "pos": Vector3.ZERO, "has_pos": false},
	}
	var cat: Node = _catalog()
	if cat != null and "squad_members" in cat:
		var members_v: Variant = cat.get("squad_members")
		if members_v is Array:
			for m_item in members_v:
				if m_item is Dictionary:
					var mid: String = str(m_item.get("id", ""))
					if mid.is_empty():
						continue
					var mhp: float = float(m_item.get("max_hp", 150.0))
					var wtag: String = str(m_item.get("weapon_id", "akm")).to_upper()
					_squad_status[mid] = {
						"callsign": str(m_item.get("callsign", mid.to_upper())),
						"role_tag": wtag,
						"hp": mhp,
						"max_hp": mhp,
						"downed": false,
						"bleed_ratio": 1.0,
						"pos": Vector3.ZERO,
						"has_pos": false,
					}


func _sync_from_bound_player() -> void:
	if not is_instance_valid(_player_ref):
		return
	var hp_v: Variant = _player_ref.get("current_hp")
	var mhp_v: Variant = _player_ref.get("max_hp")
	if hp_v != null:
		_hp = float(hp_v)
	if mhp_v != null:
		_max_hp = maxf(float(mhp_v), 1.0)
	var st_v: Variant = _player_ref.get("current_stamina")
	if st_v != null:
		_stamina = float(st_v)
	var ws: Node = _get_bound_weapon_system()
	if is_instance_valid(ws) and ws.has_method("get_ammo_state"):
		var ammo_v: Variant = ws.call("get_ammo_state")
		if ammo_v is Dictionary:
			_weapon_id = str(ammo_v.get("weapon_id", _weapon_id))
			_mag_ammo = int(ammo_v.get("mag", _mag_ammo))
			_mag_size = int(ammo_v.get("mag_size", _mag_size))
			_reserve_ammo = int(ammo_v.get("reserve", _reserve_ammo))


func _get_bound_weapon_system() -> Node:
	if not is_instance_valid(_player_ref):
		return null
	if _player_ref.has_method("get_weapon_system"):
		var ws_v: Variant = _player_ref.call("get_weapon_system")
		if ws_v is Node and is_instance_valid(ws_v):
			return ws_v as Node
	return null


# ==============================================================================
# AUTOLOAD & EVENTBUS WIRING
# ==============================================================================

func _eb() -> Node:
	if not is_instance_valid(_cached_eb) and is_inside_tree():
		_cached_eb = get_node_or_null("/root/EventBus")
	return _cached_eb


func _catalog() -> Node:
	if not is_instance_valid(_cached_catalog) and is_inside_tree():
		_cached_catalog = get_node_or_null("/root/DataCatalog")
	return _cached_catalog


func _audio() -> Node:
	if not is_instance_valid(_cached_audio) and is_inside_tree():
		_cached_audio = get_node_or_null("/root/AudioManager")
	return _cached_audio


func _get_signal_pairs() -> Array:
	return [
		["player_health_changed", _on_player_health_changed],
		["player_stamina_changed", _on_player_stamina_changed],
		["player_stance_changed", _on_player_stance_changed],
		["player_suppression_changed", _on_player_suppression_changed],
		["player_downed", _on_player_downed],
		["player_revived", _on_player_revived],
		["weapon_changed", _on_weapon_changed],
		["weapon_ammo_changed", _on_weapon_ammo_changed],
		["weapon_fired", _on_weapon_fired],
		["weapon_reload_started", _on_weapon_reload_started],
		["weapon_reload_finished", _on_weapon_reload_finished],
		["weapon_ads_changed", _on_weapon_ads_changed],
		["hit_confirmed", _on_hit_confirmed],
		["kill_feed_entry", _on_kill_feed_entry],
		["squad_order_issued", _on_squad_order_issued],
		["squad_member_status_changed", _on_squad_member_status_changed],
		["squad_member_downed", _on_squad_member_downed],
		["squad_member_revived", _on_squad_member_revived],
		["drag_revive_prompt_changed", _on_drag_revive_prompt_changed],
		["mortar_designator_toggled", _on_mortar_designator_toggled],
		["mortar_lock_progress", _on_mortar_lock_progress],
		["vehicle_status_changed", _on_vehicle_status_changed],
		["vehicle_destroyed", _on_vehicle_destroyed],
		["objective_updated", _on_objective_updated],
		["radio_message", _on_radio_message],
	]


func _connect_event_bus() -> void:
	if _signals_connected:
		return
	var eb: Node = _eb()
	if eb == null:
		return
	for pair_item in _get_signal_pairs():
		var pair: Array = pair_item as Array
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
		for pair_item in _get_signal_pairs():
			var pair: Array = pair_item as Array
			var sig_name: String = str(pair[0])
			var cb: Callable = pair[1] as Callable
			if eb.has_signal(sig_name) and eb.is_connected(sig_name, cb):
				eb.disconnect(sig_name, cb)
	_signals_connected = false


# ==============================================================================
# EVENTBUS SIGNAL HANDLERS
# ==============================================================================

func _on_player_health_changed(current_hp: float, max_hp: float, damage_origin: Vector3) -> void:
	var took_dmg: bool = current_hp < _hp - 0.1
	_hp = maxf(current_hp, 0.0)
	_max_hp = maxf(max_hp, 1.0)
	if took_dmg and damage_origin != Vector3.ZERO:
		if _damage_arcs.size() >= 4:
			_damage_arcs.remove_at(0)
		_damage_arcs.append({"origin": damage_origin, "timer": DAMAGE_ARC_DURATION, "max_time": DAMAGE_ARC_DURATION})


func _on_player_stamina_changed(current_stamina: float, max_stamina: float) -> void:
	_stamina = clampf(current_stamina, 0.0, maxf(max_stamina, 1.0))
	_max_stamina = maxf(max_stamina, 1.0)


func _on_player_stance_changed(new_stance: int, is_mounted: bool) -> void:
	_stance = new_stance
	_is_mounted = is_mounted


func _on_player_suppression_changed(suppression_level: float) -> void:
	_suppression = clampf(suppression_level, 0.0, 1.0)


func _on_player_downed(_can_be_revived: bool) -> void:
	_is_downed = true


func _on_player_revived(_by_callsign: String) -> void:
	_is_downed = false


func _on_weapon_changed(weapon_id: String, weapon_name: String, mag_ammo: int, mag_size: int, reserve_ammo: int) -> void:
	_weapon_id = weapon_id
	_weapon_name = weapon_name if not weapon_name.is_empty() else weapon_id.to_upper()
	_mag_ammo = mag_ammo
	_mag_size = maxi(mag_size, 1)
	_reserve_ammo = reserve_ammo
	_is_reloading = false
	_reload_elapsed = 0.0


func _on_weapon_ammo_changed(_weapon_id: String, mag_ammo: int, mag_size: int, reserve_ammo: int) -> void:
	_mag_ammo = mag_ammo
	_mag_size = maxi(mag_size, 1)
	_reserve_ammo = reserve_ammo


func _on_weapon_fired(_weapon_id: String, muzzle_pos: Vector3, _direction: Vector3, is_player: bool) -> void:
	if is_player:
		_crosshair_bloom = minf(_crosshair_bloom + 7.5, 22.0)
	else:
		if _gunfire_pings.size() >= 8:
			_gunfire_pings.remove_at(0)
		_gunfire_pings.append({"pos": muzzle_pos, "timer": 1.4})


func _on_weapon_reload_started(_weapon_id: String, duration: float) -> void:
	_is_reloading = true
	_reload_elapsed = 0.0
	_reload_duration = maxf(duration, 0.1)


func _on_weapon_reload_finished(_weapon_id: String) -> void:
	_is_reloading = false
	_reload_elapsed = 0.0


func _on_weapon_ads_changed(is_ads: bool, _weapon_id: String) -> void:
	_is_ads = is_ads


func _on_hit_confirmed(is_kill: bool, is_headshot: bool, is_armor: bool, _damage: float, _world_pos: Vector3) -> void:
	_hitmarker_timer = HITMARKER_DURATION
	_hitmarker_kill = is_kill
	_hitmarker_headshot = is_headshot
	_hitmarker_armor = is_armor


func _on_kill_feed_entry(killer_name: String, victim_name: String, weapon_name: String, is_headshot: bool) -> void:
	var short_w: String = weapon_name.split(" ")[0] if not weapon_name.is_empty() else "SÚNG"
	var entry_text: String = "%s [%s] %s" % [killer_name, short_w, victim_name]
	_kill_feed.push_front({"text": entry_text, "headshot": is_headshot, "timer": KILL_FEED_DURATION})
	while _kill_feed.size() > KILL_FEED_MAX:
		_kill_feed.pop_back()


func _on_squad_order_issued(order: int, _target_pos: Vector3, _target_node: Node) -> void:
	var label: String = "LỆNH TIỂU ĐỘI 3: "
	match order:
		GameConstants.SquadOrder.ADVANCE:
			label += "TIẾN CÔNG"
		GameConstants.SquadOrder.SUPPRESS:
			label += "ÁP CHẾ HỎA LỰC"
		GameConstants.SquadOrder.HOLD:
			label += "GIỮ VỊ TRÍ"
		GameConstants.SquadOrder.SMOKE:
			label += "KHÓI YỂM TRỢ"
		GameConstants.SquadOrder.BREACH_B41:
			label += "PHÁ HỦY B41"
		_:
			label += "BÁM SÁT ĐỘI HÌNH"
	_order_toast_text = label
	_order_toast_timer = 2.6


func _on_squad_member_status_changed(member_id: String, callsign: String, hp: float, max_hp: float, state_name: String, world_pos: Vector3) -> void:
	var entry: Dictionary = _squad_status.get(member_id, {})
	entry["callsign"] = callsign if not callsign.is_empty() else str(entry.get("callsign", member_id.to_upper()))
	if not entry.has("role_tag"):
		entry["role_tag"] = "AKM"
	entry["hp"] = maxf(hp, 0.0)
	entry["max_hp"] = maxf(max_hp, 1.0)
	var st_low: String = state_name.to_lower()
	entry["downed"] = (st_low == "downed" or st_low == "dead" or hp <= 0.0)
	entry["pos"] = world_pos
	entry["has_pos"] = true
	_squad_status[member_id] = entry


func _on_squad_member_downed(member_id: String, callsign: String, world_pos: Vector3, bleed_ratio: float) -> void:
	var entry: Dictionary = _squad_status.get(member_id, {})
	entry["callsign"] = callsign if not callsign.is_empty() else str(entry.get("callsign", member_id.to_upper()))
	if not entry.has("role_tag"):
		entry["role_tag"] = "AKM"
	entry["downed"] = true
	entry["hp"] = 0.0
	entry["bleed_ratio"] = clampf(bleed_ratio, 0.0, 1.0)
	entry["pos"] = world_pos
	entry["has_pos"] = true
	_squad_status[member_id] = entry


func _on_squad_member_revived(member_id: String, callsign: String) -> void:
	var entry: Dictionary = _squad_status.get(member_id, {})
	entry["callsign"] = callsign if not callsign.is_empty() else str(entry.get("callsign", member_id.to_upper()))
	entry["downed"] = false
	entry["bleed_ratio"] = 1.0
	var mhp: float = maxf(float(entry.get("max_hp", 150.0)), 1.0)
	entry["hp"] = maxf(float(entry.get("hp", mhp * 0.6)), mhp * 0.5)
	_squad_status[member_id] = entry


func _on_drag_revive_prompt_changed(is_vis: bool, target_callsign: String, progress: float, is_dragging: bool) -> void:
	_revive_visible = is_vis
	_revive_callsign = target_callsign
	_revive_progress = clampf(progress, 0.0, 1.0)
	_revive_is_dragging = is_dragging


func _on_mortar_designator_toggled(active: bool) -> void:
	_mortar_active = active
	if not active:
		_mortar_lock_progress = 0.0
		_mortar_target_valid = false


func _on_mortar_lock_progress(progress: float, target_pos: Vector3, is_valid: bool) -> void:
	_mortar_lock_progress = clampf(progress, 0.0, 1.0)
	_mortar_target_pos = target_pos
	_mortar_target_valid = is_valid


func _on_vehicle_status_changed(vehicle_id: String, faction: String, hp_ratio: float, world_pos: Vector3) -> void:
	if hp_ratio <= 0.0:
		_vehicle_blips.erase(vehicle_id)
		return
	_vehicle_blips[vehicle_id] = {"faction": faction, "hp_ratio": hp_ratio, "pos": world_pos}


func _on_vehicle_destroyed(vehicle_id: String, _faction: String, _world_pos: Vector3) -> void:
	_vehicle_blips.erase(vehicle_id)


func _on_objective_updated(_objective_id: String, title: String, subtitle: String, world_pos: Vector3, progress: float, is_completed: bool) -> void:
	if not title.is_empty():
		_obj_title = title
	_obj_subtitle = subtitle
	_obj_world_pos = world_pos
	_obj_has_pos = (world_pos != Vector3.ZERO)
	_obj_progress = clampf(progress, 0.0, 1.0)
	_obj_completed = is_completed


func _on_radio_message(_speaker: String, callsign: String, text: String, duration: float, priority: int) -> void:
	if text.is_empty():
		return
	if _radio_active and priority < _radio_priority and _radio_timer > 0.8:
		return
	_radio_active = true
	_radio_callsign = callsign
	_radio_text = text
	_radio_duration = clampf(duration, 2.0, 8.0)
	_radio_timer = _radio_duration
	_radio_priority = priority
