//
//  BatchMetadataEditorView.swift
//  Photoscope
//

import SwiftUI

struct BatchMetadataEditorView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) var dismiss

    @State private var selectedPhotoIDs: Set<UUID> = []
    @State private var batchArtist = ""
    @State private var batchCopyright = ""
    @State private var batchKeywords: [String] = []
    @State private var newKeyword = ""
    @State private var mergeKeywords = true
    @State private var applyLocation = false
    @State private var batchLatitude = ""
    @State private var batchLongitude = ""

    var selectedCount: Int { selectedPhotoIDs.count }
    var canApply: Bool { selectedCount > 0 && (!batchArtist.isEmpty || !batchCopyright.isEmpty || !batchKeywords.isEmpty) }

    var body: some View {
        VStack(spacing: 0) {
            // ── Header ───────────────────────────────────────────────────────
            HStack {
                Text("Batch Edit Metadata")
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                Button("Cancel") { dismiss() }
                    .buttonStyle(.bordered)
                Button("Apply to \(selectedCount)") { applyBatchChanges() }
                    .buttonStyle(.borderedProminent)
                    .disabled(!canApply)
            }
            .padding(12)
            .background(Color(nsColor: .controlBackgroundColor))
            .border(Color(nsColor: .separatorColor), width: 1)

            HSplitView {
                // ── Left: Photo selection ─────────────────────────────────────
                VStack(spacing: 0) {
                    HStack {
                        Text("Select Photos")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button(action: { selectedPhotoIDs = Set(appState.importedPhotos.map { $0.id }) }) {
                            Text("All")
                                .font(.system(size: 10))
                        }
                        .buttonStyle(.bordered)
                        Button(action: { selectedPhotoIDs.removeAll() }) {
                            Text("None")
                                .font(.system(size: 10))
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding(10)
                    .border(Color(nsColor: .separatorColor), width: 0.5)

                    ScrollView {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(appState.importedPhotos) { photo in
                                HStack(spacing: 8) {
                                    Image(systemName: selectedPhotoIDs.contains(photo.id) ? "checkmark.square.fill" : "square")
                                        .font(.system(size: 11))
                                        .foregroundStyle(selectedPhotoIDs.contains(photo.id) ? .blue : .secondary)
                                    Text(photo.displayName)
                                        .font(.system(size: 10))
                                        .lineLimit(1)
                                    Spacer()
                                }
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    if selectedPhotoIDs.contains(photo.id) {
                                        selectedPhotoIDs.remove(photo.id)
                                    } else {
                                        selectedPhotoIDs.insert(photo.id)
                                    }
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(selectedPhotoIDs.contains(photo.id) ? Color.blue.opacity(0.1) : Color.clear)
                            }
                        }
                        .padding(6)
                    }
                }
                .frame(minWidth: 150, idealWidth: 200, maxWidth: 280)

                // ── Right: Batch edit form ───────────────────────────────────
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        // Artist
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Artist/Photographer")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(.secondary)
                            TextField("(optional)", text: $batchArtist)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(size: 10))
                        }

                        // Copyright
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Copyright")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(.secondary)
                            TextField("(optional)", text: $batchCopyright)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(size: 10))
                        }

                        Divider()

                        // Keywords
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("Keywords")
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Toggle("Merge with existing", isOn: $mergeKeywords)
                                    .font(.system(size: 9))
                            }

                            // Existing tags
                            if !batchKeywords.isEmpty {
                                VStack(alignment: .leading, spacing: 6) {
                                    ForEach(batchKeywords, id: \.self) { keyword in
                                        HStack(spacing: 4) {
                                            Text(keyword)
                                                .font(.system(size: 10))
                                                .lineLimit(1)
                                            Spacer()
                                            Button {
                                                batchKeywords.removeAll { $0 == keyword }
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

                            // Add keyword
                            HStack(spacing: 6) {
                                TextField("Add keyword...", text: $newKeyword)
                                    .textFieldStyle(.roundedBorder)
                                    .font(.system(size: 10))

                                Button {
                                    if !newKeyword.trimmingCharacters(in: .whitespaces).isEmpty {
                                        batchKeywords.append(newKeyword)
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

                        Divider()

                        // Location
                        VStack(alignment: .leading, spacing: 8) {
                            Toggle("Set Location for All", isOn: $applyLocation)
                                .font(.system(size: 10))

                            if applyLocation {
                                HStack(spacing: 8) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("Latitude")
                                            .font(.system(size: 9))
                                            .foregroundStyle(.secondary)
                                        TextField("", text: $batchLatitude)
                                            .textFieldStyle(.roundedBorder)
                                            .font(.system(size: 10))
                                    }
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("Longitude")
                                            .font(.system(size: 9))
                                            .foregroundStyle(.secondary)
                                        TextField("", text: $batchLongitude)
                                            .textFieldStyle(.roundedBorder)
                                            .font(.system(size: 10))
                                    }
                                }
                            }
                        }

                        Spacer()
                    }
                    .padding(12)
                }
            }
        }
    }

    // MARK: - Apply Changes

    private func applyBatchChanges() {
        let photoIDs = Array(selectedPhotoIDs)

        var location: (latitude: Double, longitude: Double)? = nil
        if applyLocation {
            if let lat = Double(batchLatitude.trimmingCharacters(in: .whitespaces)),
               let lng = Double(batchLongitude.trimmingCharacters(in: .whitespaces)) {
                location = (latitude: lat, longitude: lng)
            }
        }

        appState.applyBatchMetadata(
            toPhotosWithIDs: photoIDs,
            artist: batchArtist.isEmpty ? nil : batchArtist,
            copyright: batchCopyright.isEmpty ? nil : batchCopyright,
            keywords: batchKeywords,
            mergeKeywords: mergeKeywords,
            location: location
        )

        dismiss()
    }
}

#Preview {
    BatchMetadataEditorView()
        .environmentObject(AppState())
}
