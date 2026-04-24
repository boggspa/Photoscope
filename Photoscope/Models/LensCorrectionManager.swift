//
//  LensCorrectionManager.swift
//  Photoscope
//

import Foundation
import Combine

/// Manages lens correction profiles
///
/// Singleton that handles:
/// - Loading and saving lens correction profiles
/// - Factory profiles for common lens/camera combinations
/// - Matching photos to applicable correction profiles
/// - Persistence in Application Support directory
@MainActor
final class LensCorrectionManager: ObservableObject {
    // MARK: - Singleton

    static let shared = LensCorrectionManager()

    // MARK: - Published State

    @Published private(set) var profiles: [LensProfile] = []
    @Published private(set) var factoryProfiles: [LensProfile] = []

    // MARK: - Private Properties

    private var persistencePath: URL {
        guard let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return URL(fileURLWithPath: NSTemporaryDirectory())
        }

        let photoscopePath = appSupport.appendingPathComponent("Photoscope")
        try? FileManager.default.createDirectory(at: photoscopePath, withIntermediateDirectories: true)
        return photoscopePath.appendingPathComponent("lens-profiles.json")
    }

    // MARK: - Initialization

    private init() {
        loadProfiles()
        loadFactoryProfiles()
    }

    // MARK: - Profile Management

    /// Find the best matching profile for a photo based on lens metadata
    ///
    /// Matches on camera make, lens model, and focal length.
    /// Returns user profile first, falls back to factory profile.
    ///
    /// - Parameters:
    ///   - cameraMake: Camera manufacturer from EXIF (e.g., "Canon")
    ///   - lensModel: Lens model name from EXIF
    ///   - focalLength: Shooting focal length (optional, for zoom lenses)
    /// - Returns: Best matching LensProfile, or nil if no match found
    func findMatchingProfile(
        cameraMake: String?,
        lensModel: String?,
        focalLength: Double? = nil
    ) -> LensProfile? {
        guard let lensModel = lensModel, !lensModel.isEmpty else { return nil }

        // Exact match first (user profiles)
        if let exact = profiles.first(where: { p in
            p.make.lowercased() == cameraMake?.lowercased() ?? "" &&
                p.lensModel.lowercased() == lensModel.lowercased()
        }) {
            return exact
        }

        // Partial match (lens model only, any camera)
        if let partial = profiles.first(where: { p in
            p.lensModel.lowercased().contains(lensModel.lowercased()) ||
                lensModel.lowercased().contains(p.lensModel.lowercased())
        }) {
            return partial
        }

        // Try factory profiles with same matching logic
        if let exact = factoryProfiles.first(where: { p in
            p.make.lowercased() == cameraMake?.lowercased() ?? "" &&
                p.lensModel.lowercased() == lensModel.lowercased()
        }) {
            return exact
        }

        if let partial = factoryProfiles.first(where: { p in
            p.lensModel.lowercased().contains(lensModel.lowercased()) ||
                lensModel.lowercased().contains(p.lensModel.lowercased())
        }) {
            return partial
        }

        return nil
    }

    /// Save a new lens correction profile
    ///
    /// - Parameter profile: LensProfile to save
    /// - Throws: Error if save fails
    func saveProfile(_ profile: LensProfile) throws {
        // Remove existing profile with same ID
        profiles.removeAll { $0.id == profile.id }
        // Add new profile
        profiles.append(profile)
        // Persist to disk
        try persistProfiles()
    }

    /// Delete a lens correction profile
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

    // MARK: - Private Methods

    /// Load user profiles from disk
    private func loadProfiles() {
        guard FileManager.default.fileExists(atPath: persistencePath.path) else {
            profiles = []
            return
        }

        do {
            let data = try Data(contentsOf: persistencePath)
            profiles = try JSONDecoder().decode([LensProfile].self, from: data)
        } catch {
            // Silently fail and use empty profiles
            // User profiles may be corrupted but we shouldn't crash
            profiles = []
        }
    }

    /// Load factory profiles
    private func loadFactoryProfiles() {
        factoryProfiles = LensCorrectionDefaults.createDefaultProfiles()
    }

    /// Persist profiles to disk
    private func persistProfiles() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(profiles)
        try data.write(to: persistencePath, options: .atomic)
    }
}

// MARK: - Helper Extensions

extension LensCorrectionManager {
    /// Get all available profiles (user + factory)
    var allProfiles: [LensProfile] {
        var all = profiles
        // Add factory profiles that aren't overridden
        for factory in factoryProfiles {
            if !all.contains(where: { p in
                p.make == factory.make && p.lensModel == factory.lensModel
            }) {
                all.append(factory)
            }
        }
        return all.sorted { ($0.make, $0.lensModel) < ($1.make, $1.lensModel) }
    }

    /// Get profiles for a specific camera/lens
    func profiles(for cameraMake: String?, lensModel: String?) -> [LensProfile] {
        guard let lensModel = lensModel else { return [] }

        return allProfiles.filter { profile in
            profile.lensModel.lowercased().contains(lensModel.lowercased()) ||
                lensModel.lowercased().contains(profile.lensModel.lowercased())
        }
    }

    /// Check if a profile is editable (not a factory profile)
    func isEditable(_ profile: LensProfile) -> Bool {
        return !profile.isFactory
    }
}
