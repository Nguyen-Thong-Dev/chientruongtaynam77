---
name: sprint-wave
description: >-
  Orchestrates a version sprint or parallel engineering Wave across the 6 departments
  of Tay Nam 77 Game Studio with strictly disjoint Write Whitelists and frozen contracts.
  Use when planning or executing multi-file features, bug-fix waves, or v4.0+ milestones.
---

# Sprint & Parallel Wave Orchestration SOP

Run this SOP as **Executive Producer & Chief Architect** to keep parallel agents synchronized and conflict-free.

## Phase 1: Contract Freeze (Before Any Worker Edits)
1. Identify the target version/sprint and update `docs/studio/SPRINT_BOARD.md`.
2. If any `EventBus` signal, physics layer/mask, weapon ID, chapter JSON schema, or DLC contract changes, update `docs/studio/TECH_CONTRACTS.md` (and `core/EventBus.gd` / `core/GameConstants.gd` via `eng-platform-devops`) **first**, before parallel workers start.
3. If the version introduces a major structural choice, write a short ADR in `docs/studio/DECISIONS/NNNN-title.md`.
4. If new 3D/PBR/rig assets are required, run `art-blender-lead` **first** (or in its own non-overlapping asset phase) so downstream engineers bind to verified GLBs, pivots, and clip names. Only **one** agent may touch Blender MCP at a time.

## Phase 2: Disjoint Write Whitelist Partitioning
1. Consult `docs/studio/STUDIO_CHARTER.md` for default department ownership.
2. Assign up to **10 parallel workers** per Wave (split a heavy department into two workers if needed).
3. Verify the **pairwise intersection of every worker's Write Whitelist is empty**. Zero files may be writable by two concurrent workers.
4. Every worker brief must specify:
   - Exact Write Whitelist (and explicit "do not touch" neighbors).
   - Relevant `TECH_CONTRACTS.md` and `BUG_LEDGER.md` invariants.
   - Concrete acceptance checks and required handoff summary.

## Phase 3: Dispatch & Monitor
- For manual/adaptive waves (2-4 workers): invoke department subagents (`ld-historian`, `art-blender-lead`, `eng-gameplay`, `eng-ai-world`, `eng-ux-av`, `eng-platform-devops`) in parallel using `invoke_subagent` (do NOT poll; wait for reactive wakeup).
- For manifest-driven repeatable waves: execute `tools/studio/workflows/wave_dispatch.py` via `run_workflow` (automatically rejects overlapping Write Whitelists before spawning).
- When a bug needs a fix after QA, message the **exact owning subagent** via `send_message` with a surgical fix scope — never let a different department patch another department's file silently.

## Phase 4: Wave Exit & Board Update
1. Run `python tools/ci/static_audit.py --require-assets` and relevant guarded tests via `tools/ci/run_godot_guarded.ps1`.
2. Move completed tickets on `docs/studio/SPRINT_BOARD.md` to `In QA`.
3. Hand off to the `release-gate-qa` skill before marking any version `DONE` or tagging `vX.Y.Z`.
