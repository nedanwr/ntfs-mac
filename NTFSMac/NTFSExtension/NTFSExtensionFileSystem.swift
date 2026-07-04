//
//  NTFSExtensionFileSystem.swift
//  NTFSExtension
//
//  Created by Naveed Ali Anwar on 7/4/26.
//

import Foundation
import FSKit

@objc
class NTFSExtensionFileSystem : FSUnaryFileSystem & FSUnaryFileSystemOperations {
    func probeResource(resource: FSResource, replyHandler: @escaping (FSProbeResult?, (any Error)?) -> Void) {
        replyHandler(.notRecognized, nil)
    }
    
    func loadResource(resource: FSResource, options: FSTaskOptions, replyHandler: @escaping (FSVolume?, (any Error)?) -> Void) {
        replyHandler(FSVolume(volumeID: .init(uuid: UUID()), volumeName: FSFileName(string: "My Volume")), nil)
    }

    func unloadResource(resource: FSResource, options: FSTaskOptions) async throws {
    }
}
