"""Cut a white paper border off raw art. Gemini sometimes paints one around the scene.

Usage: python pipeline-python/scripts/crop_art_border.py raw_art/pack_x/*.jpg

Files without a border are left alone. A cropped file keeps its proportions (3:4 or 16:9).
"""

from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

WHITE = 215  # darkest channel of paper
INSET = 8  # px cut inside the edge, past the drawn frame line


def border_box(im: Image.Image) -> tuple[int, int, int, int] | None:
    """The scene inside a border on all four sides, or None when there is no border."""
    white = np.asarray(im.convert("RGB")).min(axis=2) > WHITE
    if min(white[:4].mean(), white[-4:].mean(), white[:, :4].mean(), white[:, -4:].mean()) < 0.95:
        return None
    rows = np.flatnonzero(white.mean(axis=1) < 0.5)
    cols = np.flatnonzero(white.mean(axis=0) < 0.5)
    if not len(rows) or not len(cols):
        return None
    left, top = int(cols[0]) + INSET, int(rows[0]) + INSET
    room_w, room_h = int(cols[-1]) + 1 - INSET - left, int(rows[-1]) + 1 - INSET - top
    # Under 80% it is a small object on white, not a framed scene.
    if room_w < im.width * 0.8 or room_h < im.height * 0.8:
        return None
    scale = min(room_w / im.width, room_h / im.height)
    w, h = round(im.width * scale), round(im.height * scale)
    left += (room_w - w) // 2
    top += (room_h - h) // 2
    return left, top, left + w, top + h


def main() -> None:
    for name in sys.argv[1:]:
        path = Path(name)
        with Image.open(path) as im:
            im.load()
        box = border_box(im)
        if box is None:
            print(f"{path.name}: no border")
            continue
        out = im.convert("RGB").crop(box)
        out.save(path, **({} if path.suffix.lower() == ".png" else {"quality": 96, "subsampling": 0}))
        print(f"{path.name}: cropped {im.width}x{im.height} to {out.width}x{out.height}")


if __name__ == "__main__":
    main()
