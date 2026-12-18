---
name: release-gate-qa
description: >-
  Executes the mandatory dual independent Release Gate QA (qa-code-auditor and
  qa-gameplay-tester), static/headless/Vulkan verification, SideStore release checks,
  and ledger updates for Chien Truong Tay Nam 77-79. Use before any vX.Y.Z tag or release.
---

# Release Gate QA & SideStore Publishing SOP

No version may be marked `DONE` or tagged `vX.Y.Z` without **both** read-only QA subagents returning `PASS` or `PASS_WITH_P2` (`0` open `P0` and `0` open `P1`).

## Step 1: Automated Baseline (Producer)
Run inside `C:\ChienTruongTayNam77_FPS` (Windows PowerShell 5.1; invoke `run_godot_guarded.ps1` directly with `-ProjectPath`, `-TimeoutSec`, `-GodotArgs @(...)`, never flatten, and ALWAYS set `NotificationTimeoutSeconds: 120`–`300` on `run_command`):
1. `python tools/ci/static_audit.py --require-assets` -> must exit `0` (`0` errors).
2. Godot import gate:
   `& 'C:\ChienTruongTayNam77_FPS\tools\ci\run_godot_guarded.ps1' -ProjectPath 'C:\ChienTruongTayNam77_FPS' -TimeoutSec 120 -GodotArgs @('--headless','--import','--quit')`
   -> verify `0` errors and `0` `invalid UID` warnings (if stale UIDs appear, delete `.godot/uid_cache.bin` and re-run `--import`).
3. Run all `tests/audit/test_wave*.gd` headless (plus latest wave in Live Vulkan) and confirm every `SUMMARY:` line shows `0` failed and `0` orphan leaks.

## Step 2: Parallel Dual Independent QA, Live In-Game Playtest & Mandatory Watchdog (Veto Gate — `ADR-0008`)
Passing static audits or headless tests alone is **NEVER sufficient** to mark a version `DONE` or release `vX.Y.Z` (`docs/studio/DECISIONS/0008-live-ingame-visual-inspection-gate.md`). Either run `tools/studio/workflows/release_gate.py` via `run_workflow`, or launch both in parallel via `invoke_subagent`:
- `qa-code-auditor`: inspects `git diff`, static audit, contracts, leaks, input routing, Metal/Forward Mobile limits, and `export_presets.cfg`.
- `qa-gameplay-tester`: **MUST enter the actual running game in Live Forward Mobile Vulkan (`--rendering-driver vulkan --rendering-method mobile`, matching Apple Metal iOS)** via `run_godot_guarded.ps1` (with `NotificationTimeoutSeconds: 120`–`180` on every `run_command`, self-killing hung tasks via `manage_task(Action="kill")` if notified), navigate real in-game states (**Menu -> Battle -> Combat / Hipfire / ADS Iron Sights / Reload / Day & Night chapters**), capture multi-angle `1280x720` (and `19.5:9` mobile aspect when UI changes) PNGs into `<artifactDir>\scratch\`, compute **objective readability/luminance metrics** (mean luminance, dark-shadow pixel ratio, and highlight clipping on daylight & night maps so scenes are never too dark/crushed on mobile OLED or washed out), inspect **every** PNG directly via `read_file`, and verify Draw Calls (`< 350`), FPS, recoil, 5-weapon hold/reload framing, AI cover (`run18 == 0`, `bad_tag == 0`), and `19.5:9` HUD.
- **Mandatory Executive Producer Direct Visual Inspection (`ADR-0008`):** Before approving Step 3/Step 4 sign-off, the **Executive Producer (Chief Architect)** MUST also directly open and inspect **every** captured in-game PNG via `read_file` (verifying real visual clarity, brightness/readability, enemy silhouettes, 3D iron-sight alignment, hand/prop clipping, Z-fighting, and HUD framing firsthand). Never waive live visual inspection based on code or headless test passes alone.
- **Mandatory Producer Watchdog Timer:** Immediately alongside dispatching Dual QA via `invoke_subagent`, schedule a one-shot watchdog (`schedule(DurationSeconds=480, TimerCondition="any")`). If either QA subagent responds within 8 minutes, the timer cancels automatically at zero token cost.
- **8-Minute Rescue Protocol (if Watchdog fires):**
  1. Check each active QA subagent's `transcript.jsonl`, running child processes (`powershell.exe`, `Godot*.exe`, `python.exe`), and task logs (`0 bytes` or stale `> 5 minutes`).
  2. If a child process is hung (e.g. frozen Godot or PowerShell waiting on stdin), kill **only** that hung child PID so the QA subagent recovers with its findings intact.
  3. If a QA subagent itself is wedged beyond recovery, kill only that subagent via `manage_subagents(Action="kill", ConversationIds=[...])`, verify `git status` is clean (QA is read-only), re-dispatch a fresh QA subagent, and arm a fresh 480s `TimerCondition="any"` Watchdog timer.

## Step 3: Surgical Fix Loop & Ledger
- If either QA agent returns `BLOCK`, log every `P0`/`P1` ticket in `docs/studio/BUG_LEDGER.md`.
- Dispatch surgical fixes to the exact owning department subagent, re-run affected tests, and re-submit to the blocking QA agent(s) until `0` open `P0`/`P1`.
- Update `docs/studio/BUG_LEDGER.md` (status + root cause + regression test), `docs/studio/SPRINT_BOARD.md`, `ROADMAP.md`, and `project.godot` version.

## Step 4: Release & Live SideStore Verification (When Approved)
1. Confirm `git status` has zero stray scratch files and zero unwanted files in `assets/packs/`.
2. Commit cleanly on `main`, create annotated tag `vX.Y.Z`, and push `origin main` + `origin vX.Y.Z` (only when Founder asks to release).
3. Monitor GitHub Actions via `https://api.github.com/repos/Nguyen-Thong-Dev/chientruongtaynam77/actions/runs` (use `schedule` timers, never shell `sleep`):
   - `Headless QA & 0-Emoji Verification` (`completed / success`, all `[1/N]..[N/N]`).
   - `Build iOS Unsigned IPA & Update SideStore` (`completed / success`).
4. Verify live HTTP `200` on:
   - `https://raw.githubusercontent.com/Nguyen-Thong-Dev/chientruongtaynam77/main/apps.json?t=<unix>` (valid JSON, `version == "X.Y.Z"`).
   - `iconURL` and `downloadURL` (`.ipa` `Content-Length` matches `apps.json` and release asset byte-for-byte, and `< 150 MB`).
5. Run `git -C C:\ChienTruongTayNam77_FPS pull --ff-only origin main` to sync CI's `apps.json` commit locally.
