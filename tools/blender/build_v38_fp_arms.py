"""
Dedicated v3.8.0 AAA MilSim First-Person Skeletal Arms Builder (fp_arms.glb).
- 53-bone MPFB2 anatomical Skeleton3D (upperarm/lowerarm/hand + all 30 finger bones animated; full 53-bone compatibility).
- True anatomical per-finger local-axis joint rigging with strict human ROM limits:
    MCP (01): 15..68 deg flexion (+X), small adduction/splay (Z), 0 deg axial twist.
    PIP (02): 20..78 deg pure 1-DOF hinge (+X).
    DIP (03): 10..44 deg pure 1-DOF hinge (+X).
    Thumb (01/02/03): Rest-calibrated CMC opposition + MCP (16..34 deg) + IP (10..24 deg), zero sideways kink.
- Smooth radius-ulna forearm pronation/supination aligned to MPFB2 rest elbow hinge axis (zero wrist pinch).
- Calibrated palm-anchor IK fitted against all 5 actual weapon GLBs:
    akm_rifle.glb, rpd_lmg.glb, b41_rpg7.glb, m79_launcher.glb, k54_pistol.glb.
- Matte SEA tanned skin (roughness 0.72..0.80, metallic 0.0, micro-pore normal PNG lossless)
  + clean planar rolled To Chau olive sleeve cuff (NO wristwatch).
- Exports 28 AnimationPlayer clips (24 fps, NLA_TRACKS):
    16 Legacy clips:
      hold_akm, hold_rpd, hold_b41, hold_m79, hold_k54, idle_hold,
      reload_akm, reload_rpd, reload_b41, reload_m79, reload_k54, reload_rifle,
      fire_recoil, grenade_throw, bandage_wrap, sprint_low
    12 New v3.8.0 MilSim clips:
      reload_akm_tac, reload_k54_tac,
      draw_akm, draw_rpd, draw_b41, draw_m79, draw_k54,
      inspect_akm, inspect_rpd, inspect_b41, inspect_m79, inspect_k54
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
TEX_TMP_DIR = os.path.join(tempfile.gettempdir(), "cttn77_fp_skin_v38")
sys.path.insert(0, os.path.join(PROJECT_ROOT, "tools", "blender"))
import build_v3_skeletal_characters as bsc


# ==============================================================================
# SKIN & SLEEVE PBR MATERIALS (Art Bible: Matte SEA skin 0.72-0.80, Olive cloth)
# ==============================================================================

def generate_skin_textures():
    """Generate procedural 256x256 tanned SEA combat skin albedo, roughness (0.72-0.80) & pore normal PNGs."""
    os.makedirs(TEX_TMP_DIR, exist_ok=True)
    sz = 256
    rng = np.random.default_rng(7838)

    n1 = rng.normal(0.0, 1.0, (sz // 8, sz // 8))
    n1 = np.repeat(np.repeat(n1, 8, axis=0), 8, axis=1)
    for _ in range(3):
        n1 = (np.roll(n1, 1, 0) + n1 + np.roll(n1, -1, 0)) / 3.0
        n1 = (np.roll(n1, 1, 1) + n1 + np.roll(n1, -1, 1)) / 3.0
    n2 = rng.normal(0.0, 1.0, (sz, sz))
    n2 = (np.roll(n2, 1, 0) + n2 + np.roll(n2, -1, 0) + np.roll(n2, 1, 1) + np.roll(n2, -1, 1)) / 5.0
    n3 = rng.normal(0.0, 1.0, (sz, sz))

    # Warm tanned Southeast Asian skin tone in sRGB (smooth natural tonal variation, zero spotted blotches!)
    for _ in range(3):
        n1 = (np.roll(n1, 1, 0) + n1 + np.roll(n1, -1, 0)) / 3.0
        n1 = (np.roll(n1, 1, 1) + n1 + np.roll(n1, -1, 1)) / 3.0
    alb = np.zeros((sz, sz, 4), dtype=np.float32)
    alb[:, :, 0] = np.clip(0.55 + n1 * 0.016 + n2 * 0.010 + n3 * 0.006, 0.44, 0.66)
    alb[:, :, 1] = np.clip(0.36 + n1 * 0.012 + n2 * 0.008 + n3 * 0.005, 0.28, 0.45)
    alb[:, :, 2] = np.clip(0.24 + n1 * 0.008 + n2 * 0.006 + n3 * 0.004, 0.18, 0.31)
    alb[:, :, 3] = 1.0

    # Art Bible calibrated matte outdoor skin roughness strictly in [0.72, 0.80]
    rgh_v = np.clip(0.76 + n1 * 0.022 + n2 * 0.014 + n3 * 0.008, 0.72, 0.80)
    rgh = np.zeros((sz, sz, 4), dtype=np.float32)
    rgh[:, :, 0] = rgh_v
    rgh[:, :, 1] = rgh_v
    rgh[:, :, 2] = rgh_v
    rgh[:, :, 3] = 1.0

    # Subtle micro-pore normal map
    h = n2 * 0.6 + n3 * 0.4
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.35
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.35
    dz = np.ones_like(h)
    ln = np.sqrt(dx * dx + dy * dy + dz * dz)
    nrm = np.zeros((sz, sz, 4), dtype=np.float32)
    nrm[:, :, 0] = (-dx / ln) * 0.5 + 0.5
    nrm[:, :, 1] = (-dy / ln) * 0.5 + 0.5
    nrm[:, :, 2] = (dz / ln) * 0.5 + 0.5
    nrm[:, :, 3] = 1.0

    paths = {}
    for key, arr, cs in (("alb", alb, "sRGB"), ("rgh", rgh, "Non-Color"), ("nrm", nrm, "Non-Color")):
        ext = "jpg" if key == "alb" else "png"
        fp = os.path.join(TEX_TMP_DIR, f"fp_skin_{key}.{ext}")
        im = bpy.data.images.new(f"fp_skin_{key}", width=sz, height=sz, alpha=False)
        im.colorspace_settings.name = cs
        im.pixels.foreach_set(arr.ravel())
        im.filepath_raw = fp
        im.file_format = "JPEG" if key == "alb" else "PNG"
        im.save()
        bpy.data.images.remove(im)
        paths[key] = fp
    return paths


def load_compact_pbr_img(filename, colorspace="Non-Color", max_sz=256):
    fp = os.path.join(bsc.PBR_DIR, filename) if filename else ""
    if not fp or not os.path.exists(fp):
        return None
    img = bpy.data.images.load(fp, check_existing=True)
    img.colorspace_settings.name = colorspace
    if img.size[0] > max_sz or img.size[1] > max_sz:
        img.scale(max_sz, max_sz)
    img.pack()
    return img


def make_fp_skin_material(skin_paths):
    mat = bpy.data.materials.new("FP_Skin_SEA")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Metallic"].default_value = 0.0
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (12.0, 12.0, 12.0)
    nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])

    ta = nt.nodes.new("ShaderNodeTexImage")
    ta.image = bpy.data.images.load(skin_paths["alb"], check_existing=False)
    ta.image.colorspace_settings.name = "sRGB"
    ta.image.pack()
    nt.links.new(mp.outputs["Vector"], ta.inputs["Vector"])
    nt.links.new(ta.outputs["Color"], bsdf.inputs["Base Color"])

    tr = nt.nodes.new("ShaderNodeTexImage")
    tr.image = bpy.data.images.load(skin_paths["rgh"], check_existing=False)
    tr.image.colorspace_settings.name = "Non-Color"
    tr.image.pack()
    nt.links.new(mp.outputs["Vector"], tr.inputs["Vector"])
    nt.links.new(tr.outputs["Color"], bsdf.inputs["Roughness"])

    tn = nt.nodes.new("ShaderNodeTexImage")
    tn.image = bpy.data.images.load(skin_paths["nrm"], check_existing=False)
    tn.image.colorspace_settings.name = "Non-Color"
    tn.image.pack()
    nt.links.new(mp.outputs["Vector"], tn.inputs["Vector"])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nm.inputs["Strength"].default_value = 0.24
    nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def make_fp_cloth_material(name, tint, rough=0.90, uv_scale=7.0, nrm_str=0.78):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (*tint, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["Roughness"].default_value = rough
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (uv_scale, uv_scale, uv_scale)
    nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])

    im_r = load_compact_pbr_img("cloth_fabric_rough.png", "Non-Color", 256)
    if im_r:
        tr = nt.nodes.new("ShaderNodeTexImage")
        tr.image = im_r
        nt.links.new(mp.outputs["Vector"], tr.inputs["Vector"])
        mr = nt.nodes.new("ShaderNodeMapRange")
        mr.inputs["To Min"].default_value = max(0.84, rough - 0.06)
        mr.inputs["To Max"].default_value = min(0.96, rough + 0.06)
        nt.links.new(tr.outputs["Color"], mr.inputs["Value"])
        nt.links.new(mr.outputs["Result"], bsdf.inputs["Roughness"])

    im_n = load_compact_pbr_img("cloth_fabric_normal.png", "Non-Color", 256)
    if im_n:
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = im_n
        nt.links.new(mp.outputs["Vector"], tn.inputs["Vector"])
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nm.inputs["Strength"].default_value = nrm_str
        nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


# ==============================================================================
# ANATOMICAL RIG MEASUREMENTS & SMOOTH 2-BONE ARM IK + FOREARM PRONATION
# ==============================================================================

def measure_rig_calibration(rig):
    """Capture exact rest-pose bone lengths, hand palm basis offset, and forearm-to-hand rest twist."""
    cal = {}
    for side in ("r", "l"):
        ua = rig.data.bones[f"upperarm_{side}"]
        la = rig.data.bones[f"lowerarm_{side}"]
        ha = rig.data.bones[f"hand_{side}"]
        idx1 = rig.data.bones[f"index_01_{side}"].head_local
        pnk1 = rig.data.bones[f"pinky_01_{side}"].head_local

        L1 = (la.head_local - ua.head_local).length
        L2 = (ha.head_local - la.head_local).length

        mid_k = (idx1 + pnk1) * 0.5
        anat_y = (mid_k - ha.head_local).normalized()
        to_idx = (idx1 - pnk1).normalized()
        # Right hand: to_idx x anat_y = palm normal; Left hand: anat_y x to_idx = palm normal
        anat_z = to_idx.cross(anat_y).normalized() if side == "r" else anat_y.cross(to_idx).normalized()
        anat_x = anat_y.cross(anat_z).normalized()
        anat_z = anat_x.cross(anat_y).normalized()
        anat_rot = Matrix((anat_x, anat_y, anat_z)).transposed()

        ha_rest = ha.matrix_local.to_3x3().normalized()
        la_rest = la.matrix_local.to_3x3().normalized()
        ua_rest = ua.matrix_local.to_3x3().normalized()

        cal[side] = {
            "L1": L1,
            "L2": L2,
            "hand_rest_ref": anat_rot.transposed() @ ha_rest,
            "la_to_ha_rest": la_rest.transposed() @ ha_rest,
            "ua_rest": ua_rest,
            "la_rest": la_rest,
        }
    return cal


def compute_wrist_from_palm(side, grip_center, hand_fwd, palm_normal, palm_offset=(0.0, 0.072, 0.036)):
    """
    Convert a desired weapon grip point (in Blender weapon space) into the exact wrist bone head position!
    palm_offset = (d_rad, d_fwd, d_plm):
      d_rad: radial shift (+ toward thumb/index, - toward pinky)
      d_fwd: distal shift from wrist toward mid-palm/knuckles (~0.070..0.080m)
      d_plm: inward shift from hand bone plane into gripped cylinder center (~0.034..0.038m)
    """
    u_fwd = Vector(hand_fwd).normalized()
    u_plm = Vector(palm_normal).normalized()
    u_plm = u_plm - u_fwd * u_plm.dot(u_fwd)
    if u_plm.length < 1e-5:
        u_plm = Vector((0.0, 0.0, 1.0)) - u_fwd * u_fwd.z
    u_plm.normalize()
    u_rad = u_fwd.cross(u_plm).normalized() if side == "r" else u_plm.cross(u_fwd).normalized()
    d_rad, d_fwd, d_plm = palm_offset
    return Vector(grip_center) - u_rad * d_rad - u_fwd * d_fwd - u_plm * d_plm


def solve_arm_ik(rig, side, shoulder_pos, wrist_target, elbow_pole, finger_dir, palm_normal, cal):
    """
    Analytical 2-bone IK + zero-candy-wrapper forearm pronation/supination!
    - Matches MPFB2 exact elbow hinge axis (+Z = inner elbow bend crease on both R and L).
    - Distributes forearm pronation/supination smoothly (70% radius forearm, 30% carpal wrist)
      using rest-pose la_to_ha_rest so wrists NEVER pinch or twist unnaturally!
    """
    ua_n = f"upperarm_{side}"
    la_n = f"lowerarm_{side}"
    ha_n = f"hand_{side}"
    c = cal[side]
    L1, L2 = c["L1"], c["L2"]

    S = Vector(shoulder_pos)
    T = Vector(wrist_target)
    max_reach = (L1 + L2) * 0.965
    min_reach = abs(L1 - L2) + 0.045
    to_t = T - S
    d = to_t.length
    if d > max_reach:
        S = T - to_t.normalized() * max_reach
        to_t = T - S
        d = max_reach
    elif d < min_reach:
        T = S + (to_t.normalized() if d > 1e-5 else Vector((0.0, 1.0, 0.0))) * min_reach
        to_t = T - S
        d = min_reach

    pb_ua = rig.pose.bones[ua_n]
    pb_la = rig.pose.bones[la_n]
    pb_ha = rig.pose.bones[ha_n]
    pb_ua.rotation_mode = "QUATERNION"
    pb_la.rotation_mode = "QUATERNION"
    pb_ha.rotation_mode = "QUATERNION"

    # Law of cosines for elbow position E
    fwd = to_t / d
    pole_dir = Vector(elbow_pole) - S
    bend_n = pole_dir - fwd * pole_dir.dot(fwd)
    if bend_n.length < 1e-5:
        bend_n = Vector((0.0, 0.0, -1.0))
    else:
        bend_n.normalize()

    cos_a = max(-0.999, min(0.999, (L1 * L1 + d * d - L2 * L2) / (2.0 * L1 * d)))
    sin_a = math.sqrt(max(0.0, 1.0 - cos_a * cos_a))
    E = S + fwd * (L1 * cos_a) + bend_n * (L1 * sin_a)

    ua_dir = (E - S).normalized()
    la_dir = (T - E).normalized()

    # Exact MPFB2 upperarm alignment: +Z points into inner elbow crease (la_dir perp to ua_dir)
    ua_z = la_dir - ua_dir * la_dir.dot(ua_dir)
    if ua_z.length < 1e-4:
        ua_z = -bend_n
    ua_z.normalize()
    ua_x = ua_dir.cross(ua_z).normalized()
    ua_z = ua_x.cross(ua_dir).normalized()
    ua_rot = Matrix((ua_x, ua_dir, ua_z)).transposed()

    m_ua = ua_rot.to_4x4()
    m_ua.translation = S
    pb_ua.matrix = m_ua
    bpy.context.view_layer.update()

    # Desired hand orientation in armature space
    hy = Vector(finger_dir).normalized()
    hz = Vector(palm_normal).normalized()
    hz = hz - hy * hz.dot(hy)
    if hz.length < 1e-5:
        hz = Vector((0.0, 0.0, 1.0)) - hy * hy.z
    hz.normalize()
    hx = hy.cross(hz).normalized()
    hz = hx.cross(hy).normalized()
    ha_rot = Matrix((hx, hy, hz)).transposed() @ c["hand_rest_ref"]

    # Zero-twist forearm reference Z: inner elbow crease (-ua_dir perp to la_dir)
    la_z_zero = (-ua_dir) - la_dir * (-ua_dir).dot(la_dir)
    if la_z_zero.length < 1e-4:
        la_z_zero = ua_z
    la_z_zero.normalize()

    # Hand-matched forearm Z (zero carpal axial twist relative to rest pose)
    la_ideal_rot = ha_rot @ c["la_to_ha_rest"].transposed()
    la_z_hand = la_ideal_rot.col[2] - la_dir * la_ideal_rot.col[2].dot(la_dir)
    if la_z_hand.length < 1e-4:
        la_z_hand = la_z_zero
    else:
        la_z_hand.normalize()

    # Signed pronation/supination twist angle from la_z_zero to la_z_hand around la_dir
    dot_z = max(-1.0, min(1.0, la_z_zero.dot(la_z_hand)))
    cross_z = la_z_zero.cross(la_z_hand)
    signed_twist = math.atan2(cross_z.dot(la_dir), dot_z)
    # Clamp forearm pronation/supination smoothly to natural human range (+/- 95 deg) & take 68% on forearm
    forearm_twist = max(math.radians(-95.0), min(math.radians(95.0), signed_twist)) * 0.68
    la_z = (Quaternion(la_dir, forearm_twist) @ la_z_zero).normalized()
    la_x = la_dir.cross(la_z).normalized()
    la_z = la_x.cross(la_dir).normalized()
    la_rot = Matrix((la_x, la_dir, la_z)).transposed()

    m_la = la_rot.to_4x4()
    m_la.translation = pb_ua.tail.copy()
    pb_la.matrix = m_la
    pb_la.location = (0.0, 0.0, 0.0)
    bpy.context.view_layer.update()

    m_ha = ha_rot.to_4x4()
    m_ha.translation = pb_la.tail.copy()
    pb_ha.matrix = m_ha
    pb_ha.location = (0.0, 0.0, 0.0)
    bpy.context.view_layer.update()
    return pb_ha.head.copy()


# ==============================================================================
# TRUE ANATOMICAL PER-FINGER LOCAL-AXIS RIGGING (ZERO TWIST / ZERO OVER-FOLD!)
# ==============================================================================
# Verified on MPFB2 game_engine skeleton:
# - Fingers (index/middle/ring/pinky):
#     Local +X = EXACT anatomical flexion hinge for segments 01, 02, 03 on BOTH R & L!
#     Local Z on segment 01 ONLY = gentle abduction/adduction (splay), sign mirrored by side.
#     Local Y = STRICTLY 0 (no axial finger twist!).
# - Thumb (thumb_01/02/03):
#     Local +X = palmar abduction/forward lift (same sign R & L).
#     Local -Z (R) / +Z (L) = anatomical flexion inward across palm!
#     Local +Y (R) / -Y (L) on thumb_01 ONLY = CMC pronation/opposition roll!

def _clamp(v, lo, hi):
    return lo if v < lo else (hi if v > hi else v)


def pose_fingers_anatomical(rig, side, finger_spec, thumb_spec):
    """
    Apply anatomically constrained local-space joint rotations to all 15 finger bones on `side`.
    finger_spec: dict mapping 'index'/'middle'/'ring'/'pinky' -> (mcp_deg, pip_deg, dip_deg, splay_deg)
      Strict ROM clamping:
        mcp_deg: [-5, 68]  (normal grip: 15..68)
        pip_deg: [0, 78]   (normal grip: 20..78)
        dip_deg: [0, 44]   (normal grip: 10..44)
        splay_deg: [-10, 10] (+ spreads away from middle, - closes snugly)
    thumb_spec: tuple (cmc_abd_deg, cmc_flex_deg, cmc_pron_deg, mcp_flex_deg, ip_flex_deg)
      Strict ROM clamping:
        cmc_abd:  [-18, 36]
        cmc_flex: [-12, 42]
        cmc_pron: [-20, 35]
        mcp_flex: [0, 38]  (normal grip: 16..34)
        ip_flex:  [0, 30]  (normal grip: 10..24)
    """
    sgn = 1.0 if side == "r" else -1.0

    for fname in ("index", "middle", "ring", "pinky"):
        spec = finger_spec.get(fname, (35.0, 45.0, 22.0, 0.0))
        mcp = _clamp(spec[0], -5.0, 68.0)
        pip = _clamp(spec[1], 0.0, 78.0)
        dip = _clamp(spec[2], 0.0, 44.0)
        splay = _clamp(spec[3] if len(spec) > 3 else 0.0, -10.0, 10.0)

        # Segment 01 (MCP): flexion (+X) + subtle splay (Z), ZERO twist (Y)
        pb1 = rig.pose.bones.get(f"{fname}_01_{side}")
        if pb1:
            pb1.rotation_mode = "QUATERNION"
            pb1.location = (0.0, 0.0, 0.0)
            pb1.rotation_quaternion = Euler((math.radians(mcp), 0.0, math.radians(sgn * splay)), "XYZ").to_quaternion()

        # Segment 02 (PIP): pure 1-DOF flexion hinge (+X)
        pb2 = rig.pose.bones.get(f"{fname}_02_{side}")
        if pb2:
            pb2.rotation_mode = "QUATERNION"
            pb2.location = (0.0, 0.0, 0.0)
            pb2.rotation_quaternion = Quaternion((1.0, 0.0, 0.0), math.radians(pip))

        # Segment 03 (DIP): pure 1-DOF flexion hinge (+X)
        pb3 = rig.pose.bones.get(f"{fname}_03_{side}")
        if pb3:
            pb3.rotation_mode = "QUATERNION"
            pb3.location = (0.0, 0.0, 0.0)
            pb3.rotation_quaternion = Quaternion((1.0, 0.0, 0.0), math.radians(dip))

    # Thumb: CMC (01) opposition + MCP (02) flexion + IP (03) flexion
    # Verified empirically on MPFB2 game_engine skeleton:
    #   +X (same on R & L): bends thumb DOWN/PALMWARD around grip cylinder (prevents thumb poking up into ADS!)
    #   +Z (on R) / -Z (on L) -> +sgn * flex: wraps thumb FORWARD & INWARD across front/side of grip!
    #   +Y (on R) / -Y (on L) -> +sgn * pron: pronates thumb pad toward fingers!
    cmc_abd, cmc_flex, cmc_pron, t_mcp, t_ip = thumb_spec
    cmc_abd = _clamp(cmc_abd, -18.0, 42.0)
    cmc_flex = _clamp(cmc_flex, -12.0, 42.0)
    cmc_pron = _clamp(cmc_pron, -20.0, 35.0)
    t_mcp = _clamp(t_mcp, 0.0, 38.0)
    t_ip = _clamp(t_ip, 0.0, 30.0)

    pt1 = rig.pose.bones.get(f"thumb_01_{side}")
    if pt1:
        pt1.rotation_mode = "QUATERNION"
        pt1.location = (0.0, 0.0, 0.0)
        pt1.rotation_quaternion = Euler(
            (math.radians(cmc_abd), math.radians(sgn * cmc_pron), math.radians(sgn * cmc_flex)),
            "XYZ",
        ).to_quaternion()

    pt2 = rig.pose.bones.get(f"thumb_02_{side}")
    if pt2:
        pt2.rotation_mode = "QUATERNION"
        pt2.location = (0.0, 0.0, 0.0)
        # MCP flexion follows natural oblique thumb flexion plane (mostly +Z inward + mild +X palmward)
        pt2.rotation_quaternion = Euler(
            (math.radians(t_mcp * 0.35), 0.0, math.radians(sgn * t_mcp * 0.90)),
            "XYZ",
        ).to_quaternion()

    pt3 = rig.pose.bones.get(f"thumb_03_{side}")
    if pt3:
        pt3.rotation_mode = "QUATERNION"
        pt3.location = (0.0, 0.0, 0.0)
        pt3.rotation_quaternion = Euler(
            (math.radians(t_ip * 0.30), 0.0, math.radians(sgn * t_ip * 0.95)),
            "XYZ",
        ).to_quaternion()


def lerp_v(a, b, t):
    return Vector(a).lerp(Vector(b), t)


def lerp_finger_spec(a, b, t):
    out = {}
    for k in ("index", "middle", "ring", "pinky"):
        va = a[k]
        vb = b[k]
        out[k] = tuple(va[i] + (vb[i] - va[i]) * t for i in range(4))
    return out


def lerp_thumb_spec(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(5))


def smooth01(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3.0 - 2.0 * t)


# ==============================================================================
# ANATOMICAL HAND GRIP PRESETS (ALL WITHIN HUMAN ROM LIMITS!)
# ==============================================================================

# Right hand gripping rifle/LMG/B41 pistol grip:
# Index finger hooks cleanly onto trigger center (MCP 15, PIP 56, DIP 40 -> tip lands dead-center on trigger X~0, zero left poke-through!);
# middle/ring/pinky form clean 155-172 deg C-wrap around 3cm grip.
FINGERS_RIFLE_R = {
    "index":  (15.0, 56.0, 40.0, -2.0),   # Trigger finger hooked cleanly onto trigger center (X~0)
    "middle": (54.0, 68.0, 34.0,  2.0),   # Firm wrap below trigger guard
    "ring":   (58.0, 70.0, 36.0,  0.0),   # Firm wrap around mid grip
    "pinky":  (60.0, 68.0, 36.0, -3.0),   # Firm wrap around lower grip
}

# Firing trigger pull (index squeezes cleanly back inside trigger guard)
FINGERS_TRIGGER_PULL_R = {
    "index":  (22.0, 66.0, 42.0, -2.0),
    "middle": (56.0, 70.0, 35.0,  2.0),
    "ring":   (60.0, 72.0, 37.0,  0.0),
    "pinky":  (62.0, 70.0, 37.0, -3.0),
}

# Right hand on M79 curved wooden semi-pistol stock wrist (slightly wider oval cross-section)
FINGERS_M79_R = {
    "index":  (15.0, 54.0, 38.0, -2.0),
    "middle": (48.0, 62.0, 30.0,  2.0),
    "ring":   (52.0, 64.0, 32.0,  0.0),
    "pinky":  (54.0, 62.0, 32.0, -3.0),
}

# Right hand on K54 compact TT-33 pistol grip
FINGERS_K54_R = {
    "index":  (15.0, 54.0, 38.0, -2.0),
    "middle": (56.0, 70.0, 34.0,  2.0),
    "ring":   (60.0, 72.0, 36.0,  0.0),
    "pinky":  (62.0, 70.0, 36.0, -3.0),
}

# Left hand cradling wooden handguard (AKM / RPD / M79) from underneath
FINGERS_CRADLE_L = {
    "index":  (38.0, 48.0, 24.0, -2.0),
    "middle": (44.0, 54.0, 28.0,  0.0),
    "ring":   (46.0, 56.0, 28.0,  1.0),
    "pinky":  (46.0, 54.0, 28.0,  2.0),
}

# Left hand gripping vertical stabilizer grip (B41) or mag/drum/warhead
FINGERS_FIRM_L = {
    "index":  (52.0, 66.0, 32.0, -2.0),
    "middle": (56.0, 70.0, 34.0,  0.0),
    "ring":   (58.0, 70.0, 36.0,  0.0),
    "pinky":  (60.0, 68.0, 36.0, -2.0),
}

# Left hand wrapping over right fingers in two-handed K54 combat pistol hold
FINGERS_K54_L = {
    "index":  (46.0, 58.0, 28.0,  0.0),
    "middle": (50.0, 62.0, 30.0,  0.0),
    "ring":   (52.0, 64.0, 32.0,  0.0),
    "pinky":  (54.0, 62.0, 32.0, -2.0),
}

# Left hand pinching bolt charging handle / slide / 40mm shell
FINGERS_PINCH_L = {
    "index":  (44.0, 56.0, 28.0,  2.0),
    "middle": (48.0, 60.0, 30.0,  0.0),
    "ring":   (52.0, 62.0, 30.0,  0.0),
    "pinky":  (54.0, 60.0, 30.0, -2.0),
}

# Open / reaching hand (dropping mag, grabbing fresh mag, grenade release, bandage wrap)
FINGERS_OPEN = {
    "index":  (18.0, 24.0, 12.0,  4.0),
    "middle": (20.0, 26.0, 14.0,  1.0),
    "ring":   (22.0, 28.0, 14.0, -1.0),
    "pinky":  (24.0, 28.0, 14.0, -4.0),
}

# Thumb presets: (cmc_abd_+X_down, cmc_flex_+Z_inward, cmc_pron_Y, mcp_flex, ip_flex)
# Calibrated via MPFB2 thumb sweep: hugs left side of pistol grip wood at X~-0.015 (never sticking out or clipping palm!).
THUMB_PISTOL_WRAP_R   = (22.0, 22.0,  8.0, 22.0, 14.0)
THUMB_M79_WRAP_R      = (20.0, 20.0,  8.0, 20.0, 14.0)
THUMB_K54_HIGH_R      = (14.0, 16.0,  6.0, 18.0, 12.0)
THUMB_HANDGUARD_L     = (26.0, 20.0,  4.0, 18.0, 12.0)
THUMB_K54_FORWARD_L   = (22.0, 18.0,  4.0, 16.0, 10.0)
THUMB_FIRM_L          = (22.0, 22.0,  8.0, 24.0, 16.0)
THUMB_PINCH_L         = (20.0, 20.0,  6.0, 22.0, 14.0)
THUMB_OPEN            = (12.0,  8.0,  4.0, 14.0, 10.0)


# ==============================================================================
# ACTIVE KEYFRAME BONES (ONLY ARM/HAND/FINGER BONES FOR COMPACT GLB < 2.0 MB!)
# ==============================================================================

def get_animated_bone_names():
    names = []
    for side in ("l", "r"):
        names.extend([f"upperarm_{side}", f"lowerarm_{side}", f"hand_{side}"])
        for fn in ("thumb", "index", "middle", "ring", "pinky"):
            for seg in ("01", "02", "03"):
                names.append(f"{fn}_{seg}_{side}")
    return names


ANIM_BONE_NAMES = get_animated_bone_names()
LOC_BONE_NAMES = ("upperarm_r", "upperarm_l")


def build_action_from_fn(rig, name, pose_fn, frames):
    act = bpy.data.actions.new(name=name)
    act.use_fake_user = True
    rig.animation_data.action = act
    for f in frames:
        bpy.context.scene.frame_set(f)
        bsc.reset_pose(rig)
        bpy.context.view_layer.update()
        pose_fn(f)
        for bn in ANIM_BONE_NAMES:
            pb = rig.pose.bones.get(bn)
            if pb:
                pb.keyframe_insert(data_path="rotation_quaternion", frame=f)
                if bn in LOC_BONE_NAMES:
                    pb.keyframe_insert(data_path="location", frame=f)
    if hasattr(act, "fcurves"):
        for fc in act.fcurves:
            for kp in fc.keyframe_points:
                kp.interpolation = "BEZIER"
                kp.handle_left_type = "AUTO_CLAMPED"
                kp.handle_right_type = "AUTO_CLAMPED"
    tr = rig.animation_data.nla_tracks.new()
    tr.name = name
    strip = tr.strips.new(name, int(frames[0]), act)
    strip.name = name
    rig.animation_data.action = None
    return act


# ==============================================================================
# MEASURED 5-WEAPON HOLD & ACTION DEFINITIONS (Blender Weapon Space)
# ==============================================================================
# Coordinate convention:
#   +X = Right | +Y = Forward (Muzzle = -Z in Godot) | +Z = Up (+Y in Godot)
# Every grip_center / forend_center was measured directly from the 5 imported GLBs:
#   AKM:  pistol grip center (0.000, -0.048, -0.068), trigger (0.000,  0.000, -0.036), handguard (0.000, +0.255, -0.018)
#   RPD:  pistol grip center (0.000, -0.056, -0.072), trigger (0.000,  0.000, -0.030), forend    (0.000, +0.285, -0.022)
#   B41:  FRONT trigger grip (0.000, +0.180, -0.145), trigger (0.000, +0.230, -0.090), REAR left grip (-0.051, -0.024, -0.125)
#   M79:  stock wrist center (0.000, -0.088, -0.036), trigger (0.000, -0.005, -0.048), wood forend (0.000, +0.235, -0.032)
#   K54:  pistol grip center (0.000, -0.004, -0.044), trigger (0.000, +0.036, -0.014)

# Shoulders sit realistically behind the weapon (~35-38cm behind pistol grip, aligned with camera!),
# with elbows angled DOWN, OUT, and BACKWARD so forearms flow straight into wrists (< 25 deg bend, ZERO wrist pinch!).
SH_R_DEFAULT = Vector((0.18, -0.44, -0.14))
SH_L_DEFAULT = Vector((-0.18, -0.34, -0.16))
POLE_R_DEFAULT = Vector((0.46, -0.48, -0.30))
POLE_L_DEFAULT = Vector((-0.48, -0.32, -0.40))

WEAP_HOLDS = {
    "akm": dict(
        # Right hand wraps AKM vertical walnut pistol grip; index finger rests cleanly INSIDE trigger guard on trigger (0, 0, -0.036)!
        r_grip=(0.000, -0.048, -0.056),
        r_fwd=(-0.05, 0.98, -0.16),
        r_palm=(-0.99, -0.10, 0.06),
        r_off=(0.000, 0.072, 0.034),
        r_fingers=FINGERS_RIFLE_R,
        r_thumb=THUMB_PISTOL_WRAP_R,
        # Left hand cradles wooden handguard cleanly at Y=+0.252, Z=-0.024 (clear of ADS sight line!)
        l_grip=(0.000, 0.252, -0.024),
        l_fwd=(0.36, 0.92, 0.10),
        l_palm=(0.44, -0.14, 0.88),
        l_off=(0.000, 0.078, 0.036),
        l_fingers=FINGERS_CRADLE_L,
        l_thumb=THUMB_HANDGUARD_L,
        pole_l=Vector((-0.46, -0.05, -0.42)),
    ),
    "rpd": dict(
        # Right hand grips slightly raked RPD pistol grip; index finger rests cleanly on trigger (0, 0, -0.030)
        r_grip=(0.000, -0.056, -0.054),
        r_fwd=(-0.05, 0.97, -0.20),
        r_palm=(-0.99, -0.10, 0.06),
        r_off=(0.000, 0.072, 0.034),
        r_fingers=FINGERS_RIFLE_R,
        r_thumb=THUMB_PISTOL_WRAP_R,
        # Left hand cradles sculpted wooden forend ahead of 100-rd drum at Y=+0.286, Z=-0.026; elbow arcs around wide drum!
        l_grip=(0.000, 0.286, -0.026),
        l_fwd=(0.42, 0.89, 0.10),
        l_palm=(0.44, -0.14, 0.88),
        l_off=(0.000, 0.078, 0.038),
        l_fingers=FINGERS_CRADLE_L,
        l_thumb=THUMB_HANDGUARD_L,
        sh_l=Vector((-0.24, -0.32, -0.18)),
        pole_l=Vector((-0.68, 0.08, -0.44)),
    ),
    "b41": dict(
        # Authentic PAVN B41 / RPG-7 hold:
        # RIGHT hand on FRONT trigger pistol grip (X=0.000, Y=+0.180, Z=-0.123, trigger at Y=+0.23, Z=-0.090)
        r_grip=(0.000, 0.180, -0.123),
        r_fwd=(-0.06, 0.98, -0.14),
        r_palm=(-0.99, -0.10, 0.06),
        r_off=(0.000, 0.072, 0.034),
        r_fingers=FINGERS_RIFLE_R,
        r_thumb=THUMB_PISTOL_WRAP_R,
        sh_r=Vector((0.20, -0.24, -0.16)),
        pole_r=Vector((0.52, -0.22, -0.44)),
        # LEFT hand on LEFT-OFFSET REAR stabilizer handle (X=-0.051, Y=-0.026, Z=-0.120)
        l_grip=(-0.051, -0.026, -0.120),
        l_fwd=(0.06, 0.98, -0.16),
        l_palm=(0.99, -0.10, 0.06),
        l_off=(0.000, 0.072, 0.034),
        l_fingers=FINGERS_FIRM_L,
        l_thumb=THUMB_FIRM_L,
        sh_l=Vector((-0.20, -0.38, -0.18)),
        pole_l=Vector((-0.50, -0.42, -0.44)),
    ),
    "m79": dict(
        # Right hand wraps curved walnut stock wrist (Y=-0.064, Z=-0.058), index rests cleanly inside trigger guard on M79 trigger!
        r_grip=(0.000, -0.064, -0.058),
        r_fwd=(-0.05, 0.96, -0.22),
        r_palm=(-0.98, -0.10, 0.14),
        r_off=(0.000, 0.072, 0.034),
        r_fingers=FINGERS_M79_R,
        r_thumb=THUMB_M79_WRAP_R,
        # Left hand cradles pure walnut wooden forend cleanly at Y=+0.242, Z=-0.034 (well ahead of leaf sight clamp!)
        l_grip=(0.000, 0.242, -0.034),
        l_fwd=(0.38, 0.91, 0.10),
        l_palm=(0.44, -0.14, 0.88),
        l_off=(0.000, 0.078, 0.036),
        l_fingers=FINGERS_CRADLE_L,
        l_thumb=THUMB_HANDGUARD_L,
        pole_l=Vector((-0.46, -0.04, -0.42)),
    ),
    "k54": dict(
        # Two-handed modern/tactical thumbs-forward TT-33 pistol grip:
        # Right hand high tang grip at Y=-0.012, Z=-0.032; index rests cleanly on trigger (Y=+0.036, Z=-0.014)!
        r_grip=(0.000, -0.012, -0.032),
        r_fwd=(-0.06, 0.98, -0.16),
        r_palm=(-0.99, -0.10, 0.06),
        r_off=(0.000, 0.072, 0.033),
        r_fingers=FINGERS_K54_R,
        r_thumb=THUMB_K54_HIGH_R,
        # Left support hand wraps outside right fingers slightly lower/left so right thumb stacks cleanly OVER left thumb (0 clipping!)
        l_grip=(-0.018, 0.006, -0.048),
        l_fwd=(0.24, 0.95, -0.16),
        l_palm=(0.96, -0.22, 0.14),
        l_off=(0.000, 0.074, 0.036),
        l_fingers=FINGERS_K54_L,
        l_thumb=THUMB_K54_FORWARD_L,
        sh_l=Vector((-0.18, -0.38, -0.17)),
        pole_l=Vector((-0.46, -0.42, -0.44)),
    ),
}


# ==============================================================================
# BUILDER ENTRY POINT
# ==============================================================================

def build_arms_rig_and_meshes():
    bsc.clean_scene()
    rig, human = bsc.create_mpfb_sea_male(target_height=1.72, decimate_ratio=0.58)
    rig.name = "FP_Arms_Rig"
    human.name = "FP_HandsMesh"

    # Keep ONLY arms + hands + all 30 finger meshes (trim cleanly at upperarm so torso never blocks camera)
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

    # Calibrated matte SEA skin + rolled To Chau olive sleeve materials (NO wristwatch!)
    skin_paths = generate_skin_textures()
    mat_skin = make_fp_skin_material(skin_paths)
    mat_sleeve = make_fp_cloth_material("FP_ToChau_Sleeve", (0.068, 0.104, 0.044), 0.90, 7.0, 0.78)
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

    # Tailored rolled-cloth olive cuff rings fitted directly to bisected forearm rings
    mat_cuff = make_fp_cloth_material("FP_ToChau_Cuff", (0.056, 0.088, 0.038), 0.93, 8.0, 0.85)
    for side, w_pt, b_dir, x_sgn in (("l", wl, dir_l, -1.0), ("r", wr, dir_r, 1.0)):
        ring_pts = [
            v.co.copy() for v in human.data.vertices
            if v.co.x * x_sgn > 0.0 and abs((v.co - w_pt).dot(b_dir) - cuff_dist) < 0.008
        ]
        if ring_pts:
            c_center = sum(ring_pts, Vector((0, 0, 0))) / len(ring_pts)
            r_fit = max((p - c_center).length for p in ring_pts) + 0.003
        else:
            c_center = w_pt + b_dir * cuff_dist
            r_fit = 0.039
        c_pos = c_center + b_dir * 0.008
        c_rot = b_dir.to_track_quat("Z", "Y").to_euler()

        def _build_cuff(name, cp=c_pos, cr=c_rot, rf=r_fit):
            bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=rf, depth=0.044, location=cp, rotation=cr)
            o = bpy.context.active_object
            o.name = name
            bpy.ops.object.mode_set(mode="EDIT")
            cbm = bmesh.from_edit_mesh(o.data)
            bmesh.ops.bevel(cbm, geom=list(cbm.edges), offset=0.006, segments=2, affect="EDGES", clamp_overlap=True)
            bmesh.update_edit_mesh(o.data)
            bpy.ops.object.mode_set(mode="OBJECT")
            return o

        bsc.add_weighted_gear(rig, f"FP_SleeveCuff_{side.upper()}", _build_cuff, f"lowerarm_{side}", mat_cuff)

    # Measure exact rest lengths & orientation calibration BEFORE shifting rig to weapon origin
    cal = measure_rig_calibration(rig)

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


def pose_from_palm_targets(
    rig, cal,
    r_grip, r_fwd, r_palm, r_off, r_fingers, r_thumb,
    l_grip, l_fwd, l_palm, l_off, l_fingers, l_thumb,
    sh_r=SH_R_DEFAULT, sh_l=SH_L_DEFAULT,
    pole_r=POLE_R_DEFAULT, pole_l=POLE_L_DEFAULT,
):
    wr = compute_wrist_from_palm("r", r_grip, r_fwd, r_palm, r_off)
    wl = compute_wrist_from_palm("l", l_grip, l_fwd, l_palm, l_off)
    solve_arm_ik(rig, "r", sh_r, wr, pole_r, r_fwd, r_palm, cal)
    solve_arm_ik(rig, "l", sh_l, wl, pole_l, l_fwd, l_palm, cal)
    pose_fingers_anatomical(rig, "r", r_fingers, r_thumb)
    pose_fingers_anatomical(rig, "l", l_fingers, l_thumb)


def pose_weapon_hold(rig, cal, wid, r_delta=(0, 0, 0), l_delta=(0, 0, 0), r_fingers_override=None):
    h = WEAP_HOLDS[wid]
    pose_from_palm_targets(
        rig, cal,
        Vector(h["r_grip"]) + Vector(r_delta), h["r_fwd"], h["r_palm"], h["r_off"],
        r_fingers_override if r_fingers_override is not None else h["r_fingers"], h["r_thumb"],
        Vector(h["l_grip"]) + Vector(l_delta), h["l_fwd"], h["l_palm"], h["l_off"],
        h["l_fingers"], h["l_thumb"],
        sh_r=h.get("sh_r", SH_R_DEFAULT),
        sh_l=h.get("sh_l", SH_L_DEFAULT),
        pole_r=h.get("pole_r", POLE_R_DEFAULT),
        pole_l=h.get("pole_l", POLE_L_DEFAULT),
    )


def build_all_28_animations(rig, cal):
    # Waypoint evaluator for left-hand palm targets:
    # Each wp: (p, l_grip, l_fwd, l_palm, l_fingers, l_thumb)
    def eval_l_wps(wps, p):
        if p <= wps[0][0]:
            _, g, f, pl, fn, th = wps[0]
            return Vector(g), Vector(f), Vector(pl), fn, th
        for i in range(len(wps) - 1):
            p0, g0, f0, pl0, fn0, th0 = wps[i]
            p1, g1, f1, pl1, fn1, th1 = wps[i + 1]
            if p0 <= p <= p1:
                t = smooth01((p - p0) / max(1e-5, p1 - p0))
                return (
                    lerp_v(g0, g1, t),
                    lerp_v(f0, f1, t).normalized(),
                    lerp_v(pl0, pl1, t).normalized(),
                    lerp_finger_spec(fn0, fn1, t),
                    lerp_thumb_spec(th0, th1, t),
                )
        _, g, f, pl, fn, th = wps[-1]
        return Vector(g), Vector(f), Vector(pl), fn, th

    def make_hold_fn(wid):
        def fn(f):
            t = (f - 1) / 30.0
            br = math.sin(t * math.tau) * 0.0020
            pose_weapon_hold(rig, cal, wid, r_delta=(0.0, 0.0, br), l_delta=(0.0, 0.0, br * 1.15))
        return fn

    def make_reload_fn(wid, wps, total_frames=48.0, r_shift_fn=None):
        h = WEAP_HOLDS[wid]
        def fn(f):
            p = (f - 1) / total_frames
            lg, lf, lpl, lfn, lth = eval_l_wps(wps, p)
            rg = Vector(h["r_grip"]) + (Vector(r_shift_fn(p)) if r_shift_fn else Vector((0, 0, 0)))
            pose_from_palm_targets(
                rig, cal,
                rg, h["r_fwd"], h["r_palm"], h["r_off"], h["r_fingers"], h["r_thumb"],
                lg, lf, lpl, h["l_off"], lfn, lth,
                sh_r=h.get("sh_r", SH_R_DEFAULT),
                sh_l=h.get("sh_l", SH_L_DEFAULT),
                pole_r=h.get("pole_r", POLE_R_DEFAULT),
                pole_l=h.get("pole_l", POLE_L_DEFAULT),
            )
        return fn

    # ==========================================================================
    # 1. HOLD CLIPS (5 weapon-specific + idle_hold legacy alias) = 6 clips
    # ==========================================================================
    for wid in ("akm", "rpd", "b41", "m79", "k54"):
        build_action_from_fn(rig, f"hold_{wid}", make_hold_fn(wid), [1, 9, 16, 24, 31])
    build_action_from_fn(rig, "idle_hold", make_hold_fn("akm"), [1, 16, 31])

    # ==========================================================================
    # 2. DRY / FULL RELOAD CLIPS (5 weapon-specific + reload_rifle alias) = 6 clips
    # ==========================================================================

    # AKM Dry Reload (49 frames = 2.0s; matched to FPViewmodelAnimator.gd p milestones)
    ak = WEAP_HOLDS["akm"]
    akm_dry_wps = [
        (0.00, ak["l_grip"], ak["l_fwd"], ak["l_palm"], ak["l_fingers"], ak["l_thumb"]),
        (0.18, (-0.012, 0.140, -0.105), (0.35, 0.90, 0.10), (0.94, -0.22, 0.24), FINGERS_FIRM_L, THUMB_FIRM_L),
        (0.42, (-0.088, 0.115, -0.175), (0.24, 0.88, -0.24), (0.88, -0.20, 0.40), FINGERS_OPEN,   THUMB_OPEN),
        (0.52, (-0.072, 0.125, -0.165), (0.32, 0.88, 0.10), (0.90, -0.20, 0.35), FINGERS_FIRM_L, THUMB_FIRM_L),
        (0.71, (-0.010, 0.140, -0.098), (0.38, 0.88, 0.20), (0.94, -0.22, 0.26), FINGERS_FIRM_L, THUMB_FIRM_L),
        # Reach over/up to right-side AKM charging handle (BoltCarrier at X=+0.036, Y=+0.105, Z=+0.027)
        (0.79, ( 0.028, 0.115,  0.034), (0.74, 0.62, -0.18), (0.32, -0.18, -0.92), FINGERS_PINCH_L, THUMB_PINCH_L),
        (0.86, ( 0.028, 0.042,  0.032), (0.76, 0.58, -0.18), (0.32, -0.18, -0.92), FINGERS_PINCH_L, THUMB_PINCH_L),
        (1.00, ak["l_grip"], ak["l_fwd"], ak["l_palm"], ak["l_fingers"], ak["l_thumb"]),
    ]
    build_action_from_fn(rig, "reload_akm", make_reload_fn("akm", akm_dry_wps), [1, 5, 10, 15, 21, 26, 31, 35, 39, 43, 49])
    build_action_from_fn(rig, "reload_rifle", make_reload_fn("akm", akm_dry_wps), [1, 10, 21, 35, 39, 49])

    # RPD Dry Reload (49 frames = 2.0s: open TopCover -> swap 100-rd DrumMag -> close TopCover -> rack Bolt)
    rp = WEAP_HOLDS["rpd"]
    rpd_wps = [
        (0.00, rp["l_grip"], rp["l_fwd"], rp["l_palm"], rp["l_fingers"], rp["l_thumb"]),
        (0.08, (-0.018, 0.055,  0.056), (0.55, 0.78, 0.22), (0.42, -0.10, -0.90), FINGERS_PINCH_L, THUMB_PINCH_L),
        (0.20, (-0.020, 0.160,  0.155), (0.42, 0.76, 0.46), (0.52,  0.10, -0.84), FINGERS_OPEN,    THUMB_OPEN),
        (0.28, (-0.058, 0.142, -0.115), (0.48, 0.84, 0.18), (0.86, -0.15,  0.48), FINGERS_FIRM_L,  THUMB_FIRM_L),
        (0.45, (-0.118, 0.120, -0.180), (0.30, 0.84, -0.24), (0.82, -0.10, 0.55), FINGERS_OPEN,    THUMB_OPEN),
        (0.54, (-0.102, 0.130, -0.168), (0.36, 0.86, 0.10), (0.86, -0.12,  0.48), FINGERS_FIRM_L,  THUMB_FIRM_L),
        (0.73, (-0.052, 0.142, -0.108), (0.50, 0.84, 0.20), (0.86, -0.15,  0.48), FINGERS_FIRM_L,  THUMB_FIRM_L),
        (0.80, (-0.018, 0.135,  0.142), (0.48, 0.78, 0.34), (0.35, -0.10, -0.92), FINGERS_OPEN,    THUMB_OPEN),
        (0.89, (-0.015, 0.085,  0.064), (0.52, 0.80, 0.10), (0.35, -0.10, -0.92), FINGERS_OPEN,    THUMB_OPEN),
        (0.94, ( 0.024, 0.075,  0.022), (0.76, 0.60, -0.18), (0.34, -0.18, -0.92), FINGERS_PINCH_L, THUMB_PINCH_L),
        (1.00, rp["l_grip"], rp["l_fwd"], rp["l_palm"], rp["l_fingers"], rp["l_thumb"]),
    ]
    build_action_from_fn(rig, "reload_rpd", make_reload_fn("rpd", rpd_wps), [1, 5, 11, 15, 22, 27, 36, 39, 43, 46, 49])

    # B41 RPG-7 Reload (49 frames: right hand stays on front trigger grip; left hand loads PG-7V warhead into front bore!)
    b4 = WEAP_HOLDS["b41"]
    b41_wps = [
        (0.00, b4["l_grip"], b4["l_fwd"], b4["l_palm"], b4["l_fingers"], b4["l_thumb"]),
        (0.22, (-0.145, 0.060, -0.185), (0.18, 0.86, -0.44), (0.90, -0.15, 0.35), FINGERS_OPEN,   THUMB_OPEN),
        (0.32, (-0.032, 0.560, -0.010), (0.38, 0.88,  0.20), (0.92, -0.22, 0.28), FINGERS_FIRM_L, THUMB_FIRM_L),
        (0.55, (-0.030, 0.440, -0.008), (0.38, 0.88,  0.20), (0.92, -0.22, 0.28), FINGERS_FIRM_L, THUMB_FIRM_L),
        (0.78, (-0.028, 0.340, -0.012), (0.40, 0.88,  0.18), (0.92, -0.22, 0.28), FINGERS_FIRM_L, THUMB_FIRM_L),
        (1.00, b4["l_grip"], b4["l_fwd"], b4["l_palm"], b4["l_fingers"], b4["l_thumb"]),
    ]
    build_action_from_fn(rig, "reload_b41", make_reload_fn("b41", b41_wps), [1, 6, 12, 16, 27, 38, 43, 49])

    # M79 40mm Break-Action Reload (49 frames: tilt forend down -> eject spent shell -> load fresh 40mm -> snap barrel shut)
    m7 = WEAP_HOLDS["m79"]
    m79_wps = [
        (0.00, m7["l_grip"], m7["l_fwd"], m7["l_palm"], m7["l_fingers"], m7["l_thumb"]),
        (0.22, (-0.004, 0.215, -0.148), (0.42, 0.84, -0.32), (0.44, -0.14, 0.88), FINGERS_CRADLE_L, THUMB_HANDGUARD_L),
        (0.32, (-0.014, 0.048, -0.018), (0.45, 0.86,  0.20), (0.92, -0.24, 0.26), FINGERS_PINCH_L,  THUMB_PINCH_L),
        (0.45, (-0.095, -0.040, -0.135), (0.28, 0.86, -0.36), (0.88, -0.20, 0.40), FINGERS_OPEN,    THUMB_OPEN),
        (0.55, (-0.072, -0.015, -0.075), (0.38, 0.90,  0.18), (0.92, -0.20, 0.30), FINGERS_PINCH_L, THUMB_PINCH_L),
        (0.75, (-0.012, 0.052, -0.016), (0.46, 0.86,  0.22), (0.92, -0.24, 0.26), FINGERS_PINCH_L,  THUMB_PINCH_L),
        (0.84, (-0.004, 0.220, -0.125), (0.42, 0.86, -0.18), (0.44, -0.14, 0.88), FINGERS_CRADLE_L, THUMB_HANDGUARD_L),
        (0.95, ( 0.000, 0.232, -0.020), (0.38, 0.91,  0.22), (0.44, -0.14, 0.88), FINGERS_CRADLE_L, THUMB_HANDGUARD_L),
        (1.00, m7["l_grip"], m7["l_fwd"], m7["l_palm"], m7["l_fingers"], m7["l_thumb"]),
    ]
    build_action_from_fn(rig, "reload_m79", make_reload_fn("m79", m79_wps), [1, 6, 11, 16, 22, 27, 36, 41, 46, 49])

    # K54 Pistol Dry Reload (49 frames: drop mag -> slam fresh 8-rd mag up -> rack/release Slide -> return)
    k5 = WEAP_HOLDS["k54"]
    k54_dry_wps = [
        (0.00, k5["l_grip"], k5["l_fwd"], k5["l_palm"], k5["l_fingers"], k5["l_thumb"]),
        (0.32, (-0.095, -0.045, -0.145), (0.26, 0.88, -0.24), (0.88, -0.20, 0.40), FINGERS_OPEN,    THUMB_OPEN),
        (0.48, (-0.055, -0.032, -0.122), (0.36, 0.88,  0.18), (0.88, -0.22, 0.40), FINGERS_FIRM_L,  THUMB_FIRM_L),
        (0.74, (-0.008, -0.012, -0.088), (0.40, 0.84,  0.26), (0.44, -0.15, 0.88), FINGERS_FIRM_L,  THUMB_FIRM_L),
        # Overhand pinch & rack K54 Slide (Y=0.02..0.05, Z=+0.028)
        (0.82, (-0.012,  0.038,  0.032), (0.62, 0.74,  0.18), (0.58, -0.20, -0.78), FINGERS_PINCH_L, THUMB_PINCH_L),
        (0.92, (-0.014, -0.004,  0.030), (0.62, 0.74,  0.18), (0.58, -0.20, -0.78), FINGERS_PINCH_L, THUMB_PINCH_L),
        (1.00, k5["l_grip"], k5["l_fwd"], k5["l_palm"], k5["l_fingers"], k5["l_thumb"]),
    ]
    build_action_from_fn(rig, "reload_k54", make_reload_fn("k54", k54_dry_wps), [1, 8, 16, 24, 36, 40, 45, 49])

    # ==========================================================================
    # 3. SHARED TACTICAL ACTION CLIPS = 4 clips (completes 16 legacy clips!)
    # ==========================================================================
    def anim_fire_recoil(f):
        s = math.sin(((f - 1) / 6.0) * math.pi)
        r_fn = lerp_finger_spec(FINGERS_RIFLE_R, FINGERS_TRIGGER_PULL_R, s)
        pose_weapon_hold(rig, cal, "akm", r_delta=(0.0, -0.012 * s, 0.004 * s), l_delta=(0.0, -0.010 * s, 0.005 * s), r_fingers_override=r_fn)
    build_action_from_fn(rig, "fire_recoil", anim_fire_recoil, [1, 3, 7])

    def anim_grenade(f):
        p = (f - 1) / 20.0
        rg = Vector(ak["r_grip"]) + Vector((0.035 * math.sin(p * math.pi), -0.018, -0.055 * math.sin(p * math.pi)))
        if p < 0.45:
            t = smooth01(p / 0.45)
            lg = lerp_v(ak["l_grip"], (-0.15, 0.02, 0.12), t)
            lfn = lerp_finger_spec(ak["l_fingers"], FINGERS_FIRM_L, t)
            lth = lerp_thumb_spec(ak["l_thumb"], THUMB_FIRM_L, t)
        elif p < 0.72:
            t = smooth01((p - 0.45) / 0.27)
            lg = lerp_v((-0.15, 0.02, 0.12), (-0.02, 0.36, 0.10), t)
            ot = smooth01((p - 0.56) / 0.14)
            lfn = lerp_finger_spec(FINGERS_FIRM_L, FINGERS_OPEN, ot)
            lth = lerp_thumb_spec(THUMB_FIRM_L, THUMB_OPEN, ot)
        else:
            t = smooth01((p - 0.72) / 0.28)
            lg = lerp_v((-0.02, 0.36, 0.10), ak["l_grip"], t)
            lfn = lerp_finger_spec(FINGERS_OPEN, ak["l_fingers"], t)
            lth = lerp_thumb_spec(THUMB_OPEN, ak["l_thumb"], t)
        pose_from_palm_targets(
            rig, cal,
            rg, ak["r_fwd"], ak["r_palm"], ak["r_off"], ak["r_fingers"], ak["r_thumb"],
            lg, (0.25, 0.90, 0.28), (0.65, 0.20, 0.72), ak["l_off"], lfn, lth,
        )
    build_action_from_fn(rig, "grenade_throw", anim_grenade, [1, 6, 10, 14, 17, 21])

    def anim_bandage(f):
        p = (f - 1) / 24.0
        ang = p * math.tau * 2.0
        rg = Vector((0.035, 0.135, -0.035))
        lg = Vector((-0.015 + math.cos(ang) * 0.045, 0.175 + math.sin(ang) * 0.025, -0.025 + math.sin(ang) * 0.045))
        pose_from_palm_targets(
            rig, cal,
            rg, (-0.65, 0.72, 0.22), (-0.45, -0.25, 0.85), (0.0, 0.072, 0.034), FINGERS_OPEN, THUMB_OPEN,
            lg, ( 0.65, 0.70, 0.20), ( 0.65, -0.20, -0.72), (0.0, 0.072, 0.034), FINGERS_PINCH_L, THUMB_PINCH_L,
        )
    build_action_from_fn(rig, "bandage_wrap", anim_bandage, [1, 7, 13, 19, 25])

    def anim_sprint(f):
        t = (f - 1) / 16.0
        sw = math.sin(t * math.tau) * 0.012
        pose_weapon_hold(rig, cal, "akm", r_delta=(-0.010, -0.010, -0.018 + sw), l_delta=(0.018, -0.018, -0.022 - sw))
    build_action_from_fn(rig, "sprint_low", anim_sprint, [1, 5, 9, 13, 17])

    # ==========================================================================
    # 4. NEW v3.8.0 TACTICAL RELOAD CLIPS (Chambered Round -> NO Bolt/Slide Rack!) = 2 clips
    # ==========================================================================

    # reload_akm_tac (41 frames = 1.67s: swap mag & return straight to wooden handguard, SKIPS bolt rack!)
    akm_tac_wps = [
        (0.00, ak["l_grip"], ak["l_fwd"], ak["l_palm"], ak["l_fingers"], ak["l_thumb"]),
        (0.20, (-0.012, 0.140, -0.105), (0.35, 0.90, 0.10), (0.94, -0.22, 0.24), FINGERS_FIRM_L, THUMB_FIRM_L),
        (0.46, (-0.088, 0.115, -0.175), (0.24, 0.88, -0.24), (0.88, -0.20, 0.40), FINGERS_OPEN,   THUMB_OPEN),
        (0.58, (-0.072, 0.125, -0.165), (0.32, 0.88, 0.10), (0.90, -0.20, 0.35), FINGERS_FIRM_L, THUMB_FIRM_L),
        (0.80, (-0.010, 0.140, -0.095), (0.38, 0.88, 0.22), (0.94, -0.22, 0.26), FINGERS_FIRM_L, THUMB_FIRM_L),
        (1.00, ak["l_grip"], ak["l_fwd"], ak["l_palm"], ak["l_fingers"], ak["l_thumb"]),
    ]
    build_action_from_fn(rig, "reload_akm_tac", make_reload_fn("akm", akm_tac_wps, total_frames=40.0), [1, 5, 10, 18, 24, 33, 41])

    # reload_k54_tac (37 frames = 1.50s: swap mag, palm-tap seat, return straight to 2-hand hold, SKIPS slide release!)
    k54_tac_wps = [
        (0.00, k5["l_grip"], k5["l_fwd"], k5["l_palm"], k5["l_fingers"], k5["l_thumb"]),
        (0.32, (-0.095, -0.045, -0.145), (0.26, 0.88, -0.24), (0.88, -0.20, 0.40), FINGERS_OPEN,   THUMB_OPEN),
        (0.52, (-0.055, -0.032, -0.122), (0.36, 0.88,  0.18), (0.88, -0.22, 0.40), FINGERS_FIRM_L, THUMB_FIRM_L),
        (0.78, (-0.008, -0.010, -0.084), (0.40, 0.84,  0.28), (0.44, -0.15, 0.88), FINGERS_FIRM_L, THUMB_FIRM_L),
        (1.00, k5["l_grip"], k5["l_fwd"], k5["l_palm"], k5["l_fingers"], k5["l_thumb"]),
    ]
    build_action_from_fn(rig, "reload_k54_tac", make_reload_fn("k54", k54_tac_wps, total_frames=36.0), [1, 7, 13, 20, 29, 37])

    # ==========================================================================
    # 5. NEW v3.8.0 WEIGHTY PER-WEAPON DRAW CLIPS = 5 clips
    # ==========================================================================
    def make_draw_fn(wid, total_frames, r_start_off, l_start_off, l_mid_off=None, overshoot_z=0.010):
        h = WEAP_HOLDS[wid]
        r_end = Vector(h["r_grip"])
        l_end = Vector(h["l_grip"])
        r_start = r_end + Vector(r_start_off)
        l_start = l_end + Vector(l_start_off)
        l_mid = (l_end + Vector(l_mid_off)) if l_mid_off else None

        def fn(f):
            p = (f - 1) / float(total_frames)
            # Crisp weighted ease-out with subtle MilSim inertia overshoot & settle at p=0.78..1.0
            if p < 0.78:
                u = smooth01(p / 0.78)
                over = math.sin(u * math.pi) * overshoot_z
                rg = lerp_v(r_start, r_end, u) + Vector((0.0, 0.0, over))
                if l_mid is not None:
                    if u < 0.5:
                        lg = lerp_v(l_start, l_mid, smooth01(u * 2.0))
                    else:
                        lg = lerp_v(l_mid, l_end, smooth01((u - 0.5) * 2.0))
                else:
                    lg = lerp_v(l_start, l_end, u) + Vector((0.0, 0.0, over * 1.15))
                lfn = lerp_finger_spec(FINGERS_OPEN, h["l_fingers"], smooth01(min(1.0, p / 0.65)))
                lth = lerp_thumb_spec(THUMB_OPEN, h["l_thumb"], smooth01(min(1.0, p / 0.65)))
            else:
                # Settle into exact hold_<wid>
                v = smooth01((p - 0.78) / 0.22)
                dip = -math.sin(v * math.pi) * (overshoot_z * 0.45)
                rg = r_end + Vector((0.0, 0.0, dip))
                lg = l_end + Vector((0.0, 0.0, dip * 1.1))
                lfn = h["l_fingers"]
                lth = h["l_thumb"]

            pose_from_palm_targets(
                rig, cal,
                rg, h["r_fwd"], h["r_palm"], h["r_off"], h["r_fingers"], h["r_thumb"],
                lg, h["l_fwd"], h["l_palm"], h["l_off"], lfn, lth,
                sh_r=h.get("sh_r", SH_R_DEFAULT),
                sh_l=h.get("sh_l", SH_L_DEFAULT),
                pole_r=h.get("pole_r", POLE_R_DEFAULT),
                pole_l=h.get("pole_l", POLE_L_DEFAULT),
            )
        return fn

    # AKM: crisp standard rifle raise (19 frames = 0.75s)
    build_action_from_fn(rig, "draw_akm", make_draw_fn("akm", 18, (0.02, -0.04, -0.14), (-0.05, -0.06, -0.16), overshoot_z=0.010), [1, 5, 10, 15, 19])
    # RPD: heavy 7.4kg LMG heave from hip (27 frames = 1.08s)
    build_action_from_fn(rig, "draw_rpd", make_draw_fn("rpd", 26, (0.04, -0.06, -0.19), (-0.08, -0.08, -0.22), (-0.03, -0.02, -0.06), overshoot_z=0.018), [1, 6, 13, 21, 27])
    # B41: weighty RPG-7 shoulder hoist (29 frames = 1.17s)
    build_action_from_fn(rig, "draw_b41", make_draw_fn("b41", 28, (0.05, -0.08, -0.18), (-0.12, -0.08, -0.18), (-0.06, -0.03, -0.05), overshoot_z=0.016), [1, 7, 15, 23, 29])
    # M79: brisk grenadier raise (21 frames = 0.83s)
    build_action_from_fn(rig, "draw_m79", make_draw_fn("m79", 20, (0.02, -0.04, -0.15), (-0.06, -0.06, -0.17), overshoot_z=0.012), [1, 6, 11, 16, 21])
    # K54: snappy sidearm draw & two-hand snap-in (15 frames = 0.58s)
    build_action_from_fn(rig, "draw_k54", make_draw_fn("k54", 14, (0.05, -0.06, -0.16), (-0.12, -0.05, -0.15), (-0.05, -0.02, -0.04), overshoot_z=0.008), [1, 4, 8, 12, 15])

    # ==========================================================================
    # 6. NEW v3.8.0 AUTHENTIC MILSIM INSPECT / MAG-CHECK CLIPS = 5 clips
    # ==========================================================================
    def make_inspect_fn(wid, total_frames, l_wps, r_roll_deg=24.0, r_lift=(0.0, 0.02, 0.018)):
        h = WEAP_HOLDS[wid]
        r_base_palm = Vector(h["r_palm"]).normalized()
        r_base_fwd = Vector(h["r_fwd"]).normalized()
        def fn(f):
            p = (f - 1) / float(total_frames)
            # Smooth trapezoid inspect cant: roll weapon inward to showcase receiver/wood/steel, then return cleanly
            if p < 0.18:
                cw = smooth01(p / 0.18)
            elif p < 0.82:
                cw = 1.0
            else:
                cw = 1.0 - smooth01((p - 0.82) / 0.18)
            q_cant = Quaternion(Vector((0.0, 1.0, 0.0)), math.radians(r_roll_deg * cw))
            rg = Vector(h["r_grip"]) + Vector(r_lift) * cw
            rf = (q_cant @ r_base_fwd).normalized()
            rpl = (q_cant @ r_base_palm).normalized()

            lg, lf, lpl, lfn, lth = eval_l_wps(l_wps, p)
            pose_from_palm_targets(
                rig, cal,
                rg, rf, rpl, h["r_off"], h["r_fingers"], h["r_thumb"],
                lg, lf, lpl, h["l_off"], lfn, lth,
                sh_r=h.get("sh_r", SH_R_DEFAULT),
                sh_l=h.get("sh_l", SH_L_DEFAULT),
                pole_r=h.get("pole_r", POLE_R_DEFAULT),
                pole_l=h.get("pole_l", POLE_L_DEFAULT),
            )
        return fn

    # inspect_akm (61 frames = 2.5s): cant receiver inward, left hand checks mag seating firmly, returns to handguard
    insp_akm_wps = [
        (0.00, ak["l_grip"], ak["l_fwd"], ak["l_palm"], ak["l_fingers"], ak["l_thumb"]),
        (0.24, (-0.015, 0.145, -0.105), (0.36, 0.90, 0.12), (0.94, -0.22, 0.24), FINGERS_FIRM_L,   THUMB_FIRM_L),
        (0.42, (-0.012, 0.142, -0.095), (0.36, 0.90, 0.18), (0.94, -0.22, 0.24), FINGERS_FIRM_L,   THUMB_FIRM_L),
        (0.62, (-0.025, 0.205, -0.045), (0.38, 0.90, 0.16), (0.55, -0.16, 0.82), FINGERS_OPEN,     THUMB_OPEN),
        (0.84, ak["l_grip"], ak["l_fwd"], ak["l_palm"], ak["l_fingers"], ak["l_thumb"]),
        (1.00, ak["l_grip"], ak["l_fwd"], ak["l_palm"], ak["l_fingers"], ak["l_thumb"]),
    ]
    build_action_from_fn(rig, "inspect_akm", make_inspect_fn("akm", 60, insp_akm_wps, 26.0, (-0.012, 0.018, 0.016)), [1, 10, 18, 28, 38, 50, 61])

    # inspect_rpd (65 frames = 2.67s): tilt heavy RPD, left hand drops to pat/verify 100-rd green drum latch, returns
    insp_rpd_wps = [
        (0.00, rp["l_grip"], rp["l_fwd"], rp["l_palm"], rp["l_fingers"], rp["l_thumb"]),
        (0.26, (-0.062, 0.148, -0.122), (0.46, 0.84, 0.18), (0.86, -0.15, 0.48), FINGERS_FIRM_L,   THUMB_FIRM_L),
        (0.48, (-0.056, 0.145, -0.106), (0.48, 0.84, 0.22), (0.86, -0.15, 0.48), FINGERS_FIRM_L,   THUMB_FIRM_L),
        (0.72, (-0.032, 0.235, -0.055), (0.42, 0.88, 0.16), (0.52, -0.14, 0.84), FINGERS_OPEN,     THUMB_OPEN),
        (0.88, rp["l_grip"], rp["l_fwd"], rp["l_palm"], rp["l_fingers"], rp["l_thumb"]),
        (1.00, rp["l_grip"], rp["l_fwd"], rp["l_palm"], rp["l_fingers"], rp["l_thumb"]),
    ]
    build_action_from_fn(rig, "inspect_rpd", make_inspect_fn("rpd", 64, insp_rpd_wps, 20.0, (-0.010, 0.014, 0.014)), [1, 10, 18, 32, 46, 56, 65])

    # inspect_b41 (65 frames = 2.67s): tilt launcher, left hand reaches forward to check PG-7V warhead nosecone seating, returns
    insp_b41_wps = [
        (0.00, b4["l_grip"], b4["l_fwd"], b4["l_palm"], b4["l_fingers"], b4["l_thumb"]),
        (0.28, (-0.048, 0.280, -0.042), (0.38, 0.90, 0.18), (0.90, -0.20, 0.34), FINGERS_OPEN,     THUMB_OPEN),
        (0.50, (-0.038, 0.420, -0.018), (0.40, 0.88, 0.20), (0.92, -0.22, 0.28), FINGERS_PINCH_L,  THUMB_PINCH_L),
        (0.72, (-0.068, 0.180, -0.085), (0.28, 0.92, 0.04), (0.94, -0.18, 0.24), FINGERS_OPEN,     THUMB_OPEN),
        (0.90, b4["l_grip"], b4["l_fwd"], b4["l_palm"], b4["l_fingers"], b4["l_thumb"]),
        (1.00, b4["l_grip"], b4["l_fwd"], b4["l_palm"], b4["l_fingers"], b4["l_thumb"]),
    ]
    build_action_from_fn(rig, "inspect_b41", make_inspect_fn("b41", 64, insp_b41_wps, 18.0, (-0.014, -0.010, 0.018)), [1, 10, 20, 34, 48, 58, 65])

    # inspect_m79 (61 frames = 2.5s): cant M79, left hand slides back to verify breech latch & brass hinge, returns
    insp_m79_wps = [
        (0.00, m7["l_grip"], m7["l_fwd"], m7["l_palm"], m7["l_fingers"], m7["l_thumb"]),
        (0.26, (-0.024, 0.075, -0.028), (0.44, 0.88, 0.18), (0.86, -0.20, 0.46), FINGERS_PINCH_L,  THUMB_PINCH_L),
        (0.50, (-0.020, 0.045, -0.016), (0.46, 0.86, 0.22), (0.86, -0.20, 0.46), FINGERS_PINCH_L,  THUMB_PINCH_L),
        (0.72, (-0.018, 0.165, -0.042), (0.40, 0.90, 0.14), (0.50, -0.14, 0.85), FINGERS_OPEN,     THUMB_OPEN),
        (0.88, m7["l_grip"], m7["l_fwd"], m7["l_palm"], m7["l_fingers"], m7["l_thumb"]),
        (1.00, m7["l_grip"], m7["l_fwd"], m7["l_palm"], m7["l_fingers"], m7["l_thumb"]),
    ]
    build_action_from_fn(rig, "inspect_m79", make_inspect_fn("m79", 60, insp_m79_wps, 26.0, (-0.010, 0.016, 0.016)), [1, 10, 18, 30, 44, 54, 61])

    # inspect_k54 (57 frames = 2.33s): cant TT-33 pistol inward, left hand checks slide serrations (press-check) & mag base, returns
    insp_k54_wps = [
        (0.00, k5["l_grip"], k5["l_fwd"], k5["l_palm"], k5["l_fingers"], k5["l_thumb"]),
        (0.24, (-0.022,  0.032,  0.028), (0.58, 0.78, 0.18), (0.62, -0.20, -0.76), FINGERS_PINCH_L, THUMB_PINCH_L),
        (0.42, (-0.022,  0.016,  0.026), (0.58, 0.78, 0.18), (0.62, -0.20, -0.76), FINGERS_PINCH_L, THUMB_PINCH_L),
        (0.64, (-0.014, -0.008, -0.084), (0.42, 0.84, 0.24), (0.44, -0.15,  0.88), FINGERS_FIRM_L,  THUMB_FIRM_L),
        (0.86, k5["l_grip"], k5["l_fwd"], k5["l_palm"], k5["l_fingers"], k5["l_thumb"]),
        (1.00, k5["l_grip"], k5["l_fwd"], k5["l_palm"], k5["l_fingers"], k5["l_thumb"]),
    ]
    build_action_from_fn(rig, "inspect_k54", make_inspect_fn("k54", 56, insp_k54_wps, 30.0, (-0.014, 0.018, 0.018)), [1, 9, 16, 26, 38, 48, 57])


def export_fp_arms_glb(rig):
    for tr in rig.animation_data.nla_tracks:
        tr.mute = False
    bsc.reset_pose(rig)
    bpy.context.scene.frame_set(1)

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
    # Use glTF animation size optimization if supported in Blender 5.3
    try:
        bpy.ops.export_scene.gltf(**export_kwargs, export_optimize_animation_size=True)
    except TypeError:
        bpy.ops.export_scene.gltf(**export_kwargs)

    n_polys = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH")
    n_anims = len(rig.animation_data.nla_tracks)
    names = [t.name for t in rig.animation_data.nla_tracks]
    size_kb = os.path.getsize(out_path) / 1024.0
    print(f"[FP_ARMS_V38_OK] {out_path}: {size_kb:.1f} KB polys={n_polys} bones={len(rig.data.bones)} anims={n_anims}")
    print(f"[FP_ARMS_V38_CLIPS] {names}")
    return out_path


# ==============================================================================
# VISUAL VERIFICATION PREVIEW RENDERER (Cycles CPU, Mounts ALL 5 Weapon GLBs)
# ==============================================================================

def _aim_cam(cam, loc, target):
    cam.location = Vector(loc)
    d = (Vector(target) - Vector(loc)).normalized()
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()


def render_5_weapon_previews(rig, cal, out_dir):
    """
    Mount each of the 5 actual weapon GLBs onto the live FP_Arms_Rig (AFTER export!),
    pose the exact hold_<wid>, and render:
      - fp_v38_<wid>.png       (Exact Godot FP hip_pos camera perspective)
      - fp_v38_<wid>_hands.png (Close-up 3/4 hand & finger inspection shot)
      - fp_v38_<wid>_ads.png   (Exact Godot ADS sight-picture shot to verify 0 sight obstruction)
    """
    os.makedirs(out_dir, exist_ok=True)
    # Exact hip_pos and ads_pos from data/weapons.json (Godot coords -> Blender camera pos = (-hx, hz, -hy))
    WEAP_CAMS = {
        "akm": ("akm_rifle.glb",    (-0.145, -0.34, 0.155), (0.0, -0.225, 0.0655), (0.00, 0.08, -0.04)),
        "rpd": ("rpd_lmg.glb",      (-0.160, -0.36, 0.175), (0.0, -0.260, 0.0750), (0.00, 0.10, -0.04)),
        "b41": ("b41_rpg7.glb",     (-0.170, -0.28, 0.180), (0.0, -0.180, 0.1240), (-0.02, 0.08, -0.11)),
        "m79": ("m79_launcher.glb", (-0.150, -0.31, 0.165), (0.0, -0.180, 0.1200), (0.00, 0.08, -0.03)),
        "k54": ("k54_pistol.glb",   (-0.135, -0.32, 0.145), (0.0, -0.220, 0.0440), (0.00, 0.01, -0.03)),
    }

    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 16
    sc.cycles.use_denoising = False
    sc.render.resolution_x = 768
    sc.render.resolution_y = 432

    if not sc.world:
        sc.world = bpy.data.worlds.new("PreviewWorld")
    sc.world.use_nodes = True
    bg = sc.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.34, 0.38, 0.42, 1.0)
        bg.inputs[1].default_value = 1.25

    cam_d = bpy.data.cameras.new("PreviewCam")
    cam_d.clip_start = 0.01
    cam = bpy.data.objects.new("PreviewCam", cam_d)
    sc.collection.objects.link(cam)
    sc.camera = cam

    l_key_d = bpy.data.lights.new("KeySun", "SUN")
    l_key_d.energy = 3.2
    l_key = bpy.data.objects.new("KeySun", l_key_d)
    sc.collection.objects.link(l_key)
    _aim_cam(l_key, (0.8, -0.6, 1.2), (0, 0, 0))

    l_fill_d = bpy.data.lights.new("FillSun", "SUN")
    l_fill_d.energy = 1.4
    l_fill = bpy.data.objects.new("FillSun", l_fill_d)
    sc.collection.objects.link(l_fill)
    _aim_cam(l_fill, (-0.9, -0.4, 0.4), (0, 0, 0))

    # Mute NLA tracks during preview posing so manual hold pose takes immediate effect
    for tr in rig.animation_data.nla_tracks:
        tr.mute = True

    base_objs = set(bpy.data.objects)
    for wid, (w_glb, hip_cam, ads_cam, focus_pt) in WEAP_CAMS.items():
        # Import weapon GLB temporarily
        bpy.ops.import_scene.gltf(filepath=os.path.join(WEAP_OUT_DIR, w_glb))
        weap_objs = [o for o in bpy.data.objects if o not in base_objs]

        # Pose exact hold_<wid>
        bsc.reset_pose(rig)
        bpy.context.view_layer.update()
        pose_weapon_hold(rig, cal, wid)
        bpy.context.view_layer.update()

        # 1) Exact Godot FP Hip View (72 deg vertical FOV = matches Godot Camera3D keep_height!)
        cam_d.type = "PERSP"
        cam_d.sensor_fit = "VERTICAL"
        cam_d.angle = math.radians(72.0)
        _aim_cam(cam, hip_cam, (hip_cam[0], hip_cam[1] + 1.0, hip_cam[2]))
        sc.render.filepath = os.path.join(out_dir, f"fp_v38_{wid}.png")
        bpy.ops.render.render(write_still=True)

        # 2) Close-Up 3/4 Hand & Finger Inspection View (right-front 3/4 showing trigger finger + left wrap!)
        cam_d.sensor_fit = "HORIZONTAL"
        cam_d.lens = 45.0
        if wid == "k54":
            _aim_cam(cam, (0.22, 0.18, 0.07), focus_pt)
        else:
            _aim_cam(cam, (0.36, 0.24, 0.13), focus_pt)
        sc.render.filepath = os.path.join(out_dir, f"fp_v38_{wid}_hands.png")
        bpy.ops.render.render(write_still=True)

        # 2b) Close-Up Left-3/4 Inspection View (inspects BOTH thumbs & left palm contact!)
        if wid == "k54":
            _aim_cam(cam, (-0.22, 0.14, 0.08), focus_pt)
        else:
            _aim_cam(cam, (-0.34, 0.12, 0.14), focus_pt)
        sc.render.filepath = os.path.join(out_dir, f"fp_v38_{wid}_left.png")
        bpy.ops.render.render(write_still=True)

        # 3) Exact Godot ADS Sight-Picture View (54 deg vertical FOV)
        cam_d.sensor_fit = "VERTICAL"
        cam_d.angle = math.radians(54.0)
        _aim_cam(cam, ads_cam, (ads_cam[0], ads_cam[1] + 1.0, ads_cam[2]))
        sc.render.filepath = os.path.join(out_dir, f"fp_v38_{wid}_ads.png")
        bpy.ops.render.render(write_still=True)

        # Remove temporary weapon objects
        for o in weap_objs:
            bpy.data.objects.remove(o, do_unlink=True)
        for col in (bpy.data.meshes, bpy.data.materials, bpy.data.images):
            for item in list(col):
                if item.users == 0:
                    col.remove(item)

    print(f"[FP_ARMS_V38_PREVIEWS_OK] Rendered 15 views (FP + Hands + ADS x 5 weapons) to {out_dir}")


def build_v38_fp_arms(preview_dir=None):
    rig, human, cal = build_arms_rig_and_meshes()
    build_all_28_animations(rig, cal)
    out_path = export_fp_arms_glb(rig)
    if preview_dir:
        render_5_weapon_previews(rig, cal, preview_dir)
    return out_path


if __name__ == "__main__":
    build_v38_fp_arms()
