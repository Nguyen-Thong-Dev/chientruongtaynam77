class_name DamageableComponent
extends Node

# Reusable Health, HitZone Multiplier & Armor Mitigation Component

@export var max_hp: float = 100.0
@export var current_hp: float = 100.0
@export var armor_rating: float = 0.0
@export var faction: String = ""
@export var display_name: String = "Target"
@export var head_multiplier: float = 2.4
@export var limb_multiplier: float = 0.75
@export var weakspot_multiplier: float = 2.2

var is_dead: bool = false

signal damaged(amount: float, damage_type: int, hit_zone: int, world_pos: Vector3, attacker_pos: Vector3, attacker_name: String, weapon_name: String)
signal died(attacker_name: String, weapon_name: String, is_headshot: bool, world_pos: Vector3)


func _ready() -> void:
	max_hp = maxf(max_hp, 1.0)
	if is_dead:
		current_hp = 0.0
	else:
		current_hp = clampf(current_hp, 0.0, max_hp)
		if current_hp <= 0.0:
			current_hp = max_hp
	if not is_in_group("damageable"):
		add_to_group("damageable")


func apply_damage(
	raw_amount: float,
	damage_type: int,
	hit_zone: int,
	world_pos: Vector3,
	attacker_pos: Vector3,
	attacker_name: String,
	weapon_name: String
) -> Dictionary:
	if is_dead or raw_amount <= 0.0:
		return {
			"applied": 0.0,
			"killed": false,
			"headshot": false,
			"armor_hit": false,
		}

	var is_hs: bool = (hit_zone == GameConstants.HitZone.HEAD)
	var is_anti_armor: bool = (
		damage_type == GameConstants.DamageType.EXPLOSIVE
		or damage_type == GameConstants.DamageType.ARMOR_PIERCING
		or damage_type == GameConstants.DamageType.ARTILLERY
	)
	var has_armor: bool = armor_rating > 0.0
	var armor_hit: bool = false
	var zone_mult: float = 1.0

	match hit_zone:
		GameConstants.HitZone.HEAD:
			zone_mult = head_multiplier
		GameConstants.HitZone.LIMB:
			zone_mult = limb_multiplier
		GameConstants.HitZone.ARMOR_WEAKSPOT:
			zone_mult = weakspot_multiplier
			armor_hit = has_armor
		GameConstants.HitZone.ARMOR_FRONT:
			armor_hit = has_armor
			if has_armor and not is_anti_armor:
				# Heavy frontal armor deflects 85% of non-AP ballistic fire.
				zone_mult = 0.15
			else:
				zone_mult = 1.0
		_:
			# GameConstants.HitZone.TORSO or default
			zone_mult = 1.0
			if has_armor:
				armor_hit = true
				if not is_anti_armor:
					var reduction: float = 0.0
					if armor_rating <= 1.0:
						reduction = clampf(armor_rating, 0.0, 0.75)
					else:
						reduction = clampf(armor_rating / (armor_rating + 100.0), 0.0, 0.75)
					zone_mult = 1.0 - reduction

	var final_dmg: float = maxf(raw_amount * zone_mult, 0.0)
	var prev_hp: float = current_hp
	current_hp = clampf(current_hp - final_dmg, 0.0, maxf(max_hp, 1.0))

	var just_killed: bool = false
	if current_hp <= 0.0 and prev_hp > 0.0 and not is_dead:
		is_dead = true
		just_killed = true
	elif current_hp <= 0.0 and not is_dead:
		is_dead = true
		just_killed = true

	damaged.emit(final_dmg, damage_type, hit_zone, world_pos, attacker_pos, attacker_name, weapon_name)
	if just_killed:
		died.emit(attacker_name, weapon_name, is_hs, world_pos)

	return {
		"applied": final_dmg,
		"killed": just_killed,
		"headshot": is_hs,
		"armor_hit": armor_hit,
	}


func heal(amount: float) -> void:
	if amount <= 0.0 or is_dead:
		return
	current_hp = clampf(current_hp + amount, 0.0, maxf(max_hp, 1.0))


func reset_health(new_max: float = -1.0) -> void:
	if new_max > 0.0:
		max_hp = new_max
	max_hp = maxf(max_hp, 1.0)
	current_hp = max_hp
	is_dead = false


func get_hp_ratio() -> float:
	return clampf(current_hp / maxf(max_hp, 0.001), 0.0, 1.0)
