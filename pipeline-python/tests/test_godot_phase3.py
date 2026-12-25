"""Verification tests for Godot Phase 3: Living Atlas, FTUE, Mixing Dish, SaveSync, and Tier 2 bundle."""

from __future__ import annotations

import json
from pathlib import Path
import re

import jsonschema
import numpy as np
from PIL import Image

REPO_ROOT = Path(__file__).resolve().parents[2]
CLIENT_GODOT = REPO_ROOT / "client-godot"
MOCK_CANVASES = CLIENT_GODOT / "assets" / "mock_canvases"
SCHEMA_PATH = REPO_ROOT / "shared-schemas" / "canvas_meta.schema.json"


def test_tier2_mix_mock_canvas_bundle_valid() -> None:
    bundle_dir = MOCK_CANVASES / "demo_conservatory_tier2_mix"
    assert bundle_dir.is_dir(), f"Missing bundle dir: {bundle_dir}"

    meta_path = bundle_dir / "meta.json"
    id_map_path = bundle_dir / "id_map.png"
    lineart_path = bundle_dir / "lineart.png"
    thumb_path = bundle_dir / "thumb.webp"

    assert meta_path.is_file()
    assert id_map_path.is_file()
    assert lineart_path.is_file()
    assert thumb_path.is_file()

    meta = json.loads(meta_path.read_text(encoding="utf-8"))
    schema = json.loads(SCHEMA_PATH.read_text(encoding="utf-8"))
    jsonschema.validate(instance=meta, schema=schema)

    assert meta["difficulty_tier"] == 2
    assert meta["is_ftue"] is False
    assert meta["width"] in (1024, 2048)
    assert meta["height"] == meta["width"]
    assert 90 <= meta["region_count"] <= 179

    palette_by_idx = {p["idx"]: p for p in meta["palette"]}
    mix_entries = [p for p in meta["palette"] if p.get("is_mix") is True]
    assert len(mix_entries) >= 2
    for mix in mix_entries:
        recipe = mix.get("recipe")
        assert isinstance(recipe, list) and len(recipe) == 2
        for ing_idx in recipe:
            assert ing_idx in palette_by_idx
            assert palette_by_idx[ing_idx]["is_mix"] is False

    # Lossless id_map.png: B == 0, A == 255 everywhere
    with Image.open(id_map_path) as im:
        id_arr = np.array(im.convert("RGBA"), dtype=np.uint8)
    assert id_arr.shape[0] == meta["height"]
    assert id_arr.shape[1] == meta["width"]
    assert np.all(id_arr[..., 2] == 0), "id_map.png B channel must be 0"
    assert np.all(id_arr[..., 3] == 255), "id_map.png A channel must be 255"

    # Constant-RGB #2B2521 (43, 37, 33) lineart.png
    with Image.open(lineart_path) as im:
        line_arr = np.array(im.convert("RGBA"), dtype=np.uint8)
    assert np.all(line_arr[..., 0] == 43)
    assert np.all(line_arr[..., 1] == 37)
    assert np.all(line_arr[..., 2] == 33)


def test_atlas_reveal_shader_contract() -> None:
    shader_path = CLIENT_GODOT / "shaders" / "atlas_reveal.gdshader"
    assert shader_path.is_file()
    src = shader_path.read_text(encoding="utf-8")

    assert "shader_type canvas_item;" in src
    for uniform_name in [
        "reveal_progress",
        "paper_grain_tex",
        "bleached_paper_rgb",
        "reduced_motion",
    ]:
        assert re.search(rf"uniform\s+[^;]*\b{re.escape(uniform_name)}\b", src), (
            f"Missing uniform {uniform_name} in atlas_reveal.gdshader"
        )

    assert "varying float v_modulate_alpha;" in src
    assert "v_modulate_alpha = COLOR.a;" in src
    assert "v_modulate_alpha" in src.split("void fragment()")[1]
    assert "pow(" not in src, "atlas_reveal.gdshader must not use pow() (Metal NaN bug)"


def test_gd_scripts_ios_invariants_and_phase3_contracts() -> None:
    gd_files = sorted(CLIENT_GODOT.rglob("*.gd"))
    assert len(gd_files) >= 8

    for gd in gd_files:
        text = gd.read_text(encoding="utf-8")
        assert 'globalize_path("res://' not in text, f"{gd} uses globalize_path on res://"
        assert 'load_from_file("res://' not in text, f"{gd} uses load_from_file on res://"

    save_sync = (CLIENT_GODOT / "autoload" / "save_sync.gd").read_text(encoding="utf-8")
    assert "class_name SaveSync" in save_sync
    assert "static func merge_states(" in save_sync
    assert "paint_by_number" in save_sync
    assert "free_expression" in save_sync
    assert "updated_at_ms" in save_sync

    game_state = (CLIENT_GODOT / "autoload" / "game_state.gd").read_text(encoding="utf-8")
    assert "__%s.json" in game_state
    assert "ftue_completed" in game_state
    assert "unlock_early" in game_state
    assert "completed_canvases" in game_state
    assert "is_tier2_recommended_unlocked" in game_state

    mixing_dish = (CLIENT_GODOT / "scenes" / "canvas" / "mixing_dish.gd").read_text(encoding="utf-8")
    assert "class_name MixingDish" in mixing_dish
    assert "signal mix_unlocked" in mixing_dish
    assert "add_ingredient" in mixing_dish
    assert "show_recipe_hint" in mixing_dish
    assert "reduced_motion" in mixing_dish

    canvas_ctrl = (CLIENT_GODOT / "scenes" / "canvas" / "canvas_controller.gd").read_text(
        encoding="utf-8"
    )
    assert "GameState.theme_changed.disconnect(_on_theme_changed)" in canvas_ctrl
    assert "720.0" in canvas_ctrl
    assert 'preload("res://scenes/canvas/swatch_button.gd")' in canvas_ctrl
    assert "MixingDish" in canvas_ctrl
    assert "_ftue_sweep_chip" in canvas_ctrl

    main_gd = (CLIENT_GODOT / "scenes" / "main.gd").read_text(encoding="utf-8")
    assert "GameState.theme_changed.disconnect(_on_theme_changed)" in main_gd
    assert "GameState.settings_changed.disconnect(_on_settings_changed)" in main_gd
    assert "hero_studio/canvases/hero_first_bloom" in main_gd
    assert "AssetCache.list_atlas_canvases" in main_gd
    assert "AtlasCard" in main_gd

    asset_cache_gd = (CLIENT_GODOT / "autoload" / "asset_cache.gd").read_text(encoding="utf-8")
    assert "ftue_sunlit_fern" in asset_cache_gd
    assert "demo_conservatory_tier2_mix" in asset_cache_gd

    main_tscn = (CLIENT_GODOT / "scenes" / "main.tscn").read_text(encoding="utf-8")
    assert "Chalkin" in main_tscn
    assert "NavPill" in main_tscn
    assert "ProfileDrawer" in main_tscn
