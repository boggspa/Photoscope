//
//  MetadataEditorView.swift
//  Photoscope
//

import SwiftUI
import CoreLocation
import os.log

struct MetadataEditorView: View {
    @EnvironmentObject var appState: AppState
    @State private var isDetecting = false
    @State private var statusMessage: MetadataEditorStatus?
    @State private var showSaveTemplateDialog = false
    @State private var templateName = ""
    @State private var templates = MetadataTemplateManager.shared.sortedByUsage
    @State private var showDiffDialog = false
    @State private var pendingTemplateToDiff: MetadataTemplate?
    @State private var currentDiff: MetadataDiff?

    var body: some View {
        VStack(spacing: 0) {
            // ── Header ───────────────────────────────────────────────────────
            VStack(spacing: 0) {
                HStack(spacing: 6) {
                    Text("Metadata")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        Task { await runDetection() }
                    } label: {
                        Image(systemName: "sparkles")
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11))
                    .foregroundStyle(isDetecting ? .blue : .secondary)
                    .disabled(isDetecting || appState.selectedPhoto == nil)
                    .help("Detect people and places in this photo")

                    Button {
                        showSaveTemplateDialog = true
                        templateName = ""
                    } label: {
                        Image(systemName: "square.and.arrow.down")
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .help("Save current metadata as template")
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)

                // Template picker if templates exist
                if !templates.isEmpty {
                    HairlineDivider()
                    HStack(spacing: 8) {
                        Text("Templates:")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                        Menu {
                            let grouped = MetadataTemplateManager.shared.groupedByCamera

                            // Show camera-grouped templates
                            ForEach(Array(grouped.keys).sorted(), id: \.self) { cameraKey in
                                if let templatesForCamera = grouped[cameraKey] {
                                    Section(cameraKey) {
                                        ForEach(templatesForCamera) { template in
                                            Button(template.name) {
                                                applyTemplate(template)
                                            }
                                        }
                                    }
                                }
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "rectangle.stack")
                                Text("Load")
                            }
                            .font(.system(size: 10))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .proCard(cornerRadius: PhotoscopeTheme.controlCorner)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(PhotoscopeTheme.textSecondary)
                        Spacer()
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                }
            }
            .background(PhotoscopeTheme.headerFill)
            .overlay(HairlineDivider(), alignment: .bottom)

            if let statusMessage {
                MetadataEditorStatusCapsule(status: statusMessage)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }

            // ── Content ──────────────────────────────────────────────────────
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    // Camera Capture Info (read-only)
                    CameraInfoSection(metadata: appState.metadataBinding.wrappedValue.cameraInfo)

                    HairlineDivider()

                    // Editable Fields
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Metadata")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 4)

                        // Title
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Title")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(.secondary)
                            TextField("Untitled", text: Binding(
                                get: { appState.metadataBinding.wrappedValue.editableMetadata.title },
                                set: { newValue in
                                    var metadata = appState.metadataBinding.wrappedValue
                                    metadata.editableMetadata.title = newValue
                                    appState.metadataBinding.wrappedValue = metadata
                                }
                            ))
                            .textFieldStyle(.plain)
                            .font(.system(size: 11))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .proCard(cornerRadius: PhotoscopeTheme.controlCorner)
                        }

                        // Description
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Description")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(.secondary)
                            TextEditor(text: Binding(
                                get: { appState.metadataBinding.wrappedValue.editableMetadata.description },
                                set: { newValue in
                                    var metadata = appState.metadataBinding.wrappedValue
                                    metadata.editableMetadata.description = newValue
                                    appState.metadataBinding.wrappedValue = metadata
                                }
                            ))
                            .frame(minHeight: 60)
                            .font(.system(size: 11))
                            .scrollContentBackground(.hidden)
                            .padding(6)
                            .proCard(cornerRadius: PhotoscopeTheme.controlCorner)
                        }

                        // Artist
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Artist/Photographer")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(.secondary)
                            TextField("", text: Binding(
                                get: { appState.metadataBinding.wrappedValue.editableMetadata.artist },
                                set: { newValue in
                                    var metadata = appState.metadataBinding.wrappedValue
                                    metadata.editableMetadata.artist = newValue
                                    appState.metadataBinding.wrappedValue = metadata
                                }
                            ))
                            .textFieldStyle(.plain)
                            .font(.system(size: 11))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .proCard(cornerRadius: PhotoscopeTheme.controlCorner)
                        }

                        // Copyright
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Copyright")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(.secondary)
                            TextField("", text: Binding(
                                get: { appState.metadataBinding.wrappedValue.editableMetadata.copyright },
                                set: { newValue in
                                    var metadata = appState.metadataBinding.wrappedValue
                                    metadata.editableMetadata.copyright = newValue
                                    appState.metadataBinding.wrappedValue = metadata
                                }
                            ))
                            .textFieldStyle(.plain)
                            .font(.system(size: 11))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .proCard(cornerRadius: PhotoscopeTheme.controlCorner)
                        }
                    }
                    .padding(.horizontal, 4)
                    .onAppear {
                        appState.loadMetadataForCurrentPhoto()
                    }

                    HairlineDivider()

                    // Keywords
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            Text("Keywords")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(.secondary)
                            Spacer()

                            // Auto-tag button if detection has run
                            if !appState.metadataBinding.wrappedValue.detectedPlaces.isEmpty ||
                               !appState.metadataBinding.wrappedValue.detectedPeople.isEmpty {
                                Button {
                                    autoTagKeywords()
                                } label: {
                                    Image(systemName: "wand.and.stars")
                                        .font(.system(size: 9))
                                }
                                .buttonStyle(.plain)
                                .foregroundStyle(PhotoscopeTheme.textSecondary)
                                .padding(6)
                                .proCard(cornerRadius: PhotoscopeTheme.controlCorner)
                                .help("Suggest keywords from detected content")
                            }
                        }
                        .padding(.horizontal, 4)

                        KeywordTagView(keywords: Binding(
                            get: { appState.metadataBinding.wrappedValue.editableMetadata.keywords },
                            set: { newValue in
                                var metadata = appState.metadataBinding.wrappedValue
                                metadata.editableMetadata.keywords = newValue
                                appState.metadataBinding.wrappedValue = metadata
                            }
                        ))
                    }
                    .padding(.horizontal, 4)

                    HairlineDivider()

                    // Location
                    LocationEditorView(location: Binding(
                        get: { appState.metadataBinding.wrappedValue.editableMetadata.location },
                        set: { newValue in
                            var metadata = appState.metadataBinding.wrappedValue
                            metadata.editableMetadata.location = newValue
                            appState.metadataBinding.wrappedValue = metadata
                        }
                    ))

                    HairlineDivider()

                    // Detection Results
                    if !appState.metadataBinding.wrappedValue.detectedPeople.isEmpty ||
                       !appState.metadataBinding.wrappedValue.detectedPlaces.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            if !appState.metadataBinding.wrappedValue.detectedPeople.isEmpty {
                                DetectedPeopleSection(faces: Binding(
                                    get: { appState.metadataBinding.wrappedValue.detectedPeople },
                                    set: { newValue in
                                        var metadata = appState.metadataBinding.wrappedValue
                                        metadata.detectedPeople = newValue
                                        appState.metadataBinding.wrappedValue = metadata
                                    }
                                ))
                            }

                            if !appState.metadataBinding.wrappedValue.detectedPlaces.isEmpty {
                                DetectedPlacesSection(places: appState.metadataBinding.wrappedValue.detectedPlaces)
                            }
                        }
                        .padding(.horizontal, 4)
                    }

                    Spacer()
                }
                .padding(12)
            }
            .sheet(isPresented: $showSaveTemplateDialog) {
                SaveTemplateDialog(
                    templateName: $templateName,
                    onSave: { name in
                        saveCurrentAsTemplate(name: name)
                        showSaveTemplateDialog = false
                    },
                    onCancel: {
                        showSaveTemplateDialog = false
                    }
                )
                .presentationDetents([.fraction(0.3)])
            }
            .sheet(isPresented: $showDiffDialog) {
                if let diff = currentDiff, let template = pendingTemplateToDiff {
                    MetadataDiffDialog(
                        templateName: template.name,
                        diff: diff,
                        onApply: {
                            confirmApplyTemplate(template)
                        },
                        onCancel: {
                            showDiffDialog = false
                            pendingTemplateToDiff = nil
                            currentDiff = nil
                        }
                    )
                    .presentationDetents([.medium, .large])
                }
            }
        }
    }

    // MARK: - Template Management

    @MainActor
    private func saveCurrentAsTemplate(name: String) {
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        guard !trimmedName.isEmpty else {
            showStatus("Enter a template name to save.", style: .warning)
            return
        }

        let metadata = appState.metadataBinding.wrappedValue

        // Auto-populate camera model from current photo
        let cameraModel = MetadataTemplateManager.normalizeCameraModel(metadata.cameraInfo.model)

        let template = MetadataTemplate(
            name: trimmedName,
            description: "",
            templateData: metadata.editableMetadata,
            cameraModel: cameraModel
        )
        MetadataTemplateManager.shared.saveTemplate(template)
        templates = MetadataTemplateManager.shared.sortedByUsage
        showStatus("Saved template \"\(trimmedName)\".", style: .success)
    }

    @MainActor
    private func applyTemplate(_ template: MetadataTemplate) {
        let currentMetadata = appState.metadataBinding.wrappedValue
        var proposedMetadata = currentMetadata
        template.apply(to: &proposedMetadata, mergeKeywords: true)

        // Calculate diff and show preview
        let diff = MetadataDiff(
            from: currentMetadata.editableMetadata,
            to: proposedMetadata.editableMetadata
        )

        if diff.changes.isEmpty {
            showStatus("Template \"\(template.name)\" has no changes for this photo.", style: .info)
        }

        pendingTemplateToDiff = template
        currentDiff = diff
        showDiffDialog = true
    }

    @MainActor
    private func confirmApplyTemplate(_ template: MetadataTemplate) {
        var metadata = appState.metadataBinding.wrappedValue
        template.apply(to: &metadata, mergeKeywords: true)
        appState.metadataBinding.wrappedValue = metadata
        MetadataTemplateManager.shared.markUsed(template.id)
        templates = MetadataTemplateManager.shared.sortedByUsage
        showDiffDialog = false
        pendingTemplateToDiff = nil
        currentDiff = nil
        showStatus("Applied template \"\(template.name)\".", style: .success)
    }

    // MARK: - Detection

    private func runDetection() async {
        guard let photo = appState.selectedPhoto,
              let cgImage = photo.loadFullResolution() else {
            await MainActor.run {
                showStatus("Could not load image for detection.", style: .error)
            }
            return
        }

        await MainActor.run {
            isDetecting = true
            statusMessage = nil
        }

        do {
            let (people, places) = try await MetadataDetector.shared.detectMetadata(in: cgImage)

            await MainActor.run {
                var metadata = appState.metadataBinding.wrappedValue
                metadata.detectedPeople = people
                metadata.detectedPlaces = places
                metadata.mlDetectionEnabled = true
                appState.metadataBinding.wrappedValue = metadata
                isDetecting = false
                showStatus(detectionSummary(people: people.count, places: places.count), style: .success)
            }
        } catch {
            await MainActor.run {
                isDetecting = false
                showStatus("Detection failed: \(error.localizedDescription)", style: .error)
            }
        }
    }

    @MainActor
    private func showStatus(_ message: String, style: MetadataEditorStatus.Style) {
        let status = MetadataEditorStatus(message: message, style: style)
        withAnimation(.easeInOut(duration: 0.16)) {
            statusMessage = status
        }

        Task {
            try? await Task.sleep(nanoseconds: 3_500_000_000)
            await MainActor.run {
                guard statusMessage?.id == status.id else { return }
                withAnimation(.easeInOut(duration: 0.16)) {
                    statusMessage = nil
                }
            }
        }
    }

    private func detectionSummary(people: Int, places: Int) -> String {
        if people == 0 && places == 0 {
            return "Detection complete. No people or scenes found."
        }

        var parts: [String] = []
        if people == 1 {
            parts.append("1 person")
        } else if people > 1 {
            parts.append("\(people) people")
        }

        if places == 1 {
            parts.append("1 scene")
        } else if places > 1 {
            parts.append("\(places) scenes")
        }

        return "Detection complete: \(parts.joined(separator: ", "))."
    }
}

// MARK: - Keyword Suggestion (auto-tagging)

extension MetadataEditorView {
    @MainActor
    private func autoTagKeywords() {
        let currentMetadata = appState.metadataBinding.wrappedValue
        let detectedPlaces = currentMetadata.detectedPlaces
        let faceCount = currentMetadata.detectedPeople.count

        let suggestions = KeywordSuggester.suggestKeywords(
            from: detectedPlaces,
            faceCount: faceCount
        )

        // Add suggestions that aren't already in keywords
        var updatedMetadata = currentMetadata
        let existingKeywords = Set(updatedMetadata.editableMetadata.keywords)
        let newKeywords = suggestions.filter { !existingKeywords.contains($0) }

        updatedMetadata.editableMetadata.keywords.append(contentsOf: newKeywords)
        appState.metadataBinding.wrappedValue = updatedMetadata

        if newKeywords.isEmpty {
            showStatus("No new keyword suggestions to add.", style: .info)
        } else if newKeywords.count == 1 {
            showStatus("Added 1 keyword suggestion.", style: .success)
        } else {
            showStatus("Added \(newKeywords.count) keyword suggestions.", style: .success)
        }
    }
}

#Preview {
    MetadataEditorView()
        .environmentObject(AppState())
}
