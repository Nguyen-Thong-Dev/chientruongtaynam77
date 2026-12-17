#!/usr/bin/env python3
"""Studio HQ 44.1 kHz Combat Audio & Vietnamese Neural VO Pack Builder (pack_audio_hq).

Generates the modular Asset-Only DLC directory ``assets/packs/pack_audio_hq/``:
  - 91 upgraded 44,100 Hz PCM16 WAV combat SFX (stereo outdoor tails & thunder, mono 3D SFX)
  - 45 round-robin acoustic variant WAVs in ``variants/`` to eliminate machine-gunning
  - 10 seamless 44,100 Hz Ogg Vorbis ambience/weather/war/heartbeat/tinnitus/music loops (10-16s stereo)
  - 105 authentic PRC-25 military VHF radio Vietnamese VO lines in ``vo/radio/``
    (all 34 chapter objective lines from ch00..ch05 + all 71 squad tactical lines from data/squad.json)
  - 36 open-air 3D shouted squad battle chatter callouts in ``vo/chatter/`` (12 categories x 3 soldiers)
  - ``pack_meta.json`` and ``audio_hq_manifest.json`` (0-Emoji Gate compliant)

Strictly Asset-Only inside ``assets/packs/pack_audio_hq/`` (.wav, .ogg, .json ONLY).
Temporary TTS MP3 files are synthesized in scratch space outside the repository and cleaned up.
Cross-platform py_compile safe (Windows Media Foundation and libsndfile are loaded lazily at runtime).
"""

from __future__ import annotations

import argparse
import asyncio
import ctypes
import glob
import json
import math
import os
import shutil
import socket
import sys
import tempfile
import wave
from pathlib import Path
from typing import Any

import numpy as np

# Allow importing shared DSP synthesis engine from tools/audio/generate_fps_audio.py
SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import generate_fps_audio as dsp  # noqa: E402

PROJECT_ROOT = Path(SCRIPT_DIR).parent.parent.resolve()
PACK_DIR = PROJECT_ROOT / "assets" / "packs" / "pack_audio_hq"
DEFAULT_SCRATCH_TMP = Path(tempfile.gettempdir()) / "cttn77_tts_tmp"
DEFAULT_SNDFILE_DIRS = (
    r"C:\Program Files\Blender Foundation\Blender 5.3\blender.shared",
    r"C:\Program Files\Blender Foundation\Blender 5.2\blender.shared",
    r"C:\Program Files\Blender Foundation\Blender 4.4\blender.shared",
)

HQ_SAMPLE_RATE = 44100
RADIO_VO_SR = 22050
CHATTER_VO_SR = 44100

TTS_VOICE = "vi-VN-NamMinhNeural"
CALLSIGN_VOICE_PROFILES: dict[str, dict[str, str]] = {
    "HUNG-30": {"pitch": "-8Hz", "radio_rate": "+7%", "chatter_rate": "+13%", "slug": "hung"},
    "NAM-32": {"pitch": "+6Hz", "radio_rate": "+9%", "chatter_rate": "+15%", "slug": "nam"},
    "DUNG-33": {"pitch": "-2Hz", "radio_rate": "+8%", "chatter_rate": "+14%", "slug": "dung"},
}

# 12 Tactical 3D Squad Battle Chatter categories x 3 soldiers = 36 distinct shouted lines
BATTLE_CHATTER_LINES: dict[str, dict[str, str]] = {
    "enemy_spotted": {
        "HUNG-30": "Phát hiện địch phía trước! Chuẩn bị nổ súng!",
        "NAM-32": "Thấy địch rồi! Bên kia hàng cây!",
        "DUNG-33": "Có địch phía trước! Tìm chỗ nấp ngay!",
    },
    "suppressing": {
        "HUNG-30": "Bắn chế áp ghìm đầu chúng xuống!",
        "NAM-32": "RPD khai hỏa chế áp! Anh em cơ động đi!",
        "DUNG-33": "Đang ghìm hỏa lực địch! Tiến lên!",
    },
    "advancing": {
        "HUNG-30": "Tiểu đội 3 tiến lên! Chiếm tuyến trước!",
        "NAM-32": "Đang vận động lên trước! Yểm trợ cho tôi!",
        "DUNG-33": "Tôi bật lên vật che phía trước đây!",
    },
    "flanking": {
        "HUNG-30": "Đánh thọc sườn! Vòng sang cánh trái!",
        "NAM-32": "Tôi mở góc bắn bên cánh phải!",
        "DUNG-33": "Đang bọc sườn áp sát ổ súng địch!",
    },
    "reloading": {
        "HUNG-30": "Đang thay băng đạn! Yểm trợ tôi!",
        "NAM-32": "Hết băng RPD rồi! Chờ tôi nạp đạn!",
        "DUNG-33": "Thay đạn! Che chắn cho tôi mấy giây!",
    },
    "grenade_out": {
        "HUNG-30": "Ném lựu đạn! Cúi đầu xuống!",
        "NAM-32": "Lựu đạn bay rồi! Coi chừng nổ!",
        "DUNG-33": "Tặng chúng quả lựu đạn này!",
    },
    "b41_fire": {
        "HUNG-30": "Tránh luồng phụt phía sau! B41 khai hỏa!",
        "NAM-32": "Bắn B41 phá công sự địch ngay!",
        "DUNG-33": "Khóa mục tiêu rồi! Đạn B41 rời nòng!",
    },
    "enemy_killed": {
        "HUNG-30": "Hạ gọn một tên! Tiếp tục quét sạch!",
        "NAM-32": "Trúng đích! Một hỏa điểm vừa im bặt!",
        "DUNG-33": "Tiêu diệt mục tiêu rồi! Cảnh giác hai sườn!",
    },
    "taking_fire": {
        "HUNG-30": "Địch bắn rát quá! Nép sát vào vật che!",
        "NAM-32": "Bị lộ rồi! Hỏa lực địch tập trung phía này!",
        "DUNG-33": "Đạn bay sát đầu! Cúi thấp xuống anh em!",
    },
    "downed": {
        "HUNG-30": "Tôi trúng đạn rồi! Cần hỗ trợ gấp!",
        "NAM-32": "Á! Bị thương nặng rồi, kéo tôi vào chỗ kín!",
        "DUNG-33": "Gục rồi đồng đội ơi! Cứu tôi với!",
    },
    "reviving": {
        "HUNG-30": "Cố lên đồng đội! Tôi đang băng bó cho anh!",
        "NAM-32": "Nằm yên nhé! Để tôi kéo anh khỏi làn đạn!",
        "DUNG-33": "Dũng tới rồi! Giữ chặt, cầm máu ngay đây!",
    },
    "resupply": {
        "HUNG-30": "Bắt lấy băng đạn dự trữ này!",
        "NAM-32": "Tiếp đạn đây! Nạp đầy rồi đánh tiếp!",
        "DUNG-33": "Đạn và băng cứu thương đây! Nhận lấy ngay!",
    },
}


# ==============================================================================
# LAZY RUNTIME CODEC BRIDGES: LIBSNDFILE (OGG VORBIS WRITE) & WIN MF (MP3 DECODE)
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
    """Lazily load libsndfile-1.2.2 for native Ogg Vorbis encoding."""
    global _SNDFILE_LIB
    if _SNDFILE_LIB is not None:
        return _SNDFILE_LIB

    candidates: list[str] = []
    env_path = os.environ.get("SNDFILE_DLL", "").strip()
    if env_path:
        candidates.append(env_path)
    for d in DEFAULT_SNDFILE_DIRS:
        dll_path = os.path.join(d, "sndfile.dll")
        if os.path.isfile(dll_path):
            candidates.append(dll_path)

    lib = None
    for path in candidates:
        folder = os.path.dirname(path)
        if hasattr(os, "add_dll_directory") and os.path.isdir(folder):
            os.add_dll_directory(folder)
        lib = ctypes.CDLL(path)
        break

    if lib is None:
        # Fallback for POSIX / Linux systems with libsndfile installed
        lib = ctypes.CDLL("libsndfile.so.1")

    lib.sf_open.argtypes = [ctypes.c_char_p, ctypes.c_int, ctypes.POINTER(_SFInfo)]
    lib.sf_open.restype = ctypes.c_void_p
    lib.sf_close.argtypes = [ctypes.c_void_p]
    lib.sf_close.restype = ctypes.c_int
    lib.sf_writef_float.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_float), ctypes.c_int64]
    lib.sf_writef_float.restype = ctypes.c_int64
    lib.sf_command.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_void_p, ctypes.c_int]
    lib.sf_command.restype = ctypes.c_int
    lib.sf_strerror.argtypes = [ctypes.c_void_p]
    lib.sf_strerror.restype = ctypes.c_char_p
    _SNDFILE_LIB = lib
    return lib


def write_ogg_vorbis(path: Path, samples: np.ndarray, sr: int, quality: float = 0.72) -> int:
    """Write mono (N,) or stereo (N, 2) float samples to Ogg Vorbis via libsndfile."""
    sf = _get_libsndfile()
    path.parent.mkdir(parents=True, exist_ok=True)
    arr = np.asarray(samples, dtype=np.float32)
    arr = np.clip(np.nan_to_num(arr, nan=0.0, posinf=0.0, neginf=0.0), -0.995, 0.995)
    if arr.ndim == 1:
        channels = 1
        frames = arr.shape[0]
    else:
        channels = arr.shape[1]
        frames = arr.shape[0]
    contig = np.ascontiguousarray(arr, dtype=np.float32)

    SF_FORMAT_OGG_VORBIS = 0x200000 | 0x0060
    SFM_WRITE = 0x20
    SFC_SET_VBR_ENCODING_QUALITY = 0x1301

    info = _SFInfo(0, int(sr), int(channels), SF_FORMAT_OGG_VORBIS, 0, 0)
    handle = sf.sf_open(str(path).encode("utf-8"), SFM_WRITE, ctypes.byref(info))
    if not handle:
        err = sf.sf_strerror(None).decode("utf-8", errors="replace")
        raise RuntimeError(f"libsndfile sf_open failed for {path}: {err}")
    try:
        q = ctypes.c_double(float(quality))
        sf.sf_command(handle, SFC_SET_VBR_ENCODING_QUALITY, ctypes.byref(q), ctypes.sizeof(q))
        # Stream in 16,384-frame chunks to avoid libsndfile/libvorbis Windows 1 MB stack overflow
        chunk_frames = 16384
        written_total = 0
        offset = 0
        while offset < frames:
            end = min(frames, offset + chunk_frames)
            chunk = np.ascontiguousarray(contig[offset:end], dtype=np.float32)
            cnt = end - offset
            w = sf.sf_writef_float(handle, chunk.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), cnt)
            if w != cnt:
                raise RuntimeError(f"libsndfile short write for {path}: {w}/{cnt} frames at offset {offset}")
            written_total += w
            offset = end
        if written_total != frames:
            raise RuntimeError(f"libsndfile total short write for {path}: {written_total}/{frames} frames")
    finally:
        sf.sf_close(handle)
    return path.stat().st_size


class _GUID(ctypes.Structure):
    _fields_ = [
        ("Data1", ctypes.c_uint32),
        ("Data2", ctypes.c_uint16),
        ("Data3", ctypes.c_uint16),
        ("Data4", ctypes.c_ubyte * 8),
    ]


def _make_guid(d1: int, d2: int, d3: int, *b: int) -> _GUID:
    return _GUID(d1, d2, d3, (ctypes.c_ubyte * 8)(*b))


def decode_mp3_windows_mf(mp3_path: Path) -> tuple[np.ndarray, int]:
    """Decode an MP3 file to mono float64 PCM via built-in Windows Media Foundation."""
    if sys.platform != "win32":
        raise RuntimeError("Windows Media Foundation MP3 decoder requires Windows.")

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
    if mfplat.MFStartup(0x00020070, 0) != 0:
        raise RuntimeError("MFStartup failed.")

    def vcall(obj_ptr: Any, idx: int, restype: Any, *args_and_types: tuple[Any, Any]) -> Any:
        vtbl = ctypes.cast(obj_ptr, ctypes.POINTER(ctypes.POINTER(ctypes.c_void_p))).contents
        types = [ctypes.c_void_p] + [t for t, _ in args_and_types]
        vals = [obj_ptr] + [v for _, v in args_and_types]
        fn = ctypes.WINFUNCTYPE(restype, *types)(vtbl[idx])
        return fn(*vals)

    reader = ctypes.c_void_p()
    try:
        hr = mfrw.MFCreateSourceReaderFromURL(ctypes.c_wchar_p(str(mp3_path)), None, ctypes.byref(reader))
        if hr != 0:
            raise RuntimeError(f"MFCreateSourceReaderFromURL failed for {mp3_path}: 0x{hr & 0xFFFFFFFF:08x}")

        FIRST_AUDIO = 0xFFFFFFFD
        ALL_STREAMS = 0xFFFFFFFE
        vcall(reader, 4, ctypes.c_long, (ctypes.c_uint32, ALL_STREAMS), (ctypes.c_int, 0))
        vcall(reader, 4, ctypes.c_long, (ctypes.c_uint32, FIRST_AUDIO), (ctypes.c_int, 1))

        mtype = ctypes.c_void_p()
        mfplat.MFCreateMediaType(ctypes.byref(mtype))
        vcall(mtype, 24, ctypes.c_long, (ctypes.POINTER(_GUID), ctypes.byref(MF_MT_MAJOR_TYPE)), (ctypes.POINTER(_GUID), ctypes.byref(MFMediaType_Audio)))
        vcall(mtype, 24, ctypes.c_long, (ctypes.POINTER(_GUID), ctypes.byref(MF_MT_SUBTYPE)), (ctypes.POINTER(_GUID), ctypes.byref(MFAudioFormat_Float)))
        hr = vcall(reader, 7, ctypes.c_long, (ctypes.c_uint32, FIRST_AUDIO), (ctypes.c_void_p, None), (ctypes.c_void_p, mtype))
        vcall(mtype, 2, ctypes.c_ulong)
        if hr != 0:
            raise RuntimeError(f"SetCurrentMediaType failed: 0x{hr & 0xFFFFFFFF:08x}")

        actual = ctypes.c_void_p()
        vcall(reader, 6, ctypes.c_long, (ctypes.c_uint32, FIRST_AUDIO), (ctypes.POINTER(ctypes.c_void_p), ctypes.byref(actual)))
        sr_out = ctypes.c_uint32()
        ch_out = ctypes.c_uint32()
        vcall(actual, 7, ctypes.c_long, (ctypes.POINTER(_GUID), ctypes.byref(MF_MT_AUDIO_SAMPLES_PER_SECOND)), (ctypes.POINTER(ctypes.c_uint32), ctypes.byref(sr_out)))
        vcall(actual, 7, ctypes.c_long, (ctypes.POINTER(_GUID), ctypes.byref(MF_MT_AUDIO_NUM_CHANNELS)), (ctypes.POINTER(ctypes.c_uint32), ctypes.byref(ch_out)))
        vcall(actual, 2, ctypes.c_ulong)

        chunks: list[np.ndarray] = []
        while True:
            s_idx = ctypes.c_uint32()
            flags = ctypes.c_uint32()
            ts = ctypes.c_int64()
            sample = ctypes.c_void_p()
            hr = vcall(
                reader,
                9,
                ctypes.c_long,
                (ctypes.c_uint32, FIRST_AUDIO),
                (ctypes.c_uint32, 0),
                (ctypes.POINTER(ctypes.c_uint32), ctypes.byref(s_idx)),
                (ctypes.POINTER(ctypes.c_uint32), ctypes.byref(flags)),
                (ctypes.POINTER(ctypes.c_int64), ctypes.byref(ts)),
                (ctypes.POINTER(ctypes.c_void_p), ctypes.byref(sample)),
            )
            if hr != 0:
                raise RuntimeError(f"ReadSample failed: 0x{hr & 0xFFFFFFFF:08x}")
            if flags.value & 2:
                if sample:
                    vcall(sample, 2, ctypes.c_ulong)
                break
            if sample:
                buf = ctypes.c_void_p()
                vcall(sample, 41, ctypes.c_long, (ctypes.POINTER(ctypes.c_void_p), ctypes.byref(buf)))
                p_data = ctypes.c_void_p()
                max_len = ctypes.c_uint32()
                cur_len = ctypes.c_uint32()
                vcall(
                    buf,
                    3,
                    ctypes.c_long,
                    (ctypes.POINTER(ctypes.c_void_p), ctypes.byref(p_data)),
                    (ctypes.POINTER(ctypes.c_uint32), ctypes.byref(max_len)),
                    (ctypes.POINTER(ctypes.c_uint32), ctypes.byref(cur_len)),
                )
                raw = ctypes.string_at(p_data.value, cur_len.value)
                chunks.append(np.frombuffer(raw, dtype=np.float32).copy())
                vcall(buf, 4, ctypes.c_long)
                vcall(buf, 2, ctypes.c_ulong)
                vcall(sample, 2, ctypes.c_ulong)
    finally:
        if reader:
            vcall(reader, 2, ctypes.c_ulong)
        mfplat.MFShutdown()

    if not chunks:
        raise RuntimeError(f"Decoded 0 samples from {mp3_path}")
    pcm = np.concatenate(chunks).astype(np.float64)
    ch = max(1, int(ch_out.value))
    if ch > 1:
        pcm = pcm.reshape(-1, ch).mean(axis=1)
    return pcm, int(sr_out.value)


# ==============================================================================
# VOICE DSP CHAINS: PRC-25 MILITARY VHF RADIO & OPEN-AIR 3D SHOUTED VOICE
# ==============================================================================


def resample_fft(x: np.ndarray, src_sr: int, dst_sr: int) -> np.ndarray:
    """Band-limited FFT sinc resampling between sample rates."""
    if src_sr == dst_sr or len(x) == 0:
        return x.astype(np.float64, copy=True)
    n_src = len(x)
    n_dst = max(1, int(round(n_src * (float(dst_sr) / float(src_sr)))))
    spec = np.fft.rfft(x)
    n_spec_dst = n_dst // 2 + 1
    out_spec = np.zeros(n_spec_dst, dtype=np.complex128)
    k = min(len(spec), n_spec_dst)
    out_spec[:k] = spec[:k]
    y = np.fft.irfft(out_spec, n_dst) * (float(n_dst) / float(n_src))
    return y.astype(np.float64)


def trim_silence(x: np.ndarray, sr: int, thresh: float = 0.012, pad_head_ms: float = 15.0, pad_tail_ms: float = 45.0) -> np.ndarray:
    """Trim leading and trailing TTS silence cleanly while preserving natural consonant tails."""
    abs_x = np.abs(x)
    idx = np.nonzero(abs_x > thresh)[0]
    if len(idx) == 0:
        return x
    i0 = max(0, int(idx[0]) - int(sr * pad_head_ms / 1000.0))
    i1 = min(len(x), int(idx[-1]) + int(sr * pad_tail_ms / 1000.0))
    return x[i0:i1]


def compress_voice(x: np.ndarray, sr: int, threshold_db: float = -20.0, ratio: float = 4.2, makeup_db: float = 5.5) -> np.ndarray:
    """Smooth vectorized block-interpolated RMS voice compressor for tactical intelligibility."""
    n = len(x)
    if n < 64:
        return x
    win = max(32, int(sr * 0.014))
    sq = x * x
    kernel = np.ones(win, dtype=np.float64) / float(win)
    rms_sq = np.convolve(sq, kernel, mode="same")
    rms = np.sqrt(np.maximum(rms_sq, 1e-10))
    level_db = 20.0 * np.log10(rms)
    over_db = np.maximum(0.0, level_db - threshold_db)
    gain_reduction_db = -over_db * (1.0 - 1.0 / ratio)
    # Smooth gain curve slightly so there is zero pumping artifact
    sm_win = max(16, int(sr * 0.025))
    gain_db = np.convolve(gain_reduction_db, np.ones(sm_win) / float(sm_win), mode="same") + makeup_db
    gain_lin = np.power(10.0, gain_db / 20.0)
    return x * gain_lin


def apply_prc25_radio_dsp(raw_speech: np.ndarray, src_sr: int, seed: int) -> np.ndarray:
    """Authentic 1977 PRC-25 / P-105 analog VHF military radio transceiver DSP chain.

    Stages:
      1. Trim silence + FFT resample to 22,050 Hz
      2. 4th-order causal bandpass (320 - 2950 Hz) + carbon handset presence peak (+4.5 dB @ 1650 Hz)
      3. Tactical speech compressor (4.2:1) so every Vietnamese word cuts through combat
      4. Warm analog tube/transistor saturation
      5. Faint VHF FM carrier static bed + 120 Hz battery hum + tiny RF crackles
      6. Subtle PTT click + 1150 Hz roger cue at head, classic VHF squelch tail at end
    """
    sr = RADIO_VO_SR
    rng = dsp.make_rng(seed, 0)
    voice = resample_fft(trim_silence(raw_speech, src_sr, 0.012, 12.0, 35.0), src_sr, sr)
    peak = float(np.max(np.abs(voice))) + 1e-9
    voice = voice / peak

    # 4th-order causal Butterworth-like bandpass (320 - 2950 Hz)
    voice = dsp.biquad(voice, "hp", 320.0, 0.707, 0.0, sr, cascade=2)
    voice = dsp.biquad(voice, "lp", 2950.0, 0.707, 0.0, sr, cascade=2)
    voice = dsp.biquad(voice, "peak", 1650.0, 1.35, 4.5, sr)

    # Voice dynamics compression + gentle warm tube/transistor saturation
    voice = compress_voice(voice, sr, threshold_db=-20.0, ratio=4.2, makeup_db=6.0)
    voice = np.tanh(voice * 1.85) / math.tanh(1.85)

    # Assemble framed radio transmission: [head cue 78ms] + [voice] + [squelch tail 115ms]
    head_n = int(sr * 0.078)
    tail_n = int(sr * 0.115)
    total_n = head_n + len(voice) + tail_n
    out = np.zeros(total_n, dtype=np.float64)
    out[head_n : head_n + len(voice)] = voice * 0.92

    t = np.arange(total_n, dtype=np.float64) / float(sr)
    # Faint authentic VHF RF carrier bed & tiny atmospheric crackles
    wn = dsp.white_noise(total_n, rng)
    pn = dsp.pink_noise(total_n, rng, sr)
    rf_bed = dsp.biquad(wn * 0.55 + pn * 0.85, "bp", 1550.0, 0.65, 0.0, sr)
    rf_bed = dsp.biquad(rf_bed, "lp", 2950.0, 0.707, 0.0, sr)
    hum = np.sin(2.0 * math.pi * 120.0 * t) * 0.008
    out += rf_bed * 0.042 + hum

    # Subtle opening PTT switch click + brief 1150 Hz roger cue (t=0.012..0.064s)
    dsp.add_modal_burst(out, 0.004, 0.018, [(1720.0, 0.22, 130.0)], 0.22, 210.0, rng, sr)
    cue_m = (t >= 0.014) & (t <= 0.064)
    cue_u = np.clip((t - 0.014) / 0.050, 0.0, 1.0)
    out[cue_m] += np.sin(2.0 * math.pi * 1150.0 * t[cue_m]) * np.sin(cue_u[cue_m] * math.pi) * 0.18

    # Authentic closing VHF FM discriminator squelch tail ("KSHHT!")
    t_sq = (head_n + len(voice)) / float(sr)
    sq_dt = np.maximum(0.0, t - t_sq)
    sq_m = t >= t_sq
    sq_env = np.minimum(1.0, sq_dt / 0.005) * np.exp(-sq_dt * 26.0) * sq_m
    sq = dsp.biquad(wn * sq_env, "bp", 1850.0, 0.70, 0.0, sr) * 0.34
    out += sq

    return dsp.master_polish(out, sr=sr, drive=1.22, target_peak=0.92, fade_edges=True, fade_in_ms=2.0, fade_out_ms=14.0)


def apply_outdoor_shout_dsp(raw_speech: np.ndarray, src_sr: int, seed: int) -> np.ndarray:
    """Open-air 3D shouted squad battle chatter DSP (NO narrow radio bandpass!).

    Stages:
      1. Trim silence + exact FFT resample 24 kHz -> 44,100 Hz
      2. HPF 140 Hz (removes indoor mic proximity boom)
      3. Vocal shout projection peak (+4.2 dB @ 2400 Hz) + open-air shelf (+2.0 dB @ 5500 Hz)
      4. Punchy broadcast compressor + subtle vocal throat grit warmth
      5. Realistic short outdoor jungle ground (14 ms) & treeline (38 ms) reflections
    """
    sr = CHATTER_VO_SR
    voice = resample_fft(trim_silence(raw_speech, src_sr, 0.014, 10.0, 42.0), src_sr, sr)
    peak = float(np.max(np.abs(voice))) + 1e-9
    voice = voice / peak

    # Open-air vocal projection EQ
    voice = dsp.biquad(voice, "hp", 140.0, 0.707, 0.0, sr)
    voice = dsp.biquad(voice, "peak", 2400.0, 1.1, 4.2, sr)
    voice = dsp.biquad(voice, "highshelf", 5500.0, 0.707, 2.0, sr)

    # Energetic shouted dynamics + subtle analog grit
    voice = compress_voice(voice, sr, threshold_db=-18.0, ratio=3.6, makeup_db=5.0)
    voice = np.tanh(voice * 1.48) / math.tanh(1.48)

    # Pad 90 ms tail so outdoor treeline reflections decay cleanly
    padded = np.pad(voice, (0, int(sr * 0.095)))
    wet = dsp.outdoor_slapback(padded, [(14.0, 0.16, 3800.0), (39.0, 0.10, 2100.0), (74.0, 0.05, 1300.0)], sr)
    return dsp.master_polish(wet, sr=sr, drive=1.18, target_peak=0.93, fade_edges=True, fade_in_ms=1.5, fade_out_ms=18.0)


# ==============================================================================
# COLLECT ALL VIETNAMESE DIALOGUE LINES (CHAPTERS + SQUAD + BATTLE CHATTER)
# ==============================================================================


def infer_squad_callsign(category: str, text: str, idx: int) -> str:
    """Assign authentic Tiểu đội 3 speaker callsign for each data/squad.json line."""
    upper = text.upper()
    if "NAM-32" in upper or "RPD" in upper or "TRUNG LIÊN" in upper:
        return "NAM-32"
    if "DUNG-33" in upper or "B41" in upper or "CẦM MÁU" in upper or "BĂNG BÓ" in upper:
        return "DUNG-33"
    if "HUNG-30" in upper:
        return "HUNG-30"
    if category in ("order_suppress", "resupply_ammo"):
        return ["NAM-32", "HUNG-30", "NAM-32", "DUNG-33"][idx % 4]
    if category in ("order_breach", "reviving_player"):
        return ["DUNG-33", "HUNG-30", "DUNG-33", "NAM-32"][idx % 4]
    if category in ("order_advance", "order_hold", "mortar_calling", "tank_support"):
        return ["HUNG-30", "HUNG-30", "NAM-32", "DUNG-33"][idx % 4]
    return ["HUNG-30", "NAM-32", "DUNG-33"][idx % 3]


def collect_radio_vo_jobs() -> list[dict[str, str]]:
    """Read ALL 34 chapter radio lines (ch00..ch05) + ALL 71 squad tactical radio lines."""
    jobs: list[dict[str, str]] = []

    chapter_paths = sorted(glob.glob(str(PROJECT_ROOT / "data" / "chapters" / "ch*.json")))
    for p in chapter_paths:
        with open(p, encoding="utf-8") as fp:
            ch = json.load(fp)
        ch_num = int(ch.get("chapter_number", 0))
        for obj_idx, obj in enumerate(ch.get("objectives", []), start=1):
            obj_id = str(obj.get("id", f"obj_ch{ch_num:02d}_{obj_idx:02d}"))
            for hook_key, short_hook in (("radio_on_start", "start"), ("radio_on_complete", "complete")):
                entry = obj.get(hook_key)
                if not isinstance(entry, dict):
                    continue
                text = str(entry.get("text", "")).strip()
                callsign = str(entry.get("callsign", "HUNG-30")).strip().upper()
                if not text:
                    continue
                rel_path = f"vo/radio/radio_ch{ch_num:02d}_o{obj_idx}_{short_hook}.ogg"
                jobs.append({
                    "id": f"{obj_id}_{short_hook}",
                    "kind": "radio",
                    "callsign": callsign if callsign in CALLSIGN_VOICE_PROFILES else "HUNG-30",
                    "text": text,
                    "rel_path": rel_path,
                })

    squad_path = PROJECT_ROOT / "data" / "squad.json"
    with open(squad_path, encoding="utf-8") as fp:
        sq = json.load(fp)
    for cat, lines in sq.get("radio_lines", {}).items():
        for idx, raw_text in enumerate(lines, start=1):
            text = str(raw_text).strip()
            if not text:
                continue
            callsign = infer_squad_callsign(str(cat), text, idx - 1)
            rel_path = f"vo/radio/radio_squad_{cat}_{idx:02d}.ogg"
            jobs.append({
                "id": f"squad_{cat}_{idx}",
                "kind": "radio",
                "callsign": callsign,
                "text": text,
                "rel_path": rel_path,
            })

    return jobs


def collect_chatter_vo_jobs() -> list[dict[str, str]]:
    """Build 36 short punchy 3D shouted squad battle chatter jobs (12 categories x 3 takes)."""
    jobs: list[dict[str, str]] = []
    for cat, by_cs in BATTLE_CHATTER_LINES.items():
        for cs in ("HUNG-30", "NAM-32", "DUNG-33"):
            slug = CALLSIGN_VOICE_PROFILES[cs]["slug"]
            jobs.append({
                "id": f"chatter_{cat}_{slug}",
                "kind": "chatter",
                "category": cat,
                "callsign": cs,
                "text": by_cs[cs],
                "rel_path": f"vo/chatter/chatter_{cat}_{slug}.ogg",
            })
    return jobs


async def synthesize_all_tts_mp3(jobs: list[dict[str, str]], tmp_dir: Path, concurrency: int = 5) -> None:
    """Synthesize all TTS MP3 files concurrently via IPv4 edge_tts with automatic retries."""
    import aiohttp
    import edge_tts

    tmp_dir.mkdir(parents=True, exist_ok=True)
    sem = asyncio.Semaphore(concurrency)
    connector = aiohttp.TCPConnector(family=socket.AF_INET, limit=concurrency * 2)
    completed = 0
    total = len(jobs)

    async def _one(job: dict[str, str]) -> None:
        nonlocal completed
        prof = CALLSIGN_VOICE_PROFILES[job["callsign"]]
        rate = prof["radio_rate"] if job["kind"] == "radio" else prof["chatter_rate"]
        pitch = prof["pitch"]
        mp3_path = tmp_dir / f"{job['id']}.mp3"

        async with sem:
            last_err: Exception | None = None
            for attempt in range(1, 6):
                try:
                    comm = edge_tts.Communicate(
                        job["text"],
                        TTS_VOICE,
                        rate=rate,
                        pitch=pitch,
                        connector=connector,
                        connect_timeout=20,
                        receive_timeout=60,
                        max_retries=2,
                    )
                    await comm.save(str(mp3_path))
                    if mp3_path.is_file() and mp3_path.stat().st_size > 512:
                        completed += 1
                        if completed % 20 == 0 or completed == total:
                            print(f"  [TTS] Synthesized {completed}/{total} Vietnamese neural voice clips...")
                        return
                except Exception as exc:  # noqa: BLE001
                    last_err = exc
                    await asyncio.sleep(0.8 * attempt)
            raise RuntimeError(f"edge_tts failed for {job['id']} after 5 attempts: {last_err}")

    try:
        await asyncio.gather(*(_one(j) for j in jobs))
    finally:
        await connector.close()


# ==============================================================================
# BUILD ALL HQ 44.1 KHZ SFX, VARIANTS, STEREO LOOPS, VO & MANIFESTS
# ==============================================================================


LOOP_OGG_KEYS = frozenset({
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
})


def generate_hq_sfx_and_loops(pack_dir: Path) -> tuple[int, dict[str, list[str]]]:
    """Generate all 44.1 kHz root WAVs, 45 round-robin variant WAVs, and 10 stereo/mono OGG loops."""
    sr = HQ_SAMPLE_RATE
    total_bytes = 0
    variants_map: dict[str, list[str]] = {}

    # 1. Root 44.1 kHz HQ WAV overrides (91 SFX — loops are written as HQ stereo OGG below)
    base_specs = dsp.build_base_asset_specs(sr)
    stereo_root_overrides: dict[str, tuple[np.ndarray, float, float, float]] = {
        "sfx_tail_rifle_jungle.wav": (dsp.gen_weapon_tail("rifle_jungle", sr, 0, True), 1.18, 0.90, 0.0),
        "sfx_tail_rifle_urban.wav": (dsp.gen_weapon_tail("rifle_urban", sr, 0, True), 1.20, 0.90, 0.0),
        "sfx_tail_heavy_valley.wav": (dsp.gen_weapon_tail("heavy_valley", sr, 0, True), 1.22, 0.91, 0.0),
        "sfx_tail_pistol.wav": (dsp.gen_weapon_tail("pistol", sr, 0, True), 1.15, 0.89, 0.0),
        "sfx_tail_launcher.wav": (dsp.gen_weapon_tail("launcher", sr, 0, True), 1.20, 0.90, 0.0),
        "sfx_thunder_close.wav": (dsp.gen_thunder(True, sr, 0, True), 1.48, 0.94, 0.06),
        "sfx_thunder_distant.wav": (dsp.gen_thunder(False, sr, 0, True), 1.24, 0.90, 0.0),
    }

    wav_count = 0
    for fname, (samples, drive, peak, fade, asym, circular) in base_specs.items():
        stem = os.path.splitext(fname)[0]
        if stem in LOOP_OGG_KEYS:
            continue
        if fname in stereo_root_overrides:
            samples, drive, peak, asym = stereo_root_overrides[fname]
        nbytes = dsp.save_wav(
            fname,
            samples,
            sr=sr,
            drive=drive,
            target_peak=peak,
            fade_edges=fade,
            fade_in_ms=0.25 if "shot" in fname or "crack" in fname or "explosion" in fname else 0.7,
            fade_out_ms=16.0,
            asym_bias=asym,
            circular=circular,
            out_dir=str(pack_dir),
        )
        total_bytes += nbytes
        wav_count += 1
    print(f"[HQ-WAV] Generated {wav_count} root 44.1 kHz studio WAV overrides ({total_bytes / 1048576.0:.2f} MB)")

    # 2. 45 HQ Round-Robin Variants in variants/*.wav
    variants_dir = pack_dir / "variants"
    variants_dir.mkdir(parents=True, exist_ok=True)
    variant_specs: list[tuple[str, str, np.ndarray, float, float, float]] = [
        # Weapons & Mech
        ("sfx_akm_shot", "sfx_akm_shot_v2.wav", dsp.gen_akm_shot(sr, 1), 2.10, 0.945, 0.12),
        ("sfx_akm_shot", "sfx_akm_shot_v3.wav", dsp.gen_akm_shot(sr, 2), 2.12, 0.945, 0.11),
        ("sfx_akm_mech", "sfx_akm_mech_v2.wav", dsp.gen_akm_mech(sr, 1), 1.32, 0.91, 0.0),
        ("sfx_rpd_shot", "sfx_rpd_shot_v2.wav", dsp.gen_rpd_shot(sr, 1), 1.92, 0.945, 0.10),
        ("sfx_k54_shot", "sfx_k54_shot_v2.wav", dsp.gen_k54_shot(sr, 1), 1.75, 0.94, 0.08),
        ("sfx_dshk_shot", "sfx_dshk_shot_v2.wav", dsp.gen_dshk_shot(sr, 1), 1.98, 0.945, 0.12),
        # Stereo Outdoor Echo Tails
        ("sfx_tail_rifle_jungle", "sfx_tail_rifle_jungle_v2.wav", dsp.gen_weapon_tail("rifle_jungle", sr, 1, True), 1.18, 0.90, 0.0),
        ("sfx_tail_rifle_urban", "sfx_tail_rifle_urban_v2.wav", dsp.gen_weapon_tail("rifle_urban", sr, 1, True), 1.20, 0.90, 0.0),
        ("sfx_tail_heavy_valley", "sfx_tail_heavy_valley_v2.wav", dsp.gen_weapon_tail("heavy_valley", sr, 1, True), 1.22, 0.91, 0.0),
        ("sfx_tail_pistol", "sfx_tail_pistol_v2.wav", dsp.gen_weapon_tail("pistol", sr, 1, True), 1.15, 0.89, 0.0),
        ("sfx_tail_launcher", "sfx_tail_launcher_v2.wav", dsp.gen_weapon_tail("launcher", sr, 1, True), 1.20, 0.90, 0.0),
        # Bullet Whiz & Supersonic Crack
        ("sfx_bullet_whiz", "sfx_bullet_whiz_v2.wav", dsp.gen_bullet_whiz(sr, 1), 1.24, 0.92, 0.0),
        ("sfx_bullet_whiz", "sfx_bullet_whiz_v3.wav", dsp.gen_bullet_whiz(sr, 2), 1.24, 0.92, 0.0),
        ("sfx_bullet_whiz_crack", "sfx_bullet_whiz_crack_v2.wav", dsp.gen_bullet_whiz_crack(sr, 1), 1.65, 0.94, 0.08),
        ("sfx_bullet_whiz_crack", "sfx_bullet_whiz_crack_v3.wav", dsp.gen_bullet_whiz_crack(sr, 2), 1.65, 0.94, 0.08),
        # All 9 Material Surface Impacts
        ("sfx_impact_dirt", "sfx_impact_dirt_v2.wav", dsp.gen_impact_dirt(sr, 1), 1.32, 0.92, 0.0),
        ("sfx_impact_wood", "sfx_impact_wood_v2.wav", dsp.gen_impact_wood(sr, 1), 1.34, 0.92, 0.0),
        ("sfx_impact_brick", "sfx_impact_brick_v2.wav", dsp.gen_impact_brick(sr, 1), 1.36, 0.92, 0.0),
        ("sfx_impact_sandbag", "sfx_impact_sandbag_v2.wav", dsp.gen_impact_sandbag(sr, 1), 1.30, 0.91, 0.0),
        ("sfx_impact_metal", "sfx_impact_metal_v2.wav", dsp.gen_impact_metal(sr, 1), 1.28, 0.92, 0.0),
        ("sfx_impact_flesh", "sfx_impact_flesh_v2.wav", dsp.gen_impact_flesh(sr, 1), 1.35, 0.91, 0.0),
        ("sfx_impact_water", "sfx_impact_water_v2.wav", dsp.gen_impact_water(sr, 1), 1.18, 0.90, 0.0),
        ("sfx_impact_rock", "sfx_impact_rock_v2.wav", dsp.gen_impact_rock(sr, 1), 1.32, 0.92, 0.0),
        ("sfx_impact_foliage", "sfx_impact_foliage_v2.wav", dsp.gen_impact_foliage(sr, 1), 1.22, 0.90, 0.0),
        # Shell Casings
        ("sfx_shell_casing", "sfx_shell_casing_v2.wav", dsp.gen_shell_casing(sr, 1), 1.08, 0.88, 0.0),
        ("sfx_shell_casing_dirt", "sfx_shell_casing_dirt_v2.wav", dsp.gen_shell_casing_dirt(sr, 1), 1.12, 0.86, 0.0),
        ("sfx_shell_casing_water", "sfx_shell_casing_water_v2.wav", dsp.gen_shell_casing_water(sr, 1), 1.08, 0.86, 0.0),
        # Explosions, Mortar & Debris
        ("sfx_explosion_frag", "sfx_explosion_frag_v2.wav", dsp.gen_explosion("frag", sr, 1), 1.65, 0.945, 0.10),
        ("sfx_explosion_heavy", "sfx_explosion_heavy_v2.wav", dsp.gen_explosion("heavy", sr, 1), 1.72, 0.945, 0.10),
        ("sfx_mortar_whistle", "sfx_mortar_whistle_v2.wav", dsp.gen_mortar_whistle(sr, 1), 1.15, 0.91, 0.0),
        ("sfx_debris_fall_dirt", "sfx_debris_fall_dirt_v2.wav", dsp.gen_debris_fall_dirt(sr, 1), 1.20, 0.89, 0.0),
        # Footsteps
        ("sfx_footstep", "sfx_footstep_v2.wav", dsp.gen_footstep_surface("dirt", sr, 1), 1.20, 0.88, 0.0),
        ("sfx_footstep", "sfx_footstep_v3.wav", dsp.gen_footstep_surface("dirt", sr, 2), 1.20, 0.88, 0.0),
        ("sfx_footstep_wood", "sfx_footstep_wood_v2.wav", dsp.gen_footstep_surface("wood", sr, 1), 1.20, 0.88, 0.0),
        ("sfx_footstep_stone", "sfx_footstep_stone_v2.wav", dsp.gen_footstep_surface("stone", sr, 1), 1.22, 0.89, 0.0),
        ("sfx_footstep_water", "sfx_footstep_water_v2.wav", dsp.gen_footstep_surface("water", sr, 1), 1.16, 0.89, 0.0),
        ("sfx_footstep_foliage", "sfx_footstep_foliage_v2.wav", dsp.gen_footstep_surface("foliage", sr, 1), 1.16, 0.88, 0.0),
        # Gear & Hurt
        ("sfx_gear_rattle_step", "sfx_gear_rattle_step_v2.wav", dsp.gen_gear_rattle("step", sr, 1), 1.12, 0.85, 0.0),
        ("sfx_gear_rattle_sprint", "sfx_gear_rattle_sprint_v2.wav", dsp.gen_gear_rattle("sprint", sr, 1), 1.18, 0.88, 0.0),
        ("sfx_player_hurt_light", "sfx_player_hurt_light_v2.wav", dsp.gen_player_hurt(False, sr, 1), 1.28, 0.91, 0.0),
        ("sfx_player_hurt_heavy", "sfx_player_hurt_heavy_v2.wav", dsp.gen_player_hurt(True, sr, 1), 1.38, 0.93, 0.05),
        # Jungle Bird 03 + Stereo Thunder + Distant War
        ("sfx_bird_call_01", "sfx_bird_call_03.wav", dsp.gen_bird_call(3, sr), 1.06, 0.86, 0.0),
        ("sfx_thunder_close", "sfx_thunder_close_v2.wav", dsp.gen_thunder(True, sr, 1, True), 1.48, 0.94, 0.06),
        ("sfx_thunder_distant", "sfx_thunder_distant_v2.wav", dsp.gen_thunder(False, sr, 1, True), 1.24, 0.90, 0.0),
        ("sfx_distant_artillery", "sfx_distant_artillery_v2.wav", dsp.gen_distant_artillery(sr, 1), 1.28, 0.91, 0.0),
        ("sfx_distant_mg_burst", "sfx_distant_mg_burst_v2.wav", dsp.gen_distant_mg_burst(sr, 1), 1.26, 0.90, 0.0),
    ]

    var_bytes = 0
    for base_key, fname, samples, drive, peak, asym in variant_specs:
        nbytes = dsp.save_wav(
            fname,
            samples,
            sr=sr,
            drive=drive,
            target_peak=peak,
            fade_edges=True,
            fade_in_ms=0.25 if "shot" in fname or "crack" in fname or "explosion" in fname else 0.7,
            fade_out_ms=16.0,
            asym_bias=asym,
            circular=False,
            out_dir=str(variants_dir),
        )
        var_bytes += nbytes
        total_bytes += nbytes
        variants_map.setdefault(base_key, []).append(f"variants/{fname}")
    # Also register bird_call_03 as variant for bird_call_02
    variants_map.setdefault("sfx_bird_call_02", []).append("variants/sfx_bird_call_03.wav")
    print(f"[HQ-VAR] Generated {len(variant_specs)} round-robin 44.1 kHz variant WAVs ({var_bytes / 1048576.0:.2f} MB)")

    # 3. 10 Seamless 44.1 kHz Ogg Vorbis Ambience / Weather / War / Heartbeat / Tinnitus / Music Loops
    loop_specs: list[tuple[str, np.ndarray, float, float, float]] = [
        ("amb_jungle_border.ogg", dsp.gen_amb_jungle_border(sr, stereo=True), 1.06, 0.84, 0.78),
        ("amb_jungle_insects.ogg", dsp.gen_amb_jungle_insects(sr, stereo=True), 1.05, 0.80, 0.78),
        ("amb_weather_rain_heavy.ogg", dsp.gen_amb_weather_rain(True, sr, stereo=True), 1.08, 0.64, 0.82),
        ("amb_weather_rain_light.ogg", dsp.gen_amb_weather_rain(False, sr, stereo=True), 1.05, 0.82, 0.76),
        ("amb_distant_war.ogg", dsp.gen_amb_distant_war(sr, stereo=True), 1.10, 0.85, 0.76),
        ("sfx_radio_static.ogg", dsp.gen_radio_static(sr), 1.08, 0.78, 0.70),
        ("amb_heartbeat_loop.ogg", dsp.gen_amb_heartbeat_loop(sr, stereo=True), 1.18, 0.88, 0.76),
        ("amb_tinnitus_loop.ogg", dsp.gen_amb_tinnitus_loop(sr, stereo=True), 1.02, 0.72, 0.74),
        ("mus_stealth_loop.ogg", dsp.gen_music_stem(False, sr, stereo=True), 1.08, 0.85, 0.82),
        ("mus_combat_loop.ogg", dsp.gen_music_stem(True, sr, stereo=True), 1.18, 0.90, 0.82),
    ]

    loop_bytes = 0
    for fname, raw_samples, drive, peak, q in loop_specs:
        polished = dsp.master_polish(raw_samples, sr=sr, drive=drive, target_peak=peak, fade_edges=False, circular=True)
        nbytes = write_ogg_vorbis(pack_dir / fname, polished, sr, quality=q)
        loop_bytes += nbytes
        total_bytes += nbytes
    print(f"[HQ-OGG] Generated {len(loop_specs)} seamless 44.1 kHz Ogg Vorbis loops ({loop_bytes / 1048576.0:.2f} MB)")

    return total_bytes, variants_map


def process_and_encode_vo(
    radio_jobs: list[dict[str, str]],
    chatter_jobs: list[dict[str, str]],
    tmp_dir: Path,
    pack_dir: Path,
) -> tuple[int, dict[str, Any]]:
    """Decode temp MP3s, apply PRC-25 Radio / Outdoor Shout DSP, encode .ogg, build VO manifest."""
    all_jobs = radio_jobs + chatter_jobs
    vo_bytes = 0

    radio_vo_prefix: dict[str, str] = {}
    radio_vo_exact: dict[str, str] = {}
    radio_vo_by_id: dict[str, str] = {}
    radio_vo_by_callsign: dict[str, list[str]] = {"HUNG-30": [], "NAM-32": [], "DUNG-33": []}
    battle_chatter_map: dict[str, dict[str, list[str]]] = {}

    for idx, job in enumerate(all_jobs):
        mp3_path = tmp_dir / f"{job['id']}.mp3"
        out_path = pack_dir / job["rel_path"]
        raw_pcm, src_sr = decode_mp3_windows_mf(mp3_path)

        if job["kind"] == "radio":
            processed = apply_prc25_radio_dsp(raw_pcm, src_sr, seed=81000 + idx)
            nbytes = write_ogg_vorbis(out_path, processed, RADIO_VO_SR, quality=0.65)
            text = job["text"]
            norm = text.strip().lower()
            radio_vo_prefix[norm[:32]] = job["rel_path"]
            if len(norm) > 32:
                radio_vo_prefix[norm[:48]] = job["rel_path"]
            radio_vo_exact[text] = job["rel_path"]
            radio_vo_by_id[job["id"]] = job["rel_path"]
            radio_vo_by_callsign.setdefault(job["callsign"], []).append(job["rel_path"])
        else:
            processed = apply_outdoor_shout_dsp(raw_pcm, src_sr, seed=82000 + idx)
            nbytes = write_ogg_vorbis(out_path, processed, CHATTER_VO_SR, quality=0.68)
            cat = job["category"]
            cs = job["callsign"]
            cat_bucket = battle_chatter_map.setdefault(cat, {"HUNG-30": [], "NAM-32": [], "DUNG-33": [], "any": []})
            cat_bucket[cs].append(job["rel_path"])
            cat_bucket["any"].append(job["rel_path"])
            radio_vo_by_callsign.setdefault(cs, []).append(job["rel_path"])

        vo_bytes += nbytes

    print(
        f"[HQ-VO] Encoded {len(radio_jobs)} PRC-25 Radio VO + {len(chatter_jobs)} 3D Chatter VO OGGs "
        f"({vo_bytes / 1048576.0:.2f} MB)"
    )
    return vo_bytes, {
        "radio_vo": radio_vo_prefix,
        "radio_vo_exact": radio_vo_exact,
        "radio_vo_by_id": radio_vo_by_id,
        "radio_vo_by_callsign": radio_vo_by_callsign,
        "battle_chatter": battle_chatter_map,
    }


def write_pack_metadata(pack_dir: Path, variants_map: dict[str, list[str]], vo_manifest: dict[str, Any]) -> None:
    """Write strict 0-Emoji pack_meta.json and audio_hq_manifest.json."""
    pack_meta = {
        "id": "pack_audio_hq",
        "title_vi": "Gói Âm Thanh Chiến Trường HQ & Lồng Tiếng Bộ Đàm Việt",
        "description_vi": (
            "Nâng cấp toàn bộ 16 nhóm âm thanh chiến trường lên chuẩn 44.1 kHz stereo, "
            "biến thể súng đạn chống lặp, môi trường rừng mưa đa lớp và lồng tiếng bộ đàm PRC-25 "
            "cùng tiếng hô tác chiến 3D của Tiểu đội 3."
        ),
        "category": "audio",
        "version": "1.0.0",
        "replace_files": True,
        "required_for_chapters": [],
    }
    (pack_dir / "pack_meta.json").write_text(
        json.dumps(pack_meta, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )

    audio_manifest = {
        "pack_id": "pack_audio_hq",
        "version": "1.0.0",
        "sample_rate_hz": HQ_SAMPLE_RATE,
        "variants": variants_map,
        "radio_vo": vo_manifest["radio_vo"],
        "radio_vo_exact": vo_manifest["radio_vo_exact"],
        "radio_vo_by_id": vo_manifest["radio_vo_by_id"],
        "radio_vo_by_callsign": vo_manifest["radio_vo_by_callsign"],
        "battle_chatter": vo_manifest["battle_chatter"],
    }
    (pack_dir / "audio_hq_manifest.json").write_text(
        json.dumps(audio_manifest, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )


def verify_pack_integrity(pack_dir: Path) -> tuple[int, int, int]:
    """Audit every .wav, .ogg, and .json inside pack_audio_hq (magic headers, non-silent RMS, asset-only)."""
    allowed_exts = {".wav", ".ogg", ".json"}
    wav_cnt = 0
    ogg_cnt = 0
    total_bytes = 0
    failures: list[str] = []

    for root, _, files in os.walk(pack_dir):
        for fname in sorted(files):
            fpath = Path(root) / fname
            rel = fpath.relative_to(pack_dir).as_posix()
            ext = fpath.suffix.lower()
            if ext not in allowed_exts:
                failures.append(f"Forbidden extension in pack: {rel}")
                continue
            sz = fpath.stat().st_size
            total_bytes += sz
            if sz <= 0:
                failures.append(f"Zero-byte file: {rel}")
                continue
            with open(fpath, "rb") as fp:
                magic = fp.read(4)
            if ext == ".wav":
                wav_cnt += 1
                if magic != b"RIFF":
                    failures.append(f"Invalid WAV magic in {rel}: {magic!r}")
                    continue
                with wave.open(str(fpath), "rb") as wf:
                    n_frames = wf.getnframes()
                    data = np.frombuffer(wf.readframes(n_frames), dtype="<i2").astype(np.float64) / 32768.0
                if data.size == 0 or not np.all(np.isfinite(data)):
                    failures.append(f"Non-finite or empty WAV: {rel}")
                    continue
                rms_db = 20.0 * math.log10(max(1e-9, float(np.sqrt(np.mean(data * data)))))
                if rms_db < -45.0:
                    failures.append(f"Silent/too-quiet WAV ({rms_db:.1f} dBFS): {rel}")
            elif ext == ".ogg":
                ogg_cnt += 1
                if magic != b"OggS":
                    failures.append(f"Invalid OGG magic in {rel}: {magic!r}")
            elif ext == ".json":
                json.loads(fpath.read_text(encoding="utf-8"))

    if failures:
        raise RuntimeError("Pack audit failed:\n  - " + "\n  - ".join(failures[:20]))
    return wav_cnt, ogg_cnt, total_bytes


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Build pack_audio_hq 44.1 kHz Combat Audio & Vietnamese VO DLC.")
    parser.add_argument("--pack-dir", default=str(PACK_DIR), help="Target pack directory.")
    parser.add_argument("--tmp-dir", default=str(DEFAULT_SCRATCH_TMP), help="Temporary TTS MP3 scratch directory.")
    parser.add_argument("--concurrency", type=int, default=5, help="Concurrent edge_tts synthesis workers.")
    args = parser.parse_args(argv)

    pack_dir = Path(args.pack_dir).resolve()
    tmp_dir = Path(args.tmp_dir).resolve()
    pack_dir.mkdir(parents=True, exist_ok=True)

    print(f"[BUILD] Generating pack_audio_hq into {pack_dir} ...")
    _, variants_map = generate_hq_sfx_and_loops(pack_dir)

    radio_jobs = collect_radio_vo_jobs()
    chatter_jobs = collect_chatter_vo_jobs()
    print(f"[TTS] Preparing {len(radio_jobs)} Radio VO + {len(chatter_jobs)} 3D Chatter VO lines ({len(radio_jobs) + len(chatter_jobs)} total)...")

    try:
        asyncio.run(synthesize_all_tts_mp3(radio_jobs + chatter_jobs, tmp_dir, concurrency=max(1, args.concurrency)))
        _, vo_manifest = process_and_encode_vo(radio_jobs, chatter_jobs, tmp_dir, pack_dir)
    finally:
        if tmp_dir.exists():
            shutil.rmtree(tmp_dir, ignore_errors=True)
            print(f"[CLEANUP] Removed temporary TTS folder {tmp_dir}")

    write_pack_metadata(pack_dir, variants_map, vo_manifest)
    wav_cnt, ogg_cnt, total_bytes = verify_pack_integrity(pack_dir)
    mb = total_bytes / 1048576.0
    print(f"[PASS] pack_audio_hq verified: {wav_cnt} WAVs, {ogg_cnt} OGGs, 2 JSONs ({mb:.2f} MB total)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
