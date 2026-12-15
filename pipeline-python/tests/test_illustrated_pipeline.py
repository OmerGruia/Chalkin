"""Tests for the full-color illustrated Paint-by-Number pipeline."""

from __future__ import annotations

import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

from pipeline.illustrated_pipeline import (
    IllustratedCanvasConfig,
    process_illustrated_canvas,
)


def _make_synthetic_illustration(path: Path) -> None:
    """Create a crisp 3:4 full-color inked illustration with distinct shaded regions."""
    w, h = 360, 480
    img = Image.new("RGB", (w, h), (235, 242, 248))  # soft sky
    draw = ImageDraw.Draw(img)

    # Shaded terracotta pot
    draw.rectangle([90, 290, 270, 440], fill=(205, 112, 82), outline=(28, 22, 18), width=5)
    # Highlight band on pot
    draw.rectangle([105, 305, 145, 425], fill=(228, 142, 108))
    # Emerald leaf 1
    draw.ellipse([70, 140, 185, 275], fill=(74, 148, 92), outline=(28, 22, 18), width=5)
    # Sunlit leaf 2
    draw.ellipse([175, 130, 295, 270], fill=(122, 178, 86), outline=(28, 22, 18), width=5)
    # Tangerine fruit
    draw.ellipse([135, 95, 225, 185], fill=(242, 146, 46), outline=(28, 22, 18), width=5)
    # Ground table
    draw.rectangle([0, 435, w, h], fill=(214, 188, 152), outline=(28, 22, 18), width=5)

    img.save(path, format="PNG")


def test_process_illustrated_canvas_end_to_end(tmp_path: Path) -> None:
    src = tmp_path / "sample.png"
    _make_synthetic_illustration(src)
    out_dir = tmp_path / "bundle"

    cfg = IllustratedCanvasConfig(
        canvas_id="test_illustrated",
        title="Test Bonsai",
        subtitle="Breeze",
        pack_id="hero_studio",
        category="Botanical",
        difficulty="Breeze",
        target_width=360,
        target_height=480,
        target_colors=8,
        min_region_area=120,
        min_inscribed_radius=3.5,
        max_regions=60,
    )
    summary = process_illustrated_canvas(src, out_dir, cfg)

    assert summary["region_count"] >= 4
    assert 4 <= summary["color_count"] <= 8
    assert (out_dir / "lineart.png").exists()
    assert (out_dir / "id_map.png").exists()
    assert (out_dir / "art_color.webp").exists()
    assert (out_dir / "thumb.webp").exists()
    assert (out_dir / "meta.json").exists()
    assert (out_dir / "seeds.json").exists()

    meta = json.loads((out_dir / "meta.json").read_text(encoding="utf-8"))
    assert meta["has_art_color"] is True
    assert meta["width"] == 360
    assert meta["height"] == 480
    assert len(meta["regions"]) == summary["region_count"]
    assert len(meta["palette"]) == summary["color_count"]

    # Thumbnail should be full-color (not monochrome beige)
    thumb = np.array(Image.open(out_dir / "thumb.webp").convert("RGB"))
    assert thumb.shape[:2] == (682, 512)
    channel_spread = np.mean(np.max(thumb, axis=2) - np.min(thumb, axis=2))
    assert channel_spread > 15.0

    # Every region has a valid canonical_luma and target_palette_idx in 1..color_count
    for r in meta["regions"]:
        assert 1 <= r["target_palette_idx"] <= summary["color_count"]
        assert 0.0 <= r["canonical_luma"] <= 1.0
