//
//  AppState+ImageProcessing.swift
//  Photoscope
//

import AppKit
import CoreText
import Foundation
import OSLog
import SwiftUI

extension AppState {
    // MARK: - Image loading & processing

    func loadSelectedImage() {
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
        retouchSpots    = state.retouchSpots
        selectedLayerID  = state.selectedLayerID
        editSnapshots    = state.snapshots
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
        let spots     = retouchSpots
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

            let composedCI: CIImage?
            if layers.isEmpty {
                composedCI = baseCI
            } else {
                composedCI = LayerCompositor.composite(source: source, base: baseCI, layers: layers)
                    .map { CIImage(cgImage: $0) }
            }
            let retouchedCI = composedCI.map { ImageProcessor.applyRetouchSpots(spots, to: $0) }
            let result = retouchedCI.flatMap { ImageProcessor.ciContext.createCGImage($0, from: $0.extent) }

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

            let fusionAnalysis = fusion

            await MainActor.run { [weak self] in
                guard let self, !Task.isCancelled else { return }
                self.transformedImage = transformedImg
                self.processedImage = result
                self.exposureAnalysis = exposure
                self.exposureFusionAnalysis = fusionAnalysis
                self.imageVersion  += 1
                self.isProcessing   = false
            }
        }
    }


}
