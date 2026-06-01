//
//  FileManagerSidebarView.swift
//  Photoscope
//

import SwiftUI
import UniformTypeIdentifiers
import AppKit

// MARK: - Container

struct FileManagerSidebarView: View {
    var body: some View {
        VSplitView {
            BackgroundTasksStatusView()
                .frame(minHeight: 84, idealHeight: 122, maxHeight: 230)

            ImportedFilesView()
                .frame(minHeight: 130)

            ExportSettingsView()
                .frame(minHeight: 130, maxHeight: 380)
        }
        .background(PhotoscopeTheme.panelFill.opacity(0.82))
    }
}
