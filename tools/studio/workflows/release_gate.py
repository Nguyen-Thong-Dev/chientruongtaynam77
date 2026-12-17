"""Reusable Antigravity run_workflow: Dual Independent Release Gate QA.

Invoke via:
  run_workflow(
      ScriptPath=r"C:\\ChienTruongTayNam77_FPS\\tools\\studio\\workflows\\release_gate.py",
      Cwd=r"C:\\ChienTruongTayNam77_FPS",
      Description="Tay Nam 77 Dual Release Gate QA",
      Args={"target_version": "4.0.0", "base_ref": "HEAD", "scratch_dir": "..."},
  )
"""

import json

REPO = r"C:\ChienTruongTayNam77_FPS"
target_version = str(args.get("target_version") or "next")
base_ref = str(args.get("base_ref") or "HEAD")
scratch_dir = str(args.get("scratch_dir") or "")

TICKET_SCHEMA = {
    "type": "object",
    "properties": {
        "id": {"type": "string"},
        "severity": {"type": "string", "enum": ["P0", "P1", "P2"]},
        "location": {"type": "string"},
        "owner": {"type": "string"},
        "summary": {"type": "string"},
        "repro_or_fix": {"type": "string"},
    },
    "required": ["id", "severity", "location", "owner", "summary", "repro_or_fix"],
}

QA_REPORT_SCHEMA = {
    "type": "object",
    "properties": {
        "verdict": {"type": "string", "enum": ["PASS", "PASS_WITH_P2", "BLOCK"]},
        "summary": {"type": "string"},
        "metrics": {"type": "object"},
        "tickets": {"type": "array", "items": TICKET_SCHEMA},
        "evidence": {"type": "array", "items": {"type": "string"}},
    },
    "required": ["verdict", "summary", "tickets", "evidence"],
}

phase(f"Phase 1: Automated Static & Import Baseline ({target_version})")
baseline_cmd = (
    f"$r = '{REPO}'; "
    "python \"$r\\tools\\ci\\static_audit.py\" --require-assets; "
    "Write-Host \"STATIC_EXIT=$LASTEXITCODE\"; "
    "$runner = \"$r\\tools\\ci\\run_godot_guarded.ps1\"; "
    "& $runner -ProjectPath $r -TimeoutSec 120 -GodotArgs @('--headless','--import','--quit'); "
    "Write-Host \"IMPORT_EXIT=$LASTEXITCODE\""
)
baseline_out = await call_tool(
    "run_command",
    CommandLine=baseline_cmd,
    WaitMsBeforeAsync=10000,
    NotificationTimeoutSeconds=180,
    toolSummary="Run static audit and import gate",
)
log("Baseline output (tail):", baseline_out[-2000:])

phase(f"Phase 2: Parallel Dual Independent QA ({target_version})")
code_prompt = (
    f"Perform a full read-only Release Gate source audit for target version {target_version} "
    f"at {REPO} (inspect git diff against {base_ref}, plus untracked files). "
    "Read docs/studio/TECH_CONTRACTS.md and docs/studio/BUG_LEDGER.md first. "
    "Run `python tools/ci/static_audit.py --require-assets` and inspect GDScript, shaders, "
    "JSON, export_presets.cfg, and CI workflows line-by-line. "
    "NEVER modify any file in the repository. Return strict JSON via finish."
)

scratch_note = (
    f"Write any temporary probe scripts or PNG captures strictly inside: {scratch_dir}"
    if scratch_dir
    else "Do NOT write any temporary files inside the repository; use your assigned scratch dir."
)
gameplay_prompt = (
    f"Perform a full read-only Release Gate Live Gameplay QA for target version {target_version} "
    f"at {REPO}. Read docs/studio/BUG_LEDGER.md and docs/studio/ART_BIBLE.md first. "
    "Run Godot strictly via tools/ci/run_godot_guarded.ps1 (-TimeoutSec 120, -GodotArgs @(...)). "
    "Execute Wave 1..N regression tests + Live Vulkan verification, capture screenshots, inspect "
    "every screenshot with read_file, record peak Draw Calls (< 350), orphan count (0), input "
    "routing (pause/world freeze/fixed joystick), recoil, 5-weapon framing, and AI cover telemetry "
    "(run18 == 0, bad_tag == 0). "
    f"{scratch_note} NEVER modify any production file in {REPO}. Return strict JSON via finish."
)

qa_jobs = [
    ("qa-code-auditor", f"Code Audit QA ({target_version})", code_prompt),
    ("qa-gameplay-tester", f"Live Gameplay QA ({target_version})", gameplay_prompt),
]

code_report, gameplay_report = await parallel(
    qa_jobs,
    lambda item: agent(
        prompt=item[2],
        schema=QA_REPORT_SCHEMA,
        role=item[1],
        type_name=item[0],
        workspace="inherit",
    ),
)

phase("Phase 3: Gate Verdict")
all_tickets = list(code_report.get("tickets", [])) + list(gameplay_report.get("tickets", []))
blockers = [t for t in all_tickets if t.get("severity") in ("P0", "P1")]
if code_report.get("verdict") == "BLOCK" or gameplay_report.get("verdict") == "BLOCK" or blockers:
    final_verdict = "BLOCK"
elif all_tickets:
    final_verdict = "PASS_WITH_P2"
else:
    final_verdict = "PASS"

result = {
    "target_version": target_version,
    "final_verdict": final_verdict,
    "blocker_count": len(blockers),
    "code_audit": code_report,
    "gameplay_qa": gameplay_report,
}
print(json.dumps(result, ensure_ascii=False, indent=2))
