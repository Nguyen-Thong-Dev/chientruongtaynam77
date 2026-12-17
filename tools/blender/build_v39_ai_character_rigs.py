"""
Dedicated v3.9.0 Upgraded AI Skeletal Character Rig Builder (TN-390):
  - assets/models/characters/soldier_vn_body.glb
  - assets/models/characters/enemy_kr_body.glb

Preserves 100% of the frozen contract:
  - 53-bone MPFB2 anatomical Skeleton3D (head, hand_r, hand_l, etc., height 1.70m).
  - Exact 14 clip names:
      idle_ready, walk_tactical, run_combat, crouch_idle, crouch_walk,
      prone_idle, prone_crawl, aim_fire, reload, suppressed_duck,
      hit_flinch, downed_idle, death_front, death_back
  - 100% compatible with CharacterRigAnimator.HAND_R_ALIGN_QUAT = Quaternion(0.2567, 0.3305, -0.5848, 0.6949).

v3.9.0 Upgrades:
  - Exact analytical 2-bone IK for BOTH arms:
      * Right hand (hand_r) aligns exactly to desired weapon barrel vector via HAND_R_ALIGN_QUAT^-1
        and tucks cleanly into the right shoulder pocket.
      * Left hand (hand_l) tracks the exact live mounted AKM/rifle wooden handguard point
        (~0.29m forward along weapon barrel axis from hand_r) across all combat/locomotion/flinch clips!
  - Anatomical per-finger local-axis curl (zero kinked fingers) gripping pistol grip & handguard.
  - Smoother multi-keyframe hit_flinch stagger (preserving 2-hand grip) & grounded death_front/death_back
    with AUTO_CLAMPED Bezier easing on all 14 NLA clips.
  - Art Bible PBR: matte tanned SEA skin (roughness 0.76), To Chau olive / KR black fabric (0.88-0.93),
    lossless PNG normal/roughness maps (export_image_format='AUTO' + optimize_glb.ps1).
"""
import math
import os
import sys
import bpy
from mathutils import Vector, Matrix, Quaternion, Euler

PROJECT_ROOT = r"C:\ChienTruongTayNam77_FPS"
CHAR_OUT_DIR = os.path.join(PROJECT_ROOT, "assets", "models", "characters")
WEAP_DIR = os.path.join(PROJECT_ROOT, "assets", "models", "weapons")
sys.path.insert(0, os.path.join(PROJECT_ROOT, "tools", "blender"))
import build_v3_skeletal_characters as bsc

# Frozen CharacterRigAnimator.HAND_R_ALIGN_QUAT (Godot xyzw -> Blender wxyz!)
HAND_R_ALIGN_QUAT_BL = Quaternion((0.6949, 0.2567, 0.3305, -0.5848)).normalized()
HAND_R_ALIGN_MAT = HAND_R_ALIGN_QUAT_BL.to_matrix()
HAND_R_ALIGN_INV = HAND_R_ALIGN_MAT.transposed()

# Mounted AKM forend center in WeaponAlignPivot Godot-local coords:
# _base_weapon_pos = (0, 0.062, -0.055), scale = 0.92, AKM handguard local Godot = (0, -0.020, -0.252)
AKM_FOREND_IN_PIVOT = Vector((0.0, 0.062 - 0.020 * 0.92, -0.055 - 0.252 * 0.92))  # (0, +0.0436, -0.2868)


# ==============================================================================
# COMPACT ART-BIBLE PBR MATERIALS (256px non-color PNG -> compact ~1.0 MB GLBs!)
# ==============================================================================

def load_pbr_compact(filename, colorspace="sRGB", max_sz=256):
    fp = os.path.join(bsc.PBR_DIR, filename) if filename else ""
    if not fp or not os.path.exists(fp):
        return None
    img = bpy.data.images.load(fp, check_existing=True)
    img.colorspace_settings.name = colorspace
    if img.size[0] > max_sz or img.size[1] > max_sz:
        img.scale(max_sz, max_sz)
    img.pack()
    return img


def make_char_pbr(name, tint, metallic=0.0, rough=0.86, alb=None, nrm=None, rgh=None, uv_scale=4.0, nrm_str=0.55):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (*tint, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = rough
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (uv_scale, uv_scale, uv_scale)
    nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])

    im_a = load_pbr_compact(alb, "sRGB", 256)
    if im_a:
        ta = nt.nodes.new("ShaderNodeTexImage")
        ta.image = im_a
        nt.links.new(mp.outputs["Vector"], ta.inputs["Vector"])
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs["Factor"].default_value = 0.85
        mix.inputs[6].default_value = (*tint, 1.0)
        nt.links.new(ta.outputs["Color"], mix.inputs[7])
        nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])

    im_r = load_pbr_compact(rgh, "Non-Color", 256)
    if im_r:
        tr = nt.nodes.new("ShaderNodeTexImage")
        tr.image = im_r
        nt.links.new(mp.outputs["Vector"], tr.inputs["Vector"])
        mr = nt.nodes.new("ShaderNodeMapRange")
        mr.inputs["To Min"].default_value = max(0.55, rough - 0.10)
        mr.inputs["To Max"].default_value = min(0.96, rough + 0.08)
        nt.links.new(tr.outputs["Color"], mr.inputs["Value"])
        nt.links.new(mr.outputs["Result"], bsdf.inputs["Roughness"])

    im_n = load_pbr_compact(nrm, "Non-Color", 256)
    if im_n:
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = im_n
        nt.links.new(mp.outputs["Vector"], tn.inputs["Vector"])
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nm.inputs["Strength"].default_value = nrm_str
        nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def tune_soldier_materials_art_bible(human, faction="vn"):
    """Patch bsc.make_pbr_material to compact 256px textures & Art Bible skin roughness (0.76)."""
    orig_make = bsc.make_pbr_material
    def _compact_make(name, tint, metallic=0.0, rough=0.78, alb=None, nrm=None, rgh=None, uv_scale=3.0, nrm_str=0.55):
        if "Skin" in name:
            rough = 0.76
            metallic = 0.0
        return make_char_pbr(name, tint, metallic, rough, alb, nrm, rgh, uv_scale, nrm_str)
    bsc.make_pbr_material = _compact_make
    try:
        bsc.assign_soldier_materials(human, faction)
        return _compact_make
    finally:
        bsc.make_pbr_material = orig_make


# ==============================================================================
# ANALYTICAL 2-BONE ARM IK & ANATOMICAL LOCAL-AXIS FINGER CURL (FROM V3.8)
# ==============================================================================

def measure_char_arm_cal(rig):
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
        anat_z = to_idx.cross(anat_y).normalized() if side == "r" else anat_y.cross(to_idx).normalized()
        anat_x = anat_y.cross(anat_z).normalized()
        anat_z = anat_x.cross(anat_y).normalized()
        anat_rot = Matrix((anat_x, anat_y, anat_z)).transposed()

        ha_rest = ha.matrix_local.to_3x3().normalized()
        la_rest = la.matrix_local.to_3x3().normalized()
        cal[side] = {
            "L1": L1,
            "L2": L2,
            "hand_rest_ref": anat_rot.transposed() @ ha_rest,
            "la_to_ha_rest": la_rest.transposed() @ ha_rest,
        }
    return cal


def solve_anchored_arm_ik(rig, side, wrist_target, elbow_pole, desired_hand_rot3, cal):
    """
    Analytical 2-bone IK anchored at the LIVE posed shoulder (upperarm.head, driven by spine/clavicle!)
    with smooth forearm pronation/supination (zero wrist pinch, zero shoulder detachment!).
    """
    ua_n = f"upperarm_{side}"
    la_n = f"lowerarm_{side}"
    ha_n = f"hand_{side}"
    c = cal[side]
    L1, L2 = c["L1"], c["L2"]

    bpy.context.view_layer.update()
    pb_ua = rig.pose.bones[ua_n]
    pb_la = rig.pose.bones[la_n]
    pb_ha = rig.pose.bones[ha_n]
    pb_ua.rotation_mode = "QUATERNION"
    pb_la.rotation_mode = "QUATERNION"
    pb_ha.rotation_mode = "QUATERNION"

    S = pb_ua.head.copy()
    T = Vector(wrist_target)
    max_reach = (L1 + L2) * 0.985
    min_reach = abs(L1 - L2) + 0.045
    to_t = T - S
    d = to_t.length
    if d > max_reach:
        T = S + to_t.normalized() * max_reach
        to_t = T - S
        d = max_reach
    elif d < min_reach:
        T = S + (to_t.normalized() if d > 1e-5 else Vector((0.0, 1.0, 0.0))) * min_reach
        to_t = T - S
        d = min_reach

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
    pb_ua.location = (0.0, 0.0, 0.0)
    bpy.context.view_layer.update()

    # Smooth forearm pronation aligned to hand
    la_z_zero = (-ua_dir) - la_dir * (-ua_dir).dot(la_dir)
    if la_z_zero.length < 1e-4:
        la_z_zero = ua_z
    la_z_zero.normalize()

    la_ideal = desired_hand_rot3 @ c["la_to_ha_rest"].transposed()
    la_z_hand = la_ideal.col[2] - la_dir * la_ideal.col[2].dot(la_dir)
    if la_z_hand.length < 1e-4:
        la_z_hand = la_z_zero
    else:
        la_z_hand.normalize()

    dot_z = max(-1.0, min(1.0, la_z_zero.dot(la_z_hand)))
    signed_tw = math.atan2(la_z_zero.cross(la_z_hand).dot(la_dir), dot_z)
    la_z = (Quaternion(la_dir, max(-1.6, min(1.6, signed_tw)) * 0.68) @ la_z_zero).normalized()
    la_x = la_dir.cross(la_z).normalized()
    la_z = la_x.cross(la_dir).normalized()
    la_rot = Matrix((la_x, la_dir, la_z)).transposed()

    m_la = la_rot.to_4x4()
    m_la.translation = pb_ua.tail.copy()
    pb_la.matrix = m_la
    pb_la.location = (0.0, 0.0, 0.0)
    bpy.context.view_layer.update()

    m_ha = desired_hand_rot3.to_4x4()
    m_ha.translation = pb_la.tail.copy()
    pb_ha.matrix = m_ha
    pb_ha.location = (0.0, 0.0, 0.0)
    bpy.context.view_layer.update()
    return pb_ha.head.copy()


def hand_rot_from_anat(side, finger_dir, palm_normal, cal):
    hy = Vector(finger_dir).normalized()
    hz = Vector(palm_normal).normalized()
    hz = hz - hy * hz.dot(hy)
    if hz.length < 1e-5:
        hz = Vector((0.0, 0.0, 1.0)) - hy * hy.z
    hz.normalize()
    hx = hy.cross(hz).normalized()
    hz = hx.cross(hy).normalized()
    return Matrix((hx, hy, hz)).transposed() @ cal[side]["hand_rest_ref"]


def weapon_rot_from_aim(barrel_fwd_bl, wpn_up_hint=(0.0, 0.0, 1.0)):
    """
    Build 3x3 rotation R_wpn mapping Godot weapon local axes:
      local -Z -> barrel_fwd_bl
      local +Y -> wpn_up (perp to barrel_fwd)
      local +X -> weapon right
    So hand_r matrix = R_wpn @ HAND_R_ALIGN_INV guarantees CharacterRigAnimator mounts the weapon
    pointing EXACTLY along barrel_fwd_bl!
    """
    wz = -Vector(barrel_fwd_bl).normalized()
    wy = Vector(wpn_up_hint).normalized()
    wy = wy - wz * wy.dot(wz)
    if wy.length < 1e-5:
        wy = Vector((0.0, 0.0, 1.0)) - wz * wz.z
    wy.normalize()
    wx = wy.cross(wz).normalized()
    wy = wz.cross(wx).normalized()
    return Matrix((wx, wy, wz)).transposed()


def curl_ai_fingers_anatomical(rig, side, mode="rifle_r"):
    """True MPFB2 local-axis finger curl (MCP 15-64, PIP 20-72, DIP 10-40, zero twist)."""
    sgn = 1.0 if side == "r" else -1.0
    if mode == "rifle_r":
        specs = {
            "index":  (18.0, 52.0, 36.0),
            "middle": (54.0, 68.0, 34.0),
            "ring":   (58.0, 70.0, 36.0),
            "pinky":  (60.0, 68.0, 36.0),
        }
        th = (22.0, 22.0, 6.0, 22.0, 14.0)
    elif mode == "cradle_l":
        specs = {
            "index":  (42.0, 54.0, 28.0),
            "middle": (48.0, 60.0, 30.0),
            "ring":   (50.0, 62.0, 30.0),
            "pinky":  (50.0, 60.0, 30.0),
        }
        th = (24.0, 20.0, 4.0, 18.0, 12.0)
    elif mode == "mag_l":
        specs = {
            "index":  (50.0, 64.0, 32.0),
            "middle": (54.0, 66.0, 34.0),
            "ring":   (56.0, 66.0, 34.0),
            "pinky":  (56.0, 64.0, 34.0),
        }
        th = (20.0, 22.0, 6.0, 22.0, 14.0)
    else:  # relaxed / death
        specs = {
            "index":  (20.0, 26.0, 14.0),
            "middle": (22.0, 28.0, 14.0),
            "ring":   (24.0, 30.0, 16.0),
            "pinky":  (26.0, 30.0, 16.0),
        }
        th = (10.0, 8.0, 2.0, 12.0, 8.0)

    for fn, (mcp, pip, dip) in specs.items():
        for seg, ang in (("01", mcp), ("02", pip), ("03", dip)):
            pb = rig.pose.bones.get(f"{fn}_{seg}_{side}")
            if pb:
                pb.rotation_mode = "QUATERNION"
                pb.location = (0.0, 0.0, 0.0)
                pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0), math.radians(ang))

    abd, flx, prn, tmcp, tip = th
    pt1 = rig.pose.bones.get(f"thumb_01_{side}")
    if pt1:
        pt1.rotation_mode = "QUATERNION"
        pt1.rotation_quaternion = Euler((math.radians(abd), math.radians(sgn * prn), math.radians(sgn * flx)), "XYZ").to_quaternion()
    pt2 = rig.pose.bones.get(f"thumb_02_{side}")
    if pt2:
        pt2.rotation_mode = "QUATERNION"
        pt2.rotation_quaternion = Euler((math.radians(tmcp * 0.35), 0.0, math.radians(sgn * tmcp * 0.90)), "XYZ").to_quaternion()
    pt3 = rig.pose.bones.get(f"thumb_03_{side}")
    if pt3:
        pt3.rotation_mode = "QUATERNION"
        pt3.rotation_quaternion = Euler((math.radians(tip * 0.30), 0.0, math.radians(sgn * tip * 0.95)), "XYZ").to_quaternion()


def apply_2hand_rifle_ik(
    rig,
    cal,
    r_offset_from_sh_r=(0.01, 0.22, -0.14),
    barrel_fwd=(0.0, 1.0, 0.0),
    wpn_up=(0.0, 0.0, 1.0),
    reload_phase=0.0,
    forend_along_m=-0.275,
):
    """
    Pose BOTH arms via analytical 2-bone IK:
      1. Protracts clavicle_l slightly forward for realistic shouldered rifle reach.
      2. Places hand_r cleanly at shoulder_r + r_offset_from_sh_r, oriented via HAND_R_ALIGN_INV
         so mounted rifle points EXACTLY along barrel_fwd with wpn_up!
      3. Computes EXACT live world-space rifle wooden handguard point from hand_r's solved pose
         and locks hand_l palm directly under the handguard (or moves hand_l to chest mag during reload)!
    """
    # Subtle clavicle engagement for realistic tactical rifle stance
    bsc.rotate_bone_armature_axis(rig, "clavicle_r", (0.0, 0.0, 6.0))
    bsc.rotate_bone_armature_axis(rig, "clavicle_l", (-4.0, 0.0, -24.0))
    bpy.context.view_layer.update()

    sh_r = rig.pose.bones["upperarm_r"].head.copy()
    sh_l = rig.pose.bones["upperarm_l"].head.copy()
    s3_mat = rig.pose.bones["spine_03"].matrix.to_3x3()

    # Right wrist target relative to live right shoulder (follows crouch/prone/flinch spine automatically!)
    wr_target = sh_r + Vector(r_offset_from_sh_r)
    R_wpn = weapon_rot_from_aim(barrel_fwd, wpn_up)
    ha_r_rot = R_wpn @ HAND_R_ALIGN_INV

    # Natural right elbow pole: outward-right, slightly back & down
    wpn_rgt = R_wpn @ Vector((1.0, 0.0, 0.0))
    wpn_u = R_wpn @ Vector((0.0, 1.0, 0.0))
    wpn_f = R_wpn @ Vector((0.0, 0.0, -1.0))
    pole_r = sh_r + wpn_rgt * 0.34 - wpn_f * 0.14 - wpn_u * 0.30

    hr_actual = solve_anchored_arm_ik(rig, "r", wr_target, pole_r, ha_r_rot, cal)
    curl_ai_fingers_anatomical(rig, "r", "rifle_r")

    # Compute exact LIVE rifle handguard point from solved hand_r!
    pb_hr = rig.pose.bones["hand_r"]
    R_wpn_live = pb_hr.matrix.to_3x3() @ HAND_R_ALIGN_MAT
    lf_fwd = R_wpn_live @ Vector((0.0, 0.0, -1.0))
    lf_up  = R_wpn_live @ Vector((0.0, 1.0, 0.0))
    lf_rgt = R_wpn_live @ Vector((1.0, 0.0, 0.0))

    forend_pivot_local = Vector((0.0, AKM_FOREND_IN_PIVOT.y, forend_along_m))
    forend_world = hr_actual + (R_wpn_live @ forend_pivot_local)

    if reload_phase > 0.01:
        # Left hand detaches from forend -> grabs mag at chest/receiver -> seats fresh mag -> returns!
        dip = math.sin(reload_phase * math.pi)
        mag_pt = hr_actual + (R_wpn_live @ Vector((-0.02, -0.05, -0.15)))
        pouch_pt = sh_l + Vector((0.08, 0.14, -0.24))
        if reload_phase < 0.35:
            t = reload_phase / 0.35
            t = t * t * (3.0 - 2.0 * t)
            l_grip = forend_world.lerp(mag_pt, t)
        elif reload_phase < 0.65:
            t = math.sin(((reload_phase - 0.35) / 0.30) * math.pi)
            l_grip = mag_pt.lerp(pouch_pt, t)
        else:
            t = (reload_phase - 0.65) / 0.35
            t = t * t * (3.0 - 2.0 * t)
            l_grip = mag_pt.lerp(forend_world, t)
        l_fwd = (lf_rgt * 0.40 + lf_fwd * 0.88 - lf_up * 0.22 * dip).normalized()
        l_palm = (lf_rgt * 0.85 - lf_fwd * 0.15 + lf_up * 0.48).normalized()
        wl_target = l_grip - l_fwd * 0.072 - l_palm * 0.032
        pole_l = sh_l - lf_rgt * 0.28 - lf_fwd * 0.06 - lf_up * 0.36
        ha_l_rot = hand_rot_from_anat("l", l_fwd, l_palm, cal)
        solve_anchored_arm_ik(rig, "l", wl_target, pole_l, ha_l_rot, cal)
        curl_ai_fingers_anatomical(rig, "l", "mag_l")
    else:
        # Left palm cups directly underneath the wooden handguard (palm faces UP+RIGHT, fingers curl UP right side!)
        l_fwd = (lf_rgt * 0.42 + lf_fwd * 0.88 + lf_up * 0.16).normalized()
        l_palm = (lf_rgt * 0.40 - lf_fwd * 0.12 + lf_up * 0.90).normalized()
        wl_target = forend_world - l_fwd * 0.076 - l_palm * 0.034
        pole_l = sh_l - lf_rgt * 0.28 + lf_fwd * 0.08 - lf_up * 0.36
        ha_l_rot = hand_rot_from_anat("l", l_fwd, l_palm, cal)
        solve_anchored_arm_ik(rig, "l", wl_target, pole_l, ha_l_rot, cal)
        curl_ai_fingers_anatomical(rig, "l", "cradle_l")


# ==============================================================================
# 14 UPGRADED ANIMATION CLIPS (EXACT FROZEN CLIP NAMES + SMOOTH BEZIER EASING)
# ==============================================================================

def build_action_smooth(rig, name, frames_fn, frame_list):
    act = bpy.data.actions.new(name=name)
    act.use_fake_user = True
    if not rig.animation_data:
        rig.animation_data_create()
    rig.animation_data.action = act
    for fr in frame_list:
        bpy.context.scene.frame_set(fr)
        bsc.reset_pose(rig)
        bpy.context.view_layer.update()
        frames_fn(fr)
        bsc.keyframe_all_bones(rig, act, fr)
    if hasattr(act, "fcurves"):
        for fc in act.fcurves:
            for kp in fc.keyframe_points:
                kp.interpolation = "BEZIER"
                kp.handle_left_type = "AUTO_CLAMPED"
                kp.handle_right_type = "AUTO_CLAMPED"
    track = rig.animation_data.nla_tracks.new()
    track.name = name
    strip = track.strips.new(name=name, start=int(frame_list[0]), action=act)
    strip.name = name
    rig.animation_data.action = None
    return act


def bake_14_upgraded_animations(rig, cal):
    bpy.context.scene.render.fps = 24

    # 1. idle_ready (grounded breathing, 2-hand low-ready rifle)
    def anim_idle(f):
        t = (f - 1) / 30.0
        br = math.sin(t * math.tau)
        bsc.set_pelvis_offset(rig, (0.0, 0.0, br * 0.008))
        bsc.rotate_bone_armature_axis(rig, "spine_01", (-4.0 + br * 1.2, 0.0, -10.0))
        bsc.rotate_bone_armature_axis(rig, "spine_02", (-3.0 + br * 1.0, 0.0, -8.0))
        bsc.rotate_bone_armature_axis(rig, "head", (4.0, 0.0, 16.0 + br * 2.5))
        bsc.rotate_bone_armature_axis(rig, "thigh_l", (8.0, 0.0, 4.0))
        bsc.rotate_bone_armature_axis(rig, "calf_l", (-12.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "thigh_r", (-6.0, 0.0, -4.0))
        bsc.rotate_bone_armature_axis(rig, "calf_r", (-10.0, 0.0, 0.0))
        apply_2hand_rifle_ik(
            rig, cal,
            r_offset_from_sh_r=(-0.03, 0.21, -0.17 + br * 0.008),
            barrel_fwd=(-0.10, 0.96, -0.24 + br * 0.02),
        )
    build_action_smooth(rig, "idle_ready", anim_idle, [1, 16, 31])

    # 2. walk_tactical (combat rifle walk cycle with locked 2-hand grip)
    def anim_walk(f):
        t = (f - 1) / 24.0
        s = math.sin(t * math.tau)
        c = math.cos(t * math.tau)
        bob = abs(s) * 0.030 - 0.028
        bsc.set_pelvis_offset(rig, (s * 0.015, 0.0, bob))
        bsc.rotate_bone_armature_axis(rig, "pelvis", (-5.0, s * 2.5, s * 6.0 - 8.0))
        bsc.rotate_bone_armature_axis(rig, "spine_02", (-6.0, -s * 2.0, -s * 6.0 - 6.0))
        bsc.rotate_bone_armature_axis(rig, "head", (8.0, 0.0, 12.0 + s * 2.0))
        bsc.rotate_bone_armature_axis(rig, "thigh_l", (s * 28.0 + 4.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "calf_l", (-max(0.0, -c) * 42.0 - 8.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "foot_l", (max(0.0, s) * 14.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "thigh_r", (-s * 28.0 + 4.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "calf_r", (-max(0.0, c) * 42.0 - 8.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "foot_r", (max(0.0, -s) * 14.0, 0.0, 0.0))
        apply_2hand_rifle_ik(
            rig, cal,
            r_offset_from_sh_r=(-0.03, 0.21, -0.15 + abs(s) * 0.014),
            barrel_fwd=(-0.08 + s * 0.04, 0.97, -0.18 + abs(s) * 0.03),
        )
    build_action_smooth(rig, "walk_tactical", anim_walk, [1, 7, 13, 19, 25])

    # 3. run_combat (forward-leaning sprint with 2-hand rifle cradled tightly across chest)
    def anim_run(f):
        t = (f - 1) / 16.0
        s = math.sin(t * math.tau)
        c = math.cos(t * math.tau)
        bsc.set_pelvis_offset(rig, (s * 0.025, 0.0, abs(s) * 0.048 - 0.06))
        bsc.rotate_bone_armature_axis(rig, "pelvis", (-12.0, s * 4.0, s * 10.0))
        bsc.rotate_bone_armature_axis(rig, "spine_02", (-14.0, -s * 3.0, -s * 10.0))
        bsc.rotate_bone_armature_axis(rig, "head", (18.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "thigh_l", (s * 46.0 + 10.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "calf_l", (-max(0.0, -c) * 72.0 - 14.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "thigh_r", (-s * 46.0 + 10.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "calf_r", (-max(0.0, c) * 72.0 - 14.0, 0.0, 0.0))
        apply_2hand_rifle_ik(
            rig, cal,
            r_offset_from_sh_r=(-0.04, 0.20, -0.18 + s * 0.018),
            barrel_fwd=(-0.44 + s * 0.08, 0.84, -0.30),
        )
    build_action_smooth(rig, "run_combat", anim_run, [1, 5, 9, 13, 17])

    # 4. crouch_idle (deep tactical cover crouch, rifle raised level with locked 2-hand grip)
    def anim_crouch_idle(f):
        t = (f - 1) / 24.0
        br = math.sin(t * math.tau)
        bsc.set_pelvis_offset(rig, (0.0, -0.05, -0.34 + br * 0.006))
        bsc.rotate_bone_armature_axis(rig, "pelvis", (-14.0, 0.0, -14.0))
        bsc.rotate_bone_armature_axis(rig, "spine_02", (-10.0 + br, 0.0, -8.0))
        bsc.rotate_bone_armature_axis(rig, "head", (22.0, 0.0, 20.0))
        bsc.rotate_bone_armature_axis(rig, "thigh_l", (62.0, 0.0, 10.0))
        bsc.rotate_bone_armature_axis(rig, "calf_l", (-76.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "foot_l", (22.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "thigh_r", (32.0, 0.0, -8.0))
        bsc.rotate_bone_armature_axis(rig, "calf_r", (-84.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "foot_r", (40.0, 0.0, 0.0))
        apply_2hand_rifle_ik(
            rig, cal,
            r_offset_from_sh_r=(-0.04, 0.22, -0.09 + br * 0.006),
            barrel_fwd=(0.0, 1.0, 0.02 + br * 0.01),
        )
    build_action_smooth(rig, "crouch_idle", anim_crouch_idle, [1, 13, 25])

    # 5. crouch_walk (low stealthy crouch advance with 2-hand grip)
    def anim_crouch_walk(f):
        t = (f - 1) / 24.0
        s = math.sin(t * math.tau)
        c = math.cos(t * math.tau)
        bsc.set_pelvis_offset(rig, (s * 0.02, -0.03, -0.30 + abs(s) * 0.025))
        bsc.rotate_bone_armature_axis(rig, "pelvis", (-16.0, s * 3.0, s * 6.0 - 10.0))
        bsc.rotate_bone_armature_axis(rig, "spine_02", (-10.0, 0.0, -s * 6.0 - 6.0))
        bsc.rotate_bone_armature_axis(rig, "head", (24.0, 0.0, 14.0))
        bsc.rotate_bone_armature_axis(rig, "thigh_l", (52.0 + s * 22.0, 0.0, 6.0))
        bsc.rotate_bone_armature_axis(rig, "calf_l", (-68.0 - max(0.0, -c) * 24.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "thigh_r", (52.0 - s * 22.0, 0.0, -6.0))
        bsc.rotate_bone_armature_axis(rig, "calf_r", (-68.0 - max(0.0, c) * 24.0, 0.0, 0.0))
        apply_2hand_rifle_ik(
            rig, cal,
            r_offset_from_sh_r=(-0.04, 0.22, -0.11),
            barrel_fwd=(-0.05, 0.99, -0.08),
        )
    build_action_smooth(rig, "crouch_walk", anim_crouch_walk, [1, 7, 13, 19, 25])

    # 6. prone_idle (belly flat on ground, head raised, 2-hand rifle aimed forward)
    def anim_prone_idle(f):
        t = (f - 1) / 24.0
        br = math.sin(t * math.tau)
        bsc.set_pelvis_offset(rig, (0.0, -0.15, -0.78))
        bsc.rotate_bone_armature_axis(rig, "pelvis", (-82.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "spine_02", (18.0 + br * 1.5, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "spine_03", (16.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "neck_01", (26.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "head", (22.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "thigh_l", (-4.0, 0.0, 12.0))
        bsc.rotate_bone_armature_axis(rig, "calf_l", (-10.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "thigh_r", (-4.0, 0.0, -12.0))
        bsc.rotate_bone_armature_axis(rig, "calf_r", (-10.0, 0.0, 0.0))
        apply_2hand_rifle_ik(
            rig, cal,
            r_offset_from_sh_r=(-0.06, 0.24, 0.02 + br * 0.008),
            barrel_fwd=(0.0, 1.0, 0.02),
            forend_along_m=-0.265,
        )
    build_action_smooth(rig, "prone_idle", anim_prone_idle, [1, 13, 25])

    # 7. prone_crawl (leopard crawl with rifle kept controlled in both hands)
    def anim_prone_crawl(f):
        t = (f - 1) / 24.0
        s = math.sin(t * math.tau)
        bsc.set_pelvis_offset(rig, (s * 0.03, -0.15, -0.77))
        bsc.rotate_bone_armature_axis(rig, "pelvis", (-82.0, s * 6.0, s * 8.0))
        bsc.rotate_bone_armature_axis(rig, "spine_02", (16.0, -s * 5.0, -s * 8.0))
        bsc.rotate_bone_armature_axis(rig, "neck_01", (24.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "head", (20.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "thigh_l", (max(0.0, s) * 28.0, 0.0, 18.0))
        bsc.rotate_bone_armature_axis(rig, "calf_l", (-max(0.0, s) * 38.0 - 8.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "thigh_r", (max(0.0, -s) * 28.0, 0.0, -18.0))
        bsc.rotate_bone_armature_axis(rig, "calf_r", (-max(0.0, -s) * 38.0 - 8.0, 0.0, 0.0))
        apply_2hand_rifle_ik(
            rig, cal,
            r_offset_from_sh_r=(-0.06 + s * 0.02, 0.24 + s * 0.03, 0.02),
            barrel_fwd=(-0.10 + s * 0.08, 0.98, 0.0),
            forend_along_m=-0.265,
        )
    build_action_smooth(rig, "prone_crawl", anim_prone_crawl, [1, 7, 13, 19, 25])

    # 8. aim_fire (shouldered 2-hand rifle dead-straight +Y Blender / -Z Godot + crisp recoil snap!)
    def anim_aim_fire(f):
        kick = 1.0 if f == 4 else (0.35 if f == 7 else 0.0)
        bsc.set_pelvis_offset(rig, (0.0, -0.02 - kick * 0.015, -0.04))
        bsc.rotate_bone_armature_axis(rig, "pelvis", (-6.0, 0.0, -16.0))
        bsc.rotate_bone_armature_axis(rig, "spine_02", (-6.0 + kick * 4.5, 0.0, -10.0))
        bsc.rotate_bone_armature_axis(rig, "head", (10.0, -6.0, 24.0))
        bsc.rotate_bone_armature_axis(rig, "thigh_l", (14.0, 0.0, 6.0))
        bsc.rotate_bone_armature_axis(rig, "calf_l", (-16.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "thigh_r", (-8.0, 0.0, -6.0))
        bsc.rotate_bone_armature_axis(rig, "calf_r", (-12.0, 0.0, 0.0))
        # At rest frame 1: barrel_fwd = (0, 1, 0) EXACT, hand_r = R_wpn @ HAND_R_ALIGN_INV!
        apply_2hand_rifle_ik(
            rig, cal,
            r_offset_from_sh_r=(-0.04, 0.22 - kick * 0.020, -0.08 + kick * 0.010),
            barrel_fwd=(0.0, 1.0, kick * 0.065),
        )
    build_action_smooth(rig, "aim_fire", anim_aim_fire, [1, 4, 7, 11])

    # 9. reload (left hand strips & seats magazine cleanly while right hand holds rifle)
    def anim_reload(f):
        p = (f - 1) / 36.0
        bsc.set_pelvis_offset(rig, (0.0, 0.0, -0.06))
        bsc.rotate_bone_armature_axis(rig, "pelvis", (-4.0, 0.0, -12.0))
        bsc.rotate_bone_armature_axis(rig, "spine_02", (-8.0, 0.0, -8.0))
        bsc.rotate_bone_armature_axis(rig, "head", (-10.0 * math.sin(p * math.pi), 0.0, 14.0))
        bsc.rotate_bone_armature_axis(rig, "thigh_l", (12.0, 0.0, 5.0))
        bsc.rotate_bone_armature_axis(rig, "calf_l", (-14.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "thigh_r", (-6.0, 0.0, -5.0))
        bsc.rotate_bone_armature_axis(rig, "calf_r", (-12.0, 0.0, 0.0))
        cant = math.sin(p * math.pi)
        apply_2hand_rifle_ik(
            rig, cal,
            r_offset_from_sh_r=(-0.03, 0.21, -0.14),
            barrel_fwd=(-0.18 * cant, 0.94, 0.14 * cant),
            wpn_up=(-0.38 * cant, 0.0, 0.92),
            reload_phase=p,
        )
    build_action_smooth(rig, "reload", anim_reload, [1, 7, 13, 19, 25, 31, 37])

    # 10. suppressed_duck (deep flinching cover duck under heavy fire, 2-hand rifle tucked)
    def anim_suppressed(f):
        t = (f - 1) / 20.0
        jit = math.sin(t * math.tau * 2.0) * 2.2
        bsc.set_pelvis_offset(rig, (0.0, -0.06, -0.44))
        bsc.rotate_bone_armature_axis(rig, "pelvis", (-24.0, jit * 0.5, -10.0))
        bsc.rotate_bone_armature_axis(rig, "spine_02", (-24.0, jit, -4.0))
        bsc.rotate_bone_armature_axis(rig, "head", (-18.0, jit, 8.0))
        bsc.rotate_bone_armature_axis(rig, "thigh_l", (76.0, 0.0, 12.0))
        bsc.rotate_bone_armature_axis(rig, "calf_l", (-96.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "thigh_r", (64.0, 0.0, -12.0))
        bsc.rotate_bone_armature_axis(rig, "calf_r", (-92.0, 0.0, 0.0))
        apply_2hand_rifle_ik(
            rig, cal,
            r_offset_from_sh_r=(-0.04, 0.19, -0.18),
            barrel_fwd=(-0.38, 0.85, -0.35),
        )
    build_action_smooth(rig, "suppressed_duck", anim_suppressed, [1, 6, 11, 16, 21])

    # 11. hit_flinch (UPGRADED v3.9.0: snappy asymmetric shoulder kickback + eased recovery, preserving 2-hand grip!)
    def anim_flinch(f):
        # Asymmetric impact envelope: fast snap peak at f=4, staggered recovery at f=7,10,14
        env = {1: 0.0, 3: 0.88, 5: 1.00, 8: 0.54, 11: 0.18, 14: 0.0}.get(f, 0.0)
        follow = {1: 0.0, 3: 0.55, 5: 0.95, 8: 0.72, 11: 0.25, 14: 0.0}.get(f, 0.0)
        bsc.set_pelvis_offset(rig, (env * 0.022, -env * 0.065, -env * 0.048))
        bsc.rotate_bone_armature_axis(rig, "pelvis", (env * 8.0, -env * 4.0, -12.0 + env * 14.0))
        bsc.rotate_bone_armature_axis(rig, "spine_01", (env * 12.0, env * 5.0, -4.0 + env * 10.0))
        bsc.rotate_bone_armature_axis(rig, "spine_02", (env * 18.0, env * 8.0, -6.0 + follow * 14.0))
        bsc.rotate_bone_armature_axis(rig, "head", (follow * 24.0, -follow * 14.0, 14.0 - follow * 10.0))
        bsc.rotate_bone_armature_axis(rig, "thigh_l", (12.0 + env * 10.0, 0.0, 4.0))
        bsc.rotate_bone_armature_axis(rig, "calf_l", (-16.0 - env * 14.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "thigh_r", (-6.0 + env * 6.0, 0.0, -4.0))
        bsc.rotate_bone_armature_axis(rig, "calf_r", (-12.0 - env * 12.0, 0.0, 0.0))
        apply_2hand_rifle_ik(
            rig, cal,
            r_offset_from_sh_r=(-0.03 + env * 0.03, 0.21 - env * 0.03, -0.11 + env * 0.04),
            barrel_fwd=(env * 0.18, 0.95, 0.22 * env - 0.06),
        )
    build_action_smooth(rig, "hit_flinch", anim_flinch, [1, 3, 5, 8, 11, 14])

    # 12. downed_idle (seated wounded clutching torso waiting for drag-revive)
    def anim_downed(f):
        t = (f - 1) / 24.0
        br = math.sin(t * math.tau)
        bsc.set_pelvis_offset(rig, (0.0, -0.10, -0.74))
        bsc.rotate_bone_armature_axis(rig, "pelvis", (44.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "spine_02", (-18.0 + br * 2.5, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "head", (-16.0, 0.0, br * 6.0))
        bsc.rotate_bone_armature_axis(rig, "thigh_l", (58.0, 0.0, 14.0))
        bsc.rotate_bone_armature_axis(rig, "calf_l", (-28.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "thigh_r", (50.0, 0.0, -16.0))
        bsc.rotate_bone_armature_axis(rig, "calf_r", (-35.0, 0.0, 0.0))
        apply_2hand_rifle_ik(
            rig, cal,
            r_offset_from_sh_r=(-0.04, 0.18, -0.20),
            barrel_fwd=(-0.45, 0.78, -0.42),
        )
    build_action_smooth(rig, "downed_idle", anim_downed, [1, 13, 25])

    # 13. death_front (UPGRADED v3.9.0: knee buckle -> forward momentum collapse -> grounded settle)
    def anim_death_front(f):
        p = min(1.0, (f - 1) / 20.0)
        # Staged knee buckle (0..0.35) then accelerating fall (0.35..0.85) then damped settle (0.85..1.0)
        k_drop = min(1.0, p / 0.35)
        fall = max(0.0, min(1.0, (p - 0.12) / 0.76))
        e = fall * fall * (3.0 - 2.0 * fall)
        settle = math.sin(max(0.0, (p - 0.80) / 0.20) * math.pi) * 0.025
        bsc.set_pelvis_offset(rig, (0.0, e * 0.46, -0.14 * k_drop - e * 0.64 + settle))
        bsc.rotate_bone_armature_axis(rig, "pelvis", (-12.0 * k_drop - e * 74.0, e * 8.0, e * 10.0))
        bsc.rotate_bone_armature_axis(rig, "spine_02", (-8.0 * k_drop - e * 4.0, 0.0, e * 8.0))
        bsc.rotate_bone_armature_axis(rig, "head", (e * 14.0, e * 26.0, e * 32.0))
        bsc.rotate_bone_armature_axis(rig, "thigh_l", (28.0 * k_drop * (1.0 - e) + e * 10.0, 0.0, e * 14.0))
        bsc.rotate_bone_armature_axis(rig, "calf_l", (-48.0 * k_drop * (1.0 - e) - e * 16.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "thigh_r", (22.0 * k_drop * (1.0 - e) - e * 6.0, 0.0, -e * 12.0))
        bsc.rotate_bone_armature_axis(rig, "calf_r", (-42.0 * k_drop * (1.0 - e) - e * 14.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "upperarm_l", (e * 30.0, e * 36.0, -e * 24.0))
        bsc.rotate_bone_armature_axis(rig, "lowerarm_l", (e * 26.0, 0.0, -e * 18.0))
        bsc.rotate_bone_armature_axis(rig, "upperarm_r", (-e * 18.0, -e * 42.0, e * 30.0))
        bsc.rotate_bone_armature_axis(rig, "lowerarm_r", (e * 22.0, 0.0, e * 16.0))
        curl_ai_fingers_anatomical(rig, "l", "relaxed")
        curl_ai_fingers_anatomical(rig, "r", "relaxed")
    build_action_smooth(rig, "death_front", anim_death_front, [1, 5, 9, 14, 18, 21])

    # 14. death_back (UPGRADED v3.9.0: chest impact jolt -> backward collapse -> grounded settle)
    def anim_death_back(f):
        p = min(1.0, (f - 1) / 20.0)
        jolt = min(1.0, p / 0.28)
        fall = max(0.0, min(1.0, (p - 0.10) / 0.78))
        e = fall * fall * (3.0 - 2.0 * fall)
        settle = math.sin(max(0.0, (p - 0.80) / 0.20) * math.pi) * 0.025
        bsc.set_pelvis_offset(rig, (0.0, -e * 0.48, -0.10 * jolt - e * 0.68 + settle))
        bsc.rotate_bone_armature_axis(rig, "pelvis", (14.0 * jolt + e * 72.0, -e * 10.0, -e * 8.0))
        bsc.rotate_bone_armature_axis(rig, "spine_02", (12.0 * jolt + e * 6.0, 0.0, -e * 6.0))
        bsc.rotate_bone_armature_axis(rig, "head", (14.0 * jolt + e * 10.0, -e * 18.0, -e * 22.0))
        bsc.rotate_bone_armature_axis(rig, "thigh_l", (e * 14.0, 0.0, e * 18.0))
        bsc.rotate_bone_armature_axis(rig, "calf_l", (-e * 18.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "thigh_r", (e * 10.0, 0.0, -e * 16.0))
        bsc.rotate_bone_armature_axis(rig, "calf_r", (-e * 16.0, 0.0, 0.0))
        bsc.rotate_bone_armature_axis(rig, "upperarm_l", (e * 14.0, e * 48.0, e * 14.0))
        bsc.rotate_bone_armature_axis(rig, "lowerarm_l", (e * 18.0, 0.0, -e * 12.0))
        bsc.rotate_bone_armature_axis(rig, "upperarm_r", (e * 20.0, -e * 44.0, -e * 18.0))
        bsc.rotate_bone_armature_axis(rig, "lowerarm_r", (e * 16.0, 0.0, e * 12.0))
        curl_ai_fingers_anatomical(rig, "l", "relaxed")
        curl_ai_fingers_anatomical(rig, "r", "relaxed")
    build_action_smooth(rig, "death_back", anim_death_back, [1, 5, 9, 14, 18, 21])

    bsc.reset_pose(rig)


def build_and_export_character(faction, out_filename, preview_dir=None):
    bsc.clean_scene()
    rig, human = bsc.create_mpfb_sea_male(target_height=1.70, decimate_ratio=0.22)
    rig.name = "VN_Soldier_Rig" if faction == "vn" else "KR_Enemy_Rig"
    human.name = "SoldierBodyMesh"

    # Patch compact Art Bible PBR builder during material & gear creation
    orig_make = bsc.make_pbr_material
    def _compact_make(name, tint, metallic=0.0, rough=0.78, alb=None, nrm=None, rgh=None, uv_scale=3.0, nrm_str=0.55):
        if "Skin" in name:
            rough = 0.76
            metallic = 0.0
        return make_char_pbr(name, tint, metallic, rough, alb, nrm, rgh, uv_scale, nrm_str)
    bsc.make_pbr_material = _compact_make
    try:
        bsc.assign_soldier_materials(human, faction)
        if faction == "vn":
            bsc.attach_vn_equipment(rig)
        else:
            bsc.attach_kr_equipment(rig)
    finally:
        bsc.make_pbr_material = orig_make

    cal = measure_char_arm_cal(rig)
    bake_14_upgraded_animations(rig, cal)

    # Unmute all 14 NLA tracks for full export
    for tr in rig.animation_data.nla_tracks:
        tr.mute = False
    bsc.reset_pose(rig)
    bpy.context.scene.frame_set(1)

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
        export_jpeg_quality=86,
    )
    try:
        bpy.ops.export_scene.gltf(**export_kwargs, export_optimize_animation_size=True)
    except TypeError:
        bpy.ops.export_scene.gltf(**export_kwargs)

    n_polys = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH")
    n_anims = len(rig.animation_data.nla_tracks)
    clips = [t.name for t in rig.animation_data.nla_tracks]
    print(f"[CHAR_V39_OK] {out_filename}: {os.path.getsize(out_path)/1024:.1f} KB polys={n_polys} bones={len(rig.data.bones)} anims={n_anims} clips={clips}")

    # Visual verification AFTER export: mount actual akm_rifle.glb onto hand_r via exact HAND_R_ALIGN_QUAT in aim_fire!
    if preview_dir and faction == "vn":
        render_soldier_aim_fire_preview(rig, preview_dir)
    return out_path


def _aim_cam(cam, loc, target):
    cam.location = Vector(loc)
    d = (Vector(target) - Vector(loc)).normalized()
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()


def render_soldier_aim_fire_preview(rig, out_dir):
    os.makedirs(out_dir, exist_ok=True)
    # Mute all NLA tracks except aim_fire so frame 1 evaluates exact aim_fire rest pose
    for tr in rig.animation_data.nla_tracks:
        tr.mute = (tr.name != "aim_fire")
    bpy.context.scene.frame_set(1)
    bpy.context.view_layer.update()

    # Import actual akm_rifle.glb and mount using EXACT CharacterRigAnimator.gd transform!
    base_objs = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(WEAP_DIR, "akm_rifle.glb"))
    weap_objs = [o for o in bpy.data.objects if o not in base_objs]
    akm_root = None
    for o in weap_objs:
        if o.parent is None:
            akm_root = o
            break

    pb_hr = rig.pose.bones["hand_r"]
    pb_hl = rig.pose.bones["hand_l"]
    R_wpn_gd = pb_hr.matrix.to_3x3() @ HAND_R_ALIGN_MAT
    # Convert Godot-local AKM into Blender-local AKM:
    # akm_rifle.glb imported into Blender has +Y = barrel fwd (-Z_gd), +Z = up (+Y_gd), +X = right (+X_gd).
    # So Blender->Godot basis swap M_b2g maps (x, y_bl, z_bl) -> (x, z_bl, -y_bl):
    # columns of M_b2g are where Blender X,Y,Z map in Godot: X->(1,0,0), Y->(0,0,-1), Z->(0,1,0)
    M_b2g = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))  # col0=(1,0,0), col1=(0,0,-1), col2=(0,1,0)
    wpn_rot_bl = R_wpn_gd @ M_b2g
    wpn_pos_bl = pb_hr.head + (R_wpn_gd @ Vector((0.0, 0.062, -0.055)))
    if akm_root:
        akm_root.matrix_world = Matrix.Translation(wpn_pos_bl) @ wpn_rot_bl.to_4x4() @ Matrix.Scale(0.92, 4)
    bpy.context.view_layer.update()

    forend_world = pb_hr.head + (R_wpn_gd @ AKM_FOREND_IN_PIVOT)
    hl_mid = (pb_hl.head + rig.pose.bones["middle_01_l"].head) * 0.5
    err = (hl_mid - forend_world).length
    print(f"[AI_2HAND_VERIFY] aim_fire hand_l_palm_to_forend_err={err:.4f}m | barrel_fwd={tuple(round(c,3) for c in (R_wpn_gd @ Vector((0,0,-1))))}")

    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 16
    sc.cycles.use_denoising = False
    sc.render.resolution_x = 768
    sc.render.resolution_y = 432
    w = bpy.data.worlds.new("SoldPreviewWorld")
    w.use_nodes = True
    bg = w.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.40, 0.45, 0.50, 1.0)
        bg.inputs[1].default_value = 1.20
    sc.world = w

    cam_d = bpy.data.cameras.new("SoldCam")
    cam_d.clip_start = 0.05
    cam = bpy.data.objects.new("SoldCam", cam_d)
    sc.collection.objects.link(cam)
    sc.camera = cam

    l1_d = bpy.data.lights.new("KeySun", "SUN")
    l1_d.energy = 3.2
    l1 = bpy.data.objects.new("KeySun", l1_d)
    sc.collection.objects.link(l1)
    _aim_cam(l1, (2.0, 3.0, 4.0), (0, 0.2, 1.2))

    l2_d = bpy.data.lights.new("FillSun", "SUN")
    l2_d.energy = 1.4
    l2 = bpy.data.objects.new("FillSun", l2_d)
    sc.collection.objects.link(l2)
    _aim_cam(l2, (-2.5, 1.5, 2.0), (0, 0.2, 1.2))

    # View 1: Full Front-3/4 Soldier Aiming AKM (proves stance, 2-hand hold, pith helmet, chest rig)
    cam_d.lens = 40.0
    _aim_cam(cam, (-1.15, 2.05, 1.38), (0.05, 0.18, 1.12))
    sc.render.filepath = os.path.join(out_dir, "ai_v39_soldier_aim_fire.png")
    bpy.ops.render.render(write_still=True)

    # View 2: Close-Up of Left Hand Gripping AKM Handguard & Right Hand on Pistol Grip!
    cam_d.lens = 55.0
    _aim_cam(cam, (-0.75, 0.95, 1.32), (0.14, 0.40, 1.20))
    sc.render.filepath = os.path.join(out_dir, "ai_v39_soldier_2hand_closeup.png")
    bpy.ops.render.render(write_still=True)
    print(f"[AI_V39_PREVIEWS_OK] Rendered soldier_vn_body aim_fire + 2-hand close-up to {out_dir}")


def build_all_v39_characters(preview_dir=None):
    p_vn = build_and_export_character("vn", "soldier_vn_body.glb", preview_dir=preview_dir)
    p_kr = build_and_export_character("kr", "enemy_kr_body.glb", preview_dir=None)
    return p_vn, p_kr


if __name__ == "__main__":
    build_all_v39_characters()
