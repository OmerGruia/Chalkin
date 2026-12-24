#!/usr/bin/env python3
"""The three pictures of the Create page's before-and-after: a photo, its numbered
page and the painted result, made from one shipped painting. Needs Pillow, numpy."""
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent / "client-godot" / "assets"
SRC = ROOT / "packs/hero_studio/canvases/hero_bluebird_sakura"
OUT = ROOT / "create_demo"
SIZE = (540, 720)


def main() -> None:
    OUT.mkdir(exist_ok=True)
    meta = json.loads((SRC / "meta.json").read_text())
    art = Image.open(SRC / "art_color.webp").convert("RGB")
    ids = np.array(Image.open(SRC / "id_map.png").convert("RGB")).astype(int)
    ids = ids[..., 0] + ids[..., 1] * 256 + ids[..., 2] * 65536
    line = Image.open(SRC / "lineart.png").convert("RGBA")
    # Photo: smooth, a little deeper and cooler, with a lens's soft corners.
    photo = art.filter(ImageFilter.MedianFilter(7)).filter(ImageFilter.GaussianBlur(1.6))
    photo = ImageEnhance.Contrast(ImageEnhance.Color(photo).enhance(1.12)).enhance(1.10)
    yy, xx = np.mgrid[0:art.height, 0:art.width]
    r = np.hypot((xx / art.width - 0.5) * 1.1, yy / art.height - 0.5)
    p = np.array(photo).astype(float) * (1 - 0.42 * np.clip(r - 0.32, 0, 1) ** 1.1)[..., None] * np.array([0.97, 1.0, 1.05])
    Image.fromarray(np.clip(p, 0, 255).astype("uint8")).resize(SIZE, Image.LANCZOS).save(OUT / "photo.webp", quality=84)
    # Numbered page.
    page = Image.new("RGBA", art.size, (250, 247, 242, 255))
    page.alpha_composite(line)
    draw = ImageDraw.Draw(page)
    font_path = str(next((ROOT / "fonts").glob("*Jakarta*.ttf")))
    flat = np.full((art.height, art.width, 3), 250, float)
    pal = {int(c["idx"]): c["hex"] for c in meta["palette"]}
    for reg in meta["regions"]:
        idx = int(reg["target_palette_idx"])
        h = pal[idx].lstrip("#")
        flat[ids == int(reg["id"])] = [int(h[i:i + 2], 16) for i in (0, 2, 4)]
        rad = float(reg.get("inscribed_radius_px", 0))
        if rad >= 13:
            u, v = reg["centroid_uv"]
            draw.text((u * art.width, v * art.height), str(idx), fill=(90, 80, 70, 255), anchor="mm", font=ImageFont.truetype(font_path, int(min(40, max(20, rad * 0.95)))))
    page.convert("RGB").resize(SIZE, Image.LANCZOS).save(OUT / "numbers.webp", quality=84)
    # Painted: the player's flat colours with the finished art washing over them.
    done = Image.blend(Image.fromarray(flat.astype("uint8")), art, 0.82).convert("RGBA")
    done.convert("RGB").resize(SIZE, Image.LANCZOS).save(OUT / "painted.webp", quality=86)


if __name__ == "__main__":
    main()
