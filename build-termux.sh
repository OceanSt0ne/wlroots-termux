#!/data/data/com.termux/files/usr/bin/bash
# Build and install wlroots-termux natively in Termux (no root, no proot).
#
# Meson 1.12+ asks the C compiler for its default library search path, which
# contains "$PREFIX/../lib" (for $PREFIX=/data/data/com.termux/files/usr this
# is /data/data/com.termux/files/lib). On non-rooted Android that directory can
# exist with mode 000, so Meson fails with:
#   [Errno 13] Permission denied: '/data/data/com.termux/files/lib'
# This script temporarily makes that directory accessible and restores its mode
# on exit, then configures, builds, and installs wlroots.
set -euo pipefail

: "${PREFIX:=/data/data/com.termux/files/usr}"
self_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
build_dir="$self_dir/build"

clean=1
do_install=1
for arg in "$@"; do
  case "$arg" in
    --no-clean) clean=0 ;;
    --configure-only) do_install=0 ;;
    -h|--help)
      cat <<'EOF'
Usage: ./build-termux.sh [--no-clean] [--configure-only]

  --no-clean        Reuse the existing build directory instead of rm -rf build
  --configure-only  Run only meson setup (skip ninja build/install)

Environment:
  PREFIX            Termux prefix (default: /data/data/com.termux/files/usr)
EOF
      exit 0
      ;;
    *)
      printf 'build-termux: error: unknown argument: %s\n' "$arg" >&2
      exit 2
      ;;
  esac
done

need() {
  command -v "$1" >/dev/null 2>&1 || {
    printf "build-termux: error: missing '%s' (apt install %s)\n" "$1" "$2" >&2
    exit 1
  }
}
need meson meson
need ninja ninja
need pkg-config pkg-config
if ! pkg-config --exists wayland-server 2>/dev/null; then
  cat >&2 <<'EOF'
build-termux: error: wayland-server.pc was not found.
  Install the build dependencies first (see README.md):
    apt install x11-repo tur-repo
    apt update
    apt install meson ninja clang pkg-config patch git \
      wlroots libwayland libwayland-protocols libxkbcommon libpixman \
      libdrm libxcb xcb-util-wm xcb-util-renderutil xwayland \
      libglvnd-dev mesa mesa-dev mesa-vulkan-icd-freedreno \
      littlecms vulkan-loader pcre2 pango cjson libandroid-wordexp \
      dpkg curl termux-gui-c
EOF
  exit 1
fi

# Work around Meson scanning dirname($PREFIX)/lib. Only touch the directory when
# it exists and is not readable; otherwise leave the system untouched.
parent_libdir="$(dirname "$PREFIX")/lib"
parent_lib_mode=""
restore_parent_libdir() {
  if [[ -n $parent_lib_mode ]]; then
    chmod "$parent_lib_mode" "$parent_libdir" 2>/dev/null || true
  fi
}
trap restore_parent_libdir EXIT
trap 'restore_parent_libdir; exit 130' INT TERM
if [[ -d $parent_libdir ]] && ! ls "$parent_libdir" >/dev/null 2>&1; then
  parent_lib_mode="$(stat -c '%a' "$parent_libdir" 2>/dev/null || true)"
  if ! chmod 700 "$parent_libdir" 2>/dev/null; then
    printf 'build-termux: error: cannot make %s accessible to Meson\n' "$parent_libdir" >&2
    printf '  run: chmod 700 %s\n' "$parent_libdir" >&2
    exit 1
  fi
  printf 'build-termux: temporarily made %s accessible to Meson\n' "$parent_libdir" >&2
fi

pkg_config_paths="$PREFIX/lib/pkgconfig:$PREFIX/share/pkgconfig"
export PKG_CONFIG_PATH="$pkg_config_paths${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"
export PKG_CONFIG_LIBDIR="$pkg_config_paths${PKG_CONFIG_LIBDIR:+:$PKG_CONFIG_LIBDIR}"

if ((clean)); then
  rm -rf "$build_dir"
fi

meson_setup=(meson setup)
if ((!clean)) && [[ -f "$build_dir/build.ninja" ]]; then
  meson_setup+=(--reconfigure)
fi

"${meson_setup[@]}" "$build_dir" \
  --prefix="$PREFIX" \
  --libdir="$PREFIX/lib" \
  --includedir="$PREFIX/include" \
  --pkg-config-path="$pkg_config_paths" \
  --buildtype=release \
  -Doptimization=3 \
  -Dexamples=false \
  -Dxwayland=enabled \
  -Dsession=disabled \
  -Dbackends=x11,termuxgui \
  -Drenderers=gles2,vulkan \
  -Dwerror=false

if ((do_install)); then
  ninja -C "$build_dir"
  ninja -C "$build_dir" install
  printf 'wlroots installed: %s\n' "$(pkg-config --modversion wlroots-0.20)"
fi