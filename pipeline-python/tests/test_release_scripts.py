"""The scripts that decide which albums reach the App Store."""

import importlib.util
import io
import json
import re
import shutil
import struct
import zlib
from pathlib import Path

import numpy as np
import pytest
from PIL import Image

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
			buildPhases = (
				D0BCFE3018AEBDA2004A7AAE /* Sources */,
			);
/* Begin PBXSourcesBuildPhase section */
"""


OLD_ODR = """
		589384020000000000000001 /* ODR.xcassets in Resources */ = {isa = PBXBuildFile; fileRef = 589384020000000000000002 /* ODR.xcassets */; };
		589384020000000000000004 /* ODRUnreleased.xcassets */ = {isa = PBXFileReference; path = ODRUnreleased.xcassets; };
				EMBED_ASSET_PACKS_IN_PRODUCT_BUNDLE = "$(EMBED_PACKS_$(ACTION))";
				EMBED_PACKS_install = NO;
				UNRELEASED_install = "ODRUnreleased.xcassets Unreleased.pck";
				ENABLE_ON_DEMAND_RESOURCES = YES;
				IPHONEOS_DEPLOYMENT_TARGET = 15.0;
"""


@pytest.mark.parametrize("before", [PBXPROJ, PBXPROJ + OLD_ODR])
def test_archives_leave_unreleased_albums_out(tmp_path, before):
    ios = load("patch_ios_downloads")
    path = tmp_path / "project.pbxproj"
    path.write_text(before)
    assert ios.main(path)
    text = path.read_text()
    # Debug and Release both exclude the file whenever Xcode archives.
    assert text.count('EXCLUDED_SOURCE_FILE_NAMES = "$(inherited) $(UNRELEASED_$(ACTION))";') == 2
    for action in ("install", "archive"):
        assert text.count(f"UNRELEASED_{action} = Unreleased.pck;") == 2
    assert "UNRELEASED_build" not in text
    assert text.count("/* Unreleased.pck in Resources */,") == 1
    assert "ODR" not in text and "EMBED_PACKS" not in text and "15.0" not in text
    assert text.count("ENABLE_ON_DEMAND_RESOURCES = NO;") == 2
    assert text.index("/* Release gate */,") < text.index("/* Sources */,") and "release_check.py" in text
    assert not ios.main(path), "a second run changes nothing"


def test_a_missing_xcode_project_is_an_error(tmp_path):
    with pytest.raises(SystemExit):
        load("patch_ios_downloads").main(tmp_path / "nope.pbxproj")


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


def unpack(data: bytes) -> dict[str, bytes]:
    size = struct.unpack("<I", data[:4])[0]
    at, out = 4 + size, {}
    for name, stored, unpacked in json.loads(data[4:at]):
        part = data[at : at + stored]
        out[name] = zlib.decompress(part) if unpacked else part
        at += stored
    assert at == len(data)
    return out


def test_downloads_keep_ids_and_ink_exact(tmp_path, monkeypatch):
    dl = load("build_downloads")
    canvas = tmp_path / "packs" / "pack_a" / "canvases" / "one"
    canvas.mkdir(parents=True)
    rng = np.random.default_rng(1)
    ids = np.zeros((64, 48, 4), np.uint8)
    ids[..., :2] = rng.integers(0, 4, (64, 48, 2))
    ids[..., 3] = 255
    ink = np.zeros((64, 48, 4), np.uint8)
    ink[..., 3] = rng.integers(0, 256, (64, 48))
    ink[ink[..., 3] > 0, :3] = (43, 37, 33)
    Image.fromarray(ids).save(canvas / "id_map.png")
    Image.fromarray(ink).save(canvas / "lineart.png")
    Image.fromarray(rng.integers(0, 256, (64, 48, 3), np.uint8)).save(canvas / "art_color.webp", quality=95)
    (canvas / "meta.json").write_text('{"title": "One"}')

    def pixels(data: bytes) -> np.ndarray:
        return np.asarray(Image.open(io.BytesIO(data)).convert("RGBA"))

    exact, small = (unpack(dl.encode(canvas, s)) for s in (dl.EXACT, dl.SMALL))
    for files in (exact, small):
        assert np.array_equal(pixels(files["id_map.webp"]), ids)
        assert (pixels(files["lineart.webp"])[..., :3] == (43, 37, 33)).all()
        assert files["meta.json"] == b'{"title": "One"}'
    assert np.array_equal(pixels(exact["lineart.webp"])[..., 3], ink[..., 3])
    assert exact["art_color.webp"] == (canvas / "art_color.webp").read_bytes()
    levels = pixels(small["lineart.webp"])[..., 3]
    assert len(np.unique(levels)) == 16 and np.abs(levels.astype(int) - ink[..., 3]).max() <= 9

    # Unchanged paintings are not encoded again; a lost file is.
    site = tmp_path / "site"
    site.mkdir()
    key, entry, new = dl.build((canvas, dl.EXACT, site, None, None))
    assert new and (site / dl.file_name(entry[0])).stat().st_size == entry[1]
    assert dl.build((canvas, dl.EXACT, site, entry, key)) == (key, entry, False)
    assert dl.build((canvas, dl.SMALL, site, entry, key))[2]
    (site / dl.file_name(entry[0])).unlink()
    assert dl.build((canvas, dl.EXACT, site, entry, key)) == (key, entry, True)
    assert not list(site.glob("*.part"))


def test_set_version_changes_all_three_places_and_nothing_else(tmp_path):
    mod = load("set_version")
    client, xcode = tmp_path / "client-godot", tmp_path / "build-ios"
    client.mkdir()
    (xcode / "Chalkin.xcodeproj").mkdir(parents=True)
    for name in ("export_presets.cfg", "project.godot"):
        shutil.copy(ROOT / "client-godot" / name, client / name)
    project = xcode / "Chalkin.xcodeproj/project.pbxproj"
    project.write_text(2 * "CURRENT_PROJECT_VERSION = 1;\nMARKETING_VERSION = 1.0.0;\nIPHONEOS_DEPLOYMENT_TARGET = 17.0;\n")
    before = {p: p.read_text().splitlines() for p in (*client.iterdir(), project)}

    mod.main(["7.8.9", "41"], tmp_path, xcode)
    assert mod.main([], tmp_path, xcode) == 0
    changed = {p.name: sum(a != b for a, b in zip(old, p.read_text().splitlines(), strict=True)) for p, old in before.items()}
    assert changed == {"export_presets.cfg": 2, "project.godot": 1, "project.pbxproj": 4}

    # One place out of step is noticed, and the next build number follows the highest one.
    project.write_text(project.read_text().replace("= 41;", "= 50;", 1))
    assert mod.main([], tmp_path, xcode) == 1
    mod.main(["7.8.9"], tmp_path, xcode)
    assert mod.read(tmp_path, xcode) == {"version": {"7.8.9"}, "build": {"51"}}
    with pytest.raises(SystemExit):
        mod.main(["7.8"], tmp_path, xcode)


@pytest.fixture
def gate(tmp_path, monkeypatch):
    """release_check.py for a small made-up project whose checks have passed."""
    mod = load("release_check")
    xcode = tmp_path / "build-ios"
    xcode.mkdir()
    (xcode / "Chalkin.pck").write_bytes(b"game")
    for name, value in {"ROOT": tmp_path, "XCODE": xcode, "PCK": xcode / "Chalkin.pck", "STAMP": xcode / "release_ok.json", "RECORDS": tmp_path / "docs/releases"}.items():
        monkeypatch.setattr(mod, name, value)
    monkeypatch.setattr(mod, "version", lambda: ("1.1.0", "2"))
    monkeypatch.setattr(mod, "git", lambda *args: "tree1")
    monkeypatch.setattr(mod, "CHECKS", [("Fine", lambda tmp: "yes")])
    monkeypatch.setenv("ACTION", "install")
    assert mod.archive_gate() == 1, "no archive before the checks ran"
    assert mod.check_all(False) == 0
    return mod


def test_archiving_needs_a_passed_check_of_this_game_file(gate, monkeypatch):
    assert gate.archive_gate() == 0
    gate.PCK.write_bytes(b"another game")
    assert gate.archive_gate() == 1
    monkeypatch.setenv("ACTION", "build")
    assert gate.archive_gate() == 0, "normal builds are never stopped"
    monkeypatch.setenv("ACTION", "install")
    gate.PCK.write_bytes(b"game")
    monkeypatch.setattr(gate, "version", lambda: ("1.1.0", "3"))
    assert gate.archive_gate() == 1, "another build number"
    monkeypatch.setattr(gate, "version", lambda: ("1.1.0", "2"))
    monkeypatch.setattr(gate, "git", lambda *args: "tree2")
    assert gate.archive_gate() == 1, "the game changed"


def test_a_failed_check_takes_the_permission_away(gate, monkeypatch):
    def broken(tmp):
        raise gate.Failed("no")

    monkeypatch.setattr(gate, "CHECKS", [("Fine", lambda tmp: "yes"), ("Broken", broken)])
    assert gate.check_all(False) == 1
    assert gate.archive_gate() == 1 and gate.ready() == 1


def test_every_step_is_ticked_before_submitting(gate):
    record = gate.RECORDS / "1.1.0-2.md"
    text = record.read_text()
    assert len(gate.open_steps(text)) >= 8 and gate.ready() == 1
    record.write_text(text.replace("- [ ]", "- [x]"))
    assert gate.ready() == 0
    assert gate.check_all(False) == 0 and gate.ready() == 0, "the same game file keeps its ticks"
    record.write_text(text.replace("- [ ]", "- [x]").replace("- [x]", "- [-]", 1))
    assert gate.ready() == 1, "leaving a step out needs a reason"
    record.write_text(re.sub(r"- \[-\] (.*)", r"- [-] \1 Reason: no new pack", record.read_text()))
    assert gate.ready() == 0
    gate.PCK.write_bytes(b"new game")
    assert gate.check_all(False) == 0 and gate.ready() == 1, "a new game file is tested again by people"


def test_an_urgent_fix_leaves_out_only_the_friends_and_the_slow_rollout(gate):
    steps = gate.open_steps(gate.new_record("1.1.0", "2", False, []))
    urgent = gate.open_steps(gate.new_record("1.1.1", "3", True, []))
    assert set(urgent) < set(steps) and len(steps) - len(urgent) == 2


FULL_PBXPROJ = """// !$*UTF8*$!
{
	archiveVersion = 1;
	classes = {
	};
	objectVersion = 54;
	objects = {

/* Begin PBXBuildFile section */
		D07CD44E1C5D589C00B7FB28 /* Images.xcassets in Resources */ = {isa = PBXBuildFile; fileRef = D07CD44D1C5D589C00B7FB28 /* Images.xcassets */; };
		D0BCFE7818AEBFEB004A7AAE /* Chalkin.pck in Resources */ = {isa = PBXBuildFile; fileRef = D0BCFE7718AEBFEB004A7AAE /* Chalkin.pck */; };
/* End PBXBuildFile section */

/* Begin PBXCopyFilesBuildPhase section */
		90A13CD024AA68E500E8464F /* Embed Frameworks */ = {
			isa = PBXCopyFilesBuildPhase;
			buildActionMask = 2147483647;
			dstPath = "";
			dstSubfolderSpec = 10;
			files = (
			);
			name = "Embed Frameworks";
			runOnlyForDeploymentPostprocessing = 0;
		};
/* End PBXCopyFilesBuildPhase section */

/* Begin PBXFileReference section */
		D07CD44D1C5D589C00B7FB28 /* Images.xcassets */ = {isa = PBXFileReference; lastKnownFileType = folder.assetcatalog; path = Images.xcassets; sourceTree = "<group>"; };
		D0BCFE3418AEBDA2004A7AAE /* Chalkin.app */ = {isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = Chalkin.app; sourceTree = BUILT_PRODUCTS_DIR; };
		D0BCFE7718AEBFEB004A7AAE /* Chalkin.pck */ = {isa = PBXFileReference; lastKnownFileType = file; path = Chalkin.pck; sourceTree = "<group>"; };
/* End PBXFileReference section */

/* Begin PBXFrameworksBuildPhase section */
		D0BCFE3118AEBDA2004A7AAE /* Frameworks */ = {
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		};
/* End PBXFrameworksBuildPhase section */

/* Begin PBXGroup section */
		D0BCFE2B18AEBDA2004A7AAE = {
			isa = PBXGroup;
			children = (
				D0BCFE7718AEBFEB004A7AAE /* Chalkin.pck */,
				D0BCFE3518AEBDA2004A7AAE /* Products */,
			);
			sourceTree = "<group>";
		};
		D0BCFE3518AEBDA2004A7AAE /* Products */ = {
			isa = PBXGroup;
			children = (
				D0BCFE3418AEBDA2004A7AAE /* Chalkin.app */,
			);
			name = Products;
			sourceTree = "<group>";
		};
/* End PBXGroup section */

/* Begin PBXNativeTarget section */
		D0BCFE3318AEBDA2004A7AAE /* Chalkin */ = {
			isa = PBXNativeTarget;
			buildConfigurationList = D0BCFE7118AEBDA3004A7AAE /* Build configuration list for PBXNativeTarget "Chalkin" */;
			buildPhases = (
				D0BCFE3018AEBDA2004A7AAE /* Sources */,
				D0BCFE3118AEBDA2004A7AAE /* Frameworks */,
				D0BCFE3218AEBDA2004A7AAE /* Resources */,
				90A13CD024AA68E500E8464F /* Embed Frameworks */,
			);
			buildRules = (
			);
			dependencies = (
			);
			name = Chalkin;
			productName = Chalkin;
			productReference = D0BCFE3418AEBDA2004A7AAE /* Chalkin.app */;
			productType = "com.apple.product-type.application";
		};
/* End PBXNativeTarget section */

/* Begin PBXProject section */
		D0BCFE2C18AEBDA2004A7AAE /* Project object */ = {
			isa = PBXProject;
			attributes = {
				TargetAttributes = {
					D0BCFE3318AEBDA2004A7AAE = {
						DevelopmentTeam = V8K325A2N2;
						ProvisioningStyle = Automatic;
					};
				};
			};
			buildConfigurationList = D0BCFE2F18AEBDA2004A7AAE /* Build configuration list for PBXProject "Chalkin" */;
			mainGroup = D0BCFE2B18AEBDA2004A7AAE;
			productRefGroup = D0BCFE3518AEBDA2004A7AAE /* Products */;
			targets = (
				D0BCFE3318AEBDA2004A7AAE /* Chalkin */,
			);
		};
/* End PBXProject section */

/* Begin PBXResourcesBuildPhase section */
		D0BCFE3218AEBDA2004A7AAE /* Resources */ = {
			isa = PBXResourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
				D07CD44E1C5D589C00B7FB28 /* Images.xcassets in Resources */,
				D0BCFE7818AEBFEB004A7AAE /* Chalkin.pck in Resources */,
			);
			runOnlyForDeploymentPostprocessing = 0;
		};
/* End PBXResourcesBuildPhase section */

/* Begin PBXSourcesBuildPhase section */
		D0BCFE3018AEBDA2004A7AAE /* Sources */ = {
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		};
/* End PBXSourcesBuildPhase section */

/* Begin PBXVariantGroup section */
/* End PBXVariantGroup section */

/* Begin XCBuildConfiguration section */
		D0BCFE6F18AEBDA3004A7AAE /* Debug */ = {
			isa = XCBuildConfiguration;
			buildSettings = {
				IPHONEOS_DEPLOYMENT_TARGET = 15.0;
			};
			name = Debug;
		};
		D0BCFE7018AEBDA3004A7AAE /* Release */ = {
			isa = XCBuildConfiguration;
			buildSettings = {
				IPHONEOS_DEPLOYMENT_TARGET = 15.0;
			};
			name = Release;
		};
		D0BCFE7218AEBDA3004A7AAE /* Debug */ = {
			isa = XCBuildConfiguration;
			buildSettings = {
				ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
				CURRENT_PROJECT_VERSION = 1;
				DEVELOPMENT_TEAM = V8K325A2N2;
				IPHONEOS_DEPLOYMENT_TARGET = 15.0;
				MARKETING_VERSION = 1.0.0;
				PRODUCT_BUNDLE_IDENTIFIER = com.omergruia.chalkin;
			};
			name = Debug;
		};
		D0BCFE7318AEBDA3004A7AAE /* Release */ = {
			isa = XCBuildConfiguration;
			buildSettings = {
				ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
				CURRENT_PROJECT_VERSION = 1;
				DEVELOPMENT_TEAM = V8K325A2N2;
				IPHONEOS_DEPLOYMENT_TARGET = 15.0;
				MARKETING_VERSION = 1.0.0;
				PRODUCT_BUNDLE_IDENTIFIER = com.omergruia.chalkin;
			};
			name = Release;
		};
/* End XCBuildConfiguration section */

/* Begin XCConfigurationList section */
		D0BCFE2F18AEBDA2004A7AAE /* Build configuration list for PBXProject "Chalkin" */ = {
			isa = XCConfigurationList;
			buildConfigurations = (
				D0BCFE6F18AEBDA3004A7AAE /* Debug */,
				D0BCFE7018AEBDA3004A7AAE /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Debug;
		};
		D0BCFE7118AEBDA3004A7AAE /* Build configuration list for PBXNativeTarget "Chalkin" */ = {
			isa = XCConfigurationList;
			buildConfigurations = (
				D0BCFE7218AEBDA3004A7AAE /* Debug */,
				D0BCFE7318AEBDA3004A7AAE /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Debug;
		};
/* End XCConfigurationList section */
	};
	rootObject = D0BCFE2C18AEBDA2004A7AAE /* Project object */;
}
"""


def test_patch_ios_widget_preserves_entitlements_versions_and_is_idempotent(tmp_path):
    import plistlib
    import subprocess

    widget = load("patch_ios_widget")
    set_ver = load("set_version")

    client = tmp_path / "client-godot"
    xcode = tmp_path / "build-ios"
    client.mkdir()
    (xcode / "Chalkin.xcodeproj").mkdir(parents=True)
    (xcode / "Chalkin").mkdir(parents=True)
    for name in ("export_presets.cfg", "project.godot"):
        shutil.copy(ROOT / "client-godot" / name, client / name)

    pbx = xcode / "Chalkin.xcodeproj/project.pbxproj"
    app_plist = xcode / "Chalkin/Chalkin-Info.plist"
    app_ent = xcode / "Chalkin/Chalkin.entitlements"
    widget_ent = tmp_path / "ChalkinWidget.entitlements"
    pbx.write_text(FULL_PBXPROJ, encoding="utf-8")
    with app_plist.open("wb") as f:
        plistlib.dump({"CFBundleIdentifier": "com.omergruia.chalkin"}, f)
    with app_ent.open("wb") as f:
        plistlib.dump({"com.apple.developer.ubiquity-kvstore-identifier": "$(TeamIdentifierPrefix)com.omergruia.chalkin"}, f)
    with widget_ent.open("wb") as f:
        plistlib.dump({}, f)

    assert widget.main(pbx, app_plist, app_ent, widget_ent)
    assert not widget.main(pbx, app_plist, app_ent, widget_ent), "second run changes nothing"

    lint = subprocess.run(["plutil", "-lint", str(pbx)], capture_output=True, text=True)
    assert lint.returncode == 0, lint.stdout + lint.stderr

    text = pbx.read_text(encoding="utf-8")
    assert text.count(f"{widget.IDS['target_widget']} /* ChalkinWidget */ = {{") == 1
    assert text.count('productType = "com.apple.product-type.app-extension";') == 1
    assert text.count("PRODUCT_BUNDLE_IDENTIFIER = com.omergruia.chalkin.widget;") == 2
    assert "ENABLE_ON_DEMAND_RESOURCES" not in text

    ent_data = plistlib.loads(app_ent.read_bytes())
    assert ent_data["com.apple.developer.ubiquity-kvstore-identifier"] == "$(TeamIdentifierPrefix)com.omergruia.chalkin"
    assert widget.APP_GROUP in ent_data[widget.APP_GROUP_KEY]
    w_ent_data = plistlib.loads(widget_ent.read_bytes())
    assert widget.APP_GROUP in w_ent_data[widget.APP_GROUP_KEY]
    plist_data = plistlib.loads(app_plist.read_bytes())
    assert any("chalkin" in e.get("CFBundleURLSchemes", []) for e in plist_data["CFBundleURLTypes"])

    # set_version updates both app and widget entries (4 MARKETING_VERSION + 4 CURRENT_PROJECT_VERSION).
    assert set_ver.main(["2.3.4", "12"], tmp_path, xcode) == 0
    assert set_ver.main([], tmp_path, xcode) == 0
    updated = pbx.read_text(encoding="utf-8")
    assert updated.count("MARKETING_VERSION = 2.3.4;") == 4
    assert updated.count("CURRENT_PROJECT_VERSION = 12;") == 4


def test_patch_scripts_produce_same_result_in_either_order(tmp_path):
    import plistlib
    import subprocess

    dl = load("patch_ios_downloads")
    widget = load("patch_ios_widget")

    def run_order(name: str, first_dl: bool) -> str:
        d = tmp_path / name
        d.mkdir()
        pbx = d / "project.pbxproj"
        app_plist = d / "Chalkin-Info.plist"
        app_ent = d / "Chalkin.entitlements"
        widget_ent = d / "ChalkinWidget.entitlements"
        pbx.write_text(FULL_PBXPROJ, encoding="utf-8")
        app_plist.write_bytes(plistlib.dumps({"CFBundleIdentifier": "com.omergruia.chalkin"}))
        app_ent.write_bytes(plistlib.dumps({}))
        widget_ent.write_bytes(plistlib.dumps({}))
        if first_dl:
            dl.main(pbx)
            widget.main(pbx, app_plist, app_ent, widget_ent)
        else:
            widget.main(pbx, app_plist, app_ent, widget_ent)
            dl.main(pbx)
        # Re-running both must be a complete no-op.
        assert not dl.main(pbx)
        assert not widget.main(pbx, app_plist, app_ent, widget_ent)
        lint = subprocess.run(["plutil", "-lint", str(pbx)], capture_output=True, text=True)
        assert lint.returncode == 0, lint.stdout + lint.stderr
        return pbx.read_text(encoding="utf-8")

    dw = run_order("dw", first_dl=True)
    wd = run_order("wd", first_dl=False)
    assert dw == wd


def test_release_check_widget_checks_target_version_entitlements_and_scheme(tmp_path, monkeypatch):
    import plistlib

    mod = load("release_check")
    widget = load("patch_ios_widget")
    xcode = tmp_path / "build-ios"
    (xcode / "Chalkin.xcodeproj").mkdir(parents=True)
    (xcode / "Chalkin").mkdir(parents=True)
    pbx = xcode / "Chalkin.xcodeproj/project.pbxproj"
    app_ent = xcode / "Chalkin/Chalkin.entitlements"
    app_plist = xcode / "Chalkin/Chalkin-Info.plist"
    widget_ent = tmp_path / "ChalkinWidget.entitlements"

    monkeypatch.setattr(mod, "XCODE", xcode)
    monkeypatch.setattr(mod, "WIDGET_ENTITLEMENTS", widget_ent)
    monkeypatch.setattr(mod, "version", lambda: ("1.2.3", "7"))

    pbx.write_text(
        f"""// !$*UTF8*$!
{{
	objects = {{
		{widget.IDS['target_widget']} /* ChalkinWidget */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {widget.IDS['cfg_list_widget']} /* list */;
		}};
		{widget.IDS['cfg_list_widget']} /* list */ = {{
			buildConfigurations = (
				{widget.IDS['cfg_debug_widget']} /* Debug */,
				{widget.IDS['cfg_release_widget']} /* Release */,
			);
		}};
		{widget.IDS['cfg_debug_widget']} /* Debug */ = {{
			buildSettings = {{
				CURRENT_PROJECT_VERSION = 7;
				MARKETING_VERSION = 1.2.3;
			}};
		}};
		{widget.IDS['cfg_release_widget']} /* Release */ = {{
			buildSettings = {{
				CURRENT_PROJECT_VERSION = 7;
				MARKETING_VERSION = 1.2.3;
			}};
		}};
	}};
}}
""",
        encoding="utf-8",
    )
    app_ent.write_bytes(plistlib.dumps({widget.APP_GROUP_KEY: [widget.APP_GROUP]}))
    widget_ent.write_bytes(plistlib.dumps({widget.APP_GROUP_KEY: [widget.APP_GROUP]}))
    app_plist.write_bytes(plistlib.dumps({"CFBundleURLTypes": [{"CFBundleURLSchemes": ["chalkin"]}]}))

    assert "1.2.3 (7)" in mod.check_widget(tmp_path)

    # Version mismatch fails.
    monkeypatch.setattr(mod, "version", lambda: ("1.2.4", "8"))
    with pytest.raises(mod.Failed, match="differs"):
        mod.check_widget(tmp_path)
    monkeypatch.setattr(mod, "version", lambda: ("1.2.3", "7"))

    # Missing App Group on widget fails.
    widget_ent.write_bytes(plistlib.dumps({}))
    with pytest.raises(mod.Failed, match="ChalkinWidget.entitlements"):
        mod.check_widget(tmp_path)
    widget_ent.write_bytes(plistlib.dumps({widget.APP_GROUP_KEY: [widget.APP_GROUP]}))

    # Missing App Group on app fails.
    app_ent.write_bytes(plistlib.dumps({}))
    with pytest.raises(mod.Failed, match="Chalkin.entitlements"):
        mod.check_widget(tmp_path)
    app_ent.write_bytes(plistlib.dumps({widget.APP_GROUP_KEY: [widget.APP_GROUP]}))

    # Missing URL scheme fails.
    app_plist.write_bytes(plistlib.dumps({}))
    with pytest.raises(mod.Failed, match="URL scheme"):
        mod.check_widget(tmp_path)
    app_plist.write_bytes(plistlib.dumps({"CFBundleURLTypes": [{"CFBundleURLSchemes": ["chalkin"]}]}))

    # Missing widget target fails.
    pbx.write_text("// empty\n", encoding="utf-8")
    with pytest.raises(mod.Failed, match="missing"):
        mod.check_widget(tmp_path)
