//
//  MetadataTemplate.swift
//  Photoscope
//

import Foundation

/// A saved metadata preset that can be applied to multiple photos
struct MetadataTemplate: Codable, Identifiable, Equatable {
    let id: UUID
    var name: String
    var description: String
    var templateData: EditableMetadata
    var createdDate: Date
    var lastUsedDate: Date?
    var cameraModel: String? = nil  // Optional: associated camera model (e.g., "Canon EOS R5")

    init(name: String, description: String = "", templateData: EditableMetadata, cameraModel: String? = nil) {
        self.id = UUID()
        self.name = name
        self.description = description
        self.templateData = templateData
        self.createdDate = Date()
        self.lastUsedDate = nil
        self.cameraModel = cameraModel
    }

    /// Create a template from current metadata
    static func fromMetadata(_ metadata: EXIFMetadata, name: String, description: String = "", cameraModel: String? = nil) -> MetadataTemplate {
        MetadataTemplate(
            name: name,
            description: description,
            templateData: metadata.editableMetadata,
            cameraModel: cameraModel ?? metadata.cameraInfo.model
        )
    }

    /// Apply this template to metadata (merges keywords, preserves location if template has none)
    func apply(to metadata: inout EXIFMetadata, mergeKeywords: Bool = true) {
        metadata.editableMetadata.title = templateData.title
        metadata.editableMetadata.description = templateData.description
        metadata.editableMetadata.artist = templateData.artist
        metadata.editableMetadata.copyright = templateData.copyright

        if mergeKeywords {
            // Merge keywords (avoid duplicates)
            let merged = Set(metadata.editableMetadata.keywords).union(Set(templateData.keywords))
            metadata.editableMetadata.keywords = Array(merged).sorted()
        } else {
            metadata.editableMetadata.keywords = templateData.keywords
        }

        // Only override location if template has one
        if templateData.location.latitude != nil || templateData.location.longitude != nil {
            metadata.editableMetadata.location = templateData.location
        }
    }
}

/// Manager for metadata templates
final class MetadataTemplateManager: Codable {
    static let shared = MetadataTemplateManager()

    private(set) var templates: [MetadataTemplate] = []

    private var persistencePath: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let photoscopeDir = appSupport.appendingPathComponent("Photoscope")
        return photoscopeDir.appendingPathComponent("metadata-templates.json")
    }

    init() {
        load()
    }

    /// Save a new template
    @MainActor
    func saveTemplate(_ template: MetadataTemplate) {
        if let index = templates.firstIndex(where: { $0.id == template.id }) {
            templates[index] = template
        } else {
            templates.append(template)
        }
        persist()
    }

    /// Delete a template by ID
    @MainActor
    func deleteTemplate(_ id: UUID) {
        templates.removeAll { $0.id == id }
        persist()
    }

    /// Rename a template
    @MainActor
    func renameTemplate(_ id: UUID, to newName: String) {
        if let index = templates.firstIndex(where: { $0.id == id }) {
            templates[index].name = newName
            persist()
        }
    }

    /// Mark template as recently used
    @MainActor
    func markUsed(_ id: UUID) {
        if let index = templates.firstIndex(where: { $0.id == id }) {
            templates[index].lastUsedDate = Date()
            persist()
        }
    }

    /// Get templates sorted by most recently used
    var sortedByUsage: [MetadataTemplate] {
        templates.sorted { a, b in
            let dateA = a.lastUsedDate ?? a.createdDate
            let dateB = b.lastUsedDate ?? b.createdDate
            return dateA > dateB
        }
    }

    /// Get templates grouped by camera model (for camera-specific presets)
    /// - Returns: Dictionary with camera model as key (or "Generic" for templates without camera), sorted by usage
    var groupedByCamera: [String: [MetadataTemplate]] {
        var groups: [String: [MetadataTemplate]] = [:]

        for template in sortedByUsage {
            let key = template.cameraModel ?? "Generic"
            if groups[key] == nil {
                groups[key] = []
            }
            groups[key]?.append(template)
        }

        return groups
    }

    /// Get templates for a specific camera model
    /// - Parameter cameraModel: Camera model string (e.g., "Canon EOS R5")
    /// - Returns: Templates tagged with this camera, sorted by usage
    func templatesForCamera(_ cameraModel: String?) -> [MetadataTemplate] {
        guard let cameraModel = cameraModel else {
            return templatesWithoutCamera
        }

        return sortedByUsage.filter { $0.cameraModel == cameraModel }
    }

    /// Get templates without a specific camera assignment
    var templatesWithoutCamera: [MetadataTemplate] {
        sortedByUsage.filter { $0.cameraModel == nil }
    }

    /// Normalize camera model name for consistent grouping
    /// Handles variations like "Canon", "CANON", etc.
    static func normalizeCameraModel(_ model: String?) -> String? {
        guard let model = model?.trimmingCharacters(in: .whitespaces) else { return nil }
        return model.isEmpty ? nil : model
    }

    // MARK: - Persistence

    private func persist() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601

        guard let data = try? encoder.encode(templates) else { return }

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
        templates = (try? decoder.decode([MetadataTemplate].self, from: data)) ?? []
    }

    // MARK: - Codable

    enum CodingKeys: String, CodingKey {
        case templates
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(templates, forKey: .templates)
    }

    required init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        templates = try container.decode([MetadataTemplate].self, forKey: .templates)
    }
}
