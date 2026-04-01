//
//  BackgroundTaskTracker.swift
//  Photoscope
//

import Foundation
import Combine

/// Tracks background operations and metrics
/// Thread-safe via @MainActor isolation
@MainActor
final class BackgroundTaskTracker: ObservableObject {
    @Published var activeTasks: [BackgroundTask] = []
    @Published var completedTasks: [BackgroundTask] = []

    // Metrics
    @Published var cacheHitRate: Double = 0.0
    @Published var averageTaskDuration: TimeInterval = 0.0
    @Published var totalTasksProcessed: Int = 0

    // Cache metrics
    private var cacheHits: Int = 0
    private var cacheMisses: Int = 0

    // Task timing
    private var completedTaskDurations: [TimeInterval] = []
    private let maxCompletedTaskHistory = 50

    // MARK: - Task Management

    /// Start tracking a new background task
    func startTask(for photoId: UUID, type: BackgroundTask.TaskType) -> BackgroundTask {
        let task = BackgroundTask(
            id: UUID(),
            photoId: photoId,
            type: type,
            status: .queued,
            progress: 0.0,
            startedAt: Date(),
            completedAt: nil
        )

        activeTasks.append(task)
        return task
    }

    /// Update progress for an active task
    func updateProgress(for taskId: UUID, progress: Double) {
        if let idx = activeTasks.firstIndex(where: { $0.id == taskId }) {
            activeTasks[idx].progress = min(1.0, max(0.0, progress))
            activeTasks[idx].status = .processing
        }
    }

    /// Mark task as complete
    func completeTask(_ taskId: UUID) {
        if let idx = activeTasks.firstIndex(where: { $0.id == taskId }) {
            var task = activeTasks.remove(at: idx)
            task.status = .completed
            task.completedAt = Date()
            task.progress = 1.0

            // Record metrics
            completedTasks.insert(task, at: 0)
            if completedTasks.count > maxCompletedTaskHistory {
                completedTasks.removeLast()
            }

            // Track duration for averaging
            completedTaskDurations.append(task.duration)
            if completedTaskDurations.count > maxCompletedTaskHistory {
                completedTaskDurations.removeFirst()
            }

            totalTasksProcessed += 1
            updateMetrics()
        }
    }

    /// Mark task as failed
    func failTask(_ taskId: UUID) {
        if let idx = activeTasks.firstIndex(where: { $0.id == taskId }) {
            var task = activeTasks.remove(at: idx)
            task.status = .failed
            task.completedAt = Date()

            completedTasks.insert(task, at: 0)
            if completedTasks.count > maxCompletedTaskHistory {
                completedTasks.removeLast()
            }

            updateMetrics()
        }
    }

    /// Cancel an active task
    func cancelTask(_ taskId: UUID) {
        if let idx = activeTasks.firstIndex(where: { $0.id == taskId }) {
            var task = activeTasks.remove(at: idx)
            task.status = .cancelled
            task.completedAt = Date()

            completedTasks.insert(task, at: 0)
            if completedTasks.count > maxCompletedTaskHistory {
                completedTasks.removeLast()
            }

            updateMetrics()
        }
    }

    // MARK: - Cache Metrics

    /// Record a cache hit (successful load from disk)
    func recordCacheHit() {
        cacheHits += 1
        updateMetrics()
    }

    /// Record a cache miss (had to generate new preview)
    func recordCacheMiss() {
        cacheMisses += 1
        updateMetrics()
    }

    // MARK: - Metrics Calculation

    /// Recalculate all metrics
    private func updateMetrics() {
        // Cache hit rate
        let totalCacheAccesses = cacheHits + cacheMisses
        cacheHitRate = totalCacheAccesses > 0
            ? Double(cacheHits) / Double(totalCacheAccesses)
            : 0.0

        // Average task duration
        averageTaskDuration = completedTaskDurations.isEmpty
            ? 0.0
            : completedTaskDurations.reduce(0, +) / Double(completedTaskDurations.count)
    }

    /// Overall progress as a fraction (0.0 to 1.0)
    var overallProgress: Double {
        guard !activeTasks.isEmpty else { return 0.0 }

        let totalProgress = activeTasks.reduce(0.0) { $0 + $1.progress }
        return totalProgress / Double(activeTasks.count)
    }

    /// Human-readable summary of active tasks
    var tasksSummary: String {
        let active = activeTasks.count
        let completed = completedTasks.count

        if active == 0 {
            return completed > 0 ? "\(completed) completed" : "Idle"
        } else {
            return "\(active) active\(completed > 0 ? ", \(completed) completed" : "")"
        }
    }

    /// Clear all task history (useful on app quit or for testing)
    func clearHistory() {
        activeTasks.removeAll()
        completedTasks.removeAll()
        completedTaskDurations.removeAll()
        totalTasksProcessed = 0
        updateMetrics()
    }
}
