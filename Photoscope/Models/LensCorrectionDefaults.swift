//
//  LensCorrectionDefaults.swift
//  Photoscope
//

import Foundation

/// Factory lens correction profiles for common lens/camera combinations
enum LensCorrectionDefaults {
    /// Create default factory lens correction profiles
    ///
    /// Profiles are based on typical optical characteristics:
    /// - Canon EF lenses tend toward barrel distortion
    /// - Nikon AF-S lenses show moderate barrel
    /// - Sony FE lenses are well-corrected in-camera
    /// - Sigma/Tamron third-party lenses vary widely
    static func createDefaultProfiles() -> [LensProfile] {
        return [
            // MARK: - Canon EF Lenses

            LensProfile(
                make: "Canon",
                lensModel: "EF 24-70mm f/2.8L USM",
                focalLength: 45.0, // midpoint: 24-70
                distortion: 0.15,
                chromaticAberration: 0.05,
                vignetteIntensity: 0.08,
                vignetteRadius: 1.3,
                description: "Slight barrel distortion, mild vignetting at wide apertures",
                isFactory: true
            ),

            LensProfile(
                make: "Canon",
                lensModel: "EF 16-35mm f/2.8L II USM",
                focalLength: 24.0,
                distortion: 0.25, // higher distortion at wide end
                chromaticAberration: 0.08,
                vignetteIntensity: 0.12,
                vignetteRadius: 1.1,
                description: "Noticeable barrel at wide end, moderate vignetting",
                isFactory: true
            ),

            LensProfile(
                make: "Canon",
                lensModel: "EF 70-200mm f/2.8L IS USM",
                focalLength: 135.0,
                distortion: -0.05, // slight pincushion
                chromaticAberration: 0.03,
                vignetteIntensity: 0.04,
                vignetteRadius: 1.4,
                description: "Slight pincushion, minimal vignetting",
                isFactory: true
            ),

            // MARK: - Canon RF Lenses

            LensProfile(
                make: "Canon",
                lensModel: "RF 24-105mm f/4L IS USM",
                focalLength: 60.0,
                distortion: 0.08, // well-corrected
                chromaticAberration: 0.02,
                vignetteIntensity: 0.03,
                vignetteRadius: 1.4,
                description: "Modern optics, minimal corrections needed",
                isFactory: true
            ),

            // MARK: - Nikon AF-S Lenses

            LensProfile(
                make: "Nikon",
                lensModel: "AF-S Nikkor 24-70mm f/2.8G ED",
                focalLength: 45.0,
                distortion: 0.12,
                chromaticAberration: 0.04,
                vignetteIntensity: 0.06,
                vignetteRadius: 1.3,
                description: "Moderate barrel distortion, slight vignetting",
                isFactory: true
            ),

            LensProfile(
                make: "Nikon",
                lensModel: "AF-S Nikkor 14-24mm f/2.8G ED",
                focalLength: 18.0,
                distortion: 0.28, // Ultra-wide, higher distortion
                chromaticAberration: 0.07,
                vignetteIntensity: 0.15,
                vignetteRadius: 1.0,
                description: "Significant barrel at wide end, notable vignetting",
                isFactory: true
            ),

            LensProfile(
                make: "Nikon",
                lensModel: "AF-S Nikkor 70-200mm f/2.8G ED VR II",
                focalLength: 135.0,
                distortion: -0.08, // pincushion
                chromaticAberration: 0.04,
                vignetteIntensity: 0.05,
                vignetteRadius: 1.35,
                description: "Pincushion distortion, moderate vignetting",
                isFactory: true
            ),

            // MARK: - Sony FE Lenses

            LensProfile(
                make: "Sony",
                lensModel: "FE 24-105mm f/4G OSS",
                focalLength: 60.0,
                distortion: 0.06, // well-corrected
                chromaticAberration: 0.02,
                vignetteIntensity: 0.04,
                vignetteRadius: 1.4,
                description: "Well-optimized optics, minimal corrections",
                isFactory: true
            ),

            LensProfile(
                make: "Sony",
                lensModel: "FE 16-35mm f/2.8 GM",
                focalLength: 24.0,
                distortion: 0.14,
                chromaticAberration: 0.05,
                vignetteIntensity: 0.08,
                vignetteRadius: 1.2,
                description: "Moderate barrel at wide end, noticeable vignetting",
                isFactory: true
            ),

            LensProfile(
                make: "Sony",
                lensModel: "FE 70-200mm f/2.8 GM OSS",
                focalLength: 135.0,
                distortion: -0.04,
                chromaticAberration: 0.03,
                vignetteIntensity: 0.03,
                vignetteRadius: 1.45,
                description: "Minimal corrections needed, excellent optics",
                isFactory: true
            ),

            // MARK: - Third-Party Lenses

            LensProfile(
                make: "Sigma",
                lensModel: "35mm f/1.4 DG HSM Art",
                focalLength: 35.0,
                distortion: 0.10,
                chromaticAberration: 0.06, // Prime with larger aperture shows CA
                vignetteIntensity: 0.10,
                vignetteRadius: 1.25,
                description: "Moderate optical characteristics typical of fast primes",
                isFactory: true
            ),

            LensProfile(
                make: "Tamron",
                lensModel: "28-75mm f/2.8 Di III RXD",
                focalLength: 50.0,
                distortion: 0.10,
                chromaticAberration: 0.04,
                vignetteIntensity: 0.06,
                vignetteRadius: 1.3,
                description: "Solid third-party optics, balanced corrections",
                isFactory: true
            ),

            // MARK: - Generic Patterns (fallback for unmatched lenses)

            LensProfile(
                make: "Generic",
                lensModel: "Standard Zoom (24-70mm class)",
                focalLength: 45.0,
                distortion: 0.10,
                chromaticAberration: 0.03,
                vignetteIntensity: 0.05,
                vignetteRadius: 1.3,
                description: "Generic profile for standard zoom lenses",
                isFactory: true
            ),

            LensProfile(
                make: "Generic",
                lensModel: "Wide Zoom (16-35mm class)",
                focalLength: 24.0,
                distortion: 0.20,
                chromaticAberration: 0.05,
                vignetteIntensity: 0.10,
                vignetteRadius: 1.2,
                description: "Generic profile for wide-angle zoom lenses",
                isFactory: true
            ),

            LensProfile(
                make: "Generic",
                lensModel: "Telephoto Zoom (70-200mm class)",
                focalLength: 135.0,
                distortion: -0.05,
                chromaticAberration: 0.03,
                vignetteIntensity: 0.04,
                vignetteRadius: 1.35,
                description: "Generic profile for telephoto zoom lenses",
                isFactory: true
            ),

            LensProfile(
                make: "Generic",
                lensModel: "Prime Lens (Standard)",
                focalLength: 50.0,
                distortion: 0.05,
                chromaticAberration: 0.02,
                vignetteIntensity: 0.05,
                vignetteRadius: 1.3,
                description: "Generic profile for standard prime lenses",
                isFactory: true
            ),
        ]
    }
}
