# Sprint Board — Tay Nam 77 Game Studio

> **Current Shipped Version:** `v3.10.0` + `dlc-v3.10.0` (Stage A Core AAA Real-Recording Audio Overhaul: 100% pure CC0 1.0 / PD real live-fire & field recordings across `109` Base WAVs `8.03 MiB` + `pack_audio_hq.pck v2.0.0` `257` Asset-Only 44.1 kHz files with 6 real AK-47 takes, 12 real brass casing takes, 38-44s stereo Borneo rainforest/monsoon/war/CC0 music loops, real PRC-25 radio static with 0 robotic TTS voices; `AudioManager.gd` HDR Dynamic Mixing, Indoor vs Outdoor enterable acoustics & Close/Mid/Far distance layers; `700/700` Headless Waves 1-12 + `256/256` Live Vulkan PASS, Combat `190-197 / 350` DC, `0` leaks, Dual QA `PASS_WITH_P2` + `PASS`).
> **Active Focus:** **Stage A — Open Core Runway (`v3.11.0+`, `ADR-0007`)**. `v3.8.0`, `v3.9.0`, and `v3.10.0` + `dlc-v3.10.0` are complete and signed off; ready for Founder iPhone playtests before queueing `v3.11.0+` or closing Stage A. **Stage B (Story & World DEM DLCs)** remains deferred (`Version TBD`) until Founder signs off Stage A.

---

## Backlog — Stage A: Core Pure MilSim Foundation (ACTIVE PRIORITY, `ADR-0007`)

> **Rule:** Complete and polish Stage A across as many `v3.x+` milestones as needed until Founder approves the Stage A Core Gate. Pure MilSim Realism identity locked (NO Auto-Fire, NO 1-Tap ADS+Fire, NO arcade Slide).

| ID | Milestone | Summary | Lead Dept | Supporting Depts |
| :--- | :---: | :--- | :--- | :--- |
| `TN-3XX` | `v3.11.0+` | Open Stage A Core Polish Runway (additional MilSim core iterations based on iPhone playtests until Founder Stage Gate sign-off) | All | `qa-gameplay-tester`, `qa-code-auditor` |

---

## Backlog — Stage B: Story Campaign, Historical Worlds & Satellite DEM DLCs (DEFERRED — Version TBD)

> **Stage Gate (`ADR-0007`):** Do NOT schedule or execute Stage B tickets until the Founder explicitly signs off Stage A and assigns Stage B's release version (not hardcoded to `v4.0.0`).

| ID | Milestone | Summary | Lead Dept | Supporting Depts |
| :--- | :---: | :--- | :--- | :--- |
| `TN-B01` | `TBD` | Act I Historical Story & Satellite DEM DLC (`pack_ch01_xa_mat`, `pack_ch02_lo_go`, `pack_ch03_ba_chuc`) + scripted setpieces & chapter VO | `ld-historian` | `art-blender-lead`, `eng-ai-world`, `eng-ux-av` |
| `TN-B02` | `TBD` | Act II Historical Story & Satellite DEM DLC (`pack_ch04_ben_soi`, `pack_ch05_phnom_penh`) + combined-arms setpieces | `ld-historian` | All |
| `TN-B03` | `TBD` | Chapters 6-8 Expansion DLC: Neak Loeung, Moc Bai, Phu Quoc - Kong-pong Xom (`.pck`) | `ld-historian` | All |
| `TN-B04` | `TBD` | Endless Outpost Defense mode + offline personal bests | `eng-ai-world` | `eng-ux-av`, `eng-platform-devops` |
| `TN-B05` | `TBD` | Optional Advanced Combat Expansion: Destruction 2.0 (localized breach holes) + mountable 12.7mm DShK & T-54 gunner | `eng-gameplay` | `eng-ai-world`, `art-blender-lead` |

---

## Ready
*(Open Stage A runway — awaiting Founder iPhone playtest feedback on `v3.10.0` before queueing `v3.11.0+` or signing off the Stage A Core Gate.)*

---

## In Progress
*(Empty — `v3.10.0` + `dlc-v3.10.0` complete.)*

---

## In QA
*(Empty — `0` open `P0`/`P1`; dual independent QA sign-off `PASS_WITH_P2` + `PASS`.)*

---

## Done (Recent Releases)
- **`v3.10.0` / `dlc-v3.10.0` (2026-12-18) — Stage A Core AAA Real-Recording Audio Overhaul & Dynamic Acoustic Engine (`TN-3A0`..`TN-3A3`):**
  - **`TN-3A0` / `TN-3A1` (100% Pure CC0 Real-World Recordings & Studio Mastering):** Authored `tools/audio/fetch_real_cc0_audio.py` & `master_aaa_audio.py` (using Blender 5.3 `libsndfile`, Hybrid MilSim + iPhone `85-160 Hz` punch mastering, `0` clips across all `364/364` audio files, `112`-row pure CC0 1.0/PD ledger in `docs/studio/AUDIO_LICENSES.md`) producing **`109` Base IPA real-recording WAVs** (`assets/audio/`, `8.03 MiB`, keeping Base `.ipa < 130 MB`) AND **`pack_audio_hq v2.0.0`** (`257` Asset-Only 44.1 kHz files, `39.55 MiB` raw: `99` SFX WAVs + `146` real multi-take variants incl. 6 AK-47 shots `crest 16.8 dB / bw99 14.1 kHz` & 12 brass casing takes `crest 25.3 dB` + `10` long `38-44s` seamless stereo OGG loops incl. Borneo rainforest, monsoon rain, distant war & CC0 tactical music, plus real PRC-25 radio static/squelch with **`vo/` TTS directory permanently deleted**), plus Before/After HTML5 Audition Board (`scratch/v310_audio_audition.html`).
  - **`TN-3A2` / `TN-3A3` (`AudioManager.gd` Dynamic Acoustics & `DLCManager` Subfolder Routing):** Added **HDR Dynamic Mixing** (`-8.5 dB` attack `15ms`/release `340ms`, strictly frozen when paused), **Indoor vs Outdoor Acoustics** wired to `BattleLevel` -> `LevelBuilder.is_point_inside_enterable()` (4 dedicated indoor tails), **Close/Mid/Far Distance-Layered Weapon Acoustics** (`28m / 75m`, 4 dedicated far crack streams stripping unreal distant bolt clicks), and zero-TTS PRC-25 radio carrier cues; upgraded `DLCManager.resolve_audio_path()` for `ambience/` & `sfx/` v2.0.0 subfolders.
  - **Verification:** Dual independent read-only QA sign-off (`qa-code-auditor`: **`PASS_WITH_P2`** `0 P0/P1`, `364/364` waveform & `112/112` CC0 verified; `qa-gameplay-tester`: **`PASS`** `0 P0/P1/P2`), **Wave 1-12 Headless `700/700` PASS**, **Live Vulkan Wave 12 `54/54` + Wave 11 `76/76` + Wave 9 `114/114` + Probe `12/12` PASS**, Combat `190-197 / 350` DC, Pause Tab 3 `208 / 350` DC, `ResourceManagerUI` `309 / 350` DC, `0` orphan leaks, CI upgraded to `[12/12]`.
- **`v3.9.0` / `dlc-v3.9.0` (2026-12-17) — Stage A Core AI 2.0, Real 2K PBR/HDRI DLC, Enterable Indochina Kit & Setpiece/Checkpoint Engine (`TN-390`..`TN-393`):**
  - **`TN-390` (Tactical AI 2.0 & 2-Hand Character Rigs):** Added `EventBus.grenade_threat_active`/`grenade_threat_cleared` live broadcast (`ProjectileBallistics.gd`), `EVADE_GRENADE` physical sprint escape with `run18 == 0` and dual-side coordinated flanking (`>= 6m` separation) on both `EnemyAIController.gd` & `SquadAIController.gd`, rebuilt `soldier_vn_body.glb` & `enemy_kr_body.glb` (`53` bones, `14` clips, analytical 2-bone left-arm IK reducing handguard error `0.3555m -> 0.0519m`), and added directional 2nd-order spring hit-flinch + smooth `0.14s` crossfades on `CharacterRigAnimator.gd`.
  - **`TN-391` (Real 2K PBR & Sharp 2K HDRI `pack_hd_textures.pck` v1.1.0):** Authored `tools/pipeline/generate_hd_textures_pack.py` producing `29` strictly Asset-Only files (`7` 2K PBR terrain/architecture sets with VRAM ASTC/BPTC `.import` compression + mipmaps saving `-135 MiB` GPU VRAM, `5` 2K HDRIs, preserved `pbr/hd_probe_albedo.png` for Wave 7), added `BtnHDTexturesToggle` in `PauseAndSettingsUI` Tab 2, `.png -> .jpg` DLC fallback in `DLCManager.gd`, and single-pass live zero-restart hot-reload in `EnvironmentLighting.gd` & `LevelBuilder.gd`.
  - **`TN-392` (Modular Enterable Indochina Architecture Kit):** Built `indochina_stilt_house_enterable.glb`, `indochina_colonnade_enterable.glb`, and `indochina_bunker_aframe_enterable.glb` (`2.44 MB` combined, `35/35` GLBs) via `tools/blender/build_v39_enterable_kit.py`, exact composite walkable colliders (stilt stairs/elevated floor/3 windows, colonnade arches/parapets/4-side end bevels, bunker rear doorway/front firing slit), oriented-AABB undergrowth exclusion, and `6` interior cover nodes verified on `ch00_thao_truong.json`.
  - **`TN-393` (`SetpieceDirector` & Mid-Mission Checkpoint Engine + `QA-V38-07`):** Created reusable `gameplay/SetpieceDirector.gd`, integrated auto/explicit checkpoints (`user://cttn77_checkpoint.json`) across `CampaignState`, `MissionDirector`, `PlayerController`, `WeaponSystem`, `SquadAIController.restore_checkpoint_state()`, `BattleLevel`, `PauseAndSettingsUI`, `BriefingCinematicUI`, `TacticalHUD` (checkpoint toast + cinematic banner), and `Main.gd`; closed `QA-V38-07` (1-tap mortar cancel + range swap).
  - **Verification:** Dual independent read-only QA sign-off (`qa-code-auditor`: **`PASS`** `0 P0/P1/P2`, `qa-gameplay-tester`: **`PASS_WITH_P2`** `0 P0/P1`, `1` deferred cosmetic `P2` `QA-V39-G02`; `QA-V39-01..05`, `QA-V39-G01`, `QA-V39-G03` fixed & locked in `test_wave11_v39_core_systems.gd`), **Wave 1–11 Headless `646/646` PASS**, **Live Vulkan Wave 11 `76/76` + Wave 10 `99/99` + Wave 8 `88/88` PASS**, Combat **`174–200 / 350`** DC (`186` Pause Tab 2, `292` wide-vista Pause), `0` orphan leaks, 17 Live Vulkan screenshots verified, CI upgraded to `[11/11]`.
- **`v3.8.0` (2026-12-17) — Stage A Core Pure MilSim FP Rig, 4-Tab Settings, Manual Lean & Firing Range (`TN-380`..`TN-383`):**
  - **`TN-380` (Anatomical FP Rig & 5-Weapon Kinesthetics):** Rebuilt `fp_arms.glb` (`1.32 MB`, `53` bones, `28` clips = 16 legacy + 12 new `reload_*_tac`/`draw_*`/`inspect_*`) via `tools/blender/build_v38_fp_arms.py` with local-axis ROM-clamped fingers, calibrated thumbs, centered trigger finger, and visually verified holds across all 5 actual weapon GLBs; upgraded `FPViewmodelAnimator.gd` + `WeaponSystem.gd` + `data/weapons.json` with 2nd-order damped springs scaled by weapon weight, per-weapon ADS/draw speeds, Tactical (`+1` chambered on AKM/K54, skipping bolt/slide rack) vs Empty reload, and Weapon Inspect.
  - **`TN-381` (4-Tab FPS Settings, 1-Tap Graphics Presets, Gyro & Difficulty):** Upgraded `CampaignState.gd` (`SAVE_VERSION = 4`, removed `auto_fire_on_target`), `PauseAndSettingsUI.gd` (4 clean horizontal tabs: Sensitivity/Gyro, Controls/Difficulty, 1-Tap 4-tier Graphics/30-60-120 FPS/FOV/Brightness/FPS Counter, Audio/HQ DLC), wired live Forward Mobile/Metal presets across `Viewport`, `EnvironmentLighting.gd`, and `CombatVFXManager.gd`, and added non-compounding 3-tier AI Difficulty (`CHIEN_SI`/`CUU_BINH`/`THUC_TE`) on `EnemyAIController.gd`.
  - **`TN-382` (Manual Lean & Aim Assist LOS Fix):** Added `lean_left`, `lean_right`, `inspect` (`18` editable HUD controls) across `TouchControlsOverlay.gd`, `HUDLayoutEditorUI.gd`, `VectorIconDrawer.gd`, and `PlayerController.gd` (Tap/Hold, lateral wall-clearance anti-clip raycast, auto-cancel on sprint/prone), plus fixed Aim Assist wallhack with strict `MASK_AI_LOS` raycast.
  - **`TN-383` (`ch00_thao_truong` Live Firing Range):** Added 6 steel/wood silhouette targets (`15m`/`30m`/`50m`/`80m` static + `25m`/`45m` moving patrol, only `5` Draw Calls via shared MultiMesh), physical 5-weapon rack, unobstructed east lane, `RangeWeaponBar` (`AKM/RPD/B41/M79/K54` + `U` key), and live `TacticalHUD` hit telemetry banner + FPS counter.
  - **Verification:** Dual independent read-only QA sign-off (`qa-code-auditor`: `PASS_WITH_P2`, `qa-gameplay-tester`: `PASS_WITH_P2`, `0` open `P0`/`P1`; `QA-V38-01` & `QA-V38-02` fixed & locked in `test_wave10_v38_core_milsim.gd`), **Wave 1–10 Headless `572/572` PASS**, **Live Vulkan Wave 10 `99/99` + Wave 8 `88/88` PASS**, 32 Live Vulkan screenshots visually inspected, Draw Calls **`169–204 / 350`**, `0` orphan leaks, CI upgraded to `[10/10]`.
- **`ADR-0007` (2026-12-17) — Core-First Pure MilSim Foundation Before Deferred Story & World DLCs:**
  - Locked Pure MilSim Realism core feel (no Auto-Fire, no 1-Tap ADS+Fire, no arcade Slide), restructured `ROADMAP.md`, `SPRINT_BOARD.md`, `GDD.md`, `AGENTS.md`, plugin rules, `sprint-wave`, and `ld-historian` into active **Stage A (`v3.8.0` -> `v3.9.0` -> `v3.x+` open runway)** and deferred **Stage B (`Version TBD`)**.
- **`TN-STD-002` (2026-12-17) — 3-Tier Anti-Hang Guard & Watchdog Self-Rescue Architecture (`ADR-0006`):**
  - **Tier 1 (Fail-Fast, Zero Stdin Blocking):** Refactored `tools/ci/run_godot_guarded.ps1` (removed `Mandatory=$true`, auto-resolved `$ProjectPath` to repo root, fail-fast `exit 2` in `< 0.3s` on missing `-GodotArgs` or invalid `-TimeoutSec`); upgraded `.agents/plugins/taynam77-studio/hooks/pre_tool_guard.py` (denies `run_godot_guarded.ps1` missing `-GodotArgs`/`-TimeoutSec`, interactive stdin commands `Read-Host`/`pause`/`cmd /k`/`choice`, and heavy scripts missing `NotificationTimeoutSeconds` in `1..900`).
  - **Tier 2 (Watchdog & Surgical Rescue):** Updated `sprint-wave` and `release-gate-qa` skills with mandatory Producer `480s` `schedule` Watchdog (`TimerCondition: "any"`), 8-minute transcript/PID/stale-log rescue protocol, and mandatory subagent `NotificationTimeoutSeconds` + `manage_task(Action="kill")` discipline.
  - **Tier 3 (Governance & 8-Agent Sync):** Added `Anti-Hang & Timeout Discipline` across all 8 permanent agents (plus `manage_task` on `ld-historian`/`qa-code-auditor`), synced `AGENTS.md`, plugin `rules/AGENTS.md`, `STUDIO_CHARTER.md`, and `docs/studio/DECISIONS/0006-anti-hang-watchdog-guard.md`.
  - **Verification:** `tools/studio/test_studio_guards.py` **29/29 PASS** (3 wrapper fail-fast + 26 legacy/new hook rules), `static_audit.py --require-assets` (`0` errors, `0` emojis across studio docs/hooks), live `run_godot_guarded.ps1` auto-inferred `--version` PASS + Wave 1 **22/22 PASS**.
- **`v3.7.0` / `dlc-v3.7.0` (2026-12-17) — 16-Domain HQ Combat Audio Engine & Modular `pack_audio_hq.pck` DLC (`TN-370`):**
  - **Base `.ipa` (`118.38 MB`, `124,129,170` bytes):** Upgraded **101** Base 22.05 kHz Studio DSP WAVs (`36` 3D / `14` 2D zero-alloc pools + `12` managed loop/VO players) covering all 16 tactical audio domains (3-layer AK-47/AKM hero gunfeel + RPD/K54/M79/B41/DShK 12.7mm/T-54, supersonic bullet whiz, 9-material impacts, multi-surface casings, explosions + mortar whistle + falling debris, multi-surface footsteps via `LevelBuilder.get_surface_material_at()`, gear rattle, weapon handling & 5 reloads, breathing/hurt, layered jungle + weather rain/thunder + distant war, PRC-25 radio, 3D battle chatter, 4-tier hitmarkers, low-HP heartbeat & ear-safe `<= -14 dB` blast tinnitus, pause audio freeze).
  - **Modular DLC `pack_audio_hq.pck` (`8.11 MB`, `8,506,764` bytes, SHA-256 `c7de769c...10afb`):** Strictly Asset-Only **290** files (`137` 44.1 kHz studio WAVs incl. stereo tails & anti-repetition variants, `151` OGGs incl. 10 seamless 44.1 kHz stereo beds + `105` Vietnamese PRC-25 radio VO + `36` 3D shouted squad battle chatter clips for `HUNG-30`/`NAM-32`/`DUNG-33`), zero-restart hot-reload from both Main Menu and in-battle Pause `ResourceManagerUI` / `PauseAndSettingsUI`.
  - **Verification:** Dual read-only QA sign-off (`qa-code-auditor`: `PASS`, `qa-gameplay-tester`: `PASS`, `0` open `P0/P1/P2`), **474/474** Headless (Wave 1–9) + **214/214** Live Vulkan (`Wave 8 88/88` + `Wave 9 115/115` + `Re-Verify 11/11`) PASS, Peak `193/350` combat / `237` pause Draw Calls, `0` leaks. CI `Headless QA [9/9]`, `Build Modular DLC Packs (dlc-v3.7.0)`, and `Build iOS Unsigned IPA (v3.7.0)` all `completed / success`; live SideStore `apps.json`, `dlc_manifest.json`, `.ipa`, and `pack_audio_hq.pck` HTTP `200` byte-verified.
- **`TN-STD-001` (2026-12-17) — Dedicated `taynam77-studio` Workspace & Plugin:**
  - `.agents/plugins/taynam77-studio/` (8 permanent agents, 4 SOP skills, `session_start.py` & `pre_tool_guard.py` hooks, SVG logo), hierarchical `AGENTS.md` (7 files), `docs/studio/` SSOT + 4 ADRs, `tools/studio/workflows/` (`wave_dispatch.py`, `release_gate.py`), `export_presets.cfg` exclusions. Verified live via `GetAllPlugins` RPC (8/8 agents, 4/4 skills, hooks=true), 16/16 hook tests, `static_audit.py` (0 errors), Godot `--import` (0 errors), Wave 7 DLC (`68/68` PASS).
- **`v3.6.0` (2026-12-17) — Tactical Polish, 5-Weapon Animations, Realistic PBR & Cover AI:**
  - All 8 Founder fixes + hidden `P0-2` real-world pause freeze + 2 permanent read-only QA subagents.
  - CI `Headless QA` `[8/8]` PASS (`main` + `v3.6.0`), `Build iOS Unsigned IPA` PASS (`117.86 MB`), live SideStore HTTP `200` verified.
- **`v3.5.0` — Modular In-Game DLC `.pck` Streaming System:**
  - 2-tier budget, `DLCManager.gd` (`64 KiB` stream, Range Resume `206`, SHA-256 `1 MiB`), `ResourceManagerUI.gd`, `build-dlc-packs.yml`, `271/271` headless + `68/68` Vulkan PASS, IPA `127.59 MB`.
- **`v3.0.0` — Tactical Realism Core Foundation:**
  - MPFB2 53-bone skeletons, 5 Sketchfab weapons, 9-material ballistics, solid collisions, Zero Flares, autonomous squad & fair 110-deg enemy AI, customizable HUD, IPA `127.48 MB`.
