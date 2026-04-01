//
//  ImageProcessor.swift
//  Photoscope
//
//  Applies the parametric colour adjustments to a CGImage via Core Image.

import CoreImage
import CoreGraphics

enum ImageProcessor {

    /// Shared Metal-backed CIContext — also used by LayerCompositor.
    static let ciContext = CIContext(options: [
        .useSoftwareRenderer: false,
        .workingColorSpace: CGColorSpace(name: CGColorSpace.sRGB) as Any
    ])

    /// Apply all adjustments and render to a CGImage.
    static func apply(adjustments adj: ColorAdjustments, to cgImage: CGImage,
                      nativeISO: Int? = nil) -> CGImage? {
        let ci = applyToCIImage(adj, source: cgImage, nativeISO: nativeISO)
        return ciContext.createCGImage(ci, from: ci.extent)
    }

    /// Apply all adjustments and return a CIImage (used by LayerCompositor to avoid
    /// an intermediate bitmap round-trip before compositing).
    static func applyToCIImage(_ adj: ColorAdjustments, source: CGImage,
                               nativeISO: Int? = nil) -> CIImage {
        var img = CIImage(cgImage: source)

        // ── 0. Transform (flip / rotate / crop) ────────────────────────────
        if !adj.transform.isIdentity { img = applyTransform(adj.transform, to: img) }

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
        if let f = CIFilter(name: "CIToneCurve") {
            f.setValue(img, forKey: kCIInputImageKey)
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

        // ── 6. Noise Reduction ──────────────────────────────────────────────
        if adj.noiseReduction > 0.001 {
            if let f = CIFilter(name: "CINoiseReduction") {
                f.setValue(img,                                forKey: kCIInputImageKey)
                f.setValue(Float(adj.noiseReduction * 0.05),  forKey: "inputNoiseLevel")
                f.setValue(Float(0.4),                        forKey: "inputSharpness")
                if let o = f.outputImage { img = o }
            }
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

        // ── 9. FX ───────────────────────────────────────────────────────────
        if !adj.fx.isIdentity { img = applyFX(adj.fx, to: img) }

        return img
    }

    // MARK: - Transform pipeline

    private static func applyTransform(_ t: TransformSettings, to img: CIImage) -> CIImage {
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

    // MARK: - Curves pipeline

    /// Pre-computed PCHIP (Fritsch-Carlson) spline for one curve channel.
    struct CurveSpline {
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
    private static func buildCurvesCube(_ c: CurveAdjustments) -> Data {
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

    private static func applyFX(_ fx: FXSettings, to input: CIImage) -> CIImage {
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

        // Film grain
        if fx.grainAmount > 0.001 {
            img = applyGrain(to: img, amount: Float(fx.grainAmount), size: Float(fx.grainSize))
        }

        // Chromatic aberration
        if fx.chromaticAberration > 0.1 {
            img = applyChromaticAberration(to: img, amount: Float(fx.chromaticAberration))
        }

        return img
    }

    private static func applyGrain(to img: CIImage, amount: Float, size: Float) -> CIImage {
        guard let noise = CIFilter(name: "CIRandomGenerator")?.outputImage else { return img }
        // Tile at grain size, crop to image extent
        let tiled = noise
            .transformed(by: CGAffineTransform(scaleX: CGFloat(size * 0.6), y: CGFloat(size * 0.6)))
            .cropped(to: img.extent)
        // Convert to mono luminance noise centred at 0
        let half = CGFloat(amount * 0.12)
        guard let mono = CIFilter(name: "CIColorMatrix", parameters: [
            kCIInputImageKey:   tiled,
            "inputRVector":     CIVector(x: half, y: 0, z: 0, w: 0),   // all channels
            "inputGVector":     CIVector(x: half, y: 0, z: 0, w: 0),   // from input.r
            "inputBVector":     CIVector(x: half, y: 0, z: 0, w: 0),
            "inputAVector":     CIVector(x: 0,    y: 0, z: 0, w: 1),
            "inputBiasVector":  CIVector(x: -half/2, y: -half/2, z: -half/2, w: 0)
        ])?.outputImage else { return img }
        // Additively blend with image
        return CIFilter(name: "CIAdditionCompositing", parameters: [
            kCIInputImageKey:           mono,
            kCIInputBackgroundImageKey: img
        ])?.outputImage?.cropped(to: img.extent) ?? img
    }

    private static func applyChromaticAberration(to img: CIImage, amount: Float) -> CIImage {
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
    private static func buildHvHCube(_ hvh: HueVsHue) -> Data {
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
    private static func hueShift(h: Float, targets: [(center: Float, shift: Float)]) -> Float {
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

    private static func rgbToHSV(_ r: Float, _ g: Float, _ b: Float) -> (h: Float, s: Float, v: Float) {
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

    private static func hsvToRGB(_ h: Float, _ s: Float, _ v: Float) -> (Float, Float, Float) {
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
}
