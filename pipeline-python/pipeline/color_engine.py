"""Perceptual color engine (Oklab, OKLCH, exact CIEDE2000, pigment naming, K-Means++).

Pure NumPy/SciPy-free vectorized float32 implementation designed for Chalkin's
offline Painting-to-PBN pipeline v2.
"""

from __future__ import annotations

import math
from typing import Iterable

import numpy as np

# ---------------------------------------------------------------------------
# sRGB <-> Linear <-> Oklab / OKLCH / CIE Lab (D65)
# ---------------------------------------------------------------------------


def _srgb_to_linear(c: np.ndarray) -> np.ndarray:
    """Convert sRGB in [0, 1] (float32) to linear RGB."""
    return np.where(c <= 0.04045, c / 12.92, np.power(np.maximum((c + 0.055) / 1.055, 0.0), 2.4))


def _linear_to_srgb(c: np.ndarray) -> np.ndarray:
    """Convert linear RGB (float32) to sRGB in [0, 1]."""
    c = np.maximum(c, 0.0)
    return np.where(c <= 0.0031308, 12.92 * c, 1.055 * np.power(c, 1.0 / 2.4) - 0.055)


def rgb_to_oklab(rgb: np.ndarray) -> np.ndarray:
    """Convert sRGB array (..., 3) in [0, 255] to float32 Oklab (L, a, b).

    Uses Bjorn Ottosson's exact D65 sRGB -> Oklab matrices.
    """
    arr = np.asarray(rgb, dtype=np.float32) / 255.0
    lin = _srgb_to_linear(np.clip(arr, 0.0, 1.0))
    r, g, b = lin[..., 0], lin[..., 1], lin[..., 2]

    l = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b
    m = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b
    s = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b

    l_ = np.cbrt(l)
    m_ = np.cbrt(m)
    s_ = np.cbrt(s)

    L = 0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_
    a = 1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_
    b_ = 0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_

    return np.stack([L, a, b_], axis=-1).astype(np.float32)


def oklab_to_rgb(oklab: np.ndarray) -> np.ndarray:
    """Convert float32 Oklab (..., 3) to sRGB float32 (..., 3) clipped to [0, 255]."""
    arr = np.asarray(oklab, dtype=np.float32)
    L, a, b = arr[..., 0], arr[..., 1], arr[..., 2]

    l_ = L + 0.3963377774 * a + 0.2158037573 * b
    m_ = L - 0.1055613458 * a - 0.0638541728 * b
    s_ = L - 0.0894841775 * a - 1.2914855480 * b

    l = l_ * l_ * l_
    m = m_ * m_ * m_
    s = s_ * s_ * s_

    r = +4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s
    g = -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s
    b_ = -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s

    lin = np.stack([r, g, b_], axis=-1)
    srgb = np.clip(_linear_to_srgb(lin), 0.0, 1.0)
    return (srgb * 255.0).astype(np.float32)


def oklab_to_oklch(oklab: np.ndarray) -> np.ndarray:
    """Convert Oklab (..., 3) to OKLCH (L, C, h_deg in [0, 360))."""
    arr = np.asarray(oklab, dtype=np.float32)
    L, a, b = arr[..., 0], arr[..., 1], arr[..., 2]
    C = np.sqrt(a * a + b * b)
    h = np.degrees(np.arctan2(b, a)) % 360.0
    return np.stack([L, C, h], axis=-1).astype(np.float32)


def rgb_to_lab_f32(rgb: np.ndarray) -> np.ndarray:
    """Convert sRGB array (..., 3) in [0, 255] to float32 CIE 1976 Lab (D65).

    Output ranges: L in [0, 100], a and b approximately in [-128, 127].
    """
    arr = np.asarray(rgb, dtype=np.float32) / 255.0
    lin = _srgb_to_linear(np.clip(arr, 0.0, 1.0))
    r, g, b = lin[..., 0], lin[..., 1], lin[..., 2]

    # D65 white point normalized XYZ
    x = (0.4124564 * r + 0.3575761 * g + 0.1804375 * b) / 0.95047
    y = 0.2126729 * r + 0.7151522 * g + 0.0721750 * b
    z = (0.0193339 * r + 0.1191920 * g + 0.9503041 * b) / 1.08883

    eps = 216.0 / 24389.0  # (6/29)^3
    kappa = 24389.0 / 27.0

    def _f(t: np.ndarray) -> np.ndarray:
        return np.where(t > eps, np.cbrt(np.maximum(t, 0.0)), (kappa * t + 16.0) / 116.0)

    fx, fy, fz = _f(x), _f(y), _f(z)
    L = 116.0 * fy - 16.0
    a = 500.0 * (fx - fy)
    b_ = 200.0 * (fy - fz)
    return np.stack([L, a, b_], axis=-1).astype(np.float32)


def ciede2000(
    lab1: np.ndarray,
    lab2: np.ndarray,
    kL: float = 1.0,
    kC: float = 1.0,
    kH: float = 1.0,
) -> np.ndarray:
    """Exact Sharma, Wu & Dalal (2005) CIEDE2000 color difference (vectorized float32).

    Accepts any broadcastable arrays with trailing dimension 3 in standard CIE Lab units
    (L in [0, 100], a/b in approx [-128, 127]).
    """
    l1 = np.asarray(lab1, dtype=np.float32)
    l2 = np.asarray(lab2, dtype=np.float32)

    L1, a1, b1 = l1[..., 0], l1[..., 1], l1[..., 2]
    L2, a2, b2 = l2[..., 0], l2[..., 1], l2[..., 2]

    # Use float64 internally for intermediate precision on Sharma-2005 test vectors
    L1 = L1.astype(np.float64)
    a1 = a1.astype(np.float64)
    b1 = b1.astype(np.float64)
    L2 = L2.astype(np.float64)
    a2 = a2.astype(np.float64)
    b2 = b2.astype(np.float64)

    C1 = np.hypot(a1, b1)
    C2 = np.hypot(a2, b2)
    C_bar = 0.5 * (C1 + C2)

    C_bar7 = C_bar ** 7
    pow25_7 = 25.0 ** 7
    G = 0.5 * (1.0 - np.sqrt(C_bar7 / (C_bar7 + pow25_7)))

    a1p = (1.0 + G) * a1
    a2p = (1.0 + G) * a2

    C1p = np.hypot(a1p, b1)
    C2p = np.hypot(a2p, b2)

    def _hp(bp: np.ndarray, ap: np.ndarray) -> np.ndarray:
        h = np.degrees(np.arctan2(bp, ap))
        return np.where(h < 0.0, h + 360.0, h)

    zero_c1 = C1p == 0.0
    zero_c2 = C2p == 0.0
    h1p = np.where(zero_c1 & (b1 == 0.0), 0.0, _hp(b1, a1p))
    h2p = np.where(zero_c2 & (b2 == 0.0), 0.0, _hp(b2, a2p))

    dLp = L2 - L1
    dCp = C2p - C1p

    prod_zero = (C1p * C2p) == 0.0
    dh_raw = h2p - h1p
    dhp = np.where(
        prod_zero,
        0.0,
        np.where(
            np.abs(dh_raw) <= 180.0,
            dh_raw,
            np.where(dh_raw > 180.0, dh_raw - 360.0, dh_raw + 360.0),
        ),
    )
    dHp = 2.0 * np.sqrt(C1p * C2p) * np.sin(np.radians(0.5 * dhp))

    Lp_bar = 0.5 * (L1 + L2)
    Cp_bar = 0.5 * (C1p + C2p)

    hp_sum = h1p + h2p
    hp_diff = np.abs(h1p - h2p)
    Hp_bar = np.where(
        prod_zero,
        hp_sum,
        np.where(
            hp_diff <= 180.0,
            0.5 * hp_sum,
            np.where(hp_sum < 360.0, 0.5 * (hp_sum + 360.0), 0.5 * (hp_sum - 360.0)),
        ),
    )

    T = (
        1.0
        - 0.17 * np.cos(np.radians(Hp_bar - 30.0))
        + 0.24 * np.cos(np.radians(2.0 * Hp_bar))
        + 0.32 * np.cos(np.radians(3.0 * Hp_bar + 6.0))
        - 0.20 * np.cos(np.radians(4.0 * Hp_bar - 63.0))
    )

    dTheta = 30.0 * np.exp(-(((Hp_bar - 275.0) / 25.0) ** 2))
    Cp_bar7 = Cp_bar ** 7
    R_C = 2.0 * np.sqrt(Cp_bar7 / (Cp_bar7 + pow25_7))
    S_L = 1.0 + (0.015 * ((Lp_bar - 50.0) ** 2)) / np.sqrt(20.0 + ((Lp_bar - 50.0) ** 2))
    S_C = 1.0 + 0.045 * Cp_bar
    S_H = 1.0 + 0.015 * Cp_bar * T
    R_T = -np.sin(np.radians(2.0 * dTheta)) * R_C

    tL = dLp / (kL * S_L)
    tC = dCp / (kC * S_C)
    tH = dHp / (kH * S_H)
    dE = np.sqrt(np.maximum(tL * tL + tC * tC + tH * tH + R_T * tC * tH, 0.0))
    return dE.astype(np.float32)


def ciede2000_matrix(labs1: np.ndarray, labs2: np.ndarray) -> np.ndarray:
    """Compute (N, M) pairwise CIEDE2000 matrix."""
    return ciede2000(labs1[:, None, :], labs2[None, :, :])


def simulate_cvd_rgb(rgb: np.ndarray, kind: str = "deuteranopia") -> np.ndarray:
    """Approximate CVD simulation (Viénot 1999 in linear sRGB) for warning checks."""
    arr = np.asarray(rgb, dtype=np.float32) / 255.0
    lin = _srgb_to_linear(np.clip(arr, 0.0, 1.0))
    if kind == "protanopia":
        mat = np.array(
            [
                [0.152286, 1.052583, -0.204868],
                [0.114503, 0.786281, 0.099216],
                [-0.003882, -0.048116, 1.051998],
            ],
            dtype=np.float32,
        )
    else:  # deuteranopia
        mat = np.array(
            [
                [0.367322, 0.860646, -0.227968],
                [0.280085, 0.672501, 0.047413],
                [-0.011820, 0.042940, 0.968881],
            ],
            dtype=np.float32,
        )
    sim_lin = np.einsum("...j,ij->...i", lin, mat)
    return (np.clip(_linear_to_srgb(sim_lin), 0.0, 1.0) * 255.0).astype(np.float32)


# ---------------------------------------------------------------------------
# Curated ~120-pigment studio dictionary + Oklab naming
# ---------------------------------------------------------------------------

STUDIO_PIGMENTS: list[tuple[str, tuple[int, int, int]]] = [
    # Whites, Creams & Pale Neutrals
    ("Porcelain Ivory", (245, 241, 232)),
    ("Chalk White", (239, 237, 230)),
    ("Linen Cream", (238, 226, 206)),
    ("Warm Alabaster", (242, 231, 214)),
    ("Oatmeal Bisque", (223, 206, 183)),
    ("Parchment Sand", (215, 194, 165)),
    ("Champagne Mist", (234, 217, 192)),
    ("Pearl Gray", (214, 214, 210)),
    ("Silver Fog", (190, 194, 196)),
    ("Dove Gray", (166, 168, 166)),
    ("Stone Taupe", (152, 141, 128)),
    ("Warm Greige", (175, 164, 150)),
    ("Slate Pewter", (120, 124, 128)),
    ("Graphite Ash", (88, 92, 96)),
    ("Charcoal Ink", (56, 56, 58)),
    ("Obsidian Espresso", (34, 29, 26)),
    ("Void Ink", (18, 17, 20)),
    # Pale Pinks, Blush & Rose
    ("Petal Blush", (244, 214, 212)),
    ("Sakura Pink", (239, 192, 198)),
    ("Dusty Rose", (201, 141, 145)),
    ("Antique Mauve", (172, 118, 128)),
    ("Peony Rose", (220, 126, 142)),
    ("Camellia Pink", (214, 96, 118)),
    ("Rosewood Berry", (152, 72, 86)),
    ("Mulberry Plum", (122, 54, 74)),
    # Reds, Crimsons & Burgundies
    ("Vermilion Coral", (224, 96, 74)),
    ("Poppy Red", (212, 62, 54)),
    ("Scarlet Lake", (194, 48, 46)),
    ("Crimson Madder", (166, 38, 46)),
    ("Garnet Wine", (128, 34, 42)),
    ("Burgundy Velvet", (96, 28, 38)),
    ("Oxblood Umber", (78, 30, 28)),
    # Terracottas, Corals & Oranges
    ("Shell Peach", (244, 198, 172)),
    ("Apricot Silk", (238, 168, 124)),
    ("Salmon Clay", (224, 134, 108)),
    ("Coral Sunset", (228, 116, 86)),
    ("Burnt Terracotta", (192, 96, 66)),
    ("Sienna Rust", (168, 76, 48)),
    ("Cinnabar Clay", (148, 66, 46)),
    ("Tangerine Peel", (236, 136, 44)),
    ("Persimmon Glow", (224, 112, 38)),
    ("Marigold Amber", (234, 162, 52)),
    ("Spiced Copper", (184, 104, 58)),
    ("Burnt Sienna", (138, 68, 38)),
    # Yellows, Ochres & Golds
    ("Buttercream", (246, 232, 178)),
    ("Lemon Sorbet", (244, 224, 126)),
    ("Mimosa Yellow", (242, 208, 86)),
    ("Cadmium Gold", (234, 186, 56)),
    ("Sunlit Ochre", (214, 166, 76)),
    ("Honey Mustard", (196, 146, 54)),
    ("Raw Ochre", (184, 142, 72)),
    ("Antique Brass", (164, 130, 68)),
    ("Gilded Bronze", (136, 106, 56)),
    ("Flax Straw", (222, 204, 138)),
    ("Wheatfield Gold", (212, 186, 112)),
    # Woods, Tans & Browns
    ("Birch Bark", (202, 174, 142)),
    ("Driftwood Tan", (176, 144, 112)),
    ("Hazelnut Clay", (156, 118, 86)),
    ("Cinnamon Bark", (144, 92, 62)),
    ("Warm Chestnut", (122, 72, 48)),
    ("Walnut Husk", (102, 68, 48)),
    ("Raw Umber", (94, 76, 56)),
    ("Sepia Wash", (112, 86, 62)),
    ("Burnt Umber", (78, 52, 36)),
    ("Dark Cocoa", (62, 42, 32)),
    ("Peat Espresso", (48, 34, 26)),
    ("Teak Timber", (132, 88, 54)),
    # Greens (Chartreuse, Sage, Olive, Emerald, Forest)
    ("Pistachio Mist", (202, 218, 168)),
    ("Chartreuse Bud", (184, 204, 96)),
    ("Lime Moss", (156, 184, 76)),
    ("Matcha Leaf", (138, 164, 92)),
    ("Sage Whisper", (156, 176, 152)),
    ("Eucalyptus", (126, 156, 142)),
    ("Celadon Glaze", (168, 198, 182)),
    ("Olive Canopy", (118, 128, 68)),
    ("Lichen Moss", (108, 122, 86)),
    ("Fern Meadow", (92, 142, 78)),
    ("Basil Leaf", (74, 130, 68)),
    ("Clover Green", (66, 154, 92)),
    ("Viridian Leaf", (54, 136, 102)),
    ("Emerald Tide", (44, 122, 92)),
    ("Jade Mineral", (74, 142, 122)),
    ("Malachite", (42, 114, 86)),
    ("Cypress Pine", (52, 94, 68)),
    ("Forest Shadow", (38, 72, 52)),
    ("Hemlock Deep", (30, 56, 44)),
    ("Moss Umber", (74, 84, 52)),
    # Teals, Aquas & Turquoises
    ("Seafoam Glass", (176, 222, 216)),
    ("Glacier Aqua", (142, 208, 212)),
    ("Lagoon Mint", (102, 188, 186)),
    ("Turquoise Reef", (64, 168, 172)),
    ("Peacock Teal", (42, 132, 140)),
    ("Vermeer Teal", (48, 108, 118)),
    ("Deep Fjord", (34, 82, 94)),
    ("Abyssal Teal", (24, 60, 72)),
    # Blues (Sky, Cerulean, Cobalt, Indigo, Navy)
    ("Cloud Sky", (212, 228, 240)),
    ("Ice Horizon", (184, 212, 232)),
    ("Cerulean Mist", (144, 188, 218)),
    ("Cornflower Blue", (104, 152, 204)),
    ("Powder Blue", (132, 162, 192)),
    ("Slate Sky", (102, 128, 156)),
    ("Aegean Blue", (68, 128, 178)),
    ("Cobalt Azure", (48, 102, 168)),
    ("Delft Blue", (62, 92, 142)),
    ("Prussian Blue", (34, 64, 102)),
    ("Indigo Night", (42, 52, 96)),
    ("Midnight Navy", (28, 38, 68)),
    ("Storm Slate", (66, 78, 96)),
    ("Twilight Blue", (52, 68, 98)),
    # Lavenders, Violets & Plums
    ("Wisteria Mist", (206, 192, 224)),
    ("Lavender Fog", (178, 162, 202)),
    ("Lilac Bloom", (166, 136, 188)),
    ("Periwinkle", (132, 138, 194)),
    ("Iris Violet", (112, 96, 162)),
    ("Amethyst Haze", (128, 86, 142)),
    ("Heather Plum", (108, 72, 108)),
    ("Damson Plum", (84, 48, 78)),
    ("Eggplant Ink", (58, 34, 58)),
    ("Dusk Orchid", (154, 114, 148)),
    ("Fig Violet", (96, 62, 82)),
]

_PIGMENT_NAMES = [p[0] for p in STUDIO_PIGMENTS]
_PIGMENT_RGB = np.array([p[1] for p in STUDIO_PIGMENTS], dtype=np.float32)
_PIGMENT_OKLAB = rgb_to_oklab(_PIGMENT_RGB)


def name_pigment(rgb: np.ndarray | Iterable[float], used_names: set[str] | None = None) -> str:
    """Return a curated studio pigment name matched in Oklab space.

    When `used_names` is passed, prefers an unused nearby pigment before falling
    back to a tasteful tonal qualifier (never generic 'Tone 1..N').
    """
    arr = np.asarray(list(rgb) if not isinstance(rgb, np.ndarray) else rgb, dtype=np.float32)
    target = rgb_to_oklab(arr.reshape(1, 3))[0]
    dists = np.linalg.norm(_PIGMENT_OKLAB - target[None, :], axis=1)
    order = np.argsort(dists)

    if used_names is None:
        return _PIGMENT_NAMES[int(order[0])]

    best_name = _PIGMENT_NAMES[int(order[0])]
    if best_name not in used_names:
        return best_name

    # Try next-closest unused pigment within a generous perceptual radius
    for idx in order[1:12]:
        if float(dists[idx]) <= 0.11:
            cand = _PIGMENT_NAMES[int(idx)]
            if cand not in used_names:
                return cand

    # Clean tonal disambiguation based on lightness difference vs closest pigment
    l_diff = float(target[0] - _PIGMENT_OKLAB[int(order[0]), 0])
    qualifiers = (
        ["Pale", "Light", "Soft", "Mist"]
        if l_diff >= 0.0
        else ["Deep", "Dark", "Rich", "Shadow"]
    )
    for q in qualifiers:
        cand = f"{q} {best_name}"
        if cand not in used_names:
            return cand
    n = 2
    while f"{best_name} {n}" in used_names:
        n += 1
    return f"{best_name} {n}"


# ---------------------------------------------------------------------------
# Deterministic Weighted K-Means++ in Oklab + Hierarchical CIEDE2000 Dedup
# ---------------------------------------------------------------------------


def _compute_region_weights(
    reg_oklab: np.ndarray,
    reg_areas: np.ndarray,
    max_accent_share: float = 0.32,
    min_accent_area_frac: float = 0.0015,
) -> np.ndarray:
    """Combine sqrt(area) with a capped chroma/saliency boost and highlight/shadow anchors."""
    areas = np.maximum(reg_areas.astype(np.float64), 1.0)
    total_area = float(np.sum(areas))
    base = np.sqrt(areas)
    area_frac = areas / max(total_area, 1.0)

    L = reg_oklab[:, 0].astype(np.float64)
    C = np.sqrt(reg_oklab[:, 1].astype(np.float64) ** 2 + reg_oklab[:, 2].astype(np.float64) ** 2)

    # Chroma/saliency boost gated by min_accent_area_frac so JPEG specks can't hijack slots
    eligible = area_frac >= min_accent_area_frac
    raw_boost = np.where(eligible, base * np.clip((C / 0.11) ** 1.35, 0.0, 2.6), 0.0)
    # Cap total extra accent weight contribution at ~max_accent_share of base total
    base_sum = float(np.sum(base))
    boost_sum = float(np.sum(raw_boost))
    max_boost_budget = max_accent_share * base_sum
    if boost_sum > max_boost_budget and boost_sum > 0.0:
        raw_boost *= max_boost_budget / boost_sum

    weights = base + raw_boost

    # Highlight and shadow anchor protection (only if supported by min_accent_area_frac)
    if np.any(eligible):
        elig_idx = np.where(eligible)[0]
        hi_idx = elig_idx[int(np.argmax(L[elig_idx]))]
        lo_idx = elig_idx[int(np.argmin(L[elig_idx]))]
        anchor_floor = float(np.median(base)) * 1.4
        weights[hi_idx] = max(weights[hi_idx], anchor_floor)
        weights[lo_idx] = max(weights[lo_idx], anchor_floor)

    return weights.astype(np.float32)


def _kmeans_pp_init(
    points: np.ndarray,
    weights: np.ndarray,
    k: int,
    rng: np.random.Generator,
) -> np.ndarray:
    """Deterministic weighted K-Means++ initialization."""
    n = points.shape[0]
    if k >= n:
        return points.copy()
    w = np.maximum(weights.astype(np.float64), 1e-8)
    probs = w / np.sum(w)

    centers = np.zeros((k, points.shape[1]), dtype=np.float32)
    first = int(rng.choice(n, p=probs))
    centers[0] = points[first]

    min_d2 = np.sum((points - centers[0][None, :]) ** 2, axis=1).astype(np.float64)
    for c in range(1, k):
        d2w = min_d2 * w
        total = float(np.sum(d2w))
        if total <= 1e-12:
            # All remaining points coincide with existing centers
            next_idx = int(rng.choice(n, p=probs))
        else:
            next_idx = int(rng.choice(n, p=d2w / total))
        centers[c] = points[next_idx]
        d2 = np.sum((points - centers[c][None, :]) ** 2, axis=1).astype(np.float64)
        min_d2 = np.minimum(min_d2, d2)
    return centers


def _hue_diff_deg(h1: np.ndarray | float, h2: np.ndarray | float) -> np.ndarray | float:
    """Smallest angular difference between two hues in degrees [0, 180]."""
    diff = np.abs(h1 - h2) % 360.0
    return np.minimum(diff, 360.0 - diff)


def _pair_delta_e_thresholds(
    oklab_a: np.ndarray,
    oklab_b: np.ndarray,
    min_delta_e: float,
    neutral_delta_e: float,
) -> np.ndarray:
    """Compute (N, M) pairwise CIEDE2000 dedup thresholds with hue-aware neutral suppression."""
    lch_a = oklab_to_oklch(oklab_a)
    lch_b = oklab_to_oklch(oklab_b)
    ca = lch_a[:, None, 1]
    cb = lch_b[None, :, 1]
    ha = lch_a[:, None, 2]
    hb = lch_b[None, :, 2]

    both_achromatic = (ca < 0.035) & (cb < 0.035)
    both_same_muted_hue = (ca < 0.080) & (cb < 0.080) & (_hue_diff_deg(ha, hb) < 35.0)
    return np.where(both_achromatic | both_same_muted_hue, neutral_delta_e, min_delta_e).astype(
        np.float32
    )


def _weighted_dedup_ciede2000(
    centers_oklab: np.ndarray,
    center_weights: np.ndarray,
    min_delta_e: float,
    min_colors: int,
    neutral_delta_e: float = 6.0,
) -> tuple[np.ndarray, np.ndarray]:
    """Hierarchical weighted CIEDE2000 deduplication (weight-averaged centroids).

    Pairs where both swatches are low-chroma (C < 0.085) and close in OKLCH hue
    (|Δh| < 40° or either C < 0.032) require `neutral_delta_e` separation instead
    of `min_delta_e`, preventing redundant browns/beiges from hogging palette slots.
    """
    cents = [c.copy() for c in centers_oklab]
    wts = [float(max(w, 1e-6)) for w in center_weights]

    while len(cents) > min_colors:
        arr_ok = np.stack(cents, axis=0)
        arr_lab = rgb_to_lab_f32(oklab_to_rgb(arr_ok))
        dmat = ciede2000_matrix(arr_lab, arr_lab)
        thresh_mat = _pair_delta_e_thresholds(
            arr_ok, arr_ok, min_delta_e=min_delta_e, neutral_delta_e=neutral_delta_e
        )
        np.fill_diagonal(dmat, np.inf)
        eligible = dmat < thresh_mat
        if not np.any(eligible):
            break
        masked_d = np.where(eligible, dmat, np.inf)
        flat_idx = int(np.argmin(masked_d))
        i, j = divmod(flat_idx, len(cents))
        if i > j:
            i, j = j, i
        wi, wj = wts[i], wts[j]
        w_sum = wi + wj
        cents[i] = (cents[i] * wi + cents[j] * wj) / w_sum
        wts[i] = w_sum
        cents.pop(j)
        wts.pop(j)

    return np.stack(cents, axis=0).astype(np.float32), np.array(wts, dtype=np.float32)


def _refill_residual_swatches(
    reg_oklab: np.ndarray,
    reg_areas: np.ndarray,
    centers_oklab: np.ndarray,
    target_colors: int,
    min_delta_e: float,
    neutral_delta_e: float,
    min_accent_area_frac: float,
    max_tries: int = 24,
    merge_radius: float = 0.055,
) -> np.ndarray:
    """Greedily refill dropped palette slots using hue-diverse residual-error scoring."""
    centers = centers_oklab.astype(np.float32, copy=True)
    if centers.shape[0] == 0 or centers.shape[0] >= target_colors or reg_oklab.shape[0] == 0:
        return centers

    areas = np.maximum(reg_areas.astype(np.float64), 1.0)
    total_area = float(np.sum(areas))
    area_frac = areas / max(total_area, 1.0)
    chroma = np.hypot(reg_oklab[:, 1].astype(np.float64), reg_oklab[:, 2].astype(np.float64))
    eligible = area_frac >= min_accent_area_frac
    if not np.any(eligible):
        return centers

    sqrt_area = np.sqrt(area_frac)
    chroma_factor = 1.0 + 2.4 * chroma
    tried = np.zeros(reg_oklab.shape[0], dtype=bool)
    tries = 0

    dists = np.linalg.norm(reg_oklab[:, None, :] - centers[None, :, :], axis=2)
    min_dist = np.min(dists, axis=1).astype(np.float64)

    while centers.shape[0] < target_colors and tries < max_tries:
        avail = eligible & (~tried)
        if not np.any(avail):
            break
        scores = np.where(avail, min_dist * chroma_factor * sqrt_area, -1.0)
        seed_idx = int(np.argmax(scores))
        if scores[seed_idx] <= 0.0:
            break
        tried[seed_idx] = True
        tries += 1

        seed_ok = reg_oklab[seed_idx]
        d_seed = np.linalg.norm(reg_oklab - seed_ok[None, :], axis=1)
        # Only average regions closer to the accent seed than to existing swatches (avoids brown drag)
        nb_mask = (d_seed <= merge_radius) & (d_seed <= min_dist)
        if not np.any(nb_mask):
            nb_mask = np.zeros(reg_oklab.shape[0], dtype=bool)
            nb_mask[seed_idx] = True
        w_nb = areas[nb_mask]
        cand_ok = (
            np.sum(reg_oklab[nb_mask].astype(np.float64) * w_nb[:, None], axis=0)
            / max(float(np.sum(w_nb)), 1e-8)
        ).astype(np.float32)

        cand_lab = rgb_to_lab_f32(oklab_to_rgb(cand_ok.reshape(1, 3)))
        exist_lab = rgb_to_lab_f32(oklab_to_rgb(centers))
        de = ciede2000_matrix(cand_lab, exist_lab)[0]
        thresh = _pair_delta_e_thresholds(
            cand_ok.reshape(1, 3),
            centers,
            min_delta_e=min_delta_e,
            neutral_delta_e=neutral_delta_e,
        )[0]
        if np.all(de >= thresh):
            centers = np.vstack([centers, cand_ok.reshape(1, 3)]).astype(np.float32)
            new_d = np.linalg.norm(reg_oklab - cand_ok[None, :], axis=1).astype(np.float64)
            min_dist = np.minimum(min_dist, new_d)

    return centers


def sort_palette_oklch(oklab_centers: np.ndarray) -> np.ndarray:
    """Sort palette indices harmoniously in OKLCH (red wrap-around, neutrals at end)."""
    oklch = oklab_to_oklch(oklab_centers)
    keys: list[tuple[int, int, float, int]] = []
    for i in range(oklch.shape[0]):
        L, C, h = float(oklch[i, 0]), float(oklch[i, 1]), float(oklch[i, 2])
        is_neutral = 1 if C < 0.032 else 0
        if is_neutral:
            hue_band = 99
        else:
            # Rotate hue so reds around 0/360 sit together cleanly in band 0
            h_rot = (h + 15.0) % 360.0
            hue_band = int(h_rot // 30.0)
        keys.append((is_neutral, hue_band, -L, i))
    keys.sort()
    return np.array([k[3] for k in keys], dtype=np.int32)


def _weighted_lloyd(
    points: np.ndarray,
    weights: np.ndarray,
    centers: np.ndarray,
    iters: int = 8,
) -> tuple[np.ndarray, np.ndarray]:
    """Run weighted Lloyd iterations in Oklab."""
    k = centers.shape[0]
    c = centers.copy().astype(np.float32)
    assign = np.zeros(points.shape[0], dtype=np.int32)
    w = weights.astype(np.float64)

    for _ in range(iters):
        d2 = np.sum((points[:, None, :] - c[None, :, :]) ** 2, axis=2)
        new_assign = np.argmin(d2, axis=1).astype(np.int32)
        changed = not np.array_equal(new_assign, assign)
        assign = new_assign
        for ci in range(k):
            mask = assign == ci
            if np.any(mask):
                w_sub = w[mask]
                w_sum = float(np.sum(w_sub))
                if w_sum > 0.0:
                    c[ci] = (np.sum(points[mask].astype(np.float64) * w_sub[:, None], axis=0) / w_sum).astype(np.float32)
        if not changed:
            break
    return c, assign


def cluster_palette_oklab(
    reg_rgb: np.ndarray,
    reg_areas: np.ndarray,
    target_colors: int,
    min_delta_e: float = 4.5,
    seed: int = 42,
    lloyd_iters: int = 8,
    max_accent_share: float = 0.32,
    min_accent_area_frac: float = 0.0015,
    adaptive_min_colors: int = 4,
    neutral_delta_e: float = 4.5,
) -> tuple[np.ndarray, np.ndarray, np.ndarray, np.ndarray]:
    """Cluster region RGB colors into a harmonious perceptual palette in Oklab.

    Returns:
      - centers_rgb: float32 (M, 3) in [0, 255]
      - centers_oklab: float32 (M, 3)
      - centers_lab: float32 (M, 3) (D65 CIE Lab)
      - assignments: int32 (N,) indices in [0, M-1]
    """
    n_regions = reg_rgb.shape[0]
    if n_regions == 0:
        raise ValueError("Cannot cluster empty region color list")

    reg_oklab = rgb_to_oklab(reg_rgb)
    weights = _compute_region_weights(
        reg_oklab,
        reg_areas,
        max_accent_share=max_accent_share,
        min_accent_area_frac=min_accent_area_frac,
    )

    k = max(1, min(int(target_colors), n_regions))
    min_colors = max(1, min(int(adaptive_min_colors), k))
    rng = np.random.default_rng(seed)

    # 1. Deterministic weighted K-Means++ in Oklab
    centers = _kmeans_pp_init(reg_oklab, weights, k, rng)

    # 2. Initial weighted Lloyd refinement
    centers, assign = _weighted_lloyd(reg_oklab, weights, centers, iters=lloyd_iters)

    # Drop empty centers before dedup
    c_weights = np.array(
        [float(np.sum(weights[assign == i])) for i in range(centers.shape[0])],
        dtype=np.float32,
    )
    non_empty = c_weights > 0.0
    if np.any(non_empty):
        centers = centers[non_empty]
        c_weights = c_weights[non_empty]

    # 3. Hue-aware weighted hierarchical CIEDE2000 deduplication
    centers, c_weights = _weighted_dedup_ciede2000(
        centers,
        c_weights,
        min_delta_e=min_delta_e,
        min_colors=min_colors,
        neutral_delta_e=neutral_delta_e,
    )

    # 4. Residual-error accent refill to recover distinct hues crowded out by neutrals
    centers = _refill_residual_swatches(
        reg_oklab,
        reg_areas,
        centers,
        target_colors=k,
        min_delta_e=min_delta_e,
        neutral_delta_e=neutral_delta_e,
        min_accent_area_frac=min_accent_area_frac,
    )

    # 5. Gentle weighted Lloyd refinement after refill (at most 4 iterations)
    centers, assign = _weighted_lloyd(
        reg_oklab, weights, centers, iters=min(4, max(1, lloyd_iters))
    )

    # 6. Post-Lloyd hue-aware CIEDE2000 re-check
    c_weights = np.array(
        [float(np.sum(weights[assign == i])) for i in range(centers.shape[0])],
        dtype=np.float32,
    )
    non_empty = c_weights > 0.0
    if np.any(non_empty):
        centers = centers[non_empty]
        c_weights = c_weights[non_empty]
    centers, _ = _weighted_dedup_ciede2000(
        centers,
        c_weights,
        min_delta_e=min_delta_e,
        min_colors=min_colors,
        neutral_delta_e=neutral_delta_e,
    )

    # Final nearest assignment in Oklab
    d2 = np.sum((reg_oklab[:, None, :] - centers[None, :, :]) ** 2, axis=2)
    assign = np.argmin(d2, axis=1).astype(np.int32)

    # Compact unused swatches
    used = sorted(set(int(v) for v in assign))
    centers = centers[used]
    remap = {old: new for new, old in enumerate(used)}
    assign = np.array([remap[int(v)] for v in assign], dtype=np.int32)

    # Harmonious OKLCH ordering
    order = sort_palette_oklch(centers)
    centers = centers[order]
    inv_order = np.zeros_like(order)
    for new_i, old_i in enumerate(order):
        inv_order[old_i] = new_i
    assign = inv_order[assign]

    centers_rgb = oklab_to_rgb(centers)
    centers_lab = rgb_to_lab_f32(centers_rgb)
    return centers_rgb, centers, centers_lab, assign


def build_palette_entries(
    centers_rgb: np.ndarray,
) -> list[dict[str, object]]:
    """Build meta.json palette entries with curated unique studio pigment names."""
    used: set[str] = set()
    entries: list[dict[str, object]] = []
    for idx, rgb in enumerate(centers_rgb, start=1):
        r, g, b = [int(np.clip(round(float(v)), 0, 255)) for v in rgb]
        name = name_pigment(rgb, used_names=used)
        used.add(name)
        entries.append(
            {
                "idx": idx,
                "name": name,
                "hex": f"#{r:02X}{g:02X}{b:02X}",
                "is_mix": False,
                "recipe": None,
            }
        )
    return entries
