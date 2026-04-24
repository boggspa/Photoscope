//
//  ScopesView.swift
//  Photoscope
//
//  Three scopes stacked vertically: Histogram · RGB Parade · Vectorscope.
//  All drawn via SwiftUI Canvas for zero-overhead rendering.

import SwiftUI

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
                .background(.bar)

            Divider()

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
            Color(white: 0.08)
            Text(label)
                .font(.system(size: 8))
                .foregroundStyle(.quaternary)
        }
        .frame(height: h)
    }
}

// MARK: - Histogram

struct HistogramView: View {
    let data: HistogramData

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color(white: 0.08)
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
            Color(white: 0.08)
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
            Color(white: 0.08)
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
