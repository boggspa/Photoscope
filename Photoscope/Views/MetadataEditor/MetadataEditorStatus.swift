//
//  MetadataEditorStatus.swift
//  Photoscope
//

import CoreLocation
import SwiftUI

struct MetadataEditorStatus: Identifiable, Equatable {
    enum Style: Equatable {
        case success
        case warning
        case error
        case info
    }

    let id = UUID()
    let message: String
    let style: Style
}

struct MetadataEditorStatusCapsule: View {
    let status: MetadataEditorStatus

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: iconName)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(tint)
            Text(status.message)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.primary)
                .lineLimit(2)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: PhotoscopeTheme.controlCorner, style: .continuous)
                .fill(tint.opacity(0.12))
        )
        .overlay(
            RoundedRectangle(cornerRadius: PhotoscopeTheme.controlCorner, style: .continuous)
                .stroke(tint.opacity(0.28), lineWidth: 0.7)
        )
    }

    private var iconName: String {
        switch status.style {
        case .success: return "checkmark.circle.fill"
        case .warning: return "exclamationmark.triangle.fill"
        case .error: return "exclamationmark.circle.fill"
        case .info: return "info.circle.fill"
        }
    }

    private var tint: Color {
        switch status.style {
        case .success: return .green
        case .warning: return .orange
        case .error: return .red
        case .info: return PhotoscopeTheme.accent
        }
    }
}
