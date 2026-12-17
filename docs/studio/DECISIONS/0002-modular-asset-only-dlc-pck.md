# ADR-0002: Two-Tier Budget & Asset-Only Modular `.pck` DLC

- **Status:** Accepted (`v3.5.0`)
- **Owner:** `eng-platform-devops`

## Context
SideStore signing/installation becomes slow or times out if an `.ipa` exceeds ~150-160 MB, yet `v4.0.0+` requires multi-GB satellite DEM maps, 2K PBR textures, and Vietnamese radio voice-overs.

## Decision
1. **Tier 1 (Base `.ipa`):** Strictly `< 150 MB` (target `60-120 MB`, CI hard-guard `< 160 MB`). Contains 100% of `.gd` scripts, UI, core gameplay, 512px base assets, and `ch00_thao_truong` (100% offline playable). `export_presets.cfg` excludes `assets/packs/*`.
2. **Tier 2 (Modular `.pck`):** Hosted on GitHub Releases (`dlc-vX.Y.Z`), `< 1.8 GiB` (`1932735283` bytes) per file, **strictly asset-only** (zero `.gd`, `.gdshader`, `.py`, `.ps1`, `.sh`, or binaries). Exported on the iOS preset so textures are pre-compressed to Apple Metal ASTC.
3. **Runtime Streaming (`core/DLCManager.gd`):** Streams in `64 KiB` chunks directly to `user://dlc/<pack_id>.pck.part` (no full-file RAM buffering -> avoids iOS JetSam kills), handles HTTP 302 redirects and Range Resume (`206`), enforces `256 MiB` free-space margin, verifies `1 MiB`-chunked SHA-256 before atomic rename, and checks `engine_version` (`4.7.2`).

## Consequences
- `user://dlc/` survives 7-day SideStore refreshes and `.ipa` upgrades.
- Both `static_audit.py` and `pre_tool_guard.py` mechanically block non-asset files inside `assets/packs/`.
