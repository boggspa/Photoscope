//
//  BackgroundTasksStatusView.swift
//  Photoscope
//

import AppKit
import SwiftUI
import UniformTypeIdentifiers

// MARK: - Background Tasks Status Row

struct BackgroundTasksStatusView: View {
    @EnvironmentObject var appState: AppState
    @State private var expanded = false

    var body: some View {
        VStack(spacing: 0) {
            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    expanded.toggle()
                }
            } label: {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Image(systemName: expanded ? "chevron.down" : "chevron.right")
                            .font(.system(size: 8, weight: .semibold))
                            .foregroundStyle(PhotoscopeTheme.textTertiary)
                        Text("Background Tasks")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(PhotoscopeTheme.textSecondary)
                        Spacer()
                        Text(taskSummaryLabel)
                            .font(.system(size: 9, weight: .semibold).monospacedDigit())
                            .foregroundStyle(PhotoscopeTheme.textTertiary)
                    }

                    BackgroundTaskSummaryCapsule(
                        progress: appState.backgroundTasks.overallProgress,
                        activeCount: appState.backgroundTasks.activeTasks.count,
                        completedCount: appState.backgroundTasks.completedTasks.count
                    )
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 8)
            }
            .buttonStyle(.plain)

            if expanded {
                VStack(spacing: 6) {
                    let active = appState.backgroundTasks.activeTasks
                    let recent = Array(appState.backgroundTasks.completedTasks.prefix(active.isEmpty ? 3 : 2))

                    if active.isEmpty && recent.isEmpty {
                        HStack(spacing: 6) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(PhotoscopeTheme.textTertiary)
                            Text("No background work queued")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(PhotoscopeTheme.textTertiary)
                            Spacer()
                        }
                        .padding(.horizontal, 8)
                        .padding(.bottom, 8)
                    } else {
                        ForEach(active) { task in
                            TaskProgressCapsule(task: task)
                        }

                        if !recent.isEmpty {
                            Text(active.isEmpty ? "Recent" : "Recently Finished")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(PhotoscopeTheme.textTertiary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 2)
                            ForEach(recent) { task in
                                TaskProgressCapsule(task: task)
                                    .opacity(0.72)
                            }
                        }
                    }
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 8)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            HairlineDivider()
        }
        .background(PhotoscopeTheme.headerFill)
    }

    private var taskSummaryLabel: String {
        let active = appState.backgroundTasks.activeTasks.count
        if active > 0 { return "\(active) active" }
        let completed = appState.backgroundTasks.completedTasks.count
        return completed > 0 ? "\(completed) done" : "Idle"
    }
}

private struct BackgroundTaskSummaryCapsule: View {
    let progress: Double
    let activeCount: Int
    let completedCount: Int

    var body: some View {
        VStack(spacing: 5) {
            HStack(spacing: 7) {
                Image(systemName: activeCount > 0 ? "bolt.horizontal.circle.fill" : "checkmark.circle.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(activeCount > 0 ? PhotoscopeTheme.accent : PhotoscopeTheme.textTertiary)

                Text(activeCount > 0 ? "Working in background" : "Idle")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(PhotoscopeTheme.textPrimary)

                Spacer()

                Text(activeCount > 0 ? String(format: "%.0f%%", progress * 100) : "\(completedCount)")
                    .font(.system(size: 10, weight: .semibold).monospacedDigit())
                    .foregroundStyle(activeCount > 0 ? PhotoscopeTheme.accent : PhotoscopeTheme.textTertiary)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(Color.white.opacity(0.055))
                    Capsule(style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    PhotoscopeTheme.accent.opacity(0.92),
                                    PhotoscopeTheme.accentStrong.opacity(0.72)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: geo.size.width * (activeCount > 0 ? max(0.03, progress) : 0))
                }
            }
            .frame(height: 4)

            HStack(spacing: 8) {
                Text("\(activeCount) active")
                Text("\(completedCount) completed")
                Spacer()
            }
            .font(.system(size: 9).monospacedDigit())
            .foregroundStyle(PhotoscopeTheme.textTertiary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(PhotoscopeTheme.controlFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .stroke(activeCount > 0 ? PhotoscopeTheme.accent.opacity(0.38) : PhotoscopeTheme.hairline, lineWidth: 0.8)
        )
    }
}
