#!/usr/bin/env python3
"""Rebuild palette and region colors of shipped canvases from their own artwork.

Region shapes, ids, seeds and line art stay untouched, so saved paintings keep their
progress (the game re-colors filled regions when only the palette changed).
A canvas whose colors would end up further from its artwork is left as it is.

  python scripts/recolor_canvases.py            # report only
  python scripts/recolor_canvases.py --write    # update meta.json files
"""

from __future__ import annotations

import argparse
import json
import os
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from pipeline.color_engine import (  # noqa: E402
    build_palette_entries,
    ciede2000,
    ciede2000_matrix,
    cluster_palette_oklab,
    rgb_to_lab_f32,
)
from pipeline.illustrated_pipeline import _sample_region_colors, extract_edge_and_ink  # noqa: E402
from pipeline.segmenter import decode_id_map_rgba  # noqa: E402

PACKS = ROOT.parent / "client-godot" / "assets" / "packs"
TARGET_COLORS = {"Breeze": 18, "Relaxing": 22, "Masterpiece": 24}


def _hex_rgb(value: str) -> list[int]:
    return [int(value[i : i + 2], 16) for i in (1, 3, 5)]


def _region_error(reg_rgb: np.ndarray, palette: list[dict], target_idx: list[int]) -> np.ndarray:
    by_idx = {int(p["idx"]): _hex_rgb(str(p["hex"])) for p in palette}
    fill = np.array([by_idx[i] for i in target_idx], dtype=np.float32)
    return ciede2000(rgb_to_lab_f32(reg_rgb), rgb_to_lab_f32(fill))


def recolor(meta_path: Path, write: bool) -> dict | None:
    cv2.setNumThreads(1)
    canvas = meta_path.parent
    art_path = canvas / "art_color.webp"
    if not art_path.exists():
        return None
    meta = json.loads(meta_path.read_text(encoding="utf-8"))
    id_map = decode_id_map_rgba(np.array(Image.open(canvas / "id_map.png").convert("RGBA")))
    art = np.array(Image.open(art_path).convert("RGB"))
    if art.shape[:2] != id_map.shape:
        raise ValueError(f"{canvas.name}: art and id_map sizes differ")

    _, _, clean_ink = extract_edge_and_ink(art)
    ids, reg_rgb, areas = _sample_region_colors(id_map.astype(np.int32), art, clean_ink=clean_ink)
    regions = {int(r["id"]): r for r in meta["regions"]}
    if set(ids) != set(regions):
        raise ValueError(f"{canvas.name}: id_map and meta regions differ")

    before = _region_error(reg_rgb, meta["palette"], [regions[i]["target_palette_idx"] for i in ids])
    n_before = len(meta["palette"])
    centers_rgb, _, _, assign = cluster_palette_oklab(
        reg_rgb, areas, target_colors=TARGET_COLORS[meta["difficulty"]]
    )
    meta["palette"] = build_palette_entries(centers_rgb)
    for rid, swatch in zip(ids, assign):
        regions[rid]["target_palette_idx"] = int(swatch) + 1
    after = _region_error(reg_rgb, meta["palette"], [regions[i]["target_palette_idx"] for i in ids])

    labs = rgb_to_lab_f32(np.array([_hex_rgb(p["hex"]) for p in meta["palette"]], dtype=np.float32))
    gaps = ciede2000_matrix(labs, labs)
    np.fill_diagonal(gaps, np.inf)
    share = areas / areas.sum()
    improved = float(after @ share) < float(before @ share)
    if write and improved:
        meta_path.write_text(
            json.dumps(meta, separators=(",", ":"), ensure_ascii=False), encoding="utf-8"
        )
    return {
        "improved": improved,
        "canvas": canvas.name,
        "mean": (float(before @ share), float(after @ share)),
        "off": (float(share[before > 8].sum()), float(share[after > 8].sum())),
        "max": (float(before.max()), float(after.max())),
        "colors": (n_before, len(meta["palette"])),
        "min_gap": float(gaps.min()),
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--write", action="store_true", help="update meta.json files")
    parser.add_argument("--only", nargs="*", help="canvas ids (default: all)")
    args = parser.parse_args()

    metas = [
        p
        for p in sorted(PACKS.glob("*/canvases/*/meta.json"))
        if not args.only or p.parent.name in args.only
    ]
    with ProcessPoolExecutor(max(1, (os.cpu_count() or 2) - 2)) as pool:
        rows = [r for r in pool.map(recolor, metas, [args.write] * len(metas)) if r]

    print("canvas: color error (mean dE00) | area visibly off (dE00 > 8) | worst shape | colors | closest swatches")
    for r in sorted(rows, key=lambda r: -r["mean"][1]):
        print(
            f"{r['canvas']}: {r['mean'][0]:.1f}->{r['mean'][1]:.1f} | {r['off'][0]:.0%}->{r['off'][1]:.0%} | "
            f"{r['max'][0]:.0f}->{r['max'][1]:.0f} | {r['colors'][0]}->{r['colors'][1]} | {r['min_gap']:.1f}"
        )
    for key in ("mean", "off", "max", "colors"):
        b, a = np.mean([r[key] for r in rows], axis=0)
        print(f"average {key}: {b:.3f} -> {a:.3f}")
    kept = [r["canvas"] for r in rows if not r["improved"]]
    print(f"{len(rows)} canvases checked, {len(rows) - len(kept)} {'written' if args.write else 'would improve'}")
    print(f"kept as they are: {', '.join(kept) or 'none'}")


if __name__ == "__main__":
    main()
