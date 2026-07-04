#!/usr/bin/env bash
#
# mount-fskit.sh — Spike 1: mount a block device through our FSKit module.
#
#   scripts/mount-fskit.sh /dev/diskN [/mount/point]
#
# Background / known failure mode (see build plan Spike 1):
#   The built-in read-only NTFS driver wins DiskArbitration probing because
#   kexts probe before FSKit modules. So for a *real* NTFS partition macOS will
#   usually auto-mount it read-only first; you must `diskutil unmount` that
#   volume before FSKit can claim the device. RAM disks / fresh images don't hit
#   this because nothing auto-mounts them.
#
# FSKit user-space mounts go through `mount -F` with the module's FSShortName as
# the -t type. `fskitd` then instantiates the extension and calls probeResource.
#
set -euo pipefail

DEV="${1:?usage: mount-fskit.sh /dev/diskN [/mount/point]}"
MNT="${2:-/tmp/ntfs-spike-mnt}"
FS_TYPE="NTFSExtensionshortname"   # matches FSShortName in NTFSExtension/Info.plist

mkdir -p "$MNT"

echo ">> Ensuring no system driver holds $DEV ..."
diskutil unmount "$DEV" 2>/dev/null || true

echo ">> Mounting $DEV via FSKit module ($FS_TYPE) at $MNT ..."
# -F selects the FSKit (user-space) mount path.
set -x
mount -F -t "$FS_TYPE" "$DEV" "$MNT"
set +x

echo ""
echo "== Mounted. Inspect with: =="
echo "  mount | grep $MNT"
echo "  ls -la $MNT"
echo ""
echo "Watch the extension's probe log with:"
echo "  log stream --predicate 'subsystem == \"nedanwr.NTFSMac.NTFSExtension\"' --info"
echo ""
echo "Unmount with: umount $MNT   (or: diskutil unmount $DEV)"
