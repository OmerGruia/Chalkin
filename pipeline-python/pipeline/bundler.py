"""Canvas & pack bundler with SHA-256 manifest generation and optional R2 upload."""

from __future__ import annotations

import hashlib
import json
import mimetypes
import os
from pathlib import Path
from typing import Any

import boto3
import jsonschema
import numpy as np
from PIL import Image, ImageOps

from .qa_gate import load_schema
from .segmenter import CanvasSegmentationResult, encode_id_map_rgba

PAPER_BG_RGB = (244, 241, 222)  # #F4F1DE
THUMB_SIZE = (512, 512)


def _sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def _composite_thumbnail(seg: CanvasSegmentationResult, out_path: Path) -> None:
    """Render a 512x512 WebP thumbnail compositing all layers with proper occlusion."""
    canvas = Image.new("RGBA", (seg.width, seg.height), (*PAPER_BG_RGB, 255))
    for lr in seg.layers:
        if lr.layer_idx > 0:
            # Upper layers occlude lower layers on ~exterior_mask with opaque paper before ink.
            occ = np.zeros((seg.height, seg.width, 4), dtype=np.uint8)
            opaque = ~lr.exterior_mask
            occ[opaque, 0] = PAPER_BG_RGB[0]
            occ[opaque, 1] = PAPER_BG_RGB[1]
            occ[opaque, 2] = PAPER_BG_RGB[2]
            occ[opaque, 3] = 255
            canvas = Image.alpha_composite(canvas, Image.fromarray(occ, mode="RGBA"))
        layer_img = Image.fromarray(lr.lineart_rgba, mode="RGBA")
        canvas = Image.alpha_composite(canvas, layer_img)
    thumb = ImageOps.pad(
        canvas.convert("RGB"),
        THUMB_SIZE,
        method=Image.Resampling.LANCZOS,
        color=PAPER_BG_RGB,
    )
    thumb.save(out_path, format="WEBP", quality=85)


def write_canvas_bundle(
    canvas_dir: Path,
    seg: CanvasSegmentationResult,
    meta: dict[str, Any],
    seeds: list[dict[str, Any]],
) -> str:
    """Write meta.json, lineart/id_map PNGs, thumb.webp, and seeds.json.

    Returns the SHA-256 hex digest of meta.json.
    """
    canvas_dir.mkdir(parents=True, exist_ok=True)

    meta_path = canvas_dir / "meta.json"
    meta_path.write_text(
        json.dumps(meta, indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
    )

    if seg.layer_count == 1:
        lr = seg.layers[0]
        Image.fromarray(lr.lineart_rgba, mode="RGBA").save(
            canvas_dir / "lineart.png", format="PNG"
        )
        Image.fromarray(encode_id_map_rgba(lr.id_map), mode="RGBA").save(
            canvas_dir / "id_map.png", format="PNG"
        )
    else:
        for lr in seg.layers:
            layer_dir = canvas_dir / "layers" / f"layer_{lr.layer_idx}"
            layer_dir.mkdir(parents=True, exist_ok=True)
            Image.fromarray(lr.lineart_rgba, mode="RGBA").save(
                layer_dir / "lineart.png", format="PNG"
            )
            Image.fromarray(encode_id_map_rgba(lr.id_map), mode="RGBA").save(
                layer_dir / "id_map.png", format="PNG"
            )

    _composite_thumbnail(seg, canvas_dir / "thumb.webp")

    seeds_path = canvas_dir / "seeds.json"
    seeds_path.write_text(
        json.dumps(seeds, separators=(",", ":"), ensure_ascii=False), encoding="utf-8"
    )

    return _sha256_file(meta_path)


def write_pack_manifest(
    pack_dir: Path,
    pack_id: str,
    title: str,
    biome_theme: str,
    canvases_summary: list[dict[str, Any]],
    version: int = 1,
    is_free: bool = True,
    unlocked_ink_textures: list[int] | None = None,
    unlocked_swatches: list[str] | None = None,
    schemas_dir: Path | None = None,
) -> dict[str, Any]:
    """Write and schema-validate pack_manifest.json."""
    if not canvases_summary:
        raise ValueError("Cannot write pack_manifest.json with 0 canvases")

    manifest: dict[str, Any] = {
        "pack_id": pack_id,
        "title": title,
        "biome_theme": biome_theme,
        "version": version,
        "is_free": is_free,
        "cover_thumb": canvases_summary[0]["thumb_path"],
        "unlocked_ink_textures": (
            unlocked_ink_textures if unlocked_ink_textures is not None else [0, 1]
        ),
        "unlocked_swatches": (
            unlocked_swatches
            if unlocked_swatches is not None
            else ["#E07A5F", "#81B29A", "#F2CC8F", "#577590"]
        ),
        "canvases": canvases_summary,
    }

    schema = load_schema("pack_manifest.schema.json", schemas_dir=schemas_dir)
    jsonschema.validate(instance=manifest, schema=schema)

    manifest_path = pack_dir / "pack_manifest.json"
    manifest_path.write_text(
        json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
    )
    return manifest


def upload_pack_to_r2(
    pack_dir: Path,
    pack_id: str,
    bucket: str | None = None,
    endpoint_url: str | None = None,
) -> list[str]:
    """Upload all files in pack_dir to Cloudflare R2 via boto3 S3-compatible API."""
    bucket_name = bucket or os.environ["R2_BUCKET"]
    endpoint = endpoint_url or os.environ["R2_ENDPOINT_URL"]

    client = boto3.client(
        "s3",
        endpoint_url=endpoint,
        aws_access_key_id=os.environ.get("R2_ACCESS_KEY_ID"),
        aws_secret_access_key=os.environ.get("R2_SECRET_ACCESS_KEY"),
        region_name="auto",
    )

    content_types = {
        ".json": "application/json",
        ".png": "image/png",
        ".webp": "image/webp",
    }
    uploaded_keys: list[str] = []
    for file_path in sorted(pack_dir.rglob("*")):
        if not file_path.is_file():
            continue
        rel = file_path.relative_to(pack_dir).as_posix()
        key = f"packs/{pack_id}/{rel}"
        ctype = (
            content_types.get(file_path.suffix.lower())
            or mimetypes.guess_type(file_path.name)[0]
            or "application/octet-stream"
        )
        client.upload_file(
            str(file_path),
            bucket_name,
            key,
            ExtraArgs={"ContentType": ctype},
        )
        uploaded_keys.append(key)

    return uploaded_keys
