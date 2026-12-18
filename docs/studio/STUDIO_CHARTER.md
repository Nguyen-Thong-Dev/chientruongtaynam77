# Tay Nam 77 Game Studio — Charter & Ownership Matrix

> **Scope:** Dedicated exclusively to **Chien Truong Tay Nam 77-79: Tieu Doi Xung Kich** (`C:\ChienTruongTayNam77_FPS`).
> **Engine & Target:** Godot `4.7.2` (Forward Mobile / Native Metal iOS 16+, 60 FPS, 100% Offline Base + Optional GitHub Releases `.pck` DLC).

---

## 1. Organization Structure

- **Founder / Creative Director (User):** Sets creative vision, approves GDD/Art Bible changes and scope, playtests on iPhone (SideStore), authorizes public GitHub releases & destructive changes.
- **Executive Producer & Chief Architect (Main Antigravity Agent):** Breaks milestones into Sprints/Waves, freezes `TECH_CONTRACTS.md` before parallel dispatch, enforces disjoint Write Whitelists, owns merge order, and signs off releases only after dual QA approval.
- **6 Production Departments** (permanent plugin subagents in `.agents/plugins/taynam77-studio/agents/` — scalable up to 10 concurrent workers per Wave per `ROADMAP.md` Section 2.2 by splitting a heavy department along non-overlapping files).
- **Independent QA Department (2 Permanent Read-Only Agents):** Strictly read-only on all production files; holds **mandatory veto power** on every release gate.

| Dept | Agent ID (`type_name`) | Maps to `ROADMAP.md` Slot(s) | Primary Mission | Write Access |
| :---: | :--- | :---: | :--- | :---: |
| **1** | `ld-historian` | 01 (data), 08 (radio) | 1977-1979 historical/satellite ground truth, DEM, chapters, GDD, radio script | Scoped Write |
| **2** | `art-blender-lead` | 02 (assets/shaders), 03/04/05 (GLBs) | **Sole Blender 5.3 MCP lock**, GLBs, rigs, PBR, HDRIs, shaders, pipeline scripts | Scoped Write |
| **3** | `eng-gameplay` | 03, 04, 05 (code) | Player kinesthetics, weapons, recoil, 16-clip FP rig, ballistics, vehicles, mortar | Scoped Write |
| **4** | `eng-ai-world` | 01 (code), 02 (destruction), 06 | Squad AI, Enemy AI, Cover Graph, MissionDirector, LevelBuilder, DestructibleProp | Scoped Write |
| **5** | `eng-ux-av` | 07, 08 (code/WAV), 09 | HUD, iOS touch, HUD editor, scenes wiring, HDRI lighting, VFX, DSP spatial audio | Scoped Write |
| **6** | `eng-platform-devops` | 10 | `core/*`, `DLCManager`, presets, tests, CI/CD, SideStore, `ROADMAP.md`, studio infra | Scoped Write |
| **QA** | `qa-gameplay-tester` | Section 2.3 | Live Vulkan probes, input/AI/recoil telemetry, screenshot pixel audit, `P0/P1/P2` | **READ-ONLY** |
| **QA** | `qa-code-auditor` | Section 2.3 | Line-by-line static/diff audit, leaks, routing, Metal/DLC gates, `file:line` tickets | **READ-ONLY** |

---

## 2. File-Level Default Write Whitelist Matrix

Every path in `C:\ChienTruongTayNam77_FPS` has **exactly one** default owning department. During any parallel Wave, the Producer may subdivide a department's files across multiple workers, but **no file may ever appear in two concurrent Write Whitelists**.

| Repository Path | Default Owner | Notes |
| :--- | :--- | :--- |
| `data/chapters/*`, `data/dialogue_radio.json` | `ld-historian` | Must conform to `TECH_CONTRACTS.md` |
| `docs/studio/GDD.md` | `ld-historian` | Founder approves major mechanic changes |
| `assets/models/**`, `assets/textures/**`, `assets/hdri/**` | `art-blender-lead` | Keep Base `.ipa < 150 MB` |
| `assets/packs/**` | `art-blender-lead` / `ld-historian` | **Asset-only** (no code/shaders/scripts); Producer assigns per pack |
| `assets/shaders/terrain_splat.gdshader`, `foliage_sway.gdshader`, `volumetric_smoke.gdshader`, `river_water.gdshader` | `art-blender-lead` | Coordinate with `eng-ux-av` on lighting uniforms |
| `assets/shaders/screen_feedback.gdshader` | `eng-ux-av` | HUD/suppression post-feedback |
| `tools/blender/**`, `tools/pipeline/**`, `docs/studio/ART_BIBLE.md` | `art-blender-lead` | Single Blender MCP lock |
| `gameplay/PlayerController.gd`, `WeaponSystem.gd`, `FPViewmodelAnimator.gd`, `ProjectileBallistics.gd`, `CharacterRigAnimator.gd`, `DamageableComponent.gd`, `MortarDesignator.gd`, `VehicleController.gd`, `data/weapons.json` | `eng-gameplay` | Sync `WeaponSystem` fallback dict with `data/weapons.json` |
| `gameplay/SquadAIController.gd`, `EnemyAIController.gd`, `MissionDirector.gd`, `DestructibleProp.gd`, `data/squad.json`, `data/enemies.json` | `eng-ai-world` | `"squad_"` prefix & non-mutating cover probe |
| `world/LevelBuilder.gd` | `eng-ai-world` | Cover graph, solid colliders, foliage multimesh |
| `world/AudioManager.gd`, `CombatVFXManager.gd`, `EnvironmentLighting.gd` | `eng-ux-av` | Zero Flares; `< 350` draw calls |
| `ui/*`, `scenes/*`, `tools/audio/*`, `assets/audio/*` | `eng-ux-av` | `DEVICE_ID_EMULATION` guard; `PROCESS_MODE_PAUSABLE` |
| `core/*`, `data/dlc_catalog_seed.json` | `eng-platform-devops` | Freeze contract changes with Producer first |
| `project.godot`, `export_presets.cfg`, `.gitignore` | `eng-platform-devops` | Keep export exclusions intact |
| `tests/audit/*`, `tools/ci/*`, `tools/studio/*`, `scripts/*`, `.github/workflows/*` | `eng-platform-devops` | QA agents execute tests but never edit production code |
| `apps.json`, `dlc_manifest.json` | CI / `eng-platform-devops` | Prefer CI workflow auto-updates |
| `ROADMAP.md`, `docs/studio/STUDIO_CHARTER.md`, `TECH_CONTRACTS.md`, `SPRINT_BOARD.md`, `BUG_LEDGER.md`, `docs/studio/DECISIONS/*` | Producer / `eng-platform-devops` | Updated at every gate |
| `AGENTS.md`, `**/AGENTS.md`, `.agents/**` | Producer / `eng-platform-devops` | Studio governance files |

---

## 3. RACI & Veto Rules

| Decision / Milestone | Founder | Producer | Owning Dept | `qa-code-auditor` | `qa-gameplay-tester` |
| :--- | :---: | :---: | :---: | :---: | :---: |
| Version scope & creative direction | **A** | R | C | I | I |
| `TECH_CONTRACTS.md` / ADR changes | I | **A/R** | C | C | I |
| Wave implementation & surgical fixes | I | **A** | R | I | I |
| Code diff & contract audit | I | A | I | **R (Veto)** | I |
| Live Vulkan & visual close-up audit | I | A | I | I | **R (Veto)** |
| Tag `vX.Y.Z` & push public release | **A** | R | I | C (PASS req) | C (PASS req) |
| Destructive git / delete assets/folders | **A** | R | I | I | I |

*(R = Responsible, A = Accountable, C = Consulted, I = Informed.)*

- **Release Veto:** Any open **`P0`** (crash, freeze, broken core loop, data loss, CI fail, `>= 150 MB` IPA, `>= 350` draw calls) or **`P1`** (major gameplay/visual/AI/input defect, leak, stale UID, contract drift) automatically blocks release. `P2` items may ship only when documented in `BUG_LEDGER.md` and `SPRINT_BOARD.md`.

---

## 4. Non-Negotiable Operating Protocols

1. **Single Blender MCP Lock:** Only one `art-blender-lead` may hold Blender MCP at a time. Never invoke `bpy.ops.wm.read_factory_settings()` (enforced mechanically by `pre_tool_guard.py`).
2. **Mechanical Guard Hooks (`ADR-0006` Tier 1):** `.agents/plugins/taynam77-studio/hooks.json` runs `session_start.py` and `pre_tool_guard.py` automatically — mechanically blocking bare Godot calls, `run_godot_guarded.ps1` calls missing `-GodotArgs` or `-TimeoutSec`, interactive stdin commands (`Read-Host`, standalone `pause`, `cmd /k`, `choice`), heavy/long `run_command` tasks missing valid `NotificationTimeoutSeconds` (`1`–`900`), Blender factory resets, emoji writes, and non-asset files inside `assets/packs/`, while prompting before destructive git commands. `tools/ci/run_godot_guarded.ps1` is fail-fast (no `Mandatory=$true` stdin prompts; defaults `$ProjectPath` to repo root; exits `2` in `< 1s` on missing `-GodotArgs`).
3. **Watchdog & Self-Rescue Protocol (`ADR-0006` Tier 2 & Tier 3):** Producer arms a `schedule(DurationSeconds=480, TimerCondition="any")` Watchdog alongside every `invoke_subagent` Wave or Dual QA dispatch. If no response arrives within 8 minutes, Producer inspects `transcript.jsonl`, active child PIDs (`powershell.exe`, `Godot*.exe`, `python.exe`), and stale/0-byte task logs — surgically killing only a hung child PID first so the subagent recovers, or terminating and replacing a wedged subagent after checking `git status`. All 8 permanent agents enforce `Anti-Hang & Timeout Discipline` (setting `NotificationTimeoutSeconds` on long commands and self-killing hung tasks via `manage_task(Action="kill")`).
4. **Contract-First Parallelism:** When two departments need a new signal, field, or node name, Producer commits the contract to `TECH_CONTRACTS.md` and `core/` **before** launching the parallel Wave.
5. **Surgical Fix Loop:** QA tickets always return to the exact owning department via `send_message` (continuing that agent's conversation context when active). After any fix, re-run the affected automated test(s) **and** re-verify with the blocking QA agent.
6. **Session & Workspace Hygiene:** Always open `C:\ChienTruongTayNam77_FPS` as the active Antigravity workspace. Start a fresh conversation per major version/sprint (e.g. `v4.0.0`) using `/plan` -> `/goal` (or `/teamwork`) so context stays crisp. Use `/compact` only when mid-sprint context grows large, and `/learn` when codifying a durable studio preference.
7. **Mandatory Live In-Game Playtest & Visual Screenshot Verification (`ADR-0008` / `TN-STD-003`):** Source-code audits and headless tests alone NEVER authorize marking a version `DONE` or tagging `vX.Y.Z`. Every milestone affecting rendering, lighting/color grading, shaders, 3D assets, weapons/ADS/recoil, AI visuals, VFX, maps, or UI/HUD MUST enter the actual running game in Live Forward Mobile Vulkan (`--rendering-driver vulkan --rendering-method mobile`), navigate real in-game states (Menu -> Battle -> Combat/ADS/Reload/Day & Night chapters), capture multi-angle `1280x720` (and `19.5:9` when UI changes) screenshots, compute objective luminance and dark-shadow readability metrics so scenes are never too dark/crushed on mobile OLED or washed out, and require **BOTH `qa-gameplay-tester` AND the Executive Producer** to directly open and inspect every captured screenshot via `read_file` before sign-off.
