# Game Design Document (GDD) — Chien Truong Tay Nam 77-79

- **Title:** Chien Truong Tay Nam 77-79: Tieu Doi Xung Kich
- **Genre:** Single-Player Tactical Realism First-Person Shooter (Campaign + Sandbox)
- **Platform:** iPhone (iOS 16+, SideStore unsigned `.ipa`, Native Metal, 60 FPS, 100% offline base + optional `.pck` DLC)
- **Current Shipped Version:** `v3.6.0` (117.86 MB Base IPA)
- **Owner:** `ld-historian` (approved by Founder)

---

## 1. Design Pillars

1. **Authentic 1977-1979 Historical Grounding:** Every campaign chapter mirrors real satellite terrain, horizon landmarks, weather, foliage, and combat phases of the Southwestern Border Defense Campaign (1977-1979).
2. **Deliberate Tactical Realism (Not Arcade Run-and-Gun):** Slow movement, real cover discipline on both sides, ballistic drop, manual bandage healing, fair enemy perception, and zero parachute flares cluttering night combat.
3. **Autonomous Squad Brotherhood (Tieu Doi 3):** Three AI squadmates fight independently using cover, bounding overwatch, and suppression (Call of Duty-style autonomy) while still honoring direct squad orders and 1-tap tactical pings.
4. **Tactile Mobile FPS Craft:** Crisp per-weapon recoil with spring recovery, distinct 16-clip 10-finger FP holds/reloads with mechanical sub-part animation, customizable touch HUD, and a rock-solid fixed movement joystick.
5. **Lightweight Base, Limitless Expansion:** Base `.ipa` stays `< 150 MB` forever and plays 100% offline; heavy DEM maps, 2K PBR packs, and Vietnamese radio voice-overs stream on demand as verified `.pck` modules from GitHub Releases.

---

## 2. Core Gameplay Loop & Movement Pacing

- **Loop:** Recon & ping threats -> advance cover-to-cover -> suppress/flank with Tieu Doi 3 -> breach fortifications (B41/M79/82mm mortar) -> drag-revive downed allies or self-bandage -> capture objective / defend position.
- **Movement Speeds & Stances (`PlayerController.gd`):**
  - Walk: `<= 3.3 m/s`
  - Sprint: `<= 5.4 m/s`
  - Prone crawl: `<= 1.1 m/s`
  - Arcade slide: **Removed** (enum slot retained only for compatibility; no slide action).
  - Auto-Peek (automatic corner lean near cover), Vault, Drag-Revive (`2.6s`).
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

| Chapter ID | Title | Location & Era | Status | DLC Pack (`v4.0+`) |
| :--- | :--- | :--- | :---: | :--- |
| `ch00_thao_truong` | Thao Truong Thuc Dia | Tay Ninh training ground, 1977 (daylight sandbox) | Shipped (Base IPA) | Always in Base |
| `ch01_xa_mat_1977` | Xa Mat - Tan Lap | `11.57 N, 105.87 E`, night monsoon, 24-25/09/1977 | Shipped (v1-v3 base) | `pack_ch01_xa_mat` |
| `ch02_lo_go_1977` | Lo Go - Xom Giu / Trang Chien | `11.61 N, 105.94 E`, dawn mist, late 1977 | Shipped (v1-v3 base) | `pack_ch02_lo_go` |
| `ch03_ba_chuc_1978` | Ba Chuc - Nui Tuong | `10.50 N, 104.90 E`, overcast smoke, 04/1978 | Shipped (v1-v3 base) | `pack_ch03_ba_chuc` |
| `ch04_ben_soi_1978` | Ben Soi - Song Vam Co Dong | `11.27 N, 106.05 E`, crimson dusk, 12/1978 | Shipped (v1-v3 base) | `pack_ch04_ben_soi` |
| `ch05_phnom_penh_1979` | Phnom Penh - Cua Ngo Thu Do | `11.55 N, 104.92 E`, harsh dry sun, 07/01/1979 | Shipped (v1-v3 base) | `pack_ch05_phnom_penh` |
| `ch06_neak_loeung` | Ben Pha Neak Loeung (QL1) | `11.26 N, 105.28 E`, Mekong crossing, 04-06/01/1979 | Planned (`v4.0+`) | `pack_ch06_neak_loeung` |
| `ch07_moc_bai` | Moc Bai - Duong 22 / Snuol | `11.07 N, 106.17 E`, rubber plantation, late 1978 | Planned (`v4.0+`) | `pack_ch07_moc_bai` |
| `ch08_phu_quoc_kpx` | Phu Quoc - Kong-pong Xom | `10.61 N, 103.52 E`, amphibious landing, 07/01/1979 | Planned (`v4.0+`) | `pack_ch08_phu_quoc` |

*(Detailed satellite terrain notes live in `ROADMAP.md` Section 3.1.)*

---

## 5. Next Milestone Vision (`v4.0.0+`)
- Satellite DEM terrain + enterable Indochina architecture (stilt houses, Chùa Phi Lai colonnades, A-frame bunkers with firing slits).
- Vietnamese radio voice-over (PRC-25 / P-105 filter) & Spatial Audio 2.0 (`pack_audio_hq.pck`).
- Destruction 2.0 (localized wall breach holes) + mountable 12.7mm DShK & T-54 gunner station.
- Chapters 6-8 expansion, Hardcore MilSim mode (no crosshair), iPhone Gyroscope & Bluetooth gamepad support, and endless Outpost Defense mode.
