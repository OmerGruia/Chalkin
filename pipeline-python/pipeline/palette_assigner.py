"""Palette assignment via FTUE contiguous clustering and standard graph coloring."""

from __future__ import annotations

from collections import deque
from typing import Any

CURATED_STANDARD_PALETTE: list[tuple[str, str]] = [
    ("#E07A5F", "Terracotta"),
    ("#3D405B", "Slate Indigo"),
    ("#81B29A", "Sage Meadow"),
    ("#F2CC8F", "Warm Ochre"),
    ("#F4F1DE", "Chalk Cream"),
    ("#9B5DE5", "Violet Chalk"),
    ("#00BBF9", "Sky Cerulean"),
    ("#00F5D4", "Seafoam Mint"),
    ("#F15BB5", "Wild Rose"),
    ("#FEE440", "Sunburst"),
    ("#577590", "Harbor Blue"),
    ("#43AA8B", "Pine Verdigris"),
    ("#F8961E", "Marigold"),
    ("#F94144", "Poppy Red"),
    ("#277DA1", "Deep Teal"),
    ("#C77DFF", "Lavender Mist"),
]

CURATED_FTUE_PALETTE: list[tuple[str, str]] = [
    ("#E07A5F", "Terracotta"),
    ("#81B29A", "Sage Meadow"),
    ("#F2CC8F", "Warm Ochre"),
    ("#577590", "Harbor Blue"),
]


def _assign_ftue_clusters(regions: list[dict[str, Any]], k_swatches: int) -> None:
    """Assign 3-5 curated swatches in contiguous multi-region clusters via BFS."""
    if not regions:
        return

    by_id = {r["id"]: r for r in regions}
    all_ids = [r["id"] for r in regions]
    k_swatches = max(3, min(5, k_swatches, len(all_ids)))

    # Pick well-spaced seed regions across the region list.
    step = max(1, len(all_ids) // k_swatches)
    seeds = [all_ids[min(i * step, len(all_ids) - 1)] for i in range(k_swatches)]

    # Multi-source BFS so each swatch forms a contiguous cluster.
    assigned: dict[int, int] = {}
    queue: deque[tuple[int, int]] = deque()
    for swatch_idx, seed_id in enumerate(seeds, start=1):
        if seed_id not in assigned:
            assigned[seed_id] = swatch_idx
            queue.append((seed_id, swatch_idx))

    while queue:
        rid, swatch_idx = queue.popleft()
        for nbr in by_id[rid]["neighbors"]:
            if nbr not in assigned and nbr in by_id:
                assigned[nbr] = swatch_idx
                queue.append((nbr, swatch_idx))

    # Handle any disconnected components by BFS-clustering each component to one swatch.
    comp_idx = 0
    for rid in all_ids:
        if rid not in assigned:
            swatch_idx = (comp_idx % k_swatches) + 1
            comp_idx += 1
            comp_q: deque[int] = deque([rid])
            assigned[rid] = swatch_idx
            while comp_q:
                curr = comp_q.popleft()
                for nbr in by_id[curr]["neighbors"]:
                    if nbr not in assigned and nbr in by_id:
                        assigned[nbr] = swatch_idx
                        comp_q.append(nbr)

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
