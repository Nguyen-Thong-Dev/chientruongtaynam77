extends Node

# Persistent Campaign State & Mobile Player Settings (Autoload: CampaignState)

const SAVE_PATH: String = "user://cttn77_campaign_save.json"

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


func _ready() -> void:
	ensure_input_map()
	load_progress()
	apply_runtime_settings()


func ensure_input_map() -> void:
	var key_bindings: Dictionary = {
		"move_forward": KEY_W,
		"move_backward": KEY_S,
		"move_left": KEY_A,
		"move_right": KEY_D,
		"sprint": KEY_SHIFT,
		"crouch": KEY_C,
		"jump": KEY_SPACE,
		"reload": KEY_R,
		"interact": KEY_F,
		"throw_frag": KEY_G,
		"throw_smoke": KEY_T,
		"squad_wheel": KEY_Q,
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
	if chapter_id == GameConstants.CHAPTER_IDS[0]:
		return true
	return unlocked_chapters.has(chapter_id)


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
	var payload: Dictionary = {
		"version": 1,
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
		look_sensitivity = clampf(float(s.get("look_sensitivity", 1.0)), 0.25, 3.0)
		ads_sensitivity_scale = clampf(float(s.get("ads_sensitivity_scale", 0.62)), 0.25, 1.0)
		aim_assist_strength = clampf(float(s.get("aim_assist_strength", 0.75)), 0.0, 1.0)
		auto_fire_on_target = bool(s.get("auto_fire_on_target", false))
		target_fps = clampi(int(s.get("target_fps", GameConstants.TARGET_FPS_HIGH)), 30, 60)
		master_volume = clampf(float(s.get("master_volume", 0.85)), 0.0, 1.0)
		sfx_volume = clampf(float(s.get("sfx_volume", 0.90)), 0.0, 1.0)
		music_volume = clampf(float(s.get("music_volume", 0.65)), 0.0, 1.0)
		invert_y = bool(s.get("invert_y", false))
		show_touch_controls = bool(s.get("show_touch_controls", true))
		graphics_quality = str(s.get("graphics_quality", "high"))
	return true
