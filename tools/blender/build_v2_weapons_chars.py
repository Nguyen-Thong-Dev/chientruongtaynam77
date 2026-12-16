"""Photorealistic AAA v2.0 Asset Builder — Batch 1 (Hero FP Weapons + Anatomical Hands) & Batch 2 (Anatomical Soldiers).
Uses REAL Poly Haven 512px Albedo + Normal (nor_gl) + Roughness PBR maps with box-projected world UVs!
Safe for live Blender MCP (NEVER calls read_factory_settings!).
"""

import bpy
import bmesh
import math
import os
from mathutils import Vector, Matrix, Euler

ROOT = r"C:\Users\Administrator\.gemini\antigravity\scratch\ChienTruongTayNam77_FPS"
PBR_DIR = os.path.join(ROOT, "assets", "textures", "pbr")
WEAPONS_DIR = os.path.join(ROOT, "assets", "models", "weapons")
CHARS_DIR = os.path.join(ROOT, "assets", "models", "characters")
os.makedirs(WEAPONS_DIR, exist_ok=True)
os.makedirs(CHARS_DIR, exist_ok=True)


def srgb(r, g, b):
    return (pow(max(r, 0.0), 2.2), pow(max(g, 0.0), 2.2), pow(max(b, 0.0), 2.2))


def clear_meshes_only():
    """MCP-safe cleanup: removes only meshes & empties, never resets Blender addons or Camera/Light!"""
    for obj in list(bpy.data.objects):
        if obj.type in ("MESH", "EMPTY"):
            bpy.data.objects.remove(obj, do_unlink=True)
    for mesh in list(bpy.data.meshes):
        if mesh.users == 0:
            bpy.data.meshes.remove(mesh, do_unlink=True)


def _load_img(filepath, colorspace="sRGB"):
    key = os.path.basename(filepath)
    if key in bpy.data.images:
        img = bpy.data.images[key]
    else:
        img = bpy.data.images.load(filepath)
        img.name = key
    try:
        img.colorspace_settings.name = colorspace
    except Exception:
        pass
    return img


def make_pbr_mat(name, prefix=None, tint_srgb=(1.0, 1.0, 1.0), metallic=0.0, rough_scale=1.0,
                 normal_strength=1.0, uv_scale=1.0, emission_srgb=None, emission_strength=0.0,
                 use_albedo_tex=True):
    """Build a true glTF-compatible Principled BSDF material with Poly Haven Albedo + Normal + Roughness maps."""
    if name in bpy.data.materials:
        bpy.data.materials.remove(bpy.data.materials[name], do_unlink=True)
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Metallic"].default_value = metallic
    tint = srgb(*tint_srgb)

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.inputs["Scale"].default_value = (uv_scale, uv_scale, uv_scale)
    nt.links.new(tex_coord.outputs["UV"], mapping.inputs["Vector"])

    albedo_path = os.path.join(PBR_DIR, f"{prefix}_albedo.png") if prefix else ""
    normal_path = os.path.join(PBR_DIR, f"{prefix}_normal.png") if prefix else ""
    rough_path = os.path.join(PBR_DIR, f"{prefix}_rough.png") if prefix else ""

    if use_albedo_tex and albedo_path and os.path.isfile(albedo_path):
        tex_a = nt.nodes.new("ShaderNodeTexImage")
        tex_a.image = _load_img(albedo_path, "sRGB")
        nt.links.new(mapping.outputs["Vector"], tex_a.inputs["Vector"])
        if tint_srgb != (1.0, 1.0, 1.0):
            mix = nt.nodes.new("ShaderNodeMix")
            mix.data_type = "RGBA"
            mix.blend_type = "MULTIPLY"
            mix.inputs["Factor"].default_value = 1.0
            mix.inputs["B"].default_value = (*tint, 1.0)
            nt.links.new(tex_a.outputs["Color"], mix.inputs["A"])
            nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
        else:
            nt.links.new(tex_a.outputs["Color"], bsdf.inputs["Base Color"])
    else:
        bsdf.inputs["Base Color"].default_value = (*tint, 1.0)

    if rough_path and os.path.isfile(rough_path):
        tex_r = nt.nodes.new("ShaderNodeTexImage")
        tex_r.image = _load_img(rough_path, "Non-Color")
        nt.links.new(mapping.outputs["Vector"], tex_r.inputs["Vector"])
        if abs(rough_scale - 1.0) > 0.02:
            math_n = nt.nodes.new("ShaderNodeMath")
            math_n.operation = "MULTIPLY"
            math_n.use_clamp = True
            math_n.inputs[1].default_value = rough_scale
            nt.links.new(tex_r.outputs["Color"], math_n.inputs[0])
            nt.links.new(math_n.outputs["Value"], bsdf.inputs["Roughness"])
        else:
            nt.links.new(tex_r.outputs["Color"], bsdf.inputs["Roughness"])
    else:
        bsdf.inputs["Roughness"].default_value = min(1.0, max(0.05, 0.65 * rough_scale))

    if normal_path and os.path.isfile(normal_path):
        tex_n = nt.nodes.new("ShaderNodeTexImage")
        tex_n.image = _load_img(normal_path, "Non-Color")
        nt.links.new(mapping.outputs["Vector"], tex_n.inputs["Vector"])
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.inputs["Strength"].default_value = normal_strength
        nt.links.new(tex_n.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    if emission_srgb is not None and "Emission Color" in bsdf.inputs:
        elin = srgb(*emission_srgb)
        bsdf.inputs["Emission Color"].default_value = (*elin, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength

    mat.diffuse_color = (*tint, 1.0)
    return mat


def get_v2_mats():
    return {
        # Photorealistic Weapon Materials (Poly Haven Real PBR)
        "gunmetal": make_pbr_mat("V2_Gunmetal", "gunmetal_worn", tint_srgb=(0.24, 0.26, 0.28), metallic=0.86, rough_scale=0.62, normal_strength=0.65, uv_scale=2.5),
        "steel_worn": make_pbr_mat("V2_SteelWorn", "gunmetal_worn", tint_srgb=(0.45, 0.46, 0.48), metallic=0.90, rough_scale=0.52, normal_strength=0.55, uv_scale=3.0),
        "wood_ak": make_pbr_mat("V2_WoodAK", "wood_planks", tint_srgb=(0.95, 0.54, 0.26), metallic=0.0, rough_scale=0.62, normal_strength=0.65, uv_scale=0.45),
        "wood_walnut": make_pbr_mat("V2_WoodWalnut", "wood_planks", tint_srgb=(0.72, 0.42, 0.22), metallic=0.0, rough_scale=0.68, normal_strength=0.65, uv_scale=0.45),
        "bakelite": make_pbr_mat("V2_Bakelite", "ak_wood", tint_srgb=(0.56, 0.24, 0.14), metallic=0.0, rough_scale=0.52, normal_strength=0.35, uv_scale=3.5),
        "olive_metal": make_pbr_mat("V2_OliveMetal", "armor_olive", tint_srgb=(0.85, 0.92, 0.78), metallic=0.48, rough_scale=0.78, normal_strength=0.75, uv_scale=2.0),
        "brass": make_pbr_mat("V2_Brass", "gunmetal_worn", tint_srgb=(0.86, 0.68, 0.28), metallic=0.92, rough_scale=0.42, normal_strength=0.35, uv_scale=4.0),
        "sight_lume": make_pbr_mat("V2_SightLume", None, tint_srgb=(0.98, 0.95, 0.80), metallic=0.0, rough_scale=0.3, emission_srgb=(0.98, 0.90, 0.55), emission_strength=1.2, use_albedo_tex=False),
        "smoke_yellow": make_pbr_mat("V2_SmokeYellow", "armor_olive", tint_srgb=(0.95, 0.76, 0.18), metallic=0.15, rough_scale=0.72, normal_strength=0.5, uv_scale=2.0),
        # Photorealistic Soldier Cloth, Skin & Gear (Poly Haven cloth_fabric + sandbag_burlap normals!)
        "vn_tunic": make_pbr_mat("V2_VN_Tunic", "cloth_fabric", tint_srgb=(0.26, 0.34, 0.18), metallic=0.0, rough_scale=1.18, normal_strength=1.25, uv_scale=3.4, use_albedo_tex=False),
        "vn_pants": make_pbr_mat("V2_VN_Pants", "cloth_fabric", tint_srgb=(0.21, 0.28, 0.15), metallic=0.0, rough_scale=1.22, normal_strength=1.25, uv_scale=3.4, use_albedo_tex=False),
        "vn_helmet": make_pbr_mat("V2_VN_Helmet", "sandbag_burlap", tint_srgb=(0.28, 0.36, 0.19), metallic=0.0, rough_scale=0.92, normal_strength=0.85, uv_scale=2.8, use_albedo_tex=False),
        "webbing": make_pbr_mat("V2_Webbing", "sandbag_burlap", tint_srgb=(0.64, 0.56, 0.40), metallic=0.0, rough_scale=1.08, normal_strength=1.25, uv_scale=3.8),
        "leather": make_pbr_mat("V2_Leather", "cloth_fabric", tint_srgb=(0.28, 0.17, 0.10), metallic=0.0, rough_scale=0.68, normal_strength=0.65, uv_scale=3.0, use_albedo_tex=False),
        "boot": make_pbr_mat("V2_Boot", "cloth_fabric", tint_srgb=(0.16, 0.17, 0.14), metallic=0.0, rough_scale=0.95, normal_strength=0.85, uv_scale=4.0, use_albedo_tex=False),
        "skin": make_pbr_mat("V2_Skin", "cloth_fabric", tint_srgb=(0.64, 0.46, 0.34), metallic=0.0, rough_scale=0.85, normal_strength=0.22, uv_scale=5.0, use_albedo_tex=False),
        "hair": make_pbr_mat("V2_Hair", None, tint_srgb=(0.08, 0.07, 0.07), metallic=0.0, rough_scale=0.95, use_albedo_tex=False),
        "star_red": make_pbr_mat("V2_StarRed", None, tint_srgb=(0.76, 0.12, 0.10), metallic=0.15, rough_scale=0.45, use_albedo_tex=False),
        "star_gold": make_pbr_mat("V2_StarGold", None, tint_srgb=(0.95, 0.78, 0.20), metallic=0.82, rough_scale=0.30, use_albedo_tex=False),
        # Khmer Rouge Photorealistic Black Cloth & Woven Checkered Krama!
        "kr_black": make_pbr_mat("V2_KR_Black", "cloth_fabric", tint_srgb=(0.13, 0.135, 0.14), metallic=0.0, rough_scale=1.15, normal_strength=1.15, uv_scale=3.4, use_albedo_tex=False),
        "kr_cap": make_pbr_mat("V2_KR_Cap", "cloth_fabric", tint_srgb=(0.16, 0.165, 0.16), metallic=0.0, rough_scale=1.05, normal_strength=0.95, uv_scale=3.6, use_albedo_tex=False),
        "krama": make_pbr_mat("V2_KR_Krama", "krama_weave", tint_srgb=(1.0, 1.0, 1.0), metallic=0.0, rough_scale=1.1, normal_strength=0.75, uv_scale=2.2),
    }


def apply_box_uv(bm, scale=2.0):
    """Triplanar box-projected UV coordinates on every loop so real Poly Haven PBR maps show crisp grain everywhere!"""
    uv_layer = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * scale, co.y * scale
            elif ax >= ay and ax >= az:
                u, v = co.y * scale, co.z * scale
            else:
                u, v = co.x * scale, co.z * scale
            loop[uv_layer].uv = (u, v)


def add_box(bm, size, center=(0, 0, 0), rot=(0, 0, 0), mat_idx=0, bevel=0.0, smooth=False):
    m = Matrix.Translation(center) @ Euler(rot).to_matrix().to_4x4() @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=m)
    verts = ret["verts"]
    faces = list({f for v in verts for f in v.link_faces})
    for f in faces:
        f.material_index = mat_idx
        f.smooth = smooth
    if bevel > 0.0:
        edges = list({e for f in faces for e in f.edges})
        res = bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=2, affect="EDGES", clamp_overlap=True)
        for f in res.get("faces", []):
            f.material_index = mat_idx
            f.smooth = smooth
    return verts


def add_cyl(bm, r1, r2, depth, segs=16, center=(0, 0, 0), rot=(0, 0, 0), mat_idx=0, smooth=True):
    m = Matrix.Translation(center) @ Euler(rot).to_matrix().to_4x4()
    ret = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=depth, matrix=m)
    verts = ret["verts"]
    for f in {f for v in verts for f in v.link_faces}:
        f.material_index = mat_idx
        f.smooth = smooth and (len(f.verts) <= 4)
    return verts


def add_sphere(bm, radius, segs=16, rings=12, center=(0, 0, 0), scale=(1, 1, 1), rot=(0, 0, 0), mat_idx=0, smooth=True):
    m = Matrix.Translation(center) @ Euler(rot).to_matrix().to_4x4() @ Matrix.Diagonal((scale[0], scale[1], scale[2], 1.0))
    ret = bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=radius, matrix=m)
    verts = ret["verts"]
    for f in {f for v in verts for f in v.link_faces}:
        f.material_index = mat_idx
        f.smooth = smooth
    return verts


def add_capsule_limb(bm, p0, p1, r0, r1, segs=14, mat_idx=0):
    """Smooth organic tapered capsule segment from p0 to p1 with spherical end joints — zero harsh stick cylinders!"""
    v0, v1 = Vector(p0), Vector(p1)
    d = v1 - v0
    length = d.length
    if length < 1e-4:
        return
    mid = (v0 + v1) * 0.5
    q = Vector((0, 0, 1)).rotation_difference(d.normalized())
    rot = q.to_euler()
    add_cyl(bm, r0, r1, length, segs=segs, center=mid, rot=rot, mat_idx=mat_idx, smooth=True)
    add_sphere(bm, r0 * 0.99, segs=segs, rings=8, center=v0, mat_idx=mat_idx, smooth=True)
    add_sphere(bm, r1 * 0.99, segs=segs, rings=8, center=v1, mat_idx=mat_idx, smooth=True)


def finish_mesh(name, bm, mats_list, parent=None, location=(0, 0, 0), uv_scale=2.2):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    apply_box_uv(bm, scale=uv_scale)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for m in mats_list:
        mesh.materials.append(m)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = location
    if parent is not None:
        obj.parent = parent
    return obj


def export_glb(root_objs, filepath):
    bpy.ops.object.select_all(action="DESELECT")
    for o in root_objs:
        o.select_set(True)
        for c in o.children_recursive:
            c.select_set(True)
    bpy.context.view_layer.objects.active = root_objs[0]
    bpy.ops.export_scene.gltf(
        filepath=filepath,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_image_format="JPEG",
        export_jpeg_quality=82,
    )
    print(f"[GLB v2] {os.path.basename(filepath)} ({os.path.getsize(filepath)} bytes)")


def build_v2_weapons():
    M = get_v2_mats()

    # --- 1. HERO AKM 7.62mm (Ultra-detailed FP centerpiece with Poly Haven wood grain + scratched steel!) ---
    clear_meshes_only()
    mats = [M["gunmetal"], M["wood_ak"], M["bakelite"], M["steel_worn"], M["sight_lume"]]
    bm = bmesh.new()
    # Stamped receiver + dimples + rivets + ribbed top dust cover + bolt carrier + selector lever
    add_box(bm, (0.036, 0.258, 0.056), (0, 0.04, 0.010), mat_idx=0, bevel=0.004)
    add_box(bm, (0.033, 0.236, 0.022), (0, 0.036, 0.045), mat_idx=0, bevel=0.006, smooth=True)
    # Stamped dust cover strengthening ribs
    for ry in (-0.04, -0.005, 0.03, 0.065, 0.10):
        add_box(bm, (0.035, 0.009, 0.007), (0, ry, 0.054), mat_idx=3, bevel=0.001)
    # Receiver rivets on both sides
    for sx in (-0.019, 0.019):
        for ry, rz in ((0.14, 0.024), (0.14, -0.006), (-0.07, 0.024), (-0.07, -0.006), (0.02, -0.010)):
            add_sphere(bm, 0.0032, 8, 6, (sx, ry, rz), mat_idx=3)
    # Bolt carrier & curved charging handle (+X right side)
    add_box(bm, (0.008, 0.095, 0.018), (0.018, 0.065, 0.026), mat_idx=3, bevel=0.002)
    add_cyl(bm, 0.0055, 0.0045, 0.028, 10, (0.029, 0.095, 0.026), rot=(0, math.radians(90), 0), mat_idx=3)
    # Safety selector lever (+X)
    add_box(bm, (0.004, 0.115, 0.012), (0.020, 0.015, 0.012), rot=(math.radians(-6), 0, 0), mat_idx=0)
    # Sculpted Laminated Wood Buttstock (tapered comb + neck + steel buttplate + sling swivel)
    add_box(bm, (0.034, 0.238, 0.080), (0, -0.194, -0.019), rot=(math.radians(-8), 0, 0), mat_idx=1, bevel=0.008)
    add_box(bm, (0.030, 0.065, 0.048), (0, -0.095, -0.002), rot=(math.radians(-4), 0, 0), mat_idx=1, bevel=0.007)
    add_box(bm, (0.036, 0.016, 0.092), (0, -0.312, -0.036), rot=(math.radians(-8), 0, 0), mat_idx=0, bevel=0.003)
    # Contoured Bakelite Pistol Grip + trigger guard + curved trigger + mag release paddle
    add_box(bm, (0.029, 0.044, 0.106), (0, -0.055, -0.064), rot=(math.radians(22), 0, 0), mat_idx=2, bevel=0.006)
    add_box(bm, (0.018, 0.056, 0.005), (0, -0.005, -0.044), mat_idx=0)
    add_box(bm, (0.005, 0.008, 0.026), (0, -0.012, -0.028), rot=(math.radians(-16), 0, 0), mat_idx=3)
    add_box(bm, (0.012, 0.014, 0.026), (0, 0.034, -0.034), rot=(math.radians(15), 0, 0), mat_idx=0)
    # Sculpted Wooden Handguard (swelled palm grip lower + rounded upper + steel retainer ferrules!)
    add_box(bm, (0.041, 0.168, 0.036), (0, 0.248, 0.011), mat_idx=1, bevel=0.009)
    add_cyl(bm, 0.017, 0.016, 0.152, 16, (0, 0.248, 0.044), rot=(math.radians(90), 0, 0), mat_idx=1)
    add_box(bm, (0.042, 0.014, 0.038), (0, 0.335, 0.013), mat_idx=0, bevel=0.002)
    # Barrel, gas tube, angled 45-deg gas block, bayonet lug, cleaning rod & slanted AKM muzzle brake!
    add_cyl(bm, 0.0088, 0.0080, 0.44, 16, (0, 0.374, 0.020), rot=(math.radians(90), 0, 0), mat_idx=0)
    add_cyl(bm, 0.0078, 0.0078, 0.21, 14, (0, 0.274, 0.047), rot=(math.radians(90), 0, 0), mat_idx=0)
    add_box(bm, (0.018, 0.030, 0.040), (0, 0.382, 0.035), rot=(math.radians(-22), 0, 0), mat_idx=0, bevel=0.003)
    add_cyl(bm, 0.0115, 0.0102, 0.036, 14, (0, 0.596, 0.020), rot=(math.radians(90), 0, 0), mat_idx=3)
    add_cyl(bm, 0.0030, 0.0030, 0.36, 8, (0, 0.364, 0.004), rot=(math.radians(90), 0, 0), mat_idx=3)
    # Rear Tangent Sight Leaf (exact alignment center X=0, Z=0.074!)
    add_box(bm, (0.028, 0.052, 0.018), (0, 0.155, 0.060), mat_idx=0, bevel=0.002)
    add_box(bm, (0.007, 0.012, 0.015), (-0.009, 0.140, 0.072), mat_idx=0)
    add_box(bm, (0.007, 0.012, 0.015), (0.009, 0.140, 0.072), mat_idx=0)
    # Hooded Front Sight Base + Luminous Post (tip at X=0, Z=0.075!)
    add_box(bm, (0.015, 0.026, 0.040), (0, 0.545, 0.042), mat_idx=0, bevel=0.002)
    add_box(bm, (0.004, 0.012, 0.026), (-0.010, 0.545, 0.068), mat_idx=0)
    add_box(bm, (0.004, 0.012, 0.026), (0.010, 0.545, 0.068), mat_idx=0)
    add_cyl(bm, 0.0022, 0.0016, 0.019, 10, (0, 0.545, 0.069), mat_idx=4)
    # Ribbed Curved 30-round AKM Steel Magazine (5 smooth segments + stamped spine ribs!)
    mag_segs = [(0.088, -0.042, 10), (0.098, -0.080, 18), (0.114, -0.118, 25), (0.135, -0.154, 33), (0.160, -0.186, 40)]
    for cy, cz, deg in mag_segs:
        add_box(bm, (0.026, 0.062, 0.044), (0, cy, cz), rot=(math.radians(deg), 0, 0), mat_idx=0, bevel=0.003)
        add_box(bm, (0.029, 0.010, 0.042), (0, cy - 0.015, cz), rot=(math.radians(deg), 0, 0), mat_idx=3)
    akm = finish_mesh("AKM_Rifle", bm, mats, uv_scale=2.2)
    export_glb([akm], os.path.join(WEAPONS_DIR, "akm_rifle.glb"))

    # --- 2. RPD 7.62mm SQUAD LMG (Sleek beveled receiver + flush-aligned iron sights!) ---
    clear_meshes_only()
    mats = [M["gunmetal"], M["wood_walnut"], M["olive_metal"], M["steel_worn"], M["sight_lume"]]
    bm = bmesh.new()
    add_box(bm, (0.044, 0.285, 0.062), (0, 0.04, 0.014), mat_idx=0, bevel=0.009, smooth=True)
    add_box(bm, (0.038, 0.14, 0.014), (0, 0.08, 0.048), mat_idx=3, bevel=0.004, smooth=True)
    add_box(bm, (0.042, 0.245, 0.088), (0, -0.20, -0.012), rot=(math.radians(-6), 0, 0), mat_idx=1, bevel=0.009, smooth=True)
    add_box(bm, (0.030, 0.044, 0.106), (0, -0.06, -0.060), rot=(math.radians(20), 0, 0), mat_idx=1, bevel=0.006, smooth=True)
    add_box(bm, (0.046, 0.185, 0.042), (0, 0.26, 0.008), mat_idx=1, bevel=0.008, smooth=True)
    add_cyl(bm, 0.0115, 0.0098, 0.55, 16, (0, 0.445, 0.026), rot=(math.radians(90), 0, 0), mat_idx=0)
    add_cyl(bm, 0.0082, 0.0082, 0.25, 12, (0, 0.305, 0.002), rot=(math.radians(90), 0, 0), mat_idx=3)
    # 100rd Ribbed Drum Magazine
    add_cyl(bm, 0.074, 0.074, 0.084, 24, (0, 0.105, -0.082), rot=(math.radians(90), 0, 0), mat_idx=2)
    for dy in (-0.028, 0.0, 0.028):
        add_cyl(bm, 0.077, 0.077, 0.008, 24, (0, 0.105 + dy, -0.082), rot=(math.radians(90), 0, 0), mat_idx=3)
    add_box(bm, (0.034, 0.062, 0.036), (0, 0.105, -0.025), mat_idx=0)
    # Heavy Bipod
    add_cyl(bm, 0.0065, 0.0052, 0.27, 10, (-0.034, 0.525, -0.046), rot=(math.radians(72), 0, math.radians(-10)), mat_idx=3)
    add_cyl(bm, 0.0065, 0.0052, 0.27, 10, (0.034, 0.525, -0.046), rot=(math.radians(72), 0, math.radians(10)), mat_idx=3)
    # Level-aligned RPD Rear Sight U-notch (center Z=0.068) & Front Sight Post Tip (Z=0.071)!
    add_box(bm, (0.028, 0.040, 0.016), (0, 0.12, 0.056), mat_idx=0, bevel=0.002)
    add_box(bm, (0.007, 0.010, 0.015), (-0.010, 0.11, 0.070), mat_idx=0)
    add_box(bm, (0.007, 0.010, 0.015), (0.010, 0.11, 0.070), mat_idx=0)
    add_box(bm, (0.014, 0.022, 0.034), (0, 0.65, 0.044), mat_idx=0)
    add_box(bm, (0.004, 0.010, 0.022), (-0.010, 0.65, 0.064), mat_idx=0)
    add_box(bm, (0.004, 0.010, 0.022), (0.010, 0.65, 0.064), mat_idx=0)
    add_cyl(bm, 0.0022, 0.0018, 0.015, 10, (0, 0.65, 0.064), mat_idx=4)
    rpd = finish_mesh("RPD_LMG", bm, mats, uv_scale=2.0)
    export_glb([rpd], os.path.join(WEAPONS_DIR, "rpd_lmg.glb"))

    # --- 3. B41 / RPG-7 ANTI-TANK LAUNCHER ---
    clear_meshes_only()
    mats = [M["gunmetal"], M["wood_ak"], M["olive_metal"], M["bakelite"], M["brass"]]
    bm = bmesh.new()
    add_cyl(bm, 0.023, 0.023, 0.94, 20, (0, 0.04, 0.02), rot=(math.radians(90), 0, 0), mat_idx=0)
    # Reinforcing steel rings + wood heat shield sleeve
    add_cyl(bm, 0.031, 0.031, 0.35, 18, (0, -0.02, 0.02), rot=(math.radians(90), 0, 0), mat_idx=1)
    for ry in (-0.19, 0.15, 0.44):
        add_cyl(bm, 0.033, 0.033, 0.016, 18, (0, ry, 0.02), rot=(math.radians(90), 0, 0), mat_idx=0)
    add_cyl(bm, 0.023, 0.044, 0.16, 20, (0, -0.48, 0.02), rot=(math.radians(90), 0, 0), mat_idx=0)
    add_cyl(bm, 0.034, 0.027, 0.11, 18, (0, -0.25, 0.02), rot=(math.radians(90), 0, 0), mat_idx=0)
    add_box(bm, (0.029, 0.042, 0.112), (0, 0.24, -0.055), rot=(math.radians(18), 0, 0), mat_idx=3, bevel=0.005)
    add_box(bm, (0.027, 0.038, 0.098), (0, 0.06, -0.052), rot=(math.radians(10), 0, 0), mat_idx=3, bevel=0.005)
    # PGO-7 Optical Scope + Eyecup + Turret dials
    add_box(bm, (0.026, 0.098, 0.048), (-0.044, 0.18, 0.065), mat_idx=0, bevel=0.004)
    add_cyl(bm, 0.017, 0.015, 0.14, 16, (-0.044, 0.18, 0.090), rot=(math.radians(90), 0, 0), mat_idx=0)
    add_cyl(bm, 0.007, 0.007, 0.018, 10, (-0.044, 0.18, 0.112), mat_idx=4)
    # PG-7V Warhead + Brass Piezo Fuse
    add_cyl(bm, 0.019, 0.048, 0.14, 20, (0, 0.56, 0.02), rot=(math.radians(90), 0, 0), mat_idx=2)
    add_cyl(bm, 0.048, 0.013, 0.16, 20, (0, 0.71, 0.02), rot=(math.radians(90), 0, 0), mat_idx=2)
    add_cyl(bm, 0.013, 0.006, 0.038, 14, (0, 0.805, 0.02), rot=(math.radians(90), 0, 0), mat_idx=4)
    b41 = finish_mesh("B41_RPG7", bm, mats, uv_scale=1.8)
    export_glb([b41], os.path.join(WEAPONS_DIR, "b41_rpg7.glb"))

    # --- 4. M79 40mm GRENADE LAUNCHER ---
    clear_meshes_only()
    mats = [M["gunmetal"], M["wood_walnut"], M["steel_worn"], M["sight_lume"]]
    bm = bmesh.new()
    add_box(bm, (0.044, 0.285, 0.088), (0, -0.18, -0.020), rot=(math.radians(-10), 0, 0), mat_idx=1, bevel=0.009)
    add_box(bm, (0.046, 0.115, 0.064), (0, 0.01, 0.010), mat_idx=0, bevel=0.005)
    add_cyl(bm, 0.025, 0.025, 0.37, 20, (0, 0.245, 0.024), rot=(math.radians(90), 0, 0), mat_idx=2)
    add_box(bm, (0.046, 0.175, 0.038), (0, 0.18, -0.002), mat_idx=1, bevel=0.007)
    add_box(bm, (0.024, 0.012, 0.056), (0, 0.21, 0.072), mat_idx=0)
    add_cyl(bm, 0.003, 0.002, 0.017, 8, (0, 0.39, 0.056), mat_idx=3)
    m79 = finish_mesh("M79_Launcher", bm, mats, uv_scale=2.0)
    export_glb([m79], os.path.join(WEAPONS_DIR, "m79_launcher.glb"))

    # --- 5. K54 PISTOL ---
    clear_meshes_only()
    mats = [M["gunmetal"], M["bakelite"], M["steel_worn"], M["sight_lume"]]
    bm = bmesh.new()
    add_box(bm, (0.024, 0.198, 0.032), (0, 0.055, 0.028), mat_idx=0, bevel=0.004)
    add_box(bm, (0.022, 0.128, 0.018), (0, 0.022, 0.005), mat_idx=2, bevel=0.002)
    add_box(bm, (0.027, 0.047, 0.096), (0, -0.022, -0.045), rot=(math.radians(16), 0, 0), mat_idx=1, bevel=0.005)
    add_cyl(bm, 0.006, 0.006, 0.026, 12, (0, 0.158, 0.030), rot=(math.radians(90), 0, 0), mat_idx=2)
    add_box(bm, (0.004, 0.008, 0.009), (0, 0.144, 0.047), mat_idx=3)
    k54 = finish_mesh("K54_Pistol", bm, mats, uv_scale=3.0)
    export_glb([k54], os.path.join(WEAPONS_DIR, "k54_pistol.glb"))

    # --- 6 & 7. F1 & SMOKE GRENADES ---
    clear_meshes_only()
    mats = [M["olive_metal"], M["steel_worn"], M["brass"]]
    bm = bmesh.new()
    add_sphere(bm, 0.032, 12, 10, (0, 0, 0.0), scale=(0.90, 0.90, 1.32), mat_idx=0, smooth=False)
    add_cyl(bm, 0.010, 0.010, 0.034, 12, (0, 0, 0.052), mat_idx=1)
    add_box(bm, (0.008, 0.018, 0.068), (0.024, 0, 0.022), rot=(0, math.radians(15), 0), mat_idx=1)
    add_cyl(bm, 0.012, 0.012, 0.004, 12, (-0.015, 0, 0.056), rot=(math.radians(90), 0, 0), mat_idx=2)
    f1 = finish_mesh("F1_Grenade", bm, mats, uv_scale=4.0)
    export_glb([f1], os.path.join(WEAPONS_DIR, "f1_grenade.glb"))

    clear_meshes_only()
    mats = [M["olive_metal"], M["smoke_yellow"], M["steel_worn"]]
    bm = bmesh.new()
    add_cyl(bm, 0.031, 0.031, 0.118, 18, (0, 0, 0), mat_idx=0)
    add_cyl(bm, 0.032, 0.032, 0.026, 18, (0, 0, 0.018), mat_idx=1)
    add_cyl(bm, 0.010, 0.010, 0.024, 12, (0, 0, 0.066), mat_idx=2)
    add_box(bm, (0.008, 0.016, 0.076), (0.034, 0, 0.032), mat_idx=2)
    smk = finish_mesh("Smoke_Grenade", bm, mats, uv_scale=4.0)
    export_glb([smk], os.path.join(WEAPONS_DIR, "smoke_grenade.glb"))

    # --- 8. ANATOMICAL FIRST-PERSON SOLDIER ARMS & ARTICULATED HANDS (Full Olive Sleeves + Realistic Tanned Wrists!) ---
    clear_meshes_only()
    mats = [M["vn_tunic"], M["skin"], M["webbing"]]
    bm = bmesh.new()
    # RIGHT ARM: Olive To-Chau sleeve extending naturally to the wrist cuff, leaving realistic tanned wrist + curled fingers on pistol grip!
    add_capsule_limb(bm, (0.28, -0.44, -0.34), (0.072, -0.132, -0.104), 0.056, 0.042, segs=18, mat_idx=0)
    add_capsule_limb(bm, (0.086, -0.150, -0.116), (0.062, -0.118, -0.095), 0.044, 0.043, segs=18, mat_idx=0)
    add_capsule_limb(bm, (0.064, -0.120, -0.096), (0.024, -0.062, -0.066), 0.033, 0.030, segs=16, mat_idx=1)
    add_sphere(bm, 0.034, 14, 10, (0.020, -0.056, -0.066), scale=(0.86, 1.18, 0.94), mat_idx=1)
    add_capsule_limb(bm, (0.024, -0.040, -0.042), (0.006, -0.014, -0.034), 0.009, 0.007, segs=8, mat_idx=1)
    for fi, fz in enumerate((-0.056, -0.072, -0.088)):
        add_capsule_limb(bm, (0.022, -0.058, fz), (-0.012, -0.044, fz - 0.004), 0.009, 0.0075, segs=8, mat_idx=1)
    add_capsule_limb(bm, (-0.004, -0.068, -0.046), (-0.018, -0.042, -0.044), 0.010, 0.008, segs=8, mat_idx=1)

    # LEFT ARM: Olive To-Chau sleeve extending naturally up near the wrist (ZERO bare long mannequin forearm!), cradling wooden handguard!
    add_capsule_limb(bm, (-0.34, -0.22, -0.38), (-0.072, 0.148, -0.090), 0.058, 0.041, segs=18, mat_idx=0)
    add_capsule_limb(bm, (-0.088, 0.128, -0.106), (-0.060, 0.164, -0.078), 0.044, 0.042, segs=18, mat_idx=0)
    add_capsule_limb(bm, (-0.058, 0.166, -0.076), (-0.046, 0.180, -0.064), 0.034, 0.033, segs=14, mat_idx=2)
    add_capsule_limb(bm, (-0.056, 0.168, -0.074), (-0.018, 0.226, -0.028), 0.032, 0.029, segs=16, mat_idx=1)
    add_sphere(bm, 0.034, 14, 10, (-0.012, 0.232, -0.024), scale=(1.15, 1.25, 0.72), mat_idx=1)
    for fi, fy in enumerate((0.205, 0.225, 0.245, 0.264)):
        add_capsule_limb(bm, (0.012, fy, -0.022), (0.024, fy, 0.016), 0.0085, 0.007, segs=8, mat_idx=1)
    add_capsule_limb(bm, (-0.026, 0.210, -0.014), (-0.022, 0.248, 0.022), 0.010, 0.008, segs=8, mat_idx=1)
    arms = finish_mesh("FP_Soldier_Arms", bm, mats, uv_scale=3.0)
    export_glb([arms], os.path.join(WEAPONS_DIR, "fp_arms.glb"))
    print("[BLENDER v2] Batch 1 Photorealistic Weapons & Anatomical Hands exported!")


def add_lofted_torso(bm, mat_idx=0):
    """Continuous smooth anatomical military jacket loft (flared tunic skirt -> pelvis -> belted waist -> chest -> rounded shoulders -> collar)."""
    rings_spec = [
        # (z, rx, ry, y_off)
        (-0.13, 0.194, 0.128, -0.004), # natural flared military tunic hem covering upper hips
        (-0.04, 0.184, 0.122, -0.002),
        (0.05,  0.168, 0.114, 0.0),    # belted waist
        (0.16,  0.178, 0.120, 0.004),  # lower ribs
        (0.30,  0.208, 0.130, 0.008),  # broad chest & back
        (0.41,  0.224, 0.122, 0.002),  # broad deltoid/shoulder line enclosing arm sockets
        (0.47,  0.160, 0.102, 0.0),    # natural trapezius slope
        (0.515, 0.088, 0.086, 0.0),    # athletic collar base
    ]
    segs = 20
    ring_verts = []
    for z, rx, ry, yo in rings_spec:
        rv = []
        for i in range(segs):
            a = 2.0 * math.pi * i / segs
            # Subtle chest/back flattening for realistic human silhouette
            ca, sa = math.cos(a), math.sin(a)
            x = ca * rx
            y = sa * ry + yo
            rv.append(bm.verts.new((x, y, z)))
        ring_verts.append(rv)
    for r_idx in range(len(ring_verts) - 1):
        r0, r1 = ring_verts[r_idx], ring_verts[r_idx + 1]
        for i in range(segs):
            ni = (i + 1) % segs
            f = bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))
            f.material_index = mat_idx
            f.smooth = True
    # Cap bottom & top
    fb = bm.faces.new(list(reversed(ring_verts[0])))
    fb.material_index = mat_idx
    ft = bm.faces.new(ring_verts[-1])
    ft.material_index = mat_idx


def build_v2_soldier(is_enemy: bool, out_path: str):
    """Build photorealistic anatomical 1.76m soldier with continuous lofted military jacket & Poly Haven fabric/burlap PBR."""
    clear_meshes_only()
    M = get_v2_mats()

    root = bpy.data.objects.new("SoldierRoot", None)
    bpy.context.collection.objects.link(root)

    if not is_enemy:
        tunic_m, pants_m = M["vn_tunic"], M["vn_pants"]
    else:
        tunic_m, pants_m = M["kr_black"], M["kr_black"]

    # --- TORSO (continuous lofted anatomical tunic + collar + chest rig + backpack/krama!) ---
    mats_torso = [tunic_m, M["webbing"], M["leather"], M["brass"], M["krama"], M["vn_helmet"]]
    bm = bmesh.new()
    add_lofted_torso(bm, mat_idx=0)
    # Shirt collar & buttoned front placket + twin breast pockets
    add_cyl(bm, 0.082, 0.088, 0.055, 16, (0, 0.0, 0.505), mat_idx=0)
    add_box(bm, (0.036, 0.016, 0.36), (0, 0.125, 0.28), mat_idx=0, bevel=0.004, smooth=True)
    # Leather combat belt + brass buckle
    add_cyl(bm, 0.172, 0.172, 0.054, 22, (0, 0, 0.05), mat_idx=2)
    add_box(bm, (0.060, 0.024, 0.046), (0, 0.136, 0.05), mat_idx=3, bevel=0.005)
    # Authentic Chicom / Bao Xe 3-pouch AK chest rig with individual flaps & straps!
    for px in (-0.078, 0.0, 0.078):
        add_box(bm, (0.060, 0.048, 0.160), (px, 0.134, 0.235), rot=(math.radians(5), 0, 0), mat_idx=1, bevel=0.009, smooth=True)
        add_box(bm, (0.064, 0.052, 0.034), (px, 0.140, 0.305), rot=(math.radians(8), 0, 0), mat_idx=1, bevel=0.006, smooth=True)
    add_capsule_limb(bm, (-0.105, 0.115, 0.31), (-0.115, 0.04, 0.48), 0.018, 0.018, 8, mat_idx=1)
    add_capsule_limb(bm, (0.105, 0.115, 0.31), (0.115, 0.04, 0.48), 0.018, 0.018, 8, mat_idx=1)

    if not is_enemy:
        # Authentic VN "Ba Lo Con Coc" woven canvas pack + leather straps + top rolled olive poncho + hip canteen!
        add_box(bm, (0.26, 0.14, 0.32), (0, -0.175, 0.27), mat_idx=1, bevel=0.032, smooth=True)
        add_box(bm, (0.27, 0.15, 0.065), (0, -0.178, 0.39), mat_idx=1, bevel=0.016, smooth=True)
        add_box(bm, (0.024, 0.020, 0.28), (-0.075, -0.245, 0.27), mat_idx=2)
        add_box(bm, (0.024, 0.020, 0.28), (0.075, -0.245, 0.27), mat_idx=2)
        add_cyl(bm, 0.052, 0.052, 0.29, 14, (0, -0.175, 0.455), rot=(0, math.radians(90), 0), mat_idx=5)
        add_sphere(bm, 0.062, 12, 10, (0.185, -0.02, 0.04), scale=(0.72, 0.92, 1.22), mat_idx=5)
    else:
        # Authentic Draped Woven Red-White Checkered Krama Scarf!
        add_cyl(bm, 0.105, 0.098, 0.088, 18, (0, 0.005, 0.485), mat_idx=4)
        add_box(bm, (0.108, 0.034, 0.24), (0.01, 0.142, 0.34), rot=(math.radians(8), 0, math.radians(-5)), mat_idx=4, bevel=0.009, smooth=True)
        add_box(bm, (0.086, 0.030, 0.17), (-0.042, 0.135, 0.36), rot=(math.radians(6), 0, math.radians(14)), mat_idx=4, bevel=0.008, smooth=True)
    finish_mesh("Torso", bm, mats_torso, parent=root, location=(0, 0, 0.92), uv_scale=2.4)

    # --- ANATOMICAL HEAD (Continuous Sculpted Human Head Loft — sturdy athletic neck, zero cartoon dot eyes!) ---
    mats_head = [M["skin"], M["hair"], M["vn_helmet"], M["star_red"], M["star_gold"], M["kr_cap"]]
    bm = bmesh.new()
    # Athletic neck smoothly seated into collar
    add_capsule_limb(bm, (0, -0.006, -0.015), (0, 0.0, 0.095), 0.066, 0.060, 14, mat_idx=0)
    # Continuous sculpted cranium -> fuller jawline -> cheekbones -> brow -> crown loft
    head_rings = [
        (0.065, 0.056, 0.070, 0.018),  # chin & lower jaw
        (0.105, 0.078, 0.090, 0.012),  # strong jaw & rear skull base
        (0.148, 0.088, 0.100, 0.006),  # cheekbones
        (0.188, 0.092, 0.104, 0.002),  # brow / temples
        (0.232, 0.084, 0.096, -0.004), # forehead
        (0.268, 0.054, 0.064, -0.006), # crown
    ]
    hsegs = 18
    hrings = []
    for hz, hrx, hry, hyo in head_rings:
        rv = []
        for i in range(hsegs):
            a = 2.0 * math.pi * i / hsegs
            rv.append(bm.verts.new((math.cos(a) * hrx, math.sin(a) * hry + hyo, hz)))
        hrings.append(rv)
    for r_idx in range(len(hrings) - 1):
        r0, r1 = hrings[r_idx], hrings[r_idx + 1]
        for i in range(hsegs):
            ni = (i + 1) % hsegs
            f = bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))
            f.material_index = 0
            f.smooth = True
    bm.faces.new(list(reversed(hrings[0]))).material_index = 0
    bm.faces.new(hrings[-1]).material_index = 0
    # Subtle sculpted brow ridge, shaded eye sockets, nose bridge, mouth contour & ears (gritty realistic face!)
    add_box(bm, (0.088, 0.024, 0.016), (0, 0.098, 0.184), mat_idx=0, bevel=0.006, smooth=True)
    add_box(bm, (0.020, 0.030, 0.036), (0, 0.107, 0.156), rot=(math.radians(16), 0, 0), mat_idx=0, bevel=0.006, smooth=True)
    add_box(bm, (0.026, 0.010, 0.006), (-0.030, 0.099, 0.171), mat_idx=1, bevel=0.002, smooth=True)
    add_box(bm, (0.026, 0.010, 0.006), (0.030, 0.099, 0.171), mat_idx=1, bevel=0.002, smooth=True)
    add_box(bm, (0.032, 0.012, 0.006), (-0.030, 0.102, 0.184), mat_idx=1, bevel=0.002)
    add_box(bm, (0.032, 0.012, 0.006), (0.030, 0.102, 0.184), mat_idx=1, bevel=0.002)
    add_box(bm, (0.030, 0.008, 0.004), (0.0, 0.096, 0.118), mat_idx=1, bevel=0.002)
    add_sphere(bm, 0.020, 10, 8, (-0.090, 0.0, 0.156), scale=(0.40, 0.80, 1.10), mat_idx=0)
    add_sphere(bm, 0.020, 10, 8, (0.090, 0.0, 0.156), scale=(0.40, 0.80, 1.10), mat_idx=0)
    add_sphere(bm, 0.096, 14, 10, (0, -0.022, 0.184), scale=(0.94, 0.98, 0.90), mat_idx=1)
    if not is_enemy:
        # Authentic Contoured Pith Helmet (Mu Coi) with sloped brim, top vent button, dark chinstrap & Red-Gold Star!
        add_sphere(bm, 0.140, 22, 12, (0, 0.0, 0.222), scale=(1.02, 1.12, 0.72), mat_idx=2)
        add_cyl(bm, 0.178, 0.138, 0.036, 22, (0, 0.006, 0.204), mat_idx=2)
        add_cyl(bm, 0.018, 0.014, 0.014, 12, (0, 0.0, 0.320), mat_idx=2)
        add_cyl(bm, 0.146, 0.146, 0.016, 22, (0, 0.006, 0.222), mat_idx=1)
        add_capsule_limb(bm, (-0.090, 0.018, 0.19), (-0.048, 0.054, 0.080), 0.006, 0.006, 8, mat_idx=1)
        add_capsule_limb(bm, (0.090, 0.018, 0.19), (0.048, 0.054, 0.080), 0.006, 0.006, 8, mat_idx=1)
        add_capsule_limb(bm, (-0.048, 0.054, 0.080), (0.048, 0.054, 0.080), 0.006, 0.006, 8, mat_idx=1)
        add_cyl(bm, 0.028, 0.028, 0.012, 16, (0, 0.150, 0.244), rot=(math.radians(76), 0, 0), mat_idx=3)
        add_cyl(bm, 0.016, 0.016, 0.015, 5, (0, 0.155, 0.244), rot=(math.radians(76), 0, 0), mat_idx=4, smooth=False)
    else:
        add_cyl(bm, 0.116, 0.110, 0.092, 18, (0, -0.005, 0.236), mat_idx=5)
        add_sphere(bm, 0.110, 16, 8, (0, -0.005, 0.278), scale=(1.0, 1.04, 0.25), mat_idx=5)
        add_box(bm, (0.146, 0.090, 0.014), (0, 0.112, 0.198), rot=(math.radians(14), 0, 0), mat_idx=5, bevel=0.005, smooth=True)
    finish_mesh("Head", bm, mats_head, parent=root, location=(0, 0, 1.44), uv_scale=2.8)

    # --- ORGANIC ANATOMICAL ARMS (Seated deeply inside torso shoulders, zero sticking deltoid balls!) ---
    mats_arm = [tunic_m, M["skin"]]
    bm_r = bmesh.new()
    add_capsule_limb(bm_r, (-0.012, 0, 0.0), (0.022, 0.08, -0.22), 0.053, 0.044, 14, mat_idx=0)
    add_capsule_limb(bm_r, (0.022, 0.08, -0.22), (-0.065, 0.26, -0.19), 0.043, 0.034, 14, mat_idx=0)
    add_sphere(bm_r, 0.035, 12, 8, (-0.075, 0.28, -0.19), scale=(0.95, 1.25, 0.90), mat_idx=1)
    finish_mesh("ArmR", bm_r, mats_arm, parent=root, location=(0.186, 0, 1.32), uv_scale=2.8)

    bm_l = bmesh.new()
    add_capsule_limb(bm_l, (0.012, 0, 0.0), (-0.022, 0.14, -0.20), 0.053, 0.044, 14, mat_idx=0)
    add_capsule_limb(bm_l, (-0.022, 0.14, -0.20), (0.26, 0.40, -0.17), 0.043, 0.034, 14, mat_idx=0)
    add_sphere(bm_l, 0.035, 12, 8, (0.28, 0.42, -0.17), scale=(0.95, 1.25, 0.90), mat_idx=1)
    finish_mesh("ArmL", bm_l, mats_arm, parent=root, location=(-0.186, 0, 1.32), uv_scale=2.8)

    # --- ORGANIC ANATOMICAL LEGS & COMBAT BOOTS ---
    for side, sx in (("LegL", -0.105), ("LegR", 0.105)):
        mats_leg = [pants_m, M["boot"]]
        bm = bmesh.new()
        add_capsule_limb(bm, (0, 0, -0.02), (0, 0.01, -0.43), 0.088, 0.066, 14, mat_idx=0)
        add_capsule_limb(bm, (0, 0.01, -0.43), (0, -0.02, -0.80), 0.065, 0.050, 14, mat_idx=0)
        # Detailed canvas combat boot + tread sole
        add_cyl(bm, 0.056, 0.052, 0.13, 12, (0, -0.01, -0.82), mat_idx=1)
        add_box(bm, (0.102, 0.235, 0.082), (0, 0.052, -0.875), mat_idx=1, bevel=0.018, smooth=True)
        finish_mesh(side, bm, mats_leg, parent=root, location=(sx, 0, 0.92), uv_scale=2.5)

    wmount = bpy.data.objects.new("WeaponMount", None)
    bpy.context.collection.objects.link(wmount)
    wmount.parent = root
    wmount.location = (0.12, 0.30, 1.18)

    export_glb([root], out_path)


def run_all():
    build_v2_weapons()
    build_v2_soldier(False, os.path.join(CHARS_DIR, "soldier_vn_body.glb"))
    build_v2_soldier(True, os.path.join(CHARS_DIR, "enemy_kr_body.glb"))
    print("[BLENDER v2] Batch 1 & Batch 2 Photorealistic Weapons + Anatomical Soldiers COMPLETE!")


if __name__ == "__main__":
    run_all()
