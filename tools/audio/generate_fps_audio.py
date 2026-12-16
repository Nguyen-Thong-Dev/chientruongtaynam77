#!/usr/bin/env python3
"""Studio DSP Procedural Military Audio Synthesizer for Chien Truong Tay Nam 77-79.
Generates crisp, punchy, layered 16-bit PCM WAV SFX, ambience, and adaptive music stems.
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


def save_wav(filename: str, samples: list[float], sr: int = SAMPLE_RATE) -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, filename)
    # Soft-clip limiter & normalize ceiling to -0.5 dB
    peak = max((abs(s) for s in samples), default=1e-6)
    scale = 0.92 / peak if peak > 0.92 else 1.0
    pcm = bytearray()
    for s in samples:
        v = math.tanh(s * scale * 1.15) * 0.95
        pcm += struct.pack("<h", int(clamp(v) * 32767.0))
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        wf.writeframes(pcm)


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


def add_reverb(samples: list[float], delays_ms: list[int], decay: float = 0.35, sr: int = SAMPLE_RATE) -> list[float]:
    out = list(samples)
    for d_ms in delays_ms:
        d = int(sr * d_ms / 1000.0)
        for i in range(d, len(out)):
            out[i] += out[i - d] * decay
        decay *= 0.72
    return out


def gen_akm_shot() -> list[float]:
    rng = random.Random(7701)
    n = int(SAMPLE_RATE * 0.55)
    raw = [0.0] * n
    for i in range(n):
        t = i / SAMPLE_RATE
        # Punchy 7.62mm transient crack + chest thump + steel bolt clack + jungle slapback
        thump = math.sin(2.0 * math.pi * (165.0 * math.exp(-t * 28.0) + 42.0) * t) * math.exp(-t * 24.0) * 1.25
        crack = (rng.uniform(-1.0, 1.0)) * math.exp(-t * 36.0) * 1.4
        body = (rng.uniform(-1.0, 1.0)) * math.exp(-t * 11.0) * 0.65
        bolt = math.sin(2.0 * math.pi * 2350.0 * t) * math.exp(-abs(t - 0.042) * 190.0) * 0.32
        raw[i] = thump + crack + body + bolt
    tail = lowpass(raw, 1400.0)
    mixed = [raw[i] * 0.58 + tail[i] * 0.55 for i in range(n)]
    return add_reverb(mixed, [37, 89, 149], 0.28)


def gen_rpd_shot() -> list[float]:
    rng = random.Random(7702)
    n = int(SAMPLE_RATE * 0.45)
    raw = [0.0] * n
    for i in range(n):
        t = i / SAMPLE_RATE
        thump = math.sin(2.0 * math.pi * (135.0 * math.exp(-t * 24.0) + 38.0) * t) * math.exp(-t * 20.0) * 1.35
        bark = (rng.uniform(-1.0, 1.0)) * math.exp(-t * 28.0) * 1.3
        belt = math.sin(2.0 * math.pi * 1780.0 * t) * math.exp(-abs(t - 0.03) * 220.0) * 0.28
        raw[i] = thump + bark + belt
    lp = lowpass(raw, 1850.0)
    return add_reverb(lp, [43, 97], 0.25)


def gen_b41_launch() -> list[float]:
    rng = random.Random(7703)
    n = int(SAMPLE_RATE * 1.1)
    raw = [0.0] * n
    for i in range(n):
        t = i / SAMPLE_RATE
        pop = math.sin(2.0 * math.pi * (110.0 * math.exp(-t * 14.0) + 32.0) * t) * math.exp(-t * 15.0) * 1.5
        whoosh_env = math.sin(min(t / 0.14, 1.0) * math.pi * 0.5) * math.exp(-t * 2.6)
        whoosh = rng.uniform(-1.0, 1.0) * whoosh_env * 1.15
        roar = math.sin(2.0 * math.pi * 78.0 * t + rng.uniform(-0.3, 0.3)) * whoosh_env * 0.5
        raw[i] = pop + whoosh + roar
    return lowpass(add_reverb(raw, [61, 131], 0.30), 2200.0)


def gen_m79_thump() -> list[float]:
    rng = random.Random(7704)
    n = int(SAMPLE_RATE * 0.52)
    raw = [0.0] * n
    for i in range(n):
        t = i / SAMPLE_RATE
        # Iconic M79 hollow aluminum tube "bloop/thoomp"
        tube = math.sin(2.0 * math.pi * (245.0 * math.exp(-t * 16.0) + 92.0) * t) * math.exp(-t * 13.0) * 1.4
        harmonic = math.sin(2.0 * math.pi * 410.0 * t) * math.exp(-t * 24.0) * 0.45
        puff = rng.uniform(-1.0, 1.0) * math.exp(-t * 22.0) * 0.55
        raw[i] = tube + harmonic + puff
    return add_reverb(lowpass(raw, 1600.0), [41, 88], 0.24)


def gen_k54_shot() -> list[float]:
    rng = random.Random(7705)
    n = int(SAMPLE_RATE * 0.38)
    raw = [0.0] * n
    for i in range(n):
        t = i / SAMPLE_RATE
        snap = rng.uniform(-1.0, 1.0) * math.exp(-t * 48.0) * 1.35
        body = math.sin(2.0 * math.pi * (280.0 * math.exp(-t * 35.0) + 85.0) * t) * math.exp(-t * 30.0) * 0.9
        raw[i] = snap + body
    return add_reverb(raw, [31, 73], 0.22)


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
        # Descending Doppler pitch shriek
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
            # Crisp helmet ping + crunch
            s = math.sin(2.0 * math.pi * 2950.0 * t) * math.exp(-t * 40.0) * 0.95
            s += math.sin(2.0 * math.pi * 4320.0 * t) * math.exp(-t * 55.0) * 0.55
        elif kill:
            # Deep tactile confirmation double-tick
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
        # Soft tropical wind + subtle distant cicada pulse + low war horizon rumble
        cicada_mod = 0.5 + 0.5 * math.sin(2.0 * math.pi * 3.5 * t)
        cicada = math.sin(2.0 * math.pi * 3850.0 * t) * cicada_mod * 0.028
        rumble = math.sin(2.0 * math.pi * 44.0 * t) * (0.04 + 0.03 * math.sin(2.0 * math.pi * 0.35 * t))
        # Seamless loop crossfade edges
        fade = min(1.0, t / 0.3, (dur - t) / 0.3)
        out[i] = (wind[i] + cicada + rumble) * (0.7 + 0.3 * fade)
    return out


def gen_music_stem(combat: bool = False) -> list[float]:
    """Generate a seamless loopable heroic military tension/combat stem (D minor / Dorian)."""
    dur = 8.0
    n = int(SAMPLE_RATE * dur)
    out = [0.0] * n
    # Bass progression in D minor: D2, Bb1, C2, A1 (2s each)
    roots = [73.42, 58.27, 65.41, 55.00]
    for i in range(n):
        t = i / SAMPLE_RATE
        bar = int(t // 2.0) % 4
        bt = t % 2.0
        f0 = roots[bar]
        # Warm cinematic cello/brass drone
        pad = (
            math.sin(2.0 * math.pi * f0 * t) * 0.32
            + math.sin(2.0 * math.pi * (f0 * 2.0) * t) * 0.16
            + math.sin(2.0 * math.pi * (f0 * 3.0) * t) * 0.07
        )
        # Subtle pulse
        step_t = t % 0.5
        pulse = math.sin(2.0 * math.pi * (f0 * 1.0) * step_t) * math.exp(-step_t * 7.0) * (0.48 if combat else 0.18)
        s = pad * (0.45 if combat else 0.35) + pulse
        if combat:
            # Driving tactical war drums (taiko/snare cadence)
            beat_t = t % 0.25
            drum = math.sin(2.0 * math.pi * (96.0 * math.exp(-beat_t * 22.0) + 38.0) * beat_t) * math.exp(-beat_t * 16.0)
            accent = 0.72 if (int(t / 0.25) % 4 in (0, 2)) else 0.32
            # Heroic minor fifth horn motif on bar start
            horn = math.sin(2.0 * math.pi * (f0 * 4.0) * t) * math.exp(-bt * 1.4) * 0.22
            s += drum * accent + horn
        out[i] = s
    return lowpass(out, 2400.0 if combat else 1200.0)


def main() -> int:
    assets = {
        "sfx_akm_shot.wav": gen_akm_shot(),
        "sfx_rpd_shot.wav": gen_rpd_shot(),
        "sfx_b41_launch.wav": gen_b41_launch(),
        "sfx_m79_shot.wav": gen_m79_thump(),
        "sfx_k54_shot.wav": gen_k54_shot(),
        "sfx_tank_cannon.wav": gen_tank_cannon(),
        "sfx_explosion_heavy.wav": gen_explosion(7707, 1.65),
        "sfx_explosion_frag.wav": gen_explosion(7799, 1.1),
        "sfx_mortar_whistle.wav": gen_mortar_whistle(),
        "sfx_reload.wav": gen_reload_clack(),
        "sfx_hitmarker.wav": gen_hitmarker(False, False),
        "sfx_hitmarker_kill.wav": gen_hitmarker(True, False),
        "sfx_hitmarker_headshot.wav": gen_hitmarker(True, True),
        "sfx_bullet_whiz.wav": gen_bullet_whiz(),
        "sfx_footstep.wav": gen_footstep(7711),
        "sfx_radio_beep.wav": gen_radio_beep(),
        "sfx_ui_click.wav": gen_ui_click(),
        "sfx_revive_done.wav": gen_revive_chime(),
        "amb_jungle_border.wav": gen_jungle_ambience(),
        "mus_stealth_loop.wav": gen_music_stem(False),
        "mus_combat_loop.wav": gen_music_stem(True),
    }
    for fname, samples in assets.items():
        save_wav(fname, samples)
        print(f"[AUDIO] Generated {fname} ({len(samples)} samples)")
    print(f"[PASS] Generated {len(assets)} Studio DSP WAV audio files into {OUT_DIR}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
