//
//  LensProfile.swift
//  Photoscope
//

import Foundation

/// Represents optical correction parameters for a specific lens
///
/// Stores distortion, chromatic aberration, and vignetting corrections
/// that can be automatically applied based on lens EXIF metadata.
nonisolated struct LensProfile: Codable, Identifiable, Equatable {
    // MARK: - Identity

    let id: UUID

    /// Camera/lens manufacturer (e.g., "Canon", "Nikon", "Sony", "Sigma")
    let make: String

    /// Full lens model name (e.g., "EF 24-70mm f/2.8L USM")
    let lensModel: String

    /// Specific focal length this profile targets (for zoom lenses, use midpoint)
    /// Nil for fixed focal lengths or when profile works across range
    let focalLength: Double?

    // MARK: - Correction Parameters

    /// Barrel/pincushion distortion correction
    /// Range: -1.0 (strong pincushion) to +1.0 (strong barrel)
    /// Default: 0.0 (no correction)
    var distortion: Double = 0.0

    /// Chromatic aberration (color fringing) correction
    /// Red and blue channel shift in pixels
    /// Range: 0.0 (no correction) to 0.5 (strong correction)
    /// Default: 0.0
    var chromaticAberration: Double = 0.0

    /// Vignetting (edge darkening) correction intensity
    /// Range: 0.0 (no correction) to 1.0 (full correction)
    /// Default: 0.0
    var vignetteIntensity: Double = 0.0

    /// Vignetting correction radius
    /// Larger radius means vignetting affects larger image area
    /// Range: 0.5 (tight, corner only) to 2.0 (wide, affects more of image)
    /// Default: 1.2
    var vignetteRadius: Double = 1.2

    // MARK: - Metadata

    /// Human-readable description of the profile
    var description: String = ""

    /// Whether this is a factory/built-in profile (not user-editable)
    var isFactory: Bool = false

    /// Last modified date (for user profiles)
    var lastModified: Date = Date()

    // MARK: - Initialization

    /// Create a new lens profile
    init(
        id: UUID = UUID(),
        make: String,
        lensModel: String,
        focalLength: Double? = nil,
        distortion: Double = 0.0,
        chromaticAberration: Double = 0.0,
        vignetteIntensity: Double = 0.0,
        vignetteRadius: Double = 1.2,
        description: String = "",
        isFactory: Bool = false
    ) {
        self.id = id
        self.make = make
        self.lensModel = lensModel
        self.focalLength = focalLength
        self.distortion = distortion
        self.chromaticAberration = chromaticAberration
        self.vignetteIntensity = vignetteIntensity
        self.vignetteRadius = vignetteRadius
        self.description = description
        self.isFactory = isFactory
    }

    // MARK: - Computed Properties

    /// Check if any corrections are active
    var hasActiveCorrections: Bool {
        return abs(distortion) > 0.001 ||
               chromaticAberration > 0.001 ||
               vignetteIntensity > 0.001
    }

    /// Check if profile is valid and applicable
    var isValid: Bool {
        return !make.isEmpty && !lensModel.isEmpty
    }

    /// Get a summary of active corrections for display
    var activeCorrectionsSummary: String {
        var parts: [String] = []

        if abs(distortion) > 0.001 {
            let type = distortion > 0 ? "Barrel" : "Pincushion"
            parts.append(String(format: "%s (%.1f%%)", type, abs(distortion) * 100))
        }

        if chromaticAberration > 0.001 {
            parts.append(String(format: "CA (%.1f%%)", chromaticAberration * 100))
        }

        if vignetteIntensity > 0.001 {
            parts.append(String(format: "Vignette (%.1f%%)", vignetteIntensity * 100))
        }

        return parts.isEmpty ? "No corrections" : parts.joined(separator: ", ")
    }

    // MARK: - Methods

    /// Create a copy of this profile with modified parameters
    func withCorrections(
        distortion: Double? = nil,
        chromaticAberration: Double? = nil,
        vignetteIntensity: Double? = nil,
        vignetteRadius: Double? = nil
    ) -> LensProfile {
        var copy = self
        if let d = distortion { copy.distortion = d }
        if let ca = chromaticAberration { copy.chromaticAberration = ca }
        if let vi = vignetteIntensity { copy.vignetteIntensity = vi }
        if let vr = vignetteRadius { copy.vignetteRadius = vr }
        copy.lastModified = Date()
        return copy
    }

    /// Apply a strength multiplier to all corrections
    /// Useful for user control (0.0 = no correction, 1.0 = full correction)
    func withStrength(_ multiplier: Double) -> LensProfile {
        let clamped = max(0.0, min(1.0, multiplier))
        return LensProfile(
            id: id,
            make: make,
            lensModel: lensModel,
            focalLength: focalLength,
            distortion: distortion * clamped,
            chromaticAberration: chromaticAberration * clamped,
            vignetteIntensity: vignetteIntensity * clamped,
            vignetteRadius: vignetteRadius,
            description: description,
            isFactory: isFactory
        )
    }

    // MARK: - Equatable

    static func == (lhs: LensProfile, rhs: LensProfile) -> Bool {
        return lhs.id == rhs.id &&
               lhs.make == rhs.make &&
               lhs.lensModel == rhs.lensModel &&
               lhs.focalLength == rhs.focalLength &&
               abs(lhs.distortion - rhs.distortion) < 0.0001 &&
               abs(lhs.chromaticAberration - rhs.chromaticAberration) < 0.0001 &&
               abs(lhs.vignetteIntensity - rhs.vignetteIntensity) < 0.0001 &&
               abs(lhs.vignetteRadius - rhs.vignetteRadius) < 0.0001
    }
}
