//
//  ExposureFusion.swift
//  Photoscope
//
//  Compares RAW and JPEG images for exposure analysis and intelligent recovery suggestions.
//  Enables users to see which version has better exposure in different tonal regions.

import Foundation
import CoreGraphics
import CoreImage

/// Results from comparing RAW and JPEG exposures.
struct ExposureFusionAnalysis: Equatable {
    /// Whether JPEG sidecar was found and analyzed.
    var hasSidecar: Bool = false

    /// Which image has better overall exposure: "raw", "jpeg", or "balanced".
    var betterExposure: String = "raw"

    /// Which image preserves highlight detail better.
    /// "raw" = RAW recovers highlights better, "jpeg" = JPEG has cleaner highlights, "similar" = similar
    var highlightPreservation: String = "raw"

    /// Which image preserves shadow detail better.
    /// "raw" = RAW has more shadow detail, "jpeg" = JPEG shows cleaner shadows, "similar" = similar
    var shadowPreservation: String = "raw"

    /// Suggested highlight recovery strength based on comparison (0.0…1.0).
    /// If JPEG is properly exposed but RAW is blown, suggests recovery.
    var suggestedHighlightRecovery: Float = 0.0

    /// Suggested shadow lift based on comparison (0.0…1.0).
    /// If JPEG shows detail RAW crushed, suggests lift.
    var suggestedShadowLift: Float = 0.0

    /// Explanation of the comparison results (for UI messaging).
    var analysis: String = ""
}

/// Performs exposure fusion analysis comparing RAW and JPEG images.
enum ExposureFusion {

    /// Analyze and compare RAW and JPEG exposures.
    ///
    /// - Parameters:
    ///   - rawImage: CIImage from RAW file
    ///   - jpegImage: CGImage from JPEG sidecar
    ///   - rawHistogram: Pre-computed histogram from ScopeAnalyzer
    ///   - jpegHistogram: Pre-computed histogram from ScopeAnalyzer
    ///
    /// - Returns: ExposureFusionAnalysis comparing the two versions
    nonisolated static func compare(
        rawImage: CIImage,
        jpegImage: CGImage,
        rawHistogram: HistogramData? = nil,
        jpegHistogram: HistogramData? = nil
    ) -> ExposureFusionAnalysis {
        var analysis = ExposureFusionAnalysis(hasSidecar: true)

        // Generate histograms if not provided
        let rawHist = rawHistogram ?? ScopeAnalyzer.analyze(rawImage).histogram
        let jpegHist = jpegHistogram ?? ScopeAnalyzer.analyze(CIImage(cgImage: jpegImage)).histogram

        // Analyze highlight preservation
        analysis.highlightPreservation = compareHighlightPreservation(rawHist, jpegHist)

        // Analyze shadow preservation
        analysis.shadowPreservation = compareShadowPreservation(rawHist, jpegHist)

        // Determine overall better exposure
        analysis.betterExposure = determineBetterExposure(
            rawHist: rawHist,
            jpegHist: jpegHist,
            highlightPreservation: analysis.highlightPreservation,
            shadowPreservation: analysis.shadowPreservation
        )

        // Suggest recovery amounts based on comparison
        (analysis.suggestedHighlightRecovery, analysis.suggestedShadowLift) = suggestRecoveryAmounts(
            rawHist: rawHist,
            jpegHist: jpegHist,
            highlightPreservation: analysis.highlightPreservation,
            shadowPreservation: analysis.shadowPreservation
        )

        // Generate helpful analysis message
        analysis.analysis = generateAnalysisMessage(
            betterExposure: analysis.betterExposure,
            highlightPreservation: analysis.highlightPreservation,
            shadowPreservation: analysis.shadowPreservation,
            suggestedRecovery: analysis.suggestedHighlightRecovery,
            suggestedLift: analysis.suggestedShadowLift
        )

        return analysis
    }

    // MARK: - Private Analysis Methods

    /// Quickly compute histogram from CGImage for comparison.
    nonisolated private static func computeQuickHistogram(_ image: CGImage) -> HistogramData {
        return ScopeAnalyzer.analyze(CIImage(cgImage: image)).histogram
    }

    /// Compare how well each version preserves highlight detail.
    nonisolated private static func compareHighlightPreservation(
        _ rawHist: HistogramData,
        _ jpegHist: HistogramData
    ) -> String {
        // Analyze highlight region (bins 200-255, top 20% brightness)
        let rawHighlight = rawHist.luma[200...].reduce(0, +)
        let jpegHighlight = jpegHist.luma[200...].reduce(0, +)

        // RAW typically has more data in highlights (can recover)
        // JPEG may have blown highlights (hard clipping)
        let rawBlown = rawHist.luma[254...].reduce(0, +)
        let jpegBlown = jpegHist.luma[254...].reduce(0, +)

        // If JPEG has significantly more data at 255 (clipped),
        // RAW likely preserves better detail
        if jpegBlown > rawBlown * 1.5 {
            return "raw"  // RAW preserves highlights better
        }

        // If RAW has significantly more blown data than JPEG,
        // JPEG might have cleaner highlights
        if rawBlown > jpegBlown * 1.5 {
            return "jpeg"  // JPEG has cleaner highlights
        }

        return "similar"
    }

    /// Compare how well each version preserves shadow detail.
    nonisolated private static func compareShadowPreservation(
        _ rawHist: HistogramData,
        _ jpegHist: HistogramData
    ) -> String {
        // Analyze shadow region (bins 0-50, bottom 20% brightness)
        let rawShadow = rawHist.luma[0...50].reduce(0, +)
        let jpegShadow = jpegHist.luma[0...50].reduce(0, +)

        // RAW typically preserves more shadow data (can lift)
        let rawCrushed = rawHist.luma[0...5].reduce(0, +)
        let jpegCrushed = jpegHist.luma[0...5].reduce(0, +)

        // If RAW has more data in shadows (especially mid-shadows),
        // RAW likely recovers better
        if rawShadow > jpegShadow * 1.2 {
            return "raw"  // RAW preserves shadow detail
        }

        // If JPEG has more shadow data and fewer crushed blacks,
        // JPEG shows cleaner shadows
        if jpegCrushed < rawCrushed * 0.8 {
            return "jpeg"  // JPEG shows cleaner shadows
        }

        return "similar"
    }

    /// Determine which version has better overall exposure.
    nonisolated private static func determineBetterExposure(
        rawHist: HistogramData,
        jpegHist: HistogramData,
        highlightPreservation: String,
        shadowPreservation: String
    ) -> String {
        // Analyze overall exposure balance
        let rawMean = calculateMeanBrightness(rawHist)
        let jpegMean = calculateMeanBrightness(jpegHist)

        // If exposure is similar and recovery options are good, prefer RAW
        if abs(rawMean - jpegMean) < 0.1 {
            if highlightPreservation == "raw" || shadowPreservation == "raw" {
                return "raw"
            }
            return "balanced"
        }

        // If RAW is underexposed but preserves highlights, and JPEG is properly exposed,
        // consider JPEG better for general use but RAW better for recovery
        if jpegMean > rawMean + 0.15 && highlightPreservation == "raw" {
            return "balanced"  // Each has strengths
        }

        // If RAW is overexposed and JPEG is balanced, JPEG is better
        if rawMean > jpegMean + 0.15 {
            return "jpeg"
        }

        // Default to RAW for recovery potential
        return "raw"
    }

    /// Suggest recovery amounts based on exposure comparison.
    nonisolated private static func suggestRecoveryAmounts(
        rawHist: HistogramData,
        jpegHist: HistogramData,
        highlightPreservation: String,
        shadowPreservation: String
    ) -> (highlightRecovery: Float, shadowLift: Float) {
        var highlightRecovery: Float = 0.0
        var shadowLift: Float = 0.0

        // If RAW preserves highlights better, suggest recovery
        if highlightPreservation == "raw" {
            // Measure how much recovery might help
            let rawBlown = rawHist.luma[250...].reduce(0, +)
            let jpegBlown = jpegHist.luma[250...].reduce(0, +)

            // If JPEG is cleaner, RAW benefits from recovery
            if jpegBlown < rawBlown {
                // Linear scale: 10% blown → 0.5 recovery, 20% blown → 1.0 recovery
                highlightRecovery = min(1.0, max(0.0, (rawBlown - 0.1) / 0.1))
            }
        }

        // If RAW preserves shadows better, suggest lift
        if shadowPreservation == "raw" {
            // Measure how much lift might help
            let rawCrushed = rawHist.luma[0...10].reduce(0, +)
            let jpegCrushed = jpegHist.luma[0...10].reduce(0, +)

            // If JPEG shows cleaner shadows, RAW benefits from lift
            if jpegCrushed < rawCrushed {
                shadowLift = min(1.0, max(0.0, (rawCrushed - 0.1) / 0.1))
            }
        }

        return (highlightRecovery, shadowLift)
    }

    /// Generate a user-friendly analysis message.
    nonisolated private static func generateAnalysisMessage(
        betterExposure: String,
        highlightPreservation: String,
        shadowPreservation: String,
        suggestedRecovery: Float,
        suggestedLift: Float
    ) -> String {
        var parts: [String] = []

        // Overall exposure assessment
        switch betterExposure {
        case "raw":
            parts.append("RAW has more recovery potential")
        case "jpeg":
            parts.append("JPEG has cleaner, more balanced exposure")
        case "balanced":
            parts.append("Both versions have strengths in different areas")
        default:
            parts.append("Exposures are similar")
        }

        // Highlight preservation
        if highlightPreservation == "raw" {
            parts.append("RAW preserves highlight detail")
            if suggestedRecovery > 0.5 {
                parts.append("Strong recovery potential in highlights")
            } else if suggestedRecovery > 0 {
                parts.append("Some highlight recovery possible")
            }
        } else if highlightPreservation == "jpeg" {
            parts.append("JPEG has cleaner highlights")
        }

        // Shadow preservation
        if shadowPreservation == "raw" {
            parts.append("RAW preserves shadow detail")
            if suggestedLift > 0.5 {
                parts.append("Strong shadow recovery potential")
            } else if suggestedLift > 0 {
                parts.append("Some shadow detail recoverable")
            }
        } else if shadowPreservation == "jpeg" {
            parts.append("JPEG shows cleaner shadows")
        }

        return parts.joined(separator: " | ")
    }

    /// Calculate mean brightness from histogram (0.0…1.0).
    nonisolated private static func calculateMeanBrightness(_ histogram: HistogramData) -> Float {
        var sum: Float = 0
        var count: Float = 0

        for i in 0..<256 {
            sum += Float(i) / 255.0 * histogram.luma[i]
            count += histogram.luma[i]
        }

        return count > 0 ? sum / count : 0.5
    }
}
