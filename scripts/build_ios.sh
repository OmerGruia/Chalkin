#!/usr/bin/env bash
set -euo pipefail

# Build the iOS app with a persistent ThinLTO cache.
#
# libgodot.a is LLVM bitcode, so every relink re-optimizes the whole engine: about 36 s on
# all 10 cores of an M4. With the cache only changed objects are re-optimized (about 2 s).
# The linked binary is byte-identical either way.
#
#   scripts/build_ios.sh Debug|Release [xcodebuild args...]
#   scripts/build_ios.sh Debug -destination 'id=<device>' -allowProvisioningUpdates
#
# To start clean, delete build-ios/DerivedData/ThinLTOCache.

CONFIG="${1:-}"
if [[ "$CONFIG" != "Debug" && "$CONFIG" != "Release" ]]; then
  echo "Usage: $0 Debug|Release [xcodebuild args...]" >&2
  exit 2
fi
shift

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD="${CHALKIN_BUILD_IOS:-$ROOT/build-ios}"
DERIVED="$BUILD/DerivedData"
if [[ ! -d "$BUILD/Chalkin.xcodeproj" ]]; then
  echo "No Xcode project in $BUILD (it is not in git: run from the main checkout or set CHALKIN_BUILD_IOS)" >&2
  exit 1
fi
# xcodebuild splits OTHER_LDFLAGS on spaces, so quote the path for it.
CACHE="$DERIVED/ThinLTOCache"
mkdir -p "$CACHE"

exec xcodebuild -project "$BUILD/Chalkin.xcodeproj" -scheme Chalkin \
  -configuration "$CONFIG" -derivedDataPath "$DERIVED" \
  "OTHER_LDFLAGS=\$(inherited) \"-Wl,-cache_path_lto,$CACHE\"" \
  "$@" build
