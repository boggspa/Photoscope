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
    static let photoscopeProject = UTType(exportedAs: "io.github.boggspa.photoscope.project")
}

// MARK: - Project model

struct PhotoscopeProject: Codable {
    /// Bump when the schema changes. Version 3 adds optional security-scoped bookmarks.
    var version: Int = 3

    /// Stable library entries. Multiple entries may point to the same source URL.
    var photoEntries: [PhotoscopeProjectPhotoEntry]

    /// Legacy absolute URL strings for every photo in the file list, in order.
    var photoURLStrings: [String]

    /// Per-photo edit state, keyed by entry UUID string in v2 or absolute URL string in v1.
    var editStates: [String: PhotoEditState]

    /// Lightweight culling metadata, keyed by entry UUID string in v2 or absolute URL string in v1.
    var cullMetadata: [String: PhotoCullMetadata]

    /// The selected photo's entry UUID string at save time (restored on load).
    var selectedPhotoIDString: String?

    /// Legacy selected photo URL string at save time.
    var selectedURLString: String?

    init(
        version: Int = 3,
        photoEntries: [PhotoscopeProjectPhotoEntry]? = nil,
        photoURLStrings: [String],
        editStates: [String: PhotoEditState],
        cullMetadata: [String: PhotoCullMetadata] = [:],
        selectedPhotoIDString: String? = nil,
        selectedURLString: String?
    ) {
        self.version = version
        self.photoEntries = photoEntries ?? photoURLStrings.map {
            PhotoscopeProjectPhotoEntry(id: UUID(), urlString: $0, isVirtualCopy: false)
        }
        self.photoURLStrings = photoURLStrings
        self.editStates = editStates
        self.cullMetadata = cullMetadata
        self.selectedPhotoIDString = selectedPhotoIDString
        self.selectedURLString = selectedURLString
    }

    enum CodingKeys: String, CodingKey {
        case version
        case photoEntries
        case photoURLStrings
        case editStates
        case cullMetadata
        case selectedPhotoIDString
        case selectedURLString
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        version = try container.decodeIfPresent(Int.self, forKey: .version) ?? 1
        photoURLStrings = try container.decode([String].self, forKey: .photoURLStrings)
        photoEntries = try container.decodeIfPresent([PhotoscopeProjectPhotoEntry].self, forKey: .photoEntries)
            ?? photoURLStrings.map { PhotoscopeProjectPhotoEntry(id: UUID(), urlString: $0, isVirtualCopy: false) }
        editStates = try container.decodeIfPresent([String: PhotoEditState].self, forKey: .editStates) ?? [:]
        cullMetadata = try container.decodeIfPresent([String: PhotoCullMetadata].self, forKey: .cullMetadata) ?? [:]
        selectedPhotoIDString = try container.decodeIfPresent(String.self, forKey: .selectedPhotoIDString)
        selectedURLString = try container.decodeIfPresent(String.self, forKey: .selectedURLString)
    }
}

struct PhotoscopeProjectPhotoEntry: Codable, Equatable {
    var id: UUID
    var urlString: String
    var isVirtualCopy: Bool = false
    var bookmarkData: Data? = nil
}

struct PhotoCullMetadata: Codable, Equatable {
    var rating: Int = 0
    var isFlagged: Bool = false
    var isRejected: Bool = false
    var colorLabel: PhotoColorLabel = .none

    var clamped: PhotoCullMetadata {
        PhotoCullMetadata(
            rating: min(max(rating, 0), 5),
            isFlagged: isFlagged,
            isRejected: isRejected,
            colorLabel: colorLabel
        )
    }
}

enum PhotoColorLabel: String, Codable, CaseIterable, Identifiable, Equatable {
    case none
    case red
    case yellow
    case green
    case blue
    case purple

    var id: Self { self }

    var title: String {
        switch self {
        case .none: return "None"
        case .red: return "Red"
        case .yellow: return "Yellow"
        case .green: return "Green"
        case .blue: return "Blue"
        case .purple: return "Purple"
        }
    }
}
