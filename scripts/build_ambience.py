#!/usr/bin/env python3
"""Compose the three ambience loops: soft plucked notes and slow chord swells.

Everything is made of pitched tones, and only D, E and A: the notes shared by
the fill notes (C pentatonic) and the zen phrases (D pentatonic). Never add a constant noise or drone layer: under the
notes it sounds like a fan. Notes wrap around the end, so the loop has no seam.
Needs numpy and soundfile.
"""
from pathlib import Path

import numpy as np
import soundfile as sf

OUT = Path(__file__).resolve().parent.parent / "client-godot" / "assets" / "audio"
SR = 44100
LENGTH = 64 * SR
D4 = 293.66
SCALE = (0, 2, 7)  # D E A


def hz(step: int) -> float:
    """0 is D4, 1 is E4, 2 is A4, 3 is D5; -1 is A3, -3 is D3."""
    return D4 * 2 ** ((SCALE[step % 3] + 12 * (step // 3)) / 12)


# partials: (ratio, level, decay seconds). chords: steps per swell.
THEMES = {
    "conservatory": dict(  # felt piano by a window
        seed=11, partials=((1, 1.0, 2.6), (2, 0.28, 1.5), (3, 0.09, 0.8)), attack=0.012,
        notes=(-1, 0, 1, 2, 3, 4), gap=(1.7, 3.6), pad=0.26,
        chords=((-3, -1, 1), (-1, 0, 2), (-2, -1, 1), (-3, 0, 2))),
    "archipelago": dict(  # low kalimba, wide and slow
        seed=23, partials=((1, 1.0, 2.2), (2, 0.16, 1.0), (5.4, 0.035, 0.18)), attack=0.006,
        notes=(-2, -1, 0, 1, 2), gap=(1.9, 4.2), pad=0.30,
        chords=((-3, -1, 0), (-2, -1, 1), (-3, -1, 1), (-1, 0, 1))),
    "observatory": dict(  # glass bells under stars
        seed=37, partials=((1, 1.0, 3.6), (2.0, 0.20, 2.2), (4.0, 0.05, 0.9)), attack=0.02,
        notes=(1, 2, 3, 4, 5, 6), gap=(2.2, 4.6), pad=0.24,
        chords=((-3, 0, 2), (-1, 1, 3), (-2, 1, 2), (-1, 0, 3))),
}


def add(buf: np.ndarray, start: int, mono: np.ndarray, pan: float) -> None:
    idx = (start + np.arange(len(mono))) % LENGTH
    buf[idx, 0] += mono * np.cos(pan * np.pi / 2)
    buf[idx, 1] += mono * np.sin(pan * np.pi / 2)


def compose(cfg: dict) -> np.ndarray:
    rng = np.random.default_rng(cfg["seed"])
    buf = np.zeros((LENGTH, 2))
    # Slow chord swells that rise from silence and return to it.
    swell = 13 * SR
    t = np.arange(swell) / SR
    env = np.sin(np.pi * np.arange(swell) / swell) ** 2
    for i, chord in enumerate(cfg["chords"]):
        for j, step in enumerate(chord):
            f = hz(step)
            tone = np.sin(2 * np.pi * f * t) + 0.22 * np.sin(4 * np.pi * f * t) + 0.05 * np.sin(6 * np.pi * f * t)
            add(buf, i * 16 * SR + int(j * 0.7 * SR), tone * env * cfg["pad"] / 3, 0.35 + 0.15 * j)
    # Sparse notes, walking gently and leaving room.
    pos, k = 0.8, 2
    while pos < LENGTH / SR - 1.0:
        k = int(np.clip(k + rng.choice((-2, -1, 1, 2)), 0, len(cfg["notes"]) - 1))
        f = hz(cfg["notes"][k])
        t = np.arange(int(7 * SR)) / SR
        tone = sum(a * np.sin(2 * np.pi * f * r * t) * np.exp(-t / d) for r, a, d in cfg["partials"])
        tone *= np.clip(t / cfg["attack"], 0, 1) * np.clip((7 - t) / 1.0, 0, 1)
        add(buf, int(pos * SR), tone * rng.uniform(0.32, 0.55), rng.uniform(0.32, 0.68))
        pos += rng.uniform(*cfg["gap"])
    # A few quiet notes at 600 to 1200 Hz: a phone speaker drops most of what is below.
    high = np.random.default_rng(cfg["seed"] + 100)
    pos = 3.0
    while pos < LENGTH / SR - 1.0:
        f = hz(int(high.choice((3, 4, 5, 6))))
        t = np.arange(int(4 * SR)) / SR
        tone = np.sin(2 * np.pi * f * t) * np.exp(-t / 1.1) * np.clip(t / 0.03, 0, 1) * np.clip((4 - t) / 0.5, 0, 1)
        add(buf, int(pos * SR), tone * high.uniform(0.14, 0.22), high.uniform(0.25, 0.75))
        pos += high.uniform(3.0, 6.5)
    # Soft room: wrapped convolution keeps the loop seamless.
    n = int(2.6 * SR)
    freqs = np.fft.rfftfreq(LENGTH, 1 / SR)
    out = np.zeros_like(buf)
    for ch in (0, 1):
        ir = rng.standard_normal(n) * np.exp(-np.arange(n) / (0.55 * SR)) * np.clip(np.arange(n) / (0.02 * SR), 0, 1)
        ir /= np.sqrt((ir ** 2).sum())
        wet = np.fft.rfft(ir, LENGTH) / (1 + (freqs / 2200) ** 2)
        out[:, ch] = np.fft.irfft(np.fft.rfft(buf[:, ch]) * (1 + 0.38 * wet), LENGTH)
    return out * 10 ** (-29 / 20) / np.sqrt((out ** 2).mean())


def main() -> None:
    for name, cfg in THEMES.items():
        x = compose(cfg).astype("float32")
        assert np.abs(x).max() < 0.9
        with sf.SoundFile(OUT / f"ambience_{name}.ogg", "w", SR, 2, format="OGG", subtype="VORBIS", compression_level=0.6) as f:
            for i in range(0, len(x), SR):
                f.write(x[i:i + SR])
        print(name, "peak %.2f" % np.abs(x).max())


if __name__ == "__main__":
    main()
