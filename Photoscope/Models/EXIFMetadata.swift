//
//  EXIFMetadata.swift
//  Photoscope
//

import Foundation
import ImageIO

/// Camera capture information extracted from EXIF (read-only, not editable)
struct CameraInfo: Codable, Equatable {
    var make: String?                  // e.g., "Canon", "Nikon", "Sony"
    var model: String?                 // e.g., "Canon EOS R5", "Nikon Z9"
    var lensModel: String?             // e.g., "RF 24-105mm F4L IS USM"
    var focalLength: Double?           // in mm, e.g., 50.0
    var aperture: Double?              // f-number, e.g., 2.8
    var shutterSpeed: String?          // e.g., "1/125", "4\"", "0.008\""
    var iso: Int?
    /// White balance rendering mode from EXIF (eg. "Auto", "Manual").
    var whiteBalanceMode: String?
    /// As-shot white balance temperature, when available (typically Kelvin).
    var whiteBalanceTemperature: Double?
    /// As-shot tint offset (green-magenta), when available.
    var whiteBalanceTint: Double?
    var flash: String?                 // e.g., "Off", "On", "Auto"
    var dateTimeOriginal: Date?        // When photo was taken
    var exposureBias: Double?          // EV value

    // MARK: - Extended Lens Information
    var lensMake: String?              // e.g., "Canon", "Sigma", "Tamron"
    var lensSerialNumber: String?      // Lens-specific identifier (rare in EXIF)
    var maxAperture: Double?           // Widest aperture (f-number), e.g., 1.4, 2.8
    var minAperture: Double?           // Smallest aperture (f-number), e.g., 22, 32
    var focalLengthMin: Double?        // Minimum focal length (for zoom lenses), in mm
    var focalLengthMax: Double?        // Maximum focal length (for zoom lenses), in mm
    var lensModel35mm: String?         // 35mm equivalent lens name for display
    var lensInfo: String?              // Parsed full lens description

    // MARK: - Computed Properties

    /// Check if any lens information is available
    var hasLensInfo: Bool {
        return lensModel != nil || lensMake != nil || maxAperture != nil ||
               minAperture != nil || focalLengthMin != nil || focalLengthMax != nil ||
               lensModel35mm != nil || lensInfo != nil
    }
}

/// GPS location information
struct GPSLocation: Codable, Equatable {
    var latitude: Double?
    var longitude: Double?
    var altitude: Double?              // in meters
    var accuracy: Double?              // in meters
}

/// User-editable metadata fields
struct EditableMetadata: Codable, Equatable {
    var title: String = ""
    var description: String = ""
    var artist: String = ""            // Creator/photographer name
    var copyright: String = ""
    var keywords: [String] = []
    var location: GPSLocation = GPSLocation()  // Manual GPS entry
    var customFields: [String: String] = [:]   // For extensibility
}

/// Detected face from ML pipeline (runtime only)
struct DetectedFace: Codable, Equatable, Identifiable {
    let id: UUID
    var boundingBox: CGRect             // Normalized coordinates (0-1)
    var confidence: Float              // 0.0-1.0
    var userLabel: String = ""         // User can label: "John", "Sarah", etc.
    var detectionDate: Date = Date()

    nonisolated init(boundingBox: CGRect, confidence: Float, userLabel: String = "") {
        self.id = UUID()
        self.boundingBox = boundingBox
        self.confidence = confidence
        self.userLabel = userLabel
        self.detectionDate = Date()
    }
}

/// Detected place/scene from ML pipeline (runtime only)
struct DetectedPlace: Codable, Equatable, Identifiable {
    let id: UUID
    var sceneType: String             // e.g., "Outdoor", "Beach", "Mountain", "Urban", "Indoor"
    var confidence: Float             // 0.0-1.0
    var detectionDate: Date = Date()

    nonisolated init(sceneType: String, confidence: Float) {
        self.id = UUID()
        self.sceneType = sceneType
        self.confidence = confidence
        self.detectionDate = Date()
    }
}

/// Complete EXIF metadata: read-only capture info + editable user metadata
struct EXIFMetadata: Codable, Equatable {
    // Captured from image file (read-only)
    var cameraInfo: CameraInfo = CameraInfo()

    // RAW-specific metadata (DNG tags, color matrices, etc.) - read-only
    var rawMetadata: RAWMetadata = RAWMetadata()

    // User-editable fields
    var editableMetadata: EditableMetadata = EditableMetadata()

    // ML-detected fields (stored in project, never exported to file)
    var detectedPeople: [DetectedFace] = []
    var detectedPlaces: [DetectedPlace] = []

    // Metadata about the metadata
    var lastModified: Date = Date()
    var mlDetectionEnabled: Bool = false

    /// Convert editable metadata to EXIF dictionary for export
    /// Only includes fields that can be stored in standard EXIF/IPTC
    nonisolated func asExifDict() -> [String: Any] {
        var dict: [String: Any] = [:]
        var tiffDict: [String: Any] = [:]

        // Artist (photographer) - stored in TIFF dict
        if !editableMetadata.artist.isEmpty {
            tiffDict[kCGImagePropertyTIFFArtist as String] = editableMetadata.artist
        }

        // Copyright - stored in TIFF dict
        if !editableMetadata.copyright.isEmpty {
            tiffDict[kCGImagePropertyTIFFCopyright as String] = editableMetadata.copyright
        }

        // Add TIFF dict if we have any entries
        if !tiffDict.isEmpty {
            dict[kCGImagePropertyTIFFDictionary as String] = tiffDict
        }

        // Title/Description as a comment
        if !editableMetadata.title.isEmpty {
            dict[kCGImagePropertyTIFFImageDescription as String] = editableMetadata.title
        }

        // GPS if location is provided
        if let lat = editableMetadata.location.latitude,
           let lng = editableMetadata.location.longitude {
            var gpsDict: [String: Any] = [:]
            let latRef = lat >= 0 ? "N" : "S"
            let lngRef = lng >= 0 ? "E" : "W"
            gpsDict[kCGImagePropertyGPSLatitude as String] = abs(lat)
            gpsDict[kCGImagePropertyGPSLatitudeRef as String] = latRef
            gpsDict[kCGImagePropertyGPSLongitude as String] = abs(lng)
            gpsDict[kCGImagePropertyGPSLongitudeRef as String] = lngRef

            if let alt = editableMetadata.location.altitude {
                gpsDict[kCGImagePropertyGPSAltitude as String] = alt
                gpsDict[kCGImagePropertyGPSAltitudeRef as String] = alt >= 0 ? 0 : 1
            }
            dict[kCGImagePropertyGPSDictionary as String] = gpsDict
        }

        return dict
    }

    /// Convert to IPTC keyword array for formats that support it
    nonisolated func asKeywordArray() -> [String] {
        return editableMetadata.keywords
    }
}
