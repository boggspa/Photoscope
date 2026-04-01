//
//  MetadataDetector.swift
//  Photoscope
//
//  ML-powered detection of people and places using Vision framework.
//  All detection is local and on-device.

import Foundation
import CoreGraphics
import Vision
import AppKit

enum MetadataDetectionError: LocalizedError {
    case invalidImage
    case detectionFailed(String)

    var errorDescription: String? {
        switch self {
        case .invalidImage:
            return "Could not process image for detection"
        case .detectionFailed(let msg):
            return "Detection failed: \(msg)"
        }
    }
}

actor MetadataDetector {
    static let shared = MetadataDetector()

    private init() {}

    /// Detect faces in a CGImage
    /// - Returns: Array of DetectedFace objects with bounding boxes and confidence scores
    nonisolated func detectPeople(in cgImage: CGImage) async throws -> [DetectedFace] {
        let request = VNDetectFaceRectanglesRequest()
        request.revision = VNDetectFaceRectanglesRequestRevision3

        let requestHandler = VNImageRequestHandler(cgImage: cgImage, options: [:])

        var detectedFaces: [DetectedFace] = []

        try requestHandler.perform([request])

        if let observations = request.results as? [VNFaceObservation] {
            detectedFaces = observations.map { obs in
                DetectedFace(
                    boundingBox: obs.boundingBox,
                    confidence: Float(obs.confidence),
                    userLabel: ""
                )
            }
        }

        return detectedFaces
    }

    /// Detect scene/place type in an image (simplified version)
    /// - Returns: Array of DetectedPlace objects representing identified scenes
    /// Note: For now, this returns empty since VNRecognizeObjectsRequest requires additional setup
    nonisolated func detectPlaces(in cgImage: CGImage) async throws -> [DetectedPlace] {
        // Simplified: just return empty for now
        // In a future version, could integrate with MLImage classification or other approaches
        return []
    }

    /// Perform full metadata detection (people + places) on an image
    nonisolated func detectMetadata(in cgImage: CGImage) async throws -> (people: [DetectedFace], places: [DetectedPlace]) {
        async let people = detectPeople(in: cgImage)
        async let places = detectPlaces(in: cgImage)

        return try await (people: people, places: places)
    }
}

// MARK: - Helper function for deduplication

private func uniquedPlaces(_ places: [DetectedPlace]) -> [DetectedPlace] {
    var seen = Set<String>()
    var result: [DetectedPlace] = []

    for item in places {
        if !seen.contains(item.sceneType) {
            seen.insert(item.sceneType)
            result.append(item)
        }
    }

    return result
}
