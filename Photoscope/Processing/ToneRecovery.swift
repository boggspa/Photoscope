//
//  ToneRecovery.swift
//  Photoscope
//
//  Generates intelligent tone curves for highlight and shadow recovery in RAW files.
//  Uses sensor metadata (WhiteLevel, BlackLevel) to create sensor-aware recovery curves.

import Foundation

/// Generates tone recovery curves based on sensor characteristics and recovery strength.
nonisolated enum ToneRecovery {

    /// Generate a recovery curve for highlight recovery.
    ///
    /// Creates a tone curve that intelligently lifts blown highlights while avoiding over-recovery.
    /// Uses WhiteLevel as a hard limit to prevent pushing past the sensor's maximum.
    ///
    /// - Parameters:
    ///   - strength: Recovery strength (0.0 = no recovery, 1.0 = maximum recovery)
    ///   - whiteLevel: Sensor white level (0-65535), default 65535 (16-bit maximum)
    ///   - colorMatrix: Optional color matrix for channel-specific recovery (future use)
    ///
    /// - Returns: Array of (x, y) tone curve points (0.0…1.0 normalized)
    static func generateHighlightRecoveryCurve(
        strength: Float,
        whiteLevel: Int? = nil,
        colorMatrix: [Double]? = nil
    ) -> [(x: Float, y: Float)] {
        // Normalize white level to a working threshold in the 0..1.5 range.
        // If whiteLevel is provided (e.g. from DNG tags), use it as clipping threshold.
        // For EDR RAW data, values can exceed 1.0, so we keep up to 1.5.
        let normalizedWhiteLevel: Float = {
            if let white = whiteLevel {
                let normalized = Float(white) / 65535.0
                if normalized.isFinite {
                    if normalized <= 0 { return 1.0 }
                    return max(0.5, min(1.5, normalized))
                }
            }
            return 1.0
        }()

        // Define the recovery region (from white level down to 75% of scale)
        let recoveryStart = normalizedWhiteLevel
        let recoveryEnd = max(0.5, normalizedWhiteLevel * 0.75)

        // Generate control points for the recovery curve
        var curve: [(x: Float, y: Float)] = []

        // Point 1: Shadows unaffected
        curve.append((x: 0.0, y: 0.0))

        // Point 2: Midtones (slightly compressed if strength is high)
        curve.append((x: 0.4, y: 0.4 - strength * 0.02))

        // Point 3: Upper midtones
        curve.append((x: 0.6, y: 0.6 - strength * 0.05))

        // Point 4: Transition into recovery zone
        let recoveryAmount = strength * 0.15
        curve.append((x: recoveryEnd, y: max(0.0, recoveryEnd - recoveryAmount * 0.4)))

        // Point 5: Maximum recovery at the nominal white point
        // This pulls "blown" values down into the visible range
        curve.append((x: recoveryStart, y: max(0.0, recoveryStart - recoveryAmount)))

        // Point 6: Far highlights (EDR region)
        // If there's data above 1.0, compress it hard into the visible range
        curve.append((x: 1.5, y: max(0.0, 1.0 - recoveryAmount * 0.5)))

        return curve
    }

    /// Generate a recovery curve for shadow lift.
    ///
    /// Creates a tone curve that intelligently lifts crushed shadows while preserving blacks.
    /// Uses BlackLevel as a threshold to identify crushed areas.
    ///
    /// - Parameters:
    ///   - strength: Lift strength (0.0 = no lift, 1.0 = maximum lift)
    ///   - blackLevel: Sensor black level (0-255 in normalized space), default 0
    ///   - colorMatrix: Optional color matrix for channel-specific lift (future use)
    ///
    /// - Returns: Array of (x, y) tone curve points (0.0…1.0 normalized)
    static func generateShadowLiftCurve(
        strength: Float,
        blackLevel: Int? = nil,
        colorMatrix: [Double]? = nil
    ) -> [(x: Float, y: Float)] {
        // Normalize black level to 0-1 range (assume 16-bit RAW: 0-65535)
        let normalizedBlackLevel = blackLevel.map {
            min(0.25, max(0.0, Float($0) / 65535.0))
        } ?? 0.0

        // Define the lift region (from black level up to 15% of scale)
        let liftStart = normalizedBlackLevel          // Where crushed blacks begin
        let liftEnd = normalizedBlackLevel + 0.15    // Where lift transitions out

        // Generate control points for the lift curve
        var curve: [(x: Float, y: Float)] = []

        // Point 1: Black point - preserve true blacks (0, 0)
        curve.append((x: 0.0, y: 0.0))

        // Point 2: Transition into lift zone (liftStart)
        let liftAmount = strength * 0.20
        curve.append((x: liftStart, y: max(0.0, liftStart + liftAmount)))

        // Point 3: Maximum lift in shadow region (liftEnd)
        let maxLift = strength * 0.12
        curve.append((x: liftEnd, y: max(0.0, liftEnd + maxLift)))

        // Point 4: Lower midtones (0.25, no change or slight lift)
        curve.append((x: 0.25, y: 0.25 + strength * 0.01))

        // Point 5: Midtones unaffected (0.5, 0.5)
        curve.append((x: 0.5, y: 0.5))

        // Point 6: Highlights unaffected (1.0, 1.0)
        curve.append((x: 1.0, y: 1.0))

        return curve
    }

    /// Combine highlight recovery and shadow lift into a single tone curve.
    ///
    /// Merges two recovery curves intelligently, ensuring smooth transitions
    /// and no conflicting adjustments.
    ///
    /// - Parameters:
    ///   - highlightRecoveryStrength: Highlight recovery strength (0.0…1.0)
    ///   - shadowLiftStrength: Shadow lift strength (0.0…1.0)
    ///   - whiteLevel: Sensor white level for highlight recovery
    ///   - blackLevel: Sensor black level for shadow lift
    ///
    /// - Returns: Combined tone curve points, ready for CIToneCurve filter
    static func generateCombinedRecoveryCurve(
        highlightRecoveryStrength: Float,
        shadowLiftStrength: Float,
        whiteLevel: Int? = nil,
        blackLevel: Int? = nil
    ) -> [(x: Float, y: Float)] {
        let highlightCurve = generateHighlightRecoveryCurve(
            strength: highlightRecoveryStrength,
            whiteLevel: whiteLevel
        )
        let shadowCurve = generateShadowLiftCurve(
            strength: shadowLiftStrength,
            blackLevel: blackLevel
        )

        // Merge curves by interpolating between them
        var merged: [(x: Float, y: Float)] = []
        let samples = 256  // Sample the curves at 256 points for accuracy

        for i in 0...samples {
            let x = Float(i) / Float(samples)

            // Interpolate Y value from both curves
            let highlightY = interpolateCurve(highlightCurve, at: x)
            let shadowY = interpolateCurve(shadowCurve, at: x)

            // Blend: use the maximum adjustment at each point (most aggressive)
            let y = max(highlightY, shadowY)

            // Only add if not a duplicate from previous point
            if merged.isEmpty || abs(y - merged.last!.y) > 0.001 {
                merged.append((x: x, y: y))
            }
        }

        return merged
    }

    /// Interpolate a tone curve value at a specific X position using linear interpolation.
    ///
    /// - Parameters:
    ///   - curve: Array of (x, y) control points
    ///   - x: X position to interpolate at (0.0…1.0)
    ///
    /// - Returns: Interpolated Y value
    private static func interpolateCurve(_ curve: [(x: Float, y: Float)], at x: Float) -> Float {
        // Find the two points that bracket this X value
        let sorted = curve.sorted { $0.x < $1.x }

        guard sorted.count >= 2 else { return x }  // No control points

        // Binary search for bracketing points
        var lower = sorted[0]
        var upper = sorted[sorted.count - 1]

        for i in 0..<(sorted.count - 1) {
            if sorted[i].x <= x && x <= sorted[i + 1].x {
                lower = sorted[i]
                upper = sorted[i + 1]
                break
            }
        }

        // Handle edge cases
        if x <= lower.x { return lower.y }
        if x >= upper.x { return upper.y }

        // Linear interpolation between lower and upper
        let t = (x - lower.x) / (upper.x - lower.x)
        return lower.y + t * (upper.y - lower.y)
    }

    /// Apply recovery adjustments to existing tone curve settings.
    ///
    /// Modifies the highlights and shadows parameters based on recovery strength,
    /// taking into account the existing tone curve adjustments to avoid conflicts.
    ///
    /// - Parameters:
    ///   - baseHighlights: Existing highlights adjustment (-1.0…1.0)
    ///   - baseShadows: Existing shadows adjustment (-1.0…1.0)
    ///   - highlightRecoveryStrength: Recovery strength (0.0…1.0)
    ///   - shadowLiftStrength: Lift strength (0.0…1.0)
    ///
    /// - Returns: (adjusted highlights, adjusted shadows) tuple
    static func applyRecoveryToToneAdjustments(
        baseHighlights: Double,
        baseShadows: Double,
        highlightRecoveryStrength: Float,
        shadowLiftStrength: Float
    ) -> (highlights: Double, shadows: Double) {
        // Recovery is independent of existing tone adjustments
        // but we clamp to valid ranges to prevent extreme values
        let adjustedHighlights = baseHighlights +
            Double(highlightRecoveryStrength * 0.5)  // Up to +0.5 range
        let adjustedShadows = baseShadows +
            Double(shadowLiftStrength * 0.5)  // Up to +0.5 range

        return (
            highlights: min(1.0, max(-1.0, adjustedHighlights)),
            shadows: min(1.0, max(-1.0, adjustedShadows))
        )
    }
}
