extends Node

# Validated JSON Data Catalog (Autoload: DataCatalog)

var weapons: Dictionary = {}
var squad_members: Array[Dictionary] = []
var radio_lines: Dictionary = {}
var enemies: Dictionary = {}
var chapters: Dictionary = {}
var is_loaded: bool = false


func _ready() -> void:
	reload_all()


func reload_all() -> bool:
	weapons.clear()
	squad_members.clear()
	radio_lines.clear()
	enemies.clear()
	chapters.clear()

	var ok: bool = true
	var w_data: Variant = _load_json("res://data/weapons.json")
	if w_data is Dictionary and w_data.has("weapons") and w_data["weapons"] is Dictionary:
		weapons = w_data["weapons"]
	elif FileAccess.file_exists("res://data/weapons.json"):
		ok = false

	var s_data: Variant = _load_json("res://data/squad.json")
	if s_data is Dictionary:
		if s_data.has("members") and s_data["members"] is Array:
			for item in s_data["members"]:
				if item is Dictionary:
					squad_members.append(item)
		if s_data.has("radio_lines") and s_data["radio_lines"] is Dictionary:
			radio_lines = s_data["radio_lines"]

	var e_data: Variant = _load_json("res://data/enemies.json")
	if e_data is Dictionary and e_data.has("archetypes") and e_data["archetypes"] is Dictionary:
		enemies = e_data["archetypes"]

	for ch_id_v in GameConstants.ALL_CHAPTER_IDS:
		var ch_id: String = str(ch_id_v)
		var ch_path: String = "res://data/chapters/%s.json" % ch_id
		if FileAccess.file_exists(ch_path):
			var c_data: Variant = _load_json(ch_path)
			if c_data is Dictionary and str(c_data.get("chapter_id", "")) == ch_id:
				chapters[ch_id] = c_data
			else:
				ok = false

	is_loaded = ok
	return ok


func get_weapon(weapon_id: String) -> Dictionary:
	if weapons.has(weapon_id) and weapons[weapon_id] is Dictionary:
		return weapons[weapon_id]
	return {}


func get_enemy_archetype(archetype_id: String) -> Dictionary:
	if enemies.has(archetype_id) and enemies[archetype_id] is Dictionary:
		return enemies[archetype_id]
	return {}


func get_chapter(chapter_id: String) -> Dictionary:
	if chapters.has(chapter_id) and chapters[chapter_id] is Dictionary:
		return chapters[chapter_id]
	return {}


func get_ordered_chapters() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for ch_id in GameConstants.CHAPTER_IDS:
		if chapters.has(ch_id):
			result.append(chapters[ch_id])
	return result


func get_next_chapter_id(current_chapter_id: String) -> String:
	for idx in range(GameConstants.CHAPTER_IDS.size() - 1):
		if GameConstants.CHAPTER_IDS[idx] == current_chapter_id:
			return GameConstants.CHAPTER_IDS[idx + 1]
	return ""


func get_radio_line(category: String, fallback: String = "") -> String:
	if radio_lines.has(category):
		var arr: Variant = radio_lines[category]
		if arr is Array and arr.size() > 0:
			var pick: int = randi() % arr.size()
			return str(arr[pick])
	return fallback


func _load_json(res_path: String) -> Variant:
	if not FileAccess.file_exists(res_path):
		return null
	var f: FileAccess = FileAccess.open(res_path, FileAccess.READ)
	if f == null:
		return null
	var text: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if parsed == null:
		push_error("DataCatalog: Failed to parse JSON at %s" % res_path)
	return parsed
