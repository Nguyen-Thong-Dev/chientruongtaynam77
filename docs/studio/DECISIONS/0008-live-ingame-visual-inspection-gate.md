# ADR-0008: Mandatory Live In-Game Playtest & Visual Screenshot Verification Gate (`TN-STD-003`)

- **Status:** Accepted (`2026-12-18`)
- **Owner:** Founder / Executive Producer / `qa-gameplay-tester`

## Context
During Stage A core production (`v3.8.0`–`v3.10.4`), automated static audits (`static_audit.py`), line-by-line source reviews (`qa-code-auditor`), and 14-wave headless test suites (`--headless --audio-driver Dummy`) proved highly effective at catching regressions in logic, contracts, memory leaks, and data integrity.

However, **passing static audits and headless tests 100% does NOT guarantee that the game actually looks, reads, or plays well on a real mobile screen.** Real player-facing defects frequently escape code-only and headless checks and only surface when rendering real frames:
- Scenes that are too dark or shadow-crushed on mobile OLED displays (especially daylight/dusk/night transitions or LUT grading).
- Washed-out skies, blown highlights, or muddy fog destroying enemy silhouette contrast at `30–80m`.
- Clipping first-person hands/fingers, misaligned 3D iron sights, floating limbs/bipods, or props floating above terrain.
- HUD overlap, cramped touch buttons, or toast/banner collisions on `19.5:9` notched iPhones.
- Decal Z-fighting, blocky VFX artifacts, or missing/broken lighting states in specific chapters.

Accordingly, the Founder issued a permanent studio governance directive:
> *"Hãy cập nhật vào roadmap về quy tắc làm việc nên có bước kiểm tra thực tế của game vào game và chụp ảnh để biết thực sự vấn đề thay vì chỉ chạy kiểm tra mã nguồn."*

## Decision
Establish **`TN-STD-003` — Mandatory Live In-Game Playtest & Visual Screenshot Verification Gate** as a non-negotiable studio release invariant across `ROADMAP.md`, `AGENTS.md`, `STUDIO_CHARTER.md`, `release-gate-qa`, and `qa-gameplay-tester`:

1. **Mandatory Scope:**
   - Every milestone or hotfix affecting **rendering, lighting/color grading, shaders, 3D assets, weapons/ADS/recoil, AI visuals, VFX, maps/chapters, or UI/HUD** MUST execute this gate before sign-off.
2. **Real Live Engine Execution (Forward Mobile Vulkan):**
   - Launch the actual running game via `tools/ci/run_godot_guarded.ps1` using Live Forward Mobile Vulkan (`--rendering-driver vulkan --rendering-method mobile`, matching Apple Metal iOS Forward Mobile rendering behavior).
3. **Real In-Game State Navigation & Multi-Angle Captures:**
   - Navigate genuine player flows — **Main Menu -> Live Battle -> Combat / Hipfire / 3D ADS Iron Sights / Reload / Day & Night Chapters** (e.g., `ch00_thao_truong`, `ch01_xa_mat_1977`, `ch02_lo_go_1977`, `ch05_phnom_penh_1979`).
   - Capture multi-angle **`1280x720`** PNG screenshots into the scratch artifact directory (`<artifactDir>\scratch\`), plus **`19.5:9`** mobile aspect captures whenever UI/HUD/safe-area layouts change.
4. **Objective Readability & Luminance Metrics:**
   - Compute objective image readability metrics on captured screenshots (including **mean luminance**, **dark-shadow pixel ratio**, and **highlight clipping ratio** across daylight and night chapters) so no chapter is ever shipped too dark/crushed on mobile OLED or washed out.
   - Verify live Draw Calls stay strictly `< 350` (target `160–280`) and `0` orphan leaks.
5. **Dual Direct Visual Inspection (`read_file`):**
   - **BOTH `qa-gameplay-tester` AND the Executive Producer (Chief Architect)** MUST directly open and visually inspect **every** captured screenshot via `read_file` before approving sign-off.
   - Any visual, readability, framing, clipping, silhouette, or HUD defect discovered in the screenshots triggers a mandatory surgical fix loop back to the owning department followed by fresh live re-capture and re-inspection.
6. **Hard Release Gate Invariant:**
   - Passing static source-code audits (`static_audit.py`, `qa-code-auditor`) or headless unit tests (`--headless --audio-driver Dummy`) alone is **NEVER sufficient** to mark any version `DONE` or release `vX.Y.Z`.

## Consequences
- Player-facing visual, brightness, silhouette, framing, and HUD defects are caught empirically in live rendered frames before iPhone SideStore deployment.
- Objective luminance/shadow metrics prevent gradual visual regressions across color grading, LUTs, HDRIs, shaders, and fog changes.
- Dual direct screenshot review (`qa-gameplay-tester` + Executive Producer via `read_file`) eliminates blind trust in numeric test counts alone.
