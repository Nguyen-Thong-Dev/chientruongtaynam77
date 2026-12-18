"""
Dedicated v3.10.3 HD Detailed Historical Character Builder (Department 2: art-blender-lead):
  - assets/models/characters/soldier_vn_body.glb (1977-1979 QDNDVN Bo Doi, K74 To Chau)
  - assets/models/characters/enemy_kr_body.glb   (1977-1979 Khmer Rouge, Sun-Faded Charcoal Ao Ba Ba + Krama)

Preserves 100% of frozen AI rig contracts:
  - Exact 53-bone MPFB2 anatomical Skeleton3D (height 1.70m, head, hand_r, hand_l, etc.)
  - Exact 14 clip names (idle_ready, walk_tactical, run_combat, crouch_idle, crouch_walk,
    prone_idle, prone_crawl, aim_fire, reload, suppressed_duck, hit_flinch, downed_idle,
    death_front, death_back) with v3.9.0 analytical 2-bone left-arm IK (HAND_R_ALIGN_QUAT
    compatible, AKM forend error <= 0.06m).

v3.10.3 Visual & Technical Upgrades (closes QA-V39-G02 & flat-color complaint):
  - 3D-driven 1024x1024 procedurally painted historical Body PBR Atlas (Albedo JPEG +
    lossless 512x512 PNG Tangent Normal & Roughness): weathered SEA face with eyebrows,
    nose/cheek/lip/jaw shading, weathered hands, twill-woven K74 olive-khaki uniform
    (#4A583B..#62724D) with stitched chest pockets, placket, buttons, epaulets, sweat/crease AO
    & Tay Ninh laterite dust; neutral sun-faded charcoal-slate KR Ao Ba Ba (#2B2B29..#454340,
    never opaque flat black and zero blue denim cast) with horn buttons, lower patch pockets,
    rolled sleeves & Tay Ninh dust.
  - High-contrast anatomical eyeballs seated precisely in MPFB2 eyelid openings (white sclera +
    dark brown radial iris + limbal ring + black pupil, wet corneal roughness 0.10).
  - Removes floating neck collar torus (QA-V39-G02): mesh-conformed folded open K74 collar lapels
    meeting chest seamlessly on VN; organic multi-fold wrapped & draped checkered Krama scarf
    on KR; planar-bisected smooth wrist/forearm cuffs on both rigs; loose belted tunic hem skirt
    and bloused trouser drape for authentic 1970s field fatigue silhouette.
  - Sculpted 3D historical gear conformed directly to body mesh (zero chest/waist poke-through):
    * VN: Low-seated domed pith helmet (mu coi) with leather chinstrap & true 3D 5-pointed gold
      star on red medallion, curved 3-cell Type-56 khaki-tan canvas AK chest rig with flaps,
      wooden toggles & conformed shoulder harness straps, brown leather belt with brass buckle,
      right-hip olive canteen (bi dong), left-hip canvas pouch, curved balo con coc rucksack,
      and sculpted 3D high-top canvas jungle boots with black rubber toe-caps & lugged soles.
    * KR: Low-seated soft stitched Mao patrol cap, woven crimson-and-cream gingham Krama scarf,
      high-contrast khaki-tan Type-56 canvas chest rig & straps, webbed belt with brass buckle,
      canteen, grenade pouch, and sculpted 3D recycled rubber tire sandals (dep lop).
  - Both GLBs stay comfortably <= 2.2 MB with low material count (6-7) for mobile iOS Metal.
"""

import math
import os
import sys
import tempfile
import bpy
import bmesh
import numpy as np
from mathutils import Vector, Matrix

PROJECT_ROOT = r"C:\ChienTruongTayNam77_FPS"
CHAR_OUT_DIR = os.path.join(PROJECT_ROOT, "assets", "models", "characters")
WEAP_DIR = os.path.join(PROJECT_ROOT, "assets", "models", "weapons")
TEX_TMP_DIR = os.path.join(tempfile.gettempdir(), "cttn77_v3103_hd_chars")

sys.path.insert(0, os.path.join(PROJECT_ROOT, "tools", "blender"))
import build_v3_skeletal_characters as bsc
import build_v39_ai_character_rigs as v39


# ==============================================================================
# PROCEDURAL NOISE & IMAGE I/O HELPERS (NumPy only - no PIL required in Blender)
# ==============================================================================

def _value_noise_2d(h, w, cell, seed):
    rng = np.random.default_rng(seed)
    gh = max(2, h // cell + 2)
    gw = max(2, w // cell + 2)
    grid = rng.uniform(0.0, 1.0, (gh, gw)).astype(np.float32)
    grid[-1, :] = grid[0, :]
    grid[:, -1] = grid[:, 0]
    ys = np.linspace(0.0, gh - 1.0001, h, dtype=np.float32)
    xs = np.linspace(0.0, gw - 1.0001, w, dtype=np.float32)
    yi = ys.astype(np.int32)
    xi = xs.astype(np.int32)
    fy = ys - yi
    fx = xs - xi
    sy = fy * fy * (3.0 - 2.0 * fy)
    sx = fx * fx * (3.0 - 2.0 * fx)
    c00 = grid[yi[:, None], xi[None, :]]
    c10 = grid[yi[:, None], xi[None, :] + 1]
    c01 = grid[yi[:, None] + 1, xi[None, :]]
    c11 = grid[yi[:, None] + 1, xi[None, :] + 1]
    top = c00 * (1.0 - sx[None, :]) + c10 * sx[None, :]
    bot = c01 * (1.0 - sx[None, :]) + c11 * sx[None, :]
    return top * (1.0 - sy[:, None]) + bot * sy[:, None]


def _fbm_2d(h, w, cells=(64, 32, 16, 8), weights=(0.45, 0.28, 0.17, 0.10), seed=101):
    out = np.zeros((h, w), dtype=np.float32)
    wsum = 0.0
    for idx, (c, wt) in enumerate(zip(cells, weights)):
        out += _value_noise_2d(h, w, c, seed + idx * 97) * wt
        wsum += wt
    return out / max(wsum, 1e-6)


def _height_to_normal(height_map, strength=2.2):
    gx = (np.roll(height_map, -1, axis=1) - np.roll(height_map, 1, axis=1)) * 0.5 * strength
    gy = (np.roll(height_map, -1, axis=0) - np.roll(height_map, 1, axis=0)) * 0.5 * strength
    nz = np.ones_like(height_map, dtype=np.float32)
    nx = -gx
    ny = -gy
    inv_l = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    nrm = np.empty((height_map.shape[0], height_map.shape[1], 3), dtype=np.float32)
    nrm[:, :, 0] = nx * inv_l * 0.5 + 0.5
    nrm[:, :, 1] = ny * inv_l * 0.5 + 0.5
    nrm[:, :, 2] = nz * inv_l * 0.5 + 0.5
    return np.clip(nrm, 0.0, 1.0)


def _downsample_2x(arr):
    h, w = arr.shape[0], arr.shape[1]
    if arr.ndim == 3:
        return arr.reshape(h // 2, 2, w // 2, 2, arr.shape[2]).mean(axis=(1, 3)).astype(np.float32)
    return arr.reshape(h // 2, 2, w // 2, 2).mean(axis=(1, 3)).astype(np.float32)


def _save_and_pack_image(name, rgb_or_gray, colorspace="sRGB", fmt="JPEG", quality=88):
    os.makedirs(TEX_TMP_DIR, exist_ok=True)
    if rgb_or_gray.ndim == 2:
        h, w = rgb_or_gray.shape
        rgba = np.ones((h, w, 4), dtype=np.float32)
        rgba[:, :, 0] = rgb_or_gray
        rgba[:, :, 1] = rgb_or_gray
        rgba[:, :, 2] = rgb_or_gray
    else:
        h, w, c = rgb_or_gray.shape
        rgba = np.ones((h, w, 4), dtype=np.float32)
        rgba[:, :, :3] = rgb_or_gray[:, :, :3]
        if c == 4:
            rgba[:, :, 3] = rgb_or_gray[:, :, 3]

    rgba = np.clip(rgba, 0.0, 1.0)
    ext = "jpg" if fmt == "JPEG" else "png"
    fp = os.path.join(TEX_TMP_DIR, f"{name}.{ext}")

    tmp_im = bpy.data.images.new(f"__tmp_{name}", width=w, height=h, alpha=False)
    tmp_im.colorspace_settings.name = colorspace
    tmp_im.pixels.foreach_set(rgba.ravel())
    tmp_im.filepath_raw = fp
    tmp_im.file_format = fmt
    bpy.context.scene.render.image_settings.quality = quality
    tmp_im.save()
    bpy.data.images.remove(tmp_im)

    im = bpy.data.images.load(fp, check_existing=False)
    im.name = name
    im.colorspace_settings.name = colorspace
    im.pack()
    return im


def make_packed_pbr_mat(mat_name, alb_im=None, nrm_im=None, rgh_im=None,
                        base_color=(0.5, 0.5, 0.5), metallic=0.0, rough=0.85,
                        nrm_str=0.80, uv_scale=(1.0, 1.0, 1.0)):
    mat = bpy.data.materials.new(mat_name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (*base_color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = rough
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    need_uv = (alb_im is not None or nrm_im is not None or rgh_im is not None)
    vec_out = None
    if need_uv:
        tc = nt.nodes.new("ShaderNodeTexCoord")
        if uv_scale != (1.0, 1.0, 1.0):
            mp = nt.nodes.new("ShaderNodeMapping")
            mp.inputs["Scale"].default_value = uv_scale
            nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])
            vec_out = mp.outputs["Vector"]
        else:
            vec_out = tc.outputs["UV"]

    if alb_im is not None:
        ta = nt.nodes.new("ShaderNodeTexImage")
        ta.image = alb_im
        nt.links.new(vec_out, ta.inputs["Vector"])
        nt.links.new(ta.outputs["Color"], bsdf.inputs["Base Color"])

    if rgh_im is not None:
        tr = nt.nodes.new("ShaderNodeTexImage")
        tr.image = rgh_im
        nt.links.new(vec_out, tr.inputs["Vector"])
        nt.links.new(tr.outputs["Color"], bsdf.inputs["Roughness"])

    if nrm_im is not None:
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = nrm_im
        nt.links.new(vec_out, tn.inputs["Vector"])
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nm.inputs["Strength"].default_value = nrm_str
        nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def _srgb_hex(hex_str):
    h = hex_str.lstrip("#")
    return np.array([int(h[0:2], 16) / 255.0, int(h[2:4], 16) / 255.0, int(h[4:6], 16) / 255.0], dtype=np.float32)


def _smoothstep(edge0, edge1, x):
    t = np.clip((x - edge0) / np.maximum(edge1 - edge0, 1e-6), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


# ==============================================================================
# 3D-DRIVEN UV RASTERIZER FOR MPFB2 BODY ATLAS
# ==============================================================================

def rasterize_mesh_uv_fields(mesh_obj, rig, res=1024):
    me = mesh_obj.data
    uv_layer = me.uv_layers.active
    assert uv_layer is not None, "Human mesh missing active UVMap!"

    n_v = len(me.vertices)
    v_co = np.empty((n_v, 3), dtype=np.float32)
    v_no = np.empty((n_v, 3), dtype=np.float32)
    me.vertices.foreach_get("co", v_co.ravel())
    me.vertices.foreach_get("normal", v_no.ravel())

    vg_map = {vg.index: vg.name for vg in mesh_obj.vertex_groups}
    hand_bones = {"hand_l", "hand_r"}
    finger_prefixes = ("index_", "middle_", "ring_", "pinky_", "thumb_")
    head_bones = {"head", "neck_01"}
    arm_bones = {"upperarm_l", "lowerarm_l", "upperarm_r", "lowerarm_r"}

    v_hand = np.zeros(n_v, dtype=np.float32)
    v_head = np.zeros(n_v, dtype=np.float32)
    v_arm = np.zeros(n_v, dtype=np.float32)
    for vi, v in enumerate(me.vertices):
        hw = hdw = aw = 0.0
        for g in v.groups:
            bn = vg_map.get(g.group, "")
            if bn in hand_bones or any(bn.startswith(fp) for fp in finger_prefixes):
                hw += g.weight
            elif bn in head_bones:
                hdw += g.weight
            elif bn in arm_bones:
                aw += g.weight
        v_hand[vi] = hw
        v_head[vi] = hdw
        v_arm[vi] = aw

    wl = np.array(rig.data.bones["hand_l"].head_local, dtype=np.float32)
    wr = np.array(rig.data.bones["hand_r"].head_local, dtype=np.float32)
    el = np.array(rig.data.bones["lowerarm_l"].head_local, dtype=np.float32)
    er = np.array(rig.data.bones["lowerarm_r"].head_local, dtype=np.float32)
    dir_l = (el - wl) / max(float(np.linalg.norm(el - wl)), 1e-6)
    dir_r = (er - wr) / max(float(np.linalg.norm(er - wr)), 1e-6)

    v_arm_d = np.where(
        v_co[:, 0] < 0.0,
        np.sum((v_co - wl[None, :]) * dir_l[None, :], axis=1),
        np.sum((v_co - wr[None, :]) * dir_r[None, :], axis=1),
    ).astype(np.float32)

    uv_data = uv_layer.data
    tris_vi, tris_uv = [], []
    for poly in me.polygons:
        l_idx = poly.loop_indices
        v_idx = poly.vertices
        u0 = uv_data[l_idx[0]].uv
        for k in range(1, len(l_idx) - 1):
            u1 = uv_data[l_idx[k]].uv
            u2 = uv_data[l_idx[k + 1]].uv
            tris_vi.append((v_idx[0], v_idx[k], v_idx[k + 1]))
            tris_uv.append(((u0.x, u0.y), (u1.x, u1.y), (u2.x, u2.y)))

    pos = np.zeros((res, res, 3), dtype=np.float32)
    nrm = np.zeros((res, res, 3), dtype=np.float32)
    hand_w = np.zeros((res, res), dtype=np.float32)
    head_w = np.zeros((res, res), dtype=np.float32)
    arm_w = np.zeros((res, res), dtype=np.float32)
    arm_d = np.zeros((res, res), dtype=np.float32)
    valid = np.zeros((res, res), dtype=bool)

    scale = float(res - 1)
    for (i0, i1, i2), ((u0, v0), (u1, v1), (u2, v2)) in zip(tris_vi, tris_uv):
        x0, y0 = u0 * scale, v0 * scale
        x1, y1 = u1 * scale, v1 * scale
        x2, y2 = u2 * scale, v2 * scale
        denom = (y1 - y2) * (x0 - x2) + (x2 - x1) * (y0 - y2)
        if abs(denom) < 1e-7:
            continue
        inv_d = 1.0 / denom
        min_x = max(0, int(math.floor(min(x0, x1, x2))))
        max_x = min(res - 1, int(math.ceil(max(x0, x1, x2))))
        min_y = max(0, int(math.floor(min(y0, y1, y2))))
        max_y = min(res - 1, int(math.ceil(max(y0, y1, y2))))
        if min_x > max_x or min_y > max_y:
            continue
        xs = np.arange(min_x, max_x + 1, dtype=np.float32)[None, :]
        ys = np.arange(min_y, max_y + 1, dtype=np.float32)[:, None]
        w0 = ((y1 - y2) * (xs - x2) + (x2 - x1) * (ys - y2)) * inv_d
        w1 = ((y2 - y0) * (xs - x2) + (x0 - x2) * (ys - y2)) * inv_d
        w2 = 1.0 - w0 - w1
        mask = (w0 >= -0.002) & (w1 >= -0.002) & (w2 >= -0.002)
        if not np.any(mask):
            continue
        mw0, mw1, mw2 = w0[mask], w1[mask], w2[mask]
        pos[min_y:max_y + 1, min_x:max_x + 1][mask] = mw0[:, None] * v_co[i0] + mw1[:, None] * v_co[i1] + mw2[:, None] * v_co[i2]
        nrm[min_y:max_y + 1, min_x:max_x + 1][mask] = mw0[:, None] * v_no[i0] + mw1[:, None] * v_no[i1] + mw2[:, None] * v_no[i2]
        hand_w[min_y:max_y + 1, min_x:max_x + 1][mask] = mw0 * v_hand[i0] + mw1 * v_hand[i1] + mw2 * v_hand[i2]
        head_w[min_y:max_y + 1, min_x:max_x + 1][mask] = mw0 * v_head[i0] + mw1 * v_head[i1] + mw2 * v_head[i2]
        arm_w[min_y:max_y + 1, min_x:max_x + 1][mask] = mw0 * v_arm[i0] + mw1 * v_arm[i1] + mw2 * v_arm[i2]
        arm_d[min_y:max_y + 1, min_x:max_x + 1][mask] = mw0 * v_arm_d[i0] + mw1 * v_arm_d[i1] + mw2 * v_arm_d[i2]
        valid[min_y:max_y + 1, min_x:max_x + 1][mask] = True

    dil_valid = valid.copy()
    fields = [pos, nrm, hand_w, head_w, arm_w, arm_d]
    for _ in range(10):
        inv = ~dil_valid
        if not np.any(inv):
            break
        v_up = np.roll(dil_valid, 1, axis=0)
        v_dn = np.roll(dil_valid, -1, axis=0)
        v_lt = np.roll(dil_valid, 1, axis=1)
        v_rt = np.roll(dil_valid, -1, axis=1)
        cnt = v_up.astype(np.float32) + v_dn.astype(np.float32) + v_lt.astype(np.float32) + v_rt.astype(np.float32)
        fill = inv & (cnt > 0.5)
        if not np.any(fill):
            break
        c_safe = np.where(fill, cnt, 1.0)
        for fld in fields:
            if fld.ndim == 3:
                acc = (
                    np.roll(fld, 1, axis=0) * v_up[:, :, None]
                    + np.roll(fld, -1, axis=0) * v_dn[:, :, None]
                    + np.roll(fld, 1, axis=1) * v_lt[:, :, None]
                    + np.roll(fld, -1, axis=1) * v_rt[:, :, None]
                )
                fld[fill] = acc[fill] / c_safe[fill, None]
            else:
                acc = (
                    np.roll(fld, 1, axis=0) * v_up
                    + np.roll(fld, -1, axis=0) * v_dn
                    + np.roll(fld, 1, axis=1) * v_lt
                    + np.roll(fld, -1, axis=1) * v_rt
                )
                fld[fill] = acc[fill] / c_safe[fill]
        dil_valid |= fill

    nrm /= np.sqrt(np.sum(nrm * nrm, axis=2, keepdims=True) + 1e-8)
    return {
        "pos": pos, "nrm": nrm, "hand_w": hand_w,
        "head_w": head_w, "arm_w": arm_w, "arm_d": arm_d, "valid": valid,
    }


# ==============================================================================
# PROCEDURAL HISTORICAL PBR TEXTURE PAINTERS (BUDGET-CALIBRATED <= 2.2 MB!)
# ==============================================================================

def paint_body_atlas(fields, faction="vn", cuff_dist=0.036):
    pos = fields["pos"]
    nrm3 = fields["nrm"]
    hand_w = fields["hand_w"]
    arm_w = fields["arm_w"]
    arm_d = fields["arm_d"]
    H, W = pos.shape[0], pos.shape[1]

    X, Y, Z = pos[:, :, 0], pos[:, :, 1], pos[:, :, 2]
    absX = np.abs(X)
    Nz = nrm3[:, :, 2]

    seed_base = 7701 if faction == "vn" else 7902
    n_macro = _fbm_2d(H, W, (96, 48, 24), (0.50, 0.30, 0.20), seed=seed_base)
    n_med = _fbm_2d(H, W, (32, 16, 8), (0.45, 0.35, 0.20), seed=seed_base + 31)
    n_fine = _fbm_2d(H, W, (8, 4), (0.60, 0.40), seed=seed_base + 67)

    uu, vv = np.meshgrid(np.linspace(0.0, 1.0, W, dtype=np.float32), np.linspace(0.0, 1.0, H, dtype=np.float32))
    twill_a = np.sin((uu * 380.0 + vv * 380.0) * math.tau) * 0.5 + 0.5
    twill_b = np.sin((uu * 190.0 - vv * 190.0) * math.tau) * 0.5 + 0.5
    twill_h = twill_a * 0.65 + twill_b * 0.35

    if faction == "vn":
        v_neck_cut = 1.430 - 0.072 * np.exp(-((X / 0.044) ** 2)) * _smoothstep(0.02, 0.075, Y)
    else:
        v_neck_cut = 1.425 - 0.030 * np.exp(-((X / 0.028) ** 2)) * _smoothstep(0.03, 0.075, Y)

    is_head_neck = _smoothstep(v_neck_cut - 0.006, v_neck_cut + 0.006, Z)
    is_hand_arm = np.clip(
        _smoothstep(0.45, 0.65, hand_w)
        + _smoothstep(0.35, 0.55, arm_w) * (1.0 - _smoothstep(cuff_dist - 0.004, cuff_dist + 0.004, arm_d)),
        0.0, 1.0,
    )
    skin_mask = np.clip(np.maximum(is_head_neck, is_hand_arm), 0.0, 1.0)

    boot_cut = 0.165 if faction == "vn" else 0.140
    boot_mask = (1.0 - _smoothstep(boot_cut - 0.005, boot_cut + 0.005, Z)) * (1.0 - skin_mask)
    waist_cut = 0.962
    pants_mask = (1.0 - _smoothstep(waist_cut - 0.010, waist_cut + 0.010, Z)) * (1.0 - boot_mask) * (1.0 - skin_mask)
    shirt_mask = np.clip(1.0 - skin_mask - pants_mask - boot_mask, 0.0, 1.0)

    # ------------------------------------------------------------------
    # LAYER A: DETAILED WEATHERED SEA SKIN + ANATOMICAL FACE + HAIR
    # ------------------------------------------------------------------
    if faction == "vn":
        skin_base = _srgb_hex("#A67554")
        skin_shadow = _srgb_hex("#7D5239")
        skin_hi = _srgb_hex("#BE8C68")
        lip_col = _srgb_hex("#8D5848")
        hair_col = _srgb_hex("#1A1816")
    else:
        skin_base = _srgb_hex("#95674A")
        skin_shadow = _srgb_hex("#6D4730")
        skin_hi = _srgb_hex("#AB7A5A")
        lip_col = _srgb_hex("#7C4C3D")
        hair_col = _srgb_hex("#161514")

    skin_rgb = (
        skin_base[None, None, :]
        + (skin_hi - skin_base)[None, None, :] * ((n_macro - 0.5) * 0.42 + np.clip(Nz * 0.24, 0.0, 0.24))[:, :, None]
        + (skin_shadow - skin_base)[None, None, :] * ((0.5 - n_med) * 0.28)[:, :, None]
    )

    is_front_face = _smoothstep(0.06, 0.115, Y) * _smoothstep(1.46, 1.49, Z)
    # 1. Eyebrows
    brow_arch_z = 1.612 + 0.006 * np.sin(np.clip((absX - 0.012) / 0.042, 0.0, 1.0) * math.pi)
    brow_m = (
        np.exp(-(((Z - brow_arch_z) / 0.0048) ** 2))
        * _smoothstep(0.010, 0.016, absX)
        * (1.0 - _smoothstep(0.046, 0.055, absX))
        * is_front_face
    )
    brow_strand = 0.72 + 0.28 * n_fine
    skin_rgb = skin_rgb * (1.0 - brow_m[:, :, None] * 0.80 * brow_strand[:, :, None]) + hair_col[None, None, :] * (brow_m[:, :, None] * 0.80 * brow_strand[:, :, None])

    # 2. Eye socket & upper lash-line framing
    socket_m = np.exp(-(((Z - 1.591) / 0.011) ** 2)) * np.exp(-(((absX - 0.032) / 0.017) ** 2)) * is_front_face
    lash_m = np.exp(-(((Z - 1.596) / 0.0030) ** 2)) * np.exp(-(((absX - 0.032) / 0.012) ** 2)) * is_front_face
    skin_rgb *= (1.0 - socket_m[:, :, None] * 0.20 - lash_m[:, :, None] * 0.42)

    # 3. Nose bridge highlight + nostril shadow
    nose_hi = np.exp(-((X / 0.009) ** 2)) * np.exp(-(((Z - 1.568) / 0.022) ** 2)) * _smoothstep(0.135, 0.155, Y)
    nostril_sh = np.exp(-(((absX - 0.011) / 0.007) ** 2)) * np.exp(-(((Z - 1.545) / 0.006) ** 2)) * is_front_face
    skin_rgb += (skin_hi - skin_base)[None, None, :] * (nose_hi[:, :, None] * 0.40)
    skin_rgb *= (1.0 - nostril_sh[:, :, None] * 0.30)

    # 4. Natural soft lips aligned precisely to MPFB2 mouth slit at z=1.514 (NO floating line above upper lip!)
    lip_m = (
        np.exp(-(((Z - 1.513) / 0.0055) ** 2))
        * (1.0 - _smoothstep(0.016, 0.027, absX))
        * _smoothstep(0.128, 0.146, Y)
    )
    skin_rgb = skin_rgb * (1.0 - lip_m[:, :, None] * 0.48) + lip_col[None, None, :] * (lip_m[:, :, None] * 0.48)

    # 5. Cheekbone sun-warmth, jaw/under-chin AO, subtle weathered stubble & ear shading
    cheek_warm = np.exp(-(((absX - 0.044) / 0.024) ** 2)) * np.exp(-(((Z - 1.555) / 0.018) ** 2)) * is_front_face
    jaw_ao = np.exp(-(((Z - 1.468) / 0.024) ** 2)) * _smoothstep(0.02, 0.11, Y) * (1.0 - _smoothstep(0.055, 0.085, absX))
    stubble = (
        _smoothstep(1.478, 1.498, Z) * (1.0 - _smoothstep(1.522, 1.538, Z))
        * (1.0 - _smoothstep(0.042, 0.060, absX))
        * is_front_face * (0.65 + 0.35 * n_fine)
    )
    ear_ao = _smoothstep(0.068, 0.082, absX) * _smoothstep(1.52, 1.55, Z) * (1.0 - _smoothstep(1.60, 1.63, Z))
    skin_rgb[:, :, 0] += cheek_warm * 0.042
    skin_rgb[:, :, 1] += cheek_warm * 0.010
    skin_rgb *= (1.0 - jaw_ao[:, :, None] * 0.22 - stubble[:, :, None] * 0.11 - ear_ao[:, :, None] * 0.18)

    # 6. Short cropped military black hair
    hair_z_front = 1.634 + 0.012 * np.cos(np.clip(absX / 0.065, 0.0, 1.0) * math.pi)
    hair_front_cut = _smoothstep(hair_z_front - 0.008, hair_z_front + 0.012, Z)
    hair_back_side = (1.0 - _smoothstep(0.018, 0.055, Y)) * _smoothstep(1.518, 1.548, Z)
    hair_sideburn = _smoothstep(0.055, 0.072, absX) * _smoothstep(1.565, 1.595, Z) * (1.0 - _smoothstep(0.055, 0.085, Y))
    hair_m = np.clip(np.maximum(np.maximum(hair_front_cut, hair_back_side), hair_sideburn), 0.0, 1.0) * _smoothstep(1.49, 1.52, Z)
    hair_rgb = hair_col[None, None, :] * (0.86 + 0.32 * n_fine[:, :, None] + 0.16 * n_med[:, :, None])
    skin_rgb = skin_rgb * (1.0 - hair_m[:, :, None]) + hair_rgb * hair_m[:, :, None]

    # 7. Hand & forearm field weathering
    hand_grime = is_hand_arm * (0.06 + 0.07 * n_med) * _smoothstep(-0.08, 0.02, -arm_d)
    palm_light = _smoothstep(0.4, 0.8, hand_w) * _smoothstep(-0.3, 0.3, -Nz) * 0.08
    skin_rgb = skin_rgb * (1.0 - hand_grime[:, :, None]) + np.array([0.08, 0.06, 0.04], dtype=np.float32) * palm_light[:, :, None]

    skin_rgh = np.clip(0.75 + (n_med - 0.5) * 0.05 + hair_m * 0.11, 0.72, 0.88)
    skin_hgt = (n_med - 0.5) * 0.16 + hair_m * (n_fine - 0.5) * 0.38

    # ------------------------------------------------------------------
    # LAYER B: FACTION UNIFORM (TUNIC + TROUSERS + POCKETS/SEAMS/DUST)
    # ------------------------------------------------------------------
    is_front_torso = _smoothstep(0.04, 0.095, Y) * _smoothstep(0.94, 0.96, Z) * (1.0 - _smoothstep(1.40, 1.43, Z))

    if faction == "vn":
        # Rich multi-tone K74 To Chau olive-khaki (#4A583B..#62724D)
        shirt_base = _srgb_hex("#516140")
        shirt_hi = _srgb_hex("#66764E")
        shirt_sh = _srgb_hex("#3A472D")
        pants_base = _srgb_hex("#455337")
        pants_hi = _srgb_hex("#586845")
        pants_sh = _srgb_hex("#333F28")
        dust_col = _srgb_hex("#7C4B32")
        btn_col = _srgb_hex("#2A3321")

        sun_fade = _smoothstep(1.24, 1.40, Z) * _smoothstep(0.1, 0.7, Nz) * 0.65
        sweat_ao = np.exp(-(((Z - 1.19) / 0.12) ** 2)) * np.exp(-((X / 0.12) ** 2)) * 0.35
        fold_wave = np.sin(X * 44.0 + n_macro * 4.2) * 0.5 + 0.5
        waist_fold = np.exp(-(((Z - 0.99) / 0.065) ** 2)) * (fold_wave - 0.5)

        shirt_rgb = (
            shirt_base[None, None, :]
            + (shirt_hi - shirt_base)[None, None, :] * (sun_fade + (n_macro - 0.45) * 0.55 + (twill_h - 0.5) * 0.20)[:, :, None]
            + (shirt_sh - shirt_base)[None, None, :] * (sweat_ao + (0.5 - n_med) * 0.38 + np.maximum(0.0, -waist_fold) * 0.55)[:, :, None]
        )
        shirt_hgt = twill_h * 0.32 + (n_med - 0.5) * 0.25 + waist_fold * 0.48

        # Center front button placket + 5 uniform buttons
        placket = (1.0 - _smoothstep(0.015, 0.019, absX)) * is_front_torso * (1.0 - _smoothstep(1.345, 1.365, Z))
        placket_edge = np.exp(-(((absX - 0.017) / 0.0024) ** 2)) * is_front_torso * (1.0 - _smoothstep(1.345, 1.365, Z))
        shirt_rgb = shirt_rgb * (1.0 - placket_edge[:, :, None] * 0.36) + (shirt_hi - shirt_base)[None, None, :] * (placket[:, :, None] * 0.26)
        shirt_hgt += placket * 0.22 - placket_edge * 0.45
        for bz in (1.02, 1.095, 1.17, 1.245, 1.32):
            bm = np.exp(-(((X / 0.0055) ** 2) + (((Z - bz) / 0.0055) ** 2))) * is_front_torso
            shirt_rgb = shirt_rgb * (1.0 - bm[:, :, None] * 0.85) + btn_col[None, None, :] * (bm[:, :, None] * 0.85)
            shirt_hgt += bm * 0.52

        # Two stitched K74 bellows chest pockets + flaps + buttons
        p_in = (
            _smoothstep(0.044, 0.049, absX) * (1.0 - _smoothstep(0.118, 0.124, absX))
            * _smoothstep(1.152, 1.158, Z) * (1.0 - _smoothstep(1.280, 1.287, Z))
            * is_front_torso
        )
        p_flap_z = 1.242 - 0.012 * np.exp(-(((absX - 0.084) / 0.022) ** 2))
        p_flap_seam = np.exp(-(((Z - p_flap_z) / 0.0030) ** 2)) * _smoothstep(0.045, 0.052, absX) * (1.0 - _smoothstep(0.116, 0.123, absX)) * is_front_torso
        p_pleat = np.exp(-(((absX - 0.084) / 0.0040) ** 2)) * _smoothstep(1.155, 1.162, Z) * (1.0 - _smoothstep(1.236, 1.242, Z)) * is_front_torso
        p_border = (
            (np.exp(-(((absX - 0.047) / 0.0024) ** 2)) + np.exp(-(((absX - 0.120) / 0.0024) ** 2)))
            * _smoothstep(1.152, 1.158, Z) * (1.0 - _smoothstep(1.282, 1.288, Z))
            + np.exp(-(((Z - 1.155) / 0.0024) ** 2)) * _smoothstep(0.045, 0.050, absX) * (1.0 - _smoothstep(0.118, 0.124, absX))
        ) * is_front_torso
        p_btn = np.exp(-((((absX - 0.084) / 0.0052) ** 2) + (((Z - 1.245) / 0.0052) ** 2))) * is_front_torso
        shirt_rgb *= (1.0 - np.clip(p_border + p_flap_seam * 1.15 + p_pleat * 0.65, 0.0, 1.0)[:, :, None] * 0.34)
        shirt_rgb += (shirt_hi - shirt_base)[None, None, :] * (p_in[:, :, None] * 0.22)
        shirt_rgb = shirt_rgb * (1.0 - p_btn[:, :, None] * 0.85) + btn_col[None, None, :] * (p_btn[:, :, None] * 0.85)
        shirt_hgt += p_in * 0.24 - p_border * 0.40 - p_flap_seam * 0.52 - p_pleat * 0.28 + p_btn * 0.48

        # Shoulder epaulets
        epaulet = (
            _smoothstep(0.072, 0.082, absX) * (1.0 - _smoothstep(0.168, 0.178, absX))
            * _smoothstep(0.35, 0.65, Nz) * (1.0 - _smoothstep(0.022, 0.032, np.abs(Y - 0.005)))
            * _smoothstep(1.34, 1.37, Z)
        )
        shirt_rgb += (shirt_hi - shirt_base)[None, None, :] * (epaulet[:, :, None] * 0.36)
        shirt_hgt += epaulet * 0.30

        # Trousers with side seams, knee creases, thigh cargo pocket outlines & Tay Ninh laterite dust
        knee_crease = np.exp(-(((Z - 0.50) / 0.055) ** 2)) * np.sin(Z * 90.0 + n_macro * 3.0)
        leg_seam = np.exp(-(((Y - 0.015) / 0.006) ** 2)) * _smoothstep(0.12, 0.16, absX) * (1.0 - _smoothstep(0.88, 0.94, Z))
        pants_rgb = (
            pants_base[None, None, :]
            + (pants_hi - pants_base)[None, None, :] * ((n_macro - 0.45) * 0.52 + (twill_h - 0.5) * 0.20 + np.maximum(0.0, knee_crease) * 0.25)[:, :, None]
            + (pants_sh - pants_base)[None, None, :] * ((0.5 - n_med) * 0.38 + np.maximum(0.0, -knee_crease) * 0.40)[:, :, None]
        )
        pants_rgb *= (1.0 - leg_seam[:, :, None] * 0.30)
        pants_hgt = twill_h * 0.34 + (n_med - 0.5) * 0.28 + knee_crease * 0.42 - leg_seam * 0.38

        knee_dust = np.exp(-(((Z - 0.505) / 0.072) ** 2)) * _smoothstep(0.01, 0.06, Y) * np.clip(n_macro * 1.25 - 0.30, 0.0, 1.0) * 0.54
        shin_dust = (1.0 - _smoothstep(0.17, 0.42, Z)) * np.clip(0.32 + n_macro * 0.85, 0.0, 1.0) * 0.52
        dust_m = np.clip(np.maximum(knee_dust, shin_dust), 0.0, 0.68)
        pants_rgb = pants_rgb * (1.0 - dust_m[:, :, None]) + dust_col[None, None, :] * dust_m[:, :, None]

        # Under-boot olive-dark sock/canvas base (real 3D boots enclose the feet cleanly!)
        boot_rgb = _srgb_hex("#39432F")[None, None, :] * (0.85 + 0.22 * n_med[:, :, None])
        boot_rgh = np.full((H, W), 0.88, dtype=np.float32)
        boot_hgt = twill_h * 0.30

        shirt_rgh = np.clip(0.89 + (n_med - 0.5) * 0.05 - sweat_ao * 0.04, 0.85, 0.94)
        pants_rgh = np.clip(0.90 + (n_med - 0.5) * 0.05 + dust_m * 0.04, 0.86, 0.95)

    else:
        # KR KHMER DO: Neutral Warm Sun-Faded Charcoal-Black Cotton Ao Ba Ba (#2B2B29..#454340 - ZERO blue cast!)
        shirt_base = _srgb_hex("#2D2C2A")
        shirt_hi = _srgb_hex("#464440")
        shirt_sh = _srgb_hex("#1D1C1B")
        pants_base = _srgb_hex("#282725")
        pants_hi = _srgb_hex("#403E3B")
        pants_sh = _srgb_hex("#1A1918")
        dust_col = _srgb_hex("#7B4E35")
        horn_btn = _srgb_hex("#766B5B")

        sun_fade = _smoothstep(1.22, 1.40, Z) * _smoothstep(0.05, 0.65, Nz) * 0.72
        fold_wave = np.sin(X * 42.0 + n_macro * 4.8) * 0.5 + 0.5
        chest_drape = np.exp(-(((Z - 1.06) / 0.12) ** 2)) * (fold_wave - 0.5)
        coarse_weave = twill_h * 0.75 + n_fine * 0.25

        shirt_rgb = (
            shirt_base[None, None, :]
            + (shirt_hi - shirt_base)[None, None, :] * (sun_fade + (n_macro - 0.40) * 0.62 + (coarse_weave - 0.45) * 0.30 + np.maximum(0.0, chest_drape) * 0.46)[:, :, None]
            + (shirt_sh - shirt_base)[None, None, :] * ((0.5 - n_med) * 0.36 + np.maximum(0.0, -chest_drape) * 0.48)[:, :, None]
        )
        shirt_hgt = coarse_weave * 0.42 + (n_med - 0.5) * 0.28 + chest_drape * 0.50

        placket_seam = np.exp(-(((absX - 0.015) / 0.0026) ** 2)) * is_front_torso * (1.0 - _smoothstep(1.37, 1.39, Z))
        shirt_rgb = shirt_rgb * (1.0 - placket_seam[:, :, None] * 0.30) + (shirt_hi - shirt_base)[None, None, :] * (placket_seam[:, :, None] * 0.15)
        shirt_hgt -= placket_seam * 0.40
        for bz in (1.01, 1.085, 1.16, 1.235, 1.31):
            bm = np.exp(-(((X / 0.0056) ** 2) + (((Z - bz) / 0.0056) ** 2))) * is_front_torso
            shirt_rgb = shirt_rgb * (1.0 - bm[:, :, None] * 0.88) + horn_btn[None, None, :] * (bm[:, :, None] * 0.88)
            shirt_hgt += bm * 0.48

        lp_in = (
            _smoothstep(0.050, 0.055, absX) * (1.0 - _smoothstep(0.122, 0.128, absX))
            * _smoothstep(0.968, 0.974, Z) * (1.0 - _smoothstep(1.076, 1.082, Z))
            * is_front_torso
        )
        lp_hem = np.exp(-(((Z - 1.078) / 0.0032) ** 2)) * _smoothstep(0.050, 0.055, absX) * (1.0 - _smoothstep(0.122, 0.128, absX)) * is_front_torso
        lp_edge = (
            (np.exp(-(((absX - 0.052) / 0.0025) ** 2)) + np.exp(-(((absX - 0.125) / 0.0025) ** 2)))
            * _smoothstep(0.968, 0.974, Z) * (1.0 - _smoothstep(1.078, 1.084, Z))
        ) * is_front_torso
        shirt_rgb += (shirt_hi - shirt_base)[None, None, :] * (lp_in[:, :, None] * 0.25 + lp_hem[:, :, None] * 0.35)
        shirt_rgb *= (1.0 - lp_edge[:, :, None] * 0.30)
        shirt_hgt += lp_in * 0.22 + lp_hem * 0.32 - lp_edge * 0.40

        torso_dust = (1.0 - _smoothstep(0.96, 1.15, Z)) * np.clip(n_macro - 0.35, 0.0, 1.0) * 0.24
        shirt_rgb = shirt_rgb * (1.0 - torso_dust[:, :, None]) + dust_col[None, None, :] * torso_dust[:, :, None]

        knee_wear = np.exp(-(((Z - 0.50) / 0.068) ** 2)) * _smoothstep(0.00, 0.06, Y)
        knee_crease = np.exp(-(((Z - 0.50) / 0.055) ** 2)) * np.sin(Z * 88.0 + n_macro * 3.2)
        leg_seam = np.exp(-(((Y - 0.015) / 0.006) ** 2)) * _smoothstep(0.12, 0.16, absX) * (1.0 - _smoothstep(0.88, 0.94, Z))
        pants_rgb = (
            pants_base[None, None, :]
            + (pants_hi - pants_base)[None, None, :] * ((n_macro - 0.38) * 0.55 + (coarse_weave - 0.45) * 0.28 + knee_wear * 0.58 + np.maximum(0.0, knee_crease) * 0.32)[:, :, None]
            + (pants_sh - pants_base)[None, None, :] * ((0.5 - n_med) * 0.35 + np.maximum(0.0, -knee_crease) * 0.40)[:, :, None]
        )
        pants_rgb *= (1.0 - leg_seam[:, :, None] * 0.26)
        pants_hgt = coarse_weave * 0.40 + (n_med - 0.5) * 0.28 + knee_crease * 0.44 - leg_seam * 0.38

        knee_dust = knee_wear * np.clip(n_macro * 1.25 - 0.28, 0.0, 1.0) * 0.52
        shin_dust = (1.0 - _smoothstep(0.14, 0.38, Z)) * np.clip(0.30 + n_macro * 0.85, 0.0, 1.0) * 0.50
        dust_m = np.clip(np.maximum(knee_dust, shin_dust), 0.0, 0.65)
        pants_rgb = pants_rgb * (1.0 - dust_m[:, :, None]) + dust_col[None, None, :] * dust_m[:, :, None]

        # Dusty weathered ankles/feet wearing sculpted 3D tire sandals (dep lop)
        tire_col = _srgb_hex("#242423") * (0.85 + 0.28 * n_fine[:, :, None])
        ankle_skin = skin_base[None, None, :] * (0.84 + 0.20 * n_med[:, :, None])
        ankle_skin = ankle_skin * 0.64 + dust_col[None, None, :] * 0.36
        is_sole = 1.0 - _smoothstep(0.025, 0.034, Z)
        strap_a = np.exp(-(((Y - 0.115 - (Z - 0.045) * 0.8) / 0.011) ** 2)) * _smoothstep(0.024, 0.032, Z) * (1.0 - _smoothstep(0.080, 0.092, Z))
        strap_b = np.exp(-(((Y - 0.055 + (Z - 0.045) * 0.7) / 0.011) ** 2)) * _smoothstep(0.024, 0.032, Z) * (1.0 - _smoothstep(0.088, 0.100, Z))
        strap_heel = np.exp(-(((Z - 0.064) / 0.009) ** 2)) * (1.0 - _smoothstep(0.02, 0.05, Y))
        tire_m = np.clip(np.maximum(is_sole, np.maximum(strap_a, np.maximum(strap_b, strap_heel))), 0.0, 1.0)
        boot_rgb = ankle_skin * (1.0 - tire_m[:, :, None]) + tire_col * tire_m[:, :, None]
        boot_mud = (1.0 - _smoothstep(0.018, 0.085, Z)) * np.clip(0.30 + n_macro * 0.85, 0.0, 1.0) * 0.42
        boot_rgb = boot_rgb * (1.0 - boot_mud[:, :, None]) + dust_col[None, None, :] * boot_mud[:, :, None]
        boot_rgh = np.clip(0.78 + tire_m * 0.08 + boot_mud * 0.08, 0.76, 0.94)
        boot_hgt = tire_m * 0.60

        shirt_rgh = np.clip(0.89 + (n_med - 0.5) * 0.05, 0.85, 0.94)
        pants_rgh = np.clip(0.90 + (n_med - 0.5) * 0.05 + dust_m * 0.04, 0.86, 0.95)

    w_sum = np.maximum(skin_mask + shirt_mask + pants_mask + boot_mask, 1e-6)
    alb = (
        skin_rgb * skin_mask[:, :, None]
        + shirt_rgb * shirt_mask[:, :, None]
        + pants_rgb * pants_mask[:, :, None]
        + boot_rgb * boot_mask[:, :, None]
    ) / w_sum[:, :, None]
    rgh = (
        skin_rgh * skin_mask
        + shirt_rgh * shirt_mask
        + pants_rgh * pants_mask
        + boot_rgh * boot_mask
    ) / w_sum
    hgt = (
        skin_hgt * skin_mask
        + shirt_hgt * shirt_mask
        + pants_hgt * pants_mask
        + boot_hgt * boot_mask
    ) / w_sum

    alb = np.clip(alb, 0.0, 1.0)
    hgt_512 = _downsample_2x(hgt)
    nrm_512 = _height_to_normal(hgt_512, strength=2.25)
    rgh_512 = np.clip(_downsample_2x(rgh), 0.72, 0.96)

    tag = "vn" if faction == "vn" else "kr"
    im_alb = _save_and_pack_image(f"{tag}_body_albedo", alb, colorspace="sRGB", fmt="JPEG", quality=88)
    im_nrm = _save_and_pack_image(f"{tag}_body_normal", nrm_512, colorspace="Non-Color", fmt="PNG")
    im_rgh = _save_and_pack_image(f"{tag}_body_roughness", rgh_512, colorspace="Non-Color", fmt="PNG")
    return im_alb, im_nrm, im_rgh


def generate_eye_material(tag):
    sz = 256
    yy, xx = np.meshgrid(np.linspace(-1.0, 1.0, sz, dtype=np.float32), np.linspace(-1.0, 1.0, sz, dtype=np.float32))
    r = np.sqrt(xx * xx + yy * yy)
    ang = np.arctan2(yy, xx)
    noise = _fbm_2d(sz, sz, (32, 16, 8), (0.5, 0.3, 0.2), seed=3103)

    sclera = _srgb_hex("#EDE8DF")[None, None, :] * (1.0 - 0.14 * np.clip((r - 0.45) / 0.55, 0.0, 1.0)[:, :, None])
    sclera[:, :, 0] += 0.04 * np.clip((r - 0.65) / 0.35, 0.0, 1.0)
    radial = np.sin(ang * 38.0 + noise * 3.0) * 0.5 + 0.5
    iris_inner = _srgb_hex("#5A361E")
    iris_outer = _srgb_hex("#2C190E")
    iris_col = iris_inner[None, None, :] * (0.45 + 0.55 * radial[:, :, None]) + iris_outer[None, None, :] * (0.55 - 0.35 * radial[:, :, None])
    limbal = _smoothstep(0.32, 0.37, r) * (1.0 - _smoothstep(0.40, 0.44, r))
    iris_col = iris_col * (1.0 - limbal[:, :, None] * 0.55)
    pupil = 1.0 - _smoothstep(0.145, 0.175, r)
    iris_m = 1.0 - _smoothstep(0.39, 0.43, r)
    rgb = sclera * (1.0 - iris_m[:, :, None]) + iris_col * iris_m[:, :, None]
    rgb = rgb * (1.0 - pupil[:, :, None]) + np.array([0.02, 0.018, 0.018], dtype=np.float32)[None, None, :] * pupil[:, :, None]

    im_eye = _save_and_pack_image(f"{tag}_eye_albedo", np.clip(rgb, 0.0, 1.0), colorspace="sRGB", fmt="JPEG", quality=92)
    return make_packed_pbr_mat(f"{tag.upper()}_Eye_Anatomical", alb_im=im_eye, metallic=0.0, rough=0.10)


def generate_canvas_rig_material(tag, tint_hex="#94825F", dark_hex="#685A3F", seed=4101):
    """512px Albedo JPEG + 256px tileable lossless PNG weave Normal & Roughness (keeps GLB <= 1.9 MB!)."""
    sz = 512
    n_mac = _fbm_2d(sz, sz, (64, 32, 16), (0.5, 0.3, 0.2), seed=seed)
    n_fin = _fbm_2d(sz, sz, (16, 8), (0.6, 0.4), seed=seed + 19)
    uu, vv = np.meshgrid(np.linspace(0.0, 1.0, sz, dtype=np.float32), np.linspace(0.0, 1.0, sz, dtype=np.float32))
    weave = (np.sin(uu * 64.0 * math.tau) * np.sin(vv * 64.0 * math.tau)) * 0.5 + 0.5
    stitch_h = np.exp(-(((np.abs((vv * 4.0) % 1.0 - 0.12)) / 0.024) ** 2)) * (np.sin(uu * 48.0 * math.tau) > -0.1)

    base = _srgb_hex(tint_hex)
    dark = _srgb_hex(dark_hex)
    hi = np.clip(base * 1.18, 0.0, 1.0)
    rgb = (
        base[None, None, :]
        + (hi - base)[None, None, :] * ((n_mac - 0.45) * 0.55 + (weave - 0.5) * 0.22)[:, :, None]
        + (dark - base)[None, None, :] * ((0.5 - n_fin) * 0.26 + stitch_h * 0.32)[:, :, None]
    )
    hgt_256 = _downsample_2x(weave * 0.50 + (n_mac - 0.5) * 0.24 - stitch_h * 0.48)
    nrm_256 = _height_to_normal(hgt_256, strength=2.3)
    rgh_256 = np.clip(_downsample_2x(0.89 + (n_fin - 0.5) * 0.06 + (0.5 - weave) * 0.03), 0.85, 0.95)

    im_a = _save_and_pack_image(f"{tag}_canvas_albedo", np.clip(rgb, 0.0, 1.0), "sRGB", "JPEG", 88)
    im_n = _save_and_pack_image(f"{tag}_canvas_normal", nrm_256, "Non-Color", "PNG")
    im_r = _save_and_pack_image(f"{tag}_canvas_roughness", rgh_256, "Non-Color", "PNG")
    return make_packed_pbr_mat(f"{tag.upper()}_Canvas_Gear", im_a, im_n, im_r, metallic=0.0, rough=0.90, nrm_str=0.80)


def generate_krama_plaid_material():
    """512px woven crimson & cream Krama Albedo JPEG + 256px tileable lossless PNG Normal & Roughness."""
    sz = 512
    n_mac = _fbm_2d(sz, sz, (64, 32, 16), (0.5, 0.3, 0.2), seed=7979)
    n_fin = _fbm_2d(sz, sz, (16, 8), (0.6, 0.4), seed=7983)
    uu, vv = np.meshgrid(np.linspace(0.0, 1.0, sz, dtype=np.float32), np.linspace(0.0, 1.0, sz, dtype=np.float32))

    warp_red = ((np.floor(uu * 16.0).astype(np.int32)) % 2 == 0).astype(np.float32)
    weft_red = ((np.floor(vv * 16.0).astype(np.int32)) % 2 == 0).astype(np.float32)
    thread_chk = (((np.floor(uu * 128.0).astype(np.int32) + np.floor(vv * 128.0).astype(np.int32)) % 2) == 0).astype(np.float32)

    red = _srgb_hex("#A82626")
    deep_red = _srgb_hex("#7F1B1B")
    cream = _srgb_hex("#E8E0CE")
    dust = _srgb_hex("#9E8A6E")

    both_red = warp_red * weft_red
    both_cream = (1.0 - warp_red) * (1.0 - weft_red)
    mixed = 1.0 - both_red - both_cream
    mixed_col = red[None, None, :] * (0.42 + 0.28 * thread_chk[:, :, None]) + cream[None, None, :] * (0.58 - 0.28 * thread_chk[:, :, None])
    rgb = deep_red[None, None, :] * both_red[:, :, None] + cream[None, None, :] * both_cream[:, :, None] + mixed_col * mixed[:, :, None]
    wear = np.clip((n_mac - 0.35) * 0.30, 0.0, 0.22)
    rgb = rgb * (1.0 - wear[:, :, None]) + dust[None, None, :] * wear[:, :, None]
    rgb *= (0.93 + 0.14 * n_fin[:, :, None])

    weave = (np.sin(uu * 64.0 * math.tau) * np.sin(vv * 64.0 * math.tau)) * 0.5 + 0.5
    hgt_256 = _downsample_2x(weave * 0.48 + (n_mac - 0.5) * 0.22)
    nrm_256 = _height_to_normal(hgt_256, strength=2.2)
    rgh_256 = np.clip(_downsample_2x(0.88 + (n_fin - 0.5) * 0.05), 0.84, 0.94)

    im_a = _save_and_pack_image("kr_krama_plaid_albedo", np.clip(rgb, 0.0, 1.0), "sRGB", "JPEG", 90)
    im_n = _save_and_pack_image("kr_krama_plaid_normal", nrm_256, "Non-Color", "PNG")
    im_r = _save_and_pack_image("kr_krama_plaid_roughness", rgh_256, "Non-Color", "PNG")
    return make_packed_pbr_mat("KR_Krama_Plaid", im_a, im_n, im_r, metallic=0.0, rough=0.89, nrm_str=0.78)


def generate_gear_quad_atlas(faction="vn"):
    """
    512x512 Albedo JPEG + 256x256 lossless PNG Normal/Roughness 2x2 Quadrant Atlas:
      - Q0 (0..0.5, 0..0.5): Weathered dark brown military leather belt / chinstrap / rubber boot sole
      - Q1 (0.5..1, 0..0.5): VN=Woven Pith Helmet olive-khaki canvas / KR=Mao cap faded olive-charcoal cloth
      - Q2 (0..0.5, 0.5..1): Olive Balo Con Coc + Aluminum Canteen + VN Jungle Boot Canvas
      - Q3 (0.5..1, 0.5..1): VN=Exact K74 Olive Collar/Tunic-Hem/Cuff Twill | KR=Warm Charcoal Ao Ba Ba Hem/Cuff Twill
    """
    sz = 512
    half = sz // 2
    alb = np.zeros((sz, sz, 3), dtype=np.float32)
    rgh = np.full((sz, sz), 0.86, dtype=np.float32)
    hgt = np.zeros((sz, sz), dtype=np.float32)

    n1 = _fbm_2d(half, half, (32, 16, 8), (0.5, 0.3, 0.2), seed=5101 if faction == "vn" else 5202)
    n2 = _fbm_2d(half, half, (16, 8), (0.6, 0.4), seed=5151 if faction == "vn" else 5252)
    uu, vv = np.meshgrid(np.linspace(0.0, 1.0, half, dtype=np.float32), np.linspace(0.0, 1.0, half, dtype=np.float32))
    weave = (np.sin(uu * 48.0 * math.tau) * np.sin(vv * 48.0 * math.tau)) * 0.5 + 0.5

    # Q0: Weathered military leather (upper 65%) + vulcanized matte black-charcoal rubber boot sole/toecap (lower 35% of Q0? Keep whole Q0 leather, use dark sole on Q0 bottom edge!)
    l_base = _srgb_hex("#442C1C") if faction == "vn" else _srgb_hex("#3D2E20")
    l_wear = _srgb_hex("#60432D")
    alb[0:half, 0:half] = l_base[None, None, :] + (l_wear - l_base)[None, None, :] * (n1 * 0.55 + n2 * 0.25)[:, :, None]
    rgh[0:half, 0:half] = np.clip(0.64 + (n2 - 0.5) * 0.12, 0.56, 0.74)
    hgt[0:half, 0:half] = n2 * 0.30

    # Q1: Headgear fabric
    if faction == "vn":
        h_base = _srgb_hex("#5B6C43")
        h_hi = _srgb_hex("#708156")
        alb[0:half, half:sz] = h_base[None, None, :] + (h_hi - h_base)[None, None, :] * ((n1 - 0.45) * 0.52 + (weave - 0.5) * 0.22)[:, :, None]
        rgh[0:half, half:sz] = np.clip(0.84 + (n2 - 0.5) * 0.06, 0.80, 0.90)
        hgt[0:half, half:sz] = weave * 0.45 + n2 * 0.18
    else:
        h_base = _srgb_hex("#3C423A")
        h_hi = _srgb_hex("#525A4F")
        seam = np.exp(-(((np.abs(uu - 0.5)) / 0.018) ** 2)) + np.exp(-(((np.abs(vv - 0.25)) / 0.018) ** 2))
        alb[0:half, half:sz] = (h_base[None, None, :] + (h_hi - h_base)[None, None, :] * ((n1 - 0.42) * 0.55 + (weave - 0.5) * 0.24)[:, :, None]) * (1.0 - np.clip(seam, 0.0, 1.0)[:, :, None] * 0.26)
        rgh[0:half, half:sz] = np.clip(0.89 + (n2 - 0.5) * 0.05, 0.85, 0.94)
        hgt[0:half, half:sz] = weave * 0.42 - np.clip(seam, 0.0, 1.0) * 0.45

    # Q2: Olive pack / painted aluminum canteen / jungle boot upper canvas
    p_base = _srgb_hex("#475538") if faction == "vn" else _srgb_hex("#4C573E")
    p_hi = _srgb_hex("#5E6D4B")
    alb[half:sz, 0:half] = p_base[None, None, :] + (p_hi - p_base)[None, None, :] * ((n1 - 0.45) * 0.52 + (weave - 0.5) * 0.22)[:, :, None]
    rgh[half:sz, 0:half] = np.clip(0.85 + (n2 - 0.5) * 0.08, 0.74, 0.92)
    hgt[half:sz, 0:half] = weave * 0.38 + n2 * 0.22

    # Q3: Exact matching uniform cloth (VN K74 olive collar/hem/cuff | KR warm sun-faded charcoal hem/cuff!)
    if faction == "vn":
        c_base = _srgb_hex("#536342")
        c_hi = _srgb_hex("#677750")
    else:
        c_base = _srgb_hex("#2E2D2B")
        c_hi = _srgb_hex("#45433F")
    alb[half:sz, half:sz] = c_base[None, None, :] + (c_hi - c_base)[None, None, :] * ((n1 - 0.45) * 0.48 + (weave - 0.5) * 0.24)[:, :, None]
    rgh[half:sz, half:sz] = np.clip(0.90 + (n2 - 0.5) * 0.05, 0.86, 0.94)
    hgt[half:sz, half:sz] = weave * 0.40 + n2 * 0.16

    hgt_256 = _downsample_2x(hgt)
    nrm_256 = _height_to_normal(hgt_256, strength=2.1)
    rgh_256 = np.clip(_downsample_2x(rgh), 0.56, 0.95)
    tag = "vn" if faction == "vn" else "kr"
    im_a = _save_and_pack_image(f"{tag}_gear_atlas_albedo", np.clip(alb, 0.0, 1.0), "sRGB", "JPEG", 88)
    im_n = _save_and_pack_image(f"{tag}_gear_atlas_normal", nrm_256, "Non-Color", "PNG")
    im_r = _save_and_pack_image(f"{tag}_gear_atlas_roughness", rgh_256, "Non-Color", "PNG")
    return make_packed_pbr_mat(f"{tag.upper()}_Gear_Atlas", im_a, im_n, im_r, metallic=0.0, rough=0.82, nrm_str=0.76)


# ==============================================================================
# SURFACE CONFORMING & METRIC UV HELPERS (ZERO POKE-THROUGH!)
# ==============================================================================

def _snap_point_to_human(human, pt, clearance=0.010, fallback_dir=None):
    """Project 3D point onto exact human surface and push cleanly outward along normal by clearance!"""
    hit, loc, no, _ = human.closest_point_on_mesh(Vector(pt))
    if hit:
        d_vec = Vector(pt) - loc
        if d_vec.dot(no) < clearance:
            return loc + no.normalized() * clearance
        return Vector(pt)
    if fallback_dir is not None:
        return Vector(pt) + Vector(fallback_dir).normalized() * clearance
    return Vector(pt)


def _apply_metric_box_uv(obj, scale=3.2):
    """Consistent world-space triplanar metric UVs so pouches, flaps, straps & apron match weave scale identically!"""
    me = obj.data
    uv_l = me.uv_layers.active or (me.uv_layers[0] if len(me.uv_layers) > 0 else me.uv_layers.new(name="UVMap"))
    me.uv_layers.active = uv_l
    for poly in me.polygons:
        nx, ny, nz = abs(poly.normal.x), abs(poly.normal.y), abs(poly.normal.z)
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            if nz >= nx and nz >= ny:
                u, v = co.x * scale, co.y * scale
            elif ny >= nx:
                u, v = co.x * scale, co.z * scale
            else:
                u, v = co.y * scale, co.z * scale
            uv_l.data[li].uv = (u, v)


def _remap_uv_to_quadrant(obj, quad_idx):
    me = obj.data
    uv_l = me.uv_layers.active or (me.uv_layers[0] if len(me.uv_layers) > 0 else None)
    if uv_l is None:
        _apply_metric_box_uv(obj, scale=2.5)
        uv_l = me.uv_layers.active or me.uv_layers[0]
    me.uv_layers.active = uv_l
    u0 = 0.02 if (quad_idx in (0, 2)) else 0.52
    v0 = 0.02 if (quad_idx in (0, 1)) else 0.52
    us = [d.uv.x for d in uv_l.data]
    vs = [d.uv.y for d in uv_l.data]
    mn_u, mx_u = min(us), max(us)
    mn_v, mx_v = min(vs), max(vs)
    du = max(mx_u - mn_u, 1e-5)
    dv = max(mx_v - mn_v, 1e-5)
    for d in uv_l.data:
        d.uv.x = u0 + ((d.uv.x - mn_u) / du) * 0.46
        d.uv.y = v0 + ((d.uv.y - mn_v) / dv) * 0.46


def _add_weighted_mesh(rig, name, obj, bone_name, mat, quad_idx=None, metric_uv_scale=None):
    if mat is not None:
        obj.data.materials.clear()
        obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.use_smooth = True
    if metric_uv_scale is not None:
        _apply_metric_box_uv(obj, scale=metric_uv_scale)
    elif quad_idx is not None:
        _apply_metric_box_uv(obj, scale=2.5)
        _remap_uv_to_quadrant(obj, quad_idx)
    elif not obj.data.uv_layers:
        _apply_metric_box_uv(obj, scale=3.0)

    obj.name = name
    if isinstance(bone_name, str):
        vg = obj.vertex_groups.new(name=bone_name)
        vg.add(list(range(len(obj.data.vertices))), 1.0, "REPLACE")
    obj.parent = rig
    obj.matrix_parent_inverse = Matrix.Identity(4)
    arm_mod = obj.modifiers.new("Armature", type="ARMATURE")
    arm_mod.object = rig
    return obj


def _join_objs(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    res = bpy.context.view_layer.objects.active
    res.name = name
    return res


# ==============================================================================
# BODY MESH PREPARATION (PLANAR CUFFS + AUTHENTIC MILITARY FATIGUE VOLUME)
# ==============================================================================

def prepare_body_mesh_and_atlas(rig, human, faction="vn"):
    cuff_dist = 0.036 if faction == "vn" else 0.115
    wl = rig.data.bones["hand_l"].head_local.copy()
    wr = rig.data.bones["hand_r"].head_local.copy()
    el = rig.data.bones["lowerarm_l"].head_local.copy()
    er = rig.data.bones["lowerarm_r"].head_local.copy()
    dir_l = (el - wl).normalized()
    dir_r = (er - wr).normalized()

    # Planar bisection perpendicular to BOTH forearms for razor-clean sleeve boundary
    bpy.ops.object.select_all(action="DESELECT")
    human.select_set(True)
    bpy.context.view_layer.objects.active = human
    bpy.ops.object.mode_set(mode="EDIT")
    sbm = bmesh.from_edit_mesh(human.data)
    for w_pt, b_dir, x_sgn in ((wl, dir_l, -1.0), (wr, dir_r, 1.0)):
        plane_co = w_pt + b_dir * cuff_dist
        geom_faces = [
            f for f in sbm.faces
            if f.calc_center_median().x * x_sgn > 0.22 and f.calc_center_median().z > 0.90
        ]
        geom_edges = list({e for f in geom_faces for e in f.edges})
        geom_verts = list({v for f in geom_faces for v in f.verts})
        if geom_faces:
            bmesh.ops.bisect_plane(
                sbm,
                geom=geom_verts + geom_edges + geom_faces,
                dist=0.0005,
                plane_co=plane_co,
                plane_no=b_dir,
            )
    bmesh.update_edit_mesh(human.data)
    bpy.ops.object.mode_set(mode="OBJECT")
    human.data.validate(verbose=False)

    # Authentic loose 1970s military fatigue volume (eliminates tight "jumpsuit" look!)
    vg_map = {vg.index: vg.name for vg in human.vertex_groups}
    hand_bones = {"hand_l", "hand_r"}
    finger_prefixes = ("index_", "middle_", "ring_", "pinky_", "thumb_")
    head_bones = {"head", "neck_01"}
    leg_bones = {"thigh_l", "thigh_r", "calf_l", "calf_r"}

    for v in human.data.vertices:
        best_n, best_w = "", 0.0
        for g in v.groups:
            if g.weight > best_w:
                best_w = g.weight
                best_n = vg_map.get(g.group, "")
        is_hand = (best_n in hand_bones) or any(best_n.startswith(fp) for fp in finger_prefixes)
        is_head = (best_n in head_bones) or (v.co.z > 1.43)
        is_foot = (v.co.z < 0.14)
        if is_hand or is_head or is_foot:
            continue
        if best_n == "lowerarm_l" and (v.co - wl).dot(dir_l) < cuff_dist:
            continue
        if best_n == "lowerarm_r" and (v.co - wr).dot(dir_r) < cuff_dist:
            continue
        neck_taper = min(1.0, max(0.0, (1.425 - v.co.z) / 0.045))
        if best_n in leg_bones or v.co.z < 0.94:
            # Looser field trousers with subtle blousing puff above boot/ankle top (z=0.17..0.28)
            blouse = 0.006 * math.exp(-((v.co.z - 0.22) / 0.055) ** 2)
            fold = 0.0025 * math.sin(v.co.z * 28.0 + abs(v.co.x) * 22.0)
            bulk = (0.0165 + blouse + fold) * neck_taper
        else:
            fold = 0.0018 * math.sin(v.co.z * 26.0 + v.co.x * 24.0)
            bulk = (0.0105 + fold) * neck_taper
        v.co += v.normal * bulk
    human.data.update()

    # Bake 3D-driven 1024x1024 Body PBR Atlas!
    fields = rasterize_mesh_uv_fields(human, rig, res=1024)
    im_alb, im_nrm, im_rgh = paint_body_atlas(fields, faction=faction, cuff_dist=cuff_dist)
    mat_body = make_packed_pbr_mat(
        "VN_Soldier_Body" if faction == "vn" else "KR_Enemy_Body",
        alb_im=im_alb, nrm_im=im_nrm, rgh_im=im_rgh,
        metallic=0.0, rough=0.88, nrm_str=0.80,
    )
    human.data.materials.clear()
    human.data.materials.append(mat_body)
    for p in human.data.polygons:
        p.material_index = 0
        p.use_smooth = True
    return cuff_dist


# ==============================================================================
# SCULPTED 3D HISTORICAL EQUIPMENT BUILDERS (SURFACE-CONFORMED!)
# ==============================================================================

def _build_anatomical_eyes(rig, tag):
    mat_eye = generate_eye_material(tag)
    parts = []
    for ex in (-0.0320, 0.0320):
        bpy.ops.mesh.primitive_uv_sphere_add(
            segments=16, ring_count=10, radius=0.0124,
            location=(ex, 0.1258, 1.5885),
        )
        o = bpy.context.active_object
        me = o.data
        uv_l = me.uv_layers.new(name="UVMap") if not me.uv_layers else me.uv_layers.active
        for poly in me.polygons:
            for li in poly.loop_indices:
                vco = me.vertices[me.loops[li].vertex_index].co
                u = 0.5 + (vco.x / 0.0112) * 0.5
                v = 0.5 + (vco.z / 0.0112) * 0.5
                if vco.y < 0.0:
                    u, v = 0.05, 0.05
                uv_l.data[li].uv = (max(0.01, min(0.99, u)), max(0.01, min(0.99, v)))
        parts.append(o)
    eyes = _join_objs(parts, f"{tag.upper()}_Eyes")
    _add_weighted_mesh(rig, f"{tag.upper()}_Eyes", eyes, "head", mat_eye)


def _extrude_shell_clean(bm, thickness=0.006):
    """Clean non-overlapping outward shell extrusion with guaranteed consistent outward normals (zero solidify z-fighting!)."""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    orig_faces = list(bm.faces)
    ret = bmesh.ops.extrude_face_region(bm, geom=orig_faces)
    extruded_verts = [g for g in ret["geom"] if isinstance(g, bmesh.types.BMVert)]
    for v in extruded_verts:
        v.co += v.normal * thickness
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)


def _build_tunic_hem_skirt(rig, human, tag, mat_gear):
    """
    Tailored military field-tunic lower tail hanging cleanly below the waist belt (z=0.84..0.985m),
    conforming smoothly over the hips with subtle vertical folds (zero wide skirt flare, zero z-fighting!).
    """
    bm = bmesh.new()
    n_u, n_v = 24, 5
    z_top, z_bot = 0.985, 0.845
    grid = []
    for iv in range(n_v):
        tv = iv / float(n_v - 1)
        z = z_top - tv * (z_top - z_bot)
        flare = 0.005 + tv * 0.007
        row = []
        for iu in range(n_u):
            ang = math.tau * iu / float(n_u)
            sa, ca = math.sin(ang), math.cos(ang)
            probe = Vector((0.22 * sa, 0.01 + 0.18 * ca, z))
            hit, loc, no, _ = human.closest_point_on_mesh(probe)
            if hit:
                fold = 0.0025 * tv * math.sin(ang * 7.0 + tv * 1.2)
                out_dir = Vector((loc.x, loc.y - 0.01, 0.0)).normalized()
                p = loc + out_dir * (flare + fold)
                p.z = z - 0.004 * tv * abs(ca)
            else:
                p = Vector((0.17 * sa, 0.01 + 0.13 * ca, z))
            row.append(bm.verts.new(p))
        grid.append(row)
    for iv in range(n_v - 1):
        for iu in range(n_u):
            niu = (iu + 1) % n_u
            bm.faces.new((grid[iv][iu], grid[iv][niu], grid[iv + 1][niu], grid[iv + 1][iu]))
    _extrude_shell_clean(bm, thickness=0.005)
    me = bpy.data.meshes.new(f"{tag.upper()}_TunicHem")
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(f"{tag.upper()}_TunicHem", me)
    bpy.context.scene.collection.objects.link(obj)
    vg_s1 = obj.vertex_groups.new(name="spine_01")
    vg_pel = obj.vertex_groups.new(name="pelvis")
    for vi, v in enumerate(obj.data.vertices):
        w_s1 = max(0.0, min(1.0, (v.co.z - z_bot) / max(z_top - z_bot, 1e-4)))
        vg_s1.add([vi], w_s1 * 0.65, "REPLACE")
        vg_pel.add([vi], 1.0 - w_s1 * 0.65, "REPLACE")
    _add_weighted_mesh(rig, f"{tag.upper()}_TunicHem", obj, None, mat_gear, quad_idx=3)


def _build_curved_chest_rig(rig, human, tag, mat_canvas, mat_gear):
    """Surface-conformed 3-Cell Type-56 Canvas AK Chest Rig + Straps (ZERO chest poke-through!)."""
    s3 = rig.data.bones["spine_03"]
    cz = s3.head_local.z + 0.028  # ~1.164m
    canvas_parts = []
    toggle_parts = []

    # 1. Surface-conformed backing canvas apron hugging front chest cleanly (+0.011m clearance!)
    bm_ap = bmesh.new()
    segs_x, segs_z = 14, 5
    verts_grid = []
    for iz in range(segs_z + 1):
        tz = iz / float(segs_z)
        z = cz - 0.088 + tz * 0.162
        row = []
        for ix in range(segs_x + 1):
            tx = (ix / float(segs_x)) * 2.0 - 1.0
            ang = tx * 0.94
            probe = Vector((0.22 * math.sin(ang), 0.02 + 0.22 * math.cos(ang), z))
            p = _snap_point_to_human(human, probe, clearance=0.012)
            # Keep clean smooth chest arc just outside actual body surface
            hit, loc, no, _ = human.closest_point_on_mesh(probe)
            if hit:
                out_d = Vector((math.sin(ang), math.cos(ang), 0.0)).normalized()
                p = loc + out_d * 0.013
                p.z = z
            row.append(bm_ap.verts.new(p))
        verts_grid.append(row)
    for iz in range(segs_z):
        for ix in range(segs_x):
            bm_ap.faces.new((verts_grid[iz][ix], verts_grid[iz][ix + 1], verts_grid[iz + 1][ix + 1], verts_grid[iz + 1][ix]))
    _extrude_shell_clean(bm_ap, thickness=0.007)
    me_ap = bpy.data.meshes.new(f"{tag}_RigApron")
    bm_ap.to_mesh(me_ap)
    bm_ap.free()
    o_ap = bpy.data.objects.new(f"{tag}_RigApron", me_ap)
    bpy.context.scene.collection.objects.link(o_ap)
    canvas_parts.append(o_ap)

    # 2. 3 curved AK-47 magazine pouches + folded beveled flaps + wooden toggle buttons!
    for ang_deg in (-25.0, 0.0, 25.0):
        ang = math.radians(ang_deg)
        out_v = Vector((math.sin(ang), math.cos(ang), 0.0))
        probe = Vector((0.22 * math.sin(ang), 0.02 + 0.22 * math.cos(ang), cz - 0.006))
        hit, loc, _, _ = human.closest_point_on_mesh(probe)
        base_pt = (loc + out_v * 0.032) if hit else Vector((0.165 * math.sin(ang), 0.02 + 0.145 * math.cos(ang), cz - 0.006))
        base_pt.z = cz - 0.006

        bpy.ops.mesh.primitive_cube_add(size=1.0, location=base_pt)
        p = bpy.context.active_object
        p.scale = (0.062, 0.038, 0.152)
        p.rotation_euler = (math.radians(-4.0), 0.0, -ang)
        bpy.ops.object.transform_apply(scale=True, rotation=True)
        bv = p.modifiers.new("Bevel", type="BEVEL")
        bv.width = 0.007
        bv.segments = 2
        bpy.ops.object.modifier_apply(modifier=bv.name)
        canvas_parts.append(p)

        flap_pt = base_pt + out_v * 0.011 + Vector((0.0, 0.0, 0.056))
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=flap_pt)
        fl = bpy.context.active_object
        fl.scale = (0.065, 0.022, 0.054)
        fl.rotation_euler = (math.radians(8.0), 0.0, -ang)
        bpy.ops.object.transform_apply(scale=True, rotation=True)
        bv2 = fl.modifiers.new("Bevel", type="BEVEL")
        bv2.width = 0.005
        bv2.segments = 2
        bpy.ops.object.modifier_apply(modifier=bv2.name)
        canvas_parts.append(fl)

        tog_pt = base_pt + out_v * 0.024 + Vector((0.0, 0.0, 0.024))
        bpy.ops.mesh.primitive_cylinder_add(
            vertices=8, radius=0.0046, depth=0.022,
            location=tog_pt,
            rotation=(0.0, math.radians(90.0), -ang),
        )
        toggle_parts.append(bpy.context.active_object)

    # 3. 2 side grenade pockets conformed to chest sides
    for sgn in (-1.0, 1.0):
        ang = math.radians(sgn * 56.0)
        out_v = Vector((math.sin(ang), math.cos(ang), 0.0))
        probe = Vector((0.24 * math.sin(ang), 0.01 + 0.22 * math.cos(ang), cz - 0.018))
        hit, loc, _, _ = human.closest_point_on_mesh(probe)
        gpt = (loc + out_v * 0.028) if hit else Vector((0.172 * math.sin(ang), 0.016 + 0.135 * math.cos(ang), cz - 0.018))
        gpt.z = cz - 0.018
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=gpt)
        gp = bpy.context.active_object
        gp.scale = (0.046, 0.038, 0.104)
        gp.rotation_euler = (0.0, 0.0, -ang)
        bpy.ops.object.transform_apply(scale=True, rotation=True)
        bv3 = gp.modifiers.new("Bevel", type="BEVEL")
        bv3.width = 0.006
        bv3.segments = 2
        bpy.ops.object.modifier_apply(modifier=bv3.name)
        canvas_parts.append(gp)

    # 4. Surface-conformed canvas shoulder harness straps (ZERO chest z-fighting!)
    for sgn in (-1.0, 1.0):
        bm_s = bmesh.new()
        # Sample 13 points cleanly arching from chest rig over trapezius/shoulder down upper back!
        arc_probes = [
            (sgn * 0.098,  0.22, cz + 0.064),
            (sgn * 0.100,  0.22, cz + 0.108),
            (sgn * 0.100,  0.22, cz + 0.152),
            (sgn * 0.098,  0.19, 1.350),
            (sgn * 0.096,  0.12, 1.395),
            (sgn * 0.095,  0.04, 1.430),
            (sgn * 0.094, -0.02, 1.430),
            (sgn * 0.092, -0.09, 1.395),
            (sgn * 0.090, -0.17, 1.345),
            (sgn * 0.086, -0.20, 1.265),
            (sgn * 0.082, -0.20, 1.165),
        ]
        prev_ring = None
        half_w = 0.019
        for px, py, pz in arc_probes:
            p_l = Vector((px - half_w, py, pz))
            p_r = Vector((px + half_w, py, pz))
            hit_l, loc_l, no_l, _ = human.closest_point_on_mesh(p_l)
            hit_r, loc_r, no_r, _ = human.closest_point_on_mesh(p_r)
            vL = bm_s.verts.new((loc_l + no_l.normalized() * 0.011) if hit_l else p_l)
            vR = bm_s.verts.new((loc_r + no_r.normalized() * 0.011) if hit_r else p_r)
            if prev_ring is not None:
                bm_s.faces.new((prev_ring[0], prev_ring[1], vR, vL))
            prev_ring = (vL, vR)
        _extrude_shell_clean(bm_s, thickness=0.006)
        me_s = bpy.data.meshes.new(f"{tag}_Strap_{int(sgn)}")
        bm_s.to_mesh(me_s)
        bm_s.free()
        os_obj = bpy.data.objects.new(f"{tag}_Strap_{int(sgn)}", me_s)
        bpy.context.scene.collection.objects.link(os_obj)
        canvas_parts.append(os_obj)

    # 5. Snug horizontal lower chest-rig tie strap wrapping tightly around ribcage (never hitting A-pose arms!)
    bm_ws = bmesh.new()
    n_ws = 24
    z_ws = cz - 0.058
    ws_lo, ws_hi = [], []
    for i in range(n_ws):
        ang = math.tau * i / float(n_ws)
        sa, ca = math.sin(ang), math.cos(ang)
        # Keep strict torso ribcage contour (max X <= 0.168m so strap never grabs arms!)
        bx = 0.162 * sa
        by = 0.012 + (0.132 if ca >= 0.0 else 0.118) * ca
        ws_lo.append(bm_ws.verts.new((bx, by, z_ws - 0.013)))
        ws_hi.append(bm_ws.verts.new((bx, by, z_ws + 0.013)))
    for i in range(n_ws):
        ni = (i + 1) % n_ws
        bm_ws.faces.new((ws_lo[i], ws_lo[ni], ws_hi[ni], ws_hi[i]))
    _extrude_shell_clean(bm_ws, thickness=0.006)
    me_ws = bpy.data.meshes.new(f"{tag}_WaistTie")
    bm_ws.to_mesh(me_ws)
    bm_ws.free()
    o_ws = bpy.data.objects.new(f"{tag}_WaistTie", me_ws)
    bpy.context.scene.collection.objects.link(o_ws)
    canvas_parts.append(o_ws)

    rig_mesh = _join_objs(canvas_parts, f"{tag.upper()}_ChestRig")
    _add_weighted_mesh(rig, f"{tag.upper()}_ChestRig", rig_mesh, "spine_03", mat_canvas, metric_uv_scale=3.4)

    toggles_mesh = _join_objs(toggle_parts, f"{tag.upper()}_RigToggles")
    _add_weighted_mesh(rig, f"{tag.upper()}_RigToggles", toggles_mesh, "spine_03", mat_gear, quad_idx=0)


def _build_waist_belt_canteen_pouch(rig, human, tag, mat_gear, mat_canvas, mat_brass):
    """Surface-conformed leather waist belt (ZERO belly poke-through!) + brass buckle + hip canteen + hip pouch."""
    s1 = rig.data.bones["spine_01"]
    bz = s1.head_local.z - 0.008  # ~0.982m

    # Surface-conformed leather pistol belt wrapping smoothly around exact waist perimeter!
    bm_b = bmesh.new()
    n_b = 28
    b_lo, b_hi = [], []
    front_y = 0.140
    for i in range(n_b):
        ang = math.tau * i / float(n_b)
        out_v = Vector((math.sin(ang), math.cos(ang), 0.0))
        probe = Vector((0.26 * out_v.x, 0.01 + 0.24 * out_v.y, bz))
        hit, loc, _, _ = human.closest_point_on_mesh(probe)
        base = (loc + out_v * 0.014) if hit else Vector((0.168 * out_v.x, 0.01 + 0.135 * out_v.y, bz))
        if i == 0:
            front_y = base.y + 0.008
        b_lo.append(bm_b.verts.new((base.x, base.y, bz - 0.024)))
        b_hi.append(bm_b.verts.new((base.x, base.y, bz + 0.024)))
    for i in range(n_b):
        ni = (i + 1) % n_b
        bm_b.faces.new((b_lo[i], b_lo[ni], b_hi[ni], b_hi[i]))
    _extrude_shell_clean(bm_b, thickness=0.008)
    me_b = bpy.data.meshes.new(f"{tag.upper()}_Belt")
    bm_b.to_mesh(me_b)
    bm_b.free()
    belt = bpy.data.objects.new(f"{tag.upper()}_Belt", me_b)
    bpy.context.scene.collection.objects.link(belt)
    _add_weighted_mesh(rig, f"{tag.upper()}_Belt", belt, "spine_01", mat_gear, quad_idx=0)

    # Brushed brass rectangular buckle seated flush on front of belt!
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, front_y, bz))
    bk = bpy.context.active_object
    bk.scale = (0.056, 0.014, 0.052)
    bpy.ops.object.transform_apply(scale=True)
    bv = bk.modifiers.new("Bevel", type="BEVEL")
    bv.width = 0.003
    bv.segments = 2
    bpy.ops.object.modifier_apply(modifier=bv.name)
    _add_weighted_mesh(rig, f"{tag.upper()}_BeltBuckle", bk, "spine_01", mat_brass)

    # Right-hip aluminum canteen (bi dong) seated flush against right hip
    hit_r, loc_r, _, _ = human.closest_point_on_mesh(Vector((0.28, -0.01, bz - 0.04)))
    rx = (loc_r.x + 0.036) if hit_r else 0.184
    c_parts = []
    bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=10, radius=0.064, location=(rx, -0.012, bz - 0.052))
    flask = bpy.context.active_object
    flask.scale = (0.58, 0.92, 1.24)
    bpy.ops.object.transform_apply(scale=True)
    c_parts.append(flask)
    bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.015, depth=0.032, location=(rx, -0.012, bz + 0.030))
    c_parts.append(bpy.context.active_object)
    canteen = _join_objs(c_parts, f"{tag.upper()}_Canteen")
    _add_weighted_mesh(rig, f"{tag.upper()}_Canteen", canteen, "spine_01", mat_gear, quad_idx=2)

    # Left-hip 2-cell canvas grenade/ammo pouch seated flush against left hip
    hit_l, loc_l, _, _ = human.closest_point_on_mesh(Vector((-0.28, 0.01, bz - 0.03)))
    lx = (loc_l.x - 0.030) if hit_l else -0.184
    p_parts = []
    for dy in (-0.026, 0.026):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(lx, dy, bz - 0.036))
        cell = bpy.context.active_object
        cell.scale = (0.044, 0.046, 0.112)
        bpy.ops.object.transform_apply(scale=True)
        bv2 = cell.modifiers.new("Bevel", type="BEVEL")
        bv2.width = 0.006
        bv2.segments = 2
        bpy.ops.object.modifier_apply(modifier=bv2.name)
        p_parts.append(cell)
    hip_pouch = _join_objs(p_parts, f"{tag.upper()}_HipPouch")
    _add_weighted_mesh(rig, f"{tag.upper()}_HipPouch", hip_pouch, "spine_01", mat_canvas, metric_uv_scale=3.4)


def _build_vn_3d_jungle_boots(rig, human, mat_gear, mat_rubber):
    """
    Sculpted 3D Vietnamese High-Top Canvas Jungle Boots (giay vai cao co) completely enclosing bare toes:
      - Olive canvas ankle shaft + instep upper (weighted to foot_l/foot_r)
      - Matte charcoal-black vulcanized rubber lugged outsole + rounded rubber toe-cap!
    """
    for side in ("l", "r"):
        fb = rig.data.bones[f"foot_{side}"]
        # Measure actual foot mesh bounds on this side for exact 1:1 snug boot enclosure!
        sgn = -1.0 if side == "l" else 1.0
        f_pts = [v.co for v in human.data.vertices if v.co.x * sgn > 0.04 and v.co.z < 0.175]
        if not f_pts:
            continue
        mn_x = min(p.x for p in f_pts)
        mx_x = max(p.x for p in f_pts)
        mn_y = min(p.y for p in f_pts)
        mx_y = max(p.y for p in f_pts)
        cx = (mn_x + mx_x) * 0.5
        cy = (mn_y + mx_y) * 0.5
        wx = (mx_x - mn_x) + 0.010
        ly = (mx_y - mn_y) + 0.014

        # 1. Sleek olive canvas high-top boot upper + shaft
        u_parts = []
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(cx, cy + 0.002, 0.052))
        vamp = bpy.context.active_object
        vamp.scale = (wx, ly * 0.94, 0.066)
        bpy.ops.object.transform_apply(scale=True)
        bv = vamp.modifiers.new("Bevel", type="BEVEL")
        bv.width = 0.020
        bv.segments = 3
        bpy.ops.object.modifier_apply(modifier=bv.name)
        u_parts.append(vamp)

        ank_x = fb.head_local.x
        ank_y = fb.head_local.y + 0.006
        bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=wx * 0.44, depth=0.128, location=(ank_x, ank_y, 0.116))
        shaft = bpy.context.active_object
        shaft.scale = (0.94, 1.05, 1.0)
        bpy.ops.object.transform_apply(scale=True)
        u_parts.append(shaft)

        upper = _join_objs(u_parts, f"VN_BootUpper_{side.upper()}")
        _add_weighted_mesh(rig, f"VN_BootUpper_{side.upper()}", upper, f"foot_{side}", mat_gear, quad_idx=2)

        # 2. Matte charcoal-black vulcanized rubber outsole + rounded front toe-cap
        r_parts = []
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(cx, cy + 0.002, 0.015))
        sole = bpy.context.active_object
        sole.scale = (wx + 0.005, ly + 0.005, 0.028)
        bpy.ops.object.transform_apply(scale=True)
        bv_s = sole.modifiers.new("Bevel", type="BEVEL")
        bv_s.width = 0.009
        bv_s.segments = 2
        bpy.ops.object.modifier_apply(modifier=bv_s.name)
        r_parts.append(sole)

        bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=8, radius=wx * 0.46, location=(cx, mx_y - 0.018, 0.040))
        tcap = bpy.context.active_object
        tcap.scale = (0.98, 1.08, 0.64)
        bpy.ops.object.transform_apply(scale=True)
        r_parts.append(tcap)

        rubber = _join_objs(r_parts, f"VN_BootRubber_{side.upper()}")
        _add_weighted_mesh(rig, f"VN_BootRubber_{side.upper()}", rubber, f"foot_{side}", mat_rubber)


def _build_kr_3d_tire_sandals(rig, human, mat_rubber):
    """Authentic sculpted 3D Ho Chi Minh / KR recycled rubber tire sandals (dep lop) with curved sole & crossed straps."""
    for side in ("l", "r"):
        sgn = -1.0 if side == "l" else 1.0
        f_pts = [v.co for v in human.data.vertices if v.co.x * sgn > 0.04 and v.co.z < 0.14]
        if not f_pts:
            continue
        mn_x, mx_x = min(p.x for p in f_pts), max(p.x for p in f_pts)
        mn_y, mx_y = min(p.y for p in f_pts), max(p.y for p in f_pts)
        cx, cy = (mn_x + mx_x) * 0.5, (mn_y + mx_y) * 0.5
        wx = (mx_x - mn_x) + 0.014
        ly = (mx_y - mn_y) + 0.014

        parts = []
        # Thick curved tire rubber outsole
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(cx, cy, 0.012))
        sole = bpy.context.active_object
        sole.scale = (wx, ly, 0.022)
        bpy.ops.object.transform_apply(scale=True)
        bv = sole.modifiers.new("Bevel", type="BEVEL")
        bv.width = 0.008
        bv.segments = 2
        bpy.ops.object.modifier_apply(modifier=bv.name)
        parts.append(sole)

        # Two crossed rubber straps over instep
        for dy, rot_z in ((0.032, 22.0), (-0.012, -20.0)):
            bpy.ops.mesh.primitive_torus_add(
                major_radius=wx * 0.48, minor_radius=0.007,
                major_segments=14, minor_segments=6,
                location=(cx, cy + dy, 0.042),
                rotation=(math.radians(90.0), 0.0, math.radians(rot_z)),
            )
            st = bpy.context.active_object
            st.scale = (1.05, 0.90, 0.72)
            bpy.ops.object.transform_apply(scale=True)
            parts.append(st)

        sandal = _join_objs(parts, f"KR_TireSandal_{side.upper()}")
        _add_weighted_mesh(rig, f"KR_TireSandal_{side.upper()}", sandal, f"foot_{side}", mat_rubber)


def _build_sleeve_cuffs(rig, tag, cuff_dist, mat_gear, thickness=0.006, height=0.032):
    for side in ("l", "r"):
        w_pt = rig.data.bones[f"hand_{side}"].head_local.copy()
        e_pt = rig.data.bones[f"lowerarm_{side}"].head_local.copy()
        b_dir = (e_pt - w_pt).normalized()
        c_pos = w_pt + b_dir * (cuff_dist + height * 0.42)
        c_rot = b_dir.to_track_quat("Z", "Y").to_euler()
        r_fit = 0.0375 if cuff_dist < 0.06 else 0.0485
        bpy.ops.mesh.primitive_cylinder_add(vertices=18, radius=r_fit + thickness, depth=height, location=c_pos, rotation=c_rot)
        o = bpy.context.active_object
        bpy.ops.object.mode_set(mode="EDIT")
        cbm = bmesh.from_edit_mesh(o.data)
        bmesh.ops.bevel(cbm, geom=list(cbm.edges), offset=0.005, segments=2, affect="EDGES", clamp_overlap=True)
        bmesh.update_edit_mesh(o.data)
        bpy.ops.object.mode_set(mode="OBJECT")
        _add_weighted_mesh(rig, f"{tag.upper()}_SleeveCuff_{side.upper()}", o, f"lowerarm_{side}", mat_gear, quad_idx=3)


def _build_5_pointed_star_mesh(name, outer_r, inner_r, depth, location, rotation):
    bm = bmesh.new()
    front_v, back_v = [], []
    for i in range(10):
        ang = math.radians(90.0 + i * 36.0)
        r = outer_r if (i % 2 == 0) else inner_r
        x, y = r * math.cos(ang), r * math.sin(ang)
        front_v.append(bm.verts.new((x, y, depth * 0.5)))
        back_v.append(bm.verts.new((x, y, -depth * 0.5)))
    ctr_f = bm.verts.new((0.0, 0.0, depth * 0.72))
    ctr_b = bm.verts.new((0.0, 0.0, -depth * 0.5))
    for i in range(10):
        ni = (i + 1) % 10
        bm.faces.new((ctr_f, front_v[i], front_v[ni]))
        bm.faces.new((ctr_b, back_v[ni], back_v[i]))
        bm.faces.new((front_v[i], back_v[i], back_v[ni], front_v[ni]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    obj.location = location
    obj.rotation_euler = rotation
    bpy.context.scene.collection.objects.link(obj)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return obj


def attach_vn_hd_equipment(rig, human, cuff_dist):
    mat_canvas = generate_canvas_rig_material("vn", tint_hex="#94825F", dark_hex="#685A3F", seed=4101)
    mat_gear = generate_gear_quad_atlas("vn")
    mat_brass = make_packed_pbr_mat("VN_Brass_Gold", base_color=(0.82, 0.65, 0.18), metallic=0.80, rough=0.30)
    mat_red_enamel = make_packed_pbr_mat("VN_Insignia_Red", base_color=(0.68, 0.09, 0.07), metallic=0.12, rough=0.38)
    mat_rubber = make_packed_pbr_mat("VN_BootRubber", base_color=(0.022, 0.022, 0.020), metallic=0.0, rough=0.84)

    # 0. High-contrast anatomical eyes seated inside MPFB2 eyelids
    _build_anatomical_eyes(rig, "vn")

    # 1. Surface-conformed open K74 Shirt Collar with folded triangular lapels (exact olive match, ZERO floating torus!)
    bm_c = bmesh.new()
    n_seg = 22
    angles = [math.radians(24.0 + (312.0 * i) / float(n_seg)) for i in range(n_seg + 1)]
    inner_ring, outer_ring = [], []
    for ang in angles:
        sa, ca = math.sin(ang), math.cos(ang)
        out_v = Vector((sa, ca, 0.0))
        # Inner collar hug against exact neck mesh at z=1.434 (dips gently in front V)
        iz = 1.438 - 0.022 * max(0.0, ca)
        hit_i, loc_i, _, _ = human.closest_point_on_mesh(Vector((0.12 * sa, 0.015 + 0.12 * ca, iz)))
        pi = (loc_i + out_v * 0.005) if hit_i else Vector((0.062 * sa, 0.018 + 0.064 * ca, iz))
        pi.z = iz
        # Outer folded lapel edge flares smoothly onto collarbone/trapezius!
        # Wider folded lapel points near front V-neck (ca > 0.3)
        lapel_flare = 0.036 + 0.020 * max(0.0, ca)
        oz = 1.404 - 0.034 * max(0.0, ca)
        hit_o, loc_o, no_o, _ = human.closest_point_on_mesh(Vector(((0.065 + lapel_flare) * sa, 0.015 + (0.065 + lapel_flare) * ca, oz)))
        po = (loc_o + no_o.normalized() * 0.011) if hit_o else Vector((0.098 * sa, 0.015 + 0.094 * ca, oz))
        inner_ring.append(bm_c.verts.new(pi))
        outer_ring.append(bm_c.verts.new(po))
    for i in range(n_seg):
        bm_c.faces.new((inner_ring[i], inner_ring[i + 1], outer_ring[i + 1], outer_ring[i]))
    _extrude_shell_clean(bm_c, thickness=0.005)
    me_c = bpy.data.meshes.new("VN_FoldedCollar")
    bm_c.to_mesh(me_c)
    bm_c.free()
    o_col = bpy.data.objects.new("VN_FoldedCollar", me_c)
    bpy.context.scene.collection.objects.link(o_col)
    _add_weighted_mesh(rig, "VN_FoldedCollar", o_col, "spine_03", mat_gear, quad_idx=3)

    # 2. Loose belted K74 tunic hem skirt (eliminates tight hips!)
    _build_tunic_hem_skirt(rig, human, "vn", mat_gear)

    # 3. Low-Seated Iconic Pith Helmet (Mu coi) right over brow + chinstrap + 3D Red/Gold 5-Pointed Star!
    hb = rig.data.bones["head"]
    hy = hb.head_local.y + 0.012
    hz = hb.head_local.z + 0.030  # Lowered 1.4cm to seat authentically right above eyebrows!

    bm_p = bmesh.new()
    bmesh.ops.create_uvsphere(bm_p, u_segments=24, v_segments=14, radius=0.115)
    for v in bm_p.verts:
        if v.co.z < -0.010:
            brim_t = min(1.0, (-v.co.z - 0.010) / 0.072)
            v.co.x *= 1.0 + 0.34 * brim_t
            v.co.y *= 1.10 + 0.44 * brim_t
            dip = 0.012 * abs(v.co.y / 0.16)
            v.co.z = -0.012 - 0.020 * brim_t - dip * brim_t
        else:
            v.co.x *= 0.99
            v.co.y *= 1.13
            v.co.z *= 0.95
        v.co += Vector((0.0, hy - 0.005, hz + 0.036))
    bmesh.ops.recalc_face_normals(bm_p, faces=bm_p.faces)
    me_p = bpy.data.meshes.new("VN_PithHelmet")
    bm_p.to_mesh(me_p)
    bm_p.free()
    o_pith = bpy.data.objects.new("VN_PithHelmet", me_p)
    bpy.context.scene.collection.objects.link(o_pith)
    _add_weighted_mesh(rig, "VN_PithHelmet", o_pith, "head", mat_gear, quad_idx=1)

    # Dark leather chinstrap resting cleanly OUTSIDE front brow brim (zero z-fighting!)
    bm_st = bmesh.new()
    st_segs = 14
    prev_r = None
    for i in range(st_segs + 1):
        ang = math.radians(-85.0 + 170.0 * i / float(st_segs))
        sx = 0.121 * math.sin(ang)
        sy = (hy - 0.005) + 0.139 * math.cos(ang)
        sz = (hz + 0.025) - 0.006 * math.cos(ang)
        v0 = bm_st.verts.new((sx, sy, sz - 0.006))
        v1 = bm_st.verts.new((sx, sy, sz + 0.006))
        if prev_r is not None:
            bm_st.faces.new((prev_r[0], v0, v1, prev_r[1]))
        prev_r = (v0, v1)
    _extrude_shell_clean(bm_st, thickness=0.004)
    me_st = bpy.data.meshes.new("VN_HelmetChinstrap")
    bm_st.to_mesh(me_st)
    bm_st.free()
    o_st = bpy.data.objects.new("VN_HelmetChinstrap", me_st)
    bpy.context.scene.collection.objects.link(o_st)
    _add_weighted_mesh(rig, "VN_HelmetChinstrap", o_st, "head", mat_gear, quad_idx=0)

    # Raised crimson enamel medallion + TRUE sculpted 3D 5-pointed gold star centered on front crown!
    bpy.ops.mesh.primitive_cylinder_add(
        vertices=18, radius=0.0195, depth=0.007,
        location=(0.0, hy + 0.125, hz + 0.056),
        rotation=(math.radians(74.0), 0.0, 0.0),
    )
    o_badge = bpy.context.active_object
    _add_weighted_mesh(rig, "VN_HelmetBadge", o_badge, "head", mat_red_enamel)

    o_star = _build_5_pointed_star_mesh(
        "VN_HelmetStar",
        outer_r=0.0155, inner_r=0.0064, depth=0.005,
        location=(0.0, hy + 0.1295, hz + 0.0575),
        rotation=(math.radians(-74.0), 0.0, 0.0),
    )
    _add_weighted_mesh(rig, "VN_HelmetStar", o_star, "head", mat_brass)

    # 4. Surface-Conformed 3-Cell Type-56 Khaki-Tan Canvas AK Chest Rig + Straps + Wooden Toggles
    _build_curved_chest_rig(rig, human, "vn", mat_canvas, mat_gear)

    # 5. Surface-Conformed Brown Leather Belt + Brass Buckle + Olive Canteen + Left-Hip Canvas Pouch
    _build_waist_belt_canteen_pouch(rig, human, "vn", mat_gear, mat_canvas, mat_brass)

    # 6. Authentic Curved Balo Con Coc (Compact Jungle Rucksack on spine_02)
    s2 = rig.data.bones["spine_02"]
    pk_parts = []
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, -0.162, s2.head_local.z + 0.115))
    body_pk = bpy.context.active_object
    body_pk.scale = (0.26, 0.125, 0.31)
    bpy.ops.object.transform_apply(scale=True)
    bv = body_pk.modifiers.new("Bevel", type="BEVEL")
    bv.width = 0.036
    bv.segments = 3
    bpy.ops.object.modifier_apply(modifier=bv.name)
    pk_parts.append(body_pk)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, -0.178, s2.head_local.z + 0.228))
    lid = bpy.context.active_object
    lid.scale = (0.25, 0.120, 0.085)
    lid.rotation_euler = (math.radians(14.0), 0.0, 0.0)
    bpy.ops.object.transform_apply(scale=True, rotation=True)
    bv_l = lid.modifiers.new("Bevel", type="BEVEL")
    bv_l.width = 0.022
    bv_l.segments = 2
    bpy.ops.object.modifier_apply(modifier=bv_l.name)
    pk_parts.append(lid)
    for sx in (-0.132, 0.132):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(sx, -0.160, s2.head_local.z + 0.070))
        sp = bpy.context.active_object
        sp.scale = (0.045, 0.075, 0.135)
        bpy.ops.object.transform_apply(scale=True)
        bv_s = sp.modifiers.new("Bevel", type="BEVEL")
        bv_s.width = 0.012
        bv_s.segments = 2
        bpy.ops.object.modifier_apply(modifier=bv_s.name)
        pk_parts.append(sp)
    pack = _join_objs(pk_parts, "VN_Rucksack")
    _add_weighted_mesh(rig, "VN_Rucksack", pack, "spine_02", mat_gear, quad_idx=2)

    # 7. Seamless Wrist Cuffs + Sculpted 3D High-Top Canvas Jungle Boots!
    _build_sleeve_cuffs(rig, "vn", cuff_dist, mat_gear, thickness=0.005, height=0.026)
    _build_vn_3d_jungle_boots(rig, human, mat_gear, mat_rubber)


def attach_kr_hd_equipment(rig, human, cuff_dist):
    mat_krama = generate_krama_plaid_material()
    mat_canvas = generate_canvas_rig_material("kr", tint_hex="#9A8865", dark_hex="#6E6044", seed=4202)
    mat_gear = generate_gear_quad_atlas("kr")
    mat_brass = make_packed_pbr_mat("KR_Brass_Hardware", base_color=(0.74, 0.58, 0.22), metallic=0.76, rough=0.36)
    mat_rubber = make_packed_pbr_mat("KR_TireRubber", base_color=(0.022, 0.022, 0.020), metallic=0.0, rough=0.86)

    # 0. High-contrast anatomical eyes seated inside MPFB2 eyelids
    _build_anatomical_eyes(rig, "kr")

    # 1. Loose Ao Ba Ba tunic lower hem skirt (authentic loose silhouette below belt!)
    _build_tunic_hem_skirt(rig, human, "kr", mat_gear)

    # 2. Low-Seated Soft Cloth Mao-Style Patrol Cap right above eyebrows!
    hb = rig.data.bones["head"]
    hy = hb.head_local.y + 0.012
    hz = hb.head_local.z + 0.030  # Lowered 1.4cm to hug brow cleanly!

    cap_parts = []
    bm_cap = bmesh.new()
    rings_z = [
        (0.014, 0.102, 1.13),
        (0.044, 0.105, 1.14),
        (0.076, 0.100, 1.12),
        (0.096, 0.080, 1.09),
    ]
    n_u = 20
    ring_verts = []
    for rz, rad, y_sc in rings_z:
        row = []
        for i in range(n_u):
            ang = math.tau * i / float(n_u)
            wob = 1.0 + 0.022 * math.sin(ang * 3.0)
            vx = rad * math.sin(ang) * wob
            vy = (hy - 0.006) + rad * y_sc * math.cos(ang) * wob
            vz = (hz + 0.008) + rz - (0.006 * math.cos(ang))
            row.append(bm_cap.verts.new((vx, vy, vz)))
        ring_verts.append(row)
    for r_i in range(len(ring_verts) - 1):
        for i in range(n_u):
            ni = (i + 1) % n_u
            bm_cap.faces.new((ring_verts[r_i][i], ring_verts[r_i][ni], ring_verts[r_i + 1][ni], ring_verts[r_i + 1][i]))
    top_ctr = bm_cap.verts.new((0.0, hy - 0.006, hz + 0.108))
    for i in range(n_u):
        ni = (i + 1) % n_u
        bm_cap.faces.new((ring_verts[-1][i], ring_verts[-1][ni], top_ctr))
    bmesh.ops.recalc_face_normals(bm_cap, faces=bm_cap.faces)
    me_cap = bpy.data.meshes.new("KR_CapCrown")
    bm_cap.to_mesh(me_cap)
    bm_cap.free()
    o_crown = bpy.data.objects.new("KR_CapCrown", me_cap)
    bpy.context.scene.collection.objects.link(o_crown)
    cap_parts.append(o_crown)

    bm_v = bmesh.new()
    v_segs = 10
    v_in, v_out = [], []
    for i in range(v_segs + 1):
        t = (i / float(v_segs)) * 2.0 - 1.0
        ang = t * math.radians(56.0)
        ix = 0.098 * math.sin(ang)
        iy = (hy - 0.004) + 0.108 * math.cos(ang)
        iz = hz + 0.020
        bill_len = 0.068 * math.cos(t * math.pi * 0.45)
        ox = 0.104 * math.sin(ang)
        oy = iy + bill_len
        oz = iz - 0.015 - 0.010 * (t * t)
        v_in.append(bm_v.verts.new((ix, iy, iz)))
        v_out.append(bm_v.verts.new((ox, oy, oz)))
    for i in range(v_segs):
        bm_v.faces.new((v_in[i], v_in[i + 1], v_out[i + 1], v_out[i]))
    bmesh.ops.solidify(bm_v, geom=list(bm_v.faces), thickness=0.007)
    bmesh.ops.recalc_face_normals(bm_v, faces=bm_v.faces)
    me_v = bpy.data.meshes.new("KR_CapVisor")
    bm_v.to_mesh(me_v)
    bm_v.free()
    o_vis = bpy.data.objects.new("KR_CapVisor", me_v)
    bpy.context.scene.collection.objects.link(o_vis)
    cap_parts.append(o_vis)
    cap = _join_objs(cap_parts, "KR_FieldCap")
    _add_weighted_mesh(rig, "KR_FieldCap", cap, "head", mat_gear, quad_idx=1)

    # 3. Surface-Conformed Wrapped & Draped Checkered Red/Cream Krama Scarf (zero rig clipping!)
    k_parts = []
    bm_kw = bmesh.new()
    n_u, n_v = 24, 7
    kw_grid = []
    for iv in range(n_v):
        tv = iv / float(n_v - 1)
        row = []
        for iu in range(n_u):
            ang = math.tau * iu / float(n_u)
            ca, sa = math.cos(ang), math.sin(ang)
            z = (1.396 + tv * 0.062) - 0.014 * max(0.0, ca) * (1.0 - tv * 0.5)
            out_v = Vector((sa, ca, 0.0))
            hit, loc, _, _ = human.closest_point_on_mesh(Vector((0.12 * sa, 0.015 + 0.12 * ca, z)))
            fold_r = 0.004 * math.sin(tv * math.pi * 2.5 + ang * 2.0)
            clr = (0.014 - 0.004 * tv) + fold_r
            p = (loc + out_v * clr) if hit else Vector(((0.078 - 0.014 * tv) * sa, 0.015 + (0.078 - 0.014 * tv) * ca, z))
            p.z = z
            row.append(bm_kw.verts.new(p))
        kw_grid.append(row)
    for iv in range(n_v - 1):
        for iu in range(n_u):
            niu = (iu + 1) % n_u
            bm_kw.faces.new((kw_grid[iv][iu], kw_grid[iv][niu], kw_grid[iv + 1][niu], kw_grid[iv + 1][iu]))
    _extrude_shell_clean(bm_kw, thickness=0.007)
    me_kw = bpy.data.meshes.new("KR_KramaWrap")
    bm_kw.to_mesh(me_kw)
    bm_kw.free()
    o_kw = bpy.data.objects.new("KR_KramaWrap", me_kw)
    bpy.context.scene.collection.objects.link(o_kw)
    uv_kw = o_kw.data.uv_layers.new(name="UVMap")
    for poly in o_kw.data.polygons:
        for li in poly.loop_indices:
            co = o_kw.data.vertices[o_kw.data.loops[li].vertex_index].co
            uv_kw.data[li].uv = ((math.atan2(co.x, co.y - 0.015) / math.tau + 0.5) * 2.2, (co.z - 1.36) * 5.0)
    k_parts.append(o_kw)

    # Two organically curved front tails tucking cleanly down to top of Type-56 chest rig (z=1.245, ZERO clipping!)
    for t_idx, (x_start, x_end, z_end, w_tail, clr_base) in enumerate((
        ( 0.016,  0.048, 1.235, 0.066, 0.016),
        (-0.024, -0.056, 1.245, 0.058, 0.012),
    )):
        bm_t = bmesh.new()
        steps = 8
        t_rows = []
        for s_i in range(steps + 1):
            ts = s_i / float(steps)
            cx = x_start + (x_end - x_start) * ts + 0.006 * math.sin(ts * math.pi)
            cz = 1.404 - (1.404 - z_end) * ts
            w_cur = w_tail * (0.74 + 0.30 * ts)
            row = []
            for ix in range(4):
                tx = (ix / 3.0) - 0.5
                px = cx + tx * w_cur
                hit, loc, no, _ = human.closest_point_on_mesh(Vector((px, 0.24, cz)))
                wave = 0.004 * math.sin(tx * math.pi * 2.0 + ts * 3.0)
                if hit:
                    p = loc + Vector((0.0, 1.0, 0.0)) * (clr_base + wave)
                    p.x = px
                    p.z = cz
                else:
                    p = Vector((px, 0.135 + wave, cz))
                row.append(bm_t.verts.new(p))
            t_rows.append(row)
        for s_i in range(steps):
            for ix in range(3):
                bm_t.faces.new((t_rows[s_i][ix], t_rows[s_i][ix + 1], t_rows[s_i + 1][ix + 1], t_rows[s_i + 1][ix]))
        _extrude_shell_clean(bm_t, thickness=0.006)
        me_t = bpy.data.meshes.new(f"KR_KramaTail_{t_idx}")
        bm_t.to_mesh(me_t)
        bm_t.free()
        o_t = bpy.data.objects.new(f"KR_KramaTail_{t_idx}", me_t)
        bpy.context.scene.collection.objects.link(o_t)
        uv_t = o_t.data.uv_layers.new(name="UVMap")
        for poly in o_t.data.polygons:
            for li in poly.loop_indices:
                co = o_t.data.vertices[o_t.data.loops[li].vertex_index].co
                uv_t.data[li].uv = ((co.x - x_start) * 4.5 + 0.5, (1.42 - co.z) * 4.2)
        k_parts.append(o_t)

    krama = _join_objs(k_parts, "KR_KramaScarf")
    _add_weighted_mesh(rig, "KR_KramaScarf", krama, "spine_03", mat_krama)

    # 4. High-Contrast Surface-Conformed Khaki-Tan Type-56 AK Chest Rig
    _build_curved_chest_rig(rig, human, "kr", mat_canvas, mat_gear)

    # 5. Surface-Conformed Webbed Belt + Brass Buckle + Olive Canteen + Hip Pouch
    _build_waist_belt_canteen_pouch(rig, human, "kr", mat_gear, mat_canvas, mat_brass)

    # 6. Rolled Charcoal Sleeve Cuffs + 3D Recycled Tire Sandals (dep lop)!
    _build_sleeve_cuffs(rig, "kr", cuff_dist, mat_gear, thickness=0.009, height=0.036)
    _build_kr_3d_tire_sandals(rig, human, mat_rubber)


# ==============================================================================
# BUILD, EXPORT & VISUAL VERIFICATION PREVIEW RENDERER
# ==============================================================================

def _aim_cam(cam, loc, target):
    cam.location = Vector(loc)
    d = (Vector(target) - Vector(loc)).normalized()
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()


# ==============================================================================
# STAGE B (v4.0.0) 4 SQUADMATE ACTING CLIPS (VN ONLY: 14 -> 18 CLIPS)
# ==============================================================================

def bake_4_stage_b_acting_clips(rig, cal):
    """
    Append 4 smooth cinematic Stage B acting clips onto VN 53-bone Skeleton3D
    while strictly preserving all 14 legacy clips and HAND_R_ALIGN_QUAT contract:
      15. sit_truck_ride      (seated on truck bench holding rifle across lap + subtle ride sway)
      16. radio_check         (crouched/seated, left hand holding PRC-25 handset to left ear/jaw)
      17. treat_wounded_kneel (kneeling forward with both hands applying bandage wrap)
      18. write_notebook      (kneeling/seated looking down, left holds notebook, right writes gently)
    """
    bpy.context.scene.render.fps = 24

    # 15. sit_truck_ride (frames 1..33, 1.33s seamless loop)
    def anim_sit_truck_ride(f):
        t = (f - 1) / 32.0
        sway = math.sin(t * math.tau)
        bump = math.sin(t * math.tau * 2.0 + 0.4) * 0.011
        bsc.set_pelvis_offset(rig, (sway * 0.008, -0.02, -0.40 + bump))
        bsc.rotate_bone_armature_axis(rig, "pelvis", (-4.0, sway * 2.2, -4.0))
        bsc.rotate_bone_armature_axis(rig, "spine_01", (-5.0 + bump * 80.0, -sway * 1.4, -3.0))
        bsc.rotate_bone_armature_axis(rig, "spine_02", (-4.0, -sway * 1.2, -2.0))
        bsc.rotate_bone_armature_axis(rig, "head", (8.0 + bump * 60.0, sway * 1.5, 6.0 + sway * 6.5))
        # Seated knees at ~90 deg resting boots solidly on truck bed floor
        bsc.rotate_bone_armature_axis(rig, "thigh_l", (86.0, 0.0, 10.0))
        bsc.rotate_bone_armature_axis(rig, "calf_l", (-84.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "foot_l", (4.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "thigh_r", (86.0, 0.0, -10.0))
        bsc.rotate_bone_armature_axis(rig, "calf_r", (-84.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "foot_r", (4.0, 0.0, 0.0))
        # Both hands cradle mounted rifle relaxed diagonally across lap with HAND_R_ALIGN_QUAT intact
        v39.apply_2hand_rifle_ik(
            rig, cal,
            r_offset_from_sh_r=(-0.02, 0.23, -0.28 + bump * 0.7),
            barrel_fwd=(-0.54 + sway * 0.03, 0.80, 0.16 + bump * 1.0),
            wpn_up=(0.14, 0.0, 0.99),
        )
    v39.build_action_smooth(rig, "sit_truck_ride", anim_sit_truck_ride, [1, 9, 17, 25, 33])

    # 16. radio_check (frames 1..33, 1.33s seamless loop: left hand holds PRC-25 handset to left ear/jaw!)
    def anim_radio_check(f):
        t = (f - 1) / 32.0
        s = math.sin(t * math.tau)
        nod = math.sin(t * math.tau * 2.0) * 2.2
        bsc.set_pelvis_offset(rig, (0.0, -0.04, -0.36 + s * 0.005))
        bsc.rotate_bone_armature_axis(rig, "pelvis", (-10.0, 0.0, -8.0))
        bsc.rotate_bone_armature_axis(rig, "spine_01", (-6.0, -2.0, -4.0))
        bsc.rotate_bone_armature_axis(rig, "spine_02", (-5.0 + s * 1.0, -2.0, -2.0))
        bsc.rotate_bone_armature_axis(rig, "head", (12.0 + nod, -6.0, 10.0 + s * 2.5))
        # Low crouched / bench-ready stance
        bsc.rotate_bone_armature_axis(rig, "thigh_l", (78.0, 0.0, 11.0))
        bsc.rotate_bone_armature_axis(rig, "calf_l", (-84.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "foot_l", (10.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "thigh_r", (72.0, 0.0, -10.0))
        bsc.rotate_bone_armature_axis(rig, "calf_r", (-82.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "foot_r", (12.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "clavicle_r", (0.0, 0.0, 6.0))
        bsc.rotate_bone_armature_axis(rig, "clavicle_l", (4.0, 0.0, -12.0))
        bpy.context.view_layer.update()

        sh_r = rig.pose.bones["upperarm_r"].head.copy()
        sh_l = rig.pose.bones["upperarm_l"].head.copy()
        hd = rig.pose.bones["head"].head.copy()

        # Right arm rests rifle securely across right thigh/lap
        wr_target = sh_r + Vector((-0.02, 0.22, -0.25 + s * 0.006))
        R_wpn = v39.weapon_rot_from_aim((-0.24, 0.86, -0.44), (0.0, 0.0, 1.0))
        ha_r_rot = R_wpn @ v39.HAND_R_ALIGN_INV
        pole_r = sh_r + Vector((0.30, -0.10, -0.28))
        v39.solve_anchored_arm_ik(rig, "r", wr_target, pole_r, ha_r_rot, cal)
        v39.curl_ai_fingers_anatomical(rig, "r", "rifle_r")

        # Left hand positioned cleanly beside left ear/jaw (below pith helmet brim!) holding PRC-25 handset
        wl_target = hd + Vector((-0.140, 0.072, -0.072 + s * 0.007))
        l_fwd = Vector((0.40, 0.62, 0.67)).normalized()
        l_palm = Vector((0.90, -0.28, -0.33)).normalized()
        ha_l_rot = v39.hand_rot_from_anat("l", l_fwd, l_palm, cal)
        pole_l = sh_l + Vector((-0.24, 0.14, -0.34))
        v39.solve_anchored_arm_ik(rig, "l", wl_target, pole_l, ha_l_rot, cal)
        v39.curl_ai_fingers_anatomical(rig, "l", "mag_l")
    v39.build_action_smooth(rig, "radio_check", anim_radio_check, [1, 9, 17, 25, 33])

    # 17. treat_wounded_kneel (frames 1..33, 1.33s seamless loop: DUNG-33 kneeling forward bandaging comrade!)
    def anim_treat_wounded(f):
        t = (f - 1) / 32.0
        ang = t * math.tau
        s = math.sin(ang)
        c = math.cos(ang)
        bsc.set_pelvis_offset(rig, (0.0, 0.04, -0.44 + s * 0.006))
        bsc.rotate_bone_armature_axis(rig, "pelvis", (-16.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "spine_01", (-12.0 + s * 1.5, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "spine_02", (-14.0 + s * 1.5, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "neck_01", (-8.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "head", (-16.0, 0.0, s * 4.5))
        # Left foot planted forward, right knee resting low on ground
        bsc.rotate_bone_armature_axis(rig, "thigh_l", (74.0, 0.0, 12.0))
        bsc.rotate_bone_armature_axis(rig, "calf_l", (-86.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "foot_l", (14.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "thigh_r", (-10.0, 0.0, -8.0))
        bsc.rotate_bone_armature_axis(rig, "calf_r", (-94.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "foot_r", (58.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "clavicle_r", (-4.0, 0.0, 12.0))
        bsc.rotate_bone_armature_axis(rig, "clavicle_l", (-4.0, 0.0, -12.0))
        bpy.context.view_layer.update()

        sh_r = rig.pose.bones["upperarm_r"].head.copy()
        sh_l = rig.pose.bones["upperarm_l"].head.copy()
        sh_mid = (sh_r + sh_l) * 0.5
        work_ctr = sh_mid + Vector((0.0, 0.27, -0.25))

        # Right hand wraps bandage cleanly around wounded arm with natural flexed elbow (no wrist collision!)
        wr_target = work_ctr + Vector((0.105 + 0.036 * c, 0.032 * s, 0.028 * math.sin(ang + 0.8)))
        r_fwd = Vector((-0.36, 0.82, -0.44)).normalized()
        r_palm = Vector((-0.74, -0.18, -0.64)).normalized()
        ha_r_rot = v39.hand_rot_from_anat("r", r_fwd, r_palm, cal)
        pole_r = sh_r + Vector((0.36, -0.06, -0.22))
        v39.solve_anchored_arm_ik(rig, "r", wr_target, pole_r, ha_r_rot, cal)
        v39.curl_ai_fingers_anatomical(rig, "r", "mag_l")

        # Left hand steadies wounded limb & pulls bandage snug cleanly separated on left side
        wl_target = work_ctr + Vector((-0.105 - 0.016 * c, -0.014 * s, -0.016))
        l_fwd = Vector((0.38, 0.82, -0.42)).normalized()
        l_palm = Vector((0.76, -0.14, 0.63)).normalized()
        ha_l_rot = v39.hand_rot_from_anat("l", l_fwd, l_palm, cal)
        pole_l = sh_l + Vector((-0.36, -0.06, -0.22))
        v39.solve_anchored_arm_ik(rig, "l", wl_target, pole_l, ha_l_rot, cal)
        v39.curl_ai_fingers_anatomical(rig, "l", "cradle_l")
    v39.build_action_smooth(rig, "treat_wounded_kneel", anim_treat_wounded, [1, 9, 17, 25, 33])

    # 18. write_notebook (frames 1..33, 1.33s seamless loop: left cradles notebook, right writes gently!)
    def anim_write_notebook(f):
        t = (f - 1) / 32.0
        ang = t * math.tau
        sweep = math.sin(ang)
        micro = math.sin(ang * 4.0) * 0.008
        br = math.sin(ang) * 0.005
        bsc.set_pelvis_offset(rig, (0.0, 0.02, -0.43 + br))
        bsc.rotate_bone_armature_axis(rig, "pelvis", (-14.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "spine_01", (-10.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "spine_02", (-10.0 + br * 140.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "neck_01", (-8.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "head", (-22.0, 0.0, -3.0 + sweep * 2.5))
        bsc.rotate_bone_armature_axis(rig, "thigh_l", (76.0, 0.0, 10.0))
        bsc.rotate_bone_armature_axis(rig, "calf_l", (-86.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "foot_l", (12.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "thigh_r", (-8.0, 0.0, -8.0))
        bsc.rotate_bone_armature_axis(rig, "calf_r", (-94.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "foot_r", (56.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "clavicle_r", (-4.0, 0.0, 10.0))
        bsc.rotate_bone_armature_axis(rig, "clavicle_l", (-4.0, 0.0, -10.0))
        bpy.context.view_layer.update()

        sh_r = rig.pose.bones["upperarm_r"].head.copy()
        sh_l = rig.pose.bones["upperarm_l"].head.copy()

        # Left hand holds open medic notebook steadily palm-up slightly left-of-center
        nb_pt = sh_l + Vector((0.100, 0.27, -0.22))
        l_fwd = Vector((0.24, 0.94, -0.22)).normalized()
        l_palm = Vector((0.06, -0.24, 0.97)).normalized()
        ha_l_rot = v39.hand_rot_from_anat("l", l_fwd, l_palm, cal)
        pole_l = sh_l + Vector((-0.30, -0.02, -0.26))
        v39.solve_anchored_arm_ik(rig, "l", nb_pt, pole_l, ha_l_rot, cal)
        v39.curl_ai_fingers_anatomical(rig, "l", "relaxed")

        # Right hand positioned cleanly over right notebook page writing left-to-right (zero wrist overlap!)
        wr_target = nb_pt + Vector((0.165 + sweep * 0.032, 0.025 + micro, 0.044 - abs(micro) * 0.5))
        r_fwd = Vector((-0.58, 0.68, -0.45)).normalized()
        r_palm = Vector((-0.44, -0.24, -0.86)).normalized()
        ha_r_rot = v39.hand_rot_from_anat("r", r_fwd, r_palm, cal)
        pole_r = sh_r + Vector((0.34, -0.04, -0.24))
        v39.solve_anchored_arm_ik(rig, "r", wr_target, pole_r, ha_r_rot, cal)
        v39.curl_ai_fingers_anatomical(rig, "r", "rifle_r")
    v39.build_action_smooth(rig, "write_notebook", anim_write_notebook, [1, 9, 17, 25, 33])

    bsc.reset_pose(rig)


def render_character_previews(rig, faction, out_dir):
    os.makedirs(out_dir, exist_ok=True)
    for tr in rig.animation_data.nla_tracks:
        tr.mute = (tr.name != "aim_fire")
    bpy.context.scene.frame_set(1)
    bpy.context.view_layer.update()

    base_objs = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(WEAP_DIR, "akm_rifle.glb"))
    weap_objs = [o for o in bpy.data.objects if o not in base_objs]
    akm_root = next((o for o in weap_objs if o.parent is None), None)

    pb_hr = rig.pose.bones["hand_r"]
    pb_hl = rig.pose.bones["hand_l"]
    R_wpn_gd = pb_hr.matrix.to_3x3() @ v39.HAND_R_ALIGN_MAT
    M_b2g = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))
    wpn_rot_bl = R_wpn_gd @ M_b2g
    wpn_pos_bl = pb_hr.head + (R_wpn_gd @ Vector((0.0, 0.062, -0.055)))
    if akm_root:
        akm_root.matrix_world = Matrix.Translation(wpn_pos_bl) @ wpn_rot_bl.to_4x4() @ Matrix.Scale(0.92, 4)
    bpy.context.view_layer.update()

    forend_world = pb_hr.head + (R_wpn_gd @ v39.AKM_FOREND_IN_PIVOT)
    hl_mid = (pb_hl.head + rig.pose.bones["middle_01_l"].head) * 0.5
    err = (hl_mid - forend_world).length
    print(f"[CHAR_V3103_IK] faction={faction} aim_fire hand_l_forend_err={err:.4f}m (limit <=0.060m)")

    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 18
    sc.cycles.use_denoising = False
    sc.render.resolution_x = 768
    sc.render.resolution_y = 576
    w = bpy.data.worlds.new(f"PrevWorld_{faction}")
    w.use_nodes = True
    bg = w.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.36, 0.40, 0.44, 1.0)
        bg.inputs[1].default_value = 1.15
    sc.world = w

    cam_d = bpy.data.cameras.new(f"Cam_{faction}")
    cam_d.clip_start = 0.04
    cam = bpy.data.objects.new(f"Cam_{faction}", cam_d)
    sc.collection.objects.link(cam)
    sc.camera = cam

    l1_d = bpy.data.lights.new("KeySun", "SUN")
    l1_d.energy = 3.4
    l1 = bpy.data.objects.new("KeySun", l1_d)
    sc.collection.objects.link(l1)
    _aim_cam(l1, (1.8, 3.0, 3.8), (0, 0.2, 1.1))

    l2_d = bpy.data.lights.new("FillSun", "SUN")
    l2_d.energy = 1.3
    l2 = bpy.data.objects.new("FillSun", l2_d)
    sc.collection.objects.link(l2)
    _aim_cam(l2, (-2.5, 1.6, 1.8), (0, 0.2, 1.1))

    # 1. Full Front-3/4 Combat Aiming Shot (head-to-boots with AKM mounted!)
    cam_d.lens = 38.0
    _aim_cam(cam, (-0.95, 2.35, 1.12), (0.02, 0.08, 0.90))
    sc.render.filepath = os.path.join(out_dir, f"v3103_{faction}_full_aim.png")
    bpy.ops.render.render(write_still=True)

    # 2. Close-Up Helmet/Cap + 5-Pointed Star + Face/Eyes + Collar/Krama + Chest Rig!
    for o in weap_objs:
        bpy.data.objects.remove(o, do_unlink=True)
    for tr in rig.animation_data.nla_tracks:
        tr.mute = True
    bsc.reset_pose(rig)
    bpy.context.view_layer.update()

    cam_d.lens = 52.0
    _aim_cam(cam, (0.32, 1.15, 1.56), (0.0, 0.05, 1.44))
    sc.render.filepath = os.path.join(out_dir, f"v3103_{faction}_closeup_face_chest.png")
    bpy.ops.render.render(write_still=True)

    # 3. Full Head-to-Boots Standing Front Shot (proves boots, tunic hem, belt, dust, trousers!)
    cam_d.lens = 38.0
    _aim_cam(cam, (0.70, 2.45, 0.98), (0.0, 0.02, 0.88))
    sc.render.filepath = os.path.join(out_dir, f"v3103_{faction}_front_full.png")
    bpy.ops.render.render(write_still=True)

    # 4. Stage B Acting Clips Preview (VN only: sit_truck_ride, radio_check, treat_wounded_kneel, write_notebook)
    if faction == "vn":
        acting_shots = [
            ("sit_truck_ride", 9, (-0.95, 1.95, 1.05), (0.0, 0.15, 0.72)),
            ("radio_check", 10, (-0.90, 1.85, 1.08), (0.0, 0.10, 0.78)),
            ("treat_wounded_kneel", 17, (1.05, 1.75, 0.98), (0.0, 0.20, 0.58)),
            ("write_notebook", 19, (0.85, 1.60, 0.96), (0.0, 0.22, 0.62)),
        ]
        cam_d.lens = 40.0
        for clip_name, fr_num, cloc, ctgt in acting_shots:
            if any(tr.name == clip_name for tr in rig.animation_data.nla_tracks):
                for tr in rig.animation_data.nla_tracks:
                    tr.mute = (tr.name != clip_name)
                bpy.context.scene.frame_set(fr_num)
                bpy.context.view_layer.update()
                _aim_cam(cam, cloc, ctgt)
                sc.render.filepath = os.path.join(out_dir, f"v40_vn_{clip_name}.png")
                bpy.ops.render.render(write_still=True)
    return err


def build_and_export_hd_character(faction, out_filename, preview_dir=None):
    bsc.clean_scene()
    rig, human = bsc.create_mpfb_sea_male(target_height=1.70, decimate_ratio=0.25)
    rig.name = "VN_Soldier_Rig" if faction == "vn" else "KR_Enemy_Rig"
    human.name = "SoldierBodyMesh"

    cuff_dist = prepare_body_mesh_and_atlas(rig, human, faction=faction)
    if faction == "vn":
        attach_vn_hd_equipment(rig, human, cuff_dist)
    else:
        attach_kr_hd_equipment(rig, human, cuff_dist)

    cal = v39.measure_char_arm_cal(rig)
    v39.bake_14_upgraded_animations(rig, cal)
    if faction == "vn":
        bake_4_stage_b_acting_clips(rig, cal)

    for tr in rig.animation_data.nla_tracks:
        tr.mute = False
    bsc.reset_pose(rig)
    bpy.context.scene.frame_set(1)

    for col in (bpy.data.images, bpy.data.materials, bpy.data.meshes):
        for item in list(col):
            if item.users == 0:
                col.remove(item)

    out_path = os.path.join(CHAR_OUT_DIR, out_filename)
    os.makedirs(CHAR_OUT_DIR, exist_ok=True)
    export_kwargs = dict(
        filepath=out_path,
        export_format="GLB",
        use_selection=False,
        export_yup=True,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_bake_animation=True,
        export_frame_step=2,
        export_image_format="AUTO",
        export_jpeg_quality=88,
    )
    try:
        bpy.ops.export_scene.gltf(**export_kwargs, export_optimize_animation_size=True)
    except TypeError:
        bpy.ops.export_scene.gltf(**export_kwargs)

    n_polys = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH")
    n_mats = len([m for m in bpy.data.materials if m.users > 0])
    n_anims = len(rig.animation_data.nla_tracks)
    size_kb = os.path.getsize(out_path) / 1024.0
    print(f"[CHAR_V3103_OK] {out_filename}: {size_kb:.1f} KB polys={n_polys} mats={n_mats} bones={len(rig.data.bones)} anims={n_anims}")

    ik_err = None
    if preview_dir:
        ik_err = render_character_previews(rig, faction, preview_dir)
    return out_path, ik_err


def build_all_v3103_characters(preview_dir=None):
    p_vn, e_vn = build_and_export_hd_character("vn", "soldier_vn_body.glb", preview_dir=preview_dir)
    p_kr, e_kr = build_and_export_hd_character("kr", "enemy_kr_body.glb", preview_dir=preview_dir)
    return (p_vn, e_vn), (p_kr, e_kr)


if __name__ == "__main__":
    prev = os.environ.get("CTTN77_CHAR_PREVIEW_DIR", "")
    fac = os.environ.get("CTTN77_CHAR_FACTION", "").strip().lower()
    prev_arg = prev if prev else None
    if fac == "vn":
        build_and_export_hd_character("vn", "soldier_vn_body.glb", preview_dir=prev_arg)
    elif fac == "kr":
        build_and_export_hd_character("kr", "enemy_kr_body.glb", preview_dir=prev_arg)
    else:
        build_all_v3103_characters(preview_dir=prev_arg)
