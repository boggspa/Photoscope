//
//  ReverseGeocodingCache.swift
//  Photoscope
//
//  Caches reverse geocoding results to minimize CLGeocoder API calls.

import Foundation

struct CachedGeocodeEntry: Codable, Sendable {
    let latitude: Double
    let longitude: Double
    let address: String
    let timestamp: Date

    /// Returns true if entry is older than 30 days
    nonisolated var isStale: Bool {
        let thirtyDaysAgo = Date(timeIntervalSinceNow: -30 * 24 * 60 * 60)
        return timestamp < thirtyDaysAgo
    }
}

actor ReverseGeocodingCache {
    static let shared = ReverseGeocodingCache()

    private var cache: [String: CachedGeocodeEntry] = [:]
    private let cacheFileURL: URL

    init() {
        let supportDir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let photoscopeDir = supportDir.appendingPathComponent("Photoscope", isDirectory: true)

        // Create directory if it doesn't exist
        try? FileManager.default.createDirectory(at: photoscopeDir, withIntermediateDirectories: true)

        cacheFileURL = photoscopeDir.appendingPathComponent("reverse-geocode-cache.json")

        // Initialize by loading from disk
        cache = Self.loadCache(from: cacheFileURL)
    }

    /// Looks up a cached address for given coordinates
    func lookup(latitude: Double, longitude: Double) -> String? {
        let key = Self.cacheKey(lat: latitude, lng: longitude)
        guard let entry = cache[key], !entry.isStale else {
            // Remove stale entries
            if let entry = cache[key], entry.isStale {
                cache.removeValue(forKey: key)
                saveToDisk()
            }
            return nil
        }
        return entry.address
    }

    /// Stores an address for given coordinates
    func store(latitude: Double, longitude: Double, address: String) {
        let key = Self.cacheKey(lat: latitude, lng: longitude)
        cache[key] = CachedGeocodeEntry(
            latitude: latitude,
            longitude: longitude,
            address: address,
            timestamp: Date()
        )
        saveToDisk()
    }

    /// Clears all cached entries
    func clear() {
        cache.removeAll()
        saveToDisk()
    }

    /// Removes stale entries (older than 30 days)
    func removeStaleEntries() {
        cache = cache.filter { !$0.value.isStale }
        saveToDisk()
    }

    // MARK: - Private

    private nonisolated static func cacheKey(lat: Double, lng: Double) -> String {
        // Format to 4 decimal places (~11 meters precision) to normalize nearby coordinates
        String(format: "%.4f,%.4f", lat, lng)
    }

    private nonisolated static func loadCache(from cacheFileURL: URL) -> [String: CachedGeocodeEntry] {
        guard FileManager.default.fileExists(atPath: cacheFileURL.path) else {
            return [:]
        }

        do {
            let data = try Data(contentsOf: cacheFileURL)
            let entries = try JSONDecoder().decode([CachedGeocodeEntry].self, from: data)

            // Convert array back to dictionary, filtering out stale entries
            return Dictionary(uniqueKeysWithValues: entries.filter { !$0.isStale }.map { entry in
                (Self.cacheKey(lat: entry.latitude, lng: entry.longitude), entry)
            })
        } catch {
            print("Failed to load reverse geocoding cache: \(error)")
            return [:]
        }
    }

    private func saveToDisk() {
        let entries = Array(cache.values)

        do {
            let data = try JSONEncoder().encode(entries)
            try data.write(to: cacheFileURL)
        } catch {
            print("Failed to save reverse geocoding cache: \(error)")
        }
    }
}
