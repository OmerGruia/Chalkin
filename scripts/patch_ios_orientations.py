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

    # Drop empty NS*UsageDescription keys that trigger App Store ITMS-90683 rejections.
    empty_usage_keys = [
        k for k, v in data.items()
        if k.startswith("NS") and k.endswith("UsageDescription") and isinstance(v, str) and not v.strip()
    ]
    for key in empty_usage_keys:
        del data[key]

    with plist_path.open("wb") as f:
        plistlib.dump(data, f, fmt=plistlib.FMT_XML, sort_keys=False)

    print(f"Patched orientations in {plist_path}")

    # Also ensure PrivacyInfo.xcprivacy uses valid non-UI reasons and explicit empty arrays.
    privacy_path = plist_path.parent.parent / "PrivacyInfo.xcprivacy"
    if privacy_path.is_file():
        privacy_data = {
            "NSPrivacyAccessedAPITypes": [
                {
                    "NSPrivacyAccessedAPIType": "NSPrivacyAccessedAPICategoryFileTimestamp",
                    "NSPrivacyAccessedAPITypeReasons": ["C617.1"],
                },
                {
                    "NSPrivacyAccessedAPIType": "NSPrivacyAccessedAPICategorySystemBootTime",
                    "NSPrivacyAccessedAPITypeReasons": ["35F9.1"],
                },
                {
                    "NSPrivacyAccessedAPIType": "NSPrivacyAccessedAPICategoryDiskSpace",
                    "NSPrivacyAccessedAPITypeReasons": ["E174.1"],
                },
            ],
            "NSPrivacyTracking": False,
            "NSPrivacyTrackingDomains": [],
            "NSPrivacyCollectedDataTypes": [],
        }
        with privacy_path.open("wb") as f:
            plistlib.dump(privacy_data, f, fmt=plistlib.FMT_XML, sort_keys=False)
        print(f"Patched privacy manifest in {privacy_path}")


if __name__ == "__main__":
    main()
