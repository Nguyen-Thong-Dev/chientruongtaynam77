"""Reusable Antigravity run_workflow: Disjoint-Whitelist Parallel Wave Dispatch.

Validates BEFORE launching any worker that:
1. Task count is between 1 and 10 (ROADMAP.md Section 2.2 cap).
2. No two tasks share or overlap in `write_whitelist` (exact or directory-prefix).
3. At most ONE task holds the Blender MCP lock (`art-blender-lead` or `uses_blender=True`).

Invoke via:
  run_workflow(
      ScriptPath=r"C:\\ChienTruongTayNam77_FPS\\tools\\studio\\workflows\\wave_dispatch.py",
      Cwd=r"C:\\ChienTruongTayNam77_FPS",
      Description="Dispatch Wave 10",
      Args={
          "wave_name": "Wave 10",
          "tasks": [
              {
                  "role": "Wave 10A Gameplay",
                  "type_name": "eng-gameplay",
                  "write_whitelist": ["gameplay/WeaponSystem.gd", "data/weapons.json"],
                  "prompt": "...",
              },
              {
                  "role": "Wave 10B AI & World",
                  "type_name": "eng-ai-world",
                  "write_whitelist": ["gameplay/EnemyAIController.gd"],
                  "prompt": "...",
              },
          ],
      },
  )
"""

import json

wave_name = str(args.get("wave_name") or "Studio Wave")
tasks = args.get("tasks") or []

if not isinstance(tasks, list) or not (1 <= len(tasks) <= 10):
    raise ValueError(f"tasks must contain 1..10 items; got {len(tasks) if isinstance(tasks, list) else type(tasks).__name__}")

ALLOWED_TYPES = {
    "ld-historian",
    "art-blender-lead",
    "eng-gameplay",
    "eng-ai-world",
    "eng-ux-av",
    "eng-platform-devops",
    "qa-gameplay-tester",
    "qa-code-auditor",
    "self",
}


def _norm(p: str) -> str:
    s = str(p).strip().replace("\\", "/").lstrip("./")
    if s.endswith("/**"):
        s = s[:-2]
    if s.endswith("/*"):
        s = s[:-1]
    return s.lower()


def _overlaps(a: str, b: str) -> bool:
    if not a or not b:
        return True
    if a == b:
        return True
    if a.endswith("/") and b.startswith(a):
        return True
    if b.endswith("/") and a.startswith(b):
        return True
    return False


phase(f"{wave_name}: Preflight Whitelist & Lock Check")
blender_holders = []
normalized_lists = []
for idx, t in enumerate(tasks):
    role = str(t.get("role") or f"Worker-{idx + 1}")
    tname = str(t.get("type_name") or "self")
    if tname not in ALLOWED_TYPES:
        raise ValueError(f"Task '{role}' has unsupported type_name '{tname}'")
    if tname == "art-blender-lead" or bool(t.get("uses_blender", False)):
        blender_holders.append(role)
    wl = t.get("write_whitelist") or []
    if not isinstance(wl, list):
        raise ValueError(f"Task '{role}' write_whitelist must be a list")
    normalized_lists.append((role, [_norm(p) for p in wl]))

if len(blender_holders) > 1:
    raise ValueError(f"Single Blender MCP lock violated by: {blender_holders}")

for i in range(len(normalized_lists)):
    r1, l1 = normalized_lists[i]
    for j in range(i + 1, len(normalized_lists)):
        r2, l2 = normalized_lists[j]
        for p1 in l1:
            for p2 in l2:
                if _overlaps(p1, p2):
                    raise ValueError(
                        f"Overlapping Write Whitelist between '{r1}' ({p1}) and '{r2}' ({p2})"
                    )

log(f"Preflight PASSED: {len(tasks)} disjoint worker(s), blender_holders={blender_holders}")

WORKER_SCHEMA = {
    "type": "object",
    "properties": {
        "status": {"type": "string", "enum": ["DONE", "BLOCKED"]},
        "files_changed": {"type": "array", "items": {"type": "string"}},
        "summary": {"type": "string"},
        "checks_run": {"type": "array", "items": {"type": "string"}},
        "notes_or_blockers": {"type": "array", "items": {"type": "string"}},
    },
    "required": ["status", "files_changed", "summary", "checks_run"],
}


def _build_prompt(t: dict) -> str:
    role = str(t.get("role") or "Worker")
    wl = t.get("write_whitelist") or []
    wl_lines = "\n".join(f"- {p}" for p in wl) if wl else "- (READ-ONLY: no production edits)"
    return (
        f"[{wave_name} | {role}]\n\n"
        f"STRICT WRITE WHITELIST (you may ONLY edit/create files matching these paths):\n"
        f"{wl_lines}\n\n"
        f"TASK:\n{t.get('prompt', '')}\n\n"
        "Verify all edits against AGENTS.md, docs/studio/TECH_CONTRACTS.md, and 0-Emoji Gate. "
        "Run Godot only via tools/ci/run_godot_guarded.ps1. Return strict JSON via finish."
    )


phase(f"{wave_name}: Parallel Execution")
reports = await parallel(
    tasks,
    lambda t: agent(
        prompt=_build_prompt(t),
        schema=WORKER_SCHEMA,
        role=str(t.get("role") or t.get("type_name") or "Worker"),
        type_name=str(t.get("type_name") or "self"),
        workspace="inherit",
        model=t.get("model"),
    ),
)

output = [
    {"role": tasks[i].get("role"), "type_name": tasks[i].get("type_name"), "report": reports[i]}
    for i in range(len(tasks))
]
print(json.dumps({"wave_name": wave_name, "results": output}, ensure_ascii=False, indent=2))
