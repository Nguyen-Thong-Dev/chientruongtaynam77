# ADR-0007: Core-First Pure MilSim AAA Foundation Before Deferred Story & World DLCs

- **Status:** Accepted (`2026-12-17`)
- **Owner:** Founder / Executive Producer

## Context
Building a Call of Duty-caliber single-player narrative FPS on mobile requires mastering two distinct layers:
1. **The Core Game Engine & Tactile FPS Foundation:** anatomical first-person hands/fingers and weighty weapon kinesthetics, clean and responsive mobile FPS controls/sensitivity/gyroscope, real runtime graphics presets/FOV/FPS, fair tactical AI, high-resolution PBR & reusable enterable architecture, and a rock-solid cinematic/setpiece/checkpoint runtime.
2. **Deep Historical Story Campaign & World Environments:** authored chapter-by-chapter scripts, satellite DEM terrain, bespoke landmarks, and chapter-specific `.pck` DLC environments.

Expanding detailed story chapters and heavy historical maps while core weapon rigs, controls, settings, graphics presets, or AI are still immature causes costly rework across every chapter. Furthermore, the Founder explicitly directed that the core gameplay identity must remain **Pure MilSim Realism** (deliberate heavy pacing, no arcade Auto-Fire, no 1-Tap ADS+Fire, no arcade Slide) and that **Stage A should iterate across as many versions (`v3.8.0`, `v3.9.0`, `v3.10.0+`) as needed** rather than forcing Stage B onto `v4.0.0` prematurely.

## Decision
Adopt a strict **2-Stage Sequenced Production Doctrine** with an explicit **Founder Stage Gate**:

### 1. Stage A — Core Pure MilSim AAA Foundation (ACTIVE: `v3.0.0`–`v3.7.0 DONE`, `v3.8.0` -> `v3.9.0` -> `v3.x+` Open Runway)
- Focus 100% of studio sprints on perfecting the reusable AAA mobile FPS foundation in Base `.ipa` (`< 150 MB`) + shared optional core upgrade packs (`pack_audio_hq.pck`, `pack_hd_textures.pck`), verified directly on `ch00_thao_truong` and gated by Dual Independent QA (`qa-code-auditor` + `qa-gameplay-tester`).
- **Locked Core Feel Identity (Pure MilSim Realism):**
  - Grounded heavy tactical pacing; strictly NO `auto_fire_on_target` (dead variable removed), NO 1-Tap ADS+Fire, and NO arcade Slide.
  - Aim Assist must pass strict line-of-sight checks (`MASK_AI_LOS`) so reticle friction/pull never locks through walls or cover.
- **`v3.8.0` (Next Milestone — FP Rig/Kinesthetics, 4-Tab FPS Settings, Manual Lean & Firing Range):**
  - `TN-380`: Anatomical FP Rig & finger/thumb/wrist refit in Blender (`fp_arms.glb`) directly fitted to all 5 weapon meshes (`AKM`, `RPD`, `B41`, `M79`, `K54`, authentic trigger-finger placement & pull) + MilSim AAA Weapon Kinesthetics (per-weapon weighted second-order spring inertia for sway/bob/landing/recoil, distinct ADS & Draw/Holster speeds, Tactical vs Empty Reload with `+1` chambered round on closed-bolt AKM/K54, Weapon Inspect / Mag Check).
  - `TN-381`: Clean 4-Tab Mobile FPS Settings UI (`PauseAndSettingsUI` + `CampaignState`):
    - **Sensitivity & Gyro (Clean & Focused):** 3 core sliders (**Hipfire Look**, **ADS Iron-Sight**, **Firing Look**), **Invert Y**, **Fixed Speed** viewport-normalized touch rotation, and **iPhone Gyroscope** (`Off / ADS Only / Always` + 1 shared Gyro sensitivity slider).
    - **Graphics & Display (1-Tap Presets):** 4 one-tap Graphics Presets (**Low / Medium / High / Ultra**) genuinely controlling Forward Mobile/Metal runtime Render Scale, Shadows, Anti-Aliasing, Glow/Post-FX, and `CombatVFXManager` pool caps under the hood, plus **FPS (`30 / 60 / 120` ProMotion)**, **FOV (`65-90 deg`)**, **Brightness**, and **FPS Counter** toggle.
    - **Combat Difficulty:** 3 tiers (**Chien Si / Cuu Binh / Thuc Te**) scaling enemy accuracy, reaction, and lethality.
  - `TN-382`: **Manual Lean Left/Right** buttons (toggleable Tap/Hold, integrated into `HUDLayoutEditorUI`, alongside Auto-Peek), **Aim Assist LOS wallhack fix** (`MASK_AI_LOS`), and removal of dead `auto_fire_on_target`.
  - `TN-383`: Upgrade **`ch00_thao_truong`** into a live **MilSim Firing Range & Sensitivity Testbed** (15m/30m/50m/80m targets, moving targets, instant 5-weapon swap rack).
- **`v3.9.0` (Core AI 2.0, 2K PBR Visuals, Enterable Architecture Kit & Narrative Core):**
  - `TN-390`: Squad & Enemy Tactical AI 2.0 (grenade evasion, smarter flanking, 2-hand AI weapon grip & smoother hit-reaction animations).
  - `TN-391`: Real 2K PBR & sharp HDRI **`pack_hd_textures.pck`** + live Graphics-tab toggle.
  - `TN-392`: Modular enterable Indochina architecture kit (stilt house, colonnade, A-frame firing-slit bunker) verified on `ch00_thao_truong`.
  - `TN-393`: Core Cinematic/Setpiece Director & Mid-Mission Checkpoint/Progression engine (ready to mount future Stage B story chapters cleanly).
- **`v3.10.0+` (Open Core Polish Runway):** Stage A continues across additional `v3.x+` versions as needed (e.g., further ballistics/destruction polish, emplacement/vehicle interaction, or iPhone playtest findings) until the Founder explicitly approves the Stage A Core Gate.

### 2. Stage B — Detailed Story Campaign, Historical Settings & Satellite DEM Map DLCs (DEFERRED — Version TBD)
- **Not hardcoded to `v4.0.0`:** Stage B begins ONLY after the Founder signs off Stage A and assigns Stage B's version number.
- Delivers deeply authored 1977-1979 campaign story chapters, satellite DEM terrain, historical landmarks, scripted setpieces, and chapter voice-overs as modular Asset-Only `.pck` DLCs (`Act I: Xa Mat / Lo Go / Ba Chuc`, `Act II: Ben Soi / Phnom Penh`, `Expansion Ch06-Ch08: Neak Loeung / Moc Bai / Phu Quoc`, plus `Endless Outpost Defense`).

## Consequences
- Every engineering Wave focuses deeply on one core layer at a time with maximum MilSim craft and zero cross-chapter rework.
- Settings UI stays clean, fast, and uncluttered on iPhone while real engine knobs do heavy lifting under the hood.
- Future Stage B historical campaign DLCs plug into a thoroughly battle-tested AAA mobile FPS engine without dragging Base `.ipa` past `150 MB`.

## Amendment (v3.10.3 -- Founder Combat Feel Directive)
- **Date:** `2026-12-18`
- **Clarification:** While **Auto-Fire** (`auto_fire_on_target` -- automatic firing without pressing the trigger) and **Arcade Slide** remain permanently banned from the codebase and `CampaignState`, the Founder explicitly directed three mobile gunplay refinements for Stage A (`v3.10.3`) to deliver responsive, authentic iPhone touch combat:
  1. **Crosshair-Free True 3D Iron Sights (`GameConstants.SHOW_VIRTUAL_CROSSHAIR = false`):** removes the floating 4-line virtual hipfire crosshair so players aim directly through 3D weapon iron sights (retaining clean hitmarker feedback).
  2. **Call of Duty-Style Fire-Triggers-ADS (`CampaignState.auto_ads_on_fire = true`, persisted default `true`):** holding the Fire trigger smoothly raises true 3D iron sights and releasing Fire returns to hipfire (unless manual ADS is toggled/held), superseding the original ban on 1-Tap ADS+Fire while preserving full manual trigger discipline (the weapon NEVER fires without the player pressing Fire).
  3. **Auto-Reload When Empty (`GameConstants.AUTO_RELOAD_EMPTY_DELAY_SEC = 0.16s`):** automatically initiates reload when an equipped weapon reaches `mag == 0 and reserve > 0`.
