#!/usr/bin/env python3
"""Set the app version in all three places that hold it, or check that they agree.

    python3 scripts/set_version.py              # show them; fails when they differ
    python3 scripts/set_version.py 1.1.0        # set the version; build = highest one + 1
    python3 scripts/set_version.py 1.1.0 5      # set the version and the build

Places: client-godot/export_presets.cfg, client-godot/project.godot (version only, shown in
Settings) and the Xcode project, which is not in git (CHALKIN_BUILD_IOS or build-ios/).
"""

from __future__ import annotations

import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
VERSION, BUILD = r"\d+\.\d+\.\d+", r"\d+"


def places(root: Path, xcode: Path) -> list[tuple[Path, str, str]]:
    """File, what it holds, and a pattern with the value between two groups."""
    preset = root / "client-godot/export_presets.cfg"
    project = xcode / "Chalkin.xcodeproj/project.pbxproj"
    return [
        (preset, "version", rf'(application/short_version=")({VERSION})(")'),
        (preset, "build", rf'(application/version=")({BUILD})(")'),
        (root / "client-godot/project.godot", "version", rf'(config/version=")({VERSION})(")'),
        (project, "version", rf"(MARKETING_VERSION = )({VERSION})(;)"),
        (project, "build", rf"(CURRENT_PROJECT_VERSION = )({BUILD})(;)"),
    ]


def read(root: Path, xcode: Path) -> dict[str, set[str]]:
    found: dict[str, set[str]] = {"version": set(), "build": set()}
    for path, kind, pattern in places(root, xcode):
        if not path.is_file():
            raise SystemExit(f"{path} is missing (run from the main checkout or set CHALKIN_BUILD_IOS)")
        values = [m[1] for m in re.findall(pattern, path.read_text(encoding="utf-8"))]
        if not values:
            raise SystemExit(f"No {kind} found in {path}")
        print(f"{path.name}: {kind} {', '.join(sorted(set(values)))}")
        found[kind].update(values)
    return found


def main(args: list[str], root: Path = ROOT, xcode: Path | None = None) -> int:
    xcode = xcode or Path(os.environ.get("CHALKIN_BUILD_IOS", root / "build-ios"))
    if len(args) > 2 or (args and not re.fullmatch(VERSION, args[0])) or (len(args) == 2 and not re.fullmatch(BUILD, args[1])):
        raise SystemExit(__doc__)
    found = read(root, xcode)
    if not args:
        same = all(len(values) == 1 for values in found.values())
        print("All the same." if same else "PROBLEM: they differ.")
        return 0 if same else 1
    new = {"version": args[0], "build": args[1] if len(args) == 2 else str(max(map(int, found["build"])) + 1)}
    for path, kind, pattern in places(root, xcode):
        text = path.read_text(encoding="utf-8")
        path.write_text(re.sub(pattern, rf"\g<1>{new[kind]}\g<3>", text), encoding="utf-8")
    print(f"Now version {new['version']} ({new['build']}) everywhere.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
