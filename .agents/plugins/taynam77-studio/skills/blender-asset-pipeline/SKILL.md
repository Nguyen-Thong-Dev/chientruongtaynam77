---
name: blender-asset-pipeline
description: >-
  Standard operating procedure for creating, importing, PBR-tuning, rigging, optimizing,
  and verifying 3D GLB assets in Blender 5.3 MCP for Godot 4.7.2 iOS Metal.
  Use whenever art-blender-lead creates or upgrades weapons, characters, trees, vehicles, or props.
---

# Blender 5.3 MCP -> Godot 4.7.2 Asset Pipeline SOP

Only **`art-blender-lead`** may operate Blender MCP (single-lock resource — never run two Blender MCP sessions concurrently).

## Step 1: Preflight & Clean Scene
1. Call `blender:get_addon_status` first to confirm active sources (`polyhaven`, `sketchfab`).
2. **NEVER** call `bpy.ops.wm.read_factory_settings()` (drops the MCP addon connection; blocked by `pre_tool_guard.py`).
3. Clear the scene by deleting `bpy.data.objects` (`MESH`, `EMPTY`, `ARMATURE`, etc.) and purging orphan data-blocks individually.

## Step 2: Author / Source Without Double-Compression
- Start in-place PBR edits from clean source GLBs (`git checkout HEAD -- <path>` or `_staging/`), never repeatedly re-encoding JPEGs.
- Installed Blender 5.3 extensions: `mpfb` (MPFB2), `ambientCG`, `mixamo_rig`, `import_mixamo_root_motion`, `bulletproof_retarget`.
- Helper CLI scripts in `tools/pipeline/`: `optimize_glb.ps1`, `fetch_ambientcg.py`, `import_fab_megascans.py`, `mixamo_to_godot_glb.py`.
- Note: Blender 5.3 bundled Python has **no Pillow (`PIL`)**. Use `bpy.data.images` + NumPy inside Blender, and system `python` for Pillow.

## Step 3: Normalize & Enforce Art Bible PBR
1. Real-world metric scale; forward axis normalized to Godot (`+Y` Blender -> `-Z` Godot).
2. Follow `docs/studio/ART_BIBLE.md` for metallic/roughness calibration (matte parkerized steel, oiled walnut, matte tanned skin, olive To Chau fabric — never plastic/mirror values).
3. Foliage alpha: `mat.blend_method = "CLIP"` was removed in Blender 4.2+. Post-export, patch the glTF JSON so leaf/frond/branch materials enforce `alphaMode = "MASK"` and `doubleSided = true` (never `BLEND`), with NumPy alpha-edge dilation to prevent dark halos.
4. Texture encoding via `tools/pipeline/optimize_glb.ps1`:
   - **Lossless PNG** for all alpha textures and linear non-color maps (`normal`, `roughness`, `metallic`, `orm`, `ao`, `bump`, `occlusion` — matched with word-boundary regex so Vietnamese words like `ao`/`phao` are safe).
   - **ICC-free baseline JPEG** (`quality=88, subsampling=0`) for opaque sRGB albedos.

## Step 4: Inspect & Re-Import
1. Verify silhouettes, pivots, and PBR in Blender via `look(mode="camera", shading="rendered")`.
2. Delete stale unused extracted sidecar textures before re-importing.
3. Run Godot `--headless --import --quit` via `tools/ci/run_godot_guarded.ps1` (`0` errors, `0` `invalid UID` warnings).
4. Inspect live Godot Vulkan close-up screenshots (via `read_file`) and confirm total asset delta keeps Base `.ipa < 150 MB` (or route heavy 2K/DEM/chapter assets into `assets/packs/<pack_id>/` as asset-only `.pck`).
