//
//  NTFSExtensionFileSystem.swift
//  NTFSExtension
//
//  Created by Naveed Ali Anwar on 7/4/26.
//
//  Phase 0 / Spike 1: a toy FSKit module that proves the FSKit plumbing.
//  `probeResource` performs a *real* NTFS boot-sector probe against the block
//  device so DiskArbitration/fskitd recognition can be tested on real hardware.
//  The load side still returns a stub volume — read/write operations arrive in
//  Phase 1+.
//

import Foundation
import os
import FSKit

private let log = Logger(subsystem: "nedanwr.NTFSMac.NTFSExtension",
                         category: "probe")

/// Layout of the NTFS boot sector (BIOS Parameter Block) fields we care about.
/// Offsets per the NTFS on-disk format.
private enum NTFSBootSector {
    static let size = 512
    static let oemIDOffset = 3            // 8 bytes: "NTFS    "
    static let oemIDLength = 8
    static let bytesPerSectorOffset = 11  // 2 bytes, little-endian
    static let serialNumberOffset = 0x48  // 8 bytes: volume serial number
    static let signatureOffset = 510      // 2 bytes: 0x55 0xAA
    static let oemID: [UInt8] = Array("NTFS    ".utf8)
}

@objc
class NTFSExtensionFileSystem: FSUnaryFileSystem, FSUnaryFileSystemOperations {

    func probeResource(resource: FSResource,
                       replyHandler: @escaping (FSProbeResult?, (any Error)?) -> Void) {
        guard let device = resource as? FSBlockDeviceResource else {
            log.error("probe: resource is not a block device")
            replyHandler(.notRecognized, nil)
            return
        }

        let buffer = UnsafeMutableRawBufferPointer.allocate(
            byteCount: NTFSBootSector.size, alignment: 8)
        defer { buffer.deallocate() }

        do {
            let read = try device.read(into: buffer, startingAt: 0,
                                       length: NTFSBootSector.size)
            guard read >= NTFSBootSector.size else {
                log.error("probe: short read (\(read) bytes)")
                replyHandler(.notRecognized, nil)
                return
            }
        } catch {
            log.error("probe: read failed: \(error.localizedDescription)")
            replyHandler(nil, error)
            return
        }

        let bytes = buffer.bindMemory(to: UInt8.self)

        // 1. Boot signature 0x55AA at offset 510.
        guard bytes[NTFSBootSector.signatureOffset] == 0x55,
              bytes[NTFSBootSector.signatureOffset + 1] == 0xAA else {
            replyHandler(.notRecognized, nil)
            return
        }

        // 2. OEM ID must be exactly "NTFS    ".
        let oem = (0..<NTFSBootSector.oemIDLength).map {
            bytes[NTFSBootSector.oemIDOffset + $0]
        }
        guard oem == NTFSBootSector.oemID else {
            replyHandler(.notRecognized, nil)
            return
        }

        // 3. Derive a stable container UUID from the 64-bit volume serial number.
        let serial = readLittleEndian(bytes, at: NTFSBootSector.serialNumberOffset,
                                      count: 8)
        let uuid = uuid(fromSerial: serial)
        let containerID = FSContainerIdentifier(uuid: uuid as UUID)

        log.info("probe: recognized NTFS volume, serial \(String(serial, radix: 16))")

        // The volume label lives in the $Volume MFT record, not the boot sector;
        // Phase 1 reads it properly. For the spike, name from the serial.
        let name = String(format: "NTFS-%08X", UInt32(truncatingIfNeeded: serial))
        replyHandler(.recognized(name: name, containerID: containerID), nil)
    }

    func loadResource(resource: FSResource,
                      options: FSTaskOptions,
                      replyHandler: @escaping (FSVolume?, (any Error)?) -> Void) {
        // Stub volume — real FSVolume.Operations implementation lands in Phase 1.
        replyHandler(FSVolume(volumeID: .init(uuid: UUID()),
                              volumeName: FSFileName(string: "NTFS (stub)")), nil)
    }

    func unloadResource(resource: FSResource, options: FSTaskOptions) async throws {
    }

    // MARK: - Helpers

    private func readLittleEndian(_ bytes: UnsafeMutableBufferPointer<UInt8>,
                                  at offset: Int, count: Int) -> UInt64 {
        var value: UInt64 = 0
        for i in 0..<count {
            value |= UInt64(bytes[offset + i]) << (8 * i)
        }
        return value
    }

    /// Build a deterministic UUID from the NTFS volume serial number so the same
    /// physical volume always maps to the same container ID.
    private func uuid(fromSerial serial: UInt64) -> NSUUID {
        var bytes = [UInt8](repeating: 0, count: 16)
        withUnsafeBytes(of: serial.littleEndian) { raw in
            for i in 0..<8 { bytes[8 + i] = raw[i] }
        }
        // Tag the high bytes so this reads as an NTFS-derived identifier.
        bytes[0] = 0x4E; bytes[1] = 0x54; bytes[2] = 0x46; bytes[3] = 0x53 // "NTFS"
        return NSUUID(uuidBytes: bytes)
    }
}
