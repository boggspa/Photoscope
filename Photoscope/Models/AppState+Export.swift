//
//  AppState+Export.swift
//  Photoscope
//

import AppKit
import CoreText
import Foundation
import OSLog
import SwiftUI

extension AppState {
    // MARK: - Export (single)

    func exportCurrentImage() {
        guard let image = processedImage else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes  = [exportSettings.format.utType]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = exportFilename(for: selectedPhoto?.url)
        if let dest = exportSettings.destination { panel.directoryURL = dest }

        // Prepare metadata to embed if enabled
        var settings = exportSettings
        if settings.preserveMetadata {
            settings.exportMetadata = currentEditState().exifMetadata
        }

        panel.begin { [weak self] response in
            guard let self else { return }
            guard response == .OK, let url = panel.url else { return }
            Task.detached { [weak self] in
                do {
                    try AppState.writeExportImage(image, to: url, settings: settings)
                } catch {
                    let message = "Photoscope could not write \(url.lastPathComponent): \(error.localizedDescription)"
                    await MainActor.run { [weak self] in
                        self?.showError("Export failed", message: message)
                    }
                }
            }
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

            Task.detached(priority: .userInitiated) { [weak self] in
                var exportFailures: [String] = []

                for (i, photo) in photos.enumerated() {
                    let appState = self
                    let shouldContinue = await MainActor.run { appState?.activeExportBatchId == batchId }
                    guard shouldContinue else { break }  // Cancel if new export started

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
                            let filename = settings.resolvedFilename(
                                for: ExportFilenameContext(
                                    sourceURL: photo.url,
                                    index: i + 1,
                                    total: photos.count,
                                    format: settings.format,
                                    suffix: settings.filenameSuffix
                                )
                            )

                            // Prepare export settings with metadata if enabled
                            var exportSettings = settings
                            if exportSettings.preserveMetadata {
                                exportSettings.exportMetadata = state.exifMetadata
                            }

                            do {
                                try AppState.writeExportImage(img, to: folder.appendingPathComponent(filename),
                                                              settings: exportSettings)
                            } catch {
                                exportFailures.append("\(filename): \(error.localizedDescription)")
                            }
                        } else {
                            exportFailures.append("\(photo.url.lastPathComponent): could not render processed image")
                        }
                    } else {
                        exportFailures.append("\(photo.url.lastPathComponent): could not load source image")
                    }

                    let done = i + 1
                    let progress = Double(done) / Double(photos.count)

                    await MainActor.run { [weak self] in
                        self?.backgroundTasks.updateProgress(for: batchTask.id, progress: progress)
                    }
                }

                let completedFailures = exportFailures

                await MainActor.run { [weak self] in
                    self?.backgroundTasks.completeTask(batchTask.id)
                    self?.activeExportBatchId = nil
                    if !completedFailures.isEmpty {
                        let firstFailure = completedFailures.first ?? "Unknown export failure"
                        let remaining = completedFailures.count - 1
                        let suffix = remaining > 0 ? " (\(remaining) more)" : ""
                        self?.showError("Batch export incomplete", message: "\(firstFailure)\(suffix)")
                    }
                }
            }
        }
    }

    // MARK: - Helpers

    private func exportFilename(for sourceURL: URL?) -> String {
        exportSettings.resolvedFilename(
            for: ExportFilenameContext(
                sourceURL: sourceURL,
                format: exportSettings.format,
                suffix: exportSettings.filenameSuffix
            )
        )
    }

    /// Snapshot the current in-memory edit state without dropping captured EXIF/RAW state.
    func currentEditState(for photoID: UUID? = nil) -> PhotoEditState {
        let id = photoID ?? selectedPhoto?.id
        var state = id.flatMap { photoEditStates[$0] } ?? PhotoEditState()
        state.colorAdjustments = colorAdjustments
        state.correctionLayers = correctionLayers
        state.retouchSpots = retouchSpots
        state.selectedLayerID = selectedLayerID
        state.snapshots = editSnapshots
        state.rawCapture = RawCaptureState(
            decodeMode: rawDecodeMode,
            nativeISO: nativeISO ?? state.exifMetadata.cameraInfo.iso,
            isoSource: isoSource ?? state.rawCapture.isoSource,
            cameraInfo: state.exifMetadata.cameraInfo,
            rawMetadata: state.exifMetadata.rawMetadata
        )
        return state
    }

    func persistCurrentEditState() {
        guard let id = selectedPhoto?.id else { return }
        photoEditStates[id] = currentEditState(for: id)
    }

    enum ExportWriteError: LocalizedError {
        case couldNotRenderImage
        case couldNotCreateDestination
        case destinationFinalizeFailed

        var errorDescription: String? {
            switch self {
            case .couldNotRenderImage:
                return "The image could not be rendered for the selected export settings."
            case .couldNotCreateDestination:
                return "The destination file could not be created."
            case .destinationFinalizeFailed:
                return "The image writer could not finalize the file."
            }
        }
    }

    /// Static, nonisolated so it can be called from any thread / detached task.
    nonisolated static func writeExportImage(
        _ image: CGImage, to url: URL, settings: ExportSettings
    ) throws {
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
            ci, from: ci.extent, format: fmt, colorSpace: cs) else { throw ExportWriteError.couldNotRenderImage }

        // ── 3. Optional text watermark ───────────────────────────────────────
        if let watermarked = renderTextWatermark(on: cgOut, settings: settings, colorSpace: cs) {
            cgOut = watermarked
        }

        // ── 4. Strip alpha for PNG/TIFF when not requested ───────────────────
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

        // ── 5. Write ─────────────────────────────────────────────────────────
        guard let dest = CGImageDestinationCreateWithURL(
            url as CFURL, settings.format.uti, 1, nil) else { throw ExportWriteError.couldNotCreateDestination }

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
        guard CGImageDestinationFinalize(dest) else { throw ExportWriteError.destinationFinalizeFailed }
    }

    nonisolated private static func renderTextWatermark(
        on image: CGImage,
        settings: ExportSettings,
        colorSpace: CGColorSpace
    ) -> CGImage? {
        let watermark = settings.textWatermark
        guard watermark.isEnabled else { return nil }

        let width = image.width
        let height = image.height
        let bpc = settings.use16Bit && settings.format.supports16Bit ? 16 : 8
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue |
            (bpc == 16 ? CGBitmapInfo.byteOrder16Big.rawValue : 0)

        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: bpc,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else { return nil }

        let imageRect = CGRect(x: 0, y: 0, width: width, height: height)
        context.draw(image, in: imageRect)

        let fontSize = max(1, watermark.fontSize)
        let inset = max(0, watermark.inset)
        let opacity = min(max(watermark.opacity, 0), 1)
        let text = watermark.text.trimmingCharacters(in: .whitespacesAndNewlines) as CFString
        let font = CTFontCreateWithName("HelveticaNeue-Semibold" as CFString, fontSize, nil)
        let textColor = CGColor(colorSpace: colorSpace, components: [1, 1, 1, opacity])
            ?? CGColor(gray: 1, alpha: opacity)
        let shadowColor = CGColor(colorSpace: colorSpace, components: [0, 0, 0, opacity * 0.45])
            ?? CGColor(gray: 0, alpha: opacity * 0.45)
        let attributes: [CFString: Any] = [
            kCTFontAttributeName: font,
            kCTForegroundColorAttributeName: textColor
        ]
        let shadowAttributes: [CFString: Any] = [
            kCTFontAttributeName: font,
            kCTForegroundColorAttributeName: shadowColor
        ]
        let attributedText = CFAttributedStringCreate(nil, text, attributes as CFDictionary)!
        let shadowText = CFAttributedStringCreate(nil, text, shadowAttributes as CFDictionary)!
        let line = CTLineCreateWithAttributedString(attributedText)
        let shadowLine = CTLineCreateWithAttributedString(shadowText)
        var ascent: CGFloat = 0
        var descent: CGFloat = 0
        var leading: CGFloat = 0
        let textWidth = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, &leading))
        let textHeight = ascent + descent
        let origin: CGPoint

        switch watermark.placement {
        case .topLeft:
            origin = CGPoint(x: inset, y: CGFloat(height) - inset - ascent)
        case .topRight:
            origin = CGPoint(x: CGFloat(width) - textWidth - inset, y: CGFloat(height) - inset - ascent)
        case .bottomLeft:
            origin = CGPoint(x: inset, y: inset + descent)
        case .bottomRight:
            origin = CGPoint(x: CGFloat(width) - textWidth - inset, y: inset + descent)
        case .center:
            origin = CGPoint(x: (CGFloat(width) - textWidth) / 2, y: (CGFloat(height) - textHeight) / 2 + descent)
        }

        context.textMatrix = .identity
        context.textPosition = CGPoint(x: origin.x + 1, y: origin.y - 1)
        CTLineDraw(shadowLine, context)
        context.textPosition = origin
        CTLineDraw(line, context)

        return context.makeImage()
    }
}
