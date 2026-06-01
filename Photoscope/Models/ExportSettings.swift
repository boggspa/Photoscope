//
//  ExportSettings.swift
//  Photoscope
//

import Foundation
import UniformTypeIdentifiers
import CoreGraphics

// MARK: - Format

enum ExportFormat: String, CaseIterable, Identifiable, Codable {
    case jpeg = "JPEG"
    case png  = "PNG"
    case tiff = "TIFF"
    case heic = "HEIC"

    var id: String { rawValue }

    nonisolated var fileExtension: String {
        switch self {
        case .jpeg: "jpg"
        case .png:  "png"
        case .tiff: "tiff"
        case .heic: "heic"
        }
    }

    nonisolated var utType: UTType {
        switch self {
        case .jpeg: .jpeg
        case .png:  .png
        case .tiff: .tiff
        case .heic: .heic
        }
    }

    nonisolated var uti: CFString { utType.identifier as CFString }

    /// Formats that support a lossy quality parameter.
    nonisolated var supportsQuality: Bool { self == .jpeg || self == .heic }
    /// Formats that can carry an alpha channel.
    nonisolated var supportsAlpha:   Bool { self == .png  || self == .tiff }
    /// Formats that support 16-bit output.
    nonisolated var supports16Bit:   Bool { self == .png  || self == .tiff }
}

// MARK: - Scale

enum ExportScale: String, CaseIterable, Identifiable, Codable {
    case full   = "Original"
    case pct75  = "75 %"
    case pct50  = "50 %"
    case pct25  = "25 %"
    case px4096 = "4096 px"
    case px2048 = "2048 px"
    case px1080 = "1080 px"

    var id: String { rawValue }

    /// Returns the linear scale factor for the given source pixel dimensions.
    nonisolated func factor(for size: CGSize) -> CGFloat {
        let longest = max(size.width, size.height)
        switch self {
        case .full:   return 1.0
        case .pct75:  return 0.75
        case .pct50:  return 0.50
        case .pct25:  return 0.25
        case .px4096: return min(1, 4096 / longest)
        case .px2048: return min(1, 2048 / longest)
        case .px1080: return min(1, 1080 / longest)
        }
    }
}

// MARK: - Color space

enum ExportColorSpace: String, CaseIterable, Identifiable, Codable {
    case sRGB       = "sRGB"
    case displayP3  = "Display P3"
    case linearSRGB = "Linear sRGB"

    var id: String { rawValue }

    nonisolated var cgColorSpace: CGColorSpace {
        switch self {
        case .sRGB:       return CGColorSpace(name: CGColorSpace.sRGB)!
        case .displayP3:  return CGColorSpace(name: CGColorSpace.displayP3)!
        case .linearSRGB: return CGColorSpace(name: CGColorSpace.linearSRGB)!
        }
    }
}

// MARK: - Delivery

enum ExportWatermarkPlacement: String, CaseIterable, Identifiable, Codable {
    case topLeft = "Top Left"
    case topRight = "Top Right"
    case bottomLeft = "Bottom Left"
    case bottomRight = "Bottom Right"
    case center = "Center"

    var id: String { rawValue }
}

struct ExportTextWatermark: Codable, Equatable {
    var text: String = ""
    var placement: ExportWatermarkPlacement = .bottomRight
    var fontSize: Double = 28
    var opacity: Double = 0.45
    var inset: Double = 32

    nonisolated var isEnabled: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

struct ExportFilenameContext {
    var sourceURL: URL?
    var fallbackBaseName: String = "export"
    var index: Int?
    var total: Int?
    var format: ExportFormat
    var suffix: String
    var date: Date = Date()

    nonisolated var baseName: String {
        sourceURL?.deletingPathExtension().lastPathComponent ?? fallbackBaseName
    }
}

// MARK: - Settings struct

struct ExportSettings {
    var format:         ExportFormat      = .jpeg
    var quality:        Double            = 0.85
    var scale:          ExportScale       = .full
    var dpi:            Int               = 72
    var colorSpace:     ExportColorSpace  = .sRGB
    var use16Bit:       Bool              = false
    var includeAlpha:   Bool              = false
    var embedThumbnail: Bool              = true
    var filenameSuffix: String            = ""
    var filenameTemplate: String          = ""
    var destination:    URL?
    var textWatermark:  ExportTextWatermark = ExportTextWatermark()

    // Metadata export options
    var preserveMetadata: Bool             = true     // Embed editable metadata in exported file
    var exportMetadata:   EXIFMetadata?    = nil      // The metadata to embed (optional)

    nonisolated func resolvedFilename(for context: ExportFilenameContext) -> String {
        let template = filenameTemplate.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !template.isEmpty else {
            let suffix = filenameSuffix.isEmpty ? "" : filenameSuffix
            return "\(context.baseName)\(suffix).\(format.fileExtension)"
        }

        let dateFormatter = DateFormatter()
        dateFormatter.calendar = Calendar(identifier: .gregorian)
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")
        dateFormatter.dateFormat = "yyyyMMdd"

        let indexString = context.index.map { String($0) } ?? ""
        let indexPaddedString = context.index.map { String(format: "%04d", $0) } ?? ""
        let totalString = context.total.map { String($0) } ?? ""

        let replacements: [String: String] = [
            "{filename}": context.baseName,
            "{name}": context.baseName,
            "{suffix}": context.suffix,
            "{index}": indexString,
            "{index4}": indexPaddedString,
            "{total}": totalString,
            "{format}": format.rawValue.lowercased(),
            "{ext}": format.fileExtension,
            "{date}": dateFormatter.string(from: context.date)
        ]

        let stem = replacements.reduce(template) { partial, item in
            partial.replacingOccurrences(of: item.key, with: item.value)
        }

        return "\(Self.sanitizedFilenameStem(stem)).\(format.fileExtension)"
    }

    private static nonisolated func sanitizedFilenameStem(_ stem: String) -> String {
        let invalid = CharacterSet(charactersIn: "/\\?%*|\"<>:")
            .union(.newlines)
            .union(.controlCharacters)

        let cleaned = stem
            .components(separatedBy: invalid)
            .joined(separator: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        return cleaned.isEmpty ? "export" : cleaned
    }
}

// MARK: - Export presets

struct ExportPreset: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var name: String
    var format: ExportFormat
    var quality: Double
    var scale: ExportScale
    var dpi: Int
    var colorSpace: ExportColorSpace
    var use16Bit: Bool
    var includeAlpha: Bool
    var embedThumbnail: Bool
    var filenameSuffix: String
    var filenameTemplate: String
    var destination: URL?
    var textWatermark: ExportTextWatermark
    var preserveMetadata: Bool

    init(name: String, settings: ExportSettings) {
        self.name = name
        self.format = settings.format
        self.quality = settings.quality
        self.scale = settings.scale
        self.dpi = settings.dpi
        self.colorSpace = settings.colorSpace
        self.use16Bit = settings.use16Bit
        self.includeAlpha = settings.includeAlpha
        self.embedThumbnail = settings.embedThumbnail
        self.filenameSuffix = settings.filenameSuffix
        self.filenameTemplate = settings.filenameTemplate
        self.destination = settings.destination
        self.textWatermark = settings.textWatermark
        self.preserveMetadata = settings.preserveMetadata
    }

    nonisolated func apply(to settings: inout ExportSettings) {
        settings.format = format
        settings.quality = quality
        settings.scale = scale
        settings.dpi = dpi
        settings.colorSpace = colorSpace
        settings.use16Bit = use16Bit
        settings.includeAlpha = includeAlpha
        settings.embedThumbnail = embedThumbnail
        settings.filenameSuffix = filenameSuffix
        settings.filenameTemplate = filenameTemplate
        settings.destination = destination
        settings.textWatermark = textWatermark
        settings.preserveMetadata = preserveMetadata
    }
}

extension ExportPreset {
    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case format
        case quality
        case scale
        case dpi
        case colorSpace
        case use16Bit
        case includeAlpha
        case embedThumbnail
        case filenameSuffix
        case filenameTemplate
        case destination
        case textWatermark
        case preserveMetadata
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try container.decode(String.self, forKey: .name)
        format = try container.decode(ExportFormat.self, forKey: .format)
        quality = try container.decode(Double.self, forKey: .quality)
        scale = try container.decode(ExportScale.self, forKey: .scale)
        dpi = try container.decode(Int.self, forKey: .dpi)
        colorSpace = try container.decode(ExportColorSpace.self, forKey: .colorSpace)
        use16Bit = try container.decode(Bool.self, forKey: .use16Bit)
        includeAlpha = try container.decode(Bool.self, forKey: .includeAlpha)
        embedThumbnail = try container.decode(Bool.self, forKey: .embedThumbnail)
        filenameSuffix = try container.decode(String.self, forKey: .filenameSuffix)
        filenameTemplate = try container.decodeIfPresent(String.self, forKey: .filenameTemplate) ?? ""
        destination = try container.decodeIfPresent(URL.self, forKey: .destination)
        textWatermark = try container.decodeIfPresent(ExportTextWatermark.self, forKey: .textWatermark) ?? ExportTextWatermark()
        preserveMetadata = try container.decode(Bool.self, forKey: .preserveMetadata)
    }
}

enum ExportPresetStore {
    private static let key = "photoscope.exportPresets"
    nonisolated(unsafe) static var reportError: ((String, String) -> Void)?

    static func load() -> [ExportPreset] {
        guard let data = UserDefaults.standard.data(forKey: key) else {
            return []
        }

        let presets: [ExportPreset]
        do {
            presets = try JSONDecoder().decode([ExportPreset].self, from: data)
        } catch {
            reportError?("Export presets unavailable", "Photoscope could not decode saved export presets: \(error.localizedDescription)")
            return []
        }

        return presets.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    static func save(_ preset: ExportPreset, into presets: inout [ExportPreset]) {
        if let index = presets.firstIndex(where: { $0.name.caseInsensitiveCompare(preset.name) == .orderedSame }) {
            presets[index] = ExportPreset(id: presets[index].id, replacing: preset)
        } else {
            presets.append(preset)
        }
        persist(presets)
    }

    static func delete(id: UUID, from presets: inout [ExportPreset]) {
        presets.removeAll { $0.id == id }
        persist(presets)
    }

    private static func persist(_ presets: [ExportPreset]) {
        let sorted = presets.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        do {
            let data = try JSONEncoder().encode(sorted)
            UserDefaults.standard.set(data, forKey: key)
        } catch {
            reportError?("Export preset not saved", "Photoscope could not encode export presets: \(error.localizedDescription)")
        }
    }
}

private extension ExportPreset {
    init(id: UUID, replacing preset: ExportPreset) {
        self = preset
        self.id = id
    }
}
