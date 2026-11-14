#!/usr/bin/env python3
"""Fast, vectorized completion of the audio set.

The first generator produces the short UI/combat effects. This one fills the
remaining effects and every long loop using numpy, with explicit loop-friendly
crossfades. Run with the bundled interpreter that has numpy available.
"""
from __future__ import annotations

import math
import random
import struct
import wave
from pathlib import Path

import numpy as np

SR = 44100
OUT = Path(__file__).resolve().parent.parent / "assets" / "audio"
OUT.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(0x51AD0)


def write_wav(name: str, data: np.ndarray, stereo: bool = False, peak: float = 0.88) -> None:
    data = np.asarray(data, dtype=np.float64)
    if stereo and data.ndim == 1:
        data = np.column_stack([data, data])
    if data.ndim == 2:
        m = np.max(np.abs(data))
        if m > 0:
            data = data / m * peak
        # Fade the very edges to avoid clicks; loops use a wrapped crossfade.
        fade = min(int(0.004 * SR), len(data) // 4)
        if fade > 0:
            ramp = np.linspace(0.0, 1.0, fade)[:, None]
            data[:fade] *= ramp
            data[-fade:] *= ramp[::-1]
        pcm = np.clip(data, -1.0, 1.0)
        pcm = (pcm * 32767).astype("<i2")
        frames = pcm.reshape(-1).tobytes()
    else:
        m = np.max(np.abs(data))
        if m > 0:
            data = data / m * peak
        fade = min(int(0.004 * SR), len(data) // 4)
        if fade > 0:
            ramp = np.linspace(0.0, 1.0, fade)
            data[:fade] *= ramp
            data[-fade:] *= ramp[::-1]
        pcm = np.clip(data, -1.0, 1.0)
        pcm = (pcm * 32767).astype("<i2")
        frames = pcm.tobytes()
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(2 if stereo else 1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(frames)
    print(f"  {name:22s} {len(data)/SR:6.2f}s")


def t_axis(duration: float) -> np.ndarray:
    return np.arange(int(duration * SR), dtype=np.float64) / SR


def exp_env(t: np.ndarray, attack: float, decay: float, duration: float) -> np.ndarray:
    a = np.clip(t / max(attack, 1e-5), 0.0, 1.0)
    return a * np.exp(-decay * (t / max(duration, 1e-5)))


def sine(freq, t, phase=0.0):
    return np.sin(2.0 * np.pi * freq * t + phase)


def saw(freq, t):
    return 2.0 * (freq * t - np.floor(freq * t + 0.5))


def square(freq, t):
    return np.where(np.mod(freq * t, 1.0) < 0.5, 1.0, -1.0)


def add_at(dst: np.ndarray, src: np.ndarray, start: float, gain: float = 1.0) -> None:
    i = int(start * SR)
    if i >= len(dst):
        return
    n = min(len(src), len(dst) - i)
    dst[i:i + n] += src[:n] * gain


def loopify(data: np.ndarray, fade: float = 0.18) -> np.ndarray:
    """Wrap a crossfade so the end folds smoothly back into the start."""
    f = int(fade * SR)
    if len(data) < f * 2:
        return data
    out = data.copy()
    ramp = np.linspace(0.0, 1.0, f)
    out[:f] = out[:f] * ramp + out[-f:] * (1.0 - ramp)
    return out[:-f]


def kick(duration=0.32, gain=0.9):
    t = t_axis(duration)
    f = 125 * np.exp(-15 * t) + 42
    phase = 2 * np.pi * np.cumsum(f) / SR
    return (np.sin(phase) * 0.9 + np.sin(phase * 0.5) * 0.2) * gain * exp_env(t, 0.002, 4.4, duration)


def snare(duration=0.22, gain=0.55):
    t = t_axis(duration)
    noise = rng.standard_normal(len(t))
    # crude high-pass
    noise = noise - np.convolve(noise, np.ones(8) / 8.0, mode="same")
    return (noise * 0.75 + np.sin(2 * np.pi * 180 * t) * 0.3) * gain * exp_env(t, 0.001, 6.0, duration)


def hat(duration=0.06, gain=0.18):
    t = t_axis(duration)
    noise = rng.standard_normal(len(t))
    noise = noise - np.convolve(noise, np.ones(3) / 3.0, mode="same")
    return noise * gain * exp_env(t, 0.0005, 9.0, duration)


def note(freq, duration, kind="saw", gain=0.3, cutoff=0.12):
    t = t_axis(duration)
    raw = saw(freq, t) if kind == "saw" else square(freq, t)
    # one-pole lowpass is slow in a loop; a moving average approximates it
    k = max(1, int(1.0 / max(cutoff, 0.01)))
    if k > 1:
        raw = np.convolve(raw, np.ones(k) / k, mode="same")
    return raw * gain * exp_env(t, 0.005, 2.4, duration)


def midi_hz(m: float) -> float:
    return 440.0 * (2.0 ** ((m - 69.0) / 12.0))


def pluck(freq, duration, gain=0.12):
    t = t_axis(duration)
    env = exp_env(t, 0.003, 3.2, duration)
    return (np.sin(2 * np.pi * freq * t) * 0.6 + np.sin(2 * np.pi * freq * 2.01 * t) * 0.25 +
            saw(freq, t) * 0.12) * gain * env


def pad_note(freq, duration, gain=0.15):
    t = t_axis(duration)
    env = np.sin(np.pi * np.minimum(1.0, t / duration)) ** 0.35
    return (np.sin(2 * np.pi * freq * t) * 0.5 + np.sin(2 * np.pi * freq * 1.006 * t) * 0.25 +
            (4 * np.abs((0.5 * freq * t) % 1.0 - 0.5) - 1) * 0.15) * gain * env


# ---------------------------------------------------------------------------
# Missing effects
# ---------------------------------------------------------------------------

def remaining_effects() -> None:
    print("EFFECTS")
    duration = 1.4
    t = t_axis(duration)
    f = 55 + 18 * np.sin(2 * np.pi * 1.3 * t) + 8 * np.sin(2 * np.pi * 5 * t)
    growl = saw(1, np.cumsum(f) / SR) * 0.35 + sine(1, np.cumsum(f * 0.5) / SR) * 0.35
    noise = rng.standard_normal(len(t))
    noise = np.convolve(noise, np.ones(24) / 24.0, mode="same")
    roar = (growl + noise * 0.4) * (np.sin(np.pi * t / duration) ** 0.8)
    write_wav("boss_roar", roar, peak=0.9)

    duration = 0.65
    t = t_axis(duration)
    mod = np.floor(t * 8).astype(int) % 2
    freq = np.where(mod == 0, 760.0, 1160.0)
    alarm = (square(1, np.cumsum(freq) / SR) * 0.16 + np.sin(2 * np.pi * np.cumsum(freq) / SR) * 0.22)
    alarm *= exp_env(t, 0.005, 1.2, duration)
    write_wav("alarm", alarm, peak=0.75)

    duration = 0.6
    t = t_axis(duration)
    heal = sum(np.sin(2 * np.pi * f * t) * 0.12 for f in (520, 780, 1040, 1560))
    heal *= np.sin(np.pi * t / duration) ** 1.2
    write_wav("heal", heal, peak=0.8)

    duration = 0.7
    t = t_axis(duration)
    chk = (np.sin(2 * np.pi * 440 * t) * 0.18 + np.sin(2 * np.pi * 660 * t) * 0.14 +
           np.sin(2 * np.pi * 880 * t) * 0.12) * exp_env(t, 0.01, 2.0, duration)
    write_wav("checkpoint", chk, peak=0.85)

    duration = 1.1
    t = t_axis(duration)
    portal = sum(np.sin(2 * np.pi * f * t + k * 0.6) * (0.12 - k * 0.015)
                 for k, f in enumerate((220, 330, 440, 660, 990)))
    portal *= np.sin(np.pi * t / duration) ** 0.8
    write_wav("portal", portal, peak=0.85)

    duration = 1.8
    t = t_axis(duration)
    f = 42 + 10 * np.sin(2 * np.pi * 0.7 * t)
    shutdown = saw(1, np.cumsum(f) / SR) * 0.35 + sine(1, np.cumsum(f * 2) / SR) * 0.25
    noise = rng.standard_normal(len(t))
    noise = np.convolve(noise, np.ones(30) / 30.0, mode="same")
    shutdown = (shutdown + noise * 0.35) * (np.sin(np.pi * np.minimum(1.0, t / duration)) ** 0.6)
    write_wav("shutdown", shutdown, peak=0.95)


# ---------------------------------------------------------------------------
# Loops
# ---------------------------------------------------------------------------

def ambient_loops() -> None:
    print("AMBIENT")
    dur = 8.0
    t = t_axis(dur)
    hum = (sine(48, t) * 0.12 + sine(96, t) * 0.04 + sine(144, t) * 0.02 + sine(0.25, t) * 0.01)
    hum *= 0.8 + 0.2 * (0.5 + 0.5 * sine(1 / dur, t))
    write_wav("ambient_hum", loopify(hum), peak=0.5)

    dur = 4.0
    n = int(dur * SR)
    t = t_axis(dur)
    # Loop-safe wind: sum of integer-cycle sinusoids with a slow LFO.
    wind = np.zeros(n)
    freqs = rng.uniform(30, 900, 50)
    freqs = np.round(freqs * dur) / dur
    phases = rng.uniform(0, 2 * np.pi, 50)
    amps = 1.0 / (1.0 + freqs / 380.0) * rng.uniform(0.25, 1.0, 50)
    for f, ph, a in zip(freqs, phases, amps):
        wind += np.sin(2 * np.pi * f * t + ph) * a
    lfo = 0.55 + 0.45 * sine(2 / dur, t)
    wind = wind * 0.45 * lfo + sine(55, t) * 0.04
    write_wav("wind_loop", loopify(wind), peak=0.65)


def music() -> None:
    print("MUSIC")
    make_menu()
    make_game()
    make_boss()


def make_menu() -> None:
    bpm = 90.0
    bar = 4 * 60.0 / bpm
    bars = 6
    dur = bar * bars
    buf = np.zeros(int(dur * SR))
    chords = [[45, 48, 52, 55], [41, 45, 48, 52], [43, 47, 50, 55],
              [45, 48, 52, 57], [38, 45, 50, 53], [40, 47, 52, 55]]
    for b in range(bars):
        chord = chords[b % len(chords)]
        pad = sum(pad_note(midi_hz(n), bar * 1.02, 0.06) for n in chord)
        add_at(buf, pad, b * bar)
        add_at(buf, note(midi_hz(chord[0] - 12), bar * 0.95, "saw", 0.34, 0.06), b * bar)
        for step in range(6):
            if (b + step) % 4 == 0:
                add_at(buf, pluck(midi_hz(chord[(step * 3) % len(chord)] + 12), 0.6, 0.17),
                       b * bar + step * bar / 6.0)
        if b % 2 == 1:
            add_at(buf, kick(0.5, 0.30), b * bar)
            add_at(buf, snare(0.4, 0.10), b * bar + bar * 0.5)
    sweep = rng.standard_normal(len(buf))
    k = 500
    csum = np.cumsum(np.concatenate(([0.0], sweep)))
    sweep = (csum[k:] - csum[:-k]) / k
    sweep = np.pad(sweep, (0, len(buf) - len(sweep)), mode="edge")
    tt = np.arange(len(buf)) / SR
    buf += sweep * 0.035 * (0.4 + 0.6 * np.sin(np.pi * tt / dur))
    write_wav("music_menu", loopify(buf, 0.25), stereo=True, peak=0.68)


def make_game() -> None:
    bpm = 128.0
    beat = 60.0 / bpm
    bar = beat * 4
    bars = 8
    dur = bar * bars
    buf = np.zeros(int(dur * SR))
    progression = [[33, 36, 40, 43], [29, 33, 36, 40], [31, 35, 38, 43], [33, 36, 40, 45],
                   [29, 33, 36, 40], [31, 35, 38, 43], [28, 33, 36, 40], [31, 35, 38, 45]]
    for b in range(bars):
        chord = progression[b]
        add_at(buf, sum(pad_note(midi_hz(n + 12), bar * 0.98, 0.045) for n in chord), b * bar)
        for beat_index in range(4):
            pos = b * bar + beat_index * beat
            add_at(buf, kick(0.36, 0.9), pos)
            if beat_index in (1, 3):
                add_at(buf, snare(0.2, 0.40), pos)
            add_at(buf, hat(0.055, 0.09), pos + beat * 0.5)
            add_at(buf, hat(0.04, 0.05), pos + beat * 0.25)
            add_at(buf, hat(0.04, 0.05), pos + beat * 0.75)
            add_at(buf, note(midi_hz(chord[0] - 12), beat * 0.85, "saw", 0.38, 0.10), pos)
            add_at(buf, note(midi_hz(chord[0] - 12 + (12 if beat_index == 2 else 0)),
                             beat * 0.42, "saw", 0.24, 0.10), pos + beat * 0.5)
    # The old 8th-note pluck arpeggio and lead line read as random coin-like
    # blips during play. The game bed now relies on pad, bass and percussion.
    write_wav("music_game", loopify(buf, 0.18), stereo=True, peak=0.72)


def make_boss() -> None:
    bpm = 144.0
    beat = 60.0 / bpm
    bar = beat * 4
    bars = 8
    dur = bar * bars
    buf = np.zeros(int(dur * SR))
    riff = [28, 28, 31, 28, 33, 31, 28, 27]
    for b in range(bars):
        add_at(buf, sum(pad_note(midi_hz(n), bar * 0.98, 0.05) for n in [40, 43, 46, 52]), b * bar)
        for beat_index in range(4):
            pos = b * bar + beat_index * beat
            add_at(buf, kick(0.30, 1.0), pos)
            add_at(buf, kick(0.25, 0.45), pos + beat * 0.5)
            if beat_index in (1, 3):
                add_at(buf, snare(0.24, 0.55), pos)
            add_at(buf, hat(0.04, 0.07), pos + beat * 0.25)
            add_at(buf, hat(0.04, 0.07), pos + beat * 0.75)
        for step in range(8):
            midi = riff[(b * 2 + step) % len(riff)]
            add_at(buf, note(midi_hz(midi), beat * 0.44, "saw", 0.5, 0.08), b * bar + step * beat * 0.5)
        if b >= 4:
            for step in range(4):
                add_at(buf, pluck(midi_hz(64 + (step * 3) % 12), 0.5, 0.12), b * bar + step * beat)
    for b in range(0, bars, 2):
        add_at(buf, sum(pad_note(midi_hz(n), 0.55, 0.12) for n in [64, 67, 70]), b * bar + bar * 0.5)
    write_wav("music_boss", loopify(buf, 0.18), stereo=True, peak=0.74)


def main() -> None:
    remaining_effects()
    ambient_loops()
    music()
    print("AUDIO COMPLETE")


if __name__ == "__main__":
    main()
