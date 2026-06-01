//
//  PhotoscopeTheme.swift
//  Photoscope
//
//  Dark glassmorphic pro-app theme tokens and reusable chrome.

import SwiftUI

enum PhotoscopeTheme {
    static let accent = Color(red: 0.0, green: 0.46, blue: 1.0)
    static let accentStrong = Color(red: 0.10, green: 0.56, blue: 1.0)
    static let accentMuted = Color(red: 0.05, green: 0.28, blue: 0.48)

    static let windowBase = Color(red: 0.012, green: 0.014, blue: 0.018)
    static let workspaceBase = Color(red: 0.020, green: 0.024, blue: 0.032)
    static let panelFill = Color(red: 0.030, green: 0.034, blue: 0.044)
    static let panelFillRaised = Color(red: 0.050, green: 0.054, blue: 0.068)
    static let controlFill = Color.white.opacity(0.055)
    static let controlFillHover = Color.white.opacity(0.085)
    static let headerFill = Color.white.opacity(0.040)
    static let scopeFill = Color(red: 0.025, green: 0.029, blue: 0.037)

    static let textPrimary = Color.white.opacity(0.88)
    static let textSecondary = Color.white.opacity(0.58)
    static let textTertiary = Color.white.opacity(0.36)
    static let hairline = Color.white.opacity(0.085)
    static let hairlineStrong = Color.white.opacity(0.145)
    static let shadow = Color.black.opacity(0.42)

    static let panelCorner: CGFloat = 14
    static let cardCorner: CGFloat = 9
    static let controlCorner: CGFloat = 7

    static var appBackground: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.030, green: 0.032, blue: 0.050),
                    Color(red: 0.010, green: 0.012, blue: 0.016),
                    Color(red: 0.006, green: 0.008, blue: 0.012)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [
                    Color(red: 0.04, green: 0.08, blue: 0.14).opacity(0.42),
                    Color.clear
                ],
                center: .topTrailing,
                startRadius: 20,
                endRadius: 780
            )
        }
    }

    static var viewportBackground: some View {
        LiquidGlassViewportBackground()
    }
}

extension View {
    func proGlassPanel(cornerRadius: CGFloat = PhotoscopeTheme.panelCorner) -> some View {
        background(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(PhotoscopeTheme.panelFill.opacity(0.78))
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        )
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(PhotoscopeTheme.hairline, lineWidth: 0.8)
        )
        .shadow(color: PhotoscopeTheme.shadow, radius: 18, x: 0, y: 12)
    }

    func proCard(cornerRadius: CGFloat = PhotoscopeTheme.cardCorner) -> some View {
        background(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(PhotoscopeTheme.controlFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(PhotoscopeTheme.hairline, lineWidth: 0.7)
        )
    }
}

struct HairlineDivider: View {
    var body: some View {
        Rectangle()
            .fill(PhotoscopeTheme.hairline)
            .frame(height: 0.6)
    }
}

struct LiquidGlassViewportBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.026, green: 0.031, blue: 0.043),
                    Color(red: 0.010, green: 0.014, blue: 0.020),
                    Color.black.opacity(0.96)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [
                    Color(red: 0.00, green: 0.40, blue: 0.88).opacity(0.20),
                    Color(red: 0.00, green: 0.16, blue: 0.34).opacity(0.10),
                    Color.clear
                ],
                center: .center,
                startRadius: 40,
                endRadius: 760
            )

            RadialGradient(
                colors: [
                    Color(red: 0.35, green: 0.18, blue: 0.70).opacity(0.13),
                    Color.clear
                ],
                center: .bottomTrailing,
                startRadius: 80,
                endRadius: 900
            )

            LiquidGlassBlob(color: Color(red: 0.0, green: 0.42, blue: 1.0).opacity(0.16), width: 560, height: 220)
                .offset(x: -280, y: -180)
            LiquidGlassBlob(color: Color(red: 0.0, green: 0.78, blue: 1.0).opacity(0.10), width: 420, height: 180)
                .offset(x: 320, y: 140)
            LiquidGlassBlob(color: Color(red: 0.45, green: 0.30, blue: 0.86).opacity(0.12), width: 520, height: 160)
                .offset(x: 120, y: -260)

            LinearGradient(
                colors: [
                    Color.white.opacity(0.060),
                    Color.clear,
                    Color.white.opacity(0.025)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .blendMode(.screen)

            Rectangle()
                .fill(.ultraThinMaterial)
                .opacity(0.24)

            Rectangle()
                .strokeBorder(PhotoscopeTheme.hairline.opacity(0.65), lineWidth: 0.6)
                .padding(1)
        }
        .compositingGroup()
    }
}

private struct LiquidGlassBlob: View {
    let color: Color
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        Capsule(style: .continuous)
            .fill(color)
            .frame(width: width, height: height)
            .blur(radius: 72)
            .blendMode(.screen)
    }
}

struct ProToolbarButton: View {
    let title: String
    let systemImage: String
    var isActive: Bool = false
    var action: () -> Void = {}

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: systemImage)
                    .font(.system(size: 10, weight: .semibold))
                Text(title)
                    .font(.system(size: 10, weight: .semibold))
            }
            .foregroundStyle(isActive ? Color.white.opacity(0.95) : PhotoscopeTheme.textSecondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                Capsule(style: .continuous)
                    .fill(isActive ? PhotoscopeTheme.accent.opacity(0.20) : PhotoscopeTheme.controlFill)
            )
            .overlay(
                Capsule(style: .continuous)
                    .stroke(isActive ? PhotoscopeTheme.accent.opacity(0.55) : PhotoscopeTheme.hairline, lineWidth: 0.8)
            )
        }
        .buttonStyle(.plain)
    }
}

struct ProToolbarBadge: View {
    let title: String
    let systemImage: String
    var isActive: Bool = false
    var tint: Color = PhotoscopeTheme.accent

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: systemImage)
                .font(.system(size: 10, weight: .semibold))
            Text(title)
                .font(.system(size: 10, weight: .semibold))
        }
        .foregroundStyle(isActive ? Color.white.opacity(0.95) : PhotoscopeTheme.textSecondary)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            Capsule(style: .continuous)
                .fill(isActive ? tint.opacity(0.20) : PhotoscopeTheme.controlFill)
        )
        .overlay(
            Capsule(style: .continuous)
                .stroke(isActive ? tint.opacity(0.55) : PhotoscopeTheme.hairline, lineWidth: 0.8)
        )
    }
}

struct ProIconButton: View {
    let systemImage: String
    var title: String?
    var isActive: Bool = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: systemImage)
                    .font(.system(size: 11, weight: .semibold))
                if let title {
                    Text(title)
                        .font(.system(size: 10, weight: .semibold))
                }
            }
            .foregroundStyle(isActive ? Color.white.opacity(0.95) : PhotoscopeTheme.textSecondary)
            .frame(minWidth: title == nil ? 28 : 0, minHeight: 28)
            .padding(.horizontal, title == nil ? 0 : 9)
            .background(
                RoundedRectangle(cornerRadius: PhotoscopeTheme.controlCorner, style: .continuous)
                    .fill(isActive ? PhotoscopeTheme.accent.opacity(0.24) : PhotoscopeTheme.controlFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: PhotoscopeTheme.controlCorner, style: .continuous)
                    .stroke(isActive ? PhotoscopeTheme.accent.opacity(0.55) : PhotoscopeTheme.hairline, lineWidth: 0.7)
            )
        }
        .buttonStyle(.plain)
    }
}

struct WorkspaceTopRail: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        HStack(spacing: 4) {
            ProToolbarBadge(
                title: libraryStatusTitle,
                systemImage: "rectangle.stack",
                isActive: appState.selectedPhoto != nil
            )

            ProToolbarBadge(
                title: decodeStatusTitle,
                systemImage: "camera.aperture",
                isActive: appState.selectedPhoto?.isRAW == true,
                tint: decodeStatusTint
            )

            ProToolbarBadge(
                title: layerStatusTitle,
                systemImage: "square.3.layers.3d",
                isActive: !appState.correctionLayers.isEmpty
            )

            ProToolbarBadge(
                title: processingStatusTitle,
                systemImage: appState.isProcessing ? "gearshape.2" : "checkmark.circle",
                isActive: appState.isProcessing || appState.processedImage != nil,
                tint: appState.isProcessing ? PhotoscopeTheme.accentStrong : Color.green
            )

            ProToolbarBadge(
                title: exportStatusTitle,
                systemImage: "square.and.arrow.up",
                isActive: isExportReady || appState.activeBatchExportProgress != nil,
                tint: appState.activeBatchExportProgress == nil ? Color.green : PhotoscopeTheme.accentStrong
            )
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .background(.ultraThinMaterial, in: Capsule(style: .continuous))
        .overlay(
            Capsule(style: .continuous)
                .stroke(PhotoscopeTheme.hairlineStrong, lineWidth: 0.8)
        )
        .shadow(color: PhotoscopeTheme.shadow, radius: 18, x: 0, y: 8)
        .allowsHitTesting(false)
    }

    private var libraryStatusTitle: String {
        let count = appState.importedPhotos.count

        if count == 0 {
            return "No Library"
        }

        return "\(count) \(count == 1 ? "Photo" : "Photos")"
    }

    private var decodeStatusTitle: String {
        guard appState.selectedPhoto != nil else {
            return "No Selection"
        }

        guard appState.selectedPhoto?.isRAW == true else {
            return "Rendered"
        }

        return appState.rawDecodeMode.label
    }

    private var decodeStatusTint: Color {
        appState.rawDecodeMode.isRawSensorData ? Color.green : Color.orange
    }

    private var layerStatusTitle: String {
        let count = appState.correctionLayers.count
        return "\(count) \(count == 1 ? "Layer" : "Layers")"
    }

    private var processingStatusTitle: String {
        if appState.isProcessing {
            return "Processing"
        }

        if appState.processedImage != nil {
            return "Ready"
        }

        return "Idle"
    }

    private var exportStatusTitle: String {
        if let progress = appState.activeBatchExportProgress {
            return "Export \(progress.current)/\(progress.total)"
        }

        return isExportReady ? "Export Ready" : "Export Waiting"
    }

    private var isExportReady: Bool {
        appState.processedImage != nil && !appState.isProcessing
    }
}

struct ViewportControlDock: View {
    let showSplit: Bool
    let scale: CGFloat
    let hasLayer: Bool
    let showMask: Bool
    let isProcessing: Bool
    let onToggleSplit: () -> Void
    let onFit: () -> Void
    let onActualSize: () -> Void
    let onToggleMask: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            ProIconButton(systemImage: "rectangle.split.2x1", title: showSplit ? "Split" : "Before", isActive: showSplit, action: onToggleSplit)
            ProIconButton(systemImage: "arrow.up.left.and.arrow.down.right", title: "Fit", action: onFit)
            ProIconButton(systemImage: "scope", title: "100%", action: onActualSize)

            Text("\(Int(scale * 100))%")
                .font(.system(size: 10, weight: .semibold).monospacedDigit())
                .foregroundStyle(PhotoscopeTheme.textSecondary)
                .frame(width: 52, alignment: .trailing)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .proCard(cornerRadius: PhotoscopeTheme.controlCorner)

            if hasLayer {
                ProIconButton(systemImage: "circle.lefthalf.filled", title: "Mask", isActive: showMask, action: onToggleMask)
            }

            Spacer(minLength: 12)

            HStack(spacing: 6) {
                Circle()
                    .fill(isProcessing ? PhotoscopeTheme.accent : Color.white.opacity(0.24))
                    .frame(width: 7, height: 7)
                Text(isProcessing ? "Processing" : "Ready")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(PhotoscopeTheme.textSecondary)
            }
        }
        .padding(8)
        .frame(maxWidth: 640)
        .proGlassPanel(cornerRadius: 16)
    }
}
