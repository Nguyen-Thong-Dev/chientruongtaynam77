"""
Stage B v4.0.0 Historical 1977 Xa Mat 3D Asset Builder (Department 2: art-blender-lead).
Gate 1 Approved Site Dossier Section 6.1 Deliverables (assets/packs/pack_ch01_xa_mat/models/):
  A1. flagpole_xamat_1977.glb      (<= 1,800 tris, <= 2 mats, flag alphaMode=MASK, doubleSided=true)
  A2. border_gate_1977.glb         (<= 2,500 tris, <= 2 mats, >= 8.6m x 3.4m walkable central opening)
  A3. border_milestone_1977.glb    (<=   900 tris,    1 mat,  obelisk 0.55x0.55x1.25m + 22B km post)
  A4. truck_cargo_1977_static.glb  (<= 4,500 tris, <= 3 mats, 6.6x2.35x2.85m, hood -Z, open rear +Z)
  A5. xamat_microprops_atlas.glb   (<= 2,400 tris,    1 mat 1024px atlas, 7 storytelling props)
  A6. prop_medic_notebook.glb      (<=   600 tris, <= 2 mats, ~0.16x0.22m open notebook + stub pencil)

Coordinate Convention (Blender -> Godot glTF export_yup=True):
  X_blender = +X_godot (East / Right)
  Y_blender = -Z_godot (+Y Blender = -Z Godot FRONT/NORTH; -Y Blender = +Z Godot REAR/SOUTH)
  Z_blender = +Y_godot (+Z Blender = +Y Godot UP; grounded at Z_blender = 0.0)

Pipeline Rules Enforced:
  - NEVER calls bpy.ops.wm.read_factory_settings().
  - Anti-Toy PBR: weathered roughness 0.58-0.88 (paper/wood/concrete/cloth/olive paint),
    lossless PNG for ALL ORM/metallicRoughness, normal, and alpha textures;
    ICC-free baseline JPEG (q=88, subsampling=0) for opaque sRGB albedos.
  - Post-export glTF 2.0 binary sanitizer verifies lossless PNG non-color maps and patches
    flagpole_xamat_1977.glb flag material to alphaMode="MASK", doubleSided=true (never BLEND).
"""

import json
import math
import os
import struct
import subprocess
import sys
import tempfile

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector

PROJECT_ROOT = r"C:\ChienTruongTayNam77_FPS"
OUT_DIR = os.path.join(PROJECT_ROOT, "assets", "packs", "pack_ch01_xa_mat", "models")
TEX_TMP_DIR = os.path.join(tempfile.gettempdir(), "cttn77_v40_ch01_tex")


# ==============================================================================
# SCENE CLEANUP & PROCEDURAL NOISE / PBR IMAGE HELPERS
# ==============================================================================

def clean_scene():
    """Clean scene objects & unused data-blocks safely without read_factory_settings()."""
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


def _srgb_hex(hex_str):
    h = hex_str.lstrip("#")
    return np.array(
        [int(h[0:2], 16) / 255.0, int(h[2:4], 16) / 255.0, int(h[4:6], 16) / 255.0],
        dtype=np.float32,
    )


def _smoothstep(e0, e1, x):
    t = np.clip((x - e0) / np.maximum(e1 - e0, 1e-6), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def _value_noise_2d(h, w, cell, seed):
    rng = np.random.default_rng(seed)
    gh = max(2, h // cell + 2)
    gw = max(2, w // cell + 2)
    grid = rng.uniform(0.0, 1.0, (gh, gw)).astype(np.float32)
    grid[-1, :] = grid[0, :]
    grid[:, -1] = grid[:, 0]
    ys = np.linspace(0.0, gh - 1.0001, h, dtype=np.float32)
    xs = np.linspace(0.0, gw - 1.0001, w, dtype=np.float32)
    yi = ys.astype(np.int32)
    xi = xs.astype(np.int32)
    fy = ys - yi
    fx = xs - xi
    sy = fy * fy * (3.0 - 2.0 * fy)
    sx = fx * fx * (3.0 - 2.0 * fx)
    c00 = grid[yi[:, None], xi[None, :]]
    c10 = grid[yi[:, None], xi[None, :] + 1]
    c01 = grid[yi[:, None] + 1, xi[None, :]]
    c11 = grid[yi[:, None] + 1, xi[None, :] + 1]
    top = c00 * (1.0 - sx[None, :]) + c10 * sx[None, :]
    bot = c01 * (1.0 - sx[None, :]) + c11 * sx[None, :]
    return top * (1.0 - sy[:, None]) + bot * sy[:, None]


def _fbm_2d(h, w, cells=(64, 32, 16, 8), weights=(0.45, 0.28, 0.17, 0.10), seed=101):
    out = np.zeros((h, w), dtype=np.float32)
    wsum = 0.0
    for idx, (c, wt) in enumerate(zip(cells, weights)):
        out += _value_noise_2d(h, w, c, seed + idx * 97) * wt
        wsum += wt
    return out / max(wsum, 1e-6)


def _height_to_normal(height_map, strength=2.4):
    gx = (np.roll(height_map, -1, axis=1) - np.roll(height_map, 1, axis=1)) * 0.5 * strength
    gy = (np.roll(height_map, -1, axis=0) - np.roll(height_map, 1, axis=0)) * 0.5 * strength
    nz = np.ones_like(height_map, dtype=np.float32)
    nx = -gx
    ny = -gy
    inv_l = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    nrm = np.empty((height_map.shape[0], height_map.shape[1], 3), dtype=np.float32)
    nrm[:, :, 0] = nx * inv_l * 0.5 + 0.5
    nrm[:, :, 1] = ny * inv_l * 0.5 + 0.5
    nrm[:, :, 2] = nz * inv_l * 0.5 + 0.5
    return np.clip(nrm, 0.0, 1.0)


def _downsample_2x(arr):
    h, w = arr.shape[0], arr.shape[1]
    if arr.ndim == 3:
        return arr.reshape(h // 2, 2, w // 2, 2, arr.shape[2]).mean(axis=(1, 3)).astype(np.float32)
    return arr.reshape(h // 2, 2, w // 2, 2).mean(axis=(1, 3)).astype(np.float32)


def _dilate_alpha_rgb(rgba, iters=8, thresh=0.45):
    """Bleed opaque RGB outward into transparent pixels so alpha cutouts never get halos."""
    rgb = rgba[:, :, :3].copy()
    alpha = rgba[:, :, 3]
    valid = alpha >= thresh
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
    out = rgba.copy()
    out[:, :, :3] = np.clip(rgb, 0.0, 1.0)
    return out


def _render_text_mask_pil(w, h, items, name="txt"):
    """
    Render crisp Vietnamese typography via system Python + Pillow into a bottom-up float32 [H, W] mask.
    items: list of dicts with keys: text, x, y, size, font ('arialbd'|'timesbd'|'timesi'|'consolab'),
           anchor ('mm'|'lm'|'la'), stroke (int, optional).
    Coordinates (x, y) are standard top-down pixels [0..w, 0..h]; returned mask is Blender bottom-up!
    """
    os.makedirs(TEX_TMP_DIR, exist_ok=True)
    out_png = os.path.join(TEX_TMP_DIR, f"_txt_{name}.png")
    payload = {"w": int(w), "h": int(h), "out": out_png, "items": items}
    py_code = r"""
import json, os, sys
from PIL import Image, ImageDraw, ImageFont
cfg = json.loads(sys.argv[1])
im = Image.new("L", (cfg["w"], cfg["h"]), 0)
dr = ImageDraw.Draw(im)
font_map = {
    "arialbd": r"C:\Windows\Fonts\arialbd.ttf",
    "arial": r"C:\Windows\Fonts\arial.ttf",
    "timesbd": r"C:\Windows\Fonts\timesbd.ttf",
    "timesi": r"C:\Windows\Fonts\timesi.ttf",
    "times": r"C:\Windows\Fonts\times.ttf",
    "consolab": r"C:\Windows\Fonts\consolab.ttf",
}
for it in cfg["items"]:
    fp = font_map.get(it.get("font", "arialbd"), r"C:\Windows\Fonts\arialbd.ttf")
    sz = int(it.get("size", 42))
    try:
        fnt = ImageFont.truetype(fp, sz) if os.path.exists(fp) else ImageFont.load_default()
    except Exception:
        fnt = ImageFont.load_default()
    anchor = it.get("anchor", "mm")
    stroke = int(it.get("stroke", 0))
    fill = int(it.get("fill", 255))
    dr.text((it["x"], it["y"]), it["text"], font=fnt, fill=fill, anchor=anchor, stroke_width=stroke, stroke_fill=fill)
im.save(cfg["out"], "PNG")
"""
    try:
        subprocess.run(
            ["python", "-c", py_code, json.dumps(payload, ensure_ascii=False)],
            check=True,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
        )
        im = bpy.data.images.load(out_png, check_existing=False)
        px = np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4)[:, :, 0]
        bpy.data.images.remove(im)
        return np.clip(px, 0.0, 1.0)
    except Exception as exc:
        print(f"[WARN] Pillow text render fallback ({name}): {exc}")
        return np.zeros((h, w), dtype=np.float32)


def _save_and_pack_image(name, arr, colorspace="sRGB", fmt="PNG", quality=88):
    os.makedirs(TEX_TMP_DIR, exist_ok=True)
    if arr.ndim == 2:
        h, w = arr.shape
        rgba = np.ones((h, w, 4), dtype=np.float32)
        rgba[:, :, 0] = arr
        rgba[:, :, 1] = arr
        rgba[:, :, 2] = arr
        has_alpha = False
    else:
        h, w, c = arr.shape
        rgba = np.ones((h, w, 4), dtype=np.float32)
        rgba[:, :, :3] = arr[:, :, :3]
        has_alpha = (c == 4)
        if has_alpha:
            rgba[:, :, 3] = arr[:, :, 3]

    rgba = np.clip(rgba, 0.0, 1.0)
    ext = "jpg" if (fmt == "JPEG" and not has_alpha) else "png"
    actual_fmt = "JPEG" if ext == "jpg" else "PNG"
    fp = os.path.join(TEX_TMP_DIR, f"{name}.{ext}")

    tmp = bpy.data.images.new(f"__tmp_{name}", width=w, height=h, alpha=has_alpha)
    tmp.colorspace_settings.name = colorspace
    tmp.pixels.foreach_set(rgba.ravel())
    tmp.filepath_raw = fp
    tmp.file_format = actual_fmt
    bpy.context.scene.render.image_settings.color_mode = "RGBA" if has_alpha else "RGB"
    bpy.context.scene.render.image_settings.quality = quality
    tmp.save()
    bpy.data.images.remove(tmp)

    im = bpy.data.images.load(fp, check_existing=False)
    im.name = name
    im.colorspace_settings.name = colorspace
    im.pack()
    return im


def make_pbr_mat(
    name,
    alb_arr,
    rgh_arr,
    nrm_arr,
    met_arr=None,
    metallic_val=0.0,
    nrm_str=0.85,
    alpha_cutout=False,
    double_sided=False,
):
    """
    Create glTF-2.0-ready Principled BSDF material:
      - Opaque albedos stored as JPEG (q=88); alpha cutout albedos stored as lossless RGBA PNG.
      - Normal maps stored as lossless RGB PNG.
      - Packed ORM/MR (R=1.0, G=Roughness, B=Metallic) stored as lossless RGB PNG via SeparateColor
        so glTF 2.0 exports a direct lossless PNG metallicRoughnessTexture with exact per-pixel values!
    """
    has_alpha = (alb_arr.ndim == 3 and alb_arr.shape[2] == 4) or alpha_cutout
    alb_fmt = "PNG" if has_alpha else "JPEG"
    im_alb = _save_and_pack_image(f"{name}_albedo", alb_arr, colorspace="sRGB", fmt=alb_fmt, quality=88)
    im_nrm = _save_and_pack_image(f"{name}_normal", nrm_arr, colorspace="Non-Color", fmt="PNG")

    h_r, w_r = rgh_arr.shape[:2]
    orm = np.ones((h_r, w_r, 3), dtype=np.float32)
    orm[:, :, 0] = 1.0
    orm[:, :, 1] = np.clip(rgh_arr, 0.04, 0.98)
    if met_arr is not None:
        orm[:, :, 2] = np.clip(met_arr, 0.0, 1.0)
    else:
        orm[:, :, 2] = float(metallic_val)
    im_orm = _save_and_pack_image(f"{name}_orm", orm, colorspace="Non-Color", fmt="PNG")

    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.use_backface_culling = not double_sided
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Metallic"].default_value = float(metallic_val)
    bsdf.inputs["Roughness"].default_value = 0.80
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nt.nodes.new("ShaderNodeTexCoord")

    ta = nt.nodes.new("ShaderNodeTexImage")
    ta.image = im_alb
    nt.links.new(tc.outputs["UV"], ta.inputs["Vector"])
    nt.links.new(ta.outputs["Color"], bsdf.inputs["Base Color"])
    if has_alpha:
        nt.links.new(ta.outputs["Alpha"], bsdf.inputs["Alpha"])

    to = nt.nodes.new("ShaderNodeTexImage")
    to.image = im_orm
    nt.links.new(tc.outputs["UV"], to.inputs["Vector"])
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(to.outputs["Color"], sep.inputs["Color"])
    nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
    nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])

    tn = nt.nodes.new("ShaderNodeTexImage")
    tn.image = im_nrm
    nt.links.new(tc.outputs["UV"], tn.inputs["Vector"])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nm.inputs["Strength"].default_value = nrm_str
    nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


# ==============================================================================
# BMESH GEOMETRY & UV REGION HELPERS
# ==============================================================================

def _set_faces_region_uv_box(bm, faces, uv_rect, density=0.65):
    """Tri-planar world-metric UV projection mapped strictly inside uv_rect=(u0, v0, u1, v1)."""
    u0, v0, u1, v1 = uv_rect
    du = max(u1 - u0, 1e-4)
    dv = max(v1 - v0, 1e-4)
    uv_layer = bm.loops.layers.uv.verify()
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    for f in faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        us, vs = [], []
        for lp in f.loops:
            co = lp.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * density, co.y * density
            elif ax >= ay and ax >= az:
                u, v = co.y * density, co.z * density
            else:
                u, v = co.x * density, co.z * density
            us.append(u)
            vs.append(v)
        mn_u, mx_u = min(us), max(us)
        mn_v, mx_v = min(vs), max(vs)
        su = max(mx_u - mn_u, 1e-4)
        sv = max(mx_v - mn_v, 1e-4)
        for lp, u, v in zip(f.loops, us, vs):
            fu = (u - mn_u) / su
            fv = (v - mn_v) / sv
            lp[uv_layer].uv = (u0 + fu * du, v0 + fv * dv)


def add_box(bm, x0, x1, y0, y1, z0, z1, mat_idx=0, uv_rect=(0.02, 0.02, 0.98, 0.98), rot_euler=None, pivot=None, bevel=0.0):
    cx = (x0 + x1) * 0.5
    cy = (y0 + y1) * 0.5
    cz = (z0 + z1) * 0.5
    sx = max(1e-4, abs(x1 - x0))
    sy = max(1e-4, abs(y1 - y0))
    sz = max(1e-4, abs(z1 - z0))
    mat = Matrix.Translation((cx, cy, cz)) @ Matrix.Diagonal((sx, sy, sz, 1.0))
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    verts = set(res["verts"])
    if bevel > 1e-4:
        edges = list({e for v in verts for e in v.link_edges})
        bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
        verts = set(bm.verts)  # track newly created bevel verts via faces below
    faces = [f for f in bm.faces if f.material_index == -1 or all(v in verts for v in f.verts)]
    # Safer: tag newly created faces directly using pre-set snapshot!
    return faces


def _add_box_clean(bm, x0, x1, y0, y1, z0, z1, mat_idx=0, uv_rect=(0.02, 0.02, 0.98, 0.98),
                   rot_euler=None, pivot=None, bevel=0.0, smooth=False, density=0.8):
    before = set(bm.faces)
    cx = (x0 + x1) * 0.5
    cy = (y0 + y1) * 0.5
    cz = (z0 + z1) * 0.5
    sx = max(1e-4, abs(x1 - x0))
    sy = max(1e-4, abs(y1 - y0))
    sz = max(1e-4, abs(z1 - z0))
    m_loc = Matrix.Translation((cx, cy, cz)) @ Matrix.Diagonal((sx, sy, sz, 1.0))
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=m_loc)
    if bevel > 1e-4:
        edges = list({e for v in res["verts"] for e in v.link_edges})
        bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
    new_faces = [f for f in bm.faces if f not in before]
    new_verts = list({v for f in new_faces for v in f.verts})
    if rot_euler is not None:
        piv = Vector(pivot) if pivot is not None else Vector((cx, cy, cz))
        R = Euler(rot_euler, "XYZ").to_matrix().to_4x4()
        xf = Matrix.Translation(piv) @ R @ Matrix.Translation(-piv)
        bmesh.ops.transform(bm, matrix=xf, verts=new_verts)
    for f in new_faces:
        f.material_index = mat_idx
        f.smooth = smooth
    _set_faces_region_uv_box(bm, new_faces, uv_rect, density=density)
    return new_faces, new_verts


def _add_cyl_clean(bm, p0, p1, r0, r1=None, segs=12, mat_idx=0, uv_rect=(0.02, 0.02, 0.98, 0.98),
                   cap_ends=True, smooth=True, v_tile=1.0):
    if r1 is None:
        r1 = r0
    v0 = Vector(p0)
    v1 = Vector(p1)
    dv = v1 - v0
    length = dv.length
    if length < 1e-5:
        return [], []
    before = set(bm.faces)
    mid = (v0 + v1) * 0.5
    rot = dv.normalized().to_track_quat("Z", "Y").to_matrix().to_4x4()
    mat = Matrix.Translation(mid) @ rot
    bmesh.ops.create_cone(
        bm,
        cap_ends=cap_ends,
        cap_tris=False,
        segments=segs,
        radius1=r0,
        radius2=r1,
        depth=length,
        matrix=mat,
    )
    new_faces = [f for f in bm.faces if f not in before]
    new_verts = list({v for f in new_faces for v in f.verts})
    for f in new_faces:
        f.material_index = mat_idx
        f.smooth = smooth
    # Cylindrical UVs mapped into uv_rect
    u0, vv0, u1, vv1 = uv_rect
    du, dv_r = (u1 - u0), (vv1 - vv0)
    uv_layer = bm.loops.layers.uv.verify()
    inv_mat = mat.inverted()
    for f in new_faces:
        is_cap = abs((inv_mat.to_3x3() @ f.normal).z) > 0.72
        for lp in f.loops:
            loc = inv_mat @ lp.vert.co
            if is_cap:
                fu = np.clip(0.5 + loc.x / max(max(r0, r1) * 2.1, 1e-4), 0.02, 0.98)
                fv = np.clip(0.5 + loc.y / max(max(r0, r1) * 2.1, 1e-4), 0.02, 0.98)
            else:
                ang = math.atan2(loc.y, loc.x) / math.tau + 0.5
                fu = ang
                fv = np.clip((loc.z / max(length, 1e-4) + 0.5) * v_tile, 0.0, 1.0)
            lp[uv_layer].uv = (u0 + fu * du, vv0 + fv * dv_r)
    return new_faces, new_verts


def _add_tube_clean(bm, pts_r, segs=8, mat_idx=0, uv_rect=(0.02, 0.02, 0.98, 0.98), cap_ends=True, smooth=True):
    uv_layer = bm.loops.layers.uv.verify()
    u0, vv0, u1, vv1 = uv_rect
    du, dv_r = u1 - u0, vv1 - vv0
    rings = []
    prev_t, prev_n = None, None
    total_len = 0.0
    lens = [0.0]
    for i in range(1, len(pts_r)):
        total_len += (Vector(pts_r[i][0]) - Vector(pts_r[i - 1][0])).length
        lens.append(total_len)
    total_len = max(total_len, 1e-4)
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
            q = prev_t.rotation_difference(t)
            n = (q @ prev_n).normalized()
        b = t.cross(n).normalized()
        prev_t, prev_n = t, n
        ring = []
        for s in range(segs):
            ang = (s / float(segs)) * math.tau
            ring.append(bm.verts.new(p + (n * math.cos(ang) + b * math.sin(ang)) * rad))
        rings.append((ring, lens[i] / total_len))

    faces = []
    for i in range(len(rings) - 1):
        r0, tv0 = rings[i]
        r1, tv1 = rings[i + 1]
        for s in range(segs):
            sn = (s + 1) % segs
            f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            f.material_index = mat_idx
            f.smooth = smooth
            u_a = s / float(segs)
            u_b = (s + 1) / float(segs)
            for lp, (fu, fv) in zip(f.loops, ((u_a, tv0), (u_b, tv0), (u_b, tv1), (u_a, tv1))):
                lp[uv_layer].uv = (u0 + fu * du, vv0 + fv * dv_r)
            faces.append(f)
    if cap_ends:
        f0 = bm.faces.new(list(reversed(rings[0][0])))
        f1 = bm.faces.new(rings[-1][0])
        for f in (f0, f1):
            f.material_index = mat_idx
            f.smooth = False
            for lp in f.loops:
                lp[uv_layer].uv = (u0 + 0.5 * du, vv0 + 0.5 * dv_r)
            faces.append(f)
    return faces


# ==============================================================================
# GLB EXPORT + BINARY SANITIZER (LOSSLESS PNG ORM/NORMAL + ALPHA MASK + NO ICC)
# ==============================================================================

def sanitize_and_patch_glb(glb_path, mask_mat_keywords=None, alpha_cutoff=0.45):
    """
    Post-export glTF 2.0 binary sanitizer via system Python + Pillow:
      - Forces ALL normalTexture, occlusionTexture, metallicRoughnessTexture, and alpha images to lossless PNG.
      - Strips ICC profiles from opaque sRGB albedos (baseline JPEG q=88, subsampling=0).
      - Forces alphaMode='MASK', alphaCutoff, doubleSided=True on matching materials (NEVER BLEND!).
    """
    mask_mat_keywords = mask_mat_keywords or []
    py_code = r"""
import io, json, re, struct, sys
from PIL import Image

glb_path = sys.argv[1]
mask_kws = json.loads(sys.argv[2])
cutoff = float(sys.argv[3])

data = open(glb_path, "rb").read()
magic, ver, _ = struct.unpack("<III", data[:12])
assert magic == 0x46546C67 and ver == 2, "Not glTF 2.0 binary"
jlen, jtype = struct.unpack("<II", data[12:20])
assert jtype == 0x4E4F534A
j = json.loads(data[20:20 + jlen].decode("utf-8"))
boff = 20 + jlen
blen, btype = struct.unpack("<II", data[boff:boff + 8])
assert btype == 0x004E4942
bdata = data[boff + 8:boff + 8 + blen]

texs = j.get("textures", [])
noncolor_imgs = set()
alpha_imgs = set()

def _img_idx(tinfo):
    if isinstance(tinfo, dict) and "index" in tinfo:
        ti = tinfo["index"]
        if 0 <= ti < len(texs) and "source" in texs[ti]:
            return texs[ti]["source"]
    return None

for m in j.get("materials", []):
    nm = (m.get("name", "") or "").lower()
    pbr = m.setdefault("pbrMetallicRoughness", {})
    for k in ("normalTexture", "occlusionTexture"):
        ii = _img_idx(m.get(k))
        if ii is not None:
            noncolor_imgs.add(ii)
    ii_mr = _img_idx(pbr.get("metallicRoughnessTexture"))
    if ii_mr is not None:
        noncolor_imgs.add(ii_mr)

    is_mask = any(kw in nm for kw in mask_kws)
    if is_mask:
        m["alphaMode"] = "MASK"
        m["alphaCutoff"] = cutoff
        m["doubleSided"] = True
        pbr["metallicFactor"] = 0.0
        ii_bc = _img_idx(pbr.get("baseColorTexture"))
        if ii_bc is not None:
            alpha_imgs.add(ii_bc)
    else:
        m["alphaMode"] = "OPAQUE"
        m.pop("alphaCutoff", None)

bv_to_img = {}
for idx, im in enumerate(j.get("images", [])):
    if "bufferView" in im:
        bv_to_img[im["bufferView"]] = (idx, im)

new_bin = bytearray()
for bv_idx, bv in enumerate(j.get("bufferViews", [])):
    off = bv.get("byteOffset", 0)
    ln = bv["byteLength"]
    chunk = bdata[off:off + ln]
    if bv_idx in bv_to_img:
        img_idx, im_meta = bv_to_img[bv_idx]
        mime = im_meta.get("mimeType", "")
        if mime in ("image/jpeg", "image/png"):
            pil = Image.open(io.BytesIO(chunk))
            tokens = set(re.split(r"[^a-z0-9]+", (im_meta.get("name", "") or "").lower()))
            is_nc = (img_idx in noncolor_imgs) or bool(
                tokens.intersection({"normal", "rough", "roughness", "metal", "metallic", "orm", "ao", "nrm", "rgh", "occlusion"})
            )
            is_alpha = (img_idx in alpha_imgs)
            if not is_alpha and pil.mode in ("RGBA", "LA"):
                extrema = pil.convert("RGBA").getchannel("A").getextrema()
                if extrema[0] < 252:
                    is_alpha = True
            out = io.BytesIO()
            if is_alpha:
                # Copy pixels into clean RGBA image without ICC metadata
                clean = Image.new("RGBA", pil.size)
                clean.putdata(list(pil.convert("RGBA").getdata()))
                clean.save(out, format="PNG", optimize=True)
                im_meta["mimeType"] = "image/png"
            elif is_nc:
                mode = "L" if pil.mode == "L" else "RGB"
                src = pil.convert(mode)
                clean = Image.new(mode, src.size)
                clean.putdata(list(src.getdata()))
                clean.save(out, format="PNG", optimize=True)
                im_meta["mimeType"] = "image/png"
            else:
                src = pil.convert("RGB")
                clean = Image.new("RGB", src.size)
                clean.putdata(list(src.getdata()))
                clean.save(out, format="JPEG", quality=88, subsampling=0, progressive=False, optimize=True)
                im_meta["mimeType"] = "image/jpeg"
            chunk = out.getvalue()
    while len(new_bin) % 4 != 0:
        new_bin.append(0)
    bv["byteOffset"] = len(new_bin)
    bv["byteLength"] = len(chunk)
    new_bin.extend(chunk)

while len(new_bin) % 4 != 0:
    new_bin.append(0)
j["buffers"][0]["byteLength"] = len(new_bin)
new_j = json.dumps(j, separators=(",", ":")).encode("utf-8")
while len(new_j) % 4 != 0:
    new_j += b" "

total = 12 + 8 + len(new_j) + 8 + len(new_bin)
with open(glb_path, "wb") as f:
    f.write(struct.pack("<III", 0x46546C67, 2, total))
    f.write(struct.pack("<II", len(new_j), 0x4E4F534A))
    f.write(new_j)
    f.write(struct.pack("<II", len(new_bin), 0x004E4942))
    f.write(bytes(new_bin))
"""
    subprocess.run(
        ["python", "-c", py_code, glb_path, json.dumps(mask_mat_keywords), str(alpha_cutoff)],
        check=True,
    )


def export_scene_glb(out_filename, mask_mat_keywords=None, alpha_cutoff=0.45):
    os.makedirs(OUT_DIR, exist_ok=True)
    out_path = os.path.join(OUT_DIR, out_filename)
    for col in (bpy.data.images, bpy.data.materials, bpy.data.meshes):
        for item in list(col):
            if item.users == 0:
                col.remove(item)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=False,
        export_yup=True,
        export_animations=False,
        export_image_format="AUTO",
        export_jpeg_quality=88,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
    )
    sanitize_and_patch_glb(out_path, mask_mat_keywords=mask_mat_keywords, alpha_cutoff=alpha_cutoff)
    tris = sum(sum(max(0, len(p.vertices) - 2) for p in o.data.polygons) for o in bpy.data.objects if o.type == "MESH")
    mats = len([m for m in bpy.data.materials if m.users > 0])
    kb = os.path.getsize(out_path) / 1024.0
    print(f"[CH01_GLB_OK] {out_filename}: {kb:.1f} KB | tris={tris} | mats={mats}")
    return out_path, tris, mats


def _aim_cam(obj, loc, target):
    obj.location = Vector(loc)
    d = (Vector(target) - Vector(loc)).normalized()
    obj.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()


def render_preview(out_png, cam_loc, cam_target, lens=36.0, res=(640, 480)):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 16
    sc.cycles.use_denoising = False
    sc.render.resolution_x = res[0]
    sc.render.resolution_y = res[1]

    w = bpy.data.worlds.new("PrevW")
    w.use_nodes = True
    bg = w.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.34, 0.39, 0.46, 1.0)
        bg.inputs[1].default_value = 1.0
    sc.world = w

    cam_d = bpy.data.cameras.new("PrevCam")
    cam_d.lens = lens
    cam_d.clip_start = 0.02
    cam_d.clip_end = 150.0
    cam = bpy.data.objects.new("PrevCam", cam_d)
    sc.collection.objects.link(cam)
    sc.camera = cam
    _aim_cam(cam, cam_loc, cam_target)

    l1_d = bpy.data.lights.new("SunK", "SUN")
    l1_d.energy = 3.2
    l1 = bpy.data.objects.new("SunK", l1_d)
    sc.collection.objects.link(l1)
    _aim_cam(l1, (6, -8, 10), (0, 0, 1))

    l2_d = bpy.data.lights.new("SunF", "SUN")
    l2_d.energy = 1.4
    l2 = bpy.data.objects.new("SunF", l2_d)
    sc.collection.objects.link(l2)
    _aim_cam(l2, (-7, 6, 5), (0, 0, 1))

    os.makedirs(os.path.dirname(out_png), exist_ok=True)
    sc.render.filepath = out_png
    bpy.ops.render.render(write_still=True)

    for o in (cam, l1, l2):
        bpy.data.objects.remove(o, do_unlink=True)
    bpy.data.worlds.remove(w)


# ==============================================================================
# A1. FLAGPOLE_XAMAT_1977.GLB (<= 1,800 TRIS, 2 MATS, FLAG alphaMode=MASK)
# ==============================================================================

def _build_flagpole_materials():
    # --- Mat 1: 512x512 Atlas (bottom half = chipped mossy concrete, top half = peeling white steel pole + rust/rope) ---
    sz = 512
    half = sz // 2
    n1 = _fbm_2d(sz, sz, (64, 32, 16, 8), (0.45, 0.28, 0.17, 0.10), seed=4011)
    n2 = _fbm_2d(sz, sz, (16, 8, 4), (0.50, 0.30, 0.20), seed=4019)
    uu, vv = np.meshgrid(np.linspace(0, 1, sz, dtype=np.float32), np.linspace(0, 1, sz, dtype=np.float32))

    alb = np.zeros((sz, sz, 3), dtype=np.float32)
    rgh = np.full((sz, sz), 0.84, dtype=np.float32)
    met = np.zeros((sz, sz), dtype=np.float32)
    hgt = np.zeros((sz, sz), dtype=np.float32)

    # Bottom half (v in 0..0.5): Chipped weathered concrete pedestal with moss & laterite base splash
    c_base = _srgb_hex("#73716A")
    c_dark = _srgb_hex("#4E4D47")
    c_moss = _srgb_hex("#3F4C33")
    c_mud = _srgb_hex("#693D28")
    v_bot = np.clip(vv[:half, :] * 2.0, 0.0, 1.0)
    c_rgb = c_base[None, None, :] * (0.82 + 0.34 * n1[:half, :, None])
    c_rgb = c_rgb * (1.0 - 0.35 * n2[:half, :, None]) + c_dark[None, None, :] * (0.35 * n2[:half, :, None])
    moss_m = np.clip((n1[:half, :] - 0.48) * 2.2, 0.0, 1.0) * (0.5 + 0.5 * (1.0 - v_bot))
    mud_m = (1.0 - _smoothstep(0.05, 0.34, v_bot)) * np.clip(0.35 + n2[:half, :] * 0.9, 0.0, 0.78)
    c_rgb = c_rgb * (1.0 - moss_m[:, :, None] * 0.55) + c_moss[None, None, :] * (moss_m[:, :, None] * 0.55)
    c_rgb = c_rgb * (1.0 - mud_m[:, :, None]) + c_mud[None, None, :] * mud_m[:, :, None]
    alb[:half, :] = c_rgb
    rgh[:half, :] = np.clip(0.82 + (n2[:half, :] - 0.5) * 0.14 + mud_m * 0.05, 0.72, 0.94)
    hgt[:half, :] = n1[:half, :] * 0.55 + n2[:half, :] * 0.45

    # Top half (v in 0.5..1.0): Left 75% = peeling white-painted steel pole with rust streaks; Right 25% = dark iron/halyard rope
    w_paint = _srgb_hex("#C4C1B6")
    w_grime = _srgb_hex("#8D8A7E")
    rust = _srgb_hex("#5E3522")
    steel = _srgb_hex("#37393A")
    rope = _srgb_hex("#7D6E52")

    p_rgb = w_paint[None, None, :] * (0.88 + 0.18 * n1[half:, :, None])
    peel_m = _smoothstep(0.58, 0.66, n1[half:, :] * 0.75 + n2[half:, :] * 0.35)
    grime_m = np.clip(n2[half:, :] * 0.65, 0.0, 0.50)
    p_rgb = p_rgb * (1.0 - grime_m[:, :, None]) + w_grime[None, None, :] * grime_m[:, :, None]
    p_rgb = p_rgb * (1.0 - peel_m[:, :, None]) + (rust[None, None, :] * 0.72 + steel[None, None, :] * 0.28) * peel_m[:, :, None]

    # Right 25% (u > 0.75) for rusted iron flange/pulley & hemp halyard rope
    x_split = int(sz * 0.75)
    rope_bands = np.sin((uu[half:, x_split:] * 60.0 + vv[half:, x_split:] * 140.0) * math.tau) * 0.5 + 0.5
    is_rope = vv[half:, x_split:] > 0.75
    hw_rgb = steel[None, None, :] * (0.75 + 0.35 * n2[half:, x_split:, None])
    hw_rgb = hw_rgb * 0.70 + rust[None, None, :] * (0.30 * n1[half:, x_split:, None])
    rp_rgb = rope[None, None, :] * (0.78 + 0.32 * rope_bands[:, :, None])
    p_rgb[:, x_split:] = np.where(is_rope[:, :, None], rp_rgb, hw_rgb)

    alb[half:, :] = p_rgb
    rgh_top = np.clip(0.68 + grime_m * 0.14 + peel_m * 0.12, 0.58, 0.88)
    rgh_top[:, x_split:] = np.where(is_rope, 0.88, np.clip(0.60 + n2[half:, x_split:] * 0.22, 0.56, 0.82))
    rgh[half:, :] = rgh_top
    met_top = np.where(peel_m > 0.4, 0.22, 0.04).astype(np.float32)
    met_top[:, x_split:] = np.where(is_rope, 0.0, 0.48)
    met[half:, :] = met_top
    hgt[half:, :] = (1.0 - peel_m) * 0.35 + n2[half:, :] * 0.30

    nrm = _height_to_normal(_downsample_2x(hgt), strength=2.4)
    mat_pole = make_pbr_mat(
        "Mat_Flagpole_ConcretePole",
        alb_arr=np.clip(alb, 0.0, 1.0),
        rgh_arr=_downsample_2x(rgh),
        nrm_arr=nrm,
        met_arr=_downsample_2x(met),
        nrm_str=0.85,
    )

    # --- Mat 2: 512x512 Lossless RGBA Vietnamese Flag with Golden 5-Pointed Star & Shrapnel Tears ---
    fsz = 512
    fu, fv = np.meshgrid(np.linspace(0, 1, fsz, dtype=np.float32), np.linspace(0, 1, fsz, dtype=np.float32))
    fn1 = _fbm_2d(fsz, fsz, (64, 32, 16, 8), (0.45, 0.28, 0.17, 0.10), seed=4077)
    fn2 = _fbm_2d(fsz, fsz, (16, 8, 4), (0.50, 0.30, 0.20), seed=4079)
    weave = (np.sin(fu * 140.0 * math.tau) * np.sin(fv * 96.0 * math.tau)) * 0.5 + 0.5

    # Authentic weathered crimson red (rain-dampened, not neon) + golden yellow 5-pointed star
    red_base = _srgb_hex("#A31C1B")
    red_dark = _srgb_hex("#6E1212")
    gold_base = _srgb_hex("#DFB020")
    gold_dark = _srgb_hex("#B08618")
    scorch = _srgb_hex("#231A16")

    # Star geometry in 3:2 flag aspect coordinates (centered at u=0.5, v=0.5)
    # Physical flag is 1.50m x 1.00m -> scale u by 1.5, v by 1.0 so star is geometrically true!
    sx = (fu - 0.5) * 1.5
    sy = (fv - 0.5) * 1.0
    ang = np.arctan2(sy, sx)  # 0 at +X, pi/2 at +Y (top vertex!)
    # Shift angle so top point is at theta = 0 (pointing straight up +v)
    theta = (math.pi * 0.5 - ang) % (math.tau / 5.0)
    theta = np.minimum(theta, (math.tau / 5.0) - theta)  # symmetric in [0, pi/5]
    r_outer = 0.295  # standard VN flag star outer radius (~3/5 of half-height -> 0.30m)
    r_inner = r_outer * math.sin(math.radians(18.0)) / math.sin(math.radians(54.0))
    # Line segment from (r_outer, 0) to (r_inner*cos(36), r_inner*sin(36))
    a36 = math.radians(36.0)
    x0, y0 = r_outer, 0.0
    x1, y1 = r_inner * math.cos(a36), r_inner * math.sin(a36)
    # Ray at angle theta intersects segment at r(theta)
    denom = (y1 - y0) * np.cos(theta) - (x1 - x0) * np.sin(theta)
    r_edge = (x0 * y1 - y0 * x1) / np.maximum(denom, 1e-5)
    r_px = np.sqrt(sx * sx + sy * sy)
    star_m = 1.0 - _smoothstep(r_edge - 0.005, r_edge + 0.005, r_px)

    f_rgb = (
        red_base[None, None, :] * (1.0 - star_m[:, :, None])
        + gold_base[None, None, :] * star_m[:, :, None]
    )
    # Rain grime, woven cotton variation, darker rain-soaked bottom edge & hoist hem seam
    rain_soak = (1.0 - _smoothstep(0.0, 0.32, fv)) * 0.24 + (fn1 - 0.5) * 0.22 + (weave - 0.5) * 0.10
    f_rgb = f_rgb * (1.0 - np.clip(rain_soak, 0.0, 0.38)[:, :, None])
    dark_mix = np.clip((0.5 - fn2) * 0.35, 0.0, 0.25)
    f_rgb = f_rgb * (1.0 - dark_mix[:, :, None]) + (
        red_dark[None, None, :] * (1.0 - star_m[:, :, None]) + gold_dark[None, None, :] * star_m[:, :, None]
    ) * dark_mix[:, :, None]

    # Hoist sleeve stitch band on left edge (u < 0.045)
    hoist_seam = np.exp(-(((fu - 0.040) / 0.004) ** 2))
    f_rgb *= (1.0 - hoist_seam[:, :, None] * 0.32)

    # Shrapnel holes + frayed fly-edge notch (cut cleanly via alpha channel!)
    alpha = np.ones((fsz, fsz), dtype=np.float32)
    scorch_m = np.zeros((fsz, fsz), dtype=np.float32)
    # 3 distinct jagged shrapnel holes (kept cleanly away from the center star!)
    holes = [
        (0.76, 0.66, 0.042, 0.032),
        (0.84, 0.30, 0.035, 0.044),
        (0.24, 0.24, 0.028, 0.025),
    ]
    for hu, hv, rx, ry in holes:
        dist = np.sqrt(((fu - hu) / rx) ** 2 + ((fv - hv) / ry) ** 2)
        jagged = dist + (fn2 - 0.5) * 0.52 + (fn1 - 0.5) * 0.25
        hole_cut = 1.0 - _smoothstep(0.78, 1.02, jagged)
        alpha = np.minimum(alpha, 1.0 - hole_cut)
        scorch_m = np.maximum(scorch_m, np.exp(-(((jagged - 1.08) / 0.28) ** 2)) * 0.65)

    # Small battle-frayed tear notch along fly edge (u > 0.90, v ~ 0.16..0.34 and 0.72..0.82)
    tear1 = np.exp(-(((fv - 0.22) / 0.075) ** 2)) * 0.115
    tear2 = np.exp(-(((fv - 0.77) / 0.045) ** 2)) * 0.068
    fly_edge = 0.985 - tear1 - tear2 + (fn2 - 0.5) * 0.028
    fly_cut = _smoothstep(fly_edge - 0.008, fly_edge + 0.008, fu)
    alpha = np.minimum(alpha, 1.0 - fly_cut)
    scorch_m = np.maximum(scorch_m, np.exp(-(((fu - fly_edge) / 0.022) ** 2)) * (tear1 + tear2 > 0.015) * 0.55)

    # Apply subtle scorch/fray darkening around shrapnel holes
    f_rgb = f_rgb * (1.0 - scorch_m[:, :, None]) + scorch[None, None, :] * scorch_m[:, :, None]

    f_rgba = np.ones((fsz, fsz, 4), dtype=np.float32)
    f_rgba[:, :, :3] = np.clip(f_rgb, 0.0, 1.0)
    f_rgba[:, :, 3] = np.clip(alpha, 0.0, 1.0)
    f_rgba = _dilate_alpha_rgb(f_rgba, iters=10, thresh=0.45)

    f_rgh = np.clip(0.84 + (fn2 - 0.5) * 0.08 - rain_soak * 0.12, 0.72, 0.92)
    f_hgt = weave * 0.35 + fn1 * 0.35 + hoist_seam * 0.30
    f_nrm = _height_to_normal(_downsample_2x(f_hgt), strength=2.0)

    mat_flag = make_pbr_mat(
        "Mat_Flag_VN_Cutout",
        alb_arr=f_rgba,
        rgh_arr=_downsample_2x(f_rgh),
        nrm_arr=f_nrm,
        metallic_val=0.0,
        nrm_str=0.75,
        alpha_cutout=True,
        double_sided=True,
    )
    return mat_pole, mat_flag


def build_flagpole_xamat_1977(preview_dir=None):
    clean_scene()
    mat_pole, mat_flag = _build_flagpole_materials()
    bm = bmesh.new()

    UV_CONCRETE = (0.02, 0.02, 0.98, 0.48)
    UV_POLE = (0.02, 0.52, 0.73, 0.98)
    UV_IRON = (0.77, 0.52, 0.98, 0.74)
    UV_ROPE = (0.77, 0.76, 0.98, 0.98)

    # 1. Chipped Weathered Concrete Pedestal (0.90 x 0.90 x 0.45m, grounded at Z=0.0)
    _add_box_clean(bm, -0.47, 0.47, -0.47, 0.47, 0.00, 0.13, mat_idx=0, uv_rect=UV_CONCRETE, bevel=0.016)
    _, p_verts = _add_box_clean(bm, -0.42, 0.42, -0.42, 0.42, 0.13, 0.41, mat_idx=0, uv_rect=UV_CONCRETE, bevel=0.018)
    # Subtle irregular concrete shrapnel chips on upper pedestal corners
    rng = np.random.default_rng(7701)
    for v in p_verts:
        if v.co.z > 0.35 and (abs(v.co.x) > 0.36 and abs(v.co.y) > 0.36):
            v.co.x *= float(rng.uniform(0.95, 1.0))
            v.co.y *= float(rng.uniform(0.95, 1.0))
            v.co.z -= float(rng.uniform(0.0, 0.018))
    _add_box_clean(bm, -0.45, 0.45, -0.45, 0.45, 0.41, 0.45, mat_idx=0, uv_rect=UV_CONCRETE, bevel=0.012)

    # Bolted oxidized steel mounting flange + 4 anchor bolts
    _add_cyl_clean(bm, (0, 0, 0.45), (0, 0, 0.50), 0.145, 0.138, segs=12, mat_idx=0, uv_rect=UV_IRON)
    _add_cyl_clean(bm, (0, 0, 0.50), (0, 0, 0.68), 0.072, 0.064, segs=12, mat_idx=0, uv_rect=UV_IRON)
    for bx, by in ((-0.10, -0.10), (0.10, -0.10), (0.10, 0.10), (-0.10, 0.10)):
        _add_cyl_clean(bm, (bx, by, 0.50), (bx, by, 0.535), 0.016, 0.016, segs=6, mat_idx=0, uv_rect=UV_IRON, smooth=False)

    # 2. Weathered White-Painted Steel/Wood Pole (total height 7.50m, tapered 3-section pole + collars)
    _add_cyl_clean(bm, (0, 0, 0.45), (0, 0, 2.85), 0.052, 0.044, segs=12, mat_idx=0, uv_rect=UV_POLE, v_tile=1.0)
    _add_cyl_clean(bm, (0, 0, 2.85), (0, 0, 5.25), 0.044, 0.036, segs=12, mat_idx=0, uv_rect=UV_POLE, v_tile=1.0)
    _add_cyl_clean(bm, (0, 0, 5.25), (0, 0, 7.50), 0.036, 0.026, segs=12, mat_idx=0, uv_rect=UV_POLE, v_tile=1.0)
    # Pipe coupling sleeves
    for cz, cr in ((2.85, 0.052), (5.25, 0.044)):
        _add_cyl_clean(bm, (0, 0, cz - 0.045), (0, 0, cz + 0.045), cr, cr, segs=12, mat_idx=0, uv_rect=UV_IRON)

    # Top finial cap & pulley wheel
    _add_cyl_clean(bm, (0, 0, 7.48), (0, 0, 7.55), 0.038, 0.030, segs=10, mat_idx=0, uv_rect=UV_IRON)
    before = set(bm.faces)
    bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=6, radius=0.052, matrix=Matrix.Translation((0, 0, 7.59)))
    f_fin = [f for f in bm.faces if f not in before]
    for f in f_fin:
        f.material_index = 0
        f.smooth = True
    _set_faces_region_uv_box(bm, f_fin, UV_IRON)

    # Pulley housing + lower cleat + taut halyard rope along +X side of pole
    _add_box_clean(bm, 0.025, 0.085, -0.022, 0.022, 7.36, 7.45, mat_idx=0, uv_rect=UV_IRON)
    _add_box_clean(bm, 0.035, 0.085, -0.018, 0.018, 1.38, 1.56, mat_idx=0, uv_rect=UV_IRON)
    _add_tube_clean(
        bm,
        [
            ((0.062, 0.010, 1.48), 0.006),
            ((0.056, 0.012, 4.40), 0.006),
            ((0.060, 0.008, 7.39), 0.006),
        ],
        segs=5, mat_idx=0, uv_rect=UV_ROPE, cap_ends=False,
    )
    _add_tube_clean(
        bm,
        [
            ((0.062, -0.010, 1.48), 0.006),
            ((0.072, -0.014, 4.10), 0.006),
            ((0.062, -0.008, 6.38), 0.006),
        ],
        segs=5, mat_idx=0, uv_rect=UV_ROPE, cap_ends=False,
    )

    # 3. Gently Fluttering Vietnamese National Flag (1.50m x 1.00m at Z=6.36..7.36m, mat_idx=1)
    uv_layer = bm.loops.layers.uv.verify()
    nx, nz = 14, 8
    flag_w, flag_h = 1.52, 1.01
    z_bot = 6.35
    grid = []
    for iz in range(nz + 1):
        tv = iz / float(nz)
        row = []
        for ix in range(nx + 1):
            tu = ix / float(nx)
            # Flag streams toward +X / slightly -Y (monsoon breeze from SW/W)
            x = 0.062 + tu * flag_w * 0.96
            # Multi-frequency organic monsoon wind wave growing from hoist (tu=0) to fly (tu=1)
            env = tu ** 1.15
            wave_y = (
                -0.16 * tu
                + 0.105 * env * math.sin(tu * 5.6 - tv * 1.4)
                + 0.042 * env * math.cos(tu * 11.2 + tv * 2.8)
            )
            droop_z = -0.085 * (tu ** 1.4) * (1.0 - 0.35 * tv) + 0.024 * env * math.sin(tu * 6.4 + tv * 1.9)
            z = z_bot + tv * flag_h + droop_z
            row.append((bm.verts.new((x, wave_y, z)), tu, tv))
        grid.append(row)
    for iz in range(nz):
        for ix in range(nx):
            v00, u00, w00 = grid[iz][ix]
            v10, u10, w10 = grid[iz][ix + 1]
            v11, u11, w11 = grid[iz + 1][ix + 1]
            v01, u01, w01 = grid[iz + 1][ix]
            f = bm.faces.new((v00, v10, v11, v01))
            f.material_index = 1
            f.smooth = True
            for lp, uv in zip(f.loops, ((u00, w00), (u10, w10), (u11, w11), (u01, w01))):
                lp[uv_layer].uv = uv

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("FlagpoleXaMat1977")
    bm.to_mesh(mesh)
    bm.free()
    mesh.validate(verbose=False)
    obj = bpy.data.objects.new("FlagpoleXaMat1977", mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(mat_pole)
    obj.data.materials.append(mat_flag)

    out_path, tris, mats = export_scene_glb(
        "flagpole_xamat_1977.glb",
        mask_mat_keywords=["flag", "cutout"],
        alpha_cutoff=0.45,
    )
    if preview_dir:
        render_preview(os.path.join(preview_dir, "a1_flagpole_full.png"), (3.2, -9.2, 4.0), (0.3, 0.0, 3.8), lens=26.0)
        render_preview(os.path.join(preview_dir, "a1_flagpole_flag_cu.png"), (0.9, -2.5, 6.85), (0.80, -0.05, 6.80), lens=45.0)
    return out_path, tris, mats


# ==============================================================================
# A2. BORDER_GATE_1977.GLB (<= 2,500 TRIS, 2 MATS, >= 8.6m x 3.4m CLEAR OPENING)
# ==============================================================================

def _build_border_gate_materials():
    # --- Mat 1: 1024x1024 2x2 Quadrant Atlas (Timber | Whitewash Brick | Rusty Corrugated Tin | Red-White Barrier Stripes) ---
    sz = 1024
    half = sz // 2
    n_mac = _fbm_2d(half, half, (64, 32, 16, 8), (0.45, 0.28, 0.17, 0.10), seed=4201)
    n_fin = _fbm_2d(half, half, (16, 8, 4), (0.50, 0.30, 0.20), seed=4209)
    uu, vv = np.meshgrid(np.linspace(0, 1, half, dtype=np.float32), np.linspace(0, 1, half, dtype=np.float32))

    alb = np.zeros((sz, sz, 3), dtype=np.float32)
    rgh = np.full((sz, sz), 0.84, dtype=np.float32)
    met = np.zeros((sz, sz), dtype=np.float32)
    hgt = np.zeros((sz, sz), dtype=np.float32)

    # Q0 (v:0..0.5, u:0..0.5): Weathered dark tropical timber posts & beams
    w_base = _srgb_hex("#4E3C2B")
    w_dark = _srgb_hex("#2E2319")
    w_moss = _srgb_hex("#38432B")
    grain = np.sin(uu * 46.0 + n_mac * 9.0) * 0.5 + 0.5
    plank_seam = np.exp(-(((np.abs((uu * 4.0) % 1.0 - 0.5) - 0.48) / 0.025) ** 2))
    q0 = w_base[None, None, :] * (0.76 + 0.34 * grain[:, :, None])
    q0 = q0 * (1.0 - 0.42 * n_fin[:, :, None]) + w_dark[None, None, :] * (0.42 * n_fin[:, :, None])
    q0 *= (1.0 - plank_seam[:, :, None] * 0.40)
    q0 = q0 * (1.0 - np.clip(n_mac - 0.58, 0.0, 0.32)[:, :, None]) + w_moss[None, None, :] * np.clip(n_mac - 0.58, 0.0, 0.32)[:, :, None]
    alb[:half, :half] = q0
    rgh[:half, :half] = np.clip(0.82 + (n_fin - 0.5) * 0.12, 0.74, 0.92)
    hgt[:half, :half] = grain * 0.45 + n_fin * 0.35 - plank_seam * 0.50

    # Q1 (v:0..0.5, u:0.5..1.0): Weathered lime-whitewashed plaster guard booth walls + moss & red mud splash
    p_base = _srgb_hex("#BFB7A4")
    p_dirty = _srgb_hex("#877D6B")
    p_brick = _srgb_hex("#7A4331")
    p_mud = _srgb_hex("#653A26")
    q1 = p_base[None, None, :] * (0.86 + 0.22 * n_mac[:, :, None])
    chip_m = _smoothstep(0.66, 0.72, n_mac * 0.7 + n_fin * 0.4)
    damp_m = (1.0 - _smoothstep(0.08, 0.45, vv)) * np.clip(0.30 + n_mac * 0.85, 0.0, 0.75)
    q1 = q1 * (1.0 - 0.38 * n_fin[:, :, None]) + p_dirty[None, None, :] * (0.38 * n_fin[:, :, None])
    q1 = q1 * (1.0 - chip_m[:, :, None] * 0.80) + p_brick[None, None, :] * (chip_m[:, :, None] * 0.80)
    q1 = q1 * (1.0 - damp_m[:, :, None] * 0.72) + p_mud[None, None, :] * (damp_m[:, :, None] * 0.72)
    alb[:half, half:] = q1
    rgh[:half, half:] = np.clip(0.84 + (n_fin - 0.5) * 0.12, 0.76, 0.94)
    hgt[:half, half:] = (1.0 - chip_m) * 0.45 + n_fin * 0.40

    # Q2 (v:0.5..1.0, u:0..0.5): Corrugated rusty zinc tin roof sheets
    t_zinc = _srgb_hex("#6C706E")
    t_rust = _srgb_hex("#683721")
    t_dark = _srgb_hex("#3F342A")
    corrug = np.sin(uu * 24.0 * math.tau) * 0.5 + 0.5
    rust_m = _smoothstep(0.42, 0.68, n_mac * 0.85 + n_fin * 0.30)
    q2 = t_zinc[None, None, :] * (0.78 + 0.34 * corrug[:, :, None])
    q2 = q2 * (1.0 - rust_m[:, :, None] * 0.78) + t_rust[None, None, :] * (rust_m[:, :, None] * 0.78)
    q2 = q2 * (1.0 - (1.0 - corrug[:, :, None]) * 0.18) + t_dark[None, None, :] * ((1.0 - corrug[:, :, None]) * 0.10)
    alb[half:, :half] = q2
    rgh[half:, :half] = np.clip(0.62 + rust_m * 0.24 + (n_fin - 0.5) * 0.10, 0.58, 0.88)
    met[half:, :half] = np.clip(0.32 * (1.0 - rust_m * 0.75), 0.05, 0.35)
    hgt[half:, :half] = corrug * 0.75 + n_fin * 0.20

    # Q3 (v:0.5..1.0, u:0.5..1.0): Faded red-and-white striped painted timber barrier arm!
    b_red = _srgb_hex("#9E2522")
    b_wht = _srgb_hex("#C9C3B4")
    b_wood = _srgb_hex("#4F3E2D")
    # Crisp alternating stripes along v (length of barrier pole!)
    stripe_idx = np.floor(vv * 10.0).astype(np.int32)
    is_red = (stripe_idx % 2 == 0).astype(np.float32)
    q3 = b_red[None, None, :] * is_red[:, :, None] + b_wht[None, None, :] * (1.0 - is_red[:, :, None])
    peel = _smoothstep(0.62, 0.72, n_mac * 0.65 + n_fin * 0.45)
    grime = np.clip(n_mac * 0.42, 0.0, 0.30)
    q3 = q3 * (1.0 - grime[:, :, None] * 0.55)
    q3 = q3 * (1.0 - peel[:, :, None] * 0.82) + b_wood[None, None, :] * (peel[:, :, None] * 0.82)
    alb[half:, half:] = q3
    rgh[half:, half:] = np.clip(0.66 + peel * 0.20 + (n_fin - 0.5) * 0.10, 0.58, 0.88)
    hgt[half:, half:] = (1.0 - peel) * 0.30 + grain * 0.35 + n_fin * 0.25

    mat_struct = make_pbr_mat(
        "Mat_BorderGate_Struct",
        alb_arr=np.clip(alb, 0.0, 1.0),
        rgh_arr=_downsample_2x(rgh),
        nrm_arr=_height_to_normal(_downsample_2x(hgt), strength=2.6),
        met_arr=_downsample_2x(met),
        nrm_str=0.88,
    )

    # --- Mat 2: 1024x256 Hand-Painted Weathered Timber Signboard ("CHỐT BIÊN PHÒNG XA MÁT / ĐƯỜNG 22B") ---
    sw, sh = 1024, 256
    sn1 = _fbm_2d(sh, sw, (64, 32, 16, 8), (0.45, 0.28, 0.17, 0.10), seed=4277)
    sn2 = _fbm_2d(sh, sw, (16, 8, 4), (0.50, 0.30, 0.20), seed=4279)
    su, sv = np.meshgrid(np.linspace(0, 1, sw, dtype=np.float32), np.linspace(0, 1, sh, dtype=np.float32))

    # Horizontal weathered timber planks painted faded dark military olive-green with peeling edges
    board_green = _srgb_hex("#2A3A28")
    board_wood = _srgb_hex("#4B3A29")
    paint_cream = _srgb_hex("#DFD8C2")
    paint_yel = _srgb_hex("#D9BE68")
    rust_drip = _srgb_hex("#4F2E1E")

    w_grain = np.sin(sv * 34.0 + sn1 * 7.0) * 0.5 + 0.5
    plank_gap = (
        np.exp(-(((sv - 0.34) / 0.010) ** 2))
        + np.exp(-(((sv - 0.68) / 0.010) ** 2))
    )
    sb_rgb = board_green[None, None, :] * (0.80 + 0.28 * w_grain[:, :, None])
    edge_peel = _smoothstep(0.60, 0.72, sn1 * 0.7 + sn2 * 0.35 + (1.0 - _smoothstep(0.03, 0.10, np.minimum(np.minimum(su, 1 - su), np.minimum(sv, 1 - sv)))) * 0.25)
    sb_rgb = sb_rgb * (1.0 - edge_peel[:, :, None] * 0.72) + board_wood[None, None, :] * (edge_peel[:, :, None] * 0.72)

    # Hand-painted off-white weathered outer border line (balanced thickness for 4:1 board!)
    bx = np.minimum(su, 1.0 - su)
    by = np.minimum(sv, 1.0 - sv)
    border_m = (
        np.exp(-(((bx - 0.018) / 0.004) ** 2)) * (by > 0.065)
        + np.exp(-(((by - 0.072) / 0.015) ** 2)) * (bx > 0.016)
    )
    border_m = np.clip(border_m, 0.0, 1.0) * (1.0 - edge_peel * 0.60)
    sb_rgb = sb_rgb * (1.0 - border_m[:, :, None] * 0.85) + paint_cream[None, None, :] * (border_m[:, :, None] * 0.85)

    # Crisp hand-painted Vietnamese lettering sized proportionally for 4:1 signboard!
    txt_line1 = _render_text_mask_pil(
        sw, sh,
        [{"text": "CHỐT BIÊN PHÒNG XA MÁT", "x": sw * 0.50, "y": sh * 0.34, "size": 60, "font": "arialbd", "anchor": "mm", "stroke": 1}],
        name="gate_line1",
    )
    txt_line2 = _render_text_mask_pil(
        sw, sh,
        [{"text": "ĐƯỜNG 22B", "x": sw * 0.50, "y": sh * 0.72, "size": 52, "font": "arialbd", "anchor": "mm", "stroke": 1}],
        name="gate_line2",
    )
    # Weather the hand-painted letters slightly so paint chips along plank seams & noise!
    wear_txt = np.clip(1.0 - plank_gap * 0.85 - np.maximum(0.0, sn2 - 0.62) * 1.4, 0.20, 1.0)
    m1 = txt_line1 * wear_txt
    m2 = txt_line2 * wear_txt
    sb_rgb = sb_rgb * (1.0 - m1[:, :, None] * 0.92) + paint_cream[None, None, :] * (m1[:, :, None] * 0.92)
    sb_rgb = sb_rgb * (1.0 - m2[:, :, None] * 0.92) + paint_yel[None, None, :] * (m2[:, :, None] * 0.92)

    # Plank seams + subtle monsoon rain streaks from top edge
    rain_streak = np.clip((sn1 - 0.45) * 0.55, 0.0, 0.30) * (0.4 + 0.6 * sv)
    sb_rgb *= (1.0 - plank_gap[:, :, None] * 0.58 - rain_streak[:, :, None] * 0.35)
    # Nail rust drips near left/right mounting cleats
    nail_m = (
        np.exp(-(((su - 0.14) / 0.012) ** 2)) + np.exp(-(((su - 0.86) / 0.012) ** 2))
    ) * (sv > 0.45) * (1.0 - sv) * 0.9
    sb_rgb = sb_rgb * (1.0 - np.clip(nail_m, 0, 0.5)[:, :, None]) + rust_drip[None, None, :] * np.clip(nail_m, 0, 0.5)[:, :, None]

    sb_rgh = np.clip(0.76 + (sn2 - 0.5) * 0.14 + edge_peel * 0.10 - (m1 + m2) * 0.06, 0.64, 0.90)
    sb_hgt = w_grain * 0.42 + sn2 * 0.25 - plank_gap * 0.80 + (m1 + m2) * 0.12

    mat_sign = make_pbr_mat(
        "Mat_BorderGate_Signboard",
        alb_arr=np.clip(sb_rgb, 0.0, 1.0),
        rgh_arr=_downsample_2x(sb_rgh),
        nrm_arr=_height_to_normal(_downsample_2x(sb_hgt), strength=2.4),
        metallic_val=0.0,
        nrm_str=0.85,
    )
    return mat_struct, mat_sign


def build_border_gate_1977(preview_dir=None):
    clean_scene()
    mat_struct, mat_sign = _build_border_gate_materials()
    bm = bmesh.new()

    UV_TIMBER = (0.02, 0.02, 0.48, 0.48)
    UV_PLASTER = (0.52, 0.02, 0.98, 0.48)
    UV_TINROOF = (0.02, 0.52, 0.48, 0.98)
    UV_BARRIER = (0.52, 0.52, 0.98, 0.98)

    # 1. Rustic Twin-Post Timber Border Arch spanning Road 22B
    #    Clear opening: X = -4.76 .. +4.76 (9.52m wide >= 8.6m!), lowest overhead Z = 3.64m (>= 3.4m!)
    for sx in (-4.90, 4.90):
        # Weathered concrete post footing + sturdy timber round-log vertical post
        _add_box_clean(bm, sx - 0.24, sx + 0.24, -0.24, 0.24, 0.00, 0.30, mat_idx=0, uv_rect=UV_PLASTER, bevel=0.015)
        _add_cyl_clean(bm, (sx, 0.0, 0.28), (sx, 0.0, 4.55), 0.145, 0.132, segs=10, mat_idx=0, uv_rect=UV_TIMBER)
        # Paired stabilizing buttress strut on outer side
        outer = sx + (0.65 if sx > 0 else -0.65)
        _add_cyl_clean(bm, (outer, 0.0, 0.0), (sx, 0.0, 2.30), 0.085, 0.075, segs=8, mat_idx=0, uv_rect=UV_TIMBER)
        # Diagonal knee brace at Z=3.85..4.35 (strictly > 3.4m!)
        inner = sx - (0.55 if sx > 0 else -0.55)
        _add_cyl_clean(bm, (sx, 0.0, 3.82), (inner, 0.0, 4.35), 0.068, 0.068, segs=8, mat_idx=0, uv_rect=UV_TIMBER)

    # Main overhead timber crossbeam (Z = 4.32..4.52m) + rustic rain drip cap
    _add_box_clean(bm, -5.20, 5.20, -0.11, 0.11, 4.32, 4.52, mat_idx=0, uv_rect=UV_TIMBER, bevel=0.010)
    _add_box_clean(bm, -5.30, 5.30, -0.18, 0.18, 4.52, 4.58, mat_idx=0, uv_rect=UV_TINROOF)

    # 2. Hand-Painted Timber Signboard ("CHỐT BIÊN PHÒNG XA MÁT / ĐƯỜNG 22B") at Z=3.50..4.32m (strictly > 3.4m!)
    #    Built with 4.1:1 aspect ratio matching 1024x256 texture so lettering has zero horizontal stretch!
    sx0, sx1 = -1.78, 1.78
    sy0, sy1 = -0.045, 0.045
    sz0, sz1 = 3.48, 4.32
    uv_layer = bm.loops.layers.uv.verify()
    v_sb = [
        bm.verts.new((sx0, sy0, sz0)), bm.verts.new((sx1, sy0, sz0)),
        bm.verts.new((sx1, sy0, sz1)), bm.verts.new((sx0, sy0, sz1)),
        bm.verts.new((sx0, sy1, sz0)), bm.verts.new((sx1, sy1, sz0)),
        bm.verts.new((sx1, sy1, sz1)), bm.verts.new((sx0, sy1, sz1)),
    ]
    # South face (facing -Y Blender = +Z Godot approach): Left=-X (u=0), Right=+X (u=1)
    f_south = bm.faces.new((v_sb[0], v_sb[1], v_sb[2], v_sb[3]))
    f_south.material_index = 1
    for lp, uv in zip(f_south.loops, ((0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0))):
        lp[uv_layer].uv = uv
    # North face (facing +Y Blender = -Z Godot reverse): Left=+X (u=0), Right=-X (u=1)
    f_north = bm.faces.new((v_sb[5], v_sb[4], v_sb[7], v_sb[6]))
    f_north.material_index = 1
    for lp, uv in zip(f_north.loops, ((0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0))):
        lp[uv_layer].uv = uv
    # Signboard edge trim faces (use outer dark green border pixels)
    for f_edge in (
        bm.faces.new((v_sb[4], v_sb[5], v_sb[1], v_sb[0])),
        bm.faces.new((v_sb[3], v_sb[2], v_sb[6], v_sb[7])),
        bm.faces.new((v_sb[4], v_sb[0], v_sb[3], v_sb[7])),
        bm.faces.new((v_sb[1], v_sb[5], v_sb[6], v_sb[2])),
    ):
        f_edge.material_index = 1
        for lp in f_edge.loops:
            lp[uv_layer].uv = (0.01, 0.01)

    # Wooden frame cleats suspending signboard from overhead beam
    for cx in (-1.32, 1.32):
        _add_box_clean(bm, cx - 0.05, cx + 0.05, -0.075, 0.075, 4.26, 4.46, mat_idx=0, uv_rect=UV_TIMBER)

    # 3. Modest 1977 Wooden/Whitewashed Guard Post Canopy (West side: X = -7.30 .. -5.25m, Y = +0.55 .. +2.55m, clear of barrier arm!)
    gx0, gx1 = -7.30, -5.25
    gy0, gy1 = 0.55, 2.55
    # Low concrete slab floor + waist-high whitewashed brick half-walls (West, North, South; open East toward road)
    _add_box_clean(bm, gx0 - 0.08, gx1 + 0.08, gy0 - 0.08, gy1 + 0.08, 0.00, 0.12, mat_idx=0, uv_rect=UV_PLASTER)
    _add_box_clean(bm, gx0, gx0 + 0.18, gy0, gy1, 0.12, 1.05, mat_idx=0, uv_rect=UV_PLASTER)  # West wall
    _add_box_clean(bm, gx0, gx1, gy1 - 0.18, gy1, 0.12, 1.05, mat_idx=0, uv_rect=UV_PLASTER)  # North wall
    _add_box_clean(bm, gx0, gx1 - 0.45, gy0, gy0 + 0.18, 0.12, 1.05, mat_idx=0, uv_rect=UV_PLASTER)  # South partial wall
    # Wooden sill shelf inside guard booth
    _add_box_clean(bm, gx0 + 0.18, gx1 - 0.08, gy0 + 0.18, gy0 + 0.62, 0.92, 0.98, mat_idx=0, uv_rect=UV_TIMBER)
    # 4 corner timber canopy posts
    for px in (gx0 + 0.09, gx1 - 0.09):
        for py in (gy0 + 0.09, gy1 - 0.09):
            _add_box_clean(bm, px - 0.065, px + 0.065, py - 0.065, py + 0.065, 0.12, 2.66, mat_idx=0, uv_rect=UV_TIMBER)
    # Timber eaves frame
    _add_box_clean(bm, gx0 - 0.05, gx1 + 0.05, gy0, gy0 + 0.12, 2.58, 2.70, mat_idx=0, uv_rect=UV_TIMBER)
    _add_box_clean(bm, gx0 - 0.05, gx1 + 0.05, gy1 - 0.12, gy1, 2.58, 2.70, mat_idx=0, uv_rect=UV_TIMBER)
    _add_box_clean(bm, gx0, gx0 + 0.12, gy0, gy1, 2.58, 2.70, mat_idx=0, uv_rect=UV_TIMBER)
    _add_box_clean(bm, gx1 - 0.12, gx1, gy0, gy1, 2.58, 2.70, mat_idx=0, uv_rect=UV_TIMBER)
    # Pitched overhanging rusty corrugated zinc tin roof (shed slope higher on road side so rain sheds west!)
    _add_box_clean(
        bm, gx0 - 0.35, gx1 + 0.32, gy0 - 0.35, gy1 + 0.35, 2.86, 2.94,
        mat_idx=0, uv_rect=UV_TINROOF,
        rot_euler=(0.0, math.radians(-11.0), 0.0),
        pivot=((gx0 + gx1) * 0.5, (gy0 + gy1) * 0.5, 2.90),
    )

    # 4. Red-and-White Striped Wooden Counterweighted Manual Barrier Arm (OPEN at 58 deg upward!)
    #    Pivot at X = -5.75, Y = -0.70, Z = 1.32 -> at X = -4.30, height Z = 1.32 + 1.45*tan(58) = 3.64m (> 3.4m!)
    piv_x, piv_y, piv_z = -5.75, -0.70, 1.32
    arm_ang = math.radians(58.0)
    arm_dir = Vector((math.cos(arm_ang), 0.0, math.sin(arm_ang)))
    # Heavy twin-post pivot cradle grounded at Z=0
    for dy in (-0.14, 0.14):
        _add_box_clean(bm, piv_x - 0.09, piv_x + 0.09, piv_y + dy - 0.06, piv_y + dy + 0.06, 0.00, 1.48, mat_idx=0, uv_rect=UV_TIMBER)
    _add_box_clean(bm, piv_x - 0.28, piv_x + 0.28, piv_y - 0.26, piv_y + 0.26, 0.00, 0.22, mat_idx=0, uv_rect=UV_PLASTER)
    _add_cyl_clean(bm, (piv_x, piv_y - 0.22, piv_z), (piv_x, piv_y + 0.22, piv_z), 0.036, 0.036, segs=8, mat_idx=0, uv_rect=UV_TINROOF)

    # Striped barrier arm pole: extends from -1.35m (counterweight side) to +5.10m (roadside tip)
    p_tail = Vector((piv_x, piv_y, piv_z)) - arm_dir * 1.35
    p_tip = Vector((piv_x, piv_y, piv_z)) + arm_dir * 5.10
    _add_cyl_clean(bm, p_tail, p_tip, 0.068, 0.042, segs=8, mat_idx=0, uv_rect=UV_BARRIER, smooth=False, v_tile=1.0)
    # Counterweight concrete/iron drum hung at tail end (clears ground at Z~0.18m)
    _add_cyl_clean(
        bm,
        p_tail - arm_dir * 0.06 + Vector((0, -0.18, 0)),
        p_tail - arm_dir * 0.06 + Vector((0, 0.18, 0)),
        0.18, 0.18, segs=10, mat_idx=0, uv_rect=UV_PLASTER,
    )
    # East roadside wooden receiving catch-fork post at X = +4.95, Y = -0.70 (outside central 8.6m corridor!)
    _add_box_clean(bm, 4.86, 5.04, -0.79, -0.61, 0.00, 1.24, mat_idx=0, uv_rect=UV_TIMBER)
    _add_box_clean(bm, 4.86, 5.04, -0.84, -0.76, 1.20, 1.44, mat_idx=0, uv_rect=UV_TIMBER)
    _add_box_clean(bm, 4.86, 5.04, -0.64, -0.56, 1.20, 1.44, mat_idx=0, uv_rect=UV_TIMBER)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("BorderGate1977")
    bm.to_mesh(mesh)
    bm.free()
    mesh.validate(verbose=False)
    obj = bpy.data.objects.new("BorderGate1977", mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(mat_struct)
    obj.data.materials.append(mat_sign)

    out_path, tris, mats = export_scene_glb("border_gate_1977.glb")
    if preview_dir:
        render_preview(os.path.join(preview_dir, "a2_border_gate_front.png"), (1.2, -13.5, 3.0), (-0.8, 0.0, 2.6), lens=28.0)
        render_preview(os.path.join(preview_dir, "a2_border_gate_sign.png"), (0.0, -5.8, 3.85), (0.0, 0.0, 3.96), lens=42.0)
    return out_path, tris, mats


# ==============================================================================
# A3. BORDER_MILESTONE_1977.GLB (<= 900 TRIS, 1 MAT, OBELISK + KM POST "22B")
# ==============================================================================

def _build_milestone_material():
    sz = 512
    half = sz // 2
    n1 = _fbm_2d(sz, sz, (64, 32, 16, 8), (0.45, 0.28, 0.17, 0.10), seed=4301)
    n2 = _fbm_2d(sz, sz, (16, 8, 4), (0.50, 0.30, 0.20), seed=4309)
    uu, vv = np.meshgrid(np.linspace(0, 1, sz, dtype=np.float32), np.linspace(0, 1, sz, dtype=np.float32))

    alb = np.zeros((sz, sz, 3), dtype=np.float32)
    rgh = np.full((sz, sz), 0.86, dtype=np.float32)
    hgt = np.zeros((sz, sz), dtype=np.float32)

    # Left half (u: 0..0.5): Moss-weathered 1970s border concrete obelisk
    c_base = _srgb_hex("#7C7A70")
    c_dark = _srgb_hex("#515048")
    c_moss = _srgb_hex("#394A2D")
    c_mud = _srgb_hex("#693C27")
    left_rgb = c_base[None, None, :] * (0.82 + 0.30 * n1[:, :half, None])
    left_rgb = left_rgb * (1.0 - 0.35 * n2[:, :half, None]) + c_dark[None, None, :] * (0.35 * n2[:, :half, None])
    # Heavy tropical moss near top & crevices, laterite red mud at bottom 30%
    moss_m = np.clip((n1[:, :half] - 0.42) * 1.9, 0.0, 1.0) * (0.35 + 0.65 * vv[:, :half])
    mud_m = (1.0 - _smoothstep(0.06, 0.34, vv[:, :half])) * np.clip(0.35 + n2[:, :half] * 0.9, 0.0, 0.80)
    left_rgb = left_rgb * (1.0 - moss_m[:, :, None] * 0.62) + c_moss[None, None, :] * (moss_m[:, :, None] * 0.62)
    left_rgb = left_rgb * (1.0 - mud_m[:, :, None]) + c_mud[None, None, :] * mud_m[:, :, None]

    # Engraved "VN / 1977" plaque on obelisk upper-mid face
    ob_txt = _render_text_mask_pil(
        half, sz,
        [
            {"text": "VN", "x": half * 0.50, "y": sz * 0.34, "size": 52, "font": "timesbd", "anchor": "mm"},
            {"text": "118", "x": half * 0.50, "y": sz * 0.47, "size": 40, "font": "timesbd", "anchor": "mm"},
        ],
        name="obelisk_engrave",
    )
    left_rgb *= (1.0 - ob_txt[:, :, None] * 0.48)
    alb[:, :half] = left_rgb
    rgh[:, :half] = np.clip(0.84 + (n2[:, :half] - 0.5) * 0.14 + mud_m * 0.05, 0.74, 0.94)
    hgt[:, :half] = n1[:, :half] * 0.55 + n2[:, :half] * 0.45 - ob_txt * 0.65

    # Right half (u: 0.5..1.0): Roadside kilometer post "22B" (faded red-oxide arched cap + whitewash + black "22B")
    k_wht = _srgb_hex("#C6C0AE")
    k_red = _srgb_hex("#8D2C25")
    k_blk = _srgb_hex("#22201D")
    k_cap = _smoothstep(0.70, 0.74, vv[:, half:])
    right_rgb = k_wht[None, None, :] * (1.0 - k_cap[:, :, None]) + k_red[None, None, :] * k_cap[:, :, None]
    right_rgb *= (0.84 + 0.24 * n1[:, half:, None])
    peel = _smoothstep(0.62, 0.72, n1[:, half:] * 0.65 + n2[:, half:] * 0.45)
    right_rgb = right_rgb * (1.0 - peel[:, :, None] * 0.65) + c_base[None, None, :] * (peel[:, :, None] * 0.65)

    km_txt = _render_text_mask_pil(
        half, sz,
        [
            {"text": "QL", "x": half * 0.50, "y": sz * 0.20, "size": 34, "font": "arialbd", "anchor": "mm"},
            {"text": "22B", "x": half * 0.50, "y": sz * 0.46, "size": 68, "font": "arialbd", "anchor": "mm", "stroke": 1},
            {"text": "XA MAT", "x": half * 0.50, "y": sz * 0.64, "size": 28, "font": "arialbd", "anchor": "mm"},
        ],
        name="km_22b",
    )
    km_wear = np.clip(1.0 - peel * 0.75, 0.25, 1.0)
    # "QL" on red cap painted off-white; "22B" & "XA MAT" on lower white body painted dark charcoal!
    is_top_txt = km_txt * k_cap * km_wear
    is_bot_txt = km_txt * (1.0 - k_cap) * km_wear
    right_rgb = right_rgb * (1.0 - is_top_txt[:, :, None] * 0.85) + k_wht[None, None, :] * (is_top_txt[:, :, None] * 0.85)
    right_rgb = right_rgb * (1.0 - is_bot_txt[:, :, None] * 0.88) + k_blk[None, None, :] * (is_bot_txt[:, :, None] * 0.88)

    km_mud = (1.0 - _smoothstep(0.06, 0.32, vv[:, half:])) * np.clip(0.40 + n2[:, half:] * 0.85, 0.0, 0.82)
    right_rgb = right_rgb * (1.0 - km_mud[:, :, None]) + c_mud[None, None, :] * km_mud[:, :, None]
    alb[:, half:] = right_rgb
    rgh[:, half:] = np.clip(0.80 + (n2[:, half:] - 0.5) * 0.14 + peel * 0.08, 0.70, 0.94)
    hgt[:, half:] = n1[:, half:] * 0.45 + n2[:, half:] * 0.40 - peel * 0.35

    return make_pbr_mat(
        "Mat_BorderMilestone_1977",
        alb_arr=np.clip(alb, 0.0, 1.0),
        rgh_arr=_downsample_2x(rgh),
        nrm_arr=_height_to_normal(_downsample_2x(hgt), strength=2.6),
        metallic_val=0.0,
        nrm_str=0.88,
    )


def build_border_milestone_1977(preview_dir=None):
    clean_scene()
    mat = _build_milestone_material()
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()

    # 1. Low Moss-Weathered 1970s Concrete Border Obelisk (0.55 x 0.55 x 1.25m, grounded at Z=0.0)
    # Footing plinth
    _add_box_clean(bm, -0.34, 0.34, -0.34, 0.34, 0.00, 0.15, mat_idx=0, uv_rect=(0.02, 0.02, 0.48, 0.25), bevel=0.015)

    # Tapered obelisk body (Z = 0.15..1.05, width 0.55 -> 0.42) + pyramidal apex (Z = 1.05..1.25)
    b0, b1 = 0.275, 0.210
    z0, z1, z_tip = 0.15, 1.05, 1.25
    r_bot = [bm.verts.new((-b0, -b0, z0)), bm.verts.new((b0, -b0, z0)), bm.verts.new((b0, b0, z0)), bm.verts.new((-b0, b0, z0))]
    r_top = [bm.verts.new((-b1, -b1, z1)), bm.verts.new((b1, -b1, z1)), bm.verts.new((b1, b1, z1)), bm.verts.new((-b1, b1, z1))]
    v_tip = bm.verts.new((0.0, 0.0, z_tip))
    for i in range(4):
        ni = (i + 1) % 4
        f_side = bm.faces.new((r_bot[i], r_bot[ni], r_top[ni], r_top[i]))
        f_side.material_index = 0
        # Map side faces cleanly into left-half concrete texture (engraved VN 118 reads upright on front/back!)
        u_a, u_b = (0.04, 0.46) if (i in (0, 2)) else (0.02, 0.16)
        for lp, (u, v) in zip(f_side.loops, ((u_a, 0.12), (u_b, 0.12), (u_b, 0.88), (u_a, 0.88))):
            lp[uv_layer].uv = (u, v)
        f_cap = bm.faces.new((r_top[i], r_top[ni], v_tip))
        f_cap.material_index = 0
        for lp, (u, v) in zip(f_cap.loops, ((0.06, 0.86), (0.44, 0.86), (0.25, 0.98))):
            lp[uv_layer].uv = (u, v)

    # 2. Companion Roadside Kilometer Post "22B" (0.24 x 0.14 x 0.88m at X=+0.82, Y=-0.12, slight organic tilt)
    kx, ky = 0.82, -0.12
    kw, kd = 0.125, 0.075
    kh_rect = 0.72
    n_arch = 8
    # Build arched profile in (X, Z) and extrude along Y from -kd to +kd
    prof = [(-kw, 0.0), (kw, 0.0)]
    for i in range(n_arch + 1):
        ang = (i / float(n_arch)) * math.pi
        prof.append((kw * math.cos(ang), kh_rect + kw * 1.15 * math.sin(ang)))
    front_v = [bm.verts.new((kx + px, ky - kd, pz)) for (px, pz) in prof]
    back_v = [bm.verts.new((kx + px, ky + kd, pz)) for (px, pz) in prof]
    n_p = len(prof)
    km_faces = []
    f_km_s = bm.faces.new(front_v)
    f_km_n = bm.faces.new(list(reversed(back_v)))
    km_faces.extend([f_km_s, f_km_n])
    for i in range(n_p):
        ni = (i + 1) % n_p
        km_faces.append(bm.faces.new((front_v[i], back_v[i], back_v[ni], front_v[ni])))
    # Map UVs on South & North faces so "22B" reads left-to-right on BOTH sides!
    max_h = kh_rect + kw * 1.15
    for f_face, flip_x in ((f_km_s, False), (f_km_n, True)):
        f_face.material_index = 0
        for lp in f_face.loops:
            lx = (lp.vert.co.x - kx) / (2.0 * kw) + 0.5
            if flip_x:
                lx = 1.0 - lx
            lz = lp.vert.co.z / max_h
            lp[uv_layer].uv = (0.52 + np.clip(lx, 0.0, 1.0) * 0.46, 0.02 + np.clip(lz, 0.0, 1.0) * 0.96)
    for f_side in km_faces[2:]:
        f_side.material_index = 0
        for lp in f_side.loops:
            lz = lp.vert.co.z / max_h
            lp[uv_layer].uv = (0.53, 0.02 + np.clip(lz, 0.0, 1.0) * 0.94)

    # Slight 3-degree weathered ground lean on kilometer post
    km_verts = list({v for f in km_faces for v in f.verts})
    xf_tilt = Matrix.Translation((kx, ky, 0.0)) @ Euler((0.0, math.radians(3.0), math.radians(-10.0)), "XYZ").to_matrix().to_4x4() @ Matrix.Translation((-kx, -ky, 0.0))
    bmesh.ops.transform(bm, matrix=xf_tilt, verts=km_verts)
    # Clamp minimum Z >= 0.0
    for v in km_verts:
        if v.co.z < 0.0:
            v.co.z = 0.0

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("BorderMilestone1977")
    bm.to_mesh(mesh)
    bm.free()
    mesh.validate(verbose=False)
    obj = bpy.data.objects.new("BorderMilestone1977", mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(mat)

    out_path, tris, mats = export_scene_glb("border_milestone_1977.glb")
    if preview_dir:
        render_preview(os.path.join(preview_dir, "a3_milestone.png"), (0.85, -2.55, 0.95), (0.35, -0.05, 0.58), lens=40.0)
    return out_path, tris, mats


# ==============================================================================
# A4. TRUCK_CARGO_1977_STATIC.GLB (<= 4,500 TRIS, 3 MATS, 6.6x2.35x2.85m, HOOD -Z, OPEN REAR +Z)
# ==============================================================================

def _build_truck_materials():
    # --- Mat 1: 1024x1024 Metal Cab/Hood/Fenders/Grille/Slit-Headlights/Wet Glass Atlas ---
    sz = 1024
    half = sz // 2
    n1 = _fbm_2d(half, half, (64, 32, 16, 8), (0.45, 0.28, 0.17, 0.10), seed=4401)
    n2 = _fbm_2d(half, half, (16, 8, 4), (0.50, 0.30, 0.20), seed=4409)
    uu, vv = np.meshgrid(np.linspace(0, 1, half, dtype=np.float32), np.linspace(0, 1, half, dtype=np.float32))

    alb = np.zeros((sz, sz, 3), dtype=np.float32)
    rgh = np.full((sz, sz), 0.74, dtype=np.float32)
    met = np.zeros((sz, sz), dtype=np.float32)
    hgt = np.zeros((sz, sz), dtype=np.float32)

    olive = _srgb_hex("#3F4B30")
    olive_fade = _srgb_hex("#535F42")
    rust = _srgb_hex("#5E3420")
    mud = _srgb_hex("#633925")
    dark_steel = _srgb_hex("#232524")

    # Q0 (0..0.5, 0..0.5): Weathered Soviet olive-drab painted cab steel with laterite mud lower splash
    q0 = olive[None, None, :] + (olive_fade - olive)[None, None, :] * (n1 * 0.65)[:, :, None]
    chip = _smoothstep(0.68, 0.76, n1 * 0.65 + n2 * 0.45)
    mud_m = (1.0 - _smoothstep(0.05, 0.30, vv)) * np.clip(0.35 + n2 * 0.90, 0.0, 0.78)
    q0 = q0 * (1.0 - chip[:, :, None] * 0.65) + rust[None, None, :] * (chip[:, :, None] * 0.65)
    q0 = q0 * (1.0 - mud_m[:, :, None]) + mud[None, None, :] * mud_m[:, :, None]
    alb[:half, :half] = q0
    rgh[:half, :half] = np.clip(0.64 + (n2 - 0.5) * 0.12 + mud_m * 0.24 + chip * 0.18, 0.56, 0.92)
    met[:half, :half] = np.clip(0.24 * (1.0 - mud_m) * (1.0 - chip * 0.4), 0.0, 0.30)
    hgt[:half, :half] = n1 * 0.25 + n2 * 0.20 + mud_m * 0.45

    # Q1 (0..0.5, 0.5..1.0): Slatted Soviet truck radiator grille (Zil-130 / CA-30 vertical bars)
    slats = _smoothstep(0.35, 0.65, np.sin(uu * 13.0 * math.tau) * 0.5 + 0.5)
    bar_frame = (vv > 0.10) & (vv < 0.90) & (uu > 0.06) & (uu < 0.94)
    q1 = np.where(
        bar_frame[:, :, None],
        olive[None, None, :] * slats[:, :, None] + dark_steel[None, None, :] * (1.0 - slats[:, :, None]) * 0.65,
        olive[None, None, :] * (0.85 + 0.22 * n1[:, :, None]),
    )
    q1 = q1 * (1.0 - mud_m[:, :, None] * 0.55) + mud[None, None, :] * (mud_m[:, :, None] * 0.55)
    alb[:half, half:] = q1
    rgh[:half, half:] = np.clip(0.66 + (1.0 - slats) * 0.18, 0.58, 0.88)
    met[:half, half:] = np.clip(0.26 * slats, 0.06, 0.30)
    hgt[:half, half:] = slats * 0.75 * bar_frame

    # Q2 (0.5..1.0, 0..0.5): Blackout taped slit-hooded headlights (dark taped cover + faint amber-pale narrow horizontal slit!)
    dx = (uu - 0.5) * 2.0
    dy = (vv - 0.5) * 2.0
    rad = np.sqrt(dx * dx + dy * dy)
    in_lens = (rad < 0.76).astype(np.float32)
    slit = ((np.abs(dy + 0.04) < 0.12) & (np.abs(dx) < 0.56)).astype(np.float32)
    tape_col = _srgb_hex("#222321")
    slit_col = _srgb_hex("#BDA876")  # dim blackout glass slit, NOT neon emissive!
    q2 = olive[None, None, :] * (1.0 - in_lens[:, :, None]) + tape_col[None, None, :] * in_lens[:, :, None]
    q2 = q2 * (1.0 - slit[:, :, None]) + slit_col[None, None, :] * slit[:, :, None]
    q2 *= (0.88 + 0.18 * n2[:, :, None])
    alb[half:, :half] = q2
    rgh[half:, :half] = np.clip(0.76 - slit * 0.34, 0.40, 0.84)
    met[half:, :half] = np.where(in_lens < 0.5, 0.25, 0.04).astype(np.float32)
    hgt[half:, :half] = (1.0 - slit) * 0.40 + n2 * 0.20

    # Q3 (0.5..1.0, 0.5..1.0): Dark rain-streaked cab windshield glass
    glass_col = _srgb_hex("#1D2429")
    wiper_arc = np.exp(-(((np.sqrt((uu - 0.5) ** 2 + (vv - 0.08) ** 2) - 0.68) / 0.12) ** 2))
    q3 = glass_col[None, None, :] * (0.85 + 0.25 * n1[:, :, None]) + _srgb_hex("#354148")[None, None, :] * (wiper_arc[:, :, None] * 0.18)
    alb[half:, half:] = q3
    rgh[half:, half:] = np.clip(0.32 + (1.0 - wiper_arc) * 0.24 + (n2 - 0.5) * 0.08, 0.24, 0.62)
    met[half:, half:] = 0.08
    hgt[half:, half:] = n2 * 0.12

    mat_body = make_pbr_mat(
        "Mat_Truck_BodyMetal",
        alb_arr=np.clip(alb, 0.0, 1.0),
        rgh_arr=_downsample_2x(rgh),
        nrm_arr=_height_to_normal(_downsample_2x(hgt), strength=2.4),
        met_arr=_downsample_2x(met),
        nrm_str=0.82,
    )

    # --- Mat 2: 1024x1024 Olive Waterproof Canvas Canopy (top) + Weathered Cargo Bed Timber Planks/Benches (bottom) ---
    alb2 = np.zeros((sz, sz, 3), dtype=np.float32)
    rgh2 = np.full((sz, sz), 0.84, dtype=np.float32)
    hgt2 = np.zeros((sz, sz), dtype=np.float32)

    u2, v2 = np.meshgrid(np.linspace(0, 1, sz, dtype=np.float32), np.linspace(0, 1, half, dtype=np.float32))
    nt1 = _fbm_2d(half, sz, (64, 32, 16, 8), (0.45, 0.28, 0.17, 0.10), seed=4421)
    nt2 = _fbm_2d(half, sz, (16, 8, 4), (0.50, 0.30, 0.20), seed=4429)

    # Bottom half: Weathered olive-stained & scuffed cargo timber planks + benches
    tw_olive = _srgb_hex("#454935")
    tw_bare = _srgb_hex("#5A4531")
    tw_mud = _srgb_hex("#5E3724")
    p_grain = np.sin(v2 * 64.0 + nt1 * 9.0) * 0.5 + 0.5
    p_gap = np.exp(-(((np.abs((v2 * 6.0) % 1.0 - 0.5) - 0.48) / 0.025) ** 2))
    wear_b = _smoothstep(0.45, 0.72, nt1 * 0.8 + nt2 * 0.3)
    b_rgb = tw_olive[None, None, :] * (1.0 - wear_b[:, :, None] * 0.65) + tw_bare[None, None, :] * (wear_b[:, :, None] * 0.65)
    b_rgb *= (0.78 + 0.34 * p_grain[:, :, None]) * (1.0 - p_gap[:, :, None] * 0.52)
    b_mud = np.clip((nt2 - 0.55) * 1.4, 0.0, 0.45)
    b_rgb = b_rgb * (1.0 - b_mud[:, :, None]) + tw_mud[None, None, :] * b_mud[:, :, None]
    alb2[:half, :] = b_rgb
    rgh2[:half, :] = np.clip(0.80 + (nt2 - 0.5) * 0.12 + wear_b * 0.06, 0.72, 0.92)
    hgt2[:half, :] = p_grain * 0.45 + nt2 * 0.30 - p_gap * 0.65

    # Top half: Heavy olive-drab rain-dampened waterproof canvas tarp with stitched rib seams
    cv_base = _srgb_hex("#434C37")
    cv_dark = _srgb_hex("#2E3526")
    cv_hi = _srgb_hex("#576148")
    weave = (np.sin(u2 * 180.0 * math.tau) * np.sin(v2 * 90.0 * math.tau)) * 0.5 + 0.5
    rib_seam = np.exp(-(((np.abs((u2 * 4.0) % 1.0 - 0.5) - 0.48) / 0.018) ** 2))
    c_rgb = cv_base[None, None, :] + (cv_hi - cv_base)[None, None, :] * ((nt1 - 0.45) * 0.55 + (weave - 0.5) * 0.18)[:, :, None]
    c_rgb = c_rgb * (1.0 - (0.5 - nt2) * 0.30 * (nt2 < 0.5))[:, :, None]
    c_rgb = c_rgb * (1.0 - rib_seam[:, :, None] * 0.32) + cv_dark[None, None, :] * (rib_seam[:, :, None] * 0.32)
    alb2[half:, :] = c_rgb
    rgh2[half:, :] = np.clip(0.82 + (nt2 - 0.5) * 0.10, 0.74, 0.92)
    hgt2[half:, :] = weave * 0.35 + nt1 * 0.40 + rib_seam * 0.45

    mat_wood_cv = make_pbr_mat(
        "Mat_Truck_TimberCanvas",
        alb_arr=np.clip(alb2, 0.0, 1.0),
        rgh_arr=_downsample_2x(rgh2),
        nrm_arr=_height_to_normal(_downsample_2x(hgt2), strength=2.4),
        metallic_val=0.0,
        nrm_str=0.85,
    )

    # --- Mat 3: 512x512 Mud-Splattered Tires & Dark Oxidized Chassis Steel ---
    ts = 512
    th = ts // 2
    tn1 = _fbm_2d(ts, ts, (48, 24, 12, 6), (0.45, 0.28, 0.17, 0.10), seed=4451)
    tn2 = _fbm_2d(ts, ts, (16, 8, 4), (0.50, 0.30, 0.20), seed=4459)
    tu, tv = np.meshgrid(np.linspace(0, 1, ts, dtype=np.float32), np.linspace(0, 1, ts, dtype=np.float32))

    alb3 = np.zeros((ts, ts, 3), dtype=np.float32)
    rgh3 = np.full((ts, ts), 0.84, dtype=np.float32)
    met3 = np.zeros((ts, ts), dtype=np.float32)
    hgt3 = np.zeros((ts, ts), dtype=np.float32)

    rubber = _srgb_hex("#1D1D1C")
    mud3 = _srgb_hex("#643A24")
    chassis = _srgb_hex("#2C2F2B")

    # Left half: Heavy military chevron tire tread (bottom 55%) + matte muddy rubber sidewall (top 45%)!
    t_split = int(ts * 0.55)
    chev = np.sin((tv[:t_split, :th] * 26.0 + np.abs(tu[:t_split, :th] * 2.0 - 0.5) * 5.0) * math.tau) * 0.5 + 0.5
    t_mud = np.clip((1.0 - chev) * 0.72 + (tn1[:t_split, :th] - 0.36) * 0.85, 0.0, 0.82)
    alb3[:t_split, :th] = rubber[None, None, :] * (1.0 - t_mud[:, :, None]) + mud3[None, None, :] * t_mud[:, :, None]
    rgh3[:t_split, :th] = np.clip(0.76 + t_mud * 0.14 + (tn2[:t_split, :th] - 0.5) * 0.08, 0.68, 0.94)
    hgt3[:t_split, :th] = chev * 0.75 + tn2[:t_split, :th] * 0.25

    # Matte sidewall rubber with concentric tire mold ring & outer red-mud rim!
    su_sw = (tu[t_split:, :th] * 2.0 - 0.5) * 2.0
    sv_sw = ((tv[t_split:, :th] - 0.55) / 0.45 - 0.5) * 2.0
    r_sw = np.sqrt(su_sw * su_sw + sv_sw * sv_sw)
    sw_mud = _smoothstep(0.58, 0.92, r_sw) * np.clip(0.35 + tn1[t_split:, :th] * 0.85, 0.0, 0.72)
    sw_ring = np.exp(-(((r_sw - 0.66) / 0.05) ** 2)) * 0.25
    alb3[t_split:, :th] = rubber[None, None, :] * (1.0 - sw_mud[:, :, None]) + mud3[None, None, :] * sw_mud[:, :, None]
    rgh3[t_split:, :th] = np.clip(0.78 + sw_mud * 0.12 + (tn2[t_split:, :th] - 0.5) * 0.06, 0.72, 0.92)
    hgt3[t_split:, :th] = sw_ring + tn2[t_split:, :th] * 0.25

    # Right half: Dark oxidized steel chassis rails, axles, wheel hubs & olive rim caps
    ch_mud = np.clip((tn1[:, th:] - 0.48) * 1.4, 0.0, 0.60)
    alb3[:, th:] = chassis[None, None, :] * (0.82 + 0.28 * tn2[:, th:, None]) * (1.0 - ch_mud[:, :, None]) + mud3[None, None, :] * ch_mud[:, :, None]
    rgh3[:, th:] = np.clip(0.64 + ch_mud * 0.24, 0.58, 0.90)
    met3[:, th:] = np.clip(0.38 * (1.0 - ch_mud), 0.04, 0.42)
    hgt3[:, th:] = tn2[:, th:] * 0.45

    mat_tires = make_pbr_mat(
        "Mat_Truck_TiresChassis",
        alb_arr=np.clip(alb3, 0.0, 1.0),
        rgh_arr=_downsample_2x(rgh3),
        nrm_arr=_height_to_normal(_downsample_2x(hgt3), strength=2.5),
        met_arr=_downsample_2x(met3),
        nrm_str=0.88,
    )
    return mat_body, mat_wood_cv, mat_tires


def build_truck_cargo_1977_static(preview_dir=None):
    """
    1970s Soviet-bloc olive military cargo truck (Zil-130 / CA-30 silhouette):
      - Length: 6.58m along Y_blender (Z_godot)
      - Width : 2.35m along X
      - Height: 2.85m along Z_blender (Y_godot), grounded strictly at Z=0.0
      - Front Hood facing +Y_blender (-Z_godot)
      - Open Rear Canopy at -Y_blender (+Z_godot) with interior wooden troop benches & solid double-walled canvas!
    """
    clean_scene()
    mat_body, mat_wood_cv, mat_tires = _build_truck_materials()
    bm = bmesh.new()

    UV_OLIVE = (0.02, 0.02, 0.48, 0.48)
    UV_GRILLE = (0.52, 0.02, 0.98, 0.48)
    UV_LAMP = (0.02, 0.52, 0.48, 0.98)
    UV_GLASS = (0.52, 0.52, 0.98, 0.98)
    UV_TIMBER = (0.02, 0.02, 0.98, 0.48)
    UV_CANVAS = (0.02, 0.52, 0.98, 0.98)
    UV_TIRE_TREAD = (0.02, 0.02, 0.48, 0.53)
    UV_TIRE_SIDE = (0.02, 0.57, 0.48, 0.98)
    UV_CHASSIS = (0.52, 0.02, 0.98, 0.98)

    # 1. Chassis C-Rails, Front Bumper, Fuel Tank, Spare Wheel & Axles (mat_idx=2)
    for sx in (-0.44, 0.44):
        _add_box_clean(bm, sx - 0.06, sx + 0.06, -3.14, 3.22, 0.62, 0.84, mat_idx=2, uv_rect=UV_CHASSIS)
    # Front steel bumper + tow hooks at +Y_blender (-Z_godot FRONT!)
    _add_box_clean(bm, -1.16, 1.16, 3.18, 3.32, 0.54, 0.76, mat_idx=2, uv_rect=UV_CHASSIS, bevel=0.014)
    for hx in (-0.54, 0.54):
        _add_box_clean(bm, hx - 0.04, hx + 0.04, 3.30, 3.40, 0.60, 0.70, mat_idx=2, uv_rect=UV_CHASSIS)
    # Rear bumper rail + tow pintle
    _add_box_clean(bm, -0.96, 0.96, -3.22, -3.10, 0.62, 0.78, mat_idx=2, uv_rect=UV_CHASSIS)
    # Axles & differentials
    _add_cyl_clean(bm, (-0.98, 2.26, 0.50), (0.98, 2.26, 0.50), 0.068, 0.068, segs=8, mat_idx=2, uv_rect=UV_CHASSIS)
    _add_cyl_clean(bm, (-0.98, -1.62, 0.50), (0.98, -1.62, 0.50), 0.082, 0.082, segs=8, mat_idx=2, uv_rect=UV_CHASSIS)
    # Under-bed fuel tank (right) & spare tire slung under left
    _add_box_clean(bm, 0.56, 1.02, -0.45, 0.35, 0.54, 0.92, mat_idx=0, uv_rect=UV_OLIVE, bevel=0.025)
    _add_cyl_clean(bm, (-0.88, -0.20, 0.62), (-0.56, -0.20, 0.62), 0.44, 0.44, segs=12, mat_idx=2, uv_rect=UV_TIRE_TREAD)

    # 2. 6 Heavy Mud-Splattered Military Tires (radius 0.50m -> bottom at Z=0.00 EXACT!)
    #    18-segment smooth tire tread + separate matte muddy sidewall caps + recessed olive/steel rim hub!
    def _add_wheel(wx0, wx1, wy, r=0.50):
        # Tread rim cylinder (uncapped -> maps tread cleanly!)
        _add_cyl_clean(bm, (wx0, wy, r), (wx1, wy, r), r, r, segs=18, mat_idx=2, uv_rect=UV_TIRE_TREAD, cap_ends=False, smooth=True)
        # Beveled sidewall rings on both sides mapped to matte rubber sidewall!
        _add_cyl_clean(bm, (wx0 - 0.008, wy, r), (wx0 + 0.015, wy, r), r * 0.94, r, segs=18, mat_idx=2, uv_rect=UV_TIRE_SIDE, cap_ends=True, smooth=True)
        _add_cyl_clean(bm, (wx1 - 0.015, wy, r), (wx1 + 0.008, wy, r), r, r * 0.94, segs=18, mat_idx=2, uv_rect=UV_TIRE_SIDE, cap_ends=True, smooth=True)
        # Recessed steel rim hub on outer side
        sgn = 1.0 if (wx0 + wx1) > 0 else -1.0
        ox = wx1 if sgn > 0 else wx0
        _add_cyl_clean(bm, (ox - sgn * 0.02, wy, r), (ox + sgn * 0.042, wy, r), r * 0.52, r * 0.44, segs=12, mat_idx=2, uv_rect=UV_CHASSIS)

    _add_wheel(-1.14, -0.82, 2.26)
    _add_wheel(0.82, 1.14, 2.26)
    # Dual rear wheels (inner + outer pair)
    _add_wheel(-1.16, -0.86, -1.62)
    _add_wheel(-0.82, -0.54, -1.62)
    _add_wheel(0.54, 0.82, -1.62)
    _add_wheel(0.86, 1.16, -1.62)

    # 3. 1970s Soviet Hood, Grille, Fenders, Blackout Slit-Hooded Headlights & Cab (mat_idx=0)
    # Iconic rounded hood (Y = +1.78 .. +3.16, Z = 0.88 .. 1.66)
    _add_box_clean(bm, -0.68, 0.68, 1.76, 3.14, 0.90, 1.62, mat_idx=0, uv_rect=UV_OLIVE, bevel=0.08)
    # Front slatted radiator grille panel facing +Y_blender (-Z_godot)
    _add_box_clean(bm, -0.62, 0.62, 3.12, 3.20, 0.92, 1.54, mat_idx=0, uv_rect=UV_GRILLE, bevel=0.015)

    # Curved front fenders + running-board side steps
    for sgn in (-1.0, 1.0):
        fx0, fx1 = (0.68, 1.16) if sgn > 0 else (-1.16, -0.68)
        _add_box_clean(bm, fx0, fx1, 1.72, 3.06, 1.06, 1.24, mat_idx=0, uv_rect=UV_OLIVE, bevel=0.04)
        _add_box_clean(bm, fx0, fx1, 2.94, 3.12, 0.82, 1.18, mat_idx=0, uv_rect=UV_OLIVE, bevel=0.03)
        # Running board below cab door
        sx0, sx1 = (0.86, 1.14) if sgn > 0 else (-1.14, -0.86)
        _add_box_clean(bm, sx0, sx1, 0.62, 1.74, 0.66, 0.74, mat_idx=2, uv_rect=UV_CHASSIS)
        # Blackout taped slit-hooded headlights mounted on front fenders!
        hx = sgn * 0.90
        _add_cyl_clean(bm, (hx, 3.00, 1.18), (hx, 3.18, 1.18), 0.105, 0.095, segs=10, mat_idx=0, uv_rect=UV_OLIVE)
        # Taped slit lens cap facing +Y
        _add_cyl_clean(bm, (hx, 3.17, 1.18), (hx, 3.195, 1.18), 0.092, 0.092, segs=10, mat_idx=0, uv_rect=UV_LAMP)
        # Metal blackout hood visor overhanging top half of headlight
        _add_box_clean(bm, hx - 0.11, hx + 0.11, 3.12, 3.26, 1.22, 1.28, mat_idx=0, uv_rect=UV_OLIVE, bevel=0.01)

    # Cab lower body & doors (Y = +0.52 .. +1.80, Z = 0.82 .. 1.68)
    _add_box_clean(bm, -1.04, 1.04, 0.52, 1.80, 0.82, 1.68, mat_idx=0, uv_rect=UV_OLIVE, bevel=0.04)
    # Cab upper greenhouse (slightly tapered inward) + split windshield + side windows
    _add_box_clean(bm, -0.96, 0.96, 0.56, 1.66, 1.64, 2.34, mat_idx=0, uv_rect=UV_OLIVE, bevel=0.06)
    # Front sloped dark windshield glass pane
    _add_box_clean(
        bm, -0.84, 0.84, 1.62, 1.71, 1.74, 2.22,
        mat_idx=0, uv_rect=UV_GLASS,
        rot_euler=(math.radians(-10.0), 0.0, 0.0),
        pivot=(0.0, 1.66, 1.98),
    )
    # Center windshield divider pillar + side window glass + side mirrors
    _add_box_clean(bm, -0.03, 0.03, 1.64, 1.73, 1.72, 2.24, mat_idx=0, uv_rect=UV_OLIVE)
    for sgn in (-1.0, 1.0):
        wx = sgn * 0.955
        _add_box_clean(bm, wx - 0.025, wx + 0.025, 0.78, 1.48, 1.76, 2.20, mat_idx=0, uv_rect=UV_GLASS)
        # Exterior side mirror bracket & mirror head
        mx0, mx1 = (0.98, 1.17) if sgn > 0 else (-1.17, -0.98)
        _add_cyl_clean(bm, (sgn * 0.96, 1.56, 1.82), (sgn * 1.15, 1.56, 1.94), 0.014, 0.014, segs=6, mat_idx=2, uv_rect=UV_CHASSIS)
        _add_box_clean(bm, sgn * 1.13 - 0.02, sgn * 1.13 + 0.02, 1.50, 1.60, 1.86, 2.08, mat_idx=2, uv_rect=UV_CHASSIS)

    # 4. Timber Cargo Bed, Sideboards, Interior Wooden Troop Benches & Exposed Hoops (mat_idx=1)
    #    Cargo bed floor top = Z=1.06m (open rear at Y=-3.20m = Godot +Z!)
    _add_box_clean(bm, -1.16, 1.16, -3.22, 0.42, 0.94, 1.06, mat_idx=1, uv_rect=UV_TIMBER)
    # Under-bed cross-sill joists
    for jy in (-2.90, -2.10, -1.20, -0.35, 0.30):
        _add_box_clean(bm, -1.08, 1.08, jy - 0.05, jy + 0.05, 0.84, 0.95, mat_idx=2, uv_rect=UV_CHASSIS)
    # Left & Right wooden cargo sideboards (Z=1.06..1.92m) + steel stake ribs
    for sgn in (-1.0, 1.0):
        bx0, bx1 = (1.07, 1.17) if sgn > 0 else (-1.17, -1.07)
        _add_box_clean(bm, bx0, bx1, -3.20, 0.40, 1.06, 1.92, mat_idx=1, uv_rect=UV_TIMBER)
        # Vertical external steel stake braces
        for sy in (-3.12, -2.26, -1.40, -0.54, 0.32):
            sx0, sx1 = (1.15, 1.175) if sgn > 0 else (-1.175, -1.15)
            _add_box_clean(bm, sx0, sx1, sy - 0.03, sy + 0.03, 1.02, 1.94, mat_idx=2, uv_rect=UV_CHASSIS)
    # Front timber bulkhead wall (behind cab, Y=+0.34..+0.42, Z=1.06..2.00)
    _add_box_clean(bm, -1.14, 1.14, 0.33, 0.42, 1.06, 1.98, mat_idx=1, uv_rect=UV_TIMBER)

    # Interior Wooden Troop Benches (Left & Right, bench top Z=1.48m = 0.42m above bed floor 1.06m!)
    for sgn in (-1.0, 1.0):
        bn_x0, bn_x1 = (0.66, 1.06) if sgn > 0 else (-1.06, -0.66)
        _add_box_clean(bm, bn_x0, bn_x1, -3.02, 0.28, 1.43, 1.48, mat_idx=1, uv_rect=UV_TIMBER, bevel=0.008)
        # Wooden bench support legs down to bed floor Z=1.06
        leg_x = sgn * 0.72
        for ly in (-2.80, -1.85, -0.90, 0.08):
            _add_box_clean(bm, leg_x - 0.035, leg_x + 0.035, ly - 0.035, ly + 0.035, 1.06, 1.43, mat_idx=1, uv_rect=UV_TIMBER)
        # Backrest slat rail along interior sideboard (Z=1.74..1.88)
        br_x0, br_x1 = (1.03, 1.07) if sgn > 0 else (-1.07, -1.03)
        _add_box_clean(bm, br_x0, br_x1, -3.02, 0.28, 1.74, 1.88, mat_idx=1, uv_rect=UV_TIMBER)

    # Folded-down / open rear tailgate hanging down at Y=-3.22m (Z=0.52..1.04m) so rear stays 100% OPEN!
    _add_box_clean(
        bm, -1.10, 1.10, -3.28, -3.20, 0.56, 1.04,
        mat_idx=1, uv_rect=UV_TIMBER,
        rot_euler=(math.radians(8.0), 0.0, 0.0),
        pivot=(0.0, -3.22, 1.04),
    )

    # 5. 5 Exposed Interior Arched Canopy Ribs + Solid Double-Walled Olive Canvas Tarp (Z max = 2.85m!)
    hoop_ys = [0.35, -0.52, -1.39, -2.26, -3.14]
    arch_profile = [
        (-1.14, 1.85),
        (-1.12, 2.34),
        (-0.95, 2.62),
        (-0.60, 2.77),
        ( 0.00, 2.82),
        ( 0.60, 2.77),
        ( 0.95, 2.62),
        ( 1.12, 2.34),
        ( 1.14, 1.85),
    ]
    for hy in hoop_ys:
        pts_r = [((ax * 0.965, hy, az - 0.025), 0.024) for (ax, az) in arch_profile]
        _add_tube_clean(bm, pts_r, segs=6, mat_idx=1, uv_rect=UV_TIMBER, cap_ends=False)
    # 3 longitudinal roof purlin battens inside canopy
    for px, pz in ((-0.74, 2.68), (0.0, 2.79), (0.74, 2.68)):
        _add_box_clean(bm, px - 0.024, px + 0.024, -3.15, 0.36, pz - 0.022, pz + 0.022, mat_idx=1, uv_rect=UV_TIMBER)

    # Solid double-walled canvas canopy shell (exterior + interior surfaces so player INSIDE never sees backface culling!)
    uv_layer = bm.loops.layers.uv.verify()
    canopy_ys = [0.38, -0.08, -0.52, -0.96, -1.39, -1.82, -2.26, -2.70, -3.18]
    outer_grid = []
    inner_grid = []
    thick = 0.022
    for iy, cy in enumerate(canopy_ys):
        ty = iy / float(len(canopy_ys) - 1)
        # Subtle realistic canvas sag between hoops (odd indices are mid-span between hoops!)
        sag = -0.026 if (iy % 2 == 1) else 0.0
        row_o, row_i = [], []
        for ix, (ax, az) in enumerate(arch_profile):
            tx = ix / float(len(arch_profile) - 1)
            # Outward normal approximation around canopy arch
            n_dir = Vector((ax, 0.0, max(0.0, az - 1.85))).normalized()
            p_out = Vector((ax * 1.018, cy, min(2.85, az + 0.028 + sag * (1.0 - abs(tx - 0.5) * 1.5))))
            p_in = p_out - n_dir * thick
            row_o.append((bm.verts.new(p_out), tx, ty))
            row_i.append((bm.verts.new(p_in), tx, ty))
        outer_grid.append(row_o)
        inner_grid.append(row_i)

    def _uv_cv(tx, ty):
        return (0.02 + ty * 0.96, 0.52 + tx * 0.46)

    for iy in range(len(canopy_ys) - 1):
        for ix in range(len(arch_profile) - 1):
            # Exterior face
            o00, x00, y00 = outer_grid[iy][ix]
            o10, x10, y10 = outer_grid[iy][ix + 1]
            o11, x11, y11 = outer_grid[iy + 1][ix + 1]
            o01, x01, y01 = outer_grid[iy + 1][ix]
            fo = bm.faces.new((o00, o01, o11, o10))
            fo.material_index = 1
            fo.smooth = True
            for lp, (tx, ty) in zip(fo.loops, ((x00, y00), (x01, y01), (x11, y11), (x10, y10))):
                lp[uv_layer].uv = _uv_cv(tx, ty)
            # Interior face (reversed winding so normals point INWARD toward seated squad!)
            i00, x00, y00 = inner_grid[iy][ix]
            i10, x10, y10 = inner_grid[iy][ix + 1]
            i11, x11, y11 = inner_grid[iy + 1][ix + 1]
            i01, x01, y01 = inner_grid[iy + 1][ix]
            fi = bm.faces.new((i00, i10, i11, i01))
            fi.material_index = 1
            fi.smooth = True
            for lp, (tx, ty) in zip(fi.loops, ((x00, y00), (x10, y10), (x11, y11), (x01, y01))):
                lp[uv_layer].uv = _uv_cv(tx, ty)

    # Stitch rear open arch hem rim (iy = -1) & front arch hem rim (iy = 0)
    for ix in range(len(arch_profile) - 1):
        f_rear_hem = bm.faces.new((outer_grid[-1][ix][0], inner_grid[-1][ix][0], inner_grid[-1][ix + 1][0], outer_grid[-1][ix + 1][0]))
        f_rear_hem.material_index = 1
        for lp in f_rear_hem.loops:
            lp[uv_layer].uv = (0.50, 0.75)

    # Front canvas arch wall closing the front end behind the cab (conforms 100% flush to arch_profile!)
    front_ring_o = [bm.verts.new((ax * 1.00, 0.37, min(2.83, az + 0.01))) for (ax, az) in arch_profile]
    front_ring_i = [bm.verts.new((ax * 0.97, 0.34, min(2.80, az - 0.01))) for (ax, az) in arch_profile]
    f_fr_o = bm.faces.new(front_ring_o)
    f_fr_i = bm.faces.new(list(reversed(front_ring_i)))
    for f_fc in (f_fr_o, f_fr_i):
        f_fc.material_index = 1
        for lp in f_fc.loops:
            lp[uv_layer].uv = (0.50, 0.75)

    # Rolled-up rear canvas flap tied neatly across top of open rear arch (framing Tier-1 view out +Z!)
    roll_pts = [((-0.86, -3.16, 2.62), 0.085), ((-0.45, -3.17, 2.72), 0.092), ((0.0, -3.17, 2.74), 0.095), ((0.45, -3.17, 2.72), 0.092), ((0.86, -3.16, 2.62), 0.085)]
    _add_tube_clean(bm, roll_pts, segs=8, mat_idx=1, uv_rect=UV_CANVAS, cap_ends=True)

    mesh = bpy.data.meshes.new("TruckCargo1977Static")
    bm.to_mesh(mesh)
    bm.free()
    mesh.validate(verbose=False)
    obj = bpy.data.objects.new("TruckCargo1977Static", mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(mat_body)
    obj.data.materials.append(mat_wood_cv)
    obj.data.materials.append(mat_tires)

    out_path, tris, mats = export_scene_glb("truck_cargo_1977_static.glb")
    if preview_dir:
        render_preview(os.path.join(preview_dir, "a4_truck_front34.png"), (4.6, 5.8, 2.5), (0.0, 0.4, 1.3), lens=32.0)
        render_preview(os.path.join(preview_dir, "a4_truck_rear_open.png"), (-2.6, -6.4, 2.1), (0.0, -1.0, 1.6), lens=32.0)
        render_preview(os.path.join(preview_dir, "a4_truck_interior_pov.png"), (0.0, 0.0, 2.02), (0.0, -4.5, 1.75), lens=26.0)
    return out_path, tris, mats


# ==============================================================================
# A5. XAMAT_MICROPROPS_ATLAS.GLB (<= 2,400 TRIS, 1 SHARED 1024px ATLAS MAT)
# ==============================================================================

def _build_microprops_atlas_material():
    """
    1024x1024 3x3 Shared Atlas (1 Draw Call for all 7 1977 storytelling microprops!):
      Row 0 (v: 0.00..0.33):
        (0,0) Olive wood crate lid/front with stenciled "7.62x39"
        (1,0) Olive/dark timber crate sides & overturned guard stool wood
        (2,0) Rusted tin lantern body + soot-smoked amber hurricane glass
      Row 1 (v: 0.33..0.66):
        (0,1) Rolled To Chau olive canvas hammock weave + hemp cord
        (1,1) Rustic bark/timber telephone wire post + dark copper wire
        (2,1) Woven palm-leaf conical hat (non la) straw-tan radial ribs
      Row 2 (v: 0.66..1.00):
        (0,2) Recycled black rubber tire tread + red mud (dep lop sandals)
        (1,2) White ceramic insulator + oxidized iron crate clasps
        (2,2) Damp weathered mud/wood underside & dark stool legs
    """
    sz = 1024
    c = sz // 3  # 341px cell
    alb = np.zeros((sz, sz, 3), dtype=np.float32)
    rgh = np.full((sz, sz), 0.84, dtype=np.float32)
    met = np.zeros((sz, sz), dtype=np.float32)
    hgt = np.zeros((sz, sz), dtype=np.float32)

    n1 = _fbm_2d(sz, sz, (64, 32, 16, 8), (0.45, 0.28, 0.17, 0.10), seed=4501)
    n2 = _fbm_2d(sz, sz, (16, 8, 4), (0.50, 0.30, 0.20), seed=4509)

    def _cell_bounds(gx, gy):
        x0 = gx * c
        x1 = sz if gx == 2 else (gx + 1) * c
        y0 = gy * c
        y1 = sz if gy == 2 else (gy + 1) * c
        return x0, x1, y0, y1

    def _cell_uv(gx, gy):
        x0, x1, y0, y1 = _cell_bounds(gx, gy)
        return np.meshgrid(np.linspace(0, 1, x1 - x0, dtype=np.float32), np.linspace(0, 1, y1 - y0, dtype=np.float32))

    # (0,0): Stenciled Olive Wood 7.62x39 Ammo Crate Front/Lid
    x0, x1, y0, y1 = _cell_bounds(0, 0)
    cu, cv = _cell_uv(0, 0)
    cn1, cn2 = n1[y0:y1, x0:x1], n2[y0:y1, x0:x1]
    grain = np.sin(cv * 36.0 + cn1 * 7.0) * 0.5 + 0.5
    c_ol = _srgb_hex("#455033")
    c_wd = _srgb_hex("#614C34")
    c_st = _srgb_hex("#DED6BE")
    rgb = c_ol[None, None, :] * (0.80 + 0.30 * grain[:, :, None])
    wear = _smoothstep(0.62, 0.72, cn1 * 0.7 + cn2 * 0.4)
    rgb = rgb * (1.0 - wear[:, :, None] * 0.55) + c_wd[None, None, :] * (wear[:, :, None] * 0.55)
    t_crate = _render_text_mask_pil(
        x1 - x0, y1 - y0,
        [
            {"text": "7.62x39", "x": (x1 - x0) * 0.50, "y": (y1 - y0) * 0.38, "size": 58, "font": "consolab", "anchor": "mm", "stroke": 1},
            {"text": "1400 VIÊN", "x": (x1 - x0) * 0.50, "y": (y1 - y0) * 0.68, "size": 34, "font": "consolab", "anchor": "mm"},
        ],
        name="crate_762",
    )
    t_crate *= np.clip(1.0 - wear * 0.65, 0.35, 1.0)
    rgb = rgb * (1.0 - t_crate[:, :, None] * 0.90) + c_st[None, None, :] * (t_crate[:, :, None] * 0.90)
    alb[y0:y1, x0:x1] = rgb
    rgh[y0:y1, x0:x1] = np.clip(0.80 + (cn2 - 0.5) * 0.12, 0.70, 0.92)
    hgt[y0:y1, x0:x1] = grain * 0.45 + cn2 * 0.30

    # (1,0): Olive Crate Wood Planks & Guard Stool Weathered Wood
    x0, x1, y0, y1 = _cell_bounds(1, 0)
    cu, cv = _cell_uv(1, 0)
    cn1, cn2 = n1[y0:y1, x0:x1], n2[y0:y1, x0:x1]
    grain = np.sin(cu * 42.0 + cn1 * 8.0) * 0.5 + 0.5
    alb[y0:y1, x0:x1] = _srgb_hex("#4B5237")[None, None, :] * (0.76 + 0.34 * grain[:, :, None]) * (0.85 + 0.25 * cn2[:, :, None])
    rgh[y0:y1, x0:x1] = np.clip(0.82 + (cn2 - 0.5) * 0.10, 0.74, 0.92)
    hgt[y0:y1, x0:x1] = grain * 0.50 + cn2 * 0.30

    # (2,0): Hurricane Lantern (lower half: rusted tin metal; upper half: smoked soot-amber lantern glass!)
    x0, x1, y0, y1 = _cell_bounds(2, 0)
    cu, cv = _cell_uv(2, 0)
    cn1, cn2 = n1[y0:y1, x0:x1], n2[y0:y1, x0:x1]
    is_glass = cv > 0.48
    tin_rgb = _srgb_hex("#494A45")[None, None, :] * (0.78 + 0.30 * cn1[:, :, None]) + _srgb_hex("#64341F")[None, None, :] * (np.clip(cn2 - 0.45, 0, 0.5)[:, :, None])
    # Smoked glass: warm low amber glow center transitioning to dark soot near top rim!
    soot_top = _smoothstep(0.68, 0.96, cv)
    gl_base = _srgb_hex("#876942")
    gl_soot = _srgb_hex("#1F1B17")
    gl_rgb = gl_base[None, None, :] * (1.0 - soot_top[:, :, None] * 0.82) + gl_soot[None, None, :] * (soot_top[:, :, None] * 0.82)
    gl_rgb *= (0.85 + 0.24 * cn1[:, :, None])
    alb[y0:y1, x0:x1] = np.where(is_glass[:, :, None], gl_rgb, tin_rgb)
    rgh[y0:y1, x0:x1] = np.where(is_glass, np.clip(0.32 + soot_top * 0.44, 0.28, 0.80), np.clip(0.64 + cn2 * 0.20, 0.58, 0.86))
    met[y0:y1, x0:x1] = np.where(is_glass, 0.04, 0.42)
    hgt[y0:y1, x0:x1] = np.where(is_glass, cn2 * 0.12, cn1 * 0.45 + cn2 * 0.35)

    # (0,1): Rolled Olive To Chau Canvas Hammock + Hemp Rope Bands
    x0, x1, y0, y1 = _cell_bounds(0, 1)
    cu, cv = _cell_uv(0, 1)
    cn1, cn2 = n1[y0:y1, x0:x1], n2[y0:y1, x0:x1]
    weave = (np.sin(cu * 90.0 * math.tau) * np.sin(cv * 90.0 * math.tau)) * 0.5 + 0.5
    is_cord = cv > 0.78
    cv_rgb = _srgb_hex("#4E5B3E")[None, None, :] * (0.80 + 0.28 * cn1[:, :, None] + 0.14 * weave[:, :, None])
    cd_rgb = _srgb_hex("#847456")[None, None, :] * (0.80 + 0.28 * weave[:, :, None])
    alb[y0:y1, x0:x1] = np.where(is_cord[:, :, None], cd_rgb, cv_rgb)
    rgh[y0:y1, x0:x1] = np.clip(0.86 + (cn2 - 0.5) * 0.08, 0.80, 0.94)
    hgt[y0:y1, x0:x1] = weave * 0.45 + cn1 * 0.35

    # (1,1): Rustic Weathered Timber Phone Post (left 75%) + Dark Cut Copper Phone Wire (right 25%)
    x0, x1, y0, y1 = _cell_bounds(1, 1)
    cu, cv = _cell_uv(1, 1)
    cn1, cn2 = n1[y0:y1, x0:x1], n2[y0:y1, x0:x1]
    bark = np.sin(cu * 54.0 + cn1 * 11.0) * 0.5 + 0.5
    is_wire = cu > 0.76
    post_rgb = _srgb_hex("#49392A")[None, None, :] * (0.72 + 0.40 * bark[:, :, None])
    wire_rgb = _srgb_hex("#232422")[None, None, :] * (0.85 + 0.25 * cn2[:, :, None])
    alb[y0:y1, x0:x1] = np.where(is_wire[:, :, None], wire_rgb, post_rgb)
    rgh[y0:y1, x0:x1] = np.where(is_wire, 0.62, np.clip(0.86 + (cn2 - 0.5) * 0.10, 0.78, 0.94))
    met[y0:y1, x0:x1] = np.where(is_wire, 0.35, 0.0)
    hgt[y0:y1, x0:x1] = np.where(is_wire, 0.25, bark * 0.60 + cn2 * 0.30)

    # (2,1): Woven Palm-Leaf Conical Hat (Non La) — concentric bamboo ribs + rain/mud weathering
    x0, x1, y0, y1 = _cell_bounds(2, 1)
    cu, cv = _cell_uv(2, 1)
    cn1, cn2 = n1[y0:y1, x0:x1], n2[y0:y1, x0:x1]
    ribs = np.sin(cv * 22.0 * math.tau) * 0.5 + 0.5
    leaf_lines = np.sin(cu * 48.0 * math.tau) * 0.5 + 0.5
    straw = _srgb_hex("#B39B6D")
    straw_wet = _srgb_hex("#7C6643")
    nl_rgb = straw[None, None, :] * (0.80 + 0.22 * ribs[:, :, None])
    nl_rgb = nl_rgb * (1.0 - cn1[:, :, None] * 0.38) + straw_wet[None, None, :] * (cn1[:, :, None] * 0.38)
    rim_mud = (1.0 - _smoothstep(0.05, 0.22, cv)) * np.clip(cn2 * 1.1, 0, 0.55)
    nl_rgb = nl_rgb * (1.0 - rim_mud[:, :, None]) + _srgb_hex("#633B26")[None, None, :] * rim_mud[:, :, None]
    alb[y0:y1, x0:x1] = nl_rgb
    rgh[y0:y1, x0:x1] = np.clip(0.84 + (cn2 - 0.5) * 0.10, 0.76, 0.92)
    hgt[y0:y1, x0:x1] = ribs * 0.55 + leaf_lines * 0.25 + cn2 * 0.20

    # (0,2): Recycled Rubber Tire Sandals (Dep Lop) with tread grooves & laterite red mud
    x0, x1, y0, y1 = _cell_bounds(0, 2)
    cu, cv = _cell_uv(0, 2)
    cn1, cn2 = n1[y0:y1, x0:x1], n2[y0:y1, x0:x1]
    tread = np.sin((cu * 14.0 + cv * 14.0) * math.tau) * 0.5 + 0.5
    rmud = np.clip((cn1 - 0.42) * 1.3, 0.0, 0.58)
    alb[y0:y1, x0:x1] = _srgb_hex("#20201F")[None, None, :] * (1.0 - rmud[:, :, None]) + _srgb_hex("#643A24")[None, None, :] * rmud[:, :, None]
    rgh[y0:y1, x0:x1] = np.clip(0.82 + rmud * 0.10, 0.76, 0.94)
    hgt[y0:y1, x0:x1] = tread * 0.55 + cn2 * 0.30

    # (1,2): White Ceramic Phone Insulator (top) + Oxidized Iron Hardware (bottom)
    x0, x1, y0, y1 = _cell_bounds(1, 2)
    cu, cv = _cell_uv(1, 2)
    cn1, cn2 = n1[y0:y1, x0:x1], n2[y0:y1, x0:x1]
    is_cer = cv > 0.50
    cer_rgb = _srgb_hex("#CFCBC0")[None, None, :] * (0.88 + 0.16 * cn1[:, :, None])
    irn_rgb = _srgb_hex("#353634")[None, None, :] * (0.80 + 0.28 * cn2[:, :, None])
    alb[y0:y1, x0:x1] = np.where(is_cer[:, :, None], cer_rgb, irn_rgb)
    rgh[y0:y1, x0:x1] = np.where(is_cer, 0.48, 0.64)
    met[y0:y1, x0:x1] = np.where(is_cer, 0.0, 0.45)
    hgt[y0:y1, x0:x1] = cn2 * 0.30

    # (2,2): Weathered Dark Timber Stool Grain & Damp Wood
    x0, x1, y0, y1 = _cell_bounds(2, 2)
    cu, cv = _cell_uv(2, 2)
    cn1, cn2 = n1[y0:y1, x0:x1], n2[y0:y1, x0:x1]
    sgrain = np.sin(cu * 46.0 + cn1 * 8.0) * 0.5 + 0.5
    alb[y0:y1, x0:x1] = _srgb_hex("#5A4531")[None, None, :] * (0.76 + 0.36 * sgrain[:, :, None]) * (0.86 + 0.22 * cn2[:, :, None])
    rgh[y0:y1, x0:x1] = np.clip(0.80 + (cn2 - 0.5) * 0.12, 0.72, 0.92)
    hgt[y0:y1, x0:x1] = sgrain * 0.55 + cn2 * 0.30

    return make_pbr_mat(
        "Mat_XaMat_Microprops_Atlas",
        alb_arr=np.clip(alb, 0.0, 1.0),
        rgh_arr=_downsample_2x(rgh),
        nrm_arr=_height_to_normal(_downsample_2x(hgt), strength=2.5),
        met_arr=_downsample_2x(met),
        nrm_str=0.86,
    )


def _cell_uv_rect(gx, gy, pad=0.015):
    u0 = gx / 3.0 + pad
    u1 = (gx + 1) / 3.0 - pad
    v0 = gy / 3.0 + pad
    v1 = (gy + 1) / 3.0 - pad
    return (u0, v0, u1, v1)


def _finalize_subprop(name, bm, mat, loc=(0, 0, 0), rot=(0, 0, 0)):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.validate(verbose=False)
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(mat)
    obj.location = Vector(loc)
    obj.rotation_euler = Euler(rot, "XYZ")
    return obj


def build_xamat_microprops_atlas(preview_dir=None):
    """
    1977 Living Storytelling Cluster — 7 named sub-props sharing 1 single 1024px PBR atlas material:
      1. Prop_AmmoCrate       (stenciled 7.62x39 olive wood crate)
      2. Prop_HurricaneLantern(smoked kerosene hurricane lantern resting atop crate)
      3. Prop_HammockRoll     (rolled olive To Chau canvas hammock)
      4. Prop_GuardStool      (overturned wooden outpost guard stool)
      5. Prop_PhoneWirePost   (cut wooden field telephone wire post with dangling severed wire)
      6. Prop_NonLa           (fallen Vietnamese conical leaf hat)
      7. Prop_TireSandals     (fallen pair of recycled rubber tire sandals - dep lop)
    """
    clean_scene()
    mat = _build_microprops_atlas_material()

    UV_CRATE_TXT = _cell_uv_rect(0, 0)
    UV_CRATE_WD = _cell_uv_rect(1, 0)
    UV_LANTERN_TIN = (2.0 / 3.0 + 0.015, 0.015, 1.0 - 0.015, 0.145)
    UV_LANTERN_GL = (2.0 / 3.0 + 0.015, 0.175, 1.0 - 0.015, 1.0 / 3.0 - 0.015)
    UV_HAMMOCK = (0.015, 1.0 / 3.0 + 0.015, 1.0 / 3.0 - 0.015, 1.0 / 3.0 + 0.24)
    UV_CORD = (0.015, 1.0 / 3.0 + 0.265, 1.0 / 3.0 - 0.015, 2.0 / 3.0 - 0.015)
    UV_POST = (1.0 / 3.0 + 0.015, 1.0 / 3.0 + 0.015, 1.0 / 3.0 + 0.24, 2.0 / 3.0 - 0.015)
    UV_WIRE = (1.0 / 3.0 + 0.265, 1.0 / 3.0 + 0.015, 2.0 / 3.0 - 0.015, 2.0 / 3.0 - 0.015)
    UV_NONLA = _cell_uv_rect(2, 1)
    UV_TIRE = _cell_uv_rect(0, 2)
    UV_IRON = (1.0 / 3.0 + 0.015, 2.0 / 3.0 + 0.015, 2.0 / 3.0 - 0.015, 2.0 / 3.0 + 0.15)
    UV_CERAMIC = (1.0 / 3.0 + 0.015, 2.0 / 3.0 + 0.18, 2.0 / 3.0 - 0.015, 1.0 - 0.015)
    UV_STOOL = _cell_uv_rect(2, 2)

    # 1. Prop_AmmoCrate (0.68 x 0.36 x 0.32m, grounded at local Z=0)
    bm = bmesh.new()
    _add_box_clean(bm, -0.34, 0.34, -0.18, 0.18, 0.00, 0.28, mat_idx=0, uv_rect=UV_CRATE_WD)
    # Overhanging lid with battens
    _add_box_clean(bm, -0.355, 0.355, -0.192, 0.192, 0.28, 0.32, mat_idx=0, uv_rect=UV_CRATE_WD)
    for bx in (-0.31, 0.31):
        _add_box_clean(bm, bx - 0.035, bx + 0.035, -0.195, 0.195, 0.00, 0.325, mat_idx=0, uv_rect=UV_CRATE_WD)
    # Front & Top stenciled "7.62x39" faces mapped explicitly upright!
    uv_l = bm.loops.layers.uv.verify()
    u0, v0, u1, v1 = UV_CRATE_TXT
    vf = [bm.verts.new((-0.26, -0.183, 0.04)), bm.verts.new((0.26, -0.183, 0.04)), bm.verts.new((0.26, -0.183, 0.26)), bm.verts.new((-0.26, -0.183, 0.26))]
    ff = bm.faces.new(vf)
    for lp, uv in zip(ff.loops, ((u0, v0), (u1, v0), (u1, v1), (u0, v1))):
        lp[uv_l].uv = uv
    vt = [bm.verts.new((-0.25, -0.13, 0.322)), bm.verts.new((0.25, -0.13, 0.322)), bm.verts.new((0.25, 0.13, 0.322)), bm.verts.new((-0.25, 0.13, 0.322))]
    ft = bm.faces.new(vt)
    for lp, uv in zip(ft.loops, ((u0, v0), (u1, v0), (u1, v1), (u0, v1))):
        lp[uv_l].uv = uv
    # Twin iron front latches & rope end handles
    for lx in (-0.18, 0.18):
        _add_box_clean(bm, lx - 0.022, lx + 0.022, -0.20, -0.18, 0.22, 0.30, mat_idx=0, uv_rect=UV_IRON)
    for sx in (-0.36, 0.36):
        _add_tube_clean(bm, [((sx, -0.07, 0.18), 0.008), ((sx + (0.03 if sx > 0 else -0.03), 0.0, 0.13), 0.008), ((sx, 0.07, 0.18), 0.008)], segs=5, mat_idx=0, uv_rect=UV_CORD)
    _finalize_subprop("Prop_AmmoCrate", bm, mat, loc=(0.0, 0.0, 0.0), rot=(0.0, 0.0, math.radians(-12.0)))

    # 2. Prop_HurricaneLantern (0.14m dia x 0.28m tall, resting cleanly atop AmmoCrate at Z=0.322m!)
    bm = bmesh.new()
    _add_cyl_clean(bm, (0, 0, 0.00), (0, 0, 0.055), 0.072, 0.064, segs=12, mat_idx=0, uv_rect=UV_LANTERN_TIN)
    _add_cyl_clean(bm, (0, 0, 0.055), (0, 0, 0.082), 0.045, 0.040, segs=12, mat_idx=0, uv_rect=UV_LANTERN_TIN)
    # Bulged smoked-glass hurricane globe (3 stacked rings)
    _add_cyl_clean(bm, (0, 0, 0.082), (0, 0, 0.135), 0.038, 0.054, segs=12, mat_idx=0, uv_rect=UV_LANTERN_GL)
    _add_cyl_clean(bm, (0, 0, 0.135), (0, 0, 0.190), 0.054, 0.034, segs=12, mat_idx=0, uv_rect=UV_LANTERN_GL)
    # Vented top cap + chimney
    _add_cyl_clean(bm, (0, 0, 0.190), (0, 0, 0.225), 0.056, 0.040, segs=12, mat_idx=0, uv_rect=UV_LANTERN_TIN)
    _add_cyl_clean(bm, (0, 0, 0.225), (0, 0, 0.268), 0.028, 0.022, segs=10, mat_idx=0, uv_rect=UV_LANTERN_TIN)
    # Twin side tubular air-draft frames + top bail loop
    for sgn in (-1.0, 1.0):
        _add_tube_clean(
            bm,
            [((sgn * 0.062, 0, 0.04), 0.007), ((sgn * 0.076, 0, 0.12), 0.007), ((sgn * 0.068, 0, 0.21), 0.007), ((sgn * 0.025, 0, 0.25), 0.006)],
            segs=5, mat_idx=0, uv_rect=UV_LANTERN_TIN,
        )
    _add_tube_clean(
        bm,
        [((-0.055, 0, 0.21), 0.004), ((-0.045, 0.03, 0.285), 0.004), ((0.0, 0.04, 0.305), 0.004), ((0.045, 0.03, 0.285), 0.004), ((0.055, 0, 0.21), 0.004)],
        segs=4, mat_idx=0, uv_rect=UV_IRON,
    )
    _finalize_subprop("Prop_HurricaneLantern", bm, mat, loc=(0.14, 0.02, 0.322), rot=(0.0, 0.0, math.radians(24.0)))

    # 3. Prop_HammockRoll (rolled olive canvas hammock 0.54m long x 0.15m dia, grounded at Z=0)
    bm = bmesh.new()
    _add_cyl_clean(bm, (-0.27, 0.0, 0.075), (0.27, 0.0, 0.075), 0.074, 0.078, segs=12, mat_idx=0, uv_rect=UV_HAMMOCK)
    # Twin binding hemp cord loops + loose tail
    for cx in (-0.14, 0.14):
        _add_cyl_clean(bm, (cx - 0.015, 0.0, 0.075), (cx + 0.015, 0.0, 0.075), 0.080, 0.080, segs=12, mat_idx=0, uv_rect=UV_CORD)
    _add_tube_clean(bm, [((0.26, 0.0, 0.075), 0.009), ((0.35, -0.05, 0.025), 0.008), ((0.42, -0.01, 0.012), 0.007)], segs=5, mat_idx=0, uv_rect=UV_CORD)
    _finalize_subprop("Prop_HammockRoll", bm, mat, loc=(-0.48, -0.42, 0.0), rot=(0.0, 0.0, math.radians(16.0)))

    # 4. Prop_GuardStool (rustic wooden 4-legged stool overturned naturally on its side at Z=0!)
    bm = bmesh.new()
    # Build upright first in bm, then tip over 90 deg and snap min_z=0 so it rests genuinely overturned!
    _add_box_clean(bm, -0.17, 0.17, -0.14, 0.14, 0.37, 0.41, mat_idx=0, uv_rect=UV_STOOL, bevel=0.008)
    for lx in (-0.13, 0.13):
        for ly in (-0.10, 0.10):
            _add_box_clean(bm, lx - 0.022, lx + 0.022, ly - 0.022, ly + 0.022, 0.00, 0.37, mat_idx=0, uv_rect=UV_STOOL)
    # Stretcher rungs
    _add_box_clean(bm, -0.13, 0.13, -0.11, -0.09, 0.11, 0.14, mat_idx=0, uv_rect=UV_STOOL)
    _add_box_clean(bm, -0.13, 0.13, 0.09, 0.11, 0.11, 0.14, mat_idx=0, uv_rect=UV_STOOL)
    # Tip onto its side cleanly so bottom rests at local Z=0
    bmesh.ops.transform(bm, matrix=Euler((math.radians(84.0), math.radians(8.0), 0.0), "XYZ").to_matrix().to_4x4(), verts=bm.verts)
    mn_z = min(v.co.z for v in bm.verts)
    bmesh.ops.transform(bm, matrix=Matrix.Translation((0, 0, -mn_z)), verts=bm.verts)
    _finalize_subprop("Prop_GuardStool", bm, mat, loc=(0.64, -0.24, 0.0), rot=(0.0, 0.0, math.radians(-32.0)))

    # 5. Prop_PhoneWirePost (1.85m rustic cut wooden field phone wire post + cross-arm + 2 ceramic insulators + severed dangling wire!)
    bm = bmesh.new()
    _add_cyl_clean(bm, (0.0, 0.0, 0.00), (0.02, -0.01, 1.85), 0.062, 0.048, segs=9, mat_idx=0, uv_rect=UV_POST)
    # Cross-arm + 2 white ceramic insulator spools
    _add_box_clean(bm, -0.30, 0.32, -0.04, 0.04, 1.62, 1.70, mat_idx=0, uv_rect=UV_POST)
    for ix in (-0.22, 0.24):
        _add_cyl_clean(bm, (ix, 0.0, 1.70), (ix, 0.0, 1.79), 0.024, 0.020, segs=8, mat_idx=0, uv_rect=UV_CERAMIC)
    # Severed coiled/dangling field telephone wire drooping gracefully down to the mud!
    _add_tube_clean(
        bm,
        [
            ((-0.22, 0.00, 1.75), 0.006),
            ((-0.25, 0.02, 1.50), 0.006),
            ((-0.24, 0.05, 1.22), 0.006),
            ((-0.20, 0.08, 0.92), 0.006),
            ((-0.21, 0.11, 0.62), 0.006),
            ((-0.18, 0.14, 0.32), 0.006),
            ((-0.11, 0.18, 0.08), 0.006),
            ((-0.02, 0.22, 0.015), 0.006),
            (( 0.10, 0.21, 0.014), 0.006),
            (( 0.17, 0.13, 0.014), 0.006),
        ],
        segs=5, mat_idx=0, uv_rect=UV_WIRE,
    )
    _add_tube_clean(
        bm,
        [
            ((0.24, 0.00, 1.75), 0.006),
            ((0.28, -0.02, 1.56), 0.006),
            ((0.31, -0.03, 1.35), 0.006),
            ((0.30, -0.01, 1.14), 0.006),
        ],
        segs=5, mat_idx=0, uv_rect=UV_WIRE,
    )
    _finalize_subprop("Prop_PhoneWirePost", bm, mat, loc=(-0.78, -0.48, 0.0), rot=(0.0, 0.0, math.radians(15.0)))

    # 6. Prop_NonLa (authentic conical Vietnamese palm-leaf hat, 0.40m dia x 0.17m tall, double-layered hollow rim!)
    bm = bmesh.new()
    uv_l = bm.loops.layers.uv.verify()
    nu0, nv0, nu1, nv1 = UV_NONLA
    segs = 18
    r_out = 0.205
    h_hat = 0.172
    rim_o = [bm.verts.new((r_out * math.cos(i * math.tau / segs), r_out * math.sin(i * math.tau / segs), 0.006)) for i in range(segs)]
    rim_i = [bm.verts.new(((r_out - 0.009) * math.cos(i * math.tau / segs), (r_out - 0.009) * math.sin(i * math.tau / segs), 0.002)) for i in range(segs)]
    mid_o = [bm.verts.new((r_out * 0.52 * math.cos(i * math.tau / segs), r_out * 0.52 * math.sin(i * math.tau / segs), h_hat * 0.50)) for i in range(segs)]
    mid_i = [bm.verts.new((r_out * 0.50 * math.cos(i * math.tau / segs), r_out * 0.50 * math.sin(i * math.tau / segs), h_hat * 0.47)) for i in range(segs)]
    apex_o = bm.verts.new((0.0, 0.0, h_hat))
    apex_i = bm.verts.new((0.0, 0.0, h_hat - 0.012))
    for i in range(segs):
        ni = (i + 1) % segs
        ua = nu0 + (i / float(segs)) * (nu1 - nu0)
        ub = nu0 + ((i + 1) / float(segs)) * (nu1 - nu0)
        vm = (nv0 + nv1) * 0.5
        f1 = bm.faces.new((rim_o[i], rim_o[ni], mid_o[ni], mid_o[i]))
        f2 = bm.faces.new((mid_o[i], mid_o[ni], apex_o))
        f3 = bm.faces.new((rim_i[ni], rim_i[i], mid_i[i], mid_i[ni]))
        f4 = bm.faces.new((mid_i[ni], mid_i[i], apex_i))
        f5 = bm.faces.new((rim_i[i], rim_i[ni], rim_o[ni], rim_o[i]))
        for f in (f1, f2, f3, f4, f5):
            f.smooth = True
        for lp, uv in zip(f1.loops, ((ua, nv0), (ub, nv0), (ub, vm), (ua, vm))):
            lp[uv_l].uv = uv
        for lp, uv in zip(f2.loops, ((ua, vm), (ub, vm), ((ua + ub) * 0.5, nv1))):
            lp[uv_l].uv = uv
        for lp, uv in zip(f3.loops, ((ub, nv0), (ua, nv0), (ua, vm), (ub, vm))):
            lp[uv_l].uv = uv
        for lp, uv in zip(f4.loops, ((ub, vm), (ua, vm), ((ua + ub) * 0.5, nv1))):
            lp[uv_l].uv = uv
        for lp in f5.loops:
            lp[uv_l].uv = (ua, nv0)
    _finalize_subprop("Prop_NonLa", bm, mat, loc=(0.24, 0.54, 0.0), rot=(math.radians(6.0), math.radians(-4.0), math.radians(22.0)))

    # 7. Prop_TireSandals (pair of iconic recycled black rubber tire sandals - dep lop - lying askew!)
    bm = bmesh.new()
    for sx, sy, rz in ((-0.10, 0.02, 18.0), (0.11, -0.04, -26.0)):
        piv = Vector((sx, sy, 0.0))
        _add_box_clean(bm, sx - 0.052, sx + 0.052, sy - 0.132, sy + 0.132, 0.00, 0.018, mat_idx=0, uv_rect=UV_TIRE, rot_euler=(0, 0, math.radians(rz)), pivot=piv, bevel=0.006)
        # Twin crossed rubber arch straps over each sandal
        R = Euler((0, 0, math.radians(rz)), "XYZ").to_matrix()
        for dy_s in (0.042, -0.022):
            pts = []
            for k in range(5):
                t = (k / 4.0) * 2.0 - 1.0
                loc_p = Vector((t * 0.048, dy_s + t * 0.012, 0.014 + (1.0 - t * t) * 0.036))
                pts.append((piv + R @ loc_p, 0.007))
            _add_tube_clean(bm, pts, segs=5, mat_idx=0, uv_rect=UV_TIRE)
    _finalize_subprop("Prop_TireSandals", bm, mat, loc=(0.60, 0.44, 0.0), rot=(0.0, 0.0, 0.0))

    out_path, tris, mats = export_scene_glb("xamat_microprops_atlas.glb")
    if preview_dir:
        render_preview(os.path.join(preview_dir, "a5_microprops_cluster.png"), (1.45, -2.15, 1.35), (-0.05, 0.05, 0.42), lens=36.0)
        render_preview(os.path.join(preview_dir, "a5_microprops_crate_cu.png"), (0.28, -1.05, 0.56), (0.04, 0.02, 0.28), lens=45.0)
    return out_path, tris, mats


# ==============================================================================
# A6. PROP_MEDIC_NOTEBOOK.GLB (<= 600 TRIS, 2 MATS, OPEN ~0.16x0.22m + PENCIL)
# ==============================================================================

def _build_medic_notebook_materials():
    # --- Mat 1: 512x512 Wrinkled Milky-Translucent Nylon Protective Cover over Aged Olive-Blue Cardboard ---
    sz = 512
    n1 = _fbm_2d(sz, sz, (64, 32, 16, 8), (0.45, 0.28, 0.17, 0.10), seed=4601)
    n2 = _fbm_2d(sz, sz, (16, 8, 4), (0.50, 0.30, 0.20), seed=4609)
    uu, vv = np.meshgrid(np.linspace(0, 1, sz, dtype=np.float32), np.linspace(0, 1, sz, dtype=np.float32))

    # Crisp diagonal plastic fold creases + tucked translucent nylon border seam!
    wrinkle_a = np.exp(-(((np.abs((uu * 4.5 + vv * 3.8 + n1 * 0.55) % 1.0 - 0.5)) / 0.08) ** 2))
    wrinkle_b = np.exp(-(((np.abs((uu * 3.2 - vv * 5.2 + n2 * 0.45) % 1.0 - 0.5)) / 0.07) ** 2))
    crinkle = np.clip(wrinkle_a * 0.65 + wrinkle_b * 0.55, 0.0, 1.0)
    cover_base = _srgb_hex("#465348")  # aged Vietnamese olive-slate field cover underneath nylon
    nylon_milk = _srgb_hex("#C8D0CC")  # crisp pale translucent nylon crease highlight
    spine_tape = _srgb_hex("#323730")

    edge_fold = 1.0 - _smoothstep(0.025, 0.095, np.minimum(np.minimum(uu, 1.0 - uu), np.minimum(vv, 1.0 - vv)))
    spine_m = np.exp(-(((uu - 0.50) / 0.032) ** 2))
    alb = cover_base[None, None, :] * (0.88 + 0.18 * n1[:, :, None])
    alb = alb * (1.0 - spine_m[:, :, None] * 0.45) + spine_tape[None, None, :] * (spine_m[:, :, None] * 0.45)
    # Translucent milky nylon highlights concentrated along crisp diagonal plastic creases & folded edges!
    nylon_hi = np.clip(crinkle * 0.48 + edge_fold * 0.36 + (n2 - 0.5) * 0.08, 0.0, 0.68)
    alb = alb * (1.0 - nylon_hi[:, :, None]) + nylon_milk[None, None, :] * nylon_hi[:, :, None]

    # Calibrated scuffed nylon roughness (0.44..0.64: visibly catches dawn rim sheen without looking like chrome!)
    rgh = np.clip(0.50 + (1.0 - crinkle) * 0.12 + (n2 - 0.5) * 0.06, 0.44, 0.66)
    hgt = crinkle * 0.80 + edge_fold * 0.35 + n2 * 0.10

    mat_nylon = make_pbr_mat(
        "Mat_Notebook_NylonCover",
        alb_arr=np.clip(alb, 0.0, 1.0),
        rgh_arr=_downsample_2x(rgh),
        nrm_arr=_height_to_normal(_downsample_2x(hgt), strength=2.8),
        metallic_val=0.0,
        nrm_str=0.90,
    )

    # --- Mat 2: 512x512 Open Worn Lined Pages (top 80%) + Stub Wooden Pencil Strip (bottom 20%) ---
    pn1 = _fbm_2d(sz, sz, (64, 32, 16, 8), (0.45, 0.28, 0.17, 0.10), seed=4621)
    pn2 = _fbm_2d(sz, sz, (16, 8, 4), (0.50, 0.30, 0.20), seed=4629)
    p_alb = np.zeros((sz, sz, 3), dtype=np.float32)
    p_rgh = np.full((sz, sz), 0.85, dtype=np.float32)
    p_hgt = np.zeros((sz, sz), dtype=np.float32)

    split_y = int(sz * 0.20)
    # Top 80% (v: 0.20..1.00): Warm yellowed 1970s lined notebook spread (left & right pages!)
    ph = sz - split_y
    pu, pv = np.meshgrid(np.linspace(0, 1, sz, dtype=np.float32), np.linspace(0, 1, ph, dtype=np.float32))
    paper = _srgb_hex("#DBD0B4")
    paper_stain = _srgb_hex("#B39E7C")
    line_blue = _srgb_hex("#6E8899")
    margin_red = _srgb_hex("#A35752")
    ink_pencil = _srgb_hex("#353942")

    pg = paper[None, None, :] * (0.90 + 0.14 * pn1[split_y:, :, None])
    # Water/rain blotches & thumb smudges near outer corners
    stain = np.clip((pn1[split_y:, :] - 0.48) * 0.85, 0.0, 0.45) + (1.0 - _smoothstep(0.02, 0.14, np.minimum(pu, 1.0 - pu))) * 0.25
    pg = pg * (1.0 - np.clip(stain, 0, 0.55)[:, :, None]) + paper_stain[None, None, :] * np.clip(stain, 0, 0.55)[:, :, None]

    # Ruled horizontal lines + vertical margin lines + center gutter shadow
    h_lines = np.exp(-(((np.abs((pv * 14.0) % 1.0 - 0.5) - 0.48) / 0.04) ** 2)) * (pv < 0.90) * (pv > 0.06)
    m_line = (np.exp(-(((pu - 0.08) / 0.004) ** 2)) + np.exp(-(((pu - 0.58) / 0.004) ** 2))) * (pv < 0.94)
    gutter = np.exp(-(((pu - 0.50) / 0.024) ** 2))
    pg = pg * (1.0 - h_lines[:, :, None] * 0.34) + line_blue[None, None, :] * (h_lines[:, :, None] * 0.34)
    pg = pg * (1.0 - m_line[:, :, None] * 0.42) + margin_red[None, None, :] * (m_line[:, :, None] * 0.42)
    pg *= (1.0 - gutter[:, :, None] * 0.45)

    # Neat handwritten Vietnamese medic log entries on left page + fresh opening line on right page!
    hand_txt = _render_text_mask_pil(
        sz, ph,
        [
            {"text": "25/9/1977 - Xa Mát", "x": sz * 0.10, "y": ph * 0.15, "size": 19, "font": "timesi", "anchor": "la"},
            {"text": "Đồn BP - Tổn thương:", "x": sz * 0.10, "y": ph * 0.26, "size": 17, "font": "timesi", "anchor": "la"},
            {"text": "1. Chiến sĩ gác cổng", "x": sz * 0.10, "y": ph * 0.38, "size": 16, "font": "timesi", "anchor": "la"},
            {"text": "   băng ép cánh tay", "x": sz * 0.10, "y": ph * 0.49, "size": 16, "font": "timesi", "anchor": "la"},
            {"text": "2. Mất máu nhẹ, ổn", "x": sz * 0.10, "y": ph * 0.61, "size": 16, "font": "timesi", "anchor": "la"},
            {"text": "Ghi chép Tiểu đội 3", "x": sz * 0.60, "y": ph * 0.15, "size": 18, "font": "timesi", "anchor": "la"},
            {"text": "Rạng sáng 04:50...", "x": sz * 0.60, "y": ph * 0.27, "size": 16, "font": "timesi", "anchor": "la"},
        ],
        name="medic_notes",
    )
    pg = pg * (1.0 - hand_txt[:, :, None] * 0.72) + ink_pencil[None, None, :] * (hand_txt[:, :, None] * 0.72)
    p_alb[split_y:, :] = pg
    p_rgh[split_y:, :] = np.clip(0.86 + (pn2[split_y:, :] - 0.5) * 0.08, 0.80, 0.94)
    p_hgt[split_y:, :] = pn1[split_y:, :] * 0.30 + pn2[split_y:, :] * 0.25 - gutter * 0.50

    # Bottom 20% (v: 0.00..0.20): Wooden stub pencil atlas (yellow-ochre shaft | shaved wood cone | graphite tip)
    pu_b = uu[:split_y, :]
    p_yel = _srgb_hex("#B98A36")
    p_wood = _srgb_hex("#C4A176")
    p_lead = _srgb_hex("#232426")
    p_er = _srgb_hex("#A36966")
    p_bot = np.where(
        (pu_b < 0.55)[:, :, None],
        p_yel[None, None, :] * (0.86 + 0.22 * pn2[:split_y, :, None]),
        np.where(
            (pu_b < 0.78)[:, :, None],
            p_wood[None, None, :] * (0.86 + 0.22 * pn1[:split_y, :, None]),
            np.where(
                (pu_b < 0.90)[:, :, None],
                p_lead[None, None, :],
                p_er[None, None, :],
            ),
        ),
    )
    p_alb[:split_y, :] = p_bot
    p_rgh[:split_y, :] = np.where((pu_b >= 0.78) & (pu_b < 0.90), 0.52, 0.78)
    p_hgt[:split_y, :] = pn2[:split_y, :] * 0.35

    mat_pages = make_pbr_mat(
        "Mat_Notebook_PagesPencil",
        alb_arr=np.clip(p_alb, 0.0, 1.0),
        rgh_arr=_downsample_2x(p_rgh),
        nrm_arr=_height_to_normal(_downsample_2x(p_hgt), strength=2.0),
        metallic_val=0.0,
        nrm_str=0.80,
    )
    return mat_nylon, mat_pages


def build_prop_medic_notebook(preview_dir=None):
    """
    DUNG-33's signature story prop:
      - Open worn lined notebook (~0.22m open width x 0.16m height) wrapped in wrinkled nylon cover
      - Short wooden stub pencil (~0.105m long) as separate named child node resting diagonally on right page!
    """
    clean_scene()
    mat_nylon, mat_pages = _build_medic_notebook_materials()

    # 1. Open Notebook Body (Cover + Wrinkled Nylon Sleeve + Curved Open Lined Pages)
    bm = bmesh.new()
    uv_l = bm.loops.layers.uv.verify()

    # Open dimensions: X = -0.112 .. +0.112 (0.224m), Y = -0.082 .. +0.082 (0.164m)
    half_w = 0.112
    half_h = 0.082

    # Outer Cover + Wrinkled Nylon Sleeve (gentle open V-book angle ~8 deg, grounded cleanly at Z=0)
    xs_cov = [-half_w, -0.012, 0.012, half_w]
    zs_bot = [0.014, 0.000, 0.000, 0.014]
    zs_top = [0.019, 0.004, 0.004, 0.019]
    cov_b, cov_t = [], []
    for y_val in (-half_h, half_h):
        rb = [bm.verts.new((x, y_val, z)) for x, z in zip(xs_cov, zs_bot)]
        rt = [bm.verts.new((x, y_val, z)) for x, z in zip(xs_cov, zs_top)]
        cov_b.append(rb)
        cov_t.append(rt)

    for ix in range(3):
        u_a = (xs_cov[ix] + half_w) / (2.0 * half_w)
        u_b = (xs_cov[ix + 1] + half_w) / (2.0 * half_w)
        # Bottom nylon outer cover
        fb = bm.faces.new((cov_b[0][ix + 1], cov_b[0][ix], cov_b[1][ix], cov_b[1][ix + 1]))
        fb.material_index = 0
        for lp, uv in zip(fb.loops, ((u_b, 0.02), (u_a, 0.02), (u_a, 0.98), (u_b, 0.98))):
            lp[uv_l].uv = uv
        # Inside cover rim (shows tucked translucent nylon sleeve along outer margin!)
        ft = bm.faces.new((cov_t[0][ix], cov_t[0][ix + 1], cov_t[1][ix + 1], cov_t[1][ix]))
        ft.material_index = 0
        for lp, uv in zip(ft.loops, ((u_a, 0.02), (u_b, 0.02), (u_b, 0.98), (u_a, 0.98))):
            lp[uv_l].uv = uv
        # Front/back spine edges
        for side_idx, rev in ((0, False), (1, True)):
            vs = (cov_b[side_idx][ix], cov_b[side_idx][ix + 1], cov_t[side_idx][ix + 1], cov_t[side_idx][ix])
            fe = bm.faces.new(list(reversed(vs)) if rev else vs)
            fe.material_index = 0
            for lp in fe.loops:
                lp[uv_l].uv = (u_a, 0.04)
    # Left & right outer cover edge caps
    for idx_e, rev in ((0, True), (3, False)):
        vs = (cov_b[0][idx_e], cov_b[1][idx_e], cov_t[1][idx_e], cov_t[0][idx_e])
        fe = bm.faces.new(list(reversed(vs)) if rev else vs)
        fe.material_index = 0
        for lp in fe.loops:
            lp[uv_l].uv = (0.04, 0.50)

    # Tucked wrinkled nylon corner sleeves gripping outer left & right margins of cover
    for sgn in (-1.0, 1.0):
        tx0, tx1 = (half_w - 0.020, half_w + 0.002) if sgn > 0 else (-half_w - 0.002, -half_w + 0.020)
        _add_box_clean(
            bm, tx0, tx1, -half_h + 0.002, half_h - 0.002, 0.017, 0.022,
            mat_idx=0, uv_rect=(0.04, 0.04, 0.22, 0.96),
            rot_euler=(0.0, math.radians(-sgn * 7.0), 0.0),
            pivot=(sgn * half_w, 0.0, 0.019),
        )

    # Open Curved Paper Page Block (subdivided across X so pages arch gently into stitched spine gutter!)
    pw = half_w - 0.008
    ph = half_h - 0.006
    nx_p = 10
    p_bot_rows, p_top_rows = [], []
    for iy, yv in enumerate((-ph, 0.0, ph)):
        rb, rt = [], []
        for ix in range(nx_p + 1):
            tx = ix / float(nx_p)  # 0..1 left to right
            x = -pw + tx * (2.0 * pw)
            ax = abs(x) / pw
            # Cover base z follows linear V; page top arches gently up from center gutter then curves softly down!
            z_base = 0.005 + ax * 0.014
            arch = math.sin(ax * math.pi) * 0.008 + 0.005 * ax
            z_top = z_base + 0.004 + arch
            rb.append((bm.verts.new((x, yv, z_base)), tx, iy * 0.5))
            rt.append((bm.verts.new((x, yv, z_top)), tx, iy * 0.5))
        p_bot_rows.append(rb)
        p_top_rows.append(rt)

    for iy in range(2):
        for ix in range(nx_p):
            v00, u00, w00 = p_top_rows[iy][ix]
            v10, u10, w10 = p_top_rows[iy][ix + 1]
            v11, u11, w11 = p_top_rows[iy + 1][ix + 1]
            v01, u01, w01 = p_top_rows[iy + 1][ix]
            f = bm.faces.new((v00, v10, v11, v01))
            f.material_index = 1
            f.smooth = True
            for lp, (fu, fv) in zip(f.loops, ((u00, w00), (u10, w10), (u11, w11), (u01, w01))):
                lp[uv_l].uv = (0.01 + fu * 0.98, 0.21 + fv * 0.78)
    # Page stack perimeter edges (bottom, top, left, right)
    for ix in range(nx_p):
        for r_idx, rev in ((0, False), (2, True)):
            vs = (p_bot_rows[r_idx][ix][0], p_bot_rows[r_idx][ix + 1][0], p_top_rows[r_idx][ix + 1][0], p_top_rows[r_idx][ix][0])
            fe = bm.faces.new(list(reversed(vs)) if rev else vs)
            fe.material_index = 1
            for lp in fe.loops:
                lp[uv_l].uv = (0.50, 0.24)
    for iy in range(2):
        for c_idx, rev in ((0, True), (nx_p, False)):
            vs = (p_bot_rows[iy][c_idx][0], p_bot_rows[iy + 1][c_idx][0], p_top_rows[iy + 1][c_idx][0], p_top_rows[iy][c_idx][0])
            fe = bm.faces.new(list(reversed(vs)) if rev else vs)
            fe.material_index = 1
            for lp in fe.loops:
                lp[uv_l].uv = (0.50, 0.24)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me_nb = bpy.data.meshes.new("PropMedicNotebook")
    bm.to_mesh(me_nb)
    bm.free()
    me_nb.validate(verbose=False)
    obj_nb = bpy.data.objects.new("PropMedicNotebook", me_nb)
    bpy.context.scene.collection.objects.link(obj_nb)
    obj_nb.data.materials.append(mat_nylon)
    obj_nb.data.materials.append(mat_pages)

    # 2. Short Wooden Stub Pencil (0.108m long, hexagonal yellow-ochre shaft + shaved cone + graphite tip!)
    bm_p = bmesh.new()
    # Build centered along local X so it's easy to pose/animate independently if needed
    _add_cyl_clean(bm_p, (-0.054, 0, 0), (-0.044, 0, 0), 0.0042, 0.0042, segs=6, mat_idx=0, uv_rect=(0.91, 0.02, 0.98, 0.18), smooth=False)
    _add_cyl_clean(bm_p, (-0.044, 0, 0), (0.032, 0, 0), 0.0044, 0.0044, segs=6, mat_idx=0, uv_rect=(0.02, 0.02, 0.53, 0.18), smooth=False)
    _add_cyl_clean(bm_p, (0.032, 0, 0), (0.049, 0, 0), 0.0043, 0.0014, segs=6, mat_idx=0, uv_rect=(0.57, 0.02, 0.76, 0.18), smooth=True)
    _add_cyl_clean(bm_p, (0.049, 0, 0), (0.056, 0, 0), 0.0014, 0.0003, segs=6, mat_idx=0, uv_rect=(0.79, 0.02, 0.89, 0.18), smooth=True)
    bmesh.ops.recalc_face_normals(bm_p, faces=bm_p.faces)
    me_p = bpy.data.meshes.new("Prop_StubPencil")
    bm_p.to_mesh(me_p)
    bm_p.free()
    me_p.validate(verbose=False)
    obj_p = bpy.data.objects.new("Prop_StubPencil", me_p)
    bpy.context.scene.collection.objects.link(obj_p)
    obj_p.data.materials.append(mat_pages)
    obj_p.location = Vector((0.054, -0.014, 0.0335))
    obj_p.rotation_euler = Euler((0.0, math.radians(7.0), math.radians(-152.0)), "XYZ")

    out_path, tris, mats = export_scene_glb("prop_medic_notebook.glb")
    if preview_dir:
        render_preview(os.path.join(preview_dir, "a6_medic_notebook.png"), (0.06, -0.26, 0.24), (0.0, 0.0, 0.015), lens=45.0)
        render_preview(os.path.join(preview_dir, "a6_medic_notebook_back.png"), (-0.16, -0.24, -0.18), (0.0, 0.0, 0.01), lens=45.0)
    return out_path, tris, mats


# ==============================================================================
# MASTER ENTRY POINT
# ==============================================================================

def build_all_v40_ch01_assets(preview_dir=None):
    results = {}
    results["flagpole_xamat_1977.glb"] = build_flagpole_xamat_1977(preview_dir)
    results["border_gate_1977.glb"] = build_border_gate_1977(preview_dir)
    results["border_milestone_1977.glb"] = build_border_milestone_1977(preview_dir)
    results["truck_cargo_1977_static.glb"] = build_truck_cargo_1977_static(preview_dir)
    results["xamat_microprops_atlas.glb"] = build_xamat_microprops_atlas(preview_dir)
    results["prop_medic_notebook.glb"] = build_prop_medic_notebook(preview_dir)
    print("[V40_CH01_ASSETS_COMPLETE]")
    for k, (p, tr, mt) in results.items():
        print(f"  - {k}: tris={tr}, mats={mt}, bytes={os.path.getsize(p)}")
    return results


if __name__ == "__main__":
    prev = os.environ.get("CTTN77_CH01_PREVIEW_DIR", "")
    build_all_v40_ch01_assets(preview_dir=prev if prev else None)
