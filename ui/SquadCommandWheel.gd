class_name SquadCommandWheel
extends Control

# AAA Battlefield 6 5-Slice Radial Tactical Squad Command Wheel for Tieu Doi 3.
# Zero Unicode emojis -- crisp CanvasItem sector geometry + VectorIconDrawer icons.
# Supports Mouse Hover/Click, Touch Press/Drag-to-Sector/Release, and Q hotkey.

signal order_selected(order: int)

const BASE_OUTER_RADIUS: float = 138.0
const BASE_INNER_RADIUS: float = 48.0
const SECTOR_GAP_RAD: float = 0.042
const SECTOR_COUNT: int = 5
const ORDER_RAY_DISTANCE: float = 95.0

const COL_SCRIM: Color = Color(0.03, 0.05, 0.04, 0.52)
const COL_SLATE_IDLE: Color = Color(0.06, 0.08, 0.07, 0.94)
const COL_SLATE_HOVER: Color = Color(0.18, 0.14, 0.08, 0.97)
const COL_HUB_BG: Color = Color(0.05, 0.07, 0.06, 0.96)
const COL_AMBER: Color = Color(0.92, 0.48, 0.14, 1.0)
const COL_GOLD: Color = Color(0.98, 0.78, 0.24, 1.0)
const COL_EMERALD: Color = Color(0.24, 0.82, 0.48, 1.0)
const COL_CRIMSON: Color = Color(0.90, 0.24, 0.22, 1.0)
const COL_SMOKE_BLUE: Color = Color(0.56, 0.78, 0.86, 1.0)
const COL_TEXT: Color = Color(0.94, 0.92, 0.87, 1.0)
const COL_TEXT_DIM: Color = Color(0.72, 0.76, 0.72, 0.82)
const COL_BORDER: Color = Color(0.58, 0.64, 0.58, 0.42)

var _sectors: Array[Dictionary] = [
	{
		"order": GameConstants.SquadOrder.ADVANCE,
		"label": "TIẾN CÔNG",
		"sub": "Xung phong",
		"icon": "order_advance",
		"angle_deg": -90.0,
		"accent": COL_AMBER,
	},
	{
		"order": GameConstants.SquadOrder.SUPPRESS,
		"label": "ÁP CHẾ",
		"sub": "RPD ghìm địch",
		"icon": "order_suppress",
		"angle_deg": -18.0,
		"accent": COL_GOLD,
	},
	{
		"order": GameConstants.SquadOrder.BREACH_B41,
		"label": "PHÁ HỦY B41",
		"sub": "Diệt lô-cốt",
		"icon": "order_breach",
		"angle_deg": 54.0,
		"accent": COL_CRIMSON,
	},
	{
		"order": GameConstants.SquadOrder.SMOKE,
		"label": "KHÓI YỂM TRỢ",
		"sub": "Che tầm nhìn",
		"icon": "order_smoke",
		"angle_deg": 126.0,
		"accent": COL_SMOKE_BLUE,
	},
	{
		"order": GameConstants.SquadOrder.HOLD,
		"label": "GIỮ VỊ TRÍ",
		"sub": "Chốt phòng ngự",
		"icon": "order_hold",
		"angle_deg": 198.0,
		"accent": COL_EMERALD,
	},
]

var _is_open: bool = false
var _hovered_index: int = -1
var _active_touch_finger: int = -1
var _open_anim: float = 0.0
var _ui_scale: float = 1.0
var _restore_captured_mouse: bool = false
var _suppress_bus_sync: bool = false
var _bus_order_seen_this_emit: bool = false
var _signals_connected: bool = false

var _cached_eb: Node = null
var _cached_audio: Node = null


func _ready() -> void:
	name = "SquadCommandWheel"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_connect_event_bus()
	resized.connect(_update_scale)
	_update_scale()


func _exit_tree() -> void:
	_disconnect_event_bus()


func _process(delta: float) -> void:
	var tree: SceneTree = get_tree()
	if tree != null and tree.paused:
		if _is_open:
			close_wheel()
		return

	if InputMap.has_action("squad_wheel") and Input.is_action_just_pressed("squad_wheel"):
		if _is_open:
			close_wheel()
		elif _can_open_in_gameplay():
			open_wheel()

	if not _is_open:
		return

	if _open_anim < 1.0:
		_open_anim = minf(1.0, _open_anim + delta * 8.5)
		queue_redraw()


func is_open() -> bool:
	return _is_open


func open_wheel() -> void:
	if _is_open:
		return
	_update_scale()
	_is_open = true
	_hovered_index = -1
	_active_touch_finger = -1
	_open_anim = 0.15
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP

	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_restore_captured_mouse = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		_restore_captured_mouse = false

	_play_ui_click()
	_sync_touch_overlay_state(true)
	queue_redraw()


func close_wheel() -> void:
	if not _is_open:
		return
	_is_open = false
	_hovered_index = -1
	_active_touch_finger = -1
	_open_anim = 0.0
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	if _restore_captured_mouse:
		_restore_captured_mouse = false
		var tree: SceneTree = get_tree()
		if tree != null and not tree.paused:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	_sync_touch_overlay_state(false)
	queue_redraw()


func select_order(order: int) -> void:
	_play_ui_click()
	if _is_open:
		close_wheel()

	_bus_order_seen_this_emit = false
	order_selected.emit(order)
	if not _bus_order_seen_this_emit:
		_emit_fallback_bus_order(order)


# ==============================================================================
# MOUSE & TOUCH RADIAL INTERACTION
# ==============================================================================

func _input(event: InputEvent) -> void:
	if not _is_open:
		return
	var tree: SceneTree = get_tree()
	if tree != null and tree.paused:
		return

	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		var local_pt: Vector2 = get_global_transform_with_canvas().affine_inverse() * st.position
		if st.pressed:
			_active_touch_finger = st.index
			_hovered_index = _hit_test_sector(local_pt)
			queue_redraw()
			_mark_handled()
		elif st.index == _active_touch_finger or _active_touch_finger == -1:
			var idx: int = _hit_test_sector(local_pt)
			if idx < 0:
				idx = _hovered_index
			_active_touch_finger = -1
			if idx >= 0 and idx < _sectors.size():
				var ord_val: int = int(_sectors[idx].get("order", GameConstants.SquadOrder.FOLLOW))
				select_order(ord_val)
			else:
				_play_ui_click()
				close_wheel()
			_mark_handled()
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		if _active_touch_finger == -1 or sd.index == _active_touch_finger:
			var local_pt: Vector2 = get_global_transform_with_canvas().affine_inverse() * sd.position
			var idx: int = _hit_test_sector(local_pt)
			if idx != _hovered_index:
				_hovered_index = idx
				queue_redraw()
			_mark_handled()


func _gui_input(event: InputEvent) -> void:
	if not _is_open:
		return

	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		var idx: int = _hit_test_sector(mm.position)
		if idx != _hovered_index:
			_hovered_index = idx
			queue_redraw()
		accept_event()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			_play_ui_click()
			close_wheel()
			accept_event()
			return
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var idx: int = _hit_test_sector(mb.position)
			if idx >= 0 and idx < _sectors.size():
				var ord_val: int = int(_sectors[idx].get("order", GameConstants.SquadOrder.FOLLOW))
				select_order(ord_val)
			else:
				_play_ui_click()
				close_wheel()
			accept_event()


func _hit_test_sector(local_pos: Vector2) -> int:
	var center: Vector2 = _get_wheel_center()
	var delta: Vector2 = local_pos - center
	var dist: float = delta.length()
	var inner_r: float = BASE_INNER_RADIUS * _ui_scale
	var outer_r: float = (BASE_OUTER_RADIUS + 46.0) * _ui_scale
	if dist < inner_r * 0.90 or dist > outer_r:
		return -1

	var ang: float = atan2(delta.y, delta.x)
	var best_idx: int = -1
	var best_diff: float = PI
	for i in range(_sectors.size()):
		var center_rad: float = deg_to_rad(float(_sectors[i].get("angle_deg", 0.0)))
		var diff: float = absf(wrapf(ang - center_rad, -PI, PI))
		if diff < best_diff:
			best_diff = diff
			best_idx = i

	if best_diff <= (TAU / float(SECTOR_COUNT)) * 0.52:
		return best_idx
	return -1


# ==============================================================================
# CUSTOM VECTOR RADIAL WHEEL RENDERING
# ==============================================================================

func _draw() -> void:
	if not _is_open:
		return
	var vp: Vector2 = _get_effective_size()
	var s: float = _ui_scale
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return

	var ease_t: float = 1.0 - pow(1.0 - clampf(_open_anim, 0.0, 1.0), 3.0)
	var center: Vector2 = vp * 0.5
	var outer_r: float = BASE_OUTER_RADIUS * s * (0.86 + 0.14 * ease_t)
	var inner_r: float = BASE_INNER_RADIUS * s * (0.86 + 0.14 * ease_t)

	# Subtle tactical radial focus backdrop
	draw_rect(Rect2(Vector2.ZERO, vp), Color(COL_SCRIM.r, COL_SCRIM.g, COL_SCRIM.b, COL_SCRIM.a * ease_t), true)
	draw_arc(center, outer_r + 12.0 * s, 0.0, TAU, 56, Color(COL_BORDER.r, COL_BORDER.g, COL_BORDER.b, 0.25 * ease_t), 1.2 * s, true)

	var half_arc: float = (TAU / float(SECTOR_COUNT)) * 0.5 - SECTOR_GAP_RAD
	var fs_lbl: int = maxi(10, int(round(11.5 * s)))
	var fs_sub: int = maxi(8, int(round(9.5 * s)))

	for i in range(_sectors.size()):
		var sec: Dictionary = _sectors[i]
		var hovered: bool = (i == _hovered_index)
		var ang_center: float = deg_to_rad(float(sec.get("angle_deg", 0.0)))
		var a0: float = ang_center - half_arc
		var a1: float = ang_center + half_arc
		var accent: Color = sec.get("accent", COL_AMBER) as Color

		var r_in: float = inner_r + (3.0 * s if hovered else 0.0)
		var r_out: float = outer_r + (9.0 * s if hovered else 0.0)
		var fill_col: Color = COL_SLATE_HOVER if hovered else COL_SLATE_IDLE
		var border_col: Color = accent if hovered else COL_BORDER

		_draw_annular_sector(center, r_in, r_out, a0, a1, fill_col, border_col, (2.4 if hovered else 1.3) * s)

		# Outer accent band on hovered sector
		if hovered:
			draw_arc(center, r_out - 2.5 * s, a0 + 0.02, a1 - 0.02, 20, accent, 4.0 * s, true)

		# Icon & crisp Vietnamese label positioned cleanly centered inside sector mid-radius
		var mid_r: float = lerpf(r_in, r_out, 0.54)
		var sec_pos: Vector2 = center + Vector2(cos(ang_center), sin(ang_center)) * mid_r
		var icon_name: String = str(sec.get("icon", "order_advance"))
		var icon_col: Color = accent if hovered else COL_TEXT
		VectorIconDrawer.draw_icon(self, icon_name, sec_pos + Vector2(0.0, -13.0 * s), 25.0 * s, icon_col, 2.0 * s)

		var lbl: String = str(sec.get("label", ""))
		var tw: float = font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, fs_lbl).x
		draw_string(font, Vector2(sec_pos.x - tw * 0.5, sec_pos.y + 11.0 * s), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_lbl, COL_TEXT if hovered else Color(COL_TEXT.r, COL_TEXT.g, COL_TEXT.b, 0.92))

		var sub: String = str(sec.get("sub", ""))
		var stw: float = font.get_string_size(sub, HORIZONTAL_ALIGNMENT_CENTER, -1, fs_sub).x
		draw_string(font, Vector2(sec_pos.x - stw * 0.5, sec_pos.y + 23.0 * s), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_sub, accent if hovered else COL_TEXT_DIM)

	# Central Hub Disc
	draw_circle(center, inner_r - 3.0 * s, COL_HUB_BG)
	var hub_border: Color = COL_AMBER if _hovered_index >= 0 else COL_BORDER
	draw_arc(center, inner_r - 3.0 * s, 0.0, TAU, 36, hub_border, 1.8 * s, true)

	var hub_title: String = "TIỂU ĐỘI 3"
	var hub_hint: String = "HỦY LỆNH"
	if _hovered_index >= 0 and _hovered_index < _sectors.size():
		hub_title = str(_sectors[_hovered_index].get("label", "TIỂU ĐỘI 3"))
		hub_hint = "THẢ / CHỌN"
	var fs_hub: int = maxi(9, int(round(10.5 * s)))
	var fs_hint: int = maxi(8, int(round(9.0 * s)))
	var htw: float = font.get_string_size(hub_title, HORIZONTAL_ALIGNMENT_CENTER, -1, fs_hub).x
	var hhw: float = font.get_string_size(hub_hint, HORIZONTAL_ALIGNMENT_CENTER, -1, fs_hint).x
	draw_string(font, Vector2(center.x - htw * 0.5, center.y - 2.0 * s), hub_title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_hub, COL_AMBER if _hovered_index >= 0 else COL_TEXT)
	draw_string(font, Vector2(center.x - hhw * 0.5, center.y + 13.0 * s), hub_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_hint, COL_TEXT_DIM)


func _draw_annular_sector(
	center: Vector2,
	r_in: float,
	r_out: float,
	a0: float,
	a1: float,
	fill_col: Color,
	border_col: Color,
	border_w: float
) -> void:
	var segs: int = 16
	var poly: PackedVector2Array = PackedVector2Array()
	poly.resize((segs + 1) * 2)
	for i in range(segs + 1):
		var t: float = float(i) / float(segs)
		var a: float = lerpf(a0, a1, t)
		poly[i] = center + Vector2(cos(a), sin(a)) * r_out
	for i in range(segs + 1):
		var t: float = float(i) / float(segs)
		var a: float = lerpf(a1, a0, t)
		poly[segs + 1 + i] = center + Vector2(cos(a), sin(a)) * r_in

	draw_polygon(poly, PackedColorArray([fill_col]))
	var outline: PackedVector2Array = poly.duplicate()
	outline.append(poly[0])
	draw_polyline(outline, border_col, border_w, true)


# ==============================================================================
# ORDER TARGET RAYCAST & EVENTBUS HELPERS
# ==============================================================================

func _emit_fallback_bus_order(order: int) -> void:
	var eb: Node = _eb()
	if eb == null or not eb.has_signal("squad_order_issued"):
		return
	var target_pos: Vector3 = Vector3.ZERO
	var target_node: Node = null
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if is_instance_valid(cam):
		var origin: Vector3 = cam.global_position
		var fwd: Vector3 = -cam.global_transform.basis.z.normalized()
		target_pos = origin + fwd * 24.0
		var world: World3D = cam.get_world_3d()
		if world != null and world.direct_space_state != null:
			var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				origin,
				origin + fwd * ORDER_RAY_DISTANCE,
				GameConstants.MASK_BULLET_HIT
			)
			rq.collide_with_bodies = true
			rq.collide_with_areas = false
			var hit: Dictionary = world.direct_space_state.intersect_ray(rq)
			if not hit.is_empty():
				target_pos = hit.get("position", target_pos) as Vector3
				var col_v: Variant = hit.get("collider", null)
				if col_v is Node and is_instance_valid(col_v):
					target_node = col_v as Node
	eb.emit_signal("squad_order_issued", order, target_pos, target_node)


func _can_open_in_gameplay() -> bool:
	if not is_inside_tree():
		return false
	var tree: SceneTree = get_tree()
	if tree == null or tree.paused:
		return false
	return not tree.get_nodes_in_group("player").is_empty()


func _get_effective_size() -> Vector2:
	if size.x >= 64.0 and size.y >= 64.0:
		return size
	if is_inside_tree():
		var vp: Vector2 = get_viewport_rect().size
		if vp.x >= 64.0 and vp.y >= 64.0:
			return vp
	return Vector2(1280.0, 720.0)


func _get_wheel_center() -> Vector2:
	return _get_effective_size() * 0.5


func _update_scale() -> void:
	var vp: Vector2 = _get_effective_size()
	_ui_scale = clampf(minf(vp.x / 1280.0, vp.y / 720.0), 0.76, 1.30)
	queue_redraw()


func _mark_handled() -> void:
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.set_input_as_handled()


func _eb() -> Node:
	if not is_instance_valid(_cached_eb) and is_inside_tree():
		_cached_eb = get_node_or_null("/root/EventBus")
	return _cached_eb


func _audio() -> Node:
	if not is_instance_valid(_cached_audio) and is_inside_tree():
		_cached_audio = get_node_or_null("/root/AudioManager")
	return _cached_audio


func _play_ui_click() -> void:
	var au: Node = _audio()
	if au != null and au.has_method("play_ui_click"):
		au.call("play_ui_click")


func _sync_touch_overlay_state(open_state: bool) -> void:
	if _suppress_bus_sync:
		return
	var eb: Node = _eb()
	if eb != null and eb.has_signal("touch_squad_wheel_toggled"):
		_suppress_bus_sync = true
		eb.emit_signal("touch_squad_wheel_toggled", open_state)
		_suppress_bus_sync = false


func _connect_event_bus() -> void:
	if _signals_connected:
		return
	var eb: Node = _eb()
	if eb == null:
		return
	if eb.has_signal("touch_squad_wheel_toggled") and not eb.is_connected("touch_squad_wheel_toggled", _on_touch_squad_wheel_toggled):
		eb.connect("touch_squad_wheel_toggled", _on_touch_squad_wheel_toggled)
	if eb.has_signal("squad_order_issued") and not eb.is_connected("squad_order_issued", _on_bus_order_seen):
		eb.connect("squad_order_issued", _on_bus_order_seen)
	_signals_connected = true


func _disconnect_event_bus() -> void:
	if not _signals_connected:
		return
	var eb: Node = _eb()
	if eb != null and is_instance_valid(eb):
		if eb.is_connected("touch_squad_wheel_toggled", _on_touch_squad_wheel_toggled):
			eb.disconnect("touch_squad_wheel_toggled", _on_touch_squad_wheel_toggled)
		if eb.is_connected("squad_order_issued", _on_bus_order_seen):
			eb.disconnect("squad_order_issued", _on_bus_order_seen)
	_signals_connected = false


func _on_touch_squad_wheel_toggled(open_state: bool) -> void:
	if _suppress_bus_sync:
		return
	_suppress_bus_sync = true
	if open_state:
		open_wheel()
	else:
		close_wheel()
	_suppress_bus_sync = false


func _on_bus_order_seen(_order: int, _target_pos: Vector3, _target_node: Node) -> void:
	_bus_order_seen_this_emit = true
