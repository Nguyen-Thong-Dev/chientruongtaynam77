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


func get_chapter_with_dlc_override(chapter_id: String) -> Dictionary:
	var merged: Dictionary = get_chapter(chapter_id).duplicate(true)
	if not is_inside_tree():
		return merged
	var tree: SceneTree = get_tree()
	if tree == null or tree.root == null:
		return merged
	var dlc_mgr: Node = tree.root.get_node_or_null("DLCManager")
	if dlc_mgr == null or not dlc_mgr.has_method("get_chapter_override_path"):
		return merged
	var override_path_v: Variant = dlc_mgr.call("get_chapter_override_path", chapter_id)
	var override_path: String = str(override_path_v) if override_path_v != null else ""
	if override_path.is_empty() or not FileAccess.file_exists(override_path):
		return merged
	var override_data: Variant = _load_json(override_path)
	if override_data is Dictionary:
		_merge_dict_recursive(merged, override_data as Dictionary)
	return merged


func get_chapter_stage_b_manifest(chapter_id: String) -> Dictionary:
	if chapter_id.is_empty() or not is_inside_tree():
		return {}
	var tree: SceneTree = get_tree()
	if tree == null or tree.root == null:
		return {}
	var dlc_mgr: Node = tree.root.get_node_or_null("DLCManager")
	if dlc_mgr == null or not dlc_mgr.has_method("get_chapter_stage_b_manifest_path"):
		return {}
	var manifest_path_v: Variant = dlc_mgr.call("get_chapter_stage_b_manifest_path", chapter_id)
	var manifest_path: String = str(manifest_path_v) if manifest_path_v != null else ""
	if manifest_path.is_empty() or not FileAccess.file_exists(manifest_path):
		return {}
	var manifest_data: Variant = _load_json(manifest_path)
	if manifest_data is Dictionary:
		return (manifest_data as Dictionary).duplicate(true)
	return {}


func load_dlc_catalog_seed() -> Dictionary:
	var raw: Variant = _load_json(GameConstants.DLC_SEED_CATALOG_PATH)
	if raw is Dictionary:
		return (raw as Dictionary).duplicate(true)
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


func _merge_dict_recursive(target: Dictionary, patch: Dictionary) -> void:
	for key_v in patch.keys():
		var val_v: Variant = patch[key_v]
		if val_v is Dictionary:
			var patch_sub: Dictionary = val_v as Dictionary
			if target.has(key_v) and target[key_v] is Dictionary:
				_merge_dict_recursive(target[key_v] as Dictionary, patch_sub)
			else:
				target[key_v] = patch_sub.duplicate(true)
		elif val_v is Array:
			target[key_v] = (val_v as Array).duplicate(true)
		else:
			target[key_v] = val_v
