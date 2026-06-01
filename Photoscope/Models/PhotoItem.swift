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

    /// Load the full resolution image as a CIImage (preferred for RAW processing).
    ///
    /// For RAW files, this uses CIRAWFilter to get extended dynamic range (EDR) data
    /// in linear space, which is essential for proper highlight recovery and ISO adjustments.
    nonisolated func loadFullResolutionCIImage() -> CIImage? {
        return loadFullResolutionCIImageWithMode().image
    }

    /// Load the full resolution image as a CIImage and report decode mode.
    nonisolated func loadFullResolutionCIImageWithDecodeMode() -> (image: CIImage?, decodeMode: RawDecodeMode) {
        loadFullResolutionCIImageWithMode()
    }

    /// Load the full resolution image as a CIImage and report decode mode.
    nonisolated func loadFullResolutionCIImageWithMode() -> (image: CIImage?, decodeMode: RawDecodeMode) {
        if isRAW {
            // CIRAWFilter is the modern way to handle RAW files on macOS.
            // It provides access to the raw sensor data with full dynamic range.
            let options: [CIRAWFilterOption: Any] = [
                .ignoreImageOrientation: true
            ]

            if let filter = CIRAWFilter(imageURL: url, options: options) {
                // Return the linear output image for high-fidelity processing
                return (filter.outputImage, .rawFilter)
            }

            // Fallback to raw-capable CGImageSource decode before preview fallback.
            let rawDecode = loadFullResolutionRawCGImageWithMode()
            if let rawCG = rawDecode.image {
                return (CIImage(cgImage: rawCG), rawDecode.decodeMode)
            }
        }

        // Fallback for non-RAW or if CIRAWFilter fails: load via CGImage
        let fallback = loadFullResolutionWithMode()
        return (fallback.image.flatMap { CIImage(cgImage: $0) }, fallback.decodeMode)
    }

    /// Load the full resolution image (on-demand)
    nonisolated func loadFullResolution() -> CGImage? {
        return loadFullResolutionWithMode().image
    }

    /// Load the full resolution image (on-demand) and report decode mode.
    nonisolated func loadFullResolutionWithMode() -> (image: CGImage?, decodeMode: RawDecodeMode) {
        if isRAW {
            let rawDecode = loadFullResolutionRawCGImageWithMode()
            if let _ = rawDecode.image {
                return rawDecode
            }
        }

        return loadStandardImageWithMode(isRawCandidate: isRAW)
    }

    nonisolated private func loadStandardImageWithMode(isRawCandidate: Bool) -> (image: CGImage?, decodeMode: RawDecodeMode) {
        // CGImageSource handles most RAW formats natively on macOS
        // We ensure float support is enabled to preserve as much range as possible

        let opts: [CFString: Any] = [
            kCGImageSourceShouldCache: false,
            kCGImageSourceShouldAllowFloat: true
        ]

        if let src = CGImageSourceCreateWithURL(url as CFURL, opts as CFDictionary),
           let img = CGImageSourceCreateImageAtIndex(src, 0, opts as CFDictionary) {
            return (img, isRawCandidate ? .embeddedPreview : .nonRaw)
        }

        // Fallback: exiftool for unsupported RAW formats (e.g. some Panasonic RW2 variations
        // on older macOS versions). Note that this extracted preview is usually a JPEG
        // and will NOT support high-quality highlight recovery.
        if isRawCandidate, let preview = ExifToolBridge.extractPreview(from: url) {
            return (preview, .embeddedPreview)
        }

        return (nil, isRawCandidate ? .failed : .failed)
    }

    /// Load raw-capable CGImage decode and report mode.
    nonisolated private func loadFullResolutionRawCGImageWithMode() -> (image: CGImage?, decodeMode: RawDecodeMode) {
        let rawOptions: [CFString: Any] = [
            kCGImageSourceShouldCache: false,
            kCGImageSourceShouldAllowFloat: true,
            kCGImageSourceTypeIdentifierHint: "public.camera-raw-image" as CFString
        ]

        guard let src = CGImageSourceCreateWithURL(url as CFURL, rawOptions as CFDictionary),
              let img = CGImageSourceCreateImageAtIndex(src, 0, rawOptions as CFDictionary)
        else {
            if let preview = ExifToolBridge.extractPreview(from: url) {
                return (preview, .embeddedPreview)
            }
            return (nil, .failed)
        }

        return (img, .rawCGImage)
    }

    func loadImage() -> CGImage? {
        loadFullResolution()
    }

    /// Read the camera ISO speed from EXIF metadata with source tracking.
    /// Returns (iso: Int, source: String) or nil if not found.
    /// Sources: "ISOSpeedRatings", "RecommendedExposureIndex", "MakerNote", or nil if not found.
    nonisolated func readISOWithSource() -> (iso: Int, source: String)? {
        guard let src   = CGImageSourceCreateWithURL(url as CFURL, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [String: Any],
              let exif  = props[kCGImagePropertyExifDictionary as String] as? [String: Any]
        else {
            if let fallback = ExifToolBridge.extractFallbackMetadata(from: url) {
                if let iso = Self.parseInt(fallback["ISO"]) {
                    return (iso, "ExifTool-ISO")
                }
                if let iso = Self.parseInt(fallback["PhotographicSensitivity"]) {
                    return (iso, "ExifTool-PhotographicSensitivity")
                }
                if let iso = Self.parseInt(fallback["RecommendedExposureIndex"]) {
                    return (iso, "ExifTool-RecommendedExposureIndex")
                }
                if let iso = Self.parseInt(fallback["ExposureIndex"]) {
                    return (iso, "ExifTool-ExposureIndex")
                }
            }
            return nil
        }

        // 1. Try ISOSpeedRatings (primary source, most common)
        if let arr = exif[kCGImagePropertyExifISOSpeedRatings as String] as? [Int],
           let iso = arr.first {
            return (iso, "ISOSpeedRatings")
        }
        if let num = exif[kCGImagePropertyExifISOSpeedRatings as String] as? Int {
            return (num, "ISOSpeedRatings")
        }

        // 2. Try RecommendedExposureIndex (EXIF 2.3+, some manufacturers prefer this)
        if let rei = exif["RecommendedExposureIndex"] as? Int {
            return (rei, "RecommendedExposureIndex")
        }
        if let rei = exif[kCGImagePropertyExifExposureIndex as String] as? Int {
            return (rei, "ExifExposureIndex")
        }
        if let rei = exif["PhotographicSensitivity"] as? Int {
            return (rei, "PhotographicSensitivity")
        }
        if let rei = exif["ExposureIndex"] as? Int {
            return (rei, "ExposureIndex")
        }

        if let rei = exif[kCGImagePropertyExifExposureIndex as String] as? Double,
           rei > 0 && rei < Double(Int.max) {
            return (Int(rei.rounded()), "ExifExposureIndex")
        }
        if let rei = exif["PhotographicSensitivity"] as? Double,
           rei > 0 && rei < Double(Int.max) {
            return (Int(rei.rounded()), "PhotographicSensitivity")
        }
        if let rei = exif["ExposureIndex"] as? Double,
           rei > 0 && rei < Double(Int.max) {
            return (Int(rei.rounded()), "ExposureIndex")
        }

        // 3. Try Nikon-specific ISO (from maker notes via TIFF dictionary)
        if let tiffDict = props[kCGImagePropertyTIFFDictionary as String] as? [String: Any],
           let make = tiffDict[kCGImagePropertyTIFFMake as String] as? String,
           make.lowercased().contains("nikon") {
            // Nikon stores additional ISO info in maker notes
            if let makerNote = exif[kCGImagePropertyExifMakerNote as String] as? String {
                // Basic parser for Nikon ISO in maker notes (fallback)
                if let iso = extractNikonISO(from: makerNote) {
                    return (iso, "MakerNote:Nikon")
                }
            }
        }

        // 4. Try Canon-specific ISO
        if let tiffDict = props[kCGImagePropertyTIFFDictionary as String] as? [String: Any],
           let make = tiffDict[kCGImagePropertyTIFFMake as String] as? String,
           make.lowercased().contains("canon") {
            if let makerNote = exif[kCGImagePropertyExifMakerNote as String] as? String {
                if let iso = extractCanonISO(from: makerNote) {
                    return (iso, "MakerNote:Canon")
                }
            }
        }

        // As a final fallback, query exiftool when ImageIO did not expose ISO keys.
        if let fallback = ExifToolBridge.extractFallbackMetadata(from: url) {
            if let iso = Self.parseInt(fallback["ISO"]) {
                return (iso, "ExifTool-ISO")
            }
            if let iso = Self.parseInt(fallback["PhotographicSensitivity"]) {
                return (iso, "ExifTool-PhotographicSensitivity")
            }
            if let iso = Self.parseInt(fallback["RecommendedExposureIndex"]) {
                return (iso, "ExifTool-RecommendedExposureIndex")
            }
            if let iso = Self.parseInt(fallback["ExposureIndex"]) {
                return (iso, "ExifTool-ExposureIndex")
            }
        }

        return nil
    }

    /// Read the camera ISO speed from EXIF metadata, if present.
    /// For backward compatibility; use readISOWithSource() to get source information.
    nonisolated func readISO() -> Int? {
        readISOWithSource()?.iso
    }

    /// Load RAW-specific metadata (DNG tags, color matrices, etc.)
    /// Returns valid RAWMetadata struct even if no RAW data found (check .isValid)
    nonisolated func loadRAWMetadata() -> RAWMetadata {
        var rawMeta = RAWMetadata()

        if let src = CGImageSourceCreateWithURL(url as CFURL, nil),
           let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [String: Any] {

            if let dngDict = props[kCGImagePropertyDNGDictionary as String] as? [String: Any] {
                // Prefer native DNG fields when available
                if let whiteLevel = Self.parseInt(dngDict[kCGImagePropertyDNGWhiteLevel as String]) {
                    rawMeta.whiteLevel = whiteLevel
                }

                if let blackLevel = Self.parseInt(dngDict[kCGImagePropertyDNGBlackLevel as String]) {
                    rawMeta.blackLevel = blackLevel
                }
                if rawMeta.blackLevel == nil,
                   let blackLevels = dngDict[kCGImagePropertyDNGBlackLevel as String] as? [Any],
                   let first = blackLevels.first,
                   let value = Self.parseInt(first) {
                    rawMeta.blackLevel = value
                }

                if let model = dngDict[kCGImagePropertyDNGLocalizedCameraModel as String] as? String {
                    rawMeta.cameraModel = model
                } else if let model = dngDict["UniqueCameraModel"] as? String {
                    rawMeta.cameraModel = model
                } else if let model = dngDict["CameraModel"] as? String {
                    rawMeta.cameraModel = model
                }

                if rawMeta.uniqueID == nil,
                   let uniqueID = dngDict["UniqueID"] as? String {
                    rawMeta.uniqueID = uniqueID
                }
                if rawMeta.uniqueID == nil,
                   let uniqueID = dngDict["UniqueCameraModel"] as? String {
                    rawMeta.uniqueID = uniqueID
                }

                if let matrix = dngDict[kCGImagePropertyDNGColorMatrix1 as String] as? [Double] {
                    rawMeta.colorMatrix1 = matrix
                } else if let matrix = Self.parseDoubleArray(dngDict[kCGImagePropertyDNGColorMatrix1 as String]) {
                    rawMeta.colorMatrix1 = matrix
                }

                if let matrix = dngDict[kCGImagePropertyDNGColorMatrix2 as String] as? [Double] {
                    rawMeta.colorMatrix2 = matrix
                } else if let matrix = Self.parseDoubleArray(dngDict[kCGImagePropertyDNGColorMatrix2 as String]) {
                    rawMeta.colorMatrix2 = matrix
                }

                if let neutral = Self.parseDoubleArray(dngDict[kCGImagePropertyDNGAsShotNeutral as String]) {
                    rawMeta.asShotNeutral = neutral
                }
                if let whiteXY = Self.parseDoubleArray(dngDict[kCGImagePropertyDNGAsShotWhiteXY as String]) {
                    rawMeta.asShotWhiteXY = whiteXY
                }
            }

            // Try to get DNG-specific tags if present.
            // These are stored in the TIFF dictionary for many RAW files.
            if let tiffDict = props[kCGImagePropertyTIFFDictionary as String] as? [String: Any] {
                // DNG WhiteLevel (tag 65536)
                if let whiteLevel = Self.parseInt(tiffDict["WhiteLevel"]) {
                    rawMeta.whiteLevel = rawMeta.whiteLevel ?? whiteLevel
                }

                // DNG BlackLevel (tag 50714) - may be array or single value
                if let blackLevel = Self.parseInt(tiffDict["BlackLevel"]) {
                    rawMeta.blackLevel = rawMeta.blackLevel ?? blackLevel
                } else if let blackLevels = tiffDict["BlackLevel"] as? [Any],
                          let first = blackLevels.first,
                          let value = Self.parseInt(first) {
                    rawMeta.blackLevel = rawMeta.blackLevel ?? value
                }

                // Camera model for RAW files
                if let model = tiffDict[kCGImagePropertyTIFFModel as String] as? String {
                    rawMeta.cameraModel = rawMeta.cameraModel ?? model
                }
            }

            // Try to extract ColorMatrix1 and ColorMatrix2 from EXIF or DNG tags
            // These are typically in the main EXIF dictionary for DNG
            if let exif = props[kCGImagePropertyExifDictionary as String] as? [String: Any] {
                // ColorMatrix1 and ColorMatrix2 are usually in maker note or DNG tags
                // For DNG files, they may be in the EXIF dictionary.
                if rawMeta.colorMatrix1 == nil {
                    if let matrix = exif["ColorMatrix1"] as? [Double] {
                        rawMeta.colorMatrix1 = matrix
                    } else if let matrix = Self.parseDoubleArray(exif["ColorMatrix1"]) {
                        rawMeta.colorMatrix1 = matrix
                    }
                }

                if rawMeta.colorMatrix2 == nil {
                    if let matrix = exif["ColorMatrix2"] as? [Double] {
                        rawMeta.colorMatrix2 = matrix
                    } else if let matrix = Self.parseDoubleArray(exif["ColorMatrix2"]) {
                        rawMeta.colorMatrix2 = matrix
                    }
                }

                if rawMeta.asShotNeutral == nil {
                    rawMeta.asShotNeutral = Self.parseDoubleArray(exif[kCGImagePropertyDNGAsShotNeutral as String])
                }
                if rawMeta.asShotWhiteXY == nil {
                    rawMeta.asShotWhiteXY = Self.parseDoubleArray(exif[kCGImagePropertyDNGAsShotWhiteXY as String])
                }
            }
        }

        if let rw2Meta = ExifToolBridge.extractRawMetadata(from: url) {
            rawMeta.mergeIfMissing(from: rw2Meta)
        }

        return rawMeta
    }

    /// Load complete EXIF metadata from image file
    func loadFullEXIF() -> EXIFMetadata {
        var metadata = EXIFMetadata()
        let fallback = ExifToolBridge.extractFallbackMetadata(from: url)
        metadata.rawMetadata = loadRAWMetadata()

        if let fallback = fallback {
            // Use fallback first where ImageIO is incomplete (common for some RW2 variants).
            metadata.cameraInfo.make = Self.parseString(fallback["Make"])
            metadata.cameraInfo.model = Self.parseString(fallback["Model"])
            metadata.cameraInfo.lensModel = Self.parseString(fallback["LensModel"])
                ?? Self.parseString(fallback["Lens"])
            metadata.cameraInfo.focalLength = Self.parseDouble(fallback["FocalLength"])
            metadata.cameraInfo.aperture = Self.parseDouble(fallback["FNumber"])
            metadata.cameraInfo.iso = Self.parseInt(fallback["ISO"])
                ?? Self.parseInt(fallback["PhotographicSensitivity"])
                ?? Self.parseInt(fallback["RecommendedExposureIndex"])
                ?? Self.parseInt(fallback["ExposureIndex"])
            metadata.cameraInfo.shutterSpeed = Self.parseDouble(fallback["ExposureTime"]).map { Self.formatShutterSpeed($0) }
            metadata.cameraInfo.whiteBalanceMode = Self.parseString(fallback["WhiteBalanceMode"])
                ?? Self.parseString(fallback["WhiteBalance"])
            metadata.cameraInfo.whiteBalanceTemperature = Self.parseDouble(fallback["WhiteBalanceTemperature"])
            metadata.cameraInfo.whiteBalanceTint = Self.parseDouble(fallback["WhiteBalanceTint"])
        }

        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [String: Any]
        else {
            if metadata.cameraInfo.whiteBalanceTemperature == nil {
                metadata.cameraInfo.whiteBalanceTemperature = Self.extractWhiteBalanceTemperature(
                    from: [:],
                    dng: rawWBDictionary(from: metadata.rawMetadata)
                )
            }
            if metadata.cameraInfo.whiteBalanceTint == nil {
                metadata.cameraInfo.whiteBalanceTint = Self.extractWhiteBalanceTint(
                    from: [:],
                    dng: rawWBDictionary(from: metadata.rawMetadata)
                )
            }
            metadata.lastModified = Date()
            return metadata
        }

        // Extract EXIF dictionary
        guard let exif = props[kCGImagePropertyExifDictionary as String] as? [String: Any] else {
            metadata.cameraInfo.whiteBalanceTemperature =
                Self.extractWhiteBalanceTemperature(
                    from: [:],
                    dng: rawWBDictionary(from: metadata.rawMetadata)
                )
            metadata.cameraInfo.whiteBalanceTint =
                Self.extractWhiteBalanceTint(
                    from: [:],
                    dng: rawWBDictionary(from: metadata.rawMetadata)
                )
            metadata.lastModified = Date()
            return metadata
        }

        // Camera info
        var cameraInfo = metadata.cameraInfo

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

        // Extended lens information
        if let tiffDict = props[kCGImagePropertyTIFFDictionary as String] as? [String: Any] {
            extractLensDataFromExif(exif, tiffDict, into: &cameraInfo)
        }

        // Shutter speed
        if let expTime = exif[kCGImagePropertyExifExposureTime as String] as? Double {
            cameraInfo.shutterSpeed = Self.formatShutterSpeed(expTime)
        }

        // ISO (use enhanced fallback chain: ISOSpeedRatings → RecommendedExposureIndex → MakerNote)
        if let (iso, _) = readISOWithSource() {
            cameraInfo.iso = iso
        }

        cameraInfo.whiteBalanceMode = Self.extractWhiteBalanceMode(from: exif)
        if cameraInfo.whiteBalanceTemperature == nil {
            cameraInfo.whiteBalanceTemperature = Self.extractWhiteBalanceTemperature(
                from: exif,
                dng: props[kCGImagePropertyDNGDictionary as String] as? [String: Any]
                    ?? rawWBDictionary(from: metadata.rawMetadata)
            )
        }
        if cameraInfo.whiteBalanceTint == nil {
            cameraInfo.whiteBalanceTint = Self.extractWhiteBalanceTint(
                from: exif,
                dng: props[kCGImagePropertyDNGDictionary as String] as? [String: Any]
                    ?? rawWBDictionary(from: metadata.rawMetadata)
            )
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

        // Some RAW variants (notably older RW2 paths) can expose only partial EXIF fields in ImageIO.
        if let fallback = fallback {
            if metadata.cameraInfo.whiteBalanceMode == nil {
                metadata.cameraInfo.whiteBalanceMode =
                    Self.parseString(fallback["WhiteBalanceMode"])
                    ?? Self.parseString(fallback["WhiteBalance"])
            }
            if metadata.cameraInfo.whiteBalanceTemperature == nil {
                metadata.cameraInfo.whiteBalanceTemperature = Self.parseDouble(fallback["WhiteBalanceTemperature"])
            }
            if metadata.cameraInfo.whiteBalanceTint == nil {
                metadata.cameraInfo.whiteBalanceTint = Self.parseDouble(fallback["WhiteBalanceTint"])
            }
            if metadata.cameraInfo.iso == nil {
                metadata.cameraInfo.iso = Self.parseInt(fallback["ISO"])
                    ?? Self.parseInt(fallback["PhotographicSensitivity"])
                    ?? Self.parseInt(fallback["RecommendedExposureIndex"])
                    ?? Self.parseInt(fallback["ExposureIndex"])
            }
        }

        // Extract RAW-specific metadata (DNG tags, color matrices, etc.)
        // Re-read once to ensure up-to-date metadata for all branches.
        if metadata.rawMetadata.isValid == false {
            metadata.rawMetadata = loadRAWMetadata()
        }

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

        metadata.lastModified = Date()
        return metadata
    }

    // MARK: - Internal Metadata Helpers

    /// Build a minimal DNG-style dictionary for WB fallback extraction.
    nonisolated private func rawWBDictionary(from rawMetadata: RAWMetadata) -> [String: Any]? {
        var dng: [String: Any] = [:]
        if let neutral = rawMetadata.asShotNeutral { dng["AsShotNeutral"] = neutral }
        if let whiteXY = rawMetadata.asShotWhiteXY { dng["AsShotWhiteXY"] = whiteXY }
        return dng.isEmpty ? nil : dng
    }

    // MARK: - Lens Data Extraction Helpers

    /// Extract extended lens information from EXIF data
    ///
    /// Extracts lens manufacturer, serial number, aperture range, focal length range,
    /// and other lens-specific metadata from standard EXIF fields.
    ///
    /// - Parameters:
    ///   - exif: EXIF dictionary from CGImageSource
    ///   - tiffDict: TIFF dictionary containing camera maker/model
    ///   - cameraInfo: CameraInfo struct to populate with lens data (inout)
    nonisolated private func extractLensDataFromExif(_ exif: [String: Any], _ tiffDict: [String: Any], into cameraInfo: inout CameraInfo) {
        // Lens manufacturer (tag 42035 / 0xA434)
        if let lensMake = exif["LensMake"] as? String {
            cameraInfo.lensMake = lensMake.isEmpty ? nil : lensMake
        }

        // Maximum aperture (APEX value, tag 37381 / 0x9205)
        if let maxApertureValue = exif[kCGImagePropertyExifMaxApertureValue as String] as? Double {
            // MaxAperture is stored as APEX value: aperture = 2^(maxApertureValue/2)
            let fNumber = pow(2.0, maxApertureValue / 2.0)
            cameraInfo.maxAperture = fNumber
        }

        // Focal length in 35mm format (tag 41989 / 0xA405)
        if let focalLength35mm = exif["FocalLengthIn35mmFilm"] as? Double {
            cameraInfo.lensModel35mm = String(format: "%.0f mm (35mm eq.)", focalLength35mm)
        }

        // LensInfo array (tag 42034 / 0xA432): [min focal length, max focal length, min f-number, max f-number]
        // This is represented as an array of rational values
        if let lensInfo = exif["LensInfo"] as? [Any], lensInfo.count >= 4 {
            // Extract min focal length
            if let minFocal = lensInfo[0] as? Double, minFocal > 0 {
                cameraInfo.focalLengthMin = minFocal
            } else if let minFocal = lensInfo[0] as? NSNumber {
                let value = minFocal.doubleValue
                if value > 0 {
                    cameraInfo.focalLengthMin = value
                }
            }

            // Extract max focal length
            if let maxFocal = lensInfo[1] as? Double, maxFocal > 0 {
                cameraInfo.focalLengthMax = maxFocal
            } else if let maxFocal = lensInfo[1] as? NSNumber {
                let value = maxFocal.doubleValue
                if value > 0 {
                    cameraInfo.focalLengthMax = value
                }
            }

            // Extract min aperture (f-number)
            if let minAperture = lensInfo[2] as? Double, minAperture > 0 {
                cameraInfo.minAperture = minAperture
            } else if let minAperture = lensInfo[2] as? NSNumber {
                let value = minAperture.doubleValue
                if value > 0 {
                    cameraInfo.minAperture = value
                }
            }

            // Extract max aperture (f-number)
            if let maxAperture = lensInfo[3] as? Double, maxAperture > 0 {
                cameraInfo.maxAperture = maxAperture
            } else if let maxAperture = lensInfo[3] as? NSNumber {
                let value = maxAperture.doubleValue
                if value > 0 {
                    cameraInfo.maxAperture = value
                }
            }
        }

        // Normalize lens model string if available
        if let lensModel = cameraInfo.lensModel {
            cameraInfo.lensModel = normalizeLensModel(lensModel)
        }

        // Optional: Generate full lens info description
        if cameraInfo.lensModel != nil || cameraInfo.lensMake != nil {
            var lensDescription = ""
            if let make = cameraInfo.lensMake {
                lensDescription = make
            }
            if let model = cameraInfo.lensModel {
                if !lensDescription.isEmpty {
                    lensDescription += " " + model
                } else {
                    lensDescription = model
                }
            }
            if !lensDescription.isEmpty {
                cameraInfo.lensInfo = lensDescription
            }
        }
    }

    /// Normalize lens model string for consistent display
    ///
    /// Removes redundant manufacturer prefixes, standardizes formatting (f/ → ƒ/),
    /// and handles common variations.
    ///
    /// - Parameter raw: Raw lens model string from EXIF
    /// - Returns: Normalized lens model string
    nonisolated private func normalizeLensModel(_ raw: String) -> String {
        var normalized = raw

        // Remove redundant "Canon" prefix from Canon EF/RF lenses if already in description
        if normalized.hasPrefix("Canon EF ") {
            // Only remove if camera is Canon and this is clearly a Canon lens
            normalized = String(normalized.dropFirst(7)).trimmingCharacters(in: .whitespaces)
        }

        // Replace "f/" with "ƒ/" for professional appearance
        normalized = normalized.replacingOccurrences(of: "f/", with: "ƒ/")

        // Clean up extra whitespace
        normalized = normalized.trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: "  ", with: " ")

        return normalized
    }

    // MARK: - ISO Source Extraction Helpers

    /// Attempt to extract ISO from Nikon maker notes (binary format parsing)
    ///
    /// Nikon maker notes have a complex structure that varies by camera/firmware.
    /// This implementation targets common Nikon DSLR/mirrorless patterns:
    /// - Standard D-series offset: ~0x8A (138) for ISO Sensitivity
    /// - Z-series offset: ~0x6E (110) for ISO value
    ///
    /// The makerNote parameter is a raw binary string (often hex-encoded from EXIF).
    /// We attempt several common byte patterns and offsets.
    ///
    /// - Parameter makerNote: Raw maker note data as String (may be binary or hex)
    /// - Returns: ISO speed value if detected, nil otherwise
    nonisolated private func extractNikonISO(from makerNote: String) -> Int? {
        guard !makerNote.isEmpty else { return nil }

        // Convert string to data if it's a hex string
        var data = makerNote.data(using: .utf8) ?? Data()

        // If the string is already hex-encoded, try to decode it
        if makerNote.count % 2 == 0 {
            let hexPattern = try? NSRegularExpression(pattern: "[0-9a-fA-F]{2}", options: [])
            let range = NSRange(makerNote.startIndex..<makerNote.endIndex, in: makerNote)
            if let matches = hexPattern?.matches(in: makerNote, range: range), matches.count == makerNote.count / 2 {
                // Looks like hex, try to decode
                var decodedBytes = [UInt8]()
                for i in stride(from: 0, to: makerNote.count, by: 2) {
                    let startIndex = makerNote.index(makerNote.startIndex, offsetBy: i)
                    let endIndex = makerNote.index(startIndex, offsetBy: 2)
                    if let byte = UInt8(String(makerNote[startIndex..<endIndex]), radix: 16) {
                        decodedBytes.append(byte)
                    }
                }
                data = Data(decodedBytes)
            }
        }

        guard data.count > 10 else { return nil }

        // Try common Nikon ISO value patterns
        // Pattern 1: ISO value at little-endian offset (common D-series pattern)
        let commonOffsets = [0x8A, 0x6E, 0x9C, 0xAA]  // D3x00/D5x00, Z series, D7x00, D8x0

        for offset in commonOffsets {
            if offset + 1 < data.count {
                // Try little-endian 16-bit integer
                let low = Int(data[offset])
                let high = Int(data[offset + 1])
                let isoValue = low | (high << 8)

                // Sanity check: ISO should be in reasonable range (50-409600)
                if isoValue >= 50 && isoValue <= 409600 {
                    return isoValue
                }
            }
        }

        // Pattern 2: Look for IFD-style tag markers (byte pairs in sequence)
        // Nikon IFD entries have specific format; look for ISO-like values (100, 200, 400, 800, etc.)
        let commonISOValues = Set([50, 100, 125, 160, 200, 250, 320, 400, 500, 640,
                                   800, 1000, 1250, 1600, 2000, 2500, 3200, 4000, 5000, 6400,
                                   8000, 10000, 12800, 16000, 20000, 25600, 32000, 40000, 51200,
                                   64000, 102400, 204800, 409600])

        // Scan for ISO-like values at little-endian boundaries
        for i in 0..<(data.count - 1) {
            let low = Int(data[i])
            let high = Int(data[i + 1])
            let isoValue = low | (high << 8)

            if commonISOValues.contains(isoValue) {
                // Additional check: if this looks like a real ISO, it's likely valid
                // (simple heuristic - may have false positives but reduces spurious matches)
                return isoValue
            }
        }

        return nil
    }

    /// Attempt to extract ISO from Canon maker notes (binary format parsing)
    ///
    /// Canon maker notes have a different structure than Nikon.
    /// Camera Settings entry contains the ISO value, typically stored as:
    /// - Offset varies by camera model
    /// - Often at 0x10 (16) or 0x1E (30) within Camera Settings block
    /// - Value is typically a little-endian 16-bit or 8-bit integer
    ///
    /// Canon also uses "ISOSpeed" field in maker notes which is more reliable.
    /// This implementation attempts both direct extraction and pattern matching.
    ///
    /// - Parameter makerNote: Raw maker note data as String
    /// - Returns: ISO speed value if detected, nil otherwise
    nonisolated private func extractCanonISO(from makerNote: String) -> Int? {
        guard !makerNote.isEmpty else { return nil }

        // Convert string to data
        var data = makerNote.data(using: .utf8) ?? Data()

        // Try hex decoding if applicable
        if makerNote.count % 2 == 0 {
            let hexPattern = try? NSRegularExpression(pattern: "[0-9a-fA-F]{2}", options: [])
            let range = NSRange(makerNote.startIndex..<makerNote.endIndex, in: makerNote)
            if let matches = hexPattern?.matches(in: makerNote, range: range), matches.count == makerNote.count / 2 {
                var decodedBytes = [UInt8]()
                for i in stride(from: 0, to: makerNote.count, by: 2) {
                    let startIndex = makerNote.index(makerNote.startIndex, offsetBy: i)
                    let endIndex = makerNote.index(startIndex, offsetBy: 2)
                    if let byte = UInt8(String(makerNote[startIndex..<endIndex]), radix: 16) {
                        decodedBytes.append(byte)
                    }
                }
                data = Data(decodedBytes)
            }
        }

        guard data.count > 10 else { return nil }

        // Canon ISO speed values are typically:
        // 0x00=Auto, 0x14=100, 0x15=125, 0x16=160, 0x17=200, 0x18=250, 0x19=320, 0x1A=400, etc.
        // (index-based enumeration where 0x14 = 100 ISO)
        let canonISOEnumToValue: [Int: Int] = [
            0x00: 0,      // Auto
            0x14: 100,    // Index 20 = 100 ISO
            0x15: 125,
            0x16: 160,
            0x17: 200,
            0x18: 250,
            0x19: 320,
            0x1A: 400,
            0x1B: 500,
            0x1C: 640,
            0x1D: 800,
            0x1E: 1000,
            0x1F: 1250,
            0x20: 1600,
            0x21: 2000,
            0x22: 2500,
            0x23: 3200,
            0x24: 4000,
            0x25: 5000,
            0x26: 6400,
            0x27: 8000,
            0x28: 10000,
            0x29: 12800,
            0x2A: 16000,
            0x2B: 20000,
            0x2C: 25600,
            0x2D: 32000,
            0x2E: 40000,
            0x2F: 51200,
            0x30: 64000,
            0x31: 102400,
        ]

        // Common Canon ISO field offsets in maker notes
        let canonOffsets = [0x10, 0x1E, 0x2E, 0x38]

        // Try known offsets first
        for offset in canonOffsets {
            if offset < data.count {
                let byteValue = Int(data[offset])
                if let isoValue = canonISOEnumToValue[byteValue], isoValue > 0 {
                    return isoValue
                }
            }
        }

        // Pattern: look for known ISO enum values across the maker note
        for i in 0..<data.count {
            let byteValue = Int(data[i])
            if let isoValue = canonISOEnumToValue[byteValue], isoValue > 0 {
                // Return first valid match (may have false positives but typically accurate)
                return isoValue
            }
        }

        return nil
    }

    // MARK: - Private EXIF formatting helpers

    nonisolated private static func parseInt(_ value: Any?) -> Int? {
        switch value {
        case let intValue as Int:
            return intValue
        case let num as NSNumber:
            return num.intValue
        case let doubleValue as Double:
            return Int(doubleValue.rounded())
        case let floatValue as Float:
            return Int(floatValue.rounded())
        case let stringValue as String:
            let trimmed = stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { return nil }
            if let intValue = Int(trimmed) { return intValue }
            if trimmed.lowercased().hasPrefix("0x"), let value = Int(trimmed.dropFirst(2), radix: 16) {
                return value
            }
            if let doubleValue = Double(trimmed) { return Int(doubleValue.rounded()) }
            return nil
        case let array as [Any]:
            return parseInt(array.first)
        case let list as NSArray:
            return parseInt(list.firstObject)
        default:
            return nil
        }
    }

    nonisolated private static func parseDouble(_ value: Any?) -> Double? {
        switch value {
        case let value as Double:
            return value.isFinite ? value : nil
        case let value as Float:
            let dbl = Double(value)
            return dbl.isFinite ? dbl : nil
        case let value as Int:
            return Double(value)
        case let value as NSNumber:
            return value.doubleValue
        case let value as String:
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { return nil }
            if let dbl = Double(trimmed) {
                return dbl.isFinite ? dbl : nil
            }
            return nil
        case let value as [Any]:
            return parseDouble(value.first)
        case let value as NSArray:
            return parseDouble(value.firstObject)
        default:
            return nil
        }
    }

    nonisolated private static func parseString(_ value: Any?) -> String? {
        if let str = value as? String {
            let trimmed = str.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        return nil
    }

    nonisolated private static func parseDoubleArray(_ value: Any?) -> [Double]? {
        switch value {
        case let direct as [Double]:
            return direct.filter(\.isFinite)
        case let array as [NSNumber]:
            return array.map { $0.doubleValue }.filter { $0.isFinite }
        case let array as [Any]:
            let parsed = array.compactMap { parseDouble($0) }
            return parsed.isEmpty ? nil : parsed
        case let array as NSArray:
            let parsed = array.compactMap { parseDouble($0) }
            return parsed.isEmpty ? nil : parsed
        case let stringValue as String:
            let separators = CharacterSet(charactersIn: ", ;/")
            let tokens = stringValue
                .replacingOccurrences(of: "\n", with: " ")
                .components(separatedBy: separators)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            let parsed = tokens.compactMap { parseDouble($0) }
            return parsed.isEmpty ? nil : parsed
        case let data as Data:
            if let stringValue = String(data: data, encoding: .utf8) {
                return parseDoubleArray(stringValue)
            }
            return nil
        default:
            return nil
        }
    }

    nonisolated private static func extractWhiteBalanceMode(from exif: [String: Any]) -> String? {
        let candidateKeys = [
            kCGImagePropertyExifWhiteBalance as String,
            "WhiteBalance",
            "WhiteBalanceMode",
            "WhiteBalanceMode_1",
            "WBMode"
        ]

        for key in candidateKeys {
            guard let value = exif[key] else { continue }
            if let intValue = parseInt(value) {
                switch intValue {
                case 0:
                    return "Auto"
                case 1:
                    return "Manual"
                case 2:
                    return "Unknown-2"
                default:
                    return "Mode \(intValue)"
                }
            }
            if let str = value as? String {
                let trimmed = str.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty { return trimmed }
            }
        }

        return nil
    }

    nonisolated private static func extractWhiteBalanceTemperature(from exif: [String: Any], dng: [String: Any]?) -> Double? {
        let explicitKeys = [
            "WhiteBalanceTemperature",
            "ColorTemperature",
            "Kelvin"
        ]

        for key in explicitKeys {
            if let dbl = parseDouble(exif[key]) {
                if dbl > 800 && dbl < 25000 { return dbl }
            }
        }

        if let dngWhiteXY = dng.flatMap({ parseDoubleArray($0["AsShotWhiteXY"] ) }),
           dngWhiteXY.count >= 2 {
            return whitePointToTemperature(x: dngWhiteXY[0], y: dngWhiteXY[1])
        }

        if let cameraModel = exif[kCGImagePropertyTIFFModel as String] as? String,
           cameraModel.lowercased().contains("panasonic") {
            // Most Panasonic cameras expose practical defaults around 4500–6500 depending profile.
            return 5000
        }

        return nil
    }

    nonisolated private static func extractWhiteBalanceTint(from exif: [String: Any], dng: [String: Any]?) -> Double? {
        let explicitKeys = [
            "WhiteBalanceTint",
            "WhiteBalanceBias",
            "WhiteBalanceBracketing",
            "Tint",
            "GreenMagenta"
        ]

        for key in explicitKeys {
            if let dbl = parseDouble(exif[key]) {
                return max(-150, min(150, dbl))
            }
        }

        if let neutral = dng.flatMap({ parseDoubleArray($0["AsShotNeutral"]) }), neutral.count >= 3 {
            let whiteGain = neutral[1]
            guard whiteGain > 0 else { return nil }

            let redGain = neutral[0] / whiteGain
            let blueGain = neutral[2] / whiteGain
            let redShift = (1.0 - redGain)
            let blueShift = (blueGain - 1.0)
            let tint = (blueShift - redShift) * 120.0
            return max(-150, min(150, tint))
        }

        return nil
    }

    nonisolated private static func whitePointToTemperature(x: Double, y: Double) -> Double? {
        guard x >= 0.0, y >= 0.0, y < 1.0 else { return nil }

        let denominator = (0.1858 - y)
        guard abs(denominator) > 0.0001 else { return nil }
        let n = (x - 0.3320) / denominator
        let n2 = n * n
        let n3 = n2 * n
        let cct = 449.0 * n3 + 3525.0 * n2 + 6823.3 * n + 5520.33
        let clamped = max(1000.0, min(25000.0, cct))
        return clamped
    }

    nonisolated private static func formatShutterSpeed(_ seconds: Double) -> String {
        if seconds >= 1.0 {
            return String(format: "%.1f\"", seconds)
        } else {
            let inverse = 1.0 / seconds
            return String(format: "1/%.0f", inverse)
        }
    }

    nonisolated private static func formatFlash(_ bits: Int) -> String {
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

    nonisolated private static func parseExifDate(_ dateStr: String) -> Date? {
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
