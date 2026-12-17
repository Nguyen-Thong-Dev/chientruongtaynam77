# Sprint Board — Tay Nam 77 Game Studio

> **Current Shipped Version:** `v3.6.0` (commit `e26d1a4`, SideStore sync `b674462`, Base IPA **117.86 MB**, 374/374 tests PASS, 185 combat / 233 pause Draw Calls).
> **Active Focus:** Executing **`v3.7.0` HQ Combat Audio Overhaul & Modular DLC (`pack_audio_hq.pck`)** covering all 16 tactical audio domains (3-layer AK-47/weapon engine, whiz, 9-material impacts, casings, explosions/whistle/debris, multi-surface footsteps, gear rattle, weapon handling/reloads, breathing/hurt, layered jungle, weather rain/thunder, distant war, PRC-25 radio VO, 3D squad battle chatter, 4-tier hitmarkers, heartbeat & tinnitus).

---

## Backlog (Prioritized for `v4.0.0+` — Pending Founder Sign-Off)

| ID | Milestone | Summary | Lead Dept | Supporting Depts |
| :--- | :---: | :--- | :--- | :--- |
| `TN-401` | `v4.0.0` | Satellite DEM heightmap + horizon pipeline for Ch01 Xa Mat (`pack_ch01_xa_mat.pck`) | `ld-historian` | `art-blender-lead`, `eng-ai-world` |
| `TN-402` | `v4.0.0` | Enterable Indochina architecture (stilt house, Chua Phi Lai colonnade, A-frame bunker with firing slits) | `art-blender-lead` | `eng-ai-world` |
| `TN-403` | `v4.0.0` | High-res `pack_hd_textures.pck` (2K PBR + sharp HDRIs) runtime override toggle in Settings | `art-blender-lead` | `eng-platform-devops`, `eng-ux-av` |
| `TN-404` | `v4.0.0` | Vietnamese radio voice-over (PRC-25/P-105 filter) for `HUNG-30`, `NAM-32`, `DUNG-33` (`pack_audio_hq.pck`) | `ld-historian` | `eng-ux-av` |
| `TN-405` | `v4.0.0` | Destruction 2.0 (localized breach openings) + mountable 12.7mm DShK & T-54 gunner interaction | `eng-gameplay` | `eng-ai-world`, `art-blender-lead` |
| `TN-406` | `v4.1.0` | Chapters 6-8 expansion: Neak Loeung, Moc Bai, Phu Quoc - Kong-pong Xom (`.pck` DLC) | `ld-historian` | All |
| `TN-407` | `v4.1.0` | Hardcore MilSim mode (no crosshair), iPhone Gyroscope ADS & Bluetooth gamepad support | `eng-gameplay` | `eng-ux-av` |
| `TN-408` | `v4.2.0` | Endless Outpost Defense mode + leaderboards/personal bests (offline) | `eng-ai-world` | `eng-ux-av`, `eng-platform-devops` |

---

## Ready
*(Empty — awaiting Founder approval of `v4.0.0` sprint scope via `/plan`.)*

---

## In Progress
*(Empty — `TN-370` moved to `In QA`.)*

---

## In QA
- **`TN-370` (`v3.7.0`) — HQ Combat Audio Engine & Modular `pack_audio_hq.pck` DLC (`dlc-v3.7.0`):**
  - Baseline passed: `static_audit.py --require-assets` (`0` errors), `build_dlc_packs.py --dry-run` (`290` asset-only files in `pack_audio_hq`, `17.31 MB`), Godot `--import` (`0` issues), Wave 1–9 Headless **463/463 PASS**, Wave 9 Live Vulkan **104/104 PASS** (`0` leaks). Awaiting dual independent QA sign-off (`qa-code-auditor` & `qa-gameplay-tester`).

---

## Done (Recent Releases)
- **`TN-STD-001` (2026-12-17) — Dedicated `taynam77-studio` Workspace & Plugin:**
  - `.agents/plugins/taynam77-studio/` (8 permanent agents, 4 SOP skills, `session_start.py` & `pre_tool_guard.py` hooks, SVG logo), hierarchical `AGENTS.md` (7 files), `docs/studio/` SSOT + 4 ADRs, `tools/studio/workflows/` (`wave_dispatch.py`, `release_gate.py`), `export_presets.cfg` exclusions. Verified live via `GetAllPlugins` RPC (8/8 agents, 4/4 skills, hooks=true), 16/16 hook tests, `static_audit.py` (0 errors), Godot `--import` (0 errors), Wave 7 DLC (`68/68` PASS).
- **`v3.6.0` (2026-12-17) — Tactical Polish, 5-Weapon Animations, Realistic PBR & Cover AI:**
  - All 8 Founder fixes + hidden `P0-2` real-world pause freeze + 2 permanent read-only QA subagents.
  - CI `Headless QA` `[8/8]` PASS (`main` + `v3.6.0`), `Build iOS Unsigned IPA` PASS (`117.86 MB`), live SideStore HTTP `200` verified.
- **`v3.5.0` — Modular In-Game DLC `.pck` Streaming System:**
  - 2-tier budget, `DLCManager.gd` (`64 KiB` stream, Range Resume `206`, SHA-256 `1 MiB`), `ResourceManagerUI.gd`, `build-dlc-packs.yml`, `271/271` headless + `68/68` Vulkan PASS, IPA `127.59 MB`.
- **`v3.0.0` — Tactical Realism Core Foundation:**
  - MPFB2 53-bone skeletons, 5 Sketchfab weapons, 9-material ballistics, solid collisions, Zero Flares, autonomous squad & fair 110-deg enemy AI, customizable HUD, IPA `127.48 MB`.
