"""Build the Sprint 1 'hero_studio' full-color illustrated canvases."""

from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "pipeline-python"))

from pipeline.illustrated_pipeline import (  # noqa: E402
    IllustratedCanvasConfig,
    process_illustrated_canvas,
)

RAW_DIR = ROOT / "pipeline-python" / "raw_art"
PACK_DIR = ROOT / "client-godot" / "assets" / "packs" / "hero_studio"
CANVASES_DIR = PACK_DIR / "canvases"

HERO_SPECS = [
    IllustratedCanvasConfig(
        canvas_id="hero_camellia_teacup",
        title="Camellia & Porcelain",
        subtitle="Sunlit afternoon tea · Breeze",
        pack_id="hero_studio",
        category="Botanical",
        difficulty="Breeze",
        target_width=1200,
        target_height=1600,
        target_colors=18,
        min_region_area=340,
        min_inscribed_radius=7.2,
        max_regions=140,
    ),
    IllustratedCanvasConfig(
        canvas_id="hero_kumquat_bonsai",
        title="Kumquat Veranda",
        subtitle="Porcelain bonsai & shoji light · Relaxing",
        pack_id="hero_studio",
        category="Botanical",
        difficulty="Relaxing",
        target_width=1200,
        target_height=1600,
        target_colors=22,
        min_region_area=320,
        min_inscribed_radius=7.0,
        max_regions=190,
    ),
    IllustratedCanvasConfig(
        canvas_id="hero_conservatory_robin",
        title="Morning Conservatory",
        subtitle="Garden robin & rose terracotta · Relaxing",
        pack_id="hero_studio",
        category="Cozy Spaces",
        difficulty="Relaxing",
        target_width=1200,
        target_height=1600,
        target_colors=22,
        min_region_area=320,
        min_inscribed_radius=7.0,
        max_regions=190,
    ),
    IllustratedCanvasConfig(
        canvas_id="hero_celestial_owl",
        title="Observatory Owl",
        subtitle="Lantern light & crescent moon · Relaxing",
        pack_id="hero_studio",
        category="Celestial",
        difficulty="Relaxing",
        target_width=1200,
        target_height=1600,
        target_colors=22,
        min_region_area=320,
        min_inscribed_radius=7.0,
        max_regions=190,
    ),
    IllustratedCanvasConfig(
        canvas_id="hero_jade_dragon_portrait",
        title="Keeper of the Jade Dragon",
        subtitle="Silk kimono & blossom pins · Masterpiece",
        pack_id="hero_studio",
        category="Portraits",
        difficulty="Masterpiece",
        target_width=1200,
        target_height=1600,
        target_colors=24,
        min_region_area=300,
        min_inscribed_radius=6.8,
        max_regions=210,
    ),
    IllustratedCanvasConfig(
        canvas_id="hero_bookshop_cat",
        title="Bookshop Window Cat",
        subtitle="Sunlit tabby & vintage books · Breeze",
        pack_id="hero_studio",
        category="Cozy Spaces",
        difficulty="Breeze",
        target_width=1200,
        target_height=1600,
        target_colors=18,
        min_region_area=340,
        min_inscribed_radius=7.2,
        max_regions=140,
    ),
    IllustratedCanvasConfig(
        canvas_id="hero_peony_vase",
        title="Peonies in Celadon",
        subtitle="Blush blooms & oak table · Breeze",
        pack_id="hero_studio",
        category="Botanical",
        difficulty="Breeze",
        target_width=1200,
        target_height=1600,
        target_colors=18,
        min_region_area=340,
        min_inscribed_radius=7.2,
        max_regions=140,
    ),
    IllustratedCanvasConfig(
        canvas_id="hero_amalfi_terrace",
        title="Amalfi Lemon Terrace",
        subtitle="Coastal balcony & sailboats · Relaxing",
        pack_id="hero_studio",
        category="Cozy Spaces",
        difficulty="Relaxing",
        target_width=1200,
        target_height=1600,
        target_colors=22,
        min_region_area=320,
        min_inscribed_radius=7.0,
        max_regions=190,
    ),
    IllustratedCanvasConfig(
        canvas_id="hero_koi_garden",
        title="Koi & Waterlily Bridge",
        subtitle="Tranquil garden pond · Relaxing",
        pack_id="hero_studio",
        category="Botanical",
        difficulty="Relaxing",
        target_width=1200,
        target_height=1600,
        target_colors=22,
        min_region_area=320,
        min_inscribed_radius=7.0,
        max_regions=190,
    ),
    IllustratedCanvasConfig(
        canvas_id="hero_starlight_fox",
        title="Moonlit Fox & Lanterns",
        subtitle="Starry meadow & brass lamp · Relaxing",
        pack_id="hero_studio",
        category="Celestial",
        difficulty="Relaxing",
        target_width=1200,
        target_height=1600,
        target_colors=22,
        min_region_area=320,
        min_inscribed_radius=7.0,
        max_regions=190,
    ),
    IllustratedCanvasConfig(
        canvas_id="hero_lighthouse_cove",
        title="Harbor Lighthouse Dawn",
        subtitle="Wildflower cliffs & dawn cove · Relaxing",
        pack_id="hero_studio",
        category="Celestial",
        difficulty="Relaxing",
        target_width=1200,
        target_height=1600,
        target_colors=22,
        min_region_area=320,
        min_inscribed_radius=7.0,
        max_regions=190,
    ),
    IllustratedCanvasConfig(
        canvas_id="hero_pottery_studio",
        title="Sunlit Ceramic Studio",
        subtitle="Glazed stoneware & eucalyptus · Relaxing",
        pack_id="hero_studio",
        category="Cozy Spaces",
        difficulty="Relaxing",
        target_width=1200,
        target_height=1600,
        target_colors=22,
        min_region_area=320,
        min_inscribed_radius=7.0,
        max_regions=190,
    ),
    IllustratedCanvasConfig(
        canvas_id="hero_kyoto_alley",
        title="Kyoto Lantern Dusk",
        subtitle="Sakura eaves & warm lanterns · Masterpiece",
        pack_id="hero_studio",
        category="Cozy Spaces",
        difficulty="Masterpiece",
        target_width=1200,
        target_height=1600,
        target_colors=24,
        min_region_area=300,
        min_inscribed_radius=6.8,
        max_regions=210,
    ),
    IllustratedCanvasConfig(
        canvas_id="hero_autumn_portrait",
        title="Autumn Maple & Crane",
        subtitle="Indigo silk & crimson leaves · Masterpiece",
        pack_id="hero_studio",
        category="Portraits",
        difficulty="Masterpiece",
        target_width=1200,
        target_height=1600,
        target_colors=24,
        min_region_area=300,
        min_inscribed_radius=6.8,
        max_regions=210,
    ),
    IllustratedCanvasConfig(
        canvas_id="hero_bluebird_sakura",
        title="Bluebird & Sakura",
        subtitle="Cherry blossoms & pastel dawn · Breeze",
        pack_id="hero_studio",
        category="Botanical",
        difficulty="Breeze",
        target_width=1200,
        target_height=1600,
        target_colors=18,
        min_region_area=340,
        min_inscribed_radius=7.2,
        max_regions=140,
    ),
    IllustratedCanvasConfig(
        canvas_id="hero_parisian_patisserie",
        title="Morning Patisserie",
        subtitle="Croissants, berries & striped awning · Relaxing",
        pack_id="hero_studio",
        category="Cozy Spaces",
        difficulty="Relaxing",
        target_width=1200,
        target_height=1600,
        target_colors=22,
        min_region_area=320,
        min_inscribed_radius=7.0,
        max_regions=190,
    ),
    IllustratedCanvasConfig(
        canvas_id="hero_rainy_reading_nook",
        title="Rainy Reading Nook",
        subtitle="Warm bay window & knitted throw · Relaxing",
        pack_id="hero_studio",
        category="Cozy Spaces",
        difficulty="Relaxing",
        target_width=1200,
        target_height=1600,
        target_colors=22,
        min_region_area=320,
        min_inscribed_radius=7.0,
        max_regions=190,
    ),
    IllustratedCanvasConfig(
        canvas_id="hero_sunhat_portrait",
        title="Sunhat & Sunflowers",
        subtitle="Summer meadow bouquet · Relaxing",
        pack_id="hero_studio",
        category="Portraits",
        difficulty="Relaxing",
        target_width=1200,
        target_height=1600,
        target_colors=22,
        min_region_area=320,
        min_inscribed_radius=7.0,
        max_regions=190,
    ),
    IllustratedCanvasConfig(
        canvas_id="hero_venetian_gondola",
        title="Venetian Flower Gondola",
        subtitle="Sunflowers, roses & canal light · Masterpiece",
        pack_id="hero_studio",
        category="Botanical",
        difficulty="Masterpiece",
        target_width=1200,
        target_height=1600,
        target_colors=24,
        min_region_area=300,
        min_inscribed_radius=6.8,
        max_regions=210,
    ),
    IllustratedCanvasConfig(
        canvas_id="hero_alpine_chalet",
        title="Alpine Chalet Bakery",
        subtitle="Wildflower valley & mountain peaks · Masterpiece",
        pack_id="hero_studio",
        category="Cozy Spaces",
        difficulty="Masterpiece",
        target_width=1200,
        target_height=1600,
        target_colors=24,
        min_region_area=300,
        min_inscribed_radius=6.8,
        max_regions=210,
    ),
]


def main() -> None:
    summaries = []
    for idx, cfg in enumerate(HERO_SPECS):
        src = RAW_DIR / f"{cfg.canvas_id}.png"
        if not src.exists():
            src = RAW_DIR / f"{cfg.canvas_id}.jpg"
        if not src.exists():
            raise FileNotFoundError(f"Missing hero raw art: {src}")
        out_dir = CANVASES_DIR / cfg.canvas_id
        # Skip already-built canvases if meta.json + art_color.webp already exist (unless --force)
        if "--force" not in sys.argv and (out_dir / "meta.json").exists() and (out_dir / "art_color.webp").exists():
            meta = json.loads((out_dir / "meta.json").read_text(encoding="utf-8"))
            import hashlib
            sha = hashlib.sha256((out_dir / "meta.json").read_bytes()).hexdigest()
            res = {
                "region_count": int(meta["region_count"]),
                "color_count": len(meta["palette"]),
                "meta_sha256": sha,
            }
            print(f"[SKIP] {cfg.canvas_id}: already built ({res['region_count']} regions)")
        else:
            res = process_illustrated_canvas(src, out_dir, cfg)
            print(
                f"[OK] {cfg.canvas_id}: {res['region_count']} regions, "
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
        "pack_id": "hero_studio",
        "title": "Chalkin Studio",
        "biome_theme": "conservatory",
        "version": 1,
        "is_free": True,
        "cover_thumb": summaries[0]["thumb_path"],
        "unlocked_ink_textures": [0, 1],
        "unlocked_swatches": ["#E07A5F", "#81B29A", "#F2CC8F", "#577590"],
        "canvases": summaries,
    }
    PACK_DIR.mkdir(parents=True, exist_ok=True)
    (PACK_DIR / "pack_manifest.json").write_text(
        json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
    )
    print(f"Wrote {PACK_DIR / 'pack_manifest.json'} with {len(summaries)} hero canvases.")


if __name__ == "__main__":
    main()
