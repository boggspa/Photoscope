//
//  ExifToolBridge.swift
//  Photoscope
//
//  Wraps the exiftool CLI to extract embedded preview JPEGs from RAW files
//  that macOS CGImageSource cannot decode natively (e.g. Panasonic RW2).
//
//  In sandboxed builds, Photoscope only uses an exiftool executable bundled
//  inside the app. Homebrew/system paths are used only for unsandboxed local
//  development builds.

import Foundation
import CoreGraphics
import ImageIO

typealias RawMetadataDictionary = [String: Any]

nonisolated enum ExifToolBridge {

    private static let developerSearchPaths = [
        "/opt/homebrew/bin/exiftool",  // Apple Silicon Homebrew
        "/usr/local/bin/exiftool",     // Intel Homebrew
        "/usr/bin/exiftool"
    ]

    static var exiftoolURL: URL? {
        if let bundled = bundledExecutableURL {
            return bundled
        }

        guard !isRunningInAppSandbox else {
            return nil
        }

        return developerSearchPaths
            .first { FileManager.default.isExecutableFile(atPath: $0) }
            .map { URL(fileURLWithPath: $0) }
    }

    static var exiftoolPath: String? {
        exiftoolURL?.path
    }

    static var isAvailable: Bool { exiftoolURL != nil }

    static var isSandboxFallbackRestricted: Bool {
        isRunningInAppSandbox && bundledExecutableURL == nil
    }

    /// Extracts the largest embedded preview from a RAW file using exiftool.
    /// Falls back through multiple tag names in order of preference.
    static func extractPreview(from url: URL) -> CGImage? {
        guard let tool = exiftoolURL else { return nil }
        for tag in ["-JpgFromRaw", "-PreviewImage", "-ThumbnailImage"] {
            if let image = runExtraction(tag: tag, url: url, tool: tool) { return image }
        }
        return nil
    }

    /// Extract RAW metadata tags from image files using exiftool JSON output.
    static func extractRawMetadata(from url: URL) -> RAWMetadata? {
        guard let dictionary = runMetadataExtraction(url: url, tags: [
            "-WhiteLevel",
            "-BlackLevel",
            "-ColorMatrix1",
            "-ColorMatrix2",
            "-AsShotNeutral",
            "-AsShotWhiteXY",
            "-CameraModelName",
            "-Model",
            "-UniqueCameraModel",
            "-SerialNumber"
        ]) else { return nil }

        var rawMetadata = RAWMetadata()

        rawMetadata.whiteLevel = parseInt(dictionary["WhiteLevel"])
        rawMetadata.blackLevel = parseInt(dictionary["BlackLevel"])
        rawMetadata.colorMatrix1 = parseDoubleArray(dictionary["ColorMatrix1"])
        rawMetadata.colorMatrix2 = parseDoubleArray(dictionary["ColorMatrix2"])
        rawMetadata.cameraModel = parseString(dictionary["CameraModelName"])
            ?? parseString(dictionary["Model"])
        rawMetadata.uniqueID = parseString(dictionary["UniqueCameraModel"])
            ?? parseString(dictionary["SerialNumber"])
        rawMetadata.asShotNeutral = parseDoubleArray(dictionary["AsShotNeutral"])
        rawMetadata.asShotWhiteXY = parseDoubleArray(dictionary["AsShotWhiteXY"])

        return rawMetadata.isValid ? rawMetadata : nil
    }

    /// Extract camera-facing metadata from RAW files when CoreGraphics parsing is insufficient.
    /// Returns a raw metadata dictionary using exiftool's JSON output.
    static func extractFallbackMetadata(from url: URL) -> RawMetadataDictionary? {
        return runMetadataExtraction(url: url, tags: [
            "-Make",
            "-Model",
            "-LensModel",
            "-FocalLength",
            "-FNumber",
            "-ExposureTime",
            "-ExposureIndex",
            "-PhotographicSensitivity",
            "-RecommendedExposureIndex",
            "-ISO",
            "-WhiteBalance",
            "-WhiteBalanceMode",
            "-WhiteBalanceTemperature",
            "-WhiteBalanceTint"
        ])
    }

    // MARK: - Private

    private static var bundledExecutableURL: URL? {
        let candidates = [
            Bundle.main.url(forAuxiliaryExecutable: "exiftool"),
            Bundle.main.url(forResource: "exiftool", withExtension: nil)
        ].compactMap { $0 }

        return candidates.first { FileManager.default.isExecutableFile(atPath: $0.path) }
    }

    private static var isRunningInAppSandbox: Bool {
        ProcessInfo.processInfo.environment["APP_SANDBOX_CONTAINER_ID"] != nil
    }

    private static func runExtraction(tag: String, url: URL, tool: URL) -> CGImage? {
        let proc = Process()
        proc.executableURL = tool
        proc.arguments = ["-b", tag, url.path]

        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError  = Pipe()   // suppress stderr

        do { try proc.run() } catch { return nil }
        proc.waitUntilExit()

        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        guard data.count > 4096 else { return nil }   // too small → not a real image

        guard let src = CGImageSourceCreateWithData(data as CFData, nil),
              let img = CGImageSourceCreateImageAtIndex(src, 0, nil)
        else { return nil }
        return img
    }

    /// Runs `exiftool` with a conservative metadata extraction profile.
    /// The tags are chosen to provide RAW-aware values used for recovery math.
    private static func runMetadataExtraction(url: URL, tags: [String]) -> RawMetadataDictionary? {
        guard let tool = exiftoolURL else { return nil }

        let proc = Process()
        proc.executableURL = tool
        var arguments = ["-json", "-n"]
        arguments.append(contentsOf: tags)
        arguments.append(url.path)
        proc.arguments = arguments

        let stdout = Pipe()
        let stderr = Pipe()
        proc.standardOutput = stdout
        proc.standardError = stderr

        do { try proc.run() } catch { return nil }
        proc.waitUntilExit()

        let data = stdout.fileHandleForReading.readDataToEndOfFile()
        guard data.count > 0 else { return nil }

        guard let parsed = try? JSONSerialization.jsonObject(with: data, options: []),
              let array = parsed as? [RawMetadataDictionary],
              let first = array.first
        else {
            return nil
        }

        return first
    }

    /// Parse first array/string number value as Int.
    private static func parseInt(_ value: Any?) -> Int? {
        switch value {
        case let value as Int:
            return value
        case let value as NSNumber:
            return value.intValue
        case let value as Double:
            return Int(value.rounded())
        case let value as Float:
            return Int(value.rounded())
        case let value as String:
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { return nil }
            if let parsed = Int(trimmed) { return parsed }
            if trimmed.lowercased().hasPrefix("0x"),
               let parsed = Int(trimmed.dropFirst(2), radix: 16) {
                return parsed
            }
            if let parsed = Double(trimmed) { return Int(parsed.rounded()) }
            return nil
        case let array as [Any]:
            return array.first.flatMap { parseInt($0) }
        case let array as NSArray:
            return array.firstObject.flatMap { parseInt($0) }
        default:
            return nil
        }
    }

    /// Parse a string metadata value.
    private static func parseString(_ value: Any?) -> String? {
        if let str = value as? String {
            let trimmed = str.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }

        return nil
    }

    /// Parse a metadata value into a [Double] when possible.
    private static func parseDoubleArray(_ value: Any?) -> [Double]? {
        switch value {
        case let direct as [Double]:
            return direct.filter(\.isFinite)
        case let array as [NSNumber]:
            return array.map { $0.doubleValue }.filter { $0.isFinite }
        case let array as [Any]:
            let parsed = array.compactMap { parseDouble($0) }
            return parsed.isEmpty ? nil : parsed
        case let array as NSArray:
            let parsed = array.compactMap { parseDouble($0) }
            return parsed.isEmpty ? nil : parsed
        case let stringValue as String:
            let separators = CharacterSet(charactersIn: ", ;/")
            let tokens = stringValue
                .replacingOccurrences(of: "\n", with: " ")
                .components(separatedBy: separators)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            let parsed = tokens.compactMap { parseDouble($0) }
            return parsed.isEmpty ? nil : parsed
        case let data as Data:
            if let stringValue = String(data: data, encoding: .utf8) {
                return parseDoubleArray(stringValue)
            }
            return nil
        default:
            return nil
        }
    }

    private static func parseDouble(_ value: Any?) -> Double? {
        switch value {
        case let value as Double:
            return value.isFinite ? value : nil
        case let value as Float:
            let dbl = Double(value)
            return dbl.isFinite ? dbl : nil
        case let value as Int:
            return Double(value)
        case let value as NSNumber:
            return value.doubleValue
        case let value as String:
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { return nil }
            if let dbl = Double(trimmed) { return dbl.isFinite ? dbl : nil }
            return nil
        case let value as [Any]:
            return parseDouble(value.first)
        case let value as NSArray:
            return parseDouble(value.firstObject)
        default:
            return nil
        }
    }
}
