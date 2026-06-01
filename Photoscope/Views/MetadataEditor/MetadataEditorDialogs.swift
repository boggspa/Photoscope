//
//  MetadataEditorDialogs.swift
//  Photoscope
//

import CoreLocation
import SwiftUI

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
                                .emptyTextOverlay(when: face.userLabel.isEmpty) {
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

// MARK: - Empty text overlay

extension View {
    func emptyTextOverlay<Content: View>(when shouldShow: Bool, alignment: Alignment = .leading, @ViewBuilder content: () -> Content) -> some View {
        ZStack(alignment: alignment) {
            content().opacity(shouldShow ? 1 : 0)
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
