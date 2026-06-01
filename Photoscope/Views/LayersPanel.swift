//
//  LayersPanel.swift
//  Photoscope
//
//  Horizontal layer strip at the bottom of the centre column.

import SwiftUI

struct LayersPanel: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        VStack(spacing: 0) {
            // ── Header ──────────────────────────────────────────────────────
            HStack(spacing: 6) {
                Text("Layers")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button { appState.addCorrectionLayer() } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 10, weight: .semibold))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("Add correction layer")
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(PhotoscopeTheme.headerFill)

            HairlineDivider()

            // ── Card strip ──────────────────────────────────────────────────
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    // Base layer is always first on the left
                    LayerCard(
                        title: "Base",
                        subtitle: "—",
                        icon: "photo",
                        isVisible: true,
                        isSelected: appState.selectedLayerID == nil,
                        onTap: {
                            appState.selectedLayerID  = nil
                            appState.showMaskOverlay  = false
                        }
                    )

                    // Correction layers — most recently added on the left
                    ForEach(appState.correctionLayers.reversed()) { layer in
                        LayerCard(
                            title: layer.name,
                            subtitle: maskShortName(layer.mask.type),
                            icon: layer.mask.type.icon,
                            isVisible: layer.isVisible,
                            isSelected: appState.selectedLayerID == layer.id,
                            onTap: {
                                if appState.selectedLayerID == layer.id {
                                    appState.showMaskOverlay.toggle()
                                } else {
                                    appState.selectedLayerID = layer.id
                                    appState.showMaskOverlay = true
                                }
                            },
                            onDelete:      { appState.removeCorrectionLayer(id: layer.id) },
                            onVisibility:  { appState.toggleLayerVisibility(id: layer.id) }
                        )
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
            }
            .background(PhotoscopeTheme.panelFill.opacity(0.68))
        }
        .background(PhotoscopeTheme.panelFill.opacity(0.82))
    }

    private func maskShortName(_ type: MaskType) -> String {
        switch type {
        case .linearGradient: return "Linear"
        case .radialGradient: return "Radial"
        case .rectangle:      return "Rect"
        case .ellipse:        return "Ellipse"
        case .luminanceRange: return "Luma"
        case .colorRange:     return "Color"
        case .brush:          return "Brush"
        }
    }
}

// MARK: - Layer card

private struct LayerCard: View {
    let title:        String
    let subtitle:     String
    let icon:         String
    let isVisible:    Bool
    let isSelected:   Bool
    let onTap:        () -> Void
    var onDelete:     (() -> Void)? = nil
    var onVisibility: (() -> Void)? = nil

    @State private var hovered = false

    var body: some View {
        VStack(spacing: 0) {
            // Top row: visibility toggle · name · delete button
            HStack(spacing: 3) {
                if let vis = onVisibility {
                    Button { vis() } label: {
                        Image(systemName: isVisible ? "eye" : "eye.slash")
                            .font(.system(size: 8))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(isVisible ? .primary : .quaternary)
                }
                Text(title)
                    .font(.system(size: 9, weight: .medium))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let del = onDelete {
                    Button { del() } label: {
                        Image(systemName: "xmark").font(.system(size: 7, weight: .bold))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.quaternary)
                    .opacity(hovered ? 1 : 0)
                }
            }
            .padding(.horizontal, 5)
            .padding(.top, 5)

            Spacer()

            // Centre: mask type icon
            Image(systemName: icon)
                .font(.system(size: 14))
                .foregroundStyle(isSelected ? Color.white.opacity(0.9) : Color.secondary)

            Spacer()

            // Bottom: mask type label
            Text(subtitle)
                .font(.system(size: 8))
                .foregroundStyle(isSelected ? Color.white.opacity(0.5) : Color.secondary.opacity(0.5))
                .lineLimit(1)
                .padding(.bottom, 4)
        }
        .frame(width: 70, height: 64)
        .foregroundStyle(isSelected ? Color.white : Color.primary)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(isSelected
                      ? AnyShapeStyle(PhotoscopeTheme.accent.opacity(0.28))
                      : AnyShapeStyle(PhotoscopeTheme.controlFill))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(isSelected ? PhotoscopeTheme.accent.opacity(0.7) : PhotoscopeTheme.hairline, lineWidth: isSelected ? 1.1 : 0.7)
        )
        .opacity(isVisible ? 1.0 : 0.45)
        .onTapGesture { onTap() }
        .onHover { hovered = $0 }
    }
}
