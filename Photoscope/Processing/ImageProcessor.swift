//
//  ImageProcessor.swift
//  Photoscope
//
//  Applies the parametric colour adjustments to a CGImage via Core Image.

import CoreImage
import CoreGraphics

enum ImageProcessor {

    /// Shared Metal-backed CIContext with extended linear sRGB working space
    /// to support high dynamic range (EDR) values for RAW highlight recovery.
    nonisolated static let ciContext = CIContext(options: [
        .useSoftwareRenderer: false,
        .workingColorSpace: CGColorSpace(name: CGColorSpace.extendedLinearSRGB) as Any
    ])

    /// Apply all adjustments and render to a CGImage.
    ///
    /// - Parameters:
    ///   - adj: Color adjustments to apply
    ///   - source: Source CIImage to process (should be high-bit depth/float for RAW)
    ///   - nativeISO: Native ISO from EXIF for exposure calculation
    ///   - rawMetadata: Optional RAW metadata for intelligent recovery curves
    nonisolated static func apply(adjustments adj: ColorAdjustments, to source: CIImage,
                      nativeISO: Int? = nil,
                      rawMetadata: RAWMetadata? = nil) -> CGImage? {
        let ci = applyToCIImage(adj, source: source, nativeISO: nativeISO, rawMetadata: rawMetadata)
        return ciContext.createCGImage(ci, from: ci.extent)
    }

    /// Apply all adjustments and return a CIImage (used by LayerCompositor to avoid
    /// an intermediate bitmap round-trip before compositing).
    ///
    /// - Parameters:
    ///   - adj: Color adjustments to apply
    ///   - source: Source CIImage
    ///   - nativeISO: Native ISO from EXIF for exposure calculation
    ///   - rawMetadata: Optional RAW metadata for intelligent recovery curves
    nonisolated static func applyToCIImage(_ adj: ColorAdjustments, source: CIImage,
                               nativeISO: Int? = nil,
                               rawMetadata: RAWMetadata? = nil) -> CIImage {
        var img = source

        // ── 0. Transform (flip / rotate / crop) ────────────────────────────
        if !adj.transform.isIdentity { img = applyTransform(adj.transform, to: img) }

        // ── 0b. Lens Corrections (distortion, CA, vignetting) ──────────────
        // Must happen after transform but before color adjustments
        // Distortion correction before color space adjustments is more accurate
        if adj.applyLensCorrections, adj.lensCorrectionProfile != nil {
            img = applyLensCorrections(adj.lensCorrectionProfile!, strength: adj.lensCorrectionStrength, to: img)
        }

        // ── 0c. Camera Profile (color matrix) ───────────────────────────────
        // Apply camera-specific color matrices from DCP profiles
        // Must happen after lens corrections but before tone curves
        if adj.applyCameraProfile, adj.cameraProfile != nil {
            img = applyCameraProfile(adj.cameraProfile!, strength: adj.cameraProfileStrength, to: img)
        }

        // ── 1. ISO Exposure Gain ────────────────────────────────────────────
        // Converts ISO selection into EV stops relative to native sensor ISO.
        if adj.iso > 0, let native = nativeISO, native > 0, adj.iso != native {
            let ev = log2(Double(adj.iso) / Double(native))
            if let f = CIFilter(name: "CIExposureAdjust") {
                f.setValue(img,        forKey: kCIInputImageKey)
                f.setValue(Float(ev),  forKey: kCIInputEVKey)
                if let o = f.outputImage { img = o }
            }
        }

        // ── 1. Color Controls ───────────────────────────────────────────────
        if let f = CIFilter(name: "CIColorControls") {
            f.setValue(img, forKey: kCIInputImageKey)
            f.setValue(Float(adj.brightness * 0.5), forKey: "inputBrightness")
            f.setValue(Float(adj.contrast),          forKey: "inputContrast")
            f.setValue(Float(adj.saturation),        forKey: "inputSaturation")
            if let o = f.outputImage { img = o }
        }

        // ── 2. Tone Curve ───────────────────────────────────────────────────
        // Support both standard tone curve adjustments and RAW recovery curves
        if let f = CIFilter(name: "CIToneCurve") {
            f.setValue(img, forKey: kCIInputImageKey)

            // Check if recovery is needed (RAW highlight/shadow recovery)
            let hasRecovery = adj.highlightRecovery > 0.001 || adj.shadowLift > 0.001

            if hasRecovery, let rawMetadata = rawMetadata {
                // Use sensor-aware recovery when metadata exists; otherwise use conservative RAW defaults.
                let metadataForCurve = rawMetadata.isValid ? rawMetadata : nil
                let recoveryPoints = ToneRecovery.generateCombinedRecoveryCurve(
                    highlightRecoveryStrength: Float(adj.highlightRecovery),
                    shadowLiftStrength: Float(adj.shadowLift),
                    whiteLevel: metadataForCurve?.whiteLevel,
                    blackLevel: metadataForCurve?.blackLevel
                )

                // Apply recovery curve points (up to 5 points for CIToneCurve)
                // CIToneCurve uses inputPoint0-4, so we sample the recovery curve at these positions
                let positions: [CGFloat] = [0.0, 0.25, 0.5, 0.75, 1.0]
                for (i, x) in positions.enumerated() {
                    // Find corresponding Y value from recovery curve
                    let y = interpolateRecoveryCurve(recoveryPoints, at: Float(x))
                    f.setValue(CIVector(x: x, y: CGFloat(y)), forKey: "inputPoint\(i)")
                }

                if let o = f.outputImage { img = o }
            } else {
                // Use standard shadows/mids/highlights adjustments
                let s = Float(adj.shadows    * 0.12)
                let m = Float(adj.mids       * 0.12)
                let h = Float(adj.highlights * 0.12)
                f.setValue(CIVector(x: 0,    y: CGFloat(max(0, s))),          forKey: "inputPoint0")
                f.setValue(CIVector(x: 0.25, y: CGFloat(0.25 + s * 0.5)),    forKey: "inputPoint1")
                f.setValue(CIVector(x: 0.5,  y: CGFloat(0.5  + m)),          forKey: "inputPoint2")
                f.setValue(CIVector(x: 0.75, y: CGFloat(0.75 + h * 0.5)),    forKey: "inputPoint3")
                f.setValue(CIVector(x: 1,    y: CGFloat(min(1, 1 + h))),     forKey: "inputPoint4")
                if let o = f.outputImage { img = o }
            }
        }

        // ── 3. White Balance + Tint ─────────────────────────────────────────
        // inputNeutral: x = colour temperature (K), y = tint (-150 green … +150 magenta)
        if adj.whiteBalance != 6500 || adj.tint != 0 {
            if let f = CIFilter(name: "CITemperatureAndTint") {
                f.setValue(img, forKey: kCIInputImageKey)
                f.setValue(CIVector(x: CGFloat(adj.whiteBalance), y: CGFloat(adj.tint)),
                           forKey: "inputNeutral")
                f.setValue(CIVector(x: 6500, y: 0), forKey: "inputTargetNeutral")
                if let o = f.outputImage { img = o }
            }
        }

        // ── 4. Vibrance ─────────────────────────────────────────────────────
        if adj.vibrance != 0 {
            if let f = CIFilter(name: "CIVibrance") {
                f.setValue(img,              forKey: kCIInputImageKey)
                f.setValue(Float(adj.vibrance), forKey: "inputAmount")
                if let o = f.outputImage { img = o }
            }
        }

        // ── 5. Vignette ─────────────────────────────────────────────────────
        if adj.vignette > 0.001 {
            if let f = CIFilter(name: "CIVignette") {
                f.setValue(img,                     forKey: kCIInputImageKey)
                f.setValue(Float(adj.vignette * 2), forKey: "inputIntensity")
                f.setValue(Float(1.5),              forKey: "inputRadius")
                if let o = f.outputImage { img = o }
            }
        }

        // ── 6. Noise Reduction (ISO-aware luma/chroma split) ────────────────
        if adj.noiseReduction > 0.001 || adj.chromaNoiseReduction > 0.001 {
            img = applyNoiseReduction(
                to: img,
                luma: Float(adj.noiseReduction),
                chroma: Float(adj.chromaNoiseReduction),
                iso: adj.iso,
                nativeISO: nativeISO
            )
        }

        // ── 7. RGBW Curves ──────────────────────────────────────────────
        if !adj.curves.isIdentity {
            let cubeData = buildCurvesCube(adj.curves)
            if let f = CIFilter(name: "CIColorCubeWithColorSpace"),
               let cs = CGColorSpace(name: CGColorSpace.sRGB) {
                f.setValue(img,      forKey: kCIInputImageKey)
                f.setValue(32,       forKey: "inputCubeDimension")
                f.setValue(cubeData, forKey: "inputCubeData")
                f.setValue(cs,       forKey: "inputColorSpace")
                if let o = f.outputImage { img = o }
            }
        }

        // ── 8. Hue vs Hue ───────────────────────────────────────────────────
        if !adj.hueVsHue.isIdentity {
            let cubeData = buildHvHCube(adj.hueVsHue)
            if let f = CIFilter(name: "CIColorCubeWithColorSpace"),
               let cs = CGColorSpace(name: CGColorSpace.sRGB) {
                f.setValue(img,      forKey: kCIInputImageKey)
                f.setValue(32,       forKey: "inputCubeDimension")
                f.setValue(cubeData, forKey: "inputCubeData")
                f.setValue(cs,       forKey: "inputColorSpace")
                if let o = f.outputImage { img = o }
            }
        }

        // ── 9. Split Tone ───────────────────────────────────────────────────
        if !adj.splitTone.isIdentity {
            let cubeData = buildSplitToneCube(adj.splitTone)
            if let f = CIFilter(name: "CIColorCubeWithColorSpace"),
               let cs = CGColorSpace(name: CGColorSpace.sRGB) {
                f.setValue(img,      forKey: kCIInputImageKey)
                f.setValue(32,       forKey: "inputCubeDimension")
                f.setValue(cubeData, forKey: "inputCubeData")
                f.setValue(cs,       forKey: "inputColorSpace")
                if let o = f.outputImage { img = o }
            }
        }

        // ── 10. FX ──────────────────────────────────────────────────────────
        if !adj.fx.isIdentity { img = applyFX(adj.fx, to: img) }

        return img
    }

    nonisolated private static func applyNoiseReduction(to img: CIImage,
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
    /// This is intentionally non-AI: clone copies pixels from a normalized source offset;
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

    nonisolated private static func buildSplitToneCube(_ splitTone: SplitToneSettings) -> Data {
        let n = 32
        let step = 1.0 / Float(n - 1)
        var floats = [Float](repeating: 0, count: n * n * n * 4)

        func clamp(_ v: Float) -> Float { max(0, min(1, v)) }

        func hue(_ degrees: Double) -> Float {
            let wrapped = degrees.truncatingRemainder(dividingBy: 360)
            return Float(wrapped < 0 ? wrapped + 360 : wrapped)
        }

        func smoothStep(edge0: Float, edge1: Float, x: Float) -> Float {
            let t = clamp((x - edge0) / (edge1 - edge0))
            return t * t * (3 - 2 * t)
        }

        let shadowHue = hue(splitTone.shadows.hue)
        let shadowSat = Float(max(0, min(1, splitTone.shadows.saturation)))
        let shadowLuma = Float(max(-1, min(1, splitTone.shadows.luma)))
        let highlightHue = hue(splitTone.highlights.hue)
        let highlightSat = Float(max(0, min(1, splitTone.highlights.saturation)))
        let highlightLuma = Float(max(-1, min(1, splitTone.highlights.luma)))
        let (sr, sg, sb) = hsvToRGB(shadowHue, 1, 1)
        let (hr, hg, hb) = hsvToRGB(highlightHue, 1, 1)
        let shadowTintLuma = 0.2126 * sr + 0.7152 * sg + 0.0722 * sb
        let highlightTintLuma = 0.2126 * hr + 0.7152 * hg + 0.0722 * hb

        for b in 0..<n {
            for g in 0..<n {
                for r in 0..<n {
                    let rf = Float(r) * step
                    let gf = Float(g) * step
                    let bf = Float(b) * step
                    let luma = 0.2126 * rf + 0.7152 * gf + 0.0722 * bf
                    let shadowWeight = smoothStep(edge0: 0.62, edge1: 0.05, x: luma)
                    let highlightWeight = smoothStep(edge0: 0.38, edge1: 0.95, x: luma)
                    let shadowColor = shadowSat * shadowWeight * 0.34
                    let highlightColor = highlightSat * highlightWeight * 0.34
                    let shadowLift = shadowLuma * shadowWeight * 0.18
                    let highlightLift = highlightLuma * highlightWeight * 0.18

                    var nr = rf
                        + (sr - shadowTintLuma) * shadowColor
                        + (hr - highlightTintLuma) * highlightColor
                        + shadowLift
                        + highlightLift
                    var ng = gf
                        + (sg - shadowTintLuma) * shadowColor
                        + (hg - highlightTintLuma) * highlightColor
                        + shadowLift
                        + highlightLift
                    var nb = bf
                        + (sb - shadowTintLuma) * shadowColor
                        + (hb - highlightTintLuma) * highlightColor
                        + shadowLift
                        + highlightLift

                    nr = clamp(nr)
                    ng = clamp(ng)
                    nb = clamp(nb)

                    let idx = (b * n * n + g * n + r) * 4
                    floats[idx] = nr
                    floats[idx + 1] = ng
                    floats[idx + 2] = nb
                    floats[idx + 3] = 1
                }
            }
        }

        return floats.withUnsafeBytes { Data($0) }
    }

    // MARK: - Transform pipeline

    nonisolated private static func applyTransform(_ t: TransformSettings, to img: CIImage) -> CIImage {
        var result = img

        // Flip H (mirror left–right)
        if t.flipH {
            let w = result.extent.width
            result = result.transformed(
                by: CGAffineTransform(scaleX: -1, y: 1).translatedBy(x: -w, y: 0))
        }

        // Flip V (mirror top–bottom)
        if t.flipV {
            let h = result.extent.height
            result = result.transformed(
                by: CGAffineTransform(scaleX: 1, y: -1).translatedBy(x: 0, y: -h))
        }

        // Rotation around image centre
        let deg = t.totalRotation
        if deg != 0 {
            let angle = CGFloat(deg) * .pi / 180
            let cx    = result.extent.midX
            let cy    = result.extent.midY
            let xf    = CGAffineTransform(translationX: cx, y: cy)
                            .rotated(by: angle)
                            .translatedBy(x: -cx, y: -cy)
            result = result.transformed(by: xf)
        }

        // Crop edges (values are percentages 0–49, applied to original source extent)
        if t.cropTop > 0 || t.cropBottom > 0 || t.cropLeft > 0 || t.cropRight > 0 {
            let e   = img.extent           // use original so crop is stable after flip/rotate
            let l   = CGFloat(t.cropLeft   / 100)
            let r   = CGFloat(t.cropRight  / 100)
            let bot = CGFloat(t.cropBottom / 100)  // CI origin = bottom
            let top = CGFloat(t.cropTop    / 100)  // reduces height from the top
            let cropRect = CGRect(
                x:      e.minX + e.width  * l,
                y:      e.minY + e.height * bot,
                width:  e.width  * max(0.01, 1 - l   - r),
                height: e.height * max(0.01, 1 - bot - top)
            )
            result = result.cropped(to: cropRect)
        }

        return result
    }

    /// Apply only transform operations (flip, rotate, crop) to a CIImage.
    /// Returns intermediate CGImage useful for before/after comparisons showing composition impact.
    nonisolated static func applyTransformsOnly(_ transforms: TransformSettings, to source: CIImage) -> CGImage? {
        let transformed = applyTransform(transforms, to: source)

        // Convert back to CGImage for display (using current ciContext settings)
        return ciContext.createCGImage(transformed, from: transformed.extent)
    }

    // MARK: - Lens Corrections

    /// Apply lens correction profile (distortion, chromatic aberration, vignetting)
    ///
    /// - Parameters:
    ///   - profile: LensProfile containing correction parameters
    ///   - strength: Multiplier for all corrections (0.0-1.0)
    ///   - image: CIImage to apply corrections to
    /// - Returns: CIImage with lens corrections applied
    nonisolated private static func applyLensCorrections(_ profile: LensProfile, strength: Double, to image: CIImage) -> CIImage {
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

    // MARK: - Camera Profile

    /// Apply camera color profile (color matrix from DCP file)
    ///
    /// - Parameters:
    ///   - profile: CameraProfile containing color matrices
    ///   - strength: Multiplier for color matrix blending (0.0-1.0)
    ///   - image: CIImage to apply profile to
    /// - Returns: CIImage with camera profile applied
    nonisolated private static func applyCameraProfile(_ profile: CameraProfile, strength: Double, to image: CIImage) -> CIImage {
        guard let matrix = profile.colorMatrix1, matrix.count == 9 else { return image }

        var result = image
        let s = CGFloat(strength)

        // Apply color matrix via CIColorMatrix filter
        if let f = CIFilter(name: "CIColorMatrix") {
            f.setValue(result, forKey: kCIInputImageKey)

            // Matrix is 3×3 in row-major order: [r0 r1 r2 g0 g1 g2 b0 b1 b2].
            // Blend every coefficient against identity so strength 0 is truly neutral.
            func blended(_ value: Double, identity: CGFloat) -> CGFloat {
                identity + (CGFloat(value) - identity) * s
            }

            let rVector = CIVector(x: blended(matrix[0], identity: 1),
                                   y: blended(matrix[1], identity: 0),
                                   z: blended(matrix[2], identity: 0),
                                   w: 0)
            let gVector = CIVector(x: blended(matrix[3], identity: 0),
                                   y: blended(matrix[4], identity: 1),
                                   z: blended(matrix[5], identity: 0),
                                   w: 0)
            let bVector = CIVector(x: blended(matrix[6], identity: 0),
                                   y: blended(matrix[7], identity: 0),
                                   z: blended(matrix[8], identity: 1),
                                   w: 0)
            let aVector = CIVector(x: 0, y: 0, z: 0, w: 1)

            f.setValue(rVector, forKey: "inputRVector")
            f.setValue(gVector, forKey: "inputGVector")
            f.setValue(bVector, forKey: "inputBVector")
            f.setValue(aVector, forKey: "inputAVector")

            if let o = f.outputImage { result = o }
        }

        return result
    }

    // MARK: - Curves pipeline

    /// Pre-computed PCHIP (Fritsch-Carlson) spline for one curve channel.
    nonisolated struct CurveSpline {
        private let xs: [Float]
        private let ys: [Float]
        private let ms: [Float]   // tangents
        private let hs: [Float]   // x-intervals per segment

        init(_ points: [CurvePoint]) {
            var sorted = points.sorted { $0.x < $1.x }
            if sorted.isEmpty { sorted = [CurvePoint(x:0,y:0), CurvePoint(x:1,y:1)] }
            // Ensure boundary coverage
            if sorted.first!.x > 0 { sorted.insert(CurvePoint(x:0, y:sorted.first!.y), at:0) }
            if sorted.last!.x  < 1 { sorted.append(CurvePoint(x:1, y:sorted.last!.y)) }

            let n  = sorted.count
            let xs = sorted.map { Float($0.x) }
            let ys = sorted.map { Float($0.y) }
            var hs = [Float](repeating: 1, count: n - 1)
            var d  = [Float](repeating: 0, count: n - 1)
            for i in 0..<n-1 {
                hs[i] = xs[i+1] - xs[i]
                if hs[i] > 1e-7 { d[i] = (ys[i+1] - ys[i]) / hs[i] }
            }
            // Initial tangents (one-sided at endpoints, averaged in interior)
            var ms = [Float](repeating: 0, count: n)
            ms[0]   = d[0]
            ms[n-1] = d[n-2]
            for i in 1..<n-1 {
                ms[i] = d[i-1] * d[i] <= 0 ? 0 : (d[i-1] + d[i]) * 0.5
            }
            // Fritsch-Carlson monotonicity constraint
            for i in 0..<n-1 {
                guard abs(d[i]) > 1e-7 else { ms[i] = 0; ms[i+1] = 0; continue }
                let α = ms[i] / d[i], β = ms[i+1] / d[i]
                let s = α*α + β*β
                if s > 9 {
                    let τ = 3 / sqrt(s)
                    ms[i]   = τ * α * d[i]
                    ms[i+1] = τ * β * d[i]
                }
            }
            self.xs = xs; self.ys = ys; self.ms = ms; self.hs = hs
        }

        func eval(_ t: Float) -> Float {
            guard xs.count >= 2 else { return t }
            if t <= xs.first! { return ys.first! }
            if t >= xs.last!  { return ys.last! }
            var lo = 0, hi = hs.count - 1
            while lo < hi { let mid = (lo+hi)/2; if xs[mid+1] < t { lo = mid+1 } else { hi = mid } }
            let i = lo
            guard hs[i] > 1e-7 else { return ys[i+1] }
            let u = (t - xs[i]) / hs[i], u2 = u*u, u3 = u2*u
            let result = (2*u3 - 3*u2 + 1)*ys[i]  + (u3 - 2*u2 + u)*hs[i]*ms[i]
                       + (-2*u3 + 3*u2)*ys[i+1]   + (u3 - u2)*hs[i]*ms[i+1]
            return max(0, min(1, result))
        }
    }

    /// Builds a 32³ separable colour cube for master + per-channel curves with optional luma preservation.
    nonisolated private static func buildCurvesCube(_ c: CurveAdjustments) -> Data {
        let identity = [CurvePoint(x:0,y:0), CurvePoint(x:1,y:1)]
        let sM = CurveSpline(c.master.enabled ? c.master.points : identity)
        let sR = CurveSpline(c.red.enabled    ? c.red.points    : identity)
        let sG = CurveSpline(c.green.enabled  ? c.green.points  : identity)
        let sB = CurveSpline(c.blue.enabled   ? c.blue.points   : identity)

        let n    = 32
        let step = 1.0 / Float(n - 1)
        var floats = [Float](repeating: 0, count: n * n * n * 4)

        for b in 0..<n {
            for g in 0..<n {
                for r in 0..<n {
                    let rf = Float(r) * step
                    let gf = Float(g) * step
                    let bf = Float(b) * step
                    // Master curve (same shape for all channels)
                    var nr = sR.eval(sM.eval(rf))
                    var ng = sG.eval(sM.eval(gf))
                    var nb = sB.eval(sM.eval(bf))
                    // Preserve luminosity: scale output so BT.709 luma matches input
                    if c.preserveLuma {
                        let lumIn  = 0.2126*rf + 0.7152*gf + 0.0722*bf
                        let lumOut = 0.2126*nr + 0.7152*ng + 0.0722*nb
                        if lumOut > 0.001 {
                            let scale = lumIn / lumOut
                            nr = min(1, nr * scale)
                            ng = min(1, ng * scale)
                            nb = min(1, nb * scale)
                        }
                    }
                    let idx = (b * n * n + g * n + r) * 4
                    floats[idx] = nr; floats[idx+1] = ng; floats[idx+2] = nb; floats[idx+3] = 1
                }
            }
        }
        return floats.withUnsafeBytes { Data($0) }
    }

    // MARK: - FX pipeline

    nonisolated private static func applyFX(_ fx: FXSettings, to input: CIImage) -> CIImage {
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

    // MARK: - Hue vs Hue colour-cube builder

    /// Builds a 32³ RGBA-float colour cube applying per-band hue rotation and saturation.
    nonisolated private static func buildHvHCube(_ hvh: HueVsHue) -> Data {
        let n = 32
        let bands: [(center: Float, hueShift: Float, satAdj: Float)] = [
            (  0, Float(hvh.red.hue),     Float(hvh.red.sat)),
            ( 60, Float(hvh.yellow.hue),  Float(hvh.yellow.sat)),
            (120, Float(hvh.green.hue),   Float(hvh.green.sat)),
            (180, Float(hvh.cyan.hue),    Float(hvh.cyan.sat)),
            (240, Float(hvh.blue.hue),    Float(hvh.blue.sat)),
            (300, Float(hvh.magenta.hue), Float(hvh.magenta.sat))
        ]
        let hueTargets = bands.map { (center: $0.center, shift: $0.hueShift) }
        let satTargets = bands.map { (center: $0.center, shift: $0.satAdj) }
        let step = 1.0 / Float(n - 1)
        var floats = [Float](repeating: 0, count: n * n * n * 4)

        for b in 0..<n {
            for g in 0..<n {
                for r in 0..<n {
                    let rf = Float(r) * step
                    let gf = Float(g) * step
                    let bf = Float(b) * step

                    let (h, s, v) = rgbToHSV(rf, gf, bf)
                    let hShift = hueShift(h: h, targets: hueTargets)
                    let sAdj   = hueShift(h: h, targets: satTargets)  // same falloff, different payload
                    var newH   = (h + hShift).truncatingRemainder(dividingBy: 360)
                    if newH < 0 { newH += 360 }
                    let newS   = max(0, min(1, s + sAdj))

                    let (nr, ng, nb) = hsvToRGB(newH, newS, v)
                    // CIColorCube layout: R varies fastest (innermost), B slowest
                    let idx = (b * n * n + g * n + r) * 4
                    floats[idx]     = nr
                    floats[idx + 1] = ng
                    floats[idx + 2] = nb
                    floats[idx + 3] = 1.0
                }
            }
        }
        return floats.withUnsafeBytes { Data($0) }
    }

    /// Weighted-average hue shift: cosine falloff within ±60° of each target.
    nonisolated private static func hueShift(h: Float, targets: [(center: Float, shift: Float)]) -> Float {
        var totalWeight: Float = 0
        var weightedShift: Float = 0
        for t in targets {
            var dist = abs(h - t.center).truncatingRemainder(dividingBy: 360)
            dist = min(dist, 360 - dist)
            guard dist < 60 else { continue }
            let weight = cos(dist / 60 * .pi / 2)   // 1.0 at centre → 0.0 at ±60°
            weightedShift += weight * t.shift
            totalWeight   += weight
        }
        return totalWeight > 0 ? weightedShift / totalWeight : 0
    }

    // MARK: - HSV helpers

    nonisolated private static func rgbToHSV(_ r: Float, _ g: Float, _ b: Float) -> (h: Float, s: Float, v: Float) {
        let maxC = max(r, g, b), minC = min(r, g, b), delta = maxC - minC
        let v = maxC
        let s = maxC > 0 ? delta / maxC : 0
        guard delta > 0 else { return (0, s, v) }
        var h: Float
        if      maxC == r { h = 60 * ((g - b) / delta).truncatingRemainder(dividingBy: 6) }
        else if maxC == g { h = 60 * ((b - r) / delta + 2) }
        else               { h = 60 * ((r - g) / delta + 4) }
        if h < 0 { h += 360 }
        return (h, s, v)
    }

    nonisolated private static func hsvToRGB(_ h: Float, _ s: Float, _ v: Float) -> (Float, Float, Float) {
        guard s > 0 else { return (v, v, v) }
        let sector = Int(h / 60) % 6
        let f = h / 60 - Float(Int(h / 60))
        let p = v * (1 - s), q = v * (1 - s * f), t = v * (1 - s * (1 - f))
        switch sector {
        case 0: return (v, t, p)
        case 1: return (q, v, p)
        case 2: return (p, v, t)
        case 3: return (p, q, v)
        case 4: return (t, p, v)
        default: return (v, p, q)
        }
    }

    // MARK: - Recovery Curve Interpolation

    /// Interpolate a recovery curve value at a specific X position.
    nonisolated private static func interpolateRecoveryCurve(
        _ curve: [(x: Float, y: Float)],
        at x: Float
    ) -> Float {
        guard !curve.isEmpty else { return x }

        // Sort curve points by X
        let sorted = curve.sorted { $0.x < $1.x }

        // Handle edge cases
        if x <= sorted.first!.x { return sorted.first!.y }
        if x >= sorted.last!.x { return sorted.last!.y }

        // Find bracketing points
        for i in 0..<(sorted.count - 1) {
            let p0 = sorted[i]
            let p1 = sorted[i + 1]

            if p0.x <= x && x <= p1.x {
                // Linear interpolation
                let t = (x - p0.x) / (p1.x - p0.x)
                return p0.y + t * (p1.y - p0.y)
            }
        }

        return x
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
