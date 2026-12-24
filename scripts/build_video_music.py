"""The seven seconds of music under a shared timelapse video, made from the app's own
sounds: soft notes while the painting fills in, the finish music as the artwork appears,
and one last chord on the end card. Times match VIDEO_* in scenes/canvas/video_film.gd.

Needs numpy, soundfile and macOS (afconvert).
"""

from __future__ import annotations

import subprocess
import tempfile
from pathlib import Path

import numpy as np
import soundfile as sf

ROOT = Path(__file__).resolve().parents[1] / "client-godot" / "assets"
OUT = ROOT / "video" / "finish_music.m4a"
RATE = 44100
LENGTH = 7.0
NOTES = [0, 2, 4, 2, 5, 4, 7, 5, 6, 7]  # one every 0.32 s while painting


def load(name: str) -> np.ndarray:
    data, rate = sf.read(ROOT / "audio" / name, always_2d=True)
    mono = data.mean(axis=1)
    x = np.arange(int(len(mono) * RATE / rate)) * rate / RATE
    return np.interp(x, np.arange(len(mono)), mono)


def main() -> None:
    mix = np.zeros((int(LENGTH * RATE) + RATE, 2))

    def put(sound: np.ndarray, at: float, gain: float, pan: float = 0.0) -> None:
        i = int(at * RATE)
        n = min(len(sound), len(mix) - i)
        mix[i:i + n, 0] += sound[:n] * gain * (1.0 - max(0.0, pan))
        mix[i:i + n, 1] += sound[:n] * gain * (1.0 + min(0.0, pan))

    for k, note in enumerate(NOTES):
        put(load(f"note_{note}.wav"), 0.10 + k * 0.32, 0.34 + 0.02 * k, 0.35 * (-1) ** k)
    put(load("art_reveal.wav"), 3.35, 0.55)
    put(load("stinger_complete.ogg"), 3.40, 0.85)
    put(load("milestone_3.wav"), 5.55, 0.45)

    # A little room, so the pieces sit together.
    wet = np.zeros_like(mix)
    for delay, gain in ((0.031, 0.22), (0.067, 0.16), (0.113, 0.12), (0.181, 0.08), (0.263, 0.05)):
        d = int(delay * RATE)
        wet[d:] += mix[:-d, ::-1] * gain
    mix = (mix + wet)[: int(LENGTH * RATE)]
    fade = int(0.9 * RATE)
    mix[-fade:] *= np.linspace(1.0, 0.0, fade)[:, None] ** 1.5
    mix *= 0.80 / np.abs(mix).max()

    OUT.parent.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        wav = Path(tmp) / "mix.wav"
        sf.write(wav, mix, RATE, subtype="PCM_16")
        subprocess.run(["afconvert", wav, OUT, "-f", "m4af", "-d", "aac", "-b", "160000", "-q", "127"], check=True)
    rms = 20 * np.log10([np.sqrt((mix[int(t * RATE):int((t + 1) * RATE)] ** 2).mean()) + 1e-9 for t in range(7)])
    print(OUT.stat().st_size, "bytes; loudness each second:", rms.round(1))


if __name__ == "__main__":
    main()
