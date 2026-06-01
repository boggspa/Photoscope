//
//  RAWMetadata.swift
//  Photoscope
//
//  Stores RAW-specific metadata extracted from DNG and other RAW formats.
//

import Foundation

/// Metadata specific to RAW image files, particularly DNG format.
/// Extracted from EXIF/TIFF tags during image loading.
nonisolated struct RAWMetadata: Codable, Equatable {
    /// DNG WhiteLevel tag: maximum value in raw image data
    /// Used for proper exposure/highlight recovery
    var whiteLevel: Int?

    /// DNG BlackLevel tag: black point in raw data
    /// Used for proper shadow/black point calibration
    var blackLevel: Int?

    /// DNG ColorMatrix1: camera-to-XYZ color matrix for illuminant 1 (D65 typical)
    /// 9 floating-point values arranged as 3x3 matrix
    /// Used for advanced color science and white balance
    var colorMatrix1: [Double]?

    /// DNG ColorMatrix2: camera-to-XYZ color matrix for illuminant 2 (tungsten typical)
    /// 9 floating-point values arranged as 3x3 matrix
    /// Fallback color matrix for different lighting conditions
    var colorMatrix2: [Double]?

    /// Camera model string extracted from DNG tags
    /// May differ from TIFF Make/Model in some cases
    var cameraModel: String?

    /// DNG UniqueID: unique identifier for this camera/sensor
    var uniqueID: String?

    /// As-shot neutral from DNG metadata, used for white-balance reconstruction.
    var asShotNeutral: [Double]?

    /// As-shot white point xy chromaticity from DNG metadata.
    var asShotWhiteXY: [Double]?

    /// Indicates whether this metadata was successfully extracted
    var isValid: Bool {
        whiteLevel != nil || blackLevel != nil || colorMatrix1 != nil || colorMatrix2 != nil ||
        asShotNeutral != nil || asShotWhiteXY != nil
    }

    init() {
        self.whiteLevel = nil
        self.blackLevel = nil
        self.colorMatrix1 = nil
        self.colorMatrix2 = nil
        self.cameraModel = nil
        self.uniqueID = nil
        self.asShotNeutral = nil
        self.asShotWhiteXY = nil
    }

    mutating func mergeIfMissing(from other: RAWMetadata) {
        if whiteLevel == nil { whiteLevel = other.whiteLevel }
        if blackLevel == nil { blackLevel = other.blackLevel }
        if colorMatrix1 == nil { colorMatrix1 = other.colorMatrix1 }
        if colorMatrix2 == nil { colorMatrix2 = other.colorMatrix2 }
        if cameraModel == nil { cameraModel = other.cameraModel }
        if uniqueID == nil { uniqueID = other.uniqueID }
        if asShotNeutral == nil { asShotNeutral = other.asShotNeutral }
        if asShotWhiteXY == nil { asShotWhiteXY = other.asShotWhiteXY }
    }
}
