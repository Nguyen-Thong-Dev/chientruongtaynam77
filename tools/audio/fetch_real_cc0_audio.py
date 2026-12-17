#!/usr/bin/env python3
"""CC0 / Public Domain Real-World Combat Audio Acquisition Tool (v3.10.0).

Downloads verified CC0 1.0 / Public Domain real-world recordings from:
  - Freesound.org public HQ OGG/MP3 CDN previews (strictly verified for CC0 1.0)
  - OpenGameArt.org verified CC0 direct asset files
  - Wikimedia Commons Public Domain / CC0 recordings

Never downloads non-CC0 assets (hard-rejects any Freesound page missing
'creativecommons.org/publicdomain/zero/1.0'). Stores raw downloads outside the
repository in scratch space and emits ``raw_manifest.json`` for full provenance
tracking in ``docs/studio/AUDIO_LICENSES.md``.
"""

from __future__ import annotations

import argparse
import concurrent.futures
import html
import json
import os
import re
import socket
import time
import urllib.error
import urllib.request
import zipfile
from pathlib import Path
from typing import Any

socket.setdefaulttimeout(20.0)

DEFAULT_RAW_DIR = Path(
    r"C:\Users\Administrator\.gemini\antigravity\brain\49691c95-5daf-4d4b-917e-c3787b162909\scratch\raw_cc0_audio"
)
USER_AGENT = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) TayNam77AudioStudio/3.10"

# Curated Freesound CC0 sound catalog: (local_key, freesound_id, domain_note)
FREESOUND_CC0_CATALOG: list[tuple[str, int, str]] = [
    # --- AK-47 / AKM Live-Fire, Indoor Range & Far Distance ---
    ("fs_ak47_range_close", 136399, "AK-47 close shooting range"),
    ("fs_ak47_metallic", 855841, "AK-47 distinctive metallic Kalashnikov report"),
    ("fs_ak47_punchy_tail", 855843, "AK-47 punchy with distant trailing reverb"),
    ("fs_ak47_firing", 395572, "AK-47 firing"),
    ("fs_ak47_far_block", 201669, "AK-47 down the block far shot"),
    ("fs_ak47_indoor_range", 402791, "AK-47 and gunshots at indoor shooting range"),
    ("fs_gunshot_indoor_stairs", 767904, "Gunshot indoor stairs reflections"),
    # --- Real Brass Shell Casings ---
    ("fs_shell_ak47_tiles", 507048, "AK-47 shell bullet floor tiles"),
    ("fs_shell_brass_concrete", 210102, "Brass bullet shell casing drop concrete multi-take"),
    ("fs_shell_bouncing", 318964, "Bouncing shell casings"),
    ("fs_shell_casing_7", 347603, "Shell casing drop 7"),
    # --- RPD / DShK Heavy & Light Machine Guns ---
    ("fs_heavy_mg", 165394, "Heavy machine gun"),
    ("fs_lmg_1", 417688, "Light machine gun 1"),
    ("fs_mg_001", 212602, "Machine gun 001"),
    ("fs_mg_002", 212608, "Machine gun 002"),
    ("fs_mg_reload", 386777, "Machine gun reload"),
    # --- K54 Pistol ---
    ("fs_pistol_night", 703342, "Pistol round fired at night"),
    ("fs_pistol_9mm", 427592, "9mm pistol shot"),
    # --- B41 RPG-7 & M79 40mm Launcher ---
    ("fs_rpg7_insert", 725401, "Inserting rocket into RPG-7 launcher"),
    ("fs_rocket_launch_1", 857959, "Rocket launch 1"),
    ("fs_rocket_launch_2", 521377, "Rocket launch 2"),
    ("fs_grenade_launcher", 163458, "Grenade launcher thump"),
    ("fs_grenade_fire_exp", 520053, "Grenade fire explosion 04"),
    # --- T-54 Cannon, Artillery, Explosions, Incoming Mortar & Debris ---
    ("fs_artillery_k55", 184365, "K-55 Artillery cannon blast"),
    ("fs_cannon_fire", 553240, "Cannon fire"),
    ("fs_cannon_exp_4", 621003, "Cannon explosion sound 4"),
    ("fs_explosive_dod", 182431, "Explosive 1 v2 DOD"),
    ("fs_explosion_medium", 516914, "Explosion medium blast"),
    ("fs_explosion_wav", 232398, "Explosion wav"),
    ("fs_distant_exp_1", 320788, "Distant explosions 1"),
    ("fs_distant_exp_2", 879283, "Distant explosions 2"),
    ("fs_mortar_in_1", 241840, "Incoming mortar 1"),
    ("fs_mortar_in_2", 241839, "Incoming mortar 2"),
    ("fs_mortar_in_3", 241838, "Incoming mortar 3"),
    ("fs_debris_stones", 550342, "Stones falls debris stereo"),
    # --- Bolt, Reload, Selector, Dry Fire, Grenade Pin & Handling ---
    ("fs_bolt_mosin_fast", 267895, "Mosin Nagant bolt fast"),
    ("fs_bolt_mosin_cycle", 370345, "Mosin Nagant bolt action cycle"),
    ("fs_bolt_rifle_reload", 508747, "Bolt action rifle reload"),
    ("fs_karabiner_click", 457461, "Karabiner mechanical click"),
    ("fs_rifle_dry_fire", 725402, "Rifle dry fire click"),
    ("fs_trigger_click", 589848, "Dry trigger pull / crisp switch"),
    ("fs_grenade_pin", 876008, "Grenade with pin handling"),
    ("fs_metal_flick_reload", 323373, "Metal flick reload"),
    ("fs_throw_whip", 346373, "Throwing whip whoosh"),
    ("fs_whoosh", 684459, "Fast throw whoosh"),
    # --- Real Bullet Whiz, Ricochet & 9-Material Surface Impacts ---
    ("fs_bullet_flyby", 855248, "Real bullet flyby sound"),
    ("fs_bullet_flyby_rico", 886465, "Bullet flyby with ricochet x4"),
    ("fs_ricochet_1", 478345, "Bullet ricochet 1"),
    ("fs_ricochet_2", 30932, "Bullet ricochet 2"),
    ("fs_visceral_impacts", 423301, "Visceral bullet impacts"),
    ("fs_impact_ground", 789388, "Bullet impact ground"),
    ("fs_impact_dirt_1", 319229, "Dirt impact 1"),
    ("fs_impact_dirt_2", 319222, "Dirt impact 2"),
    ("fs_impact_sandbag", 392008, "Sandbag dull thud impact"),
    ("fs_impact_wood_1", 319213, "Wood impact 1"),
    ("fs_impact_wood_2", 654177, "Wood impact 2"),
    ("fs_impact_metal_1", 406562, "Metal clang impact 1"),
    ("fs_impact_metal_2", 585258, "Metal clang impact 2"),
    ("fs_impact_stone_brick", 858891, "Stone/brick impact shatter"),
    ("fs_impact_flesh_1", 144015, "Flesh punch impact 1"),
    ("fs_impact_flesh_2", 241950, "Flesh hit impact 2"),
    ("fs_impact_water_1", 50623, "Water splash impact 1"),
    ("fs_impact_water_2", 867458, "Water splash impact 2"),
    ("fs_impact_foliage_1", 475425, "Foliage leaf whip 1"),
    ("fs_impact_foliage_2", 538152, "Foliage brush rustle 2"),
    # --- Real Footsteps, Gear Cloth, Bandage, Breathing, Hurt, Heartbeat & UI ---
    ("fs_boots_mud", 548384, "Mountain boots mud footsteps"),
    ("fs_boots_gravel", 556002, "Mountain boots gravel footsteps"),
    ("fs_steps_wood_1", 421153, "Wood footsteps 1"),
    ("fs_steps_wood_2", 340983, "Wood footsteps 2"),
    ("fs_steps_wood_3", 459970, "Wood footsteps 3"),
    ("fs_steps_water_1", 611278, "Water footsteps 1"),
    ("fs_steps_water_2", 563549, "Water footsteps 2"),
    ("fs_steps_metal_1", 463811, "Metal floor footsteps"),
    ("fs_steps_metal_2", 50723, "Metallic muffled footsteps"),
    ("fs_cloth_1", 435293, "Cloth rustle 1"),
    ("fs_cloth_2", 435289, "Cloth rustle 2"),
    ("fs_cloth_3", 435296, "Cloth rustle 3"),
    ("fs_cloth_4", 435290, "Cloth rustle 4"),
    ("fs_gear_metal", 617023, "Metal gear rattling"),
    ("fs_bandage_rip", 800275, "Tape bandages rip"),
    ("fs_cloth_rip", 591195, "Cloth rip fast"),
    ("fs_breath_heavy_1", 386573, "Heavy breathing 1"),
    ("fs_breath_heavy_2", 767046, "Heavy breathing 2"),
    ("fs_breath_exhale", 569568, "Male breath exhale"),
    ("fs_pain_grunt_1", 547209, "Male pain grunts 1"),
    ("fs_pain_grunt_2", 464486, "Male pain grunts 2"),
    ("fs_heartbeat_1", 332819, "Real heartbeat 1"),
    ("fs_heartbeat_2", 688735, "Real heartbeat 2"),
    ("fs_ui_click_warm", 883407, "Warm tactical UI click"),
    ("fs_chime_notify", 879787, "Soft notification chime"),
    # --- Real Southeast Asian Jungle, Bamboo, Monsoon Rain, Thunder & Distant War ---
    ("fs_jungle_borneo", 333225, "Borneo rainforest Roland R-26 OMNI ambience"),
    ("fs_jungle_thailand_night", 177684, "Thailand jungle night heavy crickets"),
    ("fs_jungle_birds", 135930, "Tropical jungle birds"),
    ("fs_jungle_amazon_night", 450536, "Tropical jungle night crickets birds frogs"),
    ("fs_cicadas_1", 320113, "Cicadas 1"),
    ("fs_cicadas_2", 852877, "Cicadas 2"),
    ("fs_bamboo_creak", 667575, "Bamboo creaking in the wind"),
    ("fs_rain_veracruz", 536679, "Thunder and rain Veracruz night"),
    ("fs_rain_thunder_long", 376810, "Long thunder rolls and heavy rain"),
    ("fs_thunderbolts_10", 593714, "10 thunderbolts"),
    ("fs_distant_gunshot_1", 384714, "Distant gunshot 1"),
    ("fs_distant_gunshot_2", 384715, "Distant gunshot 2"),
    ("fs_distant_gunshot_3", 384716, "Distant gunshot 3"),
    ("fs_distant_gunshot_4", 384717, "Distant gunshot 4"),
    ("fs_battlefield_1", 125931, "Battlefield reenactment 1"),
    ("fs_battlefield_2", 125933, "Battlefield reenactment 2"),
    # --- Real Military Radio Static/Squelch & Real CC0 Tactical Music ---
    ("fs_radio_static", 154654, "Walkie talkie static"),
    ("fs_radio_roger", 321906, "Walkie talkie roger beep"),
    ("fs_radio_signoff", 524205, "Radio sign off squelch"),
    ("fs_radio_end_tx", 760245, "Walkie talkie end of transmission"),
    ("fs_music_dark_ambient", 371277, "Dark ambient loop"),
    ("fs_music_action_drone", 155139, "Action music loop with dark ambient drones"),
    ("fs_music_war_drums", 632099, "War drums percussion"),
]

# Direct verified CC0 / Public Domain URLs (OpenGameArt & Wikimedia Commons)
DIRECT_CC0_CATALOG: list[dict[str, str]] = [
    {
        "key": "oga_ak47",
        "url": "https://opengameart.org/sites/default/files/ak47.ogg",
        "page_url": "https://opengameart.org/content/ak47-sound-effect",
        "author": "OpenGameArt CC0 contributor",
        "title": "AK-47 Live-Fire Sound Effect (OGA CC0)",
        "license": "CC0 1.0 Universal",
        "ext": ".ogg",
    },
    {
        "key": "oga_steps_zip",
        "url": "https://opengameart.org/sites/default/files/%5Bkdd%5DDifferentSteps_0.zip",
        "page_url": "https://opengameart.org/content/different-steps-on-wood-stone-leaves-gravel-and-mud",
        "author": "kdd (OpenGameArt)",
        "title": "Different Steps on Wood, Stone, Leaves, Gravel and Mud",
        "license": "CC0 1.0 Universal",
        "ext": ".zip",
    },
    {
        "key": "oga_handgun_reload",
        "url": "https://opengameart.org/sites/default/files/reload.wav",
        "page_url": "https://opengameart.org/content/handgun-reload-sound-effect",
        "author": "OpenGameArt CC0 contributor",
        "title": "Handgun Reload Sound Effect",
        "license": "CC0 1.0 Universal",
        "ext": ".wav",
    },
    {
        "key": "oga_espionage",
        "url": "https://opengameart.org/sites/default/files/espionage.ogg",
        "page_url": "https://opengameart.org/content/espionage",
        "author": "OpenGameArt CC0 contributor",
        "title": "Espionage Dark Tactical Ambient Music",
        "license": "CC0 1.0 Universal",
        "ext": ".ogg",
    },
    {
        "key": "wiki_radio_static",
        "url": "https://upload.wikimedia.org/wikipedia/commons/7/75/Radiostatictstorm.wav",
        "page_url": "https://commons.wikimedia.org/wiki/File:Radiostatictstorm.wav",
        "author": "Wikimedia Commons Public Domain",
        "title": "Radio Static Storm",
        "license": "Public Domain / CC0",
        "ext": ".wav",
    },
]


def _http_get_bytes(url: str, timeout: int = 18, retries: int = 2) -> tuple[bytes, str]:
    last_err: Exception | None = None
    for attempt in range(1, retries + 1):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
            with urllib.request.urlopen(req, timeout=timeout) as resp:
                chunks: list[bytes] = []
                deadline = time.monotonic() + max(timeout, 25)
                while True:
                    if time.monotonic() > deadline:
                        raise TimeoutError(f"Transfer exceeded {max(timeout, 25)}s for {url}")
                    buf = resp.read(65536)
                    if not buf:
                        break
                    chunks.append(buf)
                return b"".join(chunks), resp.geturl()
        except Exception as exc:  # noqa: BLE001
            last_err = exc
            if isinstance(exc, urllib.error.HTTPError) and exc.code == 404:
                raise
            time.sleep(0.5 * attempt)
    raise RuntimeError(f"GET failed for {url}: {last_err}")


def fetch_freesound_cc0(key: str, sound_id: int, note: str, raw_dir: Path) -> dict[str, Any]:
    """Fetch a single Freesound public sound after strictly verifying CC0 1.0 license."""
    meta_cache = raw_dir / f"{key}.meta.json"
    if meta_cache.is_file():
        cached = json.loads(meta_cache.read_text(encoding="utf-8"))
        lp = Path(cached.get("local_path", ""))
        if lp.is_file() and lp.stat().st_size > 256:
            return cached

    page_bytes, final_url = _http_get_bytes(f"https://freesound.org/s/{sound_id}/", timeout=15, retries=2)
    page_html = page_bytes.decode("utf-8", errors="replace")

    # Strict CC0 Gate: reject any non-CC0 sound immediately!
    if "creativecommons.org/publicdomain/zero/1.0" not in page_html.lower():
        raise ValueError(f"[LICENSE REJECT] Freesound #{sound_id} ({key}) is NOT CC0 1.0!")

    # Extract author & title
    author_m = re.search(r"/people/([^/]+)/sounds/\d+/", final_url)
    author = urllib.request.unquote(author_m.group(1)) if author_m else "Freesound CC0 Author"
    title_m = re.search(r"<title>([^<]+)</title>", page_html)
    title = html.unescape(title_m.group(1)).replace("Freesound - ", "").strip() if title_m else note

    ogg_urls = re.findall(r'data-ogg="([^"]+)"', page_html)
    mp3_urls = re.findall(r'data-mp3="([^"]+)"', page_html)

    candidates: list[tuple[str, str]] = []
    if ogg_urls:
        lq_ogg = ogg_urls[0]
        hq_ogg = lq_ogg.replace("-lq.ogg", "-hq.ogg")
        if hq_ogg != lq_ogg:
            candidates.append((hq_ogg, ".ogg"))
        candidates.append((lq_ogg, ".ogg"))
    if mp3_urls:
        lq_mp3 = mp3_urls[0]
        hq_mp3 = lq_mp3.replace("-lq.mp3", "-hq.mp3")
        if hq_mp3 != lq_mp3:
            candidates.append((hq_mp3, ".mp3"))
        candidates.append((lq_mp3, ".mp3"))

    if not candidates:
        raise RuntimeError(f"No preview media URL found on Freesound #{sound_id} ({key})")

    audio_bytes: bytes | None = None
    chosen_url = ""
    chosen_ext = ".ogg"
    for cand_url, cand_ext in candidates:
        try:
            data, _ = _http_get_bytes(cand_url, timeout=20, retries=2)
            if len(data) > 256:
                if cand_ext == ".ogg" and data[:4] != b"OggS":
                    continue
                audio_bytes = data
                chosen_url = cand_url
                chosen_ext = cand_ext
                break
        except Exception:  # noqa: BLE001
            continue

    if audio_bytes is None:
        raise RuntimeError(f"All preview download candidates failed for Freesound #{sound_id} ({key})")

    out_file = raw_dir / f"{key}{chosen_ext}"
    out_file.write_bytes(audio_bytes)
    entry = {
        "key": key,
        "source": "Freesound",
        "source_id": str(sound_id),
        "author": author,
        "title": title,
        "note": note,
        "page_url": final_url,
        "download_url": chosen_url,
        "license": "CC0 1.0 Universal",
        "local_path": str(out_file),
        "size_bytes": len(audio_bytes),
    }
    meta_cache.write_text(json.dumps(entry, ensure_ascii=False, indent=2), encoding="utf-8")
    return entry


def fetch_direct_cc0(item: dict[str, str], raw_dir: Path) -> dict[str, Any]:
    key = item["key"]
    meta_cache = raw_dir / f"{key}.meta.json"
    out_file = raw_dir / f"{key}{item['ext']}"
    if meta_cache.is_file() and out_file.is_file() and out_file.stat().st_size > 256:
        cached = json.loads(meta_cache.read_text(encoding="utf-8"))
        return cached

    data, final_url = _http_get_bytes(item["url"], timeout=20, retries=2)
    if len(data) < 256:
        raise RuntimeError(f"Tiny download ({len(data)} bytes) for {key}")
    out_file.write_bytes(data)

    extracted_files: list[str] = []
    if item["ext"] == ".zip":
        extract_dir = raw_dir / key
        extract_dir.mkdir(parents=True, exist_ok=True)
        with zipfile.ZipFile(out_file, "r") as zf:
            for member in zf.namelist():
                if member.endswith("/") or "__MACOSX" in member:
                    continue
                clean_name = Path(member).name
                if not clean_name:
                    continue
                target = extract_dir / clean_name
                target.write_bytes(zf.read(member))
                extracted_files.append(str(target))

    entry = {
        "key": key,
        "source": "OpenGameArt" if "opengameart.org" in item["url"] else "Wikimedia Commons",
        "source_id": key,
        "author": item["author"],
        "title": item["title"],
        "note": item["title"],
        "page_url": item["page_url"],
        "download_url": final_url,
        "license": item["license"],
        "local_path": str(out_file),
        "extracted_files": extracted_files,
        "size_bytes": len(data),
    }
    meta_cache.write_text(json.dumps(entry, ensure_ascii=False, indent=2), encoding="utf-8")
    return entry


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Fetch verified CC0/PD real-world combat audio recordings.")
    parser.add_argument("--raw-dir", default=str(DEFAULT_RAW_DIR), help="Directory for cached raw CC0 downloads.")
    parser.add_argument("--workers", type=int, default=6, help="Concurrent HTTP download workers.")
    args = parser.parse_args(argv)

    raw_dir = Path(args.raw_dir).resolve()
    raw_dir.mkdir(parents=True, exist_ok=True)

    results: dict[str, dict[str, Any]] = {}
    errors: list[str] = []
    total_jobs = len(FREESOUND_CC0_CATALOG) + len(DIRECT_CC0_CATALOG)
    print(f"[FETCH] Acquiring {total_jobs} verified CC0/PD real-world recordings into {raw_dir} ...")

    pool = concurrent.futures.ThreadPoolExecutor(max_workers=max(1, args.workers))
    try:
        futs: dict[concurrent.futures.Future[dict[str, Any]], str] = {}
        for key, sid, note in FREESOUND_CC0_CATALOG:
            futs[pool.submit(fetch_freesound_cc0, key, sid, note, raw_dir)] = f"{key} (#{sid})"
        for item in DIRECT_CC0_CATALOG:
            futs[pool.submit(fetch_direct_cc0, item, raw_dir)] = item["key"]

        done = 0
        try:
            for fut in concurrent.futures.as_completed(futs, timeout=90):
                label = futs[fut]
                done += 1
                try:
                    entry = fut.result(timeout=5)
                    results[entry["key"]] = entry
                    if done % 15 == 0 or done == total_jobs:
                        print(f"  [FETCH] Completed {done}/{total_jobs} (latest: {entry['key']} {entry['size_bytes']/1024:.1f} KB)")
                except Exception as exc:  # noqa: BLE001
                    errors.append(f"{label}: {exc}")
                    print(f"  [WARN] {label} -> {exc}")
        except concurrent.futures.TimeoutError:
            for fut, label in futs.items():
                if not fut.done():
                    errors.append(f"{label}: global pool timeout (skipped cleanly)")
                    print(f"  [WARN] {label} -> global pool timeout (skipped)")
    finally:
        pool.shutdown(wait=False, cancel_futures=True)

    manifest_path = raw_dir / "raw_manifest.json"
    ordered = {k: results[k] for k in sorted(results)}
    manifest_payload = {
        "total_fetched": len(ordered),
        "total_errors": len(errors),
        "errors": errors,
        "assets": ordered,
    }
    manifest_path.write_text(json.dumps(manifest_payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    total_mb = sum(int(v.get("size_bytes", 0)) for v in ordered.values()) / 1048576.0
    print(f"[FETCH DONE] {len(ordered)}/{total_jobs} verified CC0 assets ({total_mb:.2f} MB), errors={len(errors)}")
    rc = 0 if len(ordered) >= int(total_jobs * 0.85) else 1
    if errors:
        print("[FETCH ERRORS]:")
        for e in errors:
            print("  -", e)
        import sys
        sys.stdout.flush()
        os._exit(rc)
    return rc


if __name__ == "__main__":
    raise SystemExit(main())
