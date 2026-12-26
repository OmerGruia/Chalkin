#!/usr/bin/env python3
"""Build the files players download: one small file for each painting in a pack.

    pipeline-python/.venv/bin/python scripts/build_downloads.py

The paintings in client-godot/assets/packs are the full-quality masters and are never changed.
Output:
  build-downloads/site/<name>.bin   what the web host serves (upload: scripts/upload_downloads.sh)
  assets/packs/<pack>/downloads.json   what the app asks for: painting id -> [sha256, bytes]

A file is named after its own contents, so the address cannot be guessed, a changed painting
gets a new address, and copies of the app that are already installed keep working as long as
the old files stay on the host. Only paintings that changed are encoded again.

File layout: 4 bytes header length (little endian), JSON header
[[file name, stored bytes, unpacked bytes or 0], ...], then the files one after another.
"""

from __future__ import annotations

import hashlib
import io
import json
import os
import struct
import sys
import zlib
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
PACKS = ROOT / "client-godot" / "assets" / "packs"
OUT = Path(os.environ.get("CHALKIN_DOWNLOADS", ROOT / "build-downloads"))

# "exact": art as it is, line art without loss. "small": about half the size.
SMALL = {"art_quality": 80, "line_levels": 16}
EXACT = {"art_quality": 0, "line_levels": 256}
# Every pack has the small art: Omer approved it on the iPad on 26 December 2026.
ALL_SMALL = True
SMALL_PACKS = {"pack_neon_noir"}

FORMAT = 1  # raise it when the encoding below changes
MASTERS = ("meta.json", "lineart.png", "id_map.png", "art_color.webp")


def settings_for(pack_id: str) -> dict:
    return SMALL if ALL_SMALL or pack_id in SMALL_PACKS else EXACT


def webp(img: Image.Image, **options) -> bytes:
    buf = io.BytesIO()
    img.save(buf, "WEBP", **options)
    return buf.getvalue()


def lossless(pixels: np.ndarray) -> bytes:
    data = webp(Image.fromarray(pixels), lossless=True, quality=75, method=4, exact=True)
    with Image.open(io.BytesIO(data)) as back:
        if not np.array_equal(np.asarray(back.convert("RGBA" if pixels.shape[2] == 4 else "RGB")), pixels):
            raise RuntimeError("lossless WebP did not come back the same")
    return data


def line_art(path: Path, levels: int) -> bytes:
    with Image.open(path) as im:
        px = np.array(im.convert("RGBA"))
    alpha = px[..., 3]
    inks = np.unique(px[alpha > 0][:, :3], axis=0)
    if len(inks) == 1:
        # The ink colour everywhere, also where it is clear: soft edges then keep their colour.
        px[..., :3] = inks[0]
    if levels < 256:
        px[..., 3] = np.round(np.round(alpha / 255 * (levels - 1)) * 255 / (levels - 1)).astype(np.uint8)
    return lossless(px)


def region_map(path: Path) -> bytes:
    with Image.open(path) as im:
        px = np.asarray(im.convert("RGBA"))
    if px[..., 3].min() != 255:
        raise RuntimeError(f"{path} has clear pixels")
    return lossless(px[..., :3].copy())


def color_art(path: Path, quality: int) -> bytes:
    raw = path.read_bytes()
    if quality == 0:
        return raw
    with Image.open(io.BytesIO(raw)) as im:
        small = webp(im.convert("RGB"), quality=quality, method=6)
    return min(raw, small, key=len)


def encode(canvas: Path, settings: dict) -> bytes:
    meta = (canvas / "meta.json").read_bytes()
    files = [
        ("lineart.webp", line_art(canvas / "lineart.png", settings["line_levels"]), 0),
        ("id_map.webp", region_map(canvas / "id_map.png"), 0),
        ("art_color.webp", color_art(canvas / "art_color.webp", settings["art_quality"]), 0),
        ("meta.json", zlib.compress(meta, 9), len(meta)),
    ]
    header = json.dumps([[n, len(d), unpacked] for n, d, unpacked in files], separators=(",", ":")).encode()
    return struct.pack("<I", len(header)) + header + b"".join(d for _, d, _ in files)


def source_key(canvas: Path, settings: dict) -> str:
    h = hashlib.sha256(json.dumps([FORMAT, settings], sort_keys=True).encode())
    for name in MASTERS:
        h.update(hashlib.sha256((canvas / name).read_bytes()).digest())
    return h.hexdigest()


def file_name(sha: str) -> str:
    return f"{sha[:32]}.bin"


def build(job: tuple[Path, dict, Path, list | None, str | None]) -> tuple[str, list, bool]:
    canvas, settings, site, known, known_key = job
    key = source_key(canvas, settings)
    if known and key == known_key and (site / file_name(known[0])).is_file():
        return key, known, False
    data = encode(canvas, settings)
    sha = hashlib.sha256(data).hexdigest()
    dest = site / file_name(sha)
    part = dest.with_suffix(f".{os.getpid()}.part")
    try:
        part.write_bytes(data)
        os.replace(part, dest)
    finally:
        part.unlink(missing_ok=True)
    return key, [sha, len(data)], True


def write_if_changed(path: Path, text: str) -> None:
    if not path.is_file() or path.read_text(encoding="utf-8") != text:
        path.write_text(text, encoding="utf-8")


def main() -> None:
    site = OUT / "site"
    site.mkdir(parents=True, exist_ok=True)
    cache_path = OUT / "cache.json"
    cache = json.loads(cache_path.read_text()) if cache_path.is_file() else {}
    canvases = sorted(p for p in PACKS.glob("pack_*/canvases/*") if p.is_dir())
    if not canvases:
        sys.exit(f"No paintings found in {PACKS}")
    jobs = []
    for c in canvases:
        old = cache.get(c.name)
        jobs.append((c, settings_for(c.parts[-3]), site, old and old["file"], old and old["key"]))
    packs: dict[str, dict[str, list]] = {}
    fresh, encoded = {}, 0
    with ProcessPoolExecutor(max(1, (os.cpu_count() or 4) - 3)) as pool:
        for canvas, (key, entry, new) in zip(canvases, pool.map(build, jobs, chunksize=2)):
            packs.setdefault(canvas.parts[-3], {})[canvas.name] = entry
            fresh[canvas.name] = {"key": key, "file": entry}
            encoded += new
    write_if_changed(cache_path, json.dumps(fresh))
    for pack_id, entries in packs.items():
        write_if_changed(PACKS / pack_id / "downloads.json", json.dumps(entries, separators=(",", ":")) + "\n")
    write_if_changed(site / "_headers", "/*\n  Cache-Control: public, max-age=31536000, immutable\n  X-Robots-Tag: noindex\n")
    total = sum(e[1] for p in packs.values() for e in p.values())
    print(f"{len(packs)} packs, {len(canvases)} paintings, {total / 1e6:.1f} MB; {encoded} encoded now")
    for pack_id in sorted(SMALL_PACKS):
        if pack_id in packs:
            print(f"  {pack_id}: {sum(e[1] for e in packs[pack_id].values()) / 1e6:.1f} MB")


if __name__ == "__main__":
    main()
