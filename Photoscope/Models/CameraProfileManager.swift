//
//  CameraProfileManager.swift
//  Photoscope
//

import Foundation
import Combine
import ImageIO

/// Manages camera color profiles
///
/// Singleton that handles:
/// - Loading and saving camera color profiles
/// - Factory profiles for common camera/illuminant combinations
/// - Matching photos to applicable color profiles
/// - DCP file importing and parsing
/// - Persistence in Application Support directory
@MainActor
final class CameraProfileManager: ObservableObject {
    // MARK: - Singleton

    static let shared = CameraProfileManager()

    // MARK: - Published State

    @Published private(set) var profiles: [CameraProfile] = []
    @Published private(set) var factoryProfiles: [CameraProfile] = []

    // MARK: - Private Properties

    private var persistencePath: URL {
        guard let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return URL(fileURLWithPath: NSTemporaryDirectory())
        }

        let photoscopePath = appSupport.appendingPathComponent("Photoscope")
        try? FileManager.default.createDirectory(at: photoscopePath, withIntermediateDirectories: true)
        return photoscopePath.appendingPathComponent("camera-profiles.json")
    }

    // MARK: - Initialization

    private init() {
        loadProfiles()
        loadFactoryProfiles()
    }

    // MARK: - Profile Management

    /// Find the best matching profile for a photo based on camera metadata
    ///
    /// Matches on camera make and model.
    /// Returns user profile first, falls back to factory profile.
    ///
    /// - Parameters:
    ///   - cameraMake: Camera manufacturer from EXIF (e.g., "Canon")
    ///   - cameraModel: Camera model from EXIF (e.g., "EOS R5")
    ///   - iso: Optional ISO for range matching
    /// - Returns: Best matching CameraProfile, or nil if no match found
    func findMatchingProfile(
        cameraMake: String?,
        cameraModel: String?,
        iso: Int? = nil
    ) -> CameraProfile? {
        guard let cameraModel = cameraModel, !cameraModel.isEmpty else { return nil }

        // Exact match first (user profiles)
        if let exact = profiles.first(where: { p in
            p.cameraMake.lowercased() == cameraMake?.lowercased() ?? "" &&
                p.cameraModel.lowercased() == cameraModel.lowercased()
        }) {
            // Check ISO range if specified
            if let iso = iso {
                if exact.appliesToISO(iso) { return exact }
            } else {
                return exact
            }
        }

        // Exact match factory profiles
        if let exact = factoryProfiles.first(where: { p in
            p.cameraMake.lowercased() == cameraMake?.lowercased() ?? "" &&
                p.cameraModel.lowercased() == cameraModel.lowercased()
        }) {
            if let iso = iso {
                if exact.appliesToISO(iso) { return exact }
            } else {
                return exact
            }
        }

        return nil
    }

    /// Save a new camera profile
    ///
    /// - Parameter profile: CameraProfile to save
    /// - Throws: Error if save fails
    func saveProfile(_ profile: CameraProfile) throws {
        // Remove existing profile with same ID
        profiles.removeAll { $0.id == profile.id }
        // Add new profile
        profiles.append(profile)
        // Persist to disk
        try persistProfiles()
    }

    /// Delete a camera profile
    ///
    /// - Parameter id: UUID of profile to delete
    /// - Throws: Error if delete fails
    func deleteProfile(id: UUID) throws {
        profiles.removeAll { $0.id == id }
        try persistProfiles()
    }

    /// Reset profiles to factory defaults
    ///
    /// - Throws: Error if reset fails
    func resetToDefaults() throws {
        profiles = []
        try persistProfiles()
    }

    /// Load a DCP file and create a profile
    ///
    /// - Parameter url: URL to DCP file
    /// - Returns: CameraProfile with extracted matrices
    /// - Throws: Error if DCP parsing fails
    func loadDCPFile(url: URL) throws -> CameraProfile {
        let (colorMatrix1, colorMatrix2, cameraMake, cameraModel) = try extractMatricesFromDCP(url: url)

        guard let cameraMake = cameraMake, let cameraModel = cameraModel else {
            throw NSError(domain: "CameraProfileManager", code: -1, userInfo: [
                NSLocalizedDescriptionKey: "DCP file missing camera make/model metadata"
            ])
        }

        return CameraProfile(
            cameraMake: cameraMake,
            cameraModel: cameraModel,
            colorMatrix1: colorMatrix1,
            colorMatrix2: colorMatrix2,
            description: "Imported from \(url.lastPathComponent)",
            source: "DCP",
            isFactory: false
        )
    }

    /// Import multiple DCP files
    ///
    /// - Parameter urls: Array of DCP file URLs
    /// - Returns: Array of CameraProfile objects created
    /// - Throws: Error if any DCP parsing fails
    func importDCPFiles(urls: [URL]) throws -> [CameraProfile] {
        var importedProfiles: [CameraProfile] = []

        for url in urls {
            let profile = try loadDCPFile(url: url)
            try saveProfile(profile)
            importedProfiles.append(profile)
        }

        return importedProfiles
    }

    // MARK: - Private Methods

    /// Load user profiles from disk
    private func loadProfiles() {
        guard FileManager.default.fileExists(atPath: persistencePath.path) else {
            profiles = []
            return
        }

        do {
            let data = try Data(contentsOf: persistencePath)
            profiles = try JSONDecoder().decode([CameraProfile].self, from: data)
        } catch {
            // Silently fail and use empty profiles
            // User profiles may be corrupted but we shouldn't crash
            profiles = []
        }
    }

    /// Load factory profiles
    private func loadFactoryProfiles() {
        factoryProfiles = CameraProfileDefaults.createDefaultProfiles()
    }

    /// Persist profiles to disk
    private func persistProfiles() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(profiles)
        try data.write(to: persistencePath, options: .atomic)
    }

    /// Extract color matrices from DCP file
    ///
    /// DCP files are TIFF containers with custom IFD entries.
    /// Reads via CGImageSource to access TIFF metadata.
    ///
    /// - Parameter url: URL to DCP file
    /// - Returns: Tuple of (colorMatrix1, colorMatrix2, cameraMake, cameraModel)
    /// - Throws: Error if TIFF parsing fails
    private func extractMatricesFromDCP(url: URL) throws -> (
        colorMatrix1: [Double]?,
        colorMatrix2: [Double]?,
        cameraMake: String?,
        cameraModel: String?
    ) {
        let opts: [CFString: Any] = [
            kCGImageSourceShouldCache: false,
            kCGImageSourceShouldAllowFloat: true
        ]

        guard let source = CGImageSourceCreateWithURL(url as CFURL, opts as CFDictionary) else {
            throw NSError(domain: "CameraProfileManager", code: -1, userInfo: [
                NSLocalizedDescriptionKey: "Failed to open DCP file: \(url.lastPathComponent)"
            ])
        }

        guard let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any] else {
            throw NSError(domain: "CameraProfileManager", code: -1, userInfo: [
                NSLocalizedDescriptionKey: "Failed to read DCP properties"
            ])
        }

        // Access TIFF dictionary for custom tags
        guard let tiffDict = props[kCGImagePropertyTIFFDictionary as String] as? [String: Any] else {
            throw NSError(domain: "CameraProfileManager", code: -1, userInfo: [
                NSLocalizedDescriptionKey: "DCP file has no TIFF metadata"
            ])
        }

        // Extract color matrices
        var colorMatrix1: [Double]? = nil
        var colorMatrix2: [Double]? = nil

        // ColorMatrix1 and ColorMatrix2 are stored as arrays in TIFF tags
        if let cm1 = tiffDict["ColorMatrix1"] as? [Double] {
            colorMatrix1 = cm1
        }
        if let cm2 = tiffDict["ColorMatrix2"] as? [Double] {
            colorMatrix2 = cm2
        }

        // Extract camera make/model from TIFF or EXIF
        var cameraMake: String? = tiffDict[kCGImagePropertyTIFFMake as String] as? String
        var cameraModel: String? = tiffDict[kCGImagePropertyTIFFModel as String] as? String

        // Fallback to EXIF if not in TIFF
        if cameraMake == nil || cameraModel == nil {
            if let exifDict = props[kCGImagePropertyExifDictionary as String] as? [String: Any] {
                if cameraMake == nil {
                    cameraMake = exifDict["Make"] as? String
                }
                if cameraModel == nil {
                    cameraModel = exifDict["Model"] as? String
                }
            }
        }

        return (colorMatrix1, colorMatrix2, cameraMake, cameraModel)
    }
}

// MARK: - Helper Extensions

extension CameraProfileManager {
    /// Get all available profiles (user + factory)
    var allProfiles: [CameraProfile] {
        var all = profiles
        // Add factory profiles that aren't overridden
        for factory in factoryProfiles {
            if !all.contains(where: { p in
                p.cameraMake.lowercased() == factory.cameraMake.lowercased() &&
                p.cameraModel.lowercased() == factory.cameraModel.lowercased()
            }) {
                all.append(factory)
            }
        }
        return all.sorted { ($0.cameraMake, $0.cameraModel) < ($1.cameraMake, $1.cameraModel) }
    }

    /// Get profiles for a specific camera
    func profiles(for cameraMake: String?, cameraModel: String?) -> [CameraProfile] {
        guard let cameraModel = cameraModel else { return [] }

        return allProfiles.filter { profile in
            profile.cameraMake.lowercased() == cameraMake?.lowercased() ?? "" &&
                profile.cameraModel.lowercased() == cameraModel.lowercased()
        }
    }

    /// Check if a profile is editable (not a factory profile)
    func isEditable(_ profile: CameraProfile) -> Bool {
        return !profile.isFactory
    }
}
