"""Verification tests for Godot Phase 2 assets, shaders, scripts, and mock bundles."""

from __future__ import annotations

import json
from pathlib import Path
import re

import jsonschema
import numpy as np
from PIL import Image
import pytest

REPO_ROOT = Path(__file__).resolve().parents[2]
CLIENT_GODOT = REPO_ROOT / "client-godot"
MOCK_CANVASES = CLIENT_GODOT / "assets" / "mock_canvases"
SCHEMA_PATH = REPO_ROOT / "shared-schemas" / "canvas_meta.schema.json"


@pytest.mark.parametrize(
    ("bundle_name", "expected_ftue", "min_regions", "max_regions"),
    [
        ("ftue_sunlit_fern", True, 12, 24),
        ("demo_conservatory_60", False, 40, 89),
    ],
)
def test_mock_canvas_bundle_valid(
    bundle_name: str, expected_ftue: bool, min_regions: int, max_regions: int
) -> None:
    bundle_dir = MOCK_CANVASES / bundle_name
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

    assert meta["is_ftue"] is expected_ftue
    assert min_regions <= meta["region_count"] <= max_regions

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


def test_project_godot_configuration() -> None:
    proj_path = CLIENT_GODOT / "project.godot"
    assert proj_path.is_file()
    text = proj_path.read_text(encoding="utf-8")

    assert "config_version=5" in text
    # The 2D-only iOS engine build ships the Compatibility renderer.
    assert 'renderer/rendering_method="gl_compatibility"' in text
    assert 'renderer/rendering_method.mobile="gl_compatibility"' in text
    assert 'run/main_scene="res://scenes/main.tscn"' in text
    assert 'GameState="*res://autoload/game_state.gd"' in text
    assert 'AudioManager="*res://autoload/audio_manager.gd"' in text
    assert 'IOSBridge="*res://autoload/ios_bridge.gd"' in text
    assert "pointing/emulate_touch_from_mouse=true" not in text


def test_canvas_fill_shader_contract() -> None:
    shader_path = CLIENT_GODOT / "shaders" / "canvas_fill.gdshader"
    assert shader_path.is_file()
    src = shader_path.read_text(encoding="utf-8")

    required_uniforms = [
        "id_map_tex",
        "lineart_tex",
        "lut_color_tex",
        "lut_meta_tex",
        "paper_grain_tex",
        "is_base_layer",
        "paper_base_rgb",
        "bloom_origins",
        "bloom_region_ids",
        "bloom_colors",
        "bloom_duration",
        "reduced_motion",
        "selected_palette_idx",
        "hint_region_id",
        "hovered_region_id",
        "current_time",
    ]
    for uniform_name in required_uniforms:
        assert re.search(rf"uniform\s+[^;]*\b{re.escape(uniform_name)}\b", src), (
            f"Missing uniform {uniform_name} in canvas_fill.gdshader"
        )

    assert "texelFetch" in src
    assert "highp int id" in src
    assert "is_base_layer" in src
    assert "prev_a == 0" in src
    assert "layer_alpha" in src


def _strip_gd_strings_and_comments(src: str) -> str:
    """Remove comments and quoted strings so delimiter balance checks aren't fooled."""
    out: list[str] = []
    i = 0
    n = len(src)
    while i < n:
        ch = src[i]
        if ch == "#":
            while i < n and src[i] != "\n":
                i += 1
        elif ch in ('"', "'"):
            quote = ch
            i += 1
            while i < n:
                if src[i] == "\\":
                    i += 2
                    continue
                if src[i] == quote:
                    i += 1
                    break
                i += 1
        else:
            out.append(ch)
            i += 1
    return "".join(out)


def test_gd_scripts_valid_headers_and_balanced_delimiters() -> None:
    gd_files = sorted(CLIENT_GODOT.rglob("*.gd"))
    assert len(gd_files) >= 6

    for gd in gd_files:
        text = gd.read_text(encoding="utf-8")
        first_non_empty = next(
            (ln.strip() for ln in text.splitlines() if ln.strip() and not ln.strip().startswith("#")),
            "",
        )
        # class_name may come first; a script with no extends is a RefCounted.
        assert first_non_empty.startswith(("extends ", "class_name ")), (
            f"{gd} missing extends/class_name header"
        )

        stripped = _strip_gd_strings_and_comments(text)
        for open_c, close_c in [("(", ")"), ("{", "}"), ("[", "]")]:
            assert stripped.count(open_c) == stripped.count(close_c), (
                f"Unbalanced {open_c}{close_c} in {gd}"
            )
