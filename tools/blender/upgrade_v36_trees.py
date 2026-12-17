import bpy
import bmesh
import math
import os
import random
import struct
import json
import numpy as np
from mathutils import Vector, Matrix, Euler

PROJECT_ROOT = r"C:\ChienTruongTayNam77_FPS"
ENV_DIR = os.path.join(PROJECT_ROOT, "assets", "models", "env")
PBR_DIR = os.path.join(PROJECT_ROOT, "assets", "textures", "pbr")
FOL_DIR = os.path.join(PROJECT_ROOT, "assets", "textures", "foliage")


def srgb_to_lin(c):
    if c <= 0.04045:
        return c / 12.92
    return ((c + 0.055) / 1.055) ** 2.4


def srgb(r, g, b):
    return (srgb_to_lin(r), srgb_to_lin(g), srgb_to_lin(b))


def clean_scene():
    if bpy.context.object and bpy.context.object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for col in (bpy.data.meshes, bpy.data.materials, bpy.data.images):
        for item in list(col):
            if item.users == 0:
                col.remove(item)


def dilate_alpha_edges(png_path, out_path, iters=6, alpha_thresh=0.10):
    """Bleed leaf RGB colors into fully transparent border pixels so mipmaps never get white/blue halos!"""
    im = bpy.data.images.load(png_path, check_existing=False)
    w, h = im.size[0], im.size[1]
    arr = np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4)
    rgb = arr[:, :, :3].copy()
    alpha = arr[:, :, 3]
    valid = alpha >= alpha_thresh
    for _ in range(iters):
        if valid.all():
            break
        acc = np.zeros_like(rgb)
        cnt = np.zeros(alpha.shape, dtype=np.float32)
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (-1, 1), (1, -1), (1, 1)):
            sr = np.roll(np.roll(rgb, dy, axis=0), dx, axis=1)
            sv = np.roll(np.roll(valid, dy, axis=0), dx, axis=1)
            acc += sr * sv[:, :, None]
            cnt += sv.astype(np.float32)
        fill = (~valid) & (cnt > 0)
        if not fill.any():
            break
        rgb[fill] = acc[fill] / cnt[fill, None]
        valid[fill] = True
    arr[:, :, :3] = np.clip(rgb, 0.0, 1.0)
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    out_im = bpy.data.images.new(os.path.basename(out_path), width=w, height=h, alpha=True)
    out_im.colorspace_settings.name = "sRGB"
    out_im.pixels.foreach_set(arr.ravel())
    out_im.filepath_raw = out_path
    out_im.file_format = "PNG"
    out_im.save()
    bpy.data.images.remove(out_im)
    bpy.data.images.remove(im)
    return out_path


def _find_tex(prefix, kind):
    if not prefix:
        return None
    for ext in ("png", "jpg", "jpeg"):
        p = os.path.join(PBR_DIR, f"{prefix}_{kind}.{ext}")
        if os.path.isfile(p):
            return p
    return None


def _load_img(path, colorspace="sRGB", max_sz=512):
    im = bpy.data.images.load(path, check_existing=True)
    im.colorspace_settings.name = colorspace
    if im.size[0] > max_sz or im.size[1] > max_sz:
        scale = max_sz / float(max(im.size[0], im.size[1]))
        im.scale(max(4, int(im.size[0] * scale)), max(4, int(im.size[1] * scale)))
    im.pack()
    return im


def make_bark_mat(name, prefix, tint_srgb=(0.76, 0.68, 0.58), rough_val=0.88, normal_str=1.35, use_albedo=True):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.use_backface_culling = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Metallic"].default_value = 0.0
    tint = srgb(*tint_srgb)

    alb_p = _find_tex(prefix, "albedo") if use_albedo else None
    if alb_p:
        ta = nt.nodes.new("ShaderNodeTexImage")
        ta.image = _load_img(alb_p, "sRGB", 512)
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs["Factor"].default_value = 1.0
        mix.inputs["B"].default_value = (*tint, 1.0)
        nt.links.new(ta.outputs["Color"], mix.inputs["A"])
        nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
    else:
        bsdf.inputs["Base Color"].default_value = (*tint, 1.0)

    rgh_p = _find_tex(prefix, "rough")
    if rgh_p:
        tr = nt.nodes.new("ShaderNodeTexImage")
        tr.image = _load_img(rgh_p, "Non-Color", 512)
        mr = nt.nodes.new("ShaderNodeMapRange")
        mr.inputs["To Min"].default_value = max(0.45, rough_val - 0.14)
        mr.inputs["To Max"].default_value = min(0.98, rough_val + 0.08)
        nt.links.new(tr.outputs["Color"], mr.inputs["Value"])
        nt.links.new(mr.outputs["Result"], bsdf.inputs["Roughness"])
    else:
        bsdf.inputs["Roughness"].default_value = rough_val

    nrm_p = _find_tex(prefix, "normal")
    if nrm_p:
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = _load_img(nrm_p, "Non-Color", 512)
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nm.inputs["Strength"].default_value = normal_str
        nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def make_foliage_mat(name, png_path, tint_srgb=(0.90, 0.96, 0.80), rough_val=0.80):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.use_backface_culling = False
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["Roughness"].default_value = rough_val
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = _load_img(png_path, "sRGB", 512)
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = "MULTIPLY"
    mix.inputs["Factor"].default_value = 1.0
    mix.inputs["B"].default_value = (*srgb(*tint_srgb), 1.0)
    nt.links.new(tex.outputs["Color"], mix.inputs["A"])
    nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
    nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    return mat


def add_tube(bm, pts_r, segs=8, mat_idx=0, uv_v_scale=0.55, cap_tip=False, cap_base=False, ridge_rings=False):
    """Build a continuous curved, smoothly tapered tube along a list of (Vector, radius) points with clean cylindrical UVs."""
    uv_layer = bm.loops.layers.uv.verify()
    rings = []
    v_acc = 0.0
    prev_t = None
    prev_n = None
    for i, (pt, rad) in enumerate(pts_r):
        p = Vector(pt)
        if i == 0:
            t = (Vector(pts_r[1][0]) - p).normalized()
        elif i == len(pts_r) - 1:
            t = (p - Vector(pts_r[i - 1][0])).normalized()
        else:
            t = (Vector(pts_r[i + 1][0]) - Vector(pts_r[i - 1][0])).normalized()
        if t.length < 1e-6:
            t = Vector((0, 0, 1))
        if prev_n is None:
            ref = Vector((1, 0, 0)) if abs(t.x) < 0.85 else Vector((0, 1, 0))
            n = (ref - t * ref.dot(t)).normalized()
        else:
            # Parallel transport to avoid twists
            q = prev_t.rotation_difference(t)
            n = (q @ prev_n).normalized()
        b = t.cross(n).normalized()
        prev_t, prev_n = t, n
        if i > 0:
            v_acc += (p - Vector(pts_r[i - 1][0])).length * uv_v_scale
        ring = []
        r_eff = rad * (1.16 if (ridge_rings and 0 < i < len(pts_r) - 1 and i % 1 == 0) else 1.0)
        for s in range(segs):
            ang = (s / float(segs)) * math.tau
            offset = (n * math.cos(ang) + b * math.sin(ang)) * rad
            ring.append(bm.verts.new(p + offset))
        rings.append((ring, v_acc, p, n, b, t, rad))

    for i in range(len(rings) - 1):
        r0, v0 = rings[i][0], rings[i][1]
        r1, v1 = rings[i + 1][0], rings[i + 1][1]
        for s in range(segs):
            sn = (s + 1) % segs
            u0 = s / float(segs)
            u1 = (s + 1) / float(segs)
            f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            f.material_index = mat_idx
            f.smooth = True
            for lp, uv in zip(f.loops, ((u0, v0), (u1, v0), (u1, v1), (u0, v1))):
                lp[uv_layer].uv = uv
        if ridge_rings and 0 < i < len(rings) - 2:
            # Subtle raised bamboo node collar ring
            _, vc, pc, nc, bc, tc, radc = rings[i + 1]
            c_pts = [
                (pc - tc * 0.030, radc * 0.99),
                (pc - tc * 0.008, radc * 1.18),
                (pc + tc * 0.008, radc * 1.18),
                (pc + tc * 0.030, radc * 0.99),
            ]
            add_tube(bm, c_pts, segs=segs, mat_idx=mat_idx, uv_v_scale=uv_v_scale, ridge_rings=False)

    if cap_base:
        f = bm.faces.new(list(reversed(rings[0][0])))
        f.material_index = mat_idx
        f.smooth = False
    if cap_tip:
        f = bm.faces.new(rings[-1][0])
        f.material_index = mat_idx
        f.smooth = True
    return rings


def add_curved_leaf_card(bm, width, height, center, rot_euler, mat_idx=1, bend=0.28, anchor_bottom=False):
    """Create a 2x2 arched leaf-branch card (8 tris) so foliage always has lush 3D volume from every angle."""
    uv_layer = bm.loops.layers.uv.verify()
    m = Matrix.Translation(center) @ Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    grid = []
    for iy in range(3):
        ty = iy / 2.0
        y = ty * height if anchor_bottom else (ty - 0.5) * height
        row = []
        for ix in range(3):
            tx = ix / 2.0
            x = (tx - 0.5) * width
            # Gentle cup/dome arch in Z so card never looks like a flat billboard
            dx = (tx - 0.5) * 2.0
            dy = (ty - 0.5) * 2.0
            z = -bend * (dx * dx * 0.45 + dy * dy * 0.55)
            row.append((bm.verts.new(m @ Vector((x, y, z))), tx, ty))
        grid.append(row)
    for iy in range(2):
        for ix in range(2):
            v00, u00, w00 = grid[iy][ix]
            v10, u10, w10 = grid[iy][ix + 1]
            v11, u11, w11 = grid[iy + 1][ix + 1]
            v01, u01, w01 = grid[iy + 1][ix]
            f = bm.faces.new((v00, v10, v11, v01))
            f.material_index = mat_idx
            f.smooth = True
            for lp, uv in zip(f.loops, ((u00, w00), (u10, w10), (u11, w11), (u01, w01))):
                lp[uv_layer].uv = uv


def add_palm_frond(bm, width, length, origin, yaw_rad, start_elev_rad, droop_drop, mat_idx=1, segs_len=4):
    """V-folded gracefully arching palm frond anchored strictly at origin, drooping naturally downward (-Z)."""
    uv_layer = bm.loops.layers.uv.verify()
    dir_xy = Vector((math.cos(yaw_rad), math.sin(yaw_rad), 0.0))
    side_xy = Vector((-math.sin(yaw_rad), math.cos(yaw_rad), 0.0))
    up_z = Vector((0.0, 0.0, 1.0))
    rows = []
    for i in range(segs_len + 1):
        t = i / float(segs_len)
        # Parabolic arch: rises initially along start_elev_rad, then arches gracefully downward
        horiz = math.cos(start_elev_rad) * length * t
        vert = math.sin(start_elev_rad) * length * t - droop_drop * (t ** 1.85)
        spine = Vector(origin) + dir_xy * horiz + up_z * vert
        # Width tapers at base & tip; V-fold dips slightly downward at outer leaflet edges so frond reads 3D from side!
        w_half = width * 0.5 * (0.28 + 0.72 * math.sin(t * math.pi) ** 0.55)
        v_dip = width * 0.20 * math.sin(t * math.pi) ** 0.7
        vl = bm.verts.new(spine - side_xy * w_half - up_z * v_dip)
        vm = bm.verts.new(spine + up_z * (v_dip * 0.25))
        vr = bm.verts.new(spine + side_xy * w_half - up_z * v_dip)
        rows.append((vl, vm, vr, t))
    for i in range(segs_len):
        l0, m0, r0, t0 = rows[i]
        l1, m1, r1, t1 = rows[i + 1]
        fl = bm.faces.new((l0, m0, m1, l1))
        fl.material_index = mat_idx
        fl.smooth = True
        for lp, uv in zip(fl.loops, ((0.0, t0), (0.5, t0), (0.5, t1), (0.0, t1))):
            lp[uv_layer].uv = uv
        fr = bm.faces.new((m0, r0, r1, m1))
        fr.material_index = mat_idx
        fr.smooth = True
        for lp, uv in zip(fr.loops, ((0.5, t0), (1.0, t0), (1.0, t1), (0.5, t1))):
            lp[uv_layer].uv = uv


def patch_glb_alpha_mask(glb_path, cutoff=0.38):
    """Deterministically enforce glTF alphaMode=MASK (not BLEND!) and doubleSided=true on foliage materials."""
    data = open(glb_path, "rb").read()
    magic, ver, _ = struct.unpack_from("<III", data, 0)
    assert magic == 0x46546C67
    jlen = struct.unpack_from("<I", data, 12)[0]
    j = json.loads(data[20:20 + jlen].decode("utf-8"))
    boff = 20 + jlen
    blen = struct.unpack_from("<I", data, boff)[0]
    bdata = data[boff + 8:boff + 8 + blen]
    for m in j.get("materials", []):
        nm = (m.get("name", "") or "").lower()
        if any(k in nm for k in ("leaf", "frond", "foliage", "fern", "canopy")):
            m["alphaMode"] = "MASK"
            m["alphaCutoff"] = cutoff
            m["doubleSided"] = True
            pbr = m.setdefault("pbrMetallicRoughness", {})
            pbr["metallicFactor"] = 0.0
        else:
            m["alphaMode"] = "OPAQUE"
            m.pop("alphaCutoff", None)
    new_j = json.dumps(j, separators=(",", ":")).encode("utf-8")
    while len(new_j) % 4 != 0:
        new_j += b" "
    total = 12 + 8 + len(new_j) + 8 + len(bdata)
    with open(glb_path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, total))
        f.write(struct.pack("<II", len(new_j), 0x4E4F534A))
        f.write(new_j)
        f.write(struct.pack("<II", len(bdata), 0x004E4942))
        f.write(bdata)


def export_single(obj, out_path, cutoff=0.38):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_animations=False,
        export_image_format="AUTO",
        export_jpeg_quality=86,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
    )
    patch_glb_alpha_mask(out_path, cutoff=cutoff)
    print(f"[TREE_OK] {os.path.basename(out_path)}: {os.path.getsize(out_path)/1024:.1f} KB, polys={len(obj.data.polygons)}")


def build_tree_dipterocarp(leaf_png):
    clean_scene()
    mat_bark = make_bark_mat("V2_TreeBark", "tree_bark", tint_srgb=(0.68, 0.58, 0.46), rough_val=0.92, normal_str=1.55)
    mat_leaf = make_foliage_mat("V2_LeafDipterocarp", leaf_png, tint_srgb=(0.86, 0.94, 0.72), rough_val=0.78)
    bm = bmesh.new()
    rng = random.Random(7801)

    # 1. Continuous curved tapered main trunk (rooted deep at z=-0.30, ending at z=7.4 INSIDE canopy!)
    trunk_pts = [
        (Vector((0.00, 0.00, -0.35)), 0.52),
        (Vector((0.02, -0.01, 0.90)), 0.39),
        (Vector((0.05, 0.02, 2.50)), 0.33),
        (Vector((0.02, 0.05, 4.20)), 0.28),
        (Vector((-0.03, 0.04, 5.65)), 0.23),
        (Vector((-0.02, 0.02, 6.80)), 0.16),
        (Vector((0.00, 0.00, 7.65)), 0.09),
    ]
    add_tube(bm, trunk_pts, segs=12, mat_idx=0, uv_v_scale=0.52, cap_base=False, cap_tip=True)

    def trunk_center_at(z):
        for i in range(len(trunk_pts) - 1):
            p0, r0 = trunk_pts[i]
            p1, r1 = trunk_pts[i + 1]
            if p0.z <= z <= p1.z:
                t = (z - p0.z) / max(1e-5, p1.z - p0.z)
                return p0.lerp(p1, t), r0 + (r1 - r0) * t
        return trunk_pts[-1]

    # 2. Five organic flared buttress roots smoothly emerging from the lower trunk into the ground
    for k in range(5):
        ang = math.radians(k * 72.0 + 14.0 + rng.uniform(-8, 8))
        d = Vector((math.cos(ang), math.sin(ang), 0.0))
        r_pts = [
            (Vector((0, 0, 1.85)) + d * 0.14, 0.08),
            (Vector((0, 0, 1.15)) + d * 0.28, 0.14),
            (Vector((0, 0, 0.45)) + d * 0.48, 0.18),
            (Vector((0, 0, -0.25)) + d * 0.72, 0.20),
        ]
        add_tube(bm, r_pts, segs=7, mat_idx=0, uv_v_scale=0.65)

    # 3. Six primary ascending limbs rooted STRICTLY inside trunk center, each terminating inside a foliage cluster!
    canopy_clusters = []  # (Vector center, float radius)
    limb_specs = [
        (4.85, 22.0,  2.55, 7.15, 0.145),
        (5.05, 138.0, 2.45, 7.35, 0.140),
        (5.25, 252.0, 2.50, 7.20, 0.140),
        (5.75, 82.0,  2.35, 7.95, 0.125),
        (5.95, 198.0, 2.40, 8.10, 0.125),
        (6.20, 314.0, 2.25, 8.25, 0.120),
    ]
    for z0, az_deg, reach, z_tip, r0 in limb_specs:
        base, _ = trunk_center_at(z0)
        az = math.radians(az_deg)
        d = Vector((math.cos(az), math.sin(az), 0.0))
        side = Vector((-math.sin(az), math.cos(az), 0.0))
        p0 = base + d * 0.02
        p1 = base + d * (reach * 0.38) + Vector((0, 0, (z_tip - z0) * 0.42)) + side * rng.uniform(-0.14, 0.14)
        p2 = base + d * (reach * 0.74) + Vector((0, 0, (z_tip - z0) * 0.78)) + side * rng.uniform(-0.16, 0.16)
        p3 = base + d * reach + Vector((0, 0, z_tip - z0))
        add_tube(bm, [(p0, r0), (p1, r0 * 0.74), (p2, r0 * 0.48), (p3, 0.032)], segs=7, mat_idx=0, uv_v_scale=0.65, cap_tip=True)
        canopy_clusters.append((p3 + Vector((0, 0, 0.45)), 2.85))
        canopy_clusters.append((p2 + Vector((0, 0, 0.55)), 2.55))

        # Two smaller upward-forked twigs from p1 and p2 (ending strictly inside foliage!)
        for sgn, src, z_add in ((-1.0, p1, 0.95), (1.0, p2, 0.75)):
            t_dir = (d * 0.75 + side * (sgn * 0.66)).normalized()
            tp_mid = src + t_dir * 0.55 + Vector((0, 0, z_add * 0.55))
            tp_end = src + t_dir * 1.05 + Vector((0, 0, z_add))
            add_tube(bm, [(src, r0 * 0.42), (tp_mid, r0 * 0.25), (tp_end, 0.018)], segs=5, mat_idx=0, uv_v_scale=0.75, cap_tip=True)
            canopy_clusters.append((tp_end + Vector((0, 0, 0.35)), 2.35))

    # 4. Central crown leaders inside the upper dome (ending at z=9.0, canopy covers up to z=11.0!)
    top_base, _ = trunk_center_at(6.65)
    for k in range(3):
        az = math.radians(k * 120.0 + 40.0)
        d = Vector((math.cos(az), math.sin(az), 0.0))
        c1 = top_base + d * 0.45 + Vector((0, 0, 1.05))
        c2 = top_base + d * 0.95 + Vector((0, 0, 2.05))
        add_tube(bm, [(top_base, 0.115), (c1, 0.068), (c2, 0.022)], segs=6, mat_idx=0, uv_v_scale=0.70, cap_tip=True)
        canopy_clusters.append((c2 + Vector((0, 0, 0.55)), 2.95))
    canopy_clusters.append((Vector((0.0, 0.0, 9.75)), 3.25))
    canopy_clusters.append((Vector((0.0, 0.0, 8.65)), 3.30))

    # 5. Lush curved alpha-cutout leaf cards enveloping EVERY limb tip & crown fork (zero bare stubs visible!)
    for idx, (ctr, sz) in enumerate(canopy_clusters):
        # 4 intersecting domed cards per cluster at varied azimuth/pitch
        for j in range(4):
            yaw = rng.uniform(0, math.tau)
            pitch = rng.uniform(-0.85, 0.85)
            roll = rng.uniform(-0.65, 0.65)
            jitter = Vector((rng.uniform(-0.42, 0.42), rng.uniform(-0.42, 0.42), rng.uniform(-0.22, 0.42)))
            w = sz * rng.uniform(0.86, 1.16)
            h = sz * rng.uniform(0.86, 1.16)
            add_curved_leaf_card(bm, w, h, ctr + jitter, (pitch, roll, yaw), mat_idx=1, bend=0.30)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("TreeDipterocarp")
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat_bark)
    mesh.materials.append(mat_leaf)
    obj = bpy.data.objects.new("TreeDipterocarp", mesh)
    bpy.context.collection.objects.link(obj)
    export_single(obj, os.path.join(ENV_DIR, "tree_dipterocarp.glb"), cutoff=0.38)


def build_tree_palm(frond_png):
    clean_scene()
    mat_bark = make_bark_mat("V2_PalmBark", "palm_bark", tint_srgb=(0.68, 0.58, 0.46), rough_val=0.90, normal_str=1.50)
    mat_frond = make_foliage_mat("V2_LeafPalm", frond_png, tint_srgb=(0.86, 0.94, 0.70), rough_val=0.78)
    bm = bmesh.new()
    rng = random.Random(7802)

    # Graceful curved continuous ringed trunk (rooted at z=-0.30, ending at z=9.05)
    pts = []
    segs = 11
    for i in range(segs + 1):
        t = i / float(segs)
        z = -0.30 + t * 9.35
        lean_x = 0.68 * (t ** 1.75)
        lean_y = 0.14 * math.sin(t * math.pi)
        # Flared root base tapering smoothly upward
        rad = 0.29 * ((1.0 - t) ** 0.45) + 0.08 * (max(0.0, 1.0 - t * 6.0) ** 2)
        rad = max(0.115, rad)
        pts.append((Vector((lean_x, lean_y, z)), rad))
    add_tube(bm, pts, segs=12, mat_idx=0, uv_v_scale=0.65, cap_tip=True)

    apex = pts[-1][0]
    # Fibrous bulbous crownshaft collar right beneath the fronds
    cs_pts = [
        (apex - Vector((0.02, 0, 0.35)), 0.13),
        (apex - Vector((0.01, 0, 0.10)), 0.21),
        (apex + Vector((0.0, 0, 0.16)), 0.19),
        (apex + Vector((0.0, 0, 0.36)), 0.08),
    ]
    add_tube(bm, cs_pts, segs=10, mat_idx=0, uv_v_scale=0.9, cap_tip=True)

    # 22 lush V-folded drooping palm fronds in 3 natural botanical tiers!
    tiers = [
        (8, 0.02, math.radians(16), 3.65, 2.35, 1.45),  # Lower gracefully drooping skirt
        (8, 0.12, math.radians(38), 3.45, 2.05, 1.40),  # Mid spreading crown
        (6, 0.22, math.radians(60), 2.85, 1.45, 1.25),  # Upper arching plume
    ]
    for ti, (cnt, z_off, elev, length, droop, width) in enumerate(tiers):
        for i in range(cnt):
            yaw = (i / float(cnt)) * math.tau + ti * 0.42 + rng.uniform(-0.14, 0.14)
            add_palm_frond(
                bm,
                width * rng.uniform(0.92, 1.08),
                length * rng.uniform(0.92, 1.08),
                apex + Vector((0, 0, z_off)),
                yaw,
                elev + rng.uniform(-0.08, 0.08),
                droop * rng.uniform(0.90, 1.12),
                mat_idx=1,
                segs_len=4,
            )

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("TreePalm")
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat_bark)
    mesh.materials.append(mat_frond)
    obj = bpy.data.objects.new("TreePalm", mesh)
    bpy.context.collection.objects.link(obj)
    export_single(obj, os.path.join(ENV_DIR, "tree_palm.glb"), cutoff=0.35)


def build_bamboo_cluster(leaf_png):
    clean_scene()
    # Natural muted olive-sage bamboo culms (NOT neon lime-green!)
    mat_bamboo = make_bark_mat("V2_Bamboo", "palm_bark", tint_srgb=(0.30, 0.36, 0.18), rough_val=0.62, normal_str=0.55, use_albedo=False)
    mat_leaf = make_foliage_mat("V2_LeafBamboo", leaf_png, tint_srgb=(0.80, 0.90, 0.64), rough_val=0.78)
    bm = bmesh.new()
    rng = random.Random(7803)

    stalks = [
        (-0.28, -0.18, 6.2, 215.0, 0.85, 0.052),
        ( 0.24, -0.22, 6.8, 315.0, 0.92, 0.054),
        ( 0.00,  0.22, 6.4,  88.0, 0.80, 0.050),
        (-0.22,  0.26, 5.5, 145.0, 0.78, 0.046),
        ( 0.30,  0.14, 5.9,  25.0, 0.88, 0.048),
        (-0.04, -0.02, 7.1, 270.0, 0.52, 0.055),
        ( 0.10, -0.08, 5.3,  55.0, 0.72, 0.044),
    ]
    for sx, sy, h, az_deg, arch, r_base in stalks:
        az = math.radians(az_deg)
        d = Vector((math.cos(az), math.sin(az), 0.0))
        pts = []
        nseg = 8
        for i in range(nseg + 1):
            t = i / float(nseg)
            p = Vector((sx, sy, -0.20 + t * (h + 0.20))) + d * (arch * (t ** 1.95))
            r = r_base * (1.0 - 0.58 * t)
            pts.append((p, r))
        add_tube(bm, pts, segs=7, mat_idx=0, uv_v_scale=0.85, cap_tip=True, ridge_rings=True)

        # Feathery leaf clusters along upper 48% of each bamboo culm (hiding tips completely!)
        for t_node in (0.54, 0.68, 0.82, 0.94, 1.00):
            fi = t_node * nseg
            i0 = min(nseg - 1, int(fi))
            frac = fi - i0
            np_pos = pts[i0][0].lerp(pts[i0 + 1][0], frac)
            for j in range(2 if t_node < 0.85 else 3):
                yaw = az + rng.uniform(-1.9, 1.9)
                pitch = rng.uniform(-0.65, 0.75)
                roll = rng.uniform(-0.55, 0.55)
                sz = rng.uniform(1.75, 2.35)
                off = Vector((math.cos(yaw), math.sin(yaw), 0.0)) * rng.uniform(0.18, 0.48) + Vector((0, 0, rng.uniform(-0.1, 0.3)))
                add_curved_leaf_card(bm, sz, sz * 0.9, np_pos + off, (pitch, roll, yaw), mat_idx=1, bend=0.25)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("BambooCluster")
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat_bamboo)
    mesh.materials.append(mat_leaf)
    obj = bpy.data.objects.new("BambooCluster", mesh)
    bpy.context.collection.objects.link(obj)
    export_single(obj, os.path.join(ENV_DIR, "bamboo_cluster.glb"), cutoff=0.38)


def main():
    tmp_fol = os.path.join(PROJECT_ROOT, "tools", "blender", "_tmp_fol")
    os.makedirs(tmp_fol, exist_ok=True)
    dip_src = os.path.join(FOL_DIR, "dipterocarp_branch.png")
    palm_src = os.path.join(FOL_DIR, "palm_frond.png")
    dip_clean = dilate_alpha_edges(dip_src, os.path.join(tmp_fol, "dipterocarp_branch.png"))
    palm_clean = dilate_alpha_edges(palm_src, os.path.join(tmp_fol, "palm_frond.png"))
    build_tree_dipterocarp(dip_clean)
    build_tree_palm(palm_clean)
    build_bamboo_cluster(dip_clean)
    print("[V36_TREES_COMPLETE]")


if __name__ == "__main__":
    main()
