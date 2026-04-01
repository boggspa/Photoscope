//
//  PhotoItem.swift
//  Photoscope
//

import Foundation
import AppKit
import CoreGraphics
import ImageIO

struct PhotoItem: Identifiable, Equatable {
    let id: UUID
    let url: URL
    let metadata: ImageMetadata

    var cachedThumbnail: NSImage?
    var cachedPreview: NSImage?

    var displayName: String { url.lastPathComponent }

    var isRAW: Bool {
        ["rw2", "nef", "arw", "cr2", "cr3", "dng", "raf", "orf", "pef", "srw"]
            .contains(url.pathExtension.lowercased())
    }

    static func == (lhs: PhotoItem, rhs: PhotoItem) -> Bool { lhs.id == rhs.id }

    /// Create a PhotoItem from a file URL
    init(url: URL) {
        self.url = url
        self.id = UUID()

        // Extract metadata synchronously
        let metadata = Self.extractMetadata(from: url, id: self.id)
        self.metadata = metadata
        self.cachedThumbnail = nil
        self.cachedPreview = nil
    }

    /// Create a PhotoItem from existing metadata
    init(from metadata: ImageMetadata) {
        self.id = metadata.id
        self.url = metadata.fileURL
        self.metadata = metadata
        self.cachedThumbnail = nil
        self.cachedPreview = nil
    }

    /// Extract metadata from a file
    private static func extractMetadata(from fileURL: URL, id: UUID) -> ImageMetadata {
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
    private static func extractImageDimensions(from fileURL: URL) -> (CGFloat, CGFloat, String) {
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

    /// Load the full resolution image (on-demand)
    func loadFullResolution() -> CGImage? {
        // CGImageSource handles most RAW formats natively on macOS
        let opts: [CFString: Any] = [
            kCGImageSourceShouldCache: false,
            kCGImageSourceShouldAllowFloat: true
        ]
        if let src = CGImageSourceCreateWithURL(url as CFURL, opts as CFDictionary),
           let img = CGImageSourceCreateImageAtIndex(src, 0, opts as CFDictionary) {
            return img
        }
        // Fallback: exiftool for unsupported RAW formats (e.g. Panasonic RW2)
        return ExifToolBridge.extractPreview(from: url)
    }

    /// Load the full resolution image (legacy name, redirects to loadFullResolution)
    func loadImage() -> CGImage? {
        loadFullResolution()
    }

    /// Read the camera ISO speed from EXIF metadata, if present.
    func readISO() -> Int? {
        guard let src   = CGImageSourceCreateWithURL(url as CFURL, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [String: Any],
              let exif  = props[kCGImagePropertyExifDictionary as String] as? [String: Any]
        else { return nil }
        // EXIF ISOSpeedRatings is an array; some encoders write it as a plain number.
        if let arr = exif[kCGImagePropertyExifISOSpeedRatings as String] as? [Int] { return arr.first }
        if let num = exif[kCGImagePropertyExifISOSpeedRatings as String] as? Int   { return num }
        return nil
    }

    /// Load complete EXIF metadata from image file
    func loadFullEXIF() -> EXIFMetadata {
        var metadata = EXIFMetadata()

        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [String: Any]
        else { return metadata }

        // Extract EXIF dictionary
        guard let exif = props[kCGImagePropertyExifDictionary as String] as? [String: Any] else {
            return metadata
        }

        // Camera info
        var cameraInfo = CameraInfo()

        // Camera make and model
        if let tiffDict = props[kCGImagePropertyTIFFDictionary as String] as? [String: Any] {
            cameraInfo.make = tiffDict[kCGImagePropertyTIFFMake as String] as? String
            cameraInfo.model = tiffDict[kCGImagePropertyTIFFModel as String] as? String
        }

        // Lens model
        cameraInfo.lensModel = exif[kCGImagePropertyExifLensModel as String] as? String

        // Focal length
        if let focalLength = exif[kCGImagePropertyExifFocalLength as String] as? Double {
            cameraInfo.focalLength = focalLength
        }

        // Aperture (f-number)
        if let aperture = exif[kCGImagePropertyExifFNumber as String] as? Double {
            cameraInfo.aperture = aperture
        }

        // Shutter speed
        if let expTime = exif[kCGImagePropertyExifExposureTime as String] as? Double {
            cameraInfo.shutterSpeed = Self.formatShutterSpeed(expTime)
        }

        // ISO
        if let iso = exif[kCGImagePropertyExifISOSpeedRatings as String] as? [Int] {
            cameraInfo.iso = iso.first
        } else if let iso = exif[kCGImagePropertyExifISOSpeedRatings as String] as? Int {
            cameraInfo.iso = iso
        }

        // Flash
        if let flashBits = exif[kCGImagePropertyExifFlash as String] as? Int {
            cameraInfo.flash = Self.formatFlash(flashBits)
        }

        // Date taken
        if let dateStr = exif[kCGImagePropertyExifDateTimeOriginal as String] as? String {
            cameraInfo.dateTimeOriginal = Self.parseExifDate(dateStr)
        }

        metadata.cameraInfo = cameraInfo

        // Extract GPS data if present
        if let gpsDict = props[kCGImagePropertyGPSDictionary as String] as? [String: Any] {
            var gpsLocation = GPSLocation()

            if let lat = gpsDict[kCGImagePropertyGPSLatitude as String] as? Double {
                let latRef = gpsDict[kCGImagePropertyGPSLatitudeRef as String] as? String ?? "N"
                gpsLocation.latitude = latRef == "S" ? -lat : lat
            }

            if let lng = gpsDict[kCGImagePropertyGPSLongitude as String] as? Double {
                let lngRef = gpsDict[kCGImagePropertyGPSLongitudeRef as String] as? String ?? "E"
                gpsLocation.longitude = lngRef == "W" ? -lng : lng
            }

            if let alt = gpsDict[kCGImagePropertyGPSAltitude as String] as? Double {
                gpsLocation.altitude = alt
            }

            metadata.editableMetadata.location = gpsLocation
        }

        return metadata
    }

    // MARK: - Private EXIF formatting helpers

    private static func formatShutterSpeed(_ seconds: Double) -> String {
        if seconds >= 1.0 {
            return String(format: "%.1f\"", seconds)
        } else {
            let inverse = 1.0 / seconds
            return String(format: "1/%.0f", inverse)
        }
    }

    private static func formatFlash(_ bits: Int) -> String {
        // Bit 0: Flash fired (0=did not fire, 1=fired)
        let fired = (bits & 0x01) != 0
        let mode = (bits >> 3) & 0x03

        if !fired {
            return "Off"
        }

        switch mode {
        case 1: return "Auto"
        case 2: return "On (forced)"
        case 3: return "On (auto)"
        default: return "On"
        }
    }

    private static func parseExifDate(_ dateStr: String) -> Date? {
        // Format: "2023:12:25 14:30:45"
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
        return formatter.date(from: dateStr)
    }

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
    mutating func loadPreview() -> NSImage? {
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
