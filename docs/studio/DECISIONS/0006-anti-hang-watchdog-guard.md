# ADR-0006: 3-Tier Anti-Hang Guard & Watchdog Self-Rescue Architecture (`TN-STD-002`)

- **Status:** Accepted (`2026-12-17`)
- **Owner:** Executive Producer / `eng-platform-devops`

## Context
During autonomous multi-agent Waves and overnight `/goal` runs on Windows PowerShell 5.1, a single malformed command or missing mandatory script parameter (such as omitting `-GodotArgs` or `-ProjectPath` on a `[Parameter(Mandatory=$true)]` script, or running an interactive stdin command) causes PowerShell to silently block forever awaiting console input. If a background `run_command` lacks `NotificationTimeoutSeconds` or Producer waits indefinitely without a watchdog timer, an entire subagent or Wave can stall silently with a `0-byte` log file.

## Decision
Establish a **3-tier mechanical & procedural anti-hang defense** across the studio without touching any gameplay code or game assets:

1. **Tier 1 — Fail-Fast Prevention (Zero Stdin Blocking):**
   - `tools/ci/run_godot_guarded.ps1` removes `[Parameter(Mandatory=$true)]` from `$ProjectPath` and `$GodotArgs`, auto-resolves `$ProjectPath` to the repository root (`Join-Path $PSScriptRoot "..\.."`) when omitted, validates `$GodotArgs` and `$TimeoutSec` immediately, and exits with code `2` and a clear stderr usage error in `< 1s` rather than prompting on stdin.
   - `.agents/plugins/taynam77-studio/hooks/pre_tool_guard.py` mechanically denies:
     - `run_godot_guarded.ps1` invocations missing `-GodotArgs` or `-TimeoutSec` (returning a standard PowerShell 5.1 example).
     - Interactive stdin commands (`Read-Host`, standalone `pause`, `cmd /k`, standalone `choice`).
     - Heavy/long script executions (`run_godot_guarded.ps1`, `build_dlc_packs.py`, `generate_hq_audio_dlc.py`, `generate_fps_audio.py`) missing a valid `NotificationTimeoutSeconds` in `1..900`.
2. **Tier 2 — Watchdog Auto-Detection & Surgical Rescue (`sprint-wave` & `release-gate-qa` SOPs):**
   - Producer arms `schedule(DurationSeconds=480, TimerCondition="any")` alongside every `invoke_subagent` dispatch (auto-cancels at zero token cost when any subagent responds early).
   - If the 8-minute Watchdog fires, Producer inspects `transcript.jsonl`, active child processes (`powershell.exe`, `Godot*.exe`, `python.exe`), and stale/`0-byte` task logs:
     - Hung child process -> terminate only that hung PID so the subagent resumes without losing progress.
     - Wedged subagent -> `manage_subagents(Action="kill")`, verify `git status` to preserve valid partial work, launch a replacement scoped to the remaining tasks, and arm a new 480s Watchdog.
   - Subagents MUST pass `NotificationTimeoutSeconds` (`120`–`300`) on long commands and self-kill hung tasks via `manage_task(Action="kill")` before retrying.
3. **Tier 3 — Studio-Wide Governance & Agent Synchronization:**
   - All 8 permanent studio agents (`ld-historian`, `art-blender-lead`, `eng-gameplay`, `eng-ai-world`, `eng-ux-av`, `eng-platform-devops`, `qa-code-auditor`, `qa-gameplay-tester`) embed `Anti-Hang & Timeout Discipline` (with `manage_task` enabled across all 8), mirrored in `AGENTS.md`, `.agents/plugins/taynam77-studio/rules/AGENTS.md`, and `docs/studio/STUDIO_CHARTER.md`.

## Consequences
- PowerShell 5.1 can never hang silently waiting for mandatory parameter stdin in `run_godot_guarded.ps1`.
- Bad invocations fail immediately (`< 1s`) at the PreToolUse hook layer before spawning any shell process.
- Multi-agent Waves and overnight `/goal` runs gain bounded 8-minute failure recovery with zero data loss and zero extra token cost on healthy runs.
