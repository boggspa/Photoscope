//
//  ScopesView.swift
//  Photoscope
//
//  Three scopes stacked vertically: Histogram · RGB Parade · Vectorscope.
//  All drawn via SwiftUI Canvas for zero-overhead rendering.

import SwiftUI
import Foundation

// MARK: - Container

struct ScopesView: View {
    @EnvironmentObject var appState: AppState
    @State private var scopeData: ScopeData?

    var body: some View {
        VStack(spacing: 0) {
            Text("Scopes")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(PhotoscopeTheme.headerFill)

            HairlineDivider()

            if let data = scopeData {
                ScopesClippingWarningView(readout: .from(data))
            }

            GeometryReader { geo in
                let h = (geo.size.height - 2) / 3
                VStack(spacing: 1) {
                    if let data = scopeData {
                        HistogramView(data: data.histogram)
                            .frame(height: h)
                        RGBParadeView(data: data.rgbParade)
                            .frame(height: h)
                        VectorscopeView(data: data.vectorscope)
                            .frame(height: h)
                    } else {
                        placeholderScope("Histogram",   h: h)
                        placeholderScope("RGB Parade",  h: h)
                        placeholderScope("Vectorscope", h: h)
                    }
                }
            }
        }
        .task {
            recompute()
        }
        .onChange(of: appState.imageVersion) { _, _ in
            recompute()
        }
    }

    private func recompute() {
        guard let img = appState.processedImage else { scopeData = nil; return }
        Task.detached(priority: .background) {
            let data = ScopeAnalyzer.analyze(CIImage(cgImage: img))
            await MainActor.run { scopeData = data }
        }
    }

    private func placeholderScope(_ label: String, h: CGFloat) -> some View {
        ZStack {
            PhotoscopeTheme.scopeFill
            Text(label)
                .font(.system(size: 8))
                .foregroundStyle(.quaternary)
        }
        .frame(height: h)
    }
}

// MARK: - Clipping warning

private struct ScopesClippingWarningView: View {
    let readout: ClippingReadout

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: readout.hasWarning ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(readout.tint)

            VStack(alignment: .leading, spacing: 1) {
                Text(readout.title)
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(readout.hasWarning ? readout.tint : .secondary)
                    .lineLimit(1)

                Text(readout.detail)
                    .font(.system(size: 8))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(readout.tint.opacity(readout.hasWarning ? 0.12 : 0.07))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .stroke(readout.tint.opacity(readout.hasWarning ? 0.28 : 0.14), lineWidth: 0.7)
        )
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .background(PhotoscopeTheme.panelFill.opacity(0.62))
    }
}

private struct ClippingReadout {
    var title: String
    var detail: String
    var tint: Color
    var hasWarning: Bool

    static func from(_ data: ScopeData) -> ClippingReadout {
        if let exposure = data.exposure {
            return from(exposure)
        }

        return fromParade(data.rgbParade)
    }

    private static func from(_ exposure: ExposureAnalysis) -> ClippingReadout {
        let highlightText = percentText(exposure.highlightClippingPercentage)
        let shadowText = percentText(exposure.shadowClippingPercentage)

        switch (exposure.highlightsClipped, exposure.shadowsCrushed) {
        case (true, true):
            return ClippingReadout(
                title: "Highlight and shadow clipping",
                detail: "Highlights \(highlightText) · shadows \(shadowText)",
                tint: .red,
                hasWarning: true
            )
        case (true, false):
            return ClippingReadout(
                title: "Highlight clipping",
                detail: "Estimated clipped highlights \(highlightText)",
                tint: .orange,
                hasWarning: true
            )
        case (false, true):
            return ClippingReadout(
                title: "Shadow clipping",
                detail: "Estimated crushed shadows \(shadowText)",
                tint: .orange,
                hasWarning: true
            )
        case (false, false):
            return ClippingReadout(
                title: "No clipping warning",
                detail: "Exposure analysis reports clear highlights and shadows",
                tint: .green,
                hasWarning: false
            )
        }
    }

    private static func fromParade(_ parade: RGBParadeData) -> ClippingReadout {
        let highlights = clippedChannels(
            red: parade.red.map(\.max),
            green: parade.green.map(\.max),
            blue: parade.blue.map(\.max),
            threshold: 0.995,
            isHighlight: true
        )
        let shadows = clippedChannels(
            red: parade.red.map(\.min),
            green: parade.green.map(\.min),
            blue: parade.blue.map(\.min),
            threshold: 0.005,
            isHighlight: false
        )

        let highlightChannels = channelList(highlights.channels)
        let shadowChannels = channelList(shadows.channels)
        let highlightText = percentText(highlights.share)
        let shadowText = percentText(shadows.share)

        switch (!highlights.channels.isEmpty, !shadows.channels.isEmpty) {
        case (true, true):
            return ClippingReadout(
                title: "Possible clipping at both rails",
                detail: "High \(highlightChannels) \(highlightText) · low \(shadowChannels) \(shadowText) of parade columns",
                tint: .red,
                hasWarning: true
            )
        case (true, false):
            return ClippingReadout(
                title: "Possible highlight clipping",
                detail: "\(highlightChannels) touching upper rail in \(highlightText) of parade columns",
                tint: .orange,
                hasWarning: true
            )
        case (false, true):
            return ClippingReadout(
                title: "Possible shadow clipping",
                detail: "\(shadowChannels) touching lower rail in \(shadowText) of parade columns",
                tint: .orange,
                hasWarning: true
            )
        case (false, false):
            return ClippingReadout(
                title: "No clipping warning",
                detail: "RGB parade is clear of the upper and lower rails",
                tint: .green,
                hasWarning: false
            )
        }
    }

    private static func clippedChannels(
        red: [Float],
        green: [Float],
        blue: [Float],
        threshold: Float,
        isHighlight: Bool
    ) -> (channels: [String], share: Float) {
        let samples: [(String, [Float])] = [("R", red), ("G", green), ("B", blue)]
        var channels: [String] = []
        var largestShare: Float = 0

        for (name, values) in samples {
            guard !values.isEmpty else { continue }

            let clippedCount = values.reduce(0) { count, value in
                let isClipped = isHighlight ? value >= threshold : value <= threshold
                return count + (isClipped ? 1 : 0)
            }
            let share = Float(clippedCount) / Float(values.count)

            if clippedCount > 0 {
                channels.append(name)
                largestShare = max(largestShare, share)
            }
        }

        return (channels, largestShare)
    }

    private static func channelList(_ channels: [String]) -> String {
        channels.isEmpty ? "RGB" : channels.joined(separator: "/")
    }

    private static func percentText(_ value: Float) -> String {
        if value > 0 && value < 0.001 {
            return "<0.1%"
        }

        return String(format: "%.1f%%", value * 100)
    }
}

// MARK: - Histogram

struct HistogramView: View {
    let data: HistogramData

    var body: some View {
        ZStack(alignment: .topLeading) {
            PhotoscopeTheme.scopeFill
            Canvas { ctx, size in
                drawGuides(ctx, size)
                fillChannel(ctx, size, data.luma,  .white.opacity(0.22))
                fillChannel(ctx, size, data.red,   .red.opacity(0.50))
                fillChannel(ctx, size, data.green, .green.opacity(0.50))
                fillChannel(ctx, size, data.blue,  .blue.opacity(0.50))
            }
            scopeLabel("Histogram")
        }
    }

    private func drawGuides(_ ctx: GraphicsContext, _ size: CGSize) {
        for t in [0.25, 0.5, 0.75] {
            var p = Path()
            let x = size.width * t
            p.move(to: CGPoint(x: x, y: 0))
            p.addLine(to: CGPoint(x: x, y: size.height))
            ctx.stroke(p, with: .color(.white.opacity(0.07)), lineWidth: 0.5)
        }
    }

    private func fillChannel(_ ctx: GraphicsContext, _ size: CGSize,
                              _ vals: [Float], _ color: Color) {
        guard !vals.isEmpty else { return }
        let w = size.width / CGFloat(vals.count)
        var path = Path()
        path.move(to: CGPoint(x: 0, y: size.height))
        for (i, v) in vals.enumerated() {
            path.addLine(to: CGPoint(x: CGFloat(i) * w,
                                     y: size.height * (1 - CGFloat(v))))
        }
        path.addLine(to: CGPoint(x: size.width, y: size.height))
        path.closeSubpath()
        ctx.fill(path, with: .color(color))
    }
}

// MARK: - RGB Parade

struct RGBParadeView: View {
    let data: RGBParadeData

    var body: some View {
        ZStack(alignment: .topLeading) {
            PhotoscopeTheme.scopeFill
            Canvas { ctx, size in
                let tw = size.width / 3
                drawParade(ctx, ox: 0,      w: tw, h: size.height, cols: data.red,   color: .red)
                drawParade(ctx, ox: tw,     w: tw, h: size.height, cols: data.green, color: .green)
                drawParade(ctx, ox: tw * 2, w: tw, h: size.height, cols: data.blue,  color: .blue)

                // Column dividers
                for x in [tw, tw * 2] {
                    var d = Path()
                    d.move(to: CGPoint(x: x, y: 0))
                    d.addLine(to: CGPoint(x: x, y: size.height))
                    ctx.stroke(d, with: .color(.white.opacity(0.15)), lineWidth: 0.5)
                }
                // Channel labels
                ctx.draw(Text("R").font(.system(size: 7)).foregroundColor(.red),
                         at: CGPoint(x: 3, y: 8), anchor: .topLeading)
                ctx.draw(Text("G").font(.system(size: 7)).foregroundColor(.green),
                         at: CGPoint(x: tw + 3, y: 8), anchor: .topLeading)
                ctx.draw(Text("B").font(.system(size: 7)).foregroundColor(.blue),
                         at: CGPoint(x: tw * 2 + 3, y: 8), anchor: .topLeading)
            }
            scopeLabel("RGB Parade")
        }
    }

    private func drawParade(_ ctx: GraphicsContext,
                             ox: CGFloat, w: CGFloat, h: CGFloat,
                             cols: [RGBParadeData.Column], color: Color) {
        guard !cols.isEmpty else { return }
        let step = w / CGFloat(cols.count)
        var path = Path()
        for (i, col) in cols.enumerated() {
            let x = ox + CGFloat(i) * step + step / 2
            let yHi = h * (1 - CGFloat(col.max))
            let yLo = h * (1 - CGFloat(col.min))
            path.move(to: CGPoint(x: x, y: yHi))
            path.addLine(to: CGPoint(x: x, y: yLo))
        }
        ctx.stroke(path, with: .color(color.opacity(0.65)), lineWidth: max(1, step * 0.85))
    }
}

// MARK: - Vectorscope

struct VectorscopeView: View {
    let data: VectorscopeData

    var body: some View {
        ZStack(alignment: .topLeading) {
            PhotoscopeTheme.scopeFill
            Canvas { ctx, size in
                let cx = size.width / 2, cy = size.height / 2
                let r  = min(cx, cy) - 6

                // Graticule circles
                for f: CGFloat in [0.25, 0.5, 0.75, 1.0] {
                    let circle = Path(ellipseIn: CGRect(
                        x: cx - r * f, y: cy - r * f,
                        width: r * 2 * f, height: r * 2 * f))
                    ctx.stroke(circle, with: .color(.white.opacity(0.09)), lineWidth: 0.5)
                }
                // Crosshair
                var cross = Path()
                cross.move(to: CGPoint(x: cx - r, y: cy)); cross.addLine(to: CGPoint(x: cx + r, y: cy))
                cross.move(to: CGPoint(x: cx, y: cy - r)); cross.addLine(to: CGPoint(x: cx, y: cy + r))
                ctx.stroke(cross, with: .color(.white.opacity(0.09)), lineWidth: 0.5)

                // Skin-tone line — I-axis converted from B-Y/R-Y 123° to Cb/Cr scaling ≈ 128°
                // (sits between R at 108.6° and Yl at 170.8°, as expected)
                let skinA = 128.0 * Double.pi / 180
                var skinLine = Path()
                skinLine.move(to: CGPoint(x: cx, y: cy))
                skinLine.addLine(to: CGPoint(x: cx + r * cos(skinA), y: cy - r * sin(skinA)))
                ctx.stroke(skinLine, with: .color(.orange.opacity(0.25)), lineWidth: 0.5)

                // Hue target markers — angles derived from BT.709 Cb/Cr:
                // atan2(cr, cb) for each pure primary/secondary at full saturation.
                let targets: [(Double, String, Color)] = [
                    (108.6, "R",  .red),
                    ( 51.7, "Mg", .purple),
                    (350.8, "B",  .blue),
                    (288.6, "Cy", .cyan),
                    (231.7, "G",  .green),
                    (170.8, "Yl", .yellow)
                ]
                for (deg, lbl, col) in targets {
                    let a  = deg * Double.pi / 180
                    let tx = cx + (r + 10) * cos(a)
                    let ty = cy - (r + 10) * sin(a)
                    ctx.draw(
                        Text(lbl).font(.system(size: 7)).foregroundColor(col.opacity(0.7)),
                        at: CGPoint(x: tx, y: ty)
                    )
                }

                // Data points
                var dots = Path()
                for (cb, cr) in data.points {
                    let px = cx + CGFloat(cb) * r
                    let py = cy - CGFloat(cr) * r
                    dots.addEllipse(in: CGRect(x: px - 0.9, y: py - 0.9, width: 1.8, height: 1.8))
                }
                ctx.fill(dots, with: .color(.cyan.opacity(0.40)))
            }
            scopeLabel("Vectorscope")
        }
    }
}

// MARK: - Shared helper

private func scopeLabel(_ text: String) -> some View {
    Text(text)
        .font(.system(size: 7))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 4)
        .padding(.top, 3)
}
