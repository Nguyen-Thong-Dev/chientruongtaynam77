class_name PauseAndSettingsUI
extends Control

# AAA Battlefield 6 Tactical Pause & Mobile/PC Settings Overlay.
# 100% zero emoji/dingbat -- crisp VectorIconDrawer glyphs + tactical slate glass UI.
# Runs with PROCESS_MODE_ALWAYS so all sliders/buttons respond while SceneTree is paused.

signal closed()

const MIN_SAFE_PAD_X: float = 32.0
const MIN_SAFE_PAD_Y: float = 18.0

const COL_BACKDROP: Color = Color(0.02, 0.04, 0.03, 0.78)
const COL_BG_SLATE: Color = Color(0.06, 0.08, 0.07, 0.94)
const COL_BG_DARK: Color = Color(0.04, 0.06, 0.05, 0.94)
const COL_AMBER: Color = Color(0.92, 0.48, 0.14, 1.0)
const COL_AMBER_HOT: Color = Color(0.98, 0.58, 0.18, 1.0)
const COL_GOLD: Color = Color(0.98, 0.78, 0.24, 1.0)
const COL_EMERALD: Color = Color(0.24, 0.82, 0.48, 1.0)
const COL_CRIMSON: Color = Color(0.90, 0.24, 0.22, 1.0)
const COL_TEXT: Color = Color(0.94, 0.92, 0.87, 1.0)
const COL_TEXT_DIM: Color = Color(0.74, 0.76, 0.71, 0.86)
const COL_BORDER: Color = Color(0.56, 0.62, 0.56, 0.38)


class SettingsGlyph extends Control:
	var icon_name: String = "settings"
	var icon_color: Color = Color(0.92, 0.48, 0.14, 1.0)

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var sz: float = minf(size.x, size.y) * 0.84
		VectorIconDrawer.draw_icon(self, icon_name, c, sz, icon_color, 2.0)


var _in_battle: bool = false
var _syncing_ui: bool = false
var _nav_request_pending: bool = false

var _margin_root: MarginContainer = null
var _modal_panel: PanelContainer = null
var _lbl_title: Label = null
var _battle_actions_box: VBoxContainer = null
var _btn_close_top: Button = null

# Live Settings Controls
var _sld_sensitivity: HSlider = null
var _lbl_sensitivity_val: Label = null
var _sld_aim_assist: HSlider = null
var _lbl_aim_assist_val: Label = null
var _btn_fps_30: Button = null
var _btn_fps_60: Button = null
var _btn_touch_toggle: Button = null
var _btn_ads_mode_toggle: Button = null
var _btn_left_fire_toggle: Button = null
var _btn_hud_editor: Button = null
var _sld_vol_master: HSlider = null
var _lbl_vol_master_val: Label = null
var _sld_vol_sfx: HSlider = null
var _lbl_vol_sfx_val: Label = null
var _sld_vol_music: HSlider = null
var _lbl_vol_music_val: Label = null
var _btn_hq_audio_toggle: Button = null

var _cached_eb: Node = null
var _cached_state: Node = null
var _cached_audio: Node = null
var _cached_dlc: Node = null
var _signals_connected: bool = false


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	name = "PauseAndSettingsUI"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	_build_ui()
	_connect_event_bus()
	_apply_safe_margins()
	resized.connect(_apply_safe_margins)


func _exit_tree() -> void:
	_disconnect_event_bus()
	_cached_eb = null
	_cached_state = null
	_cached_audio = null
	_cached_dlc = null


func _input(event: InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventMouseMotion) and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if not is_visible_in_tree():
		return
	if _is_pause_cancel_event(event):
		close_panel()
		_mark_viewport_handled()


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


func open_pause(in_battle: bool) -> void:
	_in_battle = in_battle
	_nav_request_pending = false
	if is_instance_valid(_lbl_title):
		_lbl_title.text = "TẠM DỪNG & CÀI ĐẶT" if in_battle else "CÀI ĐẶT HỆ THỐNG"
	if is_instance_valid(_battle_actions_box):
		_battle_actions_box.visible = in_battle
	if is_instance_valid(_btn_close_top):
		_btn_close_top.text = "TIẾP TỤC" if in_battle else "ĐÓNG"

	_pull_values_from_state()
	_apply_safe_margins()
	visible = true


func open_settings_only() -> void:
	open_pause(false)


func close_panel() -> void:
	if not visible:
		return
	_save_state()
	_play_ui_click()
	visible = false
	closed.emit()


# ==============================================================================
# UI TREE CONSTRUCTION
# ==============================================================================

func _build_ui() -> void:
	var backdrop: ColorRect = ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = COL_BACKDROP
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	_margin_root = MarginContainer.new()
	_margin_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_margin_root)

	var center_box: CenterContainer = CenterContainer.new()
	center_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_margin_root.add_child(center_box)

	_modal_panel = PanelContainer.new()
	_modal_panel.name = "PauseModalPanel"
	_modal_panel.custom_minimum_size = Vector2(840.0, 560.0)
	_modal_panel.add_theme_stylebox_override("panel", _make_panel_style(COL_BG_SLATE, COL_BORDER, 1))
	center_box.add_child(_modal_panel)

	var root_v: VBoxContainer = VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 0)
	_modal_panel.add_child(root_v)

	# Top Battlefield Amber Accent Bar
	var top_bar_accent: ColorRect = ColorRect.new()
	top_bar_accent.custom_minimum_size = Vector2(0.0, 4.0)
	top_bar_accent.color = COL_AMBER
	root_v.add_child(top_bar_accent)

	var pad: MarginContainer = MarginContainer.new()
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 24)
	pad.add_theme_constant_override("margin_right", 24)
	pad.add_theme_constant_override("margin_top", 16)
	pad.add_theme_constant_override("margin_bottom", 16)
	root_v.add_child(pad)

	var inner_v: VBoxContainer = VBoxContainer.new()
	inner_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inner_v.add_theme_constant_override("separation", 14)
	pad.add_child(inner_v)

	# --- HEADER ROW ---
	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	inner_v.add_child(hdr)

	var gear: SettingsGlyph = SettingsGlyph.new()
	gear.custom_minimum_size = Vector2(26.0, 26.0)
	hdr.add_child(gear)

	_lbl_title = Label.new()
	_lbl_title.text = "CÀI ĐẶT HỆ THỐNG"
	_lbl_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_title.add_theme_font_size_override("font_size", 22)
	_lbl_title.add_theme_color_override("font_color", COL_TEXT)
	hdr.add_child(_lbl_title)

	_btn_close_top = _create_button("ĐÓNG", Vector2(116.0, 36.0), false)
	_btn_close_top.pressed.connect(close_panel)
	hdr.add_child(_btn_close_top)

	var div_top: ColorRect = ColorRect.new()
	div_top.custom_minimum_size = Vector2(0.0, 1.0)
	div_top.color = COL_BORDER
	inner_v.add_child(div_top)

	# --- MAIN TWO-COLUMN CONTENT ---
	var cols: HBoxContainer = HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 20)
	inner_v.add_child(cols)

	# LEFT COLUMN: Battle Actions (if in_battle) + Controls Guide
	var left_col: VBoxContainer = VBoxContainer.new()
	left_col.custom_minimum_size = Vector2(280.0, 0.0)
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 12)
	cols.add_child(left_col)

	_battle_actions_box = VBoxContainer.new()
	_battle_actions_box.name = "BattleActionsBox"
	_battle_actions_box.add_theme_constant_override("separation", 9)
	left_col.add_child(_battle_actions_box)

	var lbl_cmd: Label = Label.new()
	lbl_cmd.text = "CHỈ HUY TRẬN ĐẤU"
	lbl_cmd.add_theme_font_size_override("font_size", 11)
	lbl_cmd.add_theme_color_override("font_color", COL_AMBER)
	_battle_actions_box.add_child(lbl_cmd)

	var btn_resume: Button = _create_button("TIẾP TỤC CHIẾN ĐẤU", Vector2(0.0, 44.0), true)
	btn_resume.pressed.connect(close_panel)
	_battle_actions_box.add_child(btn_resume)

	var btn_restart: Button = _create_button("CHƠI LẠI CHƯƠNG", Vector2(0.0, 38.0), false)
	btn_restart.pressed.connect(_on_restart_pressed)
	_battle_actions_box.add_child(btn_restart)

	var btn_menu: Button = _create_button("VỀ MENU CHÍNH", Vector2(0.0, 38.0), false)
	btn_menu.pressed.connect(_on_return_menu_pressed)
	_battle_actions_box.add_child(btn_menu)

	# Compact Controls Guide Panel
	var guide_panel: PanelContainer = PanelContainer.new()
	guide_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	guide_panel.add_theme_stylebox_override("panel", _make_panel_style(COL_BG_DARK, COL_BORDER, 1))
	left_col.add_child(guide_panel)

	var guide_m: MarginContainer = MarginContainer.new()
	guide_m.add_theme_constant_override("margin_left", 12)
	guide_m.add_theme_constant_override("margin_right", 12)
	guide_m.add_theme_constant_override("margin_top", 10)
	guide_m.add_theme_constant_override("margin_bottom", 10)
	guide_panel.add_child(guide_m)

	var guide_v: VBoxContainer = VBoxContainer.new()
	guide_v.add_theme_constant_override("separation", 6)
	guide_m.add_child(guide_v)

	var lbl_guide_hdr: Label = Label.new()
	lbl_guide_hdr.text = "HƯỚNG DẪN ĐIỀU KHIỂN"
	lbl_guide_hdr.add_theme_font_size_override("font_size", 12)
	lbl_guide_hdr.add_theme_color_override("font_color", COL_GOLD)
	guide_v.add_child(lbl_guide_hdr)

	var lbl_pc: Label = Label.new()
	lbl_pc.text = "PC: WASD Di chuyển | Shift Chạy | C Ngồi | Z Nằm | Space Vượt rào | Q Đánh dấu Ping | V Chế độ bắn | H Băng bó | F Kéo & Cứu | B Cối 82mm | R Nạp đạn | G/T Lựu đạn & Đổi loại | 1-3 Đổi súng."
	lbl_pc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_pc.add_theme_font_size_override("font_size", 11)
	lbl_pc.add_theme_color_override("font_color", COL_TEXT)
	guide_v.add_child(lbl_pc)

	var lbl_mob: Label = Label.new()
	lbl_mob.text = "MOBILE: Cần trái di chuyển (đẩy viền ngoài để Xung kích) | Vuốt nửa phải xoay tâm | Giữ Bắn phải để vừa bắn vừa ngắm | Chạm Đánh dấu (Ping) chỉ điểm cho Tiểu đội 3 | Tùy chỉnh vị trí mọi nút trong TÙY CHỈNH NÚT BẤM (HUD)."
	lbl_mob.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_mob.add_theme_font_size_override("font_size", 11)
	lbl_mob.add_theme_color_override("font_color", COL_TEXT_DIM)
	guide_v.add_child(lbl_mob)

	# RIGHT COLUMN: Live Tactical & Audio Settings
	var right_scroll: ScrollContainer = ScrollContainer.new()
	right_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cols.add_child(right_scroll)

	var right_col: VBoxContainer = VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 12)
	right_scroll.add_child(right_col)

	var lbl_sec_ctrl: Label = Label.new()
	lbl_sec_ctrl.text = "ĐIỀU KHIỂN & HIỆU NĂNG MOBILE"
	lbl_sec_ctrl.add_theme_font_size_override("font_size", 11)
	lbl_sec_ctrl.add_theme_color_override("font_color", COL_AMBER)
	right_col.add_child(lbl_sec_ctrl)

	var sens_pair: Dictionary = _add_slider_row(right_col, "Độ nhạy xoay tâm", 0.30, 2.50, 0.05, _on_sensitivity_changed)
	_sld_sensitivity = sens_pair.get("slider") as HSlider
	_lbl_sensitivity_val = sens_pair.get("value_lbl") as Label

	var aa_pair: Dictionary = _add_slider_row(right_col, "Hỗ trợ ngắm Mobile", 0.00, 1.00, 0.05, _on_aim_assist_changed)
	_sld_aim_assist = aa_pair.get("slider") as HSlider
	_lbl_aim_assist_val = aa_pair.get("value_lbl") as Label

	# FPS Toggle Row
	var fps_row: HBoxContainer = HBoxContainer.new()
	fps_row.add_theme_constant_override("separation", 10)
	right_col.add_child(fps_row)

	var lbl_fps: Label = Label.new()
	lbl_fps.text = "Tốc độ khung hình"
	lbl_fps.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_fps.add_theme_font_size_override("font_size", 13)
	lbl_fps.add_theme_color_override("font_color", COL_TEXT)
	fps_row.add_child(lbl_fps)

	_btn_fps_30 = _create_button("30 FPS", Vector2(92.0, 32.0), false)
	_btn_fps_30.pressed.connect(func() -> void: _set_target_fps(GameConstants.TARGET_FPS_BALANCED))
	fps_row.add_child(_btn_fps_30)

	_btn_fps_60 = _create_button("60 FPS", Vector2(92.0, 32.0), false)
	_btn_fps_60.pressed.connect(func() -> void: _set_target_fps(GameConstants.TARGET_FPS_HIGH))
	fps_row.add_child(_btn_fps_60)

	# Touch Controls Visibility Toggle Row
	var touch_row: HBoxContainer = HBoxContainer.new()
	touch_row.add_theme_constant_override("separation", 10)
	right_col.add_child(touch_row)

	var lbl_touch: Label = Label.new()
	lbl_touch.text = "Hiện phím cảm ứng trên màn hình"
	lbl_touch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_touch.add_theme_font_size_override("font_size", 13)
	lbl_touch.add_theme_color_override("font_color", COL_TEXT)
	touch_row.add_child(lbl_touch)

	_btn_touch_toggle = _create_button("ĐANG BẬT", Vector2(124.0, 32.0), false)
	_btn_touch_toggle.pressed.connect(_on_toggle_touch_controls)
	touch_row.add_child(_btn_touch_toggle)

	# ADS Hold vs Tap Mode Toggle Row
	var ads_row: HBoxContainer = HBoxContainer.new()
	ads_row.add_theme_constant_override("separation", 10)
	right_col.add_child(ads_row)

	var lbl_ads_mode: Label = Label.new()
	lbl_ads_mode.text = "Chế độ ngắm ADS: CHẠM / GIỮ"
	lbl_ads_mode.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_ads_mode.add_theme_font_size_override("font_size", 13)
	lbl_ads_mode.add_theme_color_override("font_color", COL_TEXT)
	ads_row.add_child(lbl_ads_mode)

	_btn_ads_mode_toggle = _create_button("CHẠM", Vector2(124.0, 32.0), false)
	_btn_ads_mode_toggle.pressed.connect(_on_toggle_ads_hold_mode)
	ads_row.add_child(_btn_ads_mode_toggle)

	# Left Fire Button Toggle Row
	var lfire_row: HBoxContainer = HBoxContainer.new()
	lfire_row.add_theme_constant_override("separation", 10)
	right_col.add_child(lfire_row)

	var lbl_lfire: Label = Label.new()
	lbl_lfire.text = "Hiện nút bắn phụ (Trái)"
	lbl_lfire.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_lfire.add_theme_font_size_override("font_size", 13)
	lbl_lfire.add_theme_color_override("font_color", COL_TEXT)
	lfire_row.add_child(lbl_lfire)

	_btn_left_fire_toggle = _create_button("ĐANG BẬT", Vector2(124.0, 32.0), false)
	_btn_left_fire_toggle.pressed.connect(_on_toggle_left_fire_button)
	lfire_row.add_child(_btn_left_fire_toggle)

	# Prominent Tactical HUD Layout Editor Launch Button
	_btn_hud_editor = _create_button("TÙY CHỈNH NÚT BẤM (HUD)", Vector2(0.0, 40.0), true)
	_btn_hud_editor.name = "BtnOpenHUDEditor"
	_btn_hud_editor.pressed.connect(_on_open_hud_editor_pressed)
	right_col.add_child(_btn_hud_editor)

	var div_audio: ColorRect = ColorRect.new()
	div_audio.custom_minimum_size = Vector2(0.0, 1.0)
	div_audio.color = COL_BORDER
	right_col.add_child(div_audio)

	var lbl_sec_audio: Label = Label.new()
	lbl_sec_audio.text = "ÂM THANH CHIẾN TRƯỜNG"
	lbl_sec_audio.add_theme_font_size_override("font_size", 11)
	lbl_sec_audio.add_theme_color_override("font_color", COL_AMBER)
	right_col.add_child(lbl_sec_audio)

	var vm_pair: Dictionary = _add_slider_row(right_col, "Âm lượng Tổng", 0.0, 1.0, 0.05, _on_master_vol_changed)
	_sld_vol_master = vm_pair.get("slider") as HSlider
	_lbl_vol_master_val = vm_pair.get("value_lbl") as Label

	var vs_pair: Dictionary = _add_slider_row(right_col, "Âm lượng Hiệu ứng (SFX)", 0.0, 1.0, 0.05, _on_sfx_vol_changed)
	_sld_vol_sfx = vs_pair.get("slider") as HSlider
	_lbl_vol_sfx_val = vs_pair.get("value_lbl") as Label

	var vmu_pair: Dictionary = _add_slider_row(right_col, "Âm lượng Nhạc nền", 0.0, 1.0, 0.05, _on_music_vol_changed)
	_sld_vol_music = vmu_pair.get("slider") as HSlider
	_lbl_vol_music_val = vmu_pair.get("value_lbl") as Label

	# HQ Audio DLC Live Control Row
	var hq_audio_row: HBoxContainer = HBoxContainer.new()
	hq_audio_row.add_theme_constant_override("separation", 10)
	right_col.add_child(hq_audio_row)

	var lbl_hq_audio: Label = Label.new()
	lbl_hq_audio.text = "Gói Âm thanh HQ (DLC)"
	lbl_hq_audio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_hq_audio.add_theme_font_size_override("font_size", 13)
	lbl_hq_audio.add_theme_color_override("font_color", COL_TEXT)
	hq_audio_row.add_child(lbl_hq_audio)

	_btn_hq_audio_toggle = _create_button("TẢI GÓI HQ", Vector2(152.0, 32.0), false)
	_btn_hq_audio_toggle.name = "BtnHQAudioToggle"
	_btn_hq_audio_toggle.pressed.connect(_on_hq_audio_button_pressed)
	hq_audio_row.add_child(_btn_hq_audio_toggle)


func _add_slider_row(
	parent: VBoxContainer,
	title_text: String,
	min_v: float,
	max_v: float,
	step_v: float,
	callback: Callable
) -> Dictionary:
	var row: VBoxContainer = VBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	parent.add_child(row)

	var top: HBoxContainer = HBoxContainer.new()
	row.add_child(top)

	var lbl_t: Label = Label.new()
	lbl_t.text = title_text
	lbl_t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_t.add_theme_font_size_override("font_size", 13)
	lbl_t.add_theme_color_override("font_color", COL_TEXT)
	top.add_child(lbl_t)

	var lbl_v: Label = Label.new()
	lbl_v.text = "100%"
	lbl_v.add_theme_font_size_override("font_size", 13)
	lbl_v.add_theme_color_override("font_color", COL_GOLD)
	top.add_child(lbl_v)

	var sld: HSlider = HSlider.new()
	sld.min_value = min_v
	sld.max_value = max_v
	sld.step = step_v
	sld.custom_minimum_size = Vector2(0.0, 22.0)
	sld.focus_mode = Control.FOCUS_NONE
	sld.value_changed.connect(callback)
	row.add_child(sld)

	return {"slider": sld, "value_lbl": lbl_v}


# ==============================================================================
# LIVE SETTINGS SYNC & CALLBACKS
# ==============================================================================

func _pull_values_from_state() -> void:
	_syncing_ui = true
	var cs: Node = _state()
	var sens: float = 1.0
	var aa: float = 0.75
	var fps_val: int = GameConstants.TARGET_FPS_HIGH
	var touch_vis: bool = true
	var ads_hold: bool = false
	var show_lfire: bool = true
	var v_master: float = 0.85
	var v_sfx: float = 0.90
	var v_music: float = 0.65
	var hq_audio_en: bool = true

	if cs != null:
		if "look_sensitivity" in cs:
			sens = clampf(float(cs.get("look_sensitivity")), 0.30, 2.50)
		if "aim_assist_strength" in cs:
			aa = clampf(float(cs.get("aim_assist_strength")), 0.0, 1.0)
		if "target_fps" in cs:
			fps_val = int(cs.get("target_fps"))
		if "show_touch_controls" in cs:
			touch_vis = bool(cs.get("show_touch_controls"))
		if "ads_hold_mode" in cs:
			ads_hold = bool(cs.get("ads_hold_mode"))
		if "show_left_fire_button" in cs:
			show_lfire = bool(cs.get("show_left_fire_button"))
		if "master_volume" in cs:
			v_master = clampf(float(cs.get("master_volume")), 0.0, 1.0)
		if "sfx_volume" in cs:
			v_sfx = clampf(float(cs.get("sfx_volume")), 0.0, 1.0)
		if "music_volume" in cs:
			v_music = clampf(float(cs.get("music_volume")), 0.0, 1.0)
		if "enable_hq_audio" in cs:
			hq_audio_en = bool(cs.get("enable_hq_audio"))

	if is_instance_valid(_sld_sensitivity):
		_sld_sensitivity.value = sens
	if is_instance_valid(_lbl_sensitivity_val):
		_lbl_sensitivity_val.text = "%.2fx" % sens
	if is_instance_valid(_sld_aim_assist):
		_sld_aim_assist.value = aa
	if is_instance_valid(_lbl_aim_assist_val):
		_lbl_aim_assist_val.text = "%d%%" % int(round(aa * 100.0))
	if is_instance_valid(_sld_vol_master):
		_sld_vol_master.value = v_master
	if is_instance_valid(_lbl_vol_master_val):
		_lbl_vol_master_val.text = "%d%%" % int(round(v_master * 100.0))
	if is_instance_valid(_sld_vol_sfx):
		_sld_vol_sfx.value = v_sfx
	if is_instance_valid(_lbl_vol_sfx_val):
		_lbl_vol_sfx_val.text = "%d%%" % int(round(v_sfx * 100.0))
	if is_instance_valid(_sld_vol_music):
		_sld_vol_music.value = v_music
	if is_instance_valid(_lbl_vol_music_val):
		_lbl_vol_music_val.text = "%d%%" % int(round(v_music * 100.0))

	_style_fps_buttons(fps_val)
	_style_touch_toggle_button(touch_vis)
	_style_ads_mode_button(ads_hold)
	_style_left_fire_button(show_lfire)
	_style_hq_audio_button(_is_hq_audio_pack_installed(), hq_audio_en)
	_syncing_ui = false


func _on_sensitivity_changed(val: float) -> void:
	if is_instance_valid(_lbl_sensitivity_val):
		_lbl_sensitivity_val.text = "%.2fx" % val
	if _syncing_ui:
		return
	var cs: Node = _state()
	if cs != null and "look_sensitivity" in cs:
		cs.set("look_sensitivity", clampf(val, 0.30, 2.50))


func _on_aim_assist_changed(val: float) -> void:
	if is_instance_valid(_lbl_aim_assist_val):
		_lbl_aim_assist_val.text = "%d%%" % int(round(val * 100.0))
	if _syncing_ui:
		return
	var cs: Node = _state()
	if cs != null and "aim_assist_strength" in cs:
		cs.set("aim_assist_strength", clampf(val, 0.0, 1.0))


func _set_target_fps(fps_val: int) -> void:
	_play_ui_click()
	var cs: Node = _state()
	if cs != null:
		if "target_fps" in cs:
			cs.set("target_fps", fps_val)
		if cs.has_method("apply_runtime_settings"):
			cs.call("apply_runtime_settings")
		if cs.has_method("save_progress"):
			cs.call("save_progress")
	_style_fps_buttons(fps_val)


func _on_toggle_touch_controls() -> void:
	_play_ui_click()
	var next_vis: bool = true
	var cs: Node = _state()
	if cs != null and "show_touch_controls" in cs:
		next_vis = not bool(cs.get("show_touch_controls"))
		cs.set("show_touch_controls", next_vis)
		if cs.has_method("save_progress"):
			cs.call("save_progress")
	_style_touch_toggle_button(next_vis)


func _on_toggle_ads_hold_mode() -> void:
	_play_ui_click()
	var next_hold: bool = true
	var cs: Node = _state()
	if cs != null and "ads_hold_mode" in cs:
		next_hold = not bool(cs.get("ads_hold_mode"))
		cs.set("ads_hold_mode", next_hold)
		if cs.has_method("save_progress"):
			cs.call("save_progress")
	_style_ads_mode_button(next_hold)


func _on_toggle_left_fire_button() -> void:
	_play_ui_click()
	var next_show: bool = true
	var cs: Node = _state()
	if cs != null:
		if "show_left_fire_button" in cs:
			next_show = not bool(cs.get("show_left_fire_button"))
			cs.set("show_left_fire_button", next_show)
		var cfg: Dictionary = {}
		if cs.has_method("get_hud_control_config"):
			var raw: Variant = cs.call("get_hud_control_config", "fire_left")
			if raw is Dictionary:
				cfg = raw as Dictionary
		var hl_v: Variant = cs.get("hud_layout")
		if hl_v is Dictionary:
			var hl: Dictionary = hl_v as Dictionary
			var fl_entry: Dictionary = cfg.duplicate(true)
			fl_entry["visible"] = next_show
			hl["fire_left"] = fl_entry
			cs.set("hud_layout", hl)
		if cs.has_method("save_progress"):
			cs.call("save_progress")
	var eb: Node = _eb()
	if eb != null and eb.has_signal("hud_layout_changed"):
		eb.emit_signal("hud_layout_changed")
	_style_left_fire_button(next_show)


func _on_open_hud_editor_pressed() -> void:
	_save_state()
	_play_ui_click()
	var eb: Node = _eb()
	if eb != null and eb.has_signal("request_open_hud_editor"):
		eb.emit_signal("request_open_hud_editor")


func get_hud_editor_button() -> Button:
	return _btn_hud_editor


func get_ads_mode_button() -> Button:
	return _btn_ads_mode_toggle


func get_left_fire_button() -> Button:
	return _btn_left_fire_toggle


func get_hq_audio_button() -> Button:
	return _btn_hq_audio_toggle


func refresh_hq_audio_state() -> void:
	var hq_audio_en: bool = true
	var cs: Node = _state()
	if cs != null and "enable_hq_audio" in cs:
		hq_audio_en = bool(cs.get("enable_hq_audio"))
	_style_hq_audio_button(_is_hq_audio_pack_installed(), hq_audio_en)


func _is_hq_audio_pack_installed() -> bool:
	var dlc: Node = _dlc()
	if dlc != null and dlc.has_method("is_pack_installed"):
		return bool(dlc.call("is_pack_installed", GameConstants.DLC_PACK_AUDIO_HQ))
	return false


func _on_hq_audio_button_pressed() -> void:
	if _is_hq_audio_pack_installed():
		var next_hq: bool = true
		var cs: Node = _state()
		if cs != null and "enable_hq_audio" in cs:
			next_hq = not bool(cs.get("enable_hq_audio"))
			cs.set("enable_hq_audio", next_hq)
			if cs.has_method("save_progress"):
				cs.call("save_progress")
		var eb: Node = _eb()
		if eb != null and eb.has_signal("dlc_audio_hq_toggled"):
			eb.emit_signal("dlc_audio_hq_toggled", next_hq)
		var au: Node = _audio()
		if au != null and au.has_method("reload_audio_streams"):
			au.call("reload_audio_streams")
		_play_ui_click()
		_style_hq_audio_button(true, next_hq)
	else:
		_save_state()
		_play_ui_click()
		var eb: Node = _eb()
		if eb != null and eb.has_signal("request_open_resource_manager"):
			eb.emit_signal("request_open_resource_manager", GameConstants.DLC_PACK_AUDIO_HQ, false)
		if not _in_battle and visible:
			visible = false
			closed.emit()


func _on_master_vol_changed(val: float) -> void:
	if is_instance_valid(_lbl_vol_master_val):
		_lbl_vol_master_val.text = "%d%%" % int(round(val * 100.0))
	if _syncing_ui:
		return
	var cs: Node = _state()
	if cs != null and "master_volume" in cs:
		cs.set("master_volume", clampf(val, 0.0, 1.0))
	_apply_audio_volumes()


func _on_sfx_vol_changed(val: float) -> void:
	if is_instance_valid(_lbl_vol_sfx_val):
		_lbl_vol_sfx_val.text = "%d%%" % int(round(val * 100.0))
	if _syncing_ui:
		return
	var cs: Node = _state()
	if cs != null and "sfx_volume" in cs:
		cs.set("sfx_volume", clampf(val, 0.0, 1.0))
	_apply_audio_volumes()


func _on_music_vol_changed(val: float) -> void:
	if is_instance_valid(_lbl_vol_music_val):
		_lbl_vol_music_val.text = "%d%%" % int(round(val * 100.0))
	if _syncing_ui:
		return
	var cs: Node = _state()
	if cs != null and "music_volume" in cs:
		cs.set("music_volume", clampf(val, 0.0, 1.0))
	_apply_audio_volumes()


func _on_restart_pressed() -> void:
	if _nav_request_pending:
		return
	_nav_request_pending = true
	_save_state()
	_play_ui_click()
	visible = false
	var eb: Node = _eb()
	if eb != null and eb.has_signal("request_restart_chapter"):
		eb.call_deferred("emit_signal", "request_restart_chapter")
	else:
		_nav_request_pending = false
		var tree_r: SceneTree = get_tree()
		if tree_r != null:
			tree_r.paused = false
		closed.emit()


func _on_return_menu_pressed() -> void:
	if _nav_request_pending:
		return
	_nav_request_pending = true
	_save_state()
	_play_ui_click()
	visible = false
	var eb: Node = _eb()
	if eb != null and eb.has_signal("request_return_to_menu"):
		eb.call_deferred("emit_signal", "request_return_to_menu")
	else:
		_nav_request_pending = false
		var tree_m: SceneTree = get_tree()
		if tree_m != null:
			tree_m.paused = false
		closed.emit()


# ==============================================================================
# STYLING, SAFE-AREA & AUTOLOAD HELPERS
# ==============================================================================

func _style_fps_buttons(fps_val: int) -> void:
	var is_30: bool = (fps_val <= 35)
	_apply_toggle_style(_btn_fps_30, is_30, COL_AMBER)
	_apply_toggle_style(_btn_fps_60, not is_30, COL_EMERALD)


func _style_touch_toggle_button(enabled: bool) -> void:
	if not is_instance_valid(_btn_touch_toggle):
		return
	_btn_touch_toggle.text = "ĐANG BẬT" if enabled else "ĐANG TẮT"
	_apply_toggle_style(_btn_touch_toggle, enabled, COL_EMERALD)


func _style_ads_mode_button(hold_mode: bool) -> void:
	if not is_instance_valid(_btn_ads_mode_toggle):
		return
	_btn_ads_mode_toggle.text = "GIỮ (HOLD)" if hold_mode else "CHẠM (TAP)"
	_apply_toggle_style(_btn_ads_mode_toggle, hold_mode, COL_AMBER)


func _style_left_fire_button(enabled: bool) -> void:
	if not is_instance_valid(_btn_left_fire_toggle):
		return
	_btn_left_fire_toggle.text = "ĐANG BẬT" if enabled else "ĐANG TẮT"
	_apply_toggle_style(_btn_left_fire_toggle, enabled, COL_EMERALD)


func _style_hq_audio_button(installed: bool, enabled: bool) -> void:
	if not is_instance_valid(_btn_hq_audio_toggle):
		return
	if installed:
		_btn_hq_audio_toggle.text = "HQ 44.1KHZ: BẬT" if enabled else "HQ 44.1KHZ: TẮT"
		_apply_toggle_style(_btn_hq_audio_toggle, enabled, COL_EMERALD)
	else:
		_btn_hq_audio_toggle.text = "TẢI GÓI HQ"
		_apply_toggle_style(_btn_hq_audio_toggle, true, COL_AMBER)


func _connect_event_bus() -> void:
	if _signals_connected:
		return
	var eb: Node = _eb()
	if eb == null:
		return
	if eb.has_signal("hud_layout_changed") and not eb.is_connected("hud_layout_changed", _on_hud_layout_changed):
		eb.connect("hud_layout_changed", _on_hud_layout_changed)
	if eb.has_signal("dlc_pack_installed") and not eb.is_connected("dlc_pack_installed", _on_dlc_audio_state_changed):
		eb.connect("dlc_pack_installed", _on_dlc_audio_state_changed)
	if eb.has_signal("dlc_pack_deleted") and not eb.is_connected("dlc_pack_deleted", _on_dlc_pack_deleted):
		eb.connect("dlc_pack_deleted", _on_dlc_pack_deleted)
	if eb.has_signal("dlc_audio_hq_toggled") and not eb.is_connected("dlc_audio_hq_toggled", _on_dlc_audio_hq_toggled):
		eb.connect("dlc_audio_hq_toggled", _on_dlc_audio_hq_toggled)
	_signals_connected = true


func _disconnect_event_bus() -> void:
	if not _signals_connected:
		return
	var eb: Node = _eb()
	if eb != null and is_instance_valid(eb):
		if eb.has_signal("hud_layout_changed") and eb.is_connected("hud_layout_changed", _on_hud_layout_changed):
			eb.disconnect("hud_layout_changed", _on_hud_layout_changed)
		if eb.has_signal("dlc_pack_installed") and eb.is_connected("dlc_pack_installed", _on_dlc_audio_state_changed):
			eb.disconnect("dlc_pack_installed", _on_dlc_audio_state_changed)
		if eb.has_signal("dlc_pack_deleted") and eb.is_connected("dlc_pack_deleted", _on_dlc_pack_deleted):
			eb.disconnect("dlc_pack_deleted", _on_dlc_pack_deleted)
		if eb.has_signal("dlc_audio_hq_toggled") and eb.is_connected("dlc_audio_hq_toggled", _on_dlc_audio_hq_toggled):
			eb.disconnect("dlc_audio_hq_toggled", _on_dlc_audio_hq_toggled)
	_signals_connected = false


func _on_hud_layout_changed() -> void:
	if visible:
		_pull_values_from_state()


func _on_dlc_audio_state_changed(pack_id: String) -> void:
	if pack_id == GameConstants.DLC_PACK_AUDIO_HQ and visible:
		_pull_values_from_state()


func _on_dlc_pack_deleted(pack_id: String, _freed_bytes: int) -> void:
	if pack_id == GameConstants.DLC_PACK_AUDIO_HQ and visible:
		_pull_values_from_state()


func _on_dlc_audio_hq_toggled(_enabled: bool) -> void:
	if visible:
		_pull_values_from_state()


func _apply_toggle_style(btn: Button, active: bool, accent: Color) -> void:
	if not is_instance_valid(btn):
		return
	var bg: Color = Color(accent.r * 0.28, accent.g * 0.28, accent.b * 0.22, 0.92) if active else COL_BG_DARK
	var bd: Color = accent if active else COL_BORDER
	btn.add_theme_stylebox_override("normal", _make_panel_style(bg, bd, 2 if active else 1))
	btn.add_theme_stylebox_override("hover", _make_panel_style(Color(0.16, 0.19, 0.17, 0.95), COL_GOLD, 2))
	btn.add_theme_color_override("font_color", COL_TEXT if active else COL_TEXT_DIM)


func _create_button(label_text: String, min_sz: Vector2, is_primary: bool) -> Button:
	var btn: Button = Button.new()
	btn.text = label_text
	btn.custom_minimum_size = min_sz
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", 14 if is_primary else 13)
	if is_primary:
		btn.add_theme_stylebox_override("normal", _make_panel_style(COL_AMBER, COL_GOLD, 1))
		btn.add_theme_stylebox_override("hover", _make_panel_style(COL_AMBER_HOT, COL_GOLD, 2))
		btn.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.74, 0.36, 0.09, 1.0), COL_GOLD, 1))
		btn.add_theme_color_override("font_color", Color(0.05, 0.06, 0.05, 1.0))
		btn.add_theme_color_override("font_hover_color", Color(0.04, 0.05, 0.04, 1.0))
	else:
		btn.add_theme_stylebox_override("normal", _make_panel_style(COL_BG_DARK, COL_BORDER, 1))
		btn.add_theme_stylebox_override("hover", _make_panel_style(Color(0.14, 0.17, 0.15, 0.94), COL_AMBER, 1))
		btn.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.22, 0.15, 0.08, 0.94), COL_GOLD, 1))
		btn.add_theme_color_override("font_color", COL_TEXT)
		btn.add_theme_color_override("font_hover_color", COL_GOLD)
	return btn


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


func _apply_safe_margins() -> void:
	if not is_instance_valid(_margin_root):
		return
	var vp: Vector2 = size
	if vp.x < 64.0 or vp.y < 64.0:
		vp = Vector2(1280.0, 720.0)

	var left_m: float = MIN_SAFE_PAD_X
	var right_m: float = MIN_SAFE_PAD_X
	var top_m: float = MIN_SAFE_PAD_Y
	var bot_m: float = MIN_SAFE_PAD_Y

	var win_sz: Vector2i = DisplayServer.window_get_size()
	var safe_r: Rect2i = DisplayServer.get_display_safe_area()
	if win_sz.x > 0 and win_sz.y > 0 and safe_r.size.x > 0 and safe_r.size.y > 0:
		var win_p: Vector2i = DisplayServer.window_get_position()
		var sx: float = vp.x / float(win_sz.x)
		var sy: float = vp.y / float(win_sz.y)
		left_m = maxf(MIN_SAFE_PAD_X, float(maxi(0, safe_r.position.x - win_p.x)) * sx + 12.0)
		right_m = maxf(MIN_SAFE_PAD_X, float(maxi(0, (win_p.x + win_sz.x) - (safe_r.position.x + safe_r.size.x))) * sx + 12.0)
		top_m = maxf(MIN_SAFE_PAD_Y, float(maxi(0, safe_r.position.y - win_p.y)) * sy + 8.0)
		bot_m = maxf(MIN_SAFE_PAD_Y, float(maxi(0, (win_p.y + win_sz.y) - (safe_r.position.y + safe_r.size.y))) * sy + 8.0)

	_margin_root.add_theme_constant_override("margin_left", int(round(left_m)))
	_margin_root.add_theme_constant_override("margin_right", int(round(right_m)))
	_margin_root.add_theme_constant_override("margin_top", int(round(top_m)))
	_margin_root.add_theme_constant_override("margin_bottom", int(round(bot_m)))

	if is_instance_valid(_modal_panel):
		var avail_w: float = maxf(vp.x - left_m - right_m, 480.0)
		var avail_h: float = maxf(vp.y - top_m - bot_m, 340.0)
		_modal_panel.custom_minimum_size = Vector2(minf(860.0, avail_w), minf(560.0, avail_h))


func _save_state() -> void:
	var cs: Node = _state()
	if cs != null and cs.has_method("save_progress"):
		cs.call("save_progress")


func _apply_audio_volumes() -> void:
	var au: Node = _audio()
	if au != null and au.has_method("apply_volume_settings"):
		au.call("apply_volume_settings")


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


func _dlc() -> Node:
	if not is_instance_valid(_cached_dlc) and is_inside_tree():
		_cached_dlc = get_node_or_null("/root/DLCManager")
	return _cached_dlc


func _play_ui_click() -> void:
	var au: Node = _audio()
	if au != null and au.has_method("play_ui_click"):
		au.call("play_ui_click")
