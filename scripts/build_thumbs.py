"""Rebuild every painting's thumb.webp from its art_color.webp.

480x640: a library card is about 520 px wide on a 3x phone, so the old 320 px art looked
soft. All thumbnails ship inside the app, about 23 MB in total. New art: let Godot import it
once, then run this with --import-only.
"""

import os
import re
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

from PIL import Image

PACKS = Path(__file__).resolve().parents[1] / "client-godot" / "assets" / "packs"
SIZE = (480, 640)
WIDE_SIZE = (1600, 900)  # a Grand Canvas fills a whole row: 2200 px on an iPad


def build_thumb(art: Path) -> int:
    out = art.with_name("thumb.webp")
    with Image.open(art) as im:
        im.convert("RGB").resize(WIDE_SIZE if im.width > im.height else SIZE, Image.Resampling.LANCZOS).save(out, "WEBP", quality=88, method=6)
    return out.stat().st_size


def set_import(imp: Path) -> bool:
    """Godot's own copy goes into the app. Its default is lossless: 280 KB each, not 60."""
    old = imp.read_text(encoding="utf-8")
    new = re.sub(r"^compress/mode=.*$", "compress/mode=1", old, flags=re.M)
    new = re.sub(r"^compress/lossy_quality=.*$", "compress/lossy_quality=0.75", new, flags=re.M)
    if new != old:
        imp.write_text(new, encoding="utf-8")
    return new != old


def main() -> None:
    changed = sum(set_import(p) for p in sorted(PACKS.glob("*/canvases/*/thumb.webp.import")))
    print(f"{changed} import settings changed")
    if "--import-only" in sys.argv[1:]:
        return
    arts = sorted(PACKS.glob("*/canvases/*/art_color.webp"))
    with ProcessPoolExecutor(max(1, (os.cpu_count() or 4) - 2)) as pool:
        total = sum(pool.map(build_thumb, arts, chunksize=4))
    print(f"{len(arts)} thumbnails, {total / 1e6:.1f} MB")


if __name__ == "__main__":
    main()
