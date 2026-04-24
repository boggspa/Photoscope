//
//  AppState.swift
//  Photoscope
//

import SwiftUI
import AppKit
import Combine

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

    /// Which layer is active in the panel — nil means the base.
    @Published var selectedLayerID: UUID? = nil

    /// Show the mask overlay on the viewport for the selected correction layer.
    @Published var showMaskOverlay: Bool = false

    @Published var exportSettings = ExportSettings()
    @Published var processedImage: CGImage?
    @Published var imageVersion:   Int  = 0
    @Published var isProcessing:   Bool = false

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

    /// Adjustment clipboard for copy → paste across photos.
    @Published var adjustmentClipboard: PhotoEditState? = nil

    /// Show batch metadata editor
    @Published var showBatchMetadataEditor = false

    /// Batch export progress (nil when idle) - DEPRECATED: Use backgroundTasks instead
    @Published var batchExportProgress: (current: Int, total: Int)? = nil {
        didSet {
            // For backwards compatibility with UI that still uses this property
            // (will be phased out in favor of backgroundTasks)
        }
    }

    /// Track active export batch task ID (for coordinating multiple exports)
    private var activeExportBatchId: UUID?

    /// Track if we've shown first-import ML detection prompt this session
    private var hasShownFirstImportDialog = false

    /// Cache size limit in bytes (default 1GB)
    @Published var cacheSizeLimit: Int64 = 1_000_000_000 {
        didSet {
            UserDefaults.standard.set(cacheSizeLimit, forKey: "CacheSizeLimit")
        }
    }

    /// Current cache size in bytes
    @Published var currentCacheSize: Int64 = 0

    // MARK: - Private

    /// The unprocessed source image (EDR/linear if RAW) — used as input to the pipeline.
    @Published var sourceImage: CIImage?

    /// Image after transforms only (crop, rotate, flip) but before color/FX adjustments.
    /// Used for meaningful before/after comparisons: "composition vs final look"
    @Published var transformedImage: CGImage?

    /// Cached preview while full resolution loads
    @Published var previewImage: CGImage?

    private var processingTask: Task<Void, Never>?
    private var imageLoadTask: Task<Void, Never>?

    /// Per-photo edit state — keyed by PhotoItem.id.
    private var photoEditStates: [UUID: PhotoEditState] = [:]

    /// Persisted library index (for faster startup)
    private var libraryIndex = ImageLibraryIndex()

    /// Idle timer for cache warming
    private var idleTimer: DispatchSourceTimer?
    private var lastInteractionTime = Date()
    private var isWarmingLibrary = false
    private let idleThreshold: TimeInterval = 5.0  // Conservative: 5 seconds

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

        // Update cache size periodically
        updateCacheSize()

        // Wire up tracker callbacks
        setupTrackerCallbacks()

        // Start idle detection timer
        startIdleDetection()
    }

    deinit {
        idleTimer?.cancel()
        // Save library index in background
        Task.detached(priority: .background) { [index = libraryIndex] in
            do {
                try index.save()
            } catch {
                print("Failed to save library index on app quit: \(error)")
            }
        }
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

    // MARK: - Active adjustments (base or selected layer)

    /// Read/write the adjustments for whichever layer is currently selected.
    var activeAdjustments: ColorAdjustments {
        get {
            if let id = selectedLayerID,
               let layer = correctionLayers.first(where: { $0.id == id }) {
                return layer.adjustments
            }
            return colorAdjustments
        }
        set {
            if let id = selectedLayerID,
               let idx = correctionLayers.firstIndex(where: { $0.id == id }) {
                correctionLayers[idx].adjustments = newValue
            } else {
                colorAdjustments = newValue
            }
        }
    }

    var selectedLayer: CorrectionLayer? {
        get { correctionLayers.first { $0.id == selectedLayerID } }
        set {
            guard let l = newValue,
                  let idx = correctionLayers.firstIndex(where: { $0.id == l.id })
            else { return }
            correctionLayers[idx] = l
        }
    }

    // MARK: - File management

    func importPhotos(urls: [URL]) {
        let deduped = urls.filter { url in !importedPhotos.contains(where: { $0.url == url }) }
        let newPhotos = deduped.map { PhotoItem(url: $0) }
        importedPhotos.append(contentsOf: newPhotos)

        // Update library index
        for photo in newPhotos {
            libraryIndex.addOrUpdate(photo.metadata)
        }
        // Save in background
        let indexToSave = libraryIndex
        Task.detached(priority: .background) {
            try? indexToSave.save()
        }

        if selectedPhoto == nil { selectedPhoto = importedPhotos.first }

        // Show first-import ML detection prompt
        showFirstImportDialogIfNeeded()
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
                print("Detection failed for photo: \(error)")
            }
        }
    }

    func removePhoto(_ photo: PhotoItem) {
        photoEditStates.removeValue(forKey: photo.id)
        importedPhotos.removeAll { $0.id == photo.id }
        ImageCacheManager.shared.clearCache(for: photo.id)

        // Update library index
        libraryIndex.remove(id: photo.id)
        // Save in background
        let indexToSave = libraryIndex
        Task.detached(priority: .background) {
            try? indexToSave.save()
        }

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
    private func loadLibraryIndex() {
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
    private func startIdleDetection() {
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

    // MARK: - Metadata management

    /// Get binding to current photo's metadata (for UI bindings)
    var metadataBinding: Binding<EXIFMetadata> {
        Binding(
            get: { self.currentEditState().exifMetadata },
            set: { newValue in
                guard let photoId = self.selectedPhoto?.id else { return }
                var state = self.photoEditStates[photoId] ?? PhotoEditState()
                state.exifMetadata = newValue
                state.rawCapture = RawCaptureState(
                    decodeMode: state.rawCapture.decodeMode,
                    nativeISO: newValue.cameraInfo.iso ?? state.rawCapture.nativeISO,
                    isoSource: state.rawCapture.isoSource,
                    cameraInfo: newValue.cameraInfo,
                    rawMetadata: newValue.rawMetadata
                )
                self.photoEditStates[photoId] = state
                self.recordUserInteraction()
            }
        )
    }

    /// Load full EXIF metadata for the current photo
    func loadMetadataForCurrentPhoto() {
        guard let photo = selectedPhoto else { return }
        let fullExif = photo.loadFullEXIF()

        var state = photoEditStates[photo.id] ?? PhotoEditState()
        state.exifMetadata.cameraInfo = fullExif.cameraInfo
        state.exifMetadata.rawMetadata = fullExif.rawMetadata
        state.exifMetadata.lastModified = fullExif.lastModified
        state.exifMetadata.editableMetadata.location = fullExif.editableMetadata.location
        state.rawCapture = RawCaptureState(
            decodeMode: state.rawCapture.decodeMode,
            nativeISO: fullExif.cameraInfo.iso ?? state.rawCapture.nativeISO,
            isoSource: state.rawCapture.isoSource,
            cameraInfo: fullExif.cameraInfo,
            rawMetadata: fullExif.rawMetadata
        )
        photoEditStates[photo.id] = state
    }

    /// Apply batch metadata changes to multiple photos
    func applyBatchMetadata(
        toPhotosWithIDs photoIDs: [UUID],
        artist: String?,
        copyright: String?,
        keywords: [String],
        mergeKeywords: Bool,
        location: (latitude: Double, longitude: Double)?
    ) {
        for photoId in photoIDs {
            var state = photoEditStates[photoId] ?? PhotoEditState()
            var metadata = state.exifMetadata

            if let artist = artist, !artist.isEmpty {
                metadata.editableMetadata.artist = artist
            }

            if let copyright = copyright, !copyright.isEmpty {
                metadata.editableMetadata.copyright = copyright
            }

            if !keywords.isEmpty {
                if mergeKeywords {
                    let merged = Set(metadata.editableMetadata.keywords).union(Set(keywords))
                    metadata.editableMetadata.keywords = Array(merged).sorted()
                } else {
                    metadata.editableMetadata.keywords = keywords
                }
            }

            if let (lat, lng) = location {
                metadata.editableMetadata.location.latitude = lat
                metadata.editableMetadata.location.longitude = lng
            }

            state.exifMetadata = metadata
            photoEditStates[photoId] = state
            recordUserInteraction()
        }
    }

    // MARK: - Layer management

    func addCorrectionLayer() {
        let n = correctionLayers.count + 1
        let layer = CorrectionLayer(name: "Layer \(n)")
        correctionLayers.append(layer)
        selectedLayerID = layer.id
        showMaskOverlay = true
    }

    func removeCorrectionLayer(id: UUID) {
        correctionLayers.removeAll { $0.id == id }
        if selectedLayerID == id {
            selectedLayerID = nil
            showMaskOverlay = false
        }
    }

    func moveLayer(fromOffsets: IndexSet, toOffset: Int) {
        correctionLayers.move(fromOffsets: fromOffsets, toOffset: toOffset)
    }

    func toggleLayerVisibility(id: UUID) {
        if let idx = correctionLayers.firstIndex(where: { $0.id == id }) {
            correctionLayers[idx].isVisible.toggle()
        }
    }

    // MARK: - Adjustment clipboard (copy / paste)

    func copyAdjustments() {
        adjustmentClipboard = currentEditState()
    }

    /// Paste base adjustments + layers from the clipboard into the current photo.
    func pasteAdjustments() {
        guard let clip = adjustmentClipboard else { return }
        colorAdjustments = clip.colorAdjustments
        correctionLayers = clip.correctionLayers
        selectedLayerID  = nil
        showMaskOverlay  = false
    }

    // MARK: - Image loading & processing

    private func loadSelectedImage() {
        processingTask?.cancel()
        imageLoadTask?.cancel()
        sourceImage    = nil
        previewImage   = nil
        processedImage = nil
        nativeISO      = nil
        isoSource      = nil
        rawDecodeMode  = .notRaw
        exposureAnalysis = nil
        exposureFusionAnalysis = nil
        imageVersion  += 1
        recordUserInteraction()  // Reset idle timer on photo selection

        guard var photo = selectedPhoto else { isProcessing = false; return }

        let isFirstVisit = photoEditStates[photo.id] == nil
        let fullExif = photo.loadFullEXIF()

        // Restore this photo's saved edit state (fresh defaults if never edited).
        // Assignments trigger scheduleProcessing() but return immediately (sourceImage == nil).
        let state = photoEditStates[photo.id] ?? PhotoEditState()
        colorAdjustments = state.colorAdjustments
        correctionLayers = state.correctionLayers
        selectedLayerID  = state.selectedLayerID
        showMaskOverlay  = false
        nativeISO      = state.rawCapture.nativeISO ?? fullExif.cameraInfo.iso
        isoSource      = state.rawCapture.isoSource
        rawDecodeMode  = state.rawCapture.decodeMode

        // Preserve and refresh captured metadata on every load (for raw recovery + UI display).
        var enrichedState = state
        enrichedState.exifMetadata.cameraInfo = fullExif.cameraInfo
        enrichedState.exifMetadata.rawMetadata = fullExif.rawMetadata
        enrichedState.exifMetadata.lastModified = Date()
        enrichedState.rawCapture = RawCaptureState(
            decodeMode: state.rawCapture.decodeMode,
            nativeISO: fullExif.cameraInfo.iso ?? state.rawCapture.nativeISO,
            isoSource: state.rawCapture.isoSource,
            cameraInfo: fullExif.cameraInfo,
            rawMetadata: fullExif.rawMetadata
        )
        photoEditStates[photo.id] = enrichedState

        // Auto-apply lens correction profile if not already set
        // Only apply to new edits (first time viewing this photo).
        if colorAdjustments.lensCorrectionProfile == nil && isFirstVisit {
            // Load camera and lens metadata for profile matching
            let cameraMake = fullExif.cameraInfo.make
            let lensModel = fullExif.cameraInfo.lensModel
            let focalLength = fullExif.cameraInfo.focalLength

            // Find matching lens correction profile
            if let matchingProfile = LensCorrectionManager.shared.findMatchingProfile(
                cameraMake: cameraMake,
                lensModel: lensModel,
                focalLength: focalLength
            ) {
                colorAdjustments.lensCorrectionProfile = matchingProfile
                // Keep applyLensCorrections = true by default
                colorAdjustments.applyLensCorrections = true
            }
        }

        // Auto-apply camera profile if not already set
        // Only apply to new edits (first time viewing this photo)
        if colorAdjustments.cameraProfile == nil && isFirstVisit {
            // Load camera metadata for profile matching
            let cameraMake = fullExif.cameraInfo.make
            let cameraModel = fullExif.cameraInfo.model

            // Find matching camera color profile
            if let matchingProfile = CameraProfileManager.shared.findMatchingProfile(
                cameraMake: cameraMake,
                cameraModel: cameraModel
            ) {
                colorAdjustments.cameraProfile = matchingProfile
                // Keep applyCameraProfile = true by default
                colorAdjustments.applyCameraProfile = true
            }
        }

        // Seed white balance to captured shot values on first visit when available.
        if isFirstVisit {
            if let temp = fullExif.cameraInfo.whiteBalanceTemperature, (2000...15000).contains(Int(temp)) {
                colorAdjustments.whiteBalance = temp
            }
            if let tint = fullExif.cameraInfo.whiteBalanceTint {
                colorAdjustments.tint = max(-150, min(150, tint))
            }
        }

        isProcessing = true

        // Warm adjacent photos (conservative: ±2)
        CacheWarmingManager.shared.warmAdjacentPhotos(for: photo.id, in: importedPhotos, radius: 2)

        // Progressive loading: load preview first, then full resolution
        imageLoadTask = Task.detached(priority: .userInitiated) { [weak self] in
            // Step 1: Try to load preview quickly (from cache or generate)
            if let preview = photo.loadPreview() {
                let previewCG = preview.cgImage(forProposedRect: nil, context: nil, hints: nil)
                await MainActor.run { [weak self] in
                    guard let self, !Task.isCancelled else { return }
                    self.previewImage = previewCG
                }
            }

            // Step 2: Load full resolution in background
            let fullLoad = photo.loadFullResolutionCIImageWithMode()
            let isoData = photo.readISOWithSource()
            let resolvedNativeISO = fullExif.cameraInfo.iso ?? isoData?.iso
            let resolvedISOSource = fullExif.cameraInfo.iso == nil ? isoData?.source : "EXIF"
            let resolvedEXIF: EXIFMetadata = {
                var metadata = fullExif
                if metadata.cameraInfo.iso == nil {
                    metadata.cameraInfo.iso = resolvedNativeISO
                }
                return metadata
            }()

            await MainActor.run { [weak self] in
                guard let self, !Task.isCancelled else { return }
                let capture = RawCaptureState(
                    decodeMode: fullLoad.decodeMode,
                    nativeISO: resolvedNativeISO,
                    isoSource: resolvedISOSource,
                    cameraInfo: resolvedEXIF.cameraInfo,
                    rawMetadata: resolvedEXIF.rawMetadata
                )
                var refreshedState = self.photoEditStates[photo.id] ?? PhotoEditState()
                refreshedState.exifMetadata.cameraInfo = resolvedEXIF.cameraInfo
                refreshedState.exifMetadata.rawMetadata = resolvedEXIF.rawMetadata
                refreshedState.exifMetadata.lastModified = Date()
                refreshedState.rawCapture = capture
                self.photoEditStates[photo.id] = refreshedState
                self.sourceImage = fullLoad.image
                self.rawDecodeMode = fullLoad.decodeMode
                self.nativeISO   = resolvedNativeISO
                self.isoSource   = resolvedISOSource
                self.scheduleProcessing()
            }
        }
    }

    func scheduleProcessing() {
        processingTask?.cancel()
        guard let source = sourceImage else { isProcessing = false; return }
        let baseAdj   = colorAdjustments
        let layers    = correctionLayers
        let nativeISO = self.nativeISO
        let selectedPhoto = self.selectedPhoto  // Capture for exposure analysis
        let decodeMode = self.rawDecodeMode
        let isRaw = (selectedPhoto?.isRAW ?? false) && decodeMode.isRawSensorData
        let rawMetadata = isRaw ? currentEditState().exifMetadata.rawMetadata : nil
        isProcessing  = true

        processingTask = Task.detached(priority: .userInitiated) { [weak self] in
            try? await Task.sleep(for: .milliseconds(80))
            guard !Task.isCancelled else { return }

            // Generate transform-only image for before/after comparison
            let transformedImg = ImageProcessor.applyTransformsOnly(baseAdj.transform, to: source)

            // Generate fully-processed image
            let baseCI = ImageProcessor.applyToCIImage(baseAdj, source: source, nativeISO: nativeISO, rawMetadata: rawMetadata)

            let result: CGImage?
            if layers.isEmpty {
                result = ImageProcessor.ciContext.createCGImage(baseCI, from: baseCI.extent)
            } else {
                result = LayerCompositor.composite(source: source, base: baseCI, layers: layers)
            }

            // Compute exposure analysis for RAW files
            let scopeData = ScopeAnalyzer.analyze(source, rawMetadata: rawMetadata, isRaw: isRaw)
            let exposure = scopeData.exposure

            // Compute exposure fusion analysis if JPEG sidecar exists
            var fusion: ExposureFusionAnalysis? = nil
            if isRaw, let sidecarURL = selectedPhoto?.findExposureSidecar() {
                let jpegSource = CGImageSourceCreateWithURL(sidecarURL as CFURL, nil)
                if let jpegSource = jpegSource,
                   let jpegImage = CGImageSourceCreateImageAtIndex(jpegSource, 0, nil) {
                    fusion = ExposureFusion.compare(
                        rawImage: source,
                        jpegImage: jpegImage,
                        rawHistogram: scopeData.histogram
                    )
                }
            }

            await MainActor.run { [weak self] in
                guard let self, !Task.isCancelled else { return }
                self.transformedImage = transformedImg
                self.processedImage = result
                self.exposureAnalysis = exposure
                self.exposureFusionAnalysis = fusion
                self.imageVersion  += 1
                self.isProcessing   = false
            }
        }
    }

    // MARK: - Project save / load

    func saveProject() {
        // Flush current photo's state into the dict before serialising.
        if let current = selectedPhoto {
            photoEditStates[current.id] = currentEditState()
        }

        var editsByURL: [String: PhotoEditState] = [:]
        for photo in importedPhotos {
            if let state = photoEditStates[photo.id] {
                editsByURL[photo.url.absoluteString] = state
            }
        }

        let project = PhotoscopeProject(
            photoURLStrings:   importedPhotos.map { $0.url.absoluteString },
            editStates:        editsByURL,
            selectedURLString: selectedPhoto?.url.absoluteString
        )

        guard let data = try? JSONEncoder().encode(project) else { return }

        let panel = NSSavePanel()
        panel.allowedContentTypes  = [.photoscopeProject]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = "Untitled.photoscope"
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            try? data.write(to: url)
        }
    }

    func loadProject() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes   = [.photoscopeProject]
        panel.canChooseFiles        = true
        panel.canChooseDirectories  = false
        panel.allowsMultipleSelection = false
        panel.begin { [weak self] response in
            guard let self, response == .OK, let url = panel.url,
                  let data = try? Data(contentsOf: url),
                  let project = try? JSONDecoder().decode(PhotoscopeProject.self, from: data)
            else { return }

            // Rebuild PhotoItem list from saved URL strings.
            let photos = project.photoURLStrings.compactMap { str -> PhotoItem? in
                guard let photoURL = URL(string: str) else { return nil }
                // Skip files that no longer exist on disk.
                guard FileManager.default.fileExists(atPath: photoURL.path) else { return nil }
                return PhotoItem(url: photoURL)
            }

            // Restore edit states keyed by URL → PhotoItem.id.
            var restoredStates: [UUID: PhotoEditState] = [:]
            for photo in photos {
                if let state = project.editStates[photo.url.absoluteString] {
                    restoredStates[photo.id] = state
                }
            }

            let selectedURL = project.selectedURLString

            // Apply on main actor.
            self.importedPhotos  = photos
            self.photoEditStates = restoredStates

            // Select the photo that was active at save time (or the first).
            let target = photos.first(where: { $0.url.absoluteString == selectedURL })
                      ?? photos.first
            self.selectedPhoto = target
        }
    }

    // MARK: - Export (single)

    func exportCurrentImage() {
        guard let image = processedImage else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes  = [exportSettings.format.utType]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = exportFilename()
        if let dest = exportSettings.destination { panel.directoryURL = dest }

        // Prepare metadata to embed if enabled
        var settings = exportSettings
        if settings.preserveMetadata {
            settings.exportMetadata = currentEditState().exifMetadata
        }

        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            Task.detached { AppState.writeExportImage(image, to: url, settings: settings) }
        }
    }

    // MARK: - Export (batch)

    /// Export every photo in the list, each with its own saved corrections.
    func exportAllImages() {
        // Flush in-memory state for the current photo before we snapshot the dict.
        if let current = selectedPhoto {
            photoEditStates[current.id] = currentEditState()
        }

        let photos       = importedPhotos
        guard !photos.isEmpty else { return }
        let settings     = exportSettings
        let states       = photoEditStates          // snapshot
        let currentID    = selectedPhoto?.id
        let currentState = currentEditState()
        let defaultState = PhotoEditState()

        let panel = NSOpenPanel()
        panel.canChooseFiles       = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.message = "Choose a destination folder for \(photos.count) image\(photos.count == 1 ? "" : "s")"
        panel.prompt  = "Export Here"
        if let dest = settings.destination { panel.directoryURL = dest }

        panel.begin { [weak self] response in
            guard let self, response == .OK, let folder = panel.url else { return }

            // Create a master batch task for tracking overall progress
            let batchId = UUID()
            let batchTask = self.backgroundTasks.startTask(for: UUID(), type: .batchExport)
            self.activeExportBatchId = batchId

            // For backwards compatibility
            self.batchExportProgress = (current: 0, total: photos.count)

            Task.detached(priority: .userInitiated) { [weak self] in
                for (i, photo) in photos.enumerated() {
                    guard self?.activeExportBatchId == batchId else { break }  // Cancel if new export started

                    let state = (photo.id == currentID ? currentState : nil)
                                ?? states[photo.id]
                                ?? defaultState

                    let loaded = photo.loadFullResolutionCIImageWithMode()
                    if let source = loaded.image {
                        let rawMetadata = loaded.decodeMode.isRawSensorData
                            ? (state.exifMetadata.rawMetadata.isValid ? state.exifMetadata.rawMetadata : photo.loadRAWMetadata())
                            : nil
                        let iso = state.rawCapture.nativeISO
                            ?? state.exifMetadata.cameraInfo.iso
                            ?? photo.readISO()
                        let baseCI = ImageProcessor.applyToCIImage(
                            state.colorAdjustments, source: source, nativeISO: iso, rawMetadata: rawMetadata)

                        let result: CGImage?
                        if state.correctionLayers.isEmpty {
                            result = ImageProcessor.ciContext.createCGImage(baseCI, from: baseCI.extent)
                        } else {
                            result = LayerCompositor.composite(
                                source: source, base: baseCI, layers: state.correctionLayers)
                        }

                        if let img = result {
                            let base     = photo.url.deletingPathExtension().lastPathComponent
                            let suffix   = settings.filenameSuffix
                            let filename = "\(base)\(suffix.isEmpty ? "" : suffix).\(settings.format.fileExtension)"

                            // Prepare export settings with metadata if enabled
                            var exportSettings = settings
                            if exportSettings.preserveMetadata {
                                exportSettings.exportMetadata = state.exifMetadata
                            }

                            AppState.writeExportImage(img, to: folder.appendingPathComponent(filename),
                                                      settings: exportSettings)
                        }
                    }

                    let done = i + 1
                    let progress = Double(done) / Double(photos.count)

                    await MainActor.run { [weak self] in
                        self?.backgroundTasks.updateProgress(for: batchTask.id, progress: progress)
                        self?.batchExportProgress = (current: done, total: photos.count)
                    }
                }

                await MainActor.run { [weak self] in
                    self?.backgroundTasks.completeTask(batchTask.id)
                    self?.batchExportProgress = nil
                    self?.activeExportBatchId = nil
                }
            }
        }
    }

    // MARK: - Helpers

    private func exportFilename() -> String {
        let base   = selectedPhoto?.url.deletingPathExtension().lastPathComponent ?? "export"
        let suffix = exportSettings.filenameSuffix.isEmpty ? "" : exportSettings.filenameSuffix
        return "\(base)\(suffix).\(exportSettings.format.fileExtension)"
    }

    /// Snapshot the current in-memory edit state without dropping captured EXIF/RAW state.
    private func currentEditState(for photoID: UUID? = nil) -> PhotoEditState {
        let id = photoID ?? selectedPhoto?.id
        var state = id.flatMap { photoEditStates[$0] } ?? PhotoEditState()
        state.colorAdjustments = colorAdjustments
        state.correctionLayers = correctionLayers
        state.selectedLayerID = selectedLayerID
        state.rawCapture = RawCaptureState(
            decodeMode: rawDecodeMode,
            nativeISO: nativeISO ?? state.exifMetadata.cameraInfo.iso,
            isoSource: isoSource ?? state.rawCapture.isoSource,
            cameraInfo: state.exifMetadata.cameraInfo,
            rawMetadata: state.exifMetadata.rawMetadata
        )
        return state
    }

    /// Static, nonisolated so it can be called from any thread / detached task.
    nonisolated static func writeExportImage(
        _ image: CGImage, to url: URL, settings: ExportSettings
    ) {
        // ── 1. Scale ─────────────────────────────────────────────────────────
        var ci = CIImage(cgImage: image)
        let factor = settings.scale.factor(for: CGSize(width: image.width, height: image.height))
        if factor < 0.999, let f = CIFilter(name: "CILanczosScaleTransform") {
            f.setValue(ci,            forKey: kCIInputImageKey)
            f.setValue(Float(factor), forKey: kCIInputScaleKey)
            f.setValue(Float(1.0),    forKey: kCIInputAspectRatioKey)
            if let o = f.outputImage { ci = o }
        }

        // ── 2. Colour space + bit depth ──────────────────────────────────────
        let cs     = settings.colorSpace.cgColorSpace
        let fmt: CIFormat = settings.use16Bit && settings.format.supports16Bit ? .RGBA16 : .RGBA8
        guard var cgOut = ImageProcessor.ciContext.createCGImage(
            ci, from: ci.extent, format: fmt, colorSpace: cs) else { return }

        // ── 3. Strip alpha for PNG/TIFF when not requested ───────────────────
        if settings.format.supportsAlpha && !settings.includeAlpha {
            let bpc = settings.use16Bit ? 16 : 8
            if let ctx = CGContext(
                data: nil, width: cgOut.width, height: cgOut.height,
                bitsPerComponent: bpc, bytesPerRow: 0, space: cs,
                bitmapInfo: CGImageAlphaInfo.none.rawValue |
                            (settings.use16Bit ? CGBitmapInfo.byteOrder16Big.rawValue : 0)
            ) {
                ctx.draw(cgOut, in: CGRect(x: 0, y: 0, width: cgOut.width, height: cgOut.height))
                if let stripped = ctx.makeImage() { cgOut = stripped }
            }
        }

        // ── 4. Write ─────────────────────────────────────────────────────────
        guard let dest = CGImageDestinationCreateWithURL(
            url as CFURL, settings.format.uti, 1, nil) else { return }

        var props: [String: Any] = [
            kCGImagePropertyDPIWidth  as String: settings.dpi,
            kCGImagePropertyDPIHeight as String: settings.dpi
        ]
        if settings.format.supportsQuality {
            props[kCGImageDestinationLossyCompressionQuality as String] = settings.quality
        }
        if settings.embedThumbnail {
            props[kCGImageDestinationEmbedThumbnail as String] = true
        }

        // ── Embed metadata if requested ──────────────────────────────────────
        if settings.preserveMetadata, let metadata = settings.exportMetadata {
            let exifDict = metadata.asExifDict()
            if !exifDict.isEmpty {
                props[kCGImagePropertyExifDictionary as String] = exifDict
            }

            // Add keywords as IPTC if supported by format
            let keywords = metadata.asKeywordArray()
            if !keywords.isEmpty && settings.format != .jpeg {
                props[kCGImagePropertyIPTCDictionary as String] = [
                    kCGImagePropertyIPTCKeywords as String: keywords
                ]
            }
        }

        CGImageDestinationAddImage(dest, cgOut, props as CFDictionary)
        CGImageDestinationFinalize(dest)
    }
}
