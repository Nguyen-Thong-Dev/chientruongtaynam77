class_name MainMenuScene
extends Control

# AAA Battlefield 6 Campaign Hub Main Menu for Chien Truong Tay Nam 77-79.
# 100% zero emoji/dingbat -- crisp VectorIconDrawer silhouettes & geometric primitives.
# Responsive across 1280x720 (16:9) and iPhone 19.5:9 Dynamic Island safe areas.

signal deploy_chapter_requested(chapter_id: String)
signal open_settings_requested()

const KEY_ART_PATH: String = "res://assets/textures/key_art_banner.png"
const MIN_SAFE_PAD_X: float = 32.0
const MIN_SAFE_PAD_Y: float = 20.0

const COL_BG_SLATE: Color = Color(0.06, 0.08, 0.07, 0.86)
const COL_BG_DARK: Color = Color(0.04, 0.06, 0.05, 0.92)
const COL_AMBER: Color = Color(0.92, 0.48, 0.14, 1.0)
const COL_AMBER_HOT: Color = Color(0.98, 0.58, 0.18, 1.0)
const COL_GOLD: Color = Color(0.98, 0.78, 0.24, 1.0)
const COL_OLIVE: Color = Color(0.30, 0.40, 0.22, 1.0)
const COL_EMERALD: Color = Color(0.24, 0.82, 0.48, 1.0)
const COL_CRIMSON: Color = Color(0.90, 0.24, 0.22, 1.0)
const COL_TEXT: Color = Color(0.94, 0.92, 0.87, 1.0)
const COL_TEXT_DIM: Color = Color(0.74, 0.76, 0.71, 0.86)
const COL_BORDER: Color = Color(0.56, 0.62, 0.56, 0.36)

const TIMELINE_META: Array[Dictionary] = [
	{
		"id": "ch01_xa_mat_1977",
		"num": "01",
		"year": "1977",
		"short": "XA MÁT",
		"date": "24/09/1977",
		"location": "CHỐT BIÊN PHÒNG XA MÁT — TÂN BIÊN, TÂY NINH",
		"title": "ĐÊM XA MÁT",
		"synopsis": "Giữ vững cửa khẩu biên giới Tây Ninh giữa màn mưa đêm tập kích. Đánh sập tháp canh địch bằng B41 và giành lại cột cờ biên giới.",
	},
	{
		"id": "ch02_lo_go_1977",
		"num": "02",
		"year": "1977",
		"short": "LÒ GÒ",
		"date": "19/12/1977",
		"location": "RỪNG KHỘP LÒ GÒ — TÂY NINH",
		"title": "LỬA RỪNG LÒ GÒ",
		"synopsis": "Phản kích xuyên rừng khộp cùng Sư đoàn 302, phá vỡ vòng phục kích và đập tan cụm lô cốt đại liên 12.7mm.",
	},
	{
		"id": "ch03_ba_chuc_1978",
		"num": "03",
		"year": "1978",
		"short": "BA CHÚC",
		"date": "28/04/1978",
		"location": "THỊ TRẤN BA CHÚC — TRI TÔN, AN GIANG",
		"title": "BÌNH MINH BA CHÚC",
		"synopsis": "Đột phá hẻm gạch bằng súng phóng lựu M79 40mm, dập tắt trận địa cối 82mm và giải cứu đồng bào tại chùa Tam Bửu.",
	},
	{
		"id": "ch04_ben_soi_1978",
		"num": "04",
		"year": "1978",
		"short": "BẾN SỎI",
		"date": "23/12/1978",
		"location": "SÔNG VÀM CỎ ĐÔNG — BẾN SỎI, TÂY NINH",
		"title": "PHÒNG TUYẾN BẾN SỎI",
		"synopsis": "Hiệp đồng xe tăng T-54 và thiết giáp M113 vượt cầu phao sông Vàm Cỏ Đông dưới ánh hoàng hôn rực lửa.",
	},
	{
		"id": "ch05_phnom_penh_1979",
		"num": "05",
		"year": "1979",
		"short": "PHNÔM PÊNH",
		"date": "07/01/1979",
		"location": "CỬA NGÕ THỦ ĐÔ PHNÔM PÊNH — CAMPUCHIA",
		"title": "THẦN TỐC PHNÔM PÊNH",
		"synopsis": "Tổng tiến công hiệp đồng binh chủng trên đại lộ tiến vào Quảng trường Giải phóng, tiêu diệt tuyến phòng ngự cuối cùng.",
	},
]


class BackdropScrim extends Control:
	func _draw() -> void:
		var vp: Vector2 = size
		if vp.x <= 1.0 or vp.y <= 1.0:
			return

		# Left-to-right cinematic dark slate gradient scrim so key art shines on the right
		var steps: int = 16
		for i in range(steps):
			var t0: float = float(i) / float(steps)
			var t1: float = float(i + 1) / float(steps)
			var alpha: float = lerpf(0.92, 0.24, pow(t0, 0.72))
			var x0: float = vp.x * t0
			var w: float = vp.x * (t1 - t0) + 1.0
			draw_rect(Rect2(x0, 0.0, w, vp.y), Color(0.03, 0.05, 0.04, alpha), true)

		# Bottom dark ramp for 1977-1979 Historical Timeline Bar
		var bot_h: float = minf(vp.y * 0.34, 230.0)
		var bot_steps: int = 10
		for i in range(bot_steps):
			var t0: float = float(i) / float(bot_steps)
			var t1: float = float(i + 1) / float(bot_steps)
			var y0: float = vp.y - bot_h + bot_h * t0
			var h: float = bot_h * (t1 - t0) + 1.0
			var a: float = lerpf(0.0, 0.90, pow(t0, 1.15))
			draw_rect(Rect2(0.0, y0, vp.x, h), Color(0.03, 0.05, 0.04, a), true)

		# Top subtle vignette bar
		draw_rect(Rect2(0.0, 0.0, vp.x, 86.0), Color(0.03, 0.05, 0.04, 0.45), true)
		# Crisp Battlefield amber hairline top rail
		draw_line(Vector2(28.0, 14.0), Vector2(vp.x - 28.0, 14.0), Color(0.92, 0.48, 0.14, 0.32), 1.2, true)


class VectorGlyphView extends Control:
	var icon_name: String = "settings"
	var icon_color: Color = Color(0.94, 0.92, 0.87, 1.0)
	var icon_line_width: float = 1.9

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var sz: float = minf(size.x, size.y) * 0.86
		VectorIconDrawer.draw_icon(self, icon_name, c, sz, icon_color, icon_line_width)


class UpdateBadgeDot extends Control:
	var badge_active: bool = false
	var _pulse_time: float = 0.0

	func _ready() -> void:
		visible = badge_active
		set_process(badge_active)

	func set_active(active: bool) -> void:
		if badge_active == active and visible == active:
			return
		badge_active = active
		visible = active
		_pulse_time = 0.0
		set_process(active)
		queue_redraw()

	func _process(delta: float) -> void:
		_pulse_time += delta * 4.2
		queue_redraw()

	func _draw() -> void:
		if not badge_active:
			return
		var c: Vector2 = size * 0.5
		var base_r: float = minf(size.x, size.y) * 0.30
		if base_r <= 0.4:
			return
		var pulse: float = 0.5 + 0.5 * sin(_pulse_time)
		VectorIconDrawer.begin_batch()
		VectorIconDrawer.batch_circle(c, base_r * (1.28 + 0.38 * pulse), Color(0.98, 0.62, 0.18, 0.34 - 0.16 * pulse), 16)
		VectorIconDrawer.batch_circle(c, base_r * 1.18, Color(0.04, 0.06, 0.05, 0.95), 14)
		VectorIconDrawer.batch_circle(c, base_r, Color(0.98, 0.72, 0.22, 1.0), 14)
		VectorIconDrawer.flush_batch(self)


class TimelineChapterCard extends Button:
	var chapter_id: String = ""
	var num_text: String = "01"
	var year_text: String = "1977"
	var short_name: String = "XA MÁT"
	var date_text: String = "24/09/1977"
	var is_selected_card: bool = false
	var is_unlocked_card: bool = true
	var rank_text: String = ""

	func _init() -> void:
		flat = true
		text = ""
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		var font: Font = ThemeDB.fallback_font
		if font == null or r.size.x <= 4.0 or r.size.y <= 4.0:
			return

		var hovered: bool = is_hovered()
		var bg: Color = Color(0.06, 0.08, 0.07, 0.84)
		if is_selected_card:
			bg = Color(0.16, 0.12, 0.07, 0.94)
		elif not is_unlocked_card:
			bg = Color(0.04, 0.06, 0.05, 0.72)
		elif hovered:
			bg = Color(0.11, 0.14, 0.12, 0.90)

		var border: Color = Color(0.92, 0.48, 0.14, 1.0) if is_selected_card else (Color(0.75, 0.78, 0.74, 0.58) if (hovered and is_unlocked_card) else Color(0.48, 0.54, 0.48, 0.34))
		draw_rect(r, bg, true)
		draw_rect(r, border, false, 2.2 if is_selected_card else 1.1, true)

		# Glowing amber top bar when active
		if is_selected_card:
			draw_rect(Rect2(0.0, 0.0, r.size.x, 4.0), Color(0.98, 0.56, 0.16, 1.0), true)
			draw_rect(Rect2(2.0, 4.0, r.size.x - 4.0, 2.0), Color(0.98, 0.78, 0.24, 0.40), true)
		elif not rank_text.is_empty():
			draw_rect(Rect2(0.0, 0.0, r.size.x, 3.0), Color(0.24, 0.82, 0.48, 0.88), true)

		var pad_x: float = 11.0
		var header_txt: String = "%s: %s" % [num_text, year_text]
		var hdr_col: Color = Color(0.98, 0.78, 0.24, 1.0) if is_selected_card else (Color(0.92, 0.48, 0.14, 0.92) if is_unlocked_card else Color(0.56, 0.58, 0.56, 0.65))
		draw_string(font, Vector2(pad_x, 22.0), header_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, hdr_col)

		var title_col: Color = Color(0.96, 0.94, 0.89, 1.0) if is_unlocked_card else Color(0.58, 0.60, 0.58, 0.72)
		draw_string(font, Vector2(pad_x, 44.0), short_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, title_col)

		var date_col: Color = Color(0.76, 0.78, 0.73, 0.84) if is_unlocked_card else Color(0.48, 0.50, 0.48, 0.60)
		draw_string(font, Vector2(pad_x, 63.0), date_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, date_col)

		# Top-right status badge: Rank + Star OR Geometric Padlock OR Unlocked Dot
		if not rank_text.is_empty():
			var rcol: Color = Color(0.98, 0.78, 0.24, 1.0) if rank_text == "S" else (Color(0.24, 0.82, 0.48, 1.0) if rank_text == "A" else Color(0.92, 0.48, 0.14, 1.0))
			var badge_rect: Rect2 = Rect2(r.size.x - 44.0, 8.0, 36.0, 20.0)
			draw_rect(badge_rect, Color(rcol.r, rcol.g, rcol.b, 0.22), true)
			draw_rect(badge_rect, rcol, false, 1.2, true)
			VectorIconDrawer.draw_icon(self, "star", Vector2(badge_rect.position.x + 11.0, badge_rect.get_center().y), 11.0, rcol, 1.2)
			draw_string(font, Vector2(badge_rect.position.x + 21.0, badge_rect.position.y + 14.5), rank_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, rcol)
		elif not is_unlocked_card:
			# Crisp geometric padlock icon (zero emoji)
			var lc: Vector2 = Vector2(r.size.x - 18.0, 20.0)
			var lcol: Color = Color(0.66, 0.68, 0.66, 0.70)
			draw_arc(lc + Vector2(0.0, -4.5), 4.5, PI, TAU, 14, lcol, 1.6, true)
			draw_rect(Rect2(lc.x - 6.0, lc.y - 3.5, 12.0, 9.5), lcol, false, 1.6, true)
			draw_circle(lc + Vector2(0.0, 1.2), 1.5, lcol)
		else:
			var status_col: Color = Color(0.92, 0.48, 0.14, 0.95) if is_selected_card else Color(0.24, 0.82, 0.48, 0.85)
			draw_circle(Vector2(r.size.x - 14.0, 18.0), 4.0, status_col)


var _selected_chapter_id: String = "ch01_xa_mat_1977"
var _margin_root: MarginContainer = null
var _top_bar: HBoxContainer = null
var _util_row: HBoxContainer = null
var _lbl_game_title: Label = null
var _lbl_sub: Label = null

var _lbl_date_badge: Label = null
var _lbl_location: Label = null
var _lbl_rank_badge: Label = null
var _lbl_chapter_title: Label = null
var _lbl_synopsis: Label = null
var _lbl_lock_notice: Label = null

var _btn_primary_akm: Button = null
var _btn_primary_rpd: Button = null
var _btn_sec_b41: Button = null
var _btn_sec_m79: Button = null
var _btn_deploy: Button = null
var _btn_sandbox: Button = null
var _btn_unlock_all: Button = null
var _btn_resource_manager: Button = null
var _resource_badge_dot: UpdateBadgeDot = null
var _btn_hud_editor: Button = null
var _btn_settings: Button = null

var _timeline_cards: Dictionary = {} # chapter_id -> TimelineChapterCard
var _dlc_signal_entries: Array[Dictionary] = []
var _last_resource_manager_press_ms: int = -10000
var _cached_eb: Node = null
var _cached_catalog: Node = null
var _cached_state: Node = null
var _cached_audio: Node = null
var _cached_dlc: Node = null


func _ready() -> void:
	name = "MainMenuScene"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	_sync_initial_selection()
	_build_ui()
	_apply_safe_margins()
	resized.connect(_apply_safe_margins)
	_connect_dlc_signals()
	refresh_campaign_cards()
	refresh_dlc_badge()


func _exit_tree() -> void:
	_disconnect_dlc_signals()
	if is_connected("resized", _apply_safe_margins):
		disconnect("resized", _apply_safe_margins)
	_cached_eb = null
	_cached_catalog = null
	_cached_state = null
	_cached_audio = null
	_cached_dlc = null


func get_selected_chapter_id() -> String:
	return _selected_chapter_id


func select_chapter(chapter_id: String) -> void:
	if not GameConstants.CHAPTER_IDS.has(chapter_id):
		return
	_selected_chapter_id = chapter_id
	var cs: Node = _state()
	if cs != null and "current_chapter_id" in cs:
		cs.set("current_chapter_id", chapter_id)
	refresh_campaign_cards()


func refresh_campaign_cards() -> void:
	var cs: Node = _state()
	var completed: Dictionary = {}
	var prim_w: String = GameConstants.WEAPON_AKM
	var sec_w: String = GameConstants.WEAPON_B41
	var all_unlocked: bool = true

	if cs != null:
		var cc_v: Variant = cs.get("completed_chapters")
		if cc_v is Dictionary:
			completed = cc_v as Dictionary
		var pv: Variant = cs.get("selected_primary_weapon")
		if pv != null and not str(pv).is_empty():
			prim_w = str(pv)
		var sv: Variant = cs.get("selected_secondary_weapon")
		if sv != null and not str(sv).is_empty():
			sec_w = str(sv)

	for meta in TIMELINE_META:
		var cid: String = str(meta.get("id", ""))
		var unlocked: bool = _is_chapter_unlocked(cid)
		if not unlocked:
			all_unlocked = false
		if _timeline_cards.has(cid):
			var card: TimelineChapterCard = _timeline_cards[cid] as TimelineChapterCard
			if is_instance_valid(card):
				var cdata: Dictionary = _resolve_chapter_display(cid, meta)
				card.date_text = str(cdata.get("date_label", meta.get("date", "")))
				card.is_unlocked_card = unlocked
				card.is_selected_card = (cid == _selected_chapter_id)
				var rank_str: String = ""
				if completed.has(cid) and completed[cid] is Dictionary:
					rank_str = str((completed[cid] as Dictionary).get("rank", ""))
				card.rank_text = rank_str
				card.queue_redraw()

	if is_instance_valid(_btn_unlock_all):
		_btn_unlock_all.text = "ĐÃ MỞ KHÓA 5 CHƯƠNG" if all_unlocked else "MỞ KHÓA 5 CHƯƠNG"
		_btn_unlock_all.disabled = all_unlocked

	_refresh_spotlight_card(completed)
	_refresh_loadout_buttons(prim_w, sec_w)
	refresh_dlc_badge()


# ==============================================================================
# UI TREE CONSTRUCTION
# ==============================================================================

func _build_ui() -> void:
	# 1. Full-bleed Key Art Banner
	var bg_tex: TextureRect = TextureRect.new()
	bg_tex.name = "KeyArtBackground"
	bg_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(KEY_ART_PATH):
		bg_tex.texture = load(KEY_ART_PATH) as Texture2D
	add_child(bg_tex)

	# 2. Cinematic Battlefield Gradient Scrim
	var scrim: BackdropScrim = BackdropScrim.new()
	scrim.name = "CinematicScrim"
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scrim)

	# 3. Safe-Area Responsive Layout Container
	_margin_root = MarginContainer.new()
	_margin_root.name = "SafeAreaRoot"
	_margin_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_margin_root)

	var main_vbox: VBoxContainer = VBoxContainer.new()
	main_vbox.name = "MainVBox"
	main_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vbox.add_theme_constant_override("separation", 12)
	_margin_root.add_child(main_vbox)

	# --- TOP HEADER ROW ---
	_top_bar = HBoxContainer.new()
	_top_bar.add_theme_constant_override("separation", 12)
	main_vbox.add_child(_top_bar)

	var title_box: HBoxContainer = HBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 12)
	_top_bar.add_child(title_box)

	var accent_bar: ColorRect = ColorRect.new()
	accent_bar.custom_minimum_size = Vector2(5.0, 56.0)
	accent_bar.color = COL_AMBER
	title_box.add_child(accent_bar)

	var title_stack: VBoxContainer = VBoxContainer.new()
	title_stack.add_theme_constant_override("separation", 2)
	title_box.add_child(title_stack)

	_lbl_game_title = Label.new()
	_lbl_game_title.text = "CHIẾN TRƯỜNG TÂY NAM 77–79"
	_lbl_game_title.add_theme_font_size_override("font_size", 26)
	_lbl_game_title.add_theme_color_override("font_color", COL_TEXT)
	title_stack.add_child(_lbl_game_title)

	_lbl_sub = Label.new()
	_lbl_sub.text = "TIỂU ĐỘI XUNG KÍCH  |  CHIẾN DỊCH CỐT TRUYỆN FPS"
	_lbl_sub.clip_text = true
	_lbl_sub.add_theme_font_size_override("font_size", 12)
	_lbl_sub.add_theme_color_override("font_color", COL_AMBER)
	title_stack.add_child(_lbl_sub)

	_util_row = HBoxContainer.new()
	_util_row.alignment = BoxContainer.ALIGNMENT_END
	_util_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_util_row.add_theme_constant_override("separation", 8)
	_top_bar.add_child(_util_row)

	_btn_unlock_all = _create_styled_button("MỞ KHÓA 5 CHƯƠNG", Vector2(162.0, 38.0), false)
	_btn_unlock_all.pressed.connect(_on_unlock_all_pressed)
	_util_row.add_child(_btn_unlock_all)

	_btn_resource_manager = _create_icon_button("download", "QUẢN LÝ TÀI NGUYÊN", Vector2(182.0, 38.0))
	_btn_resource_manager.name = "BtnMainMenuResourceManager"
	_btn_resource_manager.pressed.connect(_on_resource_manager_pressed)
	_util_row.add_child(_btn_resource_manager)

	_resource_badge_dot = UpdateBadgeDot.new()
	_resource_badge_dot.name = "ResourceUpdateBadgeDot"
	_resource_badge_dot.anchor_left = 1.0
	_resource_badge_dot.anchor_right = 1.0
	_resource_badge_dot.anchor_top = 0.0
	_resource_badge_dot.anchor_bottom = 0.0
	_resource_badge_dot.offset_left = -13.0
	_resource_badge_dot.offset_right = -1.0
	_resource_badge_dot.offset_top = 1.0
	_resource_badge_dot.offset_bottom = 13.0
	_resource_badge_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_btn_resource_manager.add_child(_resource_badge_dot)

	_btn_hud_editor = _create_icon_button("layout", "TÙY CHỈNH HUD", Vector2(142.0, 38.0))
	_btn_hud_editor.name = "BtnMainMenuHUDEditor"
	_btn_hud_editor.pressed.connect(_on_hud_editor_pressed)
	_util_row.add_child(_btn_hud_editor)

	_btn_settings = _create_icon_button("settings", "CÀI ĐẶT", Vector2(110.0, 38.0))
	_btn_settings.pressed.connect(_on_settings_pressed)
	_util_row.add_child(_btn_settings)

	# --- MIDDLE-LEFT SELECTED CHAPTER SPOTLIGHT CARD ---
	var mid_row: HBoxContainer = HBoxContainer.new()
	mid_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	main_vbox.add_child(mid_row)

	var card_panel: PanelContainer = PanelContainer.new()
	card_panel.name = "SpotlightCard"
	card_panel.custom_minimum_size = Vector2(540.0, 0.0)
	card_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card_panel.add_theme_stylebox_override("panel", _make_panel_style(COL_BG_SLATE, COL_BORDER, 1, 4, COL_AMBER))
	mid_row.add_child(card_panel)

	var card_pad: MarginContainer = MarginContainer.new()
	card_pad.add_theme_constant_override("margin_left", 20)
	card_pad.add_theme_constant_override("margin_right", 20)
	card_pad.add_theme_constant_override("margin_top", 16)
	card_pad.add_theme_constant_override("margin_bottom", 16)
	card_panel.add_child(card_pad)

	var card_v: VBoxContainer = VBoxContainer.new()
	card_v.add_theme_constant_override("separation", 10)
	card_pad.add_child(card_v)

	# Meta Row: Date Badge + Location + Completion Rank Badge
	var meta_row: HBoxContainer = HBoxContainer.new()
	meta_row.add_theme_constant_override("separation", 10)
	card_v.add_child(meta_row)

	var date_panel: PanelContainer = PanelContainer.new()
	date_panel.add_theme_stylebox_override("panel", _make_pill_style(Color(0.92, 0.48, 0.14, 0.24), COL_AMBER))
	meta_row.add_child(date_panel)
	_lbl_date_badge = Label.new()
	_lbl_date_badge.text = "24/09/1977"
	_lbl_date_badge.add_theme_font_size_override("font_size", 12)
	_lbl_date_badge.add_theme_color_override("font_color", COL_GOLD)
	date_panel.add_child(_lbl_date_badge)

	_lbl_location = Label.new()
	_lbl_location.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_location.clip_text = true
	_lbl_location.add_theme_font_size_override("font_size", 12)
	_lbl_location.add_theme_color_override("font_color", COL_TEXT_DIM)
	meta_row.add_child(_lbl_location)

	_lbl_rank_badge = Label.new()
	_lbl_rank_badge.add_theme_font_size_override("font_size", 12)
	_lbl_rank_badge.add_theme_color_override("font_color", COL_GOLD)
	meta_row.add_child(_lbl_rank_badge)

	# Selected Chapter Title
	_lbl_chapter_title = Label.new()
	_lbl_chapter_title.add_theme_font_size_override("font_size", 24)
	_lbl_chapter_title.add_theme_color_override("font_color", COL_TEXT)
	card_v.add_child(_lbl_chapter_title)

	# Synopsis
	_lbl_synopsis = Label.new()
	_lbl_synopsis.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_synopsis.custom_minimum_size = Vector2(490.0, 54.0)
	_lbl_synopsis.add_theme_font_size_override("font_size", 13)
	_lbl_synopsis.add_theme_color_override("font_color", Color(0.88, 0.89, 0.85, 0.94))
	card_v.add_child(_lbl_synopsis)

	# Divider
	var div: ColorRect = ColorRect.new()
	div.custom_minimum_size = Vector2(0.0, 1.0)
	div.color = COL_BORDER
	card_v.add_child(div)

	# Loadout Quick Selector
	var loadout_grid: VBoxContainer = VBoxContainer.new()
	loadout_grid.add_theme_constant_override("separation", 8)
	card_v.add_child(loadout_grid)

	var prim_row: HBoxContainer = HBoxContainer.new()
	prim_row.add_theme_constant_override("separation", 8)
	loadout_grid.add_child(prim_row)

	var lbl_prim: Label = Label.new()
	lbl_prim.text = "VŨ KHÍ CHÍNH"
	lbl_prim.custom_minimum_size = Vector2(118.0, 0.0)
	lbl_prim.add_theme_font_size_override("font_size", 12)
	lbl_prim.add_theme_color_override("font_color", COL_TEXT_DIM)
	prim_row.add_child(lbl_prim)

	_btn_primary_akm = _create_icon_button("akm", "AKM 7.62mm", Vector2(180.0, 36.0))
	_btn_primary_akm.pressed.connect(func() -> void: _select_primary_weapon(GameConstants.WEAPON_AKM))
	prim_row.add_child(_btn_primary_akm)

	_btn_primary_rpd = _create_icon_button("rpd", "RPD 7.62mm", Vector2(180.0, 36.0))
	_btn_primary_rpd.pressed.connect(func() -> void: _select_primary_weapon(GameConstants.WEAPON_RPD))
	prim_row.add_child(_btn_primary_rpd)

	var sec_row: HBoxContainer = HBoxContainer.new()
	sec_row.add_theme_constant_override("separation", 8)
	loadout_grid.add_child(sec_row)

	var lbl_sec: Label = Label.new()
	lbl_sec.text = "HỎA LỰC PHỤ"
	lbl_sec.custom_minimum_size = Vector2(118.0, 0.0)
	lbl_sec.add_theme_font_size_override("font_size", 12)
	lbl_sec.add_theme_color_override("font_color", COL_TEXT_DIM)
	sec_row.add_child(lbl_sec)

	_btn_sec_b41 = _create_icon_button("b41", "B41 (RPG-7)", Vector2(180.0, 36.0))
	_btn_sec_b41.pressed.connect(func() -> void: _select_secondary_weapon(GameConstants.WEAPON_B41))
	sec_row.add_child(_btn_sec_b41)

	_btn_sec_m79 = _create_icon_button("m79", "M79 40mm", Vector2(180.0, 36.0))
	_btn_sec_m79.pressed.connect(func() -> void: _select_secondary_weapon(GameConstants.WEAPON_M79))
	sec_row.add_child(_btn_sec_m79)

	# Primary CTA Row: Campaign Deploy + Sandbox Training Range side by side
	var cta_row: HBoxContainer = HBoxContainer.new()
	cta_row.add_theme_constant_override("separation", 12)
	card_v.add_child(cta_row)

	_btn_deploy = _create_styled_button("RA TRẬN NGAY", Vector2(230.0, 44.0), true)
	_btn_deploy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_deploy.pressed.connect(_on_deploy_pressed)
	cta_row.add_child(_btn_deploy)

	_btn_sandbox = _create_sandbox_button("THAO TRƯỜNG THỰC ĐỊA", Vector2(246.0, 44.0))
	_btn_sandbox.name = "BtnSandboxTraining"
	_btn_sandbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_sandbox.pressed.connect(launch_sandbox)
	cta_row.add_child(_btn_sandbox)

	_lbl_lock_notice = Label.new()
	_lbl_lock_notice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_lock_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_lock_notice.add_theme_font_size_override("font_size", 11)
	_lbl_lock_notice.add_theme_color_override("font_color", COL_TEXT_DIM)
	card_v.add_child(_lbl_lock_notice)

	# --- BOTTOM 1977-1979 HORIZONTAL CAMPAIGN TIMELINE BAR ---
	var timeline_wrap: VBoxContainer = VBoxContainer.new()
	timeline_wrap.add_theme_constant_override("separation", 6)
	main_vbox.add_child(timeline_wrap)

	var tl_hdr: HBoxContainer = HBoxContainer.new()
	timeline_wrap.add_child(tl_hdr)

	var lbl_tl: Label = Label.new()
	lbl_tl.text = "DÒNG THỜI GIAN CHIẾN DỊCH BIÊN GIỚI TÂY NAM (1977–1979)"
	lbl_tl.add_theme_font_size_override("font_size", 12)
	lbl_tl.add_theme_color_override("font_color", COL_AMBER)
	tl_hdr.add_child(lbl_tl)

	var tl_rail: ColorRect = ColorRect.new()
	tl_rail.custom_minimum_size = Vector2(0.0, 2.0)
	tl_rail.color = Color(0.92, 0.48, 0.14, 0.44)
	timeline_wrap.add_child(tl_rail)

	var tl_row: HBoxContainer = HBoxContainer.new()
	tl_row.name = "TimelineCardsRow"
	tl_row.add_theme_constant_override("separation", 10)
	timeline_wrap.add_child(tl_row)

	_timeline_cards.clear()
	for meta in TIMELINE_META:
		var cid: String = str(meta.get("id", ""))
		var card: TimelineChapterCard = TimelineChapterCard.new()
		card.name = "Card_" + cid
		card.chapter_id = cid
		card.num_text = str(meta.get("num", "01"))
		card.year_text = str(meta.get("year", "1977"))
		card.short_name = str(meta.get("short", ""))
		card.date_text = str(meta.get("date", ""))
		card.custom_minimum_size = Vector2(0.0, 76.0)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.pressed.connect(func() -> void: _on_chapter_card_pressed(cid))
		tl_row.add_child(card)
		_timeline_cards[cid] = card


func _refresh_spotlight_card(completed: Dictionary) -> void:
	var meta: Dictionary = _find_meta(_selected_chapter_id)
	var cdata: Dictionary = _resolve_chapter_display(_selected_chapter_id, meta)
	var unlocked: bool = _is_chapter_unlocked(_selected_chapter_id)

	var num_str: String = str(meta.get("num", "01"))
	var date_str: String = str(cdata.get("date_label", meta.get("date", "")))
	var loc_str: String = str(cdata.get("location_label", meta.get("location", "")))
	var title_str: String = str(cdata.get("title", meta.get("title", "")))
	var sub_str: String = str(cdata.get("subtitle", ""))
	var syn_str: String = str(meta.get("synopsis", ""))

	var paras_v: Variant = cdata.get("briefing_paragraphs", [])
	if paras_v is Array and (paras_v as Array).size() > 0:
		var first_p: String = str((paras_v as Array)[0])
		if not sub_str.is_empty():
			syn_str = "%s\n%s" % [sub_str, first_p]
		else:
			syn_str = first_p
	elif not sub_str.is_empty():
		syn_str = sub_str

	if is_instance_valid(_lbl_date_badge):
		_lbl_date_badge.text = date_str
	if is_instance_valid(_lbl_location):
		_lbl_location.text = loc_str
	if is_instance_valid(_lbl_chapter_title):
		_lbl_chapter_title.text = "CHƯƠNG %s — %s" % [num_str, title_str]
	if is_instance_valid(_lbl_synopsis):
		_lbl_synopsis.text = syn_str

	if is_instance_valid(_lbl_rank_badge):
		if completed.has(_selected_chapter_id) and completed[_selected_chapter_id] is Dictionary:
			var rec: Dictionary = completed[_selected_chapter_id] as Dictionary
			var r_str: String = str(rec.get("rank", "B"))
			var sc: int = int(rec.get("score", 0))
			_lbl_rank_badge.text = "HẠNG %s  (%d Đ)" % [r_str, sc]
			_lbl_rank_badge.add_theme_color_override("font_color", COL_GOLD if r_str == "S" else COL_EMERALD)
		elif not unlocked:
			_lbl_rank_badge.text = "CHƯA MỞ KHÓA"
			_lbl_rank_badge.add_theme_color_override("font_color", COL_CRIMSON)
		else:
			_lbl_rank_badge.text = "SẴN SÀNG TRIỂN KHAI"
			_lbl_rank_badge.add_theme_color_override("font_color", COL_EMERALD)

	if is_instance_valid(_btn_deploy):
		_btn_deploy.disabled = not unlocked
		_btn_deploy.text = "RA TRẬN NGAY" if unlocked else "CHƯƠNG ĐANG KHÓA"
	if is_instance_valid(_lbl_lock_notice):
		if unlocked:
			_lbl_lock_notice.text = "Tiểu đội 3 'Bão Lửa' sẵn sàng xuất kích.\nChạm RA TRẬN NGAY để xem mệnh lệnh tác chiến."
			_lbl_lock_notice.add_theme_color_override("font_color", COL_TEXT_DIM)
		else:
			_lbl_lock_notice.text = "Hoàn thành chương trước hoặc nhấn MỞ KHÓA 5 CHƯƠNG ở góc trên phải để trải nghiệm ngay."
			_lbl_lock_notice.add_theme_color_override("font_color", COL_AMBER)


func _refresh_loadout_buttons(prim_w: String, sec_w: String) -> void:
	_style_toggle_button(_btn_primary_akm, prim_w == GameConstants.WEAPON_AKM)
	_style_toggle_button(_btn_primary_rpd, prim_w == GameConstants.WEAPON_RPD)
	_style_toggle_button(_btn_sec_b41, sec_w == GameConstants.WEAPON_B41)
	_style_toggle_button(_btn_sec_m79, sec_w == GameConstants.WEAPON_M79)


# ==============================================================================
# INTERACTION CALLBACKS
# ==============================================================================

func _on_chapter_card_pressed(chapter_id: String) -> void:
	_play_ui_click()
	_selected_chapter_id = chapter_id
	var cs: Node = _state()
	if cs != null and "current_chapter_id" in cs and _is_chapter_unlocked(chapter_id):
		cs.set("current_chapter_id", chapter_id)
	refresh_campaign_cards()


func _select_primary_weapon(weapon_id: String) -> void:
	_play_ui_click()
	var cs: Node = _state()
	if cs != null:
		if "selected_primary_weapon" in cs:
			cs.set("selected_primary_weapon", weapon_id)
		if cs.has_method("save_progress"):
			cs.call("save_progress")
	refresh_campaign_cards()


func _select_secondary_weapon(weapon_id: String) -> void:
	_play_ui_click()
	var cs: Node = _state()
	if cs != null:
		if "selected_secondary_weapon" in cs:
			cs.set("selected_secondary_weapon", weapon_id)
		if cs.has_method("save_progress"):
			cs.call("save_progress")
	refresh_campaign_cards()


func _on_deploy_pressed() -> void:
	if not _is_chapter_unlocked(_selected_chapter_id):
		return
	_play_ui_click()
	var cs: Node = _state()
	if cs != null:
		if "current_chapter_id" in cs:
			cs.set("current_chapter_id", _selected_chapter_id)
		if cs.has_method("save_progress"):
			cs.call("save_progress")
	deploy_chapter_requested.emit(_selected_chapter_id)


func launch_sandbox() -> void:
	_play_ui_click()
	var cs: Node = _state()
	if cs != null:
		if "current_chapter_id" in cs:
			cs.set("current_chapter_id", GameConstants.SANDBOX_CHAPTER_ID)
		if cs.has_method("save_progress"):
			cs.call("save_progress")
	deploy_chapter_requested.emit(GameConstants.SANDBOX_CHAPTER_ID)


func get_sandbox_button() -> Button:
	return _btn_sandbox


func get_hud_editor_button() -> Button:
	return _btn_hud_editor


func get_resource_manager_button() -> Button:
	return _btn_resource_manager


func _on_resource_manager_pressed() -> void:
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _last_resource_manager_press_ms < 160:
		return
	_last_resource_manager_press_ms = now_ms
	_play_ui_click()
	var eb: Node = _eb()
	if eb != null and eb.has_signal("request_open_resource_manager"):
		eb.emit_signal("request_open_resource_manager", "", false)


func refresh_dlc_badge() -> void:
	_connect_dlc_signals()
	var has_updates: bool = _has_pending_dlc_updates()
	if is_instance_valid(_resource_badge_dot):
		_resource_badge_dot.set_active(has_updates)
	if is_instance_valid(_btn_resource_manager):
		var bd: Color = Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.72) if has_updates else COL_BORDER
		var bg: Color = Color(0.14, 0.11, 0.06, 0.90) if has_updates else COL_BG_SLATE
		_btn_resource_manager.add_theme_stylebox_override("normal", _make_panel_style(bg, bd, 1, 0, bd))
		var glyph: VectorGlyphView = _btn_resource_manager.find_child("IconGlyph", true, false) as VectorGlyphView
		if is_instance_valid(glyph):
			glyph.icon_color = COL_GOLD if has_updates else COL_TEXT
			glyph.queue_redraw()


func _has_pending_dlc_updates() -> bool:
	var dlc: Node = _dlc()
	if dlc == null:
		return false
	if dlc.has_method("has_pending_updates"):
		return bool(dlc.call("has_pending_updates"))
	if dlc.has_method("get_all_packs") and dlc.has_method("get_pack_status"):
		var packs_v: Variant = dlc.call("get_all_packs")
		if packs_v is Array:
			for p_v in (packs_v as Array):
				if not (p_v is Dictionary):
					continue
				var pid: String = str((p_v as Dictionary).get("id", ""))
				if pid.is_empty():
					continue
				var st: int = int(dlc.call("get_pack_status", pid))
				if st == 7 or st == 8:
					return true
	return false


func _connect_dlc_signals() -> void:
	var eb: Node = _eb()
	var dlc: Node = _dlc()
	var targets: Array[Node] = []
	if eb != null:
		targets.append(eb)
	if dlc != null and dlc != eb:
		targets.append(dlc)
	for node in targets:
		_connect_dlc_signal_once(node, "dlc_manifest_updated", _on_dlc_manifest_updated)
		_connect_dlc_signal_once(node, "dlc_pack_installed", _on_dlc_pack_installed)
		_connect_dlc_signal_once(node, "dlc_pack_status_changed", _on_dlc_pack_status_changed)
		_connect_dlc_signal_once(node, "dlc_pack_deleted", _on_dlc_pack_deleted)


func _connect_dlc_signal_once(node: Node, sig_name: String, cb: Callable) -> void:
	if node == null or not is_instance_valid(node) or not node.has_signal(sig_name):
		return
	if node.is_connected(sig_name, cb):
		return
	node.connect(sig_name, cb)
	_dlc_signal_entries.append({"node": node, "signal": sig_name, "callable": cb})


func _disconnect_dlc_signals() -> void:
	for entry in _dlc_signal_entries:
		var node: Node = entry.get("node", null) as Node
		var sig_name: String = str(entry.get("signal", ""))
		var cb_v: Variant = entry.get("callable", null)
		if is_instance_valid(node) and not sig_name.is_empty() and cb_v is Callable:
			var cb: Callable = cb_v as Callable
			if node.is_connected(sig_name, cb):
				node.disconnect(sig_name, cb)
	_dlc_signal_entries.clear()


func _on_dlc_manifest_updated(_online_ok: bool) -> void:
	refresh_dlc_badge()


func _on_dlc_pack_installed(_pack_id: String) -> void:
	refresh_dlc_badge()


func _on_dlc_pack_status_changed(_pack_id: String, _status: int) -> void:
	refresh_dlc_badge()


func _on_dlc_pack_deleted(_pack_id: String, _freed_bytes: int) -> void:
	refresh_dlc_badge()


func _on_hud_editor_pressed() -> void:
	_play_ui_click()
	var eb: Node = _eb()
	if eb != null and eb.has_signal("request_open_hud_editor"):
		eb.emit_signal("request_open_hud_editor")


func _on_unlock_all_pressed() -> void:
	_play_ui_click()
	var cs: Node = _state()
	if cs != null and cs.has_method("unlock_all_chapters"):
		cs.call("unlock_all_chapters")
	refresh_campaign_cards()


func _on_settings_pressed() -> void:
	_play_ui_click()
	open_settings_requested.emit()


# ==============================================================================
# STYLING, SAFE-AREA & AUTOLOAD HELPERS
# ==============================================================================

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
		left_m = maxf(MIN_SAFE_PAD_X, float(maxi(0, safe_r.position.x - win_p.x)) * sx + 14.0)
		right_m = maxf(MIN_SAFE_PAD_X, float(maxi(0, (win_p.x + win_sz.x) - (safe_r.position.x + safe_r.size.x))) * sx + 14.0)
		top_m = maxf(MIN_SAFE_PAD_Y, float(maxi(0, safe_r.position.y - win_p.y)) * sy + 8.0)
		bot_m = maxf(MIN_SAFE_PAD_Y, float(maxi(0, (win_p.y + win_sz.y) - (safe_r.position.y + safe_r.size.y))) * sy + 8.0)

	_margin_root.add_theme_constant_override("margin_left", int(round(left_m)))
	_margin_root.add_theme_constant_override("margin_right", int(round(right_m)))
	_margin_root.add_theme_constant_override("margin_top", int(round(top_m)))
	_margin_root.add_theme_constant_override("margin_bottom", int(round(bot_m)))
	_update_top_bar_responsive(vp.x - left_m - right_m)


func _update_top_bar_responsive(usable_w: float) -> void:
	var compact: bool = usable_w < 1140.0
	if is_instance_valid(_top_bar):
		_top_bar.add_theme_constant_override("separation", 8 if compact else 12)
	if is_instance_valid(_util_row):
		_util_row.add_theme_constant_override("separation", 6 if compact else 8)
	if is_instance_valid(_lbl_game_title):
		_lbl_game_title.add_theme_font_size_override("font_size", 22 if compact else 26)
	if is_instance_valid(_lbl_sub):
		_lbl_sub.add_theme_font_size_override("font_size", 10 if compact else 12)
	var btn_fs: int = 11 if compact else 12
	if is_instance_valid(_btn_unlock_all):
		_btn_unlock_all.custom_minimum_size = Vector2(150.0 if compact else 164.0, 38.0)
		_btn_unlock_all.add_theme_font_size_override("font_size", btn_fs)
	_resize_top_icon_button(_btn_resource_manager, 174.0 if compact else 184.0, btn_fs)
	_resize_top_icon_button(_btn_hud_editor, 134.0 if compact else 144.0, btn_fs)
	_resize_top_icon_button(_btn_settings, 98.0 if compact else 110.0, btn_fs)


func _resize_top_icon_button(btn: Button, width: float, font_size: int) -> void:
	if not is_instance_valid(btn):
		return
	btn.custom_minimum_size = Vector2(width, 38.0)
	var lbl: Label = btn.find_child("BtnLabel", true, false) as Label
	if is_instance_valid(lbl):
		lbl.add_theme_font_size_override("font_size", font_size)


func _create_styled_button(label_text: String, min_sz: Vector2, is_primary: bool) -> Button:
	var btn: Button = Button.new()
	btn.text = label_text
	btn.custom_minimum_size = min_sz
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", 16 if is_primary else 13)

	if is_primary:
		btn.add_theme_stylebox_override("normal", _make_panel_style(COL_AMBER, COL_GOLD, 1, 0, COL_AMBER))
		btn.add_theme_stylebox_override("hover", _make_panel_style(COL_AMBER_HOT, COL_GOLD, 2, 0, COL_GOLD))
		btn.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.74, 0.36, 0.09, 1.0), COL_GOLD, 1, 0, COL_AMBER))
		btn.add_theme_stylebox_override("disabled", _make_panel_style(Color(0.20, 0.22, 0.20, 0.72), COL_BORDER, 1, 0, COL_BORDER))
		btn.add_theme_color_override("font_color", Color(0.05, 0.06, 0.05, 1.0))
		btn.add_theme_color_override("font_hover_color", Color(0.04, 0.05, 0.04, 1.0))
		btn.add_theme_color_override("font_pressed_color", COL_TEXT)
		btn.add_theme_color_override("font_disabled_color", COL_TEXT_DIM)
	else:
		btn.add_theme_stylebox_override("normal", _make_panel_style(COL_BG_SLATE, COL_BORDER, 1, 0, COL_BORDER))
		btn.add_theme_stylebox_override("hover", _make_panel_style(Color(0.14, 0.17, 0.15, 0.92), COL_AMBER, 1, 0, COL_AMBER))
		btn.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.22, 0.15, 0.08, 0.94), COL_GOLD, 1, 0, COL_GOLD))
		btn.add_theme_stylebox_override("disabled", _make_panel_style(Color(0.06, 0.09, 0.07, 0.60), Color(0.24, 0.82, 0.48, 0.40), 1, 0, COL_EMERALD))
		btn.add_theme_color_override("font_color", COL_TEXT)
		btn.add_theme_color_override("font_hover_color", COL_GOLD)
		btn.add_theme_color_override("font_disabled_color", COL_EMERALD)
	return btn


func _create_sandbox_button(label_text: String, min_sz: Vector2) -> Button:
	var btn: Button = Button.new()
	btn.text = label_text
	btn.custom_minimum_size = min_sz
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", 14)
	btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.08, 0.20, 0.13, 0.92), COL_EMERALD, 1, 3, COL_EMERALD))
	btn.add_theme_stylebox_override("hover", _make_panel_style(Color(0.12, 0.30, 0.19, 0.96), COL_GOLD, 2, 3, COL_GOLD))
	btn.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.06, 0.16, 0.10, 0.96), COL_EMERALD, 1, 3, COL_EMERALD))
	btn.add_theme_color_override("font_color", COL_TEXT)
	btn.add_theme_color_override("font_hover_color", COL_GOLD)
	btn.add_theme_color_override("font_pressed_color", COL_EMERALD)
	return btn


func _create_icon_button(icon_key: String, label_text: String, min_sz: Vector2) -> Button:
	var btn: Button = Button.new()
	btn.text = ""
	btn.custom_minimum_size = min_sz
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_stylebox_override("normal", _make_panel_style(COL_BG_SLATE, COL_BORDER, 1, 0, COL_BORDER))
	btn.add_theme_stylebox_override("hover", _make_panel_style(Color(0.14, 0.17, 0.15, 0.92), COL_AMBER, 1, 0, COL_AMBER))
	btn.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.24, 0.16, 0.08, 0.95), COL_GOLD, 1, 0, COL_GOLD))

	var row: HBoxContainer = HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	btn.add_child(row)

	var glyph: VectorGlyphView = VectorGlyphView.new()
	glyph.name = "IconGlyph"
	glyph.icon_name = icon_key
	glyph.icon_color = COL_TEXT
	var is_compact_icon: bool = (icon_key == "settings" or icon_key == "layout" or icon_key == "download")
	glyph.custom_minimum_size = Vector2(18.0 if is_compact_icon else 28.0, 20.0 if is_compact_icon else 22.0)
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(glyph)

	var lbl: Label = Label.new()
	lbl.name = "BtnLabel"
	lbl.text = label_text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", COL_TEXT)
	row.add_child(lbl)
	return btn


func _style_toggle_button(btn: Button, is_active: bool) -> void:
	if not is_instance_valid(btn):
		return
	var bg: Color = Color(0.24, 0.15, 0.07, 0.92) if is_active else Color(0.06, 0.08, 0.07, 0.78)
	var bd: Color = COL_AMBER if is_active else COL_BORDER
	btn.add_theme_stylebox_override("normal", _make_panel_style(bg, bd, 2 if is_active else 1, 3 if is_active else 0, COL_AMBER))
	btn.add_theme_stylebox_override("hover", _make_panel_style(Color(0.28, 0.18, 0.09, 0.94), COL_GOLD, 2, 3 if is_active else 0, COL_GOLD))
	var glyph: VectorGlyphView = btn.find_child("IconGlyph", true, false) as VectorGlyphView
	if is_instance_valid(glyph):
		glyph.icon_color = COL_GOLD if is_active else COL_TEXT_DIM
		glyph.queue_redraw()
	var lbl: Label = btn.find_child("BtnLabel", true, false) as Label
	if is_instance_valid(lbl):
		lbl.add_theme_color_override("font_color", COL_TEXT if is_active else COL_TEXT_DIM)


func _make_panel_style(bg: Color, border: Color, bw: int, left_accent_w: int, left_col: Color) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_top = bw
	sb.border_width_right = bw
	sb.border_width_bottom = bw
	sb.border_width_left = maxi(bw, left_accent_w)
	if left_accent_w > bw:
		sb.border_color = left_col
	sb.corner_radius_top_left = 2
	sb.corner_radius_top_right = 2
	sb.corner_radius_bottom_left = 2
	sb.corner_radius_bottom_right = 2
	return sb


func _make_pill_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.content_margin_left = 9.0
	sb.content_margin_right = 9.0
	sb.content_margin_top = 3.0
	sb.content_margin_bottom = 3.0
	sb.corner_radius_top_left = 2
	sb.corner_radius_top_right = 2
	sb.corner_radius_bottom_left = 2
	sb.corner_radius_bottom_right = 2
	return sb


func _sync_initial_selection() -> void:
	var cs: Node = _state()
	if cs != null and "current_chapter_id" in cs:
		var cid: String = str(cs.get("current_chapter_id"))
		if GameConstants.CHAPTER_IDS.has(cid):
			_selected_chapter_id = cid


func _find_meta(chapter_id: String) -> Dictionary:
	for meta in TIMELINE_META:
		if str(meta.get("id", "")) == chapter_id:
			return meta
	return TIMELINE_META[0]


func _resolve_chapter_display(chapter_id: String, fallback_meta: Dictionary) -> Dictionary:
	var cat: Node = _catalog()
	if cat != null and cat.has_method("get_chapter"):
		var raw: Variant = cat.call("get_chapter", chapter_id)
		if raw is Dictionary and not (raw as Dictionary).is_empty():
			return raw as Dictionary
	return {
		"chapter_id": chapter_id,
		"date_label": fallback_meta.get("date", ""),
		"location_label": fallback_meta.get("location", ""),
		"title": fallback_meta.get("title", ""),
		"subtitle": fallback_meta.get("synopsis", ""),
		"briefing_paragraphs": [fallback_meta.get("synopsis", "")],
	}


func _is_chapter_unlocked(chapter_id: String) -> bool:
	var cs: Node = _state()
	if cs != null and cs.has_method("is_chapter_unlocked"):
		return bool(cs.call("is_chapter_unlocked", chapter_id))
	return chapter_id == GameConstants.CHAPTER_IDS[0]


func _eb() -> Node:
	if not is_instance_valid(_cached_eb) and is_inside_tree():
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_eb = tree.root.get_node_or_null("EventBus")
	return _cached_eb if is_instance_valid(_cached_eb) else null


func _dlc() -> Node:
	if not is_instance_valid(_cached_dlc) and is_inside_tree():
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_dlc = tree.root.get_node_or_null("DLCManager")
	return _cached_dlc if is_instance_valid(_cached_dlc) else null


func _catalog() -> Node:
	if not is_instance_valid(_cached_catalog) and is_inside_tree():
		_cached_catalog = get_node_or_null("/root/DataCatalog")
	return _cached_catalog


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
