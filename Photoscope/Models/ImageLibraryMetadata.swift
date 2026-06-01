//
//  ImageLibraryMetadata.swift
//  Photoscope
//

import Foundation
import AppKit
import ImageIO

/// Lightweight metadata for a single image, extracted once on import
nonisolated struct ImageMetadata: Codable, Identifiable, Hashable {
    let id: UUID
    let filename: String
    let fileURL: URL
    let fileSize: Int64
    let createdDate: Date
    let modifiedDate: Date
    let dimensions: CGSize
    let colorSpace: String
    let isRAW: Bool
    var cachedThumbnailPath: URL?
    var cachedPreviewPath: URL?
    let adjustmentsApplied: Bool

    enum CodingKeys: String, CodingKey {
        case id, filename, fileURL, fileSize, createdDate, modifiedDate
        case dimensionsWidth = "dimensions_width"
        case dimensionsHeight = "dimensions_height"
        case colorSpace, isRAW, cachedThumbnailPath, cachedPreviewPath, adjustmentsApplied
    }

    init(
        id: UUID = UUID(),
        filename: String,
        fileURL: URL,
        fileSize: Int64,
        createdDate: Date,
        modifiedDate: Date,
        dimensions: CGSize,
        colorSpace: String,
        isRAW: Bool,
        cachedThumbnailPath: URL? = nil,
        cachedPreviewPath: URL? = nil,
        adjustmentsApplied: Bool = false
    ) {
        self.id = id
        self.filename = filename
        self.fileURL = fileURL
        self.fileSize = fileSize
        self.createdDate = createdDate
        self.modifiedDate = modifiedDate
        self.dimensions = dimensions
        self.colorSpace = colorSpace
        self.isRAW = isRAW
        self.cachedThumbnailPath = cachedThumbnailPath
        self.cachedPreviewPath = cachedPreviewPath
        self.adjustmentsApplied = adjustmentsApplied
    }

    // MARK: - Codable
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(UUID.self, forKey: .id)
        self.filename = try container.decode(String.self, forKey: .filename)
        self.fileURL = try container.decode(URL.self, forKey: .fileURL)
        self.fileSize = try container.decode(Int64.self, forKey: .fileSize)
        self.createdDate = try container.decode(Date.self, forKey: .createdDate)
        self.modifiedDate = try container.decode(Date.self, forKey: .modifiedDate)
        let width = try container.decode(CGFloat.self, forKey: .dimensionsWidth)
        let height = try container.decode(CGFloat.self, forKey: .dimensionsHeight)
        self.dimensions = CGSize(width: width, height: height)
        self.colorSpace = try container.decode(String.self, forKey: .colorSpace)
        self.isRAW = try container.decode(Bool.self, forKey: .isRAW)
        self.cachedThumbnailPath = try container.decodeIfPresent(URL.self, forKey: .cachedThumbnailPath)
        self.cachedPreviewPath = try container.decodeIfPresent(URL.self, forKey: .cachedPreviewPath)
        self.adjustmentsApplied = try container.decodeIfPresent(Bool.self, forKey: .adjustmentsApplied) ?? false
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(filename, forKey: .filename)
        try container.encode(fileURL, forKey: .fileURL)
        try container.encode(fileSize, forKey: .fileSize)
        try container.encode(createdDate, forKey: .createdDate)
        try container.encode(modifiedDate, forKey: .modifiedDate)
        try container.encode(dimensions.width, forKey: .dimensionsWidth)
        try container.encode(dimensions.height, forKey: .dimensionsHeight)
        try container.encode(colorSpace, forKey: .colorSpace)
        try container.encode(isRAW, forKey: .isRAW)
        try container.encodeIfPresent(cachedThumbnailPath, forKey: .cachedThumbnailPath)
        try container.encodeIfPresent(cachedPreviewPath, forKey: .cachedPreviewPath)
        try container.encode(adjustmentsApplied, forKey: .adjustmentsApplied)
    }
}

/// Index of all imported images in the current session
nonisolated final class ImageLibraryIndex: Codable {
    let version: Int = 1
    var images: [ImageMetadata] = []
    var lastIndexedDate: Date = Date()

    enum CodingKeys: String, CodingKey {
        case version, images, lastIndexedDate
    }

    init() {}

    // MARK: - Persistence

    /// Get the path where index is stored
    static var persistencePath: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let photoscopeDir = appSupport.appendingPathComponent("Photoscope")
        return photoscopeDir.appendingPathComponent("library-index.json")
    }

    /// Check if a persisted index exists
    static var exists: Bool {
        FileManager.default.fileExists(atPath: persistencePath.path)
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let version = try container.decode(Int.self, forKey: .version)
        guard version == 1 else {
            throw DecodingError.dataCorruptedError(
                forKey: .version,
                in: container,
                debugDescription: "Unsupported library index version"
            )
        }
        self.images = try container.decode([ImageMetadata].self, forKey: .images)
        self.lastIndexedDate = try container.decode(Date.self, forKey: .lastIndexedDate)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(version, forKey: .version)
        try container.encode(images, forKey: .images)
        try container.encode(lastIndexedDate, forKey: .lastIndexedDate)
    }

    /// Save index to application support directory
    func save() throws {
        let url = Self.persistencePath
        let dir = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(self)
        try data.write(to: url, options: .atomic)

        lastIndexedDate = Date()
    }

    /// Save index to custom location (for backwards compatibility)
    func save(to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(self)
        try data.write(to: url, options: .atomic)
    }

    /// Load index from application support directory
    static func load() throws -> ImageLibraryIndex {
        let data = try Data(contentsOf: persistencePath)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(ImageLibraryIndex.self, from: data)
    }

    /// Load index from custom location (for backwards compatibility)
    static func load(from url: URL) throws -> ImageLibraryIndex {
        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(ImageLibraryIndex.self, from: data)
    }

    /// Add or update metadata for a single image
    func addOrUpdate(_ metadata: ImageMetadata) {
        if let index = images.firstIndex(where: { $0.id == metadata.id }) {
            images[index] = metadata
        } else {
            images.append(metadata)
        }
        lastIndexedDate = Date()
    }

    /// Batch add or update multiple images
    func addOrUpdateBatch(_ metadataList: [ImageMetadata]) {
        for metadata in metadataList {
            addOrUpdate(metadata)
        }
    }

    /// Remove metadata by ID
    func remove(id: UUID) {
        images.removeAll { $0.id == id }
        lastIndexedDate = Date()
    }

    /// Find metadata by ID
    func metadata(for id: UUID) -> ImageMetadata? {
        images.first { $0.id == id }
    }

    /// Find metadata by file URL
    func metadata(for fileURL: URL) -> ImageMetadata? {
        images.first { $0.fileURL == fileURL }
    }
}
