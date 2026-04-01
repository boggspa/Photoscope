//
//  BackgroundTask.swift
//  Photoscope
//

import Foundation

/// Represents a single background operation being tracked
struct BackgroundTask: Identifiable, Equatable {
    let id: UUID
    let photoId: UUID
    let type: TaskType
    var status: TaskStatus
    var progress: Double  // 0.0 to 1.0
    let startedAt: Date
    var completedAt: Date?

    enum TaskType: String, Codable {
        case thumbnailGeneration = "Thumbnail"
        case previewGeneration = "Preview"
        case imageProcessing = "Processing"
        case batchExport = "Batch Export"
        case cacheWarming = "Cache Warming"
        case indexing = "Indexing"

        var icon: String {
            switch self {
            case .thumbnailGeneration:
                return "photo.artframe"
            case .previewGeneration:
                return "photo"
            case .imageProcessing:
                return "waveform.circle"
            case .batchExport:
                return "square.and.arrow.up"
            case .cacheWarming:
                return "flame"
            case .indexing:
                return "list.number"
            }
        }
    }

    enum TaskStatus: String, Codable {
        case queued
        case processing
        case completed
        case failed
        case cancelled

        var displayName: String {
            self.rawValue.prefix(1).uppercased() + self.rawValue.dropFirst()
        }
    }

    /// Duration of task (until now if still running, until completedAt if done)
    var duration: TimeInterval {
        (completedAt ?? Date()).timeIntervalSince(startedAt)
    }

    /// Whether task is still active
    var isActive: Bool {
        status == .queued || status == .processing
    }

    static func == (lhs: BackgroundTask, rhs: BackgroundTask) -> Bool {
        lhs.id == rhs.id
    }
}
