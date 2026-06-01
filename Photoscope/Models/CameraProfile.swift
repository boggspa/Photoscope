//
//  CameraProfile.swift
//  Photoscope
//

import Foundation

/// Represents a camera color profile (DCP or custom)
///
/// Singleton that handles:
/// - Loading DCP files from disk
/// - Storing camera-specific color matrices
/// - Matching photos to applicable profiles
/// - Persistence in Application Support directory
nonisolated struct CameraProfile: Codable, Identifiable, Equatable {
    let id: UUID
    let cameraMake: String              // "Canon", "Nikon", "Sony", etc.
    let cameraModel: String             // "EOS R5", "Z9", "A7RIII", etc.
    let isoMin: Int?                    // Optional: profile specific to ISO range
    let isoMax: Int?

    // Color matrices from DCP (3×3, row-major order)
    // Each matrix is 9 doubles: [r0 r1 r2 g0 g1 g2 b0 b1 b2]
    var colorMatrix1: [Double]?         // D65 illuminant (standard daylight)
    var colorMatrix2: [Double]?         // Tungsten illuminant alternative
    var forwardMatrix1: [Double]?       // Optional: XYZ→RGB conversion
    var forwardMatrix2: [Double]?       // Optional: alternative illuminant conversion

    // Tone curves (lookup table or control points)
    var toneCurve: [Double]?            // Optional: per-camera tone mapping

    // Metadata
    var description: String = ""
    var illuminant1: String = "D65"     // Standard daylight (ISO 7000K)
    var illuminant2: String = "Tungsten" // Tungsten light (~3200K)
    var source: String = "Unknown"      // "DCP", "Manufacturer", "Custom", "Factory"
    var isFactory: Bool = false
    var lastModified: Date = Date()

    // Strength multiplier for blending
    var strength: Double = 1.0          // 0.0–1.0 (neutral to full strength)

    // MARK: - Validation

    var isValid: Bool {
        !cameraMake.isEmpty && !cameraModel.isEmpty &&
        (colorMatrix1 != nil || colorMatrix2 != nil)
    }

    var hasColorMatrices: Bool {
        colorMatrix1 != nil || colorMatrix2 != nil
    }

    var hasForwardMatrices: Bool {
        forwardMatrix1 != nil || forwardMatrix2 != nil
    }

    // MARK: - Initializers

    init(
        id: UUID = UUID(),
        cameraMake: String,
        cameraModel: String,
        isoMin: Int? = nil,
        isoMax: Int? = nil,
        colorMatrix1: [Double]? = nil,
        colorMatrix2: [Double]? = nil,
        forwardMatrix1: [Double]? = nil,
        forwardMatrix2: [Double]? = nil,
        toneCurve: [Double]? = nil,
        description: String = "",
        illuminant1: String = "D65",
        illuminant2: String = "Tungsten",
        source: String = "Unknown",
        isFactory: Bool = false,
        lastModified: Date = Date(),
        strength: Double = 1.0
    ) {
        self.id = id
        self.cameraMake = cameraMake
        self.cameraModel = cameraModel
        self.isoMin = isoMin
        self.isoMax = isoMax
        self.colorMatrix1 = colorMatrix1
        self.colorMatrix2 = colorMatrix2
        self.forwardMatrix1 = forwardMatrix1
        self.forwardMatrix2 = forwardMatrix2
        self.toneCurve = toneCurve
        self.description = description
        self.illuminant1 = illuminant1
        self.illuminant2 = illuminant2
        self.source = source
        self.isFactory = isFactory
        self.lastModified = lastModified
        self.strength = strength
    }

    // MARK: - Helper Methods

    /// Get description for UI display
    var displayName: String {
        if description.isEmpty {
            return "\(cameraMake) \(cameraModel)"
        }
        return description
    }

    /// Check if profile is applicable to a specific ISO
    func appliesToISO(_ iso: Int) -> Bool {
        if let min = isoMin, iso < min { return false }
        if let max = isoMax, iso > max { return false }
        return true
    }

    /// Apply strength multiplier to matrices for blending
    func withStrength(_ strength: Double) -> CameraProfile {
        var modified = self
        modified.strength = strength
        return modified
    }

    /// Create profile with custom matrices
    func withMatrices(
        colorMatrix1: [Double]?,
        colorMatrix2: [Double]? = nil,
        forwardMatrix1: [Double]? = nil,
        forwardMatrix2: [Double]? = nil
    ) -> CameraProfile {
        var modified = self
        modified.colorMatrix1 = colorMatrix1
        modified.colorMatrix2 = colorMatrix2
        modified.forwardMatrix1 = forwardMatrix1
        modified.forwardMatrix2 = forwardMatrix2
        modified.lastModified = Date()
        return modified
    }
}
