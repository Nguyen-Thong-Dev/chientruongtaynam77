---
name: studio-boot
description: >-
  Initializes a new Tay Nam 77 Game Studio session for Chien Truong Tay Nam 77-79.
  Use at the start of every new conversation or sprint to synchronize git state,
  active backlog, open bugs, and hard budgets before assigning work to agents.
---

# Studio Session Boot SOP

Use this runbook whenever opening a fresh conversation or resuming work on `C:\ChienTruongTayNam77_FPS`.

## Steps

1. **Confirm Workspace & Repo Hygiene:**
   - Check that commands run against `C:\ChienTruongTayNam77_FPS`.
   - Run `git -C C:\ChienTruongTayNam77_FPS status --short` and `git -C C:\ChienTruongTayNam77_FPS log -n 5 --oneline`.
   - If the active workspace is not `C:\ChienTruongTayNam77_FPS`, remind the Founder to open that folder so `.agents/` and `AGENTS.md` auto-load.
2. **Load Single Source of Truth (SSOT) in Parallel:**
   - `C:\ChienTruongTayNam77_FPS\AGENTS.md`
   - `C:\ChienTruongTayNam77_FPS\docs\studio\SPRINT_BOARD.md`
   - `C:\ChienTruongTayNam77_FPS\docs\studio\BUG_LEDGER.md`
   - `C:\ChienTruongTayNam77_FPS\ROADMAP.md` (Section 1 Version Registry and active version only if large)
3. **Load Only Relevant Deep Docs (Progressive Disclosure):**
   - Architecture/signals/layers -> `docs/studio/TECH_CONTRACTS.md`
   - 3D/PBR/lighting/trees/weapons -> `docs/studio/ART_BIBLE.md`
   - Mechanics/chapters/story -> `docs/studio/GDD.md`
   - File ownership / RACI -> `docs/studio/STUDIO_CHARTER.md`
4. **Report Concise Readiness Brief (Vietnamese):**
   - Current branch, commit, version (`project.godot`), and working tree status.
   - Any open `P0`/`P1` items in `BUG_LEDGER.md`.
   - Active/next sprint focus from `SPRINT_BOARD.md`, ready to execute `/plan` or `/goal`.
