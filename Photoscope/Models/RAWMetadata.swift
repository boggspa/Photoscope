//
//  RAWMetadata.swift
//  Photoscope
//
//  Stores RAW-specific metadata extracted from DNG and other RAW formats.
//

import Foundation

/// Metadata specific to RAW image files, particularly DNG format.
/// Extracted from EXIF/TIFF tags during image loading.
struct RAWMetadata: Codable, Equatable {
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

    /// Indicates whether this metadata was successfully extracted
    var isValid: Bool {
        whiteLevel != nil || blackLevel != nil || colorMatrix1 != nil || colorMatrix2 != nil
    }

    init() {
        self.whiteLevel = nil
        self.blackLevel = nil
        self.colorMatrix1 = nil
        self.colorMatrix2 = nil
        self.cameraModel = nil
        self.uniqueID = nil
    }
}
