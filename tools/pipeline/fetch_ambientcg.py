#!/usr/bin/env python3
"""AmbientCG (100% CC0) Search & PBR Downloader for Chien Truong Tay Nam 77-79.

Zero login required. Downloads 1K-JPG PBR archives from https://ambientcg.com/api/v2/full_json,
extracts Color/NormalGL/Roughness maps, resizes cleanly to 512px or 1024px baseline RGB PNG
(ICC-stripped for Godot 4.7.2 & Blender 5.3 compatibility), and saves into assets/textures/pbr/.

Usage:
  python tools/pipeline/fetch_ambientcg.py search "jungle ground" --limit 6
  python tools/pipeline/fetch_ambientcg.py fetch Ground048 --prefix tay_ninh_mud --size 512
"""

import argparse
import io
import json
import os
import sys
import urllib.parse
import urllib.request
import zipfile
from PIL import Image

ROOT = r"C:\ChienTruongTayNam77_FPS"
PBR_OUT = os.path.join(ROOT, "assets", "textures", "pbr")
API_BASE = "https://ambientcg.com/api/v2/full_json"
UA = "ChienTruongTayNam77-AssetPipeline/2.1"


def api_get(params: dict) -> dict:
    url = API_BASE + "?" + urllib.parse.urlencode(params)
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=25) as resp:
        return json.loads(resp.read().decode("utf-8"))


def cmd_search(query: str, limit: int) -> int:
    q_tags = ",".join(t.strip() for t in query.replace(",", " ").split() if t.strip())
    data = api_get({"q": q_tags, "type": "Material", "limit": limit, "include": "tagData,displayData"})
    assets = data.get("foundAssets", [])
    print(f"[AmbientCG] Query '{query}' -> {len(assets)} CC0 material(s):")
    for a in assets:
        aid = a.get("assetId", "?")
        cat = a.get("displayCategory", "")
        tags = ", ".join(a.get("tags", [])[:6])
        print(f"  - {aid:<22} | {cat:<16} | {tags}")
    return 0


def cmd_fetch(asset_id: str, prefix: str, size: int) -> int:
    os.makedirs(PBR_OUT, exist_ok=True)
    data = api_get({"id": asset_id, "include": "downloadData"})
    assets = data.get("foundAssets", [])
    if not assets:
        print(f"[FAIL] AmbientCG asset '{asset_id}' not found.", file=sys.stderr)
        return 1

    dl_cats = assets[0].get("downloadFolders", {}).get("default", {}).get("downloadFiletypeCategories", {})
    zips = dl_cats.get("zip", {}).get("downloads", [])
    chosen = None
    for preferred in ("1K-JPG", "1K-PNG", "2K-JPG", "2K-PNG"):
        for z in zips:
            if z.get("attribute", "").upper() == preferred:
                chosen = z
                break
        if chosen:
            break
    if not chosen and zips:
        chosen = zips[0]
    if not chosen:
        print(f"[FAIL] No downloadable ZIP archive found for '{asset_id}'.", file=sys.stderr)
        return 1

    dl_url = chosen["downloadLink"]
    print(f"[AmbientCG] Downloading {asset_id} ({chosen.get('attribute')}) from {dl_url}...")
    req = urllib.request.Request(dl_url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=60) as resp:
        raw_zip = resp.read()

    out_prefix = prefix.strip() or asset_id.lower()
    saved = []
    with zipfile.ZipFile(io.BytesIO(raw_zip)) as zf:
        for name in zf.namelist():
            low = name.lower()
            if not low.endswith((".jpg", ".jpeg", ".png")):
                continue
            target_suffix = None
            if "_color." in low or "_albedo." in low:
                target_suffix = "albedo"
            elif "_normalgl." in low:
                target_suffix = "normal"
            elif "_roughness." in low:
                target_suffix = "rough"
            if target_suffix is None:
                continue
            img = Image.open(io.BytesIO(zf.read(name))).convert("RGB")
            if size > 0 and (img.width != size or img.height != size):
                img = img.resize((size, size), Image.Resampling.LANCZOS)
            out_path = os.path.join(PBR_OUT, f"{out_prefix}_{target_suffix}.png")
            img.save(out_path, format="PNG", optimize=True)
            saved.append(os.path.basename(out_path))

    if not saved:
        print(f"[FAIL] No PBR Color/NormalGL/Roughness files found inside {asset_id} archive.", file=sys.stderr)
        return 1
    print(f"[PASS] Saved CC0 PBR maps to {PBR_OUT}: {', '.join(sorted(saved))}")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="AmbientCG CC0 PBR Material Fetcher")
    sub = parser.add_subparsers(dest="cmd", required=True)

    p_s = sub.add_parser("search", help="Search CC0 materials on AmbientCG")
    p_s.add_argument("query")
    p_s.add_argument("--limit", type=int, default=8)

    p_f = sub.add_parser("fetch", help="Download and convert AmbientCG PBR maps for Godot/Blender")
    p_f.add_argument("asset_id")
    p_f.add_argument("--prefix", default="")
    p_f.add_argument("--size", type=int, default=512)

    args = parser.parse_args()
    if args.cmd == "search":
        return cmd_search(args.query, args.limit)
    return cmd_fetch(args.asset_id, args.prefix, args.size)


if __name__ == "__main__":
    raise SystemExit(main())
