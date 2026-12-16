class_name GameConstants
extends RefCounted

# Frozen Collision Layers (Bitmask values)
const LAYER_WORLD_STATIC: int = 1 << 0
const LAYER_DESTRUCTIBLE: int = 1 << 1
const LAYER_PLAYER: int = 1 << 2
const LAYER_SQUAD_ALLY: int = 1 << 3
const LAYER_ENEMY: int = 1 << 4
const LAYER_VEHICLE: int = 1 << 5
const LAYER_PROJECTILE_HITBOX: int = 1 << 6
const LAYER_SMOKE_OCCLUDER: int = 1 << 7

const MASK_PLAYER_MOVE: int = LAYER_WORLD_STATIC | LAYER_DESTRUCTIBLE | LAYER_VEHICLE
const MASK_BULLET_HIT: int = LAYER_WORLD_STATIC | LAYER_DESTRUCTIBLE | LAYER_SQUAD_ALLY | LAYER_ENEMY | LAYER_VEHICLE | LAYER_PROJECTILE_HITBOX
const MASK_AI_LOS: int = LAYER_WORLD_STATIC | LAYER_DESTRUCTIBLE | LAYER_VEHICLE | LAYER_SMOKE_OCCLUDER

# Weapon IDs
const WEAPON_AKM: String = "akm"
const WEAPON_RPD: String = "rpd"
const WEAPON_B41: String = "b41"
const WEAPON_M79: String = "m79"
const WEAPON_K54: String = "k54"

# Damage Types
enum DamageType {
	BALLISTIC = 0,
	EXPLOSIVE = 1,
	SHRAPNEL = 2,
	MELEE = 3,
	ARTILLERY = 4,
	ARMOR_PIERCING = 5,
}

# Hit Zones
enum HitZone {
	TORSO = 0,
	HEAD = 1,
	LIMB = 2,
	ARMOR_FRONT = 3,
	ARMOR_WEAKSPOT = 4,
}

# Battlefield 6 Squad Orders
enum SquadOrder {
	FOLLOW = 0,
	ADVANCE = 1,
	SUPPRESS = 2,
	HOLD = 3,
	SMOKE = 4,
	BREACH_B41 = 5,
}

# Destructible Material / Prop Stages
enum DestructibleStage {
	INTACT = 0,
	CHIPPED = 1,
	BREACHED = 2,
}

enum SurfaceMaterial {
	DIRT = 0,
	WOOD = 1,
	BRICK = 2,
	SANDBAG = 3,
	METAL = 4,
	FLESH = 5,
	WATER = 6,
}

# Player Stances
enum Stance {
	STANDING = 0,
	CROUCHING = 1,
	SLIDING = 2,
	VAULTING = 3,
	DRAGGING_ALLY = 4,
	DOWNED = 5,
}

# Squadmate & Enemy Roles
const ROLE_LEADER: String = "leader"
const ROLE_SUPPORT: String = "support"
const ROLE_ENGINEER_MEDIC: String = "engineer_medic"

# Faction Identifiers
const FACTION_VN: String = "vn"
const FACTION_KR: String = "kr"

# Chapter Ordered IDs (1977 -> 1979)
const CHAPTER_IDS: Array = [
	"ch01_xa_mat_1977",
	"ch02_lo_go_1977",
	"ch03_ba_chuc_1978",
	"ch04_ben_soi_1978",
	"ch05_phnom_penh_1979",
]

# Performance & Gameplay Budgets
const MAX_DRAW_CALLS_MOBILE: int = 400
const TARGET_FPS_HIGH: int = 60
const TARGET_FPS_BALANCED: int = 30
const BASE_FOV: float = 75.0
const SPRINT_FOV: float = 82.0
const SLIDE_FOV: float = 85.0
const DRAG_REVIVE_DURATION: float = 2.6
const MORTAR_LOCK_DURATION: float = 1.6
const MORTAR_COOLDOWN: float = 22.0
