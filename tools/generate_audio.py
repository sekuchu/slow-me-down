#!/usr/bin/env python3
"""Generate every audio asset for SLOW ME DOWN from scratch.

No samples or external libraries: short effects are synthesized and normalized,
loops are built from periodic material so they can run without an audible seam.
Run from the project root:  python tools/generate_audio.py
"""
from __future__ import annotations

import math
import random
import struct
import wave
from pathlib import Path

SR = 44100
OUT = Path(__file__).resolve().parent.parent / "assets" / "audio"
OUT.mkdir(parents=True, exist_ok=True)
TAU = math.tau
random.seed(0x51A0)


def clamp(x: float, lo: float = -1.0, hi: float = 1.0) -> float:
    return max(lo, min(hi, x))


def sine(phase: float) -> float:
    return math.sin(TAU * phase)


def saw(phase: float) -> float:
    return 2.0 * (phase - math.floor(phase + 0.5))


def square(phase: float) -> float:
    return 1.0 if (phase - math.floor(phase)) < 0.5 else -1.0


def tri(phase: float) -> float:
    p = phase - math.floor(phase)
    return 4.0 * abs(p - 0.5) - 1.0


def env(t: float, dur: float, attack: float = 0.008, release: float = 0.08, curve: float = 2.0) -> float:
    if t < 0 or t > dur:
        return 0.0
    if t < attack:
        return t / max(attack, 1e-5)
    if t > dur - release:
        return max(0.0, (dur - t) / max(release, 1e-5)) ** curve
    return 1.0


def exp_env(t: float, dur: float, attack: float = 0.004, decay: float = 4.0) -> float:
    if t < 0 or t > dur:
        return 0.0
    a = min(1.0, t / max(attack, 1e-5))
    return a * math.exp(-decay * (t / max(dur, 1e-5)))


def normalize(data: list[float], peak: float = 0.88) -> list[float]:
    m = max((abs(v) for v in data), default=0.0)
    if m < 1e-9:
        return data
    return [v / m * peak for v in data]


def fade_edges(data: list[float], fade_in: float = 0.003, fade_out: float = 0.02) -> list[float]:
    n = len(data)
    a = max(1, int(fade_in * SR))
    b = max(1, int(fade_out * SR))
    for i in range(min(a, n)):
        data[i] *= i / a
    for i in range(min(b, n)):
        data[n - 1 - i] *= i / b
    return data


def write(name: str, data: list[float], stereo: bool = False, peak: float = 0.9) -> None:
    data = normalize(data, peak)
    data = fade_edges(data)
    path = OUT / f"{name}.wav"
    with wave.open(str(path), "wb") as w:
        w.setnchannels(2 if stereo else 1)
        w.setsampwidth(2)
        w.setframerate(SR)
        if stereo:
            frames = bytearray()
            for v in data:
                s = int(clamp(v) * 32767)
                frames += struct.pack("<hh", s, s)
        else:
            frames = bytearray()
            for v in data:
                frames += struct.pack("<h", int(clamp(v) * 32767))
        w.writeframes(bytes(frames))
    print(f"  {path.name:24s} {len(data)/SR:6.2f}s  {path.stat().st_size/1024:8.1f} KB")


def tone_sweep(dur: float, f0: float, f1: float, kind: str = "sine", gain: float = 0.5, curve: float = 2.0) -> list[float]:
    n = int(dur * SR)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / SR
        f = f0 + (f1 - f0) * ((t / dur) ** curve)
        phase += f / SR
        if kind == "sine":
            v = sine(phase)
        elif kind == "saw":
            v = saw(phase)
        elif kind == "square":
            v = square(phase)
        else:
            v = tri(phase)
        out.append(v * gain * exp_env(t, dur, 0.006, 3.2))
    return out


def noise_burst(dur: float, gain: float = 0.5, lowpass: float = 0.2, decay: float = 6.0) -> list[float]:
    n = int(dur * SR)
    out = []
    lp = 0.0
    for i in range(n):
        t = i / SR
        raw = random.uniform(-1, 1)
        lp += (raw - lp) * lowpass
        out.append(lp * gain * exp_env(t, dur, 0.001, decay))
    return out


def mix(*parts: list[float]) -> list[float]:
    n = max((len(p) for p in parts), default=0)
    out = [0.0] * n
    for p in parts:
        for i, v in enumerate(p):
            out[i] += v
    return out


def seq(duration: float) -> list[float]:
    return [0.0] * int(duration * SR)


def add_at(dst: list[float], src: list[float], start: float, gain: float = 1.0) -> None:
    offset = int(start * SR)
    for i, v in enumerate(src):
        j = offset + i
        if 0 <= j < len(dst):
            dst[j] += v * gain


# ---------------------------------------------------------------------------
# Short effects
# ---------------------------------------------------------------------------

def make_effects() -> None:
    print("SFX")
    n = int(0.07 * SR)
    write("ui_hover", [sine(1300 * i / SR + 180 * (i / n) ** 2) * exp_env(i / SR, 0.07, 0.002, 5) * 0.18 for i in range(n)])

    click = noise_burst(0.035, 0.25, 0.5, 12)
    click += [sine((1700 - 900 * (i / n)) * i / SR) * exp_env(i / SR, 0.07, 0.001, 8) * 0.5 for i in range(n)]
    write("ui_click", click)

    back = tone_sweep(0.15, 680, 320, "tri", 0.35)
    write("ui_back", back)

    for idx, (f0, f1, dur, chord) in enumerate([
        (180, 520, 0.45, [1.0, 1.5, 2.0]),
        (220, 760, 0.60, [1.0, 1.5, 2.0, 2.5]),
        (260, 1100, 0.85, [1.0, 1.25, 1.5, 2.0, 3.0]),
    ], start=1):
        buf = seq(dur + 0.15)
        n = int(dur * SR)
        for i in range(n):
            t = i / SR
            p = (f0 + (f1 - f0) * (t / dur) ** 1.7) * t
            v = 0.0
            for k, h in enumerate(chord):
                v += sine(p * h) * (0.5 ** k)
            # A metallic rising whine and sub impact.
            v *= 0.46 * exp_env(t, dur, 0.01, 1.6)
            v += saw(p * 0.5) * 0.10 * exp_env(t, dur, 0.002, 2.2)
            buf[i] += v
        add_at(buf, tone_sweep(0.30, 110, 42, "sine", 0.65, 1.5), 0.0)
        if idx == 1:
            add_at(buf, noise_burst(0.3, 0.18, 0.08, 4), 0.0)
        if idx == 3:
            add_at(buf, tone_sweep(0.7, 70, 30, "sine", 0.9, 1.2), 0.0)
            add_at(buf, noise_burst(0.8, 0.35, 0.05, 3), 0.0)
        write(f"shift_{idx}", buf, peak=0.92)

    fail = seq(0.28)
    for i in range(int(0.28 * SR)):
        t = i / SR
        f = 220 - 80 * (t / 0.28)
        v = square((f * t + 0.012 * math.sin(t * 190)) % 1.0) * 0.24
        v += saw((f * 0.503) * t) * 0.18
        fail[i] = v * exp_env(t, 0.28, 0.005, 4.0)
    write("shift_fail", fail)

    down = seq(0.26)
    for i in range(int(0.26 * SR)):
        t = i / SR
        f = 580 * math.exp(-3.4 * t) + 110
        down[i] = (sine(f * t) * 0.4 + saw(f * 0.5 * t) * 0.18) * exp_env(t, 0.26, 0.002, 2.0)
    write("downshift", down)

    for idx, (dur, lo, hi) in enumerate([(0.20, 700, 2200), (0.23, 900, 2800), (0.28, 500, 2600)], start=1):
        buf = seq(dur)
        n = int(dur * SR)
        lp = 0.0
        for i in range(n):
            t = i / SR
            cut = 0.06 + 0.35 * (t / dur)
            lp += (random.uniform(-1, 1) - lp) * cut
            buf[i] = lp * 0.55 * math.sin(math.pi * t / dur) ** 1.6
            buf[i] += sine((lo + (hi - lo) * (t / dur)) * t) * 0.06 * math.sin(math.pi * t / dur)
        write(f"swing_{idx}", buf)

    buf = seq(0.42)
    n = int(0.42 * SR)
    lp = 0.0
    for i in range(n):
        t = i / SR
        lp += (random.uniform(-1, 1) - lp) * 0.055
        buf[i] = lp * 0.7 * math.sin(math.pi * t / 0.42) ** 1.4
        buf[i] += sine((90 + 50 * t) * t) * 0.25 * exp_env(t, 0.42, 0.01, 2)
    write("heavy_swing", buf)

    flesh = mix(
        noise_burst(0.14, 0.55, 0.28, 7),
        tone_sweep(0.16, 190, 70, "sine", 0.55, 2),
    )
    write("hit_flesh", flesh)

    heavy = mix(
        noise_burst(0.24, 0.55, 0.18, 5),
        tone_sweep(0.25, 120, 38, "sine", 0.85, 2),
        tone_sweep(0.2, 1180, 520, "tri", 0.16),
    )
    write("hit_heavy", heavy)

    parry = seq(0.52)
    for i in range(int(0.52 * SR)):
        t = i / SR
        v = sine(1420 * t) * 0.26 + sine(2130 * t) * 0.16 + sine(710 * t) * 0.2
        v *= exp_env(t, 0.52, 0.002, 3.0)
        parry[i] = v
    add_at(parry, noise_burst(0.06, 0.4, 0.5, 8), 0)
    add_at(parry, tone_sweep(0.35, 300, 840, "sine", 0.35), 0.01)
    write("parry", parry)

    hurt = seq(0.4)
    hurt_noise = noise_burst(0.4, 0.22, 0.08, 2)
    for i in range(int(0.4 * SR)):
        t = i / SR
        f = 160 * math.exp(-5 * t)
        v = sine(f * t) * 0.5 + hurt_noise[i]
        hurt[i] = v * exp_env(t, 0.4, 0.002, 2.4)
    write("player_hurt", hurt)

    die = seq(0.5)
    for i in range(int(0.5 * SR)):
        t = i / SR
        f = (900 * math.exp(-5.5 * t) + 80)
        v = square((f * t) % 1.0) * 0.25 + sine(f * 0.5 * t) * 0.3
        v *= exp_env(t, 0.5, 0.003, 2.0)
        if random.random() < 0.05:
            v *= 0.3
        die[i] = v
    add_at(die, noise_burst(0.3, 0.35, 0.2, 4), 0)
    write("enemy_die", die)

    fire = seq(0.24)
    for i in range(int(0.24 * SR)):
        t = i / SR
        f = 1700 - 1400 * (t / 0.24)
        fire[i] = (saw(f * t) * 0.22 + sine(f * 2 * t) * 0.22) * exp_env(t, 0.24, 0.002, 5)
    write("projectile_fire", fire)

    impact = mix(
        noise_burst(0.12, 0.35, 0.35, 9),
        tone_sweep(0.14, 900, 170, "sine", 0.35, 2),
    )
    write("projectile_impact", impact)

    shield = seq(0.7)
    for i in range(int(0.7 * SR)):
        t = i / SR
        f = 160 + 260 * (t / 0.7)
        v = sine(f * t) * 0.25 + sine(f * 1.5 * t) * 0.12 + saw(f * 0.5 * t) * 0.08
        shield[i] = v * math.sin(math.pi * t / 0.7) ** 1.4
    add_at(shield, noise_burst(0.14, 0.18, 0.25, 5), 0)
    write("shield", shield)

    over = seq(1.35)
    for i in range(int(1.35 * SR)):
        t = i / SR
        f = 85 * (1.0 + 5.5 * (t / 1.35) ** 2)
        v = saw(f * t) * 0.28 + sine(f * 0.5 * t) * 0.35
        v *= math.sin(math.pi * min(1.0, t / 1.35)) ** 0.7
        over[i] = v
    add_at(over, noise_burst(0.9, 0.28, 0.08, 2), 0.05)
    add_at(over, tone_sweep(0.8, 1200, 2400, "square", 0.1), 0.0)
    write("overclock", over)

    dash = mix(tone_sweep(0.3, 120, 900, "saw", 0.2, 1.2), noise_burst(0.3, 0.35, 0.12, 4))
    write("phase_dash", dash)

    shock = seq(0.8)
    for i in range(int(0.8 * SR)):
        t = i / SR
        f = 70 * math.exp(-2.5 * t) + 28
        shock[i] = sine(f * t) * 0.8 * exp_env(t, 0.8, 0.003, 2.2)
    add_at(shock, noise_burst(0.5, 0.4, 0.05, 3), 0.0)
    write("shockwave", shock)

    grapple = seq(0.5)
    for i in range(int(0.5 * SR)):
        t = i / SR
        f = 230 + 210 * math.sin(TAU * 7 * t) * math.exp(-3 * t)
        grapple[i] = (sine(f * t) * 0.3 + saw(f * 0.5 * t) * 0.1) * exp_env(t, 0.5, 0.003, 2.0)
    add_at(grapple, noise_burst(0.08, 0.2, 0.5, 8), 0)
    write("grapple", grapple)

    discharge = seq(0.85)
    for i in range(int(0.85 * SR)):
        t = i / SR
        f = 130 + 90 * math.sin(TAU * 3 * t)
        v = saw(f * t) * 0.22 + sine(f * 3 * t) * 0.25
        discharge[i] = v * exp_env(t, 0.85, 0.005, 2.0)
    add_at(discharge, noise_burst(0.7, 0.5, 0.08, 2), 0.0)
    write("discharge", discharge)

    roar = seq(1.4)
    roar_noise = noise_burst(1.4, 0.2, 0.04, 1.0)
    for i in range(int(1.4 * SR)):
        t = i / SR
        f = 55 + 18 * math.sin(TAU * 1.3 * t) + 8 * math.sin(TAU * 5 * t)
        v = saw(f * t) * 0.35 + sine(f * 0.5 * t) * 0.35 + roar_noise[i]
        roar[i] = v * math.sin(math.pi * t / 1.4) ** 0.8
    write("boss_roar", roar)

    alarm = seq(0.65)
    for i in range(int(0.65 * SR)):
        t = i / SR
        f = 760 if int(t * 8) % 2 == 0 else 1160
        v = square(f * t) * 0.16 + sine(f * t) * 0.22
        alarm[i] = v * exp_env(t, 0.65, 0.005, 1.2)
    write("alarm", alarm)

    heal = seq(0.6)
    for i in range(int(0.6 * SR)):
        t = i / SR
        v = 0.0
        for f in (520, 780, 1040, 1560):
            v += sine(f * t) * 0.12
        heal[i] = v * math.sin(math.pi * t / 0.6) ** 1.2
    write("heal", heal)

    checkpoint = seq(0.7)
    for i in range(int(0.7 * SR)):
        t = i / SR
        v = sine(440 * t) * 0.18 + sine(660 * t) * 0.14 + sine(880 * t) * 0.12
        checkpoint[i] = v * exp_env(t, 0.7, 0.01, 2.0)
    write("checkpoint", checkpoint)

    portal = seq(1.1)
    for i in range(int(1.1 * SR)):
        t = i / SR
        v = 0.0
        for k, f in enumerate((220, 330, 440, 660, 990)):
            v += sine(f * t + k * 0.6) * (0.12 - k * 0.015)
        portal[i] = v * math.sin(math.pi * t / 1.1) ** 0.8
    write("portal", portal)

    shutdown = seq(1.8)
    for i in range(int(1.8 * SR)):
        t = i / SR
        f = 42 + 10 * math.sin(TAU * 0.7 * t)
        v = saw(f * t) * 0.35 + sine(f * 2 * t) * 0.25
        shutdown[i] = v * math.sin(math.pi * min(1.0, t / 1.8)) ** 0.6
    add_at(shutdown, noise_burst(1.6, 0.35, 0.04, 1.4), 0.0)
    write("shutdown", shutdown)


# ---------------------------------------------------------------------------
# Seamless loops
# ---------------------------------------------------------------------------

def periodic_noise(duration: float, partials: int = 40, base: float = 60.0, seed: int = 1) -> list[float]:
    """Band-limited noise assembled from integer-cycle sines: loop-safe by design."""
    rnd = random.Random(seed)
    n = int(duration * SR)
    freqs = [(base + rnd.random() * 2600) for _ in range(partials)]
    phases = [rnd.random() * TAU for _ in range(partials)]
    amps = [(1.0 / (1.0 + f / 400.0)) * rnd.uniform(0.3, 1.0) for f in freqs]
    # Quantize frequencies to an integer number of cycles over the loop.
    freqs = [round(f * duration) / duration for f in freqs]
    out = [0.0] * n
    for i in range(n):
        t = i / SR
        v = 0.0
        for f, ph, a in zip(freqs, phases, amps):
            v += math.sin(TAU * f * t + ph) * a
        out[i] = v
    return normalize(out, 0.8)


def make_loops() -> None:
    print("LOOPS")
    duration = 8.0
    n = int(duration * SR)
    hum = []
    for i in range(n):
        t = i / SR
        v = sine(48 * t) * 0.12 + sine(96 * t) * 0.04 + sine(144 * t) * 0.02
        v += sine(0.25 * t) * 0.01
        # Power-cycle throb, periodic over eight seconds.
        v *= 0.8 + 0.2 * (0.5 + 0.5 * sine(t / duration))
        hum.append(v)
    write("ambient_hum", hum, peak=0.5)

    duration = 4.0
    n = int(duration * SR)
    wind = []
    w1 = periodic_noise(duration, 52, 25.0, 7)
    w2 = periodic_noise(duration, 30, 70.0, 9)
    for i in range(n):
        t = i / SR
        lfo = 0.55 + 0.45 * sine(t / duration * 2.0)
        v = w1[i] * 0.45 * lfo + w2[i] * 0.25
        v += sine(55 * t) * 0.05
        wind.append(v)
    write("wind_loop", wind, peak=0.65)

    make_music_menu()
    make_music_game()
    make_music_boss()


def midi_hz(midi: float) -> float:
    return 440.0 * (2.0 ** ((midi - 69.0) / 12.0))


def kick(dur: float = 0.32, gain: float = 0.9) -> list[float]:
    n = int(dur * SR)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / SR
        f = 125 * math.exp(-15 * t) + 42
        phase += f / SR
        v = sine(phase) * 0.9 + sine(phase * 0.5) * 0.2
        out.append(v * gain * exp_env(t, dur, 0.002, 4.4))
    return out


def snare(dur: float = 0.22, gain: float = 0.55) -> list[float]:
    n = int(dur * SR)
    out = []
    lp = 0.0
    for i in range(n):
        t = i / SR
        raw = random.uniform(-1, 1)
        lp += (raw - lp) * 0.6
        v = (raw - lp) * 0.8 + sine(180 * t) * 0.3
        out.append(v * gain * exp_env(t, dur, 0.001, 6.0))
    return out


def hat(dur: float = 0.06, gain: float = 0.18) -> list[float]:
    n = int(dur * SR)
    out = []
    lp = 0.0
    for i in range(n):
        t = i / SR
        raw = random.uniform(-1, 1)
        lp += (raw - lp) * 0.08
        out.append((raw - lp) * gain * exp_env(t, dur, 0.0005, 9.0))
    return out


def bass_note(midi: float, dur: float, gain: float = 0.4, kind: str = "saw") -> list[float]:
    n = int(dur * SR)
    out = []
    f = midi_hz(midi)
    lp = 0.0
    for i in range(n):
        t = i / SR
        phase = f * t
        v = saw(phase) if kind == "saw" else square(phase)
        lp += (v - lp) * 0.11
        envv = exp_env(t, dur, 0.008, 2.4)
        out.append(lp * gain * envv)
    return out


def pluck(midi: float, dur: float, gain: float = 0.2) -> list[float]:
    n = int(dur * SR)
    out = []
    f = midi_hz(midi)
    for i in range(n):
        t = i / SR
        v = sine(f * t) * 0.6 + sine(f * 2.01 * t) * 0.25 + saw(f * t) * 0.12
        out.append(v * gain * exp_env(t, dur, 0.003, 3.2))
    return out


def pad_chord(notes: list[float], dur: float, gain: float = 0.15) -> list[float]:
    n = int(dur * SR)
    out = []
    for i in range(n):
        t = i / SR
        v = 0.0
        for m in notes:
            f = midi_hz(m)
            v += sine(f * t) * 0.5 + sine(f * 1.006 * t) * 0.25 + tri(f * 0.5 * t) * 0.15
        v *= gain * math.sin(math.pi * min(1.0, t / dur)) ** 0.35
        out.append(v)
    return out


def make_music_menu() -> None:
    bpm = 90.0
    bar = 4 * 60.0 / bpm  # 2.6667 s
    bars = 6
    dur = bar * bars
    buf = seq(dur)
    chords = [
        [45, 48, 52, 55],  # A minor add
        [41, 45, 48, 52],  # F
        [43, 47, 50, 55],  # G
        [45, 48, 52, 57],  # A minor
        [38, 45, 50, 53],  # D minor-ish
        [40, 47, 52, 55],  # E
    ]
    for b in range(bars):
        chord = chords[b % len(chords)]
        add_at(buf, pad_chord(chord, bar * 1.02, 0.18), b * bar)
        add_at(buf, bass_note(chord[0] - 12, bar * 0.95, 0.34, "saw"), b * bar)
        # Sparse arpeggio, intentionally distant.
        for step in range(6):
            midi = chord[(step * 3) % len(chord)] + 12
            if (b + step) % 4 == 0:
                add_at(buf, pluck(midi, 0.6, 0.17), b * bar + step * bar / 6.0)
        if b % 2 == 1:
            add_at(buf, kick(0.5, 0.35), b * bar)
            add_at(buf, snare(0.4, 0.12), b * bar + bar * 0.5)
    # Slow sweeping noise and a high, fragile data tone.
    sweep = periodic_noise(dur, 24, 120.0, 21)
    for i in range(len(buf)):
        t = i / SR
        buf[i] += sweep[i] * 0.06 * (0.4 + 0.6 * math.sin(math.pi * t / dur))
        buf[i] += sine((880 + 40 * math.sin(TAU * t / bar)) * t) * 0.012
    write("music_menu", buf, stereo=True, peak=0.7)


def make_music_game() -> None:
    bpm = 128.0
    beat = 60.0 / bpm
    bars = 8
    bar = beat * 4
    dur = bar * bars
    buf = seq(dur)
    progression = [
        [33, 36, 40, 43],  # A minor
        [29, 33, 36, 40],  # F
        [31, 35, 38, 43],  # G
        [33, 36, 40, 45],  # A minor
        [29, 33, 36, 40],
        [31, 35, 38, 43],
        [28, 33, 36, 40],
        [31, 35, 38, 45],
    ]
    for b in range(bars):
        chord = progression[b]
        add_at(buf, pad_chord([n + 12 for n in chord], bar * 0.98, 0.10), b * bar)
        for beat_index in range(4):
            pos = b * bar + beat_index * beat
            add_at(buf, kick(0.36, 0.95), pos)
            if beat_index in (1, 3):
                add_at(buf, snare(0.2, 0.42), pos)
            add_at(buf, hat(0.055, 0.11), pos + beat * 0.5)
            add_at(buf, hat(0.04, 0.06), pos + beat * 0.25)
            add_at(buf, hat(0.04, 0.06), pos + beat * 0.75)
            add_at(buf, bass_note(chord[0] - 12, beat * 0.85, 0.38), pos)
            add_at(buf, bass_note(chord[0] - 12 + (12 if beat_index == 2 else 0), beat * 0.42, 0.26), pos + beat * 0.5)
        for step in range(8):
            midi = chord[step % len(chord)] + 12
            add_at(buf, pluck(midi, 0.28, 0.11), b * bar + step * beat * 0.5)
    # A high digital lead in the second half.
    lead = [69, 72, 76, 79, 76, 72, 69, 67]
    for b in range(4, 8):
        for k in range(8):
            add_at(buf, pluck(lead[(b * 3 + k) % len(lead)], 0.22, 0.14), b * bar + k * beat * 0.5)
    write("music_game", buf, stereo=True, peak=0.72)


def make_music_boss() -> None:
    bpm = 144.0
    beat = 60.0 / bpm
    bars = 8
    bar = beat * 4
    dur = bar * bars
    buf = seq(dur)
    riff = [28, 28, 31, 28, 33, 31, 28, 27]
    for b in range(bars):
        add_at(buf, pad_chord([40, 43, 46, 52], bar * 0.98, 0.10), b * bar)
        for beat_index in range(4):
            pos = b * bar + beat_index * beat
            add_at(buf, kick(0.30, 1.0), pos)
            add_at(buf, kick(0.25, 0.45), pos + beat * 0.5)
            if beat_index in (1, 3):
                add_at(buf, snare(0.24, 0.58), pos)
            add_at(buf, hat(0.04, 0.08), pos + beat * 0.25)
            add_at(buf, hat(0.04, 0.08), pos + beat * 0.75)
        for step in range(8):
            midi = riff[(b * 2 + step) % len(riff)]
            add_at(buf, bass_note(midi, beat * 0.44, 0.5, "saw"), b * bar + step * beat * 0.5)
        if b >= 4:
            for step in range(4):
                add_at(buf, pluck(64 + (step * 3) % 12, 0.5, 0.12), b * bar + step * beat)
    # Alarm-like stabs.
    for b in range(0, bars, 2):
        add_at(buf, pad_chord([64, 67, 70], 0.55, 0.12), b * bar + bar * 0.5)
    write("music_boss", buf, stereo=True, peak=0.72)


def main() -> None:
    # Short effects only. The long ambient and music loops are produced by the
    # vectorized tools/generate_audio_loops.py, which needs numpy.
    make_effects()
    total = sum(p.stat().st_size for p in OUT.glob("*.wav"))
    print(f"\nGenerated short effects ({total/1024/1024:.1f} MB total in assets/audio).")
    print("For ambient/music loops run tools/generate_audio_loops.py with numpy Python.")


if __name__ == "__main__":
    main()
