#!/usr/bin/env python3
"""Merge built DLC pack records into root dlc_manifest.json deterministically.

Uses Python 3 standard library only (zero external dependencies).
"""

from __future__ import annotations

import argparse
import datetime
import json
import os
import re
import sys
from pathlib import Path
from typing import Any

DEFAULT_MANIFEST = "dlc_manifest.json"
DEFAULT_GENERATED = "build/dlc/generated_packs.json"
DEFAULT_ENGINE_VERSION = "4.7.2"
DEFAULT_MIN_APP_VERSION = "3.5.0"
DEFAULT_REPO = "Nguyen-Thong-Dev/chientruongtaynam77"

MAX_PCK_BYTES = 1_932_735_283
VALID_CATEGORIES = frozenset({"graphics", "chapter", "audio"})
PACK_ID_RE = re.compile(r"^[a-z0-9_]+$")
SHA256_RE = re.compile(r"^[0-9a-fA-F]{64}$")
EMOJI_RE = re.compile(r"[\U0001F300-\U0001FAFF\u2600-\u27BF\u2300-\u23FF\u25A0-\u25FF\uFE0F]")

# Build-time local fields that must not leak into published dlc_manifest.json.
STRIP_FIELDS = frozenset({"pck_path"})


def parse_repo_slug(repo_slug: str) -> str:
    cleaned = repo_slug.strip().strip("/")
    parts = cleaned.split("/")
    if len(parts) != 2 or not parts[0] or not parts[1]:
        raise ValueError(f"Invalid repository slug '{repo_slug}'. Expected 'owner/repo'.")
    return f"{parts[0]}/{parts[1]}"


def find_emojis(text: str) -> list[str]:
    found = EMOJI_RE.findall(text)
    if not found:
        return []
    return sorted({f"U+{ord(ch):04X}" for ch in found})


def validate_manifest_pack(pack: Any, context: str) -> dict[str, Any]:
    if not isinstance(pack, dict):
        raise ValueError(f"{context}: pack entry must be a JSON object.")

    pack_id = pack.get("id")
    if not isinstance(pack_id, str) or not PACK_ID_RE.fullmatch(pack_id):
        raise ValueError(f"{context}: invalid 'id' ({pack_id!r}).")

    for str_key in ("title_vi", "description_vi", "version"):
        val = pack.get(str_key)
        if not isinstance(val, str) or not val.strip():
            raise ValueError(f"{context} ({pack_id}): '{str_key}' must be a non-empty string.")

    category = pack.get("category")
    if not isinstance(category, str) or category not in VALID_CATEGORIES:
        raise ValueError(
            f"{context} ({pack_id}): 'category' ({category!r}) must be one of {sorted(VALID_CATEGORIES)}."
        )

    if not isinstance(pack.get("replace_files"), bool):
        raise ValueError(f"{context} ({pack_id}): 'replace_files' must be a boolean.")

    req_chapters = pack.get("required_for_chapters")
    if not isinstance(req_chapters, list) or not all(
        isinstance(ch, str) and ch.strip() for ch in req_chapters
    ):
        raise ValueError(
            f"{context} ({pack_id}): 'required_for_chapters' must be a list of non-empty strings."
        )

    coming_soon = pack.get("coming_soon", False)
    if not isinstance(coming_soon, bool):
        raise ValueError(f"{context} ({pack_id}): 'coming_soon' must be a boolean if provided.")

    cleaned = dict(pack)
    if not coming_soon:
        sha = cleaned.get("sha256")
        if not isinstance(sha, str) or not SHA256_RE.fullmatch(sha):
            raise ValueError(
                f"{context} ({pack_id}): non-coming_soon pack requires a valid 64-hex 'sha256'."
            )
        cleaned["sha256"] = sha.lower()

        size_bytes = cleaned.get("size_bytes")
        if isinstance(size_bytes, bool) or not isinstance(size_bytes, int):
            raise ValueError(f"{context} ({pack_id}): 'size_bytes' must be an integer.")
        if size_bytes <= 0 or size_bytes >= MAX_PCK_BYTES:
            raise ValueError(
                f"{context} ({pack_id}): 'size_bytes' ({size_bytes}) must be in range 1..{MAX_PCK_BYTES - 1}."
            )

        download_url = cleaned.get("download_url")
        if not isinstance(download_url, str) or not (
            download_url.startswith("https://") or download_url.startswith("http://")
        ):
            raise ValueError(f"{context} ({pack_id}): 'download_url' must be an HTTP(S) URL.")

        eng_ver = cleaned.get("engine_version")
        if not isinstance(eng_ver, str) or not eng_ver.strip():
            raise ValueError(f"{context} ({pack_id}): 'engine_version' must be a non-empty string.")

    return cleaned


def load_existing_manifest(manifest_path: Path) -> dict[str, Any]:
    if not manifest_path.is_file():
        return {"manifest_version": 1, "packs": []}
    with open(manifest_path, "r", encoding="utf-8") as fp:
        data = json.load(fp)
    if not isinstance(data, dict):
        raise ValueError(f"{manifest_path}: root value must be a JSON object.")
    packs = data.get("packs")
    if packs is None:
        data["packs"] = []
    elif not isinstance(packs, list):
        raise ValueError(f"{manifest_path}: 'packs' must be a JSON array.")
    return data


def load_generated_packs(generated_path: Path) -> list[dict[str, Any]]:
    if not generated_path.is_file():
        raise FileNotFoundError(f"Generated packs file not found: {generated_path}")
    with open(generated_path, "r", encoding="utf-8") as fp:
        data = json.load(fp)
    if not isinstance(data, list):
        raise ValueError(f"{generated_path}: root value must be a JSON array of pack records.")
    return data


def merge_manifest(
    existing: dict[str, Any],
    generated: list[dict[str, Any]],
    tag: str,
    engine_version: str,
    min_app_version: str,
    repo_slug: str,
) -> dict[str, Any]:
    merged_by_id: dict[str, dict[str, Any]] = {}

    for idx, raw_pack in enumerate(existing.get("packs", [])):
        if not isinstance(raw_pack, dict):
            raise ValueError(f"existing manifest packs[{idx}]: must be an object.")
        pid = raw_pack.get("id")
        if not isinstance(pid, str) or not pid.strip():
            raise ValueError(f"existing manifest packs[{idx}]: missing valid 'id'.")
        if pid in merged_by_id:
            raise ValueError(f"existing manifest contains duplicate pack id '{pid}'.")
        merged_by_id[pid] = dict(raw_pack)

    seen_generated: set[str] = set()
    for idx, raw_pack in enumerate(generated):
        if not isinstance(raw_pack, dict):
            raise ValueError(f"generated packs[{idx}]: must be an object.")
        entry = {k: v for k, v in raw_pack.items() if k not in STRIP_FIELDS}
        pid = entry.get("id")
        if not isinstance(pid, str) or not pid.strip():
            raise ValueError(f"generated packs[{idx}]: missing valid 'id'.")
        if pid in seen_generated:
            raise ValueError(f"generated packs contains duplicate pack id '{pid}'.")
        seen_generated.add(pid)

        entry.setdefault("engine_version", engine_version)
        entry.setdefault("coming_soon", False)
        if not entry.get("download_url") and not entry.get("coming_soon", False):
            entry["download_url"] = (
                f"https://github.com/{repo_slug}/releases/download/{tag}/{pid}.pck"
            )
        merged_by_id[pid] = entry

    validated_packs: list[dict[str, Any]] = []
    seen_final: set[str] = set()
    for pid, raw_pack in merged_by_id.items():
        validated = validate_manifest_pack(raw_pack, "merged manifest")
        if validated["id"] in seen_final:
            raise ValueError(f"Duplicate pack id '{validated['id']}' after merge.")
        seen_final.add(validated["id"])
        validated_packs.append(validated)

    validated_packs.sort(key=lambda p: (str(p["category"]), str(p["id"])))

    now_utc = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    output: dict[str, Any] = {
        "manifest_version": int(existing.get("manifest_version", 1)),
        "updated_at": now_utc,
        "engine_version": engine_version,
        "min_app_version": min_app_version,
        "release_tag": tag,
        "packs": validated_packs,
    }
    # Preserve any additional top-level keys that may exist in the manifest.
    for key, val in existing.items():
        if key not in output:
            output[key] = val
    return output


def build_arg_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description="Merge generated DLC pack records into dlc_manifest.json.")
    parser.add_argument("--manifest", default=DEFAULT_MANIFEST, help="Path to dlc_manifest.json.")
    parser.add_argument("--generated", default=DEFAULT_GENERATED, help="Path to generated_packs.json.")
    parser.add_argument("--tag", required=True, help="Release tag (e.g. dlc-v3.5.0).")
    parser.add_argument("--engine-version", default=DEFAULT_ENGINE_VERSION, help="Godot engine version.")
    parser.add_argument("--min-app-version", default=DEFAULT_MIN_APP_VERSION, help="Minimum base app version.")
    parser.add_argument("--repo", default=DEFAULT_REPO, help="GitHub repository slug owner/repo.")
    return parser


def main(argv: list[str] | None = None) -> int:
    args = build_arg_parser().parse_args(argv)

    tag = args.tag.strip()
    engine_version = args.engine_version.strip()
    min_app_version = args.min_app_version.strip()
    if not tag or not engine_version or not min_app_version:
        print("[FAIL] --tag, --engine-version, and --min-app-version must be non-empty.", file=sys.stderr)
        return 1

    try:
        repo_slug = parse_repo_slug(args.repo)
        manifest_path = Path(args.manifest)
        generated_path = Path(args.generated)
        existing = load_existing_manifest(manifest_path)
        generated = load_generated_packs(generated_path)
        updated = merge_manifest(
            existing=existing,
            generated=generated,
            tag=tag,
            engine_version=engine_version,
            min_app_version=min_app_version,
            repo_slug=repo_slug,
        )
    except Exception as exc:
        print(f"[FAIL] {exc}", file=sys.stderr)
        return 1

    serialized = json.dumps(updated, ensure_ascii=False, indent=2) + "\n"
    emojis = find_emojis(serialized)
    if emojis:
        print(f"[FAIL] 0-Emoji Gate failed on manifest output: {', '.join(emojis)}", file=sys.stderr)
        return 1

    manifest_path.parent.mkdir(parents=True, exist_ok=True)
    tmp_path = manifest_path.with_name(manifest_path.name + ".tmp")
    tmp_path.write_text(serialized, encoding="utf-8")
    os.replace(tmp_path, manifest_path)

    active_count = sum(1 for p in updated["packs"] if not p.get("coming_soon", False))
    print(
        f"[PASS] Updated {manifest_path}: tag={tag}, engine={engine_version}, "
        f"min_app={min_app_version}, total_packs={len(updated['packs'])}, "
        f"active={active_count}, updated_from_generated={len(generated)}"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
