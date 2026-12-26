#!/usr/bin/env bash
set -euo pipefail

# Refresh the game data, build, install and launch on one device.
#
#   scripts/ios_deploy.sh Debug|Release <device> [--build-only]
#   scripts/ios_deploy.sh Debug "Omer's iPad"
#
# <device> is a UDID or part of a device name. Builds go through build_ios.sh, which keeps
# the link cache. Never runs a full Godot iOS export: that overwrites hand-made Xcode settings.
# Changed paid paintings also need scripts/build_odr_packs.py first.

if [[ $# -lt 2 || $# -gt 3 || ( "$1" != "Debug" && "$1" != "Release" ) || ( $# -eq 3 && "$3" != "--build-only" ) ]]; then
  echo "Usage: $0 Debug|Release <device name or UDID> [--build-only]" >&2
  exit 2
fi
CONFIG="$1" WANTED="$2" MODE="${3:-}"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
export CHALKIN_BUILD_IOS="${CHALKIN_BUILD_IOS:-$ROOT/build-ios}"
GODOT="${GODOT:-godot}"
BUNDLE_ID="com.omergruia.chalkin"
APP="$CHALKIN_BUILD_IOS/DerivedData/Build/Products/$CONFIG-iphoneos/Chalkin.app"

if [[ ! -d "$CHALKIN_BUILD_IOS/Chalkin.xcodeproj" ]]; then
  echo "No Xcode project in $CHALKIN_BUILD_IOS (run from the main checkout or set CHALKIN_BUILD_IOS)" >&2
  exit 1
fi

# Physical devices that can be reached now. Apple's names use a curly apostrophe.
DEVICES="$(xcrun devicectl list devices 2>/dev/null | grep physical | grep -v unavailable | sed "s/’/'/g" || true)"
MATCH="$(grep -iF -- "$(sed "s/’/'/g" <<<"$WANTED")" <<<"$DEVICES" || true)"
if [[ -z "$MATCH" || "$(wc -l <<<"$MATCH")" -ne 1 ]]; then
  echo "\"$WANTED\" must match exactly one available device. Available:" >&2
  echo "${DEVICES:-none}" >&2
  exit 1
fi
# Older devices have a UDID of 40 digits.
UDID="$(grep -oE '[0-9A-F]{8}-[0-9A-F]{16}|[0-9a-fA-F]{40}' <<<"$MATCH" | head -1 || true)"
if [[ -z "$UDID" ]]; then
  echo "No UDID found in: $MATCH" >&2
  exit 1
fi

LOG="$CHALKIN_BUILD_IOS/DerivedData/deploy.log"
mkdir -p "$(dirname "$LOG")"
echo "Exporting game data..."
GODOT="$GODOT" "$ROOT/scripts/export_ios_data.sh" >"$LOG" 2>&1 ||
  { tail -20 "$LOG" >&2; exit 1; }
echo "Building $CONFIG for $UDID..."
"$ROOT/scripts/build_ios.sh" "$CONFIG" -destination "id=$UDID" -allowProvisioningUpdates >"$LOG" 2>&1 ||
  { grep -E 'error:' "$LOG" >&2 || tail -20 "$LOG" >&2; exit 1; }
echo "Built $APP"
[[ "$MODE" == "--build-only" ]] && exit 0

xcrun devicectl device install app --device "$UDID" "$APP"
xcrun devicectl device process launch --device "$UDID" "$BUNDLE_ID"
