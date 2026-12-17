#!/usr/bin/env python3
"""Automated regression suite for TN-STD-002 3-Tier Anti-Hang Guards.

Verifies:
1. tools/ci/run_godot_guarded.ps1 fail-fast behavior (auto ProjectPath inference,
   missing -GodotArgs exits 2 in < 2s without stdin hang).
2. .agents/plugins/taynam77-studio/hooks/pre_tool_guard.py legacy + new Tier 1 rules:
   - Legacy: Blender factory reset deny, bare Godot deny, destructive git ask,
     0-Emoji Gate deny, Asset-Only DLC Gate deny.
   - New: run_godot_guarded.ps1 missing -GodotArgs / -TimeoutSec deny,
     stdin-blocking Read-Host / pause / cmd /k / choice deny,
     heavy/long commands missing or out-of-range NotificationTimeoutSeconds deny,
     properly guarded commands & safe read-only inspections allow.
"""

import json
import os
import subprocess
import sys
import time
from pathlib import Path


REPO_ROOT = Path(__file__).resolve().parents[2]
GUARD_HOOK = REPO_ROOT / ".agents" / "plugins" / "taynam77-studio" / "hooks" / "pre_tool_guard.py"
GODOT_WRAPPER = REPO_ROOT / "tools" / "ci" / "run_godot_guarded.ps1"


def invoke_hook(tool_name: str, args: dict) -> dict:
    payload = {"toolCall": {"name": tool_name, "args": args}}
    proc = subprocess.run(
        [sys.executable, "-B", str(GUARD_HOOK)],
        input=json.dumps(payload),
        capture_output=True,
        text=True,
        encoding="utf-8",
        timeout=10,
        check=False,
    )
    if proc.returncode != 0:
        raise RuntimeError(f"Hook exited {proc.returncode}: stderr={proc.stderr}")
    return json.loads(proc.stdout)


def run_ps1_guard(ps_args: list[str], timeout_sec: float = 15.0) -> tuple[int, float, str, str]:
    t0 = time.monotonic()
    proc = subprocess.run(
        ["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", str(GODOT_WRAPPER)] + ps_args,
        stdin=subprocess.DEVNULL,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        timeout=timeout_sec,
        check=False,
    )
    elapsed = time.monotonic() - t0
    return proc.returncode, elapsed, proc.stdout.strip(), proc.stderr.strip()


def main() -> int:
    passed = 0
    failed = 0

    def check(cond: bool, label: str, detail: str = "") -> None:
        nonlocal passed, failed
        if cond:
            passed += 1
            print(f"  [PASS] {label}" + (f" ({detail})" if detail else ""))
        else:
            failed += 1
            print(f"  [FAIL] {label}" + (f" ({detail})" if detail else ""), file=sys.stderr)

    print("=== [1/2] Testing tools/ci/run_godot_guarded.ps1 Fail-Fast Behavior ===")

    # 1a. Missing -ProjectPath with -TimeoutSec 30 -GodotArgs @('--version') -> infers repo root and exits 0.
    rc, dt, out, err = run_ps1_guard(["-TimeoutSec", "30", "-GodotArgs", "--version"], timeout_sec=35.0)
    check(
        rc == 0 and "4.7.2" in out,
        "Omitted -ProjectPath auto-infers repo root and executes --version cleanly",
        f"rc={rc}, elapsed={dt:.2f}s, out={out!r}",
    )

    # 1b. Missing -GodotArgs -> immediate exit 2 (< 2s), zero stdin hang.
    rc, dt, out, err = run_ps1_guard(["-TimeoutSec", "30"], timeout_sec=5.0)
    check(
        rc == 2 and dt < 2.0 and "Missing -GodotArgs" in err,
        "Missing -GodotArgs fails fast with exit 2 in < 2s without stdin prompt",
        f"rc={rc}, elapsed={dt:.2f}s, err={err.splitlines()[0] if err else ''!r}",
    )

    # 1c. No arguments at all -> immediate exit 2 (< 2s), zero stdin hang.
    rc, dt, out, err = run_ps1_guard([], timeout_sec=5.0)
    check(
        rc == 2 and dt < 2.0,
        "Zero-argument invocation fails fast with exit 2 in < 2s",
        f"rc={rc}, elapsed={dt:.2f}s",
    )

    print("=== [2/2] Testing pre_tool_guard.py Legacy & Tier 1 Anti-Hang Rules ===")

    hook_cases = [
        # --- Legacy Rules (Must stay 100% intact) ---
        (
            "Legacy: Blender read_factory_settings via execute_blender_code -> deny",
            "execute_blender_code",
            {"code": "import bpy; bpy.ops.wm.read_factory_settings(use_empty=True)"},
            "deny",
        ),
        (
            "Legacy: Blender read_factory_settings via call_mcp_tool -> deny",
            "call_mcp_tool",
            {
                "ServerName": "blender",
                "ToolName": "execute_blender_code",
                "Arguments": {"code": "bpy.ops.wm.read_factory_settings()"},
            },
            "deny",
        ),
        (
            "Legacy: Bare Godot execution bypassing wrapper -> deny",
            "run_command",
            {"CommandLine": r"& 'C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe' --headless --quit"},
            "deny",
        ),
        (
            "Legacy: Destructive git force-push -> ask",
            "run_command",
            {"CommandLine": "git push --force origin main"},
            "ask",
        ),
        (
            "Legacy: Destructive git reset --hard -> ask",
            "run_command",
            {"CommandLine": "git reset --hard HEAD~1"},
            "ask",
        ),
        (
            "Legacy: 0-Emoji Gate on GDScript write -> deny",
            "write_file",
            {
                "Path": str(REPO_ROOT / "ui" / "TestDummy.gd"),
                "Content": "var s = '\U0001F525 fire'\n",
            },
            "deny",
        ),
        (
            "Legacy: Asset-Only DLC Gate (.gd inside assets/packs/) -> deny",
            "write_file",
            {
                "Path": str(REPO_ROOT / "assets" / "packs" / "pack_audio_hq" / "bad.gd"),
                "Content": "extends Node\n",
            },
            "deny",
        ),
        (
            "Legacy: Clean JSON inside assets/packs/ -> allow",
            "write_file",
            {
                "Path": str(REPO_ROOT / "assets" / "packs" / "pack_audio_hq" / "pack_meta.json"),
                "Content": '{"id": "pack_audio_hq"}\n',
            },
            "allow",
        ),
        # --- New Tier 1: run_godot_guarded.ps1 parameter checks ---
        (
            "New: run_godot_guarded.ps1 missing -GodotArgs -> deny",
            "run_command",
            {
                "CommandLine": r"& 'C:\ChienTruongTayNam77_FPS\tools\ci\run_godot_guarded.ps1' -ProjectPath 'C:\ChienTruongTayNam77_FPS' -TimeoutSec 60",
                "NotificationTimeoutSeconds": 120,
            },
            "deny",
        ),
        (
            "New: run_godot_guarded.ps1 missing -TimeoutSec -> deny",
            "run_command",
            {
                "CommandLine": r"& 'C:\ChienTruongTayNam77_FPS\tools\ci\run_godot_guarded.ps1' -ProjectPath 'C:\ChienTruongTayNam77_FPS' -GodotArgs @('--version')",
                "NotificationTimeoutSeconds": 120,
            },
            "deny",
        ),
        (
            "New: run_godot_guarded.ps1 valid args but missing NotificationTimeoutSeconds -> deny",
            "run_command",
            {
                "CommandLine": r"& 'C:\ChienTruongTayNam77_FPS\tools\ci\run_godot_guarded.ps1' -TimeoutSec 60 -GodotArgs @('--version')",
            },
            "deny",
        ),
        (
            "New: run_godot_guarded.ps1 with NotificationTimeoutSeconds=0 -> deny",
            "run_command",
            {
                "CommandLine": r"& 'C:\ChienTruongTayNam77_FPS\tools\ci\run_godot_guarded.ps1' -TimeoutSec 60 -GodotArgs @('--version')",
                "NotificationTimeoutSeconds": 0,
            },
            "deny",
        ),
        (
            "New: run_godot_guarded.ps1 with NotificationTimeoutSeconds=901 -> deny",
            "run_command",
            {
                "CommandLine": r"& 'C:\ChienTruongTayNam77_FPS\tools\ci\run_godot_guarded.ps1' -TimeoutSec 60 -GodotArgs @('--version')",
                "NotificationTimeoutSeconds": 901,
            },
            "deny",
        ),
        (
            "New: run_godot_guarded.ps1 properly formed with NotificationTimeoutSeconds=120 -> allow",
            "run_command",
            {
                "CommandLine": r"& 'C:\ChienTruongTayNam77_FPS\tools\ci\run_godot_guarded.ps1' -ProjectPath 'C:\ChienTruongTayNam77_FPS' -TimeoutSec 90 -GodotArgs @('--headless','--audio-driver','Dummy','--script','res://tests/audit/test_wave1_core_fps.gd')",
                "NotificationTimeoutSeconds": 120,
            },
            "allow",
        ),
        # --- New Tier 1: Interactive stdin-blocking command checks ---
        (
            "New: Interactive Read-Host -> deny",
            "run_command",
            {"CommandLine": "$ans = Read-Host 'Continue?'"},
            "deny",
        ),
        (
            "New: Interactive standalone pause -> deny",
            "run_command",
            {"CommandLine": "Write-Host 'done'; pause"},
            "deny",
        ),
        (
            "New: Interactive cmd /k -> deny",
            "run_command",
            {"CommandLine": "cmd /k echo hello"},
            "deny",
        ),
        (
            "New: Interactive standalone choice -> deny",
            "run_command",
            {"CommandLine": "choice /C YN /M 'Proceed'"},
            "deny",
        ),
        (
            "New: Non-interactive word 'pause' in git commit message -> allow",
            "run_command",
            {"CommandLine": 'git commit -m "fix: pause menu routing"'},
            "allow",
        ),
        # --- New Tier 1: Heavy Python scripts require NotificationTimeoutSeconds ---
        (
            "New: build_dlc_packs.py missing NotificationTimeoutSeconds -> deny",
            "run_command",
            {"CommandLine": "python tools/ci/build_dlc_packs.py --dry-run"},
            "deny",
        ),
        (
            "New: build_dlc_packs.py with NotificationTimeoutSeconds=180 -> allow",
            "run_command",
            {
                "CommandLine": "python tools/ci/build_dlc_packs.py --dry-run",
                "NotificationTimeoutSeconds": 180,
            },
            "allow",
        ),
        (
            "New: generate_hq_audio_dlc.py missing NotificationTimeoutSeconds -> deny",
            "run_command",
            {"CommandLine": "python -u tools/audio/generate_hq_audio_dlc.py"},
            "deny",
        ),
        (
            "New: generate_fps_audio.py missing NotificationTimeoutSeconds -> deny",
            "run_command",
            {"CommandLine": "python tools/audio/generate_fps_audio.py"},
            "deny",
        ),
        (
            "New: generate_hq_audio_dlc.py with NotificationTimeoutSeconds=300 -> allow",
            "run_command",
            {
                "CommandLine": "python -u tools/audio/generate_hq_audio_dlc.py",
                "NotificationTimeoutSeconds": 300,
            },
            "allow",
        ),
        (
            "New: Fast py_compile check on heavy script without NotificationTimeoutSeconds -> allow",
            "run_command",
            {"CommandLine": "python -m py_compile tools/ci/build_dlc_packs.py tools/audio/generate_hq_audio_dlc.py"},
            "allow",
        ),
        (
            "New: Read-only Get-Content on run_godot_guarded.ps1 -> allow",
            "run_command",
            {"CommandLine": "Get-Content tools/ci/run_godot_guarded.ps1"},
            "allow",
        ),
    ]

    for label, tool_name, args, expected in hook_cases:
        res = invoke_hook(tool_name, args)
        got = res.get("decision")
        check(got == expected, label, f"expected={expected}, got={got}")

    print(f"=== STUDIO ANTI-HANG GUARD SUITE SUMMARY: PASSED={passed}  FAILED={failed} ===")
    return 0 if failed == 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
