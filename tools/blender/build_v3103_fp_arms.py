"""
Dedicated v3.10.3 Rich Right-Hand Animated & HD Detailed FP Arms Builder (fp_arms.glb).
Department 2: art-blender-lead.

Preserves 100% of frozen contracts:
  - Exact 53-bone MPFB2 anatomical Skeleton3D (upperarm/lowerarm/hand + all 30 finger bones animated).
  - Exact 28 AnimationPlayer clips (24 fps, NLA_TRACKS):
      16 Legacy clips:
        hold_akm, hold_rpd, hold_b41, hold_m79, hold_k54, idle_hold,
        reload_akm, reload_rpd, reload_b41, reload_m79, reload_k54, reload_rifle,
        fire_recoil, grenade_throw, bandage_wrap, sprint_low
      12 v3.8.0 MilSim clips:
        reload_akm_tac, reload_k54_tac,
        draw_akm, draw_rpd, draw_b41, draw_m79, draw_k54,
        inspect_akm, inspect_rpd, inspect_b41, inspect_m79, inspect_k54
  - Strict human ROM finger limits + calibrated thumbs (zero sideways kink) + zero wristwatch.

v3.10.3 Upgrades:
  - 512x512 3D-driven close-up FP skin PBR (tanned SEA skin, knuckle crease shading, finger-joint
    tonal variation, dorsal tendon/vein hints, lighter palm, subtle fingernails, matte roughness
    0.72..0.80 lossless PNG, micro-pore & crease normal lossless PNG).
  - 512x512 woven K74 To Chau olive twill rolled sleeve & cuff (albedo JPEG + lossless PNG
    weave normal & roughness 0.88..0.93).
  - TRUE DYNAMIC RIGHT-HAND ANIMATION across ALL 5 weapons (eliminates stiff right hand glued to grip):
      * reload_akm & reload_rifle: cant + trigger discipline -> mag bump -> HERO right-hand release
        to grasp & pull right-side AKM BoltCarrier charging handle (-0.085m) -> snap release -> re-grip!
      * reload_akm_tac: cant + straight trigger finger + mag lock impulse + thumb selector check.
      * reload_rpd: right hand releases grip to flip open TopCover -> steadies receiver while left
        swaps 100-rd drum -> right hand reaches over to SLAM TopCover shut -> drops to rack RPD
        right-side charging handle (-0.085m) -> re-grip!
      * reload_k54 & reload_k54_tac: sharp inward cant & muzzle-up pitch as right thumb presses
        magazine release button -> mag-seat wrist kick -> dynamic brace/slide-release rotation!
      * reload_m79: right hand slides forward-up as right thumb pushes top-tang break-barrel latch
        lever -> sharp 28 deg wrist break downward -> forceful upward wrist flick snapping barrel shut!
      * reload_b41: right hand shifts/lowers off shoulder with trigger discipline -> warhead lock
        impulse -> shifts to rear tang to cock external B41 hammer with right thumb -> re-grip!
      * inspect_rpd: fixes QA-V38-RPD-INSP by routing left palm cleanly underneath bottom of drum
        (>4.5cm clear below carrying wire loop at prog 0.45)!
      * inspect_akm..k54, draw_*, fire_recoil, sprint_low: dynamic right-wrist motion + real
        straight-index trigger-finger discipline!
"""

import math
import os
import sys
import tempfile
import bpy
import bmesh
import numpy as np
from mathutils import Vector, Matrix, Quaternion, Euler

PROJECT_ROOT = r"C:\ChienTruongTayNam77_FPS"
WEAP_OUT_DIR = os.path.join(PROJECT_ROOT, "assets", "models", "weapons")
TEX_TMP_DIR = os.path.join(tempfile.gettempdir(), "cttn77_v3103_fp_arms")

sys.path.insert(0, os.path.join(PROJECT_ROOT, "tools", "blender"))
import build_v3_skeletal_characters as bsc
import build_v38_fp_arms as v38
import build_v3103_hd_characters as hdc


# ==============================================================================
# HD 512px CLOSE-UP FP SKIN (3D-DRIVEN HAND ANATOMY) & K74 WOVEN SLEEVE PBR
# ==============================================================================

def _rasterize_fp_hands_uv(mesh_obj, rig, res=512):
    """Rasterize FP hands mesh UVs into 3D position, normal, bone weights & wrist-axis distance."""
    me = mesh_obj.data
    uv_layer = me.uv_layers.active
    assert uv_layer is not None, "FP hands mesh missing UVMap!"

    n_v = len(me.vertices)
    v_co = np.empty((n_v, 3), dtype=np.float32)
    v_no = np.empty((n_v, 3), dtype=np.float32)
    me.vertices.foreach_get("co", v_co.ravel())
    me.vertices.foreach_get("normal", v_no.ravel())

    vg_map = {vg.index: vg.name for vg in mesh_obj.vertex_groups}
    # Compute smooth per-vertex knuckle/joint weights so dorsal knuckles & PIP/DIP creases shade cleanly!
    v_finger_seg = np.zeros((n_v, 3), dtype=np.float32)  # [01, 02, 03]
    v_hand = np.zeros(n_v, dtype=np.float32)
    for vi, v in enumerate(me.vertices):
        for g in v.groups:
            bn = vg_map.get(g.group, "")
            if bn in ("hand_l", "hand_r"):
                v_hand[vi] += g.weight
            elif "_01_" in bn:
                v_finger_seg[vi, 0] += g.weight
            elif "_02_" in bn:
                v_finger_seg[vi, 1] += g.weight
            elif "_03_" in bn:
                v_finger_seg[vi, 2] += g.weight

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
    seg_w = np.zeros((res, res, 3), dtype=np.float32)
    valid = np.zeros((res, res), dtype=bool)

    sc = float(res - 1)
    for (i0, i1, i2), ((u0, v0), (u1, v1), (u2, v2)) in zip(tris_vi, tris_uv):
        x0, y0 = u0 * sc, v0 * sc
        x1, y1 = u1 * sc, v1 * sc
        x2, y2 = u2 * sc, v2 * sc
        denom = (y1 - y2) * (x0 - x2) + (x2 - x1) * (y0 - y2)
        if abs(denom) < 1e-7:
            continue
        inv_d = 1.0 / denom
        mn_x = max(0, int(math.floor(min(x0, x1, x2))))
        mx_x = min(res - 1, int(math.ceil(max(x0, x1, x2))))
        mn_y = max(0, int(math.floor(min(y0, y1, y2))))
        mx_y = min(res - 1, int(math.ceil(max(y0, y1, y2))))
        if mn_x > mx_x or mn_y > mx_y:
            continue
        xs = np.arange(mn_x, mx_x + 1, dtype=np.float32)[None, :]
        ys = np.arange(mn_y, mx_y + 1, dtype=np.float32)[:, None]
        w0 = ((y1 - y2) * (xs - x2) + (x2 - x1) * (ys - y2)) * inv_d
        w1 = ((y2 - y0) * (xs - x2) + (x0 - x2) * (ys - y2)) * inv_d
        w2 = 1.0 - w0 - w1
        mask = (w0 >= -0.002) & (w1 >= -0.002) & (w2 >= -0.002)
        if not np.any(mask):
            continue
        mw0, mw1, mw2 = w0[mask], w1[mask], w2[mask]
        pos[mn_y:mx_y + 1, mn_x:mx_x + 1][mask] = mw0[:, None] * v_co[i0] + mw1[:, None] * v_co[i1] + mw2[:, None] * v_co[i2]
        nrm[mn_y:mx_y + 1, mn_x:mx_x + 1][mask] = mw0[:, None] * v_no[i0] + mw1[:, None] * v_no[i1] + mw2[:, None] * v_no[i2]
        hand_w[mn_y:mx_y + 1, mn_x:mx_x + 1][mask] = mw0 * v_hand[i0] + mw1 * v_hand[i1] + mw2 * v_hand[i2]
        seg_w[mn_y:mx_y + 1, mn_x:mx_x + 1][mask] = mw0[:, None] * v_finger_seg[i0] + mw1[:, None] * v_finger_seg[i1] + mw2[:, None] * v_finger_seg[i2]
        valid[mn_y:mx_y + 1, mn_x:mx_x + 1][mask] = True

    # 8-iteration UV edge dilation
    dil = valid.copy()
    for _ in range(8):
        inv = ~dil
        if not np.any(inv):
            break
        u = np.roll(dil, 1, 0)
        d = np.roll(dil, -1, 0)
        l = np.roll(dil, 1, 1)
        r = np.roll(dil, -1, 1)
        cnt = u.astype(np.float32) + d.astype(np.float32) + l.astype(np.float32) + r.astype(np.float32)
        fill = inv & (cnt > 0.5)
        if not np.any(fill):
            break
        cs = np.where(fill, cnt, 1.0)
        for fld in (pos, nrm, seg_w):
            acc = (
                np.roll(fld, 1, 0) * u[:, :, None] + np.roll(fld, -1, 0) * d[:, :, None]
                + np.roll(fld, 1, 1) * l[:, :, None] + np.roll(fld, -1, 1) * r[:, :, None]
            )
            fld[fill] = acc[fill] / cs[fill, None]
        acc_h = np.roll(hand_w, 1, 0) * u + np.roll(hand_w, -1, 0) * d + np.roll(hand_w, 1, 1) * l + np.roll(hand_w, -1, 1) * r
        hand_w[fill] = acc_h[fill] / cs[fill]
        dil |= fill

    nrm /= np.sqrt(np.sum(nrm * nrm, axis=2, keepdims=True) + 1e-8)
    return pos, nrm, hand_w, seg_w


def make_hd_fp_skin_material(human, rig):
    """
    Generate 512x512 3D-driven close-up FP Hands skin PBR:
      - Warm tanned SEA combat skin (#A87654) with realistic knuckle crease shading,
        finger-joint transitions (MCP/PIP/DIP), subtle dorsal hand tendons & veins,
        lighter palm tone, subtle field dust/oil on fingers, matte roughness 0.72..0.80,
        and crisp micro-pore + crease normal map (lossless PNG)!
    """
    sz = 512
    pos, nrm3, hand_w, seg_w = _rasterize_fp_hands_uv(human, rig, res=sz)

    # Measure key 3D joint positions on BOTH hands (knuckles, wrists, fingertips)
    knuckle_pts = []
    pip_pts = []
    tip_pts = []
    wrist_pts = []
    for side in ("r", "l"):
        wrist_pts.append(np.array(rig.data.bones[f"hand_{side}"].head_local, dtype=np.float32))
        for fn in ("index", "middle", "ring", "pinky"):
            knuckle_pts.append(np.array(rig.data.bones[f"{fn}_01_{side}"].head_local, dtype=np.float32))
            pip_pts.append(np.array(rig.data.bones[f"{fn}_02_{side}"].head_local, dtype=np.float32))
            tip_pts.append(np.array(rig.data.bones[f"{fn}_03_{side}"].tail_local, dtype=np.float32))
        pip_pts.append(np.array(rig.data.bones[f"thumb_02_{side}"].head_local, dtype=np.float32))
        tip_pts.append(np.array(rig.data.bones[f"thumb_03_{side}"].tail_local, dtype=np.float32))

    # Build smooth Gaussian proximity maps to MCP knuckles, PIP joints & fingertips!
    mcp_m = np.zeros((sz, sz), dtype=np.float32)
    for pt in knuckle_pts:
        d2 = np.sum((pos - pt[None, None, :]) ** 2, axis=2)
        mcp_m = np.maximum(mcp_m, np.exp(-d2 / (0.0115 ** 2)))

    pip_m = np.zeros((sz, sz), dtype=np.float32)
    for pt in pip_pts:
        d2 = np.sum((pos - pt[None, None, :]) ** 2, axis=2)
        pip_m = np.maximum(pip_m, np.exp(-d2 / (0.0085 ** 2)))

    tip_m = np.zeros((sz, sz), dtype=np.float32)
    for pt in tip_pts:
        d2 = np.sum((pos - pt[None, None, :]) ** 2, axis=2)
        tip_m = np.maximum(tip_m, np.exp(-d2 / (0.0082 ** 2)))

    # Dorsal vs palmar orientation in MPFB2 A-pose rest space:
    # In rest pose after 180-deg Z rot: arms extend +X/-X and slightly forward; dorsal hand faces +Z/+Y, palm faces -Z!
    dorsal = hdc._smoothstep(-0.15, 0.55, nrm3[:, :, 2])
    palmar = hdc._smoothstep(-0.15, 0.55, -nrm3[:, :, 2])

    # Multi-scale organic skin noise & fine pores
    n_mac = hdc._fbm_2d(sz, sz, (64, 32, 16), (0.50, 0.30, 0.20), seed=31031)
    n_med = hdc._fbm_2d(sz, sz, (16, 8), (0.55, 0.45), seed=31032)
    n_pore = hdc._fbm_2d(sz, sz, (4, 2), (0.65, 0.35), seed=31033)

    # Subtle dorsal hand extensor tendons / vein ridges running along back of hand
    uu, vv = np.meshgrid(np.linspace(0.0, 1.0, sz, dtype=np.float32), np.linspace(0.0, 1.0, sz, dtype=np.float32))
    tendon_wave = np.sin((pos[:, :, 1] * 260.0 + pos[:, :, 0] * 45.0) + n_mac * 2.5) * 0.5 + 0.5
    dorsal_hand = hand_w * dorsal
    tendon_m = dorsal_hand * np.power(tendon_wave, 2.5)
    vein_line = dorsal_hand * np.exp(-(((np.sin(pos[:, :, 1] * 140.0 + n_mac * 5.0)) / 0.18) ** 2))

    # Finger joint crease wrinkles (fine perpendicular micro-grooves on MCP & PIP dorsal skin)
    crease_wave = np.sin(pos[:, :, 0] * 520.0 + pos[:, :, 1] * 360.0) * 0.5 + 0.5
    knuckle_crease = (mcp_m * 0.75 + pip_m * 0.90) * dorsal * crease_wave

    # Warm tanned SEA combat skin palette (zero plastic sheen, zero blotches!)
    base_skin = hdc._srgb_hex("#AA7855")
    warm_hi = hdc._srgb_hex("#C2906C")      # Sunlit dorsal knuckles & tendons
    red_knuckle = hdc._srgb_hex("#986048")  # Warm vascular tint over MCP/PIP joints
    palm_col = hdc._srgb_hex("#BA8E6E")     # Slightly lighter/warmer inner palm & pads
    vein_col = hdc._srgb_hex("#6C7062")     # Subtle cool sub-dermal dorsal vein hint
    nail_col = hdc._srgb_hex("#C7A38E")     # Natural matte keratin fingernail bed
    grime_col = hdc._srgb_hex("#6E543E")    # Subtle combat dust / gun oil in creases

    rgb = (
        base_skin[None, None, :]
        + (warm_hi - base_skin)[None, None, :] * ((n_mac - 0.44) * 0.50 + tendon_m * 0.44 + dorsal * 0.14)[:, :, None]
        + (palm_col - base_skin)[None, None, :] * (palmar * (hand_w + seg_w[:, :, 0] + seg_w[:, :, 1]) * 0.58)[:, :, None]
    )
    # Vascular warmth over knuckles & finger joints (richer close-up anatomical depth!)
    joint_warm = np.clip(mcp_m * 0.72 + pip_m * 0.65, 0.0, 0.85) * dorsal
    rgb = rgb * (1.0 - joint_warm[:, :, None] * 0.44) + red_knuckle[None, None, :] * (joint_warm[:, :, None] * 0.44)

    # Tasteful sub-dermal dorsal vein hint on back of hand
    rgb = rgb * (1.0 - vein_line[:, :, None] * 0.20) + vein_col[None, None, :] * (vein_line[:, :, None] * 0.20)

    # Subtle dorsal fingernail hint at distal finger tips
    nail_m = tip_m * dorsal * hdc._smoothstep(0.35, 0.75, seg_w[:, :, 2])
    rgb = rgb * (1.0 - nail_m[:, :, None] * 0.65) + nail_col[None, None, :] * (nail_m[:, :, None] * 0.65)

    # Crease AO & subtle combat dust/grime on knuckle folds & inter-finger crevices
    crease_ao = np.clip(knuckle_crease * 0.34 + (1.0 - n_med) * 0.11, 0.0, 0.40)
    rgb = rgb * (1.0 - crease_ao[:, :, None]) + grime_col[None, None, :] * (crease_ao[:, :, None] * 0.60)
    # Subtle natural skin grain
    rgb *= (0.95 + 0.10 * n_pore[:, :, None])

    # Art Bible matte outdoor combat skin roughness STRICTLY in [0.72, 0.80]
    rgh = np.clip(0.76 + (n_med - 0.5) * 0.05 + knuckle_crease * 0.03 - nail_m * 0.04, 0.72, 0.80)

    # Crisp close-up normal heightfield: micro-pores + knuckle wrinkles + dorsal tendons + nail ridge
    hgt = (n_pore - 0.5) * 0.28 + (n_med - 0.5) * 0.20 + tendon_m * 0.45 - knuckle_crease * 0.62 + nail_m * 0.26
    nrm = hdc._height_to_normal(hgt, strength=2.25)

    im_a = hdc._save_and_pack_image("fp_skin_v3103_albedo", np.clip(rgb, 0.0, 1.0), "sRGB", "JPEG", 90)
    im_n = hdc._save_and_pack_image("fp_skin_v3103_normal", nrm, "Non-Color", "PNG")
    im_r = hdc._save_and_pack_image("fp_skin_v3103_roughness", rgh, "Non-Color", "PNG")
    return hdc.make_packed_pbr_mat("FP_Skin_SEA_HD", im_a, im_n, im_r, metallic=0.0, rough=0.76, nrm_str=0.76)


def make_hd_fp_sleeve_material(mat_name, tint_hex="#506040", dark_hex="#39462D", rough_mid=0.90, seed=31041):
    """512px Albedo JPEG + 256px tileable lossless PNG twill weave Normal & Roughness (keeps fp_arms.glb <= 1.85 MB!)."""
    sz = 512
    n_mac = hdc._fbm_2d(sz, sz, (64, 32, 16), (0.50, 0.30, 0.20), seed=seed)
    n_fin = hdc._fbm_2d(sz, sz, (16, 8), (0.60, 0.40), seed=seed + 17)
    uu, vv = np.meshgrid(np.linspace(0.0, 1.0, sz, dtype=np.float32), np.linspace(0.0, 1.0, sz, dtype=np.float32))

    # Crisp 2/2 diagonal military cotton twill weave + subtle stitched seam lines
    tw1 = np.sin((uu * 72.0 + vv * 72.0) * math.tau) * 0.5 + 0.5
    tw2 = np.sin((uu * 36.0 - vv * 36.0) * math.tau) * 0.5 + 0.5
    twill = tw1 * 0.65 + tw2 * 0.35
    seam = np.exp(-(((np.abs(vv - 0.14)) / 0.008) ** 2)) + np.exp(-(((np.abs(vv - 0.86)) / 0.008) ** 2))
    seam = np.clip(seam, 0.0, 1.0)

    base = hdc._srgb_hex(tint_hex)
    dark = hdc._srgb_hex(dark_hex)
    hi = np.clip(base * 1.18, 0.0, 1.0)
    rgb = (
        base[None, None, :]
        + (hi - base)[None, None, :] * ((n_mac - 0.45) * 0.48 + (twill - 0.5) * 0.26)[:, :, None]
        + (dark - base)[None, None, :] * ((0.5 - n_fin) * 0.25 + seam * 0.35)[:, :, None]
    )
    hgt_256 = hdc._downsample_2x(twill * 0.52 + (n_mac - 0.5) * 0.22 - seam * 0.52)
    nrm_256 = hdc._height_to_normal(hgt_256, strength=2.35)
    rgh_256 = np.clip(hdc._downsample_2x(rough_mid + (n_fin - 0.5) * 0.045 + (0.5 - twill) * 0.02), 0.88, 0.93)

    tag = mat_name.lower()
    im_a = hdc._save_and_pack_image(f"{tag}_albedo", np.clip(rgb, 0.0, 1.0), "sRGB", "JPEG", 88)
    im_n = hdc._save_and_pack_image(f"{tag}_normal", nrm_256, "Non-Color", "PNG")
    im_r = hdc._save_and_pack_image(f"{tag}_roughness", rgh_256, "Non-Color", "PNG")
    return hdc.make_packed_pbr_mat(mat_name, im_a, im_n, im_r, metallic=0.0, rough=rough_mid, nrm_str=0.82, uv_scale=(3.2, 3.2, 3.2))


# ==============================================================================
# BUILD FP ARMS RIG & MESHES (UPGRADED HD PBR + ZERO WRISTWATCH)
# ==============================================================================

def build_hd_arms_rig_and_meshes():
    bsc.clean_scene()
    rig, human = bsc.create_mpfb_sea_male(target_height=1.72, decimate_ratio=0.58)
    rig.name = "FP_Arms_Rig"
    human.name = "FP_HandsMesh"

    # Keep ONLY arms + hands + all 30 finger meshes
    keep_bones = {
        "upperarm_l", "lowerarm_l", "hand_l",
        "upperarm_r", "lowerarm_r", "hand_r",
    }
    for side in ("l", "r"):
        for fn in ("thumb", "index", "middle", "ring", "pinky"):
            for seg in ("01", "02", "03"):
                keep_bones.add(f"{fn}_{seg}_{side}")

    vg_map = {vg.index: vg.name for vg in human.vertex_groups}
    ua_r_h = rig.data.bones["upperarm_r"].head_local.copy()
    ua_l_h = rig.data.bones["upperarm_l"].head_local.copy()
    keep_verts = set()
    for vi, v in enumerate(human.data.vertices):
        arm_w = sum(g.weight for g in v.groups if vg_map.get(g.group, "") in keep_bones)
        if arm_w >= 0.45:
            if v.co.x > 0.0 and v.co.x < ua_r_h.x - 0.015:
                continue
            if v.co.x < 0.0 and v.co.x > ua_l_h.x + 0.015:
                continue
            keep_verts.add(vi)

    bpy.ops.object.select_all(action="DESELECT")
    human.select_set(True)
    bpy.context.view_layer.objects.active = human
    bpy.ops.object.mode_set(mode="EDIT")
    bm = bmesh.from_edit_mesh(human.data)
    bm.verts.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.index not in keep_verts], context="VERTS")
    bmesh.update_edit_mesh(human.data)
    bpy.ops.object.mode_set(mode="OBJECT")
    human.data.validate(verbose=False)

    # Generate 512px 3D-driven HD SEA combat skin & woven K74 To Chau sleeve PBR (ZERO wristwatch!)
    mat_skin = make_hd_fp_skin_material(human, rig)
    mat_sleeve = make_hd_fp_sleeve_material("FP_ToChau_Sleeve_HD", "#506040", "#39462D", 0.90, seed=31041)
    human.data.materials.clear()
    human.data.materials.append(mat_skin)
    human.data.materials.append(mat_sleeve)

    # Planar bisection perpendicular to forearm at cuff_dist for razor-clean sleeve boundary
    wl = rig.data.bones["hand_l"].head_local.copy()
    wr = rig.data.bones["hand_r"].head_local.copy()
    el = rig.data.bones["lowerarm_l"].head_local.copy()
    er = rig.data.bones["lowerarm_r"].head_local.copy()
    dir_l = (el - wl).normalized()
    dir_r = (er - wr).normalized()
    cuff_dist = 0.092

    bpy.ops.object.select_all(action="DESELECT")
    human.select_set(True)
    bpy.context.view_layer.objects.active = human
    bpy.ops.object.mode_set(mode="EDIT")
    sbm = bmesh.from_edit_mesh(human.data)
    for w_pt, b_dir, x_sgn in ((wl, dir_l, -1.0), (wr, dir_r, 1.0)):
        plane_co = w_pt + b_dir * cuff_dist
        geom_side = [f for f in sbm.faces if f.calc_center_median().x * x_sgn > 0.0]
        geom_edges = list({e for f in geom_side for e in f.edges})
        geom_verts = list({v for f in geom_side for v in f.verts})
        if geom_side:
            bmesh.ops.bisect_plane(
                sbm,
                geom=geom_verts + geom_edges + geom_side,
                dist=0.0005,
                plane_co=plane_co,
                plane_no=b_dir,
            )
    bmesh.update_edit_mesh(human.data)
    bpy.ops.object.mode_set(mode="OBJECT")
    human.data.validate(verbose=False)
    vg_map = {vg.index: vg.name for vg in human.vertex_groups}

    for v in human.data.vertices:
        best_n, best_w = "", 0.0
        for g in v.groups:
            if g.weight > best_w:
                best_w = g.weight
                best_n = vg_map.get(g.group, "")
        if best_n in ("upperarm_l", "upperarm_r"):
            v.co += v.normal * 0.0075
        elif best_n == "lowerarm_l" and (v.co - wl).dot(dir_l) > cuff_dist - 0.001:
            v.co += v.normal * 0.0075
        elif best_n == "lowerarm_r" and (v.co - wr).dot(dir_r) > cuff_dist - 0.001:
            v.co += v.normal * 0.0075
    human.data.update()

    for poly in human.data.polygons:
        ctr = poly.center
        if ctr.x < 0.0:
            poly.material_index = 1 if (ctr - wl).dot(dir_l) >= cuff_dist else 0
        else:
            poly.material_index = 1 if (ctr - wr).dot(dir_r) >= cuff_dist else 0
        poly.use_smooth = True

    # Tailored rolled-cloth K74 olive cuff rings sharing mat_sleeve (saves ~250 KB texture budget!)
    for side, w_pt, b_dir, x_sgn in (("l", wl, dir_l, -1.0), ("r", wr, dir_r, 1.0)):
        ring_pts = [
            v.co.copy() for v in human.data.vertices
            if v.co.x * x_sgn > 0.0 and abs((v.co - w_pt).dot(b_dir) - cuff_dist) < 0.008
        ]
        if ring_pts:
            c_center = sum(ring_pts, Vector((0, 0, 0))) / len(ring_pts)
            r_fit = max((p - c_center).length for p in ring_pts) + 0.0035
        else:
            c_center = w_pt + b_dir * cuff_dist
            r_fit = 0.039
        c_pos = c_center + b_dir * 0.009
        c_rot = b_dir.to_track_quat("Z", "Y").to_euler()

        def _build_cuff(name, cp=c_pos, cr=c_rot, rf=r_fit):
            bpy.ops.mesh.primitive_cylinder_add(vertices=22, radius=rf, depth=0.046, location=cp, rotation=cr)
            o = bpy.context.active_object
            o.name = name
            bpy.ops.object.mode_set(mode="EDIT")
            cbm = bmesh.from_edit_mesh(o.data)
            bmesh.ops.bevel(cbm, geom=list(cbm.edges), offset=0.007, segments=2, affect="EDGES", clamp_overlap=True)
            bmesh.update_edit_mesh(o.data)
            bpy.ops.object.mode_set(mode="OBJECT")
            return o

        bsc.add_weighted_gear(rig, f"FP_SleeveCuff_{side.upper()}", _build_cuff, f"lowerarm_{side}", mat_sleeve)

    # Measure exact rest lengths & orientation calibration BEFORE shifting rig to weapon origin
    cal = v38.measure_rig_calibration(rig)

    # Shift rig + children cleanly so shoulders sit behind FPS weapon origin
    sh_mid = (rig.data.bones["upperarm_r"].head_local + rig.data.bones["upperarm_l"].head_local) * 0.5
    shift_vec = Vector((0.0, -0.22, -0.16)) - sh_mid
    rig_children = list(rig.children)
    for ch in rig_children:
        ch.parent = None
        ch.matrix_parent_inverse = Matrix.Identity(4)
    for obj in [rig] + rig_children:
        obj.location += shift_vec
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
    for ch in rig_children:
        ch.parent = rig
        ch.matrix_parent_inverse = Matrix.Identity(4)
        ch.location = (0.0, 0.0, 0.0)

    bpy.context.scene.render.fps = 24
    if not rig.animation_data:
        rig.animation_data_create()
    return rig, human, cal


# ==============================================================================
# NEW v3.10.3 RIGHT-HAND ANATOMICAL FINGER & THUMB PRESETS (STRICT ROM CLAMPED!)
# ==============================================================================

# Real MilSim Trigger-Finger Discipline (index straight along receiver wall; middle/ring/pinky firm on grip)
FINGERS_DISCIPLINE_R = {
    "index":  ( 4.0,  8.0,  6.0, -3.0),
    "middle": (54.0, 68.0, 34.0,  2.0),
    "ring":   (58.0, 70.0, 36.0,  0.0),
    "pinky":  (60.0, 68.0, 36.0, -3.0),
}

# M79 stock-wrist Trigger-Finger Discipline
FINGERS_M79_DISCIPLINE_R = {
    "index":  ( 4.0,  8.0,  6.0, -3.0),
    "middle": (48.0, 62.0, 30.0,  2.0),
    "ring":   (52.0, 64.0, 32.0,  0.0),
    "pinky":  (54.0, 62.0, 32.0, -3.0),
}

# Right hand gripping/hooking AKM or RPD charging handle knob (firm hooked pinch!)
FINGERS_HOOK_BOLT_R = {
    "index":  (46.0, 62.0, 34.0,  2.0),
    "middle": (50.0, 66.0, 36.0,  0.0),
    "ring":   (48.0, 58.0, 30.0, -1.0),
    "pinky":  (44.0, 54.0, 28.0, -2.0),
}
THUMB_HOOK_BOLT_R = (16.0, 20.0, 12.0, 22.0, 14.0)

# Right hand open/flat to flip open or slam shut RPD top feed cover, or during draw grip catch
FINGERS_SLAP_COVER_R = {
    "index":  (14.0, 18.0, 10.0,  4.0),
    "middle": (16.0, 20.0, 12.0,  1.0),
    "ring":   (18.0, 22.0, 12.0, -1.0),
    "pinky":  (20.0, 24.0, 14.0, -4.0),
}
THUMB_SLAP_COVER_R = (10.0, 8.0, 4.0, 12.0, 8.0)

# Right hand shifting grip to press K54 mag release / M79 top latch / B41 external hammer
FINGERS_LATCH_PRESS_R = {
    "index":  ( 3.0,  7.0,  5.0, -3.0),
    "middle": (46.0, 58.0, 30.0,  2.0),
    "ring":   (50.0, 60.0, 32.0,  0.0),
    "pinky":  (52.0, 58.0, 32.0, -2.0),
}
THUMB_PRESS_LATCH_R = (20.0, 32.0, 18.0, 20.0, 14.0)
THUMB_COCK_HAMMER_R = (28.0, 34.0, 18.0, 26.0, 20.0)


# ==============================================================================
# DUAL-HAND WAYPOINT EVALUATOR (ANIMATES BOTH RIGHT HAND & LEFT HAND!)
# ==============================================================================

def _eval_hand_wps(wps, p):
    """
    Evaluate piecewise smooth01 waypoints:
      each wp = (p, grip_xyz, fwd_xyz, palm_xyz, fingers_dict, thumb_tuple[, pole_xyz])
    """
    def _unpack(wp):
        pole = Vector(wp[6]) if len(wp) > 6 and wp[6] is not None else None
        return Vector(wp[1]), Vector(wp[2]).normalized(), Vector(wp[3]).normalized(), wp[4], wp[5], pole

    if p <= wps[0][0]:
        return _unpack(wps[0])
    for i in range(len(wps) - 1):
        p0, p1 = wps[i][0], wps[i + 1][0]
        if p0 <= p <= p1:
            t = v38.smooth01((p - p0) / max(1e-5, p1 - p0))
            g0, f0, pl0, fn0, th0, po0 = _unpack(wps[i])
            g1, f1, pl1, fn1, th1, po1 = _unpack(wps[i + 1])
            pole = None
            if po0 is not None and po1 is not None:
                pole = po0.lerp(po1, t)
            elif po0 is not None:
                pole = po0
            elif po1 is not None:
                pole = po1
            return (
                g0.lerp(g1, t),
                f0.lerp(f1, t).normalized(),
                pl0.lerp(pl1, t).normalized(),
                v38.lerp_finger_spec(fn0, fn1, t),
                v38.lerp_thumb_spec(th0, th1, t),
                pole,
            )
    return _unpack(wps[-1])


def _rot_dir(vec, axis, deg):
    return (Quaternion(Vector(axis).normalized(), math.radians(deg)) @ Vector(vec)).normalized()


def build_all_28_v3103_animations(rig, cal):
    """
    Build ALL 28 frozen clips with rich dual-hand (hero right-hand + left-hand) animation,
    authentic trigger-finger discipline, and QA-V38-RPD-INSP fix!
    """
    H = v38.WEAP_HOLDS
    ak, rp, b4, m7, k5 = H["akm"], H["rpd"], H["b41"], H["m79"], H["k54"]

    def make_hold_fn(wid):
        def fn(f):
            t = (f - 1) / 30.0
            br = math.sin(t * math.tau) * 0.0022
            v38.pose_weapon_hold(rig, cal, wid, r_delta=(0.0, 0.0, br), l_delta=(0.0, 0.0, br * 1.15))
        return fn

    def make_dual_reload_fn(wid, r_wps, l_wps, total_frames=48.0):
        h = H[wid]
        def_sh_r = h.get("sh_r", v38.SH_R_DEFAULT)
        def_sh_l = h.get("sh_l", v38.SH_L_DEFAULT)
        def_pole_r = h.get("pole_r", v38.POLE_R_DEFAULT)
        def_pole_l = h.get("pole_l", v38.POLE_L_DEFAULT)

        def fn(f):
            p = (f - 1) / float(total_frames)
            rg, rf, rpl, rfn, rth, rpo = _eval_hand_wps(r_wps, p)
            lg, lf, lpl, lfn, lth, lpo = _eval_hand_wps(l_wps, p)
            v38.pose_from_palm_targets(
                rig, cal,
                rg, rf, rpl, h["r_off"], rfn, rth,
                lg, lf, lpl, h["l_off"], lfn, lth,
                sh_r=def_sh_r,
                sh_l=def_sh_l,
                pole_r=rpo if rpo is not None else def_pole_r,
                pole_l=lpo if lpo is not None else def_pole_l,
            )
        return fn

    # ==========================================================================
    # 1. HOLD CLIPS (5 weapon-specific + idle_hold) = 6 clips
    # ==========================================================================
    for wid in ("akm", "rpd", "b41", "m79", "k54"):
        v38.build_action_from_fn(rig, f"hold_{wid}", make_hold_fn(wid), [1, 9, 16, 24, 31])
    v38.build_action_from_fn(rig, "idle_hold", make_hold_fn("akm"), [1, 16, 31])

    # ==========================================================================
    # 2. DRY / FULL RELOAD CLIPS (HERO DYNAMIC RIGHT-HAND CHOREOGRAPHY!) = 6 clips
    # ==========================================================================

    # --- 2A. reload_akm & reload_rifle (49 frames = 2.0s) ---
    # 0.00-0.14: Right hand cants inward ~18 deg + index finger straight along receiver!
    # 0.14-0.66: Left hand rocks out old mag & locks fresh mag; right wrist gives tactile bumps!
    # 0.68-0.90: Left hand returns to wooden handguard while RIGHT HAND RELEASES GRIP, lifts
    #            forward to AKM BoltCarrier charging handle (0.038, +0.149, +0.029), pulls it
    #            sharply backward 0.085m to +0.064, snap-releases, and re-grips cleanly!
    ak_rf_cant = _rot_dir(ak["r_fwd"], (0, 1, 0), 20.0)
    ak_rp_cant = _rot_dir(ak["r_palm"], (0, 1, 0), 20.0)
    akm_dry_r_wps = [
        (0.00, ak["r_grip"], ak["r_fwd"], ak["r_palm"], ak["r_fingers"], ak["r_thumb"], v38.POLE_R_DEFAULT),
        (0.12, (-0.006, -0.044, -0.046), ak_rf_cant, ak_rp_cant, FINGERS_DISCIPLINE_R, ak["r_thumb"], Vector((0.48, -0.44, -0.26))),
        # Tactile counter-impulse on mag rock-out
        (0.28, (-0.004, -0.048, -0.056), ak_rf_cant, ak_rp_cant, FINGERS_DISCIPLINE_R, ak["r_thumb"], Vector((0.48, -0.44, -0.28))),
        # Steady canted hold while left hand retrieves fresh mag
        (0.54, (-0.008, -0.044, -0.048), ak_rf_cant, ak_rp_cant, FINGERS_DISCIPLINE_R, ak["r_thumb"], Vector((0.48, -0.44, -0.26))),
        # Crisp upward tactile seating bump as fresh mag locks in
        (0.65, (-0.006, -0.042, -0.034), _rot_dir(ak["r_fwd"], (0, 1, 0), 14.0), _rot_dir(ak["r_palm"], (0, 1, 0), 14.0), FINGERS_DISCIPLINE_R, ak["r_thumb"], Vector((0.48, -0.42, -0.24))),
        # Right hand releases pistol grip & lifts outward/forward cleanly clear of AKM dust cover!
        (0.71, ( 0.072,  0.048,  0.008), (-0.16, 0.96,  0.22), (-0.88, -0.24, -0.40), FINGERS_SLAP_COVER_R, THUMB_SLAP_COVER_R, Vector((0.54, -0.34, -0.22))),
        # Grasp AKM BoltCarrier charging handle knob at (0.038, +0.149, +0.029) with palm clear outside receiver!
        (0.76, ( 0.064,  0.146,  0.026), (-0.30, 0.94,  0.14), (-0.76, -0.30, -0.58), FINGERS_HOOK_BOLT_R, THUMB_HOOK_BOLT_R, Vector((0.56, -0.26, -0.20))),
        # SHARP REARWARD BOLT PULL (-0.085m along -Y, synced with BoltCarrier peak at p=0.835!)
        (0.84, ( 0.064,  0.061,  0.026), (-0.28, 0.94,  0.16), (-0.80, -0.28, -0.54), FINGERS_HOOK_BOLT_R, THUMB_HOOK_BOLT_R, Vector((0.58, -0.38, -0.22))),
        # Snappy forward bolt-slam release (fingers pop clear!)
        (0.89, ( 0.070,  0.052,  0.012), (-0.16, 0.96,  0.16), (-0.90, -0.22, -0.38), FINGERS_SLAP_COVER_R, THUMB_SLAP_COVER_R, Vector((0.54, -0.42, -0.26))),
        # Smooth decisive re-grip onto pistol grip & trigger
        (0.95, ( 0.008, -0.046, -0.054), ak["r_fwd"], ak["r_palm"], FINGERS_DISCIPLINE_R, ak["r_thumb"], v38.POLE_R_DEFAULT),
        (1.00, ak["r_grip"], ak["r_fwd"], ak["r_palm"], ak["r_fingers"], ak["r_thumb"], v38.POLE_R_DEFAULT),
    ]
    akm_dry_l_wps = [
        (0.00, ak["l_grip"], ak["l_fwd"], ak["l_palm"], ak["l_fingers"], ak["l_thumb"]),
        (0.18, (-0.012, 0.140, -0.105), (0.35, 0.90, 0.10), (0.94, -0.22, 0.24), v38.FINGERS_FIRM_L, v38.THUMB_FIRM_L),
        (0.42, (-0.088, 0.115, -0.175), (0.24, 0.88, -0.24), (0.88, -0.20, 0.40), v38.FINGERS_OPEN,   v38.THUMB_OPEN),
        (0.50, (-0.072, 0.125, -0.165), (0.32, 0.88, 0.10), (0.90, -0.20, 0.35), v38.FINGERS_FIRM_L, v38.THUMB_FIRM_L),
        (0.64, (-0.010, 0.140, -0.098), (0.38, 0.88, 0.20), (0.94, -0.22, 0.26), v38.FINGERS_FIRM_L, v38.THUMB_FIRM_L),
        # Left hand snaps back onto wooden handguard BEFORE right hand releases grip to rack BoltCarrier!
        (0.73, ak["l_grip"], ak["l_fwd"], ak["l_palm"], ak["l_fingers"], ak["l_thumb"]),
        # Subtle counter-brace on handguard during right-hand bolt rack!
        (0.84, (0.000, 0.244, -0.020), ak["l_fwd"], ak["l_palm"], ak["l_fingers"], ak["l_thumb"]),
        (1.00, ak["l_grip"], ak["l_fwd"], ak["l_palm"], ak["l_fingers"], ak["l_thumb"]),
    ]
    akm_frames = [1, 4, 7, 11, 15, 21, 26, 31, 35, 38, 41, 44, 47, 49]
    v38.build_action_from_fn(rig, "reload_akm", make_dual_reload_fn("akm", akm_dry_r_wps, akm_dry_l_wps), akm_frames)
    v38.build_action_from_fn(rig, "reload_rifle", make_dual_reload_fn("akm", akm_dry_r_wps, akm_dry_l_wps), akm_frames)

    # --- 2B. reload_rpd (Belt-Fed LMG, 49 frames = 2.0s) ---
    # 0.00-0.22: Right hand releases grip, reaches up to flip TopCover open (+58 deg) while left holds forend!
    # 0.24-0.72: Right hand returns to grip (straight trigger finger) to steady LMG while left swaps 100-rd drum!
    # 0.74-0.96: Left returns to forend; RIGHT HAND reaches over to SLAM TopCover shut (0.78-0.88),
    #            drops to right-side RPD charging handle (0.045, +0.089, +0.004) & pulls sharply back (-0.085m), re-grips!
    rp_rf_cant = _rot_dir(rp["r_fwd"], (0, 1, 0), 16.0)
    rp_rp_cant = _rot_dir(rp["r_palm"], (0, 1, 0), 16.0)
    rpd_r_wps = [
        (0.00, rp["r_grip"], rp["r_fwd"], rp["r_palm"], rp["r_fingers"], rp["r_thumb"], v38.POLE_R_DEFAULT),
        # Release grip -> grasp rear TopCover latch at (-0.005, -0.035, 0.068)
        (0.08, ( 0.022, -0.018,  0.068), (-0.28, 0.92,  0.24), (-0.52, -0.18, -0.84), FINGERS_HOOK_BOLT_R, THUMB_HOOK_BOLT_R, Vector((0.54, -0.34, -0.18))),
        # Flip TopCover upward cleanly to open position!
        (0.20, ( 0.024,  0.105,  0.168), (-0.26, 0.82,  0.50), (-0.48,  0.12, -0.86), FINGERS_SLAP_COVER_R, THUMB_SLAP_COVER_R, Vector((0.56, -0.26, -0.12))),
        # Return briskly to pistol grip (trigger finger straight!) to steady heavy LMG during drum swap
        (0.29, (-0.006, -0.052, -0.048), rp_rf_cant, rp_rp_cant, FINGERS_DISCIPLINE_R, rp["r_thumb"], v38.POLE_R_DEFAULT),
        (0.68, (-0.006, -0.052, -0.048), rp_rf_cant, rp_rp_cant, FINGERS_DISCIPLINE_R, rp["r_thumb"], v38.POLE_R_DEFAULT),
        # Tactile seating bump as heavy 100-rd drum locks home
        (0.73, (-0.004, -0.050, -0.034), rp_rf_cant, rp_rp_cant, FINGERS_DISCIPLINE_R, rp["r_thumb"], v38.POLE_R_DEFAULT),
        # Release grip again -> reach over open TopCover to slam it shut!
        (0.79, ( 0.024,  0.098,  0.162), (-0.28, 0.84,  0.46), (-0.42,  0.06, -0.90), FINGERS_SLAP_COVER_R, THUMB_SLAP_COVER_R, Vector((0.56, -0.28, -0.12))),
        # SLAM TopCover shut onto receiver!
        (0.87, ( 0.022,  0.055,  0.066), (-0.30, 0.94,  0.08), (-0.40, -0.12, -0.90), FINGERS_SLAP_COVER_R, THUMB_SLAP_COVER_R, Vector((0.54, -0.32, -0.18))),
        # Drop smoothly to right-side RPD BoltCarrier charging handle knob at (0.045, +0.089, +0.004)
        (0.91, ( 0.048,  0.088,  0.008), (-0.34, 0.92,  0.14), (-0.78, -0.32, -0.54), FINGERS_HOOK_BOLT_R, THUMB_HOOK_BOLT_R, Vector((0.56, -0.30, -0.22))),
        # Pull RPD charging handle sharply rearward (-0.085m)
        (0.95, ( 0.048,  0.005,  0.006), (-0.32, 0.92,  0.16), (-0.80, -0.30, -0.52), FINGERS_HOOK_BOLT_R, THUMB_HOOK_BOLT_R, Vector((0.58, -0.40, -0.24))),
        # Snap back cleanly onto pistol grip!
        (1.00, rp["r_grip"], rp["r_fwd"], rp["r_palm"], rp["r_fingers"], rp["r_thumb"], v38.POLE_R_DEFAULT),
    ]
    rpd_l_wps = [
        (0.00, rp["l_grip"], rp["l_fwd"], rp["l_palm"], rp["l_fingers"], rp["l_thumb"]),
        # Left hand holds heavy LMG forend steady while right hand flips open TopCover!
        (0.22, rp["l_grip"], rp["l_fwd"], rp["l_palm"], rp["l_fingers"], rp["l_thumb"]),
        # Drop to detach 100-rd drum & insert fresh drum + feed 7.62mm belt
        (0.30, (-0.058, 0.142, -0.125), (0.48, 0.84, 0.18), (0.86, -0.15, 0.48), v38.FINGERS_FIRM_L, v38.THUMB_FIRM_L),
        (0.46, (-0.118, 0.120, -0.185), (0.30, 0.84, -0.24), (0.82, -0.10, 0.55), v38.FINGERS_OPEN,  v38.THUMB_OPEN),
        (0.55, (-0.102, 0.130, -0.172), (0.36, 0.86, 0.10), (0.86, -0.12, 0.48), v38.FINGERS_FIRM_L, v38.THUMB_FIRM_L),
        (0.71, (-0.052, 0.142, -0.116), (0.50, 0.84, 0.20), (0.86, -0.15, 0.48), v38.FINGERS_FIRM_L, v38.THUMB_FIRM_L),
        # Return swiftly to wooden forend to support LMG while right hand slams cover & racks bolt!
        (0.78, rp["l_grip"], rp["l_fwd"], rp["l_palm"], rp["l_fingers"], rp["l_thumb"]),
        (0.95, (0.000, 0.278, -0.022), rp["l_fwd"], rp["l_palm"], rp["l_fingers"], rp["l_thumb"]),
        (1.00, rp["l_grip"], rp["l_fwd"], rp["l_palm"], rp["l_fingers"], rp["l_thumb"]),
    ]
    rpd_frames = [1, 5, 11, 15, 22, 27, 34, 38, 42, 45, 47, 49]
    v38.build_action_from_fn(rig, "reload_rpd", make_dual_reload_fn("rpd", rpd_r_wps, rpd_l_wps), rpd_frames)

    # --- 2C. reload_b41 (RPG-7 Launcher, 49 frames = 2.0s) ---
    # 0.00-0.22: Right hand lowers & tilts grip down off shoulder with straight trigger finger!
    # 0.24-0.75: Left hand slides PG-7V warhead into front bore & locks indexing pin (right hand absorbs bump)!
    # 0.78-0.94: Right hand hoists tube back level & shifts up-rear to COCK external B41 hammer with right thumb!
    b4_pole_r = b4.get("pole_r", v38.POLE_R_DEFAULT)
    b41_r_wps = [
        (0.00, b4["r_grip"], b4["r_fwd"], b4["r_palm"], b4["r_fingers"], b4["r_thumb"], b4_pole_r),
        # Lower & tilt front grip downward for balanced off-shoulder loading (trigger finger off trigger!)
        (0.18, ( 0.012, 0.166, -0.148), (-0.10, 0.86, -0.50), (-0.94, -0.26,  0.22), FINGERS_DISCIPLINE_R, b4["r_thumb"], Vector((0.54, -0.26, -0.48))),
        (0.62, ( 0.010, 0.168, -0.144), (-0.10, 0.88, -0.46), (-0.94, -0.24,  0.22), FINGERS_DISCIPLINE_R, b4["r_thumb"], Vector((0.54, -0.26, -0.48))),
        # Tactile rearward lock impulse as PG-7V warhead seats into bore
        (0.74, ( 0.006, 0.152, -0.132), (-0.08, 0.94, -0.32), (-0.96, -0.20,  0.16), FINGERS_DISCIPLINE_R, b4["r_thumb"], Vector((0.52, -0.24, -0.44))),
        # Hoist tube level & shift right hand up-rear to COCK external B41 hammer with right thumb!
        (0.84, ( 0.014, 0.138, -0.088), (-0.14, 0.96,  0.22), (-0.86, -0.28, -0.42), FINGERS_LATCH_PRESS_R, THUMB_PRESS_LATCH_R, Vector((0.54, -0.20, -0.36))),
        # Right thumb snaps external hammer down/back to cocked position!
        (0.91, ( 0.012, 0.146, -0.102), (-0.12, 0.96,  0.14), (-0.90, -0.24, -0.36), FINGERS_LATCH_PRESS_R, THUMB_COCK_HAMMER_R, Vector((0.54, -0.22, -0.38))),
        (1.00, b4["r_grip"], b4["r_fwd"], b4["r_palm"], b4["r_fingers"], b4["r_thumb"], b4_pole_r),
    ]
    b41_l_wps = [
        (0.00, b4["l_grip"], b4["l_fwd"], b4["l_palm"], b4["l_fingers"], b4["l_thumb"]),
        (0.22, (-0.145, 0.060, -0.185), (0.18, 0.86, -0.44), (0.90, -0.15, 0.35), v38.FINGERS_OPEN,   v38.THUMB_OPEN),
        (0.32, (-0.032, 0.560, -0.010), (0.38, 0.88,  0.20), (0.92, -0.22, 0.28), v38.FINGERS_FIRM_L, v38.THUMB_FIRM_L),
        (0.55, (-0.030, 0.440, -0.008), (0.38, 0.88,  0.20), (0.92, -0.22, 0.28), v38.FINGERS_FIRM_L, v38.THUMB_FIRM_L),
        (0.76, (-0.028, 0.340, -0.012), (0.40, 0.88,  0.18), (0.92, -0.22, 0.28), v38.FINGERS_FIRM_L, v38.THUMB_FIRM_L),
        (0.88, b4["l_grip"], b4["l_fwd"], b4["l_palm"], b4["l_fingers"], b4["l_thumb"]),
        (1.00, b4["l_grip"], b4["l_fwd"], b4["l_palm"], b4["l_fingers"], b4["l_thumb"]),
    ]
    v38.build_action_from_fn(rig, "reload_b41", make_dual_reload_fn("b41", b41_r_wps, b41_l_wps), [1, 6, 11, 16, 27, 36, 41, 45, 49])

    # --- 2D. reload_m79 (40mm Break-Action Launcher, 49 frames = 2.0s) ---
    # 0.00-0.14: Right hand slides forward-up as RIGHT THUMB pushes top-tang break-barrel latch lever!
    # 0.14-0.24: Right wrist breaks sharply downward (28 deg) to pop HingedBarrel open!
    # 0.26-0.75: Left hand extracts spent casing & inserts fresh brass 40mm shell!
    # 0.78-0.95: Right hand/wrist FLICKS UPWARD forcefully snapping hinged barrel closed -> re-settle!
    m79_r_wps = [
        (0.00, m7["r_grip"], m7["r_fwd"], m7["r_palm"], m7["r_fingers"], m7["r_thumb"], v38.POLE_R_DEFAULT),
        # Slide forward-up so RIGHT THUMB pushes top-tang break latch lever while index rides cleanly along right receiver side!
        (0.10, ( 0.014, -0.034, -0.042), (-0.06, 0.99,  0.06), (-0.86, -0.18, -0.48), FINGERS_LATCH_PRESS_R, THUMB_PRESS_LATCH_R, Vector((0.48, -0.42, -0.24))),
        # Sharp 28 deg downward wrist break opening breech!
        (0.22, ( 0.004, -0.072, -0.074), (-0.08, 0.80, -0.59), (-0.94, -0.28,  0.20), FINGERS_M79_DISCIPLINE_R, m7["r_thumb"], Vector((0.46, -0.48, -0.36))),
        (0.66, ( 0.004, -0.070, -0.072), (-0.08, 0.82, -0.56), (-0.94, -0.26,  0.20), FINGERS_M79_DISCIPLINE_R, m7["r_thumb"], Vector((0.46, -0.48, -0.36))),
        # Subtle click bump as 40mm brass round seats in chamber
        (0.75, ( 0.002, -0.074, -0.064), (-0.06, 0.86, -0.50), (-0.96, -0.22,  0.18), FINGERS_M79_DISCIPLINE_R, m7["r_thumb"], Vector((0.46, -0.48, -0.34))),
        # FORCEFUL UPWARD WRIST FLICK snapping hinged barrel shut!
        (0.88, (-0.004, -0.052, -0.036), (-0.04, 0.97,  0.22), (-0.94, -0.14,  0.30), FINGERS_M79_DISCIPLINE_R, m7["r_thumb"], Vector((0.46, -0.44, -0.24))),
        (0.95, ( 0.000, -0.066, -0.062), m7["r_fwd"], m7["r_palm"], m7["r_fingers"], m7["r_thumb"], v38.POLE_R_DEFAULT),
        (1.00, m7["r_grip"], m7["r_fwd"], m7["r_palm"], m7["r_fingers"], m7["r_thumb"], v38.POLE_R_DEFAULT),
    ]
    m79_l_wps = [
        (0.00, m7["l_grip"], m7["l_fwd"], m7["l_palm"], m7["l_fingers"], m7["l_thumb"]),
        (0.22, (-0.004, 0.215, -0.148), (0.42, 0.84, -0.32), (0.44, -0.14, 0.88), v38.FINGERS_CRADLE_L, v38.THUMB_HANDGUARD_L),
        (0.32, (-0.014, 0.048, -0.018), (0.45, 0.86,  0.20), (0.92, -0.24, 0.26), v38.FINGERS_PINCH_L,  v38.THUMB_PINCH_L),
        (0.45, (-0.095, -0.040, -0.135), (0.28, 0.86, -0.36), (0.88, -0.20, 0.40), v38.FINGERS_OPEN,    v38.THUMB_OPEN),
        (0.55, (-0.072, -0.015, -0.075), (0.38, 0.90,  0.18), (0.92, -0.20, 0.30), v38.FINGERS_PINCH_L, v38.THUMB_PINCH_L),
        (0.74, (-0.012, 0.052, -0.016), (0.46, 0.86,  0.22), (0.92, -0.24, 0.26), v38.FINGERS_PINCH_L,  v38.THUMB_PINCH_L),
        (0.83, (-0.004, 0.220, -0.125), (0.42, 0.86, -0.18), (0.44, -0.14, 0.88), v38.FINGERS_CRADLE_L, v38.THUMB_HANDGUARD_L),
        (0.93, ( 0.000, 0.236, -0.022), (0.38, 0.91,  0.22), (0.44, -0.14, 0.88), v38.FINGERS_CRADLE_L, v38.THUMB_HANDGUARD_L),
        (1.00, m7["l_grip"], m7["l_fwd"], m7["l_palm"], m7["l_fingers"], m7["l_thumb"]),
    ]
    v38.build_action_from_fn(rig, "reload_m79", make_dual_reload_fn("m79", m79_r_wps, m79_l_wps), [1, 6, 11, 16, 22, 27, 36, 41, 45, 49])

    # --- 2E. reload_k54 (Empty Tokarev Pistol, 49 frames = 2.0s) ---
    # 0.00-0.22: Right hand twists sharply ~40 deg inward & pitches muzzle up while RIGHT THUMB presses mag release!
    # 0.24-0.74: Left hand drops & inserts fresh 8-rd mag; right wrist kicks upward crisply on mag seat!
    # 0.76-0.92: Right hand braces/rolls crisply against left hand's overhand slide rack with mechanical wrist shock!
    k54_dry_r_wps = [
        (0.00, k5["r_grip"], k5["r_fwd"], k5["r_palm"], k5["r_fingers"], k5["r_thumb"], v38.POLE_R_DEFAULT),
        # Sharp ~38 deg inward twist + muzzle-up pitch as RIGHT THUMB presses left-side mag release cleanly below slide!
        (0.13, (-0.004, -0.006, -0.028), (-0.18, 0.92,  0.34), (-0.76, -0.38, -0.52), FINGERS_LATCH_PRESS_R, THUMB_PRESS_LATCH_R, Vector((0.50, -0.42, -0.24))),
        (0.32, (-0.014, -0.002, -0.024), (-0.20, 0.90,  0.38), (-0.78, -0.38, -0.48), FINGERS_DISCIPLINE_R, k5["r_thumb"], Vector((0.48, -0.44, -0.26))),
        (0.60, (-0.012, -0.004, -0.026), (-0.18, 0.92,  0.34), (-0.82, -0.34, -0.46), FINGERS_DISCIPLINE_R, k5["r_thumb"], Vector((0.48, -0.44, -0.26))),
        # Crisp upward mechanical wrist kick as fresh 8-rd mag slams home!
        (0.74, (-0.008, -0.006, -0.008), (-0.14, 0.92,  0.36), (-0.84, -0.32, -0.44), FINGERS_DISCIPLINE_R, k5["r_thumb"], Vector((0.48, -0.42, -0.22))),
        # Brace firmly against left-hand overhand slide rack (forward-inward torque!)
        (0.83, ( 0.008,  0.012, -0.026), (-0.16, 0.97,  0.14), (-0.86, -0.18, -0.48), FINGERS_DISCIPLINE_R, THUMB_COCK_HAMMER_R, Vector((0.50, -0.44, -0.26))),
        # Sharp rearward slide-slam recoil settle!
        (0.91, ( 0.002, -0.020, -0.036), (-0.08, 0.98, -0.14), (-0.98, -0.12,  0.06), FINGERS_DISCIPLINE_R, k5["r_thumb"], v38.POLE_R_DEFAULT),
        (1.00, k5["r_grip"], k5["r_fwd"], k5["r_palm"], k5["r_fingers"], k5["r_thumb"], v38.POLE_R_DEFAULT),
    ]
    k54_dry_l_wps = [
        (0.00, k5["l_grip"], k5["l_fwd"], k5["l_palm"], k5["l_fingers"], k5["l_thumb"]),
        (0.32, (-0.095, -0.045, -0.145), (0.26, 0.88, -0.24), (0.88, -0.20, 0.40), v38.FINGERS_OPEN,    v38.THUMB_OPEN),
        (0.48, (-0.055, -0.032, -0.122), (0.36, 0.88,  0.18), (0.88, -0.22, 0.40), v38.FINGERS_FIRM_L,  v38.THUMB_FIRM_L),
        (0.73, (-0.008, -0.012, -0.086), (0.40, 0.84,  0.26), (0.44, -0.15, 0.88), v38.FINGERS_FIRM_L,  v38.THUMB_FIRM_L),
        # Overhand pinch & rack K54 Slide
        (0.82, (-0.012,  0.038,  0.032), (0.62, 0.74,  0.18), (0.58, -0.20, -0.78), v38.FINGERS_PINCH_L, v38.THUMB_PINCH_L),
        (0.91, (-0.014, -0.004,  0.030), (0.62, 0.74,  0.18), (0.58, -0.20, -0.78), v38.FINGERS_PINCH_L, v38.THUMB_PINCH_L),
        (1.00, k5["l_grip"], k5["l_fwd"], k5["l_palm"], k5["l_fingers"], k5["l_thumb"]),
    ]
    v38.build_action_from_fn(rig, "reload_k54", make_dual_reload_fn("k54", k54_dry_r_wps, k54_dry_l_wps), [1, 6, 12, 18, 25, 34, 40, 45, 49])

    # ==========================================================================
    # 3. SHARED TACTICAL ACTION CLIPS = 4 clips (completes 16 legacy clips!)
    # ==========================================================================

    # Crisp index-finger trigger pull + snappy wrist recoil shock!
    def anim_fire_recoil(f):
        s = math.sin(((f - 1) / 6.0) * math.pi)
        r_fn = v38.lerp_finger_spec(v38.FINGERS_RIFLE_R, v38.FINGERS_TRIGGER_PULL_R, s)
        rf = _rot_dir(ak["r_fwd"], (1, 0, 0), 9.0 * s)
        rpl = _rot_dir(ak["r_palm"], (1, 0, 0), 9.0 * s)
        v38.pose_from_palm_targets(
            rig, cal,
            Vector(ak["r_grip"]) + Vector((0.0, -0.014 * s, 0.006 * s)), rf, rpl, ak["r_off"], r_fn, ak["r_thumb"],
            Vector(ak["l_grip"]) + Vector((0.0, -0.012 * s, 0.007 * s)), ak["l_fwd"], ak["l_palm"], ak["l_off"], ak["l_fingers"], ak["l_thumb"],
        )
    v38.build_action_from_fn(rig, "fire_recoil", anim_fire_recoil, [1, 3, 7])

    def anim_grenade(f):
        p = (f - 1) / 20.0
        s_p = math.sin(p * math.pi)
        rg = Vector(ak["r_grip"]) + Vector((0.038 * s_p, -0.018, -0.058 * s_p))
        rf = _rot_dir(ak["r_fwd"], (0, 1, 0), -14.0 * s_p)
        rpl = _rot_dir(ak["r_palm"], (0, 1, 0), -14.0 * s_p)
        if p < 0.45:
            t = v38.smooth01(p / 0.45)
            lg = v38.lerp_v(ak["l_grip"], (-0.15, 0.02, 0.12), t)
            lfn = v38.lerp_finger_spec(ak["l_fingers"], v38.FINGERS_FIRM_L, t)
            lth = v38.lerp_thumb_spec(ak["l_thumb"], v38.THUMB_FIRM_L, t)
        elif p < 0.72:
            t = v38.smooth01((p - 0.45) / 0.27)
            lg = v38.lerp_v((-0.15, 0.02, 0.12), (-0.02, 0.36, 0.10), t)
            ot = v38.smooth01((p - 0.56) / 0.14)
            lfn = v38.lerp_finger_spec(v38.FINGERS_FIRM_L, v38.FINGERS_OPEN, ot)
            lth = v38.lerp_thumb_spec(v38.THUMB_FIRM_L, v38.THUMB_OPEN, ot)
        else:
            t = v38.smooth01((p - 0.72) / 0.28)
            lg = v38.lerp_v((-0.02, 0.36, 0.10), ak["l_grip"], t)
            lfn = v38.lerp_finger_spec(v38.FINGERS_OPEN, ak["l_fingers"], t)
            lth = v38.lerp_thumb_spec(v38.THUMB_OPEN, ak["l_thumb"], t)
        v38.pose_from_palm_targets(
            rig, cal,
            rg, rf, rpl, ak["r_off"], FINGERS_DISCIPLINE_R, ak["r_thumb"],
            lg, (0.25, 0.90, 0.28), (0.65, 0.20, 0.72), ak["l_off"], lfn, lth,
        )
    v38.build_action_from_fn(rig, "grenade_throw", anim_grenade, [1, 6, 10, 14, 17, 21])

    def anim_bandage(f):
        p = (f - 1) / 24.0
        ang = p * math.tau * 2.0
        rg = Vector((0.035, 0.135, -0.035))
        lg = Vector((-0.015 + math.cos(ang) * 0.045, 0.175 + math.sin(ang) * 0.025, -0.025 + math.sin(ang) * 0.045))
        v38.pose_from_palm_targets(
            rig, cal,
            rg, (-0.65, 0.72, 0.22), (-0.45, -0.25, 0.85), (0.0, 0.072, 0.034), v38.FINGERS_OPEN, v38.THUMB_OPEN,
            lg, ( 0.65, 0.70, 0.20), ( 0.65, -0.20, -0.72), (0.0, 0.072, 0.034), v38.FINGERS_PINCH_L, v38.THUMB_PINCH_L,
        )
    v38.build_action_from_fn(rig, "bandage_wrap", anim_bandage, [1, 7, 13, 19, 25])

    # Straight trigger-finger discipline + grounded low-ready stride sway!
    def anim_sprint(f):
        t = (f - 1) / 16.0
        sw = math.sin(t * math.tau) * 0.014
        rf = _rot_dir(ak["r_fwd"], (0, 1, 0), 8.0 + sw * 350.0)
        rpl = _rot_dir(ak["r_palm"], (0, 1, 0), 8.0 + sw * 350.0)
        v38.pose_from_palm_targets(
            rig, cal,
            Vector(ak["r_grip"]) + Vector((-0.012, -0.010, -0.020 + sw)), rf, rpl, ak["r_off"], FINGERS_DISCIPLINE_R, ak["r_thumb"],
            Vector(ak["l_grip"]) + Vector((0.020, -0.018, -0.024 - sw)), ak["l_fwd"], ak["l_palm"], ak["l_off"], ak["l_fingers"], ak["l_thumb"],
        )
    v38.build_action_from_fn(rig, "sprint_low", anim_sprint, [1, 5, 9, 13, 17])

    # ==========================================================================
    # 4. TACTICAL RELOAD CLIPS (DYNAMIC RIGHT HAND, NO BOLT/SLIDE RACK!) = 2 clips
    # ==========================================================================

    # reload_akm_tac (41 frames = 1.67s): cant ~18 deg + straight index + mag-click wrist impulse + thumb selector check!
    akm_tac_r_wps = [
        (0.00, ak["r_grip"], ak["r_fwd"], ak["r_palm"], ak["r_fingers"], ak["r_thumb"], v38.POLE_R_DEFAULT),
        (0.14, (-0.008, -0.042, -0.046), ak_rf_cant, ak_rp_cant, FINGERS_DISCIPLINE_R, ak["r_thumb"], Vector((0.48, -0.44, -0.26))),
        (0.42, (-0.005, -0.046, -0.054), ak_rf_cant, ak_rp_cant, FINGERS_DISCIPLINE_R, ak["r_thumb"], Vector((0.48, -0.44, -0.28))),
        # Lively upward wrist shift as fresh mag clicks home!
        (0.76, (-0.006, -0.040, -0.034), _rot_dir(ak["r_fwd"], (0, 1, 0), 14.0), _rot_dir(ak["r_palm"], (0, 1, 0), 14.0), FINGERS_DISCIPLINE_R, THUMB_PRESS_LATCH_R, Vector((0.48, -0.42, -0.24))),
        # Right thumb briefly checks/taps selector area before smooth re-settle
        (0.86, ( 0.006, -0.036, -0.044), _rot_dir(ak["r_fwd"], (0, 1, 0), 8.0), _rot_dir(ak["r_palm"], (0, 1, 0), 8.0), FINGERS_LATCH_PRESS_R, THUMB_PRESS_LATCH_R, Vector((0.48, -0.44, -0.26))),
        (1.00, ak["r_grip"], ak["r_fwd"], ak["r_palm"], ak["r_fingers"], ak["r_thumb"], v38.POLE_R_DEFAULT),
    ]
    akm_tac_l_wps = [
        (0.00, ak["l_grip"], ak["l_fwd"], ak["l_palm"], ak["l_fingers"], ak["l_thumb"]),
        (0.20, (-0.012, 0.140, -0.105), (0.35, 0.90, 0.10), (0.94, -0.22, 0.24), v38.FINGERS_FIRM_L, v38.THUMB_FIRM_L),
        (0.46, (-0.088, 0.115, -0.175), (0.24, 0.88, -0.24), (0.88, -0.20, 0.40), v38.FINGERS_OPEN,   v38.THUMB_OPEN),
        (0.58, (-0.072, 0.125, -0.165), (0.32, 0.88, 0.10), (0.90, -0.20, 0.35), v38.FINGERS_FIRM_L, v38.THUMB_FIRM_L),
        (0.78, (-0.010, 0.140, -0.095), (0.38, 0.88, 0.22), (0.94, -0.22, 0.26), v38.FINGERS_FIRM_L, v38.THUMB_FIRM_L),
        (1.00, ak["l_grip"], ak["l_fwd"], ak["l_palm"], ak["l_fingers"], ak["l_thumb"]),
    ]
    v38.build_action_from_fn(rig, "reload_akm_tac", make_dual_reload_fn("akm", akm_tac_r_wps, akm_tac_l_wps, 40.0), [1, 6, 11, 18, 25, 31, 35, 41])

    # reload_k54_tac (37 frames = 1.50s): sharp mag-release twist + thumb press -> mag kick -> crisp return on target!
    k54_tac_r_wps = [
        (0.00, k5["r_grip"], k5["r_fwd"], k5["r_palm"], k5["r_fingers"], k5["r_thumb"], v38.POLE_R_DEFAULT),
        (0.14, (-0.004, -0.006, -0.028), (-0.18, 0.92,  0.34), (-0.76, -0.38, -0.52), FINGERS_LATCH_PRESS_R, THUMB_PRESS_LATCH_R, Vector((0.50, -0.42, -0.24))),
        (0.45, (-0.012, -0.004, -0.025), (-0.18, 0.91,  0.36), (-0.80, -0.36, -0.48), FINGERS_DISCIPLINE_R, k5["r_thumb"], Vector((0.48, -0.44, -0.26))),
        (0.77, (-0.006, -0.006, -0.010), (-0.14, 0.93,  0.34), (-0.84, -0.32, -0.44), FINGERS_DISCIPLINE_R, k5["r_thumb"], Vector((0.48, -0.42, -0.22))),
        (0.90, ( 0.002, -0.014, -0.032), (-0.06, 0.98, -0.10), (-0.98, -0.12,  0.06), FINGERS_DISCIPLINE_R, k5["r_thumb"], v38.POLE_R_DEFAULT),
        (1.00, k5["r_grip"], k5["r_fwd"], k5["r_palm"], k5["r_fingers"], k5["r_thumb"], v38.POLE_R_DEFAULT),
    ]
    k54_tac_l_wps = [
        (0.00, k5["l_grip"], k5["l_fwd"], k5["l_palm"], k5["l_fingers"], k5["l_thumb"]),
        (0.32, (-0.095, -0.045, -0.145), (0.26, 0.88, -0.24), (0.88, -0.20, 0.40), v38.FINGERS_OPEN,   v38.THUMB_OPEN),
        (0.52, (-0.055, -0.032, -0.122), (0.36, 0.88,  0.18), (0.88, -0.22, 0.40), v38.FINGERS_FIRM_L, v38.THUMB_FIRM_L),
        (0.78, (-0.008, -0.010, -0.084), (0.40, 0.84,  0.28), (0.44, -0.15, 0.88), v38.FINGERS_FIRM_L, v38.THUMB_FIRM_L),
        (1.00, k5["l_grip"], k5["l_fwd"], k5["l_palm"], k5["l_fingers"], k5["l_thumb"]),
    ]
    v38.build_action_from_fn(rig, "reload_k54_tac", make_dual_reload_fn("k54", k54_tac_r_wps, k54_tac_l_wps, 36.0), [1, 6, 13, 20, 28, 33, 37])

    # ==========================================================================
    # 5. WEIGHTY PER-WEAPON DRAW CLIPS (SNAPPY RIGHT-HAND GRIP SEATING!) = 5 clips
    # ==========================================================================
    def make_draw_fn(wid, total_frames, r_start_off, l_start_off, l_mid_off=None, overshoot_z=0.010):
        h = H[wid]
        r_end = Vector(h["r_grip"])
        l_end = Vector(h["l_grip"])
        r_start = r_end + Vector(r_start_off)
        l_start = l_end + Vector(l_start_off)
        l_mid = (l_end + Vector(l_mid_off)) if l_mid_off else None
        disc_r = FINGERS_M79_DISCIPLINE_R if wid == "m79" else FINGERS_DISCIPLINE_R

        def fn(f):
            p = (f - 1) / float(total_frames)
            if p < 0.78:
                u = v38.smooth01(p / 0.78)
                over = math.sin(u * math.pi) * overshoot_z
                rg = v38.lerp_v(r_start, r_end, u) + Vector((0.0, 0.0, over))
                # Right wrist starts rotated outward (-18 deg) & snaps cleanly upright onto grip!
                roll_deg = -18.0 * (1.0 - u)
                rf = _rot_dir(h["r_fwd"], (0, 1, 0), roll_deg)
                rpl = _rot_dir(h["r_palm"], (0, 1, 0), roll_deg)
                # Right fingers close from open catch -> straight trigger discipline during heave!
                rfn = v38.lerp_finger_spec(FINGERS_SLAP_COVER_R, disc_r, v38.smooth01(min(1.0, p / 0.42)))
                rth = v38.lerp_thumb_spec(THUMB_SLAP_COVER_R, h["r_thumb"], v38.smooth01(min(1.0, p / 0.45)))
                if l_mid is not None:
                    lg = v38.lerp_v(l_start, l_mid, v38.smooth01(u * 2.0)) if u < 0.5 else v38.lerp_v(l_mid, l_end, v38.smooth01((u - 0.5) * 2.0))
                else:
                    lg = v38.lerp_v(l_start, l_end, u) + Vector((0.0, 0.0, over * 1.15))
                lfn = v38.lerp_finger_spec(v38.FINGERS_OPEN, h["l_fingers"], v38.smooth01(min(1.0, p / 0.65)))
                lth = v38.lerp_thumb_spec(v38.THUMB_OPEN, h["l_thumb"], v38.smooth01(min(1.0, p / 0.65)))
            else:
                v = v38.smooth01((p - 0.78) / 0.22)
                dip = -math.sin(v * math.pi) * (overshoot_z * 0.45)
                rg = r_end + Vector((0.0, 0.0, dip))
                lg = l_end + Vector((0.0, 0.0, dip * 1.1))
                rf, rpl = h["r_fwd"], h["r_palm"]
                # Smoothly transition index finger from straight discipline onto trigger on final settle
                rfn = v38.lerp_finger_spec(disc_r, h["r_fingers"], v)
                rth = h["r_thumb"]
                lfn, lth = h["l_fingers"], h["l_thumb"]

            v38.pose_from_palm_targets(
                rig, cal,
                rg, rf, rpl, h["r_off"], rfn, rth,
                lg, h["l_fwd"], h["l_palm"], h["l_off"], lfn, lth,
                sh_r=h.get("sh_r", v38.SH_R_DEFAULT),
                sh_l=h.get("sh_l", v38.SH_L_DEFAULT),
                pole_r=h.get("pole_r", v38.POLE_R_DEFAULT),
                pole_l=h.get("pole_l", v38.POLE_L_DEFAULT),
            )
        return fn

    v38.build_action_from_fn(rig, "draw_akm", make_draw_fn("akm", 18, (0.025, -0.04, -0.14), (-0.05, -0.06, -0.16), overshoot_z=0.010), [1, 5, 10, 15, 19])
    v38.build_action_from_fn(rig, "draw_rpd", make_draw_fn("rpd", 26, (0.045, -0.06, -0.19), (-0.08, -0.08, -0.22), (-0.03, -0.02, -0.06), overshoot_z=0.018), [1, 6, 13, 21, 27])
    v38.build_action_from_fn(rig, "draw_b41", make_draw_fn("b41", 28, (0.050, -0.08, -0.18), (-0.12, -0.08, -0.18), (-0.06, -0.03, -0.05), overshoot_z=0.016), [1, 7, 15, 23, 29])
    v38.build_action_from_fn(rig, "draw_m79", make_draw_fn("m79", 20, (0.025, -0.04, -0.15), (-0.06, -0.06, -0.17), overshoot_z=0.012), [1, 6, 11, 16, 21])
    v38.build_action_from_fn(rig, "draw_k54", make_draw_fn("k54", 14, (0.055, -0.06, -0.16), (-0.12, -0.05, -0.15), (-0.05, -0.02, -0.04), overshoot_z=0.008), [1, 4, 8, 12, 15])

    # ==========================================================================
    # 6. AUTHENTIC MILSIM INSPECT CLIPS (DYNAMIC RIGHT WRIST + QA-V38-RPD-INSP FIX!) = 5 clips
    # ==========================================================================
    def make_inspect_fn(wid, total_frames, l_wps, r_roll_l=26.0, r_roll_r=-14.0, r_lift=(-0.012, 0.018, 0.016), akm_presscheck=False):
        h = H[wid]
        r_base_palm = Vector(h["r_palm"]).normalized()
        r_base_fwd = Vector(h["r_fwd"]).normalized()
        disc_r = FINGERS_M79_DISCIPLINE_R if wid == "m79" else FINGERS_DISCIPLINE_R
        def_sh_r = h.get("sh_r", v38.SH_R_DEFAULT)
        def_sh_l = h.get("sh_l", v38.SH_L_DEFAULT)
        def_pole_r = h.get("pole_r", v38.POLE_R_DEFAULT)
        def_pole_l = h.get("pole_l", v38.POLE_L_DEFAULT)

        def fn(f):
            p = (f - 1) / float(total_frames)
            # Two-phase MilSim inspect: roll inward (+r_roll_l) -> rotate to showcase right side (r_roll_r) -> return!
            if p < 0.16:
                u = v38.smooth01(p / 0.16)
                roll = r_roll_l * u
                lift_w = u
                disc_w = u
            elif p < 0.50:
                roll = r_roll_l
                lift_w = 1.0
                disc_w = 1.0
            elif p < 0.66:
                u = v38.smooth01((p - 0.50) / 0.16)
                roll = r_roll_l + (r_roll_r - r_roll_l) * u
                lift_w = 1.0
                disc_w = 1.0
            elif p < 0.82:
                roll = r_roll_r
                lift_w = 1.0
                disc_w = 1.0
            else:
                u = 1.0 - v38.smooth01((p - 0.82) / 0.18)
                roll = r_roll_r * u
                lift_w = u
                disc_w = u

            q_cant = Quaternion(Vector((0.0, 1.0, 0.0)), math.radians(roll))
            rg = Vector(h["r_grip"]) + Vector(r_lift) * lift_w
            rf = (q_cant @ r_base_fwd).normalized()
            rpl = (q_cant @ r_base_palm).normalized()
            rfn = v38.lerp_finger_spec(h["r_fingers"], disc_r, disc_w)
            rth = h["r_thumb"]
            rpo = def_pole_r

            # Hero chamber press-check on inspect_akm (synced with FPViewmodelAnimator.gd BoltCarrier +0.026 at p=0.58..0.76!)
            if akm_presscheck and 0.54 <= p <= 0.80:
                if p < 0.62:
                    t = v38.smooth01((p - 0.54) / 0.08)
                    rg = rg.lerp(Vector((0.064, 0.146, 0.026)), t)
                    rf = rf.lerp(Vector((-0.30, 0.94, 0.14)).normalized(), t).normalized()
                    rpl = rpl.lerp(Vector((-0.76, -0.30, -0.58)).normalized(), t).normalized()
                    rfn = v38.lerp_finger_spec(disc_r, FINGERS_HOOK_BOLT_R, t)
                    rth = v38.lerp_thumb_spec(h["r_thumb"], THUMB_HOOK_BOLT_R, t)
                elif p <= 0.74:
                    pc = math.sin(((p - 0.62) / 0.12) * math.pi)
                    rg = Vector((0.064, 0.146 - 0.032 * pc, 0.026))
                    rf = Vector((-0.30, 0.94, 0.14)).normalized()
                    rpl = Vector((-0.76, -0.30, -0.58)).normalized()
                    rfn = FINGERS_HOOK_BOLT_R
                    rth = THUMB_HOOK_BOLT_R
                else:
                    t = v38.smooth01((p - 0.74) / 0.06)
                    rg = Vector((0.064, 0.146, 0.026)).lerp(rg, t)
                    rf = Vector((-0.30, 0.94, 0.14)).normalized().lerp(rf, t).normalized()
                    rpl = Vector((-0.76, -0.30, -0.58)).normalized().lerp(rpl, t).normalized()
                    rfn = v38.lerp_finger_spec(FINGERS_HOOK_BOLT_R, disc_r, t)
                    rth = v38.lerp_thumb_spec(THUMB_HOOK_BOLT_R, h["r_thumb"], t)

            lg, lf, lpl, lfn, lth, lpo = _eval_hand_wps(l_wps, p)
            v38.pose_from_palm_targets(
                rig, cal,
                rg, rf, rpl, h["r_off"], rfn, rth,
                lg, lf, lpl, h["l_off"], lfn, lth,
                sh_r=def_sh_r,
                sh_l=def_sh_l,
                pole_r=rpo,
                pole_l=lpo if lpo is not None else def_pole_l,
            )
        return fn

    # inspect_akm (61 frames = 2.5s): left checks curved mag seating -> returns to handguard -> right press-checks BoltCarrier!
    insp_akm_wps = [
        (0.00, ak["l_grip"], ak["l_fwd"], ak["l_palm"], ak["l_fingers"], ak["l_thumb"]),
        (0.22, (-0.015, 0.145, -0.105), (0.36, 0.90, 0.12), (0.94, -0.22, 0.24), v38.FINGERS_FIRM_L, v38.THUMB_FIRM_L),
        (0.40, (-0.012, 0.142, -0.095), (0.36, 0.90, 0.18), (0.94, -0.22, 0.24), v38.FINGERS_FIRM_L, v38.THUMB_FIRM_L),
        (0.54, ak["l_grip"], ak["l_fwd"], ak["l_palm"], ak["l_fingers"], ak["l_thumb"]),
        (1.00, ak["l_grip"], ak["l_fwd"], ak["l_palm"], ak["l_fingers"], ak["l_thumb"]),
    ]
    v38.build_action_from_fn(rig, "inspect_akm", make_inspect_fn("akm", 60, insp_akm_wps, 26.0, -16.0, (-0.012, 0.018, 0.016), akm_presscheck=True), [1, 9, 16, 25, 33, 38, 42, 46, 52, 61])

    # inspect_rpd (65 frames = 2.67s): FIXES QA-V38-RPD-INSP!
    # Drum carrying wire loop sits at X=[-0.116, -0.075], Y=[0.109, 0.182], Z=[-0.130, -0.085].
    # Route left palm UNDERNEATH bottom drum base (Z=-0.194, palm UP) with lowered elbow pole (-0.60, 0.00, -0.58)
    # so left wrist clears the carrying wire loop by > 5cm with ZERO clipping at prog 0.45!
    rpd_low_pole = Vector((-0.60, -0.02, -0.60))
    insp_rpd_wps = [
        (0.00, rp["l_grip"], rp["l_fwd"], rp["l_palm"], rp["l_fingers"], rp["l_thumb"], rp["pole_l"]),
        (0.24, (-0.044, 0.160, -0.194), (0.32, 0.92, 0.18), (0.22, -0.12, 0.96), v38.FINGERS_CRADLE_L, v38.THUMB_HANDGUARD_L, rpd_low_pole),
        (0.46, (-0.032, 0.152, -0.192), (0.34, 0.91, 0.20), (0.20, -0.10, 0.97), v38.FINGERS_CRADLE_L, v38.THUMB_HANDGUARD_L, rpd_low_pole),
        (0.66, (-0.048, 0.215, -0.118), (0.38, 0.90, 0.18), (0.35, -0.14, 0.92), v38.FINGERS_OPEN,     v38.THUMB_OPEN,        Vector((-0.68, 0.06, -0.52))),
        (0.84, rp["l_grip"], rp["l_fwd"], rp["l_palm"], rp["l_fingers"], rp["l_thumb"], rp["pole_l"]),
        (1.00, rp["l_grip"], rp["l_fwd"], rp["l_palm"], rp["l_fingers"], rp["l_thumb"], rp["pole_l"]),
    ]
    v38.build_action_from_fn(rig, "inspect_rpd", make_inspect_fn("rpd", 64, insp_rpd_wps, 22.0, -14.0, (-0.010, 0.014, 0.014)), [1, 10, 18, 30, 44, 54, 65])

    # inspect_b41 (65 frames = 2.67s)
    insp_b41_wps = [
        (0.00, b4["l_grip"], b4["l_fwd"], b4["l_palm"], b4["l_fingers"], b4["l_thumb"]),
        (0.28, (-0.048, 0.280, -0.042), (0.38, 0.90, 0.18), (0.90, -0.20, 0.34), v38.FINGERS_OPEN,    v38.THUMB_OPEN),
        (0.50, (-0.038, 0.420, -0.018), (0.40, 0.88, 0.20), (0.92, -0.22, 0.28), v38.FINGERS_PINCH_L, v38.THUMB_PINCH_L),
        (0.72, (-0.068, 0.180, -0.085), (0.28, 0.92, 0.04), (0.94, -0.18, 0.24), v38.FINGERS_OPEN,    v38.THUMB_OPEN),
        (0.90, b4["l_grip"], b4["l_fwd"], b4["l_palm"], b4["l_fingers"], b4["l_thumb"]),
        (1.00, b4["l_grip"], b4["l_fwd"], b4["l_palm"], b4["l_fingers"], b4["l_thumb"]),
    ]
    v38.build_action_from_fn(rig, "inspect_b41", make_inspect_fn("b41", 64, insp_b41_wps, 20.0, -12.0, (-0.014, -0.010, 0.018)), [1, 10, 20, 34, 48, 58, 65])

    # inspect_m79 (61 frames = 2.5s)
    insp_m79_wps = [
        (0.00, m7["l_grip"], m7["l_fwd"], m7["l_palm"], m7["l_fingers"], m7["l_thumb"]),
        (0.26, (-0.024, 0.075, -0.028), (0.44, 0.88, 0.18), (0.86, -0.20, 0.46), v38.FINGERS_PINCH_L, v38.THUMB_PINCH_L),
        (0.50, (-0.020, 0.045, -0.016), (0.46, 0.86, 0.22), (0.86, -0.20, 0.46), v38.FINGERS_PINCH_L, v38.THUMB_PINCH_L),
        (0.72, (-0.018, 0.165, -0.042), (0.40, 0.90, 0.14), (0.50, -0.14, 0.85), v38.FINGERS_OPEN,    v38.THUMB_OPEN),
        (0.88, m7["l_grip"], m7["l_fwd"], m7["l_palm"], m7["l_fingers"], m7["l_thumb"]),
        (1.00, m7["l_grip"], m7["l_fwd"], m7["l_palm"], m7["l_fingers"], m7["l_thumb"]),
    ]
    v38.build_action_from_fn(rig, "inspect_m79", make_inspect_fn("m79", 60, insp_m79_wps, 26.0, -16.0, (-0.010, 0.016, 0.016)), [1, 10, 18, 30, 44, 54, 61])

    # inspect_k54 (57 frames = 2.33s)
    insp_k54_wps = [
        (0.00, k5["l_grip"], k5["l_fwd"], k5["l_palm"], k5["l_fingers"], k5["l_thumb"]),
        (0.24, (-0.022,  0.032,  0.028), (0.58, 0.78, 0.18), (0.62, -0.20, -0.76), v38.FINGERS_PINCH_L, v38.THUMB_PINCH_L),
        (0.42, (-0.022,  0.016,  0.026), (0.58, 0.78, 0.18), (0.62, -0.20, -0.76), v38.FINGERS_PINCH_L, v38.THUMB_PINCH_L),
        (0.64, (-0.014, -0.008, -0.084), (0.42, 0.84, 0.24), (0.44, -0.15,  0.88), v38.FINGERS_FIRM_L,  v38.THUMB_FIRM_L),
        (0.86, k5["l_grip"], k5["l_fwd"], k5["l_palm"], k5["l_fingers"], k5["l_thumb"]),
        (1.00, k5["l_grip"], k5["l_fwd"], k5["l_palm"], k5["l_fingers"], k5["l_thumb"]),
    ]
    v38.build_action_from_fn(rig, "inspect_k54", make_inspect_fn("k54", 56, insp_k54_wps, 32.0, -20.0, (-0.014, 0.018, 0.018)), [1, 9, 16, 26, 38, 48, 57])


# ==============================================================================
# TELEMETRY MEASUREMENT & VISUAL RELOAD PREVIEW RENDERER
# ==============================================================================

def measure_hand_r_reload_telemetry(rig):
    """Measure hand_r 3D displacement (m) and rotation range (deg) across ALL 5 reloads + inspect_rpd wire clearance."""
    results = {}
    for clip in ("reload_akm", "reload_rpd", "reload_k54", "reload_m79", "reload_b41", "reload_akm_tac", "reload_k54_tac"):
        tr_match = None
        for tr in rig.animation_data.nla_tracks:
            tr.mute = (tr.name != clip)
            if tr.name == clip:
                tr_match = tr
        if not tr_match:
            continue
        f_end = int(tr_match.strips[0].frame_end)
        positions = []
        quats = []
        for fr in range(1, f_end + 1):
            bpy.context.scene.frame_set(fr)
            bpy.context.view_layer.update()
            pb = rig.pose.bones["hand_r"]
            positions.append(pb.head.copy())
            quats.append(pb.matrix.to_quaternion().normalized())
        base_p = positions[0]
        base_q = quats[0]
        max_disp = max((p - base_p).length for p in positions)
        max_ang_deg = max(math.degrees(base_q.rotation_difference(q).angle) for q in quats)
        results[clip] = (max_disp, max_ang_deg)
        ok = (max_disp >= 0.04 or max_ang_deg >= 20.0)
        print(f"[FP_HAND_R_TELEM] {clip:15s}: max_disp={max_disp:.4f}m max_rot={max_ang_deg:.1f}deg PASS={ok}")

    # Measure inspect_rpd left wrist clearance from RPD drum wire loop at prog 0.45 (frame 30 of 65)!
    for tr in rig.animation_data.nla_tracks:
        tr.mute = (tr.name != "inspect_rpd")
    bpy.context.scene.frame_set(30)
    bpy.context.view_layer.update()
    hl = rig.pose.bones["hand_l"].head.copy()
    # Wire loop bbox: x in [-0.116, -0.075], y in [0.109, 0.182], z in [-0.130, -0.085]
    cx = max(-0.116, min(-0.075, hl.x))
    cy = max(0.109, min(0.182, hl.y))
    cz = max(-0.130, min(-0.085, hl.z))
    wire_dist = (hl - Vector((cx, cy, cz))).length
    print(f"[FP_RPD_INSP_CLEAR] prog=0.45 hand_l={tuple(round(c,4) for c in hl)} dist_to_wire_loop={wire_dist:.4f}m")

    for tr in rig.animation_data.nla_tracks:
        tr.mute = False
    bsc.reset_pose(rig)
    bpy.context.scene.frame_set(1)
    return results


def render_v3103_fp_previews(rig, out_dir):
    """Render hero close-up Cycles previews proving HD skin/sleeve PBR, right-hand bolt rack & RPD inspect fix."""
    os.makedirs(out_dir, exist_ok=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 18
    sc.cycles.use_denoising = False
    sc.render.resolution_x = 768
    sc.render.resolution_y = 432
    w = bpy.data.worlds.new("FPPrevWorld")
    w.use_nodes = True
    bg = w.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.34, 0.38, 0.42, 1.0)
        bg.inputs[1].default_value = 1.25
    sc.world = w

    cam_d = bpy.data.cameras.new("FPCam")
    cam_d.clip_start = 0.01
    cam = bpy.data.objects.new("FPCam", cam_d)
    sc.collection.objects.link(cam)
    sc.camera = cam

    l1_d = bpy.data.lights.new("FPKey", "SUN")
    l1_d.energy = 3.2
    l1 = bpy.data.objects.new("FPKey", l1_d)
    sc.collection.objects.link(l1)
    v38._aim_cam(l1, (0.8, -0.6, 1.2), (0, 0, 0))

    l2_d = bpy.data.lights.new("FPFill", "SUN")
    l2_d.energy = 1.4
    l2 = bpy.data.objects.new("FPFill", l2_d)
    sc.collection.objects.link(l2)
    v38._aim_cam(l2, (-0.9, -0.4, 0.4), (0, 0, 0))

    shots = [
        ("akm_rifle.glb",    "hold_akm",    1,  (-0.145, -0.34, 0.155), (0.0, 0.25, -0.02), "v3103_fp_akm_hold.png"),
        ("akm_rifle.glb",    "reload_akm", 41,  ( 0.24,  -0.18, 0.16),  (0.02, 0.08, 0.01), "v3103_fp_akm_bolt_rack.png"),
        ("rpd_lmg.glb",      "reload_rpd", 42,  ( 0.26,  -0.18, 0.20),  (0.01, 0.06, 0.06), "v3103_fp_rpd_cover_slam.png"),
        ("rpd_lmg.glb",      "inspect_rpd",30,  (-0.32,   0.10, -0.08), (-0.04, 0.15, -0.14),"v3103_fp_rpd_insp_clear.png"),
        ("k54_pistol.glb",   "reload_k54",  7,  ( 0.20,  -0.18, 0.12),  (0.00, 0.00, -0.01),"v3103_fp_k54_magrel.png"),
        ("m79_launcher.glb", "reload_m79",  6,  ( 0.24,  -0.20, 0.14),  (0.00, -0.02, -0.02),"v3103_fp_m79_latch.png"),
    ]
    base_objs = set(bpy.data.objects)
    for w_glb, clip, fr, cam_pos, tgt, fname in shots:
        bpy.ops.import_scene.gltf(filepath=os.path.join(WEAP_OUT_DIR, w_glb))
        w_objs = [o for o in bpy.data.objects if o not in base_objs]
        for tr in rig.animation_data.nla_tracks:
            tr.mute = (tr.name != clip)
        bpy.context.scene.frame_set(fr)
        bpy.context.view_layer.update()

        cam_d.sensor_fit = "HORIZONTAL"
        cam_d.lens = 38.0 if "hold" in fname else 46.0
        v38._aim_cam(cam, cam_pos, tgt)
        sc.render.filepath = os.path.join(out_dir, fname)
        bpy.ops.render.render(write_still=True)

        for o in w_objs:
            bpy.data.objects.remove(o, do_unlink=True)
        for col in (bpy.data.meshes, bpy.data.materials, bpy.data.images):
            for item in list(col):
                if item.users == 0:
                    col.remove(item)
    print(f"[FP_V3103_PREVIEWS_OK] Rendered {len(shots)} hero shots to {out_dir}")


def export_v3103_fp_arms(rig):
    for tr in rig.animation_data.nla_tracks:
        tr.mute = False
    bsc.reset_pose(rig)
    bpy.context.scene.frame_set(1)

    for col in (bpy.data.images, bpy.data.materials, bpy.data.meshes):
        for item in list(col):
            if item.users == 0:
                col.remove(item)

    out_path = os.path.join(WEAP_OUT_DIR, "fp_arms.glb")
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
    print(f"[FP_ARMS_V3103_OK] {out_path}: {size_kb:.1f} KB polys={n_polys} mats={n_mats} bones={len(rig.data.bones)} anims={n_anims}")
    return out_path


def build_v3103_fp_arms(preview_dir=None):
    rig, human, cal = build_hd_arms_rig_and_meshes()
    build_all_28_v3103_animations(rig, cal)
    telem = measure_hand_r_reload_telemetry(rig)
    out_path = export_v3103_fp_arms(rig)
    if preview_dir:
        render_v3103_fp_previews(rig, preview_dir)
    return out_path, telem


if __name__ == "__main__":
    prev = os.environ.get("CTTN77_FP_PREVIEW_DIR", "")
    build_v3103_fp_arms(preview_dir=prev if prev else None)
