#!/usr/bin/env bash
#
# make-test-image.sh — create a small NTFS disk image for the Spike 2 harness.
#
# Builds mkntfs (from the ntfs-3g submodule) if needed, formats a raw image as
# NTFS, then seeds it with a couple of files by driving mkntfs only (no mount
# required — we let the harness verify readback).
#
#   scripts/make-test-image.sh [output.img] [size-MiB]
#
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$REPO_ROOT/Vendor/ntfs-3g"
OUT="${1:-$REPO_ROOT/Spikes/ntfs-harness/test.ntfs}"
SIZE_MIB="${2:-16}"
export MACOSX_DEPLOYMENT_TARGET="${MACOSX_DEPLOYMENT_TARGET:-15.4}"

# Run mkntfs from the build tree: it's a libtool wrapper that resolves its own
# libntfs-3g.dylib path, so it must stay next to its .libs directory.
MKNTFS="$SRC/ntfsprogs/mkntfs"

if [[ ! -x "$MKNTFS" ]]; then
  echo ">> Building mkntfs (host tool) ..."
  cd "$SRC"
  [[ -f configure ]] || ./autogen.sh
  make distclean >/dev/null 2>&1 || true
  ./configure --with-fuse=none --disable-plugins --without-uuid \
              --disable-mtab --disable-ldconfig >/dev/null
  make -C libntfs-3g -j"$(sysctl -n hw.ncpu)" >/dev/null
  make -C ntfsprogs mkntfs -j"$(sysctl -n hw.ncpu)"
fi

echo ">> Creating ${SIZE_MIB} MiB raw image at $OUT ..."
rm -f "$OUT"
dd if=/dev/zero of="$OUT" bs=1m count="$SIZE_MIB" status=none

echo ">> Formatting as NTFS ..."
"$MKNTFS" --force --fast --label SPIKE "$OUT"

echo ""
echo "== Done =="
echo "Image: $OUT"
echo "Test with:"
echo "  cd Spikes/ntfs-harness && make run IMG=$OUT"
