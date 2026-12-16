"""Blender 5.3 Procedural PBR Asset Builder — Pack 1 (Weapons + FP Arms) & Pack 2 (Articulated Characters).
Uses physically accurate sRGB->Linear military color grading and crisp smooth/sharp shading per primitive.
"""

import bpy
import bmesh
import math
import os
from mathutils import Vector, Matrix, Euler

ROOT = r"C:\Users\Administrator\.gemini\antigravity\scratch\ChienTruongTayNam77_FPS\assets\models"
WEAPONS_DIR = os.path.join(ROOT, "weapons")
CHARS_DIR = os.path.join(ROOT, "characters")
os.makedirs(WEAPONS_DIR, exist_ok=True)
os.makedirs(CHARS_DIR, exist_ok=True)


def srgb(r, g, b):
    """Convert artistic sRGB (0..1) into true Blender linear RGB so glTF PBR renders gritty & rich in Vulkan ACES."""
    return (pow(max(r, 0.0), 2.2), pow(max(g, 0.0), 2.2), pow(max(b, 0.0), 2.2))


def clear_all():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for mesh in list(bpy.data.meshes):
        bpy.data.meshes.remove(mesh, do_unlink=True)


def make_mat(name, color_srgb, metallic=0.0, roughness=0.65, emission=None, emission_strength=0.0):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    lin = srgb(*color_srgb)
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*lin, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None and "Emission Color" in bsdf.inputs:
        elin = srgb(*emission)
        bsdf.inputs["Emission Color"].default_value = (*elin, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    mat.diffuse_color = (*lin, 1.0)
    return mat


def get_mats():
    return {
        "gunmetal": make_mat("Gunmetal_Dark", (0.16, 0.17, 0.19), metallic=0.86, roughness=0.38),
        "steel_worn": make_mat("Steel_Worn", (0.34, 0.35, 0.37), metallic=0.84, roughness=0.42),
        "wood_ak": make_mat("Wood_Laminated_AK", (0.48, 0.24, 0.11), metallic=0.0, roughness=0.52),
        "wood_dark": make_mat("Wood_Walnut_Dark", (0.34, 0.18, 0.09), metallic=0.0, roughness=0.56),
        "bakelite": make_mat("Bakelite_Grip", (0.42, 0.17, 0.09), metallic=0.0, roughness=0.42),
        "olive_steel": make_mat("Olive_Ordnance", (0.28, 0.34, 0.21), metallic=0.38, roughness=0.52),
        "rpg_warhead": make_mat("RPG_Warhead_Green", (0.24, 0.33, 0.18), metallic=0.42, roughness=0.46),
        "brass": make_mat("Brass_Trim", (0.78, 0.62, 0.24), metallic=0.92, roughness=0.30),
        "sight_tip": make_mat("Sight_Lume", (0.98, 0.94, 0.78), metallic=0.0, roughness=0.25, emission=(0.95, 0.88, 0.55), emission_strength=0.8),
        "smoke_band": make_mat("Smoke_YellowBand", (0.86, 0.68, 0.16), metallic=0.1, roughness=0.44),
        # Soldier VN (Gritty dark olive To-Chau fabric & pith helmet)
        "vn_tunic": make_mat("VN_ToChau_Olive", (0.28, 0.35, 0.20), metallic=0.0, roughness=0.88),
        "vn_trousers": make_mat("VN_Trousers_Olive", (0.23, 0.29, 0.17), metallic=0.0, roughness=0.90),
        "vn_helmet": make_mat("VN_PithHelmet", (0.31, 0.38, 0.21), metallic=0.0, roughness=0.72),
        "vn_webbing": make_mat("VN_Canvas_Webbing", (0.44, 0.38, 0.26), metallic=0.0, roughness=0.92),
        "vn_leather": make_mat("VN_Leather_Dark", (0.26, 0.16, 0.10), metallic=0.0, roughness=0.58),
        "vn_boot": make_mat("VN_Canvas_Boot", (0.16, 0.17, 0.14), metallic=0.0, roughness=0.82),
        "star_red": make_mat("Star_Badge_Red", (0.78, 0.14, 0.11), metallic=0.1, roughness=0.40),
        "star_gold": make_mat("Star_Badge_Gold", (0.94, 0.78, 0.20), metallic=0.75, roughness=0.28),
        "skin": make_mat("Skin_Soldier", (0.64, 0.47, 0.35), metallic=0.0, roughness=0.68),
        "hair_dark": make_mat("Hair_Black", (0.10, 0.09, 0.09), metallic=0.0, roughness=0.80),
        # Enemy Khmer Rouge (Stark dark charcoal-black uniform + vivid red/cream krama)
        "kr_black": make_mat("KR_Black_Uniform", (0.12, 0.125, 0.13), metallic=0.0, roughness=0.88),
        "kr_cap": make_mat("KR_Mao_Cap", (0.15, 0.155, 0.15), metallic=0.0, roughness=0.84),
        "kr_webbing": make_mat("KR_Webbing_Tan", (0.36, 0.31, 0.22), metallic=0.0, roughness=0.90),
        "krama_red": make_mat("Krama_Red", (0.72, 0.13, 0.13), metallic=0.0, roughness=0.86),
        "krama_white": make_mat("Krama_Cream", (0.82, 0.77, 0.68), metallic=0.0, roughness=0.86),
    }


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
        res = bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
        for f in res.get("faces", []):
            f.material_index = mat_idx
            f.smooth = smooth
    return verts


def add_cyl(bm, r1, r2, depth, segs=14, center=(0, 0, 0), rot=(0, 0, 0), mat_idx=0, smooth=True):
    m = Matrix.Translation(center) @ Euler(rot).to_matrix().to_4x4()
    ret = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=depth, matrix=m)
    verts = ret["verts"]
    for f in {f for v in verts for f in v.link_faces}:
        f.material_index = mat_idx
        f.smooth = smooth and (len(f.verts) <= 4)
    return verts


def add_sphere(bm, radius, segs=14, rings=10, center=(0, 0, 0), scale=(1, 1, 1), mat_idx=0, smooth=True):
    m = Matrix.Translation(center) @ Matrix.Diagonal((scale[0], scale[1], scale[2], 1.0))
    ret = bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=radius, matrix=m)
    verts = ret["verts"]
    for f in {f for v in verts for f in v.link_faces}:
        f.material_index = mat_idx
        f.smooth = smooth
    return verts


def finish_mesh(name, bm, mats_list, parent=None, location=(0, 0, 0)):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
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


def export_hierarchy(root_objs, filepath):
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
    )


def build_pack1_weapons():
    M = get_mats()

    # 1. AKM 7.62mm RIFLE (Crisp machined flat edges on receiver/stock + smooth barrels)
    clear_all()
    mats = [M["gunmetal"], M["wood_ak"], M["bakelite"], M["steel_worn"], M["sight_tip"]]
    bm = bmesh.new()
    add_box(bm, (0.036, 0.255, 0.056), (0, 0.04, 0.010), mat_idx=0, bevel=0.003)
    add_box(bm, (0.032, 0.232, 0.022), (0, 0.036, 0.045), mat_idx=0, bevel=0.004)
    for ry in (-0.03, 0.01, 0.05, 0.09):
        add_box(bm, (0.035, 0.008, 0.008), (0, ry, 0.053), mat_idx=3)
    add_box(bm, (0.024, 0.014, 0.012), (0.026, 0.085, 0.026), mat_idx=3, bevel=0.002)
    add_box(bm, (0.034, 0.235, 0.080), (0, -0.192, -0.018), rot=(math.radians(-8), 0, 0), mat_idx=1, bevel=0.005)
    add_box(bm, (0.036, 0.016, 0.094), (0, -0.308, -0.034), rot=(math.radians(-8), 0, 0), mat_idx=0, bevel=0.002)
    add_box(bm, (0.028, 0.042, 0.106), (0, -0.055, -0.062), rot=(math.radians(22), 0, 0), mat_idx=2, bevel=0.004)
    add_box(bm, (0.018, 0.056, 0.005), (0, -0.005, -0.044), mat_idx=0)
    add_box(bm, (0.006, 0.008, 0.026), (0, -0.012, -0.028), rot=(math.radians(-15), 0, 0), mat_idx=3)
    add_box(bm, (0.038, 0.172, 0.034), (0, 0.246, 0.012), mat_idx=1, bevel=0.004)
    add_box(bm, (0.030, 0.148, 0.028), (0, 0.246, 0.044), mat_idx=1, bevel=0.005)
    add_cyl(bm, 0.0085, 0.008, 0.43, 14, (0, 0.372, 0.020), rot=(math.radians(90), 0, 0), mat_idx=0)
    add_cyl(bm, 0.0075, 0.0075, 0.20, 12, (0, 0.272, 0.046), rot=(math.radians(90), 0, 0), mat_idx=0)
    add_box(bm, (0.018, 0.028, 0.036), (0, 0.376, 0.036), mat_idx=0, bevel=0.002)
    add_cyl(bm, 0.011, 0.010, 0.032, 12, (0, 0.592, 0.020), rot=(math.radians(90), 0, 0), mat_idx=3)
    add_cyl(bm, 0.003, 0.003, 0.36, 8, (0, 0.362, 0.004), rot=(math.radians(90), 0, 0), mat_idx=3)
    # Rear & Front iron sights
    add_box(bm, (0.026, 0.045, 0.018), (0, 0.155, 0.060), mat_idx=0)
    add_box(bm, (0.007, 0.010, 0.014), (-0.009, 0.142, 0.072), mat_idx=0)
    add_box(bm, (0.007, 0.010, 0.014), (0.009, 0.142, 0.072), mat_idx=0)
    add_box(bm, (0.014, 0.024, 0.038), (0, 0.545, 0.042), mat_idx=0)
    add_box(bm, (0.004, 0.010, 0.025), (-0.010, 0.545, 0.068), mat_idx=0)
    add_box(bm, (0.004, 0.010, 0.025), (0.010, 0.545, 0.068), mat_idx=0)
    add_cyl(bm, 0.0020, 0.0015, 0.018, 8, (0, 0.545, 0.069), mat_idx=4)
    for cy, cz, deg in [(0.095, -0.052, 14), (0.114, -0.105, 24), (0.142, -0.155, 34)]:
        add_box(bm, (0.025, 0.062, 0.062), (0, cy, cz), rot=(math.radians(deg), 0, 0), mat_idx=0, bevel=0.003)
    akm = finish_mesh("AKM_Rifle", bm, mats)
    export_hierarchy([akm], os.path.join(WEAPONS_DIR, "akm_rifle.glb"))

    # 2. RPD 7.62mm LMG
    clear_all()
    mats = [M["gunmetal"], M["wood_dark"], M["olive_steel"], M["steel_worn"], M["sight_tip"]]
    bm = bmesh.new()
    add_box(bm, (0.048, 0.28, 0.066), (0, 0.04, 0.015), mat_idx=0, bevel=0.004)
    add_box(bm, (0.042, 0.24, 0.088), (0, -0.20, -0.012), rot=(math.radians(-6), 0, 0), mat_idx=1, bevel=0.005)
    add_box(bm, (0.030, 0.042, 0.105), (0, -0.06, -0.060), rot=(math.radians(20), 0, 0), mat_idx=1, bevel=0.004)
    add_box(bm, (0.044, 0.18, 0.040), (0, 0.26, 0.008), mat_idx=1, bevel=0.004)
    add_cyl(bm, 0.011, 0.0095, 0.54, 14, (0, 0.44, 0.026), rot=(math.radians(90), 0, 0), mat_idx=0)
    add_cyl(bm, 0.008, 0.008, 0.24, 12, (0, 0.30, 0.002), rot=(math.radians(90), 0, 0), mat_idx=3)
    add_cyl(bm, 0.072, 0.072, 0.082, 20, (0, 0.105, -0.082), rot=(math.radians(90), 0, 0), mat_idx=2)
    add_cyl(bm, 0.076, 0.076, 0.012, 20, (0, 0.105, -0.082), rot=(math.radians(90), 0, 0), mat_idx=3)
    add_box(bm, (0.032, 0.060, 0.035), (0, 0.105, -0.025), mat_idx=0)
    add_cyl(bm, 0.006, 0.005, 0.26, 8, (-0.032, 0.52, -0.045), rot=(math.radians(72), 0, math.radians(-10)), mat_idx=3)
    add_cyl(bm, 0.006, 0.005, 0.26, 8, (0.032, 0.52, -0.045), rot=(math.radians(72), 0, math.radians(10)), mat_idx=3)
    add_box(bm, (0.032, 0.045, 0.022), (0, 0.12, 0.062), mat_idx=0)
    add_box(bm, (0.008, 0.010, 0.014), (-0.011, 0.11, 0.076), mat_idx=0)
    add_box(bm, (0.008, 0.010, 0.014), (0.011, 0.11, 0.076), mat_idx=0)
    add_box(bm, (0.016, 0.022, 0.042), (0, 0.65, 0.048), mat_idx=0)
    add_cyl(bm, 0.0022, 0.0018, 0.018, 8, (0, 0.65, 0.074), mat_idx=4)
    rpd = finish_mesh("RPD_LMG", bm, mats)
    export_hierarchy([rpd], os.path.join(WEAPONS_DIR, "rpd_lmg.glb"))

    # 3. B41 / RPG-7 ANTI-TANK LAUNCHER
    clear_all()
    mats = [M["gunmetal"], M["wood_ak"], M["rpg_warhead"], M["bakelite"], M["brass"]]
    bm = bmesh.new()
    add_cyl(bm, 0.022, 0.022, 0.92, 18, (0, 0.04, 0.02), rot=(math.radians(90), 0, 0), mat_idx=0)
    add_cyl(bm, 0.029, 0.029, 0.34, 16, (0, -0.02, 0.02), rot=(math.radians(90), 0, 0), mat_idx=1)
    add_cyl(bm, 0.022, 0.042, 0.15, 18, (0, -0.47, 0.02), rot=(math.radians(90), 0, 0), mat_idx=0)
    add_cyl(bm, 0.032, 0.026, 0.10, 18, (0, -0.25, 0.02), rot=(math.radians(90), 0, 0), mat_idx=0)
    add_box(bm, (0.028, 0.040, 0.11), (0, 0.24, -0.055), rot=(math.radians(18), 0, 0), mat_idx=3, bevel=0.004)
    add_box(bm, (0.026, 0.036, 0.095), (0, 0.06, -0.052), rot=(math.radians(10), 0, 0), mat_idx=3, bevel=0.004)
    add_box(bm, (0.026, 0.095, 0.045), (-0.044, 0.18, 0.065), mat_idx=0, bevel=0.003)
    add_cyl(bm, 0.015, 0.015, 0.12, 14, (-0.044, 0.18, 0.088), rot=(math.radians(90), 0, 0), mat_idx=0)
    add_cyl(bm, 0.018, 0.046, 0.14, 18, (0, 0.56, 0.02), rot=(math.radians(90), 0, 0), mat_idx=2)
    add_cyl(bm, 0.046, 0.012, 0.15, 18, (0, 0.705, 0.02), rot=(math.radians(90), 0, 0), mat_idx=2)
    add_cyl(bm, 0.012, 0.006, 0.036, 12, (0, 0.795, 0.02), rot=(math.radians(90), 0, 0), mat_idx=4)
    b41 = finish_mesh("B41_RPG7", bm, mats)
    export_hierarchy([b41], os.path.join(WEAPONS_DIR, "b41_rpg7.glb"))

    # 4. M79 40mm GRENADE LAUNCHER
    clear_all()
    mats = [M["gunmetal"], M["wood_dark"], M["steel_worn"], M["sight_tip"]]
    bm = bmesh.new()
    add_box(bm, (0.042, 0.28, 0.088), (0, -0.18, -0.020), rot=(math.radians(-10), 0, 0), mat_idx=1, bevel=0.006)
    add_box(bm, (0.046, 0.11, 0.062), (0, 0.01, 0.010), mat_idx=0, bevel=0.004)
    add_cyl(bm, 0.024, 0.024, 0.36, 18, (0, 0.24, 0.024), rot=(math.radians(90), 0, 0), mat_idx=2)
    add_box(bm, (0.044, 0.17, 0.036), (0, 0.18, -0.002), mat_idx=1, bevel=0.005)
    add_box(bm, (0.024, 0.012, 0.055), (0, 0.21, 0.072), mat_idx=0)
    add_cyl(bm, 0.003, 0.002, 0.016, 8, (0, 0.39, 0.056), mat_idx=3)
    m79 = finish_mesh("M79_Launcher", bm, mats)
    export_hierarchy([m79], os.path.join(WEAPONS_DIR, "m79_launcher.glb"))

    # 5. K54 (TT-33) PISTOL
    clear_all()
    mats = [M["gunmetal"], M["bakelite"], M["steel_worn"], M["sight_tip"]]
    bm = bmesh.new()
    add_box(bm, (0.024, 0.195, 0.032), (0, 0.055, 0.028), mat_idx=0, bevel=0.003)
    add_box(bm, (0.022, 0.125, 0.018), (0, 0.022, 0.005), mat_idx=2, bevel=0.002)
    add_box(bm, (0.026, 0.046, 0.095), (0, -0.022, -0.045), rot=(math.radians(16), 0, 0), mat_idx=1, bevel=0.004)
    add_cyl(bm, 0.006, 0.006, 0.025, 10, (0, 0.158, 0.030), rot=(math.radians(90), 0, 0), mat_idx=2)
    add_box(bm, (0.004, 0.008, 0.008), (0, 0.144, 0.047), mat_idx=3)
    k54 = finish_mesh("K54_Pistol", bm, mats)
    export_hierarchy([k54], os.path.join(WEAPONS_DIR, "k54_pistol.glb"))

    # 6. F1 FRAG GRENADE & 7. SMOKE GRENADE
    clear_all()
    mats = [M["olive_steel"], M["steel_worn"], M["brass"]]
    bm = bmesh.new()
    add_cyl(bm, 0.022, 0.029, 0.042, 12, (0, 0, -0.02), mat_idx=0)
    add_cyl(bm, 0.029, 0.020, 0.042, 12, (0, 0, 0.02), mat_idx=0)
    add_cyl(bm, 0.009, 0.009, 0.032, 10, (0, 0, 0.052), mat_idx=1)
    add_box(bm, (0.008, 0.018, 0.068), (0.024, 0, 0.022), rot=(0, math.radians(15), 0), mat_idx=1)
    add_cyl(bm, 0.011, 0.011, 0.004, 12, (-0.014, 0, 0.056), rot=(math.radians(90), 0, 0), mat_idx=2)
    f1 = finish_mesh("F1_Grenade", bm, mats)
    export_hierarchy([f1], os.path.join(WEAPONS_DIR, "f1_grenade.glb"))

    clear_all()
    mats = [M["olive_steel"], M["smoke_band"], M["steel_worn"]]
    bm = bmesh.new()
    add_cyl(bm, 0.030, 0.030, 0.115, 16, (0, 0, 0), mat_idx=0)
    add_cyl(bm, 0.031, 0.031, 0.026, 16, (0, 0, 0.018), mat_idx=1)
    add_cyl(bm, 0.010, 0.010, 0.024, 10, (0, 0, 0.066), mat_idx=2)
    add_box(bm, (0.008, 0.016, 0.075), (0.033, 0, 0.032), mat_idx=2)
    smk = finish_mesh("Smoke_Grenade", bm, mats)
    export_hierarchy([smk], os.path.join(WEAPONS_DIR, "smoke_grenade.glb"))

    # 8. FIRST-PERSON SOLDIER ARMS (Swept naturally from lower-bottom edges forward into rifle grips — zero end-cap facing camera!)
    clear_all()
    mats = [M["vn_tunic"], M["skin"], M["vn_webbing"]]
    bm = bmesh.new()
    # Right forearm entering from bottom-right (+X, -Y, -Z) up to pistol grip
    add_cyl(bm, 0.046, 0.033, 0.42, 14, (0.15, -0.24, -0.21), rot=(math.radians(56), math.radians(-26), math.radians(24)), mat_idx=0)
    add_box(bm, (0.044, 0.068, 0.050), (0.015, -0.052, -0.066), rot=(math.radians(16), 0, 0), mat_idx=1, bevel=0.010, smooth=True)
    # Left forearm entering cleanly from lower-left (-X, -Y, -Z) sweeping under wooden handguard (no flat cap toward eye!)
    add_cyl(bm, 0.048, 0.034, 0.48, 14, (-0.21, -0.04, -0.22), rot=(math.radians(54), math.radians(32), math.radians(-34)), mat_idx=0)
    add_sphere(bm, 0.036, 12, 8, (-0.014, 0.225, -0.022), scale=(1.15, 1.35, 0.85), mat_idx=1, smooth=True)
    arms = finish_mesh("FP_Soldier_Arms", bm, mats)
    export_hierarchy([arms], os.path.join(WEAPONS_DIR, "fp_arms.glb"))
    print("[BLENDER] Pack 1 Weapons (8 GLBs, linear PBR + crisp edges) exported.")


def build_soldier_character(is_enemy: bool, out_path: str):
    """Build articulated multi-part 1.76m soldier in crisp rifle-ready combat stance."""
    clear_all()
    M = get_mats()
    root = bpy.data.objects.new("SoldierRoot", None)
    bpy.context.collection.objects.link(root)

    if not is_enemy:
        tunic_m, pants_m, web_m, boot_m = M["vn_tunic"], M["vn_trousers"], M["vn_webbing"], M["vn_boot"]
    else:
        tunic_m, pants_m, web_m, boot_m = M["kr_black"], M["kr_black"], M["kr_webbing"], M["vn_boot"]

    # --- TORSO (pivot at waist Z=0.92) ---
    mats_torso = [tunic_m, web_m, M["vn_leather"], M["brass"], M["krama_red"], M["krama_white"], M["vn_helmet"]]
    bm = bmesh.new()
    add_box(bm, (0.36, 0.22, 0.48), (0, 0, 0.24), mat_idx=0, bevel=0.032)
    add_box(bm, (0.43, 0.21, 0.14), (0, 0, 0.43), mat_idx=0, bevel=0.028)
    add_box(bm, (0.38, 0.24, 0.055), (0, 0, 0.04), mat_idx=2, bevel=0.006)
    add_box(bm, (0.06, 0.025, 0.048), (0, 0.125, 0.04), mat_idx=3, bevel=0.004)
    for px in (-0.085, 0.0, 0.085):
        add_box(bm, (0.065, 0.055, 0.17), (px, 0.125, 0.22), mat_idx=1, bevel=0.006)
    add_box(bm, (0.048, 0.24, 0.035), (-0.11, 0.0, 0.48), mat_idx=1)
    add_box(bm, (0.048, 0.24, 0.035), (0.11, 0.0, 0.48), mat_idx=1)

    if not is_enemy:
        add_box(bm, (0.28, 0.16, 0.34), (0, -0.185, 0.26), mat_idx=1, bevel=0.024)
        add_cyl(bm, 0.055, 0.055, 0.15, 10, (0.19, -0.02, 0.03), mat_idx=6)
    else:
        for i in range(6):
            ang = math.radians(i * 60)
            add_box(bm, (0.075, 0.065, 0.075), (math.sin(ang)*0.10, math.cos(ang)*0.10, 0.48),
                    rot=(0, 0, -ang), mat_idx=4 if i % 2 == 0 else 5, bevel=0.008)
        for row in range(4):
            for col in range(2):
                mi = 4 if (row + col) % 2 == 0 else 5
                add_box(bm, (0.055, 0.025, 0.058), (-0.028 + col * 0.056, 0.138, 0.42 - row * 0.054), mat_idx=mi, bevel=0.003)
    finish_mesh("Torso", bm, mats_torso, parent=root, location=(0, 0, 0.92))

    # --- HEAD (pivot at neck Z=1.44) ---
    mats_head = [M["skin"], M["hair_dark"], M["vn_helmet"], M["star_red"], M["star_gold"], M["vn_leather"], M["kr_cap"]]
    bm = bmesh.new()
    add_cyl(bm, 0.056, 0.058, 0.10, 12, (0, 0, 0.03), mat_idx=0)
    add_sphere(bm, 0.115, 16, 12, (0, 0.01, 0.15), scale=(0.90, 1.02, 1.12), mat_idx=0)
    add_box(bm, (0.032, 0.04, 0.045), (0, 0.115, 0.14), mat_idx=0, bevel=0.008, smooth=True)
    if not is_enemy:
        add_sphere(bm, 0.145, 18, 10, (0, 0.0, 0.215), scale=(1.02, 1.12, 0.72), mat_idx=2)
        add_cyl(bm, 0.175, 0.142, 0.032, 18, (0, 0.005, 0.205), mat_idx=2)
        add_cyl(bm, 0.148, 0.148, 0.016, 18, (0, 0.005, 0.222), mat_idx=5)
        add_cyl(bm, 0.028, 0.028, 0.014, 14, (0, 0.156, 0.242), rot=(math.radians(78), 0, 0), mat_idx=3)
        add_cyl(bm, 0.016, 0.016, 0.016, 5, (0, 0.161, 0.242), rot=(math.radians(78), 0, 0), mat_idx=4)
    else:
        add_cyl(bm, 0.122, 0.116, 0.095, 16, (0, 0.0, 0.235), mat_idx=6)
        add_box(bm, (0.155, 0.095, 0.016), (0, 0.115, 0.200), rot=(math.radians(12), 0, 0), mat_idx=6, bevel=0.004)
    finish_mesh("Head", bm, mats_head, parent=root, location=(0, 0, 1.44))

    # --- ARMS (Raised tactical rifle-ready pose gripping WeaponMount cleanly!) ---
    # Right Arm (trigger hand reaches forward to X=0.14, Y=0.22, Z=1.16)
    mats_arm = [tunic_m, M["skin"]]
    bm_r = bmesh.new()
    add_sphere(bm_r, 0.068, 12, 8, (0, 0, 0), mat_idx=0)
    add_cyl(bm_r, 0.056, 0.048, 0.26, 12, (0.01, 0.04, -0.11), rot=(math.radians(-22), 0, 0), mat_idx=0)
    add_cyl(bm_r, 0.046, 0.038, 0.26, 12, (-0.04, 0.18, -0.19), rot=(math.radians(-82), 0, math.radians(-18)), mat_idx=0)
    add_box(bm_r, (0.056, 0.072, 0.054), (-0.09, 0.28, -0.20), mat_idx=1, bevel=0.010, smooth=True)
    finish_mesh("ArmR", bm_r, mats_arm, parent=root, location=(0.24, 0, 1.35))

    # Left Arm (support hand reaches across to cradle handguard at X=0.08, Y=0.44, Z=1.18)
    bm_l = bmesh.new()
    add_sphere(bm_l, 0.068, 12, 8, (0, 0, 0), mat_idx=0)
    add_cyl(bm_l, 0.056, 0.048, 0.26, 12, (0.02, 0.08, -0.11), rot=(math.radians(-34), 0, math.radians(12)), mat_idx=0)
    add_cyl(bm_l, 0.046, 0.038, 0.30, 12, (0.16, 0.26, -0.17), rot=(math.radians(-80), 0, math.radians(40)), mat_idx=0)
    add_box(bm_l, (0.056, 0.072, 0.054), (0.31, 0.40, -0.18), mat_idx=1, bevel=0.010, smooth=True)
    finish_mesh("ArmL", bm_l, mats_arm, parent=root, location=(-0.24, 0, 1.35))

    # --- LEGS ---
    for side, sx in (("LegL", -0.11), ("LegR", 0.11)):
        mats_leg = [pants_m, boot_m]
        bm = bmesh.new()
        add_cyl(bm, 0.082, 0.066, 0.44, 12, (0, 0, -0.22), mat_idx=0)
        add_cyl(bm, 0.064, 0.052, 0.40, 12, (0, -0.01, -0.62), mat_idx=0)
        add_box(bm, (0.10, 0.22, 0.10), (0, 0.045, -0.87), mat_idx=1, bevel=0.014)
        finish_mesh(side, bm, mats_leg, parent=root, location=(sx, 0, 0.92))

    # --- WEAPON MOUNT (Aligned directly with both raised hands!) ---
    wmount = bpy.data.objects.new("WeaponMount", None)
    bpy.context.collection.objects.link(wmount)
    wmount.parent = root
    wmount.location = (0.12, 0.30, 1.18)

    export_hierarchy([root], out_path)


def main():
    build_pack1_weapons()
    build_soldier_character(False, os.path.join(CHARS_DIR, "soldier_vn_body.glb"))
    build_soldier_character(True, os.path.join(CHARS_DIR, "enemy_kr_body.glb"))
    print("[BLENDER] Pack 2 Characters (2 GLBs, tactical rifle stance + gritty linear PBR) exported.")


if __name__ == "__main__":
    main()
