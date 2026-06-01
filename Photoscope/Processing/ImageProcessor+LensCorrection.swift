//
//  ImageProcessor+LensCorrection.swift
//  Photoscope
//

import CoreGraphics
import CoreImage
import Foundation

extension ImageProcessor {
    // MARK: - Lens Corrections

    /// Apply lens correction profile (distortion, chromatic aberration, vignetting)
    ///
    /// - Parameters:
    ///   - profile: LensProfile containing correction parameters
    ///   - strength: Multiplier for all corrections (0.0-1.0)
    ///   - image: CIImage to apply corrections to
    /// - Returns: CIImage with lens corrections applied
    nonisolated static func applyLensCorrections(_ profile: LensProfile, strength: Double, to image: CIImage) -> CIImage {
        var result = image
        let s = Float(strength)

        // Apply distortion correction (CILensDistortion)
        if abs(profile.distortion) > 0.001 {
            if let f = CIFilter(name: "CILensDistortion") {
                f.setValue(result, forKey: kCIInputImageKey)
                f.setValue(Float(profile.distortion) * s, forKey: "inputIntensity")
                if let o = f.outputImage { result = o }
            }
        }

        // Apply vignetting correction (CIVignette with inverse logic)
        if profile.vignetteIntensity > 0.001 {
            result = applyLensVignetteCorrection(
                to: result,
                intensity: Float(profile.vignetteIntensity) * s,
                radius: Float(profile.vignetteRadius)
            )
        }

        // Simple lateral chromatic aberration correction.
        // Profile CA values are normalized small corrections, converted to sub-pixel channel shifts.
        if profile.chromaticAberration > 0.001 {
            result = applyLensChromaticAberrationCorrection(
                to: result,
                amount: Float(profile.chromaticAberration) * s
            )
        }

        return result
    }

    nonisolated private static func applyLensVignetteCorrection(to image: CIImage,
                                                    intensity: Float,
                                                    radius: Float) -> CIImage {
        let extent = image.extent
        guard extent.width > 1, extent.height > 1 else { return image }

        let amount = CGFloat(max(0, min(1, intensity)))
        let radiusScale = CGFloat(max(0.5, min(2.0, radius)))
        let center = CIVector(x: extent.midX, y: extent.midY)
        let minDimension = min(extent.width, extent.height)
        let startRadius = minDimension * (0.62 - radiusScale * 0.16)
        let endRadius = max(extent.width, extent.height) * 0.72

        guard let lift = CIFilter(name: "CIColorControls") else { return image }
        lift.setValue(image, forKey: kCIInputImageKey)
        lift.setValue(Float(amount * 0.28), forKey: "inputBrightness")
        lift.setValue(Float(max(0.85, 1.0 - amount * 0.10)), forKey: "inputContrast")
        guard let lifted = lift.outputImage else { return image }

        guard let mask = CIFilter(name: "CIRadialGradient", parameters: [
            "inputCenter": center,
            "inputRadius0": max(1, startRadius),
            "inputRadius1": max(startRadius + 1, endRadius),
            "inputColor0": CIColor(red: 0, green: 0, blue: 0, alpha: 1),
            "inputColor1": CIColor(red: 1, green: 1, blue: 1, alpha: 1)
        ])?.outputImage?.cropped(to: extent) else { return image }

        return CIFilter(name: "CIBlendWithMask", parameters: [
            kCIInputImageKey: lifted,
            kCIInputBackgroundImageKey: image,
            kCIInputMaskImageKey: mask
        ])?.outputImage?.cropped(to: extent) ?? image
    }

    nonisolated private static func applyLensChromaticAberrationCorrection(to image: CIImage,
                                                               amount: Float) -> CIImage {
        let extent = image.extent
        let shift = CGFloat(max(0, min(0.5, amount)) * 2.0)
        guard shift > 0.001 else { return image }

        func channel(r: CGFloat, g: CGFloat, b: CGFloat) -> CIImage? {
            CIFilter(name: "CIColorMatrix", parameters: [
                kCIInputImageKey: image,
                "inputRVector": CIVector(x: r, y: 0, z: 0, w: 0),
                "inputGVector": CIVector(x: 0, y: g, z: 0, w: 0),
                "inputBVector": CIVector(x: 0, y: 0, z: b, w: 0),
                "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 1)
            ])?.outputImage
        }

        guard let rCh = channel(r: 1, g: 0, b: 0),
              let gCh = channel(r: 0, g: 1, b: 0),
              let bCh = channel(r: 0, g: 0, b: 1) else { return image }

        let rShift = rCh.transformed(by: CGAffineTransform(translationX: -shift, y: 0)).cropped(to: extent)
        let bShift = bCh.transformed(by: CGAffineTransform(translationX: shift, y: 0)).cropped(to: extent)
        let rg = CIFilter(name: "CIAdditionCompositing", parameters: [
            kCIInputImageKey: rShift,
            kCIInputBackgroundImageKey: gCh
        ])?.outputImage ?? image

        return CIFilter(name: "CIAdditionCompositing", parameters: [
            kCIInputImageKey: bShift,
            kCIInputBackgroundImageKey: rg
        ])?.outputImage?.cropped(to: extent) ?? image
    }


}
