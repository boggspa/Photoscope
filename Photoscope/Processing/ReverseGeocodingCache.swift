//
//  ReverseGeocodingCache.swift
//  Photoscope
//
//  Caches reverse geocoding results to minimize CLGeocoder API calls.

import Foundation

struct CachedGeocodeEntry: Codable {
    let latitude: Double
    let longitude: Double
    let address: String
    let timestamp: Date

    /// Returns true if entry is older than 30 days
    var isStale: Bool {
        let thirtyDaysAgo = Date(timeIntervalSinceNow: -30 * 24 * 60 * 60)
        return timestamp < thirtyDaysAgo
    }
}

actor ReverseGeocodingCache {
    static let shared = ReverseGeocodingCache()

    private var cache: [String: CachedGeocodeEntry] = [:]
    private let cacheFileURL: URL

    nonisolated init() {
        let supportDir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let photoscopeDir = supportDir.appendingPathComponent("Photoscope", isDirectory: true)

        // Create directory if it doesn't exist
        try? FileManager.default.createDirectory(at: photoscopeDir, withIntermediateDirectories: true)

        cacheFileURL = photoscopeDir.appendingPathComponent("reverse-geocode-cache.json")

        // Initialize by loading from disk
        Task {
            await loadFromDisk()
        }
    }

    /// Looks up a cached address for given coordinates
    func lookup(latitude: Double, longitude: Double) -> String? {
        let key = Self.cacheKey(lat: latitude, lng: longitude)
        guard let entry = cache[key], !entry.isStale else {
            // Remove stale entries
            if let entry = cache[key], entry.isStale {
                cache.removeValue(forKey: key)
                Task { await saveToDisk() }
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
        Task { await saveToDisk() }
    }

    /// Clears all cached entries
    func clear() {
        cache.removeAll()
        Task { await saveToDisk() }
    }

    /// Removes stale entries (older than 30 days)
    func removeStaleEntries() {
        cache = cache.filter { !$0.value.isStale }
        Task { await saveToDisk() }
    }

    // MARK: - Private

    private nonisolated static func cacheKey(lat: Double, lng: Double) -> String {
        // Format to 4 decimal places (~11 meters precision) to normalize nearby coordinates
        String(format: "%.4f,%.4f", lat, lng)
    }

    private func loadFromDisk() {
        guard FileManager.default.fileExists(atPath: cacheFileURL.path) else {
            return
        }

        do {
            let data = try Data(contentsOf: cacheFileURL)
            let entries = try JSONDecoder().decode([CachedGeocodeEntry].self, from: data)

            // Convert array back to dictionary, filtering out stale entries
            cache = Dictionary(uniqueKeysWithValues: entries.filter { !$0.isStale }.map { entry in
                (Self.cacheKey(lat: entry.latitude, lng: entry.longitude), entry)
            })
        } catch {
            print("Failed to load reverse geocoding cache: \(error)")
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
