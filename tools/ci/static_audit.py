#!/usr/bin/env python3
"""Multi-layer Static Audit, V3.0 Asset Gate & 0-Emoji Gate for Chien Truong Tay Nam 77-79."""

import json
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
EMOJI_RE = re.compile(r"[\U0001F300-\U0001FAFF\u2600-\u27BF\u2300-\u23FF\u25A0-\u25FF\uFE0F]")
SCAN_DIRS = ("core", "gameplay", "world", "ui", "scenes", "data", "tests")

V3_HERO_GLBS = [
    "assets/models/characters/soldier_vn_body.glb",
    "assets/models/characters/enemy_kr_body.glb",
    "assets/models/weapons/fp_arms.glb",
    "assets/models/weapons/akm_rifle.glb",
    "assets/models/weapons/rpd_lmg.glb",
    "assets/models/weapons/b41_rpg7.glb",
    "assets/models/weapons/m79_launcher.glb",
    "assets/models/weapons/k54_pistol.glb",
]

EXPECTED_GLBS = [
    "assets/models/weapons/akm_rifle.glb",
    "assets/models/weapons/rpd_lmg.glb",
    "assets/models/weapons/b41_rpg7.glb",
    "assets/models/weapons/m79_launcher.glb",
    "assets/models/weapons/k54_pistol.glb",
    "assets/models/weapons/f1_grenade.glb",
    "assets/models/weapons/smoke_grenade.glb",
    "assets/models/weapons/fp_arms.glb",
    "assets/models/characters/soldier_vn_body.glb",
    "assets/models/characters/enemy_kr_body.glb",
    "assets/models/vehicles/tank_t54.glb",
    "assets/models/vehicles/apc_m113.glb",
    "assets/models/env/sandbag_wall_intact.glb",
    "assets/models/env/sandbag_wall_breached.glb",
    "assets/models/env/brick_wall_intact.glb",
    "assets/models/env/brick_wall_breached.glb",
    "assets/models/env/bunker_log.glb",
    "assets/models/env/bunker_log_breached.glb",
    "assets/models/env/watchtower_wood.glb",
    "assets/models/env/stilt_house.glb",
    "assets/models/env/pagoda_gate.glb",
    "assets/models/env/tree_dipterocarp.glb",
    "assets/models/env/tree_palm.glb",
    "assets/models/env/bamboo_cluster.glb",
    "assets/models/env/crate_ammo.glb",
    "assets/models/env/fuel_barrel.glb",
    "assets/models/env/mortar_82mm.glb",
    "assets/models/env/dshk_nest.glb",
    "assets/models/env/fern_grass_clump.glb",
    "assets/models/env/boulder_cliff.glb",
    "assets/models/env/barbed_wire.glb",
    "assets/models/env/artillery_crater.glb",
]

EXPECTED_HDRIS = [
    "assets/hdri/ch01_night_monsoon.hdr",
    "assets/hdri/ch02_jungle_dawn.hdr",
    "assets/hdri/ch03_overcast_morning.hdr",
    "assets/hdri/ch04_crimson_dusk.hdr",
    "assets/hdri/ch05_clear_morning.hdr",
]

EXPECTED_CHAPTERS = [
    "ch00_thao_truong",
    "ch01_xa_mat_1977",
    "ch02_lo_go_1977",
    "ch03_ba_chuc_1978",
    "ch04_ben_soi_1978",
    "ch05_phnom_penh_1979",
]


def check_emoji_and_json() -> list[str]:
    errors: list[str] = []
    files_checked = 0
    json_checked = 0
    for rel_dir in SCAN_DIRS:
        abs_dir = os.path.join(ROOT, rel_dir)
        if not os.path.isdir(abs_dir):
            continue
        for dp, _, fnames in os.walk(abs_dir):
            for fn in sorted(fnames):
                if not fn.endswith((".gd", ".json", ".gdshader", ".tscn")):
                    continue
                fpath = os.path.join(dp, fn)
                rel = os.path.relpath(fpath, ROOT)
                files_checked += 1
                with open(fpath, "r", encoding="utf-8") as f:
                    content = f.read()
                for idx, line in enumerate(content.splitlines(), 1):
                    found = EMOJI_RE.findall(line)
                    if found:
                        codes = ", ".join(f"U+{ord(c):04X}" for c in found)
                        errors.append(f"[0-EMOJI FAIL] {rel}:{idx}: forbidden glyph(s) {codes}")
                if fn.endswith(".json"):
                    json_checked += 1
                    try:
                        json.loads(content)
                    except Exception as exc:
                        errors.append(f"[JSON FAIL] {rel}: {exc}")

    # Also validate apps.json
    apps_path = os.path.join(ROOT, "apps.json")
    if os.path.isfile(apps_path):
        try:
            with open(apps_path, "r", encoding="utf-8") as f:
                json.load(f)
            json_checked += 1
        except Exception as exc:
            errors.append(f"[JSON FAIL] apps.json: {exc}")

    print(f"[AUDIT] Scanned {files_checked} source/data/test files ({json_checked} JSON validated).")
    return errors


def check_glbs(require_glbs: bool) -> list[str]:
    errors: list[str] = []
    present = 0
    v3_hero_ok = 0
    v3_hero_set = set(V3_HERO_GLBS)
    for rel in EXPECTED_GLBS:
        ap = os.path.join(ROOT, rel)
        if not os.path.isfile(ap):
            if require_glbs:
                errors.append(f"[GLB MISSING] {rel}")
            continue
        size = os.path.getsize(ap)
        with open(ap, "rb") as f:
            magic = f.read(4)
        min_bytes = 1024 if rel in v3_hero_set else 256
        if magic != b"glTF" or size < min_bytes:
            errors.append(f"[GLB CORRUPT] {rel} (magic={magic!r}, size={size})")
        else:
            present += 1
            if rel in v3_hero_set:
                v3_hero_ok += 1
    if require_glbs and v3_hero_ok < len(V3_HERO_GLBS):
        errors.append(f"[V3 HERO GLB INSUFFICIENT] Verified {v3_hero_ok}/{len(V3_HERO_GLBS)} V3.0 hero GLBs.")
    print(
        f"[AUDIT] GLB 3D Assets verified: {present}/{len(EXPECTED_GLBS)} valid binary glTF 2.0 files "
        f"(V3.0 Hero GLBs: {v3_hero_ok}/{len(V3_HERO_GLBS)})."
    )
    return errors


def check_chapters(require_assets: bool) -> list[str]:
    errors: list[str] = []
    present = 0
    for ch_id in EXPECTED_CHAPTERS:
        rel = os.path.join("data", "chapters", f"{ch_id}.json")
        ap = os.path.join(ROOT, rel)
        if not os.path.isfile(ap) or os.path.getsize(ap) < 64:
            if require_assets or ch_id == "ch00_thao_truong":
                errors.append(f"[CHAPTER MISSING/EMPTY] {rel}")
            continue
        try:
            with open(ap, "r", encoding="utf-8") as f:
                parsed = json.load(f)
            if not isinstance(parsed, dict) or parsed.get("chapter_id") != ch_id:
                errors.append(f"[CHAPTER INVALID] {rel}: chapter_id mismatch")
            else:
                present += 1
        except Exception as exc:
            errors.append(f"[CHAPTER JSON FAIL] {rel}: {exc}")
    print(f"[AUDIT] Campaign & Sandbox Chapters verified: {present}/{len(EXPECTED_CHAPTERS)} (including ch00_thao_truong).")
    return errors


def check_audio(require_audio: bool) -> list[str]:
    errors: list[str] = []
    audio_dir = os.path.join(ROOT, "assets", "audio")
    wavs = [f for f in os.listdir(audio_dir) if f.endswith(".wav")] if os.path.isdir(audio_dir) else []
    for fn in wavs:
        ap = os.path.join(audio_dir, fn)
        with open(ap, "rb") as f:
            hdr = f.read(4)
        if hdr != b"RIFF" or os.path.getsize(ap) < 128:
            errors.append(f"[AUDIO CORRUPT] assets/audio/{fn}")
    if require_audio and len(wavs) < 35:
        errors.append(f"[AUDIO INSUFFICIENT] Found {len(wavs)} WAVs, expected >= 35.")
    print(f"[AUDIT] WAV Studio DSP Audio files verified: {len(wavs)}.")
    return errors


def check_v2_hdris_and_pbr(require_assets: bool) -> list[str]:
    errors: list[str] = []
    hdri_ok = 0
    for rel in EXPECTED_HDRIS:
        ap = os.path.join(ROOT, rel)
        if not os.path.isfile(ap) or os.path.getsize(ap) < 1024:
            if require_assets:
                errors.append(f"[HDRI MISSING/CORRUPT] {rel}")
        else:
            hdri_ok += 1
    pbr_dir = os.path.join(ROOT, "assets", "textures", "pbr")
    pbr_pngs = [f for f in os.listdir(pbr_dir) if f.endswith(".png")] if os.path.isdir(pbr_dir) else []
    fol_dir = os.path.join(ROOT, "assets", "textures", "foliage")
    fol_pngs = [f for f in os.listdir(fol_dir) if f.endswith(".png")] if os.path.isdir(fol_dir) else []
    if require_assets and len(pbr_pngs) < 36:
        errors.append(f"[PBR INSUFFICIENT] Found {len(pbr_pngs)} PBR PNGs, expected >= 36.")
    if require_assets and len(fol_pngs) < 3:
        errors.append(f"[FOLIAGE INSUFFICIENT] Found {len(fol_pngs)} foliage alpha PNGs, expected >= 3.")
    print(f"[AUDIT] Poly Haven HDRIs: {hdri_ok}/{len(EXPECTED_HDRIS)}, PBR Maps: {len(pbr_pngs)}, Alpha Foliage Cards: {len(fol_pngs)}.")
    return errors


def main() -> int:
    require_assets = "--require-assets" in sys.argv
    errors = []
    errors.extend(check_emoji_and_json())
    errors.extend(check_glbs(require_assets))
    errors.extend(check_chapters(require_assets))
    errors.extend(check_audio(require_assets))
    errors.extend(check_v2_hdris_and_pbr(require_assets))
    if errors:
        for e in errors:
            print(e, file=sys.stderr)
        print(f"[FAIL] Static Audit failed with {len(errors)} error(s).", file=sys.stderr)
        return 1
    print("[PASS] Static Audit & 0-Emoji Gate PASSED (0 errors).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
