#!/usr/bin/env python3
"""Quixel Fab / Megascans Local Package Importer for Chien Truong Tay Nam 77-79.

Drop any free/licensed Quixel Megascans or Fab ZIP/folder downloaded from https://www.fab.com
into C:\\ChienTruongTayNam77_FPS\\_staging\\fab\\ and run this tool to automatically extract,
normalize PBR maps (Albedo, NormalGL, Roughness, Opacity -> 512/1024px ICC-free PNGs),
and stage ready-to-import FBX/GLB meshes for Blender 5.3 / Godot 4.7.2.

Usage:
  python tools/pipeline/import_fab_megascans.py --size 512
"""

import argparse
import io
import os
import shutil
import zipfile
from PIL import Image

ROOT = r"C:\ChienTruongTayNam77_FPS"
FAB_STAGING = os.path.join(ROOT, "_staging", "fab")
PBR_OUT = os.path.join(ROOT, "assets", "textures", "pbr")
MESH_STAGE = os.path.join(FAB_STAGING, "_unpacked_meshes")


def _classify_texture(fname: str):
    low = fname.lower()
    if any(k in low for k in ("albedo", "basecolor", "base_color", "diffuse", "_col")):
        return "albedo"
    if "normal" in low or "_nrm" in low or "_nor" in low:
        return "normal"
    if "rough" in low:
        return "rough"
    if "opacity" in low or "alpha" in low:
        return "opacity"
    return None


def process_folder(folder: str, prefix: str, size: int) -> tuple[int, int]:
    tex_count = 0
    mesh_count = 0
    os.makedirs(PBR_OUT, exist_ok=True)
    os.makedirs(MESH_STAGE, exist_ok=True)

    for dp, _, files in os.walk(folder):
        for fn in sorted(files):
            fp = os.path.join(dp, fn)
            low = fn.lower()
            if low.endswith((".jpg", ".jpeg", ".png", ".tif", ".tiff")):
                kind = _classify_texture(fn)
                if kind is None:
                    continue
                img = Image.open(fp).convert("RGB")
                if size > 0 and (img.width > size or img.height > size):
                    img = img.resize((size, size), Image.Resampling.LANCZOS)
                out_p = os.path.join(PBR_OUT, f"fab_{prefix}_{kind}.png")
                img.save(out_p, format="PNG", optimize=True)
                tex_count += 1
            elif low.endswith((".glb", ".gltf", ".fbx", ".obj")):
                dst = os.path.join(MESH_STAGE, f"{prefix}_{fn}")
                shutil.copy2(fp, dst)
                mesh_count += 1
    return tex_count, mesh_count


def main() -> int:
    parser = argparse.ArgumentParser(description="Import Quixel Fab / Megascans assets from _staging/fab")
    parser.add_argument("--size", type=int, default=512, help="Max PBR texture dimension (512 or 1024)")
    args = parser.parse_args()

    os.makedirs(FAB_STAGING, exist_ok=True)
    entries = [e for e in sorted(os.listdir(FAB_STAGING)) if not e.startswith("_")]
    if not entries:
        print(f"[Fab Importer] Staging folder is ready and empty: {FAB_STAGING}")
        print("  -> Download any Megascans/Fab asset ZIP from https://www.fab.com into _staging/fab and re-run.")
        return 0

    total_tex = 0
    total_mesh = 0
    for entry in entries:
        full = os.path.join(FAB_STAGING, entry)
        prefix = os.path.splitext(entry)[0].lower().replace(" ", "_").replace("-", "_")
        if os.path.isfile(full) and entry.lower().endswith(".zip"):
            unpack_dir = os.path.join(FAB_STAGING, "_tmp_" + prefix)
            if os.path.isdir(unpack_dir):
                shutil.rmtree(unpack_dir)
            with zipfile.ZipFile(full) as zf:
                zf.extractall(unpack_dir)
            tc, mc = process_folder(unpack_dir, prefix, args.size)
            shutil.rmtree(unpack_dir, ignore_errors=True)
        elif os.path.isdir(full):
            tc, mc = process_folder(full, prefix, args.size)
        else:
            continue
        total_tex += tc
        total_mesh += mc
        print(f"[Fab Importer] Processed '{entry}' -> {tc} PBR maps, {mc} meshes staged.")

    print(f"[PASS] Fab/Megascans import complete: {total_tex} textures -> {PBR_OUT}, {total_mesh} meshes -> {MESH_STAGE}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
