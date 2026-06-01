//
//  ScopeAnalyzer.swift
//  Photoscope
//
//  Computes scope data (histogram, RGB parade, vectorscope) from a CGImage.
//  The image is first scaled to ≤ 600px on the long axis for speed.

import CoreGraphics
import CoreImage
import Foundation

// MARK: - Data types

nonisolated struct HistogramData {
    var red:   [Float] = .init(repeating: 0, count: 256)
    var green: [Float] = .init(repeating: 0, count: 256)
    var blue:  [Float] = .init(repeating: 0, count: 256)
    var luma:  [Float] = .init(repeating: 0, count: 256)
}

nonisolated struct RGBParadeData {
    struct Column { var min, max, avg: Float }
    var red:   [Column] = []
    var green: [Column] = []
    var blue:  [Column] = []
    var count: Int = 256
}

nonisolated struct VectorscopeData {
    var points: [(cb: Float, cr: Float)] = []
}

nonisolated struct ScopeData {
    var histogram:   HistogramData
    var rgbParade:   RGBParadeData
    var vectorscope: VectorscopeData
    var exposure:    ExposureAnalysis? = nil  // Optional: set if RAW metadata available
}

// MARK: - Analyser

enum ScopeAnalyzer {

    /// Analyze image and return scope data (histogram, parade, vectorscope).
    /// Optionally includes exposure analysis if RAW metadata is provided.
    ///
    /// - Parameters:
    ///   - source: Source CIImage to analyze
    ///   - rawMetadata: Optional RAW metadata for intelligent clipping detection
    ///   - isRaw: Whether the source is a RAW file
    ///
    /// - Returns: ScopeData containing histogram, parade, vectorscope, and optional exposure analysis
    nonisolated static func analyze(
        _ source: CIImage,
        rawMetadata: RAWMetadata? = nil,
        isRaw: Bool = false
    ) -> ScopeData {
        // ── Scale down for speed ──────────────────────────────────────────────
        let maxDim = 600
        let extent = source.extent
        let w = extent.width, h = extent.height
        let scale = min(1.0, CGFloat(maxDim) / max(w, h, 1))
        let sw = max(1, Int(w * scale))
        let sh = max(1, Int(h * scale))

        // ── Draw into a normalised RGBA8 buffer ──────────────────────────────
        // We use the shared CIContext from ImageProcessor to render the CIImage
        // into a byte buffer. This handles color space conversion and scaling.
        var pixels = [UInt8](repeating: 0, count: sw * sh * 4)
        let cs = CGColorSpaceCreateDeviceRGB()
        
        ImageProcessor.ciContext.render(
            source,
            toBitmap: &pixels,
            rowBytes: sw * 4,
            bounds: CGRect(x: 0, y: 0, width: CGFloat(sw), height: CGFloat(sh)),
            format: .RGBA8,
            colorSpace: cs
        )

        // ── Prepare accumulators ─────────────────────────────────────────────
        var hist = HistogramData()
        let nc = 256                                // parade column count
        var rMn = [Float](repeating:  1, count: nc), rMx = [Float](repeating: 0, count: nc), rSm = [Float](repeating: 0, count: nc)
        var gMn = [Float](repeating:  1, count: nc), gMx = [Float](repeating: 0, count: nc), gSm = [Float](repeating: 0, count: nc)
        var bMn = [Float](repeating:  1, count: nc), bMx = [Float](repeating: 0, count: nc), bSm = [Float](repeating: 0, count: nc)
        var colN = [Int](repeating: 0, count: nc)

        let maxVec = 4000
        let vecStep = max(1, sw * sh / maxVec)
        var vecPoints: [(Float, Float)] = []
        vecPoints.reserveCapacity(maxVec)

        let rowStride = sw * 4
        var pixIdx = 0

        // ── Main pixel loop ───────────────────────────────────────────────────
        for y in 0..<sh {
            let rowBase = y * rowStride
            for x in 0..<sw {
                let off = rowBase + x * 4
                let r = Float(pixels[off])     / 255.0
                let g = Float(pixels[off + 1]) / 255.0
                let b = Float(pixels[off + 2]) / 255.0

                // Histogram
                hist.red[Int(r * 255)]   += 1
                hist.green[Int(g * 255)] += 1
                hist.blue[Int(b * 255)]  += 1
                let luma = 0.2126 * r + 0.7152 * g + 0.0722 * b
                hist.luma[min(Int(luma * 255), 255)] += 1

                // RGB Parade
                let col = min(Int(Float(x) / Float(sw) * Float(nc)), nc - 1)
                rMn[col] = min(rMn[col], r); rMx[col] = max(rMx[col], r); rSm[col] += r
                gMn[col] = min(gMn[col], g); gMx[col] = max(gMx[col], g); gSm[col] += g
                bMn[col] = min(bMn[col], b); bMx[col] = max(bMx[col], b); bSm[col] += b
                colN[col] += 1

                // Vectorscope – BT.709 Cb / Cr
                if pixIdx % vecStep == 0 {
                    let cb = -0.1688 * r - 0.3312 * g + 0.5000 * b
                    let cr =  0.5000 * r - 0.4187 * g - 0.0813 * b
                    vecPoints.append((cb * 2, cr * 2))
                }
                pixIdx += 1
            }
        }

        // ── Normalise histogram ───────────────────────────────────────────────
        let hMax = max(hist.luma.max() ?? 1, 1)
        hist.red   = hist.red.map   { $0 / hMax }
        hist.green = hist.green.map { $0 / hMax }
        hist.blue  = hist.blue.map  { $0 / hMax }
        hist.luma  = hist.luma.map  { $0 / hMax }

        // ── Build parade columns ─────────────────────────────────────────────
        var parade = RGBParadeData(); parade.count = nc
        for i in 0..<nc {
            let n = Float(max(colN[i], 1))
            parade.red.append(.init(min: rMn[i], max: rMx[i], avg: rSm[i] / n))
            parade.green.append(.init(min: gMn[i], max: gMx[i], avg: gSm[i] / n))
            parade.blue.append(.init(min: bMn[i], max: bMx[i], avg: bSm[i] / n))
        }

        // Optionally compute exposure analysis if RAW metadata provided
        let exposure = rawMetadata != nil ?
            ExposureAnalyzer.analyze(histogram: hist, rawMetadata: rawMetadata, isRaw: isRaw) : nil

        return ScopeData(
            histogram:   hist,
            rgbParade:   parade,
            vectorscope: VectorscopeData(points: vecPoints),
            exposure:    exposure
        )
    }

    nonisolated private static func empty() -> ScopeData {
        ScopeData(
            histogram: HistogramData(),
            rgbParade: RGBParadeData(),
            vectorscope: VectorscopeData()
        )
    }
}
