//
//  ImageViewportView.swift
//  Photoscope
//

import SwiftUI
import CoreImage
import AppKit

struct ImageViewportView: View {
    @EnvironmentObject var appState: AppState

    @State private var scale:      CGFloat = 1
    @State private var baseScale:  CGFloat = 1
    @State private var offset:     CGSize  = .zero
    @State private var dragOrigin: CGSize  = .zero

    /// Before/after split view state.
    @State private var showSplit:  Bool    = false
    @State private var splitRatio: CGFloat = 0.5

    /// Local culling reference snapshot for quick viewport comparisons.
    @State private var referenceImage: CGImage?
    @State private var referenceName:  String = "Reference"
    @State private var showReferenceCompare: Bool = false

    /// Red-tinted mask overlay image (recomputed when mask / selection changes).
    @State private var maskOverlayImage: CGImage?
    @State private var maskTask: Task<Void, Never>?

    /// One-shot white-balance sampling mode, entered from the color panel.
    @State private var isWhiteBalancePickMode = false

    var body: some View {
        ZStack {
            PhotoscopeTheme.viewportBackground
                .ignoresSafeArea()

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
                            .proGlassPanel(cornerRadius: 10)
                        }

                        // ── Compact culling reference compare overlay ────────────────
                        if showReferenceCompare, let referenceImage {
                            ReferenceCompareOverlay(
                                referenceImage: referenceImage,
                                currentImage: cgImg,
                                referenceName: referenceName,
                                currentName: appState.selectedPhoto?.url.deletingPathExtension().lastPathComponent ?? "Current",
                                onClose: {
                                    withAnimation(.easeInOut(duration: 0.16)) {
                                        showReferenceCompare = false
                                    }
                                }
                            )
                            .padding(18)
                            .frame(width: geo.size.width, height: geo.size.height, alignment: .topTrailing)
                            .transition(.opacity.combined(with: .scale(scale: 0.97, anchor: .topTrailing)))
                            .allowsHitTesting(true)
                        }

                        if isWhiteBalancePickMode {
                            WhiteBalancePickOverlay()
                                .frame(width: geo.size.width, height: geo.size.height)
                                .contentShape(Rectangle())
                                .gesture(
                                    DragGesture(minimumDistance: 0, coordinateSpace: .named("viewport"))
                                        .onEnded { value in
                                            sampleWhiteBalance(at: value.location, in: geo.size, image: cgImg)
                                        }
                                )
                                .transition(.opacity)
                        }
                    }
                }
                .coordinateSpace(name: "viewport")

                // ── Workspace mode rail — top centre ─────────────────────
                VStack {
                    HStack {
                        Spacer()
                        WorkspaceTopRail()
                        Spacer()
                    }
                    .padding(.top, 10)
                    Spacer()
                }

                // ── Culling reference controls — top right ────────────────
                VStack {
                    HStack {
                        Spacer()
                        ReferenceControlPill(
                            hasReference: referenceImage != nil,
                            isShowingCompare: showReferenceCompare,
                            canPinReference: appState.processedImage != nil,
                            onPinReference: {
                                guard let processed = appState.processedImage else { return }
                                withAnimation(.easeInOut(duration: 0.16)) {
                                    referenceImage = processed
                                    referenceName = appState.selectedPhoto?.url.deletingPathExtension().lastPathComponent ?? "Reference"
                                    showReferenceCompare = true
                                }
                            },
                            onToggleCompare: {
                                guard referenceImage != nil else { return }
                                withAnimation(.easeInOut(duration: 0.16)) {
                                    showReferenceCompare.toggle()
                                }
                            },
                            onClearReference: {
                                withAnimation(.easeInOut(duration: 0.16)) {
                                    referenceImage = nil
                                    showReferenceCompare = false
                                    referenceName = "Reference"
                                }
                            }
                        )
                    }
                    .padding(.top, 12)
                    .padding(.trailing, 18)
                    Spacer()
                }

                // ── Floating viewport dock ────────────────────────────────
                VStack {
                    Spacer()
                    ViewportControlDock(
                        showSplit: showSplit,
                        scale: scale,
                        hasLayer: appState.selectedLayer != nil,
                        showMask: appState.showMaskOverlay,
                        isProcessing: appState.isProcessing,
                        onToggleSplit: {
                            withAnimation(.easeInOut(duration: 0.15)) {
                                showSplit.toggle()
                                if !showSplit { splitRatio = 0.5 }
                            }
                        },
                        onFit: { resetView() },
                        onActualSize: {
                            withAnimation(.easeInOut(duration: 0.15)) {
                                scale = 1
                                baseScale = 1
                                offset = .zero
                            }
                        },
                        onToggleMask: { appState.showMaskOverlay.toggle() }
                    )
                    .padding(.horizontal, 26)
                    .padding(.bottom, 18)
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
                        .foregroundStyle(PhotoscopeTheme.textTertiary)
                    Text("No image selected")
                        .font(.callout)
                        .foregroundStyle(PhotoscopeTheme.textTertiary)
                }
                .padding(22)
                .proGlassPanel(cornerRadius: 18)
            }
        }
        .clipped()
        .onChange(of: appState.showMaskOverlay)    { updateMaskOverlay() }
        .onChange(of: appState.selectedLayerID)    { updateMaskOverlay() }
        .onChange(of: appState.selectedLayer?.mask) { updateMaskOverlay() }
        .onChange(of: appState.imageVersion)        { if appState.showMaskOverlay { updateMaskOverlay() } }
        .onReceive(NotificationCenter.default.publisher(for: .photoscopeWhiteBalancePickRequested)) { _ in
            withAnimation(.easeInOut(duration: 0.15)) {
                isWhiteBalancePickMode.toggle()
            }
        }
    }

    // MARK: - White balance picker

    private func sampleWhiteBalance(at location: CGPoint, in viewportSize: CGSize, image: CGImage) {
        let aspect = CGFloat(image.width) / CGFloat(image.height)
        let baseRect = fittedImageRect(in: viewportSize, aspect: aspect)
        let displayedRect = CGRect(
            x: baseRect.midX - (baseRect.width * scale / 2) + offset.width,
            y: baseRect.midY - (baseRect.height * scale / 2) + offset.height,
            width: baseRect.width * scale,
            height: baseRect.height * scale
        )

        guard displayedRect.contains(location) else {
            withAnimation(.easeInOut(duration: 0.15)) {
                isWhiteBalancePickMode = false
            }
            return
        }

        let normalizedX = (location.x - displayedRect.minX) / displayedRect.width
        let normalizedY = (location.y - displayedRect.minY) / displayedRect.height
        let pixelX = Int((normalizedX * CGFloat(image.width)).rounded())
        let pixelY = Int((normalizedY * CGFloat(image.height)).rounded())

        guard let sample = averageColor(aroundX: pixelX, y: pixelY, in: image) else {
            withAnimation(.easeInOut(duration: 0.15)) {
                isWhiteBalancePickMode = false
            }
            return
        }

        var adjustments = appState.activeAdjustments
        let currentWB = adjustments.whiteBalance
        let currentTint = adjustments.tint

        let redBlueBias = sample.blue - sample.red
        let greenMagentaBias = sample.green - ((sample.red + sample.blue) * 0.5)
        let wbDelta = max(-900, min(900, redBlueBias * 2200))
        let tintDelta = max(-35, min(35, greenMagentaBias * 90))

        adjustments.whiteBalance = max(2000, min(12000, currentWB + wbDelta))
        adjustments.tint = max(-150, min(150, currentTint + tintDelta))
        appState.activeAdjustments = adjustments

        withAnimation(.easeInOut(duration: 0.15)) {
            isWhiteBalancePickMode = false
        }
    }

    private func averageColor(aroundX x: Int, y: Int, in image: CGImage) -> (red: Double, green: Double, blue: Double)? {
        let bitmap = NSBitmapImageRep(cgImage: image)
        let radius = 4
        var red = 0.0
        var green = 0.0
        var blue = 0.0
        var count = 0.0

        for sampleY in max(0, y - radius)...min(image.height - 1, y + radius) {
            for sampleX in max(0, x - radius)...min(image.width - 1, x + radius) {
                guard let color = bitmap.colorAt(x: sampleX, y: sampleY)?.usingColorSpace(.deviceRGB) else { continue }
                red += Double(color.redComponent)
                green += Double(color.greenComponent)
                blue += Double(color.blueComponent)
                count += 1
            }
        }

        guard count > 0 else { return nil }
        return (red / count, green / count, blue / count)
    }

    private func fittedImageRect(in viewportSize: CGSize, aspect: CGFloat) -> CGRect {
        let viewportAspect = viewportSize.width / max(viewportSize.height, 1)
        let size: CGSize

        if viewportAspect > aspect {
            size = CGSize(width: viewportSize.height * aspect, height: viewportSize.height)
        } else {
            size = CGSize(width: viewportSize.width, height: viewportSize.width / aspect)
        }

        return CGRect(
            x: (viewportSize.width - size.width) / 2,
            y: (viewportSize.height - size.height) / 2,
            width: size.width,
            height: size.height
        )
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

private struct WhiteBalancePickOverlay: View {
    var body: some View {
        ZStack {
            Color.black.opacity(0.08)

            VStack(spacing: 8) {
                Image(systemName: "eyedropper.halffull")
                    .font(.system(size: 18, weight: .semibold))
                Text("Click a neutral area")
                    .font(.system(size: 12, weight: .semibold))
                Text("Samples the displayed image and nudges WB + Tint")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .proGlassPanel(cornerRadius: 14)
        }
        .foregroundStyle(.white)
    }
}

// MARK: - Culling reference compare

private struct ReferenceControlPill: View {
    let hasReference: Bool
    let isShowingCompare: Bool
    let canPinReference: Bool
    let onPinReference: () -> Void
    let onToggleCompare: () -> Void
    let onClearReference: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Button(action: onPinReference) {
                Label(hasReference ? "Update Ref" : "Pin Ref", systemImage: hasReference ? "pin.fill" : "pin")
                    .labelStyle(.titleAndIcon)
            }
            .disabled(!canPinReference)
            .help("Pin the current processed image as the culling reference")

            Button(action: onToggleCompare) {
                Label(isShowingCompare ? "Hide" : "Compare", systemImage: "rectangle.split.2x1")
                    .labelStyle(.titleAndIcon)
            }
            .disabled(!hasReference)
            .help("Show or hide the reference compare overlay")

            if hasReference {
                Button(action: onClearReference) {
                    Image(systemName: "xmark")
                }
                .help("Clear pinned reference")
            }
        }
        .font(.system(size: 11, weight: .semibold))
        .buttonStyle(.plain)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .proGlassPanel(cornerRadius: 14)
        .opacity(canPinReference || hasReference ? 1 : 0.55)
    }
}

private struct ReferenceCompareOverlay: View {
    let referenceImage: CGImage
    let currentImage: CGImage
    let referenceName: String
    let currentName: String
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Label("Culling Compare", systemImage: "pin.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(PhotoscopeTheme.textPrimary)

                Spacer()

                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                }
                .buttonStyle(.plain)
                .foregroundStyle(PhotoscopeTheme.textSecondary)
            }

            HStack(spacing: 10) {
                compareTile(title: "REFERENCE", name: referenceName, image: referenceImage)
                compareTile(title: "CURRENT", name: currentName, image: currentImage)
            }
        }
        .padding(12)
        .frame(width: 360)
        .proGlassPanel(cornerRadius: 18)
        .shadow(color: .black.opacity(0.28), radius: 22, x: 0, y: 14)
    }

    private func compareTile(title: String, name: String, image: CGImage) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack(alignment: .bottomLeading) {
                Image(nsImage: NSImage(cgImage: image, size: .zero))
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 160, height: 118)
                    .background(Color.black.opacity(0.28), in: RoundedRectangle(cornerRadius: 10))
                    .clipShape(RoundedRectangle(cornerRadius: 10))

                Text(title)
                    .font(.system(size: 8, weight: .black))
                    .tracking(0.8)
                    .foregroundStyle(.white.opacity(0.82))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(Color.black.opacity(0.45), in: Capsule())
                    .padding(6)
            }

            Text(name)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(PhotoscopeTheme.textSecondary)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(width: 160, alignment: .leading)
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
