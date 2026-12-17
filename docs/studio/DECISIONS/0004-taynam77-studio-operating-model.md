# ADR-0004: Dedicated `taynam77-studio` Workspace & Plugin Operating Model

- **Status:** Accepted (2026-12-17)
- **Owner:** Founder / Executive Producer

## Context
Previously, specialized subagents (`qa_gameplay_tester`, `qa_code_auditor`, Wave workers) were created per conversation via `define_subagent` and disappeared across fresh chats. Rules lived only as prose, and QA knowledge lived in ephemeral chat artifacts outside Git. Additionally, unrelated game skills (`muakho78-context`, `ssn189-context`) remained loaded globally.

## Decision
1. Make `C:\ChienTruongTayNam77_FPS` the single dedicated game studio workspace for `Chiến Trường Tây Nam 77-79`.
2. Ship the workspace-scoped Antigravity plugin `.agents/plugins/taynam77-studio/` inside Git containing:
   - 6 department agents (`ld-historian`, `art-blender-lead`, `eng-gameplay`, `eng-ai-world`, `eng-ux-av`, `eng-platform-devops`) and 2 strictly read-only QA gatekeepers (`qa-gameplay-tester`, `qa-code-auditor`).
   - 4 SOP skills (`studio-boot`, `sprint-wave`, `release-gate-qa`, `blender-asset-pipeline`).
   - Mechanical lifecycle hooks (`session_start.py`, `pre_tool_guard.py`) blocking Blender `read_factory_settings()`, bare Godot launches, emoji writes, and non-asset files under `assets/packs/`, and prompting before destructive git operations.
3. Maintain hierarchical `AGENTS.md` files (root + key subdirectories) and a Git-tracked SSOT under `docs/studio/` (`STUDIO_CHARTER.md`, `GDD.md`, `ART_BIBLE.md`, `TECH_CONTRACTS.md`, `SPRINT_BOARD.md`, `BUG_LEDGER.md`, `DECISIONS/`).
4. Add `docs/*, .agents/*, AGENTS.md, */AGENTS.md, *.md` to `export_presets.cfg` `exclude_filter` so zero studio governance files enter the exported `.ipa` or `.pck`.
5. Keep unrelated non-game projects (e.g., `kami-context`) untouched; archive unrelated global game skills out of `~/.gemini/config/skills/` and require explicit Founder confirmation before deleting any large source folders on disk.

## Consequences
- Every new chat opened against `C:\ChienTruongTayNam77_FPS` immediately inherits the full 8-agent studio, mechanical guards, and institutional memory.
- MCP server configs remain in `~/.gemini/config/mcp_config.json` rather than moving into the plugin, avoiding tying unrelated MCP lifecycle to plugin toggles.
