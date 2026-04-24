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
                .frame(height: 70)

            ImportedFilesView()
                .frame(minHeight: 130)

            ExportSettingsView()
                .frame(minHeight: 130, maxHeight: 380)
        }
    }
}

// MARK: - Background Tasks Status Row

struct BackgroundTasksStatusView: View {
    @EnvironmentObject var appState: AppState
    @State private var showBackgroundTasksPopover = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Background Tasks")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)

                    if appState.backgroundTasks.activeTasks.isEmpty {
                        Text("Idle")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    } else {
                        HStack(spacing: 4) {
                            Text("\(appState.backgroundTasks.activeTasks.count) active")
                                .font(.caption)
                            if appState.backgroundTasks.completedTasks.count > 0 {
                                Text("•")
                                    .foregroundStyle(.tertiary)
                                Text("\(appState.backgroundTasks.completedTasks.count) completed")
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                            }
                        }
                    }
                }

                Spacer()

                Button {
                    showBackgroundTasksPopover.toggle()
                } label: {
                    CircularGaugeView(
                        progress: appState.backgroundTasks.overallProgress,
                        activeTaskCount: appState.backgroundTasks.activeTasks.count,
                        isAnimating: !appState.backgroundTasks.activeTasks.isEmpty,
                        size: 72
                    )
                }
                .buttonStyle(.plain)
                .help(appState.backgroundTasks.tasksSummary)
                .popover(isPresented: $showBackgroundTasksPopover, arrowEdge: .trailing) {
                    BackgroundTasksPopoverView(tracker: appState.backgroundTasks)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 8)

            Divider()
        }
        .background(.bar)
    }
}

// MARK: - Imported Files

struct ImportedFilesView: View {
    @EnvironmentObject var appState: AppState
    @State private var isImporting = false
    @State private var isTargeted  = false

    var body: some View {
        VStack(spacing: 0) {
            // Header bar
            HStack(spacing: 8) {
                Text("Files")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()

                Button { appState.loadProject() } label: {
                    Image(systemName: "folder.badge.gearshape").font(.system(size: 11))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("Load project")

                Button { appState.saveProject() } label: {
                    Image(systemName: "square.and.arrow.down").font(.system(size: 11))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .disabled(appState.importedPhotos.isEmpty)
                .help("Save project")

                Divider().frame(height: 12)

                Button { isImporting = true } label: {
                    Image(systemName: "plus").font(.system(size: 11))
                }
                .buttonStyle(.plain)
                .help("Import images")

                Button { appState.showBatchMetadataEditor = true } label: {
                    Image(systemName: "pencil.and.list.clipboard").font(.system(size: 11))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .disabled(appState.importedPhotos.isEmpty)
                .help("Batch edit metadata")
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(.bar)

            Divider()

            if appState.importedPhotos.isEmpty {
                // Empty state
                VStack(spacing: 8) {
                    Spacer()
                    Image(systemName: "arrow.down.doc")
                        .font(.system(size: 24))
                        .foregroundStyle(.quaternary)
                    Text("Drop images here\nor click  +  to import")
                        .font(.caption)
                        .foregroundStyle(.quaternary)
                        .multilineTextAlignment(.center)
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(appState.importedPhotos) { photo in
                            PhotoRowView(photo: photo)
                                .background(
                                    appState.selectedPhoto?.id == photo.id
                                        ? Color.accentColor.opacity(0.18)
                                        : Color.clear
                                )
                                .onTapGesture { appState.selectedPhoto = photo }
                                .contextMenu {
                                    Button("Remove from List", role: .destructive) {
                                        appState.removePhoto(photo)
                                    }
                                }
                        }
                    }
                }
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 4)
                .stroke(Color.accentColor, lineWidth: isTargeted ? 2 : 0)
        )
        .onDrop(of: [UTType.fileURL], isTargeted: $isTargeted, perform: handleDrop)
        .fileImporter(
            isPresented: $isImporting,
            allowedContentTypes: allowedTypes,
            allowsMultipleSelection: true
        ) { result in
            if case .success(let urls) = result { appState.importPhotos(urls: urls) }
        }
    }

    // MARK: Helpers

    private var allowedTypes: [UTType] {
        var types: [UTType] = [.jpeg, .png, .tiff, .heic, .rawImage, .image]
        for ext in ["rw2","nef","arw","cr2","cr3","dng","raf","orf","pef","srw"] {
            if let t = UTType(filenameExtension: ext) { types.append(t) }
        }
        return types
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        var urls: [URL] = []
        let group = DispatchGroup()
        for provider in providers {
            group.enter()
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier) { item, _ in
                defer { group.leave() }
                if let data = item as? Data,
                   let url = URL(dataRepresentation: data, relativeTo: nil) {
                    urls.append(url)
                }
            }
        }
        group.notify(queue: .main) { appState.importPhotos(urls: urls) }
        return true
    }
}

// MARK: - Photo row

struct PhotoRowView: View {
    var photo: PhotoItem
    @EnvironmentObject var appState: AppState
    @State private var thumb: NSImage?
    @State private var isGenerating = false
    @State private var taskId: UUID?

    var body: some View {
        HStack(spacing: 8) {
            Group {
                if let t = thumb {
                    Image(nsImage: t)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else if isGenerating {
                    Rectangle()
                        .fill(Color(white: 0.2))
                        .overlay(
                            ProgressView()
                                .scaleEffect(0.5)
                                .foregroundStyle(.tertiary)
                        )
                } else {
                    Rectangle()
                        .fill(Color(white: 0.2))
                        .overlay(
                            Image(systemName: "photo")
                                .font(.system(size: 10))
                                .foregroundStyle(.tertiary)
                        )
                }
            }
            .frame(width: 40, height: 30)
            .clipShape(RoundedRectangle(cornerRadius: 2))

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    Text(photo.displayName)
                        .font(.system(size: 11))
                        .lineLimit(1)

                    if appState.isPhotoEdited(photo) {
                        Image(systemName: "tag.fill")
                            .font(.system(size: 8, weight: .semibold))
                            .foregroundStyle(Color.accentColor)
                            .help("Edited")
                    }
                }
                if photo.isRAW {
                    Text("RAW")
                        .font(.system(size: 9))
                        .foregroundStyle(.orange)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .task {
            // Try to load thumbnail from cache first
            if let cached = ImageCacheManager.shared.loadCachedThumbnail(for: photo.id) {
                thumb = cached
            } else {
                // Cache miss, queue generation in background
                isGenerating = true

                // Start tracking task
                let task = appState.backgroundTasks.startTask(
                    for: photo.id,
                    type: .thumbnailGeneration
                )
                taskId = task.id

                // Update task to processing
                appState.backgroundTasks.updateProgress(for: task.id, progress: 0.1)

                // Queue background generation
                PreviewGenerationQueue.shared.queueThumbnailGeneration(
                    for: photo.id,
                    fileURL: photo.url
                )

                // Load synchronously as fallback while background task runs
                var mutablePhoto = photo
                thumb = mutablePhoto.loadThumbnail()

                // Update progress and complete
                appState.backgroundTasks.updateProgress(for: task.id, progress: 0.9)
                isGenerating = false

                // Mark task complete
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    appState.backgroundTasks.completeTask(task.id)
                }
            }
        }
    }
}

// MARK: - Export Settings

struct ExportSettingsView: View {
    @EnvironmentObject var appState: AppState
    @State private var choosingFolder = false

    private var s: Binding<ExportSettings> { $appState.exportSettings }
    private var fmt: ExportFormat { appState.exportSettings.format }

    var body: some View {
        VStack(spacing: 0) {
            // ── Header ───────────────────────────────────────────────────
            HStack(spacing: 5) {
                Text("Export")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()

                // Batch export — visible when more than one photo is imported
                if appState.importedPhotos.count > 1 {
                    Button("All (\(appState.importedPhotos.count))") {
                        appState.exportAllImages()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    .disabled(appState.batchExportProgress != nil)
                }

                Button("Export") { appState.exportCurrentImage() }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.mini)
                    .disabled(appState.processedImage == nil || appState.batchExportProgress != nil)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(.bar)

            // Batch progress bar
            if let prog = appState.batchExportProgress {
                VStack(spacing: 2) {
                    ProgressView(value: Double(prog.current), total: Double(prog.total))
                        .progressViewStyle(.linear)
                        .padding(.horizontal, 8)
                    Text("\(prog.current) of \(prog.total) exported")
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
                .background(.bar)
            }

            Divider()

            ScrollView {
                VStack(spacing: 0) {

                    // ── File ─────────────────────────────────────────────
                    ExportGroupHeader("File")

                    ExportRow("Format") {
                        Picker("", selection: s.format) {
                            ForEach(ExportFormat.allCases) { f in Text(f.rawValue).tag(f) }
                        }
                        .labelsHidden().frame(width: 80)
                    }

                    if fmt.supportsQuality {
                        ExportRow("Quality") {
                            Slider(value: s.quality, in: 0...1).controlSize(.small)
                            Text("\(Int(appState.exportSettings.quality * 100))%")
                                .font(.system(size: 10).monospacedDigit()).frame(width: 28)
                        }
                    }

                    ExportRow("Suffix") {
                        TextField("–edit", text: s.filenameSuffix)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 10))
                            .frame(width: 90)
                    }

                    ExportRow("Folder") {
                        Text(appState.exportSettings.destination?.lastPathComponent ?? "Save dialog")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .lineLimit(1).truncationMode(.middle)
                        Button("…") { choosingFolder = true }.controlSize(.mini)
                    }

                    // ── Resolution ───────────────────────────────────────
                    ExportGroupHeader("Resolution")

                    ExportRow("Scale") {
                        Picker("", selection: s.scale) {
                            ForEach(ExportScale.allCases) { sc in Text(sc.rawValue).tag(sc) }
                        }
                        .labelsHidden().frame(width: 90)
                    }

                    ExportRow("DPI") {
                        Picker("", selection: s.dpi) {
                            ForEach([72, 96, 150, 300, 600], id: \.self) { d in
                                Text("\(d)").tag(d)
                            }
                        }
                        .labelsHidden().frame(width: 70)
                    }

                    // ── Encoding ─────────────────────────────────────────
                    ExportGroupHeader("Encoding")

                    ExportRow("Colour Space") {
                        Picker("", selection: s.colorSpace) {
                            ForEach(ExportColorSpace.allCases) { cs in Text(cs.rawValue).tag(cs) }
                        }
                        .labelsHidden().frame(width: 100)
                    }

                    if fmt.supports16Bit {
                        ExportRow("Bit Depth") {
                            Picker("", selection: s.use16Bit) {
                                Text("8-bit").tag(false)
                                Text("16-bit").tag(true)
                            }
                            .labelsHidden().frame(width: 80)
                        }
                    }

                    if fmt.supportsAlpha {
                        ExportRow("Alpha") {
                            Toggle("Include alpha channel", isOn: s.includeAlpha)
                                .toggleStyle(.checkbox)
                                .font(.system(size: 10))
                                .labelsHidden()
                            Text("Include")
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                        }
                    }

                    ExportRow("Thumbnail") {
                        Toggle("Embed thumbnail", isOn: s.embedThumbnail)
                            .toggleStyle(.checkbox)
                            .font(.system(size: 10))
                            .labelsHidden()
                        Text("Embed")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }

                    // ── Cache ────────────────────────────────────────────
                    ExportGroupHeader("Cache")

                    ExportRow("Cache Size") {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(formatBytes(appState.currentCacheSize))
                                .font(.system(size: 10).monospacedDigit())
                                .foregroundStyle(.secondary)
                            HStack(spacing: 4) {
                                Button("Clear") {
                                    appState.clearAllCache()
                                }
                                .controlSize(.mini)
                                .buttonStyle(.plain)
                                .foregroundStyle(.blue)

                                Button("Prune") {
                                    appState.pruneCache()
                                }
                                .controlSize(.mini)
                                .buttonStyle(.plain)
                                .foregroundStyle(.blue)
                            }
                        }
                    }

                    ExportRow("Limit") {
                        HStack(spacing: 4) {
                            Picker("", selection: $appState.cacheSizeLimit) {
                                Text("500 MB").tag(Int64(500_000_000))
                                Text("1 GB").tag(Int64(1_000_000_000))
                                Text("2 GB").tag(Int64(2_000_000_000))
                            }
                            .labelsHidden()
                            .frame(width: 100)
                        }
                    }

                    // ── Output info ──────────────────────────────────────
                    if let img = appState.processedImage {
                        let factor = appState.exportSettings.scale.factor(
                            for: CGSize(width: img.width, height: img.height))
                        let outW = Int((Double(img.width)  * factor).rounded())
                        let outH = Int((Double(img.height) * factor).rounded())
                        Text("\(outW) × \(outH) px")
                            .font(.system(size: 9).monospacedDigit())
                            .foregroundStyle(.tertiary)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .padding(.horizontal, 8)
                            .padding(.top, 6)
                            .padding(.bottom, 4)
                    }
                }
                .padding(.bottom, 6)
            }
        }
        .onChange(of: choosingFolder) { _, picking in
            guard picking else { return }
            choosingFolder = false
            let panel = NSOpenPanel()
            panel.canChooseFiles       = false
            panel.canChooseDirectories = true
            panel.canCreateDirectories = true
            panel.begin { response in
                if response == .OK { appState.exportSettings.destination = panel.url }
            }
        }
        .onAppear {
            appState.updateCacheSize()
        }
    }

    private func formatBytes(_ bytes: Int64) -> String {
        if bytes >= 1_000_000_000 {
            return String(format: "%.1f GB", Double(bytes) / 1_000_000_000)
        } else if bytes >= 1_000_000 {
            return String(format: "%.1f MB", Double(bytes) / 1_000_000)
        } else if bytes >= 1_000 {
            return String(format: "%.1f KB", Double(bytes) / 1_000)
        } else {
            return "\(bytes) B"
        }
    }
}

// MARK: - Export sub-views

private struct ExportGroupHeader: View {
    let title: String
    init(_ t: String) { title = t }
    var body: some View {
        Text(title)
            .font(.system(size: 9, weight: .semibold))
            .foregroundStyle(.tertiary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 8)
            .padding(.top, 8)
            .padding(.bottom, 1)
    }
}

private struct ExportRow<Content: View>: View {
    let label:   String
    let content: Content
    init(_ label: String, @ViewBuilder content: () -> Content) {
        self.label = label; self.content = content()
    }
    var body: some View {
        HStack(spacing: 4) {
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(.primary)
                .frame(minWidth: 64, alignment: .leading)
            Spacer(minLength: 0)
            content
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
    }
}
