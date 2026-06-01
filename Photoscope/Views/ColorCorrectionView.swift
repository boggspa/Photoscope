//
//  ColorCorrectionView.swift
//  Photoscope
//

import SwiftUI

extension Notification.Name {
    static let photoscopeWhiteBalancePickRequested = Notification.Name("photoscopeWhiteBalancePickRequested")
}

struct ColorCorrectionView: View {
    @EnvironmentObject var appState: AppState
    @State private var actionStatus: String?
    @State private var actionStatusToken = 0
    @State private var showingPasteConfirmation = false
    @State private var showingResetConfirmation = false

    /// Binding that routes to the active layer's adjustments or to the base.
    private var activeAdj: Binding<ColorAdjustments> {
        Binding(
            get: { appState.activeAdjustments },
            set: { appState.activeAdjustments = $0 }
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            // ── Header ───────────────────────────────────────────────────────
            HStack(spacing: 6) {
                Text(appState.selectedLayerID == nil ? "Base" : (appState.selectedLayer?.name ?? "Layer"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if let actionStatus {
                    Text(actionStatus)
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(
                            Capsule()
                                .fill(Color.accentColor.opacity(0.14))
                        )
                        .transition(.opacity.combined(with: .scale(scale: 0.92)))
                        .help(actionStatus)
                }
                // Copy adjustments to clipboard
                Button {
                    appState.copyAdjustments()
                    showActionStatus("Copied")
                } label: {
                    Image(systemName: "doc.on.doc")
                }
                .buttonStyle(.plain)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .help("Copy all adjustments from this photo")

                // Paste adjustments from clipboard
                Button {
                    showingPasteConfirmation = true
                } label: {
                    Image(systemName: "doc.on.clipboard")
                }
                .buttonStyle(.plain)
                .font(.system(size: 11))
                .foregroundStyle(appState.adjustmentClipboard != nil ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(Color.secondary.opacity(0.4)))
                .disabled(appState.adjustmentClipboard == nil)
                .help(appState.adjustmentClipboard == nil ? "Copy adjustments before pasting" : "Paste copied adjustments after confirmation")

                Divider().frame(height: 12)

                Button("Reset") {
                    showingResetConfirmation = true
                }
                .buttonStyle(.plain)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .help("Reset all adjustments after confirmation")
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(PhotoscopeTheme.headerFill)
            .confirmationDialog("Paste copied adjustments?",
                                isPresented: $showingPasteConfirmation,
                                titleVisibility: .visible) {
                Button("Paste Adjustments") {
                    withAnimation { appState.pasteAdjustments() }
                    showActionStatus("Pasted")
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This replaces the current adjustment values.")
            }
            .confirmationDialog("Reset adjustments?",
                                isPresented: $showingResetConfirmation,
                                titleVisibility: .visible) {
                Button("Reset Adjustments", role: .destructive) {
                    withAnimation { appState.activeAdjustments = ColorAdjustments() }
                    showActionStatus("Reset")
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This returns the current adjustments to their defaults.")
            }

            HairlineDivider()

            ScrollView {
                VStack(spacing: 0) {

                    // ── Transform ────────────────────────────────────────────
                    TransformSection(transform: activeAdj.transform)
                    SectionDivider()

                    // ── Mask editor (correction layers only) ─────────────────
                    if appState.selectedLayerID != nil {
                        MaskEditorSection()
                        SectionDivider()
                    }

                    // ── Tone ─────────────────────────────────────────────────
                    GroupHeader("Tone")
                    ParamSlider("Brightness",
                                value: activeAdj.brightness,
                                range: -1...1)
                    ISOPickerRow(iso: activeAdj.iso)
                    ParamSlider("Contrast",
                                value: activeAdj.contrast,
                                range: 0.5...2.0)
                    ParamSlider("White Balance",
                                value: activeAdj.whiteBalance,
                                range: 2000...12000,
                                unit: "K", format: "%.0f")
                    ParamSlider("Tint",
                                value: activeAdj.tint,
                                range: -150...150,
                                format: "%.0f")
                    WhiteBalancePickerRow {
                        NotificationCenter.default.post(name: .photoscopeWhiteBalancePickRequested, object: nil)
                        showActionStatus("Pick WB")
                    }

                    SectionDivider()

                    // ── Range ────────────────────────────────────────────────
                    GroupHeader("Range")
                    ParamSlider("Highlights",
                                value: activeAdj.highlights,
                                range: -1...1)
                    ParamSlider("Mids",
                                value: activeAdj.mids,
                                range: -1...1)
                    ParamSlider("Shadows",
                                value: activeAdj.shadows,
                                range: -1...1)

                    SectionDivider()

                    // ── Recovery ─────────────────────────────────────────────
                    // RAW highlight/shadow recovery (only on base, not on correction layers)
                    if appState.selectedLayerID == nil {
                        RecoverySection(appState: appState, colorAdj: activeAdj)
                        SectionDivider()
                    }

                    // ── Colour ───────────────────────────────────────────────
                    GroupHeader("Colour")
                    ParamSlider("Vibrance",
                                value: activeAdj.vibrance,
                                range: -1...1)
                    ParamSlider("Saturation",
                                value: activeAdj.saturation,
                                range: 0...2)

                    SectionDivider()

                    // ── Hue vs Hue ───────────────────────────────────────────
                    HueVsHueSection(hvh: activeAdj.hueVsHue)

                    SectionDivider()

                    // ── Curves ───────────────────────────────────────────────
                    CurvesSection(curves: activeAdj.curves)

                    SectionDivider()

                    // ── Finish ───────────────────────────────────────────────
                    GroupHeader("Finish")
                    ParamSlider("Vignette",
                                value: activeAdj.vignette,
                                range: 0...2)
                    GroupHeader("Noise Reduction")
                    ParamSlider("Luma",
                                value: activeAdj.noiseReduction,
                                range: 0...1)
                    ParamSlider("Chroma",
                                value: activeAdj.chromaNoiseReduction,
                                range: 0...1)

                    SectionDivider()

                    // ── Color Grading ──────────────────────────────────────
                    SplitToneSection(splitTone: activeAdj.splitTone)

                    SectionDivider()

                    // ── FX ───────────────────────────────────────────────────
                    FXSection(fx: activeAdj.fx)

                    SectionDivider()

                    // ── Film Emulation ───────────────────────────────────────
                    FilmEmulationSection(fx: activeAdj.fx)
                }
                .padding(.bottom, 8)
            }
        }
        .background(PhotoscopeTheme.panelFill.opacity(0.78))
    }

    private func showActionStatus(_ message: String) {
        actionStatusToken += 1
        let token = actionStatusToken

        withAnimation(.easeOut(duration: 0.16)) {
            actionStatus = message
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
            guard token == actionStatusToken else { return }
            withAnimation(.easeIn(duration: 0.18)) {
                actionStatus = nil
            }
        }
    }
}

// MARK: - Mask editor section

private struct MaskEditorSection: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        // Guard with .contains so the view disappears before any binding fires
        // on a stale index (e.g. during photo switch that clears correctionLayers).
        if let id = appState.selectedLayerID,
           appState.correctionLayers.contains(where: { $0.id == id }) {
            MaskEditorContent(layer: Binding(
                get: {
                    // Re-resolve index on every access — never cache it.
                    appState.correctionLayers.first(where: { $0.id == id })
                        ?? CorrectionLayer(name: "")
                },
                set: { newValue in
                    if let i = appState.correctionLayers.firstIndex(where: { $0.id == id }) {
                        appState.correctionLayers[i] = newValue
                    }
                }
            ))
        }
    }
}

private struct WhiteBalancePickerRow: View {
    let onPick: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Button {
                onPick()
            } label: {
                Label("Pick WB", systemImage: "eyedropper.halffull")
                    .labelStyle(.titleAndIcon)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .help("Enter white-balance pick mode, then click a neutral area in the image")

            Text("Click neutral grey/white in the image")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
    }
}

private struct MaskEditorContent: View {
    @EnvironmentObject var appState: AppState
    @Binding var layer: CorrectionLayer

    var body: some View {
        VStack(spacing: 0) {
            GroupHeader("Layer")

            // Name + blend mode on one row
            HStack(spacing: 6) {
                TextField("Layer name", text: $layer.name)
                    .font(.system(size: 11))
                    .textFieldStyle(.roundedBorder)
                Picker("", selection: $layer.blendMode) {
                    ForEach(LayerBlendMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .labelsHidden()
                .frame(width: 96)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 3)

            // Opacity
            ParamSlider("Opacity",
                        value: $layer.opacity,
                        range: 0...1)

            GroupHeader("Mask")

            // Mask type — menu style to stay compact
            HStack {
                Text("Type")
                    .font(.system(size: 11))
                Spacer()
                Picker("", selection: $layer.mask.type) {
                    ForEach(MaskType.allCases) { t in
                        Label(t.rawValue, systemImage: t.icon).tag(t)
                    }
                }
                .labelsHidden()
                .frame(width: 140)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 3)

            // Feather
            ParamSlider("Feather",
                        value: $layer.mask.params.feather,
                        range: 0...0.5,
                        format: "%.2f")

            switch layer.mask.type {
            case .luminanceRange:
                GroupHeader("Luminance Range")
                ParamSlider("Min",
                            value: luminanceMinBinding,
                            range: 0...1,
                            format: "%.2f")
                ParamSlider("Max",
                            value: luminanceMaxBinding,
                            range: 0...1,
                            format: "%.2f")

            case .colorRange:
                GroupHeader("Color Range")
                ParamSlider("Target R",
                            value: $layer.mask.params.targetRed,
                            range: 0...1,
                            format: "%.2f")
                ParamSlider("Target G",
                            value: $layer.mask.params.targetGreen,
                            range: 0...1,
                            format: "%.2f")
                ParamSlider("Target B",
                            value: $layer.mask.params.targetBlue,
                            range: 0...1,
                            format: "%.2f")
                ParamSlider("Tolerance",
                            value: $layer.mask.params.colorTolerance,
                            range: 0...1.75,
                            format: "%.2f")

            default:
                EmptyView()
            }

            // Invert + Show Mask toggles
            HStack {
                Toggle("Invert", isOn: $layer.mask.params.invert)
                    .font(.system(size: 11))
                    .toggleStyle(.checkbox)
                Spacer()
                Toggle("Show Mask", isOn: $appState.showMaskOverlay)
                    .font(.system(size: 11))
                    .toggleStyle(.checkbox)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
        }
    }

    private var luminanceMinBinding: Binding<Double> {
        Binding(
            get: { layer.mask.params.luminanceMin },
            set: { newValue in
                layer.mask.params.luminanceMin = min(newValue, layer.mask.params.luminanceMax)
            }
        )
    }

    private var luminanceMaxBinding: Binding<Double> {
        Binding(
            get: { layer.mask.params.luminanceMax },
            set: { newValue in
                layer.mask.params.luminanceMax = max(newValue, layer.mask.params.luminanceMin)
            }
        )
    }
}

// MARK: - Shared sub-views

struct GroupHeader: View {
    let title: String
    init(_ title: String) { self.title = title }
    var body: some View {
        Text(title)
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(PhotoscopeTheme.textTertiary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 8)
            .padding(.top, 8)
            .padding(.bottom, 2)
    }
}

struct SectionDivider: View {
    var body: some View {
        HairlineDivider().padding(.horizontal, 8).padding(.top, 4)
    }
}

// MARK: - Hue vs Hue section

struct HueVsHueSection: View {
    @Binding var hvh: HueVsHue
    @State private var expanded = true

    var body: some View {
        VStack(spacing: 0) {
            Button {
                withAnimation(.easeInOut(duration: 0.18)) { expanded.toggle() }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: expanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundStyle(.tertiary)
                    Text("Hue vs Hue")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.tertiary)
                    Spacer()
                    if !hvh.isIdentity {
                        Button("Reset") {
                            withAnimation { hvh = HueVsHue() }
                        }
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.top, 8)
                .padding(.bottom, 2)
            }
            .buttonStyle(.plain)

            if expanded {
                VStack(spacing: 0) {
                    HueBandRow("Red",     band: $hvh.red,     hue: 0.0)
                    HueBandRow("Yellow",  band: $hvh.yellow,  hue: 1/6)
                    HueBandRow("Green",   band: $hvh.green,   hue: 2/6)
                    HueBandRow("Cyan",    band: $hvh.cyan,    hue: 3/6)
                    HueBandRow("Blue",    band: $hvh.blue,    hue: 4/6)
                    HueBandRow("Magenta", band: $hvh.magenta, hue: 5/6)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }
}

struct HueBandRow: View {
    let label: String
    @Binding var band: HueBand
    let hue: Double

    init(_ label: String, band: Binding<HueBand>, hue: Double) {
        self.label = label; self._band = band; self.hue = hue
    }

    private var swatch: Color { Color(hue: hue, saturation: 0.85, brightness: 0.9) }

    var body: some View {
        VStack(spacing: 1) {
            HStack(spacing: 5) {
                Circle().fill(swatch).frame(width: 7, height: 7)
                Text(label).font(.system(size: 11))
                Spacer()
            }
            .padding(.horizontal, 8)
            .padding(.top, 4)

            HStack(spacing: 4) {
                Text("H")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.tertiary)
                    .frame(width: 10)
                Slider(value: $band.hue, in: -30...30)
                    .controlSize(.mini)
                    .tint(swatch)
                Text(band.hue == 0 ? "  0°" : String(format: "%+.0f°", band.hue))
                    .font(.system(size: 9).monospacedDigit())
                    .foregroundStyle(band.hue == 0 ? .tertiary : .primary)
                    .frame(width: 28, alignment: .trailing)
            }
            .padding(.horizontal, 8)

            HStack(spacing: 4) {
                Text("S")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.tertiary)
                    .frame(width: 10)
                Slider(value: $band.sat, in: -1...1)
                    .controlSize(.mini)
                    .tint(swatch)
                Text(band.sat == 0 ? "0.00" : String(format: "%+.2f", band.sat))
                    .font(.system(size: 9).monospacedDigit())
                    .foregroundStyle(band.sat == 0 ? .tertiary : .primary)
                    .frame(width: 28, alignment: .trailing)
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 2)
        }
    }
}

// MARK: - Color Grading section

struct SplitToneSection: View {
    @Binding var splitTone: SplitToneSettings
    @State private var expanded = false

    var body: some View {
        VStack(spacing: 0) {
            Button {
                withAnimation(.easeInOut(duration: 0.18)) { expanded.toggle() }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: expanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundStyle(.tertiary)
                    Text("Color Grading")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.tertiary)
                    if !splitTone.isIdentity {
                        Circle()
                            .fill(Color.accentColor)
                            .frame(width: 5, height: 5)
                    }
                    Spacer()
                    if !splitTone.isIdentity {
                        Button("Reset") {
                            withAnimation { splitTone = SplitToneSettings() }
                        }
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.top, 8)
                .padding(.bottom, expanded ? 2 : 6)
            }
            .buttonStyle(.plain)
            .help("Primary shadow/highlight color grading for the active layer or base image.")

            if expanded {
                VStack(spacing: 0) {
                    Text("Primary shadow and highlight colour for this adjustment stack.")
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 8)
                        .padding(.top, 2)
                        .padding(.bottom, 4)
                    SplitToneBandEditor("Shadows", systemImage: "moon.fill", band: $splitTone.shadows)
                    Divider().padding(.horizontal, 8).padding(.vertical, 3)
                    SplitToneBandEditor("Highlights", systemImage: "sun.max.fill", band: $splitTone.highlights)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
                .padding(.bottom, 5)
            }
        }
    }
}

private struct SplitToneBandEditor: View {
    let title: String
    let systemImage: String
    @Binding var band: SplitToneBandSettings

    init(_ title: String, systemImage: String, band: Binding<SplitToneBandSettings>) {
        self.title = title
        self.systemImage = systemImage
        self._band = band
    }

    private var swatch: Color {
        Color(
            hue: max(0, min(1, band.hue / 360)),
            saturation: max(0.35, band.saturation),
            brightness: 0.95
        )
    }

    var body: some View {
        VStack(spacing: 1) {
            HStack(spacing: 5) {
                Image(systemName: systemImage)
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
                    .frame(width: 12)
                Circle()
                    .fill(swatch)
                    .frame(width: 8, height: 8)
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                Spacer()
            }
            .padding(.horizontal, 8)
            .padding(.top, 5)

            SplitToneSlider("H", value: $band.hue, range: 0...360, format: "%.0f°", tint: swatch)
            SplitToneSlider("S", value: $band.saturation, range: 0...1, format: "%.2f", tint: swatch)
            SplitToneSlider("L", value: $band.luma, range: -1...1, format: "%+.2f", tint: swatch)
        }
    }
}

private struct SplitToneSlider: View {
    let label: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let format: String
    let tint: Color

    init(_ label: String,
         value: Binding<Double>,
         range: ClosedRange<Double>,
         format: String,
         tint: Color) {
        self.label = label
        self._value = value
        self.range = range
        self.format = format
        self.tint = tint
    }

    var body: some View {
        HStack(spacing: 4) {
            Text(label)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(.tertiary)
                .frame(width: 10)
            Slider(value: $value, in: range)
                .controlSize(.mini)
                .tint(tint)
            Text(String(format: format, value))
                .font(.system(size: 9).monospacedDigit())
                .foregroundStyle(isNeutral ? .tertiary : .primary)
                .frame(width: 38, alignment: .trailing)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 1)
    }

    private var isNeutral: Bool {
        label == "H" ? false : abs(value) < 0.0001
    }
}

// MARK: - Transform section

struct TransformSection: View {
    @Binding var transform: TransformSettings
    @State private var expanded = true

    var body: some View {
        VStack(spacing: 0) {
            // ── Collapsible header ────────────────────────────────────────
            Button {
                withAnimation(.easeInOut(duration: 0.18)) { expanded.toggle() }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: expanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundStyle(.tertiary)
                    Text("Transform")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.tertiary)
                    if !transform.isIdentity {
                        Circle().fill(PhotoscopeTheme.accent).frame(width: 5, height: 5)
                    }
                    Spacer()
                    if !transform.isIdentity {
                        Button("Reset") { withAnimation { transform = TransformSettings() } }
                            .font(.system(size: 9))
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.top, 8)
                .padding(.bottom, 2)
            }
            .buttonStyle(.plain)

            if expanded {
                VStack(spacing: 0) {
                    // ── Orientation ───────────────────────────────────────
                    GroupHeader("Orientation")
                    HStack(spacing: 8) {
                        TransformIconButton("arrow.left.and.right.righttriangle.left.righttriangle.right",
                                           label: "Flip H", active: transform.flipH,
                                           help: "Flip Horizontal") {
                            transform.flipH.toggle()
                        }
                        TransformIconButton("arrow.up.and.down.righttriangle.up.righttriangle.down",
                                           label: "Flip V", active: transform.flipV,
                                           help: "Flip Vertical") {
                            transform.flipV.toggle()
                        }
                        Spacer()
                        TransformIconButton("rotate.left",  label: "90° CCW", active: false,
                                           help: "Rotate 90° counter-clockwise") {
                            transform.rotationSteps -= 1
                        }
                        TransformIconButton("rotate.right", label: "90° CW", active: false,
                                           help: "Rotate 90° clockwise") {
                            transform.rotationSteps += 1
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)

                    // ── Straighten ────────────────────────────────────────
                    GroupHeader("Straighten")
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text("Angle").font(.system(size: 11))
                            Spacer()
                            let total = transform.totalRotation
                            Text(total == 0 ? "0°" : String(format: "%+.1f°", total))
                                .font(.system(size: 10).monospacedDigit())
                                .foregroundStyle(.secondary)
                                .frame(width: 54, alignment: .trailing)
                        }
                        Slider(value: $transform.fineAngle, in: -45...45)
                            .controlSize(.small)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)

                    // ── Crop ──────────────────────────────────────────────
                    GroupHeader("Crop")
                    ParamSlider("Top",    value: $transform.cropTop,    range: 0...49, unit: "%", format: "%.0f")
                    ParamSlider("Bottom", value: $transform.cropBottom, range: 0...49, unit: "%", format: "%.0f")
                    ParamSlider("Left",   value: $transform.cropLeft,   range: 0...49, unit: "%", format: "%.0f")
                    ParamSlider("Right",  value: $transform.cropRight,  range: 0...49, unit: "%", format: "%.0f")
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }
}

private struct TransformIconButton: View {
    let icon:   String
    let label:  String
    let active: Bool
    let help:   String
    let action: () -> Void

    init(_ icon: String, label: String, active: Bool, help: String, action: @escaping () -> Void) {
        self.icon = icon; self.label = label; self.active = active
        self.help = help; self.action = action
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Image(systemName: icon)
                    .font(.system(size: 13))
                Text(label)
                    .font(.system(size: 8))
            }
            .foregroundStyle(active ? PhotoscopeTheme.accent : PhotoscopeTheme.textPrimary)
            .frame(minWidth: 36)
            .padding(.vertical, 4)
            .padding(.horizontal, 4)
            .background(active ? PhotoscopeTheme.accent.opacity(0.14) : PhotoscopeTheme.controlFill,
                        in: RoundedRectangle(cornerRadius: 5))
            .overlay(
                RoundedRectangle(cornerRadius: 5)
                    .stroke(active ? PhotoscopeTheme.accent.opacity(0.45) : PhotoscopeTheme.hairline, lineWidth: 0.6)
            )
        }
        .buttonStyle(.plain)
        .help(help)
    }
}

// MARK: - ISO picker

/// Dropdown row that shows the camera's native ISO (from EXIF) and lets the user
/// dial in a different ISO to apply exposure gain via CIExposureAdjust.
struct ISOPickerRow: View {
    @EnvironmentObject var appState: AppState
    @Binding var iso: Int

    // Common camera ISO stops (full + third stops to cover most cameras)
    private static let standards: [Int] = [
        50, 64, 80, 100, 125, 160, 200, 250, 320, 400,
        500, 640, 800, 1000, 1250, 1600, 2000, 2500, 3200,
        4000, 5000, 6400, 8000, 10000, 12800, 25600, 51200, 102400
    ]

    private var isoOptions: [(value: Int, label: String)] {
        var values = ISOPickerRow.standards
        // Insert native ISO if it falls between standard values
        if let n = appState.nativeISO, !values.contains(n) {
            values.append(n)
            values.sort()
        }
        return values.map { v in
            let native = v == appState.nativeISO
            return (v, native ? "ISO \(v)  ★" : "ISO \(v)")
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text("ISO").font(.system(size: 11))
                Spacer()
                if let n = appState.nativeISO {
                    Text("native \(n)")
                        .font(.system(size: 9))
                        .foregroundStyle(.tertiary)
                }
            }
            HStack(spacing: 6) {
                // "Native" resets to no ISO override
                Button("Native") { iso = 0 }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    .disabled(iso == 0)

                Picker("", selection: $iso) {
                    ForEach(isoOptions, id: \.value) { opt in
                        Text(opt.label).tag(opt.value)
                    }
                }
                .labelsHidden()
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
    }
}

// MARK: - Param slider

struct ParamSlider: View {
    let label: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var unit:   String = ""
    var format: String = "%.2f"

    init(_ label: String,
         value: Binding<Double>,
         range: ClosedRange<Double>,
         unit: String = "",
         format: String = "%.2f") {
        self.label  = label
        self._value = value
        self.range  = range
        self.unit   = unit
        self.format = format
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(label).font(.system(size: 11))
                Spacer()
                Text(String(format: format, value) + unit)
                    .font(.system(size: 10).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(width: 65, alignment: .trailing)
            }
            Slider(value: $value, in: range)
                .controlSize(.small)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
    }
}
