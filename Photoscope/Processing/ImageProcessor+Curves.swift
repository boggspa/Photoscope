//
//  ImageProcessor+Curves.swift
//  Photoscope
//

import CoreGraphics
import CoreImage
import Foundation

extension ImageProcessor {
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
    nonisolated static func buildCurvesCube(_ c: CurveAdjustments) -> Data {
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


}
