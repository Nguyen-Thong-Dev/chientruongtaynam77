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
const LAYER_FOLIAGE_HIT: int = 1 << 8

const MASK_PLAYER_MOVE: int = LAYER_WORLD_STATIC | LAYER_DESTRUCTIBLE | LAYER_VEHICLE
const MASK_BULLET_HIT: int = LAYER_WORLD_STATIC | LAYER_DESTRUCTIBLE | LAYER_SQUAD_ALLY | LAYER_ENEMY | LAYER_VEHICLE | LAYER_PROJECTILE_HITBOX
const MASK_AI_LOS: int = LAYER_WORLD_STATIC | LAYER_DESTRUCTIBLE | LAYER_VEHICLE | LAYER_SMOKE_OCCLUDER
const MASK_FOLIAGE_CHECK: int = LAYER_FOLIAGE_HIT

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
	AUTONOMOUS = 6,
	PING_TARGET = 7,
}

# Weapon Fire Modes & Grenade Types
enum FireMode {
	AUTO = 0,
	SEMI = 1,
}

enum GrenadeType {
	FRAG = 0,
	SMOKE = 1,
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
	ROCK = 7,
	FOLIAGE = 8,
}

# Player Stances
enum Stance {
	STANDING = 0,
	CROUCHING = 1,
	SLIDING = 2,
	VAULTING = 3,
	DRAGGING_ALLY = 4,
	DOWNED = 5,
	PRONE = 6,
	BANDAGING = 7,
}

# Squadmate & Enemy Roles
const ROLE_LEADER: String = "leader"
const ROLE_SUPPORT: String = "support"
const ROLE_ENGINEER_MEDIC: String = "engineer_medic"

# Faction Identifiers
const FACTION_VN: String = "vn"
const FACTION_KR: String = "kr"

# Chapter Ordered IDs (1977 -> 1979) & Tactical Sandbox
const SANDBOX_CHAPTER_ID: String = "ch00_thao_truong"

const CHAPTER_IDS: Array = [
	"ch01_xa_mat_1977",
	"ch02_lo_go_1977",
	"ch03_ba_chuc_1978",
	"ch04_ben_soi_1978",
	"ch05_phnom_penh_1979",
]

const ALL_CHAPTER_IDS: Array = [
	"ch00_thao_truong",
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
const BANDAGE_DURATION: float = 2.5
const PING_DURATION: float = 8.0

# V3.5.0 Modular In-Game DLC (.pck) Constants & Budgets
const DLC_MANIFEST_URL: String = "https://raw.githubusercontent.com/Nguyen-Thong-Dev/chientruongtaynam77/main/dlc_manifest.json"
const DLC_SEED_CATALOG_PATH: String = "res://data/dlc_catalog_seed.json"
const DLC_DEFAULT_ROOT_DIR: String = "user://dlc"
const DLC_MANIFEST_CACHE_FILE: String = "dlc_manifest_cache.json"
const DLC_STATE_FILE: String = "dlc_state.json"
const DLC_PACKS_RES_ROOT: String = "res://assets/packs"
const DLC_MAX_PACK_BYTES: int = 1932735283 # 1.8 GiB hard limit (safe under 2 GB GitHub Releases)
const DLC_STORAGE_HEADROOM_BYTES: int = 268435456 # 256 MiB free-space safety margin on iOS
const DLC_STREAM_CHUNK_BYTES: int = 65536 # 64 KiB network/disk chunk (anti-JetSam)
const DLC_HASH_CHUNK_BYTES: int = 1048576 # 1 MiB SHA-256 HashingContext block
const DLC_MANIFEST_TIMEOUT_SEC: float = 6.0
const DLC_MAX_REDIRECTS: int = 8
const DLC_TARGET_ENGINE_VERSION: String = "4.7.2"
const DLC_BASE_IPA_TARGET_MB: int = 150

const DLC_PACK_HD_TEXTURES: String = "pack_hd_textures"
const DLC_PACK_AUDIO_HQ: String = "pack_audio_hq"
const DLC_AUDIO_HQ_MANIFEST_PATH: String = "res://assets/packs/pack_audio_hq/audio_hq_manifest.json"

enum DLCPackStatus {
	NOT_INSTALLED = 0,
	QUEUED = 1,
	CHECKING_SPACE = 2,
	DOWNLOADING = 3,
	PAUSED = 4,
	VERIFYING_HASH = 5,
	INSTALLED = 6,
	UPDATE_AVAILABLE = 7,
	INCOMPATIBLE_ENGINE = 8,
	FAILED = 9,
}
