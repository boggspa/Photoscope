//
//  CacheWarmingManager.swift
//  Photoscope
//

import Foundation

/// Manages intelligent cache warming and preloading strategies
class CacheWarmingManager {
    static let shared = CacheWarmingManager()

    /// Preload adjacent photos' previews when a photo is selected
    /// Conservative: ±2 photos
    func warmAdjacentPhotos(for photoId: UUID, in photos: [PhotoItem], radius: Int = 2) {
        guard let index = photos.firstIndex(where: { $0.id == photoId }) else { return }

        let startIndex = max(0, index - radius)
        let endIndex = min(photos.count - 1, index + radius)

        for i in startIndex...endIndex {
            let photo = photos[i]
            if i != index {  // Don't requeue current photo
                queuePreviewGeneration(for: photo)
            }
        }
    }

    /// Warm the entire library at low priority
    /// Useful for idle time when user isn't actively editing
    func warmLibrary(for photos: [PhotoItem]) {
        for photo in photos {
            queuePreviewGeneration(for: photo)
        }
    }

    // MARK: - Private

    /// Queue preview generation if not already cached
    private func queuePreviewGeneration(for photo: PhotoItem) {
        // Check if preview already cached
        if ImageCacheManager.shared.isCachedPreview(for: photo.id) {
            return
        }

        // Queue at low priority
        PreviewGenerationQueue.shared.queuePreviewGeneration(
            for: photo.id,
            fileURL: photo.url
        )
    }
}
