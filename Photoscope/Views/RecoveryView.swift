//
//  RecoveryView.swift
//  Photoscope
//
//  UI controls for RAW highlight and shadow recovery.
//  Features clipping detection, auto-recovery suggestions, and exposure fusion display.

import SwiftUI

struct RecoverySection: View {
    @ObservedObject var appState: AppState
    @Binding var colorAdj: ColorAdjustments

    /// Whether recovery is available for RAW files decoded from raw sensor data.
    var isRecoveryAvailable: Bool {
        appState.selectedPhoto?.isRAW == true && appState.rawDecodeMode.isRawSensorData
    }

    private var hasRAWMetadata: Bool {
        appState.currentRAWMetadata.isValid
    }

    private var unavailableRecoveryMessage: String {
        guard appState.selectedPhoto?.isRAW == true else {
            return "Recovery only available for RAW files"
        }

        if !appState.rawDecodeMode.isRawSensorData {
            if appState.rawDecodeMode == .embeddedPreview {
                return "Recovery disabled: using embedded preview, so highlights are already baked in"
            }
            return "Recovery disabled: using \(appState.rawDecodeMode.label)"
        }

        return "Recovery unavailable"
    }

    /// Whether auto-recovery is suggested (significant clipping detected)
    var shouldSuggestAutoRecovery: Bool {
        guard let exposure = appState.exposureAnalysis else { return false }
        return (exposure.highlightClippingPercentage > 0.02 || exposure.shadowClippingPercentage > 0.02)
            && colorAdj.highlightRecovery < 0.1 && colorAdj.shadowLift < 0.1
    }

    @State private var showAdvanced = false
    @State private var showClippingHelp = false

    var body: some View {
        VStack(spacing: 0) {
            // ── Header ──────────────────────────────────────────────────────
            HStack {
                HStack(spacing: 8) {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.blue)
                        .opacity(isRecoveryActive ? 1.0 : 0.4)

                    Text("Recovery")
                        .font(.system(size: 13, weight: .semibold))
                }

                Spacer()

                // Active indicator
                if isRecoveryActive {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(Color.blue)
                            .frame(width: 8, height: 8)
                        Text("Active")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.blue)
                    }
                }

                // Reset button
                if isRecoveryActive {
                    Button(action: resetRecovery) {
                        Text("Reset")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.blue)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(Color(.controlBackgroundColor))

            // Source mode indicator
            if appState.selectedPhoto?.isRAW == true {
                HStack(spacing: 6) {
                    Text("RAW Decode:")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.secondary)

                    Text(appState.rawDecodeMode.label)
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundColor(appState.rawDecodeMode.isRawSensorData ? .green : .orange)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color(.controlBackgroundColor).opacity(0.5))
            }

            if isRecoveryAvailable {
                VStack(spacing: 12) {
                    // ── Clipping Warning ────────────────────────────────────
                    if let exposure = appState.exposureAnalysis {
                        if exposure.highlightsClipped || exposure.shadowsCrushed {
                            ClippingWarningView(exposure: exposure)
                        }
                    }

                    // ── Recovery Preset Selector ────────────────────────────
                    RecoveryPresetSelector(
                        appState: appState,
                        colorAdj: $colorAdj
                    )

                    // ── Auto-Recovery Suggestion ────────────────────────────
                    if shouldSuggestAutoRecovery {
                        AutoRecoverySuggestionView(
                            appState: appState,
                            colorAdj: $colorAdj
                        )
                    }

                    // ── Highlight Recovery Slider ───────────────────────────
                    VStack(spacing: 6) {
                        HStack {
                            Text("Highlight Recovery")
                                .font(.system(size: 12, weight: .medium))
                            Spacer()
                            Text(String(format: "%.0f%%", colorAdj.highlightRecovery * 100))
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.blue)
                                .frame(width: 45, alignment: .trailing)
                        }

                        Slider(value: $colorAdj.highlightRecovery, in: 0...1)
                            .tint(.blue)
                    }

                    // ── Shadow Lift Slider ──────────────────────────────────
                    VStack(spacing: 6) {
                        HStack {
                            Text("Shadow Lift")
                                .font(.system(size: 12, weight: .medium))
                            Spacer()
                            Text(String(format: "%.0f%%", colorAdj.shadowLift * 100))
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.blue)
                                .frame(width: 45, alignment: .trailing)
                        }

                        Slider(value: $colorAdj.shadowLift, in: 0...1)
                            .tint(.blue)
                    }

                    // ── Exposure Fusion Info ────────────────────────────────
                    if let fusion = appState.exposureFusionAnalysis, fusion.hasSidecar {
                        Divider()
                            .padding(.vertical, 4)

                        ExposureFusionView(fusion: fusion)
                    }

                    // ── Advanced Options Toggle ─────────────────────────────
                    if #available(macOS 13.0, *) {
                        DisclosureGroup("Advanced", isExpanded: $showAdvanced) {
                            VStack(spacing: 12) {
                                RecoveryAdvancedControls(
                                    appState: appState,
                                    colorAdj: $colorAdj
                                )
                            }
                            .padding(.vertical, 8)
                        }
                        .font(.system(size: 11, weight: .medium))
                        .tint(.blue)
                    }

                    // ── Help Text ───────────────────────────────────────────
                    Text(hasRAWMetadata
                         ? "RAW sensor data and capture metadata are active for recovery."
                         : "RAW sensor data is active; using conservative recovery defaults because capture metadata is incomplete.")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                        .lineLimit(3)
                }
                .padding(12)
            } else {
                // ── Recovery Unavailable Message ────────────────────────────
                VStack(spacing: 8) {
                    HStack {
                        Image(systemName: "info.circle")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)

                        Text(unavailableRecoveryMessage)
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)

                        Spacer()
                    }
                }
                .padding(12)
                .background(Color(.controlBackgroundColor).opacity(0.5))
            }
        }
    }

    // MARK: - Computed Properties

    var isRecoveryActive: Bool {
        colorAdj.highlightRecovery > 0.001 || colorAdj.shadowLift > 0.001
    }

    // MARK: - Methods

    private func resetRecovery() {
        colorAdj.highlightRecovery = 0.0
        colorAdj.shadowLift = 0.0
    }
}

// MARK: - Clipping Warning View

struct ClippingWarningView: View {
    let exposure: ExposureAnalysis

    var body: some View {
        VStack(spacing: 8) {
            if exposure.highlightsClipped {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundColor(.orange)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Blown Highlights Detected")
                            .font(.system(size: 11, weight: .semibold))

                        Text(String(format: "%.1f%% of image clipped", exposure.highlightClippingPercentage * 100))
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }

                    Spacer()
                }
            }

            if exposure.shadowsCrushed {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundColor(.orange)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Crushed Shadows Detected")
                            .font(.system(size: 11, weight: .semibold))

                        Text(String(format: "%.1f%% of image clipped", exposure.shadowClippingPercentage * 100))
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }

                    Spacer()
                }
            }
        }
        .padding(10)
        .background(Color.orange.opacity(0.1))
        .cornerRadius(6)
    }
}

// MARK: - Auto-Recovery Suggestion View

struct AutoRecoverySuggestionView: View {
    @ObservedObject var appState: AppState
    @Binding var colorAdj: ColorAdjustments

    var suggestedValues: (highlight: Double, shadow: Double)? {
        guard let exposure = appState.exposureAnalysis else { return nil }

        let presetID = appState.selectedRecoveryPreset
        let preset = RecoveryPresets.preset(withID: presetID) ?? RecoveryPresets.builtIn[1]

        let (highlight, shadow) = RecoveryPresets.apply(
            preset,
            suggestedHighlightRecovery: exposure.suggestedHighlightRecovery,
            suggestedShadowLift: exposure.suggestedShadowLift
        )

        return (highlight, shadow)
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "lightbulb.fill")
                    .font(.system(size: 12))
                    .foregroundColor(.blue)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Suggested Recovery Available")
                        .font(.system(size: 11, weight: .semibold))

                    if let exposure = appState.exposureAnalysis {
                        Text(exposure.clippingReason)
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                            .lineLimit(2)
                    }

                    // Show what will be applied with current preset
                    if let suggested = suggestedValues {
                        HStack(spacing: 12) {
                            Text(String(format: "HL: %.0f%%", suggested.highlight * 100))
                                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                            Text(String(format: "SH: %.0f%%", suggested.shadow * 100))
                                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        }
                        .foregroundColor(.blue)
                    }
                }

                Spacer()

                Button(action: applyAutoRecovery) {
                    Text("Apply")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.blue)
                        .cornerRadius(4)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(10)
        .background(Color.blue.opacity(0.1))
        .cornerRadius(6)
    }

    private func applyAutoRecovery() {
        guard let exposure = appState.exposureAnalysis else { return }

        // Get the selected preset and apply it with multipliers
        let presetID = appState.selectedRecoveryPreset
        let preset = RecoveryPresets.preset(withID: presetID) ?? RecoveryPresets.builtIn[1] // Default to Balanced

        let (highlightRecovery, shadowLift) = RecoveryPresets.apply(
            preset,
            suggestedHighlightRecovery: exposure.suggestedHighlightRecovery,
            suggestedShadowLift: exposure.suggestedShadowLift
        )

        colorAdj.highlightRecovery = highlightRecovery
        colorAdj.shadowLift = shadowLift
    }
}

// MARK: - Exposure Fusion View

struct ExposureFusionView: View {
    let fusion: ExposureFusionAnalysis

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "rectangle.2.swap")
                    .font(.system(size: 12))
                    .foregroundColor(.blue)

                VStack(alignment: .leading, spacing: 4) {
                    Text("JPEG Sidecar Comparison")
                        .font(.system(size: 11, weight: .semibold))

                    Text(fusion.analysis)
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                        .lineLimit(3)
                }

                Spacer()
            }
        }
        .padding(10)
        .background(Color.blue.opacity(0.05))
        .cornerRadius(6)
    }
}

// MARK: - Advanced Controls

struct RecoveryAdvancedControls: View {
    @ObservedObject var appState: AppState
    @Binding var colorAdj: ColorAdjustments

    var body: some View {
        VStack(spacing: 12) {
            // Show current exposure quality
            if let exposure = appState.exposureAnalysis {
                HStack {
                    Text("Exposure Quality:")
                        .font(.system(size: 11, weight: .medium))
                    Spacer()
                    Text(exposure.exposureQuality.rawValue.capitalized)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(qualityColor(exposure.exposureQuality))
                }
                .padding(8)
                .background(Color(.controlBackgroundColor))
                .cornerRadius(4)
            }

            // Show ISO detection information
            if let iso = appState.nativeISO {
                HStack {
                    Text("ISO:")
                        .font(.system(size: 11, weight: .medium))
                    Spacer()
                    Text("\(iso)")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundColor(.secondary)
                }

                // Show ISO source with badge
                if let source = appState.isoSource {
                    HStack {
                        Text("ISO Source:")
                            .font(.system(size: 11, weight: .medium))
                        Spacer()
                        Text(isoSourceLabel(source))
                            .font(.system(size: 9, weight: .semibold, design: .monospaced))
                            .foregroundColor(isoSourceColor(source))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(isoSourceColor(source).opacity(0.1))
                            .cornerRadius(3)
                    }
                }
            }

            // Show RAW metadata info
            let rawMeta = appState.currentRAWMetadata
            if rawMeta.isValid {
                Divider()
                    .padding(.vertical, 4)
            }

            if let whiteLevel = rawMeta.whiteLevel {
                HStack {
                    Text("White Level:")
                        .font(.system(size: 11, weight: .medium))
                    Spacer()
                    Text("\(whiteLevel)")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundColor(.secondary)
                }
            }

            if let blackLevel = rawMeta.blackLevel {
                HStack {
                    Text("Black Level:")
                        .font(.system(size: 11, weight: .medium))
                    Spacer()
                    Text("\(blackLevel)")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundColor(.secondary)
                }
            }

            // Show camera model if available
            if let model = rawMeta.cameraModel {
                HStack {
                    Text("Camera Model:")
                        .font(.system(size: 11, weight: .medium))
                    Spacer()
                    Text(model)
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }

            // Show lens information if available
            let cameraInfo = appState.currentEXIFMetadata.cameraInfo
            if cameraInfo.hasLensInfo {
                Divider()
                    .padding(.vertical, 4)

                if let lensModel = cameraInfo.lensModel {
                    HStack {
                        Text("Lens Model:")
                            .font(.system(size: 11, weight: .medium))
                        Spacer()
                        Text(lensModel)
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                }

                // Show shooting settings (focal length and aperture)
                if let focal = cameraInfo.focalLength, let aperture = cameraInfo.aperture {
                    HStack {
                        Text("Settings:")
                            .font(.system(size: 11, weight: .medium))
                        Spacer()
                        Text(String(format: "%.0f mm @ ƒ/%.1f", focal, aperture))
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundColor(.secondary)
                    }
                }

                // Show focal length range if available (for zoom lenses)
                if let minFocal = cameraInfo.focalLengthMin, let maxFocal = cameraInfo.focalLengthMax,
                   minFocal != maxFocal {
                    HStack {
                        Text("Focal Range:")
                            .font(.system(size: 11, weight: .medium))
                        Spacer()
                        Text(String(format: "%.0f–%.0f mm", minFocal, maxFocal))
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundColor(.secondary)
                    }
                }

                // Show aperture range if available
                if let minAperture = cameraInfo.minAperture, let maxAperture = cameraInfo.maxAperture,
                   minAperture != maxAperture {
                    HStack {
                        Text("Aperture Range:")
                            .font(.system(size: 11, weight: .medium))
                        Spacer()
                        Text(String(format: "ƒ/%.1f–ƒ/%.1f", maxAperture, minAperture))
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundColor(.secondary)
                    }
                }

                // Show lens corrections if applied
                if let profile = colorAdj.lensCorrectionProfile, colorAdj.applyLensCorrections {
                    Divider()
                        .padding(.vertical, 4)

                    HStack {
                        Text("Lens Correction:")
                            .font(.system(size: 11, weight: .medium))
                        Spacer()
                        HStack(spacing: 4) {
                            Text("Applied")
                                .font(.system(size: 9, weight: .semibold))
                            Text(profile.activeCorrectionsSummary)
                                .font(.system(size: 9, weight: .regular))
                        }
                        .foregroundColor(.green)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.green.opacity(0.1))
                        .cornerRadius(3)
                    }

                    // Show correction strength if not at 100%
                    if colorAdj.lensCorrectionStrength < 0.99 {
                        HStack {
                            Text("Strength:")
                                .font(.system(size: 11, weight: .medium))
                            Spacer()
                            Text(String(format: "%.0f%%", colorAdj.lensCorrectionStrength * 100))
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                .foregroundColor(.secondary)
                        }
                    }
                }

                // Show camera profile if applied
                if let profile = colorAdj.cameraProfile, colorAdj.applyCameraProfile {
                    Divider()
                        .padding(.vertical, 4)

                    HStack {
                        Text("Camera Profile:")
                            .font(.system(size: 11, weight: .medium))
                        Spacer()
                        HStack(spacing: 4) {
                            Text("Applied")
                                .font(.system(size: 9, weight: .semibold))
                            Text(profile.cameraMake + " " + profile.cameraModel)
                                .font(.system(size: 9, weight: .regular))
                        }
                        .foregroundColor(.blue)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.blue.opacity(0.1))
                        .cornerRadius(3)
                    }

                    // Show profile strength if not at 100%
                    if colorAdj.cameraProfileStrength < 0.99 {
                        HStack {
                            Text("Strength:")
                                .font(.system(size: 11, weight: .medium))
                            Spacer()
                            Text(String(format: "%.0f%%", colorAdj.cameraProfileStrength * 100))
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }

            // Show fusion analysis details if available
            if let fusion = appState.exposureFusionAnalysis, fusion.hasSidecar {
                Divider()
                    .padding(.vertical, 4)

                HStack {
                    Text("Highlights:")
                        .font(.system(size: 11, weight: .medium))
                    Spacer()
                    Text(fusion.highlightPreservation.capitalized)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.secondary)
                }

                HStack {
                    Text("Shadows:")
                        .font(.system(size: 11, weight: .medium))
                    Spacer()
                    Text(fusion.shadowPreservation.capitalized)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.secondary)
                }
            }
        }
    }

    private func qualityColor(_ quality: ExposureAnalysis.ExposureQuality) -> Color {
        switch quality {
        case .excellent:
            return .green
        case .good:
            return .blue
        case .acceptable:
            return .orange
        case .poor, .recoverable:
            return .orange
        }
    }

    private func isoSourceLabel(_ source: String) -> String {
        switch source {
        case "ISOSpeedRatings":
            return "EXIF Standard"
        case "RecommendedExposureIndex":
            return "EXIF Recommended"
        case "ExifTool-ISO":
            return "ExifTool ISO"
        case "ExifTool-PhotographicSensitivity":
            return "ExifTool Sensitivity"
        case "ExifTool-RecommendedExposureIndex":
            return "ExifTool Recommended"
        case "ExifTool-ExposureIndex":
            return "ExifTool Exposure"
        case "MakerNote:Nikon":
            return "Nikon MakerNote"
        case "MakerNote:Canon":
            return "Canon MakerNote"
        default:
            return source
        }
    }

    private func isoSourceColor(_ source: String) -> Color {
        switch source {
        case "ISOSpeedRatings":
            return .green  // Standard, most reliable
        case "RecommendedExposureIndex":
            return .blue   // Manufacturer-preferred, reliable
        case _ where source.starts(with: "ExifTool"):
            return .green
        case _ where source.starts(with: "MakerNote"):
            return .orange  // Extracted from binary, good but less standardized
        default:
            return .gray
        }
    }
}

// MARK: - Recovery Preset Selector

struct RecoveryPresetSelector: View {
    @ObservedObject var appState: AppState
    @Binding var colorAdj: ColorAdjustments

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text("Recovery Preset")
                    .font(.system(size: 11, weight: .medium))
                Spacer()
                Text(RecoveryPresets.preset(withID: appState.selectedRecoveryPreset)?.name ?? "Custom")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.blue)
            }

            Picker("Recovery Strategy", selection: $appState.selectedRecoveryPreset) {
                ForEach(RecoveryPresets.builtIn) { preset in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(preset.name)
                            .tag(preset.id)
                        Text(preset.description)
                            .font(.system(size: 9))
                            .foregroundColor(.secondary)
                    }
                    .tag(preset.id)
                }
            }
            .pickerStyle(.menu)
            .font(.system(size: 11))
        }
        .padding(10)
        .background(Color.blue.opacity(0.05))
        .cornerRadius(6)
    }
}

// MARK: - Preview

#if DEBUG
struct RecoveryView_Previews: PreviewProvider {
    static var previews: some View {
        VStack {
            RecoverySection(
                appState: AppState(),
                colorAdj: .constant(ColorAdjustments())
            )
            Spacer()
        }
        .padding()
        .frame(width: 300)
    }
}
#endif
