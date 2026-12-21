"""QA gate enforcement and JSON schema validation for Chalkin canvases."""

from __future__ import annotations

from dataclasses import dataclass, field
import json
from pathlib import Path
from typing import Any

import jsonschema
import numpy as np

from .color_engine import ciede2000, ciede2000_matrix, rgb_to_lab_f32, rgb_to_oklab, simulate_cvd_rgb
from .segmenter import CanvasSegmentationResult

DEFAULT_SCHEMAS_DIR = Path(__file__).resolve().parents[2] / "shared-schemas"

TIER_REGION_BOUNDS: dict[int, tuple[int, int]] = {
    1: (15, 89),
    2: (90, 179),
    3: (180, 299),
    4: (300, 500),
}
FTUE_REGION_BOUNDS: tuple[int, int] = (12, 24)
MAX_INK_INFLATION_RATIO = 0.12
MAX_SINGLE_REGION_AREA_FRACTION = 0.35
MAX_SMALL_RADIUS_FRACTION = 0.05
SMALL_RADIUS_THRESHOLD_PX = 8.0


class QAGateError(ValueError):
    """Raised when a canvas fails one or more QA gate checks."""


@dataclass(frozen=True)
class QAReport:
    """Result of running the QA gate on a segmented canvas."""

    passed: bool
    errors: list[str]
    warnings: list[str] = field(default_factory=list)


def load_schema(schema_name: str, schemas_dir: Path | None = None) -> dict[str, Any]:
    """Load a JSON schema from shared-schemas/."""
    base = schemas_dir or DEFAULT_SCHEMAS_DIR
    schema_path = base / schema_name
    with schema_path.open("r", encoding="utf-8") as f:
        return json.load(f)


def evaluate_qa(
    seg: CanvasSegmentationResult,
    meta: dict[str, Any],
    schemas_dir: Path | None = None,
) -> QAReport:
    """Evaluate all QA gate invariants and schema validation on a canvas."""
    errors: list[str] = []

    # 1. Ink inflation ratio
    if seg.ink_inflation_ratio > MAX_INK_INFLATION_RATIO:
        errors.append(
            f"ink_inflation_ratio {seg.ink_inflation_ratio:.4f} exceeds {MAX_INK_INFLATION_RATIO}"
        )

    # 2. Region count bounds
    is_ftue = bool(meta.get("is_ftue", False))
    tier = int(meta.get("difficulty_tier", 1))
    region_count = len(seg.regions)

    if is_ftue:
        min_r, max_r = FTUE_REGION_BOUNDS
        label = "FTUE"
    else:
        if tier not in TIER_REGION_BOUNDS:
            errors.append(f"Invalid difficulty_tier {tier}; expected 1..4")
            min_r, max_r = (1, 500)
        else:
            min_r, max_r = TIER_REGION_BOUNDS[tier]
        label = f"Tier {tier}"

    if not (min_r <= region_count <= max_r):
        errors.append(
            f"region_count {region_count} outside {label} bounds [{min_r}, {max_r}]"
        )

    # 3. Max single region <= 35% of canvas area
    canvas_area = max(1, seg.width * seg.height)
    max_allowed_area = MAX_SINGLE_REGION_AREA_FRACTION * canvas_area
    for r in seg.regions:
        if r["area_px"] > max_allowed_area:
            errors.append(
                f"Region {r['id']} area_px={r['area_px']} exceeds 35% of canvas ({max_allowed_area:.0f})"
            )

    # 4. < 5% of regions with inscribed_radius_px < 8.0
    if region_count > 0:
        small_count = sum(
            1
            for r in seg.regions
            if r["inscribed_radius_px"] < SMALL_RADIUS_THRESHOLD_PX
        )
        small_fraction = small_count / float(region_count)
        if small_fraction >= MAX_SMALL_RADIUS_FRACTION:
            errors.append(
                f"{small_count}/{region_count} ({small_fraction:.2%}) regions have "
                f"inscribed_radius_px < {SMALL_RADIUS_THRESHOLD_PX} (must be < 5%)"
            )

    # 5. Zero non-zero IDs or non-zero lineart alpha inside exterior_mask (live inspection)
    live_id_leaks = sum(
        int(np.count_nonzero(lr.id_map[lr.exterior_mask] != 0)) for lr in seg.layers
    )
    live_alpha_leaks = sum(
        int(np.count_nonzero(lr.lineart_rgba[lr.exterior_mask, 3] != 0))
        for lr in seg.layers
    )
    if live_id_leaks > 0 or seg.exterior_leak_count > 0:
        errors.append(
            f"Found {max(live_id_leaks, seg.exterior_leak_count)} non-zero region pixels inside exterior_mask"
        )
    if live_alpha_leaks > 0:
        errors.append(
            f"Found {live_alpha_leaks} non-zero lineart alpha pixels inside exterior_mask"
        )

    # 6. Cross-field invariants & Echo config validation
    meta_regions = meta.get("regions", [])
    if meta.get("region_count") != len(meta_regions):
        errors.append(
            f"meta.region_count ({meta.get('region_count')}) != len(meta.regions) ({len(meta_regions)})"
        )
    palette_indices = {p["idx"] for p in meta.get("palette", []) if "idx" in p}
    region_ids = {r["id"] for r in meta_regions if "id" in r}
    for r in meta_regions:
        if r.get("target_palette_idx") not in palette_indices:
            errors.append(
                f"Region {r.get('id')} references missing target_palette_idx={r.get('target_palette_idx')}"
            )

    if seg.unresolved_echo_errors:
        errors.extend(seg.unresolved_echo_errors)
    for r in meta_regions:
        echo = r.get("echo_config")
        if echo is not None:
            targets = echo.get("targets") or []
            if not targets or any(t <= 0 or t not in region_ids or t == r["id"] for t in targets):
                errors.append(f"Region {r['id']} has invalid echo_config targets: {echo}")

    # 7. Validate meta.json against canvas_meta.schema.json
    try:
        schema = load_schema("canvas_meta.schema.json", schemas_dir=schemas_dir)
        jsonschema.validate(instance=meta, schema=schema)
    except jsonschema.ValidationError as exc:
        errors.append(f"canvas_meta.schema.json validation failed: {exc.message}")

    return QAReport(passed=len(errors) == 0, errors=errors)


def assert_qa_pass(
    seg: CanvasSegmentationResult,
    meta: dict[str, Any],
    schemas_dir: Path | None = None,
) -> None:
    """Run QA gate and raise QAGateError if any check fails."""
    report = evaluate_qa(seg=seg, meta=meta, schemas_dir=schemas_dir)
    if not report.passed:
        raise QAGateError("; ".join(report.errors))


def evaluate_illustrated_qa(
    meta: dict[str, Any],
    id_map: np.ndarray,
    raw_rgb: np.ndarray | None = None,
    lineart_rgba: np.ndarray | None = None,
    schemas_dir: Path | None = None,
    max_mean_delta_e: float = 18.0,
    max_p95_delta_e: float = 38.0,
    min_accent_recall: float = 0.50,
    max_sliver_ratio: float = 0.15,
    max_same_color_neighbor_ratio: float = 0.25,
    ink_coverage_bounds: tuple[float, float] = (0.005, 0.48),
) -> QAReport:
    """Evaluate perceptual, structural, and schema QA checks for illustrated v2 bundles."""
    errors: list[str] = []
    warnings: list[str] = []

    # 1. Schema validation
    try:
        schema = load_schema("canvas_meta.schema.json", schemas_dir=schemas_dir)
        jsonschema.validate(instance=meta, schema=schema)
    except jsonschema.ValidationError as exc:
        errors.append(f"canvas_meta.schema.json validation failed: {exc.message}")

    # 2. Zero id == 0 leaks
    zero_px = int(np.count_nonzero(id_map == 0))
    if zero_px > 0:
        errors.append(f"id_map has {zero_px} unpaintable id==0 pixels")

    regions = meta.get("regions", [])
    palette = meta.get("palette", [])
    region_count = len(regions)

    if meta.get("region_count") != region_count:
        errors.append(
            f"meta.region_count ({meta.get('region_count')}) != len(regions) ({region_count})"
        )

    # 3. Sliver ratio & tap-target warning
    if region_count > 0:
        sliver_count = sum(1 for r in regions if float(r.get("inscribed_radius_px", 0.0)) < 4.0)
        sliver_ratio = sliver_count / float(region_count)
        if sliver_ratio > max_sliver_ratio:
            errors.append(
                f"sliver_ratio {sliver_ratio:.3f} exceeds {max_sliver_ratio:.3f}"
            )
        tap_small = sum(1 for r in regions if float(r.get("inscribed_radius_px", 0.0)) < 7.0)
        tap_frac = tap_small / float(region_count)
        if tap_frac > 0.05:
            warnings.append(
                f"tap_target: {tap_small}/{region_count} ({tap_frac:.1%}) regions have inscribed_radius_px < 7.0"
            )

    # 4. Same-color neighbor ratio
    pal_by_id = {
        int(r["id"]): int(r["target_palette_idx"])
        for r in regions
        if "id" in r and "target_palette_idx" in r
    }
    seen_pairs: set[tuple[int, int]] = set()
    same_pairs = 0
    total_pairs = 0
    for r in regions:
        if "id" not in r or "target_palette_idx" not in r:
            continue
        u = int(r["id"])
        pu = pal_by_id[u]
        for v in r.get("neighbors", []):
            vi = int(v)
            if vi <= u or vi not in pal_by_id:
                continue
            pair = (u, vi)
            if pair in seen_pairs:
                continue
            seen_pairs.add(pair)
            total_pairs += 1
            if pal_by_id[vi] == pu:
                same_pairs += 1
    same_ratio = same_pairs / float(max(total_pairs, 1))
    if same_ratio > max_same_color_neighbor_ratio:
        errors.append(
            f"same_color_neighbor_ratio {same_ratio:.3f} exceeds {max_same_color_neighbor_ratio:.3f}"
        )
    elif same_ratio > 0.10:
        warnings.append(f"same_color_neighbor_ratio elevated: {same_ratio:.3f}")

    # 4b. Check for orphan id_map IDs missing from meta["regions"]
    present_ids = {int(v) for v in np.unique(id_map) if int(v) > 0}
    orphan_ids = sorted(present_ids - set(pal_by_id.keys()))
    if orphan_ids:
        errors.append(
            f"Found {len(orphan_ids)} orphan region IDs in id_map missing from meta.regions (first: {orphan_ids[:5]})"
        )

    # 5. Perceptual ΔE00 & salient-accent recall
    def _hex_to_rgb(h: str) -> tuple[int, int, int] | None:
        hs = h.lstrip("#")
        if len(hs) != 6:
            return None
        try:
            return int(hs[0:2], 16), int(hs[2:4], 16), int(hs[4:6], 16)
        except ValueError:
            return None

    pal_rgb_map: dict[int, tuple[int, int, int]] = {}
    for p in palette:
        if "idx" in p and "hex" in p:
            rgb_t = _hex_to_rgb(str(p["hex"]))
            if rgb_t is not None:
                pal_rgb_map[int(p["idx"])] = rgb_t

    missing_pal_refs = [
        int(r["id"])
        for r in regions
        if "id" in r and "target_palette_idx" in r and int(r["target_palette_idx"]) not in pal_rgb_map
    ]
    if missing_pal_refs:
        errors.append(
            f"Found {len(missing_pal_refs)} regions referencing missing/invalid palette idx (first: {missing_pal_refs[:5]})"
        )
    if raw_rgb is not None and pal_rgb_map:
        max_id = int(id_map.max())
        lut = np.zeros((max_id + 1, 3), dtype=np.uint8)
        for r in regions:
            if "id" not in r or "target_palette_idx" not in r:
                continue
            rid = int(r["id"])
            pidx = int(r["target_palette_idx"])
            if 0 <= rid <= max_id and pidx in pal_rgb_map:
                lut[rid] = pal_rgb_map[pidx]
        quant_rgb = lut[id_map]
        if lineart_rgba is not None:
            alpha = lineart_rgba[:, :, 3:4].astype(np.float32) / 255.0
            ink = lineart_rgba[:, :, :3].astype(np.float32)
            eval_rgb = np.clip(
                quant_rgb.astype(np.float32) * (1.0 - alpha) + ink * alpha,
                0,
                255,
            ).astype(np.uint8)
        else:
            eval_rgb = quant_rgb
        de_map = ciede2000(rgb_to_lab_f32(raw_rgb), rgb_to_lab_f32(eval_rgb))
        mean_de = float(np.mean(de_map))
        if lineart_rgba is not None:
            fill_mask = lineart_rgba[:, :, 3] <= 64
            p95_de = (
                float(np.percentile(de_map[fill_mask], 95.0))
                if int(np.count_nonzero(fill_mask)) > 0
                else float(np.percentile(de_map, 95.0))
            )
        else:
            p95_de = float(np.percentile(de_map, 95.0))
        if mean_de > max_mean_delta_e:
            errors.append(f"mean_delta_e {mean_de:.2f} exceeds {max_mean_delta_e:.2f}")
        if p95_de > max_p95_delta_e:
            errors.append(f"p95_delta_e {p95_de:.2f} exceeds {max_p95_delta_e:.2f}")

        ok_orig = rgb_to_oklab(raw_rgb)
        accent_mask = np.hypot(ok_orig[:, :, 1], ok_orig[:, :, 2]) >= 0.12
        min_accent_px = max(128, int(0.001 * raw_rgb.shape[0] * raw_rgb.shape[1]))
        accent_count = int(np.count_nonzero(accent_mask))
        if accent_count >= min_accent_px:
            recall = float(np.mean(de_map[accent_mask] <= 16.0))
            if recall < min_accent_recall:
                errors.append(f"salient_accent_recall {recall:.3f} below {min_accent_recall:.3f}")
        elif accent_count > 0:
            recall = float(np.mean(de_map[accent_mask] <= 16.0))
            if recall < min_accent_recall:
                warnings.append(
                    f"salient_accent_recall {recall:.3f} skipped ({accent_count} px < {min_accent_px} px threshold)"
                )

    # 6. Ink coverage bounds
    if lineart_rgba is not None:
        ink_cov = float(np.mean(lineart_rgba[:, :, 3] > 64))
        lo_cov, hi_cov = ink_coverage_bounds
        if not (lo_cov <= ink_cov <= hi_cov):
            errors.append(
                f"ink_coverage {ink_cov:.4f} outside bounds [{lo_cov:.4f}, {hi_cov:.4f}]"
            )

    # 7. Optional CVD separation warning (deuteranopia)
    if len(pal_rgb_map) >= 2:
        pal_arr = np.array(list(pal_rgb_map.values()), dtype=np.float32)
        cvd_lab = rgb_to_lab_f32(simulate_cvd_rgb(pal_arr, kind="deuteranopia"))
        dmat = ciede2000_matrix(cvd_lab, cvd_lab)
        np.fill_diagonal(dmat, np.inf)
        close_pairs = int(np.count_nonzero(dmat < 4.0) // 2)
        if close_pairs > 0:
            warnings.append(
                f"cvd_deuteranopia: {close_pairs} palette swatch pair(s) have simulated ΔE00 < 4.0"
            )

    return QAReport(passed=len(errors) == 0, errors=errors, warnings=warnings)


def assert_illustrated_qa_pass(
    meta: dict[str, Any],
    id_map: np.ndarray,
    raw_rgb: np.ndarray | None = None,
    lineart_rgba: np.ndarray | None = None,
    schemas_dir: Path | None = None,
) -> QAReport:
    """Run illustrated v2 QA gate and raise QAGateError if any hard check fails."""
    report = evaluate_illustrated_qa(
        meta=meta,
        id_map=id_map,
        raw_rgb=raw_rgb,
        lineart_rgba=lineart_rgba,
        schemas_dir=schemas_dir,
    )
    if not report.passed:
        raise QAGateError("; ".join(report.errors))
    return report
