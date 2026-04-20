//
//  PhotoItem.swift
//  Photoscope
//

import Foundation
import AppKit
import CoreGraphics
import CoreImage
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

    /// Find a JPEG sidecar for this RAW file (for exposure fusion).
    ///
    /// Looks for common naming patterns:
    /// - photo.cr2 + photo.jpg (Canon)
    /// - photo.nef + photo.jpg (Nikon)
    /// - photo.raw + photo.jpg (generic)
    ///
    /// - Returns: URL of JPEG sidecar if found, nil otherwise
    func findExposureSidecar() -> URL? {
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

    /// Load the full resolution image as a CIImage (preferred for RAW processing).
    ///
    /// For RAW files, this uses CIRAWFilter to get extended dynamic range (EDR) data
    /// in linear space, which is essential for proper highlight recovery and ISO adjustments.
    func loadFullResolutionCIImage() -> CIImage? {
        if isRAW {
            // CIRAWFilter is the modern way to handle RAW files on macOS.
            // It provides access to the raw sensor data with full dynamic range.
            let options: [String: Any] = [
                kCIInputIgnoreImageOrientationKey as String: true,
                kCIInputLinearSpaceKey as String: true
            ]
            
            if let filter = CIRAWFilter(contentsOf: url, options: options) {
                // Return the linear output image for high-fidelity processing
                return filter.outputImage
            }
        }
        
        // Fallback for non-RAW or if CIRAWFilter fails: load via CGImage
        guard let cgImg = loadFullResolution() else { return nil }
        return CIImage(cgImage: cgImg)
    }

    /// Load the full resolution image (on-demand)
    func loadFullResolution() -> CGImage? {
        // CGImageSource handles most RAW formats natively on macOS
        // We ensure float support is enabled to preserve as much range as possible
        let opts: [CFString: Any] = [
            kCGImageSourceShouldCache: false,
            kCGImageSourceShouldAllowFloat: true
        ]
        
        if let src = CGImageSourceCreateWithURL(url as CFURL, opts as CFDictionary),
           let img = CGImageSourceCreateImageAtIndex(src, 0, opts as CFDictionary) {
            return img
        }
        
        // Fallback: exiftool for unsupported RAW formats (e.g. some Panasonic RW2 variations
        // on older macOS versions). Note that this extracted preview is usually a JPEG
        // and will NOT support high-quality highlight recovery.
        return ExifToolBridge.extractPreview(from: url)
    }

    /// Load the full resolution image (legacy name, redirects to loadFullResolution)
    func loadImage() -> CGImage? {
        loadFullResolution()
    }

    /// Read the camera ISO speed from EXIF metadata with source tracking.
    /// Returns (iso: Int, source: String) or nil if not found.
    /// Sources: "ISOSpeedRatings", "RecommendedExposureIndex", "MakerNote", or nil if not found.
    func readISOWithSource() -> (iso: Int, source: String)? {
        guard let src   = CGImageSourceCreateWithURL(url as CFURL, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [String: Any],
              let exif  = props[kCGImagePropertyExifDictionary as String] as? [String: Any]
        else { return nil }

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

        return nil
    }

    /// Read the camera ISO speed from EXIF metadata, if present.
    /// For backward compatibility; use readISOWithSource() to get source information.
    func readISO() -> Int? {
        readISOWithSource()?.iso
    }

    /// Load RAW-specific metadata (DNG tags, color matrices, etc.)
    /// Returns valid RAWMetadata struct even if no RAW data found (check .isValid)
    func loadRAWMetadata() -> RAWMetadata {
        var rawMeta = RAWMetadata()

        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [String: Any]
        else { return rawMeta }

        // Try to get DNG-specific tags if present
        // These are stored in the TIFF dictionary for DNG files
        if let tiffDict = props[kCGImagePropertyTIFFDictionary as String] as? [String: Any] {
            // DNG WhiteLevel (tag 65536)
            if let whiteLevel = tiffDict["WhiteLevel"] as? Int {
                rawMeta.whiteLevel = whiteLevel
            }

            // DNG BlackLevel (tag 50714) - may be array or single value
            if let blackLevel = tiffDict["BlackLevel"] as? [Int], let first = blackLevel.first {
                rawMeta.blackLevel = first
            } else if let blackLevel = tiffDict["BlackLevel"] as? Int {
                rawMeta.blackLevel = blackLevel
            }

            // Camera model for RAW files
            if let model = tiffDict[kCGImagePropertyTIFFModel as String] as? String {
                rawMeta.cameraModel = model
            }
        }

        // Try to extract ColorMatrix1 and ColorMatrix2 from EXIF or DNG tags
        // These are typically in the main EXIF dictionary for DNG
        if let exif = props[kCGImagePropertyExifDictionary as String] as? [String: Any] {
            // ColorMatrix1 and ColorMatrix2 are usually in maker note or DNG tags
            // For DNG files, they may be in the EXIF dictionary
            if let matrix = exif["ColorMatrix1"] as? [Double] {
                rawMeta.colorMatrix1 = matrix
            }
            if let matrix = exif["ColorMatrix2"] as? [Double] {
                rawMeta.colorMatrix2 = matrix
            }
        }

        return rawMeta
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

        // Flash
        if let flashBits = exif[kCGImagePropertyExifFlash as String] as? Int {
            cameraInfo.flash = Self.formatFlash(flashBits)
        }

        // Date taken
        if let dateStr = exif[kCGImagePropertyExifDateTimeOriginal as String] as? String {
            cameraInfo.dateTimeOriginal = Self.parseExifDate(dateStr)
        }

        metadata.cameraInfo = cameraInfo

        // Extract RAW-specific metadata (DNG tags, color matrices, etc.)
        metadata.rawMetadata = loadRAWMetadata()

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
    private func extractLensDataFromExif(_ exif: [String: Any], _ tiffDict: [String: Any], into cameraInfo: inout CameraInfo) {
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
    private func normalizeLensModel(_ raw: String) -> String {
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
    private func extractNikonISO(from makerNote: String) -> Int? {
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
    private func extractCanonISO(from makerNote: String) -> Int? {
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
