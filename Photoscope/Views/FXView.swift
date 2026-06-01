//
//  FXView.swift
//  Photoscope
//
//  Creative effects panel: Blur · Sharpen · Bloom · Film Grain · Chromatic Aberration.
//  All effects are Core Image / Metal-backed (CIContext with useSoftwareRenderer: false).

import SwiftUI

// MARK: - FX section (collapsible, embedded in ColorCorrectionView's ScrollView)

struct FXSection: View {
    @Binding var fx: FXSettings
    @State private var expanded = false

    var body: some View {
        VStack(spacing: 0) {
            // Header / toggle
            Button {
                withAnimation(.easeInOut(duration: 0.18)) { expanded.toggle() }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: expanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundStyle(.tertiary)
                    Text("FX")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.tertiary)
                    if !fx.isIdentity {
                        // Active indicator dot
                        Circle()
                            .fill(PhotoscopeTheme.accent)
                            .frame(width: 5, height: 5)
                    }
                    Spacer()
                    if !fx.isIdentity {
                        Button("Reset") { withAnimation { fx = FXSettings() } }
                            .font(.system(size: 9))
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.top, 8)
                .padding(.bottom, expanded ? 2 : 6)
            }
            .buttonStyle(.plain)

            if expanded {
                VStack(spacing: 0) {

                    // ── Blur ─────────────────────────────────────────────────
                    FXGroupHeader("Blur & Sharpen")
                    FXSlider("Gaussian Blur",
                             value: $fx.blurRadius,
                             range: 0...20,
                             format: "%.1f px",
                             icon: "aqi.low")
                    FXSlider("Sharpen",
                             value: $fx.sharpenAmount,
                             range: 0...2,
                             icon: "aqi.high")

                    FXDivider()

                    // ── Bloom ─────────────────────────────────────────────────
                    FXGroupHeader("Bloom")
                    FXSlider("Intensity",
                             value: $fx.bloomIntensity,
                             range: 0...1,
                             icon: "sun.max")
                    FXSlider("Radius",
                             value: $fx.bloomRadius,
                             range: 2...30,
                             format: "%.0f px",
                             icon: "circle.dashed")

                    FXDivider()

                    // ── Film Grain ────────────────────────────────────────────
                    FXGroupHeader("Film Grain")
                    FXSlider("Amount",
                             value: $fx.grainAmount,
                             range: 0...1,
                             icon: "camera.filters")
                    FXSlider("Size",
                             value: $fx.grainSize,
                             range: 0.5...3,
                             format: "%.1f×",
                             icon: "squareshape.dotted.squareshape")
                    FXSlider("Color",
                             value: $fx.grainChroma,
                             range: 0...1,
                             icon: "circle.hexagongrid")

                    FXDivider()

                    // ── Chromatic Aberration ──────────────────────────────────
                    FXGroupHeader("Chromatic Aberration")
                    FXSlider("Amount",
                             value: $fx.chromaticAberration,
                             range: 0...15,
                             format: "%.1f px",
                             icon: "rays")
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
                .padding(.bottom, 6)
            }
        }
    }
}

// MARK: - Sub-views

private struct FXGroupHeader: View {
    let title: String
    init(_ t: String) { title = t }
    var body: some View {
        Text(title)
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(.tertiary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 8)
            .padding(.top, 6)
            .padding(.bottom, 1)
    }
}

private struct FXDivider: View {
    var body: some View { HairlineDivider().padding(.horizontal, 8).padding(.top, 2) }
}

struct FXSlider: View {
    let label:  String
    @Binding var value: Double
    let range:  ClosedRange<Double>
    var format: String = "%.2f"
    var icon:   String = ""

    init(_ label: String,
         value: Binding<Double>,
         range: ClosedRange<Double>,
         format: String = "%.2f",
         icon: String = "") {
        self.label  = label
        self._value = value
        self.range  = range
        self.format = format
        self.icon   = icon
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                if !icon.isEmpty {
                    Image(systemName: icon)
                        .font(.system(size: 9))
                        .foregroundStyle(.tertiary)
                        .frame(width: 12)
                }
                Text(label).font(.system(size: 11))
                Spacer()
                Text(String(format: format, value))
                    .font(.system(size: 10).monospacedDigit())
                    .foregroundStyle(value == range.lowerBound ? .tertiary : .primary)
                    .frame(width: 52, alignment: .trailing)
            }
            Slider(value: $value, in: range)
                .controlSize(.small)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
    }
}
