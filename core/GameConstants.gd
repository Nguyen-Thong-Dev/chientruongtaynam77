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
const TARGET_FPS_PROMOTION: int = 120
const TARGET_FPS_HIGH: int = 60
const TARGET_FPS_BALANCED: int = 30
const ALLOWED_TARGET_FPS: Array[int] = [30, 60, 120]
const BASE_FOV: float = 75.0
const MIN_CAMERA_FOV: float = 65.0
const MAX_CAMERA_FOV: float = 90.0
const MIN_BRIGHTNESS: float = 0.85
const MAX_BRIGHTNESS: float = 1.25
const SPRINT_FOV: float = 82.0
const SLIDE_FOV: float = 85.0
const DRAG_REVIVE_DURATION: float = 2.6
const MORTAR_LOCK_DURATION: float = 1.6
const MORTAR_COOLDOWN: float = 22.0
const BANDAGE_DURATION: float = 2.5
const PING_DURATION: float = 8.0

# V3.8.0 Mobile FPS Settings: Graphics Presets, Gyro, Difficulty & Manual Lean
const GRAPHICS_PRESET_LOW: String = "low"
const GRAPHICS_PRESET_MEDIUM: String = "medium"
const GRAPHICS_PRESET_HIGH: String = "high"
const GRAPHICS_PRESET_ULTRA: String = "ultra"
const GRAPHICS_PRESETS: Array[String] = ["low", "medium", "high", "ultra"]

enum GyroMode {
	OFF = 0,
	ADS_ONLY = 1,
	ALWAYS = 2,
}

enum Difficulty {
	CHIEN_SI = 0,
	CUU_BINH = 1,
	THUC_TE = 2,
}

enum LeanMode {
	TAP = 0,
	HOLD = 1,
}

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
const DLC_HD_TEXTURES_MANIFEST_PATH: String = "res://assets/packs/pack_hd_textures/hd_textures_manifest.json"

# V3.9.0 Mid-Mission Checkpoint & Enterable Indochina Architecture Kit Paths
const CHECKPOINT_SAVE_PATH: String = "user://cttn77_checkpoint.json"
const ENTERABLE_STILT_HOUSE_GLB: String = "res://assets/models/env/indochina_stilt_house_enterable.glb"
const ENTERABLE_COLONNADE_GLB: String = "res://assets/models/env/indochina_colonnade_enterable.glb"
const ENTERABLE_BUNKER_AFRAME_GLB: String = "res://assets/models/env/indochina_bunker_aframe_enterable.glb"

# V3.10.0 / V3.10.2 AAA Real-Recording Audio, 6-Bus Player-Priority Mix & Fused Single-Shot Constants
const AUDIO_HQ_PACK_FORMAT_VERSION: int = 2
const AUDIO_HQ_PACK_MIN_FORMAT_VERSION: int = 2
const AUDIO_HDR_DUCK_MAX_DB: float = -15.0
const AUDIO_HDR_ATTACK_SEC: float = 0.015
const AUDIO_HDR_RELEASE_SEC: float = 0.34
const AUDIO_WEAPON_FAR_START_M: float = 28.0
const AUDIO_WEAPON_FAR_FULL_M: float = 75.0
const AUDIO_INDOOR_TAIL_GAIN_DB: float = 1.5
const AUDIO_BUS_MASTER: StringName = &"Master"
const AUDIO_BUS_WEAPONS: StringName = &"Weapons"
const AUDIO_BUS_AI_WEAPONS: StringName = &"AIWeapons"
const AUDIO_BUS_SFX: StringName = &"SFX"
const AUDIO_BUS_AMBIENCE: StringName = &"Ambience"
const AUDIO_BUS_MUSIC: StringName = &"Music"
const AUDIO_WEAPONS_BUS_GAIN_DB: float = 4.0
const AUDIO_AI_WEAPONS_BUS_GAIN_DB: float = -6.0
const AUDIO_AMBIENCE_BUS_GAIN_DB: float = -12.0
const AUDIO_MUSIC_BUS_GAIN_DB: float = -6.0
const AUDIO_AMBIENCE_HPF_HZ: float = 85.0
const AUDIO_MUSIC_HPF_HZ: float = 80.0
const AUDIO_RADIO_PTT_CARRIER_SEC: float = 0.12
const AUDIO_RADIO_PTT_STATIC_DB: float = -24.0
const AUDIO_PLAYER_MECH_DELAY_SEC: float = 0.008
const AUDIO_PLAYER_MECH_OFFSET_DB: float = -18.0
const AUDIO_PLAYER_TAIL_DELAY_SEC: float = 0.015
const AUDIO_PLAYER_TAIL_OUTDOOR_OFFSET_DB: float = -15.0
const AUDIO_PLAYER_TAIL_INDOOR_OFFSET_DB: float = -12.0
const AUDIO_AI_SHOT_UNIT_SIZE_M: float = 6.0
const AUDIO_AI_SHOT_MAX_DB: float = -3.0
const AUDIO_SQUAD_NEAR_TRIM_DB: float = -3.0

# v3.10.3 Combat Feel, High Sprint Zone, Iron-Sight CoD ADS & Volumetric VFX Contracts
const AUTO_RELOAD_EMPTY_DELAY_SEC: float = 0.16
const SPRINT_ZONE_OFFSET_RATIO: float = 1.85
const SPRINT_ZONE_ENTER_Y_RATIO: float = 1.48
const SPRINT_ZONE_EXIT_Y_RATIO: float = 1.18
const SPRINT_ZONE_MAX_X_RATIO: float = 0.95
const SHOW_VIRTUAL_CROSSHAIR: bool = false
const MUZZLE_FLASH_SHADER_PATH: String = "res://assets/shaders/muzzle_flash.gdshader"

# v3.10.4 ADS-Gated Fire, Heavier Sprint, Visceral Gunfeel, Brutal Flesh Impact & Wartime Grading Contracts
const ADS_FIRE_READY_THRESHOLD: float = 0.92
const ADS_TAP_HOLD_SEC: float = 0.14
const SPRINT_SPEED_M_S: float = 4.5
const SPRINT_FOV_BOOST_DEG: float = 4.5
const FOOTSTEP_SPRINT_GAIN_DB: float = -11.7
const FOOTSTEP_WALK_GAIN_DB: float = -14.7
const UI_BUTTON_CLICK_AUDIO_ENABLED: bool = false
const WARTIME_LUT_SIZE: int = 16

# v4.0.0 Stage B Reusable Core & Phase 1 Vertical Slice Contracts (ADR-0009)
const DLC_PACK_CH01_XA_MAT: String = "pack_ch01_xa_mat"
const DLC_CH01_STAGE_B_MANIFEST_PATH: String = "res://assets/packs/pack_ch01_xa_mat/ch01_stage_b_manifest.json"
const STAGE_B_SECTOR_ENEMY_CAP: int = 14
const STAGE_B_SECTOR_RETIRE_LAG: int = 2
const CINEMATIC_LETTERBOX_ASPECT: float = 2.39
const CINEMATIC_FP_MAX_YAW_DEG: float = 30.0
const CINEMATIC_FP_MAX_PITCH_DEG: float = 15.0
const CINEMATIC_HOLD_SKIP_SEC: float = 1.25
const FILM_GRAIN_BRIEFING_SHADER_PATH: String = "res://assets/shaders/film_grain_briefing.gdshader"
const ROE_SANCTUARY_MAX_VIOLATIONS: int = 1
const VEHICLE_TRACK_DAMAGE_HP_RATIO: float = 0.55
const VEHICLE_TRACK_REPAIR_SEC: float = 10.0
const SUBTITLE_SPEAKER_COLORS: Dictionary = {
	"QUAN-31": "#E8E4D8",
	"HUNG-30": "#E5C16C",
	"NAM-32": "#8CC4A2",
	"DUNG-33": "#89B9D8",
	"TRUC_BAN": "#D9936A",
	"XA_MAT": "#D9936A",
}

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


static func normalize_graphics_preset(raw: String) -> String:
	var key: String = raw.strip_edges().to_lower()
	if key == "balanced":
		return GRAPHICS_PRESET_MEDIUM
	if GRAPHICS_PRESETS.has(key):
		return key
	return GRAPHICS_PRESET_HIGH


static func get_graphics_preset_profile(preset: String) -> Dictionary:
	match normalize_graphics_preset(preset):
		GRAPHICS_PRESET_LOW:
			return {
				"render_scale": 0.72,
				"msaa": 0,
				"fxaa": false,
				"shadows_enabled": false,
				"shadow_dist": 0.0,
				"glow_enabled": false,
				"vfx_scale": 0.45,
				"label_vi": "THẤP",
			}
		GRAPHICS_PRESET_MEDIUM:
			return {
				"render_scale": 0.85,
				"msaa": 0,
				"fxaa": true,
				"shadows_enabled": true,
				"shadow_dist": 52.0,
				"glow_enabled": true,
				"vfx_scale": 0.72,
				"label_vi": "TRUNG BÌNH",
			}
		GRAPHICS_PRESET_ULTRA:
			return {
				"render_scale": 1.00,
				"msaa": 2,
				"fxaa": false,
				"shadows_enabled": true,
				"shadow_dist": 110.0,
				"glow_enabled": true,
				"vfx_scale": 1.00,
				"label_vi": "CỰC CAO",
			}
		_:
			return {
				"render_scale": 1.00,
				"msaa": 1,
				"fxaa": false,
				"shadows_enabled": true,
				"shadow_dist": 82.0,
				"glow_enabled": true,
				"vfx_scale": 1.00,
				"label_vi": "CAO",
			}


static func get_difficulty_modifiers(diff: int) -> Dictionary:
	match diff:
		Difficulty.CHIEN_SI:
			return {
				"damage_mult": 0.85,
				"accuracy_mult": 0.88,
				"detect_mult": 0.90,
				"acquire_mult": 1.15,
				"label_vi": "CHIẾN SĨ",
			}
		Difficulty.THUC_TE:
			return {
				"damage_mult": 1.35,
				"accuracy_mult": 1.18,
				"detect_mult": 1.22,
				"acquire_mult": 0.78,
				"label_vi": "THỰC TẾ",
			}
		_:
			return {
				"damage_mult": 1.00,
				"accuracy_mult": 1.00,
				"detect_mult": 1.00,
				"acquire_mult": 1.00,
				"label_vi": "CỰU BINH",
			}
