class_name HUDLayoutEditorUI
extends Control

# Interactive Full-Screen Custom HUD Layout Editor for Chien Truong Tay Nam 77-79 (V3.8).
# Drag, resize (60%-160%), adjust opacity (25%-100%), toggle visibility & apply 2/3/4-finger presets
# for ALL 18 HUD controls inside the live safe area.
# 100% iOS Double-Touch immune (strictly ignores DEVICE_ID_EMULATION mouse events).
# Zero Unicode emojis -- crisp VectorIconDrawer single-batch preview rendering.

signal editor_closed()

const MIN_SAFE_PAD_X: float = 28.0
const MIN_SAFE_PAD_Y: float = 14.0
const MIN_SAFE_PAD_BOTTOM: float = 20.0

const COL_BACKDROP: Color = Color(0.02, 0.04, 0.03, 0.88)
const COL_PANEL_BG: Color = Color(0.06, 0.08, 0.07, 0.94)
const COL_PANEL_DARK: Color = Color(0.04, 0.06, 0.05, 0.94)
const COL_AMBER: Color = Color(0.95, 0.56, 0.16, 1.0)
const COL_AMBER_HOT: Color = Color(0.99, 0.64, 0.22, 1.0)
const COL_GOLD: Color = Color(0.98, 0.80, 0.28, 1.0)
const COL_EMERALD: Color = Color(0.24, 0.86, 0.52, 1.0)
const COL_CRIMSON: Color = Color(0.90, 0.26, 0.24, 1.0)
const COL_TEXT: Color = Color(0.95, 0.94, 0.90, 1.0)
const COL_TEXT_DIM: Color = Color(0.76, 0.79, 0.74, 0.84)
const COL_BORDER: Color = Color(0.56, 0.62, 0.56, 0.40)

const CTRL_LABELS: Dictionary = {
	"joystick": "CẦN DI CHUYỂN",
	"fire": "BẮN PHẢI",
	"fire_left": "BẮN TRÁI",
	"ads": "NGẮM (ADS)",
	"reload": "NẠP ĐẠN",
	"crouch": "NGỒI",
	"prone": "NẰM",
	"jump_vault": "NHẢY / VƯỢT",
	"grenade": "LỰU ĐẠN",
	"fire_mode": "CHẾ ĐỘ BẮN",
	"ping": "ĐÁNH DẤU (PING)",
	"mortar": "CỐI 82MM",
	"weapon_strip": "CHỌN SÚNG",
	"bandage": "BĂNG BÓ",
	"revive": "CỨU THƯƠNG",
	"lean_left": "NGHIÊNG TRÁI",
	"lean_right": "NGHIÊNG PHẢI",
	"inspect": "SOI SÚNG",
}

const CTRL_ICONS: Dictionary = {
	"joystick": "",
	"fire": "fire",
	"fire_left": "fire",
	"ads": "ads",
	"reload": "reload",
	"crouch": "crouch",
	"prone": "prone",
	"jump_vault": "vault",
	"grenade": "frag",
	"fire_mode": "fire_mode",
	"ping": "ping",
	"mortar": "mortar",
	"weapon_strip": "akm",
	"bandage": "bandage",
	"revive": "revive",
	"lean_left": "lean_left",
	"lean_right": "lean_right",
	"inspect": "inspect",
}

const CORE_LOCKED_CONTROLS: Array = ["joystick", "fire"]
const DEFAULT_HUD_CONTROL_IDS: Array = [
	"joystick",
	"fire",
	"fire_left",
	"ads",
	"reload",
	"crouch",
	"prone",
	"jump_vault",
	"grenade",
	"fire_mode",
	"ping",
	"mortar",
	"weapon_strip",
	"bandage",
	"revive",
	"lean_left",
	"lean_right",
	"inspect",
]


class EditorGlyph extends Control:
	var icon_name: String = "layout"
	var icon_color: Color = Color(0.98, 0.80, 0.28, 1.0)

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var sz: float = minf(size.x, size.y) * 0.86
		VectorIconDrawer.draw_icon(self, icon_name, c, sz, icon_color, 1.8)


class PreviewCanvas extends Control:
	var owner_editor: HUDLayoutEditorUI = null

	func _draw() -> void:
		if owner_editor != null and is_instance_valid(owner_editor):
			owner_editor._draw_preview_canvas(self)


# Safe-area & layout state
var _layout_size: Vector2 = Vector2(1280.0, 720.0)
var _ui_scale: float = 1.0
var _safe_left: float = MIN_SAFE_PAD_X
var _safe_right: float = MIN_SAFE_PAD_X
var _safe_top: float = MIN_SAFE_PAD_Y
var _safe_bottom: float = MIN_SAFE_PAD_BOTTOM
var _safe_rect: Rect2 = Rect2(28.0, 14.0, 1224.0, 686.0)

# Live ghost geometry & drag interaction state
var _selected_id: String = "fire"
var _preview_items: Dictionary = {} # ctrl_id -> {shape, center, radius, rect, scale, alpha, visible}
var _drag_touch_finger: int = -1
var _drag_mouse_active: bool = false
var _drag_offset: Vector2 = Vector2.ZERO
var _syncing_ui: bool = false

# UI nodes
var _canvas: PreviewCanvas = null
var _inspector_panel: PanelContainer = null
var _lbl_selected_name: Label = null
var _lbl_selected_coords: Label = null
var _sld_scale: HSlider = null
var _lbl_scale_val: Label = null
var _sld_alpha: HSlider = null
var _lbl_alpha_val: Label = null
var _btn_visibility: Button = null
var _btn_preset_2: Button = null
var _btn_preset_3: Button = null
var _btn_preset_4: Button = null
var _btn_reset: Button = null
var _btn_save_close: Button = null

var _cached_eb: Node = null
var _cached_state: Node = null
var _cached_audio: Node = null


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	name = "HUDLayoutEditorUI"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	_build_ui()
	_rebuild_metrics()
	resized.connect(_rebuild_metrics)


func _exit_tree() -> void:
	_drag_touch_finger = -1
	_drag_mouse_active = false
	if is_instance_valid(_canvas):
		_canvas.owner_editor = null


# ==============================================================================
# PUBLIC API & AUTOMATED QA HELPERS
# ==============================================================================

func open_editor() -> void:
	_drag_touch_finger = -1
	_drag_mouse_active = false
	if not CTRL_LABELS.has(_selected_id):
		_selected_id = "fire"
	visible = true
	_rebuild_metrics()
	_refresh_inspector_from_state()
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()


func close_editor() -> void:
	_drag_touch_finger = -1
	_drag_mouse_active = false
	if not visible:
		return
	visible = false
	editor_closed.emit()


func select_control(ctrl_id: String) -> void:
	if not CTRL_LABELS.has(ctrl_id):
		return
	_selected_id = ctrl_id
	_refresh_inspector_from_state()
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()


func get_selected_control_id() -> String:
	return _selected_id


func get_control_preview_rect(ctrl_id: String) -> Rect2:
	if _preview_items.is_empty():
		_rebuild_metrics()
	if _preview_items.has(ctrl_id):
		var item: Dictionary = _preview_items[ctrl_id] as Dictionary
		return item.get("rect", Rect2()) as Rect2
	return Rect2()


func get_all_preview_rects() -> Dictionary:
	if _preview_items.is_empty():
		_rebuild_metrics()
	var out: Dictionary = {}
	for key_v in _preview_items.keys():
		var item: Dictionary = _preview_items[key_v] as Dictionary
		out[str(key_v)] = item.get("rect", Rect2()) as Rect2
	return out


# ==============================================================================
# UI TREE CONSTRUCTION (CANVAS + COMPACT FLOATING TOP INSPECTOR BAR)
# ==============================================================================

func _build_ui() -> void:
	_canvas = PreviewCanvas.new()
	_canvas.name = "EditorPreviewCanvas"
	_canvas.owner_editor = self
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_canvas)

	# Floating Compact Top Inspector Bar (positioned at top safe-area so bottom thumb zones stay clear!)
	_inspector_panel = PanelContainer.new()
	_inspector_panel.name = "TopInspectorBar"
	_inspector_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_inspector_panel.add_theme_stylebox_override("panel", _make_panel_style(COL_PANEL_BG, COL_BORDER, 1))
	add_child(_inspector_panel)

	var outer_v: VBoxContainer = VBoxContainer.new()
	outer_v.add_theme_constant_override("separation", 0)
	_inspector_panel.add_child(outer_v)

	var accent_top: ColorRect = ColorRect.new()
	accent_top.custom_minimum_size = Vector2(0.0, 3.0)
	accent_top.color = COL_AMBER
	outer_v.add_child(accent_top)

	var pad: MarginContainer = MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 12)
	pad.add_theme_constant_override("margin_right", 12)
	pad.add_theme_constant_override("margin_top", 6)
	pad.add_theme_constant_override("margin_bottom", 7)
	outer_v.add_child(pad)

	var rows: VBoxContainer = VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	pad.add_child(rows)

	# --- ROW 1: SELECTED NAME + PRESETS + RESET + SAVE & CLOSE ---
	var row1: HBoxContainer = HBoxContainer.new()
	row1.add_theme_constant_override("separation", 8)
	rows.add_child(row1)

	var glyph: EditorGlyph = EditorGlyph.new()
	glyph.custom_minimum_size = Vector2(20.0, 20.0)
	row1.add_child(glyph)

	_lbl_selected_name = Label.new()
	_lbl_selected_name.text = "BẮN PHẢI"
	_lbl_selected_name.custom_minimum_size = Vector2(132.0, 0.0)
	_lbl_selected_name.add_theme_font_size_override("font_size", 13)
	_lbl_selected_name.add_theme_color_override("font_color", COL_GOLD)
	row1.add_child(_lbl_selected_name)

	_lbl_selected_coords = Label.new()
	_lbl_selected_coords.text = "(89%, 79%)"
	_lbl_selected_coords.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_selected_coords.add_theme_font_size_override("font_size", 11)
	_lbl_selected_coords.add_theme_color_override("font_color", COL_TEXT_DIM)
	row1.add_child(_lbl_selected_coords)

	_btn_preset_2 = _create_button("2 NGÓN", Vector2(72.0, 28.0), false)
	_btn_preset_2.pressed.connect(func() -> void: _on_apply_preset("2_finger"))
	row1.add_child(_btn_preset_2)

	_btn_preset_3 = _create_button("3 NGÓN", Vector2(72.0, 28.0), false)
	_btn_preset_3.pressed.connect(func() -> void: _on_apply_preset("3_finger"))
	row1.add_child(_btn_preset_3)

	_btn_preset_4 = _create_button("4 NGÓN CLAW", Vector2(106.0, 28.0), false)
	_btn_preset_4.pressed.connect(func() -> void: _on_apply_preset("4_finger_claw"))
	row1.add_child(_btn_preset_4)

	_btn_reset = _create_button("MẶC ĐỊNH", Vector2(86.0, 28.0), false)
	_btn_reset.pressed.connect(_on_reset_pressed)
	row1.add_child(_btn_reset)

	_btn_save_close = _create_button("LƯU & ĐÓNG", Vector2(108.0, 28.0), true)
	_btn_save_close.pressed.connect(_on_save_and_close_pressed)
	row1.add_child(_btn_save_close)

	# --- ROW 2: SCALE SLIDER (60%-160%) + OPACITY SLIDER (25%-100%) + VISIBILITY TOGGLE ---
	var row2: HBoxContainer = HBoxContainer.new()
	row2.add_theme_constant_override("separation", 12)
	rows.add_child(row2)

	# Scale control
	var sc_box: HBoxContainer = HBoxContainer.new()
	sc_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc_box.add_theme_constant_override("separation", 6)
	row2.add_child(sc_box)

	var lbl_sc: Label = Label.new()
	lbl_sc.text = "Cỡ nút:"
	lbl_sc.add_theme_font_size_override("font_size", 11)
	lbl_sc.add_theme_color_override("font_color", COL_TEXT_DIM)
	sc_box.add_child(lbl_sc)

	_sld_scale = HSlider.new()
	_sld_scale.min_value = 0.60
	_sld_scale.max_value = 1.60
	_sld_scale.step = 0.05
	_sld_scale.value = 1.0
	_sld_scale.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sld_scale.custom_minimum_size = Vector2(110.0, 22.0)
	_sld_scale.focus_mode = Control.FOCUS_NONE
	_sld_scale.value_changed.connect(_on_scale_slider_changed)
	sc_box.add_child(_sld_scale)

	_lbl_scale_val = Label.new()
	_lbl_scale_val.text = "100%"
	_lbl_scale_val.custom_minimum_size = Vector2(40.0, 0.0)
	_lbl_scale_val.add_theme_font_size_override("font_size", 11)
	_lbl_scale_val.add_theme_color_override("font_color", COL_GOLD)
	sc_box.add_child(_lbl_scale_val)

	# Opacity control
	var al_box: HBoxContainer = HBoxContainer.new()
	al_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	al_box.add_theme_constant_override("separation", 6)
	row2.add_child(al_box)

	var lbl_al: Label = Label.new()
	lbl_al.text = "Độ mờ:"
	lbl_al.add_theme_font_size_override("font_size", 11)
	lbl_al.add_theme_color_override("font_color", COL_TEXT_DIM)
	al_box.add_child(lbl_al)

	_sld_alpha = HSlider.new()
	_sld_alpha.min_value = 0.25
	_sld_alpha.max_value = 1.00
	_sld_alpha.step = 0.05
	_sld_alpha.value = 0.85
	_sld_alpha.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sld_alpha.custom_minimum_size = Vector2(110.0, 22.0)
	_sld_alpha.focus_mode = Control.FOCUS_NONE
	_sld_alpha.value_changed.connect(_on_alpha_slider_changed)
	al_box.add_child(_sld_alpha)

	_lbl_alpha_val = Label.new()
	_lbl_alpha_val.text = "85%"
	_lbl_alpha_val.custom_minimum_size = Vector2(38.0, 0.0)
	_lbl_alpha_val.add_theme_font_size_override("font_size", 11)
	_lbl_alpha_val.add_theme_color_override("font_color", COL_GOLD)
	al_box.add_child(_lbl_alpha_val)

	# Visibility toggle
	_btn_visibility = _create_button("HIỆN", Vector2(96.0, 26.0), false)
	_btn_visibility.pressed.connect(_on_visibility_toggle_pressed)
	row2.add_child(_btn_visibility)


# ==============================================================================
# SAFE-AREA & PREVIEW GEOMETRY SYNC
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
	_ui_scale = clampf(minf(vp.x / 1280.0, vp.y / 720.0), 0.72, 1.35)

	_safe_left = MIN_SAFE_PAD_X
	_safe_right = MIN_SAFE_PAD_X
	_safe_top = MIN_SAFE_PAD_Y
	_safe_bottom = MIN_SAFE_PAD_BOTTOM

	var win_size: Vector2i = DisplayServer.window_get_size()
	var safe_r: Rect2i = DisplayServer.get_display_safe_area()
	if win_size.x > 0 and win_size.y > 0 and safe_r.size.x > 0 and safe_r.size.y > 0:
		var win_pos: Vector2i = DisplayServer.window_get_position()
		var sx: float = vp.x / float(win_size.x)
		var sy: float = vp.y / float(win_size.y)
		var l_px: float = float(maxi(0, safe_r.position.x - win_pos.x)) * sx
		var t_px: float = float(maxi(0, safe_r.position.y - win_pos.y)) * sy
		var r_px: float = float(maxi(0, (win_pos.x + win_size.x) - (safe_r.position.x + safe_r.size.x))) * sx
		var b_px: float = float(maxi(0, (win_pos.y + win_size.y) - (safe_r.position.y + safe_r.size.y))) * sy
		_safe_left = clampf(maxf(MIN_SAFE_PAD_X, l_px + 10.0), MIN_SAFE_PAD_X, vp.x * 0.14)
		_safe_right = clampf(maxf(MIN_SAFE_PAD_X, r_px + 10.0), MIN_SAFE_PAD_X, vp.x * 0.14)
		_safe_top = clampf(maxf(MIN_SAFE_PAD_Y, t_px + 6.0), MIN_SAFE_PAD_Y, vp.y * 0.12)
		_safe_bottom = clampf(maxf(MIN_SAFE_PAD_BOTTOM, b_px + 8.0), MIN_SAFE_PAD_BOTTOM, vp.y * 0.14)

	_safe_rect = Rect2(
		_safe_left,
		_safe_top,
		maxf(vp.x - _safe_left - _safe_right, 200.0),
		maxf(vp.y - _safe_top - _safe_bottom, 120.0)
	)

	if is_instance_valid(_inspector_panel):
		var bar_w: float = clampf(_safe_rect.size.x - 16.0, 620.0, 880.0)
		bar_w = minf(bar_w, vp.x - _safe_left - _safe_right)
		var bar_h: float = 82.0
		_inspector_panel.position = Vector2(vp.x * 0.5 - bar_w * 0.5, _safe_top + 2.0)
		_inspector_panel.size = Vector2(bar_w, bar_h)

	_rebuild_preview_items()


func _get_hud_control_ids() -> Array:
	var cs: Node = _state()
	if cs != null and "HUD_CONTROL_IDS" in cs:
		var ids_v: Variant = cs.get("HUD_CONTROL_IDS")
		if ids_v is Array and not (ids_v as Array).is_empty():
			return ids_v as Array
	return DEFAULT_HUD_CONTROL_IDS


func _rebuild_preview_items() -> void:
	_preview_items.clear()
	var s: float = _ui_scale
	for ctrl_id_v in _get_hud_control_ids():
		var cid: String = str(ctrl_id_v)
		var cfg: Dictionary = _get_ctrl_cfg(cid)
		var sc: float = clampf(float(cfg.get("scale", 1.0)), 0.6, 1.6)
		var al: float = clampf(float(cfg.get("alpha", 0.85)), 0.25, 1.0)
		var vis: bool = bool(cfg.get("visible", true))

		var shape: String = "circle"
		var rad: float = 26.0 * s * sc
		var half_ext: Vector2 = Vector2(rad, rad)

		match cid:
			"joystick":
				rad = 70.0 * s * sc
				half_ext = Vector2(rad, rad)
			"fire":
				rad = 42.0 * s * sc
				half_ext = Vector2(rad, rad)
			"fire_left":
				rad = 28.0 * s * sc
				half_ext = Vector2(rad, rad)
			"ads":
				rad = 32.0 * s * sc
				half_ext = Vector2(rad, rad)
			"revive":
				rad = 38.0 * s * sc
				half_ext = Vector2(rad, rad)
			"bandage":
				rad = 28.0 * s * sc
				half_ext = Vector2(rad, rad)
			"jump_vault", "mortar":
				rad = 27.0 * s * sc
				half_ext = Vector2(rad, rad)
			"lean_left", "lean_right":
				rad = 24.0 * s * sc
				half_ext = Vector2(rad, rad)
			"inspect":
				rad = 22.0 * s * sc
				half_ext = Vector2(rad, rad)
			"grenade":
				shape = "pill"
				half_ext = Vector2(47.0 * s * sc, 20.0 * s * sc)
				rad = half_ext.y
			"fire_mode":
				shape = "pill"
				half_ext = Vector2(38.0 * s * sc, 16.0 * s * sc)
				rad = half_ext.y
			"weapon_strip":
				shape = "rect"
				half_ext = Vector2(120.0 * s * sc, 19.0 * s * sc)
				rad = half_ext.y
			_:
				rad = 26.0 * s * sc
				half_ext = Vector2(rad, rad)

		var center: Vector2 = _map_cfg_center(cfg, half_ext)
		var rect: Rect2 = Rect2(center - half_ext, half_ext * 2.0)
		_preview_items[cid] = {
			"shape": shape,
			"center": center,
			"radius": rad,
			"rect": rect,
			"scale": sc,
			"alpha": al,
			"visible": vis,
		}

	if is_instance_valid(_canvas):
		_canvas.queue_redraw()


func _map_cfg_center(cfg: Dictionary, half_ext: Vector2) -> Vector2:
	var vp: Vector2 = _layout_size
	var nx: float = clampf(float(cfg.get("x", 0.5)), 0.0, 1.0)
	var ny: float = clampf(float(cfg.get("y", 0.5)), 0.0, 1.0)
	var raw_c: Vector2 = Vector2(
		_safe_rect.position.x + nx * _safe_rect.size.x,
		_safe_rect.position.y + ny * _safe_rect.size.y
	)
	var min_x: float = maxf(6.0, half_ext.x + 4.0)
	var max_x: float = maxf(min_x, vp.x - half_ext.x - 4.0)
	var min_y: float = maxf(6.0, half_ext.y + 4.0)
	var max_y: float = maxf(min_y, vp.y - half_ext.y - 4.0)
	return Vector2(clampf(raw_c.x, min_x, max_x), clampf(raw_c.y, min_y, max_y))


func _screen_pos_to_norm(pos: Vector2) -> Vector2:
	var nx: float = (pos.x - _safe_rect.position.x) / maxf(_safe_rect.size.x, 1.0)
	var ny: float = (pos.y - _safe_rect.position.y) / maxf(_safe_rect.size.y, 1.0)
	return Vector2(clampf(nx, 0.0, 1.0), clampf(ny, 0.0, 1.0))


# ==============================================================================
# DRAG & SELECT INPUT (TOUCH + NON-EMULATED MOUSE, ZERO DOUBLE-TOUCH)
# ==============================================================================

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if _is_pause_cancel_event(event):
		close_editor()
		_mark_viewport_handled()
		return
	if (event is InputEventMouseButton or event is InputEventMouseMotion) and event.device == InputEvent.DEVICE_ID_EMULATION:
		return

	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		var pt: Vector2 = _to_local_pos(st.position)
		if st.pressed:
			if _is_point_in_inspector(pt):
				return
			if _drag_touch_finger == -1:
				var hit_id: String = _hit_test_preview(pt)
				if not hit_id.is_empty():
					_begin_drag(hit_id, pt, st.index, false)
					_mark_viewport_handled()
		else:
			if st.index == _drag_touch_finger:
				_drag_touch_finger = -1
				_mark_viewport_handled()
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		if sd.index == _drag_touch_finger:
			var pt: Vector2 = _to_local_pos(sd.position)
			_update_drag(pt)
			_mark_viewport_handled()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		var pt: Vector2 = _to_local_pos(mb.position)
		if mb.pressed:
			if _is_point_in_inspector(pt):
				return
			var hit_id: String = _hit_test_preview(pt)
			if not hit_id.is_empty():
				_begin_drag(hit_id, pt, -1, true)
				_mark_viewport_handled()
		elif _drag_mouse_active:
			_drag_mouse_active = false
			_mark_viewport_handled()
	elif event is InputEventMouseMotion and _drag_mouse_active:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		var pt: Vector2 = _to_local_pos(mm.position)
		_update_drag(pt)
		_mark_viewport_handled()


func _begin_drag(ctrl_id: String, pt: Vector2, finger_idx: int, is_mouse: bool) -> void:
	_play_ui_click()
	_selected_id = ctrl_id
	if is_mouse:
		_drag_mouse_active = true
	else:
		_drag_touch_finger = finger_idx
	if _preview_items.has(ctrl_id):
		var item: Dictionary = _preview_items[ctrl_id] as Dictionary
		var c: Vector2 = item.get("center", pt) as Vector2
		_drag_offset = c - pt
	else:
		_drag_offset = Vector2.ZERO
	_refresh_inspector_from_state()
	if is_instance_valid(_canvas):
		_canvas.queue_redraw()


func _update_drag(pt: Vector2) -> void:
	if _selected_id.is_empty():
		return
	var target_center: Vector2 = pt + _drag_offset
	var norm_pos: Vector2 = _screen_pos_to_norm(target_center)
	var cfg: Dictionary = _get_ctrl_cfg(_selected_id)
	var sc: float = clampf(float(cfg.get("scale", 1.0)), 0.6, 1.6)
	var al: float = clampf(float(cfg.get("alpha", 0.85)), 0.25, 1.0)
	var vis: bool = bool(cfg.get("visible", true))
	_write_ctrl_override(_selected_id, norm_pos, sc, al, vis)
	_rebuild_preview_items()
	_refresh_inspector_from_state()


func _hit_test_preview(pt: Vector2) -> String:
	# Check currently selected control first so overlapping controls stay easy to adjust
	if not _selected_id.is_empty() and _preview_item_contains(_selected_id, pt):
		return _selected_id
	var ctrl_ids: Array = _get_hud_control_ids()
	for i in range(ctrl_ids.size() - 1, -1, -1):
		var cid: String = str(ctrl_ids[i])
		if _preview_item_contains(cid, pt):
			return cid
	return ""


func _preview_item_contains(ctrl_id: String, pt: Vector2) -> bool:
	if not _preview_items.has(ctrl_id):
		return false
	var item: Dictionary = _preview_items[ctrl_id] as Dictionary
	var shape: String = str(item.get("shape", "circle"))
	var slop: float = 8.0 * _ui_scale
	if shape == "circle":
		var c: Vector2 = item.get("center", Vector2.ZERO) as Vector2
		var r: float = float(item.get("radius", 26.0)) + slop
		return pt.distance_squared_to(c) <= r * r
	var rect: Rect2 = item.get("rect", Rect2()) as Rect2
	return rect.grow(slop * 0.6).has_point(pt)


func _is_point_in_inspector(local_pt: Vector2) -> bool:
	if not is_instance_valid(_inspector_panel):
		return false
	var r: Rect2 = Rect2(_inspector_panel.position, _inspector_panel.size)
	return r.grow(4.0).has_point(local_pt)


func _to_local_pos(screen_pos: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * screen_pos


func _is_pause_cancel_event(event: InputEvent) -> bool:
	if event.is_echo():
		return false
	if InputMap.has_action(&"pause_menu") and event.is_action_pressed(&"pause_menu"):
		return true
	if InputMap.has_action(&"ui_cancel") and event.is_action_pressed(&"ui_cancel"):
		return true
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo and (ke.keycode == KEY_ESCAPE or ke.physical_keycode == KEY_ESCAPE):
			return true
	return false


func _mark_viewport_handled() -> void:
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.set_input_as_handled()


# ==============================================================================
# INSPECTOR CALLBACKS
# ==============================================================================

func _refresh_inspector_from_state() -> void:
	_syncing_ui = true
	var cfg: Dictionary = _get_ctrl_cfg(_selected_id)
	var nx: float = clampf(float(cfg.get("x", 0.5)), 0.0, 1.0)
	var ny: float = clampf(float(cfg.get("y", 0.5)), 0.0, 1.0)
	var sc: float = clampf(float(cfg.get("scale", 1.0)), 0.6, 1.6)
	var al: float = clampf(float(cfg.get("alpha", 0.85)), 0.25, 1.0)
	var vis: bool = bool(cfg.get("visible", true))

	if is_instance_valid(_lbl_selected_name):
		_lbl_selected_name.text = str(CTRL_LABELS.get(_selected_id, _selected_id.to_upper()))
	if is_instance_valid(_lbl_selected_coords):
		_lbl_selected_coords.text = "(%d%%, %d%%)" % [int(round(nx * 100.0)), int(round(ny * 100.0))]
	if is_instance_valid(_sld_scale):
		_sld_scale.value = sc
	if is_instance_valid(_lbl_scale_val):
		_lbl_scale_val.text = "%d%%" % int(round(sc * 100.0))
	if is_instance_valid(_sld_alpha):
		_sld_alpha.value = al
	if is_instance_valid(_lbl_alpha_val):
		_lbl_alpha_val.text = "%d%%" % int(round(al * 100.0))

	if is_instance_valid(_btn_visibility):
		var locked: bool = CORE_LOCKED_CONTROLS.has(_selected_id)
		_btn_visibility.disabled = locked
		if locked:
			_btn_visibility.text = "CỐ ĐỊNH"
			_style_toggle(_btn_visibility, true, COL_AMBER)
		else:
			_btn_visibility.text = "HIỆN" if vis else "ẨN"
			_style_toggle(_btn_visibility, vis, COL_EMERALD if vis else COL_CRIMSON)

	var cur_preset: String = "2_finger"
	var cs: Node = _state()
	if cs != null and "hud_preset_name" in cs:
		cur_preset = str(cs.get("hud_preset_name"))
	_style_toggle(_btn_preset_2, cur_preset == "2_finger", COL_AMBER)
	_style_toggle(_btn_preset_3, cur_preset == "3_finger", COL_AMBER)
	_style_toggle(_btn_preset_4, cur_preset == "4_finger_claw", COL_AMBER)

	_syncing_ui = false


func _on_scale_slider_changed(val: float) -> void:
	if is_instance_valid(_lbl_scale_val):
		_lbl_scale_val.text = "%d%%" % int(round(val * 100.0))
	if _syncing_ui or _selected_id.is_empty():
		return
	var cfg: Dictionary = _get_ctrl_cfg(_selected_id)
	var pos_v: Vector2 = Vector2(float(cfg.get("x", 0.5)), float(cfg.get("y", 0.5)))
	var al: float = float(cfg.get("alpha", 0.85))
	var vis: bool = bool(cfg.get("visible", true))
	_write_ctrl_override(_selected_id, pos_v, val, al, vis)
	_rebuild_preview_items()


func _on_alpha_slider_changed(val: float) -> void:
	if is_instance_valid(_lbl_alpha_val):
		_lbl_alpha_val.text = "%d%%" % int(round(val * 100.0))
	if _syncing_ui or _selected_id.is_empty():
		return
	var cfg: Dictionary = _get_ctrl_cfg(_selected_id)
	var pos_v: Vector2 = Vector2(float(cfg.get("x", 0.5)), float(cfg.get("y", 0.5)))
	var sc: float = float(cfg.get("scale", 1.0))
	var vis: bool = bool(cfg.get("visible", true))
	_write_ctrl_override(_selected_id, pos_v, sc, val, vis)
	_rebuild_preview_items()


func _on_visibility_toggle_pressed() -> void:
	if _selected_id.is_empty() or CORE_LOCKED_CONTROLS.has(_selected_id):
		return
	_play_ui_click()
	var cfg: Dictionary = _get_ctrl_cfg(_selected_id)
	var pos_v: Vector2 = Vector2(float(cfg.get("x", 0.5)), float(cfg.get("y", 0.5)))
	var sc: float = float(cfg.get("scale", 1.0))
	var al: float = float(cfg.get("alpha", 0.85))
	var next_vis: bool = not bool(cfg.get("visible", true))
	_write_ctrl_override(_selected_id, pos_v, sc, al, next_vis)
	_rebuild_preview_items()
	_refresh_inspector_from_state()


func _on_apply_preset(preset_name: String) -> void:
	_play_ui_click()
	var cs: Node = _state()
	if cs != null and cs.has_method("apply_hud_preset"):
		cs.call("apply_hud_preset", preset_name)
	_rebuild_preview_items()
	_refresh_inspector_from_state()


func _on_reset_pressed() -> void:
	_play_ui_click()
	var cs: Node = _state()
	if cs != null and cs.has_method("reset_hud_layout"):
		cs.call("reset_hud_layout")
	_rebuild_preview_items()
	_refresh_inspector_from_state()


func _on_save_and_close_pressed() -> void:
	_play_ui_click()
	var cs: Node = _state()
	if cs != null and cs.has_method("save_progress"):
		cs.call("save_progress")
	var eb: Node = _eb()
	if eb != null and eb.has_signal("hud_layout_changed"):
		eb.emit_signal("hud_layout_changed")
	close_editor()


# ==============================================================================
# GHOST PREVIEW CANVAS RENDERING (GRID + ALL 18 CONTROLS + GOLD SELECTION RING)
# ==============================================================================

func _draw_preview_canvas(canvas: CanvasItem) -> void:
	var vp: Vector2 = _get_effective_size()
	if vp.distance_squared_to(_layout_size) > 1.0:
		_rebuild_metrics()
	var s: float = _ui_scale
	var font: Font = ThemeDB.fallback_font
	var text_queue: Array[Dictionary] = []

	VectorIconDrawer.begin_batch()

	# Full-screen sleek dark translucent backdrop
	VectorIconDrawer.batch_rect_filled(Rect2(Vector2.ZERO, vp), COL_BACKDROP)

	# Subtle safe-area alignment grid (10% steps)
	var grid_col: Color = Color(0.60, 0.72, 0.64, 0.11)
	var mid_col: Color = Color(0.95, 0.56, 0.16, 0.22)
	VectorIconDrawer.batch_rect_outline(_safe_rect, Color(0.70, 0.78, 0.72, 0.24), 1.5)
	for gx in range(1, 10):
		var x_pos: float = _safe_rect.position.x + _safe_rect.size.x * (float(gx) * 0.1)
		var col_v: Color = mid_col if gx == 5 else grid_col
		VectorIconDrawer.batch_line(Vector2(x_pos, _safe_rect.position.y), Vector2(x_pos, _safe_rect.end.y), col_v, 1.5)
	for gy in range(1, 10):
		var y_pos: float = _safe_rect.position.y + _safe_rect.size.y * (float(gy) * 0.1)
		var col_h: Color = mid_col if gy == 5 else grid_col
		VectorIconDrawer.batch_line(Vector2(_safe_rect.position.x, y_pos), Vector2(_safe_rect.end.x, y_pos), col_h, 1.5)

	# Ghost previews of ALL 18 controls
	for ctrl_id_v in _get_hud_control_ids():
		var cid: String = str(ctrl_id_v)
		if not _preview_items.has(cid):
			continue
		var item: Dictionary = _preview_items[cid] as Dictionary
		var is_sel: bool = (cid == _selected_id)
		var vis: bool = bool(item.get("visible", true))
		var al: float = float(item.get("alpha", 0.85))
		var preview_a: float = al if vis else 0.28
		var shape: String = str(item.get("shape", "circle"))
		var c: Vector2 = item.get("center", Vector2.ZERO) as Vector2
		var r: float = float(item.get("radius", 26.0))
		var rect: Rect2 = item.get("rect", Rect2()) as Rect2

		var bg_col: Color = Color(0.16, 0.12, 0.05, 0.76 * preview_a) if is_sel else Color(0.08, 0.11, 0.10, 0.62 * preview_a)
		if not vis:
			bg_col = Color(0.18, 0.06, 0.06, 0.36)
		var bd_col: Color = COL_GOLD if is_sel else (Color(0.84, 0.88, 0.84, 0.68 * preview_a) if vis else Color(COL_CRIMSON.r, COL_CRIMSON.g, COL_CRIMSON.b, 0.62))
		var ic_col: Color = COL_GOLD if is_sel else Color(0.95, 0.96, 0.93, 0.92 * preview_a)

		if cid == "joystick":
			VectorIconDrawer.batch_circle(c, r, bg_col, 24)
			VectorIconDrawer.batch_arc(c, r, 0.0, TAU, 24, bd_col, maxf((2.6 if is_sel else 1.8) * s, 1.5))
			VectorIconDrawer.batch_circle(c, r * 0.38, Color(bd_col.r, bd_col.g, bd_col.b, 0.35), 18)
			VectorIconDrawer.batch_arc(c, r * 0.38, 0.0, TAU, 18, bd_col, 1.6)
		elif cid == "weapon_strip":
			VectorIconDrawer.batch_rect_filled(rect, bg_col)
			VectorIconDrawer.batch_rect_outline(rect, bd_col, maxf((2.4 if is_sel else 1.6) * s, 1.5))
			var third: float = rect.size.x / 3.0
			VectorIconDrawer.batch_line(Vector2(rect.position.x + third, rect.position.y + 3.0), Vector2(rect.position.x + third, rect.end.y - 3.0), bd_col, 1.5)
			VectorIconDrawer.batch_line(Vector2(rect.position.x + third * 2.0, rect.position.y + 3.0), Vector2(rect.position.x + third * 2.0, rect.end.y - 3.0), bd_col, 1.5)
			VectorIconDrawer.draw_icon(canvas, "akm", Vector2(rect.position.x + third * 0.5, c.y), rect.size.y * 0.82, ic_col, 1.5)
			VectorIconDrawer.draw_icon(canvas, "b41", Vector2(rect.position.x + third * 1.5, c.y), rect.size.y * 0.82, ic_col, 1.5)
			VectorIconDrawer.draw_icon(canvas, "k54", Vector2(rect.position.x + third * 2.5, c.y), rect.size.y * 0.78, ic_col, 1.5)
		elif shape == "pill":
			VectorIconDrawer.batch_pill(rect, bg_col, bd_col, maxf((2.4 if is_sel else 1.6) * s, 1.5), 8)
			var ik: String = str(CTRL_ICONS.get(cid, "frag"))
			VectorIconDrawer.draw_icon(canvas, ik, Vector2(rect.position.x + rect.size.y * 0.70, c.y), rect.size.y * 0.64, ic_col, 1.5)
		else:
			VectorIconDrawer.batch_circle(c, r, bg_col, 20)
			VectorIconDrawer.batch_arc(c, r, 0.0, TAU, 20, bd_col, maxf((2.6 if is_sel else 1.7) * s, 1.5))
			var ik2: String = str(CTRL_ICONS.get(cid, ""))
			if not ik2.is_empty():
				VectorIconDrawer.draw_icon(canvas, ik2, c, r * 1.02, ic_col, maxf(1.8 * s, 1.5))

		# Crisp gold selection ring & corner brackets around selected control
		if is_sel:
			var sel_r: Rect2 = rect.grow(5.0 * s)
			VectorIconDrawer.batch_rect_outline(sel_r, Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.92), maxf(2.0 * s, 1.6))
			var arm: float = 8.0 * s
			var p0: Vector2 = sel_r.position
			var p1: Vector2 = sel_r.end
			VectorIconDrawer.batch_rect_filled(Rect2(p0.x - 1.0, p0.y - 1.0, arm, 2.5 * s), COL_GOLD)
			VectorIconDrawer.batch_rect_filled(Rect2(p0.x - 1.0, p0.y - 1.0, 2.5 * s, arm), COL_GOLD)
			VectorIconDrawer.batch_rect_filled(Rect2(p1.x - arm + 1.0, p1.y - 2.5 * s + 1.0, arm, 2.5 * s), COL_GOLD)
			VectorIconDrawer.batch_rect_filled(Rect2(p1.x - 2.5 * s + 1.0, p1.y - arm + 1.0, 2.5 * s, arm), COL_GOLD)

		# Small Vietnamese label tag underneath each preview control
		if font != null:
			var lbl: String = str(CTRL_LABELS.get(cid, cid.to_upper()))
			if not vis:
				lbl = lbl + " (ẨN)"
			var fs: int = maxi(8, int(round((10.0 if is_sel else 8.5) * s)))
			var tw: float = font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
			var ly: float = rect.end.y + 12.0 * s
			if ly > vp.y - 6.0:
				ly = rect.position.y - 5.0 * s
			if is_sel:
				var tag_r: Rect2 = Rect2(c.x - tw * 0.5 - 5.0 * s, ly - 10.5 * s, tw + 10.0 * s, 14.0 * s)
				VectorIconDrawer.batch_rect_filled(tag_r, Color(0.05, 0.07, 0.06, 0.88))
				VectorIconDrawer.batch_rect_outline(tag_r, COL_GOLD, 1.5)
			text_queue.append({
				"pos": Vector2(c.x - tw * 0.5, ly),
				"text": lbl,
				"size": fs,
				"color": COL_GOLD if is_sel else (COL_TEXT_DIM if vis else Color(COL_CRIMSON.r, COL_CRIMSON.g, COL_CRIMSON.b, 0.82)),
			})

	# Subtle bottom helper hint
	if font != null:
		var hint: String = "CHẠM & KÉO NÚT BẤT KỲ ĐỂ SẮP XẾP  |  DÙNG THANH TRÊN ĐỂ CHỈNH CỠ, ĐỘ MỜ HOẶC CHỌN MẪU 2/3/4 NGÓN"
		var hfs: int = maxi(9, int(round(10.5 * s)))
		var htw: float = font.get_string_size(hint, HORIZONTAL_ALIGNMENT_CENTER, -1, hfs).x
		text_queue.append({
			"pos": Vector2(vp.x * 0.5 - htw * 0.5, _safe_top + 98.0),
			"text": hint,
			"size": hfs,
			"color": Color(COL_TEXT_DIM.r, COL_TEXT_DIM.g, COL_TEXT_DIM.b, 0.72),
		})

	VectorIconDrawer.flush_batch(canvas)

	if font != null:
		for item in text_queue:
			canvas.draw_string(
				font,
				item["pos"] as Vector2,
				str(item["text"]),
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				int(item["size"]),
				item["color"] as Color
			)


# ==============================================================================
# STATE, STYLING & AUTOLOAD HELPERS
# ==============================================================================

func _get_ctrl_cfg(ctrl_id: String) -> Dictionary:
	var cs: Node = _state()
	if cs != null and cs.has_method("get_hud_control_config"):
		var raw: Variant = cs.call("get_hud_control_config", ctrl_id)
		if raw is Dictionary:
			return raw as Dictionary
	return {"x": 0.5, "y": 0.5, "scale": 1.0, "alpha": 0.85, "visible": true}


func _write_ctrl_override(ctrl_id: String, norm_pos: Vector2, sc: float, al: float, vis: bool) -> void:
	var cs: Node = _state()
	if cs != null and cs.has_method("set_hud_control_override"):
		cs.call("set_hud_control_override", ctrl_id, norm_pos, sc, al, vis)


func _create_button(label_text: String, min_sz: Vector2, is_primary: bool) -> Button:
	var btn: Button = Button.new()
	btn.text = label_text
	btn.custom_minimum_size = min_sz
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", 11)
	if is_primary:
		btn.add_theme_stylebox_override("normal", _make_panel_style(COL_AMBER, COL_GOLD, 1))
		btn.add_theme_stylebox_override("hover", _make_panel_style(COL_AMBER_HOT, COL_GOLD, 2))
		btn.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.74, 0.36, 0.09, 1.0), COL_GOLD, 1))
		btn.add_theme_color_override("font_color", Color(0.05, 0.06, 0.05, 1.0))
		btn.add_theme_color_override("font_hover_color", Color(0.04, 0.05, 0.04, 1.0))
	else:
		btn.add_theme_stylebox_override("normal", _make_panel_style(COL_PANEL_DARK, COL_BORDER, 1))
		btn.add_theme_stylebox_override("hover", _make_panel_style(Color(0.14, 0.17, 0.15, 0.94), COL_AMBER, 1))
		btn.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.22, 0.15, 0.08, 0.94), COL_GOLD, 1))
		btn.add_theme_color_override("font_color", COL_TEXT)
		btn.add_theme_color_override("font_hover_color", COL_GOLD)
	return btn


func _style_toggle(btn: Button, active: bool, accent: Color) -> void:
	if not is_instance_valid(btn):
		return
	var bg: Color = Color(accent.r * 0.28, accent.g * 0.28, accent.b * 0.22, 0.92) if active else COL_PANEL_DARK
	var bd: Color = accent if active else COL_BORDER
	btn.add_theme_stylebox_override("normal", _make_panel_style(bg, bd, 2 if active else 1))
	btn.add_theme_stylebox_override("hover", _make_panel_style(Color(0.16, 0.19, 0.17, 0.95), COL_GOLD, 2))
	btn.add_theme_color_override("font_color", COL_TEXT if active else COL_TEXT_DIM)


func _make_panel_style(bg: Color, border: Color, bw: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.corner_radius_top_left = 2
	sb.corner_radius_top_right = 2
	sb.corner_radius_bottom_left = 2
	sb.corner_radius_bottom_right = 2
	return sb


func _eb() -> Node:
	if not is_instance_valid(_cached_eb) and is_inside_tree():
		_cached_eb = get_node_or_null("/root/EventBus")
	return _cached_eb


func _state() -> Node:
	if not is_instance_valid(_cached_state) and is_inside_tree():
		_cached_state = get_node_or_null("/root/CampaignState")
	return _cached_state


func _audio() -> Node:
	if not is_instance_valid(_cached_audio) and is_inside_tree():
		_cached_audio = get_node_or_null("/root/AudioManager")
	return _cached_audio


func _play_ui_click() -> void:
	var au: Node = _audio()
	if au != null and au.has_method("play_ui_click"):
		au.call("play_ui_click")
