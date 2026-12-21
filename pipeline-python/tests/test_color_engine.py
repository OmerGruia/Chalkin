"""Unit tests for the perceptual color engine (Oklab, OKLCH, CIEDE2000, pigment naming, K-Means++)."""

from __future__ import annotations

import numpy as np

from pipeline.color_engine import (
    STUDIO_PIGMENTS,
    build_palette_entries,
    ciede2000,
    cluster_palette_oklab,
    name_pigment,
    oklab_to_oklch,
    oklab_to_rgb,
    rgb_to_lab_f32,
    rgb_to_oklab,
    sort_palette_oklch,
)


def test_oklab_roundtrip_accuracy() -> None:
    rng = np.random.default_rng(123)
    rgb = rng.integers(0, 256, size=(256, 3)).astype(np.float32)
    # Include primaries and grays
    specials = np.array(
        [[0, 0, 0], [255, 255, 255], [255, 0, 0], [0, 255, 0], [0, 0, 255], [128, 128, 128]],
        dtype=np.float32,
    )
    all_rgb = np.vstack([rgb, specials])
    back = oklab_to_rgb(rgb_to_oklab(all_rgb))
    assert np.max(np.abs(back - all_rgb)) < 0.5


def test_oklch_ranges() -> None:
    rgb = np.array([[255, 0, 0], [0, 255, 0], [0, 0, 255], [128, 128, 128]], dtype=np.float32)
    lch = oklab_to_oklch(rgb_to_oklab(rgb))
    assert lch.shape == (4, 3)
    assert np.all((lch[:, 0] >= 0.0) & (lch[:, 0] <= 1.05))
    assert np.all(lch[:, 1] >= 0.0)
    assert np.all((lch[:, 2] >= 0.0) & (lch[:, 2] < 360.0))
    # Neutral gray has near-zero chroma
    assert lch[3, 1] < 1e-3


def test_ciede2000_sharma_2005_vectors() -> None:
    """Spot-check published Sharma, Wu & Dalal (2005) Table 1 test pairs."""
    pairs = [
        ((50.0000, 2.6772, -79.7751), (50.0000, 0.0000, -82.7485), 2.0425),
        ((50.0000, 3.1571, -77.2803), (50.0000, 0.0000, -82.7485), 2.8615),
        ((50.0000, 2.8361, -74.0200), (50.0000, 0.0000, -82.7485), 3.4412),
        ((50.0000, -1.3802, -84.2814), (50.0000, 0.0000, -82.7485), 1.0000),
        ((50.0000, 0.0000, 0.0000), (50.0000, -1.0000, 2.0000), 2.3669),
        ((2.0776, 0.0795, -1.1350), (0.9033, -0.0636, -0.5514), 0.9082),
        ((90.8027, -2.0831, 1.4410), (91.1528, -1.6435, 0.0447), 1.4441),
        ((60.2574, -34.0099, 36.2677), (60.4626, -34.1751, 39.4387), 1.2644),
    ]
    lab1 = np.array([p[0] for p in pairs], dtype=np.float32)
    lab2 = np.array([p[1] for p in pairs], dtype=np.float32)
    expected = np.array([p[2] for p in pairs], dtype=np.float32)
    got = ciede2000(lab1, lab2)
    assert np.allclose(got, expected, atol=0.01)


def test_rgb_to_lab_f32_reference_points() -> None:
    rgb = np.array([[0, 0, 0], [255, 255, 255]], dtype=np.float32)
    lab = rgb_to_lab_f32(rgb)
    assert np.allclose(lab[0], [0.0, 0.0, 0.0], atol=1e-2)
    assert np.allclose(lab[1], [100.0, 0.0, 0.0], atol=0.2)


def test_pigment_naming_curated_and_unique() -> None:
    assert len(STUDIO_PIGMENTS) >= 110
    used: set[str] = set()
    # Two identical cerulean-ish colors should disambiguate cleanly without "Tone N"
    colors = np.array(
        [[144, 188, 218], [146, 187, 217], [192, 96, 66], [214, 166, 76]],
        dtype=np.float32,
    )
    entries = build_palette_entries(colors)
    names = [str(e["name"]) for e in entries]
    assert len(set(names)) == len(names)
    for n in names:
        assert not n.startswith("Tone ")
    assert name_pigment([144, 188, 218]) == "Cerulean Mist"
    used.add("Cerulean Mist")
    alt = name_pigment([144, 188, 218], used_names=used)
    assert alt != "Cerulean Mist"
    assert not alt.startswith("Tone ")


def test_cluster_palette_deterministic_and_adaptive() -> None:
    # Minimal 3-color composition should adapt down instead of inventing fake swatches
    reg_rgb = np.array(
        [[240, 236, 228], [238, 234, 226], [52, 112, 168], [212, 86, 62]],
        dtype=np.float32,
    )
    reg_areas = np.array([10000, 9000, 5000, 4000], dtype=np.int64)
    c1, _, _, a1 = cluster_palette_oklab(
        reg_rgb, reg_areas, target_colors=12, min_delta_e=10.0, seed=42, adaptive_min_colors=2
    )
    c2, _, _, a2 = cluster_palette_oklab(
        reg_rgb, reg_areas, target_colors=12, min_delta_e=10.0, seed=42, adaptive_min_colors=2
    )
    assert np.allclose(c1, c2)
    assert np.array_equal(a1, a2)
    assert c1.shape[0] <= 3


def test_sort_palette_oklch_neutrals_last() -> None:
    rgb = np.array(
        [
            [200, 200, 200],  # neutral light
            [40, 40, 40],     # neutral dark
            [210, 60, 55],    # red
            [60, 120, 200],   # blue
            [70, 160, 90],    # green
        ],
        dtype=np.float32,
    )
    order = sort_palette_oklch(rgb_to_oklab(rgb))
    # Last two indices must be the two neutrals (0 and 1), ordered light-to-dark
    assert list(order[-2:]) == [0, 1]
