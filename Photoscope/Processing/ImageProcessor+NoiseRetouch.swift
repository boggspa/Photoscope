//
//  ImageProcessor+NoiseRetouch.swift
//  Photoscope
//

import CoreGraphics
import CoreImage
import Foundation

extension ImageProcessor {
    nonisolated static func applyNoiseReduction(to img: CIImage,
                                            luma: Float,
                                            chroma: Float,
                                            iso: Int,
                                            nativeISO: Int?) -> CIImage {
        var result = img
        let isoNoiseMultiplier = calculateISONoiseMultiplier(iso, nativeISO: nativeISO)

        if chroma > 0.001 {
            let chromaLevel = chroma * 0.075 * isoNoiseMultiplier
            let denoised = applyCoreImageNoiseReduction(to: result, noiseLevel: chromaLevel, sharpness: 0.08)
            let colorOnly = CIFilter(name: "CIColorBlendMode", parameters: [
                kCIInputImageKey: denoised,
                kCIInputBackgroundImageKey: result
            ])?.outputImage?.cropped(to: result.extent) ?? denoised.cropped(to: result.extent)
            result = blendImages(from: result, to: colorOnly, amount: chroma)
        }

        if luma > 0.001 {
            let lumaLevel = luma * 0.05 * isoNoiseMultiplier
            let detailSharpness = max(0.12, 0.52 - luma * 0.32)
            result = applyCoreImageNoiseReduction(to: result, noiseLevel: lumaLevel, sharpness: detailSharpness)
        }

        return result.cropped(to: img.extent)
    }

    nonisolated private static func applyCoreImageNoiseReduction(to img: CIImage,
                                                     noiseLevel: Float,
                                                     sharpness: Float) -> CIImage {
        guard let f = CIFilter(name: "CINoiseReduction") else { return img }
        f.setValue(img, forKey: kCIInputImageKey)
        f.setValue(noiseLevel, forKey: "inputNoiseLevel")
        f.setValue(sharpness, forKey: "inputSharpness")
        return f.outputImage?.cropped(to: img.extent) ?? img
    }

    nonisolated private static func blendImages(from original: CIImage, to adjusted: CIImage, amount: Float) -> CIImage {
        let a = CGFloat(max(0, min(1, amount)))
        guard a > 0.001 else { return original }
        guard a < 0.999 else { return adjusted.cropped(to: original.extent) }

        let mask = CIImage(color: CIColor(red: a, green: a, blue: a, alpha: 1))
            .cropped(to: original.extent)

        return CIFilter(name: "CIBlendWithMask", parameters: [
            kCIInputImageKey: adjusted,
            kCIInputBackgroundImageKey: original,
            kCIInputMaskImageKey: mask
        ])?.outputImage?.cropped(to: original.extent) ?? adjusted.cropped(to: original.extent)
    }

    /// Applies circular retouch spots in image space after base/layer compositing.
    /// This is deterministic: clone copies pixels from a normalized source offset;
    /// heal uses a lightweight color-blend approximation to preserve destination luminosity.
    nonisolated static func applyRetouchSpots(_ spots: [RetouchSpot], to image: CIImage) -> CIImage {
        guard !spots.isEmpty else { return image }
        var result = image
        let extent = image.extent
        let minDimension = min(extent.width, extent.height)
        guard minDimension > 1, extent.width > 1, extent.height > 1 else { return image }

        for spot in spots {
            let opacity = CGFloat(max(0, min(1, spot.opacity)))
            let radius = CGFloat(max(0, spot.radius)) * minDimension
            guard opacity > 0.001, radius > 0.5 else { continue }

            let destX = extent.minX + CGFloat(max(0, min(1, spot.destination.x))) * extent.width
            let destY = extent.minY + CGFloat(max(0, min(1, spot.destination.y))) * extent.height
            let destination = CGPoint(x: destX, y: destY)

            var source = CGPoint(
                x: destination.x + CGFloat(spot.sourceOffset.dx) * extent.width,
                y: destination.y + CGFloat(spot.sourceOffset.dy) * extent.height
            )
            source.x = max(extent.minX, min(extent.maxX, source.x))
            source.y = max(extent.minY, min(extent.maxY, source.y))

            let translatedSource = result
                .transformed(by: CGAffineTransform(
                    translationX: destination.x - source.x,
                    y: destination.y - source.y
                ))
                .cropped(to: extent)

            let patch: CIImage
            switch spot.mode {
            case .clone:
                patch = translatedSource
            case .heal:
                patch = CIFilter(name: "CIColorBlendMode", parameters: [
                    kCIInputImageKey: translatedSource,
                    kCIInputBackgroundImageKey: result
                ])?.outputImage?.cropped(to: extent) ?? translatedSource
            }

            let feather = CGFloat(max(0, min(1, spot.feather)))
            let innerRadius = max(0, radius * (1 - feather))
            let mask = retouchMask(
                extent: extent,
                center: destination,
                innerRadius: innerRadius,
                outerRadius: radius,
                opacity: opacity
            )

            result = CIFilter(name: "CIBlendWithMask", parameters: [
                kCIInputImageKey: patch,
                kCIInputBackgroundImageKey: result,
                kCIInputMaskImageKey: mask
            ])?.outputImage?.cropped(to: extent) ?? result
        }

        return result.cropped(to: extent)
    }

    nonisolated private static func retouchMask(extent: CGRect,
                                    center: CGPoint,
                                    innerRadius: CGFloat,
                                    outerRadius: CGFloat,
                                    opacity: CGFloat) -> CIImage {
        let gradient = CIFilter(name: "CIRadialGradient", parameters: [
            "inputCenter": CIVector(x: center.x, y: center.y),
            "inputRadius0": innerRadius,
            "inputRadius1": max(innerRadius + 0.5, outerRadius),
            "inputColor0": CIColor(red: opacity, green: opacity, blue: opacity, alpha: 1),
            "inputColor1": CIColor(red: 0, green: 0, blue: 0, alpha: 1)
        ])?.outputImage

        return gradient?.cropped(to: extent)
            ?? CIImage(color: CIColor(red: opacity, green: opacity, blue: opacity, alpha: 1)).cropped(to: extent)
    }


    // MARK: - ISO-Aware Noise Reduction

    /// Calculate noise reduction multiplier based on ISO level.
    /// Higher ISO values produce more visible noise, requiring stronger denoise.
    /// - Low ISO (100-400): multiplier 1.0× (minimal denoise, preserve detail)
    /// - Mid ISO (400-3200): multiplier scales 1.0× → 2.0× (balanced)
    /// - High ISO (3200+): multiplier 2.0× → 4.0× (aggressive denoise)
    nonisolated private static func calculateISONoiseMultiplier(_ selectedISO: Int, nativeISO: Int?) -> Float {
        // Default multiplier if we can't determine actual ISO
        guard selectedISO > 0 else { return 1.0 }

        // Determine effective ISO: if nativeISO is provided, use selectedISO; otherwise use selectedISO as-is
        // nativeISO is the camera's base ISO; typically 100-400 depending on sensor
        let effectiveISO = selectedISO

        switch effectiveISO {
        case 0..<400:
            // Low ISO: minimal noise, preserve all detail
            return 1.0
        case 400..<1600:
            // Moderate ISO: gentle denoise
            return 1.2
        case 1600..<3200:
            // Mid-high ISO: balanced denoise
            return 1.5
        case 3200..<6400:
            // High ISO: more aggressive denoise
            return 2.0
        case 6400..<12800:
            // Very high ISO: strong denoise
            return 2.5
        default:
            // Extreme ISO: maximum denoise (up to 4x)
            return min(4.0, 1.0 + log2(Float(effectiveISO) / 3200.0))
        }
    }
}
