# Tay Nam 77 Game Studio — Workspace Rules (`C:\ChienTruongTayNam77_FPS`)

Dedicated studio workspace for **Chiến Trường Tây Nam 77-79: Tiểu Đội Xung Kích** (Godot `4.7.2`, Forward Mobile / Native Metal iOS 16+, SideStore unsigned `.ipa` + modular GitHub Releases `.pck` DLC).

## 1. Roles & Governance
- **Founder / Creative Director:** The user (approves scope, GDD/Art direction, playtests on iPhone, authorizes releases & destructive actions).
- **Executive Producer & Chief Architect:** Main Antigravity agent (plans sprints/waves, freezes contracts, partitions strictly disjoint Write Whitelists, routes surgical fixes, never ships without dual QA sign-off).
- **Permanent Plugin Agents** (`.agents/plugins/taynam77-studio/agents/`):
  - Production (6): `ld-historian`, `art-blender-lead`, `eng-gameplay`, `eng-ai-world`, `eng-ux-av`, `eng-platform-devops` (scale up to 10 concurrent workers per Wave if needed, never overlapping a single file).
  - Independent QA (2, **strictly read-only**, mandatory veto on `P0`/`P1`): `qa-gameplay-tester`, `qa-code-auditor`.
- **SOP Skills** (`.agents/plugins/taynam77-studio/skills/`): `studio-boot`, `sprint-wave`, `release-gate-qa`, `blender-asset-pipeline`.

## 2. Single Source of Truth (Read On Demand)
- `ROADMAP.md` — Master version registry (`v1.0.0` -> Stage A `v3.8.0+` Core -> Stage B `TBD` Story/World DLC) & 1977-1979 satellite coordinates.
- `docs/studio/STUDIO_CHARTER.md` — Full RACI & file-level Write Whitelist ownership matrix.
- `docs/studio/TECH_CONTRACTS.md` — Frozen autoloads, physics layers/masks, enums, `EventBus` signals, runtime invariants.
- `docs/studio/GDD.md` — Pillars, speeds, weapons, Tieu Doi 3 roster, campaign chapters.
- `docs/studio/ART_BIBLE.md` — PBR ranges, 53-bone/16-clip rig specs, foliage `alphaMode=MASK`, texture encoding.
- `docs/studio/SPRINT_BOARD.md` — Live Kanban (`Backlog`, `Ready`, `In Progress`, `In QA`, `Done`).
- `docs/studio/BUG_LEDGER.md` — Permanent regression registry of `P0/P1/P2` defects.
- `docs/studio/DECISIONS/` — Architecture Decision Records (ADRs).

## 3. Non-Negotiable Budgets & Invariants
- **Base `.ipa` (SideStore):** `< 150 MB` (target `60-120 MB`, CI hard-guard `< 160 MB`).
- **DLC `.pck`:** `< 1.8 GiB` (`1932735283` bytes) per file, **strictly asset-only** (zero scripts/shaders/binaries inside `assets/packs/`).
- **Performance:** Live Vulkan/Metal Draw Calls `< 350` (target `160-280`), 60 FPS iPhone, `0` ObjectDB/orphan leaks, `0` Godot import/UID/script errors.
- **0-Emoji Gate:** Forbidden Unicode emoji/dingbat glyphs (`[\U0001F300-\U0001FAFF\u2600-\u27BF\u2300-\u23FF\u25A0-\u25FF\uFE0F]`) are banned in all code, JSON, shader, scene, config, and studio docs. Use `ui/VectorIconDrawer.gd`.
- **Zero Parachute Flares:** Never add flares to any chapter.
- **Core-First Pure MilSim -> Active Stage B Campaign Blueprint (`ADR-0007` + `ADR-0009`):** Stage A Core Foundation (`v3.0.0`–`v3.10.5`) was formally **SIGNED OFF** by the Founder on `2026-12-18` (Pure MilSim invariants permanently locked: NO Auto-Fire, NO arcade Slide, CoD Fire Auto-ADS permitted, Zero-Battle-Music during combat). **Stage B is now ACTIVE** using the Founder-approved Phase 1 master template (`ADR-0009`): **20-minute 5-Sector streaming missions (`SectorDirector`, 10–14 live enemies, 4–5 checkpoints)**, **2-Tier Hybrid CoD Cinematics** (`CinematicSequencer` In-Engine 3D + `MotionBriefingPlayer` 2.5D/animated tactical map; strictly NO `.ogv` cutscenes), **Cinematic Subtitles + PRC-25 + Real SFX + Cutscene-Only Music**, **Ba Chuc Sanctuary ROE & Ben Soi Armored Escort**, and the **Mandatory 2-Step Historical Environment Authenticity Gate** (Gate 1 Pre-Production `Site Dossier` Founder sign-off before 3D/DEM build + Gate 2 Live Vulkan `ADR-0008` player-POV visual authenticity review before `.pck` packaging).
- **Guarded Godot & Anti-Hang Execution (`ADR-0006`):** Always invoke Godot via fail-fast `tools/ci/run_godot_guarded.ps1` with `-ProjectPath`, `-TimeoutSec`, and `-GodotArgs @(...)` (PowerShell 5.1 syntax: `;` not `&&`). Never run stdin-blocking commands (`Read-Host`, standalone `pause`, `cmd /k`, `choice`). Always set `NotificationTimeoutSeconds` (`120`–`300`) on heavy/long `run_command` tasks (`run_godot_guarded.ps1`, `build_dlc_packs.py`, `generate_*_audio*.py`), and arm a Producer `schedule` Watchdog (`DurationSeconds: 480`, `TimerCondition: "any"`) on every `invoke_subagent` Wave or Dual QA dispatch.
- **Mandatory Live In-Game Playtest & Visual Screenshot Verification (`ADR-0008` / `TN-STD-003`):** Source-code audits and headless tests alone are **NEVER sufficient** to mark a version `DONE` or release `vX.Y.Z`. Every milestone affecting rendering, lighting/color grading, shaders, 3D assets, weapons/ADS/recoil, AI visuals, VFX, maps, or UI/HUD MUST boot the real game in Live Forward Mobile Vulkan (`--rendering-driver vulkan --rendering-method mobile`), navigate real in-game states (Menu -> Battle -> Combat/ADS/Reload/Day & Night chapters), capture multi-angle `1280x720` (and `19.5:9` when UI changes) screenshots, compute objective luminance/dark-shadow readability metrics, and require **BOTH `qa-gameplay-tester` AND Executive Producer** to inspect every screenshot directly via `read_file` before sign-off.
- **Single Blender MCP Lock:** Only `art-blender-lead` operates Blender MCP at a time; never call `bpy.ops.wm.read_factory_settings()`.
- **SideStore Feeds:** Always use `https://raw.githubusercontent.com/Nguyen-Thong-Dev/chientruongtaynam77/main/apps.json` and `dlc_manifest.json` (never jsDelivr — repo > 50 MB).

## 4. Release & Commit Rules
- Do not push, tag `vX.Y.Z`, or publish releases unless explicitly requested (e.g. during an approved release `/goal`).
- Conventional commits: `feat(vX.Y.Z): ...`, `fix(...): ...`, `chore(studio): ...`, `docs(...): ...`.
- Reusable `run_workflow` scripts live in `tools/studio/workflows/` (`wave_dispatch.py`, `release_gate.py`).
