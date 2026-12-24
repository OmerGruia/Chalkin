"""Rebuild every painting's thumb.webp from its art_color.webp.

480x640: a library card is about 520 px wide on a 3x phone, so the old 320 px art looked
soft. All thumbnails ship inside the app; this size adds about 12 MB in total.
"""

from pathlib import Path

from PIL import Image

PACKS = Path(__file__).resolve().parents[1] / "client-godot" / "assets" / "packs"
SIZE = (480, 640)


def main() -> None:
    total = 0
    for art in sorted(PACKS.glob("*/canvases/*/art_color.webp")):
        out = art.with_name("thumb.webp")
        with Image.open(art) as im:
            im.convert("RGB").resize(SIZE, Image.Resampling.LANCZOS).save(out, "WEBP", quality=88, method=6)
        total += out.stat().st_size
    print(f"{total / 1e6:.1f} MB of thumbnails")


if __name__ == "__main__":
    main()
