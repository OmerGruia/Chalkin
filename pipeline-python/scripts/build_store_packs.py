"""Build themed Store Painting Packages (pack_pets, pack_marine, etc.) into client-godot/assets/packs/."""

from __future__ import annotations

import hashlib
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from pipeline.illustrated_pipeline import IllustratedCanvasConfig, process_illustrated_canvas  # noqa: E402

RAW_ROOT = ROOT / "raw_art"
PACKS_ROOT = ROOT.parent / "client-godot" / "assets" / "packs"

STORE_PACK_SPECS: dict[str, dict] = {
    "pack_pets": {
        "title": "Paws & Mischief",
        "biome_theme": "conservatory",
        "canvases": [
            IllustratedCanvasConfig(
                canvas_id="pack_pets_espresso_corgi",
                title="The Espresso Corgi",
                subtitle="Whipped cream & café mischief · Relaxing",
                pack_id="pack_pets",
                category="Pets",
                difficulty="Relaxing",
                target_width=1200,
                target_height=1600,
                target_colors=22,
                min_region_area=320,
                min_inscribed_radius=7.0,
                max_regions=190,
            ),
            IllustratedCanvasConfig(
                canvas_id="pack_pets_yarn_calico",
                title="Tangled Yarn Mischief",
                subtitle="Innocent paws & colorful skeins · Relaxing",
                pack_id="pack_pets",
                category="Pets",
                difficulty="Relaxing",
                target_width=1200,
                target_height=1600,
                target_colors=22,
                min_region_area=320,
                min_inscribed_radius=7.0,
                max_regions=190,
            ),
            IllustratedCanvasConfig(
                canvas_id="pack_pets_bubble_retriever",
                title="Bubble Bath Golden",
                subtitle="Soap bubble crown & rubber duck · Breeze",
                pack_id="pack_pets",
                category="Pets",
                difficulty="Breeze",
                target_width=1200,
                target_height=1600,
                target_colors=18,
                min_region_area=340,
                min_inscribed_radius=7.2,
                max_regions=150,
            ),
            IllustratedCanvasConfig(
                canvas_id="pack_pets_aquarium_cat",
                title="The Goldfish Observer",
                subtitle="Tuxedo cat & calico fantails · Masterpiece",
                pack_id="pack_pets",
                category="Pets",
                difficulty="Masterpiece",
                target_width=1200,
                target_height=1600,
                target_colors=24,
                min_region_area=300,
                min_inscribed_radius=6.8,
                max_regions=210,
            ),
            IllustratedCanvasConfig(
                canvas_id="pack_pets_bakery_dachshund",
                title="The Bakery Loaf",
                subtitle="Warm baguettes & cheeky hound · Relaxing",
                pack_id="pack_pets",
                category="Pets",
                difficulty="Relaxing",
                target_width=1200,
                target_height=1600,
                target_colors=22,
                min_region_area=320,
                min_inscribed_radius=7.0,
                max_regions=190,
            ),
        ],
    },
    "pack_marine": {
        "title": "Deep Blue Sanctuary",
        "biome_theme": "archipelago",
        "canvases": [
            IllustratedCanvasConfig(
                canvas_id="pack_marine_orca_pod",
                title="Orca & Sunlit Breakers",
                subtitle="Mother & calf beneath turquoise waves · Relaxing",
                pack_id="pack_marine",
                category="Marine",
                difficulty="Relaxing",
                target_width=1200,
                target_height=1600,
                target_colors=20,
                min_region_area=320,
                min_inscribed_radius=7.0,
                max_regions=185,
            ),
            IllustratedCanvasConfig(
                canvas_id="pack_marine_blue_whale",
                title="Gentle Blue Whale",
                subtitle="Coral canyon & glowing jellies · Masterpiece",
                pack_id="pack_marine",
                category="Marine",
                difficulty="Masterpiece",
                target_width=1200,
                target_height=1600,
                target_colors=22,
                min_region_area=300,
                min_inscribed_radius=6.8,
                max_regions=200,
            ),
            IllustratedCanvasConfig(
                canvas_id="pack_marine_penguin_dive",
                title="Emperor Penguin Flight",
                subtitle="Bubble trails & crystal icebergs · Breeze",
                pack_id="pack_marine",
                category="Marine",
                difficulty="Breeze",
                target_width=1200,
                target_height=1600,
                target_colors=18,
                min_region_area=340,
                min_inscribed_radius=7.2,
                max_regions=150,
            ),
            IllustratedCanvasConfig(
                canvas_id="pack_marine_whale_shark",
                title="Starry Whale Shark",
                subtitle="Manta rays & sunlit coral reef · Masterpiece",
                pack_id="pack_marine",
                category="Marine",
                difficulty="Masterpiece",
                target_width=1200,
                target_height=1600,
                target_colors=24,
                min_region_area=300,
                min_inscribed_radius=6.8,
                max_regions=210,
            ),
            IllustratedCanvasConfig(
                canvas_id="pack_marine_sea_turtle",
                title="Kelp Forest Sea Turtle",
                subtitle="Sunlit kelp & curious octopus · Relaxing",
                pack_id="pack_marine",
                category="Marine",
                difficulty="Relaxing",
                target_width=1200,
                target_height=1600,
                target_colors=22,
                min_region_area=320,
                min_inscribed_radius=7.0,
                max_regions=190,
            ),
        ],
    },
}


def build_pack(pack_id: str, spec: dict, force: bool = False) -> None:
    pack_dir = PACKS_ROOT / pack_id
    canvases_dir = pack_dir / "canvases"
    raw_dir = RAW_ROOT / pack_id
    summaries = []

    for idx, cfg in enumerate(spec["canvases"]):
        src = raw_dir / f"{cfg.canvas_id}.png"
        if not src.exists():
            src = raw_dir / f"{cfg.canvas_id}.jpg"
        if not src.exists():
            raise FileNotFoundError(f"Missing raw art for {pack_id}: {src}")
        out_dir = canvases_dir / cfg.canvas_id
        if not force and (out_dir / "meta.json").exists() and (out_dir / "art_color.webp").exists():
            meta = json.loads((out_dir / "meta.json").read_text(encoding="utf-8"))
            sha = hashlib.sha256((out_dir / "meta.json").read_bytes()).hexdigest()
            res = {
                "region_count": int(meta["region_count"]),
                "color_count": len(meta["palette"]),
                "meta_sha256": sha,
            }
            print(f"[SKIP] {pack_id}/{cfg.canvas_id}: already built ({res['region_count']} regions)")
        else:
            res = process_illustrated_canvas(src, out_dir, cfg)
            print(
                f"[OK] {pack_id}/{cfg.canvas_id}: {res['region_count']} regions, "
                f"{res['color_count']} colors ({cfg.category} / {cfg.difficulty})"
            )
        summaries.append(
            {
                "canvas_id": cfg.canvas_id,
                "title": cfg.title,
                "subtitle": cfg.subtitle,
                "category": cfg.category,
                "difficulty": cfg.difficulty,
                "has_art_color": True,
                "tier": 1,
                "order_index": idx,
                "region_count": res["region_count"],
                "thumb_path": f"canvases/{cfg.canvas_id}/thumb.webp",
                "meta_path": f"canvases/{cfg.canvas_id}/meta.json",
                "meta_sha256": res["meta_sha256"],
            }
        )

    manifest = {
        "pack_id": pack_id,
        "title": spec["title"],
        "biome_theme": spec["biome_theme"],
        "version": 1,
        "is_free": False,
        "cover_thumb": summaries[0]["thumb_path"],
        "canvases": summaries,
    }
    pack_dir.mkdir(parents=True, exist_ok=True)
    (pack_dir / "pack_manifest.json").write_text(
        json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
    )
    print(f"Wrote {pack_dir / 'pack_manifest.json'} with {len(summaries)} canvases.")


def main() -> None:
    force = "--force" in sys.argv
    for pack_id, spec in STORE_PACK_SPECS.items():
        build_pack(pack_id, spec, force=force)


if __name__ == "__main__":
    main()
