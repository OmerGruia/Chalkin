#!/usr/bin/env bash
set -euo pipefail

# Upload build-downloads/site to the free Cloudflare host. First time: npx wrangler login
#
#   scripts/upload_downloads.sh [--dry-run]
#
# An upload replaces everything on the host, and installed copies of the app keep asking for
# the files they were released with. downloads-host/released.txt lists those: when one is not
# here any more it is fetched back from the host first, and without it nothing is uploaded.
# Run with --release after an App Store submission to add the current files to that list.

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SITE="${CHALKIN_DOWNLOADS:-$ROOT/build-downloads}/site"
LIST="$ROOT/downloads-host/released.txt"
URL="$(sed -n 's/^const BASE_URL := "\(.*\)"$/\1/p' "$ROOT/client-godot/autoload/painting_fetch.gd")"
WRANGLER="wrangler@4.177.0"
touch "$LIST"

python3 - "$ROOT" "$SITE" "$LIST" "${1:-}" "$URL" <<'PY'
import hashlib, json, sys, urllib.request
from pathlib import Path

root, site, released, mode, url = Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3]), sys.argv[4], sys.argv[5]
wanted = {}
for f in (root / "client-godot/assets/packs").glob("pack_*/downloads.json"):
    for sha, _size in json.loads(f.read_text()).values():
        wanted[sha[:32] + ".bin"] = sha
if not wanted:
    sys.exit("No downloads.json: run scripts/build_downloads.py first")
missing = [n for n, sha in wanted.items() if not (site / n).is_file() or hashlib.sha256((site / n).read_bytes()).hexdigest() != sha]
if missing:
    sys.exit(f"{len(missing)} files are missing or damaged: run scripts/build_downloads.py")
old = set(released.read_text().split())
if mode == "--release":
    released.write_text("\n".join(sorted(old | set(wanted))) + "\n")
    print(f"{len(old | set(wanted))} files are now kept for good. Commit {released.relative_to(root)}")
    sys.exit(0)
for name in sorted(old - {p.name for p in site.glob("*.bin")}):
    data = urllib.request.urlopen(urllib.request.Request(f"{url}/{name}", headers={"User-Agent": "chalkin-upload"}), timeout=60).read()
    if hashlib.sha256(data).hexdigest()[:32] + ".bin" != name:
        sys.exit(f"{name} came back damaged; nothing was uploaded")
    (site / name).write_bytes(data)
for f in site.glob("*.bin"):
    if f.name not in wanted and f.name not in old:
        f.unlink()  # a painting that changed before it was ever released
print(f"{len(wanted | dict.fromkeys(old))} files ready")
PY
[[ "${1:-}" == "--release" ]] && exit 0

cd "$ROOT/downloads-host"
exec npx --yes "$WRANGLER" deploy --assets "$SITE" ${1:+"$1"}
