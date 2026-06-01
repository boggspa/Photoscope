//
//  EditSidebarView.swift
//  Photoscope
//
//  TabView container for Edit and Metadata views

import SwiftUI

struct EditSidebarView: View {
    @EnvironmentObject var appState: AppState
    @State private var selectedTab: EditTab = .edit

    enum EditTab {
        case edit
        case metadata
    }

    var body: some View {
        VStack(spacing: 0) {
            // ── Tab Selector ─────────────────────────────────────────────────
            HStack(spacing: 0) {
                TabButton(
                    title: "Edit",
                    isSelected: selectedTab == .edit,
                    action: { selectedTab = .edit }
                )

                TabButton(
                    title: "Metadata",
                    isSelected: selectedTab == .metadata,
                    action: { selectedTab = .metadata }
                )

                Spacer()
            }
            .padding(5)
            .background(PhotoscopeTheme.headerFill)
            .overlay(Rectangle().fill(PhotoscopeTheme.hairline).frame(height: 0.7), alignment: .bottom)

            // ── Tab Content ──────────────────────────────────────────────────
            Group {
                switch selectedTab {
                case .edit:
                    VStack(spacing: 0) {
                        SnapshotPanelView()

                        Rectangle()
                            .fill(PhotoscopeTheme.hairline)
                            .frame(height: 0.7)

                        ColorCorrectionView()
                    }
                case .metadata:
                    MetadataEditorView()
                }
            }
        }
        .background(PhotoscopeTheme.panelFill.opacity(0.82))
    }
}

// MARK: - Tab Button

struct TabButton: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(isSelected ? Color.white.opacity(0.95) : PhotoscopeTheme.textSecondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, alignment: .center)
                .background(
                    RoundedRectangle(cornerRadius: PhotoscopeTheme.controlCorner, style: .continuous)
                        .fill(isSelected ? PhotoscopeTheme.accent.opacity(0.24) : PhotoscopeTheme.controlFill)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: PhotoscopeTheme.controlCorner, style: .continuous)
                        .stroke(isSelected ? PhotoscopeTheme.accent.opacity(0.55) : PhotoscopeTheme.hairline, lineWidth: 0.7)
                )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Snapshot Panel

struct SnapshotPanelView: View {
    @EnvironmentObject var appState: AppState
    @State private var isExpanded = true
    @State private var snapshotName = ""

    private var defaultName: String {
        "Snapshot \(appState.editSnapshots.count + 1)"
    }

    private var hasPhoto: Bool {
        appState.selectedPhoto != nil
    }

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    TextField(defaultName, text: $snapshotName)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: PhotoscopeTheme.controlCorner, style: .continuous)
                                .fill(PhotoscopeTheme.controlFill)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: PhotoscopeTheme.controlCorner, style: .continuous)
                                .stroke(PhotoscopeTheme.hairline, lineWidth: 0.7)
                        )

                    Button {
                        appState.createEditSnapshot(named: snapshotName)
                        snapshotName = ""
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 11, weight: .bold))
                            .frame(width: 26, height: 26)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(hasPhoto ? PhotoscopeTheme.textPrimary : PhotoscopeTheme.textSecondary.opacity(0.55))
                    .background(
                        RoundedRectangle(cornerRadius: PhotoscopeTheme.controlCorner, style: .continuous)
                            .fill(PhotoscopeTheme.accent.opacity(hasPhoto ? 0.22 : 0.08))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: PhotoscopeTheme.controlCorner, style: .continuous)
                            .stroke(PhotoscopeTheme.accent.opacity(hasPhoto ? 0.45 : 0.16), lineWidth: 0.7)
                    )
                    .disabled(!hasPhoto)
                    .help("Save the current base adjustments, layers, and selected layer")
                }

                if appState.editSnapshots.isEmpty {
                    Text(hasPhoto ? "No snapshots yet." : "Select a photo to save snapshots.")
                        .font(.system(size: 11))
                        .foregroundStyle(PhotoscopeTheme.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 2)
                } else {
                    VStack(spacing: 5) {
                        ForEach(appState.editSnapshots) { snapshot in
                            SnapshotRow(snapshot: snapshot)
                        }
                    }
                }
            }
            .padding(.top, 8)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "camera.metering.center.weighted")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(PhotoscopeTheme.accent)

                Text("Snapshots")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(PhotoscopeTheme.textPrimary)

                Text("\(appState.editSnapshots.count)")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(PhotoscopeTheme.textSecondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(
                        Capsule()
                            .fill(PhotoscopeTheme.controlFill)
                    )

                Spacer()
            }
        }
        .padding(10)
        .background(PhotoscopeTheme.panelFill.opacity(0.72))
    }
}

private struct SnapshotRow: View {
    @EnvironmentObject var appState: AppState
    let snapshot: EditSnapshot

    private var createdDate: String {
        snapshot.createdAt.formatted(date: .omitted, time: .shortened)
    }

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(snapshot.name)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(PhotoscopeTheme.textPrimary)
                    .lineLimit(1)

                Text("\(createdDate) · \(snapshot.correctionLayers.count) layers")
                    .font(.system(size: 10))
                    .foregroundStyle(PhotoscopeTheme.textSecondary)
            }

            Spacer(minLength: 4)

            Button("Apply") {
                appState.applyEditSnapshot(id: snapshot.id)
            }
            .font(.system(size: 10, weight: .semibold))
            .buttonStyle(.plain)
            .foregroundStyle(PhotoscopeTheme.accent)

            Button {
                appState.deleteEditSnapshot(id: snapshot.id)
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 10, weight: .semibold))
            }
            .buttonStyle(.plain)
            .foregroundStyle(PhotoscopeTheme.textSecondary)
            .help("Delete snapshot")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: PhotoscopeTheme.controlCorner, style: .continuous)
                .fill(PhotoscopeTheme.controlFill.opacity(0.78))
        )
        .overlay(
            RoundedRectangle(cornerRadius: PhotoscopeTheme.controlCorner, style: .continuous)
                .stroke(PhotoscopeTheme.hairline, lineWidth: 0.7)
        )
    }
}

#Preview {
    EditSidebarView()
        .environmentObject(AppState())
}
