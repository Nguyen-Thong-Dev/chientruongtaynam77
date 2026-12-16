"""Convert generated black-background botanical cards into clean 512x512 RGBA alpha-cutout PNGs
with edge-color bleed (zero dark mipmap halos) + procedural high-res Krama & Star Emblem textures.
"""
import math, os, struct, zlib

# Use PIL if available, else check
try:
    from PIL import Image, ImageFilter
    HAS_PIL = True
except ImportError:
    HAS_PIL = False

BRAIN = r"C:\Users\Administrator\.gemini\antigravity\brain\ce7b87dc-9243-48d6-b896-951e3a6a42ac"
ROOT = r"C:\Users\Administrator\.gemini\antigravity\scratch\ChienTruongTayNam77_FPS"
FOL_DIR = os.path.join(ROOT, "assets", "textures", "foliage")
PBR_DIR = os.path.join(ROOT, "assets", "textures", "pbr")
os.makedirs(FOL_DIR, exist_ok=True)
os.makedirs(PBR_DIR, exist_ok=True)

if not HAS_PIL:
    print("NO_PIL")
    raise SystemExit(2)

def black_to_alpha(src_path: str, dst_path: str, crop_bottom_ratio: float = 0.0, size: int = 512, threshold: int = 18):
    im = Image.open(src_path).convert("RGB")
    w, h = im.size
    if crop_bottom_ratio > 0.0:
        im = im.crop((0, 0, w, int(h * (1.0 - crop_bottom_ratio))))
    im = im.resize((size, size), Image.Resampling.LANCZOS)
    px = im.load()
    out = Image.new("RGBA", (size, size))
    opx = out.load()

    # Pass 1: Extract alpha from luminance/saturation on pure black backdrop
    solid_coords = []
    for y in range(size):
        for x in range(size):
            r, g, b = px[x, y]
            mx = max(r, g, b)
            # Soft smooth alpha ramp around black threshold
            if mx <= threshold:
                a = 0
            elif mx >= threshold + 26:
                a = 255
                solid_coords.append((x, y))
            else:
                a = int(255.0 * (mx - threshold) / 26.0)
            # Boost slightly dark fringe pixels so edge never looks black
            if 0 < a < 255:
                scale = min(2.2, 255.0 / max(a, 35))
                r = min(255, int(r * scale * 0.75 + 18))
                g = min(255, int(g * scale * 0.85 + 26))
                b = min(255, int(b * scale * 0.65 + 10))
            opx[x, y] = (r, g, b, a)

    # Pass 2: RGB edge bleed into transparent pixels so mipmaps stay lush green (never black halos!)
    rgb_bleed = Image.new("RGB", (size, size), (42, 68, 28))
    bpx = rgb_bleed.load()
    for y in range(size):
        for x in range(size):
            r, g, b, a = opx[x, y]
            if a > 60:
                bpx[x, y] = (r, g, b)
    # 2 gentle max-blur dilations for bleed
    dil = rgb_bleed.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.BoxBlur(2))
    dpx = dil.load()
    for y in range(size):
        for x in range(size):
            r, g, b, a = opx[x, y]
            if a == 0:
                dr, dg, db = dpx[x, y]
                opx[x, y] = (dr, dg, db, 0)

    out.save(dst_path, "PNG", optimize=True)
    print(f"[FOLIAGE] Saved alpha-cutout {os.path.basename(dst_path)} ({os.path.getsize(dst_path)} bytes)")

black_to_alpha(os.path.join(BRAIN, "tropical_dipterocarp_branch_1797435204920.jpg"), os.path.join(FOL_DIR, "dipterocarp_branch.png"), 0.0, 512, 16)
black_to_alpha(os.path.join(BRAIN, "tropical_palm_frond_1797435213583.jpg"), os.path.join(FOL_DIR, "palm_frond.png"), 0.02, 512, 16)
black_to_alpha(os.path.join(BRAIN, "jungle_fern_grass_clump_1797435223396.jpg"), os.path.join(FOL_DIR, "fern_grass_clump.png"), 0.11, 512, 18)

# Generate authentic 256x256 woven Red-White Khmer Krama scarf texture with subtle thread weave!
krama = Image.new("RGB", (256, 256))
kpx = krama.load()
for y in range(256):
    for x in range(256):
        cx = (x // 16) % 2
        cy = (y // 16) % 2
        weave = ((x + y) % 2) * 14 - 7
        if cx == 0 and cy == 0:
            r, g, b = 158 + weave, 28 + weave//2, 26 + weave//2
        elif cx == 1 and cy == 1:
            r, g, b = 214 + weave, 202 + weave, 182 + weave
        else:
            # Interwoven warp/weft mix
            r, g, b = 186 + weave, 98 + weave, 86 + weave
        kpx[x, y] = (max(0, min(255, r)), max(0, min(255, g)), max(0, min(255, b)))
krama.save(os.path.join(PBR_DIR, "krama_weave_albedo.png"), "PNG", optimize=True)
print("[PBR] Saved woven krama_weave_albedo.png")
