//
//  ExifToolBridge.swift
//  Photoscope
//
//  Wraps the exiftool CLI to extract embedded preview JPEGs from RAW files
//  that macOS CGImageSource cannot decode natively (e.g. Panasonic RW2).
//
//  NOTE: Running Process() requires the App Sandbox to be disabled or relaxed.
//  In Xcode, set Signing & Capabilities › App Sandbox › User Selected Files to
//  "Read/Write", and add a Temporary Exception for the exiftool executable path
//  if you need full sandbox compliance. For development builds, disabling the
//  sandbox entirely is simplest.

import Foundation
import CoreGraphics
import ImageIO

enum ExifToolBridge {

    private static let searchPaths = [
        "/opt/homebrew/bin/exiftool",  // Apple Silicon Homebrew
        "/usr/local/bin/exiftool",     // Intel Homebrew
        "/usr/bin/exiftool"
    ]

    static var exiftoolPath: String? {
        searchPaths.first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    static var isAvailable: Bool { exiftoolPath != nil }

    /// Extracts the largest embedded preview from a RAW file using exiftool.
    /// Falls back through multiple tag names in order of preference.
    static func extractPreview(from url: URL) -> CGImage? {
        guard let tool = exiftoolPath else { return nil }
        for tag in ["-JpgFromRaw", "-PreviewImage", "-ThumbnailImage"] {
            if let image = runExtraction(tag: tag, url: url, tool: tool) { return image }
        }
        return nil
    }

    // MARK: - Private

    private static func runExtraction(tag: String, url: URL, tool: String) -> CGImage? {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: tool)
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
}
