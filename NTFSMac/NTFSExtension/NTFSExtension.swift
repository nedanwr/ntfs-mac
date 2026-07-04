//
//  NTFSExtension.swift
//  NTFSExtension
//
//  Created by Naveed Ali Anwar on 7/4/26.
//

import ExtensionFoundation
import Foundation
import FSKit

@main
struct NTFSExtension : UnaryFileSystemExtension {
    var fileSystem : FSUnaryFileSystem & FSUnaryFileSystemOperations {
        NTFSExtensionFileSystem()
    }
}
