"""Perceptual inspector and benchmark CLI helpers for Chalkin pipeline v2.

Produces a 5-panel diagnostic contact sheet:
  Original | Quantized Flat PBN | Lineart+Labels | DeltaE00 Heatmap | 4x Detail Zoom Crop
and computes JSON perceptual scorecards.
"""

from __future__ import annotations

import json
from pathlib import Path
from typing import Any

import cv2
import numpy as np
from PIL import Image

from .color_engine import ciede2000, rgb_to_lab_f32, rgb_to_oklab
from .illustrated_pipeline import (
    IllustratedCanvasConfig,
    _resize_portrait_cover,
    _run_illustrated_pipeline_arrays,
)


def _hex_to_rgb(hex_color: str) -> tuple[int, int, int]:
    h = hex_color.lstrip("#")
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def _render_quantized_rgb(id_map: np.ndarray, meta: dict[str, Any]) -> np.ndarray:
    """Render flat quantized PBN RGB image from id_map and meta palette/regions."""
    max_id = int(id_map.max())
    pal_rgb: dict[int, tuple[int, int, int]] = {
        int(p["idx"]): _hex_to_rgb(str(p["hex"])) for p in meta["palette"]
    }
    lut = np.zeros((max_id + 1, 3), dtype=np.uint8)
    for r in meta["regions"]:
        rid = int(r["id"])
        pidx = int(r["target_palette_idx"])
        if 0 <= rid <= max_id and pidx in pal_rgb:
            lut[rid] = pal_rgb[pidx]
    return lut[id_map]


def _composite_lineart(quant_rgb: np.ndarray, lineart_rgba: np.ndarray) -> np.ndarray:
    """Alpha-composite lineart over flat quantized fills to match the rendered PBN canvas."""
    alpha = lineart_rgba[:, :, 3:4].astype(np.float32) / 255.0
    ink = lineart_rgba[:, :, :3].astype(np.float32)
    return np.clip(
        quant_rgb.astype(np.float32) * (1.0 - alpha) + ink * alpha,
        0,
        255,
    ).astype(np.uint8)


def compute_scorecard(
    rgb: np.ndarray,
    id_map: np.ndarray,
    lineart_rgba: np.ndarray,
    meta: dict[str, Any],
    quantized_rgb: np.ndarray | None = None,
) -> dict[str, Any]:
    """Compute perceptual & structural QA scorecard metrics."""
    if quantized_rgb is None:
        quantized_rgb = _render_quantized_rgb(id_map, meta)

    # Evaluate ΔE00 on the completed PBN appearance (fills + lineart) so ink outlines
    # aren't miscounted as fill color errors.
    rendered_pbn = _composite_lineart(quantized_rgb, lineart_rgba)
    lab_orig = rgb_to_lab_f32(rgb)
    lab_quant = rgb_to_lab_f32(rendered_pbn)
    de_map = ciede2000(lab_orig, lab_quant)

    mean_de = float(np.mean(de_map))
    p95_de = float(np.percentile(de_map, 95.0))

    # Salient-accent recall: fraction of high-chroma pixels preserved within ΔE00 <= 16
    ok_orig = rgb_to_oklab(rgb)
    chroma = np.hypot(ok_orig[:, :, 1], ok_orig[:, :, 2])
    accent_mask = chroma >= 0.12
    accent_px = int(np.count_nonzero(accent_mask))
    if accent_px > 0:
        accent_recall = float(np.mean(de_map[accent_mask] <= 16.0))
    else:
        accent_recall = 1.0

    regions = meta["regions"]
    region_count = len(regions)
    color_count = len(meta["palette"])
    sliver_count = sum(1 for r in regions if float(r["inscribed_radius_px"]) < 5.0)
    sliver_ratio = sliver_count / float(max(region_count, 1))

    # Same-color neighbor pairs
    pal_by_id = {int(r["id"]): int(r["target_palette_idx"]) for r in regions}
    seen_pairs: set[tuple[int, int]] = set()
    same_color_pairs = 0
    total_pairs = 0
    for r in regions:
        u = int(r["id"])
        pu = pal_by_id[u]
        for v in r.get("neighbors", []):
            v_i = int(v)
            if v_i <= u or v_i not in pal_by_id:
                continue
            pair = (u, v_i)
            if pair in seen_pairs:
                continue
            seen_pairs.add(pair)
            total_pairs += 1
            if pal_by_id[v_i] == pu:
                same_color_pairs += 1

    zero_id_pixels = int(np.count_nonzero(id_map == 0))
    ink_coverage = float(np.mean(lineart_rgba[:, :, 3] > 64))

    return {
        "canvas_id": meta.get("canvas_id", ""),
        "pipeline_version": int(meta.get("pipeline_version", 1)),
        "mean_delta_e": round(mean_de, 3),
        "p95_delta_e": round(p95_de, 3),
        "salient_accent_recall": round(accent_recall, 4),
        "region_count": region_count,
        "color_count": color_count,
        "sliver_ratio": round(sliver_ratio, 4),
        "same_color_neighbor_count": same_color_pairs,
        "same_color_neighbor_ratio": round(same_color_pairs / float(max(total_pairs, 1)), 4),
        "zero_id_pixels": zero_id_pixels,
        "ink_coverage": round(ink_coverage, 4),
    }


def _render_lineart_with_labels(
    id_map: np.ndarray,
    lineart_rgba: np.ndarray,
    meta: dict[str, Any],
) -> np.ndarray:
    """Composite lineart on warm paper background with target swatch index labels."""
    h, w = id_map.shape
    canvas = np.full((h, w, 3), [250, 247, 240], dtype=np.uint8)
    alpha = lineart_rgba[:, :, 3:4].astype(np.float32) / 255.0
    ink = lineart_rgba[:, :, :3].astype(np.float32)
    blended = np.clip(canvas.astype(np.float32) * (1.0 - alpha) + ink * alpha, 0, 255).astype(np.uint8)

    font = cv2.FONT_HERSHEY_SIMPLEX
    scale_base = max(0.32, min(w, h) / 1400.0)
    for r in meta["regions"]:
        uv = r["centroid_uv"]
        cx = int(round(float(uv[0]) * w))
        cy = int(round(float(uv[1]) * h))
        rad = float(r["inscribed_radius_px"])
        if rad < 5.0:
            continue
        label = str(int(r["target_palette_idx"]))
        f_scale = min(scale_base * 1.15, max(0.28, rad / 26.0))
        (tw, th), _ = cv2.getTextSize(label, font, f_scale, 1)
        tx = int(np.clip(cx - tw // 2, 1, max(1, w - tw - 1)))
        ty = int(np.clip(cy + th // 2, th + 1, h - 1))
        cv2.putText(blended, label, (tx, ty), font, f_scale, (62, 54, 48), 1, cv2.LINE_AA)
    return blended


def _render_delta_e_heatmap(de_map: np.ndarray, max_de: float = 25.0) -> np.ndarray:
    """Render CIEDE2000 error map as an RGB INFERNO heatmap."""
    norm = np.clip(de_map / max(max_de, 1e-3), 0.0, 1.0)
    u8 = np.round(norm * 255.0).astype(np.uint8)
    bgr = cv2.applyColorMap(u8, cv2.COLORMAP_INFERNO)
    return cv2.cvtColor(bgr, cv2.COLOR_BGR2RGB)


def _render_4x_zoom_panel(
    panel_src: np.ndarray,
    de_map: np.ndarray,
    zoom_center: tuple[int, int] | None = None,
) -> np.ndarray:
    """Crop a 1/4-size patch around the highest-error/detail zone and upscale 4x."""
    h, w = panel_src.shape[:2]
    cw = max(32, w // 4)
    ch = max(32, h // 4)
    if zoom_center is None:
        # Pick center of highest local ΔE00 energy inside the central 70% of the canvas
        blur = cv2.GaussianBlur(de_map.astype(np.float32), (0, 0), max(8.0, min(w, h) / 24.0))
        y0m, y1m = h // 6, (5 * h) // 6
        x0m, x1m = w // 6, (5 * w) // 6
        sub = blur[y0m:y1m, x0m:x1m]
        by, bx = np.unravel_index(int(np.argmax(sub)), sub.shape)
        cx, cy = x0m + int(bx), y0m + int(by)
    else:
        cx, cy = zoom_center

    x0 = int(np.clip(cx - cw // 2, 0, max(0, w - cw)))
    y0 = int(np.clip(cy - ch // 2, 0, max(0, h - ch)))
    crop = panel_src[y0 : y0 + ch, x0 : x0 + cw]
    return cv2.resize(crop, (w, h), interpolation=cv2.INTER_NEAREST)


def render_diagnostic_sheet(
    rgb: np.ndarray,
    id_map: np.ndarray,
    lineart_rgba: np.ndarray,
    meta: dict[str, Any],
    out_path: Path,
    zoom_center: tuple[int, int] | None = None,
) -> dict[str, Any]:
    """Build and save the 5-panel diagnostic contact sheet PNG and return its scorecard."""
    quant_rgb = _render_quantized_rgb(id_map, meta)
    de_map = ciede2000(rgb_to_lab_f32(rgb), rgb_to_lab_f32(quant_rgb))
    line_labels = _render_lineart_with_labels(id_map, lineart_rgba, meta)
    heatmap = _render_delta_e_heatmap(de_map)

    # Blend quantized flat PBN + lineart slightly for the 4x zoom detail panel
    alpha = lineart_rgba[:, :, 3:4].astype(np.float32) / 255.0
    zoom_src = np.clip(
        quant_rgb.astype(np.float32) * (1.0 - alpha * 0.9)
        + lineart_rgba[:, :, :3].astype(np.float32) * (alpha * 0.9),
        0,
        255,
    ).astype(np.uint8)
    zoom = _render_4x_zoom_panel(zoom_src, de_map, zoom_center=zoom_center)

    panels = [
        ("Original", rgb),
        ("Quantized Flat PBN", quant_rgb),
        ("Lineart + Labels", line_labels),
        ("DeltaE00 Heatmap", heatmap),
        ("4x Detail Zoom", zoom),
    ]

    # Downscale panels slightly for fast, compact contact sheet
    h, w = rgb.shape[:2]
    panel_w = min(w, 480)
    panel_h = int(round(h * (panel_w / float(w))))
    header_h = 34
    gap = 6
    total_w = panel_w * 5 + gap * 6
    total_h = panel_h + header_h + gap * 2

    sheet = np.full((total_h, total_w, 3), [28, 25, 22], dtype=np.uint8)
    for i, (title, p_img) in enumerate(panels):
        x0 = gap + i * (panel_w + gap)
        y0 = header_h + gap
        resized = cv2.resize(p_img, (panel_w, panel_h), interpolation=cv2.INTER_AREA)
        sheet[y0 : y0 + panel_h, x0 : x0 + panel_w] = resized
        cv2.putText(
            sheet,
            title,
            (x0 + 8, 24),
            cv2.FONT_HERSHEY_SIMPLEX,
            0.58,
            (238, 230, 216),
            1,
            cv2.LINE_AA,
        )

    out_path.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(sheet, mode="RGB").save(out_path, format="PNG")
    return compute_scorecard(rgb, id_map, lineart_rgba, meta, quantized_rgb=quant_rgb)


def inspect_image(
    image_path: Path,
    out_path: Path,
    config: IllustratedCanvasConfig | None = None,
) -> dict[str, Any]:
    """Run pipeline v2 on a single image, write 5-panel diagnostic sheet, return scorecard."""
    cfg = config or IllustratedCanvasConfig(
        canvas_id=image_path.stem,
        title=image_path.stem.replace("_", " ").title(),
        subtitle="Inspect",
        pack_id="inspect",
    )
    img = Image.open(image_path).convert("RGB")
    rgb = _resize_portrait_cover(np.array(img, dtype=np.uint8), cfg.target_width, cfg.target_height)
    id_map, lineart_rgba, meta, _, _ = _run_illustrated_pipeline_arrays(rgb, cfg)
    return render_diagnostic_sheet(rgb, id_map, lineart_rgba, meta, out_path=out_path)


def benchmark_directory(
    input_dir: Path,
    limit: int | None = None,
    config_template: IllustratedCanvasConfig | None = None,
) -> dict[str, Any]:
    """Run pipeline v2 across images in a directory and aggregate perceptual scorecards."""
    exts = {".png", ".jpg", ".jpeg", ".webp"}
    files = sorted(p for p in input_dir.iterdir() if p.is_file() and p.suffix.lower() in exts)
    if limit is not None and limit > 0:
        files = files[:limit]
    if not files:
        raise ValueError(f"No images found in {input_dir}")

    cards: list[dict[str, Any]] = []
    for img_path in files:
        base = config_template
        cfg = IllustratedCanvasConfig(
            canvas_id=img_path.stem,
            title=img_path.stem.replace("_", " ").title(),
            subtitle="Benchmark",
            pack_id="benchmark",
            target_width=base.target_width if base else 600,
            target_height=base.target_height if base else 800,
            target_colors=base.target_colors if base else 20,
            min_region_area=base.min_region_area if base else 160,
            min_inscribed_radius=base.min_inscribed_radius if base else 4.5,
            max_regions=base.max_regions if base else 200,
        )
        img = Image.open(img_path).convert("RGB")
        rgb = _resize_portrait_cover(
            np.array(img, dtype=np.uint8), cfg.target_width, cfg.target_height
        )
        id_map, lineart_rgba, meta, _, _ = _run_illustrated_pipeline_arrays(rgb, cfg)
        cards.append(compute_scorecard(rgb, id_map, lineart_rgba, meta))

    def _avg(key: str) -> float:
        return round(float(np.mean([float(c[key]) for c in cards])), 4)

    return {
        "count": len(cards),
        "aggregate": {
            "mean_delta_e": _avg("mean_delta_e"),
            "p95_delta_e": _avg("p95_delta_e"),
            "salient_accent_recall": _avg("salient_accent_recall"),
            "region_count": _avg("region_count"),
            "color_count": _avg("color_count"),
            "sliver_ratio": _avg("sliver_ratio"),
            "same_color_neighbor_ratio": _avg("same_color_neighbor_ratio"),
            "zero_id_pixels_total": sum(int(c["zero_id_pixels"]) for c in cards),
            "ink_coverage": _avg("ink_coverage"),
        },
        "images": cards,
    }


def format_scorecard_json(scorecard: dict[str, Any]) -> str:
    return json.dumps(scorecard, indent=2, ensure_ascii=False)
