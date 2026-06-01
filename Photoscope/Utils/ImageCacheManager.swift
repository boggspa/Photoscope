//
//  ImageCacheManager.swift
//  Photoscope
//

import Foundation
import AppKit

/// Manages on-disk caching of image thumbnails and previews
nonisolated class ImageCacheManager {
    static let shared = ImageCacheManager()

    private let fileManager = FileManager.default
    private let cacheDirectory: URL
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private let operationQueue = DispatchQueue(label: "com.photoscope.cache", attributes: .concurrent)

    /// Callback to track cache hits/misses (for metrics)
    var onCacheHit: (() -> Void)?
    var onCacheMiss: (() -> Void)?

    private init() {
        // Cache directory: ~/Library/Caches/Photoscope/image-cache/
        let cacheBase = fileManager.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        cacheDirectory = cacheBase.appendingPathComponent("Photoscope").appendingPathComponent("image-cache")

        // Create directory if needed
        try? fileManager.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
    }

    // MARK: - Public API: Caching

    /// Cache a thumbnail image
    func cacheThumbnail(_ image: NSImage, for photoId: UUID) -> URL? {
        let thumbnailURL = cacheDirectory.appendingPathComponent(photoId.uuidString).appendingPathComponent("thumb.jpg")
        return cacheImage(image, to: thumbnailURL, quality: 0.8)
    }

    /// Cache a preview image
    func cachePreview(_ image: NSImage, for photoId: UUID) -> URL? {
        let previewURL = cacheDirectory.appendingPathComponent(photoId.uuidString).appendingPathComponent("preview.jpg")
        return cacheImage(image, to: previewURL, quality: 0.85)
    }

    /// Load a cached thumbnail
    func loadCachedThumbnail(for photoId: UUID) -> NSImage? {
        let thumbnailURL = cacheDirectory.appendingPathComponent(photoId.uuidString).appendingPathComponent("thumb.jpg")
        if let image = loadImageFromDisk(at: thumbnailURL) {
            onCacheHit?()
            return image
        }
        onCacheMiss?()
        return nil
    }

    /// Load a cached preview
    func loadCachedPreview(for photoId: UUID) -> NSImage? {
        let previewURL = cacheDirectory.appendingPathComponent(photoId.uuidString).appendingPathComponent("preview.jpg")
        if let image = loadImageFromDisk(at: previewURL) {
            onCacheHit?()
            return image
        }
        onCacheMiss?()
        return nil
    }

    /// Check if thumbnail is cached
    func isCachedThumbnail(for photoId: UUID) -> Bool {
        let thumbnailURL = cacheDirectory.appendingPathComponent(photoId.uuidString).appendingPathComponent("thumb.jpg")
        return fileManager.fileExists(atPath: thumbnailURL.path)
    }

    /// Check if preview is cached
    func isCachedPreview(for photoId: UUID) -> Bool {
        let previewURL = cacheDirectory.appendingPathComponent(photoId.uuidString).appendingPathComponent("preview.jpg")
        return fileManager.fileExists(atPath: previewURL.path)
    }

    /// Clear all cached files for a specific photo
    func clearCache(for photoId: UUID) {
        let photoDir = cacheDirectory.appendingPathComponent(photoId.uuidString)
        try? fileManager.removeItem(at: photoDir)
    }

    /// Estimate total cache size in bytes
    func estimateCacheSize() -> Int64 {
        var totalSize: Int64 = 0
        guard let enumerator = fileManager.enumerator(at: cacheDirectory, includingPropertiesForKeys: [.fileSizeKey]) else {
            return 0
        }
        for case let url as URL in enumerator {
            if let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize {
                totalSize += Int64(size)
            }
        }
        return totalSize
    }

    /// Prune oldest cache files to stay under size limit
    func pruneOldestCaches(toSize maxBytes: Int64) {
        let currentSize = estimateCacheSize()
        guard currentSize > maxBytes else { return }

        // Collect all cache files with their modification dates
        var cacheFiles: [(url: URL, modified: Date)] = []
        guard let enumerator = fileManager.enumerator(at: cacheDirectory, includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey]) else {
            return
        }

        for case let url as URL in enumerator {
            if let attrs = try? url.resourceValues(forKeys: [.contentModificationDateKey]),
               let modDate = attrs.contentModificationDate {
                cacheFiles.append((url, modDate))
            }
        }

        // Sort by modification date (oldest first)
        cacheFiles.sort { $0.modified < $1.modified }

        // Remove oldest files until under limit
        var sizeAfterPrune = currentSize
        for (url, _) in cacheFiles {
            if sizeAfterPrune <= maxBytes { break }

            if let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize {
                try? fileManager.removeItem(at: url)
                sizeAfterPrune -= Int64(size)
            }
        }
    }

    // MARK: - Private Helpers

    /// Save an image to disk as JPEG
    private func cacheImage(_ image: NSImage, to url: URL, quality: CGFloat) -> URL? {
        // Create parent directory
        let parentDir = url.deletingLastPathComponent()
        try? fileManager.createDirectory(at: parentDir, withIntermediateDirectories: true)

        // Convert to CGImage for JPEG encoding
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return nil
        }

        // Encode as JPEG
        let nsImage = NSImage(cgImage: cgImage, size: image.size)
        guard let tiffData = nsImage.tiffRepresentation,
              let bitmapImage = NSBitmapImageRep(data: tiffData),
              let jpegData = bitmapImage.representation(using: .jpeg, properties: [.compressionFactor: quality])
        else {
            return nil
        }

        // Write to disk
        do {
            try jpegData.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    /// Load an image from disk
    private func loadImageFromDisk(at url: URL) -> NSImage? {
        guard fileManager.fileExists(atPath: url.path) else { return nil }
        return NSImage(contentsOf: url)
    }
}
