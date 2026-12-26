"""The scripts that decide which albums reach the App Store."""

import importlib.util
import json
import re
import shutil
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]


def load(name: str):
    spec = importlib.util.spec_from_file_location(name, ROOT / "scripts" / f"{name}.py")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


PBXPROJ = """
		D07CD44E1C5D589C00B7FB28 /* Images.xcassets in Resources */ = {isa = PBXBuildFile; fileRef = D07CD44D1C5D589C00B7FB28 /* Images.xcassets */; };
		AAAAAAAAAAAAAAAAAAAAAAA1 /* Chalkin.pck in Resources */ = {isa = PBXBuildFile; fileRef = AAAAAAAAAAAAAAAAAAAAAAA2 /* Chalkin.pck */; };
		D07CD44D1C5D589C00B7FB28 /* Images.xcassets */ = {isa = PBXFileReference; lastKnownFileType = folder.assetcatalog; path = Images.xcassets; sourceTree = "<group>"; };
		AAAAAAAAAAAAAAAAAAAAAAA2 /* Chalkin.pck */ = {isa = PBXFileReference; lastKnownFileType = file; path = Chalkin.pck; sourceTree = "<group>"; };
				D07CD44D1C5D589C00B7FB28 /* Images.xcassets */,
				AAAAAAAAAAAAAAAAAAAAAAA2 /* Chalkin.pck */,
				D07CD44E1C5D589C00B7FB28 /* Images.xcassets in Resources */,
				AAAAAAAAAAAAAAAAAAAAAAA1 /* Chalkin.pck in Resources */,
				ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
				ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
"""


def test_archives_leave_unreleased_albums_out(tmp_path):
    odr = load("build_odr_packs")
    path = tmp_path / "project.pbxproj"
    path.write_text(PBXPROJ)
    assert odr.patch_pbxproj(path)
    text = path.read_text()
    # Debug and Release both exclude the two files whenever Xcode archives.
    assert text.count('EXCLUDED_SOURCE_FILE_NAMES = "$(inherited) $(UNRELEASED_$(ACTION))";') == 2
    for action in ("install", "archive"):
        assert text.count(f'UNRELEASED_{action} = "ODRUnreleased.xcassets Unreleased.pck";') == 2
        assert text.count(f"EMBED_PACKS_{action} = NO;") == 2
    assert "UNRELEASED_build" not in text
    for name in ("ODRUnreleased.xcassets", "Unreleased.pck"):
        assert text.count(f"/* {name} in Resources */,") == 1
    assert not odr.patch_pbxproj(path), "a second run changes nothing"
    assert path.read_text() == text


def test_a_missing_xcode_project_is_an_error(tmp_path):
    with pytest.raises(SystemExit):
        load("build_odr_packs").patch_pbxproj(tmp_path / "nope.pbxproj")


def test_releasing_an_album(tmp_path, monkeypatch):
    new_album = load("new_album")
    real = new_album.CLIENT
    client = tmp_path / "client-godot"
    for rel in ("assets/albums.json", "assets/albums_unreleased.json", "export_presets.cfg", "ios/Chalkin.storekit"):
        (client / rel).parent.mkdir(parents=True, exist_ok=True)
        shutil.copy(real / rel, client / rel)
    (tmp_path / "docs").mkdir()
    shutil.copy(ROOT / "docs" / "APP_STORE_LISTING.md", tmp_path / "docs")
    monkeypatch.setattr(new_album, "ROOT", tmp_path)
    monkeypatch.setattr(new_album, "CLIENT", client)
    monkeypatch.setattr(new_album, "CATALOG", client / "assets/albums.json")
    monkeypatch.setattr(new_album, "UNRELEASED", client / "assets/albums_unreleased.json")
    monkeypatch.setattr(new_album, "PRESET", client / "export_presets.cfg")

    waiting = new_album.read(new_album.UNRELEASED)
    if not waiting:
        pytest.skip("no unreleased album")
    album = waiting[0]
    before = json.loads((client / "ios/Chalkin.storekit").read_text())["products"]
    new_album.release(album["id"], "2027-01-15")

    products = json.loads((client / "ios/Chalkin.storekit").read_text())["products"]
    assert len(products) == len(before) + 1 and products[-1]["productID"] == album["iap_sku"]
    assert len({p["internalID"] for p in products}) == len(products)
    assert [a["id"] for a in new_album.read(new_album.UNRELEASED)] == [a["id"] for a in waiting[1:]]
    assert album["id"] in [a["id"] for a in new_album.read(new_album.CATALOG)]
    excluded = re.search(r'^exclude_filter="(.*)"$', new_album.PRESET.read_text(), flags=re.M).group(1).split(",")
    assert f"assets/packs/{album['id']}/*" not in excluded
    for a in waiting[1:]:
        assert f"assets/packs/{a['id']}/*" in excluded
    listing = (tmp_path / "docs" / "APP_STORE_LISTING.md").read_text()
    assert f"| `{album['iap_sku']}` |" in listing and f"{len(products) - 1} THEMED PACKS" in listing
    with pytest.raises(SystemExit):
        new_album.release(album["id"], "2027-01-16")


def test_packs_are_built_outside_the_catalog_and_gone_ones_removed(tmp_path, monkeypatch):
    odr = load("build_odr_packs")
    packs = tmp_path / "packs"
    canvas = packs / "pack_a" / "canvases" / "one"
    canvas.mkdir(parents=True)
    (canvas / "meta.json").write_text("{}")
    catalog = tmp_path / "ios" / "ODR.xcassets"
    monkeypatch.setattr(odr, "PACKS_DIR", packs)
    monkeypatch.setattr(odr, "BUILD_IOS_DIR", tmp_path / "ios")
    monkeypatch.setattr(odr, "ODR_XCASSETS_DIR", catalog)
    monkeypatch.setattr(odr, "UNRELEASED_XCASSETS_DIR", tmp_path / "ios" / "ODRUnreleased.xcassets")
    tar = catalog / "pack_a.dataset" / "pack_a.tar"
    assert odr.build_pack_tar("pack_a", tar)[2]
    touched = tar.parent.stat().st_mtime_ns
    assert not odr.build_pack_tar("pack_a", tar)[2]
    assert tar.parent.stat().st_mtime_ns == touched, "an unchanged pack is left alone"

    def broken(*_):
        raise OSError("disk full")

    monkeypatch.setattr(odr, "replace_if_changed", broken)
    with pytest.raises(OSError):
        odr.build_pack_tar("pack_a", tar)
    assert not list(tmp_path.rglob("*.tmp")), "nothing half-written stays behind"

    (catalog / "pack_gone.dataset").mkdir()
    odr.remove_gone_packs(["pack_a"])
    assert [d.name for d in catalog.iterdir()] == ["pack_a.dataset"]
