//
//  BackgroundTasksPopoverView.swift
//  Photoscope
//

import SwiftUI

/// Popover showing background tasks, progress, and metrics
struct BackgroundTasksPopoverView: View {
    @ObservedObject var tracker: BackgroundTaskTracker
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Background Tasks")
                        .font(.headline)
                        .foregroundStyle(PhotoscopeTheme.textPrimary)
                    Spacer()
                    Button(action: { dismiss() }) {
                        Image(systemName: "xmark")
                            .font(.caption)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                }

                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("\(tracker.activeTasks.count) active")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if tracker.completedTasks.count > 0 {
                            Text("\(tracker.completedTasks.count) completed")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 1) {
                        Text(String(format: "Hit Rate: %.1f%%", tracker.cacheHitRate * 100))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        if tracker.averageTaskDuration > 0 {
                            Text(String(format: "Avg: %.0fms", tracker.averageTaskDuration * 1000))
                                .font(.caption2).monospacedDigit()
                                .foregroundStyle(.tertiary)
                        }
                    }
                }
            }

            HairlineDivider()

            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    // Active tasks section
                    if !tracker.activeTasks.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Active Tasks")
                                .font(.caption).fontWeight(.semibold)
                                .foregroundStyle(.secondary)

                            ForEach(tracker.activeTasks) { task in
                                TaskProgressCapsule(task: task)
                            }
                        }
                    }

                    // Completed/Recent tasks section
                    if !tracker.completedTasks.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Recent Completed")
                                .font(.caption).fontWeight(.semibold)
                                .foregroundStyle(.secondary)

                            ForEach(tracker.completedTasks.prefix(3)) { task in
                                TaskCompletedRow(task: task)
                            }
                        }
                    }

                    // Empty state
                    if tracker.activeTasks.isEmpty && tracker.completedTasks.isEmpty {
                        VStack(spacing: 8) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 32))
                                .foregroundStyle(.green.opacity(0.3))
                            Text("All caught up")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 20)
                    }
                }
            }

            HairlineDivider()

            // Metrics summary
            VStack(spacing: 6) {
                HStack {
                    Text("Tasks Processed")
                    Spacer()
                    Text("\(tracker.totalTasksProcessed)")
                        .font(.caption).monospacedDigit()
                }
                HStack {
                    Text("Avg Task Time")
                    Spacer()
                    Text(String(format: "%.0fms", tracker.averageTaskDuration * 1000))
                        .font(.caption).monospacedDigit()
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(8)
            .proCard(cornerRadius: PhotoscopeTheme.cardCorner)
        }
        .padding(12)
        .frame(width: 320)
        .background(PhotoscopeTheme.panelFill.opacity(0.90))
    }
}

/// Row showing a completed task with minimal info
struct TaskCompletedRow: View {
    let task: BackgroundTask

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: task.type.icon)
                .font(.caption)
                .frame(width: 16)

            VStack(alignment: .leading, spacing: 1) {
                Text(task.type.rawValue)
                    .font(.caption)
                    .lineLimit(1)
                Text(task.status.displayName)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Text(String(format: "%.1fs", task.duration))
                .font(.caption2).monospacedDigit()
                .foregroundStyle(.tertiary)
        }
        .padding(8)
        .proCard(cornerRadius: PhotoscopeTheme.controlCorner)
    }
}

#Preview {
    let tracker = BackgroundTaskTracker()

    return BackgroundTasksPopoverView(tracker: tracker)
        .onAppear {
            // Add sample tasks
            let task1 = tracker.startTask(for: UUID(), type: .thumbnailGeneration)
            tracker.updateProgress(for: task1.id, progress: 0.5)

            let task2 = tracker.startTask(for: UUID(), type: .previewGeneration)
            tracker.updateProgress(for: task2.id, progress: 0.8)

            let task3 = tracker.startTask(for: UUID(), type: .cacheWarming)

            // Record some metrics
            tracker.recordCacheHit()
            tracker.recordCacheHit()
            tracker.recordCacheMiss()

            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                tracker.completeTask(task2.id)
            }
        }
}
