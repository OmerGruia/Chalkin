"""Build the 20 World store packs (see world_pack_specs.py) into client-godot/assets/packs/.

Usage: python pipeline-python/scripts/build_world_packs.py [--force] [pack_id ...]
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import cv2

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT.parent / "scripts"), str(ROOT / "scripts")]

from optimize_bundled_assets import downscale_thumb, minify_json, optimize_lineart_png  # noqa: E402
from pipeline.illustrated_pipeline import (  # noqa: E402
    PIPELINE_VERSION,
    IllustratedCanvasConfig,
    process_illustrated_canvas,
)
from world_pack_specs import TAN_PAPER_CANVASES, WORLD_PACKS  # noqa: E402

RAW_ROOT = ROOT / "raw_art"
PACKS_ROOT = ROOT.parent / "client-godot" / "assets" / "packs"

DIFFICULTY_PARAMS: dict[str, dict] = {
    "Breeze": dict(target_colors=18, min_region_area=340, min_inscribed_radius=7.2, max_regions=150),
    "Relaxing": dict(target_colors=22, min_region_area=320, min_inscribed_radius=7.0, max_regions=190),
    "Masterpiece": dict(target_colors=24, min_region_area=300, min_inscribed_radius=6.8, max_regions=210),
}


def build_canvas(pack: dict, row: tuple[str, str, str, str], order: int, force: bool) -> dict:
    cv2.setNumThreads(1)  # one process per core already
    slug, title, blurb, difficulty = row
    pack_id = pack["id"]
    canvas_id = f"{pack_id}_{slug}"
    subtitle = f"{blurb} · {difficulty}"
    out_dir = PACKS_ROOT / pack_id / "canvases" / canvas_id
    meta_path = out_dir / "meta.json"

    built = False
    if not force and meta_path.exists() and (out_dir / "art_color.webp").exists():
        old = json.loads(meta_path.read_text(encoding="utf-8"))
        built = (
            int(old.get("pipeline_version", 1)) >= PIPELINE_VERSION
            and (old["title"], old["subtitle"], old["difficulty"], old["category"])
            == (title, subtitle, difficulty, pack["category"])
        )
    if not built:
        cfg = IllustratedCanvasConfig(
            canvas_id=canvas_id,
            title=title,
            subtitle=subtitle,
            pack_id=pack_id,
            category=pack["category"],
            difficulty=difficulty,
            tan_paper_border=canvas_id in TAN_PAPER_CANVASES,
            **DIFFICULTY_PARAMS[difficulty],
        )
        process_illustrated_canvas(RAW_ROOT / pack_id / f"{canvas_id}.jpg", out_dir, cfg)
        downscale_thumb(out_dir / "thumb.webp")
        optimize_lineart_png(out_dir / "lineart.png")
        minify_json(meta_path)

    raw = meta_path.read_bytes()
    return {
        "canvas_id": canvas_id,
        "title": title,
        "subtitle": subtitle,
        "category": pack["category"],
        "difficulty": difficulty,
        "has_art_color": True,
        "tier": 1,
        "order_index": order,
        "region_count": int(json.loads(raw)["region_count"]),
        "thumb_path": f"canvases/{canvas_id}/thumb.webp",
        "meta_path": f"canvases/{canvas_id}/meta.json",
        "meta_sha256": hashlib.sha256(raw).hexdigest(),
    }


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("packs", nargs="*", help="pack ids to build (default: all)")
    ap.add_argument("--force", action="store_true", help="rebuild canvases that already exist")
    ap.add_argument("--jobs", type=int, default=max(1, (os.cpu_count() or 4) - 4))
    args = ap.parse_args()
    unknown = set(args.packs) - {p["id"] for p in WORLD_PACKS}
    if unknown:
        ap.error(f"unknown packs: {', '.join(sorted(unknown))}")
    packs = [p for p in WORLD_PACKS if not args.packs or p["id"] in args.packs]

    with ProcessPoolExecutor(max_workers=args.jobs) as pool:
        jobs = [
            (p, [pool.submit(build_canvas, p, row, i, args.force) for i, row in enumerate(p["canvases"])])
            for p in packs
        ]
        for pack, futures in jobs:
            canvases = [f.result() for f in futures]
            manifest_path = PACKS_ROOT / pack["id"] / "pack_manifest.json"
            if manifest_path.exists():  # the Grand Canvas comes from build_bosses.py
                old = json.loads(manifest_path.read_text(encoding="utf-8"))
                canvases += [c for c in old["canvases"] if c.get("is_boss")]
            manifest = {
                "pack_id": pack["id"],
                "title": pack["title"],
                "biome_theme": pack["biome_theme"],
                "version": 1,
                "is_free": False,
                "cover_thumb": canvases[0]["thumb_path"],
                "canvases": canvases,
            }
            manifest_path.write_text(
                json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
            )
            counts = [c["region_count"] for c in canvases]
            print(f"{pack['id']}: {len(canvases)} canvases, {min(counts)}-{max(counts)} regions", flush=True)


if __name__ == "__main__":
    main()
