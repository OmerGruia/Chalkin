"""Palette assignment via FTUE contiguous clustering and standard graph coloring."""

from __future__ import annotations

from collections import deque
import math
from typing import Any

CURATED_STANDARD_PALETTE: list[tuple[str, str]] = [
    ("#C5DCE6", "Morning Sky"),
    ("#F4EBD9", "Warm Cream"),
    ("#E9B949", "Sunlit Ochre"),
    ("#4B7596", "Ceramic Cobalt"),
    ("#7FA886", "Sage Leaf"),
    ("#3D6B4F", "Deep Fern"),
    ("#9EB36B", "Moss Olive"),
    ("#D47255", "Terracotta"),
    ("#A8543A", "Burnt Sienna"),
    ("#D9CFC1", "Limestone"),
    ("#5E7180", "Slate Arch"),
    ("#DF9A8B", "Blush Petal"),
]

CURATED_FTUE_PALETTE: list[tuple[str, str]] = [
    ("#C5DCE6", "Morning Sky"),
    ("#4E855F", "Botanical Fern"),
    ("#E9B949", "Sunlit Ochre"),
    ("#D47255", "Terracotta Clay"),
]


def _assign_ftue_clusters(regions: list[dict[str, Any]], k_swatches: int) -> None:
    """Assign 3-5 curated swatches in balanced contiguous multi-region clusters."""
    if not regions:
        return

    by_id = {r["id"]: r for r in regions}
    # Order regions spatially (top-to-bottom, left-to-right) when centroid_uv is available.
    ordered = sorted(
        regions,
        key=lambda r: (
            float(r.get("centroid_uv", [0.5, 0.5])[1]),
            float(r.get("centroid_uv", [0.5, 0.5])[0]),
            int(r["id"]),
        ),
    )
    all_ids = [r["id"] for r in ordered]
    n_regions = len(all_ids)
    k_swatches = max(3, min(5, k_swatches, n_regions))

    soft_cap = max(1, math.ceil(n_regions / k_swatches))
    hard_cap = max(soft_cap, int(math.floor(n_regions * 0.45))) if n_regions >= 4 else n_regions

    # Pick well-spaced seed regions across the spatially ordered list.
    step = max(1, n_regions // k_swatches)
    seeds = [all_ids[min(i * step, n_regions - 1)] for i in range(k_swatches)]

    assigned: dict[int, int] = {}
    counts: dict[int, int] = {s: 0 for s in range(1, k_swatches + 1)}
    queues: dict[int, deque[int]] = {s: deque() for s in range(1, k_swatches + 1)}

    for swatch_idx, seed_id in enumerate(seeds, start=1):
        if seed_id not in assigned:
            assigned[seed_id] = swatch_idx
            counts[swatch_idx] += 1
            queues[swatch_idx].append(seed_id)

    # Round-robin BFS expansion capped at soft_cap per swatch so no hub swallows the canvas.
    progressed = True
    while progressed:
        progressed = False
        for swatch_idx in range(1, k_swatches + 1):
            if counts[swatch_idx] >= soft_cap:
                continue
            q = queues[swatch_idx]
            while q and counts[swatch_idx] < soft_cap:
                rid = q.popleft()
                for nbr in by_id[rid]["neighbors"]:
                    if nbr not in assigned and nbr in by_id:
                        assigned[nbr] = swatch_idx
                        counts[swatch_idx] += 1
                        queues[swatch_idx].append(nbr)
                        progressed = True
                        if counts[swatch_idx] >= soft_cap:
                            break
                if counts[swatch_idx] >= soft_cap:
                    break

    # Assign any remaining regions to the least-used swatch (preferring neighbor under hard_cap).
    for rid in all_ids:
        if rid in assigned:
            continue
        nbr_swatches = {
            assigned[nbr]
            for nbr in by_id[rid]["neighbors"]
            if nbr in assigned and counts[assigned[nbr]] < hard_cap
        }
        if nbr_swatches:
            chosen = min(nbr_swatches, key=lambda s: (counts[s], s))
        else:
            under_cap = [s for s in range(1, k_swatches + 1) if counts[s] < hard_cap]
            pool = under_cap if under_cap else list(range(1, k_swatches + 1))
            chosen = min(pool, key=lambda s: (counts[s], s))
        assigned[rid] = chosen
        counts[chosen] += 1

    for r in regions:
        r["target_palette_idx"] = assigned[r["id"]]


def _assign_graph_coloring(
    regions: list[dict[str, Any]], palette_size: int
) -> int:
    """Balanced greedy graph coloring using 1..target_colors indices so swatches stay active."""
    if not regions:
        return 0
    by_id = {r["id"]: r for r in regions}
    # Sort descending by degree for tighter coloring.
    ordered_ids = sorted(
        by_id.keys(), key=lambda rid: len(by_id[rid]["neighbors"]), reverse=True
    )

    target_colors = min(palette_size, max(4, min(12, len(regions))))
    usage_counts: dict[int, int] = {c: 0 for c in range(1, palette_size + 1)}
    color_of: dict[int, int] = {}
    max_color_used = 1

    for rid in ordered_ids:
        used_neighbor_colors = {
            color_of[nbr] for nbr in by_id[rid]["neighbors"] if nbr in color_of
        }
        # Pick the least-used valid color within 1..target_colors first (spreads swatches evenly).
        valid_target = [
            c for c in range(1, target_colors + 1) if c not in used_neighbor_colors
        ]
        if valid_target:
            chosen = min(valid_target, key=lambda c: (usage_counts[c], c))
        else:
            valid_extra = [
                c
                for c in range(target_colors + 1, palette_size + 1)
                if c not in used_neighbor_colors
            ]
            if valid_extra:
                chosen = valid_extra[0]
            else:
                chosen = min(range(1, palette_size + 1), key=lambda c: (usage_counts[c], c))
        color_of[rid] = chosen
        usage_counts[chosen] += 1
        if chosen > max_color_used:
            max_color_used = chosen

    for r in regions:
        r["target_palette_idx"] = color_of[r["id"]]

    return max_color_used


def assign_palette(
    regions: list[dict[str, Any]],
    is_ftue: bool,
    palette_override: list[tuple[str, str]] | None = None,
) -> list[dict[str, Any]]:
    """Assign target_palette_idx on regions and return 1-indexed palette metadata."""
    if is_ftue:
        source_palette = list(palette_override) if palette_override else list(CURATED_FTUE_PALETTE)
        # Pad with unique fallback swatches if a short override (<3) was supplied.
        if len(source_palette) < 3:
            existing_hexes = {h.upper() for h, _ in source_palette}
            for hex_code, name in CURATED_FTUE_PALETTE:
                if hex_code.upper() not in existing_hexes:
                    source_palette.append((hex_code, name))
                    existing_hexes.add(hex_code.upper())
                if len(source_palette) >= 3:
                    break
        k_swatches = max(3, min(5, len(source_palette)))
        _assign_ftue_clusters(regions, k_swatches)
        used_indices = sorted({r["target_palette_idx"] for r in regions})
        max_idx = max(used_indices, default=k_swatches)
        return [
            {
                "idx": idx,
                "hex": source_palette[idx - 1][0],
                "name": source_palette[idx - 1][1],
                "is_mix": False,
            }
            for idx in range(1, max_idx + 1)
        ]

    source_palette = palette_override or CURATED_STANDARD_PALETTE
    max_used = _assign_graph_coloring(regions, len(source_palette))
    palette_count = max(1, max_used)
    return [
        {
            "idx": idx,
            "hex": source_palette[idx - 1][0],
            "name": source_palette[idx - 1][1],
            "is_mix": False,
        }
        for idx in range(1, palette_count + 1)
    ]
