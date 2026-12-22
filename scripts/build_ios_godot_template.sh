#!/usr/bin/env bash
set -euo pipefail

# Build a stripped 2D-only Godot 4.7.2 iOS arm64 template_release static library
# for Chalkin (replaces the 180 MB stock libgodot.a with a ~15-25 MB binary).

GODOT_SRC="${1:-}"
if [[ -z "$GODOT_SRC" || ! -d "$GODOT_SRC" ]]; then
  echo "Usage: $0 /path/to/godot-4.7.2-src" >&2
  exit 1
fi

JOBS="${JOBS:-$(sysctl -n hw.ncpu 2>/dev/null || echo 8)}"

cd "$GODOT_SRC"
scons -j"$JOBS" \
  platform=ios \
  arch=arm64 \
  target=template_release \
  optimize=size \
  lto=thin \
  debug_symbols=no \
  vulkan=no \
  metal=no \
  opengl3=yes \
  disable_3d=yes \
  disable_physics_3d=yes \
  disable_physics_2d=yes \
  disable_navigation_2d=yes \
  disable_navigation_3d=yes \
  disable_xr=yes \
  deprecated=no \
  minizip=no \
  modules_enabled_by_default=no \
  module_gdscript_enabled=yes \
  module_freetype_enabled=yes \
  module_msdfgen_enabled=yes \
  module_text_server_fb_enabled=yes \
  module_webp_enabled=yes \
  module_jpg_enabled=yes \
  module_svg_enabled=yes \
  module_ogg_enabled=yes \
  module_vorbis_enabled=yes \
  module_mbedtls_enabled=yes \
  module_websocket_enabled=yes \
  module_regex_enabled=yes

ls -lh bin/libgodot.ios.template_release.arm64.a
