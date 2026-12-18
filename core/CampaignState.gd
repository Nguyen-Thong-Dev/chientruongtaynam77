extends Node

# Persistent Campaign State & Mobile Player Settings (Autoload: CampaignState)

const SAVE_PATH: String = "user://cttn77_campaign_save.json"
const SAVE_VERSION: int = 4

const HUD_CONTROL_IDS: Array = [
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

const HUD_PRESET_NAMES: Array = [
	"2_finger",
	"3_finger",
	"4_finger_claw",
]

var current_chapter_id: String = "ch01_xa_mat_1977"
var unlocked_chapters: PackedStringArray = PackedStringArray(["ch01_xa_mat_1977"])
var completed_chapters: Dictionary = {} # chapter_id -> {best_score, kills, headshots, revives, destructibles, time_sec, rank}
var selected_primary_weapon: String = GameConstants.WEAPON_AKM
var selected_secondary_weapon: String = GameConstants.WEAPON_B41

# Mobile-First AAA Settings (Pure MilSim Realism -- ADR-0007)
var look_sensitivity: float = 1.0
var ads_sensitivity_scale: float = 0.62
var firing_sensitivity_scale: float = 0.85
var aim_assist_strength: float = 0.75
var gyro_mode: int = GameConstants.GyroMode.OFF
var gyro_sensitivity: float = 1.0
var target_fps: int = GameConstants.TARGET_FPS_HIGH
var master_volume: float = 0.85
var sfx_volume: float = 0.90
var music_volume: float = 0.65
var invert_y: bool = false
var show_touch_controls: bool = true
var graphics_quality: String = GameConstants.GRAPHICS_PRESET_HIGH # "low" | "medium" | "high" | "ultra"
var camera_fov: float = GameConstants.BASE_FOV
var brightness: float = 1.0
var show_fps_counter: bool = false
var difficulty: int = GameConstants.Difficulty.CUU_BINH

# V3.0 / V3.8.0 / V3.10.3 Mobile Combat & Customizable HUD Layout Persistence
var ads_hold_mode: bool = false
var auto_ads_on_fire: bool = true
var show_left_fire_button: bool = true
var show_manual_lean_buttons: bool = true
var lean_hold_mode: bool = false
var hud_preset_name: String = "2_finger"
var hud_layout: Dictionary = {}

# V3.5.0 Modular DLC Preferences
var enable_hd_textures: bool = true
var enable_hq_audio: bool = true

# V3.9.0 Dedicated Mid-Mission Checkpoint Persistence (separate from SAVE_VERSION=4 campaign save)
var active_checkpoint: Dictionary = {}
var _checkpoint_path_override: String = ""


func _ready() -> void:
	ensure_input_map()
	load_progress()
	load_active_checkpoint()
	if hud_layout.is_empty():
		hud_layout = get_default_hud_layout(hud_preset_name)
	apply_runtime_settings()


func ensure_input_map() -> void:
	var key_bindings: Dictionary = {
		"move_forward": KEY_W,
		"move_backward": KEY_S,
		"move_left": KEY_A,
		"move_right": KEY_D,
		"sprint": KEY_SHIFT,
		"crouch": KEY_C,
		"prone": KEY_Z,
		"jump": KEY_SPACE,
		"reload": KEY_R,
		"interact": KEY_F,
		"throw_frag": KEY_G,
		"throw_smoke": KEY_T,
		"grenade_cycle": KEY_T,
		"fire_mode": KEY_V,
		"squad_wheel": KEY_Q,
		"tactical_ping": KEY_Q,
		"bandage": KEY_H,
		"mortar_designator": KEY_B,
		"weapon_1": KEY_1,
		"weapon_2": KEY_2,
		"weapon_3": KEY_3,
		"weapon_4": KEY_4,
		"lean_left": KEY_X,
		"lean_right": KEY_E,
		"inspect_weapon": KEY_I,
		"range_swap_weapon": KEY_U,
		"pause_menu": KEY_ESCAPE,
	}
	for action_name in key_bindings.keys():
		var act: StringName = StringName(action_name)
		if not InputMap.has_action(act):
			InputMap.add_action(act, 0.2)
		if InputMap.action_get_events(act).is_empty():
			var ev: InputEventKey = InputEventKey.new()
			ev.physical_keycode = int(key_bindings[action_name])
			InputMap.action_add_event(act, ev)

	var mouse_bindings: Dictionary = {
		"fire": MOUSE_BUTTON_LEFT,
		"ads": MOUSE_BUTTON_RIGHT,
	}
	for action_name in mouse_bindings.keys():
		var act: StringName = StringName(action_name)
		if not InputMap.has_action(act):
			InputMap.add_action(act, 0.2)
		if InputMap.action_get_events(act).is_empty():
			var mev: InputEventMouseButton = InputEventMouseButton.new()
			mev.button_index = int(mouse_bindings[action_name])
			InputMap.action_add_event(act, mev)


func _normalize_target_fps(raw_fps: int) -> int:
	if raw_fps <= 0:
		return GameConstants.TARGET_FPS_HIGH
	if GameConstants.ALLOWED_TARGET_FPS.has(raw_fps):
		return raw_fps
	if raw_fps < 45:
		return GameConstants.TARGET_FPS_BALANCED
	if raw_fps < 90:
		return GameConstants.TARGET_FPS_HIGH
	return GameConstants.TARGET_FPS_PROMOTION


func get_difficulty_modifiers() -> Dictionary:
	return GameConstants.get_difficulty_modifiers(difficulty)


func get_graphics_profile() -> Dictionary:
	return GameConstants.get_graphics_preset_profile(graphics_quality)


func apply_graphics_preset(preset: String) -> void:
	graphics_quality = GameConstants.normalize_graphics_preset(preset)
	apply_runtime_settings()


func apply_runtime_settings() -> void:
	look_sensitivity = clampf(look_sensitivity, 0.30, 2.50)
	ads_sensitivity_scale = clampf(ads_sensitivity_scale, 0.25, 2.00)
	firing_sensitivity_scale = clampf(firing_sensitivity_scale, 0.25, 2.00)
	aim_assist_strength = clampf(aim_assist_strength, 0.0, 1.0)
	gyro_mode = clampi(gyro_mode, GameConstants.GyroMode.OFF, GameConstants.GyroMode.ALWAYS)
	gyro_sensitivity = clampf(gyro_sensitivity, 0.25, 2.50)
	target_fps = _normalize_target_fps(target_fps)
	graphics_quality = GameConstants.normalize_graphics_preset(graphics_quality)
	camera_fov = clampf(camera_fov, GameConstants.MIN_CAMERA_FOV, GameConstants.MAX_CAMERA_FOV)
	brightness = clampf(brightness, GameConstants.MIN_BRIGHTNESS, GameConstants.MAX_BRIGHTNESS)
	difficulty = clampi(difficulty, GameConstants.Difficulty.CHIEN_SI, GameConstants.Difficulty.THUC_TE)

	Engine.max_fps = clampi(target_fps, 30, 120)

	if is_inside_tree():
		var vp: Viewport = get_viewport()
		if vp != null:
			var prof: Dictionary = GameConstants.get_graphics_preset_profile(graphics_quality)
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			vp.scaling_3d_scale = float(prof.get("render_scale", 1.0))
			var msaa_idx: int = int(prof.get("msaa", 1))
			match msaa_idx:
				0:
					vp.msaa_3d = Viewport.MSAA_DISABLED
				2:
					vp.msaa_3d = Viewport.MSAA_4X
				_:
					vp.msaa_3d = Viewport.MSAA_2X
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if bool(prof.get("fxaa", false)) else Viewport.SCREEN_SPACE_AA_DISABLED

	var tree: SceneTree = get_tree()
	if tree != null and tree.root != null:
		var eb: Node = tree.root.get_node_or_null("EventBus")
		if eb != null:
			if eb.has_signal("graphics_settings_changed"):
				eb.emit_signal("graphics_settings_changed", graphics_quality)
			if eb.has_signal("display_settings_changed"):
				eb.emit_signal("display_settings_changed")
			if eb.has_signal("difficulty_changed"):
				eb.emit_signal("difficulty_changed", difficulty)


func is_chapter_unlocked(chapter_id: String) -> bool:
	if chapter_id == GameConstants.SANDBOX_CHAPTER_ID:
		return true
	if chapter_id == GameConstants.CHAPTER_IDS[0]:
		return true
	return unlocked_chapters.has(chapter_id)


func get_default_hud_layout(preset_name: String = "2_finger") -> Dictionary:
	match preset_name:
		"3_finger":
			return {
				"joystick": _make_hud_cfg(0.12, 0.79, 1.00, 0.85, true),
				"fire_left": _make_hud_cfg(0.12, 0.31, 1.20, 0.92, true),
				"lean_left": _make_hud_cfg(0.23, 0.33, 0.92, 0.84, true),
				"lean_right": _make_hud_cfg(0.31, 0.33, 0.92, 0.84, true),
				"ping": _make_hud_cfg(0.06, 0.48, 0.95, 0.85, true),
				"bandage": _make_hud_cfg(0.16, 0.53, 0.92, 0.85, true),
				"inspect": _make_hud_cfg(0.25, 0.91, 0.88, 0.82, true),
				"fire_mode": _make_hud_cfg(0.32, 0.91, 0.95, 0.85, true),
				"weapon_strip": _make_hud_cfg(0.50, 0.92, 1.00, 0.90, true),
				"revive": _make_hud_cfg(0.50, 0.72, 1.00, 0.95, true),
				"prone": _make_hud_cfg(0.69, 0.91, 0.95, 0.86, true),
				"crouch": _make_hud_cfg(0.78, 0.89, 0.98, 0.88, true),
				"grenade": _make_hud_cfg(0.70, 0.75, 0.96, 0.88, true),
				"ads": _make_hud_cfg(0.79, 0.61, 1.08, 0.92, true),
				"fire": _make_hud_cfg(0.90, 0.82, 0.92, 0.82, true),
				"reload": _make_hud_cfg(0.88, 0.55, 0.95, 0.88, true),
				"jump_vault": _make_hud_cfg(0.95, 0.67, 0.98, 0.88, true),
				"mortar": _make_hud_cfg(0.95, 0.44, 0.95, 0.85, true),
			}
		"4_finger_claw":
			return {
				"joystick": _make_hud_cfg(0.12, 0.79, 1.00, 0.85, true),
				"fire_left": _make_hud_cfg(0.12, 0.31, 1.24, 0.94, true),
				"lean_left": _make_hud_cfg(0.23, 0.33, 0.92, 0.84, true),
				"lean_right": _make_hud_cfg(0.31, 0.33, 0.92, 0.84, true),
				"ping": _make_hud_cfg(0.06, 0.48, 0.95, 0.85, true),
				"bandage": _make_hud_cfg(0.16, 0.53, 0.92, 0.85, true),
				"inspect": _make_hud_cfg(0.25, 0.91, 0.88, 0.82, true),
				"fire_mode": _make_hud_cfg(0.32, 0.91, 0.95, 0.85, true),
				"weapon_strip": _make_hud_cfg(0.50, 0.92, 1.00, 0.90, true),
				"revive": _make_hud_cfg(0.50, 0.72, 1.00, 0.95, true),
				"ads": _make_hud_cfg(0.85, 0.29, 1.15, 0.92, true),
				"reload": _make_hud_cfg(0.75, 0.31, 0.95, 0.88, true),
				"mortar": _make_hud_cfg(0.95, 0.27, 0.92, 0.85, true),
				"jump_vault": _make_hud_cfg(0.94, 0.43, 1.00, 0.88, true),
				"fire": _make_hud_cfg(0.93, 0.60, 0.85, 0.72, true),
				"grenade": _make_hud_cfg(0.93, 0.77, 0.96, 0.88, true),
				"crouch": _make_hud_cfg(0.85, 0.89, 1.00, 0.88, true),
				"prone": _make_hud_cfg(0.75, 0.90, 0.95, 0.86, true),
			}
		_:
			return {
				"joystick": _make_hud_cfg(0.12, 0.78, 1.00, 0.85, true),
				"fire_left": _make_hud_cfg(0.06, 0.54, 0.95, 0.80, true),
				"lean_left": _make_hud_cfg(0.20, 0.36, 0.92, 0.84, true),
				"lean_right": _make_hud_cfg(0.29, 0.36, 0.92, 0.84, true),
				"ping": _make_hud_cfg(0.06, 0.39, 0.95, 0.85, true),
				"bandage": _make_hud_cfg(0.16, 0.54, 0.92, 0.85, true),
				"inspect": _make_hud_cfg(0.25, 0.91, 0.88, 0.82, true),
				"fire_mode": _make_hud_cfg(0.32, 0.91, 0.95, 0.85, true),
				"weapon_strip": _make_hud_cfg(0.50, 0.92, 1.00, 0.90, true),
				"revive": _make_hud_cfg(0.50, 0.72, 1.00, 0.95, true),
				"prone": _make_hud_cfg(0.69, 0.91, 0.95, 0.86, true),
				"crouch": _make_hud_cfg(0.78, 0.89, 0.95, 0.88, true),
				"grenade": _make_hud_cfg(0.70, 0.75, 0.96, 0.88, true),
				"ads": _make_hud_cfg(0.78, 0.62, 1.00, 0.90, true),
				"fire": _make_hud_cfg(0.89, 0.79, 1.05, 0.92, true),
				"reload": _make_hud_cfg(0.87, 0.58, 0.95, 0.88, true),
				"jump_vault": _make_hud_cfg(0.95, 0.65, 0.95, 0.88, true),
				"mortar": _make_hud_cfg(0.95, 0.48, 0.95, 0.85, true),
			}


func get_hud_control_config(ctrl_id: String) -> Dictionary:
	var base_preset: String = hud_preset_name if HUD_PRESET_NAMES.has(hud_preset_name) else "2_finger"
	var defaults: Dictionary = get_default_hud_layout(base_preset)
	var base_cfg: Dictionary = _make_hud_cfg(0.5, 0.5, 1.0, 0.85, true)
	if defaults.has(ctrl_id) and defaults[ctrl_id] is Dictionary:
		base_cfg = (defaults[ctrl_id] as Dictionary).duplicate(true)

	if hud_layout.has(ctrl_id) and hud_layout[ctrl_id] is Dictionary:
		var saved: Dictionary = hud_layout[ctrl_id] as Dictionary
		base_cfg["x"] = clampf(float(saved.get("x", base_cfg["x"])), 0.0, 1.0)
		base_cfg["y"] = clampf(float(saved.get("y", base_cfg["y"])), 0.0, 1.0)
		base_cfg["scale"] = clampf(float(saved.get("scale", base_cfg["scale"])), 0.6, 1.6)
		base_cfg["alpha"] = clampf(float(saved.get("alpha", base_cfg["alpha"])), 0.25, 1.0)
		base_cfg["visible"] = bool(saved.get("visible", base_cfg["visible"]))

	if ctrl_id == "fire_left" and not show_left_fire_button:
		base_cfg["visible"] = false
	if (ctrl_id == "lean_left" or ctrl_id == "lean_right") and not show_manual_lean_buttons:
		base_cfg["visible"] = false
	return base_cfg


func set_hud_control_override(ctrl_id: String, norm_pos: Vector2, scale_val: float, alpha_val: float, vis: bool = true) -> void:
	if ctrl_id.is_empty():
		return
	var cfg: Dictionary = _make_hud_cfg(norm_pos.x, norm_pos.y, scale_val, alpha_val, vis)
	hud_layout[ctrl_id] = cfg
	if ctrl_id == "fire_left":
		show_left_fire_button = vis
	elif ctrl_id == "lean_left" or ctrl_id == "lean_right":
		if vis:
			show_manual_lean_buttons = true
		else:
			var other_id: String = "lean_right" if ctrl_id == "lean_left" else "lean_left"
			var other_vis: bool = show_manual_lean_buttons
			if hud_layout.has(other_id) and hud_layout[other_id] is Dictionary:
				other_vis = bool((hud_layout[other_id] as Dictionary).get("visible", true))
			show_manual_lean_buttons = other_vis
	hud_preset_name = "custom"
	_emit_hud_layout_changed()


func apply_hud_preset(preset_name: String) -> void:
	var resolved: String = preset_name if HUD_PRESET_NAMES.has(preset_name) else "2_finger"
	hud_preset_name = resolved
	hud_layout = get_default_hud_layout(resolved)
	var fire_left_v: Variant = hud_layout.get("fire_left", {})
	if fire_left_v is Dictionary:
		show_left_fire_button = bool((fire_left_v as Dictionary).get("visible", true))
	else:
		show_left_fire_button = true
	var ll_v: Variant = hud_layout.get("lean_left", {})
	var lr_v: Variant = hud_layout.get("lean_right", {})
	var ll_vis: bool = bool((ll_v as Dictionary).get("visible", true)) if (ll_v is Dictionary) else true
	var lr_vis: bool = bool((lr_v as Dictionary).get("visible", true)) if (lr_v is Dictionary) else true
	show_manual_lean_buttons = ll_vis or lr_vis
	_emit_hud_layout_changed()
	save_progress()


func reset_hud_layout() -> void:
	apply_hud_preset("2_finger")


func _make_hud_cfg(nx: float, ny: float, sc: float, al: float, vis: bool) -> Dictionary:
	return {
		"x": clampf(nx, 0.0, 1.0),
		"y": clampf(ny, 0.0, 1.0),
		"scale": clampf(sc, 0.6, 1.6),
		"alpha": clampf(al, 0.25, 1.0),
		"visible": vis,
	}


func _sanitize_hud_layout(raw_layout: Dictionary, fallback_preset: String) -> Dictionary:
	var defaults: Dictionary = get_default_hud_layout(fallback_preset)
	var out: Dictionary = defaults.duplicate(true)
	for key_v in raw_layout.keys():
		var ctrl_id: String = str(key_v)
		var entry_v: Variant = raw_layout[key_v]
		if not (entry_v is Dictionary):
			continue
		var entry: Dictionary = entry_v as Dictionary
		var def_entry: Dictionary = out[ctrl_id] as Dictionary if (out.has(ctrl_id) and out[ctrl_id] is Dictionary) else _make_hud_cfg(0.5, 0.5, 1.0, 0.85, true)
		out[ctrl_id] = _make_hud_cfg(
			float(entry.get("x", def_entry["x"])),
			float(entry.get("y", def_entry["y"])),
			float(entry.get("scale", def_entry["scale"])),
			float(entry.get("alpha", def_entry["alpha"])),
			bool(entry.get("visible", def_entry["visible"]))
		)
	return out


func _emit_hud_layout_changed() -> void:
	var tree: SceneTree = get_tree()
	if tree != null and tree.root != null:
		var eb: Node = tree.root.get_node_or_null("EventBus")
		if eb != null and eb.has_signal("hud_layout_changed"):
			eb.emit_signal("hud_layout_changed")


func unlock_all_chapters() -> void:
	unlocked_chapters = GameConstants.CHAPTER_IDS.duplicate()
	save_progress()


func record_chapter_victory(chapter_id: String, stats: Dictionary) -> void:
	var prev: Dictionary = {}
	if completed_chapters.has(chapter_id) and completed_chapters[chapter_id] is Dictionary:
		prev = completed_chapters[chapter_id]
	var new_score: int = int(stats.get("score", 0))
	var prev_score: int = int(prev.get("score", 0))
	if prev.is_empty() or new_score >= prev_score:
		completed_chapters[chapter_id] = stats.duplicate(true)

	var next_id: String = DataCatalog.get_next_chapter_id(chapter_id)
	if next_id != "" and not unlocked_chapters.has(next_id):
		unlocked_chapters.append(next_id)
	save_progress()


func save_progress() -> bool:
	if hud_layout.is_empty():
		hud_layout = get_default_hud_layout(hud_preset_name)
	look_sensitivity = clampf(look_sensitivity, 0.30, 2.50)
	ads_sensitivity_scale = clampf(ads_sensitivity_scale, 0.25, 2.00)
	firing_sensitivity_scale = clampf(firing_sensitivity_scale, 0.25, 2.00)
	aim_assist_strength = clampf(aim_assist_strength, 0.0, 1.0)
	gyro_mode = clampi(gyro_mode, GameConstants.GyroMode.OFF, GameConstants.GyroMode.ALWAYS)
	gyro_sensitivity = clampf(gyro_sensitivity, 0.25, 2.50)
	target_fps = _normalize_target_fps(target_fps)
	master_volume = clampf(master_volume, 0.0, 1.0)
	sfx_volume = clampf(sfx_volume, 0.0, 1.0)
	music_volume = clampf(music_volume, 0.0, 1.0)
	graphics_quality = GameConstants.normalize_graphics_preset(graphics_quality)
	camera_fov = clampf(camera_fov, GameConstants.MIN_CAMERA_FOV, GameConstants.MAX_CAMERA_FOV)
	brightness = clampf(brightness, GameConstants.MIN_BRIGHTNESS, GameConstants.MAX_BRIGHTNESS)
	difficulty = clampi(difficulty, GameConstants.Difficulty.CHIEN_SI, GameConstants.Difficulty.THUC_TE)
	var payload: Dictionary = {
		"version": SAVE_VERSION,
		"current_chapter_id": current_chapter_id,
		"unlocked_chapters": Array(unlocked_chapters),
		"completed_chapters": completed_chapters,
		"selected_primary_weapon": selected_primary_weapon,
		"selected_secondary_weapon": selected_secondary_weapon,
		"settings": {
			"look_sensitivity": look_sensitivity,
			"ads_sensitivity_scale": ads_sensitivity_scale,
			"firing_sensitivity_scale": firing_sensitivity_scale,
			"aim_assist_strength": aim_assist_strength,
			"gyro_mode": gyro_mode,
			"gyro_sensitivity": gyro_sensitivity,
			"target_fps": target_fps,
			"master_volume": master_volume,
			"sfx_volume": sfx_volume,
			"music_volume": music_volume,
			"invert_y": invert_y,
			"show_touch_controls": show_touch_controls,
			"graphics_quality": graphics_quality,
			"camera_fov": camera_fov,
			"brightness": brightness,
			"show_fps_counter": show_fps_counter,
			"difficulty": difficulty,
			"ads_hold_mode": ads_hold_mode,
			"auto_ads_on_fire": auto_ads_on_fire,
			"show_left_fire_button": show_left_fire_button,
			"show_manual_lean_buttons": show_manual_lean_buttons,
			"lean_hold_mode": lean_hold_mode,
			"hud_preset_name": hud_preset_name,
			"hud_layout": hud_layout,
			"enable_hd_textures": enable_hd_textures,
			"enable_hq_audio": enable_hq_audio,
		},
	}
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()
	return true


func load_progress() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var raw: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (raw is Dictionary):
		return false

	current_chapter_id = str(raw.get("current_chapter_id", GameConstants.CHAPTER_IDS[0]))
	var ul: Variant = raw.get("unlocked_chapters", [])
	if ul is Array and ul.size() > 0:
		unlocked_chapters.clear()
		for item in ul:
			unlocked_chapters.append(str(item))
	if not unlocked_chapters.has(GameConstants.CHAPTER_IDS[0]):
		unlocked_chapters.append(GameConstants.CHAPTER_IDS[0])

	var cc: Variant = raw.get("completed_chapters", {})
	if cc is Dictionary:
		completed_chapters = cc

	selected_primary_weapon = str(raw.get("selected_primary_weapon", GameConstants.WEAPON_AKM))
	selected_secondary_weapon = str(raw.get("selected_secondary_weapon", GameConstants.WEAPON_B41))

	var s: Variant = raw.get("settings", {})
	if s is Dictionary:
		var sd: Dictionary = s as Dictionary
		look_sensitivity = clampf(float(sd.get("look_sensitivity", 1.0)), 0.30, 2.50)
		ads_sensitivity_scale = clampf(float(sd.get("ads_sensitivity_scale", 0.62)), 0.25, 2.00)
		firing_sensitivity_scale = clampf(float(sd.get("firing_sensitivity_scale", 0.85)), 0.25, 2.00)
		aim_assist_strength = clampf(float(sd.get("aim_assist_strength", 0.75)), 0.0, 1.0)
		gyro_mode = clampi(int(sd.get("gyro_mode", GameConstants.GyroMode.OFF)), GameConstants.GyroMode.OFF, GameConstants.GyroMode.ALWAYS)
		gyro_sensitivity = clampf(float(sd.get("gyro_sensitivity", 1.0)), 0.25, 2.50)
		target_fps = _normalize_target_fps(int(sd.get("target_fps", GameConstants.TARGET_FPS_HIGH)))
		master_volume = clampf(float(sd.get("master_volume", 0.85)), 0.0, 1.0)
		sfx_volume = clampf(float(sd.get("sfx_volume", 0.90)), 0.0, 1.0)
		music_volume = clampf(float(sd.get("music_volume", 0.65)), 0.0, 1.0)
		invert_y = bool(sd.get("invert_y", false))
		show_touch_controls = bool(sd.get("show_touch_controls", true))
		graphics_quality = GameConstants.normalize_graphics_preset(str(sd.get("graphics_quality", GameConstants.GRAPHICS_PRESET_HIGH)))
		camera_fov = clampf(float(sd.get("camera_fov", GameConstants.BASE_FOV)), GameConstants.MIN_CAMERA_FOV, GameConstants.MAX_CAMERA_FOV)
		brightness = clampf(float(sd.get("brightness", 1.0)), GameConstants.MIN_BRIGHTNESS, GameConstants.MAX_BRIGHTNESS)
		show_fps_counter = bool(sd.get("show_fps_counter", false))
		difficulty = clampi(int(sd.get("difficulty", GameConstants.Difficulty.CUU_BINH)), GameConstants.Difficulty.CHIEN_SI, GameConstants.Difficulty.THUC_TE)
		ads_hold_mode = bool(sd.get("ads_hold_mode", false))
		auto_ads_on_fire = bool(sd.get("auto_ads_on_fire", true))
		show_left_fire_button = bool(sd.get("show_left_fire_button", true))
		show_manual_lean_buttons = bool(sd.get("show_manual_lean_buttons", true))
		lean_hold_mode = bool(sd.get("lean_hold_mode", false))
		var loaded_preset: String = str(sd.get("hud_preset_name", "2_finger"))
		if HUD_PRESET_NAMES.has(loaded_preset) or loaded_preset == "custom":
			hud_preset_name = loaded_preset
		else:
			hud_preset_name = "2_finger"
		var fallback_preset: String = hud_preset_name if HUD_PRESET_NAMES.has(hud_preset_name) else "2_finger"
		var hl: Variant = sd.get("hud_layout", null)
		if hl is Dictionary and not (hl as Dictionary).is_empty():
			hud_layout = _sanitize_hud_layout(hl as Dictionary, fallback_preset)
		else:
			hud_layout = get_default_hud_layout(fallback_preset)
		enable_hd_textures = bool(sd.get("enable_hd_textures", true))
		enable_hq_audio = bool(sd.get("enable_hq_audio", true))
	return true


# --- V3.9.0 Dedicated Mid-Mission Checkpoint Persistence ---

func set_checkpoint_path_override(path: String) -> void:
	_checkpoint_path_override = path.strip_edges()


func get_checkpoint_path() -> String:
	if not _checkpoint_path_override.is_empty():
		return _checkpoint_path_override
	return GameConstants.CHECKPOINT_SAVE_PATH


func save_active_checkpoint(payload: Dictionary) -> bool:
	var ch_id: String = str(payload.get("chapter_id", "")).strip_edges()
	var cp_id: String = str(payload.get("checkpoint_id", "")).strip_edges()
	if ch_id.is_empty() or cp_id.is_empty():
		return false

	var copy: Dictionary = payload.duplicate(true)
	copy["chapter_id"] = ch_id
	copy["checkpoint_id"] = cp_id

	var cp_path: String = get_checkpoint_path()
	var base_dir: String = cp_path.get_base_dir()
	if not base_dir.is_empty() and base_dir != "user:" and base_dir != "user:/" and base_dir != "user://":
		DirAccess.make_dir_recursive_absolute(base_dir)

	var f: FileAccess = FileAccess.open(cp_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(copy, "\t"))
	f.close()
	active_checkpoint = copy
	return true


func load_active_checkpoint() -> Dictionary:
	var cp_path: String = get_checkpoint_path()
	if not FileAccess.file_exists(cp_path):
		active_checkpoint = {}
		return {}
	var f: FileAccess = FileAccess.open(cp_path, FileAccess.READ)
	if f == null:
		active_checkpoint = {}
		return {}
	var raw: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (raw is Dictionary):
		active_checkpoint = {}
		return {}
	var d: Dictionary = raw as Dictionary
	var ch_id: String = str(d.get("chapter_id", "")).strip_edges()
	var cp_id: String = str(d.get("checkpoint_id", "")).strip_edges()
	if ch_id.is_empty() or cp_id.is_empty():
		active_checkpoint = {}
		return {}
	active_checkpoint = d.duplicate(true)
	return active_checkpoint.duplicate(true)


func has_active_checkpoint(chapter_id: String = "") -> bool:
	if active_checkpoint.is_empty():
		return false
	var saved_ch: String = str(active_checkpoint.get("chapter_id", "")).strip_edges()
	var saved_id: String = str(active_checkpoint.get("checkpoint_id", "")).strip_edges()
	if saved_ch.is_empty() or saved_id.is_empty():
		return false
	var filter_ch: String = chapter_id.strip_edges()
	if filter_ch.is_empty():
		return true
	return saved_ch == filter_ch


func clear_active_checkpoint(delete_disk_file: bool = true) -> void:
	active_checkpoint.clear()
	if delete_disk_file:
		var cp_path: String = get_checkpoint_path()
		if FileAccess.file_exists(cp_path):
			DirAccess.remove_absolute(cp_path)
