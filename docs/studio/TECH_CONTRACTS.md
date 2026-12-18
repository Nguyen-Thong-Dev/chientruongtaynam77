# Technical Contracts (Frozen Interfaces) — Tay Nam 77 Game Studio

> **Rule:** Never break or silently rename a contract below during a parallel Wave.
> Propose changes to **Executive Producer**, update `core/` + this file first, then dispatch workers.
> **Owner:** `eng-platform-devops` (mirrors `project.godot`, `core/GameConstants.gd`, `core/EventBus.gd`).

---

## 1. Autoloads (`project.godot`)
1. `EventBus` -> `res://core/EventBus.gd`
2. `DataCatalog` -> `res://core/DataCatalog.gd`
3. `CampaignState` -> `res://core/CampaignState.gd`
4. `DLCManager` -> `res://core/DLCManager.gd`
5. `AudioManager` -> `res://world/AudioManager.gd`

Main scene: `res://scenes/Main.tscn`. Viewport: `1280x720`, `stretch/mode="canvas_items"`, `stretch/aspect="expand"`, landscape (`orientation=4`), `pointing/emulate_touch_from_mouse=false`.

---

## 2. Physics Layers & Masks (`GameConstants.gd`)

| Layer | Bitmask | Constant | Purpose |
| :---: | :---: | :--- | :--- |
| 1 | `1 << 0` | `LAYER_WORLD_STATIC` | Terrain, solid trunks, rocks, buildings |
| 2 | `1 << 1` | `LAYER_DESTRUCTIBLE` | Sandbags, brick walls, log bunkers |
| 3 | `1 << 2` | `LAYER_PLAYER` | Player capsule |
| 4 | `1 << 3` | `LAYER_SQUAD_ALLY` | VN squadmates |
| 5 | `1 << 4` | `LAYER_ENEMY` | KR enemies |
| 6 | `1 << 5` | `LAYER_VEHICLE` | T-54, M113 |
| 7 | `1 << 6` | `LAYER_PROJECTILE_HITBOX` | Dedicated bone-tracked hitboxes (head/torso) |
| 8 | `1 << 7` | `LAYER_SMOKE_OCCLUDER` | Smoke grenade LOS blockers |
| 9 | `1 << 8` | `LAYER_FOLIAGE_HIT` | Penetrable leaf canopy (spawns leaf VFX only) |

Frozen masks:
- `MASK_PLAYER_MOVE = WORLD_STATIC | DESTRUCTIBLE | VEHICLE`
- `MASK_BULLET_HIT = WORLD_STATIC | DESTRUCTIBLE | SQUAD_ALLY | ENEMY | VEHICLE | PROJECTILE_HITBOX`
- `MASK_AI_LOS = WORLD_STATIC | DESTRUCTIBLE | VEHICLE | SMOKE_OCCLUDER`
- `MASK_FOLIAGE_CHECK = FOLIAGE_HIT`

---

## 3. Core Identifiers & Enums (`GameConstants.gd`)
- **Weapons:** `"akm"`, `"rpd"`, `"b41"`, `"m79"`, `"k54"`.
- **Factions:** `"vn"`, `"kr"`.
- **Roles:** `"leader"`, `"support"`, `"engineer_medic"`.
- **Sandbox / Chapters:** `"ch00_thao_truong"`, `"ch01_xa_mat_1977"`, `"ch02_lo_go_1977"`, `"ch03_ba_chuc_1978"`, `"ch04_ben_soi_1978"`, `"ch05_phnom_penh_1979"`.
- **`DamageType`:** `BALLISTIC=0, EXPLOSIVE=1, SHRAPNEL=2, MELEE=3, ARTILLERY=4, ARMOR_PIERCING=5`.
- **`HitZone`:** `TORSO=0, HEAD=1, LIMB=2, ARMOR_FRONT=3, ARMOR_WEAKSPOT=4`.
- **`SquadOrder`:** `FOLLOW=0, ADVANCE=1, SUPPRESS=2, HOLD=3, SMOKE=4, BREACH_B41=5, AUTONOMOUS=6, PING_TARGET=7`.
- **`FireMode`:** `AUTO=0, SEMI=1`. **`GrenadeType`:** `FRAG=0, SMOKE=1`.
- **`DestructibleStage`:** `INTACT=0, CHIPPED=1, BREACHED=2`.
- **`SurfaceMaterial`:** `DIRT=0, WOOD=1, BRICK=2, SANDBAG=3, METAL=4, FLESH=5, WATER=6, ROCK=7, FOLIAGE=8`.
- **`Stance`:** `STANDING=0, CROUCHING=1, SLIDING=2 (legacy slot only), VAULTING=3, DRAGGING_ALLY=4, DOWNED=5, PRONE=6, BANDAGING=7`.
- **`DLCPackStatus`:** `NOT_INSTALLED=0, QUEUED=1, CHECKING_SPACE=2, DOWNLOADING=3, PAUSED=4, VERIFYING_HASH=5, INSTALLED=6, UPDATE_AVAILABLE=7, INCOMPATIBLE_ENGINE=8, FAILED=9`.
- **v3.8.0 Display, Graphics, Gyro, Difficulty & Manual Lean Contracts (`GameConstants.gd`):**
  - **Target FPS:** `TARGET_FPS_BALANCED=30`, `TARGET_FPS_HIGH=60`, `TARGET_FPS_PROMOTION=120`, `ALLOWED_TARGET_FPS=[30, 60, 120]`.
  - **Display Clamps:** `MIN_CAMERA_FOV=65.0`, `MAX_CAMERA_FOV=90.0` (default `BASE_FOV=75.0`), `MIN_BRIGHTNESS=0.85`, `MAX_BRIGHTNESS=1.25`.
  - **4-Tier Graphics Presets:** `GRAPHICS_PRESET_LOW="low"`, `GRAPHICS_PRESET_MEDIUM="medium"`, `GRAPHICS_PRESET_HIGH="high"`, `GRAPHICS_PRESET_ULTRA="ultra"`, `GRAPHICS_PRESETS=["low", "medium", "high", "ultra"]`.
    - `normalize_graphics_preset(raw)`: maps legacy `"balanced"` -> `"medium"`, unknown -> `"high"`.
    - `get_graphics_preset_profile(preset)` -> `Dictionary` (`render_scale`, `msaa`, `fxaa`, `shadows_enabled`, `shadow_dist`, `glow_enabled`, `vfx_scale`, `label_vi`):
      - `"low"`: `render_scale=0.72, msaa=0, fxaa=false, shadows_enabled=false, shadow_dist=0.0, glow_enabled=false, vfx_scale=0.45, label_vi="THẤP"`
      - `"medium"`: `render_scale=0.85, msaa=0, fxaa=true, shadows_enabled=true, shadow_dist=52.0, glow_enabled=true, vfx_scale=0.72, label_vi="TRUNG BÌNH"`
      - `"high"`: `render_scale=1.00, msaa=1, fxaa=false, shadows_enabled=true, shadow_dist=82.0, glow_enabled=true, vfx_scale=1.00, label_vi="CAO"`
      - `"ultra"`: `render_scale=1.00, msaa=2, fxaa=false, shadows_enabled=true, shadow_dist=110.0, glow_enabled=true, vfx_scale=1.00, label_vi="CỰC CAO"`
  - **`GyroMode`:** `OFF=0, ADS_ONLY=1, ALWAYS=2`.
  - **`Difficulty`:** `CHIEN_SI=0, CUU_BINH=1, THUC_TE=2`.
    - `get_difficulty_modifiers(diff)` -> `Dictionary` (`damage_mult`, `accuracy_mult`, `detect_mult`, `acquire_mult`, `label_vi`):
      - `CHIEN_SI (0)`: `damage_mult=0.85, accuracy_mult=0.88, detect_mult=0.90, acquire_mult=1.15, label_vi="CHIẾN SĨ"`
      - `CUU_BINH (1)` (default baseline): `damage_mult=1.00, accuracy_mult=1.00, detect_mult=1.00, acquire_mult=1.00, label_vi="CỰU BINH"`
      - `THUC_TE (2)`: `damage_mult=1.35, accuracy_mult=1.18, detect_mult=1.22, acquire_mult=0.78, label_vi="THỰC TẾ"`
  - **`LeanMode`:** `TAP=0, HOLD=1`.
- **v3.9.0 HD Textures DLC, Checkpoint & Enterable Architecture Constants (`GameConstants.gd`):**
  - `DLC_HD_TEXTURES_MANIFEST_PATH = "res://assets/packs/pack_hd_textures/hd_textures_manifest.json"`
  - `CHECKPOINT_SAVE_PATH = "user://cttn77_checkpoint.json"`
  - `ENTERABLE_STILT_HOUSE_GLB = "res://assets/models/env/indochina_stilt_house_enterable.glb"`
  - `ENTERABLE_COLONNADE_GLB = "res://assets/models/env/indochina_colonnade_enterable.glb"`
  - `ENTERABLE_BUNKER_AFRAME_GLB = "res://assets/models/env/indochina_bunker_aframe_enterable.glb"`
- **v3.10.0 / v3.10.2 AAA Real-Recording Audio, 6-Bus Player-Priority Mix & Fused Single-Shot Constants (`GameConstants.gd`):**
  - `AUDIO_HQ_PACK_FORMAT_VERSION = 2` (`AUDIO_HQ_PACK_MIN_FORMAT_VERSION = 2`)
  - `AUDIO_HDR_DUCK_MAX_DB = -15.0`, `AUDIO_HDR_ATTACK_SEC = 0.015`, `AUDIO_HDR_RELEASE_SEC = 0.34`
  - `AUDIO_WEAPON_FAR_START_M = 28.0`, `AUDIO_WEAPON_FAR_FULL_M = 75.0`, `AUDIO_INDOOR_TAIL_GAIN_DB = 1.5`
  - `AUDIO_BUS_MASTER = &"Master"`, `AUDIO_BUS_WEAPONS = &"Weapons"`, `AUDIO_BUS_AI_WEAPONS = &"AIWeapons"`, `AUDIO_BUS_SFX = &"SFX"`, `AUDIO_BUS_AMBIENCE = &"Ambience"`, `AUDIO_BUS_MUSIC = &"Music"`
  - `AUDIO_WEAPONS_BUS_GAIN_DB = 4.0`, `AUDIO_AI_WEAPONS_BUS_GAIN_DB = -6.0`, `AUDIO_AMBIENCE_BUS_GAIN_DB = -12.0`, `AUDIO_MUSIC_BUS_GAIN_DB = -6.0`
  - `AUDIO_AMBIENCE_HPF_HZ = 85.0`, `AUDIO_MUSIC_HPF_HZ = 80.0`
  - `AUDIO_RADIO_PTT_CARRIER_SEC = 0.12`, `AUDIO_RADIO_PTT_STATIC_DB = -24.0`
  - `AUDIO_PLAYER_MECH_DELAY_SEC = 0.008`, `AUDIO_PLAYER_MECH_OFFSET_DB = -18.0`
  - `AUDIO_PLAYER_TAIL_DELAY_SEC = 0.015`, `AUDIO_PLAYER_TAIL_OUTDOOR_OFFSET_DB = -15.0`, `AUDIO_PLAYER_TAIL_INDOOR_OFFSET_DB = -12.0`
  - `AUDIO_AI_SHOT_UNIT_SIZE_M = 6.0`, `AUDIO_AI_SHOT_MAX_DB = -3.0`, `AUDIO_SQUAD_NEAR_TRIM_DB = -3.0`
- **v3.10.3 Combat Feel, High Sprint Zone, Iron-Sight CoD ADS & Volumetric VFX Constants (`GameConstants.gd`):**
  - `AUTO_RELOAD_EMPTY_DELAY_SEC = 0.16`
  - `SPRINT_ZONE_OFFSET_RATIO = 1.85`, `SPRINT_ZONE_ENTER_Y_RATIO = 1.48`, `SPRINT_ZONE_EXIT_Y_RATIO = 1.18`, `SPRINT_ZONE_MAX_X_RATIO = 0.95`
  - `SHOW_VIRTUAL_CROSSHAIR = false`
  - `MUZZLE_FLASH_SHADER_PATH = "res://assets/shaders/muzzle_flash.gdshader"`
- **v3.10.4 ADS-Gated Fire, Heavier Sprint, Visceral Gunfeel, Brutal Flesh Impact & Wartime Grading Constants (`GameConstants.gd`):**
  - `ADS_FIRE_READY_THRESHOLD = 0.92`, `ADS_TAP_HOLD_SEC = 0.14`
  - `SPRINT_SPEED_M_S = 4.5`, `SPRINT_FOV_BOOST_DEG = 4.5`
  - `FOOTSTEP_SPRINT_GAIN_DB = -11.7`, `FOOTSTEP_WALK_GAIN_DB = -14.7`
  - `UI_BUTTON_CLICK_AUDIO_ENABLED = false`, `WARTIME_LUT_SIZE = 16`
- **v4.0.0 Stage B Reusable Core & Phase 1 Vertical Slice Constants (`GameConstants.gd`, `ADR-0009`):**
  - `DLC_PACK_CH01_XA_MAT = "pack_ch01_xa_mat"`, `DLC_CH01_STAGE_B_MANIFEST_PATH = "res://assets/packs/pack_ch01_xa_mat/ch01_stage_b_manifest.json"`
  - `STAGE_B_SECTOR_ENEMY_CAP = 14`, `STAGE_B_SECTOR_RETIRE_LAG = 2`
  - `CINEMATIC_LETTERBOX_ASPECT = 2.39`, `CINEMATIC_FP_MAX_YAW_DEG = 30.0`, `CINEMATIC_FP_MAX_PITCH_DEG = 15.0`, `CINEMATIC_HOLD_SKIP_SEC = 1.25`
  - `FILM_GRAIN_BRIEFING_SHADER_PATH = "res://assets/shaders/film_grain_briefing.gdshader"`
  - `ROE_SANCTUARY_MAX_VIOLATIONS = 1`
  - `VEHICLE_TRACK_DAMAGE_HP_RATIO = 0.55`, `VEHICLE_TRACK_REPAIR_SEC = 10.0`
  - `SUBTITLE_SPEAKER_COLORS = { "QUAN-31": "#E8E4D8", "HUNG-30": "#E5C16C", "NAM-32": "#8CC4A2", "DUNG-33": "#89B9D8", "TRUC_BAN": "#D9936A", "XA_MAT": "#D9936A" }`

---

## 4. `EventBus` Signal Contract (`core/EventBus.gd`)

- **Player:** `player_health_changed(current_hp, max_hp, damage_origin)`, `player_stamina_changed(cur, max)`, `player_stance_changed(new_stance, is_mounted)`, `player_suppression_changed(level)`, `player_downed(can_be_revived)`, `player_revived(by_callsign)`, `player_lean_changed(lean_ratio)`, `player_bandage_changed(active, progress, can_bandage)`, `player_stealth_changed(in_foliage, stealth_factor)`.
- **Weapon & Gadgets:** `weapon_changed(id, name, mag, mag_size, reserve)`, `weapon_ammo_changed(id, mag, mag_size, reserve)`, `weapon_fired(weapon_id, muzzle_pos, direction, is_player)`, `weapon_reload_started(id, duration)`, `weapon_reload_finished(id)`, `weapon_ads_changed(is_ads, id)`, `weapon_fire_mode_changed(id, fire_mode)`, `weapon_inspect_started(weapon_id, duration)`, `weapon_grenade_selected(type)`, `gadget_counts_changed(frags, smokes, mortar_ready_ratio)`.
  - **Prefix rule on `weapon_fired`:** Squadmate fire MUST pass `weapon_id` prefixed with `"squad_"` (and `TacticalHUD` ignores `"vn_"`, `"ally_"`, `"squad_"` prefixes so friendlies never create enemy red compass pings).
- **Combat & Destruction:** `hit_confirmed(is_kill, is_headshot, is_armor, damage, world_pos)`, `kill_feed_entry(killer, victim, weapon, is_headshot)`, `enemy_killed(id, role, world_pos, by_player)`, `bullet_impact(world_pos, normal, surface_material, is_explosive)`, `explosion_occurred(world_pos, radius, intensity, damage_type)`, `smoke_cloud_spawned(world_pos, radius, duration)`, `grenade_threat_active(grenade_id, world_pos, blast_radius, faction, fuse_remaining)`, `grenade_threat_cleared(grenade_id)`, `destructible_damaged(prop_id, stage, hp_ratio, world_pos)`, `destructible_breached(prop_id, prop_type, world_pos)`.
- **Squad & Ping:** `squad_order_issued(order, target_pos, target_node)`, `squad_member_status_changed(id, callsign, hp, max_hp, state_name, world_pos)`, `squad_member_downed(id, callsign, world_pos, bleed_ratio)`, `squad_member_revived(id, callsign)`, `squad_battle_chatter(category, callsign, world_pos)`, `drag_revive_prompt_changed(visible, target_callsign, progress, is_dragging)`, `tactical_ping_issued(world_pos, target_node, ping_kind)`, `tactical_ping_cleared()`.
- **Mortar & Vehicles:** `mortar_designator_toggled(active)`, `mortar_lock_progress(progress, target_pos, is_valid)`, `mortar_strike_called(target_pos, shell_count)`, `vehicle_status_changed(id, faction, hp_ratio, world_pos)`, `vehicle_destroyed(id, faction, world_pos)`.
- **Mission & Flow:** `objective_updated(id, title, subtitle, world_pos, progress, is_completed)`, `radio_message(speaker, callsign, text, duration, priority)`, `combat_intensity_changed(intensity)`, `setpiece_triggered(id, desc)`, `checkpoint_reached(checkpoint_id, objective_index, label_vi)`, `request_reload_checkpoint()`, `cinematic_banner_shown(title, subtitle, duration)`, `mission_completed(chapter_id, stats)`, `mission_failed(chapter_id, reason)`, `request_pause_toggle()`, `request_return_to_menu()`, `request_restart_chapter()`, `request_next_chapter(next_chapter_id)`.
- **Touch Bridge:** `touch_move_vector(vec, is_sprinting)`, `touch_look_delta(delta)`, `touch_fire_state(is_firing)`, `touch_ads_toggled()`, `touch_ads_state(is_holding)`, `touch_reload_pressed()`, `touch_crouch_pressed()`, `touch_jump_vault_pressed()`, `touch_weapon_slot_pressed(slot_index)`, `touch_frag_pressed()`, `touch_smoke_pressed()`, `touch_interact_state(is_holding)`, `touch_mortar_pressed()`, `touch_squad_wheel_toggled(open)`, `touch_prone_pressed()`, `touch_fire_mode_pressed()`, `touch_grenade_throw_pressed()`, `touch_grenade_cycle_pressed()`, `touch_ping_pressed()`, `touch_bandage_pressed()`, `touch_lean_left_state(is_active)`, `touch_lean_right_state(is_active)`, `touch_lean_toggled(direction)`, `touch_inspect_pressed()`.
- **HUD, Settings & Firing Range (v3.8.0):** `hud_layout_changed()`, `request_open_hud_editor()`, `graphics_settings_changed(preset)`, `display_settings_changed()`, `difficulty_changed(difficulty)`, `range_weapon_swap_requested(weapon_id)`, `range_target_hit(target_id, distance_m, damage, is_headshot, is_moving)`.
- **Modular DLC:** `dlc_manifest_updated(online_ok)`, `dlc_pack_status_changed(pack_id, status)`, `dlc_download_progress(pack_id, bytes_done, bytes_total, speed_bps)`, `dlc_verify_progress(pack_id, ratio)`, `dlc_pack_installed(pack_id)`, `dlc_pack_deleted(pack_id, freed_bytes)`, `dlc_pack_error(pack_id, error_code, message_vi)`, `dlc_audio_hq_toggled(enabled)`, `dlc_hd_textures_toggled(enabled)`, `request_open_resource_manager(focus_pack_id, auto_start_download)`.
- **Stage B Campaign Core (v4.0.0, `ADR-0009`):** `sector_changed(sector_index, sector_id, title_vi)`, `sector_retired(sector_index, sector_id)`, `cinematic_started(sequence_id, tier)`, `cinematic_finished(sequence_id, skipped)`, `cinematic_subtitle_shown(callsign, speaker, text, color_hex, duration)`, `motion_briefing_started(briefing_id)`, `motion_briefing_finished(briefing_id, skipped)`, `roe_sanctuary_entered(zone_id, label_vi)`, `roe_sanctuary_exited(zone_id)`, `roe_violation_triggered(zone_id, weapon_id, reason_vi)`, `vehicle_mobility_changed(vehicle_id, is_immobilized, repair_progress)`, `prologue_mode_requested(enabled)`.

---

## 5. Runtime Behavioral Invariants
1. **Pause Tree:** `BattleLevel` and `Main._battle_container` use `PROCESS_MODE_PAUSABLE`; `PauseAndSettingsUI` / `OverlayModalsLayer` use `PROCESS_MODE_ALWAYS`. Call `TacticalHUD.reset_pause_input()` on pause; clear `_active_battle` before cleanup with `_cleaned_up` re-entrancy guard.
2. **Input Routing:** `TouchControlsOverlay.mouse_filter = Control.MOUSE_FILTER_IGNORE` and queries `_excluded_rect_provider`. All mouse handlers ignore `event.device == InputEvent.DEVICE_ID_EMULATION`. Fixed joystick locks `_joystick_center = _joystick_home`.
3. **Cover Graph:** Flank/bounding probes pass empty claimer (read-only), verify hop distance `>= 3.5m`, and commit via `LevelBuilder.claim_cover_id()`. `MissionDirector` calls `enemy.set_level_builder(_level_builder)` on every spawn. Claimed cover is released on `PATROL`, death, `_exit_tree()`, and `configure_*()`.
4. **Headless Test Input:** In Godot `4.7.2` headless mode, `root.size` is `(64, 64)` (`0.05x` stretch). Pass logical canvas coordinates via `root.push_input(ev, true)` (`in_local_coords = true`).
5. **Modular DLC `.pck`:**
   - Manifest URL: `https://raw.githubusercontent.com/Nguyen-Thong-Dev/chientruongtaynam77/main/dlc_manifest.json`
   - Storage: `user://dlc/<pack_id>.pck.part` -> atomic rename to `.pck` after `1 MiB` SHA-256 verification.
   - Stream chunk: `64 KiB` (`65536`), headroom: `256 MiB`, max pack: `1.8 GiB` (`1932735283`), max redirects: `8`, target engine: `"4.7.2"`.
   - `export_presets.cfg` `[preset.0]` and `[preset.1]` MUST exclude `assets/packs/*`, `dlc_manifest.json`, `docs/*`, `.agents/*`, `*.md`.
6. **v3.7.0 HQ Audio DLC (`pack_audio_hq`) & Multi-Layer Audio Engine:**
   - Manifest path inside pack: `res://assets/packs/pack_audio_hq/audio_hq_manifest.json` (`GameConstants.DLC_AUDIO_HQ_MANIFEST_PATH`).
   - `DLCManager.resolve_audio_path(base_res_path)` overrides `res://assets/audio/<name>.wav` with `res://assets/packs/pack_audio_hq/<name>.wav` or `<name>.ogg` when `is_hq_audio_active()` is true.
   - `DLCManager.resolve_hq_audio_path(rel_path)` resolves pack-exclusive stems (`weapons/`, `vo/`, `amb/`, etc.) only when `is_hq_audio_active()` is true.
   - `AudioManager` supports live hot-reload (`reload_audio_streams()`) on `dlc_pack_installed`, `dlc_pack_deleted`, and `dlc_audio_hq_toggled`, and freezes gameplay audio schedulers while `get_tree().paused == true`.
7. **v3.8.0 `CampaignState` Settings, Pure MilSim Realism & HUD Layout Contract (`core/CampaignState.gd`):**
   - `SAVE_VERSION = 4`. Legacy `auto_fire_on_target` flag is permanently removed (`ADR-0007` Pure MilSim Realism) and safely ignored when migrating older save files.
   - `HUD_CONTROL_IDS` (`18` controls): `joystick`, `fire`, `fire_left`, `ads`, `reload`, `crouch`, `prone`, `jump_vault`, `grenade`, `fire_mode`, `ping`, `mortar`, `weapon_strip`, `bandage`, `revive`, `lean_left`, `lean_right`, `inspect`. All 3 presets (`2_finger`, `3_finger`, `4_finger_claw`) define non-overlapping safe-area defaults.
   - `get_hud_control_config(ctrl_id)` forces `visible = false` for `lean_left`/`lean_right` when `show_manual_lean_buttons == false` (mirroring `fire_left` + `show_left_fire_button`). `set_hud_control_override()` keeps `show_manual_lean_buttons` synchronized when either lean control is shown or both are hidden.
   - Persisted v3.8.0 settings & clamps:
     - `look_sensitivity` (`0.30..2.50`, default `1.0`), `ads_sensitivity_scale` (`0.25..2.00`, default `0.62`), `firing_sensitivity_scale` (`0.25..2.00`, default `0.85`), `aim_assist_strength` (`0.0..1.0`, default `0.75`).
     - `gyro_mode` (`0..2`, default `GyroMode.OFF`), `gyro_sensitivity` (`0.25..2.50`, default `1.0`).
     - `show_manual_lean_buttons` (default `true`), `lean_hold_mode` (default `false`).
     - `graphics_quality` (normalized via `GameConstants.normalize_graphics_preset()`, default `"high"`), `target_fps` (snapped to `[30, 60, 120]`, default `60`).
     - `camera_fov` (`65.0..90.0`, default `75.0`), `brightness` (`0.85..1.25`, default `1.0`), `show_fps_counter` (default `false`).
     - `difficulty` (`0..2`, default `Difficulty.CUU_BINH = 1`, `1.0x` baseline).
   - Keyboard InputMap additions in `ensure_input_map()`: `lean_left = KEY_X`, `lean_right = KEY_E`, `inspect_weapon = KEY_I`, `range_swap_weapon = KEY_U`.
   - `apply_runtime_settings()` & `apply_graphics_preset(preset)` apply `Engine.max_fps` (`30..120`) and live Viewport 3D settings (`SCALING_3D_MODE_BILINEAR`, `scaling_3d_scale`, `msaa_3d`, `screen_space_aa`), then emit `graphics_settings_changed`, `display_settings_changed`, and `difficulty_changed` when `EventBus` is mounted. Convenience accessors: `get_difficulty_modifiers()` and `get_graphics_profile()`.
8. **v3.8.0 First-Person Arms 28-Clip Animation Contract (`assets/models/weapons/fp_arms.glb`):**
   - Skeleton: `53` anatomical bones (compatible with existing `Skeleton3D` bind pose).
   - **16 Legacy Clips (preserved):**
     - Holds (`6`): `hold_akm`, `hold_rpd`, `hold_b41`, `hold_m79`, `hold_k54`, `idle_hold`.
     - Empty/Full Reloads (`6`): `reload_akm`, `reload_rpd`, `reload_b41`, `reload_m79`, `reload_k54`, `reload_rifle`.
     - Combat Actions (`4`): `fire_recoil`, `grenade_throw`, `bandage_wrap`, `sprint_low`.
   - **12 New v3.8.0 Clips (`total = 28`):**
     - Tactical Reloads (`2`, `+1` chambered): `reload_akm_tac`, `reload_k54_tac`.
     - Per-Weapon Draws (`5`): `draw_akm`, `draw_rpd`, `draw_b41`, `draw_m79`, `draw_k54`.
     - Per-Weapon Inspects (`5`): `inspect_akm`, `inspect_rpd`, `inspect_b41`, `inspect_m79`, `inspect_k54`.
9. **v3.9.0 HD Textures DLC (`pack_hd_textures`) Routing Contract (`core/DLCManager.gd`):**
   - `DLCManager.is_hd_textures_active()` returns `is_pack_mounted("pack_hd_textures") and enable_hd_textures`.
   - `DLCManager.get_hd_textures_manifest_path()` returns `GameConstants.DLC_HD_TEXTURES_MANIFEST_PATH` (`res://assets/packs/pack_hd_textures/hd_textures_manifest.json`) when `is_hd_textures_active()` and the manifest exists inside the mounted pack, else `""`.
   - `DLCManager.resolve_asset_path(base_res_path)` checks `is_hd_textures_active()`, resolves exact mapped paths inside `res://assets/packs/pack_hd_textures/` (`pbr/...` or `hdri/...`) first, and for `res://assets/textures/*.png` falls back to `.jpg` inside the pack if the exact `.png` is absent (allowing ICC-free 2K albedo JPEGs to override base 512px PNG albedos while preserving lossless `.png` normal/roughness maps).
   - Live runtime toggle emits `EventBus.dlc_hd_textures_toggled(enabled)`.
10. **v3.9.0 Mid-Mission Checkpoint Persistence Contract (`core/CampaignState.gd`):**
    - Stored separately at `GameConstants.CHECKPOINT_SAVE_PATH` (`"user://cttn77_checkpoint.json"`) so `SAVE_VERSION = 4` (`cttn77_campaign_save.json`) remains 100% intact.
    - Public API: `active_checkpoint: Dictionary`, `set_checkpoint_path_override(path)`, `get_checkpoint_path()`, `save_active_checkpoint(payload)` (requires non-empty `chapter_id` and `checkpoint_id`), `load_active_checkpoint()`, `has_active_checkpoint(chapter_id = "")`, `clear_active_checkpoint(delete_disk_file = true)`. Loaded safely in `_ready()` (non-fatal when absent).
    - **Frozen Checkpoint JSON Schema:** `chapter_id`, `checkpoint_id`, `objective_index`, `label_vi`, `player_pos`, `player_yaw`, `player_hp`, `weapon_slots`, `current_slot`, `ammo_store`, `frags`, `smokes`, `squad_positions`, `mission_stats`, `triggered_setpieces`.
11. **v3.9.0 Enterable Indochina Architecture Kit Local Metric Dimensions:**
    - `indochina_stilt_house_enterable.glb` (`GameConstants.ENTERABLE_STILT_HOUSE_GLB`): footprint `6.0m x 5.0m`, elevated interior floor `Y = 1.40m`, rear access stairs `Z = +5.1m -> +2.5m`, `3` firing windows at `Y = 2.45..3.25m`.
    - `indochina_colonnade_enterable.glb` (`GameConstants.ENTERABLE_COLONNADE_GLB`): footprint `10.0m x 4.4m`, floor `Y = 0.16m`, `4` pillar pairs, open ends and center arch.
    - `indochina_bunker_aframe_enterable.glb` (`GameConstants.ENTERABLE_BUNKER_AFRAME_GLB`): footprint `5.2m x 4.4m`, rear entry `X = -0.85..+0.85m, Z = +2.1m`, front firing slit `X = -1.65..+1.65m, Y = 1.18..1.72m, Z = -2.1m`.
12. **v3.9.0 `SetpieceDirector` JSON Schema:**
    - Chapter JSON `setpieces[]` array entries use the frozen schema: `id` (`String`), `trigger_type` (`String`), `trigger_value` (`Variant`), `zone_pos` (`[x, y, z]`), `zone_radius` (`float`), `once` (`bool`), `actions[]` (`Array[Dictionary]`).
    - AI 2.0 grenade evasion consumes `EventBus.grenade_threat_active(grenade_id, world_pos, blast_radius, faction, fuse_remaining)` and `EventBus.grenade_threat_cleared(grenade_id)`.
13. **Section 13: v3.10.0 / v3.10.2 AAA Real-Recording Audio, 6-Bus Player-Priority Mix & Dynamic Acoustic Engine Contracts:**
    - **Base IPA Real-Recording WAV Set (`assets/audio/`, 109 keys, ~8-12 MB, Base `.ipa < 130 MB`):**
      - 100% real-world CC0 / Public Domain / Royalty-Free recordings mastered via Python studio pipeline (zero synthetic math waveforms).
      - Preserves all `101` legacy WAV keys and adds `8` new acoustic keys (`total = 109`):
        - Indoor reflections (`4`): `sfx_tail_rifle_indoor`, `sfx_tail_heavy_indoor`, `sfx_tail_pistol_indoor`, `sfx_tail_launcher_indoor`.
        - Distance-layered far weapon cracks (`4`): `sfx_akm_shot_far`, `sfx_rpd_shot_far`, `sfx_k54_shot_far`, `sfx_dshk_shot_far`.
    - **`pack_audio_hq.pck` `v2.0.2` (`dlc-v3.10.2`, ~40-80 MB, 44.1 kHz, strictly Asset-Only):**
      - `audio_hq_manifest.json` schema fields: `format_version: 2`, `tts_vo_enabled: false`, `source_type: "real_recordings_mastered"`, `radio_vo_by_id: {}`, `battle_chatter_by_category: {}`.
      - All robotic Vietnamese TTS voiceovers (`vo/radio/` and `vo/chatter/`) are permanently removed (`0` TTS voice files); empty optional schema maps are preserved so real human voice acting can plug in cleanly in Stage B.
      - Provides `4-6` round-robin real weapon takes per firearm, `30-45s` stereo field ambience loops, real PRC-25 military radio static/squelch recordings, and clean warm atmospheric Menu/Briefing music, with `0` Asset-Only Gate violations.
    - **v3.10.2 6-Bus Player-Priority AudioServer Architecture (Anti-iPhone-SmartAmp-Crush):**
      - `Master`: `AudioEffectLimiter` (`ceiling_db = -0.5 dB`) prevents clipping and stabilizes iPhone speaker loudness.
      - `Weapons` (`+4.0 dB` via `AUDIO_WEAPONS_BUS_GAIN_DB`): Player-Exclusive 1st-person firearm authority so the player's own gunshots always command the battlefield mix.
      - `AIWeapons` (`-6.0 dB` via `AUDIO_AI_WEAPONS_BUS_GAIN_DB`): teammate & enemy AI gunfire cleanly `-10 dB` below player weapons before 3D distance falloff, bounded by `AUDIO_AI_SHOT_UNIT_SIZE_M = 6.0m`, `AUDIO_AI_SHOT_MAX_DB = -3.0 dB` proximity cap, and `AUDIO_SQUAD_NEAR_TRIM_DB = -3.0 dB` extra friendliness trim for allied squadmates (`is_ally = true`).
      - `SFX` (`0.0 dB`): tactical foley, impacts, footsteps, reloads, UI, and short PRC-25 PTT squelch (`AUDIO_RADIO_PTT_CARRIER_SEC = 0.12s`, `AUDIO_RADIO_PTT_STATIC_DB = -24.0 dB`).
      - `Ambience` (`-12.0 dB` via `AUDIO_AMBIENCE_BUS_GAIN_DB` + High-Pass Filter `85.0 Hz` via `AUDIO_AMBIENCE_HPF_HZ`): quiet atmospheric bed (`-16 dB` below player weapons) that removes sub-bass rumble triggering mobile AGC; dynamically ducked up to `AUDIO_HDR_DUCK_MAX_DB = -15.0 dB` during player gunshots/explosions.
      - `Music` (`-6.0 dB` via `AUDIO_MUSIC_BUS_GAIN_DB` + High-Pass Filter `80.0 Hz` via `AUDIO_MUSIC_HPF_HZ`): dynamically ducked up to `AUDIO_HDR_DUCK_MAX_DB = -15.0 dB` during loud events.
    - **v3.10.2 Fused Single-Shot Acoustic Invariant:**
      - Zero multi-round bursts or stray secondary transients inside any single-shot weapon file or decay tail.
      - Attack onset `< 3 ms` so every trigger pull locks immediately to muzzle flash and recoil.
      - Mechanical action click fused inside the Haas fusion window (`AUDIO_PLAYER_MECH_DELAY_SEC = 0.008s <= 10 ms` at `AUDIO_PLAYER_MECH_OFFSET_DB = -18.0 dB`) as subtle steel texture, never a separate 2nd sound.
      - Environment tail fused seamlessly (`AUDIO_PLAYER_TAIL_DELAY_SEC = 0.015s` at `AUDIO_PLAYER_TAIL_OUTDOOR_OFFSET_DB = -15.0 dB` outdoor and `AUDIO_PLAYER_TAIL_INDOOR_OFFSET_DB = -12.0 dB` indoor room reflection glue), never a separate 3rd sound.
    - **v3.10.1+ Pure MilSim Zero-Battle-Music & Clean De-Screeched Ambience:**
      - **Zero-Battle-Music:** Clean warm atmospheric music plays ONLY on Menu / Briefing (`"menu"`); music is strictly silenced during active combat chapters (`ch00..ch05`) so authentic gunfire, footsteps, and distant combat own the mix.
      - **Clean De-Screeched Ambience:** `amb_jungle_insects` is muted on `"menu"` and `"ch00_thao_truong"` (no `4.3 kHz` screeching cicada buzz on entry); `amb_jungle_border` uses warm wind/foliage recordings with `< 12%` spectral energy in `3.5-10 kHz` and natural `1.0x` playback pitch.
    - **`AudioManager.gd` Dynamic Acoustic Engine Public API & QA Getters:**
      - `play_weapon_shot(weapon_id, world_pos, is_player = true, is_ally = false)` — optional 4th arg `is_ally` distinguishes allied squadmate fire (routed to `AIWeapons` with `AUDIO_SQUAD_NEAR_TRIM_DB = -3.0 dB`) from enemy AI fire (`AIWeapons`, `unit_size = 6.0m`, `max_db = -3.0 dB`) and exclusive player 1st-person shots (`Weapons` `+4.0 dB`).
      - `set_level_builder(lb)` — binds active `LevelBuilder` so indoor vs outdoor acoustics query `LevelBuilder.is_point_inside_enterable(world_pos)`.
      - `get_hdr_duck_db() -> float` — live HDR dynamic mix bus attenuation (bounded by `AUDIO_HDR_DUCK_MAX_DB = -15.0 dB`, `AUDIO_HDR_ATTACK_SEC = 0.015s`, `AUDIO_HDR_RELEASE_SEC = 0.34s`).
      - `is_position_indoor(world_pos: Vector3) -> bool` — evaluates interior acoustics for weapon reflections (routes indoor tails at `AUDIO_PLAYER_TAIL_INDOOR_OFFSET_DB = -12.0 dB` vs outdoor `AUDIO_PLAYER_TAIL_OUTDOOR_OFFSET_DB = -15.0 dB`; legacy `AUDIO_INDOOR_TAIL_GAIN_DB = 1.5` kept frozen).
      - `get_last_shot_indoor() -> bool` — returns whether the most recent shot triggered indoor tail reflections.
      - `get_last_shot_distance_band() -> String` — returns `"close"`, `"mid"`, or `"far"` using `AUDIO_WEAPON_FAR_START_M = 28.0m` and `AUDIO_WEAPON_FAR_FULL_M = 75.0m`.
      - `is_tts_vo_enabled() -> bool` — reflects manifest `tts_vo_enabled` (`false` in `v2.0.x`).
      - `get_audio_pack_version() -> String` — returns mounted `pack_audio_hq` semantic version (e.g. `"2.0.2"`, or `"base"` when unmounted).
      - `get_audio_bus_names() -> PackedStringArray` — returns active Godot `AudioServer` bus names (`["Master", "Weapons", "AIWeapons", "SFX", "Ambience", "Music"]`).
      - `has_master_limiter() -> bool` — returns `true` when `AudioEffectLimiter` is active on `Master`.
      - `is_battle_music_silenced() -> bool` — returns `true` whenever active chapter is a combat chapter (`ch00..ch05`) and battle music stems are silenced.
14. **Section 14: v3.10.3 Combat Feel, Volumetric VFX, HD Characters & Right-Hand FP Animation Contracts:**
    - **Auto-Reload on Empty Magazine:**
      - Triggered automatically after `GameConstants.AUTO_RELOAD_EMPTY_DELAY_SEC = 0.16s` whenever the equipped weapon hits `mag == 0 and reserve > 0` (no dead trigger dry-click stall during intense firefights).
    - **Crosshair-Free True 3D Iron Sights & CoD Fire-Triggers-ADS:**
      - `GameConstants.SHOW_VIRTUAL_CROSSHAIR = false` disables the 4-line virtual hipfire crosshair; players aim strictly through true 3D weapon iron sights while retaining hitmarker confirmation feedback.
      - `TacticalHUD.is_virtual_crosshair_enabled() -> bool` exposes live crosshair state for QA verification (must return `false`).
      - `CampaignState.auto_ads_on_fire: bool = true` (persisted in `SAVE_VERSION = 4`, defaulting `true` when absent from legacy v3.8-v3.10.2 saves) enables Call of Duty Mobile-style Fire-raises-ADS: holding Fire raises 3D iron sights and releasing Fire returns smoothly to hipfire (unless manual ADS is held/toggled).
      - `PlayerController.is_auto_ads_from_fire() -> bool` exposes whether active ADS is currently driven by Fire Auto-ADS.
      - Permanently banned: `auto_fire_on_target` (never re-added to `CampaignState`) and arcade Slide remain prohibited per `ADR-0007`.
    - **High Sprint Zone ("XUNG KICH") Touch Joystick Ergonomics:**
      - Positioned high above joystick center at `GameConstants.SPRINT_ZONE_OFFSET_RATIO = 1.85` (`-max_r * 1.85` vertically).
      - Hysteresis entry/exit thresholds: engage sprint when `raw.y <= -max_r * SPRINT_ZONE_ENTER_Y_RATIO` (`1.48`) within horizontal corridor `absf(raw.x) <= max_r * SPRINT_ZONE_MAX_X_RATIO` (`0.95`), and disengage when thumb drops below `-max_r * SPRINT_ZONE_EXIT_Y_RATIO` (`1.18`).
      - Public QA getters: `TouchControlsOverlay.get_sprint_zone_center() -> Vector2` and `TouchControlsOverlay.get_sprint_zone_radius() -> float`.
    - **Volumetric Muzzle Flash Shader (`GameConstants.MUZZLE_FLASH_SHADER_PATH = "res://assets/shaders/muzzle_flash.gdshader"`):**
      - Shared procedural volumetric shader used by BOTH `WeaponSystem.gd` (1P) and `CombatVFXManager.gd` (3P).
      - Frozen shader uniforms: `u_flash_intensity: float`, `u_seed: float`, `u_core_color: vec4`, `u_outer_color: vec4`.
    - **Non-BoxMesh Jagged Debris & Oriented Streak Sparks (`CombatVFXManager.gd`):**
      - Impact/explosion debris chunks and directional spark streaks MUST use custom procedural `ArrayMesh` geometry (never `BoxMesh`).
      - Public QA getter: `CombatVFXManager.get_vfx_mesh_types() -> Dictionary` verifying `"debris"` and `"spark"` mesh classes are `"ArrayMesh"` (never `"BoxMesh"`).
    - **HD Character PBR & Right-Hand Animated First-Person Rig:**
      - `assets/models/characters/soldier_vn_body.glb` & `assets/models/characters/enemy_kr_body.glb`: upgraded HD PBR textures/detail while strictly preserving the `53`-bone `Skeleton3D` hierarchy, `14` animation clips, and `HAND_R_ALIGN_QUAT` weapon socket alignment.
      - `assets/models/weapons/fp_arms.glb`: strictly preserves the `53`-bone `Skeleton3D` bind pose and all `28` animation clips, upgrading right-hand animation (`hand_r`, `upperarm_r`, `lowerarm_r`, and right-hand fingers) across all `5` weapon reloads (`AKM`, `RPD`, `B41`, `M79`, `K54`).
15. **Section 15: v3.10.4 Frozen Contracts (ADS-Gated Fire, Gunfeel, Visceral Enemy Impact, Silent UI & Wartime Color Grading):**
    - **Frozen `GameConstants.gd` Values:**
      - `ADS_FIRE_READY_THRESHOLD = 0.92`, `ADS_TAP_HOLD_SEC = 0.14`
      - `SPRINT_SPEED_M_S = 4.5`, `SPRINT_FOV_BOOST_DEG = 4.5` (legacy `SPRINT_FOV = 82.0` preserved intact)
      - `FOOTSTEP_SPRINT_GAIN_DB = -11.7`, `FOOTSTEP_WALK_GAIN_DB = -14.7`
      - `UI_BUTTON_CLICK_AUDIO_ENABLED = false`, `WARTIME_LUT_SIZE = 16`
    - **ADS-Gated Fire + Tap Buffer (`gameplay/WeaponSystem.gd`, `gameplay/PlayerController.gd`):**
      - When `CampaignState.auto_ads_on_fire == true`, pressing Fire raises 3D iron sights first and gates discharge until `ads_weight >= GameConstants.ADS_FIRE_READY_THRESHOLD (0.92)`.
      - A quick Fire tap buffers `1` clean shot (`has_buffered_ads_tap_shot()`) that discharges once `ads_weight >= 0.92`, holds iron sights for `GameConstants.ADS_TAP_HOLD_SEC (0.14s)`, then lowers cleanly to hipfire.
      - When `CampaignState.auto_ads_on_fire == false` (manual mode), hipfire discharges immediately.
      - Exposed QA helpers: `WeaponSystem.is_ads_fire_ready() -> bool`, `WeaponSystem.has_buffered_ads_tap_shot() -> bool`, `WeaponSystem.get_barrel_heat() -> float`.
    - **Heavier Grounded Sprint & AAA Pure Visual-Kinesthetic Gunfeel (`gameplay/PlayerController.gd`, `gameplay/FPViewmodelAnimator.gd`):**
      - `SPRINT_SPEED = GameConstants.SPRINT_SPEED_M_S` (`4.5 m/s`, `WALK_SPEED = 3.1 m/s`, sprint FOV boost `+4.5 deg` via `GameConstants.SPRINT_FOV_BOOST_DEG`).
      - Per-caliber camera micro-trauma shake, transient FOV shockwave compression (`-0.8..-1.8 deg`), shoulder-pivot receiver/bolt kick harmonics, and sustained barrel heat smoke.
      - **Strictly ZERO Phone Haptic Vibration:** `Input.vibrate_handheld` is permanently forbidden per Founder directive; gunfeel is 100% visual-kinesthetic and acoustic.
      - Preserves Wave 8 recoil ceiling and `>= 45%` spring recovery invariants.
      - Exposed QA helpers: `PlayerController.get_fire_fov_punch_deg() -> float`, `PlayerController.get_fire_shake_trauma() -> float`.
    - **Visceral Ballistic Enemy Stopping Power (`gameplay/EnemyAIController.gd`, `gameplay/CharacterRigAnimator.gd`, `gameplay/ProjectileBallistics.gd`):**
      - Physical bullet knockback impulse along shot vector, `0.35s` sprint stagger slowdown, intensified directional upper-torso/head jolt, and momentum-driven collapse on kill (immediate violent backward snap on headshot).
      - Exposed QA helpers: `EnemyAIController.get_hit_stagger_ratio() -> float`, `EnemyAIController.get_death_knockback_velocity() -> Vector3`.
    - **Directional Flesh Impact & Ground Blood Pool VFX (`world/CombatVFXManager.gd`):**
      - Cloth dust puff + dark crimson blood mist + directional exit arterial droplets (`ArrayMesh`, shared pool, `1` Draw Call) + pooled ground blood splatter decal on kill/heavy hit; strictly zero extra Draw Call budget overrun (`< 350`).
      - Exposed API & QA getters: `spawn_flesh_impact_visceral(world_pos: Vector3, shot_dir: Vector3, is_headshot: bool = false, is_kill: bool = false, caliber_weight: float = 1.0) -> void`, `spawn_blood_pool_decal(world_pos: Vector3, shot_dir: Vector3 = Vector3.ZERO, is_headshot: bool = false) -> void`, `get_blood_vfx_stats() -> Dictionary`.
    - **Silent UI Buttons, Quieter Footsteps & Visceral Hit Audio + Minimal 4-Tick HUD (`world/AudioManager.gd`, `ui/TacticalHUD.gd`):**
      - `AudioManager.play_ui_click()` is a 100% silent no-op when `GameConstants.UI_BUTTON_CLICK_AUDIO_ENABLED == false` (`get_ui_click_played_count() == 0`), while diegetic world cues (`sfx_fire_selector`, PRC-25 PTT) stay intact.
      - Footsteps lowered `-4.5 dB` (`FOOTSTEP_SPRINT_GAIN_DB = -11.7 dB`, `FOOTSTEP_WALK_GAIN_DB = -14.7 dB`, `unit_size = 5.8m`, gear rattle `-15.7 / -18.5 dB`).
      - `AudioManager.play_hitmarker()` replaces arcade tick with grounded meaty flesh-thud / bone-crunch audio (`get_last_hitmarker_stream_key() -> String`), preserving armor metallic clank on armor/metal hits.
      - `TacticalHUD` refines hit indicator to ultra-thin minimal 4-tick `0.12s` flash (`get_hitmarker_style() -> Dictionary`).
    - **Warm-Muted Gritty Military Wartime Color Grading (`world/EnvironmentLighting.gd`, `assets/shaders/terrain_splat.gdshader`):**
      - Procedural `16x16x16` 3D Filmic Wartime LUT (`ImageTexture3D` on `Environment.adjustment_color_correction`, `0` extra Draw Calls, Forward Mobile / Metal safe), warm ochre/amber highlights, deep charcoal-olive shadows, desaturated daylight chapters (`sat 0.78-0.86`), smoky humid haze across `ch00..ch05`, and muted mossy grass + deep Tay Ninh laterite in `terrain_splat.gdshader`.
      - Exposed QA helpers: `EnvironmentLighting.has_wartime_color_lut() -> bool`, `EnvironmentLighting.get_wartime_lut_size() -> int`, `EnvironmentLighting.get_chapter_grading_profile() -> Dictionary`.
16. **Section 16: v4.0.0 Stage B Reusable Core & Phase 1 Vertical Slice Contracts (`ADR-0009`):**
    - **Frozen `GameConstants.gd` Stage B Values (`project.godot` `config/version="4.0.0"`):**
      - Chapter Pack & Manifest: `DLC_PACK_CH01_XA_MAT = "pack_ch01_xa_mat"`, `DLC_CH01_STAGE_B_MANIFEST_PATH = "res://assets/packs/pack_ch01_xa_mat/ch01_stage_b_manifest.json"`.
      - 5-Sector Streaming: `STAGE_B_SECTOR_ENEMY_CAP = 14`, `STAGE_B_SECTOR_RETIRE_LAG = 2`.
      - 2-Tier Hybrid Cinematics: `CINEMATIC_LETTERBOX_ASPECT = 2.39`, `CINEMATIC_FP_MAX_YAW_DEG = 30.0`, `CINEMATIC_FP_MAX_PITCH_DEG = 15.0`, `CINEMATIC_HOLD_SKIP_SEC = 1.25`, `FILM_GRAIN_BRIEFING_SHADER_PATH = "res://assets/shaders/film_grain_briefing.gdshader"`.
      - Humanitarian ROE & Escort Armor: `ROE_SANCTUARY_MAX_VIOLATIONS = 1`, `VEHICLE_TRACK_DAMAGE_HP_RATIO = 0.55`, `VEHICLE_TRACK_REPAIR_SEC = 10.0`.
      - Cinematic Subtitle Color Map: `SUBTITLE_SPEAKER_COLORS` (`QUAN-31=#E8E4D8`, `HUNG-30=#E5C16C`, `NAM-32=#8CC4A2`, `DUNG-33=#89B9D8`, `TRUC_BAN=#D9936A`, `XA_MAT=#D9936A`).
    - **Frozen `EventBus.gd` Additive Stage B Signals (`12` signals):**
      - `sector_changed(sector_index: int, sector_id: String, title_vi: String)`, `sector_retired(sector_index: int, sector_id: String)`.
      - `cinematic_started(sequence_id: String, tier: int)`, `cinematic_finished(sequence_id: String, skipped: bool)`, `cinematic_subtitle_shown(callsign: String, speaker: String, text: String, color_hex: String, duration: float)`.
      - `motion_briefing_started(briefing_id: String)`, `motion_briefing_finished(briefing_id: String, skipped: bool)`.
      - `roe_sanctuary_entered(zone_id: String, label_vi: String)`, `roe_sanctuary_exited(zone_id: String)`, `roe_violation_triggered(zone_id: String, weapon_id: String, reason_vi: String)`.
      - `vehicle_mobility_changed(vehicle_id: String, is_immobilized: bool, repair_progress: float)`.
      - `prologue_mode_requested(enabled: bool)`.
    - **Chapter-Pack Routing API (`core/DLCManager.gd` & `core/DataCatalog.gd` — 100% Wave 7 Backward Compatible):**
      - `DLCManager.PACK_ID_CH01_XA_MAT = "pack_ch01_xa_mat"`, `DLCManager.USER_AGENT = "ChienTruongTayNam77-Godot/4.0.0"`.
      - `DLCManager.get_chapter_pack_id(chapter_id: String) -> String`: matches manifest/installed packs via `required_for_chapters` / `optional_for_chapters` / `chapter_id` and canonically maps `"ch01_xa_mat_1977"` -> `"pack_ch01_xa_mat"`.
      - `DLCManager.is_chapter_pack_active(chapter_id: String) -> bool`: strictly returns `is_pack_mounted(pack_id)` (`false` when uninstalled, deleted, or incompatible).
      - `DLCManager.resolve_chapter_pack_asset(chapter_id: String, rel_path: String, fallback_path: String = "", allow_unmounted_dev_fallback: bool = true) -> String`: checks `res://assets/packs/<pack_id>/<rel_path>` when `is_pack_mounted(pack_id)` is true, or when `allow_unmounted_dev_fallback` is true on non-iOS local dev/CI builds (`not OS.has_feature("ios")`), falling back cleanly to `fallback_path` when unavailable (e.g. offline iOS Base `.ipa` without the `.pck` mounted).
      - `DLCManager.get_chapter_stage_b_manifest_path(chapter_id: String, allow_unmounted_dev_fallback: bool = true) -> String`: resolves `ch01_stage_b_manifest.json` (or `<prefix>_stage_b_manifest.json` / `stage_b_manifest.json`) inside the matching chapter pack, else `""`.
      - `DataCatalog.get_chapter_stage_b_manifest(chapter_id: String) -> Dictionary`: loads and deep-copies the Stage B manifest JSON via `DLCManager.get_chapter_stage_b_manifest_path()`, returning `{}` when absent. Legacy `DLCManager.get_chapter_override_path()` and `DataCatalog.get_chapter_with_dlc_override()` remain strictly unchanged for Wave 7 (`chapter_override.json`) compatibility.
    - **`SectorDirector` 5-Sector Streaming Contract (`gameplay/SectorDirector.gd`, `world/LevelBuilder.gd`):**
      - Optional Chapter JSON keys (legacy chapters without `sectors[]` run single-sector unchanged):
        - `sectors[]`: array of `{ "id": String, "index": int, "title_vi": String, "z_min": float, "z_max": float, "trigger_z": float, "sightline_cap_m": float, "enemy_cap": int, "checkpoint_id": String, "enemy_spawns": Array[Dictionary], "supply_pos": [x, y, z] }`.
        - `occluders[]`: array of `{ "id": String, "pos": [x, y, z], "size": [w, h, d], "rot_y_deg": float, "sector_index": int }` instantiated as `OccluderInstance3D` nodes.
        - `checkpoints[]`: array of `{ "id": String, "sector_index": int, "objective_index": int, "label_vi": String, "pos": [x, y, z], "yaw_deg": float }` persisted via `user://cttn77_checkpoint.json`.
      - Hard runtime caps: concurrent active enemies NEVER exceed `STAGE_B_SECTOR_ENEMY_CAP = 14`; cleared sectors with `sector_index <= current_sector_index - STAGE_B_SECTOR_RETIRE_LAG` (`retire_lag = 2`) retire distant corpses/casings/debris and emit `EventBus.sector_retired(sector_index, sector_id)`; forward sector entry emits `EventBus.sector_changed(sector_index, sector_id, title_vi)`.
    - **`CinematicSequencer` Tier-1 In-Engine 3D Schema (`gameplay/CinematicSequencer.gd`):**
      - Chapter JSON `cinematics`: `{ "opening": SequenceDict, "closing": SequenceDict }` (plus optional named mid-mission sequences).
      - `SequenceDict`: `{ "id": String, "tier": 1, "duration_sec": float, "letterbox_aspect": float (2.39), "skippable": bool, "hold_skip_sec": float (1.25), "music_cue": String, "fade_music_on_end_sec": float, "shots": Array[ShotDict], "subtitles": Array[SubtitleCueDict], "actor_clips": Array[ActorClipDict] }`.
      - `ShotDict`: `{ "start_sec": float, "end_sec": float, "mode": "fp_semi_free" | "spline" | "static_prop_closeup" | "over_shoulder", "pos": [x, y, z], "look_at": [x, y, z], "waypoints": Array, "max_yaw_deg": float (<= 30.0), "max_pitch_deg": float (<= 15.0), "fov": float }`.
      - `SubtitleCueDict`: `{ "start_sec": float, "duration_sec": float, "callsign": String, "speaker": String, "text": String, "color_hex": String, "sfx_key": String, "ptt": bool }`.
      - `ActorClipDict`: `{ "actor_id": String, "clip": String, "start_sec": float, "pos": [x, y, z], "yaw_deg": float }`.
      - Hard invariants: ZERO `.ogv` video files; ZERO robotic TTS; cutscene music fades cleanly to `0%` (`-80 dB`) before active combat control resumes (preserving Pure MilSim Zero-Battle-Music); Hold-to-Skip duration `CINEMATIC_HOLD_SKIP_SEC = 1.25s`; emits `cinematic_started(id, 1)`, `cinematic_subtitle_shown(...)`, `cinematic_finished(id, skipped)`.
    - **`MotionBriefingPlayer` Tier-2 2.5D Parallax & Tactical Map Schema (`ui/MotionBriefingPlayer.gd`):**
      - Chapter JSON `motion_briefing`: `{ "id": String, "tier": 2, "duration_sec": float, "skippable": bool, "hold_skip_sec": float (1.25), "shader_path": String (FILM_GRAIN_BRIEFING_SHADER_PATH), "music_cue": String, "telemetry_lines": Array[String], "map_arrows": Array[Dictionary], "plates": Array[PlateDict], "subtitles": Array[SubtitleCueDict] }`.
      - `PlateDict`: `{ "id": String, "asset_rel_path": String, "start_sec": float, "end_sec": float, "pan_from": [x, y], "pan_to": [x, y], "zoom_from": float, "zoom_to": float, "rain_intensity": float }` resolved via `DLCManager.resolve_chapter_pack_asset()` with clean base fallback.
      - `map_arrows[]`: `{ "start_sec": float, "end_sec": float, "from_uv": [u, v], "to_uv": [u, v], "color_hex": String, "label": String }` rendered via `VectorIconDrawer` (0-Emoji Gate).
      - Emits `motion_briefing_started(id)`, `cinematic_subtitle_shown(...)`, and `motion_briefing_finished(id, skipped)`; fades briefing music to `0%` prior to combat drop-in.
    - **`ROE Sanctuary Zone` Schema (`gameplay/ROESanctuaryZone.gd`, `gameplay/MissionDirector.gd`):**
      - Chapter JSON `roe_zones[]`: `{ "id": String, "label_vi": String, "center": [x, y, z], "radius": float, "bounds_min": [x, y, z], "bounds_max": [x, y, z], "forbidden_weapons": ["m79", "b41", "frag", "mortar"], "max_violations": int (default ROE_SANCTUARY_MAX_VIOLATIONS = 1) }`.
      - Emits `EventBus.roe_sanctuary_entered(zone_id, label_vi)` / `EventBus.roe_sanctuary_exited(zone_id)` on player boundary crossing; explosive detonations inside a sanctuary zone emit `EventBus.roe_violation_triggered(zone_id, weapon_id, reason_vi)` and trigger mission failure once violation count reaches `max_violations` (smoke & small arms remain permitted).
    - **`Vehicle Escort Mobility` Contract (`gameplay/VehicleController.gd`):**
      - Public API for armored escort chapters (`T-54` / `M113`):
        - `is_immobilized() -> bool`: `true` while track-damaged / mobility-killed (auto-triggers when hull HP ratio `<= VEHICLE_TRACK_DAMAGE_HP_RATIO = 0.55` or on explicit `apply_track_damage()`).
        - `get_repair_progress() -> float`: normalized `[0.0..1.0]` field track repair progress over `VEHICLE_TRACK_REPAIR_SEC = 10.0s`.
        - `apply_track_damage(amount: float = 0.0) -> void`: inflicts track damage, immobilizes hull locomotion while preserving defensive turret fire, initiates field repair, and emits `EventBus.vehicle_mobility_changed(vehicle_id, is_immobilized, repair_progress)`.
    - **`ch00` Guided Campaign Prologue Toggle Contract (`ch00_thao_truong`):**
      - Dual-mode contract preserving 100% compatibility with Wave 1–14 Firing Range tests:
        - Free Firing Range (default, `prologue_mode = false`): unchanged `ch00_thao_truong` 6-target sandbox & 5-weapon rack.
        - Guided Prologue (`EventBus.prologue_mode_requested(true)`): plays 1975–1977 Tier-2 flashback montage -> `HUNG-30` field inspection -> camp alarm departure transitioning directly into `ch01_xa_mat_1977`.
