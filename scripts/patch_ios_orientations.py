#!/usr/bin/env python3
"""Patch Chalkin iOS Info.plist so iPhone is Portrait and iPad is Landscape."""

from pathlib import Path
import plistlib
import sys


def main() -> None:
    repo_root = Path(__file__).resolve().parent.parent
    plist_path = Path(sys.argv[1]) if len(sys.argv) > 1 else repo_root / "build-ios" / "Chalkin" / "Chalkin-Info.plist"
    if not plist_path.is_file():
        print(f"Error: Info.plist not found at {plist_path}", file=sys.stderr)
        sys.exit(1)

    with plist_path.open("rb") as f:
        data = plistlib.load(f)

    data["UISupportedInterfaceOrientations"] = ["UIInterfaceOrientationPortrait"]
    data["UISupportedInterfaceOrientations~ipad"] = [
        "UIInterfaceOrientationLandscapeLeft",
        "UIInterfaceOrientationLandscapeRight",
    ]
    data["UIRequiresFullScreen"] = True

    with plist_path.open("wb") as f:
        plistlib.dump(data, f, fmt=plistlib.FMT_XML, sort_keys=False)

    print(f"Patched orientations in {plist_path}")


if __name__ == "__main__":
    main()
