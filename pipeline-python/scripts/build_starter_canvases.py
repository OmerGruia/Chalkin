"""Build the 3 illustrated starter canvases for Chalkin from pipeline-python/raw_art/."""

from __future__ import annotations

import shutil
from pathlib import Path
from typing import Any

import cv2
import numpy as np
from PIL import Image

from pipeline.bundler import write_canvas_bundle
from pipeline.palette_assigner import assign_palette
from pipeline.qa_gate import assert_qa_pass
from pipeline.seed_generator import generate_house_seeds
from pipeline.segmenter import segment_canvas

REPO_ROOT = Path(__file__).resolve().parents[2]
RAW_ART_DIR = REPO_ROOT / "pipeline-python" / "raw_art"
OUT_BASE = REPO_ROOT / "client-godot" / "assets" / "mock_canvases"


def _prep_image(src: Path, size: int, absorb_below_radius: float = 0.0) -> np.ndarray:
    img = Image.open(src).convert("RGBA").resize((size, size), Image.Resampling.LANCZOS)
    rgba = np.array(img)
    if absorb_below_radius > 0.0:
        # Clean tiny micro-slivers in raw line art into opaque ink so Tier 1 labels stay readable
        gray = cv2.cvtColor(rgba[..., :3], cv2.COLOR_RGB2GRAY)
        fillable = (gray >= 200).astype(np.uint8)
        num_labels, labels, stats, _ = cv2.connectedComponentsWithStats(fillable, connectivity=4)
        for cid in range(1, num_labels):
            bx = int(stats[cid, cv2.CC_STAT_LEFT])
            by = int(stats[cid, cv2.CC_STAT_TOP])
            bw = int(stats[cid, cv2.CC_STAT_WIDTH])
            bh = int(stats[cid, cv2.CC_STAT_HEIGHT])
            sub = (labels[by : by + bh, bx : bx + bw] == cid).astype(np.uint8)
            dist = cv2.distanceTransform(sub, cv2.DIST_L2, 5)
            if float(dist.max()) < absorb_below_radius:
                rgba[labels == cid] = (24, 21, 19, 255)
    return rgba


def _add_tier2_mix_recipes(
    palette: list[dict[str, Any]], regions: list[dict[str, Any]]
) -> list[dict[str, Any]]:
    """Mark 2 palette entries (idx 5 and 6 if present, else last 2) as Tier 2 mix recipes."""
    used_indices = {int(r["target_palette_idx"]) for r in regions}
    candidates = [p for p in palette if int(p["idx"]) >= 4 and int(p["idx"]) in used_indices]
    if len(candidates) >= 2:
        candidates[0]["is_mix"] = True
        candidates[0]["recipe"] = [1, 2]
        candidates[1]["is_mix"] = True
        candidates[1]["recipe"] = [2, 3]
    return palette


def build_all() -> None:
    specs = [
        {
            "canvas_id": "ftue_sunlit_fern",
            "title": "Sunlit Fern Leaf",
            "difficulty_tier": 1,
            "is_ftue": True,
            "border_mode": "vignette",
            "size": 1024,
            "raw_file": "ftue_sunlit_fern.jpg",
            "absorb_below_radius": 0.0,
        },
        {
            "canvas_id": "demo_conservatory_60",
            "title": "Terracotta Potting Bench",
            "difficulty_tier": 1,
            "is_ftue": False,
            "border_mode": "full_bleed",
            "size": 1024,
            "raw_file": "tier1_potting_bench.jpg",
            "absorb_below_radius": 8.2,
        },
        {
            "canvas_id": "demo_conservatory_tier2_mix",
            "title": "Sunlit Fern Arch",
            "difficulty_tier": 2,
            "is_ftue": False,
            "border_mode": "full_bleed",
            "size": 2048,
            "raw_file": "tier2_fern_arch.jpg",
            "absorb_below_radius": 0.0,
        },
    ]

    for spec in specs:
        src = RAW_ART_DIR / spec["raw_file"]
        rgba = _prep_image(src, spec["size"], spec["absorb_below_radius"])
        seg = segment_canvas([rgba], border_mode=spec["border_mode"])
        palette = assign_palette(seg.regions, is_ftue=spec["is_ftue"])
        if spec["difficulty_tier"] >= 2:
            palette = _add_tier2_mix_recipes(palette, seg.regions)

        meta: dict[str, Any] = {
            "canvas_id": spec["canvas_id"],
            "pack_id": "starter_conservatory",
            "title": spec["title"],
            "difficulty_tier": spec["difficulty_tier"],
            "is_ftue": spec["is_ftue"],
            "width": seg.width,
            "height": seg.height,
            "layer_count": seg.layer_count,
            "region_count": len(seg.regions),
            "palette": palette,
            "regions": seg.regions,
        }
        assert_qa_pass(seg=seg, meta=meta)
        seeds = generate_house_seeds(canvas_id=spec["canvas_id"], regions=seg.regions)
        out_dir = OUT_BASE / spec["canvas_id"]
        if out_dir.exists():
            shutil.rmtree(out_dir)
        write_canvas_bundle(canvas_dir=out_dir, seg=seg, meta=meta, seeds=seeds)
        print(
            f"Built {spec['canvas_id']}: {len(seg.regions)} regions, "
            f"{seg.width}x{seg.height}, {len(palette)} swatches -> {out_dir}"
        )


if __name__ == "__main__":
    build_all()
