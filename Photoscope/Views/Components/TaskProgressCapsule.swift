//
//  TaskProgressCapsule.swift
//  Photoscope
//

import SwiftUI

/// Visual capsule showing progress for a single background task
struct TaskProgressCapsule: View {
    let task: BackgroundTask

    var body: some View {
        VStack(spacing: 5) {
            // Task type and progress percentage
            HStack(spacing: 6) {
                Label(task.type.rawValue, systemImage: task.type.icon)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(PhotoscopeTheme.textPrimary)
                    .lineLimit(1)

                Spacer()

                Text(String(format: "%.0f%%", task.progress * 100))
                    .font(.system(size: 9, weight: .semibold).monospacedDigit())
                    .foregroundStyle(PhotoscopeTheme.textSecondary)
            }

            // Progress bar
            ProgressView(value: task.progress)
                .progressViewStyle(.linear)
                .tint(progressColor)
                .controlSize(.small)

            // Status and duration
            HStack(spacing: 6) {
                Text(task.status.displayName)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(statusColor)
                Spacer()
                Text(String(format: "%.1fs", task.duration))
                    .font(.system(size: 9).monospacedDigit())
                    .foregroundStyle(PhotoscopeTheme.textTertiary)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(PhotoscopeTheme.controlFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(PhotoscopeTheme.hairline, lineWidth: 0.7)
        )
    }

    // MARK: - Styling

    private var progressColor: Color {
        switch task.status {
        case .completed:
            return Color.green
        case .failed, .cancelled:
            return Color.red
        case .processing:
            return PhotoscopeTheme.accent
        case .queued:
            return Color.orange
        }
    }

    private var statusColor: Color {
        switch task.status {
        case .completed:
            return Color.green.opacity(0.78)
        case .failed, .cancelled:
            return Color.red.opacity(0.78)
        case .processing:
            return PhotoscopeTheme.accent.opacity(0.86)
        case .queued:
            return Color.orange.opacity(0.78)
        }
    }
}

#Preview {
    VStack(spacing: 12) {
        TaskProgressCapsule(task: BackgroundTask(
            id: UUID(),
            photoId: UUID(),
            type: .thumbnailGeneration,
            status: .processing,
            progress: 0.5,
            startedAt: Date().addingTimeInterval(-2),
            completedAt: nil
        ))

        TaskProgressCapsule(task: BackgroundTask(
            id: UUID(),
            photoId: UUID(),
            type: .previewGeneration,
            status: .processing,
            progress: 0.8,
            startedAt: Date().addingTimeInterval(-1.5),
            completedAt: nil
        ))

        TaskProgressCapsule(task: BackgroundTask(
            id: UUID(),
            photoId: UUID(),
            type: .imageProcessing,
            status: .completed,
            progress: 1.0,
            startedAt: Date().addingTimeInterval(-3),
            completedAt: Date().addingTimeInterval(-0.5)
        ))

        TaskProgressCapsule(task: BackgroundTask(
            id: UUID(),
            photoId: UUID(),
            type: .cacheWarming,
            status: .queued,
            progress: 0.0,
            startedAt: Date(),
            completedAt: nil
        ))
    }
    .padding()
}
