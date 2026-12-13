"""House seed generator for varied free-expression submission states."""

from __future__ import annotations

import json
from pathlib import Path
from typing import Any

import jsonschema

from .qa_gate import load_schema

MAX_SEED_BYTES = 65536

HOUSE_SEED_THEMES: list[dict[str, Any]] = [
    {
        "name": "Golden Hour",
        "upper": ["#F4EBD9", "#E9B949", "#C5DCE6"],
        "middle": ["#9EB36B", "#7FA886", "#E9B949", "#DF9A8B"],
        "lower": ["#D47255", "#A8543A", "#D9CFC1"],
        "tex_pattern": [0, 1, 2, 0, 1],
    },
    {
        "name": "Morning Mist",
        "upper": ["#C5DCE6", "#F4EBD9", "#D9CFC1"],
        "middle": ["#7FA886", "#3D6B4F", "#C5DCE6", "#F4EBD9"],
        "lower": ["#5E7180", "#D9CFC1", "#4B7596"],
        "tex_pattern": [1, 2, 1, 0, 3],
    },
    {
        "name": "Botanical Dusk",
        "upper": ["#5E7180", "#4B7596", "#DF9A8B"],
        "middle": ["#3D6B4F", "#7FA886", "#9EB36B", "#DF9A8B"],
        "lower": ["#A8543A", "#5E7180", "#D47255"],
        "tex_pattern": [2, 0, 2, 1, 0],
    },
    {
        "name": "Autumn Clay",
        "upper": ["#F4EBD9", "#D9CFC1", "#E9B949"],
        "middle": ["#D47255", "#9EB36B", "#E9B949", "#DF9A8B"],
        "lower": ["#A8543A", "#D47255", "#5E7180"],
        "tex_pattern": [3, 1, 3, 2, 0],
    },
    {
        "name": "Porcelain Blue",
        "upper": ["#F4EBD9", "#C5DCE6", "#D9CFC1"],
        "middle": ["#4B7596", "#7FA886", "#C5DCE6", "#F4EBD9"],
        "lower": ["#5E7180", "#4B7596", "#D9CFC1"],
        "tex_pattern": [0, 0, 1, 1, 2],
    },
]


def _pick_band_hex(
    region: dict[str, Any],
    theme: dict[str, Any],
    theme_idx: int,
    assigned_hex: dict[int, str],
) -> str:
    """Choose a harmonious mood color from the region's vertical spatial band."""
    uv = region.get("centroid_uv", [0.5, 0.5])
    v = float(uv[1]) if len(uv) >= 2 else 0.5
    if v < 0.36:
        band = theme["upper"]
    elif v < 0.68:
        band = theme["middle"]
    else:
        band = theme["lower"]

    nbr_hexes = {
        assigned_hex[int(n)]
        for n in region.get("neighbors", [])
        if int(n) in assigned_hex
    }
    valid = [h for h in band if h not in nbr_hexes]
    pool = valid if valid else band
    rid = int(region["id"])
    return pool[(rid + theme_idx + int(region.get("target_palette_idx", 1))) % len(pool)]


def generate_house_seeds(
    canvas_id: str,
    regions: list[dict[str, Any]],
    schemas_dir: Path | None = None,
    base_ts_ms: int = 1_700_000_000_000,
) -> list[dict[str, Any]]:
    """Generate 5 distinct free_expression submission_state objects (<= 64 KB each)."""
    schema = load_schema("submission_state.schema.json", schemas_dir=schemas_dir)
    seeds: list[dict[str, Any]] = []

    for theme_idx, theme in enumerate(HOUSE_SEED_THEMES):
        tex_pattern: list[int] = theme["tex_pattern"]
        region_state: dict[str, dict[str, Any]] = {}
        assigned_hex: dict[int, str] = {}
        history: list[dict[str, Any]] = []

        for step_idx, region in enumerate(regions):
            rid = int(region["id"])
            hex_color = _pick_band_hex(region, theme, theme_idx, assigned_hex)
            assigned_hex[rid] = hex_color
            tex = tex_pattern[(rid + theme_idx) % len(tex_pattern)]
            ts = base_ts_ms + theme_idx * 100_000 + step_idx * 250

            region_state[str(rid)] = {
                "hex": hex_color,
                "tex": tex,
                "ts": ts,
            }
            history.append(
                {
                    "r": rid,
                    "hex": hex_color,
                    "tex": tex,
                    "t": ts,
                }
            )

        seed: dict[str, Any] = {
            "canvas_id": canvas_id,
            "mode": "free_expression",
            "updated_at_ms": base_ts_ms + theme_idx * 100_000 + len(regions) * 250,
            "region_state": region_state,
            "history": history,
        }

        # Ensure UTF-8 serialized size <= 65536 bytes; trim oldest history if needed.
        encoded = json.dumps(seed, separators=(",", ":"), ensure_ascii=False).encode(
            "utf-8"
        )
        if len(encoded) > MAX_SEED_BYTES:
            # Binary-search / step-trim history to fit strictly within 64 KB.
            while len(encoded) > MAX_SEED_BYTES and seed["history"]:
                drop = max(1, len(seed["history"]) // 4)
                seed["history"] = seed["history"][drop:]
                encoded = json.dumps(
                    seed, separators=(",", ":"), ensure_ascii=False
                ).encode("utf-8")

        if len(encoded) > MAX_SEED_BYTES:
            raise ValueError(
                f"Seed {theme_idx} for {canvas_id} exceeds {MAX_SEED_BYTES} bytes ({len(encoded)})"
            )

        jsonschema.validate(instance=seed, schema=schema)
        seeds.append(seed)

    return seeds
