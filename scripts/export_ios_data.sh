#!/usr/bin/env bash
set -euo pipefail

# Refresh the game data in the Xcode project: Chalkin.pck, and Unreleased.pck with the albums
# that are not released yet. Xcode leaves Unreleased.pck out of an App Store archive.
#
#   scripts/export_ios_data.sh

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD="${CHALKIN_BUILD_IOS:-$ROOT/build-ios}"
GODOT="${GODOT:-godot}"
"$GODOT" --headless --path "$ROOT/client-godot" --export-pack iOS "$BUILD/Chalkin.pck"
"$GODOT" --headless --path "$ROOT/client-godot" --script "$ROOT/scripts/pack_unreleased.gd" -- "$BUILD/Unreleased.pck"
