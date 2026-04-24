//
//  RecoveryPresets.swift
//  Photoscope
//
//  Pre-configured recovery strength profiles for different use cases.
//  Users can choose a recovery philosophy matching their editing style.

import Foundation

/// Recovery strategy profiles that apply suggested values with different aggressiveness.
struct RecoveryPreset: Identifiable, Equatable {
    let id: String
    let name: String
    let description: String

    /// Multiplier applied to suggested highlight recovery (0.5 = conservative, 1.0 = full, 1.5 = aggressive)
    let highlightRecoveryMultiplier: Float

    /// Multiplier applied to suggested shadow lift (0.5 = conservative, 1.0 = full, 1.5 = aggressive)
    let shadowLiftMultiplier: Float

    /// Whether to apply automatically when clipping is detected
    let autoApplyOnClipping: Bool
}

/// Manages recovery presets - both built-in and user-created.
enum RecoveryPresets {

    /// Built-in recovery presets
    static let builtIn: [RecoveryPreset] = [
        RecoveryPreset(
            id: "conservative",
            name: "Conservative",
            description: "Apply 50% of suggested recovery - preserves original look",
            highlightRecoveryMultiplier: 0.5,
            shadowLiftMultiplier: 0.5,
            autoApplyOnClipping: false
        ),

        RecoveryPreset(
            id: "balanced",
            name: "Balanced",
            description: "Apply full suggested recovery - best for most photos",
            highlightRecoveryMultiplier: 1.0,
            shadowLiftMultiplier: 1.0,
            autoApplyOnClipping: false
        ),

        RecoveryPreset(
            id: "aggressive",
            name: "Aggressive",
            description: "Apply 150% of suggested recovery - maximum detail recovery",
            highlightRecoveryMultiplier: 1.5,
            shadowLiftMultiplier: 1.5,
            autoApplyOnClipping: false
        ),

        RecoveryPreset(
            id: "custom",
            name: "Custom",
            description: "Manual recovery control - adjust sliders individually",
            highlightRecoveryMultiplier: 1.0,
            shadowLiftMultiplier: 1.0,
            autoApplyOnClipping: false
        )
    ]

    /// Get a preset by ID
    static func preset(withID id: String) -> RecoveryPreset? {
        builtIn.first { $0.id == id }
    }

    /// Apply a recovery preset with suggested values
    ///
    /// - Parameters:
    ///   - preset: The preset to apply
    ///   - suggestedHighlightRecovery: Suggested highlight recovery strength (0.0…1.0)
    ///   - suggestedShadowLift: Suggested shadow lift strength (0.0…1.0)
    ///
    /// - Returns: Tuple of (highlightRecovery, shadowLift) ready to apply
    static func apply(
        _ preset: RecoveryPreset,
        suggestedHighlightRecovery: Float,
        suggestedShadowLift: Float
    ) -> (highlightRecovery: Double, shadowLift: Double) {
        let highlightRecovery = min(1.0, Double(suggestedHighlightRecovery * preset.highlightRecoveryMultiplier))
        let shadowLift = min(1.0, Double(suggestedShadowLift * preset.shadowLiftMultiplier))

        return (highlightRecovery, shadowLift)
    }
}
