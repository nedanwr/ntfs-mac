#!/usr/bin/env bash
#
# build-libntfs.sh — Spike 2: compile libntfs-3g (library layer only, no FUSE
# frontend) as a static universal (arm64 + x86_64) library suitable for static
# linking into the FSKit appex.
#
# Output:
#   Vendor/build/universal/lib/libntfs-3g.a   (fat: arm64 + x86_64)
#   Vendor/build/universal/include/ntfs-3g/*  (headers)
#
# Requirements: autoconf automake libtool pkg-config gettext (brew install ...)
#
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$REPO_ROOT/Vendor/ntfs-3g"
BUILD="$REPO_ROOT/Vendor/build"
# Match the FSKit floor from the build plan (macOS 15.4+).
export MACOSX_DEPLOYMENT_TARGET="${MACOSX_DEPLOYMENT_TARGET:-15.4}"

ARCHS=("arm64" "x86_64")

if [[ ! -f "$SRC/configure.ac" ]]; then
  echo "error: submodule not checked out. Run: git submodule update --init --recursive" >&2
  exit 1
fi

# Common configure flags: build ONLY the on-disk format engine.
#   --with-fuse=none      no FUSE frontend (we drive the library directly)
#   --disable-ntfsprogs   no mkntfs/ntfsfix/... CLI tools
#   --disable-plugins     no dynamic plugin loading (banned in appex sandbox)
#   --without-uuid        no libuuid dependency
#   --disable-mtab        no /etc/mtab writing
#   --enable-static / --disable-shared  static archive only
COMMON_FLAGS=(
  --with-fuse=none
  --disable-ntfsprogs
  --disable-plugins
  --without-uuid
  --disable-mtab
  --disable-ldconfig
  --enable-static
  --disable-shared
)

cd "$SRC"
if [[ ! -f configure ]]; then
  echo ">> Generating configure (autogen.sh) ..."
  ./autogen.sh
fi

build_arch() {
  local arch="$1"
  local prefix="$BUILD/$arch"
  echo ">> Building libntfs-3g for $arch (deployment target $MACOSX_DEPLOYMENT_TARGET) ..."
  rm -rf "$prefix"
  mkdir -p "$prefix"

  local host_triple
  case "$arch" in
    arm64)  host_triple="aarch64-apple-darwin" ;;
    x86_64) host_triple="x86_64-apple-darwin" ;;
    *) echo "unknown arch $arch" >&2; exit 1 ;;
  esac

  make distclean >/dev/null 2>&1 || true

  CFLAGS="-arch $arch -mmacosx-version-min=$MACOSX_DEPLOYMENT_TARGET -O2" \
  LDFLAGS="-arch $arch" \
  ./configure \
    --host="$host_triple" \
    --prefix="$prefix" \
    "${COMMON_FLAGS[@]}"

  # Only the library subtree is needed for the spike / appex.
  make -C libntfs-3g -j"$(sysctl -n hw.ncpu)"

  # Copy artifacts directly. We avoid `make install` because ntfs-3g's
  # install-exec-hook tries to relocate shared objects that don't exist in a
  # static-only build and fails.
  mkdir -p "$prefix/lib" "$prefix/include/ntfs-3g"
  cp "libntfs-3g/.libs/libntfs-3g.a" "$prefix/lib/libntfs-3g.a"
  cp include/ntfs-3g/*.h "$prefix/include/ntfs-3g/"
}

for arch in "${ARCHS[@]}"; do
  build_arch "$arch"
done

echo ">> Creating universal (fat) library ..."
UNI="$BUILD/universal"
rm -rf "$UNI"
mkdir -p "$UNI/lib"
cp -R "$BUILD/${ARCHS[0]}/include" "$UNI/include"

lipo -create \
  "$BUILD/arm64/lib/libntfs-3g.a" \
  "$BUILD/x86_64/lib/libntfs-3g.a" \
  -output "$UNI/lib/libntfs-3g.a"

echo ""
echo "== Done =="
lipo -info "$UNI/lib/libntfs-3g.a"
echo "Static lib: $UNI/lib/libntfs-3g.a"
echo "Headers:    $UNI/include/ntfs-3g/"
