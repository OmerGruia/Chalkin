"""Build "First Bloom", the short first painting: one camellia, close up.

The art is a crop of the Camellia & Porcelain artwork, enlarged, with fresh paper grain so
the enlarged paint does not look soft. The shapes are placed by hand, one per petal, leaf
half or fold: each stroke below marks one shape, and the shape grows until it meets an ink
line or a CUT. Fifty-odd big shapes and eight colours take about three minutes.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "pipeline-python"))

from pipeline import illustrated_pipeline as ip  # noqa: E402

CANVAS_ID = "hero_first_bloom"
SOURCE = ROOT / "pipeline-python" / "raw_art" / "hero_camellia_teacup.jpg"
RAW = ROOT / "pipeline-python" / "raw_art" / f"{CANVAS_ID}.png"
OUT = ROOT / "client-godot" / "assets" / "packs" / "hero_studio" / "canvases" / CANVAS_ID
CROP = (0, 622, 397, 1152)  # left, top, right, bottom in the 864x1152 source

# Palette, in the order the player meets it.
BLUSH, ROSE, GOLD, LEAF, FOREST, CHINA, LINEN, SHADE = range(8)
PALETTE = ["#F2A898", "#DE6F6A", "#E3AE4B", "#8FA05E", "#4A6443", "#8495BA", "#EADDC7", "#A89787"]

SHAPES: list[tuple[int, list[tuple[int, int]]]] = [
    # The camellia
    (BLUSH, [(450, 590), (500, 600), (560, 570)]),
    (ROSE, [(340, 680), (380, 780), (430, 680), (400, 870), (460, 800)]),
    (BLUSH, [(560, 680), (650, 640), (720, 700), (720, 780), (560, 760)]),
    (ROSE, [(800, 660), (870, 730), (850, 760)]),
    (ROSE, [(800, 820), (900, 860), (850, 950), (750, 960), (800, 1030), (690, 1020)]),
    (BLUSH, [(560, 1090), (650, 1080), (740, 1100), (760, 1150), (700, 1190), (600, 1130)]),
    (BLUSH, [(432, 870), (430, 920), (450, 980), (500, 1020), (550, 1060)]),
    (BLUSH, [(300, 960), (330, 1100), (420, 1140), (400, 1010), (480, 1100)]),
    (ROSE, [(250, 800), (200, 860), (250, 900), (190, 960), (230, 1030)]),
    (ROSE, [(380, 1200), (450, 1260), (540, 1290), (620, 1260), (560, 1190)]),
    (ROSE, [(860, 1080), (880, 1150), (840, 1220), (760, 1250), (680, 1235)]),
    (BLUSH, [(935, 990), (945, 1040), (925, 1080)]),
    (GOLD, [(600, 850), (640, 880), (560, 920), (640, 950), (560, 990)]),
    # The bud
    (ROSE, [(290, 400), (330, 350), (340, 420)]),
    (BLUSH, [(400, 350), (385, 390), (375, 430)]),
    (BLUSH, [(430, 430), (400, 480), (450, 420)]),
    (ROSE, [(452, 345), (455, 375)]),
    (FOREST, [(258, 440), (262, 480), (265, 525), (283, 560)]),
    (LEAF, [(300, 465), (325, 500)]),
    (LEAF, [(325, 555), (365, 555)]),
    (FOREST, [(415, 535), (435, 520)]),
    (LEAF, [(247, 650), (270, 612), (300, 632), (340, 620), (380, 610)]),
    # The blossom above
    (ROSE, [(225, 20), (250, 70)]),
    (BLUSH, [(300, 15), (345, 70), (420, 20)]),
    # Leaves, split along the vein
    (FOREST, [(10, 20), (90, 15), (20, 80)]),
    (LEAF, [(60, 345), (130, 400), (190, 480), (205, 560)]),
    (FOREST, [(20, 420), (60, 490), (130, 550), (190, 585)]),
    (LEAF, [(100, 660), (180, 690), (240, 730)]),
    (FOREST, [(80, 740), (100, 810), (150, 860)]),
    (LEAF, [(60, 920), (140, 960), (175, 1020)]),
    (FOREST, [(30, 1010), (100, 1045), (180, 1085)]),
    (LEAF, [(980, 810), (1080, 770), (1180, 755)]),
    (FOREST, [(1000, 940), (1100, 900), (1180, 850)]),
    (LEAF, [(1010, 1040), (1110, 1040), (1180, 1090)]),
    (FOREST, [(940, 1140), (1030, 1180), (1150, 1230)]),
    (LEAF, [(250, 1150), (150, 1230), (80, 1330), (50, 1450)]),
    (FOREST, [(350, 1250), (300, 1380), (220, 1420), (130, 1500)]),
    (LEAF, [(380, 1400), (400, 1480), (390, 1560)]),
    (FOREST, [(580, 1360), (600, 1450), (680, 1480), (720, 1570)]),
    (LEAF, [(740, 1300), (820, 1380), (860, 1480), (880, 1570)]),
    (FOREST, [(20, 1190), (90, 1140), (180, 1130), (270, 1105)]),
    # The saucer and cup
    (CHINA, [(590, 20), (555, 130), (590, 250), (680, 380), (850, 485), (1190, 560)]),
    (LINEN, [(680, 60), (650, 300), (720, 380), (900, 440), (1150, 490), (950, 300), (840, 180)]),
    (CHINA, [(790, 345), (850, 345)]),
    (CHINA, [(960, 40), (1080, 150), (1180, 200)]),
    (SHADE, [(1080, 250), (1130, 295), (1190, 315)]),
    # The tablecloth
    (LINEN, [(150, 200), (300, 200), (450, 100), (520, 30), (60, 280), (230, 380)]),
    (SHADE, [(500, 300), (530, 420), (640, 480), (760, 540), (950, 605), (1185, 640), (1185, 710), (950, 680)]),
    (LINEN, [(925, 755), (935, 765)]),
    (LINEN, [(60, 580), (150, 625)]),
    (SHADE, [(20, 760), (40, 860), (100, 875)]),
    (SHADE, [(20, 1110), (55, 1090)]),
    (SHADE, [(60, 1200), (20, 1270), (8, 1400), (8, 1590)]),
    (SHADE, [(180, 1560), (280, 1500), (330, 1590)]),
    (SHADE, [(470, 1350), (480, 1450), (470, 1570), (570, 1560)]),
    (LINEN, [(1010, 1000), (1100, 1000), (1180, 970)]),
    (SHADE, [(1180, 1300), (1000, 1290), (880, 1260), (925, 1340), (1000, 1480), (950, 1580)]),
    (LINEN, [(1080, 1370), (1150, 1450), (1160, 1580)]),
]

# Edges the ink does not draw: veins, soft shadows, the ring on the saucer.
CUTS: list[list[tuple[int, int]]] = [
    [(505, 850), (535, 815), (580, 795), (630, 795), (662, 820), (695, 860), (715, 900),
     (700, 960), (660, 985), (620, 1012), (590, 1032), (560, 1030), (520, 1005), (485, 970),
     (482, 930), (492, 880), (505, 850)],
    [(0, 335), (60, 385), (120, 455), (180, 535), (225, 625)],
    [(10, 642), (80, 685), (150, 745), (200, 800)],
    [(0, 960), (60, 978), (110, 1000), (165, 1040), (210, 1090)],
    [(950, 902), (1060, 843), (1200, 770)],
    [(960, 1090), (1080, 1113), (1200, 1168)],
    [(332, 1170), (265, 1235), (200, 1300), (140, 1375), (100, 1430), (65, 1510), (38, 1599)],
    [(645, 1290), (690, 1350), (740, 1420), (790, 1500), (838, 1599)],
    [(628, 0), (595, 60), (580, 130), (595, 200), (625, 280), (680, 350), (780, 425), (900, 475),
     (1000, 503), (1200, 528)],
    [(735, 330), (760, 300), (800, 306), (830, 296), (862, 302), (902, 335), (902, 368),
     (872, 390), (830, 396), (790, 386), (750, 366), (735, 330)],
    [(545, 95), (500, 150), (455, 215), (432, 280), (440, 330), (475, 385)],
    [(870, 655), (905, 700), (960, 722), (1010, 742)],
    [(1000, 748), (1060, 740), (1130, 740), (1200, 752)],
    [(0, 676), (62, 700)],
    [(950, 1325), (1060, 1345), (1200, 1332)],
    [(950, 1325), (1010, 1375), (1090, 1420), (1115, 1480), (1100, 1599)],
]


def make_art() -> np.ndarray:
    art = np.asarray(Image.open(SOURCE).convert("RGB").crop(CROP), dtype=np.uint8)
    art = cv2.bilateralFilter(art, 5, 14, 3)  # JPEG noise would grow with the picture
    big = cv2.resize(art, (1200, 1600), interpolation=cv2.INTER_CUBIC).astype(np.float32)
    big += 0.9 * (big - cv2.GaussianBlur(big, (0, 0), 3.2))
    rng = np.random.default_rng(7)
    grain = cv2.GaussianBlur(rng.normal(0, 1, (1600, 1200)).astype(np.float32), (0, 0), 0.8)
    pulp = cv2.GaussianBlur(rng.normal(0, 1, (1600, 1200)).astype(np.float32), (0, 0), 3.0)
    big += (grain / grain.std() * 2.2 + pulp / pulp.std() * 1.8)[..., None]
    out = np.clip(big, 0, 255).astype(np.uint8)
    Image.fromarray(out).save(RAW)
    return out


def smooth(points: list[tuple[int, int]]) -> np.ndarray:
    """A soft curve through the points, so the cuts look drawn by hand."""
    p = np.array([points[0], *points, points[-1]], dtype=np.float64)
    if points[0] == points[-1]:
        p[0], p[-1] = points[-2], points[1]
    out = []
    for a, b, c, d in zip(p, p[1:], p[2:], p[3:]):
        for t in np.linspace(0.0, 1.0, 24, endpoint=False):
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t**2
                              + (3 * b - a - 3 * c + d) * t**3))
    out.append(p[-2])
    return np.round(np.array(out)).astype(np.int32)


def make_shapes(rgb: np.ndarray) -> np.ndarray:
    luma = cv2.GaussianBlur(cv2.cvtColor(rgb, cv2.COLOR_RGB2GRAY), (0, 0), 1.5)
    dark = cv2.morphologyEx(luma, cv2.MORPH_BLACKHAT, np.ones((25, 25), np.uint8))
    cost = np.clip(dark.astype(np.float32) * 1.6, 0, 200).astype(np.uint8)
    for cut in CUTS:
        cv2.polylines(cost, [smooth(cut)], False, 255, 5)
    marks = np.zeros(cost.shape, dtype=np.int32)
    for i, (_, stroke) in enumerate(SHAPES, start=1):
        cv2.polylines(marks, [np.array(stroke, np.int32)], False, i, 5)
        cv2.polylines(cost, [np.array(stroke, np.int32)], False, 0, 5)
    # The flood wraps around the picture's sides, so a wall stands around it.
    cost, marks = np.pad(cost, 4, constant_values=255), np.pad(marks, 4)
    ids = ndimage.watershed_ift(cost, marks).astype(np.int32)[4:-4, 4:-4]
    # Round off the pixel noise, then keep one piece per shape.
    votes = np.stack([cv2.GaussianBlur((ids == i).astype(np.float32), (0, 0), 3.0)
                      for i in range(1, len(SHAPES) + 1)])
    ids = votes.argmax(axis=0).astype(np.int32) + 1
    for i in range(1, len(SHAPES) + 1):
        parts, n = ndimage.label(ids == i)
        if n > 1:
            sizes = ndimage.sum(np.ones_like(parts), parts, range(1, n + 1))
            ids[(parts > 0) & (parts != 1 + int(np.argmax(sizes)))] = 0
    return ip._fill_zero_pixels_nearest(ids).astype(np.uint16)


def main() -> None:
    rgb = make_art()
    ids = make_shapes(rgb)
    if set(np.unique(ids)) != set(range(1, len(SHAPES) + 1)):
        raise SystemExit("a shape was lost: check the strokes")
    colours = np.array([c for c, _ in SHAPES], dtype=np.int32)
    swatches = np.array([[int(h[k:k + 2], 16) for k in (1, 3, 5)] for h in PALETTE], dtype=np.uint8)
    regions, seeds = ip._build_region_records_and_seeds(ids, rgb, colours)
    edge, _, ink = ip.extract_edge_and_ink(rgb)
    lineart = ip._render_smooth_lineart(ids, edge, ink)

    meta = {
        "schema_version": 1, "pipeline_version": ip.PIPELINE_VERSION, "canvas_id": CANVAS_ID,
        "title": "First Bloom", "subtitle": "One camellia, up close · Breeze",
        "pack_id": "hero_studio", "category": "Botanical", "difficulty": "Breeze",
        "difficulty_tier": 1, "is_ftue": True, "has_art_color": True, "tier": 1,
        "width": 1200, "height": 1600, "layer_count": 1, "region_count": len(regions),
        "palette": ip.build_palette_entries(swatches), "regions": regions,
    }
    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray(lineart, mode="RGBA").save(OUT / "lineart.png")
    Image.fromarray(ip.encode_id_map_rgba(ids), mode="RGBA").save(OUT / "id_map.png")
    Image.fromarray(rgb).save(OUT / "art_color.webp", quality=92)
    Image.fromarray(rgb).resize((512, 682), Image.Resampling.LANCZOS).save(OUT / "thumb.webp", quality=90)
    (OUT / "meta.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    (OUT / "seeds.json").write_text(json.dumps(seeds, separators=(",", ":"), ensure_ascii=False), encoding="utf-8")
    small = min(regions, key=lambda r: r["inscribed_radius_px"])
    print(len(regions), "shapes,", len(PALETTE), "colours; smallest radius", small["inscribed_radius_px"], small["id"])


if __name__ == "__main__":
    main()
