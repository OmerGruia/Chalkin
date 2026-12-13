"""Comprehensive pytest suite for the Chalkin offline CV pipeline."""

from __future__ import annotations

import json
from pathlib import Path

import cv2
import jsonschema
import numpy as np
from PIL import Image
import pytest

from pipeline.bundler import write_canvas_bundle, write_pack_manifest
from pipeline.cli import build_pack
from pipeline.palette_assigner import assign_palette
from pipeline.qa_gate import QAGateError, assert_qa_pass, evaluate_qa, load_schema
from pipeline.seed_generator import MAX_SEED_BYTES, generate_house_seeds
from pipeline.segmenter import (
    INK_RGB,
    decode_id_map_rgba,
    encode_id_map_rgba,
    segment_canvas,
)


def _white_canvas(h: int = 256, w: int = 256) -> np.ndarray:
    return np.full((h, w, 3), 255, dtype=np.uint8)


def _draw_grid_regions(
    rows: int, cols: int, size: int = 512, line_thickness: int = 4
) -> np.ndarray:
    """Create a synthetic grid canvas with rows * cols square regions."""
    img = _white_canvas(size, size)
    # Outer border so vignette mode doesn't eat interior cells if needed
    cv2.rectangle(img, (0, 0), (size - 1, size - 1), (0, 0, 0), line_thickness)
    for r in range(1, rows):
        y = int(round(r * size / rows))
        cv2.line(img, (0, y), (size - 1, y), (0, 0, 0), line_thickness)
    for c in range(1, cols):
        x = int(round(c * size / cols))
        cv2.line(img, (x, 0), (x, size - 1), (0, 0, 0), line_thickness)
    return img


def test_1_concave_c_shape_centroid_strictly_inside() -> None:
    """Concave C-shape: centroid_uv must land strictly inside the region, not hollow."""
    img = _white_canvas(256, 256)
    # Draw a thick C-shape polygon on white background; vignette zeroes outer bg
    c_pts = np.array(
        [
            [40, 40],
            [216, 40],
            [216, 90],
            [90, 90],
            [90, 166],
            [216, 166],
            [216, 216],
            [40, 216],
        ],
        dtype=np.int32,
    )
    cv2.polylines(img, [c_pts], isClosed=True, color=(0, 0, 0), thickness=4)

    seg = segment_canvas([img], border_mode="vignette")
    assert len(seg.regions) == 1
    region = seg.regions[0]
    u, v = region["centroid_uv"]
    px = int(u * seg.width)
    py = int(v * seg.height)
    assert seg.layers[0].id_map[py, px] == region["id"]
    assert region["inscribed_radius_px"] > 15.0


def test_2_two_px_diagonal_gap_sealed_by_closing() -> None:
    """A 2 px diagonal gap in ink should be sealed by 5x5 elliptical closing."""
    img = _white_canvas(200, 200)
    cv2.rectangle(img, (0, 0), (199, 199), (0, 0, 0), 4)
    # Draw a vertical divider at x=100 with a 2px diagonal gap around y=100
    cv2.line(img, (100, 0), (100, 98), (0, 0, 0), 3)
    cv2.line(img, (102, 101), (102, 199), (0, 0, 0), 3)

    seg = segment_canvas([img], border_mode="full_bleed")
    assert len(seg.regions) == 2


def test_3_three_px_speck_absorbed_into_opaque_ink() -> None:
    """A small speck (3 px radius, 7x7 = 49 px < 180) is absorbed into id=0 and opaque #2B2521 (A=255)."""
    img = _white_canvas(200, 200)
    cv2.rectangle(img, (0, 0), (199, 199), (0, 0, 0), 4)
    # Create a 7x7 white speck (survives 5x5 closing, but area 49 < 180 & r ~ 3 < 6)
    cv2.rectangle(img, (42, 42), (56, 56), (0, 0, 0), -1)
    img[46:53, 46:53] = 255

    seg = segment_canvas([img], border_mode="full_bleed")
    assert len(seg.regions) == 1
    lr = seg.layers[0]
    assert np.all(lr.id_map[46:53, 46:53] == 0)
    assert np.all(lr.lineart_rgba[46:53, 46:53, :3] == INK_RGB)
    assert np.all(lr.lineart_rgba[46:53, 46:53, 3] == 255)


def test_4_twelve_px_ink_stroke_bridged_by_voronoi_adjacency() -> None:
    """Two regions separated by a 12 px ink stroke must be listed as neighbors."""
    img = _white_canvas(200, 200)
    cv2.rectangle(img, (0, 0), (199, 199), (0, 0, 0), 4)
    # Solid 12px wide ink bar from x=94 to x=105 inclusive (width = 12 px)
    img[:, 94:106] = 0

    seg = segment_canvas([img], border_mode="full_bleed")
    assert len(seg.regions) == 2
    r1, r2 = seg.regions[0], seg.regions[1]
    assert r2["id"] in r1["neighbors"]
    assert r1["id"] in r2["neighbors"]


def test_5_full_bleed_vs_vignette_border_modes() -> None:
    """Outer background is kept in full_bleed and zeroed in vignette."""
    img = _white_canvas(256, 256)
    # Inner box only (touches no image borders)
    cv2.rectangle(img, (60, 60), (196, 196), (0, 0, 0), 4)

    seg_bleed = segment_canvas([img], border_mode="full_bleed")
    seg_vig = segment_canvas([img], border_mode="vignette")

    assert len(seg_bleed.regions) == 2
    assert len(seg_vig.regions) == 1
    assert seg_vig.layers[0].id_map[10, 10] == 0


def test_6_ftue_16_region_canvas_clustered_swatches_and_qa() -> None:
    """16-region FTUE canvas gets 3-5 clustered swatches and passes FTUE QA."""
    img = _draw_grid_regions(4, 4, size=512, line_thickness=4)
    seg = segment_canvas([img], border_mode="full_bleed")
    assert len(seg.regions) == 16

    palette = assign_palette(seg.regions, is_ftue=True)
    assert 3 <= len(palette) <= 5

    meta = {
        "canvas_id": "ftue_grid",
        "pack_id": "starter",
        "title": "FTUE Grid",
        "difficulty_tier": 1,
        "is_ftue": True,
        "width": seg.width,
        "height": seg.height,
        "layer_count": seg.layer_count,
        "region_count": len(seg.regions),
        "palette": palette,
        "regions": seg.regions,
    }
    assert_qa_pass(seg, meta)


def test_7_two_layer_tier3_parallax_window_cutout() -> None:
    """2-layer Tier 3 canvas: transparent window stays id=0 & a=0, unique IDs across layers."""
    # Layer 0: 14x10 = 140 regions on 700x500
    base = _draw_grid_regions(10, 14, size=700, line_thickness=4)

    # Layer 1: RGBA with transparent window cutout in center + 60 opaque regions
    upper_rgb = _draw_grid_regions(6, 10, size=700, line_thickness=4)
    upper_rgba = np.dstack([upper_rgb, np.full((700, 700), 255, dtype=np.uint8)])
    # Cut out an enclosed transparent window in the center (alpha = 0)
    upper_rgba[210:490, 210:490, 3] = 0

    seg = segment_canvas([base, upper_rgba], border_mode="full_bleed")
    assert seg.layer_count == 2
    assert seg.exterior_leak_count == 0
    assert 180 <= len(seg.regions) <= 299  # Tier 3 bounds

    lr1 = seg.layers[1]
    assert np.all(lr1.id_map[210:490, 210:490] == 0)
    assert np.all(lr1.lineart_rgba[210:490, 210:490, 3] == 0)

    layer0_ids = {r["id"] for r in seg.regions if r["layer_idx"] == 0}
    layer1_ids = {r["id"] for r in seg.regions if r["layer_idx"] == 1}
    assert layer0_ids and layer1_ids
    assert layer0_ids.isdisjoint(layer1_ids)
    assert [r["id"] for r in seg.regions] == list(range(1, len(seg.regions) + 1))

    palette = assign_palette(seg.regions, is_ftue=False)
    meta = {
        "canvas_id": "parallax_tier3",
        "pack_id": "meadow",
        "title": "Parallax Tier 3",
        "difficulty_tier": 3,
        "is_ftue": False,
        "width": seg.width,
        "height": seg.height,
        "layer_count": seg.layer_count,
        "region_count": len(seg.regions),
        "palette": palette,
        "regions": seg.regions,
    }
    assert_qa_pass(seg, meta)


def test_8_tier4_echo_uv_binder_valid_and_invalid() -> None:
    """Echo UV binder resolves valid UVs and fails QA when UV hits ink (0)."""
    # 20x16 = 320 regions (Tier 4: 300..500) on 800x800
    img = _draw_grid_regions(16, 20, size=800, line_thickness=3)

    # Valid UVs: center of cell (0,0) -> (0.025, 0.03125), cell (0,1) -> (0.075, 0.03125)
    valid_echo = [
        {
            "source_uv": [0.025, 0.03125],
            "target_uvs": [[0.075, 0.03125]],
            "tint_strength": 0.6,
        }
    ]
    seg_ok = segment_canvas(
        [img], border_mode="full_bleed", echo_annotations=valid_echo
    )
    assert len(seg_ok.regions) == 320
    assert seg_ok.unresolved_echo_errors == []
    echo_regions = [r for r in seg_ok.regions if r["echo_config"] is not None]
    assert len(echo_regions) == 1
    assert echo_regions[0]["echo_config"]["tint_strength"] == 0.6

    palette = assign_palette(seg_ok.regions, is_ftue=False)
    meta_ok = {
        "canvas_id": "tier4_echo",
        "pack_id": "crystal",
        "title": "Tier 4 Echo",
        "difficulty_tier": 4,
        "is_ftue": False,
        "width": seg_ok.width,
        "height": seg_ok.height,
        "layer_count": seg_ok.layer_count,
        "region_count": len(seg_ok.regions),
        "palette": palette,
        "regions": seg_ok.regions,
    }
    assert_qa_pass(seg_ok, meta_ok)

    # Invalid UV landing right on the top-left ink border (0.0, 0.0)
    bad_echo = [
        {
            "source_uv": [0.0, 0.0],
            "target_uvs": [[0.075, 0.03125]],
            "tint_strength": 0.5,
        }
    ]
    seg_bad = segment_canvas([img], border_mode="full_bleed", echo_annotations=bad_echo)
    report = evaluate_qa(seg_bad, meta_ok)
    assert not report.passed
    assert any("resolved to id=0" in e for e in report.errors)


def test_9_leaked_outline_exceeding_35_percent_fails_qa() -> None:
    """A single region > 35% of canvas area must fail QA."""
    img = _white_canvas(400, 400)
    cv2.rectangle(img, (0, 0), (399, 399), (0, 0, 0), 4)
    # Create 15 tiny regions in top-left corner, leaving >70% as one huge region
    for i in range(1, 16):
        cv2.rectangle(img, (10 + i * 20, 10), (26 + i * 20, 40), (0, 0, 0), 3)

    seg = segment_canvas([img], border_mode="full_bleed")
    palette = assign_palette(seg.regions, is_ftue=True)
    meta = {
        "canvas_id": "leaked_outline",
        "pack_id": "starter",
        "title": "Leaked Outline",
        "difficulty_tier": 1,
        "is_ftue": True,
        "width": seg.width,
        "height": seg.height,
        "layer_count": seg.layer_count,
        "region_count": len(seg.regions),
        "palette": palette,
        "regions": seg.regions,
    }
    with pytest.raises(QAGateError, match="exceeds 35%"):
        assert_qa_pass(seg, meta)


def test_10_output_invariants_seeds_and_cli_bundle(tmp_path: Path) -> None:
    """Verify id_map RGBA8 encoding, constant #2B2521 lineart, <=64KB seeds, and CLI bundle."""
    raw_dir = tmp_path / "raw"
    out_dir = tmp_path / "out"
    raw_dir.mkdir()

    # Create a 16-region FTUE canvas on disk and run build_pack
    ftue_img = _draw_grid_regions(4, 4, size=512, line_thickness=4)
    Image.fromarray(ftue_img).save(raw_dir / "meadow_ftue.png")
    (raw_dir / "pack_spec.json").write_text(
        json.dumps(
            {
                "title": "Starter Meadow",
                "biome_theme": "meadow",
                "version": 1,
                "is_free": True,
                "canvases": [
                    {
                        "canvas_id": "meadow_ftue",
                        "title": "Meadow FTUE",
                        "difficulty_tier": 1,
                        "is_ftue": True,
                        "order_index": 0,
                        "layers": ["meadow_ftue.png"],
                    }
                ],
            }
        ),
        encoding="utf-8",
    )

    pack_out = build_pack(
        input_dir=raw_dir,
        pack_id="starter_meadow",
        border_mode="full_bleed",
        output_dir=out_dir,
        upload=False,
    )

    canvas_dir = pack_out / "canvases" / "meadow_ftue"
    id_rgba = np.array(Image.open(canvas_dir / "id_map.png").convert("RGBA"))
    assert np.all(id_rgba[..., 2] == 0)
    assert np.all(id_rgba[..., 3] == 255)
    decoded = decode_id_map_rgba(id_rgba)
    assert int(decoded.max()) == 16

    lineart_rgba = np.array(Image.open(canvas_dir / "lineart.png").convert("RGBA"))
    assert np.all(lineart_rgba[..., 0] == INK_RGB[0])
    assert np.all(lineart_rgba[..., 1] == INK_RGB[1])
    assert np.all(lineart_rgba[..., 2] == INK_RGB[2])

    with Image.open(canvas_dir / "thumb.webp") as thumb:
        assert thumb.size == (512, 512)

    seeds = json.loads((canvas_dir / "seeds.json").read_text(encoding="utf-8"))
    assert len(seeds) == 5
    sub_schema = load_schema("submission_state.schema.json")
    for seed in seeds:
        assert seed["mode"] == "free_expression"
        raw_bytes = json.dumps(seed, separators=(",", ":")).encode("utf-8")
        assert len(raw_bytes) <= MAX_SEED_BYTES
        jsonschema.validate(instance=seed, schema=sub_schema)

    manifest = json.loads((pack_out / "pack_manifest.json").read_text(encoding="utf-8"))
    manifest_schema = load_schema("pack_manifest.schema.json")
    jsonschema.validate(instance=manifest, schema=manifest_schema)
    assert len(manifest["canvases"][0]["sha256"]) == 64

    # Also verify 16-bit ID roundtrip > 255
    high_id = np.array([[0, 1, 256, 500]], dtype=np.int32)
    assert np.array_equal(decode_id_map_rgba(encode_id_map_rgba(high_id)), high_id)


def test_11_transparent_bg_layer0_and_area_matches_id_map() -> None:
    """Layer 0 with transparent-BG black lineart composites onto white paper; area_px matches id_map."""
    rgba = np.zeros((256, 256, 4), dtype=np.uint8)  # Fully transparent (0,0,0,0)
    # Draw opaque black grid lines (alpha=255)
    cv2.rectangle(rgba, (10, 10), (245, 245), (0, 0, 0, 255), thickness=6)
    cv2.line(rgba, (128, 10), (128, 245), (0, 0, 0, 255), thickness=6)

    seg = segment_canvas([rgba], border_mode="vignette")
    assert len(seg.regions) == 2
    id_map = seg.layers[0].id_map
    for r in seg.regions:
        assert r["area_px"] == int(np.count_nonzero(id_map == r["id"]))


def test_12_vignette_islands_not_bridged_across_exterior() -> None:
    """In vignette mode, disconnected silhouette islands <= 24px apart are not marked neighbors."""
    img = np.full((256, 256, 4), 255, dtype=np.uint8)
    # Two separate boxes separated by 14px of vignette exterior (< 2 * 12px bridge)
    cv2.rectangle(img, (20, 60), (110, 190), (0, 0, 0, 255), thickness=6)
    cv2.rectangle(img, (124, 60), (214, 190), (0, 0, 0, 255), thickness=6)

    seg = segment_canvas([img], border_mode="vignette")
    assert len(seg.regions) == 2
    assert seg.regions[0]["neighbors"] == []
    assert seg.regions[1]["neighbors"] == []


def test_13_echo_rejects_self_oob_and_opaque_ink_occlusion() -> None:
    """Echo UV binder rejects OOB UVs, self-echoes, and upper-layer opaque ink occlusion."""
    base = _draw_grid_regions(2, 2, size=256, line_thickness=6)
    # Upper layer is opaque across the whole canvas with thick ink covering (0.25, 0.25)
    upper = np.full((256, 256, 4), 255, dtype=np.uint8)
    cv2.rectangle(upper, (20, 20), (235, 235), (0, 0, 0, 255), thickness=6)
    cv2.circle(upper, (64, 64), 16, (0, 0, 0, 255), thickness=-1)  # Solid opaque ink at (0.25, 0.25)

    seg = segment_canvas(
        [base, upper],
        border_mode="full_bleed",
        echo_annotations=[
            {"source_uv": [0.25, 0.25], "target_uvs": [[0.75, 0.75]], "tint_strength": 0.5},
            {"source_uv": [0.75, 0.75], "target_uvs": [[0.75, 0.75]], "tint_strength": 0.5},
            {"source_uv": [1.5, 0.5], "target_uvs": [[0.75, 0.75]], "tint_strength": 0.5},
        ],
    )
    assert any("resolved to id=0" in e for e in seg.unresolved_echo_errors)
    assert any("resolves to self" in e for e in seg.unresolved_echo_errors)
    assert any("out of [0, 1] bounds" in e for e in seg.unresolved_echo_errors)
