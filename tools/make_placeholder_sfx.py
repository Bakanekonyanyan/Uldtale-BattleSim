#!/usr/bin/env python3
"""Placeholder sound effects, synthesised so every cue in the game makes a
sound until real audio replaces it (drop a file with the same name - .wav or
.ogg - into audio/sfx/ and the game uses it instead).

    python3 tools/make_placeholder_sfx.py      # writes audio/sfx/*.wav

Cue names: see CUES below and scripts/autoload/Sound.gd.
"""
import os
import wave

import numpy as np

RATE = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio", "sfx")
rng = np.random.default_rng(7)


def t(d):
    return np.linspace(0, d, int(RATE * d), endpoint=False)


def env(n, attack=0.005, decay=6.0):
    x = np.arange(n) / RATE
    a = np.clip(x / max(attack, 1e-4), 0, 1)
    return a * np.exp(-x * decay)


def tone(freq, d, kind="sine", decay=6.0, slide=0.0, attack=0.005):
    x = t(d)
    f = freq * np.exp(slide * x)                      # slide: + rises, - falls
    phase = 2 * np.pi * np.cumsum(f) / RATE
    if kind == "square":
        w = np.sign(np.sin(phase)) * 0.6
    elif kind == "saw":
        w = 2 * ((phase / (2 * np.pi)) % 1) - 1
    elif kind == "tri":
        w = 2 * np.abs(2 * ((phase / (2 * np.pi)) % 1) - 1) - 1
    else:
        w = np.sin(phase)
    return w * env(len(x), attack, decay)


def noise(d, decay=10.0, lowpass=0.0, attack=0.002):
    n = rng.standard_normal(int(RATE * d))
    if lowpass > 0:                                   # one-pole low-pass: 0..1, higher = darker
        out = np.empty_like(n)
        acc = 0.0
        for i, v in enumerate(n):
            acc = acc * lowpass + v * (1 - lowpass)
            out[i] = acc
        n = out / (np.max(np.abs(out)) + 1e-9)
    return n * env(len(n), attack, decay)


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[: len(p)] += p
    return out


def seq(*parts, gap=0.0):
    out = np.zeros(0)
    for p in parts:
        out = np.concatenate([out, p, np.zeros(int(RATE * gap))])
    return out


def chord(freqs, d, kind="sine", decay=3.0):
    return mix(*[tone(f, d, kind, decay) * (0.8 / len(freqs)) for f in freqs])


def save(name, w, gain=0.8):
    w = np.asarray(w, dtype=float)
    peak = np.max(np.abs(w)) + 1e-9
    w = w / peak * gain
    fade = min(len(w), int(RATE * 0.01))
    w[-fade:] *= np.linspace(1, 0, fade)
    data = (w * 32767).astype("<i2").tobytes()
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(data)


CUES = {
    # combat
    "hit": lambda: mix(noise(0.12, 28, 0.6) * 0.9, tone(140, 0.12, "sine", 22, -6) * 0.8),
    "hit_heavy": lambda: mix(noise(0.25, 14, 0.75), tone(90, 0.25, "sine", 12, -4)),
    "crit": lambda: mix(noise(0.18, 18, 0.4), tone(220, 0.2, "square", 14, -8) * 0.5, tone(1400, 0.15, "sine", 20) * 0.35),
    "miss": lambda: noise(0.22, 9, 0.2, attack=0.04) * 0.5,
    "block": lambda: mix(tone(520, 0.25, "tri", 12), tone(780, 0.2, "sine", 16) * 0.5, noise(0.05, 60) * 0.3),
    "perfect_guard": lambda: mix(tone(880, 0.45, "sine", 5), tone(1320, 0.4, "sine", 6) * 0.6, tone(1760, 0.35, "sine", 8) * 0.3),
    "heal": lambda: seq(tone(523, 0.12, "sine", 8), tone(659, 0.12, "sine", 8), tone(784, 0.3, "sine", 5)),
    "buff": lambda: tone(330, 0.4, "tri", 5, 2.0),
    "debuff": lambda: tone(440, 0.45, "tri", 5, -2.2),
    "status": lambda: mix(tone(300, 0.3, "square", 8, -1) * 0.4, noise(0.3, 8, 0.8) * 0.3),
    "break": lambda: mix(noise(0.45, 7, 0.5), tone(110, 0.5, "saw", 6, -2) * 0.6, tone(1800, 0.2, "sine", 25) * 0.3),
    "enemy_down": lambda: mix(tone(300, 0.5, "square", 6, -3) * 0.5, noise(0.4, 8, 0.85) * 0.6),
    "hero_down": lambda: seq(tone(392, 0.2, "tri", 6), tone(311, 0.2, "tri", 6), tone(233, 0.5, "tri", 3)),
    "link": lambda: mix(tone(660, 0.5, "sine", 4, 1.2), tone(990, 0.5, "sine", 5, 1.2) * 0.5),
    "ultimate": lambda: mix(noise(0.8, 3, 0.6) * 0.7, tone(110, 0.8, "saw", 3, 0.8) * 0.5, chord([440, 554, 659], 0.8, "sine", 2.5)),
    # elements (layered on a hit)
    "fire": lambda: noise(0.5, 5, 0.3) * np.abs(np.sin(t(0.5) * 40)),
    "ice": lambda: mix(tone(2200, 0.35, "sine", 10) * 0.5, tone(2900, 0.3, "sine", 12) * 0.4, noise(0.3, 14, 0.1) * 0.3),
    "lightning": lambda: noise(0.3, 10, 0.0) * (rng.random(int(RATE * 0.3)) > 0.6),
    "holy": lambda: chord([523, 659, 784, 1046], 0.7, "sine", 3),
    "dark": lambda: mix(tone(80, 0.6, "saw", 4, -0.5) * 0.6, noise(0.6, 4, 0.9) * 0.5),
    "earth": lambda: mix(noise(0.5, 6, 0.95), tone(60, 0.5, "sine", 6)),
    "wind": lambda: noise(0.6, 3, 0.5, attack=0.15) * np.sin(np.linspace(0, np.pi, int(RATE * 0.6))),
    "water": lambda: mix(*[tone(400 + 300 * i, 0.15, "sine", 18, 4) * 0.4 for i in range(3)]),
    "poison": lambda: seq(*[tone(180 + 40 * i, 0.08, "sine", 25, 6) * 0.6 for i in range(4)]),
    # rewards / ui
    "level_up": lambda: seq(tone(523, 0.1, "square", 10), tone(659, 0.1, "square", 10), tone(784, 0.1, "square", 10), tone(1046, 0.4, "square", 4)) * 0.6,
    "victory": lambda: seq(chord([392, 494, 587], 0.18, "square", 6), chord([392, 494, 587], 0.12, "square", 8), chord([523, 659, 784], 0.6, "square", 2.5)) * 0.6,
    "defeat": lambda: seq(tone(330, 0.35, "tri", 3), tone(311, 0.35, "tri", 3), tone(294, 0.35, "tri", 3), tone(262, 0.9, "tri", 1.5)),
    "loot": lambda: seq(tone(1046, 0.08, "sine", 12), tone(1318, 0.25, "sine", 8)),
    "coin": lambda: seq(tone(1567, 0.06, "square", 25), tone(2093, 0.2, "square", 12)) * 0.5,
    "ui_click": lambda: tone(900, 0.05, "sine", 60) * 0.6,
    "ui_hover": lambda: tone(1400, 0.03, "sine", 90) * 0.25,
    "ui_open": lambda: tone(500, 0.12, "tri", 14, 3),
    "ui_close": lambda: tone(700, 0.12, "tri", 14, -3),
    "ui_error": lambda: seq(tone(200, 0.08, "square", 20), tone(160, 0.14, "square", 14)) * 0.5,
    "turn": lambda: tone(760, 0.12, "sine", 18) * 0.5,
}

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, fn in CUES.items():
        save(name, fn())
    print("wrote %d placeholder sounds to %s" % (len(CUES), os.path.normpath(OUT)))
