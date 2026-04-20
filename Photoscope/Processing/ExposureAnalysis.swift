//
//  ExposureAnalysis.swift
//  Photoscope
//
//  Analyzes exposure quality and clipping in images, with special support for RAW files.
//  Detects blown highlights and crushed shadows, suggesting appropriate recovery.

import Foundation

/// Analysis results for exposure and clipping issues in an image.
struct ExposureAnalysis: Equatable, Codable {
    /// Whether any channel has significant clipping (blown highlights).
    var highlightsClipped: Bool = false

    /// Percentage of image with clipped highlights (0.0…1.0).
    var highlightClippingPercentage: Float = 0.0

    /// Suggested highlight recovery strength (0.0…1.0).
    /// 0.0 = no recovery needed, 1.0 = maximum recovery recommended.
    var suggestedHighlightRecovery: Float = 0.0

    /// Whether shadows are crushed (crushed blacks).
    var shadowsCrushed: Bool = false

    /// Percentage of image with crushed shadows (0.0…1.0).
    var shadowClippingPercentage: Float = 0.0

    /// Suggested shadow lift strength (0.0…1.0).
    /// 0.0 = no lift needed, 1.0 = maximum lift recommended.
    var suggestedShadowLift: Float = 0.0

    /// Overall exposure quality assessment.
    enum ExposureQuality: String, Codable {
        case excellent        // No clipping
        case good            // Minimal clipping (<2%)
        case acceptable      // Moderate clipping (2-5%)
        case poor            // Significant clipping (>5%)
        case recoverable     // Severe clipping but potentially recoverable via RAW metadata
    }

    /// Overall quality of the exposure.
    var exposureQuality: ExposureQuality = .excellent

    /// Whether the image is worth attempting recovery (RAW with metadata).
    var isRecoverable: Bool = false

    /// Reason for clipping (helpful for user messaging).
    var clippingReason: String = ""
}

/// Analyzes histogram data against sensor metadata to detect clipping and suggest recovery.
enum ExposureAnalyzer {

    /// Analyze histogram data and optionally RAW metadata to assess exposure.
    ///
    /// - Parameters:
    ///   - histogram: Histogram data from ScopeAnalyzer
    ///   - rawMetadata: Optional RAW metadata including WhiteLevel and BlackLevel
    ///   - isRaw: Whether the source image is a RAW file
    ///
    /// - Returns: ExposureAnalysis with clipping assessment and recovery suggestions
    static func analyze(
        histogram: HistogramData,
        rawMetadata: RAWMetadata? = nil,
        isRaw: Bool = false
    ) -> ExposureAnalysis {
        var analysis = ExposureAnalysis()

        // Determine clipping thresholds
        let whiteThreshold = rawMetadata?.whiteLevel.map { Float($0) / 65535.0 } ?? 0.95
        let blackThreshold = rawMetadata?.blackLevel.map { Float($0) / 65535.0 } ?? 0.05

        // Analyze highlights (blown exposure)
        let highlightClipping = analyzeHighlightClipping(
            histogram: histogram,
            threshold: whiteThreshold
        )
        analysis.highlightsClipped = highlightClipping.isClipped
        analysis.highlightClippingPercentage = highlightClipping.percentage
        analysis.suggestedHighlightRecovery = highlightClipping.suggestedRecovery
        analysis.isRecoverable = isRaw && rawMetadata?.whiteLevel != nil

        // Analyze shadows (crushed blacks)
        let shadowClipping = analyzeShadowClipping(
            histogram: histogram,
            threshold: blackThreshold
        )
        analysis.shadowsCrushed = shadowClipping.isClipped
        analysis.shadowClippingPercentage = shadowClipping.percentage
        analysis.suggestedShadowLift = shadowClipping.suggestedRecovery

        // Determine overall quality
        let totalClipping = analysis.highlightClippingPercentage + analysis.shadowClippingPercentage
        analysis.exposureQuality = determineQuality(
            highlightClipping: analysis.highlightClippingPercentage,
            shadowClipping: analysis.shadowClippingPercentage,
            isRecoverable: analysis.isRecoverable
        )

        // Generate helpful messaging
        analysis.clippingReason = generateClippingReason(
            highlights: analysis.highlightsClipped,
            shadows: analysis.shadowsCrushed,
            isRaw: isRaw,
            isRecoverable: analysis.isRecoverable
        )

        return analysis
    }

    // MARK: - Private Analysis Methods

    /// Analyze highlight clipping (blown highlights) in the histogram.
    private static func analyzeHighlightClipping(
        histogram: HistogramData,
        threshold: Float
    ) -> (isClipped: Bool, percentage: Float, suggestedRecovery: Float) {
        // Check all channels for clipping in the highlight region
        let thresholdBin = max(1, Int(threshold * 255))

        // Count pixels in the extreme highlight region (beyond threshold)
        var redClipped: Float = 0, greenClipped: Float = 0, blueClipped: Float = 0
        var lumaClipped: Float = 0

        for i in thresholdBin..<256 {
            redClipped += histogram.red[i]
            greenClipped += histogram.green[i]
            blueClipped += histogram.blue[i]
            lumaClipped += histogram.luma[i]
        }

        // Use the worst channel (most clipped)
        let clippedPercentage = max(redClipped, greenClipped, blueClipped)

        // Determine if clipping is significant
        let isClipped = clippedPercentage > 0.01  // > 1%

        // Calculate suggested recovery strength based on clipping severity
        // Linear mapping: 1% → 0.2x recovery, 10% → 1.0x recovery
        let suggestedRecovery = min(1.0, max(0.0, (clippedPercentage - 0.01) / 0.09))

        return (isClipped, clippedPercentage, Float(suggestedRecovery))
    }

    /// Analyze shadow clipping (crushed blacks) in the histogram.
    private static func analyzeShadowClipping(
        histogram: HistogramData,
        threshold: Float
    ) -> (isClipped: Bool, percentage: Float, suggestedRecovery: Float) {
        // Check all channels for clipping in the shadow region
        let thresholdBin = min(254, Int(threshold * 255))

        // Count pixels in the extreme shadow region (below threshold)
        var redClipped: Float = 0, greenClipped: Float = 0, blueClipped: Float = 0
        var lumaClipped: Float = 0

        for i in 0...thresholdBin {
            redClipped += histogram.red[i]
            greenClipped += histogram.green[i]
            blueClipped += histogram.blue[i]
            lumaClipped += histogram.luma[i]
        }

        // Use the worst channel (most clipped)
        let clippedPercentage = max(redClipped, greenClipped, blueClipped)

        // Determine if clipping is significant
        let isClipped = clippedPercentage > 0.01  // > 1%

        // Calculate suggested recovery strength based on clipping severity
        let suggestedRecovery = min(1.0, max(0.0, (clippedPercentage - 0.01) / 0.09))

        return (isClipped, clippedPercentage, Float(suggestedRecovery))
    }

    /// Determine overall exposure quality based on clipping amounts.
    private static func determineQuality(
        highlightClipping: Float,
        shadowClipping: Float,
        isRecoverable: Bool
    ) -> ExposureAnalysis.ExposureQuality {
        let totalClipping = highlightClipping + shadowClipping

        if totalClipping < 0.01 {
            return .excellent
        } else if totalClipping < 0.02 {
            return .good
        } else if totalClipping < 0.05 {
            return .acceptable
        } else if isRecoverable {
            return .recoverable
        } else {
            return .poor
        }
    }

    /// Generate a user-friendly explanation of the clipping situation.
    private static func generateClippingReason(
        highlights: Bool,
        shadows: Bool,
        isRaw: Bool,
        isRecoverable: Bool
    ) -> String {
        if !highlights && !shadows {
            return "Excellent exposure with no clipping detected"
        }

        var parts: [String] = []

        if highlights {
            if isRecoverable {
                parts.append("Highlights blown but potentially recoverable via RAW data")
            } else {
                parts.append("Blown highlights (may be unrecoverable)")
            }
        }

        if shadows {
            if isRaw {
                parts.append("Crushed shadows (consider shadow lift adjustment)")
            } else {
                parts.append("Crushed shadows (limited recovery on JPEG)")
            }
        }

        return parts.joined(separator: ", ")
    }
}
