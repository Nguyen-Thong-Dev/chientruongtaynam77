import bpy
import bmesh
import math
import mathutils
import os

PROJECT_ROOT = r"C:\ChienTruongTayNam77_FPS"
PBR_DIR = os.path.join(PROJECT_ROOT, "assets", "textures", "pbr")
CHAR_OUT_DIR = os.path.join(PROJECT_ROOT, "assets", "models", "characters")
WEAP_OUT_DIR = os.path.join(PROJECT_ROOT, "assets", "models", "weapons")


def clean_scene():
    if bpy.context.object and bpy.context.object.mode != 'OBJECT':
        bpy.ops.object.mode_set(mode='OBJECT')
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for col in (bpy.data.meshes, bpy.data.materials, bpy.data.images, bpy.data.armatures, bpy.data.actions, bpy.data.cameras, bpy.data.lights):
        for item in list(col):
            if item.users == 0:
                col.remove(item)


def load_pbr_img(filename, colorspace='sRGB'):
    fp = os.path.join(PBR_DIR, filename) if filename else ""
    if not fp or not os.path.exists(fp):
        return None
    img = bpy.data.images.load(fp, check_existing=True)
    img.colorspace_settings.name = colorspace
    if img.size[0] > 512 or img.size[1] > 512:
        img.scale(512, 512)
    img.pack()
    return img


def make_pbr_material(name, tint, metallic=0.0, rough=0.78, alb=None, nrm=None, rgh=None, uv_scale=3.0, nrm_str=0.55):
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

    im_a = load_pbr_img(alb, 'sRGB')
    if im_a:
        ta = nt.nodes.new("ShaderNodeTexImage")
        ta.image = im_a
        nt.links.new(mp.outputs["Vector"], ta.inputs["Vector"])
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = 'RGBA'
        mix.blend_type = 'MULTIPLY'
        mix.inputs["Factor"].default_value = 0.85
        mix.inputs[6].default_value = (*tint, 1.0)
        nt.links.new(ta.outputs["Color"], mix.inputs[7])
        nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])

    im_r = load_pbr_img(rgh, 'Non-Color')
    if im_r:
        tr = nt.nodes.new("ShaderNodeTexImage")
        tr.image = im_r
        nt.links.new(mp.outputs["Vector"], tr.inputs["Vector"])
        mr = nt.nodes.new("ShaderNodeMapRange")
        mr.inputs["To Min"].default_value = max(0.18, rough - 0.16)
        mr.inputs["To Max"].default_value = min(0.96, rough + 0.14)
        nt.links.new(tr.outputs["Color"], mr.inputs["Value"])
        nt.links.new(mr.outputs["Result"], bsdf.inputs["Roughness"])

    im_n = load_pbr_img(nrm, 'Non-Color')
    if im_n:
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = im_n
        nt.links.new(mp.outputs["Vector"], tn.inputs["Vector"])
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nm.inputs["Strength"].default_value = nrm_str
        nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def create_mpfb_sea_male(target_height=1.70, decimate_ratio=0.22):
    from bl_ext.blender_org.mpfb.services.humanservice import HumanService
    from bl_ext.blender_org.mpfb.services.targetservice import TargetService

    macro = TargetService.get_default_macro_info_dict()
    macro["gender"] = 1.0
    macro["age"] = 0.52
    macro["muscle"] = 0.62
    macro["weight"] = 0.45
    macro["height"] = 0.50
    if "race" in macro and isinstance(macro["race"], dict):
        macro["race"]["asian"] = 0.92
        macro["race"]["caucasian"] = 0.04
        macro["race"]["african"] = 0.04

    human = HumanService.create_human(
        detailed_helpers=False,
        extra_vertex_groups=False,
        feet_on_ground=False,
        scale=0.1,
        macro_detail_dict=macro,
    )
    rig = HumanService.add_builtin_rig(human, "game_engine", import_weights=True)

    # Bake MPFB2 morph shape keys cleanly into base mesh FIRST, then refit armature to baked mesh!
    if human.data.shape_keys:
        bpy.ops.object.select_all(action='DESELECT')
        human.select_set(True)
        bpy.context.view_layer.objects.active = human
        bpy.ops.object.shape_key_remove(all=True, apply_mix=True)
    from bl_ext.blender_org.mpfb.services.rigservice import RigService
    RigService.refit_existing_armature(rig, human)

    # CRITICAL: Apply MPFB2 'Hide helpers' MASK modifier to permanently delete skirt/hair-curtain/JointCubes helpers!
    bpy.ops.object.select_all(action='DESELECT')
    human.select_set(True)
    bpy.context.view_layer.objects.active = human
    for m in list(human.modifiers):
        if m.type == 'MASK':
            bpy.ops.object.modifier_apply(modifier=m.name)
    for helper_vg in ("HelperGeometry", "JointCubes", "body"):
        vg = human.vertex_groups.get(helper_vg)
        if vg:
            human.vertex_groups.remove(vg)

    # SAFELY rotate +180 deg Z & snap feet to Z=0 WITHOUT ever breaking parent_inverse/skin bind!
    # Both human AND rig share the exact same centered [-0.845, +0.849] origin from MPFB2!
    human_mw = human.matrix_world.copy()
    rig_mw = rig.matrix_world.copy()
    human.parent = None
    human.matrix_parent_inverse = mathutils.Matrix.Identity(4)
    human.matrix_world = human_mw
    rig.matrix_world = rig_mw

    # Compute exact Z shift to place feet at Z=0 and exact uniform scale to hit target_height
    bb = [human.matrix_world @ mathutils.Vector(c) for c in human.bound_box]
    min_z = min(v.z for v in bb)
    cur_h = max(v.z for v in bb) - min_z
    sf = target_height / max(cur_h, 0.5)

    # Transform matrix: shift feet to Z=0, scale uniformly to target_height, rotate 180 deg around Z so face -> +Y (Godot -Z)
    xf_world = (
        mathutils.Matrix.Rotation(math.pi, 4, 'Z')
        @ mathutils.Matrix.Scale(sf, 4)
        @ mathutils.Matrix.Translation((0.0, 0.0, -min_z))
    )

    # Apply xf_world identically to rig (separately!) and human (separately!)
    for obj in (rig, human):
        obj.matrix_world = xf_world @ obj.matrix_world
        bpy.ops.object.select_all(action='DESELECT')
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Hard mathematical self-check: bones MUST sit inside their exact vertex groups!
    for check_b, tol in (("head", 0.13), ("hand_r", 0.08), ("index_01_r", 0.045), ("foot_r", 0.05)):
        b = rig.data.bones.get(check_b)
        vg = human.vertex_groups.get(check_b)
        if b and vg:
            pts = [v.co for v in human.data.vertices if any(g.group == vg.index and g.weight > 0.5 for g in v.groups)]
            if pts:
                vg_avg = sum(pts, mathutils.Vector((0.0, 0.0, 0.0))) / len(pts)
                b_mid = (b.head_local + b.tail_local) * 0.5
                err = (b_mid - vg_avg).length
                assert err < tol, f"Bone-mesh desync on {check_b}: err={err:.4f}m (tol={tol}) bone={b_mid} vg={vg_avg}"

    # Re-parent human cleanly to rig with identity matrix_parent_inverse
    human.parent = rig
    human.matrix_parent_inverse = mathutils.Matrix.Identity(4)
    human.location = (0.0, 0.0, 0.0)
    human.rotation_euler = (0.0, 0.0, 0.0)
    human.scale = (1.0, 1.0, 1.0)

    # Gentle mobile decimation BEFORE Armature modifier while preserving weights
    if decimate_ratio < 0.99:
        bpy.ops.object.select_all(action='DESELECT')
        human.select_set(True)
        bpy.context.view_layer.objects.active = human
        mod = human.modifiers.new("MobileDecimate", type='DECIMATE')
        mod.ratio = decimate_ratio
        bpy.ops.object.modifier_move_to_index(modifier=mod.name, index=0)
        bpy.ops.object.modifier_apply(modifier=mod.name)
    human.data.validate(verbose=False)

    # Ensure smooth shading on organic body
    for p in human.data.polygons:
        p.use_smooth = True

    return rig, human


def assign_soldier_materials(human, faction="vn"):
    human.data.materials.clear()
    if faction == "vn":
        mat_skin = make_pbr_material("VN_Skin", (0.30, 0.16, 0.095), 0.0, 0.56, None, None, None)
        mat_hair = make_pbr_material("VN_Hair", (0.018, 0.016, 0.014), 0.0, 0.84)
        mat_shirt = make_pbr_material("VN_ToChau_Shirt", (0.075, 0.115, 0.048), 0.0, 0.88, None, "cloth_fabric_normal.png", "cloth_fabric_rough.png", 6.5, 0.72)
        mat_pants = make_pbr_material("VN_ToChau_Pants", (0.058, 0.090, 0.038), 0.0, 0.90, None, "cloth_fabric_normal.png", "cloth_fabric_rough.png", 6.5, 0.72)
        mat_boots = make_pbr_material("VN_Boots", (0.038, 0.042, 0.030), 0.05, 0.80, "sandbag_burlap_albedo.png", "sandbag_burlap_normal.png", "sandbag_burlap_rough.png", 4.0, 0.45)
    else:
        mat_skin = make_pbr_material("KR_Skin", (0.25, 0.13, 0.075), 0.0, 0.58)
        mat_hair = make_pbr_material("KR_Hair", (0.015, 0.015, 0.015), 0.0, 0.85)
        mat_shirt = make_pbr_material("KR_BlackPajama_Shirt", (0.025, 0.027, 0.030), 0.0, 0.90, None, "cloth_fabric_normal.png", "cloth_fabric_rough.png", 6.5, 0.75)
        mat_pants = make_pbr_material("KR_BlackPajama_Pants", (0.020, 0.022, 0.025), 0.0, 0.92, None, "cloth_fabric_normal.png", "cloth_fabric_rough.png", 6.5, 0.75)
        mat_boots = make_pbr_material("KR_TireSandals", (0.018, 0.018, 0.020), 0.08, 0.82)

    mats = [mat_skin, mat_hair, mat_shirt, mat_pants, mat_boots]
    for m in mats:
        human.data.materials.append(m)

    # Assign material indices cleanly using vertex groups + subtle military BDU cloth bulk!
    vg_names = {vg.index: vg.name for vg in human.vertex_groups}
    hand_bones = {"hand_l", "hand_r"}
    finger_prefixes = ("index_", "middle_", "ring_", "pinky_", "thumb_")
    head_bones = {"head", "neck_01"}
    foot_bones = {"foot_l", "foot_r", "ball_l", "ball_r"}
    leg_bones = {"thigh_l", "thigh_r", "calf_l", "calf_r"}

    def dominant_bone(v):
        best_n = ""
        best_w = 0.0
        for g in v.groups:
            if g.weight > best_w:
                best_w = g.weight
                best_n = vg_names.get(g.group, "")
        return best_n

    v_bones = [dominant_bone(v) for v in human.data.vertices]
    # Add natural field-fatigue cloth volume on tunic & trousers (keep face, neck, hands bare skin!)
    for i, v in enumerate(human.data.vertices):
        bn = v_bones[i]
        is_hand = (bn in hand_bones) or any(bn.startswith(fp) for fp in finger_prefixes)
        is_head = (bn in head_bones) or (v.co.z > 1.44)
        is_foot = (bn in foot_bones) or (v.co.z < 0.13)
        if not is_hand and not is_head and not is_foot:
            bulk = 0.011 if (bn in leg_bones or v.co.z < 0.92) else 0.0085
            v.co += v.normal * bulk
    human.data.update()

    for poly in human.data.polygons:
        ctr = poly.center
        bnames = [v_bones[vi] for vi in poly.vertices]
        primary_b = max(set(bnames), key=bnames.count)
        if primary_b in hand_bones or any(primary_b.startswith(fp) for fp in finger_prefixes):
            poly.material_index = 0  # Skin hands
        elif primary_b in head_bones or ctr.z > 1.49:
            # Hair on back/top of skull, skin on face & neck (keep shoulders tunic cloth!)
            if ctr.z > 1.56 and ctr.y < 0.04:
                poly.material_index = 1
            else:
                poly.material_index = 0
        elif primary_b in foot_bones or ctr.z < 0.14:
            poly.material_index = 4  # Boots
        elif primary_b in leg_bones or ctr.z < 0.88:
            poly.material_index = 3  # Trousers
        else:
            poly.material_index = 2  # Tunic / Shirt


def add_weighted_gear(rig, name, mesh_builder_fn, bone_name, mat):
    obj = mesh_builder_fn(name)
    if mat:
        obj.data.materials.clear()
        obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.use_smooth = True
    # Ensure UV layer exists for glTF PBR export
    if not obj.data.uv_layers:
        bpy.ops.object.select_all(action='DESELECT')
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.mode_set(mode='EDIT')
        bpy.ops.mesh.select_all(action='SELECT')
        bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.02)
        bpy.ops.object.mode_set(mode='OBJECT')
    # Skin 100% to target bone via Armature modifier
    vg = obj.vertex_groups.new(name=bone_name)
    vg.add(list(range(len(obj.data.vertices))), 1.0, 'REPLACE')
    obj.parent = rig
    arm_mod = obj.modifiers.new("Armature", type='ARMATURE')
    arm_mod.object = rig
    return obj


def attach_vn_equipment(rig):
    mat_pith = make_pbr_material("VN_PithHelmet", (0.29, 0.39, 0.21), 0.0, 0.80, "armor_olive_albedo.png", "cloth_fabric_normal.png", "cloth_fabric_rough.png", 3.0, 0.5)
    mat_star_red = make_pbr_material("VN_StarRed", (0.72, 0.11, 0.09), 0.15, 0.45)
    mat_star_gold = make_pbr_material("VN_StarGold", (0.95, 0.78, 0.18), 0.78, 0.28)
    mat_canvas = make_pbr_material("VN_CanvasRig", (0.34, 0.37, 0.24), 0.0, 0.88, "sandbag_burlap_albedo.png", "sandbag_burlap_normal.png", "sandbag_burlap_rough.png", 4.0, 0.6)
    mat_leather = make_pbr_material("VN_BeltLeather", (0.18, 0.12, 0.08), 0.05, 0.65)
    mat_pack = make_pbr_material("VN_BaloConCoc", (0.24, 0.30, 0.18), 0.0, 0.88, "sandbag_burlap_albedo.png", "cloth_fabric_normal.png", "cloth_fabric_rough.png", 3.5, 0.55)

    hb = rig.data.bones["head"]
    hz = hb.head_local.z + 0.048
    hy = hb.head_local.y + 0.016

    # 0. Real anatomical eyeballs inside sockets + folded military tunic collar (clean seam!)
    mat_eye = make_pbr_material("VN_EyeDark", (0.05, 0.035, 0.025), 0.1, 0.15)
    mat_collar = make_pbr_material("VN_CollarCloth", (0.068, 0.105, 0.044), 0.0, 0.88, None, "cloth_fabric_normal.png", "cloth_fabric_rough.png", 6.0, 0.7)
    def build_eyes(name):
        parts = []
        for ex in (-0.031, 0.031):
            bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=0.011, location=(ex, hb.head_local.y + 0.082, hb.head_local.z + 0.055))
            parts.append(bpy.context.active_object)
        bpy.ops.object.select_all(action='DESELECT')
        for p in parts: p.select_set(True)
        bpy.context.view_layer.objects.active = parts[0]
        bpy.ops.object.join()
        res = bpy.context.view_layer.objects.active; res.name = name; return res
    add_weighted_gear(rig, "VN_Eyes", build_eyes, "head", mat_eye)

    nk = rig.data.bones["neck_01"]
    def build_collar(name):
        bpy.ops.mesh.primitive_torus_add(major_radius=0.074, minor_radius=0.014, major_segments=16, minor_segments=8, location=(0.0, nk.head_local.y + 0.008, nk.head_local.z - 0.008))
        o = bpy.context.active_object
        o.scale = (1.14, 1.06, 0.85)
        bpy.ops.object.transform_apply(scale=True)
        o.name = name
        return o
    add_weighted_gear(rig, "VN_TunicCollar", build_collar, "spine_03", mat_collar)

    # 1. Authentic Vietnamese Pith Helmet (Mu coi) seated snugly over brow + red/gold star badge
    def build_pith(name):
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=18, v_segments=10, radius=0.116)
        for v in bm.verts:
            if v.co.z < -0.012:
                brim_t = min(1.0, (-v.co.z - 0.012) / 0.07)
                v.co.x *= 1.0 + 0.36 * brim_t
                v.co.y *= 1.0 + 0.44 * brim_t
                v.co.z = -0.015 - 0.024 * brim_t
            else:
                v.co.y *= 1.12
                v.co.z *= 0.94
            v.co += mathutils.Vector((0.0, hy - 0.006, hz + 0.036))
        mesh = bpy.data.meshes.new(name)
        bm.to_mesh(mesh)
        bm.free()
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        return obj

    add_weighted_gear(rig, "VN_PithHelmet", build_pith, "head", mat_pith)

    # Helmet red badge + yellow star emblem on front (+Y)
    def build_badge(name):
        bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.018, depth=0.008, location=(0.0, hy + 0.126, hz + 0.048), rotation=(math.radians(82), 0, 0))
        o = bpy.context.active_object
        o.name = name
        return o
    add_weighted_gear(rig, "VN_HelmetBadge", build_badge, "head", mat_star_red)

    def build_star(name):
        bpy.ops.mesh.primitive_cylinder_add(vertices=5, radius=0.011, depth=0.006, location=(0.0, hy + 0.131, hz + 0.048), rotation=(math.radians(82), 0, math.radians(36)))
        o = bpy.context.active_object
        o.name = name
        return o
    add_weighted_gear(rig, "VN_HelmetStar", build_star, "head", mat_star_gold)

    # 2. Chicom / Type 56 3-Cell AK Chest Rig (Bao xe AK) skinned to spine_03
    s3 = rig.data.bones["spine_03"]
    cz = s3.head_local.z + 0.06
    def build_rig_pouches(name):
        parts = []
        for dx in (-0.088, 0.0, 0.088):
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=(dx, 0.125, cz - 0.02))
            p = bpy.context.active_object
            p.scale = (0.068, 0.042, 0.145)
            p.rotation_euler = (math.radians(-6), 0, math.radians(-dx * 160))
            bpy.ops.object.transform_apply(scale=True, rotation=True)
            parts.append(p)
        # Side grenade pouches
        for sx in (-0.155, 0.155):
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=(sx, 0.085, cz - 0.04))
            p = bpy.context.active_object
            p.scale = (0.048, 0.046, 0.095)
            bpy.ops.object.transform_apply(scale=True)
            parts.append(p)
        bpy.ops.object.select_all(action='DESELECT')
        for p in parts: p.select_set(True)
        bpy.context.view_layer.objects.active = parts[0]
        bpy.ops.object.join()
        res = bpy.context.view_layer.objects.active
        res.name = name
        return res
    add_weighted_gear(rig, "VN_ChestRig", build_rig_pouches, "spine_03", mat_canvas)

    # 3. Waist Belt + Canteen skinned to spine_01
    s1 = rig.data.bones["spine_01"]
    bz = s1.head_local.z
    def build_belt(name):
        bpy.ops.mesh.primitive_cylinder_add(vertices=18, radius=0.165, depth=0.052, location=(0.0, 0.005, bz))
        o = bpy.context.active_object
        o.scale = (1.06, 0.80, 1.0)
        bpy.ops.object.transform_apply(scale=True)
        o.name = name
        return o
    add_weighted_gear(rig, "VN_Belt", build_belt, "spine_01", mat_leather)

    # 4. Balo con coc (compact jungle rucksack) skinned to spine_02
    s2 = rig.data.bones["spine_02"]
    def build_pack(name):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, -0.175, s2.head_local.z + 0.10))
        o = bpy.context.active_object
        o.scale = (0.28, 0.14, 0.34)
        bpy.ops.object.transform_apply(scale=True)
        b_mod = o.modifiers.new("Bevel", type='BEVEL')
        b_mod.width = 0.03
        b_mod.segments = 2
        bpy.ops.object.modifier_apply(modifier=b_mod.name)
        o.name = name
        return o
    add_weighted_gear(rig, "VN_Rucksack", build_pack, "spine_02", mat_pack)


def attach_kr_equipment(rig):
    mat_cap = make_pbr_material("KR_FieldCap", (0.08, 0.09, 0.075), 0.0, 0.88, None, "cloth_fabric_normal.png", "cloth_fabric_rough.png", 4.0, 0.55)
    mat_krama = make_pbr_material("KR_KramaScarf", (0.95, 0.90, 0.88), 0.0, 0.86, "krama_weave_albedo.png", "cloth_fabric_normal.png", "cloth_fabric_rough.png", 4.5, 0.6)
    mat_pouch = make_pbr_material("KR_CanvasPouch", (0.24, 0.23, 0.18), 0.0, 0.90, "sandbag_burlap_albedo.png", "sandbag_burlap_normal.png", "sandbag_burlap_rough.png", 4.0, 0.6)

    hb = rig.data.bones["head"]
    hz = hb.head_local.z + 0.052
    hy = hb.head_local.y + 0.016

    mat_eye_kr = make_pbr_material("KR_EyeDark", (0.04, 0.03, 0.02), 0.1, 0.15)
    def build_kr_eyes(name):
        parts = []
        for ex in (-0.031, 0.031):
            bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=0.011, location=(ex, hb.head_local.y + 0.082, hb.head_local.z + 0.055))
            parts.append(bpy.context.active_object)
        bpy.ops.object.select_all(action='DESELECT')
        for p in parts: p.select_set(True)
        bpy.context.view_layer.objects.active = parts[0]
        bpy.ops.object.join()
        res = bpy.context.view_layer.objects.active; res.name = name; return res
    add_weighted_gear(rig, "KR_Eyes", build_kr_eyes, "head", mat_eye_kr)

    # 1. Soft Chinese-style Patrol Cap with front visor (+Y) seated snugly over brow
    def build_cap(name):
        bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.106, depth=0.092, location=(0.0, hy - 0.004, hz + 0.058))
        crown = bpy.context.active_object
        crown.scale = (0.96, 1.08, 1.0)
        bpy.ops.object.transform_apply(scale=True)
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, hy + 0.114, hz + 0.022))
        visor = bpy.context.active_object
        visor.scale = (0.145, 0.092, 0.012)
        visor.rotation_euler = (math.radians(12), 0, 0)
        bpy.ops.object.transform_apply(scale=True, rotation=True)
        bpy.ops.object.select_all(action='DESELECT')
        crown.select_set(True); visor.select_set(True)
        bpy.context.view_layer.objects.active = crown
        bpy.ops.object.join()
        res = bpy.context.view_layer.objects.active
        res.name = name
        return res
    add_weighted_gear(rig, "KR_FieldCap", build_cap, "head", mat_cap)

    # 2. Iconic Checkered Krama Scarf wrapped around neck & draped down chest
    nk = rig.data.bones["neck_01"]
    def build_krama(name):
        bpy.ops.mesh.primitive_torus_add(major_radius=0.088, minor_radius=0.036, major_segments=18, minor_segments=10, location=(0.0, nk.head_local.y + 0.01, nk.head_local.z + 0.01))
        ring = bpy.context.active_object
        ring.scale = (1.12, 1.05, 0.85)
        bpy.ops.object.transform_apply(scale=True)
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.025, 0.115, nk.head_local.z - 0.095))
        tail = bpy.context.active_object
        tail.scale = (0.11, 0.028, 0.19)
        tail.rotation_euler = (math.radians(-10), 0, math.radians(8))
        bpy.ops.object.transform_apply(scale=True, rotation=True)
        bpy.ops.object.select_all(action='DESELECT')
        ring.select_set(True); tail.select_set(True)
        bpy.context.view_layer.objects.active = ring
        bpy.ops.object.join()
        res = bpy.context.view_layer.objects.active
        res.name = name
        return res
    add_weighted_gear(rig, "KR_KramaScarf", build_krama, "spine_03", mat_krama)

    # 3. Ammo Pouches & Belt
    s1 = rig.data.bones["spine_01"]
    bz = s1.head_local.z
    def build_kr_belt(name):
        parts = []
        bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.162, depth=0.048, location=(0.0, 0.005, bz))
        b = bpy.context.active_object
        b.scale = (1.05, 0.80, 1.0)
        bpy.ops.object.transform_apply(scale=True)
        parts.append(b)
        for dx in (-0.095, 0.095):
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=(dx, 0.125, bz + 0.02))
            p = bpy.context.active_object
            p.scale = (0.075, 0.045, 0.125)
            bpy.ops.object.transform_apply(scale=True)
            parts.append(p)
        bpy.ops.object.select_all(action='DESELECT')
        for p in parts: p.select_set(True)
        bpy.context.view_layer.objects.active = parts[0]
        bpy.ops.object.join()
        res = bpy.context.view_layer.objects.active
        res.name = name
        return res
    add_weighted_gear(rig, "KR_BeltPouches", build_kr_belt, "spine_01", mat_pouch)


# --- World-Space Bone Rotation Helper (100% Immune to Bone Roll Quirks!) ---

def reset_pose(rig):
    for pb in rig.pose.bones:
        pb.rotation_mode = 'QUATERNION'
        pb.location = (0.0, 0.0, 0.0)
        pb.rotation_quaternion = (1.0, 0.0, 0.0, 0.0)
        pb.scale = (1.0, 1.0, 1.0)


def rotate_bone_armature_axis(rig, bone_name, euler_xyz_deg):
    """Apply an intuitive Armature-space XYZ rotation (X=pitch fwd/back, Y=roll, Z=yaw) cleanly
    converted into the bone's local rest basis so joints ALWAYS bend in the exact anatomical direction!
    Note: After 180-deg Z apply, character faces +Y (forward), +X = RIGHT, +Z = UP.
      - Positive X rotation around +X tilts +Z toward -Y (backward lean / leg forward raise? Wait:
        Right-hand rule around +X: thumb right -> fingers curl +Y -> +Z -> -Y -> -Z!
        So +X rotation tilts +Z (up) -> -Y (back), and tilts -Z (down leg) -> +Y (FORWARD)!
        And -X rotation tilts +Z (torso) -> +Y (LEAN FORWARD), and tilts -Z (calf) -> -Y (KNEE BEND BACKWARD)!)
    """
    pb = rig.pose.bones.get(bone_name)
    if not pb:
        return
    pb.rotation_mode = 'QUATERNION'
    rx, ry, rz = (math.radians(a) for a in euler_xyz_deg)
    R_arm = mathutils.Euler((rx, ry, rz), 'XYZ').to_matrix()
    B_rest = pb.bone.matrix_local.to_3x3()
    # Local delta matrix such that B_rest @ R_local == R_arm @ B_rest
    R_local = B_rest.inverted() @ R_arm @ B_rest
    pb.rotation_quaternion = (pb.rotation_quaternion.to_matrix() @ R_local).to_quaternion()


def set_pelvis_offset(rig, offset_arm):
    """Translate pelvis in Armature space (X=right, Y=forward, Z=up)."""
    pb = rig.pose.bones.get("pelvis")
    if not pb:
        return
    B_rest = pb.bone.matrix_local.to_3x3()
    pb.location = B_rest.inverted() @ mathutils.Vector(offset_arm)


def apply_rifle_hold_arms(rig, raise_deg=0.0, tuck=0.0, reload_phase=0.0):
    """Pose both arms + curled fingers realistically holding a combat rifle pointing +Y (Godot -Z)."""
    # Right arm: bring from A-pose down-right forward to grip/shoulder pocket
    # Upper arm rests at (+X, -Z); rotate around Z (+62 deg) to swing forward +Y, and X to raise/lower
    rotate_bone_armature_axis(rig, "clavicle_r", (0.0, 0.0, 6.0))
    rotate_bone_armature_axis(rig, "upperarm_r", (-14.0 + raise_deg * 0.65 - tuck * 12.0, -28.0, 56.0))
    rotate_bone_armature_axis(rig, "lowerarm_r", (44.0 + raise_deg * 0.25, 0.0, 32.0))
    rotate_bone_armature_axis(rig, "hand_r", (8.0, -10.0, -12.0))

    # Left arm: swing across chest to cradle rifle handguard (or drop to chest rig during reload!)
    if reload_phase > 0.01:
        dip = math.sin(reload_phase * math.pi)
        rotate_bone_armature_axis(rig, "clavicle_l", (0.0, 0.0, -6.0))
        rotate_bone_armature_axis(rig, "upperarm_l", (-8.0 - dip * 22.0, 26.0, -52.0 + dip * 18.0))
        rotate_bone_armature_axis(rig, "lowerarm_l", (38.0 - dip * 28.0, 0.0, -48.0 - dip * 12.0))
    else:
        rotate_bone_armature_axis(rig, "clavicle_l", (0.0, 0.0, -10.0))
        rotate_bone_armature_axis(rig, "upperarm_l", (-12.0 + raise_deg * 0.65 - tuck * 10.0, 24.0, -66.0))
        rotate_bone_armature_axis(rig, "lowerarm_l", (36.0 + raise_deg * 0.25, 0.0, -44.0))
        rotate_bone_armature_axis(rig, "hand_l", (10.0, 12.0, 14.0))

    # Curl fingers naturally into grip
    for side in ("l", "r"):
        sgn = -1.0 if side == "l" else 1.0
        for f in ("index", "middle", "ring", "pinky"):
            for seg, ang in (("01", 32.0), ("02", 42.0), ("03", 28.0)):
                pb = rig.pose.bones.get(f"{f}_{seg}_{side}")
                if pb:
                    pb.rotation_mode = 'QUATERNION'
                    pb.rotation_quaternion = mathutils.Euler((math.radians(ang), 0.0, 0.0), 'XYZ').to_quaternion()
        tb = rig.pose.bones.get(f"thumb_01_{side}")
        if tb:
            tb.rotation_mode = 'QUATERNION'
            tb.rotation_quaternion = mathutils.Euler((math.radians(18.0), 0.0, math.radians(sgn * 20.0)), 'XYZ').to_quaternion()


def keyframe_all_bones(rig, action, frame):
    for pb in rig.pose.bones:
        pb.keyframe_insert(data_path="rotation_quaternion", frame=frame)
        if pb.name == "pelvis":
            pb.keyframe_insert(data_path="location", frame=frame)


def build_action(rig, name, frames_fn, frame_list):
    act = bpy.data.actions.new(name=name)
    if not rig.animation_data:
        rig.animation_data_create()
    rig.animation_data.action = act
    for fr in frame_list:
        reset_pose(rig)
        frames_fn(fr)
        keyframe_all_bones(rig, act, fr)
    # Push onto NLA track so glTF 2.0 exports ALL actions cleanly into Godot AnimationPlayer!
    track = rig.animation_data.nla_tracks.new()
    track.name = name
    strip = track.strips.new(name=name, start=1, action=act)
    strip.name = name
    rig.animation_data.action = None
    return act


def bake_14_soldier_animations(rig):
    # 1. idle_ready (breathing subtle weight shift, low-ready rifle)
    def anim_idle(f):
        t = (f - 1) / 30.0
        br = math.sin(t * math.tau)
        set_pelvis_offset(rig, (0.0, 0.0, br * 0.008))
        rotate_bone_armature_axis(rig, "spine_01", (-4.0 + br * 1.2, 0.0, -8.0))
        rotate_bone_armature_axis(rig, "spine_02", (-3.0 + br * 1.0, 0.0, -6.0))
        rotate_bone_armature_axis(rig, "head", (4.0, 0.0, 12.0 + math.sin(t * math.tau) * 3.0))
        rotate_bone_armature_axis(rig, "thigh_l", (8.0, 0.0, 4.0))
        rotate_bone_armature_axis(rig, "calf_l", (-12.0, 0.0, 0.0))
        rotate_bone_armature_axis(rig, "thigh_r", (-6.0, 0.0, -4.0))
        rotate_bone_armature_axis(rig, "calf_r", (-10.0, 0.0, 0.0))
        apply_rifle_hold_arms(rig, raise_deg=-8.0 + br * 1.5)
    build_action(rig, "idle_ready", anim_idle, [1, 16, 31])

    # 2. walk_tactical (realistic combat rifle walk cycle)
    def anim_walk(f):
        t = (f - 1) / 24.0
        s = math.sin(t * math.tau)
        c = math.cos(t * math.tau)
        bob = abs(s) * 0.032 - 0.03
        set_pelvis_offset(rig, (s * 0.015, 0.0, bob))
        rotate_bone_armature_axis(rig, "pelvis", (-5.0, s * 2.5, s * 6.0))
        rotate_bone_armature_axis(rig, "spine_02", (-6.0, -s * 2.0, -s * 8.0))
        rotate_bone_armature_axis(rig, "head", (8.0, 0.0, s * 2.0))
        # Legs: +X lifts thigh forward, -X bends knee backward
        rotate_bone_armature_axis(rig, "thigh_l", (s * 28.0 + 4.0, 0.0, 0.0))
        rotate_bone_armature_axis(rig, "calf_l", (-max(0.0, -c) * 42.0 - 8.0, 0.0, 0.0))
        rotate_bone_armature_axis(rig, "foot_l", (max(0.0, s) * 14.0, 0.0, 0.0))
        rotate_bone_armature_axis(rig, "thigh_r", (-s * 28.0 + 4.0, 0.0, 0.0))
        rotate_bone_armature_axis(rig, "calf_r", (-max(0.0, c) * 42.0 - 8.0, 0.0, 0.0))
        rotate_bone_armature_axis(rig, "foot_r", (max(0.0, -s) * 14.0, 0.0, 0.0))
        apply_rifle_hold_arms(rig, raise_deg=-6.0 + abs(s) * 3.0)
    build_action(rig, "walk_tactical", anim_walk, [1, 7, 13, 19, 25])

    # 3. run_combat (forward-leaning sprint with weapon cradled across chest)
    def anim_run(f):
        t = (f - 1) / 16.0
        s = math.sin(t * math.tau)
        c = math.cos(t * math.tau)
        set_pelvis_offset(rig, (s * 0.025, 0.0, abs(s) * 0.05 - 0.06))
        rotate_bone_armature_axis(rig, "pelvis", (-12.0, s * 4.0, s * 10.0))
        rotate_bone_armature_axis(rig, "spine_02", (-14.0, -s * 3.0, -s * 12.0))
        rotate_bone_armature_axis(rig, "head", (18.0, 0.0, 0.0))
        rotate_bone_armature_axis(rig, "thigh_l", (s * 46.0 + 10.0, 0.0, 0.0))
        rotate_bone_armature_axis(rig, "calf_l", (-max(0.0, -c) * 72.0 - 14.0, 0.0, 0.0))
        rotate_bone_armature_axis(rig, "thigh_r", (-s * 46.0 + 10.0, 0.0, 0.0))
        rotate_bone_armature_axis(rig, "calf_r", (-max(0.0, c) * 72.0 - 14.0, 0.0, 0.0))
        apply_rifle_hold_arms(rig, raise_deg=-22.0, tuck=0.65)
    build_action(rig, "run_combat", anim_run, [1, 5, 9, 13, 17])

    # 4. crouch_idle (deep tactical cover crouch)
    def anim_crouch_idle(f):
        t = (f - 1) / 24.0
        br = math.sin(t * math.tau)
        set_pelvis_offset(rig, (0.0, -0.05, -0.34 + br * 0.006))
        rotate_bone_armature_axis(rig, "pelvis", (-14.0, 0.0, -10.0))
        rotate_bone_armature_axis(rig, "spine_02", (-12.0 + br, 0.0, -4.0))
        rotate_bone_armature_axis(rig, "head", (22.0, 0.0, 12.0))
        rotate_bone_armature_axis(rig, "thigh_l", (62.0, 0.0, 10.0))
        rotate_bone_armature_axis(rig, "calf_l", (-76.0, 0.0, 0.0))
        rotate_bone_armature_axis(rig, "foot_l", (22.0, 0.0, 0.0))
        rotate_bone_armature_axis(rig, "thigh_r", (32.0, 0.0, -8.0))
        rotate_bone_armature_axis(rig, "calf_r", (-84.0, 0.0, 0.0))
        rotate_bone_armature_axis(rig, "foot_r", (40.0, 0.0, 0.0))
        apply_rifle_hold_arms(rig, raise_deg=12.0 + br)
    build_action(rig, "crouch_idle", anim_crouch_idle, [1, 13, 25])

    # 5. crouch_walk (low stealthy crouch advance)
    def anim_crouch_walk(f):
        t = (f - 1) / 24.0
        s = math.sin(t * math.tau)
        c = math.cos(t * math.tau)
        set_pelvis_offset(rig, (s * 0.02, -0.03, -0.30 + abs(s) * 0.025))
        rotate_bone_armature_axis(rig, "pelvis", (-16.0, s * 3.0, s * 6.0))
        rotate_bone_armature_axis(rig, "spine_02", (-12.0, 0.0, -s * 6.0))
        rotate_bone_armature_axis(rig, "head", (24.0, 0.0, 0.0))
        rotate_bone_armature_axis(rig, "thigh_l", (52.0 + s * 22.0, 0.0, 6.0))
        rotate_bone_armature_axis(rig, "calf_l", (-68.0 - max(0.0, -c) * 24.0, 0.0, 0.0))
        rotate_bone_armature_axis(rig, "thigh_r", (52.0 - s * 22.0, 0.0, -6.0))
        rotate_bone_armature_axis(rig, "calf_r", (-68.0 - max(0.0, c) * 24.0, 0.0, 0.0))
        apply_rifle_hold_arms(rig, raise_deg=6.0)
    build_action(rig, "crouch_walk", anim_crouch_walk, [1, 7, 13, 19, 25])

    # 6. prone_idle (belly flat on ground, head raised, rifle aimed forward)
    def anim_prone_idle(f):
        t = (f - 1) / 24.0
        br = math.sin(t * math.tau)
        set_pelvis_offset(rig, (0.0, -0.15, -0.78))
        rotate_bone_armature_axis(rig, "pelvis", (-82.0, 0.0, 0.0))
        rotate_bone_armature_axis(rig, "spine_02", (18.0 + br * 1.5, 0.0, 0.0))
        rotate_bone_armature_axis(rig, "spine_03", (16.0, 0.0, 0.0))
        rotate_bone_armature_axis(rig, "neck_01", (26.0, 0.0, 0.0))
        rotate_bone_armature_axis(rig, "head", (22.0, 0.0, 0.0))
        rotate_bone_armature_axis(rig, "thigh_l", (-4.0, 0.0, 12.0))
        rotate_bone_armature_axis(rig, "calf_l", (-10.0, 0.0, 0.0))
        rotate_bone_armature_axis(rig, "thigh_r", (-4.0, 0.0, -12.0))
        rotate_bone_armature_axis(rig, "calf_r", (-10.0, 0.0, 0.0))
        apply_rifle_hold_arms(rig, raise_deg=42.0)
    build_action(rig, "prone_idle", anim_prone_idle, [1, 13, 25])

    # 7. prone_crawl (leopard crawl)
    def anim_prone_crawl(f):
        t = (f - 1) / 24.0
        s = math.sin(t * math.tau)
        set_pelvis_offset(rig, (s * 0.03, -0.15, -0.77))
        rotate_bone_armature_axis(rig, "pelvis", (-82.0, s * 6.0, s * 8.0))
        rotate_bone_armature_axis(rig, "spine_02", (16.0, -s * 5.0, -s * 8.0))
        rotate_bone_armature_axis(rig, "neck_01", (24.0, 0.0, 0.0))
        rotate_bone_armature_axis(rig, "head", (20.0, 0.0, 0.0))
        rotate_bone_armature_axis(rig, "thigh_l", (max(0.0, s) * 28.0, 0.0, 18.0))
        rotate_bone_armature_axis(rig, "calf_l", (-max(0.0, s) * 38.0 - 8.0, 0.0, 0.0))
        rotate_bone_armature_axis(rig, "thigh_r", (max(0.0, -s) * 28.0, 0.0, -18.0))
        rotate_bone_armature_axis(rig, "calf_r", (-max(0.0, -s) * 38.0 - 8.0, 0.0, 0.0))
        apply_rifle_hold_arms(rig, raise_deg=38.0 + s * 8.0)
    build_action(rig, "prone_crawl", anim_prone_crawl, [1, 7, 13, 19, 25])

    # 8. aim_fire (shouldered rifle aiming + crisp recoil snap)
    def anim_aim_fire(f):
        kick = 1.0 if f == 4 else (0.35 if f == 7 else 0.0)
        set_pelvis_offset(rig, (0.0, -0.02 - kick * 0.015, -0.04))
        rotate_bone_armature_axis(rig, "pelvis", (-6.0, 0.0, -14.0))
        rotate_bone_armature_axis(rig, "spine_02", (-6.0 + kick * 5.0, 0.0, -8.0))
        rotate_bone_armature_axis(rig, "head", (10.0, -6.0, 20.0))
        rotate_bone_armature_axis(rig, "thigh_l", (14.0, 0.0, 6.0))
        rotate_bone_armature_axis(rig, "calf_l", (-16.0, 0.0, 0.0))
        rotate_bone_armature_axis(rig, "thigh_r", (-8.0, 0.0, -6.0))
        rotate_bone_armature_axis(rig, "calf_r", (-12.0, 0.0, 0.0))
        apply_rifle_hold_arms(rig, raise_deg=14.0 + kick * 8.0)
    build_action(rig, "aim_fire", anim_aim_fire, [1, 4, 7, 11])

    # 9. reload (left hand strips & inserts magazine)
    def anim_reload(f):
        p = (f - 1) / 36.0
        set_pelvis_offset(rig, (0.0, 0.0, -0.06))
        rotate_bone_armature_axis(rig, "spine_02", (-8.0, 0.0, -6.0))
        rotate_bone_armature_axis(rig, "head", (-10.0 * math.sin(p * math.pi), 0.0, 6.0))
        rotate_bone_armature_axis(rig, "thigh_l", (12.0, 0.0, 5.0))
        rotate_bone_armature_axis(rig, "calf_l", (-14.0, 0.0, 0.0))
        rotate_bone_armature_axis(rig, "thigh_r", (-6.0, 0.0, -5.0))
        rotate_bone_armature_axis(rig, "calf_r", (-12.0, 0.0, 0.0))
        apply_rifle_hold_arms(rig, raise_deg=-4.0, reload_phase=p)
    build_action(rig, "reload", anim_reload, [1, 10, 19, 28, 37])

    # 10. suppressed_duck (deep flinching cover duck under heavy fire)
    def anim_suppressed(f):
        t = (f - 1) / 20.0
        jit = math.sin(t * math.tau * 2.0) * 2.2
        set_pelvis_offset(rig, (0.0, -0.06, -0.44))
        rotate_bone_armature_axis(rig, "pelvis", (-24.0, jit * 0.5, -8.0))
        rotate_bone_armature_axis(rig, "spine_02", (-24.0, jit, 0.0))
        rotate_bone_armature_axis(rig, "head", (-18.0, jit, 4.0))
        rotate_bone_armature_axis(rig, "thigh_l", (76.0, 0.0, 12.0))
        rotate_bone_armature_axis(rig, "calf_l", (-96.0, 0.0, 0.0))
        rotate_bone_armature_axis(rig, "thigh_r", (64.0, 0.0, -12.0))
        rotate_bone_armature_axis(rig, "calf_r", (-92.0, 0.0, 0.0))
        apply_rifle_hold_arms(rig, raise_deg=-18.0, tuck=0.9)
    build_action(rig, "suppressed_duck", anim_suppressed, [1, 6, 11, 16, 21])

    # 11. hit_flinch (sharp upper-body impact stagger)
    def anim_flinch(f):
        s = math.sin(((f - 1) / 10.0) * math.pi)
        set_pelvis_offset(rig, (0.0, -s * 0.06, -s * 0.04))
        rotate_bone_armature_axis(rig, "spine_02", (s * 24.0, s * 10.0, s * 12.0))
        rotate_bone_armature_axis(rig, "head", (s * 22.0, -s * 12.0, 0.0))
        apply_rifle_hold_arms(rig, raise_deg=s * 18.0)
    build_action(rig, "hit_flinch", anim_flinch, [1, 4, 8, 11])

    # 12. downed_idle (seated wounded clutching torso waiting for drag-revive)
    def anim_downed(f):
        t = (f - 1) / 24.0
        br = math.sin(t * math.tau)
        set_pelvis_offset(rig, (0.0, -0.10, -0.74))
        rotate_bone_armature_axis(rig, "pelvis", (44.0, 0.0, 0.0))
        rotate_bone_armature_axis(rig, "spine_02", (-18.0 + br * 2.5, 0.0, 0.0))
        rotate_bone_armature_axis(rig, "head", (-16.0, 0.0, br * 6.0))
        rotate_bone_armature_axis(rig, "thigh_l", (58.0, 0.0, 14.0))
        rotate_bone_armature_axis(rig, "calf_l", (-28.0, 0.0, 0.0))
        rotate_bone_armature_axis(rig, "thigh_r", (50.0, 0.0, -16.0))
        rotate_bone_armature_axis(rig, "calf_r", (-35.0, 0.0, 0.0))
        apply_rifle_hold_arms(rig, raise_deg=-32.0, tuck=0.8)
    build_action(rig, "downed_idle", anim_downed, [1, 13, 25])

    # 13. death_front (collapses forward face-down on ground)
    def anim_death_front(f):
        p = min(1.0, (f - 1) / 18.0)
        e = 1.0 - (1.0 - p) ** 2.5
        set_pelvis_offset(rig, (0.0, e * 0.45, -e * 0.78))
        rotate_bone_armature_axis(rig, "pelvis", (-e * 86.0, e * 8.0, e * 10.0))
        rotate_bone_armature_axis(rig, "spine_02", (-e * 6.0, 0.0, e * 8.0))
        rotate_bone_armature_axis(rig, "head", (e * 12.0, e * 24.0, e * 32.0))
        rotate_bone_armature_axis(rig, "thigh_l", (e * 10.0, 0.0, e * 14.0))
        rotate_bone_armature_axis(rig, "calf_l", (-e * 16.0, 0.0, 0.0))
        rotate_bone_armature_axis(rig, "thigh_r", (-e * 6.0, 0.0, -e * 12.0))
        rotate_bone_armature_axis(rig, "upperarm_l", (e * 28.0, e * 35.0, -e * 22.0))
        rotate_bone_armature_axis(rig, "upperarm_r", (-e * 18.0, -e * 42.0, e * 30.0))
    build_action(rig, "death_front", anim_death_front, [1, 6, 12, 19])

    # 14. death_back (collapses backward onto back)
    def anim_death_back(f):
        p = min(1.0, (f - 1) / 18.0)
        e = 1.0 - (1.0 - p) ** 2.5
        set_pelvis_offset(rig, (0.0, -e * 0.48, -e * 0.78))
        rotate_bone_armature_axis(rig, "pelvis", (e * 86.0, -e * 10.0, -e * 8.0))
        rotate_bone_armature_axis(rig, "spine_02", (e * 8.0, 0.0, -e * 6.0))
        rotate_bone_armature_axis(rig, "head", (e * 16.0, -e * 18.0, -e * 22.0))
        rotate_bone_armature_axis(rig, "thigh_l", (e * 12.0, 0.0, e * 18.0))
        rotate_bone_armature_axis(rig, "calf_l", (-e * 18.0, 0.0, 0.0))
        rotate_bone_armature_axis(rig, "thigh_r", (e * 8.0, 0.0, -e * 16.0))
        rotate_bone_armature_axis(rig, "upperarm_l", (e * 12.0, e * 48.0, e * 14.0))
        rotate_bone_armature_axis(rig, "upperarm_r", (e * 18.0, -e * 44.0, -e * 18.0))
    build_action(rig, "death_back", anim_death_back, [1, 6, 12, 19])

    reset_pose(rig)


def build_and_export_soldier(faction, out_filename):
    clean_scene()
    rig, human = create_mpfb_sea_male(target_height=1.70, decimate_ratio=0.22)
    rig.name = "VN_Soldier_Rig" if faction == "vn" else "KR_Enemy_Rig"
    human.name = "SoldierBodyMesh"
    assign_soldier_materials(human, faction)
    if faction == "vn":
        attach_vn_equipment(rig)
    else:
        attach_kr_equipment(rig)

    bake_14_soldier_animations(rig)

    # Set idle_ready as active preview frame 1 pose so static thumbnails look combat-ready!
    if rig.animation_data and rig.animation_data.nla_tracks:
        for tr in rig.animation_data.nla_tracks:
            tr.mute = (tr.name != "idle_ready")
    bpy.context.scene.frame_set(1)
    # Unmute all tracks before glTF NLA export so all 14 clips export into AnimationPlayer!
    if rig.animation_data and rig.animation_data.nla_tracks:
        for tr in rig.animation_data.nla_tracks:
            tr.mute = False

    out_path = os.path.join(CHAR_OUT_DIR, out_filename)
    os.makedirs(CHAR_OUT_DIR, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format='GLB',
        use_selection=False,
        export_yup=True,
        export_animations=True,
        export_animation_mode='NLA_TRACKS',
        export_bake_animation=True,
        export_frame_step=2,
        export_image_format='JPEG',
        export_jpeg_quality=82,
    )
    n_polys = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == 'MESH')
    n_anims = len(rig.animation_data.nla_tracks) if rig.animation_data else 0
    print(f"[SOLD_OK] {out_filename}: bytes={os.path.getsize(out_path)} polys={n_polys} bones={len(rig.data.bones)} anims={n_anims}")


def build_and_export_fp_arms():
    clean_scene()
    rig, human = create_mpfb_sea_male(target_height=1.72, decimate_ratio=0.55)
    rig.name = "FP_Arms_Rig"
    human.name = "FP_HandsMesh"

    # Keep ONLY anatomical forearms + hands + all 10 fingers (check object-level vertex groups reliably!)
    keep_bones = {
        "upperarm_l", "lowerarm_l", "hand_l",
        "upperarm_r", "lowerarm_r", "hand_r",
    }
    for side in ("l", "r"):
        for f in ("thumb", "index", "middle", "ring", "pinky"):
            for seg in ("01", "02", "03"):
                keep_bones.add(f"{f}_{seg}_{side}")

    vg_map = {vg.index: vg.name for vg in human.vertex_groups}
    keep_vert_indices = set()
    for vi, v in enumerate(human.data.vertices):
        arm_weight = 0.0
        for g in v.groups:
            if vg_map.get(g.group, "") in keep_bones:
                arm_weight += g.weight
        if arm_weight >= 0.35:
            keep_vert_indices.add(vi)

    bpy.ops.object.select_all(action='DESELECT')
    human.select_set(True)
    bpy.context.view_layer.objects.active = human
    bpy.ops.object.mode_set(mode='EDIT')
    bm = bmesh.from_edit_mesh(human.data)
    bm.verts.ensure_lookup_table()
    to_del = [v for v in bm.verts if v.index not in keep_vert_indices]
    bmesh.ops.delete(bm, geom=to_del, context='VERTS')
    bmesh.update_edit_mesh(human.data)
    bpy.ops.object.mode_set(mode='OBJECT')
    human.data.validate(verbose=False)

    # Assign realistic warm tanned SEA skin + deep olive To-chau sleeve cloth directly onto arm/forearm zones
    mat_skin = make_pbr_material("FP_Skin_SEA", (0.32, 0.17, 0.10), 0.0, 0.56)
    mat_sleeve = make_pbr_material("FP_ToChau_Sleeve", (0.075, 0.115, 0.048), 0.0, 0.87, None, "cloth_fabric_normal.png", "cloth_fabric_rough.png", 6.5, 0.72)
    human.data.materials.clear()
    human.data.materials.append(mat_skin)
    human.data.materials.append(mat_sleeve)

    # Expand sleeve vertices slightly (+0.008m outward along normal) on upperarm & upper-half lowerarm for realistic rolled cuff!
    hand_set = {"hand_l", "hand_r"}
    for side in ("l", "r"):
        for f in ("thumb", "index", "middle", "ring", "pinky"):
            for seg in ("01", "02", "03"):
                hand_set.add(f"{f}_{seg}_{side}")

    # Find wrist distances so sleeve covers down to 6cm before wrist
    wl = rig.data.bones["hand_l"].head_local
    wr = rig.data.bones["hand_r"].head_local
    v_is_sleeve = [False] * len(human.data.vertices)
    for i, v in enumerate(human.data.vertices):
        best_n = ""
        best_w = 0.0
        for g in v.groups:
            if g.weight > best_w:
                best_w = g.weight
                best_n = vg_map.get(g.group, "")
        if best_n in ("upperarm_l", "upperarm_r"):
            v_is_sleeve[i] = True
        elif best_n == "lowerarm_l" and (v.co - wl).length > 0.055:
            v_is_sleeve[i] = True
        elif best_n == "lowerarm_r" and (v.co - wr).length > 0.055:
            v_is_sleeve[i] = True
        if v_is_sleeve[i]:
            v.co += v.normal * 0.0085
    human.data.update()

    for poly in human.data.polygons:
        sleeve_votes = sum(1 for vi in poly.vertices if v_is_sleeve[vi])
        poly.material_index = 1 if sleeve_votes >= 2 else 0
        poly.use_smooth = True

    # Add slim vintage military field wristwatch on left wrist (skinned to lowerarm_l)
    mat_watch = make_pbr_material("FP_WatchStrap", (0.09, 0.10, 0.09), 0.28, 0.50)
    la_l = rig.data.bones["lowerarm_l"]
    watch_pos = la_l.tail_local.lerp(la_l.head_local, 0.14)
    la_dir = (la_l.tail_local - la_l.head_local).normalized()
    watch_rot = la_dir.to_track_quat('Z', 'Y').to_euler()
    def build_watch(name):
        bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.030, depth=0.015, location=watch_pos, rotation=watch_rot)
        o = bpy.context.active_object
        o.name = name
        return o
    add_weighted_gear(rig, "FP_WristWatch", build_watch, "lowerarm_l", mat_watch)

    # Numerically solve exact left-arm shoulder/elbow angles so hand_l palm cradles AKM wooden handguard (-0.014, +0.235, -0.026)!
    l_base_angles = [46.0, 12.0, -34.0, 22.0, -14.0, -18.0]  # [ux, uy, uz, lx, ly, lz]

    def apply_fp_arms_raw(angles, r_lift=0.0, l_lift=0.0, l_shift_z=0.0, l_shift_x=0.0, l_open=False, r_recoil=0.0):
        # Right arm gripping pistol grip cleanly
        rotate_bone_armature_axis(rig, "clavicle_r", (0.0, 0.0, 10.0))
        rotate_bone_armature_axis(rig, "upperarm_r", (16.0 + r_lift, -18.0, 56.0))
        rotate_bone_armature_axis(rig, "lowerarm_r", (44.0 + r_recoil * 8.0, 0.0, 26.0))
        rotate_bone_armature_axis(rig, "hand_r", (4.0 + r_recoil * 6.0, -14.0, -12.0))

        # Left arm cradling wooden handguard
        ux, uy, uz, lx, ly, lz = angles
        rotate_bone_armature_axis(rig, "clavicle_l", (0.0, 0.0, -10.0 + l_shift_x * 0.25))
        rotate_bone_armature_axis(rig, "upperarm_l", (ux + l_lift, uy, uz + l_shift_x * 0.5))
        rotate_bone_armature_axis(rig, "lowerarm_l", (lx + l_shift_z, ly, lz - l_shift_x * 0.35))
        rotate_bone_armature_axis(rig, "hand_l", (8.0, 38.0, 6.0))

        # Anatomically curled 10 fingers!
        for side in ("l", "r"):
            curl_scale = 0.25 if (side == "l" and l_open) else 1.0
            for f in ("index", "middle", "ring", "pinky"):
                f_mult = 0.55 if (side == "r" and f == "index") else 1.0
                for seg, ang in (("01", 36.0), ("02", 46.0), ("03", 30.0)):
                    pb = rig.pose.bones.get(f"{f}_{seg}_{side}")
                    if pb:
                        pb.rotation_mode = 'QUATERNION'
                        pb.rotation_quaternion = mathutils.Euler((math.radians(ang * curl_scale * f_mult), 0.0, 0.0), 'XYZ').to_quaternion()
            tb = rig.pose.bones.get(f"thumb_01_{side}")
            if tb:
                tb.rotation_mode = 'QUATERNION'
                tb.rotation_quaternion = mathutils.Euler((math.radians(22.0 * curl_scale), 0.0, math.radians((-20.0 if side == "l" else 20.0) * curl_scale)), 'XYZ').to_quaternion()

    # Step 1: Anchor right hand to AKM pistol grip (0.008, -0.044, -0.082)
    reset_pose(rig)
    apply_fp_arms_raw(l_base_angles)
    bpy.context.view_layer.update()
    hr_pose = rig.matrix_world @ rig.pose.bones["hand_r"].tail
    target_grip_blender = mathutils.Vector((0.008, -0.044, -0.082))
    shift_vec = target_grip_blender - hr_pose
    reset_pose(rig)
    bpy.context.view_layer.update()

    # SAFELY shift rig + all children together in rest space (unparent -> apply each -> reparent!)
    children = list(rig.children)
    for c in children:
        c.parent = None
        c.matrix_parent_inverse = mathutils.Matrix.Identity(4)
    for obj in [rig] + children:
        obj.location += shift_vec
        bpy.ops.object.select_all(action='DESELECT')
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
    for c in children:
        c.parent = rig
        c.matrix_parent_inverse = mathutils.Matrix.Identity(4)
        c.location = (0.0, 0.0, 0.0)

    # Step 2: Fast coordinate-descent solver so left hand palm sits DEAD-ON AKM wooden handguard (-0.012, +0.230, -0.032)!
    target_hg = mathutils.Vector((-0.012, 0.230, -0.032))
    def eval_l_err(ang):
        reset_pose(rig)
        apply_fp_arms_raw(ang)
        bpy.context.view_layer.update()
        hl = rig.matrix_world @ rig.pose.bones["hand_l"].tail
        # Small regularizer keeps elbow tucked down naturally
        el = rig.matrix_world @ rig.pose.bones["lowerarm_l"].head
        return (hl - target_hg).length + max(0.0, el.z + 0.14) * 0.6

    best_ang = list(l_base_angles)
    best_err = eval_l_err(best_ang)
    for step in (12.0, 5.0, 2.0, 0.8):
        for _ in range(3):
            for idx in (0, 2, 3, 5, 1, 4):
                for sgn in (-1.0, 1.0):
                    cand = list(best_ang)
                    cand[idx] += sgn * step
                    # Keep anatomical joint limits
                    cand[0] = max(-10.0, min(80.0, cand[0]))
                    cand[2] = max(-75.0, min(10.0, cand[2]))
                    cand[3] = max(-15.0, min(85.0, cand[3]))
                    cand[5] = max(-65.0, min(10.0, cand[5]))
                    e = eval_l_err(cand)
                    if e < best_err:
                        best_err = e
                        best_ang = cand
    print(f"[FP_IK_SOLVED] err={best_err:.4f}m angles={[round(a,1) for a in best_ang]}")
    l_base_angles = best_ang

    def pose_fp_base(r_lift=0.0, l_lift=0.0, l_shift_z=0.0, l_shift_x=0.0, l_open=False, r_recoil=0.0):
        apply_fp_arms_raw(l_base_angles, r_lift, l_lift, l_shift_z, l_shift_x, l_open, r_recoil)

    build_action(rig, "idle_hold", lambda f: pose_fp_base(r_lift=math.sin((f - 1) / 30.0 * math.tau) * 1.2, l_lift=math.sin((f - 1) / 30.0 * math.tau) * 1.2), [1, 16, 31])
    build_action(rig, "fire_recoil", lambda f: pose_fp_base(r_recoil=1.0 if f == 3 else 0.0, r_lift=4.0 if f == 3 else 0.0, l_lift=3.0 if f == 3 else 0.0), [1, 3, 7])
    build_action(rig, "reload_rifle", lambda f: pose_fp_base(
        l_lift=-28.0 * math.sin(((f - 1) / 36.0) * math.pi),
        l_shift_z=-36.0 * math.sin(((f - 1) / 36.0) * math.pi),
        l_shift_x=22.0 * math.sin(((f - 1) / 36.0) * math.tau),
        l_open=(12 <= f <= 24),
    ), [1, 9, 18, 27, 37])
    build_action(rig, "grenade_throw", lambda f: pose_fp_base(
        l_lift=32.0 * math.sin(((f - 1) / 20.0) * math.pi),
        l_shift_z=28.0 * math.sin(((f - 1) / 20.0) * math.pi),
        l_shift_x=18.0 * math.sin(((f - 1) / 20.0) * math.pi),
        l_open=(f >= 13),
    ), [1, 6, 13, 21])
    build_action(rig, "bandage_wrap", lambda f: pose_fp_base(
        r_lift=-18.0 * math.sin(((f - 1) / 24.0) * math.pi),
        l_lift=14.0 * math.sin(((f - 1) / 24.0) * math.tau),
        l_shift_x=34.0 * math.sin(((f - 1) / 24.0) * math.pi),
        l_open=True,
    ), [1, 7, 13, 19, 25])
    build_action(rig, "sprint_low", lambda f: pose_fp_base(
        r_lift=-16.0 + math.sin((f - 1) / 16.0 * math.tau) * 5.0,
        l_lift=-14.0 - math.sin((f - 1) / 16.0 * math.tau) * 5.0,
    ), [1, 5, 9, 13, 17])

    # Apply idle_hold as default exported rest-preview pose
    if rig.animation_data and rig.animation_data.nla_tracks:
        for tr in rig.animation_data.nla_tracks:
            tr.mute = False

    out_path = os.path.join(WEAP_OUT_DIR, "fp_arms.glb")
    os.makedirs(WEAP_OUT_DIR, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format='GLB',
        use_selection=False,
        export_yup=True,
        export_animations=True,
        export_animation_mode='NLA_TRACKS',
        export_bake_animation=True,
        export_frame_step=2,
        export_image_format='JPEG',
        export_jpeg_quality=85,
    )
    n_polys = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == 'MESH')
    n_anims = len(rig.animation_data.nla_tracks) if rig.animation_data else 0
    print(f"[FP_ARMS_OK] fp_arms.glb: bytes={os.path.getsize(out_path)} polys={n_polys} bones={len(rig.data.bones)} anims={n_anims}")


def run_all():
    build_and_export_soldier("vn", "soldier_vn_body.glb")
    build_and_export_soldier("kr", "enemy_kr_body.glb")
    build_and_export_fp_arms()
    print("[PHASE0_SKELETAL_COMPLETE]")


if __name__ == "__main__":
    run_all()
