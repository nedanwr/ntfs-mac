#!/usr/bin/env bash
#
# make-ramdisk.sh — Spike 1, mount target #1: create a RAM-backed block device,
# format it NTFS with our vendored mkntfs, and print the device node.
#
# This is the safest mount target (no real hardware, no data at risk) for
# exercising the FSKit mount flow.
#
#   scripts/make-ramdisk.sh [size-MiB]   (default 64)
#
# Prints the /dev/diskN node on the last line. Detach later with:
#   hdiutil detach /dev/diskN
#
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SIZE_MIB="${1:-64}"
MKNTFS="$REPO_ROOT/Vendor/ntfs-3g/ntfsprogs/mkntfs"

if [[ ! -x "$MKNTFS" ]]; then
  echo "error: mkntfs not built. Run scripts/make-test-image.sh once first." >&2
  exit 1
fi

# hdiutil ram:// takes size in 512-byte sectors.
SECTORS=$(( SIZE_MIB * 1024 * 1024 / 512 ))
echo ">> Attaching ${SIZE_MIB} MiB RAM disk ..." >&2
DEV="$(hdiutil attach -nomount "ram://$SECTORS" | tr -d '[:space:]')"
echo ">> RAM disk at $DEV" >&2

echo ">> Formatting $DEV as NTFS ..." >&2
# Needs sudo to write to a raw device node.
sudo "$MKNTFS" --force --fast --label RAMSPIKE "$DEV" >&2

echo ">> Done. Device node:" >&2
echo "$DEV"
