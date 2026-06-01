//
//  PhotoItem+Caching.swift
//  Photoscope
//

import AppKit
import CoreGraphics
import CoreImage
import Foundation
import ImageIO

extension PhotoItem {
    /// Load thumbnail from cache, or generate and cache it
    mutating func loadThumbnail(maxSize: Int = 120) -> NSImage? {
        // Check memory cache first
        if let cached = cachedThumbnail {
            return cached
        }

        // Check disk cache
        if let diskCached = ImageCacheManager.shared.loadCachedThumbnail(for: id) {
            cachedThumbnail = diskCached
            return diskCached
        }

        // Generate and cache
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxSize,
            kCGImageSourceShouldCache: false
        ]
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let thumb = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary)
        else { return nil }

        let nsImage = NSImage(cgImage: thumb, size: .zero)

        // Cache to disk
        _ = ImageCacheManager.shared.cacheThumbnail(nsImage, for: id)
        cachedThumbnail = nsImage

        return nsImage
    }

    /// Load preview from cache, or generate and cache it
    mutating nonisolated func loadPreview() -> NSImage? {
        // Check memory cache first
        if let cached = cachedPreview {
            return cached
        }

        // Check disk cache
        if let diskCached = ImageCacheManager.shared.loadCachedPreview(for: id) {
            cachedPreview = diskCached
            return diskCached
        }

        // Generate and cache
        let maxPixels = 2048
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixels,
            kCGImageSourceShouldCache: false
        ]
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let preview = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary)
        else { return nil }

        let nsImage = NSImage(cgImage: preview, size: .zero)

        // Cache to disk
        _ = ImageCacheManager.shared.cachePreview(nsImage, for: id)
        cachedPreview = nsImage

        return nsImage
    }
}
