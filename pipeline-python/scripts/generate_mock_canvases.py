"""Generate two QA-passing playable mock canvas bundles for Godot Phase 2."""

from __future__ import annotations

import math
from pathlib import Path
from typing import Any

import cv2
import numpy as np

from pipeline.bundler import write_canvas_bundle
from pipeline.palette_assigner import assign_palette
from pipeline.qa_gate import assert_qa_pass
from pipeline.seed_generator import generate_house_seeds
from pipeline.segmenter import segment_canvas


def _make_sunlit_fern_image(size: int = 512) -> np.ndarray:
    """Create a clean 512x512 botanical fern-leaf lineart with ~16 interior regions."""
    img = np.full((size, size), 255, dtype=np.uint8)
    cx = size // 2

    # Outer leaf silhouette (pointed oval / fern frond)
    pts = []
    steps = 120
    for i in range(steps):
        t = (2.0 * math.pi * i) / steps
        # Teardrop / leaf shape
        y = cx + int(205 * math.cos(t))
        width_factor = math.sin(t) * (0.72 + 0.28 * math.cos(t * 0.5))
        x = cx + int(175 * width_factor)
        pts.append([x, y])
    poly = np.array(pts, dtype=np.int32)
    cv2.polylines(img, [poly], isClosed=True, color=0, thickness=4, lineType=cv2.LINE_8)

    # Central midrib spine
    cv2.line(img, (cx, cx - 202), (cx, cx + 202), color=0, thickness=4, lineType=cv2.LINE_8)

    # 7 horizontal/angled vein ribs on each side -> 8 pairs = 16 leaf segments!
    rib_ys = [cx - 145, cx - 95, cx - 45, cx + 5, cx + 55, cx + 105, cx + 150]
    for ry in rib_ys:
        # Left vein angled slightly upward toward the margin
        cv2.line(img, (cx, ry), (30, ry - 48), color=0, thickness=4, lineType=cv2.LINE_8)
        # Right vein angled slightly upward toward the margin
        cv2.line(img, (cx, ry), (size - 30, ry - 48), color=0, thickness=4, lineType=cv2.LINE_8)

    # Mask outside the outer leaf silhouette back to white so veins don't poke outside
    mask = np.zeros((size, size), dtype=np.uint8)
    cv2.fillPoly(mask, [poly], 255)
    # Keep the border line itself
    cv2.polylines(mask, [poly], isClosed=True, color=255, thickness=4, lineType=cv2.LINE_8)
    img[mask == 0] = 255

    return cv2.cvtColor(img, cv2.COLOR_GRAY2RGBA)


def _make_conservatory_mosaic_image(size: int = 1024) -> np.ndarray:
    """Create a clean 1024x1024 stained-glass conservatory pattern (~60 interior regions)."""
    img = np.full((size, size), 255, dtype=np.uint8)
    margin = 48
    x0, y0 = margin, margin
    x1, y1 = size - margin, size - margin
    cx = size // 2

    # Outer frame
    cv2.rectangle(img, (x0, y0), (x1, y1), color=0, thickness=5, lineType=cv2.LINE_8)

    # Create a 6x10 stained-glass grid = 60 clean regions, with subtle arched top mullion
    cols = 6
    rows = 10
    w = x1 - x0
    h = y1 - y0

    for c in range(1, cols):
        vx = x0 + int(round(c * w / cols))
        cv2.line(img, (vx, y0), (vx, y1), color=0, thickness=4, lineType=cv2.LINE_8)

    for r in range(1, rows):
        hy = y0 + int(round(r * h / rows))
        # Subtle decorative curve on the upper rows to give a conservatory arch feel
        if r <= 3:
            pts = []
            for s in range(65):
                t = s / 64.0
                px = x0 + int(round(t * w))
                arch = int(round(26.0 * math.sin(math.pi * t)))
                pts.append([px, hy - arch])
            cv2.polylines(
                img,
                [np.array(pts, dtype=np.int32)],
                isClosed=False,
                color=0,
                thickness=4,
                lineType=cv2.LINE_8,
            )
        else:
            cv2.line(img, (x0, hy), (x1, hy), color=0, thickness=4, lineType=cv2.LINE_8)

    # Central medallion ring in the middle-upper section (keep regions >= 180px & radius >= 8px)
    cv2.circle(img, (cx, y0 + int(h * 0.45)), 110, color=0, thickness=4, lineType=cv2.LINE_8)

    return cv2.cvtColor(img, cv2.COLOR_GRAY2RGBA)


def _make_conservatory_tier2_image(size: int = 1024) -> np.ndarray:
    """Create a clean 1024x1024 Tier 2 conservatory pattern (~100 interior regions)."""
    img = np.full((size, size), 255, dtype=np.uint8)
    margin = 40
    x0, y0 = margin, margin
    x1, y1 = size - margin, size - margin
    cx = size // 2

    cv2.rectangle(img, (x0, y0), (x1, y1), color=0, thickness=5, lineType=cv2.LINE_8)

    cols = 8
    rows = 12
    w = x1 - x0
    h = y1 - y0

    for c in range(1, cols):
        vx = x0 + int(round(c * w / cols))
        cv2.line(img, (vx, y0), (vx, y1), color=0, thickness=4, lineType=cv2.LINE_8)

    for r in range(1, rows):
        hy = y0 + int(round(r * h / rows))
        if r <= 2:
            pts = []
            for s in range(65):
                t = s / 64.0
                px = x0 + int(round(t * w))
                arch = int(round(18.0 * math.sin(math.pi * t)))
                pts.append([px, hy - arch])
            cv2.polylines(
                img,
                [np.array(pts, dtype=np.int32)],
                isClosed=False,
                color=0,
                thickness=4,
                lineType=cv2.LINE_8,
            )
        else:
            cv2.line(img, (x0, hy), (x1, hy), color=0, thickness=4, lineType=cv2.LINE_8)

    # Central symmetric rose medallion centered on the (cols/2, rows/2) intersection
    cy = y0 + int(round(6 * h / rows))
    cv2.circle(img, (cx, cy), 68, color=0, thickness=4, lineType=cv2.LINE_8)

    return cv2.cvtColor(img, cv2.COLOR_GRAY2RGBA)


def _blend_hex(hex_a: str, hex_b: str) -> str:
    """Blend two #RRGGBB hex strings 50/50 for a mixed pigment swatch."""
    ra, ga, ba = int(hex_a[1:3], 16), int(hex_a[3:5], 16), int(hex_a[5:7], 16)
    rb, gb, bb = int(hex_b[1:3], 16), int(hex_b[3:5], 16), int(hex_b[5:7], 16)
    return f"#{(ra + rb) // 2:02X}{(ga + gb) // 2:02X}{(ba + bb) // 2:02X}"


def generate_bundle(
    out_dir: Path,
    canvas_id: str,
    pack_id: str,
    title: str,
    difficulty_tier: int,
    is_ftue: bool,
    rgba: np.ndarray,
    enable_tier2_mix: bool = False,
) -> dict[str, Any]:
    """Segment, assign palette, QA-check, and write a canvas bundle."""
    seg = segment_canvas(layer_sources=[rgba], border_mode="vignette")
    palette = assign_palette(seg.regions, is_ftue=is_ftue)

    if enable_tier2_mix and len(palette) >= 6:
        palette[4]["is_mix"] = True
        palette[4]["recipe"] = [1, 2]
        palette[4]["hex"] = _blend_hex(palette[0]["hex"], palette[1]["hex"])
        palette[4]["name"] = f"{palette[0]['name']} + {palette[1]['name']}"

        palette[5]["is_mix"] = True
        palette[5]["recipe"] = [2, 3]
        palette[5]["hex"] = _blend_hex(palette[1]["hex"], palette[2]["hex"])
        palette[5]["name"] = f"{palette[1]['name']} + {palette[2]['name']}"

    meta: dict[str, Any] = {
        "canvas_id": canvas_id,
        "pack_id": pack_id,
        "title": title,
        "difficulty_tier": difficulty_tier,
        "is_ftue": is_ftue,
        "width": seg.width,
        "height": seg.height,
        "layer_count": seg.layer_count,
        "region_count": len(seg.regions),
        "palette": palette,
        "regions": seg.regions,
    }

    assert_qa_pass(seg=seg, meta=meta)
    seeds = generate_house_seeds(canvas_id=canvas_id, regions=seg.regions)
    sha256 = write_canvas_bundle(canvas_dir=out_dir, seg=seg, meta=meta, seeds=seeds)
    return {
        "canvas_id": canvas_id,
        "region_count": len(seg.regions),
        "palette_count": len(palette),
        "sha256": sha256,
    }


def main() -> None:
    repo_root = Path(__file__).resolve().parents[2]
    mock_root = repo_root / "client-godot" / "assets" / "mock_canvases"
    mock_root.mkdir(parents=True, exist_ok=True)

    fern_info = generate_bundle(
        out_dir=mock_root / "ftue_sunlit_fern",
        canvas_id="ftue_sunlit_fern",
        pack_id="mock_starter",
        title="Sunlit Fern Leaf",
        difficulty_tier=1,
        is_ftue=True,
        rgba=_make_sunlit_fern_image(512),
    )
    print(f"Generated ftue_sunlit_fern: {fern_info}")

    cons_info = generate_bundle(
        out_dir=mock_root / "demo_conservatory_60",
        canvas_id="demo_conservatory_60",
        pack_id="mock_starter",
        title="Conservatory Mosaic",
        difficulty_tier=1,
        is_ftue=False,
        rgba=_make_conservatory_mosaic_image(1024),
    )
    print(f"Generated demo_conservatory_60: {cons_info}")

    tier2_info = generate_bundle(
        out_dir=mock_root / "demo_conservatory_tier2_mix",
        canvas_id="demo_conservatory_tier2_mix",
        pack_id="mock_starter",
        title="Conservatory Rose (Mix)",
        difficulty_tier=2,
        is_ftue=False,
        rgba=_make_conservatory_tier2_image(1024),
        enable_tier2_mix=True,
    )
    print(f"Generated demo_conservatory_tier2_mix: {tier2_info}")


if __name__ == "__main__":
    main()
