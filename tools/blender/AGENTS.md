# `tools/blender/` Rules — Owner: `art-blender-lead`

- **Single Blender MCP Lock:** Only one `art-blender-lead` session may talk to Blender MCP at a time. Call `get_addon_status` first.
- **NEVER call `bpy.ops.wm.read_factory_settings()`** (drops addon connection; blocked by `pre_tool_guard.py`). Delete objects/data-blocks individually.
- **Blender 5.3:** No Pillow (`PIL`) in bundled Python — use `bpy.data.images` + NumPy inside Blender, or system `python` for Pillow. Patch `alphaMode = "MASK"` and `doubleSided = true` in glTF JSON post-export (`mat.blend_method = "CLIP"` was removed in Blender 4.2+).
- Always run PBR tuning scripts against clean source GLBs (`git checkout HEAD` or `_staging/`) to avoid double-JPEG compression.
- Lossless PNG for all alpha & linear non-color maps (`normal`, `roughness`, `metallic`, `orm`, `ao`, `bump`, `occlusion`); ICC-free baseline JPEG (`q=88, subsampling=0`) for opaque sRGB albedos. See `docs/studio/ART_BIBLE.md`.
