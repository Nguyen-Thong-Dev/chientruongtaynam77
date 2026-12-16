"""Blender 5.3 Procedural PBR Asset Builder — Pack 3 (Armored Vehicles) & Pack 4 (16 Tactical/Destructible Env Props).
Uses physically accurate sRGB->Linear gritty military colors, sharp armored hulls, and organic jittered foliage.
"""

import bpy
import bmesh
import math
import os
import random
from mathutils import Vector, Matrix, Euler

ROOT = r"C:\Users\Administrator\.gemini\antigravity\scratch\ChienTruongTayNam77_FPS\assets\models"
VEH_DIR = os.path.join(ROOT, "vehicles")
ENV_DIR = os.path.join(ROOT, "env")
os.makedirs(VEH_DIR, exist_ok=True)
os.makedirs(ENV_DIR, exist_ok=True)


def srgb(r, g, b):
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
        "armor_olive": make_mat("Armor_Olive_Soviet", (0.26, 0.31, 0.19), metallic=0.42, roughness=0.58),
        "armor_dark": make_mat("Armor_Track_Iron", (0.14, 0.14, 0.15), metallic=0.72, roughness=0.64),
        "gunmetal": make_mat("Gunmetal_Heavy", (0.14, 0.15, 0.16), metallic=0.88, roughness=0.38),
        "headlight": make_mat("Vehicle_Headlight", (0.98, 0.92, 0.72), metallic=0.0, roughness=0.2, emission=(1.0, 0.92, 0.68), emission_strength=2.4),
        "burlap": make_mat("Sandbag_Burlap", (0.50, 0.43, 0.30), metallic=0.0, roughness=0.94),
        "burlap_dirty": make_mat("Sandbag_Dirty", (0.37, 0.31, 0.21), metallic=0.0, roughness=0.96),
        "wood_log": make_mat("Timber_Log", (0.31, 0.21, 0.13), metallic=0.0, roughness=0.88),
        "wood_plank": make_mat("Wood_Plank", (0.40, 0.28, 0.16), metallic=0.0, roughness=0.85),
        "wood_dark": make_mat("Wood_Shadow", (0.16, 0.11, 0.07), metallic=0.0, roughness=0.90),
        "thatch": make_mat("Roof_Thatch", (0.52, 0.42, 0.24), metallic=0.0, roughness=0.95),
        "tin_roof": make_mat("Corrugated_Tin", (0.42, 0.43, 0.44), metallic=0.68, roughness=0.52),
        "brick_red": make_mat("Indochina_Brick", (0.52, 0.23, 0.15), metallic=0.0, roughness=0.90),
        "stucco_ochre": make_mat("Colonial_Stucco", (0.64, 0.56, 0.40), metallic=0.0, roughness=0.88),
        "stone_khmer": make_mat("Limestone_Khmer", (0.46, 0.44, 0.39), metallic=0.0, roughness=0.90),
        "stone_moss": make_mat("Limestone_Moss", (0.31, 0.36, 0.26), metallic=0.0, roughness=0.92),
        "earth_mud": make_mat("Earth_Laterite", (0.40, 0.22, 0.13), metallic=0.0, roughness=0.95),
        "charred": make_mat("Charred_Debris", (0.11, 0.10, 0.10), metallic=0.0, roughness=0.96),
        "bark": make_mat("Jungle_Bark", (0.28, 0.21, 0.14), metallic=0.0, roughness=0.94),
        "leaf_jungle": make_mat("Canopy_DeepGreen", (0.17, 0.32, 0.12), metallic=0.0, roughness=0.82),
        "leaf_bright": make_mat("Canopy_SunGreen", (0.24, 0.40, 0.15), metallic=0.0, roughness=0.80),
        "bamboo": make_mat("Bamboo_Stalk", (0.33, 0.45, 0.18), metallic=0.0, roughness=0.55),
        "barrel_red": make_mat("Fuel_Barrel_Red", (0.66, 0.15, 0.11), metallic=0.52, roughness=0.48),
        "hazard_yellow": make_mat("Hazard_Stripe", (0.86, 0.68, 0.12), metallic=0.1, roughness=0.50),
        "crate_olive": make_mat("Ammo_Crate_Olive", (0.26, 0.32, 0.18), metallic=0.0, roughness=0.80),
        "star_red": make_mat("Red_Star", (0.78, 0.13, 0.10), metallic=0.1, roughness=0.40),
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


def add_foliage_cluster(bm, radius, center, scale=(1, 1, 1), mat_idx=0, seed=1):
    """Organic faceted foliage crown (icosphere with subtle vertex jitter) — crisp stylized-realistic jungle silhouette."""
    rng = random.Random(seed)
    m = Matrix.Translation(center) @ Matrix.Diagonal((scale[0], scale[1], scale[2], 1.0))
    ret = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=radius, matrix=m)
    verts = ret["verts"]
    c = Vector(center)
    for v in verts:
        d = v.co - c
        v.co = c + d * rng.uniform(0.82, 1.18)
    for f in {f for v in verts for f in v.link_faces}:
        f.material_index = mat_idx
        f.smooth = False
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


def build_pack3_vehicles():
    M = get_mats()

    # --- 1. T-54 MAIN BATTLE TANK (Sharp armored hull + cast dome turret + 100mm D-10T barrel) ---
    clear_all()
    root = bpy.data.objects.new("T54Root", None)
    bpy.context.collection.objects.link(root)

    mats = [M["armor_olive"], M["armor_dark"], M["gunmetal"], M["headlight"], M["star_red"]]
    bm = bmesh.new()
    # Main armored hull (sharp flat plates!)
    add_box(bm, (2.42, 5.20, 0.88), (0, -0.05, 0.94), mat_idx=0, bevel=0.04)
    # Clean sloped front glacis integrated seamlessly into hull
    add_box(bm, (2.38, 1.15, 0.56), (0, 2.58, 0.88), rot=(math.radians(28), 0, 0), mat_idx=0, bevel=0.03)
    # Engine deck louvre grill
    add_box(bm, (1.85, 1.65, 0.08), (0, -1.68, 1.40), mat_idx=1)
    # Side fenders
    add_box(bm, (0.56, 5.75, 0.12), (-1.44, 0.05, 1.24), mat_idx=0, bevel=0.02)
    add_box(bm, (0.56, 5.75, 0.12), (1.44, 0.05, 1.24), mat_idx=0, bevel=0.02)
    # Tracks + 5 Road Wheels per side
    for sx in (-1.44, 1.44):
        add_box(bm, (0.52, 5.50, 0.84), (sx, 0, 0.54), mat_idx=1, bevel=0.05)
        for wy in (-2.05, -1.02, 0.0, 1.02, 2.05):
            add_cyl(bm, 0.36, 0.36, 0.56, 14, (sx, wy, 0.42), rot=(0, math.radians(90), 0), mat_idx=0)
            add_cyl(bm, 0.15, 0.15, 0.60, 10, (sx, wy, 0.42), rot=(0, math.radians(90), 0), mat_idx=1)
    # Twin rear external fuel drums
    add_cyl(bm, 0.24, 0.24, 0.84, 14, (-0.56, -2.88, 1.26), rot=(0, math.radians(90), 0), mat_idx=0)
    add_cyl(bm, 0.24, 0.24, 0.84, 14, (0.56, -2.88, 1.26), rot=(0, math.radians(90), 0), mat_idx=0)
    # Headlights
    add_cyl(bm, 0.10, 0.10, 0.14, 12, (-0.98, 2.92, 1.32), rot=(math.radians(90), 0, 0), mat_idx=3)
    add_cyl(bm, 0.10, 0.10, 0.14, 12, (0.98, 2.92, 1.32), rot=(math.radians(90), 0, 0), mat_idx=3)
    finish_mesh("Hull", bm, mats, parent=root)

    # Rounded cast-steel dome Turret
    bm = bmesh.new()
    add_sphere(bm, 1.18, 22, 12, (0, 0, 0.26), scale=(1.05, 1.18, 0.64), mat_idx=0, smooth=True)
    add_cyl(bm, 1.16, 1.06, 0.36, 20, (0, 0, 0.18), mat_idx=0, smooth=True)
    add_cyl(bm, 0.34, 0.32, 0.20, 14, (-0.36, -0.20, 0.86), mat_idx=0)
    add_cyl(bm, 0.04, 0.035, 1.05, 10, (-0.36, 0.45, 1.12), rot=(math.radians(90), 0, 0), mat_idx=2)
    add_box(bm, (0.14, 0.32, 0.14), (-0.36, -0.05, 1.12), mat_idx=2)
    add_cyl(bm, 0.18, 0.18, 0.04, 5, (-1.20, 0.10, 0.36), rot=(0, math.radians(90), 0), mat_idx=4, smooth=False)
    add_cyl(bm, 0.18, 0.18, 0.04, 5, (1.20, 0.10, 0.36), rot=(0, math.radians(90), 0), mat_idx=4, smooth=False)
    turret = finish_mesh("Turret", bm, mats, parent=root, location=(0, 0.20, 1.44))

    # 100mm D-10T Cannon
    bm = bmesh.new()
    add_box(bm, (0.48, 0.44, 0.42), (0, 0.0, 0.0), mat_idx=0, bevel=0.04)
    add_cyl(bm, 0.10, 0.078, 4.35, 16, (0, 2.25, 0.0), rot=(math.radians(90), 0, 0), mat_idx=0)
    add_cyl(bm, 0.125, 0.125, 0.65, 16, (0, 3.65, 0.0), rot=(math.radians(90), 0, 0), mat_idx=2)
    finish_mesh("Barrel", bm, mats, parent=turret, location=(0, 1.25, 0.34))

    export_hierarchy([root], os.path.join(VEH_DIR, "tank_t54.glb"))

    # --- 2. M113 APC (Crisp flat-angled aluminum armor hull + shielded .50cal cupola) ---
    clear_all()
    root = bpy.data.objects.new("M113Root", None)
    bpy.context.collection.objects.link(root)

    bm = bmesh.new()
    # Clean boxy armored main hull (flat normals!)
    add_box(bm, (2.34, 4.10, 1.32), (0, -0.25, 1.22), mat_idx=0, bevel=0.04)
    # Sleek flush-sloped front nose plate
    add_box(bm, (2.30, 0.95, 1.08), (0, 1.88, 1.08), rot=(math.radians(34), 0, 0), mat_idx=0, bevel=0.03)
    # Front trim vane, roof hatch & rear ramp
    add_box(bm, (2.05, 0.07, 0.44), (0, 2.38, 1.15), rot=(math.radians(22), 0, 0), mat_idx=1)
    add_box(bm, (1.10, 0.90, 0.08), (0, -0.95, 1.90), mat_idx=1)
    add_box(bm, (1.62, 0.12, 1.16), (0, -2.32, 1.14), mat_idx=1, bevel=0.02)
    for sx in (-1.22, 1.22):
        add_box(bm, (0.42, 4.35, 0.76), (sx, -0.05, 0.48), mat_idx=1, bevel=0.04)
        for wy in (-1.65, -0.82, 0.0, 0.82, 1.65):
            add_cyl(bm, 0.31, 0.31, 0.45, 14, (sx, wy, 0.36), rot=(0, math.radians(90), 0), mat_idx=0)
    add_cyl(bm, 0.08, 0.08, 0.12, 10, (-0.95, 2.24, 1.48), rot=(math.radians(90), 0, 0), mat_idx=3)
    add_cyl(bm, 0.08, 0.08, 0.12, 10, (0.95, 2.24, 1.48), rot=(math.radians(90), 0, 0), mat_idx=3)
    finish_mesh("Hull", bm, mats, parent=root)

    bm = bmesh.new()
    add_cyl(bm, 0.44, 0.44, 0.22, 14, (0, 0, 0.11), mat_idx=0)
    add_box(bm, (0.72, 0.06, 0.56), (0, 0.42, 0.46), mat_idx=0, bevel=0.01)
    add_box(bm, (0.06, 0.44, 0.52), (-0.36, 0.22, 0.44), mat_idx=0)
    add_box(bm, (0.06, 0.44, 0.52), (0.36, 0.22, 0.44), mat_idx=0)
    turret = finish_mesh("Turret", bm, mats, parent=root, location=(0, 0.35, 1.88))

    bm = bmesh.new()
    add_box(bm, (0.14, 0.52, 0.16), (0, 0.10, 0), mat_idx=2)
    add_cyl(bm, 0.032, 0.028, 1.35, 12, (0, 0.95, 0.02), rot=(math.radians(90), 0, 0), mat_idx=2)
    finish_mesh("Barrel", bm, mats, parent=turret, location=(0, 0.45, 0.50))

    export_hierarchy([root], os.path.join(VEH_DIR, "apc_m113.glb"))
    print("[BLENDER] Pack 3 Armored Vehicles (2 GLBs, sharp hull + linear PBR) exported.")


def build_pack4_env():
    M = get_mats()

    # 1. SANDBAG WALL INTACT
    clear_all()
    mats = [M["burlap"], M["burlap_dirty"], M["wood_log"]]
    bm = bmesh.new()
    for row in range(4):
        z = 0.14 + row * 0.26
        count = 4 if row % 2 == 0 else 3
        span = 2.4 if count == 4 else 1.85
        for i in range(count):
            x = -span * 0.5 + (i + 0.5) * (span / count)
            add_sphere(bm, 0.28, 12, 8, (x, 0.0, z), scale=(1.22, 0.72, 0.52), mat_idx=0 if (row + i) % 2 == 0 else 1)
    for sx in (-1.15, 0.0, 1.15):
        add_cyl(bm, 0.045, 0.04, 1.25, 8, (sx, -0.24, 0.62), mat_idx=2)
    export_hierarchy([finish_mesh("SandbagWallIntact", bm, mats)], os.path.join(ENV_DIR, "sandbag_wall_intact.glb"))

    # 2. SANDBAG WALL BREACHED
    clear_all()
    mats = [M["burlap_dirty"], M["earth_mud"], M["wood_log"]]
    bm = bmesh.new()
    add_sphere(bm, 0.30, 10, 6, (-1.05, 0.08, 0.18), scale=(1.3, 0.85, 0.45), mat_idx=0)
    add_sphere(bm, 0.30, 10, 6, (1.02, -0.06, 0.18), scale=(1.25, 0.85, 0.45), mat_idx=0)
    add_sphere(bm, 0.42, 10, 6, (0.0, 0.12, 0.08), scale=(2.4, 1.4, 0.22), mat_idx=1)
    add_cyl(bm, 0.045, 0.038, 0.55, 8, (-1.15, -0.24, 0.26), rot=(math.radians(24), math.radians(-18), 0), mat_idx=2)
    add_cyl(bm, 0.045, 0.038, 0.48, 8, (1.10, -0.22, 0.22), rot=(math.radians(-30), math.radians(15), 0), mat_idx=2)
    export_hierarchy([finish_mesh("SandbagWallBreached", bm, mats)], os.path.join(ENV_DIR, "sandbag_wall_breached.glb"))

    # 3. BRICK COMPOUND WALL INTACT
    clear_all()
    mats = [M["stucco_ochre"], M["brick_red"], M["stone_khmer"], M["stone_moss"]]
    bm = bmesh.new()
    add_box(bm, (3.6, 0.38, 2.05), (0, 0, 1.025), mat_idx=0, bevel=0.02)
    add_box(bm, (1.1, 0.41, 0.85), (-0.4, 0, 0.55), mat_idx=1, bevel=0.015)
    add_box(bm, (0.8, 0.41, 0.65), (0.85, 0, 1.35), mat_idx=1, bevel=0.015)
    add_box(bm, (3.62, 0.40, 0.28), (0, 0, 0.14), mat_idx=3)
    add_box(bm, (0.52, 0.52, 2.35), (-1.75, 0, 1.175), mat_idx=2, bevel=0.025)
    add_box(bm, (0.52, 0.52, 2.35), (1.75, 0, 1.175), mat_idx=2, bevel=0.025)
    add_box(bm, (3.72, 0.48, 0.14), (0, 0, 2.12), mat_idx=2, bevel=0.02)
    export_hierarchy([finish_mesh("BrickWallIntact", bm, mats)], os.path.join(ENV_DIR, "brick_wall_intact.glb"))

    # 4. BRICK COMPOUND WALL BREACHED
    clear_all()
    mats = [M["stucco_ochre"], M["brick_red"], M["stone_khmer"], M["charred"]]
    bm = bmesh.new()
    add_box(bm, (0.52, 0.52, 2.20), (-1.75, 0, 1.10), mat_idx=2, bevel=0.025)
    add_box(bm, (0.55, 0.38, 1.45), (-1.28, 0, 0.72), mat_idx=0, bevel=0.02)
    add_box(bm, (0.52, 0.52, 2.05), (1.75, 0, 1.02), mat_idx=2, bevel=0.025)
    add_box(bm, (0.50, 0.38, 1.25), (1.28, 0, 0.62), mat_idx=1, bevel=0.02)
    rng = random.Random(301)
    for _ in range(14):
        rx = rng.uniform(-1.1, 1.1)
        ry = rng.uniform(-0.75, 0.75)
        add_box(bm, (rng.uniform(0.18, 0.42), rng.uniform(0.18, 0.36), rng.uniform(0.10, 0.24)),
                (rx, ry, 0.10), rot=(rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), rng.uniform(0, 3.1)),
                mat_idx=1 if rng.random() > 0.3 else 3)
    export_hierarchy([finish_mesh("BrickWallBreached", bm, mats)], os.path.join(ENV_DIR, "brick_wall_breached.glb"))

    # 5. BUNKER LOG INTACT
    clear_all()
    mats = [M["wood_log"], M["earth_mud"], M["burlap"], M["charred"]]
    bm = bmesh.new()
    add_box(bm, (4.8, 3.8, 0.95), (0, 0, 0.48), mat_idx=1, bevel=0.18)
    add_box(bm, (4.3, 0.55, 1.55), (0, -1.55, 1.25), mat_idx=0, bevel=0.04)
    add_box(bm, (0.55, 3.2, 1.55), (-1.95, 0, 1.25), mat_idx=0, bevel=0.04)
    add_box(bm, (0.55, 3.2, 1.55), (1.95, 0, 1.25), mat_idx=0, bevel=0.04)
    add_box(bm, (1.25, 0.55, 1.55), (-1.35, 1.48, 1.25), mat_idx=0, bevel=0.04)
    add_box(bm, (1.25, 0.55, 1.55), (1.35, 1.48, 1.25), mat_idx=0, bevel=0.04)
    add_box(bm, (2.2, 0.3, 0.85), (0, 0.6, 1.35), mat_idx=3)
    for i in range(7):
        add_cyl(bm, 0.24, 0.24, 4.9, 10, (0, -1.6 + i * 0.54, 2.15), rot=(0, math.radians(90), 0), mat_idx=0)
    add_box(bm, (4.6, 3.6, 0.42), (0, 0, 2.48), mat_idx=2, bevel=0.14)
    export_hierarchy([finish_mesh("BunkerLogIntact", bm, mats)], os.path.join(ENV_DIR, "bunker_log.glb"))

    # 6. BUNKER LOG BREACHED
    clear_all()
    mats = [M["wood_log"], M["earth_mud"], M["charred"], M["burlap_dirty"]]
    bm = bmesh.new()
    add_box(bm, (4.8, 3.8, 0.60), (0, 0, 0.30), mat_idx=1, bevel=0.18)
    add_cyl(bm, 1.45, 1.2, 0.22, 14, (0, 0.2, 0.56), mat_idx=2)
    add_cyl(bm, 0.22, 0.20, 3.8, 10, (-0.8, 0.2, 0.92), rot=(math.radians(22), math.radians(74), math.radians(18)), mat_idx=0)
    add_cyl(bm, 0.22, 0.20, 3.4, 10, (0.9, -0.3, 0.88), rot=(math.radians(-18), math.radians(68), math.radians(-26)), mat_idx=0)
    add_box(bm, (1.1, 0.6, 0.85), (-1.7, -1.2, 0.72), mat_idx=3, bevel=0.08)
    export_hierarchy([finish_mesh("BunkerLogBreached", bm, mats)], os.path.join(ENV_DIR, "bunker_log_breached.glb"))

    # 7. BORDER WOODEN WATCHTOWER
    clear_all()
    mats = [M["wood_log"], M["wood_plank"], M["burlap"], M["tin_roof"]]
    bm = bmesh.new()
    for sx in (-1.2, 1.2):
        for sy in (-1.2, 1.2):
            add_cyl(bm, 0.13, 0.11, 5.6, 10, (sx, sy, 2.8), mat_idx=0)
    for bz in (1.4, 2.8):
        add_box(bm, (2.55, 0.12, 0.12), (0, -1.2, bz), mat_idx=1)
        add_box(bm, (2.55, 0.12, 0.12), (0, 1.2, bz), mat_idx=1)
        add_box(bm, (0.12, 2.55, 0.12), (-1.2, 0, bz), mat_idx=1)
        add_box(bm, (0.12, 2.55, 0.12), (1.2, 0, bz), mat_idx=1)
    add_box(bm, (2.95, 2.95, 0.18), (0, 0, 3.62), mat_idx=1)
    add_box(bm, (2.95, 0.34, 0.88), (0, 1.32, 4.12), mat_idx=2, bevel=0.04)
    add_box(bm, (2.95, 0.34, 0.88), (0, -1.32, 4.12), mat_idx=2, bevel=0.04)
    add_box(bm, (0.34, 2.40, 0.88), (-1.32, 0, 4.12), mat_idx=2, bevel=0.04)
    add_box(bm, (0.34, 2.40, 0.88), (1.32, 0, 4.12), mat_idx=2, bevel=0.04)
    add_box(bm, (3.4, 3.4, 0.12), (0, 0, 5.65), rot=(math.radians(8), 0, 0), mat_idx=3)
    export_hierarchy([finish_mesh("WatchtowerWood", bm, mats)], os.path.join(ENV_DIR, "watchtower_wood.glb"))

    # 8. STILT HOUSE (With dark door/window shutters & timber rafters!)
    clear_all()
    mats = [M["wood_log"], M["wood_plank"], M["thatch"], M["wood_dark"]]
    bm = bmesh.new()
    for sx in (-2.6, 0.0, 2.6):
        for sy in (-1.9, 1.9):
            add_cyl(bm, 0.14, 0.13, 1.65, 8, (sx, sy, 0.82), mat_idx=0)
    add_box(bm, (5.8, 4.3, 0.18), (0, 0, 1.66), mat_idx=1)
    add_box(bm, (5.2, 3.7, 2.15), (0, 0, 2.80), mat_idx=1, bevel=0.02)
    # Dark door & shuttered windows for realistic architectural detail
    add_box(bm, (1.05, 0.12, 1.75), (0.0, 1.84, 2.62), mat_idx=3)
    add_box(bm, (0.95, 0.12, 0.85), (-1.6, 1.84, 2.95), mat_idx=3)
    add_box(bm, (0.95, 0.12, 0.85), (1.6, 1.84, 2.95), mat_idx=3)
    add_box(bm, (0.95, 0.12, 0.85), (-1.4, -1.84, 2.95), mat_idx=3)
    add_box(bm, (0.95, 0.12, 0.85), (1.4, -1.84, 2.95), mat_idx=3)
    # Pitched thatch roof
    add_box(bm, (6.4, 2.65, 0.24), (0, -1.12, 4.35), rot=(math.radians(28), 0, 0), mat_idx=2, bevel=0.03)
    add_box(bm, (6.4, 2.65, 0.24), (0, 1.12, 4.35), rot=(math.radians(-28), 0, 0), mat_idx=2, bevel=0.03)
    add_box(bm, (6.5, 0.28, 0.28), (0, 0, 4.98), mat_idx=0)
    add_box(bm, (1.1, 1.9, 0.16), (0, 2.75, 0.88), rot=(math.radians(-40), 0, 0), mat_idx=0)
    export_hierarchy([finish_mesh("StiltHouse", bm, mats)], os.path.join(ENV_DIR, "stilt_house.glb"))

    # 9. KHMER / AN GIANG PAGODA GATE
    clear_all()
    mats = [M["stone_khmer"], M["stone_moss"], M["stucco_ochre"]]
    bm = bmesh.new()
    for sx in (-2.25, 2.25):
        add_box(bm, (1.25, 1.25, 0.65), (sx, 0, 0.32), mat_idx=0, bevel=0.04)
        add_box(bm, (0.95, 0.95, 3.35), (sx, 0, 2.15), mat_idx=0, bevel=0.03)
        add_box(bm, (1.18, 1.18, 0.35), (sx, 0, 3.85), mat_idx=1, bevel=0.025)
    add_box(bm, (6.2, 1.35, 0.72), (0, 0, 4.25), mat_idx=0, bevel=0.05)
    add_box(bm, (4.8, 1.15, 0.62), (0, 0, 4.92), mat_idx=1, bevel=0.04)
    add_box(bm, (3.1, 0.95, 0.56), (0, 0, 5.50), mat_idx=2, bevel=0.03)
    add_cyl(bm, 0.55, 0.08, 1.15, 8, (0, 0, 6.32), mat_idx=0, smooth=False)
    export_hierarchy([finish_mesh("PagodaGate", bm, mats)], os.path.join(ENV_DIR, "pagoda_gate.glb"))

    # 10. DIPTEROCARP JUNGLE TREE (Organic jagged icosphere foliage + deep rainforest greens!)
    clear_all()
    mats = [M["bark"], M["leaf_jungle"], M["leaf_bright"]]
    bm = bmesh.new()
    add_cyl(bm, 0.52, 0.24, 6.8, 8, (0, 0, 3.4), mat_idx=0)
    for ang in (0, 120, 240):
        rad = math.radians(ang)
        add_box(bm, (0.28, 0.95, 1.35), (math.sin(rad)*0.45, math.cos(rad)*0.45, 0.62), rot=(math.radians(22), 0, -rad), mat_idx=0)
    canopy = [
        (0, 0, 7.8, 2.8, 0.62, 1, 11),
        (-1.8, 0.9, 6.9, 2.2, 0.58, 2, 12),
        (1.8, -0.7, 7.1, 2.3, 0.60, 1, 13),
        (0.2, 1.6, 6.7, 2.0, 0.58, 2, 14),
        (0.0, 0.0, 9.2, 2.0, 0.62, 2, 15),
    ]
    for cx, cy, cz, r, zsc, mi, sd in canopy:
        add_foliage_cluster(bm, r, (cx, cy, cz), scale=(1.0, 1.0, zsc), mat_idx=mi, seed=sd)
    export_hierarchy([finish_mesh("TreeDipterocarp", bm, mats)], os.path.join(ENV_DIR, "tree_dipterocarp.glb"))

    # 11. TROPICAL SUGAR PALM
    clear_all()
    mats = [M["bark"], M["leaf_jungle"], M["leaf_bright"]]
    bm = bmesh.new()
    for seg in range(5):
        z = 0.85 + seg * 1.65
        lean = seg * 0.10
        add_cyl(bm, 0.26 - seg*0.025, 0.23 - seg*0.025, 1.72, 8, (lean, 0, z), rot=(0, math.radians(3.5), 0), mat_idx=0)
    top_x, top_z = 0.45, 8.85
    for i in range(10):
        ang = math.radians(i * 36)
        fx = top_x + math.sin(ang) * 1.45
        fy = math.cos(ang) * 1.45
        add_box(bm, (0.48, 2.75, 0.08), (fx, fy, top_z + 0.15), rot=(math.radians(-26), 0, -ang), mat_idx=1 if i % 2 == 0 else 2)
    export_hierarchy([finish_mesh("TreePalm", bm, mats)], os.path.join(ENV_DIR, "tree_palm.glb"))

    # 12. BAMBOO CLUSTER
    clear_all()
    mats = [M["bamboo"], M["leaf_bright"]]
    bm = bmesh.new()
    stalks = [(-0.45, -0.25, 5.4, 6, 21), (0.35, -0.35, 6.0, -5, 22), (0.0, 0.35, 5.7, 4, 23), (-0.25, 0.45, 4.9, -7, 24), (0.50, 0.25, 5.2, 8, 25)]
    for sx, sy, h, tilt, sd in stalks:
        add_cyl(bm, 0.065, 0.045, h, 7, (sx, sy, h * 0.5), rot=(math.radians(tilt), math.radians(tilt*0.5), 0), mat_idx=0)
        add_foliage_cluster(bm, 0.92, (sx * 1.3, sy * 1.3, h - 0.3), scale=(1.1, 1.1, 0.55), mat_idx=1, seed=sd)
    export_hierarchy([finish_mesh("BambooCluster", bm, mats)], os.path.join(ENV_DIR, "bamboo_cluster.glb"))

    # 13. AMMO CRATE
    clear_all()
    mats = [M["crate_olive"], M["armor_dark"], M["hazard_yellow"]]
    bm = bmesh.new()
    add_box(bm, (0.92, 0.54, 0.46), (0, 0, 0.23), mat_idx=0, bevel=0.015)
    add_box(bm, (0.96, 0.58, 0.08), (0, 0, 0.44), mat_idx=0, bevel=0.01)
    add_box(bm, (0.08, 0.59, 0.48), (-0.30, 0, 0.24), mat_idx=1)
    add_box(bm, (0.08, 0.59, 0.48), (0.30, 0, 0.24), mat_idx=1)
    add_box(bm, (0.38, 0.56, 0.08), (0, 0, 0.24), mat_idx=2)
    export_hierarchy([finish_mesh("CrateAmmo", bm, mats)], os.path.join(ENV_DIR, "crate_ammo.glb"))

    # 14. EXPLOSIVE FUEL BARREL
    clear_all()
    mats = [M["barrel_red"], M["hazard_yellow"], M["armor_dark"]]
    bm = bmesh.new()
    add_cyl(bm, 0.30, 0.30, 0.94, 16, (0, 0, 0.47), mat_idx=0)
    add_cyl(bm, 0.315, 0.315, 0.05, 16, (0, 0, 0.30), mat_idx=2)
    add_cyl(bm, 0.315, 0.315, 0.05, 16, (0, 0, 0.64), mat_idx=2)
    add_cyl(bm, 0.306, 0.306, 0.14, 16, (0, 0, 0.47), mat_idx=1)
    export_hierarchy([finish_mesh("FuelBarrel", bm, mats)], os.path.join(ENV_DIR, "fuel_barrel.glb"))

    # 15. 82mm MORTAR EMPLACEMENT
    clear_all()
    mats = [M["gunmetal"], M["crate_olive"], M["armor_dark"]]
    bm = bmesh.new()
    add_cyl(bm, 0.36, 0.32, 0.08, 12, (0, -0.35, 0.04), mat_idx=2)
    add_cyl(bm, 0.055, 0.055, 1.32, 14, (0, 0.05, 0.62), rot=(math.radians(-32), 0, 0), mat_idx=0)
    add_cyl(bm, 0.025, 0.022, 0.95, 8, (-0.30, 0.36, 0.44), rot=(math.radians(10), math.radians(-22), 0), mat_idx=2)
    add_cyl(bm, 0.025, 0.022, 0.95, 8, (0.30, 0.36, 0.44), rot=(math.radians(10), math.radians(22), 0), mat_idx=2)
    add_box(bm, (0.68, 0.40, 0.32), (0.78, -0.15, 0.16), mat_idx=1, bevel=0.015)
    export_hierarchy([finish_mesh("Mortar82mm", bm, mats)], os.path.join(ENV_DIR, "mortar_82mm.glb"))

    # 16. DShK 12.7mm HEAVY MACHINE GUN NEST
    clear_all()
    mats = [M["burlap"], M["burlap_dirty"], M["gunmetal"], M["crate_olive"]]
    bm = bmesh.new()
    for i in range(7):
        ang = math.radians(-75 + i * 25)
        cx, cy = math.sin(ang) * 1.15, math.cos(ang) * 1.15
        for rz in (0.18, 0.46, 0.74):
            add_sphere(bm, 0.25, 10, 6, (cx, cy, rz), scale=(1.2, 0.72, 0.56), mat_idx=0 if (i + int(rz*4)) % 2 == 0 else 1)
    add_cyl(bm, 0.032, 0.028, 1.15, 8, (0, 0.42, 0.56), rot=(math.radians(12), 0, 0), mat_idx=2)
    add_cyl(bm, 0.032, 0.028, 1.15, 8, (-0.42, -0.25, 0.56), rot=(math.radians(-14), math.radians(-20), 0), mat_idx=2)
    add_cyl(bm, 0.032, 0.028, 1.15, 8, (0.42, -0.25, 0.56), rot=(math.radians(-14), math.radians(20), 0), mat_idx=2)
    add_box(bm, (0.18, 0.58, 0.18), (0, 0.15, 1.18), mat_idx=2, bevel=0.015)
    add_cyl(bm, 0.034, 0.028, 1.18, 12, (0, 0.98, 1.20), rot=(math.radians(90), 0, 0), mat_idx=2)
    add_box(bm, (0.09, 0.14, 0.09), (0, 1.58, 1.20), mat_idx=2)
    add_box(bm, (0.28, 0.22, 0.26), (-0.24, 0.20, 1.14), mat_idx=3)
    export_hierarchy([finish_mesh("DShKNest", bm, mats)], os.path.join(ENV_DIR, "dshk_nest.glb"))

    print("[BLENDER] Pack 4 Environment (16 GLBs, gritty linear PBR + organic foliage) exported.")


def main():
    build_pack3_vehicles()
    build_pack4_env()


if __name__ == "__main__":
    main()
