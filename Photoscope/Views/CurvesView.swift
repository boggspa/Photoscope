//
//  CurvesView.swift
//  Photoscope
//
//  RGBW tone-curve editor.  All four channels are shown simultaneously;
//  tap/drag on the canvas to add and reposition points, drag a point
//  off the top or bottom edge to delete it (minimum 2 points remain).

import SwiftUI

// MARK: - Channel identifier

enum CurveChannelID: CaseIterable, Identifiable {
    case master, red, green, blue
    var id: Self { self }

    var label: String {
        switch self { case .master: "W"; case .red: "R"; case .green: "G"; case .blue: "B" }
    }

    var color: Color {
        switch self {
        case .master: .white
        case .red:    Color(red: 1, green: 0.3, blue: 0.3)
        case .green:  Color(red: 0.3, green: 0.9, blue: 0.3)
        case .blue:   Color(red: 0.4, green: 0.6, blue: 1.0)
        }
    }

    func channel(in c: CurveAdjustments) -> CurveChannel {
        switch self { case .master: c.master; case .red: c.red; case .green: c.green; case .blue: c.blue }
    }

    func set(_ ch: CurveChannel, in c: inout CurveAdjustments) {
        switch self { case .master: c.master = ch; case .red: c.red = ch; case .green: c.green = ch; case .blue: c.blue = ch }
    }
}

// MARK: - Section wrapper (collapsible)

struct CurvesSection: View {
    @Binding var curves: CurveAdjustments
    @State private var expanded     = true
    @State private var activeID: CurveChannelID = .master

    var body: some View {
        VStack(spacing: 0) {
            // ── Header ────────────────────────────────────────────────────
            Button {
                withAnimation(.easeInOut(duration: 0.18)) { expanded.toggle() }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: expanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundStyle(.tertiary)
                    Text("Curves")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.tertiary)
                    if !curves.isIdentity {
                        Circle().fill(Color.accentColor).frame(width: 5, height: 5)
                    }
                    Spacer()
                    // Preserve Luma toggle
                    if expanded {
                        Toggle("Luma", isOn: $curves.preserveLuma)
                            .toggleStyle(.checkbox)
                            .font(.system(size: 9))
                            .foregroundStyle(.secondary)
                    }
                    if !curves.isIdentity {
                        Button("Reset") {
                            withAnimation {
                                curves.master.reset(); curves.red.reset()
                                curves.green.reset();  curves.blue.reset()
                                curves.preserveLuma = false
                            }
                        }
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.top, 8)
                .padding(.bottom, expanded ? 4 : 6)
            }
            .buttonStyle(.plain)

            if expanded {
                VStack(spacing: 6) {
                    // ── Channel selector ──────────────────────────────────
                    HStack(spacing: 0) {
                        ForEach(CurveChannelID.allCases) { chID in
                            let ch = chID.channel(in: curves)
                            HStack(spacing: 3) {
                                // Channel tab
                                Button {
                                    activeID = chID
                                } label: {
                                    Text(chID.label)
                                        .font(.system(size: 10, weight: .semibold))
                                        .frame(width: 18, height: 18)
                                        .foregroundStyle(activeID == chID ? chID.color : Color.secondary)
                                        .background(
                                            RoundedRectangle(cornerRadius: 3)
                                                .fill(activeID == chID
                                                      ? chID.color.opacity(0.18)
                                                      : Color.clear)
                                        )
                                }
                                .buttonStyle(.plain)

                                // Eye toggle
                                Button {
                                    var updated = ch
                                    updated.enabled.toggle()
                                    var c = curves
                                    chID.set(updated, in: &c)
                                    curves = c
                                } label: {
                                    Image(systemName: ch.enabled ? "eye" : "eye.slash")
                                        .font(.system(size: 8))
                                        .foregroundStyle(ch.enabled ? chID.color : Color.secondary.opacity(0.3))
                                }
                                .buttonStyle(.plain)

                                // Reset this channel
                                if !ch.isIdentity {
                                    Button {
                                        var c = curves; var updated = ch
                                        updated.reset(); chID.set(updated, in: &c); curves = c
                                    } label: {
                                        Image(systemName: "arrow.counterclockwise")
                                            .font(.system(size: 7))
                                            .foregroundStyle(.tertiary)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 4)

                            if chID != .blue { Divider().frame(height: 14) }
                        }
                    }
                    .padding(.horizontal, 8)

                    // ── Canvas ────────────────────────────────────────────
                    CurveCanvas(curves: $curves, activeID: activeID)
                        .frame(height: 160)
                        .padding(.horizontal, 8)
                        .padding(.bottom, 6)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }
}

// MARK: - Canvas

private struct CurveCanvas: View {
    @Binding var curves: CurveAdjustments
    let activeID: CurveChannelID

    @State private var dragIndex: Int?  = nil
    @State private var canvasSize: CGSize = CGSize(width: 1, height: 1)

    // The active channel's points (convenience)
    private var activeChannel: CurveChannel { activeID.channel(in: curves) }

    var body: some View {
        GeometryReader { geo in
            Canvas { ctx, size in
                drawBackground(ctx, size)
                // Back-to-front: blue, green, red, master (active on top)
                let order: [CurveChannelID] = [.blue, .green, .red, .master]
                    .filter { $0 != activeID }
                for chID in order {
                    let ch = chID.channel(in: curves)
                    if ch.enabled { drawCurve(ctx, size, ch.points, chID.color, lineWidth: 1, alpha: 0.35) }
                }
                // Active channel on top — full opacity, thicker
                if activeChannel.enabled {
                    drawCurve(ctx, size, activeChannel.points, activeID.color, lineWidth: 1.5, alpha: 1.0)
                }
                // Control point handles for active channel
                drawHandles(ctx, size, activeChannel.points, activeID.color)
            }
            .background(Color(white: 0.1))
            .clipShape(RoundedRectangle(cornerRadius: 5))
            .onAppear { canvasSize = geo.size }
            .onChange(of: geo.size) { canvasSize = geo.size }
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .local)
                    .onChanged { v in onDrag(v, size: geo.size) }
                    .onEnded   { v in onDragEnd(v, size: geo.size) }
            )
        }
    }

    // MARK: Drawing helpers

    private func drawBackground(_ ctx: GraphicsContext, _ size: CGSize) {
        // Fill
        ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(white: 0.1)))

        // Grid lines at 25%, 50%, 75%
        var gridPath = Path()
        for t in [0.25, 0.5, 0.75] as [CGFloat] {
            gridPath.move(to:    CGPoint(x: t * size.width, y: 0))
            gridPath.addLine(to: CGPoint(x: t * size.width, y: size.height))
            gridPath.move(to:    CGPoint(x: 0, y: t * size.height))
            gridPath.addLine(to: CGPoint(x: size.width, y: t * size.height))
        }
        ctx.stroke(gridPath, with: .color(Color(white: 0.22)), lineWidth: 0.5)

        // Identity line
        var idPath = Path()
        idPath.move(to:    CGPoint(x: 0, y: size.height))
        idPath.addLine(to: CGPoint(x: size.width, y: 0))
        ctx.stroke(idPath, with: .color(Color(white: 0.3)), lineWidth: 0.75)
    }

    private func drawCurve(_ ctx: GraphicsContext, _ size: CGSize,
                           _ points: [CurvePoint], _ color: Color,
                           lineWidth: CGFloat, alpha: CGFloat) {
        guard points.count >= 2 else { return }
        let spline = ImageProcessor.CurveSpline(points)
        let steps  = 120
        var path   = Path()
        for i in 0...steps {
            let t  = Float(i) / Float(steps)
            let y  = spline.eval(t)
            let pt = canvasPt(x: CGFloat(t), y: CGFloat(y), size: size)
            i == 0 ? path.move(to: pt) : path.addLine(to: pt)
        }
        ctx.stroke(path, with: .color(color.opacity(alpha)), lineWidth: lineWidth)
    }

    private func drawHandles(_ ctx: GraphicsContext, _ size: CGSize,
                             _ points: [CurvePoint], _ color: Color) {
        for pt in points {
            let cp = canvasPt(x: pt.x, y: pt.y, size: size)
            let r: CGFloat = 4
            let dot = Path(ellipseIn: CGRect(x: cp.x-r, y: cp.y-r, width: r*2, height: r*2))
            ctx.fill(dot, with: .color(color))
            ctx.stroke(dot, with: .color(.black.opacity(0.5)), lineWidth: 1)
        }
    }

    // MARK: Coordinate helpers

    /// Curve (0–1, y up) → Canvas pixel (y down)
    private func canvasPt(x: CGFloat, y: CGFloat, size: CGSize) -> CGPoint {
        CGPoint(x: x * size.width, y: (1 - y) * size.height)
    }

    /// Canvas pixel → curve (0–1, clamped)
    private func curvePoint(from loc: CGPoint, size: CGSize) -> CurvePoint {
        CurvePoint(
            x: max(0, min(1, Double(loc.x / size.width))),
            y: max(0, min(1, Double(1 - loc.y / size.height)))
        )
    }

    /// Canvas pixel → curve y only (unclamped, for deletion detection)
    private func rawY(from loc: CGPoint, size: CGSize) -> Double {
        Double(1 - loc.y / size.height)
    }

    /// Index of the nearest point within hitRadius pt, or nil.
    private func nearestIndex(to loc: CGPoint, size: CGSize, hitRadius: CGFloat = 14) -> Int? {
        let pts = activeChannel.points
        var best: (dist: CGFloat, idx: Int)? = nil
        for (i, p) in pts.enumerated() {
            let cp   = canvasPt(x: p.x, y: p.y, size: size)
            let dist = hypot(cp.x - loc.x, cp.y - loc.y)
            if dist < hitRadius, (best == nil || dist < best!.dist) {
                best = (dist, i)
            }
        }
        return best?.idx
    }

    // MARK: Gesture handlers

    private func onDrag(_ value: DragGesture.Value, size: CGSize) {
        var ch = activeChannel

        if dragIndex == nil {
            // First event: grab existing or create new point
            if let idx = nearestIndex(to: value.startLocation, size: size) {
                dragIndex = idx
            } else {
                let newPt = curvePoint(from: value.startLocation, size: size)
                // Insert sorted by x
                let insertAt = ch.points.firstIndex(where: { $0.x > newPt.x }) ?? ch.points.count
                ch.points.insert(newPt, at: insertAt)
                dragIndex = insertAt
                write(ch)
            }
        }

        guard let idx = dragIndex else { return }
        // Move the point (y unclamped so dragging off edge feels natural)
        let newX  = max(0, min(1, Double(value.location.x / size.width)))
        let newY  = rawY(from: value.location, size: size)   // may be outside 0–1
        ch.points[idx].x = newX
        ch.points[idx].y = newY
        write(ch)
    }

    private func onDragEnd(_ value: DragGesture.Value, size: CGSize) {
        guard let idx = dragIndex else { dragIndex = nil; return }
        var ch = activeChannel

        let finalY = rawY(from: value.location, size: size)
        if (finalY < -0.12 || finalY > 1.12), ch.points.count > 2 {
            // Dragged off the edge — delete
            ch.points.remove(at: idx)
        } else {
            // Clamp y and re-sort by x
            ch.points[idx].y = max(0, min(1, finalY))
        }
        // Sort by x (endpoint x values are pinned to avoid crossing)
        ch.points.sort { $0.x < $1.x }
        write(ch)
        dragIndex = nil
    }

    private func write(_ ch: CurveChannel) {
        var c = curves
        activeID.set(ch, in: &c)
        curves = c
    }
}
