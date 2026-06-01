//
//  AppState.swift
//  Photoscope
//

import SwiftUI
import AppKit
import Combine
import CoreText
import OSLog

struct AppNotification: Identifiable, Equatable {
    enum Kind: Equatable {
        case error
        case warning
    }

    let id = UUID()
    var title: String
    var message: String
    var kind: Kind = .error
}

@MainActor
final class AppState: ObservableObject {

    // MARK: - Published state

    @Published var importedPhotos: [PhotoItem] = []

    /// Background task tracker for monitoring and metrics
    @Published var backgroundTasks = BackgroundTaskTracker()

    @Published var selectedPhoto: PhotoItem? {
        didSet {
            // Persist the outgoing photo's adjustments before switching.
            if let old = oldValue {
                photoEditStates[old.id] = currentEditState(for: old.id)
            }
            loadSelectedImage()
        }
    }

    /// Base (global) colour adjustments — always applied first.
    @Published var colorAdjustments = ColorAdjustments() { didSet {
        recordUserInteraction()  // Reset idle timer on adjustment
        scheduleProcessing()
    } }

    /// Correction layers stacked on top of the base.
    @Published var correctionLayers: [CorrectionLayer] = [] { didSet {
        recordUserInteraction()  // Reset idle timer on layer change
        scheduleProcessing()
    } }

    /// Circular non-destructive retouch operations applied after base adjustments and layers.
    @Published var retouchSpots: [RetouchSpot] = [] { didSet {
        recordUserInteraction()
        scheduleProcessing()
    } }

    /// Which layer is active in the panel — nil means the base.
    @Published var selectedLayerID: UUID? = nil

    /// Named edit snapshots for the selected photo. Stores adjustment state only, not pixels.
    @Published var editSnapshots: [EditSnapshot] = []

    /// Show the mask overlay on the viewport for the selected correction layer.
    @Published var showMaskOverlay: Bool = false

    @Published var exportSettings = ExportSettings()
    @Published var processedImage: CGImage?
    @Published var imageVersion:   Int  = 0
    @Published var isProcessing:   Bool = false
    @Published var notification: AppNotification?

    /// ISO speed read from the selected photo's EXIF (nil if unavailable).
    @Published var nativeISO: Int? = nil

    /// ISO source: "ISOSpeedRatings", "RecommendedExposureIndex", "MakerNote", etc.
    /// Useful for transparency about which EXIF field was used for ISO detection.
    @Published var isoSource: String? = nil

    /// RAW decode mode used for the currently selected source image.
    /// Useful to prevent RAW-only features on preview decodes.
    @Published var rawDecodeMode: RawDecodeMode = .notRaw

    /// Exposure analysis results (clipping detection, recovery suggestions).
    /// Set during processing if RAW metadata is available.
    @Published var exposureAnalysis: ExposureAnalysis? = nil

    /// Exposure fusion analysis (comparing RAW with JPEG sidecar).
    /// Set during processing if a JPEG sidecar is found.
    @Published var exposureFusionAnalysis: ExposureFusionAnalysis? = nil

    /// Current recovery preset preference (Conservative, Balanced, Aggressive, Custom).
    @Published var selectedRecoveryPreset: String = "balanced" {
        didSet {
            UserDefaults.standard.set(selectedRecoveryPreset, forKey: "SelectedRecoveryPreset")
        }
    }

    /// Public accessor for current RAW metadata (from EXIF data).
    /// Used by UI views to display and access metadata.
    var currentRAWMetadata: RAWMetadata {
        guard let photoID = selectedPhoto?.id else { return RAWMetadata() }
        return photoEditStates[photoID]?.exifMetadata.rawMetadata ?? RAWMetadata()
    }

    /// Public accessor for current EXIF metadata.
    /// Used by UI views to display and access metadata.
    var currentEXIFMetadata: EXIFMetadata {
        guard let photoID = selectedPhoto?.id else { return EXIFMetadata() }
        return photoEditStates[photoID]?.exifMetadata ?? EXIFMetadata()
    }

    /// Public accessor for the selected photo's persisted RAW decode/capture state.
    var currentRawCapture: RawCaptureState {
        guard let photoID = selectedPhoto?.id else { return RawCaptureState() }
        return photoEditStates[photoID]?.rawCapture ?? RawCaptureState()
    }

    func isPhotoEdited(_ photo: PhotoItem) -> Bool {
        if selectedPhoto?.id == photo.id {
            return currentEditState(for: photo.id).hasVisualEdits
        }
        return photoEditStates[photo.id]?.hasVisualEdits ?? false
    }

    func setRating(_ rating: Int, for photo: PhotoItem) {
        guard let idx = importedPhotos.firstIndex(where: { $0.id == photo.id }) else { return }
        importedPhotos[idx].rating = min(max(rating, 0), 5)
    }

    func toggleFlag(for photo: PhotoItem) {
        guard let idx = importedPhotos.firstIndex(where: { $0.id == photo.id }) else { return }
        importedPhotos[idx].isFlagged.toggle()
    }

    /// Adjustment clipboard for copy → paste across photos.
    @Published var adjustmentClipboard: PhotoEditState? = nil

    /// Show batch metadata editor
    @Published var showBatchMetadataEditor = false

    /// Track active export batch task ID (for coordinating multiple exports)
    var activeExportBatchId: UUID?

    /// Track if we've shown first-import ML detection prompt this session
    var hasShownFirstImportDialog = false

    /// Cache size limit in bytes (default 1GB)
    @Published var cacheSizeLimit: Int64 = 1_000_000_000 {
        didSet {
            UserDefaults.standard.set(cacheSizeLimit, forKey: "CacheSizeLimit")
        }
    }

    /// Current cache size in bytes
    @Published var currentCacheSize: Int64 = 0

    // MARK: - Processing state

    /// The unprocessed source image (EDR/linear if RAW) — used as input to the pipeline.
    @Published var sourceImage: CIImage?

    /// Image after transforms only (crop, rotate, flip) but before color/FX adjustments.
    /// Used for meaningful before/after comparisons: "composition vs final look"
    @Published var transformedImage: CGImage?

    /// Cached preview while full resolution loads
    @Published var previewImage: CGImage?

    var processingTask: Task<Void, Never>?
    var imageLoadTask: Task<Void, Never>?
    private var cancellables = Set<AnyCancellable>()

    /// Per-photo edit state — keyed by PhotoItem.id.
    var photoEditStates: [UUID: PhotoEditState] = [:]

    /// Security-scoped URLs kept open while sandboxed project resources are loaded.
    var securityScopedResourceAccess: [URL: URL] = [:]

    /// Persisted library index (for faster startup)
    var libraryIndex = ImageLibraryIndex()

    /// Idle timer for cache warming
    var idleTimer: DispatchSourceTimer?
    var lastInteractionTime = Date()
    var isWarmingLibrary = false
    let idleThreshold: TimeInterval = 5.0  // Conservative: 5 seconds

    // MARK: - Initialization

    init() {
        // Load cache size limit from user defaults
        if UserDefaults.standard.object(forKey: "CacheSizeLimit") != nil {
            cacheSizeLimit = UserDefaults.standard.integer(forKey: "CacheSizeLimit") > 0
                ? Int64(UserDefaults.standard.integer(forKey: "CacheSizeLimit"))
                : 1_000_000_000
        }

        // Load recovery preset preference
        if let savedPreset = UserDefaults.standard.string(forKey: "SelectedRecoveryPreset") {
            selectedRecoveryPreset = savedPreset
        }

        // Load persisted library index for faster startup
        loadLibraryIndex()

        ExportPresetStore.reportError = { [weak self] title, message in
            Task { @MainActor in
                self?.showError(title, message: message)
            }
        }

        // Update cache size periodically
        updateCacheSize()

        // Wire up tracker callbacks
        setupTrackerCallbacks()

        // Forward nested tracker changes so UI that observes AppState refreshes when
        // background task progress/status changes.
        backgroundTasks.objectWillChange
            .sink { [weak self] _ in
                Task { @MainActor in
                    self?.objectWillChange.send()
                }
            }
            .store(in: &cancellables)

        // Start idle detection timer
        startIdleDetection()
    }

    deinit {
        idleTimer?.cancel()
        ExportPresetStore.reportError = nil
        do {
            try libraryIndex.save()
        } catch {
            Logger(subsystem: Bundle.main.bundleIdentifier ?? "io.github.boggspa.Photoscope", category: "AppState")
                .error("Failed to save library index on app quit: \(error.localizedDescription, privacy: .public)")
        }
    }

    func showError(_ title: String, message: String) {
        notification = AppNotification(title: title, message: message, kind: .error)
    }

    func showWarning(_ title: String, message: String) {
        notification = AppNotification(title: title, message: message, kind: .warning)
    }

    // MARK: - Tracker Callbacks

    private func setupTrackerCallbacks() {
        // Wire PreviewGenerationQueue
        PreviewGenerationQueue.shared.onTaskComplete = { [weak self] photoId, taskId in
            DispatchQueue.main.async { [weak self] in
                self?.backgroundTasks.completeTask(taskId)
            }
        }

        PreviewGenerationQueue.shared.onTaskFail = { [weak self] taskId in
            DispatchQueue.main.async { [weak self] in
                self?.backgroundTasks.failTask(taskId)
            }
        }

        // Wire ImageCacheManager
        ImageCacheManager.shared.onCacheHit = { [weak self] in
            DispatchQueue.main.async { [weak self] in
                self?.backgroundTasks.recordCacheHit()
            }
        }

        ImageCacheManager.shared.onCacheMiss = { [weak self] in
            DispatchQueue.main.async { [weak self] in
                self?.backgroundTasks.recordCacheMiss()
            }
        }
    }

    var activeBatchExportTask: BackgroundTask? {
        backgroundTasks.activeTasks.first { $0.type == .batchExport }
    }

    var isBatchExporting: Bool {
        activeBatchExportTask != nil
    }

    var activeBatchExportProgress: (current: Int, total: Int)? {
        guard let task = activeBatchExportTask, !importedPhotos.isEmpty else { return nil }

        let total = importedPhotos.count
        let current = min(total, max(0, Int((task.progress * Double(total)).rounded())))
        return (current, total)
    }


}
