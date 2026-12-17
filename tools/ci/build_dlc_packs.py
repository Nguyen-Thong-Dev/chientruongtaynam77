#!/usr/bin/env python3
"""Build and audit modular Asset-Only Godot 4.x DLC .pck packs.

Supports real ``godot --headless --export-pack`` builds for ``ios`` (ASTC VRAM
baked) and ``windows`` targets, plus ``--dry-run`` validation without Godot.
Uses Python 3 standard library only (zero external dependencies).
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import signal
import struct
import subprocess
import sys
from pathlib import Path
from typing import Any, BinaryIO

DEFAULT_REPO = "Nguyen-Thong-Dev/chientruongtaynam77"
DEFAULT_ENGINE_VERSION = "4.7.2"
DEFAULT_OUT_DIR = "build/dlc"
DEFAULT_TIMEOUT_SEC = 600

# 1.8 GiB hard cap (safely below GitHub Releases 2 GiB per-asset limit).
MAX_PCK_BYTES = 1_932_735_283
HASH_CHUNK_BYTES = 1024 * 1024  # 1 MiB

PCK_MAGIC = b"GDPC"
PACK_DIR_ENCRYPTED = 1 << 0
SUPPORTED_PCK_VERSIONS = (2, 3, 4)

TEMP_PRESET_NAME = "__DLC_PACK_EXPORT__"

PACK_ID_RE = re.compile(r"^[a-z0-9_]+$")
PRESET_SECTION_RE = re.compile(r"^\[preset\.(\d+)\]\s*$", re.MULTILINE)
EMOJI_RE = re.compile(r"[\U0001F300-\U0001FAFF\u2600-\u27BF\u2300-\u23FF\u25A0-\u25FF\uFE0F]")

VALID_CATEGORIES = frozenset({"graphics", "chapter", "audio"})

# Strict Asset-Only Gate: reject any code, shader, or native binary extension.
FORBIDDEN_EXTENSIONS = frozenset({
    ".gd",
    ".gdc",
    ".gde",
    ".gdshader",
    ".gdextension",
    ".cs",
    ".dylib",
    ".framework",
    ".so",
    ".dll",
    ".exe",
    ".py",
    ".sh",
    ".ps1",
})

# Additional binary PCK audit extensions (includes shader includes).
PCK_FORBIDDEN_EXTENSIONS = FORBIDDEN_EXTENSIONS | frozenset({".gdshaderinc"})

PACK_INCLUDE_EXTENSIONS = (
    "*.json",
    "*.glb",
    "*.wav",
    "*.ogg",
    "*.png",
    "*.jpg",
    "*.jpeg",
    "*.hdr",
    "*.exr",
    "*.tres",
)

IGNORED_EXPORT_SUFFIXES = (".import", ".uid")


def parse_repo_slug(repo_slug: str) -> str:
    cleaned = repo_slug.strip().strip("/")
    parts = cleaned.split("/")
    if len(parts) != 2 or not parts[0] or not parts[1]:
        raise ValueError(f"Invalid repository slug '{repo_slug}'. Expected 'owner/repo'.")
    return f"{parts[0]}/{parts[1]}"


def normalize_pck_path(raw_path: str) -> str:
    cleaned = raw_path.replace("\\", "/").strip()
    if cleaned.startswith("res://"):
        cleaned = cleaned[len("res://"):]
    while cleaned.startswith("./"):
        cleaned = cleaned[2:]
    return cleaned.lstrip("/")


def has_forbidden_extension(rel_path: str, forbidden: frozenset[str] = FORBIDDEN_EXTENSIONS) -> str | None:
    norm = rel_path.replace("\\", "/")
    parts = norm.split("/")
    for part in parts[:-1]:
        if part.lower().endswith(".framework"):
            return ".framework"
    lower_name = parts[-1].lower()
    _, ext = os.path.splitext(lower_name)
    if ext in forbidden:
        return ext
    return None


def find_emojis(text: str) -> list[str]:
    found = EMOJI_RE.findall(text)
    if not found:
        return []
    return sorted({f"U+{ord(ch):04X}" for ch in found})


def validate_pack_meta(pack_dir: Path) -> dict[str, Any]:
    pack_id = pack_dir.name
    if not PACK_ID_RE.fullmatch(pack_id):
        raise ValueError(
            f"Invalid pack directory name '{pack_id}': must match {PACK_ID_RE.pattern}."
        )
    meta_path = pack_dir / "pack_meta.json"
    if not meta_path.is_file():
        raise ValueError(f"Missing pack_meta.json in {pack_dir}")

    raw_text = meta_path.read_text(encoding="utf-8")
    emojis = find_emojis(raw_text)
    if emojis:
        raise ValueError(f"{meta_path}: 0-Emoji Gate failed ({', '.join(emojis)}).")

    try:
        meta = json.loads(raw_text)
    except json.JSONDecodeError as exc:
        raise ValueError(f"{meta_path}: invalid JSON: {exc}") from exc

    if not isinstance(meta, dict):
        raise ValueError(f"{meta_path}: root value must be a JSON object.")

    required_keys = (
        "id",
        "title_vi",
        "description_vi",
        "category",
        "version",
        "replace_files",
        "required_for_chapters",
    )
    missing = [k for k in required_keys if k not in meta]
    if missing:
        raise ValueError(f"{meta_path}: missing required key(s): {', '.join(missing)}.")

    meta_id = meta["id"]
    if not isinstance(meta_id, str) or meta_id != pack_id:
        raise ValueError(
            f"{meta_path}: 'id' ({meta_id!r}) must be a string matching folder name '{pack_id}'."
        )

    for str_key in ("title_vi", "description_vi", "version"):
        val = meta[str_key]
        if not isinstance(val, str) or not val.strip():
            raise ValueError(f"{meta_path}: '{str_key}' must be a non-empty string.")

    category = meta["category"]
    if not isinstance(category, str) or category not in VALID_CATEGORIES:
        raise ValueError(
            f"{meta_path}: 'category' ({category!r}) must be one of {sorted(VALID_CATEGORIES)}."
        )

    if not isinstance(meta["replace_files"], bool):
        raise ValueError(f"{meta_path}: 'replace_files' must be a boolean.")

    req_chapters = meta["required_for_chapters"]
    if not isinstance(req_chapters, list) or not all(
        isinstance(ch, str) and ch.strip() for ch in req_chapters
    ):
        raise ValueError(
            f"{meta_path}: 'required_for_chapters' must be a list of non-empty strings."
        )

    return meta


def audit_pack_directory(pack_dir: Path, project_dir: Path) -> list[str]:
    """Enforce the Strict Asset-Only Gate and return sorted res:// export paths."""
    violations: list[str] = []
    export_files: list[str] = []
    resolved_pack = pack_dir.resolve()

    for root, dirs, files in os.walk(pack_dir, followlinks=False):
        dirs.sort()
        files.sort()
        root_path = Path(root)

        for dname in list(dirs):
            dpath = root_path / dname
            rel_d = dpath.relative_to(pack_dir).as_posix()
            if dname.lower().endswith(".framework"):
                violations.append(f"forbidden directory '{rel_d}' (.framework)")
            if dpath.is_symlink():
                violations.append(f"forbidden symlink directory '{rel_d}'")

        for fname in files:
            fpath = root_path / fname
            rel_f = fpath.relative_to(pack_dir).as_posix()

            if fpath.is_symlink():
                target = fpath.resolve(strict=False)
                if resolved_pack not in target.parents and target != resolved_pack:
                    violations.append(f"symlink escapes pack root '{rel_f}'")
                else:
                    violations.append(f"forbidden symlink file '{rel_f}'")
                continue

            bad_ext = has_forbidden_extension(rel_f, FORBIDDEN_EXTENSIONS)
            if bad_ext is not None:
                violations.append(f"forbidden asset extension '{bad_ext}' in '{rel_f}'")
                continue

            if fname in (".DS_Store", "Thumbs.db"):
                continue
            if fname.endswith(IGNORED_EXPORT_SUFFIXES):
                continue

            rel_proj = fpath.relative_to(project_dir).as_posix()
            export_files.append(f"res://{rel_proj}")

    if violations:
        details = "\n  - ".join(violations)
        raise ValueError(
            f"[ASSET-ONLY GATE FAIL] Pack '{pack_dir.name}' rejected:\n  - {details}"
        )

    return sorted(export_files)


def discover_packs(project_dir: Path) -> list[Path]:
    packs_root = project_dir / "assets" / "packs"
    if not packs_root.is_dir():
        return []
    found: list[Path] = []
    for entry in sorted(packs_root.iterdir(), key=lambda p: p.name):
        if entry.is_dir() and (entry / "pack_meta.json").is_file():
            found.append(entry)
    return found


def filter_packs(all_packs: list[Path], pack_filter: str) -> list[Path]:
    cleaned = pack_filter.strip()
    if not cleaned or cleaned.lower() == "all":
        return list(all_packs)
    requested = [tok.strip() for tok in cleaned.split(",") if tok.strip()]
    if not requested:
        return list(all_packs)
    by_id = {p.name: p for p in all_packs}
    unknown = [pid for pid in requested if pid not in by_id]
    if unknown:
        available = ", ".join(sorted(by_id)) or "(none)"
        raise ValueError(
            f"Unknown pack ID(s) in --pack-filter: {', '.join(unknown)}. Available: {available}."
        )
    seen: set[str] = set()
    selected: list[Path] = []
    for pid in requested:
        if pid not in seen:
            seen.add(pid)
            selected.append(by_id[pid])
    return selected


def godot_quote(value: str) -> str:
    escaped = value.replace("\\", "\\\\").replace('"', '\\"')
    return f'"{escaped}"'


def find_next_preset_index(cfg_text: str) -> int:
    """Return the lowest unused contiguous [preset.N] index.

    Godot 4.7.2 EditorExport::load_config() iterates idx = 0, 1, 2, ... and
    stops at the first missing section, so sparse indices (e.g. [preset.99])
    are ignored when gaps exist.
    """
    existing = {int(m) for m in PRESET_SECTION_RE.findall(cfg_text)}
    idx = 0
    while idx in existing:
        idx += 1
    return idx


def render_temp_preset(
    preset_index: int,
    pack_id: str,
    platform: str,
    export_files: list[str],
) -> str:
    platform_label = "iOS" if platform == "ios" else "Windows Desktop"
    files_literal = ", ".join(godot_quote(p) for p in export_files)
    # Scope include_filter strictly to this pack directory so Godot does not
    # pull unrelated non-resource files (e.g. base data/*.json or other packs).
    include_literal = ", ".join(f"assets/packs/{pack_id}/{pat}" for pat in PACK_INCLUDE_EXTENSIONS)
    exclude_literal = (
        "*.gd, *.gdc, *.gde, *.gdshader, *.gdshaderinc, *.gdextension, "
        "*.cs, *.dylib, *.so, *.dll, *.exe, *.py, *.sh, *.ps1, "
        "*.tscn, tools/*, tests/*, scripts/*, .github/*, data/*, "
        "apps.json, dlc_manifest.json, ROADMAP.md, README.md"
    )

    lines = [
        f"[preset.{preset_index}]",
        "",
        f"name={godot_quote(TEMP_PRESET_NAME)}",
        f"platform={godot_quote(platform_label)}",
        "runnable=false",
        "advanced_options=false",
        "dedicated_server=false",
        'custom_features=""',
        'export_filter="resources"',
        f"export_files=PackedStringArray({files_literal})",
        f"include_filter={godot_quote(include_literal)}",
        f"exclude_filter={godot_quote(exclude_literal)}",
        'export_path=""',
        "patches=PackedStringArray()",
        'encryption_include_filters=""',
        'encryption_exclude_filters=""',
        "seed=0",
        "encrypt_pck=false",
        "encrypt_directory=false",
        "script_export_mode=2",
        "",
        f"[preset.{preset_index}.options]",
        "",
    ]

    if platform == "ios":
        lines.extend([
            'custom_template/debug=""',
            'custom_template/release=""',
            "architectures/arm64=true",
            'application/app_store_team_id="UNSIGNED01"',
            'application/bundle_identifier="vn.chientruongtaynam77.fps"',
            'application/signature="CTTN"',
            'application/min_ios_version="16.0"',
            "application/export_project_only=true",
            "shader_baker/enabled=false",
        ])
    else:
        lines.extend([
            'custom_template/debug=""',
            'custom_template/release=""',
            "binary_format/embed_pck=false",
            'binary_format/architecture="x86_64"',
            "texture_format/s3tc_bptc=true",
            "texture_format/etc2_astc=false",
            "shader_baker/enabled=false",
            "codesign/enable=false",
        ])

    return "\n".join(lines) + "\n"


def _read_exact(fp: BinaryIO, count: int, label: str) -> bytes:
    data = fp.read(count)
    if len(data) != count:
        raise ValueError(f"Unexpected EOF while reading {label} (expected {count}, got {len(data)}).")
    return data


def parse_pck_stream(fp: BinaryIO, pck_start_pos: int = 0) -> tuple[dict[str, Any], list[str]]:
    """Parse a Godot 4.x PCK (format versions 2, 3, and 4) directory table."""
    fp.seek(0, os.SEEK_END)
    total_size = fp.tell()
    fp.seek(pck_start_pos, os.SEEK_SET)

    magic = _read_exact(fp, 4, "PCK magic")
    if magic != PCK_MAGIC:
        raise ValueError(f"Invalid PCK magic bytes: {magic!r} (expected {PCK_MAGIC!r}).")

    fmt_ver, ver_major, ver_minor, ver_patch, pack_flags = struct.unpack(
        "<5I", _read_exact(fp, 20, "PCK version/flags")
    )
    if fmt_ver not in SUPPORTED_PCK_VERSIONS:
        raise ValueError(
            f"Unsupported PCK format version {fmt_ver} (supported: {SUPPORTED_PCK_VERSIONS})."
        )

    (file_base,) = struct.unpack("<Q", _read_exact(fp, 8, "PCK file_base"))

    if fmt_ver == 2:
        _read_exact(fp, 64, "PCK v2 reserved header")
        dir_offset = fp.tell()
    else:
        (rel_dir_offset,) = struct.unpack("<Q", _read_exact(fp, 8, "PCK dir_offset"))
        dir_offset = pck_start_pos + rel_dir_offset
        if dir_offset < pck_start_pos or dir_offset >= total_size:
            raise ValueError(
                f"PCK dir_offset {dir_offset} out of bounds for file size {total_size}."
            )
        fp.seek(dir_offset, os.SEEK_SET)

    if pack_flags & PACK_DIR_ENCRYPTED:
        raise ValueError("Encrypted PCK directory cannot be audited (encrypt_directory must be false).")

    (file_count,) = struct.unpack("<I", _read_exact(fp, 4, "PCK file_count"))
    if file_count > 2_000_000:
        raise ValueError(f"Unreasonable PCK file_count: {file_count}.")

    entries: list[str] = []
    for idx in range(file_count):
        (path_len,) = struct.unpack("<I", _read_exact(fp, 4, f"entry[{idx}].path_len"))
        if path_len == 0 or path_len > 65536:
            raise ValueError(f"Invalid entry[{idx}].path_len: {path_len}.")
        raw_path = _read_exact(fp, path_len, f"entry[{idx}].path")
        try:
            decoded = raw_path.rstrip(b"\x00").decode("utf-8")
        except UnicodeDecodeError as exc:
            raise ValueError(f"Invalid UTF-8 path at entry[{idx}]: {exc}") from exc
        # offset (u64) + size (u64) + md5 (16B) + flags (u32) = 36 bytes
        _read_exact(fp, 36, f"entry[{idx}].metadata")
        entries.append(normalize_pck_path(decoded))

    info = {
        "format_version": fmt_ver,
        "engine_version": f"{ver_major}.{ver_minor}.{ver_patch}",
        "pack_flags": pack_flags,
        "file_base": file_base,
        "dir_offset": dir_offset,
        "file_count": file_count,
    }
    return info, entries


def parse_pck_entries(pck_path: str | os.PathLike[str]) -> list[str]:
    """Return normalized file paths listed in a Godot 4.x .pck directory table."""
    with open(pck_path, "rb") as fp:
        _, entries = parse_pck_stream(fp)
    return entries


def parse_pck_metadata(pck_path: str | os.PathLike[str]) -> tuple[dict[str, Any], list[str]]:
    with open(pck_path, "rb") as fp:
        return parse_pck_stream(fp)


def compute_sha256(file_path: Path) -> str:
    digest = hashlib.sha256()
    with open(file_path, "rb") as fp:
        while True:
            chunk = fp.read(HASH_CHUNK_BYTES)
            if not chunk:
                break
            digest.update(chunk)
    return digest.hexdigest().lower()


def _align_up(val: int, align: int = 32) -> int:
    rem = val % align
    return val if rem == 0 else val + (align - rem)


def strip_global_base_entries(pck_path: Path, pack_id: str) -> int:
    """Repack a Godot 4.x PCK in-place (streamed 1 MiB chunks) removing global base-project
    files (project.binary, uid_cache.bin, global_script_class_cache.cfg, app_icon.png) so a
    downloaded DLC .pck can never overwrite a newer Base .ipa's project metadata or bloat size.
    Keeps ONLY entries under assets/packs/<pack_id>/ and .godot/imported/."""
    pack_prefix = f"assets/packs/{pack_id}/"
    import_prefix = ".godot/imported/"
    tmp_path = pck_path.with_suffix(".pck.strip.tmp")

    with open(pck_path, "rb") as src:
        info, _ = parse_pck_stream(src)
        fmt_ver = int(info["format_version"])
        pack_flags = int(info["pack_flags"])
        old_file_base = int(info["file_base"])
        dir_offset = int(info["dir_offset"])
        rel_filebase = bool(pack_flags & (1 << 1))

        header_len = 96 if fmt_ver == 2 else 104
        src.seek(0, os.SEEK_SET)
        header_bytes = bytearray(_read_exact(src, header_len, "PCK header"))

        src.seek(dir_offset, os.SEEK_SET)
        (file_count,) = struct.unpack("<I", _read_exact(src, 4, "PCK file_count"))
        kept: list[tuple[bytes, int, int, bytes, int]] = []
        removed = 0
        for idx in range(file_count):
            (path_len,) = struct.unpack("<I", _read_exact(src, 4, f"entry[{idx}].path_len"))
            raw_path = _read_exact(src, path_len, f"entry[{idx}].path")
            norm = normalize_pck_path(raw_path.rstrip(b"\x00").decode("utf-8"))
            offset, size = struct.unpack("<2Q", _read_exact(src, 16, f"entry[{idx}].ofs_sz"))
            md5 = _read_exact(src, 16, f"entry[{idx}].md5")
            (flags,) = struct.unpack("<I", _read_exact(src, 4, f"entry[{idx}].flags"))
            if norm.startswith(pack_prefix) or norm.startswith(import_prefix):
                kept.append((raw_path, offset, size, md5, flags))
            else:
                removed += 1

        if removed == 0:
            return 0
        if not kept:
            raise ValueError(f"[PCK STRIP FAIL] {pck_path.name} had 0 pack entries after stripping globals.")

        new_dir_records: list[tuple[bytes, int, int, bytes, int]] = []
        with open(tmp_path, "wb") as dst:
            if fmt_ver == 2:
                # v2 stores directory immediately after header, then payloads.
                dir_size = 4 + sum(4 + len(r[0]) + 36 for r in kept)
                new_file_base = _align_up(header_len + dir_size, 32)
                struct.pack_into("<Q", header_bytes, 24, new_file_base)
                dst.write(header_bytes)
                dst.write(b"\x00" * (new_file_base - header_len))
                cursor = new_file_base
                for raw_path, old_ofs, size, md5, flags in kept:
                    abs_old = (old_file_base + old_ofs) if rel_filebase else old_ofs
                    src.seek(abs_old, os.SEEK_SET)
                    new_ofs = (cursor - new_file_base) if rel_filebase else cursor
                    rem = size
                    while rem > 0:
                        chunk = src.read(min(HASH_CHUNK_BYTES, rem))
                        if not chunk:
                            raise ValueError(f"Unexpected EOF copying PCK payload from {pck_path.name}")
                        dst.write(chunk)
                        rem -= len(chunk)
                    cursor += size
                    pad = _align_up(cursor, 32) - cursor
                    if pad:
                        dst.write(b"\x00" * pad)
                        cursor += pad
                    new_dir_records.append((raw_path, new_ofs, size, md5, flags))
                dst.seek(header_len, os.SEEK_SET)
                dst.write(struct.pack("<I", len(new_dir_records)))
                for raw_path, new_ofs, size, md5, flags in new_dir_records:
                    dst.write(struct.pack("<I", len(raw_path)))
                    dst.write(raw_path)
                    dst.write(struct.pack("<2Q", new_ofs, size))
                    dst.write(md5)
                    dst.write(struct.pack("<I", flags))
            else:
                # v3/v4 stores payloads first (starting at aligned file_base), then directory at dir_offset.
                new_file_base = _align_up(header_len, 32)
                dst.write(b"\x00" * new_file_base)
                cursor = new_file_base
                for raw_path, old_ofs, size, md5, flags in kept:
                    abs_old = (old_file_base + old_ofs) if rel_filebase else old_ofs
                    src.seek(abs_old, os.SEEK_SET)
                    new_ofs = (cursor - new_file_base) if rel_filebase else cursor
                    rem = size
                    while rem > 0:
                        chunk = src.read(min(HASH_CHUNK_BYTES, rem))
                        if not chunk:
                            raise ValueError(f"Unexpected EOF copying PCK payload from {pck_path.name}")
                        dst.write(chunk)
                        rem -= len(chunk)
                    cursor += size
                    pad = _align_up(cursor, 32) - cursor
                    if pad:
                        dst.write(b"\x00" * pad)
                        cursor += pad
                    new_dir_records.append((raw_path, new_ofs, size, md5, flags))
                new_dir_offset = cursor
                dst.write(struct.pack("<I", len(new_dir_records)))
                for raw_path, new_ofs, size, md5, flags in new_dir_records:
                    dst.write(struct.pack("<I", len(raw_path)))
                    dst.write(raw_path)
                    dst.write(struct.pack("<2Q", new_ofs, size))
                    dst.write(md5)
                    dst.write(struct.pack("<I", flags))
                struct.pack_into("<Q", header_bytes, 24, new_file_base)
                struct.pack_into("<Q", header_bytes, 32, new_dir_offset)
                dst.seek(0, os.SEEK_SET)
                dst.write(header_bytes)

    os.replace(tmp_path, pck_path)
    return removed


def audit_built_pck(pck_path: Path, pack_id: str) -> tuple[int, dict[str, Any], list[str]]:
    if not pck_path.is_file():
        raise ValueError(f"Expected exported .pck was not created: {pck_path}")

    size_bytes = pck_path.stat().st_size
    if size_bytes <= 0:
        raise ValueError(f"Exported .pck is empty: {pck_path}")
    if size_bytes >= MAX_PCK_BYTES:
        size_gib = size_bytes / (1024 ** 3)
        raise ValueError(
            f"[SIZE GUARD FAIL] {pck_path.name} is {size_gib:.3f} GiB ({size_bytes} bytes), "
            f"which exceeds the 1.8 GiB limit ({MAX_PCK_BYTES} bytes). Split this pack into smaller packs."
        )

    info, entries = parse_pck_metadata(pck_path)

    forbidden_hits: list[str] = []
    pack_prefix = f"assets/packs/{pack_id}/"
    own_entries: list[str] = []
    foreign_pack_entries: list[str] = []

    for entry in entries:
        bad_ext = has_forbidden_extension(entry, PCK_FORBIDDEN_EXTENSIONS)
        if bad_ext is not None:
            forbidden_hits.append(f"{entry} ({bad_ext})")
        if entry.startswith(pack_prefix):
            own_entries.append(entry)
        elif entry.startswith("assets/packs/"):
            foreign_pack_entries.append(entry)

    if forbidden_hits:
        sample = ", ".join(forbidden_hits[:10])
        raise ValueError(
            f"[PCK AUDIT FAIL] {pck_path.name} contains {len(forbidden_hits)} forbidden "
            f"code/shader/binary entry(ies): {sample}"
        )

    if not own_entries:
        raise ValueError(
            f"[PCK AUDIT FAIL] {pck_path.name} contains 0 entries under '{pack_prefix}'."
        )

    if foreign_pack_entries:
        sample = ", ".join(foreign_pack_entries[:10])
        raise ValueError(
            f"[PCK AUDIT FAIL] {pck_path.name} leaked {len(foreign_pack_entries)} entry(ies) "
            f"from another pack: {sample}"
        )

    return size_bytes, info, entries


def export_single_pack(
    project_dir: Path,
    cfg_path: Path,
    godot_bin: str,
    pack_id: str,
    platform: str,
    export_files: list[str],
    out_pck: Path,
    timeout_sec: int,
) -> None:
    original_bytes = cfg_path.read_bytes()
    cfg_text = original_bytes.decode("utf-8")

    if f'name="{TEMP_PRESET_NAME}"' in cfg_text:
        raise RuntimeError(
            f"{cfg_path} already contains a preset named '{TEMP_PRESET_NAME}'. "
            "Remove it before running build_dlc_packs.py."
        )

    preset_idx = find_next_preset_index(cfg_text)
    temp_block = render_temp_preset(preset_idx, pack_id, platform, export_files)
    newline = "\r\n" if b"\r\n" in original_bytes else "\n"
    separator = "" if cfg_text.endswith(("\n", "\r")) else newline
    separator += newline
    injected_bytes = original_bytes + (separator + temp_block.replace("\n", newline)).encode("utf-8")

    out_pck.parent.mkdir(parents=True, exist_ok=True)
    if out_pck.exists():
        out_pck.unlink()

    restored = False

    def restore_cfg() -> None:
        nonlocal restored
        if not restored:
            with open(cfg_path, "wb") as fp:
                fp.write(original_bytes)
            restored = True

    def handle_signal(signum: int, _frame: Any) -> None:
        restore_cfg()
        raise SystemExit(128 + signum)

    prev_sigint = signal.getsignal(signal.SIGINT)
    prev_sigterm = signal.getsignal(signal.SIGTERM) if hasattr(signal, "SIGTERM") else None

    try:
        signal.signal(signal.SIGINT, handle_signal)
        if prev_sigterm is not None:
            signal.signal(signal.SIGTERM, handle_signal)

        with open(cfg_path, "wb") as fp:
            fp.write(injected_bytes)

        cmd = [
            godot_bin,
            "--headless",
            "--audio-driver",
            "Dummy",
            "--path",
            str(project_dir.resolve()),
            "--export-pack",
            TEMP_PRESET_NAME,
            str(out_pck.resolve()),
        ]
        print(f"[EXPORT] Running preset [preset.{preset_idx}] ({platform}) for '{pack_id}' -> {out_pck}")
        proc = subprocess.run(
            cmd,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=timeout_sec,
            check=False,
        )
        if proc.stdout:
            for line in proc.stdout.splitlines():
                print(f"  [godot] {line}")
        if proc.returncode != 0:
            raise RuntimeError(
                f"Godot --export-pack failed for '{pack_id}' with exit code {proc.returncode}."
            )
    finally:
        restore_cfg()
        signal.signal(signal.SIGINT, prev_sigint)
        if prev_sigterm is not None:
            signal.signal(signal.SIGTERM, prev_sigterm)


def build_arg_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="Build and audit modular Asset-Only Godot 4.x DLC .pck packs."
    )
    parser.add_argument("--project-dir", default=".", help="Path to Godot project root.")
    parser.add_argument(
        "--godot-bin",
        default=os.environ.get("GODOT_BIN", "godot"),
        help="Path to Godot 4.7.2 headless-capable binary.",
    )
    parser.add_argument(
        "--tag",
        default="",
        help="GitHub Release tag (required unless --dry-run, e.g. dlc-v3.5.0).",
    )
    parser.add_argument(
        "--repo",
        default=DEFAULT_REPO,
        help=f"GitHub repository slug owner/repo (default: {DEFAULT_REPO}).",
    )
    parser.add_argument(
        "--pack-filter",
        default="all",
        help="Comma-separated pack IDs to build, or 'all'.",
    )
    parser.add_argument(
        "--platform",
        choices=("ios", "windows"),
        default="ios",
        help="Target export platform preset (default: ios).",
    )
    parser.add_argument(
        "--out-dir",
        default=DEFAULT_OUT_DIR,
        help=f"Output directory for .pck files and generated_packs.json (default: {DEFAULT_OUT_DIR}).",
    )
    parser.add_argument(
        "--engine-version",
        default=DEFAULT_ENGINE_VERSION,
        help=f"Godot engine version stamp (default: {DEFAULT_ENGINE_VERSION}).",
    )
    parser.add_argument(
        "--timeout",
        type=int,
        default=DEFAULT_TIMEOUT_SEC,
        help=f"Per-pack Godot subprocess timeout in seconds (default: {DEFAULT_TIMEOUT_SEC}).",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Validate all pack dirs, pack_meta.json, and Asset-Only Gate without running Godot.",
    )
    return parser


def main(argv: list[str] | None = None) -> int:
    args = build_arg_parser().parse_args(argv)

    project_dir = Path(args.project_dir).resolve()
    if not (project_dir / "project.godot").is_file():
        print(f"[FAIL] project.godot not found in {project_dir}", file=sys.stderr)
        return 1

    cfg_path = project_dir / "export_presets.cfg"
    if not args.dry_run and not cfg_path.is_file():
        print(f"[FAIL] export_presets.cfg not found in {project_dir}", file=sys.stderr)
        return 1

    tag = args.tag.strip()
    if not args.dry_run and not tag:
        print("[FAIL] --tag is required unless --dry-run is specified (e.g. --tag dlc-v3.5.0).", file=sys.stderr)
        return 1

    try:
        repo_slug = parse_repo_slug(args.repo)
    except ValueError as exc:
        print(f"[FAIL] {exc}", file=sys.stderr)
        return 1

    engine_version = args.engine_version.strip()
    if not engine_version:
        print("[FAIL] --engine-version must not be empty.", file=sys.stderr)
        return 1

    out_dir = Path(args.out_dir)
    if not out_dir.is_absolute():
        out_dir = (project_dir / out_dir).resolve()

    all_packs = discover_packs(project_dir)
    if not all_packs:
        print(f"[FAIL] No packs with pack_meta.json found under {project_dir / 'assets' / 'packs'}.", file=sys.stderr)
        return 1

    try:
        selected_packs = filter_packs(all_packs, args.pack_filter)
    except ValueError as exc:
        print(f"[FAIL] {exc}", file=sys.stderr)
        return 1

    # Phase 1: Validate every selected pack BEFORE invoking Godot.
    validated: list[tuple[Path, dict[str, Any], list[str]]] = []
    for pack_dir in selected_packs:
        try:
            meta = validate_pack_meta(pack_dir)
            export_files = audit_pack_directory(pack_dir, project_dir)
        except ValueError as exc:
            print(str(exc), file=sys.stderr)
            return 1
        print(
            f"[GATE PASS] {meta['id']} (category={meta['category']}, version={meta['version']}, "
            f"files={len(export_files)}, replace_files={meta['replace_files']})"
        )
        validated.append((pack_dir, meta, export_files))

    if args.dry_run:
        print(
            f"[PASS] Dry-run validated {len(validated)} pack(s) with 0 Asset-Only Gate violations "
            f"(platform={args.platform}, engine={engine_version})."
        )
        return 0

    # Phase 2: Export, audit, and hash each pack.
    out_dir.mkdir(parents=True, exist_ok=True)
    generated_records: list[dict[str, Any]] = []

    for _pack_dir, meta, export_files in validated:
        pack_id = meta["id"]
        out_pck = out_dir / f"{pack_id}.pck"
        try:
            export_single_pack(
                project_dir=project_dir,
                cfg_path=cfg_path,
                godot_bin=args.godot_bin,
                pack_id=pack_id,
                platform=args.platform,
                export_files=export_files,
                out_pck=out_pck,
                timeout_sec=args.timeout,
            )
            stripped = strip_global_base_entries(out_pck, pack_id)
            if stripped > 0:
                print(f"[STRIP] Removed {stripped} global base-project entry(ies) from {out_pck.name}")
            size_bytes, pck_info, entries = audit_built_pck(out_pck, pack_id)
            for ep in entries:
                if ep in ("project.binary", ".godot/global_script_class_cache.cfg", ".godot/uid_cache.bin", "assets/textures/app_icon.png"):
                    raise ValueError(f"[PCK AUDIT FAIL] Global base entry '{ep}' was not stripped from {out_pck.name}!")
            sha256_hex = compute_sha256(out_pck)
        except Exception as exc:
            print(f"[FAIL] Pack '{pack_id}': {exc}", file=sys.stderr)
            return 1

        download_url = f"https://github.com/{repo_slug}/releases/download/{tag}/{pack_id}.pck"
        try:
            rel_pck_path = out_pck.relative_to(project_dir).as_posix()
        except ValueError:
            rel_pck_path = out_pck.as_posix()

        record = {
            "id": pack_id,
            "title_vi": meta["title_vi"],
            "description_vi": meta["description_vi"],
            "category": meta["category"],
            "version": meta["version"],
            "engine_version": engine_version,
            "size_bytes": size_bytes,
            "sha256": sha256_hex,
            "download_url": download_url,
            "replace_files": meta["replace_files"],
            "required_for_chapters": list(meta["required_for_chapters"]),
            "coming_soon": False,
            "pck_path": rel_pck_path,
        }
        generated_records.append(record)
        size_mb = size_bytes / (1024 * 1024)
        print(
            f"[PACK PASS] {pack_id}.pck: {size_mb:.2f} MB ({size_bytes} bytes), "
            f"pck_v{pck_info['format_version']}, entries={len(entries)}, sha256={sha256_hex[:16]}..."
        )

    generated_path = out_dir / "generated_packs.json"
    serialized = json.dumps(generated_records, ensure_ascii=False, indent=2) + "\n"
    emojis = find_emojis(serialized)
    if emojis:
        print(f"[FAIL] 0-Emoji Gate failed on generated_packs.json: {', '.join(emojis)}", file=sys.stderr)
        return 1

    tmp_path = out_dir / "generated_packs.json.tmp"
    tmp_path.write_text(serialized, encoding="utf-8")
    os.replace(tmp_path, generated_path)
    print(f"[PASS] Wrote {len(generated_records)} pack record(s) to {generated_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
