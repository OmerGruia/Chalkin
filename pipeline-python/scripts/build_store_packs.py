"""RETIRED, kept for reference: running it only prints why. Build themed Store Painting Packages (pack_pets, pack_marine, etc.) into client-godot/assets/packs/."""

from __future__ import annotations

import hashlib
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from pipeline.illustrated_pipeline import (  # noqa: E402
    PIPELINE_VERSION,
    IllustratedCanvasConfig,
    process_illustrated_canvas,
)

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
            IllustratedCanvasConfig(
                canvas_id='pack_marine_kelp_otter',
                title='Sea Otter in Kelp',
                subtitle='Golden kelp & gentle swells · Relaxing',
                pack_id='pack_marine',
                category='Marine',
                difficulty='Relaxing',
                target_width=1200,
                target_height=1600,
                target_colors=22,
                min_region_area=320,
                min_inscribed_radius=7.0,
                max_regions=190,
            ),
            IllustratedCanvasConfig(
                canvas_id='pack_marine_coral_turtle',
                title='Reef Turtle in Sunbeams',
                subtitle='Turquoise light & vibrant corals · Relaxing',
                pack_id='pack_marine',
                category='Marine',
                difficulty='Relaxing',
                target_width=1200,
                target_height=1600,
                target_colors=22,
                min_region_area=320,
                min_inscribed_radius=7.0,
                max_regions=190,
            ),
        ],
    },
    "pack_fantasy": {
        "title": 'Mythic Realms',
        "biome_theme": 'observatory',
        "canvases": [
            IllustratedCanvasConfig(
                canvas_id='pack_fantasy_kitsune_shrine',
                title='Kitsune Torii Shrine',
                subtitle='Nine-tailed fox & snowy lanterns · Masterpiece',
                pack_id='pack_fantasy',
                category='Fantasy',
                difficulty='Masterpiece',
                target_width=1200,
                target_height=1600,
                target_colors=24,
                min_region_area=300,
                min_inscribed_radius=6.8,
                max_regions=210,
            ),
            IllustratedCanvasConfig(
                canvas_id='pack_fantasy_cloud_airship',
                title='Cloud Harbor Airship',
                subtitle='Striped sails & rose-gold spires · Masterpiece',
                pack_id='pack_fantasy',
                category='Fantasy',
                difficulty='Masterpiece',
                target_width=1200,
                target_height=1600,
                target_colors=24,
                min_region_area=300,
                min_inscribed_radius=6.8,
                max_regions=210,
            ),
            IllustratedCanvasConfig(
                canvas_id='pack_fantasy_coral_library',
                title='Abyssal Coral Library',
                subtitle='Glowing jellyfish & sunken tomes · Masterpiece',
                pack_id='pack_fantasy',
                category='Fantasy',
                difficulty='Masterpiece',
                target_width=1200,
                target_height=1600,
                target_colors=24,
                min_region_area=300,
                min_inscribed_radius=6.8,
                max_regions=210,
            ),
            IllustratedCanvasConfig(
                canvas_id='pack_fantasy_witch_balcony',
                title='Twilight Familiar Balcony',
                subtitle='Black cat & crystal astrolabe · Relaxing',
                pack_id='pack_fantasy',
                category='Fantasy',
                difficulty='Relaxing',
                target_width=1200,
                target_height=1600,
                target_colors=22,
                min_region_area=320,
                min_inscribed_radius=7.0,
                max_regions=190,
            ),
            IllustratedCanvasConfig(
                canvas_id='pack_fantasy_orrery_hall',
                title='Celestial Orrery Hall',
                subtitle='Golden spheres & candlelit arches · Masterpiece',
                pack_id='pack_fantasy',
                category='Fantasy',
                difficulty='Masterpiece',
                target_width=1200,
                target_height=1600,
                target_colors=24,
                min_region_area=300,
                min_inscribed_radius=6.8,
                max_regions=210,
            ),
        ],
    },
    "pack_clockwork": {
        "title": 'Brass & Clockwork',
        "biome_theme": 'observatory',
        "canvases": [
            IllustratedCanvasConfig(
                canvas_id='pack_clockwork_armillary_balcony',
                title='Moonlit Armillary Terrace',
                subtitle='Brass sphere & luna moth · Relaxing',
                pack_id='pack_clockwork',
                category='Clockwork',
                difficulty='Relaxing',
                target_width=1200,
                target_height=1600,
                target_colors=22,
                min_region_area=320,
                min_inscribed_radius=7.0,
                max_regions=190,
            ),
            IllustratedCanvasConfig(
                canvas_id='pack_clockwork_nautilus_study',
                title='Nautilus Brass Study',
                subtitle='Deep-sea portholes & samovar glow · Masterpiece',
                pack_id='pack_clockwork',
                category='Clockwork',
                difficulty='Masterpiece',
                target_width=1200,
                target_height=1600,
                target_colors=24,
                min_region_area=300,
                min_inscribed_radius=6.8,
                max_regions=210,
            ),
            IllustratedCanvasConfig(
                canvas_id='pack_clockwork_observatory_train',
                title='Midnight Observatory Train',
                subtitle='Glass dome & brass telescope · Masterpiece',
                pack_id='pack_clockwork',
                category='Clockwork',
                difficulty='Masterpiece',
                target_width=1200,
                target_height=1600,
                target_colors=24,
                min_region_area=300,
                min_inscribed_radius=6.8,
                max_regions=210,
            ),
            IllustratedCanvasConfig(
                canvas_id='pack_clockwork_airship_conservatory',
                title='Sky-Ship Conservatory',
                subtitle='Cloud bridge & sleeping tabby · Masterpiece',
                pack_id='pack_clockwork',
                category='Clockwork',
                difficulty='Masterpiece',
                target_width=1200,
                target_height=1600,
                target_colors=24,
                min_region_area=300,
                min_inscribed_radius=6.8,
                max_regions=210,
            ),
            IllustratedCanvasConfig(
                canvas_id='pack_clockwork_watchmaker_spire',
                title="Watchmaker's Spire Studio",
                subtitle='Tiny gears & sky-ship harbor · Masterpiece',
                pack_id='pack_clockwork',
                category='Clockwork',
                difficulty='Masterpiece',
                target_width=1200,
                target_height=1600,
                target_colors=24,
                min_region_area=300,
                min_inscribed_radius=6.8,
                max_regions=210,
            ),
        ],
    },
    "pack_desert_modern": {
        "title": 'Desert Modern',
        "biome_theme": 'conservatory',
        "canvases": [
            IllustratedCanvasConfig(
                canvas_id='pack_desert_modern_palm_pool',
                title='Palm Springs Poolside',
                subtitle='Breeze blocks & golden umbrella · Breeze',
                pack_id='pack_desert_modern',
                category='Desert Modern',
                difficulty='Breeze',
                target_width=1200,
                target_height=1600,
                target_colors=18,
                min_region_area=340,
                min_inscribed_radius=7.2,
                max_regions=150,
            ),
            IllustratedCanvasConfig(
                canvas_id='pack_desert_modern_sunken_hearth',
                title='Sunken Desert Hearth',
                subtitle='Copper fireplace & saguaro dusk · Relaxing',
                pack_id='pack_desert_modern',
                category='Desert Modern',
                difficulty='Relaxing',
                target_width=1200,
                target_height=1600,
                target_colors=22,
                min_region_area=320,
                min_inscribed_radius=7.0,
                max_regions=190,
            ),
            IllustratedCanvasConfig(
                canvas_id='pack_desert_modern_airstream',
                title='Canyon Airstream Dusk',
                subtitle='Joshua trees & woven picnic rug · Relaxing',
                pack_id='pack_desert_modern',
                category='Desert Modern',
                difficulty='Relaxing',
                target_width=1200,
                target_height=1600,
                target_colors=22,
                min_region_area=320,
                min_inscribed_radius=7.0,
                max_regions=190,
            ),
            IllustratedCanvasConfig(
                canvas_id='pack_desert_modern_tile_shower',
                title='Mojave Tile Courtyard',
                subtitle='Terracotta mosaics & agave pots · Relaxing',
                pack_id='pack_desert_modern',
                category='Desert Modern',
                difficulty='Relaxing',
                target_width=1200,
                target_height=1600,
                target_colors=22,
                min_region_area=320,
                min_inscribed_radius=7.0,
                max_regions=190,
            ),
            IllustratedCanvasConfig(
                canvas_id='pack_desert_modern_artist_studio',
                title='Red Rock Artist Studio',
                subtitle='Drafting table & sunlit ginger cat · Relaxing',
                pack_id='pack_desert_modern',
                category='Desert Modern',
                difficulty='Relaxing',
                target_width=1200,
                target_height=1600,
                target_colors=22,
                min_region_area=320,
                min_inscribed_radius=7.0,
                max_regions=190,
            ),
        ],
    },
    "pack_winter_wonder": {
        "title": 'Winter Hearth',
        "biome_theme": 'conservatory',
        "canvases": [
            IllustratedCanvasConfig(
                canvas_id='pack_winter_wonder_toymaker',
                title="Toymaker's Attic",
                subtitle='Rocking horse & crackling hearth · Masterpiece',
                pack_id='pack_winter_wonder',
                category='Winter',
                difficulty='Masterpiece',
                target_width=1200,
                target_height=1600,
                target_colors=24,
                min_region_area=300,
                min_inscribed_radius=6.8,
                max_regions=210,
            ),
            IllustratedCanvasConfig(
                canvas_id='pack_winter_wonder_bakery',
                title='Snowy Village Bakery',
                subtitle='Frosted panes & evergreen wreaths · Masterpiece',
                pack_id='pack_winter_wonder',
                category='Winter',
                difficulty='Masterpiece',
                target_width=1200,
                target_height=1600,
                target_colors=24,
                min_region_area=300,
                min_inscribed_radius=6.8,
                max_regions=210,
            ),
            IllustratedCanvasConfig(
                canvas_id='pack_winter_wonder_poinsettia',
                title='Poinsettia Greenhouse',
                subtitle='Glasshouse stars & winter pines · Masterpiece',
                pack_id='pack_winter_wonder',
                category='Winter',
                difficulty='Masterpiece',
                target_width=1200,
                target_height=1600,
                target_colors=24,
                min_region_area=300,
                min_inscribed_radius=6.8,
                max_regions=210,
            ),
            IllustratedCanvasConfig(
                canvas_id='pack_winter_wonder_library',
                title='Fireside Library Eve',
                subtitle='Glowing tree & sleeping hound · Masterpiece',
                pack_id='pack_winter_wonder',
                category='Winter',
                difficulty='Masterpiece',
                target_width=1200,
                target_height=1600,
                target_colors=24,
                min_region_area=300,
                min_inscribed_radius=6.8,
                max_regions=210,
            ),
            IllustratedCanvasConfig(
                canvas_id='pack_winter_wonder_forest_tree',
                title='Lantern Forest Tree',
                subtitle='Deer, fox & snowfall glow · Relaxing',
                pack_id='pack_winter_wonder',
                category='Winter',
                difficulty='Relaxing',
                target_width=1200,
                target_height=1600,
                target_colors=22,
                min_region_area=320,
                min_inscribed_radius=7.0,
                max_regions=190,
            ),
            IllustratedCanvasConfig(
                canvas_id='pack_winter_wonder_santas_hearth',
                title="Santa's Hearth & Hound",
                subtitle='Carved toys & golden retriever · Masterpiece',
                pack_id='pack_winter_wonder',
                category='Winter',
                difficulty='Masterpiece',
                target_width=1200,
                target_height=1600,
                target_colors=24,
                min_region_area=300,
                min_inscribed_radius=6.8,
                max_regions=210,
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
        meta_path = out_dir / "meta.json"
        meta = (
            json.loads(meta_path.read_text(encoding="utf-8"))
            if not force and meta_path.exists() and (out_dir / "art_color.webp").exists()
            else None
        )
        if meta is not None and int(meta.get("pipeline_version", 1)) >= PIPELINE_VERSION:
            sha = hashlib.sha256(meta_path.read_bytes()).hexdigest()
            res = {
                "region_count": int(meta["region_count"]),
                "color_count": len(meta["palette"]),
                "meta_sha256": sha,
            }
            print(f"[SKIP] {pack_id}/{cfg.canvas_id}: already built v{meta.get('pipeline_version', 1)} ({res['region_count']} regions)")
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
    raise SystemExit(
        "build_store_packs.py is retired and does nothing.\n"
        "A run would drop 7 shipped paintings from the Clockwork and Winter Wonder manifests, and --force\n"
        "would redraw region shapes, which can break players' saved progress.\n"
        "New packs are built by build_world_packs.py; First Bloom by build_first_painting.py."
    )
