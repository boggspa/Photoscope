//
//  ExportSettings.swift
//  Photoscope
//

import Foundation
import UniformTypeIdentifiers
import CoreGraphics

// MARK: - Format

enum ExportFormat: String, CaseIterable, Identifiable {
    case jpeg = "JPEG"
    case png  = "PNG"
    case tiff = "TIFF"
    case heic = "HEIC"

    var id: String { rawValue }

    var fileExtension: String {
        switch self {
        case .jpeg: "jpg"
        case .png:  "png"
        case .tiff: "tiff"
        case .heic: "heic"
        }
    }

    var utType: UTType {
        switch self {
        case .jpeg: .jpeg
        case .png:  .png
        case .tiff: .tiff
        case .heic: .heic
        }
    }

    var uti: CFString { utType.identifier as CFString }

    /// Formats that support a lossy quality parameter.
    var supportsQuality: Bool { self == .jpeg || self == .heic }
    /// Formats that can carry an alpha channel.
    var supportsAlpha:   Bool { self == .png  || self == .tiff }
    /// Formats that support 16-bit output.
    var supports16Bit:   Bool { self == .png  || self == .tiff }
}

// MARK: - Scale

enum ExportScale: String, CaseIterable, Identifiable {
    case full   = "Original"
    case pct75  = "75 %"
    case pct50  = "50 %"
    case pct25  = "25 %"
    case px4096 = "4096 px"
    case px2048 = "2048 px"
    case px1080 = "1080 px"

    var id: String { rawValue }

    /// Returns the linear scale factor for the given source pixel dimensions.
    func factor(for size: CGSize) -> CGFloat {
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

enum ExportColorSpace: String, CaseIterable, Identifiable {
    case sRGB       = "sRGB"
    case displayP3  = "Display P3"
    case linearSRGB = "Linear sRGB"

    var id: String { rawValue }

    var cgColorSpace: CGColorSpace {
        switch self {
        case .sRGB:       return CGColorSpace(name: CGColorSpace.sRGB)!
        case .displayP3:  return CGColorSpace(name: CGColorSpace.displayP3)!
        case .linearSRGB: return CGColorSpace(name: CGColorSpace.linearSRGB)!
        }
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
    var destination:    URL?

    // Metadata export options
    var preserveMetadata: Bool             = true     // Embed editable metadata in exported file
    var exportMetadata:   EXIFMetadata?    = nil      // The metadata to embed (optional)
}
