class_name BriefingCinematicUI
extends Control

# AAA Battlefield 6 Pre-Mission Tactical Briefing Dossier & After-Action Report Overlay.
# 100% zero emoji/dingbat -- crisp geometric vector icons + VectorIconDrawer.
# Safe-area compliant across 1280x720 (16:9) and iPhone 19.5:9 Dynamic Island viewports.

signal briefing_confirmed(chapter_id: String)
signal back_to_menu_requested()
signal reload_checkpoint_requested()
signal watch_motion_briefing_requested(chapter_id: String)

const KEY_ART_PATH: String = "res://assets/textures/key_art_banner.png"
const MIN_SAFE_PAD_X: float = 32.0
const MIN_SAFE_PAD_Y: float = 18.0

const COL_BG_SLATE: Color = Color(0.06, 0.08, 0.07, 0.90)
const COL_BG_DARK: Color = Color(0.04, 0.06, 0.05, 0.94)
const COL_AMBER: Color = Color(0.92, 0.48, 0.14, 1.0)
const COL_AMBER_HOT: Color = Color(0.98, 0.58, 0.18, 1.0)
const COL_GOLD: Color = Color(0.98, 0.78, 0.24, 1.0)
const COL_OLIVE: Color = Color(0.30, 0.40, 0.22, 1.0)
const COL_EMERALD: Color = Color(0.24, 0.82, 0.48, 1.0)
const COL_CRIMSON: Color = Color(0.90, 0.24, 0.22, 1.0)
const COL_TEXT: Color = Color(0.94, 0.92, 0.87, 1.0)
const COL_TEXT_DIM: Color = Color(0.74, 0.76, 0.71, 0.86)
const COL_BORDER: Color = Color(0.56, 0.62, 0.56, 0.38)


class DossierFrameOverlay extends Control:
	func _draw() -> void:
		var vp: Vector2 = size
		if vp.x <= 2.0 or vp.y <= 2.0:
			return
		draw_rect(Rect2(Vector2.ZERO, vp), Color(0.03, 0.05, 0.04, 0.78), true)
		# Subtle tactical grid hairlines
		var grid_col: Color = Color(0.45, 0.54, 0.46, 0.05)
		var step: float = 48.0
		var x: float = 0.0
		while x < vp.x:
			draw_line(Vector2(x, 0.0), Vector2(x, vp.y), grid_col, 1.0)
			x += step
		var y: float = 0.0
		while y < vp.y:
			draw_line(Vector2(0.0, y), Vector2(vp.x, y), grid_col, 1.0)
			y += step


class RankMedallion extends Control:
	var rank_letter: String = "S"
	var is_victory: bool = true

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.46
		var font: Font = ThemeDB.fallback_font
		if font == null or r <= 4.0:
			return

		var col: Color = Color(0.90, 0.24, 0.22, 1.0)
		if is_victory:
			if rank_letter == "S":
				col = Color(0.98, 0.78, 0.24, 1.0)
			elif rank_letter == "A":
				col = Color(0.24, 0.82, 0.48, 1.0)
			else:
				col = Color(0.92, 0.48, 0.14, 1.0)

		# Hexagonal / military shield medallion polygon
		var pts: PackedVector2Array = PackedVector2Array([
			c + Vector2(0.0, -r),
			c + Vector2(r * 0.86, -r * 0.48),
			c + Vector2(r * 0.86, r * 0.42),
			c + Vector2(0.0, r),
			c + Vector2(-r * 0.86, r * 0.42),
			c + Vector2(-r * 0.86, -r * 0.48),
		])
		draw_polygon(pts, PackedColorArray([Color(col.r, col.g, col.b, 0.18)]))
		var outline: PackedVector2Array = pts.duplicate()
		outline.append(pts[0])
		draw_polyline(outline, col, 2.6, true)

		if is_victory:
			VectorIconDrawer.draw_icon(self, "star", c + Vector2(0.0, -r * 0.50), r * 0.34, col, 1.5)
			var fsize: int = maxi(26, int(round(r * 0.82)))
			var tsz: Vector2 = font.get_string_size(rank_letter, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
			draw_string(font, Vector2(c.x - tsz.x * 0.5, c.y + tsz.y * 0.34), rank_letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)
		else:
			# Geometric fallen cross emblem
			var arm: float = r * 0.42
			draw_line(c + Vector2(-arm, -arm), c + Vector2(arm, arm), col, 4.0, true)
			draw_line(c + Vector2(arm, -arm), c + Vector2(-arm, arm), col, 4.0, true)


var _current_chapter_id: String = "ch01_xa_mat_1977"
var _next_chapter_id: String = ""
var _has_motion_briefing: bool = false

var _margin_root: MarginContainer = null
var _briefing_root: PanelContainer = null
var _aar_root: PanelContainer = null

# Briefing UI References
var _lbl_brief_date: Label = null
var _lbl_brief_location: Label = null
var _lbl_brief_title: Label = null
var _lbl_brief_subtitle: Label = null
var _brief_paragraphs_box: VBoxContainer = null
var _lbl_player_loadout_tag: Label = null
var _btn_watch_motion: Button = null

# After-Action UI References
var _aar_top_accent: ColorRect = null
var _lbl_aar_header: Label = null
var _lbl_aar_chapter: Label = null
var _lbl_aar_reason: Label = null
var _rank_medallion: RankMedallion = null
var _lbl_stat_score: Label = null
var _lbl_stat_kills: Label = null
var _lbl_stat_headshots: Label = null
var _lbl_stat_revives: Label = null
var _lbl_stat_destructibles: Label = null
var _lbl_stat_time: Label = null
var _btn_reload_checkpoint: Button = null
var _btn_next_chapter: Button = null

var _cached_eb: Node = null
var _cached_catalog: Node = null
var _cached_state: Node = null
var _cached_audio: Node = null


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	name = "BriefingCinematicUI"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	_build_ui()
	_apply_safe_margins()
	resized.connect(_apply_safe_margins)


func _input(event: InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventMouseMotion) and event.device == InputEvent.DEVICE_ID_EMULATION:
		return


func get_reload_checkpoint_button() -> Button:
	return _btn_reload_checkpoint


func get_watch_briefing_button() -> Button:
	return _btn_watch_motion


func has_motion_briefing() -> bool:
	return _has_motion_briefing


func show_briefing(chapter_data: Dictionary) -> void:
	_current_chapter_id = str(chapter_data.get("chapter_id", "ch01_xa_mat_1977"))
	var ch_num: int = int(chapter_data.get("chapter_number", 1))
	var date_str: String = str(chapter_data.get("date_label", "24/09/1977"))
	var loc_str: String = str(chapter_data.get("location_label", "BIÊN GIỚI TÂY NAM"))
	var title_str: String = str(chapter_data.get("title", "MỆNH LỆNH TÁC CHIẾN"))
	var sub_str: String = str(chapter_data.get("subtitle", ""))

	if is_instance_valid(_lbl_brief_date):
		_lbl_brief_date.text = date_str
	if is_instance_valid(_lbl_brief_location):
		_lbl_brief_location.text = loc_str
	if is_instance_valid(_lbl_brief_title):
		_lbl_brief_title.text = "CHƯƠNG %02d — %s" % [ch_num, title_str]
	if is_instance_valid(_lbl_brief_subtitle):
		_lbl_brief_subtitle.text = sub_str
		_lbl_brief_subtitle.visible = not sub_str.is_empty()

	# Rebuild briefing paragraphs cleanly
	if is_instance_valid(_brief_paragraphs_box):
		for child in _brief_paragraphs_box.get_children():
			child.queue_free()
		var paras: Array = []
		var raw_p: Variant = chapter_data.get("briefing_paragraphs", [])
		if raw_p is Array and not (raw_p as Array).is_empty():
			paras = raw_p as Array
		else:
			var fallback_b: String = str(chapter_data.get("briefing", chapter_data.get("synopsis", sub_str)))
			if not fallback_b.is_empty():
				paras = [fallback_b]

		for p_item in paras:
			var p_lbl: Label = Label.new()
			p_lbl.text = str(p_item)
			p_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			p_lbl.add_theme_font_size_override("font_size", 14)
			p_lbl.add_theme_color_override("font_color", COL_TEXT)
			_brief_paragraphs_box.add_child(p_lbl)

	# Sync QUAN-31 weapon badge from CampaignState
	var prim: String = "AKM"
	var sec: String = "B41"
	var cs: Node = _state()
	if cs != null:
		var pv: Variant = cs.get("selected_primary_weapon")
		if pv != null and not str(pv).is_empty():
			prim = str(pv).to_upper()
		var sv: Variant = cs.get("selected_secondary_weapon")
		if sv != null and not str(sv).is_empty():
			sec = str(sv).to_upper()
	if is_instance_valid(_lbl_player_loadout_tag):
		_lbl_player_loadout_tag.text = "Xung kích // %s + %s" % [prim, sec]

	_has_motion_briefing = _detect_motion_briefing(chapter_data, _current_chapter_id)
	if is_instance_valid(_btn_watch_motion):
		_btn_watch_motion.visible = _has_motion_briefing

	if is_instance_valid(_briefing_root):
		_briefing_root.visible = true
	if is_instance_valid(_aar_root):
		_aar_root.visible = false

	visible = true
	_apply_safe_margins()


func show_after_action(victory: bool, chapter_data: Dictionary, stats: Dictionary, reason: String = "") -> void:
	_current_chapter_id = str(chapter_data.get("chapter_id", stats.get("chapter_id", "ch01_xa_mat_1977")))
	_next_chapter_id = ""
	var cat: Node = _catalog()
	if cat != null and cat.has_method("get_next_chapter_id"):
		_next_chapter_id = str(cat.call("get_next_chapter_id", _current_chapter_id))

	var ch_num: int = int(chapter_data.get("chapter_number", 1))
	var date_str: String = str(chapter_data.get("date_label", ""))
	var title_str: String = str(chapter_data.get("title", "CHIẾN DỊCH TÂY NAM"))
	var rank_str: String = str(stats.get("rank", "B"))
	var score_val: int = int(stats.get("score", 0))
	var kills_val: int = int(stats.get("kills", 0))
	var hs_val: int = int(stats.get("headshots", 0))
	var revives_val: int = int(stats.get("revives", stats.get("squad_revives", 0)))
	var destr_val: int = int(stats.get("destructibles", stats.get("destructibles_breached", 0)))
	var time_sec: float = float(stats.get("time_sec", stats.get("elapsed_sec", 0.0)))

	if is_instance_valid(_aar_top_accent):
		_aar_top_accent.color = COL_EMERALD if victory else COL_CRIMSON
	if is_instance_valid(_lbl_aar_header):
		_lbl_aar_header.text = "HOÀN THÀNH NHIỆM VỤ" if victory else "TIỂU ĐỘI HY SINH"
		_lbl_aar_header.add_theme_color_override("font_color", COL_GOLD if victory else COL_CRIMSON)
	if is_instance_valid(_lbl_aar_chapter):
		_lbl_aar_chapter.text = "CHƯƠNG %02d — %s  |  %s" % [ch_num, title_str, date_str]
	if is_instance_valid(_lbl_aar_reason):
		if victory:
			_lbl_aar_reason.text = "Tiểu đội 3 'Bão Lửa' đã xuất sắc hoàn thành mục tiêu chiến dịch và giữ vững thế chủ động trên mặt trận Tây Nam."
			_lbl_aar_reason.add_theme_color_override("font_color", COL_TEXT_DIM)
		else:
			_lbl_aar_reason.text = reason if not reason.is_empty() else "Tiểu đội 3 đã mất khả năng chiến đấu. Tái tổ chức đội hình và triển khai lại."
			_lbl_aar_reason.add_theme_color_override("font_color", Color(0.96, 0.64, 0.62, 1.0))

	if is_instance_valid(_rank_medallion):
		_rank_medallion.is_victory = victory
		_rank_medallion.rank_letter = rank_str if victory else "X"
		_rank_medallion.queue_redraw()

	if is_instance_valid(_lbl_stat_score):
		_lbl_stat_score.text = str(score_val)
	if is_instance_valid(_lbl_stat_kills):
		_lbl_stat_kills.text = str(kills_val)
	if is_instance_valid(_lbl_stat_headshots):
		_lbl_stat_headshots.text = str(hs_val)
	if is_instance_valid(_lbl_stat_revives):
		_lbl_stat_revives.text = str(revives_val)
	if is_instance_valid(_lbl_stat_destructibles):
		_lbl_stat_destructibles.text = str(destr_val)
	if is_instance_valid(_lbl_stat_time):
		_lbl_stat_time.text = _format_time(time_sec)

	if is_instance_valid(_btn_reload_checkpoint):
		var can_reload_cp: bool = false
		if not victory:
			var cs: Node = _state()
			if cs != null and cs.has_method("has_active_checkpoint"):
				can_reload_cp = bool(cs.call("has_active_checkpoint", _current_chapter_id))
		_btn_reload_checkpoint.visible = can_reload_cp

	if is_instance_valid(_btn_next_chapter):
		_btn_next_chapter.visible = (victory and not _next_chapter_id.is_empty())

	if is_instance_valid(_briefing_root):
		_briefing_root.visible = false
	if is_instance_valid(_aar_root):
		_aar_root.visible = true

	visible = true
	_apply_safe_margins()


func hide_overlay() -> void:
	visible = false


# ==============================================================================
# UI CONSTRUCTION
# ==============================================================================

func _build_ui() -> void:
	# Dimmed Key Art Background
	var bg_tex: TextureRect = TextureRect.new()
	bg_tex.name = "DimmedKeyArt"
	bg_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg_tex.modulate = Color(0.42, 0.44, 0.42, 1.0)
	bg_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(KEY_ART_PATH):
		bg_tex.texture = load(KEY_ART_PATH) as Texture2D
	add_child(bg_tex)

	var frame_scrim: DossierFrameOverlay = DossierFrameOverlay.new()
	frame_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame_scrim)

	_margin_root = MarginContainer.new()
	_margin_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_margin_root)

	var center_box: CenterContainer = CenterContainer.new()
	center_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_margin_root.add_child(center_box)

	_build_briefing_panel(center_box)
	_build_after_action_panel(center_box)


func _build_briefing_panel(parent: Control) -> void:
	_briefing_root = PanelContainer.new()
	_briefing_root.name = "BriefingDossierPanel"
	_briefing_root.custom_minimum_size = Vector2(880.0, 540.0)
	_briefing_root.add_theme_stylebox_override("panel", _make_panel_style(COL_BG_SLATE, COL_BORDER, 1, 0))
	parent.add_child(_briefing_root)

	var root_v: VBoxContainer = VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 0)
	_briefing_root.add_child(root_v)

	# Classification Top Strip
	var class_strip: PanelContainer = PanelContainer.new()
	class_strip.add_theme_stylebox_override("panel", _make_flat_box(Color(0.14, 0.17, 0.11, 0.96), COL_AMBER, 3))
	root_v.add_child(class_strip)

	var strip_m: MarginContainer = MarginContainer.new()
	strip_m.add_theme_constant_override("margin_left", 20)
	strip_m.add_theme_constant_override("margin_right", 20)
	strip_m.add_theme_constant_override("margin_top", 8)
	strip_m.add_theme_constant_override("margin_bottom", 8)
	class_strip.add_child(strip_m)

	var strip_row: HBoxContainer = HBoxContainer.new()
	strip_m.add_child(strip_row)

	var lbl_cls_l: Label = Label.new()
	lbl_cls_l.text = "MỆNH LỆNH TÁC CHIẾN — TRUNG ĐOÀN 201"
	lbl_cls_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_cls_l.add_theme_font_size_override("font_size", 13)
	lbl_cls_l.add_theme_color_override("font_color", COL_GOLD)
	strip_row.add_child(lbl_cls_l)

	var lbl_cls_r: Label = Label.new()
	lbl_cls_r.text = "MẬT  //  HỒ SƠ CHIẾN DỊCH 1977–1979"
	lbl_cls_r.add_theme_font_size_override("font_size", 12)
	lbl_cls_r.add_theme_color_override("font_color", COL_TEXT_DIM)
	strip_row.add_child(lbl_cls_r)

	# Body Content Margin
	var body_m: MarginContainer = MarginContainer.new()
	body_m.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_m.add_theme_constant_override("margin_left", 24)
	body_m.add_theme_constant_override("margin_right", 24)
	body_m.add_theme_constant_override("margin_top", 18)
	body_m.add_theme_constant_override("margin_bottom", 18)
	root_v.add_child(body_m)

	var body_v: VBoxContainer = VBoxContainer.new()
	body_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_v.add_theme_constant_override("separation", 12)
	body_m.add_child(body_v)

	# Historical Date & Location Stamp Row
	var stamp_row: HBoxContainer = HBoxContainer.new()
	stamp_row.add_theme_constant_override("separation", 14)
	body_v.add_child(stamp_row)

	var date_box: PanelContainer = PanelContainer.new()
	date_box.add_theme_stylebox_override("panel", _make_pill_style(Color(0.92, 0.48, 0.14, 0.22), COL_AMBER))
	stamp_row.add_child(date_box)
	_lbl_brief_date = Label.new()
	_lbl_brief_date.text = "24/09/1977"
	_lbl_brief_date.add_theme_font_size_override("font_size", 16)
	_lbl_brief_date.add_theme_color_override("font_color", COL_GOLD)
	date_box.add_child(_lbl_brief_date)

	_lbl_brief_location = Label.new()
	_lbl_brief_location.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_brief_location.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_brief_location.add_theme_font_size_override("font_size", 14)
	_lbl_brief_location.add_theme_color_override("font_color", COL_AMBER)
	stamp_row.add_child(_lbl_brief_location)

	# Chapter Title & Subtitle
	_lbl_brief_title = Label.new()
	_lbl_brief_title.add_theme_font_size_override("font_size", 26)
	_lbl_brief_title.add_theme_color_override("font_color", COL_TEXT)
	body_v.add_child(_lbl_brief_title)

	_lbl_brief_subtitle = Label.new()
	_lbl_brief_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_brief_subtitle.add_theme_font_size_override("font_size", 14)
	_lbl_brief_subtitle.add_theme_color_override("font_color", COL_TEXT_DIM)
	body_v.add_child(_lbl_brief_subtitle)

	# Scrollable Briefing Paragraphs Box
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0.0, 145.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body_v.add_child(scroll)

	_brief_paragraphs_box = VBoxContainer.new()
	_brief_paragraphs_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_brief_paragraphs_box.add_theme_constant_override("separation", 10)
	scroll.add_child(_brief_paragraphs_box)

	# Tieu Doi 3 Squad Roster Strip
	var squad_hdr: Label = Label.new()
	squad_hdr.text = "BIÊN CHẾ TIỂU ĐỘI 3 'BÃO LỬA'"
	squad_hdr.add_theme_font_size_override("font_size", 11)
	squad_hdr.add_theme_color_override("font_color", COL_AMBER)
	body_v.add_child(squad_hdr)

	var squad_row: HBoxContainer = HBoxContainer.new()
	squad_row.add_theme_constant_override("separation", 10)
	body_v.add_child(squad_row)

	var card_quan: Dictionary = _create_squad_badge("QUÂN-31", "Hạ sĩ Trần Minh Quân", "Xung kích // AKM + B41", COL_GOLD)
	_lbl_player_loadout_tag = card_quan.get("role_lbl") as Label
	squad_row.add_child(card_quan.get("node") as Control)
	squad_row.add_child(_create_squad_badge("HÙNG-30", "Trung sĩ Lê Văn Hùng", "Tiểu đội trưởng // AKM", COL_EMERALD).get("node") as Control)
	squad_row.add_child(_create_squad_badge("NAM-32", "Binh nhất Nguyễn Hoàng Nam", "Hỏa lực chế áp // RPD", COL_EMERALD).get("node") as Control)
	squad_row.add_child(_create_squad_badge("DŨNG-33", "Binh nhất Phạm Đức Dũng", "Công binh - Quân y // B41", COL_EMERALD).get("node") as Control)

	# Bottom Buttons Row
	var btn_row: HBoxContainer = HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 14)
	body_v.add_child(btn_row)

	var btn_back: Button = _create_button("QUAY LẠI", Vector2(170.0, 44.0), false)
	btn_back.pressed.connect(_on_back_pressed)
	btn_row.add_child(btn_back)

	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_row.add_child(spacer)

	_btn_watch_motion = _create_button("XEM TÓM LƯỢC ĐIỆN ẢNH", Vector2(226.0, 44.0), false)
	_btn_watch_motion.name = "BtnWatchMotionBriefing"
	_btn_watch_motion.visible = false
	_btn_watch_motion.pressed.connect(_on_watch_motion_briefing_pressed)
	btn_row.add_child(_btn_watch_motion)

	var btn_confirm: Button = _create_button("TRIỂN KHAI NGAY", Vector2(230.0, 44.0), true)
	btn_confirm.pressed.connect(_on_deploy_confirmed)
	btn_row.add_child(btn_confirm)


func _build_after_action_panel(parent: Control) -> void:
	_aar_root = PanelContainer.new()
	_aar_root.name = "AfterActionPanel"
	_aar_root.custom_minimum_size = Vector2(820.0, 500.0)
	_aar_root.add_theme_stylebox_override("panel", _make_panel_style(COL_BG_SLATE, COL_BORDER, 1, 0))
	_aar_root.visible = false
	parent.add_child(_aar_root)

	var root_v: VBoxContainer = VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 0)
	_aar_root.add_child(root_v)

	_aar_top_accent = ColorRect.new()
	_aar_top_accent.custom_minimum_size = Vector2(0.0, 5.0)
	_aar_top_accent.color = COL_EMERALD
	root_v.add_child(_aar_top_accent)

	var pad: MarginContainer = MarginContainer.new()
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 28)
	pad.add_theme_constant_override("margin_right", 28)
	pad.add_theme_constant_override("margin_top", 22)
	pad.add_theme_constant_override("margin_bottom", 22)
	root_v.add_child(pad)

	var body_v: VBoxContainer = VBoxContainer.new()
	body_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_v.add_theme_constant_override("separation", 18)
	pad.add_child(body_v)

	# Header + Rank Medallion Row
	var hdr_row: HBoxContainer = HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 20)
	body_v.add_child(hdr_row)

	var hdr_left: VBoxContainer = VBoxContainer.new()
	hdr_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr_left.add_theme_constant_override("separation", 6)
	hdr_row.add_child(hdr_left)

	var tag: Label = Label.new()
	tag.text = "BÁO CÁO TỔNG KẾT TRẬN ĐÁNH  //  TIỂU ĐỘI 3 BÃO LỬA"
	tag.add_theme_font_size_override("font_size", 11)
	tag.add_theme_color_override("font_color", COL_AMBER)
	hdr_left.add_child(tag)

	_lbl_aar_header = Label.new()
	_lbl_aar_header.text = "HOÀN THÀNH NHIỆM VỤ"
	_lbl_aar_header.add_theme_font_size_override("font_size", 30)
	_lbl_aar_header.add_theme_color_override("font_color", COL_GOLD)
	hdr_left.add_child(_lbl_aar_header)

	_lbl_aar_chapter = Label.new()
	_lbl_aar_chapter.add_theme_font_size_override("font_size", 14)
	_lbl_aar_chapter.add_theme_color_override("font_color", COL_TEXT)
	hdr_left.add_child(_lbl_aar_chapter)

	_lbl_aar_reason = Label.new()
	_lbl_aar_reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_aar_reason.add_theme_font_size_override("font_size", 13)
	_lbl_aar_reason.add_theme_color_override("font_color", COL_TEXT_DIM)
	hdr_left.add_child(_lbl_aar_reason)

	_rank_medallion = RankMedallion.new()
	_rank_medallion.custom_minimum_size = Vector2(116.0, 116.0)
	hdr_row.add_child(_rank_medallion)

	# 3x2 Telemetry Stats Grid
	var stats_grid: GridContainer = GridContainer.new()
	stats_grid.columns = 3
	stats_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stats_grid.add_theme_constant_override("h_separation", 12)
	stats_grid.add_theme_constant_override("v_separation", 12)
	body_v.add_child(stats_grid)

	_lbl_stat_score = _add_stat_tile(stats_grid, "ĐIỂM CHIẾN CÔNG", COL_GOLD)
	_lbl_stat_kills = _add_stat_tile(stats_grid, "ĐỊCH TIÊU DIỆT", COL_AMBER)
	_lbl_stat_headshots = _add_stat_tile(stats_grid, "BẮN TRÚNG ĐẦU", COL_GOLD)
	_lbl_stat_revives = _add_stat_tile(stats_grid, "ĐỒNG ĐỘI ĐÃ CỨU", COL_EMERALD)
	_lbl_stat_destructibles = _add_stat_tile(stats_grid, "CÔNG SỰ PHÁ HỦY", COL_AMBER)
	_lbl_stat_time = _add_stat_tile(stats_grid, "THỜI GIAN", COL_TEXT)

	# Action Buttons Row
	var act_row: HBoxContainer = HBoxContainer.new()
	act_row.alignment = BoxContainer.ALIGNMENT_END
	act_row.add_theme_constant_override("separation", 12)
	body_v.add_child(act_row)

	var btn_menu: Button = _create_button("VỀ MENU CHÍNH", Vector2(180.0, 44.0), false)
	btn_menu.pressed.connect(_on_return_menu_pressed)
	act_row.add_child(btn_menu)

	var btn_restart: Button = _create_button("CHƠI LẠI", Vector2(160.0, 44.0), false)
	btn_restart.pressed.connect(_on_restart_pressed)
	act_row.add_child(btn_restart)

	_btn_reload_checkpoint = _create_button("TẢI LẠI CHECKPOINT", Vector2(204.0, 44.0), true)
	_btn_reload_checkpoint.name = "BtnAARReloadCheckpoint"
	_btn_reload_checkpoint.visible = false
	_btn_reload_checkpoint.pressed.connect(_on_reload_checkpoint_pressed)
	act_row.add_child(_btn_reload_checkpoint)

	_btn_next_chapter = _create_button("CHƯƠNG TIẾP THEO", Vector2(220.0, 44.0), true)
	_btn_next_chapter.pressed.connect(_on_next_chapter_pressed)
	act_row.add_child(_btn_next_chapter)


func _create_squad_badge(callsign: String, full_name: String, role_text: String, accent: Color) -> Dictionary:
	var panel: PanelContainer = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _make_panel_style(COL_BG_DARK, accent, 1, 3))

	var m: MarginContainer = MarginContainer.new()
	m.add_theme_constant_override("margin_left", 10)
	m.add_theme_constant_override("margin_right", 8)
	m.add_theme_constant_override("margin_top", 7)
	m.add_theme_constant_override("margin_bottom", 7)
	panel.add_child(m)

	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	m.add_child(v)

	var l_cs: Label = Label.new()
	l_cs.text = callsign
	l_cs.add_theme_font_size_override("font_size", 13)
	l_cs.add_theme_color_override("font_color", accent)
	v.add_child(l_cs)

	var l_nm: Label = Label.new()
	l_nm.text = full_name
	l_nm.clip_text = true
	l_nm.add_theme_font_size_override("font_size", 11)
	l_nm.add_theme_color_override("font_color", COL_TEXT)
	v.add_child(l_nm)

	var l_rl: Label = Label.new()
	l_rl.text = role_text
	l_rl.clip_text = true
	l_rl.add_theme_font_size_override("font_size", 10)
	l_rl.add_theme_color_override("font_color", COL_TEXT_DIM)
	v.add_child(l_rl)

	return {"node": panel, "role_lbl": l_rl}


func _add_stat_tile(grid: GridContainer, title_text: String, val_color: Color) -> Label:
	var tile: PanelContainer = PanelContainer.new()
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tile.add_theme_stylebox_override("panel", _make_panel_style(COL_BG_DARK, COL_BORDER, 1, 3))
	grid.add_child(tile)

	var m: MarginContainer = MarginContainer.new()
	m.add_theme_constant_override("margin_left", 14)
	m.add_theme_constant_override("margin_right", 14)
	m.add_theme_constant_override("margin_top", 10)
	m.add_theme_constant_override("margin_bottom", 10)
	tile.add_child(m)

	var v: VBoxContainer = VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 4)
	m.add_child(v)

	var lbl_t: Label = Label.new()
	lbl_t.text = title_text
	lbl_t.add_theme_font_size_override("font_size", 11)
	lbl_t.add_theme_color_override("font_color", COL_TEXT_DIM)
	v.add_child(lbl_t)

	var lbl_v: Label = Label.new()
	lbl_v.text = "0"
	lbl_v.add_theme_font_size_override("font_size", 24)
	lbl_v.add_theme_color_override("font_color", val_color)
	v.add_child(lbl_v)
	return lbl_v


# ==============================================================================
# BUTTON CALLBACKS
# ==============================================================================

func _on_back_pressed() -> void:
	_play_ui_click()
	hide_overlay()
	back_to_menu_requested.emit()


func _on_deploy_confirmed() -> void:
	_play_ui_click()
	hide_overlay()
	briefing_confirmed.emit(_current_chapter_id)


func _on_watch_motion_briefing_pressed() -> void:
	_play_ui_click()
	hide_overlay()
	watch_motion_briefing_requested.emit(_current_chapter_id)


func _detect_motion_briefing(chapter_data: Dictionary, chapter_id: String) -> bool:
	var mb_v: Variant = chapter_data.get("motion_briefing", null)
	if mb_v is Dictionary and not (mb_v as Dictionary).is_empty():
		return true
	var cat: Node = _catalog()
	if cat != null and cat.has_method("get_chapter_stage_b_manifest"):
		var mf_v: Variant = cat.call("get_chapter_stage_b_manifest", chapter_id)
		if mf_v is Dictionary:
			var mf_mb: Variant = (mf_v as Dictionary).get("motion_briefing", null)
			if mf_mb is Dictionary and not (mf_mb as Dictionary).is_empty():
				return true
	return false


func _on_next_chapter_pressed() -> void:
	_play_ui_click()
	hide_overlay()
	var eb: Node = _eb()
	if eb != null and eb.has_signal("request_next_chapter") and not _next_chapter_id.is_empty():
		eb.emit_signal("request_next_chapter", _next_chapter_id)


func _on_restart_pressed() -> void:
	_play_ui_click()
	hide_overlay()
	var eb: Node = _eb()
	if eb != null and eb.has_signal("request_restart_chapter"):
		eb.emit_signal("request_restart_chapter")


func _on_reload_checkpoint_pressed() -> void:
	_play_ui_click()
	hide_overlay()
	reload_checkpoint_requested.emit()
	var eb: Node = _eb()
	if eb != null and eb.has_signal("request_reload_checkpoint"):
		eb.emit_signal("request_reload_checkpoint")


func _on_return_menu_pressed() -> void:
	_play_ui_click()
	hide_overlay()
	var eb: Node = _eb()
	if eb != null and eb.has_signal("request_return_to_menu"):
		eb.emit_signal("request_return_to_menu")


# ==============================================================================
# LAYOUT, STYLING & AUTOLOAD HELPERS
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
		left_m = clampf(maxf(MIN_SAFE_PAD_X, float(maxi(0, safe_r.position.x - win_p.x)) * sx + 12.0), MIN_SAFE_PAD_X, vp.x * 0.14)
		right_m = clampf(maxf(MIN_SAFE_PAD_X, float(maxi(0, (win_p.x + win_sz.x) - (safe_r.position.x + safe_r.size.x))) * sx + 12.0), MIN_SAFE_PAD_X, vp.x * 0.14)
		top_m = clampf(maxf(MIN_SAFE_PAD_Y, float(maxi(0, safe_r.position.y - win_p.y)) * sy + 8.0), MIN_SAFE_PAD_Y, vp.y * 0.12)
		bot_m = clampf(maxf(MIN_SAFE_PAD_Y, float(maxi(0, (win_p.y + win_sz.y) - (safe_r.position.y + safe_r.size.y))) * sy + 8.0), MIN_SAFE_PAD_Y, vp.y * 0.12)

	_margin_root.add_theme_constant_override("margin_left", int(round(left_m)))
	_margin_root.add_theme_constant_override("margin_right", int(round(right_m)))
	_margin_root.add_theme_constant_override("margin_top", int(round(top_m)))
	_margin_root.add_theme_constant_override("margin_bottom", int(round(bot_m)))

	var avail_w: float = maxf(vp.x - left_m - right_m, 480.0)
	var avail_h: float = maxf(vp.y - top_m - bot_m, 360.0)
	if is_instance_valid(_briefing_root):
		_briefing_root.custom_minimum_size = Vector2(minf(900.0, avail_w), minf(560.0, avail_h))
	if is_instance_valid(_aar_root):
		_aar_root.custom_minimum_size = Vector2(minf(840.0, avail_w), minf(510.0, avail_h))


func _create_button(label_text: String, min_sz: Vector2, is_primary: bool) -> Button:
	var btn: Button = Button.new()
	btn.text = label_text
	btn.custom_minimum_size = min_sz
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", 15 if is_primary else 13)
	if is_primary:
		btn.add_theme_stylebox_override("normal", _make_panel_style(COL_AMBER, COL_GOLD, 1, 0))
		btn.add_theme_stylebox_override("hover", _make_panel_style(COL_AMBER_HOT, COL_GOLD, 2, 0))
		btn.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.74, 0.36, 0.09, 1.0), COL_GOLD, 1, 0))
		btn.add_theme_color_override("font_color", Color(0.05, 0.06, 0.05, 1.0))
		btn.add_theme_color_override("font_hover_color", Color(0.04, 0.05, 0.04, 1.0))
	else:
		btn.add_theme_stylebox_override("normal", _make_panel_style(COL_BG_DARK, COL_BORDER, 1, 0))
		btn.add_theme_stylebox_override("hover", _make_panel_style(Color(0.14, 0.17, 0.15, 0.94), COL_AMBER, 1, 0))
		btn.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.22, 0.15, 0.08, 0.94), COL_GOLD, 1, 0))
		btn.add_theme_color_override("font_color", COL_TEXT)
		btn.add_theme_color_override("font_hover_color", COL_GOLD)
	return btn


func _make_panel_style(bg: Color, border: Color, bw: int, left_w: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_top = bw
	sb.border_width_right = bw
	sb.border_width_bottom = bw
	sb.border_width_left = maxi(bw, left_w)
	sb.corner_radius_top_left = 2
	sb.corner_radius_top_right = 2
	sb.corner_radius_bottom_left = 2
	sb.corner_radius_bottom_right = 2
	return sb


func _make_flat_box(bg: Color, bottom_border: Color, bot_w: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = bottom_border
	sb.border_width_bottom = bot_w
	return sb


func _make_pill_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 4.0
	return sb


func _format_time(total_sec: float) -> String:
	var clamped: int = maxi(0, int(round(total_sec)))
	var mins: int = clamped / 60
	var secs: int = clamped % 60
	return "%02d:%02d" % [mins, secs]


func _eb() -> Node:
	if not is_instance_valid(_cached_eb) and is_inside_tree():
		_cached_eb = get_node_or_null("/root/EventBus")
	return _cached_eb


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
