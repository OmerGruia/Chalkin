"""Rebuild every painting's thumb.webp from its art_color.webp.

480x640: a library card is about 520 px wide on a 3x phone, so the old 320 px art looked
soft. All thumbnails ship inside the app; this size adds about 12 MB in total.
"""

import os
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

from PIL import Image

PACKS = Path(__file__).resolve().parents[1] / "client-godot" / "assets" / "packs"
SIZE = (480, 640)
WIDE_SIZE = (800, 450)  # a Grand Canvas fills a whole row


def build_thumb(art: Path) -> int:
    out = art.with_name("thumb.webp")
    with Image.open(art) as im:
        im.convert("RGB").resize(WIDE_SIZE if im.width > im.height else SIZE, Image.Resampling.LANCZOS).save(out, "WEBP", quality=88, method=6)
    return out.stat().st_size


def main() -> None:
    arts = sorted(PACKS.glob("*/canvases/*/art_color.webp"))
    with ProcessPoolExecutor(max(1, (os.cpu_count() or 4) - 2)) as pool:
        total = sum(pool.map(build_thumb, arts, chunksize=4))
    print(f"{len(arts)} thumbnails, {total / 1e6:.1f} MB")


if __name__ == "__main__":
    main()
