//
//  ImportedFilesView.swift
//  Photoscope
//

import AppKit
import SwiftUI
import UniformTypeIdentifiers

// MARK: - Imported Files

struct ImportedFilesView: View {
    @EnvironmentObject var appState: AppState
    @State private var isImporting = false
    @State private var isTargeted  = false
    @State private var searchText = ""
    @State private var filter: ImportedFilesFilter = .all
    @State private var sort: ImportedFilesSort = .date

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

                Button { appState.createVirtualCopy() } label: {
                    Image(systemName: "plus.square.on.square").font(.system(size: 11))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .disabled(appState.selectedPhoto == nil)
                .help("Create virtual copy")
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(PhotoscopeTheme.headerFill)

            HairlineDivider()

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
                VStack(spacing: 6) {
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(PhotoscopeTheme.textTertiary)

                        TextField("Search files", text: $searchText)
                            .textFieldStyle(.plain)
                            .font(.system(size: 10))

                        if !searchText.isEmpty {
                            Button {
                                searchText = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(PhotoscopeTheme.textTertiary)
                            }
                            .buttonStyle(.plain)
                            .help("Clear search")
                        }
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 5)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(PhotoscopeTheme.controlFill)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(PhotoscopeTheme.hairline, lineWidth: 0.8)
                    )

                    HStack(spacing: 6) {
                        Picker("Filter", selection: $filter) {
                            ForEach(ImportedFilesFilter.allCases) { filter in
                                Text(filter.title).tag(filter)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .controlSize(.mini)

                        Picker("Sort", selection: $sort) {
                            ForEach(ImportedFilesSort.allCases) { sort in
                                Text(sort.title).tag(sort)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .controlSize(.mini)

                        Spacer()

                        Text("\(filteredPhotos.count) of \(appState.importedPhotos.count)")
                            .font(.system(size: 9, weight: .medium).monospacedDigit())
                            .foregroundStyle(PhotoscopeTheme.textTertiary)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 7)
                .background(PhotoscopeTheme.headerFill.opacity(0.66))

                HairlineDivider()

                ScrollView {
                    if filteredPhotos.isEmpty {
                        VStack(spacing: 7) {
                            Image(systemName: "line.3.horizontal.decrease.circle")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(PhotoscopeTheme.textTertiary)
                            Text("No files match")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(PhotoscopeTheme.textTertiary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 26)
                    } else {
                        LazyVStack(spacing: 0) {
                            ForEach(filteredPhotos) { photo in
                                PhotoRowView(photo: photo)
                                    .background(
                                        appState.selectedPhoto?.id == photo.id
                                            ? PhotoscopeTheme.accent.opacity(0.20)
                                            : Color.clear
                                    )
                                    .onTapGesture { appState.selectedPhoto = photo }
                                    .contextMenu {
                                        Button(photo.isFlagged ? "Clear Flag" : "Flag Photo") {
                                            appState.toggleFlag(for: photo)
                                        }
                                        Button(photo.isRejected ? "Clear Reject" : "Reject Photo") {
                                            appState.toggleReject(for: photo)
                                        }
                                        Menu("Color Label") {
                                            ForEach(PhotoColorLabel.allCases) { label in
                                                Button(label.title) {
                                                    appState.setColorLabel(label, for: photo)
                                                }
                                            }
                                        }
                                        Divider()
                                        Button("Create Virtual Copy") {
                                            appState.createVirtualCopy(of: photo)
                                        }
                                        Button("Remove from List", role: .destructive) {
                                            appState.removePhoto(photo)
                                        }
                                    }
                            }
                        }
                    }
                }
                .background(PhotoscopeTheme.panelFill.opacity(0.48))
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 4)
                .stroke(PhotoscopeTheme.accent, lineWidth: isTargeted ? 2 : 0)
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

    private var filteredPhotos: [PhotoItem] {
        let needle = searchText.trimmingCharacters(in: .whitespacesAndNewlines)

        return appState.importedPhotos
            .filter { photo in
                let matchesSearch = needle.isEmpty || photo.displayName.localizedCaseInsensitiveContains(needle)
                return matchesSearch && filter.includes(photo, appState: appState)
            }
            .sorted { lhs, rhs in
                sort.areInOrder(lhs, rhs)
            }
    }

    private var allowedTypes: [UTType] {
        var types: [UTType] = [.jpeg, .png, .tiff, .heic, .rawImage, .image]
        for ext in ["rw2","nef","arw","cr2","cr3","dng","raf","orf","pef","srw"] {
            if let t = UTType(filenameExtension: ext) { types.append(t) }
        }
        return types
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        var urls: [URL] = []
        let urlLock = NSLock()
        let group = DispatchGroup()
        for provider in providers {
            group.enter()
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier) { item, _ in
                defer { group.leave() }
                if let data = item as? Data,
                   let url = URL(dataRepresentation: data, relativeTo: nil) {
                    urlLock.lock()
                    urls.append(url)
                    urlLock.unlock()
                }
            }
        }
        group.notify(queue: .main) { appState.importPhotos(urls: urls) }
        return true
    }
}

private enum ImportedFilesFilter: String, CaseIterable, Identifiable {
    case all
    case raw
    case edited
    case flagged
    case rejected
    case rated
    case labeled

    var id: Self { self }

    var title: String {
        switch self {
        case .all: return "All"
        case .raw: return "RAW"
        case .edited: return "Edited"
        case .flagged: return "Flagged"
        case .rejected: return "Rejected"
        case .rated: return "Rated"
        case .labeled: return "Labeled"
        }
    }

    func includes(_ photo: PhotoItem, appState: AppState) -> Bool {
        switch self {
        case .all: return true
        case .raw: return photo.isRAW
        case .edited: return appState.isPhotoEdited(photo)
        case .flagged: return photo.isFlagged
        case .rejected: return photo.isRejected
        case .rated: return photo.rating > 0
        case .labeled: return photo.colorLabel != .none
        }
    }
}

private enum ImportedFilesSort: String, CaseIterable, Identifiable {
    case name
    case date
    case type
    case rating
    case colorLabel

    var id: Self { self }

    var title: String {
        switch self {
        case .name: return "Name"
        case .date: return "Date"
        case .type: return "Type"
        case .rating: return "Rating"
        case .colorLabel: return "Label"
        }
    }

    func areInOrder(_ lhs: PhotoItem, _ rhs: PhotoItem) -> Bool {
        switch self {
        case .name:
            return lhs.displayName.localizedStandardCompare(rhs.displayName) == .orderedAscending
        case .date:
            let lhsDate = fileDate(for: lhs.url)
            let rhsDate = fileDate(for: rhs.url)
            if lhsDate == rhsDate {
                return lhs.displayName.localizedStandardCompare(rhs.displayName) == .orderedAscending
            }
            return lhsDate > rhsDate
        case .type:
            let lhsType = lhs.url.pathExtension.lowercased()
            let rhsType = rhs.url.pathExtension.lowercased()
            if lhsType == rhsType {
                return lhs.displayName.localizedStandardCompare(rhs.displayName) == .orderedAscending
            }
            return lhsType.localizedStandardCompare(rhsType) == .orderedAscending
        case .rating:
            if lhs.rating == rhs.rating {
                return lhs.displayName.localizedStandardCompare(rhs.displayName) == .orderedAscending
            }
            return lhs.rating > rhs.rating
        case .colorLabel:
            if lhs.colorLabel == rhs.colorLabel {
                return lhs.displayName.localizedStandardCompare(rhs.displayName) == .orderedAscending
            }
            return lhs.colorLabel.sortRank < rhs.colorLabel.sortRank
        }
    }

    private func fileDate(for url: URL) -> Date {
        let values = try? url.resourceValues(forKeys: [.contentModificationDateKey, .creationDateKey])
        return values?.contentModificationDate ?? values?.creationDate ?? .distantPast
    }
}

// MARK: - Photo row

struct PhotoRowView: View {
    var photo: PhotoItem
    @EnvironmentObject var appState: AppState
    @State private var thumb: NSImage?
    @State private var isGenerating = false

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
                    if photo.isRejected {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(.red)
                            .help("Rejected")
                    }

                    if photo.colorLabel != .none {
                        Circle()
                            .fill(photo.colorLabel.swatch)
                            .frame(width: 7, height: 7)
                            .help("\(photo.colorLabel.title) label")
                    }

                    Text(photo.displayName)
                        .font(.system(size: 11))
                        .lineLimit(1)

                    if photo.isVirtualCopy {
                        Image(systemName: "square.on.square")
                            .font(.system(size: 8, weight: .semibold))
                            .foregroundStyle(PhotoscopeTheme.textTertiary)
                            .help("Virtual copy")
                    }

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

                PhotoCullControls(photo: photo)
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

private struct PhotoCullControls: View {
    var photo: PhotoItem
    @EnvironmentObject var appState: AppState

    var body: some View {
        HStack(spacing: 3) {
            Button {
                appState.toggleFlag(for: photo)
            } label: {
                Image(systemName: photo.isFlagged ? "flag.fill" : "flag")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(photo.isFlagged ? .orange : PhotoscopeTheme.textTertiary)
                    .frame(width: 14, height: 14)
            }
            .buttonStyle(.plain)
            .help(photo.isFlagged ? "Clear flag" : "Flag photo")

            Button {
                appState.toggleReject(for: photo)
            } label: {
                Image(systemName: photo.isRejected ? "xmark.circle.fill" : "xmark.circle")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(photo.isRejected ? .red : PhotoscopeTheme.textTertiary)
                    .frame(width: 14, height: 14)
            }
            .buttonStyle(.plain)
            .help(photo.isRejected ? "Clear reject" : "Reject photo")

            ForEach(1...5, id: \.self) { value in
                Button {
                    appState.setRating(photo.rating == value ? 0 : value, for: photo)
                } label: {
                    Image(systemName: value <= photo.rating ? "star.fill" : "star")
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundStyle(value <= photo.rating ? .yellow : PhotoscopeTheme.textTertiary.opacity(0.75))
                        .frame(width: 11, height: 14)
                }
                .buttonStyle(.plain)
                .help(value == photo.rating ? "Clear rating" : "Rate \(value) star\(value == 1 ? "" : "s")")
            }

            Menu {
                ForEach(PhotoColorLabel.allCases) { label in
                    Button(label.title) {
                        appState.setColorLabel(label, for: photo)
                    }
                }
            } label: {
                Circle()
                    .fill(photo.colorLabel.swatch)
                    .frame(width: 9, height: 9)
                    .overlay(
                        Circle()
                            .stroke(PhotoscopeTheme.textTertiary.opacity(photo.colorLabel == .none ? 0.85 : 0.25), lineWidth: 0.8)
                    )
                    .frame(width: 14, height: 14)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help(photo.colorLabel == .none ? "Set color label" : "\(photo.colorLabel.title) label")
        }
        .accessibilityLabel(cullLabel)
    }

    private var cullLabel: String {
        let flag = photo.isFlagged ? "flagged" : "unflagged"
        let reject = photo.isRejected ? "rejected" : "not rejected"
        return "\(flag), \(reject), \(photo.rating) star rating, \(photo.colorLabel.title) label"
    }
}

private extension PhotoColorLabel {
    var swatch: Color {
        switch self {
        case .none: return PhotoscopeTheme.textTertiary.opacity(0.16)
        case .red: return .red
        case .yellow: return .yellow
        case .green: return .green
        case .blue: return .blue
        case .purple: return .purple
        }
    }

    var sortRank: Int {
        switch self {
        case .red: return 0
        case .yellow: return 1
        case .green: return 2
        case .blue: return 3
        case .purple: return 4
        case .none: return 5
        }
    }
}
