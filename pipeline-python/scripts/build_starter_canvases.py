"""RETIRED, kept for reference: running it only prints why. Build the 3 illustrated starter canvases for Chalkin from pipeline-python/raw_art/."""

from __future__ import annotations

import json
import shutil
from pathlib import Path
from typing import Any

import cv2
import numpy as np
from PIL import Image

from pipeline.bundler import write_canvas_bundle
from pipeline.palette_assigner import (
    CURATED_FTUE_PALETTE,
    CURATED_STANDARD_PALETTE,
    assign_palette,
)
from pipeline.qa_gate import assert_qa_pass
from pipeline.seed_generator import generate_house_seeds
from pipeline.segmenter import segment_canvas

REPO_ROOT = Path(__file__).resolve().parents[2]
RAW_ART_DIR = REPO_ROOT / "pipeline-python" / "raw_art"
OUT_BASE = REPO_ROOT / "client-godot" / "assets" / "mock_canvases"
PACKS_BASE = REPO_ROOT / "client-godot" / "assets" / "packs"

CURATED_BRASS_OBSERVATORY_PALETTE: list[tuple[str, str]] = [
    ("#22324A", "Celestial Midnight"),
    ("#3A5174", "Deep Indigo"),
    ("#EFE6D2", "Starlight Ivory"),
    ("#D5A648", "Burnished Brass"),
    ("#E8C56E", "Antique Gold"),
    ("#5A8E88", "Verdigris Copper"),
    ("#6A84A4", "Slate Sky"),
    ("#DFD3BA", "Parchment Cream"),
    ("#B55347", "Compass Crimson"),
    ("#735372", "Nebula Plum"),
    ("#8C6942", "Aged Bronze"),
    ("#B9C4D1", "Lunar Silver"),
]

CURATED_LANTERN_ARCHIPELAGO_PALETTE: list[tuple[str, str]] = [
    ("#3A6E7A", "Twilight Teal"),
    ("#254759", "Deep Harbor"),
    ("#E9A84C", "Lantern Amber"),
    ("#D8725A", "Coral Glow"),
    ("#F3E8D4", "Moonlit Cream"),
    ("#8AB6B2", "Seafoam Mist"),
    ("#4C5E80", "Dusk Indigo"),
    ("#B95E45", "Terracotta Roof"),
    ("#D29651", "Warm Ochre"),
    ("#4E7358", "Pine Island"),
    ("#C64D45", "Vermilion Silk"),
    ("#CBD6D9", "Cloud Pearl"),
]


def _prep_image(src: Path, size: int, absorb_below_radius: float = 0.0) -> np.ndarray:
    img = Image.open(src).convert("RGBA").resize((size, size), Image.Resampling.LANCZOS)
    rgba = np.array(img)
    if absorb_below_radius > 0.0:
        # Clean tiny micro-slivers in raw line art into opaque ink so Tier 1 labels stay readable
        gray = cv2.cvtColor(rgba[..., :3], cv2.COLOR_RGB2GRAY)
        fillable = (gray >= 200).astype(np.uint8)
        num_labels, labels, stats, _ = cv2.connectedComponentsWithStats(fillable, connectivity=4)
        for cid in range(1, num_labels):
            bx = int(stats[cid, cv2.CC_STAT_LEFT])
            by = int(stats[cid, cv2.CC_STAT_TOP])
            bw = int(stats[cid, cv2.CC_STAT_WIDTH])
            bh = int(stats[cid, cv2.CC_STAT_HEIGHT])
            sub = (labels[by : by + bh, bx : bx + bw] == cid).astype(np.uint8)
            dist = cv2.distanceTransform(sub, cv2.DIST_L2, 5)
            if float(dist.max()) < absorb_below_radius:
                rgba[labels == cid] = (24, 21, 19, 255)
    return rgba


def _assign_ftue_semantic_palette(
    regions: list[dict[str, Any]], canvas_area: int
) -> list[dict[str, Any]]:
    """Assign semantic botanical colors for ftue_sunlit_fern (sky, sun, fern, terracotta pot)."""
    if not regions:
        return []
    # Largest region inside the arch is the sky hub.
    sky_hub_id = max(regions, key=lambda r: int(r["area_px"]))["id"]
    total_area = float(max(1, canvas_area))

    for r in regions:
        rid = int(r["id"])
        u, v = (float(r["centroid_uv"][0]), float(r["centroid_uv"][1]))
        area_frac = int(r["area_px"]) / total_area
        if rid == sky_hub_id:
            r["target_palette_idx"] = 1  # Morning Sky
        elif u < 0.46 and v < 0.42 and area_frac < 0.048:
            r["target_palette_idx"] = 3  # Sunlit Ochre (sun)
        elif v > 0.64:
            # Large outer shelf/border gets Sunlit Ochre; terracotta pot segments get Terracotta Clay.
            r["target_palette_idx"] = 3 if area_frac > 0.038 else 4
        elif 0.28 < u < 0.72 and 0.20 < v < 0.68:
            r["target_palette_idx"] = 2  # Botanical Fern (frond leaves)
        else:
            r["target_palette_idx"] = 4  # Terracotta Clay (outer arch border)

    used = {int(r["target_palette_idx"]) for r in regions}
    if len(used) < 4:
        raise RuntimeError(f"ftue_sunlit_fern semantic assignment missed swatches: {sorted(used)}")

    return [
        {"idx": idx, "hex": hex_code, "name": name, "is_mix": False}
        for idx, (hex_code, name) in enumerate(CURATED_FTUE_PALETTE, start=1)
    ]


def _assign_themed_semantic_palette(
    regions: list[dict[str, Any]],
    swatches: list[tuple[str, str]],
    bands: tuple[list[int], list[int], list[int]],
    mix_recipes: dict[int, list[int]] | None = None,
) -> list[dict[str, Any]]:
    """Assign a 12-color curated palette by vertical semantic bands with anti-collision."""
    ordered = sorted(
        regions,
        key=lambda r: (-len(r["neighbors"]), float(r["centroid_uv"][1]), int(r["id"])),
    )
    n_colors = len(swatches)
    usage: dict[int, int] = {c: 0 for c in range(1, n_colors + 1)}
    color_of: dict[int, int] = {}

    for r in ordered:
        rid = int(r["id"])
        v = float(r["centroid_uv"][1])
        if v < 0.36:
            band = bands[0]
        elif v < 0.68:
            band = bands[1]
        else:
            band = bands[2]

        nbr_colors = {color_of[int(n)] for n in r["neighbors"] if int(n) in color_of}
        band_valid = [c for c in band if c not in nbr_colors]
        if band_valid:
            chosen = min(band_valid, key=lambda c: (usage[c], band.index(c)))
        else:
            all_valid = [c for c in range(1, n_colors + 1) if c not in nbr_colors]
            pool = all_valid if all_valid else list(range(1, n_colors + 1))
            chosen = min(pool, key=lambda c: (usage[c], c))

        color_of[rid] = chosen
        usage[chosen] += 1

    for r in regions:
        r["target_palette_idx"] = color_of[int(r["id"])]

    palette: list[dict[str, Any]] = [
        {"idx": idx, "hex": hex_code, "name": name, "is_mix": False}
        for idx, (hex_code, name) in enumerate(swatches, start=1)
    ]
    if mix_recipes:
        for idx, recipe in mix_recipes.items():
            palette[idx - 1]["is_mix"] = True
            palette[idx - 1]["recipe"] = recipe
    return palette


def _assign_conservatory_semantic_palette(
    regions: list[dict[str, Any]], is_tier2: bool
) -> list[dict[str, Any]]:
    """Assign 12-color conservatory palette by vertical semantic bands with anti-collision."""
    recipes = {5: [3, 4], 7: [3, 6]} if is_tier2 else None
    return _assign_themed_semantic_palette(
        regions=regions,
        swatches=CURATED_STANDARD_PALETTE,
        bands=([1, 2, 3, 10, 11], [5, 6, 7, 2, 8, 12], [8, 9, 10, 11, 4, 2]),
        mix_recipes=recipes,
    )


def build_all() -> None:
    specs = [
        # Book I — The Glass Conservatory (10 canvases, easiest first)
        {
            "canvas_id": "ftue_sunlit_fern",
            "pack_id": "starter_conservatory",
            "pack_title": "The Glass Conservatory",
            "title": "Sunlit Fern Leaf",
            "difficulty_tier": 1,
            "is_ftue": True,
            "border_mode": "vignette",
            "size": 2048,
            "raw_file": "ftue_sunlit_fern.jpg",
            "absorb_below_radius": 0.0,
            "palette_theme": "conservatory",
        },
        {
            "canvas_id": "conservatory_teacup",
            "pack_id": "starter_conservatory",
            "pack_title": "The Glass Conservatory",
            "title": "Teacup & Camellia",
            "difficulty_tier": 1,
            "is_ftue": False,
            "border_mode": "full_bleed",
            "size": 2048,
            "raw_file": "teacup_camellia.png",
            "absorb_below_radius": 12.0,
            "palette_theme": "conservatory_easy",
        },
        {
            "canvas_id": "conservatory_terrarium",
            "pack_id": "starter_conservatory",
            "pack_title": "The Glass Conservatory",
            "title": "Hanging Terrarium",
            "difficulty_tier": 1,
            "is_ftue": False,
            "border_mode": "full_bleed",
            "size": 2048,
            "raw_file": "hanging_terrarium.png",
            "absorb_below_radius": 12.0,
            "palette_theme": "conservatory_easy",
        },
        {
            "canvas_id": "conservatory_robin",
            "pack_id": "starter_conservatory",
            "pack_title": "The Glass Conservatory",
            "title": "Garden Robin",
            "difficulty_tier": 1,
            "is_ftue": False,
            "border_mode": "full_bleed",
            "size": 2048,
            "raw_file": "garden_robin.jpg",
            "absorb_below_radius": 12.0,
            "palette_theme": "conservatory_easy",
        },
        {
            "canvas_id": "conservatory_watering_can",
            "pack_id": "starter_conservatory",
            "pack_title": "The Glass Conservatory",
            "title": "Watering Can & Tulips",
            "difficulty_tier": 1,
            "is_ftue": False,
            "border_mode": "full_bleed",
            "size": 2048,
            "raw_file": "watering_can_tulips.png",
            "absorb_below_radius": 12.0,
            "palette_theme": "conservatory_easy",
        },
        {
            "canvas_id": "conservatory_sleeping_cat",
            "pack_id": "starter_conservatory",
            "pack_title": "The Glass Conservatory",
            "title": "Sleeping Cat",
            "difficulty_tier": 1,
            "is_ftue": False,
            "border_mode": "vignette",
            "size": 2048,
            "raw_file": "sleeping_cat.png",
            "absorb_below_radius": 12.0,
            "palette_theme": "conservatory_easy",
        },
        {
            "canvas_id": "conservatory_lemons",
            "pack_id": "starter_conservatory",
            "pack_title": "The Glass Conservatory",
            "title": "Basket of Lemons",
            "difficulty_tier": 1,
            "is_ftue": False,
            "border_mode": "full_bleed",
            "size": 2048,
            "raw_file": "basket_of_lemons.png",
            "absorb_below_radius": 12.0,
            "palette_theme": "conservatory_easy",
        },
        {
            "canvas_id": "conservatory_butterfly",
            "pack_id": "starter_conservatory",
            "pack_title": "The Glass Conservatory",
            "title": "Butterfly & Sunflower",
            "difficulty_tier": 1,
            "is_ftue": False,
            "border_mode": "full_bleed",
            "size": 2048,
            "raw_file": "butterfly_sunflower.png",
            "absorb_below_radius": 12.0,
            "palette_theme": "conservatory_easy",
        },
        {
            "canvas_id": "demo_conservatory_60",
            "pack_id": "starter_conservatory",
            "pack_title": "The Glass Conservatory",
            "title": "Potting Bench",
            "difficulty_tier": 1,
            "is_ftue": False,
            "border_mode": "full_bleed",
            "size": 2048,
            "raw_file": "tier1_potting_bench.jpg",
            "absorb_below_radius": 16.4,
            "palette_theme": "conservatory",
        },
        {
            "canvas_id": "demo_conservatory_tier2_mix",
            "pack_id": "starter_conservatory",
            "pack_title": "The Glass Conservatory",
            "title": "Sunlit Fern Arch",
            "difficulty_tier": 2,
            "is_ftue": False,
            "border_mode": "full_bleed",
            "size": 2048,
            "raw_file": "tier2_fern_arch.jpg",
            "absorb_below_radius": 0.0,
            "palette_theme": "conservatory",
        },
        # Book II — The Brass Observatory (10 canvases, easiest first)
        {
            "canvas_id": "brass_saturn",
            "pack_id": "paid_brass_observatory",
            "pack_title": "The Brass Observatory",
            "title": "Ringed Saturn",
            "difficulty_tier": 1,
            "is_ftue": False,
            "border_mode": "full_bleed",
            "size": 2048,
            "raw_file": "ringed_saturn.png",
            "absorb_below_radius": 12.0,
            "palette_theme": "brass_easy",
        },
        {
            "canvas_id": "brass_owl_stars",
            "pack_id": "paid_brass_observatory",
            "pack_title": "The Brass Observatory",
            "title": "Night Owl & Stars",
            "difficulty_tier": 1,
            "is_ftue": False,
            "border_mode": "full_bleed",
            "size": 2048,
            "raw_file": "night_owl_stars.jpg",
            "absorb_below_radius": 12.0,
            "palette_theme": "brass_easy",
        },
        {
            "canvas_id": "brass_balloon",
            "pack_id": "paid_brass_observatory",
            "pack_title": "The Brass Observatory",
            "title": "Hot Air Balloon",
            "difficulty_tier": 1,
            "is_ftue": False,
            "border_mode": "full_bleed",
            "size": 2048,
            "raw_file": "hot_air_balloon.png",
            "absorb_below_radius": 12.0,
            "palette_theme": "brass_easy",
        },
        {
            "canvas_id": "brass_crescent_moon",
            "pack_id": "paid_brass_observatory",
            "pack_title": "The Brass Observatory",
            "title": "Crescent Moon & Star",
            "difficulty_tier": 1,
            "is_ftue": False,
            "border_mode": "full_bleed",
            "size": 2048,
            "raw_file": "crescent_moon_star.jpg",
            "absorb_below_radius": 12.0,
            "palette_theme": "brass_easy",
        },
        {
            "canvas_id": "brass_pocket_watch",
            "pack_id": "paid_brass_observatory",
            "pack_title": "The Brass Observatory",
            "title": "Antique Pocket Watch",
            "difficulty_tier": 1,
            "is_ftue": False,
            "border_mode": "vignette",
            "size": 2048,
            "raw_file": "antique_pocket_watch.png",
            "absorb_below_radius": 12.0,
            "palette_theme": "brass_easy",
        },
        {
            "canvas_id": "brass_hourglass",
            "pack_id": "paid_brass_observatory",
            "pack_title": "The Brass Observatory",
            "title": "Vintage Hourglass",
            "difficulty_tier": 1,
            "is_ftue": False,
            "border_mode": "full_bleed",
            "size": 2048,
            "raw_file": "vintage_hourglass.png",
            "absorb_below_radius": 12.0,
            "palette_theme": "brass_easy",
        },
        {
            "canvas_id": "brass_mountain_dome",
            "pack_id": "paid_brass_observatory",
            "pack_title": "The Brass Observatory",
            "title": "Moonlit Mountain Dome",
            "difficulty_tier": 1,
            "is_ftue": False,
            "border_mode": "vignette",
            "size": 2048,
            "raw_file": "moonlit_mountain_dome.png",
            "absorb_below_radius": 12.0,
            "palette_theme": "brass_easy",
        },
        {
            "canvas_id": "brass_sundial",
            "pack_id": "paid_brass_observatory",
            "pack_title": "The Brass Observatory",
            "title": "Pocket Sundial",
            "difficulty_tier": 1,
            "is_ftue": False,
            "border_mode": "full_bleed",
            "size": 2048,
            "raw_file": "pocket_sundial.jpg",
            "absorb_below_radius": 12.0,
            "palette_theme": "brass_easy",
        },
        {
            "canvas_id": "brass_telescope",
            "pack_id": "paid_brass_observatory",
            "pack_title": "The Brass Observatory",
            "title": "Brass Telescope",
            "difficulty_tier": 1,
            "is_ftue": False,
            "border_mode": "vignette",
            "size": 2048,
            "raw_file": "brass_telescope.jpg",
            "absorb_below_radius": 12.0,
            "palette_theme": "brass_easy",
        },
        {
            "canvas_id": "brass_pocket_astrolabe",
            "pack_id": "paid_brass_observatory",
            "pack_title": "The Brass Observatory",
            "title": "Pocket Astrolabe",
            "difficulty_tier": 2,
            "is_ftue": False,
            "border_mode": "full_bleed",
            "size": 2048,
            "raw_file": "pocket_astrolabe.jpg",
            "absorb_below_radius": 10.0,
            "palette_theme": "brass_observatory",
        },
        # Book III — The Lantern Archipelago (10 canvases, easiest first)
        {
            "canvas_id": "lantern_sailboat",
            "pack_id": "paid_lantern_archipelago",
            "pack_title": "The Lantern Archipelago",
            "title": "Paper Sailboat",
            "difficulty_tier": 1,
            "is_ftue": False,
            "border_mode": "full_bleed",
            "size": 2048,
            "raw_file": "paper_sailboat.jpg",
            "absorb_below_radius": 12.0,
            "palette_theme": "lantern_easy",
        },
        {
            "canvas_id": "lantern_seashell",
            "pack_id": "paid_lantern_archipelago",
            "pack_title": "The Lantern Archipelago",
            "title": "Seashell & Starfish",
            "difficulty_tier": 1,
            "is_ftue": False,
            "border_mode": "full_bleed",
            "size": 2048,
            "raw_file": "seashell_starfish.png",
            "absorb_below_radius": 12.0,
            "palette_theme": "lantern_easy",
        },
        {
            "canvas_id": "lantern_lighthouse",
            "pack_id": "paid_lantern_archipelago",
            "pack_title": "The Lantern Archipelago",
            "title": "Harbor Lighthouse",
            "difficulty_tier": 1,
            "is_ftue": False,
            "border_mode": "full_bleed",
            "size": 2048,
            "raw_file": "harbor_lighthouse.jpg",
            "absorb_below_radius": 12.0,
            "palette_theme": "lantern_easy",
        },
        {
            "canvas_id": "lantern_lotus",
            "pack_id": "paid_lantern_archipelago",
            "pack_title": "The Lantern Archipelago",
            "title": "Lantern & Lotus",
            "difficulty_tier": 1,
            "is_ftue": False,
            "border_mode": "full_bleed",
            "size": 2048,
            "raw_file": "lantern_lotus.jpg",
            "absorb_below_radius": 12.0,
            "palette_theme": "lantern_easy",
        },
        {
            "canvas_id": "lantern_crane",
            "pack_id": "paid_lantern_archipelago",
            "pack_title": "The Lantern Archipelago",
            "title": "Crane & Rising Sun",
            "difficulty_tier": 1,
            "is_ftue": False,
            "border_mode": "vignette",
            "size": 2048,
            "raw_file": "crane_rising_sun.png",
            "absorb_below_radius": 12.0,
            "palette_theme": "lantern_easy",
        },
        {
            "canvas_id": "lantern_turtle",
            "pack_id": "paid_lantern_archipelago",
            "pack_title": "The Lantern Archipelago",
            "title": "Sea Turtle & Waves",
            "difficulty_tier": 1,
            "is_ftue": False,
            "border_mode": "full_bleed",
            "size": 2048,
            "raw_file": "sea_turtle.png",
            "absorb_below_radius": 12.0,
            "palette_theme": "lantern_easy",
        },
        {
            "canvas_id": "lantern_teahouse",
            "pack_id": "paid_lantern_archipelago",
            "pack_title": "The Lantern Archipelago",
            "title": "Cozy Island Teahouse",
            "difficulty_tier": 1,
            "is_ftue": False,
            "border_mode": "vignette",
            "size": 2048,
            "raw_file": "island_teahouse.png",
            "absorb_below_radius": 12.0,
            "palette_theme": "lantern_easy",
        },
        {
            "canvas_id": "lantern_koi_lily",
            "pack_id": "paid_lantern_archipelago",
            "pack_title": "The Lantern Archipelago",
            "title": "Koi & Waterlily",
            "difficulty_tier": 1,
            "is_ftue": False,
            "border_mode": "full_bleed",
            "size": 2048,
            "raw_file": "koi_waterlily.jpg",
            "absorb_below_radius": 14.0,
            "palette_theme": "lantern_easy",
        },
        {
            "canvas_id": "lantern_bridge",
            "pack_id": "paid_lantern_archipelago",
            "pack_title": "The Lantern Archipelago",
            "title": "Wooden Bridge & Lanterns",
            "difficulty_tier": 1,
            "is_ftue": False,
            "border_mode": "vignette",
            "size": 2048,
            "raw_file": "wooden_bridge.png",
            "absorb_below_radius": 12.0,
            "palette_theme": "lantern_easy",
        },
        {
            "canvas_id": "lantern_paper_harbor",
            "pack_id": "paid_lantern_archipelago",
            "pack_title": "The Lantern Archipelago",
            "title": "Paper Boat Harbor",
            "difficulty_tier": 2,
            "is_ftue": False,
            "border_mode": "full_bleed",
            "size": 2048,
            "raw_file": "harbor_of_paper_boats.jpg",
            "absorb_below_radius": 14.0,
            "palette_theme": "lantern_archipelago",
        },
    ]

    pack_manifests: dict[str, dict[str, Any]] = {}

    for spec in specs:
        src = RAW_ART_DIR / spec["raw_file"]
        rgba = _prep_image(src, spec["size"], spec["absorb_below_radius"])
        seg = segment_canvas([rgba], border_mode=spec["border_mode"])
        theme = spec.get("palette_theme", "conservatory")
        if spec["is_ftue"]:
            palette = _assign_ftue_semantic_palette(seg.regions, seg.width * seg.height)
        elif theme == "conservatory_easy":
            palette = _assign_themed_semantic_palette(
                regions=seg.regions,
                swatches=CURATED_STANDARD_PALETTE[:7],
                bands=([1, 2, 3], [5, 6, 7, 2], [4, 2, 3, 5]),
                mix_recipes=None,
            )
        elif theme == "brass_easy":
            palette = _assign_themed_semantic_palette(
                regions=seg.regions,
                swatches=CURATED_BRASS_OBSERVATORY_PALETTE[:7],
                bands=([1, 2, 7], [4, 5, 3, 6], [1, 2, 3, 4]),
                mix_recipes=None,
            )
        elif theme == "lantern_easy":
            palette = _assign_themed_semantic_palette(
                regions=seg.regions,
                swatches=CURATED_LANTERN_ARCHIPELAGO_PALETTE[:7],
                bands=([7, 1, 5], [3, 4, 5, 6], [1, 2, 6, 3]),
                mix_recipes=None,
            )
        elif theme == "brass_observatory":
            palette = _assign_themed_semantic_palette(
                regions=seg.regions,
                swatches=CURATED_BRASS_OBSERVATORY_PALETTE,
                bands=([1, 2, 7, 10, 12], [4, 5, 6, 3, 9, 11], [1, 2, 8, 11, 4, 3]),
                mix_recipes=None,
            )
        elif theme == "lantern_archipelago":
            palette = _assign_themed_semantic_palette(
                regions=seg.regions,
                swatches=CURATED_LANTERN_ARCHIPELAGO_PALETTE,
                bands=([7, 1, 5, 12, 3], [3, 4, 8, 9, 10, 11], [1, 2, 6, 5, 3, 12]),
                mix_recipes=None,
            )
        else:
            palette = _assign_conservatory_semantic_palette(
                seg.regions, is_tier2=spec["difficulty_tier"] >= 2
            )

        pack_id = spec.get("pack_id", "starter_conservatory")
        meta: dict[str, Any] = {
            "canvas_id": spec["canvas_id"],
            "pack_id": pack_id,
            "title": spec["title"],
            "difficulty_tier": spec["difficulty_tier"],
            "is_ftue": spec["is_ftue"],
            "width": seg.width,
            "height": seg.height,
            "layer_count": seg.layer_count,
            "region_count": len(seg.regions),
            "palette": palette,
            "regions": seg.regions,
        }
        assert_qa_pass(seg=seg, meta=meta)
        seeds = generate_house_seeds(canvas_id=spec["canvas_id"], regions=seg.regions)
        if pack_id == "starter_conservatory":
            out_dir = OUT_BASE / spec["canvas_id"]
        else:
            out_dir = PACKS_BASE / pack_id / "canvases" / spec["canvas_id"]
        if out_dir.exists():
            shutil.rmtree(out_dir)
        write_canvas_bundle(canvas_dir=out_dir, seg=seg, meta=meta, seeds=seeds)

        manifest = pack_manifests.setdefault(
            pack_id,
            {
                "pack_id": pack_id,
                "title": spec.get("pack_title", pack_id),
                "version": 1,
                "canvases": [],
            },
        )
        manifest["canvases"].append(
            {
                "canvas_id": spec["canvas_id"],
                "title": spec["title"],
                "difficulty_tier": spec["difficulty_tier"],
                "is_ftue": spec["is_ftue"],
                "order_index": len(manifest["canvases"]),
                "thumb_path": "thumb.webp",
            }
        )

        print(
            f"Built {spec['canvas_id']}: {len(seg.regions)} regions, "
            f"{seg.width}x{seg.height}, {len(palette)} swatches -> {out_dir}"
        )

    for pack_id, manifest in pack_manifests.items():
        manifest_path = PACKS_BASE / pack_id / "pack_manifest.json"
        manifest_path.parent.mkdir(parents=True, exist_ok=True)
        manifest_path.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
        print(f"Wrote pack manifest -> {manifest_path}")


if __name__ == "__main__":
    raise SystemExit(
        "build_starter_canvases.py is retired and does nothing.\n"
        "The raw art it reads is no longer in the repo.\n"
        "New packs are built by build_world_packs.py; First Bloom by build_first_painting.py."
    )
