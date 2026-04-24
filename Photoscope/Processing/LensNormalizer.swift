//
//  LensNormalizer.swift
//  Photoscope
//

import Foundation

/// Utility for standardizing and parsing lens model strings
///
/// Handles various lens naming conventions across manufacturers:
/// - Canon EF, RF, M mount lenses
/// - Nikon AF-S, AF-P, Z mount lenses
/// - Sony E mount (FE) lenses
/// - Fujifilm X mount lenses
/// - Sigma, Tamron, Zeiss, and other third-party optics
enum LensNormalizer {
    /// Normalize a raw lens model string for consistent display
    ///
    /// Removes redundant prefixes, standardizes formatting (f/ → ƒ/),
    /// and cleans up extra whitespace.
    ///
    /// Examples:
    /// - "Canon EF 24-70mm f/2.8L USM" → "EF 24-70mm ƒ/2.8L USM"
    /// - "AF-S Nikkor 24-70mm f/2.8G ED" → "AF-S Nikkor 24-70mm ƒ/2.8G ED"
    /// - "FE 24-105mm F4 G OSS" → "FE 24-105mm ƒ/4 G OSS"
    ///
    /// - Parameter raw: Raw lens model string from EXIF
    /// - Returns: Normalized lens model string
    static func normalize(_ raw: String) -> String {
        var normalized = raw

        // Remove redundant manufacturer prefixes
        // Canon: Remove "Canon" prefix from EF/RF/M lenses
        if normalized.hasPrefix("Canon ") {
            normalized = String(normalized.dropFirst(6))
        }

        // Nikon: Remove "Nikkor" prefix (keep "AF-S Nikkor", "AF-P Nikkor" etc.)
        if normalized.hasPrefix("Nikkor ") {
            normalized = String(normalized.dropFirst(7))
        }

        // Sony: Remove "Sony" prefix from FE lenses
        if normalized.hasPrefix("Sony ") {
            normalized = String(normalized.dropFirst(5))
        }

        // Replace "f/" with "ƒ/" for professional appearance
        normalized = normalized.replacingOccurrences(of: " f/", with: " ƒ/")
        normalized = normalized.replacingOccurrences(of: "/f", with: "/ƒ")

        // Standardize "F/" to "ƒ/" (some manufacturers use capital F)
        normalized = normalized.replacingOccurrences(of: " F/", with: " ƒ/")
        normalized = normalized.replacingOccurrences(of: "/F", with: "/ƒ")

        // Clean up extra whitespace
        normalized = normalized.trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: "  ", with: " ")

        return normalized
    }

    /// Extract focal length range from a lens model string
    ///
    /// Looks for patterns like "24-70", "17-40", "100" in lens names.
    /// Returns both single focal length (prime lenses) and ranges (zoom lenses).
    ///
    /// Examples:
    /// - "24-70mm" → (min: 24, max: 70)
    /// - "50mm" → (min: 50, max: 50)
    /// - "35-70" → (min: 35, max: 70)
    ///
    /// - Parameter model: Normalized lens model string
    /// - Returns: Tuple of (min, max) focal lengths in mm, or nil if not found
    static func extractFocalRange(_ model: String) -> (min: Double, max: Double)? {
        // Pattern: "XX-YYmm" or "XX–YYmm" (dash or en-dash)
        let rangePattern = #"(\d+)\s*[-–]\s*(\d+)\s*mm"#
        if let regex = try? NSRegularExpression(pattern: rangePattern, options: []),
           let match = regex.firstMatch(in: model, range: NSRange(model.startIndex..<model.endIndex, in: model)),
           let minRange = Range(match.range(at: 1), in: model),
           let maxRange = Range(match.range(at: 2), in: model),
           let minVal = Double(model[minRange]),
           let maxVal = Double(model[maxRange]) {
            return (min: minVal, max: maxVal)
        }

        // Pattern: "XXmm" for prime lenses
        let primePattern = #"(\d+(?:\.\d+)?)\s*mm(?:\s|$)"#
        if let regex = try? NSRegularExpression(pattern: primePattern, options: []),
           let match = regex.firstMatch(in: model, range: NSRange(model.startIndex..<model.endIndex, in: model)),
           let range = Range(match.range(at: 1), in: model),
           let focalLength = Double(model[range]) {
            return (min: focalLength, max: focalLength)
        }

        return nil
    }

    /// Extract maximum aperture value from lens model string
    ///
    /// Looks for patterns like "f/1.4", "ƒ/2.8", "F4" in lens names.
    ///
    /// Examples:
    /// - "24-70mm f/2.8L" → 2.8
    /// - "50mm F1.4" → 1.4
    /// - "35mm ƒ/1.4" → 1.4
    ///
    /// - Parameter model: Normalized lens model string
    /// - Returns: Maximum aperture f-number, or nil if not found
    static func extractMaxAperture(_ model: String) -> Double? {
        // Pattern: "f/X.X" or "ƒ/X.X" or "FX.X" or "/X.X"
        let aperturePattern = #"[f/ƒ]+\s*(\d+(?:\.\d+)?)"#
        if let regex = try? NSRegularExpression(pattern: aperturePattern, options: []),
           let match = regex.firstMatch(in: model, range: NSRange(model.startIndex..<model.endIndex, in: model)),
           let range = Range(match.range(at: 1), in: model),
           let aperture = Double(model[range]) {
            // Aperture values are usually between 0.5 and 64
            if aperture >= 0.5 && aperture <= 64.0 {
                return aperture
            }
        }

        return nil
    }

    /// Categorize a lens by type based on its model string
    ///
    /// Useful for grouping lenses in UI or applying type-specific corrections.
    ///
    /// - Parameter model: Lens model string
    /// - Returns: Lens type (e.g., "Prime", "Zoom", "Macro", "Telephoto")
    static func categorize(_ model: String) -> String {
        let lowerModel = model.lowercased()

        // Check for specific lens types
        if lowerModel.contains("macro") {
            return "Macro"
        }
        if lowerModel.contains("telephoto") || lowerModel.contains("tele") {
            return "Telephoto"
        }
        if lowerModel.contains("ultra") || lowerModel.contains("wide") {
            return "Ultra-wide"
        }
        if lowerModel.contains("fisheye") {
            return "Fisheye"
        }

        // Check if zoom or prime based on focal length range
        if let (min, max) = extractFocalRange(model) {
            if min != max {
                // Determine zoom type
                let ratio = max / min
                if ratio > 10 {
                    return "Super Zoom"
                } else if ratio > 3 {
                    return "Zoom"
                } else {
                    return "Standard Zoom"
                }
            } else {
                // Determine prime type
                if min < 24 {
                    return "Ultra-wide Prime"
                } else if min < 50 {
                    return "Wide Prime"
                } else if min < 100 {
                    return "Normal Prime"
                } else {
                    return "Telephoto Prime"
                }
            }
        }

        return "Standard"
    }

    /// Extract manufacturer from lens model string
    ///
    /// Attempts to identify the lens maker from common naming patterns.
    ///
    /// Examples:
    /// - "EF 24-70mm" → "Canon"
    /// - "AF-S Nikkor 24-70mm" → "Nikon"
    /// - "FE 24-105mm" → "Sony"
    ///
    /// - Parameter model: Lens model string
    /// - Returns: Manufacturer name, or nil if unknown
    static func extractManufacturer(_ model: String) -> String? {
        let lowerModel = model.lowercased()

        // Canon mount designations
        if lowerModel.contains("ef ") || lowerModel.contains("ef-m") || lowerModel.contains("rf ") {
            return "Canon"
        }

        // Nikon mount designations
        if lowerModel.contains("af-s") || lowerModel.contains("af-p") || lowerModel.contains("z ") || lowerModel.contains("nikkor") {
            return "Nikon"
        }

        // Sony mount designations
        if lowerModel.contains("fe ") || lowerModel.contains("e ") && !lowerModel.contains("ef") {
            return "Sony"
        }

        // Fujifilm mount designations
        if lowerModel.contains("xf ") || lowerModel.contains("x ") {
            return "Fujifilm"
        }

        // Third-party manufacturers
        if lowerModel.contains("sigma") {
            return "Sigma"
        }
        if lowerModel.contains("tamron") {
            return "Tamron"
        }
        if lowerModel.contains("zeiss") || lowerModel.contains("carl zeiss") {
            return "Zeiss"
        }
        if lowerModel.contains("rokinon") || lowerModel.contains("samyang") {
            return "Rokinon/Samyang"
        }
        if lowerModel.contains("tokina") {
            return "Tokina"
        }

        return nil
    }

    /// Generate a user-friendly description of the lens
    ///
    /// Combines normalized model name with extracted metadata for full description.
    ///
    /// Examples:
    /// - "EF 24-70mm ƒ/2.8L USM (Canon EF, 24-70mm zoom)"
    /// - "AF-S Nikkor 50mm ƒ/1.8G (Nikon, 50mm prime)"
    ///
    /// - Parameter cameraInfoLensModel: Raw lens model string
    /// - Parameter lensMake: Lens manufacturer from EXIF
    /// - Returns: Formatted description string
    static func describe(model: String, make: String? = nil) -> String {
        let normalized = normalize(model)
        var description = normalized

        // Add category if we can determine it
        let category = categorize(normalized)
        let manufacturer = make ?? extractManufacturer(normalized)

        if let mfr = manufacturer {
            description += " (\(mfr)"
            if category != "Standard" {
                description += ", \(category.lowercased())"
            }
            description += ")"
        } else if category != "Standard" {
            description += " (\(category))"
        }

        return description
    }
}
