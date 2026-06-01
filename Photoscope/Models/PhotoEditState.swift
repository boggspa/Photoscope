//
//  PhotoEditState.swift
//  Photoscope
//
//  Complete edit state stored per photo: base adjustments + correction layers.
//

import Foundation
import CoreGraphics

enum RetouchMode: String, Codable, Equatable {
    case heal
    case clone
}

struct RetouchPoint: Codable, Equatable {
    var x: Double = 0
    var y: Double = 0

    init(x: Double = 0, y: Double = 0) {
        self.x = x
        self.y = y
    }
}

struct RetouchOffset: Codable, Equatable {
    var dx: Double = 0
    var dy: Double = 0

    init(dx: Double = 0, dy: Double = 0) {
        self.dx = dx
        self.dy = dy
    }
}

struct RetouchSpot: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    /// Normalized destination point in image space, where (0, 0) is the lower-left.
    var destination: RetouchPoint = RetouchPoint()
    /// Normalized radius relative to the smaller image dimension.
    var radius: Double = 0.02
    /// Feather as a fraction of radius, clamped by the renderer to 0...1.
    var feather: Double = 0.5
    /// Normalized source offset from destination, using image width/height.
    var sourceOffset: RetouchOffset = RetouchOffset()
    var mode: RetouchMode = .heal
    var opacity: Double = 1

    init(
        id: UUID = UUID(),
        destination: RetouchPoint = RetouchPoint(),
        radius: Double = 0.02,
        feather: Double = 0.5,
        sourceOffset: RetouchOffset = RetouchOffset(),
        mode: RetouchMode = .heal,
        opacity: Double = 1
    ) {
        self.id = id
        self.destination = destination
        self.radius = radius
        self.feather = feather
        self.sourceOffset = sourceOffset
        self.mode = mode
        self.opacity = opacity
    }
}

struct EditSnapshot: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var name: String
    var createdAt: Date = Date()
    var colorAdjustments: ColorAdjustments = ColorAdjustments()
    var correctionLayers: [CorrectionLayer] = []
    var retouchSpots: [RetouchSpot] = []
    var selectedLayerID: UUID? = nil

    init(
        id: UUID = UUID(),
        name: String,
        createdAt: Date = Date(),
        colorAdjustments: ColorAdjustments = ColorAdjustments(),
        correctionLayers: [CorrectionLayer] = [],
        retouchSpots: [RetouchSpot] = [],
        selectedLayerID: UUID? = nil
    ) {
        self.id = id
        self.name = name
        self.createdAt = createdAt
        self.colorAdjustments = colorAdjustments
        self.correctionLayers = correctionLayers
        self.retouchSpots = retouchSpots
        self.selectedLayerID = selectedLayerID
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case createdAt
        case colorAdjustments
        case correctionLayers
        case retouchSpots
        case selectedLayerID
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try container.decode(String.self, forKey: .name)
        createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        colorAdjustments = try container.decodeIfPresent(ColorAdjustments.self, forKey: .colorAdjustments) ?? ColorAdjustments()
        correctionLayers = try container.decodeIfPresent([CorrectionLayer].self, forKey: .correctionLayers) ?? []
        retouchSpots = try container.decodeIfPresent([RetouchSpot].self, forKey: .retouchSpots) ?? []
        selectedLayerID = try container.decodeIfPresent(UUID.self, forKey: .selectedLayerID)
    }
}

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
    var retouchSpots: [RetouchSpot]         = []
    var selectedLayerID:  UUID?             = nil
    var snapshots: [EditSnapshot]           = []

    // Metadata
    var exifMetadata: EXIFMetadata = EXIFMetadata()

    // Decode/capture state used to keep RAW handling reproducible across selections/projects.
    var rawCapture: RawCaptureState = RawCaptureState()

    init(
        colorAdjustments: ColorAdjustments = ColorAdjustments(),
        correctionLayers: [CorrectionLayer] = [],
        retouchSpots: [RetouchSpot] = [],
        selectedLayerID: UUID? = nil,
        snapshots: [EditSnapshot] = [],
        exifMetadata: EXIFMetadata = EXIFMetadata(),
        rawCapture: RawCaptureState = RawCaptureState()
    ) {
        self.colorAdjustments = colorAdjustments
        self.correctionLayers = correctionLayers
        self.retouchSpots = retouchSpots
        self.selectedLayerID = selectedLayerID
        self.snapshots = snapshots
        self.exifMetadata = exifMetadata
        self.rawCapture = rawCapture
    }

    private enum CodingKeys: String, CodingKey {
        case colorAdjustments
        case correctionLayers
        case retouchSpots
        case selectedLayerID
        case snapshots
        case exifMetadata
        case rawCapture
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        colorAdjustments = try container.decodeIfPresent(ColorAdjustments.self, forKey: .colorAdjustments) ?? ColorAdjustments()
        correctionLayers = try container.decodeIfPresent([CorrectionLayer].self, forKey: .correctionLayers) ?? []
        retouchSpots = try container.decodeIfPresent([RetouchSpot].self, forKey: .retouchSpots) ?? []
        selectedLayerID = try container.decodeIfPresent(UUID.self, forKey: .selectedLayerID)
        snapshots = try container.decodeIfPresent([EditSnapshot].self, forKey: .snapshots) ?? []
        exifMetadata = try container.decodeIfPresent(EXIFMetadata.self, forKey: .exifMetadata) ?? EXIFMetadata()
        rawCapture = try container.decodeIfPresent(RawCaptureState.self, forKey: .rawCapture) ?? RawCaptureState()
    }

    var hasVisualEdits: Bool {
        !correctionLayers.isEmpty || !retouchSpots.isEmpty || colorAdjustments.hasVisualEdits(relativeTo: rawCapture)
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
