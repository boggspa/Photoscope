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
            .background(Color(nsColor: .controlBackgroundColor))
            .border(Color(nsColor: .separatorColor), width: 0.5)

            // ── Tab Content ──────────────────────────────────────────────────
            Group {
                switch selectedTab {
                case .edit:
                    ColorCorrectionView()
                case .metadata:
                    MetadataEditorView()
                }
            }
        }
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
                .foregroundStyle(isSelected ? .white : .secondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .center)
                .background(
                    isSelected ?
                    Color.accentColor :
                    Color(nsColor: .controlBackgroundColor)
                )
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    EditSidebarView()
        .environmentObject(AppState())
}
