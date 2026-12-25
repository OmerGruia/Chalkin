"""Chalkin App Store Screenshot Framer (iPad 13-inch Landscape: 2752 x 2064 PNG).

Usage:
  1. Drop raw iPad screenshots into `marketing/raw_screenshots/`:
       01_reveal2.png, 02_reveal.png, 03_coloring.png,
       04_create_photo.png, 05_library.png, 06_night.png
  2. Run:
       pipeline-python/.venv/bin/python marketing/build_appstore_screenshots.py
  3. Upload the resulting 2752x2064 opaque PNGs from `marketing/appstore_screenshots/`
     directly to App Store Connect!
"""

from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
RAW_DIR = ROOT / "marketing" / "raw_screenshots"
OUT_DIR = ROOT / "marketing" / "appstore_screenshots"
FONTS_DIR = ROOT / "client-godot" / "assets" / "fonts"

SERIF_FONT = FONTS_DIR / "Lora-Variable.ttf"
SANS_FONT = FONTS_DIR / "PlusJakartaSans-Variable.ttf"

OUT_W = 2752
OUT_H = 2064


@dataclass(frozen=True)
class SlideSpec:
    filename: str
    eyebrow: str
    headline: str
    subheadline: str
    theme: str = "light"  # "light" (warm cotton paper) or "dark" (night studio)
    accent_hex: str = "#B85D43"


SLIDES: list[SlideSpec] = [
    SlideSpec(
        filename="01_reveal2.png",
        eyebrow="CHALKIN  ·  WATERCOLOR STUDIO",
        headline="Paint Your Way to Calm",
        subheadline="Relaxing color-by-number for every mood",
        theme="dark",
        accent_hex="#D4A657",
    ),
    SlideSpec(
        filename="grand_canvas.png",
        eyebrow="GRAND CANVAS",
        headline="Get Lost in a Big One",
        subheadline="One painting, up to 1,000 shapes",
        theme="light",
        accent_hex="#B85D43",
    ),
    SlideSpec(
        filename="02_reveal.png",
        eyebrow="THE MOMENT IT ALL COMES TOGETHER",
        headline="Reveal Every Masterpiece",
        subheadline="Finish the last color and watch the full artwork appear",
        theme="light",
        accent_hex="#3E5C8A",
    ),
    SlideSpec(
        filename="03_coloring.png",
        eyebrow="TAP · FILL · BREATHE",
        headline="Watch Every Color Bloom",
        subheadline="Clear numbered regions and a steady, calm canvas",
        theme="light",
        accent_hex="#B85D43",
    ),
    SlideSpec(
        filename="04_create_photo.png",
        eyebrow="100% PRIVATE & OFFLINE",
        headline="Paint Your Own Photos",
        subheadline="Turn your pet, family or favorite place into a canvas",
        theme="light",
        accent_hex="#5B8A78",
    ),
    SlideSpec(
        filename="05_library.png",
        eyebrow="OVER 300 PAINTINGS",
        headline="A Gallery of Cozy Art",
        subheadline="Botanical, portraits, cozy spaces & celestial scenes",
        theme="light",
        accent_hex="#2D7A8C",
    ),
    SlideSpec(
        filename="06_night.png",
        eyebrow="NIGHT MODE",
        headline="Unwind After Dark",
        subheadline="Warm, dim colors for quiet evenings",
        theme="dark",
        accent_hex="#C89B4B",
    ),
    SlideSpec(
        filename="08_my_studio.png",
        eyebrow="MY STUDIO",
        headline="Your Own Gallery",
        subheadline="Every finished piece, framed on your wall",
        theme="light",
        accent_hex="#B08328",
    ),
]


def _hex_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def _load_font(path: Path, size: int, weight: int | None = None) -> ImageFont.FreeTypeFont:
    font = ImageFont.truetype(str(path), size=size)
    if weight is not None:
        try:
            font.set_variation_by_axes([weight])
        except Exception:
            pass
    return font


def _make_backdrop(theme: str, accent_hex: str) -> Image.Image:
    # Vertical gradient + subtle warm ambient glow + fine paper tooth
    y = np.linspace(0.0, 1.0, OUT_H, dtype=np.float32)[:, None]
    x = np.linspace(0.0, 1.0, OUT_W, dtype=np.float32)[None, :]

    if theme == "dark":
        top = np.array([34, 30, 27], dtype=np.float32)
        bot = np.array([22, 19, 17], dtype=np.float32)
        glow_strength = 0.14
    else:
        top = np.array([249, 245, 237], dtype=np.float32)
        bot = np.array([236, 227, 212], dtype=np.float32)
        glow_strength = 0.11

    bg = top * (1.0 - y[..., None]) + bot * y[..., None]

    # Soft radial accent glow in top-left and bottom-right
    accent = np.array(_hex_rgb(accent_hex), dtype=np.float32)
    d1 = np.exp(-(((x - 0.14) / 0.36) ** 2 + ((y - 0.12) / 0.36) ** 2))
    d2 = np.exp(-(((x - 0.88) / 0.38) ** 2 + ((y - 0.85) / 0.38) ** 2))
    glow = np.clip((d1 + d2 * 0.75) * glow_strength, 0.0, 0.25)[..., None]
    bg = bg * (1.0 - glow) + accent * glow

    # Fine cotton paper grain
    rng = np.random.default_rng(42)
    noise = rng.normal(0.0, 2.2, (OUT_H // 2, OUT_W // 2, 1)).astype(np.float32)
    noise_full = np.repeat(np.repeat(noise, 2, axis=0), 2, axis=1)
    bg = np.clip(bg + noise_full, 0, 255).astype(np.uint8)
    return Image.fromarray(bg, mode="RGB").convert("RGBA")


def _fit_cover(img: Image.Image, tw: int, th: int) -> Image.Image:
    sw, sh = img.size
    scale = max(tw / sw, th / sh)
    nw, nh = int(round(sw * scale)), int(round(sh * scale))
    resized = img.resize((nw, nh), Image.Resampling.LANCZOS)
    ox = (nw - tw) // 2
    oy = (nh - th) // 2
    return resized.crop((ox, oy, ox + tw, oy + th))


def _rounded_mask(w: int, h: int, radius: int) -> Image.Image:
    scale = 2
    mask = Image.new("L", (w * scale, h * scale), 0)
    d = ImageDraw.Draw(mask)
    d.rounded_rectangle([0, 0, w * scale - 1, h * scale - 1], radius=radius * scale, fill=255)
    return mask.resize((w, h), Image.Resampling.LANCZOS)


def render_slide(src_path: Path, out_path: Path, spec: SlideSpec) -> None:
    canvas = _make_backdrop(spec.theme, spec.accent_hex)
    draw = ImageDraw.Draw(canvas)

    is_dark = spec.theme == "dark"
    title_col = (250, 246, 238, 255) if is_dark else (38, 32, 27, 255)
    sub_col = (196, 186, 172, 255) if is_dark else (108, 97, 86, 255)
    accent_rgb = _hex_rgb(spec.accent_hex)

    # 1. Eyebrow pill (alpha-composited cleanly on separate overlay layer)
    f_eyebrow = _load_font(SANS_FONT, 28, weight=700)
    eb_box = draw.textbbox((0, 0), spec.eyebrow, font=f_eyebrow)
    eb_w = eb_box[2] - eb_box[0]
    eb_h = eb_box[3] - eb_box[1]
    pill_pad_x, pill_pad_y = 34, 15
    pw, ph = eb_w + pill_pad_x * 2, eb_h + pill_pad_y * 2
    px = (OUT_W - pw) // 2
    py = 86
    pill_layer = Image.new("RGBA", (OUT_W, OUT_H), (0, 0, 0, 0))
    pd = ImageDraw.Draw(pill_layer)
    pill_fill = (*accent_rgb, 48 if is_dark else 28)
    pill_border = (*accent_rgb, 155 if is_dark else 110)
    pd.rounded_rectangle([px, py, px + pw, py + ph], radius=ph // 2, fill=pill_fill, outline=pill_border, width=2)
    pd.text(
        (px + pill_pad_x, py + pill_pad_y - eb_box[1]),
        spec.eyebrow,
        font=f_eyebrow,
        fill=(244, 214, 156, 255) if is_dark else (*accent_rgb, 255),
    )
    canvas = Image.alpha_composite(canvas, pill_layer)
    draw = ImageDraw.Draw(canvas)

    # 2. Lora Serif Headline
    f_title = _load_font(SERIF_FONT, 112, weight=650)
    tb = draw.textbbox((0, 0), spec.headline, font=f_title)
    tw = tb[2] - tb[0]
    # Fixed line box, so the device frame sits at the same height on every slide.
    tb = draw.textbbox((0, 0), "Ag", font=f_title)
    ty = py + ph + 34
    draw.text(((OUT_W - tw) // 2, ty - tb[1]), spec.headline, font=f_title, fill=title_col)

    # 3. Plus Jakarta Sans Subheadline
    f_sub = _load_font(SANS_FONT, 44, weight=500)
    sb = draw.textbbox((0, 0), spec.subheadline, font=f_sub)
    sw = sb[2] - sb[0]
    sb = draw.textbbox((0, 0), "Ag", font=f_sub)
    sy = ty + (tb[3] - tb[1]) + 26
    draw.text(((OUT_W - sw) // 2, sy - sb[1]), spec.subheadline, font=f_sub, fill=sub_col)

    # 4. Sleek iPad Bezel Frame (centered below copy, slightly extending with generous breathing room)
    screen_w = 2040
    screen_h = 1420
    bezel = 38
    frame_w = screen_w + bezel * 2
    frame_h = screen_h + bezel * 2
    fx = (OUT_W - frame_w) // 2
    fy = sy + (sb[3] - sb[1]) + 72

    # Multi-layer soft drop shadow
    shadow = Image.new("RGBA", (OUT_W, OUT_H), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.rounded_rectangle(
        [fx + 10, fy + 38, fx + frame_w - 10, fy + frame_h + 34],
        radius=66,
        fill=(15, 12, 10, 120 if not is_dark else 185),
    )
    shadow = shadow.filter(ImageFilter.GaussianBlur(radius=42))
    canvas = Image.alpha_composite(canvas, shadow)

    # Metallic outer rim + dark bezel body
    bezel_layer = Image.new("RGBA", (OUT_W, OUT_H), (0, 0, 0, 0))
    bd = ImageDraw.Draw(bezel_layer)
    bd.rounded_rectangle(
        [fx - 4, fy - 4, fx + frame_w + 4, fy + frame_h + 4],
        radius=66,
        fill=(72, 68, 64, 255) if is_dark else (58, 54, 50, 255),
    )
    bd.rounded_rectangle(
        [fx, fy, fx + frame_w, fy + frame_h],
        radius=62,
        fill=(20, 19, 18, 255),
        outline=(95, 90, 84, 180),
        width=2,
    )
    # Subtle landscape front camera dot on top bezel
    cam_cx = fx + frame_w // 2
    cam_cy = fy + bezel // 2
    bd.ellipse([cam_cx - 7, cam_cy - 7, cam_cx + 7, cam_cy + 7], fill=(42, 46, 54, 255))
    bd.ellipse([cam_cx - 3, cam_cy - 3, cam_cx + 3, cam_cy + 3], fill=(70, 88, 118, 255))
    canvas = Image.alpha_composite(canvas, bezel_layer)

    # 5. Composite raw iPad screenshot inside rounded screen mask
    raw_img = Image.open(src_path).convert("RGB")
    fitted = _fit_cover(raw_img, screen_w, screen_h).convert("RGBA")
    mask = _rounded_mask(screen_w, screen_h, radius=36)
    canvas.paste(fitted, (fx + bezel, fy + bezel), mask)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    canvas.convert("RGB").save(out_path, format="PNG", optimize=True)
    print(f"[OK] {out_path.name} ({OUT_W}x{OUT_H}) <- {src_path.name}")


def main() -> None:
    RAW_DIR.mkdir(parents=True, exist_ok=True)
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    built = 0
    for n, spec in enumerate(SLIDES, 1):
        src = RAW_DIR / spec.filename
        if not src.exists():
            alt = src.with_suffix(".jpg")
            if alt.exists():
                src = alt
            else:
                print(f"[SKIP] Missing raw screenshot: {src}")
                continue
        out_name = f"appstore_{n:02d}_{Path(spec.filename).stem.lstrip('0123456789_')}.png"
        render_slide(src, OUT_DIR / out_name, spec)
        built += 1
    print(f"Built {built}/{len(SLIDES)} App Store screenshots in {OUT_DIR}")


if __name__ == "__main__":
    main()
