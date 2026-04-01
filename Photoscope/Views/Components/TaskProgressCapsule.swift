//
//  TaskProgressCapsule.swift
//  Photoscope
//

import SwiftUI

/// Visual capsule showing progress for a single background task
struct TaskProgressCapsule: View {
    let task: BackgroundTask

    var body: some View {
        VStack(spacing: 4) {
            // Task type and progress percentage
            HStack {
                Label(task.type.rawValue, systemImage: task.type.icon)
                    .font(.caption)
                    .lineLimit(1)

                Spacer()

                Text(String(format: "%.0f%%", task.progress * 100))
                    .font(.caption2).monospacedDigit()
            }

            // Progress bar
            ProgressView(value: task.progress)
                .progressViewStyle(.linear)
                .tint(progressColor)

            // Status and duration
            HStack {
                Text(task.status.displayName)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(String(format: "%.1fs", task.duration))
                    .font(.caption2).monospacedDigit()
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(Color(.controlBackgroundColor))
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
            return Color.accentColor
        case .queued:
            return Color.orange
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
