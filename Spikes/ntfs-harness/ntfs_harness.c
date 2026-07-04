/*
 * ntfs_harness.c — Spike 2 proof: drive libntfs-3g's volume/inode/attribute
 * layer directly (no FUSE) against an NTFS disk image.
 *
 * It exercises exactly the calls the FSKit appex will need:
 *   1. open a volume from a file/device path
 *   2. enumerate the root directory
 *   3. open a named file, read its contents
 *
 * Usage:
 *   ntfs_harness <image-or-device> [file-to-read]
 *
 * Build: see the Makefile in this directory.
 */

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include <ntfs-3g/volume.h>
#include <ntfs-3g/dir.h>
#include <ntfs-3g/inode.h>
#include <ntfs-3g/attrib.h>
#include <ntfs-3g/unistr.h>

/* Callback for ntfs_readdir: print one entry per directory item. */
static int list_entry(void *dirent, const ntfschar *name, const int name_len,
                      const int name_type, const s64 pos,
                      const MFT_REF mref, const unsigned dt_type)
{
    (void)dirent; (void)pos;

    /* Skip the DOS-only short-name duplicates. */
    if (name_type == FILE_NAME_DOS)
        return 0;

    char *utf8 = NULL;
    if (ntfs_ucstombs(name, name_len, &utf8, 0) < 0) {
        fprintf(stderr, "  <name decode failed>\n");
        return 0;
    }

    const char *kind = (dt_type == NTFS_DT_DIR) ? "dir " : "file";
    printf("  [%s] %-40s (inode %llu)\n", kind, utf8,
           (unsigned long long)MREF(mref));
    free(utf8);
    return 0;
}

static int read_file(ntfs_volume *vol, const char *path)
{
    ntfs_inode *ni = ntfs_pathname_to_inode(vol, NULL, path);
    if (!ni) {
        fprintf(stderr, "read: cannot resolve '%s'\n", path);
        return 1;
    }

    ntfs_attr *na = ntfs_attr_open(ni, AT_DATA, AT_UNNAMED, 0);
    if (!na) {
        fprintf(stderr, "read: cannot open $DATA of '%s'\n", path);
        ntfs_inode_close(ni);
        return 1;
    }

    printf("\n== Reading '%s' (%lld bytes) ==\n", path, (long long)na->data_size);

    s64 offset = 0;
    char buf[4096];
    s64 total = 0;
    while (offset < na->data_size) {
        s64 want = na->data_size - offset;
        if (want > (s64)sizeof(buf)) want = sizeof(buf);
        s64 got = ntfs_attr_pread(na, offset, want, buf);
        if (got <= 0) break;
        fwrite(buf, 1, (size_t)got, stdout);
        offset += got;
        total += got;
    }
    printf("\n== Read %lld bytes ==\n", (long long)total);

    ntfs_attr_close(na);
    ntfs_inode_close(ni);
    return 0;
}

int main(int argc, char **argv)
{
    if (argc < 2) {
        fprintf(stderr, "usage: %s <image-or-device> [file-to-read]\n", argv[0]);
        return 2;
    }
    const char *source = argv[1];

    /* Mount read-only for the spike; NTFS_MNT_RDONLY keeps us safe. */
    ntfs_volume *vol = ntfs_mount(source, NTFS_MNT_RDONLY);
    if (!vol) {
        perror("ntfs_mount");
        fprintf(stderr, "Failed to mount '%s' as NTFS.\n", source);
        return 1;
    }

    printf("== Mounted NTFS volume ==\n");
    printf("  label:        %s\n", vol->vol_name ? vol->vol_name : "(none)");
    printf("  cluster size: %u bytes\n", (unsigned)vol->cluster_size);
    printf("  volume size:  %lld clusters\n", (long long)vol->nr_clusters);

    printf("\n== Root directory ==\n");
    ntfs_inode *root = ntfs_inode_open(vol, FILE_root);
    if (!root) {
        fprintf(stderr, "cannot open root inode\n");
        ntfs_umount(vol, TRUE);
        return 1;
    }
    s64 pos = 0;
    ntfs_readdir(root, &pos, NULL, list_entry);
    ntfs_inode_close(root);

    int rc = 0;
    if (argc >= 3)
        rc = read_file(vol, argv[2]);

    ntfs_umount(vol, TRUE);
    return rc;
}
