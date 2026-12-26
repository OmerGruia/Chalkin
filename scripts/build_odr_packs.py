#!/usr/bin/env python3
"""Build Apple On-Demand Resources (ODR.xcassets) tar datasets for Chalkin paid packs."""

from __future__ import annotations

import filecmp
import io
import json
import os
import re
import shutil
import tarfile
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
PACKS_DIR = REPO_ROOT / "client-godot" / "assets" / "packs"
BUILD_IOS_DIR = Path(os.environ.get("CHALKIN_BUILD_IOS", REPO_ROOT / "build-ios"))
ODR_XCASSETS_DIR = BUILD_IOS_DIR / "Chalkin" / "ODR.xcassets"
# Albums that are not released: in Xcode's Run, left out of an App Store archive.
UNRELEASED_XCASSETS_DIR = BUILD_IOS_DIR / "Chalkin" / "ODRUnreleased.xcassets"
# What the app tells players a download takes. Unreleased albums are left out.
PACK_SIZES = REPO_ROOT / "client-godot" / "assets" / "pack_sizes.json"
UNRELEASED_LIST = REPO_ROOT / "client-godot" / "assets" / "albums_unreleased.json"
PBXPROJ_PATH = BUILD_IOS_DIR / "Chalkin.xcodeproj" / "project.pbxproj"

INCLUDED_PACK_EXCLUSIONS = {"hero_studio", "starter_conservatory"}
CANVAS_FILES = ("meta.json", "lineart.png", "id_map.png", "art_color.webp")

ODR_BUILD_FILE_ID = "589384020000000000000001"
ODR_FILE_REF_ID = "589384020000000000000002"
# (name, file type, line it goes after, build file id, file reference id)
UNRELEASED_FILES = (
    ("ODRUnreleased.xcassets", "folder.assetcatalog", "ODR.xcassets", "589384020000000000000003", "589384020000000000000004"),
    ("Unreleased.pck", "file", "Chalkin.pck", "589384020000000000000005", "589384020000000000000006"),
)


def get_paid_packs() -> list[str]:
    packs = []
    for p in sorted(PACKS_DIR.iterdir()):
        if not p.is_dir():
            continue
        if p.name in INCLUDED_PACK_EXCLUSIONS:
            continue
        if (p / "canvases").is_dir():
            packs.append(p.name)
    return packs


def replace_if_changed(new: Path, dest: Path) -> bool:
    """Move new over dest unless the bytes match, so Xcode only sees packs that changed."""
    if dest.is_file() and filecmp.cmp(new, dest, shallow=False):
        new.unlink()
        return False
    os.replace(new, dest)
    return True


def build_pack_tar(pack_id: str, out_tar: Path) -> tuple[int, int, bool]:
    """Write a POSIX ustar tar archive containing <pack_id>/canvases/<canvas_id>/{files}.

    Returns (file count, tar size, whether the tar changed)."""
    pack_dir = PACKS_DIR / pack_id
    canvases_dir = pack_dir / "canvases"
    file_count = 0

    out_tar.parent.mkdir(parents=True, exist_ok=True)
    # Built outside the asset catalogs: Xcode never sees a half-written pack, and a pack that
    # did not change is not touched at all.
    tmp_tar = BUILD_IOS_DIR / f".{pack_id}.tar.tmp"
    try:
        with tarfile.open(tmp_tar, mode="w", format=tarfile.USTAR_FORMAT) as tf:
            for canvas_dir in sorted(canvases_dir.iterdir()):
                if not canvas_dir.is_dir():
                    continue
                canvas_id = canvas_dir.name
                for fname in CANVAS_FILES:
                    src = canvas_dir / fname
                    if not src.is_file():
                        continue
                    arcname = f"{pack_id}/canvases/{canvas_id}/{fname}"
                    data = src.read_bytes()
                    ti = tarfile.TarInfo(name=arcname)
                    ti.size = len(data)
                    ti.mode = 0o644
                    ti.mtime = 0
                    ti.uid = 0
                    ti.gid = 0
                    ti.uname = ""
                    ti.gname = ""
                    tf.addfile(ti, io.BytesIO(data))
                    file_count += 1

        changed = replace_if_changed(tmp_tar, out_tar)
    finally:
        tmp_tar.unlink(missing_ok=True)
    return file_count, out_tar.stat().st_size, changed


def write_json(path: Path, data: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    text = json.dumps(data, indent=2) + "\n"
    if path.is_file() and path.read_text(encoding="utf-8") == text:
        return
    path.write_text(text, encoding="utf-8")


def patch_pbxproj(pbxproj_path: Path) -> bool:
    if not pbxproj_path.is_file():
        raise SystemExit(f"{pbxproj_path} not found: the Xcode project was not updated")

    text = pbxproj_path.read_text(encoding="utf-8")
    orig = text

    if "ODR.xcassets" not in text:
        # 1. PBXBuildFile section
        build_file_anchor = (
            'D07CD44E1C5D589C00B7FB28 /* Images.xcassets in Resources */ = '
            '{isa = PBXBuildFile; fileRef = D07CD44D1C5D589C00B7FB28 /* Images.xcassets */; };'
        )
        build_file_line = (
            f"\t\t{ODR_BUILD_FILE_ID} /* ODR.xcassets in Resources */ = "
            f"{{isa = PBXBuildFile; fileRef = {ODR_FILE_REF_ID} /* ODR.xcassets */; }};"
        )
        if build_file_anchor in text:
            text = text.replace(build_file_anchor, build_file_anchor + "\n" + build_file_line, 1)

        # 2. PBXFileReference section
        file_ref_anchor = (
            'D07CD44D1C5D589C00B7FB28 /* Images.xcassets */ = '
            '{isa = PBXFileReference; lastKnownFileType = folder.assetcatalog; path = Images.xcassets; sourceTree = "<group>"; };'
        )
        file_ref_line = (
            f'\t\t{ODR_FILE_REF_ID} /* ODR.xcassets */ = '
            '{isa = PBXFileReference; lastKnownFileType = folder.assetcatalog; path = ODR.xcassets; sourceTree = "<group>"; };'
        )
        if file_ref_anchor in text:
            text = text.replace(file_ref_anchor, file_ref_anchor + "\n" + file_ref_line, 1)

        # 3. Chalkin PBXGroup children
        group_anchor = "\t\t\t\tD07CD44D1C5D589C00B7FB28 /* Images.xcassets */,"
        group_line = f"\t\t\t\t{ODR_FILE_REF_ID} /* ODR.xcassets */,"
        if group_anchor in text:
            text = text.replace(group_anchor, group_anchor + "\n" + group_line, 1)

        # 4. PBXResourcesBuildPhase files
        res_anchor = "\t\t\t\tD07CD44E1C5D589C00B7FB28 /* Images.xcassets in Resources */,"
        res_line = f"\t\t\t\t{ODR_BUILD_FILE_ID} /* ODR.xcassets in Resources */,"
        if res_anchor in text:
            text = text.replace(res_anchor, res_anchor + "\n" + res_line, 1)

    # 5. Ensure ENABLE_ON_DEMAND_RESOURCES = YES in all buildSettings blocks (or replace NO if present)
    if "ENABLE_ON_DEMAND_RESOURCES" in text:
        text = re.sub(
            r"ENABLE_ON_DEMAND_RESOURCES\s*=\s*[^;]+;",
            "ENABLE_ON_DEMAND_RESOURCES = YES;",
            text,
        )
    else:
        # Insert inside Chalkin target buildSettings blocks (both Debug and Release)
        target_anchor = "ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;"
        text = text.replace(
            target_anchor,
            target_anchor + "\n\t\t\t\tENABLE_ON_DEMAND_RESOURCES = YES;",
        )

    # Builds run on a device carry the packs inside the app. Without this they ask the Mac for
    # them, which only works while Xcode is attached. ACTION is "install" when archiving, so
    # App Store builds keep real On-Demand downloads.
    text = text.replace("\t\t\t\tEMBED_ASSET_PACKS_IN_PRODUCT_BUNDLE = YES;\n", "")
    if "EMBED_PACKS_build" not in text:
        key = "ENABLE_ON_DEMAND_RESOURCES = YES;"
        text = text.replace(
            key,
            'EMBED_ASSET_PACKS_IN_PRODUCT_BUNDLE = "$(EMBED_PACKS_$(ACTION))";\n'
            "\t\t\t\tEMBED_PACKS_build = YES;\n\t\t\t\tEMBED_PACKS_install = NO;\n\t\t\t\t" + key,
        )

    for name, kind, beside, build_id, ref_id in UNRELEASED_FILES:
        if ref_id in text:
            continue
        old_ref = re.search(rf"(\w{{24}}) /\* {re.escape(beside)} \*/ = \{{isa = PBXFileReference", text).group(1)
        old_build = re.search(rf"(\w{{24}}) /\* {re.escape(beside)} in Resources \*/ = ", text).group(1)
        out = []
        for line in text.split("\n"):
            out.append(line)
            if old_ref in line and "isa = PBXFileReference" in line:
                out.append(
                    f'\t\t{ref_id} /* {name} */ = {{isa = PBXFileReference; lastKnownFileType = {kind}; '
                    f'path = {name}; sourceTree = "<group>"; }};'
                )
            elif old_build in line and "isa = PBXBuildFile" in line:
                out.append(f"\t\t{build_id} /* {name} in Resources */ = {{isa = PBXBuildFile; fileRef = {ref_id} /* {name} */; }};")
            elif line.strip() == f"{old_ref} /* {beside} */,":
                out.append(f"\t\t\t\t{ref_id} /* {name} */,")
            elif line.strip() == f"{old_build} /* {beside} in Resources */,":
                out.append(f"\t\t\t\t{build_id} /* {name} in Resources */,")
        text = "\n".join(out)
    if "UNRELEASED_install" not in text:
        names = " ".join(f[0] for f in UNRELEASED_FILES)
        text = text.replace(
            "EMBED_PACKS_install = NO;",
            "EMBED_PACKS_install = NO;\n"
            '\t\t\t\tEXCLUDED_SOURCE_FILE_NAMES = "$(inherited) $(UNRELEASED_$(ACTION))";\n'
            f'\t\t\t\tUNRELEASED_install = "{names}";',
        )

    # Archiving runs with ACTION "install"; "archive" is covered too, in case that ever changes.
    if "UNRELEASED_archive" not in text:
        text = text.replace("EMBED_PACKS_install = NO;", "EMBED_PACKS_archive = NO;\n\t\t\t\tEMBED_PACKS_install = NO;")
        text = re.sub(r'(\t*)UNRELEASED_install = ("[^"]*";)', r"\1UNRELEASED_archive = \2\n\g<0>", text)

    if text != orig:
        pbxproj_path.write_text(text, encoding="utf-8")
        return True
    return False


def remove_gone_packs(packs: list[str]) -> None:
    """A pack deleted from the game must not stay in the app as a download."""
    for catalog in (ODR_XCASSETS_DIR, UNRELEASED_XCASSETS_DIR):
        for dataset in catalog.glob("pack_*.dataset"):
            if dataset.stem not in packs:
                print(f"  {dataset.stem}: no longer in the game, removed")
                shutil.rmtree(dataset)


def main() -> None:
    paid_packs = get_paid_packs()
    if not paid_packs:
        raise RuntimeError(f"No paid packs found in {PACKS_DIR}")

    unreleased = {a["id"] for a in json.loads(UNRELEASED_LIST.read_text(encoding="utf-8"))}
    for catalog in (ODR_XCASSETS_DIR, UNRELEASED_XCASSETS_DIR):
        catalog.mkdir(parents=True, exist_ok=True)
        write_json(catalog / "Contents.json", {"info": {"author": "xcode", "version": 1}})

    remove_gone_packs(paid_packs)
    total_bytes = 0
    sizes: dict[str, int] = {}
    changed_packs = 0
    for pack_id in paid_packs:
        hidden = pack_id in unreleased
        dataset_dir = (UNRELEASED_XCASSETS_DIR if hidden else ODR_XCASSETS_DIR) / f"{pack_id}.dataset"
        # Released or withdrawn since the last run: the old copy must not stay in the other catalog.
        shutil.rmtree((ODR_XCASSETS_DIR if hidden else UNRELEASED_XCASSETS_DIR) / f"{pack_id}.dataset", ignore_errors=True)
        tar_path = dataset_dir / f"{pack_id}.tar"
        count, size, changed = build_pack_tar(pack_id, tar_path)
        total_bytes += size
        if not hidden:
            sizes[pack_id] = size
        changed_packs += changed
        write_json(
            dataset_dir / "Contents.json",
            {
                "data": [
                    {
                        "filename": f"{pack_id}.tar",
                        "idiom": "universal",
                    }
                ],
                "info": {
                    "author": "xcode",
                    "version": 1,
                },
                "properties": {
                    "on-demand-resource-tags": [pack_id],
                },
            },
        )
        note = ("" if changed else " (unchanged)") + (" NOT RELEASED" if hidden else "")
        print(f"  {pack_id}: {count} files -> {size / (1024 * 1024):.2f} MB{note}")

    write_json(PACK_SIZES, sizes)
    patched = patch_pbxproj(PBXPROJ_PATH)
    print(f"Built {len(paid_packs)} ODR datasets, {changed_packs} changed ({total_bytes / (1024 * 1024):.2f} MB total) in {ODR_XCASSETS_DIR}")
    print(f"project.pbxproj patched: {patched}")


if __name__ == "__main__":
    main()
