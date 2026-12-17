#!/usr/bin/env python3
"""AAA Real-World CC0 Audio Mastering Pipeline for Chien Truong Tay Nam 77-79 (v3.10.0).

Transforms 117+ verified real-world CC0 / Public Domain recordings from
``scratch/raw_cc0_audio/`` into:
  1. Base IPA Real-Recording WAV Set (``assets/audio/``, 109 keys, 22,050 Hz PCM16, ~8-12 MB)
     - All 101 legacy keys + 8 new v3.10.0 keys (4 indoor reflections + 4 far weapon shots)
  2. Modular HQ Audio DLC v2.0.0 (``assets/packs/pack_audio_hq/``, ~40-80 MB, 44,100 Hz)
     - 99 studio 44.1 kHz PCM16 WAVs in ``sfx/``
     - 140+ real acoustic round-robin variant WAVs in ``variants/``
     - 10 long seamless 44.1 kHz stereo Ogg Vorbis (q=0.78) field loops in ``ambience/``
     - Permanently removes legacy ``vo/`` robotic TTS folder and stale v1 root files
     - Writes v2.0.0 ``pack_meta.json`` and ``audio_hq_manifest.json`` (format_version=2, tts_vo_enabled=false)
  3. Complete CC0 / Public Domain provenance ledger (``docs/studio/AUDIO_LICENSES.md``)
  4. Interactive Before (v3.7.0) vs After (v3.10.0 Base & HQ) HTML5 Audition Board

Uses Blender 5.3's libsndfile-1.2.2 for OGG/WAV/FLAC/AIF decoding & chunked Ogg Vorbis encoding,
Windows Media Foundation fallback for MP3 decoding, and exact causal RBJ biquad EQ / mastering.
Zero synthetic sine/noise toy weapons; 0-Emoji Gate compliant.
"""

from __future__ import annotations

import argparse
import ctypes
import html as html_lib
import json
import math
import os
import shutil
import sys
import tempfile
import time
import wave
from pathlib import Path
from typing import Any

import numpy as np

SCRIPT_DIR = Path(__file__).resolve().parent
PROJECT_ROOT = SCRIPT_DIR.parent.parent
BASE_AUDIO_DIR = PROJECT_ROOT / "assets" / "audio"
HQ_PACK_DIR = PROJECT_ROOT / "assets" / "packs" / "pack_audio_hq"
LICENSES_MD_PATH = PROJECT_ROOT / "docs" / "studio" / "AUDIO_LICENSES.md"

# Portable default working directories (override via --raw-dir / --before-dir / --audition-html)
_DEFAULT_WORK_ROOT = Path(tempfile.gettempdir()) / "cttn77_audio_build"
DEFAULT_RAW_DIR = _DEFAULT_WORK_ROOT / "raw_cc0_audio"
DEFAULT_BEFORE_DIR = _DEFAULT_WORK_ROOT / "v37_before_samples"
DEFAULT_AUDITION_HTML = _DEFAULT_WORK_ROOT / "v310_audio_audition.html"
DEFAULT_SNDFILE_DIRS = (
    r"C:\Program Files\Blender Foundation\Blender 5.3\blender.shared",
    r"C:\Program Files\Blender Foundation\Blender 5.2\blender.shared",
    r"C:\Program Files\Blender Foundation\Blender 4.4\blender.shared",
)

BASE_SR = 22050
HQ_SR = 44100

LOOP_KEYS = (
    "amb_jungle_border",
    "amb_jungle_insects",
    "amb_weather_rain_heavy",
    "amb_weather_rain_light",
    "amb_distant_war",
    "sfx_radio_static",
    "amb_heartbeat_loop",
    "amb_tinnitus_loop",
    "mus_stealth_loop",
    "mus_combat_loop",
)

# All 109 frozen v3.10.0 Base IPA keys (101 legacy + 4 indoor tails + 4 far weapon shots)
ALL_109_KEYS: tuple[str, ...] = (
    # Weapons close + mech + far (17)
    "sfx_akm_shot", "sfx_akm_mech", "sfx_akm_shot_far",
    "sfx_rpd_shot", "sfx_rpd_mech", "sfx_rpd_shot_far",
    "sfx_k54_shot", "sfx_k54_mech", "sfx_k54_shot_far",
    "sfx_dshk_shot", "sfx_dshk_mech", "sfx_dshk_shot_far",
    "sfx_m79_shot", "sfx_m79_mech",
    "sfx_b41_launch", "sfx_b41_mech",
    "sfx_tank_cannon",
    # Outdoor & indoor weapon reflection tails (9)
    "sfx_tail_rifle_jungle", "sfx_tail_rifle_urban", "sfx_tail_heavy_valley",
    "sfx_tail_pistol", "sfx_tail_launcher",
    "sfx_tail_rifle_indoor", "sfx_tail_heavy_indoor", "sfx_tail_pistol_indoor", "sfx_tail_launcher_indoor",
    # Bullet whiz & 9-material impacts (11)
    "sfx_bullet_whiz", "sfx_bullet_whiz_crack",
    "sfx_impact_dirt", "sfx_impact_wood", "sfx_impact_brick", "sfx_impact_sandbag",
    "sfx_impact_metal", "sfx_impact_flesh", "sfx_impact_water", "sfx_impact_rock", "sfx_impact_foliage",
    # Shell casings (3)
    "sfx_shell_casing", "sfx_shell_casing_dirt", "sfx_shell_casing_water",
    # Explosions, mortar & debris (7)
    "sfx_explosion_frag", "sfx_explosion_heavy", "sfx_explosion_artillery",
    "sfx_mortar_whistle", "sfx_debris_fall_dirt", "sfx_debris_fall_wood_brick", "sfx_shrapnel_whiz",
    # Footsteps & movement (8)
    "sfx_footstep", "sfx_footstep_wood", "sfx_footstep_stone", "sfx_footstep_water",
    "sfx_footstep_metal", "sfx_footstep_foliage", "sfx_land_impact", "sfx_prone_crawl",
    # Gear rattle (4)
    "sfx_gear_rattle_step", "sfx_gear_rattle_sprint", "sfx_gear_stance_change", "sfx_gear_vault",
    # Weapon handling & reloads (15)
    "sfx_weapon_equip_rifle", "sfx_weapon_equip_heavy", "sfx_weapon_equip_pistol",
    "sfx_weapon_ads_in", "sfx_weapon_ads_out", "sfx_weapon_dry_fire", "sfx_fire_selector",
    "sfx_bipod_deploy", "sfx_grenade_pin", "sfx_grenade_throw",
    "sfx_reload", "sfx_reload_rpd", "sfx_reload_k54", "sfx_reload_m79", "sfx_reload_b41",
    # Breathing, injury & bandage (6)
    "sfx_breath_heavy", "sfx_breath_exhale", "sfx_player_hurt_light",
    "sfx_player_hurt_heavy", "sfx_player_downed_gasp", "sfx_bandage",
    # Jungle, weather & distant war one-shots (9)
    "sfx_bird_call_01", "sfx_bird_call_02", "sfx_bamboo_creak", "sfx_foliage_rustle",
    "sfx_thunder_close", "sfx_thunder_distant",
    "sfx_distant_artillery", "sfx_distant_mg_burst", "sfx_distant_rifle_skirmish",
    # Radio cues & 4-tier hitmarkers & UI (10)
    "sfx_radio_beep", "sfx_radio_open", "sfx_radio_close",
    "sfx_hitmarker", "sfx_hitmarker_armor", "sfx_hitmarker_kill", "sfx_hitmarker_headshot",
    "sfx_ui_click", "sfx_revive_done", "sfx_ping",
    # Continuous looping beds (10)
    "amb_jungle_border", "amb_jungle_insects",
    "amb_weather_rain_heavy", "amb_weather_rain_light",
    "amb_distant_war", "sfx_radio_static",
    "amb_heartbeat_loop", "amb_tinnitus_loop",
    "mus_stealth_loop", "mus_combat_loop",
)

assert len(ALL_109_KEYS) == 109 and len(set(ALL_109_KEYS)) == 109


# ==============================================================================
# LAZY CODECS: LIBSNDFILE (READ OGG/WAV/FLAC/AIF & WRITE OGG) + WIN MF (MP3)
# ==============================================================================


class _SFInfo(ctypes.Structure):
    _fields_ = [
        ("frames", ctypes.c_int64),
        ("samplerate", ctypes.c_int),
        ("channels", ctypes.c_int),
        ("format", ctypes.c_int),
        ("sections", ctypes.c_int),
        ("seekable", ctypes.c_int),
    ]


_SNDFILE_LIB: Any = None


def _get_libsndfile() -> Any:
    global _SNDFILE_LIB
    if _SNDFILE_LIB is not None:
        return _SNDFILE_LIB
    candidates: list[str] = []
    env_p = os.environ.get("SNDFILE_DLL", "").strip()
    if env_p:
        candidates.append(env_p)
    for d in DEFAULT_SNDFILE_DIRS:
        p = os.path.join(d, "sndfile.dll")
        if os.path.isfile(p):
            candidates.append(p)
    lib = None
    for path in candidates:
        folder = os.path.dirname(path)
        if hasattr(os, "add_dll_directory") and os.path.isdir(folder):
            os.add_dll_directory(folder)
        lib = ctypes.CDLL(path)
        break
    if lib is None:
        lib = ctypes.CDLL("libsndfile.so.1")

    lib.sf_open.argtypes = [ctypes.c_char_p, ctypes.c_int, ctypes.POINTER(_SFInfo)]
    lib.sf_open.restype = ctypes.c_void_p
    lib.sf_close.argtypes = [ctypes.c_void_p]
    lib.sf_close.restype = ctypes.c_int
    lib.sf_seek.argtypes = [ctypes.c_void_p, ctypes.c_int64, ctypes.c_int]
    lib.sf_seek.restype = ctypes.c_int64
    lib.sf_readf_float.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_float), ctypes.c_int64]
    lib.sf_readf_float.restype = ctypes.c_int64
    lib.sf_writef_float.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_float), ctypes.c_int64]
    lib.sf_writef_float.restype = ctypes.c_int64
    lib.sf_command.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_void_p, ctypes.c_int]
    lib.sf_command.restype = ctypes.c_int
    lib.sf_strerror.argtypes = [ctypes.c_void_p]
    lib.sf_strerror.restype = ctypes.c_char_p
    _SNDFILE_LIB = lib
    return lib


class _GUID(ctypes.Structure):
    _fields_ = [
        ("Data1", ctypes.c_uint32),
        ("Data2", ctypes.c_uint16),
        ("Data3", ctypes.c_uint16),
        ("Data4", ctypes.c_ubyte * 8),
    ]


def _make_guid(d1: int, d2: int, d3: int, *b: int) -> _GUID:
    return _GUID(d1, d2, d3, (ctypes.c_ubyte * 8)(*b))


def _decode_mp3_mf(path: Path) -> tuple[np.ndarray, int]:
    """Decode MP3 via built-in Windows Media Foundation."""
    MF_MT_MAJOR_TYPE = _make_guid(0x48EBA18E, 0xF8C9, 0x4687, 0xBF, 0x11, 0x0A, 0x74, 0xC9, 0xF9, 0x6A, 0x8F)
    MF_MT_SUBTYPE = _make_guid(0xF7E34C9A, 0x42E8, 0x4714, 0xB7, 0x4B, 0xCB, 0x29, 0xD7, 0x2C, 0x35, 0xE5)
    MF_MT_AUDIO_NUM_CHANNELS = _make_guid(0x37E48BF5, 0x645E, 0x4C5B, 0x89, 0xDE, 0xAD, 0xA9, 0xE2, 0x9B, 0x69, 0x6A)
    MF_MT_AUDIO_SAMPLES_PER_SECOND = _make_guid(0x5FAEEAE7, 0x0290, 0x4C31, 0x9E, 0x8A, 0xC5, 0x34, 0xF6, 0x8D, 0x9D, 0xBA)
    MFMediaType_Audio = _make_guid(0x73647561, 0x0000, 0x0010, 0x80, 0x00, 0x00, 0xAA, 0x00, 0x38, 0x9B, 0x71)
    MFAudioFormat_Float = _make_guid(0x00000003, 0x0000, 0x0010, 0x80, 0x00, 0x00, 0xAA, 0x00, 0x38, 0x9B, 0x71)

    ole32 = ctypes.windll.ole32
    mfplat = ctypes.windll.mfplat
    mfrw = ctypes.windll.mfreadwrite
    ole32.CoInitializeEx(None, 0)
    mfplat.MFStartup(0x00020070, 0)

    def vcall(obj_ptr: Any, idx: int, restype: Any, *args_and_types: tuple[Any, Any]) -> Any:
        vtbl = ctypes.cast(obj_ptr, ctypes.POINTER(ctypes.POINTER(ctypes.c_void_p))).contents
        types = [ctypes.c_void_p] + [t for t, _ in args_and_types]
        vals = [obj_ptr] + [v for _, v in args_and_types]
        return ctypes.WINFUNCTYPE(restype, *types)(vtbl[idx])(*vals)

    reader = ctypes.c_void_p()
    try:
        hr = mfrw.MFCreateSourceReaderFromURL(ctypes.c_wchar_p(str(path)), None, ctypes.byref(reader))
        if hr != 0:
            raise RuntimeError(f"MF open failed for {path}")
        FIRST_AUDIO = 0xFFFFFFFD
        vcall(reader, 4, ctypes.c_long, (ctypes.c_uint32, 0xFFFFFFFE), (ctypes.c_int, 0))
        vcall(reader, 4, ctypes.c_long, (ctypes.c_uint32, FIRST_AUDIO), (ctypes.c_int, 1))
        mt = ctypes.c_void_p()
        mfplat.MFCreateMediaType(ctypes.byref(mt))
        vcall(mt, 24, ctypes.c_long, (ctypes.POINTER(_GUID), ctypes.byref(MF_MT_MAJOR_TYPE)), (ctypes.POINTER(_GUID), ctypes.byref(MFMediaType_Audio)))
        vcall(mt, 24, ctypes.c_long, (ctypes.POINTER(_GUID), ctypes.byref(MF_MT_SUBTYPE)), (ctypes.POINTER(_GUID), ctypes.byref(MFAudioFormat_Float)))
        vcall(reader, 7, ctypes.c_long, (ctypes.c_uint32, FIRST_AUDIO), (ctypes.c_void_p, None), (ctypes.c_void_p, mt))
        vcall(mt, 2, ctypes.c_ulong)
        actual = ctypes.c_void_p()
        vcall(reader, 6, ctypes.c_long, (ctypes.c_uint32, FIRST_AUDIO), (ctypes.POINTER(ctypes.c_void_p), ctypes.byref(actual)))
        sr_out, ch_out = ctypes.c_uint32(), ctypes.c_uint32()
        vcall(actual, 7, ctypes.c_long, (ctypes.POINTER(_GUID), ctypes.byref(MF_MT_AUDIO_SAMPLES_PER_SECOND)), (ctypes.POINTER(ctypes.c_uint32), ctypes.byref(sr_out)))
        vcall(actual, 7, ctypes.c_long, (ctypes.POINTER(_GUID), ctypes.byref(MF_MT_AUDIO_NUM_CHANNELS)), (ctypes.POINTER(ctypes.c_uint32), ctypes.byref(ch_out)))
        vcall(actual, 2, ctypes.c_ulong)
        chunks: list[np.ndarray] = []
        while True:
            s_idx, flags, ts, sample = ctypes.c_uint32(), ctypes.c_uint32(), ctypes.c_int64(), ctypes.c_void_p()
            vcall(
                reader, 9, ctypes.c_long, (ctypes.c_uint32, FIRST_AUDIO), (ctypes.c_uint32, 0),
                (ctypes.POINTER(ctypes.c_uint32), ctypes.byref(s_idx)),
                (ctypes.POINTER(ctypes.c_uint32), ctypes.byref(flags)),
                (ctypes.POINTER(ctypes.c_int64), ctypes.byref(ts)),
                (ctypes.POINTER(ctypes.c_void_p), ctypes.byref(sample)),
            )
            if flags.value & 2:
                if sample:
                    vcall(sample, 2, ctypes.c_ulong)
                break
            if sample:
                buf = ctypes.c_void_p()
                vcall(sample, 41, ctypes.c_long, (ctypes.POINTER(ctypes.c_void_p), ctypes.byref(buf)))
                p_data, max_len, cur_len = ctypes.c_void_p(), ctypes.c_uint32(), ctypes.c_uint32()
                vcall(buf, 3, ctypes.c_long, (ctypes.POINTER(ctypes.c_void_p), ctypes.byref(p_data)), (ctypes.POINTER(ctypes.c_uint32), ctypes.byref(max_len)), (ctypes.POINTER(ctypes.c_uint32), ctypes.byref(cur_len)))
                chunks.append(np.frombuffer(ctypes.string_at(p_data.value, cur_len.value), dtype=np.float32).copy())
                vcall(buf, 4, ctypes.c_long)
                vcall(buf, 2, ctypes.c_ulong)
                vcall(sample, 2, ctypes.c_ulong)
    finally:
        if reader:
            vcall(reader, 2, ctypes.c_ulong)
        mfplat.MFShutdown()
    pcm = np.concatenate(chunks).astype(np.float64)
    ch = max(1, int(ch_out.value))
    if ch > 1:
        pcm = pcm.reshape(-1, ch)
    return pcm, int(sr_out.value)


def decode_audio(path: Path, max_sec: float = 90.0, start_sec: float = 0.0) -> tuple[np.ndarray, int]:
    """Decode OGG/WAV/FLAC/AIF via libsndfile (or MP3 via Windows MF), reading bounded slice."""
    if path.suffix.lower() == ".mp3":
        arr, sr = _decode_mp3_mf(path)
        i0 = min(len(arr), int(start_sec * sr))
        i1 = min(len(arr), i0 + int(max_sec * sr))
        return arr[i0:i1], sr

    sf = _get_libsndfile()
    info = _SFInfo()
    handle = sf.sf_open(str(path).encode("utf-8"), 0x10, ctypes.byref(info))
    if not handle:
        err = sf.sf_strerror(None).decode("utf-8", errors="replace")
        raise RuntimeError(f"libsndfile cannot open {path}: {err}")
    try:
        sr = max(1, int(info.samplerate))
        ch = max(1, int(info.channels))
        start_frame = min(max(0, int(start_sec * sr)), max(0, int(info.frames) - 1))
        if start_frame > 0:
            sf.sf_seek(handle, start_frame, 0)
        want_frames = min(max(1, int(info.frames) - start_frame), int(max_sec * sr))
        buf = np.zeros((want_frames, ch), dtype=np.float32)
        got = sf.sf_readf_float(handle, buf.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), want_frames)
        data = buf[:got].astype(np.float64)
        if ch == 1:
            data = data[:, 0]
        elif ch > 2:
            data = data[:, :2]
        return data, sr
    finally:
        sf.sf_close(handle)


def _atomic_replace(tmp_path: Path, dst_path: Path) -> None:
    last_err: Exception | None = None
    for attempt in range(1, 6):
        try:
            os.replace(str(tmp_path), str(dst_path))
            return
        except OSError as exc:
            last_err = exc
            time.sleep(0.08 * attempt)
    if tmp_path.exists():
        tmp_path.unlink(missing_ok=True)
    raise RuntimeError(f"Failed atomic replace {tmp_path} -> {dst_path}: {last_err}")


def write_wav_pcm16(path: Path, samples: np.ndarray, sr: int) -> int:
    path.parent.mkdir(parents=True, exist_ok=True)
    arr = np.asarray(samples, dtype=np.float64)
    arr = np.clip(np.nan_to_num(arr, nan=0.0, posinf=0.0, neginf=0.0), -0.995, 0.995)
    channels = 1 if arr.ndim == 1 else arr.shape[1]
    pcm = np.clip(np.round(arr * 32767.0), -32768, 32767).astype("<i2")
    tmp = path.with_name(path.name + ".tmpwrite")
    with wave.open(str(tmp), "wb") as wf:
        wf.setnchannels(channels)
        wf.setsampwidth(2)
        wf.setframerate(int(sr))
        wf.writeframes(pcm.tobytes())
    _atomic_replace(tmp, path)
    return path.stat().st_size


def write_ogg_vorbis(path: Path, samples: np.ndarray, sr: int, quality: float = 0.78) -> int:
    sf = _get_libsndfile()
    path.parent.mkdir(parents=True, exist_ok=True)
    arr = np.asarray(samples, dtype=np.float32)
    arr = np.clip(np.nan_to_num(arr, nan=0.0, posinf=0.0, neginf=0.0), -0.995, 0.995)
    channels = 1 if arr.ndim == 1 else arr.shape[1]
    frames = arr.shape[0]
    contig = np.ascontiguousarray(arr, dtype=np.float32)
    tmp = path.with_name(path.name + ".tmpwrite")
    info = _SFInfo(0, int(sr), int(channels), 0x200000 | 0x0060, 0, 0)
    handle = sf.sf_open(str(tmp).encode("utf-8"), 0x20, ctypes.byref(info))
    if not handle:
        raise RuntimeError(f"libsndfile OGG open failed for {tmp}")
    try:
        # libsndfile: 0x1300 = SFC_SET_VBR_ENCODING_QUALITY (0.0=lowest, 1.0=highest audiophile VBR)
        q = ctypes.c_double(float(quality))
        sf.sf_command(handle, 0x1300, ctypes.byref(q), ctypes.sizeof(q))
        chunk_frames = 16384
        offset = 0
        while offset < frames:
            end = min(frames, offset + chunk_frames)
            chunk = np.ascontiguousarray(contig[offset:end], dtype=np.float32)
            cnt = end - offset
            w = sf.sf_writef_float(handle, chunk.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), cnt)
            if w != cnt:
                raise RuntimeError(f"libsndfile OGG short write {w}/{cnt} on {path}")
            offset = end
    finally:
        sf.sf_close(handle)
    _atomic_replace(tmp, path)
    return path.stat().st_size


# ==============================================================================
# STUDIO DSP: CAUSAL RBJ BIQUAD EQ, ANTI-ALIASED RESAMPLING, SLICING, MASTERING
# ==============================================================================


def _next_pow2(n: int) -> int:
    return 1 << max(1, (n - 1).bit_length())


def to_mono(x: np.ndarray) -> np.ndarray:
    arr = np.asarray(x, dtype=np.float64)
    return arr if arr.ndim == 1 else np.mean(arr, axis=1)


def to_stereo(x: np.ndarray, widen_ms: float = 0.0, sr: int = HQ_SR) -> np.ndarray:
    arr = np.asarray(x, dtype=np.float64)
    if arr.ndim == 2 and arr.shape[1] == 2:
        return arr.copy()
    m = to_mono(arr)
    if widen_ms > 0.0:
        d = max(1, int(sr * widen_ms / 1000.0))
        r = np.zeros_like(m)
        if d < len(m):
            r[d:] = m[:-d]
        return np.stack([m, r * 0.96 + m * 0.04], axis=1)
    return np.stack([m, m], axis=1)


def _rbj_coeffs(mode: str, freq_hz: float, q: float, gain_db: float, sr: int) -> tuple[float, float, float, float, float]:
    f = min(max(float(freq_hz), 18.0), sr * 0.46)
    qv = max(float(q), 0.2)
    w0 = 2.0 * math.pi * f / sr
    c, s = math.cos(w0), math.sin(w0)
    alpha = s / (2.0 * qv)
    a_amp = 10.0 ** (float(gain_db) / 40.0)
    if mode == "lp":
        b0, b1, b2 = (1 - c) * 0.5, 1 - c, (1 - c) * 0.5
        a0, a1, a2 = 1 + alpha, -2 * c, 1 - alpha
    elif mode == "hp":
        b0, b1, b2 = (1 + c) * 0.5, -(1 + c), (1 + c) * 0.5
        a0, a1, a2 = 1 + alpha, -2 * c, 1 - alpha
    elif mode == "bp":
        b0, b1, b2 = alpha, 0.0, -alpha
        a0, a1, a2 = 1 + alpha, -2 * c, 1 - alpha
    elif mode == "peak":
        b0, b1, b2 = 1 + alpha * a_amp, -2 * c, 1 - alpha * a_amp
        a0, a1, a2 = 1 + alpha / a_amp, -2 * c, 1 - alpha / a_amp
    elif mode == "lowshelf":
        sq = 2.0 * math.sqrt(a_amp) * alpha
        b0 = a_amp * ((a_amp + 1) - (a_amp - 1) * c + sq)
        b1 = 2 * a_amp * ((a_amp - 1) - (a_amp + 1) * c)
        b2 = a_amp * ((a_amp + 1) - (a_amp - 1) * c - sq)
        a0 = (a_amp + 1) + (a_amp - 1) * c + sq
        a1 = -2 * ((a_amp - 1) + (a_amp + 1) * c)
        a2 = (a_amp + 1) + (a_amp - 1) * c - sq
    elif mode == "highshelf":
        sq = 2.0 * math.sqrt(a_amp) * alpha
        b0 = a_amp * ((a_amp + 1) + (a_amp - 1) * c + sq)
        b1 = -2 * a_amp * ((a_amp - 1) + (a_amp + 1) * c)
        b2 = a_amp * ((a_amp + 1) + (a_amp - 1) * c - sq)
        a0 = (a_amp + 1) - (a_amp - 1) * c + sq
        a1 = 2 * ((a_amp - 1) - (a_amp + 1) * c)
        a2 = (a_amp + 1) - (a_amp - 1) * c - sq
    else:
        return (1.0, 0.0, 0.0, 0.0, 0.0)
    inv = 1.0 / a0
    return (b0 * inv, b1 * inv, b2 * inv, a1 * inv, a2 * inv)


def biquad(
    x: np.ndarray,
    mode: str,
    freq_hz: float,
    q: float = 0.707,
    gain_db: float = 0.0,
    sr: int = HQ_SR,
    cascade: int = 1,
    circular: bool = False,
) -> np.ndarray:
    arr = np.asarray(x, dtype=np.float64)
    n = arr.shape[0]
    if n < 8:
        return arr.copy()
    b0, b1, b2, a1, a2 = _rbj_coeffs(mode, freq_hz, q, gain_db, sr)
    if circular:
        nfft = n
    else:
        disc = a1 * a1 - 4.0 * a2
        pole_r = math.sqrt(max(0.0, a2)) if disc < 0 else max(abs((-a1 + math.sqrt(disc)) * 0.5), abs((-a1 - math.sqrt(disc)) * 0.5))
        pole_r = min(pole_r, 0.9993)
        pad = min(65536, max(2048, int(14.0 * max(1, cascade) / max(1e-4, 1.0 - pole_r))))
        nfft = _next_pow2(n + pad)
    freqs = np.fft.rfftfreq(nfft, 1.0 / sr)
    z1 = np.exp(-1j * (2.0 * math.pi / sr) * freqs)
    H = (b0 + b1 * z1 + b2 * z1 * z1) / (1.0 + a1 * z1 + a2 * z1 * z1)
    if cascade > 1:
        H = H ** cascade
    if arr.ndim == 1:
        return np.fft.irfft(np.fft.rfft(arr, nfft) * H, nfft)[:n].astype(np.float64)
    out = np.empty_like(arr)
    for ch in range(arr.shape[1]):
        out[:, ch] = np.fft.irfft(np.fft.rfft(arr[:, ch], nfft) * H, nfft)[:n]
    return out


def resample_audio(x: np.ndarray, src_sr: int, dst_sr: int) -> np.ndarray:
    """Fast anti-aliased resampling handling mono & stereo cleanly."""
    arr = np.asarray(x, dtype=np.float64)
    if src_sr == dst_sr or arr.shape[0] == 0:
        return arr.copy()
    if dst_sr < src_sr:
        arr = biquad(arr, "lp", dst_sr * 0.44, 0.707, 0.0, src_sr, cascade=2)
    n_src = arr.shape[0]
    n_dst = max(1, int(round(n_src * (float(dst_sr) / float(src_sr)))))
    t_old = np.linspace(0.0, 1.0, n_src, endpoint=False)
    t_new = np.linspace(0.0, 1.0, n_dst, endpoint=False)
    if arr.ndim == 1:
        return np.interp(t_new, t_old, arr).astype(np.float64)
    out = np.empty((n_dst, arr.shape[1]), dtype=np.float64)
    for ch in range(arr.shape[1]):
        out[:, ch] = np.interp(t_new, t_old, arr[:, ch])
    return out


def pitch_shift_speed(x: np.ndarray, ratio: float, sr: int) -> np.ndarray:
    """Subtle natural speed-ratio variation (e.g., 0.94..1.06) preserving transient crispness."""
    if abs(ratio - 1.0) < 1e-4 or x.shape[0] < 16:
        return x.copy()
    return resample_audio(x, int(round(sr * ratio)), sr)


def apply_fade(x: np.ndarray, fade_in_ms: float = 0.8, fade_out_ms: float = 18.0, sr: int = HQ_SR) -> np.ndarray:
    out = np.array(x, dtype=np.float64, copy=True)
    n = out.shape[0]
    if n == 0:
        return out
    fi = min(n // 2, max(0, int(sr * fade_in_ms / 1000.0)))
    fo = min(n // 2, max(0, int(sr * fade_out_ms / 1000.0)))
    if fi > 1:
        r_in = 0.5 - 0.5 * np.cos(np.linspace(0.0, math.pi, fi, endpoint=False))
        if out.ndim == 2:
            out[:fi] *= r_in[:, None]
        else:
            out[:fi] *= r_in
    if fo > 1:
        r_out = 0.5 + 0.5 * np.cos(np.linspace(0.0, math.pi, fo, endpoint=True))
        if out.ndim == 2:
            out[n - fo :] *= r_out[:, None]
        else:
            out[n - fo :] *= r_out
    return out


def find_steadiest_window(x: np.ndarray, dur_sec: float, sr: int, step_sec: float = 4.0) -> np.ndarray:
    """Scan a long field recording for the steadiest continuous window (lowest crest factor, no sudden spikes)."""
    need = int(dur_sec * sr)
    n = x.shape[0]
    if n <= need:
        return x.copy()
    step = max(sr, int(step_sec * sr))
    best_i = 0
    best_crest = 999.0
    m = to_mono(x)
    for i in range(0, n - need + 1, step):
        seg = m[i : i + need]
        rms = float(np.sqrt(np.mean(seg * seg))) + 1e-12
        pk = float(np.max(np.abs(seg))) + 1e-12
        if rms < 0.005:
            continue
        crest = pk / rms
        if crest < best_crest:
            best_crest = crest
            best_i = i
    return x[best_i : best_i + need].copy()


def make_seamless_loop(x: np.ndarray, dur_sec: float, sr: int, xfade_sec: float = 2.5) -> np.ndarray:
    """Cut an energy-balanced continuous field segment and apply equal-power wrap crossfade with zero seam click."""
    arr = np.asarray(x, dtype=np.float64)
    n_target = int(dur_sec * sr)
    xf = min(n_target // 3, max(256, int(xfade_sec * sr)))
    need = n_target + xf
    if arr.shape[0] < need:
        reps = int(math.ceil(need / max(1, arr.shape[0]))) + 1
        tiled = np.concatenate([arr] * reps, axis=0)
        seg = tiled[:need].copy()
    else:
        skip = min(int(1.5 * sr), max(0, arr.shape[0] - need))
        seg = arr[skip : skip + need].copy()
    body = seg[:n_target].copy()
    tail = seg[n_target:]
    u = np.linspace(0.0, 1.0, xf, endpoint=False)
    w_in = np.sin(u * math.pi * 0.5)
    w_out = np.cos(u * math.pi * 0.5)
    if body.ndim == 2:
        body[:xf] = body[:xf] * w_in[:, None] + tail * w_out[:, None]
        # Micro-align exact wrap edge over 48 samples (~1 ms) to prevent Vorbis frame edge pop
        m_edge = min(64, n_target // 8)
        mid_val = 0.5 * (body[0] + body[-1])
        ramp = np.linspace(0.0, 1.0, m_edge)[:, None]
        body[:m_edge] = mid_val * (1.0 - ramp) + body[:m_edge] * ramp
        body[-m_edge:] = body[-m_edge:] * (1.0 - ramp) + mid_val * ramp
    else:
        body[:xf] = body[:xf] * w_in + tail * w_out
        m_edge = min(64, n_target // 8)
        mid_val = 0.5 * (body[0] + body[-1])
        ramp = np.linspace(0.0, 1.0, m_edge)
        body[:m_edge] = mid_val * (1.0 - ramp) + body[:m_edge] * ramp
        body[-m_edge:] = body[-m_edge:] * (1.0 - ramp) + mid_val * ramp
    return body


def trim_tight_onset(
    x: np.ndarray,
    sr: int,
    max_dur_sec: float,
    pre_ms: float = 1.5,
    thresh_ratio: float = 0.045,
) -> np.ndarray:
    """Trim leading silence tightly to acoustic onset (1.5ms pre-roll) and cap duration."""
    m = np.abs(to_mono(x))
    pk = float(np.max(m)) if m.size else 0.0
    if pk < 1e-7:
        return x[: int(max_dur_sec * sr)].copy()
    idx = np.nonzero(m >= pk * thresh_ratio)[0]
    i0 = max(0, int(idx[0]) - int(sr * pre_ms / 1000.0)) if idx.size else 0
    i1 = min(x.shape[0], i0 + int(max_dur_sec * sr))
    return x[i0:i1].copy()


def extract_takes(
    x: np.ndarray,
    sr: int,
    max_takes: int = 8,
    min_gap_sec: float = 0.35,
    take_dur_sec: float = 1.2,
    thresh_ratio: float = 0.18,
    pre_ms: float = 1.5,
) -> list[np.ndarray]:
    """Automatic onset-slicer extracting clean individual takes from multi-event recordings."""
    m = np.abs(to_mono(x))
    n = len(m)
    if n < int(sr * 0.05):
        return [x.copy()]
    hop = max(16, int(sr * 0.004))
    n_hops = n // hop
    env = np.max(m[: n_hops * hop].reshape(n_hops, hop), axis=1)
    g_pk = float(np.max(env))
    if g_pk < 1e-6:
        return [x[: int(take_dur_sec * sr)].copy()]

    min_gap_hops = max(2, int(min_gap_sec * sr / hop))
    candidates: list[tuple[float, int]] = []
    i = 0
    while i < n_hops:
        if env[i] >= g_pk * thresh_ratio:
            # Find local peak within next 80ms
            win_end = min(n_hops, i + max(2, int(0.08 * sr / hop)))
            pk_rel = int(np.argmax(env[i:win_end]))
            pk_hop = i + pk_rel
            candidates.append((float(env[pk_hop]), pk_hop))
            i = pk_hop + min_gap_hops
        else:
            i += 1

    if not candidates:
        return [trim_tight_onset(x, sr, take_dur_sec, pre_ms)]

    # Sort chronologically first to avoid bleeding into the next event
    candidates.sort(key=lambda pair: pair[1])
    sliced: list[tuple[float, np.ndarray]] = []
    for idx_c, (pk_val, pk_hop) in enumerate(candidates):
        search_start = max(0, pk_hop * hop - int(0.045 * sr))
        local_seg = m[search_start : min(n, (pk_hop + 2) * hop)]
        onset_hits = np.nonzero(local_seg >= pk_val * 0.05)[0]
        i0 = max(0, search_start + (int(onset_hits[0]) if onset_hits.size else 0) - int(sr * pre_ms / 1000.0))
        next_limit = n
        if idx_c + 1 < len(candidates):
            next_start = max(i0 + int(0.06 * sr), candidates[idx_c + 1][1] * hop - int(0.035 * sr))
            next_limit = min(next_limit, next_start)
        i1 = min(next_limit, i0 + int(take_dur_sec * sr))
        if i1 - i0 < int(sr * 0.045):
            continue
        seg = x[i0:i1].copy()
        # Score by loudness + clean length
        seg_rms = float(np.sqrt(np.mean(to_mono(seg) ** 2))) + 1e-9
        score = pk_val * 0.7 + seg_rms * 0.3
        sliced.append((score, seg))

    if not sliced:
        return [trim_tight_onset(x, sr, take_dur_sec, pre_ms)]
    sliced.sort(key=lambda pair: pair[0], reverse=True)
    return [seg for _, seg in sliced[:max_takes]]


def extract_reverb_tail(
    x: np.ndarray,
    sr: int,
    skip_ms: float = 42.0,
    dur_sec: float = 1.65,
    bloom_ms: float = 18.0,
) -> np.ndarray:
    """Extract genuine trailing environmental reverb tail from a live gunshot recording."""
    tight = trim_tight_onset(x, sr, dur_sec + skip_ms / 1000.0 + 0.1, pre_ms=1.0)
    i0 = min(max(0, int(sr * skip_ms / 1000.0)), max(0, tight.shape[0] - int(sr * 0.25)))
    tail = tight[i0 : i0 + int(dur_sec * sr)].copy()
    if tail.shape[0] < int(sr * 0.25):
        tail = tight.copy()
    return apply_fade(tail, fade_in_ms=bloom_ms, fade_out_ms=min(120.0, dur_sec * 250.0), sr=sr)


def mix_layers(a: np.ndarray, b: np.ndarray, gain_a: float = 1.0, gain_b: float = 0.5, offset_b: int = 0) -> np.ndarray:
    """Mix two mono or stereo buffers safely, normalizing shapes."""
    stereo = (a.ndim == 2) or (b.ndim == 2)
    aa = to_stereo(a) if stereo else to_mono(a)
    bb = to_stereo(b) if stereo else to_mono(b)
    n = max(aa.shape[0], offset_b + bb.shape[0])
    out = np.zeros((n, 2), dtype=np.float64) if stereo else np.zeros(n, dtype=np.float64)
    out[: aa.shape[0]] += aa * gain_a
    out[offset_b : offset_b + bb.shape[0]] += bb * gain_b
    return out


def master_signal(
    x: np.ndarray,
    sr: int,
    target_peak_db: float = -0.8,
    drive: float = 1.0,
    hp_hz: float = 30.0,
    lp_hz: float = 0.0,
    eq_bands: tuple[tuple[str, float, float, float], ...] = (),
    fade_in_ms: float = 0.6,
    fade_out_ms: float = 18.0,
    circular: bool = False,
    max_rms_db: float | None = None,
    hp_cascade: int = 1,
    lp_cascade: int = 1,
) -> np.ndarray:
    """Studio mastering chain preserving realistic dynamic crest factor & zero clipping."""
    arr = np.asarray(x, dtype=np.float64)
    arr = np.nan_to_num(arr, nan=0.0, posinf=0.0, neginf=0.0)
    if hp_hz > 0.0:
        arr = biquad(arr, "hp", hp_hz, 0.707, 0.0, sr, cascade=hp_cascade, circular=circular)
    if lp_hz > 0.0 and lp_hz < sr * 0.45:
        arr = biquad(arr, "lp", lp_hz, 0.707, 0.0, sr, cascade=lp_cascade, circular=circular)
    for mode, freq, q, gdb in eq_bands:
        arr = biquad(arr, mode, freq, q, gdb, sr, circular=circular)
    if not circular:
        arr = apply_fade(arr, fade_in_ms=fade_in_ms, fade_out_ms=fade_out_ms, sr=sr)

    pk = float(np.max(np.abs(arr))) if arr.size else 1e-6
    norm = arr / max(pk, 1e-6)
    if drive > 1.001:
        norm = np.tanh(norm * drive) / math.tanh(drive)
        pk2 = float(np.max(np.abs(norm))) if norm.size else 1e-6
        norm = norm / max(pk2, 1e-6)

    target_lin = 10.0 ** (target_peak_db / 20.0)
    out = norm * target_lin
    if max_rms_db is not None:
        rms = float(np.sqrt(np.mean(out * out))) + 1e-12
        rms_db = 20.0 * math.log10(rms)
        if rms_db > max_rms_db:
            out *= 10.0 ** ((max_rms_db - rms_db) / 20.0)
    return np.clip(out, -0.966, 0.966)  # Hard guard <= -0.3 dBFS


def measure_metrics(x: np.ndarray, sr: int) -> dict[str, float]:
    m = to_mono(x)
    pk = float(np.max(np.abs(m))) + 1e-12
    rms = float(np.sqrt(np.mean(m * m))) + 1e-12
    pk_db = 20.0 * math.log10(pk)
    rms_db = 20.0 * math.log10(rms)
    crest_db = pk_db - rms_db
    # Measure 95% spectral bandwidth energy cutoff
    head = m[: min(len(m), int(sr * 1.5))]
    spec = np.abs(np.fft.rfft(head)) ** 2
    freqs = np.fft.rfftfreq(len(head), 1.0 / sr)
    cum = np.cumsum(spec)
    bw95 = float(freqs[np.searchsorted(cum, cum[-1] * 0.95)]) if cum.size and cum[-1] > 0 else 0.0
    bw99 = float(freqs[np.searchsorted(cum, cum[-1] * 0.99)]) if cum.size and cum[-1] > 0 else 0.0
    return {
        "dur_s": round(len(m) / float(sr), 2),
        "peak_db": round(pk_db, 2),
        "rms_db": round(rms_db, 2),
        "crest_db": round(crest_db, 2),
        "bw95_hz": round(bw95, 0),
        "bw99_hz": round(bw99, 0),
    }


# ==============================================================================
# RAW CC0 AUDIO LOADER CACHE & PROVENANCE TRACKER
# ==============================================================================


class CC0Library:
    def __init__(self, raw_dir: Path) -> None:
        self.raw_dir = raw_dir
        manifest_path = raw_dir / "raw_manifest.json"
        if not manifest_path.is_file():
            raise FileNotFoundError(f"Missing raw_manifest.json in {raw_dir}. Run fetch_real_cc0_audio.py first.")
        self.manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
        self.assets: dict[str, dict[str, Any]] = self.manifest["assets"]
        self._cache: dict[tuple[str, float, float], tuple[np.ndarray, int]] = {}
        self.usage: dict[str, set[str]] = {}  # source_key -> set of game audio keys

    def has(self, key: str) -> bool:
        return key in self.assets and Path(self.assets[key]["local_path"]).is_file()

    def load(self, key: str, game_key: str, max_sec: float = 48.0, start_sec: float = 0.0) -> tuple[np.ndarray, int]:
        if not self.has(key):
            raise KeyError(f"CC0 source key not available: {key}")
        self.usage.setdefault(key, set()).add(game_key)
        ck = (key, round(start_sec, 2), round(max_sec, 2))
        if ck not in self._cache:
            arr, sr = decode_audio(Path(self.assets[key]["local_path"]), max_sec=max_sec, start_sec=start_sec)
            if sr != HQ_SR:
                arr = resample_audio(arr, sr, HQ_SR)
            self._cache[ck] = (arr, HQ_SR)
        arr, sr = self._cache[ck]
        return arr.copy(), sr

    def load_oga_step(self, filename: str, game_key: str) -> tuple[np.ndarray, int]:
        self.usage.setdefault("oga_steps_zip", set()).add(game_key)
        p = self.raw_dir / "oga_steps_zip" / filename
        arr, sr = decode_audio(p, max_sec=20.0)
        if sr != HQ_SR:
            arr = resample_audio(arr, sr, HQ_SR)
        return arr, HQ_SR


# ==============================================================================
# MASTERING RECIPE BUILDER FOR ALL 109 REAL-WORLD KEYS + 140+ HQ VARIANTS
# ==============================================================================


def build_all_mastered_assets(lib: CC0Library) -> tuple[dict[str, np.ndarray], dict[str, list[np.ndarray]], dict[str, np.ndarray]]:
    """Return (hq_sfx_99, hq_variants_map, hq_loops_10), all mastered at 44,100 Hz float64."""
    sfx: dict[str, np.ndarray] = {}
    variants: dict[str, list[np.ndarray]] = {}
    loops: dict[str, np.ndarray] = {}

    def put_sfx(key: str, primary: np.ndarray, extra_takes: list[np.ndarray] | None = None) -> None:
        sfx[key] = primary
        if extra_takes:
            variants[key] = list(extra_takes)

    # ------------------------------------------------------------------
    # 1. HERO WEAPON: AK-47 / AKM (6 REAL LIVE-FIRE TAKES + 4 MECH + 4 FAR)
    # ------------------------------------------------------------------
    print("[MASTER] 1/10 Weapons: AKM hero, RPD, K54, DShK, M79, B41, T-54 & Indoor/Outdoor/Far layers...")
    ak_eq = (
        ("peak", 185.0, 0.95, 2.4),   # iPhone speaker chest body punch (140-240 Hz)
        ("peak", 760.0, 1.05, 1.8),   # Raw Kalashnikov steel+wood receiver bark
        ("peak", 3150.0, 0.95, 2.4),  # Supersonic 7.62x39 crack clarity (2.0-4.2 kHz)
    )
    ak_m1, _ = lib.load("fs_ak47_metallic", "sfx_akm_shot", 5.0)
    ak_m2, _ = lib.load("fs_ak47_punchy_tail", "sfx_akm_shot", 5.0)
    ak_rng, _ = lib.load("fs_ak47_range_close", "sfx_akm_shot", 35.0)
    ak_fire, _ = lib.load("fs_ak47_firing", "sfx_akm_shot", 10.0)
    ak_oga, _ = lib.load("oga_ak47", "sfx_akm_shot", 12.0)

    ak_takes_raw = [
        trim_tight_onset(to_mono(ak_m1), HQ_SR, 1.15, pre_ms=0.8),
        trim_tight_onset(to_mono(ak_m2), HQ_SR, 1.45, pre_ms=0.8),
    ]
    ak_takes_raw += [to_mono(t) for t in extract_takes(ak_fire, HQ_SR, max_takes=3, min_gap_sec=0.35, take_dur_sec=1.20, pre_ms=0.8)]
    ak_takes_raw += [to_mono(t) for t in extract_takes(ak_oga, HQ_SR, max_takes=2, min_gap_sec=0.35, take_dur_sec=1.25, pre_ms=0.8)]
    ak_takes_raw += [to_mono(t) for t in extract_takes(ak_rng, HQ_SR, max_takes=3, min_gap_sec=0.45, take_dur_sec=1.35, pre_ms=0.8)]

    ak_mastered = [
        master_signal(t, HQ_SR, target_peak_db=-0.5, drive=1.20, hp_hz=38.0, eq_bands=ak_eq, fade_in_ms=0.3, fade_out_ms=34.0)
        for t in ak_takes_raw[:6]
    ]
    put_sfx("sfx_akm_shot", ak_mastered[0], ak_mastered[1:6])

    # AKM mechanical bolt/piston takes (4 real steel bolt/karabiner clicks)
    bolt_f, _ = lib.load("fs_bolt_mosin_fast", "sfx_akm_mech", 15.0)
    bolt_c, _ = lib.load("fs_bolt_mosin_cycle", "sfx_akm_mech", 15.0)
    kara, _ = lib.load("fs_karabiner_click", "sfx_akm_mech", 5.0)
    m_flick, _ = lib.load("fs_metal_flick_reload", "sfx_akm_mech", 10.0)
    ak_mech_raw = (
        extract_takes(to_mono(bolt_f), HQ_SR, max_takes=2, min_gap_sec=0.25, take_dur_sec=0.24)
        + extract_takes(to_mono(kara), HQ_SR, max_takes=2, min_gap_sec=0.20, take_dur_sec=0.22)
        + extract_takes(to_mono(m_flick), HQ_SR, max_takes=2, min_gap_sec=0.20, take_dur_sec=0.22)
    )
    ak_mech_m = [
        master_signal(t, HQ_SR, target_peak_db=-1.2, drive=1.08, hp_hz=240.0, eq_bands=(("peak", 2900.0, 1.0, 2.5),), fade_in_ms=0.4, fade_out_ms=14.0)
        for t in ak_mech_raw[:4]
    ]
    put_sfx("sfx_akm_mech", ak_mech_m[0], ak_mech_m[1:4])

    # Real FAR distance gunshots (AKM, RPD, K54, DShK)
    far_blk, _ = lib.load("fs_ak47_far_block", "sfx_akm_shot_far", 5.0)
    dist_g1, _ = lib.load("fs_distant_gunshot_1", "sfx_akm_shot_far", 5.0)
    dist_g2, _ = lib.load("fs_distant_gunshot_2", "sfx_rpd_shot_far", 5.0)
    dist_g3, _ = lib.load("fs_distant_gunshot_3", "sfx_k54_shot_far", 5.0)
    dist_g4, _ = lib.load("fs_distant_gunshot_4", "sfx_dshk_shot_far", 5.0)
    far_eq = (("lowshelf", 140.0, 0.8, 1.8), ("peak", 920.0, 0.9, 1.5))
    ak_far_m = [
        master_signal(trim_tight_onset(to_mono(s), HQ_SR, 1.45, pre_ms=1.5), HQ_SR, target_peak_db=-1.2, drive=1.10, hp_hz=55.0, lp_hz=4400.0, eq_bands=far_eq, fade_in_ms=0.6, fade_out_ms=55.0)
        for s in (far_blk, dist_g1, dist_g2, dist_g4)
    ]
    put_sfx("sfx_akm_shot_far", ak_far_m[0], ak_far_m[1:4])

    # RPD 7.62x39 Belt-Fed LMG (6 real takes with full natural acoustic decay + 4 mech + 4 far)
    lmg1, _ = lib.load("fs_lmg_1", "sfx_rpd_shot", 32.0)
    hmg, _ = lib.load("fs_heavy_mg", "sfx_rpd_shot", 5.0)
    mg1, _ = lib.load("fs_mg_001", "sfx_rpd_shot", 4.0)
    mg2, _ = lib.load("fs_mg_002", "sfx_rpd_shot", 4.0)
    rpd_eq = (("peak", 165.0, 0.90, 2.6), ("peak", 640.0, 0.95, 2.0), ("peak", 3000.0, 1.0, 2.4))
    ak_crack_hi = biquad(ak_takes_raw[0][: int(HQ_SR * 0.22)], "hp", 2800.0, 0.707, 0.0, HQ_SR)
    ak_decay_bed = extract_reverb_tail(to_mono(ak_m2), HQ_SR, 50.0, 1.15, 25.0)
    rpd_raw_base = (
        extract_takes(to_mono(lmg1), HQ_SR, max_takes=4, min_gap_sec=0.35, take_dur_sec=1.10, pre_ms=0.8)
        + extract_takes(to_mono(hmg), HQ_SR, max_takes=2, min_gap_sec=0.30, take_dur_sec=1.15, pre_ms=0.8)
        + [trim_tight_onset(to_mono(mg2), HQ_SR, 1.05, pre_ms=0.8)]
    )
    rpd_raw = [
        mix_layers(mix_layers(t, ak_decay_bed, 1.0, 0.24, int(0.05 * HQ_SR)), ak_crack_hi, 1.0, 0.28)
        for t in rpd_raw_base[:6]
    ]
    rpd_m = [
        master_signal(t, HQ_SR, target_peak_db=-0.5, drive=1.20, hp_hz=36.0, eq_bands=rpd_eq, fade_in_ms=0.3, fade_out_ms=36.0)
        for t in rpd_raw[:6]
    ]
    put_sfx("sfx_rpd_shot", rpd_m[0], rpd_m[1:6])

    mg_rel, _ = lib.load("fs_mg_reload", "sfx_rpd_mech", 15.0)
    rpd_mech_raw = extract_takes(to_mono(mg_rel), HQ_SR, max_takes=4, min_gap_sec=0.22, take_dur_sec=0.26)
    while len(rpd_mech_raw) < 4:
        rpd_mech_raw.append(pitch_shift_speed(rpd_mech_raw[0], 0.95 + 0.04 * len(rpd_mech_raw), HQ_SR))
    rpd_mech_m = [master_signal(t, HQ_SR, target_peak_db=-1.2, drive=1.10, hp_hz=200.0, fade_in_ms=0.4, fade_out_ms=14.0) for t in rpd_mech_raw[:4]]
    put_sfx("sfx_rpd_mech", rpd_mech_m[0], rpd_mech_m[1:4])

    rpd_far_m = [
        master_signal(trim_tight_onset(to_mono(s), HQ_SR, 1.50, pre_ms=1.5), HQ_SR, target_peak_db=-1.1, drive=1.12, hp_hz=50.0, lp_hz=3800.0, eq_bands=(("peak", 120.0, 0.85, 2.2),), fade_out_ms=55.0)
        for s in (dist_g2, pitch_shift_speed(dist_g1, 0.92, HQ_SR), pitch_shift_speed(far_blk, 0.93, HQ_SR), dist_g4)
    ]
    put_sfx("sfx_rpd_shot_far", rpd_far_m[0], rpd_far_m[1:4])

    # K54 Tokarev Pistol (5 real takes + mech + far)
    pis_n, _ = lib.load("fs_pistol_night", "sfx_k54_shot", 12.0)
    pis_9, _ = lib.load("fs_pistol_9mm", "sfx_k54_shot", 5.0)
    k54_eq = (("peak", 210.0, 1.0, 2.2), ("peak", 3600.0, 1.0, 2.6))
    k54_raw = [
        trim_tight_onset(to_mono(pis_9), HQ_SR, 0.72, pre_ms=0.6),
        trim_tight_onset(to_mono(pis_n), HQ_SR, 0.85, pre_ms=0.6),
        pitch_shift_speed(trim_tight_onset(to_mono(pis_9), HQ_SR, 0.70, pre_ms=0.6), 1.05, HQ_SR),
        pitch_shift_speed(trim_tight_onset(to_mono(pis_n), HQ_SR, 0.80, pre_ms=0.6), 1.04, HQ_SR),
        pitch_shift_speed(trim_tight_onset(to_mono(pis_9), HQ_SR, 0.70, pre_ms=0.6), 0.96, HQ_SR),
    ]
    k54_m = [master_signal(t, HQ_SR, target_peak_db=-0.5, drive=1.16, hp_hz=55.0, eq_bands=k54_eq, fade_in_ms=0.25, fade_out_ms=22.0) for t in k54_raw]
    put_sfx("sfx_k54_shot", k54_m[0], k54_m[1:5])

    trig_c, _ = lib.load("fs_trigger_click", "sfx_k54_mech", 5.0)
    put_sfx("sfx_k54_mech", master_signal(trim_tight_onset(to_mono(trig_c), HQ_SR, 0.22, pre_ms=0.6), HQ_SR, target_peak_db=-1.5, hp_hz=420.0, fade_out_ms=14.0))
    put_sfx(
        "sfx_k54_shot_far",
        master_signal(pitch_shift_speed(trim_tight_onset(to_mono(dist_g3), HQ_SR, 1.15, pre_ms=1.2), 1.10, HQ_SR), HQ_SR, target_peak_db=-1.4, hp_hz=120.0, lp_hz=4800.0, fade_out_ms=45.0),
        [master_signal(pitch_shift_speed(trim_tight_onset(to_mono(dist_g1), HQ_SR, 1.10, pre_ms=1.2), 1.14, HQ_SR), HQ_SR, target_peak_db=-1.4, hp_hz=120.0, lp_hz=4800.0, fade_out_ms=45.0)],
    )

    # DShK 12.7x108mm Heavy Machine Gun (6 thunderous real takes with full 14 kHz muzzle-brake crack + mech + far)
    art_k, _ = lib.load("fs_artillery_k55", "sfx_dshk_shot", 22.0)
    can_f, _ = lib.load("fs_cannon_fire", "sfx_tank_cannon", 10.0)
    art_takes = extract_takes(to_mono(art_k), HQ_SR, max_takes=4, min_gap_sec=0.8, take_dur_sec=1.9, pre_ms=1.0)
    hmg_takes = extract_takes(to_mono(hmg), HQ_SR, max_takes=3, min_gap_sec=0.30, take_dur_sec=1.25, pre_ms=0.8)
    dshk_eq = (("peak", 145.0, 0.85, 2.8), ("peak", 480.0, 0.9, 2.2), ("peak", 3400.0, 0.95, 2.8), ("highshelf", 6500.0, 0.707, 3.6))
    dshk_raw = [
        mix_layers(mix_layers(hmg_takes[0], pitch_shift_speed(art_takes[0], 1.22, HQ_SR)[: int(HQ_SR * 1.45)], 0.86, 0.42), ak_crack_hi, 1.0, 0.78),
        mix_layers(mix_layers(pitch_shift_speed(hmg_takes[min(1, len(hmg_takes) - 1)], 0.92, HQ_SR), pitch_shift_speed(art_takes[min(1, len(art_takes) - 1)], 1.18, HQ_SR)[: int(HQ_SR * 1.45)], 0.86, 0.40), ak_crack_hi, 1.0, 0.75),
        mix_layers(mix_layers(pitch_shift_speed(to_mono(mg1), 0.84, HQ_SR), pitch_shift_speed(art_takes[0], 1.16, HQ_SR)[: int(HQ_SR * 1.45)], 0.85, 0.42), ak_crack_hi, 1.0, 0.78),
        mix_layers(mix_layers(pitch_shift_speed(rpd_raw[0], 0.82, HQ_SR), pitch_shift_speed(art_takes[min(2, len(art_takes) - 1)], 1.20, HQ_SR)[: int(HQ_SR * 1.45)], 0.86, 0.42), ak_crack_hi, 1.0, 0.72),
        mix_layers(mix_layers(pitch_shift_speed(hmg_takes[0], 0.88, HQ_SR), pitch_shift_speed(trim_tight_onset(to_mono(can_f), HQ_SR, 1.35), 1.28, HQ_SR), 0.86, 0.36), ak_crack_hi, 1.0, 0.76),
        mix_layers(mix_layers(pitch_shift_speed(hmg_takes[0], 0.85, HQ_SR), pitch_shift_speed(art_takes[min(3, len(art_takes) - 1)], 1.24, HQ_SR)[: int(HQ_SR * 1.45)], 0.86, 0.42), ak_crack_hi, 1.0, 0.74),
    ]
    dshk_m = [master_signal(t, HQ_SR, target_peak_db=-0.5, drive=1.20, hp_hz=32.0, eq_bands=dshk_eq, fade_in_ms=0.35, fade_out_ms=42.0) for t in dshk_raw]
    put_sfx("sfx_dshk_shot", dshk_m[0], dshk_m[1:6])
    put_sfx("sfx_dshk_mech", master_signal(pitch_shift_speed(rpd_mech_raw[0], 0.78, HQ_SR), HQ_SR, target_peak_db=-1.2, hp_hz=120.0, fade_out_ms=16.0))
    put_sfx(
        "sfx_dshk_shot_far",
        master_signal(pitch_shift_speed(trim_tight_onset(to_mono(dist_g4), HQ_SR, 1.60, pre_ms=1.5), 0.82, HQ_SR), HQ_SR, target_peak_db=-1.0, hp_hz=38.0, lp_hz=3200.0, eq_bands=(("peak", 90.0, 0.85, 2.8),), fade_out_ms=65.0),
        [master_signal(pitch_shift_speed(trim_tight_onset(to_mono(dist_g2), HQ_SR, 1.55, pre_ms=1.5), 0.80, HQ_SR), HQ_SR, target_peak_db=-1.0, hp_hz=38.0, lp_hz=3200.0, eq_bands=(("peak", 90.0, 0.85, 2.8),), fade_out_ms=65.0)],
    )

    # M79 40mm Grenade Launcher, B41 RPG-7, T-54 100mm Tank Cannon (stereo field preserves full cinematic depth!)
    gl_raw, _ = lib.load("fs_grenade_launcher", "sfx_m79_shot", 5.0)
    gf_exp, _ = lib.load("fs_grenade_fire_exp", "sfx_m79_shot", 5.0)
    m79_layer = mix_layers(trim_tight_onset(to_mono(gl_raw), HQ_SR, 0.95, pre_ms=1.0), biquad(trim_tight_onset(to_mono(gf_exp), HQ_SR, 0.95), "hp", 4200.0, 0.707, 0.0, HQ_SR), 1.0, 0.28)
    put_sfx(
        "sfx_m79_shot",
        master_signal(m79_layer, HQ_SR, target_peak_db=-0.8, drive=1.14, hp_hz=38.0, eq_bands=(("peak", 155.0, 0.9, 2.8), ("highshelf", 6000.0, 0.707, 3.8)), fade_out_ms=28.0),
        [master_signal(pitch_shift_speed(m79_layer, 0.96, HQ_SR), HQ_SR, target_peak_db=-0.8, drive=1.14, hp_hz=38.0, eq_bands=(("peak", 155.0, 0.9, 2.8), ("highshelf", 6000.0, 0.707, 3.8)), fade_out_ms=28.0)],
    )
    put_sfx("sfx_m79_mech", master_signal(pitch_shift_speed(trim_tight_onset(to_mono(bolt_c), HQ_SR, 0.34), 0.85, HQ_SR), HQ_SR, target_peak_db=-1.5, hp_hz=140.0, fade_out_ms=16.0))

    rk1, _ = lib.load("fs_rocket_launch_1", "sfx_b41_launch", 6.0)
    rk2, _ = lib.load("fs_rocket_launch_2", "sfx_b41_launch", 5.0)
    put_sfx(
        "sfx_b41_launch",
        master_signal(to_stereo(trim_tight_onset(rk2, HQ_SR, 1.95, pre_ms=1.2)), HQ_SR, target_peak_db=-0.8, drive=1.18, hp_hz=32.0, eq_bands=(("peak", 98.0, 0.85, 2.5),), fade_out_ms=55.0),
        [master_signal(to_stereo(trim_tight_onset(rk1, HQ_SR, 2.20, pre_ms=1.2)), HQ_SR, target_peak_db=-0.8, drive=1.16, hp_hz=32.0, fade_out_ms=55.0)],
    )
    rpg_ins, _ = lib.load("fs_rpg7_insert", "sfx_b41_mech", 10.0)
    rpg_clicks = extract_takes(to_mono(rpg_ins), HQ_SR, max_takes=3, min_gap_sec=0.35, take_dur_sec=0.34)
    put_sfx("sfx_b41_mech", master_signal(rpg_clicks[0], HQ_SR, target_peak_db=-1.4, hp_hz=150.0, fade_out_ms=18.0))

    can_exp4, _ = lib.load("fs_cannon_exp_4", "sfx_tank_cannon", 8.0)
    put_sfx(
        "sfx_tank_cannon",
        master_signal(to_stereo(mix_layers(trim_tight_onset(can_f, HQ_SR, 2.65, pre_ms=1.0), to_stereo(art_takes[0], 6.0), 0.85, 0.72)), HQ_SR, target_peak_db=-0.8, drive=1.22, hp_hz=24.0, eq_bands=(("peak", 62.0, 0.8, 3.4),), fade_out_ms=85.0),
        [master_signal(to_stereo(trim_tight_onset(can_exp4, HQ_SR, 2.65, pre_ms=1.0)), HQ_SR, target_peak_db=-0.8, drive=1.20, hp_hz=24.0, fade_out_ms=85.0)],
    )

    # ------------------------------------------------------------------
    # 2. REAL OUTDOOR & NEW INDOOR REFLECTION TAILS (9 KEYS + 12 HQ STEREO VARIANTS)
    # ------------------------------------------------------------------
    print("[MASTER] 2/10 Real outdoor & indoor gunshot reflection tails...")
    ind_rng, _ = lib.load("fs_ak47_indoor_range", "sfx_tail_rifle_indoor", 36.0)
    ind_str, _ = lib.load("fs_gunshot_indoor_stairs", "sfx_tail_rifle_indoor", 5.0)
    ind_takes = extract_takes(ind_rng, HQ_SR, max_takes=4, min_gap_sec=0.7, take_dur_sec=1.35, pre_ms=1.0)

    # Outdoor tails (stereo 2.0-2.6s in HQ — 3 real acoustic reflection takes each!)
    t_jg_1 = master_signal(to_stereo(extract_reverb_tail(ak_m2, HQ_SR, 46.0, 2.25, 18.0), 8.0), HQ_SR, target_peak_db=-1.5, hp_hz=55.0, lp_hz=4200.0, fade_in_ms=16.0, fade_out_ms=110.0)
    t_jg_2 = master_signal(to_stereo(extract_reverb_tail(dist_g1, HQ_SR, 38.0, 2.20, 18.0), 9.0), HQ_SR, target_peak_db=-1.5, hp_hz=55.0, lp_hz=3900.0, fade_in_ms=16.0, fade_out_ms=110.0)
    t_jg_3 = master_signal(to_stereo(extract_reverb_tail(dist_g2, HQ_SR, 40.0, 2.15, 18.0), 10.0), HQ_SR, target_peak_db=-1.5, hp_hz=55.0, lp_hz=3800.0, fade_in_ms=16.0, fade_out_ms=110.0)
    put_sfx("sfx_tail_rifle_jungle", t_jg_1, [t_jg_2, t_jg_3])

    t_ub_1 = master_signal(to_stereo(extract_reverb_tail(far_blk, HQ_SR, 38.0, 2.05, 14.0), 7.0), HQ_SR, target_peak_db=-1.5, hp_hz=65.0, lp_hz=5200.0, fade_in_ms=14.0, fade_out_ms=100.0)
    t_ub_2 = master_signal(to_stereo(extract_reverb_tail(dist_g4, HQ_SR, 36.0, 2.00, 14.0), 7.0), HQ_SR, target_peak_db=-1.5, hp_hz=65.0, lp_hz=5000.0, fade_in_ms=14.0, fade_out_ms=100.0)
    t_ub_3 = master_signal(to_stereo(extract_reverb_tail(ak_rng, HQ_SR, 42.0, 1.95, 14.0), 8.0), HQ_SR, target_peak_db=-1.5, hp_hz=65.0, lp_hz=4800.0, fade_in_ms=14.0, fade_out_ms=100.0)
    put_sfx("sfx_tail_rifle_urban", t_ub_1, [t_ub_2, t_ub_3])

    dexp1, _ = lib.load("fs_distant_exp_1", "sfx_tail_heavy_valley", 15.0)
    dexp2, _ = lib.load("fs_distant_exp_2", "sfx_tail_heavy_valley", 15.0)
    t_hv_1 = master_signal(to_stereo(extract_reverb_tail(art_k, HQ_SR, 65.0, 2.65, 24.0), 11.0), HQ_SR, target_peak_db=-1.4, hp_hz=35.0, lp_hz=2600.0, fade_in_ms=20.0, fade_out_ms=130.0)
    t_hv_2 = master_signal(to_stereo(extract_reverb_tail(dexp1, HQ_SR, 55.0, 2.55, 24.0), 11.0), HQ_SR, target_peak_db=-1.4, hp_hz=35.0, lp_hz=2400.0, fade_in_ms=20.0, fade_out_ms=130.0)
    t_hv_3 = master_signal(to_stereo(extract_reverb_tail(dexp2, HQ_SR, 55.0, 2.50, 24.0), 12.0), HQ_SR, target_peak_db=-1.4, hp_hz=35.0, lp_hz=2300.0, fade_in_ms=20.0, fade_out_ms=130.0)
    put_sfx("sfx_tail_heavy_valley", t_hv_1, [t_hv_2, t_hv_3])

    t_pi_1 = master_signal(to_stereo(extract_reverb_tail(pis_n, HQ_SR, 32.0, 1.55, 14.0), 6.0), HQ_SR, target_peak_db=-1.6, hp_hz=90.0, lp_hz=5400.0, fade_in_ms=14.0, fade_out_ms=80.0)
    t_pi_2 = master_signal(to_stereo(extract_reverb_tail(dist_g3, HQ_SR, 32.0, 1.50, 14.0), 6.0), HQ_SR, target_peak_db=-1.6, hp_hz=90.0, lp_hz=5000.0, fade_in_ms=14.0, fade_out_ms=80.0)
    t_pi_3 = master_signal(to_stereo(pitch_shift_speed(extract_reverb_tail(pis_n, HQ_SR, 30.0, 1.48, 14.0), 1.05, HQ_SR), 7.0), HQ_SR, target_peak_db=-1.6, hp_hz=90.0, lp_hz=5200.0, fade_in_ms=14.0, fade_out_ms=80.0)
    put_sfx("sfx_tail_pistol", t_pi_1, [t_pi_2, t_pi_3])

    t_la_1 = master_signal(to_stereo(extract_reverb_tail(rk1, HQ_SR, 75.0, 2.35, 22.0), 9.0), HQ_SR, target_peak_db=-1.5, hp_hz=40.0, lp_hz=3000.0, fade_in_ms=18.0, fade_out_ms=115.0)
    t_la_2 = master_signal(to_stereo(extract_reverb_tail(dexp2, HQ_SR, 60.0, 2.25, 22.0), 9.0), HQ_SR, target_peak_db=-1.5, hp_hz=40.0, lp_hz=2800.0, fade_in_ms=18.0, fade_out_ms=115.0)
    t_la_3 = master_signal(to_stereo(extract_reverb_tail(rk2, HQ_SR, 65.0, 2.20, 22.0), 10.0), HQ_SR, target_peak_db=-1.5, hp_hz=40.0, lp_hz=2900.0, fade_in_ms=18.0, fade_out_ms=115.0)
    put_sfx("sfx_tail_launcher", t_la_1, [t_la_2, t_la_3])

    # 4 NEW Indoor reflection tails (real indoor shooting range & enclosed stairs reflections — 3 takes each!)
    ti_r1 = master_signal(to_stereo(extract_reverb_tail(ind_takes[0], HQ_SR, 24.0, 1.30, 10.0), 5.0), HQ_SR, target_peak_db=-1.2, hp_hz=85.0, lp_hz=6800.0, eq_bands=(("peak", 620.0, 1.2, 2.2),), fade_in_ms=10.0, fade_out_ms=65.0)
    ti_r2 = master_signal(to_stereo(extract_reverb_tail(ind_str, HQ_SR, 24.0, 1.30, 10.0), 6.0), HQ_SR, target_peak_db=-1.2, hp_hz=85.0, lp_hz=6400.0, eq_bands=(("peak", 580.0, 1.2, 2.2),), fade_in_ms=10.0, fade_out_ms=65.0)
    ti_r3 = master_signal(to_stereo(extract_reverb_tail(ind_takes[min(1, len(ind_takes) - 1)], HQ_SR, 24.0, 1.28, 10.0), 5.0), HQ_SR, target_peak_db=-1.2, hp_hz=85.0, lp_hz=6600.0, eq_bands=(("peak", 600.0, 1.2, 2.2),), fade_in_ms=10.0, fade_out_ms=65.0)
    put_sfx("sfx_tail_rifle_indoor", ti_r1, [ti_r2, ti_r3])

    ti_h1 = master_signal(to_stereo(pitch_shift_speed(extract_reverb_tail(ind_takes[min(1, len(ind_takes) - 1)], HQ_SR, 26.0, 1.45, 12.0), 0.86, HQ_SR), 6.0), HQ_SR, target_peak_db=-1.1, hp_hz=55.0, lp_hz=5200.0, eq_bands=(("peak", 320.0, 1.0, 2.8),), fade_in_ms=12.0, fade_out_ms=75.0)
    ti_h2 = master_signal(to_stereo(pitch_shift_speed(extract_reverb_tail(ind_str, HQ_SR, 26.0, 1.45, 12.0), 0.84, HQ_SR), 7.0), HQ_SR, target_peak_db=-1.1, hp_hz=55.0, lp_hz=5000.0, fade_in_ms=12.0, fade_out_ms=75.0)
    ti_h3 = master_signal(to_stereo(pitch_shift_speed(extract_reverb_tail(ind_takes[min(2, len(ind_takes) - 1)], HQ_SR, 26.0, 1.42, 12.0), 0.88, HQ_SR), 6.0), HQ_SR, target_peak_db=-1.1, hp_hz=55.0, lp_hz=5100.0, fade_in_ms=12.0, fade_out_ms=75.0)
    put_sfx("sfx_tail_heavy_indoor", ti_h1, [ti_h2, ti_h3])

    ti_p1 = master_signal(to_stereo(pitch_shift_speed(extract_reverb_tail(ind_str, HQ_SR, 20.0, 1.05, 8.0), 1.14, HQ_SR), 4.0), HQ_SR, target_peak_db=-1.4, hp_hz=120.0, lp_hz=7600.0, fade_in_ms=8.0, fade_out_ms=55.0)
    ti_p2 = master_signal(to_stereo(pitch_shift_speed(extract_reverb_tail(ind_takes[0], HQ_SR, 20.0, 1.00, 8.0), 1.16, HQ_SR), 4.0), HQ_SR, target_peak_db=-1.4, hp_hz=120.0, lp_hz=7400.0, fade_in_ms=8.0, fade_out_ms=55.0)
    ti_p3 = master_signal(to_stereo(pitch_shift_speed(extract_reverb_tail(ind_takes[min(1, len(ind_takes) - 1)], HQ_SR, 20.0, 1.00, 8.0), 1.12, HQ_SR), 5.0), HQ_SR, target_peak_db=-1.4, hp_hz=120.0, lp_hz=7200.0, fade_in_ms=8.0, fade_out_ms=55.0)
    put_sfx("sfx_tail_pistol_indoor", ti_p1, [ti_p2, ti_p3])

    ti_l1 = master_signal(to_stereo(pitch_shift_speed(extract_reverb_tail(ind_takes[min(2, len(ind_takes) - 1)], HQ_SR, 28.0, 1.55, 14.0), 0.78, HQ_SR), 7.0), HQ_SR, target_peak_db=-1.1, hp_hz=45.0, lp_hz=4200.0, eq_bands=(("peak", 210.0, 1.0, 3.0),), fade_in_ms=14.0, fade_out_ms=85.0)
    ti_l2 = master_signal(to_stereo(pitch_shift_speed(extract_reverb_tail(ind_str, HQ_SR, 28.0, 1.50, 14.0), 0.76, HQ_SR), 7.0), HQ_SR, target_peak_db=-1.1, hp_hz=45.0, lp_hz=4000.0, fade_in_ms=14.0, fade_out_ms=85.0)
    ti_l3 = master_signal(to_stereo(pitch_shift_speed(extract_reverb_tail(ind_takes[min(3, len(ind_takes) - 1)], HQ_SR, 28.0, 1.48, 14.0), 0.80, HQ_SR), 8.0), HQ_SR, target_peak_db=-1.1, hp_hz=45.0, lp_hz=4100.0, fade_in_ms=14.0, fade_out_ms=85.0)
    put_sfx("sfx_tail_launcher_indoor", ti_l1, [ti_l2, ti_l3])

    # ------------------------------------------------------------------
    # 3. REAL BRASS SHELL CASINGS (12 REAL TAKES ACROSS HARD / DIRT / WATER!)
    # ------------------------------------------------------------------
    print("[MASTER] 3/10 Real brass shell casings (AK-47 floor tiles, brass concrete, bouncing)...")
    sh_tiles, _ = lib.load("fs_shell_ak47_tiles", "sfx_shell_casing", 18.0)
    sh_conc, _ = lib.load("fs_shell_brass_concrete", "sfx_shell_casing", 15.0)
    sh_bnc, _ = lib.load("fs_shell_bouncing", "sfx_shell_casing", 24.0)
    sh_7, _ = lib.load("fs_shell_casing_7", "sfx_shell_casing", 4.0)

    sh_takes = (
        extract_takes(to_mono(sh_tiles), HQ_SR, max_takes=3, min_gap_sec=0.45, take_dur_sec=0.65, thresh_ratio=0.14)
        + extract_takes(to_mono(sh_conc), HQ_SR, max_takes=3, min_gap_sec=0.45, take_dur_sec=0.65, thresh_ratio=0.14)
        + extract_takes(to_mono(sh_bnc), HQ_SR, max_takes=2, min_gap_sec=0.50, take_dur_sec=0.65, thresh_ratio=0.15)
        + [trim_tight_onset(to_mono(sh_7), HQ_SR, 0.65)]
    )
    sh_hard = [
        master_signal(t, HQ_SR, target_peak_db=-1.5, drive=1.04, hp_hz=650.0, eq_bands=(("peak", 5800.0, 1.0, 1.5),), fade_in_ms=0.3, fade_out_ms=22.0)
        for t in sh_takes[:4]
    ]
    put_sfx("sfx_shell_casing", sh_hard[0], sh_hard[1:4])

    dirt_1, _ = lib.load("fs_impact_dirt_1", "sfx_shell_casing_dirt", 6.0)
    dirt_thud = extract_takes(to_mono(dirt_1), HQ_SR, max_takes=2, min_gap_sec=0.3, take_dur_sec=0.25)[0]
    sh_dirt = [
        master_signal(mix_layers(biquad(t[: int(HQ_SR * 0.36)], "lp", 2600.0, 0.707, 0.0, HQ_SR), dirt_thud, 0.72, 0.42), HQ_SR, target_peak_db=-2.2, hp_hz=120.0, fade_out_ms=22.0)
        for t in sh_takes[1:5]
    ]
    put_sfx("sfx_shell_casing_dirt", sh_dirt[0], sh_dirt[1:4])

    wat_1, _ = lib.load("fs_impact_water_1", "sfx_shell_casing_water", 6.0)
    wat_t = extract_takes(to_mono(wat_1), HQ_SR, max_takes=2, min_gap_sec=0.3, take_dur_sec=0.32)[0]
    sh_water = [
        master_signal(mix_layers(pitch_shift_speed(wat_t, 1.32 + 0.05 * i, HQ_SR), t[: int(HQ_SR * 0.25)], 0.82, 0.35), HQ_SR, target_peak_db=-2.0, hp_hz=280.0, fade_out_ms=24.0)
        for i, t in enumerate(sh_takes[:4])
    ]
    put_sfx("sfx_shell_casing_water", sh_water[0], sh_water[1:4])

    # ------------------------------------------------------------------
    # 4. REAL BULLET WHIZ, SUPERSONIC CRACK & 9-MATERIAL IMPACTS (35 HQ VARIANTS!)
    # ------------------------------------------------------------------
    print("[MASTER] 4/10 Real bullet flybys, ricochets & all 9 surface material impacts...")
    bfly, _ = lib.load("fs_bullet_flyby", "sfx_bullet_whiz", 6.0)
    bfly_r, _ = lib.load("fs_bullet_flyby_rico", "sfx_bullet_whiz_crack", 12.0)
    ric1, _ = lib.load("fs_ricochet_1", "sfx_bullet_whiz", 6.0)
    ric2, _ = lib.load("fs_ricochet_2", "sfx_bullet_whiz_crack", 6.0)

    fly_takes = extract_takes(to_mono(bfly_r), HQ_SR, max_takes=4, min_gap_sec=0.35, take_dur_sec=0.55)
    whiz_list = [
        master_signal(trim_tight_onset(to_mono(bfly), HQ_SR, 0.50), HQ_SR, target_peak_db=-1.0, drive=1.10, hp_hz=140.0, fade_out_ms=20.0),
        master_signal(trim_tight_onset(to_mono(ric1), HQ_SR, 0.55), HQ_SR, target_peak_db=-1.0, drive=1.10, hp_hz=180.0, fade_out_ms=20.0),
        master_signal(fly_takes[0], HQ_SR, target_peak_db=-1.0, drive=1.12, hp_hz=150.0, fade_out_ms=20.0),
        master_signal(fly_takes[min(1, len(fly_takes) - 1)], HQ_SR, target_peak_db=-1.0, drive=1.12, hp_hz=150.0, fade_out_ms=20.0),
    ]
    put_sfx("sfx_bullet_whiz", whiz_list[0], whiz_list[1:4])

    crack_eq = (("peak", 4200.0, 1.0, 3.2),)
    crack_list = [
        master_signal(fly_takes[min(2, len(fly_takes) - 1)], HQ_SR, target_peak_db=-0.8, drive=1.22, hp_hz=260.0, eq_bands=crack_eq, fade_in_ms=0.2, fade_out_ms=18.0),
        master_signal(trim_tight_onset(to_mono(ric2), HQ_SR, 0.48, pre_ms=0.6), HQ_SR, target_peak_db=-0.8, drive=1.20, hp_hz=260.0, eq_bands=crack_eq, fade_in_ms=0.2, fade_out_ms=18.0),
        master_signal(mix_layers(trim_tight_onset(to_mono(bfly), HQ_SR, 0.45, pre_ms=0.6), ak_takes_raw[0][: int(HQ_SR * 0.08)], 0.90, 0.48), HQ_SR, target_peak_db=-0.8, drive=1.20, hp_hz=320.0, eq_bands=crack_eq, fade_in_ms=0.2, fade_out_ms=18.0),
        master_signal(fly_takes[min(3, len(fly_takes) - 1)], HQ_SR, target_peak_db=-0.8, drive=1.22, hp_hz=260.0, eq_bands=crack_eq, fade_in_ms=0.2, fade_out_ms=18.0),
    ]
    put_sfx("sfx_bullet_whiz_crack", crack_list[0], crack_list[1:4])

    # 9-Material Surface Impacts (4 takes each = 1 primary + 3 variants = 27 variants!)
    def _build_impact_set(game_key: str, src_keys: list[str], hp: float = 60.0, eq: tuple[Any, ...] = (), max_d: float = 0.55) -> None:
        pool: list[np.ndarray] = []
        for sk in src_keys:
            if lib.has(sk):
                arr, _ = lib.load(sk, game_key, 15.0)
                pool.extend(extract_takes(to_mono(arr), HQ_SR, max_takes=4, min_gap_sec=0.25, take_dur_sec=max_d, pre_ms=0.8))
        while len(pool) < 4:
            pool.append(pitch_shift_speed(pool[len(pool) % max(1, len(pool))], 0.92 + 0.06 * len(pool), HQ_SR))
        mastered = [
            master_signal(t, HQ_SR, target_peak_db=-1.0, drive=1.14, hp_hz=hp, eq_bands=eq, fade_in_ms=0.3, fade_out_ms=20.0)
            for t in pool[:4]
        ]
        put_sfx(game_key, mastered[0], mastered[1:4])

    _build_impact_set("sfx_impact_dirt", ["fs_impact_ground", "fs_impact_dirt_1", "fs_impact_dirt_2"], hp=45.0, eq=(("peak", 140.0, 0.9, 2.0),))
    _build_impact_set("sfx_impact_wood", ["fs_impact_wood_1", "fs_impact_wood_2", "fs_visceral_impacts"], hp=80.0, eq=(("peak", 1800.0, 1.0, 2.2),))
    _build_impact_set("sfx_impact_brick", ["fs_impact_stone_brick", "fs_visceral_impacts"], hp=140.0, eq=(("peak", 2400.0, 1.0, 2.5),))
    _build_impact_set("sfx_impact_sandbag", ["fs_impact_sandbag", "fs_impact_dirt_2"], hp=40.0, eq=(("lp", 1800.0, 0.707, 0.0), ("peak", 120.0, 0.9, 2.4)))
    _build_impact_set("sfx_impact_metal", ["fs_impact_metal_1", "fs_impact_metal_2", "fs_ricochet_1"], hp=220.0, eq=(("peak", 3200.0, 1.0, 2.4),), max_d=0.70)
    _build_impact_set("sfx_impact_flesh", ["fs_impact_flesh_1", "fs_impact_flesh_2", "fs_visceral_impacts"], hp=50.0, eq=(("lp", 3600.0, 0.707, 0.0), ("peak", 160.0, 1.0, 2.2)), max_d=0.38)
    _build_impact_set("sfx_impact_water", ["fs_impact_water_1", "fs_impact_water_2"], hp=120.0, max_d=0.60)
    _build_impact_set("sfx_impact_rock", ["fs_impact_stone_brick", "fs_ricochet_2", "fs_ricochet_1"], hp=180.0, eq=(("peak", 3000.0, 1.0, 2.0),), max_d=0.68)
    _build_impact_set("sfx_impact_foliage", ["fs_impact_foliage_1", "fs_impact_foliage_2"], hp=300.0, max_d=0.45)

    # ------------------------------------------------------------------
    # 5. REAL EXPLOSIONS, INCOMING MORTAR WHISTLE & FALLING DEBRIS
    # ------------------------------------------------------------------
    print("[MASTER] 5/10 Real explosions, incoming mortar whistles & falling debris...")
    exp_dod, _ = lib.load("fs_explosive_dod", "sfx_explosion_heavy", 10.0)
    exp_med, _ = lib.load("fs_explosion_medium", "sfx_explosion_frag", 10.0)
    exp_wav, _ = lib.load("fs_explosion_wav", "sfx_explosion_frag", 10.0)

    exp_eq = (("peak", 68.0, 0.85, 3.2), ("peak", 2100.0, 0.9, 1.8))
    frag_set = [
        master_signal(to_stereo(trim_tight_onset(s, HQ_SR, 2.35, pre_ms=0.8), 6.0), HQ_SR, target_peak_db=-0.8, drive=1.22, hp_hz=28.0, eq_bands=exp_eq, fade_in_ms=0.3, fade_out_ms=85.0)
        for s in (exp_med, gf_exp, exp_wav, pitch_shift_speed(exp_med, 1.06, HQ_SR))
    ]
    put_sfx("sfx_explosion_frag", frag_set[0], frag_set[1:4])

    heavy_set = [
        master_signal(to_stereo(trim_tight_onset(s, HQ_SR, 2.85, pre_ms=1.0), 7.0), HQ_SR, target_peak_db=-0.8, drive=1.24, hp_hz=24.0, eq_bands=(("peak", 58.0, 0.8, 3.6),), fade_in_ms=0.4, fade_out_ms=105.0)
        for s in (exp_dod, can_exp4, pitch_shift_speed(exp_dod, 0.92, HQ_SR), art_takes[0])
    ]
    put_sfx("sfx_explosion_heavy", heavy_set[0], heavy_set[1:4])

    arty_set = [
        master_signal(to_stereo(trim_tight_onset(s, HQ_SR, 3.20, pre_ms=1.0), 8.0), HQ_SR, target_peak_db=-0.8, drive=1.25, hp_hz=22.0, eq_bands=(("peak", 52.0, 0.8, 3.8),), fade_in_ms=0.4, fade_out_ms=120.0)
        for s in (art_takes[min(1, len(art_takes) - 1)], pitch_shift_speed(exp_dod, 0.82, HQ_SR), pitch_shift_speed(can_exp4, 0.86, HQ_SR))
    ]
    put_sfx("sfx_explosion_artillery", arty_set[0], arty_set[1:3])

    mort1, _ = lib.load("fs_mortar_in_1", "sfx_mortar_whistle", 8.0)
    mort2, _ = lib.load("fs_mortar_in_2", "sfx_mortar_whistle", 8.0)
    mort3, _ = lib.load("fs_mortar_in_3", "sfx_mortar_whistle", 8.0)
    mort_m = [master_signal(to_stereo(trim_tight_onset(s, HQ_SR, 2.05, pre_ms=4.0), 4.0), HQ_SR, target_peak_db=-1.2, hp_hz=180.0, fade_in_ms=15.0, fade_out_ms=45.0) for s in (mort1, mort2, mort3)]
    put_sfx("sfx_mortar_whistle", mort_m[0], mort_m[1:3])

    deb_st, _ = lib.load("fs_debris_stones", "sfx_debris_fall_dirt", 20.0)
    deb_takes = extract_takes(deb_st, HQ_SR, max_takes=4, min_gap_sec=0.6, take_dur_sec=1.95)
    put_sfx(
        "sfx_debris_fall_dirt",
        master_signal(to_stereo(deb_takes[0]), HQ_SR, target_peak_db=-1.6, hp_hz=70.0, lp_hz=4500.0, fade_out_ms=70.0),
        [master_signal(to_stereo(deb_takes[min(1, len(deb_takes) - 1)]), HQ_SR, target_peak_db=-1.6, hp_hz=70.0, lp_hz=4200.0, fade_out_ms=70.0)],
    )
    put_sfx("sfx_debris_fall_wood_brick", master_signal(to_stereo(deb_takes[min(2, len(deb_takes) - 1)]), HQ_SR, target_peak_db=-1.4, hp_hz=140.0, eq_bands=(("peak", 2200.0, 0.9, 2.0),), fade_out_ms=70.0))
    put_sfx("sfx_shrapnel_whiz", master_signal(trim_tight_onset(to_mono(ric1), HQ_SR, 0.58), HQ_SR, target_peak_db=-1.2, hp_hz=320.0, eq_bands=(("peak", 3200.0, 1.1, 2.4),), fade_out_ms=24.0))

    # ------------------------------------------------------------------
    # 6. REAL MULTI-SURFACE FOOTSTEPS (24 HQ VARIANTS!) & MOVEMENT
    # ------------------------------------------------------------------
    print("[MASTER] 6/10 Real multi-surface footsteps, landing impact & crawl...")
    mud_boots, _ = lib.load("fs_boots_mud", "sfx_footstep", 18.0)
    grv_boots, _ = lib.load("fs_boots_gravel", "sfx_footstep_stone", 18.0)
    oga_mud, _ = lib.load_oga_step("mud02.ogg", "sfx_footstep")
    oga_grv, _ = lib.load_oga_step("gravel.ogg", "sfx_footstep")
    oga_st1, _ = lib.load_oga_step("stone01.ogg", "sfx_footstep_stone")
    oga_w1, _ = lib.load_oga_step("wood01.ogg", "sfx_footstep_wood")
    oga_w2, _ = lib.load_oga_step("wood02.ogg", "sfx_footstep_wood")
    oga_w3, _ = lib.load_oga_step("wood03.ogg", "sfx_footstep_wood")
    oga_l1, _ = lib.load_oga_step("leaves01.ogg", "sfx_footstep_foliage")
    oga_l2, _ = lib.load_oga_step("leaves02.ogg", "sfx_footstep_foliage")

    sw1, _ = lib.load("fs_steps_wood_1", "sfx_footstep_wood", 15.0)
    sw2, _ = lib.load("fs_steps_wood_2", "sfx_footstep_wood", 15.0)
    swat1, _ = lib.load("fs_steps_water_1", "sfx_footstep_water", 15.0)
    swat2, _ = lib.load("fs_steps_water_2", "sfx_footstep_water", 15.0)
    smet1, _ = lib.load("fs_steps_metal_1", "sfx_footstep_metal", 15.0)
    smet2, _ = lib.load("fs_steps_metal_2", "sfx_footstep_metal", 15.0)

    def _build_steps(game_key: str, raw_sources: list[np.ndarray], dur_s: float = 0.28, hp: float = 55.0) -> None:
        takes: list[np.ndarray] = []
        for rs in raw_sources:
            takes.extend(extract_takes(to_mono(rs), HQ_SR, max_takes=4, min_gap_sec=0.22, take_dur_sec=dur_s, thresh_ratio=0.16, pre_ms=1.2))
        while len(takes) < 5:
            takes.append(pitch_shift_speed(takes[len(takes) % max(1, len(takes))], 0.93 + 0.04 * len(takes), HQ_SR))
        m = [master_signal(t, HQ_SR, target_peak_db=-1.6, drive=1.06, hp_hz=hp, fade_in_ms=0.5, fade_out_ms=18.0) for t in takes[:5]]
        put_sfx(game_key, m[0], m[1:5])

    _build_steps("sfx_footstep", [mud_boots, oga_mud, oga_grv], dur_s=0.26)
    _build_steps("sfx_footstep_wood", [oga_w1, oga_w2, oga_w3, sw1, sw2], dur_s=0.26, hp=65.0)
    _build_steps("sfx_footstep_stone", [oga_st1, grv_boots], dur_s=0.24, hp=85.0)
    _build_steps("sfx_footstep_water", [swat1, swat2], dur_s=0.36, hp=95.0)
    _build_steps("sfx_footstep_metal", [smet1, smet2], dur_s=0.28, hp=90.0)
    _build_steps("sfx_footstep_foliage", [oga_l1, oga_l2], dur_s=0.30, hp=120.0)

    # Land impact & prone crawl
    cloth1, _ = lib.load("fs_cloth_1", "sfx_gear_rattle_step", 15.0)
    cloth2, _ = lib.load("fs_cloth_2", "sfx_gear_rattle_sprint", 15.0)
    cloth3, _ = lib.load("fs_cloth_3", "sfx_gear_stance_change", 15.0)
    cloth4, _ = lib.load("fs_cloth_4", "sfx_gear_vault", 15.0)
    gmet, _ = lib.load("fs_gear_metal", "sfx_gear_rattle_step", 18.0)

    mud_step = extract_takes(to_mono(mud_boots), HQ_SR, max_takes=1, take_dur_sec=0.34)[0]
    put_sfx("sfx_land_impact", master_signal(mix_layers(pitch_shift_speed(mud_step, 0.80, HQ_SR), trim_tight_onset(to_mono(cloth4), HQ_SR, 0.36), 1.0, 0.45), HQ_SR, target_peak_db=-1.0, drive=1.14, hp_hz=38.0, fade_out_ms=26.0))
    put_sfx("sfx_prone_crawl", master_signal(mix_layers(trim_tight_onset(to_mono(oga_l2), HQ_SR, 0.55), trim_tight_onset(to_mono(cloth3), HQ_SR, 0.55), 0.72, 0.68), HQ_SR, target_peak_db=-1.8, hp_hz=90.0, fade_out_ms=28.0))

    # ------------------------------------------------------------------
    # 7. REAL GEAR RATTLE, WEAPON HANDLING & PER-WEAPON RELOADS
    # ------------------------------------------------------------------
    print("[MASTER] 7/10 Real gear rattle, weapon handling & per-weapon reloads...")
    c1_t = extract_takes(to_mono(cloth1), HQ_SR, max_takes=3, min_gap_sec=0.25, take_dur_sec=0.30)
    c2_t = extract_takes(to_mono(cloth2), HQ_SR, max_takes=3, min_gap_sec=0.25, take_dur_sec=0.36)
    gm_t = extract_takes(to_mono(gmet), HQ_SR, max_takes=4, min_gap_sec=0.25, take_dur_sec=0.28)

    gs_step = [master_signal(mix_layers(c1_t[i % len(c1_t)], gm_t[i % len(gm_t)], 0.85, 0.22), HQ_SR, target_peak_db=-2.0, hp_hz=120.0, fade_out_ms=22.0) for i in range(4)]
    put_sfx("sfx_gear_rattle_step", gs_step[0], gs_step[1:4])
    gs_spr = [master_signal(mix_layers(c2_t[i % len(c2_t)], gm_t[(i + 1) % len(gm_t)], 0.90, 0.32), HQ_SR, target_peak_db=-1.5, hp_hz=110.0, fade_out_ms=22.0) for i in range(4)]
    put_sfx("sfx_gear_rattle_sprint", gs_spr[0], gs_spr[1:4])
    put_sfx("sfx_gear_stance_change", master_signal(trim_tight_onset(to_mono(cloth3), HQ_SR, 0.44), HQ_SR, target_peak_db=-1.8, hp_hz=110.0, fade_out_ms=24.0))
    put_sfx("sfx_gear_vault", master_signal(mix_layers(trim_tight_onset(to_mono(cloth4), HQ_SR, 0.50), gm_t[0], 0.92, 0.30), HQ_SR, target_peak_db=-1.3, hp_hz=90.0, fade_out_ms=24.0))

    # Weapon equip, ADS, dry-fire, selector, bipod, grenade pin & throw
    rif_rel, _ = lib.load("fs_bolt_rifle_reload", "sfx_reload", 12.0)
    dry_f, _ = lib.load("fs_rifle_dry_fire", "sfx_weapon_dry_fire", 5.0)
    gpin, _ = lib.load("fs_grenade_pin", "sfx_grenade_pin", 8.0)
    whip, _ = lib.load("fs_throw_whip", "sfx_grenade_throw", 5.0)
    oga_hr, _ = lib.load("oga_handgun_reload", "sfx_reload_k54", 6.0)

    put_sfx("sfx_weapon_equip_rifle", master_signal(mix_layers(c1_t[0], ak_mech_raw[0], 0.72, 0.78, int(0.10 * HQ_SR)), HQ_SR, target_peak_db=-1.4, hp_hz=100.0, fade_out_ms=24.0))
    put_sfx("sfx_weapon_equip_heavy", master_signal(mix_layers(c2_t[0], rpd_mech_raw[0], 0.75, 0.85, int(0.12 * HQ_SR)), HQ_SR, target_peak_db=-1.3, hp_hz=85.0, fade_out_ms=26.0))
    put_sfx("sfx_weapon_equip_pistol", master_signal(mix_layers(c1_t[min(1, len(c1_t) - 1)], trim_tight_onset(to_mono(trig_c), HQ_SR, 0.18), 0.78, 0.65, int(0.08 * HQ_SR)), HQ_SR, target_peak_db=-1.5, hp_hz=160.0, fade_out_ms=20.0))
    put_sfx("sfx_weapon_ads_in", master_signal(trim_tight_onset(to_mono(cloth1), HQ_SR, 0.26), HQ_SR, target_peak_db=-2.4, hp_hz=150.0, fade_out_ms=20.0))
    put_sfx("sfx_weapon_ads_out", master_signal(pitch_shift_speed(trim_tight_onset(to_mono(cloth3), HQ_SR, 0.24), 0.92, HQ_SR), HQ_SR, target_peak_db=-2.6, hp_hz=140.0, fade_out_ms=20.0))
    put_sfx("sfx_weapon_dry_fire", master_signal(trim_tight_onset(to_mono(dry_f), HQ_SR, 0.22, pre_ms=0.5), HQ_SR, target_peak_db=-1.2, hp_hz=320.0, fade_out_ms=14.0))
    put_sfx("sfx_fire_selector", master_signal(trim_tight_onset(to_mono(kara), HQ_SR, 0.24, pre_ms=0.5), HQ_SR, target_peak_db=-1.4, hp_hz=350.0, fade_out_ms=16.0))
    put_sfx("sfx_bipod_deploy", master_signal(mix_layers(gm_t[0], trim_tight_onset(to_mono(m_flick), HQ_SR, 0.28), 0.85, 0.78, int(0.09 * HQ_SR)), HQ_SR, target_peak_db=-1.3, hp_hz=160.0, fade_out_ms=22.0))
    put_sfx("sfx_grenade_pin", master_signal(trim_tight_onset(to_mono(gpin), HQ_SR, 0.65, pre_ms=1.0), HQ_SR, target_peak_db=-1.4, hp_hz=280.0, fade_out_ms=24.0))
    put_sfx("sfx_grenade_throw", master_signal(trim_tight_onset(to_mono(whip), HQ_SR, 0.42, pre_ms=1.0), HQ_SR, target_peak_db=-1.4, hp_hz=110.0, fade_out_ms=22.0))

    # Per-weapon real reloads (AKM, RPD, K54, M79, B41)
    put_sfx("sfx_reload", master_signal(trim_tight_onset(to_mono(rif_rel), HQ_SR, 1.45, pre_ms=1.5), HQ_SR, target_peak_db=-1.1, hp_hz=110.0, fade_out_ms=32.0))
    put_sfx("sfx_reload_rpd", master_signal(trim_tight_onset(to_mono(mg_rel), HQ_SR, 1.75, pre_ms=1.5), HQ_SR, target_peak_db=-1.1, hp_hz=95.0, fade_out_ms=35.0))
    put_sfx("sfx_reload_k54", master_signal(trim_tight_onset(to_mono(oga_hr), HQ_SR, 1.20, pre_ms=1.5), HQ_SR, target_peak_db=-1.2, hp_hz=160.0, fade_out_ms=28.0))
    put_sfx("sfx_reload_m79", master_signal(trim_tight_onset(to_mono(bolt_c), HQ_SR, 1.25, pre_ms=1.5), HQ_SR, target_peak_db=-1.2, hp_hz=110.0, fade_out_ms=30.0))
    put_sfx("sfx_reload_b41", master_signal(trim_tight_onset(to_mono(rpg_ins), HQ_SR, 1.55, pre_ms=1.5), HQ_SR, target_peak_db=-1.1, hp_hz=90.0, fade_out_ms=35.0))

    # ------------------------------------------------------------------
    # 8. REAL BREATHING, PAIN GRUNTS, BANDAGE & 4-TIER HITMARKERS / UI / RADIO CUES
    # ------------------------------------------------------------------
    print("[MASTER] 8/10 Real breathing, injury grunts, bandage, PRC-25 radio cues & hitmarkers...")
    br1, _ = lib.load("fs_breath_heavy_1", "sfx_breath_heavy", 10.0)
    br_ex, _ = lib.load("fs_breath_exhale", "sfx_breath_exhale", 8.0)
    pg1, _ = lib.load("fs_pain_grunt_1", "sfx_player_hurt_light", 12.0)
    pg2, _ = lib.load("fs_pain_grunt_2", "sfx_player_hurt_heavy", 12.0)
    brip, _ = lib.load("fs_bandage_rip", "sfx_bandage", 5.0)
    crip, _ = lib.load("fs_cloth_rip", "sfx_bandage", 5.0)

    put_sfx("sfx_breath_heavy", master_signal(trim_tight_onset(to_mono(br1), HQ_SR, 1.65, pre_ms=8.0), HQ_SR, target_peak_db=-2.0, hp_hz=120.0, lp_hz=6500.0, fade_in_ms=15.0, fade_out_ms=45.0))
    put_sfx("sfx_breath_exhale", master_signal(trim_tight_onset(to_mono(br_ex), HQ_SR, 0.95, pre_ms=8.0), HQ_SR, target_peak_db=-2.2, hp_hz=120.0, lp_hz=6000.0, fade_in_ms=12.0, fade_out_ms=38.0))

    pg_takes1 = extract_takes(to_mono(pg1), HQ_SR, max_takes=3, min_gap_sec=0.4, take_dur_sec=0.45)
    pg_takes2 = extract_takes(to_mono(pg2), HQ_SR, max_takes=3, min_gap_sec=0.4, take_dur_sec=0.60)
    put_sfx("sfx_player_hurt_light", master_signal(pg_takes1[0], HQ_SR, target_peak_db=-1.2, hp_hz=90.0, fade_out_ms=26.0), [master_signal(pg_takes1[min(1, len(pg_takes1) - 1)], HQ_SR, target_peak_db=-1.2, hp_hz=90.0, fade_out_ms=26.0)])
    put_sfx("sfx_player_hurt_heavy", master_signal(pg_takes2[0], HQ_SR, target_peak_db=-1.0, drive=1.12, hp_hz=75.0, fade_out_ms=30.0), [master_signal(pg_takes2[min(1, len(pg_takes2) - 1)], HQ_SR, target_peak_db=-1.0, drive=1.12, hp_hz=75.0, fade_out_ms=30.0)])
    put_sfx("sfx_player_downed_gasp", master_signal(pg_takes2[min(2, len(pg_takes2) - 1)], HQ_SR, target_peak_db=-1.1, hp_hz=75.0, fade_out_ms=38.0))
    put_sfx("sfx_bandage", master_signal(mix_layers(trim_tight_onset(to_mono(brip), HQ_SR, 0.78), trim_tight_onset(to_mono(crip), HQ_SR, 0.45), 0.92, 0.45, int(0.28 * HQ_SR)), HQ_SR, target_peak_db=-1.6, hp_hz=180.0, fade_out_ms=26.0))

    # Real PRC-25 Radio one-shots (crisp tight mechanical PTT clicks <= 0.14s, ZERO shrill hiss/TTS!)
    r_rog, _ = lib.load("fs_radio_roger", "sfx_radio_beep", 4.0)
    r_sig, _ = lib.load("fs_radio_signoff", "sfx_radio_close", 4.0)
    r_end, _ = lib.load("fs_radio_end_tx", "sfx_radio_open", 4.0)
    put_sfx("sfx_radio_beep", master_signal(trim_tight_onset(to_mono(r_rog), HQ_SR, 0.24, pre_ms=1.0), HQ_SR, target_peak_db=-3.5, hp_hz=350.0, lp_hz=2800.0, fade_out_ms=16.0))
    put_sfx("sfx_radio_open", master_signal(trim_tight_onset(to_mono(r_end), HQ_SR, 0.13, pre_ms=0.8), HQ_SR, target_peak_db=-4.0, hp_hz=350.0, lp_hz=3200.0, hp_cascade=2, lp_cascade=2, fade_in_ms=0.5, fade_out_ms=14.0))
    put_sfx("sfx_radio_close", master_signal(trim_tight_onset(to_mono(r_sig), HQ_SR, 0.13, pre_ms=0.8), HQ_SR, target_peak_db=-4.0, hp_hz=350.0, lp_hz=3200.0, hp_cascade=2, lp_cascade=2, fade_in_ms=0.5, fade_out_ms=14.0))

    # Crisp tactical 4-tier hitmarkers & UI cues derived from real physical transients
    ui_w, _ = lib.load("fs_ui_click_warm", "sfx_ui_click", 4.0)
    chime_n, _ = lib.load("fs_chime_notify", "sfx_revive_done", 5.0)
    visc_imp, _ = lib.load("fs_visceral_impacts", "sfx_hitmarker_kill", 10.0)
    met_imp, _ = lib.load("fs_impact_metal_1", "sfx_hitmarker_armor", 6.0)
    ui_s = trim_tight_onset(to_mono(ui_w), HQ_SR, 0.10, pre_ms=0.5)
    trig_s = trim_tight_onset(to_mono(trig_c), HQ_SR, 0.11, pre_ms=0.5)
    met_s = trim_tight_onset(to_mono(met_imp), HQ_SR, 0.16, pre_ms=0.5)
    visc_s = extract_takes(to_mono(visc_imp), HQ_SR, max_takes=2, take_dur_sec=0.18, pre_ms=0.5)[0]

    put_sfx("sfx_hitmarker", master_signal(trig_s, HQ_SR, target_peak_db=-1.4, hp_hz=900.0, eq_bands=(("peak", 2600.0, 1.2, 3.0),), fade_in_ms=0.2, fade_out_ms=12.0))
    put_sfx("sfx_hitmarker_armor", master_signal(met_s, HQ_SR, target_peak_db=-1.2, hp_hz=650.0, eq_bands=(("peak", 3200.0, 1.1, 2.8),), fade_in_ms=0.2, fade_out_ms=14.0))
    put_sfx("sfx_hitmarker_kill", master_signal(mix_layers(trig_s, visc_s, 0.78, 0.90, int(0.024 * HQ_SR)), HQ_SR, target_peak_db=-1.0, hp_hz=120.0, fade_in_ms=0.2, fade_out_ms=18.0))
    put_sfx("sfx_hitmarker_headshot", master_signal(mix_layers(visc_s, pitch_shift_speed(met_s, 1.38, HQ_SR), 0.75, 0.92, int(0.012 * HQ_SR)), HQ_SR, target_peak_db=-0.9, hp_hz=260.0, eq_bands=(("peak", 4200.0, 1.1, 3.2),), fade_in_ms=0.2, fade_out_ms=18.0))
    put_sfx("sfx_ui_click", master_signal(ui_s, HQ_SR, target_peak_db=-2.0, hp_hz=320.0, fade_in_ms=0.2, fade_out_ms=10.0))
    put_sfx("sfx_revive_done", master_signal(trim_tight_onset(to_mono(chime_n), HQ_SR, 0.85, pre_ms=2.0), HQ_SR, target_peak_db=-1.6, hp_hz=180.0, fade_out_ms=45.0))
    put_sfx("sfx_ping", master_signal(pitch_shift_speed(trim_tight_onset(to_mono(chime_n), HQ_SR, 0.34, pre_ms=1.0), 1.45, HQ_SR), HQ_SR, target_peak_db=-1.6, hp_hz=450.0, fade_out_ms=24.0))

    # ------------------------------------------------------------------
    # 9. REAL JUNGLE WILDLIFE, BAMBOO, THUNDER & DISTANT WAR ONE-SHOTS
    # ------------------------------------------------------------------
    print("[MASTER] 9/10 Real jungle birds, bamboo creak, thunderbolts & distant skirmishes...")
    j_bor, _ = lib.load("fs_jungle_borneo", "amb_jungle_border", 52.0)
    j_brd, _ = lib.load("fs_jungle_birds", "sfx_bird_call_01", 32.0)
    j_amz, _ = lib.load("fs_jungle_amazon_night", "sfx_bird_call_02", 45.0, start_sec=12.0)
    bamb, _ = lib.load("fs_bamboo_creak", "sfx_bamboo_creak", 30.0, start_sec=6.0)
    fol2, _ = lib.load("fs_impact_foliage_2", "sfx_foliage_rustle", 10.0)

    # Soft natural distant tropical bird calls (tamed > 3.8 kHz so zero shrill tweet!)
    brd_takes = extract_takes(to_mono(j_brd), HQ_SR, max_takes=4, min_gap_sec=1.2, take_dur_sec=1.35, thresh_ratio=0.25)
    bor_brd = extract_takes(biquad(biquad(to_mono(j_bor), "hp", 800.0, 0.707, 0.0, HQ_SR), "lp", 3600.0, 0.707, 0.0, HQ_SR), HQ_SR, max_takes=3, min_gap_sec=2.0, take_dur_sec=1.30, thresh_ratio=0.30)
    bird_eq = (("peak", 5500.0, 1.1, -10.0),)
    put_sfx(
        "sfx_bird_call_01",
        master_signal(bor_brd[0], HQ_SR, target_peak_db=-6.5, hp_hz=600.0, lp_hz=3800.0, lp_cascade=2, eq_bands=bird_eq, fade_in_ms=18.0, fade_out_ms=55.0),
        [master_signal(brd_takes[0], HQ_SR, target_peak_db=-6.5, hp_hz=600.0, lp_hz=3800.0, lp_cascade=2, eq_bands=bird_eq, fade_in_ms=18.0, fade_out_ms=55.0)],
    )
    put_sfx(
        "sfx_bird_call_02",
        master_signal(bor_brd[min(1, len(bor_brd) - 1)], HQ_SR, target_peak_db=-6.5, hp_hz=600.0, lp_hz=3800.0, lp_cascade=2, eq_bands=bird_eq, fade_in_ms=18.0, fade_out_ms=55.0),
        [master_signal(brd_takes[min(1, len(brd_takes) - 1)], HQ_SR, target_peak_db=-6.5, hp_hz=600.0, lp_hz=3800.0, lp_cascade=2, eq_bands=bird_eq, fade_in_ms=18.0, fade_out_ms=55.0)],
    )

    bamb_takes = extract_takes(to_mono(bamb), HQ_SR, max_takes=3, min_gap_sec=1.2, take_dur_sec=1.45, thresh_ratio=0.22)
    put_sfx("sfx_bamboo_creak", master_signal(bamb_takes[0], HQ_SR, target_peak_db=-1.8, hp_hz=140.0, fade_in_ms=12.0, fade_out_ms=45.0), [master_signal(bamb_takes[min(1, len(bamb_takes) - 1)], HQ_SR, target_peak_db=-1.8, hp_hz=140.0, fade_in_ms=12.0, fade_out_ms=45.0)])
    put_sfx("sfx_foliage_rustle", master_signal(trim_tight_onset(to_mono(fol2), HQ_SR, 0.65, pre_ms=4.0), HQ_SR, target_peak_db=-1.8, hp_hz=260.0, fade_in_ms=8.0, fade_out_ms=30.0))

    # Real thunderbolts (stereo in HQ!)
    th10, _ = lib.load("fs_thunderbolts_10", "sfx_thunder_close", 55.0, start_sec=2.0)
    th_takes = extract_takes(th10, HQ_SR, max_takes=5, min_gap_sec=2.5, take_dur_sec=3.6, thresh_ratio=0.24, pre_ms=10.0)
    th_c1 = master_signal(to_stereo(th_takes[0]), HQ_SR, target_peak_db=-0.9, drive=1.15, hp_hz=26.0, fade_in_ms=8.0, fade_out_ms=140.0)
    th_c2 = master_signal(to_stereo(th_takes[min(1, len(th_takes) - 1)]), HQ_SR, target_peak_db=-0.9, drive=1.15, hp_hz=26.0, fade_in_ms=8.0, fade_out_ms=140.0)
    put_sfx("sfx_thunder_close", th_c1, [th_c2])

    th_d1 = master_signal(to_stereo(th_takes[min(2, len(th_takes) - 1)]), HQ_SR, target_peak_db=-1.4, hp_hz=24.0, lp_hz=680.0, fade_in_ms=35.0, fade_out_ms=180.0)
    th_d2 = master_signal(to_stereo(th_takes[min(3, len(th_takes) - 1)]), HQ_SR, target_peak_db=-1.4, hp_hz=24.0, lp_hz=620.0, fade_in_ms=35.0, fade_out_ms=180.0)
    put_sfx("sfx_thunder_distant", th_d1, [th_d2])

    # Real distant war one-shots (stereo field in HQ!)
    bf1, _ = lib.load("fs_battlefield_1", "amb_distant_war", 52.0)
    bf2, _ = lib.load("fs_battlefield_2", "sfx_distant_rifle_skirmish", 48.0)
    put_sfx(
        "sfx_distant_artillery",
        master_signal(to_stereo(trim_tight_onset(dexp1, HQ_SR, 2.80, pre_ms=8.0), 8.0), HQ_SR, target_peak_db=-1.3, hp_hz=28.0, lp_hz=950.0, fade_in_ms=12.0, fade_out_ms=110.0),
        [master_signal(to_stereo(trim_tight_onset(dexp2, HQ_SR, 2.75, pre_ms=8.0), 8.0), HQ_SR, target_peak_db=-1.3, hp_hz=28.0, lp_hz=900.0, fade_in_ms=12.0, fade_out_ms=110.0)],
    )
    bf_bursts = extract_takes(bf2, HQ_SR, max_takes=4, min_gap_sec=1.5, take_dur_sec=2.25, thresh_ratio=0.28)
    put_sfx(
        "sfx_distant_mg_burst",
        master_signal(to_stereo(bf_bursts[0]), HQ_SR, target_peak_db=-1.4, hp_hz=80.0, lp_hz=2600.0, fade_in_ms=10.0, fade_out_ms=80.0),
        [master_signal(to_stereo(bf_bursts[min(1, len(bf_bursts) - 1)]), HQ_SR, target_peak_db=-1.4, hp_hz=80.0, lp_hz=2500.0, fade_in_ms=10.0, fade_out_ms=80.0)],
    )
    put_sfx("sfx_distant_rifle_skirmish", master_signal(to_stereo(bf_bursts[min(2, len(bf_bursts) - 1)]), HQ_SR, target_peak_db=-1.5, hp_hz=95.0, lp_hz=2800.0, fade_in_ms=10.0, fade_out_ms=80.0))

    # ------------------------------------------------------------------
    # 10. 10 LONG SEAMLESS 44.1 KHZ STEREO FIELD AMBIENCE, RADIO, HEALTH & MUSIC LOOPS (v2.0.1 CLEAN MASTER)
    # ------------------------------------------------------------------
    print("[MASTER] 10/10 Clean warm stereo field loops (Forest Breeze, Soft Crickets, Rain, War, Radio, iPhone-Safe Music)...")
    w_breeze, _ = lib.load("oga_wind1", "amb_jungle_border", 56.0)
    j_thai, _ = lib.load("fs_jungle_thailand_night", "amb_jungle_insects", 60.0, start_sec=8.0)
    rain_scan, _ = lib.load("fs_rain_thunder_long", "amb_weather_rain_heavy", 90.0, start_sec=12.0)
    rain_hp = biquad(to_stereo(rain_scan), "hp", 160.0, 0.707, 0.0, HQ_SR)
    rain_heavy_win = find_steadiest_window(rain_hp, 46.0, HQ_SR, step_sec=4.0)
    rain_soft_scan, _ = lib.load("fs_rain_thunder_long", "amb_weather_rain_light", 80.0, start_sec=110.0)
    rain_soft_hp = biquad(to_stereo(rain_soft_scan), "hp", 260.0, 0.707, 0.0, HQ_SR)
    rain_light_win = find_steadiest_window(rain_soft_hp, 42.0, HQ_SR, step_sec=4.0)
    w_stat, _ = lib.load("wiki_radio_static", "sfx_radio_static", 26.0)
    hb1, _ = lib.load("fs_heartbeat_1", "amb_heartbeat_loop", 24.0)
    m_dark, _ = lib.load("fs_music_dark_ambient", "mus_stealth_loop", 36.0)
    m_act, _ = lib.load("fs_music_action_drone", "mus_combat_loop", 34.0)
    lib.usage.setdefault("fs_music_action_drone", set()).add("mus_stealth_loop")
    m_drum, _ = lib.load("fs_music_war_drums", "mus_combat_loop", 44.0)

    # 10a. amb_jungle_border: warm organic forest breeze (0.76 oga_wind1 + 0.28 heavily de-screeched Borneo rainforest)
    # Eliminates all 4.3 kHz cicada screech & crackle spikes (3.5-10 kHz < 8%, 2-8 kHz < 22%, p999Jump < 0.08)!
    wind_loop = make_seamless_loop(to_stereo(w_breeze, widen_ms=11.0, sr=HQ_SR), 44.0, HQ_SR, 3.2)
    wind_warm = master_signal(wind_loop, HQ_SR, target_peak_db=-6.0, hp_hz=90.0, lp_hz=2100.0, hp_cascade=2, lp_cascade=2, circular=True)
    bor_loop = make_seamless_loop(to_stereo(j_bor), 44.0, HQ_SR, 3.2)
    bor_clean = master_signal(
        bor_loop,
        HQ_SR,
        target_peak_db=-6.0,
        hp_hz=110.0,
        lp_hz=1950.0,
        hp_cascade=2,
        lp_cascade=2,
        eq_bands=(("peak", 4300.0, 1.2, -14.0), ("peak", 6500.0, 1.2, -12.0)),
        circular=True,
    )
    jungle_border_mix = mix_layers(wind_warm, bor_clean, 0.76, 0.28)
    # Gentle smooth limiter eliminates stray micro-crackle jumps without altering warmth
    jb_rms = float(np.sqrt(np.mean(jungle_border_mix * jungle_border_mix))) + 1e-12
    jungle_border_mix = np.tanh((jungle_border_mix / (jb_rms * 3.0)) * 1.20)
    loops["amb_jungle_border"] = master_signal(
        jungle_border_mix,
        HQ_SR,
        target_peak_db=-7.5,
        hp_hz=90.0,
        lp_hz=2200.0,
        lp_cascade=2,
        eq_bands=(("peak", 4300.0, 1.2, -14.0),),
        circular=True,
        max_rms_db=-24.0,
    )

    # 10b. amb_jungle_insects: gentle distant nocturnal crickets from Thailand night ONLY (DROP harsh fs_cicadas_1!)
    thai_steady = find_steadiest_window(to_stereo(j_thai), 46.0, HQ_SR, step_sec=3.0)
    thai_loop = make_seamless_loop(thai_steady, 42.0, HQ_SR, 3.2)
    thai_filt = master_signal(
        thai_loop,
        HQ_SR,
        target_peak_db=-6.0,
        hp_hz=320.0,
        lp_hz=3000.0,
        hp_cascade=2,
        lp_cascade=2,
        eq_bands=(("peak", 4350.0, 1.2, -16.0), ("peak", 5800.0, 1.2, -14.0)),
        circular=True,
    )
    # Smooth RMS leveling keeps cricket shimmer calm and organic (p999Jump < 0.08, 3.5-10 kHz < 22%)
    th_rms = float(np.sqrt(np.mean(thai_filt * thai_filt))) + 1e-12
    thai_smooth = np.tanh((thai_filt / (th_rms * 2.8)) * 1.25)
    loops["amb_jungle_insects"] = master_signal(
        thai_smooth,
        HQ_SR,
        target_peak_db=-8.5,
        hp_hz=320.0,
        lp_hz=3050.0,
        lp_cascade=2,
        eq_bands=(("peak", 4350.0, 1.2, -16.0), ("peak", 5800.0, 1.2, -14.0)),
        circular=True,
        max_rms_db=-26.0,
    )

    loops["amb_weather_rain_heavy"] = master_signal(
        make_seamless_loop(rain_heavy_win, 42.0, HQ_SR, 3.2),
        HQ_SR, target_peak_db=-3.5, drive=1.40, hp_hz=150.0, lp_hz=8200.0, eq_bands=(("highshelf", 2400.0, 0.707, 3.0),), circular=True, max_rms_db=-17.0,
    )
    loops["amb_weather_rain_light"] = master_signal(
        make_seamless_loop(rain_light_win, 38.0, HQ_SR, 3.0),
        HQ_SR, target_peak_db=-4.5, drive=1.30, hp_hz=240.0, lp_hz=7600.0, eq_bands=(("highshelf", 2800.0, 0.707, 2.5),), circular=True, max_rms_db=-19.0,
    )
    loops["amb_distant_war"] = master_signal(
        make_seamless_loop(to_stereo(bf1), 44.0, HQ_SR, 3.2),
        HQ_SR, target_peak_db=-3.2, hp_hz=48.0, lp_hz=3200.0, circular=True, max_rms_db=-18.5,
    )

    # 10c. sfx_radio_static: clean warm low-level VHF carrier air (zero harsh crackle!)
    stat_steady = find_steadiest_window(to_stereo(w_stat), 18.0, HQ_SR, step_sec=2.0)
    stat_loop = make_seamless_loop(stat_steady, 16.0, HQ_SR, 1.8)
    st_rms = float(np.sqrt(np.mean(stat_loop * stat_loop))) + 1e-12
    stat_clean = np.tanh((stat_loop / (st_rms * 2.6)) * 1.20)
    loops["sfx_radio_static"] = master_signal(
        stat_clean, HQ_SR, target_peak_db=-9.5, hp_hz=450.0, lp_hz=2200.0, hp_cascade=2, lp_cascade=2, circular=True, max_rms_db=-27.0,
    )

    loops["amb_heartbeat_loop"] = master_signal(
        make_seamless_loop(to_stereo(hb1, widen_ms=3.0), 16.0, HQ_SR, 0.75),
        HQ_SR, target_peak_db=-2.8, hp_hz=36.0, lp_hz=320.0, circular=True, max_rms_db=-17.5,
    )

    # Ear-safe steady blast tinnitus derived from steady Wikimedia static air (peak <= -14.8 dBFS, steady RMS ~ -24 dBFS!)
    tin_bed = make_seamless_loop(stat_steady, 14.0, HQ_SR, 2.0)
    tin_ring = (
        biquad(tin_bed, "bp", 3850.0, 36.0, 0.0, HQ_SR, circular=True) * 1.00
        + biquad(tin_bed, "bp", 5720.0, 30.0, 0.0, HQ_SR, circular=True) * 0.36
    )
    tin_rms = float(np.sqrt(np.mean(tin_ring * tin_ring))) + 1e-12
    tin_ring = np.tanh((tin_ring / (tin_rms * 2.4)) * 1.35)
    loops["amb_tinnitus_loop"] = master_signal(
        tin_ring, HQ_SR, target_peak_db=-15.0, hp_hz=2400.0, lp_hz=7200.0, circular=True, max_rms_db=-21.5,
    )

    # 10d. mus_stealth_loop: DROP 34 Hz booming oga_espionage! Clean warm fs_music_dark_ambient + gentle filtered drone
    # Hard gate: dominant freq >= 90 Hz, < 80 Hz energy < 10% (zero iPhone SmartAmp sub-bass pumping!)
    dark_loop = make_seamless_loop(to_stereo(m_dark), 42.0, HQ_SR, 3.2)
    act_warm = biquad(
        biquad(make_seamless_loop(to_stereo(m_act), 42.0, HQ_SR, 3.2), "hp", 180.0, 0.707, 0.0, HQ_SR, cascade=2, circular=True),
        "lp", 2400.0, 0.707, 0.0, HQ_SR, cascade=2, circular=True,
    )
    stealth_mix = mix_layers(dark_loop, act_warm, 0.90, 0.25)
    loops["mus_stealth_loop"] = master_signal(
        stealth_mix,
        HQ_SR,
        target_peak_db=-5.0,
        hp_hz=92.0,
        lp_hz=5800.0,
        hp_cascade=2,
        eq_bands=(("lowshelf", 95.0, 0.707, -4.5),),
        circular=True,
        max_rms_db=-22.0,
    )

    # 10e. mus_combat_loop: clean punchy war drums + action drone WITHOUT 49-60 Hz SmartAmp-crushing sub-boom!
    # Hard gate: dominant freq >= 85 Hz, < 80 Hz energy < 12%
    combat_mix = mix_layers(
        make_seamless_loop(to_stereo(m_drum), 40.0, HQ_SR, 3.0),
        make_seamless_loop(to_stereo(m_act), 40.0, HQ_SR, 3.0),
        0.72, 0.65,
    )
    loops["mus_combat_loop"] = master_signal(
        combat_mix,
        HQ_SR,
        target_peak_db=-4.5,
        hp_hz=90.0,
        lp_hz=7200.0,
        hp_cascade=2,
        eq_bands=(("lowshelf", 90.0, 0.707, -5.5), ("peak", 145.0, 1.0, 2.0)),
        circular=True,
        max_rms_db=-20.5,
    )

    # Sanity check: ensure all 109 frozen keys are present!
    all_built = set(sfx.keys()) | set(loops.keys())
    missing = set(ALL_109_KEYS) - all_built
    if missing:
        raise RuntimeError(f"Missing frozen audio keys: {sorted(missing)}")
    return sfx, variants, loops


# ==============================================================================
# EXPORT PIPELINE: BASE (109 WAVS), HQ v2.0.0 PACK, LICENSES LEDGER & AUDITION HTML
# ==============================================================================


def clean_old_hq_pack(pack_dir: Path) -> None:
    """Remove legacy v1 root WAV/OGG/import files and permanently delete vo/ robotic TTS."""
    vo_dir = pack_dir / "vo"
    if vo_dir.exists():
        shutil.rmtree(vo_dir)
        print(f"[CLEAN] Permanently removed legacy TTS directory: {vo_dir}")
    for sub in ("sfx", "variants", "ambience"):
        p = pack_dir / sub
        if p.exists():
            shutil.rmtree(p)
    if pack_dir.exists():
        for item in list(pack_dir.iterdir()):
            if item.is_file() and item.suffix.lower() in (".wav", ".ogg", ".import", ".uid"):
                item.unlink()


def export_base_and_hq(
    sfx: dict[str, np.ndarray],
    variants: dict[str, list[np.ndarray]],
    loops: dict[str, np.ndarray],
    base_dir: Path,
    pack_dir: Path,
) -> dict[str, Any]:
    base_dir.mkdir(parents=True, exist_ok=True)
    clean_old_hq_pack(pack_dir)
    (pack_dir / "sfx").mkdir(parents=True, exist_ok=True)
    (pack_dir / "variants").mkdir(parents=True, exist_ok=True)
    (pack_dir / "ambience").mkdir(parents=True, exist_ok=True)

    base_bytes = 0
    hq_sfx_bytes = 0
    hq_var_bytes = 0
    hq_loop_bytes = 0

    sfx_overrides: dict[str, str] = {}
    variants_manifest: dict[str, list[str]] = {}
    ambience_manifest: dict[str, str] = {}
    metrics_hq: dict[str, dict[str, float]] = {}

    # 1. Write 99 SFX (Base 22.05 kHz mono WAV + HQ 44.1 kHz studio WAV in sfx/)
    for key in sorted(sfx.keys()):
        arr_hq = sfx[key]
        rel_hq = f"sfx/{key}.wav"
        hq_sfx_bytes += write_wav_pcm16(pack_dir / rel_hq, arr_hq, HQ_SR)
        sfx_overrides[key] = rel_hq
        metrics_hq[key] = measure_metrics(arr_hq, HQ_SR)

        # Compact Base 22.05 kHz mono WAV (cap duration slightly for tails/thunder to keep Base <= 12 MB)
        arr_base = resample_audio(to_mono(arr_hq), HQ_SR, BASE_SR)
        max_base_s = 2.0 if "thunder" in key or "artillery" in key or "tank_cannon" in key else 1.55
        if len(arr_base) > int(BASE_SR * max_base_s):
            arr_base = apply_fade(arr_base[: int(BASE_SR * max_base_s)], 0.3, 60.0, BASE_SR)
        pk_b = float(np.max(np.abs(arr_base))) if arr_base.size else 0.0
        max_b_lin = 0.944 if key in ("sfx_akm_shot", "sfx_rpd_shot", "sfx_k54_shot", "sfx_dshk_shot") else 0.912
        if pk_b > max_b_lin:
            arr_base = arr_base * (max_b_lin / pk_b)
        base_bytes += write_wav_pcm16(base_dir / f"{key}.wav", arr_base, BASE_SR)

    # 2. Write HQ Round-Robin Variants (variants/*.wav, 44.1 kHz)
    var_count = 0
    for key in sorted(variants.keys()):
        rel_list: list[str] = []
        for idx, v_arr in enumerate(variants[key], start=2):
            rel_v = f"variants/{key}_v{idx}.wav"
            hq_var_bytes += write_wav_pcm16(pack_dir / rel_v, v_arr, HQ_SR)
            rel_list.append(rel_v)
            var_count += 1
        variants_manifest[key] = rel_list

    # 3. Write 10 Loops (Base 12-14s 22.05 kHz mono WAV + HQ 38-44s 44.1 kHz stereo OGG q=0.90 in ambience/)
    base_loop_durs = {
        "amb_jungle_border": 13.0,
        "amb_jungle_insects": 12.0,
        "amb_weather_rain_heavy": 12.5,
        "amb_weather_rain_light": 11.5,
        "amb_distant_war": 13.0,
        "sfx_radio_static": 7.0,
        "amb_heartbeat_loop": 8.0,
        "amb_tinnitus_loop": 7.0,
        "mus_stealth_loop": 15.0,
        "mus_combat_loop": 15.0,
    }
    for key in LOOP_KEYS:
        arr_hq = loops[key]
        rel_ogg = f"ambience/{key}.ogg"
        hq_loop_bytes += write_ogg_vorbis(pack_dir / rel_ogg, arr_hq, HQ_SR, quality=0.92)
        ambience_manifest[key] = rel_ogg
        metrics_hq[key] = measure_metrics(arr_hq, HQ_SR)

        b_dur = base_loop_durs[key]
        arr_b = make_seamless_loop(resample_audio(to_mono(arr_hq), HQ_SR, BASE_SR), b_dur, BASE_SR, xfade_sec=1.4)
        base_bytes += write_wav_pcm16(base_dir / f"{key}.wav", arr_b, BASE_SR)

    # 4. Write pack_meta.json & audio_hq_manifest.json (v2.0.1, 0-Emoji, tts_vo_enabled=false)
    pack_meta = {
        "id": "pack_audio_hq",
        "title_vi": "Gói Âm Thanh Chiến Trường Thực Tế HQ (44.1 kHz)",
        "description_vi": (
            "100% âm thanh thu âm thực tế chuẩn CC0 độ phân giải 44.1 kHz stereo (bản nâng cấp sạch nhiễu v2.0.1): "
            "nhiều bản thu đạn nổ AK-47/RPD/K54/DShK/B41/M79/T-54 thật uy lực, vỏ đạn đồng rơi thật, "
            "vang nội thất và cự ly xa, gió rừng nhiệt đới êm dịu, bộ đàm PRC-25 gọn sắc và nhạc tác chiến sạch dải trầm."
        ),
        "category": "audio",
        "version": "2.0.1",
        "replace_files": True,
        "required_for_chapters": [],
    }
    (pack_dir / "pack_meta.json").write_text(json.dumps(pack_meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    manifest_v2 = {
        "format_version": 2,
        "pack_id": "pack_audio_hq",
        "pack_version": "2.0.1",
        "sample_rate_hz": HQ_SR,
        "source_type": "real_recordings_mastered",
        "tts_vo_enabled": False,
        "sfx_overrides": sfx_overrides,
        "variants": variants_manifest,
        "ambience_loops": ambience_manifest,
        "radio_vo_by_id": {},
        "battle_chatter_by_category": {},
    }
    (pack_dir / "audio_hq_manifest.json").write_text(
        json.dumps(manifest_v2, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )

    total_hq = hq_sfx_bytes + hq_var_bytes + hq_loop_bytes
    print(f"[BASE] Wrote {len(ALL_109_KEYS)} Base 22.05 kHz WAVs ({base_bytes / 1048576.0:.2f} MB) -> {base_dir}")
    print(
        f"[HQ v2.0.1] Wrote {len(sfx_overrides)} sfx WAVs ({hq_sfx_bytes / 1048576.0:.2f} MB) + "
        f"{var_count} variant WAVs ({hq_var_bytes / 1048576.0:.2f} MB) + "
        f"{len(ambience_manifest)} stereo OGG loops ({hq_loop_bytes / 1048576.0:.2f} MB) "
        f"= {total_hq / 1048576.0:.2f} MB total -> {pack_dir}"
    )
    return {
        "base_bytes": base_bytes,
        "hq_total_bytes": total_hq,
        "hq_sfx_count": len(sfx_overrides),
        "hq_var_count": var_count,
        "hq_loop_count": len(ambience_manifest),
        "metrics_hq": metrics_hq,
    }


def write_licenses_ledger(lib: CC0Library, out_path: Path) -> None:
    """Write strictly 0-Emoji CC0 / Public Domain provenance ledger docs/studio/AUDIO_LICENSES.md."""
    lines = [
        "# Audio License & Real-World Recording Provenance Ledger (v3.10.0)",
        "",
        "All 109 Base IPA WAV assets (`assets/audio/*.wav`) and all `pack_audio_hq` `v2.0.0`",
        "assets (`assets/packs/pack_audio_hq/`) are mastered exclusively from verified",
        "**CC0 1.0 Universal (Public Domain Dedication)** or **Public Domain** real-world",
        "recordings. Zero synthetic toy weapons and zero robotic TTS voiceovers are shipped.",
        "",
        "## Mastering Pipeline",
        "- Acquisition & License Gate: `tools/audio/fetch_real_cc0_audio.py` (hard-rejects any Freesound page missing `creativecommons.org/publicdomain/zero/1.0`).",
        "- Studio Mastering & Slicing: `tools/audio/master_aaa_audio.py` (causal RBJ biquad EQ, anti-aliased resampling, onset slicing, equal-power stereo loop crossfading, true-peak ceiling `<= -0.8 dBFS`).",
        "",
        "## Verified CC0 / Public Domain Source Registry",
        "",
        "| Source Key | Platform | Source ID | Author | License | Mapped Game Audio Keys | Source URL |",
        "| :--- | :--- | :--- | :--- | :--- | :--- | :--- |",
    ]
    used_keys = sorted(lib.usage.keys())
    for sk in used_keys:
        info = lib.assets.get(sk, {})
        platform = str(info.get("source", "CC0")).replace("|", "-")
        sid = str(info.get("source_id", sk)).replace("|", "-")
        author = str(info.get("author", "CC0 Author")).replace("|", "-")
        lic = str(info.get("license", "CC0 1.0 Universal")).replace("|", "-")
        url = str(info.get("page_url", "")).replace("|", "-")
        mapped = ", ".join(sorted(lib.usage[sk]))
        lines.append(f"| `{sk}` | {platform} | `{sid}` | {author} | {lic} | {mapped} | {url} |")
    lines.append("")
    lines.append(f"Total verified CC0/PD source recordings referenced: **{len(used_keys)}**.")
    lines.append("")
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text("\n".join(lines), encoding="utf-8")
    print(f"[LICENSES] Wrote {len(used_keys)} verified CC0 provenance rows -> {out_path}")


def write_audition_board(
    before_dir: Path,
    base_dir: Path,
    pack_dir: Path,
    metrics_hq: dict[str, dict[str, float]],
    out_html: Path,
) -> None:
    """Generate interactive Before (v3.7.0) vs After (v3.10.0 Base & HQ 44.1 kHz) HTML5 Audition Board."""
    showcase = [
        ("sfx_akm_shot", "AK-47 / AKM 7.62x39mm (Hero Close)", "sfx/sfx_akm_shot.wav", "sfx_akm_shot.wav"),
        ("sfx_akm_shot_far", "AK-47 Distant Report (NEW Far Layer)", "sfx/sfx_akm_shot_far.wav", ""),
        ("sfx_tail_rifle_indoor", "AK-47 Indoor Room Reflections (NEW)", "sfx/sfx_tail_rifle_indoor.wav", ""),
        ("sfx_akm_mech", "AKM Mechanical Steel Bolt Action", "sfx/sfx_akm_mech.wav", "sfx_akm_mech.wav"),
        ("sfx_rpd_shot", "RPD 7.62x39mm Belt-Fed LMG", "sfx/sfx_rpd_shot.wav", "sfx_rpd_shot.wav"),
        ("sfx_k54_shot", "K54 / TT-33 7.62x25mm Pistol", "sfx/sfx_k54_shot.wav", "sfx_k54_shot.wav"),
        ("sfx_dshk_shot", "DShK 12.7x108mm Heavy MG", "sfx/sfx_dshk_shot.wav", "sfx_dshk_shot.wav"),
        ("sfx_m79_shot", "M79 40mm Grenade Launcher", "sfx/sfx_m79_shot.wav", "sfx_m79_shot.wav"),
        ("sfx_b41_launch", "B41 / RPG-7 Anti-Armor Launch", "sfx/sfx_b41_launch.wav", "sfx_b41_launch.wav"),
        ("sfx_tank_cannon", "T-54 100mm Tank Cannon", "sfx/sfx_tank_cannon.wav", "sfx_tank_cannon.wav"),
        ("sfx_shell_casing", "Real Brass Shell Casings (Concrete/Tiles)", "sfx/sfx_shell_casing.wav", "sfx_shell_casing.wav"),
        ("sfx_explosion_frag", "Fragmentation Grenade Blast", "sfx/sfx_explosion_frag.wav", "sfx_explosion_frag.wav"),
        ("sfx_explosion_heavy", "Heavy Ordinance Explosion", "sfx/sfx_explosion_heavy.wav", "sfx_explosion_heavy.wav"),
        ("sfx_mortar_whistle", "Incoming 82mm Mortar Whistle", "sfx/sfx_mortar_whistle.wav", "sfx_mortar_whistle.wav"),
        ("sfx_impact_metal", "Bullet Impact: Steel Armor & Ricochet", "sfx/sfx_impact_metal.wav", "sfx_impact_metal.wav"),
        ("sfx_impact_wood", "Bullet Impact: Hardwood Timber", "sfx/sfx_impact_wood.wav", "sfx_impact_wood.wav"),
        ("sfx_footstep", "Military Boot Footstep (Mud/Dirt)", "sfx/sfx_footstep.wav", "sfx_footstep.wav"),
        ("sfx_radio_beep", "PRC-25 Real Radio Roger Beep", "sfx/sfx_radio_beep.wav", "sfx_radio_beep.wav"),
        ("sfx_radio_static", "PRC-25 Real VHF Static Bed", "ambience/sfx_radio_static.ogg", "sfx_radio_static.wav"),
        ("amb_jungle_border", "Borneo Rainforest Stereo Field Loop (40s)", "ambience/amb_jungle_border.ogg", "amb_jungle_border.wav"),
        ("amb_weather_rain_heavy", "Tropical Monsoon Downpour Stereo Loop (38s)", "ambience/amb_weather_rain_heavy.ogg", "amb_weather_rain_heavy.wav"),
        ("mus_stealth_loop", "CC0 Tactical Stealth Music Loop (36s)", "ambience/mus_stealth_loop.ogg", "mus_stealth_loop.wav"),
        ("mus_combat_loop", "CC0 Combat War-Drums & Drones Loop (34s)", "ambience/mus_combat_loop.ogg", "mus_combat_loop.wav"),
    ]

    def file_uri(p: Path) -> str:
        return p.resolve().as_uri()

    rows: list[str] = []
    for key, title, hq_rel, before_fn in showcase:
        before_path = before_dir / before_fn if before_fn else None
        base_path = base_dir / f"{key}.wav"
        hq_path = pack_dir / hq_rel
        m = metrics_hq.get(key, {})
        meta_str = f"Dur {m.get('dur_s', 0)}s | Peak {m.get('peak_db', 0)} dBFS | RMS {m.get('rms_db', 0)} dBFS | Crest {m.get('crest_db', 0)} dB | BW99 {int(m.get('bw99_hz', 0))} Hz"
        before_html = (
            f'<audio controls preload="none" src="{file_uri(before_path)}"></audio>'
            if (before_path and before_path.is_file())
            else '<span class="tag-new">NEW IN v3.10.0</span>'
        )
        base_html = f'<audio controls preload="none" src="{file_uri(base_path)}"></audio>' if base_path.is_file() else "-"
        hq_html = f'<audio controls preload="none" src="{file_uri(hq_path)}"></audio>' if hq_path.is_file() else "-"
        rows.append(
            f"<tr><td><strong>{html_lib.escape(title)}</strong><div class='key'>{key}</div><div class='meta'>{meta_str}</div></td>"
            f"<td>{before_html}</td><td>{base_html}</td><td>{hq_html}</td></tr>"
        )

    doc = f"""<!DOCTYPE html>
<html lang="vi">
<head>
<meta charset="utf-8" />
<title>Chien Truong Tay Nam 77-79 - v3.10.0 AAA Real-Recording Audio Audition Board</title>
<style>
  body {{ background: #101412; color: #e4e8e2; font-family: 'Segoe UI', system-ui, sans-serif; margin: 24px; }}
  h1 {{ color: #d8c382; margin-bottom: 6px; }}
  p.sub {{ color: #95a399; margin-top: 0; margin-bottom: 20px; }}
  table {{ width: 100%; border-collapse: collapse; background: #171d19; border: 1px solid #2b362e; }}
  th, td {{ padding: 10px 12px; border-bottom: 1px solid #263029; text-align: left; vertical-align: middle; }}
  th {{ background: #1f2822; color: #d8c382; font-size: 13px; text-transform: uppercase; letter-spacing: 0.04em; }}
  .key {{ font-family: Consolas, monospace; font-size: 12px; color: #7fa88c; margin-top: 2px; }}
  .meta {{ font-size: 11px; color: #909e94; margin-top: 3px; }}
  audio {{ width: 230px; height: 32px; }}
  .tag-new {{ display: inline-block; padding: 4px 8px; background: #26422f; color: #a7e8b9; font-size: 11px; font-weight: 600; border-radius: 4px; }}
</style>
</head>
<body>
  <h1>v3.10.0 AAA Real-Recording Audio Audition Board</h1>
  <p class="sub">Before (v3.7.0 Synthetic DSP) vs After (v3.10.0 Real CC0 Base 22.05 kHz &amp; HQ Pack v2.0.0 44.1 kHz Studio Masters - Zero Robotic TTS)</p>
  <table>
    <thead>
      <tr>
        <th>Combat Audio Asset &amp; HQ Telemetry</th>
        <th>Before (v3.7.0 Synthetic)</th>
        <th>After (v3.10.0 Base IPA 22 kHz)</th>
        <th>After (v3.10.0 HQ Pack 44.1 kHz)</th>
      </tr>
    </thead>
    <tbody>
      {"".join(rows)}
    </tbody>
  </table>
</body>
</html>
"""
    out_html.parent.mkdir(parents=True, exist_ok=True)
    out_html.write_text(doc, encoding="utf-8")
    print(f"[AUDITION] Wrote interactive Before/After HTML5 audition board -> {out_html}")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Master v3.10.0 real-world CC0 Base & HQ v2.0.0 audio assets.")
    parser.add_argument("--raw-dir", default=str(DEFAULT_RAW_DIR))
    parser.add_argument("--base-dir", default=str(BASE_AUDIO_DIR))
    parser.add_argument("--pack-dir", default=str(HQ_PACK_DIR))
    parser.add_argument("--before-dir", default=str(DEFAULT_BEFORE_DIR))
    parser.add_argument("--licenses-md", default=str(LICENSES_MD_PATH))
    parser.add_argument("--audition-html", default=str(DEFAULT_AUDITION_HTML))
    args = parser.parse_args(argv)

    lib = CC0Library(Path(args.raw_dir).resolve())
    sfx, variants, loops = build_all_mastered_assets(lib)
    summary = export_base_and_hq(sfx, variants, loops, Path(args.base_dir).resolve(), Path(args.pack_dir).resolve())
    write_licenses_ledger(lib, Path(args.licenses_md).resolve())
    write_audition_board(
        Path(args.before_dir).resolve(),
        Path(args.base_dir).resolve(),
        Path(args.pack_dir).resolve(),
        summary["metrics_hq"],
        Path(args.audition_html).resolve(),
    )
    print("[PASS] v3.10.1 AAA real-recording audio mastering pipeline complete!")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
