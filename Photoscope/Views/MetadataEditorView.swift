//
//  MetadataEditorView.swift
//  Photoscope
//

import SwiftUI
import CoreLocation

struct MetadataEditorView: View {
    @EnvironmentObject var appState: AppState
    @State private var isDetecting = false
    @State private var detectionError: String?
    @State private var showSaveTemplateDialog = false
    @State private var templateName = ""
    @State private var templates = MetadataTemplateManager.shared.sortedByUsage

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
                    Divider()
                    HStack(spacing: 8) {
                        Text("Templates:")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                        Menu {
                            ForEach(templates) { template in
                                Button(template.name) {
                                    applyTemplate(template)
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
                        }
                        .buttonStyle(.bordered)
                        Spacer()
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                }
            }
            .background(Color(nsColor: .controlBackgroundColor))
            .border(Color(nsColor: .separatorColor), width: 1)

            // ── Content ──────────────────────────────────────────────────────
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    // Camera Capture Info (read-only)
                    CameraInfoSection(metadata: appState.metadataBinding.wrappedValue.cameraInfo)

                    Divider()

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
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 11))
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
                            .border(Color(nsColor: .separatorColor), width: 1)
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
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 11))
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
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 11))
                        }
                    }
                    .padding(.horizontal, 4)
                    .onAppear {
                        appState.loadMetadataForCurrentPhoto()
                    }

                    Divider()

                    // Keywords
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Keywords")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.secondary)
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

                    Divider()

                    // Location
                    LocationEditorView(location: Binding(
                        get: { appState.metadataBinding.wrappedValue.editableMetadata.location },
                        set: { newValue in
                            var metadata = appState.metadataBinding.wrappedValue
                            metadata.editableMetadata.location = newValue
                            appState.metadataBinding.wrappedValue = metadata
                        }
                    ))

                    Divider()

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

                    if let error = detectionError {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.circle")
                                .foregroundStyle(.red)
                            Text(error)
                                .font(.system(size: 10))
                                .foregroundStyle(.red)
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
        }
    }

    // MARK: - Template Management

    private func saveCurrentAsTemplate(name: String) {
        guard !name.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        let metadata = appState.metadataBinding.wrappedValue
        let template = MetadataTemplate(
            name: name.trimmingCharacters(in: .whitespaces),
            description: "",
            templateData: metadata.editableMetadata
        )
        MetadataTemplateManager.shared.saveTemplate(template)
        templates = MetadataTemplateManager.shared.sortedByUsage
    }

    private func applyTemplate(_ template: MetadataTemplate) {
        var metadata = appState.metadataBinding.wrappedValue
        template.apply(to: &metadata, mergeKeywords: true)
        appState.metadataBinding.wrappedValue = metadata
        MetadataTemplateManager.shared.markUsed(template.id)
        templates = MetadataTemplateManager.shared.sortedByUsage
    }

    // MARK: - Detection

    private func runDetection() async {
        guard let photo = appState.selectedPhoto,
              let cgImage = photo.loadFullResolution() else {
            detectionError = "Could not load image"
            return
        }

        isDetecting = true
        detectionError = nil

        do {
            let (people, places) = try await MetadataDetector.shared.detectMetadata(in: cgImage)

            await MainActor.run {
                var metadata = appState.metadataBinding.wrappedValue
                metadata.detectedPeople = people
                metadata.detectedPlaces = places
                metadata.mlDetectionEnabled = true
                appState.metadataBinding.wrappedValue = metadata
                isDetecting = false
            }
        } catch {
            await MainActor.run {
                detectionError = error.localizedDescription
                isDetecting = false
            }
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
            .background(Color(nsColor: .controlBackgroundColor))
            .cornerRadius(4)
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
                        .background(Color.blue.opacity(0.2))
                        .cornerRadius(4)
                    }
                }
            }

            // Add new keyword
            HStack(spacing: 6) {
                TextField("Add keyword...", text: $newKeyword)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 10))

                Button {
                    if !newKeyword.trimmingCharacters(in: .whitespaces).isEmpty {
                        keywords.append(newKeyword)
                        newKeyword = ""
                    }
                } label: {
                    Image(systemName: "plus")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.blue)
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
                .buttonStyle(.bordered)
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
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 10))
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
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 10))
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
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 10))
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
                    .background(Color.blue.opacity(0.05))
                    .cornerRadius(4)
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

        let geocoder = CLGeocoder()
        let location = CLLocation(latitude: lat, longitude: lng)

        geocoder.reverseGeocodeLocation(location) { placemarks, error in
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
                } else {
                    geocodeError = "No address found"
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
                                .textFieldStyle(.roundedBorder)
                                .font(.system(size: 10))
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
                    .background(Color(nsColor: .controlBackgroundColor))
                    .cornerRadius(4)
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
                    .background(Color(nsColor: .controlBackgroundColor))
                    .cornerRadius(4)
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
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 11))

            HStack(spacing: 8) {
                Button("Cancel") {
                    onCancel()
                }
                .buttonStyle(.bordered)

                Button("Save") {
                    onSave(templateName)
                }
                .buttonStyle(.borderedProminent)
                .disabled(templateName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(16)
    }
}

#Preview {
    MetadataEditorView()
        .environmentObject(AppState())
}
