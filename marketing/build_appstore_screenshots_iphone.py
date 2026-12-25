"""Chalkin App Store Screenshot Framer (iPhone 6.7-inch Portrait: 1290 x 2796 PNG).

Usage:
  pipeline-python/.venv/bin/python marketing/build_appstore_screenshots_iphone.py
"""

from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
RAW_DIR = ROOT / "marketing" / "raw_screenshots_iphone"
OUT_DIR = ROOT / "marketing" / "appstore_screenshots_iphone"
FONTS_DIR = ROOT / "client-godot" / "assets" / "fonts"

SERIF_FONT = FONTS_DIR / "Lora-Variable.ttf"
SANS_FONT = FONTS_DIR / "PlusJakartaSans-Variable.ttf"

OUT_W = 1290
OUT_H = 2796


@dataclass(frozen=True)
class SlideSpec:
    src_name: str
    out_name: str
    eyebrow: str
    headline: str
    subheadline: str
    accent_hex: str = "#B85D43"


SLIDES: list[SlideSpec] = [
    SlideSpec(
        "01_reveal.png",
        "appstore_iphone_01_reveal.png",
        "WATERCOLOR REVEALS",
        "Paint Into Life",
        "Finish a piece & watch it bloom",
        "#B85D43",
    ),
    SlideSpec(
        "02_coloring.png",
        "appstore_iphone_02_coloring.png",
        "CALM & TACTILE",
        "Tap to Fill",
        "Soft cotton paper, zero ads ever",
        "#3D5A80",
    ),
    SlideSpec(
        "03_library.png",
        "appstore_iphone_03_library.png",
        "OVER 300 PAINTINGS",
        "Handcrafted Worlds",
        "Botanical, cozy rooms, wildlife & more",
        "#5B8A78",
    ),
    SlideSpec(
        "04_studio_pass.png",
        "appstore_iphone_04_studio_pass.png",
        "NO SUBSCRIPTION",
        "One-Time Pass",
        "Unlock every pack, forever",
        "#B08328",
    ),
    SlideSpec(
        "05_create_photo.png",
        "appstore_iphone_05_create_photo.png",
        "100% PRIVATE",
        "Your Photos as Art",
        "Processed strictly on your iPhone",
        "#5B8A78",
    ),
    SlideSpec(
        "06_night.png",
        "appstore_iphone_06_night.png",
        "NIGHT MODE",
        "A Moment of Calm",
        "Soft on your eyes, day or night",
        "#3D5A80",
    ),
    SlideSpec(
        "07_packs.png",
        "appstore_iphone_07_packs.png",
        "36 THEMED PACKS",
        "Collect Every Style",
        "Pets, ocean scenes, gardens & more",
        "#2D7A8C",
    ),
    SlideSpec(
        "08_my_studio.png",
        "appstore_iphone_08_my_studio.png",
        "MY STUDIO",
        "Your Own Gallery",
        "Every finished piece, framed on your wall",
        "#B08328",
    ),
]


def _hex_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def _load_font(path: Path, size: int, weight: int | None = None) -> ImageFont.FreeTypeFont:
    font = ImageFont.truetype(str(path), size)
    if weight is not None:
        try:
            axes = font.get_variation_axes()
            vals = []
            for ax in axes:
                name = ax.get("name", b"").decode("utf-8", "ignore").lower()
                if "wght" in name or "weight" in name:
                    vals.append(max(ax["minimum"], min(ax["maximum"], weight)))
                else:
                    vals.append(ax["default"])
            if vals:
                font.set_variation_by_axes(vals)
        except Exception:
            pass
    return font


def _make_paper_bg() -> Image.Image:
    base = np.array([245, 240, 230], dtype=np.float32)
    yy, xx = np.mgrid[0:OUT_H, 0:OUT_W]
    nx = (xx - OUT_W * 0.5) / (OUT_W * 0.65)
    ny = (yy - OUT_H * 0.42) / (OUT_H * 0.72)
    radial = np.clip(1.0 - (nx * nx + ny * ny) * 0.55, 0.0, 1.0)
    rng = np.random.default_rng(42)
    grain = rng.normal(0.0, 2.8, (OUT_H // 2, OUT_W // 2)).astype(np.float32)
    grain = np.array(Image.fromarray(grain, mode="F").resize((OUT_W, OUT_H), Image.Resampling.BILINEAR))
    img = base[None, None, :] + (radial[:, :, None] - 0.5) * 14.0 + grain[:, :, None]
    return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), mode="RGB").convert("RGBA")


def _fit_cover(img: Image.Image, target_w: int, target_h: int) -> Image.Image:
    iw, ih = img.size
    scale = max(target_w / iw, target_h / ih)
    nw, nh = int(round(iw * scale)), int(round(ih * scale))
    resized = img.resize((nw, nh), Image.Resampling.LANCZOS)
    left = (nw - target_w) // 2
    top = (nh - target_h) // 2
    return resized.crop((left, top, left + target_w, top + target_h))


def _rounded_mask(w: int, h: int, radius: int) -> Image.Image:
    scale = 2
    mask = Image.new("L", (w * scale, h * scale), 0)
    d = ImageDraw.Draw(mask)
    d.rounded_rectangle([0, 0, w * scale - 1, h * scale - 1], radius=radius * scale, fill=255)
    return mask.resize((w, h), Image.Resampling.LANCZOS)


def render_slide(src_path: Path, out_path: Path, spec: SlideSpec) -> None:
    canvas = _make_paper_bg()
    draw = ImageDraw.Draw(canvas)
    accent_rgb = _hex_rgb(spec.accent_hex)
    title_col = (43, 37, 33, 255)
    sub_col = (107, 98, 88, 255)

    # 1. Eyebrow pill
    f_eyebrow = _load_font(SANS_FONT, 26, weight=700)
    eb_box = draw.textbbox((0, 0), spec.eyebrow, font=f_eyebrow)
    eb_w = eb_box[2] - eb_box[0]
    eb_h = eb_box[3] - eb_box[1]
    pad_x, pad_y = 32, 14
    pw, ph = eb_w + pad_x * 2, eb_h + pad_y * 2
    px = (OUT_W - pw) // 2
    py = 112
    pill = Image.new("RGBA", (OUT_W, OUT_H), (0, 0, 0, 0))
    pd = ImageDraw.Draw(pill)
    pd.rounded_rectangle(
        [px, py, px + pw, py + ph],
        radius=ph // 2,
        fill=(*accent_rgb, 26),
        outline=(*accent_rgb, 110),
        width=2,
    )
    pd.text((px + pad_x, py + pad_y - eb_box[1]), spec.eyebrow, font=f_eyebrow, fill=(*accent_rgb, 255))
    canvas = Image.alpha_composite(canvas, pill)
    draw = ImageDraw.Draw(canvas)

    # 2. Headline
    f_title = _load_font(SERIF_FONT, 102, weight=650)
    tb = draw.textbbox((0, 0), spec.headline, font=f_title)
    tw = tb[2] - tb[0]
    # Fixed line box, so the device frame sits at the same height on every slide.
    tb = draw.textbbox((0, 0), "Ag", font=f_title)
    ty = py + ph + 38
    draw.text(((OUT_W - tw) // 2, ty - tb[1]), spec.headline, font=f_title, fill=title_col)

    # 3. Subheadline
    f_sub = _load_font(SANS_FONT, 42, weight=500)
    sb = draw.textbbox((0, 0), spec.subheadline, font=f_sub)
    sw = sb[2] - sb[0]
    sb = draw.textbbox((0, 0), "Ag", font=f_sub)
    sy = ty + (tb[3] - tb[1]) + 28
    draw.text(((OUT_W - sw) // 2, sy - sb[1]), spec.subheadline, font=f_sub, fill=sub_col)

    # 4. Sleek iPhone frame
    screen_w = 964
    screen_h = 2090
    bezel = 26
    frame_w = screen_w + bezel * 2
    frame_h = screen_h + bezel * 2
    fx = (OUT_W - frame_w) // 2
    fy = sy + (sb[3] - sb[1]) + 78

    # Soft drop shadow
    shadow = Image.new("RGBA", (OUT_W, OUT_H), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.rounded_rectangle(
        [fx + 8, fy + 34, fx + frame_w - 8, fy + frame_h + 26],
        radius=116,
        fill=(18, 14, 10, 108),
    )
    shadow = shadow.filter(ImageFilter.GaussianBlur(radius=38))
    canvas = Image.alpha_composite(canvas, shadow)

    # Outer rim & bezel
    bezel_layer = Image.new("RGBA", (OUT_W, OUT_H), (0, 0, 0, 0))
    bd = ImageDraw.Draw(bezel_layer)
    bd.rounded_rectangle(
        [fx - 4, fy - 4, fx + frame_w + 4, fy + frame_h + 4],
        radius=118,
        fill=(72, 68, 63, 255),
    )
    bd.rounded_rectangle(
        [fx, fy, fx + frame_w, fy + frame_h],
        radius=114,
        fill=(20, 19, 18, 255),
        outline=(100, 95, 88, 175),
        width=2,
    )
    canvas = Image.alpha_composite(canvas, bezel_layer)

    # Raw screenshot inside rounded mask
    raw_img = Image.open(src_path).convert("RGB")
    fitted = _fit_cover(raw_img, screen_w, screen_h).convert("RGBA")
    mask = _rounded_mask(screen_w, screen_h, radius=90)
    canvas.paste(fitted, (fx + bezel, fy + bezel), mask)

    # Subtle Dynamic Island pill
    di_layer = Image.new("RGBA", (OUT_W, OUT_H), (0, 0, 0, 0))
    dd = ImageDraw.Draw(di_layer)
    di_w, di_h = 248, 68
    di_x = fx + (frame_w - di_w) // 2
    di_y = fy + bezel + 22
    dd.rounded_rectangle([di_x, di_y, di_x + di_w, di_y + di_h], radius=di_h // 2, fill=(14, 14, 15, 255))
    dd.ellipse([di_x + di_w - 50, di_y + 20, di_x + di_w - 22, di_y + 48], fill=(32, 38, 52, 255))
    canvas = Image.alpha_composite(canvas, di_layer)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    canvas.convert("RGB").save(out_path, format="PNG", optimize=True)
    print(f"[OK] {out_path.name} ({OUT_W}x{OUT_H}) <- {src_path.name}")


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    built = 0
    for spec in SLIDES:
        src = RAW_DIR / spec.src_name
        if not src.exists():
            print(f"[SKIP] Missing {src}")
            continue
        render_slide(src, OUT_DIR / spec.out_name, spec)
        built += 1
    print(f"Built {built}/{len(SLIDES)} iPhone App Store screenshots in {OUT_DIR}")


if __name__ == "__main__":
    main()
