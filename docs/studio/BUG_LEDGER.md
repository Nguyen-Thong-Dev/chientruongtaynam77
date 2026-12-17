# Regression Bug Ledger — Tay Nam 77 Game Studio

> **Purpose:** Permanent memory of every `P0`, `P1`, and notable `P2` defect, its root cause, and the automated regression check that prevents it from returning.
> Both QA agents (`qa-code-auditor`, `qa-gameplay-tester`) MUST check this ledger on every release gate.

---

## Open Defects
*(None — `0` open `P0`, `0` open `P1`, `0` open `P2` as of `v3.6.0` release `e26d1a4`.)*

---

## Resolved & Regression-Guarded Defects

| ID | Sev | Found In | Owner | Root Cause | Fix & Permanent Regression Guard | Status |
| :--- | :---: | :---: | :--- | :--- | :--- | :---: |
| `P0-1` | P0 | `v3.5.0` | `eng-ux-av` | `TouchControlsOverlay` swallowed real mouse/touch clicks before reaching `TacticalHUD` pause button. | Set `mouse_filter = MOUSE_FILTER_IGNORE`, wired `_excluded_rect_provider`, added direct non-emulated input handler in `TacticalHUD`. Guard: `test_wave8_v36_fixes.gd`. | CLOSED |
| `P0-2` | P0 | `v3.5.0` | `eng-ux-av` | `BattleLevel` stayed `PROCESS_MODE_INHERIT`/`ALWAYS` so player/AI kept moving while paused. | Set `BattleLevel` and `_battle_container` to `PROCESS_MODE_PAUSABLE`; pause modals stay `PROCESS_MODE_ALWAYS`. Guard: `test_wave8_v36_fixes.gd` (`delta < 0.01m`). | CLOSED |
| `P0-3` | P0 | `v3.5.0` | `eng-gameplay` | AKM/RPD kicked sharply upward (`24.5 deg` / `42.75 deg`) with no spring recovery. | Tuned `data/weapons.json` + synced fallback (`akm pitch 0.72`, `rpd 0.78`); added recoverable pitch/yaw spring in `PlayerController.gd` (`>= 45%` recovery in `0.85s`). Guard: `test_wave8_v36_fixes.gd`. | CLOSED |
| `P0-4` | P0 | `v3.5.0` | `eng-ai-world` | AI on both sides fired while sprinting and ignored cover (low hysteresis; enemies lacked `_level_builder`). | Wired `set_level_builder(_level_builder)` in `MissionDirector`; boosted cover incumbency (`+22.0`); added `SEEK_COVER`/`IN_COVER` & duck/peek/burst; `0` shots at `h_spd > 1.8 m/s`. Guard: `test_wave8_v36_fixes.gd`. | CLOSED |
| `P0-5` | P0 | `v3.5.0` | `eng-ai-world` | Squad `EventBus.weapon_fired` lacked friendly prefix, causing red enemy compass pings. | Prefixed squad fire with `"squad_"`; `TacticalHUD` ignores `vn_`/`ally_`/`squad_`. Guard: `test_wave8_v36_fixes.gd` (`bad_tag == 0`). | CLOSED |
| `P1-1` | P1 | `v3.5.0` | `eng-ux-av` | Movement joystick floated/re-centered toward arbitrary touches. | Locked `_joystick_center = _joystick_home` with `radius * 1.48` capture; ignore touches outside. Guard: `test_wave8_v36_fixes.gd` (`drift == 0.000px`). | CLOSED |
| `P1-2` | P1 | `v3.5.0` | `eng-ux-av` | iOS emulated mouse events caused double-toggle on pause/ADS/stance. | Dropped `device == InputEvent.DEVICE_ID_EMULATION` in mouse handlers. Guard: `test_wave6` + `test_wave8`. | CLOSED |
| `P1-3` | P1 | `v3.5.0` | `art-blender-lead` | Single shared FP hold pose clipped across weapons; fingers flipped at 90 deg ("jazz hands"); jagged cuff. | Rebuilt `fp_arms.glb` (16 IK clips, per-weapon `hold_*`/`reload_*`), fixed palm knuckle hinge axis (`hy x hz`), bisected planar rolled cuff, removed grey wristwatch. Guard: `test_wave8_v36_fixes.gd`. | CLOSED |
| `P1-4` | P1 | `v3.5.0` | `art-blender-lead` | Trees had trunk poking above foliage crown and `alphaMode=BLEND` sorting glitches. | Rebuilt `tree_dipterocarp`, `tree_palm`, `bamboo_cluster`; patched glTF JSON `alphaMode=MASK` + `doubleSided=true`; `foliage max Y > bark max Y + 1.0m`. Guard: `test_wave8_v36_fixes.gd`. | CLOSED |
| `P1-5` | P1 | `v3.5.0` | `art-blender-lead` | JPEG 4:2:0 compressed ORM/normal maps + bad B41 roughness (`0.075`) & gold RPD tint looked like plastic toys. | Restored clean `HEAD` GLBs; kept all ORM/normal maps lossless PNG; re-calibrated charcoal parkerized steel & walnut roughness (`0.61-0.79`). Guard: `optimize_glb.ps1` + `test_wave8`. | CLOSED |
| `NEW-P1-1` | P1 | `v3.6.0` QA | `eng-ai-world` | Flank/bounding cover probe mutated `occupied_by` before checking `>= 3.5m` hop distance. | Added `LevelBuilder.claim_cover_id()`; probes use empty claimer (read-only) first. Guard: `test_wave8_v36_fixes.gd`. | CLOSED |
| `NEW-P1-2` | P1 | `v3.6.0` QA | `eng-ai-world` | `_blocked_shot_streak >= 3` re-picked the same blocked cover / never reset. | Added `_blocked_cover_ignore_id` in `SquadAIController` and immediate reset + `bad_id` exclusion in `EnemyAIController`. Guard: `test_wave8_v36_fixes.gd`. | CLOSED |
| `BUG-V36-02` | P1 | `v3.6.0` QA | `eng-ai-world` | `add_suppression` yanked `SEEK_COVER` enemies into `SUPPRESSED` mid-scramble; `squad_` fire caused perma-pin (`0` KR shots). | Ignored suppression during `SEEK_COVER`, scaled non-player suppression `0.38x`, added `2.3s` pin cap + `2.0s` immunity, kept `detection_meter` on peek LOS (`>= 0.55`). Verified: `16` KR shots in 16s probe. | CLOSED |
| `BUG-V36-07` | P2 | `v3.6.0` QA | `art-blender-lead` | 7 stale `invalid UID` warnings after replacing sidecar `.jpg` with `.png`. | Deleted `.godot/uid_cache.bin` and re-ran `--headless --import` -> `0` UID warnings. | CLOSED |
| `BUG-V36-BIPOD` | P2 | `v3.6.0` QA | `art-blender-lead` | RPD `Bipod` floated below barrel (`(0,-0.022,-0.56)`). | Re-anchored pivot at `(0.0, -0.002, -0.495)` flush in gas-block collar; rotates `+90 deg` in-place (`< 0.05m`). Guard: `test_wave8_v36_fixes.gd`. | CLOSED |
| `BUG-13` | P2 | `v3.5.0` | `eng-ux-av` | Pause controls hint still showed obsolete `"C Ngồi/Trượt"` after slide removal. | Updated label to `"C Ngồi"` in `PauseAndSettingsUI.gd`. | CLOSED |
