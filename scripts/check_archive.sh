#!/usr/bin/env bash
set -euo pipefail

# Check an App Store archive before uploading it: no unreleased album and none of Apple's
# On-Demand Resources may be inside, and every painting of every released pack must be on the
# web host with the right contents size.
#
#   scripts/check_archive.sh [path.xcarchive]     # default: the newest Chalkin archive

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ARCHIVE="${1:-$(find "$HOME/Library/Developer/Xcode/Archives" -maxdepth 2 -name 'Chalkin*.xcarchive' -print0 2>/dev/null | xargs -0 ls -dt 2>/dev/null | head -1)}"
if [[ -z "$ARCHIVE" || ! -d "$ARCHIVE/Products" ]]; then
  echo "No archive found" >&2
  exit 1
fi
python3 - "$ROOT" "$ARCHIVE" <<'PY'
import json, plistlib, re, subprocess, sys, urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

APP_GROUP = "group.com.omergruia.chalkin"
APP_GROUP_KEY = "com.apple.security.application-groups"

root, archive = Path(sys.argv[1]), Path(sys.argv[2])
assets = root / "client-godot" / "assets"
hidden = {a["id"] for a in json.loads((assets / "albums_unreleased.json").read_text())}
paid = {p.name for p in (assets / "packs").glob("pack_*") if (p / "canvases").is_dir()} - hidden
app = next((archive / "Products" / "Applications").glob("*.app"))
bad = [f"{f.relative_to(archive)} is inside" for f in (archive / "Products").rglob("Unreleased.pck")]
if (app / "OnDemandResources.plist").exists():
    bad.append("On-Demand Resources are inside: run scripts/patch_ios_downloads.py")


def read_entitlements(bundle: Path) -> dict:
    done = subprocess.run(
        ["codesign", "-d", "--entitlements", "-", "--xml", str(bundle)],
        capture_output=True,
    )
    if done.returncode != 0:
        return {}
    try:
        return plistlib.loads(done.stdout)
    except Exception:
        return {}


def has_app_group(bundle: Path) -> bool:
    groups = read_entitlements(bundle).get(APP_GROUP_KEY, [])
    return isinstance(groups, list) and APP_GROUP in groups


widget = app / "PlugIns" / "ChalkinWidget.appex"
if not widget.is_dir():
    bad.append("ChalkinWidget.appex is missing: run scripts/patch_ios_widget.py")
else:
    app_info = plistlib.loads((app / "Info.plist").read_bytes())
    widget_info = plistlib.loads((widget / "Info.plist").read_bytes())
    app_ver = (str(app_info.get("CFBundleShortVersionString", "")), str(app_info.get("CFBundleVersion", "")))
    widget_ver = (str(widget_info.get("CFBundleShortVersionString", "")), str(widget_info.get("CFBundleVersion", "")))
    if widget_ver != app_ver:
        bad.append(f"ChalkinWidget version {widget_ver[0]} ({widget_ver[1]}) differs from app {app_ver[0]} ({app_ver[1]})")
    if not has_app_group(widget):
        bad.append(f"ChalkinWidget is missing App Group entitlement {APP_GROUP}")
if not has_app_group(app):
    bad.append(f"Chalkin app is missing App Group entitlement {APP_GROUP}")
url = re.search(r'^const BASE_URL := "(.*)"$', (root / "client-godot/autoload/painting_fetch.gd").read_text(), re.M).group(1)
pck = (app / "Chalkin.pck").read_bytes()
bad += [f"{h} is named in Chalkin.pck" for h in sorted(hidden) if h.encode() in pck]
files = []
for pid in sorted(paid):
    listed = json.loads((assets / "packs" / pid / "downloads.json").read_text())
    if len(listed) != len([c for c in (assets / "packs" / pid / "canvases").iterdir() if c.is_dir()]):
        bad.append(f"{pid}: downloads.json is out of date, run scripts/build_downloads.py")
    if any(sha.encode() not in pck for sha, _ in listed.values()):
        bad.append(f"{pid}: Chalkin.pck has an older downloads.json")
    files += [(pid, sha, size) for sha, size in listed.values()]


def on_host(entry):
    pid, sha, size = entry
    try:
        req = urllib.request.Request(f"{url}/{sha[:32]}.bin", method="HEAD", headers={"User-Agent": "chalkin-check", "Accept-Encoding": "identity"})
        with urllib.request.urlopen(req, timeout=30) as r:
            got = int(r.headers.get("Content-Length", size))
        return None if got == size else f"{pid}: a painting on the host has the wrong size"
    except Exception as e:
        return f"{pid}: a painting is not on the host ({e})"


with ThreadPoolExecutor(8) as pool:
    bad += sorted({b for b in pool.map(on_host, files) if b})
print(f"{archive.name}: {len(paid)} packs with {len(files)} paintings to download, {len(hidden)} unreleased albums checked")
for b in bad:
    print(f"  PROBLEM: {b}")
sys.exit(1 if bad else 0)
PY
