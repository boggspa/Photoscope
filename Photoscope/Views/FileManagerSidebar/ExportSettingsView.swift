//
//  ExportSettingsView.swift
//  Photoscope
//

import AppKit
import SwiftUI
import UniformTypeIdentifiers

// MARK: - Export Settings

struct ExportSettingsView: View {
    @EnvironmentObject var appState: AppState
    @State private var choosingFolder = false
    @State private var presetName = ""
    @State private var exportPresets = ExportPresetStore.load()
    @State private var selectedExportPresetID: UUID?

    private var s: Binding<ExportSettings> { $appState.exportSettings }
    private var fmt: ExportFormat { appState.exportSettings.format }
    private var selectedExportPreset: ExportPreset? {
        exportPresets.first { $0.id == selectedExportPresetID }
    }

    var body: some View {
        VStack(spacing: 0) {
            // ── Header ───────────────────────────────────────────────────
            HStack(spacing: 5) {
                Text("Export")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()

                // Batch export — visible when more than one photo is imported
                if appState.importedPhotos.count > 1 {
                    Button("All (\(appState.importedPhotos.count))") {
                        appState.exportAllImages()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    .disabled(appState.isBatchExporting)
                }

                Button("Export") { appState.exportCurrentImage() }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.mini)
                    .disabled(appState.processedImage == nil || appState.isBatchExporting)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(.bar)

            // Batch progress bar
            if let prog = appState.activeBatchExportProgress {
                VStack(spacing: 2) {
                    ProgressView(value: Double(prog.current), total: Double(prog.total))
                        .progressViewStyle(.linear)
                        .padding(.horizontal, 8)
                    Text("\(prog.current) of \(prog.total) exported")
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
                .background(.bar)
            }

            Divider()

            ScrollView {
                VStack(spacing: 0) {

                    // ── Presets ─────────────────────────────────────────
                    ExportGroupHeader("Presets")

                    ExportRow("Name") {
                        TextField("Preset name", text: $presetName)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 10))
                            .frame(width: 96)

                        Button("Save") {
                            saveCurrentPreset()
                        }
                        .controlSize(.mini)
                        .disabled(presetName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }

                    ExportRow("Preset") {
                        Menu(selectedExportPreset?.name ?? "Load preset") {
                            if exportPresets.isEmpty {
                                Text("No saved presets")
                            } else {
                                ForEach(exportPresets) { preset in
                                    Button(preset.name) {
                                        loadPreset(preset)
                                    }
                                }
                            }
                        }
                        .frame(width: 104)

                        Button("Delete") {
                            deleteSelectedPreset()
                        }
                        .controlSize(.mini)
                        .disabled(selectedExportPresetID == nil)
                    }

                    // ── File ─────────────────────────────────────────────
                    ExportGroupHeader("File")

                    ExportRow("Format") {
                        Picker("", selection: s.format) {
                            ForEach(ExportFormat.allCases) { f in Text(f.rawValue).tag(f) }
                        }
                        .labelsHidden().frame(width: 80)
                    }

                    if fmt.supportsQuality {
                        ExportRow("Quality") {
                            Slider(value: s.quality, in: 0...1).controlSize(.small)
                            Text("\(Int(appState.exportSettings.quality * 100))%")
                                .font(.system(size: 10).monospacedDigit()).frame(width: 28)
                        }
                    }

                    ExportRow("Suffix") {
                        TextField("–edit", text: s.filenameSuffix)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 10))
                            .frame(width: 90)
                    }

                    ExportRow("Template") {
                        TextField("{filename}{suffix}", text: s.filenameTemplate)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 10))
                            .frame(width: 128)
                    }

                    Text("{filename} {suffix} {index4} {date}")
                        .font(.system(size: 8))
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .padding(.horizontal, 8)
                        .padding(.top, 1)
                        .padding(.bottom, 3)

                    ExportRow("Folder") {
                        Text(appState.exportSettings.destination?.lastPathComponent ?? "Save dialog")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .lineLimit(1).truncationMode(.middle)
                        Button("…") { choosingFolder = true }.controlSize(.mini)
                    }

                    // ── Resolution ───────────────────────────────────────
                    ExportGroupHeader("Resolution")

                    ExportRow("Scale") {
                        Picker("", selection: s.scale) {
                            ForEach(ExportScale.allCases) { sc in Text(sc.rawValue).tag(sc) }
                        }
                        .labelsHidden().frame(width: 90)
                    }

                    ExportRow("DPI") {
                        Picker("", selection: s.dpi) {
                            ForEach([72, 96, 150, 300, 600], id: \.self) { d in
                                Text("\(d)").tag(d)
                            }
                        }
                        .labelsHidden().frame(width: 70)
                    }

                    // ── Encoding ─────────────────────────────────────────
                    ExportGroupHeader("Encoding")

                    ExportRow("Colour Space") {
                        Picker("", selection: s.colorSpace) {
                            ForEach(ExportColorSpace.allCases) { cs in Text(cs.rawValue).tag(cs) }
                        }
                        .labelsHidden().frame(width: 100)
                    }

                    if fmt.supports16Bit {
                        ExportRow("Bit Depth") {
                            Picker("", selection: s.use16Bit) {
                                Text("8-bit").tag(false)
                                Text("16-bit").tag(true)
                            }
                            .labelsHidden().frame(width: 80)
                        }
                    }

                    if fmt.supportsAlpha {
                        ExportRow("Alpha") {
                            Toggle("Include alpha channel", isOn: s.includeAlpha)
                                .toggleStyle(.checkbox)
                                .font(.system(size: 10))
                                .labelsHidden()
                            Text("Include")
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                        }
                    }

                    ExportRow("Thumbnail") {
                        Toggle("Embed thumbnail", isOn: s.embedThumbnail)
                            .toggleStyle(.checkbox)
                            .font(.system(size: 10))
                            .labelsHidden()
                        Text("Embed")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }

                    // ── Watermark ────────────────────────────────────────
                    ExportGroupHeader("Watermark")

                    ExportRow("Text") {
                        TextField("Off", text: s.textWatermark.text)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 10))
                            .frame(width: 128)
                    }

                    ExportRow("Position") {
                        Picker("", selection: s.textWatermark.placement) {
                            ForEach(ExportWatermarkPlacement.allCases) { placement in
                                Text(placement.rawValue).tag(placement)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 128)
                    }

                    ExportRow("Size") {
                        Slider(value: s.textWatermark.fontSize, in: 8...96)
                            .controlSize(.small)
                        Text("\(Int(appState.exportSettings.textWatermark.fontSize))")
                            .font(.system(size: 10).monospacedDigit())
                            .frame(width: 24)
                    }

                    ExportRow("Opacity") {
                        Slider(value: s.textWatermark.opacity, in: 0...1)
                            .controlSize(.small)
                        Text("\(Int(appState.exportSettings.textWatermark.opacity * 100))%")
                            .font(.system(size: 10).monospacedDigit())
                            .frame(width: 28)
                    }

                    ExportRow("Inset") {
                        Slider(value: s.textWatermark.inset, in: 0...160)
                            .controlSize(.small)
                        Text("\(Int(appState.exportSettings.textWatermark.inset))")
                            .font(.system(size: 10).monospacedDigit())
                            .frame(width: 24)
                    }

                    // ── Cache ────────────────────────────────────────────
                    ExportGroupHeader("Cache")

                    ExportRow("Cache Size") {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(formatBytes(appState.currentCacheSize))
                                .font(.system(size: 10).monospacedDigit())
                                .foregroundStyle(.secondary)
                            HStack(spacing: 4) {
                                Button("Clear") {
                                    appState.clearAllCache()
                                }
                                .controlSize(.mini)
                                .buttonStyle(.plain)
                                .foregroundStyle(.blue)

                                Button("Prune") {
                                    appState.pruneCache()
                                }
                                .controlSize(.mini)
                                .buttonStyle(.plain)
                                .foregroundStyle(.blue)
                            }
                        }
                    }

                    ExportRow("Limit") {
                        HStack(spacing: 4) {
                            Picker("", selection: $appState.cacheSizeLimit) {
                                Text("500 MB").tag(Int64(500_000_000))
                                Text("1 GB").tag(Int64(1_000_000_000))
                                Text("2 GB").tag(Int64(2_000_000_000))
                            }
                            .labelsHidden()
                            .frame(width: 100)
                        }
                    }

                    // ── Output info ──────────────────────────────────────
                    if let img = appState.processedImage {
                        let factor = appState.exportSettings.scale.factor(
                            for: CGSize(width: img.width, height: img.height))
                        let outW = Int((Double(img.width)  * factor).rounded())
                        let outH = Int((Double(img.height) * factor).rounded())
                        Text("\(outW) × \(outH) px")
                            .font(.system(size: 9).monospacedDigit())
                            .foregroundStyle(.tertiary)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .padding(.horizontal, 8)
                            .padding(.top, 6)
                            .padding(.bottom, 4)
                    }
                }
                .padding(.bottom, 6)
            }
        }
        .onChange(of: choosingFolder) { _, picking in
            guard picking else { return }
            choosingFolder = false
            let panel = NSOpenPanel()
            panel.canChooseFiles       = false
            panel.canChooseDirectories = true
            panel.canCreateDirectories = true
            panel.begin { response in
                if response == .OK { appState.exportSettings.destination = panel.url }
            }
        }
        .onAppear {
            appState.updateCacheSize()
        }
    }

    private func formatBytes(_ bytes: Int64) -> String {
        if bytes >= 1_000_000_000 {
            return String(format: "%.1f GB", Double(bytes) / 1_000_000_000)
        } else if bytes >= 1_000_000 {
            return String(format: "%.1f MB", Double(bytes) / 1_000_000)
        } else if bytes >= 1_000 {
            return String(format: "%.1f KB", Double(bytes) / 1_000)
        } else {
            return "\(bytes) B"
        }
    }

    private func saveCurrentPreset() {
        let trimmedName = presetName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return }

        let preset = ExportPreset(name: trimmedName, settings: appState.exportSettings)
        ExportPresetStore.save(preset, into: &exportPresets)
        exportPresets = ExportPresetStore.load()
        selectedExportPresetID = exportPresets.first { $0.name.caseInsensitiveCompare(trimmedName) == .orderedSame }?.id
    }

    private func loadPreset(_ preset: ExportPreset) {
        preset.apply(to: &appState.exportSettings)
        presetName = preset.name
        selectedExportPresetID = preset.id
    }

    private func deleteSelectedPreset() {
        guard let selectedExportPresetID else { return }
        ExportPresetStore.delete(id: selectedExportPresetID, from: &exportPresets)
        self.selectedExportPresetID = nil
    }
}

// MARK: - Export sub-views

private struct ExportGroupHeader: View {
    let title: String
    init(_ t: String) { title = t }
    var body: some View {
        Text(title)
            .font(.system(size: 9, weight: .semibold))
            .foregroundStyle(.tertiary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 8)
            .padding(.top, 8)
            .padding(.bottom, 1)
    }
}

private struct ExportRow<Content: View>: View {
    let label:   String
    let content: Content
    init(_ label: String, @ViewBuilder content: () -> Content) {
        self.label = label; self.content = content()
    }
    var body: some View {
        HStack(spacing: 4) {
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(.primary)
                .frame(minWidth: 64, alignment: .leading)
            Spacer(minLength: 0)
            content
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
    }
}
