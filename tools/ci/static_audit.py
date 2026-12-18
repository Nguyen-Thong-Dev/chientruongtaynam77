#!/usr/bin/env python3
"""Multi-layer Static Audit, V3.0 Asset Gate & 0-Emoji Gate for Chien Truong Tay Nam 77-79."""

import json
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
EMOJI_RE = re.compile(r"[\U0001F300-\U0001FAFF\u2600-\u27BF\u2300-\u23FF\u25A0-\u25FF\uFE0F]")
SHA256_RE = re.compile(r"^[0-9a-fA-F]{64}$")
DLC_MAX_PACK_BYTES = 1932735283
SCAN_DIRS = ("core", "gameplay", "world", "ui", "scenes", "data", "tests")
EXTRA_DLC_AUDIT_FILES = (
    "tools/ci/build_dlc_packs.py",
    "tools/ci/update_dlc_manifest.py",
    "tools/audio/generate_hq_audio_dlc.py",
    "tools/audio/fetch_real_cc0_audio.py",
    "tools/audio/master_aaa_audio.py",
    "tools/pipeline/generate_hd_textures_pack.py",
    "docs/studio/AUDIO_LICENSES.md",
    "dlc_manifest.json",
    "data/dlc_catalog_seed.json",
    "assets/packs/pack_audio_hq/audio_hq_manifest.json",
    "assets/packs/pack_hd_textures/hd_textures_manifest.json",
    "assets/packs/pack_ch01_xa_mat/ch01_stage_b_manifest.json",
    "assets/shaders/film_grain_briefing.gdshader",
)
FORBIDDEN_DLC_EXTS = (
    ".gd",
    ".gdc",
    ".gde",
    ".gdshader",
    ".gdextension",
    ".cs",
    ".dylib",
    ".so",
    ".dll",
    ".exe",
    ".py",
    ".sh",
    ".ps1",
)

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
    "assets/models/env/indochina_stilt_house_enterable.glb",
    "assets/models/env/indochina_colonnade_enterable.glb",
    "assets/models/env/indochina_bunker_aframe_enterable.glb",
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


def _scan_text_file(fpath: str, errors: list[str]) -> bool:
    """Run 0-Emoji Gate (and JSON syntax check for .json). Returns True if JSON was parsed."""
    rel = os.path.relpath(fpath, ROOT).replace("\\", "/")
    with open(fpath, "r", encoding="utf-8") as f:
        content = f.read()
    for idx, line in enumerate(content.splitlines(), 1):
        found = EMOJI_RE.findall(line)
        if found:
            codes = ", ".join(f"U+{ord(c):04X}" for c in found)
            errors.append(f"[0-EMOJI FAIL] {rel}:{idx}: forbidden glyph(s) {codes}")
    if fpath.lower().endswith(".json"):
        try:
            json.loads(content)
        except Exception as exc:
            errors.append(f"[JSON FAIL] {rel}: {exc}")
        return True
    return False


def check_emoji_and_json() -> list[str]:
    errors: list[str] = []
    files_checked = 0
    json_checked = 0
    seen_paths: set[str] = set()
    for rel_dir in SCAN_DIRS:
        abs_dir = os.path.join(ROOT, rel_dir)
        if not os.path.isdir(abs_dir):
            continue
        for dp, _, fnames in os.walk(abs_dir):
            for fn in sorted(fnames):
                if not fn.endswith((".gd", ".json", ".gdshader", ".tscn")):
                    continue
                fpath = os.path.normcase(os.path.abspath(os.path.join(dp, fn)))
                if fpath in seen_paths:
                    continue
                seen_paths.add(fpath)
                files_checked += 1
                if _scan_text_file(fpath, errors):
                    json_checked += 1

    # Also include V3.5.0 Modular DLC scripts, manifests & seed catalog in 0-Emoji Gate + JSON check
    for rel in EXTRA_DLC_AUDIT_FILES:
        ap = os.path.join(ROOT, rel)
        if not os.path.isfile(ap):
            continue
        norm = os.path.normcase(os.path.abspath(ap))
        if norm in seen_paths:
            continue
        seen_paths.add(norm)
        files_checked += 1
        if _scan_text_file(ap, errors):
            json_checked += 1

    # Also include assets/packs/**/pack_meta.json in 0-Emoji Gate + JSON check
    packs_dir = os.path.join(ROOT, "assets", "packs")
    if os.path.isdir(packs_dir):
        for dp, _, fnames in os.walk(packs_dir):
            for fn in sorted(fnames):
                if fn != "pack_meta.json":
                    continue
                ap = os.path.join(dp, fn)
                norm = os.path.normcase(os.path.abspath(ap))
                if norm in seen_paths:
                    continue
                seen_paths.add(norm)
                files_checked += 1
                if _scan_text_file(ap, errors):
                    json_checked += 1

    # Also validate apps.json
    apps_path = os.path.join(ROOT, "apps.json")
    if os.path.isfile(apps_path):
        try:
            with open(apps_path, "r", encoding="utf-8") as f:
                json.load(f)
            json_checked += 1
        except Exception as exc:
            errors.append(f"[JSON FAIL] apps.json: {exc}")

    print(f"[AUDIT] Scanned {files_checked} source/data/test/DLC files ({json_checked} JSON validated).")
    return errors


def _validate_dlc_manifest_file(rel_path: str, errors: list[str]) -> int:
    ap = os.path.join(ROOT, rel_path)
    if not os.path.isfile(ap):
        errors.append(f"[DLC MANIFEST MISSING] {rel_path}")
        return 0
    try:
        with open(ap, "r", encoding="utf-8") as f:
            data = json.load(f)
    except Exception as exc:
        errors.append(f"[DLC MANIFEST JSON FAIL] {rel_path}: {exc}")
        return 0
    if not isinstance(data, dict):
        errors.append(f"[DLC MANIFEST INVALID] {rel_path}: root must be a JSON object")
        return 0

    m_ver = data.get("manifest_version")
    if not isinstance(m_ver, int) or isinstance(m_ver, bool) or m_ver < 1:
        errors.append(f"[DLC MANIFEST INVALID] {rel_path}: manifest_version must be integer >= 1")
    e_ver = data.get("engine_version")
    if not isinstance(e_ver, str) or not e_ver.strip():
        errors.append(f"[DLC MANIFEST INVALID] {rel_path}: engine_version must be a non-empty string")
    packs = data.get("packs")
    if not isinstance(packs, list):
        errors.append(f"[DLC MANIFEST INVALID] {rel_path}: packs must be a JSON array")
        return 0

    for idx, pack in enumerate(packs):
        if not isinstance(pack, dict):
            errors.append(f"[DLC MANIFEST INVALID] {rel_path}: packs[{idx}] must be an object")
            continue
        pid = pack.get("id")
        if not isinstance(pid, str) or not pid.strip():
            errors.append(f"[DLC MANIFEST INVALID] {rel_path}: packs[{idx}].id must be a non-empty string")
            continue
        if not bool(pack.get("coming_soon", False)):
            sha = pack.get("sha256")
            if not isinstance(sha, str) or not SHA256_RE.match(sha.strip()):
                errors.append(f"[DLC MANIFEST INVALID] {rel_path}: pack '{pid}' has invalid 64-hex sha256")
            sz = pack.get("size_bytes")
            if not isinstance(sz, int) or isinstance(sz, bool) or not (0 < sz < DLC_MAX_PACK_BYTES):
                errors.append(
                    f"[DLC MANIFEST INVALID] {rel_path}: pack '{pid}' size_bytes must satisfy 0 < size_bytes < {DLC_MAX_PACK_BYTES}"
                )
    return len(packs)


def check_v35_dlc_structure() -> list[str]:
    errors: list[str] = []

    # 1. Verify export_presets.cfg excludes assets/packs/* on both [preset.0] and [preset.1]
    presets_path = os.path.join(ROOT, "export_presets.cfg")
    required_presets = ("preset.0", "preset.1")
    preset_excludes: dict[str, str] = {}
    if not os.path.isfile(presets_path):
        errors.append("[DLC EXPORT FAIL] export_presets.cfg is missing")
    else:
        current_section = ""
        with open(presets_path, "r", encoding="utf-8") as f:
            for raw_line in f:
                line = raw_line.strip()
                if line.startswith("[") and line.endswith("]"):
                    current_section = line[1:-1].strip()
                    continue
                if current_section in required_presets and line.startswith("exclude_filter="):
                    val = line.split("=", 1)[1].strip()
                    if len(val) >= 2 and val[0] == '"' and val[-1] == '"':
                        val = val[1:-1]
                    preset_excludes[current_section] = val
        for sec in required_presets:
            if sec not in preset_excludes:
                errors.append(f"[DLC EXPORT FAIL] export_presets.cfg [{sec}] missing exclude_filter")
                continue
            tokens = [t.strip() for t in preset_excludes[sec].split(",") if t.strip()]
            if "assets/packs/*" not in tokens:
                errors.append(f"[DLC EXPORT FAIL] export_presets.cfg [{sec}] exclude_filter missing 'assets/packs/*'")

    # 2. Asset-Only Gate & 3. pack_meta.json validation under assets/packs/
    packs_root = os.path.join(ROOT, "assets", "packs")
    meta_count = 0
    if os.path.isdir(packs_root):
        for dp, _, fnames in os.walk(packs_root):
            for fn in sorted(fnames):
                ap = os.path.join(dp, fn)
                rel = os.path.relpath(ap, ROOT).replace("\\", "/")
                fn_lower = fn.lower()
                if any(fn_lower.endswith(ext) for ext in FORBIDDEN_DLC_EXTS):
                    errors.append(f"[DLC ASSET-ONLY FAIL] Forbidden code/binary file inside assets/packs/: {rel}")
                    continue
                if fn == "pack_meta.json":
                    rel_from_packs = os.path.relpath(ap, packs_root).replace("\\", "/")
                    parts = rel_from_packs.split("/")
                    if len(parts) != 2 or not parts[0]:
                        errors.append(f"[DLC META INVALID] {rel}: must reside directly at assets/packs/<pack_id>/pack_meta.json")
                        continue
                    pack_dir_id = parts[0]
                    try:
                        with open(ap, "r", encoding="utf-8") as f:
                            meta = json.load(f)
                        if not isinstance(meta, dict):
                            errors.append(f"[DLC META INVALID] {rel}: root must be a JSON object")
                        elif meta.get("id") != pack_dir_id:
                            errors.append(f"[DLC META INVALID] {rel}: id '{meta.get('id')}' != folder '{pack_dir_id}'")
                        else:
                            meta_count += 1
                    except Exception as exc:
                        errors.append(f"[DLC META JSON FAIL] {rel}: {exc}")

    # 4. Validate dlc_manifest.json and data/dlc_catalog_seed.json
    manifest_packs = _validate_dlc_manifest_file("dlc_manifest.json", errors)
    seed_packs = _validate_dlc_manifest_file("data/dlc_catalog_seed.json", errors)

    print(
        f"[AUDIT] V3.5.0 Modular DLC Gate: presets checked={len(preset_excludes)}/2, "
        f"pack_meta.json={meta_count}, manifest packs={manifest_packs}, seed packs={seed_packs}."
    )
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
    if require_audio and len(wavs) < 109:
        errors.append(f"[AUDIO INSUFFICIENT] Found {len(wavs)} WAVs, expected >= 109.")
    print(f"[AUDIT] Base IPA Real-Recording WAV Audio files verified: {len(wavs)}.")
    return errors


def check_v37_hq_audio_pack(require_assets: bool) -> list[str]:
    errors: list[str] = []
    pack_dir = os.path.join(ROOT, "assets", "packs", "pack_audio_hq")
    pack_dir_abs = os.path.abspath(pack_dir)
    meta_path = os.path.join(pack_dir, "pack_meta.json")
    manifest_path = os.path.join(pack_dir, "audio_hq_manifest.json")
    licenses_path = os.path.join(ROOT, "docs", "studio", "AUDIO_LICENSES.md")

    if not os.path.isfile(licenses_path) or os.path.getsize(licenses_path) < 512:
        errors.append("[AUDIO LICENSES MISSING] docs/studio/AUDIO_LICENSES.md is missing or empty")

    vo_dir = os.path.join(pack_dir, "vo")
    zero_tts_ok = True
    if os.path.isdir(vo_dir):
        vo_audio_files = []
        for dp, _, fnames in os.walk(vo_dir):
            for fn in fnames:
                if fn.lower().endswith((".wav", ".ogg", ".mp3")):
                    vo_audio_files.append(os.path.relpath(os.path.join(dp, fn), ROOT).replace("\\", "/"))
        zero_tts_ok = False
        errors.append(
            f"[HQ AUDIO ZERO-TTS FAIL] Legacy TTS directory assets/packs/pack_audio_hq/vo/ must not exist (audio_files={len(vo_audio_files)})"
        )

    meta_ver_display = "2.x"
    if not os.path.isfile(meta_path):
        errors.append("[HQ AUDIO PACK MISSING] assets/packs/pack_audio_hq/pack_meta.json")
    else:
        try:
            with open(meta_path, "r", encoding="utf-8") as f:
                meta = json.load(f)
            if not isinstance(meta, dict) or meta.get("id") != "pack_audio_hq":
                errors.append("[HQ AUDIO META INVALID] assets/packs/pack_audio_hq/pack_meta.json: id must be 'pack_audio_hq'")
            else:
                raw_ver = str(meta.get("version", "")).strip()
                semver_m = re.match(r"^(\d+)\.(\d+)\.(\d+)$", raw_ver)
                if not semver_m or int(semver_m.group(1)) < 2:
                    errors.append(
                        f"[HQ AUDIO META INVALID] assets/packs/pack_audio_hq/pack_meta.json: version={raw_ver!r}, expected semver >= 2.0.0"
                    )
                else:
                    meta_ver_display = raw_ver
        except Exception as exc:
            errors.append(f"[HQ AUDIO META JSON FAIL] assets/packs/pack_audio_hq/pack_meta.json: {exc}")

    manifest_refs: list[tuple[str, str]] = []
    if not os.path.isfile(manifest_path):
        errors.append("[HQ AUDIO MANIFEST MISSING] assets/packs/pack_audio_hq/audio_hq_manifest.json")
    else:
        try:
            with open(manifest_path, "r", encoding="utf-8") as f:
                manifest = json.load(f)
        except Exception as exc:
            errors.append(f"[HQ AUDIO MANIFEST JSON FAIL] assets/packs/pack_audio_hq/audio_hq_manifest.json: {exc}")
            manifest = None

        if isinstance(manifest, dict):
            if manifest.get("pack_id") != "pack_audio_hq":
                errors.append(
                    f"[HQ AUDIO MANIFEST INVALID] pack_id={manifest.get('pack_id')!r}, expected 'pack_audio_hq'"
                )
            if manifest.get("sample_rate_hz") != 44100:
                errors.append(
                    f"[HQ AUDIO MANIFEST INVALID] sample_rate_hz={manifest.get('sample_rate_hz')!r}, expected 44100"
                )
            fmt_ver = manifest.get("format_version")
            if not isinstance(fmt_ver, int) or isinstance(fmt_ver, bool) or fmt_ver < 2:
                errors.append(
                    f"[HQ AUDIO MANIFEST INVALID] format_version={fmt_ver!r}, expected integer >= 2"
                )
            if manifest.get("tts_vo_enabled") is not False:
                errors.append(
                    f"[HQ AUDIO MANIFEST INVALID] tts_vo_enabled={manifest.get('tts_vo_enabled')!r}, expected false (Zero-TTS Gate)"
                )
            if manifest.get("source_type") != "real_recordings_mastered":
                errors.append(
                    f"[HQ AUDIO MANIFEST INVALID] source_type={manifest.get('source_type')!r}, expected 'real_recordings_mastered'"
                )

            def _collect_str_list(section: str, raw_list: object) -> None:
                if not isinstance(raw_list, list):
                    errors.append(f"[HQ AUDIO MANIFEST INVALID] {section} must be a list of relative paths")
                    return
                for item in raw_list:
                    if not isinstance(item, str) or not item.strip():
                        errors.append(f"[HQ AUDIO MANIFEST INVALID] {section} contains empty/non-string path")
                    else:
                        manifest_refs.append((section, item.strip()))

            for map_str_sec in ("sfx_overrides", "ambience_loops"):
                sec_val = manifest.get(map_str_sec)
                if not isinstance(sec_val, dict) or len(sec_val) == 0:
                    errors.append(f"[HQ AUDIO MANIFEST INVALID] missing or empty object '{map_str_sec}'")
                else:
                    for k, v in sec_val.items():
                        if not isinstance(v, str) or not v.strip():
                            errors.append(f"[HQ AUDIO MANIFEST INVALID] {map_str_sec}[{k!r}] must be non-empty string")
                        else:
                            manifest_refs.append((f"{map_str_sec}.{k}", v.strip()))

            variants_val = manifest.get("variants")
            if not isinstance(variants_val, dict) or len(variants_val) == 0:
                errors.append("[HQ AUDIO MANIFEST INVALID] missing or empty object 'variants'")
            else:
                for k, v in variants_val.items():
                    _collect_str_list(f"variants.{k}", v)

            for opt_vo_sec in ("radio_vo_by_id", "battle_chatter_by_category"):
                sec_val = manifest.get(opt_vo_sec)
                if not isinstance(sec_val, dict):
                    errors.append(f"[HQ AUDIO MANIFEST INVALID] '{opt_vo_sec}' must be a JSON object")
                elif len(sec_val) > 0:
                    errors.append(f"[HQ AUDIO ZERO-TTS FAIL] '{opt_vo_sec}' must be empty in pack_audio_hq v2.0.0")
        elif manifest is not None:
            errors.append("[HQ AUDIO MANIFEST INVALID] audio_hq_manifest.json root must be a JSON object")

    unique_refs: set[str] = set()
    missing_reported: set[str] = set()
    for sec_label, rel_p in manifest_refs:
        norm_rel = rel_p.replace("\\", "/").lstrip("/")
        unique_refs.add(norm_rel)
        target_abs = os.path.abspath(os.path.join(pack_dir_abs, norm_rel))
        try:
            in_pack = os.path.commonpath([pack_dir_abs, target_abs]) == pack_dir_abs
        except ValueError:
            in_pack = False
        if not in_pack or not os.path.isfile(target_abs):
            if norm_rel not in missing_reported:
                missing_reported.add(norm_rel)
                errors.append(
                    f"[HQ AUDIO REF MISSING] {sec_label} -> assets/packs/pack_audio_hq/{norm_rel}"
                )

    hq_wavs = 0
    hq_oggs = 0
    if os.path.isdir(pack_dir):
        for dp, _, fnames in os.walk(pack_dir):
            for fn in sorted(fnames):
                ap = os.path.join(dp, fn)
                rel = os.path.relpath(ap, ROOT).replace("\\", "/")
                low = fn.lower()
                if low.endswith(".wav"):
                    with open(ap, "rb") as f:
                        hdr = f.read(4)
                    if hdr != b"RIFF" or os.path.getsize(ap) < 128:
                        errors.append(f"[HQ AUDIO WAV CORRUPT] {rel}")
                    else:
                        hq_wavs += 1
                elif low.endswith(".ogg"):
                    with open(ap, "rb") as f:
                        hdr = f.read(4)
                    if hdr != b"OggS" or os.path.getsize(ap) < 128:
                        errors.append(f"[HQ AUDIO OGG CORRUPT] {rel}")
                    else:
                        hq_oggs += 1

    if require_assets and hq_wavs < 240:
        errors.append(f"[HQ AUDIO WAV INSUFFICIENT] Found {hq_wavs} HQ WAVs in pack_audio_hq, expected >= 240.")
    if require_assets and hq_oggs < 10:
        errors.append(f"[HQ AUDIO OGG INSUFFICIENT] Found {hq_oggs} HQ OGGs in pack_audio_hq, expected >= 10.")

    print(
        f"[AUDIT] V3.10.x HQ Audio DLC Pack (pack_audio_hq v{meta_ver_display}): HQ WAVs={hq_wavs}, "
        f"HQ OGGs={hq_oggs}, manifest refs verified={len(unique_refs)}, zero_tts={zero_tts_ok}."
    )
    return errors


def check_v39_hd_textures_pack(require_assets: bool) -> list[str]:
    errors: list[str] = []
    pack_dir = os.path.join(ROOT, "assets", "packs", "pack_hd_textures")
    pack_dir_abs = os.path.abspath(pack_dir)
    meta_path = os.path.join(pack_dir, "pack_meta.json")
    manifest_path = os.path.join(pack_dir, "hd_textures_manifest.json")
    probe_path = os.path.join(pack_dir, "pbr", "hd_probe_albedo.png")

    if not os.path.isfile(meta_path):
        errors.append("[HD TEXTURES PACK MISSING] assets/packs/pack_hd_textures/pack_meta.json")
    else:
        try:
            with open(meta_path, "r", encoding="utf-8") as f:
                meta = json.load(f)
            if not isinstance(meta, dict) or meta.get("id") != "pack_hd_textures":
                errors.append("[HD TEXTURES META INVALID] assets/packs/pack_hd_textures/pack_meta.json: id must be 'pack_hd_textures'")
        except Exception as exc:
            errors.append(f"[HD TEXTURES META JSON FAIL] assets/packs/pack_hd_textures/pack_meta.json: {exc}")

    probe_ok = os.path.isfile(probe_path) and os.path.getsize(probe_path) > 64
    if not probe_ok:
        errors.append("[HD TEXTURES PROBE MISSING] assets/packs/pack_hd_textures/pbr/hd_probe_albedo.png (required for Wave 7 backward compatibility)")

    tex_verified = 0
    hdri_verified = 0
    if not os.path.isfile(manifest_path):
        errors.append("[HD TEXTURES MANIFEST MISSING] assets/packs/pack_hd_textures/hd_textures_manifest.json")
    else:
        try:
            with open(manifest_path, "r", encoding="utf-8") as f:
                manifest = json.load(f)
        except Exception as exc:
            errors.append(f"[HD TEXTURES MANIFEST JSON FAIL] assets/packs/pack_hd_textures/hd_textures_manifest.json: {exc}")
            manifest = None

        if isinstance(manifest, dict):
            if manifest.get("pack_id") != "pack_hd_textures":
                errors.append(
                    f"[HD TEXTURES MANIFEST INVALID] pack_id={manifest.get('pack_id')!r}, expected 'pack_hd_textures'"
                )
            pbr_set_count = int(manifest.get("pbr_set_count", 0) or 0)
            hdri_count = int(manifest.get("hdri_count", 0) or 0)
            if pbr_set_count < 7:
                errors.append(f"[HD TEXTURES MANIFEST INVALID] pbr_set_count={pbr_set_count}, expected >= 7")
            if hdri_count < 5:
                errors.append(f"[HD TEXTURES MANIFEST INVALID] hdri_count={hdri_count}, expected >= 5")

            textures = manifest.get("textures")
            if not isinstance(textures, list) or len(textures) < 21:
                errors.append(f"[HD TEXTURES MANIFEST INVALID] textures list must have >= 21 entries (7 PBR sets x 3 maps)")
            else:
                for idx, entry in enumerate(textures):
                    if not isinstance(entry, dict) or not isinstance(entry.get("path"), str) or not entry["path"].strip():
                        errors.append(f"[HD TEXTURES MANIFEST INVALID] textures[{idx}] missing valid 'path'")
                        continue
                    rel_p = entry["path"].strip().replace("\\", "/").lstrip("/")
                    target_abs = os.path.abspath(os.path.join(pack_dir_abs, rel_p))
                    try:
                        in_pack = os.path.commonpath([pack_dir_abs, target_abs]) == pack_dir_abs
                    except ValueError:
                        in_pack = False
                    if not in_pack or not os.path.isfile(target_abs) or os.path.getsize(target_abs) < 1024:
                        if require_assets:
                            errors.append(f"[HD TEXTURES FILE MISSING/EMPTY] assets/packs/pack_hd_textures/{rel_p}")
                        continue
                    with open(target_abs, "rb") as tf:
                        hdr = tf.read(8)
                    low = rel_p.lower()
                    if low.endswith(".jpg") or low.endswith(".jpeg"):
                        if not hdr.startswith(b"\xff\xd8"):
                            errors.append(f"[HD TEXTURES CORRUPT JPG] assets/packs/pack_hd_textures/{rel_p}")
                            continue
                    elif low.endswith(".png"):
                        if not hdr.startswith(b"\x89PNG\r\n\x1a\n"):
                            errors.append(f"[HD TEXTURES CORRUPT PNG] assets/packs/pack_hd_textures/{rel_p}")
                            continue
                    tex_verified += 1

            hdris = manifest.get("hdris")
            if not isinstance(hdris, list) or len(hdris) < 5:
                errors.append(f"[HD TEXTURES MANIFEST INVALID] hdris list must have >= 5 entries")
            else:
                for idx, entry in enumerate(hdris):
                    if not isinstance(entry, dict) or not isinstance(entry.get("path"), str) or not entry["path"].strip():
                        errors.append(f"[HD TEXTURES MANIFEST INVALID] hdris[{idx}] missing valid 'path'")
                        continue
                    rel_p = entry["path"].strip().replace("\\", "/").lstrip("/")
                    target_abs = os.path.abspath(os.path.join(pack_dir_abs, rel_p))
                    try:
                        in_pack = os.path.commonpath([pack_dir_abs, target_abs]) == pack_dir_abs
                    except ValueError:
                        in_pack = False
                    if not in_pack or not os.path.isfile(target_abs) or os.path.getsize(target_abs) < 1024:
                        if require_assets:
                            errors.append(f"[HD HDRI FILE MISSING/EMPTY] assets/packs/pack_hd_textures/{rel_p}")
                        continue
                    with open(target_abs, "rb") as hf:
                        hdr = hf.read(16)
                    if not (hdr.startswith(b"#?RADIANCE") or hdr.startswith(b"#?RGBE")):
                        errors.append(f"[HD HDRI CORRUPT] assets/packs/pack_hd_textures/{rel_p}")
                        continue
                    hdri_verified += 1
        elif manifest is not None:
            errors.append("[HD TEXTURES MANIFEST INVALID] hd_textures_manifest.json root must be a JSON object")

    print(
        f"[AUDIT] V3.9.0 HD Textures DLC Pack (pack_hd_textures): 2K PBR maps={tex_verified}, "
        f"2K HDRIs={hdri_verified}, Wave7 probe preserved={probe_ok}."
    )
    return errors


def _read_jpeg_dimensions(data: bytes) -> tuple[int, int]:
    """Parse baseline/progressive JPEG SOF marker dimensions using pure stdlib."""
    if len(data) < 4 or not data.startswith(b"\xff\xd8"):
        return (0, 0)
    idx = 2
    n = len(data)
    while idx < n - 9:
        if data[idx] != 0xFF:
            idx += 1
            continue
        while idx < n and data[idx] == 0xFF:
            idx += 1
        if idx >= n:
            break
        marker = data[idx]
        idx += 1
        if marker in (0xD8, 0xD9, 0x01) or (0xD0 <= marker <= 0xD7):
            if marker == 0xD9:
                break
            continue
        if marker == 0xDA:
            break
        if idx + 2 > n:
            break
        seg_len = int.from_bytes(data[idx : idx + 2], "big")
        if seg_len < 2 or idx + seg_len > n:
            break
        if marker in (0xC0, 0xC1, 0xC2, 0xC3, 0xC5, 0xC6, 0xC7, 0xC9, 0xCA, 0xCB, 0xCD, 0xCE, 0xCF):
            if idx + 7 <= n:
                height = int.from_bytes(data[idx + 3 : idx + 5], "big")
                width = int.from_bytes(data[idx + 5 : idx + 7], "big")
                return (width, height)
        idx += seg_len
    return (0, 0)


def check_v40_ch01_stage_b_pack(require_assets: bool) -> list[str]:
    errors: list[str] = []
    pack_dir = os.path.join(ROOT, "assets", "packs", "pack_ch01_xa_mat")
    pack_dir_abs = os.path.abspath(pack_dir)
    meta_path = os.path.join(pack_dir, "pack_meta.json")
    manifest_path = os.path.join(pack_dir, "ch01_stage_b_manifest.json")
    override_path = os.path.join(pack_dir, "chapter_override.json")

    expected_glbs = (
        "models/flagpole_xamat_1977.glb",
        "models/border_gate_1977.glb",
        "models/border_milestone_1977.glb",
        "models/truck_cargo_1977_static.glb",
        "models/xamat_microprops_atlas.glb",
        "models/prop_medic_notebook.glb",
    )
    expected_plates = (
        "plates/m01_plate_01_border_dusk.jpg",
        "plates/m01_plate_02_outpost_siege.jpg",
        "plates/m01_plate_03_convoy_mobilize.jpg",
        "plates/prologue_plate_01_phu_quoc.jpg",
        "plates/prologue_plate_02_lang_xop.jpg",
        "plates/prologue_plate_03_an_giang.jpg",
    )

    wave7_guard_ok = not os.path.exists(override_path)
    if not wave7_guard_ok:
        errors.append(
            "[STAGE B WAVE7 GUARD FAIL] assets/packs/pack_ch01_xa_mat/chapter_override.json must NOT exist on disk"
        )

    # Strict Asset-Only Gate inside assets/packs/pack_ch01_xa_mat/
    forbidden_exts = FORBIDDEN_DLC_EXTS + (".gdshaderinc",)
    if os.path.isdir(pack_dir):
        for dp, _, fnames in os.walk(pack_dir):
            for fn in sorted(fnames):
                low = fn.lower()
                if any(low.endswith(ext) for ext in forbidden_exts):
                    rel = os.path.relpath(os.path.join(dp, fn), ROOT).replace("\\", "/")
                    errors.append(f"[STAGE B ASSET-ONLY FAIL] Forbidden script/shader/binary inside pack_ch01_xa_mat: {rel}")
    elif require_assets:
        errors.append("[STAGE B PACK MISSING] assets/packs/pack_ch01_xa_mat/ directory is missing")

    # Validate pack_meta.json (0-Emoji Gate + schema)
    if not os.path.isfile(meta_path):
        errors.append("[STAGE B META MISSING] assets/packs/pack_ch01_xa_mat/pack_meta.json")
    else:
        try:
            with open(meta_path, "r", encoding="utf-8") as f:
                raw_meta = f.read()
            if EMOJI_RE.search(raw_meta):
                errors.append("[STAGE B 0-EMOJI FAIL] assets/packs/pack_ch01_xa_mat/pack_meta.json contains forbidden emoji")
            meta = json.loads(raw_meta)
            if not isinstance(meta, dict):
                errors.append("[STAGE B META INVALID] pack_meta.json root must be a JSON object")
            else:
                if meta.get("id") != "pack_ch01_xa_mat":
                    errors.append(f"[STAGE B META INVALID] pack_meta.json id={meta.get('id')!r}, expected 'pack_ch01_xa_mat'")
                if meta.get("category") != "chapter":
                    errors.append(f"[STAGE B META INVALID] pack_meta.json category={meta.get('category')!r}, expected 'chapter'")
        except Exception as exc:
            errors.append(f"[STAGE B META JSON FAIL] assets/packs/pack_ch01_xa_mat/pack_meta.json: {exc}")

    # Validate ch01_stage_b_manifest.json
    dem_rel = "dem/ch01_xa_mat_dem.json"
    az_rad = 0.0
    if not os.path.isfile(manifest_path):
        errors.append("[STAGE B MANIFEST MISSING] assets/packs/pack_ch01_xa_mat/ch01_stage_b_manifest.json")
    else:
        try:
            with open(manifest_path, "r", encoding="utf-8") as f:
                raw_mf = f.read()
            if EMOJI_RE.search(raw_mf):
                errors.append("[STAGE B 0-EMOJI FAIL] assets/packs/pack_ch01_xa_mat/ch01_stage_b_manifest.json contains forbidden emoji")
            mf = json.loads(raw_mf)
        except Exception as exc:
            errors.append(f"[STAGE B MANIFEST JSON FAIL] assets/packs/pack_ch01_xa_mat/ch01_stage_b_manifest.json: {exc}")
            mf = None

        if isinstance(mf, dict):
            if mf.get("pack_id") != "pack_ch01_xa_mat":
                errors.append(f"[STAGE B MANIFEST INVALID] pack_id={mf.get('pack_id')!r}, expected 'pack_ch01_xa_mat'")
            if mf.get("chapter_id") != "ch01_xa_mat_1977":
                errors.append(f"[STAGE B MANIFEST INVALID] chapter_id={mf.get('chapter_id')!r}, expected 'ch01_xa_mat_1977'")
            fmt_ver = mf.get("format_version")
            if not isinstance(fmt_ver, int) or isinstance(fmt_ver, bool) or fmt_ver < 1:
                errors.append(f"[STAGE B MANIFEST INVALID] format_version={fmt_ver!r}, expected integer >= 1")
            raw_dem = mf.get("dem_path")
            if not isinstance(raw_dem, str) or not raw_dem.strip():
                errors.append("[STAGE B MANIFEST INVALID] missing non-empty 'dem_path'")
            else:
                dem_rel = raw_dem.strip().replace("\\", "/").lstrip("/")

            mf_models = mf.get("models")
            if not isinstance(mf_models, list) or len(mf_models) < 6:
                errors.append(f"[STAGE B MANIFEST INVALID] models must list >= 6 GLBs (got {len(mf_models) if isinstance(mf_models, list) else type(mf_models).__name__})")

            mf_plates = mf.get("plates")
            if not isinstance(mf_plates, list) or len(mf_plates) < 6:
                errors.append(f"[STAGE B MANIFEST INVALID] plates must list >= 6 2.5D art plates (got {len(mf_plates) if isinstance(mf_plates, list) else type(mf_plates).__name__})")

            landmark = mf.get("horizon_landmark")
            if not isinstance(landmark, dict):
                errors.append("[STAGE B MANIFEST INVALID] missing 'horizon_landmark' object")
            else:
                raw_az = landmark.get("azimuth_rad")
                try:
                    az_rad = float(raw_az)
                except (TypeError, ValueError):
                    az_rad = -999.0
                if abs(az_rad - 2.155) >= 0.05:
                    errors.append(
                        f"[STAGE B MANIFEST INVALID] horizon_landmark.azimuth_rad={raw_az!r}, expected ~2.155 rad (123.44 deg SE)"
                    )
        elif mf is not None:
            errors.append("[STAGE B MANIFEST INVALID] ch01_stage_b_manifest.json root must be a JSON object")

    # Validate all 6 GLBs (binary glTF magic header)
    glb_ok = 0
    for rel_glb in expected_glbs:
        ap = os.path.abspath(os.path.join(pack_dir_abs, rel_glb))
        if not os.path.isfile(ap):
            if require_assets:
                errors.append(f"[STAGE B GLB MISSING] assets/packs/pack_ch01_xa_mat/{rel_glb}")
            continue
        size = os.path.getsize(ap)
        with open(ap, "rb") as gf:
            magic = gf.read(4)
        if magic != b"glTF" or size < 256:
            errors.append(f"[STAGE B GLB CORRUPT] assets/packs/pack_ch01_xa_mat/{rel_glb} (magic={magic!r}, size={size})")
        else:
            glb_ok += 1

    # Validate all 6 1920x1080 JPG plates (0xFF 0xD8 JPEG magic + 1920x1080 dimensions)
    plate_ok = 0
    for rel_plate in expected_plates:
        ap = os.path.abspath(os.path.join(pack_dir_abs, rel_plate))
        if not os.path.isfile(ap):
            if require_assets:
                errors.append(f"[STAGE B PLATE MISSING] assets/packs/pack_ch01_xa_mat/{rel_plate}")
            continue
        with open(ap, "rb") as pf:
            raw_jpg = pf.read()
        if len(raw_jpg) < 1024 or not raw_jpg.startswith(b"\xff\xd8"):
            errors.append(f"[STAGE B PLATE CORRUPT] assets/packs/pack_ch01_xa_mat/{rel_plate} (invalid JPEG magic/size)")
            continue
        w, h = _read_jpeg_dimensions(raw_jpg)
        if w != 1920 or h != 1080:
            errors.append(
                f"[STAGE B PLATE DIM INVALID] assets/packs/pack_ch01_xa_mat/{rel_plate} ({w}x{h}, expected 1920x1080)"
            )
            continue
        plate_ok += 1

    # Validate dem/ch01_xa_mat_dem.json
    dem_cols = 0
    dem_rows = 0
    dem_abs = os.path.abspath(os.path.join(pack_dir_abs, dem_rel))
    try:
        dem_in_pack = os.path.commonpath([pack_dir_abs, dem_abs]) == pack_dir_abs
    except ValueError:
        dem_in_pack = False
    if not dem_in_pack or not os.path.isfile(dem_abs):
        if require_assets:
            errors.append(f"[STAGE B DEM MISSING] assets/packs/pack_ch01_xa_mat/{dem_rel}")
    else:
        try:
            with open(dem_abs, "r", encoding="utf-8") as df:
                dem_data = json.load(df)
            if not isinstance(dem_data, dict):
                errors.append(f"[STAGE B DEM INVALID] {dem_rel}: root must be a JSON object")
            else:
                dem_cols = int(dem_data.get("cols", 0) or 0)
                dem_rows = int(dem_data.get("rows", 0) or 0)
                heights = dem_data.get("heights")
                if dem_cols < 2 or dem_rows < 2 or not isinstance(heights, list) or len(heights) != dem_cols * dem_rows:
                    errors.append(
                        f"[STAGE B DEM INVALID] {dem_rel}: invalid grid {dem_cols}x{dem_rows} (heights={len(heights) if isinstance(heights, list) else 'missing'})"
                    )
        except Exception as exc:
            errors.append(f"[STAGE B DEM JSON FAIL] assets/packs/pack_ch01_xa_mat/{dem_rel}: {exc}")

    print(
        f"[AUDIT] V4.0.0 Stage B Ch01 Pack (pack_ch01_xa_mat): GLBs={glb_ok}/6, plates={plate_ok}/6 (1920x1080), "
        f"dem_grid={dem_cols}x{dem_rows}, azimuth_rad={az_rad:.3f}, wave7_guard={wave7_guard_ok}."
    )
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
    errors.extend(check_v35_dlc_structure())
    errors.extend(check_v37_hq_audio_pack(require_assets))
    errors.extend(check_v39_hd_textures_pack(require_assets))
    errors.extend(check_v40_ch01_stage_b_pack(require_assets))
    if errors:
        for e in errors:
            print(e, file=sys.stderr)
        print(f"[FAIL] Static Audit failed with {len(errors)} error(s).", file=sys.stderr)
        return 1
    print("[PASS] Static Audit & 0-Emoji Gate PASSED (0 errors).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
