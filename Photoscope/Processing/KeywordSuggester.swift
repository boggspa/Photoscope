//
//  KeywordSuggester.swift
//  Photoscope
//
//  Generates keyword suggestions from detected content (places, faces).

import Foundation

struct KeywordSuggester {
    /// Generates keyword suggestions from detected places and faces
    /// - Parameters:
    ///   - detectedPlaces: Scene/place detections from ML
    ///   - detectedFaceCount: Number of faces detected
    /// - Returns: Array of suggested keywords
    static func suggestKeywords(
        from detectedPlaces: [DetectedPlace],
        faceCount: Int
    ) -> [String] {
        var suggestions: [String] = []

        // Suggestions from detected places
        for place in detectedPlaces {
            let keywords = keywordsForSceneType(place.sceneType)
            suggestions.append(contentsOf: keywords)
        }

        // Suggestions based on face count
        if faceCount > 0 {
            suggestions.append("portrait")
            if faceCount > 1 {
                suggestions.append("group")
            }
        }

        // Remove duplicates while preserving order
        var seen = Set<String>()
        return suggestions.filter { keyword in
            if seen.contains(keyword) {
                return false
            }
            seen.insert(keyword)
            return true
        }
    }

    /// Maps detected scene type to suggested keywords
    /// - Parameter sceneType: Raw scene type from DetectedPlace
    /// - Returns: Array of keyword suggestions
    private static func keywordsForSceneType(_ sceneType: String) -> [String] {
        let lowercased = sceneType.lowercased()

        // Landscape/panoramic
        if lowercased.contains("landscape") || lowercased.contains("panoramic") {
            return ["landscape", "panoramic", "outdoor"]
        }

        // Portrait/close-up
        if lowercased.contains("portrait") || lowercased.contains("close-up") {
            return ["portrait", "closeup"]
        }

        // Standard composition (no specific suggestions)
        if lowercased.contains("standard") {
            return []
        }

        // Fallback: extract clean words from scene type
        return sceneType.split(separator: "/").map { String($0).lowercased() }
    }
}
