#!/usr/bin/env python3
"""Render the short sound effects and the music phrases zen_phrase_4 to 9.

Every pitch is in D major pentatonic (D E F# A B), like the finish music and
the ambience, so any two sounds can overlap. Phone speakers play almost nothing
below 400 Hz, so each sound carries its message above that.
Needs numpy and soundfile. Seeds are fixed: the same script gives the same files.
"""
import sys
from pathlib import Path

import numpy as np
import soundfile as sf

OUT = Path(__file__).resolve().parent.parent / "client-godot" / "assets" / "audio"
SR = 44100
rng = np.random.default_rng(5)

D5, E5, FS5, A5, B5, D6, E6, FS6, A6 = 587.33, 659.26, 739.99, 880.0, 987.77, 1174.66, 1318.51, 1479.98, 1760.0


def secs(d: float) -> np.ndarray:
    return np.arange(int(d * SR)) / SR


def tone(f: float, dur: float, decay: float, partials=((1, 1.0, 1.0), (4, 0.18, 0.4)), attack: float = 0.004) -> np.ndarray:
    """A struck note. partials: (ratio, level, decay relative to the main one)."""
    t = secs(dur)
    out = sum(a * np.sin(2 * np.pi * f * r * t) * np.exp(-t / (decay * d)) for r, a, d in partials)
    return out * np.clip(t / attack, 0, 1) * np.clip((dur - t) / 0.02, 0, 1)


def noise(dur: float, low: float, high: float, soft: float = 0.35) -> np.ndarray:
    """Noise between two frequencies with soft shoulders, peak 1."""
    n = int(dur * SR)
    spec = np.fft.rfft(rng.standard_normal(n))
    f = np.maximum(np.fft.rfftfreq(n, 1 / SR), 1.0)
    spec *= np.exp(-(np.maximum(np.log2(low / f), 0) / soft) ** 2) * np.exp(-(np.maximum(np.log2(f / high), 0) / soft) ** 2)
    x = np.fft.irfft(spec, n)
    return x / np.abs(x).max()


def bump(dur: float, rise: float) -> np.ndarray:
    """Smooth envelope from 0 up to 1 at `rise` and back to 0."""
    x = np.arange(int(dur * SR)) / (dur * SR)
    r = rise / dur
    return np.where(x < r, np.sin(np.pi / 2 * x / r) ** 2, np.cos(np.pi / 2 * np.clip((x - r) / (1 - r), 0, 1)) ** 2)


def mix(dur: float, *parts) -> np.ndarray:
    """parts: (start seconds, level, mono samples)."""
    out = np.zeros(int(dur * SR))
    for at, level, x in parts:
        i = int(at * SR)
        x = x[: max(0, len(out) - i)]
        out[i:i + len(x)] += level * x
    return out


def room(x: np.ndarray, tail: float, wet: float, cut: float = 3200) -> np.ndarray:
    n = int(tail * SR)
    ir = rng.standard_normal(n) * np.exp(-np.arange(n) / (tail * SR / 5)) * np.clip(np.arange(n) / (0.006 * SR), 0, 1)
    ir /= np.sqrt((ir ** 2).sum())
    size = len(x) + n
    f = np.fft.rfftfreq(size, 1 / SR)
    return np.fft.irfft(np.fft.rfft(x, size) * (1 + wet * np.fft.rfft(ir, size) / (1 + (f / cut) ** 2)), size)


def save(name: str, x: np.ndarray, peak: float) -> None:
    x = x * peak / np.abs(x).max()
    k = min(len(x), int(0.015 * SR))
    x[-k:] *= np.linspace(1, 0, k)
    sf.write(OUT / f"{name}.wav", x.astype("float32"), SR, subtype="PCM_16")
    print(f"{name}: {len(x) / SR:.2f} s")


GLASS = ((1, 1.0, 1.0), (2.76, 0.28, 0.45), (5.4, 0.10, 0.2))
COIN = ((1, 1.0, 1.0), (1.503, 0.45, 0.8), (2.76, 0.22, 0.4))
WOOD = ((1, 1.0, 1.0), (2.0, 0.5, 0.6), (3.9, 0.15, 0.3))
CHIME = ((1, 1.0, 1.0), (2, 0.22, 0.6), (3, 0.07, 0.4))


def effects() -> None:
    # Fill notes: velvety marimba, one file per step so they start at once.
    for i, f in enumerate((D5, E5, FS5, A5, B5, D6, E6, FS6)):
        save(f"note_{i}", tone(f, 0.5, 0.115, ((1, 1.0, 1.0), (4, 0.18, 0.4))), 0.5)
    t = secs(0.03)
    save("note_dab", noise(0.03, 900, 5200) * np.clip(t / 0.002, 0, 1) * np.exp(-t * 130), 0.22)

    # Wax seal: soft thump, wax giving way, then the wooden handle.
    t = secs(0.45)
    thump = np.sin(2 * np.pi * (74 * t + 30 * (1 - np.exp(-t * 30)) / 30)) * np.exp(-t / 0.075) * np.clip(t / 0.003, 0, 1)
    press = noise(0.45, 500, 1800) * bump(0.45, 0.035) ** 2 * np.exp(-t / 0.10)
    knock = tone(620, 0.2, 0.030, attack=0.0015, partials=((1, 1.0, 1.0), (2.0, 0.55, 0.7)))
    save("foley_wax_seal", mix(0.45, (0, 0.6, thump), (0.012, 1.0, press), (0.0, 0.7, knock)), 0.72)

    # Picking a colour: a small ceramic tick.
    save("ui_pick", mix(0.09, (0, 1.0, tone(2350, 0.09, 0.012, GLASS, 0.0008)), (0, 0.25, tone(1175, 0.09, 0.016, attack=0.001))), 0.16)
    # Wrong tap: muted wood, falling a little.
    t = secs(0.11)
    f = 392 + 48 * np.exp(-t * 40)
    ph = 2 * np.pi * np.cumsum(f) / SR
    tock = (np.sin(ph) + 0.55 * np.sin(2 * ph) + 0.18 * np.sin(4.1 * ph)) * np.exp(-t / 0.022) * np.clip(t / 0.0015, 0, 1)
    save("ui_tock", tock, 0.34)
    save("hint_empty", mix(0.32, (0, 1.0, tock), (0.13, 0.7, tone(392, 0.12, 0.025, WOOD, 0.0015))), 0.30)
    save("ui_undo", mix(0.36, (0, 1.0, tone(A5, 0.3, 0.06)), (0.085, 0.9, tone(E5, 0.27, 0.075))), 0.30)
    save("ui_redo", mix(0.36, (0, 0.9, tone(E5, 0.3, 0.06)), (0.085, 1.0, tone(A5, 0.27, 0.075))), 0.30)
    # Clear: a cloth drawn across paper, there and back.
    a = noise(0.26, 1100, 4200) * bump(0.26, 0.11)
    b = noise(0.30, 800, 3000) * bump(0.30, 0.10)
    save("ui_clear", mix(0.55, (0, 1.0, a), (0.21, 0.8, b)), 0.26)
    notes = (D6, FS6, A6, 2 * D6, 2 * E6)
    save("hint_shimmer", room(mix(0.85, *[(0.055 * i, 1.0 - 0.12 * i, tone(f, 0.5, 0.13, GLASS, 0.006)) for i, f in enumerate(notes)]), 0.5, 0.35, 5000), 0.24)

    plink = lambda f, d=0.055: tone(f, 0.32, d, COIN, 0.001)
    save("coin_plink", plink(A6), 0.24)
    save("coin_gain", mix(0.55, (0, 0.8, plink(D6)), (0.07, 0.9, plink(FS6)), (0.14, 1.0, plink(A6, 0.09))), 0.32)
    save("coin_spend", mix(0.42, (0, 1.0, plink(FS6)), (0.08, 0.8, plink(D6, 0.07)), (0.0, 0.2, noise(0.12, 2500, 6000) * bump(0.12, 0.02))), 0.28)
    save("switch_on", mix(0.10, (0, 1.0, tone(1050, 0.08, 0.009, WOOD, 0.0008)), (0.022, 0.7, tone(1400, 0.07, 0.009, WOOD, 0.0008))), 0.20)
    save("switch_off", mix(0.10, (0, 1.0, tone(1400, 0.08, 0.009, WOOD, 0.0008)), (0.022, 0.7, tone(930, 0.07, 0.010, WOOD, 0.0008))), 0.20)

    arp = mix(1.7, *[(0.105 * i, 0.75 + 0.06 * i, tone(f, 1.0, 0.24, CHIME, 0.005)) for i, f in enumerate((D5, FS5, A5, D6, FS6))])
    save("unlock_arpeggio", room(arp, 0.9, 0.40), 0.42)
    crinkle = np.zeros(int(0.62 * SR))
    for _ in range(46):
        at = int(rng.beta(1.6, 2.2) * 0.55 * SR)
        d = int(rng.uniform(0.006, 0.03) * SR)
        g = noise(d / SR, rng.uniform(1200, 3000), rng.uniform(3800, 7000)) * np.exp(-np.arange(d) / (d / 4))
        crinkle[at:at + d] += g * rng.uniform(0.2, 1.0)
    save("gift_rustle", crinkle + 0.35 * np.pad(noise(0.5, 1500, 4500) * bump(0.5, 0.18), (0, len(crinkle) - int(0.5 * SR))), 0.30)
    t = secs(0.34)
    puff = noise(0.34, 350, 1900) * np.clip(t / 0.004, 0, 1) * np.exp(-t / 0.055)
    save("confetti_puff", mix(0.5, (0, 1.0, puff), (0.05, 0.22, noise(0.4, 3000, 7500) * bump(0.4, 0.06))), 0.34)
    save("ready_chime", room(mix(0.95, (0, 0.85, tone(A5, 0.7, 0.17, CHIME)), (0.13, 1.0, tone(D6, 0.8, 0.22, CHIME))), 0.6, 0.32), 0.34)
    chords = ((D5, A5), (D5, FS5, B5), (FS5, A5, D6))
    for i, chord in enumerate(chords):
        save(f"milestone_{i + 1}", room(mix(1.2, *[(0.05 * j, 0.9, tone(f, 1.1, 0.26, CHIME, 0.012)) for j, f in enumerate(chord)]), 0.8, 0.40), 0.30)
    # The art arriving: a breath that climbs and opens into the finish music.
    d = 1.25
    t = secs(d)
    up = sum(noise(d, f * 0.8, f * 1.3, 0.2) * np.exp(-((t / d - c) / 0.24) ** 2) for f, c in ((450, .2), (900, .45), (1800, .7), (3400, .9)))
    glow = sum(np.sin(2 * np.pi * f * t) * (t / d) ** 2 for f in (D5, A5, D6))
    save("art_reveal", (up + 0.22 * glow) * np.clip((d - t) / 0.28, 0, 1) ** 1.5, 0.24)


# Same felt piano as phrases 1 to 3: (seconds, frequency), long gaps, soft endings.
B3, D4, E4, FS4, A4, B4 = 246.94, 293.66, 329.63, 369.99, 440.0, 493.88
PHRASES = {
    4: ((0.1, FS4), (1.2, A4), (2.2, B4), (3.4, FS5), (4.8, E5)),
    5: ((0.1, D4), (0.9, FS4), (1.7, B4), (3.0, A4), (4.6, FS4)),
    6: ((0.1, A4), (1.3, D5), (2.4, B4), (3.2, A4), (4.7, E4), (4.7, A4)),
    7: ((0.1, E4), (1.0, FS4), (2.0, A4), (3.6, D5), (3.7, FS4)),
    8: ((0.1, B4), (1.1, A4), (2.1, FS4), (3.3, D4), (4.8, A4), (4.9, D5)),
    9: ((0.1, D5), (1.4, E5), (2.5, A4), (3.9, B4), (5.2, FS4)),
}


def phrases() -> None:
    for num, score in PHRASES.items():
        ch = []
        for side in (0, 1):
            x = np.zeros(int(8.6 * SR))
            for k, (at, f) in enumerate(score):
                pan = 0.38 + 0.24 * ((k * 2) % 5) / 4
                v = (0.9, 1.0, 0.95, 0.9, 0.78, 0.7)[k]
                n = tone(f, 3.2, 0.62, ((1, 1.0, 1.0), (2, 0.16, 0.55), (3, 0.03, 0.35)), 0.014)
                i = int(at * SR)
                n = n[: len(x) - i]
                x[i:i + len(n)] += v * n * (np.cos(pan * np.pi / 2) if side == 0 else np.sin(pan * np.pi / 2))
            ch.append(room(x, 1.6, 0.35, 2400)[: int(9.5 * SR)])
        x = np.stack(ch, 1)
        x *= 10 ** (-28.6 / 20) / np.sqrt((x ** 2).mean())
        x[-SR // 2:] *= np.linspace(1, 0, SR // 2)[:, None]
        with sf.SoundFile(OUT / f"zen_phrase_{num}.ogg", "w", SR, 2, format="OGG", subtype="VORBIS", compression_level=0.6) as f:
            for i in range(0, len(x), SR):
                f.write(x[i:i + SR].astype("float32"))
        print(f"zen_phrase_{num}: peak {np.abs(x).max():.2f}")


def seal() -> None:
    """The three moments of the big wax seal: pour, stamp, reveal."""
    global rng
    rng = np.random.default_rng(6)
    # Thick wax running into a pool: soft blips over a low hiss.
    pour = 0.30 * noise(0.80, 420, 1500) * bump(0.80, 0.22)
    for i in range(17):
        at = 0.05 + 0.60 * i / 17 + rng.uniform(0, 0.025)
        d = rng.uniform(0.05, 0.09)
        t = secs(d)
        f = rng.uniform(430, 760) * (1 + 0.55 * t / d)
        blip = np.sin(2 * np.pi * np.cumsum(f) / SR) * bump(d, d * 0.25)
        i0 = int(at * SR)
        n = min(len(blip), len(pour) - i0)
        pour[i0:i0 + n] += rng.uniform(0.35, 0.9) * blip[:n]
    save("wax_pour", room(pour, 0.25, 0.25), 0.30)

    # The stamp: a heavy thump, brass on wax, wax giving way.
    t = secs(0.75)
    thump = np.sin(2 * np.pi * (62 * t + 52 * (1 - np.exp(-t * 26)) / 26)) * np.exp(-t / 0.13) * np.clip(t / 0.002, 0, 1)
    body = np.sin(2 * np.pi * (185 * t + 90 * (1 - np.exp(-t * 40)) / 40)) * np.exp(-t / 0.06) * np.clip(t / 0.002, 0, 1)
    knock = tone(560, 0.3, 0.045, attack=0.0012, partials=((1, 1.0, 1.0), (2.0, 0.6, 0.7), (3.7, 0.25, 0.4)))
    brass = tone(1480, 0.5, 0.07, GLASS, 0.001)
    squish = noise(0.45, 450, 2100) * bump(0.45, 0.05) ** 2
    save("wax_stamp", room(mix(0.75, (0, 0.95, thump), (0, 0.7, body), (0, 0.75, knock), (0, 0.10, brass), (0.012, 0.75, squish)), 0.35, 0.22), 0.86)

    # The stamp lets go with a small pop, then gold: a rising D major shimmer.
    t = secs(0.07)
    pop = np.sin(2 * np.pi * np.cumsum(520 + 900 * t / 0.07) / SR) * bump(0.07, 0.012)
    notes = (A5, D6, FS6, A6, 2 * D6)
    shine = [(0.05 + 0.06 * i, 0.85 - 0.09 * i, tone(f, 1.0, 0.24, CHIME, 0.004)) for i, f in enumerate(notes)]
    save("wax_reveal", room(mix(1.35, (0, 0.8, pop), *shine), 0.9, 0.45, 5000), 0.34)


def sound_sets() -> None:
    """The coloring sounds of the Shop: the pitches of the fill notes on other instruments."""
    global rng
    rng = np.random.default_rng(7)
    steps = (D5, E5, FS5, A5, B5, D6, E6, FS6)

    def loud_as_classic(x: np.ndarray, f: float) -> float:
        """Peak at which `x` is as loud in its first 0.3 s as the classic note."""
        n = int(0.3 * SR)
        ref = tone(f, 0.5, 0.115, ((1, 1.0, 1.0), (4, 0.18, 0.4)))
        ref *= 0.5 / np.abs(ref).max()
        x = x / np.abs(x).max()
        x = np.pad(x, (0, max(0, n - len(x))))
        return float(min(0.72, np.sqrt((ref[:n] ** 2).mean() / (x[:n] ** 2).mean())))

    def click(dur: float, low: float, high: float, decay: float) -> np.ndarray:
        t = secs(dur)
        return noise(dur, low, high) * np.clip(t / 0.0012, 0, 1) * np.exp(-t / decay)

    def kalimba(f: float) -> np.ndarray:
        tine = tone(f, 1.0, 0.24, ((1, 1.0, 1.0), (2.0, 0.14, 0.5), (5.42, 0.16, 0.12), (6.8, 0.06, 0.08)), 0.002)
        return mix(1.0, (0, 1.0, tine), (0, 0.16, click(0.03, 700, 2200, 0.007)))

    def music_box(f: float) -> np.ndarray:
        comb = tone(f, 1.2, 0.30, ((1, 0.62, 1.0), (2.0, 1.0, 0.75), (4.08, 0.30, 0.35), (6.2, 0.10, 0.2)), 0.001)
        return room(mix(1.2, (0, 1.0, comb), (0, 0.05, click(0.02, 3500, 7500, 0.004))), 0.4, 0.22, 6000)

    def soft_piano(f: float) -> np.ndarray:
        parts = ((1, 1.0, 1.0), (2.001, 0.34, 0.7), (3.004, 0.11, 0.5), (4.009, 0.04, 0.35))
        strings = sum(tone(f * d, 1.3, 0.36, parts, 0.007) for d in (0.9994, 1.0, 1.0007))
        low = tone(f / 2, 1.3, 0.40, parts, 0.009)
        return room(mix(1.3, (0, 1 / 3, strings), (0, 0.38, low), (0, 0.07, click(0.05, 300, 1300, 0.012))), 0.5, 0.20, 2600)

    def rain_drop(f: float) -> np.ndarray:
        # A drop sings a rising note as its bubble closes, and a smaller one answers.
        def plip(f0: float, d: float) -> np.ndarray:
            t = secs(d)
            sweep = f0 * (1 - 0.34 * np.exp(-t / 0.016))
            return np.sin(2 * np.pi * np.cumsum(sweep) / SR) * np.clip(t / 0.003, 0, 1) * np.exp(-t / (d * 0.22)) * np.clip((d - t) / 0.02, 0, 1)
        return room(mix(0.6, (0, 1.0, plip(f, 0.40)), (0.075, 0.26, plip(f * 2, 0.16))), 0.7, 0.42, 4200)

    for name, voice, dab in (
        ("kalimba", kalimba, click(0.03, 600, 2600, 0.007)),
        ("music_box", music_box, click(0.02, 3000, 7000, 0.004)),
        ("soft_piano", soft_piano, click(0.05, 300, 1600, 0.012)),
        ("rain_drops", rain_drop, click(0.05, 1800, 6500, 0.010)),
    ):
        (OUT / f"fill_{name}").mkdir(exist_ok=True)
        for i, f in enumerate(steps):
            x = voice(f)
            save(f"fill_{name}/note_{i}", x, loud_as_classic(x, f))
        save(f"fill_{name}/dab", dab, 0.16)


PARTS = {"effects": effects, "phrases": phrases, "seal": seal, "sound_sets": sound_sets}

if __name__ == "__main__":
    # `build_sounds.py seal sound_sets` renders only those; no names renders everything.
    for part in sys.argv[1:] or PARTS:
        PARTS[part]()
