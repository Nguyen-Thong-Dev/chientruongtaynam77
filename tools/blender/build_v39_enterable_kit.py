"""
Dedicated v3.9.0 Modular Enterable Indochina Architecture Kit Builder (TN-392).
Exports 3 photorealistic, weathered 1970s Southeast Asian enterable structures to assets/models/env/:
  1. indochina_stilt_house_enterable.glb   (6.0m x 5.0m + rear stair ramp, 3 firing windows, open rear door)
  2. indochina_colonnade_enterable.glb     (10.0m x 4.4m colonial vaulted colonnade, 2 outer crouch parapets)
  3. indochina_bunker_aframe_enterable.glb (5.2m x 4.4m log + sandbag A-frame bunker, wide front firing slit)

Coordinate Convention (Godot <-> Blender glTF export_yup=True):
  X_blender =  X_godot
  Y_blender = -Z_godot   (+Y Blender = -Z Godot FRONT; -Y Blender = +Z Godot REAR)
  Z_blender =  Y_godot   (+Z Blender = +Y Godot UP)
Origin (0, 0, 0) sits at ground center. Each GLB uses <= 3 materials for minimal Draw Calls.
"""
import math
import os
import sys
import bpy
import bmesh
from mathutils import Vector, Matrix

PROJECT_ROOT = r"C:\ChienTruongTayNam77_FPS"
ENV_OUT_DIR = os.path.join(PROJECT_ROOT, "assets", "models", "env")
PBR_DIR = os.path.join(PROJECT_ROOT, "assets", "textures", "pbr")


def clean_scene():
    if bpy.context.object and bpy.context.object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for col in (
        bpy.data.meshes,
        bpy.data.materials,
        bpy.data.images,
        bpy.data.armatures,
        bpy.data.actions,
        bpy.data.cameras,
        bpy.data.lights,
        bpy.data.worlds,
    ):
        for item in list(col):
            if item.users == 0:
                col.remove(item)


def load_pbr_img(filename, colorspace="sRGB", max_sz=512):
    fp = os.path.join(PBR_DIR, filename) if filename else ""
    if not fp or not os.path.exists(fp):
        return None
    img = bpy.data.images.load(fp, check_existing=True)
    img.colorspace_settings.name = colorspace
    if img.size[0] > max_sz or img.size[1] > max_sz:
        img.scale(max_sz, max_sz)
    img.pack()
    return img


def make_env_material(name, tint, rough=0.86, alb=None, nrm=None, rgh=None, uv_scale=1.0, nrm_str=0.65, tint_mix=0.72):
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

    im_a = load_pbr_img(alb, "sRGB", 512)
    if im_a:
        ta = nt.nodes.new("ShaderNodeTexImage")
        ta.image = im_a
        nt.links.new(mp.outputs["Vector"], ta.inputs["Vector"])
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs["Factor"].default_value = tint_mix
        mix.inputs[6].default_value = (*tint, 1.0)
        nt.links.new(ta.outputs["Color"], mix.inputs[7])
        nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])

    im_r = load_pbr_img(rgh, "Non-Color", 256)
    if im_r:
        tr = nt.nodes.new("ShaderNodeTexImage")
        tr.image = im_r
        nt.links.new(mp.outputs["Vector"], tr.inputs["Vector"])
        mr = nt.nodes.new("ShaderNodeMapRange")
        mr.inputs["To Min"].default_value = max(0.58, rough - 0.12)
        mr.inputs["To Max"].default_value = min(0.96, rough + 0.08)
        nt.links.new(tr.outputs["Color"], mr.inputs["Value"])
        nt.links.new(mr.outputs["Result"], bsdf.inputs["Roughness"])

    im_n = load_pbr_img(nrm, "Non-Color", 256)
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
# BMESH GEOMETRY HELPERS (WORLD-METRIC BOX UV PROJECTION)
# ==============================================================================

def add_box(bm, x0, x1, y0, y1, z0, z1, mat_idx=0):
    cx = (x0 + x1) * 0.5
    cy = (y0 + y1) * 0.5
    cz = (z0 + z1) * 0.5
    sx = max(1e-4, abs(x1 - x0))
    sy = max(1e-4, abs(y1 - y0))
    sz = max(1e-4, abs(z1 - z0))
    mat = Matrix.Translation((cx, cy, cz)) @ Matrix.Diagonal((sx, sy, sz, 1.0))
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    verts = set(res["verts"])
    for f in bm.faces:
        if all(v in verts for v in f.verts):
            f.material_index = mat_idx
            f.smooth = False
    return res["verts"]


def add_cylinder(bm, p0, p1, radius, segments=10, mat_idx=0, smooth=True):
    v0 = Vector(p0)
    v1 = Vector(p1)
    dv = v1 - v0
    length = dv.length
    if length < 1e-4:
        return []
    mid = (v0 + v1) * 0.5
    rot = dv.normalized().to_track_quat("Z", "Y").to_matrix().to_4x4()
    mat = Matrix.Translation(mid) @ rot
    res = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=radius,
        radius2=radius,
        depth=length,
        matrix=mat,
    )
    verts = set(res["verts"])
    for f in bm.faces:
        if all(v in verts for v in f.verts):
            f.material_index = mat_idx
            f.smooth = smooth
    return res["verts"]


def add_prism_extrude_x(bm, x0, x1, yz_pts, mat_idx=0, smooth=False):
    """Extrude a closed 2D polygon in (Y, Z) from X=x0 to X=x1."""
    n = len(yz_pts)
    v_a = [bm.verts.new((x0, y, z)) for (y, z) in yz_pts]
    v_b = [bm.verts.new((x1, y, z)) for (y, z) in yz_pts]
    faces = []
    faces.append(bm.faces.new(list(reversed(v_a))))
    faces.append(bm.faces.new(v_b))
    for i in range(n):
        j = (i + 1) % n
        faces.append(bm.faces.new([v_a[i], v_a[j], v_b[j], v_b[i]]))
    for f in faces:
        f.material_index = mat_idx
        f.smooth = smooth
    return v_a + v_b


def add_prism_extrude_y(bm, y0, y1, xz_pts, mat_idx=0, smooth=False):
    """Extrude a closed 2D polygon in (X, Z) from Y=y0 to Y=y1."""
    n = len(xz_pts)
    v_a = [bm.verts.new((x, y0, z)) for (x, z) in xz_pts]
    v_b = [bm.verts.new((x, y1, z)) for (x, z) in xz_pts]
    faces = []
    faces.append(bm.faces.new(v_a))
    faces.append(bm.faces.new(list(reversed(v_b))))
    for i in range(n):
        j = (i + 1) % n
        faces.append(bm.faces.new([v_a[i], v_b[i], v_b[j], v_a[j]]))
    for f in faces:
        f.material_index = mat_idx
        f.smooth = smooth
    return v_a + v_b


def add_sandbag(bm, cx, cy, cz, sx, sy, sz, rot_z=0.0, mat_idx=0):
    """Rounded tactical sandbag mesh (squashed beveled pillow)."""
    rot = Matrix.Rotation(rot_z, 4, "Z")
    mat = Matrix.Translation((cx, cy, cz)) @ rot @ Matrix.Diagonal((sx, sy, sz, 1.0))
    res = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.52, matrix=mat)
    verts = set(res["verts"])
    # Slightly flatten top/bottom & bulge sides like stacked burlap bags
    for v in verts:
        loc = (Matrix.Translation((cx, cy, cz)) @ rot).inverted() @ v.co
        if abs(loc.z) > sz * 0.42:
            loc.z = math.copysign(sz * 0.44, loc.z)
        v.co = (Matrix.Translation((cx, cy, cz)) @ rot) @ loc
    for f in bm.faces:
        if all(v in verts for v in f.verts):
            f.material_index = mat_idx
            f.smooth = True


def apply_metric_box_uvs(bm, uv_density=0.55):
    """Assign clean tri-planar world-metric UVs so wood/brick/burlap never stretches."""
    bm.faces.ensure_lookup_table()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    uv_layer = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * uv_density, co.y * uv_density
            elif ax >= ay and ax >= az:
                u, v = co.y * uv_density, co.z * uv_density
            else:
                u, v = co.x * uv_density, co.z * uv_density
            loop[uv_layer].uv = (u, v)


def finalize_and_export_env_glb(name, bm, materials, out_filename):
    apply_metric_box_uvs(bm, uv_density=0.55)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.validate(verbose=False)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    for m in materials:
        obj.data.materials.append(m)

    out_path = os.path.join(ENV_OUT_DIR, out_filename)
    os.makedirs(ENV_OUT_DIR, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=False,
        export_yup=True,
        export_animations=False,
        export_image_format="AUTO",
        export_jpeg_quality=88,
    )
    vs = [v.co for v in obj.data.vertices]
    bx = (min(v.x for v in vs), max(v.x for v in vs))
    by = (min(v.y for v in vs), max(v.y for v in vs))
    bz = (min(v.z for v in vs), max(v.z for v in vs))
    print(
        f"[ENV_KIT_OK] {out_filename}: {os.path.getsize(out_path)/1024:.1f} KB "
        f"polys={len(obj.data.polygons)} mats={len(materials)} "
        f"GodotBBox X[{bx[0]:.2f},{bx[1]:.2f}] Y[{bz[0]:.2f},{bz[1]:.2f}] Z[{-by[1]:.2f},{-by[0]:.2f}]"
    )
    return obj, out_path


# ==============================================================================
# 1. INDOCHINA STILT HOUSE ENTERABLE (indochina_stilt_house_enterable.glb)
# ==============================================================================

def build_stilt_house():
    clean_scene()
    mat_wood = make_env_material(
        "Indochina_WeatheredWood", (0.58, 0.44, 0.30), 0.80,
        "wood_planks_albedo.png", "wood_planks_normal.png", "wood_planks_rough.png", 1.15, 0.72, 0.75
    )
    mat_bark = make_env_material(
        "Indochina_TimberBark", (0.44, 0.34, 0.24), 0.90,
        "tree_bark_albedo.png", "tree_bark_normal.png", "tree_bark_rough.png", 1.2, 0.78, 0.75
    )
    mat_thatch = make_env_material(
        "Indochina_ThatchRoof", (0.42, 0.35, 0.22), 0.91,
        "sandbag_burlap_albedo.png", "sandbag_burlap_normal.png", "sandbag_burlap_rough.png", 1.5, 0.75, 0.80
    )

    bm = bmesh.new()

    # 1) Timber Stilts (Z: 0.0..1.40) + cross-braces + floor joists (mat 1 = TimberBark)
    for sx in (-2.85, 0.0, 2.85):
        for sy in (-2.35, 0.0, 2.35):
            add_cylinder(bm, (sx, sy, 0.0), (sx, sy, 1.40), 0.11, segments=10, mat_idx=1)
            # Weathered wooden base footing collar
            add_box(bm, sx - 0.15, sx + 0.15, sy - 0.15, sy + 0.15, 0.0, 0.14, mat_idx=1)
    # Perimeter under-floor beams & diagonal timber braces (leaving under-house passable)
    for sy in (-2.35, 0.0, 2.35):
        add_box(bm, -2.92, 2.92, sy - 0.08, sy + 0.08, 1.18, 1.32, mat_idx=1)
    for sx in (-2.85, 2.85):
        add_box(bm, sx - 0.08, sx + 0.08, -2.42, 2.42, 1.18, 1.32, mat_idx=1)
        # Diagonal side braces on outer stilt bays
        add_cylinder(bm, (sx, -2.35, 0.35), (sx, -1.35, 1.26), 0.055, segments=8, mat_idx=1)
        add_cylinder(bm, (sx,  2.35, 0.35), (sx,  1.35, 1.26), 0.055, segments=8, mat_idx=1)

    # 2) Elevated Solid Timber Plank Floor Deck (X: -3.0..+3.0, Y: -2.5..+2.5, Z: 1.30..1.42)
    add_box(bm, -3.0, 3.0, -2.5, 2.5, 1.30, 1.42, mat_idx=0)

    # 3) Walkable Rear Wooden Staircase Ramp (+Z_godot = -Y_bl: rises from Y=-5.1,Z=0.0 to Y=-2.5,Z=1.40)
    # Clean sloped timber ramp slab (X: -1.1..+1.1) + proud wooden cleat strips (zero coplanar Z-fighting!) + handrails
    ramp_yz = [
        (-5.10, 0.00),
        (-2.50, 1.40),
        (-2.50, 1.24),
        (-4.82, 0.00),
    ]
    add_prism_extrude_x(bm, -1.10, 1.10, ramp_yz, mat_idx=0)
    # Tactile wooden anti-slip cleat bars along ramp surface (non-overlapping, crisp shadows)
    num_cleats = 9
    for i in range(1, num_cleats):
        t = i / float(num_cleats)
        yc = -5.10 + 2.60 * t
        zc = 1.40 * t
        add_box(bm, -1.02, 1.02, yc - 0.04, yc + 0.04, zc - 0.01, zc + 0.032, mat_idx=1)
    # Side stringers, vertical posts & angled handrails at X = +-1.06
    for rx in (-1.06, 1.06):
        add_cylinder(bm, (rx, -5.06, 0.0), (rx, -5.06, 0.96), 0.048, segments=8, mat_idx=1)
        add_cylinder(bm, (rx, -3.80, 0.65), (rx, -3.80, 1.60), 0.042, segments=8, mat_idx=1)
        add_cylinder(bm, (rx, -2.56, 1.36), (rx, -2.56, 2.28), 0.048, segments=8, mat_idx=1)
        # Top handrail + mid safety rail
        add_cylinder(bm, (rx, -5.10, 0.94), (rx, -2.50, 2.28), 0.042, segments=8, mat_idx=1)
        add_cylinder(bm, (rx, -5.10, 0.50), (rx, -2.50, 1.84), 0.028, segments=8, mat_idx=1)

    # 4) Perimeter Timber Walls (Z: 1.40..3.65, thickness 0.20m -> outer +-3.0 / +-2.5, inner +-2.8 / +-2.3)
    # Corner structural timber posts (full height 1.40..3.68)
    for cx in (-2.90, 2.90):
        for cy in (-2.40, 2.40):
            add_box(bm, cx - 0.12, cx + 0.12, cy - 0.12, cy + 0.12, 1.40, 3.68, mat_idx=1)

    # FRONT WALL (Z_godot=-2.5 -> Y_bl=+2.5, span Y: +2.30..+2.50): wide firing window X:-1.6..+1.6, Z: 2.45..3.25
    add_box(bm, -3.0, -1.6, 2.30, 2.50, 1.40, 3.65, mat_idx=0)
    add_box(bm,  1.6,  3.0, 2.30, 2.50, 1.40, 3.65, mat_idx=0)
    add_box(bm, -1.6,  1.6, 2.30, 2.50, 1.40, 2.45, mat_idx=0)  # waist-high firing sill
    add_box(bm, -1.6,  1.6, 2.30, 2.50, 3.25, 3.65, mat_idx=0)  # window header
    # Rustic window sill ledge & jambs
    add_box(bm, -1.66, 1.66, 2.24, 2.56, 2.40, 2.46, mat_idx=1)
    add_box(bm, -1.66, 1.66, 2.26, 2.54, 3.24, 3.30, mat_idx=1)

    # REAR WALL (Z_godot=+2.5 -> Y_bl=-2.5, span Y: -2.50..-2.30): WIDE OPEN DOORWAY X:-1.0..+1.0, Z: 1.40..3.35
    add_box(bm, -3.0, -1.0, -2.50, -2.30, 1.40, 3.65, mat_idx=0)
    add_box(bm,  1.0,  3.0, -2.50, -2.30, 1.40, 3.65, mat_idx=0)
    add_box(bm, -1.0,  1.0, -2.50, -2.30, 3.35, 3.65, mat_idx=0)  # doorway header
    # Doorframe trim
    add_box(bm, -1.06, -0.99, -2.54, -2.26, 1.40, 3.38, mat_idx=1)
    add_box(bm,  0.99,  1.06, -2.54, -2.26, 1.40, 3.38, mat_idx=1)
    add_box(bm, -1.06,  1.06, -2.54, -2.26, 3.34, 3.42, mat_idx=1)

    # LEFT & RIGHT WALLS (X=-3.0..-2.8 & X=+2.8..+3.0): firing windows Y:-1.0..+1.0, Z: 2.45..3.25
    for x0, x1, x_out in ((-3.00, -2.80, -3.04), (2.80, 3.00, 3.04)):
        add_box(bm, x0, x1, -2.30, -1.00, 1.40, 3.65, mat_idx=0)
        add_box(bm, x0, x1,  1.00,  2.30, 1.40, 3.65, mat_idx=0)
        add_box(bm, x0, x1, -1.00,  1.00, 1.40, 2.45, mat_idx=0)  # waist-high sill
        add_box(bm, x0, x1, -1.00,  1.00, 3.25, 3.65, mat_idx=0)  # window header
        # Sill ledge & top trim
        xs0, xs1 = min(x0 - 0.04, x_out), max(x1 + 0.04, x_out)
        add_box(bm, xs0, xs1, -1.05, 1.05, 2.40, 2.46, mat_idx=1)
        add_box(bm, xs0, xs1, -1.05, 1.05, 3.24, 3.30, mat_idx=1)

    # 5) Pitched Overhanging Weathered Thatch/Timber Roof (Z: 3.65..5.10) + Exposed Interior Beams!
    # Interior tie-beams & ridge beam (visible from inside!)
    for tx in (-2.75, -1.40, 0.0, 1.40, 2.75):
        add_box(bm, tx - 0.07, tx + 0.07, -2.42, 2.42, 3.58, 3.74, mat_idx=1)
        # King post up to ridge
        add_box(bm, tx - 0.06, tx + 0.06, -0.06, 0.06, 3.72, 4.92, mat_idx=1)
        # Exposed rafters supporting roof slopes
        add_cylinder(bm, (tx, -2.95, 3.52), (tx, 0.0, 4.96), 0.055, segments=8, mat_idx=1)
        add_cylinder(bm, (tx,  2.95, 3.52), (tx, 0.0, 4.96), 0.055, segments=8, mat_idx=1)
    add_box(bm, -3.50, 3.50, -0.09, 0.09, 4.86, 5.06, mat_idx=1)  # Ridge beam

    # Triangular wooden gable end-caps (X: -3.0..-2.82 & +2.82..+3.0)
    gable_yz = [(-2.50, 3.65), (2.50, 3.65), (0.0, 4.98)]
    add_prism_extrude_x(bm, -3.00, -2.82, gable_yz, mat_idx=0)
    add_prism_extrude_x(bm,  2.82,  3.00, gable_yz, mat_idx=0)

    # Pitched overhanging thatch roof slabs (Z: 3.48 eaves .. 5.10 peak, overhanging X:+-3.55, Y:+-3.12)
    roof_front_yz = [(0.0, 5.10), (3.12, 3.62), (3.08, 3.48), (0.0, 4.92)]
    roof_rear_yz = [(-3.12, 3.62), (0.0, 5.10), (0.0, 4.92), (-3.08, 3.48)]
    add_prism_extrude_x(bm, -3.55, 3.55, roof_front_yz, mat_idx=2)
    add_prism_extrude_x(bm, -3.55, 3.55, roof_rear_yz, mat_idx=2)
    # Weathered bamboo/timber roof battens across thatch slopes for strong silhouette read
    for bx in (-3.2, -2.2, -1.1, 0.0, 1.1, 2.2, 3.2):
        add_cylinder(bm, (bx, 0.0, 5.08), (bx, 3.10, 3.63), 0.032, segments=6, mat_idx=1)
        add_cylinder(bm, (bx, 0.0, 5.08), (bx, -3.10, 3.63), 0.032, segments=6, mat_idx=1)
    # Protective woven ridge cap
    add_box(bm, -3.60, 3.60, -0.18, 0.18, 4.98, 5.14, mat_idx=2)

    return finalize_and_export_env_glb(
        "IndochinaStiltHouseEnterable",
        bm,
        [mat_wood, mat_bark, mat_thatch],
        "indochina_stilt_house_enterable.glb",
    )


# ==============================================================================
# 2. INDOCHINA COLONNADE ENTERABLE (indochina_colonnade_enterable.glb)
# ==============================================================================

def build_colonnade():
    clean_scene()
    mat_brick = make_env_material(
        "Colonial_MossBrick", (0.58, 0.50, 0.40), 0.88,
        "brick_moss_albedo.png", "brick_moss_normal.png", "brick_moss_rough.png", 0.95, 0.78, 0.65
    )
    mat_stucco = make_env_material(
        "Colonial_WeatheredStucco", (0.72, 0.65, 0.50), 0.85,
        "brick_moss_albedo.png", "sandbag_burlap_normal.png", "brick_moss_rough.png", 1.30, 0.42, 0.82
    )
    mat_roof = make_env_material(
        "Colonial_ClayRoof", (0.46, 0.24, 0.17), 0.84,
        "brick_moss_albedo.png", "wood_planks_normal.png", "brick_moss_rough.png", 1.40, 0.70, 0.82
    )

    bm = bmesh.new()

    # 1) Mossy Indochina Stone/Brick Terrace Floor (X: -5.0..+5.0, Y: -2.2..+2.2, Z: 0.0..0.16)
    add_box(bm, -5.0, 5.0, -2.2, 2.2, 0.0, 0.16, mat_idx=0)
    # Gentle beveled step ramps at open ends X = +-5.0 AND center front opening (Y=+2.2, X:-1.25..+1.25) AND rear
    ramp_l_xz = [(-5.42, 0.0), (-5.0, 0.0), (-5.0, 0.16)]
    ramp_r_xz = [(5.0, 0.0), (5.42, 0.0), (5.0, 0.16)]
    add_prism_extrude_y(bm, -2.2, 2.2, ramp_l_xz, mat_idx=0)
    add_prism_extrude_y(bm, -2.2, 2.2, ramp_r_xz, mat_idx=0)
    ramp_f_yz = [(2.2, 0.0), (2.58, 0.0), (2.2, 0.158)]
    ramp_b_yz = [(-2.58, 0.0), (-2.2, 0.0), (-2.2, 0.158)]
    add_prism_extrude_x(bm, -1.25, 1.25, ramp_f_yz, mat_idx=0)
    add_prism_extrude_x(bm, -4.80, 4.80, ramp_b_yz, mat_idx=0)

    # 2) 4 Pairs of Colonial Masonry Pillars (0.45x0.45m, Z: 0.16..3.50) at X=-4.5,-1.5,+1.5,+4.5, Y=+-2.0
    pillar_xs = (-4.5, -1.5, 1.5, 4.5)
    for px in pillar_xs:
        for py in (-2.0, 2.0):
            # Stepped plinth base
            add_box(bm, px - 0.27, px + 0.27, py - 0.27, py + 0.27, 0.16, 0.38, mat_idx=0)
            # Main masonry shaft (0.45 x 0.45m)
            add_box(bm, px - 0.225, px + 0.225, py - 0.225, py + 0.225, 0.38, 3.30, mat_idx=1)
            # Molded colonial capital
            add_box(bm, px - 0.28, px + 0.28, py - 0.28, py + 0.28, 3.30, 3.50, mat_idx=0)

    # 3) Vaulted Arched Lintels (Z: 3.10..4.20) spanning between adjacent pillars on front/rear + ends!
    def add_arch_bay_x(x_left, x_right, cy, half_thick=0.21):
        """Build a genuine curved colonial arch spandrel between x_left and x_right (Z: 3.10..4.20)."""
        span = x_right - x_left
        cx = (x_left + x_right) * 0.5
        rx = span * 0.5
        rz = 0.72  # arch crown reaches Z = 3.10 + 0.72 = 3.82m (leaving solid lintel 3.82..4.20)
        segs = 8
        pts = [(x_left, 4.20), (x_right, 4.20)]
        for i in range(segs + 1):
            ang = math.pi * (i / float(segs))  # 0 (right) -> pi (left)
            ax = cx + rx * math.cos(ang)
            az = 3.10 + rz * math.sin(ang)
            pts.append((ax, az))
        add_prism_extrude_y(bm, cy - half_thick, cy + half_thick, pts, mat_idx=1)

    for py in (-2.0, 2.0):
        for i in range(len(pillar_xs) - 1):
            add_arch_bay_x(pillar_xs[i] + 0.225, pillar_xs[i + 1] - 0.225, py, half_thick=0.21)
        # Continuous top cornice & frieze band (cleanly below roof deck Z=4.14..4.24!)
        add_box(bm, -4.90, 4.90, py - 0.27, py + 0.27, 3.96, 4.13, mat_idx=0)

    # Transverse vaulted end arches at X = +-4.5 (spanning Y: -1.775..+1.775, Z: 3.10..4.20)
    def add_arch_bay_y(y_back, y_front, cx, half_thick=0.21):
        cy = (y_back + y_front) * 0.5
        ry = (y_front - y_back) * 0.5
        rz = 0.74
        segs = 8
        pts = [(y_back, 4.13), (y_front, 4.13)]
        for i in range(segs + 1):
            ang = math.pi * (i / float(segs))
            ay = cy + ry * math.cos(ang)
            az = 3.10 + rz * math.sin(ang)
            pts.append((ay, az))
        add_prism_extrude_x(bm, cx - half_thick, cx + half_thick, pts, mat_idx=1)

    for px in (-4.5, 4.5):
        add_arch_bay_y(-1.775, 1.775, px, half_thick=0.21)
        add_box(bm, px - 0.27, px + 0.27, -2.26, 2.26, 3.96, 4.13, mat_idx=0)

    # Interior transverse ceiling tie-beams across the colonnade gallery
    for px in (-4.5, -1.5, 1.5, 4.5):
        add_box(bm, px - 0.14, px + 0.14, -1.76, 1.76, 3.92, 4.12, mat_idx=0)

    # 4) Low Mossy Brick Crouch Parapet Walls (Z: 0.16..1.12) ONLY in outer front bays (Y=+2.0):
    # X: -4.2..-1.8 and +1.8..+4.2; center bay X: -1.25..+1.25 & ENTIRE rear (Y=-2.0) stay WIDE OPEN!
    for x0, x1 in ((-4.28, -1.72), (1.72, 4.28)):
        add_box(bm, x0, x1, 1.84, 2.16, 0.16, 1.04, mat_idx=0)
        # Beveled weathered stone coping slab on top of crouch parapet (Z: 1.04..1.12)
        add_box(bm, x0 - 0.03, x1 + 0.03, 1.80, 2.20, 1.04, 1.12, mat_idx=1)

    # 5) Tiled / Weathered Colonial Roof (Z: 4.14..4.85) with clean overhanging eaves (zero Z-fighting!)
    add_box(bm, -5.05, 5.05, -2.35, 2.35, 4.135, 4.22, mat_idx=1)
    roof_yz = [(-2.62, 4.16), (2.62, 4.16), (2.52, 4.28), (0.0, 4.85), (-2.52, 4.28)]
    add_prism_extrude_x(bm, -5.25, 5.25, roof_yz, mat_idx=2)
    add_box(bm, -5.28, 5.28, -0.14, 0.14, 4.78, 4.90, mat_idx=2)

    return finalize_and_export_env_glb(
        "IndochinaColonnadeEnterable",
        bm,
        [mat_brick, mat_stucco, mat_roof],
        "indochina_colonnade_enterable.glb",
    )


# ==============================================================================
# 3. INDOCHINA A-FRAME BUNKER ENTERABLE (indochina_bunker_aframe_enterable.glb)
# ==============================================================================

def build_bunker_aframe():
    clean_scene()
    mat_sandbag = make_env_material(
        "Bunker_SandbagBurlap", (0.68, 0.61, 0.45), 0.90,
        "sandbag_burlap_albedo.png", "sandbag_burlap_normal.png", "sandbag_burlap_rough.png", 1.35, 0.80, 0.72
    )
    mat_logs = make_env_material(
        "Bunker_TimberLogs", (0.42, 0.31, 0.22), 0.90,
        "tree_bark_albedo.png", "tree_bark_normal.png", "tree_bark_rough.png", 1.15, 0.82, 0.78
    )
    mat_earth = make_env_material(
        "Bunker_RedEarth", (0.55, 0.31, 0.20), 0.93,
        "red_dirt_albedo.png", "red_dirt_normal.png", "red_dirt_rough.png", 0.90, 0.78, 0.75
    )

    bm = bmesh.new()

    # 1) Interior Packed Laterite Dirt Floor (X: -2.6..+2.6, Y: -2.2..+2.2, Z: 0.0..0.05)
    add_box(bm, -2.60, 2.60, -2.20, 2.20, 0.0, 0.05, mat_idx=2)

    # 2) Heavy Reinforced Timber Logs + Stacked Sandbag A-Frame Side Walls (X = +-2.5, thick 0.45m, Z: 0..2.35)
    # Inner face at X = +-2.275, outer face at X = +-2.725 with battered exterior earth berm + exterior logs
    for sgn in (-1.0, 1.0):
        x_in = sgn * 2.275
        x_out = sgn * 2.725
        add_box(bm, min(x_in, x_out), max(x_in, x_out), -2.20, 2.20, 0.0, 2.34, mat_idx=1)
        # Battered laterite earth revetment skirt outside the side wall
        if sgn < 0:
            berm_xz = [(-3.25, 0.0), (-2.73, 0.0), (-2.73, 1.62)]
        else:
            berm_xz = [(2.73, 0.0), (3.25, 0.0), (2.73, 1.62)]
        add_prism_extrude_y(bm, -2.25, 2.25, berm_xz, mat_idx=2)
        # Exterior exposed timber log courses above the earth berm (Z: 1.68..2.22)
        for lz in (1.72, 1.96, 2.20):
            add_cylinder(bm, (sgn * 2.74, -2.22, lz), (sgn * 2.74, 2.22, lz), 0.11, segments=8, mat_idx=1)

        # Interior vertical & A-frame inclined timber support logs
        for ly in (-1.95, -0.95, 0.0, 0.95, 1.95):
            add_cylinder(bm, (sgn * 2.22, ly, 0.0), (sgn * 2.12, ly, 2.32), 0.11, segments=10, mat_idx=1)
        # Interior horizontal log revetment courses along side wall
        for lz in (0.28, 0.62, 0.96, 1.30, 1.64, 1.98):
            add_cylinder(bm, (sgn * 2.26, -2.18, lz), (sgn * 2.26, 2.18, lz), 0.10, segments=8, mat_idx=1)
        # Top longitudinal eaves log beam
        add_cylinder(bm, (sgn * 2.20, -2.30, 2.30), (sgn * 2.20, 2.30, 2.30), 0.13, segments=10, mat_idx=1)

    # 3) Front Reinforced Breastwork (Z_godot=-2.1 -> Y_bl=+2.1, span Y: +1.90..+2.30):
    # Clean non-overlapping boxes (ZERO coplanar Z-fighting!)
    # - Lower log+sandbag wall: Z: 0.0..1.16m (between side walls X: -2.275..+2.275)
    # - WIDE OPEN HORIZONTAL FIRING SLIT: X: -1.65..+1.65, Z: 1.18..1.72m!
    # - Flank piers: X: -2.275..-1.65 and +1.65..+2.275, Z: 1.16..2.34m
    # - Heavy overhead timber lintel strictly across slit span X: -1.65..+1.65, Z: 1.72..2.34m!
    add_box(bm, -2.27, 2.27, 1.90, 2.30, 0.0, 1.16, mat_idx=0)
    # Timber firing shelf ledge at Z = 1.12..1.18
    add_box(bm, -1.72, 1.72, 1.84, 2.36, 1.12, 1.18, mat_idx=1)
    # Flank piers left & right of open firing slit
    add_box(bm, -2.27, -1.65, 1.90, 2.30, 1.16, 2.34, mat_idx=0)
    add_box(bm,  1.65,  2.27, 1.90, 2.30, 1.16, 2.34, mat_idx=0)
    # Heavy vertical timber slit jamb logs at X = +-1.70
    add_cylinder(bm, (-1.70, 2.10, 0.0), (-1.70, 2.10, 2.34), 0.095, segments=10, mat_idx=1)
    add_cylinder(bm, ( 1.70, 2.10, 0.0), ( 1.70, 2.10, 2.34), 0.095, segments=10, mat_idx=1)
    # Heavy overhead lintel strictly spanning X: -1.65..+1.65 (zero overlap with flank piers!)
    add_box(bm, -1.65, 1.65, 1.90, 2.30, 1.78, 2.34, mat_idx=0)
    add_cylinder(bm, (-2.66, 1.96, 1.78), (2.66, 1.96, 1.78), 0.095, segments=10, mat_idx=1)
    add_cylinder(bm, (-2.66, 2.24, 1.78), (2.66, 2.24, 1.78), 0.095, segments=10, mat_idx=1)

    # Stacked tactile exterior sandbags across front lower breastwork & brow (never intruding into slit Z:1.18..1.72!)
    for row, rz in enumerate((0.14, 0.38, 0.62, 0.86, 1.06)):
        x_shift = 0.24 if (row % 2 == 1) else 0.0
        bx = -2.42 + x_shift
        while bx <= 2.42:
            add_sandbag(bm, bx, 2.38, rz, 0.54, 0.28, 0.22, rot_z=0.04 * math.sin(bx * 2.1), mat_idx=0)
            bx += 0.52
    for row, rz in enumerate((1.92, 2.16)):
        x_shift = 0.22 if (row % 2 == 1) else 0.0
        bx = -2.40 + x_shift
        while bx <= 2.40:
            add_sandbag(bm, bx, 2.38, rz, 0.54, 0.28, 0.22, rot_z=0.03 * math.cos(bx * 1.9), mat_idx=0)
            bx += 0.52

    # 4) Rear Wall with Open Entry Doorway (Z_godot=+2.1 -> Y_bl=-2.1, OPEN X:-0.85..+0.85, Z: 0.0..2.20)
    add_box(bm, -2.27, -0.85, -2.30, -1.90, 0.0, 2.34, mat_idx=0)
    add_box(bm,  0.85,  2.27, -2.30, -1.90, 0.0, 2.34, mat_idx=0)
    add_box(bm, -0.85,  0.85, -2.30, -1.90, 2.20, 2.34, mat_idx=1)  # rear door timber lintel
    add_cylinder(bm, (-0.90, -2.10, 0.0), (-0.90, -2.10, 2.32), 0.095, segments=10, mat_idx=1)
    add_cylinder(bm, ( 0.90, -2.10, 0.0), ( 0.90, -2.10, 2.32), 0.095, segments=10, mat_idx=1)

    # 5) Thick Overhead Timber Log + Packed Earth Roof (Z: 2.25..2.85)
    # Row of heavy horizontal roof logs running along X (visible from bunker interior!)
    ly = -2.10
    while ly <= 2.12:
        add_cylinder(bm, (-2.68, ly, 2.36), (2.68, ly, 2.36), 0.115, segments=8, mat_idx=1)
        ly += 0.24
    # Packed earth mound & roof sandbag cap (Z: 2.42..2.85)
    roof_xz = [(-2.78, 2.42), (2.78, 2.42), (2.25, 2.85), (-2.25, 2.85)]
    add_prism_extrude_y(bm, -2.38, 2.38, roof_xz, mat_idx=2)
    # Perimeter roof sandbags holding earth cap
    for bx in (-2.0, -1.35, -0.70, 0.0, 0.70, 1.35, 2.0):
        add_sandbag(bm, bx, 2.22, 2.52, 0.62, 0.34, 0.24, mat_idx=0)
        add_sandbag(bm, bx, -2.22, 2.52, 0.62, 0.34, 0.24, mat_idx=0)

    return finalize_and_export_env_glb(
        "IndochinaBunkerAFrameEnterable",
        bm,
        [mat_sandbag, mat_logs, mat_earth],
        "indochina_bunker_aframe_enterable.glb",
    )


# ==============================================================================
# CYCLES VISUAL VERIFICATION RENDERER (EXTERIOR 3/4 + INTERIOR FIRING VIEW!)
# ==============================================================================

def _aim_cam(cam, loc, target):
    cam.location = Vector(loc)
    d = (Vector(target) - Vector(loc)).normalized()
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()


def _setup_preview_scene(res_x=768, res_y=432):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 16
    sc.cycles.use_denoising = False
    sc.render.resolution_x = res_x
    sc.render.resolution_y = res_y
    w = bpy.data.worlds.new("KitPreviewWorld")
    w.use_nodes = True
    bg = w.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.45, 0.56, 0.68, 1.0)
        bg.inputs[1].default_value = 1.15
    sc.world = w

    cam_d = bpy.data.cameras.new("KitCam")
    cam_d.clip_start = 0.05
    cam = bpy.data.objects.new("KitCam", cam_d)
    sc.collection.objects.link(cam)
    sc.camera = cam

    l1_d = bpy.data.lights.new("KeySun", "SUN")
    l1_d.energy = 3.5
    l1 = bpy.data.objects.new("KeySun", l1_d)
    sc.collection.objects.link(l1)
    _aim_cam(l1, (8.0, 6.0, 11.0), (0, 0, 1.5))

    l2_d = bpy.data.lights.new("FillSun", "SUN")
    l2_d.energy = 1.3
    l2 = bpy.data.objects.new("FillSun", l2_d)
    sc.collection.objects.link(l2)
    _aim_cam(l2, (-7.0, -8.0, 6.0), (0, 0, 1.5))
    return sc, cam, cam_d


def build_all_enterable_kit(preview_dir=None):
    results = []
    specs = [
        (
            "stilt_house",
            build_stilt_house,
            (8.5, -8.8, 4.6), (0.0, -0.5, 2.2),     # Exterior rear-3/4 showing stair ramp, doorway & windows
            (0.0, -1.2, 2.95), (0.0, 6.0, 2.75),    # Interior standing on elevated deck looking out front firing window!
        ),
        (
            "colonnade",
            build_colonnade,
            (9.8, 8.2, 4.4), (0.0, 0.0, 2.1),       # Exterior front-3/4 showing vaulted arches & outer crouch parapets
            (-3.0, -0.6, 1.45), (-3.0, 6.0, 1.35),  # Interior looking over outer crouch parapet & arches!
        ),
        (
            "bunker_aframe",
            build_bunker_aframe,
            (6.2, 6.4, 3.0), (0.0, 0.2, 1.2),       # Exterior front-3/4 showing sandbags, logs & wide firing slit
            (0.0, -0.8, 1.50), (0.0, 6.0, 1.45),    # Interior eye-level looking straight out wide horizontal firing slit!
        ),
    ]
    for tag, fn, ext_pos, ext_tgt, int_pos, int_tgt in specs:
        obj, out_path = fn()
        results.append(out_path)
        if preview_dir:
            os.makedirs(preview_dir, exist_ok=True)
            sc, cam, cam_d = _setup_preview_scene()
            cam_d.lens = 28.0
            _aim_cam(cam, ext_pos, ext_tgt)
            sc.render.filepath = os.path.join(preview_dir, f"kit_v39_{tag}_ext.png")
            bpy.ops.render.render(write_still=True)

            cam_d.lens = 22.0
            _aim_cam(cam, int_pos, int_tgt)
            sc.render.filepath = os.path.join(preview_dir, f"kit_v39_{tag}_int.png")
            bpy.ops.render.render(write_still=True)
    if preview_dir:
        print(f"[ENV_KIT_PREVIEWS_OK] Rendered 6 exterior+interior previews to {preview_dir}")
    return results


if __name__ == "__main__":
    build_all_enterable_kit()
