class_name DestructibleProp
extends StaticBody3D

# Battlefield 6 Multi-Stage Tactical Destruction Prop (INTACT -> CHIPPED -> BREACHED)
# Dynamically swaps GLB geometry, alters physical collision/cover/pathing in real time,
# supports set-piece collapsible watchtowers and guarded chain-reaction fuel barrels.

const CHIPPED_HP_THRESHOLD: float = 0.55
const TOPPLE_DURATION: float = 1.1
const TOPPLE_TARGET_DEG_X: float = 82.0
const BARREL_BLAST_RADIUS: float = 7.2
const BARREL_BLAST_MAX_DAMAGE: float = 150.0
const BARREL_BLAST_INTENSITY: float = 1.25
const JOLT_DURATION: float = 0.16

@export var prop_id: String = ""
@export var prop_type: String = "sandbag_wall"

var damageable: DamageableComponent = null

var _stage: int = GameConstants.DestructibleStage.INTACT
var _is_breached: bool = false
var _initialized: bool = false
var _routing_damage: bool = false

var _max_hp: float = 120.0
var _surface_material: int = GameConstants.SurfaceMaterial.SANDBAG
var _explosive_mult: float = 1.4
var _ballistic_mult: float = 1.0
var _intact_glb_path: String = ""
var _breached_glb_path: String = ""
var _intact_box_size: Vector3 = Vector3(2.6, 1.15, 0.75)
var _breached_mode: String = "disable" # "disable", "split_pillars", "low_box", "topple", "barrel_explode"
var _breached_low_height: float = 0.25
var _ground_embed_y: float = -0.06
var _cast_intact_shadow: bool = true

var _ballistics_ref: Node = null

var _visual_root: Node3D = null
var _visual_base_pos: Vector3 = Vector3.ZERO
var _intact_visual: Node3D = null
var _breached_visual: Node3D = null
var _chipped_overlay_mat: StandardMaterial3D = null

var _intact_col: CollisionShape3D = null
var _breached_cols: Array[CollisionShape3D] = []

# Impact jolt & Watchtower topple animation state
var _jolt_timer: float = 0.0
var _jolt_strength: float = 0.0
var _is_toppling: bool = false
var _topple_elapsed: float = 0.0
var _topple_start_rot_x: float = 0.0
var _topple_crash_triggered: bool = false

var _cached_eb: Node = null
var _cached_audio: Node = null
var _cached_state: Node = null
var _blast_sphere: SphereShape3D = null
var _blast_query: PhysicsShapeQueryParameters3D = null


func _eb() -> Node:
	if not is_instance_valid(_cached_eb):
		if not is_inside_tree():
			return null
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_eb = tree.root.get_node_or_null("EventBus")
	return _cached_eb


func _audio() -> Node:
	if not is_instance_valid(_cached_audio):
		if not is_inside_tree():
			return null
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_audio = tree.root.get_node_or_null("AudioManager")
	return _cached_audio


func _state() -> Node:
	if not is_instance_valid(_cached_state):
		if not is_inside_tree():
			return null
		var tree: SceneTree = get_tree()
		if tree != null and tree.root != null:
			_cached_state = tree.root.get_node_or_null("CampaignState")
	return _cached_state


func _ready() -> void:
	if not _initialized:
		_build_from_current_config()


func configure_prop(prop_id_in: String, prop_type_in: String, ballistics_ref: Node = null) -> void:
	prop_id = prop_id_in
	prop_type = prop_type_in.strip_edges().to_lower()
	_ballistics_ref = ballistics_ref
	_build_from_current_config()


func _build_from_current_config() -> void:
	_clear_built_children()
	_initialized = true
	_stage = GameConstants.DestructibleStage.INTACT
	_is_breached = false
	_routing_damage = false
	_jolt_timer = 0.0
	_jolt_strength = 0.0
	_is_toppling = false
	_topple_elapsed = 0.0
	_topple_crash_triggered = false

	var cfg: Dictionary = _get_prop_config(prop_type)
	prop_type = str(cfg.get("type", "sandbag_wall"))
	if prop_id == "":
		prop_id = "%s_%d" % [prop_type, get_instance_id()]

	_max_hp = maxf(float(cfg.get("max_hp", 120.0)), 1.0)
	_surface_material = int(cfg.get("surface", GameConstants.SurfaceMaterial.SANDBAG))
	_explosive_mult = maxf(float(cfg.get("explosive_mult", 1.4)), 0.1)
	_ballistic_mult = clampf(float(cfg.get("ballistic_mult", 1.0)), 0.05, 2.0)
	_intact_glb_path = str(cfg.get("intact_glb", ""))
	_breached_glb_path = str(cfg.get("breached_glb", ""))
	_intact_box_size = cfg.get("intact_box", Vector3(2.6, 1.15, 0.75)) as Vector3
	_breached_mode = str(cfg.get("breached_mode", "disable"))
	_breached_low_height = float(cfg.get("breached_low_height", 0.25))
	_ground_embed_y = float(cfg.get("ground_embed_y", -0.06))
	_cast_intact_shadow = bool(cfg.get("cast_intact_shadow", true))
	_visual_base_pos = Vector3(0.0, _ground_embed_y, 0.0)

	# Collision setup & tactical groups
	collision_layer = GameConstants.LAYER_DESTRUCTIBLE | GameConstants.LAYER_PROJECTILE_HITBOX
	collision_mask = 0
	if not is_in_group("destructible"):
		add_to_group("destructible")
	if not is_in_group("damageable"):
		add_to_group("damageable")
	set_meta("surface_material", _surface_material)
	set_meta("prop_type", prop_type)
	set_meta("prop_id", prop_id)

	# Visual container & models (subtle grounding embed seats cover flush into sloped terrain/trenches)
	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	_visual_root.position = _visual_base_pos
	add_child(_visual_root)

	_intact_visual = _instantiate_glb_or_fallback(_intact_glb_path, _intact_box_size, Color(0.45, 0.36, 0.25), "IntactVisual")
	_visual_root.add_child(_intact_visual)
	var intact_shadow_mode: GeometryInstance3D.ShadowCastingSetting = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if _cast_intact_shadow
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	_set_shadow_casting_recursive(_intact_visual, intact_shadow_mode)

	if _breached_glb_path != "":
		var breached_size: Vector3 = Vector3(_intact_box_size.x, maxf(_breached_low_height, 0.25), _intact_box_size.z)
		_breached_visual = _instantiate_glb_or_fallback(_breached_glb_path, breached_size, Color(0.24, 0.20, 0.16), "BreachedVisual")
		_breached_visual.visible = false
		_visual_root.add_child(_breached_visual)
		# Breached rubble skips shadow pass to keep mobile Vulkan draw calls under 350
		_set_shadow_casting_recursive(_breached_visual, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	# Charred overlay material for CHIPPED stage (does not mutate shared GLB materials)
	_chipped_overlay_mat = StandardMaterial3D.new()
	_chipped_overlay_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_chipped_overlay_mat.albedo_color = Color(0.07, 0.05, 0.04, 0.44)
	_chipped_overlay_mat.roughness = 0.96
	_chipped_overlay_mat.metallic = 0.0
	_chipped_overlay_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	# Intact collision box
	_intact_col = CollisionShape3D.new()
	_intact_col.name = "IntactCollision"
	var intact_shape: BoxShape3D = BoxShape3D.new()
	intact_shape.size = _intact_box_size
	_intact_col.shape = intact_shape
	_intact_col.position = Vector3(0.0, _intact_box_size.y * 0.5, 0.0)
	_intact_col.disabled = false
	_intact_col.set_meta("surface_material", _surface_material)
	add_child(_intact_col)

	# Pre-build breached collision shapes (disabled until breached to keep runtime zero-alloc)
	_build_breached_colliders()

	# Attach DamageableComponent child for seamless WeaponSystem / ProjectileBallistics integration
	damageable = DamageableComponent.new()
	damageable.name = "DamageableComponent"
	damageable.display_name = prop_type
	damageable.max_hp = _max_hp
	damageable.current_hp = _max_hp
	damageable.faction = ""
	damageable.head_multiplier = 1.0
	damageable.limb_multiplier = 1.0
	damageable.weakspot_multiplier = 1.0
	# Map ballistic_mult < 1.0 to DamageableComponent armor_rating (0.0..0.75) so direct ballistic hits scale identically
	if _ballistic_mult < 0.999:
		damageable.armor_rating = clampf(1.0 - _ballistic_mult, 0.0, 0.75)
	else:
		damageable.armor_rating = 0.0
	add_child(damageable)
	damageable.damaged.connect(_on_damageable_damaged)
	damageable.died.connect(_on_damageable_died)


func _build_breached_colliders() -> void:
	_breached_cols.clear()
	if _breached_mode == "split_pillars":
		# Brick wall breach: two solid side pillars at x = -1.6 and x = +1.6 (width 1.0 each),
		# opening a clean 2.2m walkable breach straight through the center (-1.1 .. +1.1).
		var pillar_positions: Array[float] = [-1.6, 1.6]
		for idx in range(pillar_positions.size()):
			var px: float = pillar_positions[idx]
			var col: CollisionShape3D = CollisionShape3D.new()
			col.name = "BreachedPillar_%d" % idx
			var box: BoxShape3D = BoxShape3D.new()
			box.size = Vector3(1.0, 2.1, _intact_box_size.z)
			col.shape = box
			col.position = Vector3(px, 1.05, 0.0)
			col.disabled = true
			col.set_meta("surface_material", _surface_material)
			add_child(col)
			_breached_cols.append(col)
	elif _breached_mode == "low_box":
		var col_low: CollisionShape3D = CollisionShape3D.new()
		col_low.name = "BreachedLowCollision"
		var lbox: BoxShape3D = BoxShape3D.new()
		lbox.size = Vector3(_intact_box_size.x, _breached_low_height, _intact_box_size.z)
		col_low.shape = lbox
		col_low.position = Vector3(0.0, _breached_low_height * 0.5, 0.0)
		col_low.disabled = true
		col_low.set_meta("surface_material", _surface_material)
		add_child(col_low)
		_breached_cols.append(col_low)


func _clear_built_children() -> void:
	if is_instance_valid(damageable):
		if damageable.damaged.is_connected(_on_damageable_damaged):
			damageable.damaged.disconnect(_on_damageable_damaged)
		if damageable.died.is_connected(_on_damageable_died):
			damageable.died.disconnect(_on_damageable_died)
		if damageable.get_parent() == self:
			remove_child(damageable)
		damageable.queue_free()
		damageable = null

	if is_instance_valid(_visual_root):
		if _visual_root.get_parent() == self:
			remove_child(_visual_root)
		_visual_root.queue_free()
		_visual_root = null
	_intact_visual = null
	_breached_visual = null

	if is_instance_valid(_intact_col):
		if _intact_col.get_parent() == self:
			remove_child(_intact_col)
		_intact_col.queue_free()
		_intact_col = null

	for c in _breached_cols:
		if is_instance_valid(c):
			if c.get_parent() == self:
				remove_child(c)
			c.queue_free()
	_breached_cols.clear()


func apply_damage(amount: float, damage_type: int, world_pos: Vector3 = Vector3.ZERO, attacker_name: String = "") -> Dictionary:
	if not _initialized:
		_build_from_current_config()

	if _is_breached or amount <= 0.0:
		return {
			"applied": 0.0,
			"killed": false,
			"breached": _is_breached,
			"stage": _stage,
			"hp_ratio": get_hp_ratio(),
		}

	var hit_pos: Vector3 = world_pos
	if hit_pos == Vector3.ZERO:
		hit_pos = _get_center_world_pos()

	var mult: float = _get_damage_multiplier(damage_type)
	var scaled_amount: float = amount * mult

	if not is_instance_valid(damageable):
		return {
			"applied": 0.0,
			"killed": false,
			"breached": _is_breached,
			"stage": _stage,
			"hp_ratio": 0.0,
		}

	# Compensate for DamageableComponent's built-in armor_rating reduction on non-AP hits
	# so scaled_amount is applied accurately without double-reducing.
	var is_anti_armor: bool = _is_explosive_or_ap(damage_type)
	var pass_amount: float = scaled_amount
	if not is_anti_armor and damageable.armor_rating > 0.0:
		var comp_factor: float = maxf(1.0 - clampf(damageable.armor_rating, 0.0, 0.75), 0.05)
		pass_amount = scaled_amount / comp_factor

	_routing_damage = true
	var res: Dictionary = damageable.apply_damage(
		pass_amount,
		damage_type,
		GameConstants.HitZone.TORSO,
		hit_pos,
		hit_pos,
		attacker_name,
		prop_type
	)
	_routing_damage = false

	return {
		"applied": float(res.get("applied", 0.0)),
		"killed": _is_breached,
		"breached": _is_breached,
		"stage": _stage,
		"hp_ratio": get_hp_ratio(),
	}


func _on_damageable_damaged(
	applied_amount: float,
	damage_type: int,
	_hit_zone: int,
	world_pos: Vector3,
	_attacker_pos: Vector3,
	attacker_name: String,
	_weapon_name: String
) -> void:
	if _is_breached or not is_instance_valid(damageable):
		return

	# If damage arrived directly via DamageableComponent (WeaponSystem / ProjectileBallistics)
	# rather than DestructibleProp.apply_damage, apply extra explosive_mult above 1.0x here.
	if not _routing_damage and _is_explosive_or_ap(damage_type) and _explosive_mult > 1.001 and applied_amount > 0.0:
		var bonus_dmg: float = applied_amount * (_explosive_mult - 1.0)
		damageable.current_hp = clampf(damageable.current_hp - bonus_dmg, 0.0, maxf(damageable.max_hp, 1.0))
		if damageable.current_hp <= 0.0:
			damageable.is_dead = true

	var hit_pos: Vector3 = world_pos if world_pos != Vector3.ZERO else _get_center_world_pos()
	var hp_ratio: float = get_hp_ratio()

	# Trigger subtle impact jolt on any solid hit
	_jolt_timer = JOLT_DURATION
	_jolt_strength = clampf(applied_amount / maxf(_max_hp * 0.45, 1.0), 0.25, 1.0) * (0.09 if _is_explosive_or_ap(damage_type) else 0.045)

	if hp_ratio <= 0.0 or damageable.is_dead:
		_trigger_breach(hit_pos, attacker_name)
		return

	var entered_chipped: bool = false
	if _stage == GameConstants.DestructibleStage.INTACT and hp_ratio <= CHIPPED_HP_THRESHOLD:
		_stage = GameConstants.DestructibleStage.CHIPPED
		entered_chipped = true
		_apply_chipped_visuals(hit_pos)

	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("destructible_damaged", prop_id, _stage, hp_ratio, hit_pos)
		if entered_chipped:
			# Emit micro debris burst on INTACT -> CHIPPED transition
			eb.emit_signal("bullet_impact", hit_pos + Vector3(0.0, 0.2, 0.0), Vector3.UP, _surface_material, false)
			eb.emit_signal("bullet_impact", hit_pos + Vector3(0.25, 0.15, -0.15), Vector3(0.4, 0.9, 0.0).normalized(), _surface_material, false)


func _on_damageable_died(attacker_name: String, _weapon_name: String, _is_headshot: bool, world_pos: Vector3) -> void:
	if not _is_breached:
		var hit_pos: Vector3 = world_pos if world_pos != Vector3.ZERO else _get_center_world_pos()
		_trigger_breach(hit_pos, attacker_name)


func _apply_chipped_visuals(hit_pos: Vector3) -> void:
	if is_instance_valid(_intact_visual) and _chipped_overlay_mat != null:
		_set_material_overlay_recursive(_intact_visual, _chipped_overlay_mat)
	var au: Node = _audio()
	if au != null:
		au.call("play_impact", hit_pos, _surface_material)


func _trigger_breach(hit_pos: Vector3, attacker_name: String) -> void:
	# Strictly guarded BEFORE any signal or chain-damage dispatch so simultaneous barrels never infinite-loop!
	if _is_breached:
		return
	_is_breached = true
	_stage = GameConstants.DestructibleStage.BREACHED

	if is_instance_valid(damageable):
		damageable.current_hp = 0.0
		damageable.is_dead = true

	var eb: Node = _eb()
	var au: Node = _audio()
	var world_origin: Vector3 = global_position if is_inside_tree() else position

	if eb != null:
		eb.emit_signal("destructible_damaged", prop_id, _stage, 0.0, hit_pos)

	if _breached_mode == "barrel_explode":
		# Hide fuel barrel & disable all collision immediately
		if is_instance_valid(_intact_visual):
			_intact_visual.visible = false
		if is_instance_valid(_intact_col):
			_intact_col.set_deferred("disabled", true)
			_intact_col.disabled = true
		collision_layer = 0
		collision_mask = 0

		if eb != null:
			eb.emit_signal("destructible_breached", prop_id, prop_type, world_origin)
			eb.emit_signal("explosion_occurred", world_origin, BARREL_BLAST_RADIUS, BARREL_BLAST_INTENSITY, GameConstants.DamageType.EXPLOSIVE)
		if au != null:
			au.call("play_explosion", world_origin, BARREL_BLAST_INTENSITY)
			if au.has_method("play_debris_fall"):
				au.call("play_debris_fall", world_origin, _get_debris_material_kind())

		_apply_barrel_blast_damage(world_origin, attacker_name)
		return

	if _breached_mode == "topple":
		# BF6 Set-Piece Collapsible Watchtower: disable upright blocker and begin gravity topple!
		if is_instance_valid(_intact_col):
			_intact_col.set_deferred("disabled", true)
			_intact_col.disabled = true
		collision_layer = 0
		collision_mask = 0
		if is_instance_valid(_intact_visual) and _chipped_overlay_mat != null:
			_set_material_overlay_recursive(_intact_visual, _chipped_overlay_mat)
		_is_toppling = true
		_topple_elapsed = 0.0
		_topple_start_rot_x = rotation_degrees.x
		_topple_crash_triggered = false

		if eb != null:
			eb.emit_signal("destructible_breached", prop_id, prop_type, world_origin)
			eb.emit_signal("bullet_impact", world_origin + Vector3(0.0, 1.4, 0.0), Vector3.UP, _surface_material, true)
		if au != null:
			au.call("play_explosion", world_origin, 0.75)
			if au.has_method("play_debris_fall"):
				au.call("play_debris_fall", world_origin, _get_debris_material_kind())
		return

	# Standard multi-stage geometry & collision swap (sandbag_wall, brick_wall, bunker_log, dshk_nest, mortar_82mm)
	if is_instance_valid(_intact_visual):
		_intact_visual.visible = false
	if is_instance_valid(_breached_visual):
		_breached_visual.visible = true

	if is_instance_valid(_intact_col):
		_intact_col.set_deferred("disabled", true)
		_intact_col.disabled = true

	if _breached_cols.is_empty():
		# Walkable cleared cover (sandbag_wall, dshk_nest, mortar_82mm)
		collision_layer = 0
		collision_mask = 0
	else:
		# Split side pillars (brick_wall) or low vaultable cover (bunker_log)
		collision_layer = GameConstants.LAYER_DESTRUCTIBLE
		collision_mask = 0
		for col in _breached_cols:
			if is_instance_valid(col):
				col.disabled = false

	if eb != null:
		eb.emit_signal("destructible_breached", prop_id, prop_type, world_origin)
	if au != null:
		if prop_type == "brick_wall" or prop_type == "bunker_log":
			au.call("play_explosion", world_origin, 0.65)
		else:
			au.call("play_impact", world_origin, _surface_material)
		if au.has_method("play_debris_fall"):
			au.call("play_debris_fall", world_origin, _get_debris_material_kind())


func _physics_process(delta: float) -> void:
	# 1. Damped impact jolt feedback on visual root (preserves terrain grounding embed)
	if _jolt_timer > 0.0 and is_instance_valid(_visual_root):
		_jolt_timer = maxf(_jolt_timer - delta, 0.0)
		var frac: float = _jolt_timer / JOLT_DURATION
		var amp: float = _jolt_strength * frac
		_visual_root.position = _visual_base_pos + Vector3(
			sin(_jolt_timer * 75.0) * amp,
			absf(cos(_jolt_timer * 60.0)) * amp * 0.35,
			cos(_jolt_timer * 68.0) * amp
		)
		if _jolt_timer <= 0.0:
			_visual_root.position = _visual_base_pos

	# 2. BF6 Set-Piece Collapsible Watchtower smooth ease-in gravity topple (0 -> 82 deg over 1.1s)
	if _is_toppling:
		_topple_elapsed += delta
		var t: float = clampf(_topple_elapsed / TOPPLE_DURATION, 0.0, 1.0)
		# Ease-in gravity acceleration curve (quadratic/cubic blend for heavy timber momentum)
		var eased: float = t * t * (0.45 + 0.55 * t)
		var rot_deg: Vector3 = rotation_degrees
		rot_deg.x = _topple_start_rot_x + TOPPLE_TARGET_DEG_X * eased
		rotation_degrees = rot_deg

		if t >= 1.0:
			_is_toppling = false
			rot_deg.x = _topple_start_rot_x + TOPPLE_TARGET_DEG_X
			rotation_degrees = rot_deg
			if not _topple_crash_triggered:
				_topple_crash_triggered = true
				_emit_watchtower_crash_impact()


func _emit_watchtower_crash_impact() -> void:
	var crash_pos: Vector3 = global_position if is_inside_tree() else position
	if is_inside_tree():
		# Local +Y tilts forward onto the ground as rotation_degrees.x approaches 82 deg
		var fallen_cab_offset: Vector3 = global_transform.basis * Vector3(0.0, 3.6, 0.0)
		crash_pos = global_position + Vector3(fallen_cab_offset.x, 0.35, fallen_cab_offset.z)

	var eb: Node = _eb()
	if eb != null:
		eb.emit_signal("explosion_occurred", crash_pos, 5.8, 0.95, GameConstants.DamageType.SHRAPNEL)
		eb.emit_signal("bullet_impact", crash_pos, Vector3.UP, GameConstants.SurfaceMaterial.WOOD, true)
		eb.emit_signal("bullet_impact", crash_pos + Vector3(0.9, 0.2, 0.4), Vector3.UP, GameConstants.SurfaceMaterial.DIRT, true)

	var au: Node = _audio()
	if au != null:
		au.call("play_explosion", crash_pos, 0.95)
		if au.has_method("play_debris_fall"):
			au.call("play_debris_fall", crash_pos, _get_debris_material_kind())

	var tree: SceneTree = get_tree()
	if tree != null:
		var players: Array[Node] = tree.get_nodes_in_group("player")
		for p_node in players:
			if p_node is Node3D and is_instance_valid(p_node):
				var dist: float = (p_node as Node3D).global_position.distance_to(crash_pos)
				if dist < 24.0:
					var shake: float = clampf(1.0 - (dist / 24.0), 0.0, 1.0) * 0.72
					if p_node.has_method("apply_camera_shake"):
						p_node.call("apply_camera_shake", shake)


func _apply_barrel_blast_damage(blast_origin: Vector3, attacker_name: String) -> void:
	var candidates: Array[Node] = []
	var seen_ids: Dictionary = {}

	# 1. Physics sphere overlap query
	if is_inside_tree():
		var world: World3D = get_world_3d()
		if world != null and world.direct_space_state != null:
			if _blast_sphere == null:
				_blast_sphere = SphereShape3D.new()
			if _blast_query == null:
				_blast_query = PhysicsShapeQueryParameters3D.new()
				_blast_query.shape = _blast_sphere
				_blast_query.collide_with_bodies = true
				_blast_query.collide_with_areas = true

			_blast_sphere.radius = BARREL_BLAST_RADIUS
			_blast_query.collision_mask = GameConstants.MASK_BULLET_HIT | GameConstants.LAYER_PLAYER
			_blast_query.transform = Transform3D(Basis.IDENTITY, blast_origin)
			var hits: Array[Dictionary] = world.direct_space_state.intersect_shape(_blast_query, 64)
			for hit_dict in hits:
				var col_obj: Object = hit_dict.get("collider", null)
				if col_obj is Node:
					var resolved: Node = _resolve_blast_target(col_obj as Node)
					var rid_key: int = resolved.get_instance_id()
					if not seen_ids.has(rid_key):
						seen_ids[rid_key] = true
						candidates.append(resolved)

	# 2. SceneTree group scan so nearby destructibles, enemies, vehicles & player are always caught
	var tree: SceneTree = get_tree()
	if tree != null:
		var groups: Array[String] = ["destructible", "enemy", "vehicle", "damageable", "player", "squad"]
		for grp in groups:
			var nodes: Array[Node] = tree.get_nodes_in_group(grp)
			for n in nodes:
				if not is_instance_valid(n):
					continue
				var resolved_n: Node = _resolve_blast_target(n)
				var nid: int = resolved_n.get_instance_id()
				if not seen_ids.has(nid):
					seen_ids[nid] = true
					candidates.append(resolved_n)

		# Camera shake & suppression for nearby player
		var players: Array[Node] = tree.get_nodes_in_group("player")
		for p_node in players:
			if p_node is Node3D and is_instance_valid(p_node):
				var p_dist: float = (p_node as Node3D).global_position.distance_to(blast_origin)
				var shake_range: float = BARREL_BLAST_RADIUS * 2.5
				if p_dist < shake_range:
					var ratio: float = clampf(1.0 - (p_dist / shake_range), 0.0, 1.0)
					if p_node.has_method("apply_camera_shake"):
						p_node.call("apply_camera_shake", ratio * 0.95)
					if p_node.has_method("add_suppression"):
						p_node.call("add_suppression", ratio * 0.6)

	var damaged_ids: Dictionary = {}
	damaged_ids[get_instance_id()] = true
	if is_instance_valid(damageable):
		damaged_ids[damageable.get_instance_id()] = true

	var eb: Node = _eb()
	var effective_attacker: String = attacker_name if attacker_name != "" else "Thung nhien lieu"

	for cand in candidates:
		if not is_instance_valid(cand) or cand == self:
			continue

		# Branch A: Another DestructibleProp (chain reaction guarded by cand.is_breached())
		if cand is DestructibleProp:
			var other_prop: DestructibleProp = cand as DestructibleProp
			var other_id: int = other_prop.get_instance_id()
			if damaged_ids.has(other_id) or other_prop.is_breached():
				continue
			var other_pos: Vector3 = other_prop.global_position if other_prop.is_inside_tree() else other_prop.position
			var dist_p: float = minf(
				other_pos.distance_to(blast_origin),
				(other_pos + Vector3(0.0, 0.7, 0.0)).distance_to(blast_origin)
			)
			if dist_p > BARREL_BLAST_RADIUS + 0.65:
				continue

			damaged_ids[other_id] = true
			if is_instance_valid(other_prop.damageable):
				damaged_ids[other_prop.damageable.get_instance_id()] = true

			var falloff_p: float = clampf(1.0 - (dist_p / BARREL_BLAST_RADIUS) * 0.72, 0.28, 1.0)
			var dmg_p: float = BARREL_BLAST_MAX_DAMAGE * falloff_p
			other_prop.apply_damage(dmg_p, GameConstants.DamageType.EXPLOSIVE, other_pos, effective_attacker)
			continue

		# Branch B: Living/armored target with DamageableComponent (enemies, vehicles, player, squad)
		var comp: DamageableComponent = _find_damageable(cand)
		if comp != null:
			var comp_id: int = comp.get_instance_id()
			if damaged_ids.has(comp_id) or comp.is_dead:
				continue
			var target_pos: Vector3 = _get_node_world_pos(comp)
			var dist_c: float = minf(
				target_pos.distance_to(blast_origin),
				(target_pos + Vector3(0.0, 0.9, 0.0)).distance_to(blast_origin)
			)
			if dist_c > BARREL_BLAST_RADIUS + 0.55:
				continue

			damaged_ids[comp_id] = true
			var falloff_c: float = clampf(1.0 - (dist_c / BARREL_BLAST_RADIUS) * 0.78, 0.20, 1.0)
			var dmg_c: float = BARREL_BLAST_MAX_DAMAGE * falloff_c

			var comp_parent: Node = comp.get_parent()
			if comp_parent != null and comp_parent.is_in_group("player"):
				dmg_c *= 0.45
			elif comp_parent != null and comp_parent.is_in_group("squad"):
				dmg_c *= 0.25

			var res: Dictionary = comp.apply_damage(
				dmg_c,
				GameConstants.DamageType.EXPLOSIVE,
				GameConstants.HitZone.TORSO,
				target_pos + Vector3(0.0, 0.85, 0.0),
				blast_origin,
				effective_attacker,
				"Thung nhien lieu"
			)
			var applied: float = float(res.get("applied", 0.0))
			if applied > 0.0 and comp.faction == GameConstants.FACTION_KR and eb != null:
				eb.emit_signal(
					"hit_confirmed",
					bool(res.get("killed", false)),
					false,
					bool(res.get("armor_hit", false)),
					applied,
					target_pos + Vector3(0.0, 0.9, 0.0)
				)


func _resolve_blast_target(node: Node) -> Node:
	if node is DestructibleProp:
		return node
	if node is DamageableComponent:
		var p_dc: Node = node.get_parent()
		if p_dc is DestructibleProp:
			return p_dc
		return node
	var cur: Node = node
	var depth: int = 0
	while cur != null and depth < 5:
		if cur is DestructibleProp:
			return cur
		if cur.is_in_group("enemy") or cur.is_in_group("vehicle") or cur.is_in_group("player") or cur.is_in_group("squad"):
			return cur
		cur = cur.get_parent()
		depth += 1
	return node


func _find_damageable(node: Node) -> DamageableComponent:
	if node is DamageableComponent:
		return node as DamageableComponent
	for child in node.get_children():
		if child is DamageableComponent:
			return child as DamageableComponent
	var cur: Node = node.get_parent()
	var depth: int = 0
	while cur != null and depth < 4:
		for child in cur.get_children():
			if child is DamageableComponent:
				return child as DamageableComponent
		cur = cur.get_parent()
		depth += 1
	return null


func _get_node_world_pos(node: Node) -> Vector3:
	if node is Node3D:
		var n3: Node3D = node as Node3D
		return n3.global_position if n3.is_inside_tree() else n3.position
	var p: Node = node.get_parent()
	while p != null:
		if p is Node3D:
			var p3: Node3D = p as Node3D
			return p3.global_position if p3.is_inside_tree() else p3.position
		p = p.get_parent()
	return Vector3.ZERO


func _get_center_world_pos() -> Vector3:
	var base_pos: Vector3 = global_position if is_inside_tree() else position
	return base_pos + Vector3(0.0, _intact_box_size.y * 0.5, 0.0)


func _get_debris_material_kind() -> String:
	match _surface_material:
		GameConstants.SurfaceMaterial.WOOD, GameConstants.SurfaceMaterial.BRICK, GameConstants.SurfaceMaterial.ROCK, GameConstants.SurfaceMaterial.METAL:
			return "wood_brick"
		_:
			return "dirt"


func _is_explosive_or_ap(damage_type: int) -> bool:
	return (
		damage_type == GameConstants.DamageType.EXPLOSIVE
		or damage_type == GameConstants.DamageType.ARTILLERY
		or damage_type == GameConstants.DamageType.ARMOR_PIERCING
	)


func _get_damage_multiplier(damage_type: int) -> float:
	if _is_explosive_or_ap(damage_type):
		return _explosive_mult
	if damage_type == GameConstants.DamageType.SHRAPNEL:
		return lerpf(_ballistic_mult, _explosive_mult, 0.5)
	return _ballistic_mult


func _instantiate_glb_or_fallback(glb_path: String, fallback_size: Vector3, fallback_color: Color, node_name: String) -> Node3D:
	if glb_path != "" and ResourceLoader.exists(glb_path):
		var ps: PackedScene = load(glb_path) as PackedScene
		if ps != null:
			var inst: Node3D = ps.instantiate() as Node3D
			if inst != null:
				inst.name = node_name
				return inst

	var fallback_root: Node3D = Node3D.new()
	fallback_root.name = node_name
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = fallback_size
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = fallback_color
	mat.roughness = 0.88
	mi.mesh = bm
	mi.material_override = mat
	mi.position = Vector3(0.0, fallback_size.y * 0.5, 0.0)
	fallback_root.add_child(mi)
	return fallback_root


func _set_material_overlay_recursive(node: Node, overlay: Material) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).material_overlay = overlay
	for child in node.get_children():
		_set_material_overlay_recursive(child, overlay)


func _set_shadow_casting_recursive(node: Node, mode: GeometryInstance3D.ShadowCastingSetting) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = mode
	for child in node.get_children():
		_set_shadow_casting_recursive(child, mode)


func _get_prop_config(type_key: String) -> Dictionary:
	match type_key:
		"sandbag_wall":
			return {
				"type": "sandbag_wall",
				"intact_glb": "res://assets/models/env/sandbag_wall_intact.glb",
				"breached_glb": "res://assets/models/env/sandbag_wall_breached.glb",
				"max_hp": 120.0,
				"surface": GameConstants.SurfaceMaterial.SANDBAG,
				"explosive_mult": 1.45,
				"ballistic_mult": 1.0,
				"intact_box": Vector3(2.6, 1.15, 0.75),
				"breached_mode": "disable",
				"breached_low_height": 0.25,
				"ground_embed_y": -0.06,
				"cast_intact_shadow": true,
			}
		"brick_wall":
			return {
				"type": "brick_wall",
				"intact_glb": "res://assets/models/env/brick_wall_intact.glb",
				"breached_glb": "res://assets/models/env/brick_wall_breached.glb",
				"max_hp": 210.0,
				"surface": GameConstants.SurfaceMaterial.BRICK,
				"explosive_mult": 1.5,
				"ballistic_mult": 0.85,
				"intact_box": Vector3(3.6, 2.2, 0.55),
				"breached_mode": "split_pillars",
				"breached_low_height": 0.25,
				"ground_embed_y": -0.06,
				"cast_intact_shadow": true,
			}
		"bunker_log":
			return {
				"type": "bunker_log",
				"intact_glb": "res://assets/models/env/bunker_log.glb",
				"breached_glb": "res://assets/models/env/bunker_log_breached.glb",
				"max_hp": 320.0,
				"surface": GameConstants.SurfaceMaterial.WOOD,
				"explosive_mult": 1.6,
				"ballistic_mult": 0.25,
				"intact_box": Vector3(4.6, 2.4, 3.6),
				"breached_mode": "low_box",
				"breached_low_height": 0.65,
				"ground_embed_y": -0.06,
				"cast_intact_shadow": true,
			}
		"watchtower":
			return {
				"type": "watchtower",
				"intact_glb": "res://assets/models/env/watchtower_wood.glb",
				"breached_glb": "",
				"max_hp": 240.0,
				"surface": GameConstants.SurfaceMaterial.WOOD,
				"explosive_mult": 1.8,
				"ballistic_mult": 0.35,
				"intact_box": Vector3(2.9, 5.6, 2.9),
				"breached_mode": "topple",
				"breached_low_height": 0.4,
				"ground_embed_y": -0.06,
				"cast_intact_shadow": true,
			}
		"fuel_barrel":
			return {
				"type": "fuel_barrel",
				"intact_glb": "res://assets/models/env/fuel_barrel.glb",
				"breached_glb": "",
				"max_hp": 35.0,
				"surface": GameConstants.SurfaceMaterial.METAL,
				"explosive_mult": 2.0,
				"ballistic_mult": 1.0,
				"intact_box": Vector3(0.68, 0.96, 0.68),
				"breached_mode": "barrel_explode",
				"breached_low_height": 0.0,
				"ground_embed_y": 0.0,
				"cast_intact_shadow": false,
			}
		"dshk_nest":
			return {
				"type": "dshk_nest",
				"intact_glb": "res://assets/models/env/dshk_nest.glb",
				"breached_glb": "res://assets/models/env/sandbag_wall_breached.glb",
				"max_hp": 180.0,
				"surface": GameConstants.SurfaceMaterial.SANDBAG,
				"explosive_mult": 1.55,
				"ballistic_mult": 0.75,
				"intact_box": Vector3(2.4, 1.25, 2.2),
				"breached_mode": "disable",
				"breached_low_height": 0.25,
				"ground_embed_y": -0.06,
				"cast_intact_shadow": true,
			}
		"mortar_82mm":
			return {
				"type": "mortar_82mm",
				"intact_glb": "res://assets/models/env/mortar_82mm.glb",
				"breached_glb": "res://assets/models/env/sandbag_wall_breached.glb",
				"max_hp": 140.0,
				"surface": GameConstants.SurfaceMaterial.METAL,
				"explosive_mult": 1.6,
				"ballistic_mult": 0.85,
				"intact_box": Vector3(1.8, 1.1, 1.8),
				"breached_mode": "disable",
				"breached_low_height": 0.25,
				"ground_embed_y": 0.0,
				"cast_intact_shadow": false,
			}
		_:
			return {
				"type": "sandbag_wall",
				"intact_glb": "res://assets/models/env/sandbag_wall_intact.glb",
				"breached_glb": "res://assets/models/env/sandbag_wall_breached.glb",
				"max_hp": 120.0,
				"surface": GameConstants.SurfaceMaterial.SANDBAG,
				"explosive_mult": 1.45,
				"ballistic_mult": 1.0,
				"intact_box": Vector3(2.6, 1.15, 0.75),
				"breached_mode": "disable",
				"breached_low_height": 0.25,
				"ground_embed_y": -0.06,
				"cast_intact_shadow": true,
			}


# --- Public Queries ---

func get_stage() -> int:
	return _stage


func is_breached() -> bool:
	return _is_breached


func get_hp_ratio() -> float:
	if _is_breached:
		return 0.0
	if is_instance_valid(damageable):
		return damageable.get_hp_ratio()
	return 1.0


func get_surface_material() -> int:
	return _surface_material


func get_prop_id() -> String:
	return prop_id


func get_prop_type() -> String:
	return prop_type


func is_toppling() -> bool:
	return _is_toppling
