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
                            let currentCameraModel = appState.metadataBinding.wrappedValue.cameraInfo.model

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

private struct MetadataEditorStatus: Identifiable, Equatable {
    enum Style: Equatable {
        case success
        case warning
        case error
        case info
    }

    let id = UUID()
    let message: String
    let style: Style
}

private struct MetadataEditorStatusCapsule: View {
    let status: MetadataEditorStatus

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: iconName)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(tint)
            Text(status.message)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.primary)
                .lineLimit(2)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: PhotoscopeTheme.controlCorner, style: .continuous)
                .fill(tint.opacity(0.12))
        )
        .overlay(
            RoundedRectangle(cornerRadius: PhotoscopeTheme.controlCorner, style: .continuous)
                .stroke(tint.opacity(0.28), lineWidth: 0.7)
        )
    }

    private var iconName: String {
        switch status.style {
        case .success: return "checkmark.circle.fill"
        case .warning: return "exclamationmark.triangle.fill"
        case .error: return "exclamationmark.circle.fill"
        case .info: return "info.circle.fill"
        }
    }

    private var tint: Color {
        switch status.style {
        case .success: return .green
        case .warning: return .orange
        case .error: return .red
        case .info: return PhotoscopeTheme.accent
        }
    }
}

// MARK: - Camera Info Section

struct CameraInfoSection: View {
    let metadata: CameraInfo

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Camera Info")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 6) {
                if let make = metadata.make, !make.isEmpty {
                    HStack(spacing: 12) {
                        Text("Camera")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .frame(width: 70, alignment: .leading)
                        Text(make)
                            .font(.system(size: 10))
                            .lineLimit(1)
                    }
                }

                if let model = metadata.model, !model.isEmpty {
                    HStack(spacing: 12) {
                        Text("Model")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .frame(width: 70, alignment: .leading)
                        Text(model)
                            .font(.system(size: 10))
                            .lineLimit(1)
                    }
                }

                if let lens = metadata.lensModel, !lens.isEmpty {
                    HStack(spacing: 12) {
                        Text("Lens")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .frame(width: 70, alignment: .leading)
                        Text(lens)
                            .font(.system(size: 10))
                            .lineLimit(1)
                    }
                }

                if let focal = metadata.focalLength {
                    HStack(spacing: 12) {
                        Text("Focal Length")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .frame(width: 70, alignment: .leading)
                        Text(String(format: "%.1f mm", focal))
                            .font(.system(size: 10))
                    }
                }

                if let aperture = metadata.aperture {
                    HStack(spacing: 12) {
                        Text("Aperture")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .frame(width: 70, alignment: .leading)
                        Text(String(format: "ƒ/%.1f", aperture))
                            .font(.system(size: 10))
                    }
                }

                if let shutter = metadata.shutterSpeed {
                    HStack(spacing: 12) {
                        Text("Shutter Speed")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .frame(width: 70, alignment: .leading)
                        Text(shutter)
                            .font(.system(size: 10))
                    }
                }

                if let iso = metadata.iso {
                    HStack(spacing: 12) {
                        Text("ISO")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .frame(width: 70, alignment: .leading)
                        Text("\(iso)")
                            .font(.system(size: 10))
                    }
                }

                if let date = metadata.dateTimeOriginal {
                    HStack(spacing: 12) {
                        Text("Date Taken")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .frame(width: 70, alignment: .leading)
                        Text(date.formatted(date: .abbreviated, time: .standard))
                            .font(.system(size: 10))
                    }
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .proCard(cornerRadius: PhotoscopeTheme.cardCorner)
        }
    }
}

// MARK: - Keyword Tag View

struct KeywordTagView: View {
    @Binding var keywords: [String]
    @State private var newKeyword = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Existing tags (wrapping layout)
            if !keywords.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(keywords, id: \.self) { keyword in
                        HStack(spacing: 4) {
                            Text(keyword)
                                .font(.system(size: 10))
                                .lineLimit(1)
                            Spacer()
                            Button {
                                keywords.removeAll { $0 == keyword }
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 8, weight: .semibold))
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            RoundedRectangle(cornerRadius: PhotoscopeTheme.controlCorner, style: .continuous)
                                .fill(PhotoscopeTheme.accent.opacity(0.16))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: PhotoscopeTheme.controlCorner, style: .continuous)
                                .stroke(PhotoscopeTheme.accent.opacity(0.30), lineWidth: 0.7)
                        )
                    }
                }
            }

            // Add new keyword
            HStack(spacing: 6) {
                TextField("Add keyword...", text: $newKeyword)
                    .textFieldStyle(.plain)
                    .font(.system(size: 10))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .proCard(cornerRadius: PhotoscopeTheme.controlCorner)

                Button {
                    if !newKeyword.trimmingCharacters(in: .whitespaces).isEmpty {
                        keywords.append(newKeyword)
                        newKeyword = ""
                    }
                } label: {
                    Image(systemName: "plus")
                }
                .buttonStyle(.plain)
                .foregroundStyle(PhotoscopeTheme.accent)
                .disabled(newKeyword.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }
}

// MARK: - Location Editor

struct LocationEditorView: View {
    @Binding var location: GPSLocation
    @State private var geocodedAddress = ""
    @State private var isGeocoding = false
    @State private var geocodeError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Location")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    reverseGeocode()
                } label: {
                    Image(systemName: "location.magnifyingglass")
                        .font(.system(size: 10))
                }
                .buttonStyle(.plain)
                .foregroundStyle(PhotoscopeTheme.textSecondary)
                .padding(6)
                .proCard(cornerRadius: PhotoscopeTheme.controlCorner)
                .disabled(!hasValidCoordinates || isGeocoding)
                .help("Look up address from coordinates")
            }
            .padding(.horizontal, 4)

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text("Latitude")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .frame(width: 60, alignment: .leading)

                    TextField("", value: Binding(
                        get: { location.latitude ?? 0 },
                        set: { location.latitude = $0 }
                    ), format: .number)
                    .textFieldStyle(.plain)
                    .font(.system(size: 10))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .proCard(cornerRadius: PhotoscopeTheme.controlCorner)
                }

                HStack(spacing: 8) {
                    Text("Longitude")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .frame(width: 60, alignment: .leading)

                    TextField("", value: Binding(
                        get: { location.longitude ?? 0 },
                        set: { location.longitude = $0 }
                    ), format: .number)
                    .textFieldStyle(.plain)
                    .font(.system(size: 10))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .proCard(cornerRadius: PhotoscopeTheme.controlCorner)
                }

                HStack(spacing: 8) {
                    Text("Altitude")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .frame(width: 60, alignment: .leading)

                    TextField("", value: Binding(
                        get: { location.altitude ?? 0 },
                        set: { location.altitude = $0 }
                    ), format: .number)
                    .textFieldStyle(.plain)
                    .font(.system(size: 10))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .proCard(cornerRadius: PhotoscopeTheme.controlCorner)
                }

                // Geocoded address display
                if !geocodedAddress.isEmpty {
                    HStack(spacing: 0) {
                        Image(systemName: "mappin.circle.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(.blue)
                        Text(geocodedAddress)
                            .font(.system(size: 9))
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                        Spacer()
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: PhotoscopeTheme.controlCorner, style: .continuous)
                            .fill(PhotoscopeTheme.accent.opacity(0.08))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: PhotoscopeTheme.controlCorner, style: .continuous)
                            .stroke(PhotoscopeTheme.accent.opacity(0.18), lineWidth: 0.7)
                    )
                }

                if let error = geocodeError {
                    HStack(spacing: 4) {
                        Image(systemName: "exclamationmark.circle")
                            .font(.system(size: 10))
                            .foregroundStyle(.red)
                        Text(error)
                            .font(.system(size: 9))
                            .foregroundStyle(.red)
                    }
                }
            }
            .padding(.horizontal, 4)
        }
    }

    private var hasValidCoordinates: Bool {
        (location.latitude ?? 0) != 0 && (location.longitude ?? 0) != 0
    }

    private func reverseGeocode() {
        guard let lat = location.latitude, let lng = location.longitude else { return }

        isGeocoding = true
        geocodeError = nil

        // Check cache first
        Task {
            if let cachedAddress = await ReverseGeocodingCache.shared.lookup(latitude: lat, longitude: lng) {
                DispatchQueue.main.async {
                    isGeocoding = false
                    geocodedAddress = cachedAddress
                    geocodeError = nil
                }
                return
            }

            // Cache miss: use CLGeocoder
            let geocoder = CLGeocoder()
            let clLocation = CLLocation(latitude: lat, longitude: lng)

            geocoder.reverseGeocodeLocation(clLocation) { placemarks, error in
                DispatchQueue.main.async {
                    isGeocoding = false

                    if let error = error {
                        geocodeError = "Failed to find address"
                        return
                    }

                    if let placemark = placemarks?.first {
                        let address = formatAddress(from: placemark)
                        geocodedAddress = address
                        geocodeError = nil

                        // Cache the result
                        Task {
                            await ReverseGeocodingCache.shared.store(latitude: lat, longitude: lng, address: address)
                        }
                    } else {
                        geocodeError = "No address found"
                    }
                }
            }
        }
    }

    private func formatAddress(from placemark: CLPlacemark) -> String {
        var parts: [String] = []

        if let name = placemark.name {
            parts.append(name)
        }
        if let city = placemark.locality {
            parts.append(city)
        }
        if let state = placemark.administrativeArea {
            parts.append(state)
        }
        if let country = placemark.country {
            parts.append(country)
        }

        return parts.joined(separator: ", ")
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

// MARK: - Detected People Section

struct DetectedPeopleSection: View {
    @Binding var faces: [DetectedFace]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Detected People (\(faces.count))")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 6) {
                ForEach($faces) { $face in
                    HStack(spacing: 8) {
                        Image(systemName: "person.crop.square")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)

                        VStack(alignment: .leading, spacing: 4) {
                            // Editable name label
                            TextField("Person name", text: $face.userLabel)
                                .textFieldStyle(.plain)
                                .font(.system(size: 10))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .proCard(cornerRadius: PhotoscopeTheme.controlCorner)
                                .placeholder(when: face.userLabel.isEmpty) {
                                    Text("Unlabeled person")
                                        .foregroundStyle(.secondary)
                                        .font(.system(size: 10))
                                }

                            Text(String(format: "%.0f%% confidence", face.confidence * 100))
                                .font(.system(size: 9))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .proCard(cornerRadius: PhotoscopeTheme.cardCorner)
                }
            }
        }
    }
}

// MARK: - Placeholder modifier for TextFields

extension View {
    func placeholder<Content: View>(when shouldShow: Bool, alignment: Alignment = .leading, @ViewBuilder placeholder: () -> Content) -> some View {
        ZStack(alignment: alignment) {
            placeholder().opacity(shouldShow ? 1 : 0)
            self
        }
    }
}

// MARK: - Detected Places Section

struct DetectedPlacesSection: View {
    let places: [DetectedPlace]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Detected Scenes (\(places.count))")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 6) {
                ForEach(places) { place in
                    HStack(spacing: 8) {
                        Image(systemName: "map")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(place.sceneType)
                                .font(.system(size: 10))
                            Text(String(format: "%.0f%% confidence", place.confidence * 100))
                                .font(.system(size: 9))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .proCard(cornerRadius: PhotoscopeTheme.cardCorner)
                }
            }
        }
    }
}

// MARK: - Flow Layout for Tags (HStack wrapping)

/// Simple horizontal layout that wraps keywords - uses HStack with Spacer for simplicity
struct FlowLayoutWrapper<Content: View>: View {
    let spacing: CGFloat
    let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            content()
        }
    }
}

// MARK: - Save Template Dialog

struct SaveTemplateDialog: View {
    @Binding var templateName: String
    let onSave: (String) -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Text("Save as Template")
                .font(.system(size: 14, weight: .semibold))

            TextField("Template name", text: $templateName)
                .textFieldStyle(.plain)
                .font(.system(size: 11))
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .proCard(cornerRadius: PhotoscopeTheme.controlCorner)

            HStack(spacing: 8) {
                Button("Cancel") {
                    onCancel()
                }
                .buttonStyle(.plain)
                .foregroundStyle(PhotoscopeTheme.textSecondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .proCard(cornerRadius: PhotoscopeTheme.controlCorner)

                Button("Save") {
                    onSave(templateName)
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.white.opacity(0.95))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: PhotoscopeTheme.controlCorner, style: .continuous)
                        .fill(PhotoscopeTheme.accent.opacity(0.82))
                )
                .disabled(templateName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(16)
        .background(PhotoscopeTheme.panelFill.opacity(0.94))
    }
}

// MARK: - Metadata Diff Dialog

struct MetadataDiffDialog: View {
    let templateName: String
    let diff: MetadataDiff
    let onApply: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            // Header
            VStack(alignment: .leading, spacing: 4) {
                Text("Apply Template")
                    .font(.system(size: 14, weight: .semibold))
                HStack(spacing: 8) {
                    Text(templateName)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    Text(diff.summary)
                        .font(.system(size: 10))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            RoundedRectangle(cornerRadius: PhotoscopeTheme.controlCorner, style: .continuous)
                                .fill(PhotoscopeTheme.accent.opacity(0.14))
                        )
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 12)

            HairlineDivider()

            // Changes list
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    if diff.changes.isEmpty {
                        Text("No changes")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .padding(12)
                    } else {
                        ForEach(Array(diff.changes.enumerated()), id: \.offset) { _, change in
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Image(systemName: changeTypeIcon(change.type))
                                        .font(.system(size: 9, weight: .semibold))
                                        .foregroundStyle(changeTypeColor(change.type))
                                    Text(change.fieldName)
                                        .font(.system(size: 10, weight: .medium))
                                    Spacer()
                                }

                                if !change.oldValue.isEmpty {
                                    HStack(spacing: 4) {
                                        Text("−")
                                            .foregroundStyle(.red)
                                            .font(.system(size: 9))
                                        Text(change.oldValue)
                                            .font(.system(size: 9))
                                            .foregroundStyle(.red.opacity(0.7))
                                            .lineLimit(1)
                                    }
                                }

                                if !change.newValue.isEmpty {
                                    HStack(spacing: 4) {
                                        Text("+")
                                            .foregroundStyle(.green)
                                            .font(.system(size: 9))
                                        Text(change.newValue)
                                            .font(.system(size: 9))
                                            .foregroundStyle(.green.opacity(0.7))
                                            .lineLimit(1)
                                    }
                                }
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .proCard(cornerRadius: PhotoscopeTheme.cardCorner)
                        }
                    }
                }
                .padding(8)
            }

            HairlineDivider()

            // Buttons
            HStack(spacing: 8) {
                Button("Cancel") {
                    onCancel()
                }
                .buttonStyle(.plain)
                .foregroundStyle(PhotoscopeTheme.textSecondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .proCard(cornerRadius: PhotoscopeTheme.controlCorner)

                Spacer()

                Button("Apply") {
                    onApply()
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.white.opacity(0.95))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: PhotoscopeTheme.controlCorner, style: .continuous)
                        .fill(PhotoscopeTheme.accent.opacity(0.82))
                )
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 12)
        }
        .background(PhotoscopeTheme.panelFill.opacity(0.94))
    }

    private func changeTypeIcon(_ type: FieldChange.ChangeType) -> String {
        switch type {
        case .added: return "plus.circle.fill"
        case .removed: return "minus.circle.fill"
        case .modified: return "pencil.circle.fill"
        }
    }

    private func changeTypeColor(_ type: FieldChange.ChangeType) -> Color {
        switch type {
        case .added: return .green
        case .removed: return .red
        case .modified: return .blue
        }
    }
}

#Preview {
    MetadataEditorView()
        .environmentObject(AppState())
}
