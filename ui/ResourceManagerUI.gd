class_name ResourceManagerUI
extends Control

# Full-screen Modular DLC (.pck) Resource Manager for Chien Truong Tay Nam 77-79 (v3.5.0).
# Dark-olive-tactical aesthetic matching MainMenuScene & HUDLayoutEditorUI.
# 100% zero Unicode emojis/dingbats -- crisp VectorIconDrawer geometric glyphs.
# 100% iOS Double-Touch immune (ignores DEVICE_ID_EMULATION + 160ms action debounce).
# Safe-area responsive across iPhone 19.5:9 (1170x540) and Desktop (1280x720).

signal manager_closed()

# Numeric DLCPackStatus contract (matches GameConstants.DLCPackStatus without hard compile dep)
const STATUS_NOT_INSTALLED: int = 0
const STATUS_QUEUED: int = 1
const STATUS_CHECKING_SPACE: int = 2
const STATUS_DOWNLOADING: int = 3
const STATUS_PAUSED: int = 4
const STATUS_VERIFYING_HASH: int = 5
const STATUS_INSTALLED: int = 6
const STATUS_UPDATE_AVAILABLE: int = 7
const STATUS_INCOMPATIBLE_ENGINE: int = 8
const STATUS_FAILED: int = 9

const MIN_SAFE_PAD_X: float = 18.0
const MIN_SAFE_PAD_Y: float = 12.0
const DEBOUNCE_MS: int = 160
const TOUCH_DRAG_SLOP_PX: float = 18.0
const TOAST_DURATION_SEC: float = 4.8

const BYTES_PER_KB: float = 1024.0
const BYTES_PER_MB: float = 1048576.0
const BYTES_PER_GB: float = 1073741824.0

const COL_BACKDROP: Color = Color(0.02, 0.04, 0.03, 0.90)
const COL_SUB_BACKDROP: Color = Color(0.01, 0.02, 0.02, 0.78)
const COL_SHELL_BG: Color = Color(0.06, 0.08, 0.07, 0.96)
const COL_HEADER_BG: Color = Color(0.05, 0.07, 0.06, 0.98)
const COL_CARD_BG: Color = Color(0.08, 0.11, 0.09, 0.95)
const COL_CARD_FOCUS_BG: Color = Color(0.14, 0.13, 0.08, 0.97)
const COL_BADGE_BG: Color = Color(0.05, 0.07, 0.06, 0.92)
const COL_OLIVE: Color = Color(0.24, 0.34, 0.20, 1.0)
const COL_AMBER: Color = Color(0.92, 0.48, 0.14, 1.0)
const COL_AMBER_HOT: Color = Color(0.98, 0.58, 0.18, 1.0)
const COL_GOLD: Color = Color(0.98, 0.78, 0.24, 1.0)
const COL_EMERALD: Color = Color(0.24, 0.82, 0.48, 1.0)
const COL_SKY: Color = Color(0.32, 0.72, 0.96, 1.0)
const COL_CRIMSON: Color = Color(0.86, 0.26, 0.24, 1.0)
const COL_CRIMSON_BG: Color = Color(0.24, 0.08, 0.08, 0.94)
const COL_CRIMSON_HOVER: Color = Color(0.34, 0.11, 0.10, 0.96)
const COL_TEXT: Color = Color(0.94, 0.92, 0.87, 1.0)
const COL_TEXT_DIM: Color = Color(0.74, 0.77, 0.72, 0.88)
const COL_TEXT_DARK: Color = Color(0.05, 0.06, 0.05, 1.0)
const COL_BORDER: Color = Color(0.50, 0.58, 0.48, 0.38)
const COL_DIVIDER: Color = Color(0.48, 0.56, 0.46, 0.26)

const CATEGORY_TABS: Array[Dictionary] = [
	{"id": "all", "label": "TẤT CẢ"},
	{"id": "graphics", "label": "ĐỒ HỌA HD"},
	{"id": "chapter", "label": "CHIẾN DỊCH"},
	{"id": "audio", "label": "ÂM THANH HQ"},
]


class ResourceGlyphView extends Control:
	var icon_name: String = "storage"
	var icon_color: Color = Color(0.94, 0.92, 0.87, 1.0)
	var icon_line_width: float = 1.9

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var sz: float = minf(size.x, size.y) * 0.86
		VectorIconDrawer.draw_icon(self, icon_name, c, sz, icon_color, icon_line_width)


class BackChevronView extends Control:
	var glyph_color: Color = Color(0.94, 0.92, 0.87, 1.0)

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.34
		if r <= 0.5:
			return
		var pts: PackedVector2Array = PackedVector2Array([
			Vector2(c.x + r * 0.45, c.y - r),
			Vector2(c.x - r * 0.55, c.y),
			Vector2(c.x + r * 0.45, c.y + r),
		])
		VectorIconDrawer.begin_batch()
		VectorIconDrawer.batch_polyline(pts, glyph_color, 2.2)
		VectorIconDrawer.flush_batch(self)


class StatusDotView extends Control:
	var dot_color: Color = Color(0.24, 0.82, 0.48, 1.0)

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.36
		if r <= 0.5:
			return
		VectorIconDrawer.begin_batch()
		VectorIconDrawer.batch_circle(c, r, dot_color, 14)
		VectorIconDrawer.flush_batch(self)


# Lifecycle & state
var _ui_built: bool = false
var _category_filter: String = "all"
var _focused_pack_id: String = ""
var _is_offline: bool = false
var _has_manifest_status_event: bool = false
var _pending_delete_pack_id: String = ""
var _pending_delete_bytes: int = 0
var _pending_missing_packs: Array[Dictionary] = []
var _suppress_delete_signal_toast_pack: String = ""
var _last_toast_text: String = ""
var _last_toast_ms: int = -10000
var _toast_timer: float = 0.0

# Safe area metrics
var _safe_left: float = MIN_SAFE_PAD_X
var _safe_right: float = MIN_SAFE_PAD_X
var _safe_top: float = MIN_SAFE_PAD_Y
var _safe_bottom: float = MIN_SAFE_PAD_Y
var _is_compact: bool = false

# Telemetry caches updated by live signals / getters (avoids rebuilding cards at 60Hz)
var _progress_cache: Dictionary = {} # pack_id -> {done: int, total: int, speed: float}
var _verify_cache: Dictionary = {} # pack_id -> float (0.0..1.0)
var _error_cache: Dictionary = {} # pack_id -> String
var _local_toggle_fallback: Dictionary = {
	"enable_hd_textures": true,
	"enable_hq_audio": true,
}

# Input debounce & touch tracking (100% iOS double-touch immunity)
var _action_last_ms: Dictionary = {} # action_key -> int msec
var _touch_finger_id: int = -1
var _touch_start_pos: Vector2 = Vector2.ZERO
var _touch_moved: bool = false
var _touch_target_btn: Button = null
var _mouse_target_btn: Button = null

# Signal connection tracking (0 leaks on _exit_tree)
var _connected_signal_entries: Array[Dictionary] = []
var _resized_connected: bool = false

# UI nodes
var _backdrop_rect: ColorRect = null
var _margin_root: MarginContainer = null
var _manager_shell: PanelContainer = null
var _header_pad: MarginContainer = null
var _tabs_pad: MarginContainer = null
var _btn_back: Button = null
var _lbl_title: Label = null
var _lbl_storage_free: Label = null
var _wifi_off_glyph: ResourceGlyphView = null
var _online_dot_glyph: StatusDotView = null
var _lbl_net_status: Label = null
var _btn_refresh: Button = null
var _lbl_used_pill: Label = null
var _tab_buttons: Dictionary = {} # cat_id -> Button
var _scroll_container: ScrollContainer = null
var _pack_list_vbox: VBoxContainer = null
var _card_widgets: Dictionary = {} # pack_id -> Dictionary of widget refs

# Delete confirmation sub-modal
var _delete_overlay: Control = null
var _delete_card: PanelContainer = null
var _lbl_delete_body: Label = null
var _btn_delete_confirm: Button = null
var _btn_delete_cancel: Button = null

# Missing-chapter-pack prompt modal
var _prompt_overlay: Control = null
var _prompt_card: PanelContainer = null
var _lbl_prompt_body: Label = null
var _btn_prompt_download: Button = null
var _btn_prompt_download_lbl: Label = null
var _btn_prompt_later: Button = null

# Non-blocking bottom toast
var _toast_anchor: MarginContainer = null
var _toast_panel: PanelContainer = null
var _toast_icon: ResourceGlyphView = null
var _lbl_toast: Label = null

# Cached autoload references
var _cached_dlc: Node = null
var _cached_eb: Node = null
var _cached_state: Node = null
var _cached_audio: Node = null


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	name = "ResourceManagerUI"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(false)

	_ensure_ui_built()
	visible = false
	_apply_safe_margins()
	if not _resized_connected:
		resized.connect(_apply_safe_margins)
		_resized_connected = true
	_connect_dlc_signals()


func _exit_tree() -> void:
	_reset_pointer_state()
	set_process(false)
	_disconnect_dlc_signals()
	if _resized_connected and is_connected("resized", _apply_safe_margins):
		disconnect("resized", _apply_safe_margins)
	_resized_connected = false

	_card_widgets.clear()
	_tab_buttons.clear()
	_progress_cache.clear()
	_verify_cache.clear()
	_error_cache.clear()
	_pending_missing_packs.clear()
	_action_last_ms.clear()

	_cached_dlc = null
	_cached_eb = null
	_cached_state = null
	_cached_audio = null


func _process(delta: float) -> void:
	if _toast_timer <= 0.0:
		set_process(false)
		return
	_toast_timer -= delta
	if _toast_timer <= 0.0:
		_toast_timer = 0.0
		if is_instance_valid(_toast_panel):
			_toast_panel.visible = false
			_toast_panel.modulate.a = 1.0
		set_process(false)
	elif _toast_timer < 0.6 and is_instance_valid(_toast_panel):
		_toast_panel.modulate.a = clampf(_toast_timer / 0.6, 0.0, 1.0)


# ==============================================================================
# PUBLIC API
# ==============================================================================

func open_manager(focus_pack_id: String = "", auto_start_download: bool = false) -> void:
	_ensure_ui_built()
	_reset_pointer_state()
	_action_last_ms.clear()
	_connect_dlc_signals()

	_focused_pack_id = focus_pack_id.strip_edges()
	visible = true
	if is_instance_valid(_manager_shell):
		_manager_shell.visible = true
	if is_instance_valid(_delete_overlay):
		_delete_overlay.visible = false
	if is_instance_valid(_prompt_overlay):
		_prompt_overlay.visible = false

	# Ensure focused pack is visible regardless of previous tab filter
	if not _focused_pack_id.is_empty() and _category_filter != "all":
		var all_packs: Array[Dictionary] = _fetch_all_packs()
		for p in all_packs:
			if str(p.get("id", "")) == _focused_pack_id:
				var p_cat: String = str(p.get("category", "")).strip_edges().to_lower()
				if p_cat != _category_filter:
					_category_filter = "all"
				break

	_apply_safe_margins()
	refresh_ui()

	if auto_start_download and not _focused_pack_id.is_empty():
		_trigger_download_or_resume_for_pack(_focused_pack_id)
		refresh_ui()

	if not _focused_pack_id.is_empty() and is_inside_tree():
		call_deferred("_scroll_to_focused_pack")


func close_manager() -> void:
	_reset_pointer_state()
	_pending_delete_pack_id = ""
	_pending_delete_bytes = 0
	_pending_missing_packs.clear()

	var was_visible: bool = visible
	if is_instance_valid(_delete_overlay):
		_delete_overlay.visible = false
	if is_instance_valid(_prompt_overlay):
		_prompt_overlay.visible = false
	if is_instance_valid(_manager_shell):
		_manager_shell.visible = false
	visible = false

	if was_visible:
		manager_closed.emit()


func show_missing_chapter_prompt(chapter_title: String, missing_packs: Array) -> void:
	_ensure_ui_built()
	_reset_pointer_state()
	_action_last_ms.clear()
	_connect_dlc_signals()

	_pending_missing_packs.clear()
	var names: PackedStringArray = PackedStringArray()
	var total_bytes: int = 0
	var dlc: Node = _dlc()

	for entry_v in missing_packs:
		var pack_dict: Dictionary = {}
		if entry_v is Dictionary:
			pack_dict = (entry_v as Dictionary).duplicate(true)
		elif entry_v is String:
			var pid_str: String = str(entry_v).strip_edges()
			if not pid_str.is_empty():
				if dlc != null and dlc.has_method("get_pack_info"):
					var info_v: Variant = dlc.call("get_pack_info", pid_str)
					if info_v is Dictionary and not (info_v as Dictionary).is_empty():
						pack_dict = (info_v as Dictionary).duplicate(true)
				if pack_dict.is_empty():
					pack_dict = {"id": pid_str, "title_vi": pid_str, "size_bytes": 0}
		if pack_dict.is_empty():
			continue
		_pending_missing_packs.append(pack_dict)
		var pname: String = _get_pack_title(pack_dict)
		if not pname.is_empty():
			names.append(pname)
		total_bytes += maxi(0, int(pack_dict.get("size_bytes", 0)))

	if _pending_missing_packs.is_empty():
		return

	var clean_chapter: String = chapter_title.strip_edges()
	if clean_chapter.is_empty():
		clean_chapter = "này"
	var joined_names: String = ", ".join(names)
	var size_str: String = _format_bytes(total_bytes)

	if is_instance_valid(_lbl_prompt_body):
		_lbl_prompt_body.text = "Chương '%s' cần tải gói %s (%s). Dữ liệu được lưu bền trên iPhone để chơi Offline hoàn toàn." % [
			clean_chapter,
			joined_names,
			size_str,
		]
	if is_instance_valid(_btn_prompt_download_lbl):
		_btn_prompt_download_lbl.text = "TẢI NGAY (%s)" % size_str

	var manager_already_open: bool = visible and is_instance_valid(_manager_shell) and _manager_shell.visible
	visible = true
	if is_instance_valid(_manager_shell):
		_manager_shell.visible = manager_already_open
	if is_instance_valid(_delete_overlay):
		_delete_overlay.visible = false
	if is_instance_valid(_prompt_overlay):
		_prompt_overlay.visible = true
	_apply_safe_margins()


func set_category_filter(cat: String) -> void:
	var norm: String = cat.strip_edges().to_lower()
	if norm != "all" and norm != "graphics" and norm != "chapter" and norm != "audio":
		norm = "all"
	_category_filter = norm
	_update_tab_styles()
	_rebuild_pack_list()
	if is_instance_valid(_scroll_container):
		_scroll_container.scroll_vertical = 0


func refresh_ui() -> void:
	_ensure_ui_built()
	_connect_dlc_signals()
	_sync_offline_state_from_dlc()
	_update_header_telemetry()
	_update_tab_styles()
	_rebuild_pack_list()


func get_visible_pack_card_count() -> int:
	if not is_instance_valid(_pack_list_vbox):
		return 0
	var count: int = 0
	for key_v in _card_widgets.keys():
		var w_v: Variant = _card_widgets[key_v]
		if not (w_v is Dictionary):
			continue
		var panel: Control = (w_v as Dictionary).get("panel", null) as Control
		if is_instance_valid(panel) and panel.visible and panel.get_parent() == _pack_list_vbox:
			count += 1
	return count


func get_back_button_rect() -> Rect2:
	if is_instance_valid(_btn_back) and is_instance_valid(_manager_shell) and _manager_shell.visible:
		var gr: Rect2 = _btn_back.get_global_rect()
		if gr.size.x >= 1.0 and gr.size.y >= 1.0:
			var inv: Transform2D = get_global_transform_with_canvas().affine_inverse()
			var p0: Vector2 = inv * gr.position
			var p1: Vector2 = inv * gr.end
			return Rect2(p0, p1 - p0).abs()
		return Rect2(_safe_left + 12.0, _safe_top + 14.0, 122.0, 42.0)
	return Rect2()


func is_prompt_visible() -> bool:
	return visible and is_instance_valid(_prompt_overlay) and _prompt_overlay.visible


# ==============================================================================
# INPUT HANDLING (100% iOS DOUBLE-TOUCH IMMUNE)
# ==============================================================================

func _input(event: InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventMouseMotion) and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if not is_visible_in_tree():
		return

	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE:
			_handle_escape_pressed()
			_mark_viewport_handled()
		return

	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.index < 0 or st.index > 31:
			_mark_viewport_handled()
			return
		var local_pt: Vector2 = _to_local_pos(st.position)
		if st.pressed:
			if _touch_finger_id == -1:
				_touch_finger_id = st.index
				_touch_start_pos = local_pt
				_touch_moved = false
				_touch_target_btn = _find_button_at_local_point(local_pt)
		elif st.index == _touch_finger_id:
			var target: Button = _touch_target_btn
			var moved: bool = _touch_moved or (local_pt.distance_to(_touch_start_pos) > TOUCH_DRAG_SLOP_PX)
			_touch_finger_id = -1
			_touch_target_btn = null
			_touch_moved = false
			if not moved and is_instance_valid(target) and not target.disabled and _is_point_in_button(target, local_pt):
				target.emit_signal("pressed")
				_mark_viewport_handled()
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		if sd.index == _touch_finger_id:
			var local_pt: Vector2 = _to_local_pos(sd.position)
			if local_pt.distance_to(_touch_start_pos) > TOUCH_DRAG_SLOP_PX:
				_touch_moved = true
				_touch_target_btn = null


func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventMouseMotion) and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if not is_visible_in_tree():
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		accept_event()
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		var local_pt: Vector2 = mb.position
		if mb.pressed:
			_mouse_target_btn = _find_button_at_local_point(local_pt)
		else:
			var target: Button = _mouse_target_btn
			_mouse_target_btn = null
			if is_instance_valid(target) and not target.disabled and _is_point_in_button(target, local_pt):
				target.emit_signal("pressed")


func _handle_escape_pressed() -> void:
	if is_instance_valid(_delete_overlay) and _delete_overlay.visible:
		_on_delete_cancel_pressed()
	elif is_instance_valid(_prompt_overlay) and _prompt_overlay.visible:
		_on_prompt_later_pressed()
	else:
		_on_back_pressed()


func _find_button_at_local_point(local_pt: Vector2) -> Button:
	var candidates: Array[Button] = []
	if is_instance_valid(_delete_overlay) and _delete_overlay.visible:
		candidates = [_btn_delete_confirm, _btn_delete_cancel]
	elif is_instance_valid(_prompt_overlay) and _prompt_overlay.visible:
		candidates = [_btn_prompt_download, _btn_prompt_later]
	elif is_instance_valid(_manager_shell) and _manager_shell.visible:
		candidates.append(_btn_back)
		candidates.append(_btn_refresh)
		for tab_v in _tab_buttons.values():
			var tb: Button = tab_v as Button
			if is_instance_valid(tb):
				candidates.append(tb)
		for w_v in _card_widgets.values():
			if not (w_v is Dictionary):
				continue
			var btns_v: Variant = (w_v as Dictionary).get("buttons", [])
			if btns_v is Array:
				for b_v in (btns_v as Array):
					var cb: Button = b_v as Button
					if is_instance_valid(cb):
						candidates.append(cb)

	for btn in candidates:
		if is_instance_valid(btn) and btn.is_visible_in_tree() and _is_point_in_button(btn, local_pt):
			return btn
	return null


func _is_point_in_button(btn: Button, local_pt: Vector2) -> bool:
	if not is_instance_valid(btn) or not btn.is_visible_in_tree():
		return false
	var inv: Transform2D = get_global_transform_with_canvas().affine_inverse()
	var gr: Rect2 = btn.get_global_rect()
	if gr.size.x < 1.0 or gr.size.y < 1.0:
		return false
	var p0: Vector2 = inv * gr.position
	var p1: Vector2 = inv * gr.end
	var lr: Rect2 = Rect2(p0, p1 - p0).abs()
	if is_instance_valid(_scroll_container) and _scroll_container.is_ancestor_of(btn):
		var sgr: Rect2 = _scroll_container.get_global_rect()
		var sp0: Vector2 = inv * sgr.position
		var sp1: Vector2 = inv * sgr.end
		var slr: Rect2 = Rect2(sp0, sp1 - sp0).abs()
		lr = lr.intersection(slr)
		if lr.size.x < 1.0 or lr.size.y < 1.0:
			return false
	return lr.has_point(local_pt)


func _to_local_pos(screen_pos: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * screen_pos


func _mark_viewport_handled() -> void:
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.set_input_as_handled()


func _reset_pointer_state() -> void:
	_touch_finger_id = -1
	_touch_target_btn = null
	_touch_moved = false
	_mouse_target_btn = null


func _allow_action(action_key: String) -> bool:
	var now_ms: int = Time.get_ticks_msec()
	var prev_ms: int = int(_action_last_ms.get(action_key, -10000))
	if now_ms - prev_ms < DEBOUNCE_MS:
		return false
	_action_last_ms[action_key] = now_ms
	return true


# ==============================================================================
# UI TREE CONSTRUCTION
# ==============================================================================

func _ensure_ui_built() -> void:
	if _ui_built:
		return
	_ui_built = true

	# Root modal backdrop blocks clicks from bleeding through to MainMenuScene underneath
	_backdrop_rect = ColorRect.new()
	_backdrop_rect.name = "ModalBackdrop"
	_backdrop_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop_rect.color = COL_BACKDROP
	_backdrop_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop_rect)

	# Safe-area container for main manager shell
	_margin_root = MarginContainer.new()
	_margin_root.name = "SafeAreaRoot"
	_margin_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_margin_root.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_margin_root)

	_manager_shell = PanelContainer.new()
	_manager_shell.name = "ManagerShell"
	_manager_shell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_manager_shell.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_manager_shell.mouse_filter = Control.MOUSE_FILTER_STOP
	_manager_shell.add_theme_stylebox_override("panel", _make_box(COL_SHELL_BG, COL_BORDER, 1, 2, 0.0, 0.0))
	_margin_root.add_child(_manager_shell)

	var shell_vbox: VBoxContainer = VBoxContainer.new()
	shell_vbox.name = "ShellVBox"
	shell_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shell_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shell_vbox.add_theme_constant_override("separation", 0)
	_manager_shell.add_child(shell_vbox)

	# Crisp top amber tactical rail
	var top_rail: ColorRect = ColorRect.new()
	top_rail.custom_minimum_size = Vector2(0.0, 3.0)
	top_rail.color = COL_AMBER
	top_rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shell_vbox.add_child(top_rail)

	_build_header_bar(shell_vbox)
	shell_vbox.add_child(_make_divider())
	_build_category_tabs_row(shell_vbox)
	shell_vbox.add_child(_make_divider())
	_build_pack_scroll_area(shell_vbox)

	_build_delete_confirmation_modal()
	_build_missing_chapter_prompt_modal()
	_build_toast_overlay()


func _build_header_bar(parent: VBoxContainer) -> void:
	var header_bg: PanelContainer = PanelContainer.new()
	header_bg.name = "HeaderBar"
	header_bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_bg.add_theme_stylebox_override("panel", _make_box(COL_HEADER_BG, Color(0.0, 0.0, 0.0, 0.0), 0, 0, 0.0, 0.0))
	parent.add_child(header_bg)

	_header_pad = MarginContainer.new()
	_header_pad.add_theme_constant_override("margin_left", 16)
	_header_pad.add_theme_constant_override("margin_right", 16)
	_header_pad.add_theme_constant_override("margin_top", 10)
	_header_pad.add_theme_constant_override("margin_bottom", 10)
	header_bg.add_child(_header_pad)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_header_pad.add_child(row)

	# Left: QUAY LAI button with crisp vector chevron
	_btn_back = _create_back_button()
	_btn_back.name = "BtnBack"
	_btn_back.pressed.connect(_on_back_pressed)
	row.add_child(_btn_back)

	# Center-left: Title + Storage/Online subtitle
	var title_stack: VBoxContainer = VBoxContainer.new()
	title_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_stack.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_stack.add_theme_constant_override("separation", 3)
	row.add_child(title_stack)

	_lbl_title = Label.new()
	_lbl_title.name = "LblManagerTitle"
	_lbl_title.text = "QUẢN LÝ TÀI NGUYÊN (.PCK)"
	_lbl_title.clip_text = true
	_lbl_title.add_theme_font_size_override("font_size", 20)
	_lbl_title.add_theme_color_override("font_color", COL_TEXT)
	title_stack.add_child(_lbl_title)

	var sub_row: HBoxContainer = HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 6)
	title_stack.add_child(sub_row)

	_lbl_storage_free = Label.new()
	_lbl_storage_free.text = "Bộ nhớ trống: --  |  Trạng thái:"
	_lbl_storage_free.add_theme_font_size_override("font_size", 12)
	_lbl_storage_free.add_theme_color_override("font_color", COL_TEXT_DIM)
	sub_row.add_child(_lbl_storage_free)

	_online_dot_glyph = StatusDotView.new()
	_online_dot_glyph.custom_minimum_size = Vector2(10.0, 10.0)
	_online_dot_glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_online_dot_glyph.dot_color = COL_EMERALD
	_online_dot_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_row.add_child(_online_dot_glyph)

	_wifi_off_glyph = ResourceGlyphView.new()
	_wifi_off_glyph.custom_minimum_size = Vector2(15.0, 15.0)
	_wifi_off_glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_wifi_off_glyph.icon_name = "wifi_off"
	_wifi_off_glyph.icon_color = COL_AMBER
	_wifi_off_glyph.icon_line_width = 1.8
	_wifi_off_glyph.visible = false
	_wifi_off_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_row.add_child(_wifi_off_glyph)

	_lbl_net_status = Label.new()
	_lbl_net_status.text = "TRỰC TUYẾN"
	_lbl_net_status.add_theme_font_size_override("font_size", 12)
	_lbl_net_status.add_theme_color_override("font_color", COL_EMERALD)
	sub_row.add_child(_lbl_net_status)

	# Right: LAM MOI button + DA DUNG pill
	var right_row: HBoxContainer = HBoxContainer.new()
	right_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	right_row.add_theme_constant_override("separation", 10)
	row.add_child(right_row)

	_btn_refresh = _create_icon_button("reload", "LÀM MỚI", Vector2(116.0, 42.0), "secondary")
	_btn_refresh.name = "BtnRefresh"
	_btn_refresh.pressed.connect(_on_refresh_pressed)
	right_row.add_child(_btn_refresh)

	var used_pill: PanelContainer = PanelContainer.new()
	used_pill.name = "UsedStoragePill"
	used_pill.custom_minimum_size = Vector2(158.0, 42.0)
	used_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	used_pill.add_theme_stylebox_override("panel", _make_box(Color(0.10, 0.14, 0.10, 0.94), Color(COL_OLIVE.r, COL_OLIVE.g, COL_OLIVE.b, 0.85), 1, 2, 12.0, 6.0))
	right_row.add_child(used_pill)

	var pill_row: HBoxContainer = HBoxContainer.new()
	pill_row.alignment = BoxContainer.ALIGNMENT_CENTER
	pill_row.add_theme_constant_override("separation", 8)
	used_pill.add_child(pill_row)

	var storage_glyph: ResourceGlyphView = ResourceGlyphView.new()
	storage_glyph.icon_name = "storage"
	storage_glyph.icon_color = COL_GOLD
	storage_glyph.custom_minimum_size = Vector2(18.0, 18.0)
	storage_glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	storage_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill_row.add_child(storage_glyph)

	_lbl_used_pill = Label.new()
	_lbl_used_pill.text = "ĐÃ DÙNG: 0 MB"
	_lbl_used_pill.add_theme_font_size_override("font_size", 12)
	_lbl_used_pill.add_theme_color_override("font_color", COL_TEXT)
	pill_row.add_child(_lbl_used_pill)


func _build_category_tabs_row(parent: VBoxContainer) -> void:
	_tabs_pad = MarginContainer.new()
	_tabs_pad.add_theme_constant_override("margin_left", 16)
	_tabs_pad.add_theme_constant_override("margin_right", 16)
	_tabs_pad.add_theme_constant_override("margin_top", 8)
	_tabs_pad.add_theme_constant_override("margin_bottom", 8)
	parent.add_child(_tabs_pad)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_tabs_pad.add_child(row)

	var lbl_filter: Label = Label.new()
	lbl_filter.text = "LỌC:"
	lbl_filter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lbl_filter.add_theme_font_size_override("font_size", 12)
	lbl_filter.add_theme_color_override("font_color", COL_TEXT_DIM)
	row.add_child(lbl_filter)

	_tab_buttons.clear()
	for tab_meta in CATEGORY_TABS:
		var cat_id: String = str(tab_meta.get("id", "all"))
		var cat_label: String = str(tab_meta.get("label", ""))
		var btn: Button = _create_text_button(cat_label, Vector2(118.0, 40.0), "tab_off")
		btn.name = "BtnTab_" + cat_id
		btn.pressed.connect(_on_tab_pressed.bind(cat_id))
		row.add_child(btn)
		_tab_buttons[cat_id] = btn


func _build_pack_scroll_area(parent: VBoxContainer) -> void:
	var list_pad: MarginContainer = MarginContainer.new()
	list_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_pad.add_theme_constant_override("margin_left", 16)
	list_pad.add_theme_constant_override("margin_right", 12)
	list_pad.add_theme_constant_override("margin_top", 10)
	list_pad.add_theme_constant_override("margin_bottom", 12)
	parent.add_child(list_pad)

	_scroll_container = ScrollContainer.new()
	_scroll_container.name = "PackScrollContainer"
	_scroll_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll_container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll_container.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll_container.follow_focus = false
	list_pad.add_child(_scroll_container)

	var inner_pad: MarginContainer = MarginContainer.new()
	inner_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner_pad.mouse_filter = Control.MOUSE_FILTER_PASS
	inner_pad.add_theme_constant_override("margin_right", 6)
	inner_pad.add_theme_constant_override("margin_bottom", 6)
	_scroll_container.add_child(inner_pad)

	_pack_list_vbox = VBoxContainer.new()
	_pack_list_vbox.name = "PackListVBox"
	_pack_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pack_list_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	_pack_list_vbox.add_theme_constant_override("separation", 10)
	inner_pad.add_child(_pack_list_vbox)


func _build_delete_confirmation_modal() -> void:
	_delete_overlay = Control.new()
	_delete_overlay.name = "DeleteConfirmOverlay"
	_delete_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_delete_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_delete_overlay.visible = false
	add_child(_delete_overlay)

	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = COL_SUB_BACKDROP
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_delete_overlay.add_child(dim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	_delete_overlay.add_child(center)

	_delete_card = PanelContainer.new()
	_delete_card.name = "DeleteConfirmCard"
	_delete_card.custom_minimum_size = Vector2(460.0, 0.0)
	_delete_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_delete_card.add_theme_stylebox_override("panel", _make_box(COL_SHELL_BG, COL_CRIMSON, 1, 2, 0.0, 0.0))
	center.add_child(_delete_card)

	var outer_v: VBoxContainer = VBoxContainer.new()
	outer_v.add_theme_constant_override("separation", 0)
	_delete_card.add_child(outer_v)

	var rail: ColorRect = ColorRect.new()
	rail.custom_minimum_size = Vector2(0.0, 3.0)
	rail.color = COL_CRIMSON
	outer_v.add_child(rail)

	var pad: MarginContainer = MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 22)
	pad.add_theme_constant_override("margin_right", 22)
	pad.add_theme_constant_override("margin_top", 18)
	pad.add_theme_constant_override("margin_bottom", 18)
	outer_v.add_child(pad)

	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	pad.add_child(col)

	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	col.add_child(hdr)

	var warn_icon: ResourceGlyphView = ResourceGlyphView.new()
	warn_icon.icon_name = "warning"
	warn_icon.icon_color = COL_CRIMSON
	warn_icon.custom_minimum_size = Vector2(22.0, 22.0)
	warn_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	warn_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr.add_child(warn_icon)

	var lbl_hdr: Label = Label.new()
	lbl_hdr.text = "XÁC NHẬN XÓA GÓI"
	lbl_hdr.add_theme_font_size_override("font_size", 17)
	lbl_hdr.add_theme_color_override("font_color", COL_TEXT)
	hdr.add_child(lbl_hdr)

	_lbl_delete_body = Label.new()
	_lbl_delete_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_delete_body.custom_minimum_size = Vector2(400.0, 48.0)
	_lbl_delete_body.add_theme_font_size_override("font_size", 13)
	_lbl_delete_body.add_theme_color_override("font_color", COL_TEXT_DIM)
	col.add_child(_lbl_delete_body)

	var btn_row: HBoxContainer = HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	btn_row.add_theme_constant_override("separation", 10)
	col.add_child(btn_row)

	_btn_delete_confirm = _create_icon_button("trash", "XÓA NGAY", Vector2(138.0, 42.0), "danger")
	_btn_delete_confirm.name = "BtnConfirmDelete"
	_btn_delete_confirm.pressed.connect(_on_delete_confirm_pressed)
	btn_row.add_child(_btn_delete_confirm)

	_btn_delete_cancel = _create_text_button("HỦY", Vector2(104.0, 42.0), "secondary")
	_btn_delete_cancel.name = "BtnCancelDelete"
	_btn_delete_cancel.pressed.connect(_on_delete_cancel_pressed)
	btn_row.add_child(_btn_delete_cancel)


func _build_missing_chapter_prompt_modal() -> void:
	_prompt_overlay = Control.new()
	_prompt_overlay.name = "MissingChapterPromptOverlay"
	_prompt_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_prompt_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_prompt_overlay.visible = false
	add_child(_prompt_overlay)

	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = COL_SUB_BACKDROP
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_prompt_overlay.add_child(dim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	_prompt_overlay.add_child(center)

	_prompt_card = PanelContainer.new()
	_prompt_card.name = "MissingChapterPromptCard"
	_prompt_card.custom_minimum_size = Vector2(510.0, 0.0)
	_prompt_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_prompt_card.add_theme_stylebox_override("panel", _make_box(COL_SHELL_BG, COL_AMBER, 1, 2, 0.0, 0.0))
	center.add_child(_prompt_card)

	var outer_v: VBoxContainer = VBoxContainer.new()
	outer_v.add_theme_constant_override("separation", 0)
	_prompt_card.add_child(outer_v)

	var rail: ColorRect = ColorRect.new()
	rail.custom_minimum_size = Vector2(0.0, 3.0)
	rail.color = COL_AMBER
	outer_v.add_child(rail)

	var pad: MarginContainer = MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 22)
	pad.add_theme_constant_override("margin_right", 22)
	pad.add_theme_constant_override("margin_top", 18)
	pad.add_theme_constant_override("margin_bottom", 18)
	outer_v.add_child(pad)

	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	pad.add_child(col)

	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	col.add_child(hdr)

	var warn_icon: ResourceGlyphView = ResourceGlyphView.new()
	warn_icon.icon_name = "warning"
	warn_icon.icon_color = COL_GOLD
	warn_icon.custom_minimum_size = Vector2(22.0, 22.0)
	warn_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	warn_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr.add_child(warn_icon)

	var lbl_hdr: Label = Label.new()
	lbl_hdr.text = "CHƯƠNG CHƯA TẢI TÀI NGUYÊN"
	lbl_hdr.add_theme_font_size_override("font_size", 17)
	lbl_hdr.add_theme_color_override("font_color", COL_GOLD)
	hdr.add_child(lbl_hdr)

	_lbl_prompt_body = Label.new()
	_lbl_prompt_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_prompt_body.custom_minimum_size = Vector2(450.0, 52.0)
	_lbl_prompt_body.add_theme_font_size_override("font_size", 13)
	_lbl_prompt_body.add_theme_color_override("font_color", COL_TEXT)
	col.add_child(_lbl_prompt_body)

	var btn_row: HBoxContainer = HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	btn_row.add_theme_constant_override("separation", 10)
	col.add_child(btn_row)

	_btn_prompt_download = _create_icon_button("download", "TẢI NGAY (0 MB)", Vector2(220.0, 42.0), "primary")
	_btn_prompt_download.name = "BtnPromptDownloadNow"
	_btn_prompt_download.pressed.connect(_on_prompt_download_now_pressed)
	_btn_prompt_download_lbl = _btn_prompt_download.find_child("BtnLabel", true, false) as Label
	btn_row.add_child(_btn_prompt_download)

	_btn_prompt_later = _create_text_button("ĐỂ SAU", Vector2(114.0, 42.0), "secondary")
	_btn_prompt_later.name = "BtnPromptLater"
	_btn_prompt_later.pressed.connect(_on_prompt_later_pressed)
	btn_row.add_child(_btn_prompt_later)


func _build_toast_overlay() -> void:
	_toast_anchor = MarginContainer.new()
	_toast_anchor.name = "ToastAnchor"
	_toast_anchor.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_toast_anchor.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_toast_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_anchor.add_theme_constant_override("margin_left", 32)
	_toast_anchor.add_theme_constant_override("margin_right", 32)
	_toast_anchor.add_theme_constant_override("margin_bottom", 24)
	add_child(_toast_anchor)

	var center: CenterContainer = CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_anchor.add_child(center)

	_toast_panel = PanelContainer.new()
	_toast_panel.name = "BottomToast"
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.visible = false
	_toast_panel.add_theme_stylebox_override("panel", _make_box(Color(0.06, 0.11, 0.08, 0.96), COL_EMERALD, 1, 2, 16.0, 10.0))
	center.add_child(_toast_panel)

	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	_toast_panel.add_child(row)

	_toast_icon = ResourceGlyphView.new()
	_toast_icon.icon_name = "check"
	_toast_icon.icon_color = COL_EMERALD
	_toast_icon.custom_minimum_size = Vector2(16.0, 16.0)
	_toast_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_toast_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_toast_icon)

	_lbl_toast = Label.new()
	_lbl_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl_toast.add_theme_font_size_override("font_size", 12)
	_lbl_toast.add_theme_color_override("font_color", COL_TEXT)
	row.add_child(_lbl_toast)


# ==============================================================================
# PACK LIST & CARD RENDERING
# ==============================================================================

func _rebuild_pack_list() -> void:
	if not is_instance_valid(_pack_list_vbox):
		return

	_touch_target_btn = null
	_mouse_target_btn = null
	_card_widgets.clear()

	while _pack_list_vbox.get_child_count() > 0:
		var child: Node = _pack_list_vbox.get_child(0)
		_pack_list_vbox.remove_child(child)
		child.queue_free()

	var all_packs: Array[Dictionary] = _fetch_all_packs()
	var filtered: Array[Dictionary] = []
	for pack in all_packs:
		var cat: String = str(pack.get("category", "")).strip_edges().to_lower()
		if _category_filter == "all" or cat == _category_filter:
			filtered.append(pack)

	if filtered.is_empty():
		var empty_panel: PanelContainer = PanelContainer.new()
		empty_panel.name = "EmptyStatePanel"
		empty_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		empty_panel.mouse_filter = Control.MOUSE_FILTER_PASS
		empty_panel.add_theme_stylebox_override("panel", _make_box(Color(0.06, 0.08, 0.07, 0.72), COL_BORDER, 1, 2, 20.0, 28.0))
		_pack_list_vbox.add_child(empty_panel)

		var lbl_empty: Label = Label.new()
		lbl_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl_empty.text = "Không có gói tài nguyên nào trong mục này."
		lbl_empty.add_theme_font_size_override("font_size", 14)
		lbl_empty.add_theme_color_override("font_color", COL_TEXT_DIM)
		empty_panel.add_child(lbl_empty)
		return

	for pack in filtered:
		var pid: String = str(pack.get("id", "")).strip_edges()
		if pid.is_empty():
			continue
		var card_info: Dictionary = _create_pack_card(pack)
		var panel: PanelContainer = card_info["panel"] as PanelContainer
		_pack_list_vbox.add_child(panel)
		_card_widgets[pid] = card_info


func _create_pack_card(pack: Dictionary) -> Dictionary:
	var pid: String = str(pack.get("id", "")).strip_edges()
	var title: String = _get_pack_title(pack)
	var desc: String = str(pack.get("description_vi", pack.get("description", ""))).strip_edges()
	var category: String = str(pack.get("category", "")).strip_edges().to_lower()
	var version: String = str(pack.get("version", "1.0.0")).strip_edges()
	var size_bytes: int = maxi(0, int(pack.get("size_bytes", 0)))
	var download_url: String = str(pack.get("download_url", "")).strip_edges()
	var sha256: String = str(pack.get("sha256", "")).strip_edges()
	var coming_soon: bool = bool(pack.get("coming_soon", false))
	var coming_soon_locked: bool = coming_soon and (download_url.is_empty() or sha256.is_empty())
	var status: int = _get_pack_status(pid, pack)
	var is_focused: bool = (not _focused_pack_id.is_empty() and pid == _focused_pack_id)

	var accent_col: Color = _get_status_color(status, coming_soon)
	var card_bg: Color = COL_CARD_FOCUS_BG if is_focused else COL_CARD_BG
	var card_border: Color = COL_GOLD if is_focused else Color(accent_col.r, accent_col.g, accent_col.b, 0.42)

	var panel: PanelContainer = PanelContainer.new()
	panel.name = "PackCard_" + pid
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.add_theme_stylebox_override("panel", _make_card_style(card_bg, card_border, accent_col, is_focused))

	var pad: MarginContainer = MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_PASS
	pad.add_theme_constant_override("margin_left", 14)
	pad.add_theme_constant_override("margin_right", 14)
	pad.add_theme_constant_override("margin_top", 10 if _is_compact else 12)
	pad.add_theme_constant_override("margin_bottom", 10 if _is_compact else 12)
	panel.add_child(pad)

	var root_v: VBoxContainer = VBoxContainer.new()
	root_v.mouse_filter = Control.MOUSE_FILTER_PASS
	root_v.add_theme_constant_override("separation", 8)
	pad.add_child(root_v)

	# --- TOP ROW: Icon Badge + Title/Desc/Meta + Status Pill ---
	var top_row: HBoxContainer = HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_PASS
	top_row.add_theme_constant_override("separation", 12)
	root_v.add_child(top_row)

	var badge_panel: PanelContainer = PanelContainer.new()
	badge_panel.custom_minimum_size = Vector2(46.0, 46.0)
	badge_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_panel.add_theme_stylebox_override("panel", _make_box(COL_BADGE_BG, Color(accent_col.r, accent_col.g, accent_col.b, 0.55), 1, 2, 6.0, 6.0))
	top_row.add_child(badge_panel)

	var cat_glyph: ResourceGlyphView = ResourceGlyphView.new()
	cat_glyph.icon_name = _get_category_icon(category)
	cat_glyph.icon_color = accent_col
	cat_glyph.icon_line_width = 1.9
	cat_glyph.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cat_glyph.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cat_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_panel.add_child(cat_glyph)

	var info_v: VBoxContainer = VBoxContainer.new()
	info_v.custom_minimum_size = Vector2(180.0, 0.0)
	info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_v.mouse_filter = Control.MOUSE_FILTER_PASS
	info_v.add_theme_constant_override("separation", 2)
	top_row.add_child(info_v)

	var lbl_title: Label = Label.new()
	lbl_title.text = title
	lbl_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_title.add_theme_font_size_override("font_size", 15 if _is_compact else 16)
	lbl_title.add_theme_color_override("font_color", COL_TEXT)
	info_v.add_child(lbl_title)

	if not desc.is_empty():
		var lbl_desc: Label = Label.new()
		lbl_desc.text = desc
		lbl_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl_desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl_desc.add_theme_font_size_override("font_size", 12)
		lbl_desc.add_theme_color_override("font_color", COL_TEXT_DIM)
		info_v.add_child(lbl_desc)

	var meta_text: String = "Phiên bản %s  |  %s" % [version, _format_bytes(size_bytes)]
	if status == STATUS_INCOMPATIBLE_ENGINE:
		var eng_v: String = str(pack.get("engine_version", "")).strip_edges()
		if not eng_v.is_empty():
			meta_text += "  |  Engine gói: %s" % eng_v
	var lbl_meta: Label = Label.new()
	lbl_meta.text = meta_text
	lbl_meta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_meta.add_theme_font_size_override("font_size", 11)
	lbl_meta.add_theme_color_override("font_color", Color(0.80, 0.82, 0.76, 0.78))
	info_v.add_child(lbl_meta)

	# Right-aligned status pill
	var status_panel: PanelContainer = PanelContainer.new()
	status_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	status_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_panel.add_theme_stylebox_override("panel", _make_box(Color(accent_col.r, accent_col.g, accent_col.b, 0.16), accent_col, 1, 2, 10.0, 5.0))
	top_row.add_child(status_panel)

	var status_row: HBoxContainer = HBoxContainer.new()
	status_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_row.add_theme_constant_override("separation", 5)
	status_panel.add_child(status_row)

	var pill_icon_name: String = _get_status_pill_icon(status)
	if not pill_icon_name.is_empty():
		var s_glyph: ResourceGlyphView = ResourceGlyphView.new()
		s_glyph.icon_name = pill_icon_name
		s_glyph.icon_color = accent_col
		s_glyph.icon_line_width = 2.0
		s_glyph.custom_minimum_size = Vector2(13.0, 13.0)
		s_glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		s_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		status_row.add_child(s_glyph)

	var prog: Dictionary = _get_pack_progress(pid, pack)
	var verify_ratio: float = _get_pack_verify_ratio(pid, pack)
	var lbl_status: Label = Label.new()
	lbl_status.text = _format_status_pill_text(status, coming_soon, prog, verify_ratio)
	lbl_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_status.add_theme_font_size_override("font_size", 11)
	lbl_status.add_theme_color_override("font_color", accent_col)
	status_row.add_child(lbl_status)

	# --- PROGRESS SECTION (DOWNLOADING / PAUSED / VERIFYING_HASH) ---
	var show_progress: bool = (status == STATUS_DOWNLOADING or status == STATUS_PAUSED or status == STATUS_VERIFYING_HASH)
	var progress_box: VBoxContainer = VBoxContainer.new()
	progress_box.visible = show_progress
	progress_box.mouse_filter = Control.MOUSE_FILTER_PASS
	progress_box.add_theme_constant_override("separation", 4)
	root_v.add_child(progress_box)

	var progress_bar: ProgressBar = ProgressBar.new()
	progress_bar.min_value = 0.0
	progress_bar.max_value = 100.0
	progress_bar.show_percentage = false
	progress_bar.custom_minimum_size = Vector2(0.0, 11.0)
	progress_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress_bar.add_theme_stylebox_override("background", _make_box(Color(0.03, 0.05, 0.04, 0.96), Color(0.45, 0.52, 0.45, 0.35), 1, 1, 0.0, 0.0))
	var fill_col: Color = COL_SKY if status == STATUS_VERIFYING_HASH else (COL_GOLD if status == STATUS_PAUSED else COL_AMBER)
	progress_bar.add_theme_stylebox_override("fill", _make_box(fill_col, fill_col, 0, 1, 0.0, 0.0))
	progress_box.add_child(progress_bar)

	var lbl_progress: Label = Label.new()
	lbl_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_progress.add_theme_font_size_override("font_size", 11)
	lbl_progress.add_theme_color_override("font_color", COL_TEXT_DIM)
	progress_box.add_child(lbl_progress)

	if show_progress:
		_apply_progress_widgets(status, progress_bar, lbl_progress, prog, verify_ratio)

	# --- INLINE ERROR BANNER (FAILED) ---
	var err_msg: String = _get_pack_error(pid, pack)
	var error_box: PanelContainer = PanelContainer.new()
	error_box.visible = (status == STATUS_FAILED and not err_msg.is_empty())
	error_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	error_box.add_theme_stylebox_override("panel", _make_box(Color(0.24, 0.07, 0.07, 0.72), Color(COL_CRIMSON.r, COL_CRIMSON.g, COL_CRIMSON.b, 0.72), 1, 2, 10.0, 6.0))
	root_v.add_child(error_box)

	var err_row: HBoxContainer = HBoxContainer.new()
	err_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	err_row.add_theme_constant_override("separation", 8)
	error_box.add_child(err_row)

	var err_glyph: ResourceGlyphView = ResourceGlyphView.new()
	err_glyph.icon_name = "warning"
	err_glyph.icon_color = COL_CRIMSON
	err_glyph.custom_minimum_size = Vector2(15.0, 15.0)
	err_glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	err_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	err_row.add_child(err_glyph)

	var lbl_error: Label = Label.new()
	lbl_error.text = err_msg
	lbl_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_error.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_error.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_error.add_theme_font_size_override("font_size", 12)
	lbl_error.add_theme_color_override("font_color", Color(0.98, 0.76, 0.74, 1.0))
	err_row.add_child(lbl_error)

	# --- ACTION BUTTONS ROW (40px+ touch targets, zero overlap) ---
	var action_row: HBoxContainer = HBoxContainer.new()
	action_row.alignment = BoxContainer.ALIGNMENT_END
	action_row.mouse_filter = Control.MOUSE_FILTER_PASS
	action_row.add_theme_constant_override("separation", 10)
	root_v.add_child(action_row)

	var buttons: Array[Button] = []
	match status:
		STATUS_NOT_INSTALLED:
			if coming_soon_locked:
				var btn_soon: Button = _create_text_button("SẮP RA MẮT", Vector2(142.0, 40.0), "disabled")
				btn_soon.name = "BtnComingSoon_" + pid
				btn_soon.disabled = true
				action_row.add_child(btn_soon)
			else:
				var btn_dl: Button = _create_icon_button("download", "TẢI XUỐNG", Vector2(146.0, 40.0), "primary")
				btn_dl.name = "BtnDownload_" + pid
				btn_dl.pressed.connect(_on_pack_download_pressed.bind(pid))
				action_row.add_child(btn_dl)
				buttons.append(btn_dl)

		STATUS_QUEUED, STATUS_CHECKING_SPACE:
			var btn_cancel_q: Button = _create_text_button("HỦY", Vector2(102.0, 40.0), "secondary")
			btn_cancel_q.name = "BtnCancel_" + pid
			btn_cancel_q.pressed.connect(_on_pack_cancel_pressed.bind(pid))
			action_row.add_child(btn_cancel_q)
			buttons.append(btn_cancel_q)

		STATUS_DOWNLOADING:
			var btn_pause: Button = _create_icon_button("pause", "TẠM DỪNG", Vector2(134.0, 40.0), "secondary")
			btn_pause.name = "BtnPause_" + pid
			btn_pause.pressed.connect(_on_pack_pause_pressed.bind(pid))
			action_row.add_child(btn_pause)
			buttons.append(btn_pause)

			var btn_cancel_d: Button = _create_text_button("HỦY", Vector2(96.0, 40.0), "secondary")
			btn_cancel_d.name = "BtnCancel_" + pid
			btn_cancel_d.pressed.connect(_on_pack_cancel_pressed.bind(pid))
			action_row.add_child(btn_cancel_d)
			buttons.append(btn_cancel_d)

		STATUS_PAUSED:
			var btn_resume: Button = _create_icon_button("play", "TIẾP TỤC", Vector2(132.0, 40.0), "primary")
			btn_resume.name = "BtnResume_" + pid
			btn_resume.pressed.connect(_on_pack_resume_pressed.bind(pid))
			action_row.add_child(btn_resume)
			buttons.append(btn_resume)

			var btn_cancel_p: Button = _create_text_button("HỦY", Vector2(96.0, 40.0), "secondary")
			btn_cancel_p.name = "BtnCancel_" + pid
			btn_cancel_p.pressed.connect(_on_pack_cancel_pressed.bind(pid))
			action_row.add_child(btn_cancel_p)
			buttons.append(btn_cancel_p)

		STATUS_VERIFYING_HASH:
			var verify_tag: PanelContainer = PanelContainer.new()
			verify_tag.custom_minimum_size = Vector2(176.0, 40.0)
			verify_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
			verify_tag.add_theme_stylebox_override("panel", _make_box(Color(0.08, 0.15, 0.20, 0.85), Color(COL_SKY.r, COL_SKY.g, COL_SKY.b, 0.65), 1, 2, 12.0, 6.0))
			action_row.add_child(verify_tag)

			var lbl_ver: Label = Label.new()
			lbl_ver.text = "ĐANG XÁC THỰC..."
			lbl_ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lbl_ver.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			lbl_ver.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lbl_ver.add_theme_font_size_override("font_size", 12)
			lbl_ver.add_theme_color_override("font_color", COL_SKY)
			verify_tag.add_child(lbl_ver)

		STATUS_INSTALLED:
			if pid == "pack_hd_textures":
				var hd_on: bool = _get_pack_toggle_enabled("enable_hd_textures")
				var hd_lbl: String = "BẬT HD: BẬT" if hd_on else "BẬT HD: TẮT"
				var btn_hd: Button = _create_toggle_button(hd_lbl, hd_on, Vector2(142.0, 40.0))
				btn_hd.name = "BtnToggle_" + pid
				btn_hd.pressed.connect(_on_pack_toggle_pressed.bind(pid, "enable_hd_textures"))
				action_row.add_child(btn_hd)
				buttons.append(btn_hd)
			elif pid == "pack_audio_hq":
				var hq_on: bool = _get_pack_toggle_enabled("enable_hq_audio")
				var hq_lbl: String = "BẬT HQ: BẬT" if hq_on else "BẬT HQ: TẮT"
				var btn_hq: Button = _create_toggle_button(hq_lbl, hq_on, Vector2(142.0, 40.0))
				btn_hq.name = "BtnToggle_" + pid
				btn_hq.pressed.connect(_on_pack_toggle_pressed.bind(pid, "enable_hq_audio"))
				action_row.add_child(btn_hq)
				buttons.append(btn_hq)

			var btn_del: Button = _create_icon_button("trash", "XÓA GÓI", Vector2(124.0, 40.0), "danger")
			btn_del.name = "BtnDelete_" + pid
			btn_del.pressed.connect(_on_pack_delete_requested.bind(pid, title, size_bytes))
			action_row.add_child(btn_del)
			buttons.append(btn_del)

		STATUS_UPDATE_AVAILABLE, STATUS_INCOMPATIBLE_ENGINE:
			var btn_upd: Button = _create_icon_button("download", "CẬP NHẬT", Vector2(134.0, 40.0), "primary")
			btn_upd.name = "BtnUpdate_" + pid
			btn_upd.pressed.connect(_on_pack_download_pressed.bind(pid))
			action_row.add_child(btn_upd)
			buttons.append(btn_upd)

			var btn_del_u: Button = _create_icon_button("trash", "XÓA GÓI", Vector2(124.0, 40.0), "danger")
			btn_del_u.name = "BtnDelete_" + pid
			btn_del_u.pressed.connect(_on_pack_delete_requested.bind(pid, title, size_bytes))
			action_row.add_child(btn_del_u)
			buttons.append(btn_del_u)

		STATUS_FAILED:
			var btn_retry: Button = _create_icon_button("reload", "THỬ LẠI", Vector2(124.0, 40.0), "primary")
			btn_retry.name = "BtnRetry_" + pid
			btn_retry.pressed.connect(_on_pack_retry_pressed.bind(pid))
			action_row.add_child(btn_retry)
			buttons.append(btn_retry)

			var btn_cancel_f: Button = _create_text_button("HỦY", Vector2(96.0, 40.0), "secondary")
			btn_cancel_f.name = "BtnCancel_" + pid
			btn_cancel_f.pressed.connect(_on_pack_cancel_pressed.bind(pid))
			action_row.add_child(btn_cancel_f)
			buttons.append(btn_cancel_f)

	return {
		"panel": panel,
		"status": status,
		"coming_soon": coming_soon,
		"size_bytes": size_bytes,
		"lbl_status": lbl_status,
		"progress_box": progress_box,
		"progress_bar": progress_bar,
		"lbl_progress": lbl_progress,
		"error_box": error_box,
		"lbl_error": lbl_error,
		"buttons": buttons,
	}


func _update_card_progress_only(pack_id: String) -> void:
	if not _card_widgets.has(pack_id):
		return
	var w_v: Variant = _card_widgets[pack_id]
	if not (w_v is Dictionary):
		return
	var w: Dictionary = w_v as Dictionary
	var status: int = int(w.get("status", STATUS_NOT_INSTALLED))
	if status != STATUS_DOWNLOADING and status != STATUS_PAUSED:
		_rebuild_pack_list()
		return
	var prog_v: Variant = _progress_cache.get(pack_id, {})
	if not (prog_v is Dictionary):
		return
	var prog: Dictionary = prog_v as Dictionary
	var bar: ProgressBar = w.get("progress_bar", null) as ProgressBar
	var lbl_p: Label = w.get("lbl_progress", null) as Label
	var lbl_s: Label = w.get("lbl_status", null) as Label
	var pbox: Control = w.get("progress_box", null) as Control
	var coming_soon: bool = bool(w.get("coming_soon", false))
	if is_instance_valid(pbox):
		pbox.visible = true
	if is_instance_valid(bar) and is_instance_valid(lbl_p):
		_apply_progress_widgets(status, bar, lbl_p, prog, 0.0)
	if is_instance_valid(lbl_s):
		lbl_s.text = _format_status_pill_text(status, coming_soon, prog, 0.0)


func _update_card_verify_only(pack_id: String, ratio: float) -> void:
	if not _card_widgets.has(pack_id):
		return
	var w_v: Variant = _card_widgets[pack_id]
	if not (w_v is Dictionary):
		return
	var w: Dictionary = w_v as Dictionary
	var status: int = int(w.get("status", STATUS_NOT_INSTALLED))
	if status != STATUS_VERIFYING_HASH:
		_rebuild_pack_list()
		return
	var bar: ProgressBar = w.get("progress_bar", null) as ProgressBar
	var lbl_p: Label = w.get("lbl_progress", null) as Label
	var lbl_s: Label = w.get("lbl_status", null) as Label
	var pbox: Control = w.get("progress_box", null) as Control
	var coming_soon: bool = bool(w.get("coming_soon", false))
	if is_instance_valid(pbox):
		pbox.visible = true
	if is_instance_valid(bar) and is_instance_valid(lbl_p):
		_apply_progress_widgets(status, bar, lbl_p, {}, ratio)
	if is_instance_valid(lbl_s):
		lbl_s.text = _format_status_pill_text(status, coming_soon, {}, ratio)


func _apply_progress_widgets(
	status: int,
	bar: ProgressBar,
	lbl: Label,
	prog: Dictionary,
	verify_ratio: float
) -> void:
	if status == STATUS_VERIFYING_HASH:
		var clamped: float = clampf(verify_ratio, 0.0, 1.0)
		var pct: int = clampi(int(round(clamped * 100.0)), 0, 100)
		bar.value = clamped * 100.0
		lbl.text = "Đang xác thực SHA-256... %d%%" % pct
		return

	var done: int = maxi(0, int(prog.get("done", 0)))
	var total: int = maxi(0, int(prog.get("total", 0)))
	var speed: float = maxf(0.0, float(prog.get("speed", 0.0)))
	var pct_f: float = (clampf(float(done) / float(total), 0.0, 1.0) * 100.0) if total > 0 else 0.0
	bar.value = pct_f

	var done_mb: float = float(done) / BYTES_PER_MB
	var total_mb: float = float(total) / BYTES_PER_MB
	if status == STATUS_PAUSED:
		lbl.text = "%.1f / %.1f MB  |  Tạm dừng" % [done_mb, total_mb]
	else:
		var speed_mb: float = speed / BYTES_PER_MB
		lbl.text = "%.1f / %.1f MB  |  %.1f MB/s" % [done_mb, total_mb, speed_mb]


func _scroll_to_focused_pack() -> void:
	if _focused_pack_id.is_empty() or not is_instance_valid(_scroll_container):
		return
	if not _card_widgets.has(_focused_pack_id):
		return
	var w_v: Variant = _card_widgets[_focused_pack_id]
	if not (w_v is Dictionary):
		return
	var panel: Control = (w_v as Dictionary).get("panel", null) as Control
	if is_instance_valid(panel):
		_scroll_container.scroll_vertical = maxi(0, int(panel.position.y) - 6)


func _update_header_telemetry() -> void:
	var free_bytes: int = _get_free_storage_bytes()
	var free_str: String = _format_storage_free(free_bytes)
	var used_bytes: int = _get_total_installed_bytes()
	var used_str: String = _format_bytes(used_bytes)

	if is_instance_valid(_lbl_storage_free):
		_lbl_storage_free.text = "Bộ nhớ trống: %s  |  Trạng thái:" % free_str
	if is_instance_valid(_wifi_off_glyph):
		_wifi_off_glyph.visible = _is_offline
	if is_instance_valid(_online_dot_glyph):
		_online_dot_glyph.visible = not _is_offline
	if is_instance_valid(_lbl_net_status):
		if _is_offline:
			_lbl_net_status.text = "NGOẠI TUYẾN (OFFLINE)"
			_lbl_net_status.add_theme_color_override("font_color", COL_AMBER)
		else:
			_lbl_net_status.text = "TRỰC TUYẾN"
			_lbl_net_status.add_theme_color_override("font_color", COL_EMERALD)
	if is_instance_valid(_lbl_used_pill):
		_lbl_used_pill.text = "ĐÃ DÙNG: %s" % used_str


func _update_tab_styles() -> void:
	for cat_v in _tab_buttons.keys():
		var cat_id: String = str(cat_v)
		var btn: Button = _tab_buttons[cat_v] as Button
		if not is_instance_valid(btn):
			continue
		var active: bool = (cat_id == _category_filter)
		_apply_button_variant_style(btn, "tab_on" if active else "tab_off")


func _show_toast(message: String, is_error: bool = false) -> void:
	if message.strip_edges().is_empty() or not is_instance_valid(_toast_panel) or not is_instance_valid(_lbl_toast):
		return
	var now_ms: int = Time.get_ticks_msec()
	if message == _last_toast_text and (now_ms - _last_toast_ms) < 500:
		return
	_last_toast_text = message
	_last_toast_ms = now_ms

	var accent: Color = COL_CRIMSON if is_error else COL_EMERALD
	var bg: Color = Color(0.22, 0.06, 0.06, 0.96) if is_error else Color(0.06, 0.11, 0.08, 0.96)
	_toast_panel.add_theme_stylebox_override("panel", _make_box(bg, accent, 1, 2, 16.0, 10.0))
	if is_instance_valid(_toast_icon):
		_toast_icon.icon_name = "warning" if is_error else "check"
		_toast_icon.icon_color = accent
		_toast_icon.queue_redraw()
	_lbl_toast.text = message
	_toast_panel.modulate.a = 1.0
	_toast_panel.visible = true
	_toast_timer = TOAST_DURATION_SEC
	set_process(true)


# ==============================================================================
# SAFE AREA & RESPONSIVE METRICS
# ==============================================================================

func _apply_safe_margins() -> void:
	if not is_instance_valid(_margin_root):
		return
	var vp: Vector2 = size
	if (vp.x < 64.0 or vp.y < 64.0) and is_inside_tree():
		vp = get_viewport_rect().size
	if vp.x < 64.0 or vp.y < 64.0:
		vp = Vector2(1280.0, 720.0)

	var left_m: float = MIN_SAFE_PAD_X
	var right_m: float = MIN_SAFE_PAD_X
	var top_m: float = MIN_SAFE_PAD_Y
	var bot_m: float = MIN_SAFE_PAD_Y

	var is_mobile_root: bool = OS.has_feature("mobile") and is_inside_tree() and get_tree() != null and get_viewport() == get_tree().root
	if is_mobile_root:
		var win_sz: Vector2i = DisplayServer.window_get_size()
		var safe_r: Rect2i = DisplayServer.get_display_safe_area()
		if win_sz.x > 0 and win_sz.y > 0 and safe_r.size.x > 0 and safe_r.size.y > 0:
			var win_p: Vector2i = DisplayServer.window_get_position()
			var sx: float = vp.x / float(win_sz.x)
			var sy: float = vp.y / float(win_sz.y)
			var l_px: float = float(maxi(0, safe_r.position.x - win_p.x)) * sx
			var r_px: float = float(maxi(0, (win_p.x + win_sz.x) - (safe_r.position.x + safe_r.size.x))) * sx
			var t_px: float = float(maxi(0, safe_r.position.y - win_p.y)) * sy
			var b_px: float = float(maxi(0, (win_p.y + win_sz.y) - (safe_r.position.y + safe_r.size.y))) * sy
			left_m = clampf(maxf(MIN_SAFE_PAD_X, l_px + 12.0), MIN_SAFE_PAD_X, vp.x * 0.14)
			right_m = clampf(maxf(MIN_SAFE_PAD_X, r_px + 12.0), MIN_SAFE_PAD_X, vp.x * 0.14)
			top_m = clampf(maxf(MIN_SAFE_PAD_Y, t_px + 8.0), MIN_SAFE_PAD_Y, vp.y * 0.12)
			bot_m = clampf(maxf(MIN_SAFE_PAD_Y, b_px + 8.0), MIN_SAFE_PAD_Y, vp.y * 0.14)

	_safe_left = left_m
	_safe_right = right_m
	_safe_top = top_m
	_safe_bottom = bot_m
	_is_compact = (vp.y < 600.0 or vp.x < 1000.0)

	_margin_root.add_theme_constant_override("margin_left", int(round(left_m)))
	_margin_root.add_theme_constant_override("margin_right", int(round(right_m)))
	_margin_root.add_theme_constant_override("margin_top", int(round(top_m)))
	_margin_root.add_theme_constant_override("margin_bottom", int(round(bot_m)))

	if is_instance_valid(_lbl_title):
		_lbl_title.add_theme_font_size_override("font_size", 17 if _is_compact else 20)
	if is_instance_valid(_header_pad):
		_header_pad.add_theme_constant_override("margin_top", 8 if _is_compact else 11)
		_header_pad.add_theme_constant_override("margin_bottom", 8 if _is_compact else 11)
	if is_instance_valid(_tabs_pad):
		_tabs_pad.add_theme_constant_override("margin_top", 6 if _is_compact else 8)
		_tabs_pad.add_theme_constant_override("margin_bottom", 6 if _is_compact else 8)
	if is_instance_valid(_toast_anchor):
		_toast_anchor.add_theme_constant_override("margin_bottom", int(round(bot_m + 14.0)))
	if is_instance_valid(_delete_card):
		var max_w: float = maxf(320.0, minf(480.0, vp.x - left_m - right_m - 24.0))
		_delete_card.custom_minimum_size.x = max_w
		if is_instance_valid(_lbl_delete_body):
			_lbl_delete_body.custom_minimum_size.x = maxf(240.0, max_w - 48.0)
	if is_instance_valid(_prompt_card):
		var max_pw: float = maxf(320.0, minf(520.0, vp.x - left_m - right_m - 24.0))
		_prompt_card.custom_minimum_size.x = max_pw
		if is_instance_valid(_lbl_prompt_body):
			_lbl_prompt_body.custom_minimum_size.x = maxf(240.0, max_pw - 48.0)


# ==============================================================================
# BUTTON CALLBACKS (DEBOUNCED 160MS)
# ==============================================================================

func _on_back_pressed() -> void:
	if not _allow_action("back"):
		return
	_play_ui_click()
	close_manager()


func _on_refresh_pressed() -> void:
	if not _allow_action("refresh"):
		return
	_play_ui_click()
	var dlc: Node = _dlc()
	if dlc != null and dlc.has_method("refresh_manifest"):
		dlc.call("refresh_manifest")
	else:
		refresh_ui()


func _on_tab_pressed(cat_id: String) -> void:
	if not _allow_action("tab:" + cat_id):
		return
	_play_ui_click()
	set_category_filter(cat_id)


func _on_pack_download_pressed(pack_id: String) -> void:
	if not _allow_action("dl:" + pack_id):
		return
	_play_ui_click()
	_error_cache.erase(pack_id)
	var dlc: Node = _dlc()
	if dlc != null and dlc.has_method("request_download"):
		dlc.call("request_download", pack_id)
	refresh_ui()


func _on_pack_pause_pressed(pack_id: String) -> void:
	if not _allow_action("pause:" + pack_id):
		return
	_play_ui_click()
	var dlc: Node = _dlc()
	if dlc != null and dlc.has_method("pause_download"):
		dlc.call("pause_download", pack_id)
	refresh_ui()


func _on_pack_resume_pressed(pack_id: String) -> void:
	if not _allow_action("resume:" + pack_id):
		return
	_play_ui_click()
	_error_cache.erase(pack_id)
	var dlc: Node = _dlc()
	if dlc != null and dlc.has_method("resume_download"):
		dlc.call("resume_download", pack_id)
	elif dlc != null and dlc.has_method("request_download"):
		dlc.call("request_download", pack_id)
	refresh_ui()


func _on_pack_retry_pressed(pack_id: String) -> void:
	if not _allow_action("retry:" + pack_id):
		return
	_play_ui_click()
	_error_cache.erase(pack_id)
	var dlc: Node = _dlc()
	if dlc != null and dlc.has_method("retry_download"):
		dlc.call("retry_download", pack_id)
	elif dlc != null and dlc.has_method("request_download"):
		dlc.call("request_download", pack_id)
	refresh_ui()


func _on_pack_cancel_pressed(pack_id: String) -> void:
	if not _allow_action("cancel:" + pack_id):
		return
	_play_ui_click()
	_progress_cache.erase(pack_id)
	_verify_cache.erase(pack_id)
	_error_cache.erase(pack_id)
	var dlc: Node = _dlc()
	if dlc != null and dlc.has_method("cancel_download"):
		dlc.call("cancel_download", pack_id)
	refresh_ui()


func _on_pack_toggle_pressed(pack_id: String, prop_name: String) -> void:
	if not _allow_action("toggle:" + pack_id):
		return
	var next_val: bool = not _get_pack_toggle_enabled(prop_name)
	_local_toggle_fallback[prop_name] = next_val
	var cs: Node = _state()
	if cs != null:
		if prop_name in cs:
			cs.set(prop_name, next_val)
		if cs.has_method("save_progress"):
			cs.call("save_progress")
	if prop_name == "enable_hq_audio":
		var eb: Node = _eb()
		if eb != null and eb.has_signal("dlc_audio_hq_toggled"):
			eb.emit_signal("dlc_audio_hq_toggled", next_val)
		var au: Node = _audio()
		if au != null and au.has_method("reload_audio_streams"):
			au.call("reload_audio_streams")
		if next_val:
			_show_toast("Đã bật gói Âm thanh HQ 44.1 kHz & Lồng tiếng Việt!", false)
		else:
			_show_toast("Đã chuyển về âm thanh cơ bản (Base).", false)
	_play_ui_click()
	refresh_ui()


func _on_pack_delete_requested(pack_id: String, title: String, size_bytes: int) -> void:
	if not _allow_action("del_ask:" + pack_id):
		return
	_play_ui_click()
	_pending_delete_pack_id = pack_id
	_pending_delete_bytes = size_bytes
	if is_instance_valid(_lbl_delete_body):
		_lbl_delete_body.text = "Xóa '%s' sẽ giải phóng %s trên thiết bị. Bạn có thể tải lại miễn phí bất cứ lúc nào." % [
			title,
			_format_bytes(size_bytes),
		]
	if is_instance_valid(_delete_overlay):
		_delete_overlay.visible = true


func _on_delete_confirm_pressed() -> void:
	if not _allow_action("del_confirm"):
		return
	_play_ui_click()
	var pid: String = _pending_delete_pack_id
	var expected_bytes: int = _pending_delete_bytes
	_pending_delete_pack_id = ""
	_pending_delete_bytes = 0
	if is_instance_valid(_delete_overlay):
		_delete_overlay.visible = false

	if pid.is_empty():
		return

	var dlc: Node = _dlc()
	if dlc != null and dlc.has_method("delete_pack"):
		_suppress_delete_signal_toast_pack = pid
		var res_v: Variant = dlc.call("delete_pack", pid)
		_suppress_delete_signal_toast_pack = ""
		var deleted_ok: bool = false
		var freed_bytes: int = expected_bytes
		var needs_restart: bool = false
		if res_v is Dictionary:
			var rd: Dictionary = res_v as Dictionary
			deleted_ok = bool(rd.get("ok", rd.get("deleted", true)))
			freed_bytes = maxi(0, int(rd.get("freed_bytes", expected_bytes)))
			needs_restart = bool(rd.get("needs_restart", false))
		elif res_v is bool:
			deleted_ok = bool(res_v)
			if deleted_ok and dlc.has_method("was_pack_mounted_this_session"):
				needs_restart = bool(dlc.call("was_pack_mounted_this_session", pid))
			elif deleted_ok and dlc.has_method("is_restart_recommended"):
				needs_restart = bool(dlc.call("is_restart_recommended"))

		if deleted_ok:
			_progress_cache.erase(pid)
			_verify_cache.erase(pid)
			_error_cache.erase(pid)
			if needs_restart:
				_show_toast("Đã xóa gói (giải phóng %s). Khởi động lại game để dọn sạch hoàn toàn bộ nhớ đệm." % _format_bytes(freed_bytes), false)
			else:
				_show_toast("Đã xóa gói thành công (giải phóng %s)." % _format_bytes(freed_bytes), false)
		else:
			_show_toast("Không thể xóa gói tài nguyên. Vui lòng thử lại.", true)

	refresh_ui()


func _on_delete_cancel_pressed() -> void:
	if not _allow_action("del_cancel"):
		return
	_play_ui_click()
	_pending_delete_pack_id = ""
	_pending_delete_bytes = 0
	if is_instance_valid(_delete_overlay):
		_delete_overlay.visible = false


func _on_prompt_download_now_pressed() -> void:
	if not _allow_action("prompt_dl"):
		return
	_play_ui_click()
	var packs_to_dl: Array[Dictionary] = _pending_missing_packs.duplicate(true)
	_pending_missing_packs.clear()

	if is_instance_valid(_prompt_overlay):
		_prompt_overlay.visible = false

	var first_id: String = ""
	if not packs_to_dl.is_empty():
		first_id = str(packs_to_dl[0].get("id", "")).strip_edges()

	_focused_pack_id = first_id
	_category_filter = "all"
	visible = true
	if is_instance_valid(_manager_shell):
		_manager_shell.visible = true

	var dlc: Node = _dlc()
	for p in packs_to_dl:
		var pid: String = str(p.get("id", "")).strip_edges()
		if pid.is_empty():
			continue
		if dlc != null and dlc.has_method("request_download"):
			var st: int = _get_pack_status(pid, p)
			if st == STATUS_PAUSED and dlc.has_method("resume_download"):
				dlc.call("resume_download", pid)
			elif st != STATUS_INSTALLED and st != STATUS_DOWNLOADING and st != STATUS_QUEUED and st != STATUS_VERIFYING_HASH:
				dlc.call("request_download", pid)

	_apply_safe_margins()
	refresh_ui()
	if not _focused_pack_id.is_empty() and is_inside_tree():
		call_deferred("_scroll_to_focused_pack")


func _on_prompt_later_pressed() -> void:
	if not _allow_action("prompt_later"):
		return
	_play_ui_click()
	_pending_missing_packs.clear()
	if is_instance_valid(_prompt_overlay):
		_prompt_overlay.visible = false
	var manager_open: bool = is_instance_valid(_manager_shell) and _manager_shell.visible
	if not manager_open:
		var was_visible: bool = visible
		visible = false
		if was_visible:
			manager_closed.emit()


# ==============================================================================
# LIVE DLC SIGNALS (CONNECT ONCE, DISCONNECT ALL ON _EXIT_TREE)
# ==============================================================================

func _connect_dlc_signals() -> void:
	var eb: Node = _eb()
	var dlc: Node = _dlc()
	var targets: Array[Node] = []
	if eb != null:
		targets.append(eb)
	if dlc != null and dlc != eb:
		targets.append(dlc)

	for node in targets:
		_connect_signal_once(node, "dlc_manifest_updated", _on_dlc_manifest_updated)
		_connect_signal_once(node, "dlc_pack_status_changed", _on_dlc_pack_status_changed)
		_connect_signal_once(node, "dlc_download_progress", _on_dlc_download_progress)
		_connect_signal_once(node, "dlc_verify_progress", _on_dlc_verify_progress)
		_connect_signal_once(node, "dlc_pack_installed", _on_dlc_pack_installed)
		_connect_signal_once(node, "dlc_pack_deleted", _on_dlc_pack_deleted)
		_connect_signal_once(node, "dlc_pack_error", _on_dlc_pack_error)


func _connect_signal_once(node: Node, sig_name: String, cb: Callable) -> void:
	if node == null or not is_instance_valid(node) or not node.has_signal(sig_name):
		return
	if node.is_connected(sig_name, cb):
		return
	node.connect(sig_name, cb)
	_connected_signal_entries.append({
		"node": node,
		"signal": sig_name,
		"callable": cb,
	})


func _disconnect_dlc_signals() -> void:
	for entry in _connected_signal_entries:
		var node: Node = entry.get("node", null) as Node
		var sig_name: String = str(entry.get("signal", ""))
		var cb_v: Variant = entry.get("callable", null)
		if is_instance_valid(node) and not sig_name.is_empty() and cb_v is Callable:
			var cb: Callable = cb_v as Callable
			if node.is_connected(sig_name, cb):
				node.disconnect(sig_name, cb)
	_connected_signal_entries.clear()


func _on_dlc_manifest_updated(online_ok: bool) -> void:
	_has_manifest_status_event = true
	_is_offline = not online_ok
	if visible and is_instance_valid(_manager_shell) and _manager_shell.visible:
		_update_header_telemetry()
		_rebuild_pack_list()


func _on_dlc_pack_status_changed(pack_id: String, status: int) -> void:
	if status == STATUS_INSTALLED or status == STATUS_NOT_INSTALLED:
		_progress_cache.erase(pack_id)
		_verify_cache.erase(pack_id)
		if status == STATUS_INSTALLED:
			_error_cache.erase(pack_id)
	if visible and is_instance_valid(_manager_shell) and _manager_shell.visible:
		_update_header_telemetry()
		_rebuild_pack_list()


func _on_dlc_download_progress(pack_id: String, bytes_done: int, bytes_total: int, speed_bps: float) -> void:
	_progress_cache[pack_id] = {
		"done": maxi(0, bytes_done),
		"total": maxi(0, bytes_total),
		"speed": maxf(0.0, speed_bps),
	}
	if visible and is_instance_valid(_manager_shell) and _manager_shell.visible:
		_update_card_progress_only(pack_id)


func _on_dlc_verify_progress(pack_id: String, ratio: float) -> void:
	var clamped: float = clampf(ratio, 0.0, 1.0)
	_verify_cache[pack_id] = clamped
	if visible and is_instance_valid(_manager_shell) and _manager_shell.visible:
		_update_card_verify_only(pack_id, clamped)


func _on_dlc_pack_installed(pack_id: String) -> void:
	_progress_cache.erase(pack_id)
	_verify_cache.erase(pack_id)
	_error_cache.erase(pack_id)
	if visible and is_instance_valid(_manager_shell) and _manager_shell.visible:
		if pack_id == "pack_audio_hq":
			_show_toast("Đã kích hoạt ngay gói Âm thanh HQ 44.1 kHz & Lồng tiếng Việt (không cần khởi động lại)!", false)
		_update_header_telemetry()
		_rebuild_pack_list()


func _on_dlc_pack_deleted(pack_id: String, freed_bytes: int) -> void:
	_progress_cache.erase(pack_id)
	_verify_cache.erase(pack_id)
	_error_cache.erase(pack_id)
	if visible and is_instance_valid(_manager_shell) and _manager_shell.visible:
		if pack_id != _suppress_delete_signal_toast_pack:
			_show_toast("Đã xóa gói (giải phóng %s)." % _format_bytes(maxi(0, freed_bytes)), false)
		_update_header_telemetry()
		_rebuild_pack_list()


func _on_dlc_pack_error(pack_id: String, error_code: String, message_vi: String) -> void:
	var msg: String = message_vi.strip_edges()
	if msg.is_empty():
		msg = error_code.strip_edges()
	if msg.is_empty():
		msg = "Tải gói thất bại, vui lòng thử lại."
	_error_cache[pack_id] = msg
	if visible and is_instance_valid(_manager_shell) and _manager_shell.visible:
		_update_header_telemetry()
		_rebuild_pack_list()


# ==============================================================================
# DLC MANAGER & STATE DATA HELPERS (SAFE / PARALLEL-WAVE COMPATIBLE)
# ==============================================================================

func _trigger_download_or_resume_for_pack(pack_id: String) -> void:
	var dlc: Node = _dlc()
	if dlc == null:
		return
	var info: Dictionary = {}
	if dlc.has_method("get_pack_info"):
		var raw: Variant = dlc.call("get_pack_info", pack_id)
		if raw is Dictionary:
			info = raw as Dictionary
	var coming_soon: bool = bool(info.get("coming_soon", false))
	var url: String = str(info.get("download_url", "")).strip_edges()
	var sha: String = str(info.get("sha256", "")).strip_edges()
	var st: int = _get_pack_status(pack_id, info)
	if st == STATUS_NOT_INSTALLED and coming_soon and (url.is_empty() or sha.is_empty()):
		return
	if st == STATUS_PAUSED and dlc.has_method("resume_download"):
		dlc.call("resume_download", pack_id)
	elif (st == STATUS_NOT_INSTALLED or st == STATUS_UPDATE_AVAILABLE or st == STATUS_INCOMPATIBLE_ENGINE or st == STATUS_FAILED) and dlc.has_method("request_download"):
		dlc.call("request_download", pack_id)


func _fetch_all_packs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var dlc: Node = _dlc()
	if dlc != null and dlc.has_method("get_all_packs"):
		var raw_v: Variant = dlc.call("get_all_packs")
		if raw_v is Array:
			for item_v in (raw_v as Array):
				if item_v is Dictionary:
					out.append(item_v as Dictionary)
	return out


func _get_pack_status(pack_id: String, pack: Dictionary) -> int:
	var dlc: Node = _dlc()
	if dlc != null and dlc.has_method("get_pack_status"):
		return int(dlc.call("get_pack_status", pack_id))
	return int(pack.get("status", STATUS_NOT_INSTALLED))


func _get_pack_progress(pack_id: String, pack: Dictionary) -> Dictionary:
	var fallback_total: int = maxi(0, int(pack.get("bytes_total", pack.get("size_bytes", 0))))
	if _progress_cache.has(pack_id) and _progress_cache[pack_id] is Dictionary:
		var cached: Dictionary = _progress_cache[pack_id] as Dictionary
		var t: int = maxi(0, int(cached.get("total", 0)))
		if t <= 0:
			t = fallback_total
		return {
			"done": maxi(0, int(cached.get("done", 0))),
			"total": t,
			"speed": maxf(0.0, float(cached.get("speed", 0.0))),
		}
	var dlc: Node = _dlc()
	if dlc != null and dlc.has_method("get_pack_progress"):
		var raw_v: Variant = dlc.call("get_pack_progress", pack_id)
		if raw_v is Dictionary:
			var rd: Dictionary = raw_v as Dictionary
			var rt: int = maxi(0, int(rd.get("bytes_total", rd.get("total_bytes", rd.get("total", fallback_total)))))
			if rt <= 0:
				rt = fallback_total
			return {
				"done": maxi(0, int(rd.get("bytes_done", rd.get("downloaded_bytes", rd.get("done", 0))))),
				"total": rt,
				"speed": maxf(0.0, float(rd.get("speed_bps", rd.get("speed", 0.0)))),
			}
	return {
		"done": maxi(0, int(pack.get("bytes_done", 0))),
		"total": fallback_total,
		"speed": maxf(0.0, float(pack.get("speed_bps", 0.0))),
	}


func _get_pack_verify_ratio(pack_id: String, pack: Dictionary) -> float:
	if _verify_cache.has(pack_id):
		return clampf(float(_verify_cache[pack_id]), 0.0, 1.0)
	var dlc: Node = _dlc()
	if dlc != null and dlc.has_method("get_pack_progress"):
		var raw_v: Variant = dlc.call("get_pack_progress", pack_id)
		if raw_v is Dictionary:
			var rd: Dictionary = raw_v as Dictionary
			if rd.has("verify_ratio"):
				return clampf(float(rd.get("verify_ratio", 0.0)), 0.0, 1.0)
			if rd.has("ratio"):
				return clampf(float(rd.get("ratio", 0.0)), 0.0, 1.0)
	return clampf(float(pack.get("verify_ratio", 0.0)), 0.0, 1.0)


func _get_pack_error(pack_id: String, pack: Dictionary) -> String:
	if _error_cache.has(pack_id):
		return str(_error_cache[pack_id]).strip_edges()
	var dlc: Node = _dlc()
	if dlc != null and dlc.has_method("get_pack_error"):
		var err_v: Variant = dlc.call("get_pack_error", pack_id)
		if err_v is String:
			return str(err_v).strip_edges()
		if err_v is Dictionary:
			return str((err_v as Dictionary).get("message_vi", (err_v as Dictionary).get("message", ""))).strip_edges()
	return str(pack.get("error_vi", pack.get("last_error", pack.get("error_message", "")))).strip_edges()


func _sync_offline_state_from_dlc() -> void:
	var dlc: Node = _dlc()
	if dlc == null:
		if not _has_manifest_status_event:
			_is_offline = true
		return
	if dlc.has_method("is_offline"):
		_is_offline = bool(dlc.call("is_offline"))
	elif "is_offline_mode" in dlc:
		_is_offline = bool(dlc.get("is_offline_mode"))
	elif dlc.has_method("is_online"):
		_is_offline = not bool(dlc.call("is_online"))


func _get_free_storage_bytes() -> int:
	var dlc: Node = _dlc()
	if dlc != null and dlc.has_method("get_free_storage_bytes"):
		return int(dlc.call("get_free_storage_bytes"))
	var da: DirAccess = DirAccess.open("user://")
	if da != null:
		return int(da.get_space_left())
	return -1


func _get_total_installed_bytes() -> int:
	var dlc: Node = _dlc()
	if dlc != null and dlc.has_method("get_total_installed_bytes"):
		return maxi(0, int(dlc.call("get_total_installed_bytes")))
	var sum: int = 0
	for p in _fetch_all_packs():
		var pid: String = str(p.get("id", ""))
		var st: int = _get_pack_status(pid, p)
		if st == STATUS_INSTALLED or st == STATUS_UPDATE_AVAILABLE or st == STATUS_INCOMPATIBLE_ENGINE:
			sum += maxi(0, int(p.get("size_bytes", 0)))
	return sum


func _get_pack_toggle_enabled(prop_name: String) -> bool:
	var cs: Node = _state()
	if cs != null and prop_name in cs:
		return bool(cs.get(prop_name))
	return bool(_local_toggle_fallback.get(prop_name, true))


func _get_pack_title(pack: Dictionary) -> String:
	var t: String = str(pack.get("title_vi", "")).strip_edges()
	if t.is_empty():
		t = str(pack.get("title", "")).strip_edges()
	if t.is_empty():
		t = str(pack.get("id", "Gói tài nguyên")).strip_edges()
	return t


func _dlc() -> Node:
	if not is_instance_valid(_cached_dlc) and is_inside_tree():
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_dlc = tree.root.get_node_or_null("DLCManager")
	return _cached_dlc if is_instance_valid(_cached_dlc) else null


func _eb() -> Node:
	if not is_instance_valid(_cached_eb) and is_inside_tree():
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_eb = tree.root.get_node_or_null("EventBus")
	return _cached_eb if is_instance_valid(_cached_eb) else null


func _state() -> Node:
	if not is_instance_valid(_cached_state) and is_inside_tree():
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_state = tree.root.get_node_or_null("CampaignState")
	return _cached_state if is_instance_valid(_cached_state) else null


func _audio() -> Node:
	if not is_instance_valid(_cached_audio) and is_inside_tree():
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_audio = tree.root.get_node_or_null("AudioManager")
	return _cached_audio if is_instance_valid(_cached_audio) else null


func _play_ui_click() -> void:
	var au: Node = _audio()
	if au != null and au.has_method("play_ui_click"):
		au.call("play_ui_click")


# ==============================================================================
# FORMATTING & VISUAL HELPERS
# ==============================================================================

func _get_category_icon(category: String) -> String:
	match category:
		"graphics":
			return "star"
		"chapter":
			return "ping"
		"audio":
			return "play"
		_:
			return "storage"


func _get_status_color(status: int, coming_soon: bool) -> Color:
	if status == STATUS_NOT_INSTALLED and coming_soon:
		return Color(0.68, 0.72, 0.66, 0.85)
	match status:
		STATUS_INSTALLED:
			return COL_EMERALD
		STATUS_DOWNLOADING, STATUS_UPDATE_AVAILABLE:
			return COL_AMBER
		STATUS_PAUSED, STATUS_QUEUED:
			return COL_GOLD
		STATUS_CHECKING_SPACE, STATUS_VERIFYING_HASH:
			return COL_SKY
		STATUS_INCOMPATIBLE_ENGINE, STATUS_FAILED:
			return COL_CRIMSON
		_:
			return COL_TEXT_DIM


func _get_status_pill_icon(status: int) -> String:
	match status:
		STATUS_INSTALLED:
			return "check"
		STATUS_UPDATE_AVAILABLE, STATUS_INCOMPATIBLE_ENGINE, STATUS_FAILED:
			return "warning"
		_:
			return ""


func _format_status_pill_text(status: int, coming_soon: bool, prog: Dictionary, verify_ratio: float) -> String:
	if status == STATUS_NOT_INSTALLED and coming_soon:
		return "SẮP RA MẮT"
	var done: int = maxi(0, int(prog.get("done", 0)))
	var total: int = maxi(0, int(prog.get("total", 0)))
	var dl_pct: int = clampi(int(round(float(done) * 100.0 / float(total))), 0, 100) if total > 0 else 0
	var ver_pct: int = clampi(int(round(clampf(verify_ratio, 0.0, 1.0) * 100.0)), 0, 100)
	match status:
		STATUS_NOT_INSTALLED:
			return "CHƯA TẢI"
		STATUS_QUEUED:
			return "ĐANG CHỜ"
		STATUS_CHECKING_SPACE:
			return "KIỂM TRA BỘ NHỚ"
		STATUS_DOWNLOADING:
			return "ĐANG TẢI %d%%" % dl_pct
		STATUS_PAUSED:
			return "TẠM DỪNG %d%%" % dl_pct
		STATUS_VERIFYING_HASH:
			return "KIỂM TRA SHA-256 %d%%" % ver_pct
		STATUS_INSTALLED:
			return "ĐÃ CÀI"
		STATUS_UPDATE_AVAILABLE:
			return "CÓ BẢN MỚI"
		STATUS_INCOMPATIBLE_ENGINE:
			return "CẦN CẬP NHẬT GÓI"
		STATUS_FAILED:
			return "LỖI TẢI"
		_:
			return "CHƯA TẢI"


func _format_bytes(bytes: int) -> String:
	if bytes <= 0:
		return "0 MB"
	var bf: float = float(bytes)
	if bf >= BYTES_PER_GB:
		return "%.1f GB" % (bf / BYTES_PER_GB)
	if bf >= BYTES_PER_MB:
		return "%.1f MB" % (bf / BYTES_PER_MB)
	return "%.0f KB" % maxf(1.0, bf / BYTES_PER_KB)


func _format_storage_free(bytes: int) -> String:
	if bytes < 0:
		return "Không xác định"
	var bf: float = float(bytes)
	if bf >= BYTES_PER_GB:
		return "%.1f GB" % (bf / BYTES_PER_GB)
	return "%.1f MB" % (bf / BYTES_PER_MB)


func _create_back_button() -> Button:
	var btn: Button = Button.new()
	btn.text = ""
	btn.custom_minimum_size = Vector2(124.0, 42.0)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_button_variant_style(btn, "secondary")

	var row: HBoxContainer = HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	btn.add_child(row)

	var chev: BackChevronView = BackChevronView.new()
	chev.custom_minimum_size = Vector2(14.0, 14.0)
	chev.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chev.glyph_color = COL_GOLD
	chev.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(chev)

	var lbl: Label = Label.new()
	lbl.name = "BtnLabel"
	lbl.text = "QUAY LẠI"
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", COL_TEXT)
	row.add_child(lbl)
	return btn


func _create_text_button(label_text: String, min_sz: Vector2, variant: String) -> Button:
	var btn: Button = Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(min_sz.x, maxf(min_sz.y, 40.0))
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", 12)
	_apply_button_variant_style(btn, variant)
	return btn


func _create_icon_button(icon_key: String, label_text: String, min_sz: Vector2, variant: String) -> Button:
	var btn: Button = Button.new()
	btn.text = ""
	btn.custom_minimum_size = Vector2(min_sz.x, maxf(min_sz.y, 40.0))
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_button_variant_style(btn, variant)

	var row: HBoxContainer = HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 7)
	btn.add_child(row)

	var fg_col: Color = COL_TEXT_DARK if variant == "primary" else (Color(0.98, 0.80, 0.78, 1.0) if variant == "danger" else COL_TEXT)
	var glyph: ResourceGlyphView = ResourceGlyphView.new()
	glyph.name = "IconGlyph"
	glyph.icon_name = icon_key
	glyph.icon_color = fg_col
	glyph.icon_line_width = 1.9
	glyph.custom_minimum_size = Vector2(16.0, 16.0)
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(glyph)

	var lbl: Label = Label.new()
	lbl.name = "BtnLabel"
	lbl.text = label_text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", fg_col)
	row.add_child(lbl)
	return btn


func _create_toggle_button(label_text: String, is_on: bool, min_sz: Vector2) -> Button:
	if is_on:
		var btn_on: Button = _create_icon_button("check", label_text, min_sz, "toggle_on")
		var glyph: ResourceGlyphView = btn_on.find_child("IconGlyph", true, false) as ResourceGlyphView
		if is_instance_valid(glyph):
			glyph.icon_color = COL_EMERALD
		var lbl: Label = btn_on.find_child("BtnLabel", true, false) as Label
		if is_instance_valid(lbl):
			lbl.add_theme_color_override("font_color", COL_EMERALD)
		return btn_on
	return _create_text_button(label_text, min_sz, "toggle_off")


func _apply_button_variant_style(btn: Button, variant: String) -> void:
	match variant:
		"primary":
			btn.add_theme_stylebox_override("normal", _make_box(COL_AMBER, COL_GOLD, 1, 2, 12.0, 6.0))
			btn.add_theme_stylebox_override("hover", _make_box(COL_AMBER_HOT, COL_GOLD, 2, 2, 12.0, 6.0))
			btn.add_theme_stylebox_override("pressed", _make_box(Color(0.74, 0.36, 0.09, 1.0), COL_GOLD, 1, 2, 12.0, 6.0))
			btn.add_theme_stylebox_override("disabled", _make_box(Color(0.18, 0.20, 0.18, 0.72), COL_BORDER, 1, 2, 12.0, 6.0))
			btn.add_theme_color_override("font_color", COL_TEXT_DARK)
			btn.add_theme_color_override("font_hover_color", COL_TEXT_DARK)
			btn.add_theme_color_override("font_pressed_color", COL_TEXT)
		"danger":
			btn.add_theme_stylebox_override("normal", _make_box(COL_CRIMSON_BG, Color(COL_CRIMSON.r, COL_CRIMSON.g, COL_CRIMSON.b, 0.78), 1, 2, 12.0, 6.0))
			btn.add_theme_stylebox_override("hover", _make_box(COL_CRIMSON_HOVER, COL_CRIMSON, 2, 2, 12.0, 6.0))
			btn.add_theme_stylebox_override("pressed", _make_box(Color(0.18, 0.05, 0.05, 0.96), COL_CRIMSON, 1, 2, 12.0, 6.0))
			btn.add_theme_color_override("font_color", Color(0.98, 0.80, 0.78, 1.0))
			btn.add_theme_color_override("font_hover_color", COL_TEXT)
		"toggle_on":
			btn.add_theme_stylebox_override("normal", _make_box(Color(0.08, 0.20, 0.13, 0.92), COL_EMERALD, 1, 2, 12.0, 6.0))
			btn.add_theme_stylebox_override("hover", _make_box(Color(0.11, 0.27, 0.18, 0.95), COL_EMERALD, 2, 2, 12.0, 6.0))
			btn.add_theme_stylebox_override("pressed", _make_box(Color(0.06, 0.16, 0.10, 0.95), COL_EMERALD, 1, 2, 12.0, 6.0))
			btn.add_theme_color_override("font_color", COL_EMERALD)
		"toggle_off":
			btn.add_theme_stylebox_override("normal", _make_box(Color(0.07, 0.09, 0.08, 0.88), COL_BORDER, 1, 2, 12.0, 6.0))
			btn.add_theme_stylebox_override("hover", _make_box(Color(0.13, 0.16, 0.14, 0.92), COL_TEXT_DIM, 1, 2, 12.0, 6.0))
			btn.add_theme_stylebox_override("pressed", _make_box(Color(0.09, 0.11, 0.10, 0.94), COL_TEXT_DIM, 1, 2, 12.0, 6.0))
			btn.add_theme_color_override("font_color", COL_TEXT_DIM)
		"tab_on":
			btn.add_theme_stylebox_override("normal", _make_box(Color(0.24, 0.15, 0.07, 0.94), COL_AMBER, 2, 2, 14.0, 6.0))
			btn.add_theme_stylebox_override("hover", _make_box(Color(0.28, 0.18, 0.09, 0.96), COL_GOLD, 2, 2, 14.0, 6.0))
			btn.add_theme_stylebox_override("pressed", _make_box(Color(0.20, 0.13, 0.06, 0.96), COL_GOLD, 2, 2, 14.0, 6.0))
			btn.add_theme_color_override("font_color", COL_GOLD)
			btn.add_theme_color_override("font_hover_color", COL_GOLD)
		"tab_off":
			btn.add_theme_stylebox_override("normal", _make_box(Color(0.07, 0.09, 0.08, 0.82), COL_BORDER, 1, 2, 14.0, 6.0))
			btn.add_theme_stylebox_override("hover", _make_box(Color(0.13, 0.16, 0.14, 0.92), COL_AMBER, 1, 2, 14.0, 6.0))
			btn.add_theme_stylebox_override("pressed", _make_box(Color(0.18, 0.13, 0.08, 0.94), COL_GOLD, 1, 2, 14.0, 6.0))
			btn.add_theme_color_override("font_color", COL_TEXT_DIM)
			btn.add_theme_color_override("font_hover_color", COL_TEXT)
		"disabled":
			btn.add_theme_stylebox_override("normal", _make_box(Color(0.09, 0.11, 0.10, 0.72), Color(0.42, 0.48, 0.42, 0.30), 1, 2, 12.0, 6.0))
			btn.add_theme_stylebox_override("disabled", _make_box(Color(0.09, 0.11, 0.10, 0.72), Color(0.42, 0.48, 0.42, 0.30), 1, 2, 12.0, 6.0))
			btn.add_theme_color_override("font_disabled_color", Color(0.60, 0.64, 0.60, 0.72))
		_:
			btn.add_theme_stylebox_override("normal", _make_box(Color(0.09, 0.12, 0.10, 0.92), COL_BORDER, 1, 2, 12.0, 6.0))
			btn.add_theme_stylebox_override("hover", _make_box(Color(0.15, 0.19, 0.16, 0.95), COL_AMBER, 1, 2, 12.0, 6.0))
			btn.add_theme_stylebox_override("pressed", _make_box(Color(0.22, 0.15, 0.08, 0.95), COL_GOLD, 1, 2, 12.0, 6.0))
			btn.add_theme_color_override("font_color", COL_TEXT)
			btn.add_theme_color_override("font_hover_color", COL_GOLD)


func _make_box(bg: Color, border: Color, bw: int, radius: int, pad_x: float, pad_y: float) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


func _make_card_style(bg: Color, border: Color, accent: Color, is_focused: bool) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = accent if is_focused else border
	sb.border_width_top = 2 if is_focused else 1
	sb.border_width_right = 2 if is_focused else 1
	sb.border_width_bottom = 2 if is_focused else 1
	sb.border_width_left = 4
	sb.corner_radius_top_left = 2
	sb.corner_radius_top_right = 2
	sb.corner_radius_bottom_left = 2
	sb.corner_radius_bottom_right = 2
	return sb


func _make_divider() -> ColorRect:
	var div: ColorRect = ColorRect.new()
	div.custom_minimum_size = Vector2(0.0, 1.0)
	div.color = COL_DIVIDER
	div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return div
