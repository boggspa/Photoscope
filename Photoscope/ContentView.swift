//
//  ContentView.swift
//  Photoscope
//

import SwiftUI

struct ContentView: View {
    @StateObject private var appState = AppState()

    var body: some View {
        HSplitView {
            // ── Left: File manager (import list + export settings) ─────────
            FileManagerSidebarView()
                .frame(minWidth: 180, idealWidth: 230, maxWidth: 300)

            // ── Centre: Image viewport + Layers panel ─────────────────────
            VSplitView {
                ImageViewportView()
                    .frame(minHeight: 200)
                LayersPanel()
                    .frame(minHeight: 80, idealHeight: 110, maxHeight: 150)
            }
            .frame(minWidth: 400)

            // ── Right: Edit/Metadata tabs (top) + Scopes (bottom) ────────────
            VSplitView {
                EditSidebarView()
                    .frame(minHeight: 240)
                ScopesView()
                    .frame(minHeight: 200)
            }
            .frame(minWidth: 250, idealWidth: 290, maxWidth: 340)
        }
        .environmentObject(appState)
        .frame(minWidth: 1020, minHeight: 620)
        .sheet(isPresented: $appState.showBatchMetadataEditor) {
            BatchMetadataEditorView()
                .environmentObject(appState)
        }
    }
}

#Preview {
    ContentView()
}
