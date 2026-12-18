class_name ROESanctuaryZone
extends Node

# Reusable Humanitarian Rules of Engagement (ROE) Sanctuary Zone Controller (v4.0.0 / ADR-0009).
# Supports M03 Ba Chuc pagoda/civilian shelter sanctuaries and future Stage B chapters.
# Polls player presence (0.2s) emitting EventBus.roe_sanctuary_entered / roe_sanctuary_exited,
# and evaluates explosive ordnance detonations against forbidden_weapons & max_violations.
# Smoke grenades and non-explosive small arms remain strictly permitted.

const POLL_INTERVAL: float = 0.20
const DEFAULT_FORBIDDEN_WEAPONS: Array[String] = ["m79", "b41", "frag", "mortar"]
const PERMITTED_WEAPON_TOKENS: Array[String] = [
	"smoke",
	"smoke_grenade",
	"akm",
	"rpd",
	"k54",
	"rifle",
	"pistol",
	"lmg",
	"melee",
	"knife",
	"bandage",
]

var _zones: Array[Dictionary] = []
var _player: Node3D = null
var _mission_director: Node = null

var _configured: bool = false
var _poll_timer: float = 0.0
var _violation_count: int = 0
var _player_inside: bool = false
var _active_zone_id: String = ""

var _cached_eb: Node = null


func _eb() -> Node:
	if not is_instance_valid(_cached_eb):
		if not is_inside_tree():
			return null
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_eb = tree.root.get_node_or_null("EventBus")
	return _cached_eb


func _ready() -> void:
	# Inherit BattleLevel's PROCESS_MODE_PAUSABLE so sanctuary polling pauses cleanly
	process_mode = Node.PROCESS_MODE_INHERIT
	if not is_in_group("roe_sanctuary_zone"):
		add_to_group("roe_sanctuary_zone")
	set_process(false)


func _exit_tree() -> void:
	reset()
	_cached_eb = null


# ==============================================================================
# PUBLIC API
# ==============================================================================

func configure(
	chapter_data: Dictionary,
	player_ref: Node3D,
	mission_dir_ref: Node
) -> void:
	reset()

	_player = player_ref
	_mission_director = mission_dir_ref

	var raw_zones: Variant = chapter_data.get("roe_zones", [])
	if raw_zones is Array:
		var z_arr: Array = raw_zones as Array
		for i in range(z_arr.size()):
			var item: Variant = z_arr[i]
			if item is Dictionary:
				var parsed: Dictionary = _parse_zone_entry(item as Dictionary, i)
				if not parsed.is_empty():
					_zones.append(parsed)

	_configured = true
	_poll_timer = 0.0
	set_process(not _zones.is_empty())


func reset() -> void:
	_configured = false
	_poll_timer = 0.0
	_violation_count = 0
	_player_inside = false
	_active_zone_id = ""
	_zones.clear()
	_player = null
	_mission_director = null
	set_process(false)


func is_point_in_sanctuary(world_pos: Vector3) -> String:
	for z_dict in _zones:
		if _point_matches_zone(world_pos, z_dict):
			return str(z_dict.get("id", ""))
	return ""


func evaluate_explosion(
	world_pos: Vector3,
	radius: float,
	weapon_id: String,
	by_player: bool = true
) -> bool:
	if _zones.is_empty() or not by_player:
		return false

	var w_norm: String = weapon_id.strip_edges().to_lower()
	if _is_permitted_weapon(w_norm):
		return false

	var blast_rad: float = maxf(radius, 0.0)
	for z_dict in _zones:
		if not _blast_overlaps_zone(world_pos, blast_rad, z_dict):
			continue
		var forbidden: Array[String] = z_dict.get("forbidden_weapons", DEFAULT_FORBIDDEN_WEAPONS) as Array[String]
		if not _weapon_matches_forbidden(w_norm, forbidden):
			continue

		_violation_count += 1
		var zone_id: String = str(z_dict.get("id", ""))
		var label_vi: String = str(z_dict.get("label_vi", zone_id))
		var weapon_label: String = weapon_id.strip_edges().to_upper()
		if weapon_label.is_empty():
			weapon_label = "EXPLOSIVE"
		var reason_vi: String = "Vi phạm quy tắc bảo vệ thường dân tại %s: cấm dùng vũ khí nổ (%s) trong khu vực trú ẩn!" % [
			label_vi,
			weapon_label,
		]

		var eb: Node = _eb()
		if eb != null and eb.has_signal("roe_violation_triggered"):
			eb.emit_signal("roe_violation_triggered", zone_id, weapon_id, reason_vi)

		var max_viol: int = maxi(int(z_dict.get("max_violations", GameConstants.ROE_SANCTUARY_MAX_VIOLATIONS)), 1)
		if _violation_count >= max_viol:
			if is_instance_valid(_mission_director) and _mission_director.has_method("trigger_roe_failure"):
				_mission_director.call("trigger_roe_failure", reason_vi)
		return true

	return false


func get_zone_count() -> int:
	return _zones.size()


func get_violation_count() -> int:
	return _violation_count


func is_player_inside_sanctuary() -> bool:
	return _player_inside


func get_active_sanctuary_id() -> String:
	return _active_zone_id


# ==============================================================================
# POLLING LOOP (0.2s INTERVAL)
# ==============================================================================

func _process(delta: float) -> void:
	if not _configured or _zones.is_empty():
		return

	_poll_timer -= delta
	if _poll_timer > 0.0:
		return
	_poll_timer = POLL_INTERVAL

	if not is_instance_valid(_player):
		return

	var matched_id: String = is_point_in_sanctuary(_player.global_position)
	if matched_id == _active_zone_id:
		return

	var eb: Node = _eb()
	if not _active_zone_id.is_empty():
		var prev_id: String = _active_zone_id
		_active_zone_id = ""
		_player_inside = false
		if eb != null and eb.has_signal("roe_sanctuary_exited"):
			eb.emit_signal("roe_sanctuary_exited", prev_id)

	if not matched_id.is_empty():
		_active_zone_id = matched_id
		_player_inside = true
		var label_vi: String = _get_zone_label(matched_id)
		if eb != null and eb.has_signal("roe_sanctuary_entered"):
			eb.emit_signal("roe_sanctuary_entered", matched_id, label_vi)


# ==============================================================================
# INTERNAL HELPERS
# ==============================================================================

func _parse_zone_entry(raw: Dictionary, idx: int) -> Dictionary:
	var z_id: String = str(raw.get("id", "roe_zone_%02d" % idx)).strip_edges()
	if z_id.is_empty():
		z_id = "roe_zone_%02d" % idx
	var label_vi: String = str(raw.get("label_vi", raw.get("label", z_id))).strip_edges()
	if label_vi.is_empty():
		label_vi = z_id

	var center: Vector3 = _arr_to_vec3(raw.get("center", [0.0, 0.0, 0.0]), Vector3.ZERO)
	var radius: float = maxf(float(raw.get("radius", 0.0)), 0.0)

	var has_bounds: bool = raw.has("bounds_min") and raw.has("bounds_max")
	var bmin: Vector3 = Vector3.ZERO
	var bmax: Vector3 = Vector3.ZERO
	if has_bounds:
		var rmin: Vector3 = _arr_to_vec3(raw.get("bounds_min"), Vector3.ZERO)
		var rmax: Vector3 = _arr_to_vec3(raw.get("bounds_max"), Vector3.ZERO)
		bmin = Vector3(minf(rmin.x, rmax.x), minf(rmin.y, rmax.y), minf(rmin.z, rmax.z))
		bmax = Vector3(maxf(rmin.x, rmax.x), maxf(rmin.y, rmax.y), maxf(rmin.z, rmax.z))
		if bmax.x - bmin.x <= 0.01 and bmax.z - bmin.z <= 0.01:
			has_bounds = false

	if not has_bounds and radius <= 0.01:
		return {}

	var forbidden: Array[String] = []
	var raw_forb: Variant = raw.get("forbidden_weapons", DEFAULT_FORBIDDEN_WEAPONS)
	if raw_forb is Array:
		for w_v in (raw_forb as Array):
			var w_str: String = str(w_v).strip_edges().to_lower()
			if not w_str.is_empty() and not forbidden.has(w_str):
				forbidden.append(w_str)
	if forbidden.is_empty():
		forbidden = DEFAULT_FORBIDDEN_WEAPONS.duplicate()

	var max_viol: int = maxi(int(raw.get("max_violations", GameConstants.ROE_SANCTUARY_MAX_VIOLATIONS)), 1)

	return {
		"id": z_id,
		"label_vi": label_vi,
		"center": center,
		"radius": radius,
		"has_bounds": has_bounds,
		"bounds_min": bmin,
		"bounds_max": bmax,
		"forbidden_weapons": forbidden,
		"max_violations": max_viol,
	}


func _point_matches_zone(world_pos: Vector3, z_dict: Dictionary) -> bool:
	if bool(z_dict.get("has_bounds", false)):
		var bmin: Vector3 = z_dict.get("bounds_min", Vector3.ZERO) as Vector3
		var bmax: Vector3 = z_dict.get("bounds_max", Vector3.ZERO) as Vector3
		var in_xz: bool = (
			world_pos.x >= bmin.x
			and world_pos.x <= bmax.x
			and world_pos.z >= bmin.z
			and world_pos.z <= bmax.z
		)
		if in_xz:
			if bmax.y > bmin.y + 0.05:
				if world_pos.y >= bmin.y and world_pos.y <= bmax.y:
					return true
			else:
				return true

	var rad: float = float(z_dict.get("radius", 0.0))
	if rad > 0.01:
		var ctr: Vector3 = z_dict.get("center", Vector3.ZERO) as Vector3
		var dx: float = world_pos.x - ctr.x
		var dz: float = world_pos.z - ctr.z
		if (dx * dx + dz * dz) <= (rad * rad):
			return true

	return false


func _blast_overlaps_zone(world_pos: Vector3, blast_radius: float, z_dict: Dictionary) -> bool:
	if _point_matches_zone(world_pos, z_dict):
		return true

	if bool(z_dict.get("has_bounds", false)):
		var bmin: Vector3 = z_dict.get("bounds_min", Vector3.ZERO) as Vector3
		var bmax: Vector3 = z_dict.get("bounds_max", Vector3.ZERO) as Vector3
		var cx: float = clampf(world_pos.x, bmin.x, bmax.x)
		var cz: float = clampf(world_pos.z, bmin.z, bmax.z)
		var dx_b: float = world_pos.x - cx
		var dz_b: float = world_pos.z - cz
		if (dx_b * dx_b + dz_b * dz_b) <= (blast_radius * blast_radius):
			return true

	var rad: float = float(z_dict.get("radius", 0.0))
	if rad > 0.01:
		var ctr: Vector3 = z_dict.get("center", Vector3.ZERO) as Vector3
		var dx: float = world_pos.x - ctr.x
		var dz: float = world_pos.z - ctr.z
		var eff_r: float = rad + blast_radius
		if (dx * dx + dz * dz) <= (eff_r * eff_r):
			return true

	return false


func _is_permitted_weapon(w_norm: String) -> bool:
	if w_norm.is_empty():
		return false
	if w_norm.contains("smoke"):
		return true
	return PERMITTED_WEAPON_TOKENS.has(w_norm)


func _weapon_matches_forbidden(w_norm: String, forbidden: Array[String]) -> bool:
	if forbidden.is_empty():
		return false
	if w_norm.is_empty():
		return true
	if forbidden.has(w_norm):
		return true
	for f_token in forbidden:
		if f_token.is_empty():
			continue
		if w_norm.contains(f_token):
			return true
		if f_token == "frag" and (w_norm.contains("f1") or w_norm.contains("grenade") or w_norm.contains("shrapnel")):
			return true
		if f_token == "b41" and (w_norm.contains("rpg") or w_norm.contains("rocket") or w_norm.contains("b40")):
			return true
		if f_token == "m79" and (w_norm.contains("40mm") or w_norm.contains("launcher")):
			return true
		if f_token == "mortar" and (w_norm.contains("artillery") or w_norm.contains("82mm") or w_norm.contains("phao")):
			return true
	return false


func _get_zone_label(zone_id: String) -> String:
	for z_dict in _zones:
		if str(z_dict.get("id", "")) == zone_id:
			return str(z_dict.get("label_vi", zone_id))
	return zone_id


func _arr_to_vec3(raw: Variant, fallback: Vector3) -> Vector3:
	if raw is Vector3:
		return raw as Vector3
	if raw is Array:
		var a: Array = raw as Array
		if a.size() >= 3:
			return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return fallback
