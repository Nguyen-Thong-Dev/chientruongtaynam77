class_name PauseAndSettingsUI
extends Control

# AAA Battlefield 6 Tactical Pause & 4-Tab Mobile/PC FPS Settings Overlay (V3.8.0).
# 100% zero emoji/dingbat -- crisp VectorIconDrawer glyphs + tactical slate glass UI.
# Runs with PROCESS_MODE_ALWAYS so all sliders/buttons respond while SceneTree is paused.

signal closed()

const MIN_SAFE_PAD_X: float = 32.0
const MIN_SAFE_PAD_Y: float = 18.0

const TAB_SENSITIVITY: int = 0
const TAB_CONTROLS: int = 1
const TAB_GRAPHICS: int = 2
const TAB_AUDIO: int = 3
const TAB_LABELS: Array[String] = [
	"ĐỘ NHẠY",
	"ĐIỀU KHIỂN",
	"ĐỒ HỌA",
	"ÂM THANH",
]

const COL_BACKDROP: Color = Color(0.02, 0.04, 0.03, 0.78)
const COL_BG_SLATE: Color = Color(0.06, 0.08, 0.07, 0.94)
const COL_BG_DARK: Color = Color(0.04, 0.06, 0.05, 0.94)
const COL_AMBER: Color = Color(0.92, 0.48, 0.14, 1.0)
const COL_AMBER_HOT: Color = Color(0.98, 0.58, 0.18, 1.0)
const COL_GOLD: Color = Color(0.98, 0.78, 0.24, 1.0)
const COL_EMERALD: Color = Color(0.24, 0.82, 0.48, 1.0)
const COL_CYAN: Color = Color(0.24, 0.84, 0.94, 1.0)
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
var _active_tab: int = TAB_SENSITIVITY

var _margin_root: MarginContainer = null
var _modal_panel: PanelContainer = null
var _lbl_title: Label = null
var _battle_actions_box: VBoxContainer = null
var _btn_reload_checkpoint: Button = null
var _btn_close_top: Button = null
var _right_scroll: ScrollContainer = null

# 4-Tab Bar & Pages
var _tab_buttons: Array[Button] = []
var _tab_pages: Array[VBoxContainer] = []

# Tab 0: Sensitivity & Gyroscope
var _sld_sensitivity: HSlider = null
var _lbl_sensitivity_val: Label = null
var _sld_ads_sensitivity: HSlider = null
var _lbl_ads_sensitivity_val: Label = null
var _sld_firing_sensitivity: HSlider = null
var _lbl_firing_sensitivity_val: Label = null
var _btn_invert_y_toggle: Button = null
var _btn_gyro_off: Button = null
var _btn_gyro_ads: Button = null
var _btn_gyro_always: Button = null
var _sld_gyro_sensitivity: HSlider = null
var _lbl_gyro_sensitivity_val: Label = null
var _sld_aim_assist: HSlider = null
var _lbl_aim_assist_val: Label = null

# Tab 1: Controls, Manual Lean & Difficulty
var _btn_diff_chien_si: Button = null
var _btn_diff_cuu_binh: Button = null
var _btn_diff_thuc_te: Button = null
var _btn_touch_toggle: Button = null
var _btn_ads_mode_toggle: Button = null
var _btn_auto_ads_on_fire: Button = null
var _btn_left_fire_toggle: Button = null
var _btn_manual_lean_toggle: Button = null
var _btn_lean_mode_toggle: Button = null
var _btn_hud_editor: Button = null

# Tab 2: 1-Tap Graphics Presets & Display
var _btn_gfx_low: Button = null
var _btn_gfx_medium: Button = null
var _btn_gfx_high: Button = null
var _btn_gfx_ultra: Button = null
var _lbl_gfx_summary: Label = null
var _btn_fps_30: Button = null
var _btn_fps_60: Button = null
var _btn_fps_120: Button = null
var _sld_fov: HSlider = null
var _lbl_fov_val: Label = null
var _sld_brightness: HSlider = null
var _lbl_brightness_val: Label = null
var _btn_fps_counter_toggle: Button = null
var _btn_hd_textures_toggle: Button = null

# Tab 3: Audio & HQ Audio DLC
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
	_refresh_reload_checkpoint_visibility()
	select_tab(_active_tab)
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
# TAB NAVIGATION & PUBLIC QA GETTERS
# ==============================================================================

func select_tab(tab_idx: int) -> void:
	var count: int = _tab_pages.size()
	if count <= 0:
		_active_tab = 0
		return
	_active_tab = clampi(tab_idx, 0, count - 1)
	for i in range(count):
		var page: VBoxContainer = _tab_pages[i]
		if is_instance_valid(page):
			page.visible = (i == _active_tab)
	for i in range(_tab_buttons.size()):
		var btn: Button = _tab_buttons[i]
		if is_instance_valid(btn):
			_style_tab_button(btn, i == _active_tab)
	if is_instance_valid(_right_scroll):
		_right_scroll.scroll_vertical = 0


func get_active_tab() -> int:
	return _active_tab


func get_tab_count() -> int:
	return _tab_pages.size() if not _tab_pages.is_empty() else TAB_LABELS.size()


func get_hud_editor_button() -> Button:
	return _btn_hud_editor


func get_ads_mode_button() -> Button:
	return _btn_ads_mode_toggle


func get_auto_ads_button() -> Button:
	return _btn_auto_ads_on_fire


func get_left_fire_button() -> Button:
	return _btn_left_fire_toggle


func get_manual_lean_button() -> Button:
	return _btn_manual_lean_toggle


func get_lean_mode_button() -> Button:
	return _btn_lean_mode_toggle


func get_hq_audio_button() -> Button:
	return _btn_hq_audio_toggle


func get_hd_textures_button() -> Button:
	return _btn_hd_textures_toggle


func get_reload_checkpoint_button() -> Button:
	return _btn_reload_checkpoint


func get_graphics_preset_buttons() -> Dictionary:
	return {
		GameConstants.GRAPHICS_PRESET_LOW: _btn_gfx_low,
		GameConstants.GRAPHICS_PRESET_MEDIUM: _btn_gfx_medium,
		GameConstants.GRAPHICS_PRESET_HIGH: _btn_gfx_high,
		GameConstants.GRAPHICS_PRESET_ULTRA: _btn_gfx_ultra,
	}


func get_difficulty_buttons() -> Dictionary:
	return {
		GameConstants.Difficulty.CHIEN_SI: _btn_diff_chien_si,
		GameConstants.Difficulty.CUU_BINH: _btn_diff_cuu_binh,
		GameConstants.Difficulty.THUC_TE: _btn_diff_thuc_te,
	}


func get_gyro_mode_buttons() -> Dictionary:
	return {
		GameConstants.GyroMode.OFF: _btn_gyro_off,
		GameConstants.GyroMode.ADS_ONLY: _btn_gyro_ads,
		GameConstants.GyroMode.ALWAYS: _btn_gyro_always,
	}


func get_fps_buttons() -> Dictionary:
	return {
		GameConstants.TARGET_FPS_BALANCED: _btn_fps_30,
		GameConstants.TARGET_FPS_HIGH: _btn_fps_60,
		GameConstants.TARGET_FPS_PROMOTION: _btn_fps_120,
	}


func get_sensitivity_sliders() -> Dictionary:
	return {
		"look_sensitivity": _sld_sensitivity,
		"ads_sensitivity_scale": _sld_ads_sensitivity,
		"firing_sensitivity_scale": _sld_firing_sensitivity,
		"gyro_sensitivity": _sld_gyro_sensitivity,
		"aim_assist_strength": _sld_aim_assist,
	}


func get_fov_slider() -> HSlider:
	return _sld_fov


func get_brightness_slider() -> HSlider:
	return _sld_brightness


func get_fps_counter_button() -> Button:
	return _btn_fps_counter_toggle


func refresh_hq_audio_state() -> void:
	var hq_audio_en: bool = true
	var cs: Node = _state()
	if cs != null and "enable_hq_audio" in cs:
		hq_audio_en = bool(cs.get("enable_hq_audio"))
	_style_hq_audio_button(_is_hq_audio_pack_installed(), hq_audio_en)


func refresh_hd_textures_state() -> void:
	var hd_tex_en: bool = true
	var cs: Node = _state()
	if cs != null and "enable_hd_textures" in cs:
		hd_tex_en = bool(cs.get("enable_hd_textures"))
	_style_hd_textures_button(_is_hd_textures_pack_installed(), hd_tex_en)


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
	_modal_panel.custom_minimum_size = Vector2(880.0, 560.0)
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
	pad.add_theme_constant_override("margin_left", 22)
	pad.add_theme_constant_override("margin_right", 22)
	pad.add_theme_constant_override("margin_top", 14)
	pad.add_theme_constant_override("margin_bottom", 14)
	root_v.add_child(pad)

	var inner_v: VBoxContainer = VBoxContainer.new()
	inner_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inner_v.add_theme_constant_override("separation", 12)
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
	_lbl_title.add_theme_font_size_override("font_size", 21)
	_lbl_title.add_theme_color_override("font_color", COL_TEXT)
	hdr.add_child(_lbl_title)

	_btn_close_top = _create_button("ĐÓNG", Vector2(116.0, 34.0), false)
	_btn_close_top.pressed.connect(close_panel)
	hdr.add_child(_btn_close_top)

	var div_top: ColorRect = ColorRect.new()
	div_top.custom_minimum_size = Vector2(0.0, 1.0)
	div_top.color = COL_BORDER
	inner_v.add_child(div_top)

	# --- MAIN TWO-COLUMN CONTENT ---
	var cols: HBoxContainer = HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 18)
	inner_v.add_child(cols)

	# LEFT COLUMN: Battle Actions (if in_battle) + Compact Controls Guide
	_build_left_column(cols)

	# RIGHT COLUMN: 4-Tab Mobile FPS Settings
	_build_right_tabbed_column(cols)

	select_tab(TAB_SENSITIVITY)


func _build_left_column(cols: HBoxContainer) -> void:
	var left_col: VBoxContainer = VBoxContainer.new()
	left_col.custom_minimum_size = Vector2(276.0, 0.0)
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 12)
	cols.add_child(left_col)

	_battle_actions_box = VBoxContainer.new()
	_battle_actions_box.name = "BattleActionsBox"
	_battle_actions_box.add_theme_constant_override("separation", 8)
	left_col.add_child(_battle_actions_box)

	var lbl_cmd: Label = Label.new()
	lbl_cmd.text = "CHỈ HUY TRẬN ĐẤU"
	lbl_cmd.add_theme_font_size_override("font_size", 11)
	lbl_cmd.add_theme_color_override("font_color", COL_AMBER)
	_battle_actions_box.add_child(lbl_cmd)

	var btn_resume: Button = _create_button("TIẾP TỤC CHIẾN ĐẤU", Vector2(0.0, 42.0), true)
	btn_resume.pressed.connect(close_panel)
	_battle_actions_box.add_child(btn_resume)

	_btn_reload_checkpoint = _create_button("TẢI LẠI CHECKPOINT", Vector2(0.0, 36.0), false)
	_btn_reload_checkpoint.name = "BtnReloadCheckpoint"
	_btn_reload_checkpoint.visible = false
	_btn_reload_checkpoint.pressed.connect(_on_reload_checkpoint_pressed)
	_battle_actions_box.add_child(_btn_reload_checkpoint)

	var btn_restart: Button = _create_button("CHƠI LẠI CHƯƠNG", Vector2(0.0, 36.0), false)
	btn_restart.pressed.connect(_on_restart_pressed)
	_battle_actions_box.add_child(btn_restart)

	var btn_menu: Button = _create_button("VỀ MENU CHÍNH", Vector2(0.0, 36.0), false)
	btn_menu.pressed.connect(_on_return_menu_pressed)
	_battle_actions_box.add_child(btn_menu)

	# Compact Controls Guide Panel (strictly 0-Emoji, Pure MilSim: no arcade slide)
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
	lbl_pc.text = "PC: WASD Di chuyển | Shift Chạy | C Ngồi | Z Nằm | Space Vượt rào | X/E Nghiêng Trái/Phải | I Soi súng | Q Đánh dấu Ping | V Chế độ bắn | H Băng bó | F Kéo & Cứu | B Cối 82mm | R Nạp đạn | G/T Lựu đạn | 1-3 Đổi súng | U Đổi súng (Thao trường)."
	lbl_pc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_pc.add_theme_font_size_override("font_size", 11)
	lbl_pc.add_theme_color_override("font_color", COL_TEXT)
	guide_v.add_child(lbl_pc)

	var lbl_mob: Label = Label.new()
	lbl_mob.text = "MOBILE: Cần trái cố định di chuyển (kéo lên cao chạm vùng Xung Kích để Chạy) | Vuốt nửa phải xoay tâm | Bấm Nghiêng Trái/Phải để nghiêng ngắm | Bấm Soi súng kiểm tra vũ khí | Chạm Ping chỉ điểm Tiểu đội 3 | Tùy chỉnh vị trí nút trong TÙY CHỈNH NÚT BẤM (HUD)."
	lbl_mob.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_mob.add_theme_font_size_override("font_size", 11)
	lbl_mob.add_theme_color_override("font_color", COL_TEXT_DIM)
	guide_v.add_child(lbl_mob)


func _build_right_tabbed_column(cols: HBoxContainer) -> void:
	var right_wrap: VBoxContainer = VBoxContainer.new()
	right_wrap.name = "RightSettingsColumn"
	right_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_wrap.add_theme_constant_override("separation", 10)
	cols.add_child(right_wrap)

	# Horizontal 4-Tab Bar
	var tab_bar: HBoxContainer = HBoxContainer.new()
	tab_bar.name = "SettingsTabBar"
	tab_bar.add_theme_constant_override("separation", 6)
	right_wrap.add_child(tab_bar)

	_tab_buttons.clear()
	_tab_pages.clear()
	var tab_node_names: Array[String] = [
		"TabBtnSensitivity",
		"TabBtnControls",
		"TabBtnGraphics",
		"TabBtnAudio",
	]
	for idx in range(TAB_LABELS.size()):
		var tbtn: Button = _create_button(TAB_LABELS[idx], Vector2(0.0, 34.0), false)
		tbtn.name = tab_node_names[idx]
		tbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tab_i: int = idx
		tbtn.pressed.connect(func() -> void: _on_tab_button_pressed(tab_i))
		tab_bar.add_child(tbtn)
		_tab_buttons.append(tbtn)

	var tab_div: ColorRect = ColorRect.new()
	tab_div.custom_minimum_size = Vector2(0.0, 1.0)
	tab_div.color = COL_BORDER
	right_wrap.add_child(tab_div)

	# Scrollable Host Containing All 4 Instantiated Tab Pages
	_right_scroll = ScrollContainer.new()
	_right_scroll.name = "SettingsTabScroll"
	_right_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_wrap.add_child(_right_scroll)

	var pages_host: VBoxContainer = VBoxContainer.new()
	pages_host.name = "TabPagesHost"
	pages_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pages_host.add_theme_constant_override("separation", 0)
	_right_scroll.add_child(pages_host)

	var page_sens: VBoxContainer = _create_tab_page(pages_host, "TabPageSensitivity")
	var page_ctrl: VBoxContainer = _create_tab_page(pages_host, "TabPageControls")
	var page_gfx: VBoxContainer = _create_tab_page(pages_host, "TabPageGraphics")
	var page_audio: VBoxContainer = _create_tab_page(pages_host, "TabPageAudio")

	_tab_pages.append(page_sens)
	_tab_pages.append(page_ctrl)
	_tab_pages.append(page_gfx)
	_tab_pages.append(page_audio)

	_build_tab_sensitivity(page_sens)
	_build_tab_controls(page_ctrl)
	_build_tab_graphics(page_gfx)
	_build_tab_audio(page_audio)


func _create_tab_page(parent: VBoxContainer, page_name: String) -> VBoxContainer:
	var page: VBoxContainer = VBoxContainer.new()
	page.name = page_name
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 11)
	parent.add_child(page)
	return page


func _add_section_header(parent: VBoxContainer, text: String) -> Label:
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", COL_AMBER)
	parent.add_child(lbl)
	return lbl


func _build_tab_sensitivity(page: VBoxContainer) -> void:
	_add_section_header(page, "ĐỘ NHẠY NGẮM & CẢM BIẾN GYROSCOPE")

	var sens_pair: Dictionary = _add_slider_row(page, "Độ nhạy vuốt màn hình (Hipfire)", 0.30, 2.50, 0.05, _on_sensitivity_changed)
	_sld_sensitivity = sens_pair.get("slider") as HSlider
	_lbl_sensitivity_val = sens_pair.get("value_lbl") as Label
	if is_instance_valid(_sld_sensitivity):
		_sld_sensitivity.name = "SldLookSensitivity"

	var ads_pair: Dictionary = _add_slider_row(page, "Độ nhạy ngắm nòng súng (ADS)", 0.25, 2.00, 0.05, _on_ads_sensitivity_changed)
	_sld_ads_sensitivity = ads_pair.get("slider") as HSlider
	_lbl_ads_sensitivity_val = ads_pair.get("value_lbl") as Label
	if is_instance_valid(_sld_ads_sensitivity):
		_sld_ads_sensitivity.name = "SldAdsSensitivity"

	var fire_pair: Dictionary = _add_slider_row(page, "Độ nhạy khi đang bắn (Firing)", 0.25, 2.00, 0.05, _on_firing_sensitivity_changed)
	_sld_firing_sensitivity = fire_pair.get("slider") as HSlider
	_lbl_firing_sensitivity_val = fire_pair.get("value_lbl") as Label
	if is_instance_valid(_sld_firing_sensitivity):
		_sld_firing_sensitivity.name = "SldFiringSensitivity"

	# Invert Y Toggle Row
	var inv_row: HBoxContainer = HBoxContainer.new()
	inv_row.add_theme_constant_override("separation", 10)
	page.add_child(inv_row)

	var lbl_inv: Label = _create_row_label("Đảo trục dọc (Invert Y)")
	inv_row.add_child(lbl_inv)

	_btn_invert_y_toggle = _create_button("ĐANG TẮT", Vector2(128.0, 32.0), false)
	_btn_invert_y_toggle.name = "BtnInvertYToggle"
	_btn_invert_y_toggle.pressed.connect(_on_toggle_invert_y)
	inv_row.add_child(_btn_invert_y_toggle)

	# 3-Button Gyroscope Mode Row
	var gyro_box: VBoxContainer = VBoxContainer.new()
	gyro_box.add_theme_constant_override("separation", 5)
	page.add_child(gyro_box)

	var lbl_gyro: Label = _create_row_label("Cảm biến Gyroscope")
	gyro_box.add_child(lbl_gyro)

	var gyro_row: HBoxContainer = HBoxContainer.new()
	gyro_row.add_theme_constant_override("separation", 8)
	gyro_box.add_child(gyro_row)

	_btn_gyro_off = _create_button("TẮT", Vector2(0.0, 32.0), false)
	_btn_gyro_off.name = "BtnGyroOff"
	_btn_gyro_off.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_gyro_off.pressed.connect(func() -> void: _set_gyro_mode(GameConstants.GyroMode.OFF))
	gyro_row.add_child(_btn_gyro_off)

	_btn_gyro_ads = _create_button("CHỈ ADS", Vector2(0.0, 32.0), false)
	_btn_gyro_ads.name = "BtnGyroAdsOnly"
	_btn_gyro_ads.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_gyro_ads.pressed.connect(func() -> void: _set_gyro_mode(GameConstants.GyroMode.ADS_ONLY))
	gyro_row.add_child(_btn_gyro_ads)

	_btn_gyro_always = _create_button("LUÔN BẬT", Vector2(0.0, 32.0), false)
	_btn_gyro_always.name = "BtnGyroAlways"
	_btn_gyro_always.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_gyro_always.pressed.connect(func() -> void: _set_gyro_mode(GameConstants.GyroMode.ALWAYS))
	gyro_row.add_child(_btn_gyro_always)

	var gsens_pair: Dictionary = _add_slider_row(page, "Độ nhạy Gyroscope", 0.25, 2.50, 0.05, _on_gyro_sensitivity_changed)
	_sld_gyro_sensitivity = gsens_pair.get("slider") as HSlider
	_lbl_gyro_sensitivity_val = gsens_pair.get("value_lbl") as Label
	if is_instance_valid(_sld_gyro_sensitivity):
		_sld_gyro_sensitivity.name = "SldGyroSensitivity"

	var aa_pair: Dictionary = _add_slider_row(page, "Hỗ trợ ngắm Mobile (LOS)", 0.00, 1.00, 0.05, _on_aim_assist_changed)
	_sld_aim_assist = aa_pair.get("slider") as HSlider
	_lbl_aim_assist_val = aa_pair.get("value_lbl") as Label
	if is_instance_valid(_sld_aim_assist):
		_sld_aim_assist.name = "SldAimAssist"


func _build_tab_controls(page: VBoxContainer) -> void:
	_add_section_header(page, "ĐỘ KHÓ CHIẾN ĐẤU & BỐ CỤC ĐIỀU KHIỂN")

	# 3-Button Difficulty Row
	var diff_box: VBoxContainer = VBoxContainer.new()
	diff_box.add_theme_constant_override("separation", 5)
	page.add_child(diff_box)

	var lbl_diff: Label = _create_row_label("Độ khó chiến đấu")
	diff_box.add_child(lbl_diff)

	var diff_row: HBoxContainer = HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 8)
	diff_box.add_child(diff_row)

	_btn_diff_chien_si = _create_button("CHIẾN SĨ", Vector2(0.0, 34.0), false)
	_btn_diff_chien_si.name = "BtnDiffChienSi"
	_btn_diff_chien_si.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_diff_chien_si.pressed.connect(func() -> void: _set_difficulty(GameConstants.Difficulty.CHIEN_SI))
	diff_row.add_child(_btn_diff_chien_si)

	_btn_diff_cuu_binh = _create_button("CỰU BINH", Vector2(0.0, 34.0), false)
	_btn_diff_cuu_binh.name = "BtnDiffCuuBinh"
	_btn_diff_cuu_binh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_diff_cuu_binh.pressed.connect(func() -> void: _set_difficulty(GameConstants.Difficulty.CUU_BINH))
	diff_row.add_child(_btn_diff_cuu_binh)

	_btn_diff_thuc_te = _create_button("THỰC TẾ", Vector2(0.0, 34.0), false)
	_btn_diff_thuc_te.name = "BtnDiffThucTe"
	_btn_diff_thuc_te.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_diff_thuc_te.pressed.connect(func() -> void: _set_difficulty(GameConstants.Difficulty.THUC_TE))
	diff_row.add_child(_btn_diff_thuc_te)

	# Touch Controls Visibility Toggle Row
	var touch_row: HBoxContainer = HBoxContainer.new()
	touch_row.add_theme_constant_override("separation", 10)
	page.add_child(touch_row)
	touch_row.add_child(_create_row_label("Hiện phím cảm ứng trên màn hình"))
	_btn_touch_toggle = _create_button("ĐANG BẬT", Vector2(132.0, 32.0), false)
	_btn_touch_toggle.name = "BtnTouchControlsToggle"
	_btn_touch_toggle.pressed.connect(_on_toggle_touch_controls)
	touch_row.add_child(_btn_touch_toggle)

	# ADS Hold vs Tap Mode Toggle Row
	var ads_row: HBoxContainer = HBoxContainer.new()
	ads_row.add_theme_constant_override("separation", 10)
	page.add_child(ads_row)
	ads_row.add_child(_create_row_label("Chế độ ngắm ADS: CHẠM / GIỮ"))
	_btn_ads_mode_toggle = _create_button("CHẠM (TAP)", Vector2(132.0, 32.0), false)
	_btn_ads_mode_toggle.name = "BtnAdsModeToggle"
	_btn_ads_mode_toggle.pressed.connect(_on_toggle_ads_hold_mode)
	ads_row.add_child(_btn_ads_mode_toggle)

	# CoD-Style Auto-ADS on Fire Toggle Row (v3.10.3)
	var auto_ads_row: HBoxContainer = HBoxContainer.new()
	auto_ads_row.add_theme_constant_override("separation", 10)
	page.add_child(auto_ads_row)
	auto_ads_row.add_child(_create_row_label("Bắn tự ngắm đầu ruồi"))
	_btn_auto_ads_on_fire = _create_button("BẬT", Vector2(132.0, 32.0), false)
	_btn_auto_ads_on_fire.name = "BtnAutoAdsOnFire"
	_btn_auto_ads_on_fire.pressed.connect(_on_toggle_auto_ads_on_fire)
	auto_ads_row.add_child(_btn_auto_ads_on_fire)

	# Left Fire Button Toggle Row
	var lfire_row: HBoxContainer = HBoxContainer.new()
	lfire_row.add_theme_constant_override("separation", 10)
	page.add_child(lfire_row)
	lfire_row.add_child(_create_row_label("Hiện nút bắn phụ (Trái)"))
	_btn_left_fire_toggle = _create_button("ĐANG BẬT", Vector2(132.0, 32.0), false)
	_btn_left_fire_toggle.name = "BtnLeftFireToggle"
	_btn_left_fire_toggle.pressed.connect(_on_toggle_left_fire_button)
	lfire_row.add_child(_btn_left_fire_toggle)

	# Manual Lean Left / Right Buttons Toggle Row
	var lean_vis_row: HBoxContainer = HBoxContainer.new()
	lean_vis_row.add_theme_constant_override("separation", 10)
	page.add_child(lean_vis_row)
	lean_vis_row.add_child(_create_row_label("Hiện nút Nghiêng Trái / Phải"))
	_btn_manual_lean_toggle = _create_button("ĐANG BẬT", Vector2(132.0, 32.0), false)
	_btn_manual_lean_toggle.name = "BtnManualLeanToggle"
	_btn_manual_lean_toggle.pressed.connect(_on_toggle_manual_lean_buttons)
	lean_vis_row.add_child(_btn_manual_lean_toggle)

	# Manual Lean Mode (Tap / Hold) Toggle Row
	var lean_mode_row: HBoxContainer = HBoxContainer.new()
	lean_mode_row.add_theme_constant_override("separation", 10)
	page.add_child(lean_mode_row)
	lean_mode_row.add_child(_create_row_label("Chế độ Nghiêng: CHẠM / GIỮ"))
	_btn_lean_mode_toggle = _create_button("CHẠM (TAP)", Vector2(132.0, 32.0), false)
	_btn_lean_mode_toggle.name = "BtnLeanModeToggle"
	_btn_lean_mode_toggle.pressed.connect(_on_toggle_lean_hold_mode)
	lean_mode_row.add_child(_btn_lean_mode_toggle)

	# Prominent Tactical HUD Layout Editor Launch Button
	_btn_hud_editor = _create_button("TÙY CHỈNH NÚT BẤM (HUD)", Vector2(0.0, 40.0), true)
	_btn_hud_editor.name = "BtnOpenHUDEditor"
	_btn_hud_editor.pressed.connect(_on_open_hud_editor_pressed)
	page.add_child(_btn_hud_editor)


func _build_tab_graphics(page: VBoxContainer) -> void:
	_add_section_header(page, "CẤU HÌNH ĐỒ HỌA 1 CHẠM & HIỂN THỊ")

	# 4-Button 1-Tap Graphics Preset Row
	var gfx_box: VBoxContainer = VBoxContainer.new()
	gfx_box.add_theme_constant_override("separation", 5)
	page.add_child(gfx_box)

	var gfx_hdr_row: HBoxContainer = HBoxContainer.new()
	gfx_box.add_child(gfx_hdr_row)

	var lbl_gfx: Label = _create_row_label("Chất lượng đồ họa")
	gfx_hdr_row.add_child(lbl_gfx)

	_lbl_gfx_summary = Label.new()
	_lbl_gfx_summary.text = "100% | MSAA 2x | Bóng 82m"
	_lbl_gfx_summary.add_theme_font_size_override("font_size", 11)
	_lbl_gfx_summary.add_theme_color_override("font_color", COL_GOLD)
	gfx_hdr_row.add_child(_lbl_gfx_summary)

	var gfx_row: HBoxContainer = HBoxContainer.new()
	gfx_row.add_theme_constant_override("separation", 6)
	gfx_box.add_child(gfx_row)

	_btn_gfx_low = _create_button("THẤP", Vector2(0.0, 34.0), false)
	_btn_gfx_low.name = "BtnGfxLow"
	_btn_gfx_low.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_gfx_low.pressed.connect(func() -> void: _set_graphics_preset(GameConstants.GRAPHICS_PRESET_LOW))
	gfx_row.add_child(_btn_gfx_low)

	_btn_gfx_medium = _create_button("TRUNG BÌNH", Vector2(0.0, 34.0), false)
	_btn_gfx_medium.name = "BtnGfxMedium"
	_btn_gfx_medium.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_gfx_medium.pressed.connect(func() -> void: _set_graphics_preset(GameConstants.GRAPHICS_PRESET_MEDIUM))
	gfx_row.add_child(_btn_gfx_medium)

	_btn_gfx_high = _create_button("CAO", Vector2(0.0, 34.0), false)
	_btn_gfx_high.name = "BtnGfxHigh"
	_btn_gfx_high.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_gfx_high.pressed.connect(func() -> void: _set_graphics_preset(GameConstants.GRAPHICS_PRESET_HIGH))
	gfx_row.add_child(_btn_gfx_high)

	_btn_gfx_ultra = _create_button("CỰC CAO", Vector2(0.0, 34.0), false)
	_btn_gfx_ultra.name = "BtnGfxUltra"
	_btn_gfx_ultra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_gfx_ultra.pressed.connect(func() -> void: _set_graphics_preset(GameConstants.GRAPHICS_PRESET_ULTRA))
	gfx_row.add_child(_btn_gfx_ultra)

	# 3-Button Target FPS Row
	var fps_box: VBoxContainer = VBoxContainer.new()
	fps_box.add_theme_constant_override("separation", 5)
	page.add_child(fps_box)

	fps_box.add_child(_create_row_label("Tốc độ khung hình (FPS)"))

	var fps_row: HBoxContainer = HBoxContainer.new()
	fps_row.add_theme_constant_override("separation", 8)
	fps_box.add_child(fps_row)

	_btn_fps_30 = _create_button("30 FPS", Vector2(0.0, 34.0), false)
	_btn_fps_30.name = "BtnFps30"
	_btn_fps_30.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_fps_30.pressed.connect(func() -> void: _set_target_fps(GameConstants.TARGET_FPS_BALANCED))
	fps_row.add_child(_btn_fps_30)

	_btn_fps_60 = _create_button("60 FPS", Vector2(0.0, 34.0), false)
	_btn_fps_60.name = "BtnFps60"
	_btn_fps_60.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_fps_60.pressed.connect(func() -> void: _set_target_fps(GameConstants.TARGET_FPS_HIGH))
	fps_row.add_child(_btn_fps_60)

	_btn_fps_120 = _create_button("120 FPS", Vector2(0.0, 34.0), false)
	_btn_fps_120.name = "BtnFps120"
	_btn_fps_120.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_fps_120.pressed.connect(func() -> void: _set_target_fps(GameConstants.TARGET_FPS_PROMOTION))
	fps_row.add_child(_btn_fps_120)

	# Camera FOV Slider (65..90 deg)
	var fov_pair: Dictionary = _add_slider_row(
		page,
		"Góc nhìn Camera (FOV)",
		GameConstants.MIN_CAMERA_FOV,
		GameConstants.MAX_CAMERA_FOV,
		1.0,
		_on_fov_changed
	)
	_sld_fov = fov_pair.get("slider") as HSlider
	_lbl_fov_val = fov_pair.get("value_lbl") as Label
	if is_instance_valid(_sld_fov):
		_sld_fov.name = "SldCameraFOV"

	# Screen Brightness Slider (0.85..1.25)
	var br_pair: Dictionary = _add_slider_row(
		page,
		"Độ sáng màn hình",
		GameConstants.MIN_BRIGHTNESS,
		GameConstants.MAX_BRIGHTNESS,
		0.01,
		_on_brightness_changed
	)
	_sld_brightness = br_pair.get("slider") as HSlider
	_lbl_brightness_val = br_pair.get("value_lbl") as Label
	if is_instance_valid(_sld_brightness):
		_sld_brightness.name = "SldBrightness"

	# FPS Counter Overlay Toggle Row
	var fps_cnt_row: HBoxContainer = HBoxContainer.new()
	fps_cnt_row.add_theme_constant_override("separation", 10)
	page.add_child(fps_cnt_row)
	fps_cnt_row.add_child(_create_row_label("Hiển thị bộ đếm FPS"))
	_btn_fps_counter_toggle = _create_button("ĐANG TẮT", Vector2(132.0, 32.0), false)
	_btn_fps_counter_toggle.name = "BtnFpsCounterToggle"
	_btn_fps_counter_toggle.pressed.connect(_on_toggle_fps_counter)
	fps_cnt_row.add_child(_btn_fps_counter_toggle)

	var div_hd: ColorRect = ColorRect.new()
	div_hd.custom_minimum_size = Vector2(0.0, 1.0)
	div_hd.color = COL_BORDER
	page.add_child(div_hd)

	# HD 2K Textures DLC Live Control Row (mirrors HQ Audio DLC row in Tab 3)
	var hd_tex_row: HBoxContainer = HBoxContainer.new()
	hd_tex_row.add_theme_constant_override("separation", 10)
	page.add_child(hd_tex_row)
	hd_tex_row.add_child(_create_row_label("Gói Đồ họa 2K (DLC)"))

	_btn_hd_textures_toggle = _create_button("TẢI GÓI 2K", Vector2(156.0, 34.0), false)
	_btn_hd_textures_toggle.name = "BtnHDTexturesToggle"
	_btn_hd_textures_toggle.pressed.connect(_on_hd_textures_button_pressed)
	hd_tex_row.add_child(_btn_hd_textures_toggle)


func _build_tab_audio(page: VBoxContainer) -> void:
	_add_section_header(page, "ÂM THANH CHIẾN TRƯỜNG & GÓI HQ (DLC)")

	var vm_pair: Dictionary = _add_slider_row(page, "Âm lượng Tổng", 0.0, 1.0, 0.05, _on_master_vol_changed)
	_sld_vol_master = vm_pair.get("slider") as HSlider
	_lbl_vol_master_val = vm_pair.get("value_lbl") as Label

	var vs_pair: Dictionary = _add_slider_row(page, "Âm lượng Hiệu ứng (SFX)", 0.0, 1.0, 0.05, _on_sfx_vol_changed)
	_sld_vol_sfx = vs_pair.get("slider") as HSlider
	_lbl_vol_sfx_val = vs_pair.get("value_lbl") as Label

	var vmu_pair: Dictionary = _add_slider_row(page, "Âm lượng Nhạc nền", 0.0, 1.0, 0.05, _on_music_vol_changed)
	_sld_vol_music = vmu_pair.get("slider") as HSlider
	_lbl_vol_music_val = vmu_pair.get("value_lbl") as Label

	var div_hq: ColorRect = ColorRect.new()
	div_hq.custom_minimum_size = Vector2(0.0, 1.0)
	div_hq.color = COL_BORDER
	page.add_child(div_hq)

	# HQ Audio DLC Live Control Row (preserves exact v3.7.0 behavior & button name)
	var hq_audio_row: HBoxContainer = HBoxContainer.new()
	hq_audio_row.add_theme_constant_override("separation", 10)
	page.add_child(hq_audio_row)
	hq_audio_row.add_child(_create_row_label("Gói Âm thanh HQ (DLC)"))

	_btn_hq_audio_toggle = _create_button("TẢI GÓI HQ", Vector2(156.0, 34.0), false)
	_btn_hq_audio_toggle.name = "BtnHQAudioToggle"
	_btn_hq_audio_toggle.pressed.connect(_on_hq_audio_button_pressed)
	hq_audio_row.add_child(_btn_hq_audio_toggle)


func _create_row_label(text: String) -> Label:
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", COL_TEXT)
	return lbl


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

	var lbl_t: Label = _create_row_label(title_text)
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

	# Tab 0 defaults
	var sens: float = 1.0
	var ads_sens: float = 0.62
	var fire_sens: float = 0.85
	var inv_y: bool = false
	var gyro_m: int = GameConstants.GyroMode.OFF
	var gyro_s: float = 1.0
	var aa: float = 0.75

	# Tab 1 defaults
	var diff_v: int = GameConstants.Difficulty.CUU_BINH
	var touch_vis: bool = true
	var ads_hold: bool = false
	var auto_ads: bool = true
	var show_lfire: bool = true
	var show_lean: bool = true
	var lean_hold: bool = false

	# Tab 2 defaults
	var gfx_q: String = GameConstants.GRAPHICS_PRESET_HIGH
	var fps_val: int = GameConstants.TARGET_FPS_HIGH
	var fov_val: float = GameConstants.BASE_FOV
	var br_val: float = 1.0
	var show_fps: bool = false
	var hd_tex_en: bool = true

	# Tab 3 defaults
	var v_master: float = 0.85
	var v_sfx: float = 0.90
	var v_music: float = 0.65
	var hq_audio_en: bool = true

	if cs != null:
		if "look_sensitivity" in cs:
			sens = clampf(float(cs.get("look_sensitivity")), 0.30, 2.50)
		if "ads_sensitivity_scale" in cs:
			ads_sens = clampf(float(cs.get("ads_sensitivity_scale")), 0.25, 2.00)
		if "firing_sensitivity_scale" in cs:
			fire_sens = clampf(float(cs.get("firing_sensitivity_scale")), 0.25, 2.00)
		if "invert_y" in cs:
			inv_y = bool(cs.get("invert_y"))
		if "gyro_mode" in cs:
			gyro_m = clampi(int(cs.get("gyro_mode")), GameConstants.GyroMode.OFF, GameConstants.GyroMode.ALWAYS)
		if "gyro_sensitivity" in cs:
			gyro_s = clampf(float(cs.get("gyro_sensitivity")), 0.25, 2.50)
		if "aim_assist_strength" in cs:
			aa = clampf(float(cs.get("aim_assist_strength")), 0.0, 1.0)
		if "difficulty" in cs:
			diff_v = clampi(int(cs.get("difficulty")), GameConstants.Difficulty.CHIEN_SI, GameConstants.Difficulty.THUC_TE)
		if "show_touch_controls" in cs:
			touch_vis = bool(cs.get("show_touch_controls"))
		if "ads_hold_mode" in cs:
			ads_hold = bool(cs.get("ads_hold_mode"))
		if "auto_ads_on_fire" in cs:
			auto_ads = bool(cs.get("auto_ads_on_fire"))
		if "show_left_fire_button" in cs:
			show_lfire = bool(cs.get("show_left_fire_button"))
		if "show_manual_lean_buttons" in cs:
			show_lean = bool(cs.get("show_manual_lean_buttons"))
		if "lean_hold_mode" in cs:
			lean_hold = bool(cs.get("lean_hold_mode"))
		if "graphics_quality" in cs:
			gfx_q = GameConstants.normalize_graphics_preset(str(cs.get("graphics_quality")))
		if "target_fps" in cs:
			fps_val = int(cs.get("target_fps"))
		if "camera_fov" in cs:
			fov_val = clampf(float(cs.get("camera_fov")), GameConstants.MIN_CAMERA_FOV, GameConstants.MAX_CAMERA_FOV)
		if "brightness" in cs:
			br_val = clampf(float(cs.get("brightness")), GameConstants.MIN_BRIGHTNESS, GameConstants.MAX_BRIGHTNESS)
		if "show_fps_counter" in cs:
			show_fps = bool(cs.get("show_fps_counter"))
		if "enable_hd_textures" in cs:
			hd_tex_en = bool(cs.get("enable_hd_textures"))
		if "master_volume" in cs:
			v_master = clampf(float(cs.get("master_volume")), 0.0, 1.0)
		if "sfx_volume" in cs:
			v_sfx = clampf(float(cs.get("sfx_volume")), 0.0, 1.0)
		if "music_volume" in cs:
			v_music = clampf(float(cs.get("music_volume")), 0.0, 1.0)
		if "enable_hq_audio" in cs:
			hq_audio_en = bool(cs.get("enable_hq_audio"))

	# Sync Tab 0 controls
	if is_instance_valid(_sld_sensitivity):
		_sld_sensitivity.value = sens
	if is_instance_valid(_lbl_sensitivity_val):
		_lbl_sensitivity_val.text = "%.2fx" % sens
	if is_instance_valid(_sld_ads_sensitivity):
		_sld_ads_sensitivity.value = ads_sens
	if is_instance_valid(_lbl_ads_sensitivity_val):
		_lbl_ads_sensitivity_val.text = "%.2fx" % ads_sens
	if is_instance_valid(_sld_firing_sensitivity):
		_sld_firing_sensitivity.value = fire_sens
	if is_instance_valid(_lbl_firing_sensitivity_val):
		_lbl_firing_sensitivity_val.text = "%.2fx" % fire_sens
	_style_invert_y_button(inv_y)
	_style_gyro_mode_buttons(gyro_m)
	if is_instance_valid(_sld_gyro_sensitivity):
		_sld_gyro_sensitivity.value = gyro_s
	if is_instance_valid(_lbl_gyro_sensitivity_val):
		_lbl_gyro_sensitivity_val.text = "%.2fx" % gyro_s
	if is_instance_valid(_sld_aim_assist):
		_sld_aim_assist.value = aa
	if is_instance_valid(_lbl_aim_assist_val):
		_lbl_aim_assist_val.text = "%d%%" % int(round(aa * 100.0))

	# Sync Tab 1 controls
	_style_difficulty_buttons(diff_v)
	_style_touch_toggle_button(touch_vis)
	_style_ads_mode_button(ads_hold)
	_style_auto_ads_button(auto_ads)
	_style_left_fire_button(show_lfire)
	_style_manual_lean_button(show_lean)
	_style_lean_mode_button(lean_hold)

	# Sync Tab 2 controls
	_style_graphics_preset_buttons(gfx_q)
	_style_fps_buttons(fps_val)
	if is_instance_valid(_sld_fov):
		_sld_fov.value = fov_val
	if is_instance_valid(_lbl_fov_val):
		_lbl_fov_val.text = "%d°" % int(round(fov_val))
	if is_instance_valid(_sld_brightness):
		_sld_brightness.value = br_val
	if is_instance_valid(_lbl_brightness_val):
		_lbl_brightness_val.text = "%d%%" % int(round(br_val * 100.0))
	_style_fps_counter_button(show_fps)
	_style_hd_textures_button(_is_hd_textures_pack_installed(), hd_tex_en)
	_refresh_reload_checkpoint_visibility()

	# Sync Tab 3 controls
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
	_style_hq_audio_button(_is_hq_audio_pack_installed(), hq_audio_en)

	_syncing_ui = false


func _on_tab_button_pressed(tab_idx: int) -> void:
	_play_ui_click()
	select_tab(tab_idx)


# --- Tab 0 Callbacks ---

func _on_sensitivity_changed(val: float) -> void:
	if is_instance_valid(_lbl_sensitivity_val):
		_lbl_sensitivity_val.text = "%.2fx" % val
	if _syncing_ui:
		return
	var cs: Node = _state()
	if cs != null and "look_sensitivity" in cs:
		cs.set("look_sensitivity", clampf(val, 0.30, 2.50))


func _on_ads_sensitivity_changed(val: float) -> void:
	if is_instance_valid(_lbl_ads_sensitivity_val):
		_lbl_ads_sensitivity_val.text = "%.2fx" % val
	if _syncing_ui:
		return
	var cs: Node = _state()
	if cs != null and "ads_sensitivity_scale" in cs:
		cs.set("ads_sensitivity_scale", clampf(val, 0.25, 2.00))


func _on_firing_sensitivity_changed(val: float) -> void:
	if is_instance_valid(_lbl_firing_sensitivity_val):
		_lbl_firing_sensitivity_val.text = "%.2fx" % val
	if _syncing_ui:
		return
	var cs: Node = _state()
	if cs != null and "firing_sensitivity_scale" in cs:
		cs.set("firing_sensitivity_scale", clampf(val, 0.25, 2.00))


func _on_toggle_invert_y() -> void:
	_play_ui_click()
	var next_inv: bool = false
	var cs: Node = _state()
	if cs != null and "invert_y" in cs:
		next_inv = not bool(cs.get("invert_y"))
		cs.set("invert_y", next_inv)
		if cs.has_method("save_progress"):
			cs.call("save_progress")
	_style_invert_y_button(next_inv)


func _set_gyro_mode(mode_val: int) -> void:
	_play_ui_click()
	var clamped: int = clampi(mode_val, GameConstants.GyroMode.OFF, GameConstants.GyroMode.ALWAYS)
	var cs: Node = _state()
	if cs != null:
		if "gyro_mode" in cs:
			cs.set("gyro_mode", clamped)
		if cs.has_method("save_progress"):
			cs.call("save_progress")
	_style_gyro_mode_buttons(clamped)


func _on_gyro_sensitivity_changed(val: float) -> void:
	if is_instance_valid(_lbl_gyro_sensitivity_val):
		_lbl_gyro_sensitivity_val.text = "%.2fx" % val
	if _syncing_ui:
		return
	var cs: Node = _state()
	if cs != null and "gyro_sensitivity" in cs:
		cs.set("gyro_sensitivity", clampf(val, 0.25, 2.50))


func _on_aim_assist_changed(val: float) -> void:
	if is_instance_valid(_lbl_aim_assist_val):
		_lbl_aim_assist_val.text = "%d%%" % int(round(val * 100.0))
	if _syncing_ui:
		return
	var cs: Node = _state()
	if cs != null and "aim_assist_strength" in cs:
		cs.set("aim_assist_strength", clampf(val, 0.0, 1.0))


# --- Tab 1 Callbacks ---

func _set_difficulty(diff_val: int) -> void:
	_play_ui_click()
	var clamped: int = clampi(diff_val, GameConstants.Difficulty.CHIEN_SI, GameConstants.Difficulty.THUC_TE)
	var cs: Node = _state()
	if cs != null:
		if "difficulty" in cs:
			cs.set("difficulty", clamped)
		if cs.has_method("apply_runtime_settings"):
			cs.call("apply_runtime_settings")
		if cs.has_method("save_progress"):
			cs.call("save_progress")
	_style_difficulty_buttons(clamped)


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


func _on_toggle_auto_ads_on_fire() -> void:
	_play_ui_click()
	var next_auto_ads: bool = true
	var cs: Node = _state()
	if cs != null and "auto_ads_on_fire" in cs:
		next_auto_ads = not bool(cs.get("auto_ads_on_fire"))
		cs.set("auto_ads_on_fire", next_auto_ads)
		if cs.has_method("save_progress"):
			cs.call("save_progress")
	_style_auto_ads_button(next_auto_ads)


func _on_toggle_left_fire_button() -> void:
	_play_ui_click()
	var next_show: bool = true
	var cs: Node = _state()
	if cs != null:
		if "show_left_fire_button" in cs:
			next_show = not bool(cs.get("show_left_fire_button"))
			cs.set("show_left_fire_button", next_show)
		_sync_hud_layout_visibility(cs, "fire_left", next_show)
		if cs.has_method("save_progress"):
			cs.call("save_progress")
	var eb: Node = _eb()
	if eb != null and eb.has_signal("hud_layout_changed"):
		eb.emit_signal("hud_layout_changed")
	_style_left_fire_button(next_show)


func _on_toggle_manual_lean_buttons() -> void:
	_play_ui_click()
	var next_show: bool = true
	var cs: Node = _state()
	if cs != null:
		if "show_manual_lean_buttons" in cs:
			next_show = not bool(cs.get("show_manual_lean_buttons"))
			cs.set("show_manual_lean_buttons", next_show)
		_sync_hud_layout_visibility(cs, "lean_left", next_show)
		_sync_hud_layout_visibility(cs, "lean_right", next_show)
		if cs.has_method("save_progress"):
			cs.call("save_progress")
	var eb: Node = _eb()
	if eb != null and eb.has_signal("hud_layout_changed"):
		eb.emit_signal("hud_layout_changed")
	_style_manual_lean_button(next_show)


func _sync_hud_layout_visibility(cs: Node, ctrl_id: String, vis: bool) -> void:
	if cs == null:
		return
	var cfg: Dictionary = {}
	if cs.has_method("get_hud_control_config"):
		var raw: Variant = cs.call("get_hud_control_config", ctrl_id)
		if raw is Dictionary:
			cfg = raw as Dictionary
	var hl_v: Variant = cs.get("hud_layout")
	if hl_v is Dictionary:
		var hl: Dictionary = hl_v as Dictionary
		var entry: Dictionary = cfg.duplicate(true)
		entry["visible"] = vis
		hl[ctrl_id] = entry
		cs.set("hud_layout", hl)


func _on_toggle_lean_hold_mode() -> void:
	_play_ui_click()
	var next_hold: bool = true
	var cs: Node = _state()
	if cs != null and "lean_hold_mode" in cs:
		next_hold = not bool(cs.get("lean_hold_mode"))
		cs.set("lean_hold_mode", next_hold)
		if cs.has_method("save_progress"):
			cs.call("save_progress")
	_style_lean_mode_button(next_hold)


func _on_open_hud_editor_pressed() -> void:
	_save_state()
	_play_ui_click()
	var eb: Node = _eb()
	if eb != null and eb.has_signal("request_open_hud_editor"):
		eb.emit_signal("request_open_hud_editor")


# --- Tab 2 Callbacks ---

func _set_graphics_preset(preset: String) -> void:
	_play_ui_click()
	var norm: String = GameConstants.normalize_graphics_preset(preset)
	var cs: Node = _state()
	if cs != null:
		if cs.has_method("apply_graphics_preset"):
			cs.call("apply_graphics_preset", norm)
		else:
			if "graphics_quality" in cs:
				cs.set("graphics_quality", norm)
			if cs.has_method("apply_runtime_settings"):
				cs.call("apply_runtime_settings")
		if cs.has_method("save_progress"):
			cs.call("save_progress")
	_style_graphics_preset_buttons(norm)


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


func _on_fov_changed(val: float) -> void:
	var clamped: float = clampf(val, GameConstants.MIN_CAMERA_FOV, GameConstants.MAX_CAMERA_FOV)
	if is_instance_valid(_lbl_fov_val):
		_lbl_fov_val.text = "%d°" % int(round(clamped))
	if _syncing_ui:
		return
	var cs: Node = _state()
	if cs != null:
		if "camera_fov" in cs:
			cs.set("camera_fov", clamped)
		if cs.has_method("apply_runtime_settings"):
			cs.call("apply_runtime_settings")


func _on_brightness_changed(val: float) -> void:
	var clamped: float = clampf(val, GameConstants.MIN_BRIGHTNESS, GameConstants.MAX_BRIGHTNESS)
	if is_instance_valid(_lbl_brightness_val):
		_lbl_brightness_val.text = "%d%%" % int(round(clamped * 100.0))
	if _syncing_ui:
		return
	var cs: Node = _state()
	if cs != null:
		if "brightness" in cs:
			cs.set("brightness", clamped)
		if cs.has_method("apply_runtime_settings"):
			cs.call("apply_runtime_settings")


func _on_toggle_fps_counter() -> void:
	_play_ui_click()
	var next_show: bool = false
	var cs: Node = _state()
	if cs != null:
		if "show_fps_counter" in cs:
			next_show = not bool(cs.get("show_fps_counter"))
			cs.set("show_fps_counter", next_show)
		if cs.has_method("apply_runtime_settings"):
			cs.call("apply_runtime_settings")
		if cs.has_method("save_progress"):
			cs.call("save_progress")
	_style_fps_counter_button(next_show)


func _is_hd_textures_pack_installed() -> bool:
	var dlc: Node = _dlc()
	if dlc != null and dlc.has_method("is_pack_installed"):
		return bool(dlc.call("is_pack_installed", GameConstants.DLC_PACK_HD_TEXTURES))
	return false


func _on_hd_textures_button_pressed() -> void:
	if _is_hd_textures_pack_installed():
		var next_hd: bool = true
		var cs: Node = _state()
		if cs != null and "enable_hd_textures" in cs:
			next_hd = not bool(cs.get("enable_hd_textures"))
			cs.set("enable_hd_textures", next_hd)
			if cs.has_method("save_progress"):
				cs.call("save_progress")
		var eb: Node = _eb()
		if eb != null and eb.has_signal("dlc_hd_textures_toggled"):
			eb.emit_signal("dlc_hd_textures_toggled", next_hd)
		_play_ui_click()
		_style_hd_textures_button(true, next_hd)
	else:
		_save_state()
		_play_ui_click()
		var eb: Node = _eb()
		if eb != null and eb.has_signal("request_open_resource_manager"):
			eb.emit_signal("request_open_resource_manager", GameConstants.DLC_PACK_HD_TEXTURES, false)
		if not _in_battle and visible:
			visible = false
			closed.emit()


# --- Tab 3 Callbacks ---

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


# --- Left Column Battle Navigation ---

func _refresh_reload_checkpoint_visibility() -> void:
	if not is_instance_valid(_btn_reload_checkpoint):
		return
	var can_reload: bool = false
	if _in_battle:
		var cs: Node = _state()
		if cs != null and cs.has_method("has_active_checkpoint"):
			var cur_ch: String = str(cs.get("current_chapter_id")) if "current_chapter_id" in cs else ""
			can_reload = bool(cs.call("has_active_checkpoint", cur_ch))
	_btn_reload_checkpoint.visible = can_reload


func _on_reload_checkpoint_pressed() -> void:
	if _nav_request_pending:
		return
	_nav_request_pending = true
	_save_state()
	_play_ui_click()
	visible = false
	var eb: Node = _eb()
	if eb != null and eb.has_signal("request_reload_checkpoint"):
		eb.emit_signal("request_reload_checkpoint")
		_nav_request_pending = false
	else:
		_nav_request_pending = false
		var tree_c: SceneTree = get_tree()
		if tree_c != null:
			tree_c.paused = false
		closed.emit()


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
# STYLING, EVENTBUS, SAFE-AREA & AUTOLOAD HELPERS
# ==============================================================================

func _style_tab_button(btn: Button, active: bool) -> void:
	if not is_instance_valid(btn):
		return
	if active:
		btn.add_theme_stylebox_override("normal", _make_panel_style(COL_AMBER, COL_GOLD, 1))
		btn.add_theme_stylebox_override("hover", _make_panel_style(COL_AMBER_HOT, COL_GOLD, 2))
		btn.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.76, 0.38, 0.10, 1.0), COL_GOLD, 1))
		btn.add_theme_color_override("font_color", Color(0.05, 0.06, 0.05, 1.0))
		btn.add_theme_color_override("font_hover_color", Color(0.04, 0.05, 0.04, 1.0))
	else:
		btn.add_theme_stylebox_override("normal", _make_panel_style(COL_BG_DARK, COL_BORDER, 1))
		btn.add_theme_stylebox_override("hover", _make_panel_style(Color(0.14, 0.17, 0.15, 0.94), COL_AMBER, 1))
		btn.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.22, 0.15, 0.08, 0.94), COL_GOLD, 1))
		btn.add_theme_color_override("font_color", COL_TEXT_DIM)
		btn.add_theme_color_override("font_hover_color", COL_GOLD)


func _style_invert_y_button(enabled: bool) -> void:
	if not is_instance_valid(_btn_invert_y_toggle):
		return
	_btn_invert_y_toggle.text = "ĐANG BẬT" if enabled else "ĐANG TẮT"
	_apply_toggle_style(_btn_invert_y_toggle, enabled, COL_AMBER)


func _style_gyro_mode_buttons(mode_val: int) -> void:
	_apply_toggle_style(_btn_gyro_off, mode_val == GameConstants.GyroMode.OFF, COL_BORDER)
	_apply_toggle_style(_btn_gyro_ads, mode_val == GameConstants.GyroMode.ADS_ONLY, COL_CYAN)
	_apply_toggle_style(_btn_gyro_always, mode_val == GameConstants.GyroMode.ALWAYS, COL_EMERALD)


func _style_difficulty_buttons(diff_val: int) -> void:
	_apply_toggle_style(_btn_diff_chien_si, diff_val == GameConstants.Difficulty.CHIEN_SI, COL_EMERALD)
	_apply_toggle_style(_btn_diff_cuu_binh, diff_val == GameConstants.Difficulty.CUU_BINH, COL_AMBER)
	_apply_toggle_style(_btn_diff_thuc_te, diff_val == GameConstants.Difficulty.THUC_TE, COL_CRIMSON)


func _style_graphics_preset_buttons(preset: String) -> void:
	var norm: String = GameConstants.normalize_graphics_preset(preset)
	_apply_toggle_style(_btn_gfx_low, norm == GameConstants.GRAPHICS_PRESET_LOW, COL_CYAN)
	_apply_toggle_style(_btn_gfx_medium, norm == GameConstants.GRAPHICS_PRESET_MEDIUM, COL_EMERALD)
	_apply_toggle_style(_btn_gfx_high, norm == GameConstants.GRAPHICS_PRESET_HIGH, COL_AMBER)
	_apply_toggle_style(_btn_gfx_ultra, norm == GameConstants.GRAPHICS_PRESET_ULTRA, COL_GOLD)
	if is_instance_valid(_lbl_gfx_summary):
		var prof: Dictionary = GameConstants.get_graphics_preset_profile(norm)
		var pct: int = int(round(float(prof.get("render_scale", 1.0)) * 100.0))
		var aa_txt: String = "Tắt AA"
		var msaa_idx: int = int(prof.get("msaa", 0))
		if msaa_idx >= 2:
			aa_txt = "MSAA 4x"
		elif msaa_idx == 1:
			aa_txt = "MSAA 2x"
		elif bool(prof.get("fxaa", false)):
			aa_txt = "FXAA"
		var sh_txt: String = "Bóng %dm" % int(round(float(prof.get("shadow_dist", 0.0)))) if bool(prof.get("shadows_enabled", false)) else "Tắt bóng"
		_lbl_gfx_summary.text = "%d%% | %s | %s" % [pct, aa_txt, sh_txt]


func _style_fps_buttons(fps_val: int) -> void:
	var is_30: bool = (fps_val <= 45)
	var is_120: bool = (fps_val >= 90)
	var is_60: bool = (not is_30 and not is_120)
	_apply_toggle_style(_btn_fps_30, is_30, COL_AMBER)
	_apply_toggle_style(_btn_fps_60, is_60, COL_EMERALD)
	_apply_toggle_style(_btn_fps_120, is_120, COL_GOLD)


func _style_fps_counter_button(enabled: bool) -> void:
	if not is_instance_valid(_btn_fps_counter_toggle):
		return
	_btn_fps_counter_toggle.text = "ĐANG BẬT" if enabled else "ĐANG TẮT"
	_apply_toggle_style(_btn_fps_counter_toggle, enabled, COL_EMERALD)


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


func _style_auto_ads_button(enabled: bool) -> void:
	if not is_instance_valid(_btn_auto_ads_on_fire):
		return
	_btn_auto_ads_on_fire.text = "BẬT" if enabled else "TẮT"
	_apply_toggle_style(_btn_auto_ads_on_fire, enabled, COL_EMERALD)


func _style_left_fire_button(enabled: bool) -> void:
	if not is_instance_valid(_btn_left_fire_toggle):
		return
	_btn_left_fire_toggle.text = "ĐANG BẬT" if enabled else "ĐANG TẮT"
	_apply_toggle_style(_btn_left_fire_toggle, enabled, COL_EMERALD)


func _style_manual_lean_button(enabled: bool) -> void:
	if not is_instance_valid(_btn_manual_lean_toggle):
		return
	_btn_manual_lean_toggle.text = "ĐANG BẬT" if enabled else "ĐANG TẮT"
	_apply_toggle_style(_btn_manual_lean_toggle, enabled, COL_EMERALD)


func _style_lean_mode_button(hold_mode: bool) -> void:
	if not is_instance_valid(_btn_lean_mode_toggle):
		return
	_btn_lean_mode_toggle.text = "GIỮ (HOLD)" if hold_mode else "CHẠM (TAP)"
	_apply_toggle_style(_btn_lean_mode_toggle, hold_mode, COL_AMBER)


func _style_hq_audio_button(installed: bool, enabled: bool) -> void:
	if not is_instance_valid(_btn_hq_audio_toggle):
		return
	if installed:
		_btn_hq_audio_toggle.text = "HQ 44.1KHZ: BẬT" if enabled else "HQ 44.1KHZ: TẮT"
		_apply_toggle_style(_btn_hq_audio_toggle, enabled, COL_EMERALD)
	else:
		_btn_hq_audio_toggle.text = "TẢI GÓI HQ"
		_apply_toggle_style(_btn_hq_audio_toggle, true, COL_AMBER)


func _style_hd_textures_button(installed: bool, enabled: bool) -> void:
	if not is_instance_valid(_btn_hd_textures_toggle):
		return
	if installed:
		_btn_hd_textures_toggle.text = "HD 2K PBR: BẬT" if enabled else "HD 2K PBR: TẮT"
		_apply_toggle_style(_btn_hd_textures_toggle, enabled, COL_EMERALD)
	else:
		_btn_hd_textures_toggle.text = "TẢI GÓI 2K"
		_apply_toggle_style(_btn_hd_textures_toggle, true, COL_AMBER)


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
	if eb.has_signal("dlc_hd_textures_toggled") and not eb.is_connected("dlc_hd_textures_toggled", _on_dlc_hd_textures_toggled):
		eb.connect("dlc_hd_textures_toggled", _on_dlc_hd_textures_toggled)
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
		if eb.has_signal("dlc_hd_textures_toggled") and eb.is_connected("dlc_hd_textures_toggled", _on_dlc_hd_textures_toggled):
			eb.disconnect("dlc_hd_textures_toggled", _on_dlc_hd_textures_toggled)
	_signals_connected = false


func _on_hud_layout_changed() -> void:
	if visible and not _syncing_ui:
		_pull_values_from_state()


func _on_dlc_audio_state_changed(pack_id: String) -> void:
	if (pack_id == GameConstants.DLC_PACK_AUDIO_HQ or pack_id == GameConstants.DLC_PACK_HD_TEXTURES) and visible and not _syncing_ui:
		_pull_values_from_state()


func _on_dlc_pack_deleted(pack_id: String, _freed_bytes: int) -> void:
	if (pack_id == GameConstants.DLC_PACK_AUDIO_HQ or pack_id == GameConstants.DLC_PACK_HD_TEXTURES) and visible and not _syncing_ui:
		_pull_values_from_state()


func _on_dlc_audio_hq_toggled(_enabled: bool) -> void:
	if visible and not _syncing_ui:
		_pull_values_from_state()


func _on_dlc_hd_textures_toggled(_enabled: bool) -> void:
	if visible and not _syncing_ui:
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
	btn.add_theme_font_size_override("font_size", 14 if is_primary else 12)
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
		left_m = clampf(maxf(MIN_SAFE_PAD_X, float(maxi(0, safe_r.position.x - win_p.x)) * sx + 12.0), MIN_SAFE_PAD_X, vp.x * 0.14)
		right_m = clampf(maxf(MIN_SAFE_PAD_X, float(maxi(0, (win_p.x + win_sz.x) - (safe_r.position.x + safe_r.size.x))) * sx + 12.0), MIN_SAFE_PAD_X, vp.x * 0.14)
		top_m = clampf(maxf(MIN_SAFE_PAD_Y, float(maxi(0, safe_r.position.y - win_p.y)) * sy + 8.0), MIN_SAFE_PAD_Y, vp.y * 0.12)
		bot_m = clampf(maxf(MIN_SAFE_PAD_Y, float(maxi(0, (win_p.y + win_sz.y) - (safe_r.position.y + safe_r.size.y))) * sy + 8.0), MIN_SAFE_PAD_Y, vp.y * 0.12)

	_margin_root.add_theme_constant_override("margin_left", int(round(left_m)))
	_margin_root.add_theme_constant_override("margin_right", int(round(right_m)))
	_margin_root.add_theme_constant_override("margin_top", int(round(top_m)))
	_margin_root.add_theme_constant_override("margin_bottom", int(round(bot_m)))

	if is_instance_valid(_modal_panel):
		var avail_w: float = maxf(vp.x - left_m - right_m, 480.0)
		var avail_h: float = maxf(vp.y - top_m - bot_m, 340.0)
		_modal_panel.custom_minimum_size = Vector2(minf(880.0, avail_w), minf(560.0, avail_h))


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
