#!/usr/bin/env python3
"""Build Apple On-Demand Resources (ODR.xcassets) tar datasets for Chalkin paid packs."""

from __future__ import annotations

import filecmp
import io
import json
import os
import re
import tarfile
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
PACKS_DIR = REPO_ROOT / "client-godot" / "assets" / "packs"
BUILD_IOS_DIR = Path(os.environ.get("CHALKIN_BUILD_IOS", REPO_ROOT / "build-ios"))
ODR_XCASSETS_DIR = BUILD_IOS_DIR / "Chalkin" / "ODR.xcassets"
PBXPROJ_PATH = BUILD_IOS_DIR / "Chalkin.xcodeproj" / "project.pbxproj"

INCLUDED_PACK_EXCLUSIONS = {"hero_studio", "starter_conservatory"}
CANVAS_FILES = ("meta.json", "lineart.png", "id_map.png", "art_color.webp")

ODR_BUILD_FILE_ID = "589384020000000000000001"
ODR_FILE_REF_ID = "589384020000000000000002"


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
    tmp_tar = out_tar.with_suffix(".tar.tmp")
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
    return file_count, out_tar.stat().st_size, changed


def write_json(path: Path, data: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    text = json.dumps(data, indent=2) + "\n"
    if path.is_file() and path.read_text(encoding="utf-8") == text:
        return
    path.write_text(text, encoding="utf-8")


def patch_pbxproj(pbxproj_path: Path) -> bool:
    if not pbxproj_path.is_file():
        print(f"Warning: {pbxproj_path} not found; skipping pbxproj patch.")
        return False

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

    # Test builds carry the packs inside the app. Without this they ask the Mac for them, which
    # only works while Xcode is attached. Release keeps real On-Demand downloads.
    if "EMBED_ASSET_PACKS_IN_PRODUCT_BUNDLE" not in text:
        debug_at = text.find("/* Debug */ = {", text.find("ENABLE_ON_DEMAND_RESOURCES") - 1500)
        key_at = text.find("ENABLE_ON_DEMAND_RESOURCES = YES;", debug_at)
        if 0 <= debug_at < key_at < text.find("name = Debug;", debug_at):
            text = text[:key_at] + "EMBED_ASSET_PACKS_IN_PRODUCT_BUNDLE = YES;\n\t\t\t\t" + text[key_at:]
        else:
            print("Warning: Debug settings not found; test builds will not carry the packs.")

    if text != orig:
        pbxproj_path.write_text(text, encoding="utf-8")
        return True
    return False


def main() -> None:
    paid_packs = get_paid_packs()
    if not paid_packs:
        raise RuntimeError(f"No paid packs found in {PACKS_DIR}")

    ODR_XCASSETS_DIR.mkdir(parents=True, exist_ok=True)
    write_json(
        ODR_XCASSETS_DIR / "Contents.json",
        {"info": {"author": "xcode", "version": 1}},
    )

    total_bytes = 0
    changed_packs = 0
    for pack_id in paid_packs:
        dataset_dir = ODR_XCASSETS_DIR / f"{pack_id}.dataset"
        tar_path = dataset_dir / f"{pack_id}.tar"
        count, size, changed = build_pack_tar(pack_id, tar_path)
        total_bytes += size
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
        note = "" if changed else " (unchanged)"
        print(f"  {pack_id}: {count} files -> {size / (1024 * 1024):.2f} MB{note}")

    patched = patch_pbxproj(PBXPROJ_PATH)
    print(f"Built {len(paid_packs)} ODR datasets, {changed_packs} changed ({total_bytes / (1024 * 1024):.2f} MB total) in {ODR_XCASSETS_DIR}")
    print(f"project.pbxproj patched: {patched}")


if __name__ == "__main__":
    main()
