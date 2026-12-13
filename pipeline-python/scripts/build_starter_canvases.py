"""Build the 3 illustrated starter canvases for Chalkin from pipeline-python/raw_art/."""

from __future__ import annotations

import shutil
from pathlib import Path
from typing import Any

import cv2
import numpy as np
from PIL import Image

from pipeline.bundler import write_canvas_bundle
from pipeline.palette_assigner import (
    CURATED_FTUE_PALETTE,
    CURATED_STANDARD_PALETTE,
    assign_palette,
)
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


def _assign_ftue_semantic_palette(
    regions: list[dict[str, Any]], canvas_area: int
) -> list[dict[str, Any]]:
    """Assign semantic botanical colors for ftue_sunlit_fern (sky, sun, fern, terracotta pot)."""
    if not regions:
        return []
    # Largest region inside the arch is the sky hub.
    sky_hub_id = max(regions, key=lambda r: int(r["area_px"]))["id"]
    total_area = float(max(1, canvas_area))

    for r in regions:
        rid = int(r["id"])
        u, v = (float(r["centroid_uv"][0]), float(r["centroid_uv"][1]))
        area_frac = int(r["area_px"]) / total_area
        if rid == sky_hub_id:
            r["target_palette_idx"] = 1  # Morning Sky
        elif u < 0.46 and v < 0.42 and area_frac < 0.048:
            r["target_palette_idx"] = 3  # Sunlit Ochre (sun)
        elif v > 0.64:
            # Large outer shelf/border gets Sunlit Ochre; terracotta pot segments get Terracotta Clay.
            r["target_palette_idx"] = 3 if area_frac > 0.038 else 4
        elif 0.28 < u < 0.72 and 0.20 < v < 0.68:
            r["target_palette_idx"] = 2  # Botanical Fern (frond leaves)
        else:
            r["target_palette_idx"] = 4  # Terracotta Clay (outer arch border)

    used = {int(r["target_palette_idx"]) for r in regions}
    if len(used) < 4:
        raise RuntimeError(f"ftue_sunlit_fern semantic assignment missed swatches: {sorted(used)}")

    return [
        {"idx": idx, "hex": hex_code, "name": name, "is_mix": False}
        for idx, (hex_code, name) in enumerate(CURATED_FTUE_PALETTE, start=1)
    ]


def _assign_conservatory_semantic_palette(
    regions: list[dict[str, Any]], is_tier2: bool
) -> list[dict[str, Any]]:
    """Assign 12-color conservatory palette by vertical semantic bands with anti-collision."""
    by_id = {int(r["id"]): r for r in regions}
    ordered = sorted(
        regions,
        key=lambda r: (-len(r["neighbors"]), float(r["centroid_uv"][1]), int(r["id"])),
    )
    usage: dict[int, int] = {c: 0 for c in range(1, len(CURATED_STANDARD_PALETTE) + 1)}
    color_of: dict[int, int] = {}

    for r in ordered:
        rid = int(r["id"])
        v = float(r["centroid_uv"][1])
        if v < 0.36:
            band = [1, 2, 3, 10, 11]
        elif v < 0.68:
            band = [5, 6, 7, 2, 8, 12]
        else:
            band = [8, 9, 10, 11, 4, 2]

        nbr_colors = {color_of[int(n)] for n in r["neighbors"] if int(n) in color_of}
        band_valid = [c for c in band if c not in nbr_colors]
        if band_valid:
            chosen = min(band_valid, key=lambda c: (usage[c], band.index(c)))
        else:
            all_valid = [
                c for c in range(1, len(CURATED_STANDARD_PALETTE) + 1) if c not in nbr_colors
            ]
            pool = all_valid if all_valid else list(range(1, len(CURATED_STANDARD_PALETTE) + 1))
            chosen = min(pool, key=lambda c: (usage[c], c))

        color_of[rid] = chosen
        usage[chosen] += 1

    for r in regions:
        r["target_palette_idx"] = color_of[int(r["id"])]

    palette = [
        {"idx": idx, "hex": hex_code, "name": name, "is_mix": False}
        for idx, (hex_code, name) in enumerate(CURATED_STANDARD_PALETTE, start=1)
    ]
    if is_tier2:
        # Subtractive Tier 2 Mix Recipes:
        # idx 5 Sage Leaf = Sunlit Ochre (3) + Ceramic Cobalt (4)
        # idx 7 Moss Olive = Sunlit Ochre (3) + Deep Fern (6)
        palette[4]["is_mix"] = True
        palette[4]["recipe"] = [3, 4]
        palette[6]["is_mix"] = True
        palette[6]["recipe"] = [3, 6]
    return palette


def build_all() -> None:
    specs = [
        {
            "canvas_id": "ftue_sunlit_fern",
            "title": "Sunlit Fern Leaf",
            "difficulty_tier": 1,
            "is_ftue": True,
            "border_mode": "vignette",
            "size": 2048,
            "raw_file": "ftue_sunlit_fern.jpg",
            "absorb_below_radius": 0.0,
        },
        {
            "canvas_id": "demo_conservatory_60",
            "title": "Terracotta Potting Bench",
            "difficulty_tier": 1,
            "is_ftue": False,
            "border_mode": "full_bleed",
            "size": 2048,
            "raw_file": "tier1_potting_bench.jpg",
            "absorb_below_radius": 16.4,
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
        if spec["is_ftue"]:
            palette = _assign_ftue_semantic_palette(seg.regions, seg.width * seg.height)
        else:
            palette = _assign_conservatory_semantic_palette(
                seg.regions, is_tier2=spec["difficulty_tier"] >= 2
            )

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
