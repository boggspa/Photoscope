//
//  MetadataValidator.swift
//  Photoscope
//
//  Validates metadata completeness before export.

import Foundation

struct ValidationIssue: Identifiable, Equatable {
    let id: UUID = UUID()
    let field: String
    let message: String
    let severity: Severity
    let isBlocking: Bool

    enum Severity {
        case warning   // User can export anyway
        case info      // Just informational
    }
}

struct MetadataValidationResult: Equatable {
    let issues: [ValidationIssue]
    let isValid: Bool  // true if no blocking issues

    var hasWarnings: Bool {
        issues.contains { $0.severity == .warning }
    }

    var hasInfo: Bool {
        issues.contains { $0.severity == .info }
    }

    var blockingCount: Int {
        issues.filter { $0.isBlocking }.count
    }

    var summary: String {
        let warnings = issues.filter { $0.severity == .warning }.count
        let infos = issues.filter { $0.severity == .info }.count

        var parts: [String] = []
        if blockingCount > 0 { parts.append("\(blockingCount) blocking") }
        if warnings > 0 { parts.append("\(warnings) warning") }
        if infos > 0 { parts.append("\(infos) info") }

        return parts.isEmpty ? "Valid" : parts.joined(separator: ", ")
    }
}

struct MetadataValidator {
    struct ValidationConfig {
        var requireTitle: Bool = false
        var requireArtist: Bool = false
        var requireCopyright: Bool = false
        var requireAtLeastOneKeyword: Bool = false
        var recommendLocation: Bool = true
        var warnOnEmptyDescription: Bool = true
    }

    static var defaultConfig = ValidationConfig()

    /// Validates metadata against a configuration
    static func validate(
        _ metadata: EXIFMetadata,
        config: ValidationConfig = defaultConfig
    ) -> MetadataValidationResult {
        var issues: [ValidationIssue] = []

        let editable = metadata.editableMetadata

        // Required fields
        if config.requireTitle && editable.title.trimmingCharacters(in: .whitespaces).isEmpty {
            issues.append(ValidationIssue(
                field: "Title",
                message: "Title is required",
                severity: .warning,
                isBlocking: false
            ))
        }

        if config.requireArtist && editable.artist.trimmingCharacters(in: .whitespaces).isEmpty {
            issues.append(ValidationIssue(
                field: "Artist",
                message: "Artist/creator name is required",
                severity: .warning,
                isBlocking: false
            ))
        }

        if config.requireCopyright && editable.copyright.trimmingCharacters(in: .whitespaces).isEmpty {
            issues.append(ValidationIssue(
                field: "Copyright",
                message: "Copyright is required",
                severity: .warning,
                isBlocking: false
            ))
        }

        if config.requireAtLeastOneKeyword && editable.keywords.isEmpty {
            issues.append(ValidationIssue(
                field: "Keywords",
                message: "At least one keyword is recommended for discoverability",
                severity: .warning,
                isBlocking: false
            ))
        }

        // Recommendations
        if config.recommendLocation {
            let hasLocation = (editable.location.latitude ?? 0) != 0 && (editable.location.longitude ?? 0) != 0
            if !hasLocation {
                issues.append(ValidationIssue(
                    field: "Location",
                    message: "Location not set (optional but recommended)",
                    severity: .info,
                    isBlocking: false
                ))
            }
        }

        if config.warnOnEmptyDescription && editable.description.trimmingCharacters(in: .whitespaces).isEmpty {
            issues.append(ValidationIssue(
                field: "Description",
                message: "Description helps others understand the context",
                severity: .info,
                isBlocking: false
            ))
        }

        return MetadataValidationResult(
            issues: issues,
            isValid: !issues.contains { $0.isBlocking }
        )
    }

    /// Validation summary for a batch of photos
    static func validateBatch(
        _ metadataArray: [EXIFMetadata],
        config: ValidationConfig = defaultConfig
    ) -> (validCount: Int, issueCount: Int, issues: [ValidationIssue]) {
        var allIssues: [ValidationIssue] = []
        var validCount = 0

        for metadata in metadataArray {
            let result = validate(metadata, config: config)
            if result.isValid {
                validCount += 1
            }
            allIssues.append(contentsOf: result.issues)
        }

        return (validCount: validCount, issueCount: allIssues.count, issues: allIssues)
    }
}
