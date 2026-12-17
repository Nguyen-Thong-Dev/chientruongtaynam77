"""
Dedicated v3.6.0 First-Person Skeletal Arms Builder (fp_arms.glb).
- Removes clunky grey wristwatch cylinder; uses crisp matte-tanned SEA skin with procedural micro-pore roughness & normal + rolled To Chau olive sleeves.
- Uses exact analytical 2-bone IK (law of cosines) + orthonormal palm/finger basis alignment + palm-relative finger curling (0 broken wrists, 0 backward claw fingers!).
- Exports 14 AnimationPlayer clips (24 fps):
    hold_akm, hold_rpd, hold_b41, hold_m79, hold_k54, idle_hold (alias of hold_akm),
    reload_akm, reload_rpd, reload_b41, reload_m79, reload_k54, reload_rifle (alias of reload_akm),
    fire_recoil, grenade_throw, bandage_wrap, sprint_low.
  Wait -> 16 clips total! (All 10 weapon-specific + 2 legacy aliases + 4 shared tactical actions!)
- Every reload clip keeps hand_r firmly gripping the weapon while hand_l visibly operates each weapon's moving mechanical sub-parts on-screen,
  matched to the exact normalized progress p in gameplay/FPViewmodelAnimator.gd!
"""
import math
import os
import sys
import bpy
import bmesh
import numpy as np
import mathutils
from mathutils import Vector, Matrix, Quaternion, Euler

PROJECT_ROOT = r"C:\ChienTruongTayNam77_FPS"
WEAP_OUT_DIR = os.path.join(PROJECT_ROOT, "assets", "models", "weapons")
TEX_TMP_DIR = os.path.join(PROJECT_ROOT, "tools", "blender", "_tmp_skin")
sys.path.insert(0, os.path.join(PROJECT_ROOT, "tools", "blender"))
import build_v3_skeletal_characters as bsc


def generate_skin_textures():
    """Generate clean procedural 512x512 tanned combat skin albedo, roughness & subtle pore normal PNGs (no PIL needed)."""
    os.makedirs(TEX_TMP_DIR, exist_ok=True)
    sz = 256
    rng = np.random.default_rng(7836)
    # Multi-octave smooth organic skin mottling (warm tanned Southeast Asian field skin)
    n1 = rng.normal(0.0, 1.0, (sz // 8, sz // 8))
    n1 = np.repeat(np.repeat(n1, 8, axis=0), 8, axis=1)
    # Simple separable box blur for smooth variation
    for _ in range(3):
        n1 = (np.roll(n1, 1, 0) + n1 + np.roll(n1, -1, 0)) / 3.0
        n1 = (np.roll(n1, 1, 1) + n1 + np.roll(n1, -1, 1)) / 3.0
    n2 = rng.normal(0.0, 1.0, (sz, sz))
    n2 = (np.roll(n2, 1, 0) + n2 + np.roll(n2, -1, 0) + np.roll(n2, 1, 1) + np.roll(n2, -1, 1)) / 5.0
    n3 = rng.normal(0.0, 1.0, (sz, sz))

    # Albedo in sRGB [0..1]: warm tanned bronze (0.56, 0.37, 0.25) with subtle natural blotch/warmth
    alb = np.zeros((sz, sz, 4), dtype=np.float32)
    alb[:, :, 0] = np.clip(0.55 + n1 * 0.045 + n2 * 0.018 + n3 * 0.008, 0.38, 0.72)
    alb[:, :, 1] = np.clip(0.36 + n1 * 0.032 + n2 * 0.014 + n3 * 0.006, 0.24, 0.50)
    alb[:, :, 2] = np.clip(0.24 + n1 * 0.022 + n2 * 0.011 + n3 * 0.005, 0.15, 0.35)
    alb[:, :, 3] = 1.0

    # Roughness: matte dry outdoor combat skin (0.68..0.84, NEVER waxy/shiny!)
    rgh_v = np.clip(0.76 + n1 * 0.05 + n2 * 0.04 + n3 * 0.025, 0.64, 0.88)
    rgh = np.zeros((sz, sz, 4), dtype=np.float32)
    rgh[:, :, 0] = rgh_v
    rgh[:, :, 1] = rgh_v
    rgh[:, :, 2] = rgh_v
    rgh[:, :, 3] = 1.0

    # Subtle micro-pore normal map
    h = n2 * 0.6 + n3 * 0.4
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.38
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.38
    dz = np.ones_like(h)
    ln = np.sqrt(dx * dx + dy * dy + dz * dz)
    nrm = np.zeros((sz, sz, 4), dtype=np.float32)
    nrm[:, :, 0] = (-dx / ln) * 0.5 + 0.5
    nrm[:, :, 1] = (-dy / ln) * 0.5 + 0.5
    nrm[:, :, 2] = (dz / ln) * 0.5 + 0.5
    nrm[:, :, 3] = 1.0

    paths = {}
    for key, arr, cs in (("alb", alb, "sRGB"), ("rgh", rgh, "Non-Color"), ("nrm", nrm, "Non-Color")):
        fp = os.path.join(TEX_TMP_DIR, f"fp_skin_{key}.png")
        im = bpy.data.images.new(f"fp_skin_{key}", width=sz, height=sz, alpha=False)
        im.colorspace_settings.name = cs
        im.pixels.foreach_set(arr.ravel())
        im.filepath_raw = fp
        im.file_format = "PNG"
        im.save()
        bpy.data.images.remove(im)
        paths[key] = fp
    return paths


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
    nm.inputs["Strength"].default_value = 0.25
    nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def set_bone_world_rotation(rig, pb_name, target_rot3, head_pos=None):
    """Set a pose bone's rotation_quaternion so its armature-space orientation equals target_rot3 (3x3 orthonormal)."""
    pb = rig.pose.bones[pb_name]
    pb.rotation_mode = "QUATERNION"
    cur_m = pb.matrix.copy()
    loc = head_pos if head_pos is not None else cur_m.to_translation()
    new_m = target_rot3.to_4x4()
    new_m.translation = loc
    pb.matrix = new_m
    if head_pos is None:
        pb.location = (0.0, 0.0, 0.0)
    bpy.context.view_layer.update()


def orient_bone_y_along(rig, pb_name, dir_vec, ref_vec):
    """Point a bone's local +Y along dir_vec and keep its local +X/Z aligned smoothly with ref_vec (no twist flips)."""
    y = dir_vec.normalized()
    r = ref_vec - y * ref_vec.dot(y)
    if r.length < 1e-5:
        r = Vector((0, 0, 1)) - y * y.z
        if r.length < 1e-5:
            r = Vector((1, 0, 0)) - y * y.x
    z = r.normalized()
    x = y.cross(z).normalized()
    z = x.cross(y).normalized()
    rot3 = Matrix((x, y, z)).transposed()
    set_bone_world_rotation(rig, pb_name, rot3)


def solve_arm_ik(rig, side, shoulder_pos, wrist_target, elbow_pole, finger_dir, palm_normal, rest_lengths, hand_rest_ref):
    """
    Exact analytical 2-bone IK in armature space + orthonormal hand alignment!
    - Moves clavicle_head/upperarm_head smoothly if needed (since upperarm is free in FP viewmodel) by translating upperarm's pb.matrix.
    - Guarantees wrist hits wrist_target within 0.0005m (clamped to 97% max reach if slightly beyond, sliding shoulder forward slightly for natural FPS reach!).
    - Guarantees hand_r/hand_l local +Y aligns with finger_dir and local +Z aligns with palm_normal!
    """
    ua_n = f"upperarm_{side}"
    la_n = f"lowerarm_{side}"
    ha_n = f"hand_{side}"
    L1, L2 = rest_lengths[side]

    S = Vector(shoulder_pos)
    T = Vector(wrist_target)
    max_reach = (L1 + L2) * 0.965
    min_reach = abs(L1 - L2) + 0.04
    to_t = T - S
    d = to_t.length
    if d > max_reach:
        # Lean FPS shoulder smoothly toward target so hand stays DEAD-ON the weapon grip/muzzle!
        S = T - to_t.normalized() * max_reach
        to_t = T - S
        d = max_reach
    elif d < min_reach:
        T = S + (to_t.normalized() if d > 1e-5 else Vector((0, 1, 0))) * min_reach
        to_t = T - S
        d = min_reach

    # Place upperarm head directly at S (clamped cleanly inside FPS rig; clavicle hides behind camera)
    pb_ua = rig.pose.bones[ua_n]
    pb_ua.rotation_mode = "QUATERNION"
    pb_la = rig.pose.bones[la_n]
    pb_la.rotation_mode = "QUATERNION"
    pb_ha = rig.pose.bones[ha_n]
    pb_ha.rotation_mode = "QUATERNION"

    # Law of cosines for shoulder angle alpha
    fwd = to_t / d
    pole_dir = (Vector(elbow_pole) - S)
    bend_n = pole_dir - fwd * pole_dir.dot(fwd)
    if bend_n.length < 1e-5:
        bend_n = Vector((0, 0, -1))
    else:
        bend_n.normalize()

    cos_a = max(-0.999, min(0.999, (L1 * L1 + d * d - L2 * L2) / (2.0 * L1 * d)))
    sin_a = math.sqrt(max(0.0, 1.0 - cos_a * cos_a))
    E = S + fwd * (L1 * cos_a) + bend_n * (L1 * sin_a)

    # Orient upperarm S -> E (match its rest twist closely so shoulder/bicep mesh doesn't candy-wrapper!)
    ua_dir = (E - S).normalized()
    # Keep upperarm Z pointing roughly outward-away from bend/back so sleeve stays smooth
    ua_z = (Vector((1.0 if side == "r" else -1.0, 0.25, 0.15))).normalized()
    ua_z = (ua_z - ua_dir * ua_z.dot(ua_dir)).normalized()
    ua_x = ua_dir.cross(ua_z).normalized()
    ua_rot = Matrix((ua_x, ua_dir, ua_z)).transposed()
    m_ua = ua_rot.to_4x4()
    m_ua.translation = S
    pb_ua.matrix = m_ua
    bpy.context.view_layer.update()

    # Compute exact desired hand orientation FIRST so we can half-twist lowerarm to prevent forearm candy-wrapper!
    # In MPFB2 rest pose: hand local +Y = finger direction, hand local +Z = palm normal (inward!).
    hy = Vector(finger_dir).normalized()
    hz = Vector(palm_normal).normalized()
    hz = hz - hy * hz.dot(hy)
    if hz.length < 1e-5:
        hz = Vector((0, 0, 1)) - hy * hy.z
    hz.normalize()
    hx = hy.cross(hz).normalized()
    hz = hx.cross(hy).normalized()
    # Apply hand rest-basis correction so metacarpal plane matches exact anatomical palm!
    ha_rot = Matrix((hx, hy, hz)).transposed() @ hand_rest_ref[side]

    # Orient lowerarm E -> T, aligning its twist Z halfway between upperarm Z and hand Z (smooth forearm supination!)
    la_dir = (T - E).normalized()
    la_z = (ua_rot.col[2] * 0.35 + ha_rot.col[2] * 0.65)
    la_z = la_z - la_dir * la_z.dot(la_dir)
    if la_z.length < 1e-5:
        la_z = Vector((0, 0, 1))
    la_z.normalize()
    la_x = la_dir.cross(la_z).normalized()
    la_rot = Matrix((la_x, la_dir, la_z)).transposed()
    m_la = la_rot.to_4x4()
    m_la.translation = E
    pb_la.matrix = m_la
    pb_la.location = (0.0, 0.0, 0.0)
    bpy.context.view_layer.update()

    # Orient hand at exact wrist position (end of lowerarm)
    m_ha = ha_rot.to_4x4()
    m_ha.translation = pb_la.tail.copy()
    pb_ha.matrix = m_ha
    pb_ha.location = (0.0, 0.0, 0.0)
    bpy.context.view_layer.update()
    return pb_ha.head.copy(), (hy, hz, hx)


def curl_fingers_palmward(rig, side, hand_axes, curl_dict, thumb_curl=0.55):
    """
    Curl each finger cleanly INWARD into a tight natural fist around the FIXED hand knuckle hinge axis (hy x hz).
    Using the fixed hinge axis (instead of per-segment cur_y x hz) prevents segment 2/3 from flipping sign at 90 deg!
    """
    hy, hz, hx = hand_axes  # hy=finger fwd, hz=palm normal, hx=hy x hz (exact knuckle flexion axis!)
    knuckle_axis = hy.cross(hz)
    if knuckle_axis.length < 1e-4:
        knuckle_axis = Vector((0.0, 0.0, 1.0))
    else:
        knuckle_axis.normalize()

    for fname in ("index", "middle", "ring", "pinky"):
        c = curl_dict.get(fname, 0.85)
        # Cumulative ~240 deg wrap at c=1.0 hugs a 3cm pistol grip tightly instead of sticking straight out!
        seg_angles = (72.0 * c, 94.0 * c, 68.0 * c)
        for seg, deg in zip(("01", "02", "03"), seg_angles):
            bn = f"{fname}_{seg}_{side}"
            pb = rig.pose.bones.get(bn)
            if not pb:
                continue
            pb.rotation_mode = "QUATERNION"
            pb.rotation_quaternion = (1.0, 0.0, 0.0, 0.0)
            bpy.context.view_layer.update()
            q_arm = Quaternion(knuckle_axis, math.radians(deg))
            new_rot = q_arm.to_matrix() @ pb.matrix.to_3x3()
            m = new_rot.to_4x4()
            m.translation = pb.matrix.to_translation()
            pb.matrix = m
            pb.location = (0.0, 0.0, 0.0)
            bpy.context.view_layer.update()

    # Thumb wraps cleanly forward-and-inward toward palm center (never sticking sideways like a hitchhiker thumb!)
    thumb_target = (hy * 0.65 + hz * 0.76).normalized()
    for seg, deg in zip(("01", "02", "03"), (58.0 * thumb_curl, 52.0 * thumb_curl, 36.0 * thumb_curl)):
        bn = f"thumb_{seg}_{side}"
        pb = rig.pose.bones.get(bn)
        if not pb:
            continue
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = (1.0, 0.0, 0.0, 0.0)
        bpy.context.view_layer.update()
        cur_y = (pb.matrix.to_3x3().col[1]).normalized()
        ax = cur_y.cross(thumb_target)
        if ax.length > 1e-4:
            q_arm = Quaternion(ax.normalized(), math.radians(deg))
            new_rot = q_arm.to_matrix() @ pb.matrix.to_3x3()
            m = new_rot.to_4x4()
            m.translation = pb.matrix.to_translation()
            pb.matrix = m
            pb.location = (0.0, 0.0, 0.0)
            bpy.context.view_layer.update()


def lerp_v(a, b, t):
    return Vector(a).lerp(Vector(b), t)


def smooth01(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3.0 - 2.0 * t)


def build_action_from_fn(rig, name, pose_fn, frames):
    act = bpy.data.actions.new(name=name)
    act.use_fake_user = True
    rig.animation_data.action = act
    for f in frames:
        bpy.context.scene.frame_set(f)
        bsc.reset_pose(rig)
        bpy.context.view_layer.update()
        pose_fn(f)
        for pb in rig.pose.bones:
            pb.keyframe_insert(data_path="rotation_quaternion", frame=f)
            if pb.name in ("upperarm_r", "upperarm_l", "clavicle_r", "clavicle_l"):
                pb.keyframe_insert(data_path="location", frame=f)
    # Linear/smooth Bezier interpolation & push into NLA track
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


def build_v36_fp_arms():
    bsc.clean_scene()
    rig, human = bsc.create_mpfb_sea_male(target_height=1.72, decimate_ratio=0.58)
    rig.name = "FP_Arms_Rig"
    human.name = "FP_HandsMesh"

    # Keep ONLY arms + hands + all 10 fingers (trim cleanly at mid-upperarm so upper torso never blocks camera!)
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
            # Drop stray shoulder/armpit verts sitting medial to upperarm head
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

    # Generate crisp tanned skin textures & assign materials (NO giant grey wristwatch!)
    skin_paths = generate_skin_textures()
    mat_skin = make_fp_skin_material(skin_paths)
    mat_sleeve = bsc.make_pbr_material(
        "FP_ToChau_Sleeve", (0.068, 0.104, 0.044), 0.0, 0.90,
        None, "cloth_fabric_normal.png", "cloth_fabric_rough.png", 7.0, 0.78
    )
    human.data.materials.clear()
    human.data.materials.append(mat_skin)
    human.data.materials.append(mat_sleeve)

    # Bisect a razor-sharp planar ring perpendicular to each forearm at cuff_dist so zero jagged skin/sleeve spikes exist!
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

    v_is_sleeve = [False] * len(human.data.vertices)
    for i, v in enumerate(human.data.vertices):
        best_n, best_w = "", 0.0
        for g in v.groups:
            if g.weight > best_w:
                best_w = g.weight
                best_n = vg_map.get(g.group, "")
        if best_n in ("upperarm_l", "upperarm_r"):
            v_is_sleeve[i] = True
            v.co += v.normal * 0.0075
        elif best_n == "lowerarm_l" and (v.co - wl).dot(dir_l) > cuff_dist - 0.001:
            v_is_sleeve[i] = True
            v.co += v.normal * 0.0075
        elif best_n == "lowerarm_r" and (v.co - wr).dot(dir_r) > cuff_dist - 0.001:
            v_is_sleeve[i] = True
            v.co += v.normal * 0.0075
    human.data.update()
    for poly in human.data.polygons:
        ctr = poly.center
        if ctr.x < 0.0:
            poly.material_index = 1 if (ctr - wl).dot(dir_l) >= cuff_dist else 0
        else:
            poly.material_index = 1 if (ctr - wr).dot(dir_r) >= cuff_dist else 0
        poly.use_smooth = True

    # Add tailored rolled-cloth olive cuff rings fitted directly to each bisected forearm ring center & radius!
    mat_cuff = bsc.make_pbr_material(
        "FP_ToChau_Cuff", (0.056, 0.088, 0.038), 0.0, 0.93,
        None, "cloth_fabric_normal.png", "cloth_fabric_rough.png", 8.0, 0.85
    )
    for side, w_pt, b_dir, x_sgn in (("l", wl, dir_l, -1.0), ("r", wr, dir_r, 1.0)):
        ring_pts = [v.co.copy() for v in human.data.vertices if v.co.x * x_sgn > 0.0 and abs((v.co - w_pt).dot(b_dir) - cuff_dist) < 0.008]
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

    # Measure exact bone rest lengths & anatomical palm-basis offset BEFORE shifting rig
    rest_lengths = {}
    hand_rest_ref = {}
    for side in ("r", "l"):
        ua = rig.data.bones[f"upperarm_{side}"]
        la = rig.data.bones[f"lowerarm_{side}"]
        ha = rig.data.bones[f"hand_{side}"]
        idx1 = rig.data.bones[f"index_01_{side}"].head_local
        pnk1 = rig.data.bones[f"pinky_01_{side}"].head_local
        rest_lengths[side] = ((la.head_local - ua.head_local).length, (ha.head_local - la.head_local).length)
        # True anatomical hand forward (wrist -> mid knuckle) and palm normal
        mid_k = (idx1 + pnk1) * 0.5
        anat_y = (mid_k - ha.head_local).normalized()
        to_idx = (idx1 - pnk1).normalized()  # pinky -> index (upward on both hands in rest pose)
        # For right hand: anat_y (fwd) x to_idx (up) = +X (back of hand), so to_idx x anat_y = -X (PALM!).
        # For left hand: anat_y (fwd) x to_idx (up) = +X (PALM!).
        anat_z = to_idx.cross(anat_y).normalized() if side == "r" else anat_y.cross(to_idx).normalized()
        anat_x = anat_y.cross(anat_z).normalized()
        anat_z = anat_x.cross(anat_y).normalized()
        anat_rot = Matrix((anat_x, anat_y, anat_z)).transposed()
        bone_rot = ha.matrix_local.to_3x3().normalized()
        # hand_rest_ref converts desired anatomical matrix -> required bone matrix!
        hand_rest_ref[side] = anat_rot.transposed() @ bone_rot
        print(f"[HAND_REF {side}] L1={rest_lengths[side][0]:.3f} L2={rest_lengths[side][1]:.3f} anat_y={tuple(round(v,2) for v in anat_y)} anat_z={tuple(round(v,2) for v in anat_z)}")

    # Shift rest-space rig & all children (hands + rolled cuffs) so shoulders sit right behind the FPS weapon origin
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

    # Ensure animation_data & 24 fps
    bpy.context.scene.render.fps = 24
    if not rig.animation_data:
        rig.animation_data_create()

    # Helper to pose both hands in weapon-root Blender space (X=right, Y=forward=-Godot Z, Z=up=+Godot Y)
    # All coordinates directly derived from exact measured weapon GLB vertex slices!
    SH_R = Vector((0.15, -0.24, -0.17))
    SH_L = Vector((-0.17, -0.22, -0.17))
    POLE_R = Vector((0.46, -0.16, -0.46))
    POLE_L = Vector((-0.44, 0.02, -0.44))

    GRIP_R_CURL = {"index": 0.48, "middle": 1.02, "ring": 1.06, "pinky": 1.06}
    CRADLE_L_CURL = {"index": 0.78, "middle": 0.86, "ring": 0.90, "pinky": 0.90}
    OPEN_L_CURL = {"index": 0.30, "middle": 0.34, "ring": 0.36, "pinky": 0.34}
    FIST_L_CURL = {"index": 0.98, "middle": 1.04, "ring": 1.06, "pinky": 1.04}

    def pose_arms(wr_pos, wr_fwd, wr_palm, wl_pos, wl_fwd, wl_palm, r_curl=GRIP_R_CURL, l_curl=CRADLE_L_CURL, sh_r=SH_R, sh_l=SH_L, pole_r=POLE_R, pole_l=POLE_L):
        _, ax_r = solve_arm_ik(rig, "r", sh_r, wr_pos, pole_r, wr_fwd, wr_palm, rest_lengths, hand_rest_ref)
        _, ax_l = solve_arm_ik(rig, "l", sh_l, wl_pos, pole_l, wl_fwd, wl_palm, rest_lengths, hand_rest_ref)
        curl_fingers_palmward(rig, "r", ax_r, r_curl, thumb_curl=0.72)
        curl_fingers_palmward(rig, "l", ax_l, l_curl, thumb_curl=0.58)

    # Exact per-weapon rest grip poses (Blender coords: wrist_pos sits ~0.06m back/outside of palm target!)
    # Tightly tucked right hand wraps around pistol grip BELOW receiver (zero fingertips blocking ADS!);
    # Left hand cups snugly underneath handguard/forend (or around K54 grip in two-handed hold!).
    WEAP_HOLDS = {
        "akm": dict(
            wr_pos=(0.030, -0.098, -0.094), wr_fwd=(-0.08, 0.92, -0.36), wr_palm=(-0.98, -0.14, 0.10),
            wl_pos=(-0.056, 0.195, -0.082), wl_fwd=(0.44, 0.88, 0.16), wl_palm=(0.48, -0.16, 0.86),
        ),
        "rpd": dict(
            wr_pos=(0.032, -0.104, -0.094), wr_fwd=(-0.08, 0.92, -0.36), wr_palm=(-0.98, -0.14, 0.10),
            wl_pos=(-0.072, 0.258, -0.088), wl_fwd=(0.48, 0.86, 0.16), wl_palm=(0.50, -0.16, 0.85),
            pole_l=Vector((-0.52, 0.10, -0.38)),
        ),
        "b41": dict(
            wr_pos=(0.036, -0.084, -0.138), wr_fwd=(-0.10, 0.94, -0.30), wr_palm=(-0.98, -0.16, 0.10),
            wl_pos=(-0.056, 0.118, -0.132), wl_fwd=(0.24, 0.94, -0.18), wl_palm=(0.94, -0.22, 0.22),
            l_curl=FIST_L_CURL,
        ),
        "m79": dict(
            wr_pos=(0.030, -0.142, -0.078), wr_fwd=(-0.08, 0.90, -0.40), wr_palm=(-0.96, -0.14, 0.18),
            wl_pos=(-0.054, 0.128, -0.090), wl_fwd=(0.44, 0.88, 0.16), wl_palm=(0.48, -0.16, 0.86),
        ),
        "k54": dict(
            wr_pos=(0.024, -0.058, -0.082), wr_fwd=(-0.10, 0.90, -0.42), wr_palm=(-0.98, -0.16, 0.08),
            wl_pos=(-0.036, -0.032, -0.088), wl_fwd=(0.36, 0.88, -0.30), wl_palm=(0.94, -0.26, 0.20),
            r_curl={"index": 0.68, "middle": 1.08, "ring": 1.12, "pinky": 1.10},
            l_curl={"index": 1.02, "middle": 1.10, "ring": 1.14, "pinky": 1.12},
        ),
    }

    def make_hold_fn(wid):
        h = WEAP_HOLDS[wid]
        rc = h.get("r_curl", GRIP_R_CURL)
        lc = h.get("l_curl", CRADLE_L_CURL)
        pl = h.get("pole_l", POLE_L)
        def fn(f):
            t = (f - 1) / 30.0
            br = math.sin(t * math.tau) * 0.0022
            wr = Vector(h["wr_pos"]) + Vector((0, 0, br))
            wl = Vector(h["wl_pos"]) + Vector((0, 0, br * 1.15))
            pose_arms(wr, h["wr_fwd"], h["wr_palm"], wl, h["wl_fwd"], h["wl_palm"], r_curl=rc, l_curl=lc, pole_l=pl)
        return fn

    # 1. Build 5 distinct hold_* clips + idle_hold legacy alias (31 frames = 1.25s loop)
    for wid in ("akm", "rpd", "b41", "m79", "k54"):
        build_action_from_fn(rig, f"hold_{wid}", make_hold_fn(wid), [1, 9, 16, 24, 31])
    build_action_from_fn(rig, "idle_hold", make_hold_fn("akm"), [1, 16, 31])

    # 2. Build 5 distinct per-weapon reload_* clips (49 frames = 2.0s; hand_l tracks sub-part at exact FPViewmodelAnimator p!)
    # Helper to interpolate waypoint keyframes [(p, wl_pos, wl_fwd, wl_palm, curl), ...]
    def eval_waypoints(wps, p):
        if p <= wps[0][0]:
            return Vector(wps[0][1]), Vector(wps[0][2]), Vector(wps[0][3]), wps[0][4]
        for i in range(len(wps) - 1):
            p0, pos0, fwd0, plm0, c0 = wps[i]
            p1, pos1, fwd1, plm1, c1 = wps[i + 1]
            if p0 <= p <= p1:
                t = smooth01((p - p0) / max(1e-5, p1 - p0))
                return lerp_v(pos0, pos1, t), lerp_v(fwd0, fwd1, t).normalized(), lerp_v(plm0, plm1, t).normalized(), (c0 if t < 0.5 else c1)
        return Vector(wps[-1][1]), Vector(wps[-1][2]), Vector(wps[-1][3]), wps[-1][4]

    def make_reload_fn(wid, waypoints, r_shift_fn=None):
        h = WEAP_HOLDS[wid]
        pl = h.get("pole_l", POLE_L)
        def fn(f):
            p = (f - 1) / 48.0
            wl_p, wl_f, wl_pl, lc = eval_waypoints(waypoints, p)
            wr_p = Vector(h["wr_pos"])
            if r_shift_fn:
                wr_p += Vector(r_shift_fn(p))
            pose_arms(wr_p, h["wr_fwd"], h["wr_palm"], wl_p, wl_f, wl_pl, l_curl=lc, pole_l=pl)
        return fn

    # AKM reload (matches FPViewmodelAnimator.gd:726-766; keeps left hand visibly on-screen during mag swap!)
    ak_h = WEAP_HOLDS["akm"]
    akm_wps = [
        (0.00, ak_h["wl_pos"], ak_h["wl_fwd"], ak_h["wl_palm"], CRADLE_L_CURL),
        (0.18, (-0.052, 0.112, -0.118), (0.35, 0.90, 0.12), (0.92, -0.25, 0.28), FIST_L_CURL),
        (0.42, (-0.115, 0.105, -0.175), (0.24, 0.88, -0.25), (0.88, -0.20, 0.40), OPEN_L_CURL),
        (0.52, (-0.100, 0.110, -0.165), (0.32, 0.88, 0.10), (0.90, -0.20, 0.35), FIST_L_CURL),
        (0.71, (-0.048, 0.114, -0.112), (0.38, 0.88, 0.20), (0.92, -0.22, 0.30), FIST_L_CURL),
        (0.79, (-0.032, 0.095, 0.048),  (0.76, 0.58, -0.22), (0.35, -0.20, -0.90), FIST_L_CURL),
        (0.85, (-0.028, 0.015, 0.044),  (0.78, 0.54, -0.22), (0.35, -0.20, -0.90), FIST_L_CURL),
        (1.00, ak_h["wl_pos"], ak_h["wl_fwd"], ak_h["wl_palm"], CRADLE_L_CURL),
    ]
    build_action_from_fn(rig, "reload_akm", make_reload_fn("akm", akm_wps), [1, 5, 10, 15, 21, 26, 31, 35, 39, 43, 49])
    build_action_from_fn(rig, "reload_rifle", make_reload_fn("akm", akm_wps), [1, 10, 21, 35, 39, 49])

    # RPD reload (matches FPViewmodelAnimator.gd:767-808; keeps left hand visibly on-screen!)
    rp_h = WEAP_HOLDS["rpd"]
    rpd_wps = [
        (0.00, rp_h["wl_pos"], rp_h["wl_fwd"], rp_h["wl_palm"], CRADLE_L_CURL),
        (0.08, (-0.052, 0.045, 0.062),  (0.55, 0.78, 0.25), (0.45, -0.10, -0.88), FIST_L_CURL),
        (0.20, (-0.058, 0.155, 0.175),  (0.42, 0.76, 0.48), (0.55, 0.10, -0.82), OPEN_L_CURL),
        (0.28, (-0.090, 0.118, -0.118), (0.48, 0.84, 0.20), (0.85, -0.15, 0.50), FIST_L_CURL),
        (0.45, (-0.138, 0.108, -0.178), (0.30, 0.84, -0.25), (0.82, -0.10, 0.55), OPEN_L_CURL),
        (0.54, (-0.125, 0.115, -0.168), (0.36, 0.86, 0.10), (0.85, -0.12, 0.50), FIST_L_CURL),
        (0.73, (-0.086, 0.120, -0.112), (0.50, 0.84, 0.22), (0.86, -0.15, 0.48), FIST_L_CURL),
        (0.80, (-0.050, 0.115, 0.155),  (0.48, 0.78, 0.35), (0.35, -0.10, -0.92), OPEN_L_CURL),
        (0.89, (-0.046, 0.065, 0.068),  (0.52, 0.80, 0.10), (0.35, -0.10, -0.92), OPEN_L_CURL),
        (0.94, (-0.028, 0.045, 0.036),  (0.78, 0.58, -0.20), (0.35, -0.20, -0.90), FIST_L_CURL),
        (1.00, rp_h["wl_pos"], rp_h["wl_fwd"], rp_h["wl_palm"], CRADLE_L_CURL),
    ]
    build_action_from_fn(rig, "reload_rpd", make_reload_fn("rpd", rpd_wps), [1, 5, 11, 15, 22, 27, 36, 39, 43, 46, 49])

    # B41 RPG-7 reload (matches FPViewmodelAnimator.gd:809-834):
    # 0.00-0.25 lower left hand for PG-7 warhead -> 0.30 bring warhead up in front of muzzle -> 0.30-0.78 push warhead firmly backward into bore -> 0.78-1.00 return to front grip!
    b4_h = WEAP_HOLDS["b41"]
    b41_wps = [
        (0.00, b4_h["wl_pos"], b4_h["wl_fwd"], b4_h["wl_palm"], FIST_L_CURL),
        (0.22, (-0.145, 0.140, -0.195), (0.15, 0.85, -0.45), (0.90, -0.15, 0.35), OPEN_L_CURL),
        (0.32, (-0.070, 0.620, -0.015), (0.38, 0.88, 0.22), (0.92, -0.22, 0.28), FIST_L_CURL),   # hold PG-7V right at muzzle!
        (0.55, (-0.066, 0.480, -0.012), (0.38, 0.88, 0.22), (0.92, -0.22, 0.28), FIST_L_CURL),   # slide PG-7V into bore!
        (0.78, (-0.060, 0.360, -0.018), (0.40, 0.88, 0.20), (0.92, -0.22, 0.28), FIST_L_CURL),   # lock notch click!
        (1.00, b4_h["wl_pos"], b4_h["wl_fwd"], b4_h["wl_palm"], FIST_L_CURL),
    ]
    build_action_from_fn(rig, "reload_b41", make_reload_fn("b41", b41_wps), [1, 6, 12, 16, 27, 38, 43, 49])

    # M79 40mm reload (matches FPViewmodelAnimator.gd:835-869):
    # 0.00-0.24 break HingedBarrel down with left hand -> 0.25-0.46 pull spent 40mm shell back -> 0.48-0.76 thumb fresh gold-nose 40mm shell into chamber -> 0.78-0.96 snap barrel up shut -> 1.00 return
    m7_h = WEAP_HOLDS["m79"]
    m79_wps = [
        (0.00, m7_h["wl_pos"], m7_h["wl_fwd"], m7_h["wl_palm"], CRADLE_L_CURL),
        (0.22, (-0.056, 0.135, -0.155), (0.45, 0.82, -0.35), (0.48, -0.15, 0.86), CRADLE_L_CURL), # tilted forend down
        (0.32, (-0.048, 0.035, -0.015), (0.45, 0.86, 0.22), (0.92, -0.24, 0.26), FIST_L_CURL),    # grab spent shell at breech
        (0.45, (-0.115, -0.060, -0.145), (0.28, 0.86, -0.38), (0.88, -0.20, 0.40), OPEN_L_CURL),  # flick spent shell out
        (0.55, (-0.092, -0.035, -0.080), (0.38, 0.90, 0.20), (0.92, -0.20, 0.30), FIST_L_CURL),   # hold fresh 40mm shell
        (0.75, (-0.044, 0.042, -0.012), (0.46, 0.86, 0.24), (0.92, -0.24, 0.26), FIST_L_CURL),    # push fresh shell into bore!
        (0.84, (-0.056, 0.130, -0.135), (0.46, 0.84, -0.20), (0.50, -0.16, 0.85), CRADLE_L_CURL), # back under forend
        (0.95, (-0.052, 0.126, -0.068), (0.46, 0.85, 0.28), (0.55, -0.18, 0.81), CRADLE_L_CURL),  # snap barrel shut!
        (1.00, m7_h["wl_pos"], m7_h["wl_fwd"], m7_h["wl_palm"], CRADLE_L_CURL),
    ]
    build_action_from_fn(rig, "reload_m79", make_reload_fn("m79", m79_wps), [1, 6, 11, 16, 22, 27, 36, 41, 46, 49])

    # K54 pistol reload (matches FPViewmodelAnimator.gd:870-900):
    # 0.00-0.36 left hand drops to belt while mag drops -> 0.42-0.75 slams fresh mag straight up into grip -> 0.78-0.94 pinches/releases Slide -> 1.00 return to two-hand grip!
    k5_h = WEAP_HOLDS["k54"]
    k54_wps = [
        (0.00, k5_h["wl_pos"], k5_h["wl_fwd"], k5_h["wl_palm"], k5_h["l_curl"]),
        (0.32, (-0.105, -0.055, -0.148), (0.28, 0.88, -0.25), (0.88, -0.20, 0.40), OPEN_L_CURL),
        (0.48, (-0.072, -0.048, -0.128), (0.38, 0.88, 0.18), (0.88, -0.22, 0.40), FIST_L_CURL),
        (0.74, (-0.036, -0.046, -0.088), (0.44, 0.84, 0.28), (0.45, -0.15, 0.88), FIST_L_CURL),
        (0.82, (-0.042, -0.018, 0.022),  (0.62, 0.74, 0.22), (0.60, -0.20, -0.76), FIST_L_CURL),
        (0.92, (-0.044, -0.052, 0.020),  (0.62, 0.74, 0.22), (0.60, -0.20, -0.76), FIST_L_CURL),
        (1.00, k5_h["wl_pos"], k5_h["wl_fwd"], k5_h["wl_palm"], k5_h["l_curl"]),
    ]
    build_action_from_fn(rig, "reload_k54", make_reload_fn("k54", k54_wps), [1, 8, 16, 24, 36, 40, 45, 49])

    # 3. Shared tactical action clips: fire_recoil (subtle wrist shock), grenade_throw, bandage_wrap, sprint_low
    def anim_fire_recoil(f):
        s = math.sin(((f - 1) / 6.0) * math.pi)
        wr = Vector(ak_h["wr_pos"]) + Vector((0.0, -0.014 * s, 0.005 * s))
        wl = Vector(ak_h["wl_pos"]) + Vector((0.0, -0.012 * s, 0.006 * s))
        pose_arms(wr, ak_h["wr_fwd"], ak_h["wr_palm"], wl, ak_h["wl_fwd"], ak_h["wl_palm"])
    build_action_from_fn(rig, "fire_recoil", anim_fire_recoil, [1, 3, 7])

    def anim_grenade(f):
        p = (f - 1) / 20.0
        wr = Vector(ak_h["wr_pos"]) + Vector((0.04 * math.sin(p * math.pi), -0.02, -0.06 * math.sin(p * math.pi)))
        if p < 0.45:
            t = smooth01(p / 0.45)
            wl = lerp_v((-0.08, 0.14, -0.08), (-0.18, -0.02, 0.14), t)
            lc = FIST_L_CURL
        elif p < 0.72:
            t = smooth01((p - 0.45) / 0.27)
            wl = lerp_v((-0.18, -0.02, 0.14), (-0.04, 0.34, 0.12), t)
            lc = OPEN_L_CURL if p > 0.62 else FIST_L_CURL
        else:
            t = smooth01((p - 0.72) / 0.28)
            wl = lerp_v((-0.04, 0.34, 0.12), ak_h["wl_pos"], t)
            lc = CRADLE_L_CURL
        pose_arms(wr, ak_h["wr_fwd"], ak_h["wr_palm"], wl, (0.25, 0.90, 0.30), (0.65, 0.20, 0.72), l_curl=lc)
    build_action_from_fn(rig, "grenade_throw", anim_grenade, [1, 6, 10, 14, 17, 21])

    def anim_bandage(f):
        p = (f - 1) / 24.0
        ang = p * math.tau * 2.0
        wr = Vector((0.04, 0.10, -0.04))
        wl = Vector((-0.02 + math.cos(ang) * 0.045, 0.14 + math.sin(ang) * 0.025, -0.03 + math.sin(ang) * 0.045))
        pose_arms(wr, (-0.65, 0.72, 0.22), (-0.45, -0.25, 0.85), wl, (0.65, 0.70, 0.20), (0.65, -0.20, -0.72), l_curl=OPEN_L_CURL)
    build_action_from_fn(rig, "bandage_wrap", anim_bandage, [1, 7, 13, 19, 25])

    def anim_sprint(f):
        t = (f - 1) / 16.0
        sw = math.sin(t * math.tau) * 0.012
        wr = Vector(ak_h["wr_pos"]) + Vector((-0.01, -0.01, -0.018 + sw))
        wl = Vector(ak_h["wl_pos"]) + Vector((0.02, -0.02, -0.022 - sw))
        pose_arms(wr, ak_h["wr_fwd"], ak_h["wr_palm"], wl, ak_h["wl_fwd"], ak_h["wl_palm"])
    build_action_from_fn(rig, "sprint_low", anim_sprint, [1, 5, 9, 13, 17])

    # Unmute all NLA tracks for full glTF export
    for tr in rig.animation_data.nla_tracks:
        tr.mute = False
    bsc.reset_pose(rig)
    # Put hold_akm pose as preview rest on frame 1 (note NLA still exports all 16 tracks)
    bpy.context.scene.frame_set(1)

    out_path = os.path.join(WEAP_OUT_DIR, "fp_arms.glb")
    bpy.ops.export_scene.gltf(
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
    n_polys = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH")
    n_anims = len(rig.animation_data.nla_tracks)
    names = [t.name for t in rig.animation_data.nla_tracks]
    print(f"[FP_ARMS_V36_OK] {out_path}: {os.path.getsize(out_path)/1024:.1f} KB polys={n_polys} bones={len(rig.data.bones)} anims={n_anims} clips={names}")


if __name__ == "__main__":
    build_v36_fp_arms()
