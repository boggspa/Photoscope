//
//  PhotoItem.swift
//  Photoscope
//

import Foundation
import AppKit
import CoreGraphics
import CoreImage
import ImageIO

enum RawDecodeMode: String, Codable, Equatable {
    case notRaw
    case rawFilter
    case rawCGImage
    case embeddedPreview
    case nonRaw
    case failed

    nonisolated var isRawSensorData: Bool {
        self == .rawFilter || self == .rawCGImage
    }

    nonisolated var label: String {
        switch self {
        case .notRaw: return "Photo"
        case .rawFilter: return "RAW (CIRAWFilter)"
        case .rawCGImage: return "RAW (CGImageSource)"
        case .embeddedPreview: return "Embedded preview"
        case .nonRaw: return "Standard image"
        case .failed: return "Unknown"
        }
    }
}

struct PhotoItem: Identifiable, Equatable {
    let id: UUID
    let url: URL
    let metadata: ImageMetadata
    let isVirtualCopy: Bool

    var rating: Int
    var isFlagged: Bool
    var isRejected: Bool
    var colorLabel: PhotoColorLabel
    var cachedThumbnail: NSImage?
    var cachedPreview: NSImage?

    nonisolated var displayName: String {
        guard isVirtualCopy else { return url.lastPathComponent }

        let stem = url.deletingPathExtension().lastPathComponent
        let ext = url.pathExtension
        if ext.isEmpty { return "\(stem) (Virtual Copy)" }
        return "\(stem) (Virtual Copy).\(ext)"
    }

    nonisolated var isRAW: Bool {
        ["rw2", "nef", "arw", "cr2", "cr3", "dng", "raf", "orf", "pef", "srw"]
            .contains(url.pathExtension.lowercased())
    }

    /// Find a JPEG sidecar for this RAW file (for exposure fusion).
    ///
    /// Looks for common naming patterns:
    /// - photo.cr2 + photo.jpg (Canon)
    /// - photo.nef + photo.jpg (Nikon)
    /// - photo.raw + photo.jpg (generic)
    ///
    /// - Returns: URL of JPEG sidecar if found, nil otherwise
    nonisolated func findExposureSidecar() -> URL? {
        guard isRAW else { return nil }

        let directory = url.deletingLastPathComponent()
        let stem = url.deletingPathExtension().lastPathComponent

        // Check for common JPEG extensions in order of likelihood
        let jpegExtensions = ["jpg", "jpeg", "JPG", "JPEG"]

        for ext in jpegExtensions {
            let jpegURL = directory.appendingPathComponent(stem).appendingPathExtension(ext)

            // Check if file exists
            if FileManager.default.fileExists(atPath: jpegURL.path) {
                return jpegURL
            }
        }

        return nil
    }

    static func == (lhs: PhotoItem, rhs: PhotoItem) -> Bool { lhs.id == rhs.id }

    /// Create a PhotoItem from a file URL
    init(url: URL) {
        self.init(url: url, id: UUID(), isVirtualCopy: false)
    }

    /// Create a PhotoItem from a file URL with a stable library identity.
    init(url: URL, id: UUID, isVirtualCopy: Bool = false) {
        self.url = url
        self.id = id
        self.isVirtualCopy = isVirtualCopy

        // Extract metadata synchronously
        let metadata = Self.extractMetadata(from: url, id: self.id)
        self.metadata = metadata
        self.rating = 0
        self.isFlagged = false
        self.isRejected = false
        self.colorLabel = .none
        self.cachedThumbnail = nil
        self.cachedPreview = nil
    }

    /// Create a PhotoItem from existing metadata
    init(from metadata: ImageMetadata) {
        self.id = metadata.id
        self.url = metadata.fileURL
        self.metadata = metadata
        self.isVirtualCopy = false
        self.rating = 0
        self.isFlagged = false
        self.isRejected = false
        self.colorLabel = .none
        self.cachedThumbnail = nil
        self.cachedPreview = nil
    }

    /// Create a virtual copy that points at the same source file with a distinct library identity.
    init(virtualCopyOf original: PhotoItem, id: UUID = UUID()) {
        self.id = id
        self.url = original.url
        self.metadata = ImageMetadata(
            id: id,
            filename: original.metadata.filename,
            fileURL: original.metadata.fileURL,
            fileSize: original.metadata.fileSize,
            createdDate: original.metadata.createdDate,
            modifiedDate: original.metadata.modifiedDate,
            dimensions: original.metadata.dimensions,
            colorSpace: original.metadata.colorSpace,
            isRAW: original.metadata.isRAW,
            adjustmentsApplied: original.metadata.adjustmentsApplied
        )
        self.isVirtualCopy = true
        self.rating = 0
        self.isFlagged = false
        self.isRejected = false
        self.colorLabel = .none
        self.cachedThumbnail = nil
        self.cachedPreview = nil
    }

    /// Extract metadata from a file
    nonisolated private static func extractMetadata(from fileURL: URL, id: UUID) -> ImageMetadata {
        let fileAttrs = try? FileManager.default.attributesOfItem(atPath: fileURL.path)
        let fileSize = fileAttrs?[.size] as? Int64 ?? 0
        let createdDate = (fileAttrs?[.creationDate] as? Date) ?? Date()
        let modifiedDate = (fileAttrs?[.modificationDate] as? Date) ?? Date()

        // Extract image dimensions
        let (width, height, colorSpace) = extractImageDimensions(from: fileURL)

        let isRAW = ["rw2", "nef", "arw", "cr2", "cr3", "dng", "raf", "orf", "pef", "srw"]
            .contains(fileURL.pathExtension.lowercased())

        return ImageMetadata(
            id: id,
            filename: fileURL.lastPathComponent,
            fileURL: fileURL,
            fileSize: fileSize,
            createdDate: createdDate,
            modifiedDate: modifiedDate,
            dimensions: CGSize(width: width, height: height),
            colorSpace: colorSpace,
            isRAW: isRAW,
            adjustmentsApplied: false
        )
    }

    /// Extract dimensions and color space from image
    nonisolated private static func extractImageDimensions(from fileURL: URL) -> (CGFloat, CGFloat, String) {
        let opts: [CFString: Any] = [
            kCGImageSourceShouldCache: false
        ]

        guard let source = CGImageSourceCreateWithURL(fileURL as CFURL, opts as CFDictionary),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any]
        else {
            return (0, 0, "Unknown")
        }

        let width = props[kCGImagePropertyPixelWidth as String] as? CGFloat ?? 0
        let height = props[kCGImagePropertyPixelHeight as String] as? CGFloat ?? 0

        // Determine color space
        var colorSpace = "sRGB"
        if let colorSpaceInfo = props[kCGImagePropertyColorModel as String] as? String {
            colorSpace = colorSpaceInfo
        }

        return (width, height, colorSpace)
    }


}
