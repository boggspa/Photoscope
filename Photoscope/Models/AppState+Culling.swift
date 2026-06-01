//
//  AppState+Culling.swift
//  Photoscope
//

import Foundation

extension AppState {
    func setRejected(_ isRejected: Bool, for photo: PhotoItem) {
        guard let idx = importedPhotos.firstIndex(where: { $0.id == photo.id }) else { return }
        importedPhotos[idx].isRejected = isRejected
        if selectedPhoto?.id == photo.id {
            selectedPhoto = importedPhotos[idx]
        }
    }

    func toggleReject(for photo: PhotoItem) {
        guard let idx = importedPhotos.firstIndex(where: { $0.id == photo.id }) else { return }
        importedPhotos[idx].isRejected.toggle()
        if selectedPhoto?.id == photo.id {
            selectedPhoto = importedPhotos[idx]
        }
    }

    func setColorLabel(_ colorLabel: PhotoColorLabel, for photo: PhotoItem) {
        guard let idx = importedPhotos.firstIndex(where: { $0.id == photo.id }) else { return }
        importedPhotos[idx].colorLabel = colorLabel
        if selectedPhoto?.id == photo.id {
            selectedPhoto = importedPhotos[idx]
        }
    }
}
