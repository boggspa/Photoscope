//
//  PhotoEditState.swift
//  Photoscope
//
//  Complete edit state stored per photo: base adjustments + correction layers.
//

import Foundation

struct PhotoEditState: Codable {
    var colorAdjustments: ColorAdjustments  = ColorAdjustments()
    var correctionLayers: [CorrectionLayer] = []
    var selectedLayerID:  UUID?             = nil

    // Metadata
    var exifMetadata: EXIFMetadata = EXIFMetadata()
}
