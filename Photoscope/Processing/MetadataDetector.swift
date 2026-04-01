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

    /// Detect scene/place type in an image using basic image analysis
    /// - Returns: Array of DetectedPlace objects representing identified scenes
    /// Note: Advanced scene detection requires custom ML models. This detects basic image properties.
    nonisolated func detectPlaces(in cgImage: CGImage) async throws -> [DetectedPlace] {
        var detectedPlaces: [DetectedPlace] = []

        // Analyze basic image properties to infer scene type
        let width = cgImage.width
        let height = cgImage.height
        let aspectRatio = Float(width) / Float(height)

        // Panoramic aspect ratio suggests landscape/outdoor
        if aspectRatio > 1.8 {
            detectedPlaces.append(DetectedPlace(sceneType: "Landscape/Panoramic", confidence: 0.7))
        }

        // Portrait aspect ratio suggests portrait/close-up
        if aspectRatio < 0.7 {
            detectedPlaces.append(DetectedPlace(sceneType: "Portrait/Close-up", confidence: 0.7))
        }

        // Standard aspect ratio (neutral)
        if aspectRatio >= 0.7 && aspectRatio <= 1.8 {
            detectedPlaces.append(DetectedPlace(sceneType: "Standard composition", confidence: 0.6))
        }

        return detectedPlaces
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
