//
//  PhotoEditState.swift
//  Photoscope
//
//  Complete edit state stored per photo: base adjustments + correction layers.
//

import Foundation

struct RawCaptureState: Codable, Equatable {
    var decodeMode: RawDecodeMode = .notRaw
    var nativeISO: Int?
    var isoSource: String?
    var whiteBalanceMode: String?
    var whiteBalanceTemperature: Double?
    var whiteBalanceTint: Double?
    var hasRawMetadata: Bool = false

    var hasRawSensorData: Bool {
        decodeMode.isRawSensorData
    }

    var isBakedPreview: Bool {
        decodeMode == .embeddedPreview
    }

    init(
        decodeMode: RawDecodeMode = .notRaw,
        nativeISO: Int? = nil,
        isoSource: String? = nil,
        whiteBalanceMode: String? = nil,
        whiteBalanceTemperature: Double? = nil,
        whiteBalanceTint: Double? = nil,
        hasRawMetadata: Bool = false
    ) {
        self.decodeMode = decodeMode
        self.nativeISO = nativeISO
        self.isoSource = isoSource
        self.whiteBalanceMode = whiteBalanceMode
        self.whiteBalanceTemperature = whiteBalanceTemperature
        self.whiteBalanceTint = whiteBalanceTint
        self.hasRawMetadata = hasRawMetadata
    }

    init(
        decodeMode: RawDecodeMode,
        nativeISO: Int?,
        isoSource: String?,
        cameraInfo: CameraInfo,
        rawMetadata: RAWMetadata
    ) {
        self.init(
            decodeMode: decodeMode,
            nativeISO: nativeISO,
            isoSource: isoSource,
            whiteBalanceMode: cameraInfo.whiteBalanceMode,
            whiteBalanceTemperature: cameraInfo.whiteBalanceTemperature,
            whiteBalanceTint: cameraInfo.whiteBalanceTint,
            hasRawMetadata: rawMetadata.isValid
        )
    }
}

struct PhotoEditState: Codable {
    var colorAdjustments: ColorAdjustments  = ColorAdjustments()
    var correctionLayers: [CorrectionLayer] = []
    var selectedLayerID:  UUID?             = nil

    // Metadata
    var exifMetadata: EXIFMetadata = EXIFMetadata()

    // Decode/capture state used to keep RAW handling reproducible across selections/projects.
    var rawCapture: RawCaptureState = RawCaptureState()

    init(
        colorAdjustments: ColorAdjustments = ColorAdjustments(),
        correctionLayers: [CorrectionLayer] = [],
        selectedLayerID: UUID? = nil,
        exifMetadata: EXIFMetadata = EXIFMetadata(),
        rawCapture: RawCaptureState = RawCaptureState()
    ) {
        self.colorAdjustments = colorAdjustments
        self.correctionLayers = correctionLayers
        self.selectedLayerID = selectedLayerID
        self.exifMetadata = exifMetadata
        self.rawCapture = rawCapture
    }

    private enum CodingKeys: String, CodingKey {
        case colorAdjustments
        case correctionLayers
        case selectedLayerID
        case exifMetadata
        case rawCapture
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        colorAdjustments = try container.decodeIfPresent(ColorAdjustments.self, forKey: .colorAdjustments) ?? ColorAdjustments()
        correctionLayers = try container.decodeIfPresent([CorrectionLayer].self, forKey: .correctionLayers) ?? []
        selectedLayerID = try container.decodeIfPresent(UUID.self, forKey: .selectedLayerID)
        exifMetadata = try container.decodeIfPresent(EXIFMetadata.self, forKey: .exifMetadata) ?? EXIFMetadata()
        rawCapture = try container.decodeIfPresent(RawCaptureState.self, forKey: .rawCapture) ?? RawCaptureState()
    }

    var hasVisualEdits: Bool {
        !correctionLayers.isEmpty || colorAdjustments.hasVisualEdits(relativeTo: rawCapture)
    }
}

private extension ColorAdjustments {
    func hasVisualEdits(relativeTo capture: RawCaptureState) -> Bool {
        if !transform.isIdentity { return true }
        if changed(brightness, from: 0) { return true }
        if iso != 0 { return true }
        if changed(contrast, from: 1) { return true }

        let capturedWB = capture.whiteBalanceTemperature.flatMap { (2000...15000).contains($0) ? $0 : nil } ?? 6500
        let capturedTint = capture.whiteBalanceTint.map { max(-150, min(150, $0)) } ?? 0
        if changed(whiteBalance, from: capturedWB, tolerance: 0.5) { return true }
        if changed(tint, from: capturedTint, tolerance: 0.5) { return true }

        if changed(highlights, from: 0) { return true }
        if changed(mids, from: 0) { return true }
        if changed(shadows, from: 0) { return true }
        if changed(vibrance, from: 0) { return true }
        if changed(saturation, from: 1) { return true }
        if changed(vignette, from: 0) { return true }
        if changed(noiseReduction, from: 0) { return true }
        if changed(chromaNoiseReduction, from: 0) { return true }
        if changed(highlightRecovery, from: 0) { return true }
        if changed(shadowLift, from: 0) { return true }

        if !applyLensCorrections { return true }
        if changed(lensCorrectionStrength, from: 1) { return true }
        if !applyCameraProfile { return true }
        if changed(cameraProfileStrength, from: 1) { return true }

        if !hueVsHue.isIdentity { return true }
        if !curves.isIdentity { return true }
        if !splitTone.isIdentity { return true }
        if !fx.isIdentity { return true }
        return false
    }

    private func changed(_ value: Double, from baseline: Double, tolerance: Double = 0.0001) -> Bool {
        abs(value - baseline) > tolerance
    }
}
