#!/usr/bin/env python3
"""Studio Vectorized NumPy DSP Military Audio Synthesizer for Chien Truong Tay Nam 77-79.

Covers all 16 tactical combat audio domains with physically motivated acoustic synthesis:
  1. Multi-layer weapons (AKM 7.62x39 hero showcase, RPD, K54, M79, B41, DShK 12.7mm, T-54 100mm)
     + dedicated mechanical bolt/piston layers + diffuse outdoor echo tails
  2. Supersonic N-wave ballistic cracks & Doppler bullet whiz
  3. All 9 distinct surface material impacts (dirt, wood, brick, sandbag, metal, flesh, water, rock, foliage)
  4. Surface-specific shell casings (hard, dirt, water)
  5. Frag/heavy/artillery explosions, Doppler incoming mortar whistle, falling debris & shrapnel
  6. Multi-surface footsteps, landing impact & prone crawl
  7. Authentic 1977 canvas/webbing gear rattle foley
  8. Weapon equip, ADS, dry-fire, selector, bipod, grenade & per-weapon multi-stage reloads
  9. Formant-shaped human breathing, hurt impacts, downed gasp & field dressing bandage
 10. Layered Southeast Asian tropical jungle ambience, insects, bird calls, bamboo creak & rustle
 11. Tropical monsoon heavy/light rain & close/distant rolling thunder
 12. Distant war soundscape, horizon artillery, distant MG bursts & rifle skirmishes
 13. PRC-25/P-105 military radio tones, PTT open/close squelch & VHF carrier static
 14. 4-tier combat hitmarkers (standard, armor, kill, headshot) & tactical UI cues
 15. Low-health cardiac heartbeat & post-blast inner-ear tinnitus beds
 16. Synchronized D-minor adaptive stealth & combat music stems

Base build outputs compact 22,050 Hz 16-bit mono PCM WAVs into assets/audio/ (<= 4.5 MB total).
All generator functions accept (sr, variant, stereo) so tools/audio/generate_hq_audio_dlc.py
reuses the exact acoustic engine at 44,100 Hz with extended tails, round-robin variants,
and lush stereo ambience loops.
"""

from __future__ import annotations

import math
import os
import wave
from typing import Iterable

import numpy as np

BASE_SAMPLE_RATE = 22050
OUT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "assets", "audio"))


# ==============================================================================
# CORE VECTORIZED NUMPY DSP ENGINE (CAUSAL ZERO-PRERINGING BIQUADS & MASTERING)
# ==============================================================================


def _next_pow2(n: int) -> int:
    return 1 << max(1, (n - 1).bit_length())


def make_rng(seed: int, variant: int = 0) -> np.random.Generator:
    return np.random.default_rng(int(seed) + int(variant) * 9973)


def white_noise(n: int, rng: np.random.Generator) -> np.ndarray:
    return rng.standard_normal(n).astype(np.float64)


def pink_noise(n: int, rng: np.random.Generator, sr: int = BASE_SAMPLE_RATE) -> np.ndarray:
    """Spectral 1/sqrt(f) pink noise with smooth low-frequency floor."""
    if n <= 0:
        return np.zeros(0, dtype=np.float64)
    w = rng.standard_normal(n)
    spec = np.fft.rfft(w)
    freqs = np.fft.rfftfreq(n, 1.0 / sr)
    scale = 1.0 / np.sqrt(np.maximum(freqs, 22.0))
    scale[0] = 0.0
    out = np.fft.irfft(spec * scale, n)
    rms = float(np.sqrt(np.mean(out * out))) + 1e-12
    return (out / (rms * 3.2)).astype(np.float64)


def brown_noise(n: int, rng: np.random.Generator, sr: int = BASE_SAMPLE_RATE) -> np.ndarray:
    """Spectral 1/f brownian noise for sub-bass concussion, rumble, and distant war."""
    if n <= 0:
        return np.zeros(0, dtype=np.float64)
    w = rng.standard_normal(n)
    spec = np.fft.rfft(w)
    freqs = np.fft.rfftfreq(n, 1.0 / sr)
    scale = 1.0 / np.maximum(freqs, 18.0)
    scale[0] = 0.0
    out = np.fft.irfft(spec * scale, n)
    rms = float(np.sqrt(np.mean(out * out))) + 1e-12
    return (out / (rms * 3.4)).astype(np.float64)


def _rbj_coeffs(
    mode: str,
    freq_hz: float,
    q: float = 0.707,
    gain_db: float = 0.0,
    sr: int = BASE_SAMPLE_RATE,
) -> tuple[float, float, float, float, float]:
    """Compute normalized RBJ 2nd-order biquad coefficients (b0, b1, b2, a1, a2)."""
    f = min(max(float(freq_hz), 18.0), sr * 0.46)
    qv = max(float(q), 0.2)
    w0 = 2.0 * math.pi * f / sr
    cos_w0 = math.cos(w0)
    sin_w0 = math.sin(w0)
    alpha = sin_w0 / (2.0 * qv)
    a_amp = 10.0 ** (float(gain_db) / 40.0)

    if mode == "lp":
        b0 = (1.0 - cos_w0) * 0.5
        b1 = 1.0 - cos_w0
        b2 = (1.0 - cos_w0) * 0.5
        a0 = 1.0 + alpha
        a1 = -2.0 * cos_w0
        a2 = 1.0 - alpha
    elif mode == "hp":
        b0 = (1.0 + cos_w0) * 0.5
        b1 = -(1.0 + cos_w0)
        b2 = (1.0 + cos_w0) * 0.5
        a0 = 1.0 + alpha
        a1 = -2.0 * cos_w0
        a2 = 1.0 - alpha
    elif mode == "bp":
        b0 = alpha
        b1 = 0.0
        b2 = -alpha
        a0 = 1.0 + alpha
        a1 = -2.0 * cos_w0
        a2 = 1.0 - alpha
    elif mode == "peak":
        b0 = 1.0 + alpha * a_amp
        b1 = -2.0 * cos_w0
        b2 = 1.0 - alpha * a_amp
        a0 = 1.0 + alpha / a_amp
        a1 = -2.0 * cos_w0
        a2 = 1.0 - alpha / a_amp
    elif mode == "lowshelf":
        sq = 2.0 * math.sqrt(a_amp) * alpha
        b0 = a_amp * ((a_amp + 1.0) - (a_amp - 1.0) * cos_w0 + sq)
        b1 = 2.0 * a_amp * ((a_amp - 1.0) - (a_amp + 1.0) * cos_w0)
        b2 = a_amp * ((a_amp + 1.0) - (a_amp - 1.0) * cos_w0 - sq)
        a0 = (a_amp + 1.0) + (a_amp - 1.0) * cos_w0 + sq
        a1 = -2.0 * ((a_amp - 1.0) + (a_amp + 1.0) * cos_w0)
        a2 = (a_amp + 1.0) + (a_amp - 1.0) * cos_w0 - sq
    elif mode == "highshelf":
        sq = 2.0 * math.sqrt(a_amp) * alpha
        b0 = a_amp * ((a_amp + 1.0) + (a_amp - 1.0) * cos_w0 + sq)
        b1 = -2.0 * a_amp * ((a_amp - 1.0) + (a_amp + 1.0) * cos_w0)
        b2 = a_amp * ((a_amp + 1.0) + (a_amp - 1.0) * cos_w0 - sq)
        a0 = (a_amp + 1.0) - (a_amp - 1.0) * cos_w0 + sq
        a1 = 2.0 * ((a_amp - 1.0) - (a_amp + 1.0) * cos_w0)
        a2 = (a_amp + 1.0) - (a_amp - 1.0) * cos_w0 - sq
    elif mode == "notch":
        b0 = 1.0
        b1 = -2.0 * cos_w0
        b2 = 1.0
        a0 = 1.0 + alpha
        a1 = -2.0 * cos_w0
        a2 = 1.0 - alpha
    else:
        return (1.0, 0.0, 0.0, 0.0, 0.0)

    inv_a0 = 1.0 / a0
    return (b0 * inv_a0, b1 * inv_a0, b2 * inv_a0, a1 * inv_a0, a2 * inv_a0)


def biquad(
    x: np.ndarray,
    mode: str,
    freq_hz: float,
    q: float = 0.707,
    gain_db: float = 0.0,
    sr: int = BASE_SAMPLE_RATE,
    cascade: int = 1,
    circular: bool = False,
) -> np.ndarray:
    """Exact causal RBJ biquad evaluated via complex H(e^jw) with dynamic decay padding.

    Zero pre-ringing (strictly causal phase response), unconditionally stable, and
    orders of magnitude faster than scalar Python loops. Handles 1D (mono) and 2D (N, 2) stereo.
    Set circular=True for mathematically seamless loop filtering.
    """
    arr = np.asarray(x, dtype=np.float64)
    n = arr.shape[0]
    if n == 0:
        return arr.copy()

    b0, b1, b2, a1, a2 = _rbj_coeffs(mode, freq_hz, q, gain_db, sr)

    if circular:
        nfft = n
    else:
        disc = a1 * a1 - 4.0 * a2
        if disc < 0.0:
            pole_r = math.sqrt(max(0.0, a2))
        else:
            sq = math.sqrt(disc)
            pole_r = max(abs((-a1 + sq) * 0.5), abs((-a1 - sq) * 0.5))
        pole_r = min(pole_r, 0.9994)
        decay_pad = int(14.5 * max(1, cascade) / max(1e-4, 1.0 - pole_r))
        pad = min(65536, max(2048, decay_pad))
        nfft = _next_pow2(n + pad)

    freqs = np.fft.rfftfreq(nfft, 1.0 / sr)
    z1 = np.exp(-1j * (2.0 * math.pi / sr) * freqs)
    z2 = z1 * z1
    H = (b0 + b1 * z1 + b2 * z2) / (1.0 + a1 * z1 + a2 * z2)
    if cascade > 1:
        H = H ** cascade

    if arr.ndim == 1:
        y = np.fft.irfft(np.fft.rfft(arr, nfft) * H, nfft)[:n]
        return y.astype(np.float64)

    out = np.empty_like(arr)
    for ch in range(arr.shape[1]):
        out[:, ch] = np.fft.irfft(np.fft.rfft(arr[:, ch], nfft) * H, nfft)[:n]
    return out


def dc_block(x: np.ndarray, sr: int = BASE_SAMPLE_RATE, circular: bool = False) -> np.ndarray:
    return biquad(x, "hp", 24.0, 0.707, 0.0, sr, circular=circular)


def apply_fade(
    x: np.ndarray,
    fade_in_ms: float = 0.8,
    fade_out_ms: float = 12.0,
    sr: int = BASE_SAMPLE_RATE,
) -> np.ndarray:
    out = np.array(x, dtype=np.float64, copy=True)
    n = out.shape[0]
    if n == 0:
        return out
    fi = min(n, max(1, int(sr * fade_in_ms / 1000.0)))
    fo = min(n, max(1, int(sr * fade_out_ms / 1000.0)))
    if fade_in_ms > 0.0 and fi > 1:
        ramp_in = 0.5 - 0.5 * np.cos(np.linspace(0.0, math.pi, fi, endpoint=False))
        if out.ndim == 2:
            out[:fi] *= ramp_in[:, None]
        else:
            out[:fi] *= ramp_in
    if fade_out_ms > 0.0 and fo > 1:
        ramp_out = 0.5 + 0.5 * np.cos(np.linspace(0.0, math.pi, fo, endpoint=True))
        if out.ndim == 2:
            out[n - fo :] *= ramp_out[:, None]
        else:
            out[n - fo :] *= ramp_out
    return out


def make_seamless_loop(x: np.ndarray, xfade_s: float = 0.75, sr: int = BASE_SAMPLE_RATE) -> np.ndarray:
    """Equal-power wrap-around crossfade turning a raw track of length N+xfade into exact length N."""
    arr = np.asarray(x, dtype=np.float64)
    xf = min(arr.shape[0] // 3, max(128, int(xfade_s * sr)))
    n_out = arr.shape[0] - xf
    if n_out <= xf:
        return arr.copy()
    body = arr[:n_out].copy()
    tail = arr[n_out:]
    u = np.linspace(0.0, 1.0, xf, endpoint=False)
    w_in = np.sin(u * math.pi * 0.5)
    w_out = np.cos(u * math.pi * 0.5)
    if arr.ndim == 2:
        body[:xf] = body[:xf] * w_in[:, None] + tail * w_out[:, None]
    else:
        body[:xf] = body[:xf] * w_in + tail * w_out
    return body


def add_modal_burst(
    buf: np.ndarray,
    start_s: float,
    dur_s: float,
    modes: Iterable[tuple[float, float, float]],
    noise_amp: float,
    noise_decay: float,
    rng: np.random.Generator,
    sr: int = BASE_SAMPLE_RATE,
    attack_ms: float = 1.0,
    pitch_drop: float = 0.0,
) -> None:
    """Vectorized injection of damped inharmonic modal partials + impact noise burst."""
    n = buf.shape[0]
    i0 = int(start_s * sr)
    count = int(dur_s * sr)
    if count <= 0 or i0 >= n:
        return
    i1 = min(n, i0 + count)
    if i1 <= 0:
        return
    k0 = max(0, -i0)
    dest0 = max(0, i0)
    span = i1 - dest0
    dt = (np.arange(k0, k0 + span, dtype=np.float64)) / float(sr)
    atk = np.minimum(1.0, dt / max(1e-5, attack_ms * 0.001))
    sig = np.zeros(span, dtype=np.float64)
    for freq, amp, decay in modes:
        if freq >= sr * 0.47:
            continue
        if pitch_drop > 0.0:
            # Exponential downward frequency slide on energetic impact
            inst_phase = 2.0 * math.pi * freq * (dt + pitch_drop * (1.0 - np.exp(-dt * 120.0)) / 120.0)
        else:
            inst_phase = 2.0 * math.pi * freq * dt
        sig += np.sin(inst_phase) * np.exp(-dt * decay) * amp
    if noise_amp > 0.0:
        sig += rng.standard_normal(span) * np.exp(-dt * noise_decay) * (noise_amp * 0.52)
    buf[dest0:i1] += sig * atk


def outdoor_slapback(
    dry: np.ndarray,
    taps: list[tuple[float, float, float]],
    sr: int = BASE_SAMPLE_RATE,
    wet_only: bool = False,
) -> np.ndarray:
    """Multi-tap outdoor reflections with progressive air-absorption LPF."""
    n = dry.shape[0]
    out = np.zeros_like(dry) if wet_only else dry.copy()
    cache_lp: dict[int, np.ndarray] = {}
    for delay_ms, gain, lp_hz in taps:
        d = int(sr * delay_ms / 1000.0)
        if d <= 0 or d >= n:
            continue
        lp_key = int(round(lp_hz / 50.0) * 50)
        if lp_key not in cache_lp:
            cache_lp[lp_key] = biquad(dry, "lp", float(lp_key), 0.707, 0.0, sr)
        out[d:] += cache_lp[lp_key][: n - d] * gain
    return out


def master_polish(
    samples: np.ndarray,
    sr: int = BASE_SAMPLE_RATE,
    drive: float = 1.25,
    target_peak: float = 0.93,
    fade_edges: bool = True,
    fade_in_ms: float = 0.6,
    fade_out_ms: float = 12.0,
    asym_bias: float = 0.0,
    circular: bool = False,
) -> np.ndarray:
    """Studio mastering stage: DC block, warm asymmetric analog saturation, crisp brickwall ceiling."""
    arr = np.asarray(samples, dtype=np.float64)
    arr = np.nan_to_num(arr, nan=0.0, posinf=0.0, neginf=0.0)
    cleaned = dc_block(arr, sr, circular=circular)
    if fade_edges and not circular:
        cleaned = apply_fade(cleaned, fade_in_ms, fade_out_ms, sr)

    peak = float(np.max(np.abs(cleaned))) if cleaned.size else 1e-6
    pre_scale = 1.0 / max(peak, 1e-6)
    normed = cleaned * pre_scale

    if asym_bias != 0.0:
        shaped = np.tanh((normed + asym_bias) * drive) - math.tanh(asym_bias * drive)
    else:
        shaped = np.tanh(normed * drive)

    shaped_peak = float(np.max(np.abs(shaped))) if shaped.size else 1e-6
    out = shaped * (target_peak / max(shaped_peak, 1e-6))
    return np.clip(out, -0.995, 0.995)


def write_wav_pcm16(path: str, samples: np.ndarray, sr: int = BASE_SAMPLE_RATE) -> int:
    """Write mono (N,) or stereo (N, 2) float64 [-1, 1] array to 16-bit PCM WAV."""
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    arr = np.asarray(samples, dtype=np.float64)
    channels = 1 if arr.ndim == 1 else arr.shape[1]
    pcm = np.clip(np.round(arr * 32767.0), -32768, 32767).astype("<i2")
    with wave.open(path, "wb") as wf:
        wf.setnchannels(channels)
        wf.setsampwidth(2)
        wf.setframerate(int(sr))
        wf.writeframes(pcm.tobytes())
    return os.path.getsize(path)


def save_wav(
    filename: str,
    samples: np.ndarray,
    sr: int = BASE_SAMPLE_RATE,
    drive: float = 1.20,
    target_peak: float = 0.93,
    fade_edges: bool = True,
    fade_in_ms: float = 0.6,
    fade_out_ms: float = 12.0,
    asym_bias: float = 0.0,
    circular: bool = False,
    out_dir: str = OUT_DIR,
) -> int:
    polished = master_polish(
        samples,
        sr=sr,
        drive=drive,
        target_peak=target_peak,
        fade_edges=fade_edges,
        fade_in_ms=fade_in_ms,
        fade_out_ms=fade_out_ms,
        asym_bias=asym_bias,
        circular=circular,
    )
    return write_wav_pcm16(os.path.join(out_dir, filename), polished, sr)


# ==============================================================================
# DOMAIN 1: HERO WEAPONS (SHOTS + MECHANICAL LAYERS + OUTDOOR ECHO TAILS)
# ==============================================================================


def gen_akm_shot(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """AK-47 / AKM 7.62x39mm HERO SHOWCASE SHOT.

    Multi-stage military ballistic synthesis:
      1. Steep asymmetric Friedlander shockwave (< 0.35 ms attack)
      2. Razor-sharp 7.62x39mm supersonic muzzle crack (1.8 - 7.5 kHz) + 5 - 14 kHz tear
      3. Raw guttural Kalashnikov steel-and-wood receiver/barrel bark (320 - 1100 Hz)
      4. Visceral swept chest-thump pressure wave (152 -> 48 Hz) + iPhone speaker 2nd harmonic punch
      5. Multi-stage propellant roar + crisp early ground/treeline reflections
    """
    rng = make_rng(7701, variant)
    dur = 0.56 if sr <= BASE_SAMPLE_RATE else 0.72
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    v_detune = 1.0 + (variant - 1) * 0.032 if variant > 0 else 1.0

    wn = white_noise(n, rng)
    pn = pink_noise(n, rng, sr)
    bn = brown_noise(n, rng, sr)

    # 1. Friedlander asymmetric muzzle blast shockwave (instant rise < 0.3 ms)
    atk_fast = np.minimum(1.0, t / 0.00028)
    t_pos = 0.0023 * v_detune
    friedlander = atk_fast * (1.0 - t / t_pos) * np.exp(-t / 0.0044) * 1.85

    # 2. Visceral chest-thump low-end sweep (154 Hz -> 48 Hz) + 2nd harmonic for small speakers
    f_thump = (106.0 * v_detune) * np.exp(-t * 34.0) + 48.0
    phase_low = 2.0 * math.pi * np.cumsum(f_thump) / float(sr)
    thump_env = np.minimum(1.0, t / 0.0009) * np.exp(-t * 18.5)
    thump = (np.sin(phase_low) * 1.32 + np.sin(phase_low * 2.0) * 0.44) * thump_env

    # 3. Supersonic muzzle crack (1.8 - 7.5 kHz) + high-frequency propellant tear (5 - 14 kHz)
    crack_env = atk_fast * (np.exp(-t * 88.0) * 1.45 + np.exp(-t * 31.0) * 0.75)
    crack_raw = wn * crack_env
    crack_mid = biquad(crack_raw, "bp", 3450.0 * v_detune, 0.85, 0.0, sr)
    crack_air = biquad(wn * atk_fast * np.exp(-t * 62.0), "hp", 5200.0, 0.707, 0.0, sr)

    # 4. Iconic gritty Kalashnikov receiver & 415mm chrome-barrel bark (320 - 1100 Hz)
    bark_env = np.minimum(1.0, t / 0.0011) * (np.exp(-t * 24.0) * 1.15 + np.exp(-t * 11.5) * 0.55)
    # Slight nonlinear grit drive in the midrange produces authentic raw 7.62mm snarl
    bark_src = np.tanh((pn * 2.2 + wn * 0.95) * 1.55) * bark_env
    bark_lo = biquad(bark_src, "bp", 510.0 * v_detune, 1.05, 0.0, sr)
    bark_hi = biquad(bark_src, "bp", 940.0 * v_detune, 1.15, 0.0, sr)

    # 5. Propellant gas expansion roar & pressure tail
    gas_env = np.minimum(1.0, t / 0.0020) * (np.exp(-t * 14.0) * 0.95 + np.exp(-t * 6.2) * 0.42)
    gas = biquad((pn * 1.35 + bn * 0.65) * gas_env, "lp", 2600.0, 0.75, 0.0, sr)

    # Subtle steel-receiver transient bite baked into close shot (main mech sits on mech layer)
    steel_bite = np.zeros(n, dtype=np.float64)
    add_modal_burst(
        steel_bite, 0.002, 0.028,
        [(1620.0 * v_detune, 0.28, 95.0), (2940.0 * v_detune, 0.24, 125.0)],
        0.18, 160.0, rng, sr, attack_ms=0.4,
    )

    dry = (
        friedlander * 0.95
        + thump * 1.18
        + crack_mid * 1.65
        + crack_air * 0.92
        + bark_lo * 1.48
        + bark_hi * 1.25
        + gas * 0.85
        + steel_bite * 0.45
    )

    # Sculpt punchy tactical EQ (works on both iPhone speakers and studio headphones)
    dry = biquad(dry, "hp", 36.0, 0.707, 0.0, sr)
    dry = biquad(dry, "peak", 112.0, 0.95, 3.6, sr)
    dry = biquad(dry, "peak", 680.0 * v_detune, 1.0, 2.8, sr)
    dry = biquad(dry, "peak", 3200.0, 1.0, 3.2, sr)

    j = (variant - 1) * 2.5 if variant > 0 else 0.0
    taps = [
        (13.0 + j, 0.24, 4200.0),
        (29.0 + j, 0.21, 2900.0),
        (56.0 + j * 1.5, 0.16, 1950.0),
        (108.0 + j * 2.0, 0.11, 1300.0),
        (185.0 + j * 2.5, 0.07, 820.0),
        (295.0, 0.04, 520.0),
    ]
    return outdoor_slapback(dry, taps, sr)


def gen_akm_mech(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """AKM Stamped-Steel Long-Stroke Gas Piston & Bolt Carrier Mechanical Layer."""
    rng = make_rng(7719, variant)
    dur = 0.16 if sr <= BASE_SAMPLE_RATE else 0.20
    n = int(sr * dur)
    buf = np.zeros(n, dtype=np.float64)
    p = 1.0 + (variant - 0.5) * 0.05 if variant > 0 else 1.0
    t_rear = 0.034 + (variant * 0.0025 if variant > 0 else 0.0)
    t_fwd = 0.074 + (variant * 0.0030 if variant > 0 else 0.0)

    # 1. Hammer strike & sear snap (0.5 ms)
    add_modal_burst(
        buf, 0.0005, 0.022,
        [(2350.0 * p, 0.34, 150.0), (4850.0 * p, 0.25, 190.0)],
        0.28, 220.0, rng, sr, attack_ms=0.3,
    )
    # 2. Gas piston impulse along stamped steel gas tube (14 ms)
    add_modal_burst(
        buf, 0.014, 0.026,
        [(1420.0 * p, 0.24, 105.0), (3120.0 * p, 0.22, 135.0)],
        0.24, 160.0, rng, sr, attack_ms=0.8,
    )
    # 3. Heavy bolt carrier rearward slam into rear trunnion (~34 ms)
    add_modal_burst(
        buf, t_rear, 0.058,
        [
            (310.0 * p, 0.55, 62.0),
            (1560.0 * p, 0.68, 72.0),
            (2840.0 * p, 0.62, 88.0),
            (4680.0 * p, 0.44, 118.0),
            (6950.0 * p, 0.26, 155.0),
        ],
        0.58, 155.0, rng, sr, attack_ms=0.5, pitch_drop=0.06,
    )
    # 4. Recoil spring subtle coiled-wire shimmer (between rear & forward)
    t = np.arange(n, dtype=np.float64) / float(sr)
    spring_win = np.exp(-((t - (t_rear + 0.020)) / 0.016) ** 2)
    spring = (
        np.sin(2.0 * math.pi * (3280.0 * p) * t) * 0.10
        + np.sin(2.0 * math.pi * (5410.0 * p) * t) * 0.07
        + white_noise(n, rng) * 0.08
    ) * spring_win
    buf += biquad(spring, "bp", 4200.0, 1.4, 0.0, sr)

    # 5. Bolt carrier forward lock & rotating locking-lug clack (~74 ms)
    add_modal_burst(
        buf, t_fwd, 0.060,
        [
            (420.0 * p, 0.42, 74.0),
            (1940.0 * p, 0.62, 78.0),
            (3390.0 * p, 0.58, 96.0),
            (5240.0 * p, 0.38, 128.0),
            (7680.0 * p, 0.22, 165.0),
        ],
        0.48, 175.0, rng, sr, attack_ms=0.4,
    )
    out = biquad(buf, "hp", 260.0, 0.707, 0.0, sr)
    return biquad(out, "peak", 2950.0, 1.1, 3.0, sr)


def gen_rpd_shot(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """RPD 7.62x39mm Belt-Fed LMG: deeper long-barrel bark + heavy punch + belt rattle."""
    rng = make_rng(7702, variant)
    dur = 0.52 if sr <= BASE_SAMPLE_RATE else 0.68
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    v = 1.0 + (variant * 0.035 if variant > 0 else 0.0)

    wn = white_noise(n, rng)
    pn = pink_noise(n, rng, sr)
    atk = np.minimum(1.0, t / 0.00035)

    # Heavy long-barrel Friedlander + deep chest punch (138 -> 38 Hz)
    fried = atk * (1.0 - t / 0.0028) * np.exp(-t / 0.0052) * 1.7
    f_thump = (100.0 * v) * np.exp(-t * 25.0) + 38.0
    ph = 2.0 * math.pi * np.cumsum(f_thump) / float(sr)
    thump = (np.sin(ph) * 1.38 + np.sin(ph * 1.98) * 0.45) * np.minimum(1.0, t / 0.0012) * np.exp(-t * 16.0)

    # Throaty long-barrel LMG bark (340 - 1100 Hz)
    bark_env = np.minimum(1.0, t / 0.0012) * (np.exp(-t * 19.0) * 1.35 + np.exp(-t * 9.5) * 0.55)
    bark_raw = np.tanh((pn * 2.5 + wn * 1.15) * 1.65) * bark_env
    bark = biquad(bark_raw, "bp", 680.0 * v, 0.80, 0.0, sr) * 2.35 + biquad(bark_raw, "lp", 2200.0, 0.75, 0.0, sr) * 0.95

    # Supersonic muzzle crack & air tear
    snap = biquad(wn * atk * (np.exp(-t * 62.0) * 1.35 + np.exp(-t * 28.0) * 0.65), "bp", 3100.0 * v, 0.85, 0.0, sr) * 2.15
    air = biquad(wn * atk * np.exp(-t * 58.0), "hp", 5000.0, 0.707, 0.0, sr) * 0.85

    dry = fried * 0.90 + thump * 1.48 + bark * 0.85 + snap * 0.85 + air * 0.85
    dry = biquad(dry, "peak", 96.0, 0.9, 3.6, sr)
    dry = biquad(dry, "peak", 740.0, 1.0, 2.5, sr)
    dry = biquad(dry, "peak", 2850.0, 1.0, 2.8, sr)
    return outdoor_slapback(
        dry,
        [(16.0, 0.22, 3400.0), (48.0, 0.21, 2000.0), (114.0, 0.14, 1200.0), (208.0, 0.08, 700.0)],
        sr,
    )


def gen_rpd_mech(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """RPD Heavy Open-Bolt Reciprocating Slam & Non-Disintegrating Steel Belt-Link Chatter."""
    rng = make_rng(7722, variant)
    dur = 0.18 if sr <= BASE_SAMPLE_RATE else 0.22
    n = int(sr * dur)
    buf = np.zeros(n, dtype=np.float64)
    p = 1.0 + variant * 0.04

    # Heavy open-bolt slam + 4 staggered steel belt-link feed rattles
    add_modal_burst(
        buf, 0.004, 0.045,
        [(265.0 * p, 0.65, 58.0), (1320.0 * p, 0.58, 72.0), (2640.0 * p, 0.45, 95.0)],
        0.55, 140.0, rng, sr, attack_ms=0.5,
    )
    for tc, amp in ((0.022, 0.42), (0.046, 0.56), (0.072, 0.48), (0.104, 0.34), (0.132, 0.24)):
        add_modal_burst(
            buf, tc, 0.042,
            [(2240.0 * p, amp, 92.0), (3860.0 * p, amp * 0.84, 112.0), (5720.0 * p, amp * 0.55, 145.0)],
            amp * 0.55, 175.0, rng, sr, attack_ms=0.4,
        )
    return biquad(buf, "hp", 220.0, 0.707, 0.0, sr)


def gen_k54_shot(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """K54 (TT-33) 7.62x25mm Tokarev: blistering high-velocity whip-crack + compact steel pop."""
    rng = make_rng(7705, variant)
    dur = 0.40 if sr <= BASE_SAMPLE_RATE else 0.52
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    v = 1.0 + variant * 0.035

    wn = white_noise(n, rng)
    pn = pink_noise(n, rng, sr)
    atk = np.minimum(1.0, t / 0.00022)

    # Razor-sharp 7.62x25mm Tokarev whip crack (faster & brighter than 9mm)
    fried = atk * (1.0 - t / 0.0014) * np.exp(-t / 0.0026) * 1.75
    crack = biquad(wn * atk * np.exp(-t * 68.0), "hp", 1850.0, 0.707, 0.0, sr)
    crack = biquad(crack, "peak", 4200.0 * v, 1.15, 4.8, sr)

    # Tight snappy mid-bass pistol punch (320 -> 92 Hz)
    f_pop = (228.0 * v) * np.exp(-t * 46.0) + 92.0
    ph = 2.0 * math.pi * np.cumsum(f_pop) / float(sr)
    pop = (np.sin(ph) * 1.25 + pn * 0.95) * np.minimum(1.0, t / 0.0008) * np.exp(-t * 29.0)
    bark = biquad(pn * np.exp(-t * 24.0), "bp", 1080.0 * v, 0.85, 0.0, sr) * 1.35

    dry = fried * 0.92 + crack * 1.35 + pop * 1.18 + bark
    return outdoor_slapback(
        dry,
        [(11.0, 0.20, 4400.0), (34.0, 0.21, 2800.0), (84.0, 0.12, 1600.0), (156.0, 0.06, 950.0)],
        sr,
    )


def gen_k54_mech(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """K54/TT-33 Steel Slide Recoil Snap & Forward Battery Clack."""
    rng = make_rng(7725, variant)
    dur = 0.14 if sr <= BASE_SAMPLE_RATE else 0.16
    n = int(sr * dur)
    buf = np.zeros(n, dtype=np.float64)
    p = 1.0 + variant * 0.04
    add_modal_burst(
        buf, 0.002, 0.020,
        [(3600.0 * p, 0.32, 165.0), (6100.0 * p, 0.22, 200.0)],
        0.30, 210.0, rng, sr, attack_ms=0.3,
    )
    add_modal_burst(
        buf, 0.024, 0.036,
        [(2950.0 * p, 0.65, 108.0), (5180.0 * p, 0.48, 138.0), (7450.0 * p, 0.26, 175.0)],
        0.48, 185.0, rng, sr, attack_ms=0.35,
    )
    add_modal_burst(
        buf, 0.056, 0.036,
        [(2520.0 * p, 0.52, 102.0), (4480.0 * p, 0.38, 132.0), (6820.0 * p, 0.20, 168.0)],
        0.34, 175.0, rng, sr, attack_ms=0.35,
    )
    return biquad(buf, "hp", 1100.0, 0.707, 0.0, sr)


def gen_m79_shot(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """M79 40mm Grenade Launcher: iconic deep hollow aluminum cylindrical 'BLOOMP!'."""
    rng = make_rng(7704, variant)
    dur = 0.55 if sr <= BASE_SAMPLE_RATE else 0.72
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    v = 1.0 + variant * 0.03

    pn = pink_noise(n, rng, sr)
    wn = white_noise(n, rng)

    # 1. Iconic hollow 40mm air-column BLOOMP (290 Hz -> 122 Hz)
    f_air = (168.0 * v) * np.exp(-t * 20.5) + 122.0
    ph_air = 2.0 * math.pi * np.cumsum(f_air) / float(sr)
    air_env = np.minimum(1.0, t / 0.0020) * np.exp(-t * 11.4)
    hollow = (
        np.sin(ph_air) * 1.55
        + np.sin(ph_air * 2.03) * 0.42 * np.exp(-t * 18.0)
        + np.sin(ph_air * 3.11) * 0.22 * np.exp(-t * 27.0)
    ) * air_env
    # Thin aluminum barrel wall ping
    alu_ring = (
        np.sin(2.0 * math.pi * 1140.0 * t) * 0.16
        + np.sin(2.0 * math.pi * 1860.0 * t) * 0.09
    ) * np.exp(-t * 38.0)

    # 2. Dense walnut stock shoulder thump (98 -> 50 Hz)
    f_st = 48.0 * np.exp(-t * 24.0) + 50.0
    ph_st = 2.0 * math.pi * np.cumsum(f_st) / float(sr)
    wood = np.sin(ph_st) * np.minimum(1.0, t / 0.003) * np.exp(-t * 16.5) * 0.78

    # 3. High-low chamber propellant pressure puff (warm, NOT sharp rifle crack)
    puff = biquad((pn * 1.45 + wn * 0.30) * np.minimum(1.0, t / 0.0025) * np.exp(-t * 20.0), "bp", 620.0, 0.75, 0.0, sr)

    dry = hollow + alu_ring + wood + puff * 0.85
    dry = biquad(dry, "lp", 2500.0, 0.707, 0.0, sr)
    dry = biquad(dry, "peak", 145.0, 1.1, 3.2, sr)
    return outdoor_slapback(dry, [(42.0, 0.24, 1400.0), (108.0, 0.15, 880.0), (196.0, 0.08, 540.0)], sr)


def gen_m79_mech(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """M79 Break-Action Hinge Vibration & Firing Hammer Thwack."""
    rng = make_rng(7724, variant)
    dur = 0.18 if sr <= BASE_SAMPLE_RATE else 0.22
    n = int(sr * dur)
    buf = np.zeros(n, dtype=np.float64)
    add_modal_burst(
        buf, 0.001, 0.055,
        [(360.0, 0.58, 38.0), (1180.0, 0.48, 54.0), (2420.0, 0.36, 78.0), (4120.0, 0.22, 115.0)],
        0.42, 130.0, rng, sr, attack_ms=0.5,
    )
    add_modal_burst(
        buf, 0.032, 0.095,
        [(215.0, 0.45, 22.0), (690.0, 0.30, 32.0), (1680.0, 0.22, 48.0)],
        0.18, 95.0, rng, sr, attack_ms=1.5,
    )
    return biquad(buf, "hp", 140.0, 0.707, 0.0, sr)


def gen_b41_launch(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """B41 (RPG-7): booster primer crack + pressurized venturi backblast whoosh + rocket motor hiss."""
    rng = make_rng(7703, variant)
    dur = 1.15 if sr <= BASE_SAMPLE_RATE else 1.48
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)

    wn = white_noise(n, rng)
    pn = pink_noise(n, rng, sr)
    bn = brown_noise(n, rng, sr)

    # 1. Booster primer ignition crack + hollow steel launcher tube THOOM (0 - 180 ms)
    primer = biquad(wn * np.minimum(1.0, t / 0.0005) * np.exp(-t * 58.0), "bp", 2400.0, 0.9, 0.0, sr) * 1.15
    f_tube = 140.0 * np.exp(-t * 14.0) + 40.0
    ph_tube = 2.0 * math.pi * np.cumsum(f_tube) / float(sr)
    tube_env = np.minimum(1.0, t / 0.003) * np.exp(-t * 11.5)
    pipe_ov = (np.sin(2.0 * math.pi * 242.0 * t) * 0.45 + np.sin(2.0 * math.pi * 386.0 * t) * 0.24) * np.exp(-t * 16.0)
    tube = (np.sin(ph_tube) * 1.55 + pipe_ov) * tube_env

    # 2. Intense rear venturi backblast WHOOSH (10 - 320 ms)
    whoosh_env = np.minimum(1.0, np.maximum(0.0, t - 0.008) / 0.024) * np.exp(-np.maximum(0.0, t - 0.030) * 6.2)
    whoosh = biquad((pn * 1.5 + wn * 0.85) * whoosh_env, "bp", 1350.0, 0.55, 0.0, sr) * 1.35
    hiss = biquad(wn * whoosh_env, "hp", 2800.0, 0.707, 0.0, sr) * 0.72

    # 3. Sustained PG-7 solid-fuel rocket motor roar & receding hiss (0.08 - end)
    roar_atk = np.sin(np.minimum(t / 0.10, 1.0) * math.pi * 0.5)
    roar_env = roar_atk * np.exp(-np.maximum(0.0, t - 0.11) * 2.15)
    flutter = 0.84 + 0.16 * np.sin(2.0 * math.pi * 49.0 * t + pn * 2.2)
    ph_sub = 2.0 * math.pi * np.cumsum(84.0 - 26.0 * np.minimum(t, 1.2)) / float(sr)
    roar_raw = (pn * 1.85 + bn * 0.75 + np.sin(ph_sub) * 0.52 + wn * 0.28) * roar_env * flutter
    roar = biquad(roar_raw, "bp", 820.0, 0.52, 0.0, sr) * 0.85 + biquad(roar_raw, "lp", 2400.0, 0.707, 0.0, sr) * 0.82
    rocket_hiss = biquad(wn * roar_env * np.exp(-t * 1.2), "bp", 4200.0, 0.7, 0.0, sr) * 0.48

    dry = primer + tube * 1.25 + whoosh + hiss + roar + rocket_hiss
    dry = biquad(dry, "peak", 92.0, 0.9, 3.2, sr)
    return outdoor_slapback(
        dry,
        [(68.0, 0.24, 1500.0), (168.0, 0.16, 880.0), (310.0, 0.10, 520.0)],
        sr,
    )


def gen_b41_mech(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """B41 External Hammer Strike & Steel Launch-Tube Ignition Ring."""
    rng = make_rng(7723, variant)
    dur = 0.22 if sr <= BASE_SAMPLE_RATE else 0.26
    n = int(sr * dur)
    buf = np.zeros(n, dtype=np.float64)
    add_modal_burst(
        buf, 0.001, 0.065,
        [(2380.0, 0.58, 86.0), (4210.0, 0.45, 112.0), (6150.0, 0.26, 145.0)],
        0.48, 175.0, rng, sr, attack_ms=0.35,
    )
    add_modal_burst(
        buf, 0.018, 0.15,
        [(245.0, 0.55, 19.0), (492.0, 0.36, 26.0), (985.0, 0.25, 38.0)],
        0.24, 95.0, rng, sr, attack_ms=1.2,
    )
    return biquad(buf, "hp", 160.0, 0.707, 0.0, sr)


def gen_dshk_shot(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """DShK 12.7x108mm Heavy Machine Gun: thunderous anti-materiel boom + muzzle-brake blast."""
    rng = make_rng(77061, variant)
    dur = 0.62 if sr <= BASE_SAMPLE_RATE else 0.84
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    v = 1.0 + variant * 0.032

    wn = white_noise(n, rng)
    pn = pink_noise(n, rng, sr)
    bn = brown_noise(n, rng, sr)
    atk = np.minimum(1.0, t / 0.00032)

    # Massive 12.7mm Friedlander blast + sub-chest slam (118 -> 32 Hz)
    fried = atk * (1.0 - t / 0.0036) * np.exp(-t / 0.0068) * 2.1
    f_sub = (86.0 * v) * np.exp(-t * 19.0) + 32.0
    ph = 2.0 * math.pi * np.cumsum(f_sub) / float(sr)
    sub = (np.sin(ph) * 1.55 + np.sin(ph * 2.0) * 0.48) * np.minimum(1.0, t / 0.0014) * np.exp(-t * 11.5)

    # Fierce dual-baffle muzzle-brake bark (240 - 980 Hz)
    bark_env = np.minimum(1.0, t / 0.0012) * (np.exp(-t * 15.0) * 1.45 + np.exp(-t * 6.2) * 0.65)
    bark = biquad(np.tanh((pn * 2.6 + bn * 1.1 + wn * 1.1) * 1.80) * bark_env, "bp", 520.0 * v, 0.72, 0.0, sr) * 2.85

    # Blistering supersonic heavy 12.7mm crack & propellant blast tear
    crack = biquad(wn * atk * (np.exp(-t * 42.0) * 1.45 + np.exp(-t * 18.0) * 0.65), "bp", 2650.0 * v, 0.78, 0.0, sr) * 2.55
    air = biquad(wn * atk * np.exp(-t * 46.0), "hp", 4600.0, 0.707, 0.0, sr) * 1.05

    dry = fried * 0.95 + sub * 1.68 + bark * 0.88 + crack * 0.78 + air * 0.80
    dry = biquad(dry, "peak", 72.0, 0.85, 4.0, sr)
    dry = biquad(dry, "peak", 580.0, 0.95, 2.6, sr)
    dry = biquad(dry, "peak", 2500.0, 0.95, 2.5, sr)
    return outdoor_slapback(
        dry,
        [(22.0, 0.25, 3200.0), (62.0, 0.22, 1850.0), (144.0, 0.16, 1050.0), (265.0, 0.10, 620.0)],
        sr,
    )


def gen_dshk_mech(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """DShK Heavy Industrial Steel Feed & Massive Bolt Recoil Clank."""
    rng = make_rng(77062, variant)
    dur = 0.22 if sr <= BASE_SAMPLE_RATE else 0.26
    n = int(sr * dur)
    buf = np.zeros(n, dtype=np.float64)
    p = 1.0 + variant * 0.04
    add_modal_burst(
        buf, 0.005, 0.075,
        [(195.0 * p, 0.82, 42.0), (880.0 * p, 0.72, 54.0), (1890.0 * p, 0.58, 72.0), (3420.0 * p, 0.36, 98.0)],
        0.65, 115.0, rng, sr, attack_ms=0.6, pitch_drop=0.08,
    )
    add_modal_burst(
        buf, 0.068, 0.085,
        [(240.0 * p, 0.72, 48.0), (1140.0 * p, 0.66, 60.0), (2350.0 * p, 0.52, 82.0), (4120.0 * p, 0.30, 112.0)],
        0.52, 130.0, rng, sr, attack_ms=0.6,
    )
    return biquad(buf, "hp", 120.0, 0.707, 0.0, sr)


def gen_tank_cannon(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """T-54 100mm D-10T2S Tank Cannon: earth-shattering shockwave + steel breech recoil clank + sub-bass wave."""
    rng = make_rng(7706, variant)
    dur = 1.55 if sr <= BASE_SAMPLE_RATE else 2.20
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)

    wn = white_noise(n, rng)
    pn = pink_noise(n, rng, sr)
    bn = brown_noise(n, rng, sr)
    atk = np.minimum(1.0, t / 0.0005)

    # 1. Massive 100mm overpressure Friedlander wave + tectonic sub-bass (92 -> 24 Hz)
    fried = atk * (1.0 - t / 0.0065) * np.exp(-t / 0.012) * 2.2
    f_sub = 68.0 * np.exp(-t * 6.5) + 24.0
    ph = 2.0 * math.pi * np.cumsum(f_sub) / float(sr)
    sub = (np.sin(ph) * 1.85 + np.sin(ph * 2.0) * 0.52) * np.minimum(1.0, t / 0.0025) * np.exp(-t * 3.6)

    # 2. Blistering muzzle blast crack & blazing propellant roar
    crack = biquad(wn * atk * np.exp(-t * 22.0), "bp", 1750.0, 0.75, 0.0, sr) * 1.45
    roar_env = np.minimum(1.0, t / 0.004) * (np.exp(-t * 4.8) * 1.15 + np.exp(-t * 1.75) * 0.65)
    roar = biquad((pn * 1.65 + bn * 1.45) * roar_env, "lp", 1150.0, 0.72, 0.0, sr)

    # 3. Iconic heavy steel turret sliding-wedge breech & brass casing clank (0.17s)
    breech = np.zeros(n, dtype=np.float64)
    add_modal_burst(
        breech, 0.17, 0.24,
        [(180.0, 0.75, 22.0), (620.0, 0.65, 28.0), (1440.0, 0.52, 38.0), (2680.0, 0.34, 54.0)],
        0.48, 85.0, rng, sr, attack_ms=0.8,
    )

    dry = fried * 0.95 + sub * 1.35 + crack + roar + breech * 0.52
    dry = biquad(dry, "peak", 58.0, 0.8, 4.5, sr)
    return outdoor_slapback(
        dry,
        [(78.0, 0.30, 1450.0), (176.0, 0.24, 920.0), (312.0, 0.18, 560.0), (495.0, 0.12, 340.0), (740.0, 0.07, 220.0)],
        sr,
    )


def gen_weapon_tail(
    kind: str,
    sr: int = BASE_SAMPLE_RATE,
    variant: int = 0,
    stereo: bool = False,
) -> np.ndarray:
    """Diffuse multi-tap outdoor gunshot echo tails with progressive air-absorption LPF.

    Starts smoothly right after the muzzle transient (15ms bloom) so layering on top of
    main shot + mech never causes double-transient flamming.
    """
    seed_map = {
        "rifle_jungle": 7741,
        "rifle_urban": 7742,
        "heavy_valley": 7743,
        "pistol": 7744,
        "launcher": 7745,
    }
    dur_base = {
        "rifle_jungle": 1.15,
        "rifle_urban": 1.05,
        "heavy_valley": 1.45,
        "pistol": 0.85,
        "launcher": 1.35,
    }
    dur_hq = {
        "rifle_jungle": 1.95,
        "rifle_urban": 1.65,
        "heavy_valley": 2.40,
        "pistol": 1.30,
        "launcher": 2.15,
    }
    rng = make_rng(seed_map[kind], variant)
    dur = dur_base[kind] if sr <= BASE_SAMPLE_RATE else dur_hq[kind]
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)

    def _build_channel(ch_rng: np.random.Generator, ch_shift: float) -> np.ndarray:
        pn = pink_noise(n, ch_rng, sr)
        bn = brown_noise(n, ch_rng, sr)
        wn = white_noise(n, ch_rng)
        out = np.zeros(n, dtype=np.float64)

        if kind == "rifle_jungle":
            # Dense dipterocarp canopy scatter -> wet humid forest roll -> distant ridge boom
            bloom = np.minimum(1.0, t / 0.022)
            early = biquad((pn * 1.2 + wn * 0.45) * bloom * np.exp(-t * 5.2), "bp", 1350.0, 0.55, 0.0, sr)
            mid = biquad((pn * 1.4 + bn * 0.5) * np.minimum(1.0, np.maximum(0.0, t - 0.04) / 0.08) * np.exp(-t * 2.6), "lp", 920.0, 0.707, 0.0, sr)
            far = biquad(bn * np.minimum(1.0, np.maximum(0.0, t - 0.14) / 0.16) * np.exp(-t * 1.45), "lp", 360.0, 0.707, 0.0, sr)
            out = early * 0.95 + mid * 0.90 + far * 0.82
            # Distinct treeline slapback swells
            for tm, amp, fc in ((0.065, 0.55, 1950.0), (0.148, 0.44, 1300.0), (0.275, 0.34, 880.0), (0.460, 0.24, 580.0), (0.720, 0.15, 380.0)):
                tt = tm + ch_shift + ch_rng.uniform(-0.012, 0.012)
                w = np.exp(-((t - tt) / (0.045 + tt * 0.25)) ** 2)
                out += biquad(pn * w, "lp", fc, 0.707, 0.0, sr) * amp
        elif kind == "rifle_urban":
            # Hard brick/stucco alleyway slapback echoes (Ba Chuc / Phnom Penh)
            bloom = np.minimum(1.0, t / 0.014)
            bed = biquad((pn * 1.1 + wn * 0.55) * bloom * np.exp(-t * 3.4), "bp", 1650.0, 0.5, 0.0, sr)
            out = bed * 0.72
            slaps = [(0.032, 0.92, 3400.0), (0.074, 0.74, 2600.0), (0.128, 0.58, 1950.0), (0.205, 0.44, 1400.0), (0.310, 0.32, 960.0), (0.455, 0.22, 680.0), (0.640, 0.14, 460.0)]
            for tm, amp, fc in slaps:
                tt = max(0.01, tm + ch_shift + ch_rng.uniform(-0.006, 0.006))
                w = np.exp(-((t - tt) / (0.016 + tt * 0.14)) ** 2)
                out += biquad((pn + wn * 0.4) * w, "lp", fc, 0.75, 0.0, sr) * amp
        elif kind == "heavy_valley":
            # Thunderous Vam Co Dong river valley roll (RPD / DShK / T-54)
            bloom = np.minimum(1.0, t / 0.030)
            mid = biquad((pn * 1.5 + bn * 1.1) * bloom * np.exp(-t * 2.1), "lp", 980.0, 0.707, 0.0, sr)
            deep = biquad(bn * np.minimum(1.0, np.maximum(0.0, t - 0.09) / 0.16) * np.exp(-t * 1.15), "lp", 310.0, 0.707, 0.0, sr)
            out = mid * 0.92 + deep * 1.15
            for tm, amp, fc in ((0.095, 0.65, 1350.0), (0.235, 0.55, 860.0), (0.440, 0.42, 540.0), (0.740, 0.30, 340.0), (1.120, 0.18, 220.0)):
                tt = tm + ch_shift + ch_rng.uniform(-0.018, 0.018)
                w = np.exp(-((t - tt) / (0.065 + tt * 0.24)) ** 2)
                out += biquad((pn * 0.7 + bn * 0.9) * w, "lp", fc, 0.707, 0.0, sr) * amp
        elif kind == "pistol":
            # Crisp short 7.62x25mm slapback
            bloom = np.minimum(1.0, t / 0.012)
            out = biquad((pn * 1.1 + wn * 0.5) * bloom * np.exp(-t * 4.8), "bp", 2100.0, 0.55, 0.0, sr) * 0.85
            for tm, amp, fc in ((0.036, 0.72, 3100.0), (0.094, 0.48, 2000.0), (0.188, 0.28, 1200.0), (0.330, 0.15, 720.0)):
                tt = max(0.01, tm + ch_shift + ch_rng.uniform(-0.007, 0.007))
                w = np.exp(-((t - tt) / (0.022 + tt * 0.18)) ** 2)
                out += biquad(pn * w, "lp", fc, 0.707, 0.0, sr) * amp
        else:  # launcher (M79 / B41)
            bloom = np.minimum(1.0, t / 0.028)
            out = biquad((pn * 1.3 + bn * 1.2) * bloom * np.exp(-t * 2.3), "lp", 760.0, 0.707, 0.0, sr)
            for tm, amp, fc in ((0.085, 0.62, 1100.0), (0.210, 0.48, 680.0), (0.410, 0.34, 420.0), (0.690, 0.20, 260.0)):
                tt = tm + ch_shift + ch_rng.uniform(-0.015, 0.015)
                w = np.exp(-((t - tt) / (0.055 + tt * 0.24)) ** 2)
                out += biquad((pn * 0.6 + bn * 1.0) * w, "lp", fc, 0.707, 0.0, sr) * amp

        return biquad(out, "hp", 42.0, 0.707, 0.0, sr)

    if stereo:
        left = _build_channel(make_rng(seed_map[kind] + 101, variant), -0.008)
        right = _build_channel(make_rng(seed_map[kind] + 202, variant), +0.009)
        return np.stack([left, right], axis=1)
    return _build_channel(rng, 0.0)


# ==============================================================================
# DOMAIN 2: SUPERSONIC BULLET CRACKS & DOPPLER WHIZ
# ==============================================================================


def gen_bullet_whiz(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Grazing subsonic/mid-distance bullet Doppler air-tear zip-whine."""
    rng = make_rng(7710, variant)
    dur = 0.28 if sr <= BASE_SAMPLE_RATE else 0.34
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    v = 1.0 + (variant - 1) * 0.09 if variant > 0 else 1.0

    wn = white_noise(n, rng)
    pn = pink_noise(n, rng, sr)
    peak_t = 0.085 + variant * 0.008
    env = np.exp(-((t - peak_t) / 0.048) ** 2)

    # Smooth Doppler pitch glide (2350 Hz -> 540 Hz)
    freq = (540.0 + 1810.0 / (1.0 + np.exp((t - peak_t) * 28.0))) * v
    ph = 2.0 * math.pi * np.cumsum(freq) / float(sr)
    whine = (np.sin(ph) * 0.58 + np.sin(ph * 1.97) * 0.18) * env

    # Turbulent air-wake rip
    air_rip = biquad((wn * 0.8 + pn * 0.9) * env, "bp", 1950.0 * v, 0.95, 0.0, sr) * 1.15
    mini_snap = biquad(wn * np.exp(-np.abs(t - (peak_t - 0.015)) * 165.0), "hp", 2400.0, 0.707, 0.0, sr) * 0.65
    return whine + air_rip + mini_snap


def gen_bullet_whiz_crack(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Supersonic ballistic N-wave SNAP (bullwhip shock cone) + razor-fast Doppler air-rip."""
    rng = make_rng(77101, variant)
    dur = 0.30 if sr <= BASE_SAMPLE_RATE else 0.38
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    v = 1.0 + (variant - 1) * 0.07 if variant > 0 else 1.0

    wn = white_noise(n, rng)
    pn = pink_noise(n, rng, sr)

    # 1. Exact supersonic N-wave shock cone at t=0.008s (< 0.5 ms duration!)
    dt = t - 0.008
    n_wave = np.where(np.abs(dt) < 0.0014, -(dt / 0.0007) * np.exp(-np.abs(dt) / 0.0008), 0.0) * 2.1
    # Razor-sharp shockwave whip crack (2 - 12 kHz)
    snap_env = np.where(dt >= 0.0, np.exp(-dt * 145.0), np.exp(dt * 800.0))
    snap = biquad(wn * snap_env, "hp", 2200.0, 0.707, 0.0, sr)
    snap = biquad(snap, "peak", 5400.0 * v, 1.1, 5.2, sr) * 1.75

    # 2. Immediate secondary low-mid shock thwack (ballistic bow wake)
    bow = biquad(pn * np.where(dt >= 0.0, np.exp(-dt * 62.0), 0.0), "bp", 780.0 * v, 0.85, 0.0, sr) * 0.95

    # 3. Fast Doppler air-rip trailing immediately behind the crack
    dt2 = np.maximum(0.0, t - 0.016)
    rip_env = np.minimum(1.0, dt2 / 0.012) * np.exp(-dt2 * 16.5) * (t >= 0.016)
    f_rip = (2550.0 * v) * np.exp(-dt2 * 12.0) + 460.0
    ph = 2.0 * math.pi * np.cumsum(f_rip) / float(sr)
    rip = (np.sin(ph) * 0.36 + biquad(wn * rip_env, "bp", 2400.0 * v, 1.1, 0.0, sr) * 0.95) * rip_env

    return n_wave + snap + bow + rip


# ==============================================================================
# DOMAIN 3: ALL 9 DISTINCT MATERIAL SURFACE IMPACTS
# ==============================================================================


def gen_impact_dirt(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Dense red laterite earth thud + soft dirt clods & grit spray."""
    rng = make_rng(7803, variant)
    dur = 0.34 if sr <= BASE_SAMPLE_RATE else 0.42
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    v = 1.0 + variant * 0.07
    pn = pink_noise(n, rng, sr)

    f = (94.0 * v) * np.exp(-t * 30.0) + 40.0
    ph = 2.0 * math.pi * np.cumsum(f) / float(sr)
    thud = (np.sin(ph) * 1.25 + pn * 1.2) * np.minimum(1.0, t / 0.0022) * np.exp(-t * 22.0)

    grit = np.zeros(n, dtype=np.float64)
    for st, amp, dec in ((0.010, 0.72, 34.0), (0.052, 0.46, 26.0), (0.112, 0.34, 22.0), (0.185, 0.22, 24.0)):
        add_modal_burst(grit, st + rng.uniform(0.0, 0.008), 0.095, [], amp, dec, rng, sr)

    return biquad(thud, "lp", 720.0, 0.75, 0.0, sr) * 1.22 + biquad(grit, "bp", 1750.0 * v, 0.72, 0.0, sr) * 0.85


def gen_impact_wood(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Hardwood timber knock + crisp dry wood-fiber splinter snaps."""
    rng = make_rng(7801, variant)
    dur = 0.32 if sr <= BASE_SAMPLE_RATE else 0.40
    n = int(sr * dur)
    v = 1.0 + variant * 0.08
    knock = np.zeros(n, dtype=np.float64)
    splinter = np.zeros(n, dtype=np.float64)

    add_modal_burst(
        knock, 0.000, 0.16,
        [(235.0 * v, 1.05, 32.0), (485.0 * v, 0.72, 42.0), (920.0 * v, 0.42, 62.0)],
        0.52, 82.0, rng, sr, attack_ms=0.6,
    )
    for st, amp, freq in ((0.000, 0.96, 2250.0), (0.014, 0.74, 3180.0), (0.036, 0.56, 2680.0), (0.072, 0.36, 3680.0)):
        add_modal_burst(
            splinter, st + rng.uniform(0.0, 0.005), 0.055,
            [(freq * v, amp * 0.45, 108.0), (freq * 1.48 * v, amp * 0.28, 145.0)],
            amp * 1.05, 130.0, rng, sr, attack_ms=0.4,
        )
    return biquad(knock, "lp", 1650.0, 0.75, 0.0, sr) * 0.98 + biquad(splinter, "bp", 2550.0 * v, 0.85, 0.0, sr) * 1.15


def gen_impact_brick(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Brittle clay brick shatter crack + cascading masonry rubble chunks & mortar dust."""
    rng = make_rng(78091, variant)
    dur = 0.40 if sr <= BASE_SAMPLE_RATE else 0.52
    n = int(sr * dur)
    v = 1.0 + variant * 0.07
    shatter = np.zeros(n, dtype=np.float64)
    rubble = np.zeros(n, dtype=np.float64)

    # Sharp dry brittle clay fracture (distinct dry ceramic/brick resonant modes 920-3600 Hz)
    add_modal_burst(
        shatter, 0.000, 0.085,
        [(440.0 * v, 0.65, 58.0), (1180.0 * v, 0.78, 76.0), (2420.0 * v, 0.68, 98.0), (3950.0 * v, 0.45, 135.0)],
        1.35, 96.0, rng, sr, attack_ms=0.35,
    )
    # Cascading broken brick chunks & crumbling mortar dust
    for st, amp, f0 in ((0.042, 0.52, 1680.0), (0.088, 0.44, 2150.0), (0.145, 0.36, 1420.0), (0.210, 0.26, 2680.0), (0.278, 0.18, 1890.0)):
        add_modal_burst(
            rubble, st + rng.uniform(0.0, 0.012), 0.048,
            [(f0 * v, amp * 0.46, 125.0), (f0 * 1.62 * v, amp * 0.25, 165.0)],
            amp * 0.92, 145.0, rng, sr, attack_ms=0.5,
        )
    t = np.arange(n, dtype=np.float64) / float(sr)
    dust = biquad(white_noise(n, rng) * np.minimum(1.0, t / 0.02) * np.exp(-t * 9.5), "bp", 4200.0, 0.8, 0.0, sr) * 0.45
    return biquad(shatter, "hp", 280.0, 0.707, 0.0, sr) + biquad(rubble, "bp", 2200.0, 0.7, 0.0, sr) * 0.95 + dust


def gen_impact_sandbag(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Dull heavy burlap canvas punch + muffled pouring sand grain hiss."""
    rng = make_rng(78092, variant)
    dur = 0.30 if sr <= BASE_SAMPLE_RATE else 0.38
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    v = 1.0 + variant * 0.06
    pn = pink_noise(n, rng, sr)
    wn = white_noise(n, rng)

    # Heavy deadened canvas slap + deep muffled absorption thump (no sharp crack, no ring)
    f = (112.0 * v) * np.exp(-t * 36.0) + 54.0
    ph = 2.0 * math.pi * np.cumsum(f) / float(sr)
    punch = (np.sin(ph) * 1.35 + pn * 0.95) * np.minimum(1.0, t / 0.0018) * np.exp(-t * 28.0)
    burlap_slap = biquad(wn * np.minimum(1.0, t / 0.001) * np.exp(-t * 72.0), "bp", 920.0 * v, 1.1, 0.0, sr) * 0.95
    # Fine dry sand trickling out of torn burlap
    sand_env = np.minimum(1.0, np.maximum(0.0, t - 0.015) / 0.030) * np.exp(-np.maximum(0.0, t - 0.035) * 11.0)
    sand = biquad(wn * sand_env, "bp", 4600.0, 0.85, 0.0, sr) * 0.58
    return biquad(punch, "lp", 560.0, 0.75, 0.0, sr) * 1.25 + burlap_slap + sand


def gen_impact_metal(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Resonant armor steel clang + spinning high-frequency metallic ricochet zing."""
    rng = make_rng(7804, variant)
    dur = 0.50 if sr <= BASE_SAMPLE_RATE else 0.64
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    v = 1.0 + variant * 0.08
    clang = np.zeros(n, dtype=np.float64)

    add_modal_burst(
        clang, 0.000, dur * 0.92,
        [
            (690.0 * v, 0.72, 9.0),
            (1360.0 * v, 0.78, 11.5),
            (2210.0 * v, 0.72, 16.0),
            (3540.0 * v, 0.56, 23.0),
            (5290.0 * v, 0.38, 33.0),
            (7420.0 * v, 0.22, 46.0),
        ],
        1.15, 145.0, rng, sr, attack_ms=0.35, pitch_drop=0.04,
    )

    dt = np.maximum(0.0, t - 0.006)
    mask = (t >= 0.006) & (t <= 0.28)
    freq = (2280.0 + 2550.0 * np.exp(-dt * 11.5) + np.sin(2.0 * math.pi * 62.0 * dt) * 125.0) * v
    ph = 2.0 * math.pi * np.cumsum(freq) / float(sr)
    ric = np.sin(ph) * np.minimum(1.0, dt / 0.007) * np.exp(-dt * 12.5) * mask * 0.52
    return biquad(clang, "hp", 340.0, 0.707, 0.0, sr) * 0.95 + ric


def gen_impact_flesh(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Dull visceral flesh hit thump + brief tight wet slap (unmistakable from dirt/sandbag)."""
    rng = make_rng(78093, variant)
    dur = 0.24 if sr <= BASE_SAMPLE_RATE else 0.30
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    v = 1.0 + variant * 0.07
    pn = pink_noise(n, rng, sr)
    wn = white_noise(n, rng)

    # Dense viscoelastic body thud (145 -> 62 Hz)
    f = (86.0 * v) * np.exp(-t * 42.0) + 62.0
    ph = 2.0 * math.pi * np.cumsum(f) / float(sr)
    thud = np.sin(ph) * np.minimum(1.0, t / 0.0015) * np.exp(-t * 32.0) * 1.45

    # Short tight wet slap & fabric entry pop (380 - 1500 Hz, decays in 35 ms)
    slap_env = np.minimum(1.0, t / 0.0008) * np.exp(-t * 58.0)
    slap = biquad((pn * 1.3 + wn * 0.7) * slap_env, "bp", 880.0 * v, 1.15, 0.0, sr) * 1.25
    wet = biquad(wn * np.minimum(1.0, np.maximum(0.0, t - 0.006) / 0.008) * np.exp(-np.maximum(0.0, t - 0.008) * 34.0), "bp", 2150.0 * v, 1.4, 0.0, sr) * 0.52
    return biquad(thud, "lp", 480.0, 0.75, 0.0, sr) + slap + wet


def gen_impact_water(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Bullet water entry Minnaert bubble cavity plop + erupting splash column & droplets."""
    rng = make_rng(7806, variant)
    dur = 0.36 if sr <= BASE_SAMPLE_RATE else 0.46
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    v = 1.0 + variant * 0.08
    wn = white_noise(n, rng)

    freq = (180.0 + 390.0 * (1.0 - np.exp(-t * 48.0))) * v
    ph = 2.0 * math.pi * np.cumsum(freq) / float(sr)
    plop = np.sin(ph) * np.minimum(1.0, t / 0.0025) * np.exp(-t * 34.0) * 1.05

    sp_env = np.minimum(1.0, np.maximum(0.0, t - 0.008) / 0.020) * np.exp(-np.maximum(0.0, t - 0.022) * 10.5)
    spray = biquad(wn * sp_env, "bp", 2350.0 * v, 0.62, 0.0, sr) * 1.20

    drops = np.zeros(n, dtype=np.float64)
    for st, f0 in ((0.115, 1180.0), (0.178, 1540.0), (0.242, 1320.0)):
        add_modal_burst(drops, st + rng.uniform(0.0, 0.012), 0.040, [(f0 * v, 0.28, 78.0)], 0.0, 100.0, rng, sr)
    return plop + spray + drops


def gen_impact_rock(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Limestone/granite chip fracture + tumbling pebbles + spinning ricochet zing."""
    rng = make_rng(7802, variant)
    dur = 0.46 if sr <= BASE_SAMPLE_RATE else 0.56
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    v = 1.0 + variant * 0.07
    chip = np.zeros(n, dtype=np.float64)

    add_modal_burst(
        chip, 0.000, 0.085,
        [(360.0 * v, 0.62, 52.0), (1480.0 * v, 0.52, 86.0), (3240.0 * v, 0.54, 112.0)],
        1.25, 92.0, rng, sr, attack_ms=0.35,
    )
    for st, amp in ((0.068, 0.34), (0.124, 0.26), (0.188, 0.20), (0.254, 0.14)):
        add_modal_burst(
            chip, st + rng.uniform(0.0, 0.008), 0.032,
            [(2850.0 * v + st * 4200.0, amp * 0.40, 148.0)],
            amp * 0.80, 165.0, rng, sr,
        )

    dt = np.maximum(0.0, t - 0.008)
    mask = t >= 0.008
    spin = np.sin(2.0 * math.pi * 46.0 * dt) * 145.0 * np.exp(-dt * 4.0)
    f_zing = (1420.0 + 2380.0 * np.exp(-dt * 5.6) + spin) * v
    ph1 = 2.0 * math.pi * np.cumsum(f_zing) / float(sr)
    ph2 = ph1 * 1.78
    zing = (np.sin(ph1) * 0.58 + np.sin(ph2) * 0.20) * np.minimum(1.0, dt / 0.011) * np.exp(-dt * 7.0) * mask
    return biquad(chip, "hp", 320.0, 0.707, 0.0, sr) * 0.98 + zing * 0.85


def gen_impact_foliage(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Tropical palm frond whip slash + crisp dry twig snap."""
    rng = make_rng(7805, variant)
    dur = 0.25 if sr <= BASE_SAMPLE_RATE else 0.32
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    v = 1.0 + variant * 0.08
    whip = white_noise(n, rng) * np.minimum(1.0, t / 0.0035) * np.exp(-t * 23.0)
    twig = np.zeros(n, dtype=np.float64)
    add_modal_burst(twig, 0.004, 0.042, [(2380.0 * v, 0.62, 130.0), (3950.0 * v, 0.46, 160.0)], 1.05, 165.0, rng, sr, attack_ms=0.35)
    add_modal_burst(twig, 0.028, 0.036, [(2760.0 * v, 0.45, 142.0), (4380.0 * v, 0.30, 172.0)], 0.72, 175.0, rng, sr, attack_ms=0.35)
    return biquad(whip, "bp", 3500.0 * v, 0.76, 0.0, sr) * 0.96 + biquad(twig, "bp", 2900.0 * v, 1.02, 0.0, sr) * 1.02


# ==============================================================================
# DOMAIN 4: SHELL CASINGS (HARD, DIRT, WATER)
# ==============================================================================


def gen_shell_casing(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """7.62mm brass/steel shell casing bouncing on hard stone/metal."""
    rng = make_rng(7808, variant)
    dur = 0.40 if sr <= BASE_SAMPLE_RATE else 0.48
    n = int(sr * dur)
    buf = np.zeros(n, dtype=np.float64)
    v = 1.0 + variant * 0.05
    bounces = [(0.005, 1.00, 1.00), (0.144, 0.66, 1.03), (0.238, 0.42, 0.98), (0.306, 0.24, 1.06), (0.356, 0.13, 1.01)]
    for st, amp, pm in bounces:
        if st >= dur - 0.03:
            continue
        add_modal_burst(
            buf, st + rng.uniform(0.0, 0.006), 0.080,
            [
                (4480.0 * pm * v, amp * 0.62, 58.0),
                (6820.0 * pm * v, amp * 0.50, 74.0),
                (8640.0 * pm * v, amp * 0.36, 92.0),
                (11200.0 * pm * v, amp * 0.22, 118.0),
            ],
            amp * 0.26, 240.0, rng, sr, attack_ms=0.3,
        )
    return biquad(buf, "hp", 2400.0, 0.707, 0.0, sr)


def gen_shell_casing_dirt(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Muted brass shell casing landing in soft red laterite dirt/mud."""
    rng = make_rng(78081, variant)
    dur = 0.24 if sr <= BASE_SAMPLE_RATE else 0.30
    n = int(sr * dur)
    buf = np.zeros(n, dtype=np.float64)
    v = 1.0 + variant * 0.05
    # Muted single/double dull earth absorption thud + heavily damped metallic clink
    add_modal_burst(
        buf, 0.005, 0.055,
        [(185.0 * v, 0.45, 58.0), (4120.0 * v, 0.26, 135.0), (6350.0 * v, 0.16, 175.0)],
        0.58, 120.0, rng, sr, attack_ms=0.6,
    )
    add_modal_burst(
        buf, 0.095, 0.040,
        [(210.0 * v, 0.22, 72.0), (4320.0 * v, 0.12, 165.0)],
        0.34, 145.0, rng, sr, attack_ms=0.8,
    )
    return biquad(buf, "lp", 5200.0, 0.707, 0.0, sr)


def gen_shell_casing_water(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Tiny shell casing water entry plink + miniature bubble bloop."""
    rng = make_rng(78082, variant)
    dur = 0.28 if sr <= BASE_SAMPLE_RATE else 0.34
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    v = 1.0 + variant * 0.06
    # High tiny Minnaert bubble chirp (780 -> 2150 Hz)
    f = (780.0 + 1370.0 * (1.0 - np.exp(-t * 64.0))) * v
    ph = 2.0 * math.pi * np.cumsum(f) / float(sr)
    plink = np.sin(ph) * np.minimum(1.0, t / 0.0018) * np.exp(-t * 42.0) * 1.15
    splash = biquad(white_noise(n, rng) * np.minimum(1.0, np.maximum(0.0, t - 0.006) / 0.012) * np.exp(-np.maximum(0.0, t - 0.014) * 22.0), "bp", 3800.0, 0.85, 0.0, sr) * 0.65
    drops = np.zeros(n, dtype=np.float64)
    add_modal_burst(drops, 0.088, 0.032, [(1950.0 * v, 0.32, 95.0)], 0.0, 100.0, rng, sr)
    return plink + splash + drops


# ==============================================================================
# DOMAIN 5: EXPLOSIONS, MORTAR WHISTLE, FALLING DEBRIS & SHRAPNEL
# ==============================================================================


def gen_explosion(kind: str, sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Multi-stage military high-explosive detonation (frag, heavy, artillery)."""
    cfg = {
        "frag": (7799, 1.15, 1.60, 118.0, 32.0, 7.2, 1650.0, 1.35),
        "heavy": (7707, 1.55, 2.25, 96.0, 26.0, 4.4, 1120.0, 1.05),
        "artillery": (77079, 1.85, 2.80, 82.0, 22.0, 3.1, 880.0, 0.88),
    }
    seed, dur_b, dur_h, f_hi, f_lo, sub_dec, lp_fc, crack_w = cfg[kind]
    rng = make_rng(seed, variant)
    dur = dur_b if sr <= BASE_SAMPLE_RATE else dur_h
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    v = 1.0 + variant * 0.04

    wn = white_noise(n, rng)
    pn = pink_noise(n, rng, sr)
    bn = brown_noise(n, rng, sr)
    atk = np.minimum(1.0, t / 0.00045)

    # 1. Supersonic detonation shockwave front
    fried = atk * (1.0 - t / 0.0055) * np.exp(-t / 0.011) * 2.15
    crack = biquad(wn * atk * np.exp(-t * 28.0), "bp", 2600.0 * v, 0.72, 0.0, sr) * crack_w

    # 2. Earth-shaking sub-bass concussion sweep
    f_sub = (f_hi - f_lo) * v * np.exp(-t * 8.2) + f_lo
    ph = 2.0 * math.pi * np.cumsum(f_sub) / float(sr)
    sub = (np.sin(ph) * 1.85 + np.sin(ph * 2.0) * 0.45) * np.minimum(1.0, t / 0.002) * np.exp(-t * sub_dec)

    # 3. Blazing fireball roar & atmospheric pressure tumble
    roar_env = np.minimum(1.0, t / 0.004) * (np.exp(-t * (sub_dec * 1.1)) * 1.35 + np.exp(-t * (sub_dec * 0.42)) * 0.75)
    roar = biquad(np.tanh((pn * 1.8 + bn * 1.6) * 1.4) * roar_env, "lp", lp_fc, 0.72, 0.0, sr)

    # 4. Crisp fragmentation steel snap burst for frag grenades
    frag_burst = np.zeros(n, dtype=np.float64)
    if kind == "frag":
        for st in (0.006, 0.019, 0.038, 0.068):
            add_modal_burst(frag_burst, st, 0.042, [(3200.0 * v, 0.35, 125.0), (5400.0 * v, 0.24, 155.0)], 0.55, 145.0, rng, sr)

    dry = fried * 0.95 + sub * 1.35 + crack + roar * 1.15 + frag_burst * 0.75
    dry = biquad(dry, "peak", 68.0, 0.85, 4.0, sr)
    taps = [(68.0, 0.32, 1300.0), (158.0, 0.24, 820.0), (285.0, 0.17, 480.0), (460.0, 0.11, 290.0), (710.0, 0.06, 190.0)]
    return outdoor_slapback(dry, taps, sr)


def gen_mortar_whistle(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Terrifying incoming 82mm mortar shell Doppler shriek (2100 -> 380 Hz) + tail-fin flutter."""
    rng = make_rng(7708, variant)
    dur = 1.25 if sr <= BASE_SAMPLE_RATE else 1.65
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    u = t / dur
    v = 1.0 + variant * 0.05

    # Accelerating gravity-induced Doppler pitch drop (2100 Hz -> 380 Hz)
    f_shriek = (2100.0 - 1720.0 * (u ** 1.48)) * v
    ph = 2.0 * math.pi * np.cumsum(f_shriek) / float(sr)
    # Tail-fin rotational flutter (26-34 Hz FM + AM)
    flutter = 0.86 + 0.14 * np.sin(2.0 * math.pi * (28.0 + 10.0 * u) * t)
    env = np.sin(np.minimum(t / 0.22, 1.0) * math.pi * 0.5) * (0.20 + 0.80 * (u ** 1.15))

    tone = (
        np.sin(ph) * 0.72
        + np.sin(ph * 1.503) * 0.24
        + np.sin(ph * 2.01) * 0.14
    ) * flutter * env

    # Rushing aerodynamic slipstream turbulence growing louder toward impact
    air = biquad(pink_noise(n, rng, sr) * env, "bp", 1250.0, 0.65, 0.0, sr) * 0.65
    air_hi = biquad(white_noise(n, rng) * env * u, "bp", 2600.0, 0.85, 0.0, sr) * 0.35
    return biquad(tone + air + air_hi, "lp", 3800.0, 0.707, 0.0, sr)


def gen_debris_fall_dirt(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Post-blast shower of falling dirt clods, laterite pebbles & soil rain."""
    rng = make_rng(7751, variant)
    dur = 1.05 if sr <= BASE_SAMPLE_RATE else 1.45
    n = int(sr * dur)
    buf = np.zeros(n, dtype=np.float64)
    count = 24 if sr <= BASE_SAMPLE_RATE else 36

    for k in range(count):
        st = rng.uniform(0.02, dur - 0.14)
        amp = rng.uniform(0.18, 0.68) * math.exp(-st * 0.65)
        f_thud = rng.uniform(90.0, 260.0)
        add_modal_burst(
            buf, st, rng.uniform(0.035, 0.085),
            [(f_thud, amp * 0.55, rng.uniform(35.0, 68.0))],
            amp * 0.95, rng.uniform(55.0, 125.0), rng, sr, attack_ms=1.2,
        )
    t = np.arange(n, dtype=np.float64) / float(sr)
    rain_grit = biquad(white_noise(n, rng) * np.sin(np.minimum(t / 0.18, 1.0) * math.pi * 0.5) * np.exp(-t * 1.8), "bp", 2600.0, 0.65, 0.0, sr) * 0.32
    return biquad(buf, "lp", 3200.0, 0.707, 0.0, sr) + rain_grit


def gen_debris_fall_wood_brick(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Post-blast falling splintered timber planks & tumbling brick rubble clatter."""
    rng = make_rng(7752, variant)
    dur = 1.15 if sr <= BASE_SAMPLE_RATE else 1.55
    n = int(sr * dur)
    buf = np.zeros(n, dtype=np.float64)
    count = 20 if sr <= BASE_SAMPLE_RATE else 30
    for k in range(count):
        st = rng.uniform(0.02, dur - 0.16)
        amp = rng.uniform(0.24, 0.78) * math.exp(-st * 0.55)
        if k % 2 == 0:
            # Hardwood splinter tumble
            f0 = rng.uniform(260.0, 560.0)
            modes = [(f0, amp * 0.65, 36.0), (f0 * 2.15, amp * 0.42, 58.0), (f0 * 4.2, amp * 0.22, 95.0)]
        else:
            # Brittle brick chunk impact
            f0 = rng.uniform(850.0, 1950.0)
            modes = [(f0, amp * 0.58, 68.0), (f0 * 1.65, amp * 0.38, 102.0)]
        add_modal_burst(buf, st, 0.09, modes, amp * 0.85, 110.0, rng, sr, attack_ms=0.6)
    return biquad(buf, "hp", 180.0, 0.707, 0.0, sr)


def gen_shrapnel_whiz(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Jagged singing hot steel shrapnel buzzing & whistling past after a blast."""
    rng = make_rng(7753, variant)
    dur = 0.42 if sr <= BASE_SAMPLE_RATE else 0.54
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    u = t / dur

    # Erratic spinning jagged-metal FM buzz
    spin_rate = 58.0 - 22.0 * u
    spin = np.sin(2.0 * math.pi * np.cumsum(spin_rate) / float(sr))
    f1 = 2950.0 * np.exp(-t * 3.4) + 740.0 + spin * 240.0
    ph1 = 2.0 * math.pi * np.cumsum(f1) / float(sr)
    env = np.sin(np.minimum(t / 0.045, 1.0) * math.pi * 0.5) * np.exp(-t * 4.8)
    sing = (np.sin(ph1) * 0.68 + np.sin(ph1 * 1.64) * 0.34 + np.sin(ph1 * 2.41) * 0.16) * (0.75 + 0.25 * spin) * env
    air = biquad(white_noise(n, rng) * env, "bp", 3200.0, 0.9, 0.0, sr) * 0.55
    return biquad(sing + air, "hp", 420.0, 0.707, 0.0, sr)


# ==============================================================================
# DOMAIN 6: MULTI-SURFACE FOOTSTEPS, LANDING IMPACT & PRONE CRAWL
# ==============================================================================


def gen_footstep_surface(surface: str, sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Authentic military jungle-boot footsteps across all 6 tactical surfaces."""
    seed_map = {"dirt": 7711, "wood": 77111, "stone": 77112, "water": 77113, "metal": 77114, "foliage": 77115}
    dur_map = {"dirt": 0.16, "wood": 0.18, "stone": 0.16, "water": 0.26, "metal": 0.20, "foliage": 0.22}
    rng = make_rng(seed_map[surface], variant)
    dur = dur_map[surface]
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    v = 1.0 + (variant - 1) * 0.08 if variant > 0 else 1.0
    wn = white_noise(n, rng)
    pn = pink_noise(n, rng, sr)

    if surface == "dirt":
        f = (118.0 * v) * np.exp(-t * 24.0) + 46.0
        ph = 2.0 * math.pi * np.cumsum(f) / float(sr)
        thud = np.sin(ph) * np.minimum(1.0, t / 0.003) * np.exp(-t * 27.0) * 1.05
        gravel = biquad((pn * 1.1 + wn * 0.8) * np.minimum(1.0, t / 0.004) * np.exp(-t * 32.0), "bp", 1350.0 * v, 0.75, 0.0, sr) * 0.85
        return biquad(thud, "lp", 650.0, 0.75, 0.0, sr) + gravel
    elif surface == "wood":
        buf = np.zeros(n, dtype=np.float64)
        add_modal_burst(
            buf, 0.002, 0.14,
            [(135.0 * v, 1.05, 24.0), (295.0 * v, 0.68, 34.0), (620.0 * v, 0.36, 52.0)],
            0.55, 78.0, rng, sr, attack_ms=1.2,
        )
        # Subtle boot heel second tap + wooden plank micro-creak
        add_modal_burst(buf, 0.046, 0.065, [(165.0 * v, 0.42, 36.0), (410.0 * v, 0.24, 54.0)], 0.25, 95.0, rng, sr)
        return biquad(buf, "lp", 2200.0, 0.707, 0.0, sr)
    elif surface == "stone":
        buf = np.zeros(n, dtype=np.float64)
        add_modal_burst(
            buf, 0.001, 0.085,
            [(220.0 * v, 0.75, 46.0), (960.0 * v, 0.58, 72.0), (2450.0 * v, 0.48, 108.0)],
            0.95, 115.0, rng, sr, attack_ms=0.5,
        )
        scuff = biquad(wn * np.exp(-((t - 0.055) / 0.022) ** 2), "bp", 3100.0 * v, 0.9, 0.0, sr) * 0.45
        return biquad(buf, "hp", 140.0, 0.707, 0.0, sr) + scuff
    elif surface == "water":
        f = (165.0 + 340.0 * (1.0 - np.exp(-t * 36.0))) * v
        ph = 2.0 * math.pi * np.cumsum(f) / float(sr)
        plop = np.sin(ph) * np.minimum(1.0, t / 0.005) * np.exp(-t * 24.0) * 0.85
        slosh_env = np.minimum(1.0, t / 0.018) * np.exp(-t * 11.5) * (0.75 + 0.25 * np.sin(2.0 * math.pi * 24.0 * t))
        slosh = biquad((pn * 0.9 + wn * 1.1) * slosh_env, "bp", 2150.0 * v, 0.60, 0.0, sr) * 1.18
        return plop + slosh
    elif surface == "metal":
        buf = np.zeros(n, dtype=np.float64)
        add_modal_burst(
            buf, 0.001, 0.17,
            [(190.0 * v, 0.82, 22.0), (495.0 * v, 0.65, 28.0), (1180.0 * v, 0.52, 42.0), (2640.0 * v, 0.34, 64.0)],
            0.62, 110.0, rng, sr, attack_ms=0.6,
        )
        return biquad(buf, "hp", 110.0, 0.707, 0.0, sr)
    else:  # foliage
        f = (96.0 * v) * np.exp(-t * 22.0) + 42.0
        ph = 2.0 * math.pi * np.cumsum(f) / float(sr)
        soft_step = np.sin(ph) * np.minimum(1.0, t / 0.006) * np.exp(-t * 24.0) * 0.65
        crunch_env = np.minimum(1.0, t / 0.012) * np.exp(-t * 15.0)
        crunch = biquad(wn * crunch_env, "bp", 3100.0 * v, 0.72, 0.0, sr) * 0.95
        twigs = np.zeros(n, dtype=np.float64)
        for st in (0.018, 0.052, 0.095):
            add_modal_burst(twigs, st, 0.022, [(3400.0 * v, 0.28, 165.0)], 0.55, 195.0, rng, sr)
        return soft_step + crunch + biquad(twigs, "hp", 1800.0, 0.707, 0.0, sr) * 0.55


def gen_land_impact(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Heavy two-boot landing thump + knee webbing jolt + gravel settle."""
    rng = make_rng(77116, variant)
    dur = 0.34
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    pn = pink_noise(n, rng, sr)
    wn = white_noise(n, rng)

    f = 108.0 * np.exp(-t * 20.0) + 38.0
    ph = 2.0 * math.pi * np.cumsum(f) / float(sr)
    thump = (np.sin(ph) * 1.45 + pn * 1.2) * np.minimum(1.0, t / 0.004) * np.exp(-t * 16.0)
    # Second boot offset by 28ms + canvas gear jolt
    thump2 = np.zeros(n, dtype=np.float64)
    off = int(0.028 * sr)
    thump2[off:] = thump[: n - off] * 0.65
    gear = biquad((pn + wn * 0.5) * np.exp(-((t - 0.065) / 0.045) ** 2), "bp", 1550.0, 0.75, 0.0, sr) * 0.62
    clink = np.zeros(n, dtype=np.float64)
    add_modal_burst(clink, 0.048, 0.055, [(3200.0, 0.24, 95.0), (5400.0, 0.16, 125.0)], 0.18, 175.0, rng, sr)
    return biquad(thump + thump2, "lp", 760.0, 0.75, 0.0, sr) + gear + clink * 0.55


def gen_prone_crawl(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Dragging K82 cotton uniform, elbows & jungle boots over laterite soil & leaves."""
    rng = make_rng(77117, variant)
    dur = 0.48
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    pn = pink_noise(n, rng, sr)
    wn = white_noise(n, rng)

    w1 = np.exp(-((t - 0.14) / 0.085) ** 2)
    w2 = np.exp(-((t - 0.33) / 0.090) ** 2) * 0.82
    cloth = biquad((pn * 1.1 + wn * 0.45) * (w1 + w2), "bp", 1280.0, 0.65, 0.0, sr) * 0.95
    dirt_drag = biquad((pn * 1.2 + wn * 0.5) * (w1 * 0.8 + w2), "bp", 520.0, 0.8, 0.0, sr) * 0.78
    grit = biquad(wn * (w1 + w2) * (0.7 + 0.3 * np.sin(2.0 * math.pi * 22.0 * t)), "bp", 3400.0, 0.85, 0.0, sr) * 0.36
    return cloth + dirt_drag + grit


# ==============================================================================
# DOMAIN 7: 1977 CANVAS WEBBING & GEAR RATTLE FOLEY
# ==============================================================================


def gen_gear_rattle(kind: str, sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Authentic 1977 PAVN Chicom canvas chest-rig, canteen & K82 cloth gear foley."""
    cfg = {
        "step": (7761, 0.22, 0.65),
        "sprint": (7762, 0.28, 1.05),
        "stance": (7763, 0.38, 0.92),
        "vault": (7764, 0.46, 1.15),
    }
    seed, dur, intensity = cfg[kind]
    rng = make_rng(seed, variant)
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    v = 1.0 + variant * 0.06
    pn = pink_noise(n, rng, sr)
    wn = white_noise(n, rng)

    # Woven canvas pouch & K82 cotton cloth rub
    if kind == "step":
        env = np.exp(-((t - 0.085) / 0.048) ** 2)
        pouch_t, clink_t = [0.065], [0.092]
    elif kind == "sprint":
        env = np.exp(-((t - 0.075) / 0.045) ** 2) + 0.82 * np.exp(-((t - 0.185) / 0.052) ** 2)
        pouch_t, clink_t = [0.055, 0.165], [0.085, 0.195]
    elif kind == "stance":
        env = np.exp(-((t - 0.14) / 0.082) ** 2) + 0.72 * np.exp(-((t - 0.27) / 0.065) ** 2)
        pouch_t, clink_t = [0.11, 0.24], [0.18, 0.29]
    else:  # vault
        env = np.exp(-((t - 0.08) / 0.048) ** 2) * 1.2 + np.exp(-((t - 0.26) / 0.095) ** 2)
        pouch_t, clink_t = [0.04, 0.18, 0.32], [0.09, 0.24, 0.35]

    cloth = biquad((pn * 1.15 + wn * 0.48) * env, "bp", 1620.0 * v, 0.65, 0.0, sr) * (0.90 * intensity)
    # Canvas ammo pouch soft low-mid bounce
    pouches = np.zeros(n, dtype=np.float64)
    for st in pouch_t:
        add_modal_burst(pouches, st, 0.065, [(155.0 * v, 0.55 * intensity, 44.0), (340.0 * v, 0.30 * intensity, 68.0)], 0.38 * intensity, 95.0, rng, sr, attack_ms=2.0)
    # Subtle brass sling-swivel & aluminum canteen micro-clink
    metal = np.zeros(n, dtype=np.float64)
    for st in clink_t:
        add_modal_burst(metal, st + rng.uniform(0.0, 0.01), 0.045, [(2950.0 * v, 0.22 * intensity, 95.0), (5120.0 * v, 0.16 * intensity, 130.0)], 0.20 * intensity, 180.0, rng, sr, attack_ms=0.4)
    return cloth + biquad(pouches, "lp", 900.0, 0.707, 0.0, sr) + biquad(metal, "hp", 1800.0, 0.707, 0.0, sr) * 0.68


# ==============================================================================
# DOMAIN 8: WEAPON HANDLING, ADS, BIPOD, GRENADE & PER-WEAPON RELOADS
# ==============================================================================


def gen_weapon_equip(kind: str, sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Weapon equip foley: rifle, heavy (RPD/B41), pistol (K54)."""
    rng = make_rng({"rifle": 7821, "heavy": 7822, "pistol": 7823}[kind], variant)
    dur = {"rifle": 0.44, "heavy": 0.56, "pistol": 0.34}[kind]
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    pn = pink_noise(n, rng, sr)
    wn = white_noise(n, rng)
    buf = np.zeros(n, dtype=np.float64)

    if kind == "rifle":
        sling = biquad((pn + wn * 0.4) * np.exp(-((t - 0.11) / 0.065) ** 2), "bp", 1450.0, 0.7, 0.0, sr) * 0.78
        add_modal_burst(buf, 0.16, 0.08, [(260.0, 0.62, 38.0), (1450.0, 0.42, 74.0), (2880.0, 0.34, 96.0)], 0.42, 135.0, rng, sr)
        add_modal_burst(buf, 0.30, 0.075, [(1880.0, 0.52, 82.0), (3450.0, 0.42, 108.0)], 0.38, 165.0, rng, sr)
        return sling + buf
    elif kind == "heavy":
        hoist = biquad((pn * 1.3 + wn * 0.35) * np.exp(-((t - 0.16) / 0.095) ** 2), "bp", 980.0, 0.65, 0.0, sr) * 0.92
        add_modal_burst(buf, 0.22, 0.11, [(195.0, 0.85, 28.0), (760.0, 0.54, 48.0), (1920.0, 0.46, 74.0)], 0.52, 115.0, rng, sr)
        add_modal_burst(buf, 0.39, 0.09, [(1420.0, 0.56, 68.0), (2840.0, 0.48, 92.0), (4620.0, 0.28, 128.0)], 0.44, 150.0, rng, sr)
        return hoist + buf
    else:  # pistol leather draw
        draw = biquad((pn * 0.9 + wn * 0.7) * np.exp(-((t - 0.095) / 0.052) ** 2), "bp", 2250.0, 0.85, 0.0, sr) * 0.88
        add_modal_burst(buf, 0.18, 0.065, [(2450.0, 0.55, 92.0), (4650.0, 0.42, 122.0)], 0.42, 175.0, rng, sr)
        return draw + buf


def gen_weapon_ads(ads_in: bool, sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Subtle crisp ADS shoulder/cheek-weld raise (in) or relax (out)."""
    rng = make_rng(7824 if ads_in else 7825, variant)
    dur = 0.24 if ads_in else 0.22
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    pn = pink_noise(n, rng, sr)
    wn = white_noise(n, rng)
    buf = np.zeros(n, dtype=np.float64)

    cloth = biquad((pn * 1.1 + wn * 0.35) * np.exp(-((t - (0.085 if ads_in else 0.095)) / 0.048) ** 2), "bp", 1550.0 if ads_in else 1180.0, 0.7, 0.0, sr) * 0.82
    if ads_in:
        # Positive stock shoulder seat & subtle iron-sight focus click
        add_modal_burst(buf, 0.125, 0.060, [(240.0, 0.58, 46.0), (1680.0, 0.30, 92.0), (3450.0, 0.22, 125.0)], 0.32, 155.0, rng, sr)
    else:
        add_modal_burst(buf, 0.080, 0.055, [(195.0, 0.40, 52.0), (1250.0, 0.20, 105.0)], 0.24, 140.0, rng, sr)
    return cloth + buf


def gen_weapon_dry_fire(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Stark empty steel hammer/firing-pin CLICK inside empty chamber."""
    rng = make_rng(7826, variant)
    n = int(sr * 0.12)
    buf = np.zeros(n, dtype=np.float64)
    add_modal_burst(
        buf, 0.003, 0.065,
        [(1620.0, 0.78, 86.0), (3180.0, 0.85, 108.0), (5420.0, 0.62, 138.0), (7850.0, 0.34, 175.0)],
        0.78, 210.0, rng, sr, attack_ms=0.25,
    )
    return biquad(buf, "hp", 820.0, 0.707, 0.0, sr)


def gen_fire_selector(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Stamped-steel AK fire selector lever scrape & positive detent clack."""
    rng = make_rng(7809, variant)
    n = int(sr * 0.19)
    t = np.arange(n, dtype=np.float64) / float(sr)
    scrape = np.zeros(n, dtype=np.float64)
    mask = (t >= 0.002) & (t <= 0.028)
    u = np.clip((t - 0.002) / 0.026, 0.0, 1.0)
    scrape[mask] = white_noise(int(np.sum(mask)), rng) * np.sin(u[mask] * math.pi) * 0.48

    clack = np.zeros(n, dtype=np.float64)
    add_modal_burst(
        clack, 0.028, 0.095,
        [(1480.0, 0.78, 66.0), (2960.0, 0.72, 84.0), (4920.0, 0.56, 110.0), (7050.0, 0.30, 145.0)],
        0.76, 175.0, rng, sr, attack_ms=0.35,
    )
    add_modal_burst(clack, 0.056, 0.035, [(3440.0, 0.26, 128.0), (5480.0, 0.20, 165.0)], 0.20, 220.0, rng, sr)
    return biquad(scrape, "bp", 3600.0, 1.2, 0.0, sr) * 0.58 + biquad(clack, "hp", 950.0, 0.707, 0.0, sr) * 1.05


def gen_bipod_deploy(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Twin spring-loaded RPD steel bipod legs snapping open + lock latch clack."""
    rng = make_rng(7827, variant)
    n = int(sr * 0.42)
    buf = np.zeros(n, dtype=np.float64)
    # Release clip
    add_modal_burst(buf, 0.015, 0.055, [(2450.0, 0.55, 88.0), (4520.0, 0.40, 118.0)], 0.45, 165.0, rng, sr)
    # Twin steel legs swinging & snapping into lock (staggered 18ms apart)
    add_modal_burst(buf, 0.145, 0.11, [(640.0, 0.65, 36.0), (1780.0, 0.72, 54.0), (3420.0, 0.58, 78.0), (5850.0, 0.34, 108.0)], 0.55, 140.0, rng, sr)
    add_modal_burst(buf, 0.168, 0.11, [(710.0, 0.60, 38.0), (1920.0, 0.68, 56.0), (3680.0, 0.52, 82.0)], 0.48, 150.0, rng, sr)
    # Solid steel feet planting onto ground/sandbag
    add_modal_burst(buf, 0.305, 0.085, [(240.0, 0.72, 34.0), (1320.0, 0.42, 68.0)], 0.45, 115.0, rng, sr)
    return biquad(buf, "hp", 180.0, 0.707, 0.0, sr)


def gen_grenade_pin(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Sharp metallic F1 grenade cotter-pin pull scrape + ring snap + safety spoon spring PING."""
    rng = make_rng(7811, variant)
    n = int(sr * 0.38)
    t = np.arange(n, dtype=np.float64) / float(sr)
    scrape = np.zeros(n, dtype=np.float64)
    m = (t >= 0.010) & (t <= 0.076)
    u = np.clip((t - 0.010) / 0.066, 0.0, 1.0)
    scrape[m] = white_noise(int(np.sum(m)), rng) * np.sin(u[m] * math.pi) * (0.65 + 0.35 * np.sin(2.0 * math.pi * 65.0 * u[m])) * 0.68

    metal = np.zeros(n, dtype=np.float64)
    add_modal_burst(metal, 0.078, 0.085, [(3450.0, 0.65, 66.0), (5620.0, 0.50, 84.0), (7480.0, 0.34, 110.0)], 0.50, 175.0, rng, sr)
    add_modal_burst(metal, 0.205, 0.155, [(2820.0, 0.76, 25.0), (4940.0, 0.58, 35.0), (6850.0, 0.38, 50.0)], 0.38, 190.0, rng, sr)
    return biquad(scrape, "hp", 2400.0, 0.75, 0.0, sr) * 0.55 + biquad(metal, "hp", 1400.0, 0.707, 0.0, sr) * 1.05


def gen_grenade_throw(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Brisk overhand throw arm cloth whoosh & aerodynamic whip release."""
    rng = make_rng(7828, variant)
    n = int(sr * 0.32)
    t = np.arange(n, dtype=np.float64) / float(sr)
    pn = pink_noise(n, rng, sr)
    wn = white_noise(n, rng)
    env = np.exp(-((t - 0.11) / 0.055) ** 2)
    whoosh_lo = biquad(pn * env, "bp", 480.0, 0.72, 0.0, sr) * 1.25
    whoosh_hi = biquad(wn * np.exp(-((t - 0.13) / 0.042) ** 2), "bp", 1850.0, 0.85, 0.0, sr) * 0.78
    return whoosh_lo + whoosh_hi


def gen_reload_akm(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """AKM Multi-Stage Reload: paddle latch -> mag rock-out -> rock-and-lock fresh curved steel mag -> bolt rack!"""
    rng = make_rng(7709, variant)
    dur = 1.15 if sr <= BASE_SAMPLE_RATE else 1.25
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    buf = np.zeros(n, dtype=np.float64)
    slide = np.zeros(n, dtype=np.float64)

    # 1. Mag release paddle click & empty steel mag rock out (0.06 - 0.24s)
    add_modal_burst(buf, 0.06, 0.055, [(1680.0, 0.62, 82.0), (3240.0, 0.50, 108.0)], 0.45, 160.0, rng, sr)
    m1 = (t >= 0.11) & (t <= 0.22)
    slide[m1] += white_noise(int(np.sum(m1)), rng) * np.sin(np.linspace(0, math.pi, int(np.sum(m1)))) * 0.45
    # 2. Fresh steel mag front-lug hook & rock-and-lock CLICK-CLACK (0.44 - 0.58s)
    add_modal_burst(buf, 0.44, 0.065, [(980.0, 0.68, 56.0), (2180.0, 0.56, 84.0)], 0.48, 145.0, rng, sr)
    add_modal_burst(buf, 0.54, 0.090, [(340.0, 0.78, 38.0), (1540.0, 0.82, 68.0), (3080.0, 0.68, 92.0), (5120.0, 0.42, 125.0)], 0.65, 155.0, rng, sr)
    # 3. Iconic AKM charging handle pull back (0.78s) + heavy spring slam forward (0.94s)
    m2 = (t >= 0.75) & (t <= 0.87)
    slide[m2] += white_noise(int(np.sum(m2)), rng) * np.sin(np.linspace(0, math.pi, int(np.sum(m2)))) * 0.62
    add_modal_burst(buf, 0.78, 0.070, [(1420.0, 0.68, 72.0), (2760.0, 0.62, 92.0), (4520.0, 0.44, 124.0)], 0.52, 155.0, rng, sr)
    add_modal_burst(buf, 0.94, 0.110, [(360.0, 0.74, 42.0), (1860.0, 0.88, 64.0), (3420.0, 0.78, 86.0), (5460.0, 0.48, 118.0)], 0.72, 165.0, rng, sr)
    return biquad(buf, "hp", 180.0, 0.707, 0.0, sr) + biquad(slide, "bp", 2850.0, 1.0, 0.0, sr) * 0.75


def gen_reload_rpd(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """RPD Belt-Fed LMG Reload: top cover latch -> 100rd drum unlock/attach -> belt lay -> cover SLAM -> bolt rack!"""
    rng = make_rng(7814, variant)
    dur = 1.45 if sr <= BASE_SAMPLE_RATE else 1.65
    n = int(sr * dur)
    buf = np.zeros(n, dtype=np.float64)
    # 1. Top cover latch snap open (0.06s)
    add_modal_burst(buf, 0.06, 0.085, [(1280.0, 0.65, 62.0), (2680.0, 0.56, 86.0), (4420.0, 0.36, 118.0)], 0.55, 145.0, rng, sr)
    # 2. Heavy 100-round steel drum hook & seat clunk (0.34s)
    add_modal_burst(buf, 0.34, 0.14, [(210.0, 0.88, 28.0), (620.0, 0.65, 42.0), (1480.0, 0.52, 66.0)], 0.58, 115.0, rng, sr)
    # 3. Metallic 7.62mm ammo belt links clattering onto steel feed tray (0.58 - 0.80s)
    for st, amp in ((0.58, 0.48), (0.64, 0.55), (0.70, 0.50), (0.76, 0.42)):
        add_modal_burst(buf, st, 0.055, [(2350.0, amp, 78.0), (4120.0, amp * 0.82, 102.0), (6180.0, amp * 0.50, 138.0)], amp * 0.55, 165.0, rng, sr)
    # 4. Heavy stamped-steel top cover SLAM shut (0.94s)
    add_modal_burst(buf, 0.94, 0.14, [(240.0, 0.92, 32.0), (1380.0, 0.84, 58.0), (2720.0, 0.72, 82.0), (4580.0, 0.46, 115.0)], 0.82, 130.0, rng, sr)
    # 5. Heavy charging handle rack back & lock (1.20s, 1.32s)
    add_modal_burst(buf, 1.18, 0.075, [(1260.0, 0.72, 68.0), (2540.0, 0.62, 88.0)], 0.56, 145.0, rng, sr)
    add_modal_burst(buf, 1.31, 0.10, [(320.0, 0.70, 38.0), (1680.0, 0.78, 66.0), (3240.0, 0.64, 90.0)], 0.62, 155.0, rng, sr)
    return biquad(buf, "hp", 140.0, 0.707, 0.0, sr)


def gen_reload_k54(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """K54 (TT-33) Pistol Reload: mag release click -> steel mag slide out -> positive mag slap -> slide rack snap!"""
    rng = make_rng(7815, variant)
    dur = 0.95 if sr <= BASE_SAMPLE_RATE else 1.05
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    buf = np.zeros(n, dtype=np.float64)
    slide = np.zeros(n, dtype=np.float64)

    add_modal_burst(buf, 0.05, 0.045, [(2680.0, 0.58, 108.0), (4950.0, 0.44, 138.0)], 0.42, 185.0, rng, sr)
    m1 = (t >= 0.10) & (t <= 0.21)
    slide[m1] += white_noise(int(np.sum(m1)), rng) * np.sin(np.linspace(0, math.pi, int(np.sum(m1)))) * 0.44
    m2 = (t >= 0.36) & (t <= 0.46)
    slide[m2] += white_noise(int(np.sum(m2)), rng) * np.sin(np.linspace(0, math.pi, int(np.sum(m2)))) * 0.48
    # Positive magazine baseplate slap home (0.47s)
    add_modal_burst(buf, 0.47, 0.085, [(380.0, 0.78, 44.0), (2180.0, 0.74, 86.0), (4120.0, 0.56, 114.0)], 0.65, 165.0, rng, sr)
    # Sharp steel slide pull & release snap (0.68s, 0.78s)
    add_modal_burst(buf, 0.68, 0.055, [(2840.0, 0.68, 96.0), (5280.0, 0.54, 128.0)], 0.48, 185.0, rng, sr)
    add_modal_burst(buf, 0.78, 0.085, [(2420.0, 0.82, 82.0), (4680.0, 0.68, 112.0), (6920.0, 0.42, 145.0)], 0.68, 185.0, rng, sr)
    return biquad(buf, "hp", 260.0, 0.707, 0.0, sr) + biquad(slide, "bp", 3600.0, 1.1, 0.0, sr) * 0.68


def gen_reload_m79(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """M79 Break-Action Reload: hinge crack -> spent 40mm shell eject -> fresh round hollow drop -> snap shut."""
    rng = make_rng(7812, variant)
    dur = 1.08
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    buf = np.zeros(n, dtype=np.float64)
    slide = np.zeros(n, dtype=np.float64)

    add_modal_burst(buf, 0.04, 0.075, [(1420.0, 0.58, 76.0), (2680.0, 0.50, 94.0), (4150.0, 0.32, 125.0)], 0.48, 130.0, rng, sr)
    add_modal_burst(buf, 0.095, 0.090, [(340.0, 0.55, 34.0), (780.0, 0.38, 48.0)], 0.36, 85.0, rng, sr)
    m1 = (t >= 0.24) & (t <= 0.36)
    slide[m1] += white_noise(int(np.sum(m1)), rng) * np.sin(np.linspace(0, math.pi, int(np.sum(m1)))) * 0.44
    add_modal_burst(buf, 0.34, 0.080, [(1880.0, 0.44, 48.0), (3420.0, 0.35, 68.0), (5450.0, 0.22, 92.0)], 0.24, 160.0, rng, sr)
    m2 = (t >= 0.51) & (t <= 0.60)
    slide[m2] += white_noise(int(np.sum(m2)), rng) * np.sin(np.linspace(0, math.pi, int(np.sum(m2)))) * 0.38
    add_modal_burst(buf, 0.58, 0.130, [(188.0, 0.88, 22.0), (392.0, 0.54, 32.0), (760.0, 0.30, 48.0)], 0.32, 95.0, rng, sr)
    add_modal_burst(buf, 0.83, 0.140, [(265.0, 0.76, 30.0), (1560.0, 0.72, 64.0), (2980.0, 0.62, 86.0), (4720.0, 0.38, 118.0)], 0.68, 125.0, rng, sr)
    return buf + biquad(slide, "bp", 2400.0, 1.1, 0.0, sr) * 0.75


def gen_reload_b41(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """B41 (RPG-7) Reload: PG-7 fin clink -> deep hollow steel tube slide -> locking notch clunk -> hammer cock."""
    rng = make_rng(7813, variant)
    dur = 1.08
    n = int(sr * dur)
    buf = np.zeros(n, dtype=np.float64)
    tube = np.zeros(n, dtype=np.float64)

    add_modal_burst(buf, 0.05, 0.085, [(1650.0, 0.50, 52.0), (3140.0, 0.44, 74.0), (4920.0, 0.26, 105.0)], 0.36, 150.0, rng, sr)
    i0, i1 = int(0.17 * sr), int(0.61 * sr)
    span = max(1, i1 - i0)
    u = np.linspace(0.0, 1.0, span, endpoint=False)
    env = np.maximum(0.0, np.sin(u * math.pi)) ** 0.65
    f_tube = 460.0 - 210.0 * u
    ph = 2.0 * math.pi * np.cumsum(f_tube) / float(sr)
    tube[i0:i1] = (white_noise(span, rng) * 0.55 + np.sin(ph) * 0.42) * env
    add_modal_burst(buf, 0.67, 0.140, [(210.0, 0.88, 24.0), (540.0, 0.50, 36.0), (1920.0, 0.66, 68.0), (3480.0, 0.48, 92.0)], 0.60, 120.0, rng, sr)
    add_modal_burst(buf, 0.87, 0.085, [(2450.0, 0.68, 82.0), (4320.0, 0.54, 108.0), (6200.0, 0.30, 140.0)], 0.46, 175.0, rng, sr)
    return buf + biquad(tube, "bp", 950.0, 0.9, 0.0, sr) * 0.75 + biquad(tube, "bp", 2850.0, 1.4, 0.0, sr) * 0.34


# ==============================================================================
# DOMAIN 9: FORMANT HUMAN BREATHING, INJURY IMPACTS, GASP & BANDAGE
# ==============================================================================


def _vocal_breath_segment(
    n: int,
    rng: np.random.Generator,
    sr: int,
    env: np.ndarray,
    formants: tuple[tuple[float, float, float], ...],
    glottal_hz: float = 0.0,
    glottal_amp: float = 0.0,
) -> np.ndarray:
    """Physically motivated vocal-tract filtered breath sound (oral/pharyngeal formants)."""
    src = pink_noise(n, rng, sr) * 0.85 + white_noise(n, rng) * 0.45
    if glottal_hz > 0.0 and glottal_amp > 0.0:
        t = np.arange(n, dtype=np.float64) / float(sr)
        # Soft breathy vocal-fold ripple
        glottal = (np.sin(2.0 * math.pi * glottal_hz * t) + 0.45 * np.sin(4.0 * math.pi * glottal_hz * t)) * glottal_amp
        src = src + glottal
    shaped = np.zeros(n, dtype=np.float64)
    for fc, q, gain in formants:
        shaped += biquad(src * env, "bp", fc, q, 0.0, sr) * gain
    return shaped


def gen_breath_heavy(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Organic human heavy panting/breathing cycle (inhale + short pause + forceful exhale)."""
    rng = make_rng(7831, variant)
    dur = 1.35 if sr <= BASE_SAMPLE_RATE else 1.50
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    u = t / dur

    # Inhale (0.04 - 0.44): tighter brighter open-mouth rush
    inh_u = np.clip((u - 0.03) / 0.40, 0.0, 1.0)
    inh_env = np.where((u >= 0.03) & (u <= 0.43), np.maximum(0.0, np.sin(inh_u * math.pi)) ** 1.15, 0.0)
    inhale = _vocal_breath_segment(
        n, rng, sr, inh_env,
        ((620.0, 2.2, 0.95), (1580.0, 2.6, 0.82), (2950.0, 2.2, 0.55)),
        glottal_hz=152.0, glottal_amp=0.06,
    )
    # Exhale (0.50 - 0.95): warmer deeper forceful pant with subtle throat sigh
    exh_u = np.clip((u - 0.49) / 0.47, 0.0, 1.0)
    exh_env = np.where((u >= 0.49) & (u <= 0.96), np.maximum(0.0, np.sin(exh_u * math.pi)) ** 0.95, 0.0)
    exhale = _vocal_breath_segment(
        n, rng, sr, exh_env,
        ((460.0, 2.0, 1.15), (1240.0, 2.5, 0.88), (2420.0, 2.2, 0.46)),
        glottal_hz=128.0, glottal_amp=0.11,
    )
    out = inhale * 0.92 + exhale * 1.12
    return biquad(biquad(out, "hp", 180.0, 0.707, 0.0, sr), "lp", 4800.0, 0.707, 0.0, sr)


def gen_breath_exhale(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Steady controlled tactical exhale (ADS aim focus)."""
    rng = make_rng(7832, variant)
    dur = 0.65
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    u = t / dur
    env = np.sin(np.clip(u, 0.0, 1.0) * math.pi) ** 1.1 * np.exp(-u * 0.85)
    out = _vocal_breath_segment(
        n, rng, sr, env,
        ((420.0, 2.1, 1.05), (1180.0, 2.6, 0.80), (2350.0, 2.4, 0.42)),
        glottal_hz=122.0, glottal_amp=0.07,
    )
    return biquad(biquad(out, "hp", 170.0, 0.707, 0.0, sr), "lp", 4200.0, 0.707, 0.0, sr)


def gen_player_hurt(heavy: bool, sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Visceral player hit impact thump + tight suppressed breath grunt/gasp."""
    rng = make_rng(7834 if heavy else 7833, variant)
    dur = 0.42 if heavy else 0.28
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    v = 1.0 + variant * 0.07
    pn = pink_noise(n, rng, sr)

    # Impact chest/armor punch
    f_hit = ((125.0 if heavy else 160.0) * v) * np.exp(-t * (22.0 if heavy else 34.0)) + (42.0 if heavy else 64.0)
    ph = 2.0 * math.pi * np.cumsum(f_hit) / float(sr)
    punch = (np.sin(ph) * (1.55 if heavy else 1.15) + pn * 0.85) * np.minimum(1.0, t / 0.002) * np.exp(-t * (15.0 if heavy else 26.0))
    punch = biquad(punch, "lp", 620.0 if heavy else 950.0, 0.75, 0.0, sr)

    # Tight vocal grunt/gasp (formant-filtered male chest grunt 115-135 Hz)
    g_start = 0.018
    g_dur = 0.28 if heavy else 0.16
    g_u = np.clip((t - g_start) / g_dur, 0.0, 1.0)
    g_env = np.where((t >= g_start) & (t <= g_start + g_dur), np.maximum(0.0, np.sin(g_u * math.pi)) ** 0.8, 0.0)
    grunt_f = (118.0 if heavy else 136.0) * v * (1.0 - 0.22 * np.clip((t - g_start) / g_dur, 0.0, 1.0))
    g_ph = 2.0 * math.pi * np.cumsum(grunt_f) / float(sr)
    # Pulse-rich glottal waveform shaped through throat formants
    glottal = (np.sin(g_ph) + 0.65 * np.sin(2.0 * g_ph) + 0.40 * np.sin(3.0 * g_ph) + 0.22 * np.sin(4.0 * g_ph)) * 0.55
    voice = (
        biquad((glottal + pn * 0.65) * g_env, "bp", 540.0 * v, 2.2, 0.0, sr) * 1.10
        + biquad((glottal * 0.6 + pn * 0.85) * g_env, "bp", 1320.0 * v, 2.4, 0.0, sr) * 0.75
    )
    return punch * 1.15 + voice * (0.95 if heavy else 0.85)


def gen_player_downed_gasp(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Collapsing body thud into jungle earth + strained ragged breath gasp."""
    rng = make_rng(7835, variant)
    dur = 0.72
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    pn = pink_noise(n, rng, sr)

    # Heavy body hit into dirt at 0.02s
    f = 92.0 * np.exp(-t * 14.0) + 34.0
    ph = 2.0 * math.pi * np.cumsum(f) / float(sr)
    fall = biquad((np.sin(ph) * 1.45 + pn * 1.25) * np.minimum(1.0, t / 0.005) * np.exp(-t * 11.5), "lp", 520.0, 0.75, 0.0, sr)
    # Ragged breathless gasp (0.14 - 0.64s)
    gd_u = np.clip((t - 0.14) / 0.52, 0.0, 1.0)
    g_env = np.where((t >= 0.14) & (t <= 0.66), np.maximum(0.0, np.sin(gd_u * math.pi)) ** 1.1, 0.0)
    gasp = _vocal_breath_segment(
        n, rng, sr, g_env,
        ((520.0, 2.4, 1.15), (1380.0, 2.8, 0.90), (2620.0, 2.4, 0.52)),
        glottal_hz=112.0, glottal_amp=0.22,
    )
    return fall * 1.10 + gasp * 1.05


def gen_bandage(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Woven cotton field-dressing wrapping strokes + crisp gauze tape tear."""
    rng = make_rng(7810, variant)
    dur = 0.68
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    pn = pink_noise(n, rng, sr)
    wn = white_noise(n, rng)

    w1 = np.exp(-((t - 0.12) / 0.072) ** 2) * 0.95
    w2 = np.exp(-((t - 0.34) / 0.076) ** 2) * 0.88
    weave = 0.78 + 0.22 * np.sin(2.0 * math.pi * 26.0 * t)
    wrap = biquad((pn * 0.98 + wn * 0.42) * (w1 + w2) * weave, "bp", 1550.0, 0.65, 0.0, sr)

    tear = np.zeros(n, dtype=np.float64)
    m = (t >= 0.47) & (t <= 0.63)
    u = (t[m] - 0.47) / 0.16
    rip_grain = 0.55 + 0.45 * np.abs(np.sin(2.0 * math.pi * (42.0 + 38.0 * u) * u))
    tear[m] = wn[m] * (np.maximum(0.0, np.sin(u * math.pi)) ** 0.75) * rip_grain * 1.32
    return wrap * 0.96 + biquad(tear, "bp", 3350.0, 0.85, 0.0, sr) * 0.90


# ==============================================================================
# DOMAIN 10: LAYERED TROPICAL JUNGLE AMBIENCE, INSECTS, BIRDS & BAMBOO
# ==============================================================================


def gen_amb_jungle_border(sr: int = BASE_SAMPLE_RATE, stereo: bool = False) -> np.ndarray:
    """Seamless tropical canopy wind, rustling dipterocarp leaves & humid border air bed."""
    dur = 3.6 if sr <= BASE_SAMPLE_RATE else 12.0
    xf = 0.6 if sr <= BASE_SAMPLE_RATE else 1.4
    n_raw = int(sr * (dur + xf))

    def _build(seed: int, phase_off: float) -> np.ndarray:
        rng = make_rng(seed, 0)
        t = np.arange(n_raw, dtype=np.float64) / float(sr)
        pn = pink_noise(n_raw, rng, sr)
        bn = brown_noise(n_raw, rng, sr)
        wn = white_noise(n_raw, rng)

        swell = 0.72 + 0.28 * np.sin(2.0 * math.pi * (t / dur) + phase_off)
        gust = 0.80 + 0.20 * np.sin(2.0 * math.pi * (2.0 * t / dur) + phase_off * 1.7)
        wind = biquad(pn * swell, "lp", 420.0, 0.707, 0.0, sr) * 0.85
        leaves = biquad((pn * 0.7 + wn * 0.5) * gust, "bp", 2450.0, 0.60, 0.0, sr) * 0.34
        air_lo = biquad(bn, "lp", 130.0, 0.707, 0.0, sr) * 0.42
        return make_seamless_loop(wind + leaves + air_lo, xf, sr)

    if stereo:
        return np.stack([_build(7713, 0.0), _build(7714, 1.85)], axis=1)
    return _build(7713, 0.0)


def gen_amb_jungle_insects(sr: int = BASE_SAMPLE_RATE, stereo: bool = False) -> np.ndarray:
    """Seamless Southeast Asian cicada chorus, rhythmic night crickets & distant tree frogs."""
    dur = 3.6 if sr <= BASE_SAMPLE_RATE else 12.0
    xf = 0.6 if sr <= BASE_SAMPLE_RATE else 1.4
    n_raw = int(sr * (dur + xf))

    def _build(seed: int, pan_bias: float) -> np.ndarray:
        rng = make_rng(seed, 0)
        t = np.arange(n_raw, dtype=np.float64) / float(sr)
        wn = white_noise(n_raw, rng)
        out = np.zeros(n_raw, dtype=np.float64)

        # 1. Tropical cicada chorus (shimmering 4.2 - 6.8 kHz AM-modulated buzz swells)
        cic_swell = 0.55 + 0.45 * np.sin(2.0 * math.pi * (t / dur) + pan_bias)
        cic_mod = 0.58 + 0.42 * np.sin(2.0 * math.pi * (14.5 + pan_bias * 2.0) * t)
        cic_carrier = (
            np.sin(2.0 * math.pi * (4320.0 + pan_bias * 180.0) * t) * 0.55
            + np.sin(2.0 * math.pi * (5680.0 - pan_bias * 140.0) * t) * 0.42
            + biquad(wn, "bp", 5100.0, 2.2, 0.0, sr) * 0.65
        )
        out += cic_carrier * cic_mod * cic_swell * 0.36

        # 2. Rhythmic tropical night crickets (short chirping trills at 3.85 kHz)
        cricket_period = 0.68 + pan_bias * 0.11
        phase_c = (t % cricket_period) / cricket_period
        chirp_win = np.where(phase_c < 0.24, np.sin((phase_c / 0.24) * math.pi), 0.0)
        pulse3 = np.maximum(0.0, np.sin(2.0 * math.pi * 24.0 * t)) ** 2
        out += np.sin(2.0 * math.pi * (3860.0 + pan_bias * 120.0) * t) * chirp_win * pulse3 * 0.28

        # 3. Subtle distant jungle tree-frog croaks (localized short resonant 640-920 Hz calls)
        frog_count = 3 if sr <= BASE_SAMPLE_RATE else 9
        for _ in range(frog_count):
            st = rng.uniform(0.3, dur + xf - 0.5)
            f0 = rng.uniform(620.0, 960.0)
            for rep in range(2):
                add_modal_burst(out, st + rep * 0.14, 0.09, [(f0, 0.18, 28.0), (f0 * 1.48, 0.10, 38.0)], 0.04, 80.0, rng, sr, attack_ms=8.0)

        out = biquad(out, "hp", 420.0, 0.707, 0.0, sr)
        return make_seamless_loop(out, xf, sr)

    if stereo:
        return np.stack([_build(7715, -0.55), _build(7716, +0.65)], axis=1)
    return _build(7715, 0.0)


def gen_bird_call(kind: int, sr: int = BASE_SAMPLE_RATE) -> np.ndarray:
    """Southeast Asian tropical jungle bird calls (1=koel/thrush, 2=drongo, 3=forest dove/hornbill)."""
    rng = make_rng(7840 + kind, 0)
    dur = {1: 0.85, 2: 0.75, 3: 1.05}[kind]
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    out = np.zeros(n, dtype=np.float64)

    if kind == 1:
        # Asian Koel / Jungle Thrush melodic descending double-phrase
        for st, f_start, f_end, length in ((0.05, 2480.0, 1760.0, 0.26), (0.38, 2720.0, 1890.0, 0.34)):
            m = (t >= st) & (t < st + length)
            u = (t[m] - st) / length
            f = f_start + (f_end - f_start) * (u ** 0.8) + 65.0 * np.sin(2.0 * math.pi * 16.0 * u)
            ph = 2.0 * math.pi * np.cumsum(f) / float(sr)
            env = np.sin(u * math.pi) ** 0.75
            out[m] += (np.sin(ph) * 0.82 + np.sin(ph * 2.0) * 0.18) * env
    elif kind == 2:
        # Sharp bright 3-note tropical drongo chirp
        for st, f_start, f_end, length in ((0.04, 3150.0, 4280.0, 0.11), (0.20, 3980.0, 2760.0, 0.15), (0.42, 3420.0, 4450.0, 0.16)):
            m = (t >= st) & (t < st + length)
            u = (t[m] - st) / length
            f = f_start + (f_end - f_start) * u
            ph = 2.0 * math.pi * np.cumsum(f) / float(sr)
            out[m] += (np.sin(ph) * 0.85 + np.sin(ph * 2.0) * 0.15) * (np.sin(u * math.pi) ** 0.65)
    else:
        # Hollow forest dove / distant hornbill resonant cooing call
        for st, f0, length in ((0.06, 680.0, 0.24), (0.36, 720.0, 0.14), (0.56, 640.0, 0.34)):
            m = (t >= st) & (t < st + length)
            u = (t[m] - st) / length
            f = f0 * (1.0 - 0.10 * u + 0.03 * np.sin(2.0 * math.pi * 11.0 * u))
            ph = 2.0 * math.pi * np.cumsum(f) / float(sr)
            out[m] += (np.sin(ph) * 0.90 + np.sin(ph * 2.0) * 0.12) * (np.sin(u * math.pi) ** 0.85)

    return outdoor_slapback(out, [(58.0, 0.32, 2800.0), (138.0, 0.20, 1750.0), (245.0, 0.11, 1050.0)], sr)


def gen_bamboo_creak(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Wind-bent bamboo culm friction groan & hollow woody knock."""
    rng = make_rng(7845, variant)
    dur = 0.95
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    u = t / dur
    # Stick-slip bamboo friction pulse train (irregular creak bursts)
    rate = 22.0 + 38.0 * np.sin(u * math.pi) ** 2 + 12.0 * np.sin(2.0 * math.pi * 3.7 * t)
    ph = np.cumsum(rate) / float(sr)
    impulses = (np.maximum(0.0, np.sin(2.0 * math.pi * ph)) ** 10) * np.sin(u * math.pi)
    creak = (
        biquad(impulses, "bp", 310.0, 5.5, 0.0, sr) * 1.4
        + biquad(impulses, "bp", 740.0, 6.0, 0.0, sr) * 1.1
        + biquad(impulses, "bp", 1580.0, 5.0, 0.0, sr) * 0.65
    )
    knock = np.zeros(n, dtype=np.float64)
    add_modal_burst(knock, 0.62, 0.12, [(380.0, 0.55, 28.0), (890.0, 0.34, 44.0)], 0.22, 95.0, rng, sr)
    return biquad(creak + knock * 0.72, "hp", 160.0, 0.707, 0.0, sr)


def gen_foliage_rustle(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Soft tropical brush & elephant-grass rustling + dry leaf micro-crackles."""
    rng = make_rng(7807, variant)
    dur = 0.46
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    pn = pink_noise(n, rng, sr)
    wn = white_noise(n, rng)
    w1 = np.exp(-((t - 0.12) / 0.075) ** 2) * 0.95
    w2 = np.exp(-((t - 0.28) / 0.095) ** 2) * 0.78
    mod = 0.75 + 0.25 * np.sin(2.0 * math.pi * 19.0 * t)
    swish = (pn * 0.90 + wn * 0.55) * (w1 + w2) * mod
    crackle = np.zeros(n, dtype=np.float64)
    for st in (0.06, 0.11, 0.16, 0.23, 0.29, 0.34, 0.39):
        add_modal_burst(crackle, st, 0.016, [], rng.uniform(0.22, 0.40), 210.0, rng, sr)
    return biquad(swish, "bp", 2350.0, 0.62, 0.0, sr) * 0.98 + biquad(crackle, "hp", 2800.0, 0.8, 0.0, sr) * 0.46


# ==============================================================================
# DOMAIN 11: TROPICAL MONSOON RAIN & ROLLING THUNDER
# ==============================================================================


def gen_amb_weather_rain(heavy: bool, sr: int = BASE_SAMPLE_RATE, stereo: bool = False) -> np.ndarray:
    """Seamless tropical monsoon rain on jungle canopy (heavy downpour or light drizzle)."""
    if sr <= BASE_SAMPLE_RATE:
        dur, xf = 3.5, 0.55
    else:
        dur, xf = (12.0, 1.4) if heavy else (10.0, 1.2)
    n_raw = int(sr * (dur + xf))

    def _build(seed: int, phase_off: float) -> np.ndarray:
        rng = make_rng(seed, 0)
        t = np.arange(n_raw, dtype=np.float64) / float(sr)
        pn = pink_noise(n_raw, rng, sr)
        wn = white_noise(n_raw, rng)
        bn = brown_noise(n_raw, rng, sr)

        gust = 0.86 + 0.14 * np.sin(2.0 * math.pi * (t / dur) + phase_off)
        if heavy:
            # Dense monsoon sheet rain on leaves + ground hiss + wind wash
            wash = biquad(pn * gust, "bp", 1250.0, 0.45, 0.0, sr) * 1.05
            sizzle = biquad(wn * gust, "bp", 4800.0, 0.55, 0.0, sr) * 0.72
            rumble = biquad(bn * gust, "lp", 260.0, 0.707, 0.0, sr) * 0.48
            bed = wash + sizzle + rumble
            drop_rate = 42 if sr <= BASE_SAMPLE_RATE else 135
        else:
            wash = biquad(pn * gust, "bp", 1850.0, 0.55, 0.0, sr) * 0.68
            sizzle = biquad(wn * gust, "bp", 5400.0, 0.65, 0.0, sr) * 0.42
            bed = wash + sizzle
            drop_rate = 24 if sr <= BASE_SAMPLE_RATE else 78

        # Distinct close raindrops tapping on broad dipterocarp & palm leaves
        drops = np.zeros(n_raw, dtype=np.float64)
        for _ in range(drop_rate):
            st = rng.uniform(0.02, dur + xf - 0.08)
            f0 = rng.uniform(950.0, 3400.0)
            amp = rng.uniform(0.14, 0.42) * (1.15 if heavy else 0.95)
            add_modal_burst(drops, st, 0.028, [(f0, amp * 0.42, 140.0)], amp * 0.85, 190.0, rng, sr, attack_ms=0.5)

        out = bed + biquad(drops, "bp", 2400.0, 0.65, 0.0, sr) * 0.65
        return make_seamless_loop(out, xf, sr)

    base_seed = 7771 if heavy else 7773
    if stereo:
        return np.stack([_build(base_seed, 0.0), _build(base_seed + 1, 2.1)], axis=1)
    return _build(base_seed, 0.0)


def gen_thunder(close: bool, sr: int = BASE_SAMPLE_RATE, variant: int = 0, stereo: bool = False) -> np.ndarray:
    """Close lightning whip-crack + rolling valley thunder, or deep brooding distant thunder roll."""
    seed = 7775 if close else 7777
    dur = (2.1 if close else 2.2) if sr <= BASE_SAMPLE_RATE else (3.6 if close else 3.8)
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)

    def _build(ch_rng: np.random.Generator, shift: float) -> np.ndarray:
        wn = white_noise(n, ch_rng)
        pn = pink_noise(n, ch_rng, sr)
        bn = brown_noise(n, ch_rng, sr)

        if close:
            # Violent tearing lightning whip-crack (0 - 180 ms)
            crack_env = np.minimum(1.0, t / 0.0012) * (np.exp(-t * 22.0) * 1.45 + np.exp(-t * 6.5) * 0.65)
            crack = biquad(wn * crack_env, "bp", 2150.0, 0.55, 0.0, sr) * 1.35
            # Secondary snap bursts along lightning channel
            snaps = np.zeros(n, dtype=np.float64)
            for st, amp in ((0.032, 0.85), (0.095, 0.62), (0.195, 0.45)):
                tt = max(0.002, st + shift + ch_rng.uniform(-0.01, 0.01))
                snaps += biquad(wn * np.exp(-((t - tt) / 0.018) ** 2), "bp", 1600.0, 0.65, 0.0, sr) * amp
            # Rolling atmospheric rumble with surging hill reflections
            surge = (
                1.0
                + 0.45 * np.exp(-((t - 0.55) / 0.24) ** 2)
                + 0.38 * np.exp(-((t - 1.25) / 0.38) ** 2)
                + 0.28 * np.exp(-((t - 2.15) / 0.52) ** 2)
            )
            rumble_env = np.minimum(1.0, t / 0.015) * np.exp(-t * (1.05 if sr <= BASE_SAMPLE_RATE else 0.68)) * surge
            rumble = biquad((bn * 1.85 + pn * 0.95) * rumble_env, "lp", 340.0, 0.707, 0.0, sr)
            sub = biquad(bn * rumble_env, "lp", 95.0, 0.707, 0.0, sr) * 1.15
            return crack + snaps + rumble * 1.25 + sub
        else:
            # Deep brooding far-off monsoon thunder rolling across border clouds
            surge = (
                0.70 * np.exp(-((t - 0.35 - shift) / 0.28) ** 2)
                + 1.00 * np.exp(-((t - 0.95 + shift) / 0.42) ** 2)
                + 0.72 * np.exp(-((t - 1.75 - shift) / 0.55) ** 2)
                + 0.42 * np.exp(-((t - 2.65 + shift) / 0.65) ** 2)
            )
            env = np.minimum(1.0, t / 0.14) * np.exp(-t * (0.65 if sr <= BASE_SAMPLE_RATE else 0.42)) * (0.35 + surge)
            roll = biquad((bn * 1.9 + pn * 0.65) * env, "lp", 240.0, 0.707, 0.0, sr)
            mid_roll = biquad(pn * env, "bp", 190.0, 0.75, 0.0, sr) * 0.65
            return roll * 1.35 + mid_roll

    if stereo:
        return np.stack([
            _build(make_rng(seed + 11, variant), -0.025),
            _build(make_rng(seed + 22, variant), +0.028),
        ], axis=1)
    return _build(make_rng(seed, variant), 0.0)


# ==============================================================================
# DOMAIN 12: DISTANT WAR SOUNDSCAPE, HORIZON ARTILLERY & SKIRMISHES
# ==============================================================================


def gen_distant_artillery(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Air-absorbed distant 105mm/122mm battery salvo boom + long horizon valley roll."""
    rng = make_rng(7781, variant)
    dur = 1.40 if sr <= BASE_SAMPLE_RATE else 2.15
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    bn = brown_noise(n, rng, sr)
    pn = pink_noise(n, rng, sr)

    # Double-salvo distant boom (heavy air absorption < 380 Hz)
    out = np.zeros(n, dtype=np.float64)
    shots = [(0.04, 1.00)] + ([(0.42 + variant * 0.08, 0.78)] if variant >= 0 else [])
    for st, amp in shots:
        dt = np.maximum(0.0, t - st)
        m = t >= st
        f = 58.0 * np.exp(-dt * 4.5) + 28.0
        ph = 2.0 * math.pi * np.cumsum(f) / float(sr)
        env = np.minimum(1.0, dt / 0.025) * np.exp(-dt * 2.1) * m
        boom = (np.sin(ph) * 0.95 + bn * 1.55 + pn * 0.65) * env * amp
        out += boom
    out = biquad(out, "lp", 360.0, 0.707, 0.0, sr)
    return outdoor_slapback(out, [(185.0, 0.38, 240.0), (410.0, 0.24, 175.0)], sr)


def gen_distant_mg_burst(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Authentic 6-round distant RPD/DShK burst heavily air-absorbed through 300m of jungle."""
    rng = make_rng(7782, variant)
    dur = 1.05 if sr <= BASE_SAMPLE_RATE else 1.45
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    pn = pink_noise(n, rng, sr)
    wn = white_noise(n, rng)
    out = np.zeros(n, dtype=np.float64)

    n_rounds = 6 if variant == 0 else 8
    cadence = 0.098 if variant == 0 else 0.088
    for r in range(n_rounds):
        st = 0.03 + r * cadence + rng.uniform(-0.005, 0.005)
        dt = np.maximum(0.0, t - st)
        m = t >= st
        pop = (pn * 1.35 + wn * 0.55) * np.minimum(1.0, dt / 0.004) * np.exp(-dt * 28.0) * m
        out += pop * rng.uniform(0.85, 1.05)

    out = biquad(out, "bp", 680.0, 0.55, 0.0, sr) + biquad(out, "lp", 1150.0, 0.707, 0.0, sr) * 0.65
    return outdoor_slapback(out, [(75.0, 0.32, 820.0), (185.0, 0.22, 520.0), (340.0, 0.14, 340.0)], sr)


def gen_distant_rifle_skirmish(sr: int = BASE_SAMPLE_RATE, variant: int = 0) -> np.ndarray:
    """Staggered distant exchange of AKM & semi-auto rifle pops across the horizon treeline."""
    rng = make_rng(7783, variant)
    dur = 1.25 if sr <= BASE_SAMPLE_RATE else 1.85
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    pn = pink_noise(n, rng, sr)
    wn = white_noise(n, rng)
    out = np.zeros(n, dtype=np.float64)

    times = [0.04, 0.14, 0.23, 0.48, 0.58, 0.79, 0.90, 0.99]
    for st in times:
        if st >= dur - 0.18:
            continue
        dt = np.maximum(0.0, t - st)
        m = t >= st
        fc = rng.uniform(750.0, 1450.0)
        amp = rng.uniform(0.65, 1.05)
        pop = biquad((pn + wn * 0.6) * np.minimum(1.0, dt / 0.003) * np.exp(-dt * 34.0) * m, "bp", fc, 0.7, 0.0, sr)
        out += pop * amp

    return outdoor_slapback(out, [(88.0, 0.34, 920.0), (210.0, 0.22, 560.0), (370.0, 0.12, 340.0)], sr)


def gen_amb_distant_war(sr: int = BASE_SAMPLE_RATE, stereo: bool = False) -> np.ndarray:
    """Seamless distant war horizon bed: smoky rumble, muffled artillery & faint scattered gunfire."""
    dur = 4.0 if sr <= BASE_SAMPLE_RATE else 14.0
    xf = 0.65 if sr <= BASE_SAMPLE_RATE else 1.6
    n_raw = int(sr * (dur + xf))

    def _build(seed: int, ch_idx: int) -> np.ndarray:
        rng = make_rng(seed, ch_idx)
        t = np.arange(n_raw, dtype=np.float64) / float(sr)
        bn = brown_noise(n_raw, rng, sr)
        pn = pink_noise(n_raw, rng, sr)

        # Low brooding distant battle-line rumble
        swell = 0.76 + 0.24 * np.sin(2.0 * math.pi * (t / dur) + ch_idx * 1.9)
        bed = biquad(bn * swell, "lp", 185.0, 0.707, 0.0, sr) * 0.85 + biquad(pn * swell, "bp", 380.0, 0.6, 0.0, sr) * 0.22
        out = bed

        # Scattered far-off muffled artillery thuds
        art_times = [0.6, 2.3] if sr <= BASE_SAMPLE_RATE else ([1.1, 4.8, 8.9, 12.2] if ch_idx == 0 else [2.4, 6.3, 10.6, 13.4])
        for st in art_times:
            if st < dur + xf - 0.8:
                dt = np.maximum(0.0, t - st)
                m = t >= st
                thud = biquad((bn * 1.4 + pn * 0.5) * np.minimum(1.0, dt / 0.04) * np.exp(-dt * 2.2) * m, "lp", 260.0, 0.707, 0.0, sr)
                out += thud * rng.uniform(0.55, 0.90)

        # Very faint intermittent distant rifle/MG pops
        pop_count = 6 if sr <= BASE_SAMPLE_RATE else 22
        for _ in range(pop_count):
            st = rng.uniform(0.2, dur + xf - 0.25)
            dt = np.maximum(0.0, t - st)
            m = t >= st
            out += biquad(pn * np.minimum(1.0, dt / 0.005) * np.exp(-dt * 32.0) * m, "bp", rng.uniform(620.0, 1250.0), 0.75, 0.0, sr) * rng.uniform(0.18, 0.42)

        return make_seamless_loop(out, xf, sr)

    if stereo:
        return np.stack([_build(7785, 0), _build(7786, 1)], axis=1)
    return _build(7785, 0)


# ==============================================================================
# DOMAIN 13: MILITARY RADIO PRC-25 / P-105 TONES, SQUELCH & STATIC
# ==============================================================================


def gen_radio_beep(sr: int = BASE_SAMPLE_RATE) -> np.ndarray:
    """PRC-25/P-105 tactical VHF 1180 Hz roger tone + micro squelch snap."""
    rng = make_rng(7712, 0)
    n = int(sr * 0.22)
    t = np.arange(n, dtype=np.float64) / float(sr)
    squelch = biquad(white_noise(n, rng) * np.exp(-t * 28.0), "bp", 1650.0, 0.85, 0.0, sr) * 0.48
    tone_win = np.where((t >= 0.022) & (t <= 0.135), np.minimum(1.0, (t - 0.022) / 0.005) * np.minimum(1.0, (0.135 - t) / 0.008), 0.0)
    tone = (np.sin(2.0 * math.pi * 1180.0 * t) * 0.62 + np.sin(2.0 * math.pi * 2360.0 * t) * 0.10) * tone_win
    return biquad(squelch + tone, "bp", 1450.0, 0.55, 0.0, sr)


def gen_radio_open(sr: int = BASE_SAMPLE_RATE) -> np.ndarray:
    """VHF military handset PTT relay click + opening RF carrier squelch burst."""
    rng = make_rng(7791, 0)
    n = int(sr * 0.24)
    t = np.arange(n, dtype=np.float64) / float(sr)
    buf = np.zeros(n, dtype=np.float64)
    # Mechanical PTT handset switch click
    add_modal_burst(buf, 0.004, 0.028, [(1680.0, 0.68, 120.0), (3450.0, 0.48, 155.0)], 0.55, 195.0, rng, sr)
    # Opening VHF squelch burst
    sq_env = np.where(t >= 0.018, np.minimum(1.0, (t - 0.018) / 0.010) * np.exp(-(t - 0.018) * 16.0), 0.0)
    sq = biquad(white_noise(n, rng) * sq_env, "bp", 1550.0, 0.72, 0.0, sr) * 0.95
    # Brief carrier lock blip
    blip = np.sin(2.0 * math.pi * 1050.0 * t) * np.where((t >= 0.055) & (t <= 0.115), 0.36, 0.0)
    return biquad(buf + sq + blip, "lp", 3100.0, 0.707, 0.0, sr)


def gen_radio_close(sr: int = BASE_SAMPLE_RATE) -> np.ndarray:
    """Classic military VHF carrier drop squelch 'KSHHT!' + handset release click."""
    rng = make_rng(7792, 0)
    n = int(sr * 0.26)
    t = np.arange(n, dtype=np.float64) / float(sr)
    # Sharp FM discriminator squelch tail
    sq_env = np.minimum(1.0, t / 0.006) * np.exp(-t * 17.5)
    sq = biquad(white_noise(n, rng) * sq_env, "bp", 1820.0, 0.65, 0.0, sr) * 1.15
    # Crisp handset PTT release click
    clk = np.zeros(n, dtype=np.float64)
    add_modal_burst(clk, 0.145, 0.032, [(1420.0, 0.55, 115.0), (2950.0, 0.42, 145.0)], 0.45, 190.0, rng, sr)
    return biquad(sq + clk, "lp", 3100.0, 0.707, 0.0, sr)


def gen_radio_static(sr: int = BASE_SAMPLE_RATE) -> np.ndarray:
    """Seamless warm PRC-25 VHF FM carrier hiss + subtle inverter hum + tiny atmospheric crackles."""
    dur = 2.0 if sr <= BASE_SAMPLE_RATE else 8.0
    xf = 0.35 if sr <= BASE_SAMPLE_RATE else 0.8
    n_raw = int(sr * (dur + xf))
    rng = make_rng(7793, 0)
    t = np.arange(n_raw, dtype=np.float64) / float(sr)
    wn = white_noise(n_raw, rng)
    pn = pink_noise(n_raw, rng, sr)
    hiss = biquad(wn * 0.65 + pn * 0.85, "bp", 1550.0, 0.58, 0.0, sr)
    hiss = biquad(hiss, "lp", 2950.0, 0.707, 0.0, sr)
    hum = np.sin(2.0 * math.pi * 120.0 * t) * 0.045
    # Tiny organic atmospheric RF crackles
    crackle = np.zeros(n_raw, dtype=np.float64)
    for _ in range(int(dur * 6)):
        idx = int(rng.integers(0, n_raw - 32))
        crackle[idx : idx + 16] += rng.standard_normal(16) * rng.uniform(0.18, 0.48)
    crackle = biquad(crackle, "bp", 1900.0, 1.0, 0.0, sr)
    return make_seamless_loop(hiss * 0.72 + hum + crackle * 0.42, xf, sr)


# ==============================================================================
# DOMAIN 14: 4-TIER HITMARKERS & TACTICAL UI CUES
# ==============================================================================


def gen_hitmarker(tier: str, sr: int = BASE_SAMPLE_RATE) -> np.ndarray:
    """4-Tier tactical combat hitmarkers: standard, armor, kill, headshot."""
    rng = make_rng(7860, 0)
    dur = {"standard": 0.09, "armor": 0.12, "kill": 0.16, "headshot": 0.16}[tier]
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)

    if tier == "standard":
        tick = np.sin(2.0 * math.pi * 2150.0 * t) * np.exp(-t * 68.0) * 0.90
        snap = biquad(white_noise(n, rng) * np.exp(-t * 140.0), "bp", 3400.0, 1.2, 0.0, sr) * 0.42
        return tick + snap
    elif tier == "armor":
        # Metallic deflected double-clink hitmarker
        buf = np.zeros(n, dtype=np.float64)
        add_modal_burst(buf, 0.000, 0.065, [(1420.0, 0.78, 52.0), (2890.0, 0.64, 68.0), (4650.0, 0.42, 95.0)], 0.48, 150.0, rng, sr, attack_ms=0.3)
        add_modal_burst(buf, 0.032, 0.075, [(1860.0, 0.65, 48.0), (3580.0, 0.48, 66.0)], 0.28, 160.0, rng, sr, attack_ms=0.3)
        return biquad(buf, "hp", 600.0, 0.707, 0.0, sr)
    elif tier == "kill":
        # Two-stage satisfying visceral kill confirm (crisp tick + warm low confirm thump)
        s = np.sin(2.0 * math.pi * 1720.0 * t) * np.exp(-t * 48.0) * 0.88
        s += biquad(white_noise(n, rng) * np.exp(-t * 120.0), "bp", 2900.0, 1.1, 0.0, sr) * 0.38
        dt = np.maximum(0.0, t - 0.042)
        m = t >= 0.042
        s += (np.sin(2.0 * math.pi * 1080.0 * dt) * 0.95 + np.sin(2.0 * math.pi * 240.0 * dt) * 0.55) * np.exp(-dt * 34.0) * m
        return s
    else:  # headshot
        # Iconic helmet-crack + piercing crisp steel chime
        buf = np.zeros(n, dtype=np.float64)
        add_modal_burst(buf, 0.000, 0.045, [(1850.0, 0.62, 85.0), (3820.0, 0.52, 110.0)], 0.95, 140.0, rng, sr, attack_ms=0.25)
        chime = (
            np.sin(2.0 * math.pi * 2980.0 * t) * np.exp(-t * 36.0) * 0.98
            + np.sin(2.0 * math.pi * 4470.0 * t) * np.exp(-t * 48.0) * 0.62
            + np.sin(2.0 * math.pi * 5960.0 * t) * np.exp(-t * 62.0) * 0.30
        )
        return buf * 0.65 + chime


def gen_ui_click(sr: int = BASE_SAMPLE_RATE) -> np.ndarray:
    n = int(sr * 0.06)
    t = np.arange(n, dtype=np.float64) / float(sr)
    return (np.sin(2.0 * math.pi * 1520.0 * t) * 0.72 + np.sin(2.0 * math.pi * 3040.0 * t) * 0.22) * np.exp(-t * 95.0)


def gen_revive_done(sr: int = BASE_SAMPLE_RATE) -> np.ndarray:
    n = int(sr * 0.55)
    t = np.arange(n, dtype=np.float64) / float(sr)
    out = np.zeros(n, dtype=np.float64)
    for st, f in ((0.0, 440.0), (0.14, 554.37), (0.28, 659.25)):
        dt = np.maximum(0.0, t - st)
        m = t >= st
        out += (np.sin(2.0 * math.pi * f * dt) * 0.50 + np.sin(2.0 * math.pi * f * 2.0 * dt) * 0.14) * np.minimum(1.0, dt / 0.008) * np.exp(-dt * 6.8) * m
    return out


def gen_ping(sr: int = BASE_SAMPLE_RATE) -> np.ndarray:
    n = int(sr * 0.24)
    t = np.arange(n, dtype=np.float64) / float(sr)
    s = (np.sin(2.0 * math.pi * 1560.0 * t) * 0.72 + np.sin(2.0 * math.pi * 3120.0 * t) * 0.20) * np.minimum(1.0, t / 0.0018) * np.exp(-t * 58.0)
    dt = np.maximum(0.0, t - 0.044)
    m = t >= 0.044
    s += (np.sin(2.0 * math.pi * 2340.0 * dt) * 0.85 + np.sin(2.0 * math.pi * 4680.0 * dt) * 0.18) * np.minimum(1.0, dt / 0.0022) * np.exp(-dt * 24.0) * m
    return biquad(s, "hp", 500.0, 0.707, 0.0, sr)


# ==============================================================================
# DOMAIN 15 & 16: HEARTBEAT, BLAST TINNITUS & SYNCHRONIZED ADAPTIVE MUSIC
# ==============================================================================


def gen_amb_heartbeat_loop(sr: int = BASE_SAMPLE_RATE, stereo: bool = False) -> np.ndarray:
    """Visceral lub-dub low-health cardiac pulse loop (exact 80 BPM -> 0.75s/beat)."""
    beats = 4 if sr <= BASE_SAMPLE_RATE else 8
    beat_dur = 0.75
    dur = beats * beat_dur
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)

    def _build(seed: int, micro_shift: float) -> np.ndarray:
        rng = make_rng(seed, 0)
        bn = brown_noise(n, rng, sr)
        out = np.zeros(n, dtype=np.float64)
        for b in range(beats):
            # LUB (S1): deep muffled chest thump (64 -> 36 Hz)
            t1 = (b * beat_dur + 0.08 + micro_shift) % dur
            dt1 = (t - t1) % dur
            w1 = dt1 < 0.24
            ph1 = 2.0 * math.pi * (36.0 * dt1 + 28.0 * (1.0 - np.exp(-dt1 * 24.0)) / 24.0)
            lub = (np.sin(ph1) * 1.15 + np.sin(ph1 * 2.0) * 0.30) * np.minimum(1.0, dt1 / 0.012) * np.exp(-dt1 * 18.0) * w1

            # DUB (S2): slightly tighter higher rebound pulse (+0.21s after LUB)
            t2 = (t1 + 0.21) % dur
            dt2 = (t - t2) % dur
            w2 = dt2 < 0.20
            ph2 = 2.0 * math.pi * (46.0 * dt2 + 32.0 * (1.0 - np.exp(-dt2 * 28.0)) / 28.0)
            dub = (np.sin(ph2) * 0.88 + np.sin(ph2 * 2.0) * 0.24) * np.minimum(1.0, dt2 / 0.009) * np.exp(-dt2 * 24.0) * w2
            out += lub + dub

        blood_rush = biquad(bn, "lp", 110.0, 0.707, 0.0, sr, circular=True) * 0.14
        return biquad(out + blood_rush, "lp", 185.0, 0.75, 0.0, sr, circular=True)

    if stereo:
        return np.stack([_build(7871, 0.0), _build(7872, 0.004)], axis=1)
    return _build(7871, 0.0)


def gen_amb_tinnitus_loop(sr: int = BASE_SAMPLE_RATE, stereo: bool = False) -> np.ndarray:
    """Gentle-yet-visceral seamless blast-shock inner-ear ringing harmonic bed (integer cycles)."""
    dur = 2.5 if sr <= BASE_SAMPLE_RATE else 6.0
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)

    def _snap_hz(target_hz: float) -> float:
        return round(target_hz * dur) / dur

    def _build(ch_shift_hz: float, ph_off: float) -> np.ndarray:
        f1 = _snap_hz(4180.0 + ch_shift_hz)
        f2 = _snap_hz(6240.0 - ch_shift_hz * 0.7)
        f3 = _snap_hz(2920.0 + ch_shift_hz * 0.5)
        lfo = 0.84 + 0.16 * np.sin(2.0 * math.pi * _snap_hz(0.5) * t + ph_off)
        bed = (
            np.sin(2.0 * math.pi * f1 * t + ph_off) * 0.58
            + np.sin(2.0 * math.pi * f2 * t + ph_off * 1.3) * 0.24
            + np.sin(2.0 * math.pi * f3 * t + ph_off * 0.7) * 0.16
        ) * lfo
        return biquad(bed, "bp", 4350.0, 0.9, 0.0, sr, circular=True)

    if stereo:
        return np.stack([_build(-3.5, 0.0), _build(+3.5, 1.4)], axis=1)
    return _build(0.0, 0.0)


def gen_music_stem(combat: bool, sr: int = BASE_SAMPLE_RATE, stereo: bool = False) -> np.ndarray:
    """Seamless synchronized D-minor/Dorian adaptive stealth & heroic combat military stems.

    Locked to an exact 2.0s bar grid (120 BPM) across both Base (8s) and HQ (16s stereo)
    so AudioManager's equal-power crossfade stays 100% rhythmically & harmonically locked.
    """
    bars = 4 if sr <= BASE_SAMPLE_RATE else 8
    dur = bars * 2.0
    n = int(sr * dur)
    t = np.arange(n, dtype=np.float64) / float(sr)
    roots = [73.42, 58.27, 65.41, 55.00]  # D2, Bb1, C2, A1 (heroic D minor progression)
    bar_idx = (t // 2.0).astype(np.int64) % 4
    bt = t % 2.0
    f0 = np.array([roots[int(b)] for b in bar_idx], dtype=np.float64)

    def _build(ch_idx: int) -> np.ndarray:
        rng = make_rng(7881 if combat else 7880, ch_idx)
        det = 1.0 + (0.0022 if ch_idx == 1 else -0.0022) if stereo else 1.0
        ph_root = 2.0 * math.pi * np.cumsum(f0 * det) / float(sr)
        ph_5th = 2.0 * math.pi * np.cumsum(f0 * 1.4983 * (2.0 - det)) / float(sr)
        ph_oct = 2.0 * math.pi * np.cumsum(f0 * 2.0) / float(sr)

        # Warm bowed low-string / synth-orchestral drone pad
        pad = (
            np.sin(ph_root) * 0.36
            + np.sin(ph_oct) * 0.19
            + np.sin(ph_5th) * 0.14
            + np.sin(ph_root * 3.0) * 0.06
        )

        # 8th-note / quarter-note stealth tension pulse
        step_t = t % 0.5
        pulse = np.sin(2.0 * math.pi * f0 * step_t) * np.exp(-step_t * 7.2) * (0.50 if combat else 0.22)
        s = pad * (0.48 if combat else 0.42) + pulse

        if not combat:
            # Subtle eerie bamboo woodblock pulse & atmospheric jungle tension shimmer
            tick_t = t % 1.0
            wood_hit = (np.sin(2.0 * math.pi * 620.0 * tick_t) + 0.4 * np.sin(2.0 * math.pi * 1240.0 * tick_t)) * np.exp(-tick_t * 32.0) * 0.10
            shimmer = np.sin(2.0 * math.pi * (293.66 * (1.5 if ch_idx == 1 else 1.0)) * t) * (0.05 + 0.04 * np.sin(2.0 * math.pi * (t / dur)))
            s = s + wood_hit + shimmer
            return biquad(s, "lp", 1500.0 if stereo else 1200.0, 0.707, 0.0, sr, circular=True)

        # Combat stem: driving military war drums, snare march accents, heroic horn brass swells
        beat_t = t % 0.25
        beat_num = (t // 0.25).astype(np.int64) % 8
        accent = np.where((beat_num == 0) | (beat_num == 3) | (beat_num == 6), 0.85, 0.36)
        f_drum = 98.0 * np.exp(-beat_t * 22.0) + 38.0
        ph_d = 2.0 * math.pi * (38.0 * beat_t + 60.0 * (1.0 - np.exp(-beat_t * 22.0)) / 22.0)
        drum = np.sin(ph_d) * np.exp(-beat_t * 15.5) * accent

        # Crisp tactical field-snare rim accent on beats 2 & 6
        snare_m = (beat_num == 2) | (beat_num == 6)
        snare = biquad(white_noise(n, rng) * np.exp(-beat_t * 36.0) * snare_m, "bp", 2200.0, 0.85, 0.0, sr, circular=True) * 0.34

        # Heroic brass/French horn octave swell at each bar
        horn_ph = 2.0 * math.pi * np.cumsum(f0 * 4.0 * det) / float(sr)
        horn_env = np.minimum(1.0, bt / 0.14) * np.exp(-bt * 1.25)
        horn = (np.sin(horn_ph) * 0.24 + np.sin(horn_ph * 2.0) * 0.11 + np.sin(horn_ph * 3.0) * 0.05) * horn_env

        s = s + drum + snare + horn
        return biquad(s, "lp", 3200.0 if stereo else 2400.0, 0.707, 0.0, sr, circular=True)

    if stereo:
        return np.stack([_build(0), _build(1)], axis=1)
    return _build(0)


# ==============================================================================
# BASE ASSET REGISTRY & CLI ENTRYPOINT (97 COMPACT 22.05 KHZ BASE WAVS <= 4.5 MB)
# ==============================================================================


def build_base_asset_specs(sr: int = BASE_SAMPLE_RATE) -> dict[str, tuple[np.ndarray, float, float, bool, float, bool]]:
    """Return mapping filename -> (samples, drive, target_peak, fade_edges, asym_bias, circular)."""
    return {
        # --- Domain 1: Weapons (Shots + Mechanical + Echo Tails) ---
        "sfx_akm_shot.wav": (gen_akm_shot(sr, 0), 2.10, 0.945, True, 0.12, False),
        "sfx_akm_mech.wav": (gen_akm_mech(sr, 0), 1.32, 0.91, True, 0.0, False),
        "sfx_rpd_shot.wav": (gen_rpd_shot(sr, 0), 1.92, 0.945, True, 0.10, False),
        "sfx_rpd_mech.wav": (gen_rpd_mech(sr, 0), 1.28, 0.91, True, 0.0, False),
        "sfx_k54_shot.wav": (gen_k54_shot(sr, 0), 1.75, 0.94, True, 0.08, False),
        "sfx_k54_mech.wav": (gen_k54_mech(sr, 0), 1.24, 0.90, True, 0.0, False),
        "sfx_m79_shot.wav": (gen_m79_shot(sr, 0), 1.38, 0.935, True, 0.05, False),
        "sfx_m79_mech.wav": (gen_m79_mech(sr, 0), 1.22, 0.90, True, 0.0, False),
        "sfx_b41_launch.wav": (gen_b41_launch(sr, 0), 1.55, 0.945, True, 0.08, False),
        "sfx_b41_mech.wav": (gen_b41_mech(sr, 0), 1.22, 0.90, True, 0.0, False),
        "sfx_dshk_shot.wav": (gen_dshk_shot(sr, 0), 1.98, 0.945, True, 0.12, False),
        "sfx_dshk_mech.wav": (gen_dshk_mech(sr, 0), 1.32, 0.91, True, 0.0, False),
        "sfx_tank_cannon.wav": (gen_tank_cannon(sr, 0), 1.62, 0.945, True, 0.10, False),
        "sfx_tail_rifle_jungle.wav": (gen_weapon_tail("rifle_jungle", sr, 0, False), 1.18, 0.90, True, 0.0, False),
        "sfx_tail_rifle_urban.wav": (gen_weapon_tail("rifle_urban", sr, 0, False), 1.20, 0.90, True, 0.0, False),
        "sfx_tail_heavy_valley.wav": (gen_weapon_tail("heavy_valley", sr, 0, False), 1.22, 0.91, True, 0.0, False),
        "sfx_tail_pistol.wav": (gen_weapon_tail("pistol", sr, 0, False), 1.15, 0.89, True, 0.0, False),
        "sfx_tail_launcher.wav": (gen_weapon_tail("launcher", sr, 0, False), 1.20, 0.90, True, 0.0, False),
        # --- Domain 2: Bullet Whiz & Supersonic Crack ---
        "sfx_bullet_whiz.wav": (gen_bullet_whiz(sr, 0), 1.24, 0.92, True, 0.0, False),
        "sfx_bullet_whiz_crack.wav": (gen_bullet_whiz_crack(sr, 0), 1.65, 0.94, True, 0.08, False),
        # --- Domain 3: All 9 Surface Material Impacts ---
        "sfx_impact_dirt.wav": (gen_impact_dirt(sr, 0), 1.32, 0.92, True, 0.0, False),
        "sfx_impact_wood.wav": (gen_impact_wood(sr, 0), 1.34, 0.92, True, 0.0, False),
        "sfx_impact_brick.wav": (gen_impact_brick(sr, 0), 1.36, 0.92, True, 0.0, False),
        "sfx_impact_sandbag.wav": (gen_impact_sandbag(sr, 0), 1.30, 0.91, True, 0.0, False),
        "sfx_impact_metal.wav": (gen_impact_metal(sr, 0), 1.28, 0.92, True, 0.0, False),
        "sfx_impact_flesh.wav": (gen_impact_flesh(sr, 0), 1.35, 0.91, True, 0.0, False),
        "sfx_impact_water.wav": (gen_impact_water(sr, 0), 1.18, 0.90, True, 0.0, False),
        "sfx_impact_rock.wav": (gen_impact_rock(sr, 0), 1.32, 0.92, True, 0.0, False),
        "sfx_impact_foliage.wav": (gen_impact_foliage(sr, 0), 1.22, 0.90, True, 0.0, False),
        # --- Domain 4: Shell Casings ---
        "sfx_shell_casing.wav": (gen_shell_casing(sr, 0), 1.08, 0.88, True, 0.0, False),
        "sfx_shell_casing_dirt.wav": (gen_shell_casing_dirt(sr, 0), 1.12, 0.86, True, 0.0, False),
        "sfx_shell_casing_water.wav": (gen_shell_casing_water(sr, 0), 1.08, 0.86, True, 0.0, False),
        # --- Domain 5: Explosions, Mortar & Falling Debris ---
        "sfx_explosion_frag.wav": (gen_explosion("frag", sr, 0), 1.65, 0.945, True, 0.10, False),
        "sfx_explosion_heavy.wav": (gen_explosion("heavy", sr, 0), 1.72, 0.945, True, 0.10, False),
        "sfx_explosion_artillery.wav": (gen_explosion("artillery", sr, 0), 1.80, 0.945, True, 0.12, False),
        "sfx_mortar_whistle.wav": (gen_mortar_whistle(sr, 0), 1.15, 0.91, True, 0.0, False),
        "sfx_debris_fall_dirt.wav": (gen_debris_fall_dirt(sr, 0), 1.20, 0.89, True, 0.0, False),
        "sfx_debris_fall_wood_brick.wav": (gen_debris_fall_wood_brick(sr, 0), 1.22, 0.90, True, 0.0, False),
        "sfx_shrapnel_whiz.wav": (gen_shrapnel_whiz(sr, 0), 1.20, 0.90, True, 0.0, False),
        # --- Domain 6: Multi-Surface Footsteps & Movement ---
        "sfx_footstep.wav": (gen_footstep_surface("dirt", sr, 0), 1.20, 0.88, True, 0.0, False),
        "sfx_footstep_wood.wav": (gen_footstep_surface("wood", sr, 0), 1.20, 0.88, True, 0.0, False),
        "sfx_footstep_stone.wav": (gen_footstep_surface("stone", sr, 0), 1.22, 0.89, True, 0.0, False),
        "sfx_footstep_water.wav": (gen_footstep_surface("water", sr, 0), 1.16, 0.89, True, 0.0, False),
        "sfx_footstep_metal.wav": (gen_footstep_surface("metal", sr, 0), 1.22, 0.89, True, 0.0, False),
        "sfx_footstep_foliage.wav": (gen_footstep_surface("foliage", sr, 0), 1.16, 0.88, True, 0.0, False),
        "sfx_land_impact.wav": (gen_land_impact(sr, 0), 1.30, 0.92, True, 0.0, False),
        "sfx_prone_crawl.wav": (gen_prone_crawl(sr, 0), 1.15, 0.86, True, 0.0, False),
        # --- Domain 7: Gear Rattle ---
        "sfx_gear_rattle_step.wav": (gen_gear_rattle("step", sr, 0), 1.12, 0.85, True, 0.0, False),
        "sfx_gear_rattle_sprint.wav": (gen_gear_rattle("sprint", sr, 0), 1.18, 0.88, True, 0.0, False),
        "sfx_gear_stance_change.wav": (gen_gear_rattle("stance", sr, 0), 1.15, 0.87, True, 0.0, False),
        "sfx_gear_vault.wav": (gen_gear_rattle("vault", sr, 0), 1.22, 0.90, True, 0.0, False),
        # --- Domain 8: Weapon Handling & Reloads ---
        "sfx_weapon_equip_rifle.wav": (gen_weapon_equip("rifle", sr, 0), 1.20, 0.90, True, 0.0, False),
        "sfx_weapon_equip_heavy.wav": (gen_weapon_equip("heavy", sr, 0), 1.24, 0.91, True, 0.0, False),
        "sfx_weapon_equip_pistol.wav": (gen_weapon_equip("pistol", sr, 0), 1.18, 0.89, True, 0.0, False),
        "sfx_weapon_ads_in.wav": (gen_weapon_ads(True, sr, 0), 1.12, 0.86, True, 0.0, False),
        "sfx_weapon_ads_out.wav": (gen_weapon_ads(False, sr, 0), 1.10, 0.84, True, 0.0, False),
        "sfx_weapon_dry_fire.wav": (gen_weapon_dry_fire(sr, 0), 1.22, 0.91, True, 0.0, False),
        "sfx_fire_selector.wav": (gen_fire_selector(sr, 0), 1.20, 0.90, True, 0.0, False),
        "sfx_bipod_deploy.wav": (gen_bipod_deploy(sr, 0), 1.24, 0.91, True, 0.0, False),
        "sfx_grenade_pin.wav": (gen_grenade_pin(sr, 0), 1.16, 0.90, True, 0.0, False),
        "sfx_grenade_throw.wav": (gen_grenade_throw(sr, 0), 1.16, 0.88, True, 0.0, False),
        "sfx_reload.wav": (gen_reload_akm(sr, 0), 1.24, 0.92, True, 0.0, False),
        "sfx_reload_rpd.wav": (gen_reload_rpd(sr, 0), 1.26, 0.92, True, 0.0, False),
        "sfx_reload_k54.wav": (gen_reload_k54(sr, 0), 1.22, 0.91, True, 0.0, False),
        "sfx_reload_m79.wav": (gen_reload_m79(sr, 0), 1.22, 0.92, True, 0.0, False),
        "sfx_reload_b41.wav": (gen_reload_b41(sr, 0), 1.24, 0.92, True, 0.0, False),
        # --- Domain 9: Breathing & Injury ---
        "sfx_breath_heavy.wav": (gen_breath_heavy(sr, 0), 1.12, 0.86, True, 0.0, False),
        "sfx_breath_exhale.wav": (gen_breath_exhale(sr, 0), 1.08, 0.84, True, 0.0, False),
        "sfx_player_hurt_light.wav": (gen_player_hurt(False, sr, 0), 1.28, 0.91, True, 0.0, False),
        "sfx_player_hurt_heavy.wav": (gen_player_hurt(True, sr, 0), 1.38, 0.93, True, 0.05, False),
        "sfx_player_downed_gasp.wav": (gen_player_downed_gasp(sr, 0), 1.25, 0.91, True, 0.0, False),
        "sfx_bandage.wav": (gen_bandage(sr, 0), 1.12, 0.86, True, 0.0, False),
        # --- Domain 10: Layered Tropical Jungle ---
        "amb_jungle_border.wav": (gen_amb_jungle_border(sr, False), 1.06, 0.82, False, 0.0, True),
        "amb_jungle_insects.wav": (gen_amb_jungle_insects(sr, False), 1.05, 0.78, False, 0.0, True),
        "sfx_bird_call_01.wav": (gen_bird_call(1, sr), 1.06, 0.86, True, 0.0, False),
        "sfx_bird_call_02.wav": (gen_bird_call(2, sr), 1.06, 0.86, True, 0.0, False),
        "sfx_bamboo_creak.wav": (gen_bamboo_creak(sr, 0), 1.14, 0.86, True, 0.0, False),
        "sfx_foliage_rustle.wav": (gen_foliage_rustle(sr, 0), 1.12, 0.86, True, 0.0, False),
        # --- Domain 11: Weather (Rain & Thunder) ---
        "amb_weather_rain_heavy.wav": (gen_amb_weather_rain(True, sr, False), 1.08, 0.84, False, 0.0, True),
        "amb_weather_rain_light.wav": (gen_amb_weather_rain(False, sr, False), 1.05, 0.80, False, 0.0, True),
        "sfx_thunder_close.wav": (gen_thunder(True, sr, 0, False), 1.48, 0.94, True, 0.06, False),
        "sfx_thunder_distant.wav": (gen_thunder(False, sr, 0, False), 1.24, 0.90, True, 0.0, False),
        # --- Domain 12: Distant War ---
        "amb_distant_war.wav": (gen_amb_distant_war(sr, False), 1.10, 0.84, False, 0.0, True),
        "sfx_distant_artillery.wav": (gen_distant_artillery(sr, 0), 1.28, 0.91, True, 0.0, False),
        "sfx_distant_mg_burst.wav": (gen_distant_mg_burst(sr, 0), 1.26, 0.90, True, 0.0, False),
        "sfx_distant_rifle_skirmish.wav": (gen_distant_rifle_skirmish(sr, 0), 1.22, 0.89, True, 0.0, False),
        # --- Domain 13: Military Radio ---
        "sfx_radio_beep.wav": (gen_radio_beep(sr), 1.08, 0.88, True, 0.0, False),
        "sfx_radio_open.wav": (gen_radio_open(sr), 1.16, 0.89, True, 0.0, False),
        "sfx_radio_close.wav": (gen_radio_close(sr), 1.18, 0.89, True, 0.0, False),
        "sfx_radio_static.wav": (gen_radio_static(sr), 1.08, 0.78, False, 0.0, True),
        # --- Domain 14: 4-Tier Hitmarkers & UI ---
        "sfx_hitmarker.wav": (gen_hitmarker("standard", sr), 1.08, 0.90, True, 0.0, False),
        "sfx_hitmarker_armor.wav": (gen_hitmarker("armor", sr), 1.14, 0.91, True, 0.0, False),
        "sfx_hitmarker_kill.wav": (gen_hitmarker("kill", sr), 1.14, 0.92, True, 0.0, False),
        "sfx_hitmarker_headshot.wav": (gen_hitmarker("headshot", sr), 1.14, 0.93, True, 0.0, False),
        "sfx_ui_click.wav": (gen_ui_click(sr), 1.04, 0.86, True, 0.0, False),
        "sfx_revive_done.wav": (gen_revive_done(sr), 1.06, 0.88, True, 0.0, False),
        "sfx_ping.wav": (gen_ping(sr), 1.06, 0.88, True, 0.0, False),
        # --- Domain 15 & 16: Heartbeat, Tinnitus & Adaptive Music ---
        "amb_heartbeat_loop.wav": (gen_amb_heartbeat_loop(sr, False), 1.18, 0.88, False, 0.0, True),
        "amb_tinnitus_loop.wav": (gen_amb_tinnitus_loop(sr, False), 1.02, 0.72, False, 0.0, True),
        "mus_stealth_loop.wav": (gen_music_stem(False, sr, False), 1.08, 0.84, False, 0.0, True),
        "mus_combat_loop.wav": (gen_music_stem(True, sr, False), 1.18, 0.90, False, 0.0, True),
    }


def main() -> int:
    os.makedirs(OUT_DIR, exist_ok=True)
    specs = build_base_asset_specs(BASE_SAMPLE_RATE)
    total_bytes = 0
    for fname, (samples, drive, peak, fade, asym, circular) in specs.items():
        nbytes = save_wav(
            fname,
            samples,
            sr=BASE_SAMPLE_RATE,
            drive=drive,
            target_peak=peak,
            fade_edges=fade,
            fade_in_ms=0.25 if "shot" in fname or "crack" in fname or "explosion" in fname else 0.7,
            fade_out_ms=14.0,
            asym_bias=asym,
            circular=circular,
            out_dir=OUT_DIR,
        )
        total_bytes += nbytes
    mb = total_bytes / (1024.0 * 1024.0)
    print(f"[PASS] Generated {len(specs)} Base 22.05 kHz Studio DSP WAV files ({mb:.2f} MB total) into {OUT_DIR}")
    if mb > 4.5:
        print(f"[WARN] Base audio size {mb:.2f} MB exceeded 4.5 MB target!")
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
