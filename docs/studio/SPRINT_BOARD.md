# Sprint Board — Tay Nam 77 Game Studio

> **Current Shipped Version:** `v3.7.0` (commit `3443717`, DLC sync `2b3c0c3`, SideStore sync `2d7fa3f`, Base IPA **118.38 MB**, `pack_audio_hq.pck` **8.11 MB**, 474/474 Headless + 214/214 Live Vulkan PASS, 172–193 combat / 237 pause Draw Calls).
> **Active Focus:** **Stage A — Core Pure MilSim AAA Foundation (`ADR-0007`)**. `v3.7.0` HQ Combat Audio Engine shipped; next active milestone is **`v3.8.0`** (FP Rig/Finger Refit & 5-Weapon MilSim Kinesthetics, 4-Tab Mobile FPS Settings with 3-Slider Sensitivity/Gyro/1-Tap Graphics Presets/Difficulty, Manual Lean + Aim Assist LOS Fix, `ch00` Firing Range). **Stage B (Story & World DEM DLCs)** is strictly deferred (`Version TBD`) until Founder signs off Stage A.

---

## Backlog — Stage A: Core Pure MilSim Foundation (ACTIVE PRIORITY, `ADR-0007`)

> **Rule:** Complete and polish Stage A across as many `v3.x+` milestones as needed until Founder approves the Stage A Core Gate. Pure MilSim Realism identity locked (NO Auto-Fire, NO 1-Tap ADS+Fire, NO arcade Slide).

| ID | Milestone | Summary | Lead Dept | Supporting Depts |
| :--- | :---: | :--- | :--- | :--- |
| `TN-380` | `v3.8.0` | Anatomical FP Rig & finger/thumb/trigger refit in Blender (`fp_arms.glb` fitted to all 5 weapons) + MilSim AAA Weapon Kinesthetics (per-weapon weighted 2nd-order spring inertia, distinct ADS/Draw/Holster, Tactical vs Empty Reload with `+1` chambered on AKM/K54, Weapon Inspect / Mag Check) | `art-blender-lead` | `eng-gameplay` |
| `TN-381` | `v3.8.0` | 4-Tab Mobile FPS Settings Overhaul (`PauseAndSettingsUI` + `CampaignState`): 3-slider sensitivity (Hipfire / ADS / Firing) + Invert Y + Fixed Speed viewport-normalized swipe + iPhone Gyroscope (`Off / ADS / Always` + 1 sensitivity); 1-tap 4-tier Graphics Presets (`Low / Medium / High / Ultra` driving Render Scale, Shadows, AA, Glow, VFX caps) + `30/60/120 FPS` + `FOV 65-90` + Brightness + FPS Counter; 3-tier Combat Difficulty (`Chien Si / Cuu Binh / Thuc Te`) | `eng-ux-av` | `eng-platform-devops`, `eng-gameplay` |
| `TN-382` | `v3.8.0` | Manual Lean Left/Right buttons (toggleable Tap/Hold + `HUDLayoutEditorUI` integration alongside Auto-Peek), fix Aim Assist wallhack bug (strict `MASK_AI_LOS` raycast), and remove dead `auto_fire_on_target` flag | `eng-gameplay` | `eng-ux-av`, `eng-platform-devops` |
| `TN-383` | `v3.8.0` | Upgrade `ch00_thao_truong` into a live MilSim Firing Range & Sensitivity Testbed (15m/30m/50m/80m targets, moving targets, instant 5-weapon swap rack) | `eng-ai-world` | `ld-historian`, `eng-ux-av` |
| `TN-390` | `v3.9.0` | Squad & Enemy Tactical AI 2.0 (grenade evasion, smarter flanking, 2-hand AI weapon grip & smoother hit-reaction animations) | `eng-ai-world` | `art-blender-lead`, `eng-gameplay` |
| `TN-391` | `v3.9.0` | Real 2K PBR & sharp HDRI `pack_hd_textures.pck` + live runtime toggle in Graphics tab | `art-blender-lead` | `eng-platform-devops`, `eng-ux-av` |
| `TN-392` | `v3.9.0` | Modular enterable Indochina architecture kit (stilt house, colonnade, A-frame firing-slit bunker) verified on `ch00_thao_truong` | `art-blender-lead` | `eng-ai-world` |
| `TN-393` | `v3.9.0` | Core Cinematic/Setpiece Director & Mid-Mission Checkpoint/Progression engine (plugin-ready for Stage B story DLCs) | `eng-ai-world` | `eng-platform-devops`, `ld-historian`, `eng-ux-av` |
| `TN-3XX` | `v3.10.0+` | Open Stage A Core Polish Runway (additional MilSim core iterations based on iPhone playtests until Founder Stage Gate sign-off) | All | `qa-gameplay-tester`, `qa-code-auditor` |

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
*(Empty — `v3.8.0` scope locked via `/grill-me` & `ADR-0007`; ready for `/plan` / `/goal` kickoff when Founder directs.)*

---

## In Progress
*(Empty — `TN-370` (`v3.7.0`) shipped; `v3.8.0` (`TN-380`..`TN-383`) queued next.)*

---

## In QA
*(Empty — `0` open `P0`/`P1`/`P2` items; dual independent QA sign-off `PASS`.)*

---

## Done (Recent Releases)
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
