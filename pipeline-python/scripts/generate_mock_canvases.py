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


def generate_bundle(
    out_dir: Path,
    canvas_id: str,
    pack_id: str,
    title: str,
    difficulty_tier: int,
    is_ftue: bool,
    rgba: np.ndarray,
) -> dict[str, Any]:
    """Segment, assign palette, QA-check, and write a canvas bundle."""
    seg = segment_canvas(layer_sources=[rgba], border_mode="vignette")
    palette = assign_palette(seg.regions, is_ftue=is_ftue)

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


if __name__ == "__main__":
    main()
