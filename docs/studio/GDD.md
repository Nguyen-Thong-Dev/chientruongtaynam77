# Game Design Document (GDD) — Chien Truong Tay Nam 77-79

- **Title:** Chien Truong Tay Nam 77-79: Tieu Doi Xung Kich
- **Genre:** Single-Player Tactical Realism First-Person Shooter (Campaign + Sandbox)
- **Platform:** iPhone (iOS 16+, SideStore unsigned `.ipa`, Native Metal, 60 FPS, 100% offline base + optional `.pck` DLC)
- **Current Shipped Version:** `v3.7.0` (`118.38 MB` Base IPA + `8.11 MB` `pack_audio_hq.pck`)
- **Owner:** `ld-historian` (approved by Founder)

---

## 1. Design Pillars

1. **Authentic 1977-1979 Historical Grounding:** Every campaign chapter mirrors real satellite terrain, horizon landmarks, weather, foliage, and combat phases of the Southwestern Border Defense Campaign (1977-1979).
2. **Pure MilSim Realism (Zero Arcade Compromises):** Deliberate grounded movement, real cover discipline on both sides, ballistic drop, manual bandage healing, fair enemy perception, LOS-checked Aim Assist, zero parachute flares, and strictly **NO Auto-Fire, NO 1-Tap ADS+Fire, and NO arcade Slide**.
3. **Autonomous Squad Brotherhood (Tieu Doi 3):** Three AI squadmates fight independently using cover, bounding overwatch, and suppression (Call of Duty-style autonomy) while still honoring direct squad orders and 1-tap tactical pings.
4. **Tactile Mobile FPS Craft:** Anatomical 10-finger FP hand/trigger rigging fitted to each weapon mesh, weighty per-weapon spring kinesthetics, Tactical vs Empty reloads (`+1` chambered on AKM/K54), Weapon Inspect, Manual Lean alongside Auto-Peek, clean 4-tab FPS Settings (3-slider sensitivity + Gyro, 1-tap 4-tier Graphics presets + 120 FPS/FOV/Brightness, 3-tier Difficulty), customizable touch HUD, and a rock-solid fixed movement joystick.
5. **Lightweight Base, Limitless Expansion:** Base `.ipa` stays `< 150 MB` forever and plays 100% offline; heavy DEM maps, 2K PBR packs, and HQ audio/VO stream on demand as verified Asset-Only `.pck` modules from GitHub Releases.
6. **Core-First Foundation -> Deferred Story & World DLCs (`ADR-0007`):** Perfect the reusable Pure MilSim FPS foundation across Stage A (`v3.8.0` -> `v3.9.0` -> `v3.x+`, validated on `ch00_thao_truong`) before opening Stage B (`Version TBD`) for deep chapter-by-chapter story scripting and satellite DEM historical map DLCs.

---

## 2. Core Gameplay Loop & Movement Pacing

- **Loop:** Recon & ping threats -> advance cover-to-cover -> suppress/flank with Tieu Doi 3 -> breach fortifications (B41/M79/82mm mortar) -> drag-revive downed allies or self-bandage -> capture objective / defend position.
- **Movement Speeds & Stances (`PlayerController.gd`):**
  - Walk: `<= 3.3 m/s`
  - Sprint: `<= 5.4 m/s`
  - Prone crawl: `<= 1.1 m/s`
  - Arcade slide: **Removed** (enum slot retained only for compatibility; no slide action).
  - Auto-Peek (automatic corner lean near cover) + planned Manual Lean Left/Right (`v3.8.0`), Vault, Drag-Revive (`2.6s`).
  - Combat Difficulty (`v3.8.0`): 3 tiers (**Chien Si / Cuu Binh / Thuc Te**) scaling enemy accuracy, reaction, and lethality.
  - Foliage stealth: `stealth_factor <= 0.35` crouching, `<= 0.20` prone.
  - Self-bandage: `2.5s` when HP `< 75%` (passive regen capped at `<= 45%`).
  - 82mm Mortar Designator: `1.6s` lock, `22.0s` cooldown; trigger strictly locked while binoculars are active.

---

## 3. Arsenal & Tieu Doi 3 Roster

### Weapons (`data/weapons.json`)
| ID | Weapon | Role & Feel | Mechanical Sub-Parts Animated |
| :--- | :--- | :--- | :--- |
| `akm` | AKM (7.62x39) | Balanced assault rifle; `AUTO`/`SEMI`; punchy controlled recoil (`pitch 0.72, kick_z 0.018`, peak 10sh `< 12 deg`) | `Magazine`, `BoltCarrier`, `SelectorSwitch` |
| `rpd` | RPD (7.62x39 LMG) | Heavy suppression; 100-round drum; `pitch 0.78, kick_z 0.016`; dramatic stability when prone with bipod | `DrumMag`, `TopCover`, `Bipod` (`+90 deg` in-place) |
| `b41` | B41 / RPG-7 | Anti-armor & bunker breach; `backblast` jet | `PG7_Warhead` (hidden on fire, reloaded from front) |
| `m79` | M79 (40mm) | Grenade launcher; `6m` minimum arming safety distance | `HingedBarrel` (break-action), `Shell40mm` |
| `k54` | K54 / TT-33 | Sidearm backup; fast draw/reload | `Slide` (locks back when empty) |

### Gadgets & Ballistics
- Frag grenade (`F1`), Smoke grenade (blocks `MASK_AI_LOS` via `LAYER_SMOKE_OCCLUDER`), 82mm mortar strike.
- Physical ballistic drop; bullets penetrate `LAYER_FOLIAGE_HIT` spawning leaf bursts without stopping; 9 surface impact materials (`DIRT`, `WOOD`, `BRICK`, `SANDBAG`, `METAL`, `FLESH`, `WATER`, `ROCK`, `FOLIAGE`).

### Tieu Doi 3 (`data/squad.json`)
- **Player** (Rifleman / squad lead): customizable loadout preserved from Main Menu into combat.
- **`HUNG-30`** (`leader`): tactical command voice, AKM.
- **`NAM-32`** (`support`): RPD suppression fire.
- **`DUNG-33`** (`engineer_medic`): default `akm_rifle.glb`, swaps to `b41_rpg7.glb` only during rocket launch, revives/breaches.

---

## 4. Campaign & Sandbox Map Roster

| Chapter ID | Title | Location & Era | Status | DLC Pack (`Stage B TBD`) |
| :--- | :--- | :--- | :---: | :--- |
| `ch00_thao_truong` | Thao Truong Thuc Dia | Tay Ninh training ground, 1977 (daylight Firing Range & Core Testbed) | Shipped (Base IPA) | Always in Base |
| `ch01_xa_mat_1977` | Xa Mat - Tan Lap | `11.57 N, 105.87 E`, night monsoon, 24-25/09/1977 | Shipped (v1-v3 base) | `pack_ch01_xa_mat` |
| `ch02_lo_go_1977` | Lo Go - Xom Giu / Trang Chien | `11.61 N, 105.94 E`, dawn mist, late 1977 | Shipped (v1-v3 base) | `pack_ch02_lo_go` |
| `ch03_ba_chuc_1978` | Ba Chuc - Nui Tuong | `10.50 N, 104.90 E`, overcast smoke, 04/1978 | Shipped (v1-v3 base) | `pack_ch03_ba_chuc` |
| `ch04_ben_soi_1978` | Ben Soi - Song Vam Co Dong | `11.27 N, 106.05 E`, crimson dusk, 12/1978 | Shipped (v1-v3 base) | `pack_ch04_ben_soi` |
| `ch05_phnom_penh_1979` | Phnom Penh - Cua Ngo Thu Do | `11.55 N, 104.92 E`, harsh dry sun, 07/01/1979 | Shipped (v1-v3 base) | `pack_ch05_phnom_penh` |
| `ch06_neak_loeung` | Ben Pha Neak Loeung (QL1) | `11.26 N, 105.28 E`, Mekong crossing, 04-06/01/1979 | Deferred (`Stage B TBD`) | `pack_ch06_neak_loeung` |
| `ch07_moc_bai` | Moc Bai - Duong 22 / Snuol | `11.07 N, 106.17 E`, rubber plantation, late 1978 | Deferred (`Stage B TBD`) | `pack_ch07_moc_bai` |
| `ch08_phu_quoc_kpx` | Phu Quoc - Kong-pong Xom | `10.61 N, 103.52 E`, amphibious landing, 07/01/1979 | Deferred (`Stage B TBD`) | `pack_ch08_phu_quoc` |

*(Detailed satellite terrain notes live in `ROADMAP.md` Section 3.1.)*

---

## 5. Sequenced Roadmap Vision (`ADR-0007`)
- **Stage A — Core Pure MilSim Foundation (Active Priority: `v3.8.0` -> `v3.9.0` -> `v3.x+`):**
  - **`v3.8.0`:** Anatomical Blender FP hand/finger/trigger refit across all 5 weapons + MilSim spring kinesthetics, Tactical vs Empty Reload (`+1` chambered on AKM/K54), Draw/Holster & Weapon Inspect; 4-tab Settings UI (3-slider sensitivity + Gyroscope, 1-tap 4-tier Graphics presets + 30/60/120 FPS + FOV + Brightness + FPS counter, 3-tier Combat Difficulty); Manual Lean Left/Right; Aim Assist `MASK_AI_LOS` wallhack fix; `ch00_thao_truong` Firing Range upgrade.
  - **`v3.9.0`:** Squad & Enemy Tactical AI 2.0 (grenade evasion, smarter flanking, 2-hand AI weapon grip & smoother hit-reaction); `pack_hd_textures.pck` (2K PBR + sharp HDRIs); modular enterable Indochina architecture kit verified on `ch00`; Core Cinematic/Setpiece Director & Mid-Mission Checkpoint engine.
  - **`v3.10.0+`:** Open Core Polish runway until Founder signs off Stage A Gate.
- **Stage B — Detailed Story Campaign & Satellite DEM World DLCs (Deferred — Version TBD, Post-Stage A Gate):**
  - Deeply authored historical campaign chapters & satellite DEM terrains (`Act I: Ch01-Ch03`, `Act II: Ch04-Ch05`, `Ch06-Ch08` expansion), Endless Outpost Defense, and optional advanced combat expansions (Destruction 2.0, mountable 12.7mm DShK & T-54 gunner).
