#!/usr/bin/env python3
"""Optimize Chalkin bundled textures, lineart PNGs, thumbnails, and meta.json files."""

from __future__ import annotations

import json
import os
import re
import subprocess
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image

REPO_ROOT = Path(__file__).resolve().parent.parent
ASSETS_DIR = REPO_ROOT / "client-godot" / "assets"
PACKS_DIR = ASSETS_DIR / "packs"
COVERS_DIR = ASSETS_DIR / "covers"


def set_import_params(import_path: Path, updates: dict[str, str]) -> bool:
    """Update or insert keys under [params] in a Godot .import file."""
    text = import_path.read_text(encoding="utf-8")
    orig = text

    if "[params]" not in text:
        if not text.endswith("\n"):
            text += "\n"
        text += "\n[params]\n\n"

    head, params_part = text.split("[params]", 1)
    # Handle case where another section appears after [params]
    section_match = re.search(r"\n\[", params_part)
    if section_match:
        params_body = params_part[: section_match.start()]
        tail = params_part[section_match.start() :]
    else:
        params_body = params_part
        tail = ""

    lines = params_body.splitlines()
    remaining = dict(updates)
    new_lines: list[str] = []
    for line in lines:
        m = re.match(r"^([^=\s]+)\s*=", line)
        if m and m.group(1) in remaining:
            key = m.group(1)
            new_lines.append(f"{key}={remaining.pop(key)}")
        else:
            new_lines.append(line)

    for key, val in remaining.items():
        new_lines.append(f"{key}={val}")

    params_out = "\n".join(new_lines)
    if not params_out.endswith("\n"):
        params_out += "\n"
    updated = head + "[params]" + params_out + tail

    if updated != orig:
        import_path.write_text(updated, encoding="utf-8")
        return True
    return False


KEEP_IMPORT = '[remap]\n\nimporter="keep"\n'
PAID_ART_FILES = ("art_color.webp", "lineart.png", "id_map.png")


def is_kept_raw(import_path: Path) -> bool:
    return 'importer="keep"' in import_path.read_text(encoding="utf-8")


def keep_paid_art_raw() -> tuple[int, int]:
    """Tell Godot not to import paid pack art.

    The iOS export leaves these files out (players download them as raw files), so
    importing them only costs time and .godot space. The game decodes the raw files."""
    changed = total = 0
    for canvas in sorted(PACKS_DIR.glob("pack_*/canvases/*")):
        for name in PAID_ART_FILES:
            if not (canvas / name).is_file():
                continue
            total += 1
            imp = canvas / f"{name}.import"
            if not imp.is_file() or imp.read_text(encoding="utf-8") != KEEP_IMPORT:
                imp.write_text(KEEP_IMPORT, encoding="utf-8")
                changed += 1
    return changed, total


def downscale_thumb(thumb_path: Path, max_width: int = 320, quality: int = 75) -> tuple[bool, int, int]:
    """Downscale thumb.webp to max_width preserving aspect ratio using cwebp."""
    old_size = thumb_path.stat().st_size
    with Image.open(thumb_path) as img:
        w, h = img.size
        if w <= max_width:
            return False, old_size, old_size
        new_h = max(1, round(h * (max_width / w)))
        resized = img.convert("RGBA" if img.mode in ("RGBA", "LA", "P") else "RGB").resize(
            (max_width, new_h), Image.Resampling.LANCZOS
        )

    with tempfile.TemporaryDirectory() as td:
        tmp_png = Path(td) / "thumb.png"
        tmp_webp = Path(td) / "thumb.webp"
        resized.save(tmp_png, format="PNG")
        res = subprocess.run(
            ["cwebp", "-quiet", "-q", str(quality), str(tmp_png), "-o", str(tmp_webp)],
            check=False,
            capture_output=True,
            text=True,
        )
        if res.returncode != 0 or not tmp_webp.exists():
            raise RuntimeError(f"cwebp failed for {thumb_path}: {res.stderr}")
        new_bytes = tmp_webp.read_bytes()
        thumb_path.write_bytes(new_bytes)
        return True, old_size, len(new_bytes)


def optimize_lineart_png(png_path: Path) -> tuple[bool, int, int]:
    """Losslessly re-encode single-color RGBA lineart PNGs as 8-bit indexed PNG with tRNS."""
    old_size = png_path.stat().st_size
    with Image.open(png_path) as img:
        if img.mode != "RGBA":
            return False, old_size, old_size
        # Check whether the image has <= 256 unique RGBA tuples
        colors = img.getcolors(maxcolors=256)
        if colors is None:
            return False, old_size, old_size
        w, h = img.size
        unique_rgba = [rgba for _, rgba in colors]
        # Build indexed image manually so tRNS alpha is exact and lossless
        src = np.asarray(img)
        keys = np.ascontiguousarray(src).view(np.uint32)[..., 0]
        color_keys = np.array(unique_rgba, dtype=np.uint8).view(np.uint32)[:, 0]
        order = np.argsort(color_keys)
        indexed = order[np.searchsorted(color_keys[order], keys)].astype(np.uint8)

        pal_img = Image.frombytes("P", (w, h), indexed.tobytes())
        palette: list[int] = []
        trns: list[int] = []
        for r, g, b, a in unique_rgba:
            palette.extend([r, g, b])
            trns.append(a)
        while len(palette) < 768:
            palette.append(0)
        pal_img.putpalette(palette)

        with tempfile.TemporaryDirectory() as td:
            tmp_png = Path(td) / "lineart.png"
            pal_img.save(tmp_png, format="PNG", optimize=True, transparency=bytes(trns))
            new_size = tmp_png.stat().st_size
            if new_size >= old_size:
                return False, old_size, old_size
            # Verify round-trip matches RGBA pixel-for-pixel (ignoring RGB where alpha == 0)
            with Image.open(tmp_png) as check:
                check_rgba = check.convert("RGBA")
                if check_rgba.size != img.size:
                    return False, old_size, old_size
                dst = np.asarray(check_rgba)
                visible = src[..., 3] > 0
                if not np.array_equal(src[..., 3], dst[..., 3]) or not np.array_equal(
                    src[visible], dst[visible]
                ):
                    return False, old_size, old_size
            png_path.write_bytes(tmp_png.read_bytes())
            return True, old_size, new_size


def minify_json(json_path: Path) -> tuple[bool, int, int]:
    old_bytes = json_path.read_bytes()
    data = json.loads(old_bytes.decode("utf-8"))
    new_bytes = json.dumps(data, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
    if len(new_bytes) < len(old_bytes):
        json_path.write_bytes(new_bytes)
        return True, len(old_bytes), len(new_bytes)
    return False, len(old_bytes), len(old_bytes)


def main() -> None:
    kept, paid_total = keep_paid_art_raw()
    print(f"paid art kept raw (not imported): {kept}/{paid_total}")

    art_imports = [p for p in sorted(ASSETS_DIR.rglob("art_color.webp.import")) if not is_kept_raw(p)]
    art_changed = 0
    for p in art_imports:
        if set_import_params(
            p,
            {
                "compress/mode": "1",
                "compress/lossy_quality": "0.78",
                "mipmaps/generate": "false",
            },
        ):
            art_changed += 1
    print(f"art_color.webp.import updated: {art_changed}/{len(art_imports)}")

    cover_imports = sorted(COVERS_DIR.glob("*.webp.import"))
    cover_changed = 0
    for p in cover_imports:
        if set_import_params(
            p,
            {
                "compress/mode": "1",
                "compress/lossy_quality": "0.78",
                "mipmaps/generate": "false",
            },
        ):
            cover_changed += 1
    print(f"covers/*.webp.import updated: {cover_changed}/{len(cover_imports)}")

    thumbs = sorted(PACKS_DIR.glob("*/canvases/*/thumb.webp"))
    thumb_resized = 0
    thumb_old = 0
    thumb_new = 0
    for t in thumbs:
        changed, o, n = downscale_thumb(t, max_width=320, quality=75)
        thumb_old += o
        thumb_new += n
        if changed:
            thumb_resized += 1
    print(
        f"thumb.webp resized: {thumb_resized}/{len(thumbs)} "
        f"({thumb_old / 1e6:.2f} MB -> {thumb_new / 1e6:.2f} MB)"
    )

    thumb_imports = sorted(PACKS_DIR.glob("*/canvases/*/thumb.webp.import"))
    thumb_imp_changed = 0
    for p in thumb_imports:
        if set_import_params(
            p,
            {
                "compress/mode": "1",
                "compress/lossy_quality": "0.75",
                "mipmaps/generate": "false",
            },
        ):
            thumb_imp_changed += 1
    print(f"thumb.webp.import updated: {thumb_imp_changed}/{len(thumb_imports)}")

    linearts = sorted(PACKS_DIR.glob("*/canvases/*/lineart.png"))
    la_changed = 0
    la_old = 0
    la_new = 0
    for la in linearts:
        changed, o, n = optimize_lineart_png(la)
        la_old += o
        la_new += n
        if changed:
            la_changed += 1
    print(
        f"lineart.png optimized (lossless indexed+tRNS): {la_changed}/{len(linearts)} "
        f"({la_old / 1e6:.2f} MB -> {la_new / 1e6:.2f} MB)"
    )

    lineart_imports = [
        p for p in sorted(PACKS_DIR.glob("*/canvases/*/lineart.png.import")) if not is_kept_raw(p)
    ]
    la_imp_changed = 0
    for p in lineart_imports:
        if set_import_params(
            p,
            {
                "compress/mode": "0",
                "mipmaps/generate": "false",
            },
        ):
            la_imp_changed += 1
    print(f"lineart.png.import updated: {la_imp_changed}/{len(lineart_imports)}")

    metas = sorted(PACKS_DIR.glob("*/canvases/*/meta.json"))
    meta_changed = 0
    meta_old = 0
    meta_new = 0
    for m in metas:
        changed, o, n = minify_json(m)
        meta_old += o
        meta_new += n
        if changed:
            meta_changed += 1
    print(
        f"meta.json minified: {meta_changed}/{len(metas)} "
        f"({meta_old / 1e6:.2f} MB -> {meta_new / 1e6:.2f} MB)"
    )


if __name__ == "__main__":
    main()
