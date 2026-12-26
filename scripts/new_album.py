#!/usr/bin/env python3
"""Build a new album, and later release it.

    pipeline-python/.venv/bin/python scripts/new_album.py pack_pocket_dragons
    pipeline-python/.venv/bin/python scripts/new_album.py pack_pocket_dragons --release 2027-01-15

Building reads pipeline-python/albums/<id>.json and raw_art/<id>/<id>_<name>.jpg (the Grand
Canvas is <id>_boss), and adds the album to client-godot/assets/albums_unreleased.json.
Unreleased albums are only in installs made with Xcode's Run. An App Store archive leaves them out.

--release sets the date, moves the album to albums.json, adds the StoreKit product and the App Store listing row, updates the
pack and painting counts in both, and raises the app version. Commit before running it.
"""

from __future__ import annotations

import argparse
import datetime
import json
import re
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PIPE = ROOT / "pipeline-python"
CLIENT = ROOT / "client-godot"
CATALOG = CLIENT / "assets" / "albums.json"
UNRELEASED = CLIENT / "assets" / "albums_unreleased.json"
PRESET = CLIENT / "export_presets.cfg"
PACKS = CLIENT / "assets" / "packs"
SPECS = PIPE / "albums"


def read(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def catalog() -> list[dict]:
    return read(CATALOG) + read(UNRELEASED)


def save_catalog(albums: list[dict]) -> None:
    """Each album goes to its list, and the export leaves the unreleased ones out."""
    for path, dated in ((CATALOG, True), (UNRELEASED, False)):
        mine = [a for a in albums if bool(a["released_on"]) == dated]
        path.write_text(json.dumps(mine, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    preset = PRESET.read_text(encoding="utf-8")
    line = re.search(r'^exclude_filter="(.*)"$', preset, flags=re.M)
    ids = {a["id"] for a in albums}
    kept = [f for f in line.group(1).split(",") if f.removeprefix("assets/packs/").removesuffix("/*") not in ids]
    drafts = [f"assets/packs/{a['id']}/*" for a in albums if not a["released_on"]]
    new = f'exclude_filter="{",".join(kept[:1] + drafts + kept[1:])}"'
    PRESET.write_text(preset[: line.start()] + new + preset[line.end() :], encoding="utf-8")


def swap(text: str, pattern: str, new: str, where: str) -> str:
    out, n = re.subn(pattern, new, text)
    if n == 0:
        raise SystemExit(f"{where}: nothing matches {pattern}")
    return out


def build(spec: dict, force: bool) -> None:
    sys.path[:0] = [str(PIPE), str(PIPE / "scripts"), str(ROOT / "scripts")]
    import apply_difficulty_labels
    import build_bosses
    from build_thumbs import build_thumb
    from build_world_packs import build_canvas
    from crop_art_border import border_box
    from optimize_bundled_assets import keep_paid_art_raw
    from PIL import Image

    pid = spec["id"]
    art = [PIPE / "raw_art" / pid / f"{pid}_{c[0]}.jpg" for c in spec["canvases"]]
    boss_art = build_bosses.raw_art(pid)
    missing = [p.name for p in art if not p.is_file()] + ([] if boss_art else [f"{pid}_boss"])
    if missing:
        raise SystemExit(f"Missing raw art: {', '.join(missing)}")
    for p in [*art, boss_art]:
        with Image.open(p) as im:
            if border_box(im):
                raise SystemExit(f"{p.name} has a white border: run pipeline-python/scripts/crop_art_border.py on it")
            if p in art and (abs(im.width / im.height - 3 / 4) > 0.01 or im.width < 1200):
                raise SystemExit(f"{p.name} is {im.width}x{im.height}: needs 3:4, at least 1200x1600")

    manifest_path = PACKS / pid / "pack_manifest.json"
    if manifest_path.is_file() and not force:
        raise SystemExit(f"{pid} is already built. Shape ids are part of every save: use --force only before release")
    if any(a["id"] == pid and a["released_on"] for a in catalog()):
        raise SystemExit(f"{pid} is released: rebuilding it would break players' saves")

    # The label is only right once the shapes are counted, below.
    rows = [(*c, "Masterpiece") for c in spec["canvases"]]
    with ProcessPoolExecutor(4) as pool:
        n = len(rows)
        entries = list(pool.map(build_canvas, [spec] * n, rows, range(n), [True] * n))
    manifest = {
        "pack_id": pid,
        "title": spec["title"],
        "biome_theme": spec["biome_theme"],
        "version": 1,
        "is_free": False,
        "cover_thumb": entries[0]["thumb_path"],
        "canvases": entries,
    }
    manifest_path.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    for e in entries:
        build_thumb(PACKS / pid / "canvases" / e["canvas_id"] / "art_color.webp")
    build_bosses.BOSSES[pid] = tuple(spec["boss"])
    _, boss, note = build_bosses.build(pid, False)
    if boss is None:
        raise SystemExit(f"Grand Canvas: {note}")
    apply_difficulty_labels.main()
    keep_paid_art_raw()

    count = len(entries) + 1
    album = {
        "id": pid,
        "title": spec["title"],
        "subtitle": f"{count} {spec['blurb']}",
        "category": spec["category"],
        "style_tag": spec["style_tag"],
        "accent_hex": spec["accent_hex"],
        "iap_sku": f"com.omergruia.chalkin.pack.{pid.removeprefix('pack_')}",
        "price_usd": "$0.99",
        "expected_count": count,
        "released_on": "",
    }
    save_catalog([album] + [a for a in catalog() if a["id"] != pid])
    for c in read(manifest_path)["canvases"]:
        print(f"  {c['title']}: {c['region_count']} shapes, {c['difficulty']}")
    print(f"{spec['title']}: {count} paintings, not released. Next: scripts/build_downloads.py and scripts/export_ios_data.sh")


def release(pid: str, day: str) -> None:
    datetime.date.fromisoformat(day)
    albums = catalog()
    album = next((a for a in albums if a["id"] == pid), None)
    if album is None:
        raise SystemExit(f"{pid} is not built yet")
    if album["released_on"]:
        raise SystemExit(f"{pid} is already released ({album['released_on']})")
    album["released_on"] = day

    kit_path = CLIENT / "ios" / "Chalkin.storekit"
    kit_text = kit_path.read_text(encoding="utf-8")
    kit = json.loads(kit_text)
    packs = len(kit["products"])  # all products but the Studio Pass, plus this one
    last = kit["products"][-1]
    next_id = max(int(p["internalID"]) for p in kit["products"]) + 1
    product = {
        "displayPrice": "0.99",
        "familyShareable": False,
        "internalID": str(next_id),
        "localizations": [{"description": album["subtitle"] + ".", "displayName": album["title"], "locale": "en_US"}],
        "productID": album["iap_sku"],
        "referenceName": album["title"],
        "type": "NonConsumable",
    }
    block = json.dumps(product, indent=2, ensure_ascii=False, separators=(",", " : ")).replace("\n", "\n    ")
    tail = f'"referenceName" : {json.dumps(last["referenceName"], ensure_ascii=False)},\n      "type" : "NonConsumable"\n    }}'
    if kit_text.count(tail) != 1:
        raise SystemExit("Chalkin.storekit: could not find the last product")
    kit_text = kit_text.replace(tail, f"{tail},\n    {block}")
    kit_text = swap(kit_text, r"all \d+ painting packages", f"all {packs} painting packages", "Chalkin.storekit")
    json.loads(kit_text)

    paid = sum(len(read(m)["canvases"]) for m in PACKS.glob("pack_*/pack_manifest.json") if not hidden(m.parent.name, albums))
    free = len(read(PACKS / "hero_studio" / "pack_manifest.json")["canvases"])
    list_path = ROOT / "docs" / "APP_STORE_LISTING.md"
    text = list_path.read_text(encoding="utf-8")
    where = list_path.name
    text = swap(text, r"unlock all \d+ with", f"unlock all {free + paid} with", where)
    text = swap(text, r"\d+ THEMED PACKS", f"{packs} THEMED PACKS", where)
    text = swap(text, r"All \d+ painting packages \(\d+ additional", f"All {packs} painting packages ({paid} additional", where)
    text = swap(text, r"• \d+ themed add-on packs", f"• {packs} themed add-on packs", where)
    text = swap(text, r"all \*\*\d+ Non-Consumable\*\*", f"all **{packs + 1} Non-Consumable**", where)
    text = swap(text, r"All \d+ products are", f"All {packs + 1} products are", where)
    text = swap(text, r"purchases \(\d+ themed packs", f"purchases ({packs} themed packs", where)
    rows = list(re.finditer(r"^\| `com\.omergruia\.chalkin\.pack\..*\n", text, flags=re.M))
    row = f"| `{album['iap_sku']}` | {album['title']} | `$0.99` | Optional |\n"
    text = text[: rows[-1].end()] + row + text[rows[-1].end() :]

    preset = PRESET.read_text(encoding="utf-8")
    major, minor, _ = re.search(r'application/short_version="(\d+)\.(\d+)\.(\d+)"', preset).groups()
    build_no = int(re.search(r'application/version="(\d+)"', preset).group(1)) + 1
    version = f"{major}.{int(minor) + 1}.0"
    preset = re.sub(r'(application/short_version=")[^"]+', rf"\g<1>{version}", preset)
    preset = re.sub(r'(application/version=")[^"]+', rf"\g<1>{build_no}", preset)

    # Everything matched: only now write.
    PRESET.write_text(preset, encoding="utf-8")
    save_catalog(albums)
    kit_path.write_text(kit_text, encoding="utf-8")
    list_path.write_text(text, encoding="utf-8")
    print(f"{album['title']} is released on {day}. Version {version} ({build_no}).")
    print("Next: scripts/build_downloads.py and scripts/export_ios_data.sh")
    print(f"Still by hand: create {album['iap_sku']} in App Store Connect, and run scripts/set_version.py {version} {build_no}.")


def hidden(pid: str, albums: list[dict]) -> bool:
    return any(a["id"] == pid and not a["released_on"] for a in albums)


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("album", choices=sorted(p.stem for p in SPECS.glob("*.json")))
    ap.add_argument("--release", metavar="YYYY-MM-DD")
    ap.add_argument("--force", action="store_true", help="rebuild an album that is not released")
    args = ap.parse_args()
    if args.release:
        release(args.album, args.release)
    else:
        build(read(SPECS / f"{args.album}.json"), args.force)


if __name__ == "__main__":
    main()
