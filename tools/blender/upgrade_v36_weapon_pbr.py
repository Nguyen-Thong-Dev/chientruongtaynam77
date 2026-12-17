"""
Surgical PBR weapon relook + RPD Bipod pivot fix for v3.6.0.
Transforms glossy/toy-blue/gold weapon GLBs into realistic, sharp, combat-worn 1977-79 military steel & oiled walnut wood.
Operates directly on embedded GLB JSON/binary buffer so 100% of Sketchfab geometry, normals, UVs, and ADS/muzzle pivots remain untouched!
Also saves ORM (metallicRoughness) and normal textures as lossless PNG (never JPEG 4:2:0) and sRGB albedo as crisp subsampling=0 JPEG.
"""
import io
import json
import os
import struct
import numpy as np
from PIL import Image, ImageFilter

WEAP_DIR = r"C:\ChienTruongTayNam77_FPS\assets\models\weapons"


def load_glb(path):
    data = open(path, "rb").read()
    magic, ver, _ = struct.unpack_from("<III", data, 0)
    assert magic == 0x46546C67, f"Not a GLB: {path}"
    jlen = struct.unpack_from("<I", data, 12)[0]
    j = json.loads(data[20:20 + jlen].decode("utf-8"))
    boff = 20 + jlen
    blen = struct.unpack_from("<I", data, boff)[0]
    b = bytearray(data[boff + 8:boff + 8 + blen])
    return j, b


def save_glb(path, j, bv_chunks):
    new_bin = bytearray()
    for i, bv in enumerate(j["bufferViews"]):
        while len(new_bin) % 4 != 0:
            new_bin.append(0)
        chunk = bv_chunks[i]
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
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, total))
        f.write(struct.pack("<II", len(new_j), 0x4E4F534A))
        f.write(new_j)
        f.write(struct.pack("<II", len(new_bin), 0x004E4942))
        f.write(new_bin)


def split_bvs(j, b):
    chunks = []
    for bv in j["bufferViews"]:
        off = bv.get("byteOffset", 0)
        ln = bv["byteLength"]
        chunks.append(bytes(b[off:off + ln]))
    return chunks


def get_img_arr(j, chunks, name):
    for i, im in enumerate(j.get("images", [])):
        if im.get("name") == name:
            bv_i = im["bufferView"]
            pil = Image.open(io.BytesIO(chunks[bv_i])).convert("RGB")
            return i, bv_i, np.asarray(pil, dtype=np.float32)
    raise KeyError(f"Image not found: {name}")


def set_img_arr(j, chunks, name, arr, is_albedo=True, sharpen=False):
    for im in j.get("images", []):
        if im.get("name") == name:
            bv_i = im["bufferView"]
            pil = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGB")
            if sharpen:
                pil = pil.filter(ImageFilter.UnsharpMask(radius=1.0, percent=135, threshold=2))
            buf = io.BytesIO()
            if is_albedo:
                pil.save(buf, format="JPEG", quality=89, subsampling=0, progressive=False, optimize=True)
                im["mimeType"] = "image/jpeg"
            else:
                pil.save(buf, format="PNG", optimize=True)
                im["mimeType"] = "image/png"
            chunks[bv_i] = buf.getvalue()
            return
    raise KeyError(f"Image not found: {name}")


def find_mat(j, name):
    for m in j.get("materials", []):
        if m.get("name") == name:
            return m
    raise KeyError(f"Material not found: {name}")


def remap_range(x, lo, hi, p_lo=5.0, p_hi=95.0):
    a = float(np.percentile(x, p_lo))
    b = float(np.percentile(x, p_hi))
    if b - a < 1e-3:
        return np.full_like(x, (lo + hi) * 0.5)
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return lo + t * (hi - lo)


def renormalize_normals(j, chunks):
    for im in j.get("images", []):
        nm = (im.get("name") or "").lower()
        if "normal" in nm:
            bv_i = im["bufferView"]
            pil = Image.open(io.BytesIO(chunks[bv_i])).convert("RGB")
            arr = np.asarray(pil, dtype=np.float32) / 127.5 - 1.0
            length = np.sqrt(np.maximum(1e-6, (arr ** 2).sum(axis=2, keepdims=True)))
            arr = np.clip((arr / length * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
            buf = io.BytesIO()
            Image.fromarray(arr, mode="RGB").save(buf, format="PNG", optimize=True)
            im["mimeType"] = "image/png"
            chunks[bv_i] = buf.getvalue()


def make_steel_detail_albedo(src_rgb, dark=(30, 32, 34), edge=(84, 82, 78)):
    """Desaturate source into crisp neutral/warm parkerized charcoal steel with realistic worn edge highlights."""
    lum = 0.299 * src_rgb[:, :, 0] + 0.587 * src_rgb[:, :, 1] + 0.114 * src_rgb[:, :, 2]
    t = np.clip((remap_range(lum, 0.0, 1.0, 8, 96)) ** 1.15, 0.0, 1.0)
    out = np.zeros_like(src_rgb)
    for c in range(3):
        out[:, :, c] = dark[c] + t * (edge[c] - dark[c])
    return out


def upgrade_akm():
    p = os.path.join(WEAP_DIR, "akm_rifle.glb")
    j, b = load_glb(p)
    chunks = split_bvs(j, b)
    _, _, bc = get_img_arr(j, chunks, "AK_47_MAT_baseColor")
    _, _, mr = get_img_arr(j, chunks, "AK_47_MAT_metallicRoughness")

    metal_mask = np.clip((mr[:, :, 2] - 90.0) / 110.0, 0.0, 1.0)  # B=metallic
    wood_mask = 1.0 - metal_mask

    # Crisp dark parkerized Soviet AKM steel (neutral charcoal, NO blue sky mirror!)
    steel = make_steel_detail_albedo(bc, dark=(28, 30, 32), edge=(78, 76, 72))
    # Preserve genuine subtle AKM receiver contrast while removing cool blue tint
    bc_m = bc * 0.35 + steel * 0.65

    # Rich oiled Soviet laminate birch/walnut wood (warm amber-brown, crisp grain)
    w_lum = 0.299 * bc[:, :, 0] + 0.587 * bc[:, :, 1] + 0.114 * bc[:, :, 2]
    wt = remap_range(w_lum, 0.0, 1.0, 6, 94)
    wood = np.zeros_like(bc)
    wood[:, :, 0] = 68 + wt * 68   # 68..136
    wood[:, :, 1] = 36 + wt * 40   # 36..76
    wood[:, :, 2] = 18 + wt * 22   # 18..40
    # Keep dark bakelite grip/low-lum wood deep
    bc_w = bc * 0.30 + wood * 0.70

    new_bc = bc_m * metal_mask[:, :, None] + bc_w * wood_mask[:, :, None]

    # ORM: G=roughness, B=metallic. Keep metal matte-satin parkerized (0.48..0.68), metallic capped 0.64!
    new_mr = mr.copy()
    new_mr[:, :, 0] = 255.0
    g_metal = remap_range(mr[:, :, 1], 144.0, 186.0, 8, 92)
    g_wood = remap_range(mr[:, :, 1], 154.0, 200.0, 8, 92)
    new_mr[:, :, 1] = g_metal * metal_mask + g_wood * wood_mask
    new_mr[:, :, 2] = (108.0 + remap_range(mr[:, :, 2], 0.0, 22.0, 50, 98)) * metal_mask

    set_img_arr(j, chunks, "AK_47_MAT_baseColor", new_bc, is_albedo=True, sharpen=True)
    set_img_arr(j, chunks, "AK_47_MAT_metallicRoughness", new_mr, is_albedo=False)
    renormalize_normals(j, chunks)
    m = find_mat(j, "AK_47_MAT")
    m["pbrMetallicRoughness"]["metallicFactor"] = 1.0
    m["pbrMetallicRoughness"]["roughnessFactor"] = 1.0
    m["pbrMetallicRoughness"]["baseColorFactor"] = [1.0, 1.0, 1.0, 1.0]
    save_glb(p, j, chunks)
    print(f"[PBR_OK] akm_rifle.glb -> {os.path.getsize(p)/1024:.1f} KB")


def upgrade_rpd():
    p = os.path.join(WEAP_DIR, "rpd_lmg.glb")
    j, b = load_glb(p)
    chunks = split_bvs(j, b)

    # 1. Smooth realistic matte parkerized Soviet charcoal steel (no blotchy high-contrast camo patches, no blue/gold!)
    _, _, gm = get_img_arr(j, chunks, "gunmetal_worn_albedo")
    new_gm = make_steel_detail_albedo(gm, dark=(32, 33, 35), edge=(54, 55, 57))
    set_img_arr(j, chunks, "gunmetal_worn_albedo", new_gm, is_albedo=True, sharpen=True)

    _, _, gm_r = get_img_arr(j, chunks, "gunmetal_worn_rough")
    new_gmr = np.zeros_like(gm_r)
    new_gmr[:, :, 0] = 255.0
    new_gmr[:, :, 1] = remap_range(gm_r[:, :, 1], 148.0, 186.0, 6, 94)  # 0.58..0.73
    new_gmr[:, :, 2] = 255.0
    set_img_arr(j, chunks, "gunmetal_worn_rough", new_gmr, is_albedo=False)

    # 2. Warm oiled Soviet birch wood for RPD stock & handguard
    _, _, wd = get_img_arr(j, chunks, "ak_wood_albedo")
    wl = 0.299 * wd[:, :, 0] + 0.587 * wd[:, :, 1] + 0.114 * wd[:, :, 2]
    wt = remap_range(wl, 0.0, 1.0, 5, 95)
    new_wd = np.zeros_like(wd)
    new_wd[:, :, 0] = 64 + wt * 62
    new_wd[:, :, 1] = 34 + wt * 36
    new_wd[:, :, 2] = 17 + wt * 19
    set_img_arr(j, chunks, "ak_wood_albedo", new_wd, is_albedo=True, sharpen=True)

    _, _, wd_r = get_img_arr(j, chunks, "ak_wood_rough")
    new_wdr = np.zeros_like(wd_r)
    new_wdr[:, :, 0] = 255.0
    new_wdr[:, :, 1] = remap_range(wd_r[:, :, 1], 156.0, 200.0, 5, 95)
    new_wdr[:, :, 2] = 0.0
    set_img_arr(j, chunks, "ak_wood_rough", new_wdr, is_albedo=False)

    # 3. Authentic matte Soviet 4BO olive-drab stamped steel 100-rd drum magazine
    _, _, ol = get_img_arr(j, chunks, "armor_olive_albedo")
    oll = 0.299 * ol[:, :, 0] + 0.587 * ol[:, :, 1] + 0.114 * ol[:, :, 2]
    ot = remap_range(oll, 0.0, 1.0, 5, 95)
    new_ol = np.zeros_like(ol)
    new_ol[:, :, 0] = 38 + ot * 28
    new_ol[:, :, 1] = 48 + ot * 32
    new_ol[:, :, 2] = 28 + ot * 20
    set_img_arr(j, chunks, "armor_olive_albedo", new_ol, is_albedo=True, sharpen=True)

    _, _, ol_r = get_img_arr(j, chunks, "armor_olive_rough")
    new_olr = np.zeros_like(ol_r)
    new_olr[:, :, 0] = 255.0
    new_olr[:, :, 1] = remap_range(ol_r[:, :, 1], 144.0, 186.0, 5, 95)
    new_olr[:, :, 2] = 255.0
    set_img_arr(j, chunks, "armor_olive_rough", new_olr, is_albedo=False)

    renormalize_normals(j, chunks)

    find_mat(j, "RPD_Gunmetal")["pbrMetallicRoughness"].update({"metallicFactor": 0.44, "roughnessFactor": 1.0, "baseColorFactor": [1, 1, 1, 1]})
    find_mat(j, "RPD_BoltSteel")["pbrMetallicRoughness"].update({"metallicFactor": 0.54, "roughnessFactor": 0.92, "baseColorFactor": [0.76, 0.76, 0.74, 1]})
    find_mat(j, "RPD_Wood")["pbrMetallicRoughness"].update({"metallicFactor": 0.0, "roughnessFactor": 1.0, "baseColorFactor": [1, 1, 1, 1]})
    find_mat(j, "RPD_DrumOlive")["pbrMetallicRoughness"].update({"metallicFactor": 0.24, "roughnessFactor": 1.0, "baseColorFactor": [1, 1, 1, 1]})

    # 4. Fix RPD Bipod pivot! Currently mesh[0] sits at z≈+0.50 with rotation ~84° X so legs dangle at y=-0.52m!
    # Re-center mesh[0] vertices into a neat folded bipod hinged at local (0,0,0), extending backward along +Z [0..+0.28], y=-0.015!
    bipod_node = next(n for n in j["nodes"] if n.get("name") == "Bipod")
    b_mesh = j["meshes"][bipod_node["mesh"]]
    acc_i = b_mesh["primitives"][0]["attributes"]["POSITION"]
    acc = j["accessors"][acc_i]
    bv_i = acc["bufferView"]
    bv = j["bufferViews"][bv_i]
    buf = bytearray(chunks[bv_i])
    off = acc.get("byteOffset", 0)
    stride = bv.get("byteStride", 12)
    cnt = acc["count"]
    pts = np.zeros((cnt, 3), dtype=np.float32)
    for k in range(cnt):
        pts[k] = struct.unpack_from("<fff", buf, off + k * stride)
    # Original local extents: x=[-0.006, 0.053] (thickness), y=[-0.14, 0.142] (length ~0.282), z=[0.493, 0.507] (width)
    # Map old Y (length) -> new +Z [0.0..0.282], old X (thickness/spread) centered -> new X, old Z centered -> new Y
    cx = (pts[:, 0].min() + pts[:, 0].max()) * 0.5
    ymin = pts[:, 1].min()
    cz = (pts[:, 2].min() + pts[:, 2].max()) * 0.5
    new_pts = np.zeros_like(pts)
    new_pts[:, 0] = (pts[:, 0] - cx) * 0.85
    new_pts[:, 1] = (pts[:, 2] - cz)
    new_pts[:, 2] = pts[:, 1] - ymin  # 0 at hinge lug on gas block, +0.282 folded backward under barrel!
    for k in range(cnt):
        struct.pack_into("<fff", buf, off + k * stride, float(new_pts[k, 0]), float(new_pts[k, 1]), float(new_pts[k, 2]))
    chunks[bv_i] = bytes(buf)
    acc["min"] = [float(v) for v in new_pts.min(0)]
    acc["max"] = [float(v) for v in new_pts.max(0)]
    # Anchor squarely inside the RPD gas-block bipod lug (was [0, -0.022, -0.56])
    bipod_node["translation"] = [0.0, -0.002, -0.495]
    bipod_node["rotation"] = [0.0, 0.0, 0.0, 1.0]

    save_glb(p, j, chunks)
    print(f"[PBR_OK] rpd_lmg.glb (Bipod re-anchored!) -> {os.path.getsize(p)/1024:.1f} KB")


def upgrade_b41():
    p = os.path.join(WEAP_DIR, "b41_rpg7.glb")
    j, b = load_glb(p)
    chunks = split_bvs(j, b)

    # bast (was bright chrome [210,210,210]) -> matte dark olive-grey ordnance barrel clamps
    _, _, bast = get_img_arr(j, chunks, "bast_baseColor")
    set_img_arr(j, chunks, "bast_baseColor", make_steel_detail_albedo(bast, dark=(42, 46, 40), edge=(72, 76, 68)), is_albedo=True, sharpen=True)
    _, _, bast_mr = get_img_arr(j, chunks, "bast_metallicRoughness")
    nmr = np.zeros_like(bast_mr); nmr[:, :, 0] = 255; nmr[:, :, 1] = remap_range(bast_mr[:, :, 1], 136, 178); nmr[:, :, 2] = 160
    set_img_arr(j, chunks, "bast_metallicRoughness", nmr, is_albedo=False)

    # black_metal (launcher steel tube, was mirror G=87 B=252) -> matte charcoal parkerized steel
    _, _, bm_mr = get_img_arr(j, chunks, "black_metal_metallicRoughness")
    nmr = np.zeros_like(bm_mr); nmr[:, :, 0] = 255; nmr[:, :, 1] = remap_range(bm_mr[:, :, 1], 132, 182); nmr[:, :, 2] = 152
    set_img_arr(j, chunks, "black_metal_metallicRoughness", nmr, is_albedo=False)
    find_mat(j, "black_metal")["pbrMetallicRoughness"].update({
        "baseColorFactor": [0.055, 0.058, 0.052, 1.0],  # linear -> dark matte parkerized Soviet charcoal-olive
        "metallicFactor": 1.0,
        "roughnessFactor": 1.0,
    })

    # with_metal (was silver [174,174,174]) -> worn dark gunmetal
    _, _, wm = get_img_arr(j, chunks, "with_metal_baseColor")
    set_img_arr(j, chunks, "with_metal_baseColor", make_steel_detail_albedo(wm, dark=(36, 38, 40), edge=(78, 80, 80)), is_albedo=True, sharpen=True)
    _, _, wm_mr = get_img_arr(j, chunks, "with_metal_metallicRoughness")
    nmr = np.zeros_like(wm_mr); nmr[:, :, 0] = 255; nmr[:, :, 1] = remap_range(wm_mr[:, :, 1], 130, 174); nmr[:, :, 2] = 162
    set_img_arr(j, chunks, "with_metal_metallicRoughness", nmr, is_albedo=False)

    # wood (heatshield, was bright orange [150,76,39] + WET MIRROR G=19!) -> matte weathered dark brown laminate
    _, _, wd = get_img_arr(j, chunks, "wood_baseColor")
    wl = 0.299 * wd[:, :, 0] + 0.587 * wd[:, :, 1] + 0.114 * wd[:, :, 2]
    wt = remap_range(wl, 0.0, 1.0, 5, 95)
    nwd = np.zeros_like(wd)
    nwd[:, :, 0] = 56 + wt * 48
    nwd[:, :, 1] = 34 + wt * 28
    nwd[:, :, 2] = 19 + wt * 16
    set_img_arr(j, chunks, "wood_baseColor", nwd, is_albedo=True, sharpen=True)
    _, _, wd_mr = get_img_arr(j, chunks, "wood_metallicRoughness")
    nmr = np.zeros_like(wd_mr); nmr[:, :, 0] = 255; nmr[:, :, 1] = remap_range(wd_mr[:, :, 1], 156, 202); nmr[:, :, 2] = 0
    set_img_arr(j, chunks, "wood_metallicRoughness", nmr, is_albedo=False)

    # plastek (bakelite grips, was bright red [120,37,2] + glossy G=88) -> matte deep dark plum-brown bakelite
    _, _, pl = get_img_arr(j, chunks, "plastek_baseColor")
    pll = 0.299 * pl[:, :, 0] + 0.587 * pl[:, :, 1] + 0.114 * pl[:, :, 2]
    pt = remap_range(pll, 0.0, 1.0, 5, 95)
    npl = np.zeros_like(pl)
    npl[:, :, 0] = 44 + pt * 26
    npl[:, :, 1] = 26 + pt * 14
    npl[:, :, 2] = 18 + pt * 10
    set_img_arr(j, chunks, "plastek_baseColor", npl, is_albedo=True, sharpen=True)
    _, _, pl_mr = get_img_arr(j, chunks, "plastek_metallicRoughness")
    nmr = np.zeros_like(pl_mr); nmr[:, :, 0] = 255; nmr[:, :, 1] = remap_range(pl_mr[:, :, 1], 148, 186); nmr[:, :, 2] = 0
    set_img_arr(j, chunks, "plastek_metallicRoughness", nmr, is_albedo=False)

    # rocket (PG-7V warhead, was bright yellow-green metallic) -> authentic matte Soviet dark olive-drab enamel
    _, _, rk = get_img_arr(j, chunks, "rocket_baseColor")
    rkl = 0.299 * rk[:, :, 0] + 0.587 * rk[:, :, 1] + 0.114 * rk[:, :, 2]
    rt = remap_range(rkl, 0.0, 1.0, 5, 95)
    nrk = np.zeros_like(rk)
    nrk[:, :, 0] = 46 + rt * 28
    nrk[:, :, 1] = 56 + rt * 30
    nrk[:, :, 2] = 32 + rt * 18
    set_img_arr(j, chunks, "rocket_baseColor", nrk, is_albedo=True, sharpen=True)
    _, _, rk_mr = get_img_arr(j, chunks, "rocket_metallicRoughness")
    nmr = np.zeros_like(rk_mr); nmr[:, :, 0] = 255; nmr[:, :, 1] = remap_range(rk_mr[:, :, 1], 148, 186); nmr[:, :, 2] = 56
    set_img_arr(j, chunks, "rocket_metallicRoughness", nmr, is_albedo=False)

    renormalize_normals(j, chunks)
    save_glb(p, j, chunks)
    print(f"[PBR_OK] b41_rpg7.glb -> {os.path.getsize(p)/1024:.1f} KB")


def upgrade_m79():
    p = os.path.join(WEAP_DIR, "m79_launcher.glb")
    j, b = load_glb(p)
    chunks = split_bvs(j, b)
    _, _, bc = get_img_arr(j, chunks, "baked_baseColor")
    _, _, mr = get_img_arr(j, chunks, "baked_metallicRoughness")

    metal_mask = np.clip((mr[:, :, 2] - 85.0) / 110.0, 0.0, 1.0)
    wood_mask = 1.0 - metal_mask

    steel = make_steel_detail_albedo(bc, dark=(34, 38, 40), edge=(80, 82, 82))
    wl = 0.299 * bc[:, :, 0] + 0.587 * bc[:, :, 1] + 0.114 * bc[:, :, 2]
    wt = remap_range(wl, 0.0, 1.0, 6, 94)
    wood = np.zeros_like(bc)
    wood[:, :, 0] = 66 + wt * 60
    wood[:, :, 1] = 38 + wt * 36
    wood[:, :, 2] = 20 + wt * 20
    new_bc = (steel * 0.78 + bc * 0.22) * metal_mask[:, :, None] + (wood * 0.78 + bc * 0.22) * wood_mask[:, :, None]

    new_mr = np.zeros_like(mr)
    new_mr[:, :, 0] = 255.0
    g_metal = remap_range(mr[:, :, 1], 130.0, 178.0, 6, 94)
    g_wood = remap_range(mr[:, :, 1], 154.0, 198.0, 6, 94)
    new_mr[:, :, 1] = g_metal * metal_mask + g_wood * wood_mask
    new_mr[:, :, 2] = (146.0 + remap_range(mr[:, :, 2], 0.0, 22.0, 50, 98)) * metal_mask

    set_img_arr(j, chunks, "baked_baseColor", new_bc, is_albedo=True, sharpen=True)
    set_img_arr(j, chunks, "baked_metallicRoughness", new_mr, is_albedo=False)
    renormalize_normals(j, chunks)

    find_mat(j, "baked")["pbrMetallicRoughness"].update({"metallicFactor": 1.0, "roughnessFactor": 1.0, "baseColorFactor": [1, 1, 1, 1]})
    find_mat(j, "M79_Shell40mm_Brass")["pbrMetallicRoughness"].update({"baseColorFactor": [0.46, 0.36, 0.14, 1.0], "metallicFactor": 0.68, "roughnessFactor": 0.44})
    find_mat(j, "M79_Shell40mm_Gold")["pbrMetallicRoughness"].update({"baseColorFactor": [0.58, 0.44, 0.08, 1.0], "metallicFactor": 0.32, "roughnessFactor": 0.50})
    save_glb(p, j, chunks)
    print(f"[PBR_OK] m79_launcher.glb -> {os.path.getsize(p)/1024:.1f} KB")


def upgrade_k54():
    p = os.path.join(WEAP_DIR, "k54_pistol.glb")
    j, b = load_glb(p)
    chunks = split_bvs(j, b)

    for part in ("Barrel", "Lower", "Body", "Upper"):
        _, _, bc = get_img_arr(j, chunks, f"{part}_baseColor")
        _, _, mr = get_img_arr(j, chunks, f"{part}_metallicRoughness")
        # Matte blued Soviet TT-33/K54 steel (deep charcoal with subtle crisp edge wear, NO chrome sky blue!)
        steel = make_steel_detail_albedo(bc, dark=(26, 28, 30), edge=(76, 78, 80))
        new_bc = steel * 0.78 + bc * 0.22
        new_mr = np.zeros_like(mr)
        new_mr[:, :, 0] = 255.0
        new_mr[:, :, 1] = remap_range(mr[:, :, 1], 140.0, 182.0, 6, 94)  # 0.55..0.71
        new_mr[:, :, 2] = np.clip(mr[:, :, 2], 106.0, 134.0)  # 0.42..0.53 (matte blued steel, no sky-blue glare!)
        set_img_arr(j, chunks, f"{part}_baseColor", new_bc, is_albedo=True, sharpen=True)
        set_img_arr(j, chunks, f"{part}_metallicRoughness", new_mr, is_albedo=False)
        find_mat(j, part)["pbrMetallicRoughness"].update({"metallicFactor": 1.0, "roughnessFactor": 1.0, "baseColorFactor": [1, 1, 1, 1]})

    # Handle: dark checkered bakelite grip
    _, _, hbc = get_img_arr(j, chunks, "Handle_baseColor")
    hl = 0.299 * hbc[:, :, 0] + 0.587 * hbc[:, :, 1] + 0.114 * hbc[:, :, 2]
    ht = remap_range(hl, 0.0, 1.0, 5, 95)
    nh = np.zeros_like(hbc)
    nh[:, :, 0] = 24 + ht * 26
    nh[:, :, 1] = 20 + ht * 20
    nh[:, :, 2] = 17 + ht * 16
    set_img_arr(j, chunks, "Handle_baseColor", nh, is_albedo=True, sharpen=True)
    _, _, hmr = get_img_arr(j, chunks, "Handle_metallicRoughness")
    nmr = np.zeros_like(hmr); nmr[:, :, 0] = 255; nmr[:, :, 1] = remap_range(hmr[:, :, 1], 162, 198); nmr[:, :, 2] = 0
    set_img_arr(j, chunks, "Handle_metallicRoughness", nmr, is_albedo=False)

    find_mat(j, "K54_MagSteel")["pbrMetallicRoughness"].update({"baseColorFactor": [0.06, 0.062, 0.066, 1.0], "metallicFactor": 0.62, "roughnessFactor": 0.52})
    renormalize_normals(j, chunks)
    save_glb(p, j, chunks)
    print(f"[PBR_OK] k54_pistol.glb -> {os.path.getsize(p)/1024:.1f} KB")


if __name__ == "__main__":
    upgrade_akm()
    upgrade_rpd()
    upgrade_b41()
    upgrade_m79()
    upgrade_k54()
    print("[V36_WEAPON_PBR_COMPLETE]")
