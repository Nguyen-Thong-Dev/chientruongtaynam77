# Art Bible & PBR Pipeline Standards — Tay Nam 77 Game Studio

- **Owner:** `art-blender-lead`
- **Renderer:** Godot `4.7.2` Forward Mobile (`mobile`), iOS Metal, `import_etc2_astc=true`, `msaa_3d=1`, `directional_shadow/size=2048`.

---

## 1. Visual Direction
- **Photorealistic Tactical Gritty (No Cartoon / No Toy Plastic / No Flat Untextured Boxes):** Inspired by grounded military campaigns in 1970s Southeast Asia. Muted, humid, weathered palette: laterite red-brown soil, dark olive To Chau uniforms, faded charcoal Khmer Rouge black cloth with checkered krama, oxidized parkerized gunmetal, oiled dark walnut stocks, sun-bleached sandbags, and mossy Indochina brick.
- **Zero Parachute Flares:** Never place bright floating flares, neon tracer spam, or artificial gamey glows. Night visibility (Ch01 Xa Mat) relies strictly on cool silver-blue moonlight reading enemy silhouettes out to `65m`.

---

## 2. Scale, Axes & Rigging Conventions
- **Units:** `1.0` unit = `1.0` meter (real-world dimensions).
- **Forward Axis:** Normalize Blender `+Y` forward -> Godot **`-Z` forward** before export. Never apply axis swaps twice on re-export.
- **Characters (`soldier_vn_body.glb`, `enemy_kr_body.glb`):** MPFB2 anatomical `Skeleton3D` (`>= 50` bones, standard `53` bones), `14` animation clips (`idle_ready`, `walk_tactical`, `run_combat`, `crouch_idle`, `crouch_walk`, `prone_idle`, `prone_crawl`, `aim_fire`, `reload`, `suppressed_duck`, `hit_flinch`, `downed_idle`, `death_front`, `death_back`). Weapon mounted via `BoneAttachment3D` on `hand_r`; live head hitbox tracks `head`.
- **FP Arms (`fp_arms.glb`):** `53` bones, **16 clips**:
  - `hold_akm`, `hold_rpd`, `hold_b41`, `hold_m79`, `hold_k54`, `idle_hold`
  - `reload_akm`, `reload_rpd`, `reload_b41`, `reload_m79`, `reload_k54`, `reload_rifle`
  - `fire_recoil`, `grenade_throw`, `bandage_wrap`, `sprint_low`
  - Tailored planar rolled olive sleeve cuff (bisected perpendicular to forearm with bevelled cuff ring; NO clunky grey wristwatch).
  - Finger curl uses fixed palm knuckle hinge axis (`hy x hz`, `~240 deg` wrap) to prevent "jazz hands" inversion at 90 deg.
- **RPD Bipod Pivot:** Anchored flush inside gas-block hinge lug at `[0.0, -0.002, -0.495]` (resting `y > -0.15`); rotates `+90 deg` in place (`< 0.05m` translation).

---

## 3. Calibrated PBR Material Ranges (Anti-Toy Rule)

| Material Class | Albedo sRGB Guidance | Metallic | Roughness | Notes |
| :--- | :--- | :---: | :---: | :--- |
| Parkerized gunmetal steel (AKM/RPD/K54/M79/B41) | Charcoal `[32..57]` (never gold/yellow tint!) | `0.38 - 0.65` (`RPD_Gunmetal <= 0.70`) | `0.42 - 0.62` | Matte oiled steel with subtle edge wear |
| Painted olive-drab metal (RPD drum, ammo crate) | Muted olive-drab | `<= 0.35` (`RPD_DrumOlive <= 0.40`) | `0.58 - 0.78` | Never chrome/mirror |
| Oiled walnut / AK wood stock | Deep warm walnut | `0.00` | `0.60 - 0.80` | Never `< 0.35` (avoids wet-mirror B41 bug) |
| Human skin (FP hands, faces) | Matte tanned Southeast Asian tone | `0.00` | `0.72 - 0.80` | Include subtle pore normal map |
| Military cloth (To Chau olive, KR black) | Desaturated weathered fabric | `0.00` | `0.84 - 0.96` | Fabric weave normal/roughness |
| Tree bark & trunks | Weathered grey-brown / olive-sage bamboo | `0.00` | `0.85 - 0.96` | `roughness <= 0.96` |
| Foliage leaves / fronds | Tropical dark-to-mid olive green | `0.00` | `0.55 - 0.78` | **`alphaMode = "MASK"`, `doubleSided = true`** |

---

## 4. Foliage & Tree Rules
- `mat.blend_method = "CLIP"` was removed in Blender 4.2+; always post-patch exported glTF JSON to force `alphaMode = "MASK"` and `doubleSided = true` (NEVER `alphaMode = "BLEND"` — avoids transparency sorting glitches and overdraw).
- Apply NumPy alpha-edge dilation to all cutout leaf/frond textures to eliminate dark fringing at mip levels.
- Material names for foliage cards must include one of: `leaves`, `leaf`, `foliage`, `frond`, `canopy`, `crown`, `branch` so `LevelBuilder._is_alpha_foliage_material()` recognizes them.
- `tree_dipterocarp.glb`: foliage crown `max Y` MUST exceed bark/trunk `max Y` by `> 1.0m` (no trunk poking above canopy, no detached floating limbs).
- Every tree trunk/rock/barbed-wire gets a solid collider (`WORLD_STATIC`); canopy uses `LAYER_FOLIAGE_HIT`.

---

## 5. Texture Encoding & Optimization (`tools/pipeline/optimize_glb.ps1`)
- **Lossless PNG (mandatory):** ALL alpha textures and ALL linear non-color textures (`normal`, `roughness`, `metallic`, `orm`, `ao`, `bump`, `occlusion` — matched via word-boundary regex `\W+` so Vietnamese words like `ao`/`phao` are never misclassified). JPEG 4:2:0 destroys roughness/normal precision and causes glossy plastic bands.
- **ICC-free Baseline JPEG (`quality=88, subsampling=0`):** Opaque sRGB albedos only. Always strip ICC profiles so Godot `libjpeg_turbo` imports with `0` errors.
- **No Double-Compression:** Always start in-place PBR edits from clean original GLBs (`git checkout HEAD` or `_staging/`).
- **Resolution Tiers:**
  - Base `.ipa` assets: `512px` environment/props, `512-1024px` hero FP weapons & arms (total Base `.ipa < 150 MB`, target `60-120 MB`; `v3.7.0` shipped at `118.38 MB`).
  - Optional `pack_hd_textures.pck` (`v3.9.0`, Stage A Core): `1024-2048px` PBR + sharp HDRIs, exported on iOS preset for pre-compressed ASTC VRAM.

---

## 6. Chapter Lighting & Atmosphere Baseline
- `ch00_thao_truong`: Crisp daylight sandbox (maximum PBR readability).
- `ch01_xa_mat_1977` (`ch01_night_monsoon.hdr`): Monsoon night, rain, cool silver-blue moonlight, **0 flares**.
- `ch02_lo_go_1977` (`ch02_jungle_dawn.hdr`): Warm golden dawn mist, dipterocarp forest shafts.
- `ch03_ba_chuc_1978` (`ch03_overcast_morning.hdr`): Overcast grey-smoke morning, wet brick contrast.
- `ch04_ben_soi_1978` (`ch04_crimson_dusk.hdr`): Crimson river dusk, warm rim light over Song Vam Co Dong.
- `ch05_phnom_penh_1979` (`ch05_clear_morning.hdr`): Harsh dry-season morning sun, red dust haze.
