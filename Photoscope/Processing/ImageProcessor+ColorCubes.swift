//
//  ImageProcessor+ColorCubes.swift
//  Photoscope
//

import CoreGraphics
import CoreImage
import Foundation

extension ImageProcessor {
    nonisolated static func buildSplitToneCube(_ splitTone: SplitToneSettings) -> Data {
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


    // MARK: - Hue vs Hue colour-cube builder

    /// Builds a 32³ RGBA-float colour cube applying per-band hue rotation and saturation.
    nonisolated static func buildHvHCube(_ hvh: HueVsHue) -> Data {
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


}
