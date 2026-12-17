# `tests/` Rules — Writer: `eng-platform-devops` | Runners: QA & Producer

- Always invoke Godot via `tools/ci/run_godot_guarded.ps1` with `-TimeoutSec` (`& $runner -ProjectPath $root -TimeoutSec 120 -GodotArgs @(...)`). Never run bare `godot.exe`.
- Every `--script` test MUST call `get_tree().quit(exit_code)` on **every** branch (pass, fail, early return) and print a clear `SUMMARY:` line.
- Under Godot `4.7.2` headless mode, `root.size` is `(64, 64)` (`0.05x` stretch). Pass logical canvas coordinates via `root.push_input(ev, true)` (`in_local_coords = true`).
- Always verify `Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)` returns `0` after teardown.
- Register every new `test_waveN_*.gd` suite in `.github/workflows/qa-headless.yml`.
- QA subagents (`qa-gameplay-tester`, `qa-code-auditor`) must NOT modify files inside `tests/`; place temporary probe scripts inside the assigned `<artifactDir>\scratch\` folder.
