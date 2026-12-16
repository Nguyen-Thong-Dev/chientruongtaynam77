#!/usr/bin/env python3
"""Studio DSP Procedural Military Audio Synthesizer for Chien Truong Tay Nam 77-79.
Generates crisp, punchy, layered 16-bit 22050 Hz mono PCM WAV SFX, ambience,
and adaptive music stems with physically motivated gunfeel, material impacts,
and weapon mechanical foley while keeping mobile IPA footprint tiny.
"""

import math
import os
import random
import struct
import wave

SAMPLE_RATE = 22050
OUT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "assets", "audio"))


def clamp(v: float, lo: float = -1.0, hi: float = 1.0) -> float:
    return lo if v < lo else (hi if v > hi else v)


def dc_block(samples: list[float], r: float = 0.995) -> list[float]:
    out = [0.0] * len(samples)
    prev_x = 0.0
    prev_y = 0.0
    for i, x in enumerate(samples):
        y = x - prev_x + r * prev_y
        out[i] = y
        prev_x = x
        prev_y = y
    return out


def apply_fade(samples: list[float], fade_in_ms: float = 1.5, fade_out_ms: float = 14.0, sr: int = SAMPLE_RATE) -> list[float]:
    n = len(samples)
    if n == 0:
        return samples
    out = list(samples)
    fi = min(n, max(1, int(sr * fade_in_ms / 1000.0)))
    fo = min(n, max(1, int(sr * fade_out_ms / 1000.0)))
    for i in range(fi):
        g = 0.5 - 0.5 * math.cos(math.pi * (i / float(fi)))
        out[i] *= g
    for i in range(fo):
        idx = n - 1 - i
        g = 0.5 - 0.5 * math.cos(math.pi * (i / float(fo)))
        out[idx] *= g
    return out


def save_wav(
    filename: str,
    samples: list[float],
    sr: int = SAMPLE_RATE,
    drive: float = 1.18,
    target_peak: float = 0.93,
    fade_edges: bool = True,
) -> int:
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, filename)
    cleaned = dc_block(samples)
    if fade_edges:
        cleaned = apply_fade(cleaned, 1.0, 12.0, sr)
    peak = max((abs(s) for s in cleaned), default=1e-6)
    pre_scale = 1.0 / max(peak, 1e-6)
    shaped = [math.tanh(s * pre_scale * drive) for s in cleaned]
    shaped_peak = max((abs(s) for s in shaped), default=1e-6)
    norm = target_peak / max(shaped_peak, 1e-6)
    pcm = bytearray()
    for s in shaped:
        pcm += struct.pack("<h", int(clamp(s * norm) * 32767.0))
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        wf.writeframes(pcm)
    return os.path.getsize(path)


def lowpass(samples: list[float], cutoff_hz: float, sr: int = SAMPLE_RATE) -> list[float]:
    rc = 1.0 / (2.0 * math.pi * max(cutoff_hz, 20.0))
    dt = 1.0 / sr
    alpha = dt / (rc + dt)
    out = [0.0] * len(samples)
    prev = 0.0
    for i, x in enumerate(samples):
        prev = prev + alpha * (x - prev)
        out[i] = prev
    return out


def highpass(samples: list[float], cutoff_hz: float, sr: int = SAMPLE_RATE) -> list[float]:
    lp = lowpass(samples, cutoff_hz, sr)
    return [samples[i] - lp[i] for i in range(len(samples))]


def biquad_filter(
    samples: list[float],
    mode: str,
    freq_hz: float,
    q: float = 0.707,
    gain_db: float = 0.0,
    sr: int = SAMPLE_RATE,
) -> list[float]:
    """2nd-order RBJ biquad filter (lp, hp, bp, peak) unconditionally stable."""
    f = clamp(freq_hz, 25.0, sr * 0.45)
    qv = max(q, 0.2)
    w0 = 2.0 * math.pi * f / sr
    cos_w0 = math.cos(w0)
    sin_w0 = math.sin(w0)
    alpha = sin_w0 / (2.0 * qv)
    a_amp = 10.0 ** (gain_db / 40.0)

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
    else:
        return list(samples)

    inv_a0 = 1.0 / a0
    b0 *= inv_a0
    b1 *= inv_a0
    b2 *= inv_a0
    a1 *= inv_a0
    a2 *= inv_a0

    out = [0.0] * len(samples)
    x1 = x2 = y1 = y2 = 0.0
    for i, x0 in enumerate(samples):
        y0 = b0 * x0 + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        out[i] = y0
        x2 = x1
        x1 = x0
        y2 = y1
        y1 = y0
    return out


def pink_noise(n: int, rng: random.Random) -> list[float]:
    """Paul Kellet 3-pole pink noise approximation for natural acoustic body."""
    out = [0.0] * n
    b0 = b1 = b2 = 0.0
    for i in range(n):
        w = rng.uniform(-1.0, 1.0)
        b0 = 0.99765 * b0 + w * 0.0990460
        b1 = 0.96300 * b1 + w * 0.2965164
        b2 = 0.57000 * b2 + w * 1.0526913
        out[i] = (b0 + b1 + b2 + w * 0.1848) * 0.22
    return out


def add_reverb(samples: list[float], delays_ms: list[int], decay: float = 0.35, sr: int = SAMPLE_RATE) -> list[float]:
    out = list(samples)
    for d_ms in delays_ms:
        d = int(sr * d_ms / 1000.0)
        for i in range(d, len(out)):
            out[i] += out[i - d] * decay
        decay *= 0.72
    return out


def outdoor_slapback(
    samples: list[float],
    taps: list[tuple[int, float, float]],
    sr: int = SAMPLE_RATE,
) -> list[float]:
    """Outdoor jungle/valley slapback reflections with progressive air-absorption LPF."""
    n = len(samples)
    out = list(samples)
    for delay_ms, gain, lp_hz in taps:
        d = int(sr * delay_ms / 1000.0)
        if d >= n:
            continue
        filtered = lowpass(samples, lp_hz, sr)
        for i in range(d, n):
            out[i] += filtered[i - d] * gain
    return out


def add_modal_burst(
    buf: list[float],
    start_s: float,
    dur_s: float,
    modes: list[tuple[float, float, float]],
    noise_amp: float,
    noise_decay: float,
    rng: random.Random,
    sr: int = SAMPLE_RATE,
) -> None:
    """Inject damped inharmonic modal partials + micro-transient noise at start_s."""
    n = len(buf)
    i0 = int(start_s * sr)
    count = int(dur_s * sr)
    for k in range(count):
        idx = i0 + k
        if idx < 0 or idx >= n:
            continue
        dt = k / float(sr)
        atk = min(1.0, dt / 0.0012)
        s = 0.0
        for freq, amp, decay in modes:
            s += math.sin(2.0 * math.pi * freq * dt) * math.exp(-dt * decay) * amp
        if noise_amp > 0.0:
            s += rng.uniform(-1.0, 1.0) * math.exp(-dt * noise_decay) * noise_amp
        buf[idx] += s * atk


# ==============================================================================
# ENHANCED AUTHENTIC WEAPON SHOTS (5 CORE 1977-1979 WEAPONS)
# ==============================================================================

def gen_akm_shot() -> list[float]:
    """AKM 7.62x39mm: heavy supersonic crack + deep chest thump + stamped-steel
    gas-piston/bolt cycle twin-clack + outdoor jungle slapback.
    """
    rng = random.Random(7701)
    n = int(SAMPLE_RATE * 0.62)
    pn = pink_noise(n, rng)
    crack_src = [0.0] * n
    body_src = [0.0] * n
    thump_src = [0.0] * n
    mech_src = [0.0] * n

    phase_low = 0.0
    for i in range(n):
        t = i / float(SAMPLE_RATE)
        # 1. Visceral 7.62mm chest thump with smooth pitch drop (195 Hz -> 46 Hz)
        f_thump = 195.0 * math.exp(-t * 32.0) + 46.0
        phase_low += 2.0 * math.pi * f_thump / SAMPLE_RATE
        thump_env = min(1.0, t / 0.0015) * math.exp(-t * 21.0)
        thump_src[i] = (math.sin(phase_low) * 1.15 + math.sin(phase_low * 2.0) * 0.35) * thump_env

        # 2. Supersonic muzzle shockwave crack (0-35ms)
        crack_env = min(1.0, t / 0.0007) * math.exp(-t * 48.0)
        crack_src[i] = rng.uniform(-1.0, 1.0) * crack_env * 1.65

        # 3. Propellant blast body (rich pink blast roar)
        body_env = min(1.0, t / 0.0025) * math.exp(-t * 14.5)
        body_src[i] = (pn[i] * 1.45 + rng.uniform(-0.35, 0.35)) * body_env

    # 4. Unmistakable AK stamped-steel bolt carrier rearward impact & forward lock clack
    add_modal_burst(
        mech_src, 0.036, 0.055,
        [(1680.0, 0.45, 78.0), (2890.0, 0.38, 95.0), (4620.0, 0.25, 130.0)],
        0.32, 145.0, rng,
    )
    add_modal_burst(
        mech_src, 0.072, 0.050,
        [(1940.0, 0.36, 85.0), (3360.0, 0.34, 108.0), (5180.0, 0.22, 145.0)],
        0.26, 160.0, rng,
    )

    crack_hp = biquad_filter(crack_src, "bp", 3400.0, 0.85)
    body_lp = biquad_filter(body_src, "lp", 2300.0, 0.75)
    mech_hp = biquad_filter(mech_src, "hp", 1100.0, 0.707)

    dry = [
        thump_src[i] * 1.18 + crack_hp[i] * 1.35 + crack_src[i] * 0.32 + body_lp[i] * 0.88 + mech_hp[i] * 0.58
        for i in range(n)
    ]
    dry = biquad_filter(dry, "peak", 120.0, 1.0, 3.2)
    return outdoor_slapback(
        dry,
        [(44, 0.24, 2400.0), (104, 0.17, 1500.0), (182, 0.11, 950.0), (275, 0.06, 620.0)],
    )


def gen_rpd_shot() -> list[float]:
    """RPD 7.62x39mm Belt-Fed LMG: deep throaty heavy-barrel bark + metallic
    belt-link & feed-tray cover rattle + jungle reflection.
    """
    rng = random.Random(7702)
    n = int(SAMPLE_RATE * 0.54)
    pn = pink_noise(n, rng)
    thump_src = [0.0] * n
    bark_src = [0.0] * n
    snap_src = [0.0] * n
    rattle_src = [0.0] * n

    phase_low = 0.0
    for i in range(n):
        t = i / float(SAMPLE_RATE)
        # Heavy long-barrel chest punch (155 Hz -> 39 Hz)
        f_thump = 155.0 * math.exp(-t * 24.0) + 39.0
        phase_low += 2.0 * math.pi * f_thump / SAMPLE_RATE
        thump_env = min(1.0, t / 0.0018) * math.exp(-t * 17.0)
        thump_src[i] = (math.sin(phase_low) * 1.25 + math.sin(phase_low * 1.5) * 0.35) * thump_env

        # Throaty resonant LMG bark
        bark_env = min(1.0, t / 0.002) * math.exp(-t * 19.0)
        bark_src[i] = (pn[i] * 1.6 + rng.uniform(-0.5, 0.5)) * bark_env

        # Crisp muzzle snap
        snap_env = min(1.0, t / 0.0008) * math.exp(-t * 42.0)
        snap_src[i] = rng.uniform(-1.0, 1.0) * snap_env * 1.25

    # Staggered metallic belt-link & feed-tray rattle
    for t_click, amp in ((0.018, 0.32), (0.040, 0.44), (0.066, 0.36), (0.095, 0.24)):
        add_modal_burst(
            rattle_src, t_click, 0.042,
            [(2180.0, amp, 95.0), (3760.0, amp * 0.85, 115.0), (5480.0, amp * 0.55, 145.0)],
            amp * 0.55, 175.0, rng,
        )

    bark_bp = biquad_filter(bark_src, "bp", 920.0, 0.72)
    bark_lp = biquad_filter(bark_src, "lp", 2100.0, 0.75)
    snap_hp = biquad_filter(snap_src, "hp", 1700.0, 0.707)
    rattle_hp = biquad_filter(rattle_src, "hp", 1600.0, 0.8)

    dry = [
        thump_src[i] * 1.25 + bark_bp[i] * 0.95 + bark_lp[i] * 0.65 + snap_hp[i] * 0.72 + rattle_hp[i] * 0.62
        for i in range(n)
    ]
    dry = biquad_filter(dry, "peak", 105.0, 0.9, 3.5)
    return outdoor_slapback(
        dry,
        [(50, 0.23, 1900.0), (118, 0.16, 1200.0), (204, 0.09, 720.0)],
    )


def gen_b41_launch() -> list[float]:
    """B41 (RPG-7): hollow steel tube ignition thoom + pressurized backblast hiss
    + intense sustained PG-7 rocket-motor exhaust roar.
    """
    rng = random.Random(7703)
    n = int(SAMPLE_RATE * 1.22)
    pn = pink_noise(n, rng)
    tube_src = [0.0] * n
    roar_src = [0.0] * n
    hiss_src = [0.0] * n

    phase_tube = 0.0
    phase_sub = 0.0
    for i in range(n):
        t = i / float(SAMPLE_RATE)
        # 1. Hollow launcher steel tube ignition THOOM (0-180ms)
        f_tube = 132.0 * math.exp(-t * 15.0) + 42.0
        phase_tube += 2.0 * math.pi * f_tube / SAMPLE_RATE
        tube_env = min(1.0, t / 0.004) * math.exp(-t * 12.5)
        pipe_overtone = (
            math.sin(2.0 * math.pi * 245.0 * t) * 0.42
            + math.sin(2.0 * math.pi * 388.0 * t) * 0.22
        ) * math.exp(-t * 17.0)
        tube_src[i] = (math.sin(phase_tube) * 1.45 + pipe_overtone) * tube_env

        # 2. Intense pressurized rocket-motor exhaust roar (rises then sustains & recedes)
        roar_atk = math.sin(min(t / 0.11, 1.0) * math.pi * 0.5)
        roar_env = roar_atk * math.exp(-max(0.0, t - 0.10) * 2.55)
        flutter = 0.85 + 0.15 * math.sin(2.0 * math.pi * 47.0 * t + pn[i] * 2.5)
        phase_sub += 2.0 * math.pi * (82.0 - 24.0 * min(t, 1.0)) / SAMPLE_RATE
        grit = rng.uniform(-1.0, 1.0) * (0.45 if rng.random() < 0.18 else 0.16)
        roar_src[i] = (pn[i] * 1.75 + math.sin(phase_sub) * 0.52 + grit) * roar_env * flutter

        # 3. Sharp high-pressure rear venturi backblast hiss
        hiss_env = min(1.0, max(0.0, t - 0.010) / 0.025) * math.exp(-max(0.0, t - 0.025) * 6.8)
        hiss_src[i] = rng.uniform(-1.0, 1.0) * hiss_env * 1.15

    roar_bp = biquad_filter(roar_src, "bp", 780.0, 0.55)
    roar_lp = biquad_filter(roar_src, "lp", 2300.0, 0.707)
    hiss_hp = biquad_filter(hiss_src, "hp", 2400.0, 0.707)

    dry = [
        tube_src[i] * 1.25 + roar_bp[i] * 0.82 + roar_lp[i] * 0.78 + hiss_hp[i] * 0.58
        for i in range(n)
    ]
    return outdoor_slapback(
        dry,
        [(76, 0.24, 1450.0), (172, 0.16, 860.0), (305, 0.10, 520.0)],
    )


def gen_m79_thump() -> list[float]:
    """M79 40mm Grenade Launcher: unmistakable hollow aluminum tube bloop/coc
    resonance + soft dense wooden stock shoulder thump + low-pressure puff.
    """
    rng = random.Random(7704)
    n = int(SAMPLE_RATE * 0.58)
    pn = pink_noise(n, rng)
    tube_src = [0.0] * n
    wood_src = [0.0] * n
    puff_src = [0.0] * n

    phase_air = 0.0
    phase_stock = 0.0
    for i in range(n):
        t = i / float(SAMPLE_RATE)
        # 1. Iconic hollow 40mm cylindrical air-column BLOOP (280 Hz -> 126 Hz)
        f_air = 154.0 * math.exp(-t * 21.0) + 126.0
        phase_air += 2.0 * math.pi * f_air / SAMPLE_RATE
        air_env = min(1.0, t / 0.0022) * math.exp(-t * 12.2)
        hollow_harm = (
            math.sin(phase_air * 2.04) * 0.36 * math.exp(-t * 19.0)
            + math.sin(phase_air * 3.12) * 0.20 * math.exp(-t * 28.0)
        )
        # Subtle thin aluminum tube ping
        alu_ring = (
            math.sin(2.0 * math.pi * 1160.0 * t) * 0.14
            + math.sin(2.0 * math.pi * 1820.0 * t) * 0.08
        ) * math.exp(-t * 42.0)
        tube_src[i] = (math.sin(phase_air) * 1.42 + hollow_harm) * air_env + alu_ring

        # 2. Soft walnut wooden stock recoil thump
        f_stock = 44.0 * math.exp(-t * 26.0) + 52.0
        phase_stock += 2.0 * math.pi * f_stock / SAMPLE_RATE
        stock_env = min(1.0, t / 0.003) * math.exp(-t * 18.0)
        wood_src[i] = math.sin(phase_stock) * stock_env * 0.65

        # 3. Low-pressure high-low chamber propellant poof (soft, not sharp rifle crack)
        puff_env = min(1.0, t / 0.003) * math.exp(-t * 23.0)
        puff_src[i] = (pn[i] * 1.15 + rng.uniform(-0.35, 0.35)) * puff_env

    puff_bp = biquad_filter(puff_src, "bp", 680.0, 0.75)
    dry = [tube_src[i] * 1.12 + wood_src[i] * 0.85 + puff_bp[i] * 0.72 for i in range(n)]
    dry = biquad_filter(dry, "lp", 2400.0, 0.707)
    return outdoor_slapback(dry, [(46, 0.22, 1350.0), (112, 0.13, 860.0)])


def gen_k54_shot() -> list[float]:
    """K54 (TT-33) 7.62x25mm Tokarev: sharp high-velocity supersonic crack
    + crisp steel slide recoil snap & lockback return.
    """
    rng = random.Random(7705)
    n = int(SAMPLE_RATE * 0.42)
    pn = pink_noise(n, rng)
    crack_src = [0.0] * n
    pop_src = [0.0] * n
    slide_src = [0.0] * n

    phase_pop = 0.0
    for i in range(n):
        t = i / float(SAMPLE_RATE)
        # Sharp high-velocity 7.62x25mm supersonic crack
        crack_env = min(1.0, t / 0.0005) * math.exp(-t * 56.0)
        crack_src[i] = rng.uniform(-1.0, 1.0) * crack_env * 1.55

        # Tight compact mid-bass pistol punch (310 Hz -> 90 Hz)
        f_pop = 220.0 * math.exp(-t * 42.0) + 90.0
        phase_pop += 2.0 * math.pi * f_pop / SAMPLE_RATE
        pop_env = min(1.0, t / 0.0012) * math.exp(-t * 29.0)
        pop_src[i] = (math.sin(phase_pop) * 0.95 + pn[i] * 0.65) * pop_env

    # Crisp steel slide snap rearward & return clack
    add_modal_burst(
        slide_src, 0.026, 0.036,
        [(3150.0, 0.42, 115.0), (5220.0, 0.30, 145.0)],
        0.34, 185.0, rng,
    )
    add_modal_burst(
        slide_src, 0.058, 0.032,
        [(2680.0, 0.32, 110.0), (4460.0, 0.22, 140.0)],
        0.22, 175.0, rng,
    )

    crack_bp = biquad_filter(crack_src, "hp", 1600.0, 0.707)
    crack_peak = biquad_filter(crack_bp, "peak", 3900.0, 1.1, 4.0)
    slide_hp = biquad_filter(slide_src, "hp", 1800.0, 0.707)

    dry = [crack_peak[i] * 1.15 + pop_src[i] * 0.92 + slide_hp[i] * 0.56 for i in range(n)]
    return outdoor_slapback(dry, [(34, 0.21, 2600.0), (84, 0.12, 1550.0)])


# ==============================================================================
# EXISTING HEAVY ORDNANCE, COMBAT FEEDBACK, AMBIENCE & MUSIC STEMS (PRESERVED)
# ==============================================================================

def gen_tank_cannon() -> list[float]:
    rng = random.Random(7706)
    n = int(SAMPLE_RATE * 1.8)
    raw = [0.0] * n
    for i in range(n):
        t = i / SAMPLE_RATE
        sub = math.sin(2.0 * math.pi * (88.0 * math.exp(-t * 6.0) + 26.0) * t) * math.exp(-t * 3.8) * 1.9
        crack = rng.uniform(-1.0, 1.0) * math.exp(-t * 16.0) * 1.5
        rumble = rng.uniform(-1.0, 1.0) * math.exp(-t * 1.8) * 0.85
        raw[i] = sub + crack + rumble
    return add_reverb(lowpass(raw, 950.0), [83, 179, 293], 0.36)


def gen_explosion(seed: int = 7707, dur: float = 1.65) -> list[float]:
    rng = random.Random(seed)
    n = int(SAMPLE_RATE * dur)
    raw = [0.0] * n
    for i in range(n):
        t = i / SAMPLE_RATE
        shock = math.sin(2.0 * math.pi * (95.0 * math.exp(-t * 8.0) + 24.0) * t) * math.exp(-t * 4.2) * 1.8
        blast = rng.uniform(-1.0, 1.0) * math.exp(-t * 6.5) * 1.4
        debris = rng.uniform(-1.0, 1.0) * math.exp(-abs(t - 0.32) * 5.0) * 0.45
        raw[i] = shock + blast + debris
    lp = lowpass(raw, 720.0)
    mixed = [lp[i] * 0.78 + raw[i] * 0.28 for i in range(n)]
    return add_reverb(mixed, [71, 157, 263], 0.34)


def gen_mortar_whistle() -> list[float]:
    rng = random.Random(7708)
    n = int(SAMPLE_RATE * 1.25)
    raw = [0.0] * n
    for i in range(n):
        t = i / SAMPLE_RATE
        freq = 1380.0 - 760.0 * (t / 1.25) ** 1.35
        env = math.sin(min(t / 0.25, 1.0) * math.pi * 0.5) * (0.25 + 0.75 * (t / 1.25))
        tone = math.sin(2.0 * math.pi * freq * t) * 0.55 + math.sin(2.0 * math.pi * freq * 1.51 * t) * 0.18
        air = rng.uniform(-1.0, 1.0) * 0.22
        raw[i] = (tone + air) * env
    return lowpass(raw, 2800.0)


def gen_reload_clack() -> list[float]:
    rng = random.Random(7709)
    n = int(SAMPLE_RATE * 0.75)
    raw = [0.0] * n
    clicks = [(0.08, 920.0, 0.75), (0.34, 1340.0, 0.95), (0.56, 1850.0, 1.0), (0.63, 2150.0, 0.8)]
    for i in range(n):
        t = i / SAMPLE_RATE
        s = 0.0
        for ct, f, amp in clicks:
            dt = t - ct
            if 0.0 <= dt < 0.06:
                s += (math.sin(2.0 * math.pi * f * dt) * 0.65 + rng.uniform(-0.5, 0.5)) * math.exp(-dt * 95.0) * amp
        raw[i] = s
    return highpass(raw, 260.0)


def gen_hitmarker(kill: bool = False, headshot: bool = False) -> list[float]:
    n = int(SAMPLE_RATE * (0.16 if kill else 0.09))
    raw = [0.0] * n
    for i in range(n):
        t = i / SAMPLE_RATE
        if headshot:
            s = math.sin(2.0 * math.pi * 2950.0 * t) * math.exp(-t * 40.0) * 0.95
            s += math.sin(2.0 * math.pi * 4320.0 * t) * math.exp(-t * 55.0) * 0.55
        elif kill:
            s = math.sin(2.0 * math.pi * 1650.0 * t) * math.exp(-t * 48.0) * 0.85
            if t > 0.045:
                dt = t - 0.045
                s += math.sin(2.0 * math.pi * 1120.0 * dt) * math.exp(-dt * 38.0) * 0.95
        else:
            s = math.sin(2.0 * math.pi * 2100.0 * t) * math.exp(-t * 72.0) * 0.85
        raw[i] = s
    return raw


def gen_bullet_whiz() -> list[float]:
    rng = random.Random(7710)
    n = int(SAMPLE_RATE * 0.28)
    raw = [0.0] * n
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-((t - 0.08) / 0.045) ** 2)
        crack = rng.uniform(-1.0, 1.0) * math.exp(-abs(t - 0.06) * 140.0) * 1.1
        zip_tone = math.sin(2.0 * math.pi * (1800.0 - 1100.0 * (t / 0.28)) * t) * env * 0.6
        raw[i] = crack + zip_tone
    return raw


def gen_footstep(seed: int = 7711) -> list[float]:
    rng = random.Random(seed)
    n = int(SAMPLE_RATE * 0.16)
    raw = [0.0] * n
    for i in range(n):
        t = i / SAMPLE_RATE
        thud = math.sin(2.0 * math.pi * (115.0 * math.exp(-t * 22.0) + 45.0) * t) * math.exp(-t * 28.0) * 0.8
        gravel = rng.uniform(-1.0, 1.0) * math.exp(-t * 34.0) * 0.65
        raw[i] = thud + gravel
    return lowpass(raw, 1300.0)


def gen_radio_beep() -> list[float]:
    rng = random.Random(7712)
    n = int(SAMPLE_RATE * 0.22)
    raw = [0.0] * n
    for i in range(n):
        t = i / SAMPLE_RATE
        squelch = rng.uniform(-1.0, 1.0) * math.exp(-t * 26.0) * 0.35
        tone = math.sin(2.0 * math.pi * 1240.0 * t) * (1.0 if 0.02 < t < 0.13 else 0.0) * 0.45
        raw[i] = squelch + tone
    return raw


def gen_ui_click() -> list[float]:
    n = int(SAMPLE_RATE * 0.06)
    return [math.sin(2.0 * math.pi * 1480.0 * (i / SAMPLE_RATE)) * math.exp(-(i / SAMPLE_RATE) * 95.0) * 0.7 for i in range(n)]


def gen_revive_chime() -> list[float]:
    n = int(SAMPLE_RATE * 0.55)
    raw = [0.0] * n
    notes = [(0.0, 440.0), (0.14, 554.37), (0.28, 659.25)]
    for i in range(n):
        t = i / SAMPLE_RATE
        s = 0.0
        for st, f in notes:
            if t >= st:
                dt = t - st
                s += math.sin(2.0 * math.pi * f * dt) * math.exp(-dt * 7.5) * 0.45
        raw[i] = s
    return raw


def gen_jungle_ambience() -> list[float]:
    rng = random.Random(7713)
    dur = 6.0
    n = int(SAMPLE_RATE * dur)
    wind = [rng.uniform(-1.0, 1.0) * 0.22 for _ in range(n)]
    wind = lowpass(wind, 380.0)
    out = [0.0] * n
    for i in range(n):
        t = i / SAMPLE_RATE
        cicada_mod = 0.5 + 0.5 * math.sin(2.0 * math.pi * 3.5 * t)
        cicada = math.sin(2.0 * math.pi * 3850.0 * t) * cicada_mod * 0.028
        rumble = math.sin(2.0 * math.pi * 44.0 * t) * (0.04 + 0.03 * math.sin(2.0 * math.pi * 0.35 * t))
        fade = min(1.0, t / 0.3, (dur - t) / 0.3)
        out[i] = (wind[i] + cicada + rumble) * (0.7 + 0.3 * fade)
    return out


def gen_music_stem(combat: bool = False) -> list[float]:
    """Generate a seamless loopable heroic military tension/combat stem (D minor / Dorian)."""
    dur = 8.0
    n = int(SAMPLE_RATE * dur)
    out = [0.0] * n
    roots = [73.42, 58.27, 65.41, 55.00]
    for i in range(n):
        t = i / SAMPLE_RATE
        bar = int(t // 2.0) % 4
        bt = t % 2.0
        f0 = roots[bar]
        pad = (
            math.sin(2.0 * math.pi * f0 * t) * 0.32
            + math.sin(2.0 * math.pi * (f0 * 2.0) * t) * 0.16
            + math.sin(2.0 * math.pi * (f0 * 3.0) * t) * 0.07
        )
        step_t = t % 0.5
        pulse = math.sin(2.0 * math.pi * (f0 * 1.0) * step_t) * math.exp(-step_t * 7.0) * (0.48 if combat else 0.18)
        s = pad * (0.45 if combat else 0.35) + pulse
        if combat:
            beat_t = t % 0.25
            drum = math.sin(2.0 * math.pi * (96.0 * math.exp(-beat_t * 22.0) + 38.0) * beat_t) * math.exp(-beat_t * 16.0)
            accent = 0.72 if (int(t / 0.25) % 4 in (0, 2)) else 0.32
            horn = math.sin(2.0 * math.pi * (f0 * 4.0) * t) * math.exp(-bt * 1.4) * 0.22
            s += drum * accent + horn
        out[i] = s
    return lowpass(out, 2400.0 if combat else 1200.0)


# ==============================================================================
# NEW STUDIO DSP SURFACE IMPACTS, FOLEY & WEAPON MECHANICS
# ==============================================================================

def gen_impact_wood() -> list[float]:
    """Sharp hardwood timber/bark splinter crack & solid hollow wood knock."""
    rng = random.Random(7801)
    n = int(SAMPLE_RATE * 0.34)
    knock = [0.0] * n
    splinter = [0.0] * n

    # Solid damped timber resonance knock
    add_modal_burst(
        knock, 0.000, 0.16,
        [(235.0, 0.95, 32.0), (475.0, 0.65, 42.0), (890.0, 0.38, 62.0)],
        0.45, 78.0, rng,
    )
    # Staggered dry wood-fiber splinter snaps
    for st, amp, freq in ((0.000, 0.90, 2250.0), (0.015, 0.68, 3150.0), (0.036, 0.52, 2680.0), (0.072, 0.32, 3650.0)):
        add_modal_burst(
            splinter, st, 0.055,
            [(freq, amp * 0.42, 110.0), (freq * 1.48, amp * 0.25, 145.0)],
            amp * 0.95, 130.0, rng,
        )

    splinter_bp = biquad_filter(splinter, "bp", 2500.0, 0.85)
    knock_lp = biquad_filter(knock, "lp", 1700.0, 0.75)
    return [knock_lp[i] * 0.95 + splinter_bp[i] * 1.05 for i in range(n)]


def gen_impact_rock() -> list[float]:
    """Crisp limestone/granite chip + tumbling grit + realistic metallic ricochet zing."""
    rng = random.Random(7802)
    n = int(SAMPLE_RATE * 0.48)
    chip = [0.0] * n
    zing = [0.0] * n

    # Hard stone fracture crack
    add_modal_burst(
        chip, 0.000, 0.085,
        [(360.0, 0.55, 52.0), (1450.0, 0.45, 88.0), (3180.0, 0.48, 115.0)],
        1.15, 92.0, rng,
    )
    # Tumbling chipped stone pebbles
    for st, amp in ((0.068, 0.28), (0.122, 0.22), (0.184, 0.16), (0.245, 0.10)):
        add_modal_burst(
            chip, st, 0.030,
            [(2800.0 + st * 4000.0, amp * 0.35, 150.0)],
            amp * 0.75, 165.0, rng,
        )

    # Phase-continuous ricochet spinning-bullet ZING tail
    phase1 = 0.0
    phase2 = 0.0
    for i in range(n):
        t = i / float(SAMPLE_RATE)
        if t < 0.008:
            continue
        dt = t - 0.008
        spin_fm = math.sin(2.0 * math.pi * 44.0 * dt) * 145.0 * math.exp(-dt * 4.0)
        freq = 1420.0 + 2350.0 * math.exp(-dt * 5.8) + spin_fm
        phase1 += 2.0 * math.pi * freq / SAMPLE_RATE
        phase2 += 2.0 * math.pi * (freq * 1.78) / SAMPLE_RATE
        env = min(1.0, dt / 0.012) * math.exp(-dt * 7.2)
        zing[i] = (math.sin(phase1) * 0.55 + math.sin(phase2) * 0.18) * env

    chip_hp = biquad_filter(chip, "hp", 320.0, 0.707)
    return [chip_hp[i] * 0.95 + zing[i] * 0.78 for i in range(n)]


def gen_impact_dirt() -> list[float]:
    """Dense red laterite earth thud + soft falling soil clods & grit."""
    rng = random.Random(7803)
    n = int(SAMPLE_RATE * 0.36)
    pn = pink_noise(n, rng)
    thud = [0.0] * n
    grit = [0.0] * n

    phase = 0.0
    for i in range(n):
        t = i / float(SAMPLE_RATE)
        f = 92.0 * math.exp(-t * 30.0) + 40.0
        phase += 2.0 * math.pi * f / SAMPLE_RATE
        env = min(1.0, t / 0.0025) * math.exp(-t * 23.0)
        thud[i] = (math.sin(phase) * 1.15 + pn[i] * 1.1) * env

    # Falling laterite soil clods & dry grit spray
    for st, amp, dec in ((0.012, 0.65, 34.0), (0.055, 0.42, 26.0), (0.115, 0.30, 22.0), (0.185, 0.20, 24.0)):
        add_modal_burst(grit, st, 0.095, [], amp, dec, rng)

    thud_lp = biquad_filter(thud, "lp", 760.0, 0.75)
    grit_bp = biquad_filter(grit, "bp", 1750.0, 0.72)
    return [thud_lp[i] * 1.15 + grit_bp[i] * 0.72 for i in range(n)]


def gen_impact_metal() -> list[float]:
    """Resonant steel armor clang + short piercing high-frequency ricochet."""
    rng = random.Random(7804)
    n = int(SAMPLE_RATE * 0.54)
    clang = [0.0] * n
    ricochet = [0.0] * n

    # Inharmonic steel plate modal partials
    add_modal_burst(
        clang, 0.000, 0.50,
        [
            (690.0, 0.65, 9.5),
            (1340.0, 0.72, 12.0),
            (2180.0, 0.68, 16.5),
            (3510.0, 0.52, 24.0),
            (5240.0, 0.34, 34.0),
        ],
        0.95, 135.0, rng,
    )

    # Short bright metallic ricochet zip
    phase = 0.0
    for i in range(n):
        t = i / float(SAMPLE_RATE)
        if t < 0.006 or t > 0.24:
            continue
        dt = t - 0.006
        freq = 2280.0 + 2420.0 * math.exp(-dt * 12.5) + math.sin(2.0 * math.pi * 58.0 * dt) * 110.0
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        env = min(1.0, dt / 0.008) * math.exp(-dt * 14.0)
        ricochet[i] = math.sin(phase) * env * 0.42

    clang_hp = biquad_filter(clang, "hp", 360.0, 0.707)
    return [clang_hp[i] * 0.92 + ricochet[i] * 0.80 for i in range(n)]


def gen_impact_foliage() -> list[float]:
    """Crisp tropical leaf whip slash & dry twig snap."""
    rng = random.Random(7805)
    n = int(SAMPLE_RATE * 0.25)
    whip = [0.0] * n
    twig = [0.0] * n

    for i in range(n):
        t = i / float(SAMPLE_RATE)
        # Fast frond whip envelope
        env = min(1.0, t / 0.004) * math.exp(-t * 24.0)
        whip[i] = rng.uniform(-1.0, 1.0) * env

    # Dry bamboo / twig snap double-crack
    add_modal_burst(
        twig, 0.005, 0.042,
        [(2380.0, 0.55, 135.0), (3920.0, 0.42, 165.0)],
        0.95, 165.0, rng,
    )
    add_modal_burst(
        twig, 0.029, 0.036,
        [(2750.0, 0.40, 145.0), (4350.0, 0.28, 175.0)],
        0.65, 175.0, rng,
    )

    whip_bp = biquad_filter(whip, "bp", 3400.0, 0.78)
    twig_bp = biquad_filter(twig, "bp", 2850.0, 1.05)
    return [whip_bp[i] * 0.92 + twig_bp[i] * 0.95 for i in range(n)]


def gen_impact_water() -> list[float]:
    """Filtered bullet water-entry plop (Minnaert bubble sweep) & splash spray."""
    rng = random.Random(7806)
    n = int(SAMPLE_RATE * 0.36)
    plop = [0.0] * n
    spray = [0.0] * n

    phase = 0.0
    for i in range(n):
        t = i / float(SAMPLE_RATE)
        # Ascending cavity-collapse water plop (185 Hz -> 560 Hz)
        freq = 185.0 + 375.0 * (1.0 - math.exp(-t * 48.0))
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        env = min(1.0, t / 0.003) * math.exp(-t * 36.0)
        plop[i] = math.sin(phase) * env * 0.95

        # Filtered splash spray rising slightly after entry
        sp_env = min(1.0, max(0.0, t - 0.008) / 0.020) * math.exp(-max(0.0, t - 0.022) * 11.5)
        spray[i] = rng.uniform(-1.0, 1.0) * sp_env

    # Secondary droplet blips
    for st, f0 in ((0.125, 1180.0), (0.195, 1520.0)):
        add_modal_burst(plop, st, 0.035, [(f0, 0.22, 85.0)], 0.0, 100.0, rng)

    spray_bp = biquad_filter(spray, "bp", 2200.0, 0.62)
    return [plop[i] * 0.85 + spray_bp[i] * 1.05 for i in range(n)]


def gen_foliage_rustle() -> list[float]:
    """Soft brush & elephant-grass rustling for walking/crawling in jungle undergrowth."""
    rng = random.Random(7807)
    n = int(SAMPLE_RATE * 0.46)
    pn = pink_noise(n, rng)
    swish = [0.0] * n
    crackle = [0.0] * n

    for i in range(n):
        t = i / float(SAMPLE_RATE)
        # Two natural overlapping grass-brushing swells
        w1 = math.exp(-((t - 0.12) / 0.075) ** 2) * 0.95
        w2 = math.exp(-((t - 0.28) / 0.095) ** 2) * 0.78
        mod = 0.75 + 0.25 * math.sin(2.0 * math.pi * 19.0 * t)
        swish[i] = (pn[i] * 0.85 + rng.uniform(-0.55, 0.55)) * (w1 + w2) * mod

    # Delicate dry leaf micro-crackles
    for st in (0.06, 0.11, 0.16, 0.23, 0.29, 0.34, 0.39):
        add_modal_burst(crackle, st, 0.016, [], rng.uniform(0.18, 0.34), 210.0, rng)

    swish_bp = biquad_filter(swish, "bp", 2300.0, 0.62)
    crackle_hp = biquad_filter(crackle, "hp", 2800.0, 0.8)
    return [swish_bp[i] * 0.95 + crackle_hp[i] * 0.42 for i in range(n)]


def gen_shell_casing() -> list[float]:
    """Delicate brass/lacquered-steel 7.62mm shell casing tink-tink bouncing on dirt/stone."""
    rng = random.Random(7808)
    n = int(SAMPLE_RATE * 0.40)
    raw = [0.0] * n

    # 4 diminishing gravity bounces with high thin-walled metallic cylinder chime modes
    bounces = [
        (0.005, 1.00, 1.00),
        (0.146, 0.64, 1.03),
        (0.240, 0.40, 0.98),
        (0.305, 0.22, 1.05),
    ]
    for st, amp, p_mul in bounces:
        add_modal_burst(
            raw, st, 0.075,
            [
                (4480.0 * p_mul, amp * 0.58, 62.0),
                (6790.0 * p_mul, amp * 0.48, 78.0),
                (8540.0 * p_mul, amp * 0.34, 96.0),
            ],
            amp * 0.24, 240.0, rng,
        )

    return biquad_filter(raw, "hp", 2400.0, 0.707)


def gen_fire_selector() -> list[float]:
    """Crisp stamped-steel AK fire selector lever scrape & positive detent clack."""
    rng = random.Random(7809)
    n = int(SAMPLE_RATE * 0.19)
    scrape = [0.0] * n
    clack = [0.0] * n

    # Brief stamped-steel dust-cover scrape before detent drop
    for i in range(n):
        t = i / float(SAMPLE_RATE)
        if 0.002 <= t <= 0.028:
            u = (t - 0.002) / 0.026
            env = math.sin(u * math.pi)
            scrape[i] = rng.uniform(-1.0, 1.0) * env * 0.45

    # Sharp spring-steel lever snap into receiver detent notch
    add_modal_burst(
        clack, 0.028, 0.095,
        [
            (1480.0, 0.75, 68.0),
            (2940.0, 0.68, 86.0),
            (4880.0, 0.52, 112.0),
            (6950.0, 0.28, 145.0),
        ],
        0.72, 175.0, rng,
    )
    # Tiny secondary spring settle tick
    add_modal_burst(
        clack, 0.056, 0.035,
        [(3420.0, 0.24, 130.0), (5450.0, 0.18, 165.0)],
        0.18, 220.0, rng,
    )

    scrape_bp = biquad_filter(scrape, "bp", 3600.0, 1.2)
    clack_hp = biquad_filter(clack, "hp", 950.0, 0.707)
    return [scrape_bp[i] * 0.55 + clack_hp[i] * 1.05 for i in range(n)]


def gen_bandage() -> list[float]:
    """Tactile cotton field-dressing wrapping strokes & crisp cloth tape tear."""
    rng = random.Random(7810)
    n = int(SAMPLE_RATE * 0.70)
    pn = pink_noise(n, rng)
    wrap = [0.0] * n
    tear = [0.0] * n

    for i in range(n):
        t = i / float(SAMPLE_RATE)
        # Two smooth woven-cloth wrapping pulls
        w1 = math.exp(-((t - 0.12) / 0.072) ** 2) * 0.92
        w2 = math.exp(-((t - 0.35) / 0.078) ** 2) * 0.85
        weave_mod = 0.78 + 0.22 * math.sin(2.0 * math.pi * 26.0 * t)
        wrap[i] = (pn[i] * 0.95 + rng.uniform(-0.4, 0.4)) * (w1 + w2) * weave_mod

        # Crisp cotton gauze / adhesive tear at t=0.49..0.64s
        if 0.49 <= t <= 0.64:
            u = (t - 0.49) / 0.15
            t_env = max(0.0, math.sin(u * math.pi)) ** 0.75
            rip_grain = 0.55 + 0.45 * abs(math.sin(2.0 * math.pi * (42.0 + 38.0 * u) * u))
            tear[i] = rng.uniform(-1.0, 1.0) * t_env * rip_grain * 1.25

    wrap_bp = biquad_filter(wrap, "bp", 1550.0, 0.65)
    tear_bp = biquad_filter(tear, "bp", 3350.0, 0.85)
    return [wrap_bp[i] * 0.95 + tear_bp[i] * 0.88 for i in range(n)]


def gen_grenade_pin() -> list[float]:
    """Sharp metallic F1 grenade cotter-pin pull clink + spring lever release ping."""
    rng = random.Random(7811)
    n = int(SAMPLE_RATE * 0.38)
    scrape = [0.0] * n
    metal = [0.0] * n

    # Steel pin dragging through fuse lug
    for i in range(n):
        t = i / float(SAMPLE_RATE)
        if 0.010 <= t <= 0.076:
            u = (t - 0.010) / 0.066
            env = math.sin(u * math.pi) * (0.65 + 0.35 * math.sin(2.0 * math.pi * 65.0 * u))
            scrape[i] = rng.uniform(-1.0, 1.0) * env * 0.65

    # Ring snapping free (t=0.078s)
    add_modal_burst(
        metal, 0.078, 0.085,
        [(3450.0, 0.62, 68.0), (5620.0, 0.48, 86.0), (7480.0, 0.32, 112.0)],
        0.48, 175.0, rng,
    )
    # Iconic safety spoon/lever metallic spring PING (t=0.205s)
    add_modal_burst(
        metal, 0.205, 0.155,
        [(2820.0, 0.72, 26.0), (4940.0, 0.56, 36.0), (6850.0, 0.36, 52.0)],
        0.35, 190.0, rng,
    )

    scrape_hp = biquad_filter(scrape, "hp", 2400.0, 0.75)
    metal_hp = biquad_filter(metal, "hp", 1400.0, 0.707)
    return [scrape_hp[i] * 0.52 + metal_hp[i] * 1.02 for i in range(n)]


def gen_ping() -> list[float]:
    """Subtle modern military tactical ping confirmation double-tick."""
    n = int(SAMPLE_RATE * 0.24)
    raw = [0.0] * n
    for i in range(n):
        t = i / float(SAMPLE_RATE)
        # First clean tactile micro-tick (1560 Hz)
        s = (
            math.sin(2.0 * math.pi * 1560.0 * t) * 0.72
            + math.sin(2.0 * math.pi * 3120.0 * t) * 0.20
        ) * min(1.0, t / 0.0018) * math.exp(-t * 58.0)
        # Second crisp fifth-harmonic confirmation resonance (2340 Hz)
        if t >= 0.044:
            dt = t - 0.044
            s += (
                math.sin(2.0 * math.pi * 2340.0 * dt) * 0.85
                + math.sin(2.0 * math.pi * 4680.0 * dt) * 0.18
            ) * min(1.0, dt / 0.0022) * math.exp(-dt * 24.0)
        raw[i] = s
    return biquad_filter(raw, "hp", 500.0, 0.707)


def gen_reload_m79() -> list[float]:
    """M79 Break-Action Reload: hinge crack open + spent 40mm shell eject
    + fresh 40mm hollow barrel thump + snap shut lock.
    """
    rng = random.Random(7812)
    n = int(SAMPLE_RATE * 1.08)
    raw = [0.0] * n
    slide = [0.0] * n

    # 1. Thumb latch click & break-action hinge crack open (0.04s)
    add_modal_burst(
        raw, 0.04, 0.075,
        [(1420.0, 0.55, 78.0), (2680.0, 0.48, 95.0), (4150.0, 0.30, 125.0)],
        0.48, 130.0, rng,
    )
    add_modal_burst(
        raw, 0.095, 0.09,
        [(340.0, 0.52, 34.0), (780.0, 0.36, 48.0)],
        0.34, 85.0, rng,
    )

    # 2. Spent 40mm aluminum casing sliding & popping out (0.25-0.40s)
    for i in range(int(0.24 * SAMPLE_RATE), int(0.36 * SAMPLE_RATE)):
        u = (i - int(0.24 * SAMPLE_RATE)) / float(int(0.12 * SAMPLE_RATE))
        slide[i] += rng.uniform(-1.0, 1.0) * math.sin(u * math.pi) * 0.42
    add_modal_burst(
        raw, 0.34, 0.08,
        [(1880.0, 0.40, 48.0), (3420.0, 0.32, 68.0), (5450.0, 0.20, 92.0)],
        0.22, 160.0, rng,
    )

    # 3. Fresh 40mm grenade dropping into hollow aluminum tube (0.55s)
    for i in range(int(0.51 * SAMPLE_RATE), int(0.60 * SAMPLE_RATE)):
        u = (i - int(0.51 * SAMPLE_RATE)) / float(int(0.09 * SAMPLE_RATE))
        slide[i] += rng.uniform(-1.0, 1.0) * math.sin(u * math.pi) * 0.35
    add_modal_burst(
        raw, 0.58, 0.13,
        [(188.0, 0.85, 22.0), (392.0, 0.52, 32.0), (760.0, 0.28, 48.0)],
        0.30, 95.0, rng,
    )

    # 4. Break-action snapping solidly shut & latch lock (0.83s)
    add_modal_burst(
        raw, 0.83, 0.14,
        [(265.0, 0.72, 30.0), (1560.0, 0.68, 65.0), (2980.0, 0.58, 88.0), (4720.0, 0.36, 118.0)],
        0.65, 125.0, rng,
    )

    slide_bp = biquad_filter(slide, "bp", 2400.0, 1.1)
    return [raw[i] + slide_bp[i] * 0.75 for i in range(n)]


def gen_reload_b41() -> list[float]:
    """B41 (RPG-7) Reload: PG-7 fin contact clink + deep hollow steel tube slide
    + locking notch seat clunk + hammer cock click.
    """
    rng = random.Random(7813)
    n = int(SAMPLE_RATE * 1.08)
    raw = [0.0] * n
    tube_slide = [0.0] * n

    # 1. Booster fins contacting steel muzzle rim (0.05s)
    add_modal_burst(
        raw, 0.05, 0.085,
        [(1650.0, 0.48, 52.0), (3140.0, 0.42, 74.0), (4920.0, 0.24, 105.0)],
        0.34, 150.0, rng,
    )

    # 2. Hollow steel launch-tube slide (0.17-0.61s) with resonant downward air/metal pitch
    phase_res = 0.0
    i_start = int(0.17 * SAMPLE_RATE)
    i_end = int(0.61 * SAMPLE_RATE)
    span = max(1, i_end - i_start)
    for i in range(i_start, i_end):
        u = (i - i_start) / float(span)
        env = max(0.0, math.sin(u * math.pi)) ** 0.65
        f_tube = 460.0 - 210.0 * u
        phase_res += 2.0 * math.pi * f_tube / SAMPLE_RATE
        tube_slide[i] = (rng.uniform(-1.0, 1.0) * 0.75 + math.sin(phase_res) * 0.38) * env

    # 3. Heavy locking notch alignment clunk-click (0.67s)
    add_modal_burst(
        raw, 0.67, 0.14,
        [(210.0, 0.85, 24.0), (540.0, 0.48, 36.0), (1920.0, 0.62, 68.0), (3480.0, 0.46, 92.0)],
        0.58, 120.0, rng,
    )

    # 4. External hammer cocking crisp spring click (0.87s)
    add_modal_burst(
        raw, 0.87, 0.085,
        [(2450.0, 0.64, 82.0), (4320.0, 0.52, 108.0), (6200.0, 0.28, 140.0)],
        0.44, 175.0, rng,
    )

    slide_bp = biquad_filter(tube_slide, "bp", 950.0, 0.9)
    slide_hi = biquad_filter(tube_slide, "bp", 2850.0, 1.4)
    return [raw[i] + slide_bp[i] * 0.72 + slide_hi[i] * 0.32 for i in range(n)]


def main() -> int:
    # Tuple format: (samples, drive, target_peak, fade_edges)
    assets: dict[str, tuple[list[float], float, float, bool]] = {
        # --- 21 Existing Core WAV Filenames (100% Backward Compatible) ---
        "sfx_akm_shot.wav": (gen_akm_shot(), 1.52, 0.94, True),
        "sfx_rpd_shot.wav": (gen_rpd_shot(), 1.48, 0.94, True),
        "sfx_b41_launch.wav": (gen_b41_launch(), 1.38, 0.94, True),
        "sfx_m79_shot.wav": (gen_m79_thump(), 1.24, 0.93, True),
        "sfx_k54_shot.wav": (gen_k54_shot(), 1.44, 0.93, True),
        "sfx_tank_cannon.wav": (gen_tank_cannon(), 1.20, 0.94, True),
        "sfx_explosion_heavy.wav": (gen_explosion(7707, 1.65), 1.22, 0.94, True),
        "sfx_explosion_frag.wav": (gen_explosion(7799, 1.1), 1.22, 0.94, True),
        "sfx_mortar_whistle.wav": (gen_mortar_whistle(), 1.10, 0.90, True),
        "sfx_reload.wav": (gen_reload_clack(), 1.15, 0.90, True),
        "sfx_hitmarker.wav": (gen_hitmarker(False, False), 1.05, 0.90, True),
        "sfx_hitmarker_kill.wav": (gen_hitmarker(True, False), 1.08, 0.92, True),
        "sfx_hitmarker_headshot.wav": (gen_hitmarker(True, True), 1.08, 0.92, True),
        "sfx_bullet_whiz.wav": (gen_bullet_whiz(), 1.18, 0.92, True),
        "sfx_footstep.wav": (gen_footstep(7711), 1.15, 0.88, True),
        "sfx_radio_beep.wav": (gen_radio_beep(), 1.05, 0.88, True),
        "sfx_ui_click.wav": (gen_ui_click(), 1.02, 0.86, True),
        "sfx_revive_done.wav": (gen_revive_chime(), 1.04, 0.88, True),
        "amb_jungle_border.wav": (gen_jungle_ambience(), 1.05, 0.82, False),
        "mus_stealth_loop.wav": (gen_music_stem(False), 1.08, 0.86, False),
        "mus_combat_loop.wav": (gen_music_stem(True), 1.15, 0.90, False),
        # --- New Studio DSP Surface Impact, Foley & Reload WAVs ---
        "sfx_impact_wood.wav": (gen_impact_wood(), 1.28, 0.92, True),
        "sfx_impact_rock.wav": (gen_impact_rock(), 1.26, 0.92, True),
        "sfx_impact_dirt.wav": (gen_impact_dirt(), 1.26, 0.92, True),
        "sfx_impact_metal.wav": (gen_impact_metal(), 1.22, 0.92, True),
        "sfx_impact_foliage.wav": (gen_impact_foliage(), 1.18, 0.90, True),
        "sfx_impact_water.wav": (gen_impact_water(), 1.14, 0.90, True),
        "sfx_foliage_rustle.wav": (gen_foliage_rustle(), 1.08, 0.86, True),
        "sfx_shell_casing.wav": (gen_shell_casing(), 1.05, 0.86, True),
        "sfx_fire_selector.wav": (gen_fire_selector(), 1.16, 0.90, True),
        "sfx_bandage.wav": (gen_bandage(), 1.08, 0.86, True),
        "sfx_grenade_pin.wav": (gen_grenade_pin(), 1.12, 0.90, True),
        "sfx_ping.wav": (gen_ping(), 1.04, 0.88, True),
        "sfx_reload_m79.wav": (gen_reload_m79(), 1.18, 0.92, True),
        "sfx_reload_b41.wav": (gen_reload_b41(), 1.18, 0.92, True),
    }

    total_bytes = 0
    for fname, (samples, drive, peak, fade) in assets.items():
        nbytes = save_wav(fname, samples, SAMPLE_RATE, drive, peak, fade)
        total_bytes += nbytes
        print(f"[AUDIO] Generated {fname} ({len(samples)} samples, {nbytes / 1024.0:.1f} KB)")
    print(f"[PASS] Generated {len(assets)} Studio DSP WAV audio files ({total_bytes / 1024.0:.1f} KB total) into {OUT_DIR}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
