#!/usr/bin/env python3
"""Update SideStore / AltStore source feed (apps.json) after building an iOS .ipa."""

import argparse
import datetime
import json
import os
import sys

DEFAULT_BUNDLE_ID = "vn.chientruongtaynam77.fps"
DEFAULT_MIN_OS_VERSION = "16.0"
DEFAULT_ICON_PATH = "assets/textures/app_icon.png"
MAX_VERSION_HISTORY = 20


def parse_repo(repo_slug: str) -> str:
    cleaned = repo_slug.strip().strip("/")
    parts = cleaned.split("/")
    if len(parts) != 2 or not parts[0] or not parts[1]:
        raise ValueError(f"Invalid repository slug '{repo_slug}'. Expected 'owner/repo'.")
    return f"{parts[0]}/{parts[1]}"


def normalize_version(raw_version: str) -> str:
    cleaned = raw_version.strip()
    if cleaned.lower().startswith("v"):
        cleaned = cleaned[1:].strip()
    if not cleaned:
        raise ValueError("Version string must not be empty.")
    return cleaned


def main() -> int:
    parser = argparse.ArgumentParser(description="Update apps.json for SideStore.")
    parser.add_argument("--apps-json", default="apps.json")
    parser.add_argument("--repo", default=os.environ.get("GITHUB_REPOSITORY", ""))
    parser.add_argument("--branch", default="main")
    parser.add_argument("--bundle-id", default=DEFAULT_BUNDLE_ID)
    parser.add_argument("--min-os", default=DEFAULT_MIN_OS_VERSION)
    parser.add_argument("--icon-path", default=DEFAULT_ICON_PATH)
    parser.add_argument("--tag", required=True)
    parser.add_argument("--version", required=True)
    parser.add_argument("--ipa", required=True)
    parser.add_argument("--notes", default="")
    args = parser.parse_args()

    repo_slug = parse_repo(args.repo)
    app_version = normalize_version(args.version)
    release_tag = args.tag.strip()
    min_os_version = args.min_os.strip() or DEFAULT_MIN_OS_VERSION
    branch = args.branch.strip() or "main"
    icon_rel = args.icon_path.strip().lstrip("/") or DEFAULT_ICON_PATH

    if not os.path.isfile(args.ipa):
        print(f"ERROR: IPA file not found: {args.ipa}", file=sys.stderr)
        return 1
    ipa_size = os.path.getsize(args.ipa)
    if ipa_size <= 0:
        print(f"ERROR: IPA file is empty: {args.ipa}", file=sys.stderr)
        return 1
    ipa_filename = os.path.basename(args.ipa)
    download_url = f"https://github.com/{repo_slug}/releases/download/{release_tag}/{ipa_filename}"
    icon_url = f"https://raw.githubusercontent.com/{repo_slug}/{branch}/{icon_rel}"
    source_url = f"https://raw.githubusercontent.com/{repo_slug}/{branch}/apps.json"
    iso_date = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    description = (
        args.notes.strip()
        or f"Bản dựng {release_tag} — Chiến Trường Tây Nam 77-79: Tiểu Đội Xung Kích (5 chương chiến dịch 1977-1979, 60 FPS Native Metal iOS)."
    )

    with open(args.apps_json, "r", encoding="utf-8") as f:
        data = json.load(f)

    target_app = next(
        (a for a in data.get("apps", []) if isinstance(a, dict) and a.get("bundleIdentifier") == args.bundle_id),
        None,
    )
    if target_app is None:
        print(f"ERROR: bundleIdentifier '{args.bundle_id}' not found", file=sys.stderr)
        return 1

    new_entry = {
        "version": app_version,
        "date": iso_date,
        "localizedDescription": description,
        "downloadURL": download_url,
        "size": ipa_size,
        "minOSVersion": min_os_version,
    }
    filtered = [
        v for v in target_app.get("versions", [])
        if isinstance(v, dict) and v.get("version") != app_version and int(v.get("size", 0)) > 0
    ]

    data["sourceURL"] = source_url
    data["iconURL"] = icon_url
    data["website"] = f"https://github.com/{repo_slug}"
    data.setdefault("news", [])
    data.setdefault("featuredApps", [args.bundle_id])

    target_app["versions"] = [new_entry] + filtered[: MAX_VERSION_HISTORY - 1]
    target_app["iconURL"] = icon_url
    target_app.setdefault("beta", False)
    target_app.setdefault("screenshotURLs", [])
    target_app.setdefault("appPermissions", {"entitlements": [], "privacy": {}})
    target_app.pop("minOSVersion", None)
    target_app["version"] = app_version
    target_app["versionDate"] = iso_date
    target_app["versionDescription"] = description
    target_app["downloadURL"] = download_url
    target_app["size"] = ipa_size

    with open(args.apps_json, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
        f.write("\n")

    print(f"Updated {args.apps_json}: repo={repo_slug}, version={app_version}, size={ipa_size}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
