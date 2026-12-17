class_name MortarDesignator
extends Node

# Binocular 82mm Mortar Fire Support Designator
# Aims through tactical binoculars, locks coordinates over MORTAR_LOCK_DURATION, and calls 5 staggered 82mm shells.

const MAX_DESIGNATE_RANGE: float = 180.0
const MIN_SAFE_DISTANCE: float = 14.0
const EARLY_FIRE_LOCK_THRESHOLD: float = 0.85
const SHELL_COUNT: int = 5
const SHELL_SCATTER_RADIUS: float = 6.5
const SHELL_BASE_DELAY: float = 1.4
const SHELL_STAGGER_STEP: float = 0.45
const SHELL_BLAST_DAMAGE: float = 220.0
const SHELL_BLAST_RADIUS: float = 9.5
const SHELL_OWNER_NAME: String = "Phao coi 82mm"

const RAY_MASK: int = (
	GameConstants.LAYER_WORLD_STATIC
	| GameConstants.LAYER_DESTRUCTIBLE
	| GameConstants.LAYER_VEHICLE
	| GameConstants.LAYER_ENEMY
)

# Public telemetry & state contract
var is_active: bool = false
var cooldown_remaining: float = 0.0
var lock_progress: float = 0.0
var locked_target_pos: Vector3 = Vector3.ZERO
var is_target_valid: bool = false

var _player: PlayerController = null
var _ballistics: ProjectileBallistics = null

var _touch_fire_held: bool = false
var _touch_fire_just_pressed: bool = false
var _impact_radio_timer: float = 0.0

var _last_emitted_progress: float = -1.0
var _last_emitted_valid: bool = false
var _last_emitted_pos: Vector3 = Vector3.ZERO
var _last_synced_ready_ratio: float = -1.0

var _signals_connected: bool = false
var _cached_eb: Node = null
var _cached_catalog: Node = null
var _cached_audio: Node = null


func _eb() -> Node:
	if not is_instance_valid(_cached_eb):
		if not is_inside_tree():
			return null
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_eb = tree.root.get_node_or_null("EventBus")
	return _cached_eb


func _catalog() -> Node:
	if not is_instance_valid(_cached_catalog):
		if not is_inside_tree():
			return null
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_catalog = tree.root.get_node_or_null("DataCatalog")
	return _cached_catalog


func _audio() -> Node:
	if not is_instance_valid(_cached_audio):
		if not is_inside_tree():
			return null
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_audio = tree.root.get_node_or_null("AudioManager")
	return _cached_audio


func configure(player_ref: PlayerController, ballistics_ref: ProjectileBallistics) -> void:
	if is_instance_valid(player_ref):
		_player = player_ref
		if _player.has_method("set_mortar_designator"):
			_player.set_mortar_designator(self)
	if is_instance_valid(ballistics_ref):
		_ballistics = ballistics_ref
	if is_inside_tree():
		_sync_gadget_cooldown(true)


func _ready() -> void:
	if not is_in_group("mortar_designator"):
		add_to_group("mortar_designator")
	_connect_signals()
	_sync_gadget_cooldown(true)


func _exit_tree() -> void:
	if is_active:
		cancel_designator()
	_disconnect_signals()
	_player = null
	_ballistics = null
	_cached_eb = null
	_cached_catalog = null
	_cached_audio = null


func _get_signal_pairs() -> Array:
	return [
		["touch_mortar_pressed", _on_touch_mortar_pressed],
		["touch_fire_state", _on_touch_fire_state],
		["touch_reload_pressed", _on_cancel_requested],
		["touch_bandage_pressed", _on_cancel_requested],
		["weapon_reload_started", _on_weapon_reload_started],
		["player_bandage_changed", _on_player_bandage_changed],
		["player_stance_changed", _on_player_stance_changed],
		["player_downed", _on_player_downed],
	]


func _connect_signals() -> void:
	if _signals_connected:
		return
	var eb: Node = _eb()
	if eb == null:
		return
	var pairs: Array = _get_signal_pairs()
	for pair_item in pairs:
		var pair: Array = pair_item as Array
		var sig_name: String = str(pair[0])
		var cb: Callable = pair[1] as Callable
		if eb.has_signal(sig_name) and not eb.is_connected(sig_name, cb):
			eb.connect(sig_name, cb)
	_signals_connected = true


func _disconnect_signals() -> void:
	if not _signals_connected:
		return
	var eb: Node = _eb()
	if eb != null and is_instance_valid(eb):
		var pairs: Array = _get_signal_pairs()
		for pair_item in pairs:
			var pair: Array = pair_item as Array
			var sig_name: String = str(pair[0])
			var cb: Callable = pair[1] as Callable
			if eb.has_signal(sig_name) and eb.is_connected(sig_name, cb):
				eb.disconnect(sig_name, cb)
	_signals_connected = false


func _input(event: InputEvent) -> void:
	if not is_active:
		return
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE:
			cancel_designator()
			var vp: Viewport = get_viewport()
			if vp != null:
				vp.set_input_as_handled()
			return
	if InputMap.has_action("pause_menu") and event.is_action_pressed("pause_menu"):
		cancel_designator()
		var vp2: Viewport = get_viewport()
		if vp2 != null:
			vp2.set_input_as_handled()


# --- Public API ---

func is_designator_active() -> bool:
	return is_active


func toggle_designator() -> bool:
	if is_active:
		cancel_designator()
		return false

	if cooldown_remaining > 0.0:
		var au_busy: Node = _audio()
		if au_busy != null:
			au_busy.call("play_ui_click")
		return false

	var player: PlayerController = _resolve_player()
	if is_instance_valid(player):
		var p_stance: int = player.get_stance()
		if (
			player.is_downed
			or p_stance == GameConstants.Stance.BANDAGING
			or p_stance == GameConstants.Stance.DRAGGING_ALLY
			or p_stance == GameConstants.Stance.VAULTING
		):
			return false

	is_active = true
	lock_progress = 0.0
	is_target_valid = false
	locked_target_pos = Vector3.ZERO
	_touch_fire_held = false
	_touch_fire_just_pressed = false
	_last_emitted_progress = -1.0
	_last_emitted_valid = false
	_last_emitted_pos = Vector3.ZERO

	var au: Node = _audio()
	if au != null:
		au.call("play_ui_click")
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("mortar_designator_toggled", true)
		eb.emit_signal("mortar_lock_progress", 0.0, Vector3.ZERO, false)
	return true


func cancel_designator() -> void:
	var was_active: bool = is_active
	is_active = false
	lock_progress = 0.0
	is_target_valid = false
	_touch_fire_held = false
	_touch_fire_just_pressed = false
	_last_emitted_progress = 0.0
	_last_emitted_valid = false
	if was_active:
		var eb: Node = _eb()
		if eb != null and is_instance_valid(eb):
			eb.emit_signal("mortar_lock_progress", 0.0, locked_target_pos, false)
			eb.emit_signal("mortar_designator_toggled", false)


func get_ready_ratio() -> float:
	var max_cd: float = maxf(GameConstants.MORTAR_COOLDOWN, 0.01)
	return clampf(1.0 - (cooldown_remaining / max_cd), 0.0, 1.0)


func force_call_strike(target_pos: Vector3, bypass_cooldown: bool = false) -> bool:
	if not bypass_cooldown and cooldown_remaining > 0.0:
		return false
	var ballistics: ProjectileBallistics = _resolve_ballistics()
	if ballistics == null:
		return false
	return _execute_mortar_barrage(target_pos, ballistics)


# --- Per-Frame Update & Raycast Lock ---

func _physics_process(delta: float) -> void:
	if InputMap.has_action("mortar_designator") and Input.is_action_just_pressed("mortar_designator"):
		toggle_designator()

	if is_active:
		if InputMap.has_action("reload") and Input.is_action_just_pressed("reload"):
			cancel_designator()
		elif InputMap.has_action("bandage") and Input.is_action_just_pressed("bandage"):
			cancel_designator()

	if cooldown_remaining > 0.0:
		var prev_cd: float = cooldown_remaining
		cooldown_remaining = maxf(cooldown_remaining - delta, 0.0)
		var just_ready: bool = (prev_cd > 0.0 and cooldown_remaining <= 0.0)
		_sync_gadget_cooldown(just_ready)

	if _impact_radio_timer > 0.0:
		_impact_radio_timer -= delta
		if _impact_radio_timer <= 0.0:
			_impact_radio_timer = 0.0
			_send_radio_line(
				"mortar_impact",
				"Trung sĩ Lê Văn Hùng",
				"HUNG-30",
				"Đạn cối nổ trùm mục tiêu rồi! Toàn tiểu đội xung phong!",
				4.2,
				2
			)

	if is_active:
		_update_active_designation(delta)

	_touch_fire_just_pressed = false


func _update_active_designation(delta: float) -> void:
	var player: PlayerController = _resolve_player()
	if not is_instance_valid(player) or player.is_downed:
		cancel_designator()
		return

	var p_stance: int = player.get_stance()
	if p_stance == GameConstants.Stance.BANDAGING or p_stance == GameConstants.Stance.DRAGGING_ALLY:
		cancel_designator()
		return

	var cam: Camera3D = player.get_camera()
	if not is_instance_valid(cam):
		return

	var world: World3D = cam.get_world_3d()
	if world == null or world.direct_space_state == null:
		return

	var cam_pos: Vector3 = cam.global_position
	var cam_fwd: Vector3 = -cam.global_transform.basis.z.normalized()
	var ray_end: Vector3 = cam_pos + cam_fwd * MAX_DESIGNATE_RANGE

	var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(cam_pos, ray_end, RAY_MASK)
	rq.collide_with_bodies = true
	rq.collide_with_areas = true
	rq.exclude = [player.get_rid()]

	var hit: Dictionary = world.direct_space_state.intersect_ray(rq)
	if not hit.is_empty():
		var hit_pos: Vector3 = hit.get("position", ray_end) as Vector3
		var hit_dist: float = cam_pos.distance_to(hit_pos)
		if hit_dist >= MIN_SAFE_DISTANCE:
			if is_target_valid and locked_target_pos.distance_to(hit_pos) > 10.0:
				lock_progress = maxf(lock_progress - delta * 1.4, 0.0)
			is_target_valid = true
			locked_target_pos = hit_pos
			var lock_dur: float = maxf(GameConstants.MORTAR_LOCK_DURATION, 0.1)
			lock_progress = clampf(lock_progress + (delta / lock_dur), 0.0, 1.0)
		else:
			is_target_valid = false
			locked_target_pos = hit_pos
			lock_progress = maxf(lock_progress - delta * 1.8, 0.0)
	else:
		is_target_valid = false
		lock_progress = maxf(lock_progress - delta * 1.8, 0.0)

	_emit_lock_progress_if_changed()

	var kb_fire: bool = InputMap.has_action("fire") and Input.is_action_just_pressed("fire")
	var fire_trigger: bool = kb_fire or _touch_fire_just_pressed
	var ready_to_fire: bool = is_target_valid and (
		lock_progress >= 1.0
		or (lock_progress >= EARLY_FIRE_LOCK_THRESHOLD and fire_trigger)
	)
	if ready_to_fire:
		var ballistics: ProjectileBallistics = _resolve_ballistics()
		if ballistics != null:
			_execute_mortar_barrage(locked_target_pos, ballistics)
		else:
			cancel_designator()


func _execute_mortar_barrage(target_pos: Vector3, ballistics: ProjectileBallistics) -> bool:
	locked_target_pos = target_pos
	is_target_valid = true

	for i in range(SHELL_COUNT):
		var angle: float = randf() * TAU
		var scatter_r: float = randf_range(0.0, 1.8) if i == 0 else sqrt(randf()) * SHELL_SCATTER_RADIUS
		var offset: Vector3 = Vector3(cos(angle) * scatter_r, 0.0, sin(angle) * scatter_r)
		var shell_target: Vector3 = target_pos + offset
		var fall_delay: float = SHELL_BASE_DELAY + float(i) * SHELL_STAGGER_STEP
		ballistics.spawn_artillery_shell(
			shell_target,
			fall_delay,
			SHELL_BLAST_DAMAGE,
			SHELL_BLAST_RADIUS,
			SHELL_OWNER_NAME
		)

	cooldown_remaining = GameConstants.MORTAR_COOLDOWN
	var was_active: bool = is_active
	is_active = false
	lock_progress = 0.0
	_touch_fire_held = false
	_touch_fire_just_pressed = false
	_last_emitted_progress = 0.0
	_last_emitted_valid = false
	_impact_radio_timer = SHELL_BASE_DELAY + 0.55

	var eb: Node = _eb()
	if eb != null:
		if was_active:
			eb.emit_signal("mortar_lock_progress", 0.0, target_pos, false)
			eb.emit_signal("mortar_designator_toggled", false)
		eb.emit_signal("mortar_strike_called", target_pos, SHELL_COUNT)
	else:
		var au: Node = _audio()
		if au != null and au.has_method("play_radio_beep"):
			au.call("play_radio_beep")

	_send_radio_line(
		"mortar_calling",
		"Hạ sĩ Trần Minh Quân",
		"QUAN-31",
		"Bão Lửa gọi trận địa cối 82 ly! Đã khóa tọa độ mục tiêu, bắn gấp 5 phát!",
		4.6,
		3
	)
	_sync_gadget_cooldown(true)
	return true


func _emit_lock_progress_if_changed() -> void:
	var changed: bool = (
		is_target_valid != _last_emitted_valid
		or absf(lock_progress - _last_emitted_progress) >= 0.015
		or locked_target_pos.distance_squared_to(_last_emitted_pos) >= 0.04
	)
	if not changed:
		return
	_last_emitted_valid = is_target_valid
	_last_emitted_progress = lock_progress
	_last_emitted_pos = locked_target_pos
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("mortar_lock_progress", lock_progress, locked_target_pos, is_target_valid)


func _sync_gadget_cooldown(force: bool) -> void:
	var ratio: float = get_ready_ratio()
	if not force and absf(ratio - _last_synced_ready_ratio) < 0.025:
		return
	_last_synced_ready_ratio = ratio

	var player: PlayerController = _resolve_player()
	var ws: WeaponSystem = player.get_weapon_system() if is_instance_valid(player) else null
	if is_instance_valid(ws):
		ws.set_mortar_ready_ratio(ratio)
		if force:
			var eb_f: Node = _eb()
			if eb_f != null:
				eb_f.emit_signal("gadget_counts_changed", ws.frag_count, ws.smoke_count, ratio)
		return

	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("gadget_counts_changed", 3, 2, ratio)


func _send_radio_line(
	category: String,
	speaker: String,
	callsign: String,
	fallback_text: String,
	duration: float,
	priority: int
) -> void:
	var text: String = fallback_text
	var cat: Node = _catalog()
	if cat != null and cat.has_method("get_radio_line"):
		var line_var: Variant = cat.call("get_radio_line", category, fallback_text)
		var line_str: String = str(line_var)
		if line_str != "":
			text = line_str
	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("radio_message", speaker, callsign, text, duration, priority)


func _resolve_player() -> PlayerController:
	if is_instance_valid(_player):
		return _player
	if not is_inside_tree():
		return null
	var tree: SceneTree = get_tree()
	if tree != null:
		for p in tree.get_nodes_in_group("player"):
			if p is PlayerController and is_instance_valid(p):
				_player = p as PlayerController
				return _player
	return null


func _resolve_ballistics() -> ProjectileBallistics:
	if is_instance_valid(_ballistics):
		return _ballistics
	if not is_inside_tree():
		return null
	var tree: SceneTree = get_tree()
	if tree != null:
		for b in tree.get_nodes_in_group("projectile_ballistics"):
			if b is ProjectileBallistics and is_instance_valid(b):
				_ballistics = b as ProjectileBallistics
				return _ballistics
	return null


# --- Signal Handlers ---

func _on_touch_mortar_pressed() -> void:
	toggle_designator()


func _on_touch_fire_state(is_firing: bool) -> void:
	if is_firing and not _touch_fire_held:
		_touch_fire_just_pressed = true
	_touch_fire_held = is_firing


func _on_cancel_requested() -> void:
	if is_active:
		cancel_designator()


func _on_weapon_reload_started(_weapon_id: String, _duration: float) -> void:
	if is_active:
		cancel_designator()


func _on_player_bandage_changed(active: bool, _progress: float, _can_bandage: bool) -> void:
	if active and is_active:
		cancel_designator()


func _on_player_stance_changed(new_stance: int, _is_mounted: bool) -> void:
	if not is_active:
		return
	if (
		new_stance == GameConstants.Stance.BANDAGING
		or new_stance == GameConstants.Stance.DOWNED
		or new_stance == GameConstants.Stance.DRAGGING_ALLY
	):
		cancel_designator()


func _on_player_downed(_can_be_revived: bool) -> void:
	cancel_designator()
