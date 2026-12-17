extends Node

# Persistent Campaign State & Mobile Player Settings (Autoload: CampaignState)

const SAVE_PATH: String = "user://cttn77_campaign_save.json"
const SAVE_VERSION: int = 3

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

# Mobile-First AAA Settings
var look_sensitivity: float = 1.0
var ads_sensitivity_scale: float = 0.62
var aim_assist_strength: float = 0.75
var auto_fire_on_target: bool = false
var target_fps: int = GameConstants.TARGET_FPS_HIGH
var master_volume: float = 0.85
var sfx_volume: float = 0.90
var music_volume: float = 0.65
var invert_y: bool = false
var show_touch_controls: bool = true
var graphics_quality: String = "high" # "balanced" or "high"

# V3.0 Mobile Combat & Customizable HUD Layout Persistence
var ads_hold_mode: bool = false
var show_left_fire_button: bool = true
var hud_preset_name: String = "2_finger"
var hud_layout: Dictionary = {}

# V3.5.0 Modular DLC Preferences
var enable_hd_textures: bool = true
var enable_hq_audio: bool = true


func _ready() -> void:
	ensure_input_map()
	load_progress()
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


func apply_runtime_settings() -> void:
	Engine.max_fps = clampi(target_fps, 30, 60)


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
				"ping": _make_hud_cfg(0.06, 0.48, 0.95, 0.85, true),
				"bandage": _make_hud_cfg(0.16, 0.53, 0.92, 0.85, true),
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
				"ping": _make_hud_cfg(0.06, 0.48, 0.95, 0.85, true),
				"bandage": _make_hud_cfg(0.16, 0.53, 0.92, 0.85, true),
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
				"ping": _make_hud_cfg(0.06, 0.39, 0.95, 0.85, true),
				"bandage": _make_hud_cfg(0.16, 0.54, 0.92, 0.85, true),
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
	return base_cfg


func set_hud_control_override(ctrl_id: String, norm_pos: Vector2, scale_val: float, alpha_val: float, vis: bool = true) -> void:
	if ctrl_id.is_empty():
		return
	var cfg: Dictionary = _make_hud_cfg(norm_pos.x, norm_pos.y, scale_val, alpha_val, vis)
	hud_layout[ctrl_id] = cfg
	if ctrl_id == "fire_left":
		show_left_fire_button = vis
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
			"aim_assist_strength": aim_assist_strength,
			"auto_fire_on_target": auto_fire_on_target,
			"target_fps": target_fps,
			"master_volume": master_volume,
			"sfx_volume": sfx_volume,
			"music_volume": music_volume,
			"invert_y": invert_y,
			"show_touch_controls": show_touch_controls,
			"graphics_quality": graphics_quality,
			"ads_hold_mode": ads_hold_mode,
			"show_left_fire_button": show_left_fire_button,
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
		look_sensitivity = clampf(float(sd.get("look_sensitivity", 1.0)), 0.25, 3.0)
		ads_sensitivity_scale = clampf(float(sd.get("ads_sensitivity_scale", 0.62)), 0.25, 1.0)
		aim_assist_strength = clampf(float(sd.get("aim_assist_strength", 0.75)), 0.0, 1.0)
		auto_fire_on_target = bool(sd.get("auto_fire_on_target", false))
		target_fps = clampi(int(sd.get("target_fps", GameConstants.TARGET_FPS_HIGH)), 30, 60)
		master_volume = clampf(float(sd.get("master_volume", 0.85)), 0.0, 1.0)
		sfx_volume = clampf(float(sd.get("sfx_volume", 0.90)), 0.0, 1.0)
		music_volume = clampf(float(sd.get("music_volume", 0.65)), 0.0, 1.0)
		invert_y = bool(sd.get("invert_y", false))
		show_touch_controls = bool(sd.get("show_touch_controls", true))
		graphics_quality = str(sd.get("graphics_quality", "high"))
		ads_hold_mode = bool(sd.get("ads_hold_mode", false))
		show_left_fire_button = bool(sd.get("show_left_fire_button", true))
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
