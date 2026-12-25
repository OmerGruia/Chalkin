#!/usr/bin/env bash
set -euo pipefail

# Check an App Store archive before uploading it: no unreleased album may be inside, and
# every released paid pack must be there as an On-Demand download.
#
#   scripts/check_archive.sh [path.xcarchive]     # default: the newest Chalkin archive

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ARCHIVE="${1:-$(find "$HOME/Library/Developer/Xcode/Archives" -maxdepth 2 -name 'Chalkin*.xcarchive' -print0 2>/dev/null | xargs -0 ls -dt 2>/dev/null | head -1)}"
if [[ -z "$ARCHIVE" || ! -d "$ARCHIVE/Products" ]]; then
  echo "No archive found" >&2
  exit 1
fi
python3 - "$ROOT" "$ARCHIVE" <<'PY'
import json, plistlib, sys
from pathlib import Path

root, archive = Path(sys.argv[1]), Path(sys.argv[2])
assets = root / "client-godot" / "assets"
hidden = {a["id"] for a in json.loads((assets / "albums_unreleased.json").read_text())}
paid = {p.name for p in (assets / "packs").glob("pack_*") if (p / "canvases").is_dir()} - hidden
app = next((archive / "Products" / "Applications").glob("*.app"))
odr = app / "OnDemandResources.plist"
tags = set(plistlib.loads(odr.read_bytes())["NSBundleResourceRequestTags"]) if odr.is_file() else set()

bad = [f"{f.relative_to(archive)} is inside" for f in (archive / "Products").rglob("Unreleased.pck")]
bad += [f"{t} is not released but can be downloaded" for t in sorted(tags & hidden)]
bad += [f"{t} is missing" for t in sorted(paid - tags)]
pck = (app / "Chalkin.pck").read_bytes()
bad += [f"{h} is named in Chalkin.pck" for h in sorted(hidden) if h.encode() in pck]
print(f"{archive.name}: {len(tags)} packs to download, {len(hidden)} unreleased albums checked")
for b in bad:
    print(f"  PROBLEM: {b}")
sys.exit(1 if bad else 0)
PY
