"""Tests for the full-color illustrated Paint-by-Number pipeline (v2)."""

from __future__ import annotations

import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

from pipeline.cli import main as cli_main
from pipeline.illustrated_pipeline import (
    PIPELINE_VERSION,
    IllustratedCanvasConfig,
    _consolidate_same_color_neighbors,
    _merge_regions_live_rag,
    _render_smooth_lineart,
    extract_edge_and_ink,
    process_illustrated_canvas,
)
from pipeline.qa_gate import assert_illustrated_qa_pass, evaluate_illustrated_qa
from pipeline.segmenter import decode_id_map_rgba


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

    assert summary["pipeline_version"] == PIPELINE_VERSION == 2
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
    assert meta["pipeline_version"] == 2
    assert meta["difficulty_tier"] == 1
    assert meta["is_ftue"] is False
    assert meta["width"] == 360
    assert meta["height"] == 480
    assert len(meta["regions"]) == summary["region_count"]
    assert len(meta["palette"]) == summary["color_count"]

    # Curated pigment names (never "Tone 1..N")
    for p in meta["palette"]:
        assert not str(p["name"]).startswith("Tone ")

    # Thumbnail should be full-color (not monochrome beige)
    thumb = np.array(Image.open(out_dir / "thumb.webp").convert("RGB"))
    assert thumb.shape[:2] == (682, 512)
    channel_spread = np.mean(np.max(thumb, axis=2) - np.min(thumb, axis=2))
    assert channel_spread > 15.0

    # Watertight id_map (zero id == 0 pixels)
    id_rgba = np.array(Image.open(out_dir / "id_map.png").convert("RGBA"))
    id_map = decode_id_map_rgba(id_rgba)
    assert int(np.count_nonzero(id_map == 0)) == 0

    # Schema fields & neighbors
    for r in meta["regions"]:
        assert 1 <= r["target_palette_idx"] <= summary["color_count"]
        assert 0.0 <= r["canonical_luma"] <= 1.0
        assert r["layer_idx"] == 0
        assert isinstance(r["neighbors"], list)
        assert r["echo_config"] is None

    # QA gate passes including canvas_meta.schema.json validation
    raw_rgb = np.array(Image.open(src).convert("RGB"))
    lineart_rgba = np.array(Image.open(out_dir / "lineart.png").convert("RGBA"))
    report = assert_illustrated_qa_pass(meta, id_map, raw_rgb=raw_rgb, lineart_rgba=lineart_rgba)
    assert report.passed


def test_continuous_edge_catches_colored_outline_and_ignores_dark_fill() -> None:
    h, w = 240, 240
    rgb = np.full((h, w, 3), [235, 228, 214], dtype=np.uint8)
    # Solid dark fill square (should NOT be eaten as ink interior)
    rgb[20:100, 20:100] = [18, 20, 28]
    # Indigo colored outline rectangle on light cream background
    rgb[140:210, 40:200] = [235, 228, 214]
    rgb[140:144, 40:200] = [44, 52, 128]
    rgb[206:210, 40:200] = [44, 52, 128]
    rgb[140:210, 40:44] = [44, 52, 128]
    rgb[140:210, 196:200] = [44, 52, 128]

    edge_strength, _, clean_ink = extract_edge_and_ink(rgb)
    # Interior of solid dark fill is NOT marked as ink
    assert np.mean(clean_ink[45:75, 45:75]) < 0.05
    # Colored indigo outline produces strong edge confidence
    assert float(np.mean(edge_strength[140:144, 60:180])) > 0.35


def test_live_rag_merges_sliver_without_dropping_to_zero() -> None:
    id_map = np.ones((100, 100), dtype=np.int32)
    id_map[:, 50:] = 2
    # Tiny sliver of region 3 along the border
    id_map[40:50, 49:51] = 3
    ok_map = np.zeros((100, 100, 3), dtype=np.float32)
    ok_map[id_map == 1] = [0.7, 0.01, 0.01]
    ok_map[id_map == 2] = [0.4, -0.05, 0.08]
    ok_map[id_map == 3] = [0.69, 0.01, 0.01]  # very close to region 1
    edge_strength = np.zeros((100, 100), dtype=np.float32)

    merged = _merge_regions_live_rag(
        id_map, ok_map, edge_strength, min_area=100, min_inscribed_r=3.0, max_regions=10
    )
    assert int(np.count_nonzero(merged == 0)) == 0
    assert int(merged.max()) == 2
    # Sliver merged into color-matching region 1
    assert merged[45, 49] == merged[45, 10]


def test_same_color_neighbor_consolidation_merges_weak_edges() -> None:
    id_map = np.ones((80, 80), dtype=np.uint16)
    id_map[:, 40:] = 2
    reg_rgb = np.array([[200, 120, 80], [202, 122, 82]], dtype=np.float32)
    reg_areas = np.array([3200, 3200], dtype=np.int64)
    centers_rgb = np.array([[200, 120, 80], [60, 110, 170]], dtype=np.float32)
    from pipeline.color_engine import rgb_to_lab_f32

    centers_lab = rgb_to_lab_f32(centers_rgb)
    assignments = np.array([0, 0], dtype=np.int32)
    weak_edges = np.zeros((80, 80), dtype=np.float32)

    out_map, out_assign = _consolidate_same_color_neighbors(
        id_map, reg_rgb, reg_areas, centers_rgb, centers_lab, assignments, edge_strength=weak_edges
    )
    assert int(out_map.max()) == 1
    assert len(out_assign) == 1


def test_smooth_lineart_is_antialiased_and_crisp() -> None:
    id_map = np.ones((120, 120), dtype=np.uint16)
    yy, xx = np.mgrid[0:120, 0:120]
    id_map[(xx - 60) ** 2 + (yy - 60) ** 2 < 32 ** 2] = 2
    edge = np.zeros((120, 120), dtype=np.float32)
    ink = np.zeros((120, 120), dtype=bool)
    # Un-inked tonal split: anti-aliased and intentionally soft (<= 105)
    rgba_soft = _render_smooth_lineart(id_map, edge, ink)
    alpha_soft = rgba_soft[:, :, 3]
    assert np.any((alpha_soft > 20) & (alpha_soft < 105))
    assert int(np.max(alpha_soft)) <= 105

    # Artist-inked boundary: anti-aliased with a solid core (>= 160)
    ink_ring = np.abs(np.hypot(xx - 60, yy - 60) - 32.0) <= 2.0
    edge_ink = np.where(ink_ring, 0.9, 0.0).astype(np.float32)
    rgba_ink = _render_smooth_lineart(id_map, edge_ink, ink_ring)
    alpha_ink = rgba_ink[:, :, 3]
    assert np.any((alpha_ink > 20) & (alpha_ink < 200))
    assert np.any(alpha_ink >= 160)


def test_inspect_cli_and_real_image_qa(tmp_path: Path) -> None:
    raw_art_dir = Path(__file__).resolve().parents[1] / "raw_art"
    # Pick a full-color hero jpg from raw_art if present, else fall back to synthetic
    candidates = sorted(raw_art_dir.glob("hero_*.jpg")) or sorted(raw_art_dir.glob("*.jpg"))
    src = candidates[0] if candidates else (tmp_path / "fallback.png")
    if not candidates:
        _make_synthetic_illustration(src)

    sheet_path = tmp_path / "inspect.png"
    rc = cli_main(
        [
            "inspect",
            str(src),
            "--out",
            str(sheet_path),
            "--width",
            "600",
            "--height",
            "800",
            "--target-colors",
            "20",
            "--max-regions",
            "180",
            "--min-region-area",
            "160",
            "--min-inscribed-radius",
            "4.5",
        ]
    )
    assert rc == 0
    assert sheet_path.exists()
    sheet = np.array(Image.open(sheet_path))
    assert sheet.ndim == 3 and sheet.shape[1] > sheet.shape[0] * 2

    # Also verify full bundle + QA gate on the real image
    bundle_dir = tmp_path / "real_bundle"
    cfg = IllustratedCanvasConfig(
        canvas_id=src.stem,
        title="Real Smoke Test",
        subtitle="Relaxing",
        pack_id="hero_studio",
        target_width=600,
        target_height=800,
        target_colors=20,
        min_region_area=160,
        min_inscribed_radius=4.5,
        max_regions=180,
    )
    process_illustrated_canvas(src, bundle_dir, cfg)
    meta = json.loads((bundle_dir / "meta.json").read_text(encoding="utf-8"))
    id_map = decode_id_map_rgba(np.array(Image.open(bundle_dir / "id_map.png").convert("RGBA")))
    art_rgb = np.array(Image.open(bundle_dir / "art_color.webp").convert("RGB"))
    line_rgba = np.array(Image.open(bundle_dir / "lineart.png").convert("RGBA"))
    report = evaluate_illustrated_qa(meta, id_map, raw_rgb=art_rgb, lineart_rgba=line_rgba)
    assert report.passed, f"QA failed on {src.name}: {report.errors}"


def test_chaikin_actually_smooths_pixel_crack_staircase() -> None:
    """Verify staircase pre-simplification + Chaikin creates smooth non-axis-aligned vertices."""
    from pipeline.illustrated_pipeline import _chaikin_smooth_chain, _extract_boundary_chains

    # Build an 80x80 disk on a 2-region id_map
    yy, xx = np.ogrid[:80, :80]
    id_map = np.where((xx - 40) ** 2 + (yy - 40) ** 2 <= 25 ** 2, 2, 1).astype(np.uint16)
    chains = _extract_boundary_chains(id_map)
    assert len(chains) >= 1
    pts, closed = max(chains, key=lambda c: c[0].shape[0])
    assert closed is True
    smoothed = _chaikin_smooth_chain(pts, closed=True, iterations=2)
    # Smoothed curve must have genuine fractional (non-axis-aligned) vertices
    non_int_both = np.sum(
        (np.abs(smoothed[:, 0] - np.round(smoothed[:, 0])) > 1e-3)
        & (np.abs(smoothed[:, 1] - np.round(smoothed[:, 1])) > 1e-3)
    )
    assert non_int_both >= 16, f"Expected smooth curved vertices, got only {non_int_both}"

    # Verify sharp corner does not shear across its outgoing segment
    corner_poly = np.array([[0.0, -50.0], [0.0, 0.0], [100.0, 0.0], [186.6, 50.0]], dtype=np.float32)
    sm_open = _chaikin_smooth_chain(corner_poly, closed=False, iterations=2)
    # Vertex right after (0, 0) must remain anchored along the y == 0 segment (not sheared diagonally)
    corner_idx = int(np.argmin(np.hypot(sm_open[:, 0], sm_open[:, 1])))
    assert np.allclose(sm_open[corner_idx], [0.0, 0.0], atol=1e-3)
    assert abs(float(sm_open[corner_idx + 1, 1])) < 1e-3 and float(sm_open[corner_idx + 1, 0]) > 10.0


def test_two_tier_lineart_preserves_interior_detail_below_border_opacity() -> None:
    id_map = np.ones((200, 200), dtype=np.uint16)
    id_map[:, 100:] = 2

    edge = np.zeros((200, 200), dtype=np.float32)
    ink = np.zeros((200, 200), dtype=bool)
    # Strong ink along the structural boundary
    ink[40:160, 99:101] = True
    edge[40:160, 99:101] = 0.90
    # Interior detail stroke (area >= 14) well inside region 1
    ink[80:82, 20:70] = True
    edge[80:82, 20:70] = 0.72
    # Tiny low-edge speckle (should be filtered out)
    ink[150:152, 30:32] = True
    edge[150:152, 30:32] = 0.20

    rgba = _render_smooth_lineart(id_map, edge, ink)
    alpha = rgba[:, :, 3]

    max_interior_alpha = int(np.max(alpha[78:84, 22:68]))
    max_boundary_alpha = int(np.max(alpha[40:160, 97:103]))
    assert 60 <= max_interior_alpha <= 165, f"Unexpected interior alpha: {max_interior_alpha}"
    assert max_boundary_alpha >= 190, f"Unexpected boundary alpha: {max_boundary_alpha}"
    assert max_interior_alpha < max_boundary_alpha
    # Low-edge tiny speckle was suppressed
    assert int(np.max(alpha[149:153, 29:33])) == 0


def test_sample_region_colors_excludes_clean_ink() -> None:
    from pipeline.illustrated_pipeline import _sample_region_colors

    id_map = np.ones((100, 100), dtype=np.uint16)
    raw_rgb = np.full((100, 100, 3), [220, 140, 60], dtype=np.uint8)
    clean_ink = np.zeros((100, 100), dtype=bool)
    # Dark ink stripes covering ~60% of the region (leaves ~40% >= 25% non-ink)
    clean_ink[:, ::5] = True
    clean_ink[:, 1::5] = True
    clean_ink[:, 2::5] = True
    raw_rgb[clean_ink] = [20, 18, 16]

    _, reg_rgb_with_ink, _ = _sample_region_colors(id_map, raw_rgb, clean_ink=None)
    _, reg_rgb_clean, _ = _sample_region_colors(id_map, raw_rgb, clean_ink=clean_ink)

    assert np.allclose(reg_rgb_clean[0], [220.0, 140.0, 60.0], atol=1.0)
    assert float(np.mean(reg_rgb_clean[0])) > float(np.mean(reg_rgb_with_ink[0])) + 50.0


def test_detect_outer_paper_border_isolates_margin_not_interior() -> None:
    from pipeline.illustrated_pipeline import (
        _detect_outer_paper_border,
        _run_illustrated_pipeline_arrays,
    )

    h, w = 240, 200
    rgb = np.full((h, w, 3), [248, 246, 242], dtype=np.uint8)  # white paper margin
    # Darker warm wood interior framed inside the white margin
    rgb[18:222, 18:182] = [138, 98, 68]
    # Dark ink frame separating paper border from interior
    rgb[16:18, 16:184] = [32, 26, 22]
    rgb[222:224, 16:184] = [32, 26, 22]
    rgb[16:224, 16:18] = [32, 26, 22]
    rgb[16:224, 182:184] = [32, 26, 22]
    # Interior white snow window patch (must NOT be classified as outer paper border)
    rgb[60:110, 60:140] = [248, 246, 242]
    rgb[58:60, 58:142] = [32, 26, 22]
    rgb[110:112, 58:142] = [32, 26, 22]
    rgb[58:112, 58:60] = [32, 26, 22]
    rgb[58:112, 140:142] = [32, 26, 22]

    edge_strength, _, _ = extract_edge_and_ink(rgb)
    border_mask = _detect_outer_paper_border(rgb, edge_strength)
    assert bool(border_mask[4, 4]) is True
    assert bool(border_mask[h - 5, w - 5]) is True
    assert bool(border_mask[85, 100]) is False

    cfg = IllustratedCanvasConfig(
        canvas_id="test_border",
        title="Border Test",
        subtitle="Breeze",
        pack_id="hero_studio",
        target_width=w,
        target_height=h,
        target_colors=6,
        min_region_area=80,
        min_inscribed_radius=3.0,
        max_regions=30,
    )
    id_map, _, _, _, _ = _run_illustrated_pipeline_arrays(rgb, cfg)
    assert int(np.count_nonzero(id_map == 0)) == 0
    assert int(id_map[4, 4]) != int(id_map[85, 100])


def test_three_tier_lineart_softens_uninked_tonal_splits() -> None:
    id_map = np.ones((200, 240), dtype=np.uint16)
    id_map[:, 80:160] = 2
    id_map[:, 160:] = 3

    edge = np.zeros((200, 240), dtype=np.float32)
    ink = np.zeros((200, 240), dtype=bool)
    # Boundary 1 (x=80): artist ink outline
    ink[:, 78:82] = True
    edge[:, 78:82] = 0.85
    # Boundary 2 (x=160): strong structural edge, un-inked
    edge[:, 158:162] = 0.65
    # Add a horizontal tonal split inside region 1 (y=100, x=0..78): soft un-inked tonal split
    id_map[100:, :80] = 4

    rgba = _render_smooth_lineart(id_map, edge, ink)
    alpha = rgba[:, :, 3]

    alpha_ink = int(np.max(alpha[20:80, 77:83]))
    alpha_structural = int(np.max(alpha[20:80, 157:163]))
    alpha_tonal = int(np.max(alpha[97:103, 15:65]))

    assert alpha_tonal > 0
    assert alpha_tonal <= 105, f"Expected soft tonal split <= 105, got {alpha_tonal}"
    assert alpha_tonal < alpha_structural < alpha_ink
