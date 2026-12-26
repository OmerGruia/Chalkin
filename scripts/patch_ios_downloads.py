#!/usr/bin/env python3
"""Set up the Xcode project for the pack downloads and the unreleased albums.

    python3 scripts/patch_ios_downloads.py

- Paid paintings come from the web (scripts/build_downloads.py), so Apple's On-Demand
  Resources are taken out; App Store Connect refuses them in new apps from early 2027.
- Unreleased.pck (albums that are not released yet) goes into the app from Xcode's Run, and
  stays out of an App Store archive.
- iOS 17 is the oldest version.

Running it again changes nothing. build-ios/ is not in git: run this after a new export too.
"""

from __future__ import annotations

import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PBXPROJ = Path(os.environ.get("CHALKIN_BUILD_IOS", ROOT / "build-ios")) / "Chalkin.xcodeproj" / "project.pbxproj"
MIN_IOS = "17.0"
BUILD_ID, REF_ID = "589384020000000000000005", "589384020000000000000006"


def add_unreleased(text: str) -> str:
    """Unreleased.pck next to Chalkin.pck in the four places a resource is listed."""
    if REF_ID in text:
        return text
    old_ref = re.search(r"(\w{24}) /\* Chalkin\.pck \*/ = \{isa = PBXFileReference", text).group(1)
    old_build = re.search(r"(\w{24}) /\* Chalkin\.pck in Resources \*/ = ", text).group(1)
    out = []
    for line in text.split("\n"):
        out.append(line)
        if old_ref in line and "isa = PBXFileReference" in line:
            out.append(f'\t\t{REF_ID} /* Unreleased.pck */ = {{isa = PBXFileReference; lastKnownFileType = file; path = Unreleased.pck; sourceTree = "<group>"; }};')
        elif old_build in line and "isa = PBXBuildFile" in line:
            out.append(f"\t\t{BUILD_ID} /* Unreleased.pck in Resources */ = {{isa = PBXBuildFile; fileRef = {REF_ID} /* Unreleased.pck */; }};")
        elif line.strip() == f"{old_ref} /* Chalkin.pck */,":
            out.append(f"\t\t\t\t{REF_ID} /* Unreleased.pck */,")
        elif line.strip() == f"{old_build} /* Chalkin.pck in Resources */,":
            out.append(f"\t\t\t\t{BUILD_ID} /* Unreleased.pck in Resources */,")
    return "\n".join(out)


def patch(text: str) -> str:
    # On-Demand Resources: the two catalogs and their settings.
    text = re.sub(r"^.*/\* ODR(Unreleased)?\.xcassets( in Resources)? \*/.*\n", "", text, flags=re.M)
    text = re.sub(r"^\t*(EMBED_ASSET_PACKS_IN_PRODUCT_BUNDLE|EMBED_PACKS_\w+|ENABLE_ON_DEMAND_RESOURCES) = .*\n", "", text, flags=re.M)
    text = add_unreleased(text)
    # Archiving runs with ACTION "install"; "archive" is covered too, in case that ever changes.
    text = re.sub(r"^\t*(EXCLUDED_SOURCE_FILE_NAMES|UNRELEASED_\w+) = .*\n", "", text, flags=re.M)
    anchor = "\t\t\t\tASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;\n"
    if anchor not in text:
        sys.exit("The Xcode project looks different: no app icon setting to add the others after")
    text = text.replace(
        anchor,
        anchor + "\t\t\t\tENABLE_ON_DEMAND_RESOURCES = NO;\n"
        '\t\t\t\tEXCLUDED_SOURCE_FILE_NAMES = "$(inherited) $(UNRELEASED_$(ACTION))";\n'
        "\t\t\t\tUNRELEASED_archive = Unreleased.pck;\n\t\t\t\tUNRELEASED_install = Unreleased.pck;\n",
    )
    return re.sub(r"IPHONEOS_DEPLOYMENT_TARGET = [\d.]+;", f"IPHONEOS_DEPLOYMENT_TARGET = {MIN_IOS};", text)


def main(path: Path = PBXPROJ) -> bool:
    if not path.is_file():
        raise SystemExit(f"{path} not found: the Xcode project was not updated")
    old = path.read_text(encoding="utf-8")
    new = patch(old)
    if new != old:
        path.write_text(new, encoding="utf-8")
    print(f"{path}: {'patched' if new != old else 'already set up'}")
    return new != old


if __name__ == "__main__":
    main()
