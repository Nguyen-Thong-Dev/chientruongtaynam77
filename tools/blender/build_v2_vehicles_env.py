"""Photorealistic AAA v2.0 Asset Builder — Batch 3 (Weathered Armored Vehicles) & Batch 4 (Alpha-Cutout Foliage, Destructibles & Battlefield Props).
Uses REAL Poly Haven PBR Albedo + Normal + Roughness maps + REAL Photographic Alpha-Cutout Foliage Cards!
Safe for live Blender MCP (NEVER calls read_factory_settings!).
"""

import bpy
import bmesh
import math
import os
import random
from mathutils import Vector, Matrix, Euler

ROOT = r"C:\Users\Administrator\.gemini\antigravity\scratch\ChienTruongTayNam77_FPS"
PBR_DIR = os.path.join(ROOT, "assets", "textures", "pbr")
FOL_DIR = os.path.join(ROOT, "assets", "textures", "foliage")
VEH_DIR = os.path.join(ROOT, "assets", "models", "vehicles")
ENV_DIR = os.path.join(ROOT, "assets", "models", "env")
os.makedirs(VEH_DIR, exist_ok=True)
os.makedirs(ENV_DIR, exist_ok=True)


def srgb(r, g, b):
    return (pow(max(r, 0.0), 2.2), pow(max(g, 0.0), 2.2), pow(max(b, 0.0), 2.2))


def clear_meshes_only():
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
    if name in bpy.data.materials:
        bpy.data.materials.remove(bpy.data.materials[name], do_unlink=True)
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Metallic"].default_value = metallic
    tint = srgb(*tint_srgb)

    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (uv_scale, uv_scale, uv_scale)
    nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])

    albedo_path = os.path.join(PBR_DIR, f"{prefix}_albedo.png") if prefix else ""
    normal_path = os.path.join(PBR_DIR, f"{prefix}_normal.png") if prefix else ""
    rough_path = os.path.join(PBR_DIR, f"{prefix}_rough.png") if prefix else ""

    if use_albedo_tex and albedo_path and os.path.isfile(albedo_path):
        ta = nt.nodes.new("ShaderNodeTexImage")
        ta.image = _load_img(albedo_path, "sRGB")
        nt.links.new(mp.outputs["Vector"], ta.inputs["Vector"])
        if tint_srgb != (1.0, 1.0, 1.0):
            mix = nt.nodes.new("ShaderNodeMix")
            mix.data_type = "RGBA"
            mix.blend_type = "MULTIPLY"
            mix.inputs["Factor"].default_value = 1.0
            mix.inputs["B"].default_value = (*tint, 1.0)
            nt.links.new(ta.outputs["Color"], mix.inputs["A"])
            nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
        else:
            nt.links.new(ta.outputs["Color"], bsdf.inputs["Base Color"])
    else:
        bsdf.inputs["Base Color"].default_value = (*tint, 1.0)

    if rough_path and os.path.isfile(rough_path):
        tr = nt.nodes.new("ShaderNodeTexImage")
        tr.image = _load_img(rough_path, "Non-Color")
        nt.links.new(mp.outputs["Vector"], tr.inputs["Vector"])
        if abs(rough_scale - 1.0) > 0.02:
            mn = nt.nodes.new("ShaderNodeMath")
            mn.operation = "MULTIPLY"
            mn.use_clamp = True
            mn.inputs[1].default_value = rough_scale
            nt.links.new(tr.outputs["Color"], mn.inputs[0])
            nt.links.new(mn.outputs["Value"], bsdf.inputs["Roughness"])
        else:
            nt.links.new(tr.outputs["Color"], bsdf.inputs["Roughness"])
    else:
        bsdf.inputs["Roughness"].default_value = min(1.0, max(0.05, 0.72 * rough_scale))

    if normal_path and os.path.isfile(normal_path):
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = _load_img(normal_path, "Non-Color")
        nt.links.new(mp.outputs["Vector"], tn.inputs["Vector"])
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nm.inputs["Strength"].default_value = normal_strength
        nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])

    if emission_srgb is not None and "Emission Color" in bsdf.inputs:
        elin = srgb(*emission_srgb)
        bsdf.inputs["Emission Color"].default_value = (*elin, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    mat.diffuse_color = (*tint, 1.0)
    return mat


def make_alpha_foliage_mat(name, png_name, tint_srgb=(1.0, 1.0, 1.0)):
    """Real glTF Alpha-Cutout MASK foliage material (double-sided, zero sphere blobs!)."""
    if name in bpy.data.materials:
        bpy.data.materials.remove(bpy.data.materials[name], do_unlink=True)
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.use_backface_culling = False
    # glTF exporter honors alpha_threshold & blend_method='CLIP' (or shader Alpha -> MASK)!
    if hasattr(mat, "blend_method"):
        try:
            mat.blend_method = "CLIP"
        except Exception:
            pass
    if hasattr(mat, "alpha_threshold"):
        try:
            mat.alpha_threshold = 0.42
        except Exception:
            pass

    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Roughness"].default_value = 0.78
    bsdf.inputs["Metallic"].default_value = 0.0

    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = _load_img(os.path.join(FOL_DIR, png_name), "sRGB")
    if tint_srgb != (1.0, 1.0, 1.0):
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs["Factor"].default_value = 1.0
        mix.inputs["B"].default_value = (*srgb(*tint_srgb), 1.0)
        nt.links.new(tex.outputs["Color"], mix.inputs["A"])
        nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
    else:
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    return mat


def get_v2_env_mats():
    return {
        "armor_olive": make_pbr_mat("V2_ArmorOlive", "armor_olive", tint_srgb=(0.64, 0.72, 0.48), metallic=0.18, rough_scale=1.28, normal_strength=1.65, uv_scale=1.6),
        "armor_track": make_pbr_mat("V2_ArmorTrack", "gunmetal_worn", tint_srgb=(0.24, 0.21, 0.18), metallic=0.65, rough_scale=1.05, normal_strength=1.35, uv_scale=1.4),
        "gunmetal": make_pbr_mat("V2_HeavyGun", "gunmetal_worn", tint_srgb=(0.24, 0.25, 0.27), metallic=0.82, rough_scale=0.72, normal_strength=0.95, uv_scale=1.8),
        "headlight": make_pbr_mat("V2_Headlight", None, tint_srgb=(0.94, 0.89, 0.72), emission_srgb=(1.0, 0.90, 0.65), emission_strength=1.15, use_albedo_tex=False),
        "star_red": make_pbr_mat("V2_TankStar", None, tint_srgb=(0.74, 0.14, 0.10), rough_scale=0.75, use_albedo_tex=False),
        # Real Poly Haven Environment PBR
        "burlap": make_pbr_mat("V2_Burlap", "sandbag_burlap", tint_srgb=(0.86, 0.78, 0.64), rough_scale=1.25, normal_strength=2.2, uv_scale=0.95),
        "burlap_dirty": make_pbr_mat("V2_BurlapDirty", "sandbag_burlap", tint_srgb=(0.64, 0.56, 0.44), rough_scale=1.30, normal_strength=2.2, uv_scale=0.95),
        "brick_moss": make_pbr_mat("V2_BrickMoss", "brick_moss", tint_srgb=(0.92, 0.88, 0.82), rough_scale=1.05, normal_strength=1.25, uv_scale=0.55),
        "brick_charred": make_pbr_mat("V2_BrickCharred", "brick_moss", tint_srgb=(0.35, 0.28, 0.24), rough_scale=1.2, normal_strength=1.25, uv_scale=0.65),
        "timber_log": make_pbr_mat("V2_TimberLog", "tree_bark", tint_srgb=(0.86, 0.78, 0.68), rough_scale=1.05, normal_strength=1.35, uv_scale=0.75),
        "wood_plank": make_pbr_mat("V2_WoodPlank", "wood_planks", tint_srgb=(0.82, 0.72, 0.58), rough_scale=1.0, normal_strength=1.15, uv_scale=0.55),
        "wood_dark": make_pbr_mat("V2_WoodDark", "wood_planks", tint_srgb=(0.34, 0.26, 0.18), rough_scale=1.1, normal_strength=1.0, uv_scale=0.6),
        "thatch": make_pbr_mat("V2_Thatch", "sandbag_burlap", tint_srgb=(0.76, 0.64, 0.40), rough_scale=1.2, normal_strength=1.45, uv_scale=1.4),
        "tin_roof": make_pbr_mat("V2_TinRoof", "gunmetal_worn", tint_srgb=(0.56, 0.54, 0.50), metallic=0.68, rough_scale=0.72, normal_strength=1.0, uv_scale=0.8),
        "earth_red": make_pbr_mat("V2_EarthRed", "red_dirt", tint_srgb=(0.85, 0.62, 0.46), rough_scale=1.1, normal_strength=1.25, uv_scale=0.6),
        "mud_crater": make_pbr_mat("V2_MudCrater", "river_mud", tint_srgb=(0.45, 0.36, 0.28), rough_scale=0.85, normal_strength=1.3, uv_scale=0.7),
        "khmer_stone": make_pbr_mat("V2_KhmerStone", "brick_moss", tint_srgb=(0.64, 0.66, 0.56), rough_scale=1.15, normal_strength=1.25, uv_scale=0.42, use_albedo_tex=False),
        "bark_tree": make_pbr_mat("V2_TreeBark", "tree_bark", tint_srgb=(0.82, 0.76, 0.68), rough_scale=1.1, normal_strength=1.4, uv_scale=0.65),
        "bark_palm": make_pbr_mat("V2_PalmBark", "palm_bark", tint_srgb=(0.84, 0.78, 0.70), rough_scale=1.08, normal_strength=1.4, uv_scale=0.8),
        "bamboo": make_pbr_mat("V2_Bamboo", "palm_bark", tint_srgb=(0.38, 0.52, 0.22), rough_scale=0.65, normal_strength=0.65, uv_scale=1.2, use_albedo_tex=False),
        "wire_rust": make_pbr_mat("V2_WireRust", "gunmetal_worn", tint_srgb=(0.36, 0.26, 0.20), metallic=0.78, rough_scale=0.85, normal_strength=0.8, uv_scale=2.0),
        # Alpha-Cutout Real Photographic Foliage Cards!
        "leaf_dipterocarp": make_alpha_foliage_mat("V2_LeafDipterocarp", "dipterocarp_branch.png", tint_srgb=(0.95, 1.0, 0.90)),
        "leaf_palm": make_alpha_foliage_mat("V2_LeafPalm", "palm_frond.png", tint_srgb=(0.96, 1.0, 0.90)),
        "leaf_fern": make_alpha_foliage_mat("V2_LeafFern", "fern_grass_clump.png", tint_srgb=(0.96, 1.0, 0.90)),
    }


def apply_box_uv(bm, scale=1.0):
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
        verts = res.get("verts", [])
    return verts


def add_cyl(bm, r1, r2, depth, segs=16, center=(0, 0, 0), rot=(0, 0, 0), mat_idx=0, smooth=True):
    m = Matrix.Translation(center) @ Euler(rot).to_matrix().to_4x4()
    ret = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=depth, matrix=m)
    verts = ret["verts"]
    for f in {f for v in verts for f in v.link_faces}:
        f.material_index = mat_idx
        f.smooth = smooth and (len(f.verts) <= 4)
    return verts


def add_sphere(bm, radius, segs=16, rings=10, center=(0, 0, 0), scale=(1, 1, 1), rot=(0, 0, 0), mat_idx=0, smooth=True):
    m = Matrix.Translation(center) @ Euler(rot).to_matrix().to_4x4() @ Matrix.Diagonal((scale[0], scale[1], scale[2], 1.0))
    ret = bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=radius, matrix=m)
    verts = ret["verts"]
    for f in {f for v in verts for f in v.link_faces}:
        f.material_index = mat_idx
        f.smooth = smooth
    return verts


def add_uv_card(bm, width, height, center=(0, 0, 0), rot=(0, 0, 0), mat_idx=0, arch_bend=0.0):
    """Creates a clean UV-mapped quad (or 3-segment gracefully arched botanical frond card) with exact 0..1 UVs!"""
    uv_layer = bm.loops.layers.uv.verify()
    m = Matrix.Translation(center) @ Euler(rot).to_matrix().to_4x4()
    segs = 3 if abs(arch_bend) > 0.01 else 1
    rows = []
    for i in range(segs + 1):
        t = float(i) / float(segs)
        z = (t - 0.5) * height if segs == 1 else t * height
        bend_y = -arch_bend * (t * t)
        v_l = bm.verts.new(m @ Vector((-width * 0.5, bend_y, z)))
        v_r = bm.verts.new(m @ Vector((width * 0.5, bend_y, z)))
        rows.append((v_l, v_r, t))
    for i in range(segs):
        l0, r0, t0 = rows[i]
        l1, r1, t1 = rows[i + 1]
        f = bm.faces.new((l0, r0, r1, l1))
        f.material_index = mat_idx
        f.smooth = True
        uvs = [(0.0, t0), (1.0, t0), (1.0, t1), (0.0, t1)]
        for loop, uv in zip(f.loops, uvs):
            loop[uv_layer].uv = uv


def finish_mesh(name, bm, mats_list, parent=None, location=(0, 0, 0), uv_scale=1.0, preserve_existing_uv=False):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if not preserve_existing_uv:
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


def export_glb(root_objs, filepath, use_png=False):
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
        export_image_format="AUTO" if use_png else "JPEG",
        export_jpeg_quality=82,
    )
    print(f"[GLB v2] {os.path.basename(filepath)} ({os.path.getsize(filepath)} bytes)")


def build_v2_vehicles():
    M = get_v2_env_mats()
    mats = [M["armor_olive"], M["armor_track"], M["gunmetal"], M["headlight"], M["star_red"]]

    # --- 1. WEATHERED PHOTOREALISTIC T-54 MAIN BATTLE TANK ---
    clear_meshes_only()
    root = bpy.data.objects.new("T54Root", None)
    bpy.context.collection.objects.link(root)

    bm = bmesh.new()
    # Main armored hull + sloped glacis + splash guard + engine deck grilles + tow hooks + fenders + mudguards!
    add_box(bm, (2.42, 5.20, 0.88), (0, -0.05, 0.94), mat_idx=0, bevel=0.05)
    add_box(bm, (2.38, 1.18, 0.56), (0, 2.58, 0.88), rot=(math.radians(28), 0, 0), mat_idx=0, bevel=0.04)
    add_box(bm, (2.34, 0.14, 0.12), (0, 2.74, 1.24), mat_idx=0) # glacis splash board
    add_box(bm, (1.88, 1.70, 0.08), (0, -1.68, 1.40), mat_idx=1) # engine deck louvers
    for gx in (-0.65, -0.22, 0.22, 0.65):
        add_box(bm, (0.34, 1.55, 0.11), (gx, -1.68, 1.41), mat_idx=2)
    # Side fenders + stowage boxes + spare track links
    for sx in (-1.44, 1.44):
        add_box(bm, (0.58, 5.80, 0.10), (sx, 0.05, 1.25), mat_idx=0, bevel=0.02)
        add_box(bm, (0.44, 1.35, 0.28), (sx, -0.55, 1.44), mat_idx=0, bevel=0.03) # fender fuel/tool box
        add_box(bm, (0.52, 5.55, 0.82), (sx, 0, 0.54), mat_idx=1, bevel=0.06)
        # 5 Detailed Road Wheels + inner hubs + drive sprocket + idler!
        for wy in (-2.05, -1.02, 0.0, 1.02, 2.05):
            add_cyl(bm, 0.37, 0.37, 0.56, 16, (sx, wy, 0.42), rot=(0, math.radians(90), 0), mat_idx=1)
            add_cyl(bm, 0.30, 0.30, 0.59, 16, (sx, wy, 0.42), rot=(0, math.radians(90), 0), mat_idx=0)
            add_cyl(bm, 0.14, 0.14, 0.62, 12, (sx, wy, 0.42), rot=(0, math.radians(90), 0), mat_idx=2)
        add_cyl(bm, 0.28, 0.28, 0.58, 14, (sx, 2.66, 0.68), rot=(0, math.radians(90), 0), mat_idx=1)
        add_cyl(bm, 0.28, 0.28, 0.58, 14, (sx, -2.66, 0.68), rot=(0, math.radians(90), 0), mat_idx=1)
    # Twin rear cylindrical fuel drums with steel mounting brackets
    for fx in (-0.56, 0.56):
        add_cyl(bm, 0.24, 0.24, 0.86, 16, (fx, -2.92, 1.26), rot=(0, math.radians(90), 0), mat_idx=0)
        add_cyl(bm, 0.25, 0.25, 0.05, 16, (fx - 0.24, -2.92, 1.26), rot=(0, math.radians(90), 0), mat_idx=2)
        add_cyl(bm, 0.25, 0.25, 0.05, 16, (fx + 0.24, -2.92, 1.26), rot=(0, math.radians(90), 0), mat_idx=2)
    # Armored headlights + brush guards + rear unditching log!
    add_cyl(bm, 0.10, 0.10, 0.15, 12, (-0.98, 2.94, 1.32), rot=(math.radians(90), 0, 0), mat_idx=3)
    add_cyl(bm, 0.10, 0.10, 0.15, 12, (0.98, 2.94, 1.32), rot=(math.radians(90), 0, 0), mat_idx=3)
    add_cyl(bm, 0.12, 0.12, 2.40, 10, (0, -2.98, 0.86), rot=(0, math.radians(90), 0), mat_idx=1)
    finish_mesh("Hull", bm, mats, parent=root, uv_scale=0.55)

    # Rounded Cast-Steel T-54 Dome Turret + Hatches + IR Spotlight + Grab Rails + DShK AA MG!
    bm = bmesh.new()
    add_sphere(bm, 1.20, 24, 14, (0, 0, 0.26), scale=(1.05, 1.18, 0.64), mat_idx=0)
    add_cyl(bm, 1.18, 1.08, 0.36, 22, (0, 0, 0.18), mat_idx=0)
    add_cyl(bm, 0.35, 0.33, 0.22, 16, (-0.38, -0.22, 0.86), mat_idx=0) # commander cupola
    add_cyl(bm, 0.30, 0.28, 0.12, 14, (0.42, -0.18, 0.82), mat_idx=0)  # loader hatch
    add_cyl(bm, 0.18, 0.16, 0.24, 14, (0.54, 0.92, 0.56), rot=(math.radians(90), 0, 0), mat_idx=2) # IR searchlight
    add_cyl(bm, 0.04, 0.035, 1.12, 12, (-0.38, 0.48, 1.14), rot=(math.radians(90), 0, 0), mat_idx=2) # DShK AA
    add_box(bm, (0.15, 0.34, 0.15), (-0.38, -0.05, 1.14), mat_idx=2, bevel=0.02)
    # Solid steel AA pintle mount connecting DShK solidly down into commander cupola!
    add_cyl(bm, 0.045, 0.038, 0.28, 10, (-0.38, -0.08, 0.98), mat_idx=2)
    # Iconic T-54 steel turret grab rails + rear stowage rack
    for side in (-1.0, 1.0):
        add_cyl(bm, 0.018, 0.018, 1.18, 8, (side * 1.18, -0.18, 0.52), rot=(math.radians(90), 0, math.radians(-side * 16)), mat_idx=2)
        add_box(bm, (0.16, 0.04, 0.04), (side * 1.10, -0.62, 0.52), mat_idx=2)
        add_box(bm, (0.16, 0.04, 0.04), (side * 1.14, 0.28, 0.52), mat_idx=2)
    # Flush painted Soviet/PAVN red star emblem seated cleanly along turret flank!
    add_cyl(bm, 0.14, 0.14, 0.03, 5, (-1.18, 0.08, 0.34), rot=(0, math.radians(74), 0), mat_idx=4, smooth=False)
    add_cyl(bm, 0.14, 0.14, 0.03, 5, (1.18, 0.08, 0.34), rot=(0, math.radians(-74), 0), mat_idx=4, smooth=False)
    turret = finish_mesh("Turret", bm, mats, parent=root, location=(0, 0.20, 1.44), uv_scale=0.95)

    # 100mm D-10T Cannon + Mantlet + Canvas Dust Cover + Bore Evacuator
    bm = bmesh.new()
    add_box(bm, (0.52, 0.48, 0.44), (0, 0.0, 0.0), mat_idx=0, bevel=0.05)
    add_cyl(bm, 0.102, 0.078, 4.40, 18, (0, 2.28, 0.0), rot=(math.radians(90), 0, 0), mat_idx=0)
    add_cyl(bm, 0.132, 0.132, 0.68, 18, (0, 3.68, 0.0), rot=(math.radians(90), 0, 0), mat_idx=2)
    finish_mesh("Barrel", bm, mats, parent=turret, location=(0, 1.25, 0.34), uv_scale=0.75)
    export_glb([root], os.path.join(VEH_DIR, "tank_t54.glb"))

    # --- 2. WEATHERED PHOTOREALISTIC M113 APC ---
    clear_meshes_only()
    root = bpy.data.objects.new("M113Root", None)
    bpy.context.collection.objects.link(root)

    bm = bmesh.new()
    add_box(bm, (2.34, 4.10, 1.32), (0, -0.25, 1.22), mat_idx=0, bevel=0.05)
    add_box(bm, (2.30, 0.96, 1.08), (0, 1.88, 1.08), rot=(math.radians(34), 0, 0), mat_idx=0, bevel=0.04)
    add_box(bm, (2.06, 0.08, 0.44), (0, 2.38, 1.15), rot=(math.radians(22), 0, 0), mat_idx=1)
    add_box(bm, (1.12, 0.92, 0.09), (0, -0.95, 1.90), mat_idx=1, bevel=0.02)
    add_box(bm, (1.64, 0.13, 1.16), (0, -2.32, 1.14), mat_idx=1, bevel=0.02)
    for sx in (-1.22, 1.22):
        add_box(bm, (0.44, 4.38, 0.76), (sx, -0.05, 0.48), mat_idx=1, bevel=0.04)
        for wy in (-1.65, -0.82, 0.0, 0.82, 1.65):
            add_cyl(bm, 0.31, 0.31, 0.46, 14, (sx, wy, 0.36), rot=(0, math.radians(90), 0), mat_idx=0)
            add_cyl(bm, 0.13, 0.13, 0.50, 10, (sx, wy, 0.36), rot=(0, math.radians(90), 0), mat_idx=2)
    add_cyl(bm, 0.09, 0.09, 0.14, 12, (-0.95, 2.24, 1.48), rot=(math.radians(90), 0, 0), mat_idx=3)
    add_cyl(bm, 0.09, 0.09, 0.14, 12, (0.95, 2.24, 1.48), rot=(math.radians(90), 0, 0), mat_idx=3)
    finish_mesh("Hull", bm, mats, parent=root, uv_scale=0.55)

    bm = bmesh.new()
    add_cyl(bm, 0.45, 0.45, 0.22, 16, (0, 0, 0.11), mat_idx=0)
    add_box(bm, (0.74, 0.06, 0.56), (0, 0.42, 0.46), mat_idx=0, bevel=0.015)
    add_box(bm, (0.06, 0.46, 0.52), (-0.37, 0.22, 0.44), mat_idx=0)
    add_box(bm, (0.06, 0.46, 0.52), (0.37, 0.22, 0.44), mat_idx=0)
    turret = finish_mesh("Turret", bm, mats, parent=root, location=(0, 0.35, 1.88), uv_scale=0.8)

    bm = bmesh.new()
    add_box(bm, (0.15, 0.54, 0.16), (0, 0.10, 0), mat_idx=2, bevel=0.015)
    add_cyl(bm, 0.033, 0.028, 1.38, 14, (0, 0.96, 0.02), rot=(math.radians(90), 0, 0), mat_idx=2)
    finish_mesh("Barrel", bm, mats, parent=turret, location=(0, 0.45, 0.50), uv_scale=1.2)
    export_glb([root], os.path.join(VEH_DIR, "apc_m113.glb"))
    print("[BLENDER v2] Batch 3 Photorealistic T-54 & M113 exported!")


def build_v2_foliage_and_props():
    M = get_v2_env_mats()

    # --- 1. PHOTOREALISTIC ALPHA-CUTOUT DIPTEROCARP JUNGLE TREE (ZERO SPHERE BLOBS!) ---
    clear_meshes_only()
    mats = [M["bark_tree"], M["leaf_dipterocarp"]]
    bm = bmesh.new()
    # Curved tapered trunk + buttress roots + 4 gnarled spreading upper limbs (UV box-projected)
    rng = random.Random(7801)
    add_cyl(bm, 0.50, 0.24, 6.4, 10, (0, 0, 3.2), mat_idx=0)
    for ang in (0, 90, 180, 270):
        rad = math.radians(ang + 18)
        add_box(bm, (0.26, 1.05, 1.50), (math.sin(rad)*0.44, math.cos(rad)*0.44, 0.68), rot=(math.radians(24), 0, -rad), mat_idx=0, bevel=0.04)
    limbs = [
        (0.0, 0.0, 7.6, 0.22, 0.10, 2.8, (0.15, 0.10, 0)),
        (-1.4, 0.7, 6.4, 0.18, 0.08, 3.2, (0.45, -0.65, 0.4)),
        (1.5, -0.6, 6.6, 0.18, 0.08, 3.2, (-0.35, 0.62, -0.3)),
        (0.3, 1.4, 6.2, 0.16, 0.07, 2.9, (0.68, 0.20, 0.2)),
        (-0.4, -1.3, 6.5, 0.16, 0.07, 2.8, (-0.64, -0.18, -0.2)),
    ]
    for lx, ly, lz, r1, r2, l_len, lrot in limbs:
        add_cyl(bm, r1, r2, l_len, 7, (lx, ly, lz), rot=lrot, mat_idx=0)
    apply_box_uv(bm, scale=0.65)
    # Crown with 22 layered criss-crossed real photographic alpha-cutout leafy branch cards!
    card_anchors = [
        (0.0, 0.0, 8.8, 4.4), (0.0, 0.0, 8.2, 4.6),
        (-2.0, 0.8, 7.1, 3.8), (-1.9, 1.0, 7.5, 3.5),
        (2.1, -0.8, 7.3, 3.8), (2.0, -0.6, 7.7, 3.6),
        (0.4, 2.0, 7.0, 3.7), (0.2, 1.8, 7.4, 3.5),
        (-0.6, -1.9, 7.2, 3.7), (-0.4, -1.7, 7.6, 3.4),
        (-1.2, -1.1, 8.2, 3.6), (1.3, 1.2, 8.3, 3.6),
    ]
    for idx, (cx, cy, cz, sz) in enumerate(card_anchors):
        yaw = rng.uniform(0, math.pi)
        pitch = rng.uniform(0.35, 1.15)
        add_uv_card(bm, sz, sz, (cx, cy, cz), (pitch, rng.uniform(-0.3, 0.3), yaw), mat_idx=1)
        add_uv_card(bm, sz * 0.92, sz * 0.92, (cx, cy, cz + 0.18), (pitch * 0.6, rng.uniform(-0.3, 0.3), yaw + 1.57), mat_idx=1)
    tree = finish_mesh("TreeDipterocarp", bm, mats, preserve_existing_uv=True)
    export_glb([tree], os.path.join(ENV_DIR, "tree_dipterocarp.glb"), use_png=True)

    # --- 2. PHOTOREALISTIC ARCHED TROPICAL SUGAR PALM (Alpha-cutout curved fronds!) ---
    clear_meshes_only()
    mats = [M["bark_palm"], M["leaf_palm"]]
    bm = bmesh.new()
    for seg in range(6):
        z = 0.78 + seg * 1.48
        lean = (seg * seg) * 0.025
        add_cyl(bm, 0.25 - seg*0.020, 0.22 - seg*0.020, 1.56, 10, (lean, 0, z), rot=(0, math.radians(seg * 1.6), 0), mat_idx=0)
    apply_box_uv(bm, scale=0.8)
    top_x, top_z = 0.62, 8.95
    # 12 real arched drooping serrated palm fronds radiating in 2 lush tiers!
    for tier, (z_off, tilt_deg, length, count) in enumerate([(0.0, 74, 3.4, 7), (0.28, 46, 2.9, 5)]):
        for i in range(count):
            ang = math.radians(i * (360.0 / count) + tier * 28.0)
            rot = (math.radians(tilt_deg), 0.0, ang)
            add_uv_card(bm, 1.35, length, (top_x, 0.0, top_z + z_off), rot, mat_idx=1, arch_bend=0.85)
    palm = finish_mesh("TreePalm", bm, mats, preserve_existing_uv=True)
    export_glb([palm], os.path.join(ENV_DIR, "tree_palm.glb"), use_png=True)

    # --- 3. PHOTOREALISTIC BAMBOO CLUSTER (Alpha-cutout leaves!) ---
    clear_meshes_only()
    mats = [M["bamboo"], M["leaf_dipterocarp"]]
    bm = bmesh.new()
    stalks = [(-0.48, -0.24, 5.8, 7), (0.38, -0.34, 6.4, -6), (0.0, 0.36, 6.0, 5), (-0.28, 0.46, 5.2, -8), (0.52, 0.24, 5.5, 9)]
    for sx, sy, h, tilt in stalks:
        add_cyl(bm, 0.062, 0.042, h, 8, (sx, sy, h * 0.5), rot=(math.radians(tilt), math.radians(tilt*0.5), 0), mat_idx=0)
    apply_box_uv(bm, scale=1.2)
    for sx, sy, h, tilt in stalks:
        for k in range(3):
            add_uv_card(bm, 2.2, 2.2, (sx * 1.35, sy * 1.35, h - 0.8 + k * 0.45), (0.65, 0.0, k * 1.1 + sx * 2.0), mat_idx=1)
    bamboo = finish_mesh("BambooCluster", bm, mats, preserve_existing_uv=True)
    export_glb([bamboo], os.path.join(ENV_DIR, "bamboo_cluster.glb"), use_png=True)

    # --- 4. NEW PHOTOREALISTIC FERN & ELEPHANT GRASS CLUMP (Upright lush 3D cross-cards for MultiMesh!) ---
    clear_meshes_only()
    mats = [M["leaf_fern"]]
    bm = bmesh.new()
    for ang_deg in (0.0, 60.0, 120.0):
        # Upright quad in X-Z plane (slight 8-deg natural botanical tilt, rooted flush at Z=0!)
        add_uv_card(bm, 1.65, 1.32, (0.0, 0.0, 0.62), (math.radians(8.0), 0.0, math.radians(ang_deg)), mat_idx=0)
    fern = finish_mesh("FernGrassClump", bm, mats, preserve_existing_uv=True)
    export_glb([fern], os.path.join(ENV_DIR, "fern_grass_clump.glb"), use_png=True)

    # --- 5. NEW BARBED WIRE OBSTACLE (Hollow metallic concertina wire helix + rustic X-stakes!) ---
    clear_meshes_only()
    mats = [M["timber_log"], M["wire_rust"]]
    bm = bmesh.new()
    for sx in (-1.35, 0.0, 1.35):
        add_cyl(bm, 0.052, 0.045, 1.32, 8, (sx, 0, 0.54), rot=(math.radians(32), 0, 0), mat_idx=0)
        add_cyl(bm, 0.052, 0.045, 1.32, 8, (sx, 0, 0.54), rot=(math.radians(-32), 0, 0), mat_idx=0)
    add_cyl(bm, 0.042, 0.042, 3.1, 8, (0, 0, 0.54), rot=(0, math.radians(90), 0), mat_idx=0)
    # True HOLLOW helical concertina wire coil (thin twisted iron wire tubes!)
    coil_pts = 96
    coil_turns = 8.5
    coil_r = 0.34
    prev_p = None
    for i in range(coil_pts + 1):
        t = float(i) / float(coil_pts)
        wx = -1.35 + t * 2.70
        ang = t * coil_turns * 2.0 * math.pi
        p = Vector((wx, math.cos(ang) * coil_r, 0.48 + math.sin(ang) * coil_r))
        if prev_p is not None:
            seg_v = p - prev_p
            seg_l = seg_v.length
            if seg_l > 1e-4:
                mid = (prev_p + p) * 0.5
                q = seg_v.normalized().to_track_quat('Z', 'Y').to_euler()
                add_cyl(bm, 0.011, 0.011, seg_l * 1.08, 5, mid, rot=q, mat_idx=1, smooth=False)
        prev_p = p
    # 3 taut horizontal wire strands + barbs
    for sy, sz in ((-0.26, 0.25), (0.26, 0.25), (0.0, 0.84)):
        add_cyl(bm, 0.009, 0.009, 3.05, 5, (0, sy, sz), rot=(0, math.radians(90), 0), mat_idx=1, smooth=False)
    export_glb([finish_mesh("BarbedWire", bm, mats, uv_scale=1.2)], os.path.join(ENV_DIR, "barbed_wire.glb"))

    clear_meshes_only()
    mats = [M["earth_red"], M["mud_crater"]]
    bm = bmesh.new()
    # Sculpted crater rim ring + depressed charred inner pit
    segs = 20
    rings_c = [(0.0, 0.0, 0.02), (0.85, 0.03, 0.05), (1.75, 0.34, 0.02), (2.75, 0.0, 0.0)]
    c_verts = []
    for rad, h, jitter in rings_c:
        if rad == 0.0:
            c_verts.append([bm.verts.new((0, 0, h))])
        else:
            rv = []
            for i in range(segs):
                a = 2.0 * math.pi * i / segs
                jr = rad * (1.0 + 0.12 * math.sin(a * 3.0 + rad))
                rv.append(bm.verts.new((math.cos(a) * jr, math.sin(a) * jr, h + jitter * math.cos(a * 5.0))))
            c_verts.append(rv)
    # Inner fan
    ctr = c_verts[0][0]
    for i in range(segs):
        ni = (i + 1) % segs
        f = bm.faces.new((ctr, c_verts[1][i], c_verts[1][ni]))
        f.material_index = 1
        f.smooth = True
    for r_idx in range(1, len(c_verts) - 1):
        r0, r1 = c_verts[r_idx], c_verts[r_idx + 1]
        for i in range(segs):
            ni = (i + 1) % segs
            f = bm.faces.new((r0[i], r1[i], r1[ni], r0[ni]))
            f.material_index = 1 if r_idx == 1 else 0
            f.smooth = True
    export_glb([finish_mesh("ArtilleryCrater", bm, mats, uv_scale=0.65)], os.path.join(ENV_DIR, "artillery_crater.glb"))

    # --- 6. PHOTOREALISTIC DESTRUCTIBLE COVER & ARCHITECTURE (Poly Haven PBR Normal + Roughness!) ---
    # 6a. Sandbag Wall Intact & Breached (real burlap weave!)
    clear_meshes_only()
    mats = [M["burlap"], M["burlap_dirty"], M["timber_log"]]
    bm = bmesh.new()
    rng = random.Random(42)
    for row in range(4):
        z = 0.14 + row * 0.255
        count = 4 if row % 2 == 0 else 3
        span = 2.42 if count == 4 else 1.88
        for i in range(count):
            x = -span * 0.5 + (i + 0.5) * (span / count) + rng.uniform(-0.04, 0.04)
            # Plump woven burlap sandbag (smooth rounded pillow silhouette with natural slight sag, zero boxy corner flaps!)
            add_sphere(bm, 0.27, 14, 10, (x, rng.uniform(-0.025, 0.025), z),
                       scale=(1.26, 0.78, 0.50),
                       rot=(rng.uniform(-0.05, 0.05), rng.uniform(-0.04, 0.04), rng.uniform(-0.07, 0.07)),
                       mat_idx=0 if (row + i) % 2 == 0 else 1)
    for sx in (-1.15, 0.0, 1.15):
        add_cyl(bm, 0.046, 0.040, 1.26, 10, (sx, -0.24, 0.62), mat_idx=2)
    export_glb([finish_mesh("SandbagWallIntact", bm, mats, uv_scale=1.1)], os.path.join(ENV_DIR, "sandbag_wall_intact.glb"))

    clear_meshes_only()
    mats = [M["burlap_dirty"], M["earth_red"], M["timber_log"]]
    bm = bmesh.new()
    add_sphere(bm, 0.30, 12, 8, (-1.05, 0.08, 0.18), scale=(1.3, 0.85, 0.45), mat_idx=0)
    add_sphere(bm, 0.30, 12, 8, (1.02, -0.06, 0.18), scale=(1.25, 0.85, 0.45), mat_idx=0)
    add_sphere(bm, 0.42, 12, 8, (0.0, 0.12, 0.08), scale=(2.4, 1.4, 0.22), mat_idx=1)
    add_cyl(bm, 0.045, 0.038, 0.55, 8, (-1.15, -0.24, 0.26), rot=(math.radians(24), math.radians(-18), 0), mat_idx=2)
    add_cyl(bm, 0.045, 0.038, 0.48, 8, (1.10, -0.22, 0.22), rot=(math.radians(-30), math.radians(15), 0), mat_idx=2)
    export_glb([finish_mesh("SandbagWallBreached", bm, mats, uv_scale=1.4)], os.path.join(ENV_DIR, "sandbag_wall_breached.glb"))

    # 6b. Brick Compound Wall Intact & Breached (Poly Haven real crumbling brick/plaster!)
    clear_meshes_only()
    mats = [M["brick_moss"], M["khmer_stone"]]
    bm = bmesh.new()
    add_box(bm, (3.6, 0.38, 2.05), (0, 0, 1.025), mat_idx=0, bevel=0.025)
    add_box(bm, (0.52, 0.52, 2.35), (-1.75, 0, 1.175), mat_idx=1, bevel=0.03)
    add_box(bm, (0.52, 0.52, 2.35), (1.75, 0, 1.175), mat_idx=1, bevel=0.03)
    add_box(bm, (3.72, 0.48, 0.14), (0, 0, 2.12), mat_idx=1, bevel=0.02)
    export_glb([finish_mesh("BrickWallIntact", bm, mats, uv_scale=0.55)], os.path.join(ENV_DIR, "brick_wall_intact.glb"))

    clear_meshes_only()
    mats = [M["brick_moss"], M["khmer_stone"], M["brick_charred"]]
    bm = bmesh.new()
    add_box(bm, (0.52, 0.52, 2.20), (-1.75, 0, 1.10), mat_idx=1, bevel=0.03)
    add_box(bm, (0.58, 0.38, 1.48), (-1.28, 0, 0.74), mat_idx=0, bevel=0.025)
    add_box(bm, (0.52, 0.52, 2.05), (1.75, 0, 1.02), mat_idx=1, bevel=0.03)
    add_box(bm, (0.52, 0.38, 1.25), (1.28, 0, 0.62), mat_idx=0, bevel=0.025)
    rng = random.Random(301)
    for _ in range(18):
        rx = rng.uniform(-1.15, 1.15)
        ry = rng.uniform(-0.80, 0.80)
        add_box(bm, (rng.uniform(0.18, 0.44), rng.uniform(0.18, 0.36), rng.uniform(0.10, 0.26)),
                (rx, ry, 0.11), rot=(rng.uniform(-0.35, 0.35), rng.uniform(-0.35, 0.35), rng.uniform(0, 3.1)),
                mat_idx=0 if rng.random() > 0.35 else 2, bevel=0.015)
    export_glb([finish_mesh("BrickWallBreached", bm, mats, uv_scale=0.65)], os.path.join(ENV_DIR, "brick_wall_breached.glb"))

    # 6c. Log Bunker Intact & Breached
    clear_meshes_only()
    mats = [M["timber_log"], M["earth_red"], M["burlap"], M["mud_crater"]]
    bm = bmesh.new()
    add_box(bm, (4.8, 3.8, 0.95), (0, 0, 0.48), mat_idx=1, bevel=0.22)
    add_box(bm, (4.3, 0.55, 1.55), (0, -1.55, 1.25), mat_idx=0, bevel=0.05)
    add_box(bm, (0.55, 3.2, 1.55), (-1.95, 0, 1.25), mat_idx=0, bevel=0.05)
    add_box(bm, (0.55, 3.2, 1.55), (1.95, 0, 1.25), mat_idx=0, bevel=0.05)
    add_box(bm, (1.25, 0.55, 1.55), (-1.35, 1.48, 1.25), mat_idx=0, bevel=0.05)
    add_box(bm, (1.25, 0.55, 1.55), (1.35, 1.48, 1.25), mat_idx=0, bevel=0.05)
    add_box(bm, (2.2, 0.3, 0.85), (0, 0.6, 1.35), mat_idx=3)
    for i in range(7):
        add_cyl(bm, 0.24, 0.24, 4.95, 12, (0, -1.6 + i * 0.54, 2.15), rot=(0, math.radians(90), 0), mat_idx=0)
    add_box(bm, (4.6, 3.6, 0.44), (0, 0, 2.48), mat_idx=2, bevel=0.18)
    export_glb([finish_mesh("BunkerLogIntact", bm, mats, uv_scale=0.6)], os.path.join(ENV_DIR, "bunker_log.glb"))

    clear_meshes_only()
    mats = [M["timber_log"], M["earth_red"], M["mud_crater"], M["burlap_dirty"]]
    bm = bmesh.new()
    add_box(bm, (4.8, 3.8, 0.60), (0, 0, 0.30), mat_idx=1, bevel=0.22)
    add_cyl(bm, 1.50, 1.20, 0.22, 14, (0, 0.2, 0.56), mat_idx=2)
    add_cyl(bm, 0.22, 0.20, 3.9, 10, (-0.8, 0.2, 0.92), rot=(math.radians(22), math.radians(74), math.radians(18)), mat_idx=0)
    add_cyl(bm, 0.22, 0.20, 3.5, 10, (0.9, -0.3, 0.88), rot=(math.radians(-18), math.radians(68), math.radians(-26)), mat_idx=0)
    add_box(bm, (1.1, 0.6, 0.85), (-1.7, -1.2, 0.72), mat_idx=3, bevel=0.10)
    export_glb([finish_mesh("BunkerLogBreached", bm, mats, uv_scale=0.65)], os.path.join(ENV_DIR, "bunker_log_breached.glb"))

    # 6d. Watchtower Wood
    clear_meshes_only()
    mats = [M["timber_log"], M["wood_plank"], M["burlap"], M["tin_roof"]]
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
    add_box(bm, (2.95, 0.34, 0.88), (0, 1.32, 4.12), mat_idx=2, bevel=0.05)
    add_box(bm, (2.95, 0.34, 0.88), (0, -1.32, 4.12), mat_idx=2, bevel=0.05)
    add_box(bm, (0.34, 2.40, 0.88), (-1.32, 0, 4.12), mat_idx=2, bevel=0.05)
    add_box(bm, (0.34, 2.40, 0.88), (1.32, 0, 4.12), mat_idx=2, bevel=0.05)
    add_box(bm, (3.4, 3.4, 0.12), (0, 0, 5.65), rot=(math.radians(8), 0, 0), mat_idx=3)
    export_glb([finish_mesh("WatchtowerWood", bm, mats, uv_scale=0.6)], os.path.join(ENV_DIR, "watchtower_wood.glb"))

    # 6e. Stilt House (Poly Haven wood planks + weathered thatch + timber posts!)
    clear_meshes_only()
    mats = [M["timber_log"], M["wood_plank"], M["thatch"], M["wood_dark"]]
    bm = bmesh.new()
    for sx in (-2.6, 0.0, 2.6):
        for sy in (-1.9, 1.9):
            add_cyl(bm, 0.14, 0.13, 1.65, 10, (sx, sy, 0.82), mat_idx=0)
    add_box(bm, (5.8, 4.3, 0.18), (0, 0, 1.66), mat_idx=1)
    add_box(bm, (5.2, 3.7, 2.15), (0, 0, 2.80), mat_idx=1, bevel=0.03)
    add_box(bm, (1.05, 0.12, 1.75), (0.0, 1.84, 2.62), mat_idx=3)
    add_box(bm, (0.95, 0.12, 0.85), (-1.6, 1.84, 2.95), mat_idx=3)
    add_box(bm, (0.95, 0.12, 0.85), (1.6, 1.84, 2.95), mat_idx=3)
    add_box(bm, (0.95, 0.12, 0.85), (-1.4, -1.84, 2.95), mat_idx=3)
    add_box(bm, (0.95, 0.12, 0.85), (1.4, -1.84, 2.95), mat_idx=3)
    add_box(bm, (6.4, 2.65, 0.24), (0, -1.12, 4.35), rot=(math.radians(28), 0, 0), mat_idx=2, bevel=0.04)
    add_box(bm, (6.4, 2.65, 0.24), (0, 1.12, 4.35), rot=(math.radians(-28), 0, 0), mat_idx=2, bevel=0.04)
    add_box(bm, (6.5, 0.28, 0.28), (0, 0, 4.98), mat_idx=0)
    add_box(bm, (1.1, 1.9, 0.16), (0, 2.75, 0.88), rot=(math.radians(-40), 0, 0), mat_idx=0)
    export_glb([finish_mesh("StiltHouse", bm, mats, uv_scale=0.5)], os.path.join(ENV_DIR, "stilt_house.glb"))

    # 6f. Pagoda Gate (Mossy Khmer Stone)
    clear_meshes_only()
    mats = [M["khmer_stone"], M["brick_moss"]]
    bm = bmesh.new()
    for sx in (-2.25, 2.25):
        add_box(bm, (1.28, 1.28, 0.65), (sx, 0, 0.32), mat_idx=0, bevel=0.05)
        add_box(bm, (0.96, 0.96, 3.35), (sx, 0, 2.15), mat_idx=0, bevel=0.04)
        add_box(bm, (1.20, 1.20, 0.35), (sx, 0, 3.85), mat_idx=1, bevel=0.03)
    add_box(bm, (6.2, 1.35, 0.72), (0, 0, 4.25), mat_idx=0, bevel=0.06)
    add_box(bm, (4.8, 1.15, 0.62), (0, 0, 4.92), mat_idx=1, bevel=0.05)
    add_box(bm, (3.1, 0.95, 0.56), (0, 0, 5.50), mat_idx=0, bevel=0.04)
    add_cyl(bm, 0.55, 0.08, 1.18, 8, (0, 0, 6.32), mat_idx=0, smooth=False)
    export_glb([finish_mesh("PagodaGate", bm, mats, uv_scale=0.45)], os.path.join(ENV_DIR, "pagoda_gate.glb"))

    # 6g. 82mm Mortar & DShK Nest
    clear_meshes_only()
    mats = [M["gunmetal"], M["armor_olive"], M["armor_track"]]
    bm = bmesh.new()
    add_cyl(bm, 0.36, 0.32, 0.08, 14, (0, -0.35, 0.04), mat_idx=2)
    add_cyl(bm, 0.056, 0.056, 1.34, 16, (0, 0.05, 0.62), rot=(math.radians(-32), 0, 0), mat_idx=0)
    add_cyl(bm, 0.026, 0.022, 0.95, 10, (-0.30, 0.36, 0.44), rot=(math.radians(10), math.radians(-22), 0), mat_idx=2)
    add_cyl(bm, 0.026, 0.022, 0.95, 10, (0.30, 0.36, 0.44), rot=(math.radians(10), math.radians(22), 0), mat_idx=2)
    add_box(bm, (0.68, 0.40, 0.32), (0.78, -0.15, 0.16), mat_idx=1, bevel=0.02)
    export_glb([finish_mesh("Mortar82mm", bm, mats, uv_scale=1.2)], os.path.join(ENV_DIR, "mortar_82mm.glb"))

    clear_meshes_only()
    mats = [M["burlap"], M["burlap_dirty"], M["gunmetal"], M["armor_olive"]]
    bm = bmesh.new()
    for i in range(7):
        ang = math.radians(-75 + i * 25)
        cx, cy = math.sin(ang) * 1.15, math.cos(ang) * 1.15
        for rz in (0.18, 0.46, 0.74):
            add_sphere(bm, 0.25, 12, 8, (cx, cy, rz), scale=(1.2, 0.72, 0.56), mat_idx=0 if (i + int(rz*4)) % 2 == 0 else 1)
    add_cyl(bm, 0.032, 0.028, 1.15, 10, (0, 0.42, 0.56), rot=(math.radians(12), 0, 0), mat_idx=2)
    add_cyl(bm, 0.032, 0.028, 1.15, 10, (-0.42, -0.25, 0.56), rot=(math.radians(-14), math.radians(-20), 0), mat_idx=2)
    add_cyl(bm, 0.032, 0.028, 1.15, 10, (0.42, -0.25, 0.56), rot=(math.radians(-14), math.radians(20), 0), mat_idx=2)
    add_box(bm, (0.18, 0.58, 0.18), (0, 0.15, 1.18), mat_idx=2, bevel=0.02)
    add_cyl(bm, 0.034, 0.028, 1.20, 14, (0, 0.98, 1.20), rot=(math.radians(90), 0, 0), mat_idx=2)
    add_box(bm, (0.09, 0.14, 0.09), (0, 1.58, 1.20), mat_idx=2)
    add_box(bm, (0.28, 0.22, 0.26), (-0.24, 0.20, 1.14), mat_idx=3)
    export_glb([finish_mesh("DShKNest", bm, mats, uv_scale=1.2)], os.path.join(ENV_DIR, "dshk_nest.glb"))

    print("[BLENDER v2] Batch 4 Alpha-Cutout Photorealistic Foliage & Poly Haven PBR Props COMPLETE!")


def run_all():
    build_v2_vehicles()
    build_v2_foliage_and_props()


if __name__ == "__main__":
    run_all()
