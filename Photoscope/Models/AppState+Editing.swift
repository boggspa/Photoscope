//
//  AppState+Editing.swift
//  Photoscope
//

import AppKit
import CoreText
import Foundation
import OSLog
import SwiftUI

extension AppState {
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

    // MARK: - Edit snapshots

    func createEditSnapshot(named rawName: String) {
        let trimmedName = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        let fallbackName = "Snapshot \(editSnapshots.count + 1)"
        let snapshot = EditSnapshot(
            name: trimmedName.isEmpty ? fallbackName : trimmedName,
            colorAdjustments: colorAdjustments,
            correctionLayers: correctionLayers,
            retouchSpots: retouchSpots,
            selectedLayerID: selectedLayerID
        )

        editSnapshots.insert(snapshot, at: 0)
        persistCurrentEditState()
    }

    func applyEditSnapshot(id: UUID) {
        guard let snapshot = editSnapshots.first(where: { $0.id == id }) else { return }

        colorAdjustments = snapshot.colorAdjustments
        correctionLayers = snapshot.correctionLayers
        retouchSpots = snapshot.retouchSpots
        selectedLayerID = snapshot.selectedLayerID
        showMaskOverlay = selectedLayerID != nil
        persistCurrentEditState()
    }

    func deleteEditSnapshot(id: UUID) {
        editSnapshots.removeAll { $0.id == id }
        persistCurrentEditState()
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
        retouchSpots    = clip.retouchSpots
        selectedLayerID  = nil
        showMaskOverlay  = false
    }


}
