//
//  ImageProcessor+FX.swift
//  Photoscope
//

import CoreGraphics
import CoreImage
import Foundation

extension ImageProcessor {
    // MARK: - FX pipeline

    nonisolated static func applyFX(_ fx: FXSettings, to input: CIImage) -> CIImage {
        var img = input

        // Gaussian blur (applied before sharpening so both can coexist)
        if fx.blurRadius > 0.1 {
            if let f = CIFilter(name: "CIGaussianBlur") {
                f.setValue(img,                     forKey: kCIInputImageKey)
                f.setValue(Float(fx.blurRadius),    forKey: "inputRadius")
                // Blur expands extent; crop back to original
                if let o = f.outputImage { img = o.cropped(to: input.extent) }
            }
        }

        // Unsharp mask
        if fx.sharpenAmount > 0.001 {
            if let f = CIFilter(name: "CIUnsharpMask") {
                f.setValue(img,                      forKey: kCIInputImageKey)
                f.setValue(Float(fx.sharpenAmount),  forKey: "inputIntensity")
                f.setValue(Float(2.5),               forKey: "inputRadius")
                if let o = f.outputImage { img = o }
            }
        }

        // Bloom / glow
        if fx.bloomIntensity > 0.001 {
            if let f = CIFilter(name: "CIBloom") {
                f.setValue(img,                       forKey: kCIInputImageKey)
                f.setValue(Float(fx.bloomIntensity),  forKey: "inputIntensity")
                f.setValue(Float(fx.bloomRadius),     forKey: "inputRadius")
                if let o = f.outputImage { img = o }
            }
        }

        // FILM EMULATION CONTROLS (applied before grain)

        if fx.filmColorProfile != .neutral && fx.profileIntensity > 0.001 {
            img = applyFilmColorProfile(fx.filmColorProfile, intensity: Float(fx.profileIntensity), to: img)
        }

        if fx.filmTonePreset != .neutral {
            img = applyFilmTonePreset(fx.filmTonePreset, to: img)
        }

        // Film Fade - lifts blacks for dreamy look
        if abs(fx.filmFade) > 0.001 {
            if let f = CIFilter(name: "CIColorControls") {
                f.setValue(img,                       forKey: kCIInputImageKey)
                f.setValue(Float(fx.filmFade) * 0.18, forKey: "inputBrightness")
                f.setValue(max(0.0, 1.0 - Float(fx.filmFade) * 0.18), forKey: "inputContrast")
                if let o = f.outputImage { img = o }
            }
        }

        // Film Contrast - crushed blacks (positive) or lifted shadows (negative)
        if abs(fx.filmContrast) > 0.001 {
            if let f = CIFilter(name: "CIColorControls") {
                f.setValue(img,                       forKey: kCIInputImageKey)
                f.setValue(max(0.0, 1.0 + Float(fx.filmContrast) * 0.55), forKey: "inputContrast")
                if let o = f.outputImage { img = o }
            }
        }

        // Film Warmth - color temperature shift (yellow/magenta vs cyan/blue)
        if abs(fx.filmWarmth) > 0.001 {
            if let f = CIFilter(name: "CIColorMatrix") {
                f.setValue(img,                       forKey: kCIInputImageKey)

                // Warm = shift towards yellow/magenta (increase red+green, decrease blue)
                // Cool = shift towards cyan/blue (decrease red, increase green+blue)
                let warmAmount = CGFloat(fx.filmWarmth)

                let rVector = CIVector(x: 1 + warmAmount * 0.1, y: 0, z: 0, w: 0)
                let gVector = CIVector(x: 0, y: 1 + warmAmount * 0.05, z: 0, w: 0)
                let bVector = CIVector(x: 0, y: 0, z: 1 - warmAmount * 0.15, w: 0)
                let aVector = CIVector(x: 0, y: 0, z: 0, w: 1)

                f.setValue(rVector, forKey: "inputRVector")
                f.setValue(gVector, forKey: "inputGVector")
                f.setValue(bVector, forKey: "inputBVector")
                f.setValue(aVector, forKey: "inputAVector")

                if let o = f.outputImage { img = o }
            }
        }

        // Film Tint - green to magenta bias.
        if abs(fx.filmTint) > 0.001 {
            img = applyFilmTint(to: img, amount: Float(fx.filmTint))
        }

        // Film Saturation - overall color intensity
        if abs(fx.filmSaturation) > 0.001 {
            if let f = CIFilter(name: "CIColorControls") {
                f.setValue(img,                       forKey: kCIInputImageKey)
                f.setValue(max(0.0, 1.0 + Float(fx.filmSaturation) * 0.65), forKey: "inputSaturation")
                if let o = f.outputImage { img = o }
            }
        }

        if abs(fx.splitToneShadows) > 0.001 || abs(fx.splitToneHighlights) > 0.001 {
            img = applySplitTone(
                to: img,
                shadows: Float(fx.splitToneShadows),
                highlights: Float(fx.splitToneHighlights)
            )
        }

        if fx.filmHalation > 0.001 {
            img = applyHalation(
                to: img,
                amount: Float(fx.filmHalation),
                radius: Float(fx.filmHalationRadius),
                warmth: Float(fx.filmHalationWarmth)
            )
        }

        // Film grain
        if fx.grainAmount > 0.001 {
            img = applyGrain(
                to: img,
                amount: Float(fx.grainAmount),
                size: Float(fx.grainSize),
                chroma: Float(fx.grainChroma)
            )
        }

        // Chromatic aberration
        if fx.chromaticAberration > 0.1 {
            img = applyChromaticAberration(to: img, amount: Float(fx.chromaticAberration))
        }

        return img
    }

    nonisolated private static func applyFilmColorProfile(_ profile: FilmColorProfile, intensity: Float, to img: CIImage) -> CIImage {
        let i = CGFloat(max(0, min(1, intensity)))
        let values: (r: CGFloat, g: CGFloat, b: CGFloat, biasR: CGFloat, biasG: CGFloat, biasB: CGFloat) = {
            switch profile {
            case .neutral:
                return (1, 1, 1, 0, 0, 0)
            case .kodakPortra:
                return (1.04, 0.99, 0.96, 0.010, 0.000, 0.006)
            case .fujiVelvia:
                return (1.02, 1.06, 1.08, -0.004, 0.002, 0.010)
            case .kodakGold:
                return (1.07, 1.03, 0.92, 0.018, 0.006, -0.004)
            case .blackAndWhiteTriX, .ilfordHP5:
                return (0.95, 0.95, 0.95, 0, 0, 0)
            case .kodakEktar:
                return (1.08, 1.01, 0.97, 0.010, -0.002, 0.002)
            case .fujiProvia:
                return (0.99, 1.02, 1.04, -0.002, 0.002, 0.004)
            case .cinestill800T:
                return (1.08, 0.98, 1.10, 0.006, -0.004, 0.012)
            case .agfaVista:
                return (1.07, 1.05, 0.94, 0.010, 0.006, -0.002)
            case .polaroid600:
                return (1.05, 0.96, 1.04, 0.020, 0.010, 0.018)
            }
        }()

        guard let f = CIFilter(name: "CIColorMatrix") else { return img }
        f.setValue(img, forKey: kCIInputImageKey)
        f.setValue(CIVector(x: 1 + (values.r - 1) * i, y: 0, z: 0, w: 0), forKey: "inputRVector")
        f.setValue(CIVector(x: 0, y: 1 + (values.g - 1) * i, z: 0, w: 0), forKey: "inputGVector")
        f.setValue(CIVector(x: 0, y: 0, z: 1 + (values.b - 1) * i, w: 0), forKey: "inputBVector")
        f.setValue(CIVector(x: 0, y: 0, z: 0, w: 1), forKey: "inputAVector")
        f.setValue(CIVector(x: values.biasR * i, y: values.biasG * i, z: values.biasB * i, w: 0), forKey: "inputBiasVector")
        return f.outputImage ?? img
    }

    nonisolated private static func applyFilmTonePreset(_ preset: TonePreset, to img: CIImage) -> CIImage {
        let points: [CIVector] = {
            switch preset {
            case .neutral:
                return [CIVector(x: 0, y: 0), CIVector(x: 0.25, y: 0.25), CIVector(x: 0.5, y: 0.5), CIVector(x: 0.75, y: 0.75), CIVector(x: 1, y: 1)]
            case .portraLift:
                return [CIVector(x: 0, y: 0.045), CIVector(x: 0.25, y: 0.29), CIVector(x: 0.5, y: 0.52), CIVector(x: 0.75, y: 0.77), CIVector(x: 1, y: 0.98)]
            case .velviaCrush:
                return [CIVector(x: 0, y: 0.0), CIVector(x: 0.25, y: 0.18), CIVector(x: 0.5, y: 0.50), CIVector(x: 0.75, y: 0.84), CIVector(x: 1, y: 1.0)]
            case .goldFlat:
                return [CIVector(x: 0, y: 0.065), CIVector(x: 0.25, y: 0.29), CIVector(x: 0.5, y: 0.50), CIVector(x: 0.75, y: 0.72), CIVector(x: 1, y: 0.94)]
            case .ektarPunch:
                return [CIVector(x: 0, y: 0.0), CIVector(x: 0.25, y: 0.20), CIVector(x: 0.5, y: 0.51), CIVector(x: 0.75, y: 0.82), CIVector(x: 1, y: 1.0)]
            case .proviaVivid:
                return [CIVector(x: 0, y: 0.015), CIVector(x: 0.25, y: 0.24), CIVector(x: 0.5, y: 0.52), CIVector(x: 0.75, y: 0.79), CIVector(x: 1, y: 1.0)]
            case .hp5Linear:
                return [CIVector(x: 0, y: 0.025), CIVector(x: 0.25, y: 0.25), CIVector(x: 0.5, y: 0.50), CIVector(x: 0.75, y: 0.74), CIVector(x: 1, y: 0.96)]
            case .cinestillGlow:
                return [CIVector(x: 0, y: 0.055), CIVector(x: 0.25, y: 0.27), CIVector(x: 0.5, y: 0.50), CIVector(x: 0.75, y: 0.73), CIVector(x: 1, y: 0.95)]
            case .fadedVintage:
                return [CIVector(x: 0, y: 0.12), CIVector(x: 0.25, y: 0.31), CIVector(x: 0.5, y: 0.49), CIVector(x: 0.75, y: 0.68), CIVector(x: 1, y: 0.88)]
            }
        }()

        guard let f = CIFilter(name: "CIToneCurve") else { return img }
        f.setValue(img, forKey: kCIInputImageKey)
        for (index, point) in points.enumerated() {
            f.setValue(point, forKey: "inputPoint\(index)")
        }
        return f.outputImage ?? img
    }

    nonisolated private static func applyFilmTint(to img: CIImage, amount: Float) -> CIImage {
        let tint = CGFloat(max(-1, min(1, amount)))
        guard let f = CIFilter(name: "CIColorMatrix") else { return img }
        f.setValue(img, forKey: kCIInputImageKey)
        f.setValue(CIVector(x: 1 + abs(tint) * 0.035, y: 0, z: 0, w: 0), forKey: "inputRVector")
        f.setValue(CIVector(x: 0, y: 1 - tint * 0.08, z: 0, w: 0), forKey: "inputGVector")
        f.setValue(CIVector(x: 0, y: 0, z: 1 + tint * 0.04, w: 0), forKey: "inputBVector")
        f.setValue(CIVector(x: 0, y: 0, z: 0, w: 1), forKey: "inputAVector")
        f.setValue(CIVector(x: tint * 0.010, y: -tint * 0.006, z: tint * 0.008, w: 0), forKey: "inputBiasVector")
        return f.outputImage ?? img
    }

    nonisolated private static func applySplitTone(to img: CIImage, shadows: Float, highlights: Float) -> CIImage {
        let n = 16
        let step = 1.0 / Float(n - 1)
        var floats = [Float](repeating: 0, count: n * n * n * 4)

        func toned(_ value: Float, lumaWeight: Float, isHighlight: Bool) -> Float {
            let strength = isHighlight ? highlights : shadows
            return value + strength * lumaWeight
        }

        for b in 0..<n {
            for g in 0..<n {
                for r in 0..<n {
                    let rf = Float(r) * step
                    let gf = Float(g) * step
                    let bf = Float(b) * step
                    let luma = 0.2126 * rf + 0.7152 * gf + 0.0722 * bf
                    let shadowW = max(0, min(1, (0.55 - luma) / 0.55)) * 0.08
                    let highW = max(0, min(1, (luma - 0.45) / 0.55)) * 0.08

                    var nr = rf + toned(0, lumaWeight: shadowW, isHighlight: false) + toned(0, lumaWeight: highW, isHighlight: true)
                    var ng = gf + shadows * shadowW * 0.45 + highlights * highW * 0.45
                    var nb = bf - shadows * shadowW * 0.85 - highlights * highW * 0.85
                    nr = max(0, min(1, nr))
                    ng = max(0, min(1, ng))
                    nb = max(0, min(1, nb))

                    let idx = (b * n * n + g * n + r) * 4
                    floats[idx] = nr
                    floats[idx + 1] = ng
                    floats[idx + 2] = nb
                    floats[idx + 3] = 1
                }
            }
        }

        guard let f = CIFilter(name: "CIColorCubeWithColorSpace"),
              let cs = CGColorSpace(name: CGColorSpace.sRGB) else { return img }
        f.setValue(img, forKey: kCIInputImageKey)
        f.setValue(n, forKey: "inputCubeDimension")
        f.setValue(floats.withUnsafeBytes { Data($0) }, forKey: "inputCubeData")
        f.setValue(cs, forKey: "inputColorSpace")
        return f.outputImage ?? img
    }

    nonisolated private static func applyHalation(to img: CIImage, amount: Float, radius: Float, warmth: Float) -> CIImage {
        guard let bloom = CIFilter(name: "CIBloom") else { return img }
        bloom.setValue(img, forKey: kCIInputImageKey)
        bloom.setValue(max(0, amount) * 0.85, forKey: "inputIntensity")
        bloom.setValue(max(1, radius), forKey: "inputRadius")
        guard var glow = bloom.outputImage else { return img }

        let bias = CGFloat(max(-1, min(1, warmth))) * CGFloat(amount)
        if abs(bias) > 0.001, let matrix = CIFilter(name: "CIColorMatrix") {
            matrix.setValue(glow, forKey: kCIInputImageKey)
            matrix.setValue(CIVector(x: 1 + bias * 0.10, y: 0, z: 0, w: 0), forKey: "inputRVector")
            matrix.setValue(CIVector(x: 0, y: 1 + bias * 0.025, z: 0, w: 0), forKey: "inputGVector")
            matrix.setValue(CIVector(x: 0, y: 0, z: 1 - bias * 0.06, w: 0), forKey: "inputBVector")
            matrix.setValue(CIVector(x: 0, y: 0, z: 0, w: 1), forKey: "inputAVector")
            glow = matrix.outputImage ?? glow
        }

        return glow.cropped(to: img.extent)
    }

    nonisolated private static func applyGrain(to img: CIImage, amount: Float, size: Float, chroma: Float) -> CIImage {
        guard let noise = CIFilter(name: "CIRandomGenerator")?.outputImage else { return img }
        // Tile at grain size, crop to image extent
        let tiled = noise
            .transformed(by: CGAffineTransform(scaleX: CGFloat(size * 0.6), y: CGFloat(size * 0.6)))
            .cropped(to: img.extent)
        // Convert to mono luminance noise centred at 0
        let half = CGFloat(amount * 0.12)
        let chromaMix = CGFloat(max(0, min(1, chroma)))
        guard let mono = CIFilter(name: "CIColorMatrix", parameters: [
            kCIInputImageKey:   tiled,
            "inputRVector":     CIVector(x: half, y: half * chromaMix, z: 0, w: 0),
            "inputGVector":     CIVector(x: half * (1 - chromaMix), y: half, z: half * chromaMix, w: 0),
            "inputBVector":     CIVector(x: half * (1 - chromaMix), y: 0, z: half, w: 0),
            "inputAVector":     CIVector(x: 0,    y: 0, z: 0, w: 1),
            "inputBiasVector":  CIVector(x: -half/2, y: -half/2, z: -half/2, w: 0)
        ])?.outputImage else { return img }
        // Additively blend with image
        return CIFilter(name: "CIAdditionCompositing", parameters: [
            kCIInputImageKey:           mono,
            kCIInputBackgroundImageKey: img
        ])?.outputImage?.cropped(to: img.extent) ?? img
    }

    nonisolated private static func applyChromaticAberration(to img: CIImage, amount: Float) -> CIImage {
        let ext = img.extent
        let d = CGFloat(amount)
        // Extract individual channels (all other channels zeroed)
        func channel(r: CGFloat, g: CGFloat, b: CGFloat) -> CIImage? {
            CIFilter(name: "CIColorMatrix", parameters: [
                kCIInputImageKey: img,
                "inputRVector": CIVector(x: r, y: 0, z: 0, w: 0),
                "inputGVector": CIVector(x: 0, y: g, z: 0, w: 0),
                "inputBVector": CIVector(x: 0, y: 0, z: b, w: 0),
                "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 1)
            ])?.outputImage
        }
        guard let rCh = channel(r: 1, g: 0, b: 0),
              let gCh = channel(r: 0, g: 1, b: 0),
              let bCh = channel(r: 0, g: 0, b: 1) else { return img }
        // Shift R right, B left; G stays centred
        let rShift = rCh.transformed(by: CGAffineTransform(translationX:  d, y: 0)).cropped(to: ext)
        let bShift = bCh.transformed(by: CGAffineTransform(translationX: -d, y: 0)).cropped(to: ext)
        // Additive composite: R + G + B
        let rg = CIFilter(name: "CIAdditionCompositing", parameters: [
            kCIInputImageKey: rShift, kCIInputBackgroundImageKey: gCh])?.outputImage ?? img
        return CIFilter(name: "CIAdditionCompositing", parameters: [
            kCIInputImageKey: bShift, kCIInputBackgroundImageKey: rg])?.outputImage?.cropped(to: ext) ?? img
    }


}
