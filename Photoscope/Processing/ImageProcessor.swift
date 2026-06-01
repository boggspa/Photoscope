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


}
