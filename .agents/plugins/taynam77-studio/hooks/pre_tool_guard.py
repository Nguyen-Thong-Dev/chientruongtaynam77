#!/usr/bin/env python3
"""PreToolUse mechanical safety guard for Tay Nam 77 Game Studio.

Enforces:
1. Blender MCP guard: denies bpy.ops.wm.read_factory_settings() (drops addon).
2. Godot timeout guard: denies direct Godot execution bypassing run_godot_guarded.ps1.
3. Destructive git guard: asks confirmation before force-push or hard reset.
4. 0-Emoji Gate: denies forbidden emoji/dingbat glyphs in repo code/data/docs writes.
5. Asset-Only DLC Gate: denies code/script/binary files inside assets/packs/.

Output contract (Antigravity PreToolUse):
- Exit 0 and print strict camelCase JSON on stdout:
  {"decision": "allow"} | {"decision": "deny", "reason": "..."} | {"decision": "ask", "reason": "..."}
"""

import json
import os
import re
import sys


REPO_ROOT = os.path.abspath(
    os.path.join(os.path.dirname(__file__), "..", "..", "..", "..")
)
NORM_REPO = os.path.normcase(os.path.normpath(REPO_ROOT))

# Mirrors tools/ci/static_audit.py EMOJI_RE verbatim.
EMOJI_RE = re.compile(
    r"[\U0001F300-\U0001FAFF\u2600-\u27BF\u2300-\u23FF\u25A0-\u25FF\uFE0F]"
)

EMOJI_CHECK_EXTS = (
    ".gd",
    ".json",
    ".gdshader",
    ".tscn",
    ".tres",
    ".md",
    ".cfg",
    ".yml",
    ".yaml",
)

FORBIDDEN_DLC_EXTS = (
    ".gd",
    ".gdc",
    ".gde",
    ".gdshader",
    ".gdextension",
    ".cs",
    ".dylib",
    ".so",
    ".dll",
    ".exe",
    ".py",
    ".sh",
    ".ps1",
)

# Direct Godot invocation detector (avoids matching plain prose or process inspection).
GODOT_BIN_RE = re.compile(
    r"""(?ix)
    (?:^|[;&|\r\n]\s*|\bcall\s+|&\s*)
    ['"]?
    (?:[A-Za-z]:[\\/][^'"\s;&|]*[\\/])?
    godot(?:_v[^'"\s;&|]*|\d)?(?:\.exe)?
    ['"]?
    (?:\s|$|[;&|])
    """
)
GODOT_SAFE_CMD_RE = re.compile(
    r"(?i)(run_godot_guarded\.ps1|--version|Select-String|Get-Process|Stop-Process|taskkill|git\s+commit|git\s+log|git\s+tag|Test-Path)"
)

DESTRUCTIVE_GIT_RE = re.compile(
    r"(?i)\bgit\b[^\r\n;|&]*\b(push\b[^\r\n;|&]*(--force|-f)\b|reset\s+--hard\b|clean\s+-[a-z]*f)"
)


def _emit(decision: str, reason: str = "") -> int:
    obj = {"decision": decision}
    if reason:
        obj["reason"] = reason
    sys.stdout.write(json.dumps(obj, ensure_ascii=True))
    return 0


def _rel_in_repo(path_str: str):
    if not path_str:
        return None
    try:
        abs_p = os.path.normcase(os.path.normpath(os.path.abspath(path_str)))
    except Exception:
        return None
    if abs_p == NORM_REPO:
        return ""
    prefix = NORM_REPO + os.sep
    if abs_p.startswith(prefix):
        return abs_p[len(prefix) :].replace("\\", "/")
    return None


def _check_blender(tool_name: str, args: dict):
    code = ""
    if tool_name == "execute_blender_code":
        code = str(args.get("code") or "")
    elif tool_name == "call_mcp_tool":
        server = str(args.get("ServerName") or "").lower()
        tname = str(args.get("ToolName") or "")
        inner = args.get("Arguments") or {}
        if server == "blender" and tname == "execute_blender_code" and isinstance(inner, dict):
            code = str(inner.get("code") or "")
    if code and "read_factory_settings" in code:
        return (
            "deny",
            "Blocked by Tay Nam 77 Studio guard: never call bpy.ops.wm.read_factory_settings() "
            "inside Blender MCP (it drops the addon connection). Remove MESH/EMPTY objects instead.",
        )
    return None


def _check_run_command(args: dict):
    cmd = str(args.get("CommandLine") or "")
    if not cmd:
        return None
    if DESTRUCTIVE_GIT_RE.search(cmd):
        return (
            "ask",
            "Tay Nam 77 Studio guard: destructive git command detected (force-push, reset --hard, "
            "or git clean -f). Confirm before executing.",
        )
    if "run_godot_guarded.ps1" not in cmd:
        for seg in re.split(r"[;&|\r\n]+", cmd):
            seg_s = seg.strip()
            if not seg_s:
                continue
            if GODOT_SAFE_CMD_RE.search(seg_s):
                continue
            if GODOT_BIN_RE.search(seg_s):
                return (
                    "deny",
                    "Blocked by Tay Nam 77 Studio guard: invoke Godot via "
                    "C:\\ChienTruongTayNam77_FPS\\tools\\ci\\run_godot_guarded.ps1 with -TimeoutSec "
                    "so hung Godot processes are terminated cleanly.",
                )
            if re.search(r"(?i)Start-Process[^\r\n;|&]*godot", seg_s):
                return (
                    "deny",
                    "Blocked by Tay Nam 77 Studio guard: invoke Godot via "
                    "tools/ci/run_godot_guarded.ps1 with -TimeoutSec instead of raw Start-Process.",
                )
    return None


def _check_file_write(args: dict):
    path_str = str(args.get("Path") or "")
    rel = _rel_in_repo(path_str)
    if rel is None:
        return None
    lower = rel.lower()

    # Asset-Only DLC Gate
    if lower.startswith("assets/packs/"):
        if any(lower.endswith(ext) for ext in FORBIDDEN_DLC_EXTS):
            return (
                "deny",
                f"Blocked by Asset-Only DLC Gate: '{rel}' cannot contain code, shader, script, "
                "or binary files inside assets/packs/. Keep all scripts in the Base IPA.",
            )

    # 0-Emoji Gate on text writes inside the repo
    should_check_emoji = lower.endswith(EMOJI_CHECK_EXTS) or (
        lower.startswith(("tools/ci/", ".agents/", "tools/studio/"))
        and lower.endswith(".py")
    )
    if not should_check_emoji:
        return None

    chunks = []
    if "Content" in args and args["Content"] is not None:
        chunks.append(str(args["Content"]))
    if "Replacement" in args and args["Replacement"] is not None:
        chunks.append(str(args["Replacement"]))
    edits = args.get("Edits")
    if isinstance(edits, list):
        for item in edits:
            if isinstance(item, dict) and item.get("Replacement") is not None:
                chunks.append(str(item["Replacement"]))

    for text in chunks:
        found = EMOJI_RE.findall(text)
        if found:
            codes = ", ".join(sorted({f"U+{ord(c):04X}" for c in found})[:8])
            return (
                "deny",
                f"Blocked by 0-Emoji Gate: forbidden glyph(s) [{codes}] in write to '{rel}'. "
                "Use plain ASCII/Vietnamese text or ui/VectorIconDrawer.gd icons instead.",
            )
    return None


def main() -> int:
    try:
        raw = sys.stdin.read()
        payload = json.loads(raw) if raw.strip() else {}
    except Exception:
        return _emit("allow")

    tc = payload.get("toolCall")
    if not isinstance(tc, dict):
        return _emit("allow")
    tool_name = str(tc.get("name") or "")
    args = tc.get("args")
    if not isinstance(args, dict):
        args = {}

    # Normalize optional cortex prefix if ever present.
    if tool_name.startswith("cortex_step_type_"):
        tool_name = tool_name[len("cortex_step_type_") :]

    verdict = None
    if tool_name in ("call_mcp_tool", "execute_blender_code"):
        verdict = _check_blender(tool_name, args)
    elif tool_name == "run_command":
        verdict = _check_run_command(args)
    elif tool_name in ("write_file", "edit_file"):
        verdict = _check_file_write(args)

    if verdict is not None:
        return _emit(verdict[0], verdict[1])
    return _emit("allow")


if __name__ == "__main__":
    raise SystemExit(main())
