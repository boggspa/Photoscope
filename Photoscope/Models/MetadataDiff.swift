//
//  MetadataDiff.swift
//  Photoscope
//
//  Computes and displays differences between two metadata instances.

import Foundation

struct FieldChange: Equatable {
    let fieldName: String
    let oldValue: String
    let newValue: String
    let type: ChangeType

    enum ChangeType {
        case modified
        case added
        case removed
    }
}

struct MetadataDiff: Equatable {
    let changes: [FieldChange]
    let hasChanges: Bool

    init(from current: EditableMetadata, to proposed: EditableMetadata) {
        var changes: [FieldChange] = []

        // Title
        if current.title != proposed.title {
            if proposed.title.isEmpty && !current.title.isEmpty {
                changes.append(FieldChange(fieldName: "Title", oldValue: current.title, newValue: "", type: .removed))
            } else if current.title.isEmpty && !proposed.title.isEmpty {
                changes.append(FieldChange(fieldName: "Title", oldValue: "", newValue: proposed.title, type: .added))
            } else {
                changes.append(FieldChange(fieldName: "Title", oldValue: current.title, newValue: proposed.title, type: .modified))
            }
        }

        // Description
        if current.description != proposed.description {
            if proposed.description.isEmpty && !current.description.isEmpty {
                changes.append(FieldChange(fieldName: "Description", oldValue: current.description, newValue: "", type: .removed))
            } else if current.description.isEmpty && !proposed.description.isEmpty {
                changes.append(FieldChange(fieldName: "Description", oldValue: "", newValue: proposed.description, type: .added))
            } else {
                changes.append(FieldChange(fieldName: "Description", oldValue: current.description, newValue: proposed.description, type: .modified))
            }
        }

        // Artist
        if current.artist != proposed.artist {
            if proposed.artist.isEmpty && !current.artist.isEmpty {
                changes.append(FieldChange(fieldName: "Artist", oldValue: current.artist, newValue: "", type: .removed))
            } else if current.artist.isEmpty && !proposed.artist.isEmpty {
                changes.append(FieldChange(fieldName: "Artist", oldValue: "", newValue: proposed.artist, type: .added))
            } else {
                changes.append(FieldChange(fieldName: "Artist", oldValue: current.artist, newValue: proposed.artist, type: .modified))
            }
        }

        // Copyright
        if current.copyright != proposed.copyright {
            if proposed.copyright.isEmpty && !current.copyright.isEmpty {
                changes.append(FieldChange(fieldName: "Copyright", oldValue: current.copyright, newValue: "", type: .removed))
            } else if current.copyright.isEmpty && !proposed.copyright.isEmpty {
                changes.append(FieldChange(fieldName: "Copyright", oldValue: "", newValue: proposed.copyright, type: .added))
            } else {
                changes.append(FieldChange(fieldName: "Copyright", oldValue: current.copyright, newValue: proposed.copyright, type: .modified))
            }
        }

        // Keywords (show merge result)
        if current.keywords != proposed.keywords {
            let addedKeywords = Set(proposed.keywords).subtracting(Set(current.keywords))
            let removedKeywords = Set(current.keywords).subtracting(Set(proposed.keywords))

            if !addedKeywords.isEmpty {
                changes.append(FieldChange(
                    fieldName: "Keywords (added)",
                    oldValue: "",
                    newValue: addedKeywords.sorted().joined(separator: ", "),
                    type: .added
                ))
            }

            if !removedKeywords.isEmpty {
                changes.append(FieldChange(
                    fieldName: "Keywords (removed)",
                    oldValue: removedKeywords.sorted().joined(separator: ", "),
                    newValue: "",
                    type: .removed
                ))
            }
        }

        // Location (simplified: show if changed)
        if current.location.latitude != proposed.location.latitude ||
           current.location.longitude != proposed.location.longitude {
            let currentLoc = Self.formatLocation(current.location)
            let proposedLoc = Self.formatLocation(proposed.location)

            if !currentLoc.isEmpty || !proposedLoc.isEmpty {
                changes.append(FieldChange(
                    fieldName: "Location",
                    oldValue: currentLoc,
                    newValue: proposedLoc,
                    type: currentLoc.isEmpty ? .added : (proposedLoc.isEmpty ? .removed : .modified)
                ))
            }
        }

        self.changes = changes
        self.hasChanges = !changes.isEmpty
    }

    private static func formatLocation(_ location: GPSLocation) -> String {
        guard let lat = location.latitude, let lng = location.longitude else { return "" }
        return String(format: "%.4f, %.4f", lat, lng)
    }

    /// Summary of changes for display
    var summary: String {
        let counts = (
            added: changes.filter { $0.type == .added }.count,
            modified: changes.filter { $0.type == .modified }.count,
            removed: changes.filter { $0.type == .removed }.count
        )

        var parts: [String] = []
        if counts.added > 0 { parts.append("+\(counts.added)") }
        if counts.modified > 0 { parts.append("~\(counts.modified)") }
        if counts.removed > 0 { parts.append("-\(counts.removed)") }

        return parts.isEmpty ? "No changes" : parts.joined(separator: " ")
    }
}
