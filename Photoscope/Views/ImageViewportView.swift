//
//  ImageViewportView.swift
//  Photoscope
//

import SwiftUI
import CoreImage

struct ImageViewportView: View {
    @EnvironmentObject var appState: AppState

    @State private var scale:      CGFloat = 1
    @State private var baseScale:  CGFloat = 1
    @State private var offset:     CGSize  = .zero
    @State private var dragOrigin: CGSize  = .zero

    /// Before/after split view state.
    @State private var showSplit:  Bool    = false
    @State private var splitRatio: CGFloat = 0.5

    /// Red-tinted mask overlay image (recomputed when mask / selection changes).
    @State private var maskOverlayImage: CGImage?
    @State private var maskTask: Task<Void, Never>?

    var body: some View {
        ZStack {
            Color(white: 0.1).ignoresSafeArea()

            // Determine which image to show: processed (full), preview (while loading), or none
            let imageToShow = appState.processedImage ?? appState.previewImage
            let showLoadingIndicator = appState.previewImage != nil && appState.sourceImage == nil && appState.isProcessing

            if let cgImg = imageToShow {
                GeometryReader { geo in
                    ZStack {
                        // ── Processed/Preview image (always visible, full frame) ──────
                        Image(nsImage: NSImage(cgImage: cgImg, size: .zero))
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .scaleEffect(scale)
                            .offset(offset)
                            .frame(width: geo.size.width, height: geo.size.height)
                            .gesture(dragGesture)
                            .gesture(magnifyGesture)
                            .onTapGesture(count: 2) { resetView() }
                            .opacity(showLoadingIndicator ? 0.4 : 1.0)

                        // ── Before (transforms only) image — left half of split ────────
                        if showSplit, let src = appState.transformedImage ?? appState.previewImage {
                            Image(nsImage: NSImage(cgImage: src, size: .zero))
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .scaleEffect(scale)
                                .offset(offset)
                                .frame(width: geo.size.width, height: geo.size.height)
                                .mask(
                                    HStack(spacing: 0) {
                                        Rectangle()
                                            .frame(width: geo.size.width * splitRatio)
                                        Spacer()
                                    }
                                    .frame(width: geo.size.width, height: geo.size.height)
                                )
                                .allowsHitTesting(false)

                            // Split divider line + drag handle
                            Rectangle()
                                .fill(Color.white.opacity(0.85))
                                .frame(width: 1.5, height: geo.size.height)
                                .position(x: geo.size.width * splitRatio,
                                          y: geo.size.height / 2)
                                .shadow(color: .black.opacity(0.4), radius: 2)
                                .gesture(
                                    DragGesture(minimumDistance: 0,
                                                coordinateSpace: .named("viewport"))
                                        .onChanged { v in
                                            splitRatio = max(0.02, min(0.98,
                                                v.location.x / geo.size.width))
                                        }
                                )

                            // BEFORE / AFTER labels
                            let sx = geo.size.width * splitRatio
                            Group {
                                Text("BEFORE")
                                    .position(x: max(28, sx - 36), y: 14)
                                Text("AFTER")
                                    .position(x: min(geo.size.width - 24, sx + 36), y: 14)
                            }
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.white.opacity(0.75))
                            .padding(.horizontal, 3)
                            .shadow(color: .black.opacity(0.6), radius: 2)
                            .allowsHitTesting(false)
                        }

                        // ── Mask overlay ─────────────────────────────────────
                        if appState.showMaskOverlay, let maskImg = maskOverlayImage {
                            Image(nsImage: NSImage(cgImage: maskImg, size: .zero))
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .scaleEffect(scale)
                                .offset(offset)
                                .frame(width: geo.size.width, height: geo.size.height)
                                .allowsHitTesting(false)
                        }

                        // ── Mask drag handles ─────────────────────────────────
                        if appState.showMaskOverlay, appState.selectedLayer != nil {
                            let aspect  = CGFloat(cgImg.width) / CGFloat(cgImg.height)
                            let imgRect = imageRect(geo: geo, aspect: aspect)
                            MaskHandlesOverlay(imageRect: imgRect)
                        }

                        // ── Loading indicator (when preview is shown but full-res is loading) ──
                        if showLoadingIndicator {
                            VStack(spacing: 8) {
                                ProgressView().scaleEffect(1.0)
                                Text("Loading full resolution…")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(12)
                            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }
                .coordinateSpace(name: "viewport")

                // ── Before/After toggle — top centre ─────────────────────
                VStack {
                    HStack {
                        Spacer()
                        Button {
                            withAnimation(.easeInOut(duration: 0.15)) {
                                showSplit.toggle()
                                if !showSplit { splitRatio = 0.5 }
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "rectangle.split.2x1")
                                    .font(.system(size: 11))
                                Text(showSplit ? "Split" : "Before / After")
                                    .font(.system(size: 10))
                            }
                            .foregroundStyle(showSplit ? Color.accentColor : .primary)
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(.regularMaterial, in: Capsule())
                        Spacer()
                    }
                    .padding(.top, 8)
                    Spacer()
                }

                // ── Zoom HUD — bottom right ───────────────────────────────
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        zoomHUD.padding(12)
                    }
                }

            } else if appState.isProcessing {
                VStack(spacing: 10) {
                    ProgressView().scaleEffect(1.2)
                    Text("Loading…")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.system(size: 44))
                        .foregroundStyle(.quaternary)
                    Text("No image selected")
                        .font(.callout)
                        .foregroundStyle(.quaternary)
                }
            }
        }
        .clipped()
        .onChange(of: appState.showMaskOverlay)    { updateMaskOverlay() }
        .onChange(of: appState.selectedLayerID)    { updateMaskOverlay() }
        .onChange(of: appState.selectedLayer?.mask) { updateMaskOverlay() }
        .onChange(of: appState.imageVersion)        { if appState.showMaskOverlay { updateMaskOverlay() } }
    }

    // MARK: - Mask overlay

    private func updateMaskOverlay() {
        maskTask?.cancel()
        guard appState.showMaskOverlay,
              let layer  = appState.selectedLayer,
              let cgImg  = appState.processedImage
        else { maskOverlayImage = nil; return }

        let mask   = layer.mask
        let extent = CGRect(origin: .zero,
                            size: CGSize(width: cgImg.width, height: cgImg.height))

        maskTask = Task.detached(priority: .userInitiated) {
            let maskCI = LayerCompositor.renderMask(mask, extent: extent)

            // Convert grayscale mask → (R=1, G=0, B=0, A=luminance×0.55) red overlay
            let tinted = CIFilter(name: "CIColorMatrix", parameters: [
                kCIInputImageKey:    maskCI,
                "inputRVector":      CIVector(x: 0, y: 0, z: 0, w: 0),
                "inputGVector":      CIVector(x: 0, y: 0, z: 0, w: 0),
                "inputBVector":      CIVector(x: 0, y: 0, z: 0, w: 0),
                "inputAVector":      CIVector(x: 0.55, y: 0, z: 0, w: 0),
                "inputBiasVector":   CIVector(x: 1.0,  y: 0, z: 0, w: 0)
            ])?.outputImage ?? maskCI

            guard !Task.isCancelled else { return }
            let result = ImageProcessor.ciContext.createCGImage(
                tinted, from: extent,
                format: .RGBA8,
                colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!)

            await MainActor.run {
                guard !Task.isCancelled else { return }
                self.maskOverlayImage = result
            }
        }
    }

    // MARK: - Image rect helper

    /// Returns the CGRect (in GeometryReader coordinates) where the fitted+scaled+offset image lives.
    func imageRect(geo: GeometryProxy, aspect: CGFloat) -> CGRect {
        let frameAspect = geo.size.width / geo.size.height
        let fittedW: CGFloat
        let fittedH: CGFloat
        if aspect > frameAspect {
            fittedW = geo.size.width
            fittedH = geo.size.width / aspect
        } else {
            fittedH = geo.size.height
            fittedW = geo.size.height * aspect
        }
        let scaledW = fittedW * scale
        let scaledH = fittedH * scale
        return CGRect(
            x: (geo.size.width  - scaledW) / 2 + offset.width,
            y: (geo.size.height - scaledH) / 2 + offset.height,
            width:  scaledW,
            height: scaledH
        )
    }

    // MARK: - Gestures

    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { v in
                offset = CGSize(
                    width:  dragOrigin.width  + v.translation.width,
                    height: dragOrigin.height + v.translation.height
                )
            }
            .onEnded { _ in dragOrigin = offset }
    }

    private var magnifyGesture: some Gesture {
        MagnificationGesture()
            .onChanged { v in scale = max(0.05, baseScale * v) }
            .onEnded   { _ in baseScale = scale }
    }

    // MARK: - Zoom controls

    private var zoomHUD: some View {
        HStack(spacing: 6) {
            Button { zoom(by: 1 / 1.5) } label: { Image(systemName: "minus.magnifyingglass") }
            Text("\(Int(scale * 100))%")
                .font(.caption.monospacedDigit())
                .frame(width: 38)
            Button { zoom(by: 1.5) } label: { Image(systemName: "plus.magnifyingglass") }
            Divider().frame(height: 14)
            Button { resetView() } label: { Image(systemName: "arrow.uturn.backward") }
                .help("Reset zoom (double-click image)")
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
    }

    private func zoom(by factor: CGFloat) {
        withAnimation(.easeInOut(duration: 0.15)) {
            scale = max(0.05, min(20, scale * factor))
            baseScale = scale
        }
    }

    private func resetView() {
        withAnimation(.spring(duration: 0.25)) {
            scale = 1; baseScale = 1
            offset = .zero; dragOrigin = .zero
        }
    }
}

// MARK: - Mask drag handles

private struct MaskHandlesOverlay: View {
    @EnvironmentObject var appState: AppState
    let imageRect: CGRect

    var body: some View {
        if let layer = appState.selectedLayer {
            let p     = layer.mask.params
            let start = imageRect.viewportPoint(p.startPoint)
            let end   = imageRect.viewportPoint(p.endPoint)

            ZStack {
                // Dashed line between handles
                Path { path in
                    path.move(to: start)
                    path.addLine(to: end)
                }
                .stroke(
                    Color.white.opacity(0.55),
                    style: StrokeStyle(lineWidth: 1, dash: [5, 4])
                )

                // Start point handle (white)
                MaskHandle(position: start, color: .white) { newPt in
                    var updated = layer
                    updated.mask.params.startPoint = imageRect.normalizedPoint(newPt)
                    appState.selectedLayer = updated
                }

                // End point handle (accent)
                MaskHandle(position: end, color: Color.accentColor) { newPt in
                    var updated = layer
                    updated.mask.params.endPoint = imageRect.normalizedPoint(newPt)
                    appState.selectedLayer = updated
                }
            }
        }
    }
}

private struct MaskHandle: View {
    let position: CGPoint
    let color:    Color
    let onDrag:   (CGPoint) -> Void

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 14, height: 14)
            .overlay(Circle().stroke(Color.black.opacity(0.35), lineWidth: 1))
            .shadow(color: .black.opacity(0.45), radius: 2.5, x: 0, y: 1)
            .position(position)
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .named("viewport"))
                    .onChanged { v in onDrag(v.location) }
            )
    }
}

// MARK: - CGRect helpers for normalised ↔ viewport coordinate conversion

extension CGRect {
    /// Convert a normalised image point (0–1, top-left origin) to viewport coords.
    func viewportPoint(_ norm: CGPoint) -> CGPoint {
        CGPoint(x: minX + norm.x * width, y: minY + norm.y * height)
    }

    /// Convert a viewport point back to normalised image coords, clamped 0–1.
    func normalizedPoint(_ pt: CGPoint) -> CGPoint {
        CGPoint(
            x: max(0, min(1, (pt.x - minX) / width)),
            y: max(0, min(1, (pt.y - minY) / height))
        )
    }
}
