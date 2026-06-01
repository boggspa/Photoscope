//
//  AppState+Library.swift
//  Photoscope
//

import AppKit
import CoreText
import Foundation
import OSLog
import SwiftUI

extension AppState {
    // MARK: - File management

    func importPhotos(urls: [URL]) {
        let deduped = urls.filter { url in !importedPhotos.contains(where: { $0.url == url }) }
        deduped.forEach { startAccessingSecurityScopedResourceIfNeeded($0) }
        let newPhotos = deduped.map { PhotoItem(url: $0) }
        importedPhotos.append(contentsOf: newPhotos)

        // Update library index
        for photo in newPhotos {
            libraryIndex.addOrUpdate(photo.metadata)
        }
        try? libraryIndex.save()

        if selectedPhoto == nil { selectedPhoto = importedPhotos.first }

        // Show first-import ML detection prompt
        showFirstImportDialogIfNeeded()
    }

    private func startAccessingSecurityScopedResourceIfNeeded(_ url: URL) {
        let key = url.standardizedFileURL
        guard securityScopedResourceAccess[key] == nil else { return }
        guard url.startAccessingSecurityScopedResource() else { return }
        securityScopedResourceAccess[key] = url
    }

    private func stopAccessingSecurityScopedResourceIfUnused(_ url: URL) {
        let key = url.standardizedFileURL
        guard !importedPhotos.contains(where: { $0.url.standardizedFileURL == key }) else { return }
        securityScopedResourceAccess.removeValue(forKey: key)?.stopAccessingSecurityScopedResource()
    }

    func retainSecurityScopedResources(for photos: [PhotoItem]) {
        let needed = Set(photos.map { $0.url.standardizedFileURL })
        let unused = securityScopedResourceAccess.keys.filter { !needed.contains($0) }
        for key in unused {
            securityScopedResourceAccess.removeValue(forKey: key)?.stopAccessingSecurityScopedResource()
        }
    }

    func makeSecurityScopedBookmarkData(for url: URL) -> Data? {
        let key = url.standardizedFileURL
        let wasAlreadyAccessing = securityScopedResourceAccess[key] != nil
        let didStartAccessing = wasAlreadyAccessing ? false : url.startAccessingSecurityScopedResource()
        defer {
            if didStartAccessing {
                url.stopAccessingSecurityScopedResource()
            }
        }

        return try? url.bookmarkData(
            options: [.withSecurityScope],
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        )
    }

    func resolveProjectPhotoURL(_ entry: PhotoscopeProjectPhotoEntry) -> URL? {
        if let bookmarkData = entry.bookmarkData {
            var isStale = false
            if let resolvedURL = try? URL(
                resolvingBookmarkData: bookmarkData,
                options: [.withSecurityScope],
                relativeTo: nil,
                bookmarkDataIsStale: &isStale
            ) {
                startAccessingSecurityScopedResourceIfNeeded(resolvedURL)
                return resolvedURL
            }
        }

        guard let url = URL(string: entry.urlString) else { return nil }
        startAccessingSecurityScopedResourceIfNeeded(url)
        return url
    }

    func createVirtualCopy(of photo: PhotoItem? = nil) {
        guard let original = photo ?? selectedPhoto,
              let originalIndex = importedPhotos.firstIndex(where: { $0.id == original.id })
        else { return }

        if selectedPhoto?.id == original.id {
            photoEditStates[original.id] = currentEditState(for: original.id)
        }

        var copy = PhotoItem(virtualCopyOf: importedPhotos[originalIndex])
        copy.rating = importedPhotos[originalIndex].rating
        copy.isFlagged = importedPhotos[originalIndex].isFlagged
        copy.isRejected = importedPhotos[originalIndex].isRejected
        copy.colorLabel = importedPhotos[originalIndex].colorLabel

        importedPhotos.insert(copy, at: importedPhotos.index(after: originalIndex))
        photoEditStates[copy.id] = photoEditStates[original.id] ?? PhotoEditState()
        libraryIndex.addOrUpdate(copy.metadata)

        try? libraryIndex.save()

        selectedPhoto = copy
    }

    private func showFirstImportDialogIfNeeded() {
        guard !hasShownFirstImportDialog else { return }
        hasShownFirstImportDialog = true

        let alert = NSAlert()
        alert.messageText = "Detect People and Places?"
        alert.informativeText = "Would you like Photoscope to detect people and places in your photos? This runs locally on your machine and is not shared with anyone."
        alert.alertStyle = .informational
        alert.addButton(withTitle: "Run Detection")
        alert.addButton(withTitle: "Skip")

        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            // Trigger batch detection for all imported photos
            Task {
                await runBatchDetection()
            }
        }
    }

    private func runBatchDetection() async {
        for photo in importedPhotos {
            guard let cgImage = photo.loadFullResolution() else { continue }

            do {
                let (people, places) = try await MetadataDetector.shared.detectMetadata(in: cgImage)

                await MainActor.run { [weak self] in
                    guard let self else { return }
                    if var state = self.photoEditStates[photo.id] {
                        state.exifMetadata.detectedPeople = people
                        state.exifMetadata.detectedPlaces = places
                        state.exifMetadata.mlDetectionEnabled = true
                        self.photoEditStates[photo.id] = state
                    } else {
                        var newState = PhotoEditState()
                        newState.exifMetadata.detectedPeople = people
                        newState.exifMetadata.detectedPlaces = places
                        newState.exifMetadata.mlDetectionEnabled = true
                        self.photoEditStates[photo.id] = newState
                    }
                }
            } catch {
                Logger(subsystem: Bundle.main.bundleIdentifier ?? "io.github.boggspa.Photoscope", category: "AppState")
                    .error("Detection failed for photo: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    func removePhoto(_ photo: PhotoItem) {
        photoEditStates.removeValue(forKey: photo.id)
        importedPhotos.removeAll { $0.id == photo.id }
        stopAccessingSecurityScopedResourceIfUnused(photo.url)
        ImageCacheManager.shared.clearCache(for: photo.id)

        // Update library index
        libraryIndex.remove(id: photo.id)
        try? libraryIndex.save()

        if selectedPhoto?.id == photo.id { selectedPhoto = importedPhotos.first }
    }

    // MARK: - Cache management

    /// Update the current cache size
    func updateCacheSize() {
        currentCacheSize = ImageCacheManager.shared.estimateCacheSize()
    }

    /// Prune cache to stay under limit
    func pruneCache() {
        ImageCacheManager.shared.pruneOldestCaches(toSize: cacheSizeLimit)
        updateCacheSize()
    }

    /// Clear all cache
    func clearAllCache() {
        let cacheDir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Photoscope")
            .appendingPathComponent("image-cache")
        try? FileManager.default.removeItem(at: cacheDir)
        updateCacheSize()
    }

    // MARK: - Library Index Persistence

    /// Load persisted library index from application support directory
    func loadLibraryIndex() {
        do {
            libraryIndex = try ImageLibraryIndex.load()
        } catch {
            // Index doesn't exist or can't be loaded—that's okay, start fresh
            libraryIndex = ImageLibraryIndex()
        }
    }

    // MARK: - Idle Detection & Warming

    /// Record user interaction (resets idle timer)
    func recordUserInteraction() {
        lastInteractionTime = Date()
        isWarmingLibrary = false
    }

    /// Start periodic idle detection
    func startIdleDetection() {
        let timer = DispatchSource.makeTimerSource(queue: DispatchQueue.main)
        timer.schedule(wallDeadline: .now(), repeating: 1.0)  // Check every second
        timer.setEventHandler { [weak self] in
            self?.checkIdleAndWarm()
        }
        timer.resume()
        self.idleTimer = timer
    }

    /// Check if idle threshold reached and warm library if needed
    private func checkIdleAndWarm() {
        let timeSinceLastInteraction = Date().timeIntervalSince(lastInteractionTime)

        // If idle >= threshold and cache not full and not already warming
        if timeSinceLastInteraction >= idleThreshold,
           !isWarmingLibrary,
           currentCacheSize < cacheSizeLimit {
            isWarmingLibrary = true
            CacheWarmingManager.shared.warmLibrary(for: importedPhotos)
        }

        // If user interacts, stop warming
        if timeSinceLastInteraction < idleThreshold {
            isWarmingLibrary = false
        }
    }


}
