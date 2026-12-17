#!/usr/bin/env python3
"""Generate genuine 2K PBR & Sharp 2K HDRI Asset-Only DLC Pack (TN-391).

Populates assets/packs/pack_hd_textures/ with strictly asset-only files:
  - pbr/<set>_albedo.jpg  (2048x2048 ICC-free baseline JPEG, q=88, subsampling=0)
  - pbr/<set>_normal.png  (1024x1024 lossless RGB PNG with RNM-blended micro-detail)
  - pbr/<set>_rough.png   (1024x1024 lossless L PNG calibrated to ART_BIBLE.md ranges)
  - hdri/<chapter>.hdr    (2048x1024 Radiance 32-bit RLE RGBE sharp atmospheric skies)
  - hd_textures_manifest.json
  - pack_meta.json (v1.1.0)

Preserves assets/packs/pack_hd_textures/pbr/hd_probe_albedo.png intact for Wave 7.
Uses system Python (NumPy + Pillow). Deterministic RNG seeds, zero emojis.
"""
from __future__ import annotations

import json
import math
import os
import struct
from pathlib import Path
import numpy as np
from PIL import Image

PROJECT_ROOT = Path(r"C:\ChienTruongTayNam77_FPS")
BASE_PBR_DIR = PROJECT_ROOT / "assets" / "textures" / "pbr"
BASE_HDRI_DIR = PROJECT_ROOT / "assets" / "hdri"
PACK_DIR = PROJECT_ROOT / "assets" / "packs" / "pack_hd_textures"
PACK_PBR_DIR = PACK_DIR / "pbr"
PACK_HDRI_DIR = PACK_DIR / "hdri"

# 7 core terrain & architecture PBR sets calibrated strictly to docs/studio/ART_BIBLE.md
PBR_SETS = [
    # (set_name, seed, rgh_min, rgh_max, nrm_detail_str, alb_detail_str, style)
    ("red_dirt",       7701, 0.85, 0.96, 0.42, 0.085, "pebble_soil"),
    ("jungle_grass",   7702, 0.78, 0.92, 0.38, 0.080, "grass_blades"),
    ("mud_road",       7703, 0.64, 0.93, 0.40, 0.080, "rutted_mud"),
    ("river_mud",      7704, 0.56, 0.88, 0.34, 0.065, "alluvial_silt"),
    ("brick_moss",     7705, 0.80, 0.95, 0.46, 0.090, "masonry_moss"),
    ("wood_planks",    7706, 0.66, 0.86, 0.42, 0.085, "wood_grain"),
    ("sandbag_burlap", 7707, 0.84, 0.96, 0.48, 0.085, "burlap_weave"),
]

HDRI_SETS = [
    # (filename, seed, style)
    ("ch01_night_monsoon.hdr",    7801, "night_monsoon"),
    ("ch02_jungle_dawn.hdr",      7802, "jungle_dawn"),
    ("ch03_overcast_morning.hdr", 7803, "overcast_morning"),
    ("ch04_crimson_dusk.hdr",     7804, "crimson_dusk"),
    ("ch05_clear_morning.hdr",    7805, "clear_morning"),
]


# ==============================================================================
# SEAMLESS TILEABLE MULTI-SCALE 2K DETAIL SYNTHESIS (FFT-FAST & PERIODIC!)
# ==============================================================================

def periodic_noise(sz: int, base_grid: int, rng: np.random.Generator, blur_passes: int = 2) -> np.ndarray:
    """Generate a seamlessly tileable (sz x sz) smooth field from a periodic coarse grid."""
    coarse = rng.normal(0.0, 1.0, (base_grid, base_grid)).astype(np.float32)
    pil = Image.fromarray(coarse, mode="F").resize((sz, sz), Image.Resampling.BICUBIC)
    arr = np.asarray(pil, dtype=np.float32).copy()
    for _ in range(blur_passes):
        arr = (np.roll(arr, 1, 0) + arr + np.roll(arr, -1, 0)) / 3.0
        arr = (np.roll(arr, 1, 1) + arr + np.roll(arr, -1, 1)) / 3.0
    std = float(np.std(arr))
    if std > 1e-6:
        arr /= std
    return arr


def synthesize_detail_height(sz: int, style: str, seed: int) -> np.ndarray:
    """Create crisp tileable micro-heightfield tailored to each Indochina surface class."""
    rng = np.random.default_rng(seed)
    n_med = periodic_noise(sz, max(16, sz // 32), rng, blur_passes=2)
    n_fine = periodic_noise(sz, max(32, sz // 8), rng, blur_passes=1)
    n_micro = rng.normal(0.0, 1.0, (sz, sz)).astype(np.float32)
    n_micro = (np.roll(n_micro, 1, 0) + n_micro + np.roll(n_micro, -1, 0) +
               np.roll(n_micro, 1, 1) + np.roll(n_micro, -1, 1)) * 0.2

    y_idx = np.linspace(0.0, math.tau, sz, endpoint=False, dtype=np.float32)[:, None]
    x_idx = np.linspace(0.0, math.tau, sz, endpoint=False, dtype=np.float32)[None, :]

    if style == "pebble_soil":
        # Laterite red soil clods + scattered sharp micro-pebbles
        pebbles = np.clip(n_fine - 1.15, 0.0, 2.5) * 1.4
        h = n_med * 0.35 + n_fine * 0.40 + n_micro * 0.25 + pebbles
    elif style == "grass_blades":
        # Directional short tropical grass blade strokes + organic earth clumps
        aniso = periodic_noise(sz, max(32, sz // 10), rng, blur_passes=1)
        blades = (np.roll(aniso, 2, 0) + np.roll(aniso, 1, 0) + aniso + np.roll(aniso, -1, 0)) * 0.25
        blades = blades - (np.roll(blades, 3, 1) + np.roll(blades, -3, 1)) * 0.35
        h = n_med * 0.25 + blades * 0.55 + n_micro * 0.25
    elif style == "rutted_mud":
        # Longitudinal wheel-rut striations + moist mud ridges
        ruts = np.sin(x_idx * 6.0 + n_med * 0.45) * 0.35 + np.sin(x_idx * 18.0 + n_fine * 0.3) * 0.15
        h = ruts + n_med * 0.30 + n_fine * 0.35 + n_micro * 0.20
    elif style == "alluvial_silt":
        # Fine river-bank water ripples + smooth silt grains
        ripples = np.sin(y_idx * 14.0 + n_med * 0.7) * 0.30 + np.sin(y_idx * 32.0 + n_fine * 0.3) * 0.12
        h = ripples + n_med * 0.30 + n_fine * 0.30 + n_micro * 0.18
    elif style == "masonry_moss":
        # Crisp brick mortar micro-pitting + mottled moss tufts
        pores = -np.clip(-n_fine - 0.9, 0.0, 2.0) * 1.1
        h = n_med * 0.30 + n_fine * 0.45 + n_micro * 0.28 + pores
    elif style == "wood_grain":
        # Fine anisotropic longitudinal wood fibers + subtle growth-ring ridges
        grain_src = periodic_noise(sz, max(32, sz // 8), rng, blur_passes=1)
        # Stretch horizontally along grain direction
        grain = (
            np.roll(grain_src, -4, 1) + np.roll(grain_src, -2, 1) + grain_src +
            np.roll(grain_src, 2, 1) + np.roll(grain_src, 4, 1)
        ) * 0.2
        rings = np.sin(y_idx * 28.0 + n_med * 1.1) * 0.30
        h = grain * 0.55 + rings + n_micro * 0.22
    elif style == "burlap_weave":
        # Crisp orthogonal jute thread cross-hatch weave at 2K pixel frequency!
        freq = sz / 8.0  # crisp 8px thread pitch at 2048 -> 4px at 1024
        wx = np.sin(x_idx * (freq / 4.0) + n_med * 0.12)
        wy = np.sin(y_idx * (freq / 4.0) + n_med * 0.12)
        weave = np.maximum(wx, wy) * 0.55 + (wx * wy) * 0.25
        h = weave + n_med * 0.20 + n_micro * 0.20
    else:
        h = n_med * 0.35 + n_fine * 0.40 + n_micro * 0.25

    std = float(np.std(h))
    if std > 1e-6:
        h /= std
    return h.astype(np.float32)


def height_to_normal(h: np.ndarray, strength: float = 0.45) -> np.ndarray:
    """Sobel-style periodic tangent-space normal map in [-1, 1]^3."""
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * strength
    nx = -dx
    ny = -dy
    nz = np.ones_like(h, dtype=np.float32)
    inv_len = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    return np.stack([nx * inv_len, ny * inv_len, nz * inv_len], axis=-1)


def rnm_blend_normals(n_base: np.ndarray, n_detail: np.ndarray) -> np.ndarray:
    """Reoriented Normal Mapping (RNM) blend preserving both macro and micro surface orientation."""
    t = n_base.copy()
    t[:, :, 2] += 1.0
    u = n_detail.copy()
    u[:, :, 0] *= -1.0
    u[:, :, 1] *= -1.0
    dot_tu = np.sum(t * u, axis=-1, keepdims=True)
    r = t * dot_tu / np.maximum(t[:, :, 2:3], 1e-4) - u
    r_len = np.sqrt(np.sum(r * r, axis=-1, keepdims=True) + 1e-8)
    return r / r_len


def build_2k_pbr_sets() -> list[dict]:
    PACK_PBR_DIR.mkdir(parents=True, exist_ok=True)
    entries = []
    for set_name, seed, rgh_min, rgh_max, nrm_str, alb_str, style in PBR_SETS:
        base_alb_p = BASE_PBR_DIR / f"{set_name}_albedo.png"
        base_nrm_p = BASE_PBR_DIR / f"{set_name}_normal.png"
        base_rgh_p = BASE_PBR_DIR / f"{set_name}_rough.png"
        if not base_alb_p.is_file():
            raise FileNotFoundError(f"Missing base PBR albedo: {base_alb_p}")

        # 1. Albedo: 2048x2048 ICC-free baseline JPEG (q=88, subsampling=0)
        h_2k = synthesize_detail_height(2048, style, seed)
        im_alb = Image.open(base_alb_p).convert("RGB").resize((2048, 2048), Image.Resampling.LANCZOS)
        alb_arr = np.asarray(im_alb, dtype=np.float32) / 255.0
        # Subtle multi-scale cavity & crest micro-albedo contrast (keeps exact Art Bible hue!)
        mod = 1.0 + np.clip(h_2k * alb_str, -0.18, 0.18)[:, :, None]
        alb_out = np.clip(alb_arr * mod, 0.0, 1.0)
        out_alb_p = PACK_PBR_DIR / f"{set_name}_albedo.jpg"
        Image.fromarray((alb_out * 255.0 + 0.5).astype(np.uint8), mode="RGB").save(
            out_alb_p, format="JPEG", quality=88, subsampling=0, progressive=False, optimize=True
        )
        entries.append({
            "path": f"pbr/{set_name}_albedo.jpg",
            "replaces": f"res://assets/textures/pbr/{set_name}_albedo.png",
            "type": "albedo",
            "width": 2048,
            "height": 2048,
            "format": "jpeg_baseline_no_icc",
            "bytes": out_alb_p.stat().st_size,
        })

        # Downsample 2K height cleanly to 1024 for lossless PNG normal & roughness maps
        h_1k = h_2k.reshape(1024, 2, 1024, 2).mean(axis=(1, 3))

        # 2. Normal: 1024x1024 lossless RGB PNG (RNM blended with micro-height normal!)
        im_nrm = Image.open(base_nrm_p).convert("RGB").resize((1024, 1024), Image.Resampling.LANCZOS)
        n_base = (np.asarray(im_nrm, dtype=np.float32) / 255.0) * 2.0 - 1.0
        nb_len = np.sqrt(np.sum(n_base * n_base, axis=-1, keepdims=True) + 1e-8)
        n_base /= nb_len
        n_det = height_to_normal(h_1k, strength=nrm_str)
        n_out = rnm_blend_normals(n_base, n_det)
        n_u8 = np.clip((n_out * 0.5 + 0.5) * 255.0 + 0.5, 0.0, 255.0).astype(np.uint8)
        out_nrm_p = PACK_PBR_DIR / f"{set_name}_normal.png"
        Image.fromarray(n_u8, mode="RGB").save(out_nrm_p, format="PNG", optimize=True)
        entries.append({
            "path": f"pbr/{set_name}_normal.png",
            "replaces": f"res://assets/textures/pbr/{set_name}_normal.png",
            "type": "normal",
            "width": 1024,
            "height": 1024,
            "format": "png_lossless",
            "bytes": out_nrm_p.stat().st_size,
        })

        # 3. Roughness: 1024x1024 lossless grayscale (L) PNG strictly clamped to Art Bible range!
        im_rgh = Image.open(base_rgh_p).convert("L").resize((1024, 1024), Image.Resampling.LANCZOS)
        r_base = np.asarray(im_rgh, dtype=np.float32) / 255.0
        # Remap base roughness variation smoothly into calibrated Art Bible [rgh_min, rgh_max] + cavity micro-roughness
        r_norm = (r_base - float(np.min(r_base))) / max(float(np.max(r_base) - np.min(r_base)), 1e-4)
        r_cal = rgh_min + r_norm * (rgh_max - rgh_min) - h_1k * 0.025
        r_cal = np.clip(r_cal, rgh_min, rgh_max)
        r_u8 = np.clip(r_cal * 255.0 + 0.5, 0.0, 255.0).astype(np.uint8)
        out_rgh_p = PACK_PBR_DIR / f"{set_name}_rough.png"
        Image.fromarray(r_u8, mode="L").save(out_rgh_p, format="PNG", optimize=True)
        entries.append({
            "path": f"pbr/{set_name}_rough.png",
            "replaces": f"res://assets/textures/pbr/{set_name}_rough.png",
            "type": "roughness",
            "width": 1024,
            "height": 1024,
            "format": "png_lossless_l",
            "bytes": out_rgh_p.stat().st_size,
        })
        print(
            f"[HD_PBR_OK] {set_name:15s}: alb={out_alb_p.stat().st_size/1024:6.1f} KB (2K JPG) | "
            f"nrm={out_nrm_p.stat().st_size/1024:6.1f} KB (1K PNG) | rgh={out_rgh_p.stat().st_size/1024:5.1f} KB (1K PNG)"
        )
    return entries


# ==============================================================================
# RADIANCE RGBE (.HDR) DECODER, 2K SHARP ENHANCER & RLE ENCODER
# ==============================================================================

def read_radiance_hdr(path: Path) -> np.ndarray:
    """Read a standard Radiance 32-bit RGBE (.hdr) file into float32 (H, W, 3) linear RGB."""
    raw = path.read_bytes()
    idx = 0
    n = len(raw)
    # Parse header until empty line
    while idx < n:
        nl = raw.find(b"\n", idx)
        if nl < 0:
            raise ValueError(f"Malformed HDR header in {path}")
        line = raw[idx:nl].strip()
        idx = nl + 1
        if line == b"":
            break
    # Resolution line: "-Y <H> +X <W>"
    nl = raw.find(b"\n", idx)
    res_line = raw[idx:nl].decode("ascii").strip().split()
    idx = nl + 1
    if len(res_line) != 4 or res_line[0] != "-Y" or res_line[2] != "+X":
        raise ValueError(f"Unsupported HDR resolution header in {path}: {res_line}")
    h = int(res_line[1])
    w = int(res_line[3])

    rgbe = np.zeros((h, w, 4), dtype=np.uint8)
    for y in range(h):
        if idx + 4 <= n and raw[idx] == 2 and raw[idx + 1] == 2 and ((raw[idx + 2] << 8) | raw[idx + 3]) == w:
            # New-style per-channel RLE scanline
            idx += 4
            for ch in range(4):
                x = 0
                while x < w:
                    code = raw[idx]
                    idx += 1
                    if code > 128:
                        cnt = code - 128
                        val = raw[idx]
                        idx += 1
                        rgbe[y, x:x + cnt, ch] = val
                        x += cnt
                    else:
                        cnt = code
                        rgbe[y, x:x + cnt, ch] = np.frombuffer(raw, dtype=np.uint8, count=cnt, offset=idx)
                        idx += cnt
                        x += cnt
        else:
            # Uncompressed scanline fallback
            row_bytes = w * 4
            rgbe[y] = np.frombuffer(raw, dtype=np.uint8, count=row_bytes, offset=idx).reshape(w, 4)
            idx += row_bytes

    # Convert RGBE -> float32 RGB
    e = rgbe[:, :, 3].astype(np.int32)
    mask = e > 0
    out = np.zeros((h, w, 3), dtype=np.float32)
    scale = np.zeros((h, w), dtype=np.float32)
    scale[mask] = np.ldexp(1.0, e[mask] - 136).astype(np.float32)
    out[:, :, 0] = (rgbe[:, :, 0].astype(np.float32) + 0.5) * scale
    out[:, :, 1] = (rgbe[:, :, 1].astype(np.float32) + 0.5) * scale
    out[:, :, 2] = (rgbe[:, :, 2].astype(np.float32) + 0.5) * scale
    return out


def _rle_encode_channel(row: bytes) -> bytes:
    """Standard Radiance RGBE single-channel RLE encoder."""
    out = bytearray()
    n = len(row)
    i = 0
    while i < n:
        # Check for run of >= 4 identical bytes
        run_len = 1
        while i + run_len < n and run_len < 127 and row[i + run_len] == row[i]:
            run_len += 1
        if run_len >= 4:
            out.append(128 + run_len)
            out.append(row[i])
            i += run_len
        else:
            start = i
            i += 1
            while i < n and (i - start) < 128:
                # Stop raw literal run if a >= 4 repeat starts here
                if i + 3 < n and row[i] == row[i + 1] == row[i + 2] == row[i + 3]:
                    break
                i += 1
            lit_len = i - start
            out.append(lit_len)
            out.extend(row[start:i])
    return bytes(out)


def write_radiance_hdr(path: Path, rgb: np.ndarray) -> None:
    """Write float32 (H, W, 3) linear HDR RGB as standard Radiance 32-bit RLE RGBE."""
    h, w, _ = rgb.shape
    safe = np.maximum(rgb, 0.0).astype(np.float32)
    max_v = np.max(safe, axis=-1)
    rgbe = np.zeros((h, w, 4), dtype=np.uint8)
    mask = max_v > 1e-32
    mant, exp = np.frexp(max_v[mask])
    scale = (mant * 256.0) / max_v[mask]
    rgbe[mask, 0] = np.clip(safe[mask, 0] * scale, 0, 255).astype(np.uint8)
    rgbe[mask, 1] = np.clip(safe[mask, 1] * scale, 0, 255).astype(np.uint8)
    rgbe[mask, 2] = np.clip(safe[mask, 2] * scale, 0, 255).astype(np.uint8)
    rgbe[mask, 3] = np.clip(exp + 128, 0, 255).astype(np.uint8)

    header = f"#?RADIANCE\nFORMAT=32-bit_rle_rgbe\n\n-Y {h} +X {w}\n".encode("ascii")
    scan_prefix = bytes([2, 2, (w >> 8) & 0xFF, w & 0xFF])
    chunks = [header]
    for y in range(h):
        chunks.append(scan_prefix)
        row = rgbe[y]
        for ch in range(4):
            chunks.append(_rle_encode_channel(row[:, ch].tobytes()))
    path.write_bytes(b"".join(chunks))


def enhance_hdri_to_2k(src_rgb: np.ndarray, style: str, seed: int) -> np.ndarray:
    """Upscale 1024x512 HDRI cleanly to 2048x1024 in log-radiance space & add crisp 2K sky cloud strata."""
    # Log-domain Lanczos upscale preserves smooth bright sun/moon peaks without negative ringing!
    log_rgb = np.log1p(np.maximum(src_rgb, 0.0)).astype(np.float32)
    up_ch = []
    for c in range(3):
        pil = Image.fromarray(log_rgb[:, :, c], mode="F").resize((2048, 1024), Image.Resampling.LANCZOS)
        up_ch.append(np.asarray(pil, dtype=np.float32))
    out = np.expm1(np.maximum(np.stack(up_ch, axis=-1), 0.0))

    # Synthesize crisp 2K upper-hemisphere atmospheric cloud wisps (strictly above horizon y < 520, ZERO flares!)
    rng = np.random.default_rng(seed)
    c1 = np.asarray(
        Image.fromarray(rng.normal(0.0, 1.0, (64, 128)).astype(np.float32), mode="F").resize((2048, 1024), Image.Resampling.BICUBIC),
        dtype=np.float32,
    )
    c2 = np.asarray(
        Image.fromarray(rng.normal(0.0, 1.0, (192, 384)).astype(np.float32), mode="F").resize((2048, 1024), Image.Resampling.BICUBIC),
        dtype=np.float32,
    )
    # Stretch horizontally for natural tropical stratus/cirrus cloud bands
    cloud_detail = (c1 * 0.60 + c2 * 0.40)
    cloud_detail = (np.roll(cloud_detail, -2, 1) + cloud_detail + np.roll(cloud_detail, 2, 1)) / 3.0
    cloud_detail /= max(float(np.std(cloud_detail)), 1e-4)

    # Sky mask: smooth roll-off near horizon (y=460..540) and poles (y=0..40) so seams never pinch!
    yv = np.linspace(0.0, 1.0, 1024, dtype=np.float32)[:, None]
    sky_mask = np.clip((0.50 - yv) / 0.14, 0.0, 1.0) * np.clip(yv / 0.06, 0.0, 1.0)

    if style == "night_monsoon":
        # Cool silver-blue moonlight cloud texture + subtle pinprick tropical night stars (ZERO parachute flares!)
        out *= (1.0 + np.clip(cloud_detail * 0.10, -0.18, 0.18) * sky_mask)[:, :, None]
        star_rng = rng.random((1024, 2048))
        stars = ((star_rng > 0.99945) & (yv < 0.36)).astype(np.float32) * rng.uniform(0.18, 0.55, (1024, 2048)).astype(np.float32)
        out[:, :, 0] += stars * 0.78
        out[:, :, 1] += stars * 0.88
        out[:, :, 2] += stars * 1.10
    elif style == "jungle_dawn":
        # Golden-amber wispy dawn cloud strata
        out *= (1.0 + np.clip(cloud_detail * 0.09, -0.16, 0.16) * sky_mask)[:, :, None]
    elif style == "overcast_morning":
        # Layered monsoon overcast cloud deck micro-detail
        out *= (1.0 + np.clip(cloud_detail * 0.11, -0.18, 0.18) * sky_mask)[:, :, None]
    elif style == "crimson_dusk":
        # Dramatic crimson-amber evening cloud streaks
        out *= (1.0 + np.clip(cloud_detail * 0.12, -0.20, 0.20) * sky_mask)[:, :, None]
    else:  # clear_morning
        # Crisp high-altitude cirrus wisps in bright dry-season morning sky
        out *= (1.0 + np.clip(cloud_detail * 0.07, -0.12, 0.12) * sky_mask)[:, :, None]

    return np.maximum(out, 0.0).astype(np.float32)


def build_2k_hdris() -> list[dict]:
    PACK_HDRI_DIR.mkdir(parents=True, exist_ok=True)
    entries = []
    for fname, seed, style in HDRI_SETS:
        src_p = BASE_HDRI_DIR / fname
        if not src_p.is_file():
            raise FileNotFoundError(f"Missing base HDRI: {src_p}")
        src_rgb = read_radiance_hdr(src_p)
        hd_rgb = enhance_hdri_to_2k(src_rgb, style, seed)
        out_p = PACK_HDRI_DIR / fname
        write_radiance_hdr(out_p, hd_rgb)
        entries.append({
            "path": f"hdri/{fname}",
            "replaces": f"res://assets/hdri/{fname}",
            "width": 2048,
            "height": 1024,
            "format": "radiance_32bit_rle_rgbe",
            "bytes": out_p.stat().st_size,
        })
        print(f"[HD_HDRI_OK] {fname:26s}: {out_p.stat().st_size/1024:7.1f} KB (2048x1024 RLE RGBE)")
    return entries


def write_manifests(pbr_entries: list[dict], hdri_entries: list[dict]) -> None:
    # Verify Wave 7 probe file remains intact!
    probe_p = PACK_PBR_DIR / "hd_probe_albedo.png"
    assert probe_p.is_file(), f"Wave 7 probe missing: {probe_p}"

    manifest = {
        "format_version": 1,
        "pack_id": "pack_hd_textures",
        "version": "1.1.0",
        "resolution_tier": "2K",
        "pbr_set_count": len(PBR_SETS),
        "hdri_count": len(HDRI_SETS),
        "textures": pbr_entries,
        "hdris": hdri_entries,
    }
    man_p = PACK_DIR / "hd_textures_manifest.json"
    man_p.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")

    meta = {
        "id": "pack_hd_textures",
        "title_vi": "Gói Đồ Họa Cao Cấp (PBR 2K & Bầu Trời HD)",
        "description_vi": "Nâng cấp 7 bộ bề mặt địa hình/kiến trúc Đông Dương lên chuẩn PBR 2K (albedo 2048px JPEG, normal/roughness PNG không nén) và 5 bầu trời HDRI 2K sắc nét tối ưu cho Apple Metal.",
        "category": "graphics",
        "version": "1.1.0",
        "replace_files": True,
        "required_for_chapters": [],
    }
    meta_p = PACK_DIR / "pack_meta.json"
    meta_p.write_text(json.dumps(meta, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    # Compute total raw pack size
    tot_bytes = sum(
        p.stat().st_size for p in PACK_DIR.rglob("*")
        if p.is_file() and not p.name.endswith(".import") and not p.name.endswith(".uid")
    )
    print(f"[PACK_HD_OK] manifest={man_p.name} textures={len(pbr_entries)} hdris={len(hdri_entries)} total_raw={tot_bytes/(1024*1024):.2f} MB")


def main() -> None:
    pbr_entries = build_2k_pbr_sets()
    hdri_entries = build_2k_hdris()
    write_manifests(pbr_entries, hdri_entries)


if __name__ == "__main__":
    main()
