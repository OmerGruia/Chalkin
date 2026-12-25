"""Build the wide "Grand Canvas" painting of a paid pack and add it as the pack's last painting.

Usage: python pipeline-python/scripts/build_bosses.py [--check] [pack_id ...]   (default: every pack with raw art)

Raw art: raw_art/<pack_id>/<pack_id>_boss.(png|jpg|jpeg), 16:9, at least 2560x1440.
--check builds into a temporary folder and only prints the numbers.
Region ids are part of every player's save, so a shipped boss is only rebuilt with --force.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import sys
import tempfile
from collections import Counter
from concurrent.futures import ProcessPoolExecutor
from dataclasses import replace
from pathlib import Path

import cv2
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT.parent / "scripts"), str(ROOT / "scripts")]

from build_thumbs import build_thumb  # noqa: E402
from optimize_bundled_assets import keep_paid_art_raw, minify_json, optimize_lineart_png  # noqa: E402
from pipeline.illustrated_pipeline import IllustratedCanvasConfig, process_illustrated_canvas  # noqa: E402

RAW_ROOT = ROOT / "raw_art"
CLIENT = ROOT.parent / "client-godot"
PACKS_ROOT = CLIENT / "assets" / "packs"
GAME_STATE = CLIENT / "autoload" / "game_state.gd"

SIZE = (2560, 1440)
PARTS = (500, 1000)
MAX_SHARE = 0.20  # one shape over a fifth of the picture is an empty area
PARAMS = dict(target_colors=32, min_region_area=450, min_inscribed_radius=8.0, max_regions=PARTS[1])
FINER = dict(PARAMS, min_region_area=380, min_inscribed_radius=7.5)  # for a calm picture with too few parts

# pack id: (title, what is in it)
BOSSES: dict[str, tuple[str, str]] = {
    "pack_hollow_creek": ("The Harvest Festival", "Market stalls & acorn lanterns"),
    "pack_botanical_gardens": ("The Great Walled Garden", "Glass conservatory & koi canal"),
    "pack_cozy_retreats": ("The Lakeside Inn", "Every cozy room at once"),
    "pack_wild_wander": ("The Watering Hole", "Snow, forest & savanna meet"),
    "pack_starlight_reverie": ("The Moonlit City", "Sky whale & paper butterflies"),
    "pack_pets": ("The Pet Parlor", "Bubble baths & happy chaos"),
    "pack_marine": ("The Great Reef", "From shallow coral to the deep"),
    "pack_fantasy": ("The Floating Harbor", "Airships & a sleeping dragon"),
    "pack_clockwork": ("Inside the Clock Tower", "Giant gears & a half-built airship"),
    "pack_desert_modern": ("The Golden Hour Estate", "Glass walls & red mesas"),
    "pack_winter_wonder": ("Holiday Square", "Ice rink & market stalls"),
    "pack_twilight_academia": ("The Scholars' Cliff", "Observatory & lantern canal"),
    "pack_sunlit_hilltowns": ("Market Day", "Tiled roofs & lemon terraces"),
    "pack_grand_alpine_hotel": ("The Whole Hotel", "Lobby, spa & two funiculars"),
    "pack_cloudbound_isles": ("The Sky Archipelago", "Cloud train & rope bridges"),
    "pack_coral_kingdom": ("The Royal Tea Party", "Shell table & seahorse carriages"),
    "pack_starlight_express": ("Grand Star Station", "Crescent roof & paper moons"),
    "pack_apollo_splashdown": ("Launch Morning", "Rocket, gantry & recovery ship"),
    "pack_abyssal_dome": ("The Seafloor Base", "Linked domes & yellow submarines"),
    "pack_sand_sarcophagus": ("The Great Dig", "Colossus, tents & survey balloon"),
    "pack_concrete_ivy": ("The Green City", "Ivy towers & lily-pad station"),
    "pack_sunbridge_terraces": ("The River City", "Terraced farms & sky trams"),
    "pack_canyon_trestle": ("The Steam Train Arrives", "Frontier town & tall trestle"),
    "pack_backlot_mirage": ("The Whole Backlot", "Venice, rain & an ice ballroom"),
    "pack_marble_trireme": ("The Harbor at Midday", "Temples, triremes & market"),
    "pack_bastion_sail": ("The Fortified Harbor", "Tall ships & stone fort"),
    "pack_rivet_span": ("The Great Crossing", "Steel bridge, dam & cranes"),
    "pack_icebreaker_aurora": ("Station Under the Aurora", "Icebreaker, sled dogs & huts"),
    "pack_funnel_promenade": ("The Grand Liner", "Every deck from bridge to engine"),
    "pack_terrazzo_palm": ("The Seaside Resort", "Arches, pools & spiral stairs"),
    "pack_indigo_tide": ("The Lantern Bay", "Patterned waves & cliff pagoda"),
    "pack_canvas_calliope": ("The Circus Arrives", "Striped tents & carousel"),
    "pack_neon_noir": ("The Midnight Block", "Speakeasy, theater & subway"),
    "pack_riviera_grand_prix": ("The Hillside Race", "Hairpin, yachts & balconies"),
    "pack_propeller_harbor": ("The Flying Boat Harbor", "Hangars, docks & biplanes"),
    "pack_surf_starburst": ("Summer on the Pier", "Rides, surf shop & diner"),
}


def raw_art(pack_id: str) -> Path | None:
    for ext in ("png", "jpg", "jpeg"):
        p = RAW_ROOT / pack_id / f"{pack_id}_boss.{ext}"
        if p.is_file():
            return p
    return None


def problems(raw_size: tuple[int, int], meta: dict) -> list[str]:
    """Why this picture cannot be a boss; empty when it is fine."""
    out: list[str] = []
    w, h = raw_size
    if abs(w / h - 16 / 9) > 0.03:
        out.append(f"not 16:9 ({w}x{h})")
    if w < SIZE[0]:
        out.append(f"too small ({w}x{h}, needs {SIZE[0]}x{SIZE[1]})")
    regions = meta["regions"]
    if not PARTS[0] <= len(regions) <= PARTS[1]:
        out.append(f"{len(regions)} parts, needs {PARTS[0]}-{PARTS[1]}")
    share = max(r["area_px"] for r in regions) / (meta["width"] * meta["height"])
    if share > MAX_SHARE:
        out.append(f"one shape covers {share:.0%} of the picture")
    return out


def build(pack_id: str, check: bool) -> tuple[str, dict | None, str]:
    """(pack id, manifest entry or None, one line about it)"""
    cv2.setNumThreads(1)  # one process per core already
    src = raw_art(pack_id)
    assert src is not None
    with Image.open(src) as im:
        raw_size = im.size
    pack_dir = PACKS_ROOT / pack_id
    manifest = json.loads((pack_dir / "pack_manifest.json").read_text(encoding="utf-8"))
    others = [c for c in manifest["canvases"] if not c.get("is_boss")]
    title, blurb = BOSSES[pack_id]
    canvas_id = f"{pack_id}_boss"
    cfg = IllustratedCanvasConfig(
        canvas_id=canvas_id,
        title=title,
        subtitle=f"{blurb} · Masterpiece",
        pack_id=pack_id,
        category=Counter(c["category"] for c in others).most_common(1)[0][0],
        difficulty="Masterpiece",
        target_width=SIZE[0],
        target_height=SIZE[1],
    )
    with tempfile.TemporaryDirectory() as td:
        out_dir = Path(td) / canvas_id
        meta_path = out_dir / "meta.json"
        for params in (PARAMS, FINER):
            process_illustrated_canvas(src, out_dir, replace(cfg, **params))
            meta = json.loads(meta_path.read_text(encoding="utf-8"))
            if meta["region_count"] >= PARTS[0]:
                break
        bad = problems(raw_size, meta)
        note = f"{meta['region_count']} parts, {len(meta['palette'])} colors"
        if bad:
            return pack_id, None, f"{note}. NOT USED: {'; '.join(bad)}"
        if check:
            return pack_id, None, f"{note}. Fine"
        meta["is_boss"] = True
        meta_path.write_text(json.dumps(meta, ensure_ascii=False), encoding="utf-8")
        minify_json(meta_path)
        optimize_lineart_png(out_dir / "lineart.png")
        build_thumb(out_dir / "art_color.webp")
        final = pack_dir / "canvases" / canvas_id
        final.mkdir(parents=True, exist_ok=True)
        for f in out_dir.iterdir():
            (final / f.name).write_bytes(f.read_bytes())
    raw = (final / "meta.json").read_bytes()
    entry = {
        "canvas_id": canvas_id,
        "title": title,
        "subtitle": cfg.subtitle,
        "category": cfg.category,
        "difficulty": cfg.difficulty,
        "has_art_color": True,
        "is_boss": True,
        "tier": 1,
        "order_index": len(others),
        "region_count": meta["region_count"],
        "thumb_path": f"canvases/{canvas_id}/thumb.webp",
        "meta_path": f"canvases/{canvas_id}/meta.json",
        "meta_sha256": hashlib.sha256(raw).hexdigest(),
    }
    manifest["canvases"] = others + [entry]
    (pack_dir / "pack_manifest.json").write_text(
        json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
    )
    return pack_id, entry, note


def set_shop_count(gd: str, pack_id: str, count: int) -> str:
    """The pack's typed count and the number its Shop subtitle starts with."""
    start = gd.index(f'"id": "{pack_id}"')
    end = gd.index("\n\t}", start)
    block = gd[start:end]
    block = re.sub(r'("subtitle": ")\d+ ', rf"\g<1>{count} ", block)
    block = re.sub(r'("expected_count": )\d+', rf"\g<1>{count}", block)
    return gd[:start] + block + gd[end:]


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("packs", nargs="*")
    ap.add_argument("--check", action="store_true", help="only print the numbers")
    ap.add_argument("--force", action="store_true", help="rebuild bosses that already exist")
    ap.add_argument("--jobs", type=int, default=4)
    args = ap.parse_args()
    unknown = set(args.packs) - set(BOSSES)
    if unknown:
        ap.error(f"unknown packs: {', '.join(sorted(unknown))}")
    todo = []
    for pack_id in args.packs or BOSSES:
        if raw_art(pack_id) is None:
            if args.packs:
                ap.error(f"no raw art for {pack_id}")
            continue
        done = (PACKS_ROOT / pack_id / "canvases" / f"{pack_id}_boss" / "meta.json").exists()
        if done and not (args.force or args.check):
            print(f"{pack_id}: already built")
            continue
        todo.append(pack_id)
    failed = False
    with ProcessPoolExecutor(max_workers=args.jobs) as pool:
        for pack_id, entry, note in pool.map(build, todo, [args.check] * len(todo)):
            print(f"{pack_id}: {note}", flush=True)
            failed = failed or "NOT USED" in note
            if entry is not None:
                gd = GAME_STATE.read_text(encoding="utf-8")
                GAME_STATE.write_text(set_shop_count(gd, pack_id, entry["order_index"] + 1), encoding="utf-8")
    keep_paid_art_raw()
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
