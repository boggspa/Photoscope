//
//  AppState+ProjectIO.swift
//  Photoscope
//

import AppKit
import CoreText
import Foundation
import OSLog
import SwiftUI

extension AppState {
    // MARK: - Project save / load

    func saveProject() {
        // Flush current photo's state into the dict before serialising.
        if let current = selectedPhoto {
            photoEditStates[current.id] = currentEditState()
        }

        var editsByID: [String: PhotoEditState] = [:]
        var cullByID: [String: PhotoCullMetadata] = [:]
        for photo in importedPhotos {
            if let state = photoEditStates[photo.id] {
                editsByID[photo.id.uuidString] = state
            }
            if photo.rating > 0 || photo.isFlagged || photo.isRejected || photo.colorLabel != .none {
                cullByID[photo.id.uuidString] = PhotoCullMetadata(
                    rating: photo.rating,
                    isFlagged: photo.isFlagged,
                    isRejected: photo.isRejected,
                    colorLabel: photo.colorLabel
                )
            }
        }

        let project = PhotoscopeProject(
            photoEntries: importedPhotos.map {
                PhotoscopeProjectPhotoEntry(
                    id: $0.id,
                    urlString: $0.url.absoluteString,
                    isVirtualCopy: $0.isVirtualCopy,
                    bookmarkData: makeSecurityScopedBookmarkData(for: $0.url)
                )
            },
            photoURLStrings:   importedPhotos.map { $0.url.absoluteString },
            editStates:        editsByID,
            cullMetadata:      cullByID,
            selectedPhotoIDString: selectedPhoto?.id.uuidString,
            selectedURLString: selectedPhoto?.url.absoluteString
        )

        let data: Data
        do {
            data = try JSONEncoder().encode(project)
        } catch {
            showError("Project save failed", message: "Photoscope could not encode this project: \(error.localizedDescription)")
            return
        }

        let panel = NSSavePanel()
        panel.allowedContentTypes  = [.photoscopeProject]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = "Untitled.photoscope"
        panel.begin { [weak self] response in
            guard let self, response == .OK, let url = panel.url else { return }
            do {
                try data.write(to: url, options: .atomic)
            } catch {
                self.showError("Project save failed", message: "Photoscope could not write \(url.lastPathComponent): \(error.localizedDescription)")
            }
        }
    }

    func loadProject() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes   = [.photoscopeProject]
        panel.canChooseFiles        = true
        panel.canChooseDirectories  = false
        panel.allowsMultipleSelection = false
        panel.begin { [weak self] response in
            guard let self, response == .OK, let url = panel.url else { return }

            let data: Data
            do {
                data = try Data(contentsOf: url)
            } catch {
                self.showError("Project load failed", message: "Photoscope could not read \(url.lastPathComponent): \(error.localizedDescription)")
                return
            }

            let project: PhotoscopeProject
            do {
                project = try JSONDecoder().decode(PhotoscopeProject.self, from: data)
            } catch {
                self.showError("Project load failed", message: "Photoscope could not decode \(url.lastPathComponent): \(error.localizedDescription)")
                return
            }

            // Rebuild PhotoItem list from saved entries.
            let photos = project.photoEntries.compactMap { entry -> PhotoItem? in
                guard let photoURL = self.resolveProjectPhotoURL(entry) else { return nil }
                // Skip files that no longer exist on disk.
                guard FileManager.default.fileExists(atPath: photoURL.path) else { return nil }
                var photo = PhotoItem(url: photoURL, id: entry.id, isVirtualCopy: entry.isVirtualCopy)

                let entryKey = entry.id.uuidString
                if let cull = (project.cullMetadata[entryKey] ?? project.cullMetadata[entry.urlString])?.clamped {
                    photo.rating = cull.rating
                    photo.isFlagged = cull.isFlagged
                    photo.isRejected = cull.isRejected
                    photo.colorLabel = cull.colorLabel
                }
                return photo
            }

            // Restore edit states keyed by URL → PhotoItem.id.
            var restoredStates: [UUID: PhotoEditState] = [:]
            for photo in photos {
                if let state = project.editStates[photo.id.uuidString] ?? project.editStates[photo.url.absoluteString] {
                    restoredStates[photo.id] = state
                }
            }

            let selectedPhotoID = project.selectedPhotoIDString.flatMap(UUID.init(uuidString:))
            let selectedURL = project.selectedURLString

            // Apply on main actor.
            self.importedPhotos  = photos
            self.photoEditStates = restoredStates
            self.retainSecurityScopedResources(for: photos)

            // Select the photo that was active at save time (or the first).
            let target = photos.first(where: { $0.id == selectedPhotoID })
                      ?? photos.first(where: { $0.url.absoluteString == selectedURL })
                      ?? photos.first
            self.selectedPhoto = target

            let missingCount = project.photoURLStrings.count - photos.count
            if missingCount > 0 {
                self.showWarning(
                    "Project loaded with missing files",
                    message: "\(missingCount) photo\(missingCount == 1 ? "" : "s") could not be found on disk."
                )
            }
        }
    }


}
