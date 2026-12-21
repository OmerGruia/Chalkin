"""CLI entrypoint for the Chalkin offline CV asset pipeline."""

from __future__ import annotations

import argparse
import json
from pathlib import Path
from typing import Any, Literal

from .bundler import upload_pack_to_r2, write_canvas_bundle, write_pack_manifest
from .illustrated_pipeline import IllustratedCanvasConfig
from .inspector import benchmark_directory, format_scorecard_json, inspect_image
from .palette_assigner import assign_palette
from .qa_gate import assert_qa_pass
from .seed_generator import generate_house_seeds
from .segmenter import segment_canvas


def _discover_canvases(input_dir: Path) -> list[dict[str, Any]]:
    """Discover canvases from pack_spec.json or directory structure."""
    spec_path = input_dir / "pack_spec.json"
    if spec_path.exists():
        spec = json.loads(spec_path.read_text(encoding="utf-8"))
        return spec["canvases"]

    canvases: list[dict[str, Any]] = []
    png_subdirs: list[tuple[Path, list[Path]]] = []
    for sub in sorted([p for p in input_dir.iterdir() if p.is_dir()]):
        layer_files = sorted(sub.glob("layer_*.png")) or sorted(sub.glob("*.png"))
        if layer_files:
            png_subdirs.append((sub, layer_files))

    if png_subdirs:
        for order_idx, (sub, layer_files) in enumerate(png_subdirs):
            echo_file = sub / "echo_annotations.json"
            echo_annotations = (
                json.loads(echo_file.read_text(encoding="utf-8"))
                if echo_file.exists()
                else None
            )
            canvases.append(
                {
                    "canvas_id": sub.name,
                    "title": sub.name.replace("_", " ").title(),
                    "difficulty_tier": 1,
                    "is_ftue": False,
                    "order_index": order_idx,
                    "layers": [str(p) for p in layer_files],
                    "echo_annotations": echo_annotations,
                }
            )
    else:
        for idx, png in enumerate(sorted(input_dir.glob("*.png"))):
            canvases.append(
                {
                    "canvas_id": png.stem,
                    "title": png.stem.replace("_", " ").title(),
                    "difficulty_tier": 1,
                    "is_ftue": False,
                    "order_index": idx,
                    "layers": [str(png)],
                    "echo_annotations": None,
                }
            )
    return canvases


def build_pack(
    input_dir: Path,
    pack_id: str,
    border_mode: Literal["full_bleed", "vignette"],
    output_dir: Path,
    upload: bool = False,
) -> Path:
    """Run the full segmentation, palette, QA, seed, and bundling pipeline for a pack."""
    pack_out_dir = output_dir / pack_id
    pack_out_dir.mkdir(parents=True, exist_ok=True)

    spec_path = input_dir / "pack_spec.json"
    pack_meta: dict[str, Any] = (
        json.loads(spec_path.read_text(encoding="utf-8")) if spec_path.exists() else {}
    )

    canvas_specs = _discover_canvases(input_dir)
    if not canvas_specs:
        raise ValueError(f"No canvases discovered in {input_dir}")

    canvases_summary: list[dict[str, Any]] = []
    for order_idx, cspec in enumerate(canvas_specs):
        canvas_id = cspec["canvas_id"]
        title = cspec.get("title", canvas_id)
        tier = int(cspec.get("difficulty_tier", 1))
        is_ftue = bool(cspec.get("is_ftue", False))
        layer_paths = [
            (input_dir / p if not Path(p).is_absolute() else Path(p))
            for p in cspec["layers"]
        ]
        echo_annotations = cspec.get("echo_annotations")

        seg = segment_canvas(
            layer_sources=layer_paths,
            border_mode=border_mode,
            echo_annotations=echo_annotations,
        )
        palette = assign_palette(seg.regions, is_ftue=is_ftue)

        meta: dict[str, Any] = {
            "canvas_id": canvas_id,
            "pack_id": pack_id,
            "title": title,
            "difficulty_tier": tier,
            "is_ftue": is_ftue,
            "width": seg.width,
            "height": seg.height,
            "layer_count": seg.layer_count,
            "region_count": len(seg.regions),
            "palette": palette,
            "regions": seg.regions,
        }

        assert_qa_pass(seg=seg, meta=meta)
        seeds = generate_house_seeds(canvas_id=canvas_id, regions=seg.regions)
        canvas_out_dir = pack_out_dir / "canvases" / canvas_id
        sha256 = write_canvas_bundle(
            canvas_dir=canvas_out_dir,
            seg=seg,
            meta=meta,
            seeds=seeds,
        )

        canvases_summary.append(
            {
                "canvas_id": canvas_id,
                "title": title,
                "difficulty_tier": tier,
                "is_ftue": is_ftue,
                "layer_count": seg.layer_count,
                "order_index": int(cspec.get("order_index", order_idx)),
                "thumb_path": f"canvases/{canvas_id}/thumb.webp",
                "sha256": sha256,
            }
        )

    write_pack_manifest(
        pack_dir=pack_out_dir,
        pack_id=pack_id,
        title=pack_meta.get("title", pack_id.replace("_", " ").title()),
        biome_theme=pack_meta.get("biome_theme", "meadow"),
        canvases_summary=canvases_summary,
        version=int(pack_meta.get("version", 1)),
        is_free=bool(pack_meta.get("is_free", True)),
        unlocked_ink_textures=pack_meta.get("unlocked_ink_textures"),
        unlocked_swatches=pack_meta.get("unlocked_swatches"),
    )

    if upload:
        upload_pack_to_r2(pack_dir=pack_out_dir, pack_id=pack_id)

    return pack_out_dir


def main(argv: list[str] | None = None) -> int:
    """Parse CLI arguments and dispatch subcommands."""
    parser = argparse.ArgumentParser(prog="python -m pipeline")
    subparsers = parser.add_subparsers(dest="command", required=True)

    bp = subparsers.add_parser("build-pack", help="Build a Chalkin asset pack")
    bp.add_argument("--input-dir", type=Path, required=True)
    bp.add_argument("--pack-id", type=str, required=True)
    bp.add_argument(
        "--border-mode",
        choices=["full_bleed", "vignette"],
        required=True,
    )
    bp.add_argument("--upload", action="store_true", default=False)
    bp.add_argument("--output-dir", type=Path, default=Path("./out"))

    ins = subparsers.add_parser(
        "inspect", help="Generate 5-panel diagnostic sheet and JSON scorecard for an image"
    )
    ins.add_argument("image", type=Path)
    ins.add_argument("--out", type=Path, required=True)
    ins.add_argument("--width", type=int, default=600)
    ins.add_argument("--height", type=int, default=800)
    ins.add_argument("--target-colors", type=int, default=20)
    ins.add_argument("--max-regions", type=int, default=200)
    ins.add_argument("--min-region-area", type=int, default=None)
    ins.add_argument("--min-inscribed-radius", type=float, default=None)

    bm = subparsers.add_parser(
        "benchmark", help="Benchmark pipeline v2 across images in a directory"
    )
    bm.add_argument("dir", type=Path)
    bm.add_argument("--limit", type=int, default=None)
    bm.add_argument("--width", type=int, default=600)
    bm.add_argument("--height", type=int, default=800)
    bm.add_argument("--target-colors", type=int, default=20)
    bm.add_argument("--max-regions", type=int, default=200)

    args = parser.parse_args(argv)
    if args.command == "build-pack":
        out = build_pack(
            input_dir=args.input_dir,
            pack_id=args.pack_id,
            border_mode=args.border_mode,
            output_dir=args.output_dir,
            upload=args.upload,
        )
        print(f"Built pack at {out}")
    elif args.command == "inspect":
        min_area = (
            args.min_region_area
            if args.min_region_area is not None
            else max(80, int(round(320 * (args.width * args.height) / (1200 * 1600))))
        )
        min_rad = (
            args.min_inscribed_radius
            if args.min_inscribed_radius is not None
            else max(3.5, round(7.0 * (args.width / 1200.0), 2))
        )
        cfg = IllustratedCanvasConfig(
            canvas_id=args.image.stem,
            title=args.image.stem.replace("_", " ").title(),
            subtitle="Inspect",
            pack_id="inspect",
            target_width=args.width,
            target_height=args.height,
            target_colors=args.target_colors,
            max_regions=args.max_regions,
            min_region_area=min_area,
            min_inscribed_radius=min_rad,
        )
        scorecard = inspect_image(args.image, args.out, config=cfg)
        print(format_scorecard_json(scorecard))
    elif args.command == "benchmark":
        tpl = IllustratedCanvasConfig(
            canvas_id="benchmark",
            title="Benchmark",
            subtitle="Benchmark",
            pack_id="benchmark",
            target_width=args.width,
            target_height=args.height,
            target_colors=args.target_colors,
            max_regions=args.max_regions,
            min_region_area=max(80, int(round(320 * (args.width * args.height) / (1200 * 1600)))),
            min_inscribed_radius=max(3.5, round(7.0 * (args.width / 1200.0), 2)),
        )
        summary = benchmark_directory(args.dir, limit=args.limit, config_template=tpl)
        print(format_scorecard_json(summary))
    return 0
