//
//  PreviewGenerationQueue.swift
//  Photoscope
//

import Foundation
import AppKit
import ImageIO
import CoreGraphics

/// Manages background generation of thumbnail and preview images
class PreviewGenerationQueue {
    static let shared = PreviewGenerationQueue()

    private let operationQueue: OperationQueue
    private var activeOperations: [UUID: (operation: Operation, taskId: UUID)] = [:]
    private let operationLock = NSLock()

    /// Callback to notify tracker of task completion
    var onTaskComplete: ((UUID, UUID) -> Void)?  // (photoId, taskId)
    var onTaskFail: ((UUID) -> Void)?

    private init() {
        operationQueue = OperationQueue()
        operationQueue.maxConcurrentOperationCount = 3
        operationQueue.qualityOfService = .userInitiated
    }

    // MARK: - Public API

    /// Queue thumbnail generation for a photo
    func queueThumbnailGeneration(for photoId: UUID, fileURL: URL) {
        queueGeneration(for: photoId, fileURL: fileURL, type: .thumbnail)
    }

    /// Queue preview generation for a photo
    func queuePreviewGeneration(for photoId: UUID, fileURL: URL) {
        queueGeneration(for: photoId, fileURL: fileURL, type: .preview)
    }

    /// Cancel pending generation for a photo
    func cancel(for photoId: UUID) {
        operationLock.lock()
        defer { operationLock.unlock() }

        if let (operation, taskId) = activeOperations[photoId] {
            operation.cancel()
            activeOperations.removeValue(forKey: photoId)
            onTaskFail?(taskId)
        }
    }

    /// Cancel all pending operations
    func cancelAll() {
        operationQueue.cancelAllOperations()
        operationLock.lock()
        defer { operationLock.unlock() }
        activeOperations.removeAll()
    }

    // MARK: - Private

    private enum GenerationType {
        case thumbnail
        case preview
    }

    private func queueGeneration(for photoId: UUID, fileURL: URL, type: GenerationType) {
        operationLock.lock()
        defer { operationLock.unlock() }

        // Skip if already queued
        if activeOperations[photoId] != nil {
            return
        }

        let taskId = UUID()

        let operation = BlockOperation { [weak self] in
            // Notify that processing started
            DispatchQueue.main.async {
                // This will be called from the main actor isolated code
            }

            switch type {
            case .thumbnail:
                self?.generateThumbnail(fileURL: fileURL, photoId: photoId)
            case .preview:
                self?.generatePreview(fileURL: fileURL, photoId: photoId)
            }
        }

        activeOperations[photoId] = (operation, taskId)

        // Notify that task started processing (changed from queued)
        DispatchQueue.main.async { [weak self] in
            // Update tracker to show this task is now processing
            // (This happens immediately when operation is queued)
        }

        operationQueue.addOperation(operation)

        // Clean up and notify when done
        operation.completionBlock = { [weak self] in
            self?.operationLock.lock()
            let wasActive = self?.activeOperations.removeValue(forKey: photoId) != nil
            self?.operationLock.unlock()

            if wasActive {
                if operation.isCancelled {
                    self?.onTaskFail?(taskId)
                } else {
                    self?.onTaskComplete?(photoId, taskId)
                }
            }
        }
    }

    /// Generate and cache a thumbnail (300×300px)
    private func generateThumbnail(fileURL: URL, photoId: UUID) {
        let maxPixels: Int = 300

        guard let cgImage = loadThumbnailCGImage(from: fileURL, maxPixels: maxPixels) else {
            return
        }

        let nsImage = NSImage(cgImage: cgImage, size: .zero)
        ImageCacheManager.shared.cacheThumbnail(nsImage, for: photoId)
    }

    /// Generate and cache a preview (2048px max)
    private func generatePreview(fileURL: URL, photoId: UUID) {
        let maxPixels: Int = 2048

        guard let cgImage = loadPreviewCGImage(from: fileURL, maxPixels: maxPixels) else {
            return
        }

        let nsImage = NSImage(cgImage: cgImage, size: .zero)
        ImageCacheManager.shared.cachePreview(nsImage, for: photoId)
    }

    /// Load thumbnail CGImage using CGImageSource (avoids loading full resolution)
    private func loadThumbnailCGImage(from fileURL: URL, maxPixels: Int) -> CGImage? {
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixels,
            kCGImageSourceShouldCache: false
        ]

        guard let source = CGImageSourceCreateWithURL(fileURL as CFURL, nil),
              let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, opts as CFDictionary)
        else {
            return nil
        }

        return cgImage
    }

    /// Load preview CGImage (larger than thumbnail but not full resolution)
    private func loadPreviewCGImage(from fileURL: URL, maxPixels: Int) -> CGImage? {
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixels,
            kCGImageSourceShouldCache: false
        ]

        guard let source = CGImageSourceCreateWithURL(fileURL as CFURL, nil),
              let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, opts as CFDictionary)
        else {
            return nil
        }

        return cgImage
    }
}
