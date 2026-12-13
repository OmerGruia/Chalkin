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
        "name": "Warm Sunset",
        "swatches": ["#E07A5F", "#F2CC8F", "#F8961E", "#F94144", "#3D405B"],
        "tex_pattern": [0, 1, 2, 0, 1],
    },
    {
        "name": "Coastal Cool",
        "swatches": ["#277DA1", "#00BBF9", "#81B29A", "#F4F1DE", "#577590"],
        "tex_pattern": [1, 2, 1, 0, 3],
    },
    {
        "name": "Botanical Sage",
        "swatches": ["#81B29A", "#43AA8B", "#F2CC8F", "#E07A5F", "#F4F1DE"],
        "tex_pattern": [2, 0, 2, 1, 0],
    },
    {
        "name": "Twilight Jewel",
        "swatches": ["#3D405B", "#9B5DE5", "#F15BB5", "#00F5D4", "#FEE440"],
        "tex_pattern": [3, 1, 3, 2, 0],
    },
    {
        "name": "Pastel Chalk",
        "swatches": ["#F4F1DE", "#C77DFF", "#F2CC8F", "#81B29A", "#00BBF9"],
        "tex_pattern": [0, 0, 1, 1, 2],
    },
]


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
        swatches: list[str] = theme["swatches"]
        tex_pattern: list[int] = theme["tex_pattern"]
        region_state: dict[str, dict[str, Any]] = {}
        history: list[dict[str, Any]] = []

        for step_idx, region in enumerate(regions):
            rid = int(region["id"])
            swatch_idx = (rid + theme_idx + int(region.get("target_palette_idx", 1))) % len(
                swatches
            )
            hex_color = swatches[swatch_idx]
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
