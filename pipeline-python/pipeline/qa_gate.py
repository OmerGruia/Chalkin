"""QA gate enforcement and JSON schema validation for Chalkin canvases."""

from __future__ import annotations

from dataclasses import dataclass
import json
from pathlib import Path
from typing import Any

import jsonschema
import numpy as np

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
