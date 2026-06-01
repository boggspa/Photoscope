//
//  FilmEmulationView.swift
//  Photoscope
//
//  Film emulation section: collapsible preset picker and parametric controls.

import SwiftUI

// MARK: - Film Emulation Section (collapsible, like FXSection)

struct FilmEmulationSection: View {
    @Binding var fx: FXSettings
    @State private var expanded = false
    @State private var showSavePresetDialog = false
    @State private var presetName = ""
    @State private var presets = FilmPresetManager.shared.sortedByUsage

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
                    Text("Film Emulation")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.tertiary)
                    if !isFilmIdentity {
                        // Active indicator dot
                        Circle()
                            .fill(PhotoscopeTheme.accent)
                            .frame(width: 5, height: 5)
                    }
                    Spacer()
                    if !isFilmIdentity {
                        Button("Reset") {
                            withAnimation {
                                fx.filmFade = 0
                                fx.filmContrast = 0
                                fx.filmWarmth = 0
                                fx.filmSaturation = 0
                                fx.filmTint = 0
                                fx.filmHalation = 0
                                fx.filmHalationRadius = 10
                                fx.filmHalationWarmth = 0.65
                                fx.filmColorProfile = .neutral
                                fx.filmTonePreset = .neutral
                                fx.profileIntensity = 1.0
                                fx.splitToneShadows = 0
                                fx.splitToneHighlights = 0
                                fx.grainAmount = 0
                                fx.grainSize = 1.0
                                fx.grainChroma = 0
                            }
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

            if expanded {
                VStack(spacing: 0) {

                    // Preset Picker
                    if !presets.isEmpty {
                        HStack(spacing: 6) {
                            Text("Preset")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(.tertiary)
                            Menu {
                                ForEach(presets) { preset in
                                    Button {
                                        applyPreset(preset)
                                    } label: {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(preset.name)
                                                .font(.system(size: 11))
                                            if let desc = preset.description {
                                                Text(desc)
                                                    .font(.system(size: 9))
                                                    .foregroundStyle(.secondary)
                                            }
                                        }
                                    }
                                }
                            } label: {
                                Image(systemName: "filmstrip.fill")
                                    .font(.system(size: 10))
                            }
                            .buttonStyle(.bordered)
                            Spacer()
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                    }

                    FilmDivider()

                    // Color & Tone Controls
                    FilmProfileRow(
                        profile: $fx.filmColorProfile,
                        tonePreset: $fx.filmTonePreset
                    )
                    FilmControlSlider(label: "Fade", value: $fx.filmFade, range: 0 ... 1, icon: "sun.haze")
                    FilmControlSlider(label: "Contrast", value: $fx.filmContrast, range: -1 ... 1, icon: "contrast")
                    FilmControlSlider(label: "Warmth", value: $fx.filmWarmth, range: -1 ... 1, icon: "thermometer.sun")
                    FilmControlSlider(label: "Print Tint", value: $fx.filmTint, range: -1 ... 1, icon: "drop.fill")
                    FilmControlSlider(label: "Saturation", value: $fx.filmSaturation, range: -1 ... 1, icon: "paintpalette")
                    FilmControlSlider(label: "Profile Str", value: $fx.profileIntensity, range: 0 ... 1, icon: "slider.horizontal.3")

                    FilmDivider()

                    // Emulation Tint
                    Text("Emulation Tint")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 8)
                        .padding(.top, 6)
                        .padding(.bottom, 1)

                    Text("Film-only shadow/highlight bias; use Color Grading for primary colour splits.")
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 8)
                        .padding(.bottom, 3)

                    FilmControlSlider(label: "Shadow Bias", value: $fx.splitToneShadows, range: -1 ... 1, icon: "moon.fill")
                    FilmControlSlider(label: "Highlight Bias", value: $fx.splitToneHighlights, range: -1 ... 1, icon: "sun.max.fill")
                    
                    FilmDivider()

                    // Halation
                    Text("Halation")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 8)
                        .padding(.top, 6)
                        .padding(.bottom, 1)

                    FilmControlSlider(label: "Amount", value: $fx.filmHalation, range: 0 ... 1, icon: "rays")
                    FilmControlSlider(label: "Radius", value: $fx.filmHalationRadius, range: 0 ... 20, icon: "circle.dotted")
                    FilmControlSlider(label: "Warmth", value: $fx.filmHalationWarmth, range: -1 ... 1, icon: "flame")

                    FilmDivider()

                    // Grain Controls
                    Text("Grain")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 8)
                        .padding(.top, 6)
                        .padding(.bottom, 1)

                    FilmControlSlider(label: "Amount", value: $fx.grainAmount, range: 0 ... 1, icon: "sparkles.tv")
                    FilmControlSlider(label: "Size", value: $fx.grainSize, range: 0.5 ... 3, icon: "square.grid.2x2")
                    FilmControlSlider(label: "Color", value: $fx.grainChroma, range: 0 ... 1, icon: "circle.hexagongrid")

                    FilmDivider()

                    // Save Preset Button
                    Button {
                        showSavePresetDialog = true
                        presetName = ""
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "plus.circle")
                            Text("Save as Preset")
                        }
                        .font(.system(size: 10))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
                .padding(.bottom, 6)
            }
        }
        .sheet(isPresented: $showSavePresetDialog) {
            SavePresetDialog(
                presetName: $presetName,
                fxSettings: fx,
                onSave: { name in
                    saveCurrentAsPreset(name: name)
                    showSavePresetDialog = false
                },
                onCancel: {
                    showSavePresetDialog = false
                }
            )
            .presentationDetents([.fraction(0.35)])
        }
    }

    private var isFilmIdentity: Bool {
        fx.filmFade == 0 && fx.filmContrast == 0 && fx.filmWarmth == 0 && fx.filmSaturation == 0 &&
        fx.filmTint == 0 && fx.filmHalation == 0 && fx.grainAmount == 0 &&
        (fx.filmColorProfile == .neutral || fx.profileIntensity == 0) &&
        fx.filmTonePreset == .neutral &&
        fx.splitToneShadows == 0 && fx.splitToneHighlights == 0
    }

    private func applyPreset(_ preset: FilmPreset) {
        preset.apply(to: &fx)
        FilmPresetManager.shared.markUsed(preset.id)
        presets = FilmPresetManager.shared.sortedByUsage
    }

    private func saveCurrentAsPreset(name: String) {
        guard !name.trimmingCharacters(in: .whitespaces).isEmpty else { return }

        let preset = FilmPreset(
            name: name.trimmingCharacters(in: .whitespaces),
            filmFade: fx.filmFade,
            filmContrast: fx.filmContrast,
            filmWarmth: fx.filmWarmth,
            filmSaturation: fx.filmSaturation,
            filmTint: fx.filmTint,
            filmHalation: fx.filmHalation,
            filmHalationRadius: fx.filmHalationRadius,
            profileIntensity: fx.profileIntensity,
            splitToneShadows: fx.splitToneShadows,
            splitToneHighlights: fx.splitToneHighlights,
            grainAmount: fx.grainAmount,
            grainSize: fx.grainSize,
            colorProfile: fx.filmColorProfile,
            tonePreset: fx.filmTonePreset
        )

        FilmPresetManager.shared.savePreset(preset)
        presets = FilmPresetManager.shared.sortedByUsage
    }
}

// MARK: - Helper Components

private struct FilmProfileRow: View {
    @Binding var profile: FilmColorProfile
    @Binding var tonePreset: TonePreset

    var body: some View {
        HStack(spacing: 8) {
            picker(
                title: "Profile",
                systemImage: "camera.filters",
                selection: $profile,
                values: FilmColorProfile.allCases,
                label: filmProfileName
            )

            picker(
                title: "Curve",
                systemImage: "waveform.path.ecg",
                selection: $tonePreset,
                values: TonePreset.allCases,
                label: tonePresetName
            )
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
    }

    private func picker<Value: Hashable>(
        title: String,
        systemImage: String,
        selection: Binding<Value>,
        values: [Value],
        label: @escaping (Value) -> String
    ) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
                    .frame(width: 12)
                Text(title)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }

            Picker(title, selection: selection) {
                ForEach(values, id: \.self) { value in
                    Text(label(value)).tag(value)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .controlSize(.small)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func filmProfileName(_ profile: FilmColorProfile) -> String {
        switch profile {
        case .neutral: return "Neutral"
        case .kodakPortra: return "Kodak Portra"
        case .fujiVelvia: return "Fuji Velvia"
        case .kodakGold: return "Kodak Gold"
        case .blackAndWhiteTriX: return "Tri-X B&W"
        case .ilfordHP5: return "Ilford HP5"
        case .kodakEktar: return "Kodak Ektar"
        case .fujiProvia: return "Fuji Provia"
        case .cinestill800T: return "CineStill 800T"
        case .agfaVista: return "Agfa Vista"
        case .polaroid600: return "Polaroid 600"
        }
    }

    private func tonePresetName(_ preset: TonePreset) -> String {
        switch preset {
        case .neutral: return "Neutral"
        case .portraLift: return "Portra Lift"
        case .velviaCrush: return "Velvia Crush"
        case .goldFlat: return "Gold Flat"
        case .ektarPunch: return "Ektar Punch"
        case .proviaVivid: return "Provia Vivid"
        case .hp5Linear: return "HP5 Linear"
        case .cinestillGlow: return "CineStill Glow"
        case .fadedVintage: return "Faded Vintage"
        }
    }
}

private struct FilmControlSlider: View {
    let label: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let icon: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
                    .frame(width: 12)
                Text(label)
                    .font(.system(size: 11))
                Spacer()
                Text(String(format: "%.2f", value))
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

private struct FilmDivider: View {
    var body: some View {
        HairlineDivider().padding(.horizontal, 8).padding(.top, 2)
    }
}

// MARK: - Save Preset Dialog

struct SavePresetDialog: View {
    @Binding var presetName: String
    let fxSettings: FXSettings
    let onSave: (String) -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Text("Save Film Preset")
                .font(.system(size: 14, weight: .semibold))

            TextField("Preset name", text: $presetName)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 11))

            // Preview of settings
            VStack(alignment: .leading, spacing: 6) {
                Text("Settings Preview:")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)

                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Fade")
                            .font(.system(size: 9))
                            .foregroundStyle(.secondary)
                        Text(String(format: "%.2f", fxSettings.filmFade))
                            .font(.system(size: 10, weight: .medium))
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Contrast")
                            .font(.system(size: 9))
                            .foregroundStyle(.secondary)
                        Text(String(format: "%.2f", fxSettings.filmContrast))
                            .font(.system(size: 10, weight: .medium))
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Tint")
                            .font(.system(size: 9))
                            .foregroundStyle(.secondary)
                        Text(String(format: "%.2f", fxSettings.filmTint))
                            .font(.system(size: 10, weight: .medium))
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Halation")
                            .font(.system(size: 9))
                            .foregroundStyle(.secondary)
                        Text(String(format: "%.2f", fxSettings.filmHalation))
                            .font(.system(size: 10, weight: .medium))
                    }
                    Spacer()
                }
                .padding(8)
                .background(PhotoscopeTheme.panelFillRaised)
                .cornerRadius(4)
            }
            .padding(8)
            .background(PhotoscopeTheme.panelFill)
            .cornerRadius(4)

            HStack(spacing: 8) {
                Button("Cancel") {
                    onCancel()
                }
                .buttonStyle(.bordered)

                Button("Save") {
                    onSave(presetName)
                }
                .buttonStyle(.borderedProminent)
                .disabled(presetName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(16)
    }
}

#Preview {
    FilmEmulationSection(fx: .constant(FXSettings()))
}
