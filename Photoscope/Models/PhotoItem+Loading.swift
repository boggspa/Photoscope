//
//  PhotoItem+Loading.swift
//  Photoscope
//

import AppKit
import CoreGraphics
import CoreImage
import Foundation
import ImageIO

extension PhotoItem {
    /// Load the full resolution image as a CIImage (preferred for RAW processing).
    ///
    /// For RAW files, this uses CIRAWFilter to get extended dynamic range (EDR) data
    /// in linear space, which is essential for proper highlight recovery and ISO adjustments.
    nonisolated func loadFullResolutionCIImage() -> CIImage? {
        return loadFullResolutionCIImageWithMode().image
    }

    /// Load the full resolution image as a CIImage and report decode mode.
    nonisolated func loadFullResolutionCIImageWithDecodeMode() -> (image: CIImage?, decodeMode: RawDecodeMode) {
        loadFullResolutionCIImageWithMode()
    }

    /// Load the full resolution image as a CIImage and report decode mode.
    nonisolated func loadFullResolutionCIImageWithMode() -> (image: CIImage?, decodeMode: RawDecodeMode) {
        if isRAW {
            // CIRAWFilter is the modern way to handle RAW files on macOS.
            // It provides access to the raw sensor data with full dynamic range.
            let options: [CIRAWFilterOption: Any] = [
                .ignoreImageOrientation: true
            ]

            if let filter = CIRAWFilter(imageURL: url, options: options) {
                // Return the linear output image for high-fidelity processing
                return (filter.outputImage, .rawFilter)
            }

            // Fallback to raw-capable CGImageSource decode before preview fallback.
            let rawDecode = loadFullResolutionRawCGImageWithMode()
            if let rawCG = rawDecode.image {
                return (CIImage(cgImage: rawCG), rawDecode.decodeMode)
            }
        }

        // Fallback for non-RAW or if CIRAWFilter fails: load via CGImage
        let fallback = loadFullResolutionWithMode()
        return (fallback.image.flatMap { CIImage(cgImage: $0) }, fallback.decodeMode)
    }

    /// Load the full resolution image (on-demand)
    nonisolated func loadFullResolution() -> CGImage? {
        return loadFullResolutionWithMode().image
    }

    /// Load the full resolution image (on-demand) and report decode mode.
    nonisolated func loadFullResolutionWithMode() -> (image: CGImage?, decodeMode: RawDecodeMode) {
        if isRAW {
            let rawDecode = loadFullResolutionRawCGImageWithMode()
            if let _ = rawDecode.image {
                return rawDecode
            }
        }

        return loadStandardImageWithMode(isRawCandidate: isRAW)
    }

    nonisolated private func loadStandardImageWithMode(isRawCandidate: Bool) -> (image: CGImage?, decodeMode: RawDecodeMode) {
        // CGImageSource handles most RAW formats natively on macOS
        // We ensure float support is enabled to preserve as much range as possible

        let opts: [CFString: Any] = [
            kCGImageSourceShouldCache: false,
            kCGImageSourceShouldAllowFloat: true
        ]

        if let src = CGImageSourceCreateWithURL(url as CFURL, opts as CFDictionary),
           let img = CGImageSourceCreateImageAtIndex(src, 0, opts as CFDictionary) {
            return (img, isRawCandidate ? .embeddedPreview : .nonRaw)
        }

        // Fallback: exiftool for unsupported RAW formats (e.g. some Panasonic RW2 variations
        // on older macOS versions). Note that this extracted preview is usually a JPEG
        // and will NOT support high-quality highlight recovery.
        if isRawCandidate, let preview = ExifToolBridge.extractPreview(from: url) {
            return (preview, .embeddedPreview)
        }

        return (nil, isRawCandidate ? .failed : .failed)
    }

    /// Load raw-capable CGImage decode and report mode.
    nonisolated private func loadFullResolutionRawCGImageWithMode() -> (image: CGImage?, decodeMode: RawDecodeMode) {
        let rawOptions: [CFString: Any] = [
            kCGImageSourceShouldCache: false,
            kCGImageSourceShouldAllowFloat: true,
            kCGImageSourceTypeIdentifierHint: "public.camera-raw-image" as CFString
        ]

        guard let src = CGImageSourceCreateWithURL(url as CFURL, rawOptions as CFDictionary),
              let img = CGImageSourceCreateImageAtIndex(src, 0, rawOptions as CFDictionary)
        else {
            if let preview = ExifToolBridge.extractPreview(from: url) {
                return (preview, .embeddedPreview)
            }
            return (nil, .failed)
        }

        return (img, .rawCGImage)
    }

    func loadImage() -> CGImage? {
        loadFullResolution()
    }


}
