//
//  FilmPresetManager.swift
//  Photoscope
//
//  Manages film emulation presets: CRUD operations and persistence.

import Foundation

/// Singleton manager for film presets with persistence
final class FilmPresetManager: Codable {
    static let shared = FilmPresetManager()

    private(set) var presets: [FilmPreset] = []

    private var persistencePath: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let photoscopeDir = appSupport.appendingPathComponent("Photoscope")
        return photoscopeDir.appendingPathComponent("film-presets.json")
    }

    init() {
        load()
        
        // Fix for previous duplication bug: Remove loaded presets that have factory names but different IDs
        let factoryNames = Set(FilmPresetDefaults.factories.map { $0.name })
        let factoryIds = Set(FilmPresetDefaults.factories.map { $0.id })
        
        presets.removeAll { preset in
            factoryNames.contains(preset.name) && !factoryIds.contains(preset.id)
        }

        // Ensure all factory presets exist (fill in any missing ones)
        for factory in FilmPresetDefaults.factories {
            if !presets.contains(where: { $0.id == factory.id }) {
                presets.insert(factory, at: 0)
            }
        }
    }

    /// Save a preset (new or update)
    @MainActor
    func savePreset(_ preset: FilmPreset) {
        if let index = presets.firstIndex(where: { $0.id == preset.id }) {
            presets[index] = preset
        } else {
            presets.append(preset)
        }
        persist()
    }

    /// Delete a preset by ID
    @MainActor
    func deletePreset(_ id: UUID) {
        presets.removeAll { $0.id == id }
        persist()
    }

    /// Rename a preset
    @MainActor
    func renamePreset(_ id: UUID, to newName: String) {
        if let index = presets.firstIndex(where: { $0.id == id }) {
            presets[index].name = newName
            persist()
        }
    }

    /// Mark preset as recently used
    @MainActor
    func markUsed(_ id: UUID) {
        if let index = presets.firstIndex(where: { $0.id == id }) {
            presets[index].lastUsedDate = Date()
            persist()
        }
    }

    /// Get presets sorted by most recently used
    var sortedByUsage: [FilmPreset] {
        presets.sorted { a, b in
            let dateA = a.lastUsedDate ?? a.createdDate
            let dateB = b.lastUsedDate ?? b.createdDate
            return dateA > dateB
        }
    }

    /// Get presets grouped by color profile
    var groupedByProfile: [FilmColorProfile: [FilmPreset]] {
        var groups: [FilmColorProfile: [FilmPreset]] = [:]

        for preset in sortedByUsage {
            if groups[preset.colorProfile] == nil {
                groups[preset.colorProfile] = []
            }
            groups[preset.colorProfile]?.append(preset)
        }

        return groups
    }

    /// Get factory presets
    var factoryPresets: [FilmPreset] {
        FilmPresetDefaults.factories
    }

    /// Get user-created presets (excluding factory presets)
    var userPresets: [FilmPreset] {
        let factoryIds = Set(FilmPresetDefaults.factories.map { $0.id })
        return presets.filter { !factoryIds.contains($0.id) }
    }

    // MARK: - Private Methods

    private func persist() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601

        // Only persist user-created presets, never factory presets
        let factoryIds = Set(FilmPresetDefaults.factories.map { $0.id })
        let userOnly = presets.filter { !factoryIds.contains($0.id) }

        guard let data = try? encoder.encode(userOnly) else { return }

        let url = persistencePath
        let dir = url.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }

    private func load() {
        let url = persistencePath
        guard let data = try? Data(contentsOf: url) else { return }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let loaded = (try? decoder.decode([FilmPreset].self, from: data)) ?? []

        // Only keep user-created presets (exclude factory presets from disk)
        // Factory presets are always rebuilt from FilmPresetDefaults
        let factoryIds = Set(FilmPresetDefaults.factories.map { $0.id })
        presets = loaded.filter { !factoryIds.contains($0.id) }
    }

    // MARK: - Codable

    enum CodingKeys: String, CodingKey {
        case presets
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(presets, forKey: .presets)
    }

    required init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        presets = try container.decode([FilmPreset].self, forKey: .presets)
    }
}
