# ntfs-mac

> [!WARNING]
> **This project is abandoned and no longer maintained.**

ntfs-mac was meant to be a free, open-source macOS app for reading and writing NTFS external drives. It was built on Apple's FSKit framework, so it ran in user space with no kernel extensions and no SIP changes, and it used libntfs-3g to handle the on-disk format.

## Why it was abandoned

Some of the Apple APIs this project needs, such as the FSKit file system module entitlement, are only available with a paid Apple Developer Program membership. ntfs-mac is a free and open-source project with no funding, so I can't pay for that membership, and without it the project can't be built into something people can use.

## License

GPLv2. See [LICENSE](LICENSE).
