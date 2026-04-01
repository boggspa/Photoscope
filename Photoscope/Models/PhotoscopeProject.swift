//
//  PhotoscopeProject.swift
//  Photoscope
//
//  On-disk representation of a saved session.
//  Encoded as JSON with the .photoscope extension.
//

import Foundation
import UniformTypeIdentifiers

// MARK: - File type

extension UTType {
    /// Custom document type for Photoscope project files (.photoscope).
    static let photoscopeProject = UTType(exportedAs: "com.chrisizatt.photoscope.project")
}

// MARK: - Project model

struct PhotoscopeProject: Codable {
    /// Bump when the schema changes in a breaking way.
    var version: Int = 1

    /// Absolute URL strings for every photo in the file list, in order.
    var photoURLStrings: [String]

    /// Per-photo edit state, keyed by the photo's absolute URL string.
    var editStates: [String: PhotoEditState]

    /// The selected photo's URL string at save time (restored on load).
    var selectedURLString: String?
}
