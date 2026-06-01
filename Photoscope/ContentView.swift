//
//  ContentView.swift
//  Photoscope
//

import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct ContentView: View {
    @StateObject private var appState = AppState()
    @State private var showCommandPalette = false

    var body: some View {
        ZStack {
            PhotoscopeTheme.appBackground
                .ignoresSafeArea()

            HSplitView {
                // ── Left: File manager (import list + export settings) ─────────
                FileManagerSidebarView()
                    .frame(minWidth: 180, idealWidth: 240, maxWidth: 315)
                    .background(PhotoscopeTheme.panelFill.opacity(0.88))
                    .overlay(Rectangle().fill(PhotoscopeTheme.hairline).frame(width: 0.7), alignment: .trailing)

                // ── Centre: Image viewport + Layers panel ─────────────────────
                VSplitView {
                    ImageViewportView()
                        .frame(minHeight: 200)
                    LayersPanel()
                        .frame(minHeight: 88, idealHeight: 118, maxHeight: 158)
                }
                .frame(minWidth: 420)
                .background(PhotoscopeTheme.workspaceBase.opacity(0.72))

                // ── Right: Edit/Metadata tabs (top) + Scopes (bottom) ────────────
                VSplitView {
                    EditSidebarView()
                        .frame(minHeight: 240)
                    ScopesView()
                        .frame(minHeight: 200)
                }
                .frame(minWidth: 260, idealWidth: 310, maxWidth: 360)
                .background(PhotoscopeTheme.panelFill.opacity(0.88))
                .overlay(Rectangle().fill(PhotoscopeTheme.hairline).frame(width: 0.7), alignment: .leading)
            }

            if showCommandPalette {
                CommandPaletteView(
                    commands: commandPaletteCommands,
                    onDismiss: { showCommandPalette = false }
                )
                .environmentObject(appState)
                .transition(.opacity.combined(with: .scale(scale: 0.98)))
                .zIndex(10)
            }

            if let notification = appState.notification {
                AppNotificationBanner(notification: notification) {
                    appState.notification = nil
                }
                .padding(.top, 18)
                .padding(.horizontal, 24)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .transition(.move(edge: .top).combined(with: .opacity))
                .zIndex(20)
            }
        }
        .animation(.easeOut(duration: 0.12), value: showCommandPalette)
        .animation(.spring(response: 0.28, dampingFraction: 0.86), value: appState.notification?.id)
        .onChange(of: appState.notification?.id) { _, newValue in
            guard let shownID = newValue else { return }
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(5))
                if appState.notification?.id == shownID {
                    appState.notification = nil
                }
            }
        }
        .environmentObject(appState)
        .frame(minWidth: 1020, minHeight: 620)
        .background(PhotoscopeTheme.windowBase)
        .sheet(isPresented: $appState.showBatchMetadataEditor) {
            BatchMetadataEditorView()
                .environmentObject(appState)
        }
        .background(cullingKeyboardShortcuts)
    }

    private var cullingKeyboardShortcuts: some View {
        Group {
            Button("Command Palette") { showCommandPalette = true }
                .keyboardShortcut("k", modifiers: [.command])
            Button("Clear Rating") { setSelectedPhotoRating(0) }
                .keyboardShortcut("0", modifiers: [])
            Button("Set Rating 1") { setSelectedPhotoRating(1) }
                .keyboardShortcut("1", modifiers: [])
            Button("Set Rating 2") { setSelectedPhotoRating(2) }
                .keyboardShortcut("2", modifiers: [])
            Button("Set Rating 3") { setSelectedPhotoRating(3) }
                .keyboardShortcut("3", modifiers: [])
            Button("Set Rating 4") { setSelectedPhotoRating(4) }
                .keyboardShortcut("4", modifiers: [])
            Button("Set Rating 5") { setSelectedPhotoRating(5) }
                .keyboardShortcut("5", modifiers: [])
            Button("Toggle Flag") { toggleSelectedPhotoFlag() }
                .keyboardShortcut("f", modifiers: [])
        }
        .disabled(showCommandPalette)
        .opacity(0)
        .frame(width: 0, height: 0)
        .accessibilityHidden(true)
    }

    private var commandPaletteCommands: [CommandPaletteCommand] {
        let hasSelection = appState.selectedPhoto != nil
        let hasPhotos = !appState.importedPhotos.isEmpty
        let canPasteAdjustments = hasSelection && appState.adjustmentClipboard != nil

        return [
            CommandPaletteCommand(
                title: "Import Images",
                subtitle: "Choose one or more images to add to the project",
                shortcut: "I",
                isEnabled: true,
                perform: importImages
            ),
            CommandPaletteCommand(
                title: "Save Project",
                subtitle: "Save the current Photoscope project",
                shortcut: "S",
                isEnabled: hasPhotos,
                perform: appState.saveProject
            ),
            CommandPaletteCommand(
                title: "Load Project",
                subtitle: "Open a saved Photoscope project",
                shortcut: "O",
                isEnabled: true,
                perform: appState.loadProject
            ),
            CommandPaletteCommand(
                title: "Copy Adjustments",
                subtitle: "Copy the current photo's visual adjustments",
                shortcut: "C",
                isEnabled: hasSelection,
                perform: appState.copyAdjustments
            ),
            CommandPaletteCommand(
                title: "Paste Adjustments",
                subtitle: "Paste copied visual adjustments onto the current photo",
                shortcut: "V",
                isEnabled: canPasteAdjustments,
                perform: appState.pasteAdjustments
            ),
            CommandPaletteCommand(
                title: "Reset Current Adjustments",
                subtitle: "Clear base adjustments and correction layers on the current photo",
                shortcut: "R",
                isEnabled: hasSelection,
                perform: resetCurrentAdjustments
            ),
            CommandPaletteCommand(
                title: "Toggle Flag",
                subtitle: "Flag or unflag the selected photo",
                shortcut: "F",
                isEnabled: hasSelection,
                perform: toggleSelectedPhotoFlag
            ),
            CommandPaletteCommand(
                title: "Export Selected Image",
                subtitle: "Export the current processed image with current export settings",
                shortcut: "E",
                isEnabled: hasSelection && appState.processedImage != nil,
                perform: appState.exportCurrentImage
            ),
            CommandPaletteCommand(
                title: "Export Batch",
                subtitle: "Export every imported photo with current export settings",
                shortcut: "B",
                isEnabled: hasPhotos,
                perform: appState.exportAllImages
            )
        ] + (0...5).map { rating in
            CommandPaletteCommand(
                title: rating == 0 ? "Clear Rating" : "Set Rating \(rating)",
                subtitle: rating == 0 ? "Remove the selected photo's rating" : "Apply \(rating) star rating to the selected photo",
                shortcut: "\(rating)",
                isEnabled: hasSelection,
                perform: { setSelectedPhotoRating(rating) }
            )
        }
    }

    private func setSelectedPhotoRating(_ rating: Int) {
        guard let photo = appState.selectedPhoto else { return }
        appState.setRating(rating, for: photo)
    }

    private func toggleSelectedPhotoFlag() {
        guard let photo = appState.selectedPhoto else { return }
        appState.toggleFlag(for: photo)
    }

    private func resetCurrentAdjustments() {
        guard appState.selectedPhoto != nil else { return }
        appState.colorAdjustments = ColorAdjustments()
        appState.correctionLayers = []
        appState.selectedLayerID = nil
        appState.showMaskOverlay = false
    }

    private func importImages() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image, .rawImage]
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.begin { response in
            guard response == .OK else { return }
            appState.importPhotos(urls: panel.urls)
        }
    }
}

private struct AppNotificationBanner: View {
    let notification: AppNotification
    let onDismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: notification.kind == .warning ? "exclamationmark.triangle.fill" : "xmark.octagon.fill")
                .foregroundStyle(notification.kind == .warning ? Color.orange : Color.red)
                .font(.system(size: 18, weight: .semibold))
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 3) {
                Text(notification.title)
                    .font(.headline)
                    .foregroundStyle(PhotoscopeTheme.textPrimary)
                Text(notification.message)
                    .font(.subheadline)
                    .foregroundStyle(PhotoscopeTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 12)

            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(PhotoscopeTheme.textSecondary)
                    .padding(6)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss notification")
        }
        .padding(.vertical, 12)
        .padding(.leading, 14)
        .padding(.trailing, 10)
        .frame(maxWidth: 560)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(PhotoscopeTheme.panelFill.opacity(0.96))
                .shadow(color: .black.opacity(0.24), radius: 18, x: 0, y: 10)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(PhotoscopeTheme.hairline.opacity(0.9), lineWidth: 1)
        )
    }
}

#Preview {
    ContentView()
}
