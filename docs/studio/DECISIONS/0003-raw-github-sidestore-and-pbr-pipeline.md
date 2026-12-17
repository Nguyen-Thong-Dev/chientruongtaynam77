# ADR-0003: `raw.githubusercontent.com` Feeds & Lossless PNG Non-Color PBR

- **Status:** Accepted (`v1.1` / `v3.6.0`)
- **Owner:** `art-blender-lead` / `eng-platform-devops`

## Context
1. jsDelivr enforces a 50 MB repository limit and rejects large game repos, breaking SideStore `apps.json` ingestion.
2. Compressing `metallicRoughnessTexture` (ORM) and normal maps with JPEG 4:2:0 caused channel bleed, plastic/toy reflections, and `libjpeg_turbo` warnings when ICC profiles remained.

## Decision
1. Serve `apps.json` and `dlc_manifest.json` directly from `https://raw.githubusercontent.com/Nguyen-Thong-Dev/chientruongtaynam77/main/...` (never jsDelivr).
2. In `tools/pipeline/optimize_glb.ps1`, preserve **lossless PNG** for all alpha textures and linear non-color maps (`normal`, `roughness`, `metallic`, `orm`, `ao`, `bump`, `occlusion` — matched via word-boundary regex `\W+` so Vietnamese words like `ao`/`phao` are unaffected).
3. Encode opaque sRGB albedos as **ICC-free baseline JPEG** (`quality=88, subsampling=0`).
4. Always run in-place PBR scripts from clean source GLBs (`git checkout HEAD` or `_staging/`) to prevent double-JPEG degradation.

## Consequences
- Weapons and foliage retain crisp PBR response while `v3.6.0` Base `.ipa` actually shrank to `117.86 MB` (down from `127.59 MB`) after pruning unused duplicate sidecars and letting Godot encode ASTC cleanly.
